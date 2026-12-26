# Scope pictures (Dec 24 2026): what the eye sees through a rifle scope. 1024 px, drawn with cairo + numpy.
#   ring    the eyepiece: rubber edge, black housing with soft inner fall-off, lens-coating tint at the rim, dust (transparent middle)
#   shadow  the crescent that slides in when the eye is off centre or the gun kicks (a big soft hole in black)
#   pso     PSO-1 reticle (AS VAL): chevrons, 10-mil lines, range curve          mil   marksman's mil reticle (M1500)
#   lpvo    centre dot + horseshoe (1-8x)
import cairocffi as cairo, numpy as np, math
from PIL import Image
N = 1024; C = N / 2
yy, xx = np.mgrid[0:N, 0:N].astype(np.float32); r = np.hypot(xx - C + .5, yy - C + .5) / C          # 1 = edge of the square
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def save(rgb, a, name):
    im = np.dstack([np.clip(rgb, 0, 1), np.clip(a, 0, 1)]); Image.fromarray((im * 255 + .5).astype(np.uint8), "RGBA").save(name)
rng = np.random.default_rng(7)
# ---- ring: clear to 0.80, soft field stop 0.80-0.835, dark tube wall with faint threads and a light catch, rubber lip to the edge
field = ss(0.792, 0.832, r)
ang = np.arctan2(yy - C, xx - C)
wall = 0.010 + 0.018 * ss(0.84, 0.90, r) * (0.55 + 0.45 * np.cos(ang + 2.2)) + 0.010 * (np.sin(r * 640) > 0.55) * ss(0.85, 0.87, r) * (1 - ss(0.925, 0.935, r))
lip = np.exp(-((r - 0.945) / 0.012) ** 2) * (0.050 + 0.040 * np.cos(ang + 2.0)); catch = np.exp(-((r - 0.838) / 0.004) ** 2) * (0.045 + 0.045 * np.cos(ang - 0.8))
grey = wall + lip + catch + rng.normal(0, 0.0022, r.shape)
rgb = np.dstack([grey * 1.0, grey * 1.01, grey * 1.05])
# inside the glass: vignette, violet-green coating right at the rim, a little dust
vig = 0.42 * ss(0.50, 0.80, r) ** 2.2
coat = np.exp(-((r - 0.775) / 0.022) ** 2) * 0.16
inA = np.clip(vig + coat, 0, 1)
inRGB = np.dstack([0.02 + 0.30 * coat, 0.02 + 0.16 * coat, 0.03 + 0.55 * coat])
dust = np.zeros_like(r)
for _ in range(46):
    a, q = rng.uniform(0, 6.283), 0.74 * math.sqrt(rng.uniform(0.05, 1)); x, y, s = C + math.cos(a) * q * C, C + math.sin(a) * q * C, rng.uniform(0.7, 2.0)
    dust = np.maximum(dust, np.exp(-((xx - x) ** 2 + (yy - y) ** 2) / (2 * s * s)) * rng.uniform(0.10, 0.30))
inA = np.maximum(inA, dust * 0.8)
A = inA * (1 - field) + field; RGB = inRGB * (1 - field[..., None]) + rgb * field[..., None]
A = np.where(r > 0.985, 1 - ss(0.985, 0.9995, r) * 0.0, A)
save(RGB, A, "ring.png")
# ---- shadow: black everywhere but a soft hole a little smaller than the field, drawn on a square twice the size of the view
save(np.zeros((N, N, 3), np.float32), ss(0.36, 0.52, r), "shadow.png")

def surf():
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, N, N); c = cairo.Context(s); c.set_line_cap(cairo.LINE_CAP_BUTT); return s, c
def out(s, name):
    b = np.frombuffer(bytes(s.get_data()), np.uint8).reshape(N, N, 4).astype(np.float32) / 255; a = b[..., 3:4]
    col = np.where(a > 0, b[..., 2::-1] / np.maximum(a, 1e-4), 0); Image.fromarray((np.dstack([col, a]) * 255 + .5).astype(np.uint8), "RGBA").save(name)
INK = (1, 1, 1, 0.97); RED = (0.80, 0.11, 0.07, 0.96)
def ln(c, x0, y0, x1, y1, w, col=INK): c.set_source_rgba(*col); c.set_line_width(w); c.move_to(x0, y0); c.line_to(x1, y1); c.stroke()
def txt(c, x, y, t, sz, col=INK, al="c"):
    c.select_font_face("DejaVu Sans", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_NORMAL); c.set_font_size(sz); e = c.text_extents(t); c.set_source_rgba(*col)
    c.move_to(x - (e[2] / 2 if al == "c" else e[2] if al == "r" else 0), y + sz * 0.36); c.show_text(t)
# ---- PSO: 1 mil = 11.5 px (6 degree field)
s, c = surf(); m = 11.5
def chev(y, w, h, lw):
    c.set_source_rgba(*INK); c.set_line_width(lw); c.set_line_join(cairo.LINE_JOIN_MITER); c.move_to(C - w, y + h); c.line_to(C, y); c.line_to(C + w, y + h); c.stroke()
chev(C, 9.5, 15, 3.0)
for i in (1, 2, 3): chev(C + 46 * i, 7.5, 11.5, 2.4)
for sx in (1, -1):
    ln(c, C + sx * m * 1.6, C, C + sx * m * 10, C, 2.0)
    for i in range(1, 11):
        h = 15 if i == 10 else 11 if i == 5 else 7
        ln(c, C + sx * m * i * 1.0 * 1.0, C, C + sx * m * i, C + h, 1.8)
    txt(c, C + sx * m * 10, C - 13, "10", 17)
    ln(c, C + sx * m * 14, C, C + sx * 392, C, 2.0)
# range curve, lower left: the height of a standing man (1.7 m) at 200..1000 m
bx, by, k = C - 250, C + 236, 150.0
hs = [(2, 98), (4, 49), (6, 33), (8, 25), (10, 20)]
ln(c, bx, by, bx + 196, by, 2.0); c.set_source_rgba(*INK); c.set_line_width(2.0)
P = [(bx + 14 + i * 1.0, by - 98 * (2.0 / (2.0 + 8.0 * (i / 168.0)))) for i in range(0, 169, 4)]
c.move_to(*P[0]); [c.line_to(*q) for q in P[1:]]; c.stroke()
for d, h in hs:
    x = bx + 14 + (d - 2) / 8.0 * 168; ln(c, x, by - h, x, by - h - 7, 1.8); txt(c, x, by - h - 17, str(d), 16)
txt(c, bx + 206, by - 2, "1.7", 15, al="l")
out(s, "pso.png")
# ---- MIL: fine cross with half-mil hashes, numbers, heavy outer posts, open centre with a dot
s, c = surf(); m = 34.0
for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
    ln(c, C + dx * 7, C + dy * 7, C + dx * m * 8.2, C + dy * m * 8.2, 1.6); ln(c, C + dx * m * 8.2, C + dy * m * 8.2, C + dx * 420, C + dy * 420, 7.0)
    for i in range(1, 17):
        q = i * m / 2; h = (13 if i % 4 == 0 else 9) if i % 2 == 0 else 5
        if dx: ln(c, C + dx * q, C - h, C + dx * q, C + h, 1.5)
        else: ln(c, C - h, C + dy * q, C + h, C + dy * q, 1.5)
        if i % 4 == 0 and i < 16:
            if dx: txt(c, C + dx * q, C + 25, str(i // 2), 14)
            elif dy > 0: txt(c, C + 21, C + dy * q, str(i // 2), 14, al="l")
for i in range(1, 8):                                                 # hold-over tree
    for j in range(1, 1 + min(4, 1 + i // 2)):
        for sx in (1, -1): c.set_source_rgba(*INK); c.arc(C + sx * j * m, C + i * m, 1.7, 0, 6.2832); c.fill()
out(s, "mil.png")
s, c = surf(); c.set_source_rgba(*RED); c.arc(C, C, 2.6, 0, 6.2832); c.fill(); out(s, "mil_dot.png")
# ---- LPVO: dot, horseshoe, three posts, drop marks
s, c = surf(); c.set_source_rgba(*RED); c.arc(C, C, 3.4, 0, 6.2832); c.fill()
c.set_line_width(5.0); c.arc(C, C, 40, math.radians(-225), math.radians(45)); c.stroke(); out(s, "lpvo_dot.png")
s, c = surf()
for i, w in ((1, 20), (2, 14), (3, 9)): ln(c, C - w, C + 40 + 26 * i, C + w, C + 40 + 26 * i, 1.8)
ln(c, C, C + 52, C, C + 160, 1.6)
for dx, dy in ((1, 0), (-1, 0), (0, 1)): ln(c, C + dx * 62, C + dy * (62 if dx else 160), C + dx * 200, C + dy * 210, 1.8); ln(c, C + dx * 200, C + dy * 210, C + dx * 420, C + dy * 420, 8.0)
out(s, "lpvo.png")
