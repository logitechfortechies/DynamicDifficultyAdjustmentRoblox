# smg3 - 9mm SMG v3 (Dec 18 2026), reworked from hq_guns2.build_smg.
# Audit fixes: the strut stock was too long (butt 9.1" behind the receiver, now 6.4"); the polymer lower was a
# flat slab (now tapered toward the magwell, rounded corners in plan, a recessed side panel); and the gun was
# black on dark grey (now tungsten-grey upper, black polymer lower, FDE handguard and foregrip, black nitride
# barrel and struts). Same groups and Handle: Steel, Bolt, Polymer, Grip, Mag, Stock, Dark, Handle, End.
# Note for GunKit: the gun is 2.7" shorter overall, so its `length` must shrink (about 2.0 -> 1.72) to keep
# the same size in the hand.
import bpy, math
CNAME = "SMG"


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    import kit3; kit3.add_kinds(G)
    coll, clear_coll, marker = G["coll"], G["clear_coll"], G["marker"]
    cut, both, join, M, loft_plan = G["cut"], G["both"], G["join"], G["M"], G["loft_plan"]
    c = coll(CNAME, G["W"]); clear_coll(c)
    k = G["_kit"](c, GX=2.4, GZ=-3.1)
    S, F, P, L, RV, VL, B, PIN, radial, u, Y, Zc, lin = k.S, k.F, k.P, k.L, k.RV, k.VL, k.B, k.PIN, k.radial, k.u, k.Y, k.Zc, k.lin
    UP, POLY, FDE, NI, AN = "cerakote_grey", "polymer_blk", "cerakote_fde", "nitride", "anodized_blk"
    GRIP = M("grip_stipple")

    # ---- upper receiver: tungsten cerakote tube, black rail, ejection port (right), cocking slot (left)
    up = RV("SteelTube", [(0.3, 0.60), (0.3, 0.76), (9.2, 0.76), (9.2, 0.60)], mat=UP, segs=40)
    cut(up, B("t", (0.60, 1.60, 0.70), 4.30, 0.15, x=-0.65))
    cut(up, B("t", (0.30, 3.20, 0.20), 3.40, 0.50, x=0.70))
    cut(up, join([radial(B("t", (0.12, 1.6, 0.10), 7.6, 0.0), a, 0.76, 0.0) for a in (-62, -48, 48, 62)]))   # side flutes
    L("SteelCap", [(-0.35, 0.55), (-0.10, 0.78), (0.35, 0.78)], mat=UP, segs=40)
    PIN("SteelCapLoop", 0.18, 0.08, -0.25, -0.55, mat="steel", segs=16)
    cut(c.objects["SteelCapLoop"], PIN("t", 0.10, 0.2, -0.25, -0.55))
    rl = S("SteelRail", [(1.0, 0.72), (8.6, 0.72), (8.6, 1.02, 0.03), (1.0, 1.02, 0.03)], 0.82, mat=AN, bev=0.003, n=2)
    cut(rl, join([B("t", (1.0, 0.20, 0.20), 1.25 + i * 0.394, 1.02) for i in range(18)]))
    rl["bevsegs"] = 1
    rs = S("SteelRearSight", [(0.55, 1.00), (1.45, 1.00), (1.45, 1.40, 0.06), (0.65, 1.40, 0.06), (0.55, 1.20)], 0.80, mat=NI, bev=0.003)
    cut(rs, L("t", [(0.3, 0.07), (1.7, 0.07)], Z=1.28))
    fs = RV("SteelFrontHood", [(8.3, 0.36), (8.3, 0.44), (8.9, 0.44), (8.9, 0.36)], Z=1.32, mat=NI, segs=24)
    cut(fs, B("t", (1.2, 0.8, 0.5), 8.6, 1.00))
    B("SteelFrontPost", (0.06, 0.30, 0.36), 8.6, 1.14, mat=NI, bev=0.001)
    B("SteelFrontBase", (0.5, 0.60, 0.28), 8.6, 0.90, mat=NI, bev=0.002)

    # ---- bolt: bright steel in the port, charging handle on the left
    bt = L("Bolt", [(1.6, 0.58), (5.4, 0.58)], mat="polished", segs=28)
    cut(bt, B("t", (1.4, 1.6, 0.4), 4.5, 0.6, x=-0.6))
    B("BoltHandle", (0.60, 0.40, 0.24), 2.60, 0.56, x=0.95, mat=NI, bev=0.003)
    PIN("BoltKnob", 0.22, 0.30, 2.60, 0.56, x=1.30, mat="rubber", segs=16)

    # ---- lower: tapered toward the magwell, rounded corners in plan, recessed side panels
    lo = S("Polymer", [(1.6, -0.55, 0.10), (7.6, -0.55, 0.10), (7.6, -1.55, 0.15), (6.3, -1.55), (6.3, -2.30, 0.10), (5.0, -2.30, 0.10), (5.0, -1.55), (1.6, -1.55, 0.15)], 1.30, mat=POLY, bev=0.005)
    both(lo, F("t", [(-0.56, -2.5, 0.06), (0.56, -2.5, 0.06), (0.65, -1.30, 0.20), (0.65, -0.30, 0.18), (-0.65, -0.30, 0.18), (-0.65, -1.30, 0.20)], 1.0, 8.0, n=8))
    both(lo, P("t", [(-0.65, 1.6, 0.30), (0.65, 1.6, 0.30), (0.65, 7.6, 0.40), (-0.65, 7.6, 0.40)], -3.0, 0.0, n=8))
    cut(lo, S("t", [(5.25, -1.0), (6.05, -1.0), (6.05, -2.6), (5.25, -2.6)], 0.92))
    cut(lo, join([S("t", [(2.2, -0.75, 0.08), (4.6, -0.75, 0.08), (4.6, -1.30, 0.08), (2.2, -1.30, 0.08)], 0.08, x=sx * 0.66) for sx in (1, -1)]))
    tg = S("PolymerGuard", [(2.70, -1.50), (5.05, -1.50), (5.05, -2.15, 0.10), (4.80, -2.55, 0.25), (2.95, -2.55, 0.25), (2.70, -2.15, 0.12)], 0.44, mat=POLY, bev=0.004)
    cut(tg, S("t", [(2.95, -1.40), (4.80, -1.40), (4.80, -2.10, 0.08), (4.58, -2.30, 0.18), (3.15, -2.30, 0.18), (2.95, -2.10, 0.10)], 1.0))
    S("SteelTrigger", [(3.45, -1.45), (3.75, -1.45), (3.82, -1.75, 0.08), (3.88, -2.05, 0.10), (3.78, -2.12, 0.04), (3.64, -2.00, 0.08), (3.53, -1.75, 0.10)], 0.24, mat="polished", bev=0.003)
    S("SteelSelector", [(2.00, -0.95, 0.05), (2.95, -0.88, 0.05), (3.00, -1.05, 0.05), (2.00, -1.15, 0.05)], 0.08, x=0.70, mat=NI, bev=0.002)
    PIN("SteelSelBase", 0.22, 0.06, 2.05, -1.05, x=0.67, mat=NI)
    PIN("PolymerMagRel", 0.20, 0.12, 4.85, -1.95, x=-0.68, mat=POLY)
    zs = (-1.50, -1.90, -2.40, -2.90, -3.40, -3.90, -4.40, -4.80, -5.00)
    front = [(-1.50, 3.45), (-2.4, 3.25), (-3.4, 2.90), (-4.4, 2.55), (-5.0, 2.35)]
    rear = [(-1.50, 1.45), (-2.2, 1.10), (-3.2, 0.75), (-4.2, 0.45), (-5.0, 0.30)]
    hw = [(-1.50, 0.58), (-2.5, 0.64), (-3.6, 0.66), (-4.6, 0.62), (-5.0, 0.56)]
    secs = [(Zc(Z), Y(lin(front, Z)), Y(lin(rear, Z)), u(lin(hw, Z)), u(0.30), u(0.42)) for Z in zs]
    gp_ = loft_plan("Grip", c, secs, n=8, mat=GRIP, bev=0.006)
    cut(gp_, join([B("t", (1.6, 0.10, 0.05), lin(front, Z) - 0.02, Z) for Z in (-2.7, -3.1, -3.5, -3.9)]))   # finger flutes
    loft_plan("GripCap", c, [(Zc(Z), Y(f), Y(r), u(w), u(0.26), u(0.34)) for (Z, f, r, w) in ((-4.98, 2.36, 0.30, 0.56), (-5.18, 2.31, 0.35, 0.53), (-5.28, 2.26, 0.40, 0.50))], n=6, mat=POLY, bev=0.004)

    # ---- magazine: 30-round steel stick, slight forward lean, ribbed sides, witness holes, polymer floorplate
    def mz(Z): return 0.08 * (-2.3 - Z) / 6.0
    msecs = [(Zc(Z), Y(6.0 + mz(Z)), Y(5.3 + mz(Z)), u(0.44), u(0.10), u(0.10)) for Z in (-2.3, -3.5, -4.7, -5.9, -7.1, -8.2)]
    mg = loft_plan("Mag", c, msecs, n=4, mat=NI, bev=0.003)
    cut(mg, join([B("t", (1.2, 0.08, 0.08), 5.65 + mz(Z), Z) for Z in (-3.6, -4.6, -5.6, -6.6, -7.6)]))
    cut(mg, join([B("t", (0.04, 0.10, 5.2), 5.45 + mz(-5.2) + dx, -5.2, x=sx * 0.44) for sx in (1, -1) for dx in (0.0, 0.42)]))
    s1 = mz(-8.2)
    loft_plan("MagFloor", c, [(Zc(-8.15), Y(6.06 + s1), Y(5.24 + s1), u(0.48), u(0.10), u(0.10)), (Zc(-8.45), Y(6.06 + s1), Y(5.24 + s1), u(0.48), u(0.10), u(0.10)), (Zc(-8.6), Y(5.98 + s1), Y(5.32 + s1), u(0.44), u(0.08), u(0.08))], n=4, mat=POLY, bev=0.003)

    # ---- handguard: FDE ribbed sleeve, FDE vertical foregrip with side grooves
    hg = RV("PolymerGuard2", [(6.4, 0.77), (6.4, 0.98), (9.0, 0.98), (9.0, 0.77)], mat=FDE, segs=40)
    cut(hg, join([radial(B("t", (0.14, 2.2, 0.20), 7.7, 0.0), a, 0.98, 0.0) for a in range(15, 360, 30) if not (75 <= a <= 105)]))
    fg = S("PolymerFore", [(7.0, -0.90, 0.10), (7.95, -0.90, 0.10), (7.80, -2.00, 0.20), (7.95, -3.00, 0.35), (7.10, -3.05, 0.35), (7.15, -2.00, 0.20)], 0.95, mat=FDE, bev=0.005)
    both(fg, F("t", [(-0.47, -3.2, 0.10), (0.47, -3.2, 0.10), (0.47, -0.8, 0.22), (-0.47, -0.8, 0.22)], 6.8, 8.2, n=8))
    cut(fg, join([B("t", (0.14, 0.08, 1.1), X, -2.35, x=sx * 0.46) for sx in (1, -1) for X in (7.25, 7.45, 7.65)]))
    B("PolymerForeClamp", (1.10, 0.90, 0.22), 7.48, -0.86, mat=AN, bev=0.003)

    # ---- barrel and threaded muzzle (black nitride)
    RV("SteelBarrel", [(8.9, 0.18), (8.9, 0.34), (10.35, 0.34), (10.35, 0.18)], mat=NI, segs=28)
    mt = L("SteelThread", [(9.65, 0.355), (10.30, 0.355)], mat=NI, segs=28)
    cut(mt, join([L("t", [(9.70 + i * 0.12, 0.40), (9.76 + i * 0.12, 0.40)]) for i in range(5)]))
    L("DarkBore", [(10.2, 0.178), (10.37, 0.178)], mat="dark", bev=0.0, segs=20)

    # ---- stock: side-folding twin struts, shortened (butt plate 6.4" behind the cap instead of 9.1")
    SE = -5.95
    S("StockHinge", [(-0.60, -0.70, 0.10), (0.10, -0.70, 0.10), (0.10, 0.50, 0.10), (-0.60, 0.50, 0.10)], 0.90, mat=NI, bev=0.004)
    PIN("StockHingePin", 0.16, 1.0, -0.25, -0.10, mat="polished", segs=16)
    for Z in (0.30, -0.50): L("StockStrut", [(-0.55, 0.21), (SE, 0.21)], Z=Z, mat=NI, segs=20)
    for X in (-2.3, -4.3): B("StockBrace", (0.42, 0.30, 1.20), X, -0.10, mat=NI, bev=0.003)
    bp = S("StockPlate", [(SE + 0.20, 1.10, 0.25), (SE - 0.50, 1.20, 0.25), (SE - 0.50, -1.90, 0.25), (SE + 0.20, -1.80, 0.25)], 1.20, mat=POLY, bev=0.005)
    both(bp, F("t", [(-0.60, -2.0, 0.25), (0.60, -2.0, 0.25), (0.60, 1.3, 0.25), (-0.60, 1.3, 0.25)], SE - 0.6, SE + 0.3, n=6))
    cut(bp, join([B("t", (2.0, 0.30, 0.07), SE - 0.50, 0.80 - i * 0.36) for i in range(7)]))

    marker("Handle", c, (0, 0, 0)); marker("End", c, (0, Y(10.37), Zc(0.0)), 0.05)
    groups = {"Steel": ["Steel"], "Bolt": ["Bolt"], "Polymer": ["Polymer"], "Grip": ["Grip"], "Mag": ["Mag"], "Stock": ["Stock"],
              "Dark": ["Dark"], "Handle": ["Handle"], "End": ["End"]}
    if finish:
        return G["finish_hq"](c, groups, "SMG.fbx", sub=sub, size=size, bake=bake)
    ms = [o for o in c.objects if o.type == 'MESH']
    return {"objects": len(ms), "tris": G["tris"](ms), "left": [o.name for o in ms if o.name.startswith("t")]}
