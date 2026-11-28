# The Last Noobian - enterable buildings (Nov 21 2026), headless Blender. Alex: "add some interior
# and floors on some buildings for loots and interaction".
#   WK_Konbini     corner convenience store you can walk into: sliding doors, gondola shelves with
#                  stock, the fridge wall, the till, an ATM, a stock room at the back
#   WK_ZakkyoOpen  4-storey pencil building with every floor open: shop (1F), office (2F),
#                  mahjong parlour (3F), apartment (4F); an inside stairwell up to a roof hut and the
#                  roof. Colliders for walls, floors, stairs (ramps) and the big furniture.
# Anchors: "loot" (floor = n) where the layout puts a loot container, "light" for PointLights,
# plus the usual sign anchors (band, tenant, vsign, roofsign).
#   python3 ward_kit6.py -- all
import bpy, bmesh, math, json, os, sys, random
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
_src3 = open(os.path.join(HERE, "ward_kit3.py"), encoding="utf-8").read().rsplit('if __name__ == "__main__":', 1)[0]
G3 = {"__name__": "ward_kit3", "__file__": os.path.join(HERE, "ward_kit3.py")}
exec(compile(_src3, "ward_kit3.py", "exec"), G3)
WK = G3["WK"]
Kit, T, Rz, Rx, Ry = WK["Kit"], WK["T"], WK["Rz"], WK["Rx"], WK["Ry"]
window, door, ac_unit, band, parapet, water_tank, side, downpipe = (
    WK["window"], WK["door"], WK["ac_unit"], WK["band"], WK["parapet"], WK["water_tank"], WK["side"], WK["downpipe"])
COLORS = WK["COLORS"]
COLORS.update({
    "Paint": (0.84, 0.84, 0.81), "Red": (0.7, 0.08, 0.06), "White": (0.93, 0.93, 0.92), "Yellow": (0.94, 0.73, 0.1),
    "Orange": (0.98, 0.36, 0.07), "Black": (0.07, 0.07, 0.07), "Metal": (0.38, 0.39, 0.4), "Seat": (0.15, 0.15, 0.16),
    "Felt": (0.1, 0.35, 0.2), "Bedding": (0.75, 0.72, 0.65), "Tatami": (0.7, 0.66, 0.42), "Green": (0.2, 0.55, 0.3),
    "Blue": (0.15, 0.3, 0.6),
})
PIECES = {}
STOCK = ["Prize", "Yellow", "Orange", "White", "Red", "Green", "Blue", "Paper"]


def wall_col(k, cx, cy, cz, sx, sy, sz):
    k.col((cx, cy, cz), (sx, sy, sz))


def shelf(k, x, y, L, h=5.2, two_sided=True, rnd=None, axis='y'):
    """gondola shelf: L long along axis, 2.2 deep, stocked on both faces"""
    rnd = rnd or k.rnd
    if axis == 'y':
        k.box("Metal", (x, y, h / 2), (1.0, L, h))
        k.box("Metal", (x, y, 0.3), (2.4, L, 0.6))
        for lv in range(4):
            z = 0.8 + lv * 1.15
            k.box("Metal", (x, y, z), (2.4, L, 0.08))
            for s in ((-1, 1) if two_sided else (-1,)):
                n = int(L / 0.55)
                for i in range(n):
                    if rnd.random() < 0.82:
                        g = rnd.choice(STOCK)
                        hh = rnd.uniform(0.45, 0.9)
                        k.box(g, (x + s * rnd.uniform(0.75, 0.9), y - L / 2 + 0.3 + i * L / n, z + 0.04 + hh / 2), (0.34, 0.42, hh))
        k.col((x, y, h / 2), (2.4, L, h))
    else:
        k.push(T(x, y, 0) @ Rz(90))
        shelf(k, 0, 0, L, h, two_sided, rnd, 'y')
        k.pop()


def desk(k, x, y, yaw=0, col=True):
    k.push(T(x, y, 0) @ Rz(yaw))
    k.box("Wood", (0, 0, 2.5), (4.6, 2.4, 0.2))
    for sx in (-2.1, 2.1):
        k.box("Metal", (sx, 0, 1.2), (0.2, 2.2, 2.4))
    k.box("Black", (0.6, 0.4, 3.3), (1.8, 0.15, 1.2))
    k.box("Black", (0.6, 0.4, 2.65), (0.4, 0.4, 0.1))
    k.box("Paper", (-1.2, -0.2, 2.64), (1.0, 1.3, 0.06))
    k.box("Seat", (0, -1.9, 1.5), (1.6, 1.4, 0.3))
    k.box("Seat", (0, -2.5, 2.6), (1.6, 0.25, 2.0))
    k.cyl("Metal", (0, -1.9, 0.1), (0, -1.9, 1.4), 0.12, segs=6)
    k.pop()
    if col:
        k.col((x, y, 1.3), (4.6 if yaw % 180 == 0 else 2.4, 2.4 if yaw % 180 == 0 else 4.6, 2.6))


# ------------------------------------------------------------------ konbini
def konbini():
    k = Kit("WK_Konbini", 121)
    W, D, H, t = 24.0, 18.0, 11.0, 0.6
    k.box("Concrete", (0, 0, 0.3), (W + 0.6, D + 0.6, 0.6))
    k.box("Tile", (0, 0, 0.62), (W - 2 * t, D - 2 * t, 0.04))
    # front: glass storefront, sliding doors (open) on the left
    k.push(side('front', W, D))
    k.box("Frame", (0, 0.3, 0.9), (W, 0.6, 0.6))
    k.box("Frame", (0, 0.3, 9.0), (W, 0.6, 0.6))
    for x in (-11.7, -8.4, -4.6, -1.2, 2.4, 6.0, 9.0, 11.7):
        k.box("Frame", (x, 0.3, 4.95), (0.3, 0.6, 7.6))
    for (xa, xb) in ((-11.7, -8.4), (-4.6, -1.2), (-1.2, 2.4), (2.4, 6.0), (6.0, 9.0), (9.0, 11.7)):
        k.box("Glass", ((xa + xb) / 2, 0.3, 4.95), (xb - xa - 0.3, 0.05, 7.6))
    # the two sliding leaves, pushed apart (door open: gap x -8.4..-4.6)
    k.box("Frame", (-9.0, -0.15, 4.95), (1.4, 0.2, 7.8))
    k.box("Frame", (-4.0, -0.15, 4.95), (1.4, 0.2, 7.8))
    k.box("Concrete", (0, 0.3, 10.1), (W, 0.6, 1.8))
    k.box("SignBox", (0, -0.4, 10.1), (W - 0.6, 0.6, 1.6))
    k.anchor("band", (0, -0.75, 10.1), (W - 1.2, 0.1, 1.4))
    k.box("Concrete", (0, -1.2, 9.4), (W + 0.4, 2.4, 0.3))   # small canopy
    k.pop()
    wall_col(k, 3.7, -D / 2 + 0.3, 5.5, 16.6, 0.6, 9.0)           # front, right of the door
    wall_col(k, -10.2, -D / 2 + 0.3, 5.5, 3.6, 0.6, 9.0)           # front, left of the door
    wall_col(k, 0, -D / 2 + 0.3, 10.1, W, 0.6, 1.8)
    # side and back walls
    for s in ('left', 'right', 'back'):
        Ls = W if s == 'back' else D - 2 * t
        k.push(side(s, W, D))
        holes = [(-2.0, 2.0, 0.6, 8.6)] if s == 'back' else []
        k.wall("Plaster", Ls, 0.6, H, t, holes)
        if s == 'back':
            door(k, -2.0, 2.0, 0.6, 8.6, t, kind="steel")
        if s == 'right':
            ac_unit(k, 3.0, -0.9, 0.6)
            downpipe(k, -Ls / 2 + 0.8, H + 0.8)
        k.pop()
    wall_col(k, -W / 2 + 0.3, 0, H / 2, 0.6, D, H)
    wall_col(k, W / 2 - 0.3, 0, H / 2, 0.6, D, H)
    wall_col(k, -7.0, D / 2 - 0.3, H / 2, 10.0, 0.6, H)
    wall_col(k, 7.0, D / 2 - 0.3, H / 2, 10.0, 0.6, H)
    wall_col(k, 0, D / 2 - 0.3, 9.8, 4.0, 0.6, 2.4)
    # ceiling, lights, roof
    k.box("Ceiling", (0, 0, H - 0.6), (W - 1.2, D - 1.2, 0.2))
    for x in (-7.0, 0.0, 7.0):
        for y in (-4.0, 2.0):
            k.box("Lamp", (x, y, H - 0.75), (3.6, 0.6, 0.1))
        k.anchor("light", (x, -1.0, H - 1.2), (0.5, 0.5, 0.5))
    k.box("Concrete", (0, 0, H + 0.3), (W, D, 0.6))
    parapet(k, W, D, H + 0.6, 1.0, 0.4)
    ac_unit(k, 6.0, 4.0, H + 0.6)
    k.col((0, 0, H + 0.3), (W, D, 0.6))
    # inside: stock room partition at the back (y > 4), door gap at x 6..9
    k.box("Plaster", (-3.0, 4.3, H / 2), (W - 1.2 - 6.0 - 3.2, 0.3, H - 1.2))
    k.box("Plaster", (10.4, 4.3, H / 2), (2.0, 0.3, H - 1.2))
    k.box("Door", (7.5, 4.25, 4.2), (3.0, 0.2, 7.6))  # swing door left open (decor)
    wall_col(k, -3.0, 4.3, H / 2, W - 1.2 - 6.0 - 3.2, 0.3, H - 1.2)
    wall_col(k, 10.4, 4.3, H / 2, 2.0, 0.3, H - 1.2)
    # fridge wall on the left side (inside the shop)
    k.box("Metal", (-W / 2 + 1.5, -1.5, 4.0), (1.8, 10.0, 7.6))
    for i in range(5):
        y = -6.0 + i * 2.0
        k.box("Glass", (-W / 2 + 2.45, y + 0.5, 4.0), (0.05, 1.8, 6.6))
        k.box("Lit", (-W / 2 + 1.8, y + 0.5, 4.0), (0.05, 1.7, 6.4))
        for lv in range(4):
            for j in range(3):
                k.box(k.rnd.choice(STOCK), (-W / 2 + 2.0, y + j * 0.55, 1.4 + lv * 1.6), (0.4, 0.35, 0.8))
    k.col((-W / 2 + 1.5, -1.5, 4.0), (1.8, 10.0, 7.6))
    # gondolas
    for x in (-5.5, -0.5, 4.5):
        shelf(k, x, -1.6, 8.0)
    # till counter by the door (right of it), cigarette wall behind
    k.box("White", (-3.5, -6.2, 1.9), (6.0, 1.6, 3.8))
    k.box("Wood", (-3.5, -6.2, 3.85), (6.2, 1.8, 0.15))
    k.box("Black", (-4.8, -6.2, 4.4), (0.9, 0.7, 0.9))
    k.box("Yellow", (-2.0, -6.2, 4.0), (1.2, 0.8, 0.2))
    k.col((-3.5, -6.2, 1.95), (6.2, 1.8, 3.9))
    # magazine rack under the front windows, ATM, copier
    k.box("Metal", (4.0, -7.9, 1.6), (12.0, 0.8, 3.2))
    for i in range(20):
        k.box(k.rnd.choice(STOCK), (-1.6 + i * 0.58, -8.25, 2.6), (0.5, 0.06, 1.2))
    k.box("Metal", (10.5, -1.0, 3.2), (1.6, 1.4, 6.4))
    k.box("Screen", (10.5, -1.75, 4.2), (1.0, 0.05, 0.8))
    k.anchor("loot", (-3.5, -4.9, 0.6), (2.0, 1.0, 1.0), floor=1)        # behind the till
    # stock room: racks and boxes
    for y in (6.0, 8.0):
        k.box("Metal", (-6.0, y, 3.0), (10.0, 1.2, 6.0))
        for i in range(8):
            k.box("Boards", (-10.0 + i * 1.2, y, 2.0 + (i % 3) * 1.8), (1.0, 1.0, 1.0))
    k.col((-6.0, 7.0, 3.0), (10.0, 3.2, 6.0))
    k.anchor("loot", (6.0, 7.2, 0.6), (2.0, 1.0, 1.0), floor=1)          # stock room
    return k


# ------------------------------------------------------------------ enterable pencil building
def zakkyo_open():
    k = Kit("WK_ZakkyoOpen", 123)
    W, D, t = 16.0, 20.0, 0.8
    FL = [0.8, 12.8, 24.8, 36.8]      # floor surfaces
    ROOF = 48.8
    top = ROOF
    # stairwell (back right): lanes x 2.2..4.7 (up, front->back) and 4.7..7.2 (up, back->front)
    SX0, SX1, SXM = 2.2, 7.2, 4.7
    Y0, Y1 = -2.0, 6.6                # run extent; landings: front y -4.4..-2 (floor), back y 6.6..9.2 (mid)
    k.box("Concrete", (0, 0, 0.4), (W + 0.4, D + 0.4, 0.8))
    # floors with the stair hole (x 2.2..7.2, y -2..9.2)
    for i, z in enumerate(FL + [ROOF]):
        if i == 0:
            k.box("Tile", (0, 0, z + 0.02), (W - 2 * t, D - 2 * t, 0.04))
            k.col((0, 0, 0.4), (W, D, 0.8))
            continue
        th = 0.6
        # slab pieces around the hole
        parts = [((-W / 2 + t + SX0) / 2 + 0.0, 0, (SX0 - (-W / 2 + t)), D - 2 * t),
                 ((SX1 + W / 2 - t) / 2, 0, (W / 2 - t - SX1), D - 2 * t),
                 ((SX0 + SX1) / 2, (-D / 2 + t + Y0) / 2, SX1 - SX0, (Y0 - (-D / 2 + t)))]
        for (cx, cy, sx, sy) in parts:
            k.box("Concrete", (cx, cy, z - th / 2), (sx, sy, th))
            k.box("Ceiling", (cx, cy, z - th - 0.02), (sx, sy, 0.04))
            if i < len(FL):
                k.box("Tile" if i != 3 else "Tatami", (cx, cy, z + 0.02), (sx, sy, 0.04))
            k.col((cx, cy, z - th / 2), (sx, sy, th))
    # stairs between consecutive levels
    levels = FL + [ROOF]
    rise = 6.0
    ang = math.degrees(math.atan2(rise, Y1 - Y0))
    ln = math.hypot(rise, Y1 - Y0)
    for i in range(len(levels) - 1):
        z0 = levels[i]
        # flight A: lane x 2.2..4.7 up from front (y -2) to back (y 6.6)
        for (xa, xb, zs, up) in ((SX0, SXM, z0, 1), (SXM, SX1, z0 + rise, -1)):
            cx = (xa + xb) / 2
            k.push(T(cx, (Y0 + Y1) / 2, zs + rise / 2) @ Rx(ang * up))
            k.box("Concrete", (0, 0, -0.25), (xb - xa - 0.1, ln, 0.5))
            k.col((0, 0, -0.2), (xb - xa, ln + 0.2, 0.4), ramp=True)
            k.pop()
            n = 12
            for s in range(n):
                f = (s + 0.5) / n
                y = Y0 + (Y1 - Y0) * (f if up > 0 else 1 - f)
                zz = zs + rise * (s + 1) / n
                k.box("Tile", (cx, y, zz - 0.06), (xb - xa - 0.15, (Y1 - Y0) / n + 0.04, 0.12))
        # mid landing at the back
        zm = z0 + rise
        k.box("Concrete", ((SX0 + SX1) / 2, (Y1 + D / 2 - t) / 2, zm - 0.25), (SX1 - SX0, D / 2 - t - Y1, 0.5))
        k.col(((SX0 + SX1) / 2, (Y1 + D / 2 - t) / 2, zm - 0.25), (SX1 - SX0, D / 2 - t - Y1, 0.5))
        # handrail between the lanes
        k.push(T(SXM, (Y0 + Y1) / 2, z0 + rise / 2 + 3.2) @ Rx(ang))
        k.box("Rail", (0, 0, 0), (0.1, ln, 0.1))
        k.pop()
        k.box("Rail", (SXM, (Y0 + Y1) / 2, z0 + rise / 2 + 1.0), (0.15, Y1 - Y0, rise + 2.0))
    # stairwell side wall (inside, x = 2.0) with an opening at each floor's front landing
    for i, z in enumerate(FL):
        k.box("Plaster", (SX0 - 0.15, (Y0 + D / 2 - t) / 2 + 0.6, z + 5.6), (0.3, (D / 2 - t - Y0) - 1.2, 11.2))
        k.col((SX0 - 0.15, (Y0 + D / 2 - t) / 2 + 0.6, z + 5.6), (0.3, (D / 2 - t - Y0) - 1.2, 11.2))
    # ---- facades
    k.push(side('front', W, D))
    holes = [(-7.2, 1.0, 0.8, 11.0)] + [(-6.8, 6.8, z + 2.4, z + 9.6) for z in FL[1:]]
    k.wall("Tile", W, 0.8, top, t, holes)
    WK["shopfront"](k, -7.2, 1.0, 0.8, 11.0, t, door_w=3.4, shutter=3.0, lit=True)
    k.box("SignBox", (0, -0.45, 12.0), (15.4, 0.6, 1.6))
    k.anchor("band", (0, -0.8, 12.0), (15.0, 0.1, 1.4))
    for f, z in enumerate(FL[1:], start=1):
        window(k, -6.8, 6.8, z + 2.4, z + 9.6, t, mull=3, style=("broken" if f == 2 else "dark"))
        k.box("SignBox", (0, -0.35, z + 10.6), (14.0, 0.5, 1.2))
        k.anchor("tenant", (0, -0.65, z + 10.6), (13.6, 0.1, 1.0), floor=f)
        k.box("Trim", (0, -0.2, z - 0.3), (W + 0.3, 0.4, 0.5))
    for zb in (16, 28, 40):
        k.anchor("vsign", (-W / 2 + 0.9, 0, zb), (1, 1, 1))
    k.pop()
    # the shopfront is glass; you walk in through its door (x -4.8..-1.4 in Blender = the door gap)
    wall_col(k, 4.6, -D / 2 + 0.4, 5.9, 6.8, 0.8, 10.2)     # front, right of the shop
    wall_col(k, -7.6, -D / 2 + 0.4, 5.9, 0.8, 0.8, 10.2)
    wall_col(k, -6.0, -D / 2 + 0.4, 5.9, 2.4, 0.8, 10.2)    # glass left of the door
    wall_col(k, -0.2, -D / 2 + 0.4, 5.9, 2.4, 0.8, 10.2)    # glass right of the door
    wall_col(k, 0.0, -D / 2 + 0.4, 5.9, 2.0, 0.8, 10.2) if False else None
    wall_col(k, 0, -D / 2 + 0.4, (12.0 + top) / 2, W, 0.8, top - 12.0 + 1.0)
    for s in ('left', 'right', 'back'):
        Ls = W if s == 'back' else D - 2 * t
        k.push(side(s, W, D))
        if s == 'back':
            holes = [(-6.0, -2.0, z + 3.6, z + 8.6) for z in FL]
            k.wall("Concrete", Ls, 0.8, top, t, holes)
            for h in holes:
                window(k, h[0], h[1], h[2], h[3], t, mull=1, grille=True)
        elif s == 'right':
            holes = [(-Ls / 2 + 2.0, -Ls / 2 + 5.0, z + 4.0, z + 8.6) for z in FL]
            k.wall("Concrete", Ls, 0.8, top, t, holes)
            for h in holes:
                window(k, h[0], h[1], h[2], h[3], t, mull=0, glass="Panel")
            for z in FL[1:]:
                ac_unit(k, 3.0, -0.9, z + 0.6)
        else:
            k.wall("Concrete", Ls, 0.8, top, t, [])
            downpipe(k, -Ls / 2 + 1.0, top + 1.6)
        k.pop()
    wall_col(k, -W / 2 + 0.4, 0, top / 2, 0.8, D, top)
    wall_col(k, W / 2 - 0.4, 0, top / 2, 0.8, D, top)
    wall_col(k, 0, D / 2 - 0.4, top / 2, W, 0.8, top)
    # ---- roof: parapet, tank, the roof hut over the stairwell with its door
    k.box("Concrete", (0, 0, top + 0.02), (W - 2 * t, D - 2 * t, 0.04)) if False else None
    parapet(k, W, D, top, 1.8, 0.5)
    k.col((0, -D / 2 + 0.25, top + 0.9), (W, 0.5, 1.8))
    k.col((0, D / 2 - 0.25, top + 0.9), (W, 0.5, 1.8))
    k.col((-W / 2 + 0.25, 0, top + 0.9), (0.5, D, 1.8))
    k.col((W / 2 - 0.25, 0, top + 0.9), (0.5, D, 1.8))
    hx0, hx1, hy0, hy1 = SX0 - 0.6, W / 2 - t, Y0 - 2.6, D / 2 - t
    HH = 9.0
    for (cx, cy, sx, sy) in (((hx0 + hx1) / 2, hy1 - 0.2, hx1 - hx0, 0.4), (hx0 + 0.2, (hy0 + hy1) / 2, 0.4, hy1 - hy0)):
        k.box("Concrete", (cx, cy, top + HH / 2), (sx, sy, HH))
        k.col((cx, cy, top + HH / 2), (sx, sy, HH))
    # hut front with the door opening (x 2.2..4.7) toward the roof
    k.box("Concrete", ((4.7 + hx1) / 2, hy0 + 0.2, top + HH / 2), (hx1 - 4.7, 0.4, HH))
    k.col(((4.7 + hx1) / 2, hy0 + 0.2, top + HH / 2), (hx1 - 4.7, 0.4, HH))
    k.box("Concrete", ((hx0 + 4.7) / 2, hy0 + 0.2, top + HH - 0.8), (4.7 - hx0, 0.4, 1.6))
    k.box("Concrete", ((hx0 + hx1) / 2, (hy0 + hy1) / 2, top + HH + 0.3), (hx1 - hx0 + 0.4, hy1 - hy0 + 0.4, 0.6))
    k.col(((hx0 + hx1) / 2, (hy0 + hy1) / 2, top + HH + 0.3), (hx1 - hx0 + 0.4, hy1 - hy0 + 0.4, 0.6))
    k.box("Door", (3.0, hy0 - 0.3, top + 3.6), (0.15, 2.4, 7.0))   # door swung open
    water_tank(k, -4.0, 5.0, top)
    ac_unit(k, -5.0, -6.0, top)
    # ---- 1F shop: counter, shelves, the loot behind the counter
    z = FL[0]
    k.box("Wood", (-5.0, 3.0, z + 1.9), (4.2, 1.4, 3.8))
    k.box("Black", (-4.2, 3.0, z + 4.2), (0.8, 0.6, 0.8))
    k.col((-5.0, 3.0, z + 1.9), (4.2, 1.4, 3.8))
    shelf(k, -6.4, -3.6, 5.0, h=4.6, two_sided=False)
    shelf(k, -1.0, -2.0, 4.4, h=4.6)
    k.anchor("loot", (-5.0, 5.2, z), (2.0, 1.0, 1.0), floor=1)
    k.anchor("light", (-3.0, 0.0, FL[1] - 1.4), (0.5, 0.5, 0.5))
    # ---- 2F office
    z = FL[1]
    k.push(T(0, 0, z))
    desk(k, -4.6, -4.8, 0)
    desk(k, -4.6, 0.6, 0)
    desk(k, -0.6, -6.4, 0)
    for i in range(3):
        k.box("Metal", (-6.9, 5.0 + i * 1.5, 2.6), (1.4, 1.3, 5.2))
    k.box("White", (-1.0, 9.0, 5.0), (4.0, 0.15, 2.6))
    k.pop()
    k.col((-6.9, 6.5, z + 2.6), (1.4, 4.5, 5.2))
    k.anchor("loot", (-6.4, 3.0, z), (2.0, 1.0, 1.0), floor=2)
    k.anchor("light", (-3.0, 0.0, FL[2] - 1.4), (0.5, 0.5, 0.5))
    # ---- 3F mahjong parlour
    z = FL[2]
    for (x, y) in ((-4.4, -4.6), (-4.4, 2.4)):
        k.box("Wood", (x, y, z + 1.4), (3.4, 3.4, 2.8))
        k.box("Felt", (x, y, z + 2.84), (3.0, 3.0, 0.06))
        for (dx, dy) in ((0, -2.4), (0, 2.4), (-2.4, 0), (2.4, 0)):
            k.box("Seat", (x + dx, y + dy, z + 1.2), (1.4, 1.4, 0.3))
            k.box("Seat", (x + dx * 1.25, y + dy * 1.25, z + 2.2), (1.4 if dx == 0 else 0.2, 0.2 if dx == 0 else 1.4, 2.0))
        for i in range(12):
            k.box("White", (x - 1.2 + (i % 6) * 0.45, y - 1.0 + (i // 6) * 2.0, z + 3.0), (0.3, 0.2, 0.4))
        k.col((x, y, z + 1.4), (3.4, 3.4, 2.8))
    k.box("Metal", (-6.9, 7.5, z + 3.2), (1.4, 3.0, 6.4))   # drinks cooler
    k.box("Lit", (-6.15, 7.5, z + 3.4), (0.05, 2.6, 5.6))
    k.anchor("loot", (-1.0, 7.8, z), (2.0, 1.0, 1.0), floor=3)
    k.anchor("light", (-3.0, 0.0, FL[3] - 1.4), (0.5, 0.5, 0.5))
    # ---- 4F apartment
    z = FL[3]
    k.box("Bedding", (-4.8, 5.6, z + 0.3), (4.4, 6.4, 0.6))
    k.box("White", (-4.8, 8.2, z + 0.75), (3.0, 1.0, 0.5))
    k.box("Wood", (-3.0, -2.0, z + 1.1), (3.6, 3.6, 0.2))
    k.box("Cloth", (-3.0, -2.0, z + 0.6), (4.2, 4.2, 0.8))
    k.box("Black", (-6.9, -2.0, z + 2.2), (1.0, 3.6, 2.4))
    k.box("Screen", (-6.38, -2.0, z + 2.4), (0.05, 3.2, 1.9))
    k.box("White", (-0.8, -7.8, z + 1.8), (5.6, 1.6, 3.6))   # kitchen counter
    k.box("Metal", (-0.8, -7.8, z + 3.62), (5.6, 1.6, 0.06))
    k.box("White", (-6.6, -7.6, z + 3.2), (1.8, 1.8, 6.4))   # fridge
    k.col((-0.8, -7.8, z + 1.8), (5.6, 1.6, 3.6))
    k.col((-6.6, -7.6, z + 3.2), (1.8, 1.8, 6.4))
    k.anchor("loot", (-6.2, 1.8, z), (2.0, 1.0, 1.0), floor=4)
    k.anchor("light", (-3.0, 0.0, ROOF - 1.4), (0.5, 0.5, 0.5))
    k.anchor("roofsign", (0, -D / 2 + 1.5, top + 6.0), (12.0, 0.1, 4.0)) if False else None
    return k


PIECES.update({"WK_Konbini": konbini, "WK_ZakkyoOpen": zakkyo_open})
WK["PIECES"].update(PIECES)

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["all"]
    names = list(PIECES.keys()) if (not argv or argv[0] == "all") else argv
    s = WK["run"](names)
    print("SUMMARY", json.dumps(s))
