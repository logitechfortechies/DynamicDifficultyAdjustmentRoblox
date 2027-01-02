# flags3d.py - the seven flags as waving cloth (both sides), and the branch emblems as little tiles that carry their pictures, in one .glb (Jan 1 2027)
import bpy, os, sys, math
from mathutils import Matrix
D = sys.argv[sys.argv.index("--") + 1]; out = sys.argv[sys.argv.index("--") + 2]
for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
def mat(n, alpha):
    m = bpy.data.materials.new(n); m.use_nodes = True; nt = m.node_tree; b = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED')
    t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(os.path.join(D, n + ".png")); nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
    if alpha: nt.links.new(t.outputs["Alpha"], b.inputs["Alpha"])
    b.inputs["Roughness"].default_value = 0.82; return m
NX, NZ = 48, 30
def z_(u, v, k):   # how the cloth stands off the pole: waves that grow outwards and hang a little
    return (math.sin(u * 7.4 + v * 1.1 + k) * 0.105 + math.sin(u * 13.0 - v * 2.2 + k * 1.7) * 0.030) * min(1, u * 2.2)
i = 0
for f in sorted(os.listdir(D)):
    n = f[:-4]
    if not f.endswith('.png'): continue
    me = bpy.data.meshes.new(n)
    if n.startswith('flag_'):
        vs, fs, uv = [], [], []
        for side in (0, 1):
            b = len(vs)
            for a in range(NX + 1):
                for c in range(NZ + 1):
                    u, v = a / NX, c / NZ
                    vs.append((u * 1.5 * (1 - 0.035 * u), z_(u, v, i) + (0.006 if side else -0.006), v - 0.09 * u * u + 0.02 * math.sin(u * 7 + i)))
            for a in range(NX):
                for c in range(NZ):
                    q = [b + a * (NZ + 1) + c, b + (a + 1) * (NZ + 1) + c, b + (a + 1) * (NZ + 1) + c + 1, b + a * (NZ + 1) + c + 1]
                    uvq = [(a / NX, c / NZ), ((a + 1) / NX, c / NZ), ((a + 1) / NX, (c + 1) / NZ), (a / NX, (c + 1) / NZ)]
                    if side: q.reverse(); uvq.reverse()
                    fs.append(q); uv += uvq
        me.from_pydata(vs, [], fs); l = me.uv_layers.new(name="UVMap")
        for k, d in enumerate(l.data): d.uv = uv[k]
        for p in me.polygons: p.use_smooth = True
        o = bpy.data.objects.new("FLAG__" + n[5:], me); me.materials.append(mat(n, False)); me.transform(Matrix.Translation((i * 3.0, 0, 0)))
    else:
        me.from_pydata([(0, 0, 0), (1, 0, 0), (1, 1, 0), (0, 1, 0), (0, 0, 1), (1, 0, 1), (1, 1, 1), (0, 1, 1)], [], [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)])
        l = me.uv_layers.new(name="UVMap")
        for k, d in enumerate(l.data): d.uv = ((0, 0), (1, 0), (1, 1), (0, 1))[k % 4]
        o = bpy.data.objects.new("IC__" + n, me); me.materials.append(mat(n, True)); me.transform(Matrix.Translation((i * 3.0, 6, 0)))
    bpy.context.scene.collection.objects.link(o); i += 1
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_image_format='AUTO', export_yup=True, export_animations=False)
print("GLB_RESULT", i, round(os.path.getsize(out) / 1e6, 2))
