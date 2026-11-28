"""Foliage atlas (RGBA, alpha cut-out) 1024 px, four 512 px quadrants:
   top-left  grass blades     top-right  reeds with seed heads
   bottom-left fern frond     bottom-right ivy (vines + three-lobed leaves)
Writes out/tex/foliage_{color,normal,rough,metal}.png"""
import math, random, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "out", "tex")
S = 512
rnd = random.Random(7)


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def blade(d, x0, y0, h, w, bend, c0, c1, steps=10):
    left, right = [], []
    for i in range(steps + 1):
        t = i / steps
        x = x0 + bend * t * t * h
        y = y0 - h * t
        ww = w * (1 - t) ** 0.85 + 0.6
        left.append((x - ww / 2, y)); right.append((x + ww / 2, y))
    for i in range(steps):  # per-segment colour gradient
        t = i / steps
        d.polygon([left[i], right[i], right[i + 1], left[i + 1]], fill=mix(c0, c1, t) + (255,))


def grass(img, ox, oy):
    d = ImageDraw.Draw(img)
    for _ in range(85):
        x0 = ox + rnd.uniform(30, S - 30)
        h = rnd.uniform(220, 495)
        blade(d, x0, oy + S - 2, h, rnd.uniform(7, 15), rnd.uniform(-0.45, 0.45),
              mix((34, 46, 24), (58, 70, 34), rnd.random()), mix((96, 104, 52), (150, 138, 84), rnd.random()), 12)


def reeds(img, ox, oy):
    d = ImageDraw.Draw(img)
    for _ in range(40):
        x0 = ox + rnd.uniform(40, S - 40)
        h = rnd.uniform(330, 505)
        blade(d, x0, oy + S - 2, h, rnd.uniform(5, 9), rnd.uniform(-0.15, 0.15), (48, 56, 30), mix((112, 112, 64), (150, 136, 92), rnd.random()), 14)
    for _ in range(9):  # stems with cattail heads
        x0 = ox + rnd.uniform(60, S - 60)
        h = rnd.uniform(380, 470)
        bend = rnd.uniform(-0.08, 0.08)
        blade(d, x0, oy + S - 2, h, 4, bend, (70, 72, 40), (96, 92, 54), 10)
        tx = x0 + bend * h
        ty = oy + S - 2 - h
        d.ellipse([tx - 7, ty - 4, tx + 7, ty + 44], fill=(92, 62, 40, 255))


def fern(img, ox, oy):
    d = ImageDraw.Draw(img)
    # one frond from bottom-centre up, pinnae alternate along the rachis, tapering to the tip
    n = 26
    pts = []
    for i in range(n + 1):
        t = i / n
        pts.append((ox + S / 2 + 30 * math.sin(t * 1.6), oy + S - 6 - t * (S - 30)))
    for i in range(1, n):
        t = i / n
        x, y = pts[i]
        L = 190 * math.sin(math.pi * (0.15 + 0.85 * (1 - t))) * (1 - t * 0.55) + 10
        for s in (-1, 1):
            ang = math.radians(28) * s
            tipx = x + s * L * math.cos(math.radians(14))
            tipy = y - L * math.sin(math.radians(14)) - 8
            w = 12 * (1 - t * 0.6) + 3
            c = mix((44, 70, 30), (92, 112, 48), rnd.random() * 0.6 + t * 0.3)
            d.polygon([(x, y - w * 0.4), (tipx, tipy), (x, y + w * 0.6)], fill=c + (255,))
            # lobes along each pinna
            for k in range(1, 6):
                u = k / 6
                px = x + (tipx - x) * u
                py = y + (tipy - y) * u
                lw = w * (1 - u) * 1.3
                d.ellipse([px - lw, py - lw * 0.7, px + lw, py + lw * 0.7], fill=c + (255,))
    d.line(pts, fill=(60, 72, 36, 255), width=5)


def ivy(img, ox, oy):
    d = ImageDraw.Draw(img)
    for v in range(5):  # trailing vines top to bottom
        x = ox + 50 + v * 100 + rnd.uniform(-20, 20)
        pts = [(x + 25 * math.sin(i * 0.7 + v), oy + i * (S / 14)) for i in range(15)]
        d.line(pts, fill=(70, 58, 40, 255), width=4)
        for i, (px, py) in enumerate(pts[1:]):
            for s in (-1, 1):
                if rnd.random() < 0.85:
                    cx, cy = px + s * rnd.uniform(14, 30), py + rnd.uniform(-10, 10)
                    r = rnd.uniform(14, 26)
                    c = mix((30, 52, 26), (78, 98, 44), rnd.random())
                    # three-lobed ivy leaf
                    for a in (-50, 0, 50):
                        aa = math.radians(a - 90)
                        lx, ly = cx + math.cos(aa) * r * 0.45, cy + math.sin(aa) * r * 0.45
                        d.ellipse([lx - r * 0.55, ly - r * 0.55, lx + r * 0.55, ly + r * 0.55], fill=c + (255,))
                    d.ellipse([cx - r * 0.5, cy - r * 0.35, cx + r * 0.5, cy + r * 0.5], fill=c + (255,))
                    d.line([(cx, cy + r * 0.3), (cx, cy - r * 0.6)], fill=mix(c, (140, 150, 90), 0.4) + (255,), width=2)


def main():
    img = Image.new("RGBA", (2 * S, 2 * S), (0, 0, 0, 0))
    grass(img, 0, 0); reeds(img, S, 0); fern(img, 0, S); ivy(img, S, S)
    a = np.array(img).astype(np.float32)
    alpha = a[..., 3:4] / 255.0
    # bleed colour into the transparent texels so cut-out edges don't fringe dark
    rgb = Image.fromarray(a[..., :3].astype(np.uint8))
    m = Image.fromarray((alpha[..., 0] * 255).astype(np.uint8))
    blurred = np.array(rgb.filter(ImageFilter.GaussianBlur(6))).astype(np.float32)
    wsum = np.array(m.filter(ImageFilter.GaussianBlur(6))).astype(np.float32)[..., None] / 255.0
    bleed = blurred / np.maximum(wsum, 1e-3)
    out = a[..., :3] * alpha + np.clip(bleed, 0, 255) * (1 - alpha)
    rgba = np.concatenate([out, a[..., 3:4]], axis=-1).astype(np.uint8)
    Image.fromarray(rgba, "RGBA").save(f"{OUT}/foliage_color.png")
    Image.new("RGB", (2 * S, 2 * S), (128, 128, 255)).save(f"{OUT}/foliage_normal.png")
    Image.new("L", (2 * S, 2 * S), 190).save(f"{OUT}/foliage_rough.png")
    Image.new("L", (2 * S, 2 * S), 0).save(f"{OUT}/foliage_metal.png")


if __name__ == "__main__":
    main()
