"""
build_special_zombies_v2.py  (V2.1 Boss-Tier Polish)
----------------------------------------------------
Builds 4 sculpted Japanese survival-horror Special Zombie attachment kits in
Blender 5.3, engineered to layer cleanly OVER each zombie's UGC R6 avatar outfit
(Shirt, Pants, Hair, Chains, Red Crane Obi):

  1. SP2_Brute_HQ.glb    (Anom_Brute / Tank):
     Shackled Oni Juggernaut — suji-bachi iron kabuto + menpo Oni jaw-grille +
     curved ribbed bronze horns, containment gorget + magma sternum seal, breached
     back containment reactor + 9 faceted obsidian Kegare crystal spires, 3-tier
     samurai sode shoulder armor + tapered multi-plate Oni siege gauntlet with 4
     curved siege talons (Right Arm), and forged iron shackle with 4 interlocked
     3D torus chain links (Left Arm).

  2. SP2_Gaki_HQ.glb     (Anom_Gaki / Spitter — Plague Alchemist):
     Contoured tactical rubber plague respirator hugging cheeks/nose/chin + brass
     goggle housings with glowing acid-jade lenses + twin corrugated filter canisters
     + breathing hose; dark leather harness + chest pressure regulator + overhead
     copper feed-tubes + twin domed pressurized bio-alchemical back tanks with brass
     compression bands, valve handwheels, armored sight-glass fluid chambers & one
     corroded rupture cluster; contoured forearm injector gauntlets with glass acid
     ampoules & brass spray nozzles.

  3. SP2_Screamer_HQ.glb (Anom_Screamer / Porcelain Hannya Onryo):
     Anatomically sculpted porcelain Hannya Noh mask with arched brow, high cheekbones,
     sculpted nose, 4 porcelain fangs, surface-tracked glowing ice-cyan eyes & wailing
     mouth (mathematically offset in front of mask surface — zero occlusion!), raised
     gold kintsugi repair veins & graceful recurved Hannya horns; braided dual-strand
     shimenawa rope collar with 3 folded white shide zig-zag streamers; antique-gold
     double-rimmed shrine halo arch anchored on a shoulder yoke with 5 spherical slotted
     bronze suzu bells + 6 dynamically curved fanning ofuda spirit talismans; gilded
     wrist cuffs + graceful curved porcelain spirit-claws.

  4. SP2_Crawler_HQ.glb  (Anom_Crawler / Scythe-Stalker):
     Angular swept-back obsidian predator half-helm + cheek fins + ribbed jaw-muzzle +
     crimson slit eyes; 7 prominent swept-back dorsal spine blades with pulsing crimson
     vertebra nodes + 3 pairs of curved bone/iron rib-braces; forged iron waist girdle
     + 14 overlapping 360-degree tattered charcoal cloth shroud tails concealing the
     legless cutoff cleanly; contoured armored vambraces + colossal broad-section curved
     mantis/kusarigama scythe blades sweeping from BOTH forearms.

Exports 4 clean GLBs (each built in a fresh empty scene so ZERO .001 suffixes exist!)
in exact 1:1 R6 rest-pose coordinates (1 Blender unit = 1 Roblox stud, Torso=(0,0,0),
Head=(0,1.5,0), RArm=(1.5,0,0), LArm=(-1.5,0,0), Front = Roblox -Z) to
Assets/Specials_V2/ and renders a high-contrast 3/4 Front + 3/4 Rear studio QA sheet.
"""

import os
import math
import bpy
import bmesh
from mathutils import Vector, Euler

ROOT = r"C:\Users\ACER\Documents\TheLastNoobian"
OUT_DIR = os.path.join(ROOT, "Assets", "Specials_V2")
PREVIEW_PATH = r"C:\Users\ACER\.gemini\antigravity\brain\dea537d0-9db0-44a6-bd99-0697bf83b5b3\scratch\Special_Zombies_V2_Review.png"
os.makedirs(OUT_DIR, exist_ok=True)
os.makedirs(os.path.dirname(PREVIEW_PATH), exist_ok=True)

R = math.radians


def r2b(rx, ry, rz):
    """Roblox (X right, Y up, -Z front) -> Blender (X right, +Y front, Z up).
    With glTF export_yup=True: (bl_x, bl_y, bl_z) -> glTF (bl_x, bl_z, -bl_y) = Roblox (rx, ry, rz)."""
    return Vector((rx, -rz, ry))


def b2r(v):
    return Vector((v.x, v.z, -v.y))


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color, metallic=0.0, roughness=0.45, emission=None, emission_strength=0.0):
    m = bpy.data.materials.new(name)
    bsdf = m.node_tree.nodes.get("Principled BSDF") if m.node_tree else None
    if bsdf is None:
        m.use_nodes = True
        bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return m


def make_materials():
    return {
        "iron":       make_mat("Forged_Iron",      (0.20, 0.21, 0.24), metallic=0.82, roughness=0.38),
        "gunmetal":   make_mat("Lacquer_Gunmetal", (0.13, 0.14, 0.17), metallic=0.72, roughness=0.32),
        "steel":      make_mat("Blade_Steel",      (0.46, 0.48, 0.52), metallic=0.88, roughness=0.26),
        "bronze":     make_mat("Antique_Bronze",   (0.64, 0.46, 0.21), metallic=0.86, roughness=0.32),
        "gold":       make_mat("Kintsugi_Gold",    (0.88, 0.70, 0.26), metallic=0.90, roughness=0.24),
        "copper":     make_mat("Oxidized_Copper",  (0.36, 0.46, 0.36), metallic=0.72, roughness=0.44),
        "rust_steel": make_mat("Tank_Steel",       (0.27, 0.31, 0.26), metallic=0.74, roughness=0.46),
        "rubber":     make_mat("Mask_Rubber",      (0.14, 0.16, 0.15), metallic=0.08, roughness=0.58),
        "leather":    make_mat("Dark_Leather",     (0.24, 0.16, 0.11), metallic=0.02, roughness=0.68),
        "obsidian":   make_mat("Obsidian_Carapace",(0.11, 0.08, 0.15), metallic=0.38, roughness=0.22),
        "bone":       make_mat("Aged_Bone",        (0.74, 0.68, 0.56), metallic=0.02, roughness=0.42),
        "porcelain":  make_mat("Antique_Porcelain",(0.90, 0.87, 0.81), metallic=0.02, roughness=0.20),
        "rope":       make_mat("Shimenawa_Rope",   (0.62, 0.52, 0.34), metallic=0.0,  roughness=0.85),
        "ofuda":      make_mat("Ofuda_Paper",      (0.90, 0.84, 0.68), metallic=0.0,  roughness=0.70),
        "cloth":      make_mat("Tattered_Cloth",   (0.14, 0.13, 0.16), metallic=0.0,  roughness=0.82),
        "magma":      make_mat("Glow_Magma",       (1.0, 0.32, 0.10),  metallic=0.0,  roughness=0.22,
                               emission=(1.0, 0.30, 0.08), emission_strength=6.5),
        "acid":       make_mat("Glow_Acid",        (0.36, 1.0, 0.28),  metallic=0.0,  roughness=0.18,
                               emission=(0.34, 1.0, 0.24), emission_strength=6.5),
        "cyan":       make_mat("Glow_Cyan",        (0.42, 0.94, 1.0),  metallic=0.0,  roughness=0.16,
                               emission=(0.40, 0.94, 1.0), emission_strength=7.5),
        "crimson":    make_mat("Glow_Crimson",     (1.0, 0.14, 0.22),  metallic=0.0,  roughness=0.20,
                               emission=(1.0, 0.12, 0.20), emission_strength=7.0),
        # High-contrast studio plaster mannequin (NEVER exported)
        "mann_skin":  make_mat("Mann_Skin",        (0.54, 0.53, 0.51), metallic=0.0,  roughness=0.76),
        "mann_cloth": make_mat("Mann_Cloth",       (0.42, 0.44, 0.48), metallic=0.0,  roughness=0.80),
    }


def add_mesh(name, bm, mat, col, smooth=False):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)
    obj.data.materials.append(mat)
    if smooth:
        for p in obj.data.polygons:
            p.use_smooth = True
    return obj


def merge_into(dst, src):
    vmap = {v: dst.verts.new(v.co) for v in src.verts}
    for f in src.faces:
        try:
            dst.faces.new([vmap[v] for v in f.verts])
        except ValueError:
            pass
    src.free()


def rbx_rot_mat(rot_deg):
    return Euler((R(rot_deg[0]), R(rot_deg[1]), R(rot_deg[2])), 'YXZ').to_matrix()


def bm_box(bm, center_rbx, size_rbx, rot_deg=(0, 0, 0), bevel=0.025):
    tmp = bmesh.new()
    bmesh.ops.create_cube(tmp, size=1.0)
    sx, sy, sz = size_rbx
    for v in tmp.verts:
        v.co = r2b(v.co.x * sx, v.co.y * sy, v.co.z * sz)
    if bevel > 0.0:
        bmesh.ops.bevel(tmp, geom=list(tmp.edges),
                        offset=min(bevel, min(sx, sy, sz) * 0.35),
                        segments=2, affect='EDGES', clamp_overlap=True)
    rm = rbx_rot_mat(rot_deg)
    ctr = Vector(center_rbx)
    for v in tmp.verts:
        p_w = rm @ b2r(v.co) + ctr
        v.co = r2b(p_w.x, p_w.y, p_w.z)
    merge_into(bm, tmp)


def bm_cyl(bm, center_rbx, r_bot, r_top, height, segs=16, rot_deg=(0, 0, 0)):
    tmp = bmesh.new()
    bmesh.ops.create_cone(tmp, cap_ends=True, cap_tris=False, segments=segs,
                          radius1=r_bot, radius2=r_top, depth=height)
    rm = rbx_rot_mat(rot_deg)
    ctr = Vector(center_rbx)
    for v in tmp.verts:
        p_w = rm @ b2r(v.co) + ctr
        v.co = r2b(p_w.x, p_w.y, p_w.z)
    merge_into(bm, tmp)


def bm_sphere(bm, center_rbx, rx, ry=None, rz=None, segs=16, rings=10, rot_deg=(0, 0, 0)):
    ry = rx if ry is None else ry
    rz = rx if rz is None else rz
    tmp = bmesh.new()
    bmesh.ops.create_uvsphere(tmp, u_segments=segs, v_segments=rings, radius=1.0)
    rm = rbx_rot_mat(rot_deg)
    ctr = Vector(center_rbx)
    for v in tmp.verts:
        p = b2r(v.co)
        p_s = Vector((p.x * rx, p.y * ry, p.z * rz))
        p_w = rm @ p_s + ctr
        v.co = r2b(p_w.x, p_w.y, p_w.z)
    merge_into(bm, tmp)


def bm_torus(bm, center_rbx, major_r, minor_r, maj_segs=20, min_segs=8, rot_deg=(0, 0, 0), squash_y=1.0):
    """Torus lying in Roblox XZ plane before rot_deg."""
    tmp = bmesh.new()
    rm = rbx_rot_mat(rot_deg)
    ctr = Vector(center_rbx)
    rings = []
    for i in range(maj_segs):
        a = math.tau * i / maj_segs
        ca, sa = math.cos(a), math.sin(a)
        ring = []
        for j in range(min_segs):
            b = math.tau * j / min_segs
            cb, sb = math.cos(b), math.sin(b)
            rad = major_r + minor_r * cb
            p = Vector((ca * rad, sb * minor_r * squash_y, sa * rad))
            p_w = rm @ p + ctr
            ring.append(tmp.verts.new(r2b(p_w.x, p_w.y, p_w.z)))
        rings.append(ring)
    for i in range(maj_segs):
        r0, r1 = rings[i], rings[(i + 1) % maj_segs]
        for j in range(min_segs):
            jn = (j + 1) % min_segs
            tmp.faces.new((r0[j], r1[j], r1[jn], r0[jn]))
    merge_into(bm, tmp)


def bm_tube(bm, pts_rbx, radii, segs=12, taper_tip=False, twist=0.0, ridge_amp=0.0,
            ridge_freq=3.0, flat_ratio=1.0, closed_loop=False):
    pts = [r2b(*p) for p in pts_rbx]
    n = len(pts)
    rings = []
    prev_u = None
    for i in range(n):
        p = pts[i]
        if closed_loop:
            t = (pts[(i + 1) % n] - pts[(i - 1) % n]).normalized()
        elif i == 0:
            t = (pts[1] - pts[0]).normalized()
        elif i == n - 1:
            t = (pts[-1] - pts[-2]).normalized()
        else:
            t = (pts[i + 1] - pts[i - 1]).normalized()
        if prev_u is None:
            up = Vector((0, 0, 1)) if abs(t.z) < 0.90 else Vector((1, 0, 0))
            u = t.cross(up).normalized()
        else:
            # Parallel transport to prevent sudden twisting!
            u = (prev_u - t * prev_u.dot(t))
            if u.length < 1e-5:
                up = Vector((0, 0, 1)) if abs(t.z) < 0.90 else Vector((1, 0, 0))
                u = t.cross(up).normalized()
            else:
                u.normalize()
        prev_u = u
        v = t.cross(u).normalized()
        r = radii[i]
        frac = i / max(1, n - 1)
        ring = []
        for s in range(segs):
            ang = math.tau * s / segs + twist * frac
            mod = 1.0 + ridge_amp * math.sin(ang * ridge_freq + i * 0.7)
            pos = p + u * (math.cos(ang) * r * mod) + v * (math.sin(ang) * r * mod * flat_ratio)
            ring.append(bm.verts.new(pos))
        rings.append(ring)
    seg_count = n if closed_loop else n - 1
    for i in range(seg_count):
        r0, r1 = rings[i], rings[(i + 1) % n]
        for s in range(segs):
            sn = (s + 1) % segs
            bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
    if not closed_loop:
        bm.faces.new(list(reversed(rings[0])))
        if taper_tip:
            td = (pts[-1] - pts[-2]).normalized()
            tip = bm.verts.new(pts[-1] + td * (radii[-1] * 1.45 + 0.025))
            for s in range(segs):
                bm.faces.new((rings[-1][s], rings[-1][(s + 1) % segs], tip))
        else:
            bm.faces.new(rings[-1])


def bm_crystal_prism(bm, base_rbx, dir_rbx, length, base_r, sides=6, bend_rbx=(0, 0, 0)):
    """Sharp faceted hexagonal crystal shard (crisp planes, zero blobby metaballs)."""
    p0 = Vector(base_rbx)
    d = Vector(dir_rbx).normalized()
    bend = Vector(bend_rbx)
    pts, rads = [], []
    for i in range(6):
        u = i / 5.0
        pts.append(p0 + d * (length * u) + bend * (u * u * length * 0.32))
        r = base_r * (1.08 if i == 1 else (1.0 - 0.86 * (u ** 1.15)))
        rads.append(max(0.015, r))
    bm_tube(bm, pts, rads, segs=sides, taper_tip=True)


def bm_wrap_plate(bm, center_rbx, width, height, thick, curve_rad=1.0,
                  rot_deg=(0, 0, 0), segs_u=12, segs_v=5, taper_top=1.0, taper_bot=1.0):
    """Curved armor plate whose edges wrap BACKWARD (+Z) around a limb or torso!"""
    tmp = bmesh.new()
    rm = rbx_rot_mat(rot_deg)
    ctr = Vector(center_rbx)
    grid = []
    for iv in range(segs_v):
        fv = (iv / max(1, segs_v - 1)) - 0.5  # -0.5 bot .. +0.5 top
        taper = taper_bot + (taper_top - taper_bot) * (fv + 0.5)
        row = []
        for iu in range(segs_u):
            fu = (iu / max(1, segs_u - 1)) - 0.5
            ang = fu * (width * taper / max(0.25, curve_rad))
            lx = math.sin(ang) * curve_rad
            # Positive lz at edges wraps BACKWARD (+Z) around a front-facing surface!
            lz = (1.0 - math.cos(ang)) * curve_rad
            ly = fv * height
            p_w = rm @ Vector((lx, ly, lz)) + ctr
            row.append(tmp.verts.new(r2b(p_w.x, p_w.y, p_w.z)))
        grid.append(row)
    for iv in range(segs_v - 1):
        for iu in range(segs_u - 1):
            tmp.faces.new((grid[iv][iu], grid[iv][iu + 1], grid[iv + 1][iu + 1], grid[iv + 1][iu]))
    bmesh.ops.solidify(tmp, geom=list(tmp.faces), thickness=thick)
    merge_into(bm, tmp)


def bm_cuff_shell(bm, center_rbx, rx_bot, rz_bot, rx_top, rz_top, height,
                  thick=0.06, segs=12, rot_deg=(0, 0, 0), flare_out=0.0):
    """Hollow chamfered armor sleeve/gauntlet cuff that wraps cleanly 360 deg around an arm."""
    tmp = bmesh.new()
    rm = rbx_rot_mat(rot_deg)
    ctr = Vector(center_rbx)
    levels = 5
    outer_rings, inner_rings = [], []
    for lv in range(levels):
        fv = lv / (levels - 1)  # 0 bot .. 1 top
        ly = (fv - 0.5) * height
        # Subtle armored taper / mid-bulge
        bulge = 1.0 + flare_out * math.sin(fv * math.pi)
        rx = (rx_bot + (rx_top - rx_bot) * fv) * bulge
        rz = (rz_bot + (rz_top - rz_bot) * fv) * bulge
        oring, iring = [], []
        for s in range(segs):
            ang = math.tau * s / segs
            # Squircle superellipse so it fits boxy R6 arms smoothly without boxy hard corners!
            ca, sa = math.cos(ang), math.sin(ang)
            sc = math.copysign(abs(ca) ** 0.78, ca)
            ss = math.copysign(abs(sa) ** 0.78, sa)
            po = rm @ Vector((sc * rx, ly, ss * rz)) + ctr
            pi = rm @ Vector((sc * max(0.1, rx - thick), ly, ss * max(0.1, rz - thick))) + ctr
            oring.append(tmp.verts.new(r2b(po.x, po.y, po.z)))
            iring.append(tmp.verts.new(r2b(pi.x, pi.y, pi.z)))
        outer_rings.append(oring)
        inner_rings.append(iring)
    for lv in range(levels - 1):
        for s in range(segs):
            sn = (s + 1) % segs
            tmp.faces.new((outer_rings[lv][s], outer_rings[lv][sn], outer_rings[lv + 1][sn], outer_rings[lv + 1][s]))
            tmp.faces.new((inner_rings[lv][sn], inner_rings[lv][s], inner_rings[lv + 1][s], inner_rings[lv + 1][sn]))
    # Cap top and bottom rims with SEPARATE vertices so smooth-shading NEVER bleeds across 90-deg edges!
    ob_cap = [tmp.verts.new(v.co) for v in outer_rings[0]]
    ib_cap = [tmp.verts.new(v.co) for v in inner_rings[0]]
    ot_cap = [tmp.verts.new(v.co) for v in outer_rings[-1]]
    it_cap = [tmp.verts.new(v.co) for v in inner_rings[-1]]
    for s in range(segs):
        sn = (s + 1) % segs
        tmp.faces.new((ob_cap[sn], ob_cap[s], ib_cap[s], ib_cap[sn]))
        tmp.faces.new((ot_cap[s], ot_cap[sn], it_cap[sn], it_cap[s]))
    merge_into(bm, tmp)


def bm_sode_tier(bm, arm_center_x, y_top, height, r_top, r_bot, thick=0.065,
                 side_sign=1, arc_deg=165, segs=12):
    """Curved overlapping samurai Sode shoulder armor plate hugging the outer side of an arm (+X or -X)."""
    tmp = bmesh.new()
    half_arc = R(arc_deg * 0.5)
    o_top, o_bot, i_top, i_bot = [], [], [], []
    for s in range(segs + 1):
        ang = -half_arc + (s / segs) * (2.0 * half_arc)
        # side_sign=+1 -> centered on +X (Right Arm outer face); -1 -> centered on -X
        dx = side_sign * math.cos(ang)
        dz = math.sin(ang)
        o_top.append(tmp.verts.new(r2b(arm_center_x + dx * r_top, y_top, dz * r_top)))
        o_bot.append(tmp.verts.new(r2b(arm_center_x + dx * r_bot, y_top - height, dz * r_bot)))
        i_top.append(tmp.verts.new(r2b(arm_center_x + dx * (r_top - thick), y_top, dz * (r_top - thick))))
        i_bot.append(tmp.verts.new(r2b(arm_center_x + dx * (r_bot - thick), y_top - height, dz * (r_bot - thick))))
    for s in range(segs):
        tmp.faces.new((o_top[s], o_top[s + 1], o_bot[s + 1], o_bot[s]))
        tmp.faces.new((i_top[s + 1], i_top[s], i_bot[s], i_bot[s + 1]))
        tmp.faces.new((o_top[s + 1], o_top[s], i_top[s], i_top[s + 1]))
        tmp.faces.new((o_bot[s], o_bot[s + 1], i_bot[s + 1], i_bot[s]))
    # Close side ends
    tmp.faces.new((o_top[0], o_bot[0], i_bot[0], i_top[0]))
    tmp.faces.new((o_top[-1], i_top[-1], i_bot[-1], o_bot[-1]))
    merge_into(bm, tmp)


def bm_ribbon_framed(bm, pts_rbx, widths, side_dir_rbx, thick=0.03):
    """Controlled-orientation ribbon (ofuda, cloth tail, shide) with explicit width axis."""
    tmp = bmesh.new()
    pts = [r2b(*p) for p in pts_rbx]
    s_ref = r2b(*side_dir_rbx).normalized()
    n = len(pts)
    rows = []
    for i in range(n):
        p = pts[i]
        t = (pts[1] - pts[0]).normalized() if i == 0 else ((pts[-1] - pts[-2]).normalized() if i == n - 1 else (pts[i + 1] - pts[i - 1]).normalized())
        side = s_ref - t * s_ref.dot(t)
        if side.length < 1e-4:
            side = Vector((1, 0, 0)).cross(t)
        side.normalize()
        w = widths[i] * 0.5
        rows.append((tmp.verts.new(p - side * w), tmp.verts.new(p), tmp.verts.new(p + side * w)))
    for i in range(n - 1):
        for k in range(2):
            tmp.faces.new((rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k]))
    bmesh.ops.solidify(tmp, geom=list(tmp.faces), thickness=thick)
    merge_into(bm, tmp)


def bm_scythe_blade(bm, pts_rbx, widths, thicks, edge_dirs_rbx):
    """Broad-profile diamond-section scythe/reaper blade with explicit edge-plane direction
    so the blade width reads boldly from BOTH front and side views!"""
    pts = [r2b(*p) for p in pts_rbx]
    edirs = [r2b(*e).normalized() for e in edge_dirs_rbx]
    n = len(pts)
    rings = []
    for i in range(n):
        p = pts[i]
        t = (pts[1] - pts[0]).normalized() if i == 0 else ((pts[-1] - pts[-2]).normalized() if i == n - 1 else (pts[i + 1] - pts[i - 1]).normalized())
        # Project edge direction orthogonal to tangent
        chord = edirs[i] - t * edirs[i].dot(t)
        if chord.length < 1e-4:
            chord = Vector((0, 1, 0)).cross(t)
        chord.normalize()
        norm = t.cross(chord).normalized()
        w = widths[i]
        th = thicks[i]
        # Asymmetric diamond: thicker rounded spine (+chord*0.35), sharp thin cutting edge (-chord*0.65)
        rings.append((
            bm.verts.new(p - chord * (w * 0.65)),          # razor cutting edge
            bm.verts.new(p + chord * (w * 0.12) + norm * th),  # bevel face A
            bm.verts.new(p + chord * (w * 0.38)),          # blunt dorsal spine
            bm.verts.new(p + chord * (w * 0.12) - norm * th),  # bevel face B
        ))
    for i in range(n - 1):
        r0, r1 = rings[i], rings[i + 1]
        for j in range(4):
            jn = (j + 1) % 4
            bm.faces.new((r0[j], r0[jn], r1[jn], r1[j]))
    td = (pts[-1] - pts[-2]).normalized()
    tip = bm.verts.new(pts[-1] + td * (widths[-1] * 1.6 + 0.12))
    for j in range(4):
        bm.faces.new((rings[-1][j], rings[-1][(j + 1) % 4], tip))
    bm.faces.new(list(reversed(rings[0])))


# ==============================================================================
# 1. SP2_Brute_HQ — SHACKLED ONI JUGGERNAUT (Anom_Brute / Tank)
# ==============================================================================
def build_brute(mats, col):
    objs = []
    hy = 1.50

    # --- HEAD: Suji-bachi Iron Kabuto + Menpo War Mask + Ribbed Bronze Oni Horns ---
    bm_ha, bm_hb, bm_he = bmesh.new(), bmesh.new(), bmesh.new()

    # Domed iron kabuto helmet bowl crowning top/back of head (leaves subtle frame for UGC face)
    tmp_dome = bmesh.new()
    segs_u, segs_v = 18, 9
    grid = []
    for iv in range(segs_v):
        fv = iv / (segs_v - 1)  # 0 rim (y=1.68) .. 1 crown peak (y=2.24)
        phi = fv * (math.pi * 0.48)
        r_ring = 0.72 * math.cos(phi) + 0.04
        ly = 1.68 + math.sin(phi) * 0.56
        row = []
        for iu in range(segs_u):
            ang = math.tau * iu / segs_u
            # Slightly deeper front-to-back kabuto silhouette with raised suji ridge ribs
            rib = 1.0 + 0.032 * (math.cos(ang * 8.0) ** 4) * (1.0 - fv * 0.7)
            lx = math.sin(ang) * r_ring * 1.02 * rib
            lz = -math.cos(ang) * r_ring * 1.06 * rib + 0.04
            row.append(tmp_dome.verts.new(r2b(lx, ly, lz)))
        grid.append(row)
    for iv in range(segs_v - 1):
        for iu in range(segs_u):
            iun = (iu + 1) % segs_u
            tmp_dome.faces.new((grid[iv][iu], grid[iv][iun], grid[iv + 1][iun], grid[iv + 1][iu]))
    # Cap crown
    peak = tmp_dome.verts.new(r2b(0.0, 2.26, 0.04))
    for iu in range(segs_u):
        tmp_dome.faces.new((grid[-1][iu], grid[-1][(iu + 1) % segs_u], peak))
    bmesh.ops.solidify(tmp_dome, geom=list(tmp_dome.faces), thickness=0.055)
    merge_into(bm_ha, tmp_dome)

    # Flared brow peak (mabizashi) overhanging the eyes aggressively
    bm_wrap_plate(bm_ha, (0.0, hy + 0.24, -0.74), 1.38, 0.26, 0.06, curve_rad=0.82,
                  rot_deg=(-22, 0, 0), taper_top=0.92, taper_bot=1.08)
    # Swept bronze-rimmed cheek flaps (fukigaeshi) + neck guard (shikoro) plates in back
    for sx in (-1, 1):
        bm_box(bm_ha, (sx * 0.72, hy + 0.06, -0.34), (0.10, 0.48, 0.44), rot_deg=(0, sx * -18, sx * -16), bevel=0.025)
        bm_box(bm_hb, (sx * 0.76, hy + 0.06, -0.36), (0.04, 0.34, 0.30), rot_deg=(0, sx * -18, sx * -16), bevel=0.012)
    # 2-tier rear shikoro neck guard flaring down back of helmet
    for k in range(2):
        bm_wrap_plate(bm_ha, (0.0, hy - 0.14 - k * 0.20, 0.70 + k * 0.08),
                      1.48 + k * 0.16, 0.22, 0.05, curve_rad=0.90, rot_deg=(-18, 180, 0))

    # Sculpted curved Menpo jaw/cheek war mask (clear eye channel y=1.42..1.66)
    bm_wrap_plate(bm_ha, (0.0, hy - 0.26, -0.70), 1.24, 0.46, 0.065, curve_rad=0.72,
                  rot_deg=(12, 0, 0), taper_top=1.08, taper_bot=0.76)
    # Menpo bronze grille bars + Oni chin-plate + fierce upward bronze tusks!
    for k in range(3):
        bm_wrap_plate(bm_hb, (0.0, hy - 0.17 - k * 0.105, -0.755 + k * 0.015),
                      0.56 - k * 0.07, 0.045, 0.035, curve_rad=0.65, rot_deg=(12, 0, 0))
    for sx in (-1, 1):
        tusk_pts = [
            (sx * 0.24, hy - 0.34, -0.74),
            (sx * 0.28, hy - 0.24, -0.82),
            (sx * 0.23, hy - 0.10, -0.80),
        ]
        bm_tube(bm_hb, tusk_pts, [0.055, 0.042, 0.018], segs=8, taper_tip=True)

    # Central bronze Maedate crescent crest + kabuto crown ring
    bm_cyl(bm_hb, (0.0, 2.25, 0.04), 0.14, 0.09, 0.08, segs=12)
    crescent = [
        (-0.42, hy + 0.56, -0.76), (-0.22, hy + 0.36, -0.78),
        (0.0,   hy + 0.30, -0.80),
        (0.22,  hy + 0.36, -0.78), (0.42,  hy + 0.56, -0.76),
    ]
    bm_tube(bm_hb, crescent, [0.025, 0.055, 0.075, 0.055, 0.025], segs=8, flat_ratio=0.45)

    # Twin POWERFUL recurved ribbed Oni Horns (bronze-gilded)
    for sx in (-1, 1):
        bm_cyl(bm_hb, (sx * 0.42, hy + 0.48, -0.46), 0.15, 0.13, 0.10, segs=12, rot_deg=(28, sx * -24, sx * -25))
        hpts = [
            (sx * 0.44, hy + 0.50, -0.48),
            (sx * 0.64, hy + 0.68, -0.60),
            (sx * 0.84, hy + 0.94, -0.58),
            (sx * 0.92, hy + 1.24, -0.44),
            (sx * 0.86, hy + 1.54, -0.26),
        ]
        bm_tube(bm_hb, hpts, [0.13, 0.115, 0.092, 0.062, 0.026], segs=12,
                taper_tip=True, twist=sx * 2.0, ridge_amp=0.10, ridge_freq=5.0)

    # Twin fierce angled magma Oni eye slits (clearly visible under brow visor!)
    for sx in (-1, 1):
        bm_box(bm_he, (sx * 0.24, hy + 0.08, -0.72), (0.28, 0.085, 0.06), rot_deg=(0, sx * -16, sx * -14), bevel=0.015)

    objs += [
        add_mesh("Head_Armor",  bm_ha, mats["iron"],   col, smooth=True),
        add_mesh("Head_Bronze", bm_hb, mats["bronze"], col, smooth=True),
        add_mesh("Head_Eye",    bm_he, mats["magma"],  col, smooth=False),
    ]

    # --- TORSO: Containment Gorget, Sternum Seal, Back Reactor + 9 Obsidian Crystal Spires ---
    bm_ta, bm_tb, bm_tc, bm_tg = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()

    # Heavy forged containment yoke hugging upper collar/chest (leaves UGC shirt & chains clear below!)
    bm_wrap_plate(bm_ta, (0.0, 0.72, -0.57), 1.96, 0.48, 0.08, curve_rad=1.55, rot_deg=(-6, 0, 0), taper_bot=0.84)
    bm_wrap_plate(bm_ta, (0.0, 0.84, 0.56),  1.98, 0.44, 0.08, curve_rad=1.55, rot_deg=(-8, 180, 0))
    # Raised high samurai collar guard around neck
    bm_torus(bm_ta, (0.0, 0.98, 0.02), 0.76, 0.14, maj_segs=20, min_segs=10, squash_y=1.35)
    # Bolted bronze shoulder clamps connecting front yoke to rear reactor
    for sx in (-1, 1):
        strap_pts = [
            (sx * 0.62, 0.56, -0.60),
            (sx * 0.66, 0.96, -0.44),
            (sx * 0.68, 1.12,  0.00),
            (sx * 0.66, 0.98,  0.48),
            (sx * 0.60, 0.62,  0.64),
        ]
        bm_tube(bm_tb, strap_pts, [0.09, 0.10, 0.11, 0.10, 0.09], segs=8, flat_ratio=0.45)
        # Rivets on front yoke
        bm_cyl(bm_tb, (sx * 0.74, 0.76, -0.62), 0.065, 0.055, 0.07, segs=8, rot_deg=(90, 0, 0))
        bm_cyl(bm_tb, (sx * 0.38, 0.58, -0.64), 0.055, 0.045, 0.07, segs=8, rot_deg=(90, 0, 0))

    # Left shoulder iron-spike mini-pauldron (asymmetric balance to colossal right sode!)
    bm_sode_tier(bm_ta, -1.04, 1.06, 0.44, r_top=0.46, r_bot=0.62, thick=0.07, side_sign=-1, arc_deg=150, segs=10)
    bm_crystal_prism(bm_tc, (-1.42, 0.94, 0.04), (-0.82, 0.62, 0.12), 0.62, 0.12, sides=6)

    # Sternum bronze furnace-seal medallion + recessed magma eye-core
    bm_cyl(bm_tb, (0.0, 0.66, -0.64), 0.25, 0.21, 0.12, segs=12, rot_deg=(90, 0, 0))
    bm_sphere(bm_tg, (0.0, 0.66, -0.68), 0.14, 0.14, 0.08, segs=12, rings=8)

    # Breached Back Containment Reactor Housing (beveled octagonal iron armor + bronze frame)
    bm_box(bm_ta, (0.0, 0.10, 0.72), (1.56, 1.48, 0.44), rot_deg=(6, 0, 0), bevel=0.10)
    # Horizontal bronze containment bands wrapping the back reactor
    for y_band in (-0.36, 0.14, 0.60):
        bm_box(bm_tb, (0.0, y_band, 0.82), (1.66, 0.12, 0.34), rot_deg=(6, 0, 0), bevel=0.03)
    # 3 recessed mechanical cooling louver grilles with glowing magma vents INSIDE
    for k in range(3):
        yv = -0.18 + k * 0.26
        bm_box(bm_ta, (0.0, yv + 0.05, 0.96), (0.98, 0.055, 0.10), rot_deg=(-22, 0, 0), bevel=0.015)
        bm_box(bm_tg, (0.0, yv, 0.94), (0.82, 0.075, 0.06), rot_deg=(6, 0, 0), bevel=0.01)

    # 9 Sharp Faceted Obsidian Kegare Crystal Spires bursting asymmetrically from breached upper back!
    spires = [
        ((0.46,  0.80, 0.72), (0.48,  0.82, 0.46), 1.95, 0.24, (0.08, 0.14, 0.10)),
        ((0.06,  0.88, 0.78), (0.10,  0.88, 0.42), 1.72, 0.22, (0.00, 0.10, 0.08)),
        ((-0.38, 0.76, 0.74), (-0.42, 0.78, 0.44), 1.42, 0.19, (-0.08, 0.10, 0.06)),
        ((0.76,  0.46, 0.68), (0.72,  0.48, 0.50), 1.38, 0.18, (0.12, 0.04, 0.08)),
        ((-0.66, 0.42, 0.70), (-0.68, 0.42, 0.48), 1.15, 0.16, (-0.10, 0.04, 0.08)),
        ((0.30,  0.34, 0.86), (0.32,  0.32, 0.88), 1.02, 0.15, (0.04, 0.02, 0.12)),
        ((-0.24, 0.28, 0.86), (-0.28, 0.24, 0.90), 0.92, 0.14, (-0.04, 0.02, 0.10)),
        ((0.52, -0.08, 0.84), (0.52, -0.10, 0.84), 0.78, 0.13, (0.08, -0.04, 0.08)),
        ((-0.44,-0.12, 0.84), (-0.48,-0.12, 0.84), 0.72, 0.12, (-0.06, -0.04, 0.08)),
    ]
    for base, dvec, ln, rad, bnd in spires:
        bm_crystal_prism(bm_tc, base, dvec, ln, rad, sides=6, bend_rbx=bnd)
    # Glowing magma breach fissures nestled at the roots of the crystal cluster
    for base in [(0.42, 0.78, 0.82), (0.04, 0.86, 0.86), (-0.34, 0.74, 0.82), (0.64, 0.46, 0.80)]:
        bm_sphere(bm_tg, base, 0.17, 0.13, 0.13, segs=10, rings=6)

    objs += [
        add_mesh("Torso_Armor",   bm_ta, mats["iron"],     col, smooth=False),
        add_mesh("Torso_Bronze",  bm_tb, mats["bronze"],   col, smooth=True),
        add_mesh("Torso_Crystal", bm_tc, mats["obsidian"], col, smooth=False),
        add_mesh("Torso_Glow",    bm_tg, mats["magma"],    col, smooth=False),
    ]

    # --- RIGHT ARM (x=+1.5): 3-Tier Samurai Sode Pauldron + Sculpted Oni Siege Gauntlet & Curved Talons ---
    bm_ra, bm_rb, bm_rc, bm_rg = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()

    # 3-tier overlapping curved samurai Sode shoulder armor plates welded to Right Arm!
    for k in range(3):
        yt = 1.06 - k * 0.25
        rt = 0.66 + k * 0.055
        rb = 0.74 + k * 0.065
        bm_sode_tier(bm_ra, 1.50, yt, 0.31, r_top=rt, r_bot=rb, thick=0.075, side_sign=1, arc_deg=172, segs=12)
        # Bronze riveted trim bar along lower rim of each sode tier!
        bm_sode_tier(bm_rb, 1.50, yt - 0.25, 0.065, r_top=rb + 0.015, r_bot=rb + 0.025, thick=0.04, side_sign=1, arc_deg=168, segs=12)
    # Top shoulder dome cap + bronze rim ring + 2 faceted obsidian shoulder spikes
    bm_sphere(bm_ra, (1.56, 1.08, 0.0), 0.68, 0.36, 0.66, segs=14, rings=8)
    bm_torus(bm_rb, (1.56, 1.05, 0.0), 0.67, 0.042, maj_segs=16, min_segs=8)
    bm_crystal_prism(bm_rc, (1.84, 1.14, 0.08), (0.64, 0.74, 0.16), 0.86, 0.14, sides=6)
    bm_crystal_prism(bm_rc, (2.14, 0.68, -0.04), (0.90, 0.38, -0.08), 0.64, 0.11, sides=6)

    # Tapered, chamfered multi-plate Oni Siege Gauntlet enveloping forearm & fist!
    bm_cuff_shell(bm_ra, (1.54, -0.44, 0.0), rx_bot=0.76, rz_bot=0.76, rx_top=0.64, rz_top=0.64,
                  height=1.18, thick=0.14, segs=12, flare_out=0.14)
    # Flaring armored elbow shield fin
    bm_sode_tier(bm_ra, 1.54, 0.30, 0.32, r_top=0.80, r_bot=0.70, thick=0.075, side_sign=1, arc_deg=130, segs=10)
    # Heavy bronze cuff rings & reinforced knuckle bar around fist
    bm_torus(bm_rb, (1.54,  0.04, 0.0), 0.68, 0.075, maj_segs=16, min_segs=8)
    bm_torus(bm_rb, (1.54, -0.94, 0.0), 0.78, 0.085, maj_segs=16, min_segs=8)
    # Recessed vertical magma furnace-slit channel on outer & front gauntlet
    bm_box(bm_ra, (1.54, -0.46, -0.78), (0.34, 0.76, 0.10), bevel=0.02)
    bm_box(bm_rg, (1.54, -0.46, -0.81), (0.16, 0.62, 0.07), bevel=0.015)
    bm_box(bm_rg, (2.31, -0.46,  0.00), (0.07, 0.60, 0.18), bevel=0.015)
    # 3 obsidian dorsal spikes along outer forearm
    for k in range(3):
        bm_crystal_prism(bm_rc, (2.24, -0.10 - k * 0.28, 0.16), (0.86, -0.22, 0.34), 0.48 - k * 0.04, 0.10, sides=5)
    # 4 THICK, WICKEDLY CURVED ONI SIEGE TALONS (curving menacingly inward like a Tyrant claw!)
    for idx, zc in enumerate((-0.44, -0.15, 0.15, 0.44)):
        len_mod = 1.0 + (0.14 if idx in (1, 2) else 0.0)
        claw_pts = [
            (2.08, -0.92, zc),
            (2.14, -1.14, zc * 0.96),
            (1.98, -1.38 * len_mod, zc * 0.86),
            (1.66, -1.52 * len_mod, zc * 0.74),
        ]
        bm_tube(bm_rc, claw_pts, [0.105, 0.088, 0.062, 0.028], segs=8, taper_tip=True, flat_ratio=0.72)
    # Opposing curved thumb talon on front-inner knuckle
    thumb_pts = [
        (1.18, -0.92, -0.52),
        (1.08, -1.14, -0.60),
        (1.26, -1.34, -0.52),
    ]
    bm_tube(bm_rc, thumb_pts, [0.095, 0.072, 0.030], segs=8, taper_tip=True)

    objs += [
        add_mesh("RArm_Armor",   bm_ra, mats["gunmetal"], col, smooth=True),
        add_mesh("RArm_Bronze",  bm_rb, mats["bronze"],   col, smooth=True),
        add_mesh("RArm_Crystal", bm_rc, mats["obsidian"], col, smooth=False),
        add_mesh("RArm_Glow",    bm_rg, mats["magma"],    col, smooth=False),
    ]

    # --- LEFT ARM (x=-1.5): Forged Iron Prison Shackle + 4 Real Interlocked 3D Chain Links ---
    bm_la, bm_lb = bmesh.new(), bmesh.new()
    bm_cuff_shell(bm_la, (-1.50, -0.52, 0.0), rx_bot=0.62, rz_bot=0.62, rx_top=0.62, rz_top=0.62,
                  height=0.38, thick=0.11, segs=12)
    # Heavy bronze locking bolts + hinge lug
    bm_cyl(bm_lb, (-1.50, -0.52, -0.62), 0.085, 0.085, 0.14, segs=8, rot_deg=(90, 0, 0))
    bm_cyl(bm_lb, (-1.50, -0.52,  0.62), 0.085, 0.085, 0.14, segs=8, rot_deg=(90, 0, 0))
    bm_torus(bm_la, (-2.14, -0.52, 0.0), 0.15, 0.048, maj_segs=14, min_segs=8, rot_deg=(90, 0, 0))
    # 4 real alternating 3D torus chain links hanging down dramatically!
    for k in range(4):
        rot_y = 0 if (k % 2 == 0) else 90
        bm_torus(bm_la, (-2.22 - k * 0.05, -0.74 - k * 0.25, k * 0.04),
                 0.16, 0.045, maj_segs=14, min_segs=8, rot_deg=(90, rot_y, 8))

    objs += [
        add_mesh("LArm_Shackle", bm_la, mats["iron"],   col, smooth=True),
        add_mesh("LArm_Bronze",  bm_lb, mats["bronze"], col, smooth=True),
    ]
    return objs


# ==============================================================================
# 2. SP2_Gaki_HQ — KEGARE PLAGUE ALCHEMIST (Anom_Gaki / Spitter)
# ==============================================================================
def build_gaki(mats, col):
    objs = []
    hy = 1.50

    # --- HEAD: Contoured Plague Respirator Mask + Brass Goggles + Twin Filter Canisters ---
    bm_hm, bm_hb, bm_he = bmesh.new(), bmesh.new(), bmesh.new()

    # Smooth contoured rubber respirator hood hugging front/cheeks/chin cleanly (leaves top open for UGC Hair!)
    tmp_m = bmesh.new()
    segs_u, segs_v = 16, 12
    grid = []
    for iv in range(segs_v):
        fv = (iv / (segs_v - 1)) * 2.0 - 1.0  # -1 chin .. +1 brow
        row = []
        w_tap = 0.88 if fv > 0 else (0.72 + 0.18 * (1.0 + fv))
        for iu in range(segs_u):
            fu = (iu / (segs_u - 1)) * 2.0 - 1.0
            ang = fu * R(78)
            lx = math.sin(ang) * 0.68 * w_tap
            # Hugs front face cleanly around z=-0.62, wrapping back along sides to z=-0.20
            lz = -0.22 - math.cos(ang) * 0.48
            ly = hy - 0.04 + fv * 0.50
            # Protruding sculpted nose/snout mound in lower center
            snout = math.exp(-((fu / 0.42) ** 2 + ((fv + 0.28) / 0.42) ** 2)) * 0.20
            cheek = math.exp(-(((abs(fu) - 0.55) / 0.28) ** 2 + ((fv + 0.18) / 0.35) ** 2)) * 0.06
            lz -= (snout + cheek)
            row.append(tmp_m.verts.new(r2b(lx, ly, lz)))
        grid.append(row)
    for iv in range(segs_v - 1):
        for iu in range(segs_u - 1):
            tmp_m.faces.new((grid[iv][iu], grid[iv][iu + 1], grid[iv + 1][iu + 1], grid[iv + 1][iu]))
    bmesh.ops.solidify(tmp_m, geom=list(tmp_m.faces), thickness=0.055)
    merge_into(bm_hm, tmp_m)

    # Rubber wrap-around head retention straps hugging temples & lower back of head (clears UGC hair!)
    for y_st in (hy + 0.10, hy - 0.22):
        strap = []
        for i in range(13):
            a = R(-72) + (i / 12.0) * R(216)  # wraps around side -> back -> other side
            ang = R(72) + (i / 12.0) * R(216)
            strap.append((math.sin(ang) * 0.65, y_st, -math.cos(ang) * 0.65))
        bm_tube(bm_hm, strap, [0.045] * len(strap), segs=8, flat_ratio=0.45)

    # Twin bold beveled brass goggle housings + glowing toxic-jade glass lenses
    for sx in (-1, 1):
        gx, gy, gz = sx * 0.26, hy + 0.10, -0.78
        bm_cyl(bm_hb, (gx, gy, gz), 0.21, 0.19, 0.20, segs=18, rot_deg=(90, sx * -14, 0))
        bm_torus(bm_hb, (gx, gy, gz - 0.08), 0.19, 0.032, maj_segs=18, min_segs=8, rot_deg=(90, sx * -14, 0))
        bm_sphere(bm_he, (gx + sx * 0.01, gy, gz - 0.08), 0.155, 0.155, 0.075, segs=16, rings=8)
    # Brass nose-bridge clamp linking goggles
    bm_box(bm_hb, (0.0, hy + 0.11, -0.84), (0.16, 0.06, 0.06), bevel=0.015)

    # Central protruding respirator snout + circular brass intake valve + twin angled side canisters
    bm_cyl(bm_hm, (0.0, hy - 0.20, -0.92), 0.19, 0.15, 0.26, segs=16, rot_deg=(106, 0, 0))
    bm_torus(bm_hb, (0.0, hy - 0.24, -1.04), 0.145, 0.032, maj_segs=16, min_segs=8, rot_deg=(106, 0, 0))
    bm_cyl(bm_he, (0.0, hy - 0.24, -1.03), 0.11, 0.11, 0.04, segs=12, rot_deg=(106, 0, 0))
    for sx in (-1, 1):
        cx, cy, cz = sx * 0.44, hy - 0.26, -0.80
        bm_cyl(bm_hm, (cx, cy, cz), 0.17, 0.16, 0.28, segs=16, rot_deg=(82, sx * -46, 0))
        # Twin brass canister filter bands + end-cap grille
        bm_cyl(bm_hb, (cx + sx * 0.09, cy - 0.02, cz - 0.08), 0.178, 0.178, 0.06, segs=16, rot_deg=(82, sx * -46, 0))
        bm_cyl(bm_hb, (cx - sx * 0.06, cy + 0.02, cz + 0.06), 0.172, 0.172, 0.05, segs=16, rot_deg=(82, sx * -46, 0))

    # Short ribbed breathing hose tucking cleanly from beneath snout into collar
    hose_pts = [
        (0.0, hy - 0.34, -0.90),
        (0.0, hy - 0.48, -0.84),
        (0.0, hy - 0.60, -0.68),
    ]
    bm_tube(bm_hm, hose_pts, [0.09, 0.095, 0.085], segs=12, ridge_amp=0.10, ridge_freq=6.0)

    objs += [
        add_mesh("Head_Mask",  bm_hm, mats["rubber"], col, smooth=True),
        add_mesh("Head_Brass", bm_hb, mats["bronze"], col, smooth=True),
        add_mesh("Head_Eye",   bm_he, mats["acid"],   col, smooth=True),
    ]

    # --- TORSO: Leather Tactical Harness, Chest Regulator, Feed Pipes & Twin Domed Acid Tanks ---
    bm_tt, bm_tb, bm_th, bm_tg = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()

    # Fitted dark-leather tactical harness straps wrapping snugly over shoulders & waist
    for sx in (-1, 1):
        sh_pts = [
            (sx * 0.52, -0.58, -0.56),
            (sx * 0.54,  0.22, -0.57),
            (sx * 0.56,  0.96, -0.44),
            (sx * 0.56,  1.08,  0.00),
            (sx * 0.56,  0.96,  0.48),
            (sx * 0.54, -0.54,  0.56),
        ]
        bm_tube(bm_th, sh_pts, [0.09] * len(sh_pts), segs=8, flat_ratio=0.38)
        # Brass shoulder buckles on chest
        bm_box(bm_tb, (sx * 0.54, 0.48, -0.60), (0.20, 0.14, 0.07), bevel=0.018)
    # Waist utility harness belt + brass front buckle
    bm_cuff_shell(bm_th, (0.0, -0.56, 0.0), rx_bot=1.08, rz_bot=0.58, rx_top=1.08, rz_top=0.58,
                  height=0.24, thick=0.06, segs=16)
    bm_box(bm_tb, (0.0, -0.56, -0.60), (0.34, 0.28, 0.09), bevel=0.025)

    # Chest Pressure Manifold & Glowing Acid Gauge + Curved Overhead Copper Feed Pipes!
    bm_box(bm_tt, (0.0, 0.24, -0.60), (0.58, 0.52, 0.22), bevel=0.05)
    bm_cyl(bm_tb, (0.0, 0.24, -0.71), 0.19, 0.17, 0.08, segs=16, rot_deg=(90, 0, 0))
    bm_cyl(bm_tg, (0.0, 0.24, -0.74), 0.135, 0.135, 0.05, segs=14, rot_deg=(90, 0, 0))
    for sx in (-1, 1):
        pipe_pts = [
            (sx * 0.26, 0.34, -0.62),
            (sx * 0.36, 0.78, -0.56),
            (sx * 0.44, 1.12, -0.14),
            (sx * 0.46, 1.14,  0.46),
            (sx * 0.46, 0.92,  0.86),
        ]
        bm_tube(bm_tb, pipe_pts, [0.052, 0.052, 0.055, 0.055, 0.052], segs=10)

    # Heavy Steel Backpack Mounting Cradle Frame on Back
    bm_box(bm_tt, (0.0, 0.16, 0.62), (1.42, 1.38, 0.20), bevel=0.04)
    for yb in (-0.32, 0.64):
        bm_box(bm_tb, (0.0, yb, 0.76), (1.50, 0.12, 0.26), bevel=0.025)

    # TWIN PRESSURIZED BIO-ALCHEMICAL ACID CYLINDERS (Domed Caps, Brass Bands, Valve Wheels, Sight-Glass!)
    for sx in (-1, 1):
        tx, tz = sx * 0.46, 0.92
        # Main steel cylinder body (split above/below glass window so sight-glass reads clearly!)
        bm_cyl(bm_tt, (tx,  0.54, tz), 0.34, 0.34, 0.46, segs=18)
        bm_cyl(bm_tt, (tx, -0.34, tz), 0.34, 0.34, 0.42, segs=18)
        # Hemispherical domed top & bottom pressure caps
        bm_sphere(bm_tt, (tx,  0.76, tz), 0.34, 0.24, 0.34, segs=18, rings=8)
        bm_sphere(bm_tt, (tx, -0.54, tz), 0.34, 0.20, 0.34, segs=18, rings=8)
        # Central armored sight-glass chamber: glowing jade liquid core + 4 vertical steel cage bars!
        bm_cyl(bm_tg, (tx, 0.10, tz), 0.28, 0.28, 0.56, segs=16)
        for k in range(5):
            ang = R(-140) + k * R(70)
            bx = tx + math.sin(ang) * 0.32
            bz = tz + math.cos(ang) * 0.32
            bm_cyl(bm_tt, (bx, 0.10, bz), 0.032, 0.032, 0.60, segs=6)
        # 3 raised antique-brass compression bands around each tank
        for yb in (-0.42, -0.15, 0.36, 0.72):
            bm_torus(bm_tb, (tx, yb, tz), 0.345, 0.036, maj_segs=18, min_segs=8)
        # Top brass shutoff valve stem + 4-spoke pressure handwheel!
        bm_cyl(bm_tb, (tx, 1.04, tz), 0.075, 0.065, 0.20, segs=10)
        bm_torus(bm_tb, (tx, 1.14, tz), 0.17, 0.028, maj_segs=16, min_segs=6)
        bm_box(bm_tb, (tx, 1.14, tz), (0.32, 0.032, 0.032), bevel=0.006)
        bm_box(bm_tb, (tx, 1.14, tz), (0.032, 0.032, 0.32), bevel=0.006)
        # Side pressure gauge dial
        bm_cyl(bm_tb, (tx + sx * 0.33, 0.56, tz + 0.08), 0.11, 0.10, 0.08, segs=12, rot_deg=(0, sx * 75, 0))

    # Compact natural Kegare acid-crystal corrosion encrusting ONLY the ruptured upper-right valve flange!
    bm_crystal_prism(bm_tg, (0.64, 0.96, 1.00), (0.52, 0.78, 0.42), 0.44, 0.075, sides=6)
    bm_crystal_prism(bm_tg, (0.58, 0.88, 1.14), (0.34, 0.56, 0.78), 0.34, 0.062, sides=6)
    bm_crystal_prism(bm_tg, (0.72, 0.80, 0.94), (0.82, 0.48, 0.22), 0.30, 0.055, sides=6)

    objs += [
        add_mesh("Torso_Tanks",   bm_tt, mats["rust_steel"], col, smooth=True),
        add_mesh("Torso_Brass",   bm_tb, mats["bronze"],     col, smooth=True),
        add_mesh("Torso_Harness", bm_th, mats["leather"],    col, smooth=True),
        add_mesh("Torso_Glow",    bm_tg, mats["acid"],       col, smooth=True),
    ]

    # --- ARMS: Contoured Acid-Proof Forearm Gauntlets + Glass Ampoules + Brass Spray Nozzles ---
    for side, sx in (("RArm", 1), ("LArm", -1)):
        bm_ag, bm_ab, bm_ae = bmesh.new(), bmesh.new(), bmesh.new()
        ax = sx * 1.50
        bm_cuff_shell(bm_ag, (ax, -0.44, 0.0), rx_bot=0.60, rz_bot=0.60, rx_top=0.64, rz_top=0.64,
                      height=0.88, thick=0.09, segs=12)
        # Brass clamp cuffs top & bottom
        bm_torus(bm_ab, (ax, -0.04, 0.0), 0.63, 0.048, maj_segs=16, min_segs=8)
        bm_torus(bm_ab, (ax, -0.82, 0.0), 0.59, 0.048, maj_segs=16, min_segs=8)
        # Outer-mounted cylindrical acid ampoule vial + brass end-ferrules + wrist spray nozzle!
        vx = ax + sx * 0.68
        bm_cyl(bm_ae, (vx, -0.38, -0.04), 0.115, 0.115, 0.46, segs=14)
        bm_cyl(bm_ab, (vx, -0.14, -0.04), 0.135, 0.135, 0.09, segs=14)
        bm_cyl(bm_ab, (vx, -0.62, -0.04), 0.135, 0.135, 0.10, segs=14)
        # Tapered brass sprayer nozzle pointing down-forward past wrist
        noz_pts = [
            (vx, -0.66, -0.04),
            (vx - sx * 0.04, -0.92, -0.14),
            (vx - sx * 0.08, -1.16, -0.26),
        ]
        bm_tube(bm_ab, noz_pts, [0.068, 0.052, 0.036], segs=10)
        bm_sphere(bm_ae, (vx - sx * 0.08, -1.18, -0.27), 0.038, 0.038, 0.038, segs=8, rings=6)

        objs += [
            add_mesh(f"{side}_Gauntlet", bm_ag, mats["rubber"], col, smooth=True),
            add_mesh(f"{side}_Brass",    bm_ab, mats["bronze"], col, smooth=True),
            add_mesh(f"{side}_Glow",     bm_ae, mats["acid"],   col, smooth=True),
        ]
    return objs


# ==============================================================================
# 3. SP2_Screamer_HQ — CRACKED PORCELAIN HANNYA ONRYO (Anom_Screamer)
# ==============================================================================
def hannya_surface_pt(fu, fv, hy=1.50):
    """Parametric sculpted Noh/Hannya mask surface point in Roblox coords.
    fu in [-1, 1] (left..right), fv in [-1, 1] (chin..forehead).
    Used for mask mesh AND exact surface-offset eyes, fangs, & gold kintsugi veins!"""
    w_tap = (0.78 + 0.22 * (1.0 - fv * fv)) if fv >= 0 else (0.52 + 0.48 * (1.0 - fv * fv))
    ang = fu * R(74)
    lx = math.sin(ang) * (0.68 * w_tap)
    ly = hy + 0.02 + fv * 0.64
    # Base Noh mask curve hugging R6 front face (z=-0.59) cleanly back toward temples (z=-0.34)
    lz = -0.34 - math.cos(ang) * 0.42
    # Sculpted Hannya facial relief:
    # 1) Angry furrowed V-brow ridge
    brow_y = 0.28 + 0.14 * abs(fu)
    brow = math.exp(-((fv - brow_y) / 0.14) ** 2) * (1.0 - 0.35 * abs(fu)) * 0.095
    # 2) High prominent Noh cheekbones
    cheek = math.exp(-(((abs(fu) - 0.48) / 0.24) ** 2 + ((fv + 0.04) / 0.24) ** 2)) * 0.095
    # 3) Crisp sculpted nose bridge & tip
    nose = math.exp(-((fu / 0.14) ** 2)) * math.exp(-(((fv - 0.02) / 0.24) ** 2)) * 0.135
    # 4) Deep recessed almond eye sockets (pushed inward so eyes gleam cleanly inside them!)
    eye_y = 0.14 + 0.09 * abs(fu)
    socket = math.exp(-(((abs(fu) - 0.34) / 0.16) ** 2 + ((fv - eye_y) / 0.11) ** 2)) * 0.075
    # 5) Wide grimacing wailing mouth recess + raised upper/lower lip ridge
    mouth_hole = math.exp(-((fu / 0.40) ** 2 + ((fv + 0.48) / 0.18) ** 2)) * 0.085
    lip_rim = math.exp(-((fu / 0.48) ** 2 + ((fv + 0.30) / 0.09) ** 2)) * 0.055
    chin = math.exp(-((fu / 0.28) ** 2 + ((fv + 0.80) / 0.18) ** 2)) * 0.065
    lz = lz - brow - cheek - nose - lip_rim - chin + socket + mouth_hole
    return (lx, ly, lz)


def build_screamer(mats, col):
    objs = []
    hy = 1.50

    # --- HEAD: Sculpted Porcelain Hannya Mask + Gold Kintsugi Veins + Recurved Horns + Glowing Cyan Eyes ---
    bm_hm, bm_hg, bm_he = bmesh.new(), bmesh.new(), bmesh.new()

    tmp_m = bmesh.new()
    segs_u, segs_v = 22, 16
    grid = []
    for iv in range(segs_v):
        fv = (iv / (segs_v - 1)) * 2.0 - 1.0
        row = []
        for iu in range(segs_u):
            fu = (iu / (segs_u - 1)) * 2.0 - 1.0
            px, py, pz = hannya_surface_pt(fu, fv, hy)
            row.append(tmp_m.verts.new(r2b(px, py, pz)))
        grid.append(row)
    for iv in range(segs_v - 1):
        for iu in range(segs_u - 1):
            tmp_m.faces.new((grid[iv][iu], grid[iv][iu + 1], grid[iv + 1][iu + 1], grid[iv + 1][iu]))
    bmesh.ops.solidify(tmp_m, geom=list(tmp_m.faces), thickness=0.055)
    merge_into(bm_hm, tmp_m)

    # 4 Sharp Sculpted Porcelain Hannya Fangs framing the wailing mouth!
    for sx in (-1, 1):
        ux, uy, uz = hannya_surface_pt(sx * 0.24, -0.34, hy)
        bm_tube(bm_hm, [(ux, uy, uz - 0.02), (ux * 0.96, uy - 0.12, uz - 0.05)], [0.036, 0.012], segs=6, taper_tip=True)
        lx, ly, lz = hannya_surface_pt(sx * 0.20, -0.62, hy)
        bm_tube(bm_hm, [(lx, ly, lz - 0.02), (lx * 0.96, ly + 0.10, lz - 0.05)], [0.032, 0.012], segs=6, taper_tip=True)

    # Silk/gold cord tying mask cleanly behind ears (leaves UGC hair completely unobstructed!)
    cord = []
    for i in range(13):
        ang = R(74) + (i / 12.0) * R(212)
        cord.append((math.sin(ang) * 0.64, hy + 0.06, -math.cos(ang) * 0.64))
    bm_tube(bm_hg, cord, [0.026] * len(cord), segs=6)

    # UNMISTAKABLE Glowing Ice-Cyan Almond Eyes & Wailing Mouth (surface-tracked -0.045 in front of socket!)
    for sx in (-1, 1):
        eye_pts = []
        for k in range(5):
            t = k / 4.0
            fu = sx * (0.18 + t * 0.34)
            fv = 0.12 + t * 0.11 + math.sin(t * math.pi) * 0.03
            ex, ey, ez = hannya_surface_pt(fu, fv, hy)
            eye_pts.append((ex, ey, ez - 0.048))
        bm_tube(bm_he, eye_pts, [0.022, 0.056, 0.064, 0.052, 0.020], segs=8, flat_ratio=0.65)
    # Glowing cyan grimacing wailing mouth interior (curved crescent right in mouth recess!)
    mouth_pts = []
    for k in range(7):
        fu = -0.36 + (k / 6.0) * 0.72
        fv = -0.49 + 0.06 * (fu * fu / 0.12)
        mx, my, mz = hannya_surface_pt(fu, fv, hy)
        mouth_pts.append((mx, my, mz - 0.040))
    bm_tube(bm_he, mouth_pts, [0.032, 0.074, 0.096, 0.104, 0.096, 0.074, 0.032], segs=8, flat_ratio=0.72)

    # Raised Shimmering Gold Kintsugi Cracks (surface-tracked -0.024 OUTSIDE porcelain mask!)
    kintsugi_paths = [
        [(0.06, 0.90), (0.02, 0.64), (-0.12, 0.42), (-0.26, 0.24), (-0.42, 0.02), (-0.54, -0.26)],
        [(0.02, 0.64), (0.20, 0.50), (0.44, 0.38)],
        [(0.34, -0.06), (0.50, -0.24), (0.62, -0.50)],
        [(-0.26, 0.24), (-0.08, 0.12), (0.04, -0.14)],
    ]
    for path in kintsugi_paths:
        pts3 = []
        for fu, fv in path:
            kx, ky, kz = hannya_surface_pt(fu, fv, hy)
            pts3.append((kx, ky, kz - 0.024))
        bm_tube(bm_hg, pts3, [0.020] * len(pts3), segs=6)

    # Graceful Sculpted Recurved Hannya Horns (porcelain base + gilded tips & gold base ferrules!)
    for sx in (-1, 1):
        hx0, hy0, hz0 = hannya_surface_pt(sx * 0.46, 0.72, hy)
        bm_cyl(bm_hg, (hx0, hy0, hz0 + 0.02), 0.105, 0.090, 0.08, segs=12, rot_deg=(24, sx * -20, sx * -22))
        horn_base = [
            (hx0, hy0, hz0 + 0.02),
            (sx * 0.44, hy + 0.68, -0.68),
            (sx * 0.52, hy + 0.96, -0.58),
        ]
        bm_tube(bm_hm, horn_base, [0.088, 0.072, 0.056], segs=10)
        horn_tip = [
            (sx * 0.52, hy + 0.96, -0.58),
            (sx * 0.48, hy + 1.24, -0.44),
            (sx * 0.34, hy + 1.44, -0.34),
        ]
        bm_tube(bm_hg, horn_tip, [0.056, 0.040, 0.016], segs=10, taper_tip=True)

    objs += [
        add_mesh("Head_Mask", bm_hm, mats["porcelain"], col, smooth=True),
        add_mesh("Head_Gold", bm_hg, mats["gold"],      col, smooth=True),
        add_mesh("Head_Eye",  bm_he, mats["cyan"],      col, smooth=True),
    ]

    # --- TORSO: Dual-Strand Braided Shimenawa Collar + Shide + 5-Bell Shrine Halo + 6 Fanning Ofuda ---
    bm_tr, bm_tg, bm_to, bm_te = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()

    # Dual intertwined braided Shimenawa sacred rope collar hugging shoulders/chest
    for phase in (0.0, math.pi):
        rope_pts, rope_r = [], []
        segs = 32
        for i in range(segs):
            a = math.tau * i / segs
            # Thickest across front sternum (a ~ 0 -> z = -0.66), slender behind neck (z = +0.62)
            front_w = 0.5 + 0.5 * math.cos(a)
            tw_r = 0.042 * (0.65 + 0.45 * front_w)
            tw_a = a * 7.0 + phase
            rx = math.sin(a) * (0.98 + math.cos(tw_a) * tw_r)
            rz = -math.cos(a) * (0.66 + math.cos(tw_a) * tw_r)
            ry = 0.90 - front_w * 0.16 + math.sin(tw_a) * tw_r
            rope_pts.append((rx, ry, rz))
            rope_r.append(0.082 + 0.052 * front_w)
        bm_tube(bm_tr, rope_pts, rope_r, segs=8, closed_loop=True)

    # 3 Crisp Zig-Zag Folded White Paper Shide Shrine Streamers hanging from front shimenawa!
    for sx_off, dy in ((-0.46, 0.02), (0.0, -0.05), (0.46, 0.02)):
        shide_pts = [
            (sx_off, 0.72 + dy, -0.70),
            (sx_off + 0.06, 0.54 + dy, -0.73),
            (sx_off - 0.05, 0.36 + dy, -0.72),
            (sx_off + 0.04, 0.16 + dy, -0.70),
        ]
        bm_ribbon_framed(bm_to, shide_pts, [0.14, 0.16, 0.14, 0.09], (1, 0, 0), thick=0.022)

    # Sculpted Antique-Gold Shrine Yoke Bracket behind upper shoulders (anchors halo + ofuda cleanly!)
    yoke_pts = [
        (-1.12, 0.68, 0.62),
        (-0.56, 0.84, 0.60),
        (0.0,   0.92, 0.62),
        (0.56,  0.84, 0.60),
        (1.12,  0.68, 0.62),
    ]
    bm_tube(bm_tg, yoke_pts, [0.06, 0.085, 0.10, 0.085, 0.06], segs=10)
    # Decorative gold shrine diamond knot anchoring yoke cleanly to back (no stray stub behind head!)
    bm_box(bm_tg, (0.0, 0.90, 0.64), (0.24, 0.24, 0.12), rot_deg=(0, 0, 45), bevel=0.02)
    bm_tube(bm_tg, [(0.0, 0.56, 0.58), (0.0, 0.90, 0.62)], [0.055, 0.075], segs=8)
    # Twin gracefully arched gold struts anchoring halo arch legs directly into the shoulder yoke!
    for sx in (-1, 1):
        bm_tube(bm_tg, [(sx * 0.72, 0.82, 0.62), (sx * 1.12, 1.02, 0.68), (sx * 1.38, 1.14, 0.72)],
                [0.058, 0.052, 0.046], segs=8)

    # Double-Rimmed Antique-Gold Shrine Halo Arch behind head/shoulders + 5 Spherical Slotted Suzu Bells!
    h_cy, h_cz, h_rad = 1.48, 0.72, 1.50
    for rad_off, thick_r in ((0.0, 0.062), (-0.16, 0.032)):
        arch_pts = []
        for i in range(25):
            ang = R(-102) + (i / 24.0) * R(204)
            arch_pts.append((math.sin(ang) * (h_rad + rad_off), h_cy + math.cos(ang) * (h_rad + rad_off), h_cz))
        bm_tube(bm_tg, arch_pts, [thick_r] * len(arch_pts), segs=10)
    # Ornamental curled end-scrolls at tips of halo arch
    for sx in (-1, 1):
        bm_torus(bm_tg, (sx * 1.52, h_cy - 0.34, h_cz), 0.12, 0.036, maj_segs=14, min_segs=8, rot_deg=(90, 0, 0))

    # 5 Sculpted Spherical Bronze Suzu Shrine Bells with Equatorial Ridges & Glowing Cyan Core Wisps!
    for b_deg in (-68, -34, 0, 34, 68):
        ang = R(b_deg)
        bx = math.sin(ang) * (h_rad - 0.16)
        by = h_cy + math.cos(ang) * (h_rad - 0.16)
        # Hanging loop + bell sphere + equatorial band + cyan chime glow inside lower bell!
        bm_cyl(bm_tg, (bx, by - 0.06, h_cz), 0.025, 0.025, 0.14, segs=6)
        bm_sphere(bm_tg, (bx, by - 0.22, h_cz), 0.145, 0.155, 0.145, segs=14, rings=10)
        bm_torus(bm_tg, (bx, by - 0.22, h_cz), 0.152, 0.026, maj_segs=14, min_segs=6)
        bm_sphere(bm_te, (bx, by - 0.32, h_cz), 0.065, 0.055, 0.065, segs=10, rings=6)

    # 6 Dynamically Curved Fluttering Ofuda Spirit Talismans fanning like ritual wings from back yoke!
    ofuda_cfg = [
        (-1.02, -0.38, 1.38, 0.26,  0.14),
        (-0.62, -0.18, 1.52, 0.28,  0.08),
        (-0.22, -0.05, 1.44, 0.26,  0.03),
        ( 0.22,  0.05, 1.44, 0.26, -0.03),
        ( 0.62,  0.18, 1.52, 0.28, -0.08),
        ( 1.02,  0.38, 1.38, 0.26, -0.14),
    ]
    for ox, fan_x, ln, wid, tilt in ofuda_cfg:
        y0 = 0.78 - abs(ox) * 0.12
        z0 = 0.66
        pts = []
        for k in range(6):
            u = k / 5.0
            wave = math.sin(u * math.pi * 1.4 + ox * 1.6) * 0.10
            pts.append((ox + fan_x * (u ** 1.15), y0 - ln * u, z0 + 0.10 * u + wave))
        bm_ribbon_framed(bm_to, pts, [wid] * len(pts), (1, tilt, 0.15 * (-1 if ox > 0 else 1)), thick=0.026)
        # Gold clasp fastener at top of each ofuda
        bm_box(bm_tg, (ox, y0 + 0.02, z0 + 0.02), (wid + 0.06, 0.09, 0.08), bevel=0.015)
        # Luminous vertical cyan spirit-seal rune line down center of each ofuda!
        glow_pts = [(p[0], p[1], p[2] + 0.022) for p in pts[1:5]]
        bm_tube(bm_te, glow_pts, [0.032, 0.042, 0.038, 0.024], segs=6, flat_ratio=0.5)

    objs += [
        add_mesh("Torso_Rope",  bm_tr, mats["rope"],  col, smooth=True),
        add_mesh("Torso_Gold",  bm_tg, mats["gold"],  col, smooth=True),
        add_mesh("Torso_Ofuda", bm_to, mats["ofuda"], col, smooth=True),
        add_mesh("Torso_Glow",  bm_te, mats["cyan"],  col, smooth=True),
    ]

    # --- ARMS: Gilded Shrine Wrist Bracers + Graceful Curved Porcelain Spirit-Claws ---
    for side, sx in (("RArm", 1), ("LArm", -1)):
        bm_ac, bm_al = bmesh.new(), bmesh.new()
        ax = sx * 1.50
        bm_cuff_shell(bm_ac, (ax, -0.60, 0.0), rx_bot=0.58, rz_bot=0.58, rx_top=0.61, rz_top=0.61,
                      height=0.56, thick=0.075, segs=12)
        bm_torus(bm_ac, (ax, -0.34, 0.0), 0.62, 0.046, maj_segs=16, min_segs=8)
        bm_torus(bm_ac, (ax, -0.86, 0.0), 0.59, 0.046, maj_segs=16, min_segs=8)
        # 4 graceful curved elongated porcelain spirit-claws (clearly readable at gameplay range!)
        for idx, zc in enumerate((-0.34, -0.11, 0.11, 0.34)):
            cl = 0.72 + (0.14 if idx in (1, 2) else 0.0)
            cpts = [
                (ax + sx * 0.42, -0.94, zc),
                (ax + sx * 0.48, -0.94 - cl * 0.38, zc * 1.06 - 0.06),
                (ax + sx * 0.34, -0.94 - cl * 0.76, zc * 1.02 - 0.14),
                (ax + sx * 0.14, -0.94 - cl,        zc * 0.94 - 0.16),
            ]
            bm_tube(bm_al, cpts, [0.056, 0.046, 0.032, 0.014], segs=8, taper_tip=True)
        objs += [
            add_mesh(f"{side}_Cuff",  bm_ac, mats["gold"],      col, smooth=True),
            add_mesh(f"{side}_Claws", bm_al, mats["porcelain"], col, smooth=True),
        ]
    return objs


# ==============================================================================
# 4. SP2_Crawler_HQ — HARROWED SCYTHE-STALKER (Anom_Crawler)
# ==============================================================================
def build_crawler(mats, col):
    objs = []
    hy = 1.50

    # --- HEAD: Predatory Swept-Back Obsidian Half-Helm + Cheek Fins + Jaw-Muzzle + Crimson Eyes ---
    bm_hv, bm_he = bmesh.new(), bmesh.new()

    # Angular swept-back predatory brow visor hugging front face (top open for UGC Short Black Hair!)
    bm_wrap_plate(bm_hv, (0.0, hy + 0.16, -0.66), 1.32, 0.42, 0.075, curve_rad=0.72,
                  rot_deg=(-16, 0, 0), taper_top=1.08, taper_bot=0.90)
    # Sharp swept-back temple/cheek ear-fins flanking the head
    for sx in (-1, 1):
        fin_pts = [
            (sx * 0.62, hy + 0.14, -0.44),
            (sx * 0.76, hy + 0.22,  0.04),
            (sx * 0.82, hy + 0.36,  0.54),
        ]
        bm_scythe_blade(bm_hv, fin_pts, [0.30, 0.26, 0.10], [0.04, 0.035, 0.015],
                        [(0, 1, 0), (0, 1, 0), (0, 1, 0)])
    # Gaunt ribbed obsidian lower jaw-muzzle
    bm_wrap_plate(bm_hv, (0.0, hy - 0.30, -0.68), 1.04, 0.36, 0.065, curve_rad=0.62,
                  rot_deg=(18, 0, 0), taper_top=1.05, taper_bot=0.68)
    # Razor slanted glowing crimson predator slit eyes
    for sx in (-1, 1):
        bm_box(bm_he, (sx * 0.25, hy + 0.04, -0.71), (0.32, 0.085, 0.065),
               rot_deg=(0, sx * -18, sx * -20), bevel=0.014)

    objs += [
        add_mesh("Head_Visor", bm_hv, mats["obsidian"], col, smooth=False),
        add_mesh("Head_Eye",   bm_he, mats["crimson"],  col, smooth=False),
    ]

    # --- TORSO: 7 Swept-Back Dorsal Spine Blades + Bone Rib-Braces + Iron Girdle + 360 Tattered Shroud ---
    bm_ts, bm_tr, bm_tc, bm_tg = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()

    # Articulated dorsal spine ridge + 7 prominent razor-sharp swept-back obsidian spine fins!
    bm_tube(bm_ts, [(0, -0.82, 0.56), (0, 0.08, 0.60), (0, 0.96, 0.54)], [0.14, 0.17, 0.13], segs=8)
    for k in range(7):
        u = k / 6.0
        sy = -0.64 + u * 1.58
        arch = math.sin(u * math.pi)
        ln = 0.52 + 0.54 * arch
        sp_pts = [
            (0.0, sy, 0.56),
            (0.0, sy + 0.12 + 0.16 * u, 0.56 + ln * 0.55),
            (0.0, sy + 0.26 + 0.28 * u, 0.56 + ln),
        ]
        bm_scythe_blade(bm_ts, sp_pts, [0.22 + 0.08 * arch, 0.18 + 0.06 * arch, 0.07],
                        [0.05, 0.04, 0.016], [(0, 1, 0)] * 3)
        # Pulsing crimson neural vertebra node nestled at base of each spine fin
        bm_sphere(bm_tg, (0.0, sy - 0.04, 0.66), 0.068, 0.055, 0.065, segs=8, rings=6)

    # 3 pairs of sleek sculpted aged-bone / iron rib-braces hugging sides & upper front torso
    for k in range(3):
        ry = 0.56 - k * 0.38
        rad_r = 0.068 - k * 0.008
        for sx in (-1, 1):
            rpts = [
                (sx * 0.14, ry + 0.04,  0.58),
                (sx * 0.84, ry + 0.02,  0.52),
                (sx * 1.12, ry - 0.04,  0.00),
                (sx * 0.90, ry - 0.10, -0.52),
                (sx * 0.22, ry - 0.14, -0.58),
            ]
            bm_tube(bm_tr, rpts, [rad_r, rad_r * 1.1, rad_r * 1.1, rad_r, rad_r * 0.65],
                    segs=8, taper_tip=True, flat_ratio=0.58)

    # Forged obsidian waist girdle + central crimson seal clasp
    bm_cuff_shell(bm_ts, (0.0, -0.92, 0.0), rx_bot=1.12, rz_bot=0.64, rx_top=1.08, rz_top=0.60,
                  height=0.30, thick=0.08, segs=16)
    bm_box(bm_tg, (0.0, -0.92, -0.66), (0.36, 0.12, 0.07), bevel=0.018)

    # 14 OVERLAPPING 360-DEGREE SWEEPING TATTERED CHARCOAL SHROUD TAILS (hides legless cutoff from all angles!)
    n_tails = 14
    for i in range(n_tails):
        ang = math.tau * i / n_tails
        ca, sa = math.cos(ang), math.sin(ang)
        # Rear & side tails sweep longer and slightly backward like a drifting wraith!
        is_back = 0.5 * (1.0 + ca)  # 1 at back (+Z), 0 at front (-Z)
        x0 = sa * 1.04
        z0 = ca * 0.58
        ln = 0.78 + 0.66 * is_back + (0.18 if i % 2 == 0 else 0.0)
        wid = 0.42 if (i % 2 == 0) else 0.34
        pts = []
        for k in range(6):
            u = k / 5.0
            flare = 1.0 + 0.28 * u
            drift_z = 0.38 * (u * u) + 0.12 * math.sin(u * math.pi + i)
            pts.append((x0 * flare + sa * 0.10 * u, -0.96 - ln * u, z0 * flare + drift_z))
        # Ribbon width tangent to waist circle!
        tan_dir = (ca, 0.0, -sa)
        bm_ribbon_framed(bm_tc, pts, [wid, wid * 0.92, wid * 0.78, wid * 0.58, wid * 0.32, 0.05],
                         tan_dir, thick=0.036)

    objs += [
        add_mesh("Torso_Spine",  bm_ts, mats["obsidian"], col, smooth=False),
        add_mesh("Torso_Ribs",   bm_tr, mats["bone"],     col, smooth=True),
        add_mesh("Torso_Shroud", bm_tc, mats["cloth"],    col, smooth=True),
        add_mesh("Torso_Glow",   bm_tg, mats["crimson"],  col, smooth=False),
    ]

    # --- BOTH ARMS: Contoured Vambraces + COLOSSAL Broad-Section Twin Curved Mantis Scythe Blades! ---
    for side, sx in (("RArm", 1), ("LArm", -1)):
        bm_ab, bm_as, bm_ag = bmesh.new(), bmesh.new(), bmesh.new()
        ax = sx * 1.50

        # Tapered dark-obsidian forearm vambrace + flared elbow guard spur
        bm_cuff_shell(bm_ab, (ax, -0.36, 0.0), rx_bot=0.60, rz_bot=0.60, rx_top=0.65, rz_top=0.65,
                      height=1.18, thick=0.10, segs=12, flare_out=0.08)
        # Elbow blade-fin jutting cleanly outward-upward
        el_pts = [
            (ax + sx * 0.60, 0.14, 0.08),
            (ax + sx * 0.88, 0.38, 0.24),
            (ax + sx * 1.06, 0.58, 0.38),
        ]
        bm_scythe_blade(bm_ab, el_pts, [0.24, 0.18, 0.06], [0.045, 0.032, 0.015],
                        [(0, 0, -1)] * 3)
        # Bright recessed crimson energy-channel strip down outer vambrace
        bm_box(bm_ag, (ax + sx * 0.67, -0.38, -0.02), (0.06, 0.84, 0.14), bevel=0.014)

        # COLOSSAL CURVED MANTIS / KUSARIGAMA SCYTHE BLADE fused along outer forearm!
        # Sweeps dramatically outward, down, and hooks forward-inward so silhouette is 100% lethal
        # from BOTH front and side views!
        scythe_pts = [
            (ax + sx * 0.62,  0.10, -0.10),
            (ax + sx * 0.78, -0.44, -0.22),
            (ax + sx * 0.84, -1.04, -0.40),
            (ax + sx * 0.68, -1.62, -0.66),
            (ax + sx * 0.34, -2.08, -0.88),
            (ax - sx * 0.08, -2.36, -0.96),
        ]
        # Edge plane angled 45 deg between inward (-sx) and forward (-Z) so blade reads wide from EVERY camera!
        edirs = [
            (-sx * 0.65, 0.0, -0.76),
            (-sx * 0.65, 0.0, -0.76),
            (-sx * 0.72, 0.10, -0.68),
            (-sx * 0.78, 0.25, -0.58),
            (-sx * 0.74, 0.42, -0.52),
            (-sx * 0.64, 0.56, -0.52),
        ]
        bm_scythe_blade(bm_as, scythe_pts,
                        widths=[0.30, 0.38, 0.42, 0.36, 0.24, 0.10],
                        thicks=[0.065, 0.072, 0.068, 0.055, 0.038, 0.018],
                        edge_dirs_rbx=edirs)
        # Secondary wicked inner serrated barb claw midway down the blade
        barb_pts = [
            (ax + sx * 0.64, -1.10, -0.46),
            (ax + sx * 0.36, -1.24, -0.60),
            (ax + sx * 0.16, -1.22, -0.68),
        ]
        bm_scythe_blade(bm_as, barb_pts, [0.16, 0.12, 0.04], [0.032, 0.024, 0.012],
                        [(0, 1, 0)] * 3)
        # Glowing crimson edge-vein embedded near hilt of scythe blade
        vein_pts = [
            (ax + sx * 0.76, -0.42, -0.22),
            (ax + sx * 0.80, -0.98, -0.38),
            (ax + sx * 0.66, -1.48, -0.58),
        ]
        bm_tube(bm_ag, vein_pts, [0.028, 0.026, 0.016], segs=6)

        objs += [
            add_mesh(f"{side}_Bracer", bm_ab, mats["obsidian"], col, smooth=True),
            add_mesh(f"{side}_Blade",  bm_as, mats["steel"],    col, smooth=False),
            add_mesh(f"{side}_Glow",   bm_ag, mats["crimson"],  col, smooth=False),
        ]
    return objs


# ==============================================================================
# R6 REFERENCE MANNEQUIN (FOR STUDIO QA SHEET ONLY — NEVER EXPORTED!)
# ==============================================================================
def build_r6_mannequin(mats, col, hide_legs=False):
    bm_skin, bm_cloth = bmesh.new(), bmesh.new()
    bm_box(bm_skin, (0.0, 1.50, 0.0), (1.16, 1.16, 1.16), bevel=0.14)
    bm_box(bm_cloth, (0.0, 0.0, 0.0), (1.98, 1.98, 0.98), bevel=0.06)
    bm_box(bm_cloth, (1.50, 0.0, 0.0), (0.98, 1.98, 0.98), bevel=0.06)
    bm_box(bm_cloth, (-1.50, 0.0, 0.0), (0.98, 1.98, 0.98), bevel=0.06)
    if not hide_legs:
        bm_box(bm_cloth, (0.50, -2.0, 0.0), (0.98, 1.98, 0.98), bevel=0.06)
        bm_box(bm_cloth, (-0.50, -2.0, 0.0), (0.98, 1.98, 0.98), bevel=0.06)
    return [
        add_mesh("Mann_Head", bm_skin,  mats["mann_skin"],  col, smooth=True),
        add_mesh("Mann_Body", bm_cloth, mats["mann_cloth"], col, smooth=True),
    ]


def export_clean_glb(filename, build_fn):
    """Build each zombie inside a 100% fresh empty scene -> guaranteed zero .001 suffixes!"""
    clear_scene()
    mats = make_materials()
    col = bpy.context.scene.collection
    objs = build_fn(mats, col)

    bpy.ops.object.select_all(action='DESELECT')
    total_tris = 0
    max_tris = 0
    max_name = ""
    for o in objs:
        o.select_set(True)
        mesh_tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
        total_tris += mesh_tris
        if mesh_tris > max_tris:
            max_tris = mesh_tris
            max_name = o.name
    out_path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format='GLB',
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials='EXPORT',
    )
    print(f"[Exported] {filename}: {len(objs)} meshes, {total_tris} tris total (max mesh: {max_name} = {max_tris} tris)")
    return out_path


def render_qa_sheet(specs):
    """High-contrast 2560x1440 studio showcase: Top = Front 3/4 (+22 deg), Bottom = Rear 3/4 (+202 deg)."""
    clear_scene()
    scene = bpy.context.scene
    mats = make_materials()
    col = scene.collection

    spacing = 5.4
    xs = [-1.5 * spacing, -0.5 * spacing, 0.5 * spacing, 1.5 * spacing]

    for idx, (label, glb_name, build_fn, hide_legs) in enumerate(specs):
        # Top row: Front 3/4 view (character faces Blender +Y; camera sits at +Y looking -Y;
        # rotating Z by +22 deg shows front + right-arm hero angle cleanly!)
        for row, (z_off, yaw_deg) in enumerate(((3.2, -24.0), (-3.1, 156.0))):
            parent = bpy.data.objects.new(f"Group_{label}_{row}", None)
            col.objects.link(parent)
            parent.location = (xs[idx], 0.0, z_off)
            parent.rotation_euler = (0.0, 0.0, R(yaw_deg))

            m_objs = build_r6_mannequin(mats, col, hide_legs=hide_legs)
            z_objs = build_fn(mats, col)
            for o in m_objs + z_objs:
                o.parent = parent

    # Studio Engine + Color Management
    scene.render.engine = 'BLENDER_EEVEE'
    scene.render.resolution_x = 2560
    scene.render.resolution_y = 1440
    scene.render.resolution_percentage = 100
    scene.render.filepath = PREVIEW_PATH
    scene.view_settings.view_transform = 'AgX'
    scene.view_settings.look = 'AgX - Punchy'
    scene.view_settings.exposure = 0.25

    # Clean mid-slate studio backdrop so dark iron, obsidian, bronze, porcelain & neon ALL pop!
    world = bpy.data.worlds.new("QA_World")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (0.16, 0.17, 0.21, 1.0)
    bg.inputs[1].default_value = 0.75

    # Camera sitting on +Y (Roblox Front -Z side!) looking straight toward origin
    cam_data = bpy.data.cameras.new("QA_Cam")
    cam_data.type = 'ORTHO'
    cam_data.ortho_scale = 23.2
    cam_obj = bpy.data.objects.new("QA_Cam", cam_data)
    col.objects.link(cam_obj)
    cam_obj.location = (0.0, 26.0, 0.25)
    cam_obj.rotation_euler = (R(90), 0.0, R(180))
    scene.camera = cam_obj

    # 3-Point + Rim Studio Lighting (crisp specular edges on iron/bronze/obsidian/porcelain!)
    def add_sun(name, rot_deg, energy, color):
        ld = bpy.data.lights.new(name, type='SUN')
        ld.energy = energy
        ld.color = color
        ld.angle = R(6)
        lo = bpy.data.objects.new(name, ld)
        col.objects.link(lo)
        lo.rotation_euler = tuple(R(a) for a in rot_deg)

    add_sun("Key_Warm",  (62, 12, 148), 3.6, (1.0, 0.94, 0.86))
    add_sun("Fill_Cool", (58, -10, 218), 1.7, (0.76, 0.88, 1.0))
    add_sun("Rim_Crisp", (125, 0, 12),  2.8, (0.90, 0.94, 1.0))
    add_sun("Under_Bounce", (145, 0, 180), 0.7, (0.82, 0.78, 0.74))

    bpy.ops.render.render(write_still=True)
    print(f"[QA Sheet Rendered] {PREVIEW_PATH}")


def main():
    specs = [
        ("Brute",    "SP2_Brute_HQ.glb",    build_brute,    False),
        ("Gaki",     "SP2_Gaki_HQ.glb",     build_gaki,     False),
        ("Screamer", "SP2_Screamer_HQ.glb", build_screamer, False),
        ("Crawler",  "SP2_Crawler_HQ.glb",  build_crawler,  True),
    ]
    for label, glb_name, build_fn, _ in specs:
        export_clean_glb(glb_name, build_fn)
    render_qa_sheet(specs)


if __name__ == "__main__":
    main()
