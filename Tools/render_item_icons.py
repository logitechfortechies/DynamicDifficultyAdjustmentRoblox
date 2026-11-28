import bpy
import math
import os

OUT_DIR = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Shop"
os.makedirs(OUT_DIR, exist_ok=True)

def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def make_mat(name, color, metallic=0.0, roughness=0.45, emission=None, emission_strength=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return m

def setup_studio(accent_rgb):
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = 24
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = 'PNG'
    scene.render.image_settings.color_mode = 'RGBA'
    scene.view_settings.view_transform = 'AgX'

    world = bpy.data.worlds.new("W")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.04, 0.045, 0.06, 1.0)
    bg.inputs["Strength"].default_value = 0.65

    cam_data = bpy.data.cameras.new("Cam")
    cam_data.lens = 55
    cam = bpy.data.objects.new("Cam", cam_data)
    bpy.context.collection.objects.link(cam)
    cam.location = (0.0, -4.6, 1.25)
    cam.rotation_euler = (math.radians(74), 0.0, 0.0)
    scene.camera = cam

    def add_light(name, loc, rot, energy, color, size=2.5):
        ld = bpy.data.lights.new(name, type='AREA')
        ld.energy = energy
        ld.color = color
        ld.size = size
        lo = bpy.data.objects.new(name, ld)
        bpy.context.collection.objects.link(lo)
        lo.location = loc
        lo.rotation_euler = [math.radians(a) for a in rot]

    add_light("Key", (2.8, -3.5, 3.6), (52, 0, 36), 340, (1.0, 0.96, 0.90), 2.8)
    add_light("Fill", (-3.2, -2.6, 1.8), (68, 0, -52), 130, (0.72, 0.82, 1.0), 3.2)
    add_light("Rim", (0.2, 3.2, 2.4), (-55, 0, 180), 280, accent_rgb, 2.2)

def add_box(name, loc, scale, mat, rot=(0,0,0), bevel=0.03):
    bpy.ops.mesh.primitive_cube_add(location=loc, rotation=[math.radians(a) for a in rot])
    o = bpy.context.active_object
    o.name = name
    o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    if bevel > 0:
        mod = o.modifiers.new("Bevel", 'BEVEL')
        mod.width = bevel
        mod.segments = 2
    o.data.materials.append(mat)
    return o

def add_cyl(name, loc, r, depth, mat, rot=(0,0,0), verts=28):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth, location=loc, rotation=[math.radians(a) for a in rot])
    o = bpy.context.active_object
    o.name = name
    o.data.materials.append(mat)
    return o

def add_sphere(name, loc, r, mat, scale=(1,1,1)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16, radius=r, location=loc)
    o = bpy.context.active_object
    o.name = name
    o.scale = scale
    o.data.materials.append(mat)
    return o

def render_icon(filename, accent, builder):
    clear_scene()
    setup_studio(accent)
    builder()
    bpy.context.scene.render.filepath = os.path.join(OUT_DIR, filename)
    bpy.ops.render.render(write_still=True)
    print("RENDERED:", filename)

# 1. Ammo308 (.308 rifle cartridges + olive ammo box)
def build_ammo308():
    brass = make_mat("Brass", (0.85, 0.68, 0.28), 0.92, 0.22)
    copper = make_mat("Copper", (0.78, 0.36, 0.20), 0.92, 0.25)
    box = make_mat("OliveBox", (0.18, 0.23, 0.15), 0.15, 0.55)
    label = make_mat("Label", (0.88, 0.72, 0.24), 0.0, 0.45)
    add_box("Box", (-0.35, 0.2, -0.05), (0.65, 0.36, 0.52), box, (0, 0, -16), 0.04)
    add_box("Stripe", (-0.35, -0.17, 0.05), (0.66, 0.02, 0.14), label, (0, 0, -16), 0.0)
    for i, x in enumerate((0.28, 0.58, 0.88)):
        z = -0.12 + i * 0.02
        add_cyl(f"Case{i}", (x, -0.1, z), 0.11, 0.85, brass, (0, 8, 0))
        bpy.ops.mesh.primitive_cone_add(vertices=24, radius1=0.10, radius2=0.01, depth=0.38, location=(x+0.08, -0.1, z+0.60), rotation=(0, math.radians(8), 0))
        bpy.context.active_object.data.materials.append(copper)

# 2. Grenade (M67 tactical frag grenade)
def build_grenade():
    olive = make_mat("Olive", (0.16, 0.23, 0.14), 0.35, 0.45)
    steel = make_mat("Steel", (0.58, 0.62, 0.66), 0.9, 0.28)
    yellow = make_mat("Band", (0.92, 0.75, 0.18), 0.1, 0.35)
    add_sphere("Body", (0, 0, -0.18), 0.68, olive, (1.0, 1.0, 1.12))
    add_cyl("Band", (0, 0, -0.18), 0.695, 0.12, yellow)
    add_cyl("Fuse", (0, 0, 0.62), 0.20, 0.32, steel)
    add_box("Spoon", (0.38, 0, 0.26), (0.09, 0.14, 0.52), olive, (0, 18, 0), 0.02)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.22, minor_radius=0.032, location=(-0.36, 0, 0.68), rotation=(math.radians(90), 0, 0))
    bpy.context.active_object.data.materials.append(steel)

# 3. Crowbar (classic crimson steel prybar)
def build_crowbar():
    red = make_mat("RedSteel", (0.68, 0.11, 0.10), 0.65, 0.32)
    tip = make_mat("Tip", (0.72, 0.75, 0.80), 0.95, 0.22)
    add_box("Shaft", (0, 0, 0), (0.08, 0.08, 1.25), red, (0, 42, 0), 0.02)
    add_box("Hook1", (0.72, 0, 0.88), (0.28, 0.08, 0.08), red, (0, 12, 0), 0.02)
    add_box("HookTip", (0.94, 0, 0.78), (0.14, 0.09, 0.05), tip, (0, -35, 0), 0.01)
    add_box("TailTip", (-0.88, 0, -0.92), (0.16, 0.09, 0.05), tip, (0, 52, 0), 0.01)

# 4. FireAxe (tactical fire axe)
def build_fireaxe():
    wood = make_mat("Wood", (0.34, 0.20, 0.11), 0.05, 0.6)
    red = make_mat("AxeRed", (0.70, 0.12, 0.10), 0.55, 0.32)
    blade = make_mat("Blade", (0.82, 0.85, 0.90), 0.96, 0.18)
    grip = make_mat("Grip", (0.10, 0.11, 0.12), 0.05, 0.8)
    add_box("Handle", (-0.1, 0, -0.15), (0.08, 0.06, 1.28), wood, (0, 38, 0), 0.02)
    add_box("Grip", (-0.65, 0, -0.82), (0.09, 0.07, 0.32), grip, (0, 38, 0), 0.02)
    add_box("Head", (0.52, 0, 0.64), (0.38, 0.10, 0.26), red, (0, 38, 0), 0.02)
    add_box("Edge", (0.74, 0, 0.44), (0.14, 0.04, 0.30), blade, (0, 38, 0), 0.01)
    bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=0.09, radius2=0.01, depth=0.38, location=(0.24, 0, 0.90), rotation=(0, math.radians(-52), 0))
    bpy.context.active_object.data.materials.append(blade)

# 5. CombatKnife (Bowie knife)
def build_knife():
    blade = make_mat("Blade", (0.78, 0.82, 0.86), 0.95, 0.18)
    guard = make_mat("Brass", (0.78, 0.60, 0.24), 0.9, 0.25)
    handle = make_mat("Leather", (0.14, 0.12, 0.11), 0.05, 0.72)
    add_box("Blade", (0.34, 0, 0.34), (0.14, 0.03, 0.78), blade, (0, 45, 0), 0.01)
    add_box("Guard", (-0.18, 0, -0.18), (0.28, 0.08, 0.06), guard, (0, 45, 0), 0.015)
    add_cyl("Grip", (-0.55, 0, -0.55), 0.10, 0.68, handle, (0, 45, 0))
    add_cyl("Pommel", (-0.84, 0, -0.84), 0.11, 0.10, guard, (0, 45, 0))

# 6. FlareGun (bright emergency signal pistol)
def build_flaregun():
    orange = make_mat("SignalOrange", (0.94, 0.34, 0.08), 0.15, 0.35)
    dark = make_mat("Dark", (0.12, 0.13, 0.15), 0.7, 0.4)
    glow = make_mat("FlareGlow", (1.0, 0.25, 0.15), 0.0, 0.2, (1.0, 0.25, 0.12), 4.0)
    add_cyl("Barrel", (0.25, 0, 0.22), 0.18, 1.25, orange, (0, 90, 0))
    add_cyl("Bore", (0.89, 0, 0.22), 0.12, 0.04, glow, (0, 90, 0))
    add_box("Frame", (-0.25, 0, 0.12), (0.38, 0.16, 0.22), orange, (0, 0, 0), 0.03)
    add_box("Grip", (-0.48, 0, -0.40), (0.16, 0.15, 0.44), dark, (0, -18, 0), 0.03)
    add_box("Trigger", (-0.18, 0, -0.14), (0.04, 0.04, 0.12), dark, (0, 15, 0), 0.0)

# 7. FieldRadio (JGSDF tactical transceiver)
def build_radio():
    body = make_mat("Body", (0.15, 0.18, 0.16), 0.35, 0.5)
    screen = make_mat("Screen", (0.12, 0.35, 0.20), 0.0, 0.2, (0.25, 0.95, 0.45), 3.0)
    metal = make_mat("Metal", (0.35, 0.38, 0.40), 0.85, 0.35)
    amber = make_mat("Led", (1.0, 0.72, 0.18), 0.0, 0.2, (1.0, 0.72, 0.18), 4.0)
    add_box("Chassis", (0, 0, -0.18), (0.48, 0.26, 0.72), body, (0, 0, -18), 0.05)
    add_box("Display", (-0.02, -0.27, 0.12), (0.34, 0.02, 0.20), screen, (0, 0, -18), 0.01)
    add_cyl("Antenna", (0.28, 0.05, 0.88), 0.035, 1.05, metal, (0, 0, 0))
    add_cyl("Knob", (-0.22, 0.02, 0.62), 0.09, 0.16, metal)
    add_sphere("Led", (0.26, -0.28, 0.35), 0.045, amber)

# 8. ArmoryKey (heavy brass military padlock key)
def build_armory_key():
    brass = make_mat("BrassKey", (0.90, 0.72, 0.26), 0.94, 0.22)
    tag = make_mat("RedTag", (0.78, 0.16, 0.14), 0.1, 0.4)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.38, minor_radius=0.08, location=(-0.55, 0, -0.45), rotation=(math.radians(90), 0, math.radians(-35)))
    bpy.context.active_object.data.materials.append(brass)
    add_cyl("Shaft", (0.18, 0, 0.18), 0.07, 1.25, brass, (0, 48, 0))
    add_box("Tooth1", (0.62, 0, 0.32), (0.16, 0.05, 0.08), brass, (0, 48, 0), 0.01)
    add_box("Tooth2", (0.42, 0, 0.14), (0.13, 0.05, 0.08), brass, (0, 48, 0), 0.01)
    add_box("Tag", (-0.75, 0.08, 0.20), (0.26, 0.04, 0.16), tag, (0, -25, 0), 0.02)

# 9. PoliceKey (silver Koban locker key with blue fob)
def build_police_key():
    silver = make_mat("SilverKey", (0.82, 0.86, 0.92), 0.95, 0.18)
    blue = make_mat("BlueTag", (0.14, 0.36, 0.78), 0.15, 0.35)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.36, minor_radius=0.075, location=(-0.52, 0, -0.42), rotation=(math.radians(90), 0, math.radians(-35)))
    bpy.context.active_object.data.materials.append(silver)
    add_cyl("Shaft", (0.20, 0, 0.20), 0.065, 1.22, silver, (0, 48, 0))
    add_box("Tooth1", (0.64, 0, 0.34), (0.15, 0.05, 0.08), silver, (0, 48, 0), 0.01)
    add_box("Tooth2", (0.44, 0, 0.16), (0.11, 0.05, 0.07), silver, (0, 48, 0), 0.01)
    add_box("Fob", (-0.72, 0.08, 0.24), (0.26, 0.05, 0.16), blue, (0, -25, 0), 0.03)

# 10. Kegare (dark cursed violet/crimson ichor orb)
def build_kegare():
    core = make_mat("IchorCore", (0.08, 0.02, 0.12), 0.2, 0.12, (0.58, 0.12, 0.85), 3.6)
    aura = make_mat("CrimsonAura", (0.85, 0.14, 0.32), 0.0, 0.15, (0.95, 0.18, 0.36), 4.5)
    add_sphere("Orb", (0, 0, 0), 0.66, core)
    for i in range(6):
        ang = i * math.pi / 3
        add_sphere(f"Wisp{i}", (math.cos(ang)*0.78, math.sin(ang)*0.3, math.sin(ang)*0.68), 0.14, aura, (1.4, 0.8, 0.8))

# 11. TaintedSpecimen (sealed bio-containment vial with glowing Kegare)
def build_specimen():
    metal = make_mat("Cap", (0.28, 0.32, 0.36), 0.9, 0.28)
    glass = make_mat("Glass", (0.75, 0.88, 0.95), 0.05, 0.10)
    ichor = make_mat("Ichor", (0.65, 0.12, 0.90), 0.0, 0.15, (0.85, 0.16, 1.0), 4.5)
    add_cyl("Tube", (0, 0, 0), 0.34, 1.35, glass, (0, 18, 0))
    add_cyl("Core", (0, 0, -0.08), 0.24, 0.95, ichor, (0, 18, 0))
    add_cyl("TopCap", (0.22, 0, 0.68), 0.38, 0.22, metal, (0, 18, 0))
    add_cyl("BotCap", (-0.22, 0, -0.68), 0.38, 0.22, metal, (0, 18, 0))

# 12. KegareSalve (traditional lacquered healing salve jar with glowing emerald/violet balm)
def build_salve():
    jar = make_mat("Lacquer", (0.16, 0.08, 0.12), 0.3, 0.25)
    gold = make_mat("GoldRim", (0.90, 0.72, 0.28), 0.92, 0.22)
    balm = make_mat("Balm", (0.22, 0.85, 0.60), 0.0, 0.2, (0.30, 1.0, 0.68), 3.4)
    add_cyl("Jar", (0, 0, -0.18), 0.66, 0.72, jar, (12, 0, 0))
    add_cyl("Rim", (0, -0.08, 0.20), 0.70, 0.10, gold, (12, 0, 0))
    add_cyl("Balm", (0, -0.10, 0.23), 0.56, 0.12, balm, (12, 0, 0))
    add_box("Talisman", (0.0, -0.68, -0.15), (0.24, 0.03, 0.32), gold, (12, 0, 0), 0.01)

JOBS = [
    ("item_Ammo308.png", (1.0, 0.82, 0.40), build_ammo308),
    ("item_Grenade.png", (0.75, 0.90, 0.45), build_grenade),
    ("item_Crowbar.png", (1.0, 0.35, 0.28), build_crowbar),
    ("item_FireAxe.png", (1.0, 0.45, 0.30), build_fireaxe),
    ("item_CombatKnife.png", (0.78, 0.88, 1.0), build_knife),
    ("item_FlareGun.png", (1.0, 0.42, 0.18), build_flaregun),
    ("item_FieldRadio.png", (0.35, 1.0, 0.55), build_radio),
    ("item_ArmoryKey.png", (1.0, 0.82, 0.32), build_armory_key),
    ("item_PoliceKey.png", (0.45, 0.75, 1.0), build_police_key),
    ("item_Kegare.png", (0.85, 0.28, 1.0), build_kegare),
    ("item_TaintedSpecimen.png", (0.90, 0.30, 1.0), build_specimen),
    ("item_KegareSalve.png", (0.35, 1.0, 0.72), build_salve),
]

for fname, accent, fn in JOBS:
    render_icon(fname, accent, fn)

print("ALL_ITEM_ICONS_DONE")
