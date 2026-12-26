# vehpack.py - a finished vehicle in two uploads (Dec 26 2026)
#   blender -b --factory-startup --python vehpack.py -- TLN_T14 [TLN_Bradley ...]
# <V>_mesh.glb   every mesh + the three markers, with the normal map and roughness (G) / metalness x 0.6 (B) of its set, as JPEG
# <V>_paint.glb  one small tile per set that carries its overlay map (PNG with alpha: where it is clear, the nation's colour shows)
import bpy, sys, os, json
import numpy as np
from mathutils import Matrix
argv = sys.argv[sys.argv.index("--") + 1:]
ROOT = os.environ.get("TLN_ROOT", r"C:\Users\ACER\Documents\TheLastNoobian"); D = os.path.join(ROOT, "Assets", "Props", "Vehicles"); TX = os.path.join(D, "tex"); OUT = os.path.join(D, "glb"); TMP = os.path.join(TX, "jpg"); os.makedirs(OUT, exist_ok=True); os.makedirs(TMP, exist_ok=True)
def px(path):
    im = bpy.data.images.load(path); im.colorspace_settings.name = 'Non-Color'; a = np.empty(im.size[0] * im.size[1] * 4, dtype=np.float32); im.pixels.foreach_get(a); s = tuple(im.size); bpy.data.images.remove(im); return a.reshape(-1, 4), s
def jpg(a, s, path):
    im = bpy.data.images.new("t", s[0], s[1], alpha=False); im.colorspace_settings.name = 'Non-Color'; a = a.copy(); a[:, 3] = 1; im.pixels.foreach_set(a.ravel()); im.filepath_raw = path; im.file_format = 'JPEG'; im.save(quality=92) if 'quality' in bpy.types.Image.bl_rna.functions['save'].parameters else im.save(); bpy.data.images.remove(im); i = bpy.data.images.load(path); i.colorspace_settings.name = 'Non-Color'; return i
def export(path):
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', export_image_format='AUTO', export_yup=True, export_animations=False, export_apply=False); return round(os.path.getsize(path) / 1e6, 2)
def wipe():
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    for m in list(bpy.data.materials): bpy.data.materials.remove(m)
res = {}
for V in argv:
    wipe(); bpy.ops.import_scene.fbx(filepath=os.path.join(D, V + ".fbx")); mats = {}; n = 0
    for o in [o for o in bpy.data.objects if o.type == 'MESH']:
        nm = o.name; st = "".join(ch for ch in nm.split("_")[-1] if not ch.isdigit() and ch != "."); mw = o.matrix_world.copy(); o.parent = None; o.data.transform(mw); o.matrix_world = Matrix.Identity(4); o.data.materials.clear()
        if "_Mark" in nm: continue
        if st not in mats:
            if st in ("Glass", "Neon"): m = bpy.data.materials.new(V + "_" + st); mats[st] = m; o.data.materials.append(m); n += 1; continue
            m = bpy.data.materials.new(V + "_" + st); m.use_nodes = True; N, L = m.node_tree.nodes, m.node_tree.links; b = next(x for x in N if x.type == 'BSDF_PRINCIPLED'); base = os.path.join(TX, "%s_%s" % (V, st))
            ro, s = px(base + "_rough.png"); me, _ = px(base + "_metal.png"); mr = np.ones_like(ro); mr[:, 0] = 0; mr[:, 1] = ro[:, 0]; mr[:, 2] = me[:, 0] * .6; nr, s2 = px(base + "_normal.png")
            t = N.new("ShaderNodeTexImage"); t.image = jpg(mr, s, os.path.join(TMP, "%s_%s_mr.jpg" % (V, st))); sp = N.new("ShaderNodeSeparateColor"); L.new(t.outputs[0], sp.inputs[0]); L.new(sp.outputs[1], b.inputs["Roughness"]); L.new(sp.outputs[2], b.inputs["Metallic"])
            q = N.new("ShaderNodeTexImage"); q.image = jpg(nr, s2, os.path.join(TMP, "%s_%s_normal.jpg" % (V, st))); k = N.new("ShaderNodeNormalMap"); L.new(q.outputs[0], k.inputs["Color"]); L.new(k.outputs[0], b.inputs["Normal"]); mats[st] = m
        o.data.materials.append(mats[st]); n += 1
    a = export(os.path.join(OUT, V + "_mesh.glb")); sets = [k for k in mats if k not in ('Glass', 'Neon')]; wipe()
    for i, st in enumerate(sets):
        me = bpy.data.meshes.new("t"); me.from_pydata([(0, 0, 0), (1, 0, 0), (1, 1, 0), (0, 1, 0), (0, 0, 1), (1, 0, 1), (1, 1, 1), (0, 1, 1)], [], [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]); uv = me.uv_layers.new(name="UVMap")
        for k, l in enumerate(uv.data): l.uv = ((0, 0), (1, 0), (1, 1), (0, 1))[k % 4]
        me.transform(Matrix.Translation((i * 3.0, 0, 0))); o = bpy.data.objects.new("OV__" + st, me); bpy.context.scene.collection.objects.link(o)
        m = bpy.data.materials.new("OV_" + st); m.use_nodes = True; b = next(x for x in m.node_tree.nodes if x.type == 'BSDF_PRINCIPLED'); t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(os.path.join(TX, "%s_%s_overlay.png" % (V, st))); m.node_tree.links.new(t.outputs["Color"], b.inputs["Base Color"]); m.node_tree.links.new(t.outputs["Alpha"], b.inputs["Alpha"]); me.materials.append(m)
    res[V] = {"meshes": n, "mesh_mb": a, "paint_mb": export(os.path.join(OUT, V + "_paint.glb")), "sets": sets}
print("PACK_RESULT", json.dumps(res))
