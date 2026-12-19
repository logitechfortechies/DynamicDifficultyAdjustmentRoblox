"""
build_potion_roulette_vfx2.py — Upgraded 10-Mesh 100% Roblox-Safe Sculpted 3D Blender VFX Pack
for Kegare Cup / Shrine Elixir Trials!
Exports all 10 sculpted meshes in Assets/Shop/PR_VFXPack2.glb + manifest + high-res Blender review sheet:
  1. PR_VFX_FrostLotus          (Frost Prism: layered 3D blooming frost crystal lotus + snow prisms)
  2. PR_VFX_SpiritEye           (Spirit Sight: gilded floating Onmyo eye sigil + 12-ray sunburst)
  3. PR_VFX_SwapVortex          (Sleight Swap: twin crescent arcs + braided arcane swirl ribbons)
  4. PR_VFX_DoubleSpire         (Double Pour 2x: twin intertwined rising mana helix + orbiting crystal beads)
  5. PR_VFX_SakuraOffering      (Keeper's Offering: swirling ascending 3D sakura petals + silk arc)
  6. PR_VFX_SaltWard            (Sacred Ward: braided octagonal shimenawa ring + 8 floating quartz pillars)
  7. PR_VFX_SpiritumFlame       (Spiritum Lv.9: 12 swirling layered kitsune fox-fire flame tendrils)
  8. PR_VFX_GavelShockwave      (Judge Gavel / Rule Change: triple concentric shrine seal shockwave + 16 rays)
  9. PR_VFX_ElixirPourStream    (Round Pour: sculpted helical glowing elixir pour arc + cup splash ripples)
 10. PR_VFX_ReliquaryStarburst  (Victory Reliquary Gacha: celestial 3D starburst crown + twin tilted halos)

Run:
  "D:\\SteamLibrary\\steamapps\\common\\Blender\\blender.exe" --background --factory-startup --python Tools\\build_potion_roulette_vfx2.py
"""

import bpy
import bmesh
import json
import math
import os
from mathutils import Euler, Matrix, Vector

OUT_GLB  = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Shop\PR_VFXPack2.glb"
OUT_MAN  = r"C:\Users\ACER\.gemini\antigravity\brain\dea537d0-9db0-44a6-bd99-0697bf83b5b3\scratch\pr_vfx2_manifest.json"
OUT_PNG  = r"C:\Users\ACER\.gemini\antigravity\brain\dea537d0-9db0-44a6-bd99-0697bf83b5b3\scratch\pr_previews\PR_VFXPack2_Review.png"
os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
os.makedirs(os.path.dirname(OUT_PNG), exist_ok=True)

TAU = 2.0 * math.pi


def srgb_to_lin(rgb):
    def f(c):
        c = c / 255.0
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (f(rgb[0]), f(rgb[1]), f(rgb[2]))


def make_mat(name, srgb, emission=2.2, roughness=0.20, metallic=0.08):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    lin = srgb_to_lin(srgb)
    bsdf.inputs["Base Color"].default_value = (*lin, 1.0)
    if "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = (*lin, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    return mat


def link_bm(name, bm, mat, loc=(0, 0, 0)):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    ob.data.materials.append(mat)
    ob.location = Vector(loc)
    return ob


def add_crystal(bm, origin, direction, length, radius, sides=6, waist=0.34):
    """Faceted double-terminated quartz/frost crystal prism."""
    d = direction.normalized()
    up = Vector((0, 0, 1)) if abs(d.z) < 0.92 else Vector((1, 0, 0))
    u = d.cross(up).normalized()
    v = d.cross(u).normalized()

    p0 = origin
    p1 = origin + d * (length * waist)
    p2 = origin + d * (length * (1.0 - waist * 0.65))
    p3 = origin + d * length

    v0 = bm.verts.new(p0)
    v3 = bm.verts.new(p3)
    r1, r2 = [], []
    for i in range(sides):
        ang = TAU * i / sides
        off = u * math.cos(ang) + v * math.sin(ang)
        r1.append(bm.verts.new(p1 + off * radius))
        r2.append(bm.verts.new(p2 + off * (radius * 0.72)))
    for i in range(sides):
        j = (i + 1) % sides
        bm.faces.new((v0, r1[j], r1[i]))
        bm.faces.new((r1[i], r1[j], r2[j], r2[i]))
        bm.faces.new((r2[i], r2[j], v3))


def add_petal(bm, origin, fwd_dir, up_dir, length, width, thickness, curl=0.22):
    """Sculpted curved lotus or sakura petal."""
    f = fwd_dir.normalized()
    u = (up_dir - f * up_dir.dot(f)).normalized()
    r = f.cross(u).normalized()

    prof = [
        (0.00, 0.16, 0.00, 0.6),
        (0.28, 0.78, 0.08, 1.0),
        (0.62, 1.00, 0.22, 0.85),
        (0.86, 0.56, 0.34, 0.45),
        (1.00, 0.04, 0.42, 0.12),
    ]
    rings = []
    for t, w_m, z_c, th_m in prof:
        c = origin + f * (t * length) + u * (z_c * curl * length)
        hw = width * 0.5 * w_m
        ht = thickness * 0.5 * th_m
        rings.append([
            bm.verts.new(c - r * hw),
            bm.verts.new(c + u * ht),
            bm.verts.new(c + r * hw),
            bm.verts.new(c - u * ht),
        ])
    for k in range(len(rings) - 1):
        a, b = rings[k], rings[k + 1]
        for s in range(4):
            s1 = (s + 1) % 4
            bm.faces.new((a[s], b[s], b[s1], a[s1]))
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])


def add_ring(bm, center, r_major, r_minor, segs=32, sides=8, z_scale=1.0, twist=0.0, rot_euler=(0, 0, 0), wave_amp=0.0, wave_freq=0):
    R = Euler(rot_euler, 'XYZ').to_matrix()
    rings = []
    for i in range(segs):
        theta = TAU * i / segs
        ct, st = math.cos(theta), math.sin(theta)
        rm = r_major + (wave_amp * math.sin(wave_freq * theta) if wave_freq else 0.0)
        c_local = Vector((ct * rm, st * rm, 0.0))
        rad_local = Vector((ct, st, 0.0))
        up_local = Vector((0.0, 0.0, 1.0))
        sub = []
        for j in range(sides):
            phi = TAU * j / sides + twist * theta
            pt_local = c_local + rad_local * (math.cos(phi) * r_minor) + up_local * (math.sin(phi) * r_minor * z_scale)
            sub.append(bm.verts.new(center + R @ pt_local))
        rings.append(sub)
    for i in range(segs):
        r0, r1 = rings[i], rings[(i + 1) % segs]
        for j in range(sides):
            j1 = (j + 1) % sides
            bm.faces.new((r0[j], r1[j], r1[j1], r0[j1]))


def add_tube_along_points(bm, pts, radii, sides=6, cap_tip=False):
    rings = []
    n = len(pts)
    for i, p in enumerate(pts):
        if i == 0:
            tang = (pts[1] - pts[0]).normalized()
        elif i == n - 1:
            tang = (pts[-1] - pts[-2]).normalized()
        else:
            tang = (pts[i + 1] - pts[i - 1]).normalized()
        up = Vector((0, 0, 1)) if abs(tang.z) < 0.92 else Vector((1, 0, 0))
        u = tang.cross(up).normalized()
        v = tang.cross(u).normalized()
        rad = radii[i]
        rings.append([bm.verts.new(p + (u * math.cos(TAU * s / sides) + v * math.sin(TAU * s / sides)) * rad) for s in range(sides)])
    for i in range(n - 1):
        a, b = rings[i], rings[i + 1]
        for s in range(sides):
            s1 = (s + 1) % sides
            bm.faces.new((a[s], b[s], b[s1], a[s1]))
    bm.faces.new(rings[0][::-1])
    if not cap_tip:
        bm.faces.new(rings[-1])


def add_ribbon_spiral(bm, r_bot, r_top, height, turns, w_bot, w_top, thick, phase=0.0, steps=44, z_offset=0.0):
    rings = []
    for i in range(steps + 1):
        u = i / steps
        ang = phase + u * turns * TAU
        r = r_bot + (r_top - r_bot) * u
        z = z_offset + u * height
        w = (w_bot + (w_top - w_bot) * u) * (math.sin(math.pi * max(0.04, min(0.96, u))) ** 0.5)
        th = thick * (0.35 + 0.65 * math.sin(math.pi * u))
        c = Vector((math.cos(ang) * r, math.sin(ang) * r, z))
        rad = Vector((math.cos(ang), math.sin(ang), 0.0))
        up = Vector((0.0, 0.0, 1.0))
        rings.append((
            bm.verts.new(c + rad * th + up * w),
            bm.verts.new(c - rad * th + up * w),
            bm.verts.new(c - rad * th - up * w),
            bm.verts.new(c + rad * th - up * w),
        ))
    for i in range(steps):
        a, b = rings[i], rings[i + 1]
        for j in range(4):
            j1 = (j + 1) % 4
            bm.faces.new((a[j], b[j], b[j1], a[j1]))
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])


# ==============================================================================
# Build all 10 Sculpted VFX Meshes (arranged in clean 2x5 grid)
# ==============================================================================
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
manifest = {}

# Grid positions (2 rows x 5 columns with generous margin so nothing overlaps!)
POS = [
    (-1.84, -0.78, 0.0), (-0.92, -0.78, 0.0), (0.00, -0.78, 0.0), (0.92, -0.78, 0.0), (1.84, -0.78, 0.0),
    (-1.84,  0.72, 0.0), (-0.92,  0.72, 0.0), (0.00,  0.72, 0.0), (0.92,  0.72, 0.0), (1.84,  0.72, 0.0),
]

LABELS = []

# 1. PR_VFX_FrostLotus — Blooming 2-tier 3D crystal lotus + floating octahedron gem + frost prisms
bm = bmesh.new()
# Outer 8 spreading crystal petals
for i in range(8):
    ang = TAU * i / 8.0
    d = Vector((math.cos(ang), math.sin(ang), 0.34)).normalized()
    add_petal(bm, Vector((math.cos(ang) * 0.05, math.sin(ang) * 0.05, 0.03)), d, Vector((0, 0, 1)), 0.25, 0.115, 0.030, curl=0.26)
# Inner 8 upturned crystal petals (rotated half-step)
for i in range(8):
    ang = TAU * (i + 0.5) / 8.0
    d = Vector((math.cos(ang) * 0.65, math.sin(ang) * 0.65, 0.78)).normalized()
    add_petal(bm, Vector((math.cos(ang) * 0.035, math.sin(ang) * 0.035, 0.06)), d, Vector((0, 0, 1)), 0.20, 0.088, 0.026, curl=0.18)
# Central hovering frost quartz gem + snowflake halo ring
add_crystal(bm, Vector((0, 0, 0.11)), Vector((0, 0, 1)), 0.18, 0.068, sides=6, waist=0.45)
add_ring(bm, Vector((0, 0, 0.025)), 0.29, 0.011, segs=36, sides=6, z_scale=0.55)
for i in range(6):
    ang = TAU * i / 6.0
    p = Vector((math.cos(ang) * 0.27, math.sin(ang) * 0.27, 0.10 + (i % 2) * 0.06))
    add_crystal(bm, p, Vector((math.cos(ang) * 0.18, math.sin(ang) * 0.18, 1.0)), 0.11, 0.020, sides=4)
link_bm("PR_VFX_FrostLotus", bm, make_mat("M_FrostLotus", (86, 244, 212), 2.2), loc=POS[0])
manifest["PR_VFX_FrostLotus"] = {"srgb": [86, 244, 212], "material": "Neon"}
LABELS.append(("1. FROST LOTUS", POS[0], (86, 244, 212)))

# 2. PR_VFX_SpiritEye — Ornate upright Onmyo Golden Divination Eye + concentric halo + 12 rays
bm = bmesh.new()
for sign in (-1.0, 1.0):
    pts = [Vector(((i / 18.0 * 2.0 - 1.0) * 0.26, 0.0, sign * (1.0 - (i / 18.0 * 2.0 - 1.0) ** 2) * 0.125)) for i in range(19)]
    rads = [0.016 * (0.42 + 0.58 * (1.0 - abs(p.x / 0.26))) for p in pts]
    add_tube_along_points(bm, pts, rads, sides=6)
# Inner iris ring + glowing diamond slit pupil
add_ring(bm, Vector((0, 0, 0)), 0.088, 0.010, segs=24, sides=6, rot_euler=(math.pi * 0.5, 0, 0))
add_crystal(bm, Vector((0, 0, -0.082)), Vector((0, 0, 1)), 0.164, 0.034, sides=4, waist=0.5)
# Outer halo + 12 radiant sunburst crystals
add_ring(bm, Vector((0, 0, 0)), 0.28, 0.013, segs=36, sides=6, rot_euler=(math.pi * 0.5, 0, 0))
add_ring(bm, Vector((0, 0, 0)), 0.23, 0.007, segs=28, sides=6, rot_euler=(math.pi * 0.5, 0, 0))
for i in range(12):
    th = TAU * i / 12.0
    d = Vector((math.cos(th), 0.0, math.sin(th)))
    add_crystal(bm, d * 0.275, d, 0.105 if i % 3 == 0 else 0.062, 0.017 if i % 3 == 0 else 0.012, sides=4, waist=0.25)
link_bm("PR_VFX_SpiritEye", bm, make_mat("M_SpiritEye", (255, 212, 88), 2.3), loc=(POS[1][0], POS[1][1], 0.30))
manifest["PR_VFX_SpiritEye"] = {"srgb": [255, 212, 88], "material": "Neon"}
LABELS.append(("2. SPIRIT EYE", POS[1], (255, 212, 88)))

# 3. PR_VFX_SwapVortex — Twin opposing crescent arcs + braided helical sleight-of-hand ribbons + stars
bm = bmesh.new()
add_ribbon_spiral(bm, 0.24, 0.12, 0.34, turns=1.15, w_bot=0.026, w_top=0.010, thick=0.009, phase=0.0, z_offset=0.02)
add_ribbon_spiral(bm, 0.24, 0.12, 0.34, turns=1.15, w_bot=0.026, w_top=0.010, thick=0.009, phase=math.pi, z_offset=0.02)
# Two opposing tilted crescent energy arcs
for side in (0.0, math.pi):
    pts = []
    rads = []
    for k in range(19):
        u = k / 18.0
        a = side + (u - 0.5) * 2.15
        pts.append(Vector((math.cos(a) * 0.27, math.sin(a) * 0.27, 0.14 + math.sin(u * math.pi) * 0.10)))
        rads.append(0.022 * math.sin(u * math.pi) + 0.004)
    add_tube_along_points(bm, pts, rads, sides=6)
for i in range(8):
    ang = TAU * i / 8.0
    p = Vector((math.cos(ang) * 0.22, math.sin(ang) * 0.22, 0.08 + (i % 4) * 0.08))
    add_crystal(bm, p, Vector((0, 0, 1)), 0.068, 0.016, sides=4, waist=0.5)
link_bm("PR_VFX_SwapVortex", bm, make_mat("M_SwapVortex", (196, 110, 255), 2.3), loc=POS[2])
manifest["PR_VFX_SwapVortex"] = {"srgb": [196, 110, 255], "material": "Neon"}
LABELS.append(("3. SWAP VORTEX", POS[2], (196, 110, 255)))

# 4. PR_VFX_DoubleSpire — Twin ascending 2x energy helices + concentric base seal + rising mana beads
bm = bmesh.new()
add_ring(bm, Vector((0, 0, 0.02)), 0.21, 0.013, segs=28, sides=6, z_scale=0.55)
add_ring(bm, Vector((0, 0, 0.02)), 0.15, 0.009, segs=24, sides=6, z_scale=0.6)
add_ribbon_spiral(bm, 0.15, 0.22, 0.48, turns=1.6, w_bot=0.028, w_top=0.012, thick=0.010, phase=0.0, z_offset=0.02)
add_ribbon_spiral(bm, 0.15, 0.22, 0.48, turns=1.6, w_bot=0.028, w_top=0.012, thick=0.010, phase=math.pi, z_offset=0.02)
for i in range(8):
    ang = TAU * i / 8.0
    p = Vector((math.cos(ang) * 0.20, math.sin(ang) * 0.20, 0.08 + i * 0.052))
    add_crystal(bm, p, Vector((0, 0, 1)), 0.078, 0.018, sides=4, waist=0.42)
link_bm("PR_VFX_DoubleSpire", bm, make_mat("M_DoubleSpire", (255, 92, 76), 2.3), loc=POS[3])
manifest["PR_VFX_DoubleSpire"] = {"srgb": [255, 92, 76], "material": "Neon"}
LABELS.append(("4. DOUBLE SPIRE", POS[3], (255, 92, 76)))

# 5. PR_VFX_SakuraOffering — Ascending spiral of sculpted 3D sakura petals + silk shrine ribbon!
bm = bmesh.new()
add_ribbon_spiral(bm, 0.16, 0.24, 0.42, turns=1.1, w_bot=0.016, w_top=0.008, thick=0.005, phase=0.4, z_offset=0.02)
for i in range(14):
    u = i / 13.0
    ang = u * TAU * 1.45
    r = 0.14 + 0.14 * math.sin(u * math.pi)
    z = 0.04 + u * 0.40
    pos = Vector((math.cos(ang) * r, math.sin(ang) * r, z))
    fwd = Vector((-math.sin(ang), math.cos(ang), 0.35 + (i % 3) * 0.15)).normalized()
    upv = Vector((math.cos(ang) * 0.4, math.sin(ang) * 0.4, 1.0)).normalized()
    add_petal(bm, pos, fwd, upv, 0.095 + (i % 2) * 0.025, 0.068, 0.014, curl=0.35)
add_ring(bm, Vector((0, 0, 0.02)), 0.18, 0.010, segs=28, sides=6, z_scale=0.5)
link_bm("PR_VFX_SakuraOffering", bm, make_mat("M_SakuraOffering", (255, 118, 214), 2.2), loc=POS[4])
manifest["PR_VFX_SakuraOffering"] = {"srgb": [255, 118, 214], "material": "Neon"}
LABELS.append(("5. SAKURA OFFERING", POS[4], (255, 118, 214)))

# 6. PR_VFX_SaltWard — Braided octagonal shrine shimenawa barrier + 8 floating quartz crystals!
bm = bmesh.new()
add_ring(bm, Vector((0, 0, 0.04)), 0.28, 0.024, segs=40, sides=8, z_scale=0.9, twist=4.0)
add_ring(bm, Vector((0, 0, 0.03)), 0.22, 0.012, segs=8, sides=6, z_scale=0.7)
add_ring(bm, Vector((0, 0, 0.14)), 0.25, 0.008, segs=8, sides=6, z_scale=0.6)
for i in range(8):
    ang = TAU * i / 8.0
    p = Vector((math.cos(ang) * 0.26, math.sin(ang) * 0.26, 0.06))
    add_crystal(bm, p, Vector((0, 0, 1)), 0.19 + (i % 2) * 0.055, 0.028, sides=6, waist=0.35)
link_bm("PR_VFX_SaltWard", bm, make_mat("M_SaltWard", (98, 246, 174), 2.2), loc=POS[5])
manifest["PR_VFX_SaltWard"] = {"srgb": [98, 246, 174], "material": "Neon"}
LABELS.append(("6. SACRED WARD", POS[5], (98, 246, 174)))

# 7. PR_VFX_SpiritumFlame — 12 layered swirling kitsune fox-fire flame tendrils + ember crown!
bm = bmesh.new()
add_ring(bm, Vector((0, 0, 0.02)), 0.19, 0.016, segs=28, sides=6, z_scale=0.55)
for tier, count, r_b, h_b, thick_b in [(0, 8, 0.175, 0.42, 0.028), (1, 4, 0.095, 0.48, 0.024)]:
    for i in range(count):
        ang = TAU * (i + tier * 0.5) / count
        h = h_b + (i % 3) * 0.06
        pts = []
        rads = []
        for k in range(9):
            u = k / 8.0
            swirl = ang + u * (0.75 if tier == 0 else -0.65)
            r = r_b * (1.0 + 0.26 * math.sin(u * math.pi)) - u * 0.06
            pts.append(Vector((math.cos(swirl) * r, math.sin(swirl) * r, u * h)))
            rads.append(thick_b * (1.0 - u * 0.88) * (0.75 + 0.25 * math.sin(u * math.pi)))
        add_tube_along_points(bm, pts, rads, sides=5)
link_bm("PR_VFX_SpiritumFlame", bm, make_mat("M_SpiritumFlame", (255, 34, 112), 2.5), loc=POS[6])
manifest["PR_VFX_SpiritumFlame"] = {"srgb": [255, 34, 112], "material": "Neon"}
LABELS.append(("7. SPIRITUM FLAME", POS[6], (255, 34, 112)))

# 8. PR_VFX_GavelShockwave — Triple concentric shrine seal wave + 16 radial beveled impact spikes!
bm = bmesh.new()
add_ring(bm, Vector((0, 0, 0.025)), 0.34, 0.022, segs=40, sides=6, z_scale=0.38)
add_ring(bm, Vector((0, 0, 0.022)), 0.23, 0.014, segs=32, sides=6, z_scale=0.45)
add_ring(bm, Vector((0, 0, 0.055)), 0.14, 0.010, segs=24, sides=6, z_scale=0.50)
for i in range(16):
    ang = TAU * i / 16.0
    elev = 0.18 if i % 2 == 0 else 0.36
    d = Vector((math.cos(ang), math.sin(ang), elev)).normalized()
    r0 = 0.18 if i % 2 == 0 else 0.12
    add_crystal(bm, Vector((math.cos(ang) * r0, math.sin(ang) * r0, 0.02)), d, 0.24 if i % 2 == 0 else 0.17, 0.022, sides=4, waist=0.22)
link_bm("PR_VFX_GavelShockwave", bm, make_mat("M_GavelShockwave", (255, 178, 72), 2.3), loc=POS[7])
manifest["PR_VFX_GavelShockwave"] = {"srgb": [255, 178, 72], "material": "Neon"}
LABELS.append(("8. GAVEL SHOCKWAVE", POS[7], (255, 178, 72)))

# 9. PR_VFX_ElixirPourStream — Smooth parabolic glowing liquid pour arc flowing into cup + splash crown & ripples!
bm = bmesh.new()
# Clean sweeping liquid arc from upper-right (0.20, 0, 0.52) pouring cleanly into cup center (0, 0, 0.02)
pts = []
rads = []
for k in range(29):
    u = k / 28.0
    x = 0.21 * ((1.0 - u) ** 1.35)
    y = 0.0
    z = 0.02 + 0.50 * (1.0 - u * u)
    pts.append(Vector((x, y, z)))
    rads.append(0.016 + 0.014 * math.sin(u * math.pi))
add_tube_along_points(bm, pts, rads, sides=10)
# Twin sleek orbiting shimmer helices wrapping the pouring column
add_ribbon_spiral(bm, 0.13, 0.05, 0.42, turns=1.6, w_bot=0.016, w_top=0.007, thick=0.005, phase=0.0, z_offset=0.03)
add_ribbon_spiral(bm, 0.13, 0.05, 0.42, turns=1.6, w_bot=0.016, w_top=0.007, thick=0.005, phase=math.pi, z_offset=0.03)
# Concentric cup surface ripples + splashing elixir crown droplets around base
add_ring(bm, Vector((0, 0, 0.02)), 0.16, 0.012, segs=28, sides=6, z_scale=0.45)
add_ring(bm, Vector((0, 0, 0.018)), 0.25, 0.008, segs=32, sides=6, z_scale=0.4)
for i in range(8):
    ang = TAU * i / 8.0
    d = Vector((math.cos(ang) * 0.72, math.sin(ang) * 0.72, 0.78)).normalized()
    add_crystal(bm, Vector((math.cos(ang) * 0.11, math.sin(ang) * 0.11, 0.03)), d, 0.105, 0.016, sides=5, waist=0.35)
link_bm("PR_VFX_ElixirPourStream", bm, make_mat("M_ElixirPour", (252, 134, 224), 2.3), loc=POS[8])
manifest["PR_VFX_ElixirPourStream"] = {"srgb": [252, 134, 224], "material": "Neon"}
LABELS.append(("9. ELIXIR POUR", POS[8], (252, 134, 224)))

# 10. PR_VFX_ReliquaryStarburst — Celestial 3D Gacha Reveal Starburst + twin tilted sacred halos!
bm = bmesh.new()
# Central faceted celestial star gem
add_crystal(bm, Vector((0, 0, -0.09)), Vector((0, 0, 1)), 0.18, 0.075, sides=6, waist=0.5)
# 8 cardinal + diagonal golden light-blades in 3D starburst
for i in range(8):
    ang = TAU * i / 8.0
    long_blade = (i % 2 == 0)
    d = Vector((math.cos(ang), 0.0, math.sin(ang)))
    add_crystal(bm, d * 0.06, d, 0.28 if long_blade else 0.19, 0.026 if long_blade else 0.018, sides=4, waist=0.22)
# 4 forward/back angled starburst rays for true 3D volume
for sy in (-1, 1):
    for sz in (-0.5, 0.5):
        d = Vector((0.0, sy * 0.85, sz)).normalized()
        add_crystal(bm, d * 0.06, d, 0.19, 0.018, sides=4, waist=0.24)
# Twin tilted sacred orbital halos
add_ring(bm, Vector((0, 0, 0)), 0.27, 0.011, segs=36, sides=6, rot_euler=(math.radians(65), math.radians(22), 0))
add_ring(bm, Vector((0, 0, 0)), 0.24, 0.009, segs=36, sides=6, rot_euler=(math.radians(65), math.radians(-28), 0))
link_bm("PR_VFX_ReliquaryStarburst", bm, make_mat("M_ReliquaryStar", (255, 224, 118), 2.5), loc=(POS[9][0], POS[9][1], 0.29))
manifest["PR_VFX_ReliquaryStarburst"] = {"srgb": [255, 224, 118], "material": "Neon"}
LABELS.append(("10. RELIQUARY STAR", POS[9], (255, 224, 118)))

# Export clean GLB BEFORE adding preview-only text labels & lights!
bpy.ops.export_scene.gltf(
    filepath=OUT_GLB,
    export_format='GLB',
    export_yup=True,
    export_materials='EXPORT',
    export_apply=True,
)
with open(OUT_MAN, "w", encoding="utf-8") as fh:
    json.dump(manifest, fh, indent=2)

# Add crisp 3D labels + dark studio lighting ONLY for the review render!
def add_lbl(txt, loc, size, srgb):
    bpy.ops.object.text_add(location=loc, rotation=(math.radians(34), 0, 0))
    ob = bpy.context.active_object
    ob.data.body = txt
    ob.data.size = size
    ob.data.align_x = 'CENTER'
    ob.data.align_y = 'CENTER'
    ob.data.materials.append(make_mat("Lbl_" + txt[:8], srgb, emission=1.8))
    return ob

add_lbl("THE LAST NOOBIAN  -  NEW 10-MESH BLENDER SHRINE ALCHEMY VFX PACK 2", (0.0, 1.52, 0.65), 0.115, (255, 222, 132))
for txt, pos, col in LABELS:
    add_lbl(txt, (pos[0], pos[1] - 0.39, 0.03), 0.072, col)

# Render crisp 1920x1080 dark-shrine EEVEE review image
for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE", "CYCLES"):
    try:
        sc.render.engine = eng
        break
    except TypeError:
        pass

w = bpy.data.worlds.new("W")
sc.world = w
w.use_nodes = True
bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs["Color"].default_value = (0.014, 0.010, 0.024, 1.0)
bg.inputs["Strength"].default_value = 0.65

# Subtle dark floor plane so 3D silhouettes ground cleanly
bpy.ops.mesh.primitive_plane_add(size=10.0, location=(0, 0, -0.01))
fl = bpy.context.active_object
fl.data.materials.append(make_mat("Floor", (18, 12, 26), emission=0.0, roughness=0.45, metallic=0.1))

for lname, lpos, lcol, lpow in [
    ("Key", (1.6, -2.4, 2.5), (1.0, 0.94, 0.88), 110.0),
    ("Rim", (-2.0, 2.2, 2.0), (0.85, 0.45, 1.0), 85.0),
]:
    ld = bpy.data.lights.new(lname, type='AREA')
    ld.color = lcol; ld.energy = lpow; ld.size = 2.0
    lo = bpy.data.objects.new(lname, ld)
    lo.location = Vector(lpos)
    lo.rotation_euler = (Vector((0, 0, 0.15)) - Vector(lpos)).to_track_quat('-Z', 'Y').to_euler()
    sc.collection.objects.link(lo)

cd = bpy.data.cameras.new("PreviewCam")
cam = bpy.data.objects.new("PreviewCam", cd)
sc.collection.objects.link(cam)
p_cam = Vector((0.0, -4.95, 3.05))
p_tgt = Vector((0.0,  0.04, 0.14))
cam.location = p_cam
cam.rotation_euler = (p_tgt - p_cam).to_track_quat('-Z', 'Y').to_euler()
cd.lens = 35
sc.camera = cam
sc.render.resolution_x = 1920
sc.render.resolution_y = 1080
sc.render.image_settings.file_format = 'PNG'
sc.render.filepath = OUT_PNG
bpy.ops.render.render(write_still=True)

print(f"BUILT PR_VFXPack2.glb (10 meshes, {os.path.getsize(OUT_GLB)} bytes) + preview -> {OUT_PNG}")
