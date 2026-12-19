"""
Full 20-Instrument Pure Traditional Japanese (Wagakki) Orchestra Synthesis Extension.
Zero Western instruments — extends jp_instruments.py with the remaining essential
traditional Japanese instruments for full-spectrum orchestral depth:

  - Jushichigen (十七絃箏): 17-String Bass Koto (deep warm silk-string bass & baritone!)
  - Kokyu (胡弓): Traditional Japanese bowed 3-string spike lute (weeping, singing, eerie!)
  - Ryuteki (龍笛): Imperial Gagaku "Dragon Flute" (warm, noble, breathy transverse bamboo)
  - Horagai (法螺貝): Samurai Conch Shell War Horn (epic battle/boss/evac summoning roar!)
  - Dora (銅鑼): Shimmering Japanese bronze war gong (bright wash + deep swelling roar)
  - Chappa (チャッパ): Japanese brass hand cymbals (crisp Kumi-Daiko metallic rhythm!)
  - Okedo-daiko (桶胴太鼓): Mid-register rope-laced taiko drum for agile syncopated patterns
  - Odaiko (大太鼓): Massive cedar-barrel chest-shaking bass war drum (45-95 Hz sub power!)
  - Mokugyo (木魚): Hollow Buddhist temple wooden fish block (haunting meditative/ghost pulse)
  - Tsugaru Tataki (津軽三味線 叩き): Percussive bachi skin slap + sawari buzz accent
"""

from __future__ import annotations

import math
import numpy as np

from engine import SR, fft_lowpass_1d, midi_to_hz


def synth_jushichigen_bass(
    midi_note: float,
    dur_sec: float = 2.6,
    vel: float = 0.82,
    bend_semitones: float = 0.0,
    seed: int = 170,
) -> np.ndarray:
    """
    Jushichigen (十七絃箏) — 17-String Japanese Bass Koto.
    Deep, resonant, velvety silk bass strings with warm paulownia-wood soundbox
    body resonance and crisp ivory tsume pick transient. Returns mono float32.
    """
    rng = np.random.default_rng(seed)
    n = max(256, int(round(dur_sec * SR)))
    t = np.arange(n, dtype=np.float64) / SR
    f0 = midi_to_hz(midi_note)

    # Initial heavy silk-string tension pull + optional oshide pitch press
    pitch_off = 0.16 * vel * np.exp(-t * 16.0)
    if abs(bend_semitones) > 0.01:
        s = np.clip((t - 0.16) / 0.24, 0.0, 1.0)
        pitch_off = pitch_off + bend_semitones * (0.5 - 0.5 * np.cos(np.pi * s))
    f_t = f0 * (2.0 ** (pitch_off / 12.0))
    ph = 2.0 * np.pi * np.cumsum(f_t) / SR

    # Rich low fundamental + strong 2nd/3rd warm wood harmonics + decaying bright upper overtones
    sig = np.zeros(n, dtype=np.float64)
    for h in range(1, 16):
        fh = f0 * h
        if fh > SR * 0.42:
            break
        # Paulownia cedar soundboard warmth around 90-260 Hz
        body_boost = 1.0 + 0.55 * math.exp(-0.5 * ((math.log2(max(40.0, fh) / 140.0)) * 1.4) ** 2)
        amp = (body_boost / (h ** 1.18)) * (1.25 if h in (1, 2) else 1.0)
        damp = 0.58 + 0.42 * (h ** 1.15)
        sig += amp * np.exp(-t * damp) * np.sin(h * ph + h * 0.25)

    # Crisp ivory tsume plectrum pluck transient (first 12 ms)
    pluck = fft_lowpass_1d(rng.standard_normal(n).astype(np.float32), 3400.0, slope=2.0)
    pluck = (pluck - fft_lowpass_1d(pluck, 500.0, slope=2.0)) * np.exp(-t * 110.0).astype(np.float32)

    att = (1.0 - np.exp(-t / 0.004)).astype(np.float32)
    out = sig.astype(np.float32) * att + pluck * (0.28 * vel)
    out = np.tanh(out * 0.85).astype(np.float32)
    fade = min(2048, n // 4)
    out[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)
    return (out * (vel ** 1.2) * 0.56).astype(np.float32)


def synth_kokyu_bowed(
    midi_note: float,
    dur_sec: float,
    vel: float = 0.72,
    glide_from: float = 0.0,
    vibrato_hz: float = 4.9,
    vibrato_cents: float = 18.0,
    eerie: bool = False,
    seed: int = 210,
) -> np.ndarray:
    """
    Kokyu (胡弓) — Traditional Japanese 3/4-string bowed spike lute (the ONLY native
    bowed instrument in Japan!). Produces a fragile, haunting, weeping silk-bowed timbre
    with cat-skin/wood body formants and expressive vibrato. Returns mono float32.
    """
    rng = np.random.default_rng(seed)
    rel = 0.65
    n = max(256, int(round((dur_sec + rel) * SR)))
    t = np.arange(n, dtype=np.float64) / SR
    f0 = midi_to_hz(midi_note)

    # Expressive portamento glide + delayed weeping vibrato
    g_off = glide_from * np.exp(-t / 0.22) if abs(glide_from) > 0.01 else 0.0
    vib_env = np.clip((t - 0.28) / 0.35, 0.0, 1.0)
    vib = vib_env * (vibrato_cents / 100.0) * np.sin(2.0 * np.pi * vibrato_hz * t)
    if eerie:
        vib = vib + 0.08 * np.sin(2.0 * np.pi * 0.7 * t)
    f_t = f0 * (2.0 ** ((g_off + vib) / 12.0))
    ph = 2.0 * np.pi * np.cumsum(f_t) / SR

    # Silk-string bowed sawtooth spectrum shaped by small Kokyu skin-body formant (~680 Hz & ~1950 Hz)
    sig = np.zeros(n, dtype=np.float64)
    for h in range(1, 15):
        fh = f0 * h
        if fh > SR * 0.42:
            break
        fm1 = math.exp(-0.5 * ((math.log2(max(80.0, fh) / 680.0)) * 2.0) ** 2)
        fm2 = math.exp(-0.5 * ((math.log2(max(80.0, fh) / 1950.0)) * 2.2) ** 2)
        amp = (0.45 + 0.95 * fm1 + 0.65 * fm2) / (h ** 1.08)
        sig += amp * np.sin(h * ph + 0.3 * h)

    # Horsehair bow rosin whisper (subtle organic friction texture!)
    rosin = fft_lowpass_1d(rng.standard_normal(n).astype(np.float32), 4200.0, slope=2.0)
    rosin = rosin - fft_lowpass_1d(rosin, 1200.0, slope=2.0)

    # Smooth bowed attack & decay
    env = np.ones(n, dtype=np.float32)
    na = min(n, max(1, int((0.45 if eerie else 0.22) * SR)))
    env[:na] = 0.5 - 0.5 * np.cos(np.pi * np.linspace(0.0, 1.0, na, dtype=np.float32))
    nh = min(n, int(round(dur_sec * SR)))
    if n > nh:
        env[nh:] = env[nh - 1] * np.exp(-4.2 * np.linspace(0.0, 1.0, n - nh, dtype=np.float32))
        fade = min(128, n - nh)
        env[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)

    out = sig.astype(np.float32) * 0.52 + rosin * (0.14 if eerie else 0.08)
    out = fft_lowpass_1d(out, 4200.0 if eerie else 4800.0, slope=2.0)
    return (out * env * (vel ** 1.2) * 0.42).astype(np.float32)


def synth_ryuteki(
    midi_note: float,
    dur_sec: float,
    vel: float = 0.74,
    glide_from: float = -1.0,
    seed: int = 230,
) -> np.ndarray:
    """
    Ryuteki (龍笛 — "Dragon Flute") — Imperial Gagaku 7-hole bamboo transverse flute.
    Warmer, woodier, more noble and sweeping than the piercing Nohkan, with expressive
    initial pitch bend and silky bamboo breath tone. Returns mono float32.
    """
    rng = np.random.default_rng(seed)
    rel = 0.45
    n = max(256, int(round((dur_sec + rel) * SR)))
    t = np.arange(n, dtype=np.float64) / SR
    f0 = midi_to_hz(midi_note)

    g_off = glide_from * np.exp(-t / 0.16)
    vib = np.clip((t - 0.22) / 0.30, 0.0, 1.0) * 0.16 * np.sin(2.0 * np.pi * 5.2 * t)
    ph = 2.0 * np.pi * np.cumsum(f0 * (2.0 ** ((g_off + vib) / 12.0))) / SR

    # Pure warm cylindrical bamboo flute overtones
    sig = (
        1.00 * np.sin(ph)
        + 0.42 * np.sin(2.0 * ph + 0.3)
        + 0.16 * np.sin(3.0 * ph + 0.9)
        + 0.06 * np.sin(4.0 * ph)
    )
    # Soft bamboo embouchure breath
    noise = rng.standard_normal(n).astype(np.float32)
    air = fft_lowpass_1d(noise, min(SR * 0.42, f0 * 2.4), slope=2.0) - fft_lowpass_1d(noise, max(200.0, f0 * 0.6), slope=2.0)
    air_env = (0.28 + 0.72 * np.exp(-t * 9.0)).astype(np.float32)

    env = np.ones(n, dtype=np.float32)
    na = min(n, max(1, int(0.11 * SR)))
    env[:na] = np.linspace(0.0, 1.0, na, dtype=np.float32) ** 1.2
    nh = min(n, int(round(dur_sec * SR)))
    if n > nh:
        env[nh:] = np.exp(-4.8 * np.linspace(0.0, 1.0, n - nh, dtype=np.float32))
        fade = min(128, n - nh)
        env[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)

    out = sig.astype(np.float32) * 0.56 + air * air_env * 0.18
    return (out * env * (vel ** 1.2) * 0.46).astype(np.float32)


def synth_horagai_conch(
    midi_note: float = 48.0,
    dur_sec: float = 4.6,
    vel: float = 0.85,
    seed: int = 250,
) -> np.ndarray:
    """
    Horagai (法螺貝) — Traditional Samurai / Yamabushi Conch Shell War Horn!
    Deep, resonant, ominous brassy-organic call that swells up from a fifth below
    into a fierce sustained roar and drops off naturally. Returns stereo (N, 2).
    """
    rng = np.random.default_rng(seed)
    n = max(512, int(round(dur_sec * SR)))
    t = np.arange(n, dtype=np.float64) / SR
    f_main = midi_to_hz(midi_note)

    # Classic Yamabushi conch call contour: starts low (-4 semitones) -> swells up to target -> slight wild quiver -> tail drop!
    rise = -4.0 * np.exp(-t / 0.55)
    drop_t = np.clip((t - (dur_sec - 0.85)) / 0.85, 0.0, 1.0)
    tail_drop = -2.2 * (drop_t ** 2)
    quiver = 0.14 * np.sin(2.0 * np.pi * 4.4 * t) * np.clip((t - 0.6) / 0.5, 0.0, 1.0)
    f_t = f_main * (2.0 ** ((rise + tail_drop + quiver) / 12.0))
    ph = 2.0 * np.pi * np.cumsum(f_t) / SR

    # Spiral shell cavity brassy harmonics
    sig = np.zeros(n, dtype=np.float64)
    for h in range(1, 14):
        fh = f_main * h
        if fh > SR * 0.42:
            break
        # Warm horn bell resonance around 350-900 Hz
        shell_res = 0.5 + 1.1 * math.exp(-0.5 * ((math.log2(max(60.0, fh) / 520.0)) * 1.6) ** 2)
        amp = shell_res / (h ** 0.92)
        sig += amp * np.sin(h * ph + 0.15 * h)

    # Organic breath roar inside shell
    breath = fft_lowpass_1d(rng.standard_normal(n).astype(np.float32), 1800.0, slope=2.0)
    breath = breath - fft_lowpass_1d(breath, 260.0, slope=2.0)

    # Swelling war-call envelope
    env = np.ones(n, dtype=np.float32)
    na = min(n, int(0.65 * SR))
    env[:na] = (0.5 - 0.5 * np.cos(np.pi * np.linspace(0.0, 1.0, na, dtype=np.float32)))
    nr = min(n // 2, int(0.95 * SR))
    env[-nr:] = np.linspace(1.0, 0.0, nr, dtype=np.float32) ** 1.6

    mono = np.tanh((sig.astype(np.float32) * 0.55 + breath * 0.14) * 1.15) * env
    mono = fft_lowpass_1d(mono, 2600.0, slope=2.0) * (vel ** 1.15) * 0.50
    # Subtle wide shell stereo reflection
    right = np.roll(mono, 32) * 0.95
    return np.stack([mono, right], axis=1).astype(np.float32)


def synth_odaiko(freq_hz: float = 58.0, vel: float = 0.88, dur_sec: float = 1.4, seed: int = 270) -> np.ndarray:
    """
    O-daiko (大太鼓) — Massive cedar-barrel Japanese bass war drum.
    Chest-shaking 45-90 Hz leather thump + downward pitch bend + wooden bachi impact!
    """
    rng = np.random.default_rng(seed)
    n = max(256, int(round(dur_sec * SR)))
    t = np.arange(n, dtype=np.float64) / SR
    # Heavy stretched bullhide pitch drop on impact!
    f_t = freq_hz * (1.0 + 0.85 * np.exp(-t * 20.0))
    ph = 2.0 * np.pi * np.cumsum(f_t) / SR
    body = (
        1.00 * np.sin(ph) * np.exp(-t * 3.2)
        + 0.45 * np.sin(1.59 * ph) * np.exp(-t * 6.5)
        + 0.25 * np.sin(2.14 * ph) * np.exp(-t * 11.0)
    )
    # Heavy oak bachi beater slap on hide
    slap = fft_lowpass_1d(rng.standard_normal(n).astype(np.float32), 2200.0, slope=2.0) * np.exp(-t * 65.0).astype(np.float32)
    out = np.tanh((body.astype(np.float32) * 0.92 + slap * 0.55) * (1.1 + 0.4 * vel))
    fade = min(1024, n // 4)
    out[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)
    return (out * (vel ** 1.1) * 0.78).astype(np.float32)


def synth_okedo_daiko(freq_hz: float = 148.0, rim: bool = False, vel: float = 0.80, seed: int = 275) -> np.ndarray:
    """
    Okedo-daiko (桶胴太鼓) — Nimble rope-laced mid-register taiko for syncopated Kumi-Daiko grooves.
    """
    rng = np.random.default_rng(seed)
    n = int(round((0.18 if rim else 0.42) * SR))
    t = np.arange(n, dtype=np.float64) / SR
    if rim:
        sig = np.sin(2.0 * np.pi * 1120.0 * t) * np.exp(-t * 42.0) + 0.5 * np.sin(2.0 * np.pi * 2280.0 * t) * np.exp(-t * 60.0)
        clk = fft_lowpass_1d(rng.standard_normal(n).astype(np.float32), 6200.0, slope=2.0) * np.exp(-t * 150.0).astype(np.float32)
        return (np.tanh((sig.astype(np.float32) * 0.55 + clk * 0.55) * 1.2) * (vel ** 1.15) * 0.48).astype(np.float32)
    f_t = freq_hz * (1.0 + 0.55 * np.exp(-t * 34.0))
    ph = 2.0 * np.pi * np.cumsum(f_t) / SR
    body = np.sin(ph) * np.exp(-t * 9.5) + 0.42 * np.sin(1.60 * ph) * np.exp(-t * 16.0)
    hit = fft_lowpass_1d(rng.standard_normal(n).astype(np.float32), 3800.0, slope=2.0) * np.exp(-t * 95.0).astype(np.float32)
    out = np.tanh((body.astype(np.float32) * 0.85 + hit * 0.45) * 1.25)
    return (out * (vel ** 1.15) * 0.66).astype(np.float32)


def synth_chappa(open_cym: bool = False, vel: float = 0.70, seed: int = 285) -> np.ndarray:
    """
    Chappa (チャッパ) — Traditional Japanese brass hand cymbals (replaces Western hi-hats/crashes!).
      open_cym=False -> crisp closed 'chish!' rhythmic Kumi-Daiko shimmer
      open_cym=True  -> bright crashing 'kashaan!' battle accent
    """
    rng = np.random.default_rng(seed)
    dur = 1.45 if open_cym else 0.16
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    # Dense cluster of inharmonic bronze cymbal partials (2.8 kHz .. 11 kHz)
    freqs = [2840, 3290, 3810, 4420, 5130, 5890, 6720, 7640, 8680, 9750]
    sig = np.zeros(n, dtype=np.float64)
    damp_base = 2.6 if open_cym else 26.0
    for i, f in enumerate(freqs):
        sig += (0.85 ** i) * np.exp(-t * (damp_base + i * (0.45 if open_cym else 3.2))) * np.sin(
            2.0 * np.pi * f * rng.uniform(0.985, 1.015) * t + rng.uniform(0, 6.28)
        )
    # Metallic splash noise
    nz = rng.standard_normal(n).astype(np.float32)
    splash = (fft_lowpass_1d(nz, 11500.0, slope=2.0) - fft_lowpass_1d(nz, 3200.0, slope=2.0)) * np.exp(-t * (3.2 if open_cym else 32.0)).astype(np.float32)
    out = sig.astype(np.float32) * 0.25 + splash * (0.42 if open_cym else 0.34)
    fade = min(1024, n // 4)
    out[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)
    return (out * (vel ** 1.2) * (0.48 if open_cym else 0.36)).astype(np.float32)


def synth_dora_gong(freq_hz: float = 98.0, dur_sec: float = 9.0, vel: float = 0.85, seed: int = 290) -> np.ndarray:
    """
    Dora (銅鑼) — Large Japanese bronze war/kabuki gong with dramatic delayed shimmer swell
    and roaring dark metallic wash (stereo).
    """
    rng = np.random.default_rng(seed)
    n = int(round(dur_sec * SR))
    t = np.arange(n, dtype=np.float64) / SR
    # Characteristic gong nonlinear 'bloom': dark fundamental immediately, bright metallic crash blooms 0.15s..1.2s!
    ratios = [1.0, 1.38, 1.77, 2.31, 2.89, 3.64, 4.52, 5.71, 7.12, 9.05, 11.4]
    out = np.zeros((n, 2), dtype=np.float32)
    bloom = (1.0 - np.exp(-t / 0.32)) * np.exp(-t * 0.42)
    for i, r in enumerate(ratios):
        f = freq_hz * r
        if f > SR * 0.44:
            continue
        env = np.exp(-t * (0.28 + 0.14 * i)) * (1.0 if i < 2 else (0.35 + 0.85 * bloom))
        w_l = (0.78 ** i) * env * np.sin(2.0 * np.pi * f * t + rng.uniform(0, 6.28))
        w_r = (0.78 ** i) * env * np.sin(2.0 * np.pi * (f * 1.004) * t + rng.uniform(0, 6.28))
        out[:, 0] += w_l.astype(np.float32)
        out[:, 1] += w_r.astype(np.float32)
    # Filtered metallic noise wash
    nz = rng.standard_normal((n, 2)).astype(np.float32)
    for ch in range(2):
        wash = fft_lowpass_1d(nz[:, ch], 6200.0, slope=2.0) - fft_lowpass_1d(nz[:, ch], 420.0, slope=2.0)
        out[:, ch] += wash * (0.25 * (0.3 + 0.7 * bloom) * np.exp(-t * 0.55)).astype(np.float32)

    fade = min(4096, n // 4)
    out[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)[:, None]
    return (out * (vel ** 1.15) * 0.34).astype(np.float32)


def synth_mokugyo(freq_hz: float = 420.0, vel: float = 0.70, seed: int = 295) -> np.ndarray:
    """
    Mokugyo (木魚) — Hollow carved Buddhist temple wooden fish drum ('pok!').
    Haunting, meditative, and deeply iconic in Japanese temple horror.
    """
    rng = np.random.default_rng(seed)
    n = int(round(0.28 * SR))
    t = np.arange(n, dtype=np.float64) / SR
    sig = (
        1.00 * np.sin(2.0 * np.pi * freq_hz * t) * np.exp(-t * 24.0)
        + 0.48 * np.sin(2.0 * np.pi * (freq_hz * 1.94) * t + 0.4) * np.exp(-t * 38.0)
        + 0.20 * np.sin(2.0 * np.pi * (freq_hz * 3.12) * t) * np.exp(-t * 58.0)
    )
    tap = fft_lowpass_1d(rng.standard_normal(n).astype(np.float32), 2600.0, slope=2.0) * np.exp(-t * 140.0).astype(np.float32)
    out = sig.astype(np.float32) * 0.72 + tap * 0.28
    return (out * (vel ** 1.15) * 0.52).astype(np.float32)


def synth_tsugaru_tataki(midi_note: float, dur_sec: float = 0.55, vel: float = 0.85, seed: int = 310) -> np.ndarray:
    """
    Tsugaru Shamisen 'Tataki' (叩き) — Fierce percussive bachi skin strike + buzzing sawari string!
    """
    rng = np.random.default_rng(seed)
    n = max(256, int(round(dur_sec * SR)))
    t = np.arange(n, dtype=np.float64) / SR
    f0 = midi_to_hz(midi_note)
    f_t = f0 * (2.0 ** ((18.0 * vel * np.exp(-t * 22.0)) / 1200.0))
    ph = 2.0 * np.pi * np.cumsum(f_t) / SR
    sig = np.zeros(n, dtype=np.float64)
    for h in range(1, 16):
        if f0 * h > SR * 0.43:
            break
        amp = (1.0 / (h ** 0.92)) * (1.35 if 4 <= h <= 10 else 1.0)
        sig += amp * np.exp(-t * (2.4 + 0.45 * h)) * np.sin(h * ph + 0.2 * h)
    # Taut dog/cat-skin 'tataki' snap from the heavy ivory bachi!
    skin = (
        0.55 * np.sin(2.0 * np.pi * 340.0 * t) * np.exp(-t * 48.0)
        + fft_lowpass_1d(rng.standard_normal(n).astype(np.float32), 5600.0, slope=2.0) * np.exp(-t * 115.0) * 0.52
    )
    out = np.tanh((sig.astype(np.float32) * 0.65 + skin.astype(np.float32)) * 1.35)
    fade = min(512, n // 4)
    out[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)
    return (out * (vel ** 1.15) * 0.48).astype(np.float32)


if __name__ == "__main__":
    checks = [
        ("jushichigen", synth_jushichigen_bass(38)),
        ("kokyu", synth_kokyu_bowed(69, 2.0)),
        ("ryuteki", synth_ryuteki(74, 2.0)),
        ("horagai", synth_horagai_conch(48, 3.5)),
        ("odaiko", synth_odaiko(58.0)),
        ("okedo", synth_okedo_daiko()),
        ("chappa_cl", synth_chappa(False)),
        ("chappa_op", synth_chappa(True)),
        ("dora", synth_dora_gong()),
        ("mokugyo", synth_mokugyo()),
        ("tataki", synth_tsugaru_tataki(62)),
    ]
    for name, arr in checks:
        print(f"  {name:14s} shape={arr.shape} peak={float(np.max(np.abs(arr))):.3f}")
