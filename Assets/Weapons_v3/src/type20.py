# type20 - Howa Type 20 style 5.56 mm rifle (JGSDF, Dec 24 2026). Our own mesh, inches: X forward of the receiver's rear
# face, Z above the bore. One-piece flat-sided upper that runs on as the handguard, long top rail, polymer lower with a
# flared well, telescoping stock with cheek riser, slanted pistol grip, three-prong flash hider. Attachments are separate
# (attach3.py): this gun carries the mounts and its own flip-up sights.
import jp3
CNAME = "Type20"


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    n = jp3.start(G, CNAME, GX=0.95, GZ=-3.45)
    S, F, L, RV, VL, B, PIN, radial, cut, both, join = n.S, n.F, n.L, n.RV, n.VL, n.B, n.PIN, n.radial, n.cut, n.both, n.join
    ST, AL, PO, PG, BR = "jp_steel", "jp_alu", "jp_poly", "jp_polyg", "jp_bright"
    # ---- upper: one flat-sided extrusion from the stock to the end of the handguard
    up = [(-0.66, -0.62, 0.06), (0.66, -0.62, 0.06), (0.74, -0.20, 0.10), (0.74, 0.42, 0.12), (0.50, 0.98, 0.14), (-0.50, 0.98, 0.14), (-0.74, 0.42, 0.12), (-0.74, -0.20, 0.10)]
    rc = F("RcvUpper", up, 0.0, 9.55, mat=AL, bev=0.006, n=5)
    cut(rc, B("t", (0.60, 2.70, 0.74), 5.70, 0.12, x=-0.66))                                   # ejection port
    cut(rc, B("t", (1.02, 9.0, 0.95), 4.4, -0.20))                                             # hollow
    F("RcvUpperCore", [(-0.50, -0.60), (0.50, -0.60), (0.50, 0.30), (-0.50, 0.30)], 0.05, 4.2, mat="dark", bev=0.0)
    for sx in (1, -1):
        cut(rc, S("t", [(6.95, 0.18, 0.09), (9.80, 0.18, 0.09), (9.80, 0.44, 0.09), (6.95, 0.44, 0.09)], 0.5, x=sx * 0.70))   # handle slot
        cut(rc, S("t", [(0.55, -0.36, 0.08), (3.70, -0.36, 0.08), (3.55, 0.22, 0.12), (0.70, 0.22, 0.12)], 0.10, x=sx * 0.76))   # milled panel
    S("RcvDeflector", [(4.02, -0.22, 0.05), (4.34, -0.22, 0.05), (4.34, 0.40, 0.05), (4.02, 0.24, 0.05)], 0.20, x=-0.80, mat=AL, bev=0.004)
    for X in (0.35, 3.95): jp3.screw(n, "RcvScrewA", X, 0.55, -0.72, 0.085); jp3.screw(n, "RcvScrewB", X, 0.55, 0.72, 0.085)
    S("RcvBack", [(-0.32, 0.86, 0.10), (0.02, 0.92), (0.02, -0.62), (-0.32, -0.55, 0.10)], 1.30, mat=ST, bev=0.005)
    # ---- handguard: the same section, deeper, vents and slots on the flanks, heat shield ribs under it
    hgp = [(-0.60, -1.22, 0.16), (0.60, -1.22, 0.16), (0.80, -0.70, 0.14), (0.77, 0.44, 0.12), (0.52, 0.98, 0.14), (-0.52, 0.98, 0.14), (-0.77, 0.44, 0.12), (-0.80, -0.70, 0.14)]
    hg = F("HgBody", hgp, 9.60, 17.60, mat=AL, bev=0.006, n=5)
    cut(hg, L("t", [(9.0, 0.52), (18.2, 0.52)], segs=36))
    cut(hg, join([S("t", [(X, -0.72, 0.13), (X + 1.02, -0.72, 0.13), (X + 1.02, -0.42, 0.13), (X, -0.42, 0.13)], 0.7, x=sx * 0.80) for sx in (1, -1) for X in (10.15, 11.65, 13.15, 14.65, 16.15)]))
    cut(hg, join([S("t", [(X, 0.05, 0.10), (X + 1.02, 0.05, 0.10), (X + 1.02, 0.27, 0.10), (X, 0.27, 0.10)], 0.7, x=sx * 0.78) for sx in (1, -1) for X in (10.9, 12.4, 13.9, 15.4)]))
    F("HgNose", [(x * 1.02, z * 1.015, r) for x, z, r in hgp], 17.36, 17.66, mat=ST, bev=0.004, n=5); cut(n.c.objects["HgNose"], L("t", [(17.0, 0.50), (18.2, 0.50)], segs=36))
    for sx in (1, -1):
        for X in (9.90, 17.10): jp3.screw(n, "HgScrew", X, -0.20, sx * 0.80, 0.10)
    # ---- rails: the long top one, a short one under the front, a short one on the left flank
    jp3.rail(n, "RailTop", 0.10, 17.45, 0.95, mat=AL)
    jp3.rail(n, "RailUnder", 12.10, 17.20, -1.20, mat=AL)
    for o in [o for o in n.c.objects if o.name == "RailUnder"]:
        for v in o.data.vertices: v.co.z = 2 * n.Zc(-1.20) - v.co.z
        o.data.flip_normals()
    jp3.rail_side(n, "RailSide", 14.9, 17.0, 0.79, 0.62, mat=AL)
    # ---- sights
    jp3.flipsight(n, "SightRear", 1.05, 1.27, True); jp3.flipsight(n, "SightFront", 16.70, 1.27, False)
    # ---- barrel, gas block, flash hider with three prongs
    RV("BrlTube", [(9.0, 0.16), (9.0, 0.44), (13.6, 0.40), (13.65, 0.345), (20.6, 0.345), (20.6, 0.16)], mat=ST, segs=36)
    F("BrlGas", [(-0.34, -0.36, 0.14), (0.34, -0.36, 0.14), (0.34, 0.66, 0.12), (-0.34, 0.66, 0.12)], 17.75, 18.70, mat=ST, bev=0.005)
    PIN("BrlGasKnob", 0.20, 0.20, 18.22, 0.42, x=-0.42, mat=ST, segs=20)
    L("BrlGasPlug", [(18.60, 0.20), (19.05, 0.20), (19.10, 0.15)], Z=0.44, mat=BR, segs=20)
    L("BrlNut", [(20.10, 0.40), (20.55, 0.40)], mat=BR, segs=6)
    fh = RV("MzHider", [(20.50, 0.17), (20.50, 0.43), (20.75, 0.45), (22.50, 0.43), (22.50, 0.25)], mat=ST, segs=36)
    cut(fh, join([radial(B("t", (0.17, 1.55, 0.6), 21.85, 0.0), a, 0.42, 0.0) for a in (0, 120, 240)]))
    L("DarkBore", [(22.05, 0.24), (22.10, 0.24)], mat="dark", bev=0.0, segs=20)
    # ---- bolt and the handle that works from either side
    L("BoltCarrier", [(4.35, 0.42), (7.15, 0.42)], Z=0.06, mat=BR, segs=28)
    B("BoltExtractor", (0.05, 0.62, 0.15), 6.75, 0.16, x=-0.42, mat=ST, bev=0.001)
    S("ChargeArm", [(8.55, 0.20, 0.05), (9.10, 0.20, 0.05), (9.10, 0.42, 0.05), (8.55, 0.42, 0.05)], 0.34, x=0.90, mat=ST, bev=0.003)
    S("ChargeKnob", [(8.42, 0.10, 0.12), (9.22, 0.10, 0.12), (9.30, 0.52, 0.14), (8.50, 0.52, 0.14)], 0.36, x=1.22, mat=PO, bev=0.006)
    B("PortCover", (0.05, 2.50, 0.62), 5.70, -0.68, x=-0.79, mat=ST, bev=0.003)
    PIN("PortHinge", 0.05, 0.05, 5.70, -0.38, x=-0.80, mat=BR, segs=8)
    # ---- lower: polymer, flared magazine well, big trigger guard, controls on both sides
    lo = S("LowBody", [(-0.10, -0.60), (9.15, -0.60), (9.15, -1.10, 0.15), (8.72, -1.45, 0.20), (8.90, -2.95, 0.10), (5.72, -2.80, 0.10), (5.80, -1.95, 0.25), (5.30, -1.66, 0.12), (2.45, -1.66, 0.10), (0.35, -1.60, 0.35), (-0.10, -1.15, 0.12)], 1.34, mat=PO, bev=0.008)
    both(lo, F("t", [(-0.60, -3.1, 0.12), (0.60, -3.1, 0.12), (0.67, -2.2, 0.4), (0.67, -0.4), (-0.67, -0.4), (-0.67, -2.2, 0.4)], -1.0, 10.0, n=8))
    cut(lo, S("t", [(6.12, -1.7), (8.42, -1.7), (8.50, -3.2), (6.05, -3.2)], 0.94))
    for sx in (1, -1):
        cut(lo, S("t", [(6.05, -1.55, 0.12), (8.40, -1.55, 0.12), (8.48, -2.55, 0.15), (6.10, -2.45, 0.15)], 0.09, x=sx * 0.66))
        cut(lo, join([S("t", [(X, -1.62, 0.02), (X + 0.10, -1.62, 0.02), (X + 0.10, -2.42, 0.02), (X, -2.42, 0.02)], 0.16, x=sx * 0.66) for X in (6.55, 6.95, 7.35, 7.75, 8.12)]))
    F("LowLip", [(-0.72, -3.12, 0.14), (0.72, -3.12, 0.14), (0.68, -2.74, 0.08), (-0.68, -2.74, 0.08)], 5.62, 9.02, mat=PO, bev=0.006); cut(n.c.objects["LowLip"], B("t", (0.94, 2.45, 2.0), 7.27, -3.0))
    jp3.guard(n, "LowGuard", 2.50, 5.72, -1.60, -2.62, PO, w=0.52)
    jp3.trigger(n, 3.55, -1.62, mat=ST, name="CtlTrigger")
    for sx in (1, -1):
        PIN("CtlSelHub", 0.24, 0.10, 2.35, -1.12, x=sx * 0.70, mat=ST, segs=24)
        S("CtlSelector", [(2.22, -1.02, 0.08), (3.25, -0.86, 0.08), (3.30, -1.04, 0.08), (2.40, -1.26, 0.08)], 0.10, x=sx * 0.76, mat=ST, bev=0.003)
        S("CtlMagRel", [(5.42, -1.52, 0.12), (5.92, -1.52, 0.12), (5.92, -1.98, 0.12), (5.42, -1.98, 0.12)], 0.12, x=sx * 0.72, mat=ST, bev=0.004)
        S("CtlCatch", [(5.10, -0.78, 0.06), (5.62, -0.78, 0.06), (5.62, -1.28, 0.08), (5.10, -1.42, 0.08)], 0.09, x=sx * 0.70, mat=ST, bev=0.003)
        for X, Z in ((0.55, -1.02), (8.70, -0.90)): PIN("CtlPin", 0.15, 0.07, X, Z, x=sx * 0.69, mat=BR, segs=20)
        n.PIN("CtlDotR", 0.05, 0.012, 3.55, -0.84, x=sx * 0.676, mat="jp_red", segs=12, bev=0.0); n.PIN("CtlDotW", 0.05, 0.012, 2.20, -0.66, x=sx * 0.676, mat="jp_white", segs=12, bev=0.0)
    jp3.mark(n, "TxtA", "20式5.56mm小銃", 2.15, 0.40, 0.74, 0.30); jp3.mark(n, "TxtB", "豊和工業", 6.10, 0.55, 0.66, 0.22)
    jp3.mark(n, "TxtC", "No. 044 121", 2.00, 0.40, -0.74, 0.22); jp3.mark(n, "TxtD", "ア", 3.32, -0.62, 0.672, 0.16); jp3.mark(n, "TxtE", "タ", 3.72, -0.80, 0.672, 0.16)
    # ---- pistol grip: slanted, flutes, checkered panels
    zs = (-1.55, -1.90, -2.30, -2.70, -3.10, -3.50, -3.90, -4.30, -4.75, -5.15)
    fr = [(-1.55, 2.62), (-2.2, 2.30), (-3.2, 1.86), (-4.3, 1.42), (-5.15, 1.10)]
    rr = [(-1.55, 0.36), (-1.95, 0.02), (-2.6, -0.36), (-3.6, -0.82), (-4.6, -1.24), (-5.15, -1.44)]
    hw = [(-1.55, 0.56), (-2.2, 0.62), (-3.1, 0.70), (-4.0, 0.70), (-5.15, 0.64)]
    jp3.grip(n, "GripBody", zs, fr, rr, hw, mat=PO, flutes=(-2.35, -2.95, -3.55), cap=PO)
    for sx in (1, -1): S("GripPanel", [(0.95, -2.10, 0.25), (1.85, -2.15, 0.25), (1.30, -3.60, 0.4), (0.80, -4.80, 0.2), (-0.85, -4.72, 0.2), (-0.20, -3.10, 0.5)], 0.09, x=sx * 0.665, mat=n.M("grip_stipple", checker=26.0), bev=0.004)
    # ---- stock: extension, body with a cut-out, cheek riser on two posts, ribbed pad
    F("StockTube", [(-0.52, -0.58, 0.18), (0.52, -0.58, 0.18), (0.52, 0.40, 0.22), (-0.52, 0.40, 0.22)], -5.6, -0.28, mat=ST, bev=0.004)
    cut(n.c.objects["StockTube"], join([S("t", [(X, -0.62), (X + 0.22, -0.62), (X + 0.22, -0.50), (X, -0.50)], 0.5) for X in (-1.2, -1.9, -2.6)]))
    sb = S("StockBody", [(-3.10, 0.52, 0.18), (-8.55, 0.52, 0.12), (-8.70, -3.45, 0.18), (-7.55, -3.55, 0.35), (-5.75, -1.55, 0.9), (-3.10, -0.98, 0.20)], 1.40, mat=PO, bev=0.010, n=8)
    both(sb, F("t", [(-0.58, -3.8, 0.22), (0.58, -3.8, 0.22), (0.70, -1.0, 0.5), (0.70, 0.30, 0.20), (0.52, 0.56, 0.16), (-0.52, 0.56, 0.16), (-0.70, 0.30, 0.20), (-0.70, -1.0, 0.5)], -9.5, -2.0, n=8))
    cut(sb, S("t", [(-6.55, -1.10, 0.25), (-8.05, -1.10, 0.20), (-8.12, -2.72, 0.22), (-7.75, -2.76, 0.30)], 2.0))
    cut(sb, join([B("t", (0.10, 2.4, 0.09), -4.75, Z, x=sx * 0.70) for sx in (1, -1) for Z in (-0.10, -0.30, -0.50, -0.70)]))
    S("StockLever", [(-3.55, -0.95, 0.08), (-5.05, -1.30, 0.10), (-4.95, -1.55, 0.10), (-3.55, -1.18, 0.08)], 0.56, mat=ST, bev=0.005)
    ck = S("CheekBody", [(-3.55, 0.78, 0.16), (-7.55, 0.78, 0.16), (-7.55, 1.06, 0.22), (-3.55, 1.06, 0.22)], 1.26, mat=PG, bev=0.008)
    both(ck, F("t", [(-0.63, 0.70, 0.10), (0.63, 0.70, 0.10), (0.44, 1.08, 0.22), (-0.44, 1.08, 0.22)], -9.0, -3.0, n=6))
    for X in (-4.3, -6.8): VL("CheekPost", [(0.40, 0.16), (0.82, 0.16)], X, mat=BR, segs=18)
    pd = S("RubberPad", [(-8.52, 0.52, 0.10), (-9.05, 0.40, 0.18), (-9.22, -1.6, 1.2), (-9.08, -3.42, 0.18), (-8.68, -3.48, 0.10)], 1.30, mat="rubber", bev=0.008, n=8)
    cut(pd, join([B("t", (1.6, 0.26, 0.08), -9.20, 0.10 - 0.36 * i) for i in range(10)]))
    for sx in (1, -1): PIN("StockSling", 0.20, 0.06, -7.95, -0.62, x=sx * 0.70, mat=ST, segs=20)
    # ---- magazines: 30 rounds, waffle panels; the long 45-round one is the upgrade
    H = (-2.6, -3.7, -4.8)
    jp3.curved_mag(n, "MagBody", 7.25, [-1.75, -2.3, -3.0, -3.7, -4.4, -5.1, -5.8, -6.3], 1.14, 0.86, PG, bend=0.026, z0=-2.3, horiz=(-3.3, -4.2, -5.1), floor=PO)
    jp3.curved_mag(n, "MagExtBody", 7.25, [-1.75, -2.4, -3.2, -4.0, -4.8, -5.6, -6.4, -7.2, -8.0], 1.14, 0.86, PG, bend=0.026, z0=-2.3, horiz=(-3.3, -4.2, -5.1, -6.0, -6.9), floor=PO)
    jp3.ends(n, 22.55)
    jp3.mounts(n, sight=(5.0, 1.29), muzzle=(20.50, 0.0), under=(14.6, -1.54), side=(15.95, 0.62, 1.07))
    return jp3.finish(n, {"Receiver": ["Rcv", "Low", "Ctl"], "Handguard": "Hg", "Rail": "Rail", "Sights": "Sight", "Barrel": "Brl", "Muzzle": "Mz", "Bolt": "Bolt", "Charge": "Charge", "Port": "Port", "Grip": "Grip",
        "Stock": ["Stock", "Cheek"], "Rubber": "Rubber", "Mag": "MagBody", "MagExt": "MagExt", "Text": "Txt", "Dark": "Dark"}, "Type20.fbx", finish, bake, size, sub)
