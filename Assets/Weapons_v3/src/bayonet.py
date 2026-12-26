# bayonet - JGSDF Type 89 bayonet style knife (Dec 24 2026). Inches along the weapon (X toward the tip, Z up = spine, edge
# down). Black-finished clip-point blade with a ground bright edge, saw back and wire-cutter hole, steel guard with the
# muzzle ring, ribbed grip with a steel latch at the pommel. Same Handle place as the old knife.
import jp3
CNAME = "Bayonet89"


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    n = jp3.start(G, CNAME, GX=-2.45, GZ=-0.20)
    S, F, P, L, RV, VL, B, PIN, cut, both, join, lin = n.S, n.F, n.P, n.L, n.RV, n.VL, n.B, n.PIN, n.cut, n.both, n.join, n.lin
    u, Y, Zc = n.u, n.Y, n.Zc
    spine = [(0.0, 0.42), (4.6, 0.42), (5.2, 0.36), (6.0, 0.16), (6.6, -0.06), (7.0, -0.22)]
    edge = [(0.0, -0.78), (0.35, -0.78), (0.55, -0.80), (4.4, -0.80), (5.5, -0.74), (6.2, -0.60), (6.7, -0.42), (7.0, -0.22)]
    thick = [(0.0, 0.215), (4.4, 0.205), (5.8, 0.15), (6.7, 0.08), (7.0, 0.02)]
    swedge = [(0.0, 0.0), (4.4, 0.0), (5.0, 0.08), (6.0, 0.12), (7.0, 0.08)]

    def ring(X):
        Zs, Ze = lin(spine, X), lin(edge, X); t = lin(thick, X); e = min(0.016, t); s = lin(swedge, X)
        ts = t * (1.0 - min(1.0, s / 0.12) * 0.85); Zg = Ze + 0.34 * (Zs - Ze) * min(1.0, max(0.02, (X - 0.35) / 0.35))
        pts = [(ts / 2, Zs), (t / 2, Zs - s - 0.002), (t / 2, Zg), (e / 2, Ze), (-e / 2, Ze), (-t / 2, Zg), (-t / 2, Zs - s - 0.002), (-ts / 2, Zs)]
        return [(u(px), Y(X), Zc(pz)) for px, pz in pts]
    xs = [0.0, 0.2, 0.35, 0.5, 0.72, 1.2, 2.0, 3.0, 4.0, 4.4, 4.7, 5.0, 5.3, 5.6, 5.9, 6.2, 6.45, 6.65, 6.82, 6.94, 6.99]
    bl = n.loft_rings("Blade", n.c, [ring(X) for X in xs], mat="jp_steel", bev=0.0012)
    bl.data.materials.append(n.M("jp_blade"))
    for kk in range(len(xs) - 1):
        for i in ((2, 3, 4) + ((0, 6) if xs[kk] >= 4.7 else ())):
            if xs[kk] >= 0.35: bl.data.polygons[kk * 8 + i].material_index = 1
    cut(bl, join([S("t", [(X, 0.46), (X + 0.05, 0.27), (X + 0.13, 0.30), (X + 0.17, 0.46)], 1.0) for X in [0.95 + 0.22 * i for i in range(15)]]))      # saw back
    cut(bl, S("t", [(5.10, -0.28, 0.06), (5.52, -0.28, 0.06), (5.48, -0.06, 0.06), (5.12, -0.04, 0.06)], 1.0))                                            # wire-cutter hole
    for sx in (1, -1): cut(bl, S("t", [(0.8, -0.02, 0.07), (4.5, 0.0, 0.07), (4.5, 0.16, 0.07), (0.8, 0.17, 0.07)], 0.09, x=sx * 0.115))
    # ---- guard with the muzzle ring above and a stub below
    gd = S("SteelGuard", [(-0.26, 0.62, 0.05), (0.02, 0.62, 0.05), (0.02, -1.22, 0.10), (-0.26, -1.22, 0.10)], 0.62, mat="jp_steel", bev=0.006)
    both(gd, F("t", [(-0.31, 0.7), (0.31, 0.7), (0.31, -0.7, 0.15), (0.17, -1.24, 0.14), (-0.17, -1.24, 0.14), (-0.31, -0.7, 0.15)], -1, 1, n=7))
    RV("SteelRing", [(-0.26, 0.40), (-0.26, 0.55), (0.02, 0.55), (0.02, 0.40)], Z=1.00, mat="jp_steel", segs=44)
    # ---- grip: oval, ribbed panels, flats, steel pommel with the rail slot and latch
    top = [(-0.26, 0.42), (-1.5, 0.45), (-3.0, 0.42), (-4.35, 0.46)]
    bot = [(-0.26, -0.74), (-0.9, -0.88), (-1.7, -0.74), (-2.6, -0.84), (-3.5, -0.92), (-4.35, -0.82)]
    hw = [(-0.26, 0.38), (-1.2, 0.44), (-2.8, 0.46), (-4.35, 0.42)]
    g = n.k.loft_x("Grip", [-0.26, -0.45, -0.7, -1.1, -1.5, -1.9, -2.3, -2.7, -3.1, -3.5, -3.9, -4.2, -4.35], top, bot, hw, rad=0.30, mat="jp_od", bev=0.004, n=7)
    cut(g, join([B("t", (0.10, 0.085, 0.86), X, -0.20, x=sx * 0.47) for sx in (1, -1) for X in [-0.75 - 0.19 * i for i in range(17)]]))
    cut(g, join([B("t", (0.7, 0.085, 0.12), X, -0.92) for X in [-0.75 - 0.19 * i for i in range(17)]]))
    pm = S("SteelPommel", [(-4.33, 0.52, 0.04), (-4.33, -0.86, 0.05), (-5.02, -0.80, 0.18), (-5.02, 0.52, 0.06)], 0.84, mat="jp_steel", bev=0.008)
    cut(pm, S("t", [(-4.55, 0.30), (-5.2, 0.30), (-5.2, 0.60), (-4.55, 0.60)], 0.34)); cut(pm, PIN("t", 0.13, 2.0, -4.76, -0.52, segs=20))
    for sx in (1, -1): S("SteelLatch", [(-4.48, 0.02, 0.05), (-4.86, 0.02, 0.05), (-4.86, -0.22, 0.06), (-4.48, -0.22, 0.06)], 0.10, x=sx * 0.45, mat="jp_bright", bev=0.004)
    for sx in (1, -1): jp3.screw(n, "SteelScrew", -4.10, -0.20, sx * 0.435, 0.11, mat="jp_bright", hexa=False)
    jp3.mark(n, "TxtA", "89式", 0.62, 0.0, 0.110, 0.17); jp3.mark(n, "TxtB", "No. 5120", 0.95, 0.27, -0.110, 0.10)
    n.marker("Handle", n.c, (0, 0, 0)); n.marker("End", n.c, (0, Y(6.98), Zc(-0.21)), 0.03)
    return jp3.finish(n, {"Blade": "Blade", "Steel": "Steel", "Grip": "Grip", "Text": "Txt"}, "Bayonet89.fbx", finish, bake, size, sub)
