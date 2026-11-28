# The Last Noobian - ward story + extraction pack (Nov 21 2026), headless Blender.
#   WK_FireStair   steel switchback fire stair, ground to the clinic roof (66 studs), ramp colliders,
#                  caged so nobody falls; the top bridges over the parapet onto the roof helipad
#   WK_Koban       Kamiyama koban: police box with the red lamp, sign and notice board
#   WK_Prefab      two-storey site office (stacked cabins, outside stair) for the tunnel works
#   WK_Sakura      cherry tree for the parks and the castle quarter
#   WK_Tent        JGSDF field tent (arched canvas) for the base camp
#   WK_GuardTower  base camp watchtower with a sandbagged platform and a searchlight
#   WK_FlareGun    orange signal pistol (hand prop + pickup)
#   WK_Radio       JGSDF field radio with handset (hand prop + pickup)
#   python3 ward_kit5.py -- all
import bpy, bmesh, math, json, os, sys, random
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
_src3 = open(os.path.join(HERE, "ward_kit3.py"), encoding="utf-8").read().rsplit('if __name__ == "__main__":', 1)[0]
G3 = {"__name__": "ward_kit3", "__file__": os.path.join(HERE, "ward_kit3.py")}
exec(compile(_src3, "ward_kit3.py", "exec"), G3)
WK = G3["WK"]
Kit, T, Rz, Rx, Ry = WK["Kit"], WK["T"], WK["Rz"], WK["Rx"], WK["Ry"]
window, door, ac_unit, parapet = WK["window"], WK["door"], WK["ac_unit"], WK["parapet"]
COLORS = WK["COLORS"]
COLORS.update({
    "Canvas": (0.36, 0.38, 0.27), "Blossom": (0.96, 0.72, 0.8), "Blossom2": (0.9, 0.6, 0.7), "Bark": (0.3, 0.2, 0.14),
    "Orange": (0.98, 0.36, 0.07), "Black": (0.07, 0.07, 0.07), "OD": (0.33, 0.37, 0.25), "Sandbag": (0.55, 0.48, 0.34),
    "White": (0.93, 0.93, 0.92), "Yellow": (0.94, 0.73, 0.1), "Metal": (0.38, 0.39, 0.4),
})
PIECES = {}


def rail_line(k, p0, p1, r=0.08, g="Rail"):
    k.cyl(g, p0, p1, r, segs=6)


# ------------------------------------------------------------------ fire stair
def fire_stair():
    k = Kit("WK_FireStair", 101)
    RUNS, H = 10, 6.6
    X0, X1 = -8.0, 8.0          # run extent
    LW = 4.6                    # lane width
    YI, YO = 2.5, -2.5          # inner (wall side) / outer lane centres
    TOP = RUNS * H              # 66
    k.box("Concrete", (0, 0, 0.2), (27.0, 11.0, 0.4))
    # structure: posts at the corners and the run ends
    for x in (-13.0, -8.0, 8.0, 13.0):
        for y in (-5.0, 5.0):
            k.box("Rail", (x, y, (TOP + 4.0) / 2), (0.45, 0.45, TOP + 4.0))
    ang = math.degrees(math.atan2(H, X1 - X0))
    ln = math.hypot(H, X1 - X0)
    for i in range(RUNS):
        z0 = i * H
        y = YI if i % 2 == 0 else YO
        dirx = 1 if i % 2 == 0 else -1
        cz = z0 + H / 2
        # ramp collider (walkable), stringers, treads
        k.push(T(0, y, cz) @ Ry(-ang * dirx))
        k.col((0, 0, -0.2), (ln + 0.3, LW, 0.4), ramp=True)
        for sy in (-LW / 2, LW / 2):
            k.box("Rail", (0, sy, -0.25), (ln, 0.2, 0.7))
        k.pop()
        n = 11
        for s in range(n):
            t0 = (s + 0.5) / n
            x = X0 + (X1 - X0) * t0 if dirx > 0 else X1 - (X1 - X0) * t0
            z = z0 + H * (s + 1) / n
            k.box("Grate", (x, y, z - 0.08), ((X1 - X0) / n + 0.1, LW - 0.3, 0.16))
            k.box("Nosing", (x - dirx * ((X1 - X0) / n / 2 - 0.08), y, z - 0.02), (0.16, LW - 0.3, 0.06))
        # handrail on the outer edge of the outer lane, and the middle rail between lanes
        ye = -5.0 + 0.2 if i % 2 == 1 else 0.0
        xs, xe = (X0, X1) if dirx > 0 else (X1, X0)
        rail_line(k, (xs, ye, z0 + 3.4), (xe, ye, z0 + H + 3.4), 0.08)
        rail_line(k, (xs, ye, z0 + 1.8), (xe, ye, z0 + H + 1.8), 0.05)
        # landing at the end of this run
        lx = 10.5 if dirx > 0 else -10.5
        zl = z0 + H
        k.box("Grate", (lx, 0, zl - 0.12), (5.0, 10.0, 0.24))
        k.box("Rail", (lx, 0, zl - 0.45), (5.0, 0.3, 0.5))
        k.col((lx, 0, zl - 0.2), (5.2, 10.2, 0.4))
        # landing rails
        sx = 13.0 if dirx > 0 else -13.0
        rail_line(k, (sx, -5, zl + 3.4), (sx, 5, zl + 3.4), 0.08)
        rail_line(k, (sx, -5, zl + 1.8), (sx, 5, zl + 1.8), 0.05)
    # outer mesh panels (perforated sheet) so the cage reads from the street
    for i in range(RUNS + 1):
        z = i * H
        k.box("Grate", (0, -5.05, z + 1.2), (26.0, 0.08, 1.0))
        for x in (-13.05, 13.05):
            k.box("Grate", (x, 0, z + 1.2), (0.08, 10.0, 1.0))
    # cage colliders: outside wall, the two ends (entrance gap at the bottom west end), top
    k.col((0, -5.3, (TOP + 4) / 2), (27.0, 0.4, TOP + 4))
    k.col((13.3, 0, (TOP + 4) / 2), (0.4, 11.0, TOP + 4))
    k.col((-13.3, 0, (TOP + 4 + 5.0) / 2 + 2.0), (0.4, 11.0, TOP + 4 - 9.0))
    # the bridge from the top landing over the parapet onto the roof (roof surface 63.6 = TOP - 2.4)
    k.push(T(-10.5, 8.0, TOP - 1.2) @ Rx(math.degrees(math.atan2(2.4, 6.0))))
    k.box("Grate", (0, 0, -0.1), (4.6, 6.5, 0.2))
    k.col((0, 0, -0.2), (4.8, 6.6, 0.4), ramp=True)
    for sx in (-2.3, 2.3):
        k.box("Rail", (sx, 0, 1.6), (0.12, 6.5, 0.12))
        k.box("Rail", (sx, 0, -0.3), (0.2, 6.5, 0.5))
    k.pop()
    k.box("Lamp", (-10.5, -4.6, TOP + 3.0), (0.8, 0.4, 0.4))
    k.anchor("light", (-10.5, -4.0, TOP + 2.6), (0.5, 0.5, 0.5))
    k.anchor("sign", (-13.4, -2.5, 4.0), (3.0, 2.2, 0.1))
    return k


# ------------------------------------------------------------------ koban
def koban():
    k = Kit("WK_Koban", 103)
    W, D, t, Hh = 10.0, 9.0, 0.6, 10.5
    k.box("Concrete", (0, 0, 0.3), (W + 0.6, D + 0.6, 0.6), bevel=0.05)
    k.box("Core", (0, 0.5, Hh / 2), (W - 2 * t - 0.4, D - 2 * t - 0.4, Hh - 1))
    k.push(WK["side"]('front', W, D))
    k.wall("Plaster", W, 0.6, Hh, t, [(-1.8, 1.8, 0.6, 8.0), (-4.4, -2.6, 3.0, 7.0), (2.6, 4.4, 3.0, 7.0)])
    door(k, -1.8, 1.8, 0.6, 8.0, t, kind="glass")
    window(k, -4.4, -2.6, 3.0, 7.0, t, style="lit", mull=0)
    window(k, 2.6, 4.4, 3.0, 7.0, t, style="lit", mull=0)
    k.box("SignBox", (0, -0.45, 9.0), (7.0, 0.5, 1.6))
    k.anchor("koban", (0, -0.75, 9.0), (6.6, 0.1, 1.4))
    k.box("Frame", (-3.5, -0.2, 4.4), (2.4, 0.2, 3.2))
    k.anchor("notice", (-3.5, -0.32, 4.4), (2.2, 0.1, 3.0))
    # the red lamp on its bracket
    k.box("Rail", (0, -0.8, 10.6), (0.2, 1.4, 0.2))
    k.sphere("RedLight", (0, -1.5, 10.2), 0.55, sub=2)
    k.anchor("lamp", (0, -1.6, 10.2), (0.4, 0.4, 0.4))
    k.pop()
    for s in ('left', 'right', 'back'):
        Ls = (D - 2 * t) if s != 'back' else W
        k.push(WK["side"](s, W, D))
        k.wall("Plaster", Ls, 0.6, Hh, t, [(-1.2, 1.2, 4.0, 7.0)])
        window(k, -1.2, 1.2, 4.0, 7.0, t, style="dark", mull=0, grille=True)
        if s == 'right':
            ac_unit(k, 2.6, -0.9, 0.6)
        k.pop()
    k.box("Concrete", (0, -0.5, Hh + 0.3), (W + 1.6, D + 2.4, 0.6), bevel=0.06)
    k.box("Trim", (0, -0.5, Hh + 0.7), (W + 1.7, D + 2.5, 0.2))
    k.box("Concrete", (0, -D / 2 - 1.5, 0.75), (W + 0.6, 3.0, 0.3))
    k.col((0, 0, (Hh + 1) / 2), (W, D, Hh + 1))
    return k


# ------------------------------------------------------------------ site office
def prefab():
    k = Kit("WK_Prefab", 105)
    W, D, Hh = 16.0, 6.4, 5.6
    for lv in range(2):
        z0 = 0.4 + lv * Hh
        k.box("Siding", (0, 0, z0 + Hh / 2), (W, D, Hh - 0.2), bevel=0.05)
        k.box("Core", (0, 0, z0 + Hh / 2), (W - 0.6, D - 0.6, Hh - 0.8))
        for x in (-5.0, 0.0, 5.0):
            k.push(T(x, -D / 2, z0) @ Rz(0))
            window(k, -1.4, 1.4, 1.6, 4.2, 0.1, mull=1, sill=False, style=("lit" if (lv + int(x)) % 2 == 0 else "dark"))
            k.pop()
        for x in range(-7, 8, 2):
            k.box("Siding", (x, -D / 2 - 0.05, z0 + 0.3), (0.12, 0.1, 0.5))
        k.box("Frame", (0, 0, z0 + Hh - 0.1), (W + 0.2, D + 0.2, 0.25))
    k.push(T(W / 2 - 1.5, -D / 2, 0.4))
    door(k, -1.0, 1.0, 0.0, 4.4, 0.1, kind="steel")
    k.pop()
    # outside stair to the upper cabin
    ang = math.degrees(math.atan2(Hh, 7.0))
    k.push(T(-W / 2 - 1.2, -0.5, 0.4 + Hh / 2) @ Rx(0) @ Rz(90) @ Ry(-ang))
    k.box("Grate", (0, 0, 0), (math.hypot(Hh, 7.0), 2.0, 0.15))
    k.pop()
    k.box("Grate", (-W / 2 - 1.2, -D / 2 + 1.0, 0.4 + Hh), (2.2, 2.4, 0.15))
    k.box("SignBox", (2.0, -D / 2 - 0.25, 0.4 + Hh * 2 - 1.0), (9.0, 0.3, 1.4))
    k.anchor("band", (2.0, -D / 2 - 0.42, 0.4 + Hh * 2 - 1.0), (8.6, 0.1, 1.2))
    k.col((0, 0, Hh + 0.4), (W, D, Hh * 2))
    return k


# ------------------------------------------------------------------ cherry tree
def sakura():
    k = Kit("WK_Sakura", 107)
    rnd = k.rnd
    k.cyl("Bark", (0, 0, 0), (0.3, 0.2, 6.0), 0.75, segs=10, r2=0.55)
    tips = []
    for i in range(6):
        a = math.radians(i * 60 + rnd.uniform(-18, 18))
        L = rnd.uniform(5.0, 7.5)
        p0 = Vector((0.3, 0.2, 5.4))
        p1 = p0 + Vector((math.cos(a) * L, math.sin(a) * L, rnd.uniform(2.0, 4.0)))
        k.cyl("Bark", p0, p1, 0.38, segs=8, r2=0.18)
        for j in range(2):
            b = a + math.radians(rnd.uniform(-40, 40))
            p2 = p1 + Vector((math.cos(b) * 2.6, math.sin(b) * 2.6, rnd.uniform(0.6, 1.8)))
            k.cyl("Bark", p1, p2, 0.17, segs=6, r2=0.08)
            tips.append(p2)
        tips.append(p1)
    for p in tips:
        g = "Blossom" if rnd.random() < 0.6 else "Blossom2"
        k.sphere(g, (p.x, p.y, p.z + 0.4), rnd.uniform(1.8, 2.6), sub=2, sz=0.72)
    k.sphere("Blossom", (0.3, 0.2, 10.2), 3.4, sub=2, sz=0.6)
    k.col((0.3, 0.2, 3.0), (1.4, 1.4, 6.0))
    return k


# ------------------------------------------------------------------ base camp
def tent():
    k = Kit("WK_Tent", 109)
    W, L, H = 9.0, 14.0, 5.6
    n = 12
    pts = []
    for i in range(n + 1):
        a = math.pi * i / n
        pts.append((math.cos(a) * W / 2, 0.4 + math.sin(a) * H))
    for i in range(n):
        (x0, z0), (x1, z1) = pts[i], pts[i + 1]
        ln = math.hypot(x1 - x0, z1 - z0)
        ang = math.degrees(math.atan2(z1 - z0, x1 - x0))
        k.push(T((x0 + x1) / 2, 0, (z0 + z1) / 2) @ Ry(-ang))
        k.box("Canvas", (0, 0, 0), (ln + 0.05, L, 0.12))
        k.pop()
    for y in (-L / 2, L / 2):
        k.prism("Canvas", [(x, z) for (x, z) in pts] + [(W / 2, 0.4)], 'y', y - 0.06, y + 0.06) if False else None
    # end walls (back closed, front with a rolled-up door)
    poly = [(x, z) for (x, z) in pts]
    tmp = bmesh.new()
    vs = [tmp.verts.new((x, L / 2, z)) for (x, z) in poly]
    tmp.faces.new(vs)
    k.merge("Canvas", tmp)
    tmp = bmesh.new()
    vs = [tmp.verts.new((x, -L / 2, z)) for (x, z) in reversed(poly) if abs(x) > 1.6 or z > 4.0]
    if len(vs) >= 3:
        tmp.faces.new(vs)
    k.merge("Canvas", tmp)
    k.cyl("Canvas", (-1.6, -L / 2 - 0.2, 4.2), (1.6, -L / 2 - 0.2, 4.2), 0.35, segs=10)
    for i in range(5):
        y = -L / 2 + i * L / 4
        for j in range(n):
            (x0, z0), (x1, z1) = pts[j], pts[j + 1]
            k.cyl("Rail", (x0, y, z0 - 0.1), (x1, y, z1 - 0.1), 0.06, segs=5)
    for sx in (-1, 1):
        for y in (-L / 2 - 1.2, L / 2 + 1.2):
            k.cyl("Rope", (sx * W / 2 * 0.8, y * 0.92, 3.6), (sx * (W / 2 + 2.0), y * 1.05, 0.1), 0.03, segs=4)
    k.box("Wood", (0, 0, 0.2), (W - 0.4, L - 0.4, 0.4))
    k.anchor("light", (0, 0, H - 0.6), (0.5, 0.5, 0.5))
    k.col((0, 0, (H + 0.4) / 2), (W, L, H + 0.4))
    return k


def guard_tower():
    k = Kit("WK_GuardTower", 111)
    P = 12.0
    for (sx, sy) in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        k.cyl("Metal", (sx * 2.6, sy * 2.6, 0), (sx * 2.1, sy * 2.1, P), 0.28, segs=8)
    for z in (3.0, 6.5, 10.0):
        for (a, b) in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
            k.cyl("Metal", (a[0] * 2.5, a[1] * 2.5, z), (b[0] * 2.5, b[1] * 2.5, z + 3.0), 0.1, segs=5)
    k.box("Wood", (0, 0, P), (7.0, 7.0, 0.4))
    for (x, y, sx, sy) in ((0, -3.3, 7.0, 0.6), (0, 3.3, 7.0, 0.6), (-3.3, 0, 0.6, 6.0), (3.3, 0, 0.6, 6.0)):
        for r in range(3):
            k.box("Sandbag", (x, y, P + 0.5 + r * 0.55), (sx, sy, 0.5), bevel=0.15, segs=2)
    for (sx, sy) in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        k.box("Metal", (sx * 3.2, sy * 3.2, P + 3.4), (0.2, 0.2, 6.4))
    k.box("Roof", (0, 0, P + 6.7), (8.0, 8.0, 0.3))
    for i in range(int(P / 0.9)):
        k.box("Metal", (0, 3.0, 0.6 + i * 0.9), (1.2, 0.08, 0.08))
    for x in (-0.6, 0.6):
        k.box("Metal", (x, 3.0, P / 2), (0.08, 0.08, P))
    k.cyl("Black", (2.4, -2.4, P + 2.6), (2.4, -3.1, P + 2.6), 0.55, segs=14)
    k.cyl("Lamp", (2.4, -3.12, P + 2.6), (2.4, -3.16, P + 2.6), 0.48, segs=14)
    k.anchor("searchlight", (2.4, -3.3, P + 2.6), (0.5, 0.5, 0.5))
    k.col((0, 0, P / 2), (5.4, 5.4, P))
    k.col((0, 0, P + 0.2), (7.0, 7.0, 0.4))
    return k


# ------------------------------------------------------------------ hand props
def flare_gun():
    k = Kit("WK_FlareGun", 113)
    # sized in studs for a Roblox hand: ~1.6 long; grip down, muzzle to -Y (front)
    k.cyl("Orange", (0, 0.35, 0.45), (0, -0.85, 0.45), 0.22, segs=16)
    k.cyl("Orange", (0, -0.85, 0.45), (0, -0.92, 0.45), 0.26, segs=16)
    k.cyl("Black", (0, -0.93, 0.45), (0, -0.95, 0.45), 0.16, segs=12)
    k.box("Orange", (0, 0.35, 0.3), (0.34, 0.45, 0.45), bevel=0.06)
    k.push(T(0, 0.5, -0.1) @ Rx(-18))
    k.box("Orange", (0, 0, 0), (0.3, 0.42, 0.85), bevel=0.08)
    k.box("Black", (0, 0.02, -0.05), (0.32, 0.3, 0.6))
    k.pop()
    k.box("Black", (0, 0.12, 0.05), (0.06, 0.32, 0.22))
    k.box("Black", (0, 0.55, 0.58), (0.12, 0.2, 0.12))
    k.anchor("muzzle", (0, -0.97, 0.45), (0.2, 0.2, 0.2))
    k.anchor("grip", (0, 0.5, -0.1), (0.2, 0.2, 0.2))
    return k


def radio():
    k = Kit("WK_Radio", 115)
    k.box("OD", (0, 0, 0.75), (1.6, 0.8, 1.5), bevel=0.06, segs=2)
    k.box("Black", (0, -0.42, 0.95), (1.2, 0.06, 0.8))
    for i, x in enumerate((-0.45, -0.15, 0.15, 0.45)):
        k.cyl("Black", (x, -0.44, 0.45), (x, -0.56, 0.45), 0.08, segs=10)
    k.box("Yellow", (0.45, -0.46, 1.25), (0.3, 0.04, 0.16))
    k.cyl("Black", (0.6, 0, 1.5), (0.6, 0, 4.6), 0.035, segs=6)
    k.box("Black", (0, 0, 0.05), (1.7, 0.85, 0.1))
    # the handset on its coiled cord
    k.box("Black", (-1.1, -0.2, 0.9), (0.22, 0.3, 1.0), bevel=0.06)
    k.cyl("Black", (-1.1, -0.2, 0.4), (-0.75, -0.2, 0.6), 0.04, segs=5)
    k.anchor("handset", (-1.1, -0.2, 0.9), (0.2, 0.2, 0.2))
    return k


PIECES.update({
    "WK_FireStair": fire_stair, "WK_Koban": koban, "WK_Prefab": prefab, "WK_Sakura": sakura,
    "WK_Tent": tent, "WK_GuardTower": guard_tower, "WK_FlareGun": flare_gun, "WK_Radio": radio,
})
WK["PIECES"].update(PIECES)

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["all"]
    names = list(PIECES.keys()) if (not argv or argv[0] == "all") else argv
    s = WK["run"](names)
    print("SUMMARY", json.dumps(s))
