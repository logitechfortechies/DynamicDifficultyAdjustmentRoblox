# fx_textures.py - spell VFX + environment-decal texture library (Dec 19 2026)
#   python fx_textures.py            -> Assets\SpellFX\tex\*.png
# Procedural, made here (numpy / scipy / PIL), no third-party art. Particle textures are white/grey with alpha so the
# spell colour comes from ParticleEmitter.Color / Beam.Color / Decal.Color3; ground decals carry their own colour.
import os, sys, math
import numpy as np
from scipy import ndimage
from scipy.spatial import cKDTree
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "Assets", "SpellFX", "tex")
os.makedirs(OUT, exist_ok=True)


def save(name, rgba):
    a = np.clip(rgba, 0, 1)
    Image.fromarray((a * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(OUT, name + ".png"))
    print("wrote", name, a.shape)


def layer(h, w, cy, cx, seed, oy=0.0, ox=0.0):
    g = np.random.default_rng(seed).random((cy, cx))
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    return ndimage.map_coordinates(g, [(yy / h) * cy + oy, (xx / w) * cx + ox], order=3, mode='grid-wrap')


def fbm(h, w, cells=4, octaves=5, seed=0, pers=0.5, aspect=(1, 1), oy=0.0, ox=0.0):
    s, a, tot = 0.0, 1.0, 0.0
    for i in range(octaves):
        c = cells * 2 ** i
        s = s + a * layer(h, w, max(1, int(c * aspect[0])), max(1, int(c * aspect[1])), seed + i * 31, oy * 2 ** i, ox * 2 ** i)
        tot += a
        a *= pers
    v = s / tot
    return (v - v.min()) / (v.max() - v.min() + 1e-9)


def ss(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def grid(n):
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    return (x + 0.5) / n * 2 - 1, (y + 0.5) / n * 2 - 1   # -1..1, y down


def white(alpha, lum=None):
    h, w = alpha.shape
    out = np.ones((h, w, 4), np.float32)
    if lum is not None:
        out[..., 0] = out[..., 1] = out[..., 2] = lum
    out[..., 3] = alpha
    return out


def colored(col, alpha):
    h, w = alpha.shape
    out = np.zeros((h, w, 4), np.float32)
    out[..., :3] = np.asarray(col, np.float32)
    out[..., 3] = alpha
    return out


def voronoi_edges(n, count, seed):
    """distance to the nearest cell border (F2 - F1) in 0..1 texture units, tileable"""
    r = np.random.default_rng(seed)
    pts = r.random((count, 2))
    tiles = np.concatenate([pts + [dx, dy] for dx in (-1, 0, 1) for dy in (-1, 0, 1)])
    tree = cKDTree(tiles)
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    q = np.stack([(x.ravel() + 0.5) / n, (y.ravel() + 0.5) / n], 1)
    d, _ = tree.query(q, k=2)
    return (d[:, 1] - d[:, 0]).reshape(n, n)


def atlas(frames, cols):
    fh, fw = frames[0].shape[:2]
    rows = math.ceil(len(frames) / cols)
    out = np.zeros((rows * fh, cols * fw, 4), np.float32)
    for i, f in enumerate(frames):
        r, c = divmod(i, cols)
        out[r * fh:(r + 1) * fh, c * fw:(c + 1) * fw] = f
    return out


def blur(a, s):
    return ndimage.gaussian_filter(a, s)


# =============================================================== PARTICLES
def fire_flip():
    """8x8 one-shot flame lick: born small, licks upward, breaks up and burns out (128 px frames)"""
    n = 128
    x, y = grid(n)
    v = (1 - y) / 2
    frames = []
    for i in range(64):
        t = i / 63
        n1 = fbm(n, n, 3, 5, 11, oy=t * 14.0)
        n2 = fbm(n, n, 6, 4, 23, oy=t * 26.0)
        xw = x + (n1 - 0.5) * 0.7 * v + (n2 - 0.5) * 0.25 * v
        grow = ss(0, 0.18, t)
        hgt = 0.62 + 0.36 * grow
        rel = np.clip(v / hgt, 0, 1)
        width = 0.78 * (1 - rel) ** 0.55 * (0.6 + 0.4 * grow) + 1e-3
        shape = np.exp(-(xw / width) ** 2) * ss(0.0, 0.06, v) * (v < hgt)
        dens = shape * (0.45 + 0.55 * n2)
        th = 0.04 + 0.55 * ss(0.35, 1.0, t)
        a = ss(th, th + 0.35, dens) * (1 - ss(0.8, 1.0, t))
        lum = 0.55 + 0.45 * ss(0.35, 0.95, dens)
        frames.append(white(a, lum))
    save("fx_fire_flip8", atlas(frames, 8))


def smoke_flip():
    """4x4 one-shot smoke puff: billows out, thins, lit from the top-left (256 px frames)"""
    n = 256
    x, y = grid(n)
    r = np.sqrt(x * x + y * y)
    frames = []
    for i in range(16):
        t = i / 15
        grow = 0.58 + 0.36 * t ** 0.6
        nb = fbm(n, n, 3, 6, 5, ox=t * 1.2, oy=-t * 0.7)
        edge = grow * (0.78 + 0.5 * (nb - 0.5))
        dens = ss(edge, edge * 0.5, r)
        inner = fbm(n, n, 5, 5, 9, oy=t * 1.6)
        dens = dens * (0.45 + 0.55 * inner)
        a = np.clip(dens * 1.25, 0, 1) * (1 - ss(0.35, 1.0, t)) * 0.92
        lum = 0.62 + 0.3 * np.clip(0.5 - 0.5 * (x * 0.6 + y * 0.8) / max(grow, 0.3), 0, 1) + 0.12 * (inner - 0.5)
        frames.append(white(a, np.clip(lum, 0, 1)))
    save("fx_smoke_flip4", atlas(frames, 4))


def spark():
    n = 256
    x, y = grid(n)
    taper = np.clip(1 - np.abs(y) ** 1.6, 0, 1)
    core = np.exp(-(x / 0.035) ** 2) * taper
    glow = np.exp(-(x / 0.14) ** 2) * taper ** 2 * 0.45
    save("fx_spark", white(np.clip(core + glow, 0, 1)))


def glow():
    n = 256
    x, y = grid(n)
    r2 = x * x + y * y
    a = np.exp(-r2 / 0.03) * 0.9 + np.exp(-r2 / 0.18) * 0.35 + np.exp(-r2 / 0.6) * 0.12
    a = a * ss(1.0, 0.85, np.sqrt(r2))
    save("fx_glow", white(np.clip(a, 0, 1)))


def ember():
    n = 128
    x, y = grid(n)
    r = np.sqrt(x * x + y * y)
    nz = fbm(n, n, 4, 4, 77)
    a = np.exp(-(r / 0.16) ** 2) + np.exp(-(r / 0.45) ** 2) * 0.35 * (0.6 + 0.4 * nz)
    a = a * ss(1.0, 0.8, r)
    save("fx_ember", white(np.clip(a, 0, 1), np.clip(0.75 + 0.25 * np.exp(-(r / 0.2) ** 2), 0, 1)))


def shock_ring():
    n = 1024
    x, y = grid(n)
    r = np.sqrt(x * x + y * y)
    ang = np.arctan2(y, x)
    br = fbm(n, n, 6, 5, 41)
    ring = np.exp(-((r - 0.86) / 0.035) ** 2)
    trail = np.exp(-((r - 0.74) / 0.12) ** 2) * (r < 0.86) * 0.45
    a = (ring + trail) * (0.55 + 0.45 * br)
    save("fx_shock_ring", white(np.clip(a, 0, 1)))


def energy_stream():
    """tileable (along U) streaky energy for Beams: scroll with Beam.TextureSpeed"""
    h, w = 256, 512
    s1 = fbm(h, w, 2, 5, 61, aspect=(4, 1))
    s2 = fbm(h, w, 3, 4, 67, aspect=(5, 1))
    v = np.linspace(-1, 1, h)[:, None]
    edge = np.exp(-(v / 0.62) ** 4)
    streak = ss(0.45, 0.95, s1) * 0.8 + ss(0.55, 1.0, s2) * 0.6
    core = np.exp(-(v / 0.18) ** 2) * 0.55
    a = np.clip((streak + core) * edge, 0, 1)
    save("fx_energy_stream", white(a, np.clip(0.75 + 0.25 * a, 0, 1)))


def lightning(seed, name):
    """horizontal bolt (U = along the beam) with branches + glow"""
    W, H = 2048, 512
    r = np.random.default_rng(seed)
    pts = [(0.0, 0.5), (1.0, 0.5)]
    disp = 0.22
    for _ in range(8):
        nxt = []
        for (x0, y0), (x1, y1) in zip(pts[:-1], pts[1:]):
            mx, my = (x0 + x1) / 2, (y0 + y1) / 2 + r.normal(0, disp)
            nxt += [(x0, y0), (mx, float(np.clip(my, 0.12, 0.88)))]
        nxt.append(pts[-1])
        pts = nxt
        disp *= 0.55
    im = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(im)
    P = [(px * W, py * H) for px, py in pts]
    d.line(P, fill=255, width=10)
    for _ in range(5):   # branches
        k = int(r.integers(len(P) // 6, len(P) - len(P) // 6))
        bx, by = P[k]
        ang = r.uniform(-0.9, 0.9)
        seg = [(bx, by)]
        L = r.uniform(120, 360)
        for j in range(10):
            bx += L / 10
            by += math.sin(ang) * L / 10 + r.normal(0, 9)
            seg.append((bx, by))
        d.line(seg, fill=200, width=5)
    core = np.asarray(im, np.float32) / 255
    a = np.clip(core + blur(core, 9) * 1.4 + blur(core, 28) * 0.9, 0, 1)
    img = white(a, np.clip(0.7 + 0.3 * core + 0.3 * blur(core, 4), 0, 1))
    img = np.asarray(Image.fromarray((img * 255).astype(np.uint8), "RGBA").resize((1024, 256), Image.LANCZOS), np.float32) / 255
    save(name, img)


def ice_shard():
    S = 1024
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    r = np.random.default_rng(5)
    poly = [(512, 40), (640, 300), (600, 820), (512, 990), (420, 800), (380, 320)]
    d.polygon(poly, fill=(205, 232, 250, 230))
    c = (512, 520)
    shades = [250, 175, 215, 140, 235, 190]
    for k in range(len(poly)):
        d.polygon([c, poly[k], poly[(k + 1) % len(poly)]], fill=(shades[k], min(255, shades[k] + 18), 255, 215))
    for k in range(len(poly)):
        d.line([c, poly[k]], fill=(255, 255, 255, 255), width=6)
    d.line(poly + [poly[0]], fill=(255, 255, 255, 255), width=8)
    im = im.filter(ImageFilter.GaussianBlur(1.2)).resize((256, 256), Image.LANCZOS)
    save("fx_ice_shard", np.asarray(im, np.float32) / 255)


def leaf_petal():
    S = 1024
    # sakura petal (notched teardrop)
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    pts = []
    for k in range(200):
        a = k / 200 * 2 * math.pi
        rr = 380 * (0.55 + 0.45 * math.sin(a / 2) ** 0.6)
        pts.append((512 + math.cos(a - math.pi / 2) * rr * 0.75, 560 + math.sin(a - math.pi / 2) * rr))
    d.polygon(pts, fill=(255, 255, 255, 255))
    d.polygon([(470, 170), (512, 260), (554, 170)], fill=(0, 0, 0, 0))
    a = np.asarray(im, np.float32)[..., 3] / 255
    x, y = grid(S)
    lum = np.clip(0.8 + 0.2 * (y + 1) / 2, 0, 1)
    out = white(blur(a, 2), lum)
    save("fx_petal", np.asarray(Image.fromarray((out * 255).astype(np.uint8), "RGBA").resize((128, 128), Image.LANCZOS), np.float32) / 255)
    # leaf with veins
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    pts = [(512 + math.sin(t * math.pi) * 300 * (1 if s > 0 else -1), 120 + t * 800) for s in (1, -1) for t in ([i / 40 for i in range(41)] if s > 0 else [1 - i / 40 for i in range(41)])]
    d.polygon(pts, fill=(255, 255, 255, 255))
    lum_im = Image.new("L", (S, S), 235)
    dl = ImageDraw.Draw(lum_im)
    dl.line([(512, 120), (512, 920)], fill=150, width=14)
    for k in range(7):
        yy = 230 + k * 95
        dl.line([(512, yy), (512 + 230 * math.sin((yy - 120) / 800 * math.pi), yy - 110)], fill=170, width=8)
        dl.line([(512, yy), (512 - 230 * math.sin((yy - 120) / 800 * math.pi), yy - 110)], fill=170, width=8)
    a = blur(np.asarray(im, np.float32)[..., 3] / 255, 2)
    lum = np.asarray(lum_im.filter(ImageFilter.GaussianBlur(2)), np.float32) / 255
    out = white(a, lum)
    save("fx_leaf", np.asarray(Image.fromarray((out * 255).astype(np.uint8), "RGBA").resize((128, 128), Image.LANCZOS), np.float32) / 255)


def feather():
    S = 1024
    im = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(im)
    r = np.random.default_rng(3)
    for k in range(90):        # barbs both sides of the shaft
        t = k / 90
        yy = 140 + t * 760
        wdt = 120 * math.sin(min(1.0, t * 1.1) * math.pi) ** 0.6 + 12
        for s in (1, -1):
            w2 = wdt * (1.25 if s > 0 else 0.8)
            d.line([(512, yy), (512 + s * w2, yy - 90 - r.uniform(0, 40))], fill=int(170 + r.uniform(0, 60)), width=6)
    d.line([(512, 120), (512, 960)], fill=255, width=12)
    a = np.asarray(im, np.float32) / 255
    a = np.clip(blur(a, 2.5) * 1.6, 0, 1)
    out = white(a, np.clip(0.35 + 0.65 * a, 0, 1))
    save("fx_feather", np.asarray(Image.fromarray((out * 255).astype(np.uint8), "RGBA").resize((256, 256), Image.LANCZOS), np.float32) / 255)


def debris_flip():
    """4x4 random rock chunk silhouettes, shaded (use FlipbookMode Random)"""
    frames = []
    for i in range(16):
        S = 512
        r = np.random.default_rng(100 + i)
        im = Image.new("L", (S, S), 0)
        d = ImageDraw.Draw(im)
        k = int(r.integers(5, 9))
        pts = []
        for j in range(k):
            a = j / k * 2 * math.pi + r.uniform(-0.3, 0.3)
            rr = r.uniform(120, 220)
            pts.append((256 + math.cos(a) * rr, 256 + math.sin(a) * rr))
        d.polygon(pts, fill=255)
        a = np.asarray(im, np.float32) / 255
        x, y = grid(S)
        nz = fbm(S, S, 6, 5, 300 + i)
        lum = np.clip(0.45 + 0.35 * (-x * 0.5 - y * 0.6) + 0.25 * (nz - 0.5), 0.1, 1)
        f = white(blur(a, 1.2), lum)
        frames.append(np.asarray(Image.fromarray((f * 255).astype(np.uint8), "RGBA").resize((128, 128), Image.LANCZOS), np.float32) / 255)
    save("fx_debris_flip4", atlas(frames, 4))


# =============================================================== SEALS (ground magic circles)
def _glyph(d, cx, cy, s, r, width):
    for _ in range(int(r.integers(3, 6))):
        x0, y0 = cx + r.uniform(-s, s), cy + r.uniform(-s, s)
        if r.random() < 0.5:
            x1, y1 = x0 + r.uniform(-s, s) * 1.2, y0
        else:
            x1, y1 = x0, y0 + r.uniform(-s, s) * 1.2
        d.line([(x0, y0), (x1, y1)], fill=255, width=width)


def _finish_lines(im, name, glow=10):
    a = np.asarray(im, np.float32) / 255
    a = np.clip(a + blur(a, glow) * 0.9 + blur(a, glow * 3) * 0.35, 0, 1)
    out = white(a, np.clip(0.8 + 0.2 * np.asarray(im, np.float32) / 255, 0, 1))
    save(name, np.asarray(Image.fromarray((out * 255).astype(np.uint8), "RGBA").resize((1024, 1024), Image.LANCZOS), np.float32) / 255)


def seal_onmyo():
    S, C = 2048, 1024
    r = np.random.default_rng(12)
    im = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(im)
    for rr, w in ((975, 16), (915, 7), (705, 12), (650, 5), (262, 9), (90, 8)):
        d.ellipse([C - rr, C - rr, C + rr, C + rr], outline=255, width=w)
    for k in range(120):   # tick band
        a = k / 120 * 2 * math.pi
        L = 30 if k % 5 else 52
        d.line([(C + math.cos(a) * 915, C + math.sin(a) * 915), (C + math.cos(a) * (915 - L), C + math.sin(a) * (915 - L))], fill=255, width=5)
    for k in range(24):    # glyph band
        a = (k + 0.5) / 24 * 2 * math.pi
        _glyph(d, C + math.cos(a) * 790, C + math.sin(a) * 790, 34, r, 7)
    star = [(C + math.cos(-math.pi / 2 + k * 4 * math.pi / 5) * 705, C + math.sin(-math.pi / 2 + k * 4 * math.pi / 5) * 705) for k in range(5)]
    d.line(star + [star[0]], fill=255, width=14, joint="curve")
    for k in range(5):
        a = -math.pi / 2 + k * 2 * math.pi / 5
        px, py = C + math.cos(a) * 705, C + math.sin(a) * 705
        d.ellipse([px - 46, py - 46, px + 46, py + 46], outline=255, width=9)
        d.ellipse([px - 18, py - 18, px + 18, py + 18], fill=255)
        a2 = a + math.pi / 5
        for rr in range(300, 640, 46):
            d.line([(C + math.cos(a2) * rr, C + math.sin(a2) * rr), (C + math.cos(a2) * (rr + 22), C + math.sin(a2) * (rr + 22))], fill=255, width=6)
    _finish_lines(im, "fx_seal_onmyo")


def seal_forbidden():
    S, C = 2048, 1024
    r = np.random.default_rng(21)
    im = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(im)
    for rr, w in ((880, 14), (820, 6), (560, 10), (300, 8)):
        d.ellipse([C - rr, C - rr, C + rr, C + rr], outline=255, width=w)
    for k in range(36):    # spikes outward
        a = k / 36 * 2 * math.pi
        a0, a1 = a - 0.045, a + 0.045
        d.polygon([(C + math.cos(a0) * 885, C + math.sin(a0) * 885), (C + math.cos(a) * (1000 if k % 3 == 0 else 950), C + math.sin(a) * (1000 if k % 3 == 0 else 950)),
                   (C + math.cos(a1) * 885, C + math.sin(a1) * 885)], fill=255)
    for off in (-math.pi / 2, math.pi / 2):   # hexagram
        tri = [(C + math.cos(off + k * 2 * math.pi / 3) * 820, C + math.sin(off + k * 2 * math.pi / 3) * 820) for k in range(3)]
        d.line(tri + [tri[0]], fill=255, width=12)
    for k in range(6):     # crescents at the hexagram points
        a = -math.pi / 2 + k * math.pi / 3
        px, py = C + math.cos(a) * 690, C + math.sin(a) * 690
        d.ellipse([px - 60, py - 60, px + 60, py + 60], fill=255)
        d.ellipse([px - 60 + 26 * math.cos(a), py - 60 + 26 * math.sin(a), px + 60 + 26 * math.cos(a), py + 60 + 26 * math.sin(a)], fill=0)
    for k in range(18):
        a = (k + 0.5) / 18 * 2 * math.pi
        _glyph(d, C + math.cos(a) * 430, C + math.sin(a) * 430, 30, r, 7)
    d.ellipse([C - 210, C - 110, C + 210, C + 110], outline=255, width=12)   # eye
    d.ellipse([C - 78, C - 78, C + 78, C + 78], outline=255, width=12)
    d.ellipse([C - 30, C - 30, C + 30, C + 30], fill=255)
    _finish_lines(im, "fx_seal_forbidden")


def rune_ring():
    S, C = 2048, 1024
    r = np.random.default_rng(33)
    im = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(im)
    for rr, w in ((960, 10), (930, 4), (780, 4), (750, 10)):
        d.ellipse([C - rr, C - rr, C + rr, C + rr], outline=255, width=w)
    for k in range(40):
        a = (k + 0.5) / 40 * 2 * math.pi
        _glyph(d, C + math.cos(a) * 855, C + math.sin(a) * 855, 40, r, 8)
    _finish_lines(im, "fx_rune_ring", glow=8)


# =============================================================== GROUND DECALS (environment impact)
def _polar_noise(n, ac, rc, seed):
    x, y = grid(n)
    ang = (np.arctan2(y, x) / (2 * math.pi) + 0.5) * ac
    rad = np.sqrt(x * x + y * y) * rc
    g = np.random.default_rng(seed).random((rc + 4, ac))
    return ndimage.map_coordinates(g, [rad, ang], order=3, mode='grid-wrap')


def _blob(n, seed, base=0.62, amp=0.32):
    x, y = grid(n)
    r = np.sqrt(x * x + y * y)
    e = _polar_noise(n, 9, 3, seed) * 0.6 + _polar_noise(n, 23, 5, seed + 1) * 0.4
    R = base + amp * (e - 0.5)
    return r, R


def env_scorch():
    n = 1024
    r, R = _blob(n, 201)
    a = ss(R + 0.1, R - 0.12, r)
    streak = _polar_noise(n, 140, 6, 205)
    a = np.maximum(a * (0.55 + 0.45 * streak), ss(0.38, 0.0, r) * 0.95)
    speck = ss(0.72, 0.8, fbm(n, n, 24, 3, 207))
    col = np.zeros((n, n, 3), np.float32)
    dark, brown, ash = np.array([0.03, 0.026, 0.024]), np.array([0.13, 0.075, 0.04]), np.array([0.36, 0.34, 0.31])
    t = ss(0.25, 0.75, r / np.maximum(R, 0.2))[..., None]
    col[:] = dark * (1 - t) + brown * t
    col = col * (1 - speck[..., None] * 0.7) + ash * speck[..., None] * 0.7
    save("env_scorch", np.dstack([col, np.clip(a * 0.95, 0, 1)]))


def env_embers():
    n = 1024
    x, y = grid(n)
    r = np.sqrt(x * x + y * y)
    e = voronoi_edges(n, 70, 211)
    cr = ss(0.007, 0.0, e) * (0.5 + 0.5 * fbm(n, n, 5, 4, 213))
    hot = ss(0.6, 0.05, r)
    a = np.clip(cr * hot * 1.4 + np.exp(-(r / 0.18) ** 2) * 0.35, 0, 1)
    core = ss(0.4, 1.0, a)[..., None]
    col = np.array([1.0, 0.36, 0.06]) * (1 - core) + np.array([1.0, 0.86, 0.55]) * core
    save("env_embers", np.dstack([col, a]))


def env_frost():
    n = 1024
    r, R = _blob(n, 221, 0.66, 0.3)
    inside = ss(R + 0.08, R - 0.1, r)
    e1 = ss(0.004, 0.0, voronoi_edges(n, 26, 223))
    e2 = ss(0.0025, 0.0, voronoi_edges(n, 220, 227))
    feath = ss(0.55, 0.85, fbm(n, n, 12, 5, 229))
    film = 0.28 + 0.25 * fbm(n, n, 4, 5, 231)
    a = np.clip(inside * (film + e1 * 0.75 + e2 * 0.45 + feath * 0.35), 0, 1)
    col = np.zeros((n, n, 3), np.float32) + np.array([0.80, 0.90, 0.98])
    col = col + (e1[..., None] * 0.2)
    save("env_frost", np.dstack([np.clip(col, 0, 1), a]))


def env_wet():
    n = 1024
    r, R = _blob(n, 241, 0.6, 0.36)
    inside = ss(R + 0.04, R - 0.06, r)
    rim = np.exp(-((r - R + 0.03) / 0.035) ** 2) * 0.25
    a = np.clip(inside * (0.48 + 0.12 * fbm(n, n, 6, 4, 243)) + rim, 0, 1)
    save("env_wet", np.dstack([np.zeros((n, n, 3)) + np.array([0.015, 0.022, 0.03]), a]))


def env_crater():
    S, C = 2048, 1024
    r = np.random.default_rng(251)
    im = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(im)
    for k in range(13):
        ang = k / 13 * 2 * math.pi + r.uniform(-0.2, 0.2)
        x0, y0 = C + math.cos(ang) * 120, C + math.sin(ang) * 120
        L = r.uniform(520, 930)
        pts = [(x0, y0)]
        steps = 14
        for j in range(1, steps + 1):
            ang += r.normal(0, 0.16)
            rr = 120 + L * j / steps
            pts.append((C + math.cos(ang) * rr, C + math.sin(ang) * rr))
        for j in range(len(pts) - 1):
            d.line([pts[j], pts[j + 1]], fill=255, width=int(max(3, 22 * (1 - j / steps))))
        if r.random() < 0.7:   # branch
            j = int(r.integers(4, steps - 3))
            bx, by = pts[j]
            ba = ang + r.choice([-1, 1]) * r.uniform(0.4, 0.9)
            seg = [(bx, by)]
            for q in range(6):
                ba += r.normal(0, 0.2)
                bx += math.cos(ba) * 45
                by += math.sin(ba) * 45
                seg.append((bx, by))
            d.line(seg, fill=235, width=7)
    lines = np.asarray(im, np.float32) / 255
    x, y = grid(S)
    rr = np.sqrt(x * x + y * y)
    pit = ss(0.24, 0.05, rr * (0.9 + 0.2 * fbm(S, S, 6, 4, 253)))
    a = np.clip(np.maximum(lines, pit * 0.92) + blur(lines, 6) * 0.35, 0, 1)
    rim = np.clip(blur(lines, 3) - lines, 0, 1)
    col = np.zeros((S, S, 3), np.float32) + np.array([0.028, 0.026, 0.025])
    col = col + rim[..., None] * np.array([0.25, 0.23, 0.21])
    out = np.dstack([col, a])
    save("env_crater", np.asarray(Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8), "RGBA").resize((1024, 1024), Image.LANCZOS), np.float32) / 255)


def env_slash():
    S = 2048
    im = Image.new("L", (S, S), 0)
    rim = Image.new("L", (S, S), 0)
    d, dr = ImageDraw.Draw(im), ImageDraw.Draw(rim)
    for k, off in enumerate((-260, 0, 260)):
        pts_top, pts_bot = [], []
        for j in range(60):
            t = j / 59
            x = 220 + t * 1600
            yc = 1024 + off + math.sin(t * math.pi) * -180
            w = 46 * math.sin(t * math.pi) ** 0.8 + 2
            pts_top.append((x, yc - w))
            pts_bot.append((x, yc + w))
        poly = pts_top + pts_bot[::-1]
        dr.polygon([(px + 10, py + 14) for px, py in poly], fill=255)
        d.polygon(poly, fill=255)
    core = np.asarray(im, np.float32) / 255
    ri = np.clip(np.asarray(rim, np.float32) / 255 - core, 0, 1)
    a = np.clip(core * 0.92 + blur(ri, 3) * 0.6, 0, 1)
    col = np.zeros((S, S, 3), np.float32) + np.array([0.025, 0.024, 0.024])
    col = col * core[..., None] + np.array([0.42, 0.4, 0.38]) * (1 - core[..., None])
    out = np.dstack([col, a])
    save("env_slash", np.asarray(Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8), "RGBA").resize((1024, 1024), Image.LANCZOS), np.float32) / 255)


def env_roots():
    S, C = 2048, 1024
    r = np.random.default_rng(261)
    im = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(im)
    for k in range(16):
        ang = r.uniform(0, 2 * math.pi)
        x, y = C + r.normal(0, 60), C + r.normal(0, 60)
        w = r.uniform(16, 30)
        for j in range(40):
            ang += r.normal(0, 0.22)
            nx, ny = x + math.cos(ang) * 26, y + math.sin(ang) * 26
            d.line([(x, y), (nx, ny)], fill=255, width=max(2, int(w)))
            x, y, w = nx, ny, w * 0.95
            if math.hypot(x - C, y - C) > 940:
                break
    roots = np.asarray(im, np.float32) / 255
    rr, R = _blob(S, 263, 0.55, 0.3)
    moss = ss(0.52, 0.62, fbm(S, S, 8, 5, 265)) * ss(R, R - 0.15, rr)
    a = np.clip(np.maximum(roots * 0.95, moss * 0.8), 0, 1)
    col = np.zeros((S, S, 3), np.float32)
    col[:] = np.array([0.1, 0.065, 0.035])
    col = col * (1 - moss[..., None]) + np.array([0.07, 0.13, 0.03]) * moss[..., None]
    out = np.dstack([col, a])
    save("env_roots", np.asarray(Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8), "RGBA").resize((1024, 1024), Image.LANCZOS), np.float32) / 255)


ALL = [fire_flip, smoke_flip, spark, glow, ember, shock_ring, energy_stream, ice_shard, leaf_petal, feather, debris_flip,
       seal_onmyo, seal_forbidden, rune_ring, env_scorch, env_embers, env_frost, env_wet, env_crater, env_slash, env_roots]

if __name__ == "__main__":
    only = sys.argv[1:]
    for f in ALL:
        if not only or f.__name__ in only:
            f()
    if not only or "lightning" in only:
        lightning(7, "fx_lightning_a")
        lightning(19, "fx_lightning_b")
    print("FX_DONE")
