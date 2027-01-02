# wt_mine - an anti-tank mine, the round steel kind (WAR mode, Engineer, Dec 26 2026). Our own mesh. Inches.
import jp3, math
CNAME = "WTMine"
def build(G, finish=False, bake=True, size=1024, sub="Weapons_v3"):
    n = jp3.start(G, CNAME, GX=0.0, GZ=2.2)
    n.G["KINDS"]["mine_od"] = dict(base=(0.058, 0.068, 0.034), wear=(0.26, 0.24, 0.20), metal=0, rough=0.60, edge=1.0, scratch=0.65, patch=0.9, mottle=0.45)
    S, F, L, RV, VL, B, PIN, radial, cut, both, join = n.S, n.F, n.L, n.RV, n.VL, n.B, n.PIN, n.radial, n.cut, n.both, n.join
    OD = "mine_od"
    # the pan: two pressed halves with a rolled seam
    VL("BodyPan", [(0.0, 4.6), (0.05, 5.2), (0.22, 5.75), (0.55, 6.10), (1.65, 6.18), (1.72, 6.30), (1.80, 6.40), (1.98, 6.40), (2.06, 6.30), (2.12, 6.16), (2.95, 6.05), (3.28, 5.80), (3.42, 5.45), (3.42, 4.9), (3.30, 4.62), (3.30, 0.2)], 0.0, mat=OD, segs=112)
    # pressed studs round the shoulder
    for i in range(16):
        a = math.radians(i * 22.5)
        VL("BodyStud", [(3.30, 0.50), (3.46, 0.46), (3.52, 0.32)], 5.0 * math.cos(a), x=5.0 * math.sin(a), mat=OD, segs=20)
    # the pressure plate, standing free over its spring ring
    VL("PlateRing", [(3.28, 3.95), (3.52, 3.95), (3.60, 3.86), (3.60, 3.60), (3.40, 3.52)], 0.0, mat="jp_steel", segs=84)
    VL("PlateTop", [(3.35, 3.42), (3.86, 3.46), (4.02, 3.36), (4.10, 3.05), (4.10, 2.55), (4.00, 2.42), (3.98, 1.66), (4.12, 1.55), (4.16, 1.40)], 0.0, mat=OD, segs=84)
    for i in range(8):
        a = math.radians(i * 45 + 22.5)
        VL("PlateDimple", [(4.08, 0.26), (4.17, 0.24), (4.21, 0.14)], 2.80 * math.cos(a), x=2.80 * math.sin(a), mat=OD, segs=18)
    # the fuse in the middle, with its key slot and the safe / armed marks
    VL("FuseBody", [(4.05, 1.38), (4.30, 1.38), (4.36, 1.30), (4.52, 1.24), (4.58, 1.12), (4.58, 0.55), (4.50, 0.50), (4.50, 0.1)], 0.0, mat="jp_steel", segs=56)
    B("FuseKey", (0.30, 1.70, 0.24), 0.0, 4.62, mat="jp_bright", bev=0.05)
    PIN("FusePin", 0.09, 2.9, 0.62, 4.34, mat="jp_bright", segs=14)
    B("RedMark", (0.22, 0.42, 0.05), 0.98, 4.60, mat="jp_red", bev=0.0); B("RedMarkB", (0.22, 0.42, 0.05), -0.98, 4.60, mat="jp_red", bev=0.0)
    # a side well with its cap, and the carrying handle on the other side
    PIN("WellCap", 0.62, 0.40, 0.0, 1.05, x=6.12, mat="jp_steel", segs=32); PIN("WellHex", 0.26, 0.24, 0.0, 1.05, x=6.36, mat="jp_bright", segs=6)
    for X in (-1.75, 1.75): B("GripLug", (0.42, 0.62, 0.80), X, 1.10, x=-6.20, mat="jp_steel", bev=0.06)
    S("GripBar", [(-1.95, 0.85, 0.2), (1.95, 0.85, 0.2), (1.80, 0.30, 0.3), (-1.80, 0.30, 0.3)], 0.36, x=-6.62, mat="jp_canvas", bev=0.10)
    # filler plug and what is stencilled on it
    VL("PlugTop", [(3.28, 0.62), (3.46, 0.62), (3.50, 0.54)], 4.55, mat="jp_steel", segs=28); B("PlugSlot", (0.72, 0.12, 0.08), 4.55, 3.50, mat="dark", bev=0.0)
    jp3.mark(n, "TxtA", "AT-62   7.5 KG", 0.0, 2.55, 6.13, 0.60, mat="jp_yellow"); jp3.mark(n, "TxtB", "LOT 11-20", 0.0, 0.0 + 2.55, -6.13, 0.52, mat="jp_yellow")
    jp3.ends(n, 6.0)
    return jp3.finish(n, {"Body": ["Body", "Plug"], "Plate": "Plate", "Fuse": ["Fuse", "Red", "Well"], "Grip": "Grip", "Text": "Txt"}, "WTMine.fbx", finish, bake, size, sub)
