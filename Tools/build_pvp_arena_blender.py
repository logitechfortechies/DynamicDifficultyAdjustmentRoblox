"""
build_pvp_arena_blender.py
--------------------------
Sculpts 3 custom high-craft Shrine Duel Grounds props in Blender 5.3 for
The Last Noobian Lobby PvP Arena (100% original geometry, policy-safe):
  1. PvP_DuelTorii_3D.glb     - Ornate vermilion & gold Shrine Duel Archway
                                with granite bases, curved kasagi eaves,
                                bronze crest plaque, shimenawa rope & shide.
  2. PvP_WarGong_3D.glb       - Carved charred-cedar War Gong stand with
                                hammered bronze acoustic gong & mallet rack.
  3. PvP_BrazierPillar_3D.glb - Tiered granite shrine pillar topped with a
                                hammered-iron firebowl & glowing ember core.

Exports GLBs to Assets/Props/ and renders an EEVEE Next 3-prop QA sheet to
scratch/PvP_Arena_Props_Preview.png.
"""

import os
import math
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

ROOT = r"C:\Users\ACER\Documents\TheLastNoobian"
OUT_DIR = os.path.join(ROOT, "Assets", "Props")
PREVIEW_PATH = r"C:\Users\ACER\.gemini\antigravity\brain\dea537d0-9db0-44a6-bd99-0697bf83b5b3\scratch\PvP_Arena_Props_Preview.png"
os.makedirs(OUT_DIR, exist_ok=True)
os.makedirs(os.path.dirname(PREVIEW_PATH), exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color, metallic=0.0, roughness=0.5, emission=None, emission_strength=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return m


def make_materials():
    return {
        "vermilion": make_mat("Torii_Vermilion", (0.58, 0.085, 0.06), metallic=0.04, roughness=0.38),
        "slate":     make_mat("Roof_Slate",      (0.085, 0.088, 0.10), metallic=0.08, roughness=0.55),
        "granite":   make_mat("Shrine_Granite",  (0.24, 0.23, 0.21),  metallic=0.0,  roughness=0.82),
        "darkstone": make_mat("Dark_Basalt",     (0.13, 0.13, 0.14),  metallic=0.05, roughness=0.76),
        "cedar":     make_mat("Charred_Cedar",   (0.14, 0.09, 0.065), metallic=0.0,  roughness=0.68),
        "gold":      make_mat("Antique_Gold",    (0.84, 0.65, 0.24),  metallic=0.88, roughness=0.28),
        "bronze":    make_mat("Hammered_Bronze", (0.56, 0.39, 0.18),  metallic=0.82, roughness=0.36),
        "iron":      make_mat("Forged_Iron",     (0.11, 0.11, 0.12),  metallic=0.78, roughness=0.46),
        "rope":      make_mat("Hemp_Rope",       (0.62, 0.52, 0.34),  metallic=0.0,  roughness=0.88),
        "crimson":   make_mat("Silk_Cord",       (0.55, 0.07, 0.09),  metallic=0.0,  roughness=0.62),
        "shide":     make_mat("Paper_Shide",     (0.92, 0.89, 0.82),  metallic=0.0,  roughness=0.72),
        "ember":     make_mat("Ember_Core",      (1.0, 0.38, 0.08),   metallic=0.0,  roughness=0.40,
                              emission=(1.0, 0.35, 0.06), emission_strength=4.5),
    }


def add_mesh_obj(name, bm, mat, collection, smooth=False):
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    obj.data.materials.append(mat)
    if smooth:
        for p in obj.data.polygons:
            p.use_smooth = True
    return obj


def bm_box(bm, center, size, rot=None):
    m = Matrix.Translation(Vector(center))
    if rot:
        m = m @ Euler(rot, 'XYZ').to_matrix().to_4x4()
    m = m @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    bmesh.ops.create_cube(bm, size=1.0, matrix=m)


def bm_frustum(bm, center, r_bot, r_top, height, segs=12, rot=None):
    m = Matrix.Translation(Vector(center))
    if rot:
        m = m @ Euler(rot, 'XYZ').to_matrix().to_4x4()
    bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=segs,
        radius1=r_bot, radius2=r_top, depth=height, matrix=m
    )


def bm_curved_beam(bm, half_span, z_base, y_depth, h_center, h_tip, lift_tip, steps=16, flare_x=0.0):
    """Creates a sweeping Japanese Torii roof beam (kasagi/shimaki) with upturned eaves."""
    rings = []
    for i in range(steps + 1):
        t = (i / steps) * 2.0 - 1.0  # -1 .. +1
        at = abs(t)
        x = t * half_span
        # Quadratic curve upward toward wingtips
        curve = (at ** 2.3) * lift_tip
        h = h_center + (h_tip - h_center) * (at ** 1.6)
        yd = y_depth * (1.0 + 0.14 * (at ** 2))
        x_top = x + (flare_x * t * (at ** 1.5))
        # Cross-section: slightly trapezoidal (wider at top)
        pts = [
            Vector((x, -yd * 0.44, z_base + curve)),
            Vector((x,  yd * 0.44, z_base + curve)),
            Vector((x_top,  yd * 0.56, z_base + curve + h)),
            Vector((x_top, -yd * 0.56, z_base + curve + h)),
        ]
        rings.append([bm.verts.new(p) for p in pts])

    for i in range(steps):
        r0, r1 = rings[i], rings[i + 1]
        for k in range(4):
            kn = (k + 1) % 4
            bm.faces.new((r0[k], r1[k], r1[kn], r0[kn]))
    bm.faces.new((rings[0][3], rings[0][2], rings[0][1], rings[0][0]))
    bm.faces.new((rings[-1][0], rings[-1][1], rings[-1][2], rings[-1][3]))


def bm_tube_along(bm, pts, radii, segs=10):
    rings = []
    n = len(pts)
    for i, p in enumerate(pts):
        if i == 0:
            tang = (pts[1] - pts[0]).normalized()
        elif i == n - 1:
            tang = (pts[-1] - pts[-2]).normalized()
        else:
            tang = (pts[i + 1] - pts[i - 1]).normalized()
        up = Vector((0, 0, 1)) if abs(tang.z) < 0.92 else Vector((0, 1, 0))
        side = tang.cross(up).normalized()
        normal = side.cross(tang).normalized()
        r = radii[i]
        ring = []
        for s in range(segs):
            ang = 2.0 * math.pi * s / segs
            # Subtle twist ridge for braided rope
            tw = 1.0 + 0.08 * math.sin(ang * 3.0 + i * 1.1)
            v = p + (side * math.cos(ang) + normal * math.sin(ang)) * (r * tw)
            ring.append(bm.verts.new(v))
        rings.append(ring)
    for i in range(n - 1):
        r0, r1 = rings[i], rings[i + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            bm.faces.new((r0[s], r1[s], r1[sn], r0[sn]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])


# =========================================================================
# 1. PvP_DuelTorii_3D  (~14m wide x 12.2m tall, 1 Blender unit = 1 Roblox stud)
# =========================================================================
def build_duel_torii(mats):
    col = bpy.data.collections.new("PvP_DuelTorii_3D")
    bpy.context.scene.collection.children.link(col)

    pillar_x = 4.6
    # Curved shimaki at x=±4.35 has curve = (4.35/6.55)^2.3 * 1.05 ≈ 0.41 -> z ≈ 10.06
    pillar_h = 10.22

    # 1) Carved dark granite plinth bases (kamebara) + stepping stones
    bm_stone = bmesh.new()
    for sx in (-1, 1):
        px = sx * pillar_x
        bm_frustum(bm_stone, (px, 0, 0.35), 1.18, 1.08, 0.70, segs=8)
        bm_frustum(bm_stone, (px, 0, 1.05), 0.96, 0.80, 0.72, segs=8)
        bm_frustum(bm_stone, (px, 0, 1.55), 0.76, 0.68, 0.30, segs=12)
        # Side buttress curb stones
        bm_box(bm_stone, (px, -1.25, 0.28), (1.2, 0.7, 0.56))
        bm_box(bm_stone, (px,  1.25, 0.28), (1.2, 0.7, 0.56))
    add_mesh_obj("Torii_GraniteBases", bm_stone, mats["granite"], col, smooth=False)

    # 2) Vermilion main pillars + nuki tie-beam + shimaki under-beam + strut
    bm_red_smooth = bmesh.new()
    for sx in (-1, 1):
        px = sx * pillar_x
        # Slight inward lean (korobi) for authentic shrine silhouette
        lean = -sx * math.radians(2.2)
        bm_frustum(bm_red_smooth, (px - sx * 0.16, 0, 1.65 + (pillar_h - 1.65) * 0.5),
                   0.62, 0.50, pillar_h - 1.55, segs=16, rot=(0, lean, 0))
        # Daiwa neck ring seated solidly right under the curved shimaki beam
        bm_frustum(bm_red_smooth, (px - sx * 0.35, 0, 9.95), 0.62, 0.68, 0.42, segs=16)
    add_mesh_obj("Torii_VermilionPillars", bm_red_smooth, mats["vermilion"], col, smooth=True)

    bm_red_flat = bmesh.new()
    # Lower horizontal tie beam (nuki) extending cleanly past pillars
    bm_box(bm_red_flat, (0, 0, 7.85), (12.4, 0.44, 0.74))
    # Under-lintel vermilion shimaki
    bm_curved_beam(bm_red_flat, half_span=6.55, z_base=9.65, y_depth=0.92,
                   h_center=0.58, h_tip=0.72, lift_tip=1.05, steps=18, flare_x=0.22)
    # Central vertical strut (gakuzuka) between nuki and shimaki
    bm_box(bm_red_flat, (0, 0, 8.82), (0.64, 0.50, 1.60))
    add_mesh_obj("Torii_VermilionBeams", bm_red_flat, mats["vermilion"], col, smooth=False)

    # 3) Dark slate upper curved roof cap (kasagi) + wedged mortise keys (kusabi)
    bm_slate = bmesh.new()
    bm_curved_beam(bm_slate, half_span=7.15, z_base=10.22, y_depth=1.42,
                   h_center=0.68, h_tip=0.96, lift_tip=1.35, steps=20, flare_x=0.35)
    # Ridge crown along top of kasagi
    bm_curved_beam(bm_slate, half_span=7.05, z_base=10.88, y_depth=0.56,
                   h_center=0.32, h_tip=0.40, lift_tip=1.38, steps=20, flare_x=0.32)
    # Mortise wedges on nuki where it pierces the pillars
    for sx in (-1, 1):
        px = sx * (pillar_x - 0.25)
        bm_box(bm_slate, (px, 0, 8.28), (1.55, 0.58, 0.20))
        bm_box(bm_slate, (px, 0, 7.42), (1.55, 0.58, 0.20))
    # Plaque backing frame
    bm_box(bm_slate, (0, 0, 8.85), (2.25, 0.62, 1.55))
    add_mesh_obj("Torii_SlateRoof", bm_slate, mats["slate"], col, smooth=False)

    # 4) Antique Gold trim: pillar collars, beam end-caps, crest plaque frame & twin emblem
    bm_gold = bmesh.new()
    for sx in (-1, 1):
        px = sx * pillar_x
        bm_frustum(bm_gold, (px - sx * 0.04, 0, 1.78), 0.67, 0.65, 0.16, segs=16)
        bm_frustum(bm_gold, (px - sx * 0.35, 0, 9.78), 0.67, 0.67, 0.14, segs=16)
        # Nuki beam gold end-caps
        bm_box(bm_gold, (sx * 6.24, 0, 7.85), (0.16, 0.50, 0.80))
    # Ornate center plaque gold frame & sunburst crest emblem (front & back)
    for sy in (-1, 1):
        py = sy * 0.34
        bm_box(bm_gold, (0, py, 9.56), (2.36, 0.10, 0.14))
        bm_box(bm_gold, (0, py, 8.14), (2.36, 0.10, 0.14))
        bm_box(bm_gold, (-1.12, py, 8.85), (0.14, 0.10, 1.52))
        bm_box(bm_gold, ( 1.12, py, 8.85), (0.14, 0.10, 1.52))
        # Sculpted stylized Shrine Crest (concentric ring + 4 cardinal diamond rays)
        bm_frustum(bm_gold, (0, py + sy * 0.04, 8.85), 0.44, 0.44, 0.08, segs=16, rot=(math.pi / 2, 0, 0))
        for k in range(4):
            ang = k * math.pi / 2 + math.pi / 4
            rx = math.cos(ang) * 0.56
            rz = math.sin(ang) * 0.42
            bm_box(bm_gold, (rx, py + sy * 0.04, 8.85 + rz), (0.22, 0.08, 0.22), rot=(0, ang, 0))
    add_mesh_obj("Torii_GoldCrest", bm_gold, mats["gold"], col, smooth=True)

    # 5) Braided Shimenawa ceremonial rope draped below nuki beam
    bm_rope = bmesh.new()
    pts, rads = [], []
    segs_rope = 18
    for i in range(segs_rope + 1):
        t = (i / segs_rope) * 2.0 - 1.0  # -1 .. 1
        x = t * 4.25
        sag = (1.0 - t * t) * 0.92
        z = 7.42 - sag
        r = 0.14 + (1.0 - t * t) * 0.26  # thick belly in center, tapering at pillars
        pts.append(Vector((x, -0.32, z)))
        rads.append(r)
    bm_tube_along(bm_rope, pts, rads, segs=10)
    # Secondary back rope for 360-degree view
    pts_b = [Vector((p.x, 0.32, p.z)) for p in pts]
    bm_tube_along(bm_rope, pts_b, rads, segs=10)
    add_mesh_obj("Torii_ShimenawaRope", bm_rope, mats["rope"], col, smooth=True)

    # 6) 5 Zigzag white paper Shide pendants hanging from rope
    bm_shide = bmesh.new()
    for sx_t in (-0.68, -0.34, 0.0, 0.34, 0.68):
        x = sx_t * 4.25
        sag = (1.0 - sx_t * sx_t) * 0.92
        z_top = 7.22 - sag
        for sy in (-0.34, 0.34):
            # 3-step zigzag paper strip
            bm_box(bm_shide, (x, sy, z_top - 0.18), (0.28, 0.04, 0.32), rot=(0, math.radians(14), 0))
            bm_box(bm_shide, (x + 0.10, sy, z_top - 0.44), (0.26, 0.04, 0.32), rot=(0, math.radians(-16), 0))
            bm_box(bm_shide, (x - 0.04, sy, z_top - 0.70), (0.24, 0.04, 0.30), rot=(0, math.radians(12), 0))
    add_mesh_obj("Torii_ShidePapers", bm_shide, mats["shide"], col, smooth=False)

    return col


# =========================================================================
# 2. PvP_WarGong_3D  (~4.6m wide x 5.6m tall)
# =========================================================================
def build_war_gong(mats):
    col = bpy.data.collections.new("PvP_WarGong_3D")
    bpy.context.scene.collection.children.link(col)

    # 1) Charred cedar carved Shrine Gong Stand + Mallet Rack
    bm_wood = bmesh.new()
    # Twin splayed sleigh feet
    for sx in (-1, 1):
        px = sx * 1.75
        bm_box(bm_wood, (px, 0, 0.22), (0.56, 2.20, 0.44))
        bm_box(bm_wood, (px, -1.05, 0.34), (0.52, 0.36, 0.30), rot=(math.radians(24), 0, 0))
        bm_box(bm_wood, (px,  1.05, 0.34), (0.52, 0.36, 0.30), rot=(math.radians(-24), 0, 0))
        # Upright chamfered side columns
        bm_frustum(bm_wood, (px, 0, 2.55), 0.24, 0.20, 4.40, segs=8)
        # Diagonal brace struts at base
        bm_box(bm_wood, (px, -0.58, 0.78), (0.24, 0.24, 0.95), rot=(math.radians(-38), 0, 0))
        bm_box(bm_wood, (px,  0.58, 0.78), (0.24, 0.24, 0.95), rot=(math.radians(38), 0, 0))
    # Lower cross tie-beam
    bm_box(bm_wood, (0, 0, 0.56), (3.40, 0.30, 0.28))
    # Sweeping curved shrine top crossbeam
    bm_curved_beam(bm_wood, half_span=2.45, z_base=4.65, y_depth=0.46,
                   h_center=0.38, h_tip=0.46, lift_tip=0.48, steps=14, flare_x=0.14)
    # Mallet handle resting in side cradle on right post
    bm_frustum(bm_wood, (2.15, -0.25, 2.45), 0.065, 0.055, 1.45, segs=10, rot=(math.radians(12), math.radians(-16), 0))
    add_mesh_obj("Gong_CedarStand", bm_wood, mats["cedar"], col, smooth=False)

    # 2) Hammered Antique Bronze Acoustic Gong (multi-stepped dish + rim + central dome)
    bm_bronze = bmesh.new()
    gong_z = 2.78
    # Outer flanged rim cylinder
    bm_frustum(bm_bronze, (0, 0, gong_z), 1.38, 1.38, 0.28, segs=32, rot=(math.pi / 2, 0, 0))
    # Main flat acoustic face
    bm_frustum(bm_bronze, (0, 0, gong_z), 1.24, 1.24, 0.34, segs=32, rot=(math.pi / 2, 0, 0))
    # Stepped middle harmonic ring
    bm_frustum(bm_bronze, (0, 0, gong_z), 0.86, 0.80, 0.40, segs=28, rot=(math.pi / 2, 0, 0))
    add_mesh_obj("Gong_BronzeBody", bm_bronze, mats["bronze"], col, smooth=True)

    # 3) Burnished Gold central acoustic boss dome + stand end-cap finials + hanging rings
    bm_gold = bmesh.new()
    # Central gleaming nipple/boss on both sides
    for sy in (-1, 1):
        bm_frustum(bm_gold, (0, sy * 0.22, gong_z), 0.42, 0.22, 0.16, segs=24, rot=(sy * math.pi / 2, 0, 0))
        bm_frustum(bm_gold, (0, sy * 0.31, gong_z), 0.22, 0.06, 0.08, segs=20, rot=(sy * math.pi / 2, 0, 0))
    # Gold end-caps on curved top beam & post collars
    for sx in (-1, 1):
        bm_box(bm_gold, (sx * 2.52, 0, 5.34), (0.18, 0.54, 0.50), rot=(0, -sx * math.radians(14), 0))
        bm_frustum(bm_gold, (sx * 1.75, 0, 4.58), 0.25, 0.25, 0.16, segs=8)
        bm_frustum(bm_gold, (sx * 1.75, 0, 0.50), 0.28, 0.28, 0.14, segs=8)
        # Hanging eyelets
        bm_frustum(bm_gold, (sx * 0.65, 0, 4.62), 0.10, 0.10, 0.20, segs=12)
        bm_frustum(bm_gold, (sx * 0.65, 0, 4.02), 0.09, 0.09, 0.16, segs=12, rot=(math.pi / 2, 0, 0))
    # Side mallet cradle hooks
    bm_box(bm_gold, (1.96, -0.22, 2.85), (0.34, 0.12, 0.10))
    bm_box(bm_gold, (1.96, -0.22, 2.15), (0.34, 0.12, 0.10))
    add_mesh_obj("Gong_GoldBossTrim", bm_gold, mats["gold"], col, smooth=True)

    # 4) Crimson braided silk suspension cords + padded mallet head
    bm_cord = bmesh.new()
    for sx in (-1, 1):
        bm_frustum(bm_cord, (sx * 0.65, 0, 4.30), 0.055, 0.055, 0.68, segs=10)
        # Tassel knot below hook
        bm_frustum(bm_cord, (sx * 0.65, -0.14, 4.18), 0.09, 0.04, 0.26, segs=10)
    # Cushioned red mallet head at top of handle
    bm_frustum(bm_cord, (2.34, -0.40, 3.16), 0.22, 0.20, 0.34, segs=14, rot=(math.radians(12), math.radians(-16), 0))
    add_mesh_obj("Gong_CrimsonCords", bm_cord, mats["crimson"], col, smooth=True)

    return col


# =========================================================================
# 3. PvP_BrazierPillar_3D  (~2.6m wide x 6.4m tall)
# =========================================================================
def build_brazier_pillar(mats):
    col = bpy.data.collections.new("PvP_BrazierPillar_3D")
    bpy.context.scene.collection.children.link(col)

    # 1) Carved Granite multi-tiered shrine pedestal & octagonal shaft
    bm_stone = bmesh.new()
    # Ground plinth
    bm_frustum(bm_stone, (0, 0, 0.28), 1.32, 1.20, 0.56, segs=8)
    bm_frustum(bm_stone, (0, 0, 0.72), 1.05, 0.88, 0.36, segs=8)
    # Lower octagonal shaft
    bm_frustum(bm_stone, (0, 0, 2.05), 0.66, 0.56, 2.35, segs=8)
    # Decorative lotus-collar ring mid-height
    bm_frustum(bm_stone, (0, 0, 3.35), 0.78, 0.78, 0.28, segs=8)
    # Upper tapered shaft
    bm_frustum(bm_stone, (0, 0, 4.05), 0.58, 0.68, 1.15, segs=8)
    # Flared stone fire-table capital
    bm_frustum(bm_stone, (0, 0, 4.82), 0.74, 1.18, 0.44, segs=8)
    bm_frustum(bm_stone, (0, 0, 5.14), 1.24, 1.16, 0.22, segs=8)
    add_mesh_obj("Brazier_GranitePillar", bm_stone, mats["granite"], col, smooth=False)

    # 2) Dark basalt accent bands + gold emblem inlays on 4 faces
    bm_gold = bmesh.new()
    bm_frustum(bm_gold, (0, 0, 3.35), 0.81, 0.81, 0.08, segs=8)
    bm_frustum(bm_gold, (0, 0, 5.25), 1.06, 1.06, 0.08, segs=8)
    for k in range(4):
        ang = k * math.pi / 2
        x = math.cos(ang) * 0.60
        y = math.sin(ang) * 0.60
        bm_box(bm_gold, (x, y, 2.15), (0.08, 0.26, 0.90), rot=(0, 0, ang))
    add_mesh_obj("Brazier_GoldInlays", bm_gold, mats["gold"], col, smooth=False)

    # 3) Forged iron openwork firebowl basket (kagaribi) on top
    bm_iron = bmesh.new()
    # Pedestal ring under bowl
    bm_frustum(bm_iron, (0, 0, 5.42), 0.82, 0.96, 0.26, segs=12)
    # Lower iron basin
    bm_frustum(bm_iron, (0, 0, 5.66), 0.92, 1.16, 0.30, segs=12)
    # Upper rim hoop (8 angled iron bars + top ring)
    for k in range(8):
        ang = k * math.pi / 4
        x = math.cos(ang) * 1.12
        y = math.sin(ang) * 1.12
        bm_box(bm_iron, (x, y, 6.02), (0.12, 0.14, 0.66), rot=(0, math.radians(-14), ang))
    # Top forged iron crown ring (8 segments forming octagon hoop)
    for k in range(8):
        a0 = k * math.pi / 4
        a1 = (k + 1) * math.pi / 4
        am = (a0 + a1) * 0.5
        xm = math.cos(am) * 1.24
        ym = math.sin(am) * 1.24
        bm_box(bm_iron, (xm, ym, 6.32), (0.14, 1.04, 0.14), rot=(0, 0, am))
    add_mesh_obj("Brazier_IronBasket", bm_iron, mats["iron"], col, smooth=False)

    # 4) Glowing sculpted Ember Core nestled inside iron basket
    bm_ember = bmesh.new()
    bm_frustum(bm_ember, (0, 0, 5.90), 0.86, 0.58, 0.42, segs=10)
    bm_frustum(bm_ember, (0, 0, 6.18), 0.55, 0.18, 0.26, segs=8)
    add_mesh_obj("Brazier_EmberCore", bm_ember, mats["ember"], col, smooth=True)

    return col


def export_collection_glb(col, filepath):
    bpy.ops.object.select_all(action='DESELECT')
    objs = list(col.objects)
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format='GLB',
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_materials='EXPORT',
    )
    tris = sum(len(o.data.polygons) for o in objs if o.type == 'MESH')
    print(f"[Exported] {os.path.basename(filepath)} ({len(objs)} meshes, {tris} polys)")


def render_preview(cols):
    # Arrange 3 collections side-by-side for a dramatic studio showcase render
    offsets = [0.0, 10.6, -9.8]
    for col, ox in zip(cols, offsets):
        for o in col.objects:
            o.location.x += ox

    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_EEVEE'
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 900
    scene.render.filepath = PREVIEW_PATH
    scene.view_settings.view_transform = 'AgX'
    scene.view_settings.exposure = 0.25

    # Atmospheric sepia-shrine backdrop world
    world = bpy.data.worlds.new("PreviewWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (0.09, 0.08, 0.065, 1.0)
    bg.inputs[1].default_value = 0.8

    # Studio floor slab
    bm_fl = bmesh.new()
    bm_box(bm_fl, (0, 0, -0.25), (42, 26, 0.5))
    fl_mat = make_mat("StudioFloor", (0.14, 0.13, 0.12), roughness=0.72)
    add_mesh_obj("PreviewFloor", bm_fl, fl_mat, scene.collection)

    # 3-point warm shrine lighting
    def add_light(name, ltype, loc, rot_deg, energy, color, size=6.0):
        ld = bpy.data.lights.new(name, type=ltype)
        ld.energy = energy
        ld.color = color
        if ltype == 'AREA':
            ld.size = size
        lo = bpy.data.objects.new(name, ld)
        lo.location = loc
        lo.rotation_euler = tuple(math.radians(a) for a in rot_deg)
        scene.collection.objects.link(lo)

    add_light("KeyLight",  'AREA', (10, -18, 18), (48, 0, 28), 3200, (1.0, 0.92, 0.78), 10.0)
    add_light("FillLight", 'AREA', (-14, -14, 10), (62, 0, -40), 1200, (0.76, 0.84, 1.0), 12.0)
    add_light("RimLight",  'AREA', (0, 14, 14), (125, 0, 0), 2400, (1.0, 0.65, 0.35), 14.0)

    # Camera framed cleanly on all 3 props
    cam_d = bpy.data.cameras.new("PreviewCam")
    cam_d.lens = 35
    cam_o = bpy.data.objects.new("PreviewCam", cam_d)
    cam_o.location = (0.8, -30.5, 8.2)
    direction = Vector((0.6, 0.0, 5.8)) - cam_o.location
    cam_o.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()
    scene.collection.objects.link(cam_o)
    scene.camera = cam_o

    bpy.ops.render.render(write_still=True)
    print(f"[Preview Rendered] {PREVIEW_PATH}")


def main():
    clear_scene()
    mats = make_materials()
    c_torii = build_duel_torii(mats)
    c_gong = build_war_gong(mats)
    c_brazier = build_brazier_pillar(mats)

    # Export each centered at world origin BEFORE offsetting for preview!
    export_collection_glb(c_torii, os.path.join(OUT_DIR, "PvP_DuelTorii_3D.glb"))
    export_collection_glb(c_gong, os.path.join(OUT_DIR, "PvP_WarGong_3D.glb"))
    export_collection_glb(c_brazier, os.path.join(OUT_DIR, "PvP_BrazierPillar_3D.glb"))

    render_preview([c_torii, c_gong, c_brazier])


if __name__ == "__main__":
    main()
