"""
build_spell_cards_blender.py — Build all 20 Live Spell Talisman Cards for The Last Noobian
in Blender EEVEE (100% Roblox policy-safe, zero text/kanji/skulls, local-only before review).

Outputs:
  1. 20 clean 512x768 PNG card faces -> Assets/Shop/Spell_Cards/SpellCard_<SpellId>.png
       - 13 illustrated Onmyodo Tarot cards normalized to 512x768 PNG
       - 7 bespoke Blender 3D sculpted Tarot cards rendered in matching gilded shrine frames:
           Mizuchi, Inazuma, Futsunushi, YomiBaku (skull-free cosmic singularity!),
           Shikigami (3-crow origami flock), Amaterasu (solar mirror pillar), Tsukuyomi (crimson eclipse)
  2. 2 sculpted universal 3D card meshes:
       - Assets/Shop/Spell_Card_Standard_3D.glb  (Standard elemental spells)
       - Assets/Shop/Spell_Card_Mythic_3D.glb    (Ultimate / Covert / Mythic spells)
  3. 3 high-resolution 1920x1200 Blender EEVEE review sheets:
       - scratch/spell_previews/Spell_Cards_Review_Page1.png  (Spells 1-10)
       - scratch/spell_previews/Spell_Cards_Review_Page2.png  (Spells 11-20)
       - scratch/spell_previews/Spell_Cards_Hero_Showcase.png (3D Fan + Standard vs Mythic + Reverse Seals)

Run:
  "D:\\SteamLibrary\\steamapps\\common\\Blender\\blender.exe" --background --factory-startup --python Tools\\build_spell_cards_blender.py
"""

import bpy
import bmesh
import json
import math
import os
import random
from mathutils import Vector, Euler, Matrix

ART_DIR      = r"C:\Users\ACER\.gemini\antigravity\brain\dea537d0-9db0-44a6-bd99-0697bf83b5b3"
HQ_FBX_DIR   = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Spells_HQ\fbx"
HQ_TEX_DIR   = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Spells_HQ\tex"
HQ_ART_DIR   = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Spells_HQ\art"
OUT_CARDS    = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Shop\Spell_Cards"
OUT_GLB_STD  = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Shop\Spell_Card_Standard_3D.glb"
OUT_GLB_MYT  = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Shop\Spell_Card_Mythic_3D.glb"
OUT_PREV_DIR = os.path.join(ART_DIR, "scratch", "spell_previews")
OUT_MANIFEST = os.path.join(ART_DIR, "scratch", "spell_cards_manifest.json")

os.makedirs(OUT_CARDS, exist_ok=True)
os.makedirs(OUT_PREV_DIR, exist_ok=True)

# Exact 20 Live Spells matching src/ward/ReplicatedStorage/HorrorGame/Modules/SpellData.lua
SPELLS = [
    # FIRE
    {"id": "Kitsunebi",   "title": "KITSUNEBI",   "sub": "FIRE  |  SPIRIT BOLT",    "tier": "standard", "accent": (110, 196, 255), "src": "kitsunebi_tarot_card_1797503100054.jpg"},
    {"id": "Onibi",       "title": "ONIBI",       "sub": "FIRE  |  TRIPLE WISPS",   "tier": "standard", "accent": (150, 210, 255), "src": "onibi_tarot_card_three_wisps_1797503118183.jpg"},
    {"id": "Kagutsuchi",  "title": "KAGUTSUCHI",  "sub": "FIRE  |  ULTIMATE",       "tier": "mythic",   "accent": (255, 128,  48), "src": "kagutsuchi_tarot_card_1797503091193.jpg"},
    # WOOD
    {"id": "Ibara",       "title": "IBARA",       "sub": "WOOD  |  THORN SNARE",    "tier": "standard", "accent": (120, 200,  92), "src": "ibara_onmyodo_tarot_card_1797503097467.jpg"},
    {"id": "Kodama",      "title": "KODAMA",      "sub": "WOOD  |  SPIRIT TREE",    "tier": "standard", "accent": (150, 220, 120), "src": "kodama_onmyodo_tarot_card_1797503092434.jpg"},
    # EARTH
    {"id": "Kekkai",      "title": "KEKKAI",      "sub": "EARTH  |  WARD DOME",     "tier": "standard", "accent": (255, 214, 140), "src": "kekkai_shrine_tarot_card_1797503112961.jpg"},
    {"id": "Ishigaki",    "title": "ISHIGAKI",    "sub": "EARTH  |  STONE WALL",    "tier": "standard", "accent": (200, 190, 170), "src": "ishigaki_tarot_card_1797503116162.jpg"},
    {"id": "Iwanami",     "title": "IWANAMI",     "sub": "EARTH  |  QUAKE WAVE",    "tier": "standard", "accent": (210, 165, 110), "src": "tarot_earth_iwanami_1797503134255.jpg"},
    # WATER
    {"id": "Kiri",        "title": "KIRI",        "sub": "WATER  |  SHRINE MIST",   "tier": "standard", "accent": (135, 206, 235), "src": "kiri_sacred_shrine_mist_card_1797503115559.jpg"},
    {"id": "Hisame",      "title": "HISAME",      "sub": "WATER  |  ICE LANCES",    "tier": "standard", "accent": (120, 224, 255), "src": "hisame_tarot_card_1797503116672.jpg"},
    {"id": "Suikyo",      "title": "SUIKYO",      "sub": "WATER  |  MIRROR SHIELD", "tier": "standard", "accent": ( 95, 230, 220), "src": "suikyo_water_mirror_tarot_1797503131873.jpg"},
    {"id": "Mizuchi",     "title": "MIZUCHI",     "sub": "WATER  |  COVERT DRAGON", "tier": "mythic",   "accent": ( 68, 178, 255), "src": None},
    # METAL
    {"id": "Yaiba",       "title": "YAIBA",       "sub": "METAL  |  ARC BLADES",    "tier": "standard", "accent": (210, 220, 235), "src": "yaiba_tarot_card_1797503130831.jpg"},
    {"id": "Inazuma",     "title": "INAZUMA",     "sub": "METAL  |  THUNDER VAJRA", "tier": "standard", "accent": (140, 228, 255), "src": None},
    {"id": "Kanashibari", "title": "KANASHIBARI", "sub": "METAL  |  BINDING RINGS", "tier": "standard", "accent": (224, 188, 108), "src": "kanashibari_sealing_rings_tarot_1797503131856.jpg"},
    {"id": "Futsunushi",  "title": "FUTSUNUSHI",  "sub": "METAL  |  COVERT ODACHI", "tier": "mythic",   "accent": (245, 218, 130), "src": None},
    # FORBIDDEN / MYTHIC
    {"id": "YomiBaku",    "title": "YOMI BAKU",   "sub": "FORBIDDEN  |  MYTHIC",    "tier": "mythic",   "accent": (204,  88, 255), "src": None},
    {"id": "Shikigami",   "title": "SHIKIGAMI",   "sub": "FORBIDDEN  |  MYTHIC",    "tier": "mythic",   "accent": (232,  74, 104), "src": None},
    {"id": "Amaterasu",   "title": "AMATERASU",   "sub": "FORBIDDEN  |  MYTHIC",    "tier": "mythic",   "accent": (255, 214,  72), "src": None},
    {"id": "Tsukuyomi",   "title": "TSUKUYOMI",   "sub": "FORBIDDEN  |  MYTHIC",    "tier": "mythic",   "accent": (238,  42, 102), "src": None},
]

for sp in SPELLS:
    sp["png"] = os.path.join(OUT_CARDS, f"SpellCard_{sp['id']}.png")


# ==============================================================================
# Helpers
# ==============================================================================
def srgb_to_lin(rgb255):
    def f(c):
        c = max(0.0, min(1.0, c / 255.0))
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (f(rgb255[0]), f(rgb255[1]), f(rgb255[2]))


def set_eevee(scene, samples=32):
    for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE", "CYCLES"):
        try:
            scene.render.engine = eng
            break
        except TypeError:
            pass
    if hasattr(scene, "eevee"):
        if hasattr(scene.eevee, "taa_render_samples"):
            scene.eevee.taa_render_samples = samples
        if hasattr(scene.eevee, "use_bloom"):
            scene.eevee.use_bloom = True
            scene.eevee.bloom_intensity = 0.08
    try:
        scene.view_settings.view_transform = 'AgX'
        scene.view_settings.look = 'AgX - Punchy'
    except Exception:
        try:
            scene.view_settings.view_transform = 'Filmic'
        except Exception:
            pass


def mat_trs(loc, rot_deg, scale):
    m = Matrix.Translation(Vector(loc))
    r = Euler([math.radians(a) for a in rot_deg], 'XYZ').to_matrix().to_4x4()
    s = Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0))
    return m @ r @ s


def add_box(bm, center, size, rot_deg=(0, 0, 0), bevel_w=0.0):
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=mat_trs(center, rot_deg, size))
    if bevel_w > 0:
        verts = res["verts"]
        edges = list({e for v in verts for e in v.link_edges})
        bmesh.ops.bevel(bm, geom=edges, offset=bevel_w, segments=2, affect='EDGES', clamp_overlap=True)
    return res


def add_cyl(bm, center, radius, depth, segs=24, rot_deg=(0, 0, 0), r2=None):
    if r2 is None:
        r2 = radius
    return bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=segs,
        radius1=radius, radius2=r2, depth=depth,
        matrix=mat_trs(center, rot_deg, (1, 1, 1)),
    )


def add_ring_torus(bm, center, major_r, minor_r, maj_seg=64, min_seg=12, rot_deg=(0, 0, 0), arc_deg=360.0, taper=False):
    """Build a crisp closed or crescent arc ring torus in bmesh."""
    xform = mat_trs(center, rot_deg, (1, 1, 1))
    arc_rad = math.radians(arc_deg)
    closed = abs(arc_deg - 360.0) < 0.01
    rings = []
    steps = maj_seg if closed else maj_seg + 1
    for i in range(steps):
        u = i / float(maj_seg)
        ang = u * arc_rad - arc_rad * 0.5
        ca, sa = math.cos(ang), math.sin(ang)
        r_loc = minor_r
        if taper and not closed:
            # smooth crescent taper to points at both tips!
            t = math.sin(u * math.pi)
            r_loc = max(0.0005, minor_r * (t ** 0.72))
        ring = []
        for j in range(min_seg):
            v = (j / float(min_seg)) * math.tau
            cv, sv = math.cos(v), math.sin(v)
            rr = major_r + cv * r_loc
            px = ca * rr
            py = sv * r_loc
            pz = sa * rr
            ring.append(bm.verts.new(xform @ Vector((px, py, pz))))
        rings.append(ring)
    count = maj_seg if closed else maj_seg
    for i in range(count):
        r0 = rings[i]
        r1 = rings[(i + 1) % len(rings)]
        for j in range(min_seg):
            jn = (j + 1) % min_seg
            try:
                bm.faces.new((r0[j], r1[j], r1[jn], r0[jn]))
            except ValueError:
                pass


def make_mesh_obj(name, bm, mat, smooth=True, parent=None):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name + "_me")
    bm.to_mesh(me)
    bm.free()
    if smooth:
        for p in me.polygons:
            p.use_smooth = True
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    if mat is not None:
        ob.data.materials.append(mat)
    if parent is not None:
        ob.parent = parent
    return ob


def make_pbr_mat(name, srgb, metallic=0.0, roughness=0.45, emission=None, em_str=0.0, alpha=1.0, noise_var=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    lin = srgb_to_lin(srgb)
    if noise_var > 0.0:
        tex_coord = nt.nodes.new("ShaderNodeTexCoord")
        noise = nt.nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = 38.0
        noise.inputs["Detail"].default_value = 6.0
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = 'RGBA'
        mix.inputs["Factor"].default_value = noise_var
        mix.inputs[6].default_value = (lin[0] * 0.78, lin[1] * 0.78, lin[2] * 0.78, 1.0)
        mix.inputs[7].default_value = (min(1.0, lin[0] * 1.18), min(1.0, lin[1] * 1.18), min(1.0, lin[2] * 1.18), 1.0)
        nt.links.new(tex_coord.outputs["Object"], noise.inputs["Vector"])
        nt.links.new(noise.outputs["Fac"], mix.inputs["Factor"])
        nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = (*lin, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None and "Emission Color" in bsdf.inputs:
        el = srgb_to_lin(emission)
        bsdf.inputs["Emission Color"].default_value = (*el, 1.0)
        bsdf.inputs["Emission Strength"].default_value = em_str
    if alpha < 0.999:
        bsdf.inputs["Alpha"].default_value = alpha
        if hasattr(m, "blend_method"):
            m.blend_method = 'BLEND'
    return m


def make_art_mat(name, png_path, em_boost=0.52):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    tex = nt.nodes.new("ShaderNodeTexImage")
    img = bpy.data.images.load(png_path, check_existing=True)
    tex.image = img
    tex.extension = 'CLIP'
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    if "Emission Color" in bsdf.inputs:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = em_boost
    bsdf.inputs["Roughness"].default_value = 0.64
    bsdf.inputs["Metallic"].default_value = 0.02
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.12
    return m


def make_fbx_pbr_mat(name, tex_prefix, tex_dir=HQ_TEX_DIR, tint=None, em_col=None, em_str=0.0, rough_mul=0.85, metal_add=0.0):
    """Attach the genuine HQ color/normal/rough/metal PBR textures to an imported HQ FBX part."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")

    c_path = os.path.join(tex_dir, f"{tex_prefix}_color.png")
    r_path = os.path.join(tex_dir, f"{tex_prefix}_rough.png")
    m_path = os.path.join(tex_dir, f"{tex_prefix}_metal.png")
    n_path = os.path.join(tex_dir, f"{tex_prefix}_normal.png")

    if os.path.exists(c_path):
        tc = nt.nodes.new("ShaderNodeTexImage")
        tc.image = bpy.data.images.load(c_path, check_existing=True)
        if tint is not None:
            mix = nt.nodes.new("ShaderNodeMix")
            mix.data_type = 'RGBA'
            mix.blend_type = 'MULTIPLY'
            mix.inputs["Factor"].default_value = 0.45
            mix.inputs[7].default_value = (*srgb_to_lin(tint), 1.0)
            nt.links.new(tc.outputs["Color"], mix.inputs[6])
            nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
        else:
            nt.links.new(tc.outputs["Color"], bsdf.inputs["Base Color"])
    elif tint is not None:
        bsdf.inputs["Base Color"].default_value = (*srgb_to_lin(tint), 1.0)

    if os.path.exists(r_path):
        tr = nt.nodes.new("ShaderNodeTexImage")
        tr.image = bpy.data.images.load(r_path, check_existing=True)
        tr.image.colorspace_settings.name = 'Non-Color'
        math_n = nt.nodes.new("ShaderNodeMath")
        math_n.operation = 'MULTIPLY'
        math_n.inputs[1].default_value = rough_mul
        nt.links.new(tr.outputs["Color"], math_n.inputs[0])
        nt.links.new(math_n.outputs["Value"], bsdf.inputs["Roughness"])

    if os.path.exists(m_path):
        tm = nt.nodes.new("ShaderNodeTexImage")
        tm.image = bpy.data.images.load(m_path, check_existing=True)
        tm.image.colorspace_settings.name = 'Non-Color'
        if metal_add > 0:
            add_n = nt.nodes.new("ShaderNodeMath")
            add_n.operation = 'ADD'
            add_n.use_clamp = True
            add_n.inputs[1].default_value = metal_add
            nt.links.new(tm.outputs["Color"], add_n.inputs[0])
            nt.links.new(add_n.outputs["Value"], bsdf.inputs["Metallic"])
        else:
            nt.links.new(tm.outputs["Color"], bsdf.inputs["Metallic"])

    if os.path.exists(n_path):
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = bpy.data.images.load(n_path, check_existing=True)
        tn.image.colorspace_settings.name = 'Non-Color'
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = 0.85
        nt.links.new(tn.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    if em_col is not None and "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = (*srgb_to_lin(em_col), 1.0)
        bsdf.inputs["Emission Strength"].default_value = em_str
    return m


# ==============================================================================
# STAGE A: Render the 7 Bespoke Blender Sculpted Tarot Card Faces (512x768)
# ==============================================================================
def build_tarot_card_studio(scene_id, sky_top_srgb, sky_bot_srgb, cloud_srgb, accent_srgb, motif="diamond"):
    """
    Sets up an orthographic 2:3 Tarot Card studio in Blender with:
      - Painted ukiyo-e gradient night-sky parchment backdrop with subtle ink-paper grain
      - Swirling gilded ukiyo-e cloud silhouettes & golden stardust flecks
      - Ornate antique-gold Japanese shrine Tarot border (double rails, stepped corner
        fretwork, midpoint sacred lattice diamonds, corner emblem accents — ZERO text!)
    Camera looks along +Y from (0, -6.0, 0) at an exact 2.0 x 3.0 card window!
    """
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    set_eevee(sc, samples=40)

    # Dark world
    w = bpy.data.worlds.new("CardWorld")
    sc.world = w
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (*srgb_to_lin((10, 13, 20)), 1.0)
    bg.inputs["Strength"].default_value = 0.35

    # Orthographic camera covering exact X in [-1.0, 1.0], Z in [-1.5, 1.5]
    cd = bpy.data.cameras.new("CardCam")
    cd.type = 'ORTHO'
    cd.ortho_scale = 3.0  # matches vertical height 3.0 when render is 512x768 (aspect 2:3)
    cd.clip_start = 0.05
    cd.clip_end = 50.0
    cam = bpy.data.objects.new("CardCam", cd)
    sc.collection.objects.link(cam)
    cam.location = Vector((0.0, -6.0, 0.0))
    cam.rotation_euler = Euler((math.radians(90), 0.0, 0.0), 'XYZ')
    sc.camera = cam

    sc.render.resolution_x = 512
    sc.render.resolution_y = 768
    sc.render.image_settings.file_format = 'PNG'

    # 1. Painted Ukiyo-e Night Sky Backdrop Plane at Y = +3.2 (rich atmospheric gradient + radial aura!)
    m_sky = bpy.data.materials.new("CardSkyMat")
    m_sky.use_nodes = True
    nt = m_sky.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Strength"].default_value = 1.15
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    # Vertical gradient Z in [-1.5..1.5] -> [0..1]
    mp = nt.nodes.new("ShaderNodeMapRange")
    mp.inputs["From Min"].default_value = -1.45
    mp.inputs["From Max"].default_value = 1.45
    # Soft centered radial aura glow
    vsub = nt.nodes.new("ShaderNodeVectorMath")
    vsub.operation = 'SUBTRACT'
    vsub.inputs[1].default_value = (0.0, 0.0, 0.12)
    vlen = nt.nodes.new("ShaderNodeVectorMath")
    vlen.operation = 'LENGTH'
    r_mp = nt.nodes.new("ShaderNodeMapRange")
    r_mp.inputs["From Min"].default_value = 0.0
    r_mp.inputs["From Max"].default_value = 1.25
    r_mp.inputs["To Min"].default_value = 0.62
    r_mp.inputs["To Max"].default_value = 0.0
    r_mp.interpolation_type = 'SMOOTHSTEP'
    # Subtle painterly parchment mottling (mapped gently to 0.85..1.05 — NEVER crushes to black!)
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 7.5
    noise.inputs["Detail"].default_value = 6.0
    noise.inputs["Roughness"].default_value = 0.60
    n_mp = nt.nodes.new("ShaderNodeMapRange")
    n_mp.inputs["From Min"].default_value = 0.2
    n_mp.inputs["From Max"].default_value = 0.8
    n_mp.inputs["To Min"].default_value = 0.0
    n_mp.inputs["To Max"].default_value = 0.22

    mix_grad = nt.nodes.new("ShaderNodeMix")
    mix_grad.data_type = 'RGBA'
    mix_grad.inputs[6].default_value = (*srgb_to_lin(sky_bot_srgb), 1.0)
    mix_grad.inputs[7].default_value = (*srgb_to_lin(sky_top_srgb), 1.0)

    mix_rad = nt.nodes.new("ShaderNodeMix")
    mix_rad.data_type = 'RGBA'
    mix_rad.blend_type = 'ADD'
    acc_lin = srgb_to_lin(accent_srgb)
    mix_rad.inputs[7].default_value = (acc_lin[0] * 0.42, acc_lin[1] * 0.42, acc_lin[2] * 0.42, 1.0)

    mix_grain = nt.nodes.new("ShaderNodeMix")
    mix_grain.data_type = 'RGBA'
    mix_grain.blend_type = 'SCREEN'
    mix_grain.inputs[7].default_value = (0.14, 0.14, 0.17, 1.0)

    nt.links.new(tc.outputs["Object"], sep.inputs["Vector"])
    nt.links.new(sep.outputs["Z"], mp.inputs["Value"])
    nt.links.new(mp.outputs["Result"], mix_grad.inputs["Factor"])
    nt.links.new(tc.outputs["Object"], vsub.inputs[0])
    nt.links.new(vsub.outputs["Vector"], vlen.inputs[0])
    nt.links.new(vlen.outputs["Value"], r_mp.inputs["Value"])
    nt.links.new(r_mp.outputs["Result"], mix_rad.inputs["Factor"])
    nt.links.new(mix_grad.outputs[2], mix_rad.inputs[6])
    nt.links.new(tc.outputs["Object"], noise.inputs["Vector"])
    nt.links.new(noise.outputs["Fac"], n_mp.inputs["Value"])
    nt.links.new(n_mp.outputs["Result"], mix_grain.inputs["Factor"])
    nt.links.new(mix_rad.outputs[2], mix_grain.inputs[6])
    nt.links.new(mix_grain.outputs[2], em.inputs["Color"])
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])

    bm_bg = bmesh.new()
    add_box(bm_bg, (0, 3.3, 0), (2.2, 0.04, 3.3))
    make_mesh_obj("SkyBackdrop", bm_bg, m_sky, smooth=False)

    # 2. Swirling Layered Ukiyo-e Ink Clouds + Delicate Antique-Gold Rim Outlines (Y = +2.68)
    m_cloud  = make_pbr_mat("CloudBody",  cloud_srgb, metallic=0.02, roughness=0.88, emission=cloud_srgb, em_str=0.55)
    m_cloud2 = make_pbr_mat("CloudDeep",  tuple(max(10, int(c * 0.65)) for c in cloud_srgb), metallic=0.02, roughness=0.90, emission=tuple(max(10, int(c * 0.65)) for c in cloud_srgb), em_str=0.45)
    m_cgold  = make_pbr_mat("CloudGoldRim", (196, 160, 88), metallic=0.65, roughness=0.35, emission=(188, 150, 78), em_str=0.42)
    rng = random.Random(hash(scene_id) & 0xFFFFFFFF)
    bm_cl, bm_cl2, bm_cg = bmesh.new(), bmesh.new(), bmesh.new()
    cloud_anchors = [
        (-0.68, 1.06, 0.21), (-0.46, 1.14, 0.14), (0.66, 1.02, 0.22), (0.44, 1.12, 0.14),
        (-0.74, 0.18, 0.18), (0.74, -0.06, 0.19), (-0.64, -0.92, 0.22), (0.66, -0.88, 0.21),
    ]
    for cx, cz, cr in cloud_anchors:
        for k in range(3):
            ox = cx + (k - 1) * cr * 0.58
            oz = cz + rng.uniform(-0.04, 0.04)
            rr = cr * (1.0 - abs(k - 1) * 0.26)
            add_cyl(bm_cl,  (ox, 2.74, oz), rr, 0.03, segs=24, rot_deg=(90, 0, 0))
            add_cyl(bm_cl2, (ox, 2.70, oz - 0.025), rr * 0.78, 0.03, segs=20, rot_deg=(90, 0, 0))
            add_ring_torus(bm_cg, (ox, 2.66, oz), rr * 0.96, 0.0048, maj_seg=28, min_seg=6, rot_deg=(0, 0, 0), arc_deg=195.0)
    make_mesh_obj("UkiyoeClouds", bm_cl, m_cloud)
    make_mesh_obj("UkiyoeCloudsInner", bm_cl2, m_cloud2)
    make_mesh_obj("UkiyoeCloudRims", bm_cg, m_cgold)

    # 3. Drifting Golden Dust Motes / Embers around the scene
    m_spark = make_pbr_mat("GoldSpark", (245, 206, 118), emission=(238, 194, 96), em_str=2.2)
    m_accsp = make_pbr_mat("AccSpark", accent_srgb, emission=accent_srgb, em_str=2.2)
    bm_sp1, bm_sp2 = bmesh.new(), bmesh.new()
    for i in range(42):
        sx = rng.uniform(-0.75, 0.75)
        sz = rng.uniform(-1.14, 1.14)
        sy = rng.uniform(0.3, 2.3)
        sr = rng.uniform(0.0045, 0.011)
        bmesh.ops.create_icosphere(bm_sp1 if i % 2 == 0 else bm_sp2, subdivisions=1, radius=sr, matrix=Matrix.Translation((sx, sy, sz)))
    make_mesh_obj("SparksGold", bm_sp1, m_spark)
    make_mesh_obj("SparksAccent", bm_sp2, m_accsp)

    # 4. Ornate Antique-Gold Japanese Shrine Tarot Border (Camera-Locked Foreground Plane at Y = -3.65)
    m_margin = make_pbr_mat("TarotMargin", (17, 22, 32), metallic=0.02, roughness=0.90, emission=(17, 22, 32), em_str=0.35, noise_var=0.14)
    m_gold   = make_pbr_mat("TarotBorderGold", (202, 168, 94), metallic=0.55, roughness=0.36, emission=(194, 158, 84), em_str=0.58, noise_var=0.12)
    m_gdark  = make_pbr_mat("TarotBorderBand", (23, 29, 42), metallic=0.05, roughness=0.85, emission=(23, 29, 42), em_str=0.32)
    m_gem    = make_pbr_mat("TarotCornerGem", (224, 186, 102), metallic=0.75, roughness=0.25, emission=(212, 174, 90), em_str=0.68)

    fy = -3.65
    # Outer obsidian matte border bands (leaves exact inner window X in [-0.795..0.795], Z in [-1.295..1.295])
    bm_m = bmesh.new()
    add_box(bm_m, (0, fy + 0.03,  1.40), (2.10, 0.02, 0.24))   # Top strip
    add_box(bm_m, (0, fy + 0.03, -1.40), (2.10, 0.02, 0.24))   # Bottom strip
    add_box(bm_m, (-0.90, fy + 0.03, 0), (0.24, 0.02, 3.04))   # Left strip
    add_box(bm_m, ( 0.90, fy + 0.03, 0), (0.24, 0.02, 3.04))   # Right strip
    make_mesh_obj("BorderMargin", bm_m, m_margin, smooth=False)

    # Inner dark-navy decorative channel between outer & inner gold rails
    bm_ch = bmesh.new()
    add_box(bm_ch, (0, fy + 0.02,  1.335), (1.76, 0.015, 0.09))
    add_box(bm_ch, (0, fy + 0.02, -1.335), (1.76, 0.015, 0.09))
    add_box(bm_ch, (-0.835, fy + 0.02, 0), (0.09, 0.015, 2.76))
    add_box(bm_ch, ( 0.835, fy + 0.02, 0), (0.09, 0.015, 2.76))
    make_mesh_obj("BorderChannel", bm_ch, m_gdark, smooth=False)

    # Sculpted Antique-Gold Filigree Rules, Corner Fretwork, Lattice Knots & Medallions
    bm_g = bmesh.new()
    bm_acc = bmesh.new()
    def rect_frame(hw, hh, thick, y_pos):
        add_box(bm_g, (0, y_pos,  hh), (hw * 2 + thick, 0.012, thick))
        add_box(bm_g, (0, y_pos, -hh), (hw * 2 + thick, 0.012, thick))
        add_box(bm_g, (-hw, y_pos, 0), (thick, 0.012, hh * 2 + thick))
        add_box(bm_g, ( hw, y_pos, 0), (thick, 0.012, hh * 2 + thick))

    # Triple hairline antique-gold frame (matches Kitsunebi / Kagutsuchi visual weight!)
    rect_frame(0.905, 1.405, 0.013, fy)
    rect_frame(0.882, 1.382, 0.006, fy)
    rect_frame(0.790, 1.290, 0.011, fy)
    rect_frame(0.768, 1.268, 0.005, fy)

    # Ornate Stepped Shrine Fretwork + Corner Floral Diamonds on all 4 corners!
    bm_in = bmesh.new()
    for sx in (-1, 1):
        for sz in (-1, 1):
            cx, cz = sx * 0.836, sz * 1.336
            # Outer corner square medallion
            add_box(bm_g, (cx, fy - 0.004, cz), (0.095, 0.012, 0.095))
            add_box(bm_in, (cx, fy - 0.007, cz), (0.072, 0.010, 0.072))
            add_box(bm_g, (cx, fy - 0.010, cz), (0.044, 0.014, 0.044), rot_deg=(0, 45, 0))
            add_box(bm_acc, (cx, fy - 0.015, cz), (0.018, 0.014, 0.018), rot_deg=(0, 45, 0))
            # Inner stepped corner notch brackets (classic Japanese Tarot framing!)
            ix, iz = sx * 0.728, sz * 1.228
            add_box(bm_g, (ix, fy, sz * 1.268), (0.088, 0.012, 0.009))
            add_box(bm_g, (sx * 0.768, fy, iz), (0.009, 0.012, 0.088))
            add_box(bm_g, (ix, fy, iz), (0.052, 0.012, 0.052))
            add_box(bm_g, (sx * 0.695, fy - 0.005, sz * 1.195), (0.022, 0.012, 0.022), rot_deg=(0, 45, 0))
    make_mesh_obj("BorderCornerInlays", bm_in, m_gdark, smooth=False)

    # Top & Bottom Center Sacred Lattice Diamonds + Ornamental Scroll Bars
    for sz in (-1, 1):
        cz = sz * 1.336
        for dx, ds in [(-0.085, 0.040), (0.0, 0.056), (0.085, 0.040)]:
            add_box(bm_g, (dx, fy - 0.006, cz), (ds, 0.013, ds), rot_deg=(0, 45, 0))
        add_box(bm_acc, (0, fy - 0.012, cz), (0.022, 0.014, 0.022), rot_deg=(0, 45, 0))
        # Repeating geometric wave/scroll dashes along top & bottom bands
        for ux in (-0.64, -0.52, -0.40, -0.28, -0.18, 0.18, 0.28, 0.40, 0.52, 0.64):
            add_box(bm_g, (ux, fy - 0.003, cz), (0.055, 0.010, 0.012))
            add_box(bm_g, (ux, fy - 0.004, cz), (0.024, 0.011, 0.024), rot_deg=(0, 45, 0))

    # Left & Right Side Filigree Medallions + Repeating Sacred Diamonds + Mini Shrine Torii Motifs!
    for sx in (-1, 1):
        cx = sx * 0.836
        for dz, ds in [(-0.085, 0.040), (0.0, 0.056), (0.085, 0.040)]:
            add_box(bm_g, (cx, fy - 0.006, dz), (ds, 0.013, ds), rot_deg=(0, 45, 0))
        add_box(bm_acc, (cx, fy - 0.012, 0), (0.022, 0.014, 0.022), rot_deg=(0, 45, 0))
        for uz in (-1.10, -0.94, -0.78, -0.62, -0.46, -0.30, -0.18, 0.18, 0.30, 0.46, 0.62, 0.78, 0.94, 1.10):
            add_box(bm_g, (cx, fy - 0.003, uz), (0.012, 0.010, 0.064))
            add_box(bm_g, (cx, fy - 0.004, uz), (0.028, 0.011, 0.028), rot_deg=(0, 45, 0))
        # Subtle miniature Torii silhouettes on side bars (just like Kitsunebi border!)
        for tz in (-0.54, 0.54):
            add_box(bm_g, (cx, fy - 0.007, tz + 0.026), (0.068, 0.012, 0.010))
            add_box(bm_g, (cx, fy - 0.007, tz + 0.012), (0.052, 0.012, 0.007))
            add_box(bm_g, (cx - 0.017, fy - 0.007, tz - 0.006), (0.008, 0.012, 0.054))
            add_box(bm_g, (cx + 0.017, fy - 0.007, tz - 0.006), (0.008, 0.012, 0.054))

    make_mesh_obj("BorderGoldFiligree", bm_g, m_gold, smooth=False)
    make_mesh_obj("BorderAccentGems", bm_acc, m_gem, smooth=False)
    return sc


def add_shrine_torii(center, scale, mat_wood, mat_gold=None):
    """Sculpt a clean iconic Japanese shrine Torii silhouette for Tarot compositions."""
    bm = bmesh.new()
    cx, cy, cz = center
    s = scale
    # Two subtly inward-leaning pillars
    add_cyl(bm, (cx - 0.32 * s, cy, cz + 0.38 * s), 0.042 * s, 0.84 * s, segs=14, rot_deg=(0, -3.5, 0), r2=0.034 * s)
    add_cyl(bm, (cx + 0.32 * s, cy, cz + 0.38 * s), 0.042 * s, 0.84 * s, segs=14, rot_deg=(0,  3.5, 0), r2=0.034 * s)
    # Stone plinth bases
    add_box(bm, (cx - 0.33 * s, cy, cz - 0.02 * s), (0.11 * s, 0.11 * s, 0.10 * s), bevel_w=0.01 * s)
    add_box(bm, (cx + 0.33 * s, cy, cz - 0.02 * s), (0.11 * s, 0.11 * s, 0.10 * s), bevel_w=0.01 * s)
    # Lower nuki tie-beam
    add_box(bm, (cx, cy, cz + 0.62 * s), (0.90 * s, 0.065 * s, 0.065 * s), bevel_w=0.008 * s)
    # Upper curved kasagi top lintel (3-segment gentle upward sweep!)
    add_box(bm, (cx, cy, cz + 0.80 * s), (0.64 * s, 0.095 * s, 0.082 * s), bevel_w=0.01 * s)
    add_box(bm, (cx - 0.41 * s, cy, cz + 0.835 * s), (0.28 * s, 0.092 * s, 0.072 * s), rot_deg=(0, -14, 0), bevel_w=0.008 * s)
    add_box(bm, (cx + 0.41 * s, cy, cz + 0.835 * s), (0.28 * s, 0.092 * s, 0.072 * s), rot_deg=(0,  14, 0), bevel_w=0.008 * s)
    # Center strut
    add_box(bm, (cx, cy, cz + 0.71 * s), (0.075 * s, 0.07 * s, 0.14 * s), bevel_w=0.008 * s)
    ob = make_mesh_obj("ShrineTorii", bm, mat_wood)
    if mat_gold is not None:
        bmg = bmesh.new()
        add_box(bmg, (cx, cy - 0.048 * s, cz + 0.71 * s), (0.048 * s, 0.015 * s, 0.09 * s), bevel_w=0.004 * s)
        add_box(bmg, (cx, cy - 0.048 * s, cz + 0.80 * s), (0.58 * s, 0.012 * s, 0.016 * s))
        make_mesh_obj("ShrineToriiGold", bmg, mat_gold)
    return ob


def import_hq_fbx_clean(fbx_name, exclude_substrings=(), tex_prefix=None, tex_dir=HQ_TEX_DIR):
    """Import an HQ FBX, strip excluded submeshes (e.g. skulls/ofuda/asphalt), return kept objects."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.join(HQ_FBX_DIR, fbx_name))
    added = [o for o in bpy.data.objects if o not in before]
    kept = []
    for o in added:
        low = o.name.lower()
        if o.type != 'MESH' or any(ex.lower() in low for ex in exclude_substrings):
            bpy.data.objects.remove(o, do_unlink=True)
            continue
        kept.append(o)
    return kept


def fit_objects_to_window(objs, target_center=(0, 0.8, 0), target_height=1.75, rot_deg=(0, 0, 0)):
    """Parent imported FBX meshes to a clean rig empty, rotate, normalize scale & center cleanly."""
    root = bpy.data.objects.new("HeroRoot", None)
    bpy.context.scene.collection.objects.link(root)
    for o in objs:
        o.parent = root
    root.rotation_euler = Euler([math.radians(a) for a in rot_deg], 'XYZ')
    bpy.context.view_layer.update()

    # Compute world-space bbox across all mesh vertices
    mins = Vector((1e9, 1e9, 1e9))
    maxs = Vector((-1e9, -1e9, -1e9))
    for o in objs:
        mw = o.matrix_world
        for v in o.data.vertices:
            p = mw @ v.co
            mins.x = min(mins.x, p.x); mins.y = min(mins.y, p.y); mins.z = min(mins.z, p.z)
            maxs.x = max(maxs.x, p.x); maxs.y = max(maxs.y, p.y); maxs.z = max(maxs.z, p.z)
    size = maxs - mins
    cur_h = max(0.001, size.z)
    cur_w = max(0.001, size.x)
    # Keep comfortably within card width (1.36) and requested height
    s = min(target_height / cur_h, 1.36 / cur_w)
    root.scale = (s, s, s)
    bpy.context.view_layer.update()

    # Recenter after scaling
    mins = Vector((1e9, 1e9, 1e9))
    maxs = Vector((-1e9, -1e9, -1e9))
    for o in objs:
        mw = o.matrix_world
        for v in o.data.vertices:
            p = mw @ v.co
            mins.x = min(mins.x, p.x); mins.y = min(mins.y, p.y); mins.z = min(mins.z, p.z)
            maxs.x = max(maxs.x, p.x); maxs.y = max(maxs.y, p.y); maxs.z = max(maxs.z, p.z)
    cen = (mins + maxs) * 0.5
    root.location += Vector(target_center) - cen
    bpy.context.view_layer.update()
    return root


def add_card_lights(light_specs):
    for i, (pos, tgt, col, power, rad) in enumerate(light_specs):
        ld = bpy.data.lights.new(f"CLight_{i}", type='AREA')
        ld.color = srgb_to_lin(col)
        ld.energy = power
        ld.size = rad
        lo = bpy.data.objects.new(f"CLight_{i}", ld)
        lo.location = Vector(pos)
        lo.rotation_euler = (Vector(tgt) - Vector(pos)).to_track_quat('-Z', 'Y').to_euler()
        bpy.context.scene.collection.objects.link(lo)


def make_soft_beam_mat(name, srgb, em_str=2.4, peak_alpha=0.52):
    """Feathered Gaussian vertical light-pillar shader (Transparent BSDF -> Emission) so beams glow smoothly!"""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    mix_sh = nt.nodes.new("ShaderNodeMixShader")
    trans = nt.nodes.new("ShaderNodeBsdfTransparent")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (*srgb_to_lin(srgb), 1.0)
    em.inputs["Strength"].default_value = em_str
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    # Generated X in [0..1] -> distance from center 0.5
    sub = nt.nodes.new("ShaderNodeMath"); sub.operation = 'SUBTRACT'; sub.inputs[1].default_value = 0.5
    ab = nt.nodes.new("ShaderNodeMath");  ab.operation = 'ABSOLUTE'
    mp = nt.nodes.new("ShaderNodeMapRange")
    mp.inputs["From Min"].default_value = 0.0
    mp.inputs["From Max"].default_value = 0.5
    mp.inputs["To Min"].default_value = peak_alpha
    mp.inputs["To Max"].default_value = 0.0
    mp.interpolation_type = 'SMOOTHERSTEP'
    nt.links.new(tc.outputs["Generated"], sep.inputs["Vector"])
    nt.links.new(sep.outputs["X"], sub.inputs[0])
    nt.links.new(sub.outputs["Value"], ab.inputs[0])
    nt.links.new(ab.outputs["Value"], mp.inputs["Value"])
    nt.links.new(mp.outputs["Result"], mix_sh.inputs["Fac"])
    nt.links.new(trans.outputs["BSDF"], mix_sh.inputs[1])
    nt.links.new(em.outputs["Emission"], mix_sh.inputs[2])
    nt.links.new(mix_sh.outputs["Shader"], out.inputs["Surface"])
    return m


def render_mizuchi_card(out_png):
    sc = build_tarot_card_studio("Mizuchi", (24, 52, 92), (12, 28, 52), (30, 58, 96), (68, 178, 255))
    objs = import_hq_fbx_clean("SK_Mizuchi.fbx", exclude_substrings=("FrostOfuda",))
    m_drag = make_fbx_pbr_mat("Miz_Body", "SK_Mizuchi", tint=(95, 228, 245), rough_mul=0.52, metal_add=0.25, em_col=(24, 128, 165), em_str=0.35)
    m_gold = make_pbr_mat("Miz_Gold", (244, 202, 102), metallic=0.92, roughness=0.20, emission=(220, 172, 72), em_str=0.55)
    m_foam = make_pbr_mat("Miz_Foam", (165, 238, 255), metallic=0.05, roughness=0.22, emission=(95, 212, 255), em_str=1.35)
    m_wave = make_pbr_mat("Miz_Wave", (34, 122, 185), metallic=0.35, roughness=0.18, emission=(36, 134, 205), em_str=0.55)
    m_eye  = make_pbr_mat("Miz_Eye",  (255, 228, 122), emission=(255, 212, 92), em_str=3.2)
    for o in objs:
        o.data.materials.clear()
        ln = o.name.lower()
        if "foam" in ln:
            o.data.materials.append(m_foam)
        elif "wave" in ln:
            o.data.materials.append(m_wave)
        elif "fin" in ln or "fang" in ln:
            o.data.materials.append(m_gold)
        elif "eye" in ln:
            o.data.materials.append(m_eye)
        else:
            o.data.materials.append(m_drag)
    fit_objects_to_window(objs, target_center=(0.0, 0.8, -0.05), target_height=1.94, rot_deg=(6, 0, -24))

    bm_h = bmesh.new()
    add_ring_torus(bm_h, (0, 2.0, 0.25), 0.62, 0.015, maj_seg=64, min_seg=10)
    add_ring_torus(bm_h, (0, 2.0, 0.25), 0.54, 0.008, maj_seg=64, min_seg=8)
    for a in range(12):
        ang = a * 30.0
        rad = math.radians(ang)
        add_box(bm_h, (math.cos(rad) * 0.58, 1.98, 0.25 + math.sin(rad) * 0.58), (0.030, 0.015, 0.030), rot_deg=(0, ang + 45, 0))
    make_mesh_obj("MizuchiHalo", bm_h, m_gold)

    bm_w = bmesh.new()
    add_ring_torus(bm_w, (0.02, 1.35, -0.35), 0.64, 0.030, maj_seg=48, min_seg=10, rot_deg=(12, 18, 0), arc_deg=205, taper=True)
    add_ring_torus(bm_w, (-0.04, 1.20, 0.10), 0.58, 0.022, maj_seg=48, min_seg=10, rot_deg=(-14, -145, 0), arc_deg=185, taper=True)
    make_mesh_obj("MizuchiArcs", bm_w, m_foam)

    add_card_lights([
        ((-1.6, -2.5,  1.6), (0, 0.8, 0), (145, 228, 255), 140.0, 1.6),
        (( 1.7, -2.0, -0.6), (0, 0.8, 0), (255, 212, 128), 110.0, 1.4),
        (( 0.0,  2.2,  1.2), (0, 0.8, 0), ( 88, 210, 255), 115.0, 1.5),
    ])
    sc.render.filepath = out_png
    bpy.ops.render.render(write_still=True)


def render_inazuma_card(out_png):
    sc = build_tarot_card_studio("Inazuma", (22, 32, 72), (12, 20, 46), (34, 46, 84), (92, 208, 255))
    objs = import_hq_fbx_clean("SK_Inazuma.fbx", exclude_substrings=("Asphalt", "Lightning"))
    m_brz = make_pbr_mat("Ina_Bronze", (206, 166, 90), metallic=0.88, roughness=0.22, emission=(135, 102, 46), em_str=0.45)
    m_gld = make_pbr_mat("Ina_Gold",   (252, 212, 108), metallic=0.95, roughness=0.16, emission=(236, 184, 78), em_str=0.72)
    m_crd = make_pbr_mat("Ina_Cord",   (222, 48, 56),   metallic=0.05, roughness=0.40, emission=(185, 34, 42), em_str=0.65)
    m_lgt = make_pbr_mat("Ina_Bolt",   (72, 212, 255),  emission=(64, 204, 255), em_str=2.6)
    m_lcor = make_pbr_mat("Ina_Core",  (196, 246, 255), emission=(175, 240, 255), em_str=3.4)
    for o in objs:
        o.data.materials.clear()
        ln = o.name.lower()
        if "gold" in ln:
            o.data.materials.append(m_gld)
        elif "cord" in ln:
            o.data.materials.append(m_crd)
        else:
            o.data.materials.append(m_brz)
    fit_objects_to_window(objs, target_center=(0.0, 0.72, 0.04), target_height=1.88, rot_deg=(8, -4, 20))

    # Sculpted Raijin Thunder Drum Ring (Taiko Halo of 8 Sacred Gold Beads!) behind the Vajra!
    bm_r = bmesh.new()
    add_ring_torus(bm_r, (0, 1.90, 0.06), 0.62, 0.018, maj_seg=64, min_seg=10)
    add_ring_torus(bm_r, (0, 1.90, 0.06), 0.50, 0.008, maj_seg=64, min_seg=8)
    for i in range(8):
        ang = math.radians(i * 45.0)
        px, pz = math.cos(ang) * 0.62, 0.06 + math.sin(ang) * 0.62
        add_cyl(bm_r, (px, 1.85, pz), 0.065, 0.04, segs=18, rot_deg=(90, 0, 0))
    make_mesh_obj("RaijinRing", bm_r, m_gld)

    # Electric-cyan forked lightning arcs framing the sides & behind the Vajra (NEVER hiding the bronze Vajra!)
    bm_b, bm_bc = bmesh.new(), bmesh.new()
    bolts = [
        [(-0.22, 1.12), (-0.48, 0.76), (-0.30, 0.40), (-0.60, 0.02), (-0.38, -0.44), (-0.56, -0.96)],
        [( 0.22, 1.12), ( 0.48, 0.74), ( 0.30, 0.36), ( 0.60, -0.04), ( 0.36, -0.46), ( 0.56, -0.96)],
        [(-0.56, 0.62), (-0.32, 0.34), (-0.48, -0.02)],
        [( 0.56, 0.56), ( 0.32, 0.28), ( 0.48, -0.06)],
    ]
    for path in bolts:
        for i in range(len(path) - 1):
            p0 = Vector((path[i][0], 1.48, path[i][1]))
            p1 = Vector((path[i + 1][0], 1.48, path[i + 1][1]))
            mid = (p0 + p1) * 0.5
            vec = p1 - p0
            length = vec.length
            rot_q = vec.normalized().to_track_quat('Z', 'Y')
            mat = Matrix.Translation(mid) @ rot_q.to_matrix().to_4x4()
            bmesh.ops.create_cone(bm_b,  cap_ends=True, segments=8, radius1=0.024, radius2=0.018, depth=length, matrix=mat)
            bmesh.ops.create_cone(bm_bc, cap_ends=True, segments=8, radius1=0.009, radius2=0.007, depth=length, matrix=Matrix.Translation((0, -0.03, 0)) @ mat)
    make_mesh_obj("ForkedBoltsOuter", bm_b, m_lgt)
    make_mesh_obj("ForkedBoltsCore",  bm_bc, m_lcor)

    add_card_lights([
        (( 1.4, -2.5,  1.4), (0, 0.72, 0), (160, 236, 255), 160.0, 1.5),
        ((-1.5, -2.3, -0.4), (0, 0.72, 0), (255, 218, 128), 140.0, 1.4),
        (( 0.0, -2.6,  0.2), (0, 0.72, 0), (255, 240, 210),  90.0, 1.2),
    ])
    sc.render.filepath = out_png
    bpy.ops.render.render(write_still=True)


def render_futsunushi_card(out_png):
    sc = build_tarot_card_studio("Futsunushi", (38, 30, 52), (22, 16, 30), (54, 42, 68), (245, 206, 112))
    objs = import_hq_fbx_clean("SK_Futsunushi.fbx", exclude_substrings=("SacredOfuda",))
    m_bld  = make_pbr_mat("Fut_Blade", (148, 164, 198), metallic=0.92, roughness=0.18, emission=(95, 112, 148), em_str=0.55)
    m_gld  = make_pbr_mat("Fut_Gold",  (252, 210, 104), metallic=0.94, roughness=0.18, emission=(232, 182, 76), em_str=0.72)
    m_glow = make_pbr_mat("Fut_Glow",  (255, 220, 118), emission=(255, 208, 96), em_str=3.2)
    m_crd  = make_pbr_mat("Fut_Cord",  (214, 42, 48),   metallic=0.04, roughness=0.45, emission=(165, 28, 34), em_str=0.48)
    m_rope = make_pbr_mat("Fut_Rope",  (234, 216, 172), metallic=0.02, roughness=0.65, emission=(178, 156, 108), em_str=0.36)
    m_shid = make_pbr_mat("Fut_Shide", (248, 244, 232), metallic=0.0,  roughness=0.50, emission=(220, 214, 198), em_str=0.55)
    m_slat = make_pbr_mat("Fut_Slate", (72, 74, 92),    metallic=0.18, roughness=0.52, emission=(36, 38, 52), em_str=0.30)
    for o in objs:
        o.data.materials.clear()
        ln = o.name.lower()
        if "goldglow" in ln:
            o.data.materials.append(m_glow)
        elif "gold" in ln:
            o.data.materials.append(m_gld)
        elif "blade" in ln or "iron" in ln:
            o.data.materials.append(m_bld)
        elif "cord" in ln:
            o.data.materials.append(m_crd)
        elif "rope" in ln:
            o.data.materials.append(m_rope)
        elif "shide" in ln:
            o.data.materials.append(m_shid)
        else:
            o.data.materials.append(m_slat)
    fit_objects_to_window(objs, target_center=(0.0, 0.78, -0.08), target_height=2.04, rot_deg=(14, 0, 18))

    # Celestial Golden Halo Portal behind hilt
    bm_h = bmesh.new()
    add_ring_torus(bm_h, (0, 1.95, 0.52), 0.56, 0.017, maj_seg=64, min_seg=10)
    add_ring_torus(bm_h, (0, 1.95, 0.52), 0.44, 0.009, maj_seg=64, min_seg=8)
    for i in range(16):
        ang = i * 22.5
        rad = math.radians(ang)
        rlen = 0.24 if i % 2 == 0 else 0.14
        rmid = 0.56 + rlen * 0.5
        add_box(bm_h, (math.cos(rad) * rmid, 1.95, 0.52 + math.sin(rad) * rmid), (rlen, 0.010, 0.013), rot_deg=(0, -ang, 0))
    make_mesh_obj("CelestialHalo", bm_h, m_gld)

    # Soft feathered Gaussian golden starlight beam descending behind the Odachi (NO hard opaque box!)
    m_beam = make_soft_beam_mat("Fut_SoftBeam", (255, 208, 102), em_str=2.2, peak_alpha=0.45)
    bm_bm = bmesh.new()
    add_box(bm_bm, (0, 2.08, 0.05), (0.68, 0.01, 2.38))
    make_mesh_obj("CelestialBeam", bm_bm, m_beam, smooth=False)

    add_card_lights([
        ((-1.8, -2.3,  1.2), (0, 0.78, 0), (255, 226, 152), 165.0, 1.4),
        (( 1.8, -2.1,  0.4), (0, 0.78, 0), (195, 224, 255), 145.0, 1.4),
        (( 0.0, -2.5, -1.0), (0, 0.78, -0.5), (255, 204, 102), 115.0, 1.2),
    ])
    sc.render.filepath = out_png
    bpy.ops.render.render(write_still=True)


def render_yomibaku_card(out_png):
    """
    100% ROBLOX-SAFE YOMI BAKU (Forbidden Mythic):
    Explicitly EXCLUDES OniSkull, OniHorns, CursedOfuda, and kanji KegareSeal!
    """
    sc = build_tarot_card_studio("YomiBaku", (46, 18, 76), (26, 12, 48), (64, 28, 98), (196, 78, 255))
    objs = import_hq_fbx_clean(
        "SK_YomiBaku.fbx",
        exclude_substrings=("OniSkull", "OniHorns", "CursedOfuda", "KegareSeal", "Asphalt"),
    )
    # Faceted glowing amethyst crystals (low emission + crisp specular so every crystal facet gleams!)
    m_crys = make_pbr_mat("Yomi_Crystal", (142, 44, 225), metallic=0.32, roughness=0.14, emission=(126, 36, 210), em_str=0.68)
    m_vglo = make_pbr_mat("Yomi_Glow",    (204, 88, 255), emission=(188, 68, 255), em_str=2.3)
    for o in objs:
        o.data.materials.clear()
        if "glow" in o.name.lower():
            o.data.materials.append(m_vglo)
        else:
            o.data.materials.append(m_crys)
    if objs:
        fit_objects_to_window(objs, target_center=(0.0, 0.85, -0.62), target_height=0.84, rot_deg=(24, 0, 15))

    m_void = make_pbr_mat("Yomi_Void",  (14, 5, 26), metallic=0.15, roughness=0.08)
    m_gld  = make_pbr_mat("Yomi_Gold",  (245, 202, 104), metallic=0.95, roughness=0.18, emission=(226, 174, 78), em_str=0.72)
    m_tor  = make_pbr_mat("Yomi_Torii", (32, 14, 48), metallic=0.20, roughness=0.45, emission=(28, 12, 42), em_str=0.35)

    # Soft radial amethyst aura behind the Torii & Singularity
    m_aura = make_soft_beam_mat("Yomi_Aura", (168, 52, 245), em_str=1.6, peak_alpha=0.38)
    bm_au = bmesh.new()
    add_box(bm_au, (0, 2.05, -0.05), (0.85, 0.01, 2.35))
    make_mesh_obj("YomiAura", bm_au, m_aura, smooth=False)

    bm_v = bmesh.new()
    bmesh.ops.create_icosphere(bm_v, subdivisions=4, radius=0.27, matrix=Matrix.Translation((0, 0.92, 0.26)))
    make_mesh_obj("VoidCore", bm_v, m_void)

    bm_cor = bmesh.new()
    add_ring_torus(bm_cor, (0, 1.02, 0.26), 0.305, 0.026, maj_seg=64, min_seg=12)
    add_ring_torus(bm_cor, (0, 1.15, 0.26), 0.40,  0.011, maj_seg=64, min_seg=10)
    make_mesh_obj("VoidCorona", bm_cor, m_vglo)

    bm_ast = bmesh.new()
    add_ring_torus(bm_ast, (0, 0.98, 0.26), 0.55, 0.017, maj_seg=64, min_seg=10, rot_deg=(0, 0, 0))
    add_ring_torus(bm_ast, (0, 0.98, 0.26), 0.48, 0.013, maj_seg=64, min_seg=10, rot_deg=(58, 22, 18))
    add_ring_torus(bm_ast, (0, 0.98, 0.26), 0.48, 0.013, maj_seg=64, min_seg=10, rot_deg=(-58, -22, 18))
    for rot_y in (0.0, 45.0):
        for s in (-1, 1):
            m_sq = mat_trs((0, 1.42, 0.26), (0, rot_y, 0), (1, 1, 1))
            bmesh.ops.create_cube(bm_ast, size=1.0, matrix=m_sq @ mat_trs((0, 0, s * 0.46), (0, 0, 0), (0.92, 0.014, 0.015)))
            bmesh.ops.create_cube(bm_ast, size=1.0, matrix=m_sq @ mat_trs((s * 0.46, 0, 0), (0, 0, 0), (0.015, 0.014, 0.92)))
    for i in range(10):
        ang = math.radians(i * 36.0 + 14.0)
        rr = 0.62 + (i % 2) * 0.07
        add_box(bm_ast, (math.cos(ang) * rr, 1.12, 0.26 + math.sin(ang) * rr), (0.038, 0.02, 0.080), rot_deg=(12, i * 36.0, 15))
    make_mesh_obj("AstrolabeGold", bm_ast, m_gld)

    add_shrine_torii((0, 0.42, -1.06), 0.68, m_tor, m_gld)

    add_card_lights([
        (( 0.0, -2.5,  0.4), (0, 0.9, 0.2), (225, 130, 255), 145.0, 1.5),
        (( 1.6, -2.0,  1.4), (0, 0.9, 0.0), (255, 212, 128), 115.0, 1.4),
        ((-1.6, -2.0, -0.8), (0, 0.9, -0.5), (180, 92, 255), 135.0, 1.4),
    ])
    sc.render.filepath = out_png
    bpy.ops.render.render(write_still=True)


def render_shikigami_card(out_png):
    sc = build_tarot_card_studio("Shikigami", (56, 20, 36), (26, 12, 24), (72, 28, 46), (226, 62, 92))
    objs_base = import_hq_fbx_clean("SK_Shikigami.fbx")
    m_crow = make_fbx_pbr_mat("Shik_Paper", "shikigami", tex_dir=HQ_ART_DIR, rough_mul=0.62, metal_add=0.22, em_col=(165, 38, 48), em_str=0.45)
    m_beak = make_pbr_mat("Shik_Gold", (252, 208, 102), metallic=0.94, roughness=0.18, emission=(236, 186, 78), em_str=0.75)
    m_eye  = make_pbr_mat("Shik_Eye",  (255, 62, 98),  emission=(255, 48, 86), em_str=3.8)
    m_trl  = make_pbr_mat("Shik_Trl",  (255, 210, 114), emission=(245, 192, 86), em_str=2.2)
    for o in objs_base:
        o.data.materials.clear()
        ln = o.name.lower()
        if "beak" in ln:
            o.data.materials.append(m_beak)
        elif "eye" in ln:
            o.data.materials.append(m_eye)
        elif "trail" in ln:
            o.data.materials.append(m_trl)
        else:
            o.data.materials.append(m_crow)

    # Warm muted antique crimson-gold moon so the bold front-lit Origami Crows POP sharply in foreground!
    m_moon = make_pbr_mat("Shik_Moon", (218, 152, 112), emission=(198, 128, 88), em_str=0.95)
    bm_m = bmesh.new()
    add_cyl(bm_m, (0, 2.30, 0.34), 0.44, 0.03, segs=64, rot_deg=(90, 0, 0))
    make_mesh_obj("ShikigamiMoon", bm_m, m_moon)
    bm_mr = bmesh.new()
    add_ring_torus(bm_mr, (0, 2.22, 0.34), 0.47, 0.014, maj_seg=64, min_seg=10)
    add_ring_torus(bm_mr, (0, 2.24, 0.34), 0.56, 0.008, maj_seg=64, min_seg=8)
    make_mesh_obj("ShikigamiMoonRim", bm_mr, m_beak)

    # Hero Origami Crow — 1.65x larger, angled cleanly toward camera so red-and-gold folded wings dominate!
    lead = fit_objects_to_window(objs_base, target_center=(0.02, 0.65, 0.14), target_height=1.22, rot_deg=(46, -12, -26))

    def spawn_wingman(loc, rot_deg, scale_mul):
        wroot = bpy.data.objects.new("WingRoot", None)
        bpy.context.scene.collection.objects.link(wroot)
        wroot.location = Vector(loc)
        wroot.rotation_euler = Euler([math.radians(a) for a in rot_deg], 'XYZ')
        wroot.scale = tuple(c * scale_mul for c in lead.scale)
        for o in objs_base:
            dup = o.copy()
            dup.data = o.data
            bpy.context.scene.collection.objects.link(dup)
            dup.parent = wroot
            dup.matrix_parent_inverse = o.matrix_parent_inverse.copy()

    spawn_wingman((-0.34, 1.08,  0.74), (42,  16, -14), 0.58)
    spawn_wingman(( 0.34, 1.02, -0.44), (48, -20, -40), 0.64)

    m_rib = make_pbr_mat("Shik_Ribbon", (222, 46, 78), emission=(210, 38, 70), em_str=1.8)
    bm_rb = bmesh.new()
    add_ring_torus(bm_rb, (0.0, 1.55, 0.05), 0.64, 0.015, maj_seg=56, min_seg=8, rot_deg=(14, -22, 0), arc_deg=235, taper=True)
    add_ring_torus(bm_rb, (0.0, 1.65, -0.15), 0.52, 0.011, maj_seg=56, min_seg=8, rot_deg=(-18, 155, 0), arc_deg=210, taper=True)
    make_mesh_obj("ShikigamiRibbons", bm_rb, m_rib)

    m_tor = make_pbr_mat("Shik_Torii", (36, 14, 24), metallic=0.15, roughness=0.5, emission=(28, 10, 18), em_str=0.35)
    add_shrine_torii((0, 0.55, -1.14), 0.58, m_tor, m_beak)

    add_card_lights([
        ((-1.4, -2.5,  1.2), (0, 0.65, 0.1), (255, 224, 162), 185.0, 1.6),
        (( 1.5, -2.4, -0.3), (0, 0.65, 0.1), (255, 132, 156), 145.0, 1.5),
        (( 0.0, -2.6,  0.4), (0, 0.65, 0.1), (255, 240, 212), 110.0, 1.4),
    ])
    sc.render.filepath = out_png
    bpy.ops.render.render(write_still=True)


def render_amaterasu_card(out_png):
    """Bespoke Blender 3D Solar Goddess Amaterasu Tarot Card: Yata-no-Kagami Sacred Sun Mirror + Soft Feathered Sunfire Pillar + Shrine Torii!"""
    sc = build_tarot_card_studio("Amaterasu", (68, 42, 16), (34, 20, 10), (88, 56, 26), (255, 198, 58))
    m_core = make_pbr_mat("Ama_Core", (255, 244, 196), emission=(255, 226, 142), em_str=2.8)
    m_gld  = make_pbr_mat("Ama_Gold", (252, 202,  84), metallic=0.94, roughness=0.16, emission=(236, 174, 52), em_str=0.85)
    m_sun  = make_pbr_mat("Ama_Sun",  (255, 148,  34), emission=(248, 132,  26), em_str=2.1)
    m_beam = make_soft_beam_mat("Ama_SoftBeam", (255, 196, 78), em_str=2.2, peak_alpha=0.58)
    m_tor  = make_pbr_mat("Ama_Torii", (36, 18, 10), metallic=0.18, roughness=0.42, emission=(28, 14, 8), em_str=0.25)

    # 1. Feathered Cathedral Pillar of Radiant Golden Sunfire beaming down to the Torii (ZERO hard box edges!)
    bm_p = bmesh.new()
    add_box(bm_p, (0, 1.88, -0.05), (0.82, 0.01, 2.38))
    make_mesh_obj("SunfirePillar", bm_p, m_beam, smooth=False)

    # 2. Yata-no-Kagami Sacred 8-Petal Solar Mirror & Sunburst Corona (Z = +0.42)
    cz = 0.42
    bm_c = bmesh.new()
    add_cyl(bm_c, (0, 1.02, cz), 0.23, 0.04, segs=48, rot_deg=(90, 0, 0))
    make_mesh_obj("SolarCore", bm_c, m_core)

    bm_g = bmesh.new()
    add_ring_torus(bm_g, (0, 0.96, cz), 0.26, 0.022, maj_seg=64, min_seg=12)
    add_ring_torus(bm_g, (0, 1.00, cz), 0.38, 0.018, maj_seg=64, min_seg=12)
    add_ring_torus(bm_g, (0, 1.04, cz), 0.50, 0.010, maj_seg=64, min_seg=10)
    for i in range(8):
        ang = i * 45.0
        rad = math.radians(ang)
        add_box(bm_g, (math.cos(rad) * 0.33, 0.98, cz + math.sin(rad) * 0.33), (0.12, 0.024, 0.12), rot_deg=(0, ang + 45, 0), bevel_w=0.012)
    bm_r = bmesh.new()
    for i in range(24):
        ang = i * 15.0
        rad = math.radians(ang)
        long_ray = (i % 2 == 0)
        rlen = 0.34 if long_ray else 0.19
        rmid = 0.39 + rlen * 0.5
        mat = mat_trs((math.cos(rad) * rmid, 1.10, cz + math.sin(rad) * rmid), (0, -ang + 90, 0), (1, 1, 1))
        bmesh.ops.create_cone(
            bm_r if long_ray else bm_g,
            cap_ends=True, segments=6,
            radius1=0.036 if long_ray else 0.022,
            radius2=0.002, depth=rlen, matrix=mat,
        )
    make_mesh_obj("SolarMirrorGold", bm_g, m_gld)
    make_mesh_obj("SolarRaysFlame", bm_r, m_sun)

    bm_gd = bmesh.new()
    add_ring_torus(bm_gd, (0, 0.90, -0.96), 0.48, 0.016, maj_seg=48, min_seg=10, rot_deg=(76, 0, 0))
    add_ring_torus(bm_gd, (0, 0.90, -0.96), 0.30, 0.012, maj_seg=48, min_seg=10, rot_deg=(76, 0, 0))
    make_mesh_obj("GroundSeal", bm_gd, m_sun)
    add_shrine_torii((0, 0.52, -0.98), 0.76, m_tor, m_gld)

    add_card_lights([
        (( 0.0, -2.5,  0.6), (0, 1.0, 0.3), (255, 224, 132), 165.0, 1.6),
        (( 1.6, -2.0, -0.6), (0, 0.8, -0.4), (255, 182, 78), 115.0, 1.4),
        ((-1.6, -2.0,  0.8), (0, 0.8, 0.2), (255, 212, 118), 115.0, 1.4),
    ])
    sc.render.filepath = out_png
    bpy.ops.render.render(write_still=True)


def render_tsukuyomi_card(out_png):
    """Bespoke Blender 3D Crimson Eclipse Tsukuyomi Tarot Card: Vivid Ruby-Crimson Crescent Moon + 5 Sweeping Slash Arcs + Moonlit Lake Torii!"""
    sc = build_tarot_card_studio("Tsukuyomi", (54, 14, 38), (24, 8, 28), (74, 20, 48), (225, 28, 78))
    m_dark = make_pbr_mat("Tsu_Dark",  (18, 6, 20), metallic=0.15, roughness=0.22)
    # Deep ruby-crimson emission kept <= 1.85 so AgX stays rich vivid crimson instead of pastel pink!
    m_crim = make_pbr_mat("Tsu_Crim",  (228, 20, 62),  emission=(220, 16, 56), em_str=1.95)
    m_rose = make_pbr_mat("Tsu_Rose",  (242, 64, 114), emission=(236, 48, 98), em_str=1.65)
    m_gld  = make_pbr_mat("Tsu_Gold",  (244, 198, 102), metallic=0.94, roughness=0.18, emission=(228, 176, 78), em_str=0.80)
    m_lake = make_pbr_mat("Tsu_Lake",  (42, 12, 34), metallic=0.60, roughness=0.12, emission=(96, 18, 48), em_str=0.48)
    m_tor  = make_pbr_mat("Tsu_Torii", (26, 8, 22), metallic=0.18, roughness=0.45, emission=(28, 8, 22), em_str=0.32)

    # Soft crimson horizon beam glow behind the Torii & eclipse
    m_glow = make_soft_beam_mat("Tsu_HorizonGlow", (215, 22, 68), em_str=1.5, peak_alpha=0.38)
    bm_gl = bmesh.new()
    add_box(bm_gl, (0, 2.05, -0.05), (0.95, 0.01, 2.35))
    make_mesh_obj("TsuAura", bm_gl, m_glow, smooth=False)

    cz = 0.44
    bm_m1 = bmesh.new()
    add_cyl(bm_m1, (0.0, 1.45, cz), 0.44, 0.04, segs=64, rot_deg=(90, 0, 0))
    make_mesh_obj("MoonBright", bm_m1, m_crim)
    bm_m2 = bmesh.new()
    add_cyl(bm_m2, (0.14, 1.25, cz + 0.11), 0.39, 0.05, segs=64, rot_deg=(90, 0, 0))
    make_mesh_obj("MoonEclipse", bm_m2, m_dark)

    bm_go = bmesh.new()
    add_ring_torus(bm_go, (0.0, 1.32, cz), 0.47, 0.012, maj_seg=64, min_seg=10)
    add_ring_torus(bm_go, (0.0, 1.38, cz), 0.57, 0.008, maj_seg=64, min_seg=8)
    make_mesh_obj("MoonGoldOrbit", bm_go, m_gld)

    bm_s1 = bmesh.new()
    bm_s2 = bmesh.new()
    slash_specs = [
        (bm_s1, (-0.06, 0.92,  0.34), 0.62, 0.034, ( 12,  -38, 0), 145),
        (bm_s2, ( 0.06, 0.88,  0.22), 0.56, 0.025, (-10,  142, 0), 135),
        (bm_s1, ( 0.00, 0.84, -0.10), 0.68, 0.030, ( 16,  -12, 0), 155),
        (bm_s2, (-0.04, 0.82, -0.26), 0.54, 0.022, (-14,  175, 0), 140),
        (bm_s1, ( 0.04, 0.80,  0.54), 0.52, 0.020, ( 18,   85, 0), 125),
    ]
    for bm_t, pos, r_maj, r_min, rot, arc in slash_specs:
        add_ring_torus(bm_t, pos, r_maj, r_min, maj_seg=52, min_seg=10, rot_deg=rot, arc_deg=arc, taper=True)
    make_mesh_obj("CrimsonSlashes", bm_s1, m_crim)
    make_mesh_obj("RoseSlashes", bm_s2, m_rose)

    rng = random.Random(777)
    bm_pet = bmesh.new()
    for _ in range(22):
        px = rng.uniform(-0.68, 0.68)
        pz = rng.uniform(-0.92, 1.02)
        add_box(bm_pet, (px, 0.72, pz), (0.032, 0.006, 0.018), rot_deg=(rng.uniform(-30, 30), rng.uniform(0, 180), rng.uniform(-25, 25)))
    make_mesh_obj("SakuraPetals", bm_pet, m_rose)

    bm_lk = bmesh.new()
    add_box(bm_lk, (0, 1.55, -1.06), (1.70, 0.02, 0.48))
    make_mesh_obj("ShrineLake", bm_lk, m_lake, smooth=False)
    bm_rp = bmesh.new()
    for rz, rw in [(-0.88, 0.52), (-0.95, 0.42), (-1.02, 0.32), (-1.09, 0.24), (-1.16, 0.16)]:
        add_box(bm_rp, (0, 1.48, rz), (rw, 0.012, 0.012))
    make_mesh_obj("LakeRipples", bm_rp, m_crim, smooth=False)
    add_shrine_torii((0, 0.50, -0.96), 0.70, m_tor, m_gld)

    add_card_lights([
        ((-1.4, -2.4,  0.8), (0, 1.0, 0.3), (255, 96, 148), 145.0, 1.5),
        (( 1.6, -2.2, -0.4), (0, 0.8, -0.2), (255, 206, 122), 110.0, 1.4),
        (( 0.0,  2.2,  0.5), (0, 1.0, 0.3), (235,  32,  82), 130.0, 1.4),
    ])
    sc.render.filepath = out_png
    bpy.ops.render.render(write_still=True)


BLENDER_CARD_RENDERERS = {
    "Mizuchi":    render_mizuchi_card,
    "Inazuma":    render_inazuma_card,
    "Futsunushi": render_futsunushi_card,
    "YomiBaku":   render_yomibaku_card,
    "Shikigami":  render_shikigami_card,
    "Amaterasu":  render_amaterasu_card,
    "Tsukuyomi":  render_tsukuyomi_card,
}


def build_all_20_card_pngs():
    print("=== STAGE A: Exporting all 20 512x768 Spell Talisman Card PNGs ===")
    for sp in SPELLS:
        sid = sp["id"]
        if sp["src"] is not None:
            src_path = os.path.join(ART_DIR, sp["src"])
            if not os.path.exists(src_path):
                raise FileNotFoundError(f"Missing illustrated card source: {src_path}")
            img = bpy.data.images.load(src_path)
            img.scale(512, 768)
            img.filepath_raw = sp["png"]
            img.file_format = 'PNG'
            img.save()
            bpy.data.images.remove(img)
            print(f"  [Illustrated] {sid:12s} -> {os.path.basename(sp['png'])} ({os.path.getsize(sp['png'])} bytes)")
        else:
            BLENDER_CARD_RENDERERS[sid](sp["png"])
            print(f"  [Blender 3D ] {sid:12s} -> {os.path.basename(sp['png'])} ({os.path.getsize(sp['png'])} bytes)")


# ==============================================================================
# STAGE B: Sculpted 3D Standard & Mythic Spell Talisman Card Builders
# ==============================================================================
def build_uv_quad_obj(name, width, height, y_offset, mat, parent=None, flip_normal=False):
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    hw, hh = width * 0.5, height * 0.5
    v0 = bm.verts.new((-hw, y_offset, -hh))
    v1 = bm.verts.new(( hw, y_offset, -hh))
    v2 = bm.verts.new(( hw, y_offset,  hh))
    v3 = bm.verts.new((-hw, y_offset,  hh))
    if not flip_normal:
        f = bm.faces.new((v0, v1, v2, v3))
        uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
    else:
        f = bm.faces.new((v1, v0, v3, v2))
        uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
    for loop, uv in zip(f.loops, uvs):
        loop[uv_layer].uv = uv
    me = bpy.data.meshes.new(name + "_me")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    ob.data.materials.append(mat)
    if parent:
        ob.parent = parent
    return ob


def build_spell_card_3d(prefix, art_mat, accent_srgb, tier, mats, loc=(0, 0, 0), rot_deg=(0, 0, 0), scale=1.0):
    """
    Build a sculpted multi-part 3D Spell Talisman Card standing upright (front faces -Y).
      tier='standard': Beveled ivory-parchment body, antique gold filigree corners,
                       vermilion lacquer reverse with 5-Phase Gogyo geometric seal.
      tier='mythic'  : Grand gilded obsidian body, sculpted celestial corner wings,
                       raised sunburst crown diamonds, twin full-perimeter aura rails,
                       imperial obsidian-violet reverse with multi-ring Astrolabe seal!
    """
    is_mythic = (tier == "mythic")
    root = bpy.data.objects.new(prefix + "_Root", None)
    bpy.context.scene.collection.objects.link(root)
    root.location = Vector(loc)
    root.rotation_euler = Euler([math.radians(a) for a in rot_deg], 'XYZ')
    root.scale = (scale, scale, scale)

    W = 0.228 if is_mythic else 0.220
    H = 0.342 if is_mythic else 0.330
    T = 0.0108 if is_mythic else 0.0086
    art_w = W - (0.024 if is_mythic else 0.022)
    art_h = H - (0.028 if is_mythic else 0.026)

    # 1. Beveled Card Body
    bm_body = bmesh.new()
    add_box(bm_body, (0, 0, 0), (W, T, H), bevel_w=0.0028 if is_mythic else 0.0022)
    ob_body = make_mesh_obj(prefix + "_Body", bm_body, mats["body_mythic" if is_mythic else "body_std"], parent=root)

    # 2. Clean [0..1] UV Front Art Plane facing -Y
    ob_art = build_uv_quad_obj(prefix + "_ArtFace", art_w, art_h, -T * 0.5 - 0.0008, art_mat, parent=root)

    # 3. Sculpted Antique Gold Trim Frame + Corner Filigree + Reverse Sacred Geometry Seal
    bm_gold = bmesh.new()
    frame_y = -T * 0.5 - 0.0015
    fw = 0.0048 if is_mythic else 0.0042
    ft = 0.0026 if is_mythic else 0.0022

    # Front outer gold frame rails
    add_box(bm_gold, (0, frame_y,  art_h * 0.5 + 0.0012), (art_w + 0.009, ft, fw), bevel_w=0.0005)
    add_box(bm_gold, (0, frame_y, -art_h * 0.5 - 0.0012), (art_w + 0.009, ft, fw), bevel_w=0.0005)
    add_box(bm_gold, (-art_w * 0.5 - 0.0012, frame_y, 0), (fw, ft, art_h + 0.009), bevel_w=0.0005)
    add_box(bm_gold, ( art_w * 0.5 + 0.0012, frame_y, 0), (fw, ft, art_h + 0.009), bevel_w=0.0005)

    # Front corners & crowns
    for sx in (-1, 1):
        for sz in (-1, 1):
            cx = sx * (art_w * 0.5 - 0.005)
            cz = sz * (art_h * 0.5 - 0.005)
            add_box(bm_gold, (cx, frame_y - 0.0008, cz), (0.019, 0.0028, 0.019), rot_deg=(0, 45, 0), bevel_w=0.0006)
            if is_mythic:
                # Sleek Flush Stepped Imperial L-Corner Caps hugging the obsidian bevel cleanly!
                add_box(bm_gold, (sx * (W * 0.5 + 0.0015), 0, sz * (H * 0.5 - 0.022)), (0.0075, T + 0.0032, 0.048), bevel_w=0.0012)
                add_box(bm_gold, (sx * (W * 0.5 - 0.022), 0, sz * (H * 0.5 + 0.0015)), (0.048, T + 0.0032, 0.0075), bevel_w=0.0012)
                add_box(bm_gold, (sx * (W * 0.5 + 0.0025), 0, sz * (H * 0.5 + 0.0025)), (0.013, T + 0.0040, 0.013), rot_deg=(0, 45, 0), bevel_w=0.0010)

    # Top & bottom crest diamonds (Mythic gets sleek gilded temple triple crown!)
    for sz in (-1, 1):
        cz = sz * (art_h * 0.5 + 0.0025)
        dsz = 0.020 if is_mythic else 0.016
        add_box(bm_gold, (0, frame_y - 0.0010, cz), (dsz, 0.0034, dsz), rot_deg=(0, 45, 0), bevel_w=0.0006)
        if is_mythic:
            add_box(bm_gold, (-0.018, frame_y - 0.0007, cz), (0.011, 0.0026, 0.011), rot_deg=(0, 45, 0), bevel_w=0.0004)
            add_box(bm_gold, ( 0.018, frame_y - 0.0007, cz), (0.011, 0.0026, 0.011), rot_deg=(0, 45, 0), bevel_w=0.0004)
            add_box(bm_gold, (0, 0, sz * (H * 0.5 + 0.0055)), (0.014, T + 0.0025, 0.014), rot_deg=(0, 45, 0), bevel_w=0.0010)
    if is_mythic:
        # Sleek side midpoint jewel diamond clasps flush to the rail
        for sx in (-1, 1):
            add_box(bm_gold, (sx * (art_w * 0.5 + 0.002), frame_y - 0.0008, 0), (0.013, 0.0030, 0.020), rot_deg=(0, 45, 0), bevel_w=0.0005)
            add_box(bm_gold, (sx * (W * 0.5 + 0.0025), 0, 0), (0.009, T + 0.0025, 0.022), rot_deg=(0, 45, 0), bevel_w=0.0008)

    # Reverse (+Y) Ornate Gold Frame + Sacred Geometry Seal
    back_y = T * 0.5 + 0.0015
    add_box(bm_gold, (0, back_y,  art_h * 0.5 + 0.001), (art_w + 0.006, ft, fw), bevel_w=0.0005)
    add_box(bm_gold, (0, back_y, -art_h * 0.5 - 0.001), (art_w + 0.006, ft, fw), bevel_w=0.0005)
    add_box(bm_gold, (-art_w * 0.5 - 0.001, back_y, 0), (fw, ft, art_h + 0.006), bevel_w=0.0005)
    add_box(bm_gold, ( art_w * 0.5 + 0.001, back_y, 0), (fw, ft, art_h + 0.006), bevel_w=0.0005)

    for sx in (-1, 1):
        for sz in (-1, 1):
            add_box(bm_gold, (sx * (art_w * 0.5 - 0.008), back_y + 0.0008, sz * (art_h * 0.5 - 0.008)), (0.018, 0.0024, 0.018), rot_deg=(0, 45, 0), bevel_w=0.0005)

    if is_mythic:
        # Imperial Celestial Astrolabe Reverse Seal (concentric gold rings + 8-point sunburst star + center gem!)
        add_ring_torus(bm_gold, (0, back_y + 0.0012, 0), 0.072, 0.0026, maj_seg=48, min_seg=8)
        add_ring_torus(bm_gold, (0, back_y + 0.0014, 0), 0.052, 0.0018, maj_seg=48, min_seg=8)
        add_ring_torus(bm_gold, (0, back_y + 0.0016, 0), 0.026, 0.0020, maj_seg=36, min_seg=8)
        for ang in range(0, 360, 45):
            rad = math.radians(ang)
            add_box(bm_gold, (math.cos(rad) * 0.062, back_y + 0.0015, math.sin(rad) * 0.062), (0.042, 0.0022, 0.0038), rot_deg=(0, -ang, 0))
        for sz in (-0.112, 0.112):
            add_box(bm_gold, (0, back_y + 0.0012, sz), (0.026, 0.0024, 0.026), rot_deg=(0, 45, 0), bevel_w=0.0005)
        add_box(bm_gold, (0, back_y + 0.0008, 0), (0.0036, 0.0018, art_h - 0.024))
        add_box(bm_gold, (0, back_y + 0.0008, 0), (art_w - 0.024, 0.0018, 0.0036))
    else:
        # Standard Gogyo 5-Phase Sacred Seal (ring + 5-node elemental pentagram geometry + nested diamonds)
        add_ring_torus(bm_gold, (0, back_y + 0.0010, 0), 0.062, 0.0022, maj_seg=40, min_seg=8)
        for i in range(5):
            a0 = math.radians(90.0 + i * 72.0)
            a1 = math.radians(90.0 + ((i + 2) % 5) * 72.0)
            p0 = Vector((math.cos(a0) * 0.058, back_y + 0.0013, math.sin(a0) * 0.058))
            p1 = Vector((math.cos(a1) * 0.058, back_y + 0.0013, math.sin(a1) * 0.058))
            mid = (p0 + p1) * 0.5
            d = p1 - p0
            ang = math.degrees(math.atan2(d.z, d.x))
            add_box(bm_gold, (mid.x, mid.y, mid.z), (d.length, 0.0020, 0.0030), rot_deg=(0, -ang, 0))
            add_box(bm_gold, (p0.x, back_y + 0.0016, p0.z), (0.011, 0.0024, 0.011), rot_deg=(0, 45, 0), bevel_w=0.0004)
        for sz in (-0.104, 0.104):
            add_box(bm_gold, (0, back_y + 0.0010, sz), (0.022, 0.0022, 0.022), rot_deg=(0, 45, 0), bevel_w=0.0005)
        add_box(bm_gold, (0, back_y + 0.0006, 0), (0.0030, 0.0016, art_h - 0.028))
        add_box(bm_gold, (0, back_y + 0.0006, 0), (art_w - 0.028, 0.0016, 0.0030))

    ob_gold = make_mesh_obj(prefix + "_GoldTrim", bm_gold, mats["gold_mythic" if is_mythic else "gold_std"], parent=root)

    # 4. Reverse Lacquer Backing Panel
    bm_back = bmesh.new()
    add_box(bm_back, (0, T * 0.5 + 0.0006, 0), (art_w, 0.0014, art_h), bevel_w=0.0004)
    ob_back = make_mesh_obj(prefix + "_BackPanel", bm_back, mats["back_mythic" if is_mythic else "back_std"], smooth=False, parent=root)

    # 5. Glowing Elemental Accent Strips (unique color per spell! Mythic gets full 4-side aura + crown gems!)
    accent_mat = make_pbr_mat(prefix + "_AccentMat", accent_srgb, metallic=0.1, roughness=0.22, emission=accent_srgb, em_str=2.6 if is_mythic else 2.2)
    bm_acc = bmesh.new()
    add_box(bm_acc, (0, frame_y - 0.0005,  art_h * 0.5 - 0.0028), (art_w - 0.014, 0.0016, 0.0026))
    add_box(bm_acc, (0, frame_y - 0.0005, -art_h * 0.5 + 0.0028), (art_w - 0.014, 0.0016, 0.0026))
    if is_mythic:
        add_box(bm_acc, (-art_w * 0.5 + 0.0028, frame_y - 0.0005, 0), (0.0026, 0.0016, art_h - 0.014))
        add_box(bm_acc, ( art_w * 0.5 - 0.0028, frame_y - 0.0005, 0), (0.0026, 0.0016, art_h - 0.014))
        # Glowing crown & reverse center jewel inlays
        add_box(bm_acc, (0, frame_y - 0.0022,  art_h * 0.5 + 0.0025), (0.010, 0.0024, 0.010), rot_deg=(0, 45, 0))
        add_box(bm_acc, (0, frame_y - 0.0022, -art_h * 0.5 - 0.0025), (0.010, 0.0024, 0.010), rot_deg=(0, 45, 0))
        add_box(bm_acc, (0, back_y + 0.0024, 0), (0.016, 0.0024, 0.016), rot_deg=(0, 45, 0))
    ob_acc = make_mesh_obj(prefix + "_AccentStrip", bm_acc, accent_mat, smooth=False, parent=root)

    return root, [ob_body, ob_art, ob_gold, ob_back, ob_acc]


def make_shared_card_mats():
    return {
        "body_std":    make_pbr_mat("SpellCard_Parchment",  (234, 222, 196), metallic=0.02, roughness=0.56),
        "body_mythic": make_pbr_mat("SpellCard_Obsidian",   ( 28,  22,  38), metallic=0.35, roughness=0.26),
        "gold_std":    make_pbr_mat("SpellCard_GoldStd",    (226, 184,  86), metallic=0.90, roughness=0.22),
        "gold_mythic": make_pbr_mat("SpellCard_GoldMythic", (248, 206,  98), metallic=0.95, roughness=0.16, emission=(220, 170, 62), em_str=0.22),
        "back_std":    make_pbr_mat("SpellCard_BackStd",    ( 76,  12,  22), metallic=0.14, roughness=0.38),
        "back_mythic": make_pbr_mat("SpellCard_BackMythic", ( 34,  10,  52), metallic=0.22, roughness=0.30),
    }


def export_card_glb(out_path, tier, sample_png, accent_srgb):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = make_shared_card_mats()
    art = make_art_mat("SpellCard_DefaultArt", sample_png, em_boost=0.35)
    prefix = "SpellCard_Mythic" if tier == "mythic" else "SpellCard_Standard"
    root, parts = build_spell_card_3d(prefix, art, accent_srgb, tier, mats)
    for p in parts:
        p.parent = None
    bpy.data.objects.remove(root, do_unlink=True)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format='GLB',
        export_yup=True,
        export_materials='EXPORT',
        export_apply=True,
    )
    print(f"Exported 3D GLB ({tier:8s}) -> {os.path.basename(out_path)} ({os.path.getsize(out_path)} bytes)")


# ==============================================================================
# STAGE C: Render 3 High-Resolution 1920x1200 Blender EEVEE Review Sheets
# ==============================================================================
def add_3d_text(text_str, loc, size, mat, align='CENTER'):
    bpy.ops.object.text_add(location=loc, rotation=(math.radians(90), 0, 0))
    ob = bpy.context.active_object
    ob.data.body = text_str
    ob.data.size = size
    ob.data.align_x = align
    ob.data.align_y = 'CENTER'
    ob.data.extrude = 0.0018
    ob.data.materials.append(mat)
    return ob


def setup_review_stage(header_text, sub_header_text):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    set_eevee(sc, samples=40)

    w = bpy.data.worlds.new("ReviewWorld")
    sc.world = w
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.012, 0.009, 0.020, 1.0)
    bg.inputs["Strength"].default_value = 0.72

    mats = make_shared_card_mats()
    head_mat = make_pbr_mat("M_Head", (255, 214, 112), emission=(255, 214, 112), em_str=1.5)
    subh_mat = make_pbr_mat("M_SubH", (188, 194, 214), emission=(188, 194, 214), em_str=0.85)
    stage_mat = make_pbr_mat("M_Stage", (18, 13, 24), metallic=0.14, roughness=0.40)

    bm_st = bmesh.new()
    add_box(bm_st, (0, 0.36, 0.04), (3.8, 0.04, 2.5))
    make_mesh_obj("Backdrop", bm_st, stage_mat, smooth=False)

    add_3d_text(header_text,     (0, -0.02, 0.72), 0.042, head_mat)
    add_3d_text(sub_header_text, (0, -0.02, 0.655), 0.021, subh_mat)

    # Studio 3-point Shrine Lighting (off-axis raking angles so matte ink stays crisp & gold glints!)
    lights = [
        ("KeyLight",  ( 2.0, -1.5,  1.6), (1.00, 0.94, 0.86), 88.0, 1.3),
        ("FillLight", (-2.1, -1.4,  0.5), (0.76, 0.85, 1.00), 46.0, 1.5),
        ("RimLight",  ( 0.0,  1.0,  1.3), (0.98, 0.48, 0.88), 68.0, 1.3),
        ("LowGlow",   (-0.2, -1.3, -1.2), (1.00, 0.78, 0.48), 28.0, 1.0),
    ]
    for lname, lpos, lcol, lpow, lrad in lights:
        ld = bpy.data.lights.new(lname, type='AREA')
        ld.color = lcol
        ld.energy = lpow
        ld.size = lrad
        lo = bpy.data.objects.new(lname, ld)
        lo.location = Vector(lpos)
        lo.rotation_euler = (Vector((0, 0, 0.05)) - Vector(lpos)).to_track_quat('-Z', 'Y').to_euler()
        sc.collection.objects.link(lo)

    cd = bpy.data.cameras.new("ReviewCam")
    cd.lens = 58
    cam = bpy.data.objects.new("ReviewCam", cd)
    sc.collection.objects.link(cam)
    cam.location = Vector((0.0, -3.55, 0.06))
    cam.rotation_euler = (Vector((0.0, 0.0, 0.06)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.camera = cam

    sc.render.resolution_x = 1920
    sc.render.resolution_y = 1200
    sc.render.image_settings.file_format = 'PNG'
    return sc, mats, subh_mat


def render_grid_page(page_num, spell_slice, start_idx, out_path):
    header = f"THE LAST NOOBIAN  -  20 LIVE SPELL TALISMAN CARDS (PAGE {page_num} OF 2)"
    subh   = "BLENDER 3D SCULPTED STANDARD & MYTHIC CARDS  |  100% ROBLOX POLICY-SAFE REVIEW"
    sc, mats, sub_mat = setup_review_stage(header, subh)

    spacing_x = 0.365
    row_z = [0.34, -0.26]
    for idx, sp in enumerate(spell_slice):
        row = idx // 5
        col = idx % 5
        x = (col - 2) * spacing_x
        z = row_z[row]
        yaw = -6.0 if col < 2 else (6.0 if col > 2 else 0.0)
        am = make_art_mat("Art_" + sp["id"], sp["png"], em_boost=0.55)
        build_spell_card_3d(
            f"P{page_num}_{sp['id']}", am, sp["accent"], sp["tier"], mats,
            loc=(x, 0.0, z), rot_deg=(0, 0, yaw), scale=1.22,
        )
        acc_txt = make_pbr_mat("Txt_" + sp["id"], sp["accent"], emission=sp["accent"], em_str=1.35)
        tag = " [3D]" if sp["src"] is None else ""
        add_3d_text(f"{start_idx + idx}. {sp['title']}{tag}", (x, -0.02, z - 0.242), 0.024, acc_txt)
        add_3d_text(sp["sub"], (x, -0.02, z - 0.282), 0.0155, sub_mat)

    sc.render.filepath = out_path
    bpy.ops.render.render(write_still=True)
    print(f"Rendered Review Page {page_num} -> {out_path} ({os.path.getsize(out_path)} bytes)")


def render_hero_showcase(out_path):
    header = "3D SPELL CARD HERO SHOWCASE  -  STANDARD VS. MYTHIC FOIL & REVERSE SEALS"
    subh   = "LEFT: 7-CARD ELEMENTAL & FORBIDDEN FAN  |  RIGHT: BEVEL PROFILE & GOGYO / ASTROLABE BACKS"
    sc, mats, sub_mat = setup_review_stage(header, subh)
    title_mat = make_pbr_mat("M_Ttl", (250, 240, 218), emission=(250, 240, 218), em_str=1.25)

    # Left: Dramatic 7-Card Hero Fan showcasing all 6 elements + Forbidden Mythics (strict clean depth step, ZERO clipping!)
    fan_ids = ["Kitsunebi", "Kodama", "Kekkai", "Mizuchi", "Inazuma", "Amaterasu", "Tsukuyomi"]
    by_id = {sp["id"]: sp for sp in SPELLS}
    fan_cx, fan_cz = -0.34, 0.02
    for i, sid in enumerate(fan_ids):
        sp = by_id[sid]
        u = i - 3.0
        am = make_art_mat("FanArt_" + sid, sp["png"], em_boost=0.55)
        fx = fan_cx + u * 0.148
        fz = fan_cz - abs(u) * 0.024
        fy = 0.06 - i * 0.044  # strictly stepped toward camera so cards fan cleanly like real physical cards!
        ang_z = -u * 8.2
        build_spell_card_3d(
            f"Fan_{sid}", am, sp["accent"], sp["tier"], mats,
            loc=(fx, fy, fz), rot_deg=(-4, ang_z, 5), scale=1.34,
        )
    add_3d_text("3D IN-HAND SPELL DECK FAN (FIRE / WOOD / EARTH / WATER / METAL / MYTHIC)", (fan_cx, -0.05, -0.44), 0.022, title_mat)

    # Right Top: Standard vs. Mythic Front Filigree & Winged Crown Comparison
    sp_std = by_id["Kitsunebi"]
    sp_myt = by_id["Amaterasu"]
    am_std = make_art_mat("CmpStd", sp_std["png"], em_boost=0.55)
    am_myt = make_art_mat("CmpMyt", sp_myt["png"], em_boost=0.55)
    build_spell_card_3d("ShowStdFront", am_std, sp_std["accent"], "standard", mats, loc=(0.48, 0.0, 0.30), rot_deg=(0, 0, -24), scale=1.18)
    build_spell_card_3d("ShowMytFront", am_myt, sp_myt["accent"], "mythic",   mats, loc=(0.82, 0.0, 0.30), rot_deg=(0, 0,  22), scale=1.18)
    add_3d_text("STANDARD VS. MYTHIC 3D GOLD WINGS", (0.65, -0.04, 0.025), 0.019, title_mat)

    # Right Bottom: Both Reverse Seals (Standard Vermilion Gogyo Seal vs Mythic Obsidian Astrolabe Seal)
    sp_yom = by_id["YomiBaku"]
    am_yom = make_art_mat("CmpYom", sp_yom["png"], em_boost=0.55)
    build_spell_card_3d("ShowStdBack", am_std, sp_std["accent"], "standard", mats, loc=(0.48, 0.0, -0.25), rot_deg=(-4, -6, 158), scale=1.18)
    build_spell_card_3d("ShowMytBack", am_yom, sp_yom["accent"], "mythic",   mats, loc=(0.82, 0.0, -0.25), rot_deg=(-4,  6, 202), scale=1.18)
    add_3d_text("STANDARD GOGYO BACK  |  MYTHIC ASTROLABE BACK", (0.65, -0.04, -0.52), 0.0185, title_mat)

    sc.render.filepath = out_path
    bpy.ops.render.render(write_still=True)
    print(f"Rendered Hero Showcase -> {out_path} ({os.path.getsize(out_path)} bytes)")


def main():
    build_all_20_card_pngs()

    print("\n=== STAGE B: Exporting Universal 3D Card GLBs ===")
    export_card_glb(OUT_GLB_STD, "standard", SPELLS[0]["png"],  SPELLS[0]["accent"])
    export_card_glb(OUT_GLB_MYT, "mythic",   SPELLS[18]["png"], SPELLS[18]["accent"])

    print("\n=== STAGE C: Rendering High-Resolution Blender EEVEE Review Sheets ===")
    p1 = os.path.join(OUT_PREV_DIR, "Spell_Cards_Review_Page1.png")
    p2 = os.path.join(OUT_PREV_DIR, "Spell_Cards_Review_Page2.png")
    p3 = os.path.join(OUT_PREV_DIR, "Spell_Cards_Hero_Showcase.png")
    render_grid_page(1, SPELLS[0:10],  1,  p1)
    render_grid_page(2, SPELLS[10:20], 11, p2)
    render_hero_showcase(p3)

    manifest = {
        "glb_standard": OUT_GLB_STD,
        "glb_mythic": OUT_GLB_MYT,
        "review_sheets": [p1, p2, p3],
        "cards": [
            {
                "id": sp["id"],
                "title": sp["title"],
                "tier": sp["tier"],
                "accent": sp["accent"],
                "source_type": "illustrated_tarot" if sp["src"] is not None else "blender_3d_sculpted",
                "png": sp["png"],
            }
            for sp in SPELLS
        ],
    }
    with open(OUT_MANIFEST, "w", encoding="utf-8") as fh:
        json.dump(manifest, fh, indent=2)
    print(f"\nALL 20 SPELL CARDS + 2 GLBs + 3 REVIEW SHEETS COMPLETE -> {OUT_MANIFEST}")


if __name__ == "__main__":
    main()
