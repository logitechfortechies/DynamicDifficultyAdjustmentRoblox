# stv215 - STV-215 style 7.62 x 39 carbine with a suppressor and a small red dot (Great Nation commandos, Dec 24 2026). Our own
# mesh, inches, X forward of the receiver's rear face, Z above the bore. AK family: stamped receiver, ribbed cover with a rail,
# short railed handguard, steel curved magazine, telescoping stock.
import jp3
CNAME = "STV215"


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    n = jp3.start(G, CNAME, GX=1.10, GZ=-3.30)
    S, F, L, RV, VL, B, PIN, radial, cut, both, join = n.S, n.F, n.L, n.RV, n.VL, n.B, n.PIN, n.radial, n.cut, n.both, n.join
    ST, AL, PO, PG, BR, PK = "jp_steel", "jp_alu", "jp_poly", "jp_polyg", "jp_bright", "jp_park"
    # ---- receiver: milled box, rivets, long selector on the right, small one on the left
    rc = S("RcvBox", [(0.0, 0.20, 0.05), (10.20, 0.20, 0.05), (10.20, -1.25, 0.10), (0.20, -1.25, 0.20), (0.0, -1.00, 0.08)], 1.16, mat=PK, bev=0.006); cut(rc, B("t", (0.90, 9.4, 1.2), 5.2, 0.05))
    cut(rc, S("t", [(6.10, -1.0), (8.55, -1.0), (8.55, -1.6), (6.10, -1.6)], 0.96)); cut(rc, B("t", (0.50, 3.30, 0.36), 6.20, 0.12, x=-0.60))
    F("RcvCore", [(-0.42, -1.05), (0.42, -1.05), (0.42, 0.10), (-0.42, 0.10)], 0.10, 4.4, mat="dark", bev=0.0)
    for sx in (1, -1):
        cut(rc, S("t", [(6.70, -0.72, 0.14), (8.10, -0.72, 0.14), (8.10, -0.34, 0.14), (6.70, -0.34, 0.14)], 0.05, x=sx * 0.585))
        for X, Z in ((0.55, -0.35), (0.55, -0.95), (5.55, -1.02), (9.15, -0.98), (9.75, -0.45), (9.75, -0.98), (3.30, -0.52)): PIN("RcvRivet", 0.10, 0.05, X, Z, x=sx * 0.59, mat=PK, segs=14, bev=0.006)
    S("CtlLever", [(2.55, -0.50, 0.12), (3.10, -0.62, 0.10), (6.20, 0.02, 0.06), (6.55, -0.02, 0.06), (6.55, -0.26, 0.06), (6.10, -0.24, 0.06), (3.10, -0.92, 0.12), (2.60, -0.86, 0.12)], 0.07, x=-0.625, mat=PK, bev=0.004); PIN("CtlLeverHub", 0.24, 0.11, 2.85, -0.70, x=-0.63, mat=BR, segs=20)
    PIN("CtlSelL", 0.20, 0.10, 2.30, -0.85, x=0.62, mat=ST, segs=20); S("CtlSelLA", [(2.20, -0.76, 0.07), (3.05, -0.90, 0.07), (3.05, -1.06, 0.07), (2.20, -0.96, 0.07)], 0.08, x=0.66, mat=ST, bev=0.003)
    # ---- dust cover with ribs and the long rail that runs onto the handguard
    cv = [(-0.56, 0.12, 0.05), (0.56, 0.12, 0.05), (0.54, 0.62, 0.20), (0.34, 0.98, 0.20), (-0.34, 0.98, 0.20), (-0.54, 0.62, 0.20)]
    co = F("RcvCover", cv, 0.02, 8.05, mat=PK, bev=0.006, n=6); cut(co, B("t", (0.60, 3.60, 0.50), 6.10, 0.30, x=-0.60)); cut(co, B("t", (0.90, 7.6, 0.9), 4.0, 0.12))
    for X in (0.9, 1.9, 2.9): F("RcvRib", [(x * 1.045, 0.14 + (z - 0.12) * 1.04, r) for x, z, r in cv], X, X + 0.26, mat=PK, bev=0.006, n=6)
    jp3.rail(n, "RailTop", 0.55, 14.60, 0.98, mat=AL)
    S("RcvTrunnion", [(8.05, -0.10, 0.05), (10.30, -0.10, 0.05), (10.30, 0.98, 0.12), (8.05, 0.98, 0.12)], 1.10, mat=PK, bev=0.006)
    # ---- bolt carrier and a left-side handle
    L("BoltCarrier", [(4.40, 0.36), (7.85, 0.36)], Z=0.34, mat=BR, segs=24); B("BoltFlat", (0.10, 3.2, 0.30), 6.1, 0.22, x=-0.40, mat=BR, bev=0.004)
    S("ChargeArm", [(7.20, 0.26, 0.05), (7.62, 0.26, 0.05), (7.62, 0.46, 0.05), (7.20, 0.46, 0.05)], 0.44, x=0.72, mat=ST, bev=0.003); S("ChargeKnob", [(7.05, 0.16, 0.12), (7.78, 0.16, 0.12), (7.84, 0.60, 0.14), (7.10, 0.60, 0.14)], 0.34, x=1.04, mat=PO, bev=0.006)
    # ---- handguard: short, square, rails on three sides, vents
    hgp = [(-0.62, -1.18, 0.16), (0.62, -1.18, 0.16), (0.74, -0.70, 0.12), (0.74, 0.50, 0.12), (0.50, 0.96, 0.14), (-0.50, 0.96, 0.14), (-0.74, 0.50, 0.12), (-0.74, -0.70, 0.12)]
    hg = F("HgBody", hgp, 10.26, 14.80, mat=PO, bev=0.006, n=5); cut(hg, L("t", [(9.8, 0.46), (15.4, 0.46)], segs=30)); cut(hg, join([S("t", [(X, 0.42, 0.09), (X + 0.86, 0.42, 0.09), (X + 0.86, 0.62, 0.09), (X, 0.62, 0.09)], 0.7, x=sx * 0.74) for sx in (1, -1) for X in (10.7, 11.9, 13.1)]))
    F("HgCap", [(x * 1.03, z * 1.02, r) for x, z, r in hgp], 14.62, 14.92, mat=PK, bev=0.004, n=5); cut(n.c.objects["HgCap"], L("t", [(14.0, 0.45), (15.6, 0.45)], segs=30))
    for sx in (1, -1): jp3.rail_side(n, "RailSide", 10.75, 14.40, sx * 0.74, -0.18, mat=AL, sgn=sx)
    jp3.rail(n, "RailUnder", 10.75, 14.40, -1.16, mat=AL)
    for o in [o for o in n.c.objects if o.name == "RailUnder"]:
        for v in o.data.vertices: v.co.z = 2 * n.Zc(-1.16) - v.co.z
        o.data.flip_normals()
    # ---- barrel, gas block, suppressor
    RV("BrlTube", [(9.6, 0.17), (9.6, 0.40), (12.0, 0.36), (17.2, 0.36), (17.2, 0.17)], mat=ST, segs=30); L("BrlGasTube", [(9.9, 0.27), (15.7, 0.27)], Z=0.72, mat=ST, segs=24)
    F("BrlGas", [(-0.34, -0.42, 0.14), (0.34, -0.42, 0.14), (0.34, 1.02, 0.14), (-0.34, 1.02, 0.14)], 15.02, 16.00, mat=PK, bev=0.006); jp3.flipsight(n, "SightFront", 15.50, 1.00, False)
    sp = RV("MzCan", [(16.30, 0.20), (16.30, 0.62), (16.46, 0.74), (17.10, 0.74), (17.16, 0.84), (23.05, 0.84), (23.20, 0.74), (23.20, 0.22)], mat="jp_park", segs=44); cut(sp, join([radial(B("t", (0.12, 4.9, 0.10), 20.1, 0.0), a, 0.845, 0.0) for a in range(0, 360, 36)])); L("DarkBore", [(23.05, 0.235), (23.16, 0.235)], mat="dark", bev=0.0, segs=20)
    for X in (16.62, 16.90): RV("MzKnurl", [(X, 0.70), (X, 0.785), (X + 0.13, 0.785), (X + 0.13, 0.70)], mat=ST, segs=30)
    # ---- trigger group, grip
    jp3.guard(n, "LowGuard", 2.60, 6.05, -1.18, -2.28, PK, w=0.46, t=0.13); jp3.trigger(n, 3.85, -1.22, mat=ST, name="CtlTrigger", s=0.95); S("CtlMagRel", [(5.86, -1.25, 0.05), (6.12, -1.25, 0.05), (6.05, -2.10, 0.12), (5.76, -2.10, 0.12)], 0.42, mat=ST, bev=0.004)
    zs = (-1.18, -1.60, -2.05, -2.50, -2.95, -3.40, -3.90, -4.45, -4.90); fr = [(-1.18, 2.72), (-2.0, 2.40), (-3.2, 1.98), (-4.90, 1.36)]; rr = [(-1.18, 0.62), (-1.7, 0.22), (-2.6, -0.14), (-3.6, -0.52), (-4.90, -0.98)]; hw = [(-1.18, 0.54), (-2.0, 0.60), (-3.1, 0.66), (-4.90, 0.62)]
    jp3.grip(n, "GripBody", zs, fr, rr, hw, mat=PO, flutes=(-2.15, -2.75, -3.35), cap=PO)
    for sx in (1, -1): S("GripPanel", [(0.90, -1.95, 0.25), (1.95, -2.00, 0.25), (1.40, -4.35, 0.3), (-0.45, -4.35, 0.3), (0.05, -2.70, 0.4)], 0.09, x=sx * 0.625, mat=n.M("grip_stipple", checker=26.0), bev=0.004)
    # ---- telescoping stock on a tube
    F("StockBlock", [(-0.56, -1.15, 0.12), (0.56, -1.15, 0.12), (0.56, 0.62, 0.16), (-0.56, 0.62, 0.16)], -0.55, 0.02, mat=PK, bev=0.006); L("StockTube", [(-7.2, 0.55), (-0.5, 0.55)], Z=-0.25, mat=AL, segs=30); cut(n.c.objects["StockTube"], join([B("t", (0.22, 0.30, 0.3), X, -0.80) for X in (-1.4, -2.0, -2.6)]))
    sb = S("StockBody", [(-3.10, 0.42, 0.25), (-7.70, 0.42, 0.14), (-7.92, -3.35, 0.18), (-7.10, -3.45, 0.30), (-5.10, -1.40, 0.8), (-3.10, -1.02, 0.25)], 1.44, mat=PO, bev=0.010, n=8)
    both(sb, F("t", [(-0.48, -3.9, 0.22), (0.48, -3.9, 0.22), (0.72, -0.8, 0.5), (0.72, -0.05, 0.30), (0.46, 0.46, 0.22), (-0.46, 0.46, 0.22), (-0.72, -0.05, 0.30), (-0.72, -0.8, 0.5)], -9.0, -2.0, n=8)); cut(sb, join([S("t", [(-4.2 - i * 0.85, -0.55, 0.08), (-4.75 - i * 0.85, -0.55, 0.08), (-4.85 - i * 0.85, -1.05, 0.08), (-4.30 - i * 0.85, -1.05, 0.08)], 0.20, x=sx * 0.72) for sx in (1, -1) for i in range(3)]))
    S("StockLever", [(-3.40, -1.00, 0.08), (-4.80, -1.32, 0.10), (-4.70, -1.56, 0.10), (-3.40, -1.22, 0.08)], 0.52, mat=ST, bev=0.005)
    pd = S("RubberPad", [(-7.68, 0.42, 0.10), (-8.16, 0.30, 0.18), (-8.32, -1.5, 1.2), (-8.22, -3.32, 0.18), (-7.88, -3.38, 0.10)], 1.30, mat="rubber", bev=0.008, n=8); cut(pd, join([B("t", (1.6, 0.24, 0.08), -8.28, 0.0 - 0.36 * i) for i in range(10)]))
    # ---- steel 30-round magazine, strong curve
    jp3.curved_mag(n, "MagBody", 7.32, [-0.95, -1.6, -2.4, -3.2, -4.0, -4.8, -5.6, -6.4, -7.1], 1.16, 0.96, PK, bend=0.060, z0=-1.2, ribs=(-0.55, 0.0, 0.55), horiz=(-6.0,), floor=PK)
    # ---- red dot, angled grip
    F("OpticBase", [(-0.44, 1.26, 0.05), (0.44, 1.26, 0.05), (0.44, 1.56, 0.08), (-0.44, 1.56, 0.08)], 4.6, 6.6, mat=AL, bev=0.005); L("OpticTube", [(4.45, 0.60), (6.85, 0.60)], Z=2.16, mat=AL, segs=36); o = n.c.objects["OpticTube"]; cut(o, L("t", [(4.0, 0.50), (7.3, 0.50)], Z=2.16, segs=36))
    for X in (4.44, 6.62): RV("OpticRim", [(X, 0.50), (X, 0.66), (X + 0.24, 0.66), (X + 0.24, 0.50)], Z=2.16, mat=AL, segs=36)
    L("LensF", [(6.58, 0.50), (6.62, 0.50)], Z=2.16, mat="glass_dark", bev=0.0, segs=32); VL("OpticCap", [(2.70, 0.24), (2.96, 0.24), (3.00, 0.20)], 5.6, mat=AL, segs=20); PIN("OpticCapS", 0.26, 0.26, 5.6, 2.16, x=-0.70, mat=AL, segs=20); S("ForeGrip", [(11.0, -1.46, 0.10), (14.2, -1.46, 0.10), (13.7, -1.75, 0.2), (12.0, -2.75, 0.35), (11.3, -2.70, 0.25)], 0.86, mat=PO, bev=0.012, n=8)
    jp3.mark(n, "TxtA", "7.62 x 39", 1.95, -0.28, 0.582, 0.19); jp3.mark(n, "TxtB", "No. 215 044", 8.55, -0.22, 0.582, 0.17)
    jp3.ends(n, 23.25)
    return jp3.finish(n, {"Receiver": ["Rcv", "Low", "Ctl"], "Handguard": ["Hg", "Fore"], "Rail": "Rail", "Sights": "Sight", "Barrel": "Brl", "Muzzle": "Mz", "Bolt": ["Bolt", "Charge"], "Grip": "Grip", "Stock": "Stock", "Rubber": "Rubber", "Mag": "MagBody", "Optic": "Optic", "Lens": "Lens", "Text": "Txt", "Dark": "Dark"}, "STV215.fbx", finish, bake, size, sub)
