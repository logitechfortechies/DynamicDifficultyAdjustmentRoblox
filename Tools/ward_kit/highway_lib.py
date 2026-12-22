# highway_lib.py - shared parts for the Tokyo Death Highway kit (Dec 22 2026), on top of ward_kit.py
# Same rules as the ward kit: 1 unit = 1 stud, front = -Y, origin on the ground, one mesh per material group,
# box-projected UVs at 8 studs a tile so the TLN_Ward* weathered PBR sets fit.
# New here: walls that know which holes you can walk through (colliders), inside skins, glazing with broken panes,
# suspended ceilings with fallen tiles, shop shelves, fridges, counters, beds, racks, stairs you can fight on.
import bpy, bmesh, math, json, os, sys, random
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
_src = open(os.path.join(HERE, "ward_kit.py"), encoding="utf-8").read().rsplit('if __name__ == "__main__":', 1)[0]
WK = {"__name__": "ward_kit", "__file__": os.path.join(HERE, "ward_kit.py")}
exec(compile(_src, "ward_kit.py", "exec"), WK)
OUT = os.path.join(WK["ROOT"], "Assets", "Props", "Highway")
os.makedirs(OUT, exist_ok=True)
WK["OUT"] = OUT
Kit, T, Rz, Rx, Ry = WK["Kit"], WK["T"], WK["Rz"], WK["Rx"], WK["Ry"]
side, ac_unit, downpipe, parapet, water_tank = WK["side"], WK["ac_unit"], WK["downpipe"], WK["parapet"], WK["water_tank"]
WK["COLORS"].update({
    "InWall": (0.72, 0.70, 0.64), "InTile": (0.80, 0.82, 0.80), "FloorTile": (0.55, 0.54, 0.50), "CeilTile": (0.78, 0.77, 0.72),
    "Grid": (0.45, 0.46, 0.46), "Dark": (0.03, 0.03, 0.03), "ShelfSteel": (0.62, 0.62, 0.60), "GoodsRed": (0.55, 0.13, 0.10),
    "GoodsBlue": (0.14, 0.26, 0.42), "GoodsPale": (0.78, 0.74, 0.62), "GoodsGreen": (0.22, 0.38, 0.20), "Carton": (0.52, 0.38, 0.24),
    "Paper": (0.82, 0.80, 0.74), "Accent": (0.55, 0.12, 0.10), "Accent2": (0.12, 0.30, 0.24), "RackBlue": (0.12, 0.22, 0.42),
    "RackOrange": (0.70, 0.30, 0.08), "Mattress": (0.70, 0.68, 0.62), "Blanket": (0.30, 0.16, 0.16), "Cushion": (0.24, 0.26, 0.30),
    "Steel": (0.46, 0.47, 0.49), "Pallet": (0.48, 0.36, 0.22), "Rubble": (0.46, 0.44, 0.41), "Hazard": (0.74, 0.56, 0.12),
    "LampOff": (0.62, 0.62, 0.58), "Asphalt": (0.10, 0.10, 0.11), "Marking": (0.80, 0.79, 0.72), "Olive": (0.27, 0.30, 0.20),
    "CarPaint": (0.60, 0.61, 0.62), "CarDark": (0.06, 0.06, 0.07), "Chrome": (0.62, 0.63, 0.65), "RustDeep": (0.32, 0.15, 0.08), "Carpet": (0.36, 0.16, 0.14), "Wire": (0.05, 0.05, 0.05),
})


# ------------------------------------------------------------------ walls you can walk through where there is a door
def _runs(L, z0, z1, holes):
    xa0, xb0 = -L / 2, L / 2
    hs = [(max(h[0], xa0), min(h[1], xb0), max(h[2], z0), min(h[3], z1)) for h in holes]
    zs = sorted(set([z0, z1] + [h[2] for h in hs] + [h[3] for h in hs]))
    out = []
    for za, zb in zip(zs, zs[1:]):
        if zb - za < 0.05: continue
        cz = (za + zb) / 2
        cuts = sorted([(h[0], h[1]) for h in hs if h[2] < cz < h[3]])
        x = xa0
        for a, b in cuts:
            if a - x > 0.05: out.append((x, a, za, zb))
            x = max(x, b)
        if xb0 - x > 0.05: out.append((x, xb0, za, zb))
    # join strips with the same span
    out.sort()
    res = []
    for r in out:
        if res and res[-1][0] == r[0] and res[-1][1] == r[1] and abs(res[-1][3] - r[2]) < 1e-3:
            res[-1] = (r[0], r[1], res[-1][2], r[3])
        else: res.append(r)
    return res


def wall(k, g, L, z0, z1, t=1.0, doors=(), windows=(), skin="InWall", skirting=True):
    """outer face at y=0, inward +y. doors = open holes (walk / shoot through), windows = holes with glass (solid)."""
    holes = list(doors) + list(windows)
    k.wall(g, L, z0, z1, t, holes)
    if skin:
        for a, b, za, zb in _runs(L, z0, z1, holes):
            k.box(skin, ((a + b) / 2, t + 0.06, (za + zb) / 2), (b - a, 0.12, zb - za))
        if skirting:
            for a, b, za, zb in _runs(L, z0, z0 + 0.7, doors):
                k.box("Trim", ((a + b) / 2, t + 0.18, z0 + 0.35), (b - a, 0.14, 0.7), bevel=0.04)
    for a, b, za, zb in _runs(L, z0, z1, doors):
        k.col(((a + b) / 2, t / 2, (za + zb) / 2), (b - a, t, zb - za))


def doorframe(k, xa, xb, za, zb, t=1.0, g="Frame", w=0.35):
    for x in (xa + w / 2, xb - w / 2):
        k.box(g, (x, t / 2, (za + zb) / 2), (w, t + 0.4, zb - za), bevel=0.05)
    k.box(g, ((xa + xb) / 2, t / 2, zb - w / 2), (xb - xa, t + 0.4, w), bevel=0.05)


def shards(k, xa, xb, za, zb, y):
    """what is left in the frame of a smashed pane"""
    r = k.rnd
    n = 7
    for i in range(n):
        x = xa + (xb - xa) * i / n
        w = (xb - xa) / n
        h = r.uniform(0.15, 0.9) * (1.6 if i in (0, n - 1) else 1)
        k.prism("Glass", [(x, za), (x + w, za), (x + w * r.uniform(0.2, 0.8), za + h)], 'y', y, y + 0.06)
        if r.random() < 0.6:
            h = r.uniform(0.15, 0.7)
            k.prism("Glass", [(x + w, zb), (x, zb), (x + w * r.uniform(0.2, 0.8), zb - h)], 'y', y, y + 0.06)


def glazing(k, xa, xb, za, zb, t=1.0, bays=4, broken=0.25, transom=None, blinds=0.0):
    """shop glass: aluminium frame, bays, some panes smashed. Give the hole to wall() as a window."""
    fy = t * 0.5
    k.box("Frame", ((xa + xb) / 2, fy, za + 0.18), (xb - xa, 0.5, 0.36), bevel=0.05)
    k.box("Frame", ((xa + xb) / 2, fy, zb - 0.18), (xb - xa, 0.5, 0.36), bevel=0.05)
    if transom: k.box("Frame", ((xa + xb) / 2, fy, transom), (xb - xa, 0.4, 0.28), bevel=0.04)
    w = (xb - xa) / bays
    for i in range(bays + 1):
        k.box("Frame", (min(max(xa + w * i, xa + 0.15), xb - 0.15), fy, (za + zb) / 2), (0.3, 0.46, zb - za - 0.5), bevel=0.04)
    for i in range(bays):
        a, b = xa + w * i + 0.15, xa + w * (i + 1) - 0.15
        spans = [(za + 0.36, transom - 0.14), (transom + 0.14, zb - 0.36)] if transom else [(za + 0.36, zb - 0.36)]
        for j, (z0, z1) in enumerate(spans):
            if j == 0 and k.rnd.random() < broken: shards(k, a, b, z0, z1, fy)
            else: k.box("Glass", ((a + b) / 2, fy, (z0 + z1) / 2), (b - a, 0.08, z1 - z0))
        if k.rnd.random() < blinds:
            top = zb - 0.6
            drop = k.rnd.uniform(0.35, 0.8) * (zb - za - 1)
            for q in range(int(drop / 0.42)):
                k.push(T((a + b) / 2, fy + 0.5, top - q * 0.42) @ Rx(k.rnd.uniform(20, 38)))
                k.box("Curtain", (0, 0, 0), (b - a, 0.36, 0.03))
                k.pop()


def boards(k, xa, xb, za, zb, y=-0.2, n=4):
    for i in range(n):
        z = za + (zb - za) * (i + 0.5) / n
        k.push(T((xa + xb) / 2 + k.rnd.uniform(-0.3, 0.3), y - k.rnd.uniform(0, 0.12), z) @ Ry(k.rnd.uniform(-8, 8)))
        k.box("Boards", (0, 0, 0), (xb - xa + 1.2, 0.16, min(1.1, (zb - za) / n * 0.8)), bevel=0.04)
        k.pop()


# ------------------------------------------------------------------ floors, ceilings, roofs
def floor(k, W, D, z=0.1, g="FloorTile", x=0, y=0):
    k.box(g, (x, y, z - 0.25), (W, D, 0.5))
    k.col((x, y, z - 0.5), (W, D, 1.0))


def slab(k, W, D, z, th=1.0, g="Concrete", x=0, y=0, holes=()):
    """upper floor / roof slab with rectangular holes (x0, x1, y0, y1): visual + collider"""
    rects = [(x - W / 2, x + W / 2, y - D / 2, y + D / 2)]
    for h in holes:
        nxt = []
        for a, b, c, d in rects:
            ha, hb, hc, hd = max(h[0], a), min(h[1], b), max(h[2], c), min(h[3], d)
            if ha >= hb or hc >= hd: nxt.append((a, b, c, d)); continue
            if hc > c: nxt.append((a, b, c, hc))
            if hd < d: nxt.append((a, b, hd, d))
            if ha > a: nxt.append((a, ha, hc, hd))
            if hb < b: nxt.append((hb, b, hc, hd))
        rects = nxt
    for a, b, c, d in rects:
        k.box(g, ((a + b) / 2, (c + d) / 2, z - th / 2), (b - a, d - c, th))
        k.col(((a + b) / 2, (c + d) / 2, z - th / 2), (b - a, d - c, th))


def ceiling(k, W, D, z, x=0, y=0, lights=(), missing=0.06, tile=4.0, keep=None):
    """suspended ceiling: tiles, T-bars, light troffers, fallen tiles on the floor"""
    k.box("CeilTile", (x, y, z + 0.12), (W, D, 0.2))
    nx, ny = int(round(W / tile)), int(round(D / tile))
    for i in range(1, nx): k.box("Grid", (x - W / 2 + W * i / nx, y, z - 0.02), (0.14, D, 0.1))
    for j in range(1, ny): k.box("Grid", (x, y - D / 2 + D * j / ny, z - 0.02), (W, 0.14, 0.1))
    lit = set()
    for (lx, ly, on) in lights:
        k.box("Lamp" if on else "LampOff", (lx, ly, z - 0.06), (7.4, 1.6, 0.16), bevel=0.04)
        k.box("Frame", (lx, ly, z - 0.02), (7.8, 2.0, 0.12))
        if on: k.anchor("light", (lx, ly, z - 1.2))
        lit.add((round(lx), round(ly)))
    for i in range(nx):
        for j in range(ny):
            if k.rnd.random() < missing:
                cx, cy = x - W / 2 + W * (i + 0.5) / nx, y - D / 2 + D * (j + 0.5) / ny
                if any(abs(cx - a) < 5 and abs(cy - b) < 3 for a, b in lit): continue
                k.box("Dark", (cx, cy, z - 0.03), (W / nx - 0.16, D / ny - 0.16, 0.12))
                if keep and not keep(cx, cy): continue
                if k.rnd.random() < 0.5: # hanging by one side
                    k.push(T(cx - tile / 2 + 0.2, cy, z - 0.1) @ Ry(k.rnd.uniform(50, 80)))
                    k.box("CeilTile", (tile / 2 - 0.2, 0, 0), (tile - 0.4, D / ny - 0.4, 0.12))
                    k.pop()
                    k.cyl("Wire", (cx + 0.6, cy, z), (cx + 0.9, cy + 0.3, z - k.rnd.uniform(1.5, 3)), 0.05, segs=5)
                else: # on the floor, in two pieces
                    for q in range(2):
                        k.push(T(cx + k.rnd.uniform(-1.5, 1.5), cy + k.rnd.uniform(-1.5, 1.5), 0.2 + q * 0.05) @ Rz(k.rnd.uniform(0, 180)) @ Rx(k.rnd.uniform(-4, 4)))
                        k.box("CeilTile", (0, 0, 0), (tile * 0.5, tile * 0.8, 0.14))
                        k.pop()


def flat_roof(k, W, D, z, g="Concrete", trim="Trim", ph=2.0, over=0.0, holes=(), plant=True, collide_parapet=True):
    slab(k, W + 2 * over, D + 2 * over, z + 1.0, 1.0, g, holes=holes)
    WW, DD = W + 2 * over, D + 2 * over
    for s, L in (("front", WW), ("back", WW), ("left", DD), ("right", DD)):
        k.push(side(s, WW, DD))
        k.box(g, (0, 0.35, z + 1.0 + ph / 2), (L, 0.7, ph))
        k.box(trim, (0, 0.35, z + 1.0 + ph + 0.12), (L + 0.3, 1.1, 0.28), bevel=0.05)
        if collide_parapet: k.col((0, 0.35, z + 1.0 + ph / 2), (L, 0.8, ph + 0.4))
        k.pop()
    if plant:
        n = max(2, int(W / 26))
        for i in range(n):
            ac_unit(k, -W / 2 + W * (i + 0.6) / n, D * 0.22, z + 1.0, yaw=180)
            k.cyl("Pipe", (-W / 2 + W * (i + 0.6) / n + 1.4, D * 0.22, z + 1.5), (-W / 2 + W * (i + 0.6) / n + 1.4, D * 0.44, z + 1.5), 0.14, segs=8)
        k.cyl("Pipe", (W * 0.3, -D * 0.1, z + 1.0), (W * 0.3, -D * 0.1, z + 3.4), 0.4, segs=12)
        k.cyl("Pipe", (W * 0.3, -D * 0.1, z + 3.3), (W * 0.3, -D * 0.1, z + 3.8), 0.65, segs=12)


def signboard(k, cx, y, z, w, h, kind="sign", depth=1.0, legs=False):
    """a light box: painted metal case, face for a SurfaceGui (anchor)"""
    k.box("SignBox", (cx, y, z), (w, depth, h), bevel=0.08)
    k.box("SignFace", (cx, y - depth / 2 - 0.03, z), (w - 0.5, 0.06, h - 0.5))
    k.anchor(kind, (cx, y - depth / 2 - 0.12, z), (w - 0.5, 0.1, h - 0.5))


def stairs(k, x, y0, y1, z0, z1, w, g="Concrete", rail=True, rails=(-1, 1)):
    """straight flight along +y from (y0, z0) up to (y1, z1); ramp collider so nobody trips"""
    n = max(4, int(round((z1 - z0) / 1.0)))
    dy, dz = (y1 - y0) / n, (z1 - z0) / n
    for i in range(n):
        k.box(g, (x, y0 + dy * (i + 0.5), z0 + dz * (i + 1) - dz * 0.5), (w, abs(dy) + 0.02, dz), bevel=0.04)
        k.box("Nosing", (x, y0 + dy * (i + 0.06), z0 + dz * (i + 1) + 0.02), (w - 0.2, 0.22, 0.05))
    for s in (-1, 1):
        k.prism(g, [(y0, z0), (y1, z1 - 0.2), (y1, z1 - 1.6), (y0 + (y1 - y0) * 0.12, z0)], 'x', x + s * w / 2 - 0.15, x + s * w / 2 + 0.15)
    L = math.hypot(y1 - y0, z1 - z0)
    a = math.degrees(math.atan2(z1 - z0, y1 - y0))
    k.push(T(x, (y0 + y1) / 2, (z0 + z1) / 2) @ Rx(a))
    k.col((0, 0, -0.4), (w, L, 0.8))
    k.pop()
    if rail:
        for s in rails:
            px = x + s * (w / 2 - 0.1)
            m = max(2, int(L / 3))
            for i in range(m + 1):
                yy, zz = y0 + (y1 - y0) * i / m, z0 + (z1 - z0) * i / m
                k.cyl("Rail", (px, yy, zz), (px, yy, zz + 3.4), 0.09, segs=8)
            for h in (3.4, 1.9): k.cyl("Rail", (px, y0, z0 + h), (px, y1, z1 + h), 0.1 if h > 3 else 0.06, segs=8)


def railing(k, p0, p1, z, h=3.6, collide=True):
    p0, p1 = Vector((p0[0], p0[1], z)), Vector((p1[0], p1[1], z))
    L = (p1 - p0).length
    n = max(1, int(L / 4))
    for i in range(n + 1):
        q = p0.lerp(p1, i / n)
        k.cyl("Rail", q, q + Vector((0, 0, h)), 0.1, segs=8)
    for hh in (h, h * 0.66, h * 0.33): k.cyl("Rail", p0 + Vector((0, 0, hh)), p1 + Vector((0, 0, hh)), 0.1 if hh == h else 0.06, segs=8)
    if collide:
        a = math.degrees(math.atan2(p1.y - p0.y, p1.x - p0.x))
        k.push(T(*((p0 + p1) / 2)) @ Rz(a))
        k.col((0, 0, h / 2), (L, 0.3, h))
        k.pop()


def column(k, x, y, z0, z1, s=1.8, g="Concrete", base=True):
    k.box(g, (x, y, (z0 + z1) / 2), (s, s, z1 - z0), bevel=0.12, segs=2)
    if base: k.box("Trim", (x, y, z0 + 0.5), (s + 0.4, s + 0.4, 1.0), bevel=0.08)
    k.col((x, y, (z0 + z1) / 2), (s, s, z1 - z0))


# ------------------------------------------------------------------ furniture (all with colliders you can take cover behind)
GOODS = ["GoodsRed", "GoodsBlue", "GoodsPale", "GoodsGreen", "Carton", "GoodsPale"]


def goods_row(k, x0, x1, y, z, d, hmax, fill=0.75):
    x = x0
    r = k.rnd
    while x < x1 - 0.4:
        w = r.uniform(0.5, 1.2)
        if r.random() < fill:
            h = r.uniform(0.45, 1) * hmax
            g = r.choice(GOODS)
            for q in range(max(1, int(w / 0.45))):
                if r.random() < 0.85:
                    k.box(g, (x + 0.22 + q * 0.45, y + r.uniform(-0.1, 0.1), z + h / 2), (0.38, d * r.uniform(0.6, 0.9), h), bevel=0.03)
        x += w


def gondola(k, x, y, L, yaw=0, h=5.6, double=True, fallen=False, fill=0.6):
    k.push(T(x, y, 0.1) @ Rz(yaw))
    if fallen: k.push(T(0, 1.6, 0.5) @ Rx(72))
    k.box("ShelfSteel", (0, 0, h / 2), (L, 0.16, h))
    for s in (-1, 1): k.box("ShelfSteel", (s * (L / 2 - 0.1), 0, h / 2), (0.2, 2.9 if double else 1.6, h), bevel=0.03)
    sides = (-1, 1) if double else (-1,)
    for sd in sides:
        for lv in range(4):
            z = 0.4 + lv * (h - 0.6) / 4
            k.box("ShelfSteel", (0, sd * 0.75, z), (L - 0.3, 1.35, 0.12))
            k.box("Accent" if lv % 2 == 0 else "ShelfSteel", (0, sd * 1.44, z + 0.03), (L - 0.3, 0.06, 0.28))
            if not fallen: goods_row(k, -L / 2 + 0.4, L / 2 - 0.4, sd * 0.75, z + 0.06, 1.1, (h - 0.6) / 4 - 0.35, fill)
    if fallen: k.pop()
    if fallen: k.col((0, -0.6, 0.9), (L, 5.4, 1.8))
    else: k.col((0, 0, h / 2), (L, 3.0 if double else 1.7, h))
    k.pop()
    if fallen:
        for i in range(14):
            k.push(T(x + k.rnd.uniform(-L / 2, L / 2), y + k.rnd.uniform(-5, 4), 0.3) @ Rz(k.rnd.uniform(0, 180)))
            k.box(k.rnd.choice(GOODS), (0, 0, 0), (0.5, 0.8, 0.4), bevel=0.03)
            k.pop()


def fridges(k, x, y, w, yaw=0, h=8.6, doors=5):
    k.push(T(x, y, 0.1) @ Rz(yaw))
    k.box("Body", (0, 0.9, h / 2), (w, 0.3, h))
    k.box("Body", (0, 0, 0.4), (w, 2.2, 0.8), bevel=0.05)
    k.box("Accent", (0, -0.1, h - 0.6), (w, 2.3, 1.2), bevel=0.06)
    for s in (-1, 1): k.box("Body", (s * (w / 2 - 0.12), 0, h / 2), (0.24, 2.1, h))
    dw = w / doors
    for i in range(doors):
        a = -w / 2 + dw * i
        for lv in range(4):
            z = 1.1 + lv * 1.55
            k.box("ShelfSteel", (a + dw / 2, 0.1, z), (dw - 0.1, 1.5, 0.08))
            goods_row(k, a + 0.15, a + dw - 0.1, 0.1, z + 0.04, 0.8, 1.1, 0.35)
        open_ = k.rnd.random() < 0.25
        k.push(T(a + 0.06, -1.05, 0) @ Rz(-70 if open_ else 0))
        for px in (0.08, dw - 0.2): k.box("Frame", (px, 0, h / 2 - 0.3), (0.16, 0.14, h - 2.0))
        for pz in (0.9, h - 1.35): k.box("Frame", (dw / 2 - 0.06, 0, pz), (dw - 0.2, 0.14, 0.18))
        k.box("Glass", (dw / 2 - 0.06, 0, h / 2 - 0.2), (dw - 0.4, 0.05, h - 2.3))
        k.cyl("Rail", (dw - 0.35, -0.16, 3), (dw - 0.35, -0.16, 5), 0.06, segs=6)
        k.pop()
    k.col((0, 0, h / 2), (w, 2.3, h))
    k.pop()


def counter(k, x, y, w, yaw=0, d=2.6, h=3.5, top="Trim", front="Accent2", register=True, glass=False):
    k.push(T(x, y, 0.1) @ Rz(yaw))
    k.box(front, (0, 0, h / 2 - 0.1), (w, d - 0.4, h - 0.2), bevel=0.05)
    k.box(top, (0, 0, h), (w + 0.3, d, 0.25), bevel=0.06, segs=2)
    k.box("Dark", (0, -d / 2 + 0.24, 0.25), (w - 0.1, 0.1, 0.5))
    n = max(1, int(w / 4))
    for i in range(1, n): k.box("Trim", (-w / 2 + w * i / n, -d / 2 + 0.17, h / 2), (0.12, 0.06, h - 0.6))
    if register:
        k.push(T(w * 0.25, 0.1, h + 0.12) @ Rz(k.rnd.uniform(-20, 20)))
        k.box("CarDark", (0, 0, 0.25), (1.5, 1.2, 0.5), bevel=0.06)
        k.push(T(0, 0.15, 0.75) @ Rx(-20))
        k.box("CarDark", (0, 0, 0.2), (1.3, 0.14, 0.9), bevel=0.04)
        k.pop(); k.pop()
        k.box("Paper", (-w * 0.2, 0.2, h + 0.15), (1.0, 0.7, 0.05))
    if glass:
        k.box("Glass", (0, -d * 0.2, h + 1.2), (w - 0.4, 0.08, 2.2))
        for s in (-1, 0, 1): k.box("Frame", (s * (w / 2 - 0.2), -d * 0.2, h + 1.2), (0.14, 0.16, 2.4))
    k.col((0, 0, h / 2), (w, d, h + 0.2))
    k.pop()


def table_set(k, x, y, yaw=0, seats=True, tipped=False):
    k.push(T(x, y, 0.1) @ Rz(yaw))
    if tipped: k.push(T(0, 0, 2.4) @ Rx(82))
    zt = 0 if tipped else 3.0
    k.box("Wood", (0, 0, zt), (7.0, 3.6, 0.28), bevel=0.08, segs=2)
    k.box("Frame", (0, 0, zt - 0.24), (6.4, 3.0, 0.2))
    for sx in (-2.6, 2.6):
        k.box("Rail", (sx, 0, zt - 1.6), (0.24, 0.4, 2.7))
        k.box("Rail", (sx, 0, zt - 2.9), (0.4, 2.8, 0.18), bevel=0.04)
    if tipped: k.pop(); k.col((0, 0.1, 1.8), (7.0, 1.0, 3.6))
    else: k.col((0, 0, 1.6), (7.0, 3.6, 3.2))
    if seats:
        for sx in (-2.0, 2.0):
            for sy in (-1, 1):
                k.push(T(sx + k.rnd.uniform(-0.4, 0.4), sy * k.rnd.uniform(2.7, 3.6), 0) @ Rz(k.rnd.uniform(-25, 25) + (0 if sy < 0 else 180)))
                if k.rnd.random() < 0.3: k.push(T(0, 0, 0.8) @ Rx(90))
                else: k.push(T(0, 0, 0))
                k.box("Cushion", (0, 0, 1.8), (1.6, 1.6, 0.24), bevel=0.08, segs=2)
                k.box("Cushion", (0, -0.75, 3.1), (1.6, 0.18, 1.5), bevel=0.07, segs=2)
                for lx in (-0.65, 0.65):
                    for ly in (-0.65, 0.65): k.cyl("Rail", (lx, ly, 0), (lx, ly, 1.75), 0.07, segs=6)
                    k.cyl("Rail", (lx, -0.75, 1.8), (lx, -0.75, 3.7), 0.06, segs=6)
                k.pop(); k.pop()
    k.pop()


def bed(k, x, y, yaw=0, messy=True):
    k.push(T(x, y, 0.1) @ Rz(yaw))
    k.box("Wood", (0, 0, 0.8), (5.2, 8.6, 0.7), bevel=0.08)
    k.box("Wood", (0, 4.3, 2.2), (5.4, 0.35, 3.6), bevel=0.08)
    k.box("Mattress", (0, 0, 1.55), (4.9, 8.2, 0.9), bevel=0.22, segs=3)
    k.box("Mattress", (-1.1, 3.2, 2.2), (2.0, 1.3, 0.5), bevel=0.2, segs=3)
    k.push(T(0.3, -1.2, 2.05) @ Rz(k.rnd.uniform(-9, 9)))
    k.box("Blanket", (0, 0, 0), (5.2, 5.0, 0.3), bevel=0.12, segs=2)
    k.box("Blanket", (0.6, 2.3, 0.22), (4.4, 1.0, 0.36), bevel=0.14, segs=2)
    k.pop()
    k.col((0, 0, 1.0), (5.2, 8.6, 2.0))
    k.pop()


def locker_row(k, x, y, n, yaw=0, h=7.4):
    k.push(T(x, y, 0.1) @ Rz(yaw))
    w = 1.6
    for i in range(n):
        cx = (i - (n - 1) / 2) * w
        k.box("Steel", (cx, 0.1, h / 2), (w - 0.04, 1.8, h), bevel=0.04)
        op = k.rnd.random() < 0.3
        k.push(T(cx - w / 2 + 0.06, -0.86, 0) @ Rz(-k.rnd.uniform(40, 100) if op else 0))
        k.box("Door", (w / 2 - 0.05, 0, h / 2), (w - 0.14, 0.1, h - 0.3), bevel=0.03)
        for q in range(4): k.box("Dark", (w / 2 - 0.05, -0.06, h - 1.0 - q * 0.22), (0.8, 0.03, 0.08))
        k.pop()
        if op: k.box("Dark", (cx, -0.78, h / 2), (w - 0.2, 0.04, h - 0.4))
    k.col((0, 0, h / 2), (n * w, 1.9, h))
    k.pop()


def desk(k, x, y, yaw=0, monitor=True):
    k.push(T(x, y, 0.1) @ Rz(yaw))
    k.box("Wood", (0, 0, 2.95), (6.4, 3.0, 0.24), bevel=0.06)
    for s in (-1, 1): k.box("Steel", (s * 2.5, 0.1, 1.4), (1.3, 2.6, 2.8), bevel=0.05)
    for q in range(3): k.box("Trim", (2.5, -1.24, 0.6 + q * 0.85), (1.1, 0.06, 0.7), bevel=0.02)
    if monitor:
        k.push(T(-0.6, 0.6, 3.1) @ Rz(k.rnd.uniform(-20, 20)))
        k.box("CarDark", (0, 0, 1.1), (2.1, 0.2, 1.3), bevel=0.05)
        k.box("Dark", (0, -0.11, 1.1), (1.9, 0.03, 1.1))
        k.box("CarDark", (0, 0.05, 0.25), (0.3, 0.2, 0.6)); k.box("CarDark", (0, 0, 0.05), (1.1, 0.8, 0.1))
        k.pop()
        k.box("CarDark", (-0.5, -0.6, 3.12), (1.6, 0.6, 0.08))
    for q in range(4):
        k.push(T(k.rnd.uniform(-2.6, 2.6), k.rnd.uniform(-1, 1), 3.09 + q * 0.012) @ Rz(k.rnd.uniform(0, 180)))
        k.box("Paper", (0, 0, 0), (0.7, 1.0, 0.012)); k.pop()
    k.col((0, 0, 1.55), (6.4, 3.0, 3.1))
    k.pop()


def carton(k, x, y, z, s=(2.2, 1.8, 1.6), yaw=None, collide=False):
    k.push(T(x, y, z) @ Rz(k.rnd.uniform(0, 90) if yaw is None else yaw))
    k.box("Carton", (0, 0, s[2] / 2), s, bevel=0.04)
    k.box("Paper", (0, 0, s[2] + 0.005), (0.28, s[1] + 0.02, 0.02))
    k.box("Paper", (0, -s[1] / 2 - 0.005, s[2] * 0.75), (0.28, 0.02, s[2] * 0.5))
    if collide: k.col((0, 0, s[2] / 2), s)
    k.pop()


def pallet(k, x, y, z=0.1, yaw=0, load=0):
    k.push(T(x, y, z) @ Rz(yaw))
    for i in range(6): k.box("Pallet", (-2.2 + i * 0.88, 0, 0.5), (0.7, 4.6, 0.12))
    for yy in (-2, 0, 2):
        k.box("Pallet", (0, yy, 0.38), (5, 0.5, 0.12))
        for xx in (-2.1, 0, 2.1): k.box("Pallet", (xx, yy, 0.18), (0.6, 0.5, 0.3))
    top = 0.56
    for lv in range(load):
        for i in range(2):
            for j in range(2):
                if lv == load - 1 and k.rnd.random() < 0.35: continue
                carton(k, -1.15 + i * 2.3 + k.rnd.uniform(-0.1, 0.1), -1.1 + j * 2.2, top + lv * 1.85, (2.2, 2.05, 1.8), yaw=k.rnd.uniform(-4, 4))
    hh = 0.56 + load * 1.85
    k.col((0, 0, hh / 2), (5.0, 4.6, hh))
    k.pop()


def rack(k, x, y, bays, yaw=0, h=15.0, levels=3, d=4.4, bw=9.0):
    """warehouse pallet racking"""
    k.push(T(x, y, 0.1) @ Rz(yaw))
    L = bays * bw
    for i in range(bays + 1):
        px = -L / 2 + i * bw
        for py in (-d / 2, d / 2):
            k.box("RackBlue", (px, py, h / 2), (0.36, 0.3, h))
            k.box("RackBlue", (px, py, 0.05), (0.8, 0.8, 0.1))
        for q in range(int(h / 2.5)):
            a, b = (-d / 2, d / 2) if q % 2 == 0 else (d / 2, -d / 2)
            k.cyl("RackBlue", (px, a, 0.6 + q * 2.4), (px, b, 0.6 + (q + 1) * 2.4), 0.09, segs=5)
        k.col((px, 0, h / 2), (0.5, d, h))
    for lv in range(levels):
        z = 0.2 if lv == 0 else 0.2 + lv * (h - 1.5) / (levels - 1) * 0.98
        for b in range(bays):
            cx = -L / 2 + (b + 0.5) * bw
            if lv > 0:
                for py in (-d / 2, d / 2): k.box("RackOrange", (cx, py, z), (bw - 0.4, 0.22, 0.6), bevel=0.03)
                k.col((cx, 0, z), (bw, d, 0.6))
            for s in (-1, 1):
                r = k.rnd.random()
                if r < 0.62: pallet(k, cx + s * 2.2, 0, z + (0.3 if lv else -0.1), yaw=90, load=k.rnd.choice([1, 1, 2]) if h / levels > 4.6 else 1)
    k.pop()


def debris(k, x0, x1, y0, y1, n=20, big=0):
    r = k.rnd
    for i in range(n):
        x, y = r.uniform(x0, x1), r.uniform(y0, y1)
        t = r.random()
        k.push(T(x, y, 0.13 + i * 0.002) @ Rz(r.uniform(0, 360)))
        if t < 0.5: k.box("Paper", (0, 0, 0), (r.uniform(0.6, 1.1), r.uniform(0.8, 1.4), 0.012))
        elif t < 0.75: k.box(r.choice(GOODS), (0, 0, 0.14), (0.4, r.uniform(0.4, 0.9), 0.3), bevel=0.03)
        else:
            s = r.uniform(0.25, 0.6)
            k.push(Rx(r.uniform(0, 60)) @ Ry(r.uniform(0, 60)))
            k.box("Rubble", (0, 0, s * 0.3), (s * 1.6, s, s * 0.8), bevel=0.08)
            k.pop()
        k.pop()
    for i in range(big):
        x, y = r.uniform(x0, x1), r.uniform(y0, y1)
        carton(k, x, y, 0.1, (r.uniform(1.6, 2.6), r.uniform(1.4, 2.2), r.uniform(1.2, 1.9)), collide=True)


def partition(k, x, y, L, yaw, z1, doors=(), g="InWall", t=0.7, z0=0.1):
    """inside wall centred on (x, y) along local x"""
    k.push(T(x, y, 0) @ Rz(yaw) @ T(0, -t / 2, 0))
    k.wall(g, L, z0, z1, t, doors)
    for a, b, za, zb in _runs(L, z0, z1, doors): k.col(((a + b) / 2, t / 2, (za + zb) / 2), (b - a, t, zb - za))
    for a, b, za, zb in _runs(L, z0, z0 + 0.7, doors):
        for yy in (-0.06, t + 0.06): k.box("Trim", ((a + b) / 2, yy, z0 + 0.35), (b - a, 0.12, 0.7))
    for h in doors: doorframe(k, h[0], h[1], h[2], h[3], t, w=0.3)
    k.pop()


def open_door(k, x, y, w, h, yaw, g="Door", swing=70):
    """a door leaf left open (no collider: nobody should get stuck on it)"""
    k.push(T(x, y, 0.1) @ Rz(yaw + swing))
    k.box(g, (w / 2, 0, h / 2), (w - 0.2, 0.22, h - 0.2), bevel=0.04)
    k.box("Rail", (w - 0.7, -0.2, h * 0.42), (0.7, 0.12, 0.14), bevel=0.03)
    k.box("Glass", (w * 0.55, 0, h * 0.72), (w * 0.35, 0.26, h * 0.28))
    k.pop()


def build(PIECES, names, views=None):
    WK["PIECES"] = PIECES
    prev = WK["preview"]
    out = {}
    for nm in names:
        WK["clear_scene"]()
        k = PIECES[nm]()
        for g in list(k.groups):
            if len(k.groups[g].faces) == 0: k.groups.pop(g)
        objs, tris = WK["build_objects"](k)
        path = WK["export"](k, objs)
        prev(k, objs)
        for suf, d, dist, hide in (views or {}).get(nm, []):
            hidden = [o for o in objs if any(o.name.endswith("_" + h) or o.name[len(k.name) + 1:].rstrip("0123456789") == h for h in hide)]
            for o in hidden: o.hide_render = True
            prev(k, objs, suf, dirv=d, dist=dist)
            for o in hidden: o.hide_render = False
        man = {"name": k.name, "groups": tris, "colliders": k.colliders, "anchors": k.anchors, "fbx": path}
        json.dump(man, open(os.path.join(WK["MAN"], k.name + ".json"), "w"))
        out[nm] = {"tris": sum(tris.values()), "groups": len(tris), "colliders": len(k.colliders), "anchors": len(k.anchors), "kb": os.path.getsize(path) // 1024}
        print("BUILT", nm, json.dumps(out[nm]))
    print("SUMMARY", json.dumps(out))
