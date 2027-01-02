# sig552 - short Swiss-pattern carbine (roankhoinhuyen's own, Jan 2 2027). Our own mesh. Inches: X forward of the receiver's rear face,
# Z above the bore. Folded-steel receiver with a welded-on rail, drum rear sight, hooded front sight on the gas block, short vented
# handguard, three-prong flash hider, folding skeleton stock, smoked magazine with coupling studs and the rounds showing.
import jp3, math
CNAME = "SIG552"


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    n = jp3.start(G, CNAME, GX=0.95, GZ=-3.30)
    K = G["KINDS"]
    K["sg_steel"] = dict(base=(0.062, 0.066, 0.072), wear=(0.40, 0.41, 0.43), metal=1, rough=0.46, scratch=0.4, patch=0.45, mottle=0.3)
    K["sg_poly"] = dict(base=(0.030, 0.033, 0.034), wear=(0.14, 0.145, 0.145), metal=0, rough=0.58, stipple=0.5, edge=0.6, patch=0.35)
    K["sg_dark"] = dict(K["sg_steel"]); K["sg_polyh"] = dict(K["sg_poly"]); K["sg_polys"] = dict(K["sg_poly"])   # handguard and stock: a skin can colour them on their own
    K["sg_smoke"] = dict(base=(0.075, 0.058, 0.040), wear=(0.24, 0.20, 0.15), metal=0, rough=0.16, edge=0.5, scratch=0.35, mottle=0.3)
    K["sg_round"] = dict(base=(0.30, 0.205, 0.085), wear=(0.50, 0.38, 0.20), metal=0, rough=0.22, edge=0.2)
    S, F, P, L, RV, VL, B, PIN, radial, cut, both, join, M = n.S, n.F, n.P, n.L, n.RV, n.VL, n.B, n.PIN, n.radial, n.cut, n.both, n.join, n.M
    ST, PO, BR, PK, AL = "sg_steel", "sg_poly", "jp_bright", "jp_park", "jp_alu"
    # ---- upper receiver: a folded box with sloped shoulders, pressed grooves, ejection port and the slot of the handle
    up = F("RcvUpper", [(-0.60, -0.42, 0.06), (0.60, -0.42, 0.06), (0.62, 0.62, 0.12), (0.40, 1.08, 0.12), (-0.40, 1.08, 0.12), (-0.62, 0.62, 0.12)], 0.0, 9.5, mat=ST, bev=0.007, n=6)
    cut(up, B("t", (0.60, 2.70, 0.66), 6.70, 0.28, x=-0.62)); cut(up, B("t", (0.50, 3.9, 0.17), 3.55, 0.44, x=-0.62)); cut(up, L("t", [(0.3, 0.42), (9.3, 0.42)], Z=0.24, segs=32))
    for s_ in (1, -1): cut(up, S("t", [(0.7, -0.12, 0.09), (8.9, -0.12, 0.09), (8.9, 0.08, 0.09), (0.7, 0.08, 0.09)], 0.05, x=s_ * 0.615))
    F("RcvTail", [(-0.62, -1.20, 0.14), (0.62, -1.20, 0.14), (0.63, 0.62, 0.14), (0.40, 1.10, 0.14), (-0.40, 1.10, 0.14), (-0.63, 0.62, 0.14)], -0.42, 0.10, mat=PK, bev=0.010, n=6)
    F("RcvTrunnion", [(-0.64, -0.44, 0.08), (0.64, -0.44, 0.08), (0.65, 0.62, 0.12), (0.42, 1.11, 0.12), (-0.42, 1.11, 0.12), (-0.65, 0.62, 0.12)], 8.75, 9.60, mat=ST, bev=0.006, n=6)
    for X, Z in ((9.0, 0.42), (9.0, -0.20), (9.35, 0.12), (0.45, 0.42)):
        for s_ in (1, -1): PIN("RcvRivet", 0.085, 0.05, X, Z, x=s_ * 0.645, mat=PK, segs=14, bev=0.006)
    L("BoltCarrier", [(5.35, 0.36), (8.05, 0.36)], Z=0.26, mat=BR, segs=30); B("BoltFlat", (0.10, 2.6, 0.30), 6.7, 0.20, x=-0.40, mat=BR, bev=0.004)
    S("ChargeArm", [(4.72, 0.34, 0.05), (5.16, 0.34, 0.05), (5.16, 0.56, 0.05), (4.72, 0.56, 0.05)], 0.42, x=-0.80, mat=BR, bev=0.004); L("ChargeKnob", [(4.55, 0.20), (4.62, 0.26), (5.28, 0.26), (5.35, 0.20)], x=-1.12, Z=0.45, mat="rubber", segs=26); cut(n.c.objects["ChargeKnob"], join([RV("t", [(4.72 + 0.13 * i, 0.235), (4.72 + 0.13 * i, 0.4), (4.77 + 0.13 * i, 0.4), (4.77 + 0.13 * i, 0.235)], x=-1.12, Z=0.45, segs=26) for i in range(5)]))
    jp3.rail(n, "RailTop", 2.35, 9.35, 1.06, mat=AL)
    # ---- drum rear sight
    S("SightBase", [(0.15, 1.04, 0.05), (1.95, 1.04, 0.05), (1.70, 1.52, 0.12), (0.40, 1.52, 0.12)], 0.70, mat="sg_dark", bev=0.008)
    for s_ in (1, -1): S("SightEar", [(0.45, 1.40, 0.05), (1.65, 1.40, 0.05), (1.50, 2.24, 0.25), (0.60, 2.24, 0.25)], 0.10, x=s_ * 0.36, mat="sg_dark", bev=0.005)
    dr = PIN("SightDrum", 0.36, 0.60, 1.05, 1.92, mat=PK, segs=40); cut(dr, L("t", [(0.2, 0.085), (1.9, 0.085)], Z=2.02, segs=18)); cut(dr, B("t", (0.24, 1.0, 0.22), 1.05, 2.28)); PIN("SightKnob", 0.24, 0.18, 1.05, 1.92, x=-0.50, mat="sg_dark", segs=26)
    # ---- lower: stamped housing, magazine well, guard (the winter guard that swings), selector
    lo = S("LowBody", [(-0.10, -0.40), (8.45, -0.40), (8.45, -1.52, 0.10), (5.15, -1.52, 0.06), (4.95, -1.34, 0.08), (0.30, -1.30, 0.25), (-0.10, -0.95, 0.12)], 1.16, mat=ST, bev=0.008, n=6)
    cut(lo, S("t", [(5.55, -1.0), (7.85, -1.0), (7.85, -2.0), (5.55, -2.0)], 0.92))
    for s_ in (1, -1):
        cut(lo, S("t", [(5.45, -0.72, 0.12), (8.05, -0.72, 0.12), (8.05, -1.28, 0.12), (5.45, -1.28, 0.12)], 0.05, x=s_ * 0.585))
        for X, Z, r in ((0.45, -0.72, 0.15), (8.15, -0.62, 0.15), (2.75, -0.98, 0.08), (3.75, -0.98, 0.08)): PIN("LowPin", r, 0.07, X, Z, x=s_ * 0.60, mat=BR if r < 0.1 else PK, segs=20)
        PIN("LowSelHub", 0.22, 0.09, 1.72, -0.80, x=s_ * 0.61, mat=PK, segs=22); S("LowSelector", [(1.60, -0.70, 0.07), (2.66, -0.60, 0.07), (2.70, -0.78, 0.07), (1.72, -0.96, 0.08)], 0.09, x=s_ * 0.66, mat=PK, bev=0.004)
    jp3.mark(n, "TxtA", "552  5.6mm", 6.75, -1.00, 0.560, 0.26); jp3.mark(n, "TxtB", "No. 552 0401", 2.6, -0.02, 0.600, 0.11)
    for t_, X, Z in (("S", 1.25, -0.60), ("1", 1.50, -0.52), ("20", 2.05, -0.50)): jp3.mark(n, "TxtS", t_, X, Z, 0.584, 0.13, mat="jp_white" if t_ == "S" else "jp_red")
    jp3.guard(n, "LowGuard", 2.35, 5.25, -1.28, -2.30, ST, w=0.44, t=0.12, r=0.40); jp3.trigger(n, 3.35, -1.28, mat=BR, name="LowTrigger", s=0.95); S("LowCatch", [(5.10, -1.48, 0.05), (5.42, -1.48, 0.05), (5.36, -2.28, 0.10), (5.08, -2.28, 0.10)], 0.40, mat=PK, bev=0.004)
    # ---- grip
    zs = (-1.25, -1.55, -2.0, -2.6, -3.2, -3.9, -4.6, -5.0)
    jp3.grip(n, "GripBody", zs, [(-1.25, 2.34), (-2.0, 2.06), (-2.6, 1.98), (-3.2, 1.70), (-5.0, 1.02)], [(-1.25, 0.42), (-1.7, 0.10), (-2.6, -0.16), (-3.8, -0.62), (-5.0, -1.10)], [(-1.25, 0.48), (-2.0, 0.55), (-3.2, 0.61), (-5.0, 0.58)], mat=PO, cap=PO, flutes=(-2.45, -3.05, -3.65), rf=0.28, rr=0.38)
    for s_ in (1, -1): S("GripPanel", [(0.72, -1.95, 0.22), (1.62, -2.05, 0.22), (1.10, -4.55, 0.25), (-0.55, -4.55, 0.25), (0.02, -2.9, 0.4)], 0.08, x=s_ * 0.592, mat=M("grip_stipple", checker=26.0), bev=0.004)
    # ---- handguard: two halves of polymer with long vents and a heel
    hp = [(-0.56, -0.98, 0.22), (0.56, -0.98, 0.22), (0.80, -0.42, 0.18), (0.80, 0.52, 0.18), (0.48, 1.12, 0.16), (-0.48, 1.12, 0.16), (-0.80, 0.52, 0.18), (-0.80, -0.42, 0.18)]
    hg = F("HgBody", hp, 9.55, 14.30, mat="sg_polyh", bev=0.012, n=7); cut(hg, L("t", [(9.0, 0.52), (15.0, 0.52)], segs=34)); cut(hg, L("t", [(9.0, 0.36), (15.0, 0.36)], Z=0.78, segs=26))
    cut(hg, join([S("t", [(X, 0.30, 0.10), (X + 0.92, 0.30, 0.10), (X + 0.92, 0.54, 0.10), (X, 0.54, 0.10)], 0.9, x=s_ * 0.80) for s_ in (1, -1) for X in (10.0, 11.35, 12.7)]))
    cut(hg, join([S("t", [(X, -0.30, 0.05), (X + 0.10, -0.30, 0.05), (X + 0.10, -0.86, 0.05), (X, -0.86, 0.05)], 0.16, x=s_ * 0.80) for s_ in (1, -1) for X in [10.0 + 0.26 * i for i in range(15)]]))
    for s_ in (1, -1): cut(hg, B("t", (0.9, 4.9, 0.030), 11.9, 0.02, x=s_ * 0.84))
    F("HgCap", [(a * 1.03, b * 1.02, r) for a, b, r in hp], 14.05, 14.36, mat=ST, bev=0.005, n=7); cut(n.c.objects["HgCap"], L("t", [(13.6, 0.46), (15.0, 0.46)], segs=30)); cut(n.c.objects["HgCap"], L("t", [(13.6, 0.33), (15.0, 0.33)], Z=0.78, segs=26))
    S("HgHeel", [(9.62, -0.94, 0.08), (11.0, -0.94, 0.08), (10.7, -1.28, 0.15), (9.72, -1.28, 0.12)], 0.84, mat="sg_polyh", bev=0.012, n=6)
    # ---- barrel, gas tube with its valve, hooded front sight, sling ring, three-prong hider
    RV("BrlTube", [(9.0, 0.15), (9.0, 0.42), (13.0, 0.36), (17.3, 0.34), (17.3, 0.15)], mat="sg_dark", segs=36); L("BrlGasTube", [(9.3, 0.28), (15.2, 0.28)], Z=0.78, mat=PK, segs=26)
    F("BrlGas", [(-0.38, -0.44, 0.16), (0.38, -0.44, 0.16), (0.38, 1.08, 0.16), (-0.38, 1.08, 0.16)], 14.55, 15.65, mat="sg_dark", bev=0.008, n=6); L("BrlValve", [(15.5, 0.26), (16.05, 0.26), (16.1, 0.20)], Z=0.78, mat=BR, segs=24); S("BrlValveTab", [(15.75, 0.95, 0.05), (16.0, 0.95, 0.05), (16.0, 1.28, 0.08), (15.75, 1.28, 0.08)], 0.16, mat=BR, bev=0.004)
    S("FrontPost", [(14.62, 1.02), (15.55, 1.02), (15.35, 1.62, 0.1), (14.85, 1.62, 0.1)], 0.42, mat="sg_dark", bev=0.006); hd = RV("FrontHood", [(14.72, 0.31), (14.72, 0.39), (15.48, 0.39), (15.48, 0.31)], Z=1.98, mat="sg_dark", segs=40, bev=0.005); cut(hd, B("t", (0.22, 2.0, 0.5), 15.1, 2.36)); VL("FrontPin", [(1.58, 0.05), (1.98, 0.035)], 15.1, mat=BR, segs=10)
    n.E.sweep(G, "BrlLoop", n.c, [n.P3(14.85, -0.40, -0.26), n.P3(14.85, -0.72, -0.24), n.P3(14.85, -0.84, 0.0), n.P3(14.85, -0.72, 0.24), n.P3(14.85, -0.40, 0.26)], n.u(0.055), mat=BR)
    fh = RV("MzHider", [(17.05, 0.15), (17.05, 0.40), (17.2, 0.46), (17.9, 0.46), (18.05, 0.42), (19.35, 0.42), (19.45, 0.38), (19.45, 0.24)], mat="sg_dark", segs=42); cut(fh, join([radial(B("t", (0.20, 1.40, 0.7), 18.85, 0.0), a, 0.45, 0.0) for a in (90, 210, 330)])); cut(fh, join([radial(B("t", (0.10, 0.5, 0.06), 17.55, 0.0), a, 0.465, 0.0) for a in range(0, 360, 30)])); L("DarkBore", [(18.05, 0.235), (18.10, 0.235)], mat="dark", bev=0.0, segs=20)
    # ---- folding skeleton stock: hinge, polymer frame, rubber butt
    VL("StockHinge", [(-0.95, 0.20), (0.75, 0.20)], -0.62, x=-0.46, mat=BR, segs=22); S("StockKnuckle", [(-0.95, -0.92, 0.12), (-0.38, -0.92, 0.08), (-0.38, 0.84, 0.08), (-0.95, 0.84, 0.12)], 1.02, mat=PK, bev=0.012); PIN("StockButton", 0.20, 0.10, -0.66, 0.30, x=0.54, mat=BR, segs=22)
    out = [(-0.90, 0.80, 0.12), (-2.2, 0.72, 0.5), (-9.30, 0.86, 0.25), (-9.62, 0.60, 0.2), (-9.62, -3.66, 0.25), (-9.10, -3.90, 0.30), (-8.10, -3.42, 0.5), (-3.2, -1.02, 1.2), (-0.90, -0.86, 0.15)]
    win = [(-2.15, 0.14, 0.28), (-8.10, 0.22, 0.30), (-8.30, -2.72, 0.40), (-7.75, -2.62, 0.45), (-3.25, -0.50, 0.9), (-2.15, -0.38, 0.28)]
    sb = S("StockBody", out, 1.06, mat="sg_polys", bev=0.014, n=8); cut(sb, S("t", win, 2.4, n=8)); both(sb, F("t", [(-0.34, -4.2, 0.2), (0.34, -4.2, 0.2), (0.46, -1.0, 0.5), (0.53, 0.30, 0.25), (0.34, 0.92, 0.22), (-0.34, 0.92, 0.22), (-0.53, 0.30, 0.25), (-0.46, -1.0, 0.5)], -10.5, 0.0, n=8))
    cut(sb, join([S("t", [(-3.0 - 0.52 * i, 0.44, 0.05), (-3.28 - 0.52 * i, 0.44, 0.05), (-3.28 - 0.52 * i, 0.60, 0.05), (-3.0 - 0.52 * i, 0.60, 0.05)], 0.10, x=s_ * 0.50) for s_ in (1, -1) for i in range(10)]))
    for s_ in (1, -1): PIN("StockSling", 0.20, 0.07, -8.75, -3.10, x=s_ * 0.40, mat=PK, segs=20)
    pd = S("RubberPad", [(-9.52, 0.78, 0.10), (-10.02, 0.60, 0.20), (-10.12, -1.6, 1.4), (-10.02, -3.62, 0.20), (-9.50, -3.78, 0.10)], 1.10, mat="rubber", bev=0.012, n=8); cut(pd, join([B("t", (1.5, 0.22, 0.08), -10.08, 0.30 - 0.38 * i) for i in range(11)]))
    # ---- smoked magazine: window of rounds, ribs, studs that hook two together
    zm = [-0.85, -1.5, -2.2, -3.0, -3.8, -4.6, -5.4, -6.2, -6.8]
    o, mx = jp3.curved_mag(n, "MagBody", 6.70, zm, 1.12, 0.88, "sg_smoke", bend=0.030, z0=-1.2, ribs=(-0.92, 0.92), floor=PO)
    for s_ in (1, -1):
        for i in range(13):
            z = -1.75 - 0.385 * i
            n.S("MagShell", [(mx(z) - 0.74, z - 0.02, 0.05), (mx(z) + 0.34, z + 0.07, 0.05), (mx(z) + 0.74, z + 0.13, 0.02), (mx(z) + 0.74, z + 0.17, 0.02), (mx(z) + 0.34, z + 0.28, 0.05), (mx(z) - 0.74, z + 0.20, 0.05)], 0.04, x=s_ * 0.436, mat="sg_round", bev=0.003)
        for z in (-2.3, -5.6): PIN("MagStud", 0.16, 0.14, mx(z) + 0.0, z, x=s_ * 0.50, mat=PO, segs=22, bev=0.010)
    jp3.mounts(n, under=(12.6, -1.00), side=(12.6, 0.0, 0.82), sight=(5.6, 1.40), muzzle=(17.30, 0.0))
    jp3.ends(n, 19.5)
    return jp3.finish(n, {"Receiver": ["Rcv", "Low"], "Rail": "Rail", "Sights": ["Sight", "Front"], "Handguard": "Hg", "Barrel": "Brl", "Muzzle": "Mz", "Bolt": "Bolt", "Charge": "Charge", "Grip": "Grip", "Stock": "Stock", "Rubber": "Rubber", "Mag": "Mag", "Text": "Txt", "Dark": "Dark"}, "SIG552.fbx", finish, bake, size, sub)
