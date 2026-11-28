# High-poly JGSDF ally soldier + field props (Nov 17 2026). Headless Blender:
#   blender -b --factory-startup -P ally_kit.py -- all
#   blender -b --factory-startup -P ally_kit.py -- AK_Soldier
# Uses the Kit helpers from ward_kit.py. Smooth groups are built as quads with bevelled
# edges and get a Subdivision Surface modifier (applied on FBX export), so cloth and gear
# read as soft, rounded high-poly shapes. Soldier groups are named <Limb>_<Group>
# (Head, Torso, LArm, RArm, LLeg, RLeg) in R6 body space: Torso centre at the origin,
# facing Blender -Y, character right = Blender -X (Roblox +X).
import bpy, bmesh, math, os, sys, json, random
from mathutils import Vector
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import ward_kit as W
from ward_kit import Kit, T, Rx, Ry, Rz

SMOOTH = {"Cloth": 1, "Gear": 1, "Strap": 1, "Mask": 2, "Helmet": 2, "Glove": 1, "Boot": 1, "Pad": 1,
          "Pack": 1, "Bag": 1, "Sandbag": 1, "Cone": 0, "Tire": 1, "Body": 1, "Seat": 1}
COL = {"Cloth": (0.34, 0.36, 0.25), "Gear": (0.52, 0.45, 0.32), "Strap": (0.25, 0.24, 0.19), "Mask": (0.16, 0.17, 0.13),
       "Lens": (0.15, 0.25, 0.25), "Helmet": (0.3, 0.32, 0.22), "Glove": (0.08, 0.08, 0.08), "Boot": (0.12, 0.1, 0.08),
       "Rubber": (0.05, 0.05, 0.05), "Patch": (0.95, 0.95, 0.93), "Sun": (0.8, 0.1, 0.1), "Metal": (0.4, 0.4, 0.42),
       "Pad": (0.22, 0.22, 0.2), "Pack": (0.36, 0.34, 0.26), "Mag": (0.12, 0.12, 0.12),
       "Yellow": (0.95, 0.75, 0.1), "Black": (0.06, 0.06, 0.06), "White": (0.95, 0.95, 0.95), "Orange": (1.0, 0.35, 0.05),
       "Bag": (0.05, 0.05, 0.06), "Sandbag": (0.55, 0.48, 0.34), "Wood": (0.42, 0.3, 0.18), "Paper": (0.9, 0.88, 0.8),
       "Screen": (0.05, 0.1, 0.12), "Lamp": (1.0, 0.9, 0.6), "Frame": (0.2, 0.2, 0.2), "Engine": (0.3, 0.3, 0.32),
       "Paint": (0.85, 0.85, 0.82), "Glass": (0.3, 0.4, 0.45), "Tire": (0.07, 0.07, 0.07), "Chrome": (0.75, 0.75, 0.78),
       "Body": (0.9, 0.9, 0.88), "Seat": (0.15, 0.15, 0.15), "Red": (0.8, 0.1, 0.08)}
for g, c in COL.items():
    W.COLORS[g] = c


def tail(g):
    return g.split("_")[-1]


def sbox(k, g, c, s, bevel=0.08):
    """rounded box: bevelled edges (1 segment); smooth groups subdivide it into a soft shape"""
    k.box(g, c, s, bevel=bevel, segs=1)


def build_smooth_objects(k):
    col = bpy.context.scene.collection
    objs = []
    for g, b in k.groups.items():
        t = tail(g)
        lv = SMOOTH.get(t, -1)
        if lv < 1:
            bmesh.ops.triangulate(b, faces=b.faces[:])
        uvl = b.loops.layers.uv.verify()
        for f in b.faces:
            n = f.normal
            ax = max(range(3), key=lambda i: abs(n[i]))
            for l in f.loops:
                co = l.vert.co
                u, v = (co.y, co.z) if ax == 0 else ((co.x, co.z) if ax == 1 else (co.x, co.y))
                l[uvl].uv = (u * 0.5, v * 0.5)
        me = bpy.data.meshes.new(k.name + "_" + g)
        b.to_mesh(me)
        ob = bpy.data.objects.new(k.name + "_" + g, me)
        col.objects.link(ob)
        me.materials.append(W.mat(t))
        if lv >= 1:
            for p in me.polygons:
                p.use_smooth = True
            m = ob.modifiers.new("Sub", 'SUBSURF')
            m.levels = lv
            m.render_levels = lv
        objs.append(ob)
    for (nm, p) in (("MarkO", (0, 0, 0)), ("MarkUp", (0, 0, 10)), ("MarkFwd", (0, -10, 0))):
        b = bmesh.new()
        bmesh.ops.create_cube(b, size=0.2)
        for v in b.verts:
            v.co += Vector(p)
        me = bpy.data.meshes.new(k.name + "_" + nm)
        b.to_mesh(me)
        b.free()
        ob = bpy.data.objects.new(k.name + "_" + nm, me)
        col.objects.link(ob)
        objs.append(ob)
    return objs


def tri_count(objs):
    dg = bpy.context.evaluated_depsgraph_get()
    out = {}
    for o in objs:
        e = o.evaluated_get(dg)
        me = e.to_mesh()
        out[o.name] = sum(len(p.vertices) - 2 for p in me.polygons)
        e.to_mesh_clear()
    return out


# ------------------------------------------------------------------ soldier
def soldier():
    k = Kit("AK_Soldier", 7)
    # ---- torso (R6: x +-1, z +-1, y +-0.5) ----
    sbox(k, "Torso_Cloth", (0, 0, 0.02), (2.04, 1.04, 2.0), 0.22)
    for sx in (-1, 1):  # collar
        k.push(T(sx * 0.32, -0.28, 1.0) @ Rz(sx * 25) @ Rx(-20))
        sbox(k, "Torso_Cloth", (0, 0, 0), (0.55, 0.12, 0.28), 0.05)
        k.pop()
    for sy in (-1, 1):  # plates
        sbox(k, "Torso_Gear", (0, sy * 0.62, 0.12), (1.5, 0.22, 1.36), 0.08)
        sbox(k, "Torso_Strap", (0, sy * 0.6, -0.62), (2.12, 0.2, 0.46), 0.06)  # cummerbund
    for sx in (-1, 1):
        sbox(k, "Torso_Strap", (sx * 1.04, 0, -0.62), (0.18, 1.2, 0.46), 0.06)
        k.push(T(sx * 0.55, 0, 0.98))
        sbox(k, "Torso_Strap", (0, 0, 0), (0.34, 1.32, 0.16), 0.05)
        k.pop()
        sbox(k, "Torso_Pad", (sx * 0.55, -0.66, 0.85), (0.36, 0.1, 0.32), 0.04)
    # mag pouches with magazines and flaps
    for x in (-0.44, 0.0, 0.44):
        sbox(k, "Torso_Gear", (x, -0.84, -0.22), (0.36, 0.24, 0.5), 0.05)
        sbox(k, "Torso_Gear", (x, -0.86, 0.06), (0.38, 0.27, 0.12), 0.04)
        k.box("Torso_Mag", (x, -0.82, 0.14), (0.24, 0.12, 0.1))
        k.box("Torso_Strap", (x, -0.97, -0.05), (0.08, 0.02, 0.22))
    # radio pouch + antenna (character left = +x)
    sbox(k, "Torso_Gear", (0.62, -0.8, 0.5), (0.32, 0.26, 0.44), 0.05)
    k.cyl("Torso_Metal", (0.66, -0.76, 0.72), (0.74, -0.7, 1.95), 0.025, segs=6)
    k.cyl("Torso_Rubber", (0.66, -0.76, 0.72), (0.67, -0.75, 0.95), 0.05, segs=8)
    # admin pouch with flag patch
    sbox(k, "Torso_Gear", (-0.2, -0.79, 0.52), (0.5, 0.14, 0.3), 0.04)
    k.box("Torso_Patch", (-0.2, -0.87, 0.53), (0.3, 0.02, 0.2))
    k.cyl("Torso_Sun", (-0.2, -0.875, 0.53), (-0.2, -0.885, 0.53), 0.065, segs=16)
    # belt with buckle and side pouches
    sbox(k, "Torso_Strap", (0, 0, -0.93), (2.1, 1.1, 0.16), 0.04)
    k.box("Torso_Metal", (0, -0.56, -0.93), (0.22, 0.04, 0.14))
    for sx in (-1, 1):
        sbox(k, "Torso_Gear", (sx * 0.92, -0.2, -0.88), (0.24, 0.34, 0.36), 0.05)
    # hydration pack / assault pack on the back
    sbox(k, "Torso_Pack", (0, 0.92, 0.1), (1.24, 0.36, 1.26), 0.12)
    sbox(k, "Torso_Pack", (0, 1.12, -0.18), (1.0, 0.16, 0.6), 0.06)
    for sx in (-0.35, 0.35):
        k.box("Torso_Strap", (sx, 1.13, 0.4), (0.08, 0.04, 0.9))
    # ---- head (centre z 1.5) ----
    sbox(k, "Head_Mask", (0, 0, 1.47), (1.06, 1.08, 1.12), 0.38)
    k.cyl("Head_Mask", (0, 0, 0.94), (0, 0, 1.08), 0.36, segs=16)
    # goggles
    sbox(k, "Head_Gear", (0, -0.54, 1.6), (0.92, 0.16, 0.34), 0.07)
    sbox(k, "Head_Lens", (-0.22, -0.62, 1.6), (0.38, 0.06, 0.26), 0.05)
    sbox(k, "Head_Lens", (0.22, -0.62, 1.6), (0.38, 0.06, 0.26), 0.05)
    k.box("Head_Strap", (0, 0.0, 1.62), (1.1, 1.1, 0.1))
    # helmet: dome
    tmp = bmesh.new()
    bmesh.ops.create_uvsphere(tmp, u_segments=24, v_segments=14, radius=0.74)
    for v in list(tmp.verts):
        if v.co.z < -0.08:
            tmp.verts.remove(v)
    for v in tmp.verts:
        v.co = Vector((v.co.x * 1.0, v.co.y * 1.08, v.co.z * 0.86 + 1.78))
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
    k.merge("Head_Helmet", tmp)
    k.cyl("Head_Helmet", (0, 0, 1.64), (0, 0, 1.74), 0.78, segs=24, r2=0.75)  # rim
    k.cyl("Head_Strap", (0, 0, 1.86), (0, 0, 1.95), 0.735, segs=24)  # band
    sbox(k, "Head_Metal", (0, -0.7, 1.95), (0.3, 0.1, 0.22), 0.04)  # NVG mount
    for sx in (-1, 1):
        k.cyl("Head_Gear", (sx * 0.56, 0, 1.46), (sx * 0.68, 0, 1.46), 0.26, segs=16)  # headset cups
        k.box("Head_Strap", (sx * 0.6, -0.05, 1.32), (0.05, 0.08, 0.6))  # chin strap
    k.box("Head_Strap", (0, -0.42, 1.03), (0.7, 0.08, 0.06))
    k.cyl("Head_Metal", (-0.62, -0.1, 1.3), (-0.5, -0.5, 1.25), 0.03, segs=6)  # boom mic
    # ---- arms (centre x +-1.5, z -1..1) ----
    for side, sx in (("RArm", -1), ("LArm", 1)):
        x = sx * 1.5
        sbox(k, side + "_Cloth", (x, 0, 0.2), (1.0, 1.0, 1.62), 0.3)
        k.cyl(side + "_Cloth", (x, 0, -0.6), (x, 0, -0.5), 0.5, segs=16)
        k.box(side + "_Patch", (x + sx * 0.51, 0, 0.55), (0.03, 0.42, 0.5))
        k.cyl(side + "_Sun", (x + sx * 0.525, 0, 0.6), (x + sx * 0.535, 0, 0.6), 0.09, segs=16)
        sbox(k, side + "_Pad", (x, 0.48, -0.15), (0.62, 0.2, 0.5), 0.08)
        sbox(k, side + "_Glove", (x, -0.02, -0.82), (0.8, 0.8, 0.42), 0.14)
        for i in range(4):
            fx = x - 0.27 + i * 0.18
            sbox(k, side + "_Glove", (fx, -0.18, -1.07), (0.15, 0.3, 0.2), 0.05)
        sbox(k, side + "_Glove", (x + sx * 0.32, -0.25, -0.92), (0.16, 0.24, 0.3), 0.05)  # thumb
        sbox(k, side + "_Pad", (x, -0.42, -0.83), (0.5, 0.06, 0.24), 0.03)  # knuckle guard
    # ---- legs (centre x +-0.5, z -3..-1) ----
    for side, sx in (("RLeg", -1), ("LLeg", 1)):
        x = sx * 0.5
        sbox(k, side + "_Cloth", (x, 0, -1.72), (1.0, 1.0, 1.5), 0.26)
        sbox(k, side + "_Cloth", (x + sx * 0.52, -0.02, -1.75), (0.18, 0.5, 0.56), 0.06)  # cargo pocket
        sbox(k, side + "_Cloth", (x + sx * 0.55, -0.02, -1.48), (0.2, 0.52, 0.12), 0.04)  # flap
        sbox(k, side + "_Pad", (x, -0.53, -2.25), (0.66, 0.24, 0.56), 0.1)
        k.box(side + "_Strap", (x, -0.02, -2.22), (1.02, 1.02, 0.08))
        sbox(k, side + "_Boot", (x, 0.02, -2.58), (0.92, 0.96, 0.62), 0.16)
        sbox(k, side + "_Boot", (x, -0.18, -2.83), (0.9, 1.3, 0.34), 0.12)
        k.box(side + "_Rubber", (x, -0.18, -2.96), (0.94, 1.34, 0.1))
        for i in range(4):
            k.box(side + "_Strap", (x, -0.49, -2.35 - i * 0.1), (0.34, 0.03, 0.03))
    # thigh holster on the right leg
    sbox(k, "RLeg_Gear", (-0.98, -0.12, -1.55), (0.14, 0.42, 0.66), 0.05)
    k.box("RLeg_Strap", (-0.5, 0, -1.4), (1.04, 1.04, 0.07))
    return k


# ------------------------------------------------------------------ props
def generator():
    k = Kit("AK_Generator", 3)
    L, Wd, H = 2.8, 1.9, 1.9
    r = 0.06
    xs, ys = (-L / 2, L / 2), (-Wd / 2, Wd / 2)
    for x in xs:
        for y in ys:
            k.cyl("Frame", (x, y, 0.1), (x, y, H), r, segs=10)
            k.sphere("Frame", (x, y, H), r * 1.05, sub=1)
    for y in ys:
        k.cyl("Frame", (xs[0], y, H), (xs[1], y, H), r, segs=10)
        k.cyl("Frame", (xs[0], y, 0.12), (xs[1], y, 0.12), r, segs=10)
    for x in xs:
        k.cyl("Frame", (x, ys[0], 0.12), (x, ys[1], 0.12), r, segs=10)
    sbox(k, "Engine", (0.35, 0, 0.75), (1.2, 1.1, 1.0), 0.12)
    for i in range(6):
        k.box("Engine", (0.35, -0.56, 0.4 + i * 0.13), (1.0, 0.04, 0.05))
    k.cyl("Engine", (0.95, 0, 0.75), (1.12, 0, 0.75), 0.35, segs=20)  # recoil starter
    k.box("Black", (1.15, 0.0, 0.75), (0.06, 0.22, 0.06))
    sbox(k, "Paint", (-0.5, 0, 0.8), (0.9, 1.2, 0.9), 0.15)  # alternator housing
    sbox(k, "Yellow", (0, 0, 1.55), (2.3, 1.3, 0.55), 0.18)  # fuel tank
    k.cyl("Black", (0.6, 0.2, 1.82), (0.6, 0.2, 1.9), 0.14, segs=16)
    k.box("Black", (-1.2, -0.6, 0.85), (0.08, 0.6, 0.7))  # control panel
    for i, z in enumerate((0.7, 0.95)):
        k.cyl("Orange", (-1.25, -0.75 + i * 0.3, z), (-1.3, -0.75 + i * 0.3, z), 0.08, segs=12)
    k.cyl("Engine", (0.6, 0.62, 1.1), (0.6, 0.62, 0.55), 0.16, segs=14)  # muffler
    k.cyl("Black", (0.6, 0.62, 1.12), (0.6, 0.8, 1.12), 0.06, segs=8)
    for x in xs:
        for y in ys:
            k.cyl("Rubber", (x, y, 0.0), (x, y, 0.1), 0.12, segs=10)
    k.col((0, 0, H / 2), (L + 0.2, Wd + 0.2, H + 0.1))
    return k


def field_desk():
    k = Kit("AK_FieldDesk", 5)
    L, Wd, Hh = 6.0, 3.0, 2.9
    sbox(k, "Frame", (0, 0, Hh), (L, Wd, 0.14), 0.04)
    for sx in (-1, 1):
        for sy in (-1, 1):
            k.cyl("Metal", (sx * (L / 2 - 0.3), sy * (Wd / 2 - 0.25), 0), (sx * (L / 2 - 0.5), sy * (Wd / 2 - 0.3), Hh - 0.07), 0.05, segs=8)
        k.cyl("Metal", (sx * (L / 2 - 0.4), -Wd / 2 + 0.28, 0.6), (sx * (L / 2 - 0.4), Wd / 2 - 0.28, 0.6), 0.035, segs=6)
    k.box("Paper", (-0.4, 0.05, Hh + 0.075), (3.4, 2.4, 0.01))  # the map sheet
    k.push(T(-0.4, 0.05, Hh + 0.09) @ Rx(-90))
    k.anchor("map", (0, 0, 0), (3.3, 0.1, 2.3))
    k.pop()
    for (x, y) in ((-2.0, -1.0), (1.2, 1.0), (-2.0, 1.0)):
        k.cyl("Black", (x, y, Hh + 0.08), (x, y, Hh + 0.12), 0.07, segs=10)  # map weights
    # field radio
    sbox(k, "Cloth", (2.1, 0.4, Hh + 0.42), (1.2, 0.8, 0.7), 0.08)
    k.box("Black", (2.1, -0.02, Hh + 0.5), (0.9, 0.04, 0.45))
    for i in range(3):
        k.cyl("Metal", (1.8 + i * 0.3, -0.04, Hh + 0.55), (1.8 + i * 0.3, -0.1, Hh + 0.55), 0.06, segs=10)
    k.cyl("Black", (2.5, 0.6, Hh + 0.77), (2.6, 0.8, Hh + 2.4), 0.025, segs=6)
    k.cyl("Black", (1.7, 0.1, Hh + 0.6), (1.4, -0.4, Hh + 0.15), 0.04, segs=6)  # handset cord
    sbox(k, "Black", (1.35, -0.5, Hh + 0.12), (0.5, 0.2, 0.12), 0.04)
    # laptop
    sbox(k, "Frame", (1.8, -0.8, Hh + 0.1), (1.0, 0.7, 0.05), 0.02)
    k.push(T(1.8, -0.45, Hh + 0.42) @ Rx(-18))
    sbox(k, "Frame", (0, 0, 0), (1.0, 0.05, 0.66), 0.02)
    k.box("Screen", (0, -0.03, 0), (0.88, 0.01, 0.54))
    k.pop()
    # camp lantern + ammo can + thermos
    k.cyl("Black", (-2.6, -0.9, Hh + 0.07), (-2.6, -0.9, Hh + 0.2), 0.2, segs=14)
    k.cyl("Lamp", (-2.6, -0.9, Hh + 0.2), (-2.6, -0.9, Hh + 0.6), 0.16, segs=14)
    k.cyl("Black", (-2.6, -0.9, Hh + 0.6), (-2.6, -0.9, Hh + 0.7), 0.2, segs=14, r2=0.1)
    k.anchor("lamp", (-2.6, -0.9, Hh + 0.4), (0.3, 0.3, 0.3))
    sbox(k, "Cloth", (-1.2, -0.95, 0.5), (1.1, 0.6, 1.0), 0.05)
    k.box("Black", (-1.2, -0.95, 1.02), (0.9, 0.1, 0.05))
    k.cyl("Metal", (0.9, 0.9, Hh + 0.07), (0.9, 0.9, Hh + 0.75), 0.13, segs=14)
    k.col((0, 0, Hh / 2), (L, Wd, Hh + 0.2))
    return k


def sandbags():
    k = Kit("AK_Sandbags", 9)
    R, span, rows = 5.0, 110.0, 3
    for r in range(rows):
        n = 9 - r
        for i in range(n):
            a = math.radians(-span / 2 + (i + 0.5 + (r % 2) * 0.5) * span / (n + (r % 2) * 0.5))
            x, y = math.sin(a) * R, -math.cos(a) * R + R
            k.push(T(x, y, 0.33 + r * 0.6) @ Rz(math.degrees(a) + k.rnd.uniform(-6, 6)) @ Ry(k.rnd.uniform(-4, 4)))
            sbox(k, "Sandbag", (0, 0, 0), (1.9, 0.95, 0.62), 0.22)
            k.pop()
    for i in range(3):
        a = math.radians(-span / 2 + (i + 0.5) * span / 3)
        k.push(T(math.sin(a) * R, -math.cos(a) * R + R, 0) @ Rz(math.degrees(a)))
        k.col((0, 0, 0.95), (2 * R * math.sin(math.radians(span / 6)) + 0.4, 1.0, 1.9))
        k.pop()
    return k


def barrier():
    k = Kit("AK_Barrier", 13)
    Lb = 5.0
    for sx in (-1, 1):
        x = sx * (Lb / 2 - 0.3)
        k.cyl("Metal", (x, -0.4, 0.05), (x, 0, 2.6), 0.05, segs=8)
        k.cyl("Metal", (x, 0.4, 0.05), (x, 0, 2.6), 0.05, segs=8)
        sbox(k, "Black", (x, 0, 0.06), (0.25, 1.3, 0.12), 0.03)
    n = 10
    for i in range(n):
        g = "Yellow" if i % 2 == 0 else "Black"
        k.push(T(-Lb / 2 + 0.25 + (i + 0.5) * (Lb - 0.5) / n, -0.25, 2.1) @ Ry(35))
        k.box(g, (0, 0, 0), ((Lb - 0.5) / n * 0.82, 0.06, 0.62))
        k.pop()
    k.box("White", (0, -0.22, 2.1), (Lb - 0.4, 0.04, 0.5))
    sbox(k, "White", (0, -0.25, 1.35), (1.8, 0.06, 0.7), 0.03)
    k.push(T(0, -0.3, 1.35))
    k.anchor("sign", (0, 0, 0), (1.7, 0.1, 0.6))
    k.pop()
    k.cyl("Red", (0, -0.25, 2.48), (0, -0.25, 2.62), 0.12, segs=12)
    k.col((0, 0, 1.3), (Lb, 0.9, 2.6))
    return k


def cone():
    k = Kit("AK_Cone", 17)
    sbox(k, "Black", (0, 0, 0.06), (1.3, 1.3, 0.12), 0.05)
    prof = [(0.5, 0.12), (0.12, 2.3)]
    k.cyl("Orange", (0, 0, 0.12), (0, 0, 2.3), 0.5, segs=24, r2=0.11)
    for (z, h) in ((0.9, 0.22), (1.5, 0.18)):
        r0 = 0.5 - (z - 0.12) / 2.18 * 0.39
        r1 = 0.5 - (z + h - 0.12) / 2.18 * 0.39
        k.cyl("White", (0, 0, z), (0, 0, z + h), r0 + 0.015, segs=24, r2=r1 + 0.015)
    k.col((0, 0, 1.15), (1.0, 1.0, 2.3))
    return k


def trash_bags():
    k = Kit("AK_TrashBags", 19)
    for i in range(6):
        x, y = k.rnd.uniform(-1.4, 1.4), k.rnd.uniform(-0.9, 0.9)
        s = k.rnd.uniform(0.85, 1.15)
        k.push(T(x, y, 0.62 * s + (0.5 if i > 3 else 0)) @ Rz(k.rnd.uniform(0, 360)) @ Ry(k.rnd.uniform(-15, 15)))
        sbox(k, "Bag", (0, 0, 0), (1.25 * s, 1.1 * s, 1.25 * s), 0.45)
        sbox(k, "Bag", (0, 0, 0.72 * s), (0.28, 0.28, 0.3), 0.1)
        k.pop()
    k.col((0, 0, 0.8), (3.6, 2.6, 1.6))
    return k


def kei_truck():
    k = Kit("AK_KeiTruck", 23)
    S = 1.5
    L, Wd = 9.7 * S, 4.2 * S
    wr, wz = 0.82 * S, 0.82 * S
    # chassis + bed
    sbox(k, "Frame", (0, 0.4 * S, 1.05 * S), (Wd - 0.3, L - 1.2 * S, 0.3 * S), 0.05)
    bed_y0, bed_y1 = -0.5 * S, L / 2 - 0.1
    sbox(k, "Paint", (0, (bed_y0 + bed_y1) / 2, 1.35 * S), (Wd, bed_y1 - bed_y0, 0.14 * S), 0.04)
    for sx in (-1, 1):
        sbox(k, "Paint", (sx * (Wd / 2 - 0.06), (bed_y0 + bed_y1) / 2, 1.75 * S), (0.1, bed_y1 - bed_y0, 0.75 * S), 0.03)
        for i in range(4):
            k.box("Metal", (sx * (Wd / 2 - 0.0), bed_y0 + 0.4 + i * (bed_y1 - bed_y0 - 0.8) / 3, 1.5 * S), (0.05, 0.16, 0.12))
    sbox(k, "Paint", (0, bed_y1 - 0.05, 1.75 * S), (Wd, 0.1, 0.75 * S), 0.03)
    sbox(k, "Frame", (0, bed_y0 + 0.08, 2.0 * S), (Wd, 0.16, 1.3 * S), 0.04)  # headboard guard
    for i in range(5):
        k.box("Frame", (-Wd / 2 + 0.3 + i * (Wd - 0.6) / 4, bed_y0 + 0.05, 2.6 * S), (0.08, 0.08, 0.6 * S))
    # cab (cab-over: front at -L/2)
    cy0, cy1 = -L / 2, bed_y0
    sbox(k, "Paint", (0, (cy0 + cy1) / 2, 1.6 * S), (Wd, cy1 - cy0, 1.3 * S), 0.18)
    k.push(T(0, cy0 + 0.75 * S, 2.75 * S) @ Rx(12))
    sbox(k, "Paint", (0, 0, 0), (Wd - 0.05, 2.0 * S, 1.2 * S), 0.18)
    k.box("Glass", (0, -1.01 * S, 0.1), (Wd - 0.5, 0.05, 0.9 * S))
    k.pop()
    sbox(k, "Paint", (0, (cy0 + cy1) / 2 + 0.2, 3.4 * S), (Wd - 0.1, cy1 - cy0 - 0.3, 0.16 * S), 0.06)
    for sx in (-1, 1):
        k.box("Glass", (sx * (Wd / 2 + 0.01), (cy0 + cy1) / 2 + 0.2, 2.75 * S), (0.05, (cy1 - cy0) * 0.62, 0.75 * S))
        k.box("Black", (sx * (Wd / 2 + 0.02), (cy0 + cy1) / 2 + 0.2, 1.65 * S), (0.03, (cy1 - cy0) * 0.7, 0.04))  # door seam
        k.box("Chrome", (sx * (Wd / 2 + 0.04), (cy0 + cy1) / 2 + 0.6, 2.1 * S), (0.05, 0.3, 0.08))  # handle
        k.cyl("Black", (sx * Wd / 2, cy0 + 0.6 * S, 2.6 * S), (sx * (Wd / 2 + 0.5 * S), cy0 + 0.5 * S, 2.7 * S), 0.04, segs=6)
        sbox(k, "Black", (sx * (Wd / 2 + 0.55 * S), cy0 + 0.5 * S, 2.7 * S), (0.1, 0.25 * S, 0.4 * S), 0.04)  # mirror
        sbox(k, "Lamp", (sx * (Wd / 2 - 0.5 * S), cy0 - 0.02, 1.35 * S), (0.55 * S, 0.1, 0.32 * S), 0.05)  # headlight
        sbox(k, "Red", (sx * (Wd / 2 - 0.35 * S), bed_y1 + 0.03, 1.5 * S), (0.4 * S, 0.08, 0.25 * S), 0.03)
    sbox(k, "Black", (0, cy0 - 0.02, 1.62 * S), (Wd - 1.8 * S, 0.08, 0.3 * S), 0.03)  # grille
    sbox(k, "Frame", (0, cy0 - 0.08, 0.85 * S), (Wd + 0.1, 0.25, 0.3 * S), 0.06)  # bumper
    sbox(k, "Frame", (0, bed_y1 + 0.1, 0.95 * S), (Wd, 0.2, 0.22 * S), 0.05)
    k.box("White", (0, cy0 - 0.06, 1.0 * S), (0.9 * S, 0.03, 0.3 * S))  # plate
    # wheels
    for wy in (cy0 + 1.35 * S, bed_y1 - 1.3 * S):
        for sx in (-1, 1):
            x0 = sx * (Wd / 2 - 0.45 * S)
            k.cyl("Tire", (x0 - 0.28 * S, wy, wz), (x0 + 0.28 * S, wy, wz), wr, segs=24)
            k.cyl("Chrome", (x0 + sx * 0.29 * S, wy, wz), (x0 + sx * 0.3 * S, wy, wz), wr * 0.55, segs=16)
            k.cyl("Black", (x0 + sx * 0.3 * S, wy, wz), (x0 + sx * 0.33 * S, wy, wz), wr * 0.2, segs=10)
            sbox(k, "Paint", (sx * (Wd / 2 - 0.2 * S), wy, wz + wr * 0.95), (0.4 * S, wr * 2.3, 0.12), 0.04)  # arch
    # seat inside
    sbox(k, "Seat", (0, (cy0 + cy1) / 2 + 0.4, 2.0 * S), (Wd - 0.8, 0.8 * S, 0.5 * S), 0.1)
    k.col((0, 0, 1.6 * S), (Wd, L, 2.6 * S))
    k.col((0, (cy0 + cy1) / 2, 2.9 * S), (Wd, cy1 - cy0, 1.2 * S))
    return k


PIECES = {"AK_Soldier": soldier, "AK_Generator": generator, "AK_FieldDesk": field_desk, "AK_Sandbags": sandbags,
          "AK_Barrier": barrier, "AK_Cone": cone, "AK_TrashBags": trash_bags, "AK_KeiTruck": kei_truck}


def run(names):
    summary = {}
    for nm in names:
        W.clear_scene()
        k = PIECES[nm]()
        objs = build_smooth_objects(k)
        tris = tri_count(objs)
        path = W.export(k, objs)
        vis = [o for o in objs if "_Mark" not in o.name]
        if nm == "AK_Soldier":
            W.preview(k, vis, dirv=(-0.6, -1.0, 0.3), dist=0.9)
            W.preview(k, vis, "_back", dirv=(0.7, 1.0, 0.4), dist=0.9)
        else:
            W.preview(k, vis)
        man = {"name": k.name, "groups": tris, "colliders": k.colliders, "anchors": k.anchors, "fbx": path}
        with open(os.path.join(W.MAN, k.name + ".json"), "w") as f:
            json.dump(man, f)
        big = max(tris.values())
        summary[nm] = {"tris": sum(tris.values()), "maxGroup": big, "groups": len(tris)}
        print("BUILT", nm, json.dumps(summary[nm]))
    return summary


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["all"]
    names = list(PIECES.keys()) if (not argv or argv[0] == "all") else argv
    run(names)
