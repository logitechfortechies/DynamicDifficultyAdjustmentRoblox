# shovel - JGSDF style field shovel (Dec 24 2026). X along the handle toward the blade tip, Z = the blade's width (edge down),
# x = the blade's face. Pressed steel spade, olive paint worn to bare steel at the edge, riveted socket, oak handle with a
# T grip, canvas wrap. Handle at X = 3.
import jp3, math
CNAME = "Shovel"


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    n = jp3.start(G, CNAME, GX=4.2, GZ=0.0)
    S, F, P, L, RV, B, PIN, cut, both, join, lin = n.S, n.F, n.P, n.L, n.RV, n.B, n.PIN, n.cut, n.both, n.join, n.lin
    u, Y, Zc = n.u, n.Y, n.Zc
    # ---- handle
    L("HaftWood", [(0.15, 0.50), (0.8, 0.56), (4.0, 0.60), (9.0, 0.57), (13.4, 0.55), (15.6, 0.50)], mat="jp_oak", segs=36)
    # T grip: a turned cross piece in a steel fork
    n.VL("GripBar", [(-2.05, 0.34), (-1.95, 0.44), (-1.2, 0.48), (0.0, 0.52), (1.2, 0.48), (1.95, 0.44), (2.05, 0.34)], -0.28, mat="jp_oak", segs=32)
    RV("SteelFerrule", [(-0.05, 0.44), (-0.05, 0.60), (0.95, 0.63), (0.95, 0.50)], mat="jp_steel", segs=36)
    n.VL("SteelStrap", [(-0.42, 0.535), (0.42, 0.535)], -0.28, mat="jp_steel", segs=36)
    for sx in (1, -1): PIN("SteelRivetT", 0.10, 0.06, 0.45, 0.0, x=sx * 0.62, mat="jp_bright", segs=16)
    # canvas tape over the hand area with a cord turn at each end
    L("GripTape", [(2.0, 0.60), (2.1, 0.635), (7.4, 0.635), (7.5, 0.60)], mat=n.M("jp_canvas", ribs=10.0), segs=36, bev=0.002)
    for X in (1.96, 7.40): RV("GripCord", [(X, 0.57), (X, 0.665), (X + 0.20, 0.665), (X + 0.20, 0.57)], mat="jp_canvas", segs=36)
    # ---- socket: rolled steel, tapering into the blade, seam and rivets
    RV("SteelSocket", [(11.2, 0.55), (11.2, 0.67), (11.35, 0.69), (14.6, 0.66), (16.9, 0.46), (17.3, 0.30), (17.3, 0.05), (14.8, 0.30), (13.5, 0.55)], mat="jp_od", segs=40)
    for X in (12.0, 13.4):
        for sx in (1, -1): PIN("SteelRivet", 0.12, 0.08, X, 0.0, x=sx * 0.685, mat="jp_bright", segs=18)
    RV("SteelLock", [(10.7, 0.56), (10.7, 0.76), (11.25, 0.76), (11.25, 0.56)], mat="jp_steel", segs=40)
    cut(n.c.objects["SteelLock"], join([n.radial(B("t", (0.07, 0.42, 0.08), 10.98, 0.0), a, 0.765, 0.0) for a in range(0, 360, 20)]))
    # ---- blade: lofted dish. half width by X, dish depth, thickness; both faces, rolled step at the shoulders
    wid = [(15.0, 2.55), (15.25, 2.85), (15.8, 3.00), (18.5, 3.02), (20.5, 2.86), (22.0, 2.42), (23.2, 1.70), (24.0, 0.88), (24.35, 0.30), (24.42, 0.06)]
    dep = [(15.0, 0.10), (16.5, 0.46), (20.0, 0.52), (23.0, 0.26), (24.42, 0.0)]
    crown = [(15.0, 0.0), (24.42, 0.55)]                     # the blade kicks forward a little
    xs = [15.0, 15.1, 15.25, 15.5, 15.8, 16.3, 17.0, 17.8, 18.6, 19.4, 20.1, 20.8, 21.4, 22.0, 22.5, 22.9, 23.3, 23.65, 23.95, 24.2, 24.35, 24.42]
    N = 22
    def ring(X, t, sc=1.0):
        w, d, k = lin(wid, X) * sc, lin(dep, X), lin(crown, X)
        def fx(z):
            q = min(1.0, abs(z) / max(w, 1e-3))
            socket = 0.34 * max(0.0, 1 - abs(z) / 0.75) ** 2 * max(0.0, 1 - (X - 15.0) / 5.2)      # pressed channel that runs on from the socket
            return k - d * (1 - q ** 2.2) + socket
        zs = [w * math.sin(math.pi * (i / (N - 1) - 0.5)) for i in range(N)]
        tt = lambda z: t * (0.35 + 0.65 * min(1.0, (w - abs(z)) / 0.35))
        return [(u(fx(z) + tt(z) / 2), Y(X), Zc(z)) for z in zs] + [(u(fx(z) - tt(z) / 2), Y(X), Zc(z)) for z in reversed(zs)]
    th = [(15.0, 0.13), (22.0, 0.12), (23.6, 0.09), (24.42, 0.03)]
    bl = n.loft_rings("BladePlate", n.c, [ring(X, lin(th, X)) for X in xs], mat="jp_od", bev=0.0015)
    bl.data.materials.append(n.M("jp_bright")); bl.data.materials.append(n.M("jp_raw"))
    M2 = 2 * N
    for kk in range(len(xs) - 1):
        for i in range(M2):
            j = i if i < N else M2 - 1 - i
            rim = min(j, N - 2 - j) if j < N - 1 else 0
            X = xs[kk]
            if (X > 17.5 and rim <= 1) or (X > 21.3 and rim <= 2) or (X > 22.8 and rim <= 4) or X >= 23.6: bl.data.polygons[kk * M2 + i].material_index = 1
            elif (X > 19.0 and rim <= 2) or (X > 22.0 and rim <= 4) or X >= 23.2: bl.data.polygons[kk * M2 + i].material_index = 2
    # step lips where the boot goes
    for sz in (1, -1): F("BladeStep", [(-0.16, 0.70), (0.30, 0.80, 0.1), (0.30, 2.30, 0.15), (-0.10, 2.56)] if sz > 0 else [(-0.10, -2.56), (0.30, -2.30, 0.15), (0.30, -0.80, 0.1), (-0.16, -0.70)], 14.92, 15.10, mat="jp_od", bev=0.006)
    jp3.mark(n, "TxtA", "陸上自衛隊", 13.05, 0.33, 0.62, 0.26)
    n.marker("Handle", n.c, (0, 0, 0)); n.marker("End", n.c, (0, Y(23.0), Zc(-1.6)), 0.04)
    return jp3.finish(n, {"Grip": "Grip", "Haft": "Haft", "Steel": "Steel", "Blade": "Blade", "Text": "Txt"}, "Shovel.fbx", finish, bake, size, sub)
