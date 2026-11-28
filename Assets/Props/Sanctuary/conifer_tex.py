"""Conifer atlas (RGBA cut-out, 1024): left half = cedar branch spray (top view of a flat spray),
right half = fir branch (needles along twigs). Writes out/tex/conifer_{color,normal,rough,metal}.png"""
import math, random, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "out", "tex")
W, H = 1024, 1024
rnd = random.Random(11)


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def needles_along(d, x0, y0, x1, y1, nl, dark, light, t0=0.0):
    L = math.hypot(x1 - x0, y1 - y0)
    ang = math.atan2(y1 - y0, x1 - x0)
    k = max(2, int(L / 4.5))
    for i in range(k):
        t = i / k
        x = x0 + (x1 - x0) * t
        y = y0 + (y1 - y0) * t
        for s in (-1, 1):
            na = ang + s * rnd.uniform(0.7, 1.15)
            ln = nl * rnd.uniform(0.7, 1.1)
            c = mix(dark, light, min(1.0, rnd.random() * 0.75 + t0 * 0.35))
            d.line([(x, y), (x + math.cos(na) * ln, y + math.sin(na) * ln)], fill=c + (255,), width=3)
    d.line([(x0, y0), (x1, y1)], fill=(66, 54, 38, 255), width=3)


def spray(d, x0, y0, ang, L, dark, light):
    """Flat spray: main axis with alternating side branches (triangular outline), each with
    sub-twigs; needles densely along everything."""
    n = int(L / 30)
    ax, ay = math.cos(ang), math.sin(ang)
    for i in range(n):
        t = i / n
        x = x0 + ax * L * t
        y = y0 + ay * L * t
        nx_, ny_ = x + ax * L / n, y + ay * L / n
        needles_along(d, x, y, nx_, ny_, 13 * (1 - 0.4 * t), dark, light, t)
        if t > 0.08:
            s = 1 if i % 2 == 0 else -1
            bl = L * 0.42 * (1 - t) ** 0.9 + 20
            ba = ang + s * rnd.uniform(0.75, 1.0)
            bx, by = x + math.cos(ba) * bl, y + math.sin(ba) * bl
            needles_along(d, x, y, bx, by, 11 * (1 - 0.3 * t), dark, light, t)
            for j in range(1, 4):
                u = j / 4
                sx, sy = x + (bx - x) * u, y + (by - y) * u
                sa = ba + (s if j % 2 else -s) * rnd.uniform(0.6, 0.9)
                sl = bl * 0.32 * (1 - u)
                needles_along(d, sx, sy, sx + math.cos(sa) * sl, sy + math.sin(sa) * sl, 9, dark, light, t)


def main():
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # left: cedar spray, branch base at the bottom-centre of the half, growing up
    spray(d, 256, 1012, -math.pi / 2, 960, (26, 44, 26), (78, 100, 54))
    spray(d, 768, 1012, -math.pi / 2, 960, (18, 34, 24), (58, 82, 50))
    a = np.array(img).astype(np.float32)
    alpha = a[..., 3:4] / 255.0
    rgb = Image.fromarray(a[..., :3].astype(np.uint8))
    m = Image.fromarray((alpha[..., 0] * 255).astype(np.uint8))
    blurred = np.array(rgb.filter(ImageFilter.GaussianBlur(5))).astype(np.float32)
    wsum = np.array(m.filter(ImageFilter.GaussianBlur(5))).astype(np.float32)[..., None] / 255.0
    out = a[..., :3] * alpha + np.clip(blurred / np.maximum(wsum, 1e-3), 0, 255) * (1 - alpha)
    Image.fromarray(np.concatenate([out, a[..., 3:4]], -1).astype(np.uint8), "RGBA").save(f"{OUT}/conifer_color.png")
    Image.new("RGB", (W, H), (128, 128, 255)).save(f"{OUT}/conifer_normal.png")
    Image.new("L", (W, H), 200).save(f"{OUT}/conifer_rough.png")
    Image.new("L", (W, H), 0).save(f"{OUT}/conifer_metal.png")


if __name__ == "__main__":
    main()
