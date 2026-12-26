# m95 - Barrett M95 .50 BMG, the JGSDF anti-materiel rifle (Dec 24 2026). Inches: X forward of the pistol grip, Z above the
# bore. Bullpup: pressed-steel upper and lower held by push pins, five-round box behind the grip, three-lug bolt with a turned
# down handle at the back, fluted 29 in barrel, twin-chamber arrowhead brake, folded bipod, full-length rail.
import jp3, math
CNAME = "M95"


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    n = jp3.start(G, CNAME, GX=-0.35, GZ=-3.55)
    S, F, P, L, RV, VL, B, PIN, radial, cut, both, join, lin = n.S, n.F, n.P, n.L, n.RV, n.VL, n.B, n.PIN, n.radial, n.cut, n.both, n.join, n.lin
    ST, PK, PO, BR, AL, OD = "jp_steel", "jp_park", "jp_poly", "jp_bright", "jp_alu", "jp_od"
    # ---- upper receiver: folded steel box with a rounded roof, long front sleeve with cooling slots
    sec = [(-0.98, -1.02), (0.98, -1.02), (0.98, 0.42, 0.18), (0.66, 1.06, 0.34), (-0.66, 1.06, 0.34), (-0.98, 0.42, 0.18)]
    up = F("UpperBody", sec, -16.6, 8.9, mat=PK, bev=0.007, n=8)
    cut(up, L("t", [(-15.9, 0.80), (9.4, 0.80)], segs=40))
    cut(up, B("t", (1.0, 5.6, 1.05), -6.6, 0.18, x=-0.95))                                  # ejection port, right
    cut(up, S("t", [(-14.7, -0.32, 0.14), (-9.3, -0.32, 0.14), (-9.3, 0.08, 0.14), (-14.7, 0.08, 0.14)], 1.0, x=-0.95))   # bolt handle slot
    for sx in (1, -1):
        for i in range(6): cut(up, S("t", [(2.5 + i * 1.02, -0.36, 0.17), (3.15 + i * 1.02, -0.36, 0.17), (3.15 + i * 1.02, 0.26, 0.17), (2.5 + i * 1.02, 0.26, 0.17)], 0.9, x=sx * 1.0))
        # pressed stiffening ribs
        for X0, X1 in ((-15.4, -10.4),) if sx > 0 else (): S("UpperRib", [(X0, -0.14, 0.14), (X1, -0.14, 0.14), (X1, 0.20, 0.14), (X0, 0.20, 0.14)], 0.10, x=sx * 0.99, mat=PK, bev=0.006)
        S("UpperRibF", [(-3.2, -0.14, 0.14), (1.6, -0.14, 0.14), (1.6, 0.20, 0.14), (-3.2, 0.20, 0.14)], 0.10, x=sx * 0.99, mat=PK, bev=0.006)
        S("UpperSeam", [(-16.4, -0.96), (8.7, -0.96), (8.7, -0.82), (-16.4, -0.82)], 0.07, x=sx * 1.0, mat=PK, bev=0.004)
    F("UpperNose", [(-1.04, -1.08, 0.2), (1.04, -1.08, 0.2), (1.04, 0.46, 0.2), (0.70, 1.12, 0.34), (-0.70, 1.12, 0.34), (-1.04, 0.46, 0.2)], 8.72, 9.22, mat=ST, bev=0.008, n=8); cut(n.c.objects["UpperNose"], L("t", [(8.4, 0.70), (9.6, 0.70)], segs=40))
    for sx in (1, -1):
        for Z in (-0.62, 0.34): jp3.screw(n, "UpperScrew", 8.98, Z, sx * 1.045, 0.11, mat=BR)
    # ---- rail over the whole receiver
    jp3.rail(n, "RailTop", -8.4, 8.4, 1.02, mat=AL, w=0.84)
    # ---- lower receiver: magazine well, grip frame, deep toe
    lo = S("LowerBody", [(-16.6, -1.00), (5.0, -1.00), (5.0, -1.55, 0.25), (3.0, -1.95, 0.35), (-1.9, -1.95, 0.10), (-2.3, -2.55, 0.20), (-8.6, -2.55, 0.25), (-9.5, -1.95, 0.35), (-13.0, -1.95, 0.35), (-15.2, -3.55, 0.45), (-16.6, -3.85, 0.10)], 1.78, mat=PK, bev=0.007, n=7)
    cut(lo, B("t", (1.18, 4.75, 4.0), -5.35, -2.6))
    cut(lo, S("t", [(-10.4, -1.30, 0.2), (-13.1, -1.30, 0.3), (-15.3, -2.75, 0.35), (-15.9, -2.75, 0.2), (-15.9, -1.30, 0.2)], 0.24, x=0.90))
    cut(lo, S("t", [(-10.4, -1.30, 0.2), (-13.1, -1.30, 0.3), (-15.3, -2.75, 0.35), (-15.9, -2.75, 0.2), (-15.9, -1.30, 0.2)], 0.24, x=-0.90))
    for sx in (1, -1):
        for X, Z in ((3.95, -1.32), (-1.25, -1.45), (-9.9, -1.45)): PIN("LowerPin", 0.20, 0.10, X, Z, x=sx * 0.90, mat=BR, segs=26); PIN("LowerPinC", 0.09, 0.13, X, Z, x=sx * 0.90, mat=ST, segs=18)
        S("LowerRib", [(-7.9, -1.50, 0.12), (-2.8, -1.50, 0.12), (-2.8, -1.24, 0.12), (-7.9, -1.24, 0.12)], 0.08, x=sx * 0.90, mat=PK, bev=0.005)
    # ---- grip, guard, trigger, safety
    zs = [-1.80, -2.1, -2.6, -3.2, -3.8, -4.4, -5.0, -5.45]
    jp3.grip(n, "GripBody", zs, [(-1.80, 0.62), (-2.6, 0.42), (-3.8, 0.02), (-5.45, -0.42)], [(-1.80, -1.42), (-2.3, -1.30), (-3.2, -1.42), (-4.4, -1.78), (-5.45, -2.10)], [(-1.80, 0.56), (-3.2, 0.62), (-5.45, 0.66)], mat="grip_stipple", flutes=(-2.75, -3.55, -4.35))
    jp3.guard(n, "LowerGuard", 0.35, 3.05, -1.90, -3.05, ST, w=0.54, t=0.14, r=0.42); jp3.trigger(n, 1.15, -1.86, mat=BR, name="LowerTrigger", s=0.92)
    PIN("LowerSafety", 0.17, 1.98, -0.25, -1.60, mat=ST, segs=24)
    S("LowerSafetyL", [(-0.42, -1.72, 0.1), (-0.10, -1.44, 0.1), (0.62, -1.30, 0.08), (0.62, -1.46, 0.08)], 0.12, x=1.0, mat=BR, bev=0.005)
    # ---- magazine: straight steel box, stamped ribs, five big rounds
    mg = S("MagBody", [(-7.62, -1.45), (-3.10, -1.45), (-3.10, -4.75, 0.12), (-7.62, -4.75, 0.12)], 1.10, mat=ST, bev=0.007)
    for sx in (1, -1):
        for X in (-6.75, -5.36, -3.98): S("MagRib", [(X - 0.17, -2.75, 0.15), (X + 0.17, -2.75, 0.15), (X + 0.17, -4.45, 0.15), (X - 0.17, -4.45, 0.15)], 0.08, x=sx * 0.555, mat=ST, bev=0.004)
    S("MagFloor", [(-7.78, -4.62, 0.05), (-2.94, -4.62, 0.05), (-2.94, -4.92, 0.10), (-7.78, -4.92, 0.10)], 1.24, mat=PK, bev=0.006)
    L("MagRound", [(-7.5, 0.38), (-7.42, 0.40), (-7.3, 0.34), (-7.24, 0.40), (-4.7, 0.37), (-4.35, 0.27), (-3.95, 0.27)], Z=-1.36, mat="jp_brass", segs=30); L("MagTip", [(-3.98, 0.255), (-3.5, 0.24), (-3.2, 0.14), (-3.13, 0.05)], Z=-1.36, mat="jp_brass", segs=28)
    S("LowerCatch", [(-2.98, -2.52, 0.05), (-2.62, -2.52, 0.05), (-2.52, -3.10, 0.10), (-2.80, -3.20, 0.08), (-2.92, -2.9, 0.05)], 0.55, mat=BR, bev=0.006)
    # ---- bolt: bright fluted body seen through the port, turned-down handle at the back (right side)
    bo = L("BoltBody", [(-15.4, 0.70), (-3.0, 0.70)], mat=BR, segs=40)
    cut(bo, join([radial(B("t", (0.16, 5.4, 0.14), -6.6, 0.0), a, 0.70, 0.0) for a in range(0, 360, 45)]))
    PIN("BoltRoot", 0.17, 0.75, -9.75, -0.12, x=-1.0, mat=BR, segs=26)
    stem = n.G["lathe"]("BoltStem", n.c, [(0.0, n.u(0.17)), (n.u(-1.05), n.u(0.145)), (n.u(-1.22), n.u(0.22)), (n.u(-1.75), n.u(0.36)), (n.u(-2.30), n.u(0.36)), (n.u(-2.50), n.u(0.24)), (n.u(-2.54), n.u(0.10))], 28, x=0.0, z=0.0, axis="X", mat=BR, bev=0.003)
    stem.location = (n.u(-1.28), n.Y(-9.75), n.Zc(-0.12)); stem.rotation_euler = (0.0, math.radians(-38.0), math.radians(6.0))
    L("UpperCap", [(-16.62, 0.86), (-16.3, 0.90), (-15.8, 0.82)], mat=PO, segs=36)
    # ---- butt: steel plate, thick soft pad, cheek pad on the roof
    F("PadPlate", [(-0.92, -3.85, 0.2), (0.92, -3.85, 0.2), (0.98, 0.42, 0.2), (0.62, 1.04, 0.3), (-0.62, 1.04, 0.3), (-0.98, 0.42, 0.2)], -16.86, -16.58, mat=PK, bev=0.006, n=7)
    pd = n.k.loft_x("PadRubber", [-16.84, -17.1, -17.6, -17.95, -18.08], [(-16.84, 0.98), (-17.6, 0.98), (-18.08, 0.74)], [(-16.84, -3.86), (-17.6, -3.90), (-18.08, -3.62)], [(-16.84, 0.92), (-17.6, 0.94), (-18.08, 0.76)], rad=0.42, mat="rubber", bev=0.005, n=8)
    cut(pd, join([B("t", (2.4, 0.42, 0.10), -17.98, 0.45 - i * 0.44) for i in range(10)]))
    ck = F("PadCheek", [(-1.06, 0.12, 0.05), (-1.02, 0.55, 0.2), (-0.72, 1.20, 0.35), (0.72, 1.20, 0.35), (1.02, 0.55, 0.2), (1.06, 0.12, 0.05), (0.96, 0.12), (0.94, 0.42, 0.18), (0.62, 1.02, 0.34), (-0.62, 1.02, 0.34), (-0.94, 0.42, 0.18), (-0.96, 0.12)], -15.6, -9.9, mat="rubber", bev=0.006, n=7)
    # ---- barrel: heavy, fluted, twin-chamber arrowhead brake
    br = L("BrlBody", [(8.6, 0.68), (9.9, 0.68), (10.5, 0.62), (24.6, 0.55), (25.1, 0.55)], mat=ST, segs=52)
    cut(br, join([radial(B("t", (0.17, 12.4, 0.22), 17.4, 0.0), a, 0.625, 0.0) for a in range(0, 360, 60)])); cut(br, L("t", [(24.0, 0.26), (25.6, 0.26)], segs=28))
    mz = P("MzBrake", [(-0.62, 25.0, 0.1), (0.62, 25.0, 0.1), (1.42, 26.15, 0.12), (1.42, 26.65, 0.12), (0.78, 26.75, 0.10), (1.46, 27.75, 0.12), (1.46, 28.35, 0.14), (0.60, 28.75, 0.2), (-0.60, 28.75, 0.2), (-1.46, 28.35, 0.14), (-1.46, 27.75, 0.12), (-0.78, 26.75, 0.10), (-1.42, 26.65, 0.12), (-1.42, 26.15, 0.12)], -0.72, 0.72, mat=ST, bev=0.010, n=6)
    both(mz, F("t", [(-1.7, -0.45, 0.3), (-0.7, -0.74, 0.3), (0.7, -0.74, 0.3), (1.7, -0.45, 0.3), (1.7, 0.45, 0.3), (0.7, 0.74, 0.3), (-0.7, 0.74, 0.3), (-1.7, 0.45, 0.3)], 24.0, 30.0, n=7))
    cut(mz, L("t", [(24.0, 0.27), (30.0, 0.27)], segs=28))
    for X in (26.05, 27.60): cut(mz, P("t", [(-1.8, X - 0.35), (0.0, X - 0.95), (1.8, X - 0.35), (1.8, X + 0.10), (0.0, X - 0.45), (-1.8, X + 0.10)], -0.40, 0.40))
    for sx in (1, -1): PIN("MzPin", 0.12, 0.05, 25.45, 0.0, x=sx * 0.80, mat=BR, segs=18)
    L("DarkBore", [(28.40, 0.262), (28.46, 0.262)], mat="dark", bev=0.0, segs=24)
    # ---- bipod folded back under the sleeve
    B("PodBlock", (1.30, 1.10, 0.62), 8.0, -1.36, mat=ST, bev=0.008); PIN("PodPin", 0.15, 2.10, 8.0, -1.46, mat=BR, segs=22)
    for sx in (1, -1):
        L("PodLeg", [(8.2, 0.20), (8.12, 0.24), (1.2, 0.24), (1.1, 0.20)], x=sx * 0.98, Z=-1.52, mat=ST, segs=24); L("PodShin", [(1.4, 0.16), (-1.2, 0.16)], x=sx * 0.98, Z=-1.52, mat=BR, segs=20)
        RV("PodCollar", [(1.0, 0.18), (1.0, 0.31), (1.55, 0.31), (1.55, 0.18)], x=sx * 0.98, Z=-1.52, mat=PK, segs=26); L("PodFoot", [(-1.1, 0.20), (-1.2, 0.27), (-1.9, 0.27), (-2.0, 0.20)], x=sx * 0.98, Z=-1.52, mat="rubber", segs=24)
    jp3.mark(n, "TxtA", "陸上自衛隊", -12.9, 0.52, 0.965, 0.34); jp3.mark(n, "TxtB", "対物狙撃銃  12.7mm", -5.35, -2.25, 0.895, 0.26); jp3.mark(n, "TxtC", "BARRETT M95  CAL .50", -5.35, -2.02, 0.895, 0.17); jp3.mark(n, "TxtD", "12.7mm × 5", -5.36, -2.62, 0.555, 0.20)
    jp3.ends(n, 28.72)
    jp3.mounts(n, sight=(-1.2, 1.34), under=(5.2, -1.60))
    return jp3.finish(n, {"Upper": "Upper", "Lower": "Lower", "Grip": "Grip", "Mag": "Mag", "Bolt": "Bolt", "Pad": "Pad", "Barrel": ["Brl", "Mz"], "Rail": "Rail", "Bipod": "Pod", "Text": "Txt", "Dark": "Dark"}, "M95.fbx", finish, bake, size, sub)
