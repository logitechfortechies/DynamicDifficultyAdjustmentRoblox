# qbz191 - QBZ-191 style 5.8 mm rifle with a suppressor and a 3x prism sight (Dragon Nation soldiers, Dec 24 2026). Our own mesh,
# inches, X forward of the receiver's rear face, Z above the bore. No markings of a real army on it.
import jp3
CNAME = "QBZ191P"


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    n = jp3.start(G, CNAME, GX=0.95, GZ=-3.45)
    S, F, L, RV, VL, B, PIN, radial, cut, both, join = n.S, n.F, n.L, n.RV, n.VL, n.B, n.PIN, n.radial, n.cut, n.both, n.join
    ST, AL, PO, PG, BR = "jp_steel", "jp_alu", "jp_poly", "jp_polyg", "jp_bright"
    # ---- upper receiver: slab sides, stepped shoulder, ejection port on the right
    up = [(-0.62, -0.60, 0.06), (0.62, -0.60, 0.06), (0.70, -0.10, 0.12), (0.70, 0.30, 0.14), (0.44, 0.92, 0.16), (-0.44, 0.92, 0.16), (-0.70, 0.30, 0.14), (-0.70, -0.10, 0.12)]
    rc = F("RcvUpper", up, 0.0, 8.40, mat=AL, bev=0.006, n=5)
    cut(rc, B("t", (0.60, 2.55, 0.66), 5.25, 0.14, x=-0.62)); cut(rc, B("t", (0.98, 7.9, 0.90), 4.1, -0.18))
    F("RcvCore", [(-0.48, -0.58), (0.48, -0.58), (0.48, 0.30), (-0.48, 0.30)], 0.05, 3.9, mat="dark", bev=0.0)
    for sx in (1, -1):
        cut(rc, S("t", [(0.60, -0.40, 0.08), (3.35, -0.40, 0.08), (2.95, 0.20, 0.14), (0.60, 0.20, 0.14)], 0.10, x=sx * 0.72))
        for X in (0.35, 3.75, 7.95): jp3.screw(n, "RcvScrew", X, 0.42, sx * 0.69, 0.085)
    S("RcvDefl", [(3.60, -0.20, 0.05), (3.95, -0.20, 0.05), (3.95, 0.40, 0.05), (3.60, 0.20, 0.05)], 0.22, x=-0.75, mat=AL, bev=0.004)
    S("RcvBack", [(-0.30, 0.80, 0.10), (0.02, 0.88), (0.02, -0.60), (-0.30, -0.52, 0.10)], 1.24, mat=ST, bev=0.005)
    # ---- handguard: rounded box, two rows of long slots each side and one underneath
    hgp = [(-0.52, -1.02, 0.22), (0.52, -1.02, 0.22), (0.76, -0.50, 0.20), (0.74, 0.34, 0.16), (0.46, 0.92, 0.18), (-0.46, 0.92, 0.18), (-0.74, 0.34, 0.16), (-0.76, -0.50, 0.20)]
    hg = F("HgBody", hgp, 8.46, 17.20, mat=PO, bev=0.006, n=5); cut(hg, L("t", [(8.0, 0.50), (18.0, 0.50)], segs=32))
    cut(hg, join([S("t", [(X, z0, 0.12), (X + 1.75, z0, 0.12), (X + 1.75, z0 + 0.27, 0.12), (X, z0 + 0.27, 0.12)], 0.7, x=sx * 0.76) for sx in (1, -1) for z0 in (-0.52, 0.06) for X in (9.0, 11.05, 13.10)]))
    cut(hg, join([B("t", (0.30, 1.6, 0.6), X, -1.02) for X in (9.9, 12.0, 14.1)]))
    F("HgCap", [(x * 1.03, z * 1.02, r) for x, z, r in hgp], 16.92, 17.26, mat=ST, bev=0.004, n=5); cut(n.c.objects["HgCap"], L("t", [(16.0, 0.48), (18.2, 0.48)], segs=32))
    F("HgRear", [(x * 1.03, z * 1.02, r) for x, z, r in hgp], 8.40, 8.72, mat=AL, bev=0.004, n=5); cut(n.c.objects["HgRear"], L("t", [(8.0, 0.52), (9.2, 0.52)], segs=32))
    jp3.rail(n, "RailTop", 0.10, 17.05, 0.89, mat=AL)
    # ---- barrel, gas block, suppressor (long, three grooves, wrench flats)
    RV("BrlTube", [(8.0, 0.16), (8.0, 0.42), (13.0, 0.38), (13.05, 0.33), (21.0, 0.33), (21.0, 0.16)], mat=ST, segs=32)
    F("BrlGas", [(-0.31, -0.34, 0.14), (0.31, -0.34, 0.14), (0.31, 0.60, 0.12), (-0.31, 0.60, 0.12)], 17.32, 18.10, mat=ST, bev=0.005); PIN("BrlGasKnob", 0.17, 0.18, 17.72, 0.38, x=-0.38, mat=ST, segs=18)
    # ---- bolt and its handle on the right
    L("BoltCarrier", [(3.95, 0.40), (6.55, 0.40)], Z=0.06, mat=BR, segs=26); B("BoltExt", (0.05, 0.56, 0.14), 6.15, 0.16, x=-0.40, mat=ST, bev=0.001)
    S("ChargeArm", [(6.62, 0.10, 0.05), (7.12, 0.10, 0.05), (7.12, 0.32, 0.05), (6.62, 0.32, 0.05)], 0.30, x=-0.84, mat=ST, bev=0.003); S("ChargeKnob", [(6.55, 0.02, 0.10), (7.22, 0.02, 0.10), (7.36, 0.42, 0.13), (6.62, 0.42, 0.13)], 0.36, x=-1.12, mat=PO, bev=0.006)
    B("PortCover", (0.05, 2.35, 0.56), 5.25, -0.62, x=-0.735, mat=ST, bev=0.003); PIN("PortHinge", 0.045, 0.05, 5.25, -0.36, x=-0.74, mat=BR, segs=8)
    # ---- lower: polymer, well flared forward, squared guard
    lo = S("LowBody", [(-0.10, -0.58), (8.30, -0.58), (8.36, -1.10, 0.14), (8.05, -1.55, 0.18), (8.12, -2.62, 0.10), (5.12, -2.46, 0.10), (5.16, -1.90, 0.22), (4.72, -1.62, 0.12), (2.30, -1.62, 0.10), (0.35, -1.52, 0.35), (-0.10, -1.10, 0.12)], 1.26, mat=PO, bev=0.008)
    both(lo, F("t", [(-0.56, -2.8, 0.12), (0.56, -2.8, 0.12), (0.63, -2.0, 0.4), (0.63, -0.4), (-0.63, -0.4), (-0.63, -2.0, 0.4)], -1.0, 9.6, n=8)); cut(lo, S("t", [(5.55, -1.6), (7.66, -1.6), (7.74, -2.9), (5.48, -2.9)], 0.88))
    for sx in (1, -1): cut(lo, join([S("t", [(X, -1.50, 0.02), (X + 0.10, -1.50, 0.02), (X + 0.14, -2.30, 0.02), (X + 0.04, -2.30, 0.02)], 0.10, x=sx * 0.64) for X in (5.75, 6.15, 6.55, 6.95, 7.35, 7.72)]))
    jp3.guard(n, "LowGuard", 2.40, 5.20, -1.56, -2.50, PO, w=0.50); jp3.trigger(n, 3.35, -1.58, mat=ST, name="CtlTrigger")
    for sx in (1, -1):
        PIN("CtlSelHub", 0.23, 0.10, 2.20, -1.06, x=sx * 0.66, mat=ST, segs=22); S("CtlSelector", [(2.10, -0.96, 0.08), (3.05, -0.96, 0.08), (3.05, -1.16, 0.08), (2.10, -1.16, 0.08)], 0.10, x=sx * 0.72, mat=ST, bev=0.003)
        S("CtlMagRel", [(4.86, -1.46, 0.10), (5.30, -1.46, 0.10), (5.30, -1.88, 0.10), (4.86, -1.88, 0.10)], 0.12, x=sx * 0.68, mat=ST, bev=0.004)
        for X, Z in ((0.50, -0.98), (7.85, -0.86)): PIN("CtlPin", 0.14, 0.07, X, Z, x=sx * 0.65, mat=BR, segs=18)
        n.PIN("CtlDotR", 0.05, 0.012, 3.30, -1.06, x=sx * 0.636, mat="jp_red", segs=12, bev=0.0); n.PIN("CtlDotW", 0.05, 0.012, 2.20, -0.72, x=sx * 0.636, mat="jp_white", segs=12, bev=0.0)
    jp3.mark(n, "TxtA", "5.8 x 42", 1.95, 0.32, 0.70, 0.20); jp3.mark(n, "TxtB", "No. 7 0191", 1.90, 0.32, -0.70, 0.20)
    # ---- grip, stock
    zs = (-1.52, -1.90, -2.30, -2.70, -3.10, -3.50, -3.90, -4.35, -4.85); fr = [(-1.52, 2.45), (-2.2, 2.16), (-3.2, 1.86), (-4.85, 1.36)]; rr = [(-1.52, 0.30), (-1.95, -0.02), (-2.6, -0.24), (-3.6, -0.52), (-4.85, -0.86)]; hw = [(-1.52, 0.54), (-2.2, 0.60), (-3.1, 0.66), (-4.0, 0.66), (-4.85, 0.62)]
    jp3.grip(n, "GripBody", zs, fr, rr, hw, mat=PO, flutes=(-2.30, -2.85, -3.40), cap=PO)
    for sx in (1, -1): S("GripPanel", [(0.80, -2.05, 0.25), (1.75, -2.10, 0.25), (1.35, -4.30, 0.3), (-0.45, -4.30, 0.3), (-0.02, -2.80, 0.4)], 0.09, x=sx * 0.625, mat=n.M("grip_stipple", checker=26.0), bev=0.004)
    L("StockTube", [(-6.6, 0.50), (-0.25, 0.50)], Z=-0.12, mat=ST, segs=32); cut(n.c.objects["StockTube"], join([B("t", (0.22, 0.30, 0.3), X, -0.62) for X in (-1.2, -1.8, -2.4)])); RV("StockNut", [(-0.75, 0.48), (-0.75, 0.66), (-0.30, 0.66), (-0.30, 0.48)], Z=-0.12, mat=ST, segs=24)
    sb = S("StockBody", [(-2.90, 0.52, 0.22), (-7.60, 0.58, 0.14), (-7.78, -3.30, 0.18), (-6.85, -3.40, 0.35), (-5.35, -1.35, 0.9), (-2.90, -0.86, 0.22)], 1.36, mat=PO, bev=0.010, n=8)
    both(sb, F("t", [(-0.50, -3.8, 0.22), (0.50, -3.8, 0.22), (0.68, -0.7, 0.5), (0.68, 0.10, 0.28), (0.42, 0.62, 0.22), (-0.42, 0.62, 0.22), (-0.68, 0.10, 0.28), (-0.68, -0.7, 0.5)], -9.0, -2.0, n=8)); cut(sb, S("t", [(-5.95, -1.05, 0.22), (-7.20, -1.05, 0.18), (-7.28, -2.55, 0.20), (-6.90, -2.60, 0.28)], 2.0))
    cut(sb, join([B("t", (0.10, 2.0, 0.09), -4.4, Z, x=sx * 0.68) for sx in (1, -1) for Z in (-0.02, -0.22, -0.42)])); S("StockLever", [(-3.30, -0.84, 0.08), (-4.70, -1.16, 0.10), (-4.62, -1.40, 0.10), (-3.30, -1.06, 0.08)], 0.52, mat=ST, bev=0.005)
    pd = S("RubberPad", [(-7.58, 0.58, 0.10), (-8.06, 0.46, 0.18), (-8.20, -1.4, 1.2), (-8.10, -3.26, 0.18), (-7.74, -3.32, 0.10)], 1.26, mat="rubber", bev=0.008, n=8); cut(pd, join([B("t", (1.6, 0.24, 0.08), -8.18, 0.12 - 0.36 * i) for i in range(10)]))
    # ---- 30-round magazine with a window line
    jp3.curved_mag(n, "MagBody", 6.60, [-1.6, -2.2, -2.9, -3.6, -4.3, -5.0, -5.7, -6.35], 1.08, 0.82, PG, bend=0.040, z0=-2.0, horiz=(-3.2, -4.1, -5.0, -5.8), ribs=(-0.60, 0.60), floor=PO)
    # ---- prism sight, foregrip
    jp3.rail(n, "RailUnder", 9.6, 14.4, -1.02, mat=AL)
    for o in [o for o in n.c.objects if o.name == "RailUnder"]:
        for v in o.data.vertices: v.co.z = 2 * n.Zc(-1.02) - v.co.z
        o.data.flip_normals()
    jp3.rail_side(n, "RailSide", 15.0, 16.8, 0.76, 0.02, mat=AL)
    jp3.flipsight(n, "SightRear", 1.05, 1.21, True); jp3.flipsight(n, "SightFront", 16.25, 1.21, False)
    L("BrlNut", [(20.05, 0.40), (20.50, 0.40)], mat=BR, segs=6)
    fh = RV("MzHider", [(20.45, 0.17), (20.45, 0.44), (20.70, 0.47), (22.60, 0.47), (22.75, 0.42), (22.75, 0.25)], mat=ST, segs=36)
    cut(fh, join([radial(B("t", (0.15, 1.35, 0.6), 21.70, 0.0), a, 0.44, 0.0) for a in (30, 90, 150, 210, 270, 330)])); L("DarkBore", [(22.45, 0.24), (22.50, 0.24)], mat="dark", bev=0.0, segs=20)
    jp3.curved_mag(n, "MagExtBody", 6.60, [-1.6, -2.3, -3.1, -3.9, -4.7, -5.5, -6.3, -7.1, -7.9], 1.08, 0.82, PG, bend=0.040, z0=-2.0, horiz=(-3.2, -4.1, -5.0, -5.9, -6.8), ribs=(-0.60, 0.60), floor=PO)
    jp3.mounts(n, sight=(4.6, 1.23), muzzle=(20.45, 0.0), under=(12.0, -1.36), side=(15.9, 0.02, 1.04))
    jp3.ends(n, 22.80)
    return jp3.finish(n, {"Receiver": ["Rcv", "Low", "Ctl"], "Handguard": "Hg", "Sights": "Sight", "Rail": "Rail", "Barrel": "Brl", "Muzzle": "Mz", "Bolt": "Bolt", "Charge": "Charge", "Port": "Port", "Grip": "Grip", "Stock": "Stock", "Rubber": "Rubber", "Mag": "MagBody", "MagExt": "MagExt", "Text": "Txt", "Dark": "Dark"}, "QBZ191P.fbx", finish, bake, size, sub)
