# val3 - AS VAL style integrally silenced rifle (admin weapon, Dec 23 2026). Our own mesh, inches: X forward of the
# receiver's rear face, Z above the bore. Black nitride metal, fat grey silencer, plum bakelite magazine, black
# polymer furniture, skeleton folding stock with a tape cheek wrap, side-mounted scope with a rubber eyecup, a short
# rail with a vertical foregrip. Groups: Receiver, Cover, Bolt, Silencer, Handguard, Grip, Stock, Rubber, Wrap, Mag,
# Optic, Lens, Rail, Dark, Handle, End.
import bpy, math
CNAME = "ASVAL"


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    import kit3; K = kit3.add_kinds(G)
    K["silencer"] = dict(base=(0.052, 0.054, 0.058), wear=(0.30, 0.29, 0.27), metal=1, rough=0.55, scratch=0.45, patch=0.6, mottle=0.35)
    K["wrap_khaki"] = dict(base=(0.095, 0.080, 0.050), wear=(0.30, 0.27, 0.20), metal=0, rough=0.92, weave=1.0, edge=0.3)
    K["plum"] = dict(base=(0.075, 0.026, 0.022), wear=(0.21, 0.10, 0.08), metal=0, rough=0.42, mottle=0.5, edge=0.5, scratch=0.25)
    E = G["ENV"]
    coll, clear_coll, marker = G["coll"], G["clear_coll"], G["marker"]
    cut, both, fuse, join, M = G["cut"], G["both"], G["fuse"], G["join"], G["M"]
    c = coll(CNAME, G["W"]); clear_coll(c)
    k = G["_kit"](c, GX=0.95, GZ=-3.25)
    S, F, L, RV, VL, B, PIN, radial, u, Y, Zc = k.S, k.F, k.L, k.RV, k.VL, k.B, k.PIN, k.radial, k.u, k.Y, k.Zc
    NI, POL, AN = "nitride", "polymer_blk", "anodized_blk"

    # ---- stamped receiver: folded sheet, raised ribs, rivets, magazine well lips
    rc = S("RcvBody", [(0.0, 0.18), (10.3, 0.18), (10.3, -1.35, 0.10), (9.4, -1.62, 0.15), (0.35, -1.62, 0.20), (0.0, -1.30, 0.15)], 1.30, mat=NI, bev=0.005)
    both(rc, F("t", [(-0.65, -1.70, 0.10), (0.65, -1.70, 0.10), (0.65, 0.30), (-0.65, 0.30)], -0.5, 10.8))
    cut(rc, B("t", (0.60, 2.55, 0.62), 6.45, 0.02, x=-0.55))
    cut(rc, B("t", (0.92, 2.60, 1.2), 6.20, -1.75))
    for sx in (1, -1):
        S("RcvRib", [(1.2, -0.30, 0.10), (4.6, -0.30, 0.10), (4.6, -0.52, 0.10), (1.2, -0.52, 0.10)], 0.07, x=sx * 0.655, mat=NI, bev=0.002)
        S("RcvLip", [(4.75, -1.20, 0.12), (7.65, -1.20, 0.12), (7.55, -1.95, 0.08), (4.85, -1.95, 0.08)], 0.10, x=sx * 0.60, mat=NI, bev=0.003)
        for X, Z in ((0.45, -0.95), (0.95, -1.38), (3.85, -1.38), (4.35, -0.95), (8.35, -0.45), (8.35, -1.25), (9.75, -0.25), (9.75, -1.10)):
            PIN("RcvRivet", 0.095, 0.05, X, Z, x=sx * 0.67, mat="parker", segs=14)
    PIN("RcvPinT", 0.075, 1.38, 2.75, -1.02, mat="steel", segs=12)
    PIN("RcvPinH", 0.075, 1.38, 1.75, -0.82, mat="steel", segs=12)
    tg = S("RcvGuard", [(1.95, -1.58), (4.85, -1.58), (4.85, -2.10, 0.12), (4.45, -2.62, 0.35), (2.55, -2.62, 0.30), (1.95, -2.05, 0.20)], 0.44, mat=NI)
    cut(tg, S("t", [(2.18, -1.45), (4.65, -1.45), (4.65, -2.05, 0.10), (4.32, -2.44, 0.26), (2.68, -2.44, 0.22), (2.18, -2.00, 0.14)], 1.0))
    S("RcvTrigger", [(2.95, -1.50), (3.25, -1.50), (3.32, -1.85, 0.08), (3.42, -2.25, 0.10), (3.32, -2.33, 0.04), (3.18, -2.18, 0.08), (3.05, -1.85, 0.10)], 0.24, mat="polished", bev=0.003)
    S("RcvMagCatch", [(4.62, -1.60), (4.90, -1.60), (4.86, -2.20, 0.06), (4.62, -2.35, 0.06)], 0.40, mat="steel", bev=0.002)
    # long safety lever on the right, its stop notch, the charging handle
    S("RcvSafety", [(1.55, -0.62, 0.14), (2.05, -0.50, 0.10), (5.10, -0.20, 0.05), (5.45, -0.32, 0.06), (5.45, -0.52, 0.06), (2.10, -0.92, 0.12), (1.55, -0.90, 0.14)], 0.07, x=-0.72, mat="parker", bev=0.002)
    PIN("RcvSafetyAx", 0.20, 0.12, 1.80, -0.75, x=-0.74, mat="steel", segs=20)
    B("RcvSafetyTab", (0.20, 0.35, 0.10), 5.30, -0.42, x=-0.82, mat="parker", bev=0.003)
    # ---- dust cover: round-backed, two pressed ribs, rear button
    cv = F("CoverTop", [(-0.62, 0.12), (0.62, 0.12), (0.62, 0.55, 0.10), (0.42, 1.00, 0.32), (-0.42, 1.00, 0.32), (-0.62, 0.55, 0.10)], 0.10, 9.10, mat=NI, bev=0.004, n=8)
    cut(cv, B("t", (0.60, 2.55, 0.95), 6.45, 0.40, x=-0.60))
    for X in (1.8, 3.6): F("CoverRib", [(-0.645, 0.15), (0.645, 0.15), (0.645, 0.57, 0.10), (0.435, 1.03, 0.32), (-0.435, 1.03, 0.32), (-0.645, 0.57, 0.10)], X, X + 0.32, mat=NI, bev=0.003, n=8)
    L("CoverButton", [(-0.10, 0.12), (-0.04, 0.15), (0.14, 0.15)], Z=0.52, mat="steel", segs=16, bev=0.001)
    # ---- bolt: bright carrier in the port, charging handle on the right
    L("BoltCarrier", [(4.9, 0.44), (7.9, 0.44)], Z=0.42, mat="satin", segs=28)
    B("BoltExtractor", (0.05, 0.60, 0.14), 7.45, 0.50, x=-0.44, mat="polished", bev=0.001)
    S("BoltHandleRoot", [(7.05, 0.22, 0.05), (7.55, 0.22, 0.05), (7.55, 0.52, 0.05), (7.05, 0.52, 0.05)], 0.50, x=-0.82, mat="parker", bev=0.003)
    PIN("BoltKnob", 0.19, 0.55, 7.30, 0.40, x=-1.22, mat="parker", segs=18)
    # ---- trunnion collar and the silencer: a fat tube, stepped rear sleeve, three seam rings, chamfered front cap
    F("RcvTrunnion", [(-0.60, -0.95, 0.08), (0.60, -0.95, 0.08), (0.60, 0.60, 0.10), (0.40, 0.92, 0.20), (-0.40, 0.92, 0.20), (-0.60, 0.60, 0.10)], 9.10, 10.75, mat=NI, bev=0.004, n=6)
    L("SilSleeve", [(10.70, 0.86), (10.85, 0.94), (12.10, 0.94), (12.25, 0.98)], mat=NI, segs=48)
    sil = L("SilTube", [(12.20, 0.985), (22.85, 0.985), (23.05, 0.92)], mat="silencer", segs=56)
    for X in (12.55, 17.30, 21.95): RV("SilRing", [(X, 0.96), (X, 1.030), (X + 0.10, 1.045), (X + 0.24, 1.045), (X + 0.34, 1.030), (X + 0.34, 0.96)], mat=NI, segs=56)
    cap = L("SilCap", [(23.02, 0.90), (23.35, 0.90), (23.55, 0.74), (23.60, 0.34)], mat=NI, segs=48)
    cut(cap, L("t", [(22.5, 0.235), (24.0, 0.235)], segs=24))
    cut(cap, join([radial(B("t", (0.16, 0.5, 0.20), 23.42, 0.0), a, 0.88, 0.0) for a in range(0, 360, 45)]))
    L("DarkBore", [(23.20, 0.232), (23.30, 0.232)], mat="dark", bev=0.0, segs=24)
    PIN("SilLatch", 0.13, 0.20, 11.45, -0.55, x=-0.80, mat="steel", segs=16)
    # sights on the silencer
    S("SilRear", [(17.75, 0.92), (19.10, 0.92), (19.10, 1.18, 0.06), (18.10, 1.36, 0.08), (17.75, 1.30, 0.05)], 0.42, mat=NI, bev=0.003)
    B("SilRearSlide", (0.62, 0.30, 0.16), 18.35, 1.30, mat="steel", bev=0.002)
    fs = S("SilFront", [(20.20, 0.92), (21.55, 0.92), (21.30, 1.62, 0.06), (20.55, 1.62, 0.06)], 0.46, mat=NI, bev=0.003)
    cut(fs, L("t", [(20.0, 0.17), (22.0, 0.17)], Z=1.45, segs=20))
    VL("SilPost", [(1.25, 0.05), (1.50, 0.045)], 20.95, mat="polished", segs=10)
    # ---- handguard (Dec 24): an eight-sided sleeve right round the silencer, long vents, rails on three sides
    oct_ = [(-0.62, -1.62, 0.12), (0.62, -1.62, 0.12), (1.36, -0.78, 0.16), (1.36, 0.52, 0.16), (0.74, 1.22, 0.12), (-0.74, 1.22, 0.12), (-1.36, 0.52, 0.16), (-1.36, -0.78, 0.16)]
    hg = F("HgBody", oct_, 10.42, 17.40, mat=POL, bev=0.008, n=5)
    cut(hg, L("t", [(9.5, 1.02), (18.0, 1.02)], segs=52))
    for X0, X1 in ((10.36, 10.72), (17.10, 17.46)):
        r_ = F("HgBand", [(x * 1.035, z * 1.03 - 0.005, r) for x, z, r in oct_], X0, X1, mat=NI, bev=0.004, n=5); cut(r_, L("t", [(9.5, 1.01), (18.0, 1.01)], segs=52))
    # vents: three long slots on each flank, two on each upper shoulder
    cut(hg, join([S("t", [(X, 0.18, 0.13), (X + 1.45, 0.18, 0.13), (X + 1.45, -0.42, 0.13), (X, -0.42, 0.13)], 0.8, x=sx * 1.36) for sx in (1, -1) for X in (11.05, 13.18, 15.31)]))
    cut(hg, join([B("t", (0.18, 0.13, 1.0), X, -1.05, x=sx * 1.28) for sx in (1, -1) for X in [11.0 + 0.36 * i for i in range(17)]]))
    for sx in (1, -1):
        for X in (10.95, 16.90): PIN("HgScrew", 0.12, 0.07, X, -0.10, x=sx * 1.37, mat="steel", segs=18)
    import jp3
    n = jp3.NS(**vars(k)); n.G, n.c, n.k, n.cut, n.join, n.M = G, c, k, cut, join, M
    jp3.rail(n, "RailTop", 10.80, 17.00, 1.20, mat=AN)
    jp3.rail(n, "RailBase", 11.00, 16.90, -1.60, mat=AN)
    for o in [o for o in c.objects if o.name.startswith("RailBase")]:   # hangs below: turn it over
        for v in o.data.vertices: v.co.z = 2 * Zc(-1.60) - v.co.z
        o.data.flip_normals()
    # ---- pistol grip (Dec 24): full size, palm swell, finger flutes, checkered sides, thumb shelf, screwed cap
    zs_ = (-1.50, -1.80, -2.20, -2.60, -3.00, -3.40, -3.80, -4.20, -4.60, -5.00, -5.35)
    fr_ = [(-1.50, 2.62), (-2.2, 2.42), (-3.2, 1.98), (-4.4, 1.50), (-5.35, 1.22)]
    rr_ = [(-1.50, 0.18), (-2.0, -0.05), (-2.7, -0.42), (-3.6, -0.88), (-4.6, -1.28), (-5.35, -1.42)]
    hw_ = [(-1.50, 0.60), (-2.1, 0.68), (-3.0, 0.76), (-3.9, 0.76), (-4.8, 0.72), (-5.35, 0.70)]
    jp3_ = __import__("jp3"); n2 = jp3_.NS(**vars(k)); n2.G, n2.c, n2.k, n2.cut, n2.join, n2.M, n2.loft_plan = G, c, k, cut, join, M, G["loft_plan"]
    gp = jp3_.grip(n2, "GripBody", zs_, fr_, rr_, hw_, mat=POL, flutes=(-2.45, -3.05, -3.65), cap=POL)
    for sx in (1, -1):
        S("GripPanel", [(0.75, -2.05, 0.25), (1.95, -2.20, 0.25), (1.35, -3.70, 0.4), (0.85, -4.95, 0.25), (-0.80, -4.85, 0.25), (-0.15, -3.20, 0.5)], 0.10, x=sx * 0.725, mat=M("grip_stipple", checker=26.0), bev=0.004)
        PIN("GripScrew", 0.14, 0.06, 0.25, -3.65, x=sx * 0.785, mat="steel", segs=18)
    # ---- magazine: plum bakelite, slight curve, reinforcing ribs, steel lips and floor
    def mx(Z): return 6.18 + 0.030 * (Z + 1.4) ** 2 * 0.9
    zs = [-1.20, -1.9, -2.6, -3.3, -4.0, -4.7, -5.35]
    front = [(mx(z) + 1.14, z) for z in zs]; back = [(mx(z) - 1.14, z) for z in reversed(zs)]
    mg = S("MagBody", front + back, 0.86, mat="plum", bev=0.006)
    for sx in (1, -1):
        for d in (-0.62, 0.0, 0.62):
            S("MagRib", [(mx(z) + d + 0.10, z) for z in zs[2:-1]] + [(mx(z) + d - 0.10, z) for z in reversed(zs[2:-1])], 0.06, x=sx * 0.445, mat="plum", bev=0.003)
    S("MagFloor", [(mx(-5.3) + 1.22, -5.32, 0.05), (mx(-5.3) + 1.26, -5.52, 0.06), (mx(-5.3) - 1.18, -5.52, 0.06), (mx(-5.3) - 1.22, -5.32, 0.05)], 0.98, mat="parker", bev=0.003)
    # ---- skeleton stock: hinge block, two tubes, brace, curved butt plate
    ST = "nitride"
    S("StockHinge", [(-0.70, 0.15, 0.08), (0.05, 0.15), (0.05, -1.45), (-0.70, -1.45, 0.12)], 1.16, mat=ST, bev=0.005)
    VL("StockHingePin", [(-1.55, 0.17), (0.28, 0.17)], -0.42, x=0.56, mat="steel", segs=18)
    P3 = lambda X, Z, x=0.0: (u(x), Y(X), Zc(Z))
    E.sweep(G, "StockTubeT", c, [P3(-0.55, -0.12), P3(-3.0, -0.12), P3(-6.5, -0.18), P3(-9.35, -0.28)], u(0.215), mat=M(ST), kind="POLY")
    E.sweep(G, "StockTubeB", c, [P3(-0.55, -1.22), P3(-1.4, -1.32), P3(-5.0, -2.85), P3(-9.05, -4.25)], u(0.200), mat=M(ST), kind="POLY")
    E.sweep(G, "StockBrace", c, [P3(-5.55, -0.20), P3(-5.95, -3.10)], u(0.145), mat=M(ST), kind="POLY")
    S("StockButt", [(-9.05, 0.20, 0.15), (-9.55, 0.10, 0.15), (-9.72, -2.10, 0.9), (-9.50, -4.55, 0.18), (-8.95, -4.60, 0.15), (-9.28, -2.10, 0.9)], 0.94, mat=ST, bev=0.006, n=8)
    pad = S("RubberPad", [(-9.52, 0.16, 0.12), (-9.95, 0.04, 0.16), (-10.10, -2.10, 0.9), (-9.88, -4.55, 0.16), (-9.46, -4.58, 0.12), (-9.68, -2.10, 0.9)], 1.02, mat="rubber", bev=0.006, n=8)
    cut(pad, join([B("t", (1.3, 0.22, 0.07), -10.02, -0.45 - 0.42 * i) for i in range(10)]))
    # tape and cord cheek wrap
    L("WrapCheek", [(-7.9, 0.30), (-7.8, 0.36), (-4.6, 0.36), (-4.5, 0.30)], Z=-0.20, mat=M("wrap_khaki", ribs=9.0), segs=28)
    for X in (-7.55, -4.95): RV("WrapCord", [(X, 0.34), (X + 0.03, 0.41), (X + 0.17, 0.41), (X + 0.20, 0.34)], Z=-0.20, mat="fabric_black", segs=28)
    # ---- side rail, bracket and scope
    B("OpticRailPlate", (0.10, 3.9, 0.62), 4.2, -0.62, x=0.71, mat=NI, bev=0.003)
    S("OpticJaw", [(2.55, -0.32, 0.06), (5.75, -0.32, 0.06), (5.75, -0.98, 0.10), (2.55, -0.98, 0.10)], 0.30, x=0.88, mat=AN, bev=0.004)
    S("OpticLever", [(2.75, -0.55, 0.08), (4.35, -0.62, 0.08), (4.35, -0.86, 0.10), (2.75, -0.82, 0.08)], 0.10, x=1.08, mat="polished", bev=0.003)
    br = S("OpticArm", [(2.90, -0.40), (5.40, -0.40), (5.10, 1.50, 0.2), (4.95, 1.95), (3.35, 1.95), (3.20, 1.50, 0.2)], 0.24, x=0.86, mat=AN, bev=0.004)
    cut(br, S("t", [(3.45, 0.10, 0.12), (4.85, 0.10, 0.12), (4.70, 1.25, 0.12), (3.60, 1.25, 0.12)], 0.6, x=0.86))
    S("OpticShelf", [(3.35, 1.72, 0.05), (4.95, 1.72, 0.05), (4.95, 1.98, 0.05), (3.35, 1.98, 0.05)], 1.10, x=0.42, mat=AN, bev=0.004)
    OZ = 2.55
    tb = L("OpticTube", [(-0.60, 0.70), (-0.45, 0.74), (0.75, 0.74), (0.95, 0.58), (5.60, 0.58), (6.10, 0.86), (8.45, 0.90), (8.60, 0.84)], Z=OZ, mat=AN, segs=44)
    cut(tb, L("t", [(-0.8, 0.56), (0.3, 0.56)], Z=OZ, segs=32)); cut(tb, L("t", [(6.9, 0.72), (9.0, 0.72)], Z=OZ, segs=32))
    S("OpticBody", [(2.85, 1.92, 0.10), (5.05, 1.92, 0.10), (5.05, 3.18, 0.20), (2.85, 3.18, 0.20)], 1.24, mat=AN, bev=0.006)
    for nm, X in (("OpticDrumT", 3.95),):
        dr = VL(nm, [(3.15, 0.44), (3.28, 0.50), (3.70, 0.50), (3.78, 0.42)], X, mat="satin", segs=30)
        cut(dr, join([B("t", (0.06, 0.06, 0.40), X, 3.50, x=0.0) for _ in (0,)]))
    PIN("OpticDrumS", 0.46, 0.42, 3.95, OZ, x=-0.82, mat="satin", segs=30)
    PIN("OpticDrumCap", 0.36, 0.10, 3.95, OZ, x=-1.05, mat=AN, segs=24)
    B("OpticBattery", (0.40, 1.30, 0.42), 1.95, OZ - 0.62, mat=AN, bev=0.005)
    L("RubberEye", [(-2.05, 0.80), (-1.95, 0.88), (-1.35, 0.80), (-0.55, 0.78), (-0.35, 0.76)], Z=OZ, mat="rubber", segs=40)
    cut(c.objects["RubberEye"], L("t", [(-2.3, 0.62), (-0.2, 0.62)], Z=OZ, segs=32))
    cut(c.objects["RubberEye"], join([G["revolve"]("t", c, [(Y(X), u(0.74)), (Y(X), u(0.95)), (Y(X + 0.10), u(0.95)), (Y(X + 0.10), u(0.74))], 32, x=0.0, z=Zc(OZ)) for X in (-1.55, -1.25, -0.95)]))
    L("LensObj", [(7.30, 0.70), (7.36, 0.70)], Z=OZ, mat="glass_dark", bev=0.0, segs=36)
    L("LensOc", [(-0.30, 0.55), (-0.24, 0.55)], Z=OZ, mat="glass_dark", bev=0.0, segs=32)

    marker("Handle", c, (0, 0, 0)); marker("End", c, (0, Y(23.62), Zc(0.0)), 0.05)
    groups = {"Receiver": ["Rcv"], "Cover": ["Cover"], "Bolt": ["Bolt"], "Silencer": ["Sil"], "Handguard": ["Hg"], "Grip": ["Grip"], "Stock": ["Stock"], "Rubber": ["Rubber"], "Wrap": ["Wrap"],
              "Mag": ["Mag"], "Optic": ["Optic"], "Lens": ["Lens"], "Rail": ["Rail"], "Dark": ["Dark"], "Handle": ["Handle"], "End": ["End"]}
    # attachment points (the grip, light and other sights are separate parts now, attach3)
    n.marker = marker
    jp3.mounts(n, sight=(12.6, 1.54), under=(13.42, -1.94), side=(15.6, 0.0, 1.40))
    return jp3.finish(n, groups, "ASVAL.fbx", finish, bake, size, sub)
