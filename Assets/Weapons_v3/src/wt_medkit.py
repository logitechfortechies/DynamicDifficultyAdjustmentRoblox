# wt_medkit - a field medic's bag, green patch with a white cross (WAR mode, Medic, Dec 25 2026). Our own mesh.
import jp3
CNAME = "WTMedkit"
def build(G, finish=False, bake=True, size=1024, sub="Weapons_v3"):
    n = jp3.start(G, CNAME, GX=0.0, GZ=7.6)
    n.G["KINDS"]["wt_green"] = dict(base=(0.030, 0.130, 0.060), wear=(0.16, 0.25, 0.17), metal=0, rough=0.8, weave=0.6, edge=0.4, mottle=0.3)
    S, F, L, RV, VL, B, PIN, radial, cut, both, join = n.S, n.F, n.L, n.RV, n.VL, n.B, n.PIN, n.radial, n.cut, n.both, n.join
    CV = "jp_canvas"
    S("BagBody", [(-5.0, 0.0, 0.9), (5.0, 0.0, 0.9), (5.2, 3.4, 1.2), (4.8, 6.6, 1.1), (-4.8, 6.6, 1.1), (-5.2, 3.4, 1.2)], 4.2, mat=CV, bev=0.45, n=9)
    S("BagPocket", [(-3.6, 0.6, 0.6), (3.6, 0.6, 0.6), (3.7, 3.6, 0.5), (-3.7, 3.6, 0.5)], 1.3, x=2.35, mat=CV, bev=0.30, n=8); S("BagFlap", [(-3.8, 3.2, 0.3), (3.8, 3.2, 0.3), (3.7, 4.3, 0.3), (-3.7, 4.3, 0.3)], 0.34, x=2.95, mat=CV, bev=0.10)
    for sx in (1, -1): S("BagSide", [(sx * 5.0, 0.8, 0.5), (sx * 6.0, 0.9, 0.5), (sx * 6.0, 4.2, 0.5), (sx * 5.0, 4.4, 0.4)], 3.0, mat=CV, bev=0.28, n=7)
    for X in (-2.7, 2.7):
        S("StrapV", [(X - 0.42, -0.06, 0.05), (X + 0.42, -0.06, 0.05), (X + 0.42, 6.72, 0.1), (X - 0.42, 6.72, 0.1)], 4.42, mat="jp_od", bev=0.05); B("StrapBuckle", (0.22, 1.10, 0.66), X, 5.1, x=2.30, mat="jp_poly", bev=0.05); B("StrapSlot", (0.26, 0.60, 0.20), X, 5.1, x=2.32, mat="dark", bev=0.0)
    S("ZipLine", [(-4.6, 5.55, 0.05), (4.6, 5.55, 0.05), (4.6, 5.75, 0.05), (-4.6, 5.75, 0.05)], 4.34, mat="jp_steel", bev=0.02)
    h = S("StrapLoop", [(-2.0, 6.5, 0.3), (-1.7, 7.9, 0.5), (1.7, 7.9, 0.5), (2.0, 6.5, 0.3)], 0.9, mat="jp_od", bev=0.12); cut(h, S("t", [(-1.6, 6.3, 0.2), (-1.35, 7.5, 0.3), (1.35, 7.5, 0.3), (1.6, 6.3, 0.2)], 2.0))
    B("PatchBase", (0.10, 2.5, 2.1), 0.0, 1.95, x=3.02, mat="wt_green", bev=0.03); B("PatchCrossA", (0.08, 1.70, 0.52), 0.0, 1.95, x=3.08, mat="jp_white", bev=0.0); B("PatchCrossB", (0.08, 0.52, 1.70), 0.0, 1.95, x=3.08, mat="jp_white", bev=0.0)
    VL("RollBand", [(6.55, 0.62), (6.62, 0.70), (7.35, 0.70), (7.42, 0.62)], 3.6, mat="jp_white", segs=30)
    jp3.ends(n, 5.0)
    return jp3.finish(n, {"Bag": "Bag", "Strap": ["Strap", "Zip"], "Patch": "Patch", "Roll": "Roll"}, "WTMedkit.fbx", finish, bake, size, sub)
