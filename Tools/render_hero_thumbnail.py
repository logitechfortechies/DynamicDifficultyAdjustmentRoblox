# render_hero_thumbnail.py — 1920x1080 Roblox Hero Thumbnail for THE LAST NOOBIAN
# v5: Red horror theme, Sanctuary Shrine setup, distant patrolling Kestrel+ESSS gunship,
#     SINGLE authentic in-game Anom_Brute zombie (exact AnomalyKit colors + procedural PBR detail + posed limbs),
#     and bold G&B-style red "LN" title in upper-right.
import bpy, math, os, random
from mathutils import Vector, Euler, Matrix

ROOT = r"C:\Users\ACER\Documents\TheLastNoobian"
ASSETS = os.path.join(ROOT, "Assets")
SANCT_FBX = os.path.join(ASSETS, "Props", "Sanctuary", "out", "fbx")
SANCT_TEX = os.path.join(ASSETS, "Props", "Sanctuary", "out", "tex")
SANCT_TEX_ASSETS = os.path.join(ASSETS, "Props", "Sanctuary", "out", "tex_assets")
OUT_DIR = os.path.join(ASSETS, "Marketing")
os.makedirs(OUT_DIR, exist_ok=True)
random.seed(77)

def srgb_to_lin(c):
    return ((c + 0.055) / 1.055) ** 2.4 if c > 0.04045 else c / 12.92

def rgb255(r, g, b):
    return (srgb_to_lin(r / 255.0), srgb_to_lin(g / 255.0), srgb_to_lin(b / 255.0))

def setup_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.samples = 64
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 6
    sc.cycles.volume_bounces = 0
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
                    print("CYCLES_GPU:", dev_type)
                    break
            except Exception:
                pass
    except Exception:
        sc.cycles.device = 'CPU'

    sc.render.resolution_x = 1920
    sc.render.resolution_y = 1080
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = 'PNG'
    sc.render.image_settings.color_mode = 'RGB'
    sc.view_settings.view_transform = 'AgX'
    sc.view_settings.look = 'AgX - Punchy'
    sc.view_settings.exposure = -0.10

    # Deep G&B blood-crimson apocalyptic sky fading to pitch-black crimson zenith
    w = bpy.data.worlds.new("ApocalypseRedSky")
    sc.world = w
    w.use_nodes = True
    nt = w.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    bg.inputs["Strength"].default_value = 0.95

    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Generated"], sep.inputs["Vector"])

    ramp = nt.nodes.new("ShaderNodeValToRGB")
    cr = ramp.color_ramp
    cr.elements[0].position = 0.0
    cr.elements[0].color = (0.04, 0.003, 0.003, 1.0)
    cr.elements[1].position = 0.07
    cr.elements[1].color = (0.85, 0.030, 0.010, 1.0)
    e2 = cr.elements.new(0.17)
    e2.color = (0.95, 0.075, 0.015, 1.0)
    e3 = cr.elements.new(0.30)
    e3.color = (0.28, 0.012, 0.008, 1.0)
    e4 = cr.elements.new(0.50)
    e4.color = (0.025, 0.004, 0.005, 1.0)
    e5 = cr.elements.new(0.75)
    e5.color = (0.006, 0.003, 0.004, 1.0)
    nt.links.new(sep.outputs["Z"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bg.inputs["Color"])
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])
    return sc

def make_mat(name, color, metallic=0.0, roughness=0.5, emission=None, emit_strength=0.0, alpha=1.0):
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

def make_textured_pbr(name, col_a, col_b, noise_scale=18.0, detail=8.0, rough_lo=0.45, rough_hi=0.82, bump_strength=0.22, metallic=0.0, coat=0.0, emission=None, emit_strength=0.0):
    """Procedural weathered PBR shader preserving exact AnomalyKit colors with micro surface detail."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = metallic
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat
        bsdf.inputs["Coat Roughness"].default_value = 0.18

    tc = nt.nodes.new("ShaderNodeTexCoord")
    n1 = nt.nodes.new("ShaderNodeTexNoise")
    n1.inputs["Scale"].default_value = noise_scale
    n1.inputs["Detail"].default_value = detail
    n1.inputs["Roughness"].default_value = 0.65
    nt.links.new(tc.outputs["Object"], n1.inputs["Vector"])

    # Color variation (subtle organic weathering / grime)
    cr_col = nt.nodes.new("ShaderNodeValToRGB")
    cr_col.color_ramp.elements[0].position = 0.25
    cr_col.color_ramp.elements[0].color = (*col_a, 1.0)
    cr_col.color_ramp.elements[1].position = 0.78
    cr_col.color_ramp.elements[1].color = (*col_b, 1.0)
    nt.links.new(n1.outputs["Fac"], cr_col.inputs["Fac"])
    nt.links.new(cr_col.outputs["Color"], bsdf.inputs["Base Color"])

    # Roughness variation
    mr = nt.nodes.new("ShaderNodeMapRange")
    mr.inputs["From Min"].default_value = 0.2
    mr.inputs["From Max"].default_value = 0.8
    mr.inputs["To Min"].default_value = rough_lo
    mr.inputs["To Max"].default_value = rough_hi
    nt.links.new(n1.outputs["Fac"], mr.inputs["Value"])
    nt.links.new(mr.outputs["Result"], bsdf.inputs["Roughness"])

    # Micro bump
    if bump_strength > 0:
        bmp = nt.nodes.new("ShaderNodeBump")
        bmp.inputs["Strength"].default_value = bump_strength
        bmp.inputs["Distance"].default_value = 0.015
        nt.links.new(n1.outputs["Fac"], bmp.inputs["Height"])
        nt.links.new(bmp.outputs["Normal"], bsdf.inputs["Normal"])

    if emission and emit_strength > 0:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emit_strength
    return m

SANCT_MAT_CACHE = {}
def get_sanct_mat(mat_name, baked_asset=None):
    key = baked_asset or mat_name
    if key in SANCT_MAT_CACHE:
        return SANCT_MAT_CACHE[key]
    if mat_name == "paper":
        m = make_mat("Sanct_paper", (1.0, 0.58, 0.16), roughness=0.4, emission=(1.0, 0.48, 0.10), emit_strength=3.6)
        SANCT_MAT_CACHE[key] = m
        return m
    m = bpy.data.materials.new("Sanct_" + key)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tex_dir = SANCT_TEX_ASSETS if baked_asset else SANCT_TEX
    prefix = baked_asset if baked_asset else mat_name
    def ld(suf, cs='sRGB'):
        p = os.path.join(tex_dir, f"{prefix}_{suf}.png")
        if not os.path.exists(p): return None
        img = bpy.data.images.load(p, check_existing=True)
        img.colorspace_settings.name = cs
        n = nt.nodes.new("ShaderNodeTexImage"); n.image = img
        return n
    c = ld("color", 'sRGB')
    if c:
        nt.links.new(c.outputs["Color"], bsdf.inputs["Base Color"])
        if mat_name in ("conifer", "foliage"):
            nt.links.new(c.outputs["Alpha"], bsdf.inputs["Alpha"])
    r = ld("rough", 'Non-Color')
    if r: nt.links.new(r.outputs["Color"], bsdf.inputs["Roughness"])
    mt = ld("metal", 'Non-Color')
    if mt: nt.links.new(mt.outputs["Color"], bsdf.inputs["Metallic"])
    nm = ld("normal", 'Non-Color')
    if nm:
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(nm.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    SANCT_MAT_CACHE[key] = m
    return m

def import_sanctuary(asset_name, loc, rot_z_deg=0.0, scale=1.0, baked=False):
    fp = os.path.join(SANCT_FBX, f"{asset_name}.fbx")
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=fp)
    added = [o for o in bpy.data.objects if o not in before]
    parent = bpy.data.objects.new(f"S_{asset_name}", None)
    bpy.context.scene.collection.objects.link(parent)
    meshes = []
    for o in added:
        if o.type != 'MESH' or "marker" in o.name.lower():
            bpy.data.objects.remove(o, do_unlink=True)
            continue
        o.parent = parent
        meshes.append(o)
        if baked:
            mat = get_sanct_mat(asset_name, baked_asset=asset_name)
            o.data.materials.clear(); o.data.materials.append(mat)
        else:
            for i, sl in enumerate(o.material_slots):
                mn = sl.material.name.split(".")[0] if sl.material else ""
                if mn:
                    o.data.materials[i] = get_sanct_mat(mn)
    parent.location = Vector(loc)
    parent.rotation_euler = (0, 0, math.radians(rot_z_deg))
    parent.scale = (scale, scale, scale)
    return parent, meshes

def append_blend(blend_path, skip=("Mark",)):
    with bpy.data.libraries.load(blend_path, link=False) as (df, dt):
        dt.objects = [n for n in df.objects if not any(s in n for s in skip)]
    meshes = []
    for o in dt.objects:
        if o is None: continue
        bpy.context.scene.collection.objects.link(o)
        if o.type == 'MESH':
            meshes.append(o)
        else:
            bpy.data.objects.remove(o, do_unlink=True)
    return meshes

def add_light(ltype, name, loc, target, color, energy, size=4.0, spot_deg=42):
    ld = bpy.data.lights.new(name, type=ltype)
    ld.color = color
    ld.energy = energy
    if ltype == 'AREA':
        ld.size = size
    elif ltype == 'SPOT':
        ld.spot_size = math.radians(spot_deg)
        ld.spot_blend = 0.55
        ld.shadow_soft_size = 0.8
    elif ltype == 'POINT':
        ld.shadow_soft_size = size
    lo = bpy.data.objects.new(name, ld)
    bpy.context.scene.collection.objects.link(lo)
    lo.location = Vector(loc)
    if target is not None:
        lo.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    return lo

# ================================================================
# BUILD THE SCENE
# ================================================================
sc = setup_scene()

# Dark wet cobblestone shrine plaza
bpy.ops.mesh.primitive_plane_add(size=260, location=(0, 38, 0))
ground = bpy.context.active_object
ground.data.materials.append(make_mat("WetGround", (0.022, 0.015, 0.015), metallic=0.14, roughness=0.30))

# Subtle crimson mist ONLY in the distance behind the Torii (y=25..95)
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 58, 13))
fog_box = bpy.context.active_object
fog_box.scale = (150, 64, 36)
fog_mat = bpy.data.materials.new("DistantCrimsonMist")
fog_mat.use_nodes = True
fnt = fog_mat.node_tree
fnt.nodes.clear()
fout = fnt.nodes.new("ShaderNodeOutputMaterial")
fvol = fnt.nodes.new("ShaderNodeVolumePrincipled")
fvol.inputs["Color"].default_value = (0.72, 0.12, 0.06, 1.0)
fvol.inputs["Density"].default_value = 0.0042
fvol.inputs["Anisotropy"].default_value = 0.58
fnt.links.new(fvol.outputs["Volume"], fout.inputs["Volume"])
fog_box.data.materials.append(fog_mat)

# ---- 1. SANCTUARY SHRINE BACKDROP ----
import_sanctuary("Main_Hall", loc=(-2.5, 43.0, 0.0), rot_z_deg=180, scale=0.46)
import_sanctuary("Torii_Red", loc=(-5.8, 28.0, 0.0), rot_z_deg=176, scale=0.46)
import_sanctuary("Pagoda", loc=(14.5, 45.0, 0.0), rot_z_deg=186, scale=0.46)
import_sanctuary("Torii_Stone", loc=(12.2, 31.5, 0.0), rot_z_deg=188, scale=0.45)
import_sanctuary("Lantern_Kasuga", loc=(-11.5, 25.0, 0.0), rot_z_deg=0, scale=0.5, baked=True)
import_sanctuary("Lantern_Kasuga", loc=(0.8, 25.5, 0.0), rot_z_deg=0, scale=0.5, baked=True)
for (tx, ty, ts, kind) in [
    (-26, 36, 0.52, "Cedar_Tall"), (-20, 44, 0.55, "Cedar_Tall"), (-15, 34, 0.45, "Fir_Medium"),
    (-11, 56, 0.58, "Cedar_Tall"), (5, 58, 0.56, "Cedar_Tall"), (23, 48, 0.58, "Cedar_Tall"),
    (29, 38, 0.50, "Fir_Medium"), (34, 46, 0.56, "Cedar_Tall"), (-32, 48, 0.58, "Cedar_Tall"),
]:
    import_sanctuary(kind, loc=(tx, ty, 0.0), rot_z_deg=random.uniform(0, 360), scale=ts)

add_light('POINT', "ShrineGlow", (-2.5, 38.5, 6.2), None, (1.0, 0.48, 0.14), 9500, size=3.2)
add_light('POINT', "ToriiWarm", (-5.8, 26.0, 4.5), None, (1.0, 0.22, 0.06), 4800, size=2.2)
add_light('POINT', "LanternGlowL", (-11.5, 25.0, 2.7), None, (1.0, 0.45, 0.12), 450, size=0.4)
add_light('POINT', "LanternGlowR", (0.8, 25.5, 2.7), None, (1.0, 0.45, 0.12), 450, size=0.4)

# ---- 2. DISTANT PATROLLING GUNSHIP (ACTUAL TLN_KESTREL + TLN_ESSS, FARTHER AWAY) ----
heli_m = append_blend(os.path.join(ASSETS, "Props", "Vehicles", "heli.blend"))
esss_m = append_blend(os.path.join(ASSETS, "Props", "Vehicles", "esss.blend"))
gunship = bpy.data.objects.new("Raijin11_Distant", None)
bpy.context.scene.collection.objects.link(gunship)

seeker_mat = make_mat("SeekerGlow", (1.0, 0.28, 0.04), roughness=0.1, emission=(1.0, 0.20, 0.03), emit_strength=4.0)
for o in heli_m + esss_m:
    o.parent = gunship
    if "DoorL" in o.name or "DoorR" in o.name:
        o.location.y += 7.2
    if "Missile" in o.name and "Glass" in o.name:
        o.data.materials.clear(); o.data.materials.append(seeker_mat)

gs_scale = 0.175
gunship.scale = (gs_scale, gs_scale, gs_scale)
gunship.location = Vector((-9.5, 48.0, 20.8))
gunship.rotation_euler = Euler((math.radians(-8), math.radians(-11), math.radians(114)), 'XYZ')
bpy.context.view_layer.update()

rotor_blur_mat = make_mat("RotorDiscBlur", (0.04, 0.03, 0.03), metallic=0.2, roughness=0.5, alpha=0.12)
bpy.ops.mesh.primitive_cylinder_add(vertices=72, radius=8.2, depth=0.05)
rdisc = bpy.context.active_object
rdisc.parent = gunship
rdisc.location = (0.0, -7.0, 14.5)
rdisc.scale = (4.0, 4.0, 4.0)
rdisc.data.materials.append(rotor_blur_mat)

search_world = gunship.matrix_world @ Vector((0.0, -22.4, 1.9))
add_light('SPOT', "ChinSearchlight", search_world, Vector((1.0, 34.0, 2.0)), (1.0, 0.85, 0.65), 42000, spot_deg=24)
cabin_world = gunship.matrix_world @ Vector((0.0, -8.0, 8.2))
add_light('POINT', "CabinRed", cabin_world, None, (1.0, 0.06, 0.03), 1200, size=0.6)
add_light('AREA', "GunshipDistantKey", (-18.0, 32.0, 24.0), (-9.5, 48.0, 20.8), (1.0, 0.55, 0.38), 11000, size=6.0)
add_light('AREA', "GunshipDistantRim", (-4.0, 56.0, 18.0), (-9.5, 48.0, 20.8), (1.0, 0.08, 0.02), 8000, size=5.0)

# ---- 3. SINGLE HERO ZOMBIE: ACTUAL IN-GAME Anom_Brute MODEL (EXACT AnomalyKit MATERIALS + POSED LIMBS!) ----
# Exact AnomalyKit.VARIANTS.Brute colors upgraded with subtle weathered PBR micro-detail
brute_mats = {
    "Skin":   make_textured_pbr("Brute_Skin",   rgb255(92, 84, 88),   rgb255(136, 126, 128), noise_scale=24.0, rough_lo=0.58, rough_hi=0.86, bump_strength=0.30),
    "Dark":   make_mat("Brute_Dark",            rgb255(10, 6, 7),     roughness=0.92),
    "Bone":   make_textured_pbr("Brute_Bone",   rgb255(160, 148, 120), rgb255(210, 200, 172), noise_scale=30.0, rough_lo=0.45, rough_hi=0.72, bump_strength=0.22),
    "Kegare": make_textured_pbr("Brute_Kegare", rgb255(10, 6, 12),    rgb255(28, 10, 18),     noise_scale=16.0, rough_lo=0.14, rough_hi=0.34, bump_strength=0.35, coat=0.75, emission=(0.35, 0.015, 0.02), emit_strength=0.35),
    "Growth": make_textured_pbr("Brute_Growth", rgb255(36, 8, 22),    rgb255(115, 16, 20),    noise_scale=14.0, rough_lo=0.12, rough_hi=0.28, bump_strength=0.32, coat=0.85, emission=(0.75, 0.025, 0.018), emit_strength=0.95),
    "Cloth2": make_textured_pbr("Brute_Cloth2", rgb255(54, 46, 36),   rgb255(84, 72, 58),     noise_scale=42.0, rough_lo=0.78, rough_hi=0.96, bump_strength=0.28),
    "Cloth3": make_textured_pbr("Brute_Cloth3", rgb255(120, 102, 70), rgb255(166, 144, 104),  noise_scale=38.0, rough_lo=0.76, rough_hi=0.94, bump_strength=0.25),
    "Shoe":   make_textured_pbr("Brute_Shoe",   rgb255(24, 24, 28),   rgb255(40, 40, 46),     noise_scale=28.0, rough_lo=0.55, rough_hi=0.80, bump_strength=0.18),
    # Small fierce glowing blood-crimson eyes recessed deep inside the dark sockets (pure red under AgX!)
    "Eye":    make_mat("Brute_Eye",             (1.0, 0.04, 0.01),    roughness=0.05, emission=(1.0, 0.025, 0.008), emit_strength=3.4),
}

fp_brute = os.path.join(ASSETS, "Props", "AnomBrute.fbx")
before = set(bpy.data.objects)
bpy.ops.import_scene.fbx(filepath=fp_brute)
added = [o for o in bpy.data.objects if o not in before]

hero_zombie = bpy.data.objects.new("HeroZombie_AnomBrute", None)
sc.collection.objects.link(hero_zombie)

# Create R6 limb pivot empties so we can pose Head & Arms dynamically like a real horror poster!
limb_pivots = {
    "Head":  (Vector((0.0, 0.0, 1.05)),  Euler((math.radians(-6), math.radians(-8), math.radians(-14)), 'XYZ')),
    "RArm":  (Vector((1.35, 0.0, 0.75)), Euler((math.radians(52), math.radians(-10), math.radians(-18)), 'XYZ')),
    "LArm":  (Vector((-1.35, 0.0, 0.75)), Euler((math.radians(24), math.radians(14), math.radians(16)), 'XYZ')),
}
pivot_objs = {}
for lname, (ppos, prot) in limb_pivots.items():
    pe = bpy.data.objects.new(f"Pivot_{lname}", None)
    sc.collection.objects.link(pe)
    pe.parent = hero_zombie
    pe.location = ppos
    pe.rotation_euler = prot
    pivot_objs[lname] = pe

for o in added:
    if o.type != 'MESH' or not o.name.startswith("AnomBrute_"):
        bpy.data.objects.remove(o, do_unlink=True)
        continue
    # Parse AnomBrute_<Limb>_<Material>
    parts = o.name.split(".")[0].split("_")
    limb = parts[1] if len(parts) >= 3 else "Torso"
    mat_key = parts[2] if len(parts) >= 3 else "Skin"

    o.data.materials.clear()
    o.data.materials.append(brute_mats.get(mat_key, brute_mats["Skin"]))

    # Smooth normals on organic/horned parts while preserving crisp Roblox-style faceted silhouette
    if mat_key in ("Growth", "Kegare", "Bone"):
        for poly in o.data.polygons:
            poly.use_smooth = True

    if limb in pivot_objs:
        ppos = limb_pivots[limb][0]
        # Shift mesh geometry into pivot-local space before parenting to pivot
        o.data.transform(Matrix.Translation(-ppos))
        o.location = (0.0, 0.0, 0.0)
        o.parent = pivot_objs[limb]
    else:
        o.parent = hero_zombie

# Dramatic close-medium lower-left horror framing: full horned skull, screaming jagged teeth,
# pinpoint crimson eyes, obsidian Kegare tendrils, broad shoulders & reaching clawed forearm!
hero_zombie.location = Vector((-4.10, 5.80, 2.30))
hero_zombie.rotation_euler = Euler((math.radians(6), math.radians(-4), math.radians(34)), 'XYZ')
hero_zombie.scale = (0.82, 0.82, 0.82)

# ---- 4. RED-THEME DRAMATIC HORROR LIGHTING ----
add_light('AREA', "CrimsonBacklight", (-3.0, 38.0, 15.0), (-2.0, 16.0, 5.0), (1.0, 0.09, 0.02), 18000, size=15.0)
add_light('AREA', "NightRim", (20.0, 6.0, 12.0), (4.0, 26.0, 4.0), (0.35, 0.30, 0.42), 2600, size=9.0)
# Dramatic crimson rim + sculpted side key on Anom_Brute so skin, teeth, horns & Kegare pop crisply!
add_light('POINT', "BruteCrimsonRim", (-1.6, 6.8, 4.9), None, (1.0, 0.07, 0.015), 2600, size=1.0)
add_light('AREA',  "BruteFaceKey",    (-6.4, 2.0, 5.2), (-4.1, 5.8, 3.6), (0.95, 0.72, 0.68), 680, size=2.2)
add_light('POINT', "BruteEyeBounce",  (-3.55, 4.7, 3.65), None, (1.0, 0.02, 0.01), 45, size=0.18)

# ---- 5. CAMERA ----
cam_d = bpy.data.cameras.new("HeroCam")
cam_d.lens = 30.0
cam_d.clip_end = 500
cam = bpy.data.objects.new("HeroCam", cam_d)
sc.collection.objects.link(cam)
cam.location = Vector((-1.4, -2.5, 4.6))
look_tgt = Vector((0.2, 18.0, 7.2))
cam.rotation_euler = (look_tgt - cam.location).to_track_quat('-Z', 'Y').to_euler()
sc.camera = cam
bpy.context.view_layer.update()

# ---- RENDER 1: CLEAN (NO TITLE) ----
clean_path = os.path.join(OUT_DIR, "thumbnail_clean_1920x1080.png")
sc.render.filepath = clean_path
bpy.ops.render.render(write_still=True)
print("HERO_CLEAN_RENDERED:", clean_path)

# ---- 6. ADD BOLD RED-THEMED "LN" TITLE IN UPPER-RIGHT ----
font_obj = None
for fp in (
    r"C:\Windows\Fonts\georgiab.ttf",
    r"C:\Windows\Fonts\palab.ttf",
    r"C:\Windows\Fonts\timesbd.ttf",
    r"C:\Windows\Fonts\impact.ttf",
):
    if os.path.exists(fp):
        font_obj = bpy.data.fonts.load(fp)
        print("LOADED_FONT:", fp)
        break

title_root = bpy.data.objects.new("TitleHUD", None)
sc.collection.objects.link(title_root)
title_root.parent = cam
title_root.location = (0.0, 0.0, -2.2)

mat_ln_red = bpy.data.materials.new("TitleLN_Red")
mat_ln_red.use_nodes = True
tnt = mat_ln_red.node_tree
tbsdf = tnt.nodes.get("Principled BSDF")
tbsdf.inputs["Roughness"].default_value = 0.25
tbsdf.inputs["Metallic"].default_value = 0.08
ttc = tnt.nodes.new("ShaderNodeTexCoord")
tsep = tnt.nodes.new("ShaderNodeSeparateXYZ")
tnt.links.new(ttc.outputs["Generated"], tsep.inputs["Vector"])
tramp = tnt.nodes.new("ShaderNodeValToRGB")
tramp.color_ramp.elements[0].position = 0.0
tramp.color_ramp.elements[0].color = (0.48, 0.008, 0.006, 1.0)
tramp.color_ramp.elements[1].position = 0.85
tramp.color_ramp.elements[1].color = (0.98, 0.032, 0.014, 1.0)
tnt.links.new(tsep.outputs["Y"], tramp.inputs["Fac"])
tnt.links.new(tramp.outputs["Color"], tbsdf.inputs["Base Color"])
tnt.links.new(tramp.outputs["Color"], tbsdf.inputs["Emission Color"])
tbsdf.inputs["Emission Strength"].default_value = 1.65

mat_ln_outline = make_mat("TitleLN_BlackOutline", (0.005, 0.002, 0.003), roughness=0.95)

def add_iconic_ln(body, x, y, size):
    bpy.ops.object.text_add()
    t = bpy.context.active_object
    t.parent = title_root
    t.location = (x, y, 0.0)
    t.data.body = body
    t.data.align_x = 'RIGHT'
    t.data.align_y = 'TOP'
    t.data.size = size
    t.data.extrude = size * 0.028
    t.data.bevel_depth = size * 0.010
    t.data.bevel_resolution = 3
    t.data.space_character = 0.96
    if font_obj: t.data.font = font_obj
    t.data.materials.append(mat_ln_red)

    bpy.ops.object.text_add()
    tb = bpy.context.active_object
    tb.parent = title_root
    tb.location = (x, y, -0.014)
    tb.data.body = body
    tb.data.align_x = 'RIGHT'
    tb.data.align_y = 'TOP'
    tb.data.size = size
    tb.data.offset = size * 0.032
    tb.data.extrude = size * 0.032
    tb.data.bevel_depth = size * 0.008
    tb.data.bevel_resolution = 2
    tb.data.space_character = 0.96
    if font_obj: tb.data.font = font_obj
    tb.data.materials.append(mat_ln_outline)

    bpy.ops.object.text_add()
    ts = bpy.context.active_object
    ts.parent = title_root
    ts.location = (x + size * 0.035, y - size * 0.042, -0.028)
    ts.data.body = body
    ts.data.align_x = 'RIGHT'
    ts.data.align_y = 'TOP'
    ts.data.size = size
    ts.data.offset = size * 0.036
    ts.data.extrude = size * 0.025
    ts.data.bevel_depth = size * 0.006
    ts.data.space_character = 0.96
    if font_obj: ts.data.font = font_obj
    ts.data.materials.append(mat_ln_outline)
    return t

add_iconic_ln("LN", 1.18, 0.64, 0.58)

hero_path = os.path.join(OUT_DIR, "thumbnail_hero_1920x1080.png")
sc.render.filepath = hero_path
bpy.ops.render.render(write_still=True)
print("HERO_TITLED_RENDERED:", hero_path)
