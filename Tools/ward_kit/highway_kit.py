# highway_kit.py - big roadside buildings for Tokyo Death Highway (Dec 22 2026)
#   blender -b --factory-startup -P highway_kit.py -- all | HK_ServiceArea HK_GasStation ...
# Alex: "large enough to enter and loot and combat inside", real meshes, real textures, no glow.
# Every building: doors 8+ wide and 10+ high, ceilings 13+, at least three ways in or out, cover inside, open sight lines.
# anchors: loot (tpl), spawn, npc (who), svc, light, sign -> read by ServerStorage.HighwayKit in Studio.
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
_s = open(os.path.join(HERE, "highway_lib.py"), encoding="utf-8").read()
exec(compile(_s, "highway_lib.py", "exec"), globals())
PIECES = {}


def loot(k, x, y, tpl, yaw=0, z=0.1):
    k.push(T(x, y, z) @ Rz(yaw)); k.anchor("loot", (0, 0, 0), tpl=tpl); k.pop()


def spawn(k, x, y, z=0.1): k.anchor("spawn", (x, y, z))
def npc(k, x, y, who, yaw=0, z=0.1):
    k.push(T(x, y, z) @ Rz(yaw)); k.anchor("npc", (0, 0, 0), who=who); k.pop()


def lights_grid(xs, ys, on):
    out = []
    for i, x in enumerate(xs):
        for j, y in enumerate(ys): out.append((x, y, (i * 7 + j * 3) % on == 0))
    return out


def roller(k, xa, xb, za, zb, t=1.0, drop=0.0, g="Shutter"):
    """roller shutter: rails, box, slats down by `drop` (0..1 of the height)"""
    cx, w, h = (xa + xb) / 2, xb - xa, zb - za
    for x in (xa + 0.2, xb - 0.2): k.box("Steel", (x, t / 2, (za + zb) / 2), (0.4, t + 0.5, h), bevel=0.04)
    k.box("Steel", (cx, -0.3, zb + 0.7), (w + 0.8, 1.8, 1.5), bevel=0.1)
    if drop > 0:
        z = zb - h * drop
        n = int(h * drop / 0.5)
        for i in range(n): k.box(g, (cx, t / 2, z + 0.25 + i * 0.5), (w - 0.7, 0.18, 0.46), bevel=0.05)
        k.box("Steel", (cx, t / 2, z), (w - 0.6, 0.36, 0.3), bevel=0.04)
        k.col((cx, t / 2, (z + zb) / 2), (w, 0.6, zb - z))


# ================================================================== 1. service area: food hall + shop
def service_area():
    k = Kit("HK_ServiceArea", 11)
    W, D, H, t = 100.0, 50.0, 17.0, 1.0
    floor(k, W, D)
    k.push(side('front', W, D))
    doors = [(-28, -16, 0.1, 11.5), (16, 28, 0.1, 11.5)]
    wins = [(-46, -31, 1.4, 11.5), (-13, 13, 1.4, 11.5), (31, 46, 1.4, 11.5)]
    wall(k, "Tile", W, 0, H, t, doors, wins)
    for d in doors:
        doorframe(k, d[0], d[1], d[2], d[3], t)
        for s, x in ((1, d[0] + 0.5), (-1, d[1] - 0.5)): # sliding leaves pushed open
            k.box("Frame", (x + s * 0.9, 0.9, 5.6), (1.8, 0.2, 10.8), bevel=0.04)
            k.box("Glass", (x + s * 0.9, 0.9, 5.6), (1.4, 0.08, 10.0))
    for w, n in zip(wins, (3, 5, 3)): glazing(k, w[0], w[1], w[2], w[3], t, bays=n, broken=0.35, transom=8.6)
    k.box("Accent2", (0, -0.12, 14.4), (W, 0.3, 2.2), bevel=0.05)
    k.box("Accent", (0, -0.18, 12.9), (W, 0.3, 0.5), bevel=0.05)
    # porch
    slab(k, 72, 11, 13.2, 0.9, "Concrete", y=-5.5)
    k.box("Trim", (0, -11.1, 12.75), (72.6, 0.4, 1.4), bevel=0.06)
    for x in (-33, -11, 11, 33): column(k, x, -9.4, 0.0, 12.3, 1.7)
    for x in (-22, 0, 22): k.box("LampOff", (x, -5.5, 12.2), (6, 1.4, 0.16), bevel=0.04)
    signboard(k, 0, -0.6, 20.6, 54, 5.4)
    for x in (-24, -8, 8, 24): k.box("Steel", (x, 0.6, 18.8), (0.5, 0.5, 4))
    k.pop()
    k.push(side('back', W, D))
    doors = [(-31, -23, 0.1, 10.5), (23, 31, 0.1, 10.5)]
    wins = [(-14, -6, 7, 11), (6, 14, 7, 11)]
    wall(k, "Tile", W, 0, H, t, doors, wins)
    for d in doors: doorframe(k, d[0], d[1], d[2], d[3], t); open_door(k, d[0] + 0.4, 0.3, 7.2, 10, -90, swing=-20)
    for w in wins: glazing(k, w[0], w[1], w[2], w[3], t, bays=2, broken=0.5)
    downpipe(k, W / 2 - 1.2, H + 1); downpipe(k, -W / 2 + 1.2, H + 1)
    ac_unit(k, -2, -1.2, 0); ac_unit(k, 2.6, -1.2, 0)
    k.pop()
    k.push(side('left', W, D))
    wall(k, "Tile", D - 2, 0, H, t, [(-18, -9, 0.1, 10.5)], [(2, 18, 5, 11)])
    doorframe(k, -18, -9, 0.1, 10.5, t); glazing(k, 2, 18, 5, 11, t, bays=4, broken=0.4)
    k.pop()
    k.push(side('right', W, D))
    wall(k, "Tile", D - 2, 0, H, t, [(6, 19, 0.1, 12)], [(-18, -4, 5, 11)])
    roller(k, 6, 19, 0.1, 12, t, drop=0.32); glazing(k, -18, -4, 5, 11, t, bays=4, broken=0.4)
    k.pop()
    flat_roof(k, W, D, H, over=0.0)
    ceiling(k, W - 2.4, D - 2.4, H - 1.6, lights=lights_grid((-36, -18, 0, 18, 36), (-15, 2), 4), missing=0.07)
    for x in (-15, 15): column(k, x, 1, 0.1, H - 1.6, 1.8, "InWall")
    # kitchen, back left: a counter hatch, two ways in
    partition(k, -31.5, 10.5, 35, 0, H - 1.6, doors=[(-15.5, -8.5, 0.1, 9.5), (-4, 14, 3.9, 9.0)], g="InTile")
    partition(k, -14, 17.5, 13.4, 90, H - 1.6, doors=[(-4, 3, 0.1, 9.5)], g="InTile")
    k.box("Trim", (-26.5, 10.2, 3.95), (18.4, 2.2, 0.3), bevel=0.06)
    counter(k, -31, 17.6, 18, 0, d=3.4, front="Steel", top="Steel", register=False)
    for x in (-38, -34, -30): # stoves and pots
        k.box("CarDark", (x, 17.6, 3.85), (2.4, 2.2, 0.2), bevel=0.05)
        k.cyl("Steel", (x, 17.6, 3.9), (x, 17.6, 5.0 + (x % 3) * 0.3), 0.85, segs=16)
    k.box("Steel", (-34, 22.3, 9.6), (18, 3.0, 2.4), bevel=0.2); k.cyl("Steel", (-34, 22.4, 10.5), (-34, 22.4, H - 1.6), 0.9, segs=14)
    locker_row(k, -20.5, 22.6, 5)
    # food hall, front left
    for x, y, yaw, tip in ((-40, -14, 0, False), (-29, -15, 8, True), (-40, -4, -5, False), (-28, -4, 90, False), (-19, 3, 20, True), (-42, 5, 0, False)):
        table_set(k, x, y, yaw, tipped=tip)
    # shop, front right: aisles run front to back so you see down them
    for x, L, f in ((-2, 20, False), (6.5, 20, False), (24, 18, True), (34, 20, False)):
        gondola(k, x, -8 if not f else -9, L, 90, fallen=f)
    fridges(k, 33, 9.2, 24, 0, doors=6)
    counter(k, 44.5, -16, 11, 90, glass=False); counter(k, 15, -17.5, 9, 0)
    # back right: store room and toilets
    partition(k, 31.5, 11.5, 35, 0, H - 1.6, doors=[(-15, -8, 0.1, 9.5)])
    partition(k, 14, 18, 12.6, 90, H - 1.6, doors=[(-4, 3, 0.1, 9.5)])
    partition(k, 32, 18, 12.6, 90, H - 1.6, doors=[(-4, 3, 0.1, 9.5)])
    for x in (36, 41): pallet(k, x, 21, load=3)
    gondola(k, 22, 22.6, 12, 180, double=False, fill=0.4)
    debris(k, -46, 46, -22, 9, 60, big=6)
    # what is inside
    for a in ((-44, 21, "Loot_Relief", 180), (-16.5, 21, "Loot_Safe", 180), (45, 21.5, "Loot_Locker", 180), (18, 14.5, "Loot_Duffel", 40), (-9, 6, "Loot_FirstAid", 0), (44, 3, "Loot_AmmoCan", 90), (-45, -20, "Loot_Duffel", 20)): loot(k, *a)
    for a in ((-30, 20), (24, 17), (40, -4), (-6, -18), (0, 16), (-44, 0), (12, 4)): spawn(k, *a)
    npc(k, 44, -10, "trader", 90); npc(k, -26, 13, "cook", 0); npc(k, -22, -30, "guard", 0)
    return k


# ================================================================== 2. gas station: canopy, shop, drive-in garage
def pump(k, x, y):
    k.push(T(x, y, 0.5))
    k.box("Body", (0, 0, 3.0), (2.6, 1.7, 6.0), bevel=0.16, segs=2)
    k.box("Accent", (0, 0, 6.3), (2.9, 1.9, 0.9), bevel=0.12, segs=2)
    for s in (-1, 1):
        k.box("CarDark", (0, s * 0.87, 4.5), (1.9, 0.06, 1.5), bevel=0.02)
        k.box("Paper", (0, s * 0.9, 4.9), (1.5, 0.03, 0.35)); k.box("Accent", (0, s * 0.88, 2.0), (2.2, 0.05, 0.3))
        for hx, g in ((-1.45, "Accent"), (1.45, "CarDark")):
            k.box("CarDark", (hx, s * 0.35, 3.6), (0.3, 0.5, 1.2), bevel=0.05)
            pts = [Vector((hx, s * 0.35, 3.2 - 0.0)), Vector((hx * 1.25, s * 0.6, 1.6)), Vector((hx * 1.2, s * 0.7, 0.7)), Vector((hx * 0.9, s * 0.86, 1.2)), Vector((hx * 0.72, s * 0.86, 5.4))]
            for a, b in zip(pts, pts[1:]): k.cyl("CarDark", a, b, 0.09, segs=6)
    k.col((0, 0, 3.4), (2.9, 1.9, 6.8))
    k.pop()


def gas_station():
    k = Kit("HK_GasStation", 23)
    W, D, H, t = 76.0, 36.0, 18.0, 1.0
    oy = 16.0
    k.push(T(0, oy, 0))
    floor(k, W, D)
    k.push(side('front', W, D))
    doors = [(-19, -9, 0.1, 11), (12, 32, 0.1, 14.5)]
    wins = [(-36, -21, 1.4, 11), (-7, 3, 1.4, 11)]
    wall(k, "Siding", W, 0, H, t, doors, wins)
    doorframe(k, -19, -9, 0.1, 11, t); roller(k, 12, 32, 0.1, 14.5, t, drop=0.08)
    glazing(k, -36, -21, 1.4, 11, t, bays=3, broken=0.34, transom=8.4); glazing(k, -7, 3, 1.4, 11, t, bays=2, broken=0.5, transom=8.4)
    k.box("Accent", (-14.5, -0.3, 13.6), (45, 0.7, 2.6), bevel=0.08)
    signboard(k, -14.5, -0.9, 13.6, 30, 2.4, depth=0.8)
    k.pop()
    k.push(side('back', W, D))
    doors = [(12, 20, 0.1, 10.5), (-30, -16, 0.1, 13)]
    wall(k, "Siding", W, 0, H, t, doors, [(26, 34, 7, 11)])
    doorframe(k, 12, 20, 0.1, 10.5, t); roller(k, -30, -16, 0.1, 13, t, drop=0.4); glazing(k, 26, 34, 7, 11, t, bays=2, broken=0.5)
    ac_unit(k, 3, -1.2, 0); downpipe(k, 36.5, H + 1); downpipe(k, -36.5, H + 1)
    k.pop()
    k.push(side('left', W, D)); wall(k, "Siding", D - 2, 0, H, t, [(4, 12, 0.1, 10.5)], [(-12, -2, 5, 11)]); doorframe(k, 4, 12, 0.1, 10.5, t); glazing(k, -12, -2, 5, 11, t, bays=3, broken=0.3); k.pop()
    k.push(side('right', W, D)); wall(k, "Siding", D - 2, 0, H, t, [], [(-12, 12, 9.5, 14)]); glazing(k, -12, 12, 9.5, 14, t, bays=5, broken=0.4); k.pop()
    flat_roof(k, W, D, H)
    # shop | garage
    partition(k, 6, 0, D - 2.4, 90, H - 0.2, doors=[(-10, -2, 0.1, 10)])
    ceiling(k, 42.4, D - 2.4, 14.4, x=-15.8, lights=lights_grid((-28, -14, 0), (-9, 6), 3), missing=0.08)
    for x, f in ((-30, False), (-21.5, True)): gondola(k, x, -2, 14, 90, fallen=f)
    gondola(k, -12.5, 1, 14, 90); fridges(k, -23, 15.4, 24, 180 + 180, doors=6)
    counter(k, 0.5, -7, 12, 90, front="Accent"); gondola(k, 3.2, -9, 8, 90, double=False, fill=0.8)
    # garage: two bays, a lift, tools, tyres
    for x in (14, 30):
        for yy in (-6, 6): k.box("Hazard", (x, yy, 0.13), (0.5, 9, 0.04))
    for sx in (15.6, 28.4):
        k.box("Accent", (sx, 7, 6.2), (1.6, 2.0, 12.2), bevel=0.12, segs=2); k.col((sx, 7, 6.2), (1.6, 2.0, 12.2))
        k.push(T(sx, 7, 5.4)); s = 1 if sx < 20 else -1
        for yy in (-3.4, 3.4): k.push(Rz(math.degrees(math.atan2(yy, s * 3.4)))); k.box("Steel", (2.4, 0, 0), (4.8, 0.7, 0.45), bevel=0.05); k.pop()
        k.pop()
    k.box("Accent", (22, 7, 12.6), (14.4, 1.4, 0.9), bevel=0.08)
    counter(k, 34.6, -3, 14, 90, d=3.0, front="Steel", top="Wood", register=False)
    for i in range(6): k.box(["Steel", "Accent", "CarDark"][i % 3], (34.6 + (i % 2) * 0.6, -8 + i * 2, 3.95), (0.8, 1.2, 0.5), bevel=0.06)
    k.box("Boards", (36.6, -3, 7.4), (0.2, 14, 4.2))
    for i in range(10): k.cyl("Steel", (36.4, -9 + i * 1.3, 8.6 - (i % 3) * 0.5), (36.4, -9 + i * 1.3, 6.6 - (i % 3) * 0.4), 0.1, segs=6)
    for x, y, n in ((9.4, 13.6, 4), (13, 14.2, 3), (9.2, -13.6, 5)):
        for i in range(n):
            tmp = bmesh.new()
            bmesh.ops.create_cone(tmp, cap_ends=True, segments=26, radius1=1.7, radius2=1.7, depth=1.05)
            bmesh.ops.bevel(tmp, geom=[e for e in tmp.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 0.01], offset=0.22, segments=2, affect='EDGES')
            for v in tmp.verts: v.co = Vector((x + k.rnd.uniform(0, 0.001), y, 0.65 + i * 1.08)) + v.co
            k.merge("CarDark", tmp)
            k.cyl("Steel", (x, y, 0.62 + i * 1.08), (x, y, 1.2 + i * 1.08), 0.85, segs=20)
        k.col((x, y, n * 0.55), (3.2, 3.2, n * 1.1))
    locker_row(k, 34, 14.6, 4)
    for x in (10, 34): k.cyl("Accent", (x if x > 20 else 12.4, -15, 0.1), (x if x > 20 else 12.4, -15, 3.2), 1.05, segs=20)
    for x in (16, 28): k.box("LampOff", (x, 0, H - 0.6), (1.4, 12, 0.3), bevel=0.05)
    k.anchor("light", (22, 0, 14.5))
    debris(k, -35, 34, -15, 13, 40, big=5)
    for a in ((-35, 11, "Loot_Relief", 90), (2.8, 13.6, "Loot_Safe", 200), (-35, -14, "Loot_FirstAid", 90), (31, 14, "Loot_Locker", 180), (18, 14.6, "Loot_AmmoCan", 180), (9, 4, "Loot_Duffel", 90)): loot(k, *a)
    for a in ((-16, 12), (-34, 4), (22, 12), (14, -8), (0, 8), (30, 2)): spawn(k, *a)
    npc(k, 26, -10, "mechanic", 0)
    k.pop()
    # canopy over the pumps
    cw, cd, cz = 66.0, 30.0, 17.5
    k.push(T(0, -22, 0))
    k.box("Body", (0, 0, cz + 1.1), (cw, cd, 2.2), bevel=0.12); k.col((0, 0, cz + 1.1), (cw, cd, 2.2))
    for s, L, y in (("f", cw, -cd / 2), ("b", cw, cd / 2)): k.box("Accent", (0, y, cz + 1.1), (cw + 0.5, 0.4, 2.7), bevel=0.06)
    for x in (-cw / 2, cw / 2): k.box("Accent", (x, 0, cz + 1.1), (0.4, cd + 0.5, 2.7), bevel=0.06)
    k.box("CeilTile", (0, 0, cz - 0.05), (cw - 1, cd - 1, 0.14))
    for i in range(1, 11): k.box("Grid", (-cw / 2 + cw * i / 11, 0, cz - 0.13), (0.12, cd - 1, 0.06))
    for x in (-20, 0, 20):
        for y in (-7, 7): k.box("Lamp" if x == 0 else "LampOff", (x, y, cz - 0.2), (3.4, 3.4, 0.22), bevel=0.05)
    k.anchor("light", (0, 0, cz - 1.5))
    signboard(k, 0, -cd / 2 - 0.3, cz + 1.1, 30, 2.3, kind="sign2", depth=0.5)
    for x in (-24, 24):
        for y in (-8, 8): column(k, x, y, 0.0, cz, 1.8, "Body")
    for x in (-12, 12):
        k.box("Concrete", (x, 0, 0.3), (5.0, 19, 0.6), bevel=0.14, segs=2); k.col((x, 0, 0.3), (5.0, 19, 0.6))
        pump(k, x, -5); pump(k, x, 5)
        for y in (-9, 9): k.cyl("Hazard", (x, y, 0.5), (x, y, 4.0), 0.3, segs=12); k.col((x, y, 2.2), (0.8, 0.8, 4.4))
        k.box("Accent", (x, 0, 1.4), (1.6, 1.6, 2.0), bevel=0.1)
    k.pop()
    # price tower by the road
    k.push(T(-40, -34, 0)); k.box("Concrete", (0, 0, 0.6), (6, 3, 1.2), bevel=0.1); k.box("Body", (0, 0, 13), (1.4, 1.2, 25), bevel=0.08); signboard(k, 0, -0.9, 21.5, 10, 8, kind="price", depth=1.4); k.col((0, 0, 12), (6, 3, 24)); k.pop()
    return k


# ================================================================== 3. konbini, twice the size of the ward's
def konbini():
    k = Kit("HK_Konbini", 31)
    W, D, H, t = 66.0, 46.0, 16.0, 1.0
    floor(k, W, D, g="FloorTile")
    k.push(side('front', W, D))
    wall(k, "Body", W, 0, H, t, [(-6, 6, 0.1, 11)], [(-31, -8, 1.0, 11), (8, 31, 1.0, 11)])
    doorframe(k, -6, 6, 0.1, 11, t)
    for s in (-1, 1): k.box("Frame", (s * 5.0, 0.9, 5.4), (2.0, 0.2, 10.6), bevel=0.04); k.box("Glass", (s * 5.0, 0.9, 5.4), (1.6, 0.08, 9.8))
    glazing(k, -31, -8, 1.0, 11, t, bays=5, broken=0.3, transom=8.6); glazing(k, 8, 31, 1.0, 11, t, bays=5, broken=0.4, transom=8.6)
    for z, g, h in ((13.4, "Body", 3.4), (14.5, "Accent2", 0.7), (13.6, "Accent", 0.7), (12.7, "Accent2", 0.5)): k.box(g, (0, -0.35 - (0.05 if h < 1 else 0), z), (W + 0.4, 0.7, h), bevel=0.05)
    signboard(k, 0, -0.95, 13.5, 26, 3.0, depth=0.7)
    k.box("Dark", (-20, 2.4, 3), (0.1, 0.1, 0.1))
    k.pop()
    k.push(side('back', W, D)); wall(k, "Concrete", W, 0, H, t, [(-24, -16, 0.1, 10.5), (14, 24, 0.1, 11)], []); doorframe(k, -24, -16, 0.1, 10.5, t); roller(k, 14, 24, 0.1, 11, t, drop=0.25); ac_unit(k, 0, -1.2, 0); ac_unit(k, 4, -1.2, 0); downpipe(k, 31.6, H + 1); k.pop()
    k.push(side('left', W, D)); wall(k, "Concrete", D - 2, 0, H, t, [(-14, -6, 0.1, 10.5)], []); doorframe(k, -14, -6, 0.1, 10.5, t); k.pop()
    k.push(side('right', W, D)); wall(k, "Concrete", D - 2, 0, H, t, [], [(-18, -6, 4, 11)]); glazing(k, -18, -6, 4, 11, t, bays=3, broken=0.5); k.pop()
    flat_roof(k, W, D, H)
    ceiling(k, W - 2.4, D - 2.4, H - 1.7, lights=lights_grid((-22, -11, 0, 11, 22), (-14, -2, 9), 4), missing=0.08)
    partition(k, 0, 11.5, W - 2.4, 0, H - 1.7, doors=[(-24, -17, 0.1, 9.5), (17, 24, 0.1, 9.5)])
    partition(k, 2, 16.8, 10, 90, H - 1.7, doors=[(-3.5, 3.5, 0.1, 9.5)])
    fridges(k, 0, 9.9, 30, 0, doors=7)
    for x, f in ((-13, False), (-3.5, False), (6, True), (16, False)): gondola(k, x, -4 if not f else -5, 16, 90, fallen=f)
    counter(k, -25, -7, 16, 90, front="Accent2"); counter(k, -22.3, 2.4, 8, 0, front="Accent2", register=False, glass=True)
    gondola(k, 0, -19.6, 15, 0, h=3.6, double=False, fill=0.8) if False else None
    gondola(k, 19, -19.4, 20, 180, h=4.4, double=False, fill=0.7)
    counter(k, 29.6, 2, 9, 90, register=False, front="Steel"); k.box("CarDark", (29.8, 2, 5.0), (2.0, 3.0, 2.6), bevel=0.14)
    for x in (10, 15.5, 28): pallet(k, x, 18.6, load=k.rnd.choice([1, 2, 3]))
    desk(k, -9, 20, 180); locker_row(k, -28, 20.8, 4); gondola(k, 6, 21, 8, 180, double=False, fill=0.4)
    debris(k, -30, 30, -20, 8, 50, big=4)
    for a in ((-30, 15, "Loot_Safe", 90), (-14, 20.8, "Loot_FirstAid", 180), (30.6, 15, "Loot_Relief", -90), (-30, -20, "Loot_Duffel", 40), (30, -14, "Loot_AmmoCan", -90), (-2, 14, "Loot_RifleCase", 0)): loot(k, *a)
    for a in ((-20, 17), (20, 15), (11, 2), (-9, -15), (26, -8), (-28, 6)): spawn(k, *a)
    npc(k, -28.6, -7, "clerk", 90)
    return k


# ================================================================== 4. motel: two floors, walkway, connected rooms
def motel():
    k = Kit("HK_Motel", 47)
    W, D, t = 108.0, 32.0, 1.0
    F, n = 13.0, 5
    bay = W / n
    floor(k, W, D, g="Wood")
    slab(k, W, D, F + 0.5, 1.2, "Concrete")
    k.box("Carpet", (0, 0, F + 0.54), (W - 2, D - 2, 0.08))
    slab(k, W + 14, 10, F + 0.5, 0.9, "Concrete", y=-D / 2 - 5)
    k.box("Trim", (0, -D / 2 - 10.05, F + 0.05), (W + 14.4, 0.3, 1.2), bevel=0.05)
    for lv in (0, 1):
        z0 = 0.0 if lv == 0 else F + 0.5
        z1 = F - 0.7 if lv == 0 else 2 * F + 0.5
        zf = z0 + 0.1
        k.push(side('front', W, D))
        doors, wins = [], []
        for i in range(n):
            c = -W / 2 + bay * (i + 0.5)
            if lv == 0 and i == 0: doors.append((c - 5, c + 5, zf, 10.5)); wins += [(c - 9.6, c - 6, 1.4, 10.5), (c + 6, c + 9.6, 1.4, 10.5)]
            else: doors.append((c - 8.4, c - 1.4, zf, z0 + 10)); wins.append((c + 1.2, c + 9, z0 + 3.4, z0 + 10))
        wall(k, "Plaster", W, z0, z1, t, doors, wins, skin="InWall")
        for i, d in enumerate(doors):
            doorframe(k, d[0], d[1], d[2], d[3], t, "Wood")
            if not (lv == 0 and i == 0): k.push(T(0, 0, z0)); open_door(k, d[0] + 0.4, 0.8, 6.2, 9.6, 0, "Wood", swing=k.rnd.choice([70, 95, 110])); k.pop()
        for w in wins: glazing(k, w[0], w[1], w[2], w[3], t, bays=2 if w[1] - w[0] > 5 else 1, broken=0.4, blinds=0.4)
        k.pop()
        k.push(side('back', W, D))
        doors, wins = [], []
        for i in range(n):
            c = -W / 2 + bay * (i + 0.5)
            if lv == 0 and i in (n - 1, 1): doors.append((c - 4, c + 4, zf, 10))
            elif lv == 0 and i == 2: doors.append((c - 4, c + 4, 2.4, 9)); # smashed window: climb out
            else: wins.append((c - 3.4, c + 3.4, z0 + 4.5, z0 + 9))
        wall(k, "Plaster", W, z0, z1, t, doors, wins)
        for d in doors: doorframe(k, d[0], d[1], d[2], d[3], t)
        for w in wins: glazing(k, w[0], w[1], w[2], w[3], t, bays=2, broken=0.3)
        k.pop()
        for s in ('left', 'right'):
            k.push(side(s, W, D)); wall(k, "Plaster", D - 2, z0, z1, t, [], [(-3, 3, z0 + 4.5, z0 + 9)]); glazing(k, -3, 3, z0 + 4.5, z0 + 9, t, bays=2, broken=0.3); k.pop()
        # between rooms: most walls have a way through, so nobody gets trapped
        for i in range(1, n):
            x = -W / 2 + bay * i
            hole = [(-9, -2, zf, z0 + 9)] if (i + lv) % 2 == 1 else [(3, 9, zf + 0.0, z0 + 7.5)]
            partition(k, x, 0, D - 2.2, 90, z1, doors=hole, z0=zf)
        for i in range(n):
            c = -W / 2 + bay * (i + 0.5)
            k.push(T(c, 0, z0))
            if lv == 0 and i == 0:
                counter(k, 2, 5.5, 12, 0, front="Wood", top="Wood"); locker_row(k, -7.4, 13.8, 3); desk(k, 4, 12.4, 180)
                for q in range(18): k.box("Dark", (-2 + (q % 6) * 1.3, 14.86, 7 + (q // 6) * 1.2), (1.0, 0.1, 0.9))
                k.box("Cushion", (-7.6, -6, 1.6), (3.0, 8, 1.1), bevel=0.2, segs=2); k.box("Cushion", (-8.9, -6, 3.0), (0.8, 8, 2.6), bevel=0.2, segs=2); k.col((-8, -6, 1.5), (3.4, 8, 3.0))
            else:
                flip = (i + lv) % 2 == 0
                sx = -1 if flip else 1
                bed(k, sx * 5.6, 7.4, 0); k.box("Wood", (sx * 1.8, 10.9, 1.3), (2.0, 2.0, 2.4), bevel=0.06)
                k.cyl("Rail", (sx * 1.8, 10.9, 2.5), (sx * 1.8, 10.9, 4.0), 0.12, segs=8); k.cyl("Curtain", (sx * 1.8, 10.9, 3.6), (sx * 1.8, 10.9, 4.8), 0.75, segs=14, r2=0.5)
                k.box("Wood", (-sx * 8.6, 4, 1.6), (2.2, 6.0, 3.1), bevel=0.06); k.col((-sx * 8.6, 4, 1.6), (2.2, 6, 3.2))
                k.box("CarDark", (-sx * 8.6, 4, 4.3), (0.5, 3.8, 2.3), bevel=0.06); k.box("Dark", (-sx * 8.32, 4, 4.35), (0.06, 3.4, 1.9))
                debris(k, -9, 9, -12, 3, 7)
            ln = (0, -4, i in (0, 3) if lv == 0 else i in (1, 4))
            k.box("Lamp" if ln[2] else "LampOff", (0, -4, (F - 0.8 if lv == 0 else 2 * F - 0.3 - z0) - 0.2), (3.2, 3.2, 0.4), bevel=0.14, segs=2)
            if ln[2]: k.anchor("light", (0, -4, F - 3))
            k.pop()
    slab(k, W + 14, D + 12, 2 * F + 1.6, 1.1, "Roof", y=-5)
    k.box("Trim", (0, -D / 2 - 10.6, 2 * F + 1.0), (W + 14.4, 0.4, 1.7), bevel=0.06)
    for i in range(6): ac_unit(k, -44 + i * 17, 8, 2 * F + 1.6, yaw=180)
    water_tank(k, 40, 6, 2 * F + 1.6)
    # walkway: posts, rail, stairs at both ends
    yf = -D / 2 - 9.4
    for i in range(n + 1): column(k, -W / 2 + bay * i, yf, 0, 2 * F + 0.5, 1.2, "Trim", base=False)
    railing(k, (-W / 2, yf), (W / 2, yf), F + 0.5)
    for s in (-1, 1):
        # flight runs along x, outside each end of the building
        k.push(T(s * (W / 2 + 3.4), 0, 0))
        stairs(k, 0, 14, -D / 2 - 0.4, 0.0, F + 0.5, 6.2)
        k.pop()
        railing(k, (s * (W / 2 + 6.8), yf), (s * (W / 2 + 6.8), -D / 2 - 0.6), F + 0.5)
        railing(k, (s * W / 2, yf), (s * (W / 2 + 6.8), yf), F + 0.5)
    k.push(side('front', W, D)); signboard(k, -W / 2 + bay * 0.5, -10.9, 2 * F + 4.8, 22, 5.0); k.pop()
    b = lambda i: -W / 2 + bay * (i + 0.5)
    z2 = F + 0.6
    for a in ((b(0) + 8, 13.6, "Loot_Safe", 180), (b(1) + 8, 13, "Loot_FirstAid", 180), (b(2), 12.6, "Loot_Duffel", 200), (b(4) - 8, -12, "Loot_Relief", 90)): loot(k, *a)
    for a in ((b(1), 13, "Loot_RifleCase", 180), (b(3) + 1, 13, "Loot_Duffel", 160), (b(4) + 8.4, -12, "Loot_AmmoCan", -90)): loot(k, a[0], a[1], a[2], a[3], z2)
    for i in (1, 2, 3, 4): spawn(k, b(i), -8)
    for i in (0, 2, 3): spawn(k, b(i), -8, z2)
    npc(k, b(0) + 3, -20, "hunter", 0)
    return k


# ================================================================== 5. clinic
def clinic():
    k = Kit("HK_Clinic", 59)
    W, D, H, t = 80.0, 52.0, 15.5, 1.0
    floor(k, W, D, g="FloorTile")
    k.push(side('front', W, D))
    wall(k, "Tile", W, 0, H, t, [(-7, 7, 0.1, 11)], [(-36, -11, 3.4, 11), (11, 36, 3.4, 11)])
    doorframe(k, -7, 7, 0.1, 11, t); glazing(k, -36, -11, 3.4, 11, t, bays=6, broken=0.25, blinds=0.4); glazing(k, 11, 36, 3.4, 11, t, bays=6, broken=0.3, blinds=0.5)
    slab(k, 30, 14, 13.2, 1.0, "Concrete", y=-7)
    for x in (-13, 13): column(k, x, -12.2, 0, 12.2, 1.6)
    k.box("Accent2", (0, -14.1, 12.7), (30.4, 0.3, 1.4), bevel=0.05)
    signboard(k, 0, -0.7, 18.4, 40, 4.4)
    k.pop()
    k.push(side('back', W, D)); wall(k, "Tile", W, 0, H, t, [(-5, 5, 0.1, 10.5), (24, 33, 0.1, 10.5)], [(-33, -22, 6, 10.5), (12, 20, 6, 10.5)]); doorframe(k, -5, 5, 0.1, 10.5, t); doorframe(k, 24, 33, 0.1, 10.5, t); glazing(k, -33, -22, 6, 10.5, t, bays=3); glazing(k, 12, 20, 6, 10.5, t, bays=2, broken=0.5); downpipe(k, 38.6, H + 1); ac_unit(k, 9, -1.2, 0); k.pop()
    k.push(side('left', W, D)); wall(k, "Tile", D - 2, 0, H, t, [(-21, -12, 0.1, 10.5)], [(2, 20, 5, 10.5)]); doorframe(k, -21, -12, 0.1, 10.5, t); glazing(k, 2, 20, 5, 10.5, t, bays=5, broken=0.3); k.pop()
    k.push(side('right', W, D)); wall(k, "Tile", D - 2, 0, H, t, [], [(-20, -2, 5, 10.5)]); glazing(k, -20, -2, 5, 10.5, t, bays=5, broken=0.3); k.pop()
    flat_roof(k, W, D, H)
    zc = H - 1.6
    ceiling(k, W - 2.4, D - 2.4, zc, lights=lights_grid((-28, -14, 0, 14, 28), (-16, 0, 15), 4), missing=0.08)
    # hall in front, corridor to the back, four rooms
    partition(k, -23, -4, 34, 0, zc, doors=[(8, 15.5, 0.1, 9.5)], g="InTile"); partition(k, 23, -4, 34, 0, zc, doors=[(-15.5, -8, 0.1, 9.5)], g="InTile")
    partition(k, -6.4, 10.5, 28.6, 90, zc, doors=[(-11, -3.5, 0.1, 9.5), (4.5, 12, 0.1, 9.5)], g="InTile"); partition(k, 6.4, 10.5, 28.6, 90, zc, doors=[(-11, -3.5, 0.1, 9.5), (4.5, 12, 0.1, 9.5)], g="InTile")
    partition(k, -23, 10.5, 32.6, 0, zc, doors=[(-12, -5, 0.1, 9.5)], g="InTile"); partition(k, 23, 10.5, 32.6, 0, zc, doors=[(4, 11, 0.1, 9.5)], g="InTile")
    counter(k, -20, -10, 18, 0, front="Accent2"); desk(k, -30, -8, 180)
    for y in (-20, -15.4): # waiting rows
        k.push(T(20, y, 0.1))
        for i in range(8): k.box("Cushion", (-9 + i * 2.6, 0, 1.7), (2.2, 2.0, 0.35), bevel=0.12, segs=2); k.box("Cushion", (-9 + i * 2.6, 1.0, 3.0), (2.2, 0.3, 2.2), bevel=0.12, segs=2)
        k.box("Rail", (0, 0, 1.4), (21, 0.3, 0.3)); k.col((0, 0.3, 1.6), (21, 2.4, 3.2))
        for i in (-9, 0, 9): k.box("Rail", (i, 0, 0.7), (0.3, 1.8, 1.4))
        k.pop()
    def cot(x, y, yaw=0):
        k.push(T(x, y, 0.1) @ Rz(yaw))
        k.box("Rail", (0, 0, 2.3), (3.8, 8.0, 0.3), bevel=0.05); k.box("Mattress", (0, 0, 2.8), (3.6, 7.8, 0.7), bevel=0.2, segs=3); k.box("Mattress", (0, 3.0, 3.35), (2.6, 1.3, 0.45), bevel=0.18, segs=3)
        for sx in (-1.7, 1.7):
            for sy in (-3.6, 3.6): k.cyl("Rail", (sx, sy, 0.3), (sx, sy, 2.3), 0.12, segs=8); k.cyl("CarDark", (sx - 0.12, sy, 0.3), (sx + 0.12, sy, 0.3), 0.32, segs=12)
            k.cyl("Rail", (sx, -2, 3.9), (sx, 2, 3.9), 0.08, segs=8)
            for sy in (-2, 0, 2): k.cyl("Rail", (sx, sy, 2.4), (sx, sy, 3.9), 0.06, segs=6)
        k.push(T(0.2, -1.2, 3.25) @ Rz(k.rnd.uniform(-8, 8))); k.box("Blanket", (0, 0, 0), (3.9, 4.4, 0.24), bevel=0.1, segs=2); k.pop()
        k.cyl("Rail", (2.6, 3.4, 0), (2.6, 3.4, 7.4), 0.08, segs=8); k.box("GoodsPale", (2.6, 3.4, 6.6), (0.7, 0.25, 1.1), bevel=0.1)
        k.col((0, 0, 1.7), (3.8, 8.0, 3.4)); k.pop()
    for a in ((-33, 3), (-24, 3), (33, 3), (24, 3, 20), (-33, 18), (-22, 18, 15), (14, 19, 90)): cot(*a)
    for x in (-28.5, 28.5): k.cyl("Rail", (x, -3, 9), (x, 10, 9), 0.06, segs=6); k.box("Curtain", (x, 5.5, 5.2), (0.12, 7, 7.4))
    gondola(k, 26, 23.4, 14, 180, double=False, fill=0.7); gondola(k, 37.6, 17, 10, -90 + 180, double=False, fill=0.7); locker_row(k, 10.5, 24, 4) ; counter(k, 27, 17, 10, 0, register=False, front="Steel")
    debris(k, -36, 36, -23, -5, 36, big=3); debris(k, -5, 5, -3, 23, 12)
    for a in ((37.6, 23, "Loot_Safe", 180), (31, 24, "Loot_FirstAid", 180), (-37.6, 24, "Loot_FirstAid", 90), (-37.6, -4.9, "Loot_Relief", 90), (9.4, 8, "Loot_FirstAid", 90), (-9.6, 13, "Loot_Locker", -90), (37.6, -22, "Loot_Duffel", -60)): loot(k, *a)
    for a in ((-15, 6), (15, 4), (0, 16), (-14, 20), (20, 14), (30, -10), (-34, -18)): spawn(k, *a)
    npc(k, -10, -14, "doctor", 0); npc(k, 10, -34, "paramedic", 0)
    return k


# ================================================================== 6. checkpoint: concrete post with a roof you can hold
def checkpoint():
    k = Kit("HK_Checkpoint", 67)
    W, D, H, t = 66.0, 42.0, 14.5, 1.4
    floor(k, W, D, g="Concrete")
    k.push(side('front', W, D))
    wall(k, "Concrete", W, 0, H, t, [(-26, -10, 0.1, 12), (10, 19, 0.1, 10.5), (-6, 6, 5, 9)], [(22, 31, 5, 9)], skin=None)
    roller(k, -26, -10, 0.1, 12, t, drop=0.12); doorframe(k, 10, 19, 0.1, 10.5, t); glazing(k, 22, 31, 5, 9, t, bays=2, broken=0.5)
    boards(k, 22, 31, 5, 9, n=3)
    signboard(k, 0, -1.3, 12.0, 14, 2.8, depth=0.7)
    for x in (-31, -8, 8, 21): k.box("Trim", (x, -0.4, H / 2), (1.6, 0.9, H), bevel=0.08)
    k.pop()
    k.push(side('back', W, D)); wall(k, "Concrete", W, 0, H, t, [(-20, -11, 0.1, 10.5), (12, 24, 5, 9)], [], skin=None); doorframe(k, -20, -11, 0.1, 10.5, t); boards(k, 12, 24, 5, 7, n=1); downpipe(k, 31, H + 1); k.pop()
    k.push(side('left', W, D)); wall(k, "Concrete", D - 2.8, 0, H, t, [(6, 15, 0.1, 10.5)], [(-15, -4, 5, 9)], skin=None); doorframe(k, 6, 15, 0.1, 10.5, t); glazing(k, -15, -4, 5, 9, t, bays=3, broken=0.6); k.pop()
    k.push(side('right', W, D)); wall(k, "Concrete", D - 2.8, 0, H, t, [], [(-12, 0, 5, 9)], skin=None); glazing(k, -12, 0, 5, 9, t, bays=3, broken=0.4); k.pop()
    # roof with a gap in the parapet where the stairs arrive (right side)
    slab(k, W, D, H + 1.0, 1.2, "Concrete")
    zr = H + 1.0
    for s, L, gaps in (("front", W, [(-3, 3)]), ("back", W, []), ("left", D, []), ("right", D, [(10, 19)])):
        k.push(side(s, W, D))
        for a, b, za, zb in _runs(L, zr, zr + 3.4, [(g[0], g[1], zr + (1.2 if s == "front" else 0), zr + 3.4) for g in gaps]):
            k.box("Concrete", ((a + b) / 2, 0.5, (za + zb) / 2), (b - a, 1.0, zb - za)); k.box("Trim", ((a + b) / 2, 0.5, zb + 0.1), (b - a, 1.4, 0.25), bevel=0.05); k.col(((a + b) / 2, 0.5, (za + zb) / 2), (b - a, 1.0, zb - za))
        k.pop()
    k.push(T(W / 2 + 3.6, 0, 0)); stairs(k, 0, -18, 9.5, 0, zr, 6.6); slab(k, 7.2, 10, zr, 0.8, "Concrete", y=14.4); railing(k, (3.4, 9.6), (3.4, 19.2), zr); railing(k, (-3.4, 19.2), (3.4, 19.2), zr)
    for yy in (10.5, 18.6): column(k, 2.6, yy, 0, zr - 0.8, 0.9, "Concrete", base=False)
    k.pop()
    ac_unit(k, -20, 12, zr); k.cyl("Rail", (24, 14, zr), (24, 14, zr + 16), 0.22, segs=10, r2=0.1)
    for i in range(3): k.cyl("Rail", (24, 14, zr + 12), (24 + math.cos(i * 2.1) * 6, 14 + math.sin(i * 2.1) * 6, zr), 0.04, segs=4)
    # inside: vehicle bay left, ready room right, armoury at the back
    partition(k, -4, -1, D - 4, 90, H - 0.4, doors=[(-14, -6, 0.1, 10), (8, 15, 0.1, 9.5)], g="Concrete")
    partition(k, 14, 6, 33.4, 0, H - 0.4, doors=[(-14, -7, 0.1, 9.5), (6, 12, 0.1, 9.5)], g="Concrete")
    for x, y, yaw in ((-28, 14, 0), (-21, 15, 8), (-28, 5, 0)): pallet(k, x, y, yaw=yaw, load=k.rnd.choice([1, 2, 2]))
    desk(k, 8, -14, 90); desk(k, 24, 2.6, 180); table_set(k, 20, -9, 90)
    locker_row(k, 26, 18, 6); locker_row(k, 0.5, 18, 3); gondola(k, 12, 18.4, 12, 180, double=False, fill=0.5)
    for i in range(3): k.box("Steel", (-10 - i * 0.02, 17.4, 1.2 + i * 2.2), (6, 2.4, 2.0), bevel=0.08); k.box("Olive", (-17, 17.4, 0.9 + i * 1.5), (5, 2.2, 1.4), bevel=0.08)
    k.col((-10, 17.4, 3.5), (6, 2.4, 7)); k.col((-17, 17.4, 2.4), (5, 2.2, 4.8))
    for x, y, on in ((-18, 0, True), (12, -8, True), (14, 13, False), (26, -8, False)):
        k.box("Lamp" if on else "LampOff", (x, y, H - 0.5), (7, 1.0, 0.3), bevel=0.06); k.box("Steel", (x, y, H - 0.3), (7.4, 1.5, 0.2))
        if on: k.anchor("light", (x, y, H - 2))
    debris(k, -30, 30, -18, 16, 34, big=2)
    for a in ((30, 10, "Loot_RifleCase", -90), (17, 17, "Loot_Locker", 180), (5, 10, "Loot_AmmoCan", 0), (-31, -4, "Loot_AmmoCan", 90), (30, -17, "Loot_FirstAid", -90), (-6, -17, "Loot_Relief", 90)): loot(k, *a)
    loot(k, 0, -16, "Loot_RifleCase", 0, zr)
    for a in ((-18, 6), (10, -3), (22, 12), (-26, -12), (4, 13)): spawn(k, *a)
    npc(k, 14, -12, "officer", 0); npc(k, -14, -28, "soldier", 0); npc(k, 22, -28, "soldier2", 0); npc(k, -8, -16, "marksman", 0, zr)
    return k


# ================================================================== 7. warehouse: racks, mezzanine, drive through
def warehouse():
    k = Kit("HK_Warehouse", 71)
    W, D, H, t = 104.0, 62.0, 24.0, 0.8
    rise = 7.0
    floor(k, W, D, g="Concrete")
    for x in range(-48, 49, 12): k.box("Trim", (x, 0, 0.115), (0.12, D - 2, 0.03))
    def base(L, doors): # block plinth under the steel sheets
        wall(k, "Block", L, 0, 4.0, 1.2, [d for d in doors], skin=None)
    def sheets(L, z0, z1, doors, wins):
        k.push(T(0, 0.2, 0)); wall(k, "Siding", L, z0, z1, t, doors, wins, skin=None, skirting=False); k.pop()
    k.push(side('front', W, D))
    doors, wins = [(-42, -20, 0.1, 16), (20, 42, 0.1, 16), (-5, 5, 0.1, 10.5)], [(-16, 16, 14, 18)]
    base(W, doors); sheets(W, 4.0, H, doors, wins)
    roller(k, -42, -20, 0.1, 16, 1.2, drop=0.1); roller(k, 20, 42, 0.1, 16, 1.2, drop=0.42); doorframe(k, -5, 5, 0.1, 10.5, 1.2); glazing(k, -16, 16, 14, 18, 1.2, bays=8, broken=0.4)
    signboard(k, 0, -0.5, 21.3, 44, 4.0, depth=0.8)
    k.prism("Siding", [(-W / 2, H), (W / 2, H), (0, H + rise)], 'y', 0.2, 1.0); k.pop()
    k.push(side('back', W, D)); doors = [(-11, 11, 0.1, 16), (34, 43, 0.1, 10.5)]
    base(W, doors); sheets(W, 4.0, H, doors, [(-44, -18, 14, 18)]); roller(k, -11, 11, 0.1, 16, 1.2, drop=0.2); doorframe(k, 34, 43, 0.1, 10.5, 1.2); glazing(k, -44, -18, 14, 18, 1.2, bays=7, broken=0.4)
    k.prism("Siding", [(-W / 2, H), (W / 2, H), (0, H + rise)], 'y', 0.2, 1.0); k.pop()
    for s in ('left', 'right'):
        k.push(side(s, W, D)); doors = [(-20, -11, 0.1, 10.5)] if s == 'left' else [(8, 17, 0.1, 10.5)]
        base(D - 2.4, doors); sheets(D - 2.4, 4.0, H, doors, [(-26, 26, 17, 21)]); doorframe(k, doors[0][0], doors[0][1], 0.1, 10.5, 1.2); glazing(k, -26, 26, 17, 21, 1.2, bays=12, broken=0.35)
        for x in (-28, 0, 28): downpipe(k, x, H, 0.3)
        k.pop()
    # steel frame: portals with trusses
    for y in (-D / 2 + 2, -15.5, 0, 15.5, D / 2 - 2):
        for s in (-1, 1):
            x = s * (W / 2 - 1.8)
            k.box("RustDeep", (x, y, H / 2), (0.24, 1.3, H)); k.box("RustDeep", (x - 0.55, y, H / 2), (0.16, 1.6, H)); k.box("RustDeep", (x + 0.55, y, H / 2), (0.16, 1.6, H)); k.col((x, y, H / 2), (1.4, 1.6, H))
        def zt(x): return H + rise * (1 - abs(x) / (W / 2)) - 0.6
        m = 12
        for i in range(m):
            xa, xb = -W / 2 + 2 + (W - 4) * i / m, -W / 2 + 2 + (W - 4) * (i + 1) / m
            k.cyl("RustDeep", (xa, y, zt(xa)), (xb, y, zt(xb)), 0.26, segs=6); k.cyl("RustDeep", (xa, y, H - 1.4), (xb, y, H - 1.4), 0.22, segs=6)
            k.cyl("RustDeep", (xa, y, H - 1.4), (xb, y, zt(xb)), 0.13, segs=5); k.cyl("RustDeep", (xb, y, H - 1.4), (xb, y, zt(xb)), 0.13, segs=5)
    for s in (-1, 1):
        a = math.degrees(math.atan2(rise, W / 2)); L = math.hypot(rise, W / 2) + 2.2
        k.push(T(s * (W / 4 + 0.6), 0, H + rise / 2 - 0.1) @ Ry(s * a)); k.box("Roof", (0, 0, 0.3), (L, D + 3, 0.5)); k.col((0, 0, 0.3), (L, D + 3, 0.6))
        for i in range(26): k.box("Roof", (0, -D / 2 - 1.4 + (D + 2.8) * i / 25, 0.62), (L, 0.3, 0.22))
        for i in range(5): k.box("Steel", (-L / 2 + 5 + i * (L - 8) / 4, 0, -0.2), (0.4, D, 0.5))
        k.pop()
    k.box("Trim", (0, 0, H + rise + 0.6), (2.4, D + 3.2, 0.5), bevel=0.1)
    # racks: three lanes the truck fits through
    rack(k, -6, 9, 5, 0); rack(k, -6, -9, 4, 0); rack(k, -38, 19, 2, 0, h=11, levels=2)
    # mezzanine office, back right, stairs up
    mz = 12.0
    slab(k, 30, 22, mz, 0.9, "Steel", x=36, y=19); k.box("Boards", (36, 19, mz + 0.04), (29.6, 21.6, 0.1))
    for x in (22.2, 36, 49): column(k, x, 9, 0, mz - 0.9, 0.9, "Steel", base=False)
    stairs(k, 16.6, 1, 24, 0, mz, 6.0, "Steel"); slab(k, 6.4, 5.6, mz, 0.6, "Steel", x=17.8, y=26.8); railing(k, (14.7, 29.4), (21, 29.4), mz); railing(k, (14.7, 24.2), (14.7, 29.4), mz)
    railing(k, (21.2, 8.4), (50.6, 8.4), mz); railing(k, (21.2, 8.4), (21.2, 23.8), mz)
    partition(k, 38, 20, 21, 90, mz + 10, doors=[(-8, -1.5, mz + 0.1, mz + 9)], z0=mz + 0.1)
    k.push(T(0, 0, mz)); desk(k, 46, 26, 180); locker_row(k, 40, 28.9, 3); desk(k, 28, 27, 180); gondola(k, 24.5, 18, 8, 90, double=False, fill=0.5); k.pop()
    # floor clutter: forklift, pallets, shipping crates
    for a in ((-44, -22, 0, 2), (-37, -24, 12, 3), (-46, 2, 90, 1), (30, -20, 5, 3), (37, -23, 90, 2), (44, -14, 0, 3), (26, 2, 0, 2), (46, 2, 8, 2)): pallet(k, a[0], a[1], yaw=a[2], load=a[3])
    k.push(T(14, -20, 0.1) @ Rz(35)) # forklift
    k.box("Hazard", (0, 1.4, 2.2), (4.0, 5.6, 2.4), bevel=0.3, segs=2); k.box("CarDark", (0, 3.6, 2.4), (4.2, 1.8, 3.2), bevel=0.3, segs=2); k.box("Cushion", (0, 1.6, 3.8), (2.2, 2.0, 0.6), bevel=0.2); k.box("Cushion", (0, 2.7, 5.0), (2.2, 0.6, 2.2), bevel=0.2)
    for sx in (-1.8, 1.8):
        for sy in (-0.8, 3.2): k.cyl("CarDark", (sx, sy, 3.0), (sx * 0.95, sy * 0.9 + 0.2, 8.4), 0.14, segs=8)
        for sy in (-0.9, 3.6): k.cyl("CarDark", (sx - 0.4, sy, 1.0), (sx + 0.4, sy, 1.0), 1.0, segs=22)
        k.box("Steel", (sx * 0.6, -2.0, 5.0), (0.4, 0.5, 9.6)); k.box("Steel", (sx * 0.5, -4.6, 0.5), (0.6, 4.8, 0.24), bevel=0.04)
    k.box("CarDark", (0, 1.2, 8.5), (4.0, 4.4, 0.3), bevel=0.08)
    for z in (1.4, 4, 7, 9.6): k.box("Steel", (0, -2.0, z), (2.6, 0.4, 0.4))
    k.col((0, 1, 4.2), (4.2, 7, 8.4)); k.pop()
    for x, y, on in ((-30, 0, True), (0, 0, False), (30, -10, True), (0, 22, True)):
        k.cyl("Rail", (x, y, H - 1.4), (x, y, H - 3.2), 0.06, segs=5); k.cyl("Steel", (x, y, H - 4.4), (x, y, H - 3.2), 1.7, segs=18, r2=0.5, cap=False); k.cyl("Lamp" if on else "LampOff", (x, y, H - 4.3), (x, y, H - 4.0), 1.1, segs=16)
        if on: k.anchor("light", (x, y, H - 6))
    debris(k, -48, 48, -28, 28, 60, big=8)
    for a in ((-49, 12, "Loot_Relief", 90), (-49, -10, "Loot_Duffel", 90), (49, -26, "Loot_AmmoCan", -90), (26, 28, "Loot_Relief", 180), (0, 27, "Loot_Duffel", 170)): loot(k, *a)
    for a in ((49, 22, "Loot_Safe", -90), (36, 29, "Loot_RifleCase", 180), (23, 28, "Loot_FirstAid", 180)): loot(k, a[0], a[1], a[2], a[3], mz + 0.1)
    for a in ((-20, 0), (10, 2), (-40, 10), (40, -4), (0, -24), (-26, 24), (40, 16)): spawn(k, *a)
    spawn(k, 42, 16, mz + 0.1)
    return k


PIECES.update({"HK_ServiceArea": service_area, "HK_GasStation": gas_station, "HK_Konbini": konbini, "HK_Motel": motel, "HK_Clinic": clinic, "HK_Checkpoint": checkpoint, "HK_Warehouse": warehouse})
CUT = ["CeilTile", "Grid", "Lamp", "LampOff", "Dark", "Roof"]
VIEWS = {n: [("_front", (-0.25, -1.0, 0.16), 0.62, []), ("_top", (0.02, -0.55, 1.0), 0.86, CUT + ["Concrete" if n not in ("HK_Checkpoint",) else "x", "Trim", "AC", "ACDark"])] for n in PIECES}

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["all"]
    build(PIECES, list(PIECES) if argv[0] == "all" else argv, VIEWS)
