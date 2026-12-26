# gustaf - Carl Gustaf M3, the JGSDF 84 mm recoilless rifle (Dec 24 2026). Inches: X forward of the trigger grip, Z above the
# bore. Wrapped fibre tube in olive with steel rings, flared venturi that swings open on its hinge (AtHinge), trigger grip and
# front grip, shoulder piece, folding sight on the left, carry handle, rubber muzzle ring. Round group = the 84 mm shell that
# flies (its own part so the game can copy it).
import jp3, math
CNAME = "Gustaf"


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    n = jp3.start(G, CNAME, GX=0.0, GZ=-4.55)
    S, F, P, L, RV, VL, B, PIN, radial, cut, both, join, lin = n.S, n.F, n.P, n.L, n.RV, n.VL, n.B, n.PIN, n.radial, n.cut, n.both, n.join, n.lin
    ST, OD, PO, BR, AL, PK = "jp_steel", "jp_od", "jp_poly", "jp_bright", "jp_alu", "jp_park"
    R = 1.98
    # ---- tube: hollow, slightly thicker over the chamber, wound-fibre bands
    RV("TubeBody", [(-12.0, 1.66), (-12.0, 2.16), (-11.6, 2.22), (-4.4, 2.22), (-3.6, 2.04), (-2.6, R), (17.0, R), (17.2, 1.94), (17.2, 1.66)], mat=n.M(OD, ribs=16.0), segs=72, bev=0.006)
    for X, w in ((-11.9, 0.62), (-4.9, 0.50), (3.4, 0.55), (10.9, 0.55)): RV("SteelBand", [(X, 1.98), (X, 2.30 if X < -4 else 2.10), (X + 0.06, 2.34 if X < -4 else 2.14), (X + w - 0.06, 2.34 if X < -4 else 2.14), (X + w, 2.30 if X < -4 else 2.10), (X + w, 1.98)], mat=ST, segs=72, bev=0.006)
    RV("RubberMuzzle", [(16.5, 1.70), (16.5, 2.12), (16.7, 2.26), (18.0, 2.26), (18.3, 2.08), (18.3, 1.72)], mat="rubber", segs=72, bev=0.010)
    cut(n.c.objects["RubberMuzzle"], join([radial(B("t", (0.16, 1.0, 0.12), 17.35, 0.0), a, 2.27, 0.0) for a in range(0, 360, 15)]))
    RV("DarkLiner", [(-11.9, 1.655), (-11.9, 1.60), (18.2, 1.60), (18.2, 1.655)], mat="jp_raw", segs=56, bev=0.0)
    # ---- venturi: steel cone with a locking ring and hinge, opens to the left
    RV("BreakCone", [(-12.05, 1.62), (-12.05, 2.30), (-12.6, 2.36), (-13.3, 2.10), (-14.0, 1.72), (-15.0, 1.86), (-18.2, 2.95), (-19.6, 3.34), (-19.75, 3.34), (-19.75, 3.18), (-18.3, 2.78), (-15.1, 1.66), (-14.1, 1.44), (-13.2, 1.62)], mat=ST, segs=80, bev=0.008)
    RV("BreakLip", [(-19.3, 3.20), (-19.3, 3.44), (-19.85, 3.46), (-19.85, 3.18)], mat=PK, segs=80, bev=0.010)
    kn = RV("BreakRing", [(-12.95, 2.16), (-12.95, 2.48), (-12.15, 2.48), (-12.15, 2.16)], mat=PK, segs=72, bev=0.006)
    cut(kn, join([radial(B("t", (0.14, 0.84, 0.14), -12.55, 0.0), a, 2.50, 0.0) for a in range(0, 360, 12)]))
    for a in (40, 90, 140, 220, 270, 320): radial(B("BreakGusset", (0.16, 2.6, 0.9), -15.9, 0.0, mat=ST, bev=0.010), a, 2.18, 0.0)
    S("BreakLever", [(-12.9, 2.30, 0.1), (-11.7, 2.44, 0.1), (-9.9, 2.62, 0.2), (-9.7, 2.84, 0.1), (-10.1, 2.92, 0.1), (-11.8, 2.72, 0.2), (-12.9, 2.62, 0.1)], 0.52, mat=BR, bev=0.010)
    VL("SteelHinge", [(-0.95, 0.30), (0.95, 0.30)], -12.0, x=2.44, mat=BR, segs=28); VL("SteelHingeC", [(-1.08, 0.17), (1.08, 0.17)], -12.0, x=2.44, mat=ST, segs=20)
    B("SteelHingeA", (0.62, 1.2, 1.3), -11.45, 0.0, x=2.22, mat=ST, bev=0.012)
    # ---- firing mechanism on the right: long tube with the cocking lever
    L("SteelMech", [(-10.9, 0.30), (-10.8, 0.34), (2.6, 0.34), (2.8, 0.28)], x=-2.30, Z=-0.70, mat=ST, segs=32)
    for X in (-10.0, -5.0, 0.6): S("SteelMechClamp", [(X, -1.10, 0.1), (X + 0.5, -1.10, 0.1), (X + 0.5, -0.25, 0.1), (X, -0.25, 0.1)], 0.9, x=-2.18, mat=PK, bev=0.010)
    S("SteelCock", [(1.0, -0.55, 0.05), (1.5, -0.55, 0.05), (1.8, 0.35, 0.12), (1.55, 0.72, 0.15), (1.2, 0.72, 0.1), (1.15, 0.30, 0.1)], 0.20, x=-2.62, mat=BR, bev=0.010); PIN("SteelCockKnob", 0.26, 0.62, 1.42, 0.62, x=-2.82, mat=PO, segs=28)
    # ---- grip frame and grips
    S("FrameBody", [(-2.6, -1.55), (4.6, -1.55), (4.6, -2.15, 0.2), (3.4, -2.60, 0.3), (-1.8, -2.60, 0.2), (-2.6, -2.15, 0.2)], 1.05, mat=PK, bev=0.012)
    cut(n.c.objects["FrameBody"], L("t", [(-4.0, 1.97), (6.0, 1.97)], segs=64))
    zs = [-2.45, -2.8, -3.4, -4.1, -4.8, -5.5, -6.1, -6.45]
    jp3.grip(n, "GripBody", zs, [(-2.45, 0.80), (-3.4, 0.62), (-4.8, 0.22), (-6.45, -0.30)], [(-2.45, -1.10), (-3.0, -0.98), (-3.8, -1.12), (-5.0, -1.52), (-6.45, -2.02)], [(-2.45, 0.54), (-4.1, 0.62), (-6.45, 0.66)], mat="grip_stipple", flutes=(-3.5, -4.3, -5.1))
    jp3.guard(n, "FrameGuard", 0.55, 3.35, -2.52, -3.82, ST, w=0.58, t=0.14, r=0.45); jp3.trigger(n, 1.35, -2.50, mat=BR, name="FrameTrigger", s=1.0)
    PIN("FrameSafety", 0.17, 1.30, -0.55, -2.15, mat=BR, segs=22)
    S("FrontBlock", [(6.3, -1.55), (8.9, -1.55), (8.7, -2.55, 0.2), (6.5, -2.55, 0.2)], 1.00, mat=PK, bev=0.012); cut(n.c.objects["FrontBlock"], L("t", [(5.0, 1.97), (10.0, 1.97)], segs=64))
    zf = [-2.45, -2.9, -3.6, -4.4, -5.2, -5.9, -6.2]
    jp3.grip(n, "GripFront", zf, [(-2.45, 8.45), (-4.4, 8.62), (-6.2, 8.75)], [(-2.45, 6.80), (-4.4, 6.92), (-6.2, 6.98)], [(-2.45, 0.60), (-4.4, 0.70), (-6.2, 0.66)], mat="grip_stipple", flutes=(-3.2, -3.9, -4.6, -5.3))
    # ---- shoulder piece: padded saddle on a sliding clamp, with a folded monopod
    S("ShoulderClamp", [(-9.4, -1.70), (-7.0, -1.70), (-7.2, -2.75, 0.2), (-9.2, -2.75, 0.2)], 1.10, mat=PK, bev=0.012); cut(n.c.objects["ShoulderClamp"], L("t", [(-12, 2.21), (-5.0, 2.21)], segs=64))
    pd = S("ShoulderPad", [(-5.7, -2.62, 0.2), (-11.2, -2.62, 0.2), (-11.7, -4.30, 0.4), (-10.9, -4.42, 0.3), (-9.7, -3.55, 0.7), (-7.4, -3.55, 0.7), (-6.0, -4.55, 0.4), (-5.3, -4.30, 0.3)], 2.10, mat="rubber", bev=0.030, n=9)
    cut(pd, join([B("t", (0.12, 7.0, 0.16), -8.5, -2.95, x=sx * 1.05) for sx in (1, -1)] + [B("t", (0.12, 7.0, 0.16), -8.5, -3.25, x=sx * 1.05) for sx in (1, -1)]))
    # ---- iron sight and optic bracket on the left
    S("SightBracket", [(-1.2, 0.10, 0.1), (2.6, 0.10, 0.1), (2.6, 1.10, 0.2), (-1.2, 1.10, 0.2)], 0.62, x=2.20, mat=PK, bev=0.012)
    ob = S("SightBody", [(-2.4, 1.02, 0.25), (3.0, 1.02, 0.25), (3.3, 1.35, 0.2), (3.3, 2.35, 0.3), (2.6, 2.62, 0.3), (-1.9, 2.62, 0.3), (-2.6, 2.2, 0.3)], 1.42, x=2.62, mat=OD, bev=0.020, n=8)
    L("SightTube", [(3.1, 0.66), (4.6, 0.70), (4.75, 0.64)], x=2.62, Z=1.85, mat=ST, segs=44); cut(n.c.objects["SightTube"], L("t", [(4.1, 0.56), (5.0, 0.56)], x=2.62, Z=1.85, segs=36)); L("LensObj", [(4.34, 0.565), (4.40, 0.565)], x=2.62, Z=1.85, mat="glass_dark", bev=0.0, segs=36)
    RV("SightEye", [(-4.3, 0.42), (-4.3, 0.74), (-3.9, 0.82), (-2.4, 0.62), (-2.4, 0.42)], x=2.62, Z=1.85, mat="rubber", segs=40, bev=0.010); L("LensOc", [(-3.80, 0.43), (-3.74, 0.43)], x=2.62, Z=1.85, mat="glass_dark", bev=0.0, segs=30)
    VL("SightDrum", [(2.60, 0.46), (2.92, 0.46), (3.0, 0.40)], 0.4, x=2.62, mat=ST, segs=36); cut(n.c.objects["SightDrum"], join([B("t", (0.06, 0.06, 0.4), 0.4 + 0.47 * math.cos(math.radians(a)), 2.78, x=2.62 + 0.47 * math.sin(math.radians(a))) for a in range(0, 360, 18)]))
    for X in (-1.4, 2.2): jp3.screw(n, "SightScrew", X, 1.35, 3.34, 0.13, mat=BR)
    S("SteelLeafF", [(12.0, 1.95), (12.5, 1.95), (12.4, 3.15, 0.08), (12.15, 3.15, 0.08)], 0.16, x=0.9, mat=ST, bev=0.006); B("SteelLeafB", (0.7, 1.0, 0.3), 12.25, 1.98, x=0.9, mat=ST, bev=0.010)
    # ---- carry handle on top, sling loops
    for X in (4.6, 9.0): S("CarryPost", [(X - 0.35, 1.85), (X + 0.35, 1.85), (X + 0.22, 3.05, 0.1), (X - 0.22, 3.05, 0.1)], 0.55, mat=PK, bev=0.012)
    L("CarryBar", [(4.1, 0.24), (4.2, 0.30), (9.4, 0.30), (9.5, 0.24)], Z=3.12, mat=PK, segs=28); L("CarryGrip", [(5.0, 0.38), (5.1, 0.44), (8.5, 0.44), (8.6, 0.38)], Z=3.12, mat="rubber", segs=36); cut(n.c.objects["CarryGrip"], join([RV("t", [(5.4 + i * 0.4, 0.41), (5.4 + i * 0.4, 0.6), (5.52 + i * 0.4, 0.6), (5.52 + i * 0.4, 0.41)], Z=3.12, segs=36) for i in range(8)]))
    for X in (-6.2, 15.3): n.E.sweep(G, "SteelLoop", n.c, [n.P3(X, -1.95, -0.8), n.P3(X, -2.55, -0.75), n.P3(X, -2.75, 0.0), n.P3(X, -2.55, 0.75), n.P3(X, -1.95, 0.8)], n.u(0.085), mat=BR)
    # ---- the 84 mm round: sits in the chamber, nose forward; ogive, body with a driving band, crimped case
    L("RoundNose", [(-1.0, 1.52), (0.2, 1.46), (1.6, 1.20), (2.6, 0.80), (3.0, 0.46), (3.6, 0.42), (3.75, 0.28)], mat=OD, segs=52); L("RoundFuse", [(3.7, 0.30), (4.2, 0.27), (4.35, 0.12)], mat="jp_brass", segs=32)
    L("RoundBody", [(-6.4, 1.30), (-5.6, 1.50), (-1.0, 1.53)], mat=OD, segs=52); RV("RoundBand", [(-3.2, 1.50), (-3.2, 1.585), (-2.7, 1.585), (-2.7, 1.50)], mat="jp_brass", segs=52); RV("RoundYel", [(-1.5, 1.52), (-1.5, 1.545), (-1.2, 1.545), (-1.2, 1.52)], mat="jp_yellow", segs=52)
    L("RoundTail", [(-9.0, 0.42), (-8.8, 0.5), (-6.4, 0.62)], mat=ST, segs=32)
    for a in range(0, 360, 60): radial(B("RoundFin", (0.09, 1.7, 0.95), -8.0, 0.0, mat=ST, bev=0.004), a, 0.95, 0.0)
    jp3.mark(n, "TxtA", "84mm無反動砲", 13.9, 0.0, 2.006, 0.62); jp3.mark(n, "TxtB", "後方注意", -8.2, 0.22, 2.246, 0.58, mat="jp_yellow"); jp3.mark(n, "TxtC", "BACKBLAST AREA  CLEAR BEFORE FIRING", -8.2, -0.36, 2.236, 0.20); jp3.mark(n, "TxtD", "陸上自衛隊  普通科", 13.9, 0.0, -2.006, 0.42)
    jp3.ends(n, 18.32)
    jp3.mounts(n); n.marker("AtHinge", n.c, (n.u(2.44), n.Y(-12.0), n.Zc(0.0)), 0.05)
    return jp3.finish(n, {"Tube": "Tube", "Steel": "Steel", "Break": "Break", "Frame": ["Frame", "Front"], "Grip": "GripBody", "Foregrip": "GripFront", "Shoulder": "Shoulder", "Sight": "Sight", "Lens": "Lens", "Carry": "Carry", "Rubber": "Rubber", "Round": "Round", "Text": "Txt", "Dark": "Dark"}, "Gustaf.fbx", finish, bake, size, sub)
