# clay pictures + triangle counts of prop FBX files: blender -b --factory-startup --python claysheet.py -- <outdir> <fbx> <fbx> ...
import bpy, sys, os, math, json
from mathutils import Vector
a = sys.argv[sys.argv.index('--') + 1:]; out = a[0]; os.makedirs(out, exist_ok=True); res = {}
sc = bpy.context.scene
sc.render.engine = 'BLENDER_WORKBENCH'; sh = sc.display.shading; sh.light = 'STUDIO'; sh.color_type = 'MATERIAL'; sh.show_cavity = True; sh.show_shadows = True
sc.render.resolution_x, sc.render.resolution_y = 480, 330; sc.render.film_transparent = False
w = bpy.data.worlds.new('w'); sc.world = w; w.color = (0.35, 0.37, 0.4)
cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 50
for f in a[1:]:
    n = os.path.splitext(os.path.basename(f))[0]; before = set(bpy.data.objects)
    try: bpy.ops.import_scene.fbx(filepath=f)
    except Exception as e: res[n] = str(e); continue
    new = [o for o in bpy.data.objects if o not in before]; ms = [o for o in new if o.type == 'MESH']
    vis = [o for o in ms if not o.name.lower().startswith(('col', 'ucx', 'hit'))]
    tr = 0
    for o in vis: o.data.calc_loop_triangles(); tr += len(o.data.loop_triangles)
    P = [o.matrix_world @ Vector(c) for o in vis for c in o.bound_box]
    lo = Vector([min(p[i] for p in P) for i in range(3)]); hi = Vector([max(p[i] for p in P) for i in range(3)]); c = (lo + hi) / 2; d = (hi - lo).length
    res[n] = dict(tris=tr, objs=[o.name for o in ms][:40], size=[round(x, 2) for x in hi - lo], mats=sorted({m.name for o in vis for m in o.data.materials if m})[:14])
    for o in ms:
        if o not in vis: o.hide_render = True
    v = Vector((-0.75, -1.0, 0.45)).normalized(); cam.location = c + v * d * 1.45; cam.rotation_euler = (-v).to_track_quat('-Z', 'Y').to_euler(); cam.data.clip_end = d * 5; cam.data.clip_start = d * 0.01
    sc.render.filepath = os.path.join(out, n + '.png'); bpy.ops.render.render(write_still=True)
    for o in new: bpy.data.objects.remove(o, do_unlink=True)
json.dump(res, open(os.path.join(out, 'clay.json'), 'w'), indent=0)
