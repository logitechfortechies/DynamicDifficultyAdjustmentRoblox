"""Tileable PBR materials for the Sanctuary (The Last Noobian).

Every map is seamless (built from FFT-filtered noise and periodic Worley cells), 1024 px,
so one texture set covers any surface by UV tiling. Output per material:
    out/tex/<name>_color.png  _normal.png (OpenGL, +Y up, what Roblox expects)
    out/tex/<name>_rough.png  _metal.png
Run:  python3 texgen.py [names...]
"""
import os, sys
import numpy as np
from PIL import Image
from scipy.spatial import cKDTree

N = 1024
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "out", "tex")
os.makedirs(OUT, exist_ok=True)

_freq = np.fft.fftfreq(N) * N
FX, FY = np.meshgrid(_freq, _freq)


def fbm(seed, beta=2.0, ax=1.0, ay=1.0, kmin=1.0, kmax=None):
    """Seamless fractal noise, 0..1. beta: spectral falloff (higher = smoother).
    ax/ay stretch frequencies (ay > ax gives streaks along x... use for grain)."""
    rng = np.random.default_rng(seed)
    F = np.fft.fft2(rng.standard_normal((N, N)))
    k = np.sqrt((FX * ax) ** 2 + (FY * ay) ** 2)
    k[0, 0] = 1.0
    amp = k ** (-beta / 2.0 * 2.0)  # power-law amplitude
    amp[k < kmin] = 0.0
    if kmax:
        amp *= np.exp(-((k / kmax) ** 2))
    amp[0, 0] = 0.0
    r = np.real(np.fft.ifft2(F * amp))
    r -= r.min()
    r /= r.max() + 1e-9
    return r


def worley(seed, count):
    """Periodic Worley: returns (F1, F2, cell_id) in pixels."""
    rng = np.random.default_rng(seed)
    pts = rng.random((count, 2)) * N
    tree = cKDTree(pts, boxsize=N)
    yy, xx = np.mgrid[0:N, 0:N]
    q = np.stack([xx.ravel() + 0.5, yy.ravel() + 0.5], axis=1) % N
    d, i = tree.query(q, k=2)
    return d[:, 0].reshape(N, N), d[:, 1].reshape(N, N), i[:, 0].reshape(N, N)


def blur(a, r):
    """Periodic gaussian blur via FFT (r in px)."""
    g = np.exp(-(FX ** 2 + FY ** 2) * (2 * np.pi ** 2) * (r / N) ** 2 * N ** 0)  # placeholder
    # proper: frequency response of gaussian with sigma r (pixels): exp(-2 pi^2 sigma^2 f^2), f in cycles/px
    f2 = (FX / N) ** 2 + (FY / N) ** 2
    g = np.exp(-2 * np.pi ** 2 * r ** 2 * f2)
    return np.real(np.fft.ifft2(np.fft.fft2(a) * g))


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def lerp(a, b, t):
    t = np.asarray(t)
    if t.ndim == 2 and np.ndim(a) >= 1 and (np.ndim(a) == 1 or np.asarray(a).ndim == 3):
        t = t[..., None]
    return a + (b - a) * t


def rgb(c):
    return np.array(c, dtype=np.float64) / 255.0


def normal_from_height(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5
    dy = (np.roll(h, 1, 0) - np.roll(h, -1, 0)) * 0.5  # image rows go down; +Y is up
    n = np.stack([-dx * strength, -dy * strength, np.ones_like(h)], axis=-1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n * 0.5 + 0.5


def save(name, color, height, rough, metal, nstrength):
    def u8(a):
        return (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)
    Image.fromarray(u8(color), "RGB").save(f"{OUT}/{name}_color.png")
    Image.fromarray(u8(normal_from_height(height, nstrength)), "RGB").save(f"{OUT}/{name}_normal.png")
    Image.fromarray(u8(rough), "L").save(f"{OUT}/{name}_rough.png")
    Image.fromarray(u8(metal if np.ndim(metal) else np.full((N, N), metal)), "L").save(f"{OUT}/{name}_metal.png")


# ---------------------------------------------------------------------------- stone
def granite_base(seed, tint=(132, 126, 114)):
    big = fbm(seed, 1.6, kmin=1, kmax=40)          # mottling
    mid = fbm(seed + 1, 1.2, kmin=8, kmax=200)
    speck = fbm(seed + 2, 0.4, kmin=150)             # grain speckle
    f1, f2, _ = worley(seed + 3, 70)
    pits = smooth(0.0, 6.0, f1)                      # small round pits
    # sparse, broken hairline cracks: only where a mask noise allows, so no crazy paving
    mask = smooth(0.62, 0.78, fbm(seed + 4, 1.4, kmin=2, kmax=40))
    crack = 1 - (1 - smooth(0.0, 1.3, f2 - f1)) * mask
    h = 0.45 * big + 0.3 * mid + 0.12 * speck + 0.08 * pits + 0.15 * crack
    h = (h - h.min()) / (h.max() - h.min())
    cavity = 1 - smooth(0.25, 0.7, blur(h, 3) - h + 0.5)  # low spots collect grime
    base = rgb(tint)
    col = base[None, None] * (0.62 + 0.5 * big[..., None]) * (0.86 + 0.26 * speck[..., None])
    col = lerp(col, rgb((70, 64, 56)), 0.35 * (1 - crack))       # dark cracks
    col = lerp(col, rgb((66, 62, 54)), 0.6 * cavity)            # grime
    lichen = smooth(0.78, 0.86, fbm(seed + 9, 1.1, kmin=6, kmax=120)) * smooth(0.4, 0.8, speck)
    col = lerp(col, rgb((176, 168, 130)), 0.45 * lichen)         # pale lichen spots
    rough = 0.82 + 0.12 * speck - 0.06 * big
    return col, h, rough, crack, big


def mat_stone(seed=11):
    col, h, rough, _, _ = granite_base(seed)
    save("stone", col, h, rough, 0.0, 10.0)


def mat_stone_moss(seed=21):
    col, h, rough, crack, big = granite_base(seed, (120, 118, 104))
    cover = fbm(seed + 5, 1.5, kmin=2, kmax=90)
    patches = smooth(0.42, 0.62, cover + 0.12 * (1 - crack))
    fuzz = fbm(seed + 6, 0.3, kmin=120)
    clump = fbm(seed + 7, 1.0, kmin=20, kmax=260)
    moss_c = lerp(rgb((52, 60, 34)), rgb((92, 100, 58)), clump * 0.8 + fuzz * 0.2)
    moss_c = lerp(moss_c, rgb((128, 124, 84)), smooth(0.7, 1.0, clump) * 0.35)  # dry tips
    m = patches[..., None]
    col = col * (1 - m) + moss_c * m
    h = h * (1 - patches * 0.6) + patches * (0.55 + 0.25 * fuzz + 0.2 * clump)
    rough = rough * (1 - patches) + patches * 0.97
    save("stone_moss", col, h, rough, 0.0, 10.0)


def mat_stone_blocks(seed=31):
    """Cut-stone masonry, 4 courses per tile, blocks of random width, offset per course."""
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float64)
    rows = 4
    rh = N / rows
    edge = np.full((N, N), 999.0)
    bid = np.zeros((N, N), int)
    k = 0
    for r in range(rows):
        y0 = r * rh
        widths = []
        while sum(widths) < N:
            widths.append(rng.uniform(0.55, 1.15) * rh * 1.6)
        widths = np.array(widths) * (N / sum(widths))
        start = rng.uniform(0, N)
        xs = (start + np.concatenate([[0], np.cumsum(widths)[:-1]])) % N
        inrow = (yy >= y0) & (yy < y0 + rh)
        for j, (x0, w) in enumerate(zip(xs, widths)):
            dx = (xx - x0) % N
            m = inrow & (dx < w)
            d = np.minimum.reduce([dx, w - dx, yy - y0, y0 + rh - yy])
            edge = np.where(m, d, edge)
            bid = np.where(m, k, bid)
            k += 1
    jit = rng.random(k)
    face = fbm(seed + 1, 1.3, kmin=4, kmax=160)
    speck = fbm(seed + 2, 0.4, kmin=150)
    bevel = smooth(2.0, 14.0, edge)
    mortar = 1 - smooth(1.0, 4.5, edge)
    h = bevel * (0.75 + 0.25 * face) + 0.06 * speck + (jit[bid] - 0.5) * 0.08 * bevel
    tone = 0.85 + 0.25 * jit[bid]
    col = rgb((134, 128, 116))[None, None] * tone[..., None] * (0.85 + 0.2 * face[..., None]) * (0.92 + 0.14 * speck[..., None])
    col = lerp(col, rgb((92, 88, 78)), mortar * 0.85)
    moss = smooth(0.55, 0.7, fbm(seed + 4, 1.4, kmin=3, kmax=80)) * (0.4 + 0.6 * mortar)
    col = lerp(col, rgb((70, 82, 40)), moss * 0.7)
    rough = 0.86 + 0.1 * speck + 0.04 * mortar
    save("stone_blocks", col, h, rough, 0.0, 9.0)


# ----------------------------------------------------------------------------- wood
def grain_field(seed):
    """Wood grain running along V (texture rows = across, columns = along? -> along image Y)."""
    streak = fbm(seed, 1.0, ax=1.0, ay=18.0, kmin=2, kmax=300)    # long fibres along Y
    rings = fbm(seed + 1, 1.6, ax=1.0, ay=10.0, kmin=1, kmax=40)
    xx = np.arange(N)[None, :] * np.ones((N, 1))
    ringline = 0.5 + 0.5 * np.sin((xx / N * 2 * np.pi * 9) + rings * 14.0)
    knots_f1, _, _ = worley(seed + 2, 6)
    knots = 1 - smooth(4, 26, knots_f1)
    return streak, ringline, knots


def mat_wood(seed=41):
    streak, ring, knots = grain_field(seed)
    weather = fbm(seed + 5, 1.4, kmin=2, kmax=60)
    col = lerp(rgb((92, 70, 52)), rgb((128, 104, 80)), 0.55 * ring + 0.45 * streak)
    col = lerp(col, rgb((60, 46, 36)), knots * 0.8)
    col = lerp(col, rgb((118, 112, 104)), smooth(0.55, 0.9, weather) * 0.5)  # silvered weathering
    crack = 1 - smooth(0.0, 0.035, np.abs(fbm(seed + 7, 1.2, ax=1, ay=30, kmin=3, kmax=200) - 0.5))
    col = lerp(col, rgb((40, 32, 26)), crack * 0.7)
    h = 0.5 * streak + 0.35 * ring - 0.4 * crack + 0.2 * knots
    rough = 0.78 + 0.12 * weather + 0.1 * crack
    save("wood", col, h, rough, 0.0, 5.0)


def lacquer(name, seed, paint, under=(96, 70, 50)):
    streak, ring, knots = grain_field(seed)
    wear_n = fbm(seed + 3, 1.3, kmin=3, kmax=120)
    chips_f1, chips_f2, _ = worley(seed + 4, 90)
    chips = smooth(0.62, 0.72, wear_n) * (1 - smooth(10, 30, chips_f1))
    wear = np.clip(smooth(0.66, 0.8, wear_n) + chips, 0, 1)
    dirt = fbm(seed + 6, 1.2, ax=1, ay=6, kmin=1, kmax=60)            # vertical rain streaks
    p = rgb(paint)[None, None] * (0.88 + 0.16 * fbm(seed + 8, 1.6, kmin=2, kmax=50)[..., None])
    p = lerp(p, p * 0.62, smooth(0.5, 0.95, dirt) * 0.7)
    p = lerp(p, rgb((150, 140, 120)), smooth(0.8, 1.0, wear_n) * 0.25)  # sun-faded
    wood = lerp(rgb(under), rgb((60, 44, 32)), 0.5 * ring + 0.3 * knots)
    col = lerp(p, wood, wear)
    h = 0.6 * (1 - wear) + 0.25 * streak * wear + 0.1 * ring
    rough = lerp(0.42 + 0.2 * dirt, 0.85, wear)
    save(name, col, h, rough, 0.0, 4.0)


# ---------------------------------------------------------------------------- other
def mat_plaster(seed=61):
    big = fbm(seed, 1.7, kmin=1, kmax=30)
    fine = fbm(seed + 1, 0.6, kmin=60)
    rain = fbm(seed + 2, 1.2, ax=1, ay=8, kmin=1, kmax=80)
    f1, f2, _ = worley(seed + 3, 40)
    cracks = 1 - smooth(0.0, 1.6, f2 - f1)
    cracks *= smooth(0.6, 0.8, fbm(seed + 4, 1.5, kmin=1, kmax=30))
    col = rgb((222, 210, 188))[None, None] * (0.9 + 0.1 * big[..., None]) * (0.96 + 0.06 * fine[..., None])
    col = lerp(col, rgb((150, 136, 110)), smooth(0.55, 0.95, rain) * 0.45)
    col = lerp(col, rgb((110, 98, 82)), cracks * 0.7)
    h = 0.3 * big + 0.5 * fine - 0.6 * cracks
    rough = 0.9 + 0.08 * fine
    save("plaster", col, h, rough, 0.0, 3.0)


def mat_roof_tile(seed=71):
    """Glazed clay kawara, dark slate blue-grey. Geometry carries the tile shapes."""
    big = fbm(seed, 1.5, kmin=1, kmax=40)
    fine = fbm(seed + 1, 0.5, kmin=80)
    rain = fbm(seed + 2, 1.2, ax=1, ay=7, kmin=1, kmax=80)
    lichen = smooth(0.74, 0.84, fbm(seed + 3, 1.2, kmin=4, kmax=120))
    col = rgb((74, 82, 94))[None, None] * (0.82 + 0.3 * big[..., None]) * (0.95 + 0.08 * fine[..., None])
    col = lerp(col, rgb((52, 56, 60)), smooth(0.5, 0.95, rain) * 0.5)
    col = lerp(col, rgb((150, 150, 120)), lichen * 0.55)
    h = 0.4 * big + 0.4 * fine + 0.3 * lichen
    rough = 0.48 + 0.25 * rain + 0.3 * lichen
    save("roof_tile", col, h, rough, 0.0, 3.0)


def mat_paper(seed=81):
    fib = fbm(seed, 0.5, ax=1, ay=3, kmin=40)
    big = fbm(seed + 1, 1.6, kmin=1, kmax=20)
    col = rgb((240, 228, 204))[None, None] * (0.94 + 0.06 * fib[..., None]) * (0.95 + 0.05 * big[..., None])
    save("paper", col, 0.5 * fib, 0.95 + 0 * fib, 0.0, 1.5)


def mat_bronze(seed=91):
    big = fbm(seed, 1.4, kmin=2, kmax=80)
    fine = fbm(seed + 1, 0.6, kmin=80)
    pat = smooth(0.55, 0.8, big + 0.15 * fine)
    col = lerp(rgb((108, 82, 54)), rgb((78, 104, 92)), pat * 0.8)
    col = col * (0.85 + 0.2 * fine[..., None])
    metal = 1.0 - 0.9 * pat
    rough = 0.45 + 0.45 * pat
    save("bronze", col, 0.5 * big + 0.3 * fine + 0.2 * pat, rough, metal, 3.0)


MATS = {
    "stone": mat_stone,
    "stone_moss": mat_stone_moss,
    "stone_blocks": mat_stone_blocks,
    "wood": mat_wood,
    "lacquer_red": lambda: lacquer("lacquer_red", 51, (150, 66, 44)),
    "lacquer_blue": lambda: lacquer("lacquer_blue", 55, (70, 84, 112), under=(80, 66, 54)),
    "lacquer_black": lambda: lacquer("lacquer_black", 57, (40, 36, 34), under=(84, 64, 48)),
    "plaster": mat_plaster,
    "roof_tile": mat_roof_tile,
    "paper": mat_paper,
    "bronze": mat_bronze,
}

if __name__ == "__main__":
    names = sys.argv[1:] or list(MATS)
    for n in names:
        MATS[n]()
        print("built", n)
