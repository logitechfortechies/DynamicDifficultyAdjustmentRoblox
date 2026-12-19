# sfx_footsteps.py - footstep one-shots synthesised in Blender (aud + numpy) (Dec 15 2026)
#   blender -b --factory-startup --python sfx_footsteps.py
# The game's walking sound is one looped recording per floor material that ignores the feet, so
# with the new cadence the steps you hear and the steps you see drift apart. These are single
# steps meant to fire on the new clips' foot-strike markers. Each = heel thump + scuff + toe tap,
# shaped per material, 4 variations each, plus a preview montage at walk and sprint cadence.
import aud, numpy as np, os, json, math
RATE = 44100
OUT = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Audio\Footsteps"
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(1215)

def t_axis(sec): return np.arange(int(sec * RATE)) / RATE

def env(t, attack, decay):
    a = np.clip(t / max(attack, 1e-4), 0, 1)
    return a * np.exp(-np.maximum(t - attack, 0) / decay)

def onepole_lp(x, fc):
    a = math.exp(-2 * math.pi * fc / RATE)
    y = np.empty_like(x); acc = 0.0
    for i in range(len(x)):               # short buffers (< 0.5 s): fine
        acc = (1 - a) * x[i] + a * acc
        y[i] = acc
    return y

def band_noise(n, lo, hi):
    # 3-pole low-pass at hi, 2-pole high-pass at lo: steep enough that the scuff sits in the
    # 0.5-4 kHz "shoe on floor" band instead of hissing up at 8 kHz
    x = rng.standard_normal(n)
    y = onepole_lp(onepole_lp(onepole_lp(x, hi), hi), hi)
    for _ in range(2):
        y = y - onepole_lp(y, lo)
    return y / (np.max(np.abs(y)) + 1e-9)

def thump(t, f0, f1, decay):
    f = f1 + (f0 - f1) * np.exp(-t / 0.02)            # pitch drops as the heel lands
    ph = 2 * np.pi * np.cumsum(f) / RATE
    return np.sin(ph) * env(t, 0.002, decay)

MATS = {
    #            thump f0,f1,decay  scuff lo,hi,decay,gain  ring (freqs, decay, gain)   toe delay,gain  length
    "Concrete": (150, 70, 0.035,    800, 3800, 0.030, 0.55, ((), 0, 0),                0.045, 0.35, 0.22),
    "Wood":     (190, 95, 0.045,    500, 3200, 0.035, 0.40, ((215, 430, 690), 0.09, 0.35), 0.050, 0.40, 0.30),
    "Grass":    (110, 60, 0.030,    300, 2600, 0.090, 0.65, ((), 0, 0),                0.060, 0.25, 0.30),
    "Metal":    (170, 85, 0.040,    1000, 4500, 0.025, 0.35, ((540, 1320, 2470, 3900), 0.22, 0.30), 0.045, 0.45, 0.45),
    "Dirt":     (120, 65, 0.035,    600, 3200, 0.070, 0.60, ((), 0, 0),                0.055, 0.30, 0.28),
}

def step(mat, k):
    (f0, f1, td, lo, hi, sd, sg, ring, toe_d, toe_g, length) = MATS[mat]
    jit = lambda v, p=0.08: v * (1 + rng.uniform(-p, p))
    t = t_axis(length)
    n = len(t)
    y = 0.45 * thump(t, jit(f0), jit(f1), jit(td))      # body of the step, kept under the scuff
    sc = band_noise(n, jit(lo), jit(hi)) * env(t, 0.004, jit(sd)) * sg * 2.6
    if mat == "Dirt":                                   # gravel: a spray of tiny grains
        grains = np.zeros(n)
        for _ in range(28):
            i = int(rng.uniform(0.0, 0.09) * RATE)
            grains[i:i + 60] += rng.uniform(0.2, 0.7) * rng.standard_normal(min(60, n - i))
        sc += onepole_lp(onepole_lp(grains, 3500), 3500) * 0.9
    y += sc
    freqs, rd, rg = ring
    for i, f in enumerate(freqs):
        y += rg / (i + 1) * np.sin(2 * np.pi * jit(f, 0.03) * t + rng.uniform(0, 6)) * env(t, 0.001, jit(rd))
    d = int(jit(toe_d, 0.15) * RATE)                    # the toe comes down a moment after the heel
    toe = np.zeros(n)
    tt = t_axis(length)[: n - d]
    toe[d:] = toe_g * (0.6 * thump(tt, jit(f0 * 1.2), jit(f1 * 1.3), td * 0.6)
                       + band_noise(len(tt), lo, hi) * env(tt, 0.002, sd * 0.6) * sg)
    y += toe
    fade = np.ones(n); fade[-int(0.02 * RATE):] = np.linspace(1, 0, int(0.02 * RATE))
    y = y * fade
    y = y / (np.max(np.abs(y)) + 1e-9) * 0.89
    return y.astype(np.float32)

def write(y, path):
    snd = aud.Sound.buffer(y.reshape(-1, 1), RATE)
    snd.write(path, rate=RATE, channels=aud.CHANNELS_MONO, format=aud.FORMAT_S16,
              container=aud.CONTAINER_WAV, codec=aud.CODEC_PCM)

made = []
lib = {}
for mat in MATS:
    for k in range(4):
        y = step(mat, k)
        fn = "TLN_Step_%s_%d.wav" % (mat, k + 1)
        write(y, os.path.join(OUT, fn))
        made.append(fn); lib.setdefault(mat, []).append(y)

# preview montage: each material at walk cadence (0.267 s per step) then sprint (0.25 s, harder)
mont = []
for mat in MATS:
    for i in range(8):
        y = lib[mat][i % 4] * (0.75 if i % 2 else 0.85)
        gap = np.zeros(int(0.2667 * RATE)); gap[:len(y)] += y[:len(gap)]
        mont.append(gap)
    mont.append(np.zeros(int(0.35 * RATE), dtype=np.float32))
montage = np.concatenate(mont).astype(np.float32)
write(montage, os.path.join(OUT, "_preview_montage.wav"))
json.dump({"files": made, "rate": RATE}, open(os.path.join(OUT, "manifest.json"), "w"), indent=1)
print("SFX_DONE", len(made))
