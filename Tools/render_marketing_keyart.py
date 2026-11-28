import bpy
import math
import os
import random

OUT_DIR = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Marketing"
os.makedirs(OUT_DIR, exist_ok=True)

def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def make_mat(name, color, metallic=0.0, roughness=0.5, emission=None, emission_strength=0.0, coat=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat
    if emission:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return m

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

def add_cyl(name, loc, r, depth, mat, rot=(0,0,0), verts=24):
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

def build_r6_survivor(loc, yaw_deg, mats):
    # Classic iconic R6 survivor silhouette aiming a tactical rifle downrange
    parent = bpy.data.objects.new("Survivor", None)
    bpy.context.collection.objects.link(parent)
    parent.location = loc
    parent.rotation_euler = (0, 0, math.radians(yaw_deg))

    def part(name, l, s, m, r=(0,0,0), b=0.04):
        o = add_box(name, l, s, m, r, b)
        o.parent = parent
        return o

    # Legs (wide combat stance)
    part("LegL", (-0.28, -0.10, 0.50), (0.24, 0.24, 0.50), mats["pants"], (8, -4, 0))
    part("LegR", (0.28, 0.14, 0.50), (0.24, 0.24, 0.50), mats["pants"], (-10, 4, 0))
    # Torso + tactical vest + backpack
    part("Torso", (0.0, 0.0, 1.48), (0.50, 0.26, 0.50), mats["jacket"], (0, 0, 0), 0.05)
    part("Vest", (0.0, 0.0, 1.50), (0.54, 0.30, 0.42), mats["vest"], (0, 0, 0), 0.03)
    part("Pack", (0.0, -0.34, 1.52), (0.38, 0.16, 0.38), mats["pack"], (0, 0, 0), 0.04)
    # Head + tactical helmet + visor rim
    part("Head", (0.0, 0.03, 2.25), (0.30, 0.30, 0.30), mats["skin"], (0, 0, 8), 0.08)
    part("Helmet", (0.0, 0.02, 2.40), (0.34, 0.35, 0.22), mats["helmet"], (-4, 0, 8), 0.08)
    part("Mask", (0.0, 0.28, 2.18), (0.26, 0.08, 0.14), mats["vest"], (0, 0, 8), 0.02)
    # Arms raised aiming rifle forward (+Y)
    part("ArmR", (0.62, 0.35, 1.72), (0.20, 0.48, 0.20), mats["jacket"], (6, 0, -14))
    part("ArmL", (-0.36, 0.58, 1.66), (0.20, 0.50, 0.20), mats["jacket"], (8, 0, 26))
    # Tactical M4 Carbine + scope + barrel + muzzle flash
    part("Receiver", (0.24, 0.72, 1.74), (0.08, 0.52, 0.12), mats["gun"], (0, 0, 4), 0.015)
    part("Stock", (0.30, 0.12, 1.70), (0.07, 0.30, 0.13), mats["vest"], (0, 0, 4), 0.015)
    part("Barrel", (0.19, 1.48, 1.78), (0.035, 0.48, 0.035), mats["gun"], (0, 0, 4), 0.005)
    part("Mag", (0.24, 0.80, 1.50), (0.06, 0.10, 0.22), mats["gun"], (-12, 0, 4), 0.01)
    part("Scope", (0.24, 0.68, 1.90), (0.055, 0.22, 0.055), mats["gun"], (0, 0, 4), 0.01)
    # Blazing muzzle flash star at barrel tip
    part("Flash1", (0.14, 2.08, 1.78), (0.36, 0.04, 0.06), mats["flash"], (0, 25, 4), 0.0)
    part("Flash2", (0.14, 2.08, 1.78), (0.06, 0.04, 0.38), mats["flash"], (0, 25, 4), 0.0)
    part("FlashCore", (0.14, 2.02, 1.78), (0.14, 0.32, 0.14), mats["flash"], (0, 0, 4), 0.04)
    return parent

def build_zombie(name, loc, yaw_deg, scale_mult, mats, is_oni=False):
    parent = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(parent)
    parent.location = loc
    parent.rotation_euler = (0, 0, math.radians(yaw_deg))
    parent.scale = (scale_mult, scale_mult, scale_mult)

    def part(pn, l, s, m, r=(0,0,0), b=0.04):
        o = add_box(pn, l, s, m, r, b)
        o.parent = parent
        return o

    part("LegL", (-0.25, -0.1, 0.50), (0.22, 0.22, 0.50), mats["zcloth"], (10, 0, 0))
    part("LegR", (0.25, 0.12, 0.50), (0.22, 0.22, 0.50), mats["zcloth"], (-12, 0, 0))
    part("Torso", (0, 0.08, 1.48), (0.48, 0.26, 0.50), mats["zcloth"], (14, 0, 0))
    part("Head", (0, 0.22, 2.22), (0.28, 0.28, 0.28), mats["zskin"], (16, 0, random.uniform(-12, 12)), 0.06)
    # Reaching arms
    part("ArmL", (-0.64, 0.55, 1.72), (0.18, 0.48, 0.18), mats["zskin"], (18, 0, 8))
    part("ArmR", (0.64, 0.62, 1.66), (0.18, 0.48, 0.18), mats["zskin"], (8, 0, -10))
    # Glowing crimson eyes
    part("EyeL", (-0.10, 0.52, 2.24), (0.045, 0.03, 0.035), mats["redeye"], (0,0,0), 0.0)
    part("EyeR", (0.10, 0.52, 2.24), (0.045, 0.03, 0.035), mats["redeye"], (0,0,0), 0.0)
    if is_oni:
        part("HornL", (-0.22, 0.24, 2.66), (0.07, 0.07, 0.30), mats["horn"], (-12, -20, 0), 0.01)
        part("HornR", (0.22, 0.24, 2.66), (0.07, 0.07, 0.30), mats["horn"], (-12, 20, 0), 0.01)
    return parent

def build_castle_bg(loc, mats):
    cx, cy, cz = loc
    # Monumental Shimokawa Castle Keep silhouette on the hill behind the horde
    add_box("Ishigaki", (cx, cy, cz + 2.5), (8.5, 6.5, 2.6), mats["stone"], (0,0,0), 0.1)
    tiers = [
        (6.4, 2.2, cz + 6.4, 7.8),
        (5.0, 2.0, cz + 9.4, 6.4),
        (3.8, 1.8, cz + 12.1, 5.2),
        (2.6, 1.6, cz + 14.5, 4.0),
    ]
    for i, (w, h, z, rw) in enumerate(tiers):
        add_box(f"Wall{i}", (cx, cy, z), (w, w*0.8, h), mats["plaster"], (0,0,0), 0.06)
        add_box(f"Roof{i}", (cx, cy, z + h + 0.35), (rw, rw*0.85, 0.55), mats["roof"], (0,0,0), 0.04)
        # Glowing warm shoji windows
        for wi in (-1, 0, 1):
            if i == 3 and wi != 0: continue
            add_box(f"Win{i}_{wi}", (cx + wi * (w * 0.45), cy - w*0.8 - 0.05, z), (0.42, 0.06, 0.65), mats["window"], (0,0,0), 0.0)
    # Crown peak + golden Shachihoko finials
    add_box("Crown", (cx, cy, cz + 17.2), (2.2, 2.0, 0.9), mats["roof"], (0,0,0), 0.05)
    add_box("FinialL", (cx - 1.5, cy, cz + 18.4), (0.25, 0.25, 0.75), mats["gold"], (0, -18, 0), 0.02)
    add_box("FinialR", (cx + 1.5, cy, cz + 18.4), (0.25, 0.25, 0.75), mats["gold"], (0, 18, 0), 0.02)

def build_torii(loc, mats):
    tx, ty, tz = loc
    add_cyl("ToriiL", (tx - 3.6, ty, tz + 3.4), 0.34, 6.8, mats["torii"])
    add_cyl("ToriiR", (tx + 3.6, ty, tz + 3.4), 0.34, 6.8, mats["torii"])
    add_box("Kasagi", (tx, ty, tz + 6.9), (5.4, 0.48, 0.38), mats["roof"], (0,0,0), 0.05)
    add_box("Shimaki", (tx, ty, tz + 6.5), (5.0, 0.38, 0.28), mats["torii"], (0,0,0), 0.04)
    add_box("Nuki", (tx, ty, tz + 5.3), (4.4, 0.26, 0.24), mats["torii"], (0,0,0), 0.03)
    add_box("Gakuzuka", (tx, ty, tz + 5.9), (0.42, 0.32, 0.55), mats["gold"], (0,0,0), 0.02)

def setup_world_and_scene():
    clear_scene()
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = 48
    scene.cycles.use_denoising = True
    scene.render.image_settings.file_format = 'PNG'
    scene.view_settings.view_transform = 'AgX'
    scene.view_settings.look = 'AgX - Punchy'

    # Dark moody Japanese night sky + atmospheric volumetric fog
    world = bpy.data.worlds.new("NightFog")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    bg.inputs["Color"].default_value = (0.012, 0.018, 0.032, 1.0)
    bg.inputs["Strength"].default_value = 0.55
    vol = nt.nodes.new("ShaderNodeVolumeScatter")
    vol.inputs["Color"].default_value = (0.28, 0.34, 0.46, 1.0)
    vol.inputs["Density"].default_value = 0.016
    vol.inputs["Anisotropy"].default_value = 0.62
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])
    nt.links.new(vol.outputs["Volume"], out.inputs["Volume"])

    mats = {
        "wetstone": make_mat("WetStone", (0.045, 0.048, 0.055), 0.15, 0.14, coat=0.85),
        "stone":    make_mat("Stone", (0.08, 0.085, 0.095), 0.05, 0.72),
        "plaster":  make_mat("Plaster", (0.42, 0.40, 0.36), 0.0, 0.78),
        "roof":     make_mat("Roof", (0.04, 0.048, 0.065), 0.25, 0.38),
        "torii":    make_mat("Torii", (0.42, 0.055, 0.045), 0.1, 0.45),
        "gold":     make_mat("Gold", (0.85, 0.62, 0.18), 0.92, 0.25),
        "window":   make_mat("Win", (1.0, 0.74, 0.32), 0.0, 0.2, (1.0, 0.70, 0.24), 5.0),
        "lantern":  make_mat("Lantern", (1.0, 0.65, 0.22), 0.0, 0.2, (1.0, 0.58, 0.18), 14.0),
        "moon":     make_mat("Moon", (0.86, 0.90, 1.0), 0.0, 0.5, (0.78, 0.86, 1.0), 7.5),
        "jacket":   make_mat("Jacket", (0.11, 0.13, 0.12), 0.05, 0.65),
        "vest":     make_mat("Vest", (0.055, 0.06, 0.065), 0.25, 0.48),
        "pants":    make_mat("Pants", (0.07, 0.075, 0.085), 0.05, 0.72),
        "pack":     make_mat("Pack", (0.14, 0.12, 0.08), 0.05, 0.75),
        "helmet":   make_mat("Helmet", (0.08, 0.10, 0.08), 0.35, 0.38),
        "skin":     make_mat("Skin", (0.72, 0.58, 0.44), 0.0, 0.55),
        "gun":      make_mat("Gun", (0.06, 0.065, 0.072), 0.88, 0.28),
        "flash":    make_mat("Flash", (1.0, 0.78, 0.32), 0.0, 0.1, (1.0, 0.62, 0.16), 48.0),
        "zcloth":   make_mat("ZCloth", (0.05, 0.052, 0.058), 0.05, 0.82),
        "zskin":    make_mat("ZSkin", (0.14, 0.15, 0.14), 0.05, 0.62),
        "redeye":   make_mat("RedEye", (1.0, 0.08, 0.08), 0.0, 0.1, (1.0, 0.10, 0.08), 26.0),
        "horn":     make_mat("Horn", (0.28, 0.22, 0.18), 0.15, 0.45),
        "kegare":   make_mat("Kegare", (0.55, 0.06, 0.20), 0.0, 0.2, (0.95, 0.12, 0.28), 12.0),
    }

    # Rain-slicked cobblestone road / courtyard floor (reflects muzzle flash, lanterns & crimson mist!)
    add_box("Ground", (0, 22, -0.2), (45, 55, 0.2), mats["wetstone"], (0,0,0), 0.0)
    # Stone curbs + low broken barricade cover
    add_box("CurbL", (-6.2, 18, 0.3), (0.6, 36, 0.35), mats["stone"], (0,0,0), 0.04)
    add_box("CurbR", (6.2, 18, 0.3), (0.6, 36, 0.35), mats["stone"], (0,0,0), 0.04)
    add_box("BarricadeL", (-3.8, 4.5, 0.55), (1.8, 0.35, 0.55), mats["stone"], (0,0,18), 0.04)

    # Stone lanterns along left and right sides creating dramatic atmospheric pools of amber light
    for ly in (8.0, 18.0, 29.0):
        for lx in (-5.6, 5.6):
            add_box("LPost", (lx, ly, 1.3), (0.26, 0.26, 1.3), mats["stone"], (0,0,0), 0.03)
            add_box("LGlow", (lx, ly, 2.85), (0.24, 0.24, 0.32), mats["lantern"], (0,0,0), 0.02)
            add_box("LCap", (lx, ly, 3.32), (0.52, 0.52, 0.15), mats["roof"], (0,0,0), 0.03)

    # Torii gate framing the path to Shimokawa Castle
    build_torii((0.6, 22.0, 0.0), mats)

    # Monumental Shimokawa Castle rising in the moonlit mist behind the Torii
    build_castle_bg((2.4, 42.0, 0.0), mats)

    # Giant ominous pale full moon glowing behind the Castle silhouette!
    add_sphere("Moon", (-5.5, 62.0, 21.5), 5.6, mats["moon"])

    # Hero R6 Survivor in dramatic foreground-left (3/4 back-side combat pose aiming into the horde!)
    build_r6_survivor((-2.1, 2.2, 0.0), -18, mats)

    # Looming Oni of Shimokawa-jo + Shambler Horde emerging through the crimson-lit Torii!
    build_zombie("OniBoss", (1.6, 15.5, 0.0), 170, 1.65, mats, is_oni=True)
    horde_spots = [
        (-1.2, 10.5, 165, 1.02),
        (2.4, 9.6, 192, 0.98),
        (0.2, 12.2, 178, 1.05),
        (-2.8, 13.8, 158, 1.00),
        (3.8, 13.0, 198, 1.04),
        (-0.8, 16.8, 175, 0.96),
        (3.2, 17.5, 185, 1.08),
    ]
    for i, (hx, hy, hyaw, hsc) in enumerate(horde_spots):
        build_zombie(f"Zom{i}", (hx, hy, 0.0), hyaw, hsc, mats)

    # Dramatic cinematic lighting:
    # 1. Cold blue moonlight rim from behind Castle
    ml = bpy.data.lights.new("MoonLight", type='SUN')
    ml.energy = 1.6; ml.color = (0.52, 0.68, 1.0); ml.angle = math.radians(4)
    mo = bpy.data.objects.new("MoonLight", ml)
    bpy.context.collection.objects.link(mo)
    mo.rotation_euler = (math.radians(-32), math.radians(-12), math.radians(168))

    # 2. Blazing warm amber muzzle flash point light lighting survivor + wet road + foreground zombies!
    fl = bpy.data.lights.new("MuzzleLight", type='POINT')
    fl.energy = 650; fl.color = (1.0, 0.64, 0.22); fl.shadow_soft_size = 0.25
    fo = bpy.data.objects.new("MuzzleLight", fl)
    bpy.context.collection.objects.link(fo)
    fo.location = (-1.3, 4.3, 1.85)

    # 3. Tactical flashlight spotlight beam slicing through the volumetric fog onto the horde!
    sp = bpy.data.lights.new("Flashlight", type='SPOT')
    sp.energy = 1600; sp.color = (0.94, 0.96, 1.0); sp.spot_size = math.radians(28); sp.spot_blend = 0.45
    spo = bpy.data.objects.new("Flashlight", sp)
    bpy.context.collection.objects.link(spo)
    spo.location = (-1.3, 4.1, 1.72)
    spo.rotation_euler = (math.radians(88), 0, math.radians(-16))

    # 4. Crimson Kegare under-glow behind the Oni & Torii gate (classic horror depth separation!)
    kl = bpy.data.lights.new("KegareGlow", type='POINT')
    kl.energy = 2800; kl.color = (1.0, 0.14, 0.22); kl.shadow_soft_size = 2.0
    ko = bpy.data.objects.new("KegareGlow", kl)
    bpy.context.collection.objects.link(ko)
    ko.location = (1.5, 19.5, 2.8)

    # 5. Soft rim light on survivor helmet/shoulders so silhouette pops cleanly
    rl = bpy.data.lights.new("HeroRim", type='AREA')
    rl.energy = 160; rl.color = (0.55, 0.75, 1.0); rl.size = 2.5
    ro = bpy.data.objects.new("HeroRim", rl)
    bpy.context.collection.objects.link(ro)
    ro.location = (-4.5, 0.5, 3.4)
    ro.rotation_euler = (math.radians(55), 0, math.radians(-58))

    return scene

scene = setup_world_and_scene()

# --- RENDER 1: 16:9 WIDESCREEN HERO THUMBNAIL (1920x1080) ---
cam_d = bpy.data.cameras.new("HeroCam")
cam_d.lens = 34
cam_d.dof.use_dof = True
cam_d.dof.focus_distance = 13.5
cam_d.dof.aperture_fstop = 4.0
cam = bpy.data.objects.new("HeroCam", cam_d)
bpy.context.collection.objects.link(cam)
cam.location = (-4.2, -1.6, 1.65)
cam.rotation_euler = (math.radians(84), math.radians(-2.5), math.radians(-24))
scene.camera = cam
scene.render.resolution_x = 1920
scene.render.resolution_y = 1080
scene.render.filepath = os.path.join(OUT_DIR, "thumbnail_clean_1920x1080.png")
bpy.ops.render.render(write_still=True)
print("RENDERED_HERO_1920")

# --- RENDER 2: 1:1 SQUARE GAME ICON (512x512) — dramatic close-up framing Survivor + Horde + Castle ---
cam_d.lens = 38
cam.location = (-3.6, -1.0, 1.75)
cam.rotation_euler = (math.radians(82), math.radians(-1.5), math.radians(-22))
scene.render.resolution_x = 512
scene.render.resolution_y = 512
scene.render.filepath = os.path.join(OUT_DIR, "icon_clean_512x512.png")
bpy.ops.render.render(write_still=True)
print("RENDERED_ICON_512")
