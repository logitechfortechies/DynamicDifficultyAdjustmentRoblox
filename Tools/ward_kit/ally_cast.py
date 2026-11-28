# The Last Noobian - ally cast (Nov 20 2026): non-soldier and specialist allies for the ward and the
# Sanctuary, in the same high-poly R6 style as the JGSDF soldier (ally_r6.py, whose helpers this reuses).
#   blender -b --factory-startup -P ally_cast.py -- <names|all>
# Cast (story bible): Police (Officer Sato, Kamiyama koban), Medic (JGSDF), Officer (Capt. Arai,
# 2nd Company), Firefighter (Shimokawa fire brigade), Worker (Hoshizora tunnel works), Doctor
# (Dr. Ayako Mori), Keeper (the shrine keeper).
# Each builds AK_<Name>.fbx (+ manifest + previews): one mesh per "<Limb>_<Tail>" group in R6 body
# space (torso centre at the origin, facing -Y, character right = -X, Z up), plus MarkO/MarkUp/MarkFwd.
# Roblox colours each Tail (WardKit.STYLE); new tails are listed in NEW_STYLE at the bottom.
import os, sys, json, math

HERE = os.path.dirname(os.path.abspath(__file__))
LIB = os.path.join(HERE, "ally_r6.py")
L = {"__name__": "ally_r6_lib", "__file__": LIB}
exec(open(LIB, encoding="utf-8").read(), L)
rbox, cyl, lathe, head_decal, oval, rrect, camo = L["rbox"], L["cyl"], L["lathe"], L["head_decal"], L["oval"], L["rrect"], L["camo"]
R, HEAD_R, HEAD_Z0, HEAD_Z1 = L["R"], L["HEAD_R"], L["HEAD_Z0"], L["HEAD_Z1"]
import bpy, bmesh
from mathutils import Vector, Matrix

IS_WIN = os.name == "nt"
ROOT = r"C:\Users\ACER\Documents\TheLastNoobian"
OUT_DIR = os.path.join(ROOT, "Assets", "Props", "Ward") if IS_WIN else os.path.join(HERE, "out")
PREV = os.path.join(HERE, "preview")
MAN = os.path.join(HERE, "manifest")

# preview colours for the new tails (Roblox: NEW_STYLE)
L["COL"].update({
    "Navy": (32, 40, 66), "Hiviz": (196, 222, 46), "Reflect": (205, 205, 205), "Gold": (214, 170, 64),
    "Black": (22, 22, 24), "Leather": (84, 54, 34), "ShoeBlack": (20, 20, 22), "Wood": (150, 110, 70),
    "Turnout": (38, 44, 62), "White": (236, 236, 232), "Red": (190, 30, 30), "Orange": (250, 110, 20),
    "Work": (52, 56, 66), "Khaki": (150, 134, 98), "Tabi": (34, 36, 52), "Cotton": (228, 226, 214),
    "RubberRed": (168, 40, 32), "Green": (40, 140, 72), "Lamp": (255, 240, 200),
    "Coat": (242, 242, 238), "Scrub": (64, 138, 140), "Latex": (120, 170, 220), "Hair": (30, 24, 26),
    "SurgMask": (176, 204, 224), "Lanyard": (40, 70, 150), "Silk": (244, 242, 234), "Hakama": (98, 60, 112),
    "HakamaDark": (74, 44, 88), "Lacquer": (14, 14, 16), "Grey": (176, 174, 170), "Brow": (36, 30, 28),
    "Paper": (226, 220, 198),
})


# ---------------------------------------------------------------- shared pieces
def arc(cu, cv, w, sag, th, n=12):
    """a curved stroke (smile / closed eye): sag > 0 bends down in the middle"""
    top, bot = [], []
    for i in range(n + 1):
        t = -1 + 2 * i / n
        x, y = cu + t * w / 2, cv - sag * (1 - t * t)
        top.append((x, y + th / 2))
        bot.append((x, y - th / 2))
    return top + list(reversed(bot))


def head(skin="Skin"):
    e = 0.17
    prof = []
    for i in range(7):
        a = R(-90 + 90 * i / 6)
        prof.append((HEAD_R - e + e * math.cos(a), HEAD_Z0 + e + e * math.sin(a)))
    for i in range(7):
        a = R(90 * i / 6)
        prof.append((HEAD_R - e + e * math.cos(a), HEAD_Z1 - e + e * math.sin(a)))
    lathe("Head_" + skin, prof, segs=40)


def face(style="stern", mouth=True):
    if style == "woman":
        for su in (-1, 1):
            head_decal("Head_Face", oval(su * 0.2, 1.47, 0.13, 0.22, n=24))
            head_decal("Head_Glint", oval(su * 0.2 + 0.03, 1.52, 0.05, 0.065, n=12), out=0.016, depth=0.006)
            head_decal("Head_Face", rrect(su * 0.29, 1.565, 0.09, 0.032, 0.014, rot=su * 28))  # lash flick
            head_decal("Head_Brow", rrect(su * 0.2, 1.67, 0.2, 0.034, 0.016, rot=-su * 6))
        if mouth:
            head_decal("Head_Face", arc(0.0, 1.22, 0.14, 0.025, 0.035))
        return
    if style == "elder":
        for su in (-1, 1):
            head_decal("Head_Face", arc(su * 0.2, 1.47, 0.17, -0.035, 0.035))  # smiling closed eyes
            head_decal("Head_Grey", rrect(su * 0.21, 1.62, 0.24, 0.075, 0.035, rot=-su * 10), out=0.006, depth=0.02)
            head_decal("Head_Face", arc(su * 0.36, 1.4, 0.07, -0.01, 0.014, n=6))  # crow's feet
        for v in (1.8, 1.86):
            head_decal("Head_Face", arc(0.0, v, 0.36, -0.015, 0.014))  # forehead lines
        for su in (-1, 1):  # moustache
            head_decal("Head_Grey", oval(su * 0.1, 1.27, 0.2, 0.07, n=16, rot=-su * 14), out=0.006, depth=0.03)
        head_decal("Head_Grey", oval(0.0, 1.08, 0.24, 0.2, n=20), out=0.006, depth=0.05)  # goatee
        return
    brow_rot = {"stern": 12, "calm": 0, "kind": -8}.get(style, 12)
    for su in (-1, 1):
        head_decal("Head_Face", oval(su * 0.19, 1.48, 0.12, 0.2, n=24))
        head_decal("Head_Glint", oval(su * 0.19 + 0.025, 1.53, 0.045, 0.06, n=12), out=0.016, depth=0.006)
        head_decal("Head_Face", rrect(su * 0.2, 1.645, 0.21, 0.055, 0.025, rot=su * brow_rot))
    if mouth:
        if style == "kind":
            head_decal("Head_Face", arc(0.0, 1.23, 0.22, 0.04, 0.04))
        else:
            head_decal("Head_Face", rrect(0.0, 1.21, 0.24 if style == "stern" else 0.2, 0.045, 0.02))


def torso(tail, camo_seed=None):
    rbox("Torso_" + tail, (2.0, 1.0, 2.0), (0, 0, 0), r=0.09)
    if camo_seed is not None:
        camo("Torso", (0, 0, 0), (2.0, 1.0, 2.0), (("y", -1), ("y", 1), ("x", -1), ("x", 1)), 11, camo_seed)


def arms(sleeve, hand="Skin", camo_seed=None, sleeve_bot=-0.5, cuff=True, cuff_tail=None):
    for side, sx in (("RArm", -1), ("LArm", 1)):
        x = sx * 1.5
        h = 1.0 - sleeve_bot
        zc = (1.0 + sleeve_bot) / 2
        rbox(side + "_" + sleeve, (1.0, 1.0, h), (x, 0, zc), r=0.08)
        if camo_seed is not None:
            camo(side, (x, 0, zc), (1.0, 1.0, h), (("y", -1), ("y", 1), ("x", sx), ("x", -sx)), 6, camo_seed + sx)
        if cuff:
            rbox(side + "_" + (cuff_tail or sleeve), (1.04, 1.04, 0.12), (x, 0, sleeve_bot), r=0.03, segs=2)
        hh = sleeve_bot + 1.0
        rbox(side + "_" + hand, (0.96, 0.96, hh), (x, 0, -1.0 + hh / 2), r=0.1)


def legs(tail, shoe, camo_seed=None, shoe_h=0.46, sole="Rubber", top_z=-1.0):
    for side, sx in (("RLeg", -1), ("LLeg", 1)):
        x = sx * 0.5
        bot = -3.0 + shoe_h
        rbox(side + "_" + tail, (1.0, 1.0, top_z - bot + 0.04), (x, 0, (top_z + bot) / 2), r=0.08)
        if camo_seed is not None:
            camo(side, (x, 0, (top_z + bot) / 2), (1.0, 1.0, top_z - bot), (("y", -1), ("y", 1), ("x", sx), ("x", -sx)), 6, camo_seed + sx)
        rbox(side + "_" + shoe, (1.02, 1.1, shoe_h), (x, -0.05, -3.0 + shoe_h / 2 + 0.04), r=0.1)
        if sole:
            rbox(side + "_" + sole, (1.05, 1.14, 0.09), (x, -0.05, -2.955), r=0.03, segs=2)


def belt(tail="Black", buckle="Metal", z=-0.93):
    rbox("Torso_" + tail, (2.06, 1.08, 0.16), (0, 0, z), r=0.04)
    rbox("Torso_" + buckle, (0.24, 0.05, 0.14), (0, -0.56, z), r=0.02, segs=2)


def cross(g, at, axis, size=0.24, th=0.08, depth=0.02):
    """a red cross plate centred at 'at', facing +/-axis ('x' or 'y')"""
    x, y, z = at
    if axis == "x":
        rbox(g, (depth, th, size), (x, y, z), r=0.005, segs=1)
        rbox(g, (depth, size, th), (x, y, z), r=0.005, segs=1)
    else:
        rbox(g, (th, depth, size), (x, y, z), r=0.005, segs=1)
        rbox(g, (size, depth, th), (x, y, z), r=0.005, segs=1)


def shell(g, r_in, r_out, z0, z1, a0, a1, segs=28, sy=1.0):
    """partial thick cylinder around Z between angles a0..a1 (degrees from the front -Y towards +X)"""
    p = bmesh.new()
    rings = []
    for (r, z) in ((r_in, z0), (r_out, z0), (r_out, z1), (r_in, z1)):
        ring = []
        for i in range(segs + 1):
            a = R(a0 + (a1 - a0) * i / segs)
            ring.append(p.verts.new((r * math.sin(a), -r * math.cos(a) * sy, z)))
        rings.append(ring)
    for k in range(4):
        A, B = rings[k], rings[(k + 1) % 4]
        for i in range(segs):
            f = p.faces.new((A[i], A[i + 1], B[i + 1], B[i]))
            f.smooth = True
    for idx in (0, segs):
        p.faces.new([rings[k][idx] for k in range(4)])
    bmesh.ops.recalc_face_normals(p, faces=p.faces)
    L["merge"](g, p)


def soldier_head_helmet():
    """the Type 88 helmet from ally_r6 (no goggles), returns the dome parameters"""
    c, rx, rz, sy = 1.78, 0.77, 0.66, 1.06
    hp = [(0.8, 1.71), (0.815, 1.75), (0.79, 1.785)]
    for i in range(1, 15):
        t = R(4 + 84 * i / 14)
        hp.append((rx * math.cos(t), c + rz * math.sin(t)))
    lathe("Head_Helmet", hp, segs=40, sy=sy)
    band = []
    for z in (1.97, 2.08):
        t = math.asin((z - c) / rz)
        band.append((rx * math.cos(t) + 0.018, z))
    lathe("Head_Strap", band, segs=40, sy=sy, cap0=False, cap1=False)
    head_decal("Head_Strap", rrect(0.0, 1.02, 2 * 0.78, 0.06, 0.02, n=2), out=0.002, depth=0.012)
    for su in (-1, 1):
        head_decal("Head_Strap", rrect(su * 0.78, 1.36, 0.07, 0.74, 0.02, n=2), out=0.002, depth=0.012)
    return c, rx, rz, sy


def jgsdf_body(seed=11, carrier=True, pack=True):
    torso("Uniform", seed)
    for sx in (-1, 1):
        rbox("Torso_Uniform", (0.52, 0.14, 0.24), (sx * 0.3, -0.44, 1.0), r=0.04, rot=(-18, 0, sx * -22))
    if carrier:
        for sy in (-1, 1):
            rbox("Torso_Gear", (1.52, 0.2, 1.34), (0, sy * 0.6, 0.2), r=0.07)
            rbox("Torso_Gear", (2.04, 0.14, 0.46), (0, sy * 0.56, -0.62), r=0.05)
            for z in (-0.5, -0.62, -0.74):
                rbox("Torso_Strap", (1.98, 0.03, 0.045), (0, sy * 0.64, z), r=0.01, segs=1)
        for sx in (-1, 1):
            rbox("Torso_Gear", (0.06, 1.24, 0.46), (sx * 1.02, 0, -0.62), r=0.02)
            rbox("Torso_Gear", (0.36, 1.36, 0.14), (sx * 0.52, 0, 1.0), r=0.05)
    belt("Strap", "Metal")
    if pack:
        rbox("Torso_Pack", (1.3, 0.4, 1.24), (0, 0.88, 0.12), r=0.1)
        rbox("Torso_Pack", (1.0, 0.16, 0.56), (0, 1.14, -0.14), r=0.06)
        for sx in (-1, 1):
            rbox("Torso_Strap", (0.08, 0.05, 0.62), (sx * 0.36, 1.1, 0.42), r=0.015, segs=1)
    arms("Uniform", "Glove", seed + 9)
    # flag on the left shoulder
    rbox("LArm_Patch", (0.03, 0.42, 0.28), (1.5 + 0.515, 0, 0.66), r=0.015, segs=2)
    cyl("LArm_Sun", (1.5 + 0.525, 0, 0.66), (1.5 + 0.537, 0, 0.66), 0.084, segs=24, smooth=False)
    legs("Uniform", "Boot", seed + 29, shoe_h=0.5)
    for side, sx in (("RLeg", -1), ("LLeg", 1)):
        x = sx * 0.5
        rbox(side + "_Boot", (1.05, 1.05, 0.12), (x, 0, -2.5), r=0.04, segs=2)
        rbox(side + "_Pad", (0.66, 0.14, 0.42), (x, -0.55, -2.1), r=0.08)


# ---------------------------------------------------------------- the cast
def police():
    """Officer Sato, Kamiyama Street koban: navy winter uniform, hi-vis vest, duty belt, revolver"""
    torso("Navy")
    for sx in (-1, 1):  # jacket collar + shirt collar + tie
        rbox("Torso_Navy", (0.6, 0.14, 0.28), (sx * 0.32, -0.45, 0.96), r=0.04, rot=(-16, 0, sx * -26))
    rbox("Torso_Cotton", (0.36, 0.06, 0.16), (0, -0.52, 0.94), r=0.02, segs=2)
    rbox("Torso_Navy", (0.12, 0.05, 0.42), (0, -0.54, 0.72), r=0.02, segs=2)
    # hi-vis vest (front, back, shoulder straps) with two reflective bands
    for sy in (-1, 1):
        rbox("Torso_Hiviz", (1.86, 0.12, 1.56), (0, sy * 0.54, 0.12), r=0.06)
        for z in (0.32, -0.28):
            rbox("Torso_Reflect", (1.88, 0.03, 0.12), (0, sy * 0.615, z), r=0.01, segs=1)
    for sx in (-1, 1):
        rbox("Torso_Hiviz", (0.4, 1.2, 0.12), (sx * 0.56, 0, 0.98), r=0.04)
    rbox("Torso_Reflect", (0.9, 0.03, 0.26), (0, 0.62, 0.68), r=0.01, segs=1)  # back panel (POLICE)
    rbox("Torso_Navy", (0.82, 0.02, 0.18), (0, 0.635, 0.68), r=0.008, segs=1)
    # badge + lapel radio with cord
    cyl("Torso_Gold", (0.42, -0.61, 0.62), (0.42, -0.64, 0.62), 0.09, segs=5, smooth=False)
    rbox("Torso_Black", (0.22, 0.1, 0.3), (-0.5, -0.66, 0.66), r=0.03)
    cyl("Torso_Black", (-0.5, -0.66, 0.5), (-0.62, -0.6, 0.0), 0.02, segs=8)
    # duty belt: holster (revolver grip), handcuff case, baton, radio
    belt("ShoeBlack", "Metal", z=-0.9)
    rbox("Torso_ShoeBlack", (0.3, 0.34, 0.5), (-0.86, -0.3, -1.0), r=0.05)
    rbox("Torso_Wood", (0.16, 0.12, 0.26), (-0.86, -0.36, -0.68), r=0.04, rot=(14, 0, 0))
    rbox("Torso_ShoeBlack", (0.3, 0.16, 0.24), (0.42, -0.6, -0.92), r=0.04)
    cyl("Torso_ShoeBlack", (0.88, -0.2, -0.75), (0.88, -0.2, -1.8), 0.05, segs=12)
    rbox("Torso_ShoeBlack", (0.26, 0.18, 0.36), (0.5, 0.58, -0.92), r=0.04)
    arms("Navy", "Skin", sleeve_bot=-0.56)
    for side, sx in (("RArm", -1), ("LArm", 1)):  # shoulder patches
        rbox(side + "_Navy", (0.03, 0.42, 0.42), (sx * 2.015, 0, 0.62), r=0.03, segs=2)
        cyl(side + "_Gold", (sx * 2.02, 0, 0.62), (sx * 2.04, 0, 0.62), 0.12, segs=5, smooth=False)
    legs("Navy", "ShoeBlack", shoe_h=0.4)
    for side, sx in (("RLeg", -1), ("LLeg", 1)):
        rbox(side + "_Navy", (0.04, 1.0, 1.56), (sx * 0.5 + sx * 0.5, 0, -1.78), r=0.01, segs=1)  # seam
    # head: peaked police cap with badge
    head()
    face("calm")
    cap = [(0.0, 2.38), (0.55, 2.38), (0.78, 2.35), (0.82, 2.3), (0.72, 2.12), (0.67, 2.05), (0.67, 1.86), (0.0, 1.86)]
    lathe("Head_Navy", [(r, z) for (r, z) in reversed(cap)], segs=40, sy=1.04)
    lathe("Head_ShoeBlack", [(0.685, 1.86), (0.685, 2.02)], segs=40, sy=1.04, cap0=False, cap1=False)
    Mv = Matrix.Translation((0, -0.62, 1.88)) @ Matrix.Rotation(R(-12), 4, 'X')
    rbox("Head_ShoeBlack", (1.02, 0.46, 0.05), (0, -0.16, 0), r=0.02, M=Mv)
    cyl("Head_Gold", (0, -0.7, 2.14), (0, -0.74, 2.14), 0.1, segs=5, smooth=False)
    head_decal("Head_Gold", rrect(0.0, 1.93, 1.0, 0.04, 0.015, n=2), out=0.06, depth=0.01)


def medic():
    """JGSDF medic: the rifleman's kit, red-cross armband, helmet crosses, aid bag on the back"""
    jgsdf_body(seed=13)
    # IFAK + medical pouches instead of magazines
    for x in (-0.46, 0.0, 0.46):
        rbox("Torso_Gear", (0.38, 0.24, 0.46), (x, -0.82, -0.22), r=0.05)
    rbox("Torso_Patch", (0.3, 0.03, 0.3), (0.0, -0.95, -0.2), r=0.02, segs=2)
    cross("Torso_Sun", (0.0, -0.965, -0.2), "y", size=0.22, th=0.07)
    rbox("Torso_Gear", (0.86, 0.14, 0.34), (0, -0.77, 0.5), r=0.04)
    # aid bag: white field with a red cross on the pack
    rbox("Torso_Patch", (0.62, 0.03, 0.62), (0, 1.1, 0.2), r=0.02, segs=2)
    cross("Torso_Sun", (0, 1.12, 0.2), "y", size=0.46, th=0.14)
    # armband on the left arm (outer and front faces)
    rbox("LArm_Patch", (1.06, 1.06, 0.34), (1.5, 0, 0.18), r=0.03, segs=2)
    cross("LArm_Sun", (2.035, 0, 0.18), "x", size=0.24, th=0.08)
    cross("LArm_Sun", (1.5, -0.535, 0.18), "y", size=0.24, th=0.08)
    rbox("RArm_Strap", (0.03, 0.34, 0.38), (-1.5 - 0.515, 0, 0.66), r=0.04, segs=2)
    head()
    face("kind")
    c, rx, rz, sy = soldier_head_helmet()
    for sx in (-1, 1):  # white squares with red crosses on both sides of the helmet
        z = 2.0
        t = math.asin((z - c) / rz)
        x = sx * (rx * math.cos(t) + 0.01)
        rbox("Head_Patch", (0.03, 0.34, 0.34), (x, 0, z), r=0.02, segs=2, rot=(0, -sx * 20, 0))
        cross("Head_Sun", (x + sx * 0.02, 0, z), "x", size=0.24, th=0.08)
    t = math.asin((2.05 - c) / rz)
    yf = -(rx * math.cos(t) * sy + 0.01)
    rbox("Head_Patch", (0.34, 0.03, 0.34), (0, yf, 2.05), r=0.02, segs=2, rot=(20, 0, 0))
    cross("Head_Sun", (0, yf - 0.02, 2.05), "y", size=0.24, th=0.08)


def officer():
    """Capt. H. Arai, 2nd Company: field uniform, no plate carrier, field cap, map case, binoculars"""
    jgsdf_body(seed=17, carrier=False, pack=False)
    for sx in (-1, 1):  # chest pockets with flaps
        rbox("Torso_Uniform", (0.56, 0.06, 0.6), (sx * 0.5, -0.53, 0.38), r=0.03, segs=2)
        rbox("Torso_Uniform", (0.6, 0.08, 0.16), (sx * 0.5, -0.55, 0.66), r=0.03, segs=2)
        rbox("Torso_Gold", (0.14, 0.04, 0.06), (sx * 0.32, -0.52, 0.94), r=0.01, segs=1)  # collar rank
    rbox("Torso_Strap", (0.32, 0.03, 0.1), (0.5, -0.57, 0.44), r=0.01, segs=1)  # name tape
    # binoculars on a neck strap
    for sx in (-1, 1):
        cyl("Torso_Black", (sx * 0.13, -0.62, 0.2), (sx * 0.13, -0.62, -0.18), 0.12, segs=16)
    rbox("Torso_Black", (0.3, 0.12, 0.12), (0, -0.62, 0.02), r=0.03)
    cyl("Torso_Strap", (-0.13, -0.6, 0.2), (-0.3, -0.5, 0.95), 0.02, segs=6)
    cyl("Torso_Strap", (0.13, -0.6, 0.2), (0.3, -0.5, 0.95), 0.02, segs=6)
    # radio handset on the left shoulder + coiled cord
    rbox("Torso_Black", (0.16, 0.1, 0.32), (0.78, -0.56, 0.74), r=0.04)
    cyl("Torso_Black", (0.78, -0.56, 0.58), (0.7, -0.45, -0.3), 0.025, segs=8)
    # pistol holster on the belt, map case on the left thigh
    rbox("Torso_Gear", (0.3, 0.36, 0.5), (-0.86, -0.28, -1.0), r=0.05)
    rbox("LLeg_Gear", (0.12, 0.72, 0.62), (1.07, -0.04, -1.62), r=0.05)
    rbox("LLeg_Paper", (0.03, 0.56, 0.42), (1.135, -0.04, -1.6), r=0.01, segs=1)
    head()
    face("stern")
    # field cap: crown, band, brim, rank pin
    cap = [(0.0, 2.32), (0.62, 2.32), (0.69, 2.28), (0.7, 2.16), (0.66, 1.92), (0.0, 1.92)]
    lathe("Head_Uniform", [(r, z) for (r, z) in reversed(cap)], segs=40, sy=1.06)
    lathe("Head_Strap", [(0.675, 1.92), (0.685, 2.0)], segs=40, sy=1.06, cap0=False, cap1=False)
    Mv = Matrix.Translation((0, -0.64, 1.95)) @ Matrix.Rotation(R(-14), 4, 'X')
    rbox("Head_Uniform", (0.9, 0.42, 0.05), (0, -0.14, 0), r=0.02, M=Mv)
    rbox("Head_Gold", (0.12, 0.03, 0.12), (0, -0.72, 2.16), r=0.02, segs=2)


def firefighter():
    """Shimokawa fire brigade: turnout coat with reflective bands, SCBA, helmet with neck flap"""
    torso("Turnout")
    for sx in (-1, 1):  # raised storm collar
        rbox("Torso_Turnout", (0.7, 0.18, 0.34), (sx * 0.32, -0.42, 1.02), r=0.05, rot=(-8, 0, sx * -18))
    for sy in (-1, 1):
        for z in (0.5, -0.5):
            rbox("Torso_Reflect", (2.04, 0.03, 0.1), (0, sy * 0.515, z + 0.07), r=0.01, segs=1)
            rbox("Torso_Yellow", (2.04, 0.03, 0.08), (0, sy * 0.52, z - 0.03), r=0.01, segs=1)
    rbox("Torso_Turnout", (0.1, 0.05, 1.9), (0.0, -0.53, 0.0), r=0.02, segs=1)  # zip flap
    # SCBA: harness straps, waist belt, air cylinder, regulator mask hanging on the chest
    for sx in (-1, 1):
        rbox("Torso_Black", (0.22, 1.2, 0.1), (sx * 0.5, 0, 1.0), r=0.03)
        rbox("Torso_Black", (0.2, 0.06, 1.6), (sx * 0.5, -0.54, 0.2), r=0.02, segs=1)
    rbox("Torso_Black", (2.06, 1.1, 0.18), (0, 0, -0.86), r=0.04)
    rbox("Torso_Black", (1.2, 0.16, 1.8), (0, 0.6, 0.0), r=0.06)  # back plate
    cyl("Torso_Metal", (0, 0.92, -0.75), (0, 0.92, 0.9), 0.3, segs=24)
    for z in (0.6, -0.4):
        cyl("Torso_Yellow", (0, 0.92, z), (0, 0.92, z + 0.1), 0.305, segs=24)
    cyl("Torso_Black", (0, 0.92, 0.9), (0, 0.92, 1.05), 0.12, segs=12)
    cyl("Torso_Black", (0, 0.86, -0.75), (-0.62, -0.52, -0.6), 0.04, segs=8)
    rbox("Torso_Black", (0.5, 0.2, 0.46), (-0.4, -0.68, -0.42), r=0.12)
    rbox("Torso_Lens", (0.4, 0.05, 0.28), (-0.4, -0.79, -0.36), r=0.06)
    arms("Turnout", "Leather", sleeve_bot=-0.5)
    for side, sx in (("RArm", -1), ("LArm", 1)):
        rbox(side + "_Reflect", (1.04, 1.04, 0.1), (sx * 1.5, 0, -0.25), r=0.02, segs=1)
        rbox(side + "_Yellow", (1.04, 1.04, 0.08), (sx * 1.5, 0, -0.35), r=0.02, segs=1)
        rbox(side + "_Red", (0.03, 0.4, 0.3), (sx * 2.015, 0, 0.62), r=0.02, segs=2)  # brigade patch
    legs("Turnout", "Black", shoe_h=0.62, sole="Rubber")
    for side, sx in (("RLeg", -1), ("LLeg", 1)):
        x = sx * 0.5
        rbox(side + "_Reflect", (1.04, 1.04, 0.1), (x, 0, -2.0), r=0.02, segs=1)
        rbox(side + "_Yellow", (1.04, 1.04, 0.08), (x, 0, -2.1), r=0.02, segs=1)
        rbox(side + "_Yellow", (0.9, 0.2, 0.2), (x, -0.56, -2.86), r=0.06)  # toe cap
    head()
    face("stern")
    # helmet: white shell with a red stripe, brim, neck flap, visor raised
    hp = [(0.84, 1.86), (0.86, 1.9), (0.8, 1.93)]
    for i in range(1, 15):
        t = R(4 + 84 * i / 14)
        hp.append((0.76 * math.cos(t), 1.9 + 0.62 * math.sin(t)))
    lathe("Head_White", hp, segs=40, sy=1.08)
    for i in range(13):  # red crest stripe laid along the dome, front to back
        t = R(28 + 124 * i / 12)
        y, z = -0.785 * math.cos(t) * 1.08, 1.9 + 0.64 * math.sin(t)
        rbox("Head_Red", (0.13, 0.17, 0.05), (0, y, z), r=0.015, segs=1, rot=(-math.degrees(t) + 90, 0, 0))
    shell("Head_Turnout", 0.8, 0.86, 1.06, 1.9, 75, 285, segs=30, sy=1.06)  # shikoro neck flap
    for z in (1.3, 1.6):
        shell("Head_Reflect", 0.86, 0.875, z, z + 0.08, 80, 280, segs=30, sy=1.06)
    Mv = Matrix.Translation((0, -0.83, 2.13)) @ Matrix.Rotation(R(-34), 4, 'X')
    rbox("Head_Lens", (0.96, 0.04, 0.34), (0, 0, 0), r=0.05, M=Mv)
    for sx in (-1, 1):
        rbox("Head_Black", (0.06, 0.12, 0.12), (sx * 0.5, -0.74, 2.08), r=0.02, segs=1)  # visor pivots


def worker():
    """Hoshizora redevelopment tunnel worker (tobi): hard hat + headlamp, hi-vis harness,
    work jacket, nikka-pokka trousers, jika-tabi, towel round the neck"""
    torso("Work")
    rbox("Torso_Work", (0.12, 0.05, 1.9), (0.0, -0.53, 0.0), r=0.02, segs=1)
    for sx in (-1, 1):
        rbox("Torso_Work", (0.5, 0.06, 0.44), (sx * 0.5, -0.53, 0.4), r=0.03, segs=2)
    # towel round the neck, ends tucked in front
    lathe("Torso_Cotton", [(0.56, 0.9), (0.66, 0.96), (0.66, 1.08), (0.56, 1.12)], segs=32, sy=0.8, cap0=False, cap1=False)
    for sx in (-1, 1):
        rbox("Torso_Cotton", (0.24, 0.06, 0.5), (sx * 0.24, -0.55, 0.7), r=0.04)
    # orange hi-vis harness + reflective cross straps
    for sy in (-1, 1):
        for sx in (-1, 1):
            rbox("Torso_Orange", (0.36, 0.08, 1.9), (sx * 0.5, sy * 0.53, 0.0), r=0.03, segs=2)
            rbox("Torso_Reflect", (0.12, 0.03, 1.9), (sx * 0.5, sy * 0.575, 0.0), r=0.01, segs=1)
        rbox("Torso_Orange", (2.0, 0.08, 0.3), (0, sy * 0.53, -0.5), r=0.03, segs=2)
    # tool belt with pouches, a hammer loop and a tape measure
    belt("Leather", "Metal", z=-0.92)
    for (x, w) in ((-0.62, 0.42), (0.62, 0.42)):
        rbox("Torso_Leather", (w, 0.3, 0.5), (x, -0.6, -1.0), r=0.05)
    rbox("Torso_Yellow", (0.26, 0.2, 0.26), (0.96, -0.2, -0.95), r=0.06)
    arms("Work", "Cotton", sleeve_bot=-0.5)
    for side, sx in (("RArm", -1), ("LArm", 1)):
        rbox(side + "_RubberRed", (0.98, 0.5, 0.42), (sx * 1.5, -0.25, -0.79), r=0.08)  # rubber palms
        rbox(side + "_Green", (0.03, 0.36, 0.26), (sx * 2.015, 0, 0.62), r=0.02, segs=2)  # company patch
    # nikka-pokka: baggy at the knee, wrapped tight into tall jika-tabi
    for side, sx in (("RLeg", -1), ("LLeg", 1)):
        x = sx * 0.5
        rbox(side + "_Khaki", (1.0, 1.0, 0.7), (x, 0, -1.33), r=0.08)
        rbox(side + "_Khaki", (1.2, 1.24, 0.66), (x, 0, -1.92), r=0.26)
        rbox(side + "_Tabi", (1.02, 1.06, 0.82), (x, -0.02, -2.56), r=0.1)
        for i in range(4):  # kohaze clasps
            rbox(side + "_Metal", (0.05, 0.04, 0.05), (x + sx * 0.5, 0.2, -2.3 - i * 0.16), r=0.01, segs=1)
        rbox(side + "_Tabi", (0.03, 0.4, 0.2), (x - sx * 0.2, -0.56, -2.88), r=0.01, segs=1)  # split toe
        rbox(side + "_Rubber", (1.05, 1.14, 0.09), (x, -0.05, -2.955), r=0.03, segs=2)
    head()
    face("calm")
    # hard hat: white shell, green Hoshizora band, brim, headlamp
    prof = [(0.92, 1.84), (0.93, 1.87), (0.76, 1.9)]
    for i in range(1, 15):
        t = R(6 + 84 * i / 14)
        prof.append((0.74 * math.cos(t), 1.9 + 0.56 * math.sin(t)))
    lathe("Head_White", prof, segs=40, sy=1.1)
    rbox("Head_White", (0.16, 1.5, 0.08), (0, 0.0, 2.44), r=0.04, segs=2)  # ridge
    lathe("Head_Green", [(0.75, 1.96), (0.74, 2.06)], segs=40, sy=1.1, cap0=False, cap1=False)
    rbox("Head_Black", (0.26, 0.16, 0.18), (0, -0.84, 2.05), r=0.05)
    rbox("Head_Lamp", (0.18, 0.03, 0.12), (0, -0.925, 2.05), r=0.03, segs=2)


def doctor():
    """Dr. Ayako Mori, clinic quarantine wing: white coat over scrubs, surgical mask, stethoscope,
    ID lanyard, latex gloves, hair tied back"""
    torso("Scrub")
    # white coat: front panels open over the scrubs, lapels, back, pockets with pens
    for sx in (-1, 1):
        rbox("Torso_Coat", (0.72, 0.08, 2.0), (sx * 0.66, -0.52, 0.0), r=0.03, segs=2)
        rbox("Torso_Coat", (0.3, 0.07, 0.64), (sx * 0.32, -0.56, 0.62), r=0.03, segs=2, rot=(0, 0, sx * -14))
        rbox("Torso_Coat", (0.08, 1.04, 2.0), (sx * 1.0, 0, 0.0), r=0.03, segs=2)
        rbox("Torso_Coat", (0.48, 0.05, 0.42), (sx * 0.62, -0.57, -0.56), r=0.02, segs=2)
    rbox("Torso_Coat", (2.04, 0.08, 2.0), (0, 0.52, 0.0), r=0.03, segs=2)
    for (x, t) in ((-0.5, "Lanyard"), (-0.44, "Black"), (-0.38, "Red")):
        cyl("Torso_" + t, (x, -0.6, 0.28), (x, -0.6, 0.5), 0.022, segs=8)
    # stethoscope round the neck
    lathe("Torso_Black", [(0.6, 0.96), (0.64, 0.98), (0.6, 1.0)], segs=32, sy=0.82, cap0=False, cap1=False)
    for sx in (-1, 1):
        cyl("Torso_Black", (sx * 0.2, -0.54, 0.96), (sx * 0.12, -0.6, 0.35), 0.025, segs=8)
    cyl("Torso_Metal", (0.0, -0.62, 0.32), (0.0, -0.66, 0.32), 0.08, segs=16)
    cyl("Torso_Black", (-0.12, -0.6, 0.35), (0.0, -0.62, 0.32), 0.022, segs=8)
    # ID card on a lanyard
    cyl("Torso_Lanyard", (0.25, -0.54, 0.96), (0.5, -0.6, 0.3), 0.02, segs=6)
    rbox("Torso_White", (0.22, 0.02, 0.3), (0.52, -0.62, 0.15), r=0.02, segs=2)
    rbox("Torso_Lanyard", (0.22, 0.025, 0.07), (0.52, -0.63, 0.25), r=0.01, segs=1)
    arms("Coat", "Latex", sleeve_bot=-0.56, cuff_tail="Coat")
    # scrub trousers, white clogs, the coat's skirt split over the legs (it moves with them)
    legs("Scrub", "White", shoe_h=0.34, sole="White")
    for side, sx in (("RLeg", -1), ("LLeg", 1)):
        x = sx * 0.5
        rbox(side + "_Coat", (1.06, 0.08, 1.2), (x, -0.53, -1.6), r=0.03, segs=2)
        rbox(side + "_Coat", (1.06, 0.08, 1.2), (x, 0.53, -1.6), r=0.03, segs=2)
        rbox(side + "_Coat", (0.08, 1.12, 1.2), (x + sx * 0.53, 0, -1.6), r=0.03, segs=2)
    head()
    face("woman", mouth=False)
    # surgical mask over the lower face with ear loops
    shell("Head_SurgMask", 0.61, 0.665, 0.98, 1.4, -46, 46, segs=24)
    for v in (1.28, 1.18, 1.08):
        shell("Head_SurgMask", 0.66, 0.678, v, v + 0.025, -42, 42, segs=24)
    for su in (-1, 1):
        head_decal("Head_SurgMask", rrect(su * 0.68, 1.33, 0.5, 0.03, 0.012, n=2, rot=-su * 10), out=0.004, depth=0.012)
    # hair: crown cap, back and sides (face open at the front), side-swept bangs, ponytail
    lathe("Head_Hair", [(0.0, 2.2), (0.42, 2.19), (0.62, 2.12), (0.69, 2.0), (0.69, 1.88), (0.0, 1.88)][::-1], segs=40, sy=1.02)
    shell("Head_Hair", 0.6, 0.7, 1.12, 1.98, 52, 308, segs=30, sy=1.02)
    shell("Head_Hair", 0.6, 0.7, 1.78, 1.98, -56, 56, segs=28)        # fringe
    shell("Head_Hair", 0.6, 0.69, 1.64, 1.8, -54, -8, segs=16)         # side-swept lock
    cyl("Head_Hair", (0, 0.66, 1.78), (0, 0.84, 1.62), 0.17, segs=18, r2=0.15)
    cyl("Head_Hair", (0, 0.84, 1.62), (0, 0.86, 1.2), 0.15, segs=18, r2=0.11)
    cyl("Head_Hair", (0, 0.86, 1.2), (0, 0.8, 0.86), 0.11, segs=18, r2=0.03)
    cyl("Head_Lanyard", (0, 0.7, 1.75), (0, 0.8, 1.66), 0.16, segs=18)  # hair tie


def keeper():
    """The shrine keeper of the Kamiyama shrine: white hakui, purple hakama, eboshi, shaku"""
    torso("Silk")
    # wrap collar (left over right) and the hakama waist ties over the hakui
    rbox("Torso_Silk", (0.22, 0.05, 0.9), (-0.14, -0.52, 0.62), r=0.03, segs=2, rot=(0, -34, 0))   # under (right)
    rbox("Torso_Silk", (0.24, 0.06, 1.2), (0.07, -0.55, 0.5), r=0.03, segs=2, rot=(0, 32, 0))      # over (left)
    rbox("Torso_Silk", (0.6, 0.05, 0.14), (0.0, -0.53, 0.97), r=0.03, segs=2)                     # back of the collar
    rbox("Torso_Hakama", (2.06, 1.08, 0.5), (0, 0, -0.76), r=0.05)
    rbox("Torso_HakamaDark", (2.08, 1.1, 0.08), (0, 0, -0.52), r=0.02, segs=1)
    rbox("Torso_Hakama", (0.5, 0.08, 0.2), (0.0, -0.58, -0.56), r=0.04, segs=2)  # front knot
    rbox("Torso_Hakama", (1.2, 0.1, 0.56), (0, 0.56, -0.66), r=0.05)  # koshi-ita back board
    # wide sleeves (sode) hanging below the arms, hands bare
    arms("Silk", "Skin", sleeve_bot=-0.62, cuff=False)
    for side, sx in (("RArm", -1), ("LArm", 1)):
        x = sx * 1.5
        rbox(side + "_Silk", (1.1, 1.3, 1.0), (x, 0.1, -0.2), r=0.1)
        rbox(side + "_Silk", (0.9, 0.3, 0.7), (x, 0.65, -0.62), r=0.12)
    rbox("RArm_Wood", (0.14, 0.05, 0.8), (-1.5, -0.56, -0.9), r=0.03, segs=2, rot=(-20, 0, 0))  # shaku
    # hakama legs: wide, pleated, white tabi and zori
    for side, sx in (("RLeg", -1), ("LLeg", 1)):
        x = sx * 0.5
        rbox(side + "_Hakama", (1.14, 1.22, 2.0), (x, 0, -1.92), r=0.08)
        for k in (-1, 0, 1):
            rbox(side + "_HakamaDark", (0.05, 0.03, 1.9), (x + k * 0.28, -0.615, -1.92), r=0.01, segs=1)
        rbox(side + "_White", (0.9, 0.96, 0.2), (x, -0.04, -2.88), r=0.08)
        rbox(side + "_Wood", (0.98, 1.1, 0.07), (x, -0.06, -2.97), r=0.02, segs=2)
        cyl(side + "_Red", (x - 0.2, -0.38, -2.78), (x + 0.2, -0.38, -2.78), 0.025, segs=8)  # zori thong
    head()
    face("elder")
    # eboshi: tall lacquered cap, tilted back, with a white chin cord
    Mv = Matrix.Translation((0, 0.1, 2.1)) @ Matrix.Rotation(R(14), 4, 'X')
    rbox("Head_Lacquer", (0.74, 0.5, 1.0), (0, 0.02, 0.48), r=0.12, M=Mv)
    rbox("Head_Lacquer", (0.76, 0.24, 0.16), (0, -0.16, 1.0), r=0.06, rot=(-20, 0, 0), M=Mv)   # folded crest
    lathe("Head_Lacquer", [(0.66, 1.98), (0.66, 2.14)], segs=40, sy=1.02, cap0=False, cap1=False)
    for su in (-1, 1):
        head_decal("Head_White", rrect(su * 0.66, 1.42, 0.05, 0.78, 0.02, n=2), out=0.002, depth=0.012)


CAST = {"Police": police, "Medic": medic, "Officer": officer, "Firefighter": firefighter,
        "Worker": worker, "Doctor": doctor, "Keeper": keeper}


def build(name):
    L["clear_scene"]()
    L["G"].clear()
    L["NAME"] = "AK_" + name
    L["OUT_FBX"] = os.path.join(OUT_DIR, "AK_" + name + ".fbx")
    CAST[name]()
    objs, marks, tris = L["build_objects"]()
    os.makedirs(OUT_DIR, exist_ok=True)
    L["export"](objs + marks)
    os.makedirs(PREV, exist_ok=True)
    L["render"](os.path.join(PREV, "AK_" + name + ".png"), objs, (-0.55, -1.0, 0.25), res=(600, 740))
    L["render"](os.path.join(PREV, "AK_" + name + "_back.png"), objs, (0.65, 1.0, 0.3), res=(600, 740))
    os.makedirs(MAN, exist_ok=True)
    with open(os.path.join(MAN, "AK_" + name + ".json"), "w") as f:
        json.dump({"name": "AK_" + name, "groups": tris, "fbx": L["OUT_FBX"]}, f)
    print("BUILT", name, sum(tris.values()), "tris", len(tris), "groups")
    return tris




def closeups(names):
    for n in names:
        L["clear_scene"](); L["G"].clear(); L["NAME"] = "AK_" + n
        CAST[n]()
        objs, marks, tris = L["build_objects"]()
        L["render"](os.path.join(PREV, "AK_" + n + "_face.png"), objs, (-0.3, -1.0, 0.1), dist=4.6, target=(0, 0, 1.6), res=(560, 520))


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["all"]
    names = list(CAST) if "all" in argv else [a for a in argv if a in CAST]
    if "faces" in argv:
        closeups(names if names else list(CAST))
    else:
        for n in names:
            build(n)
