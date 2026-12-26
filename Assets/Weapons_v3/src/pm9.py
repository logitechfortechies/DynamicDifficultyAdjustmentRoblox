# pm9 - Minebea PM-9 style 9 mm machine pistol (JGSDF, Dec 24 2026). Inches: X forward of the receiver's rear face, Z above
# the bore. Square stamped receiver with a telescoping bolt, cocking handle on top, magazine through the grip, wooden-look
# ribbed foregrip under the front, long slotted flash hider. Skins of the old SMG use the finish names in SKIN_MAP.
import jp3
CNAME = "SMG"


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    n = jp3.start(G, CNAME, GX=3.05, GZ=-3.05)
    S, F, P, L, RV, VL, B, PIN, radial, cut, both, join = n.S, n.F, n.P, n.L, n.RV, n.VL, n.B, n.PIN, n.radial, n.cut, n.both, n.join
    UP, PO, NI, FDE, BR = "jp_park", "jp_poly", "jp_steel", "jp_wood", "jp_bright"
    # ---- receiver: folded sheet box, pressed stiffening ribs, rivets
    up = [(-0.72, -0.74, 0.06), (0.72, -0.74, 0.06), (0.72, 0.70, 0.16), (0.52, 0.92, 0.12), (-0.52, 0.92, 0.12), (-0.72, 0.70, 0.16)]
    rc = F("SteelBox", up, 0.0, 9.10, mat=UP, bev=0.006, n=6)
    cut(rc, B("t", (0.60, 2.05, 0.66), 5.05, 0.24, x=-0.64))                                   # ejection port
    cut(rc, B("t", (0.34, 4.10, 0.60), 4.55, 0.90))                                            # cocking slot
    cut(rc, B("t", (1.24, 8.6, 1.16), 4.5, -0.02))
    F("SteelLiner", [(-0.60, -0.66), (0.60, -0.66), (0.60, -0.40), (-0.60, -0.40)], 0.1, 9.0, mat="dark", bev=0.0)
    for sx in (1, -1):
        for Z in (-0.12, 0.30):
            if sx < 0:
                S("SteelRibR", [(0.40, Z - 0.09, 0.07), (3.60, Z - 0.09, 0.07), (3.60, Z + 0.09, 0.07), (0.40, Z + 0.09, 0.07)], 0.06, x=-0.735, mat=UP, bev=0.004)
                S("SteelRibR2", [(6.45, Z - 0.09, 0.07), (8.70, Z - 0.09, 0.07), (8.70, Z + 0.09, 0.07), (6.45, Z + 0.09, 0.07)], 0.06, x=-0.735, mat=UP, bev=0.004)
            else: S("SteelRibL", [(0.40, Z - 0.09, 0.07), (8.70, Z - 0.09, 0.07), (8.70, Z + 0.09, 0.07), (0.40, Z + 0.09, 0.07)], 0.06, x=0.735, mat=UP, bev=0.004)
        for X in (0.30, 8.82): PIN("SteelRivet", 0.09, 0.05, X, -0.50, x=sx * 0.735, mat=NI, segs=14)
    S("SteelBack", [(-0.42, 0.66, 0.16), (0.04, 0.90), (0.04, -0.74), (-0.42, -0.62, 0.14)], 1.40, mat=NI, bev=0.006)
    for sx in (1, -1): PIN("SteelBackPin", 0.12, 0.06, -0.20, -0.36, x=sx * 0.72, mat=BR, segs=16)
    # sling loops
    for X, Z in ((-0.62, 0.10),):
        RV("SteelLoopT", [(X - 0.04, 0.13), (X - 0.04, 0.21), (X + 0.04, 0.21), (X + 0.04, 0.13)], Z=Z, mat=BR, segs=20)
    # ---- top: cover, cocking knob, sights with ears
    F("SteelCover", [(-0.46, 0.88, 0.04), (0.46, 0.88, 0.04), (0.36, 1.02, 0.08), (-0.36, 1.02, 0.08)], 0.35, 8.75, mat=NI, bev=0.004)
    cut(n.c.objects["SteelCover"], B("t", (0.30, 4.10, 0.6), 4.55, 0.95))
    VL("BoltKnobStem", [(0.50, 0.13), (1.12, 0.13)], 5.95, mat=BR, segs=16)
    kn = VL("BoltKnob", [(1.08, 0.24), (1.14, 0.30), (1.38, 0.30), (1.46, 0.24)], 5.95, mat=NI, segs=26)
    cut(kn, join([B("t", (0.05, 0.05, 0.5), 5.95 + 0.30 * jp3.math.cos(jp3.math.radians(a)), 1.25, x=0.30 * jp3.math.sin(jp3.math.radians(a))) for a in range(0, 360, 24)]))
    F("BoltBody", [(-0.54, -0.40, 0.05), (0.54, -0.40, 0.05), (0.54, 0.70, 0.10), (-0.54, 0.70, 0.10)], 3.2, 6.6, mat=BR, bev=0.004)
    for X, nm in ((1.05, "R"), (8.25, "F")):
        o = F("SteelSight" + nm, [(-0.40, 0.98), (0.40, 0.98), (0.40, 1.58, 0.10), (0.26, 1.66, 0.06), (0.22, 1.24, 0.08), (-0.22, 1.24, 0.08), (-0.26, 1.66, 0.06), (-0.40, 1.58, 0.10)], X - 0.24, X + 0.24, mat=NI, bev=0.004)
    b = F("SteelSightLeaf", [(-0.20, 1.18), (0.20, 1.18), (0.20, 1.52, 0.05), (-0.20, 1.52, 0.05)], 1.00, 1.10, mat=NI, bev=0.002); cut(b, L("t", [(0.8, 0.06), (1.3, 0.06)], Z=1.42, segs=14))
    VL("SteelSightPost", [(1.18, 0.06), (1.50, 0.045)], 8.25, mat=BR, segs=10)
    # ---- lower and grip in one: the magazine goes up through the grip
    lo = S("PolymerLow", [(0.35, -0.70), (7.10, -0.70), (7.10, -1.14, 0.16), (4.85, -1.30, 0.10), (0.70, -1.30, 0.25), (0.35, -1.05, 0.10)], 1.30, mat=PO, bev=0.007)
    both(lo, F("t", [(-0.56, -1.6, 0.12), (0.56, -1.6, 0.12), (0.65, -1.10, 0.14), (0.65, -0.5), (-0.65, -0.5), (-0.65, -1.10, 0.14)], -0.5, 8.0, n=6))
    jp3.guard(n, "PolymerGuard", 4.02, 7.02, -1.12, -2.42, PO, w=0.52, r=0.40)
    jp3.trigger(n, 4.72, -1.20, mat=BR, name="SteelTrigger", s=0.95)
    zs = (-1.20, -1.60, -2.05, -2.50, -2.95, -3.40, -3.85, -4.30, -4.75, -5.05)
    fr = [(-1.20, 4.10), (-2.2, 4.00), (-3.4, 3.92), (-5.05, 3.80)]
    rr = [(-1.20, 1.45), (-1.7, 1.55), (-2.6, 1.72), (-3.8, 1.78), (-5.05, 1.70)]
    hw = [(-1.20, 0.60), (-2.2, 0.68), (-3.4, 0.70), (-5.05, 0.68)]
    g = jp3.grip(n, "Grip", zs, fr, rr, hw, mat=PO, flutes=(), cap=PO)
    for sx in (1, -1):
        S("GripPanel", [(1.95, -1.75, 0.2), (3.72, -1.75, 0.2), (3.62, -4.60, 0.2), (1.98, -4.60, 0.2)], 0.09, x=sx * 0.680, mat=n.M("grip_stipple", checker=24.0), bev=0.004)
        PIN("SteelGripScrew", 0.13, 0.05, 2.80, -3.20, x=sx * 0.735, mat=BR, segs=18)
    S("PolymerSafety", [(1.35, -1.30, 0.05), (1.62, -1.30, 0.05), (1.86, -3.05, 0.12), (1.60, -3.10, 0.10)], 0.42, mat=NI, bev=0.004)    # grip safety
    for sx in (1, -1):
        PIN("SteelSelHub", 0.20, 0.08, 3.20, -1.00, x=sx * 0.67, mat=NI, segs=22)
        if sx > 0: S("SteelSelector", [(3.05, -0.92, 0.06), (4.10, -0.86, 0.06), (4.12, -1.04, 0.06), (3.15, -1.14, 0.06)], 0.09, x=0.73, mat=NI, bev=0.003)
        PIN("SteelPinT", 0.10, 0.06, 5.35, -0.95, x=sx * 0.66, mat=BR, segs=16)
    PIN("SteelMagRel", 0.18, 0.12, 2.10, -4.72, x=0.70, mat=NI, segs=20)
    jp3.mark(n, "TxtA", "9mm機関けん銃", 6.55, -0.52, 0.72, 0.24); jp3.mark(n, "TxtB", "ミネベア  No. 0317", 2.40, -0.52, -0.72, 0.20)
    for ch, X in (("ア", 3.45), ("タ", 3.95), ("レ", 4.45)): jp3.mark(n, "TxtS", ch, X, -0.52, 0.72, 0.15)
    # ---- magazine: 25 rounds, steel, witness holes; the long one is the upgrade
    for nm, zb in (("Mag", -6.10), ("MagExt", -7.90)):
        m = F(nm + "Tube", [(-0.42, -1.2, 0.08), (0.42, -1.2, 0.08), (0.42, zb, 0.08), (-0.42, zb, 0.08)], 2.18, 3.62, mat=NI, bev=0.004)
        F(nm + "Floor", [(-0.52, zb + 0.06, 0.05), (0.52, zb + 0.06, 0.05), (0.52, zb - 0.20, 0.10), (-0.52, zb - 0.20, 0.10)], 2.06, 3.76, mat=PO, bev=0.005)
        cut(m, join([PIN("t", 0.06, 1.4, 2.42, -5.35 - 0.42 * i, segs=10) for i in range(2 if nm == "Mag" else 6)]))
    # ---- front: barrel nut, long slotted hider, ribbed wooden foregrip with a steel strap
    S("SteelNose", [(9.05, 0.66, 0.14), (9.62, 0.52, 0.12), (9.62, -0.60, 0.12), (9.05, -0.72, 0.10)], 1.24, mat=NI, bev=0.006)
    L("SteelNut", [(9.55, 0.46), (10.05, 0.46), (10.12, 0.40)], mat=NI, segs=36)
    cut(n.c.objects["SteelNut"], join([radial(B("t", (0.09, 0.7, 0.10), 9.85, 0.0), a, 0.47, 0.0) for a in range(0, 360, 24)]))
    hd = RV("MzHider", [(10.05, 0.19), (10.05, 0.36), (10.30, 0.40), (12.55, 0.40), (12.62, 0.36), (12.62, 0.24)], mat=NI, segs=36)
    cut(hd, join([radial(B("t", (0.13, 1.25, 0.5), 11.55, 0.0), a, 0.42, 0.0) for a in range(30, 390, 60)]))
    RV("SteelBarrel", [(8.6, 0.16), (8.6, 0.30), (10.6, 0.30), (10.6, 0.16)], mat=NI, segs=24)
    L("DarkBore", [(12.30, 0.22), (12.34, 0.22)], mat="dark", bev=0.0, segs=18)
    B("SteelStrap", (0.90, 1.30, 0.12), 8.10, -0.80, mat=NI, bev=0.004)
    fg = VL("ForeBody", [(-0.86, 0.56), (-1.05, 0.62), (-1.55, 0.56), (-2.40, 0.60), (-3.20, 0.56), (-3.85, 0.62), (-4.05, 0.62), (-4.18, 0.50)], 8.10, mat=FDE, segs=36)
    cut(fg, join([n.revolve("t", n.c, [(n.Zc(z), n.u(0.535)), (n.Zc(z), n.u(0.80)), (n.Zc(z + 0.10), n.u(0.80)), (n.Zc(z + 0.10), n.u(0.535))], 32, x=0.0, z=n.Y(8.10), axis="Z") for z in (-1.45, -1.75, -2.05, -2.35, -2.65, -2.95, -3.25, -3.55)]))
    VL("ForeBolt", [(-4.24, 0.16), (-4.16, 0.20)], 8.10, mat=BR, segs=16)
    # ---- short top rail behind the front sight (an army add-on) for a sight
    jp3.rail(n, "RailTop", 1.75, 3.75, 1.00, mat=NI)
    jp3.ends(n, 12.65)
    jp3.mounts(n, sight=(2.75, 1.34), muzzle=(10.05, 0.0), under=(8.10, -0.86), side=(8.0, 0.10, 0.76))
    return jp3.finish(n, {"Steel": "Steel", "Bolt": "Bolt", "Polymer": "Polymer", "Grip": "Grip", "Mag": "Mag", "MagExt": "MagExt", "Muzzle": "Mz", "Foregrip": "Fore", "Rail": "Rail", "Text": "Txt", "Dark": "Dark"},
        "SMG.fbx", finish, bake, size, sub)
