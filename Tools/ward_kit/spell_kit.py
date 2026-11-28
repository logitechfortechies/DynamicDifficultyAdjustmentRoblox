# Spell props for the onmyodo magic prototype (Nov 17 2026). Headless Blender:
#   blender -b --factory-startup -P spell_kit.py -- all | SK_Ofuda SK_Ibara SK_Shimenawa
# Reuses the ally_r6.py geometry helpers (rbox, cyl, lathe, merge into <Group> bmeshes).
# Each piece exports as <Piece>_<Group> meshes + MarkO/MarkUp/MarkFwd markers (WardKit
# template convention: 1 unit = 1 stud, origin at the marker MarkO, front = Blender -Y).
import bpy, bmesh, math, os, sys, json, random
from mathutils import Vector, Matrix, Quaternion
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import ally_r6 as A

OUT = os.path.join(A.ROOT, "Assets", "Props", "Ward")
R = math.radians
COL = {"Ofuda": (238, 228, 204), "Ink": (22, 18, 18), "Seal": (186, 28, 28), "Vine": (58, 46, 34), "Thorn": (196, 182, 150),
       "Leaf": (52, 78, 40), "Rope": (196, 170, 108), "Shide": (246, 244, 236), "Glyph": (255, 214, 140)}
A.COL.update(COL)


def sweep(g, pts, radii, segs=10, cap0=True, cap1=True, smooth=True):
    """round tube along a polyline (parallel-transport frames), radius per point"""
    p = bmesh.new()
    pts = [Vector(q) for q in pts]
    n = len(pts)
    tans = []
    for i in range(n):
        a, b = pts[max(0, i - 1)], pts[min(n - 1, i + 1)]
        tans.append((b - a).normalized())
    ref = Vector((0, 0, 1)) if abs(tans[0].z) < 0.9 else Vector((1, 0, 0))
    nrm = tans[0].cross(ref).normalized()
    rings = []
    for i in range(n):
        if i > 0:
            q = tans[i - 1].rotation_difference(tans[i])
            nrm = (q @ nrm).normalized()
        bin_ = tans[i].cross(nrm).normalized()
        ring = []
        for k in range(segs):
            a = 2 * math.pi * k / segs
            ring.append(p.verts.new(pts[i] + (nrm * math.cos(a) + bin_ * math.sin(a)) * radii[i]))
        rings.append(ring)
    for i in range(n - 1):
        for k in range(segs):
            j = (k + 1) % segs
            f = p.faces.new((rings[i][k], rings[i][j], rings[i + 1][j], rings[i + 1][k]))
            f.smooth = smooth
    if cap0 and radii[0] > 1e-4:
        p.faces.new(list(reversed(rings[0])))
    if cap1 and radii[-1] > 1e-4:
        p.faces.new(rings[-1])
    bmesh.ops.remove_doubles(p, verts=p.verts, dist=1e-6)
    bmesh.ops.recalc_face_normals(p, faces=p.faces)
    A.merge(g, p)


def strip(g, pts2d, depth, M, smooth=False):
    """flat prism from a 2D outline (x, z) at y in [-depth/2, depth/2], transformed by M"""
    p = bmesh.new()
    a = [p.verts.new((x, -depth / 2, z)) for (x, z) in pts2d]
    b = [p.verts.new((x, depth / 2, z)) for (x, z) in pts2d]
    p.faces.new(a)
    p.faces.new(list(reversed(b)))
    n = len(pts2d)
    for i in range(n):
        j = (i + 1) % n
        p.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(p, faces=p.faces)
    bmesh.ops.transform(p, matrix=M, verts=p.verts)
    A.merge(g, p)


# ------------------------------------------------------------------ SK_Ofuda
def bend(v, curl=0.12):
    """curl the talisman a little around its long axis (paper never lies flat)"""
    x, y, z = v
    return Vector((x, y + curl * (x / 0.21) ** 2 * 0.5 + 0.03 * math.sin(z * 2.4), z))


def ofuda():
    W, H, T = 0.42, 1.3, 0.012
    # paper: a subdivided sheet so the curl reads smooth
    p = bmesh.new()
    nx, nz = 6, 24
    top, bot = [], []
    for side, lst in ((-1, top), (1, bot)):
        grid = []
        for iz in range(nz + 1):
            row = []
            for ix in range(nx + 1):
                x = -W / 2 + W * ix / nx
                z = -H / 2 + H * iz / nz
                row.append(p.verts.new(bend((x, side * T / 2, z))))
            grid.append(row)
        lst.append(grid)
    gt, gb = top[0], bot[0]
    for iz in range(nz):
        for ix in range(nx):
            p.faces.new((gt[iz][ix], gt[iz][ix + 1], gt[iz + 1][ix + 1], gt[iz + 1][ix])).smooth = True
            p.faces.new((gb[iz][ix], gb[iz + 1][ix], gb[iz + 1][ix + 1], gb[iz][ix + 1])).smooth = True
    for iz in range(nz):  # side walls
        p.faces.new((gt[iz][0], gt[iz + 1][0], gb[iz + 1][0], gb[iz][0]))
        p.faces.new((gt[iz][nx], gb[iz][nx], gb[iz + 1][nx], gt[iz + 1][nx]))
    for ix in range(nx):
        p.faces.new((gt[0][ix], gb[0][ix], gb[0][ix + 1], gt[0][ix + 1]))
        p.faces.new((gt[nz][ix], gt[nz][ix + 1], gb[nz][ix + 1], gb[nz][ix]))
    bmesh.ops.recalc_face_normals(p, faces=p.faces)
    A.merge("Ofuda", p)
    # ink (both faces): border frame, brush strokes, the seal
    rnd = random.Random(7)
    for side in (-1, 1):
        y = side * (T / 2 + 0.004)
        def put(g, pts, cz=0.0):
            for k in range(len(pts)):
                pass
            q = bmesh.new()
            vt = [q.verts.new(bend((x, y + side * 0.003, z))) for (x, z) in pts]
            vb = [q.verts.new(bend((x, y - side * 0.004, z))) for (x, z) in pts]
            q.faces.new(vt)
            q.faces.new(list(reversed(vb)))
            for i in range(len(pts)):
                j = (i + 1) % len(pts)
                q.faces.new((vb[i], vb[j], vt[j], vt[i]))
            bmesh.ops.recalc_face_normals(q, faces=q.faces)
            A.merge(g, q)
        # frame
        for (x0, z0, x1, z1) in ((-0.18, 0.6, 0.18, 0.62), (-0.18, -0.62, 0.18, -0.6), (-0.18, -0.62, -0.165, 0.62), (0.165, -0.62, 0.18, 0.62)):
            put("Ink", [(x0, z0), (x1, z0), (x1, z1), (x0, z1)])
        # brush strokes down the middle (fat-to-thin quads with a slight lean)
        z = 0.32
        while z > -0.5:
            h = rnd.uniform(0.06, 0.16)
            w0, w1 = rnd.uniform(0.05, 0.11), rnd.uniform(0.015, 0.05)
            lean = rnd.uniform(-0.03, 0.03)
            put("Ink", [(-w0 / 2, z), (w0 / 2, z), (w1 / 2 + lean, z - h), (-w1 / 2 + lean, z - h)])
            if rnd.random() < 0.6:
                hx = rnd.uniform(0.06, 0.12)
                put("Ink", [(-hx, z - h * 0.4), (hx, z - h * 0.45), (hx, z - h * 0.45 - 0.022), (-hx, z - h * 0.4 - 0.026)])
            z -= h + rnd.uniform(0.03, 0.06)
        # red seal (circle) near the top
        seal = [(0.085 * math.cos(2 * math.pi * k / 20), 0.47 + 0.085 * math.sin(2 * math.pi * k / 20)) for k in range(20)]
        put("Seal", seal)


# ------------------------------------------------------------------ SK_Ibara
def ibara():
    rnd = random.Random(31)
    for v in range(7):
        a0 = 2 * math.pi * v / 7 + rnd.uniform(-0.3, 0.3)
        r0 = rnd.uniform(0.4, 1.4)
        base = Vector((math.cos(a0) * r0, math.sin(a0) * r0, -0.3))
        out = Vector((math.cos(a0), math.sin(a0), 0))
        h = rnd.uniform(2.6, 4.2)
        lean = rnd.uniform(0.6, 1.5)
        twist = rnd.uniform(-1.2, 1.2)
        pts, rad = [], []
        n = 22
        for i in range(n + 1):
            t = i / n
            side = Vector((-out.y, out.x, 0)) * math.sin(t * math.pi * 1.5 + twist) * 0.35
            hook = out * (lean * t * t) + Vector((0, 0, h * math.sin(t * math.pi * 0.5)))
            pts.append(base + hook + side * t)
            rad.append(0.2 * (1 - t) + 0.025)
        sweep("Vine", pts, rad, segs=9, cap1=False)
        # thorns along the vine
        for i in range(2, n - 1, 2):
            t = i / n
            d = (pts[i + 1] - pts[i - 1]).normalized()
            perp = d.cross(Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1)))).normalized()
            L = 0.18 + 0.2 * (1 - t)
            A.cyl("Thorn", pts[i] + perp * rad[i] * 0.6, pts[i] + perp * (rad[i] + L) - d * 0.06, rad[i] * 0.45 + 0.02, segs=6, r2=0.003)
        # a couple of leaves
        for i in (n // 3, (2 * n) // 3):
            d = (pts[i + 1] - pts[i - 1]).normalized()
            perp = d.cross(Vector((0, 0, 1))).normalized() if abs(d.z) < 0.95 else Vector((1, 0, 0))
            c = pts[i] + perp * 0.32
            M = Matrix.Translation(c) @ Vector((0, 0, 1)).rotation_difference(d).to_matrix().to_4x4() @ Matrix.Rotation(R(rnd.uniform(0, 180)), 4, 'Z')
            leaf = [(0.2 * math.sin(math.pi * k / 10) * (1 if s > 0 else -1), -0.3 + 0.6 * (k / 10)) for s in (1, -1) for k in (range(11) if s > 0 else range(10, -1, -1))]
            strip("Leaf", leaf, 0.02, M)
    # root knot at the base
    A.lathe("Vine", [(0.9, -0.35), (1.3, -0.35), (1.5, -0.15), (1.2, 0.12), (0.6, 0.3), (0.05, 0.36)], segs=20, cap0=False, cap1=False)


# ------------------------------------------------------------------ SK_Shimenawa (Kekkai)
def shimenawa(RM=8.0, Z=2.5):
    n = 420
    for ph in (0, math.pi):
        pts, rad = [], []
        for i in range(n + 1):
            t = 2 * math.pi * i / n
            c = Vector((math.cos(t) * RM, math.sin(t) * RM, Z))
            nr = Vector((math.cos(t), math.sin(t), 0))
            tw = t * 34 + ph
            pts.append(c + (nr * math.cos(tw) + Vector((0, 0, 1)) * math.sin(tw)) * 0.17)
            rad.append(0.2)
        sweep("Rope", pts, rad, segs=8, cap0=False, cap1=False)
    # shide: zig-zag paper streamers + tassels of straw
    for k in range(10):
        t = 2 * math.pi * (k + 0.5) / 10
        nr = Vector((math.cos(t), math.sin(t), 0))
        tg = Vector((-math.sin(t), math.cos(t), 0))
        c = Vector((math.cos(t) * RM, math.sin(t) * RM, Z - 0.22))
        M = Matrix.Translation(c) @ Matrix.Rotation(t + math.pi / 2, 4, 'Z')
        zz = [(-0.12, 0.0), (0.12, 0.0), (0.12, -0.32), (0.28, -0.32), (0.28, -0.66), (0.04, -0.66), (0.04, -1.0), (0.2, -1.0), (0.2, -1.36),
              (-0.04, -1.36), (-0.04, -1.02), (-0.2, -1.02), (-0.2, -0.68), (0.04, -0.68)]
        zz = [(0.12, 0.0), (0.12, -0.32), (0.28, -0.32), (0.28, -0.66), (0.12, -0.66), (0.12, -1.0), (0.28, -1.0), (0.28, -1.36),
              (0.04, -1.36), (0.04, -1.02), (-0.12, -1.02), (-0.12, -0.68), (0.04, -0.68), (0.04, -0.34), (-0.12, -0.34), (-0.12, 0.0)]
        strip("Shide", [(x * 1.7, z * 1.7) for (x, z) in zz], 0.025, M)
        for s in range(5):
            off = tg * (0.5 + s * 0.05) * (1 if k % 2 else -1)
            A.cyl("Rope", c + off + Vector((0, 0, 0.1)), c + off + Vector((0.0, 0.0, -0.5 - 0.06 * s)), 0.03, segs=5, r2=0.012)
    # the ward circle on the ground: ring bands, eight small seal circles and radial marks
    # (the Glyph group glows in game)
    p = bmesh.new()
    def annulus(cx, cy, r0, r1, z0, z1, segs):
        rings = []
        for (rr, zz) in ((r0, z0), (r1, z0), (r1, z1), (r0, z1)):
            rings.append([p.verts.new((cx + rr * math.cos(2 * math.pi * i / segs), cy + rr * math.sin(2 * math.pi * i / segs), zz)) for i in range(segs)])
        for a, b in ((0, 1), (1, 2), (2, 3), (3, 0)):
            for i in range(segs):
                j = (i + 1) % segs
                p.faces.new((rings[a][i], rings[a][j], rings[b][j], rings[b][i]))
    annulus(0, 0, RM - 0.35, RM + 0.05, 0.04, 0.1, 96)
    annulus(0, 0, RM - 2.75, RM - 2.6, 0.04, 0.09, 80)
    for k in range(8):
        t = 2 * math.pi * k / 8
        annulus(math.cos(t) * (RM - 1.5), math.sin(t) * (RM - 1.5), 0.3, 0.42, 0.04, 0.1, 24)
    bmesh.ops.recalc_face_normals(p, faces=p.faces)
    A.merge("Glyph", p)
    for k in range(24):
        t = 2 * math.pi * k / 24
        L = 1.0 if k % 3 == 0 else 0.5
        c = Vector((math.cos(t) * (RM - 0.4 - L / 2), math.sin(t) * (RM - 0.4 - L / 2), 0.07))
        A.rbox("Glyph", (0.08, L, 0.06), tuple(c), r=0.02, segs=1, rot=(0, 0, math.degrees(t) - 90))


# ------------------------------------------------------------------ v2 spells (Nov 17 2026)
def lathe_f(g, prof, segs=32, fn=None, cap0=True, cap1=True, smooth=True):
    """lathe (r, z) round Z with a per-vertex deform fn(Vector, angle) -> Vector"""
    p = bmesh.new()
    rings = []
    for (r, z) in prof:
        ring = []
        for i in range(segs):
            a = 2 * math.pi * i / segs
            v = Vector((r * math.cos(a), r * math.sin(a), z))
            if fn:
                v = fn(v, a)
            ring.append(p.verts.new(v))
        rings.append(ring)
    for k in range(len(rings) - 1):
        for i in range(segs):
            j = (i + 1) % segs
            p.faces.new((rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i])).smooth = smooth
    if cap0 and prof[0][0] > 1e-4:
        p.faces.new(list(reversed(rings[0])))
    if cap1 and prof[-1][0] > 1e-4:
        p.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(p, faces=p.faces)
    A.merge(g, p)


def blob(g, c, r, scale=(1, 1, 1), noise=0.0, seed=1, segs=16):
    rnd = random.Random(seed)
    p = bmesh.new()
    bmesh.ops.create_uvsphere(p, u_segments=segs, v_segments=max(6, segs // 2), radius=r)
    for v in p.verts:
        f = 1 + (rnd.uniform(-noise, noise) if noise else 0)
        v.co = Vector((v.co.x * scale[0] * f + c[0], v.co.y * scale[1] * f + c[1], v.co.z * scale[2] * f + c[2]))
    for f in p.faces:
        f.smooth = True
    A.merge(g, p)


def shard(g, base, up, h, r, sides=6, seed=1, lean=0.0):
    """a faceted stone spike: an irregular prism from base tapering to a point"""
    rnd = random.Random(seed)
    up = Vector(up).normalized()
    side = up.cross(Vector((0, 0, 1)) if abs(up.z) < 0.9 else Vector((1, 0, 0))).normalized()
    side2 = up.cross(side).normalized()
    p = bmesh.new()
    rings = []
    for (t, k) in ((0.0, 1.0), (0.35, 0.82), (0.7, 0.45)):
        ring = []
        for i in range(sides):
            a = 2 * math.pi * i / sides + rnd.uniform(-0.2, 0.2)
            rr = r * k * rnd.uniform(0.8, 1.15)
            pos = Vector(base) + up * (h * t) + (side * math.cos(a) + side2 * math.sin(a)) * rr + side * lean * t * h
            ring.append(p.verts.new(pos))
        rings.append(ring)
    tip = p.verts.new(Vector(base) + up * h + side * lean * h)
    for k in range(len(rings) - 1):
        for i in range(sides):
            j = (i + 1) % sides
            p.faces.new((rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]))
    for i in range(sides):
        j = (i + 1) % sides
        p.faces.new((rings[-1][i], rings[-1][j], tip))
    p.faces.new(list(reversed(rings[0])))
    bmesh.ops.recalc_face_normals(p, faces=p.faces)
    A.merge(g, p)


def onibi():
    """hitodama ghost fire: a teardrop flame with a curling tail, a hot core and embers"""
    prof = [(0.04, -0.75), (0.38, -0.66), (0.62, -0.44), (0.72, -0.12), (0.68, 0.2), (0.54, 0.5), (0.38, 0.84),
            (0.24, 1.2), (0.13, 1.6), (0.05, 2.0)]

    def tail(v, a):
        z = v.z
        k = max(0.0, z) ** 1.6
        tw = z * 1.2
        x, y = v.x * math.cos(tw) - v.y * math.sin(tw), v.x * math.sin(tw) + v.y * math.cos(tw)
        return Vector((x + 0.32 * k, y + 0.12 * k, z))
    lathe_f("Flame", prof, segs=36, fn=tail)
    core = [(0.03, -0.42), (0.3, -0.34), (0.42, -0.1), (0.38, 0.18), (0.24, 0.48), (0.08, 0.76)]
    lathe_f("Wisp", core, segs=28, fn=lambda v, a: Vector((v.x + 0.05 * max(0, v.z), v.y, v.z)))
    # licking tongues of flame hugging the body and curling in toward the tail
    rnd = random.Random(5)
    tip = Vector((0.75, 0.3, 2.15))
    for i in range(6):
        a = 2 * math.pi * i / 6 + rnd.uniform(-0.2, 0.2)
        b = Vector((math.cos(a) * 0.62, math.sin(a) * 0.62, rnd.uniform(-0.2, 0.2)))
        out = Vector((math.cos(a), math.sin(a), 0))
        pts, rad = [], []
        for k in range(12):
            t = k / 11
            p_ = b.lerp(tip, t * 0.85) + out * (0.28 * math.sin(t * math.pi)) + Vector((0, 0, 0.15 * math.sin(t * math.pi)))
            pts.append(p_)
            rad.append(0.2 * (1 - t) ** 1.2 + 0.012)
        sweep("Flame", pts, rad, segs=9, cap1=False)
    for i in range(3):
        a = 2 * math.pi * i / 3
        blob("Ember", (math.cos(a) * 1.05, math.sin(a) * 1.05, 0.1 + 0.35 * i), 0.1, segs=10)


def kodama():
    """a carved wooden tree spirit: bark-ridged stump body on roots, a round carved head with
    hollow eyes and mouth, a leaf crown and moss"""
    rnd = random.Random(17)
    body = [(0.95, 0.0), (0.88, 0.25), (0.74, 0.6), (0.66, 1.0), (0.64, 1.35), (0.58, 1.6), (0.4, 1.72)]

    def bark(v, a):
        k = 1 + 0.07 * math.sin(a * 9 + v.z * 1.7) + 0.03 * math.sin(a * 23)
        return Vector((v.x * k, v.y * k, v.z))
    lathe_f("Bark", body, segs=40, fn=bark, cap0=True, cap1=True)
    for i in range(6):
        a = 2 * math.pi * i / 6 + rnd.uniform(-0.25, 0.25)
        pts, rad = [], []
        for k in range(10):
            t = k / 9
            d = 0.7 + 1.3 * t
            pts.append(Vector((math.cos(a) * d, math.sin(a) * d, 0.35 * (1 - t) ** 1.5 - 0.15 * t)))
            rad.append(0.24 * (1 - t) + 0.04)
        sweep("Bark", pts, rad, segs=9, cap0=False)
    # head
    hc = Vector((0, 0, 2.38))

    def headf(v, a):
        k = 1 + 0.025 * math.sin(a * 7 + v.z * 3)
        return Vector((v.x * k, v.y * k * 0.95, v.z))
    hp = [(0.05, -0.78), (0.42, -0.7), (0.68, -0.48), (0.8, -0.15), (0.8, 0.15), (0.68, 0.46), (0.42, 0.68), (0.05, 0.76)]
    lathe_f("Bark", [(r, z + hc.z) for (r, z) in hp], segs=40, fn=headf)
    # carved face (front = -Y): hollow eyes and mouth, a faint spirit glow inside
    for (x, z, rx, rz, g) in ((-0.27, 2.52, 0.13, 0.17, "Hollow"), (0.27, 2.52, 0.13, 0.17, "Hollow"), (0.0, 2.12, 0.11, 0.08, "Hollow")):
        y = -0.775 + 0.04
        blob(g, (x, y, z), 1.0, scale=(rx, 0.08, rz), segs=14)
        blob("Spirit", (x, y - 0.035, z), 1.0, scale=(rx * 0.45, 0.05, rz * 0.45), segs=10)
    # leaf crown + sprout
    for i in range(6):
        a = 2 * math.pi * i / 6
        c = Vector((math.cos(a) * 0.45, math.sin(a) * 0.45, 3.05))
        d = Vector((math.cos(a) * 0.7, math.sin(a) * 0.7, 0.75)).normalized()
        M = Matrix.Translation(c + d * 0.35) @ Vector((0, 0, 1)).rotation_difference(d).to_matrix().to_4x4()
        leaf = [(0.22 * math.sin(math.pi * k / 10) * s, -0.4 + 0.8 * (k / 10)) for s in (1, -1) for k in (range(11) if s > 0 else range(10, -1, -1))]
        strip("Leaf", leaf, 0.03, M)
    sweep("Bark", [Vector((0, 0, 3.05)), Vector((0.05, 0.02, 3.4)), Vector((0.15, 0.05, 3.62))], [0.07, 0.05, 0.03], segs=8)
    # moss
    for i in range(7):
        a = rnd.uniform(0, 2 * math.pi)
        z = rnd.uniform(0.2, 1.4)
        r = 0.9 - 0.2 * z
        blob("Moss", (math.cos(a) * r * 0.8, math.sin(a) * r * 0.8, z), 0.22, scale=(1, 1, 0.55), noise=0.25, seed=i, segs=10)


def ishigaki(W=12.0, H=6.0, D=2.6):
    """a castle stone wall segment: battered front of fitted granite blocks over a hidden core"""
    rnd = random.Random(23)
    A.rbox("Fill", (W - 0.4, D - 1.4, H - 0.2), (0, 0.65, H / 2 - 0.1), r=0.1, segs=1)
    z = 0.0
    row = 0
    while z < H - 0.3:
        h = rnd.uniform(0.8, 1.35)
        x = -W / 2 + (0.0 if row % 2 == 0 else rnd.uniform(0.3, 1.1))
        lean = 0.12 * (z + h / 2)  # the batter: higher rows sit further back
        while x < W / 2 - 0.2:
            w = min(rnd.uniform(1.6, 3.0), W / 2 - x)
            if w < 0.6:
                break
            g = "Granite" if rnd.random() < 0.6 else "Granite2"
            hh = h - 0.08 + rnd.uniform(-0.12, 0.08)
            A.rbox(g, (w - 0.1, rnd.uniform(1.1, 1.5), hh), (x + w / 2, -D / 2 + 0.55 + lean, z + hh / 2), r=0.18, segs=3,
                   rot=(rnd.uniform(-3, 3), rnd.uniform(-3, 3), rnd.uniform(-4, 4)))
            if rnd.random() < 0.18:
                blob("Moss", (x + w / 2 + rnd.uniform(-0.4, 0.4), -D / 2 + 0.0 + lean, z + h * 0.1), 0.3, scale=(1.2, 0.35, 0.5), noise=0.3, seed=int(x * 10 + z * 100), segs=10)
            x += w
        z += h
        row += 1
    # capstones
    x = -W / 2
    while x < W / 2 - 0.2:
        w = min(rnd.uniform(1.6, 2.6), W / 2 - x)
        A.rbox("Granite2", (w - 0.06, D * 0.95, 0.5), (x + w / 2, 0.3 + 0.14 * H * 0.5, H + 0.15), r=0.15, segs=2)
        x += w


def iwanami():
    """earth spikes: a cluster of faceted stone shards breaking out of a rubble mound"""
    rnd = random.Random(41)
    shard("Rock", (0, 0, -0.4), (0.05, -0.1, 1), 3.8, 0.55, sides=9, seed=1)
    for i in range(6):
        a = 2 * math.pi * i / 6 + rnd.uniform(-0.3, 0.3)
        b = (math.cos(a) * 0.6, math.sin(a) * 0.6, -0.4)
        up = (math.cos(a) * rnd.uniform(0.3, 0.7), math.sin(a) * rnd.uniform(0.3, 0.7), 1)
        shard("Rock" if i % 2 else "Rock2", b, up, rnd.uniform(1.6, 2.8), rnd.uniform(0.28, 0.42), sides=8, seed=10 + i)
    for i in range(7):
        a = 2 * math.pi * i / 7 + 0.4
        b = (math.cos(a) * 1.15, math.sin(a) * 1.15, -0.35)
        up = (math.cos(a) * 0.9, math.sin(a) * 0.9, 1)
        shard("Rock2", b, up, rnd.uniform(0.7, 1.3), rnd.uniform(0.14, 0.24), sides=7, seed=30 + i)
    for i in range(10):
        a = rnd.uniform(0, 2 * math.pi)
        d = rnd.uniform(0.6, 1.6)
        blob("Rubble", (math.cos(a) * d, math.sin(a) * d, 0.0), rnd.uniform(0.18, 0.38), scale=(1, 1, 0.7), noise=0.3, seed=50 + i, segs=8)
    lathe_f("Rubble", [(0.2, -0.3), (1.5, -0.3), (1.3, 0.05), (0.8, 0.22), (0.2, 0.3)], segs=20,
            fn=lambda v, a: Vector((v.x * (1 + 0.12 * math.sin(a * 5)), v.y * (1 + 0.12 * math.sin(a * 5)), v.z)), cap0=False)


COL.update({"Flame": (110, 190, 255), "Wisp": (225, 242, 255), "Ember": (160, 215, 255), "Bark": (92, 66, 44), "Hollow": (14, 10, 8),
            "Spirit": (150, 230, 140), "Moss": (66, 96, 48), "Fill": (60, 58, 56), "Granite": (128, 126, 120), "Granite2": (104, 102, 98), "Rock": (112, 98, 84),
            "Rock2": (92, 82, 72), "Rubble": (72, 64, 56)})
A.COL.update(COL)

PIECES = {"SK_Ofuda": ofuda, "SK_Ibara": ibara, "SK_Shimenawa": shimenawa, "SK_Onibi": onibi, "SK_Kodama": kodama,
          "SK_Ishigaki": ishigaki, "SK_Iwanami": iwanami}
PREV_CAM = {"SK_Ofuda": ((-0.4, -1.0, 0.25), 3.2, (0, 0, 0)), "SK_Ibara": ((-0.6, -1.0, 0.45), 11.0, (0, 0, 1.6)),
            "SK_Shimenawa": ((-0.5, -1.0, 0.65), 30.0, (0, 0, 1.0)), "SK_Onibi": ((-0.5, -1.0, 0.3), 7.5, (0, 0, 0.5)),
            "SK_Kodama": ((-0.45, -1.0, 0.3), 9.0, (0, 0, 1.7)), "SK_Ishigaki": ((-0.55, -1.0, 0.35), 22.0, (0, 0, 3.0)),
            "SK_Iwanami": ((-0.5, -1.0, 0.35), 10.0, (0, 0, 1.4))}


def run(names):
    for nm in names:
        A.clear_scene()
        A.G.clear()
        A.NAME = nm
        PIECES[nm]()
        objs, marks, tris = A.build_objects()
        A.OUT_FBX = os.path.join(OUT, nm + ".fbx")
        A.export(objs + marks)
        d, dist, tgt = PREV_CAM[nm]
        A.render(os.path.join(A.PREV, nm + ".png"), objs, d, dist=dist, target=tgt, res=(900, 700))
        with open(os.path.join(A.MAN, nm + ".json"), "w") as f:
            json.dump({"name": nm, "groups": tris, "colliders": [], "anchors": [], "fbx": A.OUT_FBX}, f)
        print("BUILT", nm, json.dumps({"tris": sum(tris.values()), "groups": tris}))


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["all"]
    run(list(PIECES.keys()) if (not argv or argv[0] == "all") else argv)
