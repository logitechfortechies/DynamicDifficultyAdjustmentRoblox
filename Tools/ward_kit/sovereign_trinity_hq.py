# sovereign_trinity_hq.py — Builds Sovereign #2 (IZANAMI) & Sovereign #3 (IZANAGI) in Blender 5.3.1 (RTX OPTIX GPU):
#   Weapons:
#     - WS_Shotgun_IzanamiRuin   (0.05% Sovereign Shotgun — Abyssal Crimson-Obsidian, Blood-Moon Halo, Scythe Bayonet)
#     - WS_Rifle_IzanagiGenesis  (0.05% Sovereign HuntingRifle — Celestial Marble-Gold, Astrolabe Halo, Amenonuhoko Rail-Spear)
#   Spells:
#     - SK_Izanami               (0.05% Sovereign Spell — Colossal Gate of Yomi Torii, Blood-Moon Eclipse, Chains & Soul Vortex)
#     - SK_Izanagi               (0.05% Sovereign Spell — Triple-Ring Celestial Astrolabe, Amenonuhoko Spear & Lotus Sanctuary)
import bpy
import bmesh
import math
import os
import sys
import random
from mathutils import Vector, Matrix, Euler

THIS_DIR = os.path.dirname(os.path.abspath(__file__))
if THIS_DIR not in sys.path:
    sys.path.insert(0, THIS_DIR)

import weapon_skins_hq as WS
import hq_spell_lib as H

R = math.radians


# =====================================================================
# 1. SOVEREIGN WEAPON #2: WS_Shotgun_IzanamiRuin (Shotgun)
# =====================================================================
def build_izanami_weapon():
    spec = {
        "id": "WS_Shotgun_IzanamiRuin",
        "weapon": "Shotgun",
        "rarity": "Sovereign",
        "glow_col": (1.0, 0.14, 0.42),  # Abyssal Crimson-Magenta Soulfire
        "mats": {
            "primary": dict(
                base_col=(0.024, 0.014, 0.032),  # Void Obsidian-Plum
                sec_col=(0.98, 0.09, 0.28),      # Glowing Blood-Crimson Kintsugi veins
                pattern="cracks",
                metal=0.84,
                rough=0.18,
                scale=3.8,
                bump=0.16,
                wear_col=None,
            ),
            "secondary": dict(
                base_col=(0.024, 0.014, 0.032),  # Deep Abyssal Void-Obsidian body/stock/pump
                sec_col=(0.98, 0.08, 0.28),      # Glowing Blood-Crimson Kintsugi veins
                pattern="cracks",
                metal=0.58,
                rough=0.22,
                scale=3.4,
                bump=0.14,
                wear_col=None,
            ),
            "accent": dict(
                base_col=(0.92, 0.56, 0.24),     # Dark Burnished Crimson-Gold
                sec_col=(0.52, 0.18, 0.14),
                pattern="solid",
                metal=0.92,
                rough=0.16,
                scale=6.0,
                wear_col=None,
            ),
        },
        "extra": "shotgun_izanami_sovereign",
    }

    orig_build_extra = WS.build_extra_attachments

    def izanami_extra(sp, mats):
        if sp["extra"] != "shotgun_izanami_sovereign":
            return orig_build_extra(sp, mats)

        skin_id = sp["id"]
        orn_bm = bmesh.new()
        acc_bm = bmesh.new()
        glow_bm = bmesh.new()

        # 1) Cantilevered Blood-Moon Underworld Halo Ring (tilted 28 deg around front-mid barrel!)
        halo_center = Vector((0.0, -3.95, 0.26))
        halo_M = Matrix.Translation(halo_center) @ Euler((R(14), R(0), R(28)), 'XYZ').to_matrix().to_4x4()
        R_HALO = 0.48
        segs = 44
        ring_pts = [halo_M @ Vector((math.cos(2 * math.pi * i / segs) * R_HALO, 0.0, math.sin(2 * math.pi * i / segs) * R_HALO)) for i in range(segs)]
        WS.add_tube(acc_bm, ring_pts, [0.036] * segs, segs=8, closed_loop=True)
        # Inner crimson soulfire corona ring
        R_IN = 0.38
        in_pts = [halo_M @ Vector((math.cos(2 * math.pi * i / segs) * R_IN, 0.0, math.sin(2 * math.pi * i / segs) * R_IN)) for i in range(segs)]
        WS.add_tube(glow_bm, in_pts, [0.020] * segs, segs=6, closed_loop=True)
        # 10 jagged skeletal underworld spines + 5 glowing crimson magatama soul-gems
        for k in range(10):
            a = k * (math.pi * 2.0 / 10.0)
            p_base = halo_M @ Vector((math.cos(a) * R_HALO, 0.0, math.sin(a) * R_HALO))
            d_out = (halo_M.to_3x3() @ Vector((math.cos(a), 0.0, math.sin(a)))).normalized()
            WS.add_ice_shard(acc_bm, p_base, d_out, length=0.22 if k % 2 == 0 else 0.14, radius=0.038, sides=4)
            if k % 2 == 1:
                p_gem = halo_M @ Vector((math.cos(a) * (R_HALO - 0.04), 0.0, math.sin(a) * (R_HALO - 0.04)))
                WS.add_ice_shard(glow_bm, p_gem, d_out, length=0.14, radius=0.044, sides=4)

        # 2) Sculpted Jagged Dragon-Spine Curved Heatshield + Obsidian Side Armor Shrouds
        WS.add_heatshield(acc_bm, -5.08, -2.25, cz=0.26, rx=0.18, rz=0.23, ribs=8, spike_spine=True)
        for sx in (-1, 1):
            for k in range(3):
                yy = -1.65 - k * 0.95
                WS.add_ice_shard(orn_bm, (sx * 0.18, yy, 0.42), (sx * 0.36, 0.72, 0.56), length=0.52 - k * 0.04, radius=0.056, sides=4)
                WS.add_ice_shard(glow_bm, (sx * 0.19, yy - 0.03, 0.45), (sx * 0.38, 0.70, 0.58), length=0.36, radius=0.024, sides=4)
            # Flush recessed crimson soulfire plasma channels along barrel & receiver
            WS.add_box(glow_bm, (0.024, 2.55, 0.045), loc=(sx * 0.155, -3.65, 0.28))
            WS.add_box(glow_bm, (0.024, 1.48, 0.042), loc=(sx * 0.152, -1.35, 0.16))

        # 3) Underbarrel Yomi Scythe-Cleaver Bayonet (curved crimson-gold underworld blade!)
        WS.add_astral_bayonet(acc_bm, glow_bm, y_front=-5.48, y_back=-2.95, cz=-0.06)
        for sx in (-1, 1):
            WS.add_box(orn_bm, (0.06, 1.12, 0.12), loc=(sx * 0.10, -3.55, 0.06), rot=(0, sx * 10, 0), bevel=0.015)

        # 4) Swept Oni-Crown Receiver Horns + Braided Gold-Crimson Shimenawa Stock Collar + Cursed Ofuda
        WS.add_oni_horns(acc_bm, y_base=-1.35, z_base=0.46, spread_x=0.14, length=1.12, height=0.36, r0=0.054)
        WS.add_shimenawa_wrap(acc_bm, center_y=0.18, center_z=-0.22, rx=0.20, rz=0.34, turns=3, y_span=0.72, strand_r=0.048)
        WS.add_box(glow_bm, (0.045, 0.14, 0.055), loc=(0.0, -5.36, 0.46))
        ofuda_obj = WS.add_dangling_ofuda(skin_id, loc=(0.22, -2.05, 0.10), rot=(4, -14, 92), scale=1.22, kind="cursed")

        out_solid = []
        if len(orn_bm.verts) > 0:
            out_solid.append(WS.create_obj_from_bm(f"{skin_id}_Ornament", orn_bm, mat=mats["primary"], smooth=False))
        else:
            orn_bm.free()
        if len(acc_bm.verts) > 0:
            out_solid.append(WS.create_obj_from_bm(f"{skin_id}_Trim", acc_bm, mat=mats["accent"], smooth=False))
        else:
            acc_bm.free()
        glow_obj = WS.create_obj_from_bm(f"{skin_id}_GlowExtra", glow_bm, mat=mats["glow"], smooth=True) if len(glow_bm.verts) > 0 else None
        if glow_obj is None:
            glow_bm.free()
        return out_solid, glow_obj, ofuda_obj

    WS.build_extra_attachments = izanami_extra
    try:
        return WS.build_skin(spec)
    finally:
        WS.build_extra_attachments = orig_build_extra


# =====================================================================
# 2. SOVEREIGN WEAPON #3: WS_Rifle_IzanagiGenesis (HuntingRifle)
# =====================================================================
def build_izanagi_weapon():
    spec = {
        "id": "WS_Rifle_IzanagiGenesis",
        "weapon": "HuntingRifle",
        "rarity": "Sovereign",
        "glow_col": (0.24, 1.0, 0.72),  # Starlight Emerald-Jade Genesis Core
        "mats": {
            "primary": dict(
                base_col=(0.93, 0.92, 0.89),     # Celestial Pearl-White Marble
                sec_col=(1.0, 0.78, 0.22),       # 24K Imperial Gold Kintsugi veins
                pattern="cracks",
                metal=0.34,
                rough=0.16,
                scale=3.4,
                bump=0.12,
                wear_col=None,
            ),
            "secondary": dict(
                base_col=(0.032, 0.20, 0.16),    # Deep Imperial Celadon Jade
                sec_col=(1.0, 0.80, 0.26),       # 24K Gold filigree pinstripes
                pattern="printstream",
                metal=0.42,
                rough=0.18,
                scale=2.4,
                angle=32,
                wear_col=None,
            ),
            "accent": dict(
                base_col=(1.0, 0.80, 0.24),      # Pure 24K Imperial Gold
                sec_col=(0.82, 0.56, 0.12),
                pattern="solid",
                metal=0.95,
                rough=0.13,
                scale=6.0,
                wear_col=None,
            ),
        },
        "extra": "rifle_izanagi_sovereign",
    }

    orig_build_extra = WS.build_extra_attachments

    def izanagi_extra(sp, mats):
        if sp["extra"] != "rifle_izanagi_sovereign":
            return orig_build_extra(sp, mats)

        skin_id = sp["id"]
        orn_bm = bmesh.new()
        acc_bm = bmesh.new()
        glow_bm = bmesh.new()

        # 1) Cantilevered Double-Ring Celestial Astrolabe Halo around the long sniper barrel!
        halo_center = Vector((0.0, -4.18, 0.54))
        halo_M = Matrix.Translation(halo_center) @ Euler((R(16), R(0), R(30)), 'XYZ').to_matrix().to_4x4()
        R_OUT = 0.52
        segs = 44
        out_pts = [halo_M @ Vector((math.cos(2 * math.pi * i / segs) * R_OUT, 0.0, math.sin(2 * math.pi * i / segs) * R_OUT)) for i in range(segs)]
        WS.add_tube(acc_bm, out_pts, [0.034] * segs, segs=8, closed_loop=True)
        # Counter-tilted inner glowing emerald starlight ring
        halo_M2 = Matrix.Translation(halo_center) @ Euler((R(-14), R(0), R(-24)), 'XYZ').to_matrix().to_4x4()
        R_IN = 0.40
        in_pts = [halo_M2 @ Vector((math.cos(2 * math.pi * i / segs) * R_IN, 0.0, math.sin(2 * math.pi * i / segs) * R_IN)) for i in range(segs)]
        WS.add_tube(glow_bm, in_pts, [0.019] * segs, segs=6, closed_loop=True)
        # 8 golden celestial sun-spear rays + 4 jade star-diamonds
        for k in range(8):
            a = k * (math.pi * 2.0 / 8.0)
            p_base = halo_M @ Vector((math.cos(a) * R_OUT, 0.0, math.sin(a) * R_OUT))
            d_out = (halo_M.to_3x3() @ Vector((math.cos(a), 0.0, math.sin(a)))).normalized()
            WS.add_ice_shard(acc_bm, p_base, d_out, length=0.24 if k % 2 == 0 else 0.14, radius=0.035, sides=4)
            if k % 2 == 0:
                p_gem = halo_M @ Vector((math.cos(a) * (R_OUT - 0.06), 0.0, math.sin(a) * (R_OUT - 0.06)))
                WS.add_ice_shard(glow_bm, p_gem, d_out, length=0.16, radius=0.042, sides=4)

        # 2) Twin Elongated Starlight Rail-Spear Prongs flanking the long sniper barrel (Amenonuhoko Railgun!)
        for sx in (-1, 1):
            WS.add_box(acc_bm, (0.042, 2.75, 0.065), loc=(sx * 0.14, -4.10, 0.56), rot=(0, sx * 12, 0), bevel=0.012)
            WS.add_ice_shard(acc_bm, (sx * 0.14, -5.45, 0.56), (0.0, -1.0, 0.0), length=0.58, radius=0.044, sides=4)
            WS.add_box(glow_bm, (0.022, 3.65, 0.036), loc=(sx * 0.165, -3.55, 0.44))
            # Swept celestial wing crests along the scope & forend
            WS.add_ice_shard(acc_bm, (sx * 0.17, -2.95, 0.72), (sx * 0.34, 0.65, 0.72), length=0.62, radius=0.058, sides=4)
            WS.add_ice_shard(orn_bm, (sx * 0.18, -2.05, 0.96), (sx * 0.44, 0.58, 0.74), length=0.56, radius=0.056, sides=4)
            WS.add_ice_shard(glow_bm, (sx * 0.18, -2.92, 0.74), (sx * 0.36, 0.64, 0.72), length=0.40, radius=0.025, sides=4)

        # 3) Underbarrel Celestial Spear-Blade Fin + Glowing Emerald Scope Halo Ring
        WS.add_astral_bayonet(acc_bm, glow_bm, y_front=-5.52, y_back=-3.10, cz=0.22)
        WS.add_cylinder(glow_bm, 0.220, 0.055, loc=(0.0, -3.26, 0.96), rot=(90, 0, 0), segs=24)
        WS.add_cylinder(acc_bm, 0.235, 0.06, loc=(0.0, -3.18, 0.96), rot=(90, 0, 0), segs=24)

        # 4) Braided 24K Gold Shimenawa around forend & scope + Fluttering Sacred Ofuda
        WS.add_shimenawa_wrap(acc_bm, center_y=-3.55, center_z=0.38, rx=0.22, rz=0.29, turns=3, y_span=0.78, strand_r=0.040)
        WS.add_shimenawa_wrap(acc_bm, center_y=-1.65, center_z=0.96, rx=0.23, rz=0.23, turns=2, y_span=0.48, strand_r=0.032)
        ofuda_obj = WS.add_dangling_ofuda(skin_id, loc=(0.24, -2.55, 0.36), rot=(5, -12, 92), scale=1.22, kind="sacred")

        out_solid = []
        if len(orn_bm.verts) > 0:
            out_solid.append(WS.create_obj_from_bm(f"{skin_id}_Ornament", orn_bm, mat=mats["primary"], smooth=False))
        else:
            orn_bm.free()
        if len(acc_bm.verts) > 0:
            out_solid.append(WS.create_obj_from_bm(f"{skin_id}_Trim", acc_bm, mat=mats["accent"], smooth=False))
        else:
            acc_bm.free()
        glow_obj = WS.create_obj_from_bm(f"{skin_id}_GlowExtra", glow_bm, mat=mats["glow"], smooth=True) if len(glow_bm.verts) > 0 else None
        if glow_obj is None:
            glow_bm.free()
        return out_solid, glow_obj, ofuda_obj

    WS.build_extra_attachments = izanagi_extra
    try:
        return WS.build_skin(spec)
    finally:
        WS.build_extra_attachments = orig_build_extra


# =====================================================================
# 3. SOVEREIGN SPELL #2: SK_Izanami (Gate of Yomi — Underworld Sovereign)
# =====================================================================
def build_izanami_spell():
    """SK_Izanami (0.05% Sovereign Spell): Colossal Shattered Crimson-Obsidian Yomi Torii Gate rising from a
    fractured underworld abyss, framing a blazing Blood-Moon Eclipse, cursed iron chains & twin crimson soul-vortices."""
    rnd = random.Random(666)

    # 1) Fractured Underworld Basalt Crater + SealYomi ground seal + Erupting Kegare Amethyst Spires
    H.asphalt_crater("BasaltRift", radius=3.35, chunks=16, slab_h=0.46, seed=66, lift=0.72, mat="Basalt")
    H.uv_plane_disc("YomiSeal", radius=3.05, z=0.09, segs=64, mat="SealYomi", role="seal")
    for i in range(10):
        a = 2.0 * math.pi * i / 10.0 + 0.14
        rad_c = 2.65 + (i % 2) * 0.42
        base_p = Vector((math.cos(a) * rad_c, math.sin(a) * rad_c, 0.25))
        dir_v = Vector((math.cos(a) * 0.45, math.sin(a) * 0.45, 0.92)).normalized()
        H.crystal_spike("KegareSpire", base_p, dir_v, 1.55 + (i % 3) * 0.45, 0.28, sides=5, steps=3, seed=60 + i, mat="KegareCrystal")
        # Glowing crimson-violet magma rift veins radiating from center
        vpts = [
            Vector((math.cos(a) * (0.25 + 0.56 * k), math.sin(a) * (0.25 + 0.56 * k), 0.17 - 0.02 * k))
            for k in range(6)
        ]
        mat_k = "GlowCrimson" if i % 2 == 0 else "GlowViolet"
        grp_k = "CrimsonGlow" if i % 2 == 0 else "VioletGlow"
        H.ribbon_curl(grp_k, vpts, [0.10, 0.16, 0.13, 0.08, 0.04, 0.01], thick=0.036, segs_w=2, mat=mat_k, role="glow")

    # 2) Colossal Crimson-Obsidian Yomi Torii Gate (7.6 studs tall, slightly tilted with dramatic grandeur!)
    GM = Matrix.Translation((0.0, 0.15, 0.0)) @ Euler((R(4), R(-5), R(10)), 'XYZ').to_matrix().to_4x4()
    # Twin tapering pillar columns (Hashira) with granite pedestals & golden collars
    for sx in (-1, 1):
        p_bot = GM @ Vector((sx * 2.15, 0.0, 0.0))
        p_top = GM @ Vector((sx * 1.92, 0.0, 6.95))
        H.cyl_mesh("ToriiPillars", p_bot, p_top, 0.38, 0.30, segs=16, mat="CrimsonCord")
        # Basalt nemaki pillar base + obsidian-gold collar bands
        H.cyl_mesh("ToriiBases", GM @ Vector((sx * 2.15, 0.0, -0.10)), GM @ Vector((sx * 2.15, 0.0, 1.15)), 0.52, 0.44, segs=12, mat="ObsidianBlade")
        H.cyl_mesh("GoldTrim", GM @ Vector((sx * 2.10, 0.0, 1.15)), GM @ Vector((sx * 2.09, 0.0, 1.38)), 0.46, 0.44, segs=12, mat="SacredGold")
        H.cyl_mesh("GoldTrim", GM @ Vector((sx * 1.96, 0.0, 5.42)), GM @ Vector((sx * 1.95, 0.0, 5.66)), 0.38, 0.38, segs=12, mat="SacredGold")
        # Glowing crimson rune strips inlaid down both pillars
        rpts = [GM @ Vector((sx * (2.10 - 0.18 * (k / 10.0)), -0.35, 1.45 + 3.85 * (k / 10.0))) for k in range(11)]
        H.ribbon_curl("CrimsonGlow", rpts, [0.10] * 11, thick=0.05, segs_w=2, mat="GlowCrimson", role="glow")

    # Lower crossbeam (Nuki) with projecting end wedges
    H.box_bevel("ToriiPillars", (5.85, 0.36, 0.48), loc=(0.0, 0.0, 5.54), r=0.05, segs=2, M=GM, mat="CrimsonCord")
    for sx in (-1, 1):
        H.box_bevel("GoldTrim", (0.28, 0.44, 0.58), loc=(sx * 2.86, 0.0, 5.54), r=0.04, segs=2, M=GM, mat="SacredGold")

    # Swept upturned Kasagi upper lintel (dramatic crescent dragon-wing eaves!)
    kasagi_pts = []
    kasagi_r = []
    for i in range(25):
        t = (i / 24.0) * 2.0 - 1.0  # -1..+1
        x = t * 3.85
        z = 6.92 + 0.88 * (t * t) ** 1.45
        kasagi_pts.append(GM @ Vector((x, 0.0, z)))
        kasagi_r.append(0.38 - 0.08 * abs(t))
    H.gnarled_tube("ToriiRoof", kasagi_pts, kasagi_r, segs=10, bark_amp=0.02, mat="ObsidianBlade")
    # Glowing crimson underside arch & golden spine crest along Kasagi
    crest_pts = [GM @ Vector(((i / 24.0 * 2 - 1) * 3.72, 0.0, 7.26 + 0.86 * (abs(i / 24.0 * 2 - 1) ** 2.9))) for i in range(25)]
    H.gnarled_tube("GoldTrim", crest_pts, [0.11] * 25, segs=6, bark_amp=0.01, mat="SacredGold")

    # Center Cursed Tablet (Gakuzuka) between Nuki and Kasagi
    H.box_bevel("ToriiRoof", (0.86, 0.44, 1.38), loc=(0.0, 0.0, 6.24), r=0.05, segs=2, M=GM, mat="ObsidianBlade")
    H.box_bevel("CrimsonGlow", (0.58, 0.50, 1.04), loc=(0.0, 0.0, 6.24), r=0.03, segs=1, M=GM, mat="GlowCrimson", role="glow")

    # 3) Colossal Blood-Moon Eclipse Portal hovering inside the Torii Arch!
    moon_c = GM @ Vector((0.0, 0.15, 3.65))
    # Dark eclipsed obsidian core disc
    eb = bmesh.new()
    bmesh.ops.create_icosphere(eb, subdivisions=3, radius=1.22)
    for v in eb.verts:
        v.co.y *= 0.24
    bmesh.ops.transform(eb, matrix=Matrix.Translation(moon_c) @ GM.to_3x3().to_4x4(), verts=eb.verts)
    H.set_smooth(eb, True)
    H.merge_bm("EclipseCore", eb, mat_key="HollowVoid")

    # Blazing Crimson Inner Corona Ring + Outer Violet Eclipse Ring + 8 Floating Soul-Orbs
    R_CR = 1.42
    cr_pts = [moon_c + (GM.to_3x3() @ Vector((math.cos(2 * math.pi * i / 48) * R_CR, 0.0, math.sin(2 * math.pi * i / 48) * R_CR))) for i in range(49)]
    H.gnarled_tube("CrimsonGlow", cr_pts, [0.13] * 49, segs=8, bark_amp=0.04, cap0=False, cap1=False, mat="GlowCrimson", role="glow")
    R_VR = 1.92
    vr_pts = [moon_c + (GM.to_3x3() @ Vector((math.cos(2 * math.pi * i / 48) * R_VR, 0.0, math.sin(2 * math.pi * i / 48) * R_VR))) for i in range(49)]
    H.gnarled_tube("VioletGlow", vr_pts, [0.065] * 49, segs=6, bark_amp=0.02, cap0=False, cap1=False, mat="GlowViolet", role="glow")
    for k in range(8):
        a = k * (math.pi * 2.0 / 8.0) + 0.2
        op = moon_c + (GM.to_3x3() @ Vector((math.cos(a) * 1.72, -0.18, math.sin(a) * 1.72)))
        ob = bmesh.new()
        bmesh.ops.create_icosphere(ob, subdivisions=2, radius=0.13)
        bmesh.ops.transform(ob, matrix=Matrix.Translation(op), verts=ob.verts)
        H.set_smooth(ob, True)
        H.merge_bm("CrimsonGlow" if k % 2 == 0 else "VioletGlow", ob, mat_key="GlowCrimson" if k % 2 == 0 else "GlowViolet", role="glow")

    # 4) Twin Heavy Forged-Iron Underworld Chains sweeping across the pillars + Twin Rising Crimson/Violet Soul-Vortices!
    for sx in (-1, 1):
        cpts = [
            GM @ Vector((sx * 2.15, -0.35, 5.15)),
            GM @ Vector((sx * 1.45, -0.78, 3.35)),
            GM @ Vector((sx * 1.95, -0.85, 1.55)),
            GM @ Vector((sx * 2.55, -0.45, 0.25)),
        ]
        H.twisted_braid("IronChains", cpts, strands=2, strand_r=0.085, orbit_r=0.075, turns=12.0, segs=6, closed=False, mat="ForgedIron")

    for strand in range(2):
        phase = strand * math.pi
        mat_k = "GlowCrimson" if strand == 0 else "GlowViolet"
        grp_k = "CrimsonGlow" if strand == 0 else "VioletGlow"
        pts, rads = [], []
        N = 44
        for i in range(N + 1):
            t = i / float(N)
            ang = phase + t * math.pi * 3.6
            rad = 2.65 * (1.0 - 0.38 * t) + 0.24 * math.sin(t * math.pi * 5.0)
            z = 0.25 + t * 7.2
            pts.append(Vector((math.cos(ang) * rad, math.sin(ang) * rad, z)))
            rads.append(0.11 * (1.0 - 0.45 * abs(t - 0.5)) + 0.025)
        H.gnarled_tube(grp_k, pts, rads, segs=6, bark_amp=0.14, bark_freq=6.0, seed=700 + strand, mat=mat_k, role="glow")

    # 5) 4 Floating Cursed Blood-Ofuda Talismans orbiting the Gate of Yomi!
    for k in range(4):
        a = k * (math.pi * 2.0 / 4.0) + 0.55
        pos = Vector((math.cos(a) * 2.45, math.sin(a) * 2.45, 2.35 + (k % 2) * 1.25))
        OM = Matrix.Translation(pos) @ Euler((R(16), R(-18 if k % 2 == 0 else 18), R(math.degrees(a) + 90)), 'XYZ').to_matrix().to_4x4()
        H.curled_ofuda_mesh("CursedOfuda", W=0.54, H=1.58, T=0.018, curl=0.15, wave=0.07, seed=210 + k, M=OM, mat="OfudaCursed")


# =====================================================================
# 4. SOVEREIGN SPELL #3: SK_Izanagi (Heavenly Spear of Genesis)
# =====================================================================
def build_izanagi_spell():
    """SK_Izanagi (0.05% Sovereign Spell): Colossal Triple-Ring Celestial Armillary Astrolabe pierced by the
    Heavenly Jeweled Spear (Amenonuhoko), hovering above a carved white-marble Lotus Sanctuary Dais & starlight spirals."""
    rnd = random.Random(888)

    # 1) Sculpted Levitating White-Marble & Gold 8-Petal Lotus Sanctuary Dais + Creation Mandala Seal
    H.cyl_mesh("MarbleDais", Vector((0, 0, 0.0)), Vector((0, 0, 0.34)), 2.55, 2.25, segs=32, mat="GhostBirch")
    H.cyl_mesh("GoldTrim", Vector((0, 0, 0.28)), Vector((0, 0, 0.40)), 2.34, 2.30, segs=32, mat="SacredGold")
    H.uv_plane_disc("GenesisSeal", radius=2.75, z=0.42, segs=64, mat="SealKekkai", role="seal")
    for k in range(8):
        a = k * (math.pi * 2.0 / 8.0)
        # Sculpted unfurling marble lotus petal with glowing jade vein
        p0 = Vector((math.cos(a) * 1.95, math.sin(a) * 1.95, 0.16))
        p1 = Vector((math.cos(a) * 2.95, math.sin(a) * 2.95, 0.58))
        p2 = Vector((math.cos(a) * 3.45, math.sin(a) * 3.45, 1.32))
        H.ribbon_curl("MarbleDais", [p0, p1, p2], [0.85, 0.96, 0.16], thick=0.14, segs_w=3, mat="GhostBirch")
        H.ribbon_curl("JadeGlow", [p0 + Vector((0, 0, 0.10)), p1 + Vector((0, 0, 0.10)), p2 + Vector((0, 0, 0.06))],
                      [0.10, 0.14, 0.02], thick=0.05, segs_w=2, mat="GlowJade", role="glow")
        # Orbiting floating Dragon-Jade star crystal above alternating petals
        if k % 2 == 0:
            cp = Vector((math.cos(a) * 2.75, math.sin(a) * 2.75, 2.35 + (k % 4) * 0.35))
            H.crystal_spike("JadeCrystals", cp, Vector((0, 0, 1)), 1.05, 0.22, sides=4, steps=2, seed=400 + k, mat="DragonJade")
            H.crystal_spike("JadeCrystals", cp, Vector((0, 0, -1)), 0.72, 0.22, sides=4, steps=2, seed=420 + k, mat="DragonJade")

    # 2) Colossal Triple-Ring Celestial Armillary Astrolabe suspended at Z = 5.45!
    astro_c = Vector((0.0, 0.0, 5.45))
    rings = [
        (3.15, (R(18), R(-12), R(14)), 0.14, "GoldTrim", "SacredGold", "solid"),
        (2.58, (R(-52), R(28), R(-18)), 0.095, "JadeGlow", "GlowJade", "glow"),
        (2.02, (R(44), R(54), R(32)), 0.085, "GoldGlow", "GlowGold", "glow"),
    ]
    for rad_r, eul_r, thick_r, grp_r, mat_r, role_r in rings:
        RM = Matrix.Translation(astro_c) @ Euler(eul_r, 'XYZ').to_matrix().to_4x4()
        rpts = [RM @ Vector((math.cos(2 * math.pi * i / 56) * rad_r, math.sin(2 * math.pi * i / 56) * rad_r, 0.0)) for i in range(57)]
        H.gnarled_tube(grp_r, rpts, [thick_r] * 57, segs=8, bark_amp=0.0, cap0=False, cap1=False, mat=mat_r, role=role_r)
        if grp_r == "GoldTrim":
            # 12 golden starlight compass prongs + 6 glowing starlight gems along outer astrolabe ring
            for k in range(12):
                a = k * (math.pi * 2.0 / 12.0)
                p_ring = RM @ Vector((math.cos(a) * rad_r, math.sin(a) * rad_r, 0.0))
                d_out = (RM.to_3x3() @ Vector((math.cos(a), math.sin(a), 0.0))).normalized()
                H.crystal_spike("GoldTrim", p_ring, d_out, 0.78 if k % 3 == 0 else 0.44, 0.11, sides=4, steps=2, seed=520 + k, mat="SacredGold")
                if k % 2 == 1:
                    gp = RM @ Vector((math.cos(a) * (rad_r - 0.28), math.sin(a) * (rad_r - 0.28), 0.0))
                    gb = bmesh.new()
                    bmesh.ops.create_icosphere(gb, subdivisions=2, radius=0.14)
                    bmesh.ops.transform(gb, matrix=Matrix.Translation(gp), verts=gb.verts)
                    H.set_smooth(gb, True)
                    H.merge_bm("CoreGlow", gb, mat_key="GlowCore", role="glow")

    # Radiant Creation Sun-Core Orb suspended at the exact center of the Armillary Astrolabe
    cb = bmesh.new()
    bmesh.ops.create_icosphere(cb, subdivisions=3, radius=0.46)
    bmesh.ops.transform(cb, matrix=Matrix.Translation(astro_c), verts=cb.verts)
    H.set_smooth(cb, True)
    H.merge_bm("CoreGlow", cb, mat_key="GlowCore", role="glow")

    # 3) The Heavenly Jeweled Spear (Amenonuhoko) plunging vertically through the Astrolabe into the Lotus Sanctuary!
    SM = Matrix.Translation((0.0, 0.0, 4.65)) @ Euler((R(5), R(-7), R(12)), 'XYZ').to_matrix().to_4x4()
    BM = SM @ Matrix.Rotation(math.pi, 4, 'X')

    # Broad Ceremonial Damascus-Steel & Jade Leaf Spearhead pointing straight into the Sanctuary!
    H.forged_blade_mesh("SpearHead", length=4.15, width=0.92, thick=0.22, curve=0.0, tip_frac=0.28, segs=28, M=BM, mat="DamascusSteel")
    # Blazing Emerald-Jade spear fuller + Twin Gold Sun-Wings flanking the spear collar!
    f_pts = [BM @ Vector((0.0, 0.0, 0.22 + 3.45 * (k / 16.0))) for k in range(17)]
    H.ribbon_curl("JadeGlow", f_pts, [0.18 * (1.0 - 0.65 * (k / 16.0)) for k in range(17)], thick=0.28, segs_w=2, mat="GlowJade", role="glow")
    for sx in (-1, 1):
        wpts = [
            SM @ Vector((0.0, sx * 0.24, 0.08)),
            SM @ Vector((0.0, sx * 0.92, 0.28)),
            SM @ Vector((0.0, sx * 1.56, 0.92)),
            SM @ Vector((0.0, sx * 1.98, 1.65)),
        ]
        H.gnarled_tube("GoldTrim", wpts, [0.16, 0.14, 0.09, 0.024], segs=8, bark_amp=0.03, seed=80 + sx, mat="SacredGold")

    # Tall Octagonal Sacred Gold & Pearl-Marble Spear Shaft extending cleanly above the astrolabe!
    H.cyl_mesh("GoldTrim", SM @ Vector((0, 0, -0.10)), SM @ Vector((0, 0, 5.85)), 0.16, 0.14, segs=12, mat="SacredGold")
    for k in range(6):
        zh = 0.55 + k * 0.85
        H.cyl_mesh("MarbleDais", SM @ Vector((0, 0, zh)), SM @ Vector((0, 0, zh + 0.42)), 0.21, 0.21, segs=12, mat="GhostBirch")
    # Crowned Spear Butt-Finial Diamond
    H.crystal_spike("GoldTrim", SM @ Vector((0, 0, 5.80)), (SM.to_3x3() @ Vector((0, 0, 1))).normalized(), 0.95, 0.20, sides=4, steps=2, seed=85, mat="SacredGold")
    H.crystal_spike("JadeGlow", SM @ Vector((0, 0, 6.20)), (SM.to_3x3() @ Vector((0, 0, 1))).normalized(), 0.68, 0.14, sides=4, steps=2, seed=86, mat="GlowJade", role="glow")

    # 4) Braided Golden Shimenawa + 4 Shide Streamers + Twin Ascending Starlight Genesis Spirals + 4 Sacred Ofuda!
    rope_pts = [
        SM @ Vector((math.cos(2 * math.pi * i / 40) * 0.72, math.sin(2 * math.pi * i / 40) * 0.72, 0.20 + 0.08 * math.sin(i * 0.6)))
        for i in range(40)
    ]
    H.twisted_braid("GoldRope", rope_pts, strands=3, strand_r=0.085, orbit_r=0.065, turns=14.0, segs=6, closed=True, mat="SacredGold")
    for k in range(4):
        a = k * (math.pi * 2.0 / 4.0) + 0.40
        c = SM @ Vector((math.cos(a) * 0.74, math.sin(a) * 0.74, 0.12))
        spts = [c, c + Vector((math.cos(a) * 0.22, math.sin(a) * 0.22, -0.58)),
                c + Vector((math.cos(a) * 0.45, math.sin(a) * 0.45, -1.24))]
        H.ribbon_curl("Shide", spts, [0.22, 0.24, 0.16], thick=0.022, segs_w=2, smooth=False, mat="ShidePaper")

    for strand in range(2):
        phase = strand * math.pi
        mat_k = "GlowJade" if strand == 0 else "GlowGold"
        grp_k = "JadeGlow" if strand == 0 else "GoldGlow"
        pts, rads = [], []
        N = 46
        for i in range(N + 1):
            t = i / float(N)
            ang = phase + t * math.pi * 4.0
            rad = 2.45 * (1.0 - 0.44 * t) + 0.16 * math.sin(t * math.pi * 6.0)
            z = 0.55 + t * 8.4
            pts.append(Vector((math.cos(ang) * rad, math.sin(ang) * rad, z)))
            rads.append(0.085 * (1.0 - 0.50 * abs(t - 0.45)) + 0.022)
        H.gnarled_tube(grp_k, pts, rads, segs=6, bark_amp=0.04, bark_freq=5.0, seed=900 + strand, mat=mat_k, role="glow")

    for k in range(4):
        a = k * (math.pi * 2.0 / 4.0) + 0.78
        pos = Vector((math.cos(a) * 2.15, math.sin(a) * 2.15, 2.75 + (k % 2) * 0.95))
        OM = Matrix.Translation(pos) @ Euler((R(14), R(-16 if k % 2 == 0 else 16), R(math.degrees(a) + 90)), 'XYZ').to_matrix().to_4x4()
        H.curled_ofuda_mesh("SacredOfuda", W=0.52, H=1.52, T=0.018, curl=0.13, wave=0.06, seed=310 + k, M=OM, mat="OfudaSacred")


if __name__ == "__main__":
    print("=== BUILDING SOVEREIGN WEAPON #2: WS_Shotgun_IzanamiRuin ===")
    build_izanami_weapon()
    print("=== BUILDING SOVEREIGN WEAPON #3: WS_Rifle_IzanagiGenesis ===")
    build_izanagi_weapon()
    print("=== BUILDING SOVEREIGN SPELL #2: SK_Izanami ===")
    H.finalize_piece("SK_Izanami", build_izanami_spell, cam_dir=(-0.44, -1.0, 0.25), dist_mult=2.25, tex_size=1024, bake=True)
    print("=== BUILDING SOVEREIGN SPELL #3: SK_Izanagi ===")
    H.finalize_piece("SK_Izanagi", build_izanagi_spell, cam_dir=(-0.46, -1.0, 0.28), dist_mult=2.25, tex_size=1024, bake=True)
    print("=== SOVEREIGN TRINITY #2 & #3 BLENDER BUILD COMPLETE ===")
