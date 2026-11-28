# ward_infill_kit.py — 8 original Japanese models to fill missing spots in Shimokawa Ward
# Inspired by the reference Japanese town/shrine/riverfront screenshots (100% original geometry).
#   WK_RyokanHall    2-storey traditional Japanese hall with curved kawara roofs, veranda & glowing shoji
#   WK_MachiyaShop   2-storey dark-timber Japanese izakaya/machiya shophouse with red noren & lattice
#   WK_MachiyaCafe   2-storey plaster-and-timber Japanese cafe/shophouse with rooftop signboard & indigo noren
#   WK_GardenHouse   Modern-traditional Japanese residential home with tiled roof, garden wall & garage
#   WK_RedBridge     Arched vermilion-red wooden Japanese footbridge (Taiko-bashi) for Zen Koi Pond
#   WK_AutumnMaple   Sculpted Japanese Momiji autumn maple tree (burnt-orange & crimson foliage)
#   WK_ParkBench     Japanese promenade timber-and-stone park bench for riverfront & village streets
#   WK_WardTower     Iconic 240-stud red-and-white steel lattice communications tower for the skyline
#
# Run:
#   blender -b --factory-startup -P ward_infill_kit.py -- all
import bpy, bmesh, math, json, os, sys, random
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
_src = open(os.path.join(HERE, "ward_kit.py"), encoding="utf-8").read().rsplit('if __name__ == "__main__":', 1)[0]
WK = {"__name__": "ward_kit", "__file__": os.path.join(HERE, "ward_kit.py")}
exec(compile(_src, "ward_kit.py", "exec"), WK)

Kit, T, Rz, Rx, Ry = WK["Kit"], WK["T"], WK["Rz"], WK["Rx"], WK["Ry"]
COLORS = WK["COLORS"]
COLORS.update({
    "Kawara":       (0.16, 0.19, 0.24),
    "KawaraRidge":  (0.24, 0.27, 0.32),
    "WoodDark":     (0.20, 0.13, 0.08),
    "WoodWarm":     (0.44, 0.27, 0.14),
    "CastleWhite":  (0.86, 0.84, 0.78),
    "PlasterWarm":  (0.76, 0.72, 0.64),
    "ShojiGlow":    (1.00, 0.84, 0.56),
    "StoneBase":    (0.46, 0.45, 0.42),
    "StoneLight":   (0.68, 0.67, 0.63),
    "RedLacquer":   (0.66, 0.12, 0.09),
    "NorenRed":     (0.58, 0.11, 0.10),
    "NorenBlue":    (0.12, 0.18, 0.34),
    "Brass":        (0.78, 0.62, 0.24),
    "SignWood":     (0.42, 0.30, 0.18),
    "SignPale":     (0.82, 0.80, 0.76),
    "BrickWarm":    (0.58, 0.30, 0.18),
    "RoofTerracotta": (0.62, 0.24, 0.14),
    "MapleRed":     (0.78, 0.22, 0.08),
    "MapleOrange":  (0.90, 0.42, 0.10),
    "MapleGold":    (0.88, 0.58, 0.14),
    "Bark":         (0.24, 0.17, 0.12),
    "TowerRed":     (0.86, 0.16, 0.10),
    "TowerWhite":   (0.94, 0.93, 0.91),
    "BeaconRed":    (1.00, 0.08, 0.05),
    "DeckGlass":    (0.26, 0.36, 0.44),
    "DeckLit":      (1.00, 0.78, 0.45),
    "DarkSlate":    (0.18, 0.19, 0.21),
})

PIECES = {}


def curved_hip_roof(k, W, D, z0, H, overhang=3.6, ridge_frac=0.44, flare=0.45, g="Kawara", gr="KawaraRidge", gw="WoodDark"):
    """Build a crisp traditional Japanese curved hip-and-gable (irimoya) kawara roof with corner sweep & ridge caps."""
    halfW = W * 0.5 + overhang
    halfD = D * 0.5 + overhang
    rW = W * 0.5 * ridge_frac
    steps = 5

    # Stepped concave-curved roof tiers for authentic sweeping Japanese eave curve
    for i in range(steps):
        t0 = i / steps
        t1 = (i + 1) / steps
        # Concave curve: gentle near eave, steeper near ridge
        z_a = z0 + H * (t0 ** 1.38)
        z_b = z0 + H * (t1 ** 1.38)
        w_a = halfW * (1 - t0) + rW * t0
        w_b = halfW * (1 - t1) + rW * t1
        d_a = halfD * (1 - t0) + 0.35 * t0
        d_b = halfD * (1 - t1) + 0.35 * t1
        # Slight upward eave kick on bottom tier
        k0 = flare if i == 0 else 0.0

        tmp = bmesh.new()
        v0 = tmp.verts.new((-w_a, -d_a, z_a + k0))
        v1 = tmp.verts.new(( w_a, -d_a, z_a + k0))
        v2 = tmp.verts.new(( w_a,  d_a, z_a + k0))
        v3 = tmp.verts.new((-w_a,  d_a, z_a + k0))
        u0 = tmp.verts.new((-w_b, -d_b, z_b))
        u1 = tmp.verts.new(( w_b, -d_b, z_b))
        u2 = tmp.verts.new(( w_b,  d_b, z_b))
        u3 = tmp.verts.new((-w_b,  d_b, z_b))
        # Outer sloped faces
        tmp.faces.new((v0, v1, u1, u0))
        tmp.faces.new((v1, v2, u2, u1))
        tmp.faces.new((v2, v3, u3, u2))
        tmp.faces.new((v3, v0, u0, u3))
        if i == 0:
            tmp.faces.new((v3, v2, v1, v0))
        if i == steps - 1:
            tmp.faces.new((u0, u1, u2, u3))
        bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
        k.merge(g, tmp)

    # Prominent main ridge beam (mune) with upturned ornamental end tiles (onigawara)
    k.box(gr, (0, 0, z0 + H + 0.45), (rW * 2.0 + 1.4, 1.0, 0.95), bevel=0.08)
    for sx in (-1, 1):
        k.box(gr, (sx * (rW + 0.85), 0, z0 + H + 0.85), (0.8, 1.2, 1.35), bevel=0.08)
        # Diagonal hip ridges running from ridge ends to all 4 upturned corners
        for sy in (-1, 1):
            p0 = Vector((sx * rW, 0, z0 + H + 0.25))
            p1 = Vector((sx * (halfW + 0.25), sy * (halfD + 0.25), z0 + flare + 0.35))
            k.cyl(gr, p0, p1, 0.32, segs=6)
            # Corner upturn finial
            k.box(gr, (sx * (halfW + 0.35), sy * (halfD + 0.35), z0 + flare + 0.65), (0.65, 0.65, 0.75), bevel=0.06)

    # Exposed wooden rafter tails (taruki) under the eaves on front/back
    nx = max(4, int((W + overhang) // 2.2))
    for i in range(nx + 1):
        rx = -(W * 0.5 + overhang * 0.75) + (W + overhang * 1.5) * (i / nx)
        for sy in (-1, 1):
            k.box(gw, (rx, sy * (D * 0.5 + overhang * 0.45), z0 - 0.18), (0.32, overhang * 0.95, 0.34))
    # Under-eave soffit fascia band
    k.box(gw, (0, 0, z0 - 0.35), (W + 0.9, D + 0.9, 0.45))


def shoji_bay(k, cx, cy, z0, w, h, facing='y-', lit=True):
    """Wooden lattice shoji screen inset into a wall bay."""
    sgn = -1 if facing == 'y-' else (1 if facing == 'y+' else 0)
    sgx = -1 if facing == 'x-' else (1 if facing == 'x+' else 0)
    g_pane = "ShojiGlow" if lit else "Core"
    if sgn != 0:
        k.box(g_pane, (cx, cy + sgn * 0.05, z0 + h * 0.5), (w - 0.35, 0.18, h - 0.35))
        # Outer timber frame
        k.box("WoodDark", (cx, cy + sgn * 0.16, z0 + 0.16), (w, 0.32, 0.32))
        k.box("WoodDark", (cx, cy + sgn * 0.16, z0 + h - 0.16), (w, 0.32, 0.32))
        for sx in (-1, 1):
            k.box("WoodDark", (cx + sx * (w * 0.5 - 0.16), cy + sgn * 0.16, z0 + h * 0.5), (0.32, 0.32, h))
        # Shoji muntins
        for gx in (-0.25, 0.0, 0.25):
            k.box("WoodDark", (cx + gx * w, cy + sgn * 0.15, z0 + h * 0.5), (0.14, 0.16, h - 0.3))
        for gz in (0.28, 0.55, 0.80):
            k.box("WoodDark", (cx, cy + sgn * 0.15, z0 + gz * h), (w - 0.3, 0.16, 0.14))
    else:
        k.box(g_pane, (cx + sgx * 0.05, cy, z0 + h * 0.5), (0.18, w - 0.35, h - 0.35))
        k.box("WoodDark", (cx + sgx * 0.16, cy, z0 + 0.16), (0.32, w, 0.32))
        k.box("WoodDark", (cx + sgx * 0.16, cy, z0 + h - 0.16), (0.32, w, 0.32))
        for sy in (-1, 1):
            k.box("WoodDark", (cx + sgx * 0.16, cy + sy * (w * 0.5 - 0.16), z0 + h * 0.5), (0.32, 0.32, h))
        for gy in (-0.25, 0.0, 0.25):
            k.box("WoodDark", (cx + sgx * 0.15, cy + gy * w, z0 + h * 0.5), (0.16, 0.14, h - 0.3))
        for gz in (0.28, 0.55, 0.80):
            k.box("WoodDark", (cx + sgx * 0.15, cy, z0 + gz * h), (0.16, w - 0.3, 0.14))


# ------------------------------------------------------------------ 1. WK_RyokanHall
def ryokan_hall():
    """2-storey traditional Japanese hall/ryokan matching Ref Screenshots 1-4."""
    k = Kit("WK_RyokanHall", 201)
    # Stone foundation plinth + wrap-around engawa veranda
    PW, PD, PH = 40.0, 30.0, 2.6
    k.box("StoneBase", (0, 0, PH * 0.5), (PW, PD, PH), bevel=0.12)
    k.box("StoneLight", (0, 0, PH + 0.16), (PW + 0.4, PD + 0.4, 0.32), bevel=0.06)
    # Wooden veranda deck
    VW, VD = 38.0, 28.0
    k.box("WoodWarm", (0, 0, PH + 0.48), (VW, VD, 0.34))

    # Ground floor main hall body
    W1, D1, H1 = 29.0, 20.0, 10.6
    z1 = PH + 0.65
    k.box("CastleWhite", (0, 0, z1 + H1 * 0.5), (W1, D1, H1))
    # Dark timber structural columns & horizontal beams on ground floor
    for x in (-14.5, -9.6, -4.8, 0.0, 4.8, 9.6, 14.5):
        for sy in (-1, 1):
            k.box("WoodDark", (x, sy * (D1 * 0.5 + 0.12), z1 + H1 * 0.5), (0.65, 0.55, H1 + 0.2))
    for y in (-10.0, -5.0, 0.0, 5.0, 10.0):
        for sx in (-1, 1):
            k.box("WoodDark", (sx * (W1 * 0.5 + 0.12), y, z1 + H1 * 0.5), (0.55, 0.65, H1 + 0.2))
    for bz in (z1 + 0.4, z1 + 7.6, z1 + H1 - 0.4):
        k.box("WoodDark", (0, 0, bz), (W1 + 0.55, D1 + 0.55, 0.55))

    # Glowing shoji screens on ground floor (front & back + sides)
    for cx in (-12.0, -7.2, 7.2, 12.0):
        shoji_bay(k, cx, -D1 * 0.5, z1 + 0.8, 4.0, 6.6, 'y-', lit=True)
        shoji_bay(k, cx,  D1 * 0.5, z1 + 0.8, 4.0, 6.6, 'y+', lit=(abs(cx) < 10))
    # Central wide wooden sliding entrance doors on front
    k.box("WoodWarm", (0, -D1 * 0.5 - 0.10, z1 + 4.1), (8.6, 0.28, 7.2))
    for gx in (-2.2, 0.0, 2.2):
        k.box("WoodDark", (gx, -D1 * 0.5 - 0.22, z1 + 4.1), (0.28, 0.22, 7.2))
    shoji_bay(k, 0, -D1 * 0.5, z1 + 7.9, 8.8, 2.0, 'y-', lit=True)
    for cy in (-7.5, -2.5, 2.5, 7.5):
        shoji_bay(k, -W1 * 0.5, cy, z1 + 0.8, 4.1, 6.6, 'x-', lit=(abs(cy) < 5))
        shoji_bay(k,  W1 * 0.5, cy, z1 + 0.8, 4.1, 6.6, 'x+', lit=(abs(cy) < 5))

    # Veranda outer porch columns & dark-red/brown balustrade railing (with front stair opening!)
    for x in (-18.4, -12.2, -6.1, 6.1, 12.2, 18.4):
        for sy in (-1, 1):
            k.box("WoodDark", (x, sy * 13.4, z1 + H1 * 0.5), (0.62, 0.62, H1 + 0.4))
    for y in (-13.4, -6.7, 0.0, 6.7, 13.4):
        for sx in (-1, 1):
            k.box("WoodDark", (sx * 18.4, y, z1 + H1 * 0.5), (0.62, 0.62, H1 + 0.4))
    # Balustrade rails around veranda (leaving center front open for steps!)
    rz = z1 + 2.4
    k.box("RedLacquer", (-12.3, -13.4, rz), (12.4, 0.36, 0.36))
    k.box("RedLacquer", ( 12.3, -13.4, rz), (12.4, 0.36, 0.36))
    k.box("WoodDark",   (-12.3, -13.4, rz - 1.1), (12.4, 0.26, 0.24))
    k.box("WoodDark",   ( 12.3, -13.4, rz - 1.1), (12.4, 0.26, 0.24))
    k.box("RedLacquer", (0, 13.4, rz), (37.2, 0.36, 0.36))
    k.box("WoodDark",   (0, 13.4, rz - 1.1), (37.2, 0.26, 0.24))
    for sx in (-1, 1):
        k.box("RedLacquer", (sx * 18.4, 0, rz), (0.36, 27.2, 0.36))
        k.box("WoodDark",   (sx * 18.4, 0, rz - 1.1), (0.26, 27.2, 0.24))

    # Front stone entrance stairs descending from veranda to ground
    for s in range(4):
        sz = (s + 0.5) * (PH / 4.0)
        sy = -PD * 0.5 - 3.6 + s * 1.1
        k.box("StoneLight", (0, sy, sz), (10.5, 1.3, PH / 4.0 + 0.1), bevel=0.04)
    for sx in (-5.5, 5.5):
        k.box("StoneBase", (sx, -PD * 0.5 - 1.9, PH * 0.45), (0.9, 4.4, PH * 0.9))

    # Sweeping lower kawara roof skirt wrapping the ground veranda
    z_roof1 = z1 + H1
    curved_hip_roof(k, VW - 1.0, VD - 1.0, z_roof1, 6.2, overhang=3.4, ridge_frac=0.58, flare=0.55)

    # Upper 2nd floor hall + balcony railing
    W2, D2, H2 = 22.0, 15.0, 8.8
    z2 = z_roof1 + 4.2
    k.box("CastleWhite", (0, 0, z2 + H2 * 0.5), (W2, D2, H2))
    # Upper balcony deck & railing
    k.box("WoodDark", (0, 0, z2 + 0.2), (W2 + 3.6, D2 + 3.6, 0.4))
    for sx in (-1, 1):
        k.box("RedLacquer", (sx * (W2 * 0.5 + 1.6), 0, z2 + 2.1), (0.32, D2 + 3.4, 0.32))
    for sy in (-1, 1):
        k.box("RedLacquer", (0, sy * (D2 * 0.5 + 1.6), z2 + 2.1), (W2 + 3.4, 0.32, 0.32))
    # Upper timber columns & shoji windows
    for x in (-11.0, -5.5, 0.0, 5.5, 11.0):
        for sy in (-1, 1):
            k.box("WoodDark", (x, sy * (D2 * 0.5 + 0.1), z2 + H2 * 0.5), (0.55, 0.48, H2 + 0.2))
    for cx in (-8.2, -2.75, 2.75, 8.2):
        shoji_bay(k, cx, -D2 * 0.5, z2 + 1.2, 4.4, 5.6, 'y-', lit=True)
        shoji_bay(k, cx,  D2 * 0.5, z2 + 1.2, 4.4, 5.6, 'y+', lit=True)
    for cy in (-3.8, 3.8):
        shoji_bay(k, -W2 * 0.5, cy, z2 + 1.2, 5.2, 5.6, 'x-', lit=True)
        shoji_bay(k,  W2 * 0.5, cy, z2 + 1.2, 5.2, 5.6, 'x+', lit=True)

    # Upper main sweeping kawara roof!
    curved_hip_roof(k, W2, D2, z2 + H2, 7.6, overhang=3.8, ridge_frac=0.42, flare=0.65)

    # Clean box colliders (plinth + hall + upper tier)
    k.col((0, 0, (z_roof1 + 2.0) * 0.5), (PW, PD, z_roof1 + 2.0))
    k.col((0, 0, z2 + H2 * 0.5), (W2 + 3.0, D2 + 3.0, H2 + 6.0))
    return k


# ------------------------------------------------------------------ 2. WK_MachiyaShop
def machiya_shop():
    """2-storey dark-timber Japanese Izakaya / Machiya shophouse with red noren & lattice (Ref 5 & 8)."""
    k = Kit("WK_MachiyaShop", 202)
    W, D, H1, H2 = 30.0, 22.0, 10.2, 8.6
    # Stone curb base
    k.box("StoneBase", (0, 0, 0.45), (W + 0.6, D + 0.6, 0.9), bevel=0.06)
    z1 = 0.9
    # 1F dark timber wall
    k.box("WoodDark", (0, 0, z1 + H1 * 0.5), (W, D, H1))
    # Front timber framing & glowing shoji + wooden lattice (koshi) on left/right
    for cx in (-9.6, 9.6):
        shoji_bay(k, cx, -D * 0.5, z1 + 1.2, 8.2, 6.8, 'y-', lit=True)
        # Fine vertical wooden koshi slats over the glowing window
        for i in range(11):
            sx = cx - 3.8 + i * 0.76
            k.box("WoodWarm", (sx, -D * 0.5 - 0.24, z1 + 4.6), (0.16, 0.20, 6.6))
    # Central doorway recess with warm interior light + 4 hanging crimson NOREN fabric panels!
    k.box("ShojiGlow", (0, -D * 0.5 + 0.15, z1 + 4.0), (8.0, 0.2, 7.6))
    k.box("WoodWarm", (0, -D * 0.5 - 0.15, z1 + 7.9), (8.8, 0.35, 0.45))
    for ni in range(4):
        nx = -3.0 + ni * 2.0
        k.box("NorenRed", (nx, -D * 0.5 - 0.35, z1 + 6.1), (1.72, 0.14, 3.1), bevel=0.03)
    # Iconic weathered wooden signboard above doorway
    k.box("SignWood", (0, -D * 0.5 - 0.45, z1 + 9.2), (11.5, 0.38, 2.1), bevel=0.05)
    k.box("WoodDark", (0, -D * 0.5 - 0.52, z1 + 9.2), (11.9, 0.16, 2.35))
    # Hanging red chochin lantern beside entrance
    for sx in (-5.2, 5.2):
        k.box("WoodDark", (sx, -D * 0.5 - 0.6, z1 + 8.1), (0.18, 1.2, 0.18))
        k.sphere("Lantern", (sx, -D * 0.5 - 1.0, z1 + 7.0), 0.72, sub=2, sx=0.85, sy=0.85, sz=1.3)
        k.box("DarkSlate", (sx, -D * 0.5 - 1.0, z1 + 7.95), (0.75, 0.75, 0.22))
        k.box("DarkSlate", (sx, -D * 0.5 - 1.0, z1 + 6.05), (0.75, 0.75, 0.22))

    # Sloped first-floor rain eave (hisashi) projecting over sidewalk
    k.push(T(0, -D * 0.5 - 1.6, z1 + H1 - 0.3) @ Rx(-16))
    k.box("Kawara", (0, 0, 0), (W + 1.4, 3.6, 0.38), bevel=0.05)
    k.box("WoodDark", (0, 0.1, -0.25), (W + 0.8, 3.2, 0.22))
    k.pop()

    # 2nd floor: warm plaster walls framed by dark wood beams + wide upper shoji windows
    z2 = z1 + H1
    k.box("PlasterWarm", (0, 0, z2 + H2 * 0.5), (W - 0.4, D - 0.4, H2))
    for x in (-14.8, -7.4, 0.0, 7.4, 14.8):
        for sy in (-1, 1):
            k.box("WoodDark", (x, sy * (D * 0.5 - 0.1), z2 + H2 * 0.5), (0.55, 0.45, H2 + 0.2))
    for bz in (z2 + 0.35, z2 + H2 - 0.35):
        k.box("WoodDark", (0, 0, bz), (W + 0.15, D + 0.15, 0.48))
    for cx in (-11.1, -3.7, 3.7, 11.1):
        shoji_bay(k, cx, -D * 0.5 + 0.2, z2 + 1.4, 6.2, 5.6, 'y-', lit=(cx > -5))
        shoji_bay(k, cx,  D * 0.5 - 0.2, z2 + 1.4, 6.2, 5.6, 'y+', lit=False)
    for cy in (-4.8, 4.8):
        shoji_bay(k, -W * 0.5 + 0.2, cy, z2 + 1.4, 6.2, 5.2, 'x-', lit=False)
        shoji_bay(k,  W * 0.5 - 0.2, cy, z2 + 1.4, 6.2, 5.2, 'x+', lit=False)

    # Pitched Japanese tiled gable roof (kirizuma)
    zr = z2 + H2
    rH = 6.2
    ovX, ovY = 1.8, 2.8
    pts = [(-(D * 0.5 + ovY), 0.0), (0.0, rH), (D * 0.5 + ovY, 0.0), (D * 0.5 + ovY, -0.5), (0.0, rH - 0.7), (-(D * 0.5 + ovY), -0.5)]
    k.push(T(0, 0, zr))
    k.prism("Kawara", pts, 'x', -(W * 0.5 + ovX), W * 0.5 + ovX)
    # Gable plaster infill triangles on left & right ends
    gpts = [(-(D * 0.5 - 0.2), -0.1), (0.0, rH - 0.6), (D * 0.5 - 0.2, -0.1)]
    k.prism("PlasterWarm", gpts, 'x', -(W * 0.5 - 0.2), W * 0.5 - 0.2)
    # Heavy ridge tile beam + gable bargeboards
    k.box("KawaraRidge", (0, 0, rH + 0.35), (W + ovX * 2 + 0.4, 1.0, 0.85), bevel=0.06)
    k.pop()

    k.col((0, 0, (zr + 3.0) * 0.5), (W, D, zr + 3.0))
    return k


# ------------------------------------------------------------------ 3. WK_MachiyaCafe
def machiya_cafe():
    """2-storey plaster-and-timber Japanese cafe/shop with rooftop signboard & indigo noren (Ref 5 & 8)."""
    k = Kit("WK_MachiyaCafe", 203)
    W, D, H1, H2 = 26.0, 20.0, 9.6, 8.2
    k.box("StoneBase", (0, 0, 0.4), (W + 0.6, D + 0.6, 0.8), bevel=0.05)
    z1 = 0.8
    # 1F cream stucco + timber base
    k.box("CastleWhite", (0, 0, z1 + H1 * 0.5), (W, D, H1))
    k.box("WoodDark", (0, -D * 0.5 - 0.08, z1 + 1.5), (W + 0.2, 0.3, 3.0))
    # Shopfront display window (left) + entry doorway with indigo noren (right)
    shoji_bay(k, -4.5, -D * 0.5, z1 + 1.8, 12.0, 6.2, 'y-', lit=True)
    k.box("ShojiGlow", (7.0, -D * 0.5 + 0.15, z1 + 3.8), (6.4, 0.2, 7.2))
    for ni in range(3):
        nx = 4.9 + ni * 2.1
        k.box("NorenBlue", (nx, -D * 0.5 - 0.34, z1 + 5.9), (1.82, 0.14, 2.9), bevel=0.03)
    # Projecting timber porch awning
    k.push(T(0, -D * 0.5 - 1.5, z1 + H1 - 0.4) @ Rx(-14))
    k.box("WoodWarm", (0, 0, 0), (W + 1.0, 3.4, 0.36), bevel=0.04)
    k.pop()

    # 2F half-timbered Japanese facade with wide luminous windows (Manga Cafe reference!)
    z2 = z1 + H1
    k.box("CastleWhite", (0, 0, z2 + H2 * 0.5), (W, D, H2))
    for x in (-13.0, -6.5, 0.0, 6.5, 13.0):
        k.box("WoodDark", (x, -D * 0.5 - 0.08, z2 + H2 * 0.5), (0.55, 0.42, H2 + 0.2))
        k.box("WoodDark", (x,  D * 0.5 + 0.08, z2 + H2 * 0.5), (0.55, 0.42, H2 + 0.2))
    k.box("WoodDark", (0, 0, z2 + 0.3), (W + 0.3, D + 0.3, 0.45))
    k.box("WoodDark", (0, 0, z2 + H2 - 0.3), (W + 0.3, D + 0.3, 0.45))
    for cx in (-9.75, -3.25, 3.25, 9.75):
        shoji_bay(k, cx, -D * 0.5, z2 + 1.6, 5.4, 5.2, 'y-', lit=True)

    # Pitched tiled roof + iconic wide rooftop wooden/metal signboard perched on front edge!
    zr = z2 + H2
    rH = 5.4
    pts = [(-(D * 0.5 + 2.2), 0.0), (0.0, rH), (D * 0.5 + 2.2, 0.0), (D * 0.5 + 2.2, -0.45), (0.0, rH - 0.6), (-(D * 0.5 + 2.2), -0.45)]
    k.push(T(0, 0, zr))
    k.prism("Kawara", pts, 'x', -(W * 0.5 + 1.4), W * 0.5 + 1.4)
    gpts = [(-(D * 0.5 - 0.1), -0.1), (0.0, rH - 0.5), (D * 0.5 - 0.1, -0.1)]
    k.prism("CastleWhite", gpts, 'x', -(W * 0.5 - 0.1), W * 0.5 - 0.1)
    k.box("KawaraRidge", (0, 0, rH + 0.3), (W + 3.2, 0.9, 0.75))
    # Prominent rooftop signboard (like the Manga Cafe sign in Ref 5 & 8!)
    k.box("SignPale", (0, -D * 0.5 + 0.4, 2.8), (19.0, 0.55, 4.4), bevel=0.06)
    k.box("DarkSlate", (0, -D * 0.5 + 0.4, 5.05), (19.4, 0.72, 0.32))
    k.box("DarkSlate", (0, -D * 0.5 + 0.4, 0.55), (19.4, 0.72, 0.32))
    for sx in (-7.5, 0.0, 7.5):
        k.cyl("Rail", (sx, -D * 0.5 + 0.6, 4.2), (sx, -D * 0.5 + 3.6, 1.4), 0.14, segs=6)
    k.pop()

    k.col((0, 0, (zr + 3.0) * 0.5), (W, D, zr + 3.0))
    return k


# ------------------------------------------------------------------ 4. WK_GardenHouse
def garden_house():
    """Modern-traditional Japanese residential home with tiled roof, brick canopy, garden wall & garage (Ref 9)."""
    k = Kit("WK_GardenHouse", 204)
    # Main 2F stucco house (left-center) + 1F tiled wing / garage (right)
    k.box("StoneBase", (0, 0, 0.35), (26.0, 21.0, 0.7))
    z0 = 0.7
    # Left 2-storey gable block
    W1, D1, H1 = 14.0, 15.0, 14.8
    x1, y1 = -4.5, 1.5
    k.box("CastleWhite", (x1, y1, z0 + H1 * 0.5), (W1, D1, H1))
    # Upper dark-framed window + sliding shutter
    k.box("DarkSlate", (x1 + 1.0, y1 - D1 * 0.5 - 0.12, z0 + 11.0), (7.6, 0.32, 4.2))
    k.box("DeckGlass", (x1 - 0.6, y1 - D1 * 0.5 - 0.16, z0 + 11.0), (4.2, 0.18, 3.6))
    k.box("Rail",      (x1 + 3.0, y1 - D1 * 0.5 - 0.22, z0 + 11.0), (2.8, 0.22, 3.8))
    # Terracotta brick awning band across 1F front (Ref 9 signature detail!)
    k.box("BrickWarm", (x1, y1 - D1 * 0.5 - 1.1, z0 + 7.6), (W1 + 1.4, 2.5, 1.5), bevel=0.05)
    # Wooden entry door + warm ground window
    k.box("WoodWarm", (x1 - 4.0, y1 - D1 * 0.5 - 0.12, z0 + 3.6), (3.4, 0.3, 6.8))
    shoji_bay(k, x1 + 2.2, y1 - D1 * 0.5, z0 + 1.4, 6.2, 5.2, 'y-', lit=True)
    # Gable roof on left 2F block (front-facing triangular gable like Ref 9!)
    k.push(T(x1, y1, z0 + H1))
    gpts = [(-(W1 * 0.5 + 1.2), 0.0), (0.0, 5.2), (W1 * 0.5 + 1.2, 0.0), (W1 * 0.5 + 1.2, -0.45), (0.0, 4.6), (-(W1 * 0.5 + 1.2), -0.45)]
    k.prism("Kawara", gpts, 'y', -(D1 * 0.5 + 1.4), D1 * 0.5 + 1.4)
    infill = [(-W1 * 0.5, 0.0), (0.0, 4.7), (W1 * 0.5, 0.0)]
    k.prism("CastleWhite", infill, 'y', -D1 * 0.5, D1 * 0.5)
    k.pop()

    # Right 1-storey traditional tiled wing with corrugated garage door / sliding entry
    W2, D2, H2 = 10.6, 14.0, 8.8
    x2, y2 = 7.6, 1.8
    k.box("PlasterWarm", (x2, y2, z0 + H2 * 0.5), (W2, D2, H2))
    k.box("Shutter", (x2 + 0.4, y2 - D2 * 0.5 - 0.1, z0 + 3.4), (7.6, 0.25, 6.2))
    for sl in range(6):
        k.box("DarkSlate", (x2 + 0.4, y2 - D2 * 0.5 - 0.22, z0 + 1.0 + sl * 1.0), (7.4, 0.08, 0.12))
    # Sloped kawara roof over right wing
    k.push(T(x2, y2, z0 + H2))
    rpts = [(-(D2 * 0.5 + 1.6), 0.0), (0.0, 3.8), (D2 * 0.5 + 1.6, 0.0), (D2 * 0.5 + 1.6, -0.4), (0.0, 3.3), (-(D2 * 0.5 + 1.6), -0.4)]
    k.prism("Kawara", rpts, 'x', -W2 * 0.5, W2 * 0.5 + 1.4)
    k.pop()

    # Low front concrete/stone garden wall with coping cap & entry gap (Ref 9!)
    k.box("StoneLight", (-3.5, -9.2, z0 + 2.1), (11.5, 0.75, 4.2))
    k.box("DarkSlate",  (-3.5, -9.2, z0 + 4.3), (11.8, 0.95, 0.28))
    k.box("StoneBase",  (11.6, -7.8, z0 + 2.1), (1.1, 3.4, 4.2))
    k.box("StoneBase",  (-12.2, -7.4, z0 + 2.1), (1.1, 4.2, 4.2))
    # Little front potted bushes by the garden wall
    for px in (-10.2, 3.5):
        k.box("BrickWarm", (px, -8.3, z0 + 0.7), (1.2, 1.2, 1.4))
        k.sphere("Leaves", (px, -8.3, z0 + 2.0), 1.05, sub=2, sz=1.1)

    k.col((0, 0.5, (z0 + H1 + 2.0) * 0.5), (25.5, 19.5, z0 + H1 + 2.0))
    return k


# ------------------------------------------------------------------ 5. WK_RedBridge
def red_bridge():
    """Arched vermilion-red wooden Japanese footbridge (Taiko-bashi) over Zen Koi Pond (Ref 2 & 5)."""
    k = Kit("WK_RedBridge", 205)
    L = 28.0       # span along Y (front-back)
    W = 9.2        # walkable width along X
    ARCH = 3.6     # peak rise at center
    SEGS = 14

    def arch_z(y):
        u = y / (L * 0.5)
        return max(0.0, ARCH * (1.0 - u * u))

    # Arched timber deck planks + side stringers + walkable ramp colliders
    dy = L / SEGS
    for i in range(SEGS):
        y0 = -L * 0.5 + i * dy
        y1 = y0 + dy
        ym = (y0 + y1) * 0.5
        z0, z1 = arch_z(y0), arch_z(y1)
        zm = (z0 + z1) * 0.5
        ang = math.degrees(math.atan2(z1 - z0, dy))
        segL = math.hypot(dy, z1 - z0)

        k.push(T(0, ym, zm) @ Rx(ang))
        k.box("WoodWarm", (0, 0, -0.18), (W, segL + 0.14, 0.36), bevel=0.04)
        for sx in (-1, 1):
            k.box("RedLacquer", (sx * (W * 0.5 + 0.15), 0, -0.45), (0.45, segL + 0.2, 0.95))
        k.col((0, 0, -0.25), (W, segL + 0.2, 0.5), ramp=True)
        k.pop()

    # Support pilings under the bridge into the pond bed
    for sy in (-0.36, 0.36):
        py = sy * L
        pz = arch_z(py)
        for sx in (-1, 1):
            k.cyl("WoodDark", (sx * (W * 0.42), py, -4.0), (sx * (W * 0.42), py, pz - 0.3), 0.42, segs=8)
        k.box("WoodDark", (0, py, pz - 0.8), (W + 0.6, 0.65, 0.65))

    # Curved vermilion lacquer balustrades + posts + brass giboshi finials!
    post_ys = [-L * 0.5 + i * (L / 6.0) for i in range(7)]
    for sx in (-1, 1):
        px = sx * (W * 0.5 + 0.12)
        for idx, py in enumerate(post_ys):
            pz = arch_z(py)
            is_end = (idx == 0 or idx == len(post_ys) - 1 or idx == 3)
            ph = 3.5 if is_end else 3.05
            k.box("RedLacquer", (px, py, pz + ph * 0.5), (0.46, 0.46, ph), bevel=0.04)
            if is_end:
                # Iconic golden brass giboshi onion cap
                k.cyl("Brass", (px, py, pz + ph), (px, py, pz + ph + 0.45), 0.30, segs=8, r2=0.22)
                k.sphere("Brass", (px, py, pz + ph + 0.68), 0.30, sub=2, sz=1.25)
                k.cyl("Brass", (px, py, pz + ph + 0.95), (px, py, pz + ph + 1.25), 0.12, segs=6, r2=0.02)
        # Continuous curved top & mid handrails
        for i in range(len(post_ys) - 1):
            ya, yb = post_ys[i], post_ys[i + 1]
            za, zb = arch_z(ya), arch_z(yb)
            k.cyl("RedLacquer", (px, ya, za + 2.85), (px, yb, zb + 2.85), 0.22, segs=8)
            k.cyl("RedLacquer", (px, ya, za + 1.55), (px, yb, zb + 1.55), 0.14, segs=6)
        # Side railing colliders so players don't walk off the sides
        k.col((px, 0, ARCH * 0.5 + 1.8), (0.6, L, 3.6))

    return k


# ------------------------------------------------------------------ 6. WK_AutumnMaple
def autumn_maple():
    """Sculpted Japanese Momiji Autumn Maple tree with layered orange/red/gold canopy (Ref 2 & 5)."""
    k = Kit("WK_AutumnMaple", 206)
    rnd = k.rnd
    # Gnarled curving lower trunk + roots
    k.cyl("Bark", (0, 0, -0.6), (0.35, -0.2, 6.2), 1.05, segs=10, r2=0.72)
    k.cyl("Bark", (0.35, -0.2, 6.0), (-0.15, 0.25, 11.2), 0.72, segs=8, r2=0.48)
    for r in range(4):
        a = math.radians(r * 90 + 25)
        k.cyl("Bark", (math.cos(a) * 1.6, math.sin(a) * 1.6, -0.4), (math.cos(a) * 0.5, math.sin(a) * 0.5, 1.8), 0.42, segs=6, r2=0.25)

    # 7 spreading Japanese maple boughs with layered flat-ish cloud foliage clusters
    tips = []
    for i in range(7):
        a = math.radians(i * (360.0 / 7.0) + rnd.uniform(-16, 16))
        z_start = rnd.uniform(7.2, 10.8)
        L = rnd.uniform(6.2, 9.4)
        dz = rnd.uniform(3.2, 6.5)
        p0 = Vector((0.0, 0.0, z_start))
        pm = p0 + Vector((math.cos(a) * L * 0.55, math.sin(a) * L * 0.55, dz * 0.55))
        p1 = p0 + Vector((math.cos(a) * L, math.sin(a) * L, dz))
        k.cyl("Bark", p0, pm, 0.42, segs=7, r2=0.28)
        k.cyl("Bark", pm, p1, 0.28, segs=6, r2=0.14)
        tips.append((p1, 1.0))
        # Secondary twig
        a2 = a + rnd.choice([-0.55, 0.55])
        p2 = pm + Vector((math.cos(a2) * L * 0.55, math.sin(a2) * L * 0.55, dz * 0.45))
        k.cyl("Bark", pm, p2, 0.22, segs=6, r2=0.10)
        tips.append((p2, 0.85))
    # Crown center tip
    tips.append((Vector((0, 0, 17.8)), 1.15))

    mats = ("MapleRed", "MapleOrange", "MapleGold")
    for (pt, sc) in tips:
        for c in range(3):
            off = Vector((rnd.uniform(-2.6, 2.6), rnd.uniform(-2.6, 2.6), rnd.uniform(-1.0, 1.5))) * sc
            rad = rnd.uniform(2.6, 4.0) * sc
            g = rnd.choice(mats)
            k.sphere(g, pt + off, rad, sub=2, sx=1.25, sy=1.18, sz=0.58)

    k.col((0, 0, 5.5), (2.2, 2.2, 11.0))
    return k


# ------------------------------------------------------------------ 7. WK_ParkBench
def park_bench():
    """Japanese riverfront/village wooden-slat and stone-pedestal park bench (Ref 5 & 8)."""
    k = Kit("WK_ParkBench", 207)
    L = 8.6
    # 2 sculpted concrete pedestals
    for sx in (-3.2, 3.2):
        k.box("StoneLight", (sx, 0.0, 0.78), (0.65, 2.1, 1.56), bevel=0.06)
        k.box("StoneBase",  (sx, 0.0, 0.12), (0.85, 2.35, 0.24), bevel=0.04)
        # Angled steel backrest stanchion
        k.push(T(sx, 0.72, 2.35) @ Rx(16))
        k.box("Rail", (0, 0, 0), (0.24, 0.22, 1.95))
        k.pop()
    # 4 slatted warm cedar seat planks
    for iy, sy in enumerate((-0.72, -0.24, 0.24, 0.72)):
        k.box("WoodWarm", (0, sy, 1.66), (L, 0.38, 0.18), bevel=0.03)
    # 3 slanted cedar backrest planks
    for iz in range(3):
        yy = 0.76 + iz * 0.16
        zz = 2.15 + iz * 0.52
        k.push(T(0, yy, zz) @ Rx(16))
        k.box("WoodWarm", (0, 0, 0), (L, 0.16, 0.38), bevel=0.03)
        k.pop()
    k.col((0, 0.1, 1.65), (L, 2.4, 3.3))
    return k


# ------------------------------------------------------------------ 8. WK_WardTower
def ward_tower():
    """Iconic 240-stud red-and-white Japanese steel lattice communications tower (Ref 2, 5, 6, 8, 9)."""
    k = Kit("WK_WardTower", 208)
    H_MAIN = 186.0   # top of upper observation deck
    H_SPIRE = 240.0  # tip of broadcast antenna

    def half_w(z):
        # Sweeping concave Eiffel / Tokyo Tower parabolic taper: 26 studs at ground -> 5.2 studs at H_MAIN
        t = max(0.0, min(1.0, z / H_MAIN))
        return 5.0 + 21.5 * ((1.0 - t) ** 2.15)

    # 4 heavy concrete anchor piers at base corners
    w0 = half_w(0)
    for sx in (-1, 1):
        for sy in (-1, 1):
            k.box("StoneBase", (sx * w0, sy * w0, 3.0), (6.5, 6.5, 6.0), bevel=0.2)
    # Central lower entrance pavilion beneath the arch
    k.box("StoneLight", (0, 0, 4.0), (26.0, 26.0, 8.0), bevel=0.2)
    k.box("DarkSlate",  (0, 0, 8.4), (27.0, 27.0, 0.8))

    # Build 12 structural truss tiers alternating iconic international-red and crisp white bands!
    z_levels = [0, 18, 36, 54, 72, 90, 108, 126, 144, 162, 174, 186]
    # Classic Tokyo-Tower 7-band color rhythm: Red, White, Red, White, Red, White, Red
    def band_color(z_mid):
        idx = int(z_mid / 28.0)
        return "TowerRed" if (idx % 2 == 0) else "TowerWhite"

    for i in range(len(z_levels) - 1):
        za, zb = z_levels[i], z_levels[i + 1]
        wa, wb = half_w(za), half_w(zb)
        g = band_color((za + zb) * 0.5)
        r_leg = max(0.55, 1.35 * (1.0 - za / (H_MAIN * 1.35)))
        r_br = max(0.32, r_leg * 0.52)

        corners_a = [(sx * wa, sy * wa, za) for sx in (-1, 1) for sy in (-1, 1)]
        corners_b = [(sx * wb, sy * wb, zb) for sx in (-1, 1) for sy in (-1, 1)]
        # 4 main corner legs
        for ca, cb in zip(corners_a, corners_b):
            k.cyl(g, ca, cb, r_leg, segs=6)

        # Horizontal perimeter girders + X-bracing on all 4 faces (leave bottom tier arched open!)
        faces = [
            ((-1, -1), ( 1, -1)),
            (( 1, -1), ( 1,  1)),
            (( 1,  1), (-1,  1)),
            ((-1,  1), (-1, -1)),
        ]
        for (ax, ay), (bx, by) in faces:
            pa0 = (ax * wa, ay * wa, za)
            pa1 = (bx * wa, by * wa, za)
            pb0 = (ax * wb, ay * wb, zb)
            pb1 = (bx * wb, by * wb, zb)
            # Top horizontal girder
            k.cyl(g, pb0, pb1, r_br * 1.15, segs=6)
            if i == 0:
                # Iconic graceful arch beam at base!
                pm = ((ax + bx) * 0.5 * ((wa + wb) * 0.5), (ay + by) * 0.5 * ((wa + wb) * 0.5), zb - 2.0)
                k.cyl(g, (ax * (wa * 0.85), ay * (wa * 0.85), za + 7.5), pm, r_br * 1.3, segs=6)
                k.cyl(g, (bx * (wa * 0.85), by * (wa * 0.85), za + 7.5), pm, r_br * 1.3, segs=6)
            else:
                # Crisp X-cross braces
                k.cyl(g, pa0, pb1, r_br, segs=5)
                k.cyl(g, pa1, pb0, r_br, segs=5)
                # Mid-tier crossbar on wide lower bays
                if i <= 4:
                    zm = (za + zb) * 0.5
                    wm = (wa + wb) * 0.5
                    k.cyl(g, (ax * wm, ay * wm, zm), (bx * wm, by * wm, zm), r_br * 0.85, segs=5)

    # Lower Main Observation Deck (at Z = 104..116, white + glowing amber glass band!)
    zd1 = 108.0
    wd1 = half_w(zd1) * 2.0 + 7.5
    k.box("TowerWhite", (0, 0, zd1 - 2.5), (wd1, wd1, 3.0), bevel=0.25)
    k.box("DeckGlass",  (0, 0, zd1 + 1.8), (wd1 - 0.8, wd1 - 0.8, 5.6))
    k.box("DeckLit",    (0, 0, zd1 + 1.8), (wd1 - 1.5, wd1 - 1.5, 3.6))
    k.box("TowerWhite", (0, 0, zd1 + 5.8), (wd1 + 1.0, wd1 + 1.0, 2.6), bevel=0.25)
    k.box("TowerRed",   (0, 0, zd1 + 7.5), (wd1 - 2.5, wd1 - 2.5, 1.4))

    # Upper Special Observation Deck (at Z = 172..184)
    zd2 = 177.0
    wd2 = half_w(zd2) * 2.0 + 5.5
    k.box("TowerWhite", (0, 0, zd2 - 1.5), (wd2, wd2, 2.4), bevel=0.2)
    k.box("DeckGlass",  (0, 0, zd2 + 2.0), (wd2 - 0.6, wd2 - 0.6, 4.6))
    k.box("DeckLit",    (0, 0, zd2 + 2.0), (wd2 - 1.2, wd2 - 1.2, 2.8))
    k.box("TowerWhite", (0, 0, zd2 + 5.2), (wd2 + 0.6, wd2 + 0.6, 2.2), bevel=0.2)

    # Tall tapered red-and-white broadcast spire + glowing red aviation warning beacon!
    k.cyl("TowerRed",   (0, 0, H_MAIN),      (0, 0, H_MAIN + 20), 2.2, segs=8, r2=1.4)
    k.cyl("TowerWhite", (0, 0, H_MAIN + 20), (0, 0, H_MAIN + 38), 1.4, segs=8, r2=0.8)
    k.cyl("TowerRed",   (0, 0, H_MAIN + 38), (0, 0, H_SPIRE - 2), 0.8, segs=8, r2=0.28)
    k.sphere("BeaconRed", (0, 0, H_SPIRE), 1.35, sub=2)

    # Base footprint colliders
    k.col((0, 0, 4.5), (27.0, 27.0, 9.0))
    for sx in (-1, 1):
        for sy in (-1, 1):
            k.col((sx * w0, sy * w0, 12.0), (8.0, 8.0, 24.0))
    return k


PIECES["WK_RyokanHall"]  = ryokan_hall
PIECES["WK_MachiyaShop"] = machiya_shop
PIECES["WK_MachiyaCafe"] = machiya_cafe
PIECES["WK_GardenHouse"] = garden_house
PIECES["WK_RedBridge"]   = red_bridge
PIECES["WK_AutumnMaple"] = autumn_maple
PIECES["WK_ParkBench"]   = park_bench
PIECES["WK_WardTower"]   = ward_tower

WK["PIECES"] = PIECES

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["all"]
    names = list(PIECES.keys()) if (not argv or argv[0] == "all") else argv
    s = WK["run"](names)
    print("INFILL_SUMMARY", json.dumps(s))
