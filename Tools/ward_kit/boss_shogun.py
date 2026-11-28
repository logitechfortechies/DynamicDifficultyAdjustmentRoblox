# boss_shogun.py — 100% original Signature Raid Boss: KUROGANE NO ONI (Corrupted Samurai Shogun Oni)
# Built in R6 limb-aware piece space (1 Blender unit = 1 stud, front = -Y, Torso center = (0,0,0)):
#   Limbs: Head, Torso, RArm (with 9-stud cursed Odachi greatsword!), LArm (with Kegare crystal claw/spikes!), RLeg, LLeg
# Object naming: WK_BossShogun_<Limb>_<Material> so BossService welds each armor/weapon piece directly onto its R6 limb!
# Run:
#   blender -b --factory-startup -P boss_shogun.py
import bpy, bmesh, math, json, os, sys
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
_src = open(os.path.join(HERE, "ward_kit.py"), encoding="utf-8").read().rsplit('if __name__ == "__main__":', 1)[0]
WK = {"__name__": "ward_kit", "__file__": os.path.join(HERE, "ward_kit.py")}
exec(compile(_src, "ward_kit.py", "exec"), WK)

Kit, T, Rz, Rx, Ry = WK["Kit"], WK["T"], WK["Rz"], WK["Rx"], WK["Ry"]
COLORS = WK["COLORS"]
COLORS.update({
    "Head_Skin":      (0.32, 0.28, 0.30),
    "Head_Armor":     (0.08, 0.08, 0.10),
    "Head_Crimson":   (0.56, 0.07, 0.06),
    "Head_Gold":      (0.84, 0.66, 0.22),
    "Head_Eye":       (1.00, 0.08, 0.05),
    "Head_Horn":      (0.75, 0.10, 0.08),
    "Head_Bone":      (0.78, 0.72, 0.60),
    "Torso_Armor":    (0.08, 0.08, 0.10),
    "Torso_Crimson":  (0.56, 0.07, 0.06),
    "Torso_Gold":     (0.84, 0.66, 0.22),
    "Torso_Kegare":   (0.14, 0.03, 0.08),
    "Torso_Glow":     (0.95, 0.10, 0.06),
    "RArm_Armor":     (0.08, 0.08, 0.10),
    "RArm_Crimson":   (0.56, 0.07, 0.06),
    "RArm_Gold":      (0.84, 0.66, 0.22),
    "RArm_Blade":     (0.16, 0.17, 0.20),
    "RArm_Edge":      (1.00, 0.14, 0.06),
    "LArm_Armor":     (0.08, 0.08, 0.10),
    "LArm_Crimson":   (0.56, 0.07, 0.06),
    "LArm_Kegare":    (0.14, 0.03, 0.08),
    "LArm_Glow":      (0.95, 0.10, 0.06),
    "RLeg_Armor":     (0.08, 0.08, 0.10),
    "RLeg_Crimson":   (0.56, 0.07, 0.06),
    "RLeg_Gold":      (0.84, 0.66, 0.22),
    "LLeg_Armor":     (0.08, 0.08, 0.10),
    "LLeg_Crimson":   (0.56, 0.07, 0.06),
    "LLeg_Gold":      (0.84, 0.66, 0.22),
})

def build_shogun():
    k = Kit("WK_BossShogun", 901)

    # ======================== HEAD (center 0, 0, 1.5) ========================
    hz = 1.50
    # Base demonic undead head + black hollowed eyes & fierce bone-fanged menpo mask
    k.box("Head_Skin",  (0, 0, hz), (1.16, 1.16, 1.16), bevel=0.14)
    # Dark iron Oni Menpo jaw mask with exposed ivory tusks/fangs
    k.box("Head_Armor", (0, -0.56, hz - 0.22), (1.06, 0.22, 0.56), bevel=0.06)
    for sx in (-0.28, -0.10, 0.10, 0.28):
        k.cyl("Head_Bone", (sx, -0.66, hz - 0.34), (sx, -0.68, hz - 0.10), 0.055, segs=6, r2=0.015)
    # Burning crimson recessed Oni eyes
    for sx in (-0.26, 0.26):
        k.box("Head_Armor", (sx, -0.58, hz + 0.14), (0.30, 0.12, 0.18))
        k.box("Head_Eye",   (sx, -0.63, hz + 0.14), (0.20, 0.08, 0.09))

    # Grand Samurai Kabuto Helmet dome + flared shikoro neck-guard lamellae
    k.sphere("Head_Armor", (0, 0.02, hz + 0.42), 0.76, sub=2, sx=1.08, sy=1.12, sz=0.72)
    # Visor brim (mabizashi) angled fiercely over eyes
    k.push(T(0, -0.55, hz + 0.34) @ Rx(-22))
    k.box("Head_Crimson", (0, 0, 0), (1.28, 0.42, 0.12), bevel=0.03)
    k.box("Head_Gold",    (0, -0.18, 0.02), (1.30, 0.08, 0.10))
    k.pop()
    # Layered shikoro neck guard wrapping back & sides of kabuto
    for ti in range(3):
        zt = hz + 0.22 - ti * 0.22
        rad = 0.72 + ti * 0.12
        k.box("Head_Armor",   (0, rad * 0.78, zt), (1.42 + ti * 0.22, 0.20, 0.18), bevel=0.03)
        k.box("Head_Crimson", (0, rad * 0.80, zt - 0.08), (1.44 + ti * 0.22, 0.22, 0.06))
        for sx in (-1, 1):
            k.box("Head_Armor", (sx * (rad * 0.92), 0.18, zt), (0.18, 1.05 + ti * 0.14, 0.18), bevel=0.03)

    # Iconic golden crescent Kuwagata crest + twin jagged crimson Oni horns erupting from the helmet!
    k.box("Head_Gold", (0, -0.68, hz + 0.62), (0.36, 0.14, 0.36), bevel=0.04)
    for sx in (-1, 1):
        # Sweeping gold kuwagata crest blades
        p0 = (sx * 0.14, -0.68, hz + 0.70)
        p1 = (sx * 0.78, -0.72, hz + 1.28)
        p2 = (sx * 0.56, -0.68, hz + 1.98)
        k.cyl("Head_Gold", p0, p1, 0.11, segs=6, r2=0.09)
        k.cyl("Head_Gold", p1, p2, 0.09, segs=6, r2=0.02)
        # Curving blood-crimson Kegare Oni horns behind the crest
        h0 = (sx * 0.34, -0.18, hz + 0.76)
        h1 = (sx * 0.64, -0.32, hz + 1.48)
        h2 = (sx * 0.42, -0.45, hz + 2.08)
        k.cyl("Head_Horn", h0, h1, 0.14, segs=7, r2=0.09)
        k.cyl("Head_Horn", h1, h2, 0.09, segs=7, r2=0.015)

    # ======================== TORSO (center 0, 0, 0) ========================
    # Heavy armored o-yoroi cuirass (do) with horizontal crimson lacing bands & gold trim
    k.box("Torso_Armor", (0, 0, 0.02), (2.26, 1.24, 2.08), bevel=0.10)
    for bi in range(4):
        bz = -0.62 + bi * 0.44
        k.box("Torso_Crimson", (0, 0, bz), (2.34, 1.30, 0.16), bevel=0.03)
    # Central chest mon emblem + golden shoulder collar & waist obi sash
    k.box("Torso_Gold",    (0, -0.66, 0.48), (0.72, 0.10, 0.72), bevel=0.04)
    k.box("Torso_Glow",    (0, -0.70, 0.48), (0.34, 0.08, 0.34))
    k.box("Torso_Crimson", (0, 0, -0.88),    (2.38, 1.36, 0.32), bevel=0.04)
    k.box("Torso_Gold",    (0, -0.68, -0.88),(0.56, 0.14, 0.34))
    # Armored skirt tassets (kusazuri) hanging around hips
    for sx in (-0.68, 0.0, 0.68):
        for sy in (-0.66, 0.66):
            k.push(T(sx, sy, -1.28) @ Rx(sy * 14))
            k.box("Torso_Armor",   (0, 0, 0), (0.64, 0.14, 0.76), bevel=0.03)
            k.box("Torso_Crimson", (0, -0.02 * (1 if sy < 0 else -1), -0.22), (0.66, 0.16, 0.12))
            k.pop()
    # Jagged Obsidian-Crimson Kegare corruption spikes erupting from upper back!
    back_spikes = [
        ((-0.55, 0.56, 0.55), (-1.15, 1.45, 1.75), 0.24),
        (( 0.55, 0.56, 0.55), ( 1.10, 1.40, 1.65), 0.22),
        (( 0.00, 0.58, 0.72), ( 0.05, 1.35, 2.20), 0.26),
        ((-0.35, 0.56, 0.10), (-0.85, 1.25, 0.75), 0.18),
        (( 0.40, 0.56, 0.12), ( 0.90, 1.22, 0.72), 0.18),
    ]
    for p0, p1, rad in back_spikes:
        k.cyl("Torso_Kegare", p0, p1, rad, segs=6, r2=0.02)
        pm = (Vector(p0) + Vector(p1)) * 0.5
        k.cyl("Torso_Glow", pm, p1, rad * 0.48, segs=5, r2=0.015)

    # ======================== RIGHT ARM (Blender X=-1.5 -> Roblox +1.5) + CURSED ODACHI! ========================
    rx = -1.50
    k.box("RArm_Armor", (rx, 0, 0), (1.10, 1.10, 2.02), bevel=0.08)
    # Layered samurai sode shoulder pauldron
    for si in range(4):
        k.push(T(rx - 0.52 - si * 0.05, 0, 0.82 - si * 0.34) @ Ry(14))
        k.box("RArm_Armor",   (0, 0, 0), (0.18, 1.28, 0.30), bevel=0.03)
        k.box("RArm_Crimson", (-0.04, 0, -0.08), (0.14, 1.30, 0.09))
        k.pop()
    k.box("RArm_Gold", (rx - 0.48, 0, 0.98), (0.36, 1.26, 0.16), bevel=0.03)
    # Armored gauntlet cuff
    k.box("RArm_Crimson", (rx, 0, -0.68), (1.16, 1.16, 0.46), bevel=0.04)

    # MASSIVE 9-STUD CURSED ODACHI GREATSWORD held forward-down in right hand (at rx, -0.5, -0.95)!
    hx, hy, hz_s = rx, -0.15, -0.92
    # Wrapped hilt (tsuka) extending back & forward from hand
    k.cyl("RArm_Crimson", (hx, hy + 1.35, hz_s + 0.12), (hx, hy - 0.55, hz_s - 0.04), 0.13, segs=8)
    k.box("RArm_Gold",    (hx, hy + 1.40, hz_s + 0.12), (0.28, 0.20, 0.28), bevel=0.03) # pommel
    # Ornate golden tsuba handguard
    k.box("RArm_Gold",    (hx, hy - 0.62, hz_s - 0.05), (0.68, 0.14, 0.68), bevel=0.04)
    # Long slightly curved dark-steel Odachi blade with glowing crimson cursed cutting edge!
    blade_pts = [
        (hy - 0.70, hz_s - 0.05),
        (hy - 2.60, hz_s - 0.10),
        (hy - 4.70, hz_s - 0.06),
        (hy - 6.80, hz_s + 0.12),
        (hy - 8.40, hz_s + 0.42),
    ]
    for bi in range(len(blade_pts) - 1):
        ya, za = blade_pts[bi]
        yb, zb = blade_pts[bi + 1]
        ym, zm = (ya + yb) * 0.5, (za + zb) * 0.5
        segL = math.hypot(yb - ya, zb - za)
        ang = math.degrees(math.atan2(zb - za, ya - yb))
        thick = 0.28 * (1.0 - bi * 0.12)
        k.push(T(hx, ym, zm) @ Rx(-ang))
        k.box("RArm_Blade", (0, 0, 0.06), (0.10, segL + 0.08, thick))
        k.box("RArm_Edge",  (0, 0, -thick * 0.52), (0.06, segL + 0.08, 0.10))
        k.pop()

    # ======================== LEFT ARM (Blender X=+1.5 -> Roblox -1.5) + KEGARE CRYSTAL CLAW ========================
    lx = 1.50
    k.box("LArm_Armor", (lx, 0, 0), (1.10, 1.10, 2.02), bevel=0.08)
    for si in range(4):
        k.push(T(lx + 0.52 + si * 0.05, 0, 0.82 - si * 0.34) @ Ry(-14))
        k.box("LArm_Armor",   (0, 0, 0), (0.18, 1.28, 0.30), bevel=0.03)
        k.box("LArm_Crimson", (0.04, 0, -0.08), (0.14, 1.30, 0.09))
        k.pop()
    # Corrupted Kegare spikes bursting through left pauldron & gauntlet
    k.cyl("LArm_Kegare", (lx + 0.45, 0.0, 0.65), (lx + 1.35, 0.25, 1.55), 0.24, segs=6, r2=0.02)
    k.cyl("LArm_Glow",   (lx + 0.85, 0.10, 1.05),(lx + 1.35, 0.25, 1.55), 0.12, segs=5, r2=0.015)
    k.cyl("LArm_Kegare", (lx + 0.42, -0.15, -0.55), (lx + 0.92, -0.55, -1.25), 0.16, segs=6, r2=0.02)
    k.cyl("LArm_Glow",   (lx + 0.65, -0.35, -0.88), (lx + 0.92, -0.55, -1.25), 0.09, segs=5, r2=0.015)

    # ======================== LEGS (RLeg X=-0.5, LLeg X=+0.5, Z=-2.0) ========================
    for (prefix, lx_pos) in (("RLeg", -0.50), ("LLeg", 0.50)):
        k.box(prefix + "_Armor",   (lx_pos, 0, -2.00), (1.06, 1.08, 2.02), bevel=0.08)
        # Armored shin greaves (suneate) + golden knee guard (poleyn)
        k.box(prefix + "_Crimson", (lx_pos, -0.54, -2.18), (0.86, 0.14, 1.15), bevel=0.04)
        k.box(prefix + "_Gold",    (lx_pos, -0.58, -1.52), (0.72, 0.18, 0.38), bevel=0.04)
        k.box(prefix + "_Armor",   (lx_pos, -0.14, -2.86), (1.12, 1.36, 0.32), bevel=0.05)

    k.col((0, 0, 0), (2.2, 1.2, 2.0))
    return k

WK["PIECES"] = {"WK_BossShogun": build_shogun}
if __name__ == "__main__":
    s = WK["run"](["WK_BossShogun"])
    print("BOSS_SUMMARY", json.dumps(s))
