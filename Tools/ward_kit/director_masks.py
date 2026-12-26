# director_masks.py (system python) - paint and lettering for Signal 121.5 and Oracle Kagura (Dec 23 2026)
import math
from unknown_masks import *
from old20_masks import stroke

GO = "C:/Windows/Fonts/YuGothB.ttc"
W, H = 1024, 1024


def canvas(n=3):
    im = [Image.new("L", (W, H), 0) for _ in range(n)]
    return im, [ImageDraw.Draw(i) for i in im]


# ---- hannya: 2.6 x 3.4 studs centred on (0, 0.10)
def hx(X, Y):
    return (W / 2 + X * W / 2.6, (0.10 + 1.7 - Y) / 3.4 * H)


(blk, red, gld), (db, dr, dg) = canvas()
for s in (-1, 1):
    m = lambda *p: [hx(s * x, y) for x, y in p]
    stroke(db, m((0.10, 0.62), (0.26, 0.86), (0.50, 0.96), (0.80, 0.84)), 15, 3)          # raised, sorrowful brows
    stroke(db, m((0.16, 0.70), (0.34, 0.92), (0.56, 0.99)), 10, 3)
    stroke(db, m((0.15, 0.27), (0.36, 0.55), (0.62, 0.58), (0.80, 0.38)), 13, 4)          # eye outline
    stroke(db, m((0.15, 0.27), (0.38, 0.20), (0.66, 0.26), (0.80, 0.38)), 11, 4)
    stroke(dr, m((0.18, 0.16), (0.44, 0.06), (0.78, 0.18)), 14, 3)                          # red under the eyes
    stroke(dr, m((0.30, -0.02), (0.56, -0.12), (0.84, 0.02)), 8, 2)
    for k in range(9):                                                                     # stray hair on the forehead
        x0 = 0.05 + 0.095 * k
        stroke(db, m((x0, 1.52), (x0 + 0.03 + 0.03 * math.sin(k * 2.1), 1.30), (x0 + 0.05 * math.cos(k * 1.7), 1.12 - 0.05 * (k % 3))), 5, 1)
    stroke(dr, m((0.0, -0.50), (0.36, -0.46), (0.66, -0.30), (0.88, -0.06)), 17, 6)         # upper lip, ear to ear
    stroke(dr, m((0.0, -1.10), (0.34, -1.02), (0.62, -0.74), (0.86, -0.26)), 17, 5)         # lower lip
stroke(dr, [hx(0, 0.62), hx(0.02, 0.86), hx(0, 1.16)], 13, 2)
save("hannya_paint.png", r=brushify(blk, 0.18, 13, 1.4), g=brushify(red, 0.32, 14, 1.4), b=None, size=(W, H))

# ---- the front panel of the television: 2.4 x 0.42 studs centred on (0, 0.66)
(k, r), (dk, dr) = canvas(2)
sx, sy = W / 2.4, H / 0.42
px = lambda x, y: (W / 2 + x * sx, H / 2 - (y - 0.66) * sy)


def label(d, txt, x, y, h, font=GO, squeeze=1.0, fill=255):
    """text h studs high, corrected for the panel's stretched picture"""
    f = ImageFont.truetype(font, 220)
    b = f.getbbox(txt)
    t = Image.new("L", (b[2] - b[0] + 8, b[3] - b[1] + 8), 0)
    ImageDraw.Draw(t).text((4 - b[0], 4 - b[1]), txt, font=f, fill=fill)
    hh = max(2, int(h * sy))
    ww = max(2, int(t.width / t.height * h * sx * squeeze))
    t = t.resize((ww, hh), Image.LANCZOS)
    cx, cy = px(x, y)
    d.bitmap((int(cx - ww / 2), int(cy - hh / 2)), t, fill=fill)


label(dk, "放送主", -0.80, 0.72, 0.105)
label(dk, "121.5 MHz", -0.80, 0.585, 0.060)
label(dk, "音量", 0.41, 0.505, 0.042)
label(dk, "選局", 0.74, 0.505, 0.042)
label(dk, "電源", 1.03, 0.505, 0.042)
for c in (0.41, 0.74):
    for i in range(11):
        a = math.radians(215 - i * 25)
        x0, y0 = px(c + math.cos(a) * 0.142, 0.69 + math.sin(a) * 0.142)
        x1, y1 = px(c + math.cos(a) * 0.165, 0.69 + math.sin(a) * 0.165)
        dk.line((x0, y0, x1, y1), fill=255, width=6)
save("tv_panel.png", r=np.asarray(k, np.float32) / 255, g=np.asarray(r, np.float32) / 255, size=(W, H))

# ---- meters and tape labels on the chest: 1.6 x 1.6 studs centred on (0, -0.70)
(k, r), (dk, dr) = canvas(2)
q = lambda x, y: (W / 2 + x * W / 1.6, H / 2 - (y + 0.70) * H / 1.6)
for c in (-0.38, 0.38):
    for i in range(13):
        a = math.radians(142 - i * 8.6)
        l = 0.045 if i % 3 == 0 else 0.026
        for d, col in ((dk, True), (dr, False)):
            if (i < 9) == col:
                d.line((*q(c + math.cos(a) * 0.245, -1.335 + math.sin(a) * 0.245), *q(c + math.cos(a) * (0.245 + l), -1.335 + math.sin(a) * (0.245 + l))), fill=255, width=6)
f = ImageFont.truetype(GO, 34)
for c, t in ((-0.38, "VU"), (0.38, "変調")):
    dk.text(q(c, -1.21), t, font=f, fill=255, anchor="mm")
f = ImageFont.truetype(GO, 40)
dk.text(q(0, -0.815), "緊急放送 ・ 停止禁止", font=f, fill=255, anchor="mm")
save("rack_ink.png", r=np.asarray(k, np.float32) / 255, g=np.asarray(r, np.float32) / 255, size=(W, H))

# ---- paper lantern: 1.0 x 1.3 studs centred on (0, 0)
(k, r), (dk, dr) = canvas(2)
f = ImageFont.truetype(KAI, 400)
for i, c in enumerate("放送"):
    dk.text((W / 2, 300 + i * 420), c, font=f, fill=255, anchor="mm")
dr.rectangle((0, 0, W, 66), fill=255)
dr.rectangle((0, H - 66, W, H), fill=255)
save("chochin_ink.png", r=brushify(k, 0.35, 21), g=brushify(r, 0.25, 22), size=(W, H))

# ---- the mirror's back: 3.6 x 3.6 studs, cast relief (rings, waves, fox fire, eight characters)
k = Image.new("L", (W, H), 0)
d = ImageDraw.Draw(k)
u = W / 3.6
C = W / 2


def ring(rad, w):
    d.ellipse((C - rad * u, C - rad * u, C + rad * u, C + rad * u), outline=255, width=w)


for rad, w in ((0.62, 9), (0.70, 4), (1.10, 5), (1.17, 9), (1.52, 7)):
    ring(rad, w)
f = ImageFont.truetype(KAI, 84)
for i, c in enumerate("天地水火風雷山沢"):
    a = math.tau * i / 8
    t = Image.new("L", (140, 140), 0)
    ImageDraw.Draw(t).text((70, 70), c, font=f, fill=255, anchor="mm")
    t = t.rotate(-math.degrees(a), resample=Image.BICUBIC)
    d.bitmap((int(C + math.sin(a) * 0.90 * u - 70), int(C - math.cos(a) * 0.90 * u - 70)), t, fill=255)
for i in range(16):                                                                        # waves between the outer rings
    a = math.tau * (i + 0.5) / 16
    pts = []
    for j in range(26):
        t = j / 25
        b = a + (t - 0.5) * 0.34
        rr = 1.24 + 0.20 * math.sin(t * math.pi) + 0.03 * math.sin(t * 9)
        pts.append((C + math.sin(b) * rr * u, C - math.cos(b) * rr * u))
    d.line(pts, fill=255, width=8, joint="curve")
    cx, cy = C + math.sin(a) * 1.33 * u, C - math.cos(a) * 1.33 * u
    d.arc((cx - 17, cy - 17, cx + 17, cy + 17), 0, 290, fill=255, width=6)
save("yata_ink.png", r=np.asarray(k.filter(ImageFilter.GaussianBlur(1.3)), np.float32) / 255, size=(W, H))

# ---- Kagura's own face paint: 3.0 x 3.6 studs centred on (0, 0.25), the fox sculpt's space
(blk, red, gld), (db, dr, dg) = canvas()
fx = lambda X, Y: (W / 2 + X * W / 3.0, (0.25 + 1.8 - Y) / 3.6 * H)
for s in (-1, 1):
    m = lambda *p: [fx(s * x, y) for x, y in p]
    stroke(db, m((0.15, 0.05), (0.40, 0.23), (0.66, 0.35), (1.02, 0.62)), 12, 2)
    stroke(db, m((0.20, 0.02), (0.46, 0.06), (0.78, 0.30)), 7, 2)
    stroke(dr, m((0.16, -0.05), (0.48, -0.03), (0.86, 0.24), (1.10, 0.74)), 19, 3)
    stroke(dr, m((0.30, 0.42), (0.56, 0.58), (0.86, 0.62)), 9, 2)
    stroke(dg, m((0.22, -0.13), (0.52, -0.12), (0.92, 0.14)), 7, 2)
    for i in range(3):
        stroke(dr, m((0.42, -0.36 - 0.13 * i), (0.64, -0.31 - 0.16 * i), (0.88, -0.18 - 0.19 * i)), 10 - 2 * i, 2)
    for i in range(3):                                                                    # gold drops along the brow
        x, y = fx(s * (0.24 + 0.17 * i), 0.74 + 0.07 * i)
        dg.ellipse((x - 9, y - 15, x + 9, y + 15), fill=255)
    stroke(dr, m((0.62, 0.86), (0.76, 1.26), (0.90, 1.78)), 48, 6)
    stroke(dg, m((0.52, 0.80), (0.62, 1.30), (0.88, 1.92)), 7, 3)
    stroke(dg, m((0.90, 0.86), (0.98, 1.26), (0.95, 1.84)), 7, 3)
for a0, w in ((0.0, 17), (0.42, 11), (-0.42, 11)):                                          # three-tongued flame on the forehead
    stroke(dr, [fx(a0 * 0.10, 0.50), fx(a0 * 0.42, 0.84), fx(a0 * 0.30, 1.16 - abs(a0) * 0.35)], w, 2)
dg.ellipse([*fx(-0.05, 0.50), *fx(0.05, 0.40)], fill=255)
db.ellipse([*fx(-0.13, -0.45), *fx(0.13, -0.61)], fill=255)
stroke(dr, [fx(-0.30, -0.70), fx(0, -0.80), fx(0.30, -0.70)], 9, 7)
save("kagura_paint.png", r=brushify(blk, 0.12, 43, 1.4), g=brushify(red, 0.24, 44, 1.4), b=brushify(gld, 0.12, 45, 1.2), size=(W, H))

# ---- chihaya (dancer's coat): pine and crane crests, 4.4 x 3.6 studs centred on (0, -1.1)
(k, r), (dk, dr) = canvas(2)
rnd = np.random.default_rng(5)
for row in range(6):
    for col in range(7):
        x = (col + 0.5 + 0.5 * (row % 2)) / 7 * W
        y = (row + 0.5) / 6 * H
        if (row + col) % 2:                                                               # crane in flight
            for s in (-1, 1):
                stroke(dr, [(x, y + 8), (x + s * 26, y - 14), (x + s * 56, y - 2)], 7, 1)
                stroke(dr, [(x, y + 8), (x + s * 20, y + 4), (x + s * 42, y + 14)], 5, 1)
            stroke(dr, [(x, y + 30), (x, y), (x + 3, y - 34)], 5, 2)
        else:                                                                             # pine tuft
            for i in range(11):
                a = math.radians(180 + 18 * i)
                stroke(dk, [(x, y + 16), (x + math.cos(a) * 20, y + 16 + math.sin(a) * 22), (x + math.cos(a) * 38, y + 16 + math.sin(a) * 42)], 3, 1)
save("chihaya_ink.png", r=brushify(k, 0.2, 51, 0.8), g=brushify(r, 0.2, 52, 0.8), size=(W, H))
