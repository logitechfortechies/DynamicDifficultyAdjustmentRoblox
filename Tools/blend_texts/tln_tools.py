
import bpy, bmesh, math, os
from mathutils import Vector, Matrix

ROOT = r"C:\Users\ACER\Documents\TheLastNoobian\Assets"

def coll(name, parent=None):
    c = bpy.data.collections.get(name)
    if not c:
        c = bpy.data.collections.new(name)
        (parent or bpy.context.scene.collection).children.link(c)
    return c

def clear_coll(c):
    for o in list(c.objects):
        bpy.data.objects.remove(o, do_unlink=True)

def obj_from_bm(bm, name, c, smooth=False):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    if smooth:
        for p in me.polygons: p.use_smooth = True
    o = bpy.data.objects.new(name, me)
    c.objects.link(o)
    return o

def lathe(name, c, profile, segs=12, cap_bottom=True, cap_top=True, smooth=True, offset=(0, 0, 0)):
    """profile: list of (radius, z) from bottom to top. Spun around Z."""
    bm = bmesh.new()
    rings = []
    for (r, z) in profile:
        ring = []
        for i in range(segs):
            a = 2 * math.pi * i / segs
            ring.append(bm.verts.new((offset[0] + r * math.cos(a), offset[1] + r * math.sin(a), offset[2] + z)))
        rings.append(ring)
    for k in range(len(rings) - 1):
        a, b = rings[k], rings[k + 1]
        for i in range(segs):
            j = (i + 1) % segs
            bm.faces.new((a[i], a[j], b[j], b[i]))
    if cap_bottom and profile[0][0] > 1e-6:
        bm.faces.new(list(reversed(rings[0])))
    if cap_top and profile[-1][0] > 1e-6:
        bm.faces.new(rings[-1])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return obj_from_bm(bm, name, c, smooth)

def box(name, c, size, loc=(0, 0, 0), rot=(0, 0, 0), bevel=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect='EDGES')
    o = obj_from_bm(bm, name, c)
    o.location = loc
    o.rotation_euler = rot
    return o

def tris(objs):
    n = 0
    for o in objs:
        if o.type == 'MESH':
            n += sum(len(p.vertices) - 2 for p in o.data.polygons)
    return n

def export_fbx(c, filename, sub="Props"):
    folder = os.path.join(ROOT, sub)
    os.makedirs(folder, exist_ok=True)
    path = os.path.join(folder, filename)
    bpy.ops.object.select_all(action='DESELECT')
    objs = [o for o in c.all_objects if o.type == 'MESH']
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={'MESH'},
        apply_scale_options='FBX_SCALE_UNITS', axis_forward='-Z', axis_up='Y',
        mesh_smooth_type='FACE', use_mesh_modifiers=True, add_leaf_bones=False, bake_anim=False)
    return path, tris(objs)


def loft(name, c, sections, smooth=False, cap=True):
    """sections: (y, width, height, zCenter, chamfer) - chamfered rectangles in XZ, joined along Y"""
    bm = bmesh.new()
    rings = []
    for (y, w, h, zc, ch) in sections:
        hw, hh = w / 2, h / 2
        ch = min(ch, hw * 0.9, hh * 0.9)
        pts = [(-hw + ch, -hh), (hw - ch, -hh), (hw, -hh + ch), (hw, hh - ch), (hw - ch, hh), (-hw + ch, hh), (-hw, hh - ch), (-hw, -hh + ch)]
        rings.append([bm.verts.new((x, y, zc + z)) for (x, z) in pts])
    n = 8
    for k in range(len(rings) - 1):
        a, b = rings[k], rings[k + 1]
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((a[i], a[j], b[j], b[i]))
    if cap:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return obj_from_bm(bm, name, c, smooth)

def tube(name, c, profile, x=0.0, z=0.0, segs=16, cap0=True, cap1=True, smooth=True):
    """profile: (y, radius) pairs; a round tube along Y at (x, z)"""
    bm = bmesh.new()
    rings = []
    for (y, r) in profile:
        ring = []
        for i in range(segs):
            a = 2 * math.pi * i / segs
            ring.append(bm.verts.new((x + r * math.cos(a), y, z + r * math.sin(a))))
        rings.append(ring)
    for k in range(len(rings) - 1):
        a, b = rings[k], rings[k + 1]
        for i in range(segs):
            j = (i + 1) % segs
            bm.faces.new((a[i], a[j], b[j], b[i]))
    if cap0 and profile[0][1] > 1e-6: bm.faces.new(list(reversed(rings[0])))
    if cap1 and profile[-1][1] > 1e-6: bm.faces.new(rings[-1])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return obj_from_bm(bm, name, c, smooth)

def fluted(name, c, y0, y1, r, flute, x=0.0, z=0.0, n=6):
    """a revolver cylinder: n flutes cut into a round drum along Y"""
    segs = n * 4
    bm = bmesh.new()
    def ring(y, chamfer):
        out = []
        for i in range(segs):
            a = 2 * math.pi * i / segs
            k = i % 4
            rr = r - (flute if k == 2 else (flute * 0.5 if k in (1, 3) else 0)) - chamfer
            out.append(bm.verts.new((x + rr * math.cos(a), y, z + rr * math.sin(a))))
        return out
    rings = [ring(y0, 0.02), ring(y0 - 0.03, 0), ring(y1 + 0.03, 0), ring(y1, 0.02)]
    for k in range(3):
        a, b = rings[k], rings[k + 1]
        for i in range(segs):
            j = (i + 1) % segs
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return obj_from_bm(bm, name, c, smooth=True)

def marker(name, c, loc, size=0.1):
    o = box(name, c, (size, size, size), loc=loc)
    return o

def finish_gun(c, groups, filename):
    """apply transforms, merge objects into one mesh per group (name prefix -> group), export"""
    for o in c.objects:
        bpy.ops.object.select_all(action='DESELECT')
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    def group_of(n):
        best, blen = None, -1
        for g, prefixes in groups.items():
            for p in prefixes:
                if n.startswith(p) and len(p) > blen:
                    best, blen = g, len(p)
        return best or n
    buckets = {}
    for o in list(c.objects):
        buckets.setdefault(group_of(o.name), []).append(o)
    for g, objs in buckets.items():
        bpy.ops.object.select_all(action='DESELECT')
        for o in objs: o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        if len(objs) > 1: bpy.ops.object.join()
        o = bpy.context.view_layer.objects.active
        o.name = c.name + "_" + g
        o.data.name = o.name
    return export_fbx(c, filename, sub="Weapons")


# ---------- gun helpers v2 ----------
def loftz(name, c, sections, smooth=False, cap=True):
    """sections: (z, width X, depth Y, yCenter, chamfer) - chamfered rectangles in XY, joined along Z (grips, magazines)"""
    bm = bmesh.new()
    rings = []
    for (z, w, d, yc, ch) in sections:
        hw, hd = w / 2, d / 2
        ch = min(ch, hw * 0.9, hd * 0.9)
        pts = [(-hw + ch, -hd), (hw - ch, -hd), (hw, -hd + ch), (hw, hd - ch), (hw - ch, hd), (-hw + ch, hd), (-hw, hd - ch), (-hw, -hd + ch)]
        rings.append([bm.verts.new((x, yc + y, z)) for (x, y) in pts])
    for k in range(len(rings) - 1):
        a, b = rings[k], rings[k + 1]
        for i in range(8):
            j = (i + 1) % 8
            bm.faces.new((a[i], a[j], b[j], b[i]))
    if cap:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return obj_from_bm(bm, name, c, smooth)

def cyl(name, c, r, depth, loc=(0, 0, 0), axis="Z", segs=12, smooth=True):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r, radius2=r, depth=depth)
    o = obj_from_bm(bm, name, c, smooth)
    for p in o.data.polygons:
        if len(p.vertices) > 4: p.use_smooth = False
    o.location = loc
    o.rotation_euler = {"X": (0, math.pi / 2, 0), "Y": (math.pi / 2, 0, 0), "Z": (0, 0, 0)}[axis]
    return o

def sphere(name, c, r, loc=(0, 0, 0), segs=10):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=max(4, segs // 2 + 1), radius=r)
    o = obj_from_bm(bm, name, c, True)
    o.location = loc
    return o

def arc(name, c, cy, cz, ry, rz, a0, a1, thick, width, segs=10):
    """elliptical band in the YZ plane around (cy, cz); angles in degrees, 180 = front (-Y), 270 = bottom, 360 = rear"""
    bm = bmesh.new()
    hw = width / 2
    rows = []
    for i in range(segs + 1):
        a = math.radians(a0 + (a1 - a0) * i / segs)
        ca, sa = math.cos(a), math.sin(a)
        ri = (cy + ry * ca, cz + rz * sa)
        ro = (cy + (ry + thick) * ca, cz + (rz + thick) * sa)
        rows.append([bm.verts.new((-hw, ri[0], ri[1])), bm.verts.new((hw, ri[0], ri[1])), bm.verts.new((hw, ro[0], ro[1])), bm.verts.new((-hw, ro[0], ro[1]))])
    for k in range(segs):
        a, b = rows[k], rows[k + 1]
        for i in range(4):
            j = (i + 1) % 4
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(list(reversed(rows[0])))
    bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return obj_from_bm(bm, name, c, False)

def ribs(prefix, c, y0, y1, n, size, z, x=0.0):
    """n small boxes evenly spaced between y0 and y1 (serrations, rail slots, grip ribs)"""
    out = []
    for i in range(n):
        y = y0 + (y1 - y0) * (i / max(1, n - 1))
        out.append(box(f"{prefix}{i}", c, size, loc=(x, y, z)))
    return out

def show_only(c):
    """isolate one collection in the viewport for a look"""
    for lc in bpy.context.view_layer.layer_collection.children:
        for sub in [lc] + list(lc.children):
            if sub.collection.name in ("TLN_Weapons", "TLN_Props"): sub.hide_viewport = False
    for lc in bpy.context.view_layer.layer_collection.children:
        for sub in lc.children:
            sub.hide_viewport = (sub.collection != c)


def look(name, axis='LEFT'):
    c = bpy.data.collections[name]
    show_only(c)
    win = bpy.context.window_manager.windows[0]
    area = next(a for a in win.screen.areas if a.type == 'VIEW_3D')
    region = next(r for r in area.regions if r.type == 'WINDOW')
    sp = area.spaces.active
    sp.shading.type = 'SOLID'
    sp.shading.color_type = 'RANDOM'
    sp.overlay.show_overlays = False
    bpy.ops.object.select_all(action='DESELECT')
    for o in c.objects: o.select_set(True)
    with bpy.context.temp_override(window=win, area=area, region=region):
        bpy.ops.view3d.view_axis(type=axis)
        bpy.ops.view3d.view_selected()
    bpy.ops.object.select_all(action='DESELECT')


# ---------- anomaly (body) helpers ----------
import random

def ellz(name, c, sections, segs=12, cap0=True, cap1=True, smooth=True, jitter=0.0, ragged0=0.0, ragged1=0.0, seed=1):
    """sections: (z, rx, ry, cx, cy) - ellipses in XY joined along Z. jitter: organic radius noise.
    ragged0/1: jagged hem amplitude on the first/last ring (cloth)."""
    rnd = random.Random(seed)
    bm = bmesh.new()
    rings = []
    last = len(sections) - 1
    for k, (z, rx, ry, cx, cy) in enumerate(sections):
        ring = []
        for i in range(segs):
            a = 2 * math.pi * i / segs
            j = 1.0 + (rnd.uniform(-jitter, jitter) if jitter else 0.0)
            zz = z
            if k == 0 and ragged0: zz += rnd.uniform(0, ragged0) * (1 if i % 2 else 0.35)
            if k == last and ragged1: zz -= rnd.uniform(0, ragged1) * (1 if i % 2 else 0.35)
            ring.append(bm.verts.new((cx + rx * j * math.cos(a), cy + ry * j * math.sin(a), zz)))
        rings.append(ring)
    for k in range(len(rings) - 1):
        a, b = rings[k], rings[k + 1]
        for i in range(segs):
            j = (i + 1) % segs
            bm.faces.new((a[i], a[j], b[j], b[i]))
    if cap0: bm.faces.new(list(reversed(rings[0])))
    if cap1: bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return obj_from_bm(bm, name, c, smooth)

def shell(name, c, sections, grow=0.05, **kw):
    """a cloth layer: the same loft, grown outward"""
    return ellz(name, c, [(z, rx + grow, ry + grow, cx, cy) for (z, rx, ry, cx, cy) in sections], **kw)

def blob(name, c, r, loc, scale=(1, 1, 1), noise=0.0, segs=10, seed=1):
    rnd = random.Random(seed)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=max(4, segs // 2 + 1), radius=r)
    for v in bm.verts:
        f = 1.0 + (rnd.uniform(-noise, noise) if noise else 0.0)
        v.co = Vector((v.co.x * scale[0] * f, v.co.y * scale[1] * f, v.co.z * scale[2] * f))
    o = obj_from_bm(bm, name, c, True)
    o.location = loc
    return o

def deform(o, fn):
    """per-vertex displacement in object space: fn(Vector) -> Vector"""
    for v in o.data.vertices:
        v.co = fn(v.co.copy())
    o.data.update()
    return o

def claw(name, c, base, direction, length=0.22, r=0.035):
    """a tapered finger/claw from base along direction"""
    d = Vector(direction).normalized()
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=True, segments=6, radius1=r, radius2=0.004, depth=length)
    o = obj_from_bm(bm, name, c, True)
    o.rotation_mode = 'QUATERNION'
    o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d)
    o.location = Vector(base) + d * (length / 2)
    return o

def finish_auto(c, filename, sub="Props", tokens=2):
    """apply transforms and merge objects by their first `tokens` name tokens (Limb_Mat), then export"""
    for o in c.objects:
        bpy.ops.object.select_all(action='DESELECT')
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    buckets = {}
    for o in list(c.objects):
        key = "_".join(o.name.split("_")[:tokens])
        buckets.setdefault(key, []).append(o)
    for key, objs in buckets.items():
        bpy.ops.object.select_all(action='DESELECT')
        for o in objs: o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        if len(objs) > 1: bpy.ops.object.join()
        o = bpy.context.view_layer.objects.active
        o.name = c.name + "_" + key
        o.data.name = o.name
    return export_fbx(c, filename, sub=sub)

# R6 limb centres in Blender body space (Roblox (x,y,z) -> Blender (-x, z, y); character faces -Y, its right is -X)
R6 = {"Torso": (0, 0, 0), "Head": (0, 0, 1.5), "RArm": (-1.5, 0, 0), "LArm": (1.5, 0, 0), "RLeg": (-0.5, 0, -2), "LLeg": (0.5, 0, -2)}
