# wt_bandage - a roll of bandage with its loose end (WAR mode, everybody, Dec 25 2026). Our own mesh.
import jp3, math
CNAME = "WTBandage"
def build(G, finish=False, bake=True, size=1024, sub="Weapons_v3"):
    n = jp3.start(G, CNAME, GX=0.0, GZ=0.0)
    n.G["KINDS"]["wt_gauze"] = dict(base=(0.60, 0.57, 0.50), wear=(0.70, 0.68, 0.62), metal=0, rough=0.95, weave=1.0, edge=0.2, mottle=0.35)
    S, F, L, RV, VL, B, PIN, radial, cut, both, join = n.S, n.F, n.L, n.RV, n.VL, n.B, n.PIN, n.radial, n.cut, n.both, n.join
    # the winding: a thin spiral, seen from the side
    out, inn = [], []
    for i in range(0, 181):
        a = i * math.pi / 15; r = 0.34 + 0.86 * i / 180
        out.append((r * math.cos(a), r * math.sin(a))); inn.append(((r - 0.052) * math.cos(a), (r - 0.052) * math.sin(a)))
    PIN("RollCore", 1.10, 2.90, 0.0, 0.0, mat="wt_gauze", segs=60, bev=0.10); cut(n.c.objects["RollCore"], PIN("t", 0.26, 4.0, 0.0, 0.0, segs=24))
    for i in range(6): RVn = PIN("RollRing", 0.40 + i * 0.13, 2.96, 0.0, 0.0, mat="wt_gauze", segs=48, bev=0.012); cut(RVn, PIN("t", 0.34 + i * 0.13, 4.0, 0.0, 0.0, segs=44))
    PIN("RollBand", 1.13, 0.62, 0.0, 0.0, mat="jp_canvas", segs=60, bev=0.01)
    S("TailCloth", [(0.55, 1.02, 0.1), (0.70, 1.12, 0.1), (1.90, 0.55, 0.5), (2.65, -0.75, 0.6), (3.60, -1.10, 0.1), (3.58, -1.20, 0.1), (2.55, -0.90, 0.6), (1.80, 0.42, 0.5)], 2.86, mat="wt_gauze", bev=0.01, n=7)
    jp3.ends(n, 1.2)
    return jp3.finish(n, {"Roll": ["Roll", "Tail"]}, "WTBandage.fbx", finish, bake, size, sub)
