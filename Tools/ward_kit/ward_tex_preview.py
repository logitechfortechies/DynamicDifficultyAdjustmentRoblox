# ward_tex_preview.py - render a real ward kit piece with the TLNWard texture sets, tinted per group the way
# MaterialVariants are tinted by BasePart.Color in Studio (Dec 18 2026).
#   blender -b --factory-startup -P ward_tex_preview.py -- WK_Zakkyo_A [WK_House ...]
import bpy, os, sys, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
ROOT = r"C:\Users\ACER\Documents\TheLastNoobian"
FBX = os.path.join(ROOT, "Assets", "Props", "Ward")
TEX = os.path.join(FBX, "tex")
GROUPS = {"Plaster": "Plaster", "Concrete": "Concrete", "Trim": "Concrete", "Stone": "Concrete", "Block": "Block", "Tile": "Tile",
          "Brick": "Brick", "Siding": "Siding", "Roof": "Roof", "Boards": "Planks", "Wood": "Planks", "Rail": "Metal", "Pipe": "Metal",
          "Tank": "Metal", "Frame": "Metal", "Door": "Metal", "SignBox": "Metal", "AC": "Metal", "ACDark": "Metal", "Shutter": "Shutter"}
import ward_kit_colors as WKC   # COLORS table copied from ward_kit.py


def mat_for(group, setname):
    key = "P_%s_%s" % (group, setname)
    m = bpy.data.materials.get(key)
    if m: return m
    m = bpy.data.materials.new(key); m.use_nodes = True
    N, L = m.node_tree.nodes, m.node_tree.links
    bs = N["Principled BSDF"]
    def tex(k, cs):
        p = os.path.join(TEX, "TLNWard_%s_%s.png" % (setname, k))
        if not os.path.exists(p): return None
        t = N.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(p, check_existing=True); t.image.colorspace_settings.name = cs
        return t
    c = WKC.COLORS.get(group, (0.8, 0.8, 0.8))
    mix = N.new("ShaderNodeMix"); mix.data_type = 'RGBA'; mix.blend_type = 'MULTIPLY'; mix.inputs[0].default_value = 1.0
    L.new(tex("color", "sRGB").outputs[0], mix.inputs[6]); mix.inputs[7].default_value = (c[0], c[1], c[2], 1)
    L.new(mix.outputs[2], bs.inputs["Base Color"])
    L.new(tex("rough", "Non-Color").outputs[0], bs.inputs["Roughness"])
    mt = tex("metal", "Non-Color")
    if mt: L.new(mt.outputs[0], bs.inputs["Metallic"])
    nm = N.new("ShaderNodeNormalMap"); L.new(tex("normal", "Non-Color").outputs[0], nm.inputs["Color"]); L.new(nm.outputs[0], bs.inputs["Normal"])
    return m


def flat(group):
    key = "F_" + group
    m = bpy.data.materials.get(key)
    if m: return m
    m = bpy.data.materials.new(key); m.use_nodes = True
    c = WKC.COLORS.get(group, (0.5, 0.5, 0.5))
    bs = m.node_tree.nodes["Principled BSDF"]; bs.inputs["Base Color"].default_value = (c[0], c[1], c[2], 1)
    if group in ("Lit", "Lamp", "SignEdge", "Lantern"):
        bs.inputs["Emission Color"].default_value = (c[0], c[1], c[2], 1); bs.inputs["Emission Strength"].default_value = 2.0
    if group in ("Glass", "Panel"): bs.inputs["Roughness"].default_value = 0.08
    return m


argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["WK_Zakkyo_A"]
for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
xoff = 0.0
for piece in argv:
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.join(FBX, piece + ".fbx"))
    new = [o for o in bpy.data.objects if o not in before]
    for o in new:
        if o.type != 'MESH': continue
        g = o.name.split("_")[-1].rstrip("0123456789").split(".")[0]
        if g.startswith("Mark"): o.hide_render = True; continue
        o.data.materials.clear()
        o.data.materials.append(mat_for(g, GROUPS[g]) if g in GROUPS else flat(g))
        o.location.x += xoff
    xs = [(o.matrix_world @ v.co).x for o in new if o.type == 'MESH' for v in o.data.vertices]
    xoff += (max(xs) - min(xs)) + 6 if xs else 30
sc = bpy.context.scene
objs = [o for o in sc.objects if o.type == 'MESH' and not o.hide_render]
pts = [o.matrix_world @ v.co for o in objs for v in o.data.vertices]
mn = [min(p[i] for p in pts) for i in range(3)]; mx = [max(p[i] for p in pts) for i in range(3)]
ctr = [(mn[i] + mx[i]) / 2 for i in range(3)]; ext = max(mx[i] - mn[i] for i in range(3))
cam_d = bpy.data.cameras.new("C"); cam_d.lens = 35
cam = bpy.data.objects.new("C", cam_d); sc.collection.objects.link(cam)
cam.location = (ctr[0] + ext * 0.55, ctr[1] - ext * 1.05, mn[2] + ext * 0.12)
d = [ctr[0] - cam.location.x, ctr[1] - cam.location.y, (mn[2] + (mx[2] - mn[2]) * 0.35) - cam.location.z]
from mathutils import Vector
cam.rotation_euler = Vector(d).to_track_quat('-Z', 'Y').to_euler(); sc.camera = cam
sun = bpy.data.lights.new("S", 'SUN'); sun.energy = 2.2; sun.angle = math.radians(8)
so = bpy.data.objects.new("S", sun); sc.collection.objects.link(so); so.rotation_euler = (math.radians(55), 0, math.radians(35))
sc.world = bpy.data.worlds.new("W"); sc.world.use_nodes = True
sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.20, 0.22, 0.26, 1)
sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.8
sc.render.engine = 'CYCLES'; sc.cycles.samples = 32; sc.cycles.use_denoising = True
try:
    prefs = bpy.context.preferences.addons['cycles'].preferences
    prefs.compute_device_type = 'OPTIX'; prefs.get_devices()
    for dv in prefs.devices: dv.use = (dv.type == 'OPTIX')
    sc.cycles.device = 'GPU'
except Exception: pass
sc.view_settings.view_transform = 'AgX'
sc.render.resolution_x = 1200; sc.render.resolution_y = 1000
p = os.path.join(TEX, "preview_building_%s.png" % "_".join(argv))
sc.render.filepath = p
bpy.ops.render.render(write_still=True)
print("WARDPREV", p)
