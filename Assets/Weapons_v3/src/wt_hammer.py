# wt_hammer - the engineer's framing hammer (WAR mode, Engineer, Dec 25 2026). Our own mesh. X = where the head points, Z = up the handle.
import jp3
CNAME = "WTHammer"
def build(G, finish=False, bake=True, size=1024, sub="Weapons_v3"):
    n = jp3.start(G, CNAME, GX=0.0, GZ=2.4)
    S, F, L, RV, VL, B, PIN, radial, cut, both, join = n.S, n.F, n.L, n.RV, n.VL, n.B, n.PIN, n.radial, n.cut, n.both, n.join
    n.loft_plan("ShaftWood", n.c, [(n.Zc(Z), n.Y(f), n.Y(-f), n.u(w), n.u(0.30), n.u(0.30)) for Z, f, w in ((0.0, 0.72, 0.46), (0.5, 0.66, 0.44), (3.2, 0.62, 0.42), (6.0, 0.52, 0.36), (11.0, 0.50, 0.36), (13.4, 0.52, 0.38), (14.6, 0.54, 0.40))], n=8, mat="jp_oak", bev=0.01)
    n.loft_plan("RubberGrip", n.c, [(n.Zc(Z), n.Y(f), n.Y(-f), n.u(w), n.u(0.34), n.u(0.34)) for Z, f, w in ((-0.15, 0.80, 0.54), (0.4, 0.78, 0.53), (2.6, 0.70, 0.49), (4.9, 0.66, 0.46), (5.1, 0.58, 0.41))], n=8, mat="rubber", bev=0.03)
    for i in range(9): cut(n.c.objects["RubberGrip"], B("t", (3.0, 0.10, 0.10), 0.72, 0.7 + i * 0.44)); 
    hd = S("HeadEye", [(-0.95, 13.2, 0.15), (0.95, 13.2, 0.15), (0.95, 14.9, 0.20), (-0.95, 14.9, 0.20)], 1.20, mat="jp_steel", bev=0.06)
    L("HeadNeck", [(0.9, 0.56), (1.8, 0.46), (2.3, 0.50)], Z=14.05, mat="jp_steel", segs=30); L("HeadFace", [(2.25, 0.60), (2.35, 0.72), (3.10, 0.72), (3.22, 0.62)], Z=14.05, mat="jp_bright", segs=36)
    cl = S("HeadClaw", [(-0.85, 14.80, 0.2), (-0.85, 13.40, 0.2), (-2.2, 13.30, 0.8), (-4.3, 11.90, 0.15), (-4.45, 12.10, 0.10), (-2.6, 14.40, 0.9)], 1.35, mat="jp_steel", bev=0.05, n=8); cut(cl, S("t", [(-1.9, 15.5), (-1.9, 12.6), (-5.2, 10.6), (-5.2, 15.5)], 0.34))
    PIN("HeadWedge", 0.12, 1.24, 0.0, 14.1, mat="jp_bright", segs=16)
    jp3.mark(n, "TxtA", "ENG 04", 0.0, 8.3, 0.372, 0.42, mat="jp_red")
    jp3.ends(n, 3.2)
    return jp3.finish(n, {"Shaft": "Shaft", "Rubber": "Rubber", "Head": "Head", "Text": "Txt"}, "WTHammer.fbx", finish, bake, size, sub)
