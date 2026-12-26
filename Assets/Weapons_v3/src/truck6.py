# truck6 - six-wheel army truck (Dec 24 2026). One unit = 10 inches: X forward (cab in front), Z up from the road, x to the left.
# Bonnet, two-door cab, steel frame, slatted cargo bed with bows. build(...) = the Pact's truck in olive with canvas and red
# star; wreck=True = burnt out: no glass, no canvas, bent bows, bare rims, a door hanging open.
import jp3, math, random
from mathutils import Matrix, Vector
CNAME = "PactTruck"


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3", wreck=False, cname=None):
    import bpy
    cname = cname or CNAME
    n = jp3.start(G, cname, GX=0.0, GZ=0.0)
    S, L, RV, VL, B, PIN, cut, join, P3, u = n.S, n.L, n.RV, n.VL, n.B, n.PIN, n.cut, n.join, n.P3, n.u
    K = G["KINDS"]; rnd = random.Random(7)
    K["tk_olive"] = dict(base=(0.060, 0.070, 0.036), wear=(0.20, 0.16, 0.11), metal=0, rough=0.66, edge=0.9, scratch=0.45, patch=0.9, mottle=0.5)
    K["tk_under"] = dict(base=(0.030, 0.029, 0.027), wear=(0.15, 0.095, 0.060), metal=0, rough=0.80, edge=0.8, scratch=0.3, patch=1.0, mottle=0.7)
    K["tk_canvas"] = dict(base=(0.115, 0.112, 0.068), wear=(0.20, 0.19, 0.13), metal=0, rough=0.95, weave=1.0, edge=0.4, mottle=0.55)
    K["tk_wood"] = dict(base=(0.105, 0.080, 0.050), wear=(0.26, 0.21, 0.15), metal=0, rough=0.85, grain=1.0, edge=0.7, mottle=0.5, patch=0.6)
    K["tk_tyre"] = dict(base=(0.020, 0.020, 0.020), wear=(0.090, 0.080, 0.066), metal=0, rough=0.90, edge=0.7, mottle=0.6, patch=0.7)
    K["tk_char"] = dict(base=(0.030, 0.026, 0.023), wear=(0.215, 0.090, 0.036), metal=0, rough=0.92, edge=1.0, scratch=0.25, patch=2.0, mottle=1.0)
    K["tk_rust"] = dict(base=(0.150, 0.062, 0.026), wear=(0.055, 0.044, 0.038), metal=0, rough=0.92, edge=0.6, patch=2.0, mottle=1.0)
    K["tk_ash"] = dict(base=(0.110, 0.100, 0.090), wear=(0.035, 0.030, 0.028), metal=0, rough=0.95, edge=0.5, patch=1.4, mottle=1.0)
    K["tk_star"] = dict(base=(0.300, 0.022, 0.016), wear=(0.10, 0.09, 0.06), metal=0, rough=0.6, edge=0.4, patch=1.0)
    OL, UN, CV, WD, TY, RIM = ("tk_char", "tk_rust", "tk_ash", "tk_char", "tk_ash", "tk_rust") if wreck else ("tk_olive", "tk_under", "tk_canvas", "tk_wood", "tk_tyre", "tk_olive")

    # ---- frame, axles, springs, exhaust
    for s in (1, -1): S("FrameRail", [(-13.6, 2.7), (13.0, 2.7), (13.0, 3.45), (-13.6, 3.45)], 0.34, x=s * 1.75, mat=UN, bev=0.03)
    for X in (-13.4, -7.4, -1.5, 4.6, 12.7): B("FrameCross", (3.4, 0.36, 0.55), X, 3.05, mat=UN, bev=0.03)
    AX = (9.7, -5.0, -9.7)
    for X in AX:
        PIN("FrameAxle", 0.30, 6.4, X, 2.02, mat=UN, segs=20, bev=0.02); L("FrameDiff", [(X - 0.75, 0.25), (X - 0.5, 0.62), (X + 0.5, 0.62), (X + 0.75, 0.25)], x=0.5, Z=2.02, mat=UN, segs=24)
        for s in (1, -1): n.E.sweep(G, "FrameSpring", n.c, [P3(X - 2.0, 2.75, s * 1.95), P3(X, 2.30, s * 1.95), P3(X + 2.0, 2.75, s * 1.95)], u(0.17), mat=UN, res=8, bres=2)
    L("FrameShaft", [(-9.0, 0.16), (6.0, 0.16)], Z=2.25, mat=UN, segs=14)
    n.E.sweep(G, "FrameExhaust", n.c, [P3(6.0, 2.6, -1.2), P3(2.0, 2.45, -2.3), P3(-1.2, 2.4, -3.0), P3(-2.2, 2.4, -4.3)], u(0.19), mat="tk_rust", res=8, bres=3); L("FrameMuffler", [(0.0, 0.2), (0.15, 0.42), (2.6, 0.42), (2.75, 0.2)], x=-2.45, Z=2.42, mat="tk_rust", segs=24)

    # ---- wheels: rim with a dished centre and hand holes, big tyre with block tread; burnt = rim and a little wire
    def wheel(X, x, i):
        s = 1 if x > 0 else -1; obs = []
        r = 2.05
        rim = RV("WheelRim", [(-0.46, 1.02), (-0.46, 1.16), (-0.40, 1.20), (0.40, 1.20), (0.46, 1.16), (0.46, 1.02), (0.30, 0.98), (0.24, 0.40), (0.42, 0.34), (0.42, 0.0), (0.18, 0.0), (0.18, 0.30), (0.10, 0.42), (0.12, 0.98)], mat=RIM, segs=40, bev=0.012)
        cut(rim, join([B("t", (0.36, 1.2, 0.36), 0.17, 0.70 * math.cos(math.radians(a)), x=0.70 * math.sin(math.radians(a))) for a in range(0, 360, 60)])); obs.append(rim)
        for a in range(30, 390, 45): obs.append(L("WheelNut", [(0.24, 0.07), (0.36, 0.07)], x=0.52 * math.sin(math.radians(a)), Z=0.52 * math.cos(math.radians(a)), mat=UN, segs=6, bev=0.0))
        if wreck:
            for k in range(3):
                q = [Vector((u((1.20 + 0.05 * k + 0.05 * math.sin(a * 3 + k * 2)) * math.sin(a)), n.Y(-0.28 + 0.28 * k + 0.05 * math.sin(a * 5)), n.Zc((1.20 + 0.05 * k) * math.cos(a)))) for a in [math.pi * 2 * j / 24 for j in range(24)]]
                obs.append(n.E.sweep(G, "WheelWire", n.c, q, u(0.035), mat=UN, cyclic=True, res=2, bres=1))
        else:
            ty = RV("WheelTyre", [(-0.50, 1.18), (-0.62, 1.40), (-0.64, 1.72), (-0.56, 1.94), (-0.46, 2.0), (0.46, 2.0), (0.56, 1.94), (0.64, 1.72), (0.62, 1.40), (0.50, 1.18)], mat=TY, segs=56, bev=0.02); obs.append(ty)
            for k in range(26):
                a = 360 / 26 * k; rad = math.radians(a)
                for sd in (1, -1):
                    b = B("WheelTread", (0.26, 0.50, 0.12), sd * 0.31, 2.02, mat=TY, bev=0.018)
                    b.data.transform(Matrix.Translation(b.location)); b.location = (0, 0, 0); b.data.transform(Matrix.Rotation(rad + (0.06 if sd > 0 else -0.06) * 2, 4, 'Y')); obs.append(b)
        T = Matrix.Translation((u(x), n.Y(X), n.Zc(2.02 if not wreck else 1.28))) @ Matrix.Rotation(math.radians(-90 if s > 0 else 90), 4, 'Z')
        for o in obs:
            o.data.transform(Matrix.Translation(o.location)); o.location = (0, 0, 0); o.data.transform(T)
    k = 0
    for X in AX:
        for x in (3.95, -3.95):
            if not (wreck and k == 2): wheel(X, x, k)
            k += 1
    if not wreck: # spare, upright behind the cab
        wheel(0.35, 2.4, 9)

    # ---- cab: hollow, two doors, split windscreen
    prof = [(6.35, 3.5, 0.1), (6.35, 6.95, 0.15), (5.35, 9.95, 0.45), (1.75, 10.15, 0.55), (1.35, 3.5, 0.1)]
    cab = S("CabShell", prof, 8.3, mat=OL, bev=0.10, n=8)
    cut(cab, S("t", [(6.0, 3.9), (6.0, 6.9), (5.10, 9.65, 0.3), (1.95, 9.85, 0.4), (1.65, 3.9)], 7.9))
    for s in (1, -1): cut(cab, n.F("t", [(s * 0.22, 7.35, 0.1), (s * 3.65, 7.35, 0.25), (s * 3.45, 9.45, 0.3), (s * 0.22, 9.45, 0.1)], 4.6, 7.4))
    win = S("t", [(5.30, 7.05, 0.15), (4.75, 9.45, 0.25), (2.55, 9.45, 0.25), (2.45, 7.05, 0.15)], 12.0); cut(cab, win)
    cut(cab, B("t", (3.6, 2.0, 1.5), 1.6, 8.5))
    for s in (1, -1): # door gap
        cut(cab, S("t", [(5.62, 3.95), (5.62, 7.0), (4.98, 9.62), (2.28, 9.62), (2.20, 3.95), (2.12, 3.95), (2.20, 9.72), (5.06, 9.72), (5.72, 7.0), (5.72, 3.95)], 0.7, x=s * 4.15))
        PIN("CabHandle", 0.07, 0.10, 2.75, 6.55, x=s * 4.20, mat=UN, segs=12); S("CabHandleBar", [(2.65, 6.50), (3.45, 6.50), (3.45, 6.62), (2.65, 6.62)], 0.09, x=s * 4.27, mat=UN, bev=0.02)
        for Z in (4.6, 6.6): L("CabHinge", [(5.50, 0.09), (5.95, 0.09)], x=s * 4.20, Z=Z, mat=OL, segs=12)
        n.E.sweep(G, "CabMirror", n.c, [P3(6.0, 7.4, s * 4.1), P3(6.5, 8.0, s * 4.9), P3(6.5, 8.6, s * 5.0)], u(0.06), mat=UN, res=6, bres=2)
        if not (wreck and s < 0): S("CabMirrorHead", [(6.42, 8.4, 0.05), (6.58, 8.4, 0.05), (6.58, 9.5, 0.05), (6.42, 9.5, 0.05)], 0.75, x=s * 5.05, mat=UN, bev=0.03)
        S("CabStep", [(2.4, 2.75), (5.5, 2.75), (5.5, 2.90), (2.4, 2.90)], 1.1, x=s * 3.75, mat=UN, bev=0.02)
    if wreck: # driver's door hanging open
        d = S("CabDoor", [(5.55, 4.0), (5.55, 7.0), (4.95, 9.55), (2.35, 9.55), (2.28, 4.0)], 0.22, x=4.05, mat=OL, bev=0.04); cut(d, S("t", [(5.18, 7.15), (4.70, 9.25), (2.70, 9.25), (2.65, 7.15)], 1.0, x=4.05))
        d.data.transform(Matrix.Translation(d.location)); d.location = (0, 0, 0); pv = Vector((u(4.1), n.Y(5.55), 0)); d.data.transform(Matrix.Translation(pv) @ Matrix.Rotation(math.radians(-68), 4, 'Z') @ Matrix.Rotation(math.radians(5), 4, 'X') @ Matrix.Translation(-pv))
    # inside: dash, wheel, bench
    B("InDash", (7.6, 0.8, 1.0), 5.75, 6.55, mat=UN, bev=0.06); B("InFloor", (7.6, 4.2, 0.12), 3.8, 3.95, mat=UN)
    if wreck: # seat frame springs
        for i in range(7): L("InSpring", [(2.2, 0.10), (3.6, 0.10)], x=-3.0 + i * 1.0, Z=5.0, mat=UN, segs=8, bev=0.0)
        B("InSeatBar", (7.0, 0.12, 0.12), 2.2, 5.0, mat=UN); B("InSeatBar", (7.0, 0.12, 0.12), 3.6, 5.0, mat=UN)
    else:
        S("InSeat", [(2.0, 4.6, 0.1), (4.0, 4.6, 0.2), (4.0, 5.35, 0.25), (2.65, 5.35, 0.1), (2.25, 7.6, 0.2), (1.85, 7.6, 0.2)], 7.2, mat="tk_canvas", bev=0.08)
    whl = [P3(4.75 + 0.28 * math.cos(t), 6.95 + 0.80 * math.sin(t) * 0.9, 1.9 + 0.95 * math.cos(t)) for t in [math.pi * 2 * i / 20 for i in range(20)]]
    n.E.sweep(G, "InWheel", n.c, whl, u(0.075), mat=UN, cyclic=True, res=3, bres=2); n.E.sweep(G, "InColumn", n.c, [P3(4.75, 6.95, 1.9), P3(5.8, 5.6, 1.9)], u(0.08), mat=UN, res=3, bres=2)

    # ---- bonnet, wings, grille, bumper, lamps
    bon = S("NoseBonnet", [(6.2, 4.0), (12.55, 4.0), (12.75, 6.2, 0.35), (12.3, 6.75, 0.4), (6.2, 7.25, 0.1)], 5.0, mat=OL, bev=0.16, n=8)
    cut(bon, S("t", [(6.0, 3.0), (12.25, 3.0), (12.35, 6.1, 0.2), (11.9, 6.45, 0.2), (6.0, 6.95)], 4.6))
    cut(bon, join([n.F("t", [(x0 - 0.15, 4.35, 0.05), (x0 + 0.15, 4.35, 0.05), (x0 + 0.15, 6.05, 0.05), (x0 - 0.15, 6.05, 0.05)], 12.0, 13.4) for x0 in [-1.95 + 0.43 * i for i in range(10)]]))
    for s in (1, -1): cut(bon, join([S("t", [(7.2 + i * 0.55, 4.9), (7.45 + i * 0.55, 4.9), (7.45 + i * 0.55, 6.1), (7.2 + i * 0.55, 6.1)], 0.6, x=s * 2.5) for i in range(6)]))
    B("NoseRadiator", (4.4, 0.35, 2.4), 11.75, 5.1, mat=UN)
    L("NoseEngine", [(7.4, 0.8), (7.6, 1.15), (11.0, 1.15), (11.2, 0.8)], Z=4.5, mat="tk_rust", segs=20)
    for s in (1, -1):
        w = S("NoseWing", [(6.3, 3.6), (6.3, 4.9, 0.2), (7.4, 5.35, 0.7), (11.6, 5.35, 0.8), (13.0, 4.6, 0.4), (13.0, 3.9)], 2.35, x=s * 3.62, mat=OL, bev=0.10, n=8)
        cut(w, PIN("t", 2.45, 3.4, 9.7, 2.5, x=s * 3.62, segs=48)); cut(w, S("t", [(6.0, 3.0), (6.0, 4.62), (7.5, 5.10, 0.6), (11.5, 5.10, 0.7), (12.8, 4.4, 0.3), (12.8, 3.0)], 2.05, x=s * 3.55))
        L("NoseLamp", [(12.45, 0.28), (12.6, 0.52), (13.05, 0.62), (13.25, 0.62), (13.25, 0.54), (13.1, 0.40), (12.95, 0.0)], x=s * 3.55, Z=5.25, mat=OL, segs=32)
        if not wreck: L("GlassLamp", [(13.12, 0.0), (13.16, 0.35), (13.10, 0.53), (13.05, 0.53)], x=s * 3.55, Z=5.25, mat="jp_white", segs=28)
        n.E.sweep(G, "NoseGuard", n.c, [P3(12.6, 4.6, s * 2.9), P3(13.55, 4.7, s * 2.95), P3(13.55, 5.9, s * 2.95), P3(12.8, 6.0, s * 2.9)], u(0.055), mat=UN, res=4, bres=2)
        for X in (13.7,): PIN("NoseHook", 0.32, 0.18, X, 3.15, x=s * 1.9, mat=UN, segs=16)
    S("NoseBumper", [(13.15, 2.7, 0.1), (13.6, 2.7, 0.15), (13.6, 3.7, 0.15), (13.15, 3.7, 0.1)], 9.0, mat=UN, bev=0.05)

    # ---- fuel tank, battery box, air tanks under the bed
    L("FrameTank", [(-1.4, 0.2), (-1.35, 0.92), (1.55, 0.92), (1.6, 0.2)], x=3.35, Z=2.75, mat=OL, segs=36); B("FrameBox", (1.7, 2.6, 1.5), 0.1, 2.75, x=-3.3, mat=OL, bev=0.05)

    # ---- bed: steel floor, slatted boards, tailgate, bows and canvas
    F0, F1, FZ = -14.2, -0.6, 4.35
    B("BedFloor", (8.8, F1 - F0, 0.30), (F0 + F1) / 2, FZ, mat=OL, bev=0.03)
    for i in range(7): B("BedRib", (8.6, 0.28, 0.42), F0 + 0.8 + i * 2.0, FZ - 0.34, mat=UN, bev=0.02)
    miss = {(1, 2), (-1, 0), (-1, 1)} if wreck else set()
    for s in (1, -1):
        for j, Z in enumerate((5.05, 6.05, 7.05)):
            if (s, j) not in miss: S("BedBoard", [(F0, Z - 0.42, 0.05), (F1, Z - 0.42, 0.05), (F1, Z + 0.42, 0.05), (F0, Z + 0.42, 0.05)], 0.17, x=s * 4.32, mat=WD, bev=0.02)
        for i in range(6): S("BedPost", [(F0 + 0.15 + i * 2.62, FZ), (F0 + 0.45 + i * 2.62, FZ), (F0 + 0.45 + i * 2.62, 7.7), (F0 + 0.15 + i * 2.62, 7.7)], 0.14, x=s * 4.47, mat=OL, bev=0.015)
    n.F("BedHead", [(-4.3, FZ), (4.3, FZ), (4.3, 7.8, 0.2), (-4.3, 7.8, 0.2)], F1 - 0.02, F1 + 0.14, mat=OL, bev=0.03)
    if not wreck: n.F("BedGate", [(-4.3, FZ + 0.1), (4.3, FZ + 0.1), (4.3, 7.3, 0.1), (-4.3, 7.3, 0.1)], F0 - 0.16, F0, mat=OL, bev=0.03)
    def bow(X, z, dx=0.0, w=4.2): return [P3(X, 7.2, w), P3(X + dx * 0.4, z - 1.2, w), P3(X + dx * 0.8, z - 0.25, w - 0.95), P3(X + dx, z, 0.0), P3(X + dx * 0.8, z - 0.25, -w + 0.95), P3(X + dx * 0.4, z - 1.2, -w), P3(X, 7.2, -w)]
    for i in range(5):
        X = F0 + 0.35 + i * 3.23
        if wreck and i == 1: continue
        n.E.sweep(G, "BowPipe", n.c, bow(X, 11.36 if not wreck else 11.6 - rnd.uniform(0.2, 1.8), 0.0 if not wreck else rnd.uniform(-1.9, 1.9), 4.2 if wreck else 4.02), u(0.09), mat=UN, res=6, bres=2)
    if not wreck:
        rings = []
        for i in range(41):
            X = F0 - 0.05 + (F1 - F0 + 0.25) * i / 40; sag = 0.20 * abs(math.sin(math.pi * i / 10)); z = 11.78 - sag; w = 4.42 - 0.10 * abs(math.sin(math.pi * i / 10))
            top = [(-w, 6.0), (-w - 0.02, 8.0), (-w, z - 1.45), (-w + 0.35, z - 0.65), (-w + 1.15, z - 0.16), (-1.6, z), (0, z + 0.03), (1.6, z), (w - 1.15, z - 0.16), (w - 0.35, z - 0.65), (w, z - 1.45), (w + 0.02, 8.0), (w, 6.0)]
            inner = [(x_ * 0.985, zz - (0.07 if abs(x_) < 3 else 0.0)) for x_, zz in top][::-1]
            rings.append([(u(x_), n.Y(X), n.Zc(zz)) for x_, zz in top + inner])
        n.loft_rings("CoverCanvas", n.c, rings, mat=CV, bev=0.0)
        n.F("CoverFront", [(-4.3, 7.7), (4.3, 7.7), (4.3, 10.3, 0.3), (3.3, 11.45, 0.5), (-3.3, 11.45, 0.5), (-4.3, 10.3, 0.3)], F1 + 0.10, F1 + 0.18, mat=CV, bev=0.0)
        for s in (1, -1):
            for i in range(9): n.E.sweep(G, "CoverRope", n.c, [P3(F0 + 0.7 + i * 1.58, 6.35, s * 4.50), P3(F0 + 1.05 + i * 1.58, 5.45, s * 4.56), P3(F0 + 1.45 + i * 1.58, 6.35, s * 4.50)], u(0.03), mat="tk_wood", res=4, bres=1)
        # star and number on the doors
        for s in (1, -1):
            pts = [(3.75 + (0.80 if k % 2 == 0 else 0.31) * math.sin(math.pi * k / 5), 5.45 + (0.80 if k % 2 == 0 else 0.31) * math.cos(math.pi * k / 5)) for k in range(10)]
            S("TxtStar", pts, 0.02, x=s * 4.17, mat="tk_star", bev=0.0); jp3.mark(n, "TxtNo", "417", 3.75, 4.35, s * 4.17, 0.75)
        n.F("GlassFrontL", [(0.18, 7.3), (3.6, 7.3), (3.4, 9.5), (0.18, 9.5)], 5.55, 5.60, mat="glass_dark", bev=0.0)
        n.F("GlassFrontR", [(-3.6, 7.3), (-0.18, 7.3), (-0.18, 9.5), (-3.4, 9.5)], 5.55, 5.60, mat="glass_dark", bev=0.0)
        for o in list(n.c.objects):
            if o.name.startswith("GlassFront"): # follows the slope of the windscreen
                for v in o.data.vertices: v.co.y += (v.co.z + o.location.z - n.Zc(8.4)) * 0.333
        for s in (1, -1): S("GlassSide", [(5.30, 7.05), (4.75, 9.45), (2.55, 9.45), (2.45, 7.05)], 0.05, x=s * 4.02, mat="glass_dark", bev=0.0)
    n.marker("Handle", n.c, (0, 0, 0)); n.marker("End", n.c, (0, u(3.0), 0), 0.04)
    gs = {"Frame": "Frame", "Wheels": "Wheel", "Cab": ["Cab", "In"], "Nose": "Nose", "Bed": "Bed", "Bows": "Bow"}
    if not wreck: gs.update({"Canvas": "Cover", "Glass": "Glass", "Text": "Txt"})
    return jp3.finish(n, gs, cname + ".fbx", finish, bake, size, sub)
