# render_shop_icons_real.py — Render 5 high-impact 512x512 Gamepass icons using ACTUAL game models in Blender Cycles
import bpy, math, os
from mathutils import Vector, Euler

ROOT = r"C:\Users\ACER\Documents\TheLastNoobian"
ASSETS = os.path.join(ROOT, "Assets")
OUT_DIR = os.path.join(ASSETS, "Shop")
os.makedirs(OUT_DIR, exist_ok=True)

def setup_cycles(res=512, samples=48):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.samples = samples
    sc.cycles.use_denoising = True
    try:
        prefs = bpy.context.preferences.addons['cycles'].preferences
        for dev_type in ('OPTIX', 'CUDA'):
            try:
                prefs.compute_device_type = dev_type
                prefs.get_devices()
                devs = [d for d in prefs.devices if d.type == dev_type]
                if devs:
                    for d in prefs.devices:
                        d.use = (d.type == dev_type)
                    sc.cycles.device = 'GPU'
                    break
            except Exception:
                pass
    except Exception:
        sc.cycles.device = 'CPU'
    sc.render.resolution_x = res
    sc.render.resolution_y = res
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = 'PNG'
    sc.render.image_settings.color_mode = 'RGBA'
    sc.render.film_transparent = False
    sc.view_settings.view_transform = 'AgX'
    sc.view_settings.look = 'AgX - High Contrast'
    sc.view_settings.exposure = 0.25

    w = bpy.data.worlds.new("ShopWorld")
    sc.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.012, 0.014, 0.018, 1.0)
        bg.inputs[1].default_value = 0.65

    cam_d = bpy.data.cameras.new("Cam")
    cam_d.lens = 58
    cam_d.clip_end = 500
    cam = bpy.data.objects.new("Cam", cam_d)
    sc.collection.objects.link(cam)
    cam.location = (0, -5.6, 0.22)
    cam.rotation_euler = (math.radians(88), 0, 0)
    sc.camera = cam
    return sc

def make_mat(name, color, metallic=0.0, roughness=0.4, emission=None, emit_strength=0.0, alpha=1.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Alpha"].default_value = alpha
    if emission and emit_strength > 0:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emit_strength
    return m

def make_pbr_tex_mat(name, tex_dir, prefix):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    def load_img(suffix, colorspace='sRGB'):
        p = os.path.join(tex_dir, f"{prefix}_{suffix}.png")
        if not os.path.exists(p):
            return None
        img = bpy.data.images.load(p, check_existing=True)
        img.colorspace_settings.name = colorspace
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = img
        return n
    c = load_img("color", 'sRGB')
    if c: nt.links.new(c.outputs["Color"], bsdf.inputs["Base Color"])
    r = load_img("rough", 'Non-Color')
    if r: nt.links.new(r.outputs["Color"], bsdf.inputs["Roughness"])
    mt = load_img("metal", 'Non-Color')
    if mt: nt.links.new(mt.outputs["Color"], bsdf.inputs["Metallic"])
    nm = load_img("normal", 'Non-Color')
    if nm:
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(nm.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    return m

def add_area(name, loc, target, color, energy, size=2.4):
    ld = bpy.data.lights.new(name, type='AREA')
    ld.color = color
    ld.energy = energy
    ld.size = size
    lo = bpy.data.objects.new(name, ld)
    bpy.context.scene.collection.objects.link(lo)
    lo.location = Vector(loc)
    lo.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    return lo

def add_emblem_backdrop(accent_color):
    # Sleek obsidian disc + crisp thin luminous ring + moody radial vignette
    bpy.ops.mesh.primitive_cylinder_add(vertices=72, radius=2.12, depth=0.14, location=(0, 1.35, 0), rotation=(math.radians(90), 0, 0))
    disc = bpy.context.active_object
    disc.data.materials.append(make_mat("ObsidianDisc", (0.022, 0.024, 0.030), metallic=0.65, roughness=0.35))

    bpy.ops.mesh.primitive_torus_add(major_segments=72, minor_segments=16, major_radius=2.04, minor_radius=0.042, location=(0, 1.24, 0), rotation=(math.radians(90), 0, 0))
    ring = bpy.context.active_object
    ring.data.materials.append(make_mat("AccentRing", accent_color, metallic=0.8, roughness=0.2, emission=accent_color, emit_strength=3.0))

    # Subtle inner tech ring
    bpy.ops.mesh.primitive_torus_add(major_segments=72, minor_segments=12, major_radius=1.88, minor_radius=0.014, location=(0, 1.25, 0), rotation=(math.radians(90), 0, 0))
    ring2 = bpy.context.active_object
    ring2.data.materials.append(make_mat("InnerRing", accent_color, metallic=0.9, roughness=0.25, emission=accent_color, emit_strength=0.6))

    # Studio 3-point + dramatic accent rim
    add_area("Key", (-2.8, -4.0, 2.8), (0, 0, 0), (1.0, 0.95, 0.88), 320, 2.6)
    add_area("RimAccent", (2.6, 1.2, 2.2), (0, 0, 0), accent_color, 460, 2.2)
    add_area("RimLeft", (-2.6, 1.0, -1.6), (0, 0, 0), accent_color, 180, 2.0)
    add_area("Fill", (2.2, -4.2, -1.4), (0, 0, 0), (0.45, 0.55, 0.72), 110, 3.0)

def import_fbx_group(filepath, name_prefix, skip_substr=("Mark", "_End", "_Handle")):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=filepath)
    added = [o for o in bpy.data.objects if o not in before]
    keep = []
    for o in added:
        if o.type != 'MESH' or any(s in o.name for s in skip_substr):
            bpy.data.objects.remove(o, do_unlink=True)
        else:
            keep.append(o)
    parent = bpy.data.objects.new(name_prefix, None)
    bpy.context.scene.collection.objects.link(parent)
    for o in keep:
        o.parent = parent
    return parent, keep

def append_blend_objects(blend_path, prefix_filter=None, skip_substr=("Mark",)):
    with bpy.data.libraries.load(blend_path, link=False) as (data_from, data_to):
        names = []
        for n in data_from.objects:
            if any(s in n for s in skip_substr):
                continue
            if prefix_filter is None or any(p in n for p in prefix_filter):
                names.append(n)
        data_to.objects = names
    keep = []
    parent = bpy.data.objects.new(os.path.basename(blend_path), None)
    bpy.context.scene.collection.objects.link(parent)
    for o in data_to.objects:
        if o is None:
            continue
        bpy.context.scene.collection.objects.link(o)
        if o.type == 'MESH':
            o.parent = parent
            keep.append(o)
        else:
            bpy.data.objects.remove(o, do_unlink=True)
    return parent, keep

def normalize_parent(parent, meshes, target_size=2.4):
    bpy.context.view_layer.update()
    mn = Vector((1e9, 1e9, 1e9))
    mx = Vector((-1e9, -1e9, -1e9))
    for o in meshes:
        for v in o.bound_box:
            w = o.matrix_world @ Vector(v)
            for i in range(3):
                mn[i] = min(mn[i], w[i])
                mx[i] = max(mx[i], w[i])
    ctr = (mn + mx) * 0.5
    span = max((mx - mn).x, (mx - mn).y, (mx - mn).z, 1e-4)
    sc = target_size / span
    for o in meshes:
        o.matrix_world.translation -= ctr
    bpy.context.view_layer.update()
    parent.scale = (sc, sc, sc)
    bpy.context.view_layer.update()

def style_named_mats(meshes, palette):
    for o in meshes:
        for idx, slot in enumerate(o.material_slots):
            mn = slot.material.name.split(".")[0] if slot.material else ""
            matched = None
            for k, v in palette.items():
                if k.lower() in mn.lower() or k.lower() in o.name.lower():
                    matched = v
                    break
            if matched is not None:
                o.data.materials[idx] = matched
        if len(o.data.materials) == 0:
            for k, v in palette.items():
                if k.lower() in o.name.lower():
                    o.data.materials.append(v)
                    break

def render_icon(filename):
    path = os.path.join(OUT_DIR, filename)
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("ICON_RENDERED:", path)

# ================================================================
# 1. VIP SURVIVOR — Actual JGSDF Officer (AK_Officer) + M4 Rifle (baked PBR) + Gold Crown/Chevron glow
# ================================================================
def build_vip():
    setup_cycles()
    add_emblem_backdrop((1.0, 0.76, 0.24))

    # Import actual AK_Officer.fbx
    off_p, off_m = import_fbx_group(os.path.join(ASSETS, "Props", "Ward", "AK_Officer.fbx"), "Officer")
    gold = make_mat("OffGold", (0.98, 0.76, 0.24), metallic=0.95, roughness=0.22, emission=(0.95, 0.72, 0.2), emit_strength=0.35)
    uniform = make_mat("OffUniform", (0.09, 0.12, 0.08), metallic=0.05, roughness=0.72)
    camo_brn = make_mat("OffCamo", (0.14, 0.11, 0.07), metallic=0.05, roughness=0.76)
    vest = make_mat("OffVest", (0.045, 0.052, 0.048), metallic=0.12, roughness=0.62)
    skin = make_mat("OffSkin", (0.76, 0.58, 0.44), metallic=0.0, roughness=0.58)
    dark = make_mat("OffDark", (0.035, 0.038, 0.042), metallic=0.45, roughness=0.36)
    glint = make_mat("OffGlint", (0.95, 0.85, 0.65), metallic=0.8, roughness=0.12, emission=(1.0, 0.88, 0.55), emit_strength=1.2)
    # Assign clean JGSDF palette to every slot (no stray default white!)
    for o in off_m:
        on = o.name.lower()
        for idx, slot in enumerate(o.material_slots):
            mn = (slot.material.name.split(".")[0] if slot.material else "").lower()
            k = mn + "_" + on
            if any(w in k for w in ("gold", "badge", "insignia", "brass", "rank", "star")):
                o.data.materials[idx] = gold
            elif "glint" in k:
                o.data.materials[idx] = glint
            elif "skin" in k:
                o.data.materials[idx] = skin
            elif any(w in k for w in ("camo", "patch", "spot", "pattern")):
                o.data.materials[idx] = camo_brn
            elif any(w in k for w in ("face", "eye", "brow", "mouth", "strap", "belt", "boot", "glove", "hand", "knee", "pad", "bino", "radio", "pouch", "gun", "holster", "buckle", "pen")):
                o.data.materials[idx] = dark
            elif any(w in k for w in ("vest", "armor", "gear", "pack")):
                o.data.materials[idx] = vest
            else:
                o.data.materials[idx] = uniform
    normalize_parent(off_p, off_m, target_size=2.85)
    off_p.location = (-0.28, -0.05, -0.45)
    off_p.rotation_euler = (math.radians(5), math.radians(-3), math.radians(-20))

    # Import actual M4.fbx with baked PBR textures clearly framing right/behind officer
    m4_p, m4_m = import_fbx_group(os.path.join(ASSETS, "Weapons", "M4.fbx"), "M4")
    m4_mat = make_pbr_tex_mat("M4_PBR", os.path.join(ASSETS, "Weapons", "tex"), "M4")
    for o in m4_m:
        o.data.materials.clear()
        o.data.materials.append(m4_mat)
    normalize_parent(m4_p, m4_m, target_size=3.05)
    m4_p.location = (0.35, 0.48, 0.12)
    m4_p.rotation_euler = (math.radians(8), math.radians(-38), math.radians(-82))

    # Golden VIP chevron emblem badge floating top-right
    chev_mat = make_mat("VipGoldEmblem", (1.0, 0.78, 0.25), metallic=0.95, roughness=0.18, emission=(1.0, 0.74, 0.20), emit_strength=1.5)
    for cz in (0.95, 0.72):
        for sx, ang in ((-0.15, 26), (0.15, -26)):
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.82 + sx, -0.55, cz))
            bar = bpy.context.active_object
            bar.scale = (0.36, 0.08, 0.095)
            bar.rotation_euler = (0, math.radians(ang), 0)
            bar.data.materials.append(chev_mat)

    render_icon("gp_vip.png")

# ================================================================
# 2. EXPANDED PACK (+8 SLOTS) — Actual loot.blend (Duffel + AmmoCan + FirstAid) + emerald +8 accent
# ================================================================
def build_pack():
    setup_cycles()
    add_emblem_backdrop((0.30, 0.88, 0.50))

    loot_blend = os.path.join(ASSETS, "Props", "Vehicles", "loot.blend")
    duf_p, duf_m = append_blend_objects(loot_blend, prefix_filter=("Duffel",))
    normalize_parent(duf_p, duf_m, target_size=2.30)
    duf_p.location = (-0.18, -0.10, -0.25)
    duf_p.rotation_euler = (math.radians(22), math.radians(-14), math.radians(-32))

    fa_p, fa_m = append_blend_objects(loot_blend, prefix_filter=("FirstAid",))
    normalize_parent(fa_p, fa_m, target_size=1.20)
    fa_p.location = (-0.82, 0.35, 0.60)
    fa_p.rotation_euler = (math.radians(10), math.radians(16), math.radians(24))

    am_p, am_m = append_blend_objects(loot_blend, prefix_filter=("AmmoCan",))
    normalize_parent(am_p, am_m, target_size=1.28)
    am_p.location = (0.72, -0.25, -0.60)
    am_p.rotation_euler = (math.radians(14), math.radians(-10), math.radians(-38))

    # Crisp glowing emerald "+8" 3D badge framed cleanly INSIDE the ring top-right
    glow = make_mat("Plus8Glow", (0.28, 0.96, 0.52), metallic=0.2, roughness=0.18, emission=(0.22, 0.95, 0.48), emit_strength=2.2)
    bpy.ops.object.text_add(location=(0.28, -0.78, 0.58), rotation=(math.radians(90), 0, 0))
    txt = bpy.context.active_object
    txt.data.body = "+8"
    txt.data.extrude = 0.05
    txt.data.bevel_depth = 0.014
    txt.data.size = 0.78
    txt.data.materials.append(glow)

    render_icon("gp_pack.png")

# ================================================================
# 3. TACTICAL STARTER KIT — Actual USP.fbx (baked PBR) + grenade.blend + AmmoCan
# ================================================================
def build_tactical():
    setup_cycles()
    add_emblem_backdrop((0.96, 0.58, 0.18))

    # Actual USP.fbx with full baked PBR
    usp_p, usp_m = import_fbx_group(os.path.join(ASSETS, "Weapons", "USP.fbx"), "USP")
    usp_mat = make_pbr_tex_mat("USP_PBR", os.path.join(ASSETS, "Weapons", "tex"), "USP")
    for o in usp_m:
        o.data.materials.clear()
        o.data.materials.append(usp_mat)
    normalize_parent(usp_p, usp_m, target_size=2.55)
    usp_p.location = (-0.18, -0.20, 0.36)
    usp_p.rotation_euler = (math.radians(8), math.radians(-18), math.radians(-82))

    # Actual grenade.blend (full baked PBR) bottom right
    gr_p, gr_m = append_blend_objects(os.path.join(ASSETS, "Props", "Vehicles", "grenade.blend"))
    normalize_parent(gr_p, gr_m, target_size=1.35)
    gr_p.location = (0.85, -0.35, -0.58)
    gr_p.rotation_euler = (math.radians(15), math.radians(-18), math.radians(-28))

    # Actual AmmoCan bottom left
    am_p, am_m = append_blend_objects(os.path.join(ASSETS, "Props", "Vehicles", "loot.blend"), prefix_filter=("AmmoCan",))
    normalize_parent(am_p, am_m, target_size=1.25)
    am_p.location = (-0.75, -0.25, -0.68)
    am_p.rotation_euler = (math.radians(12), math.radians(14), math.radians(32))

    # Glowing emerald medical injector ampoule accent between them
    med_body = make_mat("MedBody", (0.72, 0.76, 0.80), metallic=0.88, roughness=0.22)
    med_glow = make_mat("MedGlow", (0.20, 0.95, 0.50), metallic=0.05, roughness=0.12, emission=(0.18, 0.96, 0.48), emit_strength=3.5)
    bpy.ops.mesh.primitive_cylinder_add(radius=0.11, depth=0.72, location=(0.05, -0.55, -0.78), rotation=(0, math.radians(74), math.radians(-14)))
    bpy.context.active_object.data.materials.append(med_glow)
    bpy.ops.mesh.primitive_cylinder_add(radius=0.13, depth=0.18, location=(0.36, -0.50, -0.69), rotation=(0, math.radians(74), math.radians(-14)))
    bpy.context.active_object.data.materials.append(med_body)

    render_icon("gp_tactical.png")

# ================================================================
# 4. ONMYODO ADEPT — Actual SK_Ofuda + SK_Shimenawa + SK_Onibi + TaintedSpecimen
# ================================================================
def build_onmyodo():
    setup_cycles()
    add_emblem_backdrop((0.62, 0.36, 1.0))

    # Actual SK_Shimenawa sacred rope ring behind
    sh_p, sh_m = import_fbx_group(os.path.join(ASSETS, "Props", "Ward", "SK_Shimenawa.fbx"), "Shimenawa")
    rope_m = make_mat("ShimeRope", (0.64, 0.52, 0.30), metallic=0.0, roughness=0.82)
    shide_m = make_mat("ShidePaper", (0.94, 0.90, 0.82), metallic=0.0, roughness=0.65, emission=(0.95, 0.92, 0.85), emit_strength=0.25)
    glyph_m = make_mat("ShimeGlyph", (0.58, 0.35, 1.0), metallic=0.1, roughness=0.2, emission=(0.62, 0.38, 1.0), emit_strength=4.0)
    style_named_mats(sh_m, {"Rope": rope_m, "Shide": shide_m, "Glyph": glyph_m})
    normalize_parent(sh_p, sh_m, target_size=3.15)
    sh_p.location = (0, 0.55, 0.0)
    sh_p.rotation_euler = (math.radians(82), math.radians(12), math.radians(18))

    # Actual SK_Ofuda talisman hero front-center (assign directly by mesh name so ink & red seal pop crisply!)
    of_p, of_m = import_fbx_group(os.path.join(ASSETS, "Props", "Ward", "SK_Ofuda.fbx"), "Ofuda")
    paper_m = make_mat("OfudaPaper", (0.90, 0.80, 0.62), metallic=0.0, roughness=0.72)
    ink_m = make_mat("OfudaInk", (0.04, 0.03, 0.04), metallic=0.05, roughness=0.45)
    seal_m = make_mat("OfudaSeal", (0.90, 0.10, 0.08), metallic=0.1, roughness=0.28, emission=(0.92, 0.12, 0.08), emit_strength=1.4)
    for o in of_m:
        o.data.materials.clear()
        ln = o.name.lower()
        if "seal" in ln: o.data.materials.append(seal_m)
        elif "ink" in ln: o.data.materials.append(ink_m)
        else: o.data.materials.append(paper_m)
    normalize_parent(of_p, of_m, target_size=2.35)
    of_p.location = (-0.18, -0.35, 0.05)
    of_p.rotation_euler = (math.radians(8), math.radians(-12), math.radians(16))

    # Actual SK_Onibi spirit flames flanking left & top-right (rich glowing cyan & violet, not clipped white!)
    flame_blue = make_mat("OnibiFlame", (0.14, 0.55, 1.0), roughness=0.15, emission=(0.12, 0.62, 1.0), emit_strength=2.2)
    flame_vio = make_mat("OnibiVio", (0.58, 0.16, 1.0), roughness=0.15, emission=(0.62, 0.18, 1.0), emit_strength=2.2)
    wisp_m = make_mat("OnibiWisp", (0.35, 0.80, 1.0), roughness=0.15, emission=(0.30, 0.82, 1.0), emit_strength=1.5)
    for (lx, ly, lz, sc_s, rot_z, mat_f) in [(-1.02, -0.25, 0.52, 0.95, 25, flame_blue), (0.92, -0.20, 0.42, 0.88, -30, flame_vio)]:
        on_p, on_m = import_fbx_group(os.path.join(ASSETS, "Props", "Ward", "SK_Onibi.fbx"), "Onibi")
        for o in on_m:
            o.data.materials.clear()
            ln = o.name.lower()
            o.data.materials.append(wisp_m if "wisp" in ln else mat_f)
        normalize_parent(on_p, on_m, target_size=sc_s)
        on_p.location = (lx, ly, lz)
        on_p.rotation_euler = (0, 0, math.radians(rot_z))

    # Actual TaintedSpecimen glowing kegare flask bottom-right
    sp_p, sp_m = import_fbx_group(os.path.join(ASSETS, "Props", "TaintedSpecimen.fbx"), "Specimen")
    glass_m = make_mat("SpecGlass", (0.65, 0.72, 0.88), metallic=0.1, roughness=0.08, alpha=0.32)
    ichor_m = make_mat("SpecIchor", (0.52, 0.08, 0.92), roughness=0.15, emission=(0.58, 0.12, 0.98), emit_strength=2.4)
    cork_m = make_mat("SpecCork", (0.45, 0.30, 0.18), roughness=0.85)
    for o in sp_m:
        o.data.materials.clear()
        ln = o.name.lower()
        if "glass" in ln: o.data.materials.append(glass_m)
        elif "ichor" in ln or "growth" in ln: o.data.materials.append(ichor_m)
        elif "cork" in ln: o.data.materials.append(cork_m)
        else: o.data.materials.append(paper_m)
    normalize_parent(sp_p, sp_m, target_size=1.25)
    sp_p.location = (0.82, -0.45, -0.62)
    sp_p.rotation_euler = (math.radians(10), math.radians(-16), math.radians(-20))

    render_icon("gp_onmyodo.png")

# ================================================================
# 5. RAIJIN PRIORITY STRIKE — Actual heli.blend (TLN_Kestrel + Door Guns) + esss.blend (8 Hellfire Missiles!)
# ================================================================
def build_gunship():
    setup_cycles()
    add_emblem_backdrop((0.96, 0.22, 0.18))

    # Append BOTH actual TLN_Kestrel (heli.blend) AND TLN_ESSS (esss.blend) in their exact shared coordinate frame!
    heli_p, heli_m = append_blend_objects(os.path.join(ASSETS, "Props", "Vehicles", "heli.blend"))
    esss_p, esss_m = append_blend_objects(os.path.join(ASSETS, "Props", "Vehicles", "esss.blend"))

    gunship = bpy.data.objects.new("Raijin11", None)
    bpy.context.scene.collection.objects.link(gunship)
    all_m = heli_m + esss_m
    for o in all_m:
        o.parent = gunship
        if "DoorL" in o.name:
            o.location.y += 6.5
    bpy.data.objects.remove(heli_p, do_unlink=True)
    bpy.data.objects.remove(esss_p, do_unlink=True)

    seeker_mat = make_mat("HellfireSeeker", (1.0, 0.45, 0.10), metallic=0.2, roughness=0.1, emission=(1.0, 0.38, 0.08), emit_strength=4.5)
    for o in esss_m:
        if "Missile" in o.name and "Glass" in o.name:
            o.data.materials.clear()
            o.data.materials.append(seeker_mat)

    normalize_parent(gunship, all_m, target_size=3.55)
    gunship.location = (0.08, -0.15, -0.02)
    gunship.rotation_euler = (math.radians(-14), math.radians(16), math.radians(-125))

    # Crisp glowing red targeting crosshair behind (no solid grey rotor halo obscuring the crisp blades!)
    ret_mat = make_mat("Reticle", (1.0, 0.18, 0.14), roughness=0.2, emission=(1.0, 0.18, 0.14), emit_strength=3.6)
    bpy.ops.mesh.primitive_torus_add(major_segments=64, minor_segments=12, major_radius=0.92, minor_radius=0.018, location=(-0.10, 0.85, -0.08), rotation=(math.radians(90), 0, 0))
    bpy.context.active_object.data.materials.append(ret_mat)
    for loc_off, sc_bar in [((-0.92, 0, 0), (0.34, 0.02, 0.03)), ((0.92, 0, 0), (0.34, 0.02, 0.03)), ((0, 0, 0.92), (0.03, 0.02, 0.34)), ((0, 0, -0.92), (0.03, 0.02, 0.34))]:
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(-0.10 + loc_off[0], 0.85, -0.08 + loc_off[2]))
        b = bpy.context.active_object
        b.scale = sc_bar
        b.data.materials.append(ret_mat)

    add_area("UnderGlow", (-0.8, -2.5, -2.2), (0, 0, 0), (1.0, 0.35, 0.15), 220, 1.8)

    render_icon("gp_gunship.png")

if __name__ == "__main__":
    build_vip()
    build_pack()
    build_tactical()
    build_onmyodo()
    build_gunship()
    print("ALL_REAL_ICONS_DONE")
