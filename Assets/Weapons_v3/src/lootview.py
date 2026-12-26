# lootview.py - one small picture per ground item: blender -b <blend> --python lootview.py -- <outdir> <collection> <prefix,prefix> [w h samples yaw pitch transparent]
import bpy, sys, math, os
from mathutils import Vector
a = sys.argv[sys.argv.index("--") + 1:]
out, cname, pre = a[0], a[1], a[2].split(",")
W, H, SM = (int(a[3]), int(a[4]), int(a[5])) if len(a) > 5 else (480, 360, 24)
yaw, pitch = (float(a[6]), float(a[7])) if len(a) > 7 else (38, 32)
tr = len(a) > 8 and a[8] == "1"
sc = bpy.context.scene; coll = bpy.data.collections[cname]
os.makedirs(out, exist_ok=True)
for o in list(sc.objects):
    if o.type in ('LIGHT', 'CAMERA'): o.hide_render = True
cd = bpy.data.cameras.new("LC"); cd.type = 'ORTHO'; cam = bpy.data.objects.new("LC", cd); sc.collection.objects.link(cam); sc.camera = cam
ls = []
for nm, e, s in (("K", 60, 0.9), ("F", 22, 1.3), ("R", 45, 0.7)):
    l = bpy.data.lights.new(nm, 'AREA'); lo = bpy.data.objects.new(nm, l); sc.collection.objects.link(lo); ls.append((lo, e, s))
w = sc.world or bpy.data.worlds.new("W"); sc.world = w; w.use_nodes = True
b = w.node_tree.nodes.get("Background"); b.inputs[0].default_value = (0.20, 0.20, 0.21, 1); b.inputs[1].default_value = 0.8
sc.render.engine = 'CYCLES'
try:
    p = bpy.context.preferences.addons['cycles'].preferences; p.compute_device_type = 'OPTIX'; p.get_devices()
    for d in p.devices: d.use = (d.type == 'OPTIX')
    sc.cycles.device = 'GPU'
except Exception: pass
sc.cycles.samples = SM; sc.cycles.use_denoising = True; sc.render.film_transparent = tr
sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = W, H, 100
sc.render.image_settings.file_format = 'PNG'; sc.render.image_settings.color_mode = 'RGBA' if tr else 'RGB'
try: sc.view_settings.view_transform = 'AgX'
except Exception: pass
allm = [o for o in sc.objects if o.type == 'MESH']
for q in pre:
    vis = [o for o in coll.all_objects if o.type == 'MESH' and (o.name.startswith(q) or o.name.split(".")[0].endswith("_" + q))]
    if not vis: print("NONE", q); continue
    for o in allm: o.hide_render = o not in vis
    mn = Vector((1e9,) * 3); mx = Vector((-1e9,) * 3)
    for o in vis:
        for c in o.bound_box:
            v = o.matrix_world @ Vector(c); mn = Vector(map(min, mn, v)); mx = Vector(map(max, mx, v))
    ctr = (mn + mx) / 2; R = (mx - mn).length
    y, pt = math.radians(yaw), math.radians(pitch)
    d = Vector((math.cos(y) * math.cos(pt), math.sin(y) * math.cos(pt), math.sin(pt)))
    cam.location = ctr + d * R * 3; cam.rotation_euler = (ctr - cam.location).to_track_quat('-Z', 'Y').to_euler()
    bpy.context.view_layer.update()
    inv = cam.matrix_world.inverted(); xs, ys = [], []
    for o in vis:
        for c in o.bound_box:
            v = inv @ (o.matrix_world @ Vector(c)); xs.append(v.x); ys.append(v.y)
    cd.ortho_scale = max(max(xs) - min(xs), (max(ys) - min(ys)) * W / H) * 1.12; cd.clip_end = R * 10
    cam.location += cam.matrix_world.to_3x3() @ Vector(((max(xs) + min(xs)) / 2, (max(ys) + min(ys)) / 2, 0))
    k = R * R
    for (lo, e, s), off in zip(ls, (Vector((0.9, -0.7, 1.1)), Vector((0.8, 1.0, 0.3)), Vector((-1.0, 0.1, 0.9)))):
        lo.location = ctr + off * R; lo.rotation_euler = (ctr - lo.location).to_track_quat('-Z', 'Y').to_euler(); lo.data.energy = e * k; lo.data.size = s * R
    sc.render.filepath = os.path.join(out, q + ".png"); bpy.ops.render.render(write_still=True)
print("LOOTVIEW_DONE")
