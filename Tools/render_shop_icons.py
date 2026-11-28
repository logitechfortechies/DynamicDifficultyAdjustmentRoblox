# render_shop_icons.py — Render 5 dark Japanese survival-horror 3D Gamepass icons (512x512 PNG) in Blender 5.3
import bpy, math, os
from mathutils import Vector

OUT_DIR = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Shop"
os.makedirs(OUT_DIR, exist_ok=True)

def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.device = 'CPU'
    sc.cycles.samples = 40
    sc.cycles.use_denoising = True
    sc.render.resolution_x = 512
    sc.render.resolution_y = 512
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = 'PNG'
    sc.render.image_settings.color_mode = 'RGBA'
    sc.view_settings.view_transform = 'AgX'
    sc.view_settings.look = 'AgX - High Contrast'
    # Dark vignette world
    w = bpy.data.worlds.new("ShopWorld")
    sc.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.015, 0.016, 0.02, 1.0)
        bg.inputs[1].default_value = 0.8
    # Camera
    cam_d = bpy.data.cameras.new("Cam")
    cam_d.lens = 55
    cam = bpy.data.objects.new("Cam", cam_d)
    sc.collection.objects.link(cam)
    cam.location = (0, -5.2, 0.35)
    cam.rotation_euler = (math.radians(86), 0, 0)
    sc.camera = cam
    return sc

def mat(name, color, metallic=0.0, roughness=0.4, emission=None, emit_strength=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission and emit_strength > 0:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emit_strength
    return m

def add_light(name, loc, rot_deg, color, energy, size=2.5):
    ld = bpy.data.lights.new(name, type='AREA')
    ld.color = color
    ld.energy = energy
    ld.size = size
    lo = bpy.data.objects.new(name, ld)
    bpy.context.scene.collection.objects.link(lo)
    lo.location = loc
    lo.rotation_euler = tuple(math.radians(a) for a in rot_deg)
    return lo

def add_backdrop(accent_color):
    # Dark metallic emblem disc + glowing outer ring behind every icon
    bpy.ops.mesh.primitive_cylinder_add(vertices=64, radius=1.95, depth=0.14, location=(0, 0.55, 0), rotation=(math.radians(90), 0, 0))
    disc = bpy.context.active_object
    disc.data.materials.append(mat("Obsidian", (0.03, 0.033, 0.04), metallic=0.75, roughness=0.28))
    bpy.ops.mesh.primitive_torus_add(major_segments=64, minor_segments=16, major_radius=1.92, minor_radius=0.065, location=(0, 0.46, 0), rotation=(math.radians(90), 0, 0))
    ring = bpy.context.active_object
    ring.data.materials.append(mat("RingGlow", accent_color, metallic=0.9, roughness=0.2, emission=accent_color, emit_strength=2.2))
    # Subtle studio lighting
    add_light("Key", (-2.8, -3.5, 3.0), (55, 0, -38), (1.0, 0.94, 0.86), 240, 2.5)
    add_light("Rim", (2.6, 1.5, 2.5), (125, 0, 35), accent_color, 320, 2.0)
    add_light("Fill", (2.4, -3.6, -1.6), (110, 0, 32), (0.35, 0.45, 0.65), 85, 3.0)

def render_to(filename):
    path = os.path.join(OUT_DIR, filename)
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("RENDERED:", path)

# 1. VIP Survivor: Gold Imperial Crown / Crest with crimson gem
def build_vip():
    clear_scene()
    gold = mat("Gold", (0.95, 0.72, 0.22), metallic=0.96, roughness=0.2)
    crimson = mat("Crimson", (0.85, 0.12, 0.12), metallic=0.1, roughness=0.12, emission=(0.95, 0.15, 0.12), emit_strength=2.8)
    dark = mat("DarkGold", (0.28, 0.2, 0.08), metallic=0.9, roughness=0.35)
    add_backdrop((1.0, 0.76, 0.25))
    # Crown base band
    bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=0.95, depth=0.36, location=(0, 0, -0.45))
    o = bpy.context.active_object; o.rotation_euler = (math.radians(14), 0, 0); o.data.materials.append(gold)
    # 5 crown spires
    for i in range(5):
        ang = math.radians(-64 + i * 32)
        h = 1.05 if i == 2 else (0.82 if i in (1, 3) else 0.65)
        x = math.sin(ang) * 0.85
        y = -math.cos(ang) * 0.45
        bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.22, radius2=0.03, depth=h, location=(x, y, -0.25 + h * 0.48))
        sp = bpy.context.active_object
        sp.rotation_euler = (math.radians(12), math.radians(-x * 16), math.radians(45))
        sp.data.materials.append(gold)
        # Tip orb
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.085, location=(x * 1.06, y - 0.05, -0.25 + h * 0.98))
        orb = bpy.context.active_object
        orb.data.materials.append(crimson if i == 2 else gold)
    # Center shield emblem with crimson diamond
    bpy.ops.mesh.primitive_cube_add(size=0.52, location=(0, -0.58, -0.42), rotation=(math.radians(14), math.radians(45), 0))
    gem = bpy.context.active_object; gem.scale = (0.7, 0.35, 0.7); gem.data.materials.append(crimson)
    # Japanese laurel arc behind
    bpy.ops.mesh.primitive_torus_add(major_radius=1.35, minor_radius=0.05, location=(0, 0.22, -0.05), rotation=(math.radians(90), 0, 0))
    bpy.context.active_object.data.materials.append(dark)
    render_to("gp_vip.png")

# 2. Expanded Pack (+8 Slots): Tactical olive-black field rucksack with gold clasps & ammo pouch
def build_pack():
    clear_scene()
    canvas = mat("Canvas", (0.14, 0.17, 0.13), metallic=0.05, roughness=0.72)
    strap = mat("Strap", (0.05, 0.055, 0.06), metallic=0.1, roughness=0.55)
    gold = mat("Buckle", (0.92, 0.7, 0.24), metallic=0.92, roughness=0.25)
    glow = mat("PlusGlow", (0.35, 0.88, 0.52), metallic=0.1, roughness=0.2, emission=(0.3, 0.9, 0.5), emit_strength=3.0)
    add_backdrop((0.32, 0.82, 0.48))
    # Main backpack body
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0.05, -0.05))
    b = bpy.context.active_object; b.scale = (0.95, 0.55, 1.15); b.rotation_euler = (0, 0, math.radians(-14))
    bpy.ops.object.modifier_add(type='BEVEL'); b.modifiers['Bevel'].width = 0.14; b.modifiers['Bevel'].segments = 4
    b.data.materials.append(canvas)
    # Top flap
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, -0.08, 0.65))
    fl = bpy.context.active_object; fl.scale = (0.98, 0.58, 0.32); fl.rotation_euler = (math.radians(8), 0, math.radians(-14))
    bpy.ops.object.modifier_add(type='BEVEL'); fl.modifiers['Bevel'].width = 0.09; fl.modifiers['Bevel'].segments = 3
    fl.data.materials.append(canvas)
    # Front pocket
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.06, -0.45, -0.35))
    pk = bpy.context.active_object; pk.scale = (0.68, 0.28, 0.52); pk.rotation_euler = (0, 0, math.radians(-14))
    bpy.ops.object.modifier_add(type='BEVEL'); pk.modifiers['Bevel'].width = 0.08; pk.modifiers['Bevel'].segments = 3
    pk.data.materials.append(strap)
    # Two vertical straps + gold buckles
    for sx in (-0.36, 0.36):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(sx, -0.52, 0.15))
        st = bpy.context.active_object; st.scale = (0.11, 0.08, 0.95); st.rotation_euler = (0, 0, math.radians(-14))
        st.data.materials.append(strap)
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(sx, -0.58, 0.28))
        bk = bpy.context.active_object; bk.scale = (0.15, 0.09, 0.14); bk.rotation_euler = (0, 0, math.radians(-14))
        bk.data.materials.append(gold)
    # Glowing "+" badge on top right
    for sc in ((0.46, 0.08, 0.14), (0.14, 0.08, 0.46)):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.88, -0.55, 0.78))
        p = bpy.context.active_object; p.scale = sc; p.data.materials.append(glow)
    render_to("gp_pack.png")

# 3. Tactical Starter Kit: Steel pistol + syringe + frag grenade
def build_tactical():
    clear_scene()
    steel = mat("GunSteel", (0.22, 0.24, 0.27), metallic=0.88, roughness=0.28)
    grip = mat("Grip", (0.05, 0.05, 0.055), metallic=0.1, roughness=0.7)
    brass = mat("Brass", (0.9, 0.68, 0.22), metallic=0.95, roughness=0.22)
    olive = mat("Grenade", (0.18, 0.26, 0.14), metallic=0.25, roughness=0.45)
    med = mat("MedGreen", (0.2, 0.85, 0.45), metallic=0.1, roughness=0.15, emission=(0.15, 0.9, 0.4), emit_strength=2.5)
    add_backdrop((0.95, 0.58, 0.18))
    # Pistol slide & frame (angled hero)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(-0.15, -0.15, 0.42))
    sl = bpy.context.active_object; sl.scale = (1.45, 0.22, 0.30); sl.rotation_euler = (0, math.radians(-18), math.radians(10))
    bpy.ops.object.modifier_add(type='BEVEL'); sl.modifiers['Bevel'].width = 0.04; sl.modifiers['Bevel'].segments = 2
    sl.data.materials.append(steel)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(-0.62, -0.12, -0.12))
    gr = bpy.context.active_object; gr.scale = (0.34, 0.20, 0.78); gr.rotation_euler = (0, math.radians(-32), math.radians(10))
    gr.data.materials.append(grip)
    # Brass magazine accent
    bpy.ops.mesh.primitive_cylinder_add(radius=0.06, depth=0.32, location=(0.55, -0.1, 0.48), rotation=(0, math.radians(72), 0))
    bpy.context.active_object.data.materials.append(brass)
    # Frag grenade bottom right
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=12, radius=0.40, location=(0.75, -0.25, -0.58))
    gn = bpy.context.active_object; gn.scale = (0.9, 0.9, 1.15); gn.data.materials.append(olive)
    bpy.ops.mesh.primitive_cylinder_add(radius=0.13, depth=0.24, location=(0.75, -0.25, -0.05))
    bpy.context.active_object.data.materials.append(brass)
    # Health injector bottom left
    bpy.ops.mesh.primitive_cylinder_add(radius=0.14, depth=0.95, location=(-0.72, -0.32, -0.78), rotation=(0, math.radians(68), math.radians(-12)))
    bpy.context.active_object.data.materials.append(med)
    render_to("gp_tactical.png")

# 4. Onmyodo Adept: Floating Shinto Ofuda talisman surrounded by glowing spirit flames
def build_onmyodo():
    clear_scene()
    paper = mat("OfudaPaper", (0.92, 0.86, 0.72), metallic=0.0, roughness=0.75)
    ink = mat("Vermilion", (0.85, 0.14, 0.1), metallic=0.1, roughness=0.35, emission=(0.9, 0.18, 0.1), emit_strength=1.4)
    flame = mat("SpiritFlame", (0.45, 0.78, 1.0), metallic=0.0, roughness=0.1, emission=(0.45, 0.82, 1.0), emit_strength=4.5)
    purple = mat("KegarePurple", (0.58, 0.25, 0.95), metallic=0.1, roughness=0.2, emission=(0.6, 0.28, 1.0), emit_strength=3.0)
    add_backdrop((0.55, 0.35, 1.0))
    # Main talisman slip
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, -0.1, 0))
    card = bpy.context.active_object; card.scale = (0.72, 0.04, 1.65); card.rotation_euler = (math.radians(8), math.radians(-8), math.radians(10))
    card.data.materials.append(paper)
    # Red border & brush seal bars on front
    for z_off, sx, sz in ((0.55, 0.44, 0.10), (0.25, 0.32, 0.14), (-0.08, 0.48, 0.10), (-0.38, 0.26, 0.24), (-0.65, 0.38, 0.08)):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.02, -0.15, z_off))
        st = bpy.context.active_object; st.scale = (sx, 0.03, sz); st.rotation_euler = (math.radians(8), math.radians(-8), math.radians(10))
        st.data.materials.append(ink)
    # Orbiting spirit flame orbs
    for i, (ox, oy, oz, m) in enumerate([(-0.92, -0.25, 0.55, flame), (0.95, -0.2, 0.38, purple), (-0.82, -0.3, -0.62, purple), (0.85, -0.28, -0.52, flame)]):
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.18 if i % 2 == 0 else 0.14, location=(ox, oy, oz))
        bpy.context.active_object.data.materials.append(m)
    # Sacred rope ring
    bpy.ops.mesh.primitive_torus_add(major_radius=1.18, minor_radius=0.055, location=(0, 0.15, 0), rotation=(math.radians(85), math.radians(15), 0))
    bpy.context.active_object.data.materials.append(flame)
    render_to("gp_onmyodo.png")

# 5. Raijin Priority Strike: Attack helicopter silhouette + red crosshair reticle & missiles
def build_gunship():
    clear_scene()
    hull = mat("ChopperHull", (0.16, 0.18, 0.2), metallic=0.75, roughness=0.35)
    glass = mat("Canopy", (0.04, 0.07, 0.1), metallic=0.95, roughness=0.08)
    red = mat("TargetRed", (0.95, 0.18, 0.14), metallic=0.2, roughness=0.2, emission=(1.0, 0.2, 0.14), emit_strength=3.8)
    amber = mat("FlareAmber", (1.0, 0.65, 0.18), metallic=0.2, roughness=0.2, emission=(1.0, 0.68, 0.2), emit_strength=3.5)
    add_backdrop((0.95, 0.22, 0.18))
    # Fuselage
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.55, location=(0, -0.1, 0.05))
    f = bpy.context.active_object; f.scale = (1.65, 0.62, 0.68); f.rotation_euler = (0, math.radians(-12), math.radians(18))
    f.data.materials.append(hull)
    # Tail boom
    bpy.ops.mesh.primitive_cylinder_add(radius=0.13, depth=1.35, location=(0.95, 0.15, 0.35), rotation=(0, math.radians(78), math.radians(18)))
    bpy.context.active_object.data.materials.append(hull)
    # Cockpit glass
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.38, location=(-0.52, -0.32, 0.06))
    c = bpy.context.active_object; c.scale = (1.1, 0.65, 0.62); c.data.materials.append(glass)
    # Stub wings + missiles
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.05, -0.1, -0.08))
    w = bpy.context.active_object; w.scale = (0.35, 1.55, 0.08); w.rotation_euler = (0, math.radians(-12), math.radians(18))
    w.data.materials.append(hull)
    for y_off in (-0.65, 0.45):
        bpy.ops.mesh.primitive_cylinder_add(radius=0.075, depth=0.65, location=(-0.15, y_off - 0.15, -0.25), rotation=(0, math.radians(78), math.radians(18)))
        bpy.context.active_object.data.materials.append(amber)
    # Main rotor blur disc
    bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=1.25, depth=0.03, location=(0.05, -0.05, 0.56))
    r = bpy.context.active_object; r.rotation_euler = (math.radians(8), math.radians(-12), 0); r.data.materials.append(hull)
    # Glowing red target reticle ring in front
    bpy.ops.mesh.primitive_torus_add(major_radius=0.95, minor_radius=0.03, location=(-0.2, -0.65, -0.2), rotation=(math.radians(90), 0, 0))
    bpy.context.active_object.data.materials.append(red)
    for sc in ((0.45, 0.03, 0.05), (0.05, 0.03, 0.45)):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(-0.2, -0.65, -0.2))
        cr = bpy.context.active_object; cr.scale = sc; cr.data.materials.append(red)
    render_to("gp_gunship.png")

build_vip()
build_pack()
build_tactical()
build_onmyodo()
build_gunship()
print("ALL_SHOP_ICONS_DONE")
