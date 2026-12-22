"""build_gacha_boxes_hq.py — Sculpt & Cycles 4-map PBR bake 3 Japanese Reliquary Loot Boxes for Roblox.

Outputs under Assets/GachaBoxes_HQ/:
  fbx/<Name>.fbx          (3 separate hinged MeshParts: BoxBase, BoxLid, BoxClasp)
  tex/<Name>_{color,normal,rough,metal}.png  (1024x1024 Cycles-baked 4-map PBR!)
  preview/<Name>.png      (viewport sanity renders)

Boxes:
  1. LB_ShimokawaReliquary  (Weathered Hinoki wood, antique brass corners, crimson kumihimo cord)
  2. LB_OnmyoGrimoire       (Indigo-black lacquer coffer, brushed silver-cyan Seiman star seal)
  3. LB_CursedOnmyo         (Imperial crimson-obsidian war chest, sculpted gold-iron oni clasp)

Zero emission / zero Neon — pure Cycles physically based materials!
Run:
  blender --background --python Tools\\build_gacha_boxes_hq.py
"""
import math
import os
import bpy
import bmesh
from mathutils import Vector, Matrix

OUT_ROOT = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\GachaBoxes_HQ"
FBX_DIR  = os.path.join(OUT_ROOT, "fbx")
TEX_DIR  = os.path.join(OUT_ROOT, "tex")
PREV_DIR = os.path.join(OUT_ROOT, "preview")
for d in (FBX_DIR, TEX_DIR, PREV_DIR):
    os.makedirs(d, exist_ok=True)

TEX_SIZE = 1024


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 16
    scene.cycles.use_denoising = False
    scene.cycles.bake_type = "DIFFUSE"


def make_pbr_mat(name, base_col, dark_col, rough=0.45, metal=0.0, noise_scale=12.0, bump_strength=0.18, grain_stretch=(1.0, 1.0, 1.0)):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = grain_stretch
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])

    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = noise_scale
    noise.inputs["Detail"].default_value = 8.0
    noise.inputs["Roughness"].default_value = 0.62
    nt.links.new(mp.outputs["Vector"], noise.inputs["Vector"])

    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs[6].default_value = (*dark_col, 1.0)
    mix.inputs[7].default_value = (*base_col, 1.0)
    nt.links.new(noise.outputs["Fac"], mix.inputs[0])
    nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])

    # Slight roughness variation
    rmap = nt.nodes.new("ShaderNodeMapRange")
    rmap.inputs["To Min"].default_value = max(0.06, rough - 0.12)
    rmap.inputs["To Max"].default_value = min(0.95, rough + 0.12)
    nt.links.new(noise.outputs["Fac"], rmap.inputs["Value"])
    nt.links.new(rmap.outputs["Result"], bsdf.inputs["Roughness"])

    bsdf.inputs["Metallic"].default_value = metal

    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = bump_strength
    bump.inputs["Distance"].default_value = 0.015
    nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def add_box(bm, size, center, mat_idx=0, bevel=0.025, segs=2):
    sx, sy, sz = size
    cx, cy, cz = center
    mat = Matrix.Translation((cx, cy, cz)) @ Matrix.Diagonal((sx, sy, sz, 1.0))
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    verts = ret["verts"]
    faces = list({f for v in verts for f in v.link_faces})
    for f in faces:
        f.material_index = mat_idx
    if bevel > 0:
        edges = list({e for f in faces for e in f.edges})
        bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=segs, affect="EDGES", clamp_overlap=True)


def add_cyl(bm, radius, depth, center, rot_euler=(0, 0, 0), segs=20, mat_idx=0):
    rot = Matrix.Identity(4)
    if rot_euler[0]: rot = rot @ Matrix.Rotation(rot_euler[0], 4, "X")
    if rot_euler[1]: rot = rot @ Matrix.Rotation(rot_euler[1], 4, "Y")
    if rot_euler[2]: rot = rot @ Matrix.Rotation(rot_euler[2], 4, "Z")
    m = Matrix.Translation(center) @ rot
    ret = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=radius, radius2=radius, depth=depth, matrix=m)
    for v in ret["verts"]:
        for f in v.link_faces:
            f.material_index = mat_idx


def create_mesh_obj(name, bm, mats):
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = True
    for m in mats:
        mesh.materials.append(m)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def build_reliquary(spec):
    reset_scene()
    name = spec["name"]
    W, D, H = 2.10, 1.42, 0.96   # base width X, depth Y, height Z (Blender Z-up)
    LID_H = 0.42

    m_body   = make_pbr_mat("Body",   spec["body"],   spec["body_dk"],   rough=spec["body_r"],   metal=spec["body_m"],   noise_scale=10.0, bump_strength=0.22, grain_stretch=(1.0, 5.5, 1.0))
    m_metal  = make_pbr_mat("Metal",  spec["metal"],  spec["metal_dk"],  rough=spec["metal_r"],  metal=0.92,             noise_scale=18.0, bump_strength=0.14)
    m_accent = make_pbr_mat("Accent", spec["accent"], spec["accent_dk"], rough=spec["accent_r"], metal=spec["accent_m"], noise_scale=14.0, bump_strength=0.16)
    m_velvet = make_pbr_mat("Velvet", spec["velvet"], spec["velvet_dk"], rough=0.88,             metal=0.0,              noise_scale=28.0, bump_strength=0.12)
    mats = [m_body, m_metal, m_accent, m_velvet]

    # ---------- 1. BOX BASE ----------
    bm = bmesh.new()
    # Outer walls (hollow interior cavity so opening the lid reveals velvet cushion!)
    wall_t = 0.14
    add_box(bm, (W, D, 0.16), (0, 0, 0.12), mat_idx=0, bevel=0.025)  # floor
    add_box(bm, (W, wall_t, H - 0.16), (0, -D*0.5 + wall_t*0.5, 0.16 + (H-0.16)*0.5), mat_idx=0, bevel=0.02)
    add_box(bm, (W, wall_t, H - 0.16), (0,  D*0.5 - wall_t*0.5, 0.16 + (H-0.16)*0.5), mat_idx=0, bevel=0.02)
    add_box(bm, (wall_t, D - wall_t*2, H - 0.16), (-W*0.5 + wall_t*0.5, 0, 0.16 + (H-0.16)*0.5), mat_idx=0, bevel=0.02)
    add_box(bm, (wall_t, D - wall_t*2, H - 0.16), ( W*0.5 - wall_t*0.5, 0, 0.16 + (H-0.16)*0.5), mat_idx=0, bevel=0.02)

    # Interior plush velvet pillow inside chest!
    add_box(bm, (W - 0.34, D - 0.34, 0.24), (0, 0, 0.34), mat_idx=3, bevel=0.06, segs=3)
    # Recessed decorative horizontal wood molding slats
    for sy in (-D*0.5 - 0.01, D*0.5 + 0.01):
        add_box(bm, (W + 0.08, 0.05, 0.11), (0, sy, 0.14), mat_idx=1, bevel=0.012)
        add_box(bm, (W + 0.08, 0.05, 0.09), (0, sy, H - 0.06), mat_idx=1, bevel=0.012)
    for sx in (-W*0.5 - 0.01, W*0.5 + 0.01):
        add_box(bm, (0.05, D + 0.08, 0.11), (sx, 0, 0.14), mat_idx=1, bevel=0.012)
        add_box(bm, (0.05, D + 0.08, 0.09), (sx, 0, H - 0.06), mat_idx=1, bevel=0.012)
        # Side carry ring handles
        add_cyl(bm, 0.14, 0.04, (sx + (0.05 if sx > 0 else -0.05), 0, H*0.54), rot_euler=(0, math.pi/2, 0), segs=18, mat_idx=1)

    # 4 corner metal armor brackets + carved feet + rivets
    for sx in (-1, 1):
        for sy in (-1, 1):
            add_box(bm, (0.24, 0.24, 0.14), (sx*(W*0.5 - 0.08), sy*(D*0.5 - 0.08), 0.04), mat_idx=1, bevel=0.02)
            add_box(bm, (0.14, 0.14, H - 0.06), (sx*(W*0.5 - 0.01), sy*(D*0.5 - 0.01), H*0.5), mat_idx=1, bevel=0.018)
            for rz in (0.26, 0.52, 0.78):
                add_cyl(bm, 0.025, 0.04, (sx*(W*0.5 - 0.04), sy*(D*0.5 + 0.03), rz), rot_euler=(math.pi/2, 0, 0), segs=10, mat_idx=1)

    # Accent vertical straps (Kumihimo cord / talisman band / iron ribs)
    for ox in (-0.54, 0.54):
        add_box(bm, (0.14, D + 0.09, H - 0.04), (ox, 0, H*0.5), mat_idx=2, bevel=0.018)

    # Rear barrel hinges
    for hx in (-0.62, 0.62):
        add_cyl(bm, 0.055, 0.28, (hx, D*0.5 + 0.04, H), rot_euler=(0, math.pi/2, 0), segs=14, mat_idx=1)

    obj_base = create_mesh_obj("BoxBase", bm, mats)

    # ---------- 2. BOX LID (Separate mesh, sits cleanly on top at Z = H) ----------
    bm_lid = bmesh.new()
    # Stepped Japanese pagoda-bevel coffer lid (multi-tier silhouette!)
    add_box(bm_lid, (W + 0.06, D + 0.06, 0.14), (0, 0, H + 0.07), mat_idx=0, bevel=0.025)
    add_box(bm_lid, (W - 0.08, D - 0.08, 0.16), (0, 0, H + 0.21), mat_idx=0, bevel=0.035, segs=3)
    add_box(bm_lid, (W - 0.34, D - 0.32, 0.12), (0, 0, H + 0.33), mat_idx=0, bevel=0.03, segs=3)
    # Metal rim framing & accent straps continuing over the lid
    add_box(bm_lid, (W + 0.10, D + 0.10, 0.055), (0, 0, H + 0.04), mat_idx=1, bevel=0.012)
    for ox in (-0.54, 0.54):
        add_box(bm_lid, (0.14, D + 0.09, 0.22), (ox, 0, H + 0.15), mat_idx=2, bevel=0.016)
        add_box(bm_lid, (0.14, D - 0.18, 0.14), (ox, 0, H + 0.33), mat_idx=2, bevel=0.016)

    # Top Center Medallion Crest (unique per box style!)
    style = spec["style"]
    if style == "shrine":
        # Raised brass Shimokawa kamon crest + crimson wax seal disc
        add_cyl(bm_lid, 0.30, 0.07, (0, 0, H + 0.40), segs=24, mat_idx=1)
        add_cyl(bm_lid, 0.20, 0.09, (0, 0, H + 0.41), segs=24, mat_idx=2)
        add_box(bm_lid, (0.28, 0.05, 0.09), (0, 0, H + 0.42), mat_idx=1, bevel=0.01)
        add_box(bm_lid, (0.05, 0.28, 0.09), (0, 0, H + 0.42), mat_idx=1, bevel=0.01)
    elif style == "grimoire":
        # Silver-cyan Onmyo Seiman pentagram star crest!
        add_cyl(bm_lid, 0.34, 0.06, (0, 0, H + 0.40), segs=28, mat_idx=1)
        for k in range(5):
            ang = math.radians(k * 72)
            # 5 star spokes
            ret = bmesh.ops.create_cube(
                bm_lid, size=1.0,
                matrix=Matrix.Translation((0, 0, H + 0.43)) @ Matrix.Rotation(ang, 4, "Z") @ Matrix.Diagonal((0.52, 0.055, 0.05, 1.0))
            )
            for v in ret["verts"]:
                for f in v.link_faces: f.material_index = 2
    else:
        # Cursed Shogunate war-chest: sculpted horned Oni crest + twin gold corner crests!
        add_box(bm_lid, (0.48, 0.38, 0.09), (0, 0, H + 0.41), mat_idx=1, bevel=0.025)
        add_box(bm_lid, (0.34, 0.26, 0.11), (0, 0, H + 0.43), mat_idx=2, bevel=0.02)
        for sx in (-0.18, 0.18):
            add_cyl(bm_lid, 0.055, 0.22, (sx, 0.12, H + 0.48), rot_euler=(math.rad(-25) if hasattr(math, "rad") else math.radians(-25), sx*1.1, 0), segs=12, mat_idx=1)

    obj_lid = create_mesh_obj("BoxLid", bm_lid, mats)

    # ---------- 3. BOX CLASP (Front lock plate + wax seal ofuda on -Y front face!) ----------
    bm_clasp = bmesh.new()
    fy = -D * 0.5 - 0.06
    add_box(bm_clasp, (0.42, 0.08, 0.34), (0, fy, H - 0.02), mat_idx=1, bevel=0.018)
    add_box(bm_clasp, (0.28, 0.10, 0.20), (0, fy - 0.02, H - 0.03), mat_idx=2, bevel=0.015)
    add_cyl(bm_clasp, 0.09, 0.06, (0, fy - 0.05, H - 0.04), rot_euler=(math.pi/2, 0, 0), segs=18, mat_idx=1)
    # Hanging ofuda seal strip
    add_box(bm_clasp, (0.18, 0.03, 0.32), (0, fy - 0.05, H - 0.30), mat_idx=2, bevel=0.006)
    obj_clasp = create_mesh_obj("BoxClasp", bm_clasp, mats)

    objs = [obj_base, obj_lid, obj_clasp]

    # ---------- 4. SHARED PACKED UV ATLAS ACROSS ALL 3 PARTS ----------
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obj_base
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")

    # ---------- 5. CYCLES 4-MAP PBR BAKE ----------
    def bake_channel(suffix, bake_type, colorspace):
        img = bpy.data.images.new(f"{name}_{suffix}", width=TEX_SIZE, height=TEX_SIZE, alpha=False)
        img.colorspace_settings.name = colorspace
        # Add unconnected active image node to every material
        img_nodes = []
        for m in mats:
            nt = m.node_tree
            tn = nt.nodes.new("ShaderNodeTexImage")
            tn.image = img
            nt.nodes.active = tn
            img_nodes.append((nt, tn))

        scene = bpy.context.scene
        scene.cycles.bake_type = bake_type
        if bake_type == "DIFFUSE":
            scene.render.bake.use_pass_direct = False
            scene.render.bake.use_pass_indirect = False
            scene.render.bake.use_pass_color = True
        scene.render.bake.margin = 8
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs: o.select_set(True)
        bpy.context.view_layer.objects.active = obj_base
        bpy.ops.object.bake(type=bake_type)

        out_path = os.path.join(TEX_DIR, f"{name}_{suffix}.png")
        img.filepath_raw = out_path
        img.file_format = "PNG"
        img.save()
        for nt, tn in img_nodes:
            nt.nodes.remove(tn)
        return out_path

    # Bake Base Color, Normal, Roughness, and Metalness (via Emission reroute for Metalness!)
    p_col  = bake_channel("color",  "DIFFUSE",   "sRGB")
    p_norm = bake_channel("normal", "NORMAL",    "Non-Color")
    p_rgh  = bake_channel("rough",  "ROUGHNESS", "Non-Color")

    # Reroute Metallic scalar -> Emission to bake crisp Metalness map
    saved_links = []
    for m in mats:
        nt = m.node_tree
        bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
        mval = bsdf.inputs["Metallic"].default_value
        em = nt.nodes.new("ShaderNodeEmission")
        em.inputs["Color"].default_value = (mval, mval, mval, 1.0)
        em.inputs["Strength"].default_value = 1.0
        for lk in list(out.inputs["Surface"].links):
            saved_links.append((nt, lk.from_socket, out.inputs["Surface"]))
            nt.links.remove(lk)
        nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    p_met = bake_channel("metal", "EMIT", "Non-Color")

    # Restore BSDF links & export FBX (scale 1.0 = ~2.1 studs wide in Roblox!)
    for nt, src, dst in saved_links:
        nt.links.new(src, dst)

    # Render quick preview PNG
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 20
    scene.render.resolution_x = 640
    scene.render.resolution_y = 480
    scene.render.filepath = os.path.join(PREV_DIR, f"{name}.png")
    world = bpy.data.worlds.new("W")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.04, 0.04, 0.06, 1.0)
        bg.inputs["Strength"].default_value = 0.8
    cam_d = bpy.data.cameras.new("Cam")
    cam_d.lens = 42
    cam = bpy.data.objects.new("Cam", cam_d)
    bpy.context.collection.objects.link(cam)
    cam.location = (2.8, -3.2, 2.2)
    cam.rotation_euler = (Vector((0, 0, 0.62)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    for lp, lc, le in [((3.0, -3.5, 4.0), (1.0, 0.94, 0.84), 260), ((-3.0, -2.0, 2.5), (0.75, 0.85, 1.0), 140)]:
        ld = bpy.data.lights.new("L", type="POINT")
        ld.color = lc; ld.energy = le
        lo = bpy.data.objects.new("L", ld)
        lo.location = lp
        bpy.context.collection.objects.link(lo)
    bpy.ops.render.render(write_still=True)

    # Export clean FBX containing ONLY BoxBase, BoxLid, BoxClasp
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    fbx_path = os.path.join(FBX_DIR, f"{name}.fbx")
    bpy.ops.export_scene.fbx(
        filepath=fbx_path,
        use_selection=True,
        global_scale=0.01, # Roblox FBX import scale convention (100x -> ~2.1 studs!)
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_ALL",
        bake_space_transform=True,
        object_types={"MESH"},
        use_mesh_modifiers=True,
        mesh_smooth_type="FACE",
        path_mode="AUTO",
    )
    print(f"BUILT {name}: fbx={os.path.getsize(fbx_path)}b | 4 PBR PNGs ready")


SPECS = [
    {
        "name": "LB_ShimokawaReliquary",
        "style": "shrine",
        "body": (0.24, 0.14, 0.08), "body_dk": (0.11, 0.06, 0.03), "body_r": 0.52, "body_m": 0.0,
        "metal": (0.76, 0.56, 0.22), "metal_dk": (0.38, 0.26, 0.10), "metal_r": 0.30,
        "accent": (0.62, 0.11, 0.10), "accent_dk": (0.32, 0.05, 0.05), "accent_r": 0.55, "accent_m": 0.0,
        "velvet": (0.42, 0.06, 0.08), "velvet_dk": (0.18, 0.02, 0.03),
    },
    {
        "name": "LB_OnmyoGrimoire",
        "style": "grimoire",
        "body": (0.08, 0.10, 0.18), "body_dk": (0.03, 0.04, 0.08), "body_r": 0.24, "body_m": 0.05,
        "metal": (0.70, 0.80, 0.88), "metal_dk": (0.34, 0.42, 0.52), "metal_r": 0.24,
        "accent": (0.22, 0.68, 0.86), "accent_dk": (0.08, 0.30, 0.46), "accent_r": 0.28, "accent_m": 0.65,
        "velvet": (0.08, 0.18, 0.34), "velvet_dk": (0.03, 0.07, 0.16),
    },
    {
        "name": "LB_CursedOnmyo",
        "style": "cursed",
        "body": (0.14, 0.04, 0.07), "body_dk": (0.05, 0.015, 0.025), "body_r": 0.22, "body_m": 0.08,
        "metal": (0.84, 0.64, 0.22), "metal_dk": (0.40, 0.26, 0.08), "metal_r": 0.22,
        "accent": (0.58, 0.14, 0.68), "accent_dk": (0.26, 0.05, 0.34), "accent_r": 0.26, "accent_m": 0.45,
        "velvet": (0.28, 0.05, 0.34), "velvet_dk": (0.12, 0.02, 0.16),
    },
]


def main():
    for sp in SPECS:
        build_reliquary(sp)
    print("ALL_3_GACHA_BOXES_DONE")


if __name__ == "__main__":
    main()
