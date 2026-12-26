# loot3 - what lies on the ground (Dec 24 2026): ammunition in real packets, scrap metal, a powder tin, two tagged keys, the
# field radio and the flare pistol. One atlas, one group per item, laid out in a row along X (inches). Real sizes.
import jp3, math
CNAME = "Loot"


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    n = jp3.start(G, CNAME, GX=0.0, GZ=0.0)
    S, L, RV, VL, B, PIN, cut, join = n.S, n.L, n.RV, n.VL, n.B, n.PIN, n.cut, n.join
    P3, u = n.P3, n.u
    K = G["KINDS"]
    card = lambda b, w: dict(base=b, wear=w, metal=0, rough=0.86, edge=0.75, patch=0.6, mottle=0.35, scratch=0.15)
    K["lt_tan"] = card((0.30, 0.205, 0.115), (0.46, 0.37, 0.26)); K["lt_white"] = card((0.50, 0.49, 0.45), (0.34, 0.29, 0.22))
    K["lt_green"] = card((0.075, 0.100, 0.052), (0.30, 0.26, 0.18)); K["lt_blue"] = card((0.026, 0.050, 0.100), (0.34, 0.31, 0.26)); K["lt_red"] = card((0.190, 0.026, 0.020), (0.38, 0.29, 0.23))
    K["lt_grey"] = card((0.155, 0.150, 0.130), (0.36, 0.33, 0.28)); K["lt_paper"] = card((0.46, 0.39, 0.26), (0.30, 0.24, 0.16)); K["lt_ink"] = card((0.018, 0.017, 0.016), (0.10, 0.09, 0.08))
    K["lt_copper"] = dict(base=(0.40, 0.175, 0.085), wear=(0.66, 0.40, 0.25), metal=1, rough=0.34, scratch=0.3, mottle=0.3)
    K["lt_hull"] = dict(base=(0.30, 0.022, 0.018), wear=(0.42, 0.12, 0.10), metal=0, rough=0.40, edge=0.3, mottle=0.2)
    K["lt_rust"] = dict(base=(0.165, 0.070, 0.030), wear=(0.30, 0.26, 0.23), metal=0, rough=0.86, edge=0.7, patch=1.6, mottle=1.0, scratch=0.3)
    K["lt_orange"] = dict(base=(0.33, 0.080, 0.014), wear=(0.24, 0.15, 0.10), metal=0, rough=0.52, edge=0.8, patch=0.7, mottle=0.3, scratch=0.4)
    BR, ST, PK = "jp_brass", "jp_steel", "jp_park"

    def base_up(name, X, x, r, top, rim=None, seg=11):
        """a cartridge standing nose down: case head, extractor groove, primer"""
        o = VL(name, [(top - 0.26, r), (top - 0.14, r * 0.84), (top - 0.06, rim or r), (top, (rim or r) * 0.985)], X, x=x, mat=BR, segs=seg, bev=0.0)
        VL(name + "Pr", [(top - 0.03, r * 0.42), (top + 0.006, r * 0.42)], X, x=x, mat="lt_copper", segs=9, bev=0.0)
        return o

    def lying(name, X, x, Z, r, case, bullet, shoulder=None, turn=0.0):
        """one loose cartridge on its side"""
        pr = [(X, r * 0.96), (X + 0.05, r), (X + 0.09, r * 0.82), (X + 0.15, r * 0.82), (X + 0.18, r)]
        if shoulder: pr += [(X + case * 0.80, r * 0.95), (X + case * 0.87, shoulder), (X + case, shoulder)]
        else: pr += [(X + case, r * 0.97)]
        b = shoulder or r * 0.94
        L(name, pr, x=x, Z=Z, mat=BR, segs=22, bev=0.0)
        L(name + "Tip", [(X + case - 0.02, b * 0.97), (X + case + bullet * 0.35, b * 0.94), (X + case + bullet * 0.72, b * 0.62), (X + case + bullet * 0.95, b * 0.24), (X + case + bullet, b * 0.08)], x=x, Z=Z, mat="lt_copper", segs=22, bev=0.0)

    def box(g, X0, lx, wy, h, mat, grid, r, top, text, small, rim=None, flap=True, label="lt_paper", ink="lt_ink", rows=None):
        """an opened cartridge box: walls, tray, lid flap folded back, printed label, cartridges base up"""
        t = 0.055; cx = X0 + lx / 2
        B(g + "BoxBottom", (wy, lx, t), cx, t / 2, mat=mat, bev=0.008)
        for s in (1, -1): B(g + "BoxSide", (t, lx, h), cx, h / 2, x=s * (wy / 2 - t / 2), mat=mat, bev=0.010)
        for X in (X0 + t / 2, X0 + lx - t / 2): B(g + "BoxEnd", (wy - t * 2, t, h * 0.985), X, h * 0.985 / 2, mat=mat, bev=0.010)
        nx, ny = grid
        px, py = (lx - t * 2) / nx, (wy - t * 2) / ny
        B(g + "Tray", (wy - t * 2.1, lx - t * 2.1, 0.05), cx, top - 0.24, mat="lt_grey", bev=0.004)
        for i in range(nx):
            for j in range(ny):
                if (i, j) in ((nx - 1, ny - 1), (nx - 1, ny - 2)): continue          # two are gone
                base_up(g + "Rnd", X0 + t + px * (i + 0.5), -wy / 2 + t + py * (j + 0.5), r, top, rim)
        if flap:                                                                     # lid folded back over the rear wall, slightly bent
            S(g + "BoxLid", [(X0, h - 0.04), (X0 + t, h - 0.04), (X0 - lx * 0.10, h * 1.0 + wy * 0.42), (X0 - lx * 0.14, h * 1.0 + wy * 0.84, 0.05), (X0 - lx * 0.14 - t, h * 1.0 + wy * 0.84, 0.05), (X0 - lx * 0.10 - t, h * 1.0 + wy * 0.42)], wy - 0.02, mat=mat, bev=0.008)
            for s in (1, -1): S(g + "BoxTab", [(X0 + 0.02, h - 0.06), (X0 + lx * 0.16, h - 0.02, 0.1), (X0 + lx * 0.12, h + 0.34, 0.12), (X0 + 0.02, h + 0.30)], 0.045, x=s * (wy / 2 - 0.02), mat=mat, bev=0.006)
        for s in (1, -1):
            B(g + "Label", (0.018, lx * 0.80, h * 0.62), cx, h * 0.50, x=s * (wy / 2 + 0.006), mat=label, bev=0.0)
            jp3.mark(n, g + "TxtA", text, cx, h * 0.60, s * (wy / 2 + 0.018), h * 0.26, mat=ink)
            jp3.mark(n, g + "TxtB", small, cx, h * 0.32, s * (wy / 2 + 0.018), h * 0.15, mat=ink)

    # ---- 9 mm, 50 to a box
    box("P9", 0.0, 4.4, 2.7, 1.45, "lt_white", (9, 5), 0.196, 1.36, "9mm 普通弾", "50発入  防衛装備")
    lying("P9Loose", 0.7, 1.75, 0.20, 0.196, 0.75, 0.42)
    # ---- 5.56
    box("R5", 9.0, 4.2, 2.4, 2.50, "lt_green", (8, 5), 0.189, 2.38, "5.56mm 小銃弾", "40発入  89式")
    lying("R5Loose", 9.6, 1.62, 0.19, 0.189, 1.76, 0.52, 0.125)
    # ---- 7.62
    box("R7", 18.0, 4.5, 2.6, 2.85, "lt_tan", (6, 4), 0.236, 2.72, "7.62mm 狙撃用", "20発入  精密")
    lying("R7Loose", 18.5, 1.78, 0.24, 0.236, 2.01, 0.80, 0.171)
    # ---- .44 magnum
    box("M4", 27.0, 4.6, 2.6, 1.75, "lt_blue", (7, 4), 0.228, 1.64, ".44 MAGNUM", "25発入  240gr", rim=0.257)
    lying("M4Loose", 27.8, 1.78, 0.26, 0.250, 1.28, 0.34)
    # ---- 12 gauge
    g = "S12"; X0 = 36.0
    box(g, X0, 4.9, 3.4, 2.75, "lt_red", (5, 4), 0.395, 2.62, "12番 散弾", "00B  25発入", rim=0.44)
    L("S12Hull", [(X0 + 0.95, 0.395), (X0 + 1.0, 0.40), (X0 + 3.0, 0.40), (X0 + 3.05, 0.375), (X0 + 3.07, 0.20)], x=2.35, Z=0.44, mat="lt_hull", segs=30, bev=0.0)
    L("S12Brass", [(X0 + 0.40, 0.435), (X0 + 0.46, 0.435), (X0 + 0.48, 0.405), (X0 + 0.98, 0.405)], x=2.35, Z=0.44, mat=BR, segs=30, bev=0.0)
    # ---- 9x39 for the AS VAL: grey card, Cyrillic print
    box("V9", 46.0, 4.0, 2.4, 2.20, "lt_grey", (7, 4), 0.222, 2.08, "9×39  СП-5", "20 ШТ.  1988", label="lt_tan")
    lying("V9Loose", 46.7, 1.65, 0.23, 0.222, 1.52, 0.72, 0.186)
    # ---- 12.7 mm: a steel can, lid shut, two rounds lying on it
    def can(g, X0, lx, wy, h, text, small):
        cx = X0 + lx / 2
        o = S(g + "Can", [(X0 + 0.05, 0.0, 0.12), (X0 + lx - 0.05, 0.0, 0.12), (X0 + lx - 0.05, h * 0.86), (X0 + 0.05, h * 0.86)], wy, mat="jp_od", bev=0.030)
        for s in (1, -1):
            for X in (X0 + lx * 0.20, X0 + lx * 0.80): B(g + "CanRib", (0.07, 0.22, h * 0.66), X, h * 0.42, x=s * (wy / 2 + 0.01), mat="jp_od", bev=0.030)
        S(g + "Lid", [(X0 - 0.06, h * 0.84, 0.05), (X0 + lx + 0.06, h * 0.84, 0.05), (X0 + lx + 0.06, h * 0.97, 0.10), (X0 - 0.06, h * 0.97, 0.10)], wy + 0.16, mat="jp_od", bev=0.028)
        S(g + "LidStep", [(X0 + 0.35, h * 0.955), (X0 + lx - 0.35, h * 0.955), (X0 + lx - 0.45, h * 1.0, 0.05), (X0 + 0.45, h * 1.0, 0.05)], wy - 0.5, mat="jp_od", bev=0.020)
        n.E.sweep(G, g + "Handle", n.c, [P3(cx - lx * 0.26, h * 0.98, 0), P3(cx - lx * 0.25, h * 1.09, 0), P3(cx - lx * 0.12, h * 1.12, 0), P3(cx + lx * 0.12, h * 1.12, 0), P3(cx + lx * 0.25, h * 1.09, 0), P3(cx + lx * 0.26, h * 0.98, 0)], u(0.085), mat=PK, res=8, bres=4)
        S(g + "Latch", [(X0 + lx + 0.02, h * 0.50, 0.05), (X0 + lx + 0.13, h * 0.50, 0.05), (X0 + lx + 0.16, h * 0.94, 0.05), (X0 + lx + 0.02, h * 0.94, 0.05)], wy * 0.46, mat=PK, bev=0.014)
        PIN(g + "Hinge", 0.10, wy * 0.6, X0 - 0.10, h * 0.90, mat=PK, segs=18)
        for s in (1, -1):
            jp3.mark(n, g + "TxtA", text, cx, h * 0.55, s * (wy / 2 + 0.012), h * 0.150, mat="jp_yellow"); jp3.mark(n, g + "TxtB", small, cx, h * 0.36, s * (wy / 2 + 0.012), h * 0.085, mat="jp_yellow")
    can("H50", 56.0, 6.8, 3.4, 5.4, "12.7mm 重機", "10発  対物")
    for i, x in enumerate((2.3, 3.15)): lying("H50Loose", 57.0 + i * 0.4, x, 0.41, 0.402, 3.9, 1.55, 0.283)
    # ---- the minigun's belt: can with the lid off, linked rounds hanging over the edge
    can("Belt", 72.0, 7.4, 3.8, 5.0, "7.62mm 弾帯", "100発  連結")
    pth = [(73.0 + i * 0.52, 5.62 + 0.20 * math.sin(i * 0.9)) for i in range(10)] + [(78.25, 5.35), (78.72, 4.95), (79.80, 4.55), (79.95, 4.05), (79.98, 3.53), (79.96, 3.01), (79.92, 2.49), (79.90, 1.97), (79.98, 1.45), (80.15, 0.95), (80.55, 0.55), (81.05, 0.32), (81.57, 0.26), (82.09, 0.26)]
    for i, (X, Z) in enumerate(pth):
        G_ = 1.35
        PIN("BeltCase", 0.225, 1.95, X, Z, x=0.35, mat=BR, segs=16, bev=0.0); PIN("BeltNeck", 0.160, 0.34, X, Z, x=-0.78, mat=BR, segs=14, bev=0.0)
        PIN("BeltTip", 0.150, 0.42, X, Z, x=-1.14, mat="lt_copper", segs=14, bev=0.0); PIN("BeltTip2", 0.090, 0.26, X, Z, x=-1.46, mat="lt_copper", segs=12, bev=0.0)
        for x in (0.75, 0.10): PIN("BeltLink", 0.262, 0.26, X, Z, x=x, mat=PK, segs=14, bev=0.0)
    # ---- scrap: a gear, a bent plate, pipe with a flange, spring, bolts and nuts, a length of chain
    X0 = 92.0
    pts = []
    for i in range(18):
        for da, r in ((-0.30, 1.42), (-0.20, 1.74), (0.20, 1.74), (0.30, 1.42)):
            a = math.pi * 2 * (i + da) / 18; pts.append((X0 + 1.9 + r * math.cos(a), 1.62 + r * math.sin(a)))
    ge = S("ScrapGear", pts, 0.55, x=0.55, mat="jp_raw", bev=0.012); cut(ge, PIN("t", 0.48, 2.0, X0 + 1.9, 1.62, x=0.55, segs=32)); cut(ge, join([PIN("t", 0.22, 2.0, X0 + 1.9 + 0.95 * math.cos(math.radians(a)), 1.62 + 0.95 * math.sin(math.radians(a)), x=0.55, segs=20) for a in range(20, 380, 72)]))
    PIN("ScrapHub", 0.66, 0.80, X0 + 1.9, 1.62, x=0.55, mat="jp_raw", segs=32); cut(n.c.objects["ScrapHub"], PIN("t", 0.40, 2.0, X0 + 1.9, 1.62, x=0.55, segs=28))
    S("ScrapPlate", [(X0 - 0.4, 0.02), (X0 + 3.4, 0.05), (X0 + 4.6, 0.70), (X0 + 5.5, 1.75), (X0 + 5.38, 1.86), (X0 + 4.45, 0.86), (X0 + 3.35, 0.22), (X0 - 0.4, 0.18)], 3.4, x=-0.4, mat="lt_rust", bev=0.014)
    cut(n.c.objects["ScrapPlate"], join([VL("t", [(-1, 0.20), (3, 0.20)], X0 + 0.3 + k * 1.1, x=x, segs=20) for k in range(3) for x in (-1.75, 0.95)]))
    L("ScrapPipe", [(X0 - 0.9, 0.62), (X0 + 3.8, 0.62)], x=-1.25, Z=0.86, mat="lt_rust", segs=36); cut(n.c.objects["ScrapPipe"], L("t", [(X0 - 2, 0.50), (X0 + 6, 0.50)], x=-1.25, Z=0.86, segs=30))
    RV("ScrapFlange", [(X0 + 3.4, 0.60), (X0 + 3.4, 1.05), (X0 + 3.7, 1.05), (X0 + 3.7, 0.60)], x=-1.25, Z=0.86, mat="jp_raw", segs=40)
    sp = [P3(X0 + 0.4 + 2.6 * i / 96, 2.02 + 0.36 * math.sin(i / 96 * 14 * math.pi), -0.55 + 0.36 * math.cos(i / 96 * 14 * math.pi)) for i in range(97)]
    n.E.sweep(G, "ScrapSpring", n.c, sp, u(0.062), mat="jp_steelmark", res=2, bres=3, kind="POLY")
    def hexa(name, X, Z, x, r, h, mat): return S(name, [(X + r * math.cos(math.radians(a)), Z + r * math.sin(math.radians(a))) for a in range(0, 360, 60)], h, x=x, mat=mat, bev=0.012)
    for X, x, a in ((X0 + 4.6, 1.75, 0), (X0 + 0.2, 2.05, 1)):
        hexa("ScrapNut", X, 0.34, x, 0.36, 0.36, "jp_raw"); PIN("ScrapBolt", 0.19, 1.5, X, 0.34, x=x - 0.62, mat="jp_raw", segs=20)

    for i in range(6):                                                                # chain
        c0 = (X0 + 5.2 - i * 0.62, 0.20, 2.25 + 0.20 * math.sin(i * 1.3)); fl = i % 2
        ring = [(c0[0] + 0.46 * math.cos(t), c0[1] + (0.24 * math.sin(t) if fl else 0.03 * math.sin(t)), c0[2] + (0.03 * math.sin(t) if fl else 0.24 * math.sin(t))) for t in [math.pi * 2 * k / 10 for k in range(10)]]
        n.E.sweep(G, "ScrapChain", n.c, [P3(a, b, c_) for a, b, c_ in ring], u(0.075), mat="lt_rust", cyclic=True, res=4, bres=3)
    # ---- powder: a tin with a screw cap and an old paper label
    X0 = 106.0
    VL("PowderTin", [(0.0, 1.46), (0.04, 1.56), (0.12, 1.56), (0.16, 1.50), (3.45, 1.50), (3.49, 1.56), (3.57, 1.56), (3.62, 1.48), (3.80, 0.98), (3.84, 0.80), (4.06, 0.80)], X0, mat="jp_red", segs=56)
    VL("PowderCap", [(3.98, 0.94), (4.02, 0.98), (4.42, 0.98), (4.48, 0.92), (4.50, 0.4)], X0, mat="jp_raw", segs=44); cut(n.c.objects["PowderCap"], join([B("t", (0.10, 0.07, 0.5), X0 + 1.0 * math.cos(math.radians(a)), 4.22, x=1.0 * math.sin(math.radians(a))) for a in range(0, 360, 15)]))
    o = VL("PowderLabel", [(0.75, 1.508), (0.76, 1.518), (3.0, 1.518), (3.01, 1.508)], X0, mat="lt_paper", segs=56, bev=0.0)
    def wrap(o, s, r):                                                                # print follows the tin
        for v in o.data.vertices:
            t = (v.co.y - n.Y(X0)) / u(r); v.co.x = s * u(r) * math.cos(t); v.co.y = n.Y(X0) + u(r) * math.sin(t)
    for s in (1, -1): wrap(jp3.mark(n, "PowderTxtA", "火薬", X0, 2.15, s * 1.52, 0.95, mat="lt_ink"), s, 1.526); wrap(jp3.mark(n, "PowderTxtB", "取扱注意", X0, 1.20, s * 1.52, 0.34, mat="jp_red"), s, 1.526)
    # ---- keys: steel key on a ring with a stamped tag
    def key(g, X0, tag, text):
        kz = 0.09
        def flat(name, pts, th, z, mat): # lies flat: outline in X / x
            r = [[(u(x), n.Y(X), n.Zc(z + dz)) for X, x in pts] for dz in (0.0, th)]
            return n.loft_rings(name, n.c, r, mat=mat, bev=0.010)
        bow = VL(g + "Bow", [(0.02, 0.60), (0.18, 0.60)], X0 + 0.6, mat="jp_bright", segs=36, bev=0.012); cut(bow, VL("t", [(-1, 0.20), (1, 0.20)], X0 + 0.32, segs=22))
        teeth = [(X0 + 1.10, 0.20), (X0 + 1.10, -0.20), (X0 + 3.0, -0.20), (X0 + 3.18, -0.06), (X0 + 3.02, 0.12), (X0 + 2.86, 0.02), (X0 + 2.70, 0.17), (X0 + 2.50, 0.05), (X0 + 2.34, 0.19), (X0 + 2.14, 0.08), (X0 + 1.96, 0.20), (X0 + 1.78, 0.10), (X0 + 1.62, 0.20)]
        flat(g + "Blade", teeth[::-1], 0.10, 0.05, "jp_bright")
        n.E.sweep(G, g + "Ring", n.c, [P3(X0 - 0.10 + 0.62 * math.cos(t) - 0.3, 0.16 + 0.12 * math.cos(t), 0.62 * math.sin(t)) for t in [math.pi * 2 * k / 14 for k in range(14)]], u(0.055), mat="jp_raw", cyclic=True, res=4, bres=4)
        tg = flat(g + "Tag", [(X0 - 0.80, 0.62), (X0 - 0.80, -0.62), (X0 - 1.05, -0.78), (X0 - 3.3, -0.78), (X0 - 3.45, -0.64), (X0 - 3.45, 0.64), (X0 - 3.3, 0.78), (X0 - 1.05, 0.78)], 0.12, 0.02, tag)
        cut(tg, VL("t", [(-1, 0.15), (1, 0.15)], X0 - 1.08, segs=20))
        t_ = jp3.mark(n, g + "Txt", text, 0.0, 0.0, 0.02, 0.62, mat="lt_paper")      # printed on the upper face
        from mathutils import Matrix
        t_.data.transform(Matrix.Translation((-u(0.024), -n.Y(0.0), -n.Zc(0.0)))); t_.data.transform(Matrix(((0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 0), (0, 0, 0, 1))) if False else Matrix.Rotation(math.radians(-90), 4, 'Y')); t_.data.transform(Matrix.Translation((0.0, n.Y(X0 - 2.2), n.Zc(0.150))))
    key("KeyA", 118.0, "jp_red", "武器庫"); key("KeyP", 128.0, "lt_blue", "警察")
    # ---- field radio: olive steel set, whip antenna, handset on a coiled cord
    X0 = 138.0
    S("RadioBody", [(X0, 0.0, 0.15), (X0 + 5.4, 0.0, 0.15), (X0 + 5.4, 7.6, 0.25), (X0, 7.6, 0.25)], 2.7, mat="jp_od", bev=0.045)
    S("RadioTop", [(X0 + 0.15, 7.5), (X0 + 5.25, 7.5), (X0 + 5.15, 8.15, 0.15), (X0 + 0.25, 8.15, 0.15)], 2.45, mat=PK, bev=0.030)
    for i, X in enumerate((X0 + 1.0, X0 + 2.2)): VL("RadioKnob", [(8.1, 0.44), (8.16, 0.48), (8.70, 0.44), (8.76, 0.36)], X, x=-0.45, mat="jp_poly", segs=28); cut([o for o in n.c.objects if o.name.startswith("RadioKnob")][-1], join([B("t", (0.07, 0.07, 0.7), X + 0.49 * math.cos(math.radians(a)), 8.45, x=-0.45 + 0.49 * math.sin(math.radians(a))) for a in range(0, 360, 24)]))
    VL("RadioAntBase", [(8.1, 0.42), (8.5, 0.42), (8.6, 0.30), (9.6, 0.24), (9.7, 0.12)], X0 + 4.6, x=0.55, mat="rubber", segs=24)
    VL("RadioAnt", [(9.6, 0.085), (14.0, 0.075), (18.5, 0.060), (18.6, 0.10), (18.75, 0.06)], X0 + 4.6, x=0.55, mat=ST, segs=12)
    for s in (1, -1):
        for k in range(5): B("RadioRib", (0.07, 4.4, 0.16), X0 + 2.7, 1.0 + k * 0.42, x=s * 1.35, mat="jp_od", bev=0.020)
        B("RadioPlate", (0.03, 3.4, 1.1), X0 + 2.7, 6.3, x=s * 1.352, mat="jp_alu", bev=0.006); jp3.mark(n, "RadioTxt", "野外無線機", X0 + 2.7, 6.5, s * 1.368, 0.52); jp3.mark(n, "RadioTxtB", "周波数 121.5", X0 + 2.7, 5.98, s * 1.368, 0.28)
    B("RadioDial", (0.05, 1.5, 0.9), X0 + 3.6, 4.6, x=1.36, mat="lt_paper", bev=0.010); PIN("RadioTune", 0.62, 0.42, X0 + 1.5, 4.6, x=1.50, mat="jp_poly", segs=36, bev=0.03); B("RadioTuneMark", (0.03, 0.08, 0.5), X0 + 1.5, 4.85, x=1.715, mat="jp_white", bev=0.0)
    S("RadioHsBar", [(X0 - 1.15, 2.4, 0.3), (X0 - 0.35, 2.4, 0.3), (X0 - 0.35, 7.0, 0.3), (X0 - 1.15, 7.0, 0.3)], 0.95, mat="jp_poly", bev=0.09, n=8)
    for Z in (2.3, 6.9): L("RadioHsCup", [(X0 - 1.55, 0.66), (X0 - 1.45, 0.76), (X0 - 0.45, 0.76), (X0 - 0.35, 0.60)], Z=Z, mat="jp_poly", segs=32)
    cd = [P3(X0 - 0.95 + 0.16 * math.sin(i * 0.9) - 0.5 * math.sin(i / 90 * math.pi), 1.7 - 1.35 * math.sin(i / 90 * math.pi) + 0.0, 0.0 + 0.16 * math.cos(i * 0.9) + i / 90 * 0.9) for i in range(91)]
    n.E.sweep(G, "RadioCord", n.c, cd, u(0.055), mat="rubber", res=2, bres=3, kind="POLY")
    # ---- flare pistol: fat orange barrel, black grip, hammer
    X0 = 156.0
    RV("FlareBarrel", [(X0 + 0.2, 0.54), (X0 + 0.2, 0.86), (X0 + 0.5, 0.90), (X0 + 1.4, 0.90), (X0 + 1.55, 0.76), (X0 + 5.6, 0.74), (X0 + 5.75, 0.86), (X0 + 6.2, 0.86), (X0 + 6.3, 0.78), (X0 + 6.3, 0.54)], Z=5.0, mat="lt_orange", segs=52)
    L("FlareShell", [(X0 + 0.16, 0.53), (X0 + 0.22, 0.53), (X0 + 5.6, 0.50)], Z=5.0, mat=BR, segs=36)
    S("FlareFrame", [(X0 - 1.0, 4.2, 0.1), (X0 + 2.9, 4.2, 0.2), (X0 + 2.9, 3.6, 0.2), (X0 - 0.2, 3.5, 0.2), (X0 - 1.3, 3.7, 0.2), (X0 - 1.5, 4.8, 0.3), (X0 - 0.9, 5.75, 0.25), (X0 + 0.15, 5.75, 0.1), (X0 + 0.15, 4.2)], 1.12, mat="lt_orange", bev=0.020)
    zs = [3.75, 3.3, 2.6, 1.8, 1.0, 0.3, 0.0]
    jp3.grip(n, "FlareGrip", zs, [(3.75, X0 + 0.55), (2.6, X0 + 0.20), (1.0, X0 - 0.45), (0.0, X0 - 0.80)], [(3.75, X0 - 1.35), (2.6, X0 - 1.55), (1.0, X0 - 2.35), (0.0, X0 - 2.85)], [(3.75, 0.50), (1.8, 0.58), (0.0, 0.62)], mat="grip_stipple", flutes=(2.7, 2.0, 1.3))
    jp3.guard(n, "FlareGuard", X0 + 0.55, X0 + 2.7, 3.62, 2.35, "lt_orange", w=0.55, t=0.16, r=0.45); jp3.trigger(n, X0 + 1.4, 3.65, mat=ST, name="FlareTrigger", s=1.0)
    S("FlareHammer", [(X0 - 1.25, 5.2), (X0 - 0.95, 5.3), (X0 - 0.90, 6.0), (X0 - 1.30, 6.45, 0.1), (X0 - 1.75, 6.55, 0.1), (X0 - 1.45, 6.05, 0.1)], 0.36, mat=ST, bev=0.010)
    B("FlareSight", (0.14, 0.32, 0.30), X0 + 5.95, 5.98, mat=ST, bev=0.006); PIN("FlarePin", 0.20, 1.24, X0 + 2.45, 4.0, mat=ST, segs=24)
    for s in (1, -1): jp3.mark(n, "FlareTxt", "信号拳銃 26mm", X0 + 3.6, 5.0, s * 0.752, 0.40, mat="lt_ink")
    n.marker("Handle", n.c, (0, 0, 0)); n.marker("End", n.c, (0, u(3.0), 0), 0.04)
    gs = {k: k for k in ("P9", "R5", "R7", "M4", "S12", "V9", "H50", "Belt", "Scrap", "Powder", "KeyA", "KeyP", "Radio", "Flare")}
    return jp3.finish(n, gs, "Loot.fbx", finish, bake, size, sub)
