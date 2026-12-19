# usp3 - USP .45 v3 (Dec 18 2026), reworked from hq_guns2.build_usp.
# Audit fixes: the grip was too long (bottom at 5.2" under the bore, now 4.6"), the slide and dust cover were
# flat slabs (now bevelled top flanks, a tapered nose in plan, a rounded dust cover), and everything baked
# to one dark grey (now a two-tone: satin stainless slide, black polymer frame, gold TiN barrel).
# Same groups and Handle as before: Slide, Dots, Steel, Polymer, Grip, Mag, Hammer, Dark, Handle, End.
import bpy, math
from mathutils import Matrix
CNAME = "USP"


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    import kit3; kit3.add_kinds(G)
    E = G["ENV"]
    coll, clear_coll, marker = G["coll"], G["clear_coll"], G["marker"]
    cut, both, join, M, loft_plan = G["cut"], G["both"], G["join"], G["M"], G["loft_plan"]
    c = coll(CNAME, G["W"]); clear_coll(c)
    k = G["_kit"](c, GX=0.75, GZ=-3.2)
    S, F, P, L, B, PIN, u, Y, Zc, lin = k.S, k.F, k.P, k.L, k.B, k.PIN, k.u, k.Y, k.Zc, k.lin
    SLIDE, POLY, NI = "satin", "polymer_blk", "nitride"
    GRIP = M("grip_stipple")

    def secs(zs, front, rear, hw, rf, rr):
        return [(Zc(Z), Y(lin(front, Z)), Y(lin(rear, Z)), u(lin(hw, Z)), u(rf), u(rr)) for Z in zs]

    # ---- slide: flat flanks rolling into bevelled top shoulders, nose tapered in plan
    sl = S("Slide", [(0.0, -0.46), (7.05, -0.46), (7.05, 0.30, 0.10), (6.85, 0.66, 0.22), (0.0, 0.66, 0.06)], 1.10, mat=SLIDE, bev=0.004, n=4)
    both(sl, F("t", [(-0.55, -0.60), (0.55, -0.60), (0.55, 0.20, 0.03), (0.47, 0.46, 0.04), (0.30, 0.66, 0.08),
                     (-0.30, 0.66, 0.08), (-0.47, 0.46, 0.04), (-0.55, 0.20, 0.03)], -0.5, 7.5, n=6))
    both(sl, P("t", [(-0.55, -0.5), (0.55, -0.5), (0.55, 6.35, 0.3), (0.44, 7.10, 0.06), (-0.44, 7.10, 0.06), (-0.55, 6.35, 0.3)], -1.0, 1.0, n=8))
    cut(sl, L("t", [(6.0, 0.36), (7.5, 0.36)]))                                             # muzzle opening
    cut(sl, B("t", (0.60, 1.70, 0.62), 5.00, 0.22, x=-0.48))                                 # ejection port, right side
    cut(sl, B("t", (0.90, 8.0, 0.70), 3.5, -0.78))                                            # hollow underside over the frame rails
    gr = []
    for sx in (1, -1):
        for i in range(8):
            X = 0.45 + i * 0.16
            gr.append(S("t", [(X, -0.40), (X + 0.06, -0.40), (X + 0.14, 0.42), (X + 0.08, 0.42)], 0.05, x=sx * 0.55))
        for i in range(6):
            X = 5.35 + i * 0.16
            gr.append(S("t", [(X, -0.40), (X + 0.06, -0.40), (X + 0.14, 0.38), (X + 0.08, 0.38)], 0.05, x=sx * 0.55))
    cut(sl, join(gr))
    cut(sl, B("t", (0.18, 5.4, 0.04), 3.6, 0.66))                                           # top sighting groove
    # engraved marking on the left flank (reads front to back from the left)
    tx = E.text_mesh(G, "t", c, "TLN  USP  .45 ACP", u(0.13), u(0.05))
    tx.matrix_world = Matrix(((0, 0, 1, u(0.55)), (1, 0, 0, Y(3.05)), (0, 1, 0, Zc(-0.05)), (0, 0, 0, 1)))
    cut(sl, tx)
    S("SlideRearSight", [(0.28, 0.64), (0.98, 0.64), (0.98, 0.90, 0.05), (0.40, 0.90, 0.05), (0.28, 0.78)], 0.92, mat=NI, bev=0.003)
    cut(c.objects["SlideRearSight"], B("t", (0.14, 0.4, 0.3), 0.60, 0.92))
    S("SlideFrontSight", [(6.20, 0.64), (6.42, 0.64), (6.42, 0.86, 0.03), (6.30, 0.86, 0.03), (6.20, 0.74)], 0.14, mat=NI, bev=0.002)
    for sx in (0.26, -0.26): B("Dots", (0.10, 0.10, 0.10), 0.27, 0.80, x=sx, mat="paint_white", bev=0.0)
    B("DotsF", (0.08, 0.08, 0.08), 6.19, 0.78, mat="paint_white", bev=0.0)
    B("SlideExtractor", (0.05, 0.9, 0.16), 4.25, 0.12, x=-0.53, mat=NI, bev=0.001)
    # barrel: gold TiN, visible in the port (hood) and at the muzzle
    L("SteelBarrel", [(4.0, 0.30), (7.12, 0.30)], mat="tin_gold")
    B("SteelHood", (0.56, 1.75, 0.50), 5.0, 0.30, x=-0.02, mat="tin_gold", bev=0.003)
    L("DarkBore", [(7.0, 0.225), (7.14, 0.225)], mat="dark", bev=0.0, segs=24)
    L("SteelGuideRod", [(5.3, 0.14), (7.0, 0.14)], Z=-0.28, mat="polished", segs=16)

    # ---- polymer frame: rounded dust cover tapered at the nose, accessory rail, beavertail, guard
    fr = S("Polymer", [(-0.35, -1.25), (7.0, -1.25), (7.0, -0.52, 0.04), (-0.35, -0.52, 0.04)], 1.26, mat=POLY, bev=0.005)
    both(fr, F("t", [(-0.63, -1.40, 0.22), (0.63, -1.40, 0.22), (0.63, -0.40, 0.10), (-0.63, -0.40, 0.10)], -0.6, 7.2, n=8))
    both(fr, P("t", [(-0.63, -1.0), (0.63, -1.0), (0.63, 6.40, 0.3), (0.50, 7.05, 0.08), (-0.50, 7.05, 0.08), (-0.63, 6.40, 0.3)], -2.0, 0.0, n=8))
    cut(fr, join([B("t", (1.5, 0.20, 0.20), 4.7 + i * 0.39, -1.25) for i in range(6)]))   # rail slots
    S("PolymerBeaver", [(-0.95, -1.05, 0.15), (-0.30, -0.95), (-0.30, -1.45), (-0.80, -1.45, 0.15)], 0.95, mat=POLY, bev=0.004)
    tg = S("PolymerGuard", [(1.95, -1.20), (4.45, -1.20), (4.45, -2.00, 0.10), (4.20, -2.42, 0.25), (2.25, -2.42, 0.25), (1.95, -2.05, 0.10)], 0.46, mat=POLY, bev=0.004)
    cut(tg, S("t", [(2.25, -1.10), (4.18, -1.10), (4.18, -1.95, 0.08), (3.95, -2.15, 0.18), (2.50, -2.15, 0.18), (2.25, -1.95, 0.10)], 1.0))
    cut(tg, join([B("t", (1.0, 0.40, 0.06), 4.45, -2.05 - i * 0.14) for i in range(3)]))
    S("SteelTrigger", [(2.70, -1.15), (3.02, -1.15), (3.08, -1.45, 0.08), (3.12, -1.85, 0.10), (3.02, -1.92, 0.04), (2.88, -1.80, 0.08), (2.78, -1.45, 0.10)], 0.26, mat=NI, bev=0.003)
    S("SteelRelease", [(0.95, -0.70), (2.75, -0.70, 0.05), (2.85, -0.48, 0.05), (2.60, -0.40, 0.05), (1.05, -0.42, 0.05)], 0.08, x=0.65, mat=NI, bev=0.002)
    PIN("SteelPinA", 0.11, 1.30, 1.55, -0.95, mat="polished")
    PIN("SteelPinB", 0.11, 1.30, 3.95, -0.95, mat="polished")
    S("SteelTakedown", [(3.80, -0.75), (4.20, -0.75, 0.04), (4.20, -1.05, 0.04), (3.80, -1.05)], 0.08, x=0.66, mat=NI, bev=0.002)
    for sx in (1, -1): S("PolymerMagRel", [(1.75, -1.22), (2.30, -1.22, 0.05), (2.30, -1.62, 0.08), (1.80, -1.62, 0.08)], 0.14, x=sx * 0.68, mat=POLY, bev=0.003)

    # ---- grip: shorter (bottom 4.6" under the bore), stippled, palm swell
    zs = (-1.20, -1.60, -2.00, -2.40, -2.80, -3.20, -3.60, -3.90, -4.20)
    front = [(-1.20, 2.05), (-2.0, 1.96), (-3.0, 1.74), (-4.2, 1.45)]
    rear = [(-1.20, -0.30), (-1.8, -0.55), (-2.6, -0.88), (-3.5, -1.12), (-4.2, -1.22)]
    hw = [(-1.20, 0.62), (-2.2, 0.67), (-3.0, 0.70), (-3.7, 0.67), (-4.2, 0.62)]
    loft_plan("Grip", c, secs(zs, front, rear, hw, 0.28, 0.42), n=8, mat=GRIP, bev=0.006)
    # front-strap finger grooves: shallow horizontal flutes
    gcut = [B("t", (1.6, 0.10, 0.05), lin(front, Z) - 0.02, Z) for Z in (-2.5, -2.8, -3.1, -3.4)]
    cut(c.objects["Grip"], join(gcut))
    # magazine: floorplate below the grip, tube above (hidden) so the part has a sensible pivot
    fp = [(-4.18, 1.51), (-4.48, 1.57), (-4.62, 1.43)]
    rp = [(-4.18, -1.28), (-4.48, -1.34), (-4.62, -1.22)]
    loft_plan("Mag", c, secs((-4.18, -4.36, -4.50, -4.62), fp, rp, [(-4.18, 0.63), (-4.62, 0.58)], 0.18, 0.22), n=6, mat=POLY, bev=0.004)
    loft_plan("MagTube", c, secs((-4.0, -2.6, -1.3), [(-4.0, 1.25), (-1.3, 1.85)], [(-4.0, -0.95), (-1.3, -0.1)], [(-4.0, 0.44), (-1.3, 0.44)], 0.12, 0.12), n=4, mat=NI, bev=0.002)

    # ---- hammer: exposed rounded spur
    S("Hammer", [(-0.10, -0.58), (0.35, -0.58), (0.45, -0.20, 0.06), (0.20, 0.10, 0.12), (-0.35, 0.10, 0.12), (-0.45, -0.15, 0.08), (-0.25, -0.50, 0.06)], 0.30, mat=NI, bev=0.004)
    cut(c.objects["Hammer"], join([B("t", (0.5, 0.05, 0.12), -0.30 + i * 0.1, 0.12) for i in range(5)]))

    marker("Handle", c, (0, 0, 0)); marker("End", c, (0, Y(7.12), Zc(0.0)), 0.05)
    groups = {"Slide": ["Slide"], "Dots": ["Dots"], "Steel": ["Steel"], "Polymer": ["Polymer"], "Grip": ["Grip"], "Mag": ["Mag"],
              "Hammer": ["Hammer"], "Dark": ["Dark"], "Handle": ["Handle"], "End": ["End"]}
    if finish:
        return G["finish_hq"](c, groups, "USP.fbx", sub=sub, size=size, bake=bake)
    ms = [o for o in c.objects if o.type == 'MESH']
    return {"objects": len(ms), "tris": G["tris"](ms), "left": [o.name for o in ms if o.name.startswith("t")]}
