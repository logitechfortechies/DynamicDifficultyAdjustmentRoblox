# env.py - load the project's Blender gun toolkit (tln_tools / hq_tools / hq_guns) into a headless bpy
# session in the cloud workspace. Output paths point at a local mirror of Assets so nothing on the
# PC is touched; finished files are copied over separately.
import bpy, os

SRC = r"C:\Users\ACER\Documents\TheLastNoobian\Tools\blend_texts"
ASSETS = r"C:\Users\ACER\Documents\TheLastNoobian\Assets"
WIN_ASSETS = 'r"' + r"C:\Users\ACER\Documents\TheLastNoobian\Assets" + '"'


def load():
    os.makedirs(ASSETS, exist_ok=True)
    for name in ("tln_tools", "hq_tools", "hq_guns"):
        code = open(os.path.join(SRC, name + ".py"), encoding="utf-8").read()
        code = code.replace(WIN_ASSETS, repr(ASSETS))
        t = bpy.data.texts.get(name) or bpy.data.texts.new(name)
        t.clear()
        t.write(code)
    if "TLN_Weapons" not in bpy.data.collections:
        c = bpy.data.collections.new("TLN_Weapons")
        bpy.context.scene.collection.children.link(c)
    G = {}
    exec(bpy.data.texts["hq_guns"].as_string(), G)
    # finishes used by the v3 guns (satin is the hq_guns2 one)
    G["KINDS"]["satin"] = dict(base=(0.40, 0.41, 0.43), wear=(0.66, 0.67, 0.69), metal=1, rough=0.34, scratch=0.30, patch=0.45)
    G["KINDS"]["polished"] = dict(base=(0.62, 0.63, 0.65), wear=(0.82, 0.83, 0.85), metal=1, rough=0.16, scratch=0.25, patch=0.2)
    G["KINDS"]["rubber_hogue"] = dict(base=(0.016, 0.016, 0.017), wear=(0.06, 0.06, 0.062), metal=0, rough=0.82, stipple=0.75, edge=0.35, patch=0.3)
    import sys as _s
    G["ENV"] = _s.modules[__name__]
    return G


def sweep(G, name, c, pts, r, mat=None, bev=0.0, scale_x=1.0, res=24, bres=6, cyclic=False, kind="BEZIER"):
    """smooth tube through 3D points (Bezier, auto handles): trigger guards, rods, loops"""
    cu = bpy.data.curves.new(name + "_crv", 'CURVE')
    cu.dimensions = '3D'
    sp = cu.splines.new(kind)
    if kind == 'BEZIER':
        sp.bezier_points.add(len(pts) - 1)
        for bp, p in zip(sp.bezier_points, pts):
            bp.co = p
            bp.handle_left_type = bp.handle_right_type = 'AUTO'
    else:
        sp.points.add(len(pts) - 1)
        for pp, p in zip(sp.points, pts):
            pp.co = (p[0], p[1], p[2], 1.0)
    sp.use_cyclic_u = cyclic
    cu.resolution_u = res
    cu.bevel_depth = r
    cu.bevel_resolution = bres
    cu.use_fill_caps = True
    tmp = bpy.data.objects.new(name + "_tmp", cu)
    c.objects.link(tmp)
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(tmp.evaluated_get(dg))
    bpy.data.objects.remove(tmp, do_unlink=True)
    bpy.data.curves.remove(cu)
    o = bpy.data.objects.new(name, me)
    c.objects.link(o)
    if scale_x != 1.0:
        for v in me.vertices:
            v.co.x *= scale_x
    for p in me.polygons:
        p.use_smooth = True
    o["bev"] = bev
    if mat:
        me.materials.append(G["M"](mat) if isinstance(mat, str) else mat)
    return o


def text_mesh(G, name, c, body, size, extrude, font_scale_x=1.0):
    """flat text mesh in the XY plane (reads along +X, up +Y), centred, extruded +-extrude/2"""
    cu = bpy.data.curves.new(name + "_txt", 'FONT')
    cu.body = body
    cu.size = size
    cu.extrude = extrude / 2
    cu.align_x = 'CENTER'
    cu.align_y = 'CENTER'
    cu.space_character = 1.06
    tmp = bpy.data.objects.new(name + "_tmp", cu)
    c.objects.link(tmp)
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(tmp.evaluated_get(dg))
    bpy.data.objects.remove(tmp, do_unlink=True)
    bpy.data.curves.remove(cu)
    for v in me.vertices:
        v.co.x *= font_scale_x
    o = bpy.data.objects.new(name, me)
    c.objects.link(o)
    return o
