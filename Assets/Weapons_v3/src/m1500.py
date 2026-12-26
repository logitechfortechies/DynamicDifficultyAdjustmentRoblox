# m1500 - Howa M1500 heavy-barrel style .308 (the Japanese police marksman's rifle, Dec 24 2026). Inches: X forward of the
# receiver's rear, Z above the bore. Round action with a flat bottom, three-lug bolt with a swept handle, heavy fluted barrel,
# olive synthetic stock with a raised cheek and a wide forend, ten-round box, folding bipod, 30 mm scope on a rail.
import jp3, math
CNAME = "HuntingRifle"


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    n = jp3.start(G, CNAME, GX=-1.55, GZ=-2.35)
    S, F, P, L, RV, VL, B, PIN, radial, cut, both, join, lin = n.S, n.F, n.P, n.L, n.RV, n.VL, n.B, n.PIN, n.radial, n.cut, n.both, n.join, n.lin
    ST, OD, PO, BR, AL = "jp_steel", "jp_od", "jp_poly", "jp_bright", "jp_alu"
    # ---- action
    rc = L("SteelReceiver", [(0.0, 0.62), (0.10, 0.67), (8.7, 0.67)], mat=ST, segs=48)
    fuse = n.fuse; fuse(rc, B("t", (1.24, 8.7, 0.40), 4.35, -0.48))
    cut(rc, B("t", (0.90, 3.05, 0.95), 4.15, 0.42, x=-0.50)); cut(rc, L("t", [(-0.5, 0.44), (9.0, 0.44)], segs=32))
    B("SteelLug", (1.20, 0.34, 0.55), 8.35, -0.85, mat=ST, bev=0.003)
    L("SteelShroud", [(-1.35, 0.34), (-1.22, 0.42), (-0.55, 0.50), (0.02, 0.52)], mat=ST, segs=30)
    S("SteelSafety", [(-0.10, 0.30, 0.05), (0.62, 0.46, 0.06), (0.72, 0.68, 0.07), (0.45, 0.70, 0.07), (-0.10, 0.48, 0.05)], 0.16, x=-0.56, mat=BR, bev=0.004)
    B("SteelRelease", (0.10, 0.85, 0.22), 0.72, 0.02, x=0.66, mat=ST, bev=0.004)
    # ---- bolt: bright body, straight swept handle with a tapered knurled knob
    L("Bolt", [(-0.6, 0.41), (8.2, 0.41)], mat=BR, segs=36)
    cut(n.c.objects["Bolt"], join([radial(B("t", (0.10, 4.2, 0.10), 4.6, 0.0), a, 0.42, 0.0) for a in range(0, 360, 45)]))
    PIN("BoltRoot", 0.25, 0.55, 1.75, -0.05, x=-0.66, mat=BR, segs=22)
    stem = n.G["lathe"]("BoltStem", n.c, [(0.0, n.u(0.17)), (n.u(-1.15), n.u(0.14)), (n.u(-1.30), n.u(0.20)), (n.u(-1.75), n.u(0.33)), (n.u(-2.25), n.u(0.36)), (n.u(-2.42), n.u(0.26)), (n.u(-2.46), n.u(0.10))], 28, x=0.0, z=0.0, axis="X", mat=BR, bev=0.003)
    stem.location = (n.u(-0.82), n.Y(1.75), n.Zc(-0.08)); stem.rotation_euler = (0.0, math.radians(-34.0), math.radians(9.0))
    # ---- heavy barrel: six flutes, target crown, thread cap for the muzzle parts
    br = L("SteelBarrel", [(8.7, 0.60), (11.4, 0.60), (12.2, 0.47), (28.7, 0.44)], mat=ST, segs=48)
    cut(br, join([radial(B("t", (0.13, 12.5, 0.16), 20.6, 0.0), a, 0.485, 0.0) for a in range(0, 360, 60)])); cut(br, L("t", [(27.5, 0.156), (29.5, 0.156)], segs=24))
    RV("MzCap", [(28.66, 0.17), (28.66, 0.41), (28.76, 0.44), (29.55, 0.44), (29.62, 0.38), (29.62, 0.17)], mat=ST, segs=40)
    cut(n.c.objects["MzCap"], join([radial(B("t", (0.05, 0.62, 0.06), 29.15, 0.0), a, 0.445, 0.0) for a in range(0, 360, 18)]))
    L("DarkBore", [(29.50, 0.165), (29.54, 0.165)], mat="dark", bev=0.0, segs=20)
    # ---- stock: broad flat forend, open grip with a palm swell, raised cheek, straight toe
    st = [22.4, 22.1, 21.4, 20.0, 17.0, 14.0, 11.0, 9.0, 7.0, 5.0, 3.0, 1.6, 0.6, -0.1, -0.7, -1.3, -1.9, -2.5, -3.1, -3.7, -4.3, -4.9, -5.6, -6.6, -8.0, -9.6, -11.0, -12.0]
    top = [(22.4, -0.40), (21.4, -0.22), (9.0, -0.20), (0.4, -0.22), (-0.7, -0.46), (-1.9, -0.72), (-3.1, -0.70), (-4.3, -0.34), (-5.2, -0.10), (-12.0, -0.10)]
    bot = [(22.4, -1.05), (21.4, -1.42), (17.0, -1.62), (9.0, -1.82), (3.0, -1.86), (1.0, -1.90), (0.2, -2.05), (-0.5, -2.62), (-1.1, -3.42), (-1.7, -4.12), (-2.3, -4.55), (-3.0, -4.68), (-3.7, -4.52), (-4.3, -3.90), (-5.0, -3.42), (-6.6, -3.52), (-9.6, -4.35), (-12.0, -4.95)]
    hw = [(22.4, 0.82), (21.4, 1.02), (17.0, 1.10), (11.0, 1.08), (5.0, 1.00), (1.6, 0.92), (0.2, 0.80), (-1.3, 0.72), (-2.5, 0.76), (-3.7, 0.74), (-5.6, 0.78), (-12.0, 0.80)]
    wd = n.k.loft_x("Wood", st, top, bot, hw, rad=0.36, mat=OD, bev=0.008, n=7)
    cut(wd, L("t", [(8.4, 0.64), (23.5, 0.60)], segs=44)); cut(wd, L("t", [(-0.4, 0.70), (8.8, 0.70)], segs=40)); cut(wd, B("t", (1.02, 3.35, 2.4), 4.15, -1.4))
    cut(wd, B("t", (0.52, 1.6, 0.9), 1.55, -1.8))
    for sx in (1, -1):
        cut(wd, S("t", [(11.4, -0.62, 0.22), (20.0, -0.62, 0.22), (20.0, -0.98, 0.22), (11.4, -1.04, 0.22)], 0.16, x=sx * 1.10))
        S("WoodChkFore", [(11.6, -0.66, 0.2), (19.8, -0.66, 0.2), (19.8, -0.94, 0.2), (11.6, -1.00, 0.2)], 0.12, x=sx * 1.02, mat=n.M("grip_stipple", checker=26.0), bev=0.002)
        S("WoodChkWrist", [(-0.75, -1.15, 0.3), (-3.2, -1.25, 0.4), (-3.35, -3.6, 0.5), (-1.75, -3.55, 0.4)], 0.14, x=sx * 0.705, mat=n.M("grip_stipple", checker=26.0), bev=0.003)
        PIN("SteelStud", 0.20, 0.08, -9.9, -2.6, x=sx * 0.80, mat=ST, segs=24)
    # cheek riser on two posts, spacer plates and pad
    ck = S("CheekBody", [(-5.05, 0.02, 0.2), (-10.6, 0.02, 0.2), (-10.6, 0.62, 0.25), (-5.35, 0.62, 0.35)], 1.36, mat=OD, bev=0.010, n=7)
    both(ck, F("t", [(-0.68, -0.05), (0.68, -0.05), (0.66, 0.30, 0.2), (0.46, 0.64, 0.2), (-0.46, 0.64, 0.2), (-0.66, 0.30, 0.2)], -11.5, -4.5, n=7))
    for X in (-6.4, -9.2): VL("CheekPost", [(-0.45, 0.17), (0.10, 0.17)], X, mat=BR, segs=20)
    for sx in (1, -1): PIN("CheekKnob", 0.27, 0.20, -7.8, -0.62, x=sx * 0.84, mat=PO, segs=24)
    n.k.loft_x("RubberSpacer", [-11.98, -12.22], [(-11.98, -0.10), (-12.22, -0.10)], [(-11.98, -4.95), (-12.22, -5.0)], [(-11.98, 0.79), (-12.22, 0.79)], rad=0.36, mat=PO, bev=0.002)
    pad = n.k.loft_x("RubberPad", [-12.20, -12.75, -13.05, -13.15], [(-12.20, -0.08), (-13.15, -0.20)], [(-12.20, -5.02), (-13.15, -4.86)], [(-12.20, 0.80), (-12.75, 0.82), (-13.15, 0.72)], rad=0.40, mat="rubber", bev=0.004)
    cut(pad, join([B("t", (2.2, 0.26, 0.08), -13.10, -0.6 - i * 0.40) for i in range(10)]))
    # ---- bottom metal and box
    S("SteelFloor", [(0.45, -1.80), (6.35, -1.80), (6.35, -2.02, 0.08), (0.45, -2.02, 0.08)], 1.02, mat=ST, bev=0.005); cut(n.c.objects["SteelFloor"], B("t", (0.82, 3.0, 1.0), 4.15, -1.9))
    jp3.guard(n, "SteelGuard", 0.30, 2.62, -1.90, -2.92, ST, w=0.50, t=0.13, r=0.40); jp3.trigger(n, 1.25, -1.86, mat=BR, name="SteelTrigger", s=0.9)
    for nm, zb in (("MagBody", -3.05), ("MagExtBody", -4.35)):
        S(nm, [(2.72, -1.2), (5.60, -1.2), (5.66, zb, 0.10), (2.80, zb + 0.10, 0.10)], 0.80, mat=ST, bev=0.005)
        for sx in (1, -1):
            for X in (3.35, 4.20, 5.05): S(nm + "Rib", [(X - 0.09, -2.12, 0.05), (X + 0.09, -2.12, 0.05), (X + 0.12, zb + 0.22, 0.05), (X - 0.06, zb + 0.24, 0.05)], 0.05, x=sx * 0.41, mat=ST, bev=0.002)
        S(nm + "Floor", [(2.66, zb + 0.14, 0.05), (5.80, zb + 0.04, 0.05), (5.78, zb - 0.16, 0.08), (2.68, zb - 0.06, 0.08)], 0.94, mat=PO, bev=0.004)
    # ---- rail; the scope is a separate attachment (attach3), open sights stay on the barrel
    jp3.rail(n, "RailTop", 0.15, 8.55, 0.64, mat=AL, w=0.84)
    F("SteelSightBase", [(-0.24, 0.40), (0.24, 0.40), (0.18, 0.62, 0.04), (-0.18, 0.62, 0.04)], 26.9, 28.0, mat=ST, bev=0.004); S("SteelSightF", [(27.05, 0.58), (27.85, 0.58), (27.45, 1.02, 0.04), (27.32, 1.02, 0.04)], 0.09, mat=ST, bev=0.002)
    # ---- bipod: folded forward under the forend in the hand, hinge block on a stud
    B("PodBlock", (1.10, 1.15, 0.46), 19.1, -1.82, mat=AL, bev=0.006); PIN("PodPin", 0.13, 1.62, 19.1, -1.90, mat=BR, segs=20)
    for sx in (1, -1):
        for nm, a, r, m in (("PodLeg", (19.3, 25.0), 0.19, AL), ("PodShin", (24.0, 27.4), 0.13, BR), ("PodFoot", (27.3, 28.1), 0.24, "rubber")):
            L(nm, [(a[0], r * 0.9), (a[0] + 0.08, r), (a[1] - 0.08, r), (a[1], r * 0.9)], x=sx * 0.66, Z=-1.95, mat=m, segs=22)
        RV("PodCollar", [(24.6, 0.18), (24.6, 0.27), (25.1, 0.27), (25.1, 0.18)], x=sx * 0.66, Z=-1.95, mat=ST, segs=24)
    jp3.mark(n, "TxtA", "豊和工業株式会社", 6.95, 0.12, 0.672, 0.17); jp3.mark(n, "TxtB", "HOWA M1500  .308 WIN", 6.60, -0.16, 0.672, 0.13); jp3.mark(n, "TxtC", "警視庁 特殊銃 07", -7.2, -2.35, 0.80, 0.30, sp=1.05)
    jp3.ends(n, 29.60)
    jp3.mounts(n, sight=(4.35, 0.96), muzzle=(28.70, 0.0), under=(15.5, -1.70))
    return jp3.finish(n, {"Steel": "Steel", "Bolt": "Bolt", "Wood": ["Wood", "Cheek"], "Rubber": "Rubber", "Muzzle": "Mz", "Mag": "MagBody", "MagExt": "MagExt", "Rail": "Rail", "Bipod": "Pod", "Text": "Txt", "Dark": "Dark"},
        "HuntingRifle.fbx", finish, bake, size, sub)
