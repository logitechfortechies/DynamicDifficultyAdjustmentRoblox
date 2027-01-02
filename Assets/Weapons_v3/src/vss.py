# vss - VSS Vintorez style silenced marksman rifle (Alex's own, Jan 1 2027). Our own mesh. Inches, X forward of the receiver's
# rear face, Z above the bore. The receiver, cover and silencer come from val3, the 4 x 24 scope from svd; new: the open stock
# of layered birch with the grip in it, the round ribbed handguard, the ten-round magazine, the butt with its steel plate.
import jp3
CNAME = "VSS"


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    n = jp3.start(G, CNAME, GX=0.95, GZ=-3.10)
    K = G["KINDS"]
    K["silencer"] = dict(base=(0.052, 0.054, 0.058), wear=(0.30, 0.29, 0.27), metal=1, rough=0.55, scratch=0.45, patch=0.6, mottle=0.35)
    K["birch"] = dict(base=(0.185, 0.066, 0.024), wear=(0.40, 0.22, 0.10), metal=0, rough=0.34, grain=1.0, edge=0.7, mottle=0.5, patch=0.5)
    K["birch_d"] = dict(base=(0.075, 0.026, 0.012), wear=(0.24, 0.12, 0.06), metal=0, rough=0.36, grain=1.0, edge=0.5, mottle=0.4, patch=0.4)
    K["plum"] = dict(base=(0.060, 0.022, 0.019), wear=(0.20, 0.10, 0.08), metal=0, rough=0.42, mottle=0.5, edge=0.5, scratch=0.25)
    S, F, L, RV, VL, B, PIN, radial, cut, both, join, M = n.S, n.F, n.L, n.RV, n.VL, n.B, n.PIN, n.radial, n.cut, n.both, n.join, n.M
    NI, POL, AL, WD = "nitride", "polymer_blk", "jp_alu", "birch"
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
    # ---- handguard: round, hard polymer, upright ribs on both flanks, steel ring in front
    oct_ = [(-0.56, -1.24, 0.34), (0.56, -1.24, 0.34), (1.17, -0.68, 0.34), (1.17, 0.62, 0.34), (0.66, 1.15, 0.34), (-0.66, 1.15, 0.34), (-1.17, 0.62, 0.34), (-1.17, -0.68, 0.34)]
    hg = F("HgBody", oct_, 10.42, 16.60, mat=POL, bev=0.010, n=8)
    cut(hg, L("t", [(9.5, 1.02), (18.0, 1.02)], segs=52))
    cut(hg, join([S("t", [(X, 0.52, 0.10), (X + 0.24, 0.52, 0.10), (X + 0.24, -0.72, 0.10), (X, -0.72, 0.10)], 0.13, x=sx * 1.19) for sx in (1, -1) for X in [11.05 + 0.46 * i for i in range(12)]]))
    for X0, X1 in ((10.34, 10.62), (16.48, 16.86)):
        r_ = F("HgBand", [(x * 1.03, z * 1.03, r) for x, z, r in oct_], X0, X1, mat=NI, bev=0.006, n=8); cut(r_, L("t", [(9.5, 1.01), (18.0, 1.01)], segs=52))
    PIN("HgPin", 0.10, 2.44, 16.66, -0.66, mat="steel", segs=16)
    S("HgSling", [(15.6, -1.18, 0.05), (16.5, -1.18, 0.05), (16.4, -1.66, 0.12), (15.7, -1.66, 0.12)], 0.16, mat="steel", bev=0.004)
    cut(n.c.objects["HgSling"], S("t", [(15.82, -1.30, 0.05), (16.28, -1.30, 0.05), (16.24, -1.54, 0.08), (15.86, -1.54, 0.08)], 0.6))
    # ---- the stock: layered birch, one piece with the grip in it, a big window, steel plate and rubber butt
    F("StockTang", [(-0.58, -1.50, 0.14), (0.58, -1.50, 0.14), (0.56, 0.20, 0.16), (-0.56, 0.20, 0.16)], -0.70, 0.04, mat=NI, bev=0.010)
    out = [(0.00, -1.52, 0.08), (2.02, -1.60, 0.12), (1.66, -2.40, 0.9), (1.40, -4.00, 0.9), (1.10, -5.05, 0.55), (-0.60, -5.10, 0.60), (-1.30, -4.42, 1.1), (-2.55, -3.84, 1.8),
           (-10.40, -4.78, 0.35), (-10.62, -0.10, 0.25), (-9.6, 0.06, 0.8), (-2.4, -0.02, 1.4), (-0.68, 0.12, 0.15), (-0.66, -1.40, 0.08)]
    win = [(-1.05, -1.02, 0.30), (-8.75, -0.98, 0.50), (-8.95, -3.62, 0.50), (-2.75, -2.92, 0.75), (-1.38, -3.12, 0.60), (-0.48, -2.10, 0.60)]
    sec = [(-0.50, -5.5, 0.42), (0.50, -5.5, 0.42), (0.71, -3.2, 1.6), (0.66, 0.30, 0.52), (-0.66, 0.30, 0.52), (-0.71, -3.2, 1.6)]
    sb = S("StockBody", out, 1.42, mat=WD, bev=0.045, n=14)
    both(sb, F("t", sec, -12.0, 3.0, n=14))
    cut(sb, S("t", win, 2.6, n=10))
    # the glue lines of the layers: thin dark seams along both flanks
    for sx in (1, -1):
        for zz_ in (-0.36, -0.66):
            S("SeamA", [(-1.0, zz_ + 0.014), (-10.2, zz_ - 0.02), (-10.2, zz_ - 0.045), (-1.0, zz_ - 0.012)], 0.030, x=sx * (0.665 if zz_ > -0.5 else 0.672), mat="birch_d", bev=0.0)
        S("SeamB", [(-3.1, -3.42), (-10.1, -4.16), (-10.1, -4.19), (-3.1, -3.45)], 0.030, x=sx * 0.655, mat="birch_d", bev=0.0)
        S("StockPanel", [(1.42, -2.3, 0.25), (1.02, -4.2, 0.25), (-0.42, -4.35, 0.25), (-0.10, -2.9, 0.35), (0.50, -2.1, 0.25)], 0.08, x=sx * 0.690, mat=M("birch", checker=24.0), bev=0.006)
        PIN("StockScrew", 0.17, 0.08, -9.55, -2.35, x=sx * 0.675, mat="steel", segs=20)
    PIN("StockBolt", 0.15, 1.40, -0.34, -0.72, mat="steel", segs=18)
    S("StockPlate", [(-10.42, 0.04, 0.10), (-10.72, 0.00, 0.10), (-10.84, -2.4, 1.5), (-10.64, -4.84, 0.14), (-10.34, -4.84, 0.10), (-10.52, -2.4, 1.5)], 1.30, mat=NI, bev=0.010, n=8)
    pd = S("RubberPad", [(-10.66, 0.02, 0.10), (-11.16, -0.08, 0.18), (-11.40, -2.4, 1.5), (-11.18, -4.72, 0.18), (-10.58, -4.82, 0.10), (-10.76, -2.4, 1.5)], 1.26, mat="rubber", bev=0.012, n=8)
    cut(pd, join([B("t", (1.5, 0.26, 0.08), -11.36, -0.42 - 0.40 * i) for i in range(11)]))
    # ---- ten-round magazine: short, straight, three ribs, steel floor
    zs = [-1.20, -1.7, -2.2, -2.7, -3.10]
    def mx(Z): return 6.18 + 0.030 * (Z + 1.4) ** 2
    S("MagBody", [(mx(z) + 1.14, z) for z in zs] + [(mx(z) - 1.14, z) for z in reversed(zs)], 0.88, mat="plum", bev=0.012)
    for sx in (1, -1):
        for d in (-0.62, 0.0, 0.62): S("MagRib", [(mx(z) + d + 0.10, z) for z in zs[1:]] + [(mx(z) + d - 0.10, z) for z in reversed(zs[1:])], 0.06, x=sx * 0.455, mat="plum", bev=0.004)
    S("MagFloor", [(mx(-3.1) + 1.22, -3.08, 0.05), (mx(-3.1) + 1.25, -3.30, 0.07), (mx(-3.1) - 1.19, -3.30, 0.07), (mx(-3.1) - 1.22, -3.08, 0.05)], 1.00, mat="parker", bev=0.006)
    # ---- the scope on its side rail: left side, over the receiver, a little left of the bore
    S("OpticRail", [(3.4, -0.52, 0.05), (7.2, -0.52, 0.05), (7.2, -0.12, 0.05), (3.4, -0.12, 0.05)], 0.16, x=0.70, mat=NI, bev=0.006)
    S("OpticFoot", [(3.7, -0.62, 0.08), (6.9, -0.62, 0.08), (6.7, 0.30, 0.10), (6.3, 1.90, 0.20), (4.4, 1.90, 0.20), (3.9, 0.30, 0.10)], 0.26, x=0.90, mat=AL, bev=0.010); S("OpticLock", [(4.1, -0.66, 0.06), (5.7, -0.66, 0.06), (5.6, -0.98, 0.10), (4.3, -0.98, 0.10)], 0.30, x=0.92, mat="steel", bev=0.006)
    S("OpticBridge", [(4.2, 1.70, 0.12), (6.5, 1.70, 0.12), (6.5, 2.18, 0.14), (4.2, 2.18, 0.14)], 0.94, x=0.60, mat=AL, bev=0.010)
    OZ = 2.62; OX = 0.26
    tb = L("OpticTube", [(-1.30, 0.56), (-1.20, 0.62), (0.70, 0.62), (0.90, 0.56), (3.3, 0.54), (3.7, 0.50), (7.4, 0.50), (7.9, 0.60), (8.4, 0.66), (10.9, 0.66), (11.0, 0.62)], Z=OZ, x=OX, mat=AL, segs=44); cut(tb, L("t", [(-1.5, 0.48), (-0.4, 0.48)], Z=OZ, x=OX, segs=36)); cut(tb, L("t", [(9.9, 0.54), (11.3, 0.54)], Z=OZ, x=OX, segs=36))
    L("LensOc", [(-0.62, 0.47), (-0.56, 0.47)], Z=OZ, x=OX, mat="glass_dark", bev=0.0, segs=32); L("LensObj", [(10.25, 0.53), (10.31, 0.53)], Z=OZ, x=OX, mat="glass_dark", bev=0.0, segs=32)
    RV("RubberEye", [(-2.55, 0.52), (-2.55, 0.70), (-2.2, 0.74), (-1.9, 0.64), (-1.6, 0.74), (-1.3, 0.66), (-1.0, 0.70), (-0.6, 0.70), (-0.6, 0.61), (-1.2, 0.60)], Z=OZ, x=OX, mat="rubber", segs=40)
    S("OpticTurretB", [(4.4, OZ - 0.40, 0.10), (6.2, OZ - 0.40, 0.10), (6.2, OZ + 0.62, 0.16), (4.4, OZ + 0.62, 0.16)], 1.12, x=OX, mat=AL, bev=0.010); dr = VL("OpticDrum", [(OZ + 0.60, 0.44), (OZ + 0.72, 0.52), (OZ + 1.08, 0.52), (OZ + 1.16, 0.44)], 5.3, x=OX, mat=AL, segs=34)
    PIN("OpticDrumS", 0.48, 0.40, 5.3, OZ, x=OX - 0.74, mat=AL, segs=32); L("OpticLamp", [(6.6, 0.22), (7.6, 0.22), (7.8, 0.16)], Z=OZ - 0.62, x=OX + 0.30, mat=AL, segs=20); PIN("OpticBatt", 0.24, 0.44, 3.2, OZ - 0.52, x=OX + 0.3, mat=AL, segs=22)
    jp3.mark(n, "TxtA", "9 x 39", 8.6, -0.72, 0.655, 0.18); jp3.mark(n, "TxtB", "No. 77 0001", 1.2, -1.22, 0.655, 0.14); jp3.mark(n, "TxtC", "4 x 24", 9.4, OZ, OX + 0.665, 0.24)
    jp3.mounts(n, under=(13.4, -1.27), side=(14.6, -0.05, 1.18))
    jp3.ends(n, 23.62)
    return jp3.finish(n, {"Receiver": "Rcv", "Cover": "Cover", "Bolt": "Bolt", "Silencer": "Sil", "Handguard": "Hg", "Stock": ["Stock", "Seam"], "Rubber": "Rubber", "Mag": "Mag",
                          "Optic": "Optic", "Lens": "Lens", "Dark": "Dark", "Text": "Txt"}, "VSS.fbx", finish, bake, size, sub)
