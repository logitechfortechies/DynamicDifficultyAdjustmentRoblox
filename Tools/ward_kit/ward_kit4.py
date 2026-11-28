# The Last Noobian - ward density pack (Nov 21 2026), headless Blender. Pieces that pack the
# downtown blocks like Tokyo / Osaka: pencil buildings, a mansion block, an office tower, a covered
# shotengai (segment + gate) and street wrecks.
#   WK_Zakkyo_A      8-storey pencil building (14 x 20): shop, tenant signs every floor, roof billboard
#   WK_Zakkyo_B      6-storey mixed building (16 x 18): fins, sign tower, balconies at the back
#   WK_Mansion       10-storey apartment block (40 x 22): balconies, laundry, open corridors at the back
#   WK_Office        12-storey office tower (30 x 28): curtain wall, canopy, rooftop mast + billboard
#   WK_Shotengai     24-stud covered-arcade segment (column lines 14.4 apart), banners, lamps, lanterns
#   WK_ShotengaiGate arcade entrance gate with a two-sided name sign
#   WK_Sedan         compact sedan / taxi body (paint tinted per placement)
#   python3 ward_kit4.py -- all      (or a list of piece names)
import bpy, bmesh, math, json, os, sys, random
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
_src3 = open(os.path.join(HERE, "ward_kit3.py"), encoding="utf-8").read().rsplit('if __name__ == "__main__":', 1)[0]
G3 = {"__name__": "ward_kit3", "__file__": os.path.join(HERE, "ward_kit3.py")}
exec(compile(_src3, "ward_kit3.py", "exec"), G3)
WK = G3["WK"]
Kit, T, Rz, Rx, Ry = WK["Kit"], WK["T"], WK["Rz"], WK["Rx"], WK["Ry"]
window, door, ac_unit, band, parapet, water_tank, side, core, downpipe = (
    WK["window"], WK["door"], WK["ac_unit"], WK["band"], WK["parapet"], WK["water_tank"], WK["side"], WK["core"], WK["downpipe"])
balcony, shopfront = WK["balcony"], WK["shopfront"]
COLORS = WK["COLORS"]
COLORS.update({
    "Paint": (0.84, 0.84, 0.81), "Tire": (0.06, 0.06, 0.06), "Chrome": (0.75, 0.75, 0.78), "Red": (0.7, 0.08, 0.06),
    "White": (0.93, 0.93, 0.92), "Seat": (0.15, 0.15, 0.16), "Sheet": (0.7, 0.78, 0.8), "Yellow": (0.94, 0.73, 0.1),
})

PIECES = {}


def roof_billboard(k, W, top, y, w, h, posts):
    bz = top + 3.0
    for x in posts:
        k.box("Rail", (x, y, (top + 0.6 + bz + h) / 2), (0.35, 0.35, bz + h - top - 0.6))
        k.push(T(x, y + 1.8, top + 3.4) @ Rx(-35)); k.box("Rail", (0, 0, 0), (0.2, 0.2, 5.4)); k.pop()
    k.box("SignBox", (0, y - 0.2, bz + h / 2), (w, 0.6, h), bevel=0.05)
    k.anchor("roofsign", (0, y - 0.6, bz + h / 2), (w - 0.6, 0.1, h - 0.6))
    k.box("Grate", (0, y - 0.9, bz - 0.4), (w, 1.4, 0.15))
    n = max(2, int(w / 4.5))
    for i in range(n):
        x = -w / 2 + 2.0 + (w - 4.0) * i / max(1, n - 1)
        k.cyl("Rail", (x, y - 0.6, bz - 0.3), (x, y - 2.0, bz - 0.9), 0.06, segs=6)
        k.box("Lamp", (x, y - 2.1, bz - 1.0), (0.7, 0.5, 0.3))


# ------------------------------------------------------------------ pencil building A
def zakkyo_a():
    k = Kit("WK_Zakkyo_A", 71)
    W, D, t = 14.0, 20.0, 0.8
    L = [0.0, 15.0] + [15.0 + 12.0 * i for i in range(1, 8)]
    top = L[-1]
    NF = 7
    k.box("Concrete", (0, 0, 0.4), (W + 0.4, D + 0.4, 0.8))
    core(k, W, D, t, 0.8, top - 0.2)
    k.push(side('front', W, D))
    holes = [(-6.0, 6.0, 0.8, 12.6)] + [(-5.4, 5.4, L[f] + 2.0, L[f] + 9.4) for f in range(1, NF + 1)]
    k.wall("Tile", W, 0.8, top, t, holes)
    shopfront(k, -6.0, 6.0, 0.8, 12.6, t, door_w=3.0, shutter=(3.6 if k.rnd.random() < 0.5 else None))
    k.box("SignBox", (0, -0.45, 13.9), (13.6, 0.6, 1.8))
    k.anchor("band", (0, -0.8, 13.9), (13.2, 0.1, 1.6))
    for f in range(1, NF + 1):
        z = L[f]
        window(k, -5.4, 5.4, z + 2.0, z + 9.4, t, mull=2)
        k.box("SignBox", (0, -0.35, z + 10.5), (12.4, 0.5, 1.4))
        k.anchor("tenant", (0, -0.65, z + 10.5), (12.0, 0.1, 1.2), floor=f)
        k.box("Trim", (0, -0.2, z + 0.4), (W + 0.3, 0.4, 0.5))
    for x in (-W / 2 + 0.35, W / 2 - 0.35):
        k.box("Trim", (x, -0.25, (L[1] + top) / 2), (0.7, 0.5, top - L[1]))
    for zb in range(18, 90, 13):
        k.anchor("vsign", (W / 2 - 0.9, 0, zb), (1, 1, 1))
    k.pop()
    for s in ('left', 'right'):
        k.push(side(s, W, D))
        Ls = D - 2 * t
        holes = [(Ls / 2 - 5.5, Ls / 2 - 2.5, L[f] + 4.0, L[f] + 8.6) for f in range(1, NF + 1)]
        k.wall("Concrete", Ls, 0.8, top, t, holes)
        for h in holes:
            window(k, h[0], h[1], h[2], h[3], t, mull=0, glass="Panel")
        if s == 'right':
            for f in range(1, NF + 1):
                if k.rnd.random() < 0.8:
                    ac_unit(k, -3.0, -0.9, L[f] + 0.8)
                    k.box("Rail", (-3.0, -0.6, L[f] + 0.7), (2.8, 1.2, 0.12))
            k.cyl("Pipe", (-6.0, -0.4, top), (-6.0, -0.4, 0.8), 0.25, segs=10)
            k.cyl("Pipe", (-6.7, -0.4, top), (-6.7, -0.4, 0.8), 0.12, segs=8)
        else:
            downpipe(k, -Ls / 2 + 1.0, top + 1.6)
        k.pop()
    k.push(side('back', W, D))
    holes = [(-4.0, 4.0, L[f] + 3.6, L[f] + 8.6) for f in range(1, NF + 1)]
    k.wall("Concrete", W, 0.8, top, t, holes + [(-2.0, 2.0, 0.8, 9.0)])
    for h in holes:
        window(k, h[0], h[1], h[2], h[3], t, mull=1)
    door(k, -2.0, 2.0, 0.8, 9.0, t, kind="steel")
    for f in range(1, NF + 1):
        z = L[f]
        k.box("Grate", (0, -1.4, z - 0.1), (10.0, 2.8, 0.2))
        k.cyl("Rail", (-5, -2.7, z + 3.4), (5, -2.7, z + 3.4), 0.07, segs=6)
        for x in (-5, -2.5, 0, 2.5, 5):
            k.box("Rail", (x, -2.7, z + 1.7), (0.08, 0.08, 3.4))
        if f < NF:
            for i in range(8):
                k.box("Rail", (4.2, -2.4, z + 1.5 * i + 0.6), (1.0, 0.08, 0.08))
            for x in (3.7, 4.7):
                k.box("Rail", (x, -2.4, z + 6.0), (0.08, 0.08, 12.0))
    k.pop()
    k.box("Concrete", (0, 0, top + 0.3), (W, D, 0.6))
    parapet(k, W, D, top + 0.6, 1.8, 0.5)
    k.box("Concrete", (-3.0, 5.0, top + 3.0), (6.0, 6.0, 4.8), bevel=0.06)
    k.box("Door", (-3.0, 1.95, top + 2.2), (2.2, 0.2, 2.8))
    water_tank(k, 3.5, 6.0, top + 0.6)
    roof_billboard(k, W, top, -5.6, 13.0, 7.2, (-5.6, 0.0, 5.6))
    k.col((0, 0, (top + 2.4) / 2), (W, D, top + 2.4))
    return k


# ------------------------------------------------------------------ mixed building B
def zakkyo_b():
    k = Kit("WK_Zakkyo_B", 73)
    W, D, t = 16.0, 18.0, 0.8
    L = [0.0, 14.0] + [14.0 + 11.0 * i for i in range(1, 6)]
    top = L[-1]
    NF = 5
    k.box("Concrete", (0, 0, 0.4), (W + 0.4, D + 0.4, 0.8))
    core(k, W, D, t, 0.8, top - 0.2)
    k.push(side('front', W, D))
    holes = [(-7.2, 7.2, 0.8, 11.6)] + [(-4.6, 7.0, L[f] + 1.6, L[f] + 8.8) for f in range(1, NF + 1)]
    k.wall("Tile", W, 0.8, top, t, holes)
    shopfront(k, -7.2, 7.2, 0.8, 11.6, t, door_w=3.4, shutter=4.0)
    k.box("SignBox", (0, -0.5, 12.8), (15.6, 0.7, 1.9))
    k.anchor("band", (0, -0.9, 12.8), (15.2, 0.1, 1.7))
    # awning over the shop
    k.push(T(0, -1.6, 11.7) @ Rx(16)); k.box("Cloth", (0, 0, 0), (15.0, 3.2, 0.15)); k.pop()
    for f in range(1, NF + 1):
        z = L[f]
        window(k, -4.6, 7.0, z + 1.6, z + 8.8, t, mull=3)
        k.box("Trim", (1.2, -0.7, z + 9.5), (13.0, 1.4, 0.35), bevel=0.04)  # sun fin
        k.box("SignBox", (2.6, -0.3, z + 0.8), (8.6, 0.45, 1.3))
        k.anchor("tenant", (2.6, -0.58, z + 0.8), (8.2, 0.1, 1.1), floor=f)
    # sign tower on the left column: a steel ladder frame carrying stacked vertical boxes
    for x in (-7.6, -5.2):
        k.box("Rail", (x, -1.7, (L[1] + top) / 2 + 1), (0.22, 0.22, top - L[1] + 2))
    n = 0
    z = L[1] + 1.0
    while z + 8.0 < top + 1.0:
        k.box("SignBox", (-6.4, -1.0, z + 4.0), (2.2, 0.7, 8.0), bevel=0.05)
        k.anchor("small", (-6.4, -1.4, z + 4.0), (1.9, 0.1, 7.6))
        for zz in (z + 0.2, z + 7.8):
            k.box("Rail", (-6.4, -1.4, zz), (2.6, 0.12, 0.12))
        z += 9.0
        n += 1
    k.pop()
    for s in ('left', 'right'):
        k.push(side(s, W, D))
        Ls = D - 2 * t
        k.wall("Concrete", Ls, 0.8, top, t, [])
        if s == 'left':
            for f in range(1, NF + 1):
                if k.rnd.random() < 0.85:
                    ac_unit(k, 2.0, -0.9, L[f] + 0.6)
                    k.box("Rail", (2.0, -0.6, L[f] + 0.5), (2.8, 1.2, 0.12))
            downpipe(k, -Ls / 2 + 1.0, top + 1.6)
        else:
            k.cyl("Pipe", (4.0, -0.4, top), (4.0, -0.4, 0.8), 0.3, segs=10)
            k.cyl("Pipe", (4.8, -0.35, top), (4.8, -0.35, 0.8), 0.14, segs=8)
            for z in range(4, int(top), 7):
                k.box("Pipe", (4.4, -0.2, z), (2.0, 0.4, 0.16))
        k.pop()
    k.push(side('back', W, D))
    holes = [(-6.6, -0.6, L[f] + 0.4, L[f] + 8.8) for f in range(1, NF + 1)] + \
            [(1.6, 6.0, L[f] + 3.6, L[f] + 8.2) for f in range(1, NF + 1)]
    k.wall("Concrete", W, 0.8, top, t, holes + [(-2.0, 2.0, 0.8, 9.0)])
    door(k, -2.0, 2.0, 0.8, 9.0, t, kind="steel")
    for f in range(1, NF + 1):
        z = L[f]
        window(k, -6.6, -0.6, z + 0.4, z + 8.8, t, mull=1, sill=False)
        window(k, 1.6, 6.0, z + 3.6, z + 8.2, t, mull=1, grille=True)
        balcony(k, -7.6, 0.4, z, 2.6, rail="bars", ac=True, laundry=True)
    k.pop()
    k.box("Concrete", (0, 0, top + 0.3), (W, D, 0.6))
    parapet(k, W, D, top + 0.6, 1.6, 0.5)
    water_tank(k, -4.0, 4.5, top + 0.6)
    k.box("Concrete", (4.5, 4.5, top + 2.8), (5.0, 5.0, 4.4), bevel=0.06)
    # lattice billboard on a tall frame
    roof_billboard(k, W, top + 4.0, -3.0, 15.0, 6.4, (-6.6, -2.2, 2.2, 6.6))
    for x in (-6.6, -2.2, 2.2, 6.6):
        k.box("Rail", (x, -3.0, top + 2.6), (0.3, 0.3, 4.0))
    for zz in (top + 2.0, top + 4.6):
        k.box("Rail", (0, -3.0, zz), (13.6, 0.18, 0.18))
    k.col((0, 0, (top + 2.2) / 2), (W, D, top + 2.2))
    k.col((0, -D / 2 - 1.0, 11.8), (W, 3.2, 1.2))
    return k


# ------------------------------------------------------------------ mansion block
def mansion():
    k = Kit("WK_Mansion", 75)
    W, D, t = 40.0, 22.0, 0.8
    NF = 9
    L = [0.0, 14.0] + [14.0 + 11.0 * i for i in range(1, NF + 1)]
    top = L[-1]
    bays = [-16.0, -8.0, 0.0, 8.0, 16.0]
    k.box("Concrete", (0, 0, 0.5), (W + 0.4, D + 0.4, 1.0), bevel=0.06)
    core(k, W, D, t, 1.0, top - 0.2)
    k.push(side('front', W, D))
    holes = [(-19.4, -4.6, 1.0, 11.0), (-3.2, 3.2, 1.0, 10.2), (4.6, 19.4, 1.0, 11.0)]
    for f in range(1, NF + 1):
        z = L[f]
        for c in bays:
            holes.append((c - 3.4, c + 1.4, z + 0.6, z + 8.6))
            holes.append((c + 2.0, c + 3.6, z + 4.0, z + 8.0))
    k.wall("Tile", W, 1.0, top, t, holes)
    shopfront(k, -19.4, -4.6, 1.0, 11.0, t, door_w=3.6, shutter=3.8)
    shopfront(k, 4.6, 19.4, 1.0, 11.0, t, door_w=3.6)
    for cx in (-12.0, 12.0):
        k.box("SignBox", (cx, -0.5, 12.3), (14.6, 0.7, 1.9))
        k.anchor("band", (cx, -0.9, 12.3), (14.2, 0.1, 1.7))
    door(k, -3.2, 3.2, 1.0, 10.2, t, kind="glass")
    k.box("Concrete", (0, -2.4, 10.9), (9.0, 4.8, 0.5), bevel=0.06)
    for x in (-3.8, 3.8):
        k.box("Rail", (x, -4.5, 5.9), (0.3, 0.3, 9.8))
    k.box("Lamp", (0, -2.4, 10.6), (2.0, 0.8, 0.12))
    k.box("Trim", (5.2 - 9.0, -0.1, 7.6), (3.0, 0.15, 1.3))
    k.anchor("label", (5.2 - 9.0, -0.2, 7.6), (2.8, 0.1, 1.1))
    for f in range(1, NF + 1):
        z = L[f]
        for c in bays:
            window(k, c - 3.4, c + 1.4, z + 0.6, z + 8.6, t, mull=1, sill=False)
            window(k, c + 2.0, c + 3.6, z + 4.0, z + 8.0, t, mull=0, glass="Panel")
            balcony(k, c - 4.0, c + 4.0, z, 3.0, rail="panel", ac=(k.rnd.random() < 0.45), laundry=(k.rnd.random() < 0.5))
    k.pop()
    k.push(side('back', W, D))
    holes = []
    for f in range(1, NF + 1):
        z = L[f]
        for c in bays:
            holes.append((c - 1.6, c + 1.6, z, z + 8.4))
            holes.append((c + 2.4, c + 4.2, z + 4.4, z + 7.6))
    holes.append((-2.0, 2.0, 1.0, 9.0))
    k.wall("Concrete", W, 1.0, top, t, holes)
    door(k, -2.0, 2.0, 1.0, 9.0, t, kind="steel")
    for f in range(1, NF + 1):
        z = L[f]
        for c in bays:
            door(k, c - 1.6, c + 1.6, z, z + 8.4, t, kind=("steel" if f % 2 else "wood"))
            window(k, c + 2.4, c + 4.2, z + 4.4, z + 7.6, t, mull=0, glass="Panel")
        k.box("Concrete", (0, -1.3, z - 0.3), (W, 2.6, 0.6))
        k.box("Concrete", (0, -2.45, z + 1.3), (W, 0.3, 2.6))
        k.cyl("Rail", (-W / 2, -2.45, z + 3.1), (W / 2, -2.45, z + 3.1), 0.08, segs=6)
        for x in (-W / 2 + 0.4, -W / 4, 0.0, W / 4, W / 2 - 0.4):
            k.box("Rail", (x, -2.45, z + 2.85), (0.1, 0.1, 0.5))
        k.box("Lamp", (-10.0, -0.8, z + 10.2), (0.8, 0.8, 0.15))
        k.box("Lamp", (10.0, -0.8, z + 10.2), (0.8, 0.8, 0.15))
    k.pop()
    for s in ('left', 'right'):
        k.push(side(s, W, D))
        Ls = D - 2 * t
        holes = [(-1.4, 1.4, L[f] + 4.4, L[f] + 8.0) for f in range(1, NF + 1)]
        k.wall("Tile", Ls, 1.0, top, t, holes)
        for h in holes:
            window(k, h[0], h[1], h[2], h[3], t, mull=0, glass="Panel", style="dark")
        downpipe(k, Ls / 2 - 0.9, top + 1.6)
        k.pop()
    for z in L[1:-1]:
        band(k, W, D, z + 0.2, 0.4, 0.12)
    k.box("Concrete", (0, 0, top + 0.3), (W, D, 0.6))
    parapet(k, W, D, top + 0.6, 2.0, 0.5)
    k.box("Concrete", (-10.0, 4.0, top + 3.6), (8.0, 7.0, 6.0), bevel=0.06)
    k.box("Door", (-10.0, 0.45, top + 2.3), (2.4, 0.2, 2.8))
    water_tank(k, 9.0, 5.0, top + 0.6)
    water_tank(k, 15.0, 5.0, top + 0.6)
    roof_billboard(k, W, top, -6.5, 26.0, 6.6, (-12.0, -4.0, 4.0, 12.0))
    k.cyl("Rail", (2.0, 7.0, top + 0.6), (2.0, 7.0, top + 9.0), 0.1, segs=8)
    k.col((0, 0, (top + 2.6) / 2), (W, D, top + 2.6))
    k.col((0, -D / 2 - 1.5, (L[1] + top) / 2), (W, 3.0, top - L[1]))
    k.col((0, D / 2 + 1.3, (L[1] + top) / 2), (W, 2.6, top - L[1]))
    return k


# ------------------------------------------------------------------ office tower
def office():
    k = Kit("WK_Office", 77)
    W, D, t = 30.0, 28.0, 0.8
    NF = 11
    L = [0.0, 16.0] + [16.0 + 11.0 * i for i in range(1, NF + 1)]
    top = L[-1]
    k.box("Concrete", (0, 0, 0.5), (W + 1.0, D + 1.0, 1.0), bevel=0.06)
    core(k, W, D, t, 1.0, top - 0.2, inset=2.2)
    for (sx, sy) in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        k.box("Concrete", (sx * (W / 2 - 0.7), sy * (D / 2 - 0.7), (top + 1.0) / 2), (1.6, 1.6, top - 1.0))
    for s in ('front', 'back', 'left', 'right'):
        Ls = W if s in ('front', 'back') else D
        k.push(side(s, W, D))
        inner = Ls - 3.0
        # lobby glass
        k.box("Glass", (0, 0.4, 8.0), (inner, 0.08, 14.0))
        n = int(inner / 3.4)
        for i in range(n + 1):
            k.box("Frame", (-inner / 2 + inner * i / n, 0.2, 8.0), (0.25, 0.4, 14.0))
        k.box("Concrete", (0, 0.2, 15.4), (inner, 1.0, 1.4))
        # curtain wall
        for f in range(1, NF + 1):
            z = L[f]
            k.box("Trim", (0, 0.0, z + 1.2), (inner, 0.6, 2.4))
            k.box("Glass", (0, 0.5, z + 2.4 + (11.0 - 2.4) / 2), (inner, 0.08, 11.0 - 2.4))
            nb = int(inner / 6.0)
            for b in range(nb):
                if k.rnd.random() < 0.3:
                    x = -inner / 2 + 3.0 + b * 6.0
                    k.box("Lit", (x, 1.6, z + 6.6), (5.4, 0.1, 7.0))
        m = int(inner / 3.0)
        for i in range(m + 1):
            k.box("Frame", (-inner / 2 + inner * i / m, -0.15, (L[1] + top) / 2), (0.22, 0.4, top - L[1]))
        if s == 'front':
            door(k, -3.0, 3.0, 1.0, 10.0, 0.6, kind="glass")
            k.box("Concrete", (0, -2.6, 11.6), (16.0, 5.2, 0.7), bevel=0.08)
            for x in (-7.2, 7.2):
                k.box("Rail", (x, -4.8, 6.3), (0.4, 0.4, 10.6))
            for x in (-5.0, 0.0, 5.0):
                k.box("Lamp", (x, -2.6, 11.2), (1.6, 1.6, 0.12))
            k.box("SignBox", (0, -0.6, 13.6), (16.0, 0.8, 2.2))
            k.anchor("band", (0, -1.05, 13.6), (15.6, 0.1, 2.0))
        k.pop()
    k.box("Concrete", (0, 0, top + 0.4), (W, D, 0.8))
    parapet(k, W, D, top + 0.8, 2.2, 0.6, g="Concrete")
    k.box("Concrete", (0, 5.0, top + 5.2), (16.0, 12.0, 8.8), bevel=0.08)
    for x in (-5.0, 0.0, 5.0):
        k.box("Pipe", (x, 5.0, top + 9.9), (3.2, 3.2, 0.6))
    k.cyl("Rail", (9.0, 8.0, top + 0.8), (9.0, 8.0, top + 30.0), 0.32, segs=10, r2=0.12)
    for zz in (top + 8.0, top + 16.0, top + 23.0):
        k.cyl("Rail", (7.6, 8.0, zz), (10.4, 8.0, zz), 0.06, segs=6)
    k.sphere("RedLight", (9.0, 8.0, top + 30.3), 0.45, sub=2)
    roof_billboard(k, W, top + 0.4, -7.5, 24.0, 7.6, (-10.0, -3.4, 3.4, 10.0))
    k.col((0, 0, (top + 3.0) / 2), (W, D, top + 3.0))
    k.col((0, -D / 2 - 2.6, 11.6), (16.0, 5.2, 0.7))
    return k


# ------------------------------------------------------------------ shotengai (covered arcade)
SPAN, SEG, HGT, RISE = 14.4, 24.0, 22.0, 4.0


def _arc(hs, n=10):
    xs = [-hs - 0.6 + (2 * hs + 1.2) * i / n for i in range(n + 1)]
    return [(x, HGT + RISE * (1 - (x / (hs + 0.6)) ** 2)) for x in xs]


def _seg(k, a, b, y, g, thick, wide):
    (x0, z0), (x1, z1) = a, b
    ln = math.hypot(x1 - x0, z1 - z0)
    ang = math.degrees(math.atan2(z1 - z0, x1 - x0))
    k.push(T((x0 + x1) / 2, y, (z0 + z1) / 2) @ Ry(-ang))
    k.box(g, (0, 0, 0), (ln + 0.05, wide, thick))
    k.pop()


def shotengai():
    k = Kit("WK_Shotengai", 81)
    hs, L = SPAN / 2, SEG
    arc = _arc(hs)
    zarc = lambda x: HGT + RISE * (1 - (x / (hs + 0.6)) ** 2)
    for sx in (-1, 1):
        x = sx * hs
        k.box("Concrete", (x, -L / 2, 0.15), (1.4, 1.4, 0.3))
        k.cyl("Rail", (x, -L / 2, 0.3), (x, -L / 2, HGT), 0.32, segs=12)
        k.box("Rail", (x, 0, HGT - 0.2), (0.45, L, 0.6))
        for yy in (-L / 2 + 1.6, -L / 2 - 1.6):
            k.push(T(x, (yy + (-L / 2)) / 2, HGT - 1.4) @ Rx(45 if yy > -L / 2 else -45))
            k.box("Rail", (0, 0, 0), (0.2, 0.2, 3.6))
            k.pop()
        k.col((x, -L / 2, HGT / 2), (0.8, 0.8, HGT))
    for yr in (-L / 2, -L / 2 + 6.0, 0.0, 6.0):
        for i in range(len(arc) - 1):
            _seg(k, arc[i], arc[i + 1], yr, "Rail", 0.35, 0.3)
    for i in range(len(arc) - 1):
        a, b = arc[i], arc[i + 1]
        _seg(k, (a[0], a[1] + 0.25), (b[0], b[1] + 0.25), 0.0, "Sheet", 0.1, L)
    for (x, z) in arc:
        k.box("Rail", (x, 0, z + 0.05), (0.18, L, 0.18))
    for yy in (-L / 4, L / 4):
        for sx in (-1, 1):
            x = sx * (hs - 2.6)
            zt = zarc(x)
            k.box("Rail", (x, yy, zt - 0.4), (3.0, 0.1, 0.1))
            for xx in (x - 1.3, x + 1.3):
                k.box("Rail", (xx, yy, zt - 0.9), (0.05, 0.05, 1.0))
            k.box("SignBox", (x, yy, zt - 4.2), (2.6, 0.12, 6.0))
            k.anchor("banner", (x, yy - 0.1, zt - 4.2), (2.4, 0.1, 5.8))
        k.cyl("Rail", (0, yy, zarc(0)), (0, yy, HGT - 1.5), 0.04, segs=6)
        k.cyl("Lamp", (0, yy, HGT - 1.5), (0, yy, HGT - 2.4), 0.6, segs=14, r2=0.35)
        k.anchor("light", (0, yy, HGT - 2.6), (0.5, 0.5, 0.5))
    k.cyl("Rail", (-hs, 0, HGT - 0.5), (hs, 0, HGT - 0.5), 0.03, segs=4)
    for i in range(9):
        x = -hs + 1.2 + (SPAN - 2.4) * i / 8
        z = HGT - 0.9 - 0.8 * (1 - (x / hs) ** 2)
        k.cyl("Rail", (x, 0, HGT - 0.5 - 0.3 * (1 - (x / hs) ** 2)), (x, 0, z + 0.55), 0.02, segs=4)
        k.sphere("Lantern", (x, 0, z), 0.45, sub=2, sz=1.3)
    return k


def shotengai_gate():
    k = Kit("WK_ShotengaiGate", 83)
    hs = SPAN / 2
    H = HGT
    for sx in (-1, 1):
        x = sx * (hs + 0.8)
        k.box("Concrete", (x, 0, 0.4), (2.8, 2.8, 0.8), bevel=0.06)
        k.box("Rail", (x, 0, (H + 7.4) / 2 + 0.4), (1.6, 1.6, H + 7.4 - 0.8))
        k.box("Trim", (x, 0, 3.0), (1.9, 1.9, 4.4), bevel=0.05)
        k.box("Nosing", (x, 0, H + 7.9), (1.9, 1.9, 0.4))
        k.sphere("Nosing", (x, 0, H + 8.6), 0.7, sub=2)
        k.col((x, 0, (H + 8.0) / 2), (1.9, 1.9, H + 8.0))
    k.box("Rail", (0, 0, H + 0.4), (SPAN + 3.4, 1.4, 1.0))
    k.box("SignBox", (0, 0, H + 4.2), (SPAN + 1.6, 1.2, 6.2), bevel=0.08)
    k.anchor("gatesign", (0, -0.65, H + 4.2), (SPAN + 1.0, 0.1, 5.6))
    k.push(Rz(180))
    k.anchor("gatesign", (0, -0.65, H + 4.2), (SPAN + 1.0, 0.1, 5.6))
    k.pop()
    k.box("Roof", (0, 0, H + 7.6), (SPAN + 4.4, 2.8, 0.5), bevel=0.08)
    for sy in (-1, 1):
        for i in range(14):
            x = -SPAN / 2 + 0.6 + (SPAN - 1.2) * i / 13
            k.box("Lamp", (x, sy * 0.72, H + 1.1), (0.4, 0.1, 0.4))
    k.cyl("Rail", (-hs, -0.9, H - 0.3), (hs, -0.9, H - 0.3), 0.03, segs=4)
    for i in range(9):
        x = -hs + 1.2 + (SPAN - 2.4) * i / 8
        z = H - 1.0 - 0.9 * (1 - (x / hs) ** 2)
        k.sphere("Lantern", (x, -0.9, z), 0.5, sub=2, sz=1.3)
    k.anchor("light", (0, -1.8, H - 1.0), (0.5, 0.5, 0.5))
    return k


# ------------------------------------------------------------------ sedan
def sedan():
    k = Kit("WK_Sedan", 91)
    hw = 3.1
    body = [(-7.25, 2.2), (-7.1, 0.95), (7.1, 0.95), (7.25, 2.2), (6.95, 3.05), (5.1, 3.2), (-3.3, 3.2), (-6.95, 2.95)]
    k.prism("Paint", body, 'x', -hw, hw)
    cabin = [(-3.3, 3.2), (5.1, 3.2), (3.3, 4.7), (-1.5, 4.7)]
    k.prism("Glass", cabin, 'x', -hw + 0.4, hw - 0.4)
    k.prism("Paint", [(-1.55, 4.62), (3.35, 4.62), (3.2, 4.85), (-1.4, 4.85)], 'x', -hw + 0.32, hw - 0.32)
    for sx in (-1, 1):
        x = sx * (hw - 0.36)
        k.prism("Paint", [(-3.35, 3.15), (-3.0, 3.15), (-1.3, 4.65), (-1.6, 4.65)], 'x', x - 0.09, x + 0.09)
        k.prism("Paint", [(4.75, 3.15), (5.15, 3.15), (3.4, 4.65), (3.1, 4.65)], 'x', x - 0.09, x + 0.09)
        k.box("Paint", (x, 1.0, 3.95), (0.18, 0.5, 1.5))
        k.box("Paint", (sx * (hw + 0.25), -2.9, 3.45), (0.5, 0.35, 0.4), bevel=0.06)
        for y in (-1.7, 1.15, 3.9):
            k.box("Core", (sx * (hw + 0.004), y, 2.05), (0.02, 0.06, 2.2))
        for y in (-0.6, 2.2):
            k.box("Chrome", (sx * (hw + 0.03), y, 2.75), (0.06, 0.5, 0.12))
        k.box("Rubber", (sx * (hw + 0.02), 0.0, 1.35), (0.08, 9.0, 0.3))
        for sy in (-1, 1):
            y = -4.55 if sy < 0 else 4.45
            k.cyl("Tire", (sx * 2.35, y, 1.25), (sx * 3.2, y, 1.25), 1.25, segs=22)
            k.cyl("Chrome", (sx * 3.18, y, 1.25), (sx * 3.27, y, 1.25), 0.72, segs=16)
            k.cyl("ACDark", (sx * 3.24, y, 1.25), (sx * 3.3, y, 1.25), 0.25, segs=10)
    for sy, g in ((-1, "Lamp"), (1, "Red")):
        y = sy * 7.12
        for sx in (-1, 1):
            k.box(g, (sx * 2.25, y, 2.5), (1.3, 0.22, 0.55), bevel=0.06)
        k.box("Rubber", (0, sy * 7.25, 1.45), (6.0, 0.5, 0.8), bevel=0.15)
        k.box("White", (0, sy * 7.5, 1.6), (1.5, 0.08, 0.55))
    k.box("ACDark", (0, -7.15, 2.4), (2.4, 0.15, 0.6))
    k.box("Seat", (0, -0.4, 3.4), (5.0, 1.2, 1.2))
    k.box("Seat", (0, 2.6, 3.4), (5.0, 1.2, 1.2))
    k.col((0, 0, 2.1), (6.2, 14.4, 2.3))
    k.col((0, 1.0, 3.95), (5.4, 7.0, 1.5))
    return k


PIECES.update({
    "WK_Zakkyo_A": zakkyo_a, "WK_Zakkyo_B": zakkyo_b, "WK_Mansion": mansion, "WK_Office": office,
    "WK_Shotengai": shotengai, "WK_ShotengaiGate": shotengai_gate, "WK_Sedan": sedan,
})
WK["PIECES"].update(PIECES)

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["all"]
    names = list(PIECES.keys()) if (not argv or argv[0] == "all") else argv
    s = WK["run"](names)
    print("SUMMARY", json.dumps(s))
