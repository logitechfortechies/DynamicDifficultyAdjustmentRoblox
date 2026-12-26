# sanctuary_war.py - the Sanctuary at war with the Union (Dec 24 2026), same kit rules as highway_kit.py
#   blender -b --factory-startup -P sanctuary_war.py -- all | SW_Command SW_Howitzer ...
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
_s = open(os.path.join(HERE, "highway_kit.py"), encoding="utf-8").read().split("PIECES.update(")[0]
exec(compile(_s, "highway_kit.py", "exec"), globals())
PIECES = {}
WK["COLORS"].update({"FlagNavy": (0.02, 0.04, 0.12), "FlagSilver": (0.7, 0.7, 0.72), "FlagGold": (0.6, 0.42, 0.1), "Rope": (0.5, 0.42, 0.28), "LampFace": (0.8, 0.78, 0.7), "Flag": (0.80, 0.78, 0.74), "FlagMark": (0.42, 0.03, 0.05), "Canvas": (0.24, 0.27, 0.17), "CanvasPale": (0.52, 0.48, 0.38), "Stone": (0.40, 0.40, 0.38), "Brass": (0.55, 0.40, 0.16), "Shell": (0.30, 0.33, 0.20), "Candle": (0.82, 0.78, 0.68),
                     "Flower": (0.70, 0.66, 0.62), "Leafs": (0.14, 0.24, 0.10), "Photo": (0.20, 0.19, 0.18), "Gun": (0.05, 0.05, 0.055), "MapTop": (0.55, 0.50, 0.38), "MapSea": (0.18, 0.26, 0.30), "MarkRed": (0.55, 0.05, 0.05), "MarkBlue": (0.10, 0.20, 0.42), "Wound": (0.30, 0.03, 0.03)})


def cloth(k, g, P, nu, nv, th=0.05):
    """a sheet from P(u, v) -> point, both sides"""
    b = bmesh.new()
    rows = []
    for s in (0, 1):
        rows.append([[None] * (nv + 1) for _ in range(nu + 1)])
        for i in range(nu + 1):
            for j in range(nv + 1):
                p = Vector(P(i / nu, j / nv)); q = Vector(P(min(1, i / nu + 0.01), j / nv)) - Vector(P(max(0, i / nu - 0.01), j / nv)); w = Vector(P(i / nu, min(1, j / nv + 0.01))) - Vector(P(i / nu, max(0, j / nv - 0.01)))
                n = q.cross(w); n = n.normalized() if n.length > 1e-9 else Vector((0, 1, 0))
                rows[s][i][j] = b.verts.new(p + n * (th / 2 if s else -th / 2))
    for i in range(nu):
        for j in range(nv):
            a = rows[1]; b.faces.new((a[i][j], a[i + 1][j], a[i + 1][j + 1], a[i][j + 1])); a = rows[0]; b.faces.new((a[i][j + 1], a[i + 1][j + 1], a[i + 1][j], a[i][j]))
    bmesh.ops.recalc_face_normals(b, faces=b.faces)
    k.merge(g, b)


def blossom(R, n=14):
    """five petals with a notch: the mark of Sakura. Rings of points for one petal each"""
    out = []
    for p in range(5):
        a0 = math.radians(90 + p * 72); pts = []
        for i in range(n + 1):
            t = i / n; s = t * 2 - 1
            r = R * (0.14 + 0.86 * (1 - abs(s) ** 2.6) ** 0.5) if abs(s) < 1 else R * 0.14
            if abs(s) < 0.22: r -= R * 0.17 * (1 - abs(s) / 0.22)
            a = a0 + s * math.radians(33) * (0.55 + 0.45 * (r / R)); pts.append((r * math.cos(a), r * math.sin(a)))
        out.append(pts)
    return out


def mark_on(k, P, cu, cv, R, w, h, off=0.07, g="FlagMark", rings=7):
    """the blossom laid on a cloth P(u,v) of size w x h; in rings, so it follows the folds"""
    def at(x, y, o):
        u, v = cu + x / w, cv + y / h; p = Vector(P(u, v)); q = Vector(P(u + 0.01, v)) - Vector(P(u - 0.01, v)); r = Vector(P(u, v + 0.01)) - Vector(P(u, v - 0.01)); return p + q.cross(r).normalized() * o
    for sgn in (1, -1):
        for pts in blossom(R, 18):
            m = (pts[8][0] * 0.55 + pts[10][0] * 0.05, pts[8][1] * 0.55 + pts[10][1] * 0.05); b = bmesh.new()
            grid = [[b.verts.new(at(m[0] + (x - m[0]) * i / rings, m[1] + (y - m[1]) * i / rings, sgn * off)) for x, y in pts] for i in range(1, rings + 1)]; c = b.verts.new(at(m[0], m[1], sgn * off)); n = len(pts)
            for i in range(n):
                j = (i + 1) % n; f = (c, grid[0][i], grid[0][j]); b.faces.new(f if sgn > 0 else f[::-1])
                for a, d in zip(grid, grid[1:]): f = (a[i], d[i], d[j], a[j]); b.faces.new(f if sgn > 0 else f[::-1])
            k.merge(g, b)
        k.cyl(g, at(0, 0, sgn * (off - 0.03)), at(0, 0, sgn * (off + 0.03)), R * 0.10, segs=16)


# ================================================================== the command center
def command():
    k = Kit("SW_Command", 121)
    W, D, H, t = 58.0, 46.0, 16.0, 1.6
    floor(k, W, D, g="Concrete")
    k.push(side('front', W, D))
    wall(k, "Concrete", W, 0, H, t, [(-8, 8, 0.1, 12)], [(-25, -13, 5, 10), (13, 25, 5, 10)])
    doorframe(k, -8, 8, 0.1, 12, t, w=0.5); glazing(k, -25, -13, 5, 10, t, bays=4, broken=0.0, blinds=0.6); glazing(k, 13, 25, 5, 10, t, bays=4, broken=0.0, blinds=0.6)
    for xa, xb in ((-8, -4.2), (4.2, 8)): k.box("Olive", ((xa + xb) / 2, 0.2 - 0.1, 6), (3.6, 0.36, 11.6), bevel=0.1); k.box("Steel", ((xa + xb) / 2, -0.16, 6), (3.0, 0.14, 0.4))
    for x in (-28, -10.4, 10.4, 28): k.box("Trim", (x, -0.5, H / 2), (1.8, 1.1, H + 2), bevel=0.12)
    slab(k, 24, 10, 13.4, 1.0, "Concrete", y=-5)
    for x in (-10.6, 10.6): column(k, x, -9, 0, 12.4, 1.5)
    signboard(k, 0, -10.2, 14.9, 26, 3.2, depth=0.7)
    for s in (-1, 1): k.anchor("banner", (s * 19, -0.3, 17.5), (7, 0.1, 12), text="b"); k.anchor("poster", (s * 9.2, -1.2, 6.2), (3.2, 0.1, 4.4))
    for s in (-1, 1):                                              # blast walls left and right of the way in
        k.push(T(s * 15, -9.5, 0) @ Rz(s * 8)); k.box("Concrete", (0, 0, 2.8), (9, 2.0, 5.6), bevel=0.25); k.box("Hazard", (0, -1.02, 4.9), (8.6, 0.06, 0.7)); k.col((0, 0, 2.8), (9, 2.0, 5.6)); k.pop()
    k.pop()
    k.push(side('back', W, D)); wall(k, "Concrete", W, 0, H, t, [(14, 23, 0.1, 10.5)], [(-22, -8, 6, 10)]); doorframe(k, 14, 23, 0.1, 10.5, t); glazing(k, -22, -8, 6, 10, t, bays=4, broken=0.0, blinds=0.5); downpipe(k, 27, H + 1); k.pop()
    for s in ('left', 'right'):
        k.push(side(s, W, D)); doors = [(-16, -7, 0.1, 10.5)] if s == 'right' else []
        wall(k, "Concrete", D - 3.2, 0, H, t, doors, [(2, 16, 6, 10)]); glazing(k, 2, 16, 6, 10, t, bays=4, broken=0.0, blinds=0.6)
        if doors: doorframe(k, -16, -7, 0.1, 10.5, t)
        ac_unit(k, -2, -1.4, 0.2); k.pop()
    flat_roof(k, W, D, H, ph=2.4)
    zr = H + 1.0                                                   # on the roof: mast, dish, aerials, an AC block, a searchlight post
    for a, b in ((-20, 12),):
        for i in range(3): q = math.radians(90 + i * 120); k.cyl("Rail", (a + 1.5 * math.cos(q), b + 1.5 * math.sin(q), zr), (a + 0.4 * math.cos(q), b + 0.4 * math.sin(q), zr + 30), 0.16, segs=8)
        for z in range(0, 30, 3):
            r0, r1 = 1.5 - 1.1 * z / 30, 1.5 - 1.1 * (z + 3) / 30
            for i in range(3):
                q0, q1 = math.radians(90 + i * 120), math.radians(210 + i * 120)
                k.cyl("Rail", (a + r0 * math.cos(q0), b + r0 * math.sin(q0), zr + z), (a + r1 * math.cos(q1), b + r1 * math.sin(q1), zr + z + 3), 0.07, segs=5)
        k.cyl("Rail", (a, b, zr + 30), (a, b, zr + 36), 0.09, segs=8)
        for z in (24, 27, 30): k.push(T(a, b, zr + z) @ Rz(z * 40)); k.box("Body", (0, -0.9, 0), (0.9, 0.35, 2.4), bevel=0.1); k.pop()
        k.col((a, b, zr + 12), (2.4, 2.4, 24))
    k.push(T(16, 8, zr) @ Rz(-25)); k.cyl("Steel", (0, 0, 0), (0, 0, 3.4), 0.5, segs=16); k.push(T(0, -0.4, 5.2) @ Rx(38))    # dish
    for i in range(9):
        r0, r1 = 3.6 * i / 9, 3.6 * (i + 1) / 9
        tmp = bmesh.new(); n = 36; a_ = [tmp.verts.new((r0 * math.cos(q * 2 * math.pi / n), r0 * r0 * 0.09 * -1 + 0.9, r0 * math.sin(q * 2 * math.pi / n))) for q in range(n)]; b_ = [tmp.verts.new((r1 * math.cos(q * 2 * math.pi / n), -r1 * r1 * 0.09 + 0.9, r1 * math.sin(q * 2 * math.pi / n))) for q in range(n)]
        c_ = [tmp.verts.new(v.co + Vector((0, 0.12, 0))) for v in a_]; d_ = [tmp.verts.new(v.co + Vector((0, 0.12, 0))) for v in b_]
        for q in range(n):
            j = (q + 1) % n
            if i: tmp.faces.new((a_[q], a_[j], b_[j], b_[q])); tmp.faces.new((c_[q], d_[q], d_[j], c_[j]))
            else: tmp.faces.new((a_[q], b_[j], b_[q])) if False else None
        if i == 0:
            cc = tmp.verts.new((0, 0.9, 0)); [tmp.faces.new((cc, b_[(q + 1) % n], b_[q])) for q in range(n)]
        for v in [v for v in tmp.verts if not v.link_faces]: tmp.verts.remove(v)
        k.merge("Body", tmp)
    k.cyl("Steel", (0, 0.9, 0), (0, -2.6, 0), 0.08, segs=8); k.cyl("Body", (0, -2.9, 0), (0, -2.3, 0), 0.32, segs=14); k.pop(); k.col((0, 0, 3), (4, 4, 6)); k.pop()
    zc = H - 0.6
    for x in range(-24, 25, 12): k.box("Trim", (x, 0, zc + 0.1), (1.0, D - 3.4, 1.0), bevel=0.08)                      # bare beams, cable trays
    for y in (-8, 9): k.box("Rail", (0, y, zc - 0.7), (W - 4, 1.2, 0.12)); [k.cyl("Wire", (-W / 2 + 2, y - 0.4 + i * 0.27, zc - 0.55), (W / 2 - 2, y - 0.4 + i * 0.27, zc - 0.55), 0.1, segs=6) for i in range(4)]
    for x, y in ((-18, -6), (0, -1), (18, -6), (-18, 14), (18, 14)):
        k.box("Lamp", (x, y, zc - 1.5), (7, 1.0, 0.24), bevel=0.05); k.box("Steel", (x, y, zc - 1.3), (7.4, 1.5, 0.2)); [k.cyl("Rail", (x + s * 3, y, zc - 1.2), (x + s * 3, y, zc), 0.04, segs=5) for s in (-1, 1)]; k.anchor("light", (x, y, zc - 3))
    # the map table: raised land, sea, unit blocks
    k.push(T(0, -2, 0.1))
    k.box("Wood", (0, 0, 3.0), (17, 10.5, 0.5), bevel=0.08); k.box("Wood", (0, 0, 3.45), (17.4, 10.9, 0.5), bevel=0.1); k.box("MapSea", (0, 0, 3.66), (16.4, 9.9, 0.12))
    for x in (-7.4, 0, 7.4):
        for y in (-4.2, 4.2): k.box("Wood", (x, y, 1.4), (0.7, 0.7, 2.9), bevel=0.06)
    k.box("Wood", (0, 0, 1.0), (15, 8.6, 0.25))
    land = [(-7.4, -1.6), (-6.2, -3.2), (-4.4, -3.0), (-3.4, -4.2), (-1.4, -3.7), (0.8, -4.3), (2.6, -3.4), (5.0, -3.0), (6.9, -1.4), (7.4, 0.6), (5.6, 1.6), (4.4, 2.9), (2.2, 3.1), (0.4, 4.2), (-1.8, 3.5), (-3.2, 3.9), (-4.4, 2.5), (-6.4, 1.6)]
    k.prism("MapTop", land, 'z', 3.72, 3.92)
    for i in range(5):                                             # the mountains, in card layers like a sand table
        s = 0.72 - i * 0.13; k.prism("MapTop", [(x * s + 0.6 * math.sin(i), y * s + 0.3 * math.cos(i * 2)) for x, y in land], 'z', 3.92 + i * 0.13, 4.05 + i * 0.13)
    for x, y in ((-5, 2.6), (-3.2, 3.1), (-1.0, 3.2), (1.6, 2.9), (3.6, 2.4), (-2.0, 2.3), (0.4, 2.4), (5.6, 1.0)): k.box("MarkRed", (x, y, 4.35), (0.7, 0.5, 0.42), bevel=0.05)
    for x, y in ((-5.6, 0.0), (-3.4, 0.5), (-1.2, 0.8), (1.2, 0.7), (3.4, 0.4), (5.4, -0.4), (0, -2.6), (2.6, -1.8), (-3.0, -1.7)): k.box("MarkBlue", (x, y, 4.55 if abs(x) < 4 else 4.2), (0.7, 0.5, 0.42), bevel=0.05)
    k.cyl("MarkRed", (-3, 4.2, 4.2), (1.5, 1.2, 4.75), 0.07, segs=6); k.box("Paper", (6.4, -4.0, 3.76), (2.6, 1.7, 0.03)); k.box("Paper", (-6.6, -4.2, 3.76), (1.7, 2.3, 0.03)); k.cyl("Wood", (6.0, -3.0, 3.86), (8.0, -4.4, 3.86), 0.05, segs=6)
    k.col((0, 0, 2.2), (17.4, 10.9, 4.4)); k.pop()
    # back wall: the big front line map, radio racks either side
    k.box("Steel", (0, D / 2 - t - 0.35, 8.2), (25, 0.5, 11.0), bevel=0.1); k.push(T(0, D / 2 - t - 0.62, 8.2)); k.anchor("warmap", (0, 0, 0), (24.2, 0.1, 10.2)); k.pop()
    for x in (-22, -18.6, 18.6 - 3.6):
        k.push(T(x, D / 2 - t - 1.6, 0.1)); k.box("Dark", (0, 0, 4.2), (3.1, 2.4, 8.4), bevel=0.08); k.box("Steel", (0, -1.22, 4.2), (3.3, 0.1, 8.6))
        for i in range(7):
            z = 0.9 + i * 1.1; k.box("CarDark", (0, -1.32, z), (2.8, 0.16, 0.9), bevel=0.04)
            for j in range(4): k.cyl("Rail", (-1.0 + j * 0.6, -1.4, z), (-1.0 + j * 0.6, -1.52, z), 0.13, segs=12)
            k.box("SignFace" if i % 3 == 0 else "Olive", (1.0, -1.41, z + 0.1), (0.7, 0.04, 0.4))
        k.col((0, 0, 4.2), (3.3, 2.6, 8.4)); k.pop()
    for x, y, yaw in ((-22, 6, 90), (-22, -4, 90), (22, -9, -90), (22, 0, -90), (-9.5, 14.2, 180), (0, 14.2, 180), (9.5, 14.2, 180)): desk(k, x, y, yaw)
    for x, y, yaw in ((-24.6, -15, 90), (24.8, 14, -90)): locker_row(k, x, y, 3, yaw)
    gondola(k, 25.6, 6.6, 8, -90, double=False, fill=0.8)
    for x in (-13, 13): k.box("Boards", (x, -D / 2 + t + 0.3, 7.6), (8, 0.24, 5.4), bevel=0.05); [k.box("Paper", (x + k.rnd.uniform(-3, 3), -D / 2 + t + 0.46, 7.6 + k.rnd.uniform(-1.9, 1.9)), (1.0, 0.03, 1.4)) for _ in range(8)]
    debris(k, -26, 26, -20, -10, 8)
    for a in ((0, 9.5, "officer", 0), (-19, 6, "radio", -90), (19, 0, "clerk", 90), (-6, -9, "guard", 180)): npc(k, *a)
    return k


def howitzer():
    k = Kit("SW_Howitzer", 5)
    for s in (-1, 1):                                              # trails spread behind (+y), spades in the ground
        k.push(T(s * 1.4, 2, 1.5) @ Rz(-s * 24) @ Rx(-5)); k.box("Olive", (0, 8, 0), (1.0, 16, 1.2), bevel=0.12); k.box("Olive", (0, 8, 0.66), (1.3, 15.6, 0.16)); k.box("Steel", (0, 16, -0.7), (3.4, 0.4, 2.2), bevel=0.06); k.cyl("Steel", (0, 13, 0.7), (0, 14.6, 1.6), 0.12, segs=8); k.col((0, 8, 0), (1.2, 16, 1.6)); k.pop()
        for y in (1.2,):
            for q, r in ((0.0, 2.35),): k.cyl("CarDark", (s * 3.6, y, 2.35), (s * 5.2, y, 2.35), r, segs=36); k.cyl("Olive", (s * 5.16, y, 2.35), (s * 5.3, y, 2.35), 1.35, segs=24); k.cyl("Steel", (s * 5.2, y, 2.35), (s * 5.5, y, 2.35), 0.5, segs=12); [k.box("CarDark", (s * 4.4, y + 2.33 * math.cos(a * math.pi / 14), 2.35 + 2.33 * math.sin(a * math.pi / 14)), (1.5, 0.22, 0.22)) for a in range(28)]
            for a in range(6): k.cyl("Steel", (s * 5.28, y + 0.85 * math.cos(a * 1.047), 2.35 + 0.85 * math.sin(a * 1.047)), (s * 5.4, y + 0.85 * math.cos(a * 1.047), 2.35 + 0.85 * math.sin(a * 1.047)), 0.13, segs=6)
        k.col((s * 4.4, 1.2, 2.35), (1.8, 4.6, 4.7))
    k.box("Olive", (0, 1.2, 2.6), (7.4, 2.2, 1.0), bevel=0.15); k.cyl("Steel", (0, 0.8, 3.0), (0, 0.8, 3.7), 1.9, segs=30)
    for s in (-1, 1): k.prism("Olive", [(-1.4, 3.6), (2.4, 3.6), (1.6, 6.6), (0.2, 6.9), (-0.8, 6.0)], 'x', s * 1.35 - 0.2, s * 1.35 + 0.2)
    k.push(T(0, 0.8, 6.0) @ Rx(-34))                               # barrel up, towards the north (-y)
    k.box("Olive", (0, -1.0, -0.9), (1.7, 11, 0.8), bevel=0.12); k.box("Olive", (0, 0.5, 1.15), (1.5, 6.4, 0.9), bevel=0.2); k.cyl("Steel", (0, -5.6, 1.15), (0, -2.6, 1.15), 0.3, segs=16)
    k.box("Steel", (0, 3.6, 0), (2.4, 3.2, 2.4), bevel=0.2); k.cyl("Steel", (0, 5.3, 0), (0, 5.0, 0), 0.75, segs=24); k.cyl("Rail", (1.3, 4.4, 0.4), (2.5, 4.6, 0.7), 0.12, segs=8)
    k.cyl("Olive", (0, 2.2, 0), (0, -9, 0), 0.86, segs=28, r2=0.72); k.cyl("Olive", (0, -9, 0), (0, -22, 0), 0.62, segs=28, r2=0.50)
    k.cyl("Steel", (0, -22, 0), (0, -25.2, 0), 0.86, segs=28); [k.box("Dark", (s * 0.8, -22.8 - i * 0.85, 0), (0.2, 0.5, 0.9)) for i in range(3) for s in (-1, 1)]; k.cyl("Dark", (0, -25.22, 0), (0, -25.0, 0), 0.42, segs=20); k.pop()
    k.box("Olive", (-2.5, 0.4, 5.6), (0.8, 1.8, 1.6), bevel=0.12); k.cyl("Steel", (-3.0, 0.2, 5.4), (-3.3, 0.2, 5.4), 0.8, segs=20); k.cyl("CarDark", (-2.6, 0.2, 6.6), (-2.6, -0.7, 6.8), 0.22, segs=12)
    k.col((0, 0.8, 4.6), (4.6, 7, 4.4))
    for i in range(7): k.box("Olive", (-3.0 + i, -1.6, 4.4), (0.98, 0.14, 2.6 - abs(i - 3) * 0.12))
    return k


def shells():
    k = Kit("SW_Shells", 7)
    pallet(k, 0, 0, load=0)
    for i in range(4):
        for j in range(3):
            x, y = -1.8 + i * 1.2, -1.2 + j * 1.2
            if i == 3 and j == 0: continue
            k.cyl("Shell", (x, y, 0.75), (x, y, 2.9), 0.46, segs=20); k.cyl("Brass", (x, y, 1.0), (x, y, 1.2), 0.49, segs=20); k.cyl("Shell", (x, y, 2.9), (x, y, 4.3), 0.46, segs=20, r2=0.2); k.cyl("Steel", (x, y, 4.3), (x, y, 4.65), 0.2, segs=12, r2=0.1); k.cyl("Hazard", (x, y, 2.5), (x, y, 2.65), 0.475, segs=20)
    k.col((0, 0, 2.2), (5, 4, 4.4))
    k.push(T(5.4, 0.4, 0) @ Rz(12))
    for i in range(3): k.box("Olive", (0, 0, 0.75 + i * 1.5), (3.0, 5.6, 1.4), bevel=0.07); [k.box("Steel", (s * 1.52, y, 0.8 + i * 1.5), (0.08, 0.7, 0.5)) for s in (-1, 1) for y in (-1.6, 1.6)]; k.box("Hazard", (-1.53, 0, 0.8 + i * 1.5), (0.05, 1.6, 0.4))
    k.col((0, 0, 2.2), (3, 5.6, 4.5)); k.pop()
    return k


def flagpole():
    k = Kit("SW_Flag", 3)
    k.box("Trim", (0, 0, 0.5), (4, 4, 1.0), bevel=0.15); k.box("Trim", (0, 0, 1.2), (2.6, 2.6, 0.6), bevel=0.1); k.cyl("Rail", (0, 0, 1.4), (0, 0, 34), 0.26, segs=16, r2=0.14); k.sphere("Brass", (0, 0, 34.4), 0.45, sub=2); k.cyl("Wire", (0.34, 0, 3), (0.24, 0, 33.6), 0.04, segs=5)
    w, h = 15.0, 9.6
    P = lambda u, v: (0.3 + u * w * 0.97, (0.35 + 1.25 * u) * math.sin(u * 7.4 + v * 0.9 + 0.4) * (u ** 0.55), 23.4 + v * h - 1.1 * u * u - 0.35 * math.sin(u * 6 + v))
    cloth(k, "Flag", P, 34, 16); mark_on(k, P, 0.46, 0.5, 3.1, w, h)
    k.col((0, 0, 6), (1.4, 1.4, 12))
    return k


def flag_fed():
    """The Federation: midnight navy, three silver bars, a gold eight-point star in the corner"""
    k = Kit("SW_FlagFed", 23)
    k.box("Trim", (0, 0, 0.5), (4, 4, 1.0), bevel=0.15); k.box("Trim", (0, 0, 1.2), (2.6, 2.6, 0.6), bevel=0.1); k.cyl("Rail", (0, 0, 1.4), (0, 0, 34), 0.26, segs=16, r2=0.14); k.sphere("Brass", (0, 0, 34.4), 0.45, sub=2); k.cyl("Wire", (0.34, 0, 3), (0.24, 0, 33.6), 0.04, segs=5)
    w, h = 15.0, 9.6
    P = lambda u, v: (0.3 + u * w * 0.97, (0.35 + 1.25 * u) * math.sin(u * 7.0 + v * 0.8 + 1.5) * (u ** 0.55), 23.4 + v * h - 1.0 * u * u - 0.35 * math.sin(u * 6 + v + 1))
    def at(x, y, o):
        u, v = x / w, y / h; p = Vector(P(u, v)); q = Vector(P(u + 0.01, v)) - Vector(P(max(0.0001, u - 0.01), v)); r = Vector(P(u, v + 0.01)) - Vector(P(u, v - 0.01)); return p + q.cross(r).normalized() * o
    cloth(k, "FlagNavy", P, 34, 16)
    for sgn in (1, -1):
        for i in range(3):
            y0 = 1.3 + i * 1.9; b = bmesh.new(); n = 44; x0 = 0.5; x1 = 14.4
            a = [b.verts.new(at(x0 + (x1 - x0) * j / n, y0, sgn * 0.06)) for j in range(n + 1)]; m = [b.verts.new(at(x0 + (x1 - x0) * j / n, y0 + 0.4, sgn * 0.06)) for j in range(n + 1)]; c = [b.verts.new(at(x0 + (x1 - x0) * j / n, y0 + 0.8, sgn * 0.06)) for j in range(n + 1)]
            for r0, r1 in ((a, m), (m, c)):
                for j in range(n): f = (r0[j], r0[j + 1], r1[j + 1], r1[j]); b.faces.new(f if sgn > 0 else f[::-1])
            k.merge("FlagSilver", b)
        b = bmesh.new(); cx, cy = 3.0, 7.6; c = b.verts.new(at(cx, cy, sgn * 0.09)); pts = []
        for i in range(16): r = (1.45 if i % 4 == 0 else 0.95) if i % 2 == 0 else 0.42; t = math.radians(90 + i * 22.5); pts.append((cx + r * math.cos(t), cy + r * math.sin(t)))
        g = [[b.verts.new(at(cx + (x - cx) * q / 3, cy + (y - cy) * q / 3, sgn * 0.09)) for x, y in pts] for q in (1, 2, 3)]
        for i in range(16):
            j = (i + 1) % 16; f = (c, g[0][i], g[0][j]); b.faces.new(f if sgn > 0 else f[::-1])
            for p0, p1 in zip(g, g[1:]): f = (p0[i], p1[i], p1[j], p0[j]); b.faces.new(f if sgn > 0 else f[::-1])
        k.merge("FlagGold", b)
    k.col((0, 0, 6), (1.4, 1.4, 12))
    return k


def banner():
    k = Kit("SW_Banner", 4)
    w, h = 6.4, 17.0
    k.cyl("Wood", (-w / 2 - 0.5, 0, 0), (w / 2 + 0.5, 0, 0), 0.18, segs=12); [k.sphere("Brass", (s * (w / 2 + 0.6), 0, 0), 0.26) for s in (-1, 1)]
    P = lambda u, v: ((u - 0.5) * w, 0.16 * math.sin(u * 9 + v * 3) * (1 - v) - 0.02, -h * (1 - v))
    cloth(k, "FlagMark", P, 14, 26)
    Pf = lambda u, v: Vector(P(u, v)) + Vector((0, -0.05, 0))
    for x0, x1 in ((0.03, 0.09), (0.91, 0.97)): cloth(k, "Flag", lambda u, v, a=x0, b=x1: Pf(a + (b - a) * u, v), 2, 26, th=0.03)
    mark_on(k, P, 0.5, 0.66, 2.3, w, h, off=0.08, g="Flag")                      # the same mark, pale on red
    k.push(T(0, -0.14, -h * 0.72)); k.anchor("sign", (0, 0, 0), (4.6, 0.1, 6.4)); k.pop()
    return k


def warboard():
    k = Kit("SW_WarBoard", 6)
    for x in (-19, 0, 19):
        k.box("Steel", (x, 0.6, 9), (0.9, 0.9, 18), bevel=0.08); k.box("Trim", (x, 0.6, 0.4), (3, 3, 0.8), bevel=0.1); k.cyl("Steel", (x, 0.8, 10), (x, 6.4, 0.2), 0.22, segs=10); k.col((x, 0.6, 9), (1, 1, 18))
    k.box("Wood", (0, 0, 11.4), (41, 0.6, 15.2), bevel=0.08); k.box("Steel", (0, -0.2, 19.2), (42, 0.9, 0.6), bevel=0.08); k.box("Steel", (0, -0.2, 3.6), (42, 0.9, 0.6), bevel=0.08); [k.box("Steel", (s * 20.7, -0.2, 11.4), (0.6, 0.9, 16), bevel=0.08) for s in (-1, 1)]
    k.anchor("warmap", (0, -0.36, 11.4), (40.4, 0.1, 14.8)); k.col((0, 0, 11.4), (41, 0.8, 15.4))
    for x in (-14, -5, 5, 14): k.cyl("Rail", (x, -0.2, 19.4), (x, -2.6, 20.6), 0.09, segs=8); k.push(T(x, -2.9, 20.4) @ Rx(-40)); k.cyl("Steel", (0, 0, -0.5), (0, 0, 0.4), 0.8, segs=18, r2=0.3, cap=False); k.cyl("Lamp", (0, 0, -0.4), (0, 0, -0.2), 0.5, segs=14); k.pop(); k.anchor("light", (x, -3.4, 18.6))
    return k


def poster():
    k = Kit("SW_Poster", 8)
    for x in (-2.7, 2.7): k.box("Wood", (x, 0, 3.6), (0.36, 0.36, 7.2), bevel=0.04); k.box("Wood", (x, 0, 0.15), (0.5, 2.6, 0.3), bevel=0.04); k.cyl("Wood", (x, 1.1, 0.3), (x, 0.1, 2.4), 0.12, segs=6)
    k.box("Boards", (0, 0, 4.6), (5.4, 0.2, 5.0), bevel=0.04); k.prism("Roof", [(-0.9, 7.2), (0.9, 7.2), (0, 7.8)], 'x', -3.4, 3.4); k.anchor("poster", (0, -0.16, 4.6), (3.5, 0.1, 4.7)); k.col((0, 0, 3.6), (6, 0.8, 7.2))
    return k


def stretcher():
    k = Kit("SW_Stretcher", 9)
    for s in (-1, 1): k.cyl("Wood", (s * 1.25, -4.4, 1.9), (s * 1.25, 4.4, 1.9), 0.13, segs=10); [k.cyl("Rail", (s * 1.25, y, 1.9), (s * 1.0, y + 0.5 * s, 0.05), 0.09, segs=8) for y in (-2.7, 2.7)]
    P = lambda u, v: ((u - 0.5) * 2.5, (v - 0.5) * 7.4, 1.9 - 0.22 * math.sin(u * math.pi))
    cloth(k, "Canvas", P, 8, 14); k.box("Mattress", (0, 2.9, 2.0), (1.7, 1.0, 0.4), bevel=0.15, segs=3)
    Q = lambda u, v: ((u - 0.5) * 3.5, -3.6 + v * 4.6, 1.42 + (1.45 + 0.10 * math.sin(v * 9)) * math.sin(u * math.pi) ** 0.55 + 0.05 * math.sin(u * 22 + v * 5))
    cloth(k, "Blanket", Q, 26, 22, th=0.08); k.box("Wound", (0.1, 0.2, 2.96), (0.9, 0.7, 0.03), bevel=0.01)
    k.cyl("Rail", (1.8, 3.2, 0), (1.8, 3.2, 7.2), 0.07, segs=8); k.box("GoodsPale", (1.8, 3.2, 6.5), (0.7, 0.2, 1.1), bevel=0.09); k.cyl("Wire", (1.8, 3.2, 6.0), (0.7, 1.2, 2.6), 0.03, segs=5)
    k.col((0, 0, 1.0), (2.9, 8.6, 2.0))
    return k


def speaker():
    k = Kit("SW_Speaker", 10)
    k.box("Trim", (0, 0, 0.5), (2.2, 2.2, 1.0), bevel=0.12); k.cyl("Steel", (0, 0, 1), (0, 0, 21), 0.34, segs=14, r2=0.24); k.box("SignBox", (0, -0.5, 5), (1.6, 0.7, 2.4), bevel=0.08); k.cyl("Wire", (0.3, -0.2, 6), (0.24, -0.2, 19), 0.05, segs=5)
    for i in range(4):
        k.push(T(0, 0, 18.6 + (i % 2) * 1.6) @ Rz(i * 90 + 20)); k.cyl("Rail", (0, 0, 0), (0, -0.9, 0), 0.12, segs=8); k.cyl("Body", (0, -1.1, 0), (0, -1.9, 0), 0.42, segs=16); k.cyl("Body", (0, -3.7, 0), (0, -1.9, 0), 1.35, segs=24, r2=0.36, cap=False); k.cyl("Dark", (0, -2.7, 0), (0, -2.6, 0), 0.75, segs=20); k.pop()
    k.col((0, 0, 6), (1.2, 1.2, 12)); k.anchor("sound", (0, 0, 19))
    return k


def memorial():
    k = Kit("SW_Memorial", 12)
    for i, (w, d) in enumerate(((26, 13), (21, 10), (16, 7))): k.box("Stone", (0, 0.4 * i, 0.4 + i * 0.8), (w, d, 0.8), bevel=0.1); k.col((0, 0.4 * i, 0.4 + i * 0.8), (w, d, 0.8))
    k.box("Stone", (0, 1.6, 7.0), (10, 1.8, 9.4), bevel=0.22, segs=2); k.prism("Stone", [(-5.4, 11.7), (5.4, 11.7), (4.2, 13.0), (-4.2, 13.0)], 'y', 0.5, 2.7); k.anchor("sign", (0, 0.64, 7.2), (8.6, 0.1, 7.6)); k.col((0, 1.6, 7), (10, 1.8, 11))
    for x in (-11, -8.2, 8.2, 11):                                 # a rifle in its boots, the helmet on top
        k.box("Wood", (x, -3.6, 1.0), (1.5, 1.5, 0.4), bevel=0.06); k.cyl("Gun", (x, -3.6, 1.2), (x, -3.6, 5.8), 0.1, segs=8); k.box("Gun", (x, -3.6, 4.0), (0.24, 0.5, 1.7), bevel=0.05); k.box("Gun", (x, -3.6, 5.3), (0.22, 0.6, 1.1), bevel=0.05); k.box("Gun", (x, -4.0, 4.3), (0.16, 0.7, 0.3))
        k.sphere("Olive", (x, -3.6, 6.1), 0.82, sub=4, sz=0.72, sy=1.12); k.cyl("Olive", (x, -3.6, 5.9), (x, -3.6, 6.0), 0.95, segs=24)
        for s in (-1, 1): k.box("CarDark", (x + s * 0.38, -4.7, 1.1), (0.5, 1.4, 0.5), bevel=0.12); k.box("CarDark", (x + s * 0.38, -4.3, 1.7), (0.5, 0.6, 1.0), bevel=0.12)
    for i in range(9):                                             # photographs of the dead, candles, flowers
        x = -6.8 + i * 1.7; k.push(T(x, -1.9 - 0.25 * (i % 2), 2.4) @ Rz(k.rnd.uniform(-9, 9)) @ Rx(-14)); k.box("Wood", (0, 0, 0.75), (1.15, 0.14, 1.5), bevel=0.03); k.box("Photo", (0, -0.08, 0.75), (0.9, 0.03, 1.22)); k.box("Paper", (0, -0.1, 0.6), (0.42, 0.02, 0.66), bevel=0.01); k.sphere("Paper", (0, -0.1, 1.05), 0.17, sub=2, sy=0.1); k.pop()
    for i in range(26):
        x, y = k.rnd.uniform(-9.5, 9.5), k.rnd.uniform(-5.0, -3.2); h = k.rnd.uniform(0.3, 0.9); z = 1.6 if abs(x) < 10 and y > -4.4 else 0.8
        if min(abs(x - q) for q in (-8.2, 8.2)) < 1: continue
        k.cyl("Candle", (x, y, z), (x, y, z + h), 0.13, segs=10); k.cyl("Wire", (x, y, z + h), (x, y, z + h + 0.12), 0.02, segs=4)
    for s in (-1, 1):
        for i in range(16): a = k.rnd.uniform(0, 6.28); r = k.rnd.uniform(0.1, 0.8); px, py = s * 6.6 + r * math.cos(a), -2.6 + r * math.sin(a) * 0.6; h = 2.4 + k.rnd.uniform(1.2, 2.2); k.cyl("Leafs", (s * 6.6, -2.6, 2.4), (px, py, h), 0.05, segs=5); k.sphere("Flower", (px, py, h), 0.24, sub=1)
        k.cyl("Stone", (s * 6.6, -2.6, 2.4), (s * 6.6, -2.6, 3.5), 0.5, segs=16, r2=0.38)
    k.anchor("light", (0, -4, 4))
    return k


def ridge_tent(name, W, D, eave, rise, g, seed, beds):
    k = Kit(name, seed)
    if beds: k.box("Boards", (0, 0, 0.1), (W - 0.6, D - 0.6, 0.2)); k.col((0, 0, 0.0), (W, D, 0.4))
    n = 30
    for s in (-1, 1):
        sag = lambda v, u: -0.35 * math.sin(v * math.pi) * (0.6 + 0.4 * abs(math.cos(u * math.pi * 4)))
        cloth(k, g, lambda u, v, s=s: (s * (W / 2 + 0.5) * (1 - v), -D / 2 - 0.4 + (D + 0.8) * u, eave + rise * v + sag(v, u)), n, 12, th=0.09)
        cloth(k, g, lambda u, v, s=s: (s * (W / 2 + 0.06 * math.sin(u * 60)), -D / 2 + D * u, 0.15 + (eave - 0.15) * v), n * 2, 3, th=0.07)
        k.col((s * W / 2, 0, eave / 2), (0.4, D, eave)); a = math.degrees(math.atan2(rise, W / 2)); L = math.hypot(rise, W / 2)
        k.push(T(s * W / 4, 0, eave + rise / 2) @ Ry(s * a)); k.col((0, 0, 0), (L, D, 0.3)); k.pop()
    for y, sg in ((-D / 2, -1), (D / 2, 1)):                       # ends: flaps tied open at the front, closed at the back
        for s in (-1, 1):
            if sg < 0: cloth(k, g, lambda u, v, s=s: (s * (W / 2 - (W * 0.20 + 0.5 * math.sin(v * 7)) * u - (0 if v < eave / (eave + rise) else (v * (eave + rise) - eave) / rise * W / 2 * (1 - u))), y + 0.12 * math.sin(u * 20), v * (eave + rise * 0.98) if u < 1.01 else 0), 10, 14, th=0.07)
            else: cloth(k, g, lambda u, v, s=s: (s * W / 2 * u * (1 if v * (eave + rise) < eave else 1 - (v * (eave + rise) - eave) / rise), y + 0.08 * math.sin(u * 30), v * (eave + rise * 0.98)), 10, 14, th=0.07)
        if sg > 0: k.col((0, y, eave / 2 + 1), (W, 0.4, eave + 2))
    k.cyl("Wood", (0, -D / 2 - 0.6, eave + rise - 0.2), (0, D / 2 + 0.6, eave + rise - 0.2), 0.16, segs=8)
    for y in (-D / 2 + 0.3, 0, D / 2 - 0.3) if beds else (-D / 2 + 0.3, D / 2 - 0.3): k.cyl("Wood", (0, y, 0), (0, y, eave + rise - 0.2), 0.17, segs=8)
    for s in (-1, 1):
        for i in range(5 if beds else 3):
            m = 4 if beds else 2; yy = -D / 2 + D * i / m; k.cyl("Rope", (s * (W / 2 + 0.4), yy, eave), (s * (W / 2 + 3.4), yy, 0.1), 0.05, segs=5); k.cyl("Wood", (s * (W / 2 + 3.3), yy, -0.3), (s * (W / 2 + 3.6), yy, 0.7), 0.12, segs=6)
    return k


def barracks():
    k = ridge_tent("SW_Barracks", 22, 34, 7.6, 6.2, "Canvas", 14, True)
    for s in (-1, 1):
        for i in range(4):
            y = -12 + i * 8.0; k.push(T(s * 7.6, y, 0.2) @ Rz(90))
            k.box("Olive", (0, 0, 1.7), (3.0, 6.8, 0.2), bevel=0.05); k.box("Mattress", (0, 0, 2.0), (2.8, 6.6, 0.5), bevel=0.16, segs=2); k.box("Blanket", (0, -1.0 * s, 2.3), (3.0, 4.4, 0.16), bevel=0.06); k.box("Mattress", (0, 2.6 * -s * -1, 2.4), (2.0, 1.1, 0.36), bevel=0.14, segs=2)
            for a in (-1.3, 1.3):
                for b in (-3.1, 3.1): k.cyl("Olive", (a, b, 0), (a, b, 1.7), 0.09, segs=6)
            k.col((0, 0, 1.2), (3, 6.8, 2.4)); k.pop()
            k.box("Olive", (s * 2.9, y + 0.1, 0.95), (1.9, 2.9, 1.5), bevel=0.06); k.box("Steel", (s * 1.94, y + 0.1, 1.2), (0.06, 0.5, 0.4)); k.col((s * 2.9, y, 1), (1.9, 2.9, 1.6))
    for y in (-8, 8): k.cyl("Wire", (0, y, 13.4), (0, y, 11.2), 0.04, segs=5); k.cyl("Steel", (0, y, 10.6), (0, y, 11.3), 0.9, segs=16, r2=0.3, cap=False); k.sphere("Lamp", (0, y, 10.7), 0.3); k.anchor("light", (0, y, 9.6))
    return k


def refugee():
    k = ridge_tent("SW_Refugee", 10, 12, 3.4, 5.4, "CanvasPale", 15, False)
    k.box("Blanket", (-2.4, 1, 0.3), (3.4, 7, 0.4), bevel=0.15, segs=2); k.box("Mattress", (-2.4, 3.8, 0.7), (2.2, 1.2, 0.5), bevel=0.18, segs=2); carton(k, 2.8, 3.6, 0.1); carton(k, 3.0, 1.4, 0.1, s=(1.6, 1.4, 1.2)); carton(k, 2.8, 3.4, 1.8, s=(1.6, 1.4, 1.2))
    k.box("Accent", (2.2, -4.4, 0.9), (1.8, 1.0, 1.6), bevel=0.2, segs=2); k.cyl("Steel", (3.6, -7.8, 0), (3.6, -7.8, 1.4), 0.7, segs=18)
    return k


def laundry():
    k = Kit("SW_Laundry", 16)
    for x in (-9, 9): k.cyl("Wood", (x, 0, 0), (x, 0, 8), 0.2, segs=8); k.box("Wood", (x, 0, 7.6), (0.3, 2.4, 0.3)); k.col((x, 0, 4), (0.6, 0.6, 8))
    for y in (-0.9, 0.9): k.cyl("Rope", (-9, y, 7.7), (0, y, 7.1), 0.05, segs=5); k.cyl("Rope", (0, y, 7.1), (9, y, 7.7), 0.05, segs=5)
    for i, (x, w, h, g) in enumerate(((-7.4, 2.4, 3.2, "Mattress"), (-4.4, 2.8, 4.2, "Curtain"), (-1.4, 2.2, 2.8, "Olive"), (1.4, 2.6, 3.8, "Blanket"), (4.4, 2.8, 4.0, "CanvasPale"), (7.2, 2.0, 2.6, "Mattress"))):
        y = -0.9 if i % 2 else 0.9; z = 7.15 + 0.6 * abs(x) / 9
        cloth(k, g, lambda u, v: (x + (u - 0.5) * w, y + 0.22 * math.sin(u * 5 + i) * (1 - v), z - h * (1 - v)), 8, 8, th=0.05)
        for s in (-0.4, 0.4): k.box("Wood", (x + s * w, y, z + 0.05), (0.1, 0.18, 0.4))
    return k


def basewall():
    k = Kit("SW_Wall", 18)
    L = 40.0
    k.box("Concrete", (0, 0, 7.5), (L, 1.6, 15), bevel=0.06); k.box("Trim", (0, 0, 0.7), (L, 2.6, 1.4), bevel=0.1); k.box("Trim", (0, 0, 15.2), (L, 2.2, 0.6), bevel=0.08); k.col((0, 0, 9), (L, 1.8, 18))
    for i in range(5): x = -L / 2 + i * 10; k.box("Concrete", (min(max(x, -19), 19), 0, 7.6), (2.0, 2.6, 15.2), bevel=0.1)
    k.box("Hazard", (0, -0.84, 2.4), (L, 0.05, 0.5))
    for i in range(9): x = -L / 2 + 0.6 + i * (L - 1.2) / 8; k.cyl("Rail", (x, 0, 15.4), (x, 0.5, 17.8), 0.08, segs=6)
    pts = [(-L / 2 + L * i / 260, 0.35 + 0.85 * math.cos(i * 0.62), 17.0 + 0.85 * math.sin(i * 0.62)) for i in range(261)]                 # razor wire
    for a, b in zip(pts, pts[1:]): k.cyl("Rail", a, b, 0.035, segs=3, cap=False)
    for h in (15.9, 17.7): k.cyl("Rail", (-L / 2, 0.2, h), (L / 2, 0.2, h), 0.03, segs=3)
    k.anchor("poster", (-5, -0.9, 6.6), (4.4, 0.1, 6.0)); k.anchor("poster", (5, -0.9, 6.6), (4.4, 0.1, 6.0)); k.anchor("banner", (0, -1.4, 14.4), (7, 0.1, 12))
    return k


def tower():
    k = Kit("SW_Tower", 19)
    h = 22.0
    for sx in (-1, 1):
        for sy in (-1, 1): k.cyl("Steel", (sx * 6, sy * 6, 0), (sx * 4.6, sy * 4.6, h), 0.4, segs=10); k.box("Trim", (sx * 6, sy * 6, 0.4), (2.4, 2.4, 0.8), bevel=0.1); k.col((sx * 5.4, sy * 5.4, h / 2), (1, 1, h))
    for z0, z1 in ((0.8, 7.6), (7.6, 14.6), (14.6, 21.6)):
        r0, r1 = 6 - 1.4 * z0 / h, 6 - 1.4 * z1 / h
        for i in range(4):
            c = [(-1, -1), (1, -1), (1, 1), (-1, 1)]; a, b = c[i], c[(i + 1) % 4]; k.cyl("Rail", (a[0] * r0, a[1] * r0, z0), (b[0] * r1, b[1] * r1, z1), 0.14, segs=6); k.cyl("Rail", (b[0] * r0, b[1] * r0, z0), (a[0] * r1, a[1] * r1, z1), 0.14, segs=6); k.cyl("Rail", (a[0] * r1, a[1] * r1, z1), (b[0] * r1, b[1] * r1, z1), 0.18, segs=6)
    k.box("Boards", (0, 0, h + 0.2), (13, 13, 0.4)); k.col((0, 0, h + 0.1), (13, 13, 0.6)); k.box("Steel", (0, 0, h - 0.2), (13.4, 13.4, 0.4))
    for s, d in (("f", (0, -1)), ("b", (0, 1)), ("l", (-1, 0)), ("r", (1, 0))):
        q = (13, 0.5) if d[0] == 0 else (0.5, 13); k.box("Olive", (d[0] * 6.3, d[1] * 6.3, h + 2.0), (q[0], q[1], 3.4), bevel=0.05); k.col((d[0] * 6.3, d[1] * 6.3, h + 2.0), (q[0], q[1], 3.6))
    for sx in (-1, 1):
        for sy in (-1, 1): k.box("Steel", (sx * 6.1, sy * 6.1, h + 5), (0.4, 0.4, 9.6))
    for s in (-1, 1): k.push(T(0, s * 4.1, h + 11.0) @ Rx(-s * 17)); k.box("Roof", (0, 0, 0), (15.6, 8.8, 0.4)); [k.box("Roof", (-7 + i * 1.0, 0, 0.26), (0.24, 8.8, 0.2)) for i in range(15)]; k.pop()
    k.push(T(4.6, -5.6, h + 4.0)); k.cyl("Steel", (0, 0, 0), (0, 0, 1.4), 0.2, segs=10); k.push(T(0, 0, 2.4) @ Rx(12)); k.cyl("Olive", (0, 1.0, 0), (0, -1.0, 0), 1.25, segs=26); k.cyl("LampFace", (0, -1.02, 0), (0, -0.98, 0), 1.1, segs=26); k.anchor("spot", (0, -1.2, 0)); k.pop(); k.pop()
    for i in range(22): k.cyl("Rail", (-1.0, 6.9 - 1.4 * i / 22 + 0.1, 0.8 + i), (1.0, 6.9 - 1.4 * i / 22 + 0.1, 0.8 + i), 0.08, segs=6)
    for s in (-1, 1): k.cyl("Rail", (s, 7.0, 0), (s, 5.5, h + 3), 0.1, segs=6)
    k.anchor("npc", (0, -2, h + 0.4), who="guard")
    return k


def gate():
    k = Kit("SW_Gate", 20)
    for s in (-1, 1):
        k.box("Concrete", (s * 19, 0, 11), (8, 9, 22), bevel=0.2); k.box("Trim", (s * 19, 0, 22.4), (9, 10, 0.9), bevel=0.12); k.box("Trim", (s * 19, 0, 0.8), (9, 10, 1.6), bevel=0.12); k.col((s * 19, 0, 11), (8, 9, 22)); k.box("Hazard", (s * 14.95, 0, 3.4), (0.06, 8.6, 1.0)); k.box("Hazard", (s * 19, -4.55, 3.4), (7.6, 0.06, 1.0))
        for f in (-1, 1): k.push(T(s * 19, 0, 0) @ Rz(0 if f < 0 else 180)); k.anchor("banner", (0, -4.9, 20.4), (6.4, 0.1, 17)); k.pop()
        k.box("Steel", (s * 14.6, 2.6, 8), (0.8, 0.8, 16)); k.push(T(s * 14.6, 3.2, 0) @ Rz(s * 82)); k.box("Olive", (-s * 6.6, 0, 7.4), (12.8, 0.5, 13.6), bevel=0.06); [k.box("Steel", (-s * 6.6, 0, z), (13.2, 0.8, 0.5)) for z in (1.4, 7.4, 13.4)]; k.col((-s * 6.6, 0, 7.4), (13, 0.8, 14)); k.pop()
    k.box("Concrete", (0, 0, 20), (30.4, 6, 4.4), bevel=0.15); k.box("Trim", (0, 0, 22.5), (31, 7, 0.7), bevel=0.1); k.col((0, 0, 20), (30.4, 6, 4.4))
    for f in (0, 180): k.push(Rz(f)); signboard(k, 0, -3.1, 20, 25, 3.4, depth=0.5); k.pop()
    railing(k, (-15, -3.2), (15, -3.2), 22.8); railing(k, (-15, 3.2), (15, 3.2), 22.8); k.anchor("npc", (-7, 0, 23), who="guard"); k.anchor("npc", (7, 0, 23), who="guard")
    for s in (-1, 1): k.cyl("Steel", (s * 11, 0, 17.8), (s * 11, 0, 17.0), 1.0, segs=18); k.cyl("Lamp", (s * 11, 0, 17.0), (s * 11, 0, 16.9), 0.8, segs=16); k.anchor("light", (s * 11, 0, 15.5))
    return k


PIECES.update({"SW_Command": command, "SW_Howitzer": howitzer, "SW_Shells": shells, "SW_Flag": flagpole, "SW_FlagFed": flag_fed, "SW_Banner": banner, "SW_WarBoard": warboard, "SW_Poster": poster, "SW_Stretcher": stretcher, "SW_Speaker": speaker, "SW_Memorial": memorial,
               "SW_Barracks": barracks, "SW_Refugee": refugee, "SW_Laundry": laundry, "SW_Wall": basewall, "SW_Tower": tower, "SW_Gate": gate})
CUT = ["CeilTile", "Grid", "Dark", "Roof"]
VIEWS = {n: [("_front", (-0.35, -1.0, 0.22), 0.8, [])] for n in PIECES}
VIEWS["SW_Command"] = [("_front", (-0.25, -1.0, 0.16), 0.62, []), ("_top", (0.02, -0.55, 1.0), 0.86, CUT + ["Concrete", "Trim", "AC", "ACDark", "Body", "Rail"])]
VIEWS["SW_Howitzer"] = [("_front", (-0.7, -1.0, 0.25), 0.8, []), ("_back", (0.8, 1.0, 0.35), 0.8, [])]

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["all"]
    build(PIECES, list(PIECES) if argv[0] == "all" else argv, VIEWS)
