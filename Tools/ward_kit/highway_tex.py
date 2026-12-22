# highway_tex.py - seamless textures for the highway kit (Dec 22 2026)
#   Paint  : painted metal, dusty, a few small chips (cars, signs, doors, shelves)
#   Panel  : ribbed wall panels, rain streaks, a little rust at the foot of the ribs
#   Road_A/B : see-through layer for the road top (48 x 48 studs): worn lane paint, cracks, tar seams, tyre bands, stains
#   Shoulder : see-through dirt layer for the hard shoulder (16 x 48 studs, dirt gathers at u = 1)
import numpy as np, os
from PIL import Image, ImageDraw, ImageFilter
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "Assets", "Props", "Highway", "tex")
os.makedirs(OUT, exist_ok=True)
N = 1024
R = np.random.default_rng(22)


def noise(beta, n=N, sx=1.0, sy=1.0, seed=None):
    """seamless coloured noise 0..1 (sx, sy stretch)"""
    r = np.random.default_rng(seed) if seed is not None else R
    fy = np.fft.fftfreq(n)[:, None] * sy; fx = np.fft.fftfreq(n)[None, :] * sx
    f = np.sqrt(fx * fx + fy * fy); f[0, 0] = 1
    a = np.real(np.fft.ifft2(np.fft.fft2(r.standard_normal((n, n))) / f ** beta))
    a = (a - a.mean()) / a.std()
    return np.clip(a * 0.18 + 0.5, 0, 1)


def normal(h, k):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k
    n = np.stack([-dx, dy, np.ones_like(h)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n * 0.5 + 0.5


def save(name, a):
    a = np.clip(a, 0, 1)
    Image.fromarray((a * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, name + ".png"))


def smooth(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def blobs(n, r0, r1, soft=1.2):
    im = Image.new("L", (N, N), 0); d = ImageDraw.Draw(im)
    for _ in range(n):
        x, y, r = R.uniform(0, N), R.uniform(0, N), R.uniform(r0, r1)
        pts = [(r * R.uniform(0.5, 1.2) * np.cos(t), r * R.uniform(0.5, 1.2) * np.sin(t)) for t in np.linspace(0, 6.28, 9)[:-1]]
        for ox in (-N, 0, N):
            for oy in (-N, 0, N): d.polygon([(x + px + ox, y + py + oy) for px, py in pts], fill=255)
    return np.asarray(im.filter(ImageFilter.GaussianBlur(soft)), float) / 255


def mix(a, b, m): return a * (1 - m[..., None]) + np.asarray(b) * m[..., None]


yy, xx = np.mgrid[0:N, 0:N] / N
# ---------------------------------------------------------------- Paint
dust = noise(1.9, seed=1); streak = noise(1.1, sx=0.03, sy=1.0, seed=2); fine = noise(0.4, seed=3)
v = 0.93 - 0.10 * smooth(dust, 0.45, 0.85) - 0.10 * smooth(streak, 0.55, 0.9) + (fine - 0.5) * 0.04
col = np.stack([v, v * 0.985, v * 0.955], -1)
chip = np.maximum(blobs(9, 3, 8), blobs(26, 1.2, 3))
edge = np.clip(np.asarray(Image.fromarray((chip * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(5)), float) / 255 * 1.6, 0, 1)
run = np.zeros((N, N))
for i in range(1, 60): run = np.maximum(run, np.roll(chip, i, 0) * (1 - i / 60) * 0.35)
col = mix(col, [0.52, 0.36, 0.25], np.clip(run, 0, 1)); col = mix(col, [0.45, 0.27, 0.17], edge * 0.55); col = mix(col, [0.30, 0.17, 0.11], chip)
save("Paint_color", col); save("Paint_normal", normal(fine * 0.05 + dust * 0.4 - chip * 0.6, 3)); save("Paint_rough", 0.42 + 0.35 * smooth(dust, 0.3, 0.8) + 0.4 * chip)
# ---------------------------------------------------------------- Panel: 8 ribs over 8 studs, one joint line
u = (xx * 8) % 1.0
rib = smooth(u, 0.0, 0.14) * (1 - smooth(u, 0.62, 0.76))
joint = np.exp(-((yy - 0.5) / 0.0035) ** 2)
streak2 = noise(1.2, sx=0.02, sy=1.0, seed=5); dust2 = noise(1.8, seed=6)
v = 0.90 + 0.05 * rib - 0.16 * smooth(streak2, 0.52, 0.9) - 0.08 * smooth(dust2, 0.5, 0.9) - 0.35 * joint + (noise(0.4, seed=7) - 0.5) * 0.03
col = np.stack([v, v * 0.985, v * 0.95], -1)
low = smooth(yy, 0.40, 0.5) * (yy < 0.503) * smooth(noise(1.5, sx=0.2, sy=1, seed=8), 0.55, 0.8) * 0.5
col = mix(col, [0.44, 0.27, 0.17], np.clip(low, 0, 1))
scr = np.zeros((N, N))
for i in range(8):
    cx, cy = int((i + 0.38) * N / 8), int(0.52 * N); Y, X = np.ogrid[:N, :N]; scr = np.maximum(scr, ((X - cx) ** 2 + (Y - cy) ** 2 < 16).astype(float))
col = mix(col, [0.32, 0.26, 0.22], scr)
save("Panel_color", col); save("Panel_normal", normal(rib * 9 - joint * 4 + scr * 2, 0.6)); save("Panel_rough", 0.55 + 0.25 * smooth(dust2, 0.3, 0.8))


# ---------------------------------------------------------------- Road (u across 48 studs, v along 48)
def crack_layer(seed, n, w):
    r = np.random.default_rng(seed); im = Image.new("L", (N * 2, N * 2), 0); d = ImageDraw.Draw(im)
    for _ in range(n):
        x, y, a = r.uniform(0, 2 * N), r.uniform(0, 2 * N), r.uniform(0, 6.28); pts = [(x, y)]
        for _ in range(r.integers(20, 60)):
            a += r.normal(0, 0.45); x += np.cos(a) * 16; y += np.sin(a) * 16; pts.append((x, y))
            if r.random() < 0.06:
                bx, by, ba = x, y, a + r.choice([-1, 1]) * 1.0; bp = [(bx, by)]
                for _ in range(r.integers(5, 16)): ba += r.normal(0, 0.5); bx += np.cos(ba) * 13; by += np.sin(ba) * 13; bp.append((bx, by))
                for ox in (-2 * N, 0, 2 * N):
                    for oy in (-2 * N, 0, 2 * N): d.line([(p + ox, q + oy) for p, q in bp], fill=170, width=w)
        for ox in (-2 * N, 0, 2 * N):
            for oy in (-2 * N, 0, 2 * N): d.line([(p + ox, q + oy) for p, q in pts], fill=255, width=w)
    return np.asarray(im.resize((N, N), Image.LANCZOS), float) / 255


def road(name, seed):
    st = 48.0; X = xx * st - st / 2; Y = yy * st
    wear = noise(1.4, seed=seed); fine = noise(0.5, seed=seed + 1); big = noise(2.0, seed=seed + 2)
    rgb = np.zeros((N, N, 3)); al = np.zeros((N, N))

    def over(c, a):
        nonlocal rgb, al
        a = np.clip(a, 0, 1); na = a + al * (1 - a)
        rgb = np.where(na[..., None] > 1e-4, (np.asarray(c) * a[..., None] + rgb * (al * (1 - a))[..., None]) / np.maximum(na, 1e-4)[..., None], rgb); al = na
    # dust and big light patches, tyre bands in each lane
    over([0.42, 0.38, 0.32], 0.16 * smooth(big, 0.52, 0.8))
    for c in (-18, -6, 6, 18):
        for s in (-2.4, 2.4): over([0.03, 0.03, 0.035], 0.30 * np.exp(-((X - c - s) / 1.0) ** 2) * (0.6 + 0.6 * fine))
        over([0.02, 0.02, 0.02], 0.22 * np.exp(-((X - c) / 1.1) ** 2) * smooth(noise(1.6, sx=0.25, sy=1, seed=seed + 9 + c), 0.45, 0.8))
    # repair patches with tar edges
    r = np.random.default_rng(seed + 50)
    for _ in range(2):
        cx, cy, w, h = r.uniform(-18, 18), r.uniform(8, 40), r.uniform(3, 6), r.uniform(4, 9)
        dx = np.abs(X - cx) - w / 2; dy = np.abs(Y - cy) - h / 2; dd = np.maximum(dx, dy) + (fine - 0.5) * 0.4
        over([0.075, 0.075, 0.08], 0.55 * (dd < 0)); over([0.02, 0.02, 0.022], 0.85 * np.exp(-(dd / 0.14) ** 2))
    # paint, worn through
    keep = smooth(wear + (fine - 0.5) * 0.7, 0.30, 0.47)
    white, yellow = [0.74, 0.73, 0.68], [0.70, 0.50, 0.14]

    def line(x0, w, c, on=None): m = (np.abs(X - x0) < w / 2).astype(float); over(c, 0.92 * m * keep * (1 if on is None else on))
    for s in (-1, 1): line(s * 22.8, 0.55, white); line(s * 0.55, 0.40, yellow)
    dash = ((Y % 24) > 7) & ((Y % 24) < 17)
    for s in (-1, 1): line(s * 12, 0.45, white, dash.astype(float))
    # cracks, sealed seams
    cr = crack_layer(seed + 3, 13, 3); over([0.03, 0.03, 0.03], cr * 0.85)
    seam = crack_layer(seed + 4, 3, 13); over([0.018, 0.018, 0.02], seam * 0.8)
    # joints
    for y0 in (0.0, 24.0): d = np.minimum(np.abs(Y - y0), 48 - np.abs(Y - y0)) + (fine - 0.5) * 0.12; over([0.02, 0.02, 0.02], 0.7 * np.exp(-(d / 0.12) ** 2))
    over([0.02, 0.018, 0.016], 0.55 * smooth(noise(1.9, seed=seed + 7), 0.72, 0.86))  # oil
    save(name, np.concatenate([rgb, al[..., None]], -1))


road("Road_A", 100); road("Road_B", 200)
# ---------------------------------------------------------------- Shoulder: dirt and grit gather at the outside
g = noise(1.5, seed=300); f2 = noise(0.4, seed=301); m = smooth(xx + (g - 0.5) * 0.9, 0.45, 1.05)
c = np.stack([0.30 + 0.12 * f2, 0.255 + 0.10 * f2, 0.20 + 0.08 * f2], -1)
cr = crack_layer(303, 9, 3); a = np.clip(0.85 * m * (0.65 + 0.6 * f2), 0, 1); c = mix(c, [0.05, 0.05, 0.05], cr); a = np.maximum(a, cr * 0.7)
save("Shoulder", np.concatenate([c, a[..., None]], -1))
# preview
im = Image.new("RGB", (1536, 1024), (70, 72, 76))
for i, n in enumerate(("Paint_color", "Panel_color", "Paint_normal", "Road_A", "Road_B", "Shoulder")):
    t = Image.open(os.path.join(OUT, n + ".png")).convert("RGBA").resize((512, 512)); im.paste(t, ((i % 3) * 512, (i // 3) * 512), t)
im.save(os.path.join(HERE, "preview", "_hk_tex.jpg"), quality=90)
print("done", os.listdir(OUT))

# ---------------------------------------------------------------- Lot: parking lots and forecourts, 48 x 48 studs, no lines
def lot(name, seed):
    rgb = np.zeros((N, N, 3)); al = np.zeros((N, N))
    def over(c, a):
        nonlocal rgb, al
        a = np.clip(a, 0, 1); na = a + al * (1 - a)
        rgb = np.where(na[..., None] > 1e-4, (np.asarray(c) * a[..., None] + rgb * (al * (1 - a))[..., None]) / np.maximum(na, 1e-4)[..., None], rgb); al = na
    f2 = noise(0.5, seed=seed + 1)
    over([0.40, 0.35, 0.28], 0.55 * smooth(noise(1.8, seed=seed), 0.55, 0.85) * (0.5 + f2))
    over([0.02, 0.018, 0.016], 0.6 * smooth(noise(1.9, seed=seed + 2), 0.70, 0.86))
    over([0.03, 0.03, 0.03], crack_layer(seed + 3, 16, 3) * 0.85); over([0.018, 0.018, 0.02], crack_layer(seed + 4, 3, 12) * 0.75)
    g = smooth(noise(1.3, seed=seed + 5), 0.62, 0.72) * crack_layer(seed + 3, 16, 9); over([0.16, 0.20, 0.09], np.clip(g * 1.3, 0, 0.9))
    save(name, np.concatenate([rgb, al[..., None]], -1))
lot("Lot", 400)
