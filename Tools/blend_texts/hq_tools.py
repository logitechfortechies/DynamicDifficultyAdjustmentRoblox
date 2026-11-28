
# hq_tools - high-detail weapon / gear modelling and PBR baking (Nov 11 2026)
# Conventions (same as tln_tools): muzzle / blade toward -Y, up +Z, the
# character's right is -X. Side-view outlines are lists of (y, z) points,
# optionally (y, z, r) to round that corner. The origin is the grip (Handle).
import bpy, bmesh, math, os
from mathutils import Vector
T = {}
exec(bpy.data.texts["tln_tools"].as_string(), T)
coll, clear_coll, marker, export_fbx, show_only, look = T["coll"], T["clear_coll"], T["marker"], T["export_fbx"], T["show_only"], T["look"]
R = math.radians
ASSETS = r"C:\Users\ACER\Documents\TheLastNoobian\Assets"

def _new(name, c, bm, mat=None, bev=0.004, smooth=True):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); c.objects.link(o)
    for p in me.polygons: p.use_smooth = smooth
    o["bev"] = bev
    if mat: o.data.materials.append(M(mat) if isinstance(mat, str) else mat)
    return o

def rpoly(pts, n=6):
    out = []; m = len(pts)
    for i in range(m):
        p = pts[i]; r = p[2] if len(p) > 2 else 0
        P = Vector(p[:2]); A = Vector(pts[i - 1][:2]); B = Vector(pts[(i + 1) % m][:2])
        d1, d2 = A - P, B - P
        l1, l2 = d1.length, d2.length
        if r <= 0 or l1 < 1e-6 or l2 < 1e-6: out.append((P.x, P.y)); continue
        d1.normalize(); d2.normalize()
        ang = d1.angle(d2)
        if ang < 1e-3 or abs(ang - math.pi) < 1e-3: out.append((P.x, P.y)); continue
        t = min(r / math.tan(ang / 2), l1 * 0.49, l2 * 0.49)
        s, e = P + d1 * t, P + d2 * t
        for k in range(n + 1):
            u = k / n
            q = s * (1 - u) ** 2 + P * (2 * u * (1 - u)) + e * u ** 2
            out.append((q.x, q.y))
    return out

def circle(cy, cz, r, n=32, a0=0.0, a1=360.0):
    full = abs(a1 - a0) >= 360
    k = n if full else n + 1
    return [(cy + r * math.cos(R(a0 + (a1 - a0) * i / n)), cz + r * math.sin(R(a0 + (a1 - a0) * i / n))) for i in range(k)]

def _extrude(bm, a, b):
    n = len(a)
    bm.faces.new(a); bm.faces.new(list(reversed(b)))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((a[i], b[i], b[j], a[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4], ngon_method='EAR_CLIP')

def prism(name, c, pts, w, x=0.0, mat=None, bev=0.004):
    """side outline (y, z) extruded along X, width w, centred on x"""
    bm = bmesh.new(); hw = w / 2
    a = [bm.verts.new((x + hw, y, z)) for (y, z) in pts]
    b = [bm.verts.new((x - hw, y, z)) for (y, z) in pts]
    _extrude(bm, a, b)
    return _new(name, c, bm, mat, bev)

def prism_y(name, c, pts, y0, y1, mat=None, bev=0.004):
    """front outline (x, z) extruded along Y from y0 to y1"""
    bm = bmesh.new()
    a = [bm.verts.new((x, y0, z)) for (x, z) in pts]
    b = [bm.verts.new((x, y1, z)) for (x, z) in pts]
    _extrude(bm, a, b)
    return _new(name, c, bm, mat, bev)

def prism_z(name, c, pts, z0, z1, mat=None, bev=0.004):
    """plan outline (x, y) extruded along Z"""
    bm = bmesh.new()
    a = [bm.verts.new((x, y, z0)) for (x, y) in pts]
    b = [bm.verts.new((x, y, z1)) for (x, y) in pts]
    _extrude(bm, a, b)
    return _new(name, c, bm, mat, bev)

def box(name, c, size, loc, mat=None, bev=0.004, rot=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts: v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    o = _new(name, c, bm, mat, bev)
    o.location = loc; o.rotation_euler = rot
    return o

def lathe(name, c, prof, segs=32, x=0.0, z=0.0, axis="Y", mat=None, bev=0.003):
    """solid of revolution. prof = [(t, r), ...] along the axis; r may be 0 at the ends"""
    bm = bmesh.new(); rings = []
    def P(t, r, a):
        ca, sa = math.cos(a) * r, math.sin(a) * r
        if axis == "Y": return (x + ca, t, z + sa)
        if axis == "X": return (t, x + ca, z + sa)   # here x = y offset
        return (x + ca, z + sa, t)                   # Z axis: z = y offset
    for (t, r) in prof:
        if r <= 1e-6: rings.append([bm.verts.new(P(t, 0, 0))])
        else: rings.append([bm.verts.new(P(t, r, 2 * math.pi * i / segs)) for i in range(segs)])
    for k in range(len(rings) - 1):
        A, B = rings[k], rings[k + 1]
        for i in range(segs):
            j = (i + 1) % segs
            if len(A) == 1 and len(B) == 1: continue
            if len(A) == 1: bm.faces.new((A[0], B[j], B[i]))
            elif len(B) == 1: bm.faces.new((A[i], A[j], B[0]))
            else: bm.faces.new((A[i], A[j], B[j], B[i]))
    if len(rings[0]) > 1: bm.faces.new(list(reversed(rings[0])))
    if len(rings[-1]) > 1: bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return _new(name, c, bm, mat, bev)

def revolve(name, c, loop, segs=32, x=0.0, z=0.0, axis="Y", mat=None, bev=0.003):
    """closed (t, r) loop with r > 0 swept around the axis: tubes, rings, bored barrels"""
    bm = bmesh.new(); rings = []
    for (t, r) in loop:
        ring = []
        for i in range(segs):
            a = 2 * math.pi * i / segs
            ca, sa = math.cos(a) * r, math.sin(a) * r
            ring.append(bm.verts.new((x + ca, t, z + sa) if axis == "Y" else ((t, x + ca, z + sa) if axis == "X" else (x + ca, z + sa, t))))
        rings.append(ring)
    m = len(rings)
    for k in range(m):
        A, B = rings[k], rings[(k + 1) % m]
        for i in range(segs):
            j = (i + 1) % segs
            bm.faces.new((A[i], A[j], B[j], B[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return _new(name, c, bm, mat, bev)

def cylx(name, c, r, w, y, z, x=0.0, segs=24, mat=None, bev=0.003):
    return lathe(name, c, [(x - w / 2, r), (x + w / 2, r)], segs, x=y, z=z, axis="X", mat=mat, bev=bev)

def loft_rings(name, c, rings, mat=None, bev=0.004, cap=True):
    """rings: lists of (x, y, z) with the same point count, bridged in order"""
    bm = bmesh.new()
    vr = [[bm.verts.new(p) for p in ring] for ring in rings]
    n = len(vr[0])
    for k in range(len(vr) - 1):
        A, B = vr[k], vr[k + 1]
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((A[i], A[j], B[j], B[i]))
    if cap:
        bm.faces.new(list(reversed(vr[0]))); bm.faces.new(vr[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4], ngon_method='EAR_CLIP')
    return _new(name, c, bm, mat, bev)

def loft_plan(name, c, sections, n=6, mat=None, bev=0.004):
    """grips, magazines, stocks: plan-view rounded rectangles stacked along Z.
    section = (z, y_front, y_rear, half_width, r_front, r_rear)"""
    rings = []
    for (z, yf, yr, hw, rf, rr) in sections:
        out = rpoly([(-hw, yf, rf), (hw, yf, rf), (hw, yr, rr), (-hw, yr, rr)], n)
        rings.append([(px, py, z) for (px, py) in out])
    return loft_rings(name, c, rings, mat, bev)

def _apply(o, m):
    _select([o])
    with bpy.context.temp_override(active_object=o, object=o, selected_objects=[o], selected_editable_objects=[o]):
        bpy.ops.object.modifier_apply(modifier=m.name)

def boolean(a, b, op='DIFFERENCE', keep=False):
    m = a.modifiers.new("bool", 'BOOLEAN'); m.operation = op; m.object = b; m.solver = 'EXACT'
    _apply(a, m)
    if not keep: bpy.data.objects.remove(b, do_unlink=True)
    return a
def cut(a, b, keep=False): return boolean(a, b, 'DIFFERENCE', keep)
def both(a, b): return boolean(a, b, 'INTERSECT')
def fuse(a, b): return boolean(a, b, 'UNION')

def _select(objs, active=None):
    bpy.context.view_layer.update()
    for s in list(bpy.context.view_layer.objects):
        if s.select_get(): s.select_set(False)
    for o in objs: o.hide_set(False); o.select_set(True)
    bpy.context.view_layer.objects.active = active or objs[0]

def join(objs, name=None):
    objs = list(objs)
    _select(objs)
    if len(objs) > 1:
        with bpy.context.temp_override(active_object=objs[0], object=objs[0], selected_objects=objs, selected_editable_objects=objs):
            bpy.ops.object.join()
    o = objs[0]
    if name: o.name = name; o.data.name = name
    return o

def _clean(o):
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
    bmesh.ops.dissolve_limit(bm, angle_limit=R(0.6), verts=bm.verts[:], edges=bm.edges[:])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(o.data); bm.free()
    for p in o.data.polygons: p.use_smooth = True

def bevel_obj(o, angle=32, segs=2):
    _clean(o)
    w = o.get("bev", 0.004)
    if w and w > 0:
        m = o.modifiers.new("bev", 'BEVEL'); m.width = w; m.segments = int(o.get("bevsegs", segs))
        m.limit_method = 'ANGLE'; m.angle_limit = R(angle); m.harden_normals = True
        _apply(o, m)

def shade(o):
    bm = bmesh.new(); bm.from_mesh(o.data)
    for e in bm.edges:
        e.smooth = not (len(e.link_faces) == 2 and e.calc_face_angle(0) > R(58))
    bm.to_mesh(o.data); bm.free()
    m = o.modifiers.new("tri", 'TRIANGULATE'); _apply(o, m)
    m = o.modifiers.new("wn", 'WEIGHTED_NORMAL'); m.keep_sharp = True; m.weight = 70
    _apply(o, m)

def tris(objs): return sum(len(p.vertices) - 2 for o in objs for p in o.data.polygons)

# ---------------------------------------------------------------- materials
_MATS = {}
KINDS = {
    # base colour, wear colour, metallic, roughness
    "blued":     dict(base=(0.030, 0.033, 0.042), wear=(0.42, 0.43, 0.45), metal=1, rough=0.36, scratch=0.5),
    "parker":    dict(base=(0.055, 0.058, 0.060), wear=(0.30, 0.31, 0.32), metal=1, rough=0.62, scratch=0.25, patch=0.4),
    "anodized":  dict(base=(0.026, 0.027, 0.030), wear=(0.20, 0.205, 0.215), metal=0, rough=0.55, scratch=0.18, edge=0.75, patch=0.15),
    "steel":     dict(base=(0.38, 0.39, 0.41), wear=(0.70, 0.71, 0.73), metal=1, rough=0.32, scratch=0.7),
    "stainless": dict(base=(0.60, 0.61, 0.63), wear=(0.82, 0.83, 0.85), metal=1, rough=0.28, scratch=1.0),
    "brass":     dict(base=(0.78, 0.55, 0.22), wear=(0.95, 0.80, 0.50), metal=1, rough=0.30, scratch=0.4),
    "copper":    dict(base=(0.72, 0.36, 0.22), wear=(0.90, 0.60, 0.45), metal=1, rough=0.32, scratch=0.3),
    "gold":      dict(base=(0.83, 0.60, 0.20), wear=(1.0, 0.86, 0.55), metal=1, rough=0.25, scratch=0.3),
    "bakelite":  dict(base=(0.20, 0.050, 0.028), wear=(0.34, 0.12, 0.07), metal=0, rough=0.42, mottle=0.6, edge=0.4),
    "polymer":   dict(base=(0.020, 0.020, 0.022), wear=(0.09, 0.09, 0.095), metal=0, rough=0.62, stipple=0.6, edge=0.5),
    "polymer_tan": dict(base=(0.17, 0.125, 0.075), wear=(0.27, 0.215, 0.15), metal=0, rough=0.62, stipple=0.6, edge=0.45, patch=0.4),
    "polymer_od": dict(base=(0.085, 0.10, 0.060), wear=(0.20, 0.22, 0.15), metal=0, rough=0.62, stipple=0.6, edge=0.5),
    "polymer_mag": dict(base=(0.020, 0.020, 0.022), wear=(0.085, 0.085, 0.09), metal=0, rough=0.52, stipple=0.12, edge=0.45, patch=0.3),
    "rubber":    dict(base=(0.012, 0.012, 0.013), wear=(0.05, 0.05, 0.05), metal=0, rough=0.86, stipple=0.3, edge=0.3),
    "walnut":    dict(base=(0.17, 0.075, 0.032), wear=(0.36, 0.21, 0.11), metal=0, rough=0.48, grain=1.0, edge=0.5),
    "wood_pale": dict(base=(0.42, 0.26, 0.12), wear=(0.60, 0.44, 0.26), metal=0, rough=0.55, grain=1.0, edge=0.5),
    "dark":      dict(base=(0.004, 0.004, 0.005), wear=(0.02, 0.02, 0.02), metal=0, rough=0.75, edge=0.0),
    "paint_white": dict(base=(0.80, 0.80, 0.76), wear=(0.5, 0.5, 0.5), metal=0, rough=0.5, edge=0.3),
    "paint_red": dict(base=(0.55, 0.03, 0.02), wear=(0.30, 0.30, 0.31), metal=0, rough=0.45, edge=1.0, scratch=0.6),
    "paint_red_worn": dict(base=(0.27, 0.022, 0.016), wear=(0.26, 0.26, 0.27), metal=0, rough=0.55, edge=1.0, scratch=0.8, patch=1.6),
    "paint_od":  dict(base=(0.10, 0.12, 0.065), wear=(0.32, 0.33, 0.34), metal=0, rough=0.55, edge=1.0, scratch=0.6),
    "paint_yellow": dict(base=(0.75, 0.50, 0.03), wear=(0.30, 0.30, 0.31), metal=0, rough=0.5, edge=1.0, scratch=0.6),
    "fabric":    dict(base=(0.10, 0.11, 0.08), wear=(0.2, 0.21, 0.17), metal=0, rough=0.9, weave=1.0, edge=0.2),
    "fabric_black": dict(base=(0.018, 0.018, 0.02), wear=(0.07, 0.07, 0.07), metal=0, rough=0.9, weave=1.0, edge=0.2),
    "leather":   dict(base=(0.09, 0.04, 0.02), wear=(0.25, 0.14, 0.08), metal=0, rough=0.6, stipple=0.4, mottle=0.4, edge=0.7),
    "glass_dark": dict(base=(0.01, 0.015, 0.02), wear=(0.05, 0.05, 0.05), metal=0, rough=0.08, edge=0.0),
    "plastic_white": dict(base=(0.70, 0.70, 0.68), wear=(0.5, 0.5, 0.5), metal=0, rough=0.4, edge=0.3),
    "plastic_red": dict(base=(0.50, 0.02, 0.02), wear=(0.7, 0.3, 0.3), metal=0, rough=0.4, edge=0.3),
    "plastic_green": dict(base=(0.03, 0.22, 0.06), wear=(0.2, 0.5, 0.25), metal=0, rough=0.4, edge=0.3),
}

def M(kind, checker=0.0, ribs=0.0):
    key = "HQ_%s_%g_%g" % (kind, checker, ribs)
    if key in _MATS and _MATS[key].name in bpy.data.materials: return _MATS[key]
    old = bpy.data.materials.get(key)
    if old: bpy.data.materials.remove(old)
    k = dict(base=(0.5, 0.5, 0.5), wear=(0.8, 0.8, 0.8), metal=0, rough=0.5, scratch=0.0, mottle=0.0, stipple=0.0, grain=0.0, weave=0.0, edge=1.0, patch=1.0)
    k.update(KINDS[kind])
    m = bpy.data.materials.new(key); m.use_nodes = True
    nt = m.node_tree; N, L = nt.nodes, nt.links
    bsdf = next(n for n in N if n.type == 'BSDF_PRINCIPLED')
    tc = N.new("ShaderNodeTexCoord")
    def val(v):
        n = N.new("ShaderNodeValue"); n.outputs[0].default_value = v; return n.outputs[0]
    def col(c):
        n = N.new("ShaderNodeRGB"); n.outputs[0].default_value = (c[0], c[1], c[2], 1); return n.outputs[0]
    def mth(op, a, b=None, clamp=False):
        n = N.new("ShaderNodeMath"); n.operation = op; n.use_clamp = clamp
        for i, s in enumerate((a, b)):
            if s is None: continue
            if isinstance(s, (int, float)): n.inputs[i].default_value = s
            else: L.new(s, n.inputs[i])
        return n.outputs[0]
    def mapped(scale):
        mp = N.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = scale
        L.new(tc.outputs["Object"], mp.inputs["Vector"]); return mp.outputs["Vector"]
    def noise(scale, detail=6.0, rough=0.6, sc=(1, 1, 1)):
        n = N.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = detail; n.inputs["Roughness"].default_value = rough
        L.new(mapped(sc), n.inputs["Vector"]); return n.outputs[0]
    def ramp(x, lo, hi):
        n = N.new("ShaderNodeMapRange"); n.inputs["From Min"].default_value = lo; n.inputs["From Max"].default_value = hi
        L.new(x, n.inputs["Value"]); return n.outputs[0]
    def mix(f, a, b):
        n = N.new("ShaderNodeMix"); n.data_type = 'RGBA'
        if isinstance(f, (int, float)): n.inputs[0].default_value = f
        else: L.new(f, n.inputs[0])
        L.new(a, n.inputs[6]); L.new(b, n.inputs[7]); return n.outputs[2]
    # edge wear: where the rounded-corner normal leaves the surface normal
    bv = N.new("ShaderNodeBevel"); bv.samples = 6; bv.inputs["Radius"].default_value = 0.012
    geo = N.new("ShaderNodeNewGeometry")
    dot = N.new("ShaderNodeVectorMath"); dot.operation = 'DOT_PRODUCT'
    L.new(bv.outputs[0], dot.inputs[0]); L.new(geo.outputs["Normal"], dot.inputs[1])
    edge = ramp(mth('SUBTRACT', 1.0, dot.outputs["Value"]), 0.015, 0.22)
    big = noise(9.0, 4.0, 0.65)
    fine = noise(120.0, 5.0, 0.6)
    breakup = ramp(big, 0.36, 0.62)
    mask = mth('MULTIPLY', mth('MULTIPLY', edge, mth('ADD', mth('MULTIPLY', breakup, 0.75), 0.25)), k["edge"], clamp=True)
    # rubbed patches away from edges (holster wear)
    patch = mth('MULTIPLY', ramp(noise(5.0, 3.0, 0.7), 0.60, 0.74), 0.35 * k["edge"] * k["patch"])
    mask = mth('MAXIMUM', mask, patch)
    base = col(k["base"])
    if k["mottle"] > 0:
        base = mix(mth('MULTIPLY', ramp(noise(14.0, 5.0, 0.7), 0.35, 0.7), k["mottle"]), base, col(tuple(c * 0.45 for c in k["base"])))
    height = mth('MULTIPLY', fine, 0.25)
    if k["grain"] > 0:
        g = noise(7.0, 6.0, 0.7, sc=(26, 1.6, 26))
        base = mix(ramp(g, 0.35, 0.68), base, col(tuple(c * 0.38 for c in k["base"])))
        height = mth('ADD', height, mth('MULTIPLY', g, 0.9))
    if k["scratch"] > 0:
        s1 = ramp(noise(34.0, 2.0, 0.5, sc=(1, 0.045, 1)), 0.66, 0.72)
        s2 = ramp(noise(30.0, 2.0, 0.5, sc=(0.05, 1, 1.4)), 0.68, 0.73)
        sc_ = mth('MULTIPLY', mth('MAXIMUM', s1, s2), k["scratch"])
        mask = mth('MAXIMUM', mask, mth('MULTIPLY', sc_, 0.55))
        height = mth('SUBTRACT', height, mth('MULTIPLY', sc_, 0.5))
    if k["stipple"] > 0:
        vor = N.new("ShaderNodeTexVoronoi"); vor.inputs["Scale"].default_value = 260.0
        L.new(tc.outputs["Object"], vor.inputs["Vector"])
        height = mth('ADD', height, mth('MULTIPLY', vor.outputs["Distance"], 1.6 * k["stipple"]))
    if k["weave"] > 0:
        sep = N.new("ShaderNodeSeparateXYZ"); L.new(tc.outputs["UV"], sep.inputs[0])
        wu = mth('SINE', mth('MULTIPLY', sep.outputs[0], 900.0)); wv = mth('SINE', mth('MULTIPLY', sep.outputs[1], 900.0))
        height = mth('ADD', height, mth('MULTIPLY', mth('MULTIPLY', wu, wv), 0.7 * k["weave"]))
    if checker > 0 or ribs > 0:
        sep = N.new("ShaderNodeSeparateXYZ"); L.new(tc.outputs["Object"], sep.inputs[0])
        y, z = sep.outputs[1], sep.outputs[2]
        if checker > 0:   # diamond checkering in the side (Y, Z) plane
            a = mth('ABSOLUTE', mth('SUBTRACT', mth('FRACT', mth('MULTIPLY', mth('ADD', y, z), checker)), 0.5))
            b = mth('ABSOLUTE', mth('SUBTRACT', mth('FRACT', mth('MULTIPLY', mth('SUBTRACT', y, z), checker)), 0.5))
            height = mth('ADD', height, mth('MULTIPLY', mth('MINIMUM', a, b), 7.0))
        if ribs > 0:      # fine ribs across the length (Y)
            a = mth('ABSOLUTE', mth('SUBTRACT', mth('FRACT', mth('MULTIPLY', y, ribs)), 0.5))
            height = mth('ADD', height, mth('MULTIPLY', a, 5.0))
    colr = mix(mask, base, col(k["wear"]))
    colr = mix(mth('MULTIPLY', mth('SUBTRACT', big, 0.5), 0.5, clamp=True), colr, col(tuple(c * 0.55 for c in k["base"])))
    rough = mth('ADD', k["rough"], mth('MULTIPLY', mth('SUBTRACT', fine, 0.5), 0.22))
    rough = mth('ADD', rough, mth('MULTIPLY', mth('SUBTRACT', big, 0.5), 0.18))
    rough = mth('SUBTRACT', rough, mth('MULTIPLY', mask, 0.12 if k["metal"] else -0.10), clamp=True)
    bump = N.new("ShaderNodeBump"); bump.inputs["Strength"].default_value = 0.55; bump.inputs["Distance"].default_value = 0.004
    L.new(height, bump.inputs["Height"])
    L.new(colr, bsdf.inputs["Base Color"]); L.new(rough, bsdf.inputs["Roughness"])
    L.new(val(float(k["metal"])), bsdf.inputs["Metallic"]); L.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    _MATS[key] = m
    return m

# ---------------------------------------------------------------- finish + bake
def finish_hq(c, groups, filename, sub="Weapons", size=2048, bake=True):
    """bevel every piece, merge pieces into one mesh per group (name prefix ->
    group), unwrap all groups into one atlas, bake colour / roughness / metal /
    normal PNGs to Assets\\<sub>\\tex, export the FBX. Returns a summary."""
    show_only(c)
    for o in list(c.objects):
        _select([o])
        with bpy.context.temp_override(active_object=o, object=o, selected_objects=[o], selected_editable_objects=[o]):
            bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        if o.name not in ("Handle", "End"): bevel_obj(o)
    def group_of(n):
        best, blen = None, -1
        for g, prefixes in groups.items():
            for p in prefixes:
                if n.startswith(p) and len(p) > blen: best, blen = g, len(p)
        return best or n
    buckets = {}
    for o in list(c.objects): buckets.setdefault(group_of(o.name), []).append(o)
    vis = []
    for g, objs in buckets.items():
        o = join(objs, c.name + "_" + g)
        if g not in ("Handle", "End"):
            shade(o); vis.append(o)
    info = {"groups": {o.name: tris([o]) for o in vis}, "tris": tris(vis)}
    # one atlas for the whole model
    _select(vis)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=R(66), island_margin=0.0025, area_weight=0.0)
    bpy.ops.uv.select_all(action='SELECT')
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(margin=0.0025)
    bpy.ops.object.mode_set(mode='OBJECT')
    if bake: info["tex"] = bake_set(vis, c.name, size, sub)
    # one material per model for the export: the baked maps (also the preview)
    if bake:
        bm_ = baked_material(c.name, info["tex"])
        for o in vis:
            o.data.materials.clear(); o.data.materials.append(bm_)
    info["fbx"] = export_fbx(c, filename, sub=sub)
    return info

def bake_set(objs, name, size=2048, sub="Weapons"):
    import numpy as np
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    try:
        prefs = bpy.context.preferences.addons['cycles'].preferences
        prefs.compute_device_type = 'OPTIX'; prefs.get_devices()
        for d in prefs.devices: d.use = (d.type == 'OPTIX')
        sc.cycles.device = 'GPU'
    except Exception: pass
    sc.cycles.samples = 16
    sc.render.bake.margin = 12
    mats = []
    for o in objs:
        for m in o.data.materials:
            if m and m not in mats: mats.append(m)
    folder = os.path.join(ASSETS, sub, "tex"); os.makedirs(folder, exist_ok=True)
    _select(objs)
    def target(img):
        for m in mats:
            N = m.node_tree.nodes
            n = N.get("BAKE") or N.new("ShaderNodeTexImage"); n.name = "BAKE"
            n.image = img; N.active = n
    def emit(socket):
        saved = []
        for m in mats:
            N, L = m.node_tree.nodes, m.node_tree.links
            bsdf = next(n for n in N if n.type == 'BSDF_PRINCIPLED'); out = next(n for n in N if n.type == 'OUTPUT_MATERIAL' and n.is_active_output)
            e = N.new("ShaderNodeEmission"); inp = bsdf.inputs[socket]
            if inp.is_linked: L.new(inp.links[0].from_socket, e.inputs["Color"])
            else:
                v = inp.default_value
                e.inputs["Color"].default_value = (v[0], v[1], v[2], 1) if hasattr(v, "__len__") else (v, v, v, 1)
            L.new(e.outputs[0], out.inputs["Surface"]); saved.append((m, e, bsdf, out))
        return saved
    def restore(saved):
        for (m, e, bsdf, out) in saved:
            m.node_tree.links.new(bsdf.outputs[0], out.inputs["Surface"]); m.node_tree.nodes.remove(e)
    paths = {}; images = {}
    for key, socket, space in (("color", "Base Color", "sRGB"), ("rough", "Roughness", "Non-Color"), ("metal", "Metallic", "Non-Color"), ("normal", None, "Non-Color"), ("ao", "AO", "Non-Color")):
        iname = "%s_%s" % (name, key)
        old = bpy.data.images.get(iname)
        if old: bpy.data.images.remove(old)
        img = bpy.data.images.new(iname, size, size, alpha=False)
        img.colorspace_settings.name = space
        target(img); images[key] = img
        if key == "normal": bpy.ops.object.bake(type='NORMAL', use_clear=True)
        elif key == "ao":
            sc.cycles.samples = 48
            bpy.ops.object.bake(type='AO', use_clear=True)
            sc.cycles.samples = 16
        else:
            saved = emit(socket)
            bpy.ops.object.bake(type='EMIT', use_clear=True)
            restore(saved)
    # fold ambient occlusion into the colour (Roblox has no AO map)
    n = size * size * 4
    cb = np.empty(n, dtype=np.float32); ab = np.empty(n, dtype=np.float32)
    images["color"].pixels.foreach_get(cb); images["ao"].pixels.foreach_get(ab)
    cb = cb.reshape(-1, 4); ab = ab.reshape(-1, 4)
    cb[:, :3] *= (0.45 + 0.55 * np.clip(ab[:, :1], 0, 1))
    images["color"].pixels.foreach_set(cb.reshape(-1)); images["color"].update()
    for key in ("color", "rough", "metal", "normal"):
        p = os.path.join(folder, "%s_%s.png" % (name, key))
        img = images[key]; img.filepath_raw = p; img.file_format = 'PNG'; img.save()
        paths[key] = p
    bpy.data.images.remove(images["ao"])
    return paths

def baked_material(name, paths):
    key = "HQ_%s_baked" % name
    old = bpy.data.materials.get(key)
    if old: bpy.data.materials.remove(old)
    m = bpy.data.materials.new(key); m.use_nodes = True
    N, L = m.node_tree.nodes, m.node_tree.links
    bsdf = next(n for n in N if n.type == 'BSDF_PRINCIPLED')
    def tex(k, space):
        n = N.new("ShaderNodeTexImage"); n.image = bpy.data.images.load(paths[k], check_existing=False)
        n.image.colorspace_settings.name = space; return n
    L.new(tex("color", "sRGB").outputs[0], bsdf.inputs["Base Color"])
    L.new(tex("rough", "Non-Color").outputs[0], bsdf.inputs["Roughness"])
    L.new(tex("metal", "Non-Color").outputs[0], bsdf.inputs["Metallic"])
    nm = N.new("ShaderNodeNormalMap"); L.new(tex("normal", "Non-Color").outputs[0], nm.inputs["Color"])
    L.new(nm.outputs[0], bsdf.inputs["Normal"])
    return m

def preview(c, axis='LEFT', shading='MATERIAL'):
    show_only(c)
    for area in bpy.context.screen.areas:
        if area.type == 'VIEW_3D':
            sp = area.spaces[0]; sp.shading.type = shading
            sp.overlay.show_overlays = False
            for region in area.regions:
                if region.type == 'WINDOW':
                    with bpy.context.temp_override(area=area, region=region):
                        bpy.ops.view3d.view_axis(type=axis)
                        for s in bpy.context.selected_objects: s.select_set(False)
                        for o in c.objects: o.select_set(True)
                        bpy.ops.view3d.view_selected()
                        for o in c.objects: o.select_set(False)
