# old20_masks.py (system python) - painted masks for the rebuilt older spells: fox mask, ofuda, drum tomoe (Dec 22 2026)
import math
from unknown_masks import *


def stroke(d, pts, w0, w1, n=60):
    """tapered brush stroke through pts (Catmull-Rom)"""
    P = [pts[0]] + list(pts) + [pts[-1]]
    m = len(P) - 3
    for i in range(n * m + 1):
        t = i / n
        k = min(int(t), m - 1)
        f = t - k
        a, b, c, e = P[k], P[k + 1], P[k + 2], P[k + 3]
        q = [0.5 * (2 * b[j] + (c[j] - a[j]) * f + (2 * a[j] - 5 * b[j] + 4 * c[j] - e[j]) * f * f + (-a[j] + 3 * b[j] - 3 * c[j] + e[j]) * f ** 3) for j in (0, 1)]
        u = i / (n * m)
        w = w0 + (w1 - w0) * u
        w *= math.sin(min(1, u * 6 + 0.25) * math.pi / 2)
        d.ellipse((q[0] - w, q[1] - w, q[0] + w, q[1] + w), fill=255)


# ---- fox mask: 3.0 x 3.6 studs centred on (0, 0.25)
W, H = 1024, 1024


def fx(X, Y):
    return (W / 2 + X * W / 3.0, (0.25 + 1.8 - Y) / 3.6 * H)


blk, red, gld = (Image.new("L", (W, H), 0) for _ in range(3))
db, dr, dg = (ImageDraw.Draw(i) for i in (blk, red, gld))
for s in (-1, 1):
    m = lambda *p: [fx(s * x, y) for x, y in p]
    stroke(db, m((0.16, 0.06), (0.36, 0.20), (0.60, 0.34), (0.95, 0.56)), 13, 3)      # upper lid
    stroke(db, m((0.22, 0.09), (0.48, 0.19), (0.78, 0.40)), 15, 4)
    stroke(db, m((0.20, 0.02), (0.46, 0.08), (0.74, 0.30)), 8, 2)
    stroke(dr, m((0.18, -0.04), (0.50, 0.00), (0.90, 0.32), (1.06, 0.66)), 17, 4)     # red under the eye
    for k in range(3):                                                               # whiskers
        stroke(dr, m((0.40, -0.34 - 0.14 * k), (0.66, -0.27 - 0.17 * k), (0.96, -0.12 - 0.20 * k)), 14 - 2 * k, 2)
    stroke(dr, m((0.62, 0.86), (0.74, 1.22), (0.88, 1.66)), 46, 6)                     # inside of the ear
    stroke(dg, m((0.52, 0.80), (0.62, 1.26), (0.86, 1.80)), 7, 3)
    stroke(dg, m((0.88, 0.86), (0.96, 1.22), (0.93, 1.74)), 7, 3)
    stroke(db, m((0.20, 0.66), (0.30, 0.74), (0.44, 0.74)), 17, 6)                    # brow marks
    stroke(dr, m((0.05, 0.62), (0.18, 0.92), (0.06, 1.22)), 14, 2)                    # flame on the forehead
stroke(dr, [fx(0, 0.52), fx(0.0, 0.86), fx(0, 1.36)], 20, 2)
dg.ellipse([*fx(-0.055, 0.475), *fx(0.055, 0.365)], fill=255)
db.ellipse([*fx(-0.15, -0.44), *fx(0.15, -0.63)], fill=255)
save("fox_paint.png", r=brushify(blk, 0.15, 3, 1.4), g=brushify(red, 0.30, 4, 1.4), b=brushify(gld, 0.15, 5, 1.2), size=(W, H))

# ---- ofuda strip, 1 : 2.9 (stored square, projected onto the strip)
S = (1024, 1024)
im = Image.new("L", (380, 1024), 0)
d = ImageDraw.Draw(im)
f1, f2, f3 = (ImageFont.truetype(KAI, s) for s in (150, 230, 84))
d.rectangle((14, 14, 366, 1010), outline=255, width=9)
d.rectangle((30, 30, 350, 994), outline=255, width=3)
for i, (c, f, y) in enumerate((("敕", f2, 150), ("令", f1, 325), ("鬼", f2, 520), ("封", f2, 740))):
    d.text((190, y), c, font=f, fill=255, anchor="mm")
for i, c in enumerate("急急如律令"):
    d.text((62, 430 + i * 92), c, font=f3, fill=255, anchor="mm")
    d.text((318, 430 + i * 92), "臨兵鬥者陣"[i], font=f3, fill=255, anchor="mm")
stroke(d, [(190, 850), (120, 900), (250, 930), (150, 975)], 9, 5)
ink = Image.fromarray((brushify(im, 0.35, 11, 1.6) * 255).astype(np.uint8)).resize(S, Image.LANCZOS)
rd = Image.new("L", (380, 1024), 0)
d = ImageDraw.Draw(rd)
d.rectangle((118, 40, 262, 72), fill=255)
d.ellipse((130, 846, 250, 966), outline=255, width=13)
d.text((190, 906), "印", font=ImageFont.truetype(KAI, 86), fill=255, anchor="mm")
rdm = Image.fromarray((brushify(rd, 0.45, 12, 1.4) * 255).astype(np.uint8)).resize(S, Image.LANCZOS)
save("ofuda_ink.png", r=np.asarray(ink, np.float32) / 255, g=np.asarray(rdm, np.float32) / 255, size=S)

# ---- mitsudomoe for the thunder drums
im = Image.new("L", (512, 512), 0)
d = ImageDraw.Draw(im)
d.ellipse((14, 14, 498, 498), outline=255, width=16)
for k in range(3):
    a = k / 3 * math.tau - math.pi / 2
    cx, cy = 256 + 92 * math.cos(a), 256 + 92 * math.sin(a)
    d.ellipse((cx - 66, cy - 66, cx + 66, cy + 66), fill=255)
    pts = []
    for i in range(7):
        t = i / 6
        r = 92 + 104 * t ** 0.8
        b = a + 0.25 + 1.75 * t
        pts.append((256 + r * math.cos(b), 256 + r * math.sin(b)))
    stroke(d, pts, 56, 4)
save("tomoe.png", r=brushify(im, 0.2, 21, 1.6), size=(512, 512))
print("OLD20_MASKS_DONE")
