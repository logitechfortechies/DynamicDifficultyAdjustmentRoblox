# glbpack.py - many weapons / skins in one .glb (Dec 24 2026): one upload instead of five per weapon.
#   blender -b --factory-startup --python glbpack.py -- <out.glb> <item> [<item> ...]
# item  sol:<FBX name>           a soldier's uniform pieces (no turn, 40 studs apart)
#       gun:<FBX name>           the finished mesh parts with their baked maps, under an empty called <FBX name>
#       skin:<skin id>:<CNAME>   a small tile that carries the skin's maps, called <skin id>
# Maps go in as JPEG: colour, normal, and roughness (G) + metalness x 0.6 (B) in one picture.
import bpy, sys, os, math, json
import numpy as np
from mathutils import Matrix
argv = sys.argv[sys.argv.index("--") + 1:]
out, items = argv[0], argv[1:]
W = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); A = os.path.dirname(W)
for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)


def px(path):
    im = bpy.data.images.load(path); im.colorspace_settings.name = 'Non-Color'
    a = np.empty(im.size[0] * im.size[1] * 4, dtype=np.float32); im.pixels.foreach_get(a); s = tuple(im.size); bpy.data.images.remove(im)
    return a.reshape(-1, 4), s


def material(name, base):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; N, L = nt.nodes, nt.links
    b = next(n for n in N if n.type == 'BSDF_PRINCIPLED')
    c = N.new("ShaderNodeTexImage"); c.image = bpy.data.images.load(base + "_color.png"); L.new(c.outputs[0], b.inputs["Base Color"])
    ro, s = px(base + "_rough.png"); me, _ = px(base + "_metal.png")
    mr = np.ones_like(ro); mr[:, 0] = 0; mr[:, 1] = ro[:, 0]; mr[:, 2] = me[:, 0] * 0.6
    im = bpy.data.images.new(name + "_mr", s[0], s[1], alpha=False); im.colorspace_settings.name = 'Non-Color'; im.pixels.foreach_set(mr.ravel()); im.pack()
    t = N.new("ShaderNodeTexImage"); t.image = im; sp = N.new("ShaderNodeSeparateColor"); L.new(t.outputs[0], sp.inputs[0]); L.new(sp.outputs[1], b.inputs["Roughness"]); L.new(sp.outputs[2], b.inputs["Metallic"])
    n = N.new("ShaderNodeTexImage"); n.image = bpy.data.images.load(base + "_normal.png"); n.image.colorspace_settings.name = 'Non-Color'
    nm = N.new("ShaderNodeNormalMap"); L.new(n.outputs[0], nm.inputs["Color"]); L.new(nm.outputs[0], b.inputs["Normal"])
    return m


def halve(o, most=19000):
    """(Jan 2 2027) a mesh over Roblox's 20 000 triangles goes in as two pieces along its longest side: <name> and <name>B. Same maps, nothing to see."""
    import bmesh
    me = o.data; n = sum(len(f.vertices) - 2 for f in me.polygons)
    if n <= most: return
    c = np.array([f.center[:] for f in me.polygons]); ax = int(np.argmax(c.max(0) - c.min(0)))
    w = np.array([len(f.vertices) - 2 for f in me.polygons]); od = np.argsort(c[:, ax], kind="stable"); first = np.zeros(len(w), bool); first[od[np.cumsum(w[od]) <= n / 2]] = True
    q = o.copy(); q.data = me.copy(); q.name = o.name + "B"; bpy.context.scene.collection.objects.link(q)
    for ob, drop in ((o, ~first), (q, first)):
        bm = bmesh.new(); bm.from_mesh(ob.data); bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[bm.faces[k] for k in np.nonzero(drop)[0]], context='FACES'); bm.to_mesh(ob.data); bm.free(); ob.data.update()
    print("HALVED", o.name, n, [sum(len(f.vertices) - 2 for f in x.data.polygons) for x in (o, q)])


info = {}
for i, it in enumerate(items):
    p = it.split(":")
    if p[0] in ("gun", "sol"):
        nm = p[1]; old = set(bpy.data.objects); bpy.ops.import_scene.fbx(filepath=os.path.join(W, nm + ".fbx")); new = [o for o in bpy.data.objects if o not in old]
        ms = [o for o in new if o.type == 'MESH']; cn = p[2] if len(p) > 2 else nm
        mat = material(nm, os.path.join(W, "tex", cn))
        for o in ms:
            mw = o.matrix_world.copy(); o.parent = None; o.matrix_world = Matrix.Identity(4)
            o.data.transform((Matrix.Identity(4) if p[0] == "sol" else Matrix.Rotation(math.pi, 4, 'Z')) @ mw); o.data.materials.clear(); o.data.materials.append(mat)
            o.name = nm + "__" + o.name.split(".")[0].split("_", 1)[-1]; o.location = (0, 0, 0)
            o.data.transform(Matrix.Translation((i * 40.0, 0, 0)))
            halve(o)
        for o in new:
            if o.type != 'MESH': bpy.data.objects.remove(o, do_unlink=True)
        info[nm] = len(ms)
    elif p[0] == "icon":                                     # icon:<id> -> Assets\\Weapons_v3\\icons\\<id>.png with its transparency
        ic = p[1]
        me = bpy.data.meshes.new(ic); me.from_pydata([(0, 0, 0), (1, 0, 0), (1, 1, 0), (0, 1, 0), (0, 0, 1), (1, 0, 1), (1, 1, 1), (0, 1, 1)], [], [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)])
        uv = me.uv_layers.new(name="UVMap")
        for k, l in enumerate(uv.data): l.uv = ((0, 0), (1, 0), (1, 1), (0, 1))[k % 4]
        me.transform(Matrix.Translation((i * 3.0, 0, 0)))
        o = bpy.data.objects.new("IC__" + ic, me); bpy.context.scene.collection.objects.link(o)
        m = bpy.data.materials.new(ic); m.use_nodes = True; b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
        t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(os.path.join(W, "icons", ic + ".png"))
        m.node_tree.links.new(t.outputs["Color"], b.inputs["Base Color"]); m.node_tree.links.new(t.outputs["Alpha"], b.inputs["Alpha"])
        me.materials.append(m); info[ic] = 1
    else:
        sk, cn = p[1], p[2]
        me = bpy.data.meshes.new(sk); me.from_pydata([(0, 0, 0), (1, 0, 0), (1, 1, 0), (0, 1, 0), (0, 0, 1), (1, 0, 1), (1, 1, 1), (0, 1, 1)], [], [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)])
        uv = me.uv_layers.new(name="UVMap")
        for k, l in enumerate(uv.data): l.uv = ((0, 0), (1, 0), (1, 1), (0, 1))[k % 4]
        me.transform(Matrix.Translation((i * 3.0, 0, 0)))
        o = bpy.data.objects.new("SK__" + sk, me); bpy.context.scene.collection.objects.link(o)
        me.materials.append(material(sk, os.path.join(A, "Skins", sk, "tex", cn))); info[sk] = 1
kw = dict(filepath=out, export_format='GLB', export_image_format=('AUTO' if items[0].startswith('icon:') else 'JPEG'), export_yup=True, export_animations=False, export_apply=False)
props = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
for q in ("export_image_quality", "export_jpeg_quality"):
    if q in props: kw[q] = 93
bpy.ops.export_scene.gltf(**kw)
print("GLB_RESULT", json.dumps({"file": out, "mb": round(os.path.getsize(out) / 1e6, 2), "items": info}))
