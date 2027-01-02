# wt_sentry - the Engineer's sentry gun (Dec 26 2026): a belt-fed gun on a tripod, aimed by a street CCTV camera, fed by a car battery.
# Our own mesh. Inches, X = where it shoots. Turns: Head round Z at X=0; Gun up and down round the pin at (0, 29).
import jp3, math, bpy
CNAME = "WTSentry"
PIV = 29.0
def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    n = jp3.start(G, CNAME, GX=0.0, GZ=18.0)
    n.G["KINDS"]["se_od"] = dict(base=(0.060, 0.070, 0.036), wear=(0.26, 0.24, 0.20), metal=0, rough=0.60, edge=1.0, scratch=0.6, patch=0.8, mottle=0.45)
    n.G["KINDS"]["se_cam"] = dict(base=(0.40, 0.395, 0.36), wear=(0.22, 0.21, 0.19), metal=0, rough=0.58, edge=0.8, scratch=0.5, patch=1.2, mottle=0.5)
    n.G["KINDS"]["se_box"] = dict(base=(0.17, 0.175, 0.17), wear=(0.32, 0.32, 0.31), metal=0, rough=0.62, edge=0.7, scratch=0.5, patch=0.7, mottle=0.4)
    n.G["KINDS"]["se_tape"] = dict(base=(0.40, 0.27, 0.03), wear=(0.24, 0.20, 0.12), metal=0, rough=0.5, edge=0.6, scratch=0.4, patch=0.7, mottle=0.3)
    n.G["KINDS"]["se_red"] = dict(base=(0.16, 0.016, 0.012), wear=(0.24, 0.10, 0.08), metal=0, rough=0.62, edge=0.6, scratch=0.4, patch=0.6, mottle=0.4)
    S, F, L, RV, VL, B, PIN, radial, cut, join = n.S, n.F, n.L, n.RV, n.VL, n.B, n.PIN, n.radial, n.cut, n.join
    OD, ST, PK, BR = "se_od", "jp_steel", "jp_park", "jp_bright"
    P = n.P3; u = n.u
    def tube(name, pts, r, mat, poly=False, res=14, bres=5):  # pts = (X, Z, x)
        return n.E.sweep(n.G, name, n.c, [P(*p) for p in pts], u(r), mat=mat, res=res, bres=bres, kind="POLY" if poly else "BEZIER")
    pol = lambda a, r: (r * math.cos(math.radians(a)), r * math.sin(math.radians(a)))
    # ---------------------------------------------------------------- Base: hub, three legs, battery
    VL("BaseHub", [(14.6, 1.3), (14.8, 1.9), (15.4, 2.0), (15.6, 2.75), (18.2, 2.85), (18.4, 2.6), (18.9, 2.6), (19.0, 3.3), (19.7, 3.4), (19.8, 3.1)], 0.0, mat=OD, segs=56)
    VL("BasePost", [(8.6, 0.75), (8.8, 0.95), (14.8, 0.95)], 0.0, mat=ST, segs=28); VL("BaseKnob", [(7.7, 0.9), (7.9, 1.35), (8.5, 1.35), (8.7, 0.9)], 0.0, mat=PK, segs=12)
    for a in (0, 132, 228):
        X0, x0 = pol(a, 2.5); X1, x1 = pol(a, 12.6); X2, x2 = pol(a, 20.4)
        Zt, Zm, Zf = 17.2, 8.35, 1.5
        tube("BaseLegA", [(X0, Zt, x0), (X1, Zm, x1)], 0.92, OD, True)
        tube("BaseLegB", [(X0 + (X1 - X0) * 0.55, Zt + (Zm - Zt) * 0.55, x0 + (x1 - x0) * 0.55), (X2, Zf, x2)], 0.66, ST, True)
        # collar and its wing screw
        e = 0.06; tube("BaseCollar", [(X1 - (X1 - X0) * e, Zm + (Zt - Zm) * e, x1 - (x1 - x0) * e), (X1 + (X1 - X0) * e, Zm - (Zt - Zm) * e, x1 + (x1 - x0) * e)], 1.18, PK, True)
        tx, tn = -math.sin(math.radians(a)), math.cos(math.radians(a))
        tube("BaseWing", [(X1 + tx * 1.0, Zm, x1 + tn * 1.0), (X1 + tx * 2.1, Zm, x1 + tn * 2.1)], 0.28, BR, True); tube("BaseWingB", [(X1 + tx * 2.0, Zm - 0.8, x1 + tn * 2.0), (X1 + tx * 2.0, Zm + 0.8, x1 + tn * 2.0)], 0.22, BR, True)
        # hinge cheeks at the hub, foot plate with its spike
        for s in (-0.95, 0.95): tube("BaseHinge", [(X0 * 0.8 + tx * s, 17.3, x0 * 0.8 + tn * s), (X0 * 1.35 + tx * s, 16.9, x0 * 1.35 + tn * s)], 0.55, OD, True)
        tube("BaseHingePin", [(X0 * 1.12 + tx * -1.6, 17.1, x0 * 1.12 + tn * -1.6), (X0 * 1.12 + tx * 1.6, 17.1, x0 * 1.12 + tn * 1.6)], 0.26, BR, True)
        VL("BaseFoot", [(0.0, 1.9), (0.12, 2.15), (0.45, 2.15), (0.62, 1.7), (0.75, 0.9), (1.5, 0.75), (1.9, 0.5)], X2, x=x2, mat=PK, segs=30)
        # brace to the post
        X3, x3 = pol(a, 9.6); k = 9.6 / 12.6
        tube("BaseBrace", [(X0 * 0.35, 10.2, x0 * 0.35), (X3, Zt + (Zm - Zt) * ((9.6 - 2.5) / 10.1) - 0.5, x3)], 0.30, ST, True)
    VL("BaseSlide", [(9.6, 1.0), (9.7, 1.45), (10.8, 1.45), (10.9, 1.0)], 0.0, mat=PK, segs=28)
    # the car battery, behind and between the back legs
    bx = -15.0
    S("BatBox", [(bx - 3.6, 0.1, 0.3), (bx + 3.6, 0.1, 0.3), (bx + 3.6, 6.4, 0.15), (bx - 3.6, 6.4, 0.15)], 9.6, mat="jp_poly", bev=0.10)
    for i in range(7):
        for s in (1, -1): B("BatRib", (0.16, 0.30, 4.6), bx - 2.7 + i * 0.9, 3.0, x=s * 4.84, mat="jp_poly", bev=0.05)
    S("BatLid", [(bx - 3.75, 6.3, 0.1), (bx + 3.75, 6.3, 0.1), (bx + 3.75, 7.25, 0.35), (bx - 3.75, 7.25, 0.35)], 9.9, mat="se_box", bev=0.10)
    for i in range(6): VL("BatCell", [(7.2, 0.52), (7.42, 0.52), (7.48, 0.42)], bx - 1.9, x=-3.6 + i * 1.44, mat="jp_yellow", segs=18)
    for s, m in ((1, "se_red"), (-1, "jp_poly")):
        VL("BatPole", [(7.2, 0.62), (7.35, 0.62), (7.4, 0.42), (8.25, 0.36)], bx + 2.2, x=s * 3.5, mat="jp_alu", segs=24)
        S("BatClamp", [(bx + 1.4, 7.62, 0.2), (bx + 3.3, 7.62, 0.2), (bx + 3.3, 8.05, 0.2), (bx + 1.4, 8.05, 0.2)], 1.15, x=s * 3.5, mat=m, bev=0.08)
        PIN("BatBolt", 0.20, 1.6, bx + 3.05, 7.84, x=s * 3.5, mat=BR, segs=6)
        tube("BatCable", [(bx + 1.5, 7.85, s * 3.5), (bx - 0.6, 8.9, s * 3.1), (bx + 2.0, 10.6, s * 1.9), (-6.5, 12.6, s * 0.75), (-3.1, 16.4, s * 0.55), (-3.0, 18.4, s * 0.55)], 0.30, "se_red" if s > 0 else "rubber", res=22)
    S("BatStrap", [(bx - 0.45, 0.0), (bx + 0.45, 0.0), (bx + 0.45, 7.42, 0.2), (bx - 0.45, 7.42, 0.2)], 10.1, mat="jp_canvas", bev=0.05)
    for s in (1, -1): jp3.mark(n, "TxtBat", "12V", bx + 2.15, 1.7, s * 4.98, 1.15, mat="jp_white"); jp3.mark(n, "TxtBatAh", "70Ah", bx - 2.15, 1.7, s * 4.98, 0.95, mat="jp_white")
    # ---------------------------------------------------------------- Head: turntable, yoke, control box
    VL("HeadPlate", [(19.75, 3.0), (19.85, 3.9), (20.6, 3.95), (20.7, 3.7)], 0.0, mat=PK, segs=60)
    gear = VL("HeadGear", [(20.65, 3.3), (20.75, 3.45), (21.3, 3.45), (21.4, 3.3)], 0.0, mat=ST, segs=64)
    cut(gear, join([B("t", (0.18, 0.5, 1.2), 3.45 * math.cos(math.radians(a)), 21.0, x=3.45 * math.sin(math.radians(a))) for a in range(0, 360, 12)]))
    S("HeadBed", [(-3.6, 21.3, 0.1), (3.4, 21.3, 0.1), (3.4, 22.4, 0.3), (-3.6, 22.4, 0.3)], 6.2, mat=OD, bev=0.10)
    for s in (1, -1):
        ck = S("HeadCheek", [(-2.6, 22.2), (2.3, 22.2), (1.7, 27.0, 0.6), (1.45, 30.3, 1.0), (-1.45, 30.3, 1.0), (-1.9, 27.0, 0.6)], 0.42, x=s * 2.75, mat=OD, bev=0.06)
        cut(ck, S("t", [(-1.35, 23.4, 0.5), (1.2, 23.4, 0.5), (0.8, 26.3, 0.5), (-1.0, 26.3, 0.5)], 1.4, x=s * 2.75))
        PIN("HeadPivot", 1.05, 0.55, 0.0, PIV, x=s * 3.15, mat=PK, segs=36); PIN("HeadPivotB", 0.52, 0.5, 0.0, PIV, x=s * 3.5, mat=BR, segs=6)
        for X in (-2.0, 1.7): PIN("HeadBolt", 0.24, 0.26, X, 22.75, x=s * 3.05, mat=BR, segs=6)
    # the motor that turns it, with its pinion
    VL("HeadMotor", [(21.4, 1.35), (21.6, 1.5), (24.2, 1.5), (24.4, 1.3), (24.6, 0.5), (25.0, 0.45)], -4.9, mat="jp_alu", segs=34); S("HeadMotorArm", [(-5.9, 21.2, 0.2), (-3.0, 21.2, 0.2), (-3.0, 21.75, 0.1), (-5.9, 21.75, 0.1)], 3.0, mat=PK, bev=0.05); VL("HeadPinion", [(20.6, 0.62), (21.2, 0.62)], -4.2, mat=BR, segs=12)
    # the control box: a street junction box on the left cheek, its lid, screws, a switch, an aerial
    cx, cz, sx = -0.4, 25.4, 5.0
    B("HeadBox", (3.2, 5.6, 5.0), cx, cz, x=sx, mat="se_box", bev=0.22); B("HeadBoxLid", (0.34, 5.2, 4.6), cx, cz, x=sx + 1.72, mat="se_box", bev=0.12)
    for X in (-2.25, 2.25):
        for Z in (-1.95, 1.95): PIN("HeadBoxScrew", 0.24, 0.16, cx + X, cz + Z, x=sx + 1.92, mat=BR, segs=14)
    PIN("HeadSwitch", 0.42, 0.3, cx + 1.0, cz + 0.9, x=sx + 1.95, mat=PK, segs=20); B("HeadSwitchBar", (0.42, 0.24, 0.74), cx + 1.0, cz + 0.9, x=sx + 2.15, mat="jp_red", bev=0.05); PIN("HeadLamp", 0.26, 0.3, cx - 0.9, cz + 0.9, x=sx + 1.95, mat="jp_red", segs=18)
    jp3.mark(n, "HTxtA", "SENTRY 04", cx, cz - 0.7, sx + 1.90, 0.72, mat="jp_white"); jp3.mark(n, "HTxtB", "KEEP OUT OF ARC", cx, cz - 1.45, sx + 1.90, 0.42, mat="jp_red")
    VL("HeadAerial", [(27.9, 0.42), (28.5, 0.38), (28.6, 0.14), (36.5, 0.07), (36.6, 0.16), (36.9, 0.16)], cx - 2.0, x=sx, mat="rubber", segs=14)
    tube("HeadCable", [(cx - 2.4, cz - 2.3, sx), (cx - 3.6, cz - 3.4, sx - 1.0), (-4.4, 21.4, 2.2), (-3.4, 20.4, 1.2)], 0.26, "rubber", res=20)
    # the ammunition can on the right cheek
    ax = -5.35
    B("HeadCan", (3.9, 8.6, 6.0), 0.4, 24.6, x=ax, mat=OD, bev=0.20); B("HeadCanLid", (4.2, 8.9, 0.8), 0.4, 27.75, x=ax, mat=OD, bev=0.16)
    for Z in (22.8, 26.0): B("HeadCanRib", (4.04, 8.72, 0.34), 0.4, Z, x=ax, mat=OD, bev=0.08)
    S("HeadCanGrip", [(-1.6, 28.1), (2.4, 28.1), (2.4, 28.75, 0.3), (-1.6, 28.75, 0.3)], 0.5, x=ax - 1.0, mat=PK, bev=0.05); B("HeadCanLatch", (1.5, 0.3, 1.9), 4.85, 26.9, x=ax, mat=ST, bev=0.06)
    jp3.mark(n, "HTxtC", "200 RDS  BELT", 0.4, 24.4, ax - 1.98, 0.80, mat="jp_yellow")
    S("HeadCanArm", [(-2.6, 22.0, 0.2), (3.0, 22.0, 0.2), (3.0, 22.45, 0.1), (-2.6, 22.45, 0.1)], 1.6, x=-3.7, mat=PK, bev=0.05)
    # ---------------------------------------------------------------- Gun: receiver, barrel, belt, solenoid
    Z = PIV
    S("GunBody", [(-9.0, Z - 1.75, 0.3), (6.4, Z - 1.75, 0.3), (6.4, Z + 1.35, 0.25), (-9.0, Z + 1.35, 0.25)], 2.7, mat=ST, bev=0.07)
    S("GunCover", [(-6.2, Z + 1.3), (4.6, Z + 1.3), (4.6, Z + 1.85, 0.3), (2.4, Z + 2.55, 0.5), (-3.2, Z + 2.55, 0.5), (-6.2, Z + 1.95, 0.3)], 2.95, mat=PK, bev=0.09)
    for i in range(5): B("GunCoverRib", (2.2, 0.26, 0.16), -2.4 + i * 1.05, Z + 2.58, mat=PK, bev=0.04)
    S("GunTray", [(-1.6, Z + 0.35, 0.1), (3.0, Z + 0.35, 0.1), (3.0, Z + 1.25, 0.15), (-1.6, Z + 1.25, 0.15)], 1.5, x=-1.95, mat=ST, bev=0.05)
    for s in (1, -1):
        for X in (-7.4, -4.6, 5.2): jp3.screw(n, "GunRivet", X, Z - 1.0, s * 1.36, r=0.20, h=0.10)
        S("GunSidePlate", [(-4.0, Z - 1.35, 0.3), (3.6, Z - 1.35, 0.3), (3.6, Z - 0.35, 0.3), (-4.0, Z - 0.35, 0.3)], 0.14, x=s * 1.40, mat=PK, bev=0.04)
    PIN("GunTrunnion", 0.62, 5.2, 0.0, Z, mat=BR, segs=28)
    # back plate and the solenoid that pulls the trigger
    S("GunBack", [(-9.9, Z - 1.95, 0.3), (-8.9, Z - 1.95, 0.3), (-8.9, Z + 1.55, 0.3), (-9.9, Z + 1.55, 0.3)], 3.0, mat=PK, bev=0.08); L("GunSolenoid", [(-13.2, 0.75), (-13.0, 0.95), (-9.9, 0.95)], Z=Z - 0.4, mat="jp_alu", segs=30)
    for i in range(6): RV("GunSolRing", [(-12.6 + i * 0.45, 0.93), (-12.6 + i * 0.45, 1.06), (-12.42 + i * 0.45, 1.06), (-12.42 + i * 0.45, 0.93)], Z=Z - 0.4, mat="jp_brass", segs=30)
    tube("GunWire", [(-12.9, Z + 0.3, 0.3), (-13.6, Z + 1.6, 1.0), (-10.2, Z + 2.6, 1.7), (-6.4, Z + 3.4, 1.0)], 0.17, "rubber", res=18)
    # the barrel: jacket with its slots, barrel, hider; the gas tube under it
    jk = L("GunJacket", [(6.3, 1.10), (6.6, 1.22), (15.6, 1.22), (15.9, 1.10)], Z=Z + 0.1, mat=PK, segs=44); cut(jk, L("t", [(6.0, 0.98), (16.4, 0.98)], Z=Z + 0.1, segs=36))
    cut(jk, join([radial(S("t", [(7.4 + i * 2.05, Z + 0.1 + 0.9 - 0.0), (8.9 + i * 2.05, Z + 0.1 + 0.9), (8.9 + i * 2.05, Z + 0.1 + 1.6), (7.4 + i * 2.05, Z + 0.1 + 1.6)], 0.52), a + (22.5 if i % 2 else 0), 0.0, 0.0) if False else B("t", (0.50, 1.45, 3.4), 8.1 + i * 2.05, Z + 0.1) for i in range(4) for a in (0,)]))
    cut(jk, join([B("t", (3.4, 1.45, 0.50), 8.1 + i * 2.05, Z + 0.1) for i in range(4)]))
    bb = L("GunBarrel", [(6.0, 0.70), (15.0, 0.66), (15.2, 0.58), (26.0, 0.54), (26.2, 0.50)], Z=Z + 0.1, mat=ST, segs=36)
    hd = L("GunHider", [(25.4, 0.70), (25.6, 0.80), (28.6, 0.86), (28.9, 0.78)], Z=Z + 0.1, mat=PK, segs=32); cut(hd, L("t", [(26.6, 0.46), (29.4, 0.52)], Z=Z + 0.1, segs=26)); cut(hd, join([B("t", (0.26, 1.7, 2.4), 27.6, Z + 0.1), B("t", (2.4, 1.7, 0.26), 27.6, Z + 0.1)]))
    L("GunGas", [(6.3, 0.46), (17.0, 0.46), (17.2, 0.36)], Z=Z - 1.35, mat=ST, segs=24); S("GunGasBlock", [(16.6, Z - 1.95, 0.2), (18.0, Z - 1.95, 0.2), (18.0, Z + 0.75, 0.3), (16.6, Z + 0.75, 0.3)], 1.35, mat=PK, bev=0.06)
    S("GunFront", [(5.6, Z - 1.95, 0.2), (6.9, Z - 1.95, 0.2), (6.9, Z + 1.45, 0.3), (5.6, Z + 1.45, 0.3)], 2.9, mat=PK, bev=0.07)
    # the belt: from the can up over the edge into the tray
    path = [(0.8, 27.9, -5.3), (0.8, 29.6, -5.2), (0.8, 30.55, -4.3), (0.8, 30.35, -3.3), (0.8, 30.0, -2.4)]
    def along(t):
        k = t * (len(path) - 1); i = min(int(k), len(path) - 2); f = k - i
        g = lambda a, b, c, d: 0.5 * ((2 * b) + (-a + c) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (-a + 3 * b - 3 * c + d) * f ** 3)
        q = [path[max(i - 1, 0)], path[i], path[i + 1], path[min(i + 2, len(path) - 1)]]
        return tuple(g(q[0][j], q[1][j], q[2][j], q[3][j]) for j in range(3))
    for i in range(11):
        X, Zb, xb = along(i / 10)
        L("BeltCase", [(X - 1.9, 0.20), (X - 1.86, 0.235), (X - 0.1, 0.225), (X + 0.15, 0.13), (X + 0.42, 0.125)], Z=Zb, x=xb, mat="jp_brass", segs=16); L("BeltTip", [(X + 0.40, 0.112), (X + 0.80, 0.075), (X + 1.02, 0.02)], Z=Zb, x=xb, mat="jp_raw", segs=14)
        RV("BeltLink", [(X - 1.2, 0.225), (X - 1.2, 0.285), (X - 0.62, 0.285), (X - 0.62, 0.225)], Z=Zb, x=xb, mat=PK, segs=16)
    # ---------------------------------------------------------------- the camera on top
    cz = Z + 5.15
    S("CamFoot", [(-3.4, Z + 2.4), (1.2, Z + 2.4), (0.4, Z + 3.5, 0.3), (-2.6, Z + 3.5, 0.3)], 1.5, mat=PK, bev=0.07)
    for s in (1, -1): PIN("CamPin", 0.30, 0.3, -1.1, Z + 3.0, x=s * 0.85, mat=BR, segs=6)
    cb = S("Cam", [(-6.8, cz - 1.55, 0.35), (4.6, cz - 1.55, 0.35), (4.6, cz + 1.45, 0.35), (-6.8, cz + 1.45, 0.35)], 3.5, mat="se_cam", bev=0.14, n=6)
    cut(cb, B("t", (2.9, 0.9, 2.4), 4.6, cz - 0.05))
    S("CamShade", [(-6.3, cz + 1.62), (6.6, cz + 1.62), (6.6, cz + 1.80), (-6.3, cz + 1.80)], 4.3, mat="se_cam", bev=0.05)
    for s in (1, -1): S("CamShadeSide", [(-6.3, cz + 0.55), (5.9, cz + 0.55), (6.6, cz + 1.80), (-6.3, cz + 1.80)], 0.16, x=s * 2.10, mat="se_cam", bev=0.04)
    B("CamGlass", (2.86, 0.12, 2.36), 4.22, cz - 0.05, mat="glass_dark", bev=0.0); RV("CamRing", [(4.2, 0.82), (4.2, 1.02), (4.62, 0.98), (4.62, 0.82)], Z=cz - 0.05, mat=PK, segs=40); L("CamLens", [(4.25, 0.80), (4.34, 0.74), (4.42, 0.45)], Z=cz - 0.05, mat="glass_dark", segs=36, bev=0.0)
    B("CamBack", (3.1, 0.3, 2.6), -6.9, cz - 0.05, mat="se_box", bev=0.1); L("CamGland", [(-8.1, 0.36), (-7.9, 0.45), (-7.0, 0.45)], Z=cz - 0.6, mat="rubber", segs=20)
    tube("CamCable", [(-7.9, cz - 0.6, 0.0), (-9.4, cz - 0.9, 0.2), (-9.0, Z + 2.9, 1.5), (-6.8, Z + 1.0, 2.0), (-5.2, Z - 0.6, 1.7)], 0.24, "rubber", res=20)
    S("CamTape", [(-3.3, cz - 1.62, 0.35), (-1.9, cz - 1.62, 0.35), (-1.9, cz + 1.52, 0.35), (-3.3, cz + 1.52, 0.35)], 3.64, mat="se_tape", bev=0.05, n=6)
    jp3.mark(n, "GTxtA", "CCTV 11", 1.4, cz - 0.25, 1.76, 0.95, mat="jp_poly"); jp3.mark(n, "GTxtB", "CCTV 11", 1.4, cz - 0.25, -1.76, 0.95, mat="jp_poly")
    jp3.ends(n, 28.9, PIV + 0.1)
    return jp3.finish(n, {"Base": ["Base", "Bat", "TxtBat"], "Head": ["Head", "HTxt"], "Gun": "Gun", "Cam": ["Cam", "Belt", "GTxt"]}, "WTSentry.fbx", finish, bake, size, sub)
