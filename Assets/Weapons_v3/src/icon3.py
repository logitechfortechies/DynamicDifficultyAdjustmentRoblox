# icon3.py - transparent 512x320 skin / weapon icon from a finished .blend (Dec 19 2026)
#   blender -b <finished.blend> --python icon3.py -- <collection name> <out.png> [samples]
# Hides everything but the collection's visible meshes (no Handle / End), frames them side-on with a slight
# three-quarter turn, three area lights, transparent film, AgX, 512x320 (the case / armory icon size).
import bpy, sys, math
from mathutils import Vector
argv = sys.argv[sys.argv.index("--") + 1:]
cname, out = argv[0], argv[1]
samples = int(argv[2]) if len(argv) > 2 else 64
sc = bpy.context.scene
coll = bpy.data.collections[cname]
def hid(n):
    g = n.split("_", 1)[-1]
    return n.endswith(("Handle", "End")) or g.startswith(("At", "Eye_", "Tip_", "MagExt"))
import os
ONLY = [x for x in os.environ.get('ICON_ONLY', '').split(',') if x]
objs = [o for o in coll.all_objects if o.type == 'MESH' and not hid(o.name) and (not ONLY or any(o.name.endswith('_' + x) for x in ONLY))]
print('ICON_PARTS', [o.name for o in objs])
for o in sc.objects:
    o.hide_render = o not in objs
# bounds
mn = Vector((1e9, 1e9, 1e9)); mx = Vector((-1e9, -1e9, -1e9))
for o in objs:
    for c in o.bound_box:
        w = o.matrix_world @ Vector(c)
        mn = Vector((min(mn[i], w[i]) for i in range(3))); mx = Vector((max(mx[i], w[i]) for i in range(3)))
ctr = (mn + mx) / 2; size = mx - mn
L = max(size.y, size.z * 512 / 320)
# camera: +X side (the gun's right side faces the camera in run3 'side'), slight turn and tilt
cam_data = bpy.data.cameras.new("IconCam"); cam_data.type = 'ORTHO'; cam_data.ortho_scale = L * 1.12
cam = bpy.data.objects.new("IconCam", cam_data); sc.collection.objects.link(cam)
yaw, pitch = math.radians(12), math.radians(6)
d = Vector((math.cos(yaw) * math.cos(pitch), math.sin(yaw) * math.cos(pitch), math.sin(pitch)))
cam.location = ctr + d * (L * 4)
cam.rotation_euler = (ctr - cam.location).to_track_quat('-Z', 'Y').to_euler()
sc.camera = cam
for o in [o for o in sc.objects if o.type == 'LIGHT']:
    o.hide_render = True
def area(name, loc, energy, size_):
    ld = bpy.data.lights.new(name, 'AREA'); ld.energy = energy; ld.size = size_
    lo = bpy.data.objects.new(name, ld); sc.collection.objects.link(lo)
    lo.location = loc; lo.rotation_euler = (ctr - lo.location).to_track_quat('-Z', 'Y').to_euler()
    return lo
k = L * L
E = float(argv[3]) if len(argv) > 3 else 1.0
area("Key", ctr + Vector((L * 1.2, -L * 0.6, L * 0.9)), 55 * k * E, L * 0.9)
area("Fill", ctr + Vector((L * 1.0, L * 0.9, L * 0.2)), 18 * k * E, L * 1.2)
area("Rim", ctr + Vector((-L * 1.1, 0, L * 0.8)), 40 * k * E, L * 0.7)
w = sc.world or bpy.data.worlds.new("W"); sc.world = w; w.use_nodes = True
bg = w.node_tree.nodes.get("Background")
if bg: bg.inputs[0].default_value = (0.18, 0.18, 0.2, 1); bg.inputs[1].default_value = 0.6
sc.render.engine = 'CYCLES'
try:
    prefs = bpy.context.preferences.addons['cycles'].preferences
    prefs.compute_device_type = 'OPTIX'; prefs.get_devices()
    for dv in prefs.devices: dv.use = (dv.type == 'OPTIX')
    sc.cycles.device = 'GPU'
except Exception: pass
sc.cycles.samples = samples
sc.cycles.use_denoising = True
sc.render.film_transparent = True
sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = 512, 320, 100
try: sc.view_settings.view_transform = 'AgX'
except Exception: sc.view_settings.view_transform = 'Filmic'
sc.render.image_settings.file_format = 'PNG'; sc.render.image_settings.color_mode = 'RGBA'
sc.render.filepath = out
bpy.ops.render.render(write_still=True)
print("ICON3_DONE", out)
