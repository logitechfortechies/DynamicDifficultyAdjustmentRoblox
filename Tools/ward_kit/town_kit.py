# town_kit.py - the new Yomikawa Ward (Dec 25 2026): buildings made of pieces that really break.
#   blender -b --factory-startup -P town_kit.py -- all | TK_Wall TK_HoleA ...
# One bay = 12 wide, one storey = 13 high. Wall pieces: outer face at y=0, inward +y, bottom centre at the origin, 1 thick.
# Every wall piece can be swapped for TK_HoleA / TK_HoleB (you walk and shoot through) and then TK_Gone (only stubs).
# Floor pieces: centre of the bay, top face at z=0 (1 thick), swapped for TK_FloorHole.
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
_s = open(os.path.join(HERE, "highway_kit.py"), encoding="utf-8").read().split("PIECES.update(")[0]
exec(compile(_s, "highway_kit.py", "exec"), globals())
PIECES = {}
window, balcony = WK["window"], WK["balcony"]
OUT = os.path.join(WK["ROOT"], "Assets", "Props", "Town"); os.makedirs(OUT, exist_ok=True); WK["OUT"] = OUT
WK["COLORS"].update({"Skin": (0.66, 0.62, 0.54), "Core": (0.40, 0.39, 0.37), "Scorch": (0.07, 0.06, 0.055), "Mud": (0.16, 0.12, 0.09), "Kerb": (0.56, 0.55, 0.52),
    "Tactile": (0.72, 0.56, 0.14), "Stone": (0.36, 0.36, 0.34), "StoneDark": (0.24, 0.24, 0.23), "Moss": (0.16, 0.22, 0.10), "LineWhite": (0.8, 0.79, 0.74),
    "HospGreen": (0.12, 0.36, 0.26), "Sheet": (0.74, 0.76, 0.74), "Timber": (0.30, 0.20, 0.13), "Rope": (0.62, 0.54, 0.36), "SteelPile": (0.30, 0.17, 0.11), "Canvas": (0.24, 0.27, 0.17), "LampFace": (0.8, 0.78, 0.7), "Ofuda": (0.80, 0.76, 0.62), "Ink": (0.05, 0.03, 0.03), "Plastic": (0.16, 0.30, 0.46), "Lamp": (0.9, 0.86, 0.74)})
B, FH, t = 12.0, 13.0, 1.0
def lerp(a, b, s): return a + (b - a) * s


def plinth(k, xa=-6, xb=6):
    k.box("Trim", ((xa + xb) / 2, -0.09, 0.55), (xb - xa, 0.22, 1.1), bevel=0.05)

def belt(k):
    """the band at every floor and the thin joints that make a flat wall look built"""
    k.box("Trim", (0, -0.14, FH - 0.42), (B, 0.34, 0.84), bevel=0.06)
    k.box("Trim", (0, -0.2, FH - 0.9), (B, 0.16, 0.12))

def joints(k, zs=(4.3, 8.0), xs=()):
    for z in zs: k.box("Dark", (0, -0.012, z), (B, 0.03, 0.07))
    for x in xs: k.box("Dark", (x, -0.012, 6.5), (0.07, 0.03, 12))

def panel(k, holes_open=(), holes_glass=(), plain=False):
    wall(k, "Skin", B, 0, FH, t, holes_open, holes_glass)
    plinth_runs = _runs(B, 0, 1.0, list(holes_open))
    for a, b, za, zb in plinth_runs: plinth(k, a, b)
    belt(k)


def w_plain():
    k = Kit("TK_Wall", 3); panel(k); joints(k, xs=(-2.0, 2.0))
    downpipe(k, 5.2, FH, bottom=0.0)
    k.cyl("Pipe", (-5.2, -0.16, 0.6), (-5.2, -0.16, 9.4), 0.07, segs=8); k.box("AC", (-5.2, -0.34, 9.9), (0.9, 0.5, 1.2), bevel=0.06)
    for z in (2, 5.5, 9): k.box("Pipe", (-5.2, -0.14, z), (0.34, 0.1, 0.12))
    k.box("Frame", (1.0, -0.16, 10.3), (1.8, 0.3, 1.2), bevel=0.05)
    for i in range(5): k.box("Dark", (1.0, -0.32, 9.9 + i * 0.2), (1.5, 0.04, 0.07))
    return k

def w_win():
    k = Kit("TK_Win", 4); h = (-4.2, 4.2, 3.6, 10.0); panel(k, (), [h]); joints(k, zs=(2.3,))
    window(k, h[0], h[1], h[2], h[3], t, style="curtain", mull=2)
    k.box("Trim", (0, -0.3, 10.25), (9.4, 0.7, 0.4), bevel=0.06)
    ac_unit(k, 3.0, -0.75, 0.9 + 0.2); k.box("Rail", (3.0, -0.6, 1.0), (2.4, 1.1, 0.14))
    k.cyl("Pipe", (4.7, -0.12, 1.6), (4.7, -0.12, 10.8), 0.09, segs=8)
    return k

def w_win2():
    """two narrow windows, one of them smashed and boarded"""
    k = Kit("TK_WinB", 5); a, b = (-4.9, -0.9, 3.4, 10.2), (0.9, 4.9, 3.4, 10.2); panel(k, [], [a, b]); joints(k, zs=(2.2, 11.0))
    window(k, *a, t, style="boards", mull=1); window(k, *b, t, style="dark", mull=1)
    k.box("Trim", (0, -0.12, 6.8), (1.2, 0.26, 6.8), bevel=0.06)
    return k

def w_balcony():
    k = Kit("TK_Balcony", 6); h = (-4.6, 4.6, 0.1, 9.6); panel(k, [(-4.6, 0.2, 0.1, 9.6)], [(0.2, 4.6, 0.1, 9.6)])
    k.box("Frame", (0, t * 0.45, 9.45), (9.2, 0.4, 0.3))
    for x in (-4.45, 0.2, 4.45): k.box("Frame", (x, t * 0.45, 4.8), (0.3, 0.4, 9.4))
    k.box("Glass", (2.35, t * 0.45, 4.8), (4.0, 0.08, 9.0)); k.box("Curtain", (3.2, t + 0.25, 4.9), (2.4, 0.12, 8.8)); k.box("Curtain", (-4.0, t + 0.25, 4.9), (1.0, 0.2, 8.8))
    balcony(k, -5.6, 5.6, 0.1, 3.6, ac=True, laundry=True)
    k.col((0, -1.8, -0.2), (11.2, 3.6, 0.6)); k.col((0, -3.5, 1.9), (11.2, 0.3, 3.6))
    for x in (-5.55, 5.55): k.col((x, -1.8, 1.9), (0.3, 3.6, 3.6))
    return k

def w_door():
    k = Kit("TK_Door", 7); d = (-3.7, 3.7, 0.0, 10.0); panel(k, [d]); joints(k, zs=(), xs=())
    doorframe(k, *d, t, w=0.4); k.box("Glass", (0, t / 2, 11.0), (6.6, 0.1, 0.8))
    k.box("Concrete", (0, -1.7, 10.9), (9.4, 3.4, 0.45), bevel=0.08); k.box("Trim", (0, -3.4, 10.85), (9.6, 0.25, 0.7), bevel=0.06)
    k.box("LampOff", (0, -1.7, 10.62), (2.4, 0.7, 0.12), bevel=0.03)
    k.box("Concrete", (0, -0.9, 0.12), (8.6, 1.8, 0.24), bevel=0.06)
    open_door(k, -3.3, 0.9, 3.4, 9.6, 0, swing=84); open_door(k, 3.3, 0.9, 3.4, 9.6, 180, swing=-78)
    k.box("Frame", (4.7, -0.1, 5.2), (0.7, 0.24, 1.3), bevel=0.05); k.box("Paper", (-4.8, -0.03, 5.6), (1.2, 0.03, 1.7))
    return k

def w_shop():
    k = Kit("TK_Shop", 8); d, g1 = (-5.4, 0.2, 0.0, 9.6), (0.2, 5.4, 1.2, 9.6)
    wall(k, "Skin", B, 0, FH, t, [d], [g1]); plinth(k, 0.2, 5.4); belt(k)
    k.box("Frame", (-2.6, t / 2, 9.45), (5.6, 0.5, 0.3)); k.box("Frame", (-5.25, t / 2, 4.8), (0.3, 0.5, 9.6)); k.box("Frame", (0.2, t / 2, 4.8), (0.36, 0.5, 9.6))
    k.box("Frame", (-4.4, 0.95, 4.7), (1.7, 0.16, 9.2), bevel=0.04); k.box("Glass", (-4.4, 0.95, 4.7), (1.3, 0.08, 8.6))
    glazing(k, 0.3, 5.4, 1.2, 9.6, t, bays=2, broken=0.6, transom=7.6)
    signboard(k, 0, -0.55, 11.1, 11.6, 2.3)
    k.push(T(0, -0.2, 9.75) @ Rx(24)); k.box("Cloth", (0, -1.7, 0), (11.4, 3.4, 0.09)); k.pop()
    for x in (-5.5, 0, 5.5): k.cyl("Rail", (x, -0.1, 8.6), (x, -3.0, 8.5), 0.06, segs=6)
    for i in range(9): k.box("Cloth", (-5.2 + i * 1.3, -3.3, 8.05), (1.2, 0.07, 0.7))
    return k

def w_shutter():
    k = Kit("TK_Shutter", 9); d = (-5.0, 5.0, 0.0, 9.8); wall(k, "Skin", B, 0, FH, t, [d]); belt(k)
    roller(k, d[0], d[1], d[2], d[3], t, drop=0.52); signboard(k, 0, -0.62, 11.5, 10.8, 1.7)
    return k


# ------------------------------------------------------------------ what a hit leaves
def outer_pts(n):
    """along the edge of the panel from the bottom left, up, over and down to the bottom right"""
    L = FH * 2 + B; out = []
    for i in range(n + 1):
        s = L * i / n
        out.append((-6, s) if s <= FH else ((-6 + s - FH, FH) if s <= FH + B else (6, FH - (s - FH - B))))
    for c in ((-6, FH), (6, FH)):
        j = min(range(n + 1), key=lambda i: (out[i][0] - c[0]) ** 2 + (out[i][1] - c[1]) ** 2); out[j] = c
    return out

def jag(r, n, xl, xr, top, rough, seed_off=0.0):
    """the torn edge: same direction of travel as outer_pts, open at the floor"""
    cx, hw = (xl + xr) / 2, (xr - xl) / 2; out = []; ns = [r.uniform(-1, 1) for _ in range(n + 1)]; ns = [(ns[max(0, i - 1)] + ns[i] * 1.4 + ns[min(n, i + 1)]) / 2.6 for i in range(n + 1)]
    for i in range(n + 1):
        a = math.pi * (1 - i / n); c, s = math.cos(a), math.sin(a)
        e = 0.62
        x = cx + hw * (abs(c) ** e) * (1 if c >= 0 else -1); z = top * (max(0.0, s) ** e)
        k_ = 0 if i in (0, n) else ns[i] * rough * 1.5
        out.append((x + k_ * (0.6 + 0.4 * abs(c)), 0.0 if i in (0, n) else max(0.0, z + k_ * abs(s))))
    return out

def ring(k, g, outer, inner, y0, y1, edge=None, r=None, face=True, back=True):
    """plate with a torn opening between y0 (outside) and y1, edge = group of the broken face"""
    b = bmesh.new(); n = len(outer)
    def V(p, y): return b.verts.new((p[0], y, p[1]))
    f0, f1 = [V(p, y0) for p in outer], [V(p, y0) for p in inner]
    r0, r1 = [V(p, y1) for p in outer], [V(p, y1) for p in inner]
    for i in range(n - 1):
        if face: b.faces.new((f0[i], f0[i + 1], f1[i + 1], f1[i]))
        if back: b.faces.new((r0[i + 1], r0[i], r1[i], r1[i + 1]))
    for v0, v1 in ((f0, r0),):
        for i in range(n - 1): b.faces.new((v0[i + 1], v0[i], v1[i], v1[i + 1]))
    bmesh.ops.delete(b, geom=[f for f in b.faces if f.calc_area() < 1e-6], context='FACES_ONLY')
    k.merge(g, b)
    if edge: # crumbled inside face: three rows with noise
        b = bmesh.new(); rows = []
        for q in range(5):
            s = q / 4; y = lerp(y0, y1, s); row = []
            for i, p in enumerate(inner):
                d = 0 if q in (0, 4) or i in (0, n - 1) else r.uniform(-0.32, 0.12)
                m = (p[0] * (1 - d * 0.06), max(0, p[1] - d * (0.5 if p[1] > 1 else 0)))
                row.append(b.verts.new((m[0], y, m[1])))
            rows.append(row)
        for q in range(4):
            for i in range(n - 1): b.faces.new((rows[q][i], rows[q][i + 1], rows[q + 1][i + 1], rows[q + 1][i]))
        k.merge(edge, b)

def rebar(k, r, inner, n, y=0.5, L=(0.8, 2.4)):
    for _ in range(n):
        i = r.randrange(3, len(inner) - 3); p = inner[i]; q = Vector((0.0 - p[0], 0, 4.6 - p[1])).normalized()
        a = Vector((p[0], y + r.uniform(-0.25, 0.25), p[1])) - q * 0.5; ln = r.uniform(*L); m = a + q * ln * 0.6; e = m + (q + Vector((r.uniform(-0.6, 0.6), r.uniform(-1.4, 0.7), r.uniform(-0.9, 0.2)))) * ln * 0.45
        k.cyl("RustDeep", a, m, 0.055, segs=6); k.cyl("RustDeep", m, e, 0.05, segs=6)

def lump(k, g, c, s, r, sub=1):
    """a broken lump: a box with its corners knocked off"""
    b = bmesh.new(); bmesh.ops.create_cube(b, size=1.0); bmesh.ops.subdivide_edges(b, edges=b.edges[:], cuts=sub, use_grid_fill=True)
    R = Rz(r.uniform(0, 360)) @ Rx(r.uniform(-40, 40)) @ Ry(r.uniform(-40, 40))
    for v in b.verts:
        v.co = Vector((v.co.x * s[0] * r.uniform(0.72, 1.08), v.co.y * s[1] * r.uniform(0.72, 1.08), v.co.z * s[2] * r.uniform(0.7, 1.08))); v.co = R @ v.co + Vector(c)
    k.merge(g, b)

def spill(k, r, n, xa, xb, ya, yb, smax=1.3, skin=0.3):
    for _ in range(n):
        u = r.random(); s = lerp(0.18, smax, u ** 2.2); x = r.gauss((xa + xb) / 2, (xb - xa) / 4.2); y = r.gauss((ya + yb) / 2, (yb - ya) / 4.2)
        lump(k, "Skin" if r.random() < skin else "Rubble", (x, y, s * 0.28), (s * r.uniform(0.9, 1.7), s * r.uniform(0.7, 1.2), s * r.uniform(0.5, 0.9)), r)

def hole(name, seed, xl, xr, top):
    k = Kit(name, seed); r = k.rnd; n = 54; o = outer_pts(n)
    core = jag(r, n, xl, xr, top, 0.42); skin = [(p[0] * 1.09 + (0.0), (p[1] * 1.05 + 0.12) if p[1] > 0 else 0) for p in jag(r, n, xl, xr, top, 0.6)]
    inner = [(p[0] * 1.16, p[1] * 1.09 if p[1] > 0 else 0) for p in jag(r, n, xl, xr, top, 0.7)]
    clampx = lambda P: [(max(-5.9, min(5.9, x)), min(12.4, z)) for x, z in P]
    core, skin, inner = clampx(core), clampx(skin), clampx(inner)
    ring(k, "Skin", o, skin, 0.0, 0.14, "Skin", r, back=False); ring(k, "Core", o, core, 0.1, 0.96, "Core", r); ring(k, "InWall", o, inner, 0.95, 1.12, "InWall", r)
    # soot round the opening, thin enough to read as burnt plaster
    soot = [(p[0] * r.uniform(1.05, 1.16), min(12.7, p[1] * r.uniform(1.02, 1.1)) if p[1] > 0 else 0) for p in skin]; soot = [(max(-6, min(6, x)), z) for x, z in soot]
    ring(k, "Scorch", soot, skin, -0.012, 0.0, None, r, back=False)
    belt(k); rebar(k, r, core, 15)
    for (a, b_) in ((-6, core[0][0]), (core[-1][0], 6)): plinth(k, a, b_)
    spill(k, r, 34, xl - 0.6, xr + 0.6, -3.4, 3.6, 1.5)
    zmax = max(p[1] for p in core); a, b_ = min(p[0] for p in core) + 0.5, max(p[0] for p in core) - 0.5
    k.col(((-6 + a) / 2, 0.5, FH / 2), (a + 6, 1.0, FH)); k.col(((6 + b_) / 2, 0.5, FH / 2), (6 - b_, 1.0, FH)); k.col((0, 0.5, (zmax - 0.4 + FH) / 2), (B, 1.0, FH - zmax + 0.4))
    return k

def gone():
    """nothing but stubs: the panel is out"""
    k = Kit("TK_Gone", 31); r = k.rnd; n = 60; o = outer_pts(n)
    inn = []
    for i, p in enumerate(o):
        d = r.uniform(0.25, 1.25); c = (0.0, 6.0); v = Vector((c[0] - p[0], c[1] - p[1])).normalized(); q = (p[0] + v.x * d, max(0, p[1] + v.y * d)); inn.append(q if 0 < i < n else (p[0] + (0.9 if i == 0 else -0.9), 0))
    ring(k, "Core", o, inn, 0.1, 0.95, "Core", r); rebar(k, r, inn, 22, L=(0.6, 1.9)); ring(k, "Skin", o, [(lerp(p[0], q[0], 0.7), lerp(p[1], q[1], 0.7)) for p, q in zip(o, inn)], 0.0, 0.12, "Skin", r, back=False)
    spill(k, r, 46, -5.5, 5.5, -3.8, 4.2, 1.9)
    for x in (-3.6, 1.8): lump(k, "Core", (x, r.uniform(-1.5, 1.5), 0.6), (3.2, 2.2, 0.9), r, 2)
    return k

def post():
    k = Kit("TK_Post", 12); k.box("Trim", (0, 0, FH / 2), (1.5, 1.5, FH), bevel=0.1, segs=2); k.box("Trim", (0, 0, 0.6), (1.8, 1.8, 1.2), bevel=0.08); k.box("Trim", (0, 0, FH - 0.42), (1.85, 1.85, 0.84), bevel=0.08); k.col((0, 0, FH / 2), (1.5, 1.5, FH))
    return k


# ------------------------------------------------------------------ floors, roof, stairs
def beams(k):
    for y in (-5.7, 0, 5.7): k.box("Core", (0, y, -1.35), (12, 0.7, 0.8), bevel=0.06)
    k.box("InWall", (0, 0, -1.02), (12, 12, 0.06))

def fl(name, top, seed):
    k = Kit(name, seed); k.box("Core", (0, 0, -0.55), (12, 12, 0.9)); k.box(top, (0, 0, -0.05), (12, 12, 0.1)); beams(k); k.col((0, 0, -0.5), (12, 12, 1.0))
    if top == "FloorTile": k.box("LampOff", (0, 2.8, -1.2), (5.6, 1.1, 0.24), bevel=0.05)
    return k

def fl_hole():
    k = Kit("TK_FloorHole", 41); r = k.rnd; n = 48
    def sq(a): c, s = math.cos(a), math.sin(a); m = 6 / max(abs(c), abs(s)); return (c * m, s * m)
    ang = sorted(set([2 * math.pi * i / n for i in range(n)] + [math.pi / 4 + i * math.pi / 2 for i in range(4)])); N = len(ang)
    rad = [r.uniform(3.4, 4.6) for _ in ang]
    def lay(g, z0, z1, f, e=True):
        b = bmesh.new(); A = [sq(a) for a in ang]; I = [(math.cos(a) * q * f, math.sin(a) * q * f) for a, q in zip(ang, rad)]
        t0, t1 = [b.verts.new((*p, z1)) for p in A], [b.verts.new((*p, z1)) for p in I]; m = [b.verts.new((p[0] * r.uniform(0.9, 1.06), p[1] * r.uniform(0.9, 1.06), (z0 + z1) / 2)) for p in I]; u0, u1 = [b.verts.new((*p, z0)) for p in A], [b.verts.new((*p, z0)) for p in I]
        for i in range(N):
            j = (i + 1) % N; b.faces.new((t0[i], t0[j], t1[j], t1[i])); b.faces.new((u0[j], u0[i], u1[i], u1[j])); b.faces.new((t1[i], t1[j], m[j], m[i])); b.faces.new((m[i], m[j], u1[j], u1[i])); b.faces.new((t0[j], t0[i], u0[i], u0[j]))
        bmesh.ops.recalc_face_normals(b, faces=b.faces); k.merge(g, b)
    lay("FloorTile", -0.1, 0.0, 1.1); lay("Core", -1.0, -0.1, 1.0); lay("InWall", -1.08, -1.0, 1.12)
    for i in range(16):
        a = r.uniform(0, 6.28); q = 4.0; p = Vector((math.cos(a) * q, math.sin(a) * q, -0.5)); d = Vector((-math.cos(a), -math.sin(a), 0)); L = r.uniform(0.8, 2.2); m = p + d * L * 0.5; k.cyl("RustDeep", p, m, 0.055, segs=6); k.cyl("RustDeep", m, m + (d + Vector((0, 0, -r.uniform(0.5, 1.6)))) * L * 0.5, 0.05, segs=6)
    for y in (-5.7, 5.7): k.box("Core", (0, y, -1.35), (12, 0.7, 0.8), bevel=0.06)
    for (x, y, sx, sy) in ((0, -5.0, 12, 2.0), (0, 5.0, 12, 2.0), (-5.0, 0, 2.0, 8), (5.0, 0, 2.0, 8)): k.col((x, y, -0.5), (sx, sy, 1.0))
    return k

def stair(mid=False):
    """two flights in one bay, from this floor to the next one (z 0 -> 13). Comes out at the front edge. No slab above this bay"""
    k = Kit("TK_StairM" if mid else "TK_Stair", 14)
    stairs(k, -3.0, -3.6, 3.2, 0.0, 6.5, 5.4, rails=(1,)); stairs(k, 3.0, 3.2, -3.6, 6.5, 13.0, 5.4, rails=(-1,))
    k.box("Core", (0, 4.6, 6.1), (11.6, 2.8, 0.8), bevel=0.06); k.col((0, 4.6, 6.1), (11.6, 2.8, 0.8)); k.box("FloorTile", (0, 4.6, 6.52), (11.6, 2.8, 0.06))
    k.box("Core", (0, -4.8, 12.45), (12, 2.4, 0.9)); k.box("FloorTile", (0, -4.8, 12.95), (12, 2.4, 0.1)); k.col((0, -4.8, 12.5), (12, 2.4, 1.0))
    if not mid: railing(k, (-5.8, -3.5), (0.2, -3.5), 13.0) # (mid: the next flight starts there)
    railing(k, (-5.9, -3.5), (-5.9, 5.9), 13.0); railing(k, (5.9, -3.5), (5.9, 5.9), 13.0)
    return k

def para():
    """roof edge, 12 long, outer face y=0"""
    k = Kit("TK_Parapet", 15); k.box("Skin", (0, 0.4, 1.35), (12, 0.8, 2.7)); k.box("Trim", (0, 0.4, 2.85), (12, 1.3, 0.34), bevel=0.07); k.box("Trim", (0, -0.06, 0.2), (12, 0.2, 0.4), bevel=0.04); k.col((0, 0.4, 1.5), (12, 0.9, 3.0))
    return k

def roofkit(kind):
    k = Kit("TK_RoofBox" if kind == 0 else "TK_RoofGear", 16 + kind)
    if kind == 0: # stair house on the roof
        k.push(T(0, -6, 0)); wall(k, "Skin", 12, 0, 10.5, 0.8, [(-0.5, 5.4, 0, 9)]); doorframe(k, -0.5, 5.4, 0, 9, 0.8); k.pop()
        for s in (-1, 1): k.box("Skin", (s * 5.6, 0, 5.25), (0.8, 12, 10.5)); k.col((s * 5.6, 0, 5.25), (0.8, 12, 10.5))
        k.box("Skin", (0, 5.6, 5.25), (12, 0.8, 10.5)); k.col((0, 5.6, 5.25), (12, 0.8, 10.5)); slab(k, 13, 13, 11.3, 0.8); water_tank(k, -2.5, 2.0, 11.3)
    else:
        for x in (-3.4, 0.4): ac_unit(k, x, 1.0, 0.3); k.box("Rail", (x, 1.0, 0.15), (3, 1.4, 0.3)); k.col((x, 1.0, 1.2), (2.8, 1.2, 2.4))
        k.cyl("Pipe", (4.2, -2, 0), (4.2, -2, 3.6), 0.5, segs=14); k.cyl("Pipe", (4.2, -2, 3.4), (4.2, -2, 4.1), 0.8, segs=14); k.cyl("Pipe", (-4.6, 1.4, 0.4), (4.6, 1.4, 0.4), 0.16, segs=8); k.box("Concrete", (3.6, 3.6, 0.7), (3.0, 3.0, 1.4), bevel=0.1); k.col((3.6, 3.6, 0.7), (3, 3, 1.4))
    return k

def inner(name, seed, door):
    k = Kit(name, seed); k.push(T(0, -0.35, 0)); D = [(-3.2, 3.2, 0, 9.4)] if door else []
    k.wall("InWall", 12, 0, 12, 0.7, D)
    for a, b, za, zb in _runs(12, 0, 12, D): k.col(((a + b) / 2, 0.35, (za + zb) / 2), (b - a, 0.7, zb - za))
    for a, b, za, zb in _runs(12, 0, 0.7, D):
        for y in (-0.05, 0.75): k.box("Trim", ((a + b) / 2, y, 0.35), (b - a, 0.12, 0.7), bevel=0.03)
    if door: doorframe(k, -3.2, 3.2, 0, 9.4, 0.7, w=0.35)
    else: k.box("Frame", (3.6, -0.1, 4.6), (0.6, 0.12, 0.8)); k.box("Paper", (-2.4, -0.04, 6.2), (1.5, 0.03, 2.1)); k.box("Boards", (0.6, -0.06, 6.4), (3.4, 0.12, 2.3), bevel=0.03)
    k.pop(); return k

def inner_hole():
    k = Kit("TK_InHole", 24); r = k.rnd; n = 48; o = [(x, min(12.0, z)) for x, z in outer_pts(n)]; a = jag(r, n, -4.0, 3.8, 9.6, 0.5); b_ = [(p[0] * 1.12, p[1] * 1.07) for p in jag(r, n, -4.0, 3.8, 9.6, 0.6)]
    k.push(T(0, -0.35, 0)); ring(k, "InWall", o, b_, 0.0, 0.12, "InWall", r); ring(k, "Core", o, a, 0.1, 0.6, "Core", r); ring(k, "InWall", o, b_, 0.58, 0.7, "InWall", r)
    k.col((-5.1, 0.35, 6), (1.8, 0.7, 12)); k.col((5.0, 0.35, 6), (2.0, 0.7, 12)); k.col((0, 0.35, 10.7), (12, 0.7, 2.6)); k.pop(); spill(k, r, 24, -3.8, 3.8, -3, 3, 1.1, skin=0); return k


# ------------------------------------------------------------------ rubble and craters
def mound(name, seed, W, D, H, slabs):
    """what is left of a building. Height field, slabs, bars, lumps. Ramps you can climb"""
    k = Kit(name, seed); r = k.rnd; nx, ny = 34, 26; b = bmesh.new(); V = []
    def hgt(u, v): e = max(abs(u), abs(v)); return H * max(0, 1 - e ** 2.0) ** 0.9
    for i in range(nx + 1):
        row = []
        for j in range(ny + 1):
            u, v = i / nx * 2 - 1, j / ny * 2 - 1; h = hgt(u, v); ed = i in (0, nx) or j in (0, ny); row.append(b.verts.new((u * W / 2 + (0 if ed else r.uniform(-0.4, 0.4)), v * D / 2 + (0 if ed else r.uniform(-0.4, 0.4)), -0.3 if ed else h + r.uniform(-0.22, 0.3) + 0.5 * math.sin(u * 7 + v * 5 + seed))))
        V.append(row)
    for i in range(nx):
        for j in range(ny): b.faces.new((V[i][j], V[i + 1][j], V[i + 1][j + 1], V[i][j + 1]))
    k.merge("Rubble", b)
    for _ in range(slabs):
        u, v = r.uniform(-0.62, 0.62), r.uniform(-0.62, 0.62); h = hgt(u, v); s = (r.uniform(4, 9), r.uniform(3, 7), r.uniform(0.6, 1.0)); k.push(T(u * W / 2, v * D / 2, h + 0.5) @ Rz(r.uniform(0, 360)) @ Rx(r.uniform(-34, 34)) @ Ry(r.uniform(-24, 24)))
        k.box("Core", (0, 0, 0), s, bevel=0.12); k.box("Skin" if r.random() < 0.6 else "FloorTile", (0, 0, s[2] / 2 + 0.03), (s[0] * 0.94, s[1] * 0.92, 0.08))
        for q in range(5): x = -s[0] / 2 + s[0] * (q + 0.5) / 5; k.cyl("RustDeep", (x, s[1] / 2 - 0.2, 0), (x + r.uniform(-0.4, 0.4), s[1] / 2 + r.uniform(0.6, 1.9), r.uniform(-0.5, 0.7)), 0.06, segs=5)
        k.pop()
    for _ in range(int(W * D / 9)):
        u, v = r.uniform(-1.02, 1.02), r.uniform(-1.02, 1.02); s = lerp(0.4, 2.2, r.random() ** 2.4); lump(k, "Skin" if r.random() < 0.3 else ("Core" if r.random() < 0.5 else "Rubble"), (u * W / 2, v * D / 2, hgt(u, v) + s * 0.2), (s * 1.5, s, s * 0.75), r)
    for _ in range(14):
        u, v = r.uniform(-0.8, 0.8), r.uniform(-0.8, 0.8); p = Vector((u * W / 2, v * D / 2, hgt(u, v))); d = Vector((r.uniform(-1, 1), r.uniform(-1, 1), r.uniform(0.3, 1.2))).normalized(); k.cyl("RustDeep", p, p + d * r.uniform(2, 5), 0.08, segs=6)
    for _ in range(5): u, v = r.uniform(-0.6, 0.6), r.uniform(-0.6, 0.6); k.push(T(u * W / 2, v * D / 2, hgt(u, v) + 0.4) @ Rz(r.uniform(0, 360)) @ Rx(r.uniform(-20, 20))); k.box("Timber", (0, 0, 0), (r.uniform(5, 9), 0.5, 0.35), bevel=0.04); k.pop()
    # climbing surface: a stack of low steps, no walls anybody gets stuck on
    for q in range(5): f = 1 - q * 0.17; k.col((0, 0, H * (q + 0.5) / 5 - 0.1), (W * f * 0.92, D * f * 0.92, H / 5))
    return k

def crater():
    k = Kit("TK_Crater", 52); r = k.rnd; n, m = 44, 11; b = bmesh.new(); V = []
    prof = [(0.0, -0.0), (1.5, 0.02), (3.0, 0.06), (4.6, 0.16), (5.8, 0.5), (6.6, 0.95), (7.4, 1.0), (8.4, 0.62), (9.6, 0.26), (10.8, 0.08), (12, -0.05)]
    for i in range(n):
        a = i / n * 2 * math.pi; w = 1 + 0.12 * math.sin(a * 3 + 1) + 0.07 * math.sin(a * 7); V.append([b.verts.new((math.cos(a) * q * w * r.uniform(0.96, 1.04), math.sin(a) * q * w * r.uniform(0.96, 1.04), z + 0.05 + (r.uniform(-0.12, 0.16) if 2 < j < 9 else 0))) for j, (q, z) in enumerate(prof)][1:])
    c = b.verts.new((0, 0, 0.05))
    for i in range(n):
        j = (i + 1) % n; b.faces.new((c, V[i][0], V[j][0]))
        for q in range(len(V[i]) - 1): b.faces.new((V[i][q], V[i][q + 1], V[j][q + 1], V[j][q]))
    k.merge("Mud", b)
    for i in range(26): # lifted plates of asphalt round the rim
        a = r.uniform(0, 6.28); q = r.uniform(6.6, 8.6); s = r.uniform(0.9, 2.6); k.push(T(math.cos(a) * q, math.sin(a) * q, r.uniform(0.6, 1.0)) @ Rz(math.degrees(a)) @ Ry(r.uniform(8, 38))); k.box("Asphalt", (0, 0, 0), (s, s * r.uniform(0.7, 1.4), 0.34), bevel=0.05); k.pop()
    for i in range(60): a = r.uniform(0, 6.28); q = r.uniform(2, 13.5); s = r.uniform(0.15, 0.7); lump(k, "Rubble" if r.random() < 0.5 else "Asphalt", (math.cos(a) * q, math.sin(a) * q, 0.15 if q > 9 else 0.3), (s * 1.4, s, s * 0.7), r)
    return k

def chunks():
    """loose pieces the client throws around: one mesh group each"""
    k = Kit("TK_Chunks", 55); r = k.rnd
    for i in range(6): lump(k, "Core" if i % 2 else "Skin", (i * 5 - 12.5, 0, 0), (r.uniform(1.6, 2.8), r.uniform(1.2, 2.0), r.uniform(0.7, 1.3)), r, 2)
    return k
PIECES.update(TK_Wall=w_plain, TK_Win=w_win, TK_WinB=w_win2, TK_Balcony=w_balcony, TK_Door=w_door, TK_Shop=w_shop, TK_Shutter=w_shutter,
    TK_HoleA=lambda: hole("TK_HoleA", 21, -3.7, 3.5, 9.4), TK_HoleB=lambda: hole("TK_HoleB", 22, -4.6, 4.2, 7.8), TK_Gone=gone, TK_Post=post,
    TK_Floor=lambda: fl("TK_Floor", "FloorTile", 13), TK_Roof=lambda: fl("TK_Roof", "Concrete", 13), TK_FloorHole=fl_hole, TK_Stair=stair, TK_StairM=lambda: stair(True), TK_Parapet=para, TK_RoofBox=lambda: roofkit(0), TK_RoofGear=lambda: roofkit(1),
    TK_In=lambda: inner("TK_In", 18, False), TK_InDoor=lambda: inner("TK_InDoor", 19, True), TK_InHole=inner_hole,
    TK_RubbleL=lambda: mound("TK_RubbleL", 61, 48, 36, 9.0, 11), TK_RubbleS=lambda: mound("TK_RubbleS", 62, 26, 22, 5.5, 6), TK_Crater=crater, TK_Chunks=chunks)
for _p in ("town_part2.py", "town_castle.py", "town_part3.py", "town_part4.py", "town_part6.py", "town_part7.py", "town_part8.py"):
    _q = os.path.join(HERE, _p)
    if os.path.exists(_q): exec(compile(open(_q, encoding="utf-8").read(), _p, "exec"), globals())
V = {"TK_Boat": [("_b", (0.9, 1.0, 0.5), 0.8, []), ("_s", (-1, 0.1, 0.12), 0.8, [])], "TK_PlaneNose": [("_b", (0.5, 1.0, 0.3), 0.75, [])], "TK_PlaneTail": [("_b", (-0.2, -1.0, 0.25), 0.75, [])], "TC_Keep": [("_e", (1.0, -0.5, 0.05), 1.0, []), ("_n", (-0.7, 0.8, 0.5), 1.0, [])], "TK_HoleA": [("_in", (0.5, 1.0, 0.35), 1.15, [])], "TK_Win": [("_in", (0.5, 1.0, 0.35), 1.15, [])], "TK_Stair": [("_b", (0.6, 0.9, 0.5), 1.1, [])]}
if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["all"]
    build(PIECES, list(PIECES) if a == ["all"] else a, V)
