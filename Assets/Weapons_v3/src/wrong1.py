# wrong1 - props for the first run of the Highway (Dec 24 2026): a grave stone, a wooden grave stake, the mound and the open grave,
# a phone box with the green public phone, a red paper umbrella, a stack of newspapers. Inches, real sizes, one atlas.
import jp3, math, random
CNAME = "Wrong1"


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    n = jp3.start(G, CNAME, GX=0.0, GZ=0.0)
    S, L, RV, VL, B, PIN, cut, join = n.S, n.L, n.RV, n.VL, n.B, n.PIN, n.cut, n.join
    P3, u = n.P3, n.u
    K = G["KINDS"]; rnd = random.Random(44)
    K["w_stone"] = dict(base=(0.155, 0.155, 0.150), wear=(0.27, 0.27, 0.255), metal=0, rough=0.80, edge=0.8, patch=1.3, mottle=1.0, stipple=0.5)
    K["w_stoned"] = dict(base=(0.095, 0.100, 0.088), wear=(0.20, 0.205, 0.18), metal=0, rough=0.88, edge=0.8, patch=1.6, mottle=1.0, stipple=0.5)
    K["w_dirt"] = dict(base=(0.060, 0.040, 0.026), wear=(0.13, 0.095, 0.065), metal=0, rough=0.96, edge=0.6, patch=1.4, mottle=1.0, stipple=1.0)
    K["w_stake"] = dict(base=(0.25, 0.21, 0.165), wear=(0.38, 0.34, 0.28), metal=0, rough=0.84, grain=1.0, edge=0.8, mottle=0.6, patch=0.9)
    K["w_ink"] = dict(base=(0.020, 0.019, 0.019), wear=(0.12, 0.11, 0.10), metal=0, rough=0.85, patch=0.8)
    K["w_phone"] = dict(base=(0.085, 0.235, 0.120), wear=(0.26, 0.33, 0.26), metal=0, rough=0.42, edge=0.7, scratch=0.4, patch=0.5, mottle=0.3)
    K["w_frame"] = dict(base=(0.33, 0.33, 0.315), wear=(0.17, 0.155, 0.14), metal=1, rough=0.50, edge=0.8, scratch=0.5, patch=1.2, mottle=0.6)
    K["w_sign"] = dict(base=(0.045, 0.150, 0.075), wear=(0.24, 0.26, 0.22), metal=0, rough=0.55, edge=0.8, patch=0.8)
    K["w_wagasa"] = dict(base=(0.225, 0.016, 0.013), wear=(0.34, 0.11, 0.08), metal=0, rough=0.52, edge=0.5, patch=0.9, mottle=0.5)
    K["w_wagasaw"] = dict(base=(0.46, 0.40, 0.31), wear=(0.32, 0.26, 0.19), metal=0, rough=0.58, edge=0.5, patch=0.9, mottle=0.5)
    K["w_bamboo"] = dict(base=(0.225, 0.145, 0.055), wear=(0.38, 0.28, 0.14), metal=0, rough=0.48, grain=0.7, edge=0.6, mottle=0.5)
    K["w_news"] = dict(base=(0.42, 0.40, 0.355), wear=(0.30, 0.27, 0.22), metal=0, rough=0.94, edge=0.8, patch=0.8, mottle=0.4)
    K["w_glass"] = dict(base=(0.16, 0.20, 0.19), wear=(0.30, 0.33, 0.31), metal=0, rough=0.16, edge=0.2, scratch=0.4, patch=0.9)

    # ---- grave stone: three steps, the shaft with a rounded top, two vases, the incense stone, moss side
    X0 = 0.0
    for lx, wy, z0, z1, m, b in ((40, 34, 0, 7, "w_stoned", 0.5), (29, 27, 7, 15, "w_stone", 0.45), (20, 19, 15, 25, "w_stone", 0.45)): B("GraveStep", (wy, lx, z1 - z0), X0, (z0 + z1) / 2, mat=m, bev=b)
    VL("GraveLotus", [(24.8, 7.6), (25.6, 8.0), (26.4, 7.2)], X0, mat="w_stone", segs=40)
    S("GraveShaft", [(X0 - 6, 26, 0.3), (X0 + 6, 26, 0.3), (X0 + 6, 52.6, 1.6), (X0, 54.6, 6.0), (X0 - 6, 52.6, 1.6)], 12, mat="w_stone", bev=0.35)
    cut(n.c.objects["GraveShaft"], B("t", (0.9, 8.6, 23.0), X0, 39.0, x=6.2))
    B("GravePanel", (0.3, 8.6, 23.0), X0, 39.0, x=5.62, mat="w_stoned", bev=0.05)
    for s in (1, -1):
        VL("GraveVase", [(15.0, 1.9), (15.4, 2.3), (18.6, 1.7), (21.6, 2.2), (22.0, 1.9), (21.9, 1.2), (19.0, 1.1)], X0 + s * 8.2, x=11.0, mat="w_stone", segs=30)
        for k in range(4): n.E.sweep(G, "GraveTwig", n.c, [P3(X0 + s * 8.2, 19.5, 11.0), P3(X0 + s * 8.2 + rnd.uniform(-1, 1), 25, 11 + rnd.uniform(-0.6, 0.8)), P3(X0 + s * 8.2 + rnd.uniform(-2.6, 2.6), 30 + rnd.uniform(-2, 3), 11 + rnd.uniform(-1.8, 2.2))], u(0.13), mat="w_stake", res=6, bres=3)
    B("GraveIncense", (5.4, 7.6, 4.2), X0, 17.1, x=11.4, mat="w_stone", bev=0.35); cut(n.c.objects["GraveIncense"], B("t", (3.8, 5.8, 3.0), X0, 18.9, x=11.4))
    # ---- wooden stake with the cut head
    X0 = 60.0
    S("StakeBoard", [(X0 - 2.2, 0.0), (X0 + 2.2, 0.0), (X0 + 2.2, 60.0), (X0 + 1.2, 60.8), (X0 + 2.2, 61.8), (X0 + 2.0, 64.6, 0.6), (X0 + 1.1, 65.4), (X0 + 2.0, 66.6), (X0 + 1.5, 68.4, 0.5), (X0 + 0.8, 69.0), (X0 + 1.2, 70.2), (X0, 73.0, 0.4), (X0 - 1.2, 70.2), (X0 - 0.8, 69.0), (X0 - 1.5, 68.4, 0.5), (X0 - 2.0, 66.6), (X0 - 1.1, 65.4), (X0 - 2.0, 64.6, 0.6), (X0 - 2.2, 61.8), (X0 - 1.2, 60.8), (X0 - 2.2, 60.0)], 0.62, mat="w_stake", bev=0.05)
    for i, ch in enumerate("帰命無量往来不到"): jp3.mark(n, "StakeTxt", ch, X0, 56.0 - i * 5.0, 0.325, 3.5, mat="w_ink")
    # ---- a filled grave, and one that is still open
    def heap(name, X0, lx, wy, h, seed, hole=False):
        import bpy, bmesh
        rr = random.Random(seed); ph = [rr.uniform(0, 6.28) for _ in range(8)]
        nx, ny = 56, 34; vs, fs = [], []
        for i in range(nx + 1):
            for j in range(ny + 1):
                a, b = i / nx * 2 - 1, j / ny * 2 - 1; r = (abs(a) ** 3 + abs(b) ** 3) ** (1 / 3)
                nz = 0.5 * math.sin(a * 9 + ph[0] + b * 4) + 0.4 * math.sin(b * 11 + ph[1] - a * 5) + 0.35 * math.sin(a * 23 + ph[2]) * math.sin(b * 19 + ph[3]) + 0.25 * math.sin(a * 41 + b * 37 + ph[4])
                if hole: z = h * max(0, 1 - ((r - 0.80) / 0.20) ** 2) + nz * 1.0 * (1 if r > 0.62 else 0.3) if r > 0.60 else -20.0 * min(1, (0.60 - r) / 0.05) + nz * 0.4
                else: z = h * max(0, 1 - r ** 2.4) ** 0.75 + nz * 1.3 * min(1, (1 - min(r, 1)) * 5)
                if r > 0.97: z = -1.2
                vs.append(P3(X0 + a * lx / 2 * (1 + 0.03 * nz), z, b * wy / 2 * (1 + 0.03 * nz)))
        for i in range(nx):
            for j in range(ny): a = i * (ny + 1) + j; fs.append((a, a + 1, a + ny + 2, a + ny + 1))
        me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if sum(f.normal.z for f in bm.faces) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
        bm.to_mesh(me); bm.free()
        for p in me.polygons: p.use_smooth = True
        o = bpy.data.objects.new(name, me); n.c.objects.link(o); o["bev"] = 0.0; me.materials.append(n.M("w_dirt")); return o
    heap("MoundSoil", 130.0, 78, 34, 11, 3)
    for i in range(16): B("MoundStone", (rnd.uniform(1.4, 3.6), rnd.uniform(1.4, 3.6), rnd.uniform(1.2, 2.4)), 130 + rnd.uniform(-34, 34), 3.0 + rnd.uniform(-1, 1.5), x=rnd.uniform(-13, 13), mat="w_stoned", bev=0.45)
    heap("PitSoil", 230.0, 112, 66, 9, 5, hole=True)
    # ---- phone box
    X0 = 330.0; W, H = 34.0, 88.0
    B("PhoneBase", (W + 1.5, W + 1.5, 4.0), X0, 2.0, mat="w_stoned", bev=0.3); B("PhoneFloor", (W - 2, W - 2, 0.6), X0, 4.2, mat="jp_raw", bev=0.05)
    for sx in (1, -1):
        for sX in (1, -1): B("PhonePost", (2.2, 2.2, H - 8), X0 + sX * (W / 2 - 1.1), 4 + (H - 8) / 2, x=sx * (W / 2 - 1.1), mat="w_frame", bev=0.25)
        for z in (5.6, 27.0, 78.5):
            B("PhoneRail", (1.6, W - 4.4, 2.2), X0, z, x=sx * (W / 2 - 1.1), mat="w_frame", bev=0.15); B("PhoneRail", (W - 4.4, 1.6, 2.2), X0 + sx * (W / 2 - 1.1), z, mat="w_frame", bev=0.15)
        B("PhoneGlassPane", (0.25, W - 4.4, 71), X0, 42.0, x=sx * (W / 2 - 1.1), mat="w_glass", bev=0.0)
    B("PhoneGlassPane", (W - 4.4, 0.25, 71), X0 - (W / 2 - 1.1), 42.0, mat="w_glass", bev=0.0)
    B("PhoneRoof", (W + 3.0, W + 3.0, 5.6), X0, H - 5.2, mat="w_frame", bev=0.9); B("PhoneCap", (W + 0.5, W + 0.5, 1.6), X0, H - 1.8, mat="jp_raw", bev=0.6)
    for s in (1, -1):
        B("PhoneBand", (0.2, W - 1, 4.0), X0, H - 5.2, x=s * (W / 2 + 1.52), mat="w_sign", bev=0.03); jp3.mark(n, "PhoneTxt", "公衆電話 TELEPHONE", X0, H - 5.2, s * (W / 2 + 1.64), 2.5)
    # the open door, folded in, and its handle
    B("PhoneDoor", (1.4, W / 2 - 2, 70), X0 + W / 2 - 1.1 - (W / 4 - 1), 41.5, x=-(W / 2 - 3.4), mat="w_frame", bev=0.2); cut(n.c.objects["PhoneDoor"], join([B("t", (4, W / 2 - 6, 26), X0 + W / 2 - 1.1 - (W / 4 - 1), z, x=-(W / 2 - 3.4)) for z in (24, 58)]))
    PIN("PhoneHandle", 0.5, 3.0, X0 + 5, 41, x=-(W / 2 - 5.2), mat="jp_bright", segs=20)
    # shelf and the green phone
    PX = X0 - W / 2 + 7.5
    B("PhoneShelf", (W - 5, 11, 1.0), PX - 0.8, 38.0, mat="w_frame", bev=0.12); B("PhoneBook", (8.5, 6.5, 2.0), PX, 39.6, x=-8.6, mat="w_news", bev=0.15); B("PhoneBookCover", (8.7, 6.7, 0.12), PX, 40.7, x=-8.6, mat="jp_yellow", bev=0.02)
    S("PhoneSet", [(PX - 4.4, 38.5, 0.5), (PX + 4.8, 38.5, 0.8), (PX + 3.6, 47.0, 0.8), (PX + 2.4, 54.0, 1.0), (PX - 4.4, 54.0, 0.6)], 14.0, x=2.6, mat="w_phone", bev=0.28)
    fx = lambda z: PX + 4.8 - (z - 38.5) * 0.152
    for r in range(4):
        for c_ in range(3): B("PhoneKey", (1.15, 0.5, 1.0), fx(46.2 - r * 1.5) + 0.10, 46.2 - r * 1.5, x=1.4 + (c_ - 1) * 1.7, mat="jp_white", bev=0.10); jp3
    B("PhoneScreen", (5.6, 0.35, 1.7), fx(49.3) + 0.12, 49.3, x=1.6, mat="w_ink", bev=0.05); B("PhoneCard", (3.6, 0.5, 0.7), fx(51.6) + 0.12, 51.6, x=5.8, mat="jp_steel", bev=0.05); B("PhoneCoin", (1.4, 0.5, 0.45), fx(51.8) + 0.12, 51.8, x=0.6, mat="jp_steel", bev=0.04)
    B("PhoneReturn", (2.6, 0.5, 2.2), fx(40.6) + 0.10, 40.6, x=6.4, mat="jp_steel", bev=0.08); B("PhoneRed", (1.8, 0.45, 1.8), fx(44.0) + 0.12, 44.0, x=6.6, mat="jp_red", bev=0.12)
    hz = 53.0                                                    # the handset hangs off the hook: somebody dropped it
    S("PhoneCradle", [(PX - 1.0, 45.0, 0.2), (PX + 4.0, 45.0, 0.3), (PX + 3.2, 52.0, 0.3), (PX - 1.0, 52.0, 0.2)], 1.6, x=-3.0, mat="w_phone", bev=0.15)
    cord = [P3(PX + 3.0 + 0.45 * math.sin(i * 1.05), 41.0 - 17.0 * math.sin(i / 120 * math.pi / 2) , -5.2 + 0.45 * math.cos(i * 1.05) - 1.2 * i / 120) for i in range(121)]
    n.E.sweep(G, "PhoneCord", n.c, cord, u(0.15), mat="jp_steel", res=2, bres=3, kind="POLY")
    S("PhoneHandsetBar", [(PX + 1.9, 15.6, 0.5), (PX + 3.4, 15.6, 0.7), (PX + 3.4, 23.0, 0.7), (PX + 1.9, 23.0, 0.5)], 1.7, x=-6.5, mat="w_phone", bev=0.35, n=6)
    for z in (15.9, 22.7): L("PhoneHandsetCup", [(PX + 1.2, 1.05), (PX + 1.4, 1.25), (PX + 3.2, 1.20), (PX + 3.5, 0.8)], x=-6.5, Z=z, mat="w_phone", segs=30)
    # ---- red paper umbrella, open, standing on its rim (turned in the game)
    X0 = 420.0; R, H0 = 23.0, 11.0; ribs = 40
    can = VL("UmbCanopy", [(H0 * (1 - (i / 12) ** 1.25) + 26.0, max(0.15, R * i / 12)) for i in range(12, -1, -1)] , X0, mat="w_wagasa", segs=ribs * 2, bev=0.0)
    for v in can.data.vertices:                                  # paper sinks between the ribs
        a = math.atan2(v.co.y - n.Y(X0), v.co.x); q = math.hypot(v.co.y - n.Y(X0), v.co.x) / u(R); v.co.z -= u(0.45) * q * (0.5 - 0.5 * math.cos(a * ribs))
    VL("UmbRing", [(H0 * (1 - (q) ** 1.25) + 26.10, R * q) for q in (0.80, 0.77, 0.74, 0.71, 0.68)], X0, mat="w_wagasaw", segs=ribs * 2, bev=0.0)
    for i in range(ribs):
        t = 2 * math.pi * i / ribs; ct, st = math.cos(t), math.sin(t)
        n.E.sweep(G, "UmbRib", n.c, [P3(X0 + ct * R * q, H0 * (1 - q ** 1.25) + 25.82, st * R * q) for q in (0.02, 0.35, 0.7, 1.015)], u(0.14), mat="w_bamboo", res=4, bres=2)
        if i % 2 == 0: n.E.sweep(G, "UmbStretch", n.c, [P3(X0 + ct * 0.7, 22.0, st * 0.7), P3(X0 + ct * R * 0.52, H0 * (1 - 0.52 ** 1.25) + 25.6, st * R * 0.52)], u(0.10), mat="w_bamboo", res=2, bres=2)
    VL("UmbPole", [(0.0, 0.42), (0.1, 0.50), (6.0, 0.50), (6.1, 0.38), (38.2, 0.36), (38.4, 0.7), (39.6, 0.55), (39.9, 0.1)], X0, mat="w_ink", segs=24); VL("UmbHub", [(21.0, 0.55), (21.2, 0.95), (22.6, 0.95), (22.8, 0.55)], X0, mat="w_bamboo", segs=24); VL("UmbCrown", [(36.6, 1.7), (37.4, 1.3), (38.2, 0.8)], X0, mat="w_ink", segs=28)
    # ---- tomorrow's paper: a tied stack, the top one readable
    X0 = 480.0
    for i in range(9): B("NewsSheet", (15.5 + rnd.uniform(-0.3, 0.3), 10.8 + rnd.uniform(-0.25, 0.25), 0.62), X0 + rnd.uniform(-0.25, 0.25), 0.35 + i * 0.66, x=rnd.uniform(-0.25, 0.25), mat="w_news", bev=0.12)
    n.E.sweep(G, "NewsCord", n.c, [P3(X0 + 0.0, z, x) for x, z in ((-8.0, 0.2), (-8.05, 6.0), (-7.6, 6.35), (0, 6.42), (7.6, 6.35), (8.05, 6.0), (8.0, 0.2))], u(0.10), mat="w_bamboo", res=3, bres=3, kind="POLY")
    n.E.sweep(G, "NewsCord", n.c, [P3(X0 + X, z, 0.4) for X, z in ((-5.6, 0.2), (-5.65, 6.0), (-5.2, 6.35), (0, 6.44), (5.2, 6.35), (5.65, 6.0), (5.6, 0.2))], u(0.10), mat="w_bamboo", res=3, bres=3, kind="POLY")
    n.marker("Handle", n.c, (0, 0, 0)); n.marker("End", n.c, (0, u(40.0), 0), 0.04)
    gs = {k: k for k in ("Grave", "Stake", "Mound", "Pit", "PhoneGlass", "Phone", "Umb", "News")}
    return jp3.finish(n, gs, "Wrong1.fbx", finish, bake, size, sub)
