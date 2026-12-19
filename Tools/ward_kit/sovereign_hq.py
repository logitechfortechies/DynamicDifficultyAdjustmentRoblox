# sovereign_hq.py — 0.05% SOVEREIGN TIER High-Poly 3D Weapon & Spell Pipeline
# Builds BOTH crown-jewel 0.05% Sovereign assets in Blender 5.3.1 (RTX OPTIX GPU PBR bake + FBX + Cycles previews):
#   1. WS_M4_SusanooEclipse  (0.05% Sovereign M4 Carbine Skin — Obsidian-Damascus, 24K Gold Yata-Mirror Halo,
#                             Swept Storm-Dragon Wing Shrouds, Underbarrel Kusanagi Energy Bayonet, Double Ofuda)
#   2. SK_Susanoo            (0.05% Sovereign Onmyodo Spell — Colossal Celestial Kusanagi Greatsword inside
#                             Double Concentric Golden Yata Halos, Coiling 3D Storm-Dragon Lightning Helices,
#                             Floating Sacred Ofuda & Fractured Celestial Ritual Crater)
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
# 1. 0.05% SOVEREIGN WEAPON: WS_M4_SusanooEclipse
# =====================================================================
def build_sovereign_weapon():
    spec = {
        "id": "WS_M4_SusanooEclipse",
        "weapon": "M4",
        "rarity": "Sovereign",
        "glow_col": (0.38, 0.94, 1.0),  # Electric storm-cyan / celestial plasma core
        "mats": {
            "primary": dict(
                base_col=(0.018, 0.022, 0.040),   # Deep jet-black obsidian
                sec_col=(1.0, 0.80, 0.24),        # Razor-sharp 24K gold Kintsugi cracks
                pattern="cracks",
                metal=0.86,
                rough=0.18,
                scale=3.8,
                bump=0.16,
                wear_col=None,                    # Keep obsidian pure jet-black!
            ),
            "secondary": dict(
                base_col=(0.055, 0.068, 0.130),   # Midnight storm-indigo armor polymer
                sec_col=(0.38, 0.90, 1.0),        # Crisp storm-cyan pinstripe inlays
                pattern="printstream",
                metal=0.38,
                rough=0.22,
                scale=2.4,
                angle=32,
                wear_col=None,
            ),
            "accent": dict(
                base_col=(1.0, 0.78, 0.22),       # Pure 24K Imperial Gold
                sec_col=(0.78, 0.52, 0.10),
                pattern="solid",
                metal=0.94,
                rough=0.14,
                scale=6.0,
                wear_col=None,
            ),
        },
        "extra": "m4_susanoo_sovereign",
    }

    orig_build_extra = WS.build_extra_attachments

    def sovereign_extra(sp, mats):
        if sp["extra"] != "m4_susanoo_sovereign":
            return orig_build_extra(sp, mats)

        skin_id = sp["id"]
        orn_bm = bmesh.new()
        acc_bm = bmesh.new()
        glow_bm = bmesh.new()

        # 1) Cantilevered 24K Gold Yata-Mirror Celestial Halo Ring (tilted 28 deg around handguard so it reads boldly from EVERY angle!)
        halo_center = Vector((0.0, -3.28, 0.78))
        halo_rot = Euler((R(14), R(0), R(28)), 'XYZ').to_matrix().to_4x4()
        halo_M = Matrix.Translation(halo_center) @ halo_rot
        R_HALO = 0.56
        segs = 44
        ring_pts = [halo_M @ Vector((math.cos(2 * math.pi * i / segs) * R_HALO, 0.0, math.sin(2 * math.pi * i / segs) * R_HALO)) for i in range(segs)]
        WS.add_tube(acc_bm, ring_pts, [0.036] * segs, segs=8, closed_loop=True)
        # Inner thin plasma-cyan ring inside the gold halo
        R_IN = 0.45
        in_pts = [halo_M @ Vector((math.cos(2 * math.pi * i / segs) * R_IN, 0.0, math.sin(2 * math.pi * i / segs) * R_IN)) for i in range(segs)]
        WS.add_tube(glow_bm, in_pts, [0.020] * segs, segs=6, closed_loop=True)
        # 12 sharp golden sun-storm rays + 6 glowing storm-cyan crystal magatama gems along the halo
        for k in range(12):
            a = k * (math.pi * 2.0 / 12.0)
            p_base = halo_M @ Vector((math.cos(a) * R_HALO, 0.0, math.sin(a) * R_HALO))
            d_out = (halo_M.to_3x3() @ Vector((math.cos(a), 0.0, math.sin(a)))).normalized()
            ray_len = 0.22 if (k % 2 == 0) else 0.13
            WS.add_ice_shard(acc_bm, p_base, d_out, length=ray_len, radius=0.036, sides=4)
            if k % 2 == 1:
                p_gem = halo_M @ Vector((math.cos(a) * (R_HALO - 0.05), 0.0, math.sin(a) * (R_HALO - 0.05)))
                WS.add_ice_shard(glow_bm, p_gem, d_out, length=0.14, radius=0.042, sides=4)

        # 2) Sculpted Underbarrel Kusanagi Celestial Rail-Bayonet (tightly seated with recessed plasma fuller!)
        WS.add_astral_bayonet(acc_bm, glow_bm, y_front=-5.45, y_back=-2.45, cz=0.36)
        # Sculpted obsidian-gold housing clamps tying the bayonet cleanly into the handguard
        for sx in (-1, 1):
            WS.add_box(orn_bm, (0.07, 1.30, 0.15), loc=(sx * 0.11, -3.05, 0.48), rot=(0, sx * 10, 0), bevel=0.018)
            WS.add_box(acc_bm, (0.04, 0.95, 0.06), loc=(sx * 0.14, -3.05, 0.48), rot=(0, sx * 10, 0), bevel=0.01)

        # 3) Swept Layered Storm-Dragon Wing Shrouds hugging the receiver & handguard (Obsidian + 24K Gold + Recessed Cyan Plasma Ribs!)
        for sx in (-1, 1):
            for k in range(4):
                yy = -1.55 - k * 0.85
                length = 0.62 - k * 0.06
                # Lower obsidian armored wing feather
                WS.add_ice_shard(
                    orn_bm,
                    (sx * 0.22, yy + 0.06, 0.92),
                    (sx * 0.34, 0.78, 0.44),
                    length=length * 1.05,
                    radius=0.068,
                    sides=4,
                )
                # Upper gleaming 24K gold crest blade
                WS.add_ice_shard(
                    acc_bm,
                    (sx * 0.23, yy - 0.04, 0.99),
                    (sx * 0.42, 0.72, 0.56),
                    length=length * 0.88,
                    radius=0.052,
                    sides=4,
                )
                # Recessed electric-cyan storm feather core nested inside the wing
                WS.add_ice_shard(
                    glow_bm,
                    (sx * 0.24, yy + 0.02, 0.96),
                    (sx * 0.38, 0.76, 0.50),
                    length=length * 0.66,
                    radius=0.026,
                    sides=4,
                )
            # Sleek flush plasma vent channels seated directly inside the handguard & upper receiver slots
            WS.add_box(glow_bm, (0.028, 2.75, 0.052), loc=(sx * 0.192, -3.15, 0.78))
            WS.add_box(glow_bm, (0.024, 1.12, 0.040), loc=(sx * 0.185, -0.58, 0.66))
            # Sculpted obsidian-gold cheek fins flanking the scope housing
            WS.add_box(acc_bm, (0.036, 1.08, 0.065), loc=(sx * 0.165, -0.82, 1.15), rot=(0, sx * 18, 0), bevel=0.012)

        # 4) Swept Sovereign Kabuto-Crescent Horns arching smoothly over the scope rail (no floating bars!)
        WS.add_oni_horns(acc_bm, y_base=-1.18, z_base=1.18, spread_x=0.17, length=1.18, height=0.40, r0=0.058)
        # Crowned glowing cyan crystal gem seated cleanly between the crescent horns above the optic
        WS.add_ice_shard(glow_bm, (0.0, -1.16, 1.24), (0.0, -0.55, 0.84), length=0.28, radius=0.055, sides=4)

        # 5) Braided 24K Gold Shimenawa Collar on handguard root & buffer tube
        WS.add_shimenawa_wrap(acc_bm, center_y=-1.75, center_z=0.78, rx=0.225, rz=0.225, turns=2, y_span=0.38, strand_r=0.042)
        WS.add_shimenawa_wrap(acc_bm, center_y=0.68, center_z=0.72, rx=0.165, rz=0.165, turns=3, y_span=0.48, strand_r=0.038)

        # 6) Sculpted sacred gold-ink Ofuda talisman fluttering from the right rail
        ofuda_obj = WS.add_dangling_ofuda(skin_id, loc=(0.27, -2.18, 0.58), rot=(5, -14, 92), scale=1.28, kind="sacred")

        out_solid = []
        if len(orn_bm.verts) > 0:
            out_solid.append(WS.create_obj_from_bm(f"{skin_id}_Ornament", orn_bm, mat=mats["primary"], smooth=False))
        else:
            orn_bm.free()
        if len(acc_bm.verts) > 0:
            out_solid.append(WS.create_obj_from_bm(f"{skin_id}_Trim", acc_bm, mat=mats["accent"], smooth=False))
        else:
            acc_bm.free()

        glow_obj = None
        if len(glow_bm.verts) > 0:
            glow_obj = WS.create_obj_from_bm(f"{skin_id}_GlowExtra", glow_bm, mat=mats["glow"], smooth=True)
        else:
            glow_bm.free()

        return out_solid, glow_obj, ofuda_obj

    WS.build_extra_attachments = sovereign_extra
    try:
        man = WS.build_skin(spec)
    finally:
        WS.build_extra_attachments = orig_build_extra
    return man


# =====================================================================
# 2. 0.05% SOVEREIGN SPELL: SK_Susanoo (Heaven's Severance)
# =====================================================================
def build_susanoo_spell():
    """SK_Susanoo (0.05% Sovereign Spell): Colossal Celestial Kusanagi Odachi framed by Double Yata-Mirror Halos,
    twin coiling 3D storm-dragon lightning helices, floating sacred Ofuda, and shattered celestial crater."""
    rnd = random.Random(909)

    # 1) Fractured obsidian-asphalt ritual crater + 9 glowing lightning/gold fracture veins + Seiman ground seal
    H.asphalt_crater("Asphalt", radius=3.1, chunks=16, slab_h=0.42, seed=99, lift=0.64, mat="Asphalt")
    H.uv_plane_disc("CelestialSeal", radius=2.85, z=0.09, segs=64, mat="SealKekkai", role="seal")
    for i in range(9):
        a = 2.0 * math.pi * i / 9.0 + 0.18
        vpts = [
            Vector((
                math.cos(a) * (0.28 + 0.58 * k) + rnd.uniform(-0.12, 0.12),
                math.sin(a) * (0.28 + 0.58 * k) + rnd.uniform(-0.12, 0.12),
                0.18 - 0.02 * k,
            ))
            for k in range(6)
        ]
        mat_k = "GlowLightning" if (i % 2 == 0) else "GlowGold"
        grp_k = "LightningGlow" if (i % 2 == 0) else "GoldGlow"
        H.ribbon_curl(grp_k, vpts, [0.11, 0.17, 0.13, 0.08, 0.04, 0.01], thick=0.036, segs_w=2, mat=mat_k, role="glow")

    # 2) Colossal 11.2-stud Celestial Kusanagi / Totsuka-no-Tsurugi Sacred Greatsword plunging straight down!
    S_M = Matrix.Translation((0.0, 0.0, 7.15)) @ Euler((R(6), R(-8), R(14)), 'XYZ').to_matrix().to_4x4()
    BM = S_M @ Matrix.Rotation(math.pi, 4, 'X')

    # Obsidian-steel great-blade (length 8.2, broad ceremonial proportions)
    H.forged_blade_mesh(
        "ObsidianBlade", length=8.2, width=0.76, thick=0.22, curve=0.26, tip_frac=0.14, segs=36,
        M=BM, mat="ObsidianBlade"
    )
    # Blazing dual energy edge along the blade (storm-cyan spine + solar-gold fuller!)
    g_spine = [BM @ Vector((0.0, 0.26 * ((k / 20.0) ** 2) + 0.36, 0.30 + 6.9 * (k / 20.0))) for k in range(21)]
    H.ribbon_curl("LightningGlow", g_spine, [0.12] * 21, thick=0.14, segs_w=2, mat="GlowLightning", role="glow")
    g_fuller = [BM @ Vector((0.0, 0.26 * ((k / 20.0) ** 2) + 0.04, 0.35 + 6.2 * (k / 20.0))) for k in range(21)]
    H.ribbon_curl("GoldGlow", g_fuller, [0.10] * 21, thick=0.24, segs_w=2, mat="GlowGold", role="glow")

    # Winged 24K Gold Storm-Dragon Tsuba Guard + central luminous Celestial Core Orb!
    H.box_bevel("GoldFittings", (0.32, 0.88, 0.42), loc=(0, 0, -0.24), r=0.04, segs=2, M=S_M, mat="SacredGold")
    for sx in (-1, 1):
        # Sweeping dragon-wing guard blades curving up & outward
        wpts = [
            S_M @ Vector((0.0, sx * 0.22, 0.02)),
            S_M @ Vector((0.0, sx * 0.78, 0.16)),
            S_M @ Vector((0.0, sx * 1.38, 0.56)),
            S_M @ Vector((0.0, sx * 1.82, 1.12)),
        ]
        H.gnarled_tube("GoldFittings", wpts, [0.16, 0.14, 0.10, 0.024], segs=8, bark_amp=0.05, seed=10 + sx, mat="SacredGold")
        # Lower counter-prong
        lpts = [
            S_M @ Vector((0.0, sx * 0.30, -0.08)),
            S_M @ Vector((0.0, sx * 0.85, -0.42)),
            S_M @ Vector((0.0, sx * 1.12, -0.96)),
        ]
        H.gnarled_tube("GoldFittings", lpts, [0.11, 0.08, 0.02], segs=7, bark_amp=0.04, seed=20 + sx, mat="SacredGold")

    # Central glowing Celestial Core Gem embedded in the Tsuba guard
    orb_bm = bmesh.new()
    bmesh.ops.create_icosphere(orb_bm, subdivisions=3, radius=0.26)
    bmesh.ops.transform(orb_bm, matrix=S_M, verts=orb_bm.verts)
    H.set_smooth(orb_bm, True)
    H.merge_bm("CoreGlow", orb_bm, mat_key="GlowCore", role="glow")

    # Sculpted Two-Handed Hilt with Crimson-Gold Diamond Wrap & Dragon-Crown Kashira Pommel
    H.cyl_mesh("IronFittings", S_M @ Vector((0, 0, 0.12)), S_M @ Vector((0, 0, 3.05)), 0.18, 0.16, segs=14, mat="ForgedIron")
    for k in range(12):
        zh = 0.26 + k * 0.23
        H.box_bevel("CordWrap", (0.40, 0.46, 0.13), loc=(0, 0, zh), rot=(0, 0, 45), r=0.03, segs=2, M=S_M, mat="CrimsonCord")
    H.box_bevel("GoldFittings", (0.42, 0.48, 0.34), loc=(0, 0, 3.18), r=0.06, segs=2, M=S_M, mat="SacredGold")
    H.crystal_spike("GoldFittings", S_M @ Vector((0, 0, 3.30)), (S_M.to_3x3() @ Vector((0, 0, 1))).normalized(),
                    0.72, 0.16, sides=4, steps=2, seed=42, mat="SacredGold")

    # 3) Double Concentric Floating Celestial Yata-Mirror Halo Rings behind the upper sword!
    halo_center = S_M @ Vector((0.45, 0.0, 0.35))
    halo_M = Matrix.Translation(halo_center) @ Euler((R(6), R(-8), R(14)), 'XYZ').to_matrix().to_4x4()
    # Outer 24K Gold Sacred Ring (radius 2.95) + 8 radial golden sun-storm prongs + 8 cyan magatama orbs!
    R_OUT = 2.95
    outer_pts = [halo_M @ Vector((0.0, math.cos(2 * math.pi * i / 56) * R_OUT, math.sin(2 * math.pi * i / 56) * R_OUT)) for i in range(57)]
    H.gnarled_tube("GoldFittings", outer_pts, [0.13] * 57, segs=10, bark_amp=0.03, cap0=False, cap1=False, mat="SacredGold")
    for k in range(8):
        a = k * (math.pi * 2.0 / 8.0)
        p_ring = halo_M @ Vector((0.0, math.cos(a) * R_OUT, math.sin(a) * R_OUT))
        out_dir = (halo_M.to_3x3() @ Vector((0.0, math.cos(a), math.sin(a)))).normalized()
        H.crystal_spike("GoldFittings", p_ring, out_dir, 0.72 if (k % 2 == 0) else 0.48, 0.11, sides=4, steps=2, seed=300 + k, mat="SacredGold")
        # Glowing cyan spirit bead between prongs
        a2 = a + math.pi / 8.0
        b_pt = halo_M @ Vector((0.0, math.cos(a2) * (R_OUT - 0.32), math.sin(a2) * (R_OUT - 0.32)))
        gb = bmesh.new()
        bmesh.ops.create_icosphere(gb, subdivisions=2, radius=0.14)
        bmesh.ops.transform(gb, matrix=Matrix.Translation(b_pt), verts=gb.verts)
        H.set_smooth(gb, True)
        H.merge_bm("LightningGlow", gb, mat_key="GlowLightning", role="glow")

    # Inner glowing Prismatic Storm-Cyan Halo Ring (radius 2.15) + Gold Sun-Crest Mid Ring (radius 2.52)
    R_IN = 2.15
    inner_pts = [halo_M @ Vector((0.0, math.cos(2 * math.pi * i / 48) * R_IN, math.sin(2 * math.pi * i / 48) * R_IN)) for i in range(49)]
    H.gnarled_tube("LightningGlow", inner_pts, [0.078] * 49, segs=8, bark_amp=0.0, cap0=False, cap1=False, mat="GlowLightning", role="glow")
    R_MID = 2.52
    mid_pts = [halo_M @ Vector((0.0, math.cos(2 * math.pi * i / 48) * R_MID, math.sin(2 * math.pi * i / 48) * R_MID)) for i in range(49)]
    H.gnarled_tube("GoldGlow", mid_pts, [0.048] * 49, segs=6, bark_amp=0.0, cap0=False, cap1=False, mat="GlowGold", role="glow")

    # 4) Twin Coiling High-Poly 3D Storm-Dragon Lightning Helices spiraling up the entire blade (crisp jagged storm arcs!)
    for strand in range(2):
        phase = strand * math.pi
        mat_k = "GlowLightning" if strand == 0 else "GlowGold"
        grp_k = "LightningGlow" if strand == 0 else "GoldGlow"
        pts, rads = [], []
        N = 48
        for i in range(N + 1):
            t = i / float(N)
            ang = phase + t * math.pi * 4.4
            rad = 2.38 * (1.0 - 0.50 * t) + 0.22 * math.sin(t * math.pi * 7.0)
            jag = (0.30 if (i % 2 == 0) else -0.26) if (0 < i < N) else 0.0
            jz = rnd.uniform(-0.18, 0.18) if (0 < i < N) else 0.0
            z = 0.25 + t * 8.1 + jz
            pts.append(Vector((math.cos(ang) * (rad + jag), math.sin(ang) * (rad + jag), z)))
            rads.append(0.095 * (1.0 - 0.55 * abs(t - 0.45)) + 0.022)
        H.gnarled_tube(grp_k, pts, rads, segs=5, bark_amp=0.22, bark_freq=9.0, seed=500 + strand, mat=mat_k, role="glow")

    # 5) Braided Gold Shimenawa + 4 Fluttering Shide Paper Streamers + 4 Orbiting Sacred Ofuda Seals!
    rope_pts = [
        S_M @ Vector((math.cos(2 * math.pi * i / 44) * 0.84, math.sin(2 * math.pi * i / 44) * 0.84, -0.34 + 0.10 * math.sin(i * 0.6)))
        for i in range(44)
    ]
    H.twisted_braid("Rope", rope_pts, strands=3, strand_r=0.10, orbit_r=0.08, turns=14.0, segs=6, closed=True, mat="HempRope")
    for k in range(4):
        a = k * (math.pi * 2.0 / 4.0) + 0.35
        c = S_M @ Vector((math.cos(a) * 0.86, math.sin(a) * 0.86, -0.42))
        spts = [c, c + Vector((math.cos(a) * 0.22, math.sin(a) * 0.22, -0.52)),
                c + Vector((math.cos(a) * 0.48, math.sin(a) * 0.48, -1.12))]
        H.ribbon_curl("Shide", spts, [0.24, 0.26, 0.18], thick=0.022, segs_w=2, smooth=False, mat="ShidePaper")
    for k in range(4):
        a = k * (math.pi * 2.0 / 4.0) + 0.78
        pos = Vector((math.cos(a) * 2.15, math.sin(a) * 2.15, 2.25 + (k % 2) * 0.85))
        OM = Matrix.Translation(pos) @ Euler((R(18), R(-16 if k % 2 == 0 else 16), R(math.degrees(a) + 90)), 'XYZ').to_matrix().to_4x4()
        H.curled_ofuda_mesh("SacredOfuda", W=0.52, H=1.52, T=0.018, curl=0.13, wave=0.06, seed=120 + k, M=OM, mat="OfudaSacred")


if __name__ == "__main__":
    print("=== BUILDING 0.05% SOVEREIGN WEAPON: WS_M4_SusanooEclipse ===")
    w_man = build_sovereign_weapon()
    print("=== BUILDING 0.05% SOVEREIGN SPELL: SK_Susanoo ===")
    H.finalize_piece("SK_Susanoo", build_susanoo_spell, cam_dir=(-0.48, -1.0, 0.26), dist_mult=2.20, tex_size=1024, bake=True)
    print("=== SOVEREIGN 0.05% BLENDER BUILD COMPLETE ===")
