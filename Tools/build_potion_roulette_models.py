"""
Build all 6 Blender 3D Model & VFX packs for The Last Noobian — Shrine Keeper Potion Roulette.
Exports .glb files straight into the approved Open Cloud upload directory (Assets\\Shop),
prints a JSON verification manifest, and renders EEVEE preview thumbnails for visual QA.

Run with:
  "D:\\SteamLibrary\\steamapps\\common\\Blender\\blender.exe" --background --python Tools\\build_potion_roulette_models.py
"""

import bpy
import bmesh
import math
import os
import json
from mathutils import Vector, Euler

OUT_DIR = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Shop"
PREVIEW_DIR = r"C:\Users\ACER\.gemini\antigravity\brain\dea537d0-9db0-44a6-bd99-0697bf83b5b3\scratch\pr_previews"
MANIFEST_PATH = r"C:\Users\ACER\.gemini\antigravity\brain\dea537d0-9db0-44a6-bd99-0697bf83b5b3\scratch\pr_manifest.json"

os.makedirs(OUT_DIR, exist_ok=True)
os.makedirs(PREVIEW_DIR, exist_ok=True)


def lin_to_srgb(c):
    if c <= 0.0031308:
        return 12.92 * c
    return 1.055 * (c ** (1.0 / 2.4)) - 0.055


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color, metallic=0.0, roughness=0.5, emission=None, emission_strength=0.0, alpha=1.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if "Alpha" in bsdf.inputs:
        bsdf.inputs["Alpha"].default_value = alpha
    if emission is not None:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
            bsdf.inputs["Emission Strength"].default_value = emission_strength
        elif "Emission" in bsdf.inputs:
            bsdf.inputs["Emission"].default_value = (*emission, 1.0)
    m.diffuse_color = (*color, alpha)
    return m


def smooth_obj(o):
    for p in o.data.polygons:
        p.use_smooth = True


def apply_all(o):
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    o.select_set(False)


def join_objects(objs, name):
    objs = [o for o in objs if o is not None]
    if not objs:
        return None
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    res = bpy.context.active_object
    res.name = name
    res.data.name = name + "_mesh"
    bpy.ops.object.select_all(action='DESELECT')
    return res


def add_box(name, loc, dim, mat, rot=(0, 0, 0), bevel=0.015, segs=2):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=[math.radians(a) for a in rot])
    o = bpy.context.active_object
    o.name = name
    o.scale = dim
    bpy.ops.object.transform_apply(scale=True)
    if bevel > 0:
        b = o.modifiers.new("Bevel", 'BEVEL')
        b.width = min(bevel, min(dim) * 0.35)
        b.segments = segs
        bpy.ops.object.modifier_apply(modifier=b.name)
    smooth_obj(o)
    o.data.materials.append(mat)
    return o


def add_cyl(name, loc, r1, r2, depth, mat, rot=(0, 0, 0), verts=28, bevel=0.0):
    bpy.ops.mesh.primitive_cone_add(
        vertices=verts, radius1=r1, radius2=r2, depth=depth,
        location=loc, rotation=[math.radians(a) for a in rot]
    )
    o = bpy.context.active_object
    o.name = name
    if bevel > 0:
        b = o.modifiers.new("Bevel", 'BEVEL')
        b.width = bevel
        b.segments = 2
        bpy.ops.object.modifier_apply(modifier=b.name)
    smooth_obj(o)
    o.data.materials.append(mat)
    return o


def add_sphere(name, loc, r, mat, scale=(1, 1, 1), rot=(0, 0, 0), segs=24, rings=16):
    bpy.ops.mesh.primitive_uv_sphere_add(
        segments=segs, ring_count=rings, radius=r,
        location=loc, rotation=[math.radians(a) for a in rot]
    )
    o = bpy.context.active_object
    o.name = name
    o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    smooth_obj(o)
    o.data.materials.append(mat)
    return o


def add_torus(name, loc, maj_r, min_r, mat, rot=(0, 0, 0), maj_seg=32, min_seg=12, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_torus_add(
        major_segments=maj_seg, minor_segments=min_seg,
        major_radius=maj_r, minor_radius=min_r,
        location=loc, rotation=[math.radians(a) for a in rot]
    )
    o = bpy.context.active_object
    o.name = name
    if scale != (1, 1, 1):
        o.scale = scale
        bpy.ops.object.transform_apply(scale=True)
    smooth_obj(o)
    o.data.materials.append(mat)
    return o


def add_lathe(name, profile_rz, loc, mat, segs=32, cap_bottom=True, cap_top=True):
    """Create a smooth lathe surface from list of (radius, z) points."""
    bm = bmesh.new()
    rings = []
    for r, z in profile_rz:
        ring = []
        for i in range(segs):
            ang = 2.0 * math.pi * i / segs
            v = bm.verts.new((r * math.cos(ang), r * math.sin(ang), z))
            ring.append(v)
        rings.append(ring)
    for k in range(len(rings) - 1):
        r0, r1 = rings[k], rings[k + 1]
        for i in range(segs):
            ni = (i + 1) % segs
            bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))
    if cap_bottom and profile_rz[0][0] > 1e-4:
        bm.faces.new(list(reversed(rings[0])))
    if cap_top and profile_rz[-1][0] > 1e-4:
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm.to_mesh(mesh)
    bm.free()
    o = bpy.data.objects.new(name, mesh)
    o.location = loc
    bpy.context.collection.objects.link(o)
    smooth_obj(o)
    o.data.materials.append(mat)
    return o


def collect_scene_stats():
    """Record world-space bounding box, per-mesh triangle counts, and material colors."""
    min_v = Vector((1e9, 1e9, 1e9))
    max_v = Vector((-1e9, -1e9, -1e9))
    meshes = []
    for o in bpy.context.scene.objects:
        if o.type != 'MESH':
            continue
        o.data.calc_loop_triangles()
        tris = len(o.data.loop_triangles)
        m_w = o.matrix_world
        o_min = Vector((1e9, 1e9, 1e9))
        o_max = Vector((-1e9, -1e9, -1e9))
        for v in o.data.vertices:
            wv = m_w @ v.co
            for i in range(3):
                min_v[i] = min(min_v[i], wv[i])
                max_v[i] = max(max_v[i], wv[i])
                o_min[i] = min(o_min[i], wv[i])
                o_max[i] = max(o_max[i], wv[i])
        mat_list = []
        for mat in o.data.materials:
            if not mat or not mat.use_nodes:
                continue
            bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
            if bsdf:
                bc = bsdf.inputs["Base Color"].default_value
                srgb = [round(lin_to_srgb(bc[0]) * 255), round(lin_to_srgb(bc[1]) * 255), round(lin_to_srgb(bc[2]) * 255)]
                em_str = bsdf.inputs["Emission Strength"].default_value if "Emission Strength" in bsdf.inputs else 0.0
                mat_list.append({
                    "name": mat.name,
                    "srgb": srgb,
                    "metallic": round(bsdf.inputs["Metallic"].default_value, 2),
                    "roughness": round(bsdf.inputs["Roughness"].default_value, 2),
                    "emission": round(em_str, 2),
                })
        meshes.append({
            "name": o.name,
            "tris": tris,
            "center": [round((o_min[i] + o_max[i]) * 0.5, 3) for i in range(3)],
            "size_m": [round(o_max[i] - o_min[i], 3) for i in range(3)],
            "materials": mat_list,
        })
    dims_m = [round(max_v[i] - min_v[i], 3) for i in range(3)]
    dims_studs = [round(d / 0.28, 2) for d in dims_m]
    return {
        "mesh_count": len(meshes),
        "total_tris": sum(m["tris"] for m in meshes),
        "size_m": dims_m,
        "expected_studs": dims_studs,
        "bounds_min": [round(min_v[i], 3) for i in range(3)],
        "bounds_max": [round(max_v[i], 3) for i in range(3)],
        "meshes": meshes,
    }


def render_preview(png_name, cam_offset_mult=2.2, elev_deg=24, azim_deg=-32):
    stats = collect_scene_stats()
    mn = Vector(stats["bounds_min"])
    mx = Vector(stats["bounds_max"])
    center = (mn + mx) * 0.5
    radius = max((mx - mn).length * 0.5, 0.25)

    # Setup EEVEE / Workbench preview render
    scene = bpy.context.scene
    for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE", "CYCLES"):
        try:
            scene.render.engine = eng
            break
        except TypeError:
            pass
    scene.render.resolution_x = 640
    scene.render.resolution_y = 480
    scene.render.filepath = os.path.join(PREVIEW_DIR, png_name)
    scene.render.image_settings.file_format = 'PNG'

    # Dark moody world background so emissive shrine colors pop
    world = bpy.data.worlds.new("PreviewWorld")
    scene.world = world
    world.use_nodes = True
    bg = next((n for n in world.node_tree.nodes if n.type == "BACKGROUND"), None)
    if bg:
        bg.inputs["Color"].default_value = (0.04, 0.03, 0.055, 1.0)
        bg.inputs["Strength"].default_value = 0.8

    # Temporary camera + 3-point lights
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 42
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    az = math.radians(azim_deg)
    el = math.radians(elev_deg)
    dist = radius * cam_offset_mult
    cam_pos = center + Vector((
        dist * math.cos(el) * math.sin(az),
        -dist * math.cos(el) * math.cos(az),
        dist * math.sin(el),
    ))
    cam_obj.location = cam_pos
    direction = center - cam_pos
    cam_obj.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()
    scene.camera = cam_obj

    lights = []
    for lname, lpos, lcol, lpow in [
        ("KeyL", center + Vector((radius * 1.5, -radius * 1.8, radius * 1.8)), (1.0, 0.88, 0.72), radius * radius * 90),
        ("RimL", center + Vector((-radius * 1.6, radius * 1.4, radius * 1.2)), (0.95, 0.35, 0.85), radius * radius * 75),
        ("FillL", center + Vector((-radius * 1.4, -radius * 1.4, radius * 0.4)), (0.55, 0.65, 1.0), radius * radius * 30),
    ]:
        ld = bpy.data.lights.new(lname, type='POINT')
        ld.color = lcol
        ld.energy = max(lpow, 12.0)
        lo = bpy.data.objects.new(lname, ld)
        lo.location = lpos
        bpy.context.collection.objects.link(lo)
        lights.append(lo)

    bpy.ops.render.render(write_still=True)

    # Clean up camera and lights before GLB export
    bpy.data.objects.remove(cam_obj, do_unlink=True)
    for lo in lights:
        bpy.data.objects.remove(lo, do_unlink=True)
    return stats


def export_glb(filename, asymmetric_note):
    stats = render_preview(filename.replace(".glb", ".png"))
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format='GLB',
        export_materials='EXPORT',
        export_yup=True,
        export_apply=True,
        export_cameras=False,
        export_lights=False,
    )
    stats["file"] = path
    stats["bytes"] = os.path.getsize(path)
    stats["asymmetric"] = asymmetric_note
    print(f"EXPORTED {filename}: {stats['mesh_count']} meshes, {stats['total_tris']} tris, {stats['bytes']} bytes, size_m={stats['size_m']}, expected_studs={stats['expected_studs']}")
    return stats


# ==============================================================================
# PACK 1: PR_TableStage.glb — Carved Shrine Bar Counter, Ritual Mat & Side Trays
# ==============================================================================
def build_table_stage():
    clear_scene()
    cedar_dark = make_mat("PR_DarkCedar", (0.065, 0.036, 0.024), metallic=0.05, roughness=0.45)
    cedar_warm = make_mat("PR_WarmWood", (0.14, 0.072, 0.042), metallic=0.04, roughness=0.48)
    lacquer_red = make_mat("PR_VermilionLacquer", (0.48, 0.055, 0.045), metallic=0.08, roughness=0.28)
    brass = make_mat("PR_AntiqueBrass", (0.72, 0.52, 0.20), metallic=0.88, roughness=0.28)
    mat_cloth = make_mat("PR_RitualCloth", (0.025, 0.020, 0.038), metallic=0.0, roughness=0.88)
    rune_glow = make_mat("PR_RuneSilver", (0.90, 0.84, 0.98), metallic=0.1, roughness=0.25, emission=(0.88, 0.72, 1.0), emission_strength=3.0)
    iron = make_mat("PR_WroughtIron", (0.08, 0.085, 0.10), metallic=0.78, roughness=0.42)
    book_red = make_mat("PR_GrimoireRed", (0.34, 0.045, 0.04), metallic=0.0, roughness=0.68)
    book_ink = make_mat("PR_GrimoireInk", (0.05, 0.06, 0.10), metallic=0.0, roughness=0.72)
    paper = make_mat("PR_AgedPaper", (0.68, 0.60, 0.44), metallic=0.0, roughness=0.85)

    # Countertop slab (Y-front is -Y towards player; top surface at Z = 0.86m)
    top_parts = [
        add_box("TopMain", (0, 0, 0.83), (2.40, 1.04, 0.06), cedar_warm, bevel=0.014, segs=3),
        add_box("TopLipF", (0, -0.52, 0.83), (2.44, 0.04, 0.072), cedar_dark, bevel=0.01, segs=2),
        add_box("TopLipB", (0, 0.52, 0.83), (2.44, 0.04, 0.072), cedar_dark, bevel=0.01, segs=2),
        add_box("TopLipL", (-1.21, 0, 0.83), (0.04, 1.06, 0.072), cedar_dark, bevel=0.01, segs=2),
        add_box("TopLipR", (1.21, 0, 0.83), (0.04, 1.06, 0.072), cedar_dark, bevel=0.01, segs=2),
    ]
    join_objects(top_parts, "PR_CounterTop")

    # Vermilion shrine trim & carved counter body
    body_parts = [
        add_box("BasePlinth", (0, 0, 0.05), (2.28, 0.90, 0.10), cedar_dark, bevel=0.012),
        add_box("CoreBody", (0, 0, 0.44), (2.18, 0.82, 0.72), cedar_dark, bevel=0.01),
        add_box("FrontFrameT", (0, -0.43, 0.75), (2.22, 0.04, 0.06), lacquer_red, bevel=0.008),
        add_box("FrontFrameB", (0, -0.43, 0.13), (2.22, 0.04, 0.06), lacquer_red, bevel=0.008),
    ]
    for i in range(9):
        x = -1.04 + i * 0.26
        body_parts.append(add_box(f"SlatF_{i}", (x, -0.425, 0.44), (0.045, 0.035, 0.58), cedar_warm, bevel=0.006))
        body_parts.append(add_box(f"SlatB_{i}", (x, 0.425, 0.44), (0.045, 0.035, 0.58), cedar_warm, bevel=0.006))
    for sx in (-1.10, 1.10):
        for sy in (-0.42, 0.42):
            body_parts.append(add_box(f"CornerPost_{sx}_{sy}", (sx, sy, 0.44), (0.09, 0.09, 0.76), lacquer_red, bevel=0.012))
            body_parts.append(add_box(f"Bracket_{sx}_{sy}", (sx * 1.01, sy * 1.01, 0.78), (0.105, 0.105, 0.04), brass, bevel=0.005))
            body_parts.append(add_box(f"FootCap_{sx}_{sy}", (sx * 1.01, sy * 1.01, 0.09), (0.105, 0.105, 0.04), brass, bevel=0.005))
    join_objects(body_parts, "PR_CounterBody")

    # Ritual mat cloth + 3 sculpted coaster magic circles (X = -0.34, 0.0, +0.34; top Z = 0.868)
    mat_parts = [
        add_box("MatBase", (0, -0.04, 0.864), (1.16, 0.42, 0.009), mat_cloth, bevel=0.003),
        add_box("MatBorderF", (0, -0.24, 0.870), (1.12, 0.012, 0.005), rune_glow, bevel=0.001),
        add_box("MatBorderB", (0, 0.16, 0.870), (1.12, 0.012, 0.005), rune_glow, bevel=0.001),
        add_box("MatBorderL", (-0.56, -0.04, 0.870), (0.012, 0.39, 0.005), rune_glow, bevel=0.001),
        add_box("MatBorderR", (0.56, -0.04, 0.870), (0.012, 0.39, 0.005), rune_glow, bevel=0.001),
    ]
    for cx in (-0.34, 0.0, 0.34):
        mat_parts.append(add_torus(f"CoasterOut_{cx}", (cx, -0.04, 0.870), 0.125, 0.005, rune_glow, maj_seg=32, min_seg=8))
        mat_parts.append(add_torus(f"CoasterIn_{cx}", (cx, -0.04, 0.870), 0.095, 0.0035, rune_glow, maj_seg=24, min_seg=8))
        # 6-point hexagram ticks
        for k in range(6):
            ang = k * 60
            rad = math.radians(ang)
            mat_parts.append(add_box(
                f"RuneTick_{cx}_{k}",
                (cx + math.cos(rad) * 0.11, -0.04 + math.sin(rad) * 0.11, 0.870),
                (0.022, 0.008, 0.004), rune_glow, rot=(0, 0, ang), bevel=0.001
            ))
    join_objects(mat_parts, "PR_RitualMat")

    # Side pedestal stands (left & right, matching Screenshot 1's dark tiered trays!)
    stand_parts = []
    for tag, sx, sy, h in [
        ("L_High", -0.96, 0.24, 0.34),
        ("L_Low", -1.04, -0.14, 0.12),
        ("R_Mid", 0.96, 0.08, 0.20),
    ]:
        stand_parts.append(add_cyl(f"StandFoot_{tag}", (sx, sy, 0.875), 0.095, 0.04, 0.03, iron, verts=20))
        stand_parts.append(add_cyl(f"StandStem_{tag}", (sx, sy, 0.875 + h * 0.5), 0.022, 0.018, h, iron, verts=16))
        stand_parts.append(add_cyl(f"StandTray_{tag}", (sx, sy, 0.875 + h), 0.15, 0.17, 0.024, iron, verts=28, bevel=0.005))
        stand_parts.append(add_torus(f"StandRim_{tag}", (sx, sy, 0.888 + h), 0.165, 0.008, brass, maj_seg=28, min_seg=8))
    # Flat serving dishes near front corners
    for tag, sx in [("PlateL", -0.82), ("PlateR", 0.78)]:
        stand_parts.append(add_cyl(tag, (sx, -0.22, 0.872), 0.11, 0.145, 0.018, iron, verts=24, bevel=0.004))
    join_objects(stand_parts, "PR_SideStands")

    # Stacked antique shrine grimoires on the LEFT (-X) side (asymmetric landmark!)
    book_parts = [
        add_box("Book1Cover", (-0.82, 0.08, 0.885), (0.28, 0.21, 0.048), book_red, rot=(0, 0, 14), bevel=0.006),
        add_box("Book1Pages", (-0.815, 0.08, 0.885), (0.265, 0.195, 0.038), paper, rot=(0, 0, 14), bevel=0.002),
        add_box("Book2Cover", (-0.80, 0.10, 0.930), (0.24, 0.18, 0.042), book_ink, rot=(0, 0, -9), bevel=0.006),
        add_box("Book2Pages", (-0.796, 0.10, 0.930), (0.225, 0.165, 0.032), paper, rot=(0, 0, -9), bevel=0.002),
        add_box("Book2Clasp", (-0.68, 0.08, 0.930), (0.018, 0.04, 0.045), brass, rot=(0, 0, -9), bevel=0.003),
    ]
    join_objects(book_parts, "PR_BookStack")

    return export_glb("PR_TableStage.glb", "Stacked grimoires sit on -X (left); carved slats face -Y (toward player)")


# ==============================================================================
# PACK 2: PR_BottleShelf.glb — Backlit Gothic-Shrine Elixir Bottle Wall
# ==============================================================================
def build_bottle_shelf():
    clear_scene()
    wood_dark = make_mat("PR_ShelfCedar", (0.045, 0.028, 0.024), metallic=0.04, roughness=0.52)
    lacquer = make_mat("PR_ShelfCrimson", (0.36, 0.04, 0.045), metallic=0.08, roughness=0.35)
    brass = make_mat("PR_ShelfBrass", (0.68, 0.48, 0.18), metallic=0.86, roughness=0.30)
    glow_bg = make_mat("PR_BacklightViolet", (0.92, 0.42, 0.86), metallic=0.0, roughness=0.25, emission=(0.95, 0.34, 0.82), emission_strength=4.2)
    bot_pink = make_mat("PR_BottleMagenta", (0.85, 0.18, 0.58), metallic=0.08, roughness=0.18, emission=(0.75, 0.15, 0.55), emission_strength=1.4)
    bot_violet = make_mat("PR_BottleAmethyst", (0.45, 0.16, 0.85), metallic=0.08, roughness=0.18, emission=(0.45, 0.15, 0.85), emission_strength=1.2)
    bot_amber = make_mat("PR_BottleAmber", (0.92, 0.46, 0.12), metallic=0.08, roughness=0.20, emission=(0.90, 0.38, 0.08), emission_strength=1.6)

    # Frame + gothic shrine arch + left/right bottle bays
    frame_parts = [
        add_box("ShelfBase", (0, 0, 0.45), (3.60, 0.48, 0.90), wood_dark, bevel=0.015),
        add_box("ShelfCrown", (0, -0.02, 2.52), (3.84, 0.56, 0.12), wood_dark, bevel=0.015),
        add_box("ToriiBeam", (0, -0.06, 2.66), (4.06, 0.18, 0.11), lacquer, bevel=0.014),
        add_box("ToriiCapL", (-2.00, -0.06, 2.71), (0.14, 0.20, 0.08), lacquer, rot=(0, -14, 0), bevel=0.01),
        add_box("ToriiCapR", (2.00, -0.06, 2.71), (0.14, 0.20, 0.08), lacquer, rot=(0, 14, 0), bevel=0.01),
    ]
    # Vertical pillars defining Left Bay, Center Keeper Arch, Right Bay
    for px in (-1.74, -0.78, 0.78, 1.74):
        frame_parts.append(add_box(f"Pillar_{px}", (px, -0.04, 1.68), (0.13, 0.44, 1.62), wood_dark, bevel=0.012))
        frame_parts.append(add_box(f"PillarTrim_{px}", (px, -0.25, 1.68), (0.06, 0.05, 1.56), lacquer, bevel=0.006))
        frame_parts.append(add_box(f"PillarBrass_{px}", (px, -0.25, 2.42), (0.15, 0.08, 0.06), brass, bevel=0.005))

    # Center shrine arch lattice crown (continuous curved gothic-shrine arch + subtle shoji mullions!)
    arch_segs = 18
    for k in range(arch_segs):
        a0 = math.radians(k * (180.0 / arch_segs))
        a1 = math.radians((k + 1) * (180.0 / arch_segs))
        am = (a0 + a1) * 0.5
        r_arch = 0.72
        ax = math.cos(am) * r_arch
        az = 1.72 + math.sin(am) * 0.72
        seg_len = r_arch * (a1 - a0) + 0.04
        frame_parts.append(add_box(
            f"ArchSeg_{k}", (ax, -0.02, az), (seg_len, 0.16, 0.095), lacquer,
            rot=(0, -math.degrees(am) + 90, 0), bevel=0.008
        ))
        frame_parts.append(add_box(
            f"ArchTrim_{k}", (math.cos(am) * 0.65, -0.05, 1.72 + math.sin(am) * 0.65),
            (seg_len * 0.95, 0.06, 0.03), brass,
            rot=(0, -math.degrees(am) + 90, 0), bevel=0.003
        ))
    # Subtle gothic lattice mullions behind the center Keeper arch (echoes Screenshot 3!)
    for cx in (-0.42, -0.14, 0.14, 0.42):
        frame_parts.append(add_box(f"CenterV_{cx}", (cx, 0.18, 1.68), (0.024, 0.03, 1.50), wood_dark, bevel=0.003))
    for cz in (1.28, 1.66, 2.04):
        frame_parts.append(add_box(f"CenterH_{cz}", (0.0, 0.18, cz), (1.42, 0.03, 0.026), wood_dark, bevel=0.003))

    # Horizontal shelves in Left (-1.74..-0.78) and Right (0.78..1.74) bays + subtle vertical bars
    shelf_zs = (0.94, 1.32, 1.70, 2.08)
    for side_x in (-1.26, 1.26):
        for sz in shelf_zs:
            frame_parts.append(add_box(f"Plank_{side_x}_{sz}", (side_x, 0.0, sz), (0.92, 0.36, 0.035), wood_dark, bevel=0.006))
        # Shoji / tavern window mullions on the back pane
        for bar_i in range(4):
            bx = side_x - 0.30 + bar_i * 0.20
            frame_parts.append(add_box(f"Mullion_{side_x}_{bar_i}", (bx, 0.16, 1.68), (0.025, 0.03, 1.56), wood_dark, bevel=0.003))
    # Asymmetric small hanging shrine lantern bracket on the LEFT pillar
    frame_parts.append(add_box("LeftArm", (-1.88, -0.18, 2.25), (0.28, 0.06, 0.06), lacquer, bevel=0.006))
    frame_parts.append(add_cyl("LeftLantern", (-1.98, -0.18, 2.04), 0.11, 0.11, 0.26, brass, verts=16, bevel=0.01))
    join_objects(frame_parts, "PR_ShelfFrame")

    # Glowing backlit shoji panels behind the shelves & center arch
    bg_parts = [
        add_box("BackGlowL", (-1.26, 0.20, 1.68), (0.86, 0.03, 1.50), glow_bg, bevel=0.0),
        add_box("BackGlowR", (1.26, 0.20, 1.68), (0.86, 0.03, 1.50), glow_bg, bevel=0.0),
        add_box("BackGlowC", (0.0, 0.22, 1.72), (1.38, 0.03, 1.48), glow_bg, bevel=0.0),
    ]
    join_objects(bg_parts, "PR_BackGlowPanel")

    # Assorted silhouette elixir bottles lining all 8 shelf slots
    pink_b, violet_b, amber_b = [], [], []
    profiles = [
        [(0.042, 0.0), (0.046, 0.14), (0.028, 0.19), (0.016, 0.22), (0.018, 0.29), (0.022, 0.30)],  # tall wine/elixir
        [(0.052, 0.0), (0.056, 0.09), (0.022, 0.16), (0.018, 0.23), (0.024, 0.24)],                 # stout gourd
        [(0.038, 0.0), (0.042, 0.17), (0.015, 0.21), (0.015, 0.26)],                                # slim apothecary
        [(0.048, 0.0), (0.058, 0.08), (0.044, 0.14), (0.018, 0.18), (0.020, 0.25)],                 # bulbous sake flask
    ]
    idx = 0
    for side_x in (-1.26, 1.26):
        for sz in shelf_zs:
            for slot in range(5):
                bx = side_x - 0.34 + slot * 0.17 + ((idx % 3) - 1) * 0.012
                by = -0.02 + ((idx % 2) * 0.05)
                prof = profiles[idx % len(profiles)]
                bucket = idx % 3
                mat = bot_pink if bucket == 0 else (bot_violet if bucket == 1 else bot_amber)
                b_obj = add_lathe(f"Bot_{idx}", prof, (bx, by, sz + 0.018), mat, segs=12)
                if bucket == 0:
                    pink_b.append(b_obj)
                elif bucket == 1:
                    violet_b.append(b_obj)
                else:
                    amber_b.append(b_obj)
                idx += 1
    join_objects(pink_b, "PR_ShelfBottles_Magenta")
    join_objects(violet_b, "PR_ShelfBottles_Violet")
    join_objects(amber_b, "PR_ShelfBottles_Amber")

    return export_glb("PR_BottleShelf.glb", "Lantern arm projects off -X (left); open shelf face looks toward -Y (player)")


# ==============================================================================
# PACK 3: PR_Scoreboard.glb — Tally Board + Horned Oni/Demon Skull + Meter Tubes
# ==============================================================================
def build_scoreboard():
    clear_scene()
    wood = make_mat("PR_BoardWood", (0.08, 0.045, 0.030), metallic=0.05, roughness=0.52)
    slate = make_mat("PR_BoardSlate", (0.025, 0.025, 0.030), metallic=0.02, roughness=0.75)
    brass = make_mat("PR_BoardBrass", (0.72, 0.54, 0.22), metallic=0.88, roughness=0.28)
    skull_mat = make_mat("PR_OniSkull", (0.16, 0.13, 0.15), metallic=0.12, roughness=0.58)
    horn_mat = make_mat("PR_OniHorn", (0.09, 0.07, 0.08), metallic=0.10, roughness=0.45)
    eye_glow = make_mat("PR_SkullEyes", (0.42, 1.0, 0.30), metallic=0.0, roughness=0.15, emission=(0.40, 1.0, 0.25), emission_strength=6.0)
    tube_l = make_mat("PR_TubeKeeper", (0.92, 0.20, 0.82), metallic=0.0, roughness=0.20, emission=(0.95, 0.18, 0.85), emission_strength=3.5)
    tube_r = make_mat("PR_TubePlayer", (0.18, 0.92, 0.36), metallic=0.0, roughness=0.20, emission=(0.15, 0.95, 0.32), emission_strength=3.5)

    # Frame + back easel stand (front slate faces -Y)
    frame_parts = [
        add_box("BoardBack", (0, 0.03, 0.44), (0.64, 0.05, 0.80), wood, bevel=0.01),
        add_box("BorderT", (0, -0.015, 0.82), (0.68, 0.07, 0.06), wood, bevel=0.01),
        add_box("BorderB", (0, -0.015, 0.06), (0.68, 0.07, 0.06), wood, bevel=0.01),
        add_box("BorderL", (-0.31, -0.015, 0.44), (0.06, 0.07, 0.78), wood, bevel=0.01),
        add_box("BorderR", (0.31, -0.015, 0.44), (0.06, 0.07, 0.78), wood, bevel=0.01),
        add_box("EaselStrut", (0, 0.20, 0.34), (0.10, 0.04, 0.72), wood, rot=(22, 0, 0), bevel=0.006),
        add_box("FootBar", (0, 0.02, 0.02), (0.72, 0.18, 0.04), wood, bevel=0.008),
    ]
    for cx in (-0.32, 0.32):
        for cz in (0.06, 0.82):
            frame_parts.append(add_box(f"Corner_{cx}_{cz}", (cx, -0.025, cz), (0.08, 0.08, 0.08), brass, bevel=0.006))
    # Tube end-caps
    for tx in (-0.38, 0.38):
        frame_parts.append(add_cyl(f"CapT_{tx}", (tx, -0.02, 0.76), 0.042, 0.036, 0.05, brass, verts=16))
        frame_parts.append(add_cyl(f"CapB_{tx}", (tx, -0.02, 0.12), 0.036, 0.042, 0.05, brass, verts=16))
    join_objects(frame_parts, "PR_BoardFrame")

    # Flat slate display surface (exact front plane for SurfaceGui!)
    slate_obj = add_box("PR_BoardFace", (0, -0.005, 0.44), (0.56, 0.016, 0.70), slate, bevel=0.0)
    slate_obj.data.name = "PR_BoardFace_mesh"

    # Glowing side meter tubes (separate meshes so client can scale/color them!)
    tl = add_cyl("PR_TubeKeeper", (-0.38, -0.02, 0.44), 0.026, 0.026, 0.60, tube_l, verts=18)
    tl.data.name = "PR_TubeKeeper_mesh"
    tr = add_cyl("PR_TubePlayer", (0.38, -0.02, 0.44), 0.026, 0.026, 0.60, tube_r, verts=18)
    tr.data.name = "PR_TubePlayer_mesh"

    # Sculpted Horned Demon/Fox Skull topper with glowing green eyes (echoes Screenshots 2 & 3!)
    skull_parts = [
        add_sphere("Cranium", (0, -0.02, 0.94), 0.115, skull_mat, scale=(1.05, 0.95, 0.92), segs=20, rings=14),
        add_box("Snout", (0, -0.13, 0.89), (0.11, 0.14, 0.09), skull_mat, rot=(14, 0, 0), bevel=0.022, segs=3),
        add_sphere("CheekL", (-0.085, -0.07, 0.89), 0.055, skull_mat, scale=(1.0, 1.1, 0.8), segs=14, rings=10),
        add_sphere("CheekR", (0.085, -0.07, 0.89), 0.055, skull_mat, scale=(1.0, 1.1, 0.8), segs=14, rings=10),
        # Curved twin horns
        add_cyl("HornL1", (-0.11, -0.01, 1.00), 0.036, 0.026, 0.12, horn_mat, rot=(10, -55, 18), verts=14),
        add_cyl("HornL2", (-0.19, -0.04, 1.05), 0.026, 0.008, 0.13, horn_mat, rot=(18, -22, 12), verts=14),
        add_cyl("HornR1", (0.11, -0.01, 1.00), 0.036, 0.026, 0.12, horn_mat, rot=(10, 55, -18), verts=14),
        add_cyl("HornR2", (0.19, -0.04, 1.05), 0.026, 0.008, 0.13, horn_mat, rot=(18, 22, -12), verts=14),
        # Subtle asymmetry: small broken tusk/charm on the right horn
        add_torus("HornRingR", (0.15, -0.02, 1.025), 0.032, 0.007, brass, rot=(10, 45, 0), maj_seg=16, min_seg=8),
    ]
    join_objects(skull_parts, "PR_SkullTopper")

    eye_parts = [
        add_sphere("EyeL", (-0.048, -0.115, 0.935), 0.022, eye_glow, scale=(1.2, 0.7, 0.85), segs=14, rings=10),
        add_sphere("EyeR", (0.048, -0.115, 0.935), 0.022, eye_glow, scale=(1.2, 0.7, 0.85), segs=14, rings=10),
    ]
    join_objects(eye_parts, "PR_SkullEyes")

    return export_glb("PR_Scoreboard.glb", "Slate face & skull snout look toward -Y; Keeper magenta tube on -X, Player green tube on +X")


# ==============================================================================
# PACK 4: PR_PotionGlass.glb — Faceted Shot Chalice with Separate Liquid & Foam
# ==============================================================================
def build_potion_glass():
    clear_scene()
    glass_mat = make_mat("PR_CrystalGlass", (0.94, 0.96, 1.0), metallic=0.05, roughness=0.08, alpha=0.35)
    liquid_mat = make_mat("PR_ElixirLiquid", (0.98, 0.34, 0.64), metallic=0.0, roughness=0.14, emission=(0.98, 0.30, 0.62), emission_strength=2.2)
    foam_mat = make_mat("PR_ElixirMeniscus", (1.0, 0.84, 0.92), metallic=0.0, roughness=0.18, emission=(1.0, 0.78, 0.90), emission_strength=1.8)
    gold_mat = make_mat("PR_GlassGoldBand", (0.86, 0.66, 0.24), metallic=0.92, roughness=0.22)

    # Outer faceted shot glass (16 facets for tactile anime/gothic glass glint)
    outer_prof = [
        (0.042, 0.000),
        (0.046, 0.006),
        (0.048, 0.032),  # thick crystal base
        (0.052, 0.080),
        (0.060, 0.148),
        (0.062, 0.156),  # lip outer
        (0.058, 0.158),  # lip crest
        (0.055, 0.150),  # lip inner
        (0.045, 0.038),  # inner wall down to thick bottom
        (0.038, 0.034),
    ]
    g = add_lathe("PR_GlassOuter", outer_prof, (0, 0, 0), glass_mat, segs=16, cap_bottom=True, cap_top=True)
    g.data.name = "PR_GlassOuter_mesh"

    # Separate inner glowing potion liquid body
    liq_prof = [
        (0.039, 0.037),
        (0.044, 0.042),
        (0.048, 0.084),
        (0.052, 0.126),
        (0.048, 0.129),
    ]
    lq = add_lathe("PR_LiquidCore", liq_prof, (0, 0, 0), liquid_mat, segs=20, cap_bottom=True, cap_top=True)
    lq.data.name = "PR_LiquidCore_mesh"

    # Top glowing frothy meniscus ring
    fm = add_torus("PR_LiquidFoam", (0, 0, 0.128), 0.044, 0.008, foam_mat, maj_seg=24, min_seg=10, scale=(1.0, 1.0, 0.45))
    fm.data.name = "PR_LiquidFoam_mesh"

    # Decorative shrine gold band + tiny seal stud at front (-Y)
    band_parts = [
        add_torus("BaseRing", (0, 0, 0.032), 0.0485, 0.0038, gold_mat, maj_seg=24, min_seg=8),
        add_sphere("FrontSeal", (0, -0.051, 0.032), 0.007, gold_mat, scale=(1.0, 0.6, 1.0), segs=12, rings=8),
    ]
    join_objects(band_parts, "PR_GlassRuneBand")

    return export_glb("PR_PotionGlass.glb", "Front gold seal stud faces -Y; liquid & foam are nested inside glass")


# ==============================================================================
# PACK 5: PR_TableProps.glb — Shrine Bell, Gavel, Spiritum Bottle, Lighter, Plushie, Card
# ==============================================================================
def build_table_props():
    clear_scene()
    bell_rose = make_mat("PR_BellBronze", (0.78, 0.56, 0.64), metallic=0.78, roughness=0.28)
    gold = make_mat("PR_PropGold", (0.85, 0.64, 0.22), metallic=0.90, roughness=0.24)
    gavel_wood = make_mat("PR_GavelMahogany", (0.42, 0.10, 0.11), metallic=0.05, roughness=0.38)
    crimson_glow = make_mat("PR_SpiritumCrimson", (0.95, 0.06, 0.24), metallic=0.05, roughness=0.14, emission=(0.98, 0.05, 0.22), emission_strength=4.5)
    dark_glass = make_mat("PR_SpiritumGlass", (0.14, 0.02, 0.06), metallic=0.10, roughness=0.12)
    lighter_brass = make_mat("PR_LighterCopper", (0.58, 0.34, 0.24), metallic=0.82, roughness=0.34)
    plush_hair = make_mat("PR_PlushPink", (0.92, 0.56, 0.68), metallic=0.0, roughness=0.78)
    plush_skin = make_mat("PR_PlushSkin", (0.96, 0.84, 0.78), metallic=0.0, roughness=0.75)
    plush_dress = make_mat("PR_PlushDress", (0.14, 0.13, 0.18), metallic=0.0, roughness=0.80)
    plush_eye = make_mat("PR_PlushEye", (0.12, 0.05, 0.10), metallic=0.0, roughness=0.35)
    card_paper = make_mat("PR_CardParchment", (0.88, 0.82, 0.70), metallic=0.0, roughness=0.72)
    card_ink = make_mat("PR_CardCrimson", (0.68, 0.06, 0.08), metallic=0.0, roughness=0.55)

    # 1. Shrine Handbell (placed at X = 0.0)
    bell_prof = [
        (0.085, 0.00), (0.074, 0.025), (0.056, 0.075), (0.044, 0.13),
        (0.020, 0.165), (0.015, 0.21), (0.024, 0.25), (0.012, 0.275),
    ]
    bell_parts = [
        add_lathe("BellBody", bell_prof, (0.0, 0.0, 0.0), bell_rose, segs=24),
        add_torus("BellLip", (0.0, 0.0, 0.008), 0.085, 0.006, gold, maj_seg=24, min_seg=8),
        add_sphere("BellFinial", (0.0, 0.0, 0.285), 0.016, gold, segs=14, rings=10),
    ]
    join_objects(bell_parts, "PR_ShrineBell")

    # 2. Judge Gavel (placed at X = 0.38)
    gavel_parts = [
        add_cyl("GavelHead", (0.38, 0.0, 0.07), 0.055, 0.055, 0.19, gavel_wood, rot=(0, 90, 0), verts=22, bevel=0.008),
        add_torus("GavelBandL", (0.31, 0.0, 0.07), 0.056, 0.008, gold, rot=(0, 90, 0), maj_seg=20, min_seg=8),
        add_torus("GavelBandR", (0.45, 0.0, 0.07), 0.056, 0.008, gold, rot=(0, 90, 0), maj_seg=20, min_seg=8),
        add_cyl("GavelHandle", (0.38, -0.14, 0.07), 0.017, 0.022, 0.26, gavel_wood, rot=(90, 0, 0), verts=16, bevel=0.004),
        add_sphere("GavelPommel", (0.38, -0.275, 0.07), 0.024, gold, segs=14, rings=10),
    ]
    join_objects(gavel_parts, "PR_JudgeGavel")

    # 3. Spiritum Forbidden Decanter (Level 9 Bottle, placed at X = 0.78)
    spir_prof = [
        (0.072, 0.0), (0.088, 0.06), (0.095, 0.14), (0.076, 0.22),
        (0.032, 0.26), (0.028, 0.34), (0.038, 0.355),
    ]
    spir_parts = [
        add_lathe("SpiritBody", spir_prof, (0.78, 0.0, 0.0), dark_glass, segs=10),  # 10 facets = crystal decanter
        add_sphere("SpiritCore", (0.78, 0.0, 0.13), 0.074, crimson_glow, scale=(1.0, 1.0, 1.1), segs=16, rings=12),
        add_torus("SpiritCollar", (0.78, 0.0, 0.265), 0.036, 0.008, gold, maj_seg=18, min_seg=8),
        add_sphere("SpiritStopper", (0.78, 0.0, 0.385), 0.034, crimson_glow, scale=(0.9, 0.9, 1.3), segs=14, rings=10),
        add_box("SpiritLabel", (0.78, -0.090, 0.14), (0.075, 0.012, 0.10), card_paper, bevel=0.003),
    ]
    join_objects(spir_parts, "PR_SpiritumBottle")

    # 4. Brass Occult Spirit Lighter (placed at X = -0.38)
    lighter_parts = [
        add_box("LighterBody", (-0.38, 0.0, 0.055), (0.09, 0.038, 0.11), lighter_brass, bevel=0.007, segs=2),
        add_box("LighterLid", (-0.38, 0.0, 0.135), (0.09, 0.038, 0.044), lighter_brass, bevel=0.007, segs=2),
        add_box("LighterHinge", (-0.333, 0.0, 0.112), (0.014, 0.022, 0.028), gold, bevel=0.003),
        add_sphere("FlameCrest", (-0.38, -0.020, 0.055), 0.022, crimson_glow, scale=(0.8, 0.35, 1.35), segs=12, rings=8),
    ]
    join_objects(lighter_parts, "PR_SpiritLighter")

    # 5. Chibi Shrine Keeper Plushie (placed at X = -0.78, facing -Y!)
    plush_parts = [
        # Seated body & shrine skirt
        add_cyl("PlushDress", (-0.78, 0.0, 0.075), 0.088, 0.052, 0.14, plush_dress, verts=20, bevel=0.01),
        add_box("PlushCollar", (-0.78, -0.042, 0.125), (0.065, 0.03, 0.035), card_paper, bevel=0.005),
        add_sphere("PlushBow", (-0.78, -0.062, 0.118), 0.018, card_ink, scale=(1.4, 0.6, 0.9), segs=12, rings=8),
        # Cute stubby legs & arms
        add_sphere("PlushLegL", (-0.825, -0.07, 0.035), 0.032, plush_dress, scale=(0.85, 1.35, 0.85), segs=12, rings=8),
        add_sphere("PlushLegR", (-0.735, -0.07, 0.035), 0.032, plush_dress, scale=(0.85, 1.35, 0.85), segs=12, rings=8),
        add_sphere("PlushArmL", (-0.855, -0.01, 0.105), 0.028, plush_dress, scale=(0.85, 0.85, 1.3), rot=(0, 32, 0), segs=12, rings=8),
        add_sphere("PlushArmR", (-0.705, -0.01, 0.105), 0.028, plush_dress, scale=(0.85, 0.85, 1.3), rot=(0, -32, 0), segs=12, rings=8),
        # Big chibi head + face + eyes
        add_sphere("PlushHead", (-0.78, 0.0, 0.22), 0.095, plush_skin, scale=(1.06, 0.98, 0.96), segs=22, rings=16),
        add_sphere("PlushHairCap", (-0.78, 0.012, 0.232), 0.102, plush_hair, scale=(1.08, 1.02, 0.98), segs=20, rings=14),
        # Twin floppy bunny/ribbon ears (cute Keeper mascot silhouette)
        add_sphere("PlushEarL", (-0.895, 0.0, 0.195), 0.042, plush_hair, scale=(0.7, 0.6, 2.0), rot=(0, 22, 0), segs=14, rings=10),
        add_sphere("PlushEarR", (-0.665, 0.0, 0.195), 0.042, plush_hair, scale=(0.7, 0.6, 2.0), rot=(0, -22, 0), segs=14, rings=10),
        add_sphere("PlushEyeL", (-0.818, -0.086, 0.215), 0.016, plush_eye, scale=(0.9, 0.5, 1.15), segs=12, rings=8),
        add_sphere("PlushEyeR", (-0.742, -0.086, 0.215), 0.016, plush_eye, scale=(0.9, 0.5, 1.15), segs=12, rings=8),
        add_sphere("PlushBlushL", (-0.838, -0.078, 0.196), 0.012, plush_hair, scale=(1.2, 0.4, 0.7), segs=10, rings=8),
        add_sphere("PlushBlushR", (-0.722, -0.078, 0.196), 0.012, plush_hair, scale=(1.2, 0.4, 0.7), segs=10, rings=8),
    ]
    join_objects(plush_parts, "PR_KeeperPlushie")

    # 6. Physical 3D Talisman / Trick Card (placed at X = -1.16)
    card_parts = [
        add_box("CardBase", (-1.16, 0.0, 0.008), (0.14, 0.21, 0.010), card_paper, bevel=0.003),
        add_box("CardFace", (-1.16, 0.0, 0.014), (0.115, 0.18, 0.004), card_ink, bevel=0.001),
        add_box("CardSeal", (-1.16, 0.0, 0.017), (0.042, 0.042, 0.004), gold, rot=(0, 0, 45), bevel=0.002),
    ]
    join_objects(card_parts, "PR_TalismanCard")

    # 7. Stylized Gloved First-Person Hand (placed at X = 1.24 — grips potion glass!)
    glove_mat = make_mat("PR_GloveIvory", (0.78, 0.75, 0.80), metallic=0.0, roughness=0.68)
    cuff_mat = make_mat("PR_GloveCuff", (0.08, 0.07, 0.10), metallic=0.05, roughness=0.72)
    hand_parts = [
        add_cyl("HandWrist", (1.24, -0.11, 0.05), 0.044, 0.048, 0.11, cuff_mat, rot=(84, 0, 0), verts=18, bevel=0.006),
        add_torus("HandCuffTrim", (1.24, -0.06, 0.055), 0.046, 0.006, gold, rot=(84, 0, 0), maj_seg=18, min_seg=8),
        add_box("HandPalm", (1.24, 0.01, 0.06), (0.095, 0.105, 0.036), glove_mat, rot=(8, 0, 0), bevel=0.014, segs=3),
    ]
    # 4 curled grasping fingers + opposing thumb
    for fi, (fx, flen, frot) in enumerate([
        (-0.034, 0.078, -28),
        (-0.012, 0.088, -32),
        (0.012,  0.084, -30),
        (0.035,  0.068, -26),
    ]):
        hand_parts.append(add_cyl(f"FingerA_{fi}", (1.24 + fx, 0.078, 0.078), 0.011, 0.010, flen * 0.65, glove_mat, rot=(65, 0, 0), verts=12, bevel=0.003))
        hand_parts.append(add_cyl(f"FingerB_{fi}", (1.24 + fx, 0.105, 0.105), 0.010, 0.008, flen * 0.55, glove_mat, rot=(115 + frot * 0.2, 0, 0), verts=12, bevel=0.003))
    hand_parts.append(add_cyl("ThumbA", (1.182, 0.038, 0.078), 0.013, 0.011, 0.058, glove_mat, rot=(58, 0, 38), verts=12, bevel=0.003))
    hand_parts.append(add_cyl("ThumbB", (1.168, 0.072, 0.098), 0.011, 0.009, 0.042, glove_mat, rot=(95, 0, 22), verts=12, bevel=0.003))
    join_objects(hand_parts, "PR_PlayerHand")

    return export_glb("PR_TableProps.glb", "7 distinct props along X (-1.16 Card to +1.24 PlayerHand); front details face -Y")


# ==============================================================================
# PACK 6: PR_VFXMeshes.glb — Sculpted 3D VFX Meshes for Roblox FX
# ==============================================================================
def build_vfx_meshes():
    clear_scene()
    vfx_violet = make_mat("PR_VFXViolet", (0.86, 0.26, 1.0), metallic=0.0, roughness=0.15, emission=(0.88, 0.22, 1.0), emission_strength=4.5)
    vfx_crimson = make_mat("PR_VFXCrimson", (1.0, 0.12, 0.30), metallic=0.0, roughness=0.15, emission=(1.0, 0.10, 0.28), emission_strength=5.0)
    vfx_gold = make_mat("PR_VFXGold", (1.0, 0.78, 0.25), metallic=0.2, roughness=0.20, emission=(1.0, 0.75, 0.20), emission_strength=4.0)
    vfx_cyan = make_mat("PR_VFXCyan", (0.28, 0.94, 1.0), metallic=0.0, roughness=0.15, emission=(0.24, 0.92, 1.0), emission_strength=4.2)

    # 1. Ritual Coaster Magic Halo (X = 0.0)
    ring_parts = [
        add_torus("RingOuter", (0.0, 0.0, 0.02), 0.24, 0.010, vfx_gold, maj_seg=36, min_seg=8),
        add_torus("RingInner", (0.0, 0.0, 0.02), 0.17, 0.007, vfx_gold, maj_seg=28, min_seg=8),
    ]
    for k in range(8):
        ang = k * 45
        rad = math.radians(ang)
        ring_parts.append(add_cyl(
            f"Spike_{k}",
            (math.cos(rad) * 0.275, math.sin(rad) * 0.275, 0.02),
            0.024, 0.002, 0.065, vfx_gold,
            rot=(0, 90, ang), verts=4
        ))
    join_objects(ring_parts, "PR_VFX_CoasterRing")

    # 2. Helical Rising Elixir Vortex (X = 0.75)
    bm = bmesh.new()
    for strand in range(3):
        phase = strand * (2.0 * math.pi / 3.0)
        steps = 28
        prev_ring = None
        for s in range(steps + 1):
            t = s / steps
            ang = phase + t * math.pi * 2.8
            rad = 0.09 + 0.12 * t
            z = t * 0.48
            ribbon_w = 0.026 * math.sin(math.pi * t) + 0.005
            cx, cy = 0.75 + math.cos(ang) * rad, math.sin(ang) * rad
            nx, ny = math.cos(ang), math.sin(ang)
            v0 = bm.verts.new((cx - nx * 0.005, cy - ny * 0.005, z - ribbon_w))
            v1 = bm.verts.new((cx + nx * 0.005, cy + ny * 0.005, z + ribbon_w))
            v2 = bm.verts.new((cx + nx * 0.018, cy + ny * 0.018, z))
            cur_ring = (v0, v1, v2)
            if prev_ring:
                for i in range(3):
                    ni = (i + 1) % 3
                    bm.faces.new((prev_ring[i], prev_ring[ni], cur_ring[ni], cur_ring[i]))
            prev_ring = cur_ring
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    m_vortex = bpy.data.meshes.new("PR_VFX_LiquidVortex_mesh")
    bm.to_mesh(m_vortex)
    bm.free()
    o_vortex = bpy.data.objects.new("PR_VFX_LiquidVortex", m_vortex)
    bpy.context.collection.objects.link(o_vortex)
    smooth_obj(o_vortex)
    o_vortex.data.materials.append(vfx_violet)

    # 3. Liquid Splash Burst Crown (X = -0.75)
    splash_parts = [add_torus("SplashBase", (-0.75, 0.0, 0.04), 0.14, 0.018, vfx_cyan, maj_seg=24, min_seg=8)]
    for k in range(10):
        ang = k * 36
        rad = math.radians(ang)
        h = 0.16 if k % 2 == 0 else 0.11
        r_out = 0.18 if k % 2 == 0 else 0.15
        splash_parts.append(add_cyl(
            f"SplashJet_{k}",
            (-0.75 + math.cos(rad) * r_out, math.sin(rad) * r_out, 0.04 + h * 0.5),
            0.022, 0.004, h, vfx_cyan,
            rot=(math.sin(rad) * -28, math.cos(rad) * 28, 0), verts=8
        ))
        splash_parts.append(add_sphere(
            f"SplashDrop_{k}",
            (-0.75 + math.cos(rad) * (r_out + 0.05), math.sin(rad) * (r_out + 0.05), 0.07 + h),
            0.016, vfx_cyan, segs=10, rings=8
        ))
    join_objects(splash_parts, "PR_VFX_SplashCrown")

    # 4. Keeper Unhinged / Curse Halo Ring (X = 1.65, upright facing -Y!)
    halo_parts = [
        add_torus("HaloMain", (1.65, 0.0, 0.36), 0.32, 0.016, vfx_crimson, rot=(90, 0, 0), maj_seg=36, min_seg=8),
        add_torus("HaloInner", (1.65, 0.0, 0.36), 0.25, 0.008, vfx_crimson, rot=(90, 0, 0), maj_seg=32, min_seg=8),
    ]
    for k in range(12):
        ang = k * 30
        rad = math.radians(ang)
        sz = 0.11 if k % 2 == 0 else 0.06
        halo_parts.append(add_cyl(
            f"HaloRay_{k}",
            (1.65 + math.cos(rad) * (0.35 + sz * 0.4), 0.0, 0.36 + math.sin(rad) * (0.35 + sz * 0.4)),
            0.022, 0.002, sz, vfx_crimson,
            rot=(0, 90 - ang, 0), verts=4
        ))
    join_objects(halo_parts, "PR_VFX_CurseHalo")

    return export_glb("PR_VFXMeshes.glb", "4 VFX meshes laid out along X (-0.75 Splash, 0.0 CoasterRing, +0.75 Vortex, +1.65 upright CurseHalo)")


def main():
    manifest = {}
    manifest["PR_TableStage"] = build_table_stage()
    manifest["PR_BottleShelf"] = build_bottle_shelf()
    manifest["PR_Scoreboard"] = build_scoreboard()
    manifest["PR_PotionGlass"] = build_potion_glass()
    manifest["PR_TableProps"] = build_table_props()
    manifest["PR_VFXMeshes"] = build_vfx_meshes()

    with open(MANIFEST_PATH, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2)
    print(f"ALL_DONE manifest saved to {MANIFEST_PATH}")


if __name__ == "__main__":
    main()
