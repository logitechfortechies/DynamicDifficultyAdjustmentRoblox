# JGSDF ally soldier v2 (Nov 17 2026): a Roblox R6 avatar, high-poly.
# Same body language as the zombie soldier (blend_texts/anom_body.py build_soldier): R6 blocks
# (torso 2x2x1, limbs 1x2x1) with round 3-segment bevels (bevels shaded smooth, faces flat),
# the classic cylinder head with a face wrapped onto it like a decal, the uniform as blocks
# with JGSDF camo panels, gear as bevelled boxes on top. Headless Blender:
#   blender -b --factory-startup -P ally_r6.py -- build   (FBX + manifest + previews)
#   blender -b --factory-startup -P ally_r6.py -- ref     (preview of the zombie soldier)
# Groups are <Limb>_<Tail> in R6 body space (torso centre at the origin, facing -Y,
# character right = -X), exported as AK_Soldier_<Limb>_<Tail> with MarkO/MarkUp/MarkFwd.
import bpy, bmesh, math, os, sys, json, random
from mathutils import Vector, Matrix, Euler

HERE = os.path.dirname(os.path.abspath(__file__))
TL = os.path.join(os.path.dirname(HERE), "blend_texts")
ROOT = r"C:\Users\ACER\Documents\TheLastNoobian"
OUT_FBX = os.path.join(ROOT, "Assets", "Props", "Ward", "AK_Soldier.fbx")
PREV = os.path.join(HERE, "preview")
MAN = os.path.join(HERE, "manifest")
NAME = "AK_Soldier"
R = math.radians
HEAD_R, HEAD_Z0, HEAD_Z1 = 0.62, 0.92, 2.1

# preview colours (0-255); Roblox side styles live in WardKit.STYLE (same tails)
COL = {"Uniform": (112, 118, 82), "CamoG": (52, 72, 42), "CamoB": (96, 72, 48), "Gear": (78, 86, 58),
       "Strap": (62, 60, 48), "Mag": (30, 30, 32), "Metal": (98, 100, 104), "Rubber": (18, 18, 18),
       "Patch": (236, 236, 230), "Sun": (196, 24, 32), "Pack": (92, 86, 64), "Glove": (22, 22, 22),
       "Pad": (52, 54, 48), "Boot": (34, 28, 24), "Skin": (234, 184, 146), "Face": (24, 20, 20),
       "Glint": (250, 250, 250), "Helmet": (84, 92, 62), "Lens": (40, 70, 70), "Yellow": (242, 190, 26)}

G = {}
_tmp = [None]


def bm_of(g):
    if g not in G:
        G[g] = bmesh.new()
    return G[g]


def merge(g, p):
    if _tmp[0] is None:
        _tmp[0] = bpy.data.meshes.new("_tmp")
    p.to_mesh(_tmp[0])
    p.free()
    bm_of(g).from_mesh(_tmp[0])


def mat4(loc=(0, 0, 0), rot=(0, 0, 0)):
    return Matrix.Translation(Vector(loc)) @ Euler((R(rot[0]), R(rot[1]), R(rot[2])), 'XYZ').to_matrix().to_4x4()


def rbox(g, size, loc, r=0.08, segs=3, rot=(0, 0, 0), M=None):
    """bevelled box: round bevels (smooth shaded), flat faces"""
    p = bmesh.new()
    bmesh.ops.create_cube(p, size=1.0)
    bmesh.ops.scale(p, vec=Vector(size), verts=p.verts)
    if r > 0:
        r = min(r, min(size) * 0.48)
        res = bmesh.ops.bevel(p, geom=list(p.edges), offset=r, offset_type='OFFSET', segments=segs,
                              profile=0.5, affect='EDGES', clamp_overlap=True)
        for f in res["faces"]:
            f.smooth = True
    T = mat4(loc, rot)
    if M is not None:
        T = M @ T
    bmesh.ops.transform(p, matrix=T, verts=p.verts)
    merge(g, p)


def cyl(g, a, b, r, segs=16, r2=None, smooth=True, M=None):
    a, b = Vector(a), Vector(b)
    d = b - a
    p = bmesh.new()
    bmesh.ops.create_cone(p, cap_ends=True, cap_tris=False, segments=segs, radius1=r,
                          radius2=(r if r2 is None else r2), depth=d.length)
    for f in p.faces:
        f.smooth = smooth and len(f.verts) == 4
    T = Matrix.Translation((a + b) / 2) @ Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    if M is not None:
        T = M @ T
    bmesh.ops.transform(p, matrix=T, verts=p.verts)
    merge(g, p)


def lathe(g, prof, segs=32, sy=1.0, cap0=True, cap1=True, smooth=True):
    """profile (r, z) bottom to top, spun around Z; sy squashes/stretches front-back"""
    p = bmesh.new()
    rings = []
    for (r, z) in prof:
        rings.append([p.verts.new((r * math.cos(2 * math.pi * i / segs), r * math.sin(2 * math.pi * i / segs) * sy, z))
                      for i in range(segs)])
    for k in range(len(rings) - 1):
        a, b = rings[k], rings[k + 1]
        for i in range(segs):
            j = (i + 1) % segs
            f = p.faces.new((a[i], a[j], b[j], b[i]))
            f.smooth = smooth
    if cap0:
        p.faces.new(list(reversed(rings[0])))
    if cap1:
        p.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(p, faces=p.faces)
    merge(g, p)


# ---------------------------------------------------------------- 2D shapes (u, v)
def oval(cu, cv, w, h, n=20, rot=0.0):
    out = []
    c, s = math.cos(R(rot)), math.sin(R(rot))
    for i in range(n):
        a = 2 * math.pi * i / n
        x, y = w / 2 * math.cos(a), h / 2 * math.sin(a)
        out.append((cu + x * c - y * s, cv + x * s + y * c))
    return out


def rrect(cu, cv, w, h, rad, n=4, rot=0.0):
    rad = min(rad, w / 2 - 1e-4, h / 2 - 1e-4)
    out = []
    c, s = math.cos(R(rot)), math.sin(R(rot))
    for (qx, qy, a0) in ((w / 2 - rad, h / 2 - rad, 0), (-w / 2 + rad, h / 2 - rad, 90),
                         (-w / 2 + rad, -h / 2 + rad, 180), (w / 2 - rad, -h / 2 + rad, 270)):
        for i in range(n + 1):
            a = R(a0 + 90 * i / n)
            x, y = qx + rad * math.cos(a), qy + rad * math.sin(a)
            out.append((cu + x * c - y * s, cv + x * s + y * c))
    return out


def head_decal(g, pts, out=0.004, depth=0.014):
    """a flat feature wrapped onto the cylinder head; u = arc length from the front centre
    (+u = character's left = +X), v = height"""
    p = bmesh.new()
    ro, ri = HEAD_R + out + depth, HEAD_R + out - 0.008
    top = [p.verts.new((ro * math.sin(u / HEAD_R), -ro * math.cos(u / HEAD_R), v)) for (u, v) in pts]
    bot = [p.verts.new((ri * math.sin(u / HEAD_R), -ri * math.cos(u / HEAD_R), v)) for (u, v) in pts]
    p.faces.new(top)
    p.faces.new(list(reversed(bot)))
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        p.faces.new((bot[i], bot[j], top[j], top[i]))
    bmesh.ops.recalc_face_normals(p, faces=p.faces)
    merge(g, p)


def panel(g, pts, center, half, axis, sign, off0, off1):
    """flat prism on a box face. axis 'y': u = x, v = z; axis 'x': u = y, v = z"""
    p = bmesh.new()
    cx, cy, cz = center

    def P(u, v, o):
        if axis == "y":
            return (cx + u, cy + sign * (half[1] + o), cz + v)
        return (cx + sign * (half[0] + o), cy + u, cz + v)
    top = [p.verts.new(P(u, v, off1)) for (u, v) in pts]
    bot = [p.verts.new(P(u, v, off0)) for (u, v) in pts]
    p.faces.new(top)
    p.faces.new(list(reversed(bot)))
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        p.faces.new((bot[i], bot[j], top[j], top[i]))
    bmesh.ops.recalc_face_normals(p, faces=p.faces)
    merge(g, p)


def camo(limb, center, size, faces, count, seed, margin=0.12):
    """JGSDF-style camo: irregular green and brown panels on the flat area of each face"""
    rnd = random.Random(seed)
    half = (size[0] / 2, size[1] / 2, size[2] / 2)
    for (axis, sign) in faces:
        hu = half[0] if axis == "y" else half[1]
        hv = half[2]
        lo_u, hi_u, lo_v, hi_v = -hu + margin, hu - margin, -hv + margin, hv - margin
        for i in range(count):
            tail = "CamoG" if i % 2 == 0 else "CamoB"
            rx, ry = rnd.uniform(0.16, 0.3), rnd.uniform(0.09, 0.17)
            cu, cv = rnd.uniform(lo_u + 0.04, hi_u - 0.04), rnd.uniform(lo_v + 0.04, hi_v - 0.04)
            rot = rnd.uniform(0, math.pi)
            pts = []
            k = 12
            for j in range(k):
                a = 2 * math.pi * j / k
                f = 1 + rnd.uniform(-0.28, 0.22)
                x, y = rx * f * math.cos(a), ry * f * math.sin(a)
                u = cu + x * math.cos(rot) - y * math.sin(rot)
                v = cv + x * math.sin(rot) + y * math.cos(rot)
                pts.append((min(hi_u, max(lo_u, u)), min(hi_v, max(lo_v, v))))
            o0, o1 = (0.002, 0.012) if tail == "CamoG" else (0.002, 0.018)
            panel(f"{limb}_{tail}", pts, center, half, axis, sign, o0, o1)


# ---------------------------------------------------------------- the soldier
def soldier():
    # ---------------- torso (2 x 1 x 2 at the origin) ----------------
    rbox("Torso_Uniform", (2.0, 1.0, 2.0), (0, 0, 0), r=0.09)
    camo("Torso", (0, 0, 0), (2.0, 1.0, 2.0), (("y", -1), ("y", 1), ("x", -1), ("x", 1)), 11, 11)
    for sx in (-1, 1):  # collar
        rbox("Torso_Uniform", (0.52, 0.14, 0.24), (sx * 0.3, -0.44, 1.0), r=0.04, rot=(-18, 0, sx * -22))
    # plate carrier
    for sy in (-1, 1):
        rbox("Torso_Gear", (1.52, 0.2, 1.34), (0, sy * 0.6, 0.2), r=0.07)
        rbox("Torso_Gear", (2.04, 0.14, 0.46), (0, sy * 0.56, -0.62), r=0.05)  # cummerbund
        for z in (-0.5, -0.62, -0.74):  # MOLLE webbing
            rbox("Torso_Strap", (1.98, 0.03, 0.045), (0, sy * 0.64, z), r=0.01, segs=1)
    for sx in (-1, 1):
        rbox("Torso_Gear", (0.06, 1.24, 0.46), (sx * 1.02, 0, -0.62), r=0.02)
        rbox("Torso_Gear", (0.36, 1.36, 0.14), (sx * 0.52, 0, 1.0), r=0.05)  # shoulder straps
        rbox("Torso_Pad", (0.34, 0.08, 0.3), (sx * 0.52, -0.7, 0.82), r=0.03)
    # magazine pouches (open top, mags showing, elastic bands)
    for x in (-0.46, 0.0, 0.46):
        rbox("Torso_Gear", (0.38, 0.24, 0.46), (x, -0.82, -0.22), r=0.05)
        rbox("Torso_Mag", (0.24, 0.12, 0.2), (x, -0.8, 0.08), r=0.03, segs=2)
        rbox("Torso_Strap", (0.4, 0.26, 0.05), (x, -0.82, -0.04), r=0.015, segs=2)
        rbox("Torso_Strap", (0.06, 0.03, 0.3), (x, -0.95, -0.24), r=0.01, segs=1)
    # admin pouch with the Hinomaru and a name tape
    rbox("Torso_Gear", (0.86, 0.14, 0.34), (0, -0.77, 0.5), r=0.04)
    rbox("Torso_Patch", (0.36, 0.03, 0.24), (0.18, -0.85, 0.5), r=0.015, segs=2)
    cyl("Torso_Sun", (0.18, -0.86, 0.5), (0.18, -0.872, 0.5), 0.072, segs=24, smooth=False)
    rbox("Torso_Strap", (0.32, 0.03, 0.1), (-0.2, -0.85, 0.52), r=0.01, segs=1)
    # radio pouch (character left) + antenna
    rbox("Torso_Gear", (0.3, 0.26, 0.44), (0.62, -0.8, 0.6), r=0.05)
    cyl("Torso_Rubber", (0.7, -0.78, 0.8), (0.71, -0.77, 0.98), 0.05, segs=12)
    cyl("Torso_Metal", (0.71, -0.77, 0.98), (0.8, -0.68, 2.1), 0.022, segs=8)
    # belt + buckle + rear pouches
    rbox("Torso_Strap", (2.06, 1.08, 0.16), (0, 0, -0.93), r=0.04)
    rbox("Torso_Metal", (0.24, 0.05, 0.14), (0, -0.56, -0.93), r=0.02, segs=2)
    for sx in (-1, 1):
        rbox("Torso_Gear", (0.36, 0.26, 0.34), (sx * 0.66, 0.66, -0.88), r=0.05)
    # assault pack
    rbox("Torso_Pack", (1.3, 0.4, 1.24), (0, 0.88, 0.12), r=0.1)
    rbox("Torso_Pack", (1.0, 0.16, 0.56), (0, 1.14, -0.14), r=0.06)
    for sx in (-1, 1):
        rbox("Torso_Strap", (0.08, 0.05, 0.62), (sx * 0.36, 1.1, 0.42), r=0.015, segs=1)
    rbox("Torso_Strap", (0.4, 0.12, 0.06), (0, 0.88, 0.77), r=0.02, segs=2)  # carry handle

    # ---------------- head (classic cylinder) ----------------
    e = 0.17
    prof = []
    for i in range(7):  # bottom round edge
        a = R(-90 + 90 * i / 6)
        prof.append((HEAD_R - e + e * math.cos(a), HEAD_Z0 + e + e * math.sin(a)))
    for i in range(7):  # top round edge
        a = R(90 * i / 6)
        prof.append((HEAD_R - e + e * math.cos(a), HEAD_Z1 - e + e * math.sin(a)))
    lathe("Head_Skin", prof, segs=40)
    # face (decal style): eyes with glints, determined brows, mouth
    for su in (-1, 1):
        head_decal("Head_Face", oval(su * 0.19, 1.48, 0.12, 0.2, n=24))
        head_decal("Head_Glint", oval(su * 0.19 + 0.025, 1.53, 0.045, 0.06, n=12), out=0.016, depth=0.006)
        head_decal("Head_Face", rrect(su * 0.2, 1.645, 0.21, 0.055, 0.025, rot=su * 12))
    head_decal("Head_Face", rrect(0.0, 1.21, 0.24, 0.045, 0.02))
    # chin strap
    head_decal("Head_Strap", rrect(0.0, 1.02, 2 * 0.78, 0.06, 0.02, n=2), out=0.002, depth=0.012)
    for su in (-1, 1):
        head_decal("Head_Strap", rrect(su * 0.78, 1.36, 0.07, 0.74, 0.02, n=2), out=0.002, depth=0.012)
    head_decal("Head_Metal", rrect(-0.6, 1.02, 0.1, 0.09, 0.02, n=2), out=0.012, depth=0.01)
    # headset + boom mic (character left)
    for sx in (-1, 1):
        cyl("Head_Gear", (sx * 0.6, 0.06, 1.42), (sx * 0.74, 0.06, 1.42), 0.22, segs=24)
        cyl("Head_Rubber", (sx * 0.74, 0.06, 1.42), (sx * 0.77, 0.06, 1.42), 0.16, segs=20)
    cyl("Head_Metal", (0.66, -0.12, 1.36), (0.34, -0.62, 1.22), 0.022, segs=8)
    cyl("Head_Rubber", (0.37, -0.6, 1.225), (0.25, -0.67, 1.205), 0.045, segs=12)
    # Type 88 helmet: dome + lip, band, goggles resting on the front
    c, rx, rz, sy = 1.78, 0.77, 0.66, 1.06
    hp = [(0.8, 1.71), (0.815, 1.75), (0.79, 1.785)]
    for i in range(1, 15):
        t = R(4 + 84 * i / 14)
        hp.append((rx * math.cos(t), c + rz * math.sin(t)))
    lathe("Head_Helmet", hp, segs=40, sy=sy, cap0=True, cap1=True)
    band = []
    for z in (1.97, 2.08):
        t = math.asin((z - c) / rz)
        band.append((rx * math.cos(t) + 0.018, z))
    lathe("Head_Strap", band, segs=40, sy=sy, cap0=False, cap1=False)
    t = math.asin((2.03 - c) / rz)
    yf = rx * math.cos(t) * sy
    Mg = mat4((0, -(yf + 0.04), 2.03), (-24, 0, 0))
    rbox("Head_Gear", (0.9, 0.12, 0.26), (0, 0, 0), r=0.05, M=Mg)
    for sx in (-1, 1):
        rbox("Head_Lens", (0.34, 0.05, 0.19), (sx * 0.2, -0.07, 0), r=0.04, M=Mg)
        rbox("Head_Gear", (0.08, 0.1, 0.22), (sx * 0.47, 0.02, 0), r=0.02, segs=2, M=Mg)

    # ---------------- arms (1 x 1 x 2 at x +-1.5) ----------------
    for side, sx in (("RArm", -1), ("LArm", 1)):
        x = sx * 1.5
        rbox(side + "_Uniform", (1.0, 1.0, 1.5), (x, 0, 0.25), r=0.08)
        camo(side, (x, 0, 0.25), (1.0, 1.0, 1.5), (("y", -1), ("y", 1), ("x", sx), ("x", -sx)), 6, 20 + sx)
        rbox(side + "_Uniform", (1.04, 1.04, 0.12), (x, 0, -0.5), r=0.03, segs=2)  # cuff
        rbox(side + "_Glove", (0.98, 0.98, 0.5), (x, 0, -0.75), r=0.1)
        rbox(side + "_Pad", (0.6, 0.08, 0.18), (x, -0.5, -0.86), r=0.03, segs=2)  # knuckle guard
        rbox(side + "_Strap", (1.0, 1.0, 0.06), (x, 0, -0.58), r=0.02, segs=1)  # glove strap
        # sleeve pocket
        rbox(side + "_Uniform", (0.05, 0.44, 0.46), (x + sx * 0.52, 0, 0.08), r=0.02, segs=2)
        rbox(side + "_Uniform", (0.07, 0.46, 0.12), (x + sx * 0.53, 0, 0.33), r=0.02, segs=2)
    # flag on the left shoulder, unit patch on the right
    rbox("LArm_Patch", (0.03, 0.42, 0.28), (1.5 + 0.515, 0, 0.66), r=0.015, segs=2)
    cyl("LArm_Sun", (1.5 + 0.525, 0, 0.66), (1.5 + 0.537, 0, 0.66), 0.084, segs=24, smooth=False)
    rbox("RArm_Strap", (0.03, 0.34, 0.38), (-1.5 - 0.515, 0, 0.66), r=0.04, segs=2)
    rbox("RArm_Yellow", (0.03, 0.18, 0.18), (-1.5 - 0.53, 0, 0.68), r=0.03, segs=2)

    # ---------------- legs (1 x 1 x 2 at x +-0.5, z -3..-1) ----------------
    for side, sx in (("RLeg", -1), ("LLeg", 1)):
        x = sx * 0.5
        rbox(side + "_Uniform", (1.0, 1.0, 1.56), (x, 0, -1.78), r=0.08)
        camo(side, (x, 0, -1.78), (1.0, 1.0, 1.56), (("y", -1), ("y", 1), ("x", sx), ("x", -sx)), 6, 40 + sx)
        rbox(side + "_Boot", (1.02, 1.08, 0.5), (x, -0.04, -2.74), r=0.1)
        rbox(side + "_Boot", (1.05, 1.05, 0.12), (x, 0, -2.5), r=0.04, segs=2)  # boot top
        rbox(side + "_Rubber", (1.06, 1.14, 0.1), (x, -0.05, -2.95), r=0.03, segs=2)
        for i in range(3):
            rbox(side + "_Strap", (0.3, 0.03, 0.035), (x, -0.585, -2.62 - i * 0.09), r=0.01, segs=1)
        rbox(side + "_Pad", (0.66, 0.14, 0.42), (x, -0.55, -2.1), r=0.08)
        rbox(side + "_Strap", (1.02, 1.02, 0.06), (x, 0, -2.1), r=0.02, segs=1)
        if side == "LLeg":  # cargo pocket
            rbox(side + "_Uniform", (0.1, 0.5, 0.56), (x + 0.53, 0, -1.78), r=0.03, segs=2)
            rbox(side + "_Uniform", (0.12, 0.54, 0.14), (x + 0.545, 0, -1.5), r=0.03, segs=2)
    # thigh holster on the right leg
    rbox("RLeg_Gear", (0.14, 0.44, 0.62), (-1.07, -0.08, -1.62), r=0.05)
    rbox("RLeg_Mag", (0.12, 0.28, 0.2), (-1.08, -0.02, -1.24), r=0.04, segs=2)
    rbox("RLeg_Strap", (1.02, 1.02, 0.06), (-0.5, 0, -1.84), r=0.02, segs=1)


# ---------------------------------------------------------------- output
def clear_scene():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for c in list(bpy.data.collections):
        bpy.data.collections.remove(c)


def build_objects():
    col = bpy.context.scene.collection
    objs, tris = [], {}
    for g, b in G.items():
        bmesh.ops.remove_doubles(b, verts=b.verts, dist=1e-6)
        uvl = b.loops.layers.uv.verify()
        for f in b.faces:
            n = f.normal
            ax = max(range(3), key=lambda i: abs(n[i]))
            for l in f.loops:
                co = l.vert.co
                u, v = (co.y, co.z) if ax == 0 else ((co.x, co.z) if ax == 1 else (co.x, co.y))
                l[uvl].uv = (u * 0.5, v * 0.5)
        tris[g] = sum(len(f.verts) - 2 for f in b.faces)
        me = bpy.data.meshes.new(NAME + "_" + g)
        b.to_mesh(me)
        ob = bpy.data.objects.new(NAME + "_" + g, me)
        col.objects.link(ob)
        tail = g.split("_")[-1]
        c = COL.get(tail, (200, 0, 200))
        ob.color = (c[0] / 255, c[1] / 255, c[2] / 255, 1)
        m = bpy.data.materials.get(tail) or bpy.data.materials.new(tail)
        m.diffuse_color = ob.color
        me.materials.append(m)
        objs.append(ob)
    marks = []
    for (nm, p) in (("MarkO", (0, 0, 0)), ("MarkUp", (0, 0, 10)), ("MarkFwd", (0, -10, 0))):
        b = bmesh.new()
        bmesh.ops.create_cube(b, size=0.2)
        for v in b.verts:
            v.co += Vector(p)
        me = bpy.data.meshes.new(NAME + "_" + nm)
        b.to_mesh(me)
        b.free()
        ob = bpy.data.objects.new(NAME + "_" + nm, me)
        col.objects.link(ob)
        marks.append(ob)
    return objs, marks, tris


def export(objs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.fbx(filepath=OUT_FBX, use_selection=True, object_types={'MESH'},
                             apply_scale_options='FBX_SCALE_UNITS', axis_forward='-Z', axis_up='Y',
                             mesh_smooth_type='FACE', use_mesh_modifiers=True, add_leaf_bones=False, bake_anim=False)


def render(path, objs, dirv, dist=10.5, target=(0, 0, -0.3), res=(900, 1100)):
    scn = bpy.context.scene
    scn.render.engine = 'BLENDER_WORKBENCH'
    sh = scn.display.shading
    sh.light = 'STUDIO'
    sh.color_type = 'OBJECT'
    sh.show_cavity = True
    sh.cavity_type = 'BOTH'
    sh.show_specular_highlight = True
    if not scn.world:
        scn.world = bpy.data.worlds.new("W")
    scn.world.color = (0.16, 0.17, 0.19)
    scn.render.resolution_x, scn.render.resolution_y = res
    scn.render.film_transparent = False
    cam = bpy.data.objects.get("PrevCam")
    if not cam:
        cam = bpy.data.objects.new("PrevCam", bpy.data.cameras.new("PrevCam"))
        scn.collection.objects.link(cam)
    cam.data.lens = 55
    d = Vector(dirv).normalized()
    cam.location = Vector(target) + d * dist
    cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
    scn.camera = cam
    for o in bpy.data.objects:
        if o.type == 'MESH':
            o.hide_render = o not in objs
    scn.render.filepath = path
    bpy.ops.render.render(write_still=True)


def run_build():
    clear_scene()
    G.clear()
    soldier()
    objs, marks, tris = build_objects()
    os.makedirs(os.path.dirname(OUT_FBX), exist_ok=True)
    export(objs + marks)
    os.makedirs(PREV, exist_ok=True)
    render(os.path.join(PREV, "AK_Soldier_r6.png"), objs, (-0.55, -1.0, 0.25))
    render(os.path.join(PREV, "AK_Soldier_r6_back.png"), objs, (0.65, 1.0, 0.3))
    render(os.path.join(PREV, "AK_Soldier_r6_face.png"), objs, (-0.25, -1.0, 0.05), dist=4.2, target=(0, 0, 1.55), res=(900, 800))
    man = {"name": NAME, "groups": tris, "colliders": [], "anchors": [], "fbx": OUT_FBX}
    with open(os.path.join(MAN, NAME + ".json"), "w") as f:
        json.dump(man, f)
    print("BUILT", NAME, json.dumps({"tris": sum(tris.values()), "groups": len(tris), "maxGroup": max(tris.values())}))


def run_ref():
    clear_scene()
    t = bpy.data.texts.get("tln_tools") or bpy.data.texts.new("tln_tools")
    t.from_string(open(os.path.join(TL, "tln_tools.py"), encoding="utf-8").read())
    AB = {"__name__": "anom_ref"}
    exec(open(os.path.join(TL, "anom_body.py"), encoding="utf-8").read(), AB)
    c = AB["coll"]("Ref")
    AB["build_base"](c, face="normal")
    AB["build_soldier"](c)
    AB["colorize"]()
    objs = [o for o in c.objects]
    os.makedirs(PREV, exist_ok=True)
    render(os.path.join(PREV, "AnomSoldier_ref.png"), objs, (-0.55, -1.0, 0.25))
    print("REF done", len(objs))


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["build"]
    if "ref" in argv:
        run_ref()
    if "build" in argv:
        run_build()
