# sfp9 - SFP9-M style service pistol (JGSDF 9 mm pistol, Dec 24 2026). Inches: X forward of the slide's rear face, Z above the
# bore. Sculpted slide with cocking serrations front and rear, polymer frame with side panels, finger grooves, rail, paddle
# magazine release, ambidextrous slide stop, three-dot sights. Skins of the old USP map onto the same finish names.
import jp3
CNAME = "USP"


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    n = jp3.start(G, CNAME, GX=0.55, GZ=-2.55)
    S, F, P, L, RV, VL, B, PIN, cut, both, join = n.S, n.F, n.P, n.L, n.RV, n.VL, n.B, n.PIN, n.cut, n.both, n.join
    SL, PO, NI, BR = "jp_slide", "jp_poly", "jp_steel", "jp_bright"
    # ---- slide: flat top, bevelled shoulders, a long scallop low on each flank, tapered nose
    sl = S("Slide", [(0.0, -0.42), (7.15, -0.42), (7.15, 0.18, 0.06), (6.92, 0.60, 0.16), (0.10, 0.60, 0.10), (0.0, 0.46)], 1.08, mat=SL, bev=0.006, n=5)
    both(sl, F("t", [(-0.54, -0.60), (0.54, -0.60), (0.54, 0.16, 0.06), (0.40, 0.46, 0.06), (0.34, 0.60, 0.05), (-0.34, 0.60, 0.05), (-0.40, 0.46, 0.06), (-0.54, 0.16, 0.06)], -0.5, 7.6, n=6))
    both(sl, P("t", [(-0.54, -0.5), (0.54, -0.5), (0.54, 6.30, 0.4), (0.43, 7.18, 0.08), (-0.43, 7.18, 0.08), (-0.54, 6.30, 0.4)], -1.0, 1.0, n=8))
    cut(sl, L("t", [(5.8, 0.33), (7.6, 0.33)], segs=32)); cut(sl, B("t", (0.62, 1.55, 0.62), 4.55, 0.24, x=-0.46)); cut(sl, B("t", (0.62, 1.55, 0.40), 4.55, 0.52, x=-0.10)); cut(sl, B("t", (0.86, 8.4, 0.60), 3.4, -0.62))
    for sx in (1, -1):
        cut(sl, S("t", [(2.05, -0.30, 0.10), (5.00, -0.30, 0.10), (5.00, -0.10, 0.10), (2.05, -0.10, 0.10)] if sx > 0 else [(2.05, -0.30, 0.10), (3.60, -0.30, 0.10), (3.60, -0.10, 0.10), (2.05, -0.10, 0.10)], 0.10, x=sx * 0.56))
        cut(sl, join([S("t", [(X, -0.34), (X + 0.085, -0.34), (X + 0.20, 0.30), (X + 0.115, 0.30)], 0.075, x=sx * 0.545) for X in [0.36 + 0.185 * i for i in range(8)]]))
        cut(sl, join([S("t", [(X, -0.34), (X + 0.085, -0.34), (X + 0.18, 0.20), (X + 0.095, 0.20)], 0.075, x=sx * 0.545) for X in [5.42 + 0.185 * i for i in range(5)]]))
        S("SlideWing", [(0.02, -0.38, 0.06), (0.36, -0.38, 0.06), (0.36, 0.22, 0.08), (0.02, 0.22, 0.08)], 0.10, x=sx * 0.555, mat=PO, bev=0.006)    # charging supports
    S("SlideBackplate", [(-0.03, -0.40), (0.02, -0.40), (0.02, 0.44, 0.05), (-0.03, 0.44, 0.05)], 0.76, mat=PO, bev=0.003)
    B("SlideExtractor", (0.05, 0.95, 0.15), 3.45, 0.10, x=-0.535, mat=NI, bev=0.001)
    # sights: square notch and post, three luminous dots (painted, not lit)
    rs = S("SlideSightR", [(0.30, 0.58), (1.02, 0.58), (0.98, 0.72), (0.52, 0.88, 0.05), (0.38, 0.88, 0.04)], 0.88, mat=NI, bev=0.004); cut(rs, B("t", (0.16, 1.2, 0.20), 0.60, 0.84))
    S("SlideSightF", [(6.12, 0.58), (6.78, 0.58), (6.70, 0.68), (6.42, 0.86, 0.04), (6.30, 0.86, 0.04)], 0.16, mat=NI, bev=0.003)
    for sx in (0.24, -0.24): L("DotsR", [(0.360, 0.052), (0.372, 0.052)], x=sx, Z=0.78, mat="jp_white", bev=0.0, segs=14)
    L("DotsF", [(6.285, 0.050), (6.297, 0.050)], Z=0.78, mat="jp_white", bev=0.0, segs=14)
    # barrel, hood, guide rod
    L("SteelBarrel", [(3.9, 0.29), (7.26, 0.29), (7.30, 0.26)], mat=BR, segs=32); B("SteelHood", (0.60, 1.50, 0.52), 4.55, 0.28, x=-0.02, mat=BR, bev=0.004)
    L("DarkBore", [(7.20, 0.18), (7.305, 0.18)], mat="dark", bev=0.0, segs=24); L("SteelGuideRod", [(5.3, 0.15), (7.10, 0.15)], Z=-0.26, mat=NI, segs=18)
    # ---- frame
    fr = S("PolymerFrame", [(-0.28, -0.46), (7.00, -0.46), (7.00, -1.16, 0.10), (4.60, -1.24, 0.06), (0.9, -1.26), (-0.28, -1.05)], 1.16, mat=PO, bev=0.006)
    both(fr, F("t", [(-0.50, -1.32, 0.16), (0.50, -1.32, 0.16), (0.58, -0.92, 0.12), (0.58, -0.40), (-0.58, -0.40), (-0.58, -0.92, 0.12)], -0.6, 7.4, n=7))
    both(fr, P("t", [(-0.58, -1.0), (0.58, -1.0), (0.58, 6.20, 0.4), (0.45, 7.04, 0.08), (-0.45, 7.04, 0.08), (-0.58, 6.20, 0.4)], -2.0, 0.0, n=8))
    cut(fr, join([B("t", (1.5, 0.206, 0.16), 5.05 + i * 0.394, -1.22) for i in range(5)])); cut(fr, join([B("t", (0.14, 2.45, 0.13), 5.85, -0.98, x=sx * 0.57) for sx in (1, -1)]))
    bt = S("PolymerBeaver", [(-0.86, -0.82, 0.10), (-0.50, -0.60, 0.30), (0.40, -0.50), (0.40, -1.60), (-0.44, -1.60, 0.20), (-0.36, -1.22, 0.45), (-0.84, -0.98, 0.10)], 1.00, mat=PO, bev=0.010, n=8)
    both(bt, P("t", [(-0.26, -0.95, 0.22), (0.26, -0.95, 0.22), (0.50, -0.10, 0.4), (0.50, 0.6), (-0.50, 0.6), (-0.50, -0.10, 0.4)], -2.0, 0.0, n=8))
    tg = jp3.guard(n, "PolymerGuard", 2.06, 4.86, -1.16, -2.36, PO, w=0.52, r=0.42, t=0.21)
    cut(tg, join([B("t", (1.0, 0.10, 0.08), 4.86, -1.55 - i * 0.13) for i in range(5)]))
    jp3.trigger(n, 2.92, -1.16, mat=NI, name="SteelTrigger", w=0.30, s=0.92); S("SteelTriggerTab", [(3.02, -1.40), (3.16, -1.40), (3.44, -1.92, 0.04), (3.32, -1.96, 0.04)], 0.10, mat=PO, bev=0.002)
    for sx in (1, -1):
        S("SteelStop", [(1.15, -0.62, 0.05), (2.95, -0.60, 0.06), (3.05, -0.78, 0.06), (1.85, -0.86, 0.06), (1.15, -0.82, 0.05)], 0.10, x=sx * 0.615, mat=NI, bev=0.004)
        S("PolymerPaddle", [(2.02, -1.40, 0.05), (2.86, -1.34, 0.07), (2.80, -1.50, 0.07), (2.02, -1.62, 0.05)], 0.15, x=sx * 0.40, mat=NI, bev=0.004)
        for X, Z in ((0.62, -0.92), (3.62, -0.98)): PIN("SteelPin", 0.09, 0.05, X, Z, x=sx * 0.59, mat=BR, segs=16)
    S("SteelTakedown", [(3.75, -0.62, 0.06), (4.55, -0.62, 0.06), (4.55, -0.86, 0.08), (3.75, -0.86, 0.08)], 0.09, x=0.62, mat=NI, bev=0.004)
    # ---- grip: shaped front strap with three finger grooves, separate side panels and back strap
    import math
    def groove(z):                                             # three soft finger grooves down the front strap
        base = 2.08 + (z + 1.12) * 0.175
        return base + (0.10 * math.cos((z + 1.75) * 2 * math.pi / 0.80) - 0.04 if -4.0 < z < -1.45 else 0.0)
    zs = [-1.12, -1.28, -1.45] + [round(-1.55 - 0.10 * i, 2) for i in range(25)] + [-4.12, -4.28, -4.42]
    fr_ = [(z, groove(z)) for z in zs]
    rr = [(-1.12, -0.42), (-1.6, -0.46), (-2.2, -0.70), (-3.0, -1.02), (-3.7, -1.18), (-4.42, -1.20)]
    hw = [(-1.12, 0.52), (-1.8, 0.57), (-2.8, 0.63), (-3.7, 0.63), (-4.42, 0.60)]
    n.loft_plan("GripBody", n.c, jp3.secs(n, zs, fr_, rr, hw, 0.26, 0.40), n=8, mat=PO, bev=0.006)
    for sx in (1, -1): S("GripPanel", [(0.62, -1.55, 0.3), (1.55, -1.62, 0.2), (1.35, -2.9, 0.4), (1.10, -4.18, 0.15), (-0.62, -4.18, 0.2), (-0.30, -2.7, 0.6), (0.18, -1.80, 0.4)], 0.10, x=sx * 0.605, mat=n.M("grip_stipple", checker=30.0), bev=0.006)
    S("GripBack", [(-0.46, -1.55, 0.2), (-0.10, -1.55), (-0.72, -4.30), (-1.26, -4.30, 0.15), (-1.24, -3.60, 0.4), (-0.86, -2.40, 0.6)], 0.62, mat="grip_stipple", bev=0.010)
    # magazines: floor plate under the grip; the 20-round one hangs lower with a sleeve
    for nm, zb in (("Mag", -4.62), ("MagExt", -5.72)):
        n.loft_plan(nm + "Tube", n.c, jp3.secs(n, (-4.35, -2.8, -1.5), [(-4.35, 1.28), (-1.5, 1.80)], [(-4.35, -0.95), (-1.5, -0.15)], [(-4.35, 0.42), (-1.5, 0.42)], 0.12, 0.12), n=4, mat=BR, bev=0.002)
        if nm == "MagExt": n.loft_plan(nm + "Sleeve", n.c, jp3.secs(n, (-4.44, -5.0, -5.60), [(-4.44, 1.50), (-5.60, 1.18)], [(-4.44, -1.20), (-5.60, -1.52)], [(-4.44, 0.58), (-5.60, 0.58)], 0.24, 0.32), n=6, mat=PO, bev=0.004)
        d = (zb + 4.62) * 0.28
        n.loft_plan(nm + "Floor", n.c, [(n.Zc(zb + 0.18), n.Y(1.62 + d), n.Y(-1.24 + d), n.u(0.62), n.u(0.20), n.u(0.28)), (n.Zc(zb - 0.06), n.Y(1.72 + d), n.Y(-1.26 + d), n.u(0.62), n.u(0.20), n.u(0.28)), (n.Zc(zb - 0.16), n.Y(1.60 + d), n.Y(-1.16 + d), n.u(0.56), n.u(0.18), n.u(0.24))], n=6, mat=PO, bev=0.004)
    jp3.mark(n, "TxtA", "9mm拳銃SFP9", 4.10, 0.05, 0.54, 0.21); jp3.mark(n, "TxtB", "9mm×19", 2.55, 0.05, -0.54, 0.17); jp3.mark(n, "TxtC", "陸  2047", 5.55, -0.70, 0.58, 0.14)
    jp3.ends(n, 7.32)
    jp3.mounts(n, sight=(1.75, 0.60), muzzle=(7.24, 0.0), under=(5.85, -1.20))
    return jp3.finish(n, {"Slide": "Slide", "Dots": "Dots", "Steel": "Steel", "Polymer": "Polymer", "Grip": "Grip", "Mag": "Mag", "MagExt": "MagExt", "Text": "Txt", "Dark": "Dark"}, "USP.fbx", finish, bake, size, sub)
