# kanabo - iron-bound oak club, the oni's weapon (Dec 24 2026). X along the handle toward the head, handle at X = 3.
# Eight-sided oak that swells to the head, iron plates riveted round it with rows of forged studs, end cap with a boss, cord
# wrapped grip over rough leather, ring pommel with a worn iron ring.
import jp3, math
CNAME = "Kanabo"


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    n = jp3.start(G, CNAME, GX=4.6, GZ=0.0)
    L, RV, B, PIN, cut, join, lin, radial = n.L, n.RV, n.B, n.PIN, n.cut, n.join, n.lin, n.radial
    IR, OAK = "jp_iron", "jp_wood"
    u, Y, Zc = n.u, n.Y, n.Zc
    prof = [(10.6, 0.74), (13.0, 0.92), (18.0, 1.26), (24.0, 1.62), (30.0, 1.86), (34.5, 1.92)]       # flat-to-centre radius of the octagon
    def oct_(X, r, ch=0.10):
        """octagon with softened corners"""
        pts = []
        for i in range(8):
            a = math.radians(22.5 + 45 * i); R = r / math.cos(math.radians(22.5))
            for d in (-ch, 0.0, ch):
                b = a + d; k = R * (1 - (0.035 if d == 0 else 0.0))
                pts.append((u(math.sin(b) * k), Y(X), Zc(math.cos(b) * k)))
        return pts
    # ---- oak core, seen between the iron
    xs = [10.6, 11.5, 13.0, 15.5, 18.0, 21.0, 24.0, 27.0, 30.0, 33.0, 34.5]
    n.loft_rings("HaftCore", n.c, [oct_(X, lin(prof, X)) for X in xs], mat=OAK, bev=0.006)
    # ---- handle: oak under leather and cord, iron collar
    L("HaftNeck", [(0.2, 0.60), (0.6, 0.64), (5.0, 0.62), (9.6, 0.68), (10.8, 0.74)], mat=OAK, segs=40)
    L("GripLeather", [(0.9, 0.66), (1.0, 0.70), (9.2, 0.74), (9.3, 0.69)], mat=n.M("jp_poly", ribs=9.0), segs=40)
    # cord: two crossing spirals like a sword grip
    for sgn in (1, -1):
        pts = []
        for i in range(0, 16 * 12 + 1):
            t = i / (16 * 12); X = 1.15 + 7.95 * t; a = sgn * t * 12 * math.pi; r = 0.735 + 0.04 * t + (0.05 if (i // 8) % 2 == (0 if sgn > 0 else 1) else 0.0)
            pts.append((u(math.sin(a) * r), Y(X), Zc(math.cos(a) * r)))
        n.E.sweep(G, "GripCord", n.c, pts, u(0.115), mat="jp_canvas", res=2, bres=3, kind="POLY")
    for X in (0.72, 9.15): RV("GripKnot", [(X, 0.60), (X, 0.86), (X + 0.12, 0.92), (X + 0.30, 0.92), (X + 0.42, 0.86), (X + 0.42, 0.60)], mat="jp_canvas", segs=40)
    RV("SteelCollar", [(9.70, 0.66), (9.70, 0.98), (9.85, 1.06), (10.55, 1.06), (10.75, 0.98), (10.75, 0.70)], mat=IR, segs=44)
    cut(n.c.objects["SteelCollar"], RV("t", [(10.12, 1.00), (10.12, 1.2), (10.28, 1.2), (10.28, 1.00)], segs=44))
    # ---- pommel: iron cap, eye and a loose ring
    L("SteelPommel", [(-0.55, 0.30), (-0.50, 0.56), (-0.25, 0.80), (0.35, 0.84), (0.85, 0.78), (0.88, 0.62)], mat=IR, segs=44)
    n.E.sweep(G, "SteelEye", n.c, [n.P3(-0.45, 0.0, 0.26), n.P3(-0.85, 0.0, 0.28), n.P3(-1.05, 0.0, 0.0), n.P3(-0.85, 0.0, -0.28), n.P3(-0.45, 0.0, -0.26)], u(0.10), mat=IR)
    n.E.sweep(G, "SteelRing", n.c, [n.P3(-0.95 - 0.72 * (1 - math.cos(t)), 0.72 * math.sin(t) - 0.10, 0.10 * math.sin(2 * t)) for t in [math.pi * 2 * i / 12 for i in range(12)]], u(0.095), mat="jp_raw", cyclic=True)
    # ---- iron: a plate on each of the eight faces, held by bands; forged studs in rows
    def face(a, X0, X1, w0, w1, name, mat, lift=0.075):
        """a tapering plate lying on face angle a"""
        ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
        rings = []
        st = sorted({X0, X1} | {x for x, _ in prof if X0 < x < X1} | {X0 + (X1 - X0) * k / 6 for k in range(1, 6)})
        for X in st:
            w = w0 + (w1 - w0) * (X - X0) / (X1 - X0)
            r0 = lin(prof, X) - 0.04; r1 = lin(prof, X) + lift
            loc = [(-w, r0), (w, r0), (w, r1 - 0.03), (w - 0.05, r1), (-w + 0.05, r1), (-w, r1 - 0.03)]
            rings.append([(u(px * ca + pr * sa), Y(X), Zc(-px * sa + pr * ca)) for px, pr in loc])
        return n.loft_rings(name, n.c, rings, mat=mat, bev=0.004)
    w = lambda X: lin(prof, X) * 0.33
    for i in range(8): face(45 * i, 14.2, 33.9, w(14.2), w(33.9), "PlateFace", IR)
    for X, wd in ((13.6, 0.75), (20.4, 0.62), (27.2, 0.62), (33.3, 0.95)):
        a, b = lin(prof, X), lin(prof, X + wd)
        o = n.loft_rings("PlateBand", n.c, [oct_(X, a + 0.06), oct_(X + 0.06, a + 0.15), oct_(X + wd - 0.06, b + 0.15), oct_(X + wd, b + 0.06)], mat=IR, bev=0.006)
    def stud(X, a, h, r, name="StudIron", mat=IR, seg=4):
        """a forged stud: square base, blunt four-sided point, standing on face angle a"""
        base = lin(prof, X) + 0.06
        prof2 = [(0.0, r), (h * 0.30, r * 0.96), (h * 0.82, r * 0.42), (h, r * 0.16)]
        rings = []
        for hh, rr in prof2:
            ring = []
            for k in range(seg * 2):
                b = math.pi * 2 * (k + 0.5) / (seg * 2); q = rr * (1.0 if k % 2 == 0 else 0.98)
                ring.append((q * math.cos(b), q * math.sin(b), base + hh))
            rings.append(ring)
        ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
        o = n.loft_rings(name, n.c, [[(u(px * ca + pr * sa), Y(X + pl), Zc(-px * sa + pr * ca)) for px, pl, pr in ring] for ring in rings], mat=mat, bev=0.005)
        o["bevsegs"] = 1
        return o
    xs2 = [15.6, 17.3, 19.0, 22.2, 24.0, 25.8, 28.8, 30.5, 32.2]
    for i in range(8):
        for j, X in enumerate(xs2):
            if i % 2 == 0 or j % 3 == 1: stud(X, 45 * i, 0.52 + 0.012 * (X - 15), 0.27 + 0.006 * (X - 15))
            else: stud(X, 45 * i, 0.16, 0.13, "StudRivet", "jp_raw", 5)
    # polished points where it has been used
    # ---- end cap: domed iron with a boss
    n.loft_rings("PlateCap", n.c, [oct_(34.3, 1.98), oct_(34.4, 2.08), oct_(34.95, 2.08), oct_(35.25, 1.86), oct_(35.45, 1.40), oct_(35.52, 0.95)], mat=IR, bev=0.010)
    L("PlateBoss", [(35.45, 0.70), (35.75, 0.66), (36.15, 0.34), (36.28, 0.10)], mat="jp_raw", segs=32)
    for a in range(0, 360, 45): radial(L("PlateCapRivet", [(35.2, 0.16), (35.48, 0.15), (35.56, 0.08)], mat="jp_raw", segs=14), a + 22.5, 1.42, 0.0)
    jp3.mark(n, "TxtA", "鬼に金棒", 11.95, 0.0, 0.905, 0.42)
    n.marker("Handle", n.c, (0, 0, 0)); n.marker("End", n.c, (0, Y(33.0), Zc(-1.9)), 0.04)
    return jp3.finish(n, {"Grip": "Grip", "Haft": "Haft", "Steel": "Steel", "Blade": "Plate", "Studs": "Stud", "Text": "Txt"}, "Kanabo.fbx", finish, bake, size, sub)
