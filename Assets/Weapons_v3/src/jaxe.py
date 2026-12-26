# jaxe - Japanese fire brigade axe (Dec 24 2026): forged black head with a ground edge below and a curved "tobi" hook above,
# steel straps riveted down an oak haft, red brigade band, cord-wrapped grip. X along the haft toward the head, Z up = hook.
import jp3, math
CNAME = "BrigadeAxe"


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    n = jp3.start(G, CNAME, GX=3.0, GZ=0.0)
    S, F, L, RV, B, PIN, cut, both, join, lin = n.S, n.F, n.L, n.RV, n.B, n.PIN, n.cut, n.both, n.join, n.lin
    G["KINDS"]["jp_forged"] = dict(base=(0.034, 0.036, 0.040), wear=(0.38, 0.38, 0.39), metal=1, rough=0.52, edge=1.0, scratch=0.7, patch=0.9, mottle=0.5)
    IR = "jp_forged"
    hs = [0.0, 0.10, 0.3, 0.6, 1.0, 1.6, 3.0, 5.0, 7.0, 10.0, 13.0, 15.0, 16.0, 17.5, 19.1]
    top = [(0.0, 0.44), (0.3, 0.60), (0.8, 0.58), (1.6, 0.52), (7.0, 0.54), (13.0, 0.54), (19.1, 0.52)]
    bot = [(0.0, -0.60), (0.3, -0.86), (0.8, -0.78), (1.6, -0.62), (7.0, -0.60), (13.0, -0.56), (19.1, -0.54)]
    hw = [(0.0, 0.34), (0.3, 0.44), (0.8, 0.43), (1.6, 0.40), (7.0, 0.42), (13.0, 0.40), (19.1, 0.38)]
    n.k.loft_x("Haft", hs, top, bot, hw, rad=0.36, mat="jp_oak", bev=0.004, n=7)
    # cord wrap over the grip: many thin turns
    def band(name, X0, X1, d, mat):
        xs = [X0, X0 + 0.02, X1 - 0.02, X1]
        n.k.loft_x(name, xs, [(X, lin(top, X) + (d if 0 < i < 3 else d * 0.5)) for i, X in enumerate(xs)], [(X, lin(bot, X) - (d if 0 < i < 3 else d * 0.5)) for i, X in enumerate(xs)], [(X, lin(hw, X) + (d if 0 < i < 3 else d * 0.5)) for i, X in enumerate(xs)], rad=0.40, mat=mat, bev=0.0, n=6)
    for i in range(24): band("GripCord", 1.7 + i * 0.205, 1.7 + i * 0.205 + 0.195, 0.055, "fabric_black")
    band("GripEnd", 1.50, 1.70, 0.08, "jp_red"); band("GripEnd", 6.62, 6.82, 0.08, "jp_red")
    band("HaftBand", 12.1, 13.0, 0.012, "jp_red")
    # head: eye block, blade below with a long beard, hook above curving back
    head = [(16.7, 0.80, 0.15), (17.05, 1.7, 1.0), (17.2, 3.0, 1.6), (16.6, 4.4, 1.8), (15.2, 5.45, 0.06), (16.9, 5.05, 1.6), (18.1, 3.8, 1.8), (18.7, 2.0, 1.4), (19.0, 0.80, 0.15),
            (19.0, -0.85, 0.2), (19.2, -2.0, 1.4), (20.15, -4.25, 0.10), (18.6, -4.75, 2.2), (16.9, -4.75, 2.0), (15.5, -4.35, 0.10), (16.45, -2.3, 1.4), (16.7, -0.85, 0.2)]
    wedge = [(-0.012, -4.95), (0.012, -4.95), (0.11, -4.0), (0.28, -1.6), (0.64, -0.95), (0.64, 0.95), (0.34, 1.6), (0.22, 3.6), (0.05, 5.5), (-0.05, 5.5), (-0.22, 3.6), (-0.34, 1.6), (-0.64, 0.95), (-0.64, -0.95), (-0.28, -1.6), (-0.11, -4.0)]
    hd = S("Head", head, 1.4, mat=IR, bev=0.004, n=8); both(hd, F("t", wedge, 13.0, 22.0, n=2))
    proud = [(x + (0.006 if x > 0 else -0.006), z) for x, z in wedge]
    ed = S("Edge", head, 1.4, mat="jp_blade", bev=0.002, n=8)
    both(ed, S("t", [(21.5, -3.85), (19.9, -3.95), (17.8, -4.18), (15.8, -3.98), (14.0, -3.85), (14.0, -6.0), (21.5, -6.0)], 1.6, n=2)); both(ed, F("t", proud, 13.0, 22.0, n=2))
    ep = S("EdgeHook", head, 1.4, mat="jp_blade", bev=0.002, n=8); both(ep, S("t", [(14.0, 4.6), (16.5, 4.75), (16.5, 6.2), (14.0, 6.2)], 1.6, n=2)); both(ep, F("t", proud, 13.0, 22.0, n=2))
    # riveted steel straps down both flanks, end cap with a wedge pin
    for sx in (1, -1):
        S("SteelStrap", [(13.4, -0.22, 0.20), (16.9, -0.26), (16.9, 0.26), (13.4, 0.22, 0.20)], 0.09, x=sx * 0.42, mat="jp_steel", bev=0.004)
        for X in (13.9, 15.0, 16.1): PIN("SteelRivet", 0.12, 0.06, X, 0.0, x=sx * 0.475, mat="jp_bright", segs=18)
        for X in (17.3, 18.4): PIN("SteelRivet", 0.11, 0.05, X, 0.0, x=sx * 0.655, mat="jp_bright", segs=18)
    B("SteelWedge", (0.09, 0.08, 0.85), 19.12, 0.0, mat="jp_bright", bev=0.002)
    jp3.mark(n, "TxtA", "消防", 17.85, -2.05, 0.30, 0.62); jp3.mark(n, "TxtB", "第三分団", 14.95, 0.0, -0.475, 0.0001) if False else None
    n.marker("Handle", n.c, (0, 0, 0)); n.marker("End", n.c, (0, n.Y(17.8), n.Zc(-4.85)), 0.04)
    return jp3.finish(n, {"Grip": "Grip", "Haft": "Haft", "Head": "Head", "Edge": "Edge", "Steel": "Steel", "Text": "Txt"}, "BrigadeAxe.fbx", finish, bake, size, sub)
