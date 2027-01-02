# rpg7 - the Pact's 40 mm shoulder launcher with its over-calibre rocket (Jan 2 2027). Our own mesh. Inches: X forward of the
# trigger grip, Z above the bore. Steel tube with the swollen chamber under a two-part wooden shroud, flared nozzle with a
# splash plate, grip frame with an outside hammer, rear hold, wooden front hold, folding irons, 2.7x sight on the left.
# Round group = the rocket (the game hides it when the tube is empty and lets it fly).
import jp3, math
CNAME = "RPG7"


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    n = jp3.start(G, CNAME, GX=0.0, GZ=-3.60)
    K = G["KINDS"]
    K["rpg_steel"] = dict(base=(0.040, 0.042, 0.046), wear=(0.36, 0.35, 0.33), metal=1, rough=0.50, scratch=0.5, patch=0.7, mottle=0.4)
    K["rpg_heat"] = dict(base=(0.085, 0.070, 0.062), wear=(0.34, 0.30, 0.26), metal=1, rough=0.56, scratch=0.45, patch=0.9, mottle=0.9)
    K["rpg_wood"] = dict(base=(0.155, 0.060, 0.022), wear=(0.36, 0.20, 0.10), metal=0, rough=0.38, grain=1.0, edge=0.8, mottle=0.55, patch=0.6)
    K["rpg_olive"] = dict(base=(0.060, 0.070, 0.034), wear=(0.24, 0.25, 0.19), metal=0, rough=0.50, edge=0.8, scratch=0.4, patch=0.5, mottle=0.35)
    K["rpg_band"] = dict(base=(0.018, 0.018, 0.017), wear=(0.16, 0.16, 0.15), metal=0, rough=0.55, edge=0.6)
    K["rpg_foil"] = dict(base=(0.34, 0.31, 0.22), wear=(0.52, 0.50, 0.42), metal=1, rough=0.44, scratch=0.5, patch=0.4, mottle=0.4)
    S, F, P, L, RV, VL, B, PIN, radial, cut, both, join, M = n.S, n.F, n.P, n.L, n.RV, n.VL, n.B, n.PIN, n.radial, n.cut, n.both, n.join, n.M
    ST, HT, WD, OL, BR, PK, AL = "rpg_steel", "rpg_heat", "rpg_wood", "rpg_olive", "jp_bright", "jp_park", "jp_alu"
    # ---- launch tube, muzzle ring with the notch for the rocket's pin
    RV("TubeBody", [(-9.2, 0.80), (-9.2, 0.95), (10.0, 0.95), (10.2, 1.02), (10.5, 1.06), (11.3, 1.06), (11.4, 1.00), (11.4, 0.80)], mat=ST, segs=64, bev=0.006)
    cut(n.c.objects["TubeBody"], B("t", (0.24, 1.0, 0.6), 11.2, 1.0))
    RV("DarkLiner", [(-9.0, 0.795), (-9.0, 0.76), (11.2, 0.76), (11.2, 0.795)], mat="jp_raw", segs=48, bev=0.0)
    for X in (3.3, 9.5): RV("TubeRing", [(X, 0.93), (X, 1.02), (X + 0.06, 1.05), (X + 0.30, 1.05), (X + 0.36, 1.02), (X + 0.36, 0.93)], mat=PK, segs=56, bev=0.004)
    # ---- the chamber: swells behind the grips, narrows again, then the nozzle with its splash plate
    RV("ChamberBody", [(-9.0, 0.80), (-9.0, 0.97), (-9.8, 1.10), (-10.9, 1.44), (-19.2, 1.44), (-20.3, 1.20), (-20.9, 1.02), (-20.9, 0.84)], mat=HT, segs=64, bev=0.006)
    RV("VenturiCone", [(-20.7, 0.84), (-20.7, 1.16), (-21.3, 1.20), (-21.7, 1.10), (-22.6, 1.26), (-25.2, 2.04), (-26.3, 2.34), (-26.45, 2.34), (-26.45, 2.22), (-25.3, 1.92), (-22.7, 1.10), (-21.7, 0.92)], mat=HT, segs=72, bev=0.008)
    RV("VenturiLip", [(-26.2, 2.24), (-26.2, 2.46), (-26.3, 2.50), (-26.55, 2.50), (-26.6, 2.44), (-26.6, 2.20)], mat=ST, segs=72, bev=0.008)
    RV("VenturiRing", [(-21.25, 1.12), (-21.25, 1.34), (-20.75, 1.34), (-20.75, 1.12)], mat=PK, segs=56, bev=0.006)
    cut(n.c.objects["VenturiRing"], join([radial(B("t", (0.12, 0.6, 0.12), -21.0, 0.0), a, 1.36, 0.0) for a in range(0, 360, 20)]))
    for a in (30, 90, 150, 210, 270, 330): radial(B("VenturiRib", (0.10, 2.5, 0.50), -23.7, 0.0, mat=ST, bev=0.008), a, 1.60, 0.0)
    # ---- the wooden shroud: two halves, finger grooves, steel bands with screws
    sh = RV("WoodShroud", [(-19.5, 1.46), (-19.5, 1.72), (-19.2, 1.84), (-11.5, 1.84), (-11.0, 1.74), (-10.7, 1.50), (-10.7, 1.46)], mat=WD, segs=64, bev=0.020)
    cut(sh, join([RV("t", [(X, 1.78), (X, 2.1), (X + 0.16, 2.1), (X + 0.16, 1.78)], segs=64) for X in (-18.2, -17.7, -17.2, -16.7, -16.2, -15.7)]))
    for s_ in (1, -1): cut(sh, B("t", (0.9, 9.6, 0.035), -15.1, 0.0, x=s_ * 1.72))
    for X in (-18.95, -12.3):
        RV("SteelBand", [(X, 1.80), (X, 1.88), (X + 0.05, 1.905), (X + 0.45, 1.905), (X + 0.50, 1.88), (X + 0.50, 1.80)], mat=ST, segs=64, bev=0.004)
        B("SteelLug", (0.40, 0.50, 0.34), X + 0.25, -1.96, mat=ST, bev=0.008); PIN("SteelLugPin", 0.09, 0.52, X + 0.25, -2.00, mat=BR, segs=14)
    # ---- grip frame, trigger grip, outside hammer
    fr = S("FrameBody", [(-2.5, -0.60), (3.3, -0.60), (3.3, -1.30, 0.15), (2.3, -1.78, 0.30), (-1.5, -1.92, 0.20), (-2.5, -1.40, 0.25)], 0.92, mat=PK, bev=0.012)
    cut(fr, L("t", [(-4.0, 0.945), (5.0, 0.945)], segs=56))
    for X in (-2.0, 2.8): RV("FrameClamp", [(X, 0.94), (X, 1.06), (X + 0.5, 1.06), (X + 0.5, 0.94)], mat=PK, segs=56, bev=0.006)
    zs = [-1.75, -2.1, -2.7, -3.4, -4.1, -4.8, -5.3]
    jp3.grip(n, "GripBody", zs, [(-1.75, 0.66), (-2.7, 0.48), (-4.1, 0.06), (-5.3, -0.38)], [(-1.75, -1.05), (-2.3, -0.96), (-3.2, -1.12), (-4.4, -1.56), (-5.3, -1.92)], [(-1.75, 0.46), (-3.2, 0.55), (-5.3, 0.56)], mat=WD, cap=PK)
    for s_ in (1, -1):
        S("GripPanel", [(0.22, -2.35, 0.2), (0.02, -3.6, 0.2), (-0.50, -4.95, 0.2), (-1.60, -4.80, 0.25), (-1.10, -3.4, 0.3), (-0.82, -2.45, 0.2)], 0.07, x=s_ * 0.545, mat=M(WD, checker=24.0), bev=0.005); PIN("GripScrew", 0.13, 0.06, -0.62, -3.55, x=s_ * 0.60, mat=BR, segs=18)
    jp3.guard(n, "FrameGuard", 0.45, 3.05, -1.72, -2.98, ST, w=0.46, t=0.13, r=0.42); jp3.trigger(n, 1.15, -1.72, mat=BR, name="FrameTrigger", s=0.95)
    S("FrameHammer", [(-2.10, -1.55, 0.08), (-1.70, -1.70, 0.08), (-1.85, -1.05, 0.1), (-2.55, -0.80, 0.14), (-3.10, -1.00, 0.10), (-3.05, -1.22, 0.06), (-2.55, -1.10, 0.10)], 0.34, mat=ST, bev=0.008); cut(n.c.objects["FrameHammer"], join([B("t", (0.5, 0.05, 0.05), -2.72 - 0.10 * i, -0.90 - 0.04 * i) for i in range(4)]))
    PIN("FrameSafety", 0.14, 1.10, -0.95, -1.52, mat=BR, segs=20); PIN("FramePin", 0.09, 1.00, 1.95, -1.28, mat=BR, segs=14); PIN("FramePinB", 0.09, 1.00, -1.70, -1.22, mat=BR, segs=14)
    # ---- rear hold: a short wooden handle
    cl = S("FrameRear", [(-7.7, -0.55), (-5.5, -0.55), (-5.6, -1.35, 0.15), (-7.6, -1.35, 0.15)], 0.88, mat=PK, bev=0.010); cut(cl, L("t", [(-9.0, 0.945), (-4.0, 0.945)], segs=56))
    RV("FrameRearClamp", [(-7.1, 0.94), (-7.1, 1.06), (-6.1, 1.06), (-6.1, 0.94)], mat=PK, segs=56, bev=0.006)
    zr = [-1.30, -1.7, -2.4, -3.2, -4.0, -4.6]
    jp3.grip(n, "WoodRear", zr, [(-1.30, -5.95), (-2.6, -5.86), (-4.6, -5.94)], [(-1.30, -7.15), (-2.6, -7.22), (-4.6, -7.36)], [(-1.30, 0.44), (-2.6, 0.56), (-4.6, 0.50)], mat=WD, cap=PK, flutes=(-2.1, -2.7, -3.3))
    # ---- front hold: a ribbed wooden sleeve
    wf = RV("FrontWood", [(4.3, 0.95), (4.3, 1.22), (4.5, 1.34), (8.9, 1.34), (9.1, 1.22), (9.1, 0.95)], mat=WD, segs=64, bev=0.018)
    cut(wf, join([RV("t", [(X, 1.27), (X, 1.6), (X + 0.18, 1.6), (X + 0.18, 1.27)], segs=64) for X in (5.0, 5.55, 6.1, 6.65, 7.2, 7.75, 8.3)]))
    for s_ in (1, -1): cut(wf, B("t", (0.7, 5.0, 0.030), 6.7, 0.0, x=s_ * 1.28))
    # ---- folding irons
    B("SightFrontBase", (0.56, 0.60, 0.30), 9.68, 1.14, mat=ST, bev=0.008); sf = F("SightFrontLeaf", [(-0.24, 1.22), (0.24, 1.22), (0.24, 2.30, 0.10), (-0.24, 2.30, 0.10)], 9.60, 9.76, mat=ST, bev=0.004); cut(sf, B("t", (0.30, 0.5, 0.62), 9.68, 1.92)); VL("SightFrontPost", [(1.60, 0.045), (2.08, 0.035)], 9.68, mat=BR, segs=10)
    B("SightRearBase", (0.60, 0.80, 0.30), 1.1, 1.14, mat=ST, bev=0.008); sr = F("SightRearLeaf", [(-0.30, 1.22), (0.30, 1.22), (0.30, 2.66, 0.10), (-0.30, 2.66, 0.10)], 1.02, 1.16, mat=ST, bev=0.004); cut(sr, B("t", (0.34, 0.5, 1.10), 1.09, 1.92)); B("SightRearSlide", (0.66, 0.22, 0.20), 1.09, 2.05, mat=BR, bev=0.006)
    # ---- the sight on the left: dovetail, body, angled eyepiece, drums, lamp
    S("OpticRail", [(-2.1, 0.18, 0.05), (2.5, 0.18, 0.05), (2.5, 0.70, 0.05), (-2.1, 0.70, 0.05)], 0.34, x=1.02, mat=PK, bev=0.008)
    S("OpticFoot", [(-1.4, 0.10, 0.10), (1.9, 0.10, 0.10), (1.7, 1.50, 0.20), (-1.1, 1.50, 0.20)], 0.36, x=1.34, mat=AL, bev=0.010); S("OpticLever", [(-0.9, 0.02, 0.06), (0.9, 0.02, 0.06), (0.8, -0.30, 0.10), (-0.7, -0.30, 0.10)], 0.30, x=1.50, mat=ST, bev=0.006)
    OX, OZ = 1.72, 2.20
    S("OpticBox", [(-1.9, OZ - 0.62, 0.14), (2.3, OZ - 0.62, 0.14), (2.3, OZ + 0.60, 0.18), (-1.9, OZ + 0.60, 0.18)], 1.22, x=OX, mat=AL, bev=0.014)
    tb = L("OpticTube", [(-3.0, 0.50), (-2.9, 0.56), (-1.6, 0.58), (2.2, 0.60), (2.5, 0.66), (4.3, 0.70), (4.45, 0.64)], Z=OZ, x=OX, mat=AL, segs=48); cut(tb, L("t", [(3.7, 0.56), (4.8, 0.56)], Z=OZ, x=OX, segs=40)); cut(tb, L("t", [(-3.3, 0.44), (-2.3, 0.44)], Z=OZ, x=OX, segs=36))
    L("LensObj", [(4.02, 0.565), (4.08, 0.565)], Z=OZ, x=OX, mat="glass_dark", bev=0.0, segs=36); L("LensOc", [(-2.70, 0.445), (-2.64, 0.445)], Z=OZ, x=OX, mat="glass_dark", bev=0.0, segs=32)
    RV("RubberEye", [(-4.3, 0.46), (-4.3, 0.74), (-3.95, 0.80), (-3.6, 0.66), (-3.3, 0.72), (-2.7, 0.62), (-2.7, 0.52)], Z=OZ, x=OX, mat="rubber", segs=40, bev=0.010)
    dr = VL("OpticDrum", [(OZ + 0.56, 0.40), (OZ + 0.66, 0.46), (OZ + 1.00, 0.46), (OZ + 1.08, 0.38)], 0.3, x=OX, mat=AL, segs=34); cut(dr, join([B("t", (0.06, 0.06, 0.4), 0.3 + 0.47 * math.cos(math.radians(a)), OZ + 0.84, x=OX + 0.47 * math.sin(math.radians(a))) for a in range(0, 360, 20)]))
    PIN("OpticDrumS", 0.40, 0.36, 0.3, OZ, x=OX + 0.76, mat=AL, segs=32); L("OpticLamp", [(1.3, 0.20), (2.9, 0.20), (3.1, 0.14)], Z=OZ + 0.66, x=OX + 0.36, mat=ST, segs=20)
    for X in (-1.3, 1.8): jp3.screw(n, "OpticScrew", X, OZ - 0.20, OX + 0.625, 0.10, mat=BR)
    # ---- sling loops, chain of the muzzle cap
    for X in (-9.9, 3.9): n.E.sweep(G, "SteelLoop", n.c, [n.P3(X, -0.95, -0.42), n.P3(X, -1.40, -0.40), n.P3(X, -1.55, 0.0), n.P3(X, -1.40, 0.40), n.P3(X, -0.95, 0.42)], n.u(0.065), mat=BR)
    # ---- the rocket: booster in the tube with folded fins, over-calibre head, crimp, ribbed cone, fuze with its cap
    L("RoundTail", [(1.2, 0.66), (1.4, 0.72), (10.6, 0.74), (11.3, 0.74)], mat="rpg_foil", segs=40)
    for a in range(0, 360, 90): radial(B("RoundFin", (0.05, 6.5, 0.12), 5.6, 0.0, mat=ST, bev=0.002), a, 0.745, 0.0)
    L("RoundNeck", [(11.1, 0.74), (11.42, 0.80), (12.5, 0.80), (12.6, 0.86)], mat=OL, segs=48); RV("RoundNeckRing", [(11.75, 0.79), (11.75, 0.88), (12.05, 0.88), (12.05, 0.79)], mat="jp_brass", segs=48, bev=0.004)
    hd = L("RoundHead", [(12.5, 0.84), (12.9, 0.98), (14.4, 1.58), (14.7, 1.66), (16.9, 1.68), (17.1, 1.66)], mat=OL, segs=64)
    RV("RoundCrimp", [(16.95, 1.60), (16.95, 1.72), (17.05, 1.745), (17.35, 1.745), (17.45, 1.72), (17.45, 1.58)], mat=OL, segs=64, bev=0.006)
    L("RoundCone", [(17.35, 1.62), (17.9, 1.58), (20.4, 1.00), (21.9, 0.60), (22.1, 0.52)], mat=OL, segs=64)
    RV("RoundYel", [(14.95, 1.665), (14.95, 1.690), (15.25, 1.692), (15.25, 1.665)], mat="rpg_band", segs=64, bev=0.0)
    L("RoundFuse", [(22.0, 0.50), (22.15, 0.54), (22.5, 0.54), (22.6, 0.42), (23.3, 0.40), (23.45, 0.30), (23.9, 0.20), (23.95, 0.12)], mat="rpg_foil", segs=36)
    jp3.mark(n, "TxtR", "PG-7  85mm", 15.9, 0.0, 1.684, 0.40, mat="rpg_band"); jp3.mark(n, "TxtRb", "PG-7  85mm", 15.9, 0.0, -1.684, 0.40, mat="rpg_band")
    for nm in ("TxtR", "TxtRb"): n.c.objects[nm].name = "RoundTxt"
    jp3.mark(n, "TxtA", "40mm  No. 7 0415", 7.1, 0.0, 1.345, 0.01); jp3.mark(n, "TxtB", "No. 7  0415", -3.8, 0.10, 0.955, 0.34); jp3.mark(n, "TxtC", "BACKBLAST", -4.0, 0.10, -0.955, 0.34, mat="jp_yellow")
    jp3.ends(n, 11.45); jp3.mounts(n)
    return jp3.finish(n, {"Tube": ["Tube", "Chamber", "Venturi"], "Steel": "Steel", "Handguard": "Front", "Wood": "Wood", "Frame": "Frame", "Grip": "Grip", "Sights": "Sight", "Optic": "Optic", "Lens": "Lens", "Rubber": "Rubber", "Round": "Round", "Text": "Txt", "Dark": "Dark"}, "RPG7.fbx", finish, bake, size, sub)
