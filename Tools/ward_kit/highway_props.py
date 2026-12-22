# highway_props.py - the road itself for Tokyo Death Highway (Dec 22 2026): W-beam guard rail, street lamp, sign gantry,
# overpass, jersey barrier, and wrecks (sedan, van, box truck you can climb into, bus you can walk through).
#   blender -b --factory-startup -P highway_props.py -- all
# Long pieces run along x. Cars point along -y (front = -Y), like the ward kit's.
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
exec(compile(open(os.path.join(HERE, "highway_lib.py"), encoding="utf-8").read(), "highway_lib.py", "exec"), globals())
PIECES = {}


def extrude_x(k, g, prof, x0, x1, cuts=1, f=None, bevel=0):
    """closed (y, z) outline along x in `cuts` steps; f(x) -> (dy, dz, twist) bends it"""
    tmp = bmesh.new()
    rings = []
    for i in range(cuts + 1):
        x = x0 + (x1 - x0) * i / cuts
        dy, dz, tw = f(x) if f else (0, 0, 0)
        c, s = math.cos(tw), math.sin(tw)
        rings.append([tmp.verts.new((x, y * c - z * s + dy, y * s + z * c + dz)) for y, z in prof])
    n = len(prof)
    for a, b in zip(rings, rings[1:]):
        for i in range(n): tmp.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    tmp.faces.new(rings[0]); tmp.faces.new(list(reversed(rings[-1])))
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
    k.merge(g, tmp)


W_OUT = [(-0.30, 0.62), (-0.34, 0.50), (-0.02, 0.30), (0.02, 0.16), (0.02, -0.16), (-0.02, -0.30), (-0.34, -0.50), (-0.30, -0.62)]
W_PROF = W_OUT + [(y + 0.07, z) for y, z in reversed(W_OUT)]


def rail(name, bend=False):
    k = Kit(name, 5)
    L = 24.0
    f = None
    if bend: f = lambda x: (1.9 * math.exp(-((x - 2) / 4.2) ** 2), 2.15 - 0.9 * math.exp(-((x - 1) / 4.5) ** 2), 0.5 * math.exp(-((x - 2) / 4) ** 2))
    else: f = lambda x: (0, 2.15, 0)
    extrude_x(k, "Rail", W_PROF, -L / 2, L / 2, 24 if bend else 6, f)
    for x in (-8, 0, 8):
        dy, dz, tw = f(x)
        k.push(T(x, dy * 0.6, 0) @ Rx(-math.degrees(tw)))
        for yy, w, d in ((0.5, 0.5, 0.08), (0.28, 0.08, 0.5), (0.72, 0.08, 0.5)): k.box("RailPost", (0, yy, 1.4), (0.5 if d == 0.5 else 0.08, w if d == 0.5 else 0.44, 2.9))
        k.box("RailPost", (0, 0.18, 2.15), (0.7, 0.3, 0.6), bevel=0.04)
        for q in (-0.2, 0.2): k.cyl("RailPost", (q, -0.42, 2.15), (q, -0.3, 2.15), 0.08, segs=8)
        k.box("Reflector", (0, 0.45, 3.05), (0.5, 0.12, 0.36), bevel=0.04)
        k.pop()
    extrude_x(k, "Concrete", [(-0.55, 0.0), (-0.45, 0.62), (-0.35, 0.7), (0.95, 0.7), (1.05, 0.62), (1.15, 0.0)], -L / 2, L / 2, 1)
    k.col((0, 0.3, 1.5), (L, 1.3, 3.0))
    return k


def lamp():
    k = Kit("HK_Lamp", 6)
    k.box("Concrete", (0, 0, 0.35), (2.2, 2.2, 0.7), bevel=0.12, segs=2)
    k.box("RailPost", (0, 0, 0.78), (1.3, 1.3, 0.16))
    for a in range(4): k.cyl("RailPost", (0.5 * math.cos(a * 1.571 + 0.785), 0.5 * math.sin(a * 1.571 + 0.785), 0.8), (0.5 * math.cos(a * 1.571 + 0.785), 0.5 * math.sin(a * 1.571 + 0.785), 1.1), 0.1, segs=6)
    k.cyl("RailPost", (0, 0, 0.8), (0, 0, 21), 0.42, segs=14, r2=0.26)
    k.box("RailPost", (0, -0.36, 3.4), (0.5, 0.12, 1.4), bevel=0.04)
    prev = Vector((0, 0, 20.8))
    for i in range(1, 9): # the arm bends out over the road (-y)
        a = i / 8 * math.pi / 2
        p = Vector((0, -3.2 * (1 - math.cos(a)), 20.8 + 2.6 * math.sin(a)))
        k.cyl("RailPost", prev, p, 0.26 - 0.008 * i, segs=10); prev = p
    end = Vector((0, -9.2, 23.7)); k.cyl("RailPost", prev, end, 0.19, segs=10)
    k.box("RailPost", (0, -10.4, 23.75), (1.1, 3.4, 0.5), bevel=0.16, segs=2); k.box("LampFace", (0, -10.5, 23.45), (0.8, 2.6, 0.12), bevel=0.04)
    k.anchor("light", (0, -10.5, 22.6)); k.col((0, 0, 10.5), (1.0, 1.0, 21))
    return k


def gantry():
    k = Kit("HK_Gantry", 7)
    X, z0, z1, d = 45.0, 21.0, 27.0, 2.4
    for s in (-1, 1):
        k.box("Concrete", (s * X, 0, 0.8), (4.4, 6, 1.6), bevel=0.15, segs=2); k.col((s * X, 0, 0.8), (4.4, 6, 1.6))
        for y in (-d / 2, d / 2): k.cyl("RailPost", (s * X, y, 1.4), (s * X, y, z1 + 0.6), 0.5, segs=14)
        for i in range(8):
            a, b = (-d / 2, d / 2) if i % 2 else (d / 2, -d / 2)
            k.cyl("RailPost", (s * X, a, 2 + i * 3), (s * X, b, 5 + i * 3), 0.14, segs=6)
        k.col((s * X, 0, 14), (1.4, 3.6, 27))
        for i in range(18): k.cyl("RailPost", (s * X - s * 0.5, -0.5, 4 + i * 1.2), (s * X - s * 0.5, 0.5, 4 + i * 1.2), 0.06, segs=5) if s > 0 else None
    for y in (-d / 2, d / 2):
        for z in (z0, z1): k.cyl("RailPost", (-X, y, z), (X, y, z), 0.32, segs=10)
        n = 24
        for i in range(n):
            xa, xb = -X + 2 * X * i / n, -X + 2 * X * (i + 1) / n
            k.cyl("RailPost", (xa, y, z0 if i % 2 else z1), (xb, y, z1 if i % 2 else z0), 0.13, segs=6)
    for i in range(13):
        x = -X + 2 * X * i / 12
        for z in (z0, z1): k.cyl("RailPost", (x, -d / 2, z), (x, d / 2, z), 0.12, segs=6)
    k.box("Steel", (0, d / 2 + 1.3, z0 - 0.2), (60, 2.2, 0.2)); railing(k, (-30, d / 2 + 2.3), (30, d / 2 + 2.3), z0, 3.4, collide=False)
    k.box("SignGreen", (0, -d / 2 - 0.9, 24.2), (36, 0.4, 10.4), bevel=0.12, segs=2); k.box("Paper", (0, -d / 2 - 1.12, 24.2), (35.2, 0.03, 9.6)); k.box("SignGreen", (0, -d / 2 - 1.15, 24.2), (34.7, 0.03, 9.1))
    k.anchor("sign", (0, -d / 2 - 1.24, 24.2), (34.4, 0.1, 8.8))
    for x in (-13, 0, 13): k.box("Steel", (x, -d / 2 - 0.5, 24.2), (0.4, 0.5, 9)); k.cyl("Steel", (x, -d / 2 - 0.6, 19), (x, -d / 2 - 3.6, 18.6), 0.1, segs=6); k.box("LampOff", (x, -d / 2 - 3.8, 18.8), (3, 0.7, 0.5), bevel=0.08)
    k.col((0, 0, 24), (2 * X, 3.2, 7))
    return k


def overpass():
    k = Kit("HK_Overpass", 8)
    L, D, z = 150.0, 26.0, 21.0
    for i in range(5): extrude_x(k, "Concrete", [(-1.1, 0), (1.1, 0), (1.1, 0.7), (0.4, 1.2), (0.4, 3.2), (1.6, 3.7), (-1.6, 3.7), (-0.4, 3.2), (-0.4, 1.2), (-1.1, 0.7)], -L / 2, L / 2, 1, lambda x, i=i: (-10 + i * 5, z, 0))
    slab(k, L, D, z + 4.9, 1.2, "Concrete"); k.box("Asphalt", (0, 0, z + 4.94), (L, D - 4, 0.1))
    for s in (-1, 1):
        extrude_x(k, "Concrete", [(-0.8, 0), (0.8, 0), (0.3, 1.4), (0.25, 3.6), (-0.25, 3.6), (-0.3, 1.4)], -L / 2, L / 2, 1, lambda x, s=s: (s * (D / 2 - 0.8), z + 4.9, 0)); k.col((0, s * (D / 2 - 0.8), z + 6.7), (L, 1.0, 3.6))
        k.box("Trim", (0, s * (D / 2 + 0.05), z + 4.2), (L, 0.3, 1.7), bevel=0.05)
        for i in range(19): k.cyl("Rail", (-L / 2 + 3 + i * 8, s * (D / 2 - 0.8), z + 8.4), (-L / 2 + 3 + i * 8, s * (D / 2 - 0.8), z + 10.4), 0.12, segs=6)
        for h in (9.4, 10.4): k.cyl("Rail", (-L / 2, s * (D / 2 - 0.8), z + h), (L / 2, s * (D / 2 - 0.8), z + h), 0.12, segs=8)
        for x in (-58, -46, 46, 58): k.cyl("Pipe", (x, s * (D / 2 - 1.5), z + 3.4), (x, s * (D / 2 - 1.5), z - 0.8), 0.3, segs=8)
    for s in (-1, 1):
        x = s * 48
        k.prism("Concrete", [(-12, z), (12, z), (12, z - 2.2), (7.5, z - 4.6), (-7.5, z - 4.6), (-12, z - 2.2)], 'x', x - 2.4, x + 2.4)
        for y in (-5.5, 5.5): k.cyl("Concrete", (x, y, 0), (x, y, z - 4.5), 2.3, segs=28); k.col((x, y, 8.4), (4.2, 4.2, 17)); k.cyl("Hazard", (x, y, 1.5), (x, y, 5.0), 2.34, segs=28, cap=False)
        k.box("Concrete", (x, 0, 0.6), (7, 18, 1.2), bevel=0.2, segs=2); k.col((x, 0, 0.6), (7, 18, 1.2)); k.col((x, 0, z - 2.3), (4.8, 24, 4.6))
        for y in (-9, -3, 3, 9): k.box("CarDark", (x, y, z + 0.0), (2.4, 1.6, 0.5))
    return k


def jersey():
    k = Kit("HK_Jersey", 9)
    extrude_x(k, "Concrete", [(-1.3, 0), (-1.3, 0.4), (-0.55, 1.6), (-0.35, 3.8), (0.35, 3.8), (0.55, 1.6), (1.3, 0.4), (1.3, 0)], -6, 6, 1)
    for i in range(4): k.push(T(-4.5 + i * 3, -0.46, 2.7) @ Rx(-6)); k.box("Hazard" if i % 2 == 0 else "CarDark", (0, 0, 0), (3.0, 0.06, 0.9)); k.pop()
    for x in (-3, 3): k.box("Dark", (x, 0, 0.25), (1.2, 2.7, 0.5))
    k.col((0, 0, 1.9), (12, 1.6, 3.8))
    return k


# ------------------------------------------------------------------ wrecks
def wheel(k, x, y, r=1.45, w=1.0, flat=False, on=True):
    z = r - (0.35 if flat else 0)
    tmp = bmesh.new()
    bmesh.ops.create_cone(tmp, cap_ends=True, segments=30, radius1=r, radius2=r, depth=w)
    bmesh.ops.bevel(tmp, geom=[e for e in tmp.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 0.01], offset=0.2, segments=3, affect='EDGES')
    for v in tmp.verts:
        p = Ry(90) @ v.co; p += Vector((x, y, z))
        if p.z < 0.02: p.z = 0.02 # sits flat on the ground
        v.co = p
    k.merge("CarDark", tmp)
    s = 1 if x > 0 else -1
    if not on: return
    k.cyl("Chrome", (x + s * (w / 2 - 0.1), y, z), (x + s * (w / 2 + 0.02), y, z), r * 0.62, segs=24)
    for a in range(5):
        an = a * 1.2566
        k.cyl("CarDark", (x + s * (w / 2 + 0.03), y + math.cos(an) * r * 0.36, z + math.sin(an) * r * 0.36), (x + s * (w / 2 + 0.05), y + math.cos(an) * r * 0.36, z + math.sin(an) * r * 0.36), r * 0.13, segs=10)
    k.cyl("Chrome", (x + s * w / 2, y, z), (x + s * (w / 2 + 0.1), y, z), r * 0.17, segs=12)


def arch(cy, r, z0, n=9):
    """wheel arch along the bottom of a side outline, from rear to front (y decreasing)"""
    return [(cy + r * math.cos(math.pi * i / n), z0 + r * math.sin(math.pi * i / n)) for i in range(n + 1)]


def body(k, W, prof, g="CarPaint", bevel=0.26, tuck=0.0):
    """side outline (y, z) extruded across the car, soft edges, sides leaning in above the waist"""
    tmp = bmesh.new()
    a = [tmp.verts.new((-W / 2, y, z)) for y, z in prof]; b = [tmp.verts.new((W / 2, y, z)) for y, z in prof]
    fa, fb = tmp.faces.new(a), tmp.faces.new(list(reversed(b)))
    n = len(prof)
    for i in range(n): tmp.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
    es = [e for e in tmp.edges if (e.verts[0].co.x == e.verts[1].co.x)]
    bmesh.ops.bevel(tmp, geom=es, offset=bevel, segments=3, affect='EDGES', clamp_overlap=True)
    if tuck:
        zm = max(z for _, z in prof); zl = min(z for _, z in prof)
        for v in tmp.verts:
            t = (v.co.z - zl) / (zm - zl); v.co.x *= 1 - tuck * t
    k.merge(g, tmp)


def pane(k, pts, g="CarGlass", th=0.06):
    """flat quad in space with a little thickness"""
    p = [Vector(q) for q in pts]
    n = (p[1] - p[0]).cross(p[3] - p[0]).normalized() * th
    tmp = bmesh.new()
    a = [tmp.verts.new(q) for q in p]; b = [tmp.verts.new(q + n) for q in p]
    tmp.faces.new(a); tmp.faces.new(list(reversed(b)))
    for i in range(4): tmp.faces.new((a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i]))
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
    k.merge(g, tmp)


def car(name, L, W, zs, hood, roof, wheels, van=False, seed=1):
    """zs = (floor, waist, roof height); hood = (nose z, base of screen y); roof = (front y, rear y, rear screen base y)"""
    k = Kit(name, seed)
    z0, zw, zt = zs
    f, r = -L / 2, L / 2
    ra = wheels[2] + 0.28
    low = [(r - 0.1, z0 + 0.3)] + arch(wheels[1], ra, z0) + arch(wheels[0], ra, z0) + [(f + 0.15, z0 + 0.3), (f, z0 + 1.2), (f + 0.12, hood[0] - 0.35), (f + 0.7, hood[0]), (hood[1], zw), (roof[2], zw), (r - 0.35, zw - (0 if van else 0.12)), (r, zw - 0.6), (r + 0.02, z0 + 1.2)]
    body(k, W, low, bevel=0.22, tuck=0.04)
    top = [(hood[1] + 0.05, zw - 0.15), (roof[0], zt - 0.12), (roof[0] + 0.9, zt), (roof[1] - 0.8, zt), (roof[1], zt - 0.15), (roof[2] - 0.05, zw - 0.15)]
    ti = 0.13 if not van else 0.07
    body(k, W * 0.95, top, bevel=0.2, tuck=ti)
    def sx(z): return W * 0.95 / 2 * (1 - ti * (z - zw + 0.15) / (zt - zw + 0.15)) + 0.02
    za, zb = zw + 0.12, zt - 0.5
    def yl(y0, y1, z): return y0 + (y1 - y0) * (z - zw) / (zt - zw)
    m = 4 if van else 3
    for s in (-1, 1):
        ya0, yb0 = yl(hood[1], roof[0], za) + 0.5, yl(roof[2], roof[1], za) - 0.5
        ya1, yb1 = yl(hood[1], roof[0], zb) + 0.4, yl(roof[2], roof[1], zb) - 0.4
        cuts = [0, 0.46, 0.86, 1.0] if not van else [0, 0.3, 0.64, 1.0]
        for a, b in zip(cuts, cuts[1:]):
            q = [(s * sx(za), ya0 + (yb0 - ya0) * a + 0.12, za), (s * sx(za), ya0 + (yb0 - ya0) * b - 0.12, za), (s * sx(zb), ya1 + (yb1 - ya1) * b - 0.12, zb), (s * sx(zb), ya1 + (yb1 - ya1) * a + 0.12, zb)]
            pane(k, q if s < 0 else [q[1], q[0], q[3], q[2]], "CarDark" if k.rnd.random() < 0.35 else "CarGlass")
        for yy in ([hood[1] + 0.5, (hood[1] + roof[2]) / 2 + 0.4, roof[2] - 1.4] if not van else [hood[1] + 0.8, hood[1] + 5.4, roof[2] - 6]): # door gaps
            k.box("Dark", (s * (W / 2 - 0.02), yy, (z0 + zw) / 2 + 0.35), (0.06, 0.07, zw - z0 - 0.9))
        for yy in ((hood[1] + roof[2]) / 2 - 0.5, roof[2] - 2.2): k.box("Chrome", (s * (W / 2 - 0.02), yy, zw - 0.75), (0.16, 0.9, 0.18), bevel=0.05)
        k.box("CarPaint", (s * (W / 2 + 0.35), hood[1] + 1.2, zw + 0.35), (0.7, 0.35, 0.6), bevel=0.12, segs=2)
        k.box("CarDark", (s * (W / 2 - 0.05), 0, z0 + 0.3), (0.14, (wheels[1] - wheels[0]) - 2 * ra, 0.5), bevel=0.05)
    def scr(y0, y1, front):
        a0, a1 = yl(y0, y1, zw + 0.25), yl(y0, y1, zt - 0.4); o = -0.07 if front else 0.07
        q = [(-sx(zw) + 0.45, a0 + o, zw + 0.25), (sx(zw) - 0.45, a0 + o, zw + 0.25), (sx(zt - 0.4) - 0.4, a1 + o, zt - 0.4), (-sx(zt - 0.4) + 0.4, a1 + o, zt - 0.4)]
        pane(k, q, "CarGlass")
    scr(hood[1], roof[0], True); scr(roof[2], roof[1], False)
    # nose and tail
    k.box("CarDark", (0, f - 0.05, z0 + 0.75), (W - 0.5, 0.6, 0.8), bevel=0.18, segs=2); k.box("CarDark", (0, r + 0.05, z0 + 0.75), (W - 0.5, 0.6, 0.8), bevel=0.18, segs=2)
    k.box("CarDark", (0, f + 0.02, hood[0] - 0.75), (W * 0.46, 0.2, 0.6), bevel=0.06)
    for q in range(4): k.box("Chrome", (0, f - 0.08, hood[0] - 0.95 + q * 0.14), (W * 0.44, 0.05, 0.05))
    for s in (-1, 1):
        k.box("Glass", (s * (W / 2 - 1.05), f + 0.04, hood[0] - 0.72), (1.5, 0.3, 0.62), bevel=0.1, segs=2); k.box("Chrome", (s * (W / 2 - 1.05), f + 0.14, hood[0] - 0.72), (1.3, 0.3, 0.5), bevel=0.05)
        k.box("TailRed", (s * (W / 2 - 0.8), r + 0.0, zw - 1.0), (1.2, 0.2, 0.8 if not van else 1.8), bevel=0.08)
    k.box("Paper", (0, f - 0.37, z0 + 0.8), (1.6, 0.05, 0.75), bevel=0.02); k.box("Paper", (0, r + 0.37, z0 + 0.9), (1.6, 0.05, 0.75), bevel=0.02)
    k.box("Dark", (0, 0, z0 + 0.25), (W - 1.2, L - 1.4, 0.3))
    for i, y in enumerate(wheels[:2]):
        for s in (-1, 1): wheel(k, s * (W / 2 - 0.62), y, wheels[2], 1.05, flat=(k.rnd.random() < 0.4))
    k.push(T(0, (f + hood[1]) / 2 + 0.2, (hood[0] + zw) / 2 + 0.08)); k.pop()
    for i in range(7): # broken glass on the ground
        k.push(T(k.rnd.uniform(-W / 2 - 1.6, W / 2 + 1.6), k.rnd.uniform(-L / 2, L / 2), 0.03) @ Rz(k.rnd.uniform(0, 180))); k.box("Glass", (0, 0, 0), (0.3, 0.2, 0.04)); k.pop()
    k.col((0, 0, (z0 + zw) / 2), (W, L, zw - z0 + 0.4)); k.col((0, (roof[0] + roof[1]) / 2, (zw + zt) / 2), (W * 0.9, roof[1] - roof[0] + 1.6, zt - zw))
    return k


def sedan(): return car("HK_Sedan", 20.6, 8.0, (0.9, 4.1, 6.5), (3.4, -4.2), (-1.0, 4.4, 7.2), (-6.4, 6.3, 1.42), seed=3)
def hatch(): return car("HK_Hatch", 17.0, 7.6, (0.9, 4.4, 7.4), (3.7, -4.6), (-2.2, 6.4, 8.0), (-5.4, 5.3, 1.36), seed=4)
def van(): return car("HK_Van", 20.4, 8.4, (1.0, 5.0, 9.2), (4.4, -7.4), (-5.0, 9.4, 10.0), (-6.8, 6.2, 1.5), van=True, seed=9)


def boxtruck():
    k = Kit("HK_BoxTruck", 12)
    W, z0 = 10.0, 1.6
    # cab
    body(k, W - 0.4, [(-8.6, z0 + 0.4)] + arch(-12.6, 2.2, z0) + [(-16.6, z0 + 0.4), (-16.9, 3.0), (-16.8, 5.4), (-15.6, 10.6), (-14.8, 11.0), (-9.2, 11.0), (-8.6, 10.6)], bevel=0.35, tuck=0.05)
    pane(k, [(-4.0, -16.78, 5.9), (4.0, -16.78, 5.9), (3.8, -15.78, 10.0), (-3.8, -15.78, 10.0)], "CarGlass", 0.1)
    for s in (-1, 1):
        q = [(s * 4.62, -15.4, 6.0), (s * 4.62, -10.4, 6.0), (s * 4.46, -10.4, 9.8), (s * 4.46, -14.5, 9.8)]; pane(k, q if s < 0 else [q[1], q[0], q[3], q[2]], "CarDark", 0.1)
        k.box("Dark", (s * 4.8, -9.9, 5.6), (0.1, 0.08, 7.4)); k.box("Chrome", (s * 4.82, -10.6, 5.2), (0.16, 0.9, 0.2)); k.box("CarDark", (s * 5.6, -16.2, 8.0), (0.8, 0.3, 2.0), bevel=0.1); k.cyl("CarDark", (s * 4.7, -15.6, 7.4), (s * 5.6, -16.2, 7.6), 0.08, segs=6)
        k.box("Glass", (s * 3.6, -16.95, 3.6), (1.8, 0.3, 0.9), bevel=0.1, segs=2); k.box("Reflector", (s * 4.7, -16.7, 3.6), (0.4, 0.4, 0.8), bevel=0.08)
    k.box("CarDark", (0, -17.0, 2.3), (W - 0.6, 0.8, 1.3), bevel=0.2, segs=2); k.box("CarDark", (0, -16.95, 4.7), (6.4, 0.16, 0.9), bevel=0.05); k.box("Paper", (0, -17.44, 2.4), (1.8, 0.05, 0.8))
    k.col((0, -12.8, 6.2), (W - 0.4, 8.4, 9.6))
    # chassis
    for s in (-1, 1): k.box("CarDark", (s * 2.0, 3, 2.7), (0.7, 27, 1.1), bevel=0.06)
    for y in (-12.6, 9.4):
        for s in (-1, 1): wheel(k, s * 4.1, y, 1.95, 1.3, flat=k.rnd.random() < 0.3); wheel(k, s * 2.7, y, 1.95, 1.2, on=False) if y > 0 else None
    k.box("Steel", (-4.0, -4, 2.4), (1.8, 3.6, 1.5), bevel=0.25, segs=2)
    # box you can walk into from behind (floor 3.6, ramp down)
    zf, zc, y0, y1 = 3.6, 14.0, -7.6, 17.0
    ym, L = (y0 + y1) / 2, y1 - y0
    k.box("Pallet", (0, ym, zf - 0.2), (W - 0.2, L, 0.4)); k.col((0, ym, zf - 0.5), (W, L, 1.0))
    k.box("Siding", (0, ym, zc + 0.15), (W, L, 0.3)); k.col((0, ym, zc + 0.15), (W, L, 0.4))
    for s in (-1, 1):
        k.box("Siding", (s * (W / 2 - 0.12), ym, (zf + zc) / 2), (0.24, L, zc - zf)); k.col((s * (W / 2 - 0.12), ym, (zf + zc) / 2), (0.4, L, zc - zf))
        for i in range(9): k.box("Steel", (s * (W / 2 + 0.03), y0 + 1 + i * (L - 2) / 8, (zf + zc) / 2), (0.12, 0.24, zc - zf - 0.2))
        for z in (zf - 0.1, zc + 0.1): k.box("Steel", (s * (W / 2), ym, z), (0.36, L + 0.2, 0.36), bevel=0.06)
        k.box("Steel", (s * (W / 2 - 0.1), y1, (zf + zc) / 2), (0.4, 0.4, zc - zf), bevel=0.06)
        k.push(T(s * (W / 2 - 0.1), y1 + 0.1, zf) @ Rz(-s * 105 + (0 if s > 0 else 0))) # doors swung open
        k.box("Siding", (-s * 2.4, 0.1, (zc - zf) / 2), (4.7, 0.24, zc - zf - 0.3), bevel=0.05); k.cyl("Steel", (-s * 4.0, 0.3, 0.4), (-s * 4.0, 0.3, zc - zf - 0.4), 0.09, segs=6); k.pop()
        k.box("TailRed", (s * 3.6, y1 + 0.1, 2.6), (1.3, 0.2, 0.6), bevel=0.06)
    k.box("Siding", (0, y0 + 0.12, (zf + zc) / 2), (W, 0.24, zc - zf)); k.col((0, y0 + 0.12, (zf + zc) / 2), (W, 0.4, zc - zf))
    a = math.degrees(math.atan2(zf, 7.0)); k.push(T(0, y1 + 3.5, zf / 2 - 0.05) @ Rx(-a)); k.box("Steel", (0, 0, 0), (6.4, 7.9, 0.24), bevel=0.05)
    for i in range(9): k.box("Rail", (0, -3.5 + i * 0.86, 0.16), (6.2, 0.14, 0.1))
    k.col((0, 0, -0.2), (6.4, 7.9, 0.6)); k.pop()
    for x, y, n in ((-2.9, -4.4, 2), (2.6, -4.6, 3), (-3, 1.4, 2)):
        for i in range(n): carton(k, x, y, zf + i * 1.9, (3.0, 2.8, 1.85), yaw=k.rnd.uniform(-8, 8), collide=(i == 0))
    k.push(T(2.6, 3, zf)); k.anchor("loot", (0, 0, 0), tpl="Loot_Relief"); k.pop(); k.push(T(-3, 8, zf)); k.anchor("loot", (0, 0, 0), tpl="Loot_Duffel"); k.pop()
    k.anchor("spawn", (0, 9, zf))
    return k


def bus():
    k = Kit("HK_Bus", 13)
    W, L, z0, zf, zw, zt = 11.4, 48.0, 1.3, 3.4, 6.6, 13.8
    f, r = -L / 2, L / 2
    wy = (-15.0, 13.0)
    skirt = [(r, z0)] + arch(wy[1], 2.4, z0) + arch(wy[0], 2.4, z0) + [(f, z0), (f, zw), (r, zw)]
    dz = (f + 1.6, f + 6.6)  # front door, left side (Japan: +x here), and a middle door
    dm = (-2.0, 4.0)
    for s in (-1, 1):
        k.prism("CarPaint", skirt, 'x', s * W / 2 - 0.12, s * W / 2 + 0.12) if s < 0 else None
    # door side: skirt in pieces so both doors are open
    def strip(ya, yb, za, zb, g="CarPaint"):
        k.box(g, (W / 2, (ya + yb) / 2, (za + zb) / 2), (0.24, yb - ya, zb - za)); k.col((W / 2, (ya + yb) / 2, (za + zb) / 2), (0.4, yb - ya, zb - za))
    strip(f, dz[0], z0, zw); strip(dz[1], wy[0] + 2.6 if wy[0] + 2.6 > dz[1] else dz[1] + 0.1, zw - 1.4, zw); strip(wy[0] + 2.6, dm[0], z0, zw); strip(dm[1], wy[1] - 2.5, z0, zw); strip(wy[1] - 2.5, wy[1] + 2.5, z0 + 2.4, zw); strip(wy[1] + 2.5, r, z0, zw)
    strip(dz[1], wy[0] + 2.6, z0 + 2.4, zw)
    k.col((-W / 2, 0, (z0 + zw) / 2), (0.4, L, zw - z0))
    k.box("Accent", (-W / 2 - 0.14, 0, zw - 0.9), (0.05, L - 1, 0.7)); k.box("Accent", (W / 2 + 0.14, (dm[1] + r) / 2, zw - 0.9), (0.05, r - dm[1] - 0.6, 0.7))
    # floor, roof
    k.box("Rubber", (0, 0, zf - 0.15), (W - 0.2, L - 0.3, 0.3)); k.col((0, 0, zf - 0.4), (W, L, 0.8))
    k.prism("CarPaint", [(-W / 2 - 0.12, zt - 0.9), (-W / 2 + 0.3, zt - 0.2), (-W / 2 + 1.4, zt + 0.15), (W / 2 - 1.4, zt + 0.15), (W / 2 - 0.3, zt - 0.2), (W / 2 + 0.12, zt - 0.9), (W / 2 - 0.12, zt - 0.9), (W / 2 - 1.5, zt - 0.1), (-W / 2 + 1.5, zt - 0.1), (-W / 2 + 0.12, zt - 0.9)], 'y', f, r); k.col((0, 0, zt), (W, L, 0.6))
    k.box("Body", (0, 6, zt + 0.7), (6, 9, 1.2), bevel=0.3, segs=2)
    # windows with pillars; many are out
    n = 9
    for s in (-1, 1):
        for i in range(n + 1):
            y = f + 0.3 + (L - 0.6) * i / n
            if s > 0 and (dz[0] - 0.2 < y < dz[1] + 0.2 or dm[0] + 0.2 < y < dm[1] - 0.2): continue
            k.box("CarDark", (s * W / 2, y, (zw + zt - 0.9) / 2), (0.26, 0.5, zt - 0.9 - zw)); k.col((s * W / 2, y, (zw + zt - 0.9) / 2), (0.4, 0.5, zt - 0.9 - zw))
        for i in range(n):
            ya, yb = f + 0.55 + (L - 0.6) * i / n, f + 0.05 + (L - 0.6) * (i + 1) / n
            if s > 0 and (yb > dz[0] and ya < dz[1] or yb > dm[0] and ya < dm[1]): continue
            if k.rnd.random() < 0.5: k.box("Glass", (s * W / 2, (ya + yb) / 2, (zw + zt - 0.9) / 2), (0.07, yb - ya, zt - 0.9 - zw)); k.col((s * W / 2, (ya + yb) / 2, (zw + zt - 0.9) / 2), (0.3, yb - ya, zt - 0.9 - zw))
        k.box("CarDark", (s * W / 2, 0, zt - 0.95), (0.3, L, 0.3)) 
    for y in (dz[0], dz[1], dm[0], dm[1]): k.box("CarDark", (W / 2, y, (z0 + zt) / 2), (0.34, 0.3, zt - z0 - 0.9))
    for y0, y1 in (dz, dm): # steps and folded doors
        k.box("Steel", (W / 2 - 0.9, (y0 + y1) / 2, z0 + 1.0), (1.8, y1 - y0 - 0.3, 0.3)); k.col((W / 2 - 1.0, (y0 + y1) / 2, z0 + 0.6), (2.4, y1 - y0, 1.2))
        k.push(T(W / 2 + 1.6, (y0 + y1) / 2, 0.7) @ Ry(33)); k.col((0, 0, 0), (4.4, y1 - y0, 0.4)); k.pop()
        for yy in (y0 + 0.4, y1 - 0.4): k.box("CarDark", (W / 2 + 0.6, yy, 7.2), (1.5, 0.16, 11), bevel=0.05); k.box("Glass", (W / 2 + 0.6, yy, 8.6), (1.1, 0.2, 6.4))
    # front and back
    k.box("CarPaint", (0, f, 4.0), (W, 0.4, 5.4), bevel=0.1); k.col((0, f, 4.0), (W, 0.6, 5.4)); k.box("Glass", (0, f, 9.4), (W - 0.8, 0.12, 5.4)); k.col((0, f, 9.4), (W, 0.4, 5.6)); k.box("CarDark", (0, f - 0.05, 12.7), (W, 0.5, 1.4), bevel=0.08); k.box("SignFace", (0, f - 0.34, 12.7), (7.4, 0.06, 1.0)); k.anchor("sign", (0, f - 0.42, 12.7), (7.2, 0.1, 0.9))
    k.box("CarPaint", (0, r, 5.2), (W, 0.4, 7.8), bevel=0.1); k.box("CarDark", (0, r + 0.1, 3.4), (8, 0.3, 2.4), bevel=0.05); k.box("Glass", (0, r, 11), (W - 1.4, 0.12, 3.6)); k.col((0, r, 7.4), (W, 0.6, 12.4))
    for s in (-1, 1):
        k.box("Glass", (s * 4.2, f - 0.2, 3.4), (1.8, 0.3, 1.1), bevel=0.12, segs=2); k.box("TailRed", (s * 4.9, r + 0.2, 6), (0.8, 0.2, 2.4), bevel=0.06)
        k.box("CarDark", (s * (W / 2 + 0.7), f - 0.8, 10), (0.9, 0.5, 2.2), bevel=0.14, segs=2)
    k.box("CarDark", (0, f - 0.2, 1.9), (W, 0.8, 1.2), bevel=0.2, segs=2); k.box("CarDark", (0, r + 0.2, 1.9), (W, 0.8, 1.2), bevel=0.2, segs=2)
    for y in wy:
        for s in (-1, 1): wheel(k, s * (W / 2 - 0.9), y, 2.05, 1.4, flat=k.rnd.random() < 0.5)
    # seats: single row on one side, pairs on the other, aisle 4 wide
    y = -14.0
    while y < 20:
        for x, w in ((-3.7, 3.6), (4.1, 1.9)):
            if x > 0 and dm[0] - 2 < y < dm[1] + 2 or k.rnd.random() < 0.12: continue
            k.box("Cushion", (x, y, zf + 1.7), (w, 1.9, 0.5), bevel=0.16, segs=2); k.box("Cushion", (x, y + 0.95, zf + 3.4), (w, 0.45, 3.2), bevel=0.18, segs=2); k.box("Steel", (x, y, zf + 0.7), (w * 0.6, 0.5, 1.5)); k.cyl("Hazard", (x - w * 0.4, y + 1.15, zf + 4.9), (x + w * 0.4, y + 1.15, zf + 4.9), 0.1, segs=8)
            k.col((x, y + 0.4, zf + 1.9), (w, 2.2, 3.8))
        y += 4.6
    k.box("Cushion", (0, r - 2.2, zf + 1.7), (W - 1, 2.0, 0.5), bevel=0.16, segs=2); k.box("Cushion", (0, r - 1.1, zf + 3.4), (W - 1, 0.5, 3.2), bevel=0.18, segs=2); k.col((0, r - 1.8, zf + 1.8), (W - 1, 2.8, 3.6))
    k.box("Cushion", (-3, f + 5, zf + 1.9), (2.4, 2.2, 0.6), bevel=0.2, segs=2); k.box("Cushion", (-3, f + 6.2, zf + 3.8), (2.4, 0.5, 3.4), bevel=0.2, segs=2); k.box("CarDark", (-3, f + 1.4, zf + 2.0), (5, 2.2, 3.4), bevel=0.3, segs=2); k.col((-3, f + 3.4, zf + 1.8), (5, 6.4, 3.6))
    for s in (-1.9, 2.4): k.cyl("Rail", (s, -14, zt - 1.6), (s, 20, zt - 1.6), 0.09, segs=8)
    for q in range(12): k.box("Curtain", (-1.9 if q % 2 else 2.4, -12 + q * 2.7, zt - 2.3), (0.08, 0.5, 0.7))
    for a in ((0, 17.6, "Loot_Duffel"), (0.4, -11, "Loot_FirstAid")): k.push(T(a[0], a[1], zf)); k.anchor("loot", (0, 0, 0), tpl=a[2]); k.pop()
    k.anchor("spawn", (0.4, 6, zf)); k.anchor("spawn", (0.4, -5, zf))
    return k


PIECES.update({"HK_GuardRail": lambda: rail("HK_GuardRail"), "HK_GuardRailBent": lambda: rail("HK_GuardRailBent", True), "HK_Lamp": lamp, "HK_Gantry": gantry, "HK_Overpass": overpass,
               "HK_Jersey": jersey, "HK_Sedan": sedan, "HK_Hatch": hatch, "HK_Van": van, "HK_BoxTruck": boxtruck, "HK_Bus": bus})
WK["COLORS"].update({"RailPost": (0.52, 0.54, 0.56), "Reflector": (0.8, 0.45, 0.08), "LampFace": (0.8, 0.76, 0.62), "SignGreen": (0.05, 0.26, 0.17), "CarGlass": (0.10, 0.13, 0.15), "TailRed": (0.45, 0.05, 0.04), "Carpet": (0.36, 0.16, 0.14), "Wire": (0.05, 0.05, 0.05)})
VIEWS = {n: [("_b", (0.8, 0.9, 0.35), 1.0, [])] for n in ("HK_Sedan", "HK_Van", "HK_BoxTruck", "HK_Bus")}
if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["all"]
    build(PIECES, list(PIECES) if argv[0] == "all" else argv, VIEWS)
