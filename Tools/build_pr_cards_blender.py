"""
build_pr_cards_blender.py — Build 100% Roblox-Safe 3D Shrine Alchemy Talisman Cards
and render a high-resolution Blender EEVEE review sheet BEFORE any Studio/Open Cloud upload.

Outputs:
  1. Replaces old Assets/Shop/PR_Cards/*.png with 6 clean 512x768 PNG card textures:
       - PR_Card_FrostPrism.png
       - PR_Card_SpiritSight.png
       - PR_Card_SleightSwap.png
       - PR_Card_DoublePour.png
       - PR_Card_KeepersOffering.png
       - PR_Card_SacredWard.png
  2. Exports sculpted 3D card mesh: Assets/Shop/PR_TalismanCard_3D.glb
       - Separate clean UV-mapped front art mesh (PR_CardArtFace) so any card texture swaps cleanly
       - Beveled ivory-parchment body + antique gold filigree corners + crimson-gold reverse seal
  3. Renders 1920x1200 Blender Review Sheet:
       scratch/pr_previews/PR_Cards_Blender_Review.png
       (Top: 6 upright angled 3D cards + 1 reverse card; Bottom: dramatic 3D hero fan)

Run:
  "D:\\SteamLibrary\\steamapps\\common\\Blender\\blender.exe" --background --factory-startup --python Tools\\build_pr_cards_blender.py
"""

import bpy
import bmesh
import json
import math
import os
from mathutils import Vector, Euler

ART_DIR     = r"C:\Users\ACER\.gemini\antigravity\brain\dea537d0-9db0-44a6-bd99-0697bf83b5b3"
OUT_CARDS   = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Shop\PR_Cards"
OUT_GLB     = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Shop\PR_TalismanCard_3D.glb"
OUT_PREVIEW = r"C:\Users\ACER\.gemini\antigravity\brain\dea537d0-9db0-44a6-bd99-0697bf83b5b3\scratch\pr_previews\PR_Cards_Blender_Review.png"
OUT_MAN     = r"C:\Users\ACER\.gemini\antigravity\brain\dea537d0-9db0-44a6-bd99-0697bf83b5b3\scratch\pr_cards_manifest.json"

os.makedirs(OUT_CARDS, exist_ok=True)
os.makedirs(os.path.dirname(OUT_PREVIEW), exist_ok=True)

CARDS = [
    {
        "id": "FrostPrism",
        "key": "IcePick",
        "title": "FROST PRISM",
        "sub": "-3 SPIRIT OVERLOAD",
        "src": os.path.join(ART_DIR, "frost_crystal_lotus_tarot_1797338235828.jpg"),
        "png": os.path.join(OUT_CARDS, "PR_Card_FrostPrism.png"),
        "accent": (72, 238, 196),
    },
    {
        "id": "SpiritSight",
        "key": "SpiritSight",
        "title": "SPIRIT SIGHT",
        "sub": "REVEAL 1 CUP",
        "src": os.path.join(ART_DIR, "shrine_tarot_ofuda_potion_1797338136737.jpg"),
        "png": os.path.join(OUT_CARDS, "PR_Card_SpiritSight.png"),
        "accent": (255, 204, 82),
    },
    {
        "id": "SleightSwap",
        "key": "SleightSwap",
        "title": "SLEIGHT SWAP",
        "sub": "SWAP & SCRAMBLE",
        "src": os.path.join(ART_DIR, "shrine_alchemy_swap_tarot_1797338153095.jpg"),
        "png": os.path.join(OUT_CARDS, "PR_Card_SleightSwap.png"),
        "accent": (186, 110, 255),
    },
    {
        "id": "DoublePour",
        "key": "DoublePour",
        "title": "DOUBLE POUR",
        "sub": "2x CUP POTENCY",
        "src": os.path.join(ART_DIR, "shrine_alchemy_mana_vessel_1797338155711.jpg"),
        "png": os.path.join(OUT_CARDS, "PR_Card_DoublePour.png"),
        "accent": (255, 112, 72),
    },
    {
        "id": "KeepersOffering",
        "key": "KeepersToast",
        "title": "KEEPER'S OFFERING",
        "sub": "FORCE KEEPER SIP",
        "src": os.path.join(ART_DIR, "shrine_alchemy_tarot_uncorked_1797338619151.jpg"),
        "png": os.path.join(OUT_CARDS, "PR_Card_KeepersOffering.png"),
        "accent": (246, 108, 212),
    },
    {
        "id": "SacredWard",
        "key": "SacredSalt",
        "title": "SACRED WARD",
        "sub": "HALVE NEXT CUP",
        "src": os.path.join(ART_DIR, "sacred_salt_ward_tarot_1797414643849.jpg"),
        "png": os.path.join(OUT_CARDS, "PR_Card_SacredWard.png"),
        "accent": (106, 240, 168),
    },
]


def srgb_to_lin(rgb255):
    def f(c):
        c = c / 255.0
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (f(rgb255[0]), f(rgb255[1]), f(rgb255[2]))


def export_clean_pngs():
    # Remove any old unsafe PNGs first!
    for fname in os.listdir(OUT_CARDS):
        fpath = os.path.join(OUT_CARDS, fname)
        if os.path.isfile(fpath) and fname.lower().endswith((".png", ".jpg", ".jpeg")):
            os.remove(fpath)
            print(f"Removed old card file: {fname}")

    for c in CARDS:
        if not os.path.exists(c["src"]):
            raise FileNotFoundError(f"Missing safe card source: {c['src']}")
        img = bpy.data.images.load(c["src"])
        img.scale(512, 768)
        img.filepath_raw = c["png"]
        img.file_format = 'PNG'
        img.save()
        bpy.data.images.remove(img)
        print(f"Saved safe 512x768 PNG: {os.path.basename(c['png'])} ({os.path.getsize(c['png'])} bytes)")


def make_pbr_mat(name, srgb, metallic=0.0, roughness=0.45, emission=None, em_str=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    lin = srgb_to_lin(srgb)
    bsdf.inputs["Base Color"].default_value = (*lin, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None and "Emission Color" in bsdf.inputs:
        el = srgb_to_lin(emission)
        bsdf.inputs["Emission Color"].default_value = (*el, 1.0)
        bsdf.inputs["Emission Strength"].default_value = em_str
    return m


def make_art_mat(name, png_path, em_boost=0.35):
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
    bsdf.inputs["Roughness"].default_value = 0.62
    bsdf.inputs["Metallic"].default_value = 0.02
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.15
    return m


def add_box(bm, center, size, rot_euler=(0, 0, 0), bevel_w=0.0):
    mat = Matrix_from_trs(center, rot_euler, size)
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    if bevel_w > 0:
        verts = res["verts"]
        edges = list({e for v in verts for e in v.link_edges})
        bmesh.ops.bevel(bm, geom=edges, offset=bevel_w, segments=2, affect='EDGES', clamp_overlap=True)


def Matrix_from_trs(loc, rot_deg, scale):
    from mathutils import Matrix
    m = Matrix.Translation(Vector(loc))
    r = Euler([math.radians(a) for a in rot_deg], 'XYZ').to_matrix().to_4x4()
    s = Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0))
    return m @ r @ s


def build_uv_quad_obj(name, width, height, y_offset, mat, parent=None, flip_normal=False):
    """Build a razor-clean UV-mapped quad facing -Y (front) or +Y (back) with upright [0..1] UVs."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    hw, hh = width * 0.5, height * 0.5
    # Upright card: X = left(-hw)..right(+hw), Z = bottom(-hh)..top(+hh), front faces -Y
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
    me = bpy.data.meshes.new(name + "_mesh")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    ob.data.materials.append(mat)
    if parent:
        ob.parent = parent
    return ob


def build_single_card(prefix, art_mat, accent_srgb, parchment_mat, gold_mat, back_mat, loc=(0, 0, 0), rot_deg=(0, 0, 0), scale=1.0):
    """Build a complete multi-part sculpted 3D Shrine Talisman Card standing upright (front faces -Y)."""
    root = bpy.data.objects.new(prefix + "_Root", None)
    bpy.context.scene.collection.objects.link(root)
    root.location = Vector(loc)
    root.rotation_euler = Euler([math.radians(a) for a in rot_deg], 'XYZ')
    root.scale = (scale, scale, scale)

    W, H, T = 0.22, 0.33, 0.0085  # exact 2:3 upright tarot proportion

    # 1. Parchment Card Body (beveled slab)
    bm_body = bmesh.new()
    add_box(bm_body, (0, 0, 0), (W, T, H), bevel_w=0.0022)
    bmesh.ops.recalc_face_normals(bm_body, faces=bm_body.faces)
    me_body = bpy.data.meshes.new(prefix + "_Body_mesh")
    bm_body.to_mesh(me_body)
    bm_body.free()
    for p in me_body.polygons:
        p.use_smooth = True
    ob_body = bpy.data.objects.new(prefix + "_Body", me_body)
    bpy.context.scene.collection.objects.link(ob_body)
    ob_body.data.materials.append(parchment_mat)
    ob_body.parent = root

    # 2. Front Artwork Plane (clean [0..1] UV inset slightly proud of front -Y face)
    art_w, art_h = W - 0.022, H - 0.026
    ob_art = build_uv_quad_obj(prefix + "_ArtFace", art_w, art_h, -T * 0.5 - 0.0008, art_mat, parent=root)

    # 3. Sculpted Gold Trim Frame + 4 Ornate Corner Filigree Brackets + Reverse Shrine Diamond Seal
    bm_gold = bmesh.new()
    frame_y = -T * 0.5 - 0.0014
    fw = 0.0042
    ft = 0.0022
    # Thin outer border rails on front
    add_box(bm_gold, (0, frame_y,  art_h * 0.5 + 0.001), (art_w + 0.008, ft, fw), bevel_w=0.0005)
    add_box(bm_gold, (0, frame_y, -art_h * 0.5 - 0.001), (art_w + 0.008, ft, fw), bevel_w=0.0005)
    add_box(bm_gold, (-art_w * 0.5 - 0.001, frame_y, 0), (fw, ft, art_h + 0.008), bevel_w=0.0005)
    add_box(bm_gold, ( art_w * 0.5 + 0.001, frame_y, 0), (fw, ft, art_h + 0.008), bevel_w=0.0005)
    # 4 ornate corner L-filigree studs on front
    for sx in (-1, 1):
        for sz in (-1, 1):
            cx = sx * (art_w * 0.5 - 0.006)
            cz = sz * (art_h * 0.5 - 0.006)
            add_box(bm_gold, (cx, frame_y - 0.0006, cz), (0.018, 0.0026, 0.018), rot_euler=(0, 45, 0), bevel_w=0.0006)
    # Top & bottom center miniature shrine crest diamonds
    add_box(bm_gold, (0, frame_y - 0.0008,  art_h * 0.5 + 0.002), (0.016, 0.003, 0.016), rot_euler=(0, 45, 0), bevel_w=0.0006)
    add_box(bm_gold, (0, frame_y - 0.0008, -art_h * 0.5 - 0.002), (0.016, 0.003, 0.016), rot_euler=(0, 45, 0), bevel_w=0.0006)

    # Reverse (+Y) ornate gold frame + nested shrine diamonds!
    back_y = T * 0.5 + 0.0014
    add_box(bm_gold, (0, back_y,  art_h * 0.5 + 0.001), (art_w + 0.006, ft, fw), bevel_w=0.0005)
    add_box(bm_gold, (0, back_y, -art_h * 0.5 - 0.001), (art_w + 0.006, ft, fw), bevel_w=0.0005)
    add_box(bm_gold, (-art_w * 0.5 - 0.001, back_y, 0), (fw, ft, art_h + 0.006), bevel_w=0.0005)
    add_box(bm_gold, ( art_w * 0.5 + 0.001, back_y, 0), (fw, ft, art_h + 0.006), bevel_w=0.0005)
    # Reverse center nested shrine crest + corner gold diamonds & cross filigree
    for dsz, dy in [(0.095, 0.0005), (0.068, 0.0012), (0.036, 0.0018)]:
        add_box(bm_gold, (0, back_y + dy, 0), (dsz, 0.0022, dsz), rot_euler=(0, 45, 0), bevel_w=0.0005)
    for sz in (-0.098, 0.098):
        add_box(bm_gold, (0, back_y + 0.001, sz), (0.024, 0.0022, 0.024), rot_euler=(0, 45, 0), bevel_w=0.0005)
    for sx in (-1, 1):
        for sz in (-1, 1):
            add_box(bm_gold, (sx * (art_w * 0.5 - 0.008), back_y + 0.0008, sz * (art_h * 0.5 - 0.008)), (0.018, 0.0024, 0.018), rot_euler=(0, 45, 0), bevel_w=0.0005)
    add_box(bm_gold, (0, back_y + 0.0006, 0), (art_w - 0.026, 0.0016, 0.0032))
    add_box(bm_gold, (0, back_y + 0.0006, 0), (0.0032, 0.0016, art_h - 0.026))

    bmesh.ops.recalc_face_normals(bm_gold, faces=bm_gold.faces)
    me_gold = bpy.data.meshes.new(prefix + "_GoldTrim_mesh")
    bm_gold.to_mesh(me_gold)
    bm_gold.free()
    for p in me_gold.polygons:
        p.use_smooth = True
    ob_gold = bpy.data.objects.new(prefix + "_GoldTrim", me_gold)
    bpy.context.scene.collection.objects.link(ob_gold)
    ob_gold.data.materials.append(gold_mat)
    ob_gold.parent = root

    # 4. Reverse Crimson Lacquer Backing Panel
    bm_back = bmesh.new()
    add_box(bm_back, (0, T * 0.5 + 0.0006, 0), (art_w, 0.0014, art_h), bevel_w=0.0004)
    bmesh.ops.recalc_face_normals(bm_back, faces=bm_back.faces)
    me_back = bpy.data.meshes.new(prefix + "_BackPanel_mesh")
    bm_back.to_mesh(me_back)
    bm_back.free()
    ob_back = bpy.data.objects.new(prefix + "_BackPanel", me_back)
    bpy.context.scene.collection.objects.link(ob_back)
    ob_back.data.materials.append(back_mat)
    ob_back.parent = root

    # 5. Subtle Glowing Accent Rim Edge (unique color per card!)
    accent_mat = make_pbr_mat(prefix + "_AccentMat", accent_srgb, metallic=0.1, roughness=0.25, emission=accent_srgb, em_str=2.2)
    bm_acc = bmesh.new()
    add_box(bm_acc, (0, frame_y - 0.0004,  art_h * 0.5 - 0.003), (art_w - 0.012, 0.0014, 0.0024))
    add_box(bm_acc, (0, frame_y - 0.0004, -art_h * 0.5 + 0.003), (art_w - 0.012, 0.0014, 0.0024))
    bmesh.ops.recalc_face_normals(bm_acc, faces=bm_acc.faces)
    me_acc = bpy.data.meshes.new(prefix + "_AccentStrip_mesh")
    bm_acc.to_mesh(me_acc)
    bm_acc.free()
    ob_acc = bpy.data.objects.new(prefix + "_AccentStrip", me_acc)
    bpy.context.scene.collection.objects.link(ob_acc)
    ob_acc.data.materials.append(accent_mat)
    ob_acc.parent = root

    return root, [ob_body, ob_art, ob_gold, ob_back, ob_acc]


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


def export_single_card_glb():
    """Export one clean universal sculpted 3D card mesh (Assets/Shop/PR_TalismanCard_3D.glb)."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    parch = make_pbr_mat("PR_CardParchment", (236, 224, 198), metallic=0.02, roughness=0.58)
    gold  = make_pbr_mat("PR_CardGold",      (226, 184, 86),  metallic=0.90, roughness=0.22)
    back  = make_pbr_mat("PR_CardBackInk",   (72, 10, 20),    metallic=0.14, roughness=0.38)
    art0  = make_art_mat("PR_CardArtDefault", CARDS[0]["png"], em_boost=0.35)

    root, parts = build_single_card("PR_Card3D", art0, (242, 198, 92), parch, gold, back, loc=(0, 0, 0), rot_deg=(0, 0, 0), scale=1.0)
    # Unparent while preserving transforms so GLB exports flat clean MeshParts for Roblox!
    for p in parts:
        p.parent = None
    bpy.data.objects.remove(root, do_unlink=True)

    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format='GLB',
        export_yup=True,
        export_materials='EXPORT',
        export_apply=True,
    )
    print(f"Exported universal 3D card GLB -> {OUT_GLB} ({os.path.getsize(OUT_GLB)} bytes)")


def render_review_sheet():
    """Render a crisp 1920x1200 studio showcase of all 6 Blender 3D cards + reverse backing + hero 3D fan!"""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene

    # Choose EEVEE_NEXT / EEVEE
    for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE", "CYCLES"):
        try:
            sc.render.engine = eng
            break
        except TypeError:
            pass

    # Rich dark shrine studio environment
    w = bpy.data.worlds.new("ReviewWorld")
    sc.world = w
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.014, 0.010, 0.022, 1.0)
    bg.inputs["Strength"].default_value = 0.75

    parch = make_pbr_mat("M_Parch", (236, 224, 198), metallic=0.02, roughness=0.55)
    gold  = make_pbr_mat("M_Gold",  (232, 192, 96),  metallic=0.92, roughness=0.20)
    back  = make_pbr_mat("M_Back",  (72, 10, 20),    metallic=0.14, roughness=0.38)
    title_mat = make_pbr_mat("M_Title", (250, 240, 218), emission=(250, 240, 218), em_str=1.2)
    sub_mat   = make_pbr_mat("M_Sub",   (185, 192, 210), emission=(185, 192, 210), em_str=0.8)
    head_mat  = make_pbr_mat("M_Head",  (255, 214, 112), emission=(255, 214, 112), em_str=1.5)
    stage_mat = make_pbr_mat("M_Stage", (20, 14, 24), metallic=0.15, roughness=0.38)

    # Dark lacquer backdrop slab behind cards
    bm_st = bmesh.new()
    add_box(bm_st, (0, 0.28, 0.05), (3.4, 0.04, 2.2))
    me_st = bpy.data.meshes.new("Backdrop")
    bm_st.to_mesh(me_st); bm_st.free()
    ob_st = bpy.data.objects.new("Backdrop", me_st)
    sc.collection.objects.link(ob_st)
    ob_st.data.materials.append(stage_mat)

    # Header text at top
    add_3d_text("THE LAST NOOBIAN  -  BLENDER 3D SHRINE TALISMAN CARDS (ROBLOX-SAFE REVIEW)", (0, -0.02, 0.72), 0.048, head_mat)

    # Row 1 (Top): 6 Cards front-facing with slight 3D heroic yaw so bevel/gold filigree catches light!
    art_mats = []
    spacing = 0.305
    start_x = -spacing * 2.5
    for i, c in enumerate(CARDS):
        am = make_art_mat("Art_" + c["id"], c["png"], em_boost=0.55)
        art_mats.append(am)
        x = start_x + i * spacing
        z = 0.36
        yaw = -7 if i < 3 else 7
        build_single_card(f"Top_{c['id']}", am, c["accent"], parch, gold, back, loc=(x, 0.0, z), rot_deg=(0, 0, yaw), scale=1.08)
        # Labels cleanly underneath each card
        acc_txt = make_pbr_mat("Txt_" + c["id"], c["accent"], emission=c["accent"], em_str=1.35)
        add_3d_text(f"{i+1}. {c['title']}", (x, -0.02, 0.135), 0.023, acc_txt)
        add_3d_text(c["sub"], (x, -0.02, 0.095), 0.017, sub_mat)

    # Bottom Left: Hero 3D Fanned Hand (exact tabletop perspective with slight tilt!)
    fan_cx = -0.32
    fan_cz = -0.30
    for i, c in enumerate(CARDS):
        u = i - 2.5
        ang_z = -u * 9.5
        fx = fan_cx + u * 0.135
        fz = fan_cz - abs(u) * 0.018
        fy = -0.04 + i * 0.012  # layered depth so cards never Z-fight!
        build_single_card(
            f"Fan_{c['id']}", art_mats[i], c["accent"], parch, gold, back,
            loc=(fx, fy, fz), rot_deg=(-8, ang_z, 8), scale=1.05
        )
    add_3d_text("3D IN-HAND FAN PREVIEW (FRONT)", (fan_cx, -0.05, -0.54), 0.026, title_mat)

    # Bottom Right: Reverse Backing Showcase (angled 3D view of crimson-and-gold Shrine Seal back!)
    bx = 0.62
    bz = -0.29
    build_single_card(
        "BackShowcase", art_mats[0], (255, 204, 82), parch, gold, back,
        loc=(bx, -0.02, bz), rot_deg=(-6, -8, 162), scale=1.08
    )
    # Tilted edge-view companion card showing beveled 3D thickness
    build_single_card(
        "EdgeShowcase", art_mats[4], (246, 108, 212), parch, gold, back,
        loc=(bx + 0.25, 0.02, bz), rot_deg=(4, 10, -48), scale=1.04
    )
    add_3d_text("3D BACK SEAL & BEVEL PROFILE", (bx + 0.11, -0.05, -0.54), 0.026, title_mat)

    # Studio 3-point Shrine Lighting (raking off-axis angles so matte tarot ink stays deep obsidian black!)
    lights = [
        ("KeyLight",  ( 1.9, -1.5,  1.6), (1.00, 0.94, 0.86), 85.0, 1.2),
        ("FillLight", (-2.1, -1.4,  0.5), (0.76, 0.84, 1.00), 42.0, 1.5),
        ("RimLight",  ( 0.0,  0.9,  1.2), (0.98, 0.45, 0.88), 65.0, 1.2),
        ("LowGlow",   (-0.3, -1.3, -1.1), (1.00, 0.78, 0.45), 26.0, 1.0),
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

    # Orthographic-feel crisp telephoto camera
    cd = bpy.data.cameras.new("ReviewCam")
    cd.lens = 58
    cam = bpy.data.objects.new("ReviewCam", cd)
    sc.collection.objects.link(cam)
    cam.location = Vector((0.0, -3.55, 0.07))
    cam.rotation_euler = (Vector((0.0, 0.0, 0.07)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.camera = cam

    sc.render.resolution_x = 1920
    sc.render.resolution_y = 1200
    sc.render.image_settings.file_format = 'PNG'
    sc.render.filepath = OUT_PREVIEW
    bpy.ops.render.render(write_still=True)

    manifest = {
        "card_glb": OUT_GLB,
        "review_png": OUT_PREVIEW,
        "cards": [
            {"id": c["id"], "key": c["key"], "title": c["title"], "png": c["png"], "accent": c["accent"]}
            for c in CARDS
        ],
    }
    with open(OUT_MAN, "w", encoding="utf-8") as fh:
        json.dump(manifest, fh, indent=2)
    print(f"RENDERED BLENDER CARD REVIEW -> {OUT_PREVIEW} ({os.path.getsize(OUT_PREVIEW)} bytes)")


if __name__ == "__main__":
    export_clean_pngs()
    export_single_card_glb()
    render_review_sheet()
