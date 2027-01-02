# bake.py <group> : light meshes, one set of maps for the group, .glb
import bpy, sys, pickle, bmesh, os
from look import *
GROUPS = { 'KBH': (['head_kuchi', 'head_rokuro', 'head_hyaku', 'head_wareta'], [6400, 5600, 4800, 6400], 2048), 'KBA': (['arm_full', 'arm_ext', 'blade_ext', 'leg_r', 'leg_l'], [3000, 2400, 1900, 1900, 1900], 2048), 'KBB': (['back_hump', 'torso_husk'], [5600, 5600], 2048) }
g = sys.argv[1]; names, tris, res = GROUPS[g]; T = '/root/zk/out'; os.makedirs(T, exist_ok=True)
clear(); s = bpy.context.scene; his, los, counts = [], [], []
for i, n in enumerate(names):
    M = pickle.load(open(f'/root/zk/hi/{n}.pkl', 'rb')); h = mesh_obj('hi_' + n, M, colour(M, seed=11 + i * 7)); h.location = (i * 8, 0, 0); his.append(h)
    l = h.copy(); l.data = h.data.copy(); l.name = n; bpy.context.collection.objects.link(l); bpy.context.view_layer.objects.active = l
    for o in bpy.context.selected_objects: o.select_set(False)
    l.select_set(True)
    for a in list(l.data.color_attributes): l.data.color_attributes.remove(a)
    d = l.modifiers.new('d', 'DECIMATE'); d.ratio = tris[i] / len(l.data.polygons); d.use_collapse_triangulate = True; bpy.ops.object.modifier_apply(modifier='d')
    bm = bmesh.new(); bm.from_mesh(l.data); seen = set(); small = [] # crumbs go
    for v in bm.verts:
        if v in seen: continue
        st, isl = [v], []
        seen.add(v)
        while st:
            q = st.pop(); isl.append(q)
            for e in q.link_edges:
                w = e.other_vert(q)
                if w not in seen: seen.add(w); st.append(w)
        if len(isl) < 10: small += isl
    bmesh.ops.delete(bm, geom=small, context='VERTS'); bm.to_mesh(l.data); bm.free(); l.data.polygons.foreach_set('use_smooth', np.ones(len(l.data.polygons), bool)); los.append(l); counts.append(len(l.data.polygons))
print('tris', dict(zip(names, counts)), flush=True)
bpy.ops.object.select_all(action='DESELECT')
for l in los: l.select_set(True)
bpy.context.view_layer.objects.active = los[0]
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=0.0, area_weight=.3)
bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(rotate=True, margin=0.0035); bpy.ops.object.mode_set(mode='OBJECT')
# maps
s.render.engine = 'CYCLES'; s.cycles.samples = 1; s.render.bake.use_selected_to_active = True; s.render.bake.cage_extrusion = .035; s.render.bake.max_ray_distance = .09; s.render.bake.margin = 6
em = bpy.data.materials.new('E'); em.use_nodes = True; N, L = em.node_tree.nodes, em.node_tree.links; N.clear(); o = N.new('ShaderNodeOutputMaterial'); e = N.new('ShaderNodeEmission'); a = N.new('ShaderNodeVertexColor'); a.layer_name = 'Col'; L.new(e.outputs[0], o.inputs[0])
for h in his: h.data.materials.clear(); h.data.materials.append(em)
lm = bpy.data.materials.new('L'); lm.use_nodes = True; t = lm.node_tree.nodes.new('ShaderNodeTexImage')
for l in los: l.data.materials.clear(); l.data.materials.append(lm)
def bake(kind, name, cs, src=None):
    im = bpy.data.images.new(name, res, res, alpha=False, float_buffer=False); im.colorspace_settings.name = cs; t.image = im; lm.node_tree.nodes.active = t
    for l in list(e.inputs[0].links): L.remove(l)
    if src: L.new(a.outputs[src], e.inputs[0])
    for i, (h, l) in enumerate(zip(his, los)):
        bpy.ops.object.select_all(action='DESELECT'); h.select_set(True); l.select_set(True); bpy.context.view_layer.objects.active = l; s.render.bake.use_clear = i == 0; bpy.ops.object.bake(type=kind)
    im.filepath_raw = f'{T}/{g}_{name}.png'; im.file_format = 'PNG'; im.save(); print('baked', name, flush=True); return im
C = bake('EMIT', 'color', 'sRGB', 'Color'); R = bake('EMIT', 'rough', 'Non-Color', 'Alpha'); Nn = bake('NORMAL', 'normal', 'Non-Color')
# the file
m = bpy.data.materials.new(g); m.use_nodes = True; N, L = m.node_tree.nodes, m.node_tree.links; b = N['Principled BSDF']; b.inputs['Metallic'].default_value = 0
def tex(im): q = N.new('ShaderNodeTexImage'); q.image = im; return q
L.new(tex(C).outputs[0], b.inputs['Base Color'])
r = np.empty(res * res * 4, np.float32); R.pixels.foreach_get(r); r = r.reshape(-1, 4); mr = np.ones_like(r); mr[:, 0] = 0; mr[:, 1] = r[:, 0]; mr[:, 2] = 0
im = bpy.data.images.new(g + '_mr', res, res, alpha=False); im.colorspace_settings.name = 'Non-Color'; im.pixels.foreach_set(mr.ravel()); im.pack(); q = tex(im); sp = N.new('ShaderNodeSeparateColor'); L.new(q.outputs[0], sp.inputs[0]); L.new(sp.outputs[1], b.inputs['Roughness']); L.new(sp.outputs[2], b.inputs['Metallic'])
nm = N.new('ShaderNodeNormalMap'); L.new(tex(Nn).outputs[0], nm.inputs['Color']); L.new(nm.outputs[0], b.inputs['Normal'])
for h in his: bpy.data.objects.remove(h)
for l in los: l.data.materials.clear(); l.data.materials.append(m)
# three small marks: where the origin is, what is up, what is the front (-z)
for nme, p in (('MarkO', (0, 0, 0)), ('MarkUp', (0, 0, 10)), ('MarkFwd', (0, 10, 0))):
    bpy.ops.mesh.primitive_cube_add(size=.2, location=p); o = bpy.context.object; o.name = g + '_' + nme; bpy.ops.object.transform_apply(location=True); o.data.transform(__import__('mathutils').Matrix.Identity(4))
for i, (n, l) in enumerate(zip(names, list(los))): # the eyes: a mesh of their own (Neon in the game)
    M = pickle.load(open(f'/root/zk/hi/{n}.pkl', 'rb')); es = M.get('eyes') or __import__('blocks').EYES.get(n)
    if not es: continue
    bm = bmesh.new(); from mathutils import Matrix, Vector
    for x, y, z, r in es:
        sl = {'head_kuchi': 14, 'head_rokuro': -16}.get(n, 0) * (1 if x > 0 else -1)
        q = bmesh.ops.create_cube(bm, size=2, matrix=Matrix.Translation(Vector((x + i * 8, -z, y))) @ Matrix.Rotation(math.radians(-sl), 4, 'Y') @ Matrix.Diagonal((r, r * .5, r * .78, 1)))
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=.012, segments=2, affect='EDGES'); me = bpy.data.meshes.new('eye_' + n); bm.to_mesh(me); bm.free(); o = bpy.data.objects.new('eye_' + n, me); bpy.context.collection.objects.link(o); los.append(o)
for l in los: l.name = g + '__' + l.name
bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
bpy.ops.export_scene.gltf(filepath=f'{T}/{g}.glb', export_format='GLB', export_image_format='JPEG', export_jpeg_quality=92, export_yup=True, use_selection=True)
bpy.ops.wm.save_as_mainfile(filepath=f'{T}/{g}.blend'); print('GLB', os.path.getsize(f'{T}/{g}.glb') // 1024, 'kb')
