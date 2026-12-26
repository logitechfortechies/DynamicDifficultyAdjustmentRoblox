# miroku - B.C. Miroku style side-by-side 12 bore, sawn off (Dec 24 2026). Inches: X forward of the stock's front face, Z above
# the bores. Box-lock action with fences, top lever, two triggers, chopped barrels with a file-marked muzzle, splinter
# forend, stock cut down to a pistol grip and wrapped with cord. Break group swings on the hinge pin (AtHinge).
import jp3, math
CNAME = "Judge"
BX = 0.49                    # bore centre, each side


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    n = jp3.start(G, CNAME, GX=-1.75, GZ=-2.05)
    S, F, P, L, RV, VL, B, PIN, radial, cut, both, join, lin = n.S, n.F, n.P, n.L, n.RV, n.VL, n.B, n.PIN, n.radial, n.cut, n.both, n.join, n.lin
    AC, BL, WD, BR, RAW = "jp_raw", "jp_steel", "jp_wood", "jp_bright", "jp_raw"
    # ---- action body: standing breech, flats, rounded belly, fences
    ac = S("SteelAction", [(0.0, 0.42, 0.10), (0.75, 0.62, 0.20), (1.62, 0.66, 0.06), (1.62, -0.52), (3.55, -0.52), (3.62, -1.02, 0.20), (3.10, -1.34, 0.30), (1.00, -1.42, 0.20), (0.0, -1.22, 0.12)], 2.10, mat=AC, bev=0.006, n=8)
    both(ac, F("t", [(-0.72, -1.55, 0.35), (0.72, -1.55, 0.35), (0.98, -0.95, 0.25), (1.02, -0.10, 0.20), (0.92, 0.36, 0.30), (0.40, 0.70, 0.25), (-0.40, 0.70, 0.25), (-0.92, 0.36, 0.30), (-1.02, -0.10, 0.20), (-0.98, -0.95, 0.25)], -0.5, 4.2, n=8))
    both(ac, P("t", [(-0.80, -0.2, 0.2), (0.80, -0.2, 0.2), (1.02, 0.9, 0.8), (1.02, 3.7, 0.12), (-1.02, 3.7, 0.12), (-1.02, 0.9, 0.8)], -2.0, 1.2, n=8))
    cut(ac, B("t", (0.44, 1.30, 0.40), 2.75, -0.55))
    for sx in (1, -1):
        # border line and a small panel scene kept simple: two engraved ovals with a sunk line
        cut(ac, S("t", [(0.50, -0.05, 0.12), (1.45, 0.02, 0.10), (1.45, -0.10, 0.08), (0.56, -0.16, 0.08)], 0.03, x=sx * 1.01))
        cut(ac, S("t", [(0.40, -1.02, 0.05), (3.20, -1.02, 0.05), (3.20, -1.06, 0.02), (0.40, -1.06, 0.02)], 0.10, x=sx * 0.96))
        PIN("SteelHinge", 0.19, 0.06, 3.22, -0.82, x=sx * 0.99, mat=BR, segs=26); cut(n.c.objects["SteelHinge"] if sx > 0 else [o for o in n.c.objects if o.name.startswith("SteelHinge")][-1], B("t", (0.06, 0.05, 0.30), 3.22, -0.82, x=sx * 1.03))
        for X, Z in ((0.62, -0.62), (1.55, -0.74), (2.35, -0.72)): jp3.screw(n, "SteelScrew", X, Z, sx * 1.005, 0.095, mat=BR, hexa=False)
    # top lever and the sliding safety on the tang
    S("SteelTang", [(0.55, 0.60), (0.0, 0.47, 0.2), (-0.7, 0.42, 0.3), (-1.45, 0.14, 0.08), (-1.45, 0.00), (-0.7, 0.20), (0.55, 0.30)], 0.48, mat=AC, bev=0.005)
    lv = S("LeverTop", [(1.05, 0.62, 0.05), (1.05, 0.76, 0.08), (0.35, 0.74, 0.2), (-0.30, 0.60, 0.15), (-0.62, 0.62, 0.05), (-0.60, 0.50, 0.05), (0.2, 0.56, 0.1)], 0.40, mat=BR, bev=0.006)
    both(lv, P("t", [(-0.13, -0.70, 0.10), (0.13, -0.70, 0.10), (0.10, 0.05, 0.3), (0.19, 0.60, 0.2), (0.12, 1.10, 0.1), (-0.12, 1.10, 0.1), (-0.19, 0.60, 0.2), (-0.10, 0.05, 0.3)], 0.0, 1.2, n=6))
    cut(lv, join([B("t", (0.5, 0.045, 0.05), -0.55 + 0.09 * i, 0.625) for i in range(4)]))
    B("SteelSafety", (0.18, 0.30, 0.14), -0.98, 0.35, mat=BR, bev=0.008)
    # two triggers, long guard
    for X, x in ((0.95, 0.12), (1.72, -0.12)): S("Trigger", [(X, -1.30), (X + 0.24, -1.30), (X + 0.30, -1.62, 0.10), (X + 0.46, -2.02, 0.06), (X + 0.36, -2.08, 0.05), (X + 0.18, -1.86, 0.12), (X + 0.06, -1.60, 0.10)], 0.20, x=x, mat=BR, bev=0.004)
    jp3.guard(n, "SteelGuard", 0.35, 3.05, -1.30, -2.44, BL, w=0.46, t=0.12, r=0.45)
    # ---- barrels: two tapered tubes soldered to a rib, chopped square with bright saw marks
    M1 = 13.7
    for sx in (1, -1):
        L("BreakTube", [(1.66, 0.525), (3.8, 0.52), (6.2, 0.455), (M1, 0.435)], x=sx * BX, mat=BL, segs=44)
        cut([o for o in n.c.objects if o.name.startswith("BreakTube")][-1], L("t", [(1.5, 0.405), (4.4, 0.405), (4.5, 0.365), (14.4, 0.365)], x=sx * BX, segs=36))
        RV("BreakSaw", [(M1 - 0.012, 0.368), (M1 - 0.012, 0.432), (M1 + 0.006, 0.428), (M1 + 0.006, 0.372)], x=sx * BX, mat=BR, segs=44)
        RV("BreakRim", [(1.64, 0.40), (1.64, 0.50), (1.70, 0.50), (1.70, 0.40)], x=sx * BX, mat=BR, segs=36)
    F("BreakRib", [(-0.17, 0.22), (0.17, 0.22), (0.12, 0.42, 0.04), (-0.12, 0.42, 0.04)], 1.72, M1 - 0.02, mat=BL, bev=0.003)
    cut(n.c.objects["BreakRib"], join([B("t", (0.4, 0.045, 0.02), 2.2 + 0.16 * i, 0.425) for i in range(60)]))
    F("BreakRibLow", [(-0.20, -0.36), (0.20, -0.36), (0.14, -0.20), (-0.14, -0.20)], 1.72, M1 - 0.02, mat=BL, bev=0.003)
    VL("BreakBead", [(0.42, 0.05), (0.50, 0.05), (0.54, 0.02)], M1 - 0.35, mat="brass", segs=12)
    S("BreakLump", [(1.72, -0.40), (3.4, -0.40), (3.0, -0.98, 0.15), (2.1, -0.98, 0.10)], 0.38, mat=BL, bev=0.004)
    # ---- shells (seen when it is broken open; the reload hides and shows them)
    for sx in (1, -1):
        L("ShellHull", [(1.80, 0.385), (4.2, 0.385), (4.3, 0.33)], x=sx * BX, mat="shell_red", segs=26)
        L("ShellHead", [(1.63, 0.43), (1.70, 0.43), (1.71, 0.392), (2.1, 0.392)], x=sx * BX, mat="brass", segs=28); L("ShellPrimer", [(1.622, 0.11), (1.64, 0.11)], x=sx * BX, mat=BR, segs=16)
    # ---- splinter forend with a steel iron at the back
    xs = [3.68, 3.9, 4.6, 5.8, 7.4, 8.8, 9.5, 9.85]
    fe = n.k.loft_x("BreakFore", xs, [(3.68, -0.12), (9.85, -0.18)], [(3.68, -1.10), (4.4, -1.18), (6.5, -1.12), (9.0, -0.82), (9.85, -0.56)], [(3.68, 0.95), (5.5, 1.00), (8.8, 0.90), (9.85, 0.72)], rad=0.40, mat=WD, bev=0.006, n=7)
    cut(fe, join([L("t", [(3.0, 0.50), (6.2, 0.462), (10.5, 0.45)], x=sx * BX, segs=36) for sx in (1, -1)]))
    for sx in (1, -1): S("BreakForeChk", [(4.5, -0.42, 0.15), (8.6, -0.42, 0.15), (8.2, -0.80, 0.2), (4.8, -0.92, 0.2)], 0.10, x=sx * 0.965, mat=n.M(WD, checker=34.0), bev=0.002)
    F("SteelIron", [(-0.80, -1.18, 0.25), (0.80, -1.18, 0.25), (0.96, -0.60, 0.15), (0.96, -0.20), (-0.96, -0.20), (-0.96, -0.60, 0.15)], 3.55, 3.76, mat=AC, bev=0.004)
    S("BreakPush", [(8.95, -0.80, 0.05), (9.55, -0.62, 0.05), (9.55, -0.74, 0.05), (8.95, -0.94, 0.05)], 0.30, mat=BR, bev=0.004)
    # ---- stock cut to a grip
    st = [0.02, -0.25, -0.6, -1.0, -1.4, -1.8, -2.2, -2.6, -3.0, -3.4, -3.8, -4.15, -4.4]
    top = [(0.02, 0.40), (-0.6, 0.38), (-1.2, 0.20), (-1.8, -0.18), (-2.4, -0.74), (-3.0, -1.42), (-3.6, -2.18), (-4.15, -2.92), (-4.4, -3.28)]
    bot = [(0.02, -1.24), (-0.4, -1.42), (-0.9, -1.92), (-1.4, -2.52), (-2.0, -3.22), (-2.6, -3.84), (-3.1, -4.24), (-3.6, -4.34), (-4.15, -4.10), (-4.4, -3.86)]
    hw = [(0.02, 0.92), (-0.6, 0.76), (-1.4, 0.64), (-2.6, 0.66), (-3.6, 0.72), (-4.15, 0.68), (-4.4, 0.60)]
    n.k.loft_x("Wood", st, top, bot, hw, rad=0.46, mat=WD, bev=0.008, n=8)
    for sx in (1, -1): S("WoodChk", [(-0.95, -0.55, 0.2), (-1.75, -0.55, 0.3), (-3.05, -1.95, 0.4), (-2.95, -3.30, 0.4), (-1.55, -2.10, 0.4)], 0.12, x=sx * 0.615, mat=n.M(WD, checker=34.0), bev=0.003)
    n.k.loft_x("SteelCap", [-4.22, -4.36, -4.46], [(-4.22, -3.06), (-4.46, -3.40)], [(-4.22, -4.12), (-4.46, -3.86)], [(-4.22, 0.69), (-4.36, 0.64), (-4.46, 0.50)], rad=0.40, mat=BL, bev=0.004, n=8)
    jp3.mark(n, "TxtA", "ミロク製  12番", 2.30, -0.33, 1.022, 0.17); jp3.mark(n, "TxtB", "高知  No. 58114", 2.30, -0.33, -1.022, 0.15)
    for sx in (1, -1): L("DarkBore", [(5.0, 0.36), (5.04, 0.36)], x=sx * BX, mat="dark", bev=0.0, segs=24)
    jp3.ends(n, M1 + 0.02)
    jp3.mounts(n); n.marker("AtHinge", n.c, (0, n.Y(3.22), n.Zc(-0.82)), 0.05)
    return jp3.finish(n, {"Steel": "Steel", "Break": "Break", "Lever": "Lever", "Trigger": "Trigger", "Shell": "Shell", "Wood": "Wood", "Text": "Txt", "Dark": "Dark"}, "Judge.fbx", finish, bake, size, sub)
