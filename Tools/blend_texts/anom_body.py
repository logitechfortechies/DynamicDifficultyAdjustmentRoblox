
import bpy, bmesh, math, random
from mathutils import Vector
g = {}
exec(bpy.data.texts["tln_tools"].as_string(), g)
globals().update(g)
R = math.radians
# "Roblox" style: R6 block limbs with soft edges, classic cylinder head, decal-like face,
# clothing as layered block shells. Body space = R6 rest pose (Blender: front -Y, character's right -X).

def off(limb, p):
    o = R6[limb]
    return (o[0] + p[0], o[1] + p[1], o[2] + p[2])

def rring(bm, w, d, ch, z, xc, yc, n, rnd=None, jit=0.0, rag=0.0, ragsign=1):
    """rounded-rect ring, n points per straight side (for ragged hems)"""
    hw, hd = w / 2, d / 2
    ch = min(ch, hw * 0.9, hd * 0.9)
    pts = []
    sides = [((-hw + ch, -hd), (hw - ch, -hd)), ((hw, -hd + ch), (hw, hd - ch)), ((hw - ch, hd), (-hw + ch, hd)), ((-hw, hd - ch), (-hw, -hd + ch))]
    for (a, b) in sides:
        for i in range(n):
            f = i / n
            pts.append((a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f))
        pts.append(b)
    out = []
    for k, (x, y) in enumerate(pts):
        zz = z
        if rag and rnd: zz += ragsign * rnd.uniform(0, rag) * (1 if k % 2 else 0.3)
        j = 1 + (rnd.uniform(-jit, jit) if (rnd and jit) else 0)
        out.append(bm.verts.new((xc + x * j, yc + y * j, zz)))
    return out

def bloft(name, c, sections, n=3, cap0=True, cap1=True, ragged0=0.0, ragged1=0.0, jitter=0.0, seed=1, smooth=False):
    """sections: (z, w, d, xc, yc, ch) rounded rectangles joined along Z"""
    rnd = random.Random(seed)
    bm = bmesh.new()
    rings = []
    last = len(sections) - 1
    for k, (z, w, d, xc, yc, ch) in enumerate(sections):
        rag = ragged0 if k == 0 else (ragged1 if k == last else 0)
        sign = 1 if k == 0 else -1
        rings.append(rring(bm, w, d, ch, z, xc, yc, n, rnd, jitter, rag, sign))
    m = len(rings[0])
    for k in range(len(rings) - 1):
        a, b = rings[k], rings[k + 1]
        for i in range(m):
            j = (i + 1) % m
            bm.faces.new((a[i], a[j], b[j], b[i]))
    if cap0: bm.faces.new(list(reversed(rings[0])))
    if cap1: bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return obj_from_bm(bm, name, c, smooth)

def lsec(limb, s):
    o = R6[limb]
    return [(z + o[2], w, d, xc + o[0], yc + o[1], ch) for (z, w, d, xc, yc, ch) in s]

# ---------------- body ----------------
TORSO_W, TORSO_D = 1.96, 0.96
def torso_box(k=1.0, z0=-1.0, z1=1.0, grow=0.0):
    return [(z0, TORSO_W * k + 2 * grow, TORSO_D * k + 2 * grow, 0, 0, 0.1), (z1, TORSO_W * k + 2 * grow, TORSO_D * k + 2 * grow, 0, 0, 0.12)]
def limb_box(t=0.96, z0=-1.0, z1=1.0, grow=0.0, d=None):
    d = d or t
    return [(z0, t + 2 * grow, d + 2 * grow, 0, 0, 0.1), (z1, t + 2 * grow, d + 2 * grow, 0, 0, 0.12)]

HEAD_R, HEAD_Z0, HEAD_Z1 = 0.62, 0.92, 2.1
def head_shape(c, name="Head_Skin_head", r=HEAD_R):
    prof = [(r * 0.8, HEAD_Z0), (r * 0.96, HEAD_Z0 + 0.04), (r, HEAD_Z0 + 0.14), (r, HEAD_Z1 - 0.14), (r * 0.96, HEAD_Z1 - 0.04), (r * 0.8, HEAD_Z1)]
    return lathe(name, c, prof, segs=24, smooth=True)

def face_feature(c, name, x, z, size, r=HEAD_R, depth=0.02, out=0.0):
    """a flat 'decal' feature hugging the cylinder head at (x, z)"""
    phi = math.asin(max(-0.95, min(0.95, x / r)))
    y = -math.sqrt(max(0.0, r * r - x * x)) - depth / 2 + 0.006 - out
    return box(name, c, (size[0], depth, size[1]), loc=(x, y, z), rot=(0, 0, phi), bevel=min(size) * 0.25)

def zombie_face(c, style="normal"):
    # eye holes with pinprick pupils, black Kegare tears, jagged mouth with teeth
    for sx in (-1, 1):
        face_feature(c, f"Head_Dark_eye{sx}", sx * 0.21, 1.62, (0.2, 0.25))
        face_feature(c, f"Head_Eye_pupil{sx}", sx * 0.21 + 0.03, 1.6, (0.07, 0.07), out=0.012)
        face_feature(c, f"Head_Kegare_tear{sx}", sx * 0.22, 1.36, (0.06, 0.3), out=0.004)
    mh = 0.16 if style == "normal" else 0.36
    face_feature(c, "Head_Dark_mouth", 0.0, 1.24 - (mh - 0.16) / 2, (0.44, mh))
    for i in range(5):
        x = -0.16 + i * 0.08
        face_feature(c, f"Head_Bone_tooth{i}", x, 1.29 + (0 if style == "normal" else 0.0), (0.05, 0.06), out=0.012)
    if style != "normal":
        for i in range(3):
            face_feature(c, f"Head_Bone_low{i}", -0.1 + i * 0.1, 1.24 - mh + 0.05, (0.05, 0.06), out=0.012)

def nails(c, limb, thick=0.96):
    for i, y in enumerate((-0.3, -0.05, 0.2)):
        claw(f"{limb}_Bone_nail{i}", c, off(limb, (0, y - 0.1, -1.0)), (0, -0.3, -1), length=0.16, r=0.04)

def build_base(c, k=1.0, armk=1.0, legs=True, head=True, face="normal", seed=3, nails_on=True):
    bloft("Torso_Skin_body", c, torso_box(k), n=2)
    for i, (x, z, s) in enumerate(((-0.45, 0.45, 0.24), (0.5, -0.2, 0.18), (0.15, 0.75, 0.13))):
        blob(f"Torso_Kegare_{i}", c, s, (x, -TORSO_D * k / 2 - 0.01, z), scale=(1, 0.18, 1.25), noise=0.25, seed=seed + i)
    for limb in ("RArm", "LArm"):
        bloft(f"{limb}_Skin_arm", c, lsec(limb, limb_box(0.96 * armk)), n=2)
        blob(f"{limb}_Kegare_vein", c, 0.14, off(limb, (0, -0.48 * armk - 0.01, -0.35)), scale=(0.8, 0.2, 2.0), noise=0.3, seed=seed + 11)
        if nails_on: nails(c, limb, armk)
    if legs:
        for limb in ("RLeg", "LLeg"):
            bloft(f"{limb}_Skin_leg", c, lsec(limb, limb_box(0.96)), n=2)
    if head:
        head_shape(c)
        zombie_face(c, face)
    return c

# ---------------- clothing ----------------
def shirt(c, z0=-0.86, mat="Cloth1", grow=0.04, seed=2, k=1.0):
    bloft("Torso_" + mat + "_shirt", c, torso_box(k, z0, 1.02, grow), n=4, cap0=False, cap1=True, ragged0=0.03, seed=seed)

def waist(c, mat="Cloth2", k=1.0):
    bloft("Torso_" + mat + "_waist", c, torso_box(k, -1.02, -0.68, 0.06), n=4)

def sleeve(c, limb, z0=1.02, z1=-0.6, grow=0.04, mat="Cloth1", seed=1, t=0.96):
    bloft(f"{limb}_{mat}_sleeve", c, lsec(limb, limb_box(t, z1, z0, grow)), n=3, cap0=False, cap1=True, ragged0=0.14, seed=seed)

def trouser(c, limb, z1=-0.7, mat="Cloth2", seed=1):
    bloft(f"{limb}_{mat}_leg", c, lsec(limb, limb_box(0.96, z1, 1.02, 0.04)), n=3, cap0=False, cap1=True, ragged0=0.12, seed=seed)

def shoe(c, limb, mat="Shoe"):
    bloft(f"{limb}_{mat}_shoe", c, lsec(limb, [(-1.03, 1.04, 1.14, 0, -0.06, 0.1), (-0.76, 1.04, 1.14, 0, -0.06, 0.1)]), n=2)

def vest(c, mat="Accent", z0=-0.45, z1=0.9, grow=0.09, seed=11):
    bloft("Torso_" + mat + "_vest", c, torso_box(1.0, z0, z1, grow), n=4, cap0=False, cap1=False, ragged0=0.04, seed=seed)

def band(c, limbname, mat, z, grow, h=0.06, t=None):
    if limbname == "Torso":
        s = torso_box(1.0, z - h / 2, z + h / 2, grow)
    else:
        s = lsec(limbname, limb_box(t or 0.96, z - h / 2, z + h / 2, grow))
        bloft(f"{limbname}_{mat}_band{int(z * 100)}", c, s, n=3, cap0=False, cap1=False)
        return
    bloft(f"Torso_{mat}_band{int(z * 100)}", c, s, n=4, cap0=False, cap1=False)

def baggy(c, limb, mat="Cloth2", seed=1):
    s = [(-0.74, 1.0, 1.0, 0, 0, 0.1), (-0.62, 1.16, 1.18, 0, 0, 0.14), (-0.3, 1.26, 1.28, 0, 0, 0.18), (0.2, 1.14, 1.16, 0, 0, 0.14), (1.02, 1.04, 1.04, 0, 0, 0.12)]
    bloft(f"{limb}_{mat}_baggy", c, lsec(limb, s), n=3, jitter=0.02, seed=seed)

def tabi(c, limb, mat="Shoe"):
    shoe(c, limb, mat)
    box(f"{limb}_{mat}_split", c, (0.04, 0.06, 0.2), loc=off(limb, (-0.18, -0.64, -0.9)))

def towel(c, mat="Cloth3"):
    bloft("Torso_" + mat + "_towel", c, [(0.9, 1.3, 1.1, 0, 0, 0.3), (1.12, 1.24, 1.04, 0, 0, 0.3)], n=3, jitter=0.04, seed=91)
    box("Torso_" + mat + "_towelEnd", c, (0.2, 0.06, 0.5), loc=(-0.3, -0.58, 0.68), rot=(0, 0, R(6)), bevel=0.02)

def helmet(c, mat="Helmet"):
    blob("Head_" + mat + "_dome", c, 0.7, (0, 0.0, 1.98), scale=(1.0, 1.05, 0.62))
    lathe("Head_" + mat + "_brim", c, [(0.82, 1.88), (0.82, 1.93)], segs=24, smooth=True)
    box("Head_" + mat + "_ridge", c, (0.14, 1.1, 0.12), loc=(0, 0.0, 2.38), bevel=0.05)

def hair(c, style="short", seed=9):
    """chunky Roblox-accessory hair"""
    if style == "short":
        blob("Head_Hair_cap", c, 0.7, (0, 0.06, 1.9), scale=(1.0, 1.04, 0.75), noise=0.03, seed=seed, segs=16)
        bloft("Head_Hair_back", c, [(1.35, 1.2, 0.5, 0, 0.42, 0.2), (1.95, 1.3, 0.62, 0, 0.36, 0.25)], n=3, ragged0=0.12, seed=seed + 1)
        for i, x in enumerate((-0.32, -0.08, 0.18, 0.4)):
            claw(f"Head_Hair_spike{i}", c, (x, -0.42, 2.0), (x * 0.3, -0.8, -0.6), length=0.32, r=0.12)
    elif style == "long":
        blob("Head_Hair_cap", c, 0.7, (0, 0.04, 1.9), scale=(1.0, 1.04, 0.75), noise=0.03, seed=seed, segs=16)
        bloft("Head_Hair_curtain", c, [(-0.3, 1.45, 1.42, 0, 0.06, 0.4), (0.9, 1.4, 1.4, 0, 0.05, 0.45), (1.95, 1.34, 1.36, 0, 0.04, 0.5)], n=4, cap0=False, cap1=False, ragged0=0.4, jitter=0.03, seed=seed)
        for i, x in enumerate((-0.2, 0.16)):
            box(f"Head_Hair_strand{i}", c, (0.2, 0.06, 1.1), loc=(x, -0.66, 1.4), rot=(0, 0, 0), bevel=0.02)
    elif style == "bun":
        hair(c, "short", seed)
        blob("Head_Hair_bun", c, 0.3, (0, 0.55, 1.95), noise=0.06, seed=seed + 5)

# ---------------- outfits (Shimokawa townsfolk) ----------------
def build_office(c):
    shirt(c); waist(c)
    box("Torso_Accent_tie", c, (0.2, 0.05, 0.85), loc=(0.02, -0.54, 0.38), rot=(0, 0, R(4)), bevel=0.02)
    box("Torso_Accent_knot", c, (0.16, 0.06, 0.13), loc=(0, -0.55, 0.86), bevel=0.03)
    box("Torso_Cloth3_lanyard", c, (0.18, 0.03, 0.24), loc=(-0.45, -0.535, 0.2), rot=(0, 0, 0), bevel=0.02)
    sleeve(c, "RArm", 1.02, 0.0, seed=4); sleeve(c, "LArm", 1.02, -0.6, seed=5)
    trouser(c, "RLeg", -0.72, seed=6); trouser(c, "LLeg", -0.3, seed=7)
    shoe(c, "RLeg"); shoe(c, "LLeg")
    hair(c, "short")

def build_worker(c):
    shirt(c); waist(c)
    vest(c)
    for z in (0.05, 0.38): band(c, "Torso", "Stripe", z, 0.11)
    towel(c)
    sleeve(c, "RArm", 1.02, -0.6, seed=14); sleeve(c, "LArm", 1.02, -0.25, seed=15)
    baggy(c, "RLeg", seed=16); baggy(c, "LLeg", seed=17)
    tabi(c, "RLeg"); tabi(c, "LLeg")
    helmet(c)
    box("Head_Accent_cross", c, (0.22, 0.03, 0.07), loc=(0, -0.71, 2.1)); box("Head_Accent_cross2", c, (0.07, 0.03, 0.22), loc=(0, -0.71, 2.1))

def build_police(c):
    shirt(c); waist(c)
    vest(c, mat="Accent", z0=-0.4, z1=0.92, grow=0.09)
    band(c, "Torso", "Shoe", -0.74, 0.08, h=0.12)
    box("Torso_Badge_badge", c, (0.16, 0.03, 0.18), loc=(0.42, -0.6, 0.5), bevel=0.02)
    sleeve(c, "RArm", 1.02, 0.0, seed=21); sleeve(c, "LArm", 1.02, 0.0, seed=22)
    trouser(c, "RLeg", -0.72, seed=23); trouser(c, "LLeg", -0.72, seed=24)
    shoe(c, "RLeg"); shoe(c, "LLeg")
    lathe("Head_Cap_crown", c, [(0.66, 1.84), (0.7, 2.05), (0.72, 2.2), (0.0, 2.24)], segs=24, smooth=True)
    box("Head_Shoe_visor", c, (0.8, 0.45, 0.05), loc=(0, -0.78, 1.86), rot=(R(-10), 0, 0), bevel=0.03)
    box("Head_Badge_cap", c, (0.16, 0.03, 0.14), loc=(0, -0.72, 2.03), bevel=0.02)

def build_nurse(c):
    shirt(c); waist(c, mat="Cloth1")
    sleeve(c, "RArm", 1.02, 0.35, seed=31); sleeve(c, "LArm", 1.02, 0.35, seed=32)
    trouser(c, "RLeg", -0.72, mat="Cloth1", seed=33); trouser(c, "LLeg", -0.55, mat="Cloth1", seed=34)
    shoe(c, "RLeg", mat="Accent"); shoe(c, "LLeg", mat="Accent")
    box("Head_Accent_mask", c, (0.55, 0.06, 0.32), loc=(0.2, -0.66, 1.22), rot=(R(8), R(-22), R(-14)), bevel=0.04)
    box("Head_Accent_loop", c, (0.04, 0.55, 0.03), loc=(0.6, -0.3, 1.48), rot=(R(-20), 0, R(-8)))
    hair(c, "bun", seed=35)

def build_clerk(c):
    shirt(c)
    vest(c, mat="Accent", z0=-0.6, z1=0.92, grow=0.08)
    for z in (-0.3, 0.0, 0.3, 0.6): band(c, "Torso", "Stripe", z, 0.09, h=0.05)
    box("Torso_Badge_nametag", c, (0.26, 0.03, 0.12), loc=(0.42, -0.585, 0.55), bevel=0.01)
    waist(c)
    sleeve(c, "RArm", 1.02, 0.35, seed=51); sleeve(c, "LArm", 1.02, 0.35, seed=52)
    trouser(c, "RLeg", -0.72, seed=53); trouser(c, "LLeg", -0.72, seed=54)
    shoe(c, "RLeg"); shoe(c, "LLeg")
    hair(c, "short", seed=55)

def build_elder(c):
    bloft("Torso_Cloth1_kimono", c, torso_box(1.0, -1.02, 1.02, 0.04), n=4)
    bloft("Torso_Cloth3_kappogi", c, torso_box(1.0, -0.6, 0.98, 0.09), n=4, cap0=False, cap1=False, ragged0=0.06, seed=61)
    band(c, "Torso", "Accent", -0.35, 0.12, h=0.18)
    for limb in ("RArm", "LArm"):
        bloft(f"{limb}_Cloth3_sleeve", c, lsec(limb, [(-0.45, 1.16, 1.3, 0, 0.08, 0.12), (1.02, 1.08, 1.12, 0, 0.0, 0.12)]), n=3, cap0=False, cap1=True, ragged0=0.1, seed=62)
    for limb in ("RLeg", "LLeg"):
        bloft(f"{limb}_Cloth1_skirt", c, lsec(limb, [(-0.78, 1.12, 1.12, 0, 0, 0.1), (1.02, 1.06, 1.06, 0, 0, 0.12)]), n=3, cap0=False, cap1=True, ragged0=0.05, seed=63)
        shoe(c, limb, mat="Cloth3")
    hair(c, "bun", seed=64)

def build_runner(c):
    shirt(c, z0=-0.84, seed=41)
    sleeve(c, "RArm", 1.02, -0.6, seed=42); sleeve(c, "LArm", 1.02, -0.25, seed=43)
    for limb in ("RArm", "LArm"):
        for z in (0.55, 0.3): band(c, limb, "Stripe", z, 0.06, h=0.06)
    box("Torso_Stripe_zip", c, (0.06, 0.03, 1.8), loc=(0, -0.53, 0.1))
    waist(c)
    trouser(c, "RLeg", 0.15, seed=44); trouser(c, "LLeg", 0.3, seed=45)
    shoe(c, "RLeg", mat="Accent"); shoe(c, "LLeg", mat="Accent")
    hair(c, "short", seed=47)

# ---------------- specials (full bodies) ----------------
def build_brute(c):
    k = 1.25
    bloft("Torso_Skin_body", c, torso_box(k, -1.0, 1.05), n=2)
    for i, (x, z, s) in enumerate(((-0.55, 0.45, 0.3), (0.6, -0.2, 0.22))):
        blob(f"Torso_Kegare_{i}", c, s, (x, -TORSO_D * k / 2 - 0.01, z), scale=(1, 0.18, 1.25), noise=0.25, seed=51 + i)
    for limb in ("RArm", "LArm"):
        sx = -1 if limb == "RArm" else 1
        bloft(f"{limb}_Skin_arm", c, lsec(limb, [(-1.05, 1.3, 1.3, sx * 0.12, 0, 0.14), (1.05, 1.36, 1.36, sx * 0.12, 0, 0.16)]), n=2)
        nails(c, limb)
    for limb in ("RLeg", "LLeg"):
        bloft(f"{limb}_Skin_leg", c, lsec(limb, limb_box(1.1)), n=2)
        baggy(c, limb, seed=54)
        tabi(c, limb)
    head_shape(c)
    zombie_face(c, "open")
    rnd = random.Random(52)
    for i in range(9):
        base = Vector((rnd.uniform(-0.8, 0.8), 0.62, rnd.uniform(0.0, 1.0)))
        d = Vector((rnd.uniform(-0.4, 0.4), 1, rnd.uniform(0.2, 0.9)))
        claw(f"Torso_Growth_{i}", c, base, d, length=rnd.uniform(0.4, 0.8), r=rnd.uniform(0.08, 0.15))
    for i in range(5):
        base = Vector((1.62 + rnd.uniform(-0.2, 0.2), rnd.uniform(-0.2, 0.3), 1.0))
        d = Vector((rnd.uniform(0.2, 0.8), rnd.uniform(-0.2, 0.6), 1))
        claw(f"LArm_Growth_{i}", c, base, d, length=rnd.uniform(0.35, 0.65), r=rnd.uniform(0.07, 0.13))
    for sx in (-1, 1):
        claw(f"Head_Growth_horn{sx}", c, (sx * 0.3, -0.35, 2.0), (sx * 0.35, -0.2, 1), length=0.6, r=0.12)
    bloft("Torso_Cloth2_waist", c, torso_box(k, -1.02, -0.62, 0.05), n=4)
    band(c, "Torso", "Cloth3", -0.45, 0.2, h=0.22)

def build_screamer(c):
    build_base(c, face="open", seed=61)
    hair(c, "long", seed=62)
    bloft("Torso_Cloth1_robe", c, torso_box(1.0, -1.02, 1.02, 0.05), n=4)
    for sx in (-1, 1):
        box(f"Torso_Cloth1_collar{sx}", c, (0.12, 0.05, 1.1), loc=(sx * 0.2, -0.56, 0.5), rot=(0, R(sx * 22), 0))
    band(c, "Torso", "Cloth1", -0.45, 0.1, h=0.2)
    for limb in ("RLeg", "LLeg"):
        bloft(f"{limb}_Cloth1_skirt", c, lsec(limb, [(-0.95, 1.16, 1.16, 0, 0, 0.1), (1.02, 1.06, 1.06, 0, 0, 0.12)]), n=3, cap0=False, cap1=True, ragged0=0.2, seed=63)
    for limb in ("RArm", "LArm"):
        bloft(f"{limb}_Cloth1_sleeve", c, lsec(limb, [(-0.4, 1.2, 1.4, 0, 0.1, 0.12), (1.02, 1.08, 1.12, 0, 0, 0.12)]), n=3, cap0=False, cap1=True, ragged0=0.25, seed=64)
    bm = bmesh.new()
    y = -HEAD_R - 0.015
    vs = [bm.verts.new(p) for p in ((-0.19, y, 2.0), (0.19, y, 2.0), (0, y, 1.8), (-0.19, y + 0.04, 2.0), (0.19, y + 0.04, 2.0), (0, y + 0.04, 1.8))]
    bm.faces.new((vs[0], vs[2], vs[1])); bm.faces.new((vs[3], vs[4], vs[5]))
    bm.faces.new((vs[0], vs[1], vs[4], vs[3])); bm.faces.new((vs[1], vs[2], vs[5], vs[4])); bm.faces.new((vs[2], vs[0], vs[3], vs[5]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj_from_bm(bm, "Head_Cloth3_tenkan", c)

def build_crawler(c):
    build_base(c, legs=False, face="open", seed=71)
    for limb in ("RLeg", "LLeg"):
        bloft(f"{limb}_Skin_stump", c, lsec(limb, [(0.35, 0.9, 0.9, 0, 0, 0.12), (1.0, 0.96, 0.96, 0, 0, 0.12)]), n=3, ragged0=0.12, jitter=0.03, seed=72)
        blob(f"{limb}_Kegare_end", c, 0.36, off(limb, (0, 0, 0.38)), scale=(1.2, 1.2, 0.3), noise=0.3, seed=73)
    bloft("Torso_Cloth1_gown", c, torso_box(1.0, -0.4, 1.02, 0.04), n=4, cap0=False, cap1=True, ragged0=0.25, seed=74)
    hair(c, "long", seed=75)

def build_spitter(c):
    build_base(c, armk=0.8, face="open", seed=81)
    bloft("Torso_Skin_belly", c, [(-0.95, 1.7, 1.3, 0, -0.25, 0.4), (-0.35, 1.9, 1.6, 0, -0.35, 0.55), (0.25, 1.6, 1.25, 0, -0.2, 0.4)], n=3, smooth=True)
    blob("Torso_Sac_throat", c, 0.42, (0, -0.42, 0.95), scale=(1.1, 0.8, 0.7), noise=0.08, seed=82)
    for i in range(5):
        blob(f"Torso_Kegare_drip{i}", c, 0.07, (-0.12 + i * 0.06, -0.66, 1.0 - i * 0.07), scale=(0.6, 0.6, 1.8 + i * 0.2))
    bloft("Torso_Cloth1_loincloth", c, torso_box(1.0, -1.02, -0.72, 0.05), n=4)
    box("Torso_Cloth1_flap", c, (0.5, 0.05, 0.6), loc=(0, -0.55, -1.15), bevel=0.02)
    for i, (x, y) in enumerate(((-0.25, -0.1), (0.2, 0.1), (0.0, 0.3))):
        blob(f"Head_Hair_tuft{i}", c, 0.16, (x, y, 2.12), scale=(1, 1, 0.6), noise=0.3, seed=86 + i)

def colorize():
    COL = {"Skin": (0.55, 0.6, 0.5), "Dark": (0.05, 0.03, 0.03), "Eye": (0.85, 0.82, 0.7), "Bone": (0.72, 0.66, 0.5),
           "Kegare": (0.04, 0.03, 0.05), "Cloth1": (0.72, 0.71, 0.66), "Cloth2": (0.13, 0.13, 0.15), "Cloth3": (0.85, 0.84, 0.8), "Accent": (0.4, 0.09, 0.11),
           "Shoe": (0.06, 0.06, 0.07), "Hair": (0.08, 0.07, 0.06), "Stripe": (0.9, 0.9, 0.85), "Helmet": (0.9, 0.9, 0.85), "Growth": (0.05, 0.02, 0.08),
           "Sac": (0.1, 0.06, 0.1), "Badge": (0.75, 0.6, 0.2), "Cap": (0.1, 0.12, 0.25)}
    for o in bpy.data.objects:
        for p in o.name.split("_"):
            if p in COL:
                o.color = (*COL[p], 1); break


# ---------------- reference pass (RE-style townsfolk on Roblox bodies) ----------------
def front_panel(c, name, pts, y, depth=0.025):
    """flat polygon prism on the torso front: pts = [(x, z), ...] in order"""
    bm = bmesh.new()
    a = [bm.verts.new((x, y, z)) for (x, z) in pts]
    b = [bm.verts.new((x, y - depth, z)) for (x, z) in pts]
    n = len(pts)
    bm.faces.new(a); bm.faces.new(list(reversed(b)))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return obj_from_bm(bm, name, c)

def jacket(c, mat="Cloth2", inner="Cloth1", z0=-1.0, grow=0.08, seed=5, sleeves=(-0.7, -0.75)):
    yf = -(TORSO_D / 2 + grow)
    bloft("Torso_" + mat + "_jacket", c, torso_box(1.0, z0, 1.03, grow), n=4, cap0=False, cap1=True, ragged0=0.06, seed=seed)
    front_panel(c, "Torso_" + inner + "_front", [(-0.34, 1.02), (0.34, 1.02), (0.15, -0.2), (0.13, z0 + 0.02), (-0.13, z0 + 0.02), (-0.15, -0.2)], yf - 0.004)
    for sx in (-1, 1):
        ang = math.atan2(0.19, 1.22)
        box(f"Torso_{mat}_lapel{sx}", c, (0.16, 0.03, 1.24), loc=(sx * 0.255, yf - 0.03, 0.41), rot=(0, sx * ang, 0), bevel=0.01)
    sleeve(c, "RArm", 1.02, sleeves[0], grow=0.07, mat=mat, seed=seed + 1)
    sleeve(c, "LArm", 1.02, sleeves[1], grow=0.07, mat=mat, seed=seed + 2)
    return yf

def build_office(c):   # grey suit, open jacket over white shirt and tie
    yf = jacket(c, mat="Cloth2", inner="Cloth1", seed=5)
    box("Torso_Accent_tie", c, (0.17, 0.04, 0.9), loc=(0.02, yf - 0.05, 0.4), rot=(0, 0, R(5)), bevel=0.015)
    box("Torso_Accent_knot", c, (0.15, 0.05, 0.13), loc=(0, yf - 0.05, 0.9), bevel=0.03)
    box("Torso_Cloth3_lanyard", c, (0.17, 0.03, 0.22), loc=(-0.45, yf - 0.03, 0.15), bevel=0.02)
    trouser(c, "RLeg", -0.72, seed=6); trouser(c, "LLeg", -0.45, seed=7)
    shoe(c, "RLeg"); shoe(c, "LLeg")
    hair(c, "short")

def build_police(c):   # uniform shirt, patches, pocket flaps, badge, duty belt, cap
    shirt(c); waist(c)
    yf = -(TORSO_D / 2 + 0.04)
    sleeve(c, "RArm", 1.02, 0.25, seed=21); sleeve(c, "LArm", 1.02, 0.25, seed=22)
    for sx, limb in ((-1, "RArm"), (1, "LArm")):
        box(f"{limb}_Badge_patch", c, (0.03, 0.34, 0.4), loc=off(limb, (sx * 0.54, 0, 0.55)), bevel=0.04)
    for sx in (-1, 1):
        box(f"Torso_Cloth1_pocket{sx}", c, (0.38, 0.03, 0.14), loc=(sx * 0.45, yf - 0.02, 0.62), bevel=0.01)
        box(f"Torso_Cloth1_epaulette{sx}", c, (0.42, 0.7, 0.04), loc=(sx * 0.72, 0, 1.04), bevel=0.01)
    box("Torso_Badge_badge", c, (0.18, 0.03, 0.2), loc=(0.45, yf - 0.035, 0.82), bevel=0.03)
    band(c, "Torso", "Shoe", -0.74, 0.08, h=0.14)
    box("Torso_Badge_buckle", c, (0.2, 0.03, 0.12), loc=(0, yf - 0.1, -0.74), bevel=0.01)
    trouser(c, "RLeg", -0.72, seed=23); trouser(c, "LLeg", -0.72, seed=24)
    shoe(c, "RLeg"); shoe(c, "LLeg")
    lathe("Head_Cap_crown", c, [(0.66, 1.84), (0.7, 2.05), (0.74, 2.22), (0.0, 2.26)], segs=24, smooth=True)
    box("Head_Shoe_visor", c, (0.8, 0.45, 0.05), loc=(0, -0.78, 1.86), rot=(R(-10), 0, 0), bevel=0.03)
    box("Head_Badge_cap", c, (0.18, 0.03, 0.16), loc=(0, -0.725, 2.04), bevel=0.03)

def build_doctor(c):   # white lab coat with tails, pens, glasses
    yf = jacket(c, mat="Cloth3", inner="Cloth1", z0=-1.0, grow=0.09, seed=91, sleeves=(-0.75, -0.75))
    box("Torso_Accent_tie", c, (0.15, 0.04, 0.85), loc=(0, yf - 0.05, 0.42), bevel=0.015)
    box("Torso_Cloth3_pocket", c, (0.36, 0.03, 0.3), loc=(0.48, yf - 0.03, 0.55), bevel=0.01)
    for i, x in enumerate((0.42, 0.5)):
        box(f"Torso_Dark_pen{i}", c, (0.04, 0.04, 0.22), loc=(x, yf - 0.05, 0.72), bevel=0.01)
    for limb in ("RLeg", "LLeg"):
        bloft(f"{limb}_Cloth3_tail", c, lsec(limb, [(-0.25, 1.12, 1.14, 0, 0, 0.1), (1.02, 1.12, 1.14, 0, 0, 0.12)]), n=3, cap0=False, cap1=False, ragged0=0.12, seed=92)
        trouser(c, limb, -0.72, seed=93)
        shoe(c, limb)
    for sx in (-1, 1):
        face_feature(c, f"Head_Lens_{sx}", sx * 0.21, 1.63, (0.27, 0.27), out=0.03, depth=0.02)
    box("Head_Dark_bridge", c, (0.62, 0.03, 0.04), loc=(0, -0.66, 1.76), bevel=0.01)
    hair(c, "short", seed=94)

def build_maid(c):     # housekeeper: dark dress, white collar, cuffs and apron
    bloft("Torso_Cloth1_dress", c, torso_box(1.0, -1.02, 1.03, 0.04), n=4)
    yf = -(TORSO_D / 2 + 0.04)
    for sx in (-1, 1):
        box(f"Torso_Cloth3_collar{sx}", c, (0.42, 0.04, 0.24), loc=(sx * 0.22, yf - 0.02, 0.9), rot=(0, sx * R(-12), 0), bevel=0.05)
    front_panel(c, "Torso_Cloth3_apron", [(-0.5, 0.55), (0.5, 0.55), (0.55, -1.02), (-0.55, -1.02)], yf - 0.005)
    band(c, "Torso", "Cloth3", -0.45, 0.06, h=0.1)
    for limb in ("RArm", "LArm"):
        sleeve(c, limb, 1.02, -0.72, mat="Cloth1", seed=95)
        band(c, limb, "Cloth3", -0.68, 0.06, h=0.14)
    for limb in ("RLeg", "LLeg"):
        bloft(f"{limb}_Cloth1_skirt", c, lsec(limb, [(-0.4, 1.2, 1.2, 0, 0, 0.1), (1.02, 1.08, 1.08, 0, 0, 0.12)]), n=3, cap0=False, cap1=True, ragged0=0.15, seed=96)
        box(f"{limb}_Cloth3_apron", c, (0.92, 0.03, 1.2), loc=off(limb, (0, -0.625, 0.42)), bevel=0.01)
        shoe(c, limb)
    hair(c, "bun", seed=97)
    lathe("Head_Cloth3_band", c, [(0.7, 2.0), (0.68, 2.08)], segs=20, smooth=True)


def build_soldier(c):  # infected JGSDF: gas mask with red lenses, helmet, plate carrier, pouches, radio
    shirt(c, seed=101); waist(c)
    yf = -(TORSO_D / 2 + 0.04)
    sleeve(c, "RArm", 1.02, -0.8, seed=102); sleeve(c, "LArm", 1.02, -0.8, seed=103)
    for limb in ("RArm", "LArm"):
        band(c, limb, "Shoe", -0.92, 0.04, h=0.2)                  # gloves
    bloft("Torso_Accent_vest", c, torso_box(1.0, -0.62, 0.96, 0.12), n=4, cap0=True, cap1=False)
    for i, x in enumerate((-0.5, -0.17, 0.17, 0.5)):
        box(f"Torso_Accent_pouch{i}", c, (0.28, 0.16, 0.42), loc=(x, yf - 0.16, -0.25), bevel=0.03)
    box("Torso_Accent_admin", c, (0.6, 0.12, 0.34), loc=(0, yf - 0.14, 0.3), bevel=0.03)
    box("Torso_Badge_nametape", c, (0.42, 0.03, 0.1), loc=(0, yf - 0.215, 0.38), bevel=0.01)
    box("Torso_Accent_radio", c, (0.26, 0.18, 0.4), loc=(-0.6, 0.64, 0.5), bevel=0.03)
    cyl("Torso_Dark_antenna", c, 0.02, 1.0, loc=(-0.66, 0.66, 1.15), axis="Z", segs=6)
    band(c, "Torso", "Shoe", -0.76, 0.1, h=0.16)
    for limb in ("RLeg", "LLeg"):
        trouser(c, limb, -0.75, seed=104)
        shoe(c, limb)
        band(c, limb, "Shoe", -0.62, 0.06, h=0.3)                   # boot shafts
        box(f"{limb}_Accent_kneepad", c, (0.62, 0.12, 0.38), loc=off(limb, (0, -0.56, -0.05)), bevel=0.05)
    for sx, limb in ((-1, "RArm"), (1, "LArm")):
        box(f"{limb}_Badge_patch", c, (0.03, 0.3, 0.3), loc=off(limb, (sx * 0.54, 0, 0.55)), bevel=0.03)
    # helmet
    blob("Head_Helmet_shell", c, 0.72, (0, 0.04, 1.96), scale=(1.0, 1.05, 0.66), segs=16)
    lathe("Head_Helmet_rim", c, [(0.76, 1.78), (0.74, 1.86)], segs=24, smooth=True)
    # gas mask
    blob("Head_Mask_body", c, 0.5, (0, -0.5, 1.42), scale=(1.12, 0.5, 0.95), segs=16)
    for sx in (-1, 1):
        cyl(f"Head_Mask_rim{sx}", c, 0.16, 0.1, loc=(sx * 0.21, -0.7, 1.63), axis="Y", segs=16)
        cyl(f"Head_Lens_{sx}", c, 0.12, 0.04, loc=(sx * 0.21, -0.76, 1.63), axis="Y", segs=16)
        box(f"Head_Mask_strap{sx}", c, (0.06, 1.2, 0.12), loc=(sx * 0.6, 0.0, 1.62), bevel=0.02)
    cyl("Head_Mask_filter", c, 0.16, 0.3, loc=(0.0, -0.95, 1.2), axis="Y", segs=14)
    cyl("Head_Dark_filtergrill", c, 0.11, 0.02, loc=(0.0, -1.105, 1.2), axis="Y", segs=14)
