# axe3 - fire axe v3 (FireAxe, Dec 18 2026). The item was a black tactical axe; v3 makes it the pick-head fire
# axe its name says: a worn red-painted head with a long pick, a bright ground edge and pick tip, a pale hickory
# haft with a swelled knob, black friction tape on the grip, a steel wedge in the eye.
# Same layout as the old one: X along the haft toward the head, Z up = pick, edge down, Handle at X = 3.
# Groups: Grip, Haft, Head, Edge, Steel, Handle, End.
import bpy, math
CNAME = "FireAxe"


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    import kit3; kit3.add_kinds(G)
    coll, clear_coll, marker = G["coll"], G["clear_coll"], G["marker"]
    cut, both, join, M = G["cut"], G["both"], G["join"], G["M"]
    c = coll(CNAME, G["W"]); clear_coll(c)
    k = G["_kit"](c, GX=3.0, GZ=0.0)
    S, F, L, B, PIN, u, Y, Zc, lin = k.S, k.F, k.L, k.B, k.PIN, k.u, k.Y, k.Zc, k.lin

    # ---- hickory haft: oval, swelled knob, slimming toward the head
    hs = [0.0, 0.12, 0.35, 0.6, 1.0, 1.6, 3.0, 5.0, 7.0, 10.0, 13.0, 15.0, 16.0, 17.5, 18.9]
    top = [(0.0, 0.52), (0.35, 0.66), (0.8, 0.62), (1.6, 0.57), (7.0, 0.56), (13.0, 0.52), (18.9, 0.50)]
    bot = [(0.0, -0.70), (0.35, -0.98), (0.8, -0.86), (1.6, -0.68), (7.0, -0.62), (13.0, -0.55), (18.9, -0.52)]
    hw = [(0.0, 0.38), (0.35, 0.46), (0.8, 0.44), (1.6, 0.42), (7.0, 0.42), (13.0, 0.38), (18.9, 0.36)]
    k.loft_x("Haft", hs, top, bot, hw, rad=0.36, mat="wood_pale", bev=0.003)
    # black friction tape over the grip, with a raised turn at each end
    ts = [1.55, 1.7, 2.5, 3.5, 4.5, 5.5, 6.45, 6.6]
    k.loft_x("GripTape", ts, [(X, lin(top, X) + 0.035) for X in ts], [(X, lin(bot, X) - 0.035) for X in ts],
             [(X, lin(hw, X) + 0.035) for X in ts], rad=0.38, mat=M("fabric_black", ribs=9.0), bev=0.002)
    for X0 in (1.55, 6.35):
        xs = [X0, X0 + 0.25]
        k.loft_x("GripTurn", xs, [(X, lin(top, X) + 0.055) for X in xs], [(X, lin(bot, X) - 0.055) for X in xs],
                 [(X, lin(hw, X) + 0.055) for X in xs], rad=0.4, mat="fabric_black", bev=0.002)

    # ---- head: blade down, long pick up, eye around the haft end (X 16.2 .. 18.9)
    # concave pick flanks and blade cheeks (the inner points sit inside the straight line)
    head = [(16.3, 0.85, 0.3), (16.75, 1.7, 1.4), (17.25, 3.4, 0.6), (17.6, 4.55, 0.04), (17.95, 3.4, 0.6), (18.45, 1.7, 1.4),
            (18.9, 0.85, 0.3), (18.9, -0.85, 0.2), (19.05, -2.2, 1.6), (20.3, -4.05, 0.12), (17.6, -4.8, 2.6),
            (14.9, -4.05, 0.12), (16.15, -2.2, 1.6), (16.3, -0.85, 0.2)]
    wedge = [(-0.015, -4.9), (0.015, -4.9), (0.10, -4.1), (0.30, -1.4), (0.62, -0.95), (0.62, 0.95), (0.30, 1.5),
             (0.06, 4.7), (-0.06, 4.7), (-0.30, 1.5), (-0.62, 0.95), (-0.62, -0.95), (-0.30, -1.4), (-0.10, -4.1)]
    hd = S("Head", head, 1.4, mat="paint_red_worn", bev=0.003)
    both(hd, F("t", wedge, 14.0, 21.0, n=2))
    # bright ground edge and pick tip: the same head shape, trimmed to a band, a hair proud of the paint
    proud = [(x + (0.006 if x > 0 else -0.006), z) for (x, z) in wedge]
    band = [(21.2, -3.40), (19.6, -3.70), (17.6, -4.02), (15.6, -3.72), (14.0, -3.40), (13.8, -6.0), (21.4, -6.0)]
    ed = S("Edge", head, 1.4, mat="polished", bev=0.002)
    both(ed, S("t", band, 1.6, n=2))
    both(ed, F("t", proud, 14.0, 21.0, n=2))
    ep = S("EdgePick", head, 1.4, mat="polished", bev=0.002)
    both(ep, S("t", [(15.5, 3.35), (19.5, 3.35), (19.5, 5.0), (15.5, 5.0)], 1.6, n=2))
    both(ep, F("t", proud, 14.0, 21.0, n=2))
    # steel wedge showing in the top of the eye, and a pair of rivet heads on each cheek
    B("SteelWedge", (0.07, 0.06, 1.05), 18.93, 0.0, mat="steel", bev=0.001)
    for sx in (1, -1):
        for Xr in (16.8, 18.3):
            PIN("SteelRivet", 0.09, 0.05, Xr, 0.0, x=sx * 0.64, mat="steel", segs=12)

    marker("Handle", c, (0, 0, 0)); marker("End", c, (0, Y(17.6), Zc(-4.75)), 0.04)
    groups = {"Grip": ["Grip"], "Haft": ["Haft"], "Head": ["Head"], "Edge": ["Edge"], "Steel": ["Steel"], "Handle": ["Handle"], "End": ["End"]}
    if finish:
        return G["finish_hq"](c, groups, "FireAxe.fbx", sub=sub, size=size, bake=bake)
    ms = [o for o in c.objects if o.type == 'MESH']
    return {"objects": len(ms), "tris": G["tris"](ms), "left": [o.name for o in ms if o.name.startswith("t")]}
