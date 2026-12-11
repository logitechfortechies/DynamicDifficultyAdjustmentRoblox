# spell_kit_hq.py — High-Poly Horror-Tactical Onmyodo Spell Kit (17 Spells: 7 Reworked + 10 New)
# Runs headlessly in Blender 5.3.1 (RTX OPTIX GPU PBR bake + Cycles studio preview + Roblox FBX):
#   blender -b --factory-startup -P Tools/ward_kit/spell_kit_hq.py -- batch1 | batch2 | batch3 | batch4 | all | SK_Mizuchi ...
# Outputs strictly to Assets/Spells_HQ/ (never touches Studio or existing .rbxl / src files).
import bpy
import bmesh
import math
import os
import sys
import random
from mathutils import Vector, Matrix, Euler, noise

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import hq_spell_lib as H

R = math.radians


# =====================================================================
# BATCH 1 — 7 REWORKED HIGH-POLY BASE SPELLS
# =====================================================================

def build_ofuda():
    """SK_Ofuda: weathered curled washi talisman with genuine KaiTi calligraphy, torn edges & crimson cord."""
    H.curled_ofuda_mesh("Ofuda", W=0.46, H=1.38, T=0.016, curl=0.11, wave=0.045, seed=7, mat="OfudaSacred")
    pts = []
    for i in range(18):
        t = i / 17.0
        a = -math.pi * 0.15 + t * math.pi * 1.3
        pts.append(Vector((math.cos(a) * 0.055, -0.012 + 0.01 * math.sin(a * 2), 0.70 + math.sin(a) * 0.075)))
    H.gnarled_tube("Cord", pts, [0.011] * len(pts), segs=8, bark_amp=0.08, seed=3, mat="CrimsonCord")
    p = bmesh.new()
    bmesh.ops.create_icosphere(p, subdivisions=2, radius=0.022)
    bmesh.ops.transform(p, matrix=H.mat4((0, -0.01, 0.65)), verts=p.verts)
    H.set_smooth(p, True)
    H.merge_bm("Cord", p, mat_key="CrimsonCord")


def build_ibara():
    """SK_Ibara: gnarled cursed dead-wood briars erupting from shattered asphalt with hooked aged-bone thorns."""
    rnd = random.Random(31)
    H.asphalt_crater("Asphalt", radius=1.9, chunks=11, slab_h=0.28, seed=31, lift=0.42, mat="Asphalt")

    for v in range(9):
        a0 = 2.0 * math.pi * v / 9 + rnd.uniform(-0.22, 0.22)
        r0 = rnd.uniform(0.28, 1.15)
        base = Vector((math.cos(a0) * r0, math.sin(a0) * r0, -0.25))
        out = Vector((math.cos(a0), math.sin(a0), 0.0))
        tan_v = Vector((-out.y, out.x, 0.0))
        h = rnd.uniform(2.7, 4.4)
        arch = rnd.uniform(0.65, 1.45)
        swirl = rnd.uniform(-1.3, 1.3)
        n = 26
        pts, rads = [], []
        for i in range(n + 1):
            t = i / float(n)
            radial = arch * math.sin(t * math.pi * 0.85) - 0.35 * (t ** 3)
            kink = math.sin(t * math.pi * 2.4 + swirl) * 0.28 * t
            z = h * (t ** 0.78)
            pts.append(base + out * radial + tan_v * kink + Vector((0, 0, z)))
            rads.append(0.21 * ((1.0 - t) ** 1.15) + 0.022)
        H.gnarled_tube("Briars", pts, rads, segs=10, bark_amp=0.18, bark_freq=5.0, twist=1.4,
                       seed=100 + v, cap1=False, mat="CharredWood")

        for i in range(3, n - 1, 2):
            t = i / float(n)
            d = (pts[i + 1] - pts[i - 1]).normalized()
            ang = i * 2.1 + v * 1.7
            ref = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))
            u1 = d.cross(ref).normalized()
            u2 = d.cross(u1).normalized()
            perp = (u1 * math.cos(ang) + u2 * math.sin(ang)).normalized()
            L = 0.18 + 0.24 * (1.0 - t)
            th_pts = [
                pts[i] + perp * (rads[i] * 0.5),
                pts[i] + perp * (rads[i] + L * 0.55) - d * (L * 0.14),
                pts[i] + perp * (rads[i] + L) - d * (L * 0.42),
            ]
            H.gnarled_tube("Thorns", th_pts, [rads[i] * 0.35 + 0.022, rads[i] * 0.16 + 0.010, 0.004],
                           segs=6, bark_amp=0.04, seed=200 + v * 30 + i, cap0=False, cap1=False, mat="BoneThorn")

        if v % 2 == 0:
            for idx in (n // 3, (2 * n) // 3):
                d = (pts[idx + 1] - pts[idx - 1]).normalized()
                perp = d.cross(Vector((0, 0, 1))).normalized() if abs(d.z) < 0.92 else Vector((1, 0, 0))
                lpts = [pts[idx] + perp * (rads[idx] + 0.06 * k) + Vector((0, 0, -0.04 * k * k)) for k in range(6)]
                H.ribbon_curl("Leaves", lpts, [0.02, 0.18, 0.24, 0.18, 0.09, 0.01], thick=0.02,
                              rolls=[0.2 * k for k in range(6)], segs_w=3, mat="WitherLeaf")

    for r_i in range(6):
        a = 2.0 * math.pi * r_i / 6 + rnd.uniform(-0.3, 0.3)
        rpts, rrads = [], []
        for k in range(14):
            t = k / 13.0
            ang = a + 0.35 * math.sin(t * math.pi * 2.0)
            dist = 0.4 + 2.0 * t
            z = 0.32 * ((1.0 - t) ** 1.3) + 0.10 * math.sin(t * math.pi * 3.0) * (1.0 - t)
            rpts.append(Vector((math.cos(ang) * dist, math.sin(ang) * dist, z)))
            rrads.append(0.14 * (1.0 - t * 0.78))
        H.gnarled_tube("Briars", rpts, rrads, segs=8, bark_amp=0.20, bark_freq=4.0, seed=50 + r_i, mat="CharredWood")


def build_shimenawa(RM=8.0, Z=2.5):
    """SK_Shimenawa: heavy 3-strand braided hemp ward rope, fluttering shide paper, frayed tassels & Seiman ground seal."""
    n = 160
    pts = []
    for i in range(n):
        t = 2.0 * math.pi * i / n
        sag = -0.10 * abs(math.sin(t * 5.0))
        pts.append(Vector((math.cos(t) * RM, math.sin(t) * RM, Z + sag)))
    H.twisted_braid("Rope", pts, strands=3, strand_r=0.17, orbit_r=0.14, turns=26.0, segs=7, closed=True, mat="HempRope")

    rnd = random.Random(19)
    for k in range(10):
        t = 2.0 * math.pi * (k + 0.5) / 10.0
        tg = Vector((-math.sin(t), math.cos(t), 0.0))
        c = Vector((math.cos(t) * RM, math.sin(t) * RM, Z - 0.12))

        flutter = rnd.uniform(-16.0, 16.0)
        lean = rnd.uniform(-8.0, 8.0)
        M = (Matrix.Translation(c)
             @ Matrix.Rotation(t + math.pi * 0.5, 4, 'Z')
             @ Euler((R(lean), R(flutter * 0.4), R(flutter)), 'XYZ').to_matrix().to_4x4())
        segs_zz = [
            ((0.0, 0.0), (0.0, -0.45), 0.26, 0.0),
            ((0.0, -0.40), (0.28, -0.82), 0.28, 0.06),
            ((0.28, -0.78), (-0.06, -1.24), 0.29, -0.05),
            ((-0.06, -1.20), (0.20, -1.68), 0.26, 0.07),
        ]
        for (p0, p1, w, ybend) in segs_zz:
            spts = [
                M @ Vector((p0[0], 0.0, p0[1])),
                M @ Vector(((p0[0] + p1[0]) * 0.5, ybend, (p0[1] + p1[1]) * 0.5)),
                M @ Vector((p1[0], ybend * 0.6, p1[1])),
            ]
            H.ribbon_curl("Shide", spts, [w, w * 1.04, w * 0.96], thick=0.022, segs_w=2, smooth=False, mat="ShidePaper")

        tassel_base = c + tg * 0.62
        H.cyl_mesh("Rope", tassel_base + Vector((0, 0, 0.08)), tassel_base - Vector((0, 0, 0.08)), 0.085, 0.085, segs=10, mat="CrimsonCord")
        for s in range(7):
            sa = 2.0 * math.pi * s / 7.0
            ln = rnd.uniform(0.55, 0.92)
            spread = rnd.uniform(0.08, 0.20)
            spts = [
                tassel_base + Vector((math.cos(sa) * 0.03, math.sin(sa) * 0.03, 0.0)),
                tassel_base + Vector((math.cos(sa) * spread * 0.6, math.sin(sa) * spread * 0.6, -ln * 0.5)),
                tassel_base + Vector((math.cos(sa) * spread, math.sin(sa) * spread, -ln)),
            ]
            H.gnarled_tube("Rope", spts, [0.032, 0.022, 0.008], segs=5, bark_amp=0.1, seed=k * 10 + s, mat="HempRope")

        # Sculpted tapered Japanese shrine stone boundary posts (natural jagged obelisk + moss)
        if k % 2 == 0:
            spos = Vector((math.cos(t) * (RM + 0.15), math.sin(t) * (RM + 0.15), 0.0))
            H.crystal_spike("Cairns", spos - Vector((0, 0, 0.1)), (0, 0, 1), 1.05, 0.34,
                            sides=6, steps=3, seed=70 + k, chip=0.15, mat="GraniteDark")

    H.uv_plane_disc("Glyph", radius=RM + 0.1, z=0.05, segs=64, mat="SealKekkai", role="seal")


def build_onibi():
    """SK_Onibi: charred antique iron spirit-lantern core + cursed ofuda wrapped in glowing blue ghost-flame ribbons."""
    H.lathe_mesh("IronCore", [(0.02, -0.62), (0.28, -0.56), (0.38, -0.44), (0.34, -0.36), (0.18, -0.34)],
                 segs=16, smooth=False, mat="ForgedIron")
    H.lathe_mesh("IronCore", [(0.16, 0.42), (0.36, 0.46), (0.44, 0.58), (0.26, 0.72), (0.04, 0.86)],
                 segs=16, smooth=False, mat="ForgedIron")
    for i in range(6):
        a = 2.0 * math.pi * i / 6.0
        rpts = [Vector((math.cos(a) * (0.34 + 0.14 * math.sin((k / 10.0) * math.pi)),
                        math.sin(a) * (0.34 + 0.14 * math.sin((k / 10.0) * math.pi)),
                        -0.44 + 0.92 * (k / 10.0))) for k in range(11)]
        H.gnarled_tube("IronCore", rpts, [0.032] * len(rpts), segs=6, bark_amp=0.08, seed=i, mat="ForgedIron")

    H.curled_ofuda_mesh("Ofuda", W=0.30, H=0.72, T=0.012, curl=0.09, wave=0.05, seed=14,
                        M=H.mat4((0, 0, 0.04), (6, -8, 18)), mat="OfudaCursed")

    p = bmesh.new()
    bmesh.ops.create_icosphere(p, subdivisions=3, radius=0.28)
    H.displace_bm(p, scale=3.5, strength=0.05, octaves=2, seed=4)
    H.set_smooth(p, True)
    bmesh.ops.transform(p, matrix=H.mat4((0, 0, 0.04), scale=(0.95, 0.95, 1.25)), verts=p.verts)
    H.merge_bm("Core", p, mat_key="GlowCore", role="glow")

    rnd = random.Random(55)
    for i in range(7):
        a0 = 2.0 * math.pi * i / 7.0
        n = 28
        pts, widths, rolls = [], [], []
        h = rnd.uniform(2.2, 2.95)
        twist_amt = rnd.uniform(2.2, 3.1)
        for k in range(n):
            t = k / float(n - 1)
            a = a0 + t * twist_amt
            rad = 0.62 * math.sin(t * math.pi * 0.85) * (1.0 - 0.55 * t) + 0.05
            pts.append(Vector((math.cos(a) * rad + 0.45 * (t ** 2.1),
                               math.sin(a) * rad + 0.18 * (t ** 1.8), -0.58 + h * t)))
            widths.append(0.28 * math.sin(t * math.pi) * (1.0 - 0.35 * t) + 0.015)
            rolls.append(a + t * 1.4)
        H.ribbon_curl("Flame", pts, widths, thick=0.05, rolls=rolls, segs_w=4, mat="GlowFoxfire", role="glow")

    # 6 double-tapered ethereal ember wisps (curved flame droplets, NOT flat-bottom cones)
    for i in range(6):
        a = 2.0 * math.pi * i / 6.0 + 0.3
        r_orb = rnd.uniform(0.84, 1.15)
        z0 = rnd.uniform(-0.1, 1.25)
        epts = [Vector((math.cos(a + 0.14 * k) * r_orb, math.sin(a + 0.14 * k) * r_orb, z0 + 0.10 * k)) for k in range(6)]
        H.ribbon_curl("Embers", epts, [0.01, 0.09, 0.11, 0.07, 0.03, 0.008], thick=0.04,
                      rolls=[a + 0.4 * k for k in range(6)], segs_w=3, mat="GlowFoxfire", role="glow")


def build_kodama():
    """SK_Kodama: eerie-cute Princess Mononoke horror shrine spirit."""
    rnd = random.Random(17)
    body_prof = [(0.98, 0.0), (0.90, 0.28), (0.76, 0.65), (0.68, 1.05), (0.64, 1.42), (0.56, 1.68), (0.36, 1.80)]
    def bark_fn(v, a):
        n3 = noise.fractal(v * 2.2 + Vector((3.1, 1.7, 5.4)), 0.7, 2.1, 3)
        ridge = 0.09 * math.sin(a * 11 + v.z * 2.2) + 0.045 * math.sin(a * 23 - v.z * 3.1)
        k = 1.0 + ridge + n3 * 0.10
        return Vector((v.x * k, v.y * k, v.z))
    H.lathe_mesh("Bark", body_prof, segs=44, fn=bark_fn, mat="CedarBark")

    for i in range(8):
        a0 = 2.0 * math.pi * i / 8.0 + rnd.uniform(-0.22, 0.22)
        pts, rads = [], []
        length = rnd.uniform(1.5, 2.2)
        for k in range(14):
            t = k / 13.0
            a = a0 + 0.28 * math.sin(t * math.pi * 2.0 + i)
            d = 0.62 + length * t
            z = 0.42 * ((1.0 - t) ** 1.55) + 0.08 * math.sin(t * math.pi * 2.5) * (1.0 - t) - 0.06 * t
            pts.append(Vector((math.cos(a) * d, math.sin(a) * d, z)))
            rads.append(0.24 * ((1.0 - t) ** 1.1) + 0.03)
        H.gnarled_tube("Bark", pts, rads, segs=9, bark_amp=0.20, bark_freq=5.0, seed=40 + i, cap0=False, mat="CedarBark")
        if i % 2 == 0:
            am = a0 + 0.35
            H.chiseled_stone("Stones", (0.52, 0.44, 0.32),
                             loc=(math.cos(am) * 1.15, math.sin(am) * 1.15, 0.14),
                             rot=(rnd.uniform(-12, 12), rnd.uniform(-12, 12), rnd.uniform(0, 360)),
                             seed=60 + i, subdiv=1, chip=0.05, mat="GraniteDark")

    collar_pts = [Vector((math.cos(2 * math.pi * i / 36) * 0.60, math.sin(2 * math.pi * i / 36) * 0.60, 1.58)) for i in range(36)]
    H.twisted_braid("Rope", collar_pts, strands=3, strand_r=0.055, orbit_r=0.045, turns=12.0, segs=6, closed=True, mat="HempRope")
    for k in range(3):
        a = -math.pi * 0.5 + (k - 1) * 0.65
        c = Vector((math.cos(a) * 0.64, math.sin(a) * 0.64, 1.52))
        M = Matrix.Translation(c) @ Matrix.Rotation(a + math.pi * 0.5, 4, 'Z')
        spts = [M @ Vector((0, 0, 0)), M @ Vector((0.06, -0.05, -0.22)), M @ Vector((-0.04, -0.08, -0.44))]
        H.ribbon_curl("Shide", spts, [0.11, 0.12, 0.09], thick=0.014, segs_w=2, smooth=False, mat="ShidePaper")

    H_M = Matrix.Translation((0.0, 0.0, 2.52)) @ Euler((R(6), R(14), R(-5)), 'XYZ').to_matrix().to_4x4()
    hp = bmesh.new()
    bmesh.ops.create_icosphere(hp, subdivisions=4, radius=0.82)
    eye_L = Vector((-0.28, -0.76, 0.14))
    eye_R = Vector((0.30, -0.75, 0.08))
    mouth = Vector((0.02, -0.78, -0.26))
    for v in hp.verts:
        v.co.x *= 0.96 + 0.08 * (v.co.z / 0.85)
        v.co.y *= 0.90
        v.co.z *= 1.06
        n3 = noise.fractal(v.co * 3.2 + Vector((7, 2, 9)), 0.65, 2.0, 3)
        v.co += v.co.normalized() * (n3 * 0.032)
        for c_pt, rx, rz, depth in ((eye_L, 0.18, 0.21, 0.24), (eye_R, 0.16, 0.19, 0.24), (mouth, 0.13, 0.14, 0.20)):
            if v.co.y < -0.2:
                dx, dz = (v.co.x - c_pt.x) / rx, (v.co.z - c_pt.z) / rz
                d2 = dx * dx + dz * dz
                if d2 < 1.35:
                    v.co.y += ((1.0 - d2 / 1.35) ** 1.6) * depth
    H.set_smooth(hp, True)
    bmesh.ops.recalc_face_normals(hp, faces=hp.faces)
    bmesh.ops.transform(hp, matrix=H_M, verts=hp.verts)
    H.merge_bm("Head", hp, mat_key="GhostBirch")

    for c_pt, rx, rz in ((eye_L, 0.145, 0.175), (eye_R, 0.13, 0.155), (mouth, 0.10, 0.11)):
        p = bmesh.new()
        bmesh.ops.create_icosphere(p, subdivisions=2, radius=1.0)
        bmesh.ops.transform(p, matrix=H_M @ H.mat4((c_pt.x, c_pt.y + 0.11, c_pt.z), scale=(rx, 0.08, rz)), verts=p.verts)
        H.set_smooth(p, True)
        H.merge_bm("Hollow", p, mat_key="HollowVoid")
        g = bmesh.new()
        bmesh.ops.create_icosphere(g, subdivisions=2, radius=1.0)
        bmesh.ops.transform(g, matrix=H_M @ H.mat4((c_pt.x, c_pt.y + 0.06, c_pt.z), scale=(rx * 0.44, 0.05, rz * 0.44)), verts=g.verts)
        H.set_smooth(g, True)
        H.merge_bm("Spirit", g, mat_key="GlowJade", role="glow")

    sprout_pts = [H_M @ Vector((0.0, 0.02, 0.78)), H_M @ Vector((0.08, -0.02, 1.15)),
                  H_M @ Vector((0.24, 0.04, 1.45)), H_M @ Vector((0.36, 0.02, 1.62))]
    H.gnarled_tube("Bark", sprout_pts, [0.09, 0.065, 0.045, 0.022], segs=8, bark_amp=0.16, seed=11, mat="CedarBark")
    for i in range(6):
        a = 2.0 * math.pi * i / 6.0 + 0.3
        base_l = H_M @ Vector((0.06, 0.0, 0.90 + 0.10 * (i % 2)))
        dir_l = (H_M.to_3x3() @ Vector((math.cos(a) * 0.85, math.sin(a) * 0.85, 0.52))).normalized()
        lpts = [base_l + dir_l * (0.14 * k) + Vector((0, 0, -0.03 * k * k)) for k in range(6)]
        H.ribbon_curl("Leaves", lpts, [0.02, 0.17, 0.23, 0.18, 0.08, 0.01], thick=0.025, segs_w=3, mat="Moss")

    for i in range(12):
        a = rnd.uniform(0, 2.0 * math.pi)
        z = rnd.uniform(0.15, 1.45)
        r = 0.92 - 0.18 * z
        mp = bmesh.new()
        bmesh.ops.create_icosphere(mp, subdivisions=2, radius=rnd.uniform(0.14, 0.25))
        H.displace_bm(mp, scale=4.5, strength=0.06, octaves=2, seed=80 + i)
        H.set_smooth(mp, True)
        bmesh.ops.transform(mp, matrix=H.mat4((math.cos(a) * r * 0.85, math.sin(a) * r * 0.85, z), scale=(1.2, 1.1, 0.55)), verts=mp.verts)
        H.merge_bm("Moss", mp, mat_key="Moss")


def build_ishigaki(W=12.0, H_wall=6.0, D=2.8):
    """SK_Ishigaki: battered Japanese castle granite masonry + moss + ruptured dark asphalt + sacred ofuda."""
    rnd = random.Random(23)
    p = bmesh.new()
    verts = [
        p.verts.new((-W * 0.48, -D * 0.35, 0.0)), p.verts.new((W * 0.48, -D * 0.35, 0.0)),
        p.verts.new((W * 0.48, D * 0.42, 0.0)), p.verts.new((-W * 0.48, D * 0.42, 0.0)),
        p.verts.new((-W * 0.46, -D * 0.10, H_wall - 0.15)), p.verts.new((W * 0.46, -D * 0.10, H_wall - 0.15)),
        p.verts.new((W * 0.46, D * 0.34, H_wall - 0.15)), p.verts.new((-W * 0.46, D * 0.34, H_wall - 0.15)),
    ]
    for fidx in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
        p.faces.new([verts[i] for i in fidx])
    bmesh.ops.subdivide_edges(p, edges=list(p.edges), cuts=2, use_grid_fill=True)
    H.displace_bm(p, scale=1.2, strength=0.06, octaves=2, seed=5)
    H.set_smooth(p, False)
    H.merge_bm("MortarCore", p, mat_key="Asphalt")

    z = 0.0
    row = 0
    while z < H_wall - 0.35:
        h = rnd.uniform(0.82, 1.25)
        t_h = (z + h * 0.5) / H_wall
        batter_f, batter_b = 0.85 * (t_h ** 1.35), 0.40 * (t_h ** 1.25)
        for sy, bat in ((-1, batter_f), (1, batter_b)):
            x = -W * 0.5 + (0.0 if (row + (0 if sy < 0 else 1)) % 2 == 0 else rnd.uniform(0.35, 1.05))
            while x < W * 0.5 - 0.25:
                w = min(rnd.uniform(1.45, 2.85), W * 0.5 - x)
                if w < 0.65:
                    break
                hh = h * rnd.uniform(0.88, 1.04)
                depth = rnd.uniform(1.05, 1.45)
                y_pos = sy * (D * 0.5 - depth * 0.42 - bat) + rnd.uniform(-0.07, 0.07)
                grp = "Granite" if rnd.random() < 0.52 else "GraniteDark"
                H.chiseled_stone(
                    grp, (w - 0.05, depth, hh - 0.04),
                    loc=(x + w * 0.5, y_pos, z + hh * 0.5),
                    rot=(rnd.uniform(-2.5, 2.5), rnd.uniform(-2.5, 2.5), rnd.uniform(-3.0, 3.0)),
                    seed=row * 100 + int(x * 10) + (0 if sy < 0 else 500),
                    subdiv=2, chip=0.08, bevel_r=0.045, mat=grp,
                )
                if sy < 0 and rnd.random() < 0.30:
                    mp = bmesh.new()
                    bmesh.ops.create_icosphere(mp, subdivisions=2, radius=rnd.uniform(0.20, 0.36))
                    H.displace_bm(mp, scale=4.2, strength=0.08, octaves=2, seed=row * 37 + int(x * 13))
                    H.set_smooth(mp, True)
                    bmesh.ops.transform(mp, matrix=H.mat4((x + w * 0.5 + rnd.uniform(-0.3, 0.3), y_pos - depth * 0.46, z + 0.05),
                                                          scale=(1.4, 0.42, 0.46)), verts=mp.verts)
                    H.merge_bm("Moss", mp, mat_key="Moss")
                x += w
        z += h * 0.94
        row += 1

    x = -W * 0.5 - 0.15
    cap_idx = 0
    while x < W * 0.5 + 0.1:
        w = min(rnd.uniform(1.8, 2.7), W * 0.5 + 0.15 - x)
        if w < 0.6:
            break
        H.chiseled_stone("GraniteDark", (w - 0.04, D * 0.88, 0.52),
                         loc=(x + w * 0.5, 0.20, H_wall + 0.16),
                         rot=(rnd.uniform(-1.5, 1.5), rnd.uniform(-1.5, 1.5), rnd.uniform(-1.5, 1.5)),
                         seed=900 + cap_idx, subdiv=2, chip=0.075, bevel_r=0.04, mat="GraniteDark")
        x += w
        cap_idx += 1

    for i in range(12):
        px = -W * 0.48 + (W * 0.96) * (i / 11.0) + rnd.uniform(-0.25, 0.25)
        sy = -1 if i % 2 == 0 else 1
        H.chiseled_stone("AsphaltBase", (rnd.uniform(1.0, 1.7), rnd.uniform(0.75, 1.15), rnd.uniform(0.24, 0.36)),
                         loc=(px, sy * (D * 0.56 + rnd.uniform(0.05, 0.42)), 0.14),
                         rot=(sy * rnd.uniform(12, 24), rnd.uniform(-8, 8), rnd.uniform(-18, 18)),
                         seed=1200 + i, subdiv=1, chip=0.07, bevel_r=0.025, mat="Asphalt")

    for ox, oz, orot in ((-2.4, 3.1, -6), (2.8, 2.4, 8)):
        t_h = oz / H_wall
        y_face = -(D * 0.5 - 0.85 * (t_h ** 1.35)) - 0.16
        H.curled_ofuda_mesh("Ofuda", W=0.52, H=1.55, T=0.018, curl=0.04, wave=0.02, seed=int(ox * 10),
                            M=H.mat4((ox, y_face, oz), (-8, orot, 0)), mat="OfudaSacred")


def build_iwanami():
    """SK_Iwanami: razor-sharp stratified basalt spikes shattering out of dark upturned asphalt with earth fissures."""
    rnd = random.Random(41)
    H.asphalt_crater("Asphalt", radius=1.85, chunks=12, slab_h=0.30, seed=41, lift=0.45, mat="Asphalt")
    H.crystal_spike("Basalt", (0.0, 0.0, -0.45), (0.06, -0.14, 1.0), 4.25, 0.62, sides=7, steps=5,
                    seed=1, lean=0.08, chip=0.18, mat="Basalt")
    for i in range(7):
        a = 2.0 * math.pi * i / 7.0 + rnd.uniform(-0.22, 0.22)
        b = (math.cos(a) * 0.58, math.sin(a) * 0.58, -0.4)
        up = (math.cos(a) * rnd.uniform(0.32, 0.65), math.sin(a) * rnd.uniform(0.32, 0.65), 1.0)
        grp = "Basalt" if i % 2 == 0 else "GraniteDark"
        H.crystal_spike(grp, b, up, rnd.uniform(1.85, 3.05), rnd.uniform(0.30, 0.46),
                        sides=6, steps=4, seed=10 + i, lean=rnd.uniform(0.03, 0.10), chip=0.18, mat=grp)
    for i in range(9):
        a = 2.0 * math.pi * i / 9.0 + 0.35
        b = (math.cos(a) * 1.15, math.sin(a) * 1.15, -0.3)
        up = (math.cos(a) * 0.92, math.sin(a) * 0.92, 0.85)
        H.crystal_spike("GraniteDark", b, up, rnd.uniform(0.85, 1.55), rnd.uniform(0.16, 0.28),
                        sides=5, steps=3, seed=30 + i, chip=0.16, mat="GraniteDark")
    for i in range(5):
        a = 2.0 * math.pi * i / 5.0 + 0.2
        cpts = [Vector((math.cos(a) * (0.2 + 0.38 * k), math.sin(a) * (0.2 + 0.38 * k), 0.14 - 0.02 * k)) for k in range(5)]
        H.ribbon_curl("Fissures", cpts, [0.08, 0.12, 0.09, 0.05, 0.01], thick=0.03, segs_w=2, mat="GlowEarth", role="glow")


# =====================================================================
# BATCH 2 — 4 NEW WATER (水) SPELLS
# =====================================================================

def build_kiri():
    """SK_Kiri (Spirit Mist): antique verdigris bronze shrine incense censer (koro) venting swirling cold mist ribbons."""
    rnd = random.Random(101)
    # 1. Weathered hexagonal granite shrine plinth
    H.lathe_mesh("Plinth", [(1.15, 0.0), (1.12, 0.16), (0.96, 0.24), (0.88, 0.30), (0.10, 0.32)],
                 segs=6, smooth=False, mat="GraniteDark")

    # 2. Three curved antique bronze beast-claw tripod legs
    for i in range(3):
        a = 2.0 * math.pi * i / 3.0 + math.pi / 6.0
        out = Vector((math.cos(a), math.sin(a), 0.0))
        lpts = [
            out * 0.68 + Vector((0, 0, 0.28)),
            out * 0.78 + Vector((0, 0, 0.48)),
            out * 0.66 + Vector((0, 0, 0.74)),
            out * 0.52 + Vector((0, 0, 0.96)),
        ]
        H.gnarled_tube("Bronze", lpts, [0.13, 0.11, 0.12, 0.16], segs=10, bark_amp=0.10, seed=i, mat="AntiqueBronze")

    # 3. Fluted bulbous cast-bronze cauldron bowl with verdigris patina ribs & shoulder studs
    bowl_prof = [(0.15, 0.68), (0.52, 0.74), (0.78, 0.94), (0.88, 1.22), (0.84, 1.48), (0.68, 1.66), (0.76, 1.74), (0.66, 1.78)]
    def flute_fn(v, a):
        k = 1.0 + 0.035 * math.sin(a * 18) if 0.85 < v.z < 1.55 else 1.0
        return Vector((v.x * k, v.y * k, v.z))
    H.lathe_mesh("Bronze", bowl_prof, segs=48, fn=flute_fn, mat="AntiqueBronze")

    # Verdigris decorative relief belt + 16 brass shoulder rivets
    H.lathe_mesh("Verdigris", [(0.87, 1.15), (0.91, 1.22), (0.91, 1.32), (0.86, 1.38)], segs=36, smooth=False, mat="Verdigris")
    for k in range(16):
        a = 2.0 * math.pi * k / 16.0
        p = bmesh.new()
        bmesh.ops.create_icosphere(p, subdivisions=2, radius=0.045)
        bmesh.ops.transform(p, matrix=H.mat4((math.cos(a) * 0.89, math.sin(a) * 0.89, 1.26)), verts=p.verts)
        H.set_smooth(p, True)
        H.merge_bm("GoldTrim", p, mat_key="SacredGold")

    # Twin curved loop lug handles + hanging free-swung bronze rings
    for sx in (-1, 1):
        hpts = [Vector((sx * 0.82, 0, 1.48)), Vector((sx * 1.08, 0, 1.62)),
                Vector((sx * 1.14, 0, 1.42)), Vector((sx * 0.94, 0, 1.28))]
        H.gnarled_tube("Bronze", hpts, [0.065, 0.06, 0.055, 0.06], segs=8, bark_amp=0.05, seed=sx + 5, mat="AntiqueBronze")
        # Dangling brass ring
        ring_pts = [Vector((sx * 1.08 + math.cos(2 * math.pi * i / 20) * 0.16, 0.0,
                            1.18 + math.sin(2 * math.pi * i / 20) * 0.16)) for i in range(21)]
        H.gnarled_tube("GoldTrim", ring_pts, [0.028] * 21, segs=6, bark_amp=0.03, cap0=False, cap1=False, mat="SacredGold")

    # 4. Pierced open-lattice lotus dome lid (8 arched ribs + finial lotus knob)
    for k in range(8):
        a = 2.0 * math.pi * k / 8.0
        rpts = [Vector((math.cos(a) * (0.68 * math.cos(t * math.pi * 0.48)),
                        math.sin(a) * (0.68 * math.cos(t * math.pi * 0.48)),
                        1.74 + 0.56 * math.sin(t * math.pi * 0.5))) for t in [i / 10.0 for i in range(11)]]
        H.gnarled_tube("Verdigris", rpts, [0.048 * (1.0 - 0.35 * (i / 10.0)) for i in range(11)],
                       segs=7, bark_amp=0.05, seed=20 + k, mat="Verdigris")
    # Crown ring & lotus bud finial
    H.lathe_mesh("GoldTrim", [(0.16, 2.26), (0.22, 2.34), (0.14, 2.48), (0.06, 2.66), (0.01, 2.74)], segs=20, mat="SacredGold")

    # 5. Glowing cold spirit-incense core inside the censer vents
    ic = bmesh.new()
    bmesh.ops.create_icosphere(ic, subdivisions=3, radius=0.46)
    H.displace_bm(ic, scale=4.0, strength=0.06, octaves=2, seed=9)
    H.set_smooth(ic, True)
    bmesh.ops.transform(ic, matrix=H.mat4((0, 0, 1.78), scale=(1.0, 1.0, 0.65)), verts=ic.verts)
    H.merge_bm("MistCore", ic, mat_key="GlowMist", role="glow")

    # 6. Six wide sweeping ethereal cold spirit-mist ribbons spiraling gracefully out of the lid!
    for i in range(6):
        a0 = 2.0 * math.pi * i / 6.0
        n = 30
        pts, widths, rolls = [], [], []
        h = rnd.uniform(2.2, 3.1)
        for k in range(n):
            t = k / float(n - 1)
            a = a0 + t * 2.85
            rad = 0.25 + 1.45 * (t ** 0.85)
            z = 1.85 + h * (t ** 0.75) - 0.45 * (t ** 2.2)
            pts.append(Vector((math.cos(a) * rad, math.sin(a) * rad, z)))
            widths.append(0.10 + 0.52 * math.sin(t * math.pi) * (0.5 + 0.5 * t))
            rolls.append(a * 0.7 + t * 1.2)
        H.ribbon_curl("Mist", pts, widths, thick=0.045, rolls=rolls, segs_w=4, mat="GlowMist", role="glow")


def build_hisame():
    """SK_Hisame (Rime Needles): ornate overhead bronze Gogyo frost halo, hanging frost ofuda & black-ice spear volley."""
    rnd = random.Random(202)
    Z_HALO = 3.55
    R_HALO = 1.45

    # 1. Ornate octagonal antique-bronze & gold Gogyo talisman halo overhead
    ring_pts = [Vector((math.cos(2 * math.pi * i / 48) * R_HALO, math.sin(2 * math.pi * i / 48) * R_HALO, Z_HALO)) for i in range(49)]
    H.gnarled_tube("BronzeHalo", ring_pts, [0.085] * 49, segs=8, bark_amp=0.05, cap0=False, cap1=False, mat="AntiqueBronze")
    inner_pts = [Vector((math.cos(2 * math.pi * i / 48) * (R_HALO - 0.30), math.sin(2 * math.pi * i / 48) * (R_HALO - 0.30), Z_HALO)) for i in range(49)]
    H.gnarled_tube("GoldRim", inner_pts, [0.042] * 49, segs=6, bark_amp=0.03, cap0=False, cap1=False, mat="SacredGold")

    # 8 radial ritual spoke studs & outer compass spikes
    for k in range(8):
        a = 2.0 * math.pi * k / 8.0
        v_in = Vector((math.cos(a) * (R_HALO - 0.30), math.sin(a) * (R_HALO - 0.30), Z_HALO))
        v_out = Vector((math.cos(a) * (R_HALO + 0.42), math.sin(a) * (R_HALO + 0.42), Z_HALO))
        H.cyl_mesh("BronzeHalo", v_in, v_out, 0.055, 0.008, segs=6, smooth=False, mat="AntiqueBronze")
        # Small gold medallion at ring junction
        p = bmesh.new()
        bmesh.ops.create_icosphere(p, subdivisions=2, radius=0.09)
        bmesh.ops.transform(p, matrix=H.mat4((math.cos(a) * R_HALO, math.sin(a) * R_HALO, Z_HALO)), verts=p.verts)
        H.merge_bm("GoldRim", p, mat_key="SacredGold")

    # 2. 4 hanging frost Ofuda talismans dangling around the halo on crimson cords
    for k in range(4):
        a = 2.0 * math.pi * k / 4.0 + math.pi * 0.25
        top_p = Vector((math.cos(a) * R_HALO, math.sin(a) * R_HALO, Z_HALO - 0.06))
        bot_p = top_p - Vector((0, 0, 0.42))
        H.cyl_mesh("Cords", top_p, bot_p, 0.014, 0.014, segs=6, mat="CrimsonCord")
        M = (Matrix.Translation(bot_p - Vector((0, 0, 0.56)))
             @ Matrix.Rotation(a + math.pi * 0.5, 4, 'Z')
             @ Euler((R(rnd.uniform(-10, 10)), R(rnd.uniform(-8, 8)), 0), 'XYZ').to_matrix().to_4x4())
        H.curled_ofuda_mesh("FrostOfuda", W=0.38, H=1.12, T=0.015, curl=0.08, wave=0.035, seed=30 + k, M=M, mat="OfudaFrost")

    # 3. Dramatic volley of 20 double-pointed translucent black-ice spears descending from inside the halo!
    # Hero central spear (tapered crown cap above + lethal spear descending below)
    H.crystal_spike("BlackIce", (0, 0, Z_HALO), (0.04, -0.05, -1.0), 3.45, 0.34, sides=6, steps=5,
                    seed=1, chip=0.14, mat="BlackIce")
    H.crystal_spike("BlackIce", (0, 0, Z_HALO - 0.05), (0.0, 0.0, 1.0), 0.72, 0.34, sides=6, steps=2,
                    seed=2, chip=0.12, mat="BlackIce")
    for i in range(19):
        ring_idx = 0 if i < 7 else 1
        a = 2.0 * math.pi * (i % (7 if ring_idx == 0 else 12)) / (7 if ring_idx == 0 else 12) + ring_idx * 0.3
        rad = rnd.uniform(0.32, 0.65) if ring_idx == 0 else rnd.uniform(0.70, 1.12)
        z_top = Z_HALO - rnd.uniform(0.02, 0.35) - ring_idx * 0.25
        ln = rnd.uniform(1.5, 2.75) if ring_idx == 0 else rnd.uniform(0.85, 1.85)
        sp_r = rnd.uniform(0.14, 0.22) if ring_idx == 0 else rnd.uniform(0.08, 0.15)
        base = (math.cos(a) * rad, math.sin(a) * rad, z_top)
        direction = (-math.cos(a) * 0.08, -math.sin(a) * 0.08, -1.0)
        H.crystal_spike("BlackIce", base, direction, ln, sp_r, sides=5 + (i % 2), steps=4,
                        seed=20 + i, chip=0.16, mat="BlackIce")
        # Short pointed crystal tail at the top end so zero flat blunt caps ever show!
        H.crystal_spike("BlackIce", base, (0, 0, 1.0), sp_r * 2.2, sp_r, sides=5 + (i % 2), steps=2,
                        seed=120 + i, chip=0.12, mat="BlackIce")

    # 4. Glowing frost-wind helical trails weaving through the descending ice volley
    for i in range(4):
        a0 = 2.0 * math.pi * i / 4.0
        pts, widths, rolls = [], [], []
        for k in range(22):
            t = k / 21.0
            a = a0 + t * 2.2
            rad = 1.15 * (1.0 - 0.65 * t)
            z = Z_HALO - 3.0 * t
            pts.append(Vector((math.cos(a) * rad, math.sin(a) * rad, z)))
            widths.append(0.14 * math.sin(t * math.pi) + 0.015)
            rolls.append(a)
        H.ribbon_curl("FrostGlow", pts, widths, thick=0.03, rolls=rolls, segs_w=3, mat="GlowFoxfire", role="glow")


def build_suikyo():
    """SK_Suikyo (Water Mirror): mossy granite sunken mirror basin, rippled obsidian water & rising ghostly reflection."""
    rnd = random.Random(303)
    R_POOL = 2.35

    # 1. Irregular ring of 14 wet mossy carved granite shrine curb stones framing the pool
    for i in range(14):
        a = 2.0 * math.pi * i / 14.0 + rnd.uniform(-0.06, 0.06)
        dist = R_POOL + rnd.uniform(-0.08, 0.14)
        H.chiseled_stone("CurbStones", (rnd.uniform(0.85, 1.25), rnd.uniform(0.55, 0.78), rnd.uniform(0.32, 0.56)),
                         loc=(math.cos(a) * dist, math.sin(a) * dist, 0.18),
                         rot=(rnd.uniform(-6, 6), rnd.uniform(-6, 6), math.degrees(a) + 90),
                         seed=300 + i, subdiv=2, chip=0.06, bevel_r=0.04, mat="GraniteDark")
        if i % 2 == 0:
            mp = bmesh.new()
            bmesh.ops.create_icosphere(mp, subdivisions=2, radius=rnd.uniform(0.18, 0.30))
            H.displace_bm(mp, scale=4.5, strength=0.06, octaves=2, seed=400 + i)
            H.set_smooth(mp, True)
            bmesh.ops.transform(mp, matrix=H.mat4((math.cos(a) * (dist - 0.18), math.sin(a) * (dist - 0.18), 0.34),
                                                  scale=(1.3, 1.0, 0.42)), verts=mp.verts)
            H.merge_bm("Moss", mp, mat_key="Moss")

    # 2. High-subdiv dark obsidian-water mirror surface sculpted with concentric ripples!
    wp = bmesh.new()
    nr, ns = 20, 56
    ctr = wp.verts.new((0, 0, 0.18))
    rings = []
    for ir in range(1, nr + 1):
        rr = R_POOL * (ir / float(nr))
        z_rip = 0.16 + 0.055 * math.sin(rr * 7.5) * math.exp(-rr * 0.42)
        rings.append([wp.verts.new((rr * math.cos(2 * math.pi * k / ns), rr * math.sin(2 * math.pi * k / ns), z_rip))
                      for k in range(ns)])
    for k in range(ns):
        wp.faces.new((ctr, rings[0][k], rings[0][(k + 1) % ns])).smooth = True
    for ir in range(nr - 1):
        for k in range(ns):
            j = (k + 1) % ns
            wp.faces.new((rings[ir][k], rings[ir][j], rings[ir + 1][j], rings[ir + 1][k])).smooth = True
    bmesh.ops.recalc_face_normals(wp, faces=wp.faces)
    H.merge_bm("MirrorPool", wp, mat_key="MirrorWater")

    # Glowing water-ripple rune circles on the mirror surface
    for r_ring in (0.95, 1.75):
        rpts = [Vector((math.cos(2 * math.pi * i / 48) * r_ring, math.sin(2 * math.pi * i / 48) * r_ring, 0.21)) for i in range(49)]
        H.gnarled_tube("WaterGlow", rpts, [0.025] * 49, segs=5, bark_amp=0.0, cap0=False, cap1=False, mat="GlowFoxfire", role="glow")

    # 3. Haunting half-emerged ink-water humanoid spirit bust rising from the center of the mirror!
    # Draped liquid torso column
    bust_prof = [(0.78, 0.14), (0.62, 0.45), (0.48, 0.92), (0.58, 1.38), (0.52, 1.62), (0.24, 1.78)]
    def liquid_fn(v, a):
        n3 = noise.fractal(v * 2.5 + Vector((2, 8, 1)), 0.65, 2.0, 2)
        fold = 0.08 * math.sin(a * 6 + v.z * 2.4)
        return Vector((v.x * (1.0 + fold + n3 * 0.08) * 1.15, v.y * (0.72 + fold * 0.5), v.z))
    H.lathe_mesh("SpiritBust", bust_prof, segs=36, fn=liquid_fn, mat="MirrorWater")

    # Sculpted hooded/blank spirit head tilted slightly upward
    sh = bmesh.new()
    bmesh.ops.create_icosphere(sh, subdivisions=3, radius=0.40)
    H.displace_bm(sh, scale=3.2, strength=0.035, octaves=2, seed=18)
    H.set_smooth(sh, True)
    bmesh.ops.transform(sh, matrix=H.mat4((0.0, -0.04, 2.18), (10, 0, 0), (0.88, 0.96, 1.18)), verts=sh.verts)
    H.merge_bm("SpiritBust", sh, mat_key="MirrorWater")

    # Two eerie Japanese yurei-style draped phantom arms reaching forward & drooping gently
    for sx in (-1, 1):
        apts = [
            Vector((sx * 0.46, 0.02, 1.48)),
            Vector((sx * 0.62, -0.34, 1.24)),
            Vector((sx * 0.50, -0.72, 1.10)),
            Vector((sx * 0.42, -0.92, 0.88)),
        ]
        H.gnarled_tube("SpiritBust", apts, [0.15, 0.12, 0.085, 0.032], segs=10, bark_amp=0.14, seed=50 + sx, mat="MirrorWater")

    # Faint glowing spirit eyes
    for ex in (-0.13, 0.13):
        ep = bmesh.new()
        bmesh.ops.create_icosphere(ep, subdivisions=2, radius=0.042)
        bmesh.ops.transform(ep, matrix=H.mat4((ex, -0.36, 2.22)), verts=ep.verts)
        H.merge_bm("WaterGlow", ep, mat_key="GlowCore", role="glow")

    # 6 sleek curling ink-water splash tendrils sweeping outward from the rising phantom
    for i in range(6):
        a0 = 2.0 * math.pi * i / 6.0 + 0.25
        pts, widths, rolls = [], [], []
        for k in range(24):
            t = k / 23.0
            a = a0 + t * 1.95
            rad = 0.52 + 1.55 * (t ** 0.85)
            z = 0.22 + 1.55 * math.sin(t * math.pi * 0.90) * (1.0 - 0.35 * t)
            pts.append(Vector((math.cos(a) * rad, math.sin(a) * rad, z)))
            widths.append(0.14 * math.sin(t * math.pi) * (1.0 - 0.25 * t) + 0.012)
            rolls.append(a + t * 1.1)
        H.ribbon_curl("Splash", pts, widths, thick=0.024, rolls=rolls, segs_w=4, mat="GlowMist", role="glow")


def build_mizuchi():
    """SK_Mizuchi (Water Ultimate — River Dragon Deluge): coiling horned Japanese dragon & crashing wave vortex."""
    rnd = random.Random(404)
    # 1. Swirling crashing tidal wave vortex base (sleek tapered cresting waves)
    for i in range(8):
        a0 = 2.0 * math.pi * i / 8.0
        pts, widths, rolls = [], [], []
        for k in range(28):
            t = k / 27.0
            a = a0 + t * 2.25
            rad = 0.95 + 2.35 * (t ** 0.78)
            z = 0.14 + 1.35 * math.sin(t * math.pi * 0.88) * (1.0 - 0.25 * t)
            pts.append(Vector((math.cos(a) * rad, math.sin(a) * rad, z)))
            widths.append((0.36 + 0.42 * math.sin(t * math.pi)) * math.sin(t * math.pi) ** 0.45 + 0.02)
            rolls.append(a + 0.65)
        mat_w = "MirrorWater" if i % 2 == 0 else "GlowMist"
        role_w = "solid" if i % 2 == 0 else "glow"
        H.ribbon_curl("WaveVortex" if role_w == "solid" else "FoamCrests", pts, widths,
                      thick=0.10 if role_w == "solid" else 0.035, rolls=rolls, segs_w=4, mat=mat_w, role=role_w)

    # 2. Massive coiling sinuous Japanese Mizuchi dragon spine & muscular body
    n_body = 56
    body_pts, body_rads = [], []
    for k in range(n_body):
        t = k / float(n_body - 1)
        a = -math.pi * 0.2 + t * 3.85  # ~220-degree coil rising to roaring apex
        rad = 2.15 * (1.0 - 0.58 * t)
        z = 0.25 + 5.15 * (t ** 0.92) + 0.35 * math.sin(t * math.pi * 2.5)
        body_pts.append(Vector((math.cos(a) * rad, math.sin(a) * rad, z)))
        # Thick muscular coil tapering slightly at neck and tail
        body_rads.append(0.32 + 0.42 * math.sin(t * math.pi * 0.85 + 0.18))
    H.gnarled_tube("DragonBody", body_pts, body_rads, segs=14, bark_amp=0.12, bark_freq=8.0, twist=2.2,
                   seed=40, cap0=True, cap1=True, mat="DragonJade")

    # Ridged dorsal spine fins running along the dragon's back
    for k in range(4, n_body - 3, 2):
        pt = body_pts[k]
        d = (body_pts[k + 1] - body_pts[k - 1]).normalized()
        out = Vector((pt.x, pt.y, 0.0)).normalized()
        up_fin = (out * 0.65 + Vector((0, 0, 0.75))).normalized()
        fin_h = 0.42 + 0.35 * math.sin((k / float(n_body)) * math.pi)
        H.crystal_spike("DragonFins", pt + up_fin * (body_rads[k] * 0.72), up_fin - d * 0.35,
                        fin_h, 0.14, sides=4, steps=2, seed=k, chip=0.08, mat="SacredGold")

    # 5 sacred frost Ofuda strips fluttering off the dragon's coils!
    for idx in (10, 20, 30, 38, 45):
        pt = body_pts[idx]
        out = Vector((pt.x, pt.y, 0.0)).normalized()
        M = (Matrix.Translation(pt + out * (body_rads[idx] + 0.28))
             @ Matrix.Rotation(math.atan2(out.y, out.x) + math.pi * 0.5, 4, 'Z')
             @ Euler((R(22), R(rnd.uniform(-18, 18)), 0), 'XYZ').to_matrix().to_4x4())
        H.curled_ofuda_mesh("FrostOfuda", W=0.42, H=1.22, T=0.015, curl=0.10, wave=0.05, seed=idx, M=M, mat="OfudaFrost")

    # 3. Sculpted roaring Japanese Mizuchi Dragon Head at the apex!
    head_pos = body_pts[-1]
    head_fwd = Vector((-0.35, -0.92, -0.18)).normalized()
    H_M = Matrix.Translation(head_pos) @ Vector((0, -1, 0)).rotation_difference(head_fwd).to_matrix().to_4x4()

    # Cranium + elongated upper snout
    snout_pts = [H_M @ Vector((0, 0.35, 0.12)), H_M @ Vector((0, -0.35, 0.18)),
                 H_M @ Vector((0, -1.05, 0.08)), H_M @ Vector((0, -1.65, 0.04))]
    H.gnarled_tube("DragonBody", snout_pts, [0.58, 0.52, 0.38, 0.26], segs=12, bark_amp=0.14, bark_freq=6.0,
                   seed=88, mat="DragonJade")
    # Armored flared snout ridge & nostrils
    for sx in (-1, 1):
        brow = [H_M @ Vector((sx * 0.26, -0.15, 0.42)), H_M @ Vector((sx * 0.38, -0.55, 0.44)),
                H_M @ Vector((sx * 0.28, -1.15, 0.24))]
        H.gnarled_tube("DragonBody", brow, [0.14, 0.13, 0.08], segs=8, bark_amp=0.10, seed=90 + sx, mat="DragonJade")
    # Open roaring lower jaw
    jaw_pts = [H_M @ Vector((0, 0.12, -0.22)), H_M @ Vector((0, -0.68, -0.52)), H_M @ Vector((0, -1.35, -0.66))]
    H.gnarled_tube("DragonBody", jaw_pts, [0.38, 0.28, 0.16], segs=10, bark_amp=0.12, seed=95, mat="DragonJade")

    # Curved ivory fangs (upper & lower jaws)
    for sx in (-1, 1):
        for fy, fz, fd, fl in ((-1.42, -0.05, -1, 0.34), (-1.05, -0.06, -1, 0.26), (-0.72, -0.06, -1, 0.20),
                               (-1.18, -0.56, 1, 0.28), (-0.82, -0.48, 1, 0.20)):
            fp = H_M @ Vector((sx * 0.20, fy, fz))
            fdir = (H_M.to_3x3() @ Vector((sx * 0.08, -0.12, fd))).normalized()
            H.crystal_spike("Fangs", fp, fdir, fl, 0.055, sides=6, steps=2, seed=int(fy * -10), mat="BoneThorn")

    # Twin sweeping golden branching dragon antlers!
    for sx in (-1, 1):
        ant = [H_M @ Vector((sx * 0.28, 0.08, 0.48)), H_M @ Vector((sx * 0.62, 0.62, 1.05)),
               H_M @ Vector((sx * 0.92, 1.25, 1.62)), H_M @ Vector((sx * 1.10, 1.72, 2.08))]
        H.gnarled_tube("DragonFins", ant, [0.13, 0.095, 0.065, 0.02], segs=8, bark_amp=0.12, seed=70 + sx, mat="SacredGold")
        # Antler branch tine
        tine = [ant[1], H_M @ Vector((sx * 0.95, 0.52, 1.48)), H_M @ Vector((sx * 1.18, 0.48, 1.85))]
        H.gnarled_tube("DragonFins", tine, [0.075, 0.048, 0.015], segs=6, bark_amp=0.10, seed=75 + sx, mat="SacredGold")

        # Blazing cyan dragon eyes
        ep = bmesh.new()
        bmesh.ops.create_icosphere(ep, subdivisions=2, radius=0.13)
        bmesh.ops.transform(ep, matrix=H_M @ H.mat4((sx * 0.36, -0.48, 0.24), scale=(0.8, 1.25, 0.85)), verts=ep.verts)
        H.merge_bm("DragonEyes", ep, mat_key="GlowCore", role="glow")

        # Smooth flowing luminous calligraphic dragon whiskers (28 smooth steps!)
        wpts = []
        wrads = []
        for k in range(28):
            t = k / 27.0
            wpts.append(H_M @ Vector((sx * (0.28 + 1.95 * t), -1.38 + 1.35 * t + 0.22 * math.sin(t * math.pi * 3.0),
                                      0.08 - 0.65 * (t ** 1.3) + 0.18 * math.cos(t * math.pi * 2.5))))
            wrads.append(0.048 * ((1.0 - t) ** 0.85) + 0.006)
        H.gnarled_tube("FoamCrests", wpts, wrads, segs=7, bark_amp=0.0, seed=110 + sx, mat="GlowMist", role="glow")


# =====================================================================
# BATCH 3 — 4 NEW METAL (金) SPELLS
# =====================================================================

def build_yaiba():
    """SK_Yaiba (Iron Talismans): hovering tactical fan of 4 forged Damascus shikigami blades with gold rune spines."""
    configs = [
        ((-1.25, 0.22, 0.95), (12, -26, 16), 1.95),
        ((-0.44, -0.05, 1.42), (6, -9, 6), 2.25),
        ((0.44, -0.05, 1.42), (6, 9, -6), 2.25),
        ((1.25, 0.22, 0.95), (12, 26, -16), 1.95),
    ]
    for idx, (loc, rot, blen) in enumerate(configs):
        M = H.mat4(loc, rot)
        # True 6-plane shinogi forged Damascus throwing blade angled so flat steel & gold runes catch light
        BM = M @ H.mat4((0, 0, 0), (-58, 0, 18 if idx < 2 else -18))
        H.forged_blade_mesh("Blades", length=blen, width=0.30, thick=0.095, curve=0.05, tip_frac=0.26, segs=18,
                            M=BM, mat="DamascusSteel")
        # Glowing gold rune spine inlaid cleanly proud of both blade flats
        gpts = [BM @ Vector((0.0, 0.01, 0.20 + 0.22 * k)) for k in range(6)]
        H.ribbon_curl("GoldRunes", gpts, [0.062, 0.068, 0.062, 0.050, 0.032, 0.008], thick=0.118, segs_w=2,
                      mat="GlowGold", role="glow")
        # Brass habaki bolster & ornate tsuba collar
        H.box_bevel("GoldTrim", (0.14, 0.34, 0.12), loc=(0, 0.02, 0.04), r=0.025, segs=2, M=BM, mat="SacredGold")
        H.box_bevel("IronGuard", (0.24, 0.44, 0.065), loc=(0, 0.02, -0.04), r=0.02, segs=2, M=BM, mat="ForgedIron")
        # Diamond crimson cord-wrapped handle
        H.cyl_mesh("CordWrap", BM @ Vector((0, 0.02, -0.08)), BM @ Vector((0, 0.02, -0.68)), 0.075, 0.068,
                   segs=10, mat="CrimsonCord")
        for r_i in range(5):
            rz = -0.14 - r_i * 0.11
            H.box_bevel("CordWrap", (0.17, 0.19, 0.055), loc=(0, 0.02, rz), rot=(0, 0, 45), r=0.015, segs=1, M=BM, mat="CrimsonCord")
        # Forged iron kunai ring pommel
        rpts = [BM @ Vector((0.0, 0.02 + math.cos(2 * math.pi * i / 18) * 0.14,
                             -0.80 + math.sin(2 * math.pi * i / 18) * 0.14)) for i in range(19)]
        H.gnarled_tube("IronGuard", rpts, [0.032] * 19, segs=7, bark_amp=0.04, cap0=False, cap1=False, mat="ForgedIron")
        # Trailing cursed ofuda strip streaming off the ring pommel
        OM = BM @ H.mat4((0, 0.02, -1.28), (12, 0, 90))
        H.curled_ofuda_mesh("CursedOfuda", W=0.22, H=0.72, T=0.012, curl=0.06, wave=0.04, seed=50 + idx, M=OM, mat="OfudaCursed")


def build_inazuma():
    """SK_Inazuma (Raijin's Rod): ornate cast-brass Buddhist Vajra lightning rod jammed into shattered asphalt + arcing bolts."""
    rnd = random.Random(505)
    H.asphalt_crater("Asphalt", radius=1.95, chunks=11, slab_h=0.28, seed=55, lift=0.40, mat="Asphalt")

    # 1. Central Vajra (Sankosho) shaft + sculpted lotus grip + bronze collars
    shaft_prof = [
        (0.06, -0.2), (0.14, 0.5), (0.18, 1.35), (0.34, 1.55), (0.20, 1.72),
        (0.28, 2.05), (0.36, 2.35), (0.28, 2.65), (0.20, 2.98), (0.38, 3.16),
        (0.22, 3.32), (0.16, 3.85), (0.09, 4.55), (0.01, 5.15),
    ]
    def lotus_fn(v, a):
        if 1.85 < v.z < 2.85:
            return Vector((v.x * (1.0 + 0.10 * math.sin(a * 8)), v.y * (1.0 + 0.10 * math.sin(a * 8)), v.z))
        return v
    H.lathe_mesh("VajraBronze", shaft_prof, segs=32, fn=lotus_fn, mat="AntiqueBronze")

    # Gold ceremonial collar rings around the lotus grip
    for zc, rc in ((1.55, 0.37), (2.35, 0.39), (3.16, 0.41)):
        cpts = [Vector((math.cos(2 * math.pi * i / 32) * rc, math.sin(2 * math.pi * i / 32) * rc, zc)) for i in range(33)]
        H.gnarled_tube("GoldTrim", cpts, [0.05] * 33, segs=8, bark_amp=0.04, cap0=False, cap1=False, mat="SacredGold")

    # 2. Four dramatic curved outer bronze Vajra lightning-claw prongs sweeping up and arcing toward apex!
    for i in range(4):
        a = 2.0 * math.pi * i / 4.0 + math.pi * 0.25
        out = Vector((math.cos(a), math.sin(a), 0.0))
        # Upper prongs
        p_up = [
            out * 0.26 + Vector((0, 0, 3.14)),
            out * 0.78 + Vector((0, 0, 3.45)),
            out * 0.86 + Vector((0, 0, 4.10)),
            out * 0.56 + Vector((0, 0, 4.68)),
            out * 0.22 + Vector((0, 0, 4.96)),
        ]
        H.gnarled_tube("VajraBronze", p_up, [0.11, 0.10, 0.085, 0.06, 0.015], segs=8, bark_amp=0.07, seed=10 + i, mat="AntiqueBronze")
        # Lower counter-prongs anchoring into the street
        p_dn = [
            out * 0.26 + Vector((0, 0, 1.56)),
            out * 0.68 + Vector((0, 0, 1.25)),
            out * 0.70 + Vector((0, 0, 0.65)),
            out * 0.42 + Vector((0, 0, 0.15)),
        ]
        H.gnarled_tube("VajraBronze", p_dn, [0.10, 0.085, 0.07, 0.025], segs=8, bark_amp=0.07, seed=20 + i, mat="AntiqueBronze")

        # Dangling brass suzu shrine bell on crimson cord hanging off each upper prong
        b_top = out * 0.80 + Vector((0, 0, 3.38))
        b_bot = b_top - Vector((0, 0, 0.48))
        H.cyl_mesh("Cords", b_top, b_bot, 0.018, 0.018, segs=6, mat="CrimsonCord")
        bp = bmesh.new()
        bmesh.ops.create_icosphere(bp, subdivisions=2, radius=0.16)
        H.set_smooth(bp, True)
        bmesh.ops.transform(bp, matrix=H.mat4(tuple(b_bot - Vector((0, 0, 0.14)))), verts=bp.verts)
        H.merge_bm("GoldTrim", bp, mat_key="SacredGold")

    # 3. Eight jagged high-voltage lightning bolts snapping from the Vajra tips down into the crater!
    for i in range(8):
        a = 2.0 * math.pi * i / 8.0 + rnd.uniform(-0.15, 0.15)
        start = Vector((math.cos(a) * 0.25, math.sin(a) * 0.25, 4.85 if i % 2 == 0 else 3.85))
        end = Vector((math.cos(a) * rnd.uniform(1.15, 1.95), math.sin(a) * rnd.uniform(1.15, 1.95), 0.18))
        segs_bolt = 9
        bpts = []
        for k in range(segs_bolt + 1):
            t = k / float(segs_bolt)
            pt = start.lerp(end, t)
            if 0 < k < segs_bolt:
                pt += Vector((rnd.uniform(-0.28, 0.28), rnd.uniform(-0.28, 0.28), rnd.uniform(-0.15, 0.15)))
            bpts.append(pt)
        H.gnarled_tube("Lightning", bpts, [0.048 * (1.0 - 0.55 * (k / segs_bolt)) for k in range(segs_bolt + 1)],
                       segs=5, bark_amp=0.0, smooth=False, mat="GlowLightning", role="glow")


def build_kanashibari():
    """SK_Kanashibari (Iron Binding): interlocking forged-iron shrine chains + antique bronze padlock & cursed ofuda."""
    R_CAGE = 1.48
    # 1. Two heavy forged-iron shackle collar bands (top & bottom binding rings)
    for z_ring in (0.65, 2.85):
        rpts = [Vector((math.cos(2 * math.pi * i / 40) * R_CAGE, math.sin(2 * math.pi * i / 40) * R_CAGE, z_ring)) for i in range(41)]
        H.gnarled_tube("IronChains", rpts, [0.095] * 41, segs=8, bark_amp=0.10, cap0=False, cap1=False, mat="ForgedIron")

    # 2. Four sweeping helical strands of TRUE interlocking 90-degree forged iron chain links!
    for s in range(4):
        a0 = 2.0 * math.pi * s / 4.0
        dir_sign = 1.0 if s % 2 == 0 else -1.0
        cpts = []
        for k in range(18):
            t = k / 17.0
            a = a0 + dir_sign * t * math.pi * 1.45
            rad = R_CAGE + 0.14 * math.sin(t * math.pi)
            z = 0.25 + 3.15 * t
            cpts.append(Vector((math.cos(a) * rad, math.sin(a) * rad, z)))
        H.chain_along("IronChains", cpts, link_len=0.46, link_w=0.25, wire_r=0.052, mat="ForgedIron")

    # 3. Heavy ornate antique bronze & forged-iron Japanese shrine padlock at front center!
    P_M = Matrix.Translation((0.0, -(R_CAGE + 0.18), 1.78)) @ Euler((R(-6), 0, 0), 'XYZ').to_matrix().to_4x4()
    # Padlock main body + raised corner bezel plates
    H.box_bevel("PadlockBronze", (0.92, 0.34, 1.06), loc=(0, 0, 0), r=0.05, segs=2, M=P_M, mat="AntiqueBronze")
    H.box_bevel("IronChains", (0.98, 0.38, 0.14), loc=(0, 0, 0.44), r=0.025, segs=2, M=P_M, mat="ForgedIron")
    H.box_bevel("IronChains", (0.98, 0.38, 0.14), loc=(0, 0, -0.44), r=0.025, segs=2, M=P_M, mat="ForgedIron")
    # Padlock arched shackle loop
    sh_pts = [P_M @ Vector((math.cos(a) * 0.28, 0.0, 0.50 + math.sin(a) * 0.42)) for a in [math.pi * i / 14.0 for i in range(15)]]
    H.gnarled_tube("IronChains", sh_pts, [0.075] * len(sh_pts), segs=8, bark_amp=0.06, mat="ForgedIron")
    # 4 corner brass rivets on lock face
    for sx in (-0.34, 0.34):
        for sz in (-0.28, 0.28):
            rv = bmesh.new()
            bmesh.ops.create_icosphere(rv, subdivisions=2, radius=0.048)
            bmesh.ops.transform(rv, matrix=P_M @ H.mat4((sx, -0.18, sz)), verts=rv.verts)
            H.merge_bm("GoldTrim", rv, mat_key="SacredGold")

    # 4. Weathered cursed Ofuda slapped diagonally across the padlock keyhole!
    H.curled_ofuda_mesh("CursedOfuda", W=0.44, H=1.28, T=0.015, curl=0.06, wave=0.03, seed=66,
                        M=P_M @ H.mat4((0.0, -0.22, -0.05), (0, 12, 0)), mat="OfudaCursed")

    # 5. Glowing crimson binding rune filaments wrapping the cage
    for z_g in (1.15, 2.35):
        gpts = [Vector((math.cos(2 * math.pi * i / 48) * (R_CAGE + 0.22),
                        math.sin(2 * math.pi * i / 48) * (R_CAGE + 0.22), z_g + 0.12 * math.sin(i * 0.5))) for i in range(49)]
        H.gnarled_tube("BindGlow", gpts, [0.028] * 49, segs=5, bark_amp=0.0, cap0=False, cap1=False, mat="GlowCrimson", role="glow")


def build_futsunushi():
    """SK_Futsunushi (Metal Ultimate — Sacred Blade Severance): colossal ceremonial obsidian-gold Odachi slammed in crater."""
    rnd = random.Random(606)
    # 1. Shattered street asphalt impact crater + radiant gold shockwave fracture veins!
    H.asphalt_crater("Asphalt", radius=2.75, chunks=14, slab_h=0.38, seed=66, lift=0.58, mat="Asphalt")
    for i in range(7):
        a = 2.0 * math.pi * i / 7.0 + 0.25
        vpts = [Vector((math.cos(a) * (0.25 + 0.55 * k) + rnd.uniform(-0.1, 0.1),
                        math.sin(a) * (0.25 + 0.55 * k) + rnd.uniform(-0.1, 0.1), 0.18 - 0.02 * k)) for k in range(6)]
        H.ribbon_curl("GoldGlow", vpts, [0.10, 0.16, 0.12, 0.08, 0.04, 0.01], thick=0.035, segs_w=2, mat="GlowGold", role="glow")

    # 2. Colossal 10.5-stud ceremonial Odachi slammed diagonally blade-down into the crater!
    # Local coords: Z=0 at guard (tsuba), blade extends along -Z (length 7.6), hilt extends along +Z (length 2.8)
    S_M = Matrix.Translation((0.0, 0.0, 6.25)) @ Euler((R(11), R(-14), R(18)), 'XYZ').to_matrix().to_4x4()
    # Curved obsidian forged great-blade (pointing DOWN into ground)
    BM = S_M @ Matrix.Rotation(math.pi, 4, 'X')  # flip so local +Z goes downward into crater
    H.forged_blade_mesh("ObsidianBlade", length=7.4, width=0.62, thick=0.18, curve=0.34, tip_frac=0.12, segs=32,
                        M=BM, mat="ObsidianBlade")
    # Glowing gold rune-edge / fuller along the obsidian blade
    gpts = [BM @ Vector((0.0, 0.34 * ((k / 18.0) ** 2) + 0.08, 0.35 + 5.6 * (k / 18.0))) for k in range(19)]
    H.ribbon_curl("GoldGlow", gpts, [0.09] * 19, thick=0.195, segs_w=2, mat="GlowGold", role="glow")

    # Brass habaki collar right below guard
    H.box_bevel("GoldFittings", (0.26, 0.70, 0.36), loc=(0, 0.0, -0.22), r=0.03, segs=2, M=S_M, mat="SacredGold")
    # Ornate wheel-shaped openwork gold & iron tsuba handguard
    t_pts = [S_M @ Vector((math.cos(2 * math.pi * i / 36) * 0.68, math.sin(2 * math.pi * i / 36) * 0.68, 0.0)) for i in range(37)]
    H.gnarled_tube("GoldFittings", t_pts, [0.095] * 37, segs=8, bark_amp=0.04, cap0=False, cap1=False, mat="SacredGold")
    H.lathe_mesh("IronFittings", [(0.15, -0.06), (0.62, -0.05), (0.62, 0.05), (0.15, 0.06)], segs=24, smooth=False, M=S_M, mat="ForgedIron")
    for k in range(8):
        a = 2.0 * math.pi * k / 8.0
        H.cyl_mesh("GoldFittings", S_M @ Vector((0, 0, 0)),
                   S_M @ Vector((math.cos(a) * 0.66, math.sin(a) * 0.66, 0)), 0.055, 0.055, segs=6, mat="SacredGold")

    # Long two-handed hilt with diamond crimson tsuka-ito cord wrap & heavy gold kashira pommel
    H.cyl_mesh("IronFittings", S_M @ Vector((0, 0, 0.08)), S_M @ Vector((0, 0, 2.72)), 0.16, 0.15, segs=12, mat="ForgedIron")
    for k in range(11):
        zh = 0.22 + k * 0.22
        H.box_bevel("CordWrap", (0.36, 0.42, 0.12), loc=(0, 0, zh), rot=(0, 0, 45), r=0.03, segs=2, M=S_M, mat="CrimsonCord")
    H.box_bevel("GoldFittings", (0.34, 0.40, 0.24), loc=(0, 0, 2.82), r=0.05, segs=2, M=S_M, mat="SacredGold")

    # Heavy 3-strand braided shimenawa rope tied snugly around the guard + 4 fluttering shide + 2 streaming ofuda!
    rope_pts = [S_M @ Vector((math.cos(2 * math.pi * i / 44) * 0.72, math.sin(2 * math.pi * i / 44) * 0.72,
                              -0.28 + 0.12 * math.sin(2 * math.pi * i / 22))) for i in range(44)]
    H.twisted_braid("Rope", rope_pts, strands=3, strand_r=0.10, orbit_r=0.08, turns=14.0, segs=6, closed=True, mat="HempRope")
    for k in range(4):
        a = 2.0 * math.pi * k / 4.0 + 0.4
        c = S_M @ Vector((math.cos(a) * 0.74, math.sin(a) * 0.74, -0.35))
        spts = [c, c + Vector((math.cos(a) * 0.15, math.sin(a) * 0.15, -0.45)),
                c + Vector((math.cos(a) * 0.32, math.sin(a) * 0.32, -0.95))]
        H.ribbon_curl("Shide", spts, [0.22, 0.24, 0.18], thick=0.02, segs_w=2, smooth=False, mat="ShidePaper")
    for idx, (ang, dz) in enumerate(((0.9, -1.6), (-2.1, -2.8))):
        pos = S_M @ Vector((math.cos(ang) * 0.65, math.sin(ang) * 0.65, dz))
        OM = Matrix.Translation(pos) @ Euler((R(28), R(-22 if idx == 0 else 25), R(math.degrees(ang))), 'XYZ').to_matrix().to_4x4()
        H.curled_ofuda_mesh("SacredOfuda", W=0.46, H=1.38, T=0.016, curl=0.12, wave=0.06, seed=80 + idx, M=OM, mat="OfudaSacred")


# =====================================================================
# BATCH 4 — 2 NEW FORBIDDEN / KEGARE (呪) MYTHIC SPELLS
# =====================================================================

def build_yomi_baku():
    """SK_YomiBaku (Corpse Purge — Forbidden): Kegare ritual seal crater, amethyst spikes & levitating horned Oni skull."""
    rnd = random.Random(707)
    # 1. Fractured asphalt perimeter + glowing violet 8-point Kegare Curse Seal (呪)
    H.asphalt_crater("Asphalt", radius=2.75, chunks=12, slab_h=0.28, seed=77, lift=0.35, mat="Asphalt")
    H.uv_plane_disc("KegareSeal", radius=2.65, z=0.08, segs=64, mat="SealYomi", role="seal")

    # 2. Ring of 14 jagged dark-amethyst Kegare crystal spikes erupting inward around the seal!
    for i in range(14):
        a = 2.0 * math.pi * i / 14.0 + rnd.uniform(-0.14, 0.14)
        rad = rnd.uniform(1.65, 2.35)
        h = rnd.uniform(1.1, 2.55) if i % 2 == 0 else rnd.uniform(0.65, 1.35)
        base = (math.cos(a) * rad, math.sin(a) * rad, -0.15)
        up = (-math.cos(a) * 0.25, -math.sin(a) * 0.25, 1.0)
        H.crystal_spike("KegareCrystals", base, up, h, rnd.uniform(0.18, 0.34),
                        sides=6, steps=4, seed=700 + i, chip=0.16, mat="KegareCrystal")

    # 3. Levitating cracked horned Japanese Oni Skull relic at the center!
    SK_M = Matrix.Translation((0.0, 0.0, 2.05)) @ Euler((R(10), R(-6), R(8)), 'XYZ').to_matrix().to_4x4()
    sk = bmesh.new()
    bmesh.ops.create_icosphere(sk, subdivisions=4, radius=0.82)
    eye_L = Vector((-0.28, -0.74, 0.06))
    eye_R = Vector((0.28, -0.74, 0.06))
    nose = Vector((0.0, -0.78, -0.18))
    for v in sk.verts:
        # Skull silhouette: wide brow/cranium, sculpted cheekbones, narrow upper jaw
        if v.co.z < -0.10:
            v.co.x *= 0.72 + 0.12 * max(0.0, -v.co.y)
            v.co.y *= 1.08
        else:
            v.co.x *= 1.02
            v.co.y *= 1.06
        v.co.z *= 1.10
        # Prominent oni brow ridge
        if -0.05 < v.co.z < 0.34 and v.co.y < -0.35:
            v.co.y -= 0.12 * math.cos(min(1.5, abs(v.co.x) * 2.2))
        # Carved dark bone fractures
        n3 = noise.fractal(v.co * 3.8 + Vector((11, 4, 7)), 0.7, 2.1, 3)
        v.co += v.co.normalized() * (n3 * 0.045)
        # Deeply recessed eye sockets & nasal cavity
        for c_pt, rx, rz, dp in ((eye_L, 0.21, 0.17, 0.30), (eye_R, 0.21, 0.17, 0.30), (nose, 0.11, 0.16, 0.24)):
            if v.co.y < -0.2:
                dx, dz = (v.co.x - c_pt.x) / rx, (v.co.z - c_pt.z) / rz
                d2 = dx * dx + dz * dz
                if d2 < 1.3:
                    v.co.y += ((1.0 - d2 / 1.3) ** 1.5) * dp
    H.set_smooth(sk, True)
    bmesh.ops.recalc_face_normals(sk, faces=sk.faces)
    bmesh.ops.transform(sk, matrix=SK_M, verts=sk.verts)
    H.merge_bm("OniSkull", sk, mat_key="CursedBone")

    # Upper jaw teeth & prominent curved oni canine fangs
    for tx in (-0.32, -0.20, -0.09, 0.09, 0.20, 0.32):
        is_fang = abs(tx) > 0.26
        fp = SK_M @ Vector((tx, -0.66 + abs(tx) * 0.35, -0.62))
        H.crystal_spike("OniSkull", fp, (SK_M.to_3x3() @ Vector((0, -0.1, -1))).normalized(),
                        0.36 if is_fang else 0.18, 0.065 if is_fang else 0.048,
                        sides=5, steps=2, seed=int(tx * 100), mat="CursedBone")

    # Twin curved forged-iron oni horns curving fiercely upward!
    for sx in (-1, 1):
        hpts = [
            SK_M @ Vector((sx * 0.34, -0.36, 0.56)),
            SK_M @ Vector((sx * 0.64, -0.58, 0.96)),
            SK_M @ Vector((sx * 0.72, -0.45, 1.48)),
            SK_M @ Vector((sx * 0.52, -0.22, 1.98)),
        ]
        H.gnarled_tube("OniHorns", hpts, [0.19, 0.14, 0.09, 0.018], segs=10, bark_amp=0.14, bark_freq=6.0,
                       seed=80 + sx, mat="ForgedIron")
        # Blazing violet spirit eye orbs & organically curling ghostly eye-flame wisps!
        ep = bmesh.new()
        bmesh.ops.create_icosphere(ep, subdivisions=2, radius=0.11)
        bmesh.ops.transform(ep, matrix=SK_M @ H.mat4((sx * 0.28, -0.64, 0.06)), verts=ep.verts)
        H.merge_bm("VioletGlow", ep, mat_key="GlowViolet", role="glow")
        wpts, wws, wrolls = [], [], []
        for k in range(16):
            t = k / 15.0
            wpts.append(SK_M @ Vector((sx * (0.28 + 0.65 * (t ** 1.1) + 0.12 * math.sin(t * math.pi * 2.0)),
                                       -0.72 + 0.42 * (t ** 1.4),
                                       0.06 + 0.92 * (t ** 0.85) + 0.10 * math.sin(t * math.pi * 2.5))))
            wws.append(0.11 * math.sin(t * math.pi) * (1.0 - 0.3 * t) + 0.008)
            wrolls.append(t * 1.8 * sx)
        H.ribbon_curl("VioletGlow", wpts, wws, thick=0.025, rolls=wrolls, segs_w=3, mat="GlowViolet", role="glow")

    # 2 cursed ofuda draped visibly across the skull's forehead/temples
    for sx in (-1, 1):
        OM = SK_M @ H.mat4((sx * 0.68, -0.44, 0.24), (10, sx * 22, sx * -28))
        H.curled_ofuda_mesh("CursedOfuda", W=0.38, H=1.18, T=0.015, curl=0.10, wave=0.05, seed=90 + sx, M=OM, mat="OfudaCursed")


def build_shikigami():
    """SK_Shikigami (Paper Crow / Yatagarasu — Forbidden): razor-crisp layered origami spirit crow mid-glide."""
    # Helper to build crisp flat-folded origami triangular/quad panels with clean [0,1] UVs mapped to OrigamiPaper!
    def origami_plate(pts3d, uvs, thick=0.028, mat="OrigamiPaper"):
        p = bmesh.new()
        n = len(pts3d)
        # Compute normal to offset top & bottom thickness
        v0, v1, v2 = Vector(pts3d[0]), Vector(pts3d[1]), Vector(pts3d[2])
        nrm = (v1 - v0).cross(v2 - v0)
        nrm = nrm.normalized() if nrm.length > 1e-6 else Vector((0, 0, 1))
        top = [p.verts.new(Vector(q) + nrm * (thick * 0.5)) for q in pts3d]
        bot = [p.verts.new(Vector(q) - nrm * (thick * 0.5)) for q in pts3d]
        uvl = p.loops.layers.uv.verify()
        ft = p.faces.new(top)
        fb = p.faces.new(list(reversed(bot)))
        ft.smooth = False
        fb.smooth = False
        for lp, uv in zip(ft.loops, uvs):
            lp[uvl].uv = uv
        for lp, uv in zip(fb.loops, reversed(uvs)):
            lp[uvl].uv = uv
        for i in range(n):
            j = (i + 1) % n
            fs = p.faces.new((bot[i], bot[j], top[j], top[i]))
            fs.smooth = False
            for lp in fs.loops:
                lp[uvl].uv = uvs[i]
        bmesh.ops.recalc_face_normals(p, faces=p.faces)
        H.merge_bm("OrigamiCrow", p, mat_key=mat, role="ofuda", custom_uv=True)

    Z0 = 1.65  # flying glide height
    # 1. Razor-crisp diamond-folded origami torso/fuselage (left & right mirrored folded planes!)
    for sx in (-1, 1):
        # Upper back diamond (shows the crimson 式 shrine crest right across the crow's back!)
        origami_plate(
            [(0.0, -0.82, Z0 + 0.14), (sx * 0.42, -0.10, Z0 + 0.24),
             (0.0, 0.78, Z0 + 0.12), (0.0, -0.05, Z0 + 0.34)],
            [(0.50, 0.88), (0.50 + sx * 0.34, 0.52), (0.50, 0.14), (0.50, 0.52)],
        )
        # Lower chest keel fold
        origami_plate(
            [(0.0, -0.82, Z0 + 0.14), (sx * 0.42, -0.10, Z0 + 0.24),
             (0.0, 0.78, Z0 + 0.12), (0.0, -0.20, Z0 - 0.28)],
            [(0.50, 0.85), (0.50 + sx * 0.32, 0.50), (0.50, 0.15), (0.50, 0.50)],
        )
        # Neck & crested origami head planes
        origami_plate(
            [(0.0, -0.78, Z0 + 0.16), (sx * 0.20, -1.18, Z0 + 0.42),
             (0.0, -1.32, Z0 + 0.52), (0.0, -0.95, Z0 + 0.58)],
            [(0.50, 0.75), (0.50 + sx * 0.18, 0.85), (0.50, 0.94), (0.50, 0.88)],
        )
        origami_plate(
            [(0.0, -0.78, Z0 + 0.16), (sx * 0.20, -1.18, Z0 + 0.42),
             (0.0, -1.32, Z0 + 0.52), (0.0, -1.06, Z0 + 0.24)],
            [(0.50, 0.75), (0.50 + sx * 0.18, 0.85), (0.50, 0.94), (0.50, 0.82)],
        )
        # Sweeping multi-layered pleated origami WINGS! (Inner + Mid + 5 stepped razor primary wingtips)
        origami_plate(
            [(sx * 0.38, -0.16, Z0 + 0.24), (sx * 1.32, -0.52, Z0 + 0.62),
             (sx * 1.18, 0.36, Z0 + 0.34), (sx * 0.34, 0.48, Z0 + 0.18)],
            [(0.22, 0.72), (0.88, 0.92), (0.82, 0.22), (0.20, 0.26)],
        )
        # Outer angled wing blade fold
        origami_plate(
            [(sx * 1.32, -0.52, Z0 + 0.62), (sx * 2.18, -0.25, Z0 + 0.92),
             (sx * 1.92, 0.44, Z0 + 0.58), (sx * 1.18, 0.36, Z0 + 0.34)],
            [(0.18, 0.85), (0.94, 0.94), (0.86, 0.22), (0.16, 0.26)],
        )
        # 5 stepped razor-sharp folded primary wingtip feathers fanning backward!
        for f_i in range(5):
            ft = f_i / 4.0
            root_x = sx * (1.28 + 0.72 * (1.0 - ft))
            root_y = -0.18 + 0.62 * ft
            root_z = Z0 + 0.52 + 0.34 * (1.0 - ft)
            tip_x = root_x + sx * (0.72 - 0.18 * ft)
            tip_y = root_y + 0.42 + 0.26 * ft
            tip_z = root_z + 0.16 - 0.18 * ft
            origami_plate(
                [(root_x, root_y - 0.12, root_z), (tip_x, tip_y, tip_z), (root_x - sx * 0.14, root_y + 0.16, root_z - 0.05)],
                [(0.12, 0.18), (0.94, 0.94), (0.14, 0.88)], thick=0.022,
            )

    # Sharp metallic-gold origami beak & flush-seated blazing crimson crow eyes!
    H.crystal_spike("BeakAndClaws", (0.0, -1.26, Z0 + 0.38), (0.0, -1.0, -0.18), 0.58, 0.11, sides=4, steps=2, seed=1, mat="SacredGold")
    for sx in (-1, 1):
        ep = bmesh.new()
        bmesh.ops.create_icosphere(ep, subdivisions=2, radius=0.040)
        bmesh.ops.transform(ep, matrix=H.mat4((sx * 0.095, -1.17, Z0 + 0.43), scale=(0.8, 1.15, 0.85)), verts=ep.verts)
        H.merge_bm("CrowEyes", ep, mat_key="GlowCrimson", role="glow")

    # Fanned 5-blade layered origami tail plumage
    for t_i in range(-2, 3):
        a = t_i * 0.24
        origami_plate(
            [(t_i * 0.08, 0.66, Z0 + 0.12),
             (t_i * 0.12 + math.sin(a) * 1.15, 0.66 + math.cos(a) * 1.25, Z0 + 0.04 - abs(t_i) * 0.04),
             (t_i * 0.08 + 0.12, 0.72, Z0 + 0.08)],
            [(0.15, 0.15), (0.92, 0.92), (0.85, 0.18)], thick=0.024,
        )

    # Authentic mythical 3-legged Yatagarasu folded claws anchored firmly inside chest keel!
    for lx in (-0.16, 0.0, 0.16):
        H.cyl_mesh("BeakAndClaws", (lx * 0.6, -0.14, Z0 - 0.02), (lx * 1.15, 0.08, Z0 - 0.52), 0.032, 0.024, segs=6, mat="SacredGold")
        for ca in (-0.45, 0.0, 0.45):
            H.crystal_spike("BeakAndClaws", (lx * 1.15, 0.08, Z0 - 0.52),
                            (math.sin(ca) * 0.6, -0.85, -0.35), 0.24, 0.025, sides=4, steps=2, seed=int((lx + 1) * 10), mat="SacredGold")

    # 6 glowing gold-ink feather trail ribbons streaming gracefully behind the wingtips & tail!
    for sx in (-1, 1):
        for k in range(3):
            x0 = sx * (1.1 + 0.55 * k)
            y0 = 0.25 + 0.18 * k
            z0 = Z0 + 0.42 + 0.22 * k
            rpts = [Vector((x0 + sx * 0.08 * j, y0 + 0.42 * j, z0 - 0.06 * j + 0.10 * math.sin(j * 0.9 + k))) for j in range(10)]
            H.ribbon_curl("InkTrails", rpts, [0.02, 0.14, 0.16, 0.12, 0.09, 0.06, 0.04, 0.025, 0.015, 0.005],
                          thick=0.02, rolls=[0.25 * j for j in range(10)], segs_w=3, mat="GlowGold", role="glow")


# =====================================================================
# REGISTRY & CLI ENTRYPOINT (ALL 17 SPELLS!)
# =====================================================================
SPELLS = {
    # Batch 1 — 7 Reworked Base Spells
    "SK_Ofuda":       (build_ofuda,       (-0.35, -1.0, 0.18), 2.55, False),
    "SK_Ibara":       (build_ibara,       (-0.55, -1.0, 0.42), 2.25, True),
    "SK_Shimenawa":   (build_shimenawa,   (-0.45, -1.0, 0.72), 2.05, True),
    "SK_Onibi":       (build_onibi,       (-0.50, -1.0, 0.25), 2.25, True),
    "SK_Kodama":      (build_kodama,      (-0.38, -1.0, 0.22), 2.15, True),
    "SK_Ishigaki":    (build_ishigaki,    (-0.50, -1.0, 0.30), 2.05, True),
    "SK_Iwanami":     (build_iwanami,     (-0.52, -1.0, 0.38), 2.20, True),
    # Batch 2 — 4 New WATER (水) Spells
    "SK_Kiri":        (build_kiri,        (-0.50, -1.0, 0.35), 2.15, True),
    "SK_Hisame":      (build_hisame,      (-0.48, -1.0, 0.26), 2.15, True),
    "SK_Suikyo":      (build_suikyo,      (-0.45, -1.0, 0.48), 2.15, True),
    "SK_Mizuchi":     (build_mizuchi,     (-0.82, -0.68, 0.24), 2.15, True),
    # Batch 3 — 4 New METAL (金) Spells
    "SK_Yaiba":       (build_yaiba,       (-0.32, -1.0, 0.24), 2.25, True),
    "SK_Inazuma":     (build_inazuma,     (-0.48, -1.0, 0.30), 2.20, True),
    "SK_Kanashibari": (build_kanashibari, (-0.38, -1.0, 0.24), 2.20, True),
    "SK_Futsunushi":  (build_futsunushi,  (-0.48, -1.0, 0.26), 2.15, True),
    # Batch 4 — 2 New FORBIDDEN / KEGARE (呪) Spells
    "SK_YomiBaku":    (build_yomi_baku,   (-0.40, -1.0, 0.36), 2.15, True),
    "SK_Shikigami":   (build_shikigami,   (-0.52, -1.0, 0.46), 2.15, True),
}

BATCHES = {
    "batch1": ["SK_Ofuda", "SK_Ibara", "SK_Shimenawa", "SK_Onibi", "SK_Kodama", "SK_Ishigaki", "SK_Iwanami"],
    "batch2": ["SK_Kiri", "SK_Hisame", "SK_Suikyo", "SK_Mizuchi"],
    "batch3": ["SK_Yaiba", "SK_Inazuma", "SK_Kanashibari", "SK_Futsunushi"],
    "batch4": ["SK_YomiBaku", "SK_Shikigami"],
}


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["all"]
    targets = []
    for a in argv:
        if a == "all":
            targets.extend(list(SPELLS.keys()))
        elif a in BATCHES:
            targets.extend(BATCHES[a])
        elif a in SPELLS:
            targets.append(a)
    seen = set()
    ordered = [x for x in targets if not (x in seen or seen.add(x))]
    for nm in ordered:
        fn, cam_dir, dist_mult, do_bake = SPELLS[nm]
        H.finalize_piece(nm, fn, cam_dir=cam_dir, dist_mult=dist_mult, tex_size=1024, bake=do_bake)


if __name__ == "__main__":
    main()
