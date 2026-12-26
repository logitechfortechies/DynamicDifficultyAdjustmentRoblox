# loot4 - the four things that looked plain (Dec 24 2026): the sealed jar of Kegare, the tainted specimen, the salve tin, a bundle
# of green herb, and the 40 mm round for the GP-34. Same atlas idea as loot3: one group per item in a row along X, inches, real sizes.
import jp3, math, random
CNAME = "Loot4"


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    n = jp3.start(G, CNAME, GX=0.0, GZ=0.0)
    S, L, RV, VL, B, PIN, cut, join = n.S, n.L, n.RV, n.VL, n.B, n.PIN, n.cut, n.join
    P3, u = n.P3, n.u
    K = G["KINDS"]; rnd = random.Random(121)
    K["k4_glass"] = dict(base=(0.050, 0.066, 0.050), wear=(0.16, 0.19, 0.16), metal=0, rough=0.13, edge=0.3, scratch=0.35, patch=0.5, mottle=0.25)
    K["k4_ichor"] = dict(base=(0.0055, 0.0035, 0.0045), wear=(0.020, 0.010, 0.012), metal=0, rough=0.10, edge=0.1, mottle=0.5)
    K["k4_meat"] = dict(base=(0.040, 0.012, 0.012), wear=(0.10, 0.040, 0.034), metal=0, rough=0.26, edge=0.5, mottle=1.0, patch=0.8)
    K["k4_paper"] = dict(base=(0.50, 0.42, 0.28), wear=(0.25, 0.19, 0.12), metal=0, rough=0.90, edge=0.9, patch=1.2, mottle=0.6)
    K["k4_red"] = dict(base=(0.22, 0.014, 0.010), wear=(0.30, 0.09, 0.06), metal=0, rough=0.80, edge=0.3, patch=0.5)
    K["k4_ink"] = dict(base=(0.016, 0.014, 0.014), wear=(0.10, 0.09, 0.08), metal=0, rough=0.85)
    K["k4_rope"] = dict(base=(0.235, 0.165, 0.085), wear=(0.40, 0.31, 0.19), metal=0, rough=0.92, grain=0.8, edge=0.8, mottle=0.5)
    K["k4_cork"] = dict(base=(0.215, 0.125, 0.062), wear=(0.36, 0.24, 0.14), metal=0, rough=0.88, edge=0.7, mottle=1.0, patch=1.0, stipple=0.8)
    K["k4_wax"] = dict(base=(0.095, 0.011, 0.009), wear=(0.26, 0.07, 0.05), metal=0, rough=0.34, edge=0.6, mottle=0.4)
    K["k4_leaf"] = dict(base=(0.050, 0.125, 0.034), wear=(0.17, 0.25, 0.115), metal=0, rough=0.66, edge=0.9, mottle=0.8, patch=0.8)
    K["k4_leafd"] = dict(base=(0.030, 0.078, 0.026), wear=(0.12, 0.17, 0.08), metal=0, rough=0.70, edge=0.7, mottle=0.8, patch=0.8)
    K["k4_stem"] = dict(base=(0.110, 0.105, 0.040), wear=(0.24, 0.20, 0.10), metal=0, rough=0.74, edge=0.7, mottle=0.6)
    K["k4_tin"] = dict(base=(0.30, 0.29, 0.26), wear=(0.52, 0.51, 0.48), metal=1, rough=0.42, scratch=0.8, patch=1.1, mottle=0.6)
    K["k4_paste"] = dict(base=(0.026, 0.032, 0.014), wear=(0.075, 0.085, 0.035), metal=0, rough=0.30, edge=0.4, mottle=0.8)
    K["k4_od"] = dict(base=(0.060, 0.068, 0.036), wear=(0.26, 0.26, 0.20), metal=0, rough=0.55, edge=0.9, scratch=0.5, patch=0.5)

    def wrap(o, X0, s, r):                                       # print follows a round wall
        for v in o.data.vertices:
            t = (v.co.y - n.Y(X0)) / u(r); v.co.x = s * u(r) * math.cos(t); v.co.y = n.Y(X0) + u(r) * math.sin(t)
        return o

    def lump(name, X0, Z0, r, mat, seed, k=0.22, sq=(1, 1, 1), segs=40, x0=0.0):      # an uneven round body
        rr = random.Random(seed); ph = [rr.uniform(0, 6.28) for _ in range(6)]
        prof = [(Z0 - r * sq[2] * math.cos(math.pi * i / 22), max(0.004, r * math.sin(math.pi * i / 22))) for i in range(23)]
        o = VL(name, prof, X0, x=x0, mat=mat, segs=segs, bev=0.0)
        cx, cy, cz = u(x0), n.Y(X0), n.Zc(Z0)
        for v in o.data.vertices:
            a = math.atan2(v.co.y - cy, v.co.x - cx); z = (v.co.z - cz) / u(r)
            f = 1 + k * (0.5 * math.sin(2 * a + ph[0] + z * 2) + 0.35 * math.sin(3 * a + ph[1] - z * 3) + 0.3 * math.sin(5 * z + ph[2] + a) + 0.2 * math.sin(7 * a + ph[3] + 4 * z))
            v.co.x = cx + (v.co.x - cx) * f * sq[0]; v.co.y = cy + (v.co.y - cy) * f * sq[1]
        return o

    def drip(name, X0, r, a, z0, z1, w, mat):                    # a run of something thick down a round wall
        pts = [(z0, w * 0.55), (z0 - (z0 - z1) * 0.35, w * 0.42), (z0 - (z0 - z1) * 0.75, w * 0.50), (z1 + w * 0.7, w * 0.95), (z1, w * 0.70), (z1 - w * 0.45, 0.01)]
        o = VL(name, [(z, q) for z, q in pts[::-1]], X0 + r * math.sin(a), x=r * math.cos(a), mat=mat, segs=12, bev=0.0)
        return o

    # ------------------------------------------------ KEGARE: an old apothecary jar, corked, waxed, roped and sealed with a charm
    X0 = 0.0
    wall = [(0.00, 1.10), (0.05, 1.42), (0.22, 1.56), (0.60, 1.62), (2.90, 1.62), (3.45, 1.55), (3.85, 1.30), (4.05, 1.06), (4.30, 1.00), (4.62, 1.00), (4.68, 1.14), (4.84, 1.18), (4.98, 1.12)]
    VL("KGlassWall", wall, X0, mat="k4_glass", segs=64, bev=0.0)
    VL("KJarFoot", [(0.0, 0.8), (0.0, 1.38), (0.10, 1.50), (0.20, 1.48), (0.26, 1.2)], X0, mat="k4_glass", segs=56, bev=0.0)
    ich = VL("KJarIchor", [(0.10, 0.02), (0.12, 1.30), (0.28, 1.47), (0.62, 1.535), (2.62, 1.535), (2.78, 1.50), (2.80, 1.2), (2.72, 0.6), (2.76, 0.02)], X0, mat="k4_ichor", segs=64, bev=0.0)
    for v in ich.data.vertices:                                  # the surface is not still
        if v.co.z > n.Zc(2.55): v.co.z += u(0.10) * math.sin(3 * math.atan2(v.co.y - n.Y(X0), v.co.x)) + u(0.08) * math.sin(v.co.x / u(0.35))
    for i in range(9):                                           # it climbs the glass from the inside
        a = i / 9 * 6.283 + rnd.uniform(-0.2, 0.2); h = rnd.uniform(3.0, 3.85)
        o = n.E.sweep(G, "KJarClimb", n.c, [P3(X0 + 1.48 * math.sin(a + 0.05 * math.sin(k)), 2.5 + (h - 2.5) * k / 6, (1.50 if 2.5 + (h - 2.5) * k / 6 < 3.4 else 1.34) * math.cos(a + 0.12 * math.sin(k * 1.3))) for k in range(7)], u(0.085 - 0.012 * (i % 3)), mat="k4_ichor", res=2, bres=2)
        lump("KJarBead", X0 + 1.42 * math.sin(a + 0.1), h, 0.13, "k4_ichor", i, k=0.15, segs=9, x0=1.42 * math.cos(a + 0.1))
    VL("KJarCork", [(4.55, 0.90), (4.95, 0.94), (5.30, 1.00), (5.38, 0.94), (5.40, 0.3)], X0, mat="k4_cork", segs=44)
    wax = VL("KJarWax", [(4.60, 1.21), (4.80, 1.25), (5.02, 1.22), (5.10, 1.10), (5.34, 1.07), (5.46, 0.98), (5.49, 0.3)], X0, mat="k4_wax", segs=48, bev=0.0)
    for v in wax.data.vertices:                                  # dipped by hand
        a = math.atan2(v.co.y - n.Y(X0), v.co.x)
        if v.co.z < n.Zc(4.9): v.co.z -= u(0.22) * max(0, math.sin(4 * a + 0.7)) + u(0.16) * max(0, math.sin(7 * a))
    for a, z in ((0.5, 3.95), (1.9, 4.15), (3.4, 3.80), (4.9, 4.10)): drip("KJarWaxRun", X0, 1.10, a, 4.75, z, 0.13, "k4_wax")
    for k in range(3):                                           # straw rope round the neck, a knot, two loose ends
        n.E.sweep(G, "KJarRope", n.c, [P3(X0 + 1.17 * math.cos(t), 4.16 + k * 0.17 + 0.02 * math.sin(3 * t), 1.17 * math.sin(t)) for t in [6.283 * j / 20 for j in range(20)]], u(0.095), mat="k4_rope", cyclic=True, res=2, bres=2)
    lump("KJarKnot", X0 + 0.55, 4.32, 0.25, "k4_rope", 4, k=0.25, segs=20, x0=1.12)
    for s, e in ((0.35, 2.6), (0.85, 2.95)): n.E.sweep(G, "KJarRopeEnd", n.c, [P3(X0 + 0.55, 4.25, 1.22), P3(X0 + s, 3.8, 1.62), P3(X0 + s + 0.1, 3.3, 1.74), P3(X0 + s - 0.05, e, 1.72)], u(0.075), mat="k4_rope", res=8, bres=4)
    # the charm: a long strip over the cork and down both sides, curled at the end
    ZT = 5.53
    strip = [(-1.86, 1.15), (-1.78, 1.9), (-1.72, 2.9), (-1.62, 3.6), (-1.38, 4.25), (-1.26, 4.9), (-1.12, 5.40), (-0.7, ZT), (0.7, ZT), (1.12, 5.40), (1.26, 4.9), (1.38, 4.25), (1.62, 3.6), (1.72, 2.9), (1.80, 1.9), (1.98, 1.30)]
    wd = 0.52
    for part in (0,):
        rings = []
        for dw, th in ((-wd, 0), (wd, 0)):
            rings.append([P3(X0 + dw + 0.03 * math.sin(i * 1.9), z, x) for i, (x, z) in enumerate(strip)] + [P3(X0 + dw + 0.03 * math.sin(i * 1.9), z + (0.03 if abs(x) < 1.0 else 0), x * (1.0 if abs(x) < 1.0 else 1 + 0.022 / abs(x) * 1.6)) for i, (x, z) in list(enumerate(strip))[::-1]])
        n.loft_rings("KJarCharm", n.c, rings, mat="k4_paper", bev=0.0)
    for s in (1, -1):
        jp3.mark(n, "KJarTxtA", "封", X0, 3.12, s * 1.765, 0.86, mat="k4_red"); jp3.mark(n, "KJarTxtB", "穢", X0, 2.30, s * 1.875, 0.78, mat="k4_ink")
        B("KJarSealBar", (0.012, 0.80, 0.05), X0, 3.62, x=s * 1.700, mat="k4_red", bev=0.0); B("KJarSealBar2", (0.012, 0.80, 0.05), X0, 1.70, x=s * 1.835, mat="k4_red", bev=0.0)
    for a, z0, z1, w in ((2.35, 2.2, 0.55, 0.12), (2.6, 1.7, 0.75, 0.09), (5.4, 2.7, 0.35, 0.14), (5.75, 2.0, 1.0, 0.08)):       # a crack on each side, and what gets out of it
        cr = [P3(X0 + 1.635 * math.sin(a + 0.09 * math.sin(k * 2.1)), z0 + 1.2 - k * 0.32, 1.635 * math.cos(a + 0.09 * math.sin(k * 2.1))) for k in range(6)]
        n.E.sweep(G, "KJarCrack", n.c, cr, u(0.026), mat="k4_ichor", res=2, bres=2, kind="POLY")
        drip("KJarOoze", X0, 1.63, a, z0, z1, w, "k4_ichor")
    # ------------------------------------------------ SPECIMEN: field cylinder, steel caps, three rods, something in the fluid
    X0 = 12.0
    VL("SGlassTube", [(0.95, 1.22), (0.96, 1.30), (5.60, 1.30), (5.61, 1.22)], X0, mat="k4_glass", segs=64, bev=0.0)
    for z0, z1, nm in ((0.0, 1.05, "Lo"), (5.50, 6.50, "Hi")):
        VL("SCanCap" + nm, [(z0, 1.30), (z0 + 0.06, 1.52), (z0 + 0.20, 1.56), (z0 + 0.30, 1.50), (z1 - 0.30, 1.50), (z1 - 0.20, 1.56), (z1 - 0.06, 1.52), (z1, 1.30), (z1 + 0.002, 0.2)] if nm == "Hi" else [(z0, 0.2), (z0, 1.42), (z0 + 0.08, 1.56), (z0 + 0.25, 1.50), (z1 - 0.22, 1.50), (z1 - 0.10, 1.56), (z1, 1.50), (z1, 1.0)], X0, mat="jp_raw", segs=64)
    for a in range(0, 360, 20):
        t = math.radians(a)
        for z in (6.0,): B("SCanKnurl", (0.10, 0.10, 0.36), X0 + 1.50 * math.cos(t), z, x=1.50 * math.sin(t), mat="jp_steel", bev=0.02)
    for a in (30, 150, 270):
        t = math.radians(a); VL("SCanRod", [(0.7, 0.085), (5.9, 0.085)], X0 + 1.44 * math.cos(t), x=1.44 * math.sin(t), mat="jp_bright", segs=16); VL("SCanNut", [(6.42, 0.17), (6.64, 0.17), (6.68, 0.12)], X0 + 1.08 * math.cos(t), x=1.08 * math.sin(t), mat="jp_steel", segs=6)
    VL("SCanValve", [(6.45, 0.30), (6.70, 0.30), (6.74, 0.22), (6.95, 0.22), (7.00, 0.34), (7.14, 0.34), (7.18, 0.26)], X0, mat="jp_brass", segs=32)
    n.E.sweep(G, "SCanBail", n.c, [P3(X0 - 1.35, 6.2, 0), P3(X0 - 1.42, 7.1, 0), P3(X0 - 0.7, 7.85, 0), P3(X0 + 0.7, 7.85, 0), P3(X0 + 1.42, 7.1, 0), P3(X0 + 1.35, 6.2, 0)], u(0.075), mat="jp_steel", res=8, bres=4)
    lump("SCanFlesh", X0, 3.05, 0.92, "k4_meat", 9, k=0.42, sq=(0.86, 0.86, 1.55), segs=56)
    for i in range(14):                                          # roots that grew against the glass
        a = i * 0.449 + rnd.uniform(-0.2, 0.2); up = 1 if i % 2 else -1
        pts = [P3(X0 + (0.55 + 0.62 * (k / 6) ** 0.7) * math.cos(a + 0.5 * math.sin(k * 0.9 + i)), 3.05 + up * (0.5 + k * rnd.uniform(0.24, 0.34)), (0.55 + 0.62 * (k / 6) ** 0.7) * math.sin(a + 0.5 * math.sin(k * 0.9 + i))) for k in range(7)]
        n.E.sweep(G, "SCanRoot", n.c, pts, u(rnd.uniform(0.045, 0.085)), mat="k4_meat" if i % 3 else "k4_ichor", res=5, bres=3)
    lump("SCanEye", X0 + 0.30, 3.55, 0.27, "jp_white", 2, k=0.05, segs=26, x0=0.72); lump("SCanPupil", X0 + 0.34, 3.56, 0.13, "k4_ichor", 2, k=0.05, segs=18, x0=0.915)
    VL("SCanFluid", [(1.0, 0.02), (1.02, 1.18), (1.30, 1.185), (1.36, 1.0), (1.34, 0.02)], X0, mat="k4_ichor", segs=48, bev=0.0)
    lab = VL("SCanLabel", [(0.30, 1.512), (0.31, 1.525), (0.78, 1.525), (0.79, 1.512)], X0, mat="jp_yellow", segs=64, bev=0.0)
    for s in (1, -1): wrap(jp3.mark(n, "SCanTxt", "汚染 検体 121", X0, 0.545, s * 1.53, 0.34, mat="k4_ink"), X0, s, 1.532)
    # ------------------------------------------------ SALVE: a dented tin, lid beside it, dark paste with a finger mark
    X0 = 24.0
    VL("TinPan", [(0.0, 0.3), (0.0, 1.72), (0.06, 1.84), (0.70, 1.86), (0.76, 1.92), (0.82, 1.90), (0.82, 1.80), (0.30, 1.76)], X0, mat="k4_tin", segs=64)
    pa = VL("TinPaste", [(0.20, 0.02), (0.22, 1.74), (0.66, 1.76), (0.70, 1.60), (0.72, 0.9), (0.70, 0.02)], X0, mat="k4_paste", segs=64, bev=0.0)
    import bmesh
    bm = bmesh.new(); bm.from_mesh(pa.data); bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if all(v.co.z > n.Zc(0.6) for v in e.verts)], cuts=3, use_grid_fill=True); bm.to_mesh(pa.data); bm.free()
    for v in pa.data.vertices:
        if v.co.z > n.Zc(0.60):
            X, x = (v.co.y - n.Y(X0)) / u(1), v.co.x / u(1); d = abs(x - 0.35 * math.sin(X * 1.1) - 0.15)
            v.co.z += u(0.05) * math.sin(X * 4) * math.cos(x * 3) - (u(0.24) * math.exp(-(d / 0.34) ** 2) if -1.1 < X < 1.15 else 0) + (u(0.10) * math.exp(-((d - 0.52) / 0.16) ** 2) if -1.1 < X < 1.15 else 0)
    LX = X0 + 3.1                                                # the lid leans on the tin
    lid = [VL("TinLid", [(0.0, 0.3), (0.0, 1.80), (0.05, 1.93), (0.50, 1.95), (0.50, 1.88), (0.09, 1.86), (0.08, 0.3)], LX, mat="k4_tin", segs=64), VL("TinLidPaper", [(-0.012, 0.02), (-0.014, 1.62), (0.02, 1.62)], LX, mat="k4_paper", segs=56, bev=0.0)]
    from mathutils import Matrix
    tx = jp3.mark(n, "TinTxtA", "穢膏", 0.0, 0.0, 0.02, 1.15, mat="k4_red"); tx2 = jp3.mark(n, "TinTxtB", "傷ニ塗ル", 0.0, 0.0, 0.02, 0.42, mat="k4_ink")
    for t, dx in ((tx, 0.18), (tx2, -0.85)):
        t.data.transform(Matrix.Translation((-u(0.024), -n.Y(0.0), -n.Zc(0.0)))); t.data.transform(Matrix.Rotation(math.radians(90), 4, 'Y')); t.data.transform(Matrix.Translation((u(dx), n.Y(LX), n.Zc(-0.022))))
    lid += [tx, tx2]
    piv = Matrix.Translation((0, n.Y(LX - 1.95), n.Zc(0.95)))
    for o in lid:
        o.data.transform(Matrix.Translation((0, -n.Y(LX - 1.95), -n.Zc(0.0)))); o.data.transform(Matrix.Rotation(math.radians(180), 4, 'X') @ Matrix.Rotation(math.radians(0), 4, 'Z'))
        o.data.transform(Matrix.Rotation(math.radians(28), 4, 'X')); o.data.transform(piv @ Matrix.Translation((0, 0, 0)))
        o.data.transform(Matrix.Translation((0, 0, 0)))
    zmin = min(v.co.z for o in lid for v in o.data.vertices); ymin = min(v.co.y for v in lid[0].data.vertices)
    ymax = max(v.co.y for v in lid[0].data.vertices); side = 1 if n.Y(1) > n.Y(0) else -1
    want = n.Y(X0) + side * u(1.55)
    for o in lid: o.data.transform(Matrix.Translation((0, (want - ymin) if side > 0 else (want - ymax), n.Zc(0.0) - zmin)))
    # ------------------------------------------------ GREEN HERB: a fresh bunch of mugwort, tied with straw rope
    X0 = 40.0
    def leaf(name, base, dr, length, width, mat, roll):          # a lobed leaf, folded a little along its rib
        lob = [(0.0, 0.05), (0.10, 0.07), (0.20, 0.30), (0.28, 0.16), (0.38, 0.62), (0.46, 0.26), (0.56, 0.92), (0.63, 0.34), (0.74, 0.70), (0.81, 0.24), (0.90, 0.28), (1.0, 0.0)]
        d = dr.normalized(); up = Vector((0, 0, 1)); sd = d.cross(up)
        if sd.length < 0.1: sd = Vector((1, 0, 0))
        sd.normalize(); nn = sd.cross(d).normalized(); R = Matrix.Rotation(roll, 3, d); sd, nn = R @ sd, R @ nn
        vs, fs = [], []
        for t, w in lob:
            c0 = base + d * (length * t) - nn * (length * 0.32 * t * t)
            tip = 0.10 * length if w > 0.25 else 0.0
            for k in (-1, 0, 1): vs.append(c0 + sd * (k * w * width) + nn * (abs(k) * w * width * 0.30) + d * (abs(k) * tip))
        for i in range(len(lob) - 1):
            for k in (0, 1):
                a, b, c_, e = i * 3 + k, i * 3 + k + 1, (i + 1) * 3 + k + 1, (i + 1) * 3 + k
                fs.append((a, b, c_, e))                         # one sheet: the part is double sided in the game
        import bpy
        me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in vs], [], fs); me.validate(); me.update()
        for p in me.polygons: p.use_smooth = True
        o = bpy.data.objects.new(name, me); n.c.objects.link(o); o["bev"] = 0.0; me.materials.append(n.M(mat)); return o
    from mathutils import Vector
    for i in range(11):
        a = i * 2.399; q = 0.42 * math.sqrt((i + 0.5) / 11); fan = 1.0 + 0.9 * (i % 4) / 3; h = rnd.uniform(7.4, 9.6)
        bx, bX = q * math.cos(a), q * math.sin(a)
        pts = [Vector(P3(X0 + bX * (1.25 - 0.35 * math.sin(math.pi * min(1, k / 3))) + (bX * 2.0 * fan) * (k / 8) ** 2.2, h * k / 8, bx * (1.25 - 0.35 * math.sin(math.pi * min(1, k / 3))) + (bx * 2.0 * fan) * (k / 8) ** 2.2)) for k in range(9)]
        n.E.sweep(G, "HerbStem", n.c, [tuple(p) for p in pts], u(0.085), mat="k4_stem", res=1, bres=1)
        for k in range(3, 9):
            dr = (pts[k] - pts[k - 1]).normalized()
            for j in range(3 if k < 8 else 4):
                az = a + k * 1.3 + j * 2.094; out = Vector((math.cos(az), math.sin(az), 0))
                ln = rnd.uniform(1.5, 2.3) * (1.12 - 0.07 * (k - 3))
                leaf("HerbLeaf", pts[k] + dr * u(rnd.uniform(-0.3, 0.2)), out * 0.85 + dr * rnd.uniform(0.35, 0.95), u(ln), u(ln * 0.36), "k4_leaf" if rnd.random() < 0.65 else "k4_leafd", rnd.uniform(-0.5, 0.5))
    for k in range(5): n.E.sweep(G, "HerbTie", n.c, [P3(X0 + (0.60 + 0.02 * (k % 2)) * math.cos(t), 2.10 + k * 0.17 + 0.03 * math.sin(2 * t + k), (0.60 + 0.02 * (k % 2)) * math.sin(t)) for t in [6.283 * j / 14 for j in range(14)]], u(0.092), mat="k4_rope", cyclic=True, res=2, bres=2)
    lump("HerbKnot", X0 + 0.2, 2.45, 0.24, "k4_rope", 6, k=0.25, segs=18, x0=0.66)
    for s, e in ((-0.5, 0.9), (0.6, 1.25)): n.E.sweep(G, "HerbTieEnd", n.c, [P3(X0 + 0.2, 2.42, 0.72), P3(X0 + 0.2 + s * 0.5, 2.0, 1.0), P3(X0 + 0.2 + s, e, 0.98)], u(0.070), mat="k4_rope", res=8, bres=4)
    # ------------------------------------------------ 40 mm round for the GP-34
    X0 = 54.0
    VL("R40Body", [(0.0, 0.55), (0.0, 0.74), (0.05, 0.785), (0.92, 0.785), (0.96, 0.75), (1.02, 0.75), (1.06, 0.785), (2.20, 0.785), (2.26, 0.74)], X0, mat="k4_od", segs=52)
    VL("R40Band", [(1.10, 0.78), (1.12, 0.815), (1.42, 0.815), (1.44, 0.78)], X0, mat="lt_copper" if "lt_copper" in K else "jp_brass", segs=52)
    VL("R40Nose", [(2.20, 0.73), (2.24, 0.745), (2.75, 0.66), (3.15, 0.50), (3.38, 0.36), (3.40, 0.30), (3.62, 0.30), (3.68, 0.24), (3.70, 0.05)], X0, mat="jp_alu", segs=52)
    for a in range(0, 360, 36): VL("R40Port", [(-0.004, 0.075), (0.03, 0.075)], X0 + 0.50 * math.cos(math.radians(a)), x=0.50 * math.sin(math.radians(a)), mat="jp_steel", segs=14, bev=0.0)
    for a in range(0, 360, 30): B("R40Rifling", (0.05, 0.11, 0.30), X0 + 0.805 * math.cos(math.radians(a)), 1.27, x=0.805 * math.sin(math.radians(a)), mat="jp_brass", bev=0.01)
    for s in (1, -1): wrap(jp3.mark(n, "R40Txt", "40mm 榴弾", X0, 1.80, s * 0.79, 0.27, mat="jp_yellow"), X0, s, 0.792)
    RX = X0 + 2.3                                                 # a second one lies beside it
    L("R40Lie", [(RX - 0.2, 0.55), (RX - 0.2, 0.74), (RX - 0.15, 0.785), (RX + 0.90, 0.785), (RX + 2.0, 0.785), (RX + 2.06, 0.74)], x=0.2, Z=0.80, mat="k4_od", segs=52)
    L("R40LieBand", [(RX + 0.90, 0.78), (RX + 0.92, 0.815), (RX + 1.22, 0.815), (RX + 1.24, 0.78)], x=0.2, Z=0.80, mat="jp_brass", segs=52)
    L("R40LieNose", [(RX + 2.0, 0.73), (RX + 2.04, 0.745), (RX + 2.55, 0.66), (RX + 2.95, 0.50), (RX + 3.18, 0.36), (RX + 3.2, 0.30), (RX + 3.42, 0.30), (RX + 3.48, 0.24), (RX + 3.5, 0.05)], x=0.2, Z=0.80, mat="jp_alu", segs=52)
    n.marker("Handle", n.c, (0, 0, 0)); n.marker("End", n.c, (0, u(3.0), 0), 0.04)
    gs = {k: k for k in ("KGlass", "KJar", "SGlass", "SCan", "Tin", "Herb", "R40")}
    return jp3.finish(n, gs, "Loot4.fbx", finish, bake, size, sub)
