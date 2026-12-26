# minigun3 - six-barrel rotary gun carried by hand (admin weapon, Dec 23 2026). Our own mesh, inches: X forward of the
# housing's rear face, Z above the barrel axis. Held from above: a rear loop handle with the trigger, a front bar.
# Dark barrels in three clamps (own group, it spins), grey housing, bright motor, olive ammo box with a feed chute.
# Groups: Barrels, Housing, Motor, Frame, Grip, Foregrip, Mag, Chute, Brass, Steel, Dark, Handle, End.
import bpy, math
from mathutils import Vector
CNAME = "Minigun"


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    import kit3; K = kit3.add_kinds(G)
    K["paint_box"] = dict(base=(0.060, 0.070, 0.036), wear=(0.30, 0.30, 0.29), metal=0, rough=0.58, edge=1.0, scratch=0.6, patch=0.9)
    K["heat"] = dict(base=(0.030, 0.029, 0.032), wear=(0.34, 0.30, 0.26), metal=1, rough=0.42, scratch=0.5, patch=0.5, mottle=0.5)
    E = G["ENV"]
    coll, clear_coll, marker = G["coll"], G["clear_coll"], G["marker"]
    cut, both, fuse, join, M = G["cut"], G["both"], G["fuse"], G["join"], G["M"]
    c = coll(CNAME, G["W"]); clear_coll(c)
    k = G["_kit"](c, GX=1.6, GZ=3.55)
    S, F, L, RV, VL, B, PIN, radial, u, Y, Zc = k.S, k.F, k.L, k.RV, k.VL, k.B, k.PIN, k.radial, k.u, k.Y, k.Zc
    HS, NI, AN = "cerakote_grey", "nitride", "anodized_blk"
    P3 = lambda X, Z, x=0.0: (u(x), Y(X), Zc(Z))

    # ---- barrels: six, stepped, with muzzle crowns; three clamps, a hub and a spider
    R = 1.02
    for i in range(6):
        a = math.radians(60 * i + 30); x, z = math.sin(a) * R, math.cos(a) * R
        b = L("BarrelsTube%d" % i, [(9.6, 0.40), (12.0, 0.40), (12.3, 0.335), (30.6, 0.300), (30.8, 0.345), (31.6, 0.345), (31.7, 0.30)], x=x, Z=z, mat="heat", segs=22)
        cut(b, L("t", [(30.0, 0.165), (32.5, 0.165)], x=x, Z=z, segs=16))
        L("DarkBarrel%d" % i, [(30.9, 0.162), (31.0, 0.162)], x=x, Z=z, mat="dark", bev=0.0, segs=14)
    for X, w in ((13.4, 0.55), (21.4, 0.55), (29.2, 0.80)):
        d = RV("BarrelsClamp", [(X, 0.42), (X, 1.46), (X + 0.08, 1.52), (X + w - 0.08, 1.52), (X + w, 1.46), (X + w, 0.42)], mat=NI, segs=48)
        cut(d, join([radial(B("t", (0.50, 1.6, 0.34), X + w / 2, 0.0), a, 1.50, 0.0) for a in range(0, 360, 60)]))
        for a in range(0, 360, 60): radial(B("BarrelsBolt", (0.17, 0.10, 0.17), X + w + 0.03, 0.0, mat="polished", bev=0.003), a + 30, 0.60, 0.0)
    L("BarrelsHub", [(9.4, 0.42), (30.4, 0.42), (30.6, 0.30)], mat=NI, segs=24)
    # ---- housing: turned drum with cooling slots, rear cover, bearing nose
    h = L("HsgDrum", [(0.0, 1.30), (0.15, 1.52), (1.1, 1.52), (1.25, 1.76), (6.6, 1.76), (6.8, 1.88), (8.4, 1.88), (8.6, 1.72), (9.7, 1.60), (9.85, 1.44)], mat=HS, segs=56)
    cut(h, join([radial(B("t", (0.34, 2.6, 0.30), 3.6, 0.0), a, 1.76, 0.0) for a in range(20, 360, 40)]))
    for X in (1.55, 6.15): RV("HsgBand", [(X, 1.70), (X, 1.84), (X + 0.35, 1.84), (X + 0.35, 1.70)], mat=NI, segs=56)
    ring_ = lambda a, r: dict(x=math.sin(math.radians(a)) * r, Z=math.cos(math.radians(a)) * r)
    for a in range(0, 360, 45): L("SteelHsgBolt", [(9.70, 0.12), (9.93, 0.12)], mat="polished", segs=8, bev=0.001, **ring_(a, 1.28))
    for a in range(0, 360, 60): L("SteelRearBolt", [(-0.08, 0.13), (0.10, 0.13)], mat="polished", segs=8, bev=0.001, **ring_(a + 15, 1.06))
    # a warning band and the maker's plate, so the drum is not one plain grey
    RV("HsgPlateBand", [(4.55, 1.75), (4.55, 1.785), (5.25, 1.785), (5.25, 1.75)], mat="paint_yellow", segs=56, bev=0.001)
    L("HsgRearCap", [(-0.45, 0.45), (-0.35, 0.62), (0.05, 0.62)], mat=AN, segs=32)
    # ---- electric motor on the left, gearbox, cable
    m_ = L("MotorCan", [(0.9, 0.62), (1.05, 0.86), (5.6, 0.86), (5.8, 0.70), (6.0, 0.40)], x=2.05, Z=1.25, mat="satin", segs=40)
    cut(m_, join([radial(B("t", (0.10, 3.4, 0.10), 3.2, 1.25), a, 0.86, 1.25, 2.05) for a in range(0, 360, 20)]))
    L("MotorCapR", [(0.55, 0.40), (0.62, 0.66), (0.98, 0.66)], x=2.05, Z=1.25, mat=AN, segs=32)
    S("HsgGear", [(5.7, 2.05, 0.4), (7.6, 2.05, 0.4), (7.6, 0.10, 0.4), (5.7, 0.10, 0.4)], 1.10, x=1.95, mat=HS, bev=0.008)
    E.sweep(G, "FrameCable", c, [P3(0.7, 1.3, 2.05), P3(-0.7, 1.7, 1.7), P3(-0.9, 2.9, 0.8), P3(-0.2, 3.5, 0.15)], u(0.13), mat=M("rubber"))
    # ---- carrying frame: two side rails over the drum, posts, rear loop handle with trigger, front bar
    for sx in (1, -1):
        S("FrameRail", [(-0.6, 2.15, 0.10), (9.4, 2.15, 0.10), (9.4, 2.60, 0.10), (-0.6, 2.60, 0.10)], 0.26, x=sx * 0.86, mat=AN, bev=0.004)
        for X in (0.6, 7.7): S("FramePost", [(X - 0.35, 1.35), (X + 0.35, 1.35), (X + 0.28, 2.30, 0.05), (X - 0.28, 2.30, 0.05)], 0.24, x=sx * 0.90, mat=AN, bev=0.004)
    for X in (-0.35, 4.2, 9.1): B("FrameTie", (1.96, 0.40, 0.36), X, 2.38, mat=AN, bev=0.004)
    # rear handle: rubber grip across the line of the gun, uprights, guard, trigger
    S("GripUprightR", [(-0.75, 2.45), (0.05, 2.45), (0.35, 3.60, 0.2), (0.35, 4.25, 0.25), (-0.40, 4.25, 0.25), (-0.40, 3.60, 0.3)], 0.62, mat="polymer_blk", bev=0.006)
    S("GripUprightF", [(3.60, 2.45), (4.50, 2.45), (4.10, 3.60, 0.2), (4.00, 4.25, 0.25), (3.25, 4.25, 0.25), (3.30, 3.60, 0.3)], 0.62, mat="polymer_blk", bev=0.006)
    g_ = S("GripBar", [(-0.35, 3.58, 0.25), (3.95, 3.40, 0.25), (3.95, 4.20, 0.30), (-0.35, 4.32, 0.30)], 0.90, mat="grip_stipple", bev=0.01, n=8)
    cut(g_, join([B("t", (1.2, 0.10, 0.10), 0.35 + 0.42 * i, 4.28) for i in range(8)]))
    S("SteelTrigger", [(2.55, 3.45), (2.95, 3.45), (3.05, 3.10, 0.08), (3.10, 2.80, 0.08), (2.90, 2.76, 0.05), (2.72, 3.05, 0.08)], 0.28, mat="tin_gold", bev=0.003)
    B("GripSwitch", (0.30, 0.55, 0.20), 3.70, 4.30, mat="paint_red", bev=0.006)
    # front bar for the other hand
    for sx in (1, -1): S("FrameFrontArm", [(8.6, 2.45), (9.5, 2.45), (9.9, 4.05, 0.15), (9.3, 4.05, 0.15)], 0.24, x=sx * 1.15, mat=AN, bev=0.004)
    PIN("AFGBar", 0.42, 2.10, 9.60, 3.98, mat="rubber_hogue", segs=30)
    for x in (-1.15, 1.15): PIN("AFGEnd", 0.50, 0.14, 9.60, 3.98, x=x * 1.12, mat="polished", segs=28)
    # ---- feeder on the right, chute of links, ammo box slung under the drum
    S("HsgFeeder", [(3.4, 0.95, 0.3), (7.4, 0.95, 0.3), (7.4, -1.75, 0.3), (3.4, -1.75, 0.3)], 1.25, x=-1.95, mat=HS, bev=0.008)
    for Z in (0.35, -0.95): PIN("SteelFeedPin", 0.16, 0.10, 6.9, Z, x=-2.60, mat="polished", segs=16)
    path = [(-2.0, -1.70), (-2.35, -2.30), (-2.45, -2.95), (-2.20, -3.55), (-1.70, -4.00)]
    for i in range(9):
        t = i / 8 * (len(path) - 1); j = min(int(t), len(path) - 2); f = t - j
        x = path[j][0] + (path[j + 1][0] - path[j][0]) * f; z = path[j][1] + (path[j + 1][1] - path[j][1]) * f
        an = math.atan2(path[j + 1][0] - path[j][0], -(path[j + 1][1] - path[j][1]))
        o = B("ChuteLink%d" % i, (1.05, 3.1, 0.24), 5.4, z, x=x, mat="steel" if i % 2 else NI, bev=0.004)
        o.rotation_euler = (0, -an, 0)
    bx = S("MagBox", [(1.2, -2.35, 0.25), (8.6, -2.35, 0.25), (8.6, -6.10, 0.30), (1.2, -6.10, 0.30)], 3.60, mat="paint_box", bev=0.012)
    for Z in (-3.3, -4.2, -5.1): S("MagRib", [(1.10, Z - 0.13, 0.06), (8.70, Z - 0.13, 0.06), (8.70, Z + 0.13, 0.06), (1.10, Z + 0.13, 0.06)], 3.72, mat="paint_box", bev=0.006)
    S("MagLid", [(1.05, -2.25, 0.08), (8.75, -2.25, 0.08), (8.75, -2.70, 0.08), (1.05, -2.70, 0.08)], 3.78, mat="paint_box", bev=0.006)
    for X in (2.6, 7.2):
        S("MagLatch", [(X - 0.35, -2.30, 0.06), (X + 0.35, -2.30, 0.06), (X + 0.35, -3.05, 0.10), (X - 0.35, -3.05, 0.10)], 0.10, x=1.94, mat="polished", bev=0.003)
        S("FrameStrap", [(X - 0.30, 1.0), (X + 0.30, 1.0), (X + 0.30, -2.35), (X - 0.30, -2.35)], 0.10, x=1.80, mat="fabric_black", bev=0.002)
        S("FrameStrapR", [(X - 0.30, 1.0), (X + 0.30, 1.0), (X + 0.30, -2.35), (X - 0.30, -2.35)], 0.10, x=-1.62, mat="fabric_black", bev=0.002)
    B("MagStripe", (0.03, 4.4, 0.42), 4.9, -3.75, x=1.815, mat="paint_yellow", bev=0.001)
    # rounds showing in the mouth of the feeder
    for i in range(5):
        L("BrassCase%d" % i, [(4.1, 0.0), (4.1, 0.17), (5.9, 0.17), (6.1, 0.11), (6.5, 0.10), (6.75, 0.0)], x=-2.64, Z=0.62 - 0.36 * i, mat="brass", segs=16, bev=0.0)

    marker("Handle", c, (0, 0, 0)); marker("End", c, (0, Y(31.75), Zc(0.0)), 0.05)
    groups = {"Barrels": ["Barrels"], "Housing": ["Hsg"], "Motor": ["Motor"], "Frame": ["Frame"], "Grip": ["Grip"], "Foregrip": ["AFG"], "Mag": ["Mag"], "Chute": ["Chute"], "Brass": ["Brass"],
              "Steel": ["Steel"], "Dark": ["Dark"], "Handle": ["Handle"], "End": ["End"]}
    if finish:
        return G["finish_hq"](c, groups, "Minigun.fbx", sub=sub, size=size, bake=bake)
    ms = [o for o in c.objects if o.type == 'MESH']
    return {"objects": len(ms), "tris": G["tris"](ms), "left": [o.name for o in ms if o.name.startswith("t")]}
