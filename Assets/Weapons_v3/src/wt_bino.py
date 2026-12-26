# wt_bino - 7 x 50 field binoculars, rubber armoured (WAR mode, Command and Recon, Dec 25 2026). Our own mesh. Inches, X = where you look.
import jp3
CNAME = "WTBino"
def build(G, finish=False, bake=True, size=1024, sub="Weapons_v3"):
    n = jp3.start(G, CNAME, GX=0.8, GZ=0.0)
    S, F, L, RV, VL, B, PIN, radial, cut, both, join = n.S, n.F, n.L, n.RV, n.VL, n.B, n.PIN, n.radial, n.cut, n.both, n.join
    for sx in (1, -1):
        x = sx * 1.62
        tb = L("ArmorTube", [(1.10, 1.02), (1.35, 1.16), (4.4, 1.30), (4.9, 1.42), (5.7, 1.42), (5.85, 1.34)], Z=0.0, x=x, mat="jp_od", segs=44); cut(tb, L("t", [(4.9, 1.10), (6.2, 1.10)], x=x, segs=36))
        for i in range(4): RV("ArmorRib", [(4.92 + i * 0.22, 1.40), (4.92 + i * 0.22, 1.47), (5.04 + i * 0.22, 1.47), (5.04 + i * 0.22, 1.40)], x=x, mat="jp_od", segs=40) if False else None
        L("LensObj", [(5.10, 1.09), (5.16, 1.09)], x=x, mat="glass_dark", bev=0.0, segs=36); RV0 = L("RingObj", [(5.55, 1.24), (5.88, 1.24)], x=x, mat="jp_steel", segs=40); cut(RV0, L("t", [(5.4, 1.12), (6.2, 1.12)], x=x, segs=36))
        hb = S("ArmorPrism", [(-0.80, 1.02, 0.35), (1.55, 1.10, 0.35), (1.55, -1.06, 0.35), (-0.80, -0.98, 0.35)], 1.86, x=sx * 1.42, mat="jp_od", bev=0.12, n=8)
        for i in range(5): B("ArmorGrip", (0.05, 0.16, 1.30), -0.35 + i * 0.36, 0.0, x=sx * 2.37, mat="jp_od", bev=0.02)
        L("EyeTube", [(-2.10, 0.66), (-0.70, 0.74)], Z=0.12, x=sx * 1.20, mat="jp_steel", segs=34); cp = L("RubberEye", [(-2.75, 0.74), (-2.60, 0.80), (-1.95, 0.82), (-1.80, 0.76)], Z=0.12, x=sx * 1.20, mat="rubber", segs=36); cut(cp, L("t", [(-3.0, 0.60), (-2.2, 0.60)], Z=0.12, x=sx * 1.20, segs=30))
        L("LensEye", [(-2.28, 0.58), (-2.22, 0.58)], Z=0.12, x=sx * 1.20, mat="glass_dark", bev=0.0, segs=30)
        L("EyeKnurl", [(-1.55, 0.80), (-1.50, 0.84), (-1.10, 0.84), (-1.05, 0.80)], Z=0.12, x=sx * 1.20, mat="rubber", segs=20)
        S("StrapLug", [(-0.55, 0.92, 0.05), (0.10, 0.92, 0.05), (0.02, 1.34, 0.12), (-0.48, 1.34, 0.12)], 0.16, x=sx * 2.18, mat="jp_steel", bev=0.02); PIN("StrapPin", 0.10, 0.30, -0.22, 1.16, x=sx * 2.18, mat="jp_bright", segs=14)
    L("HingeRod", [(-0.95, 0.24), (1.9, 0.24)], Z=0.18, mat="jp_steel", segs=24); L("HingeWheel", [(-0.92, 0.44), (-0.84, 0.50), (-0.22, 0.50), (-0.14, 0.44)], Z=0.30, mat="rubber", segs=22); L("HingeCap", [(1.8, 0.30), (2.05, 0.30)], Z=0.18, mat="jp_park", segs=26)
    S("HingeArm", [(-0.10, 0.52, 0.10), (1.70, 0.52, 0.10), (1.70, -0.10, 0.10), (-0.10, -0.10, 0.10)], 1.30, mat="jp_park", bev=0.03)
    jp3.ends(n, 6.0)
    return jp3.finish(n, {"Armor": "Armor", "Lens": "Lens", "Ring": ["Ring", "Eye", "Hinge", "Strap"], "Rubber": "Rubber"}, "WTBino.fbx", finish, bake, size, sub)
