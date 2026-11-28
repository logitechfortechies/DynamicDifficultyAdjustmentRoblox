
import bpy, math
from mathutils import Vector
g = {}
exec(bpy.data.texts["tln_tools"].as_string(), g)
globals().update(g)
R = math.radians

def off(limb, p):
    o = R6[limb]
    return (o[0] + p[0], o[1] + p[1], o[2] + p[2])

def secs(limb, s):
    """limb-local sections -> body space"""
    o = R6[limb]
    return [(z + o[2], rx, ry, cx + o[0], cy + o[1]) for (z, rx, ry, cx, cy) in s]

# ---- anatomy (limb-local; z up, -y front). k = bulk multiplier ----
def torso_s(k=1.0, hunch=0.0):
    return [(-1.0, 0.70*k, 0.37*k, 0, 0.0), (-0.75, 0.73*k, 0.39*k, 0, 0.0), (-0.35, 0.54*k, 0.31*k, 0, 0.02),
            (0.05, 0.68*k, 0.37*k, 0, -0.01 - hunch*0.3), (0.45, 0.85*k, 0.42*k, 0, -0.03 - hunch*0.7),
            (0.74, 0.96*k, 0.41*k, 0, -0.02 - hunch), (0.9, 0.82*k, 0.36*k, 0, -hunch), (1.0, 0.42*k, 0.27*k, 0, -hunch)]
INWARD = {"RArm": 0.14, "LArm": -0.14}
def arm_s(k=1.0, limb="RArm"):
    i = INWARD.get(limb, 0)
    return [(0.78, 0.28*k, 0.28*k, i, 0), (0.35, 0.22*k, 0.23*k, i*0.8, 0), (0.0, 0.18*k, 0.19*k, i*0.6, 0.02),
            (-0.25, 0.21*k, 0.2*k, i*0.5, 0), (-0.6, 0.16*k, 0.15*k, i*0.4, 0), (-0.8, 0.13*k, 0.12*k, i*0.4, 0)]
def leg_s(k=1.0):
    return [(0.98, 0.30*k, 0.30*k, 0, 0), (0.5, 0.25*k, 0.26*k, 0, 0), (0.0, 0.18*k, 0.2*k, 0, -0.03),
            (-0.3, 0.2*k, 0.22*k, 0, 0.02), (-0.65, 0.14*k, 0.15*k, 0, 0), (-0.84, 0.12*k, 0.13*k, 0, 0)]

def build_base(c, k=1.0, armk=1.0, hunch=0.06, seed=3, legs=True, head=True, jaw_drop=0.0):
    ellz("Torso_Skin_body", c, secs("Torso", torso_s(k, hunch)), segs=14, jitter=0.035, seed=seed)
    ellz("Torso_Skin_neck", c, [(0.9, 0.22, 0.2, 0, -hunch), (1.22, 0.18, 0.16, 0, -hunch - 0.05)], segs=10, jitter=0.05, seed=seed + 1)
    for i, z in enumerate((0.12, 0.27, 0.42)):        # ribs showing through
        s = torso_s(k, hunch)
        rx = 0.72*k + 0.1*i; ry = 0.39*k + 0.03*i
        ellz(f"Torso_Skin_rib{i}", c, [(z - 0.025, rx, ry, 0, -0.02), (z + 0.025, rx, ry, 0, -0.02)], segs=14, cap0=False, cap1=False)
    for i in range(5):
        blob(f"Torso_Skin_spine{i}", c, 0.07, (0, 0.40*k, -0.35 + i * 0.27), scale=(1, 0.8, 1.2))
    for i, (x, z, s) in enumerate(((-0.35, 0.55, 0.22), (0.45, -0.1, 0.16), (0.2, 0.75, 0.12))):
        blob(f"Torso_Kegare_{i}", c, s, (x, -0.42*k, z), scale=(1, 0.22, 1.3), noise=0.25, seed=seed + i)
    for side, limb in ((-1, "RArm"), (1, "LArm")):
        ellz(f"{limb}_Skin_arm", c, secs(limb, arm_s(armk, limb)), segs=10, jitter=0.04, seed=seed + 7)
        blob(f"{limb}_Skin_shoulder", c, 0.29*armk, off(limb, (INWARD[limb] * 1.1, 0, 0.72)), scale=(1, 1, 0.9))
        blob(f"{limb}_Skin_hand", c, 0.17*armk, off(limb, (INWARD[limb] * 0.4, -0.03, -0.93)), scale=(0.75, 1.2, 1.1))
        for f in range(4):
            y = -0.13 + f * 0.085
            claw(f"{limb}_Bone_claw{f}", c, off(limb, (side * -0.02, y, -1.02)), (0, -0.25, -1), length=0.24 - abs(f - 1.5) * 0.03, r=0.035*armk)
        claw(f"{limb}_Bone_thumb", c, off(limb, (side * -0.1, -0.1, -0.92)), (side * -0.4, -0.6, -1), length=0.16, r=0.035)
        blob(f"{limb}_Kegare_vein", c, 0.11, off(limb, (0, -0.2, -0.35)), scale=(0.8, 0.3, 2.2), noise=0.3, seed=seed + 11)
    if legs:
        for limb in ("RLeg", "LLeg"):
            ellz(f"{limb}_Skin_leg", c, secs(limb, leg_s(k)), segs=10, jitter=0.04, seed=seed + 5)
            blob(f"{limb}_Skin_foot", c, 0.2, off(limb, (0, -0.14, -0.93)), scale=(0.85, 1.6, 0.5))
    if head:
        hc = (0, -0.06 - hunch, 1.58)
        skull = blob("Head_Skin_skull", c, 0.55, hc, scale=(0.98, 1.0, 1.12), segs=16)
        def carve(v):
            p = v.copy()
            if p.z < 0.05 and abs(p.x) > 0.25: p.x *= 0.86                 # sunken cheeks
            if p.y < -0.3 and 0.1 < p.z < 0.3: p.y -= 0.05                    # brow ridge
            if p.z < -0.2: p.x *= 0.88                                         # narrow jaw line
            return p
        deform(skull, carve)
        for sx in (-1, 1):
            blob(f"Head_Dark_socket{sx}", c, 0.14, (sx * 0.19, hc[1] - 0.45, hc[2] + 0.05), scale=(1, 0.6, 0.85))
            blob(f"Head_Eye_{sx}", c, 0.075, (sx * 0.19, hc[1] - 0.52, hc[2] + 0.05), scale=(1, 0.7, 1))
            box(f"Head_Kegare_tear{sx}", c, (0.045, 0.02, 0.32), loc=(sx * 0.2, hc[1] - 0.54, hc[2] - 0.17), rot=(R(8), 0, 0))
            blob(f"Head_Skin_ear{sx}", c, 0.1, (sx * 0.55, hc[1] + 0.02, hc[2]), scale=(0.4, 0.8, 1.2))
        blob("Head_Skin_nose", c, 0.07, (0, hc[1] - 0.58, hc[2] - 0.08), scale=(0.9, 0.9, 1.5))
        jd = 0.12 + jaw_drop
        blob("Head_Dark_mouth", c, 0.2, (0, hc[1] - 0.44, hc[2] - 0.3 - jd * 0.4), scale=(1.15, 0.5, 0.5 + jd))
        blob("Head_Skin_jaw", c, 0.26, (0, hc[1] - 0.22, hc[2] - 0.5 - jd), scale=(1.3, 1.3, 0.55), segs=12)
        for i in range(7):
            x = -0.15 + i * 0.05
            box(f"Head_Bone_top{i}", c, (0.04, 0.03, 0.07), loc=(x, hc[1] - 0.535, hc[2] - 0.25), rot=(0, 0, 0))
            if i % 2 == 0:
                box(f"Head_Bone_bot{i}", c, (0.04, 0.03, 0.06), loc=(x, hc[1] - 0.44, hc[2] - 0.42 - jd), rot=(R(-20), 0, 0))
    return c

# ---- outfit pieces ----
def sleeve(c, limb, z0, z1, grow=0.05, mat="Cloth1", seed=1):
    s = [x for x in arm_s(1.0, limb) if z1 - 0.01 <= x[0] <= z0 + 0.01]
    ellz(f"{limb}_{mat}_sleeve", c, secs(limb, [(z0 + 0.15, 0.33, 0.33, 0, 0)] + s), segs=10, cap0=False, cap1=False, ragged1=0.12, seed=seed) if False else None
    shell(f"{limb}_{mat}_sleeve", c, secs(limb, s), grow=grow, segs=10, cap0=True, cap1=False, ragged1=0.14, seed=seed)
    blob(f"{limb}_{mat}_cap", c, 0.31, off(limb, (INWARD[limb] * 1.1, 0, 0.73)), scale=(1.05, 1.05, 0.9))

def trouser(c, limb, z1=-0.7, mat="Cloth2", seed=1):
    s = [x for x in leg_s() if x[0] >= z1 - 0.01]
    shell(f"{limb}_{mat}_leg", c, secs(limb, s), grow=0.05, segs=10, cap0=True, cap1=False, ragged1=0.12, seed=seed)

def shoe(c, limb, mat="Shoe"):
    blob(f"{limb}_{mat}_shoe", c, 0.22, off(limb, (0, -0.15, -0.93)), scale=(0.9, 1.65, 0.6))

def shirt(c, z0=-0.86, mat="Cloth1", hunch=0.06, grow=0.05, seed=2):
    s = [x for x in torso_s(1.0, hunch) if x[0] >= z0 - 0.01]
    shell("Torso_" + mat + "_shirt", c, secs("Torso", s), grow=grow, segs=14, cap0=False, cap1=True, ragged0=0.04, seed=seed)

def waist(c, mat="Cloth2", hunch=0.06):
    s = [x for x in torso_s(1.0, hunch) if x[0] <= -0.7]
    shell("Torso_" + mat + "_waist", c, secs("Torso", s), grow=0.04, segs=14)

def build_office(c):
    shirt(c)
    waist(c)
    box("Torso_Accent_tie", c, (0.15, 0.04, 0.7), loc=(0.02, -0.52, 0.42), rot=(R(13), 0, R(5)), bevel=0.02)
    blob("Torso_Accent_knot", c, 0.08, (0, -0.56, 0.8), scale=(1, 0.6, 0.9))
    sleeve(c, "RArm", 0.78, 0.0, seed=4)            # torn at the elbow
    sleeve(c, "LArm", 0.78, -0.6, seed=5)
    trouser(c, "RLeg", -0.65, seed=6)
    trouser(c, "LLeg", -0.3, seed=7)                # ripped short
    shoe(c, "RLeg")
    hair(c, "short")

def hair(c, style="short", seed=9):
    """messy hair clumps on the skull (skull centre ~ (0, -0.12, 1.58), r ~0.55)"""
    if style == "short":
        blob("Head_Hair_top", c, 0.5, (0, 0.0, 1.95), scale=(1.12, 1.18, 0.5), noise=0.12, seed=seed)
        blob("Head_Hair_back", c, 0.45, (0, 0.2, 1.75), scale=(1.15, 0.75, 0.85), noise=0.12, seed=seed + 1)
        for i, (x, y) in enumerate(((-0.3, -0.45), (0.05, -0.5), (0.32, -0.42))):
            blob(f"Head_Hair_fringe{i}", c, 0.14, (x, y, 2.0), scale=(1.1, 0.7, 0.9), noise=0.2, seed=seed + 2 + i)
    elif style == "long":   # onryo: long black hair over the face
        blob("Head_Hair_top", c, 0.52, (0, 0.02, 1.95), scale=(1.15, 1.2, 0.55), noise=0.08, seed=seed)
        ellz("Head_Hair_curtain", c, [(1.95, 0.6, 0.62, 0, 0.02), (1.4, 0.68, 0.66, 0, 0.05), (0.6, 0.72, 0.6, 0, 0.12), (-0.2, 0.62, 0.5, 0, 0.2)],
             segs=16, cap0=False, cap1=False, jitter=0.06, ragged1=0.35, seed=seed)
        for i, x in enumerate((-0.16, 0.12)):
            box(f"Head_Hair_strand{i}", c, (0.18, 0.04, 1.0), loc=(x, -0.62, 1.35), rot=(R(-4), 0, R(3 - 6 * i)), bevel=0.02)

def colorize():
    COL = {"Skin": (0.53, 0.52, 0.46), "Dark": (0.05, 0.03, 0.03), "Eye": (0.78, 0.76, 0.62), "Bone": (0.72, 0.66, 0.5),
           "Kegare": (0.04, 0.03, 0.05), "Cloth1": (0.72, 0.71, 0.66), "Cloth2": (0.13, 0.13, 0.15), "Accent": (0.4, 0.09, 0.11),
           "Shoe": (0.06, 0.06, 0.07), "Hair": (0.08, 0.07, 0.06)}
    for o in bpy.data.objects:
        parts = o.name.split("_")
        for p in parts:
            if p in COL:
                o.color = (*COL[p], 1)
                break


# ---------------- more outfits ----------------
def vest(c, mat="Accent", z0=-0.45, z1=0.86, grow=0.1, seed=11):
    s = [x for x in torso_s(1.0, 0.06) if z0 - 0.01 <= x[0] <= z1 + 0.01]
    shell("Torso_" + mat + "_vest", c, secs("Torso", s), grow=grow, segs=14, cap0=False, cap1=False, ragged0=0.06, seed=seed)

def band(c, limbname, mat, z, grow, h=0.06, segs=14, srcsecs=None):
    s = srcsecs or torso_s(1.0, 0.06)
    # interpolate the section at height z
    lo = max([x for x in s if x[0] <= z], key=lambda x: x[0]); hi = min([x for x in s if x[0] >= z], key=lambda x: x[0])
    f = 0 if hi[0] == lo[0] else (z - lo[0]) / (hi[0] - lo[0])
    rx = lo[1] + (hi[1] - lo[1]) * f + grow; ry = lo[2] + (hi[2] - lo[2]) * f + grow; cy = lo[4] + (hi[4] - lo[4]) * f
    ellz(f"{limbname}_{mat}_band{int(z*100)}", c, secs(limbname, [(z - h / 2, rx, ry, 0, cy), (z + h / 2, rx, ry, 0, cy)]), segs=segs, cap0=False, cap1=False)

def helmet(c, mat="Helmet"):
    blob("Head_" + mat + "_dome", c, 0.6, (0.06, 0.0, 2.02), scale=(1.0, 1.08, 0.62))
    ellz("Head_" + mat + "_brim", c, [(1.86, 0.72, 0.78, 0.06, -0.06), (1.9, 0.72, 0.78, 0.06, -0.06)], segs=16)
    box("Head_" + mat + "_ridge", c, (0.12, 1.0, 0.1), loc=(0.06, 0.0, 2.36), bevel=0.04)

def build_worker(c):
    shirt(c); waist(c)
    vest(c)
    for z in (0.05, 0.38): band(c, "Torso", "Stripe", z, 0.12)
    sleeve(c, "RArm", 0.78, -0.6, seed=14); sleeve(c, "LArm", 0.78, -0.25, seed=15)
    trouser(c, "RLeg", -0.7, seed=16); trouser(c, "LLeg", -0.7, seed=17)
    shoe(c, "RLeg"); shoe(c, "LLeg")
    helmet(c)

def build_police(c):
    shirt(c); waist(c)
    vest(c, mat="Accent", z0=-0.35, z1=0.82, grow=0.1)
    band(c, "Torso", "Shoe", -0.72, 0.09, h=0.1)                    # duty belt
    box("Torso_Badge_badge", c, (0.14, 0.03, 0.16), loc=(0.3, -0.56, 0.5), rot=(R(12), 0, 0), bevel=0.02)
    sleeve(c, "RArm", 0.78, 0.0, seed=21); sleeve(c, "LArm", 0.78, 0.0, seed=22)
    trouser(c, "RLeg", -0.7, seed=23); trouser(c, "LLeg", -0.7, seed=24)
    shoe(c, "RLeg"); shoe(c, "LLeg")
    blob("Head_Cap_crown", c, 0.58, (0, 0.02, 2.0), scale=(1.0, 1.05, 0.5))
    ellz("Head_Cap_band", c, [(1.8, 0.6, 0.64, 0, 0.0), (1.98, 0.62, 0.66, 0, 0.0)], segs=16, cap0=False, cap1=True)
    box("Head_Shoe_visor", c, (0.7, 0.42, 0.05), loc=(0, -0.66, 1.82), rot=(R(-12), 0, 0), bevel=0.03)
    box("Head_Badge_cap", c, (0.14, 0.03, 0.12), loc=(0, -0.66, 1.92), bevel=0.02)
    hair(c, "short")

def build_nurse(c):
    shirt(c, z0=-0.86); waist(c, mat="Cloth1")
    sleeve(c, "RArm", 0.78, 0.35, seed=31); sleeve(c, "LArm", 0.78, 0.35, seed=32)
    trouser(c, "RLeg", -0.7, mat="Cloth1", seed=33); trouser(c, "LLeg", -0.55, mat="Cloth1", seed=34)
    shoe(c, "RLeg", mat="Accent"); shoe(c, "LLeg", mat="Accent")
    # surgical mask hanging off one ear
    box("Head_Accent_mask", c, (0.5, 0.06, 0.3), loc=(0.12, -0.6, 1.2), rot=(R(10), R(-20), R(-12)), bevel=0.04)
    box("Head_Accent_loop", c, (0.04, 0.5, 0.03), loc=(0.48, -0.32, 1.45), rot=(R(-20), 0, R(-10)))
    hair(c, "short", seed=35)
    blob("Head_Hair_bun", c, 0.24, (0, 0.5, 1.85), noise=0.1, seed=36)

def build_runner(c):
    shirt(c, z0=-0.2, mat="Cloth1", seed=41)
    sleeve(c, "RArm", 0.78, 0.35, seed=42); sleeve(c, "LArm", 0.78, 0.5, seed=43)
    waist(c)
    trouser(c, "RLeg", 0.15, seed=44); trouser(c, "LLeg", 0.3, seed=45)
    hair(c, "short", seed=47)

# ---------------- special bodies (full: base + clothes) ----------------
def build_brute(c):
    build_base(c, k=1.22, armk=1.55, hunch=0.2, seed=51, jaw_drop=0.05)
    # Kegare growths: black crystalline clusters out of the back and left shoulder
    import random as _r
    rnd = _r.Random(52)
    for i in range(9):
        base = Vector((rnd.uniform(-0.5, 0.6), 0.45, rnd.uniform(0.1, 0.95)))
        d = Vector((rnd.uniform(-0.4, 0.4), 1, rnd.uniform(0.2, 0.9)))
        claw(f"Torso_Growth_{i}", c, base, d, length=rnd.uniform(0.35, 0.75), r=rnd.uniform(0.07, 0.14))
    for i in range(5):
        base = Vector((1.5 - 0.15 + rnd.uniform(-0.15, 0.15), rnd.uniform(-0.1, 0.25), 0.85 + rnd.uniform(-0.1, 0.1)))
        d = Vector((rnd.uniform(0.2, 0.8), rnd.uniform(-0.2, 0.6), 1))
        claw(f"LArm_Growth_{i}", c, base, d, length=rnd.uniform(0.3, 0.6), r=rnd.uniform(0.06, 0.12))
    # torn overalls
    s = [x for x in torso_s(1.22, 0.2) if x[0] <= 0.1]
    shell("Torso_Cloth2_bib", c, secs("Torso", s), grow=0.05, segs=14, cap0=True, cap1=False, ragged1=0.15, seed=53)
    for sx in (-1, 1):
        box(f"Torso_Cloth2_strap{sx}", c, (0.16, 0.05, 1.0), loc=(sx * 0.42, -0.55, 0.5), rot=(R(14), 0, R(sx * 8)))
    for limb in ("RLeg", "LLeg"):
        shell(f"{limb}_Cloth2_leg", c, secs(limb, leg_s(1.22)), grow=0.05, segs=10, cap0=True, cap1=False, ragged1=0.12, seed=54)
        blob(f"{limb}_Shoe_boot", c, 0.26, off(limb, (0, -0.15, -0.92)), scale=(0.95, 1.6, 0.65))

def build_screamer(c):
    build_base(c, k=0.9, armk=0.9, hunch=0.0, seed=61, jaw_drop=0.38)
    hair(c, "long", seed=62)
    # white burial kimono (shiroshozoku): long robe on the torso, skirt panels on each leg
    s = torso_s(0.9, 0.0)
    shell("Torso_Cloth1_robe", c, secs("Torso", s), grow=0.06, segs=14, cap0=False, cap1=True)
    box("Torso_Cloth1_collarL", c, (0.08, 0.04, 0.9), loc=(0.16, -0.42, 0.55), rot=(R(10), 0, R(-25)))
    box("Torso_Cloth1_collarR", c, (0.08, 0.04, 0.9), loc=(-0.12, -0.43, 0.5), rot=(R(10), 0, R(25)))
    band(c, "Torso", "Accent", -0.45, 0.08, h=0.18, srcsecs=s)   # obi sash
    for limb in ("RLeg", "LLeg"):
        shell(f"{limb}_Cloth1_skirt", c, secs(limb, leg_s(1.25)), grow=0.06, segs=10, cap0=True, cap1=False, ragged1=0.2, seed=63)
    for limb in ("RArm", "LArm"):
        s2 = [x for x in arm_s(1.0, limb) if x[0] >= -0.35]
        shell(f"{limb}_Cloth1_sleeve", c, secs(limb, [(z, rx + 0.12, ry + 0.16, cx, cy + 0.06) for (z, rx, ry, cx, cy) in s2]), grow=0.0, segs=10, cap0=True, cap1=False, ragged1=0.25, seed=64)

def build_crawler(c):
    build_base(c, k=0.95, armk=1.1, hunch=0.0, seed=71, legs=False, jaw_drop=0.2)
    # stumps where the legs were torn away
    for limb in ("RLeg", "LLeg"):
        ellz(f"{limb}_Skin_stump", c, secs(limb, [(0.98, 0.3, 0.3, 0, 0), (0.55, 0.26, 0.27, 0, 0), (0.35, 0.2, 0.21, 0, 0)]), segs=10, jitter=0.06, seed=72)
        blob(f"{limb}_Kegare_end", c, 0.2, off(limb, (0, 0, 0.35)), scale=(1.1, 1.1, 0.45), noise=0.3, seed=73)
    s = [x for x in torso_s(0.95, 0.0) if x[0] >= -0.2]
    shell("Torso_Cloth1_gown", c, secs("Torso", s), grow=0.05, segs=14, cap0=False, cap1=True, ragged0=0.25, seed=74)
    hair(c, "long", seed=75)

def build_spitter(c):
    build_base(c, k=1.05, armk=0.95, hunch=0.12, seed=81, jaw_drop=0.22)
    blob("Torso_Sac_throat", c, 0.42, (0, -0.32, 0.95), scale=(1.0, 0.9, 0.8), noise=0.08, seed=82)
    blob("Torso_Sac_belly", c, 0.55, (0, -0.32, -0.3), scale=(1.05, 0.9, 0.85), noise=0.06, seed=83)
    for i in range(6):
        blob(f"Torso_Kegare_drip{i}", c, 0.06, (-0.15 + i * 0.06, -0.62, 1.05 - i * 0.08), scale=(0.6, 0.6, 1.8 + i * 0.2))
    s = [x for x in torso_s(1.05, 0.12) if x[0] <= -0.4]
    shell("Torso_Cloth2_waist", c, secs("Torso", s), grow=0.05, segs=14)
    for limb in ("RLeg", "LLeg"):
        trouser(c, limb, -0.55, seed=84)
    hair(c, "short", seed=85)


# ---------------- Japanese pass (Shimokawa townsfolk) ----------------
def baggy(c, limb, mat="Cloth2", seed=1):
    """tobi nikka-bokka: wide below the knee, gathered at the ankle"""
    s = [(0.98, 0.33, 0.33, 0, 0), (0.5, 0.31, 0.31, 0, 0), (0.0, 0.33, 0.35, 0, -0.02), (-0.35, 0.36, 0.38, 0, 0.0), (-0.6, 0.3, 0.31, 0, 0), (-0.72, 0.16, 0.17, 0, 0)]
    ellz(f"{limb}_{mat}_baggy", c, secs(limb, s), segs=12, jitter=0.03, seed=seed)

def tabi(c, limb, mat="Shoe"):
    blob(f"{limb}_{mat}_tabi", c, 0.21, off(limb, (0, -0.14, -0.92)), scale=(0.9, 1.6, 0.6))
    ellz(f"{limb}_{mat}_cuff", c, secs(limb, [(-0.85, 0.16, 0.17, 0, 0), (-0.7, 0.17, 0.18, 0, 0)]), segs=10)

def towel(c, mat="Cloth3"):
    ellz("Torso_" + mat + "_towel", c, [(0.92, 0.46, 0.36, 0, -0.06), (1.08, 0.36, 0.3, 0, -0.08)], segs=12, jitter=0.08, seed=91)
    box("Torso_" + mat + "_towelEnd", c, (0.16, 0.05, 0.4), loc=(-0.22, -0.48, 0.72), rot=(R(14), 0, R(10)), bevel=0.02)

def build_worker(c):
    shirt(c); waist(c)
    vest(c)
    for z in (0.05, 0.38): band(c, "Torso", "Stripe", z, 0.12)
    towel(c)
    sleeve(c, "RArm", 0.78, -0.6, seed=14); sleeve(c, "LArm", 0.78, -0.25, seed=15)
    baggy(c, "RLeg", seed=16); baggy(c, "LLeg", seed=17)
    tabi(c, "RLeg"); tabi(c, "LLeg")
    helmet(c)
    box("Head_Accent_cross", c, (0.2, 0.03, 0.06), loc=(0.06, -0.66, 2.08)); box("Head_Accent_cross2", c, (0.06, 0.03, 0.2), loc=(0.06, -0.66, 2.08))

def build_runner(c):    # track jersey (jaaji) + shorts
    shirt(c, z0=-0.84, mat="Cloth1", seed=41)
    sleeve(c, "RArm", 0.78, -0.6, seed=42); sleeve(c, "LArm", 0.78, -0.25, seed=43)
    for limb in ("RArm", "LArm"):
        for z in (0.45, 0.2): band(c, limb, "Stripe", z, 0.07, h=0.05, segs=10, srcsecs=arm_s(1.0, limb))
    box("Torso_Stripe_zip", c, (0.05, 0.03, 1.2), loc=(0, -0.5, 0.25), rot=(R(8), 0, 0))
    waist(c, mat="Cloth2")
    trouser(c, "RLeg", 0.15, seed=44); trouser(c, "LLeg", 0.3, seed=45)
    shoe(c, "RLeg", mat="Accent"); shoe(c, "LLeg", mat="Accent")
    hair(c, "short", seed=47)

def build_clerk(c):     # konbini night-shift clerk
    shirt(c)
    vest(c, mat="Accent", z0=-0.6, z1=0.8, grow=0.09)
    for z in (-0.3, 0.0, 0.3, 0.6): band(c, "Torso", "Stripe", z, 0.1, h=0.05)
    box("Torso_Badge_nametag", c, (0.22, 0.03, 0.1), loc=(0.3, -0.55, 0.55), rot=(R(12), 0, 0), bevel=0.01)
    waist(c)
    sleeve(c, "RArm", 0.78, 0.35, seed=51); sleeve(c, "LArm", 0.78, 0.35, seed=52)
    trouser(c, "RLeg", -0.7, seed=53); trouser(c, "LLeg", -0.7, seed=54)
    shoe(c, "RLeg"); shoe(c, "LLeg")
    hair(c, "short", seed=55)

def build_elder(c):     # obaa-san: kimono + white kappogi apron, grey bun
    s = torso_s(1.0, 0.06)
    shell("Torso_Cloth1_kimono", c, secs("Torso", s), grow=0.05, segs=14, cap0=False, cap1=True)
    shell("Torso_Cloth3_kappogi", c, secs("Torso", [x for x in s if x[0] >= -0.6]), grow=0.1, segs=14, cap0=False, cap1=False, ragged0=0.08, seed=61)
    band(c, "Torso", "Accent", -0.35, 0.12, h=0.16, srcsecs=s)
    for limb in ("RArm", "LArm"):
        s2 = [x for x in arm_s(1.0, limb) if x[0] >= -0.45]
        shell(f"{limb}_Cloth3_sleeve", c, secs(limb, [(z, rx + 0.1, ry + 0.14, cx, cy + 0.04) for (z, rx, ry, cx, cy) in s2]), grow=0.0, segs=10, cap0=True, cap1=False, ragged1=0.1, seed=62)
    for limb in ("RLeg", "LLeg"):
        shell(f"{limb}_Cloth1_skirt", c, secs(limb, leg_s(1.25)[:5]), grow=0.05, segs=10, cap0=True, cap1=False, ragged1=0.06, seed=63)
        blob(f"{limb}_Cloth3_tabi", c, 0.2, off(limb, (0, -0.14, -0.92)), scale=(0.85, 1.55, 0.55))
    hair(c, "short", seed=64)
    blob("Head_Hair_bun", c, 0.26, (0, 0.42, 2.02), noise=0.08, seed=65)

def build_brute(c):     # Kegare-oni: horns and crystal growths of Kegare
    build_base(c, k=1.22, armk=1.55, hunch=0.2, seed=51, jaw_drop=0.05)
    import random as _r
    rnd = _r.Random(52)
    for i in range(9):
        base = Vector((rnd.uniform(-0.5, 0.6), 0.45, rnd.uniform(0.1, 0.95)))
        d = Vector((rnd.uniform(-0.4, 0.4), 1, rnd.uniform(0.2, 0.9)))
        claw(f"Torso_Growth_{i}", c, base, d, length=rnd.uniform(0.35, 0.75), r=rnd.uniform(0.07, 0.14))
    for i in range(5):
        base = Vector((1.5 - 0.15 + rnd.uniform(-0.15, 0.15), rnd.uniform(-0.1, 0.25), 0.85 + rnd.uniform(-0.1, 0.1)))
        d = Vector((rnd.uniform(0.2, 0.8), rnd.uniform(-0.2, 0.6), 1))
        claw(f"LArm_Growth_{i}", c, base, d, length=rnd.uniform(0.3, 0.6), r=rnd.uniform(0.06, 0.12))
    for sx in (-1, 1):   # oni horns
        claw(f"Head_Growth_horn{sx}", c, (sx * 0.28, -0.42, 2.05), (sx * 0.35, -0.25, 1), length=0.55, r=0.1)
    s = [x for x in torso_s(1.22, 0.2) if x[0] <= -0.5]
    shell("Torso_Cloth2_waist", c, secs("Torso", s), grow=0.05, segs=14)
    band(c, "Torso", "Cloth3", -0.55, 0.12, h=0.16, srcsecs=torso_s(1.22, 0.2))   # haramaki belly band
    for limb in ("RLeg", "LLeg"):
        baggy(c, limb, seed=54)
        tabi(c, limb)

def build_screamer(c):  # onryo in white burial kimono with the hitaikakushi
    build_base(c, k=0.9, armk=0.9, hunch=0.0, seed=61, jaw_drop=0.38)
    hair(c, "long", seed=62)
    s = torso_s(0.9, 0.0)
    shell("Torso_Cloth1_robe", c, secs("Torso", s), grow=0.06, segs=14, cap0=False, cap1=True)
    box("Torso_Cloth1_collarL", c, (0.08, 0.04, 0.9), loc=(0.16, -0.42, 0.55), rot=(R(10), 0, R(-25)))
    box("Torso_Cloth1_collarR", c, (0.08, 0.04, 0.9), loc=(-0.12, -0.43, 0.5), rot=(R(10), 0, R(25)))
    band(c, "Torso", "Cloth1", -0.45, 0.1, h=0.18, srcsecs=s)
    for limb in ("RLeg", "LLeg"):
        shell(f"{limb}_Cloth1_skirt", c, secs(limb, leg_s(1.25)), grow=0.06, segs=10, cap0=True, cap1=False, ragged1=0.2, seed=63)
    for limb in ("RArm", "LArm"):
        s2 = [x for x in arm_s(1.0, limb) if x[0] >= -0.35]
        shell(f"{limb}_Cloth1_sleeve", c, secs(limb, [(z, rx + 0.12, ry + 0.16, cx, cy + 0.06) for (z, rx, ry, cx, cy) in s2]), grow=0.0, segs=10, cap0=True, cap1=False, ragged1=0.25, seed=64)
    # hitaikakushi: white triangle of the dead on the forehead
    bm = bmesh.new()
    vs = [bm.verts.new(p) for p in ((-0.17, -0.66, 2.0), (0.17, -0.66, 2.0), (0, -0.67, 1.8), (-0.17, -0.62, 2.0), (0.17, -0.62, 2.0), (0, -0.63, 1.8))]
    bm.faces.new((vs[0], vs[2], vs[1])); bm.faces.new((vs[3], vs[4], vs[5]))
    bm.faces.new((vs[0], vs[1], vs[4], vs[3])); bm.faces.new((vs[1], vs[2], vs[5], vs[4])); bm.faces.new((vs[2], vs[0], vs[3], vs[5]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj_from_bm(bm, "Head_Cloth3_tenkan", c)

def build_spitter(c):   # gaki (hungry ghost): stick limbs, swollen belly, Kegare welling in the throat
    build_base(c, k=0.95, armk=0.8, hunch=0.14, seed=81, jaw_drop=0.3)
    blob("Torso_Sac_throat", c, 0.36, (0, -0.3, 0.95), scale=(1.0, 0.9, 0.8), noise=0.08, seed=82)
    blob("Torso_Skin_belly", c, 0.62, (0, -0.3, -0.35), scale=(1.05, 0.95, 0.85), noise=0.05, seed=83)
    for i in range(6):
        blob(f"Torso_Kegare_drip{i}", c, 0.06, (-0.15 + i * 0.06, -0.6, 1.0 - i * 0.07), scale=(0.6, 0.6, 1.8 + i * 0.2))
    s = [x for x in torso_s(0.95, 0.14) if x[0] <= -0.7]
    shell("Torso_Cloth1_loincloth", c, secs("Torso", s), grow=0.05, segs=14, cap0=True, cap1=False)
    box("Torso_Cloth1_flap", c, (0.4, 0.04, 0.55), loc=(0, -0.42, -1.1), rot=(R(-8), 0, 0), bevel=0.02)
    for i, (x, y) in enumerate(((-0.25, -0.1), (0.2, 0.1), (0.0, 0.3))):
        blob(f"Head_Hair_tuft{i}", c, 0.14, (x, y, 2.1), scale=(1, 1, 0.6), noise=0.3, seed=86 + i)
