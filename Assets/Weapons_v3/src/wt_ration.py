# wt_ration - a tin of field ration, opened, with its spoon (WAR mode, Assault, Dec 25 2026). Our own mesh.
import jp3
CNAME = "WTRation"
def build(G, finish=False, bake=True, size=1024, sub="Weapons_v3"):
    n = jp3.start(G, CNAME, GX=0.0, GZ=1.2)
    S, F, L, RV, VL, B, PIN, radial, cut, both, join = n.S, n.F, n.L, n.RV, n.VL, n.B, n.PIN, n.radial, n.cut, n.both, n.join
    c = VL("TinBody", [(0.0, 1.38), (0.06, 1.46), (0.20, 1.46), (0.28, 1.40), (0.60, 1.40), (0.66, 1.43), (0.74, 1.40), (1.80, 1.40), (1.86, 1.43), (1.94, 1.40), (2.30, 1.40), (2.38, 1.46), (2.52, 1.46)], 0.0, mat="jp_od", segs=56)
    cut(c, VL("t", [(0.25, 1.32), (3.0, 1.32)], 0.0, segs=50))
    VL("FoodBase", [(1.90, 1.31), (1.98, 1.31), (2.04, 1.0), (2.06, 0.1)], 0.0, mat="jp_brown", segs=40)
    import random; r = random.Random(4)
    for i in range(16):
        a = r.random() * 6.283; d = r.random() ** 0.5 * 0.98; import math
        B("FoodBit", (0.30 + r.random() * 0.16, 0.30 + r.random() * 0.16, 0.24), d * math.cos(a), 2.08 + r.random() * 0.06, x=d * math.sin(a), mat=("jp_brown", "jp_oak", "jp_wood")[i % 3], bev=0.07)
    VL("LabelBand", [(0.80, 1.408), (0.80, 1.425), (1.74, 1.425), (1.74, 1.408)], 0.0, mat="jp_canvas", segs=56)
    S("LidTop", [(-1.30, 2.50, 0.05), (-1.42, 2.62, 0.05), (-2.30, 4.55, 0.10), (-2.18, 4.62, 0.10)], 2.30, mat="jp_raw", bev=0.03); S("LidRing", [(-2.05, 4.05, 0.05), (-2.20, 4.35, 0.10), (-2.45, 4.30, 0.10), (-2.30, 4.00, 0.05)], 0.60, mat="jp_bright", bev=0.02)
    S("SpoonStem", [(0.55, 2.05, 0.05), (0.70, 2.05, 0.05), (1.75, 5.10, 0.10), (1.55, 5.16, 0.10)], 0.26, x=0.25, mat="jp_bright", bev=0.03)
    jp3.mark(n, "TxtA", "RATION", 0.0, 1.38, 1.432, 0.46, mat="jp_white"); jp3.mark(n, "TxtB", "BEEF AND RICE  340 g", 0.0, 0.98, 1.432, 0.20, mat="jp_white")
    jp3.ends(n, 1.5)
    return jp3.finish(n, {"Tin": ["Tin", "Label"], "Food": "Food", "Lid": ["Lid", "Spoon"], "Text": "Txt"}, "WTRation.fbx", finish, bake, size, sub)
