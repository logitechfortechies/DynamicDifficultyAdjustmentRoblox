"""Mood shot: the sanctuary pieces arranged like the planned lobby axis, in volumetric sepia fog.
python3 mood_scene.py [samples] [WxH] -> out/preview/Mood_Sanctuary.png"""
import sys, os, math, random
sys.path[:0] = [os.path.dirname(os.path.abspath(__file__)), os.path.join(os.path.dirname(os.path.abspath(__file__)), "assets")]
import bpy, bmesh
from mathutils import Vector, Matrix
import kit, build

samples = int(sys.argv[1]) if len(sys.argv) > 1 else 48
res = tuple(int(v) for v in (sys.argv[2] if len(sys.argv) > 2 else "960x540").split("x"))
# 2-core CPU budget: volumetrics are slow, so cap the look-check render
samples = min(samples, 20)
if res[0] > 960:
    res = (960, 540)
reg = build.registry()
kit.reset()
sc = bpy.context.scene
cache = {}


def place(name, x, y, rot=0.0, z=0.0):
    if name not in cache:
        A = reg[name]()
        objs = A.build()
        for o in objs:
            sc.collection.objects.unlink(o)
        cache[name] = objs
    for src in cache[name]:
        o = bpy.data.objects.new(src.name + "_i", src.data)
        o.matrix_world = Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(rot), 4, 'Z')
        sc.collection.objects.link(o)


# Blender coords: the axis runs north = +Y, every asset faces -Y (toward the camera)
place("Gate_Korean", 0, -2)
place("Torii_Red", 0, 24)
for x in (-7.5, 7.5):
    place("Lantern_Kasuga", x, 9); place("Lantern_Kasuga", x, 31)
place("Komainu_A", -7, 38, -25); place("Komainu_Un", 7, 38, 25)
place("Dragon_Pillar", -15, 43); place("Dragon_Pillar", 15, 43)
place("Main_Hall", 0, 60)
place("Stone_Urn", -21, 55); place("Stone_Urn", 21, 55)
place("Pagoda", -46, 96, 20)
place("Shrine_House", 40, 32, -90)
place("Shrine_Gable", 36, 84, -25)
place("Torii_Stone", -30, 44, 60)
place("Lantern_Yukimi", -18, 14, 10); place("Lantern_Oki", 14, 16)
for n, x, y, r in (("Rock_A", -24, 8, 20), ("Rock_B", -14, 2, 80), ("Rock_C", 26, 6, 200), ("Rock_Step", -3, 14, 10), ("Rock_Step", 2, 18, 40)):
    place(n, x, y, r)
rnd = random.Random(5)
for _ in range(140):
    x, y = rnd.uniform(-45, 45), rnd.uniform(-14, 70)
    if abs(x) < 9 and y < 50:      # keep the path clear
        continue
    place(rnd.choice(["Grass_Clump", "Grass_Clump", "Grass_Tall", "Fern"]), x, y, rnd.uniform(0, 360))
for x in (-4, 0, 3.5):
    place("Ivy_Curtain", -30 + x * math.cos(math.radians(60)), 44 + x * math.sin(math.radians(60)), 60, 13.5)

# ground: mossy earth, a gravel path up the axis
g = bmesh.new()
bmesh.ops.create_grid(g, x_segments=1, y_segments=1, size=160)
uvl = g.loops.layers.uv.new("UVMap")
for f in g.faces:
    for l in f.loops:
        l[uvl].uv = Vector((l.vert.co.x, l.vert.co.y)) / 5
me = bpy.data.meshes.new("ground"); g.to_mesh(me); g.free()
me.materials.append(kit.blender_mat("stone_moss"))
sc.collection.objects.link(bpy.data.objects.new("ground", me))
p = bmesh.new()
bmesh.ops.create_grid(p, x_segments=1, y_segments=1, size=1)
for v in p.verts:
    v.co.x *= 8; v.co.y = v.co.y * 50 + 22; v.co.z = 0.02
uvl = p.loops.layers.uv.new("UVMap")
for f in p.faces:
    for l in f.loops:
        l[uvl].uv = Vector((l.vert.co.x, l.vert.co.y)) / 8
me = bpy.data.meshes.new("path"); p.to_mesh(me); p.free()
me.materials.append(kit.blender_mat("stone_blocks"))
sc.collection.objects.link(bpy.data.objects.new("path", me))

# the tree line: high-poly cedars and firs fading into the mist
for _ in range(34):
    x, y = rnd.uniform(-95, 95), rnd.uniform(55, 150)
    if abs(x) < 28 and y < 100:
        continue
    place(rnd.choice(["Cedar_Tall", "Cedar_Tall", "Fir_Medium"]), x, y, rnd.uniform(0, 360))
for x, y in ((-34, 4), (31, 12), (-40, 30), (46, 52)):
    place("Fir_Medium", x, y, rnd.uniform(0, 360))

# world: sepia sky + volumetric mist, low warm sun from behind-left (god rays)
w = bpy.data.worlds.new("mist"); w.use_nodes = True
nt = w.node_tree
nt.nodes["Background"].inputs[0].default_value = (0.78, 0.62, 0.42, 1)
nt.nodes["Background"].inputs[1].default_value = 0.65
sc.world = w
# finite mist box (an infinite world volume would also swallow the sunlight)
fog = bpy.data.materials.new("mist")
fog.use_nodes = True
fnt = fog.node_tree
fnt.nodes.remove(fnt.nodes["Principled BSDF"])
vol = fnt.nodes.new("ShaderNodeVolumePrincipled")
vol.inputs["Color"].default_value = (0.86, 0.72, 0.52, 1)
vol.inputs["Density"].default_value = 0.0105
vol.inputs["Anisotropy"].default_value = 0.5
fnt.links.new(vol.outputs[0], fnt.nodes["Material Output"].inputs["Volume"])
fb = bmesh.new()
bmesh.ops.create_cube(fb, size=1.0)
for v in fb.verts:
    v.co.x *= 320; v.co.y = v.co.y * 320 + 40; v.co.z = (v.co.z + 0.5) * 90 - 1
fm = bpy.data.meshes.new("mist"); fb.to_mesh(fm); fb.free(); fm.materials.append(fog)
sc.collection.objects.link(bpy.data.objects.new("mist", fm))
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", 'SUN'))
sun.data.energy = 5.0; sun.data.color = (1.0, 0.78, 0.52); sun.data.angle = math.radians(2)
sun.rotation_euler = (math.radians(72), 0, math.radians(200))
sc.collection.objects.link(sun)
for x, y, z in ((-6, 56, 6), (6, 56, 6), (0, 62, 20), (40, 32, 8)):   # interior glow
    L = bpy.data.objects.new("glow", bpy.data.lights.new("glow", 'POINT'))
    L.data.energy = 900; L.data.color = (1.0, 0.7, 0.42); L.location = (x, y, z)
    sc.collection.objects.link(L)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
cam.data.lens = 30
cam.location = (0.0, -24, 6.0)
cam.rotation_euler = (Vector((1.5, 50, 9.5)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
sc.collection.objects.link(cam)
sc.camera = cam
sc.render.engine = 'CYCLES'
sc.cycles.device = 'CPU'
sc.cycles.samples = samples
sc.cycles.use_denoising = True
sc.cycles.volume_step_rate = 4.0
sc.cycles.volume_max_steps = 256
sc.render.resolution_x, sc.render.resolution_y = res
sc.view_settings.view_transform = 'AgX'
sc.render.filepath = os.path.join(kit.PREV, "Mood_Sanctuary.png")
bpy.ops.render.render(write_still=True)
print("mood", sc.render.filepath)
