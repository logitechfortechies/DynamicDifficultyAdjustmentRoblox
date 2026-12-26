# shotgun3 - 870-style pump v3 (Dec 18 2026), reworked from hq_guns.build_shotgun.
# Audit: black synthetic furniture on dark parkerized steel read as one dark mass, and the pump was a slab.
# v3: polished blue-black steel, oiled figured walnut stock and a lofted round walnut forend with grooves,
# a ventilated rib on the barrel, a gold trigger, a white-line spacer at the recoil pad, an engraved receiver.
# Same groups and Handle: Receiver, Bolt, Barrel, Mag, Pump, Stock, Rubber, Saddle, Shell, Brass, Dark.
import bpy, math
from mathutils import Matrix
CNAME = "PumpShotgun"
TEXT = "TLN  MODEL 12  -  12 GA"


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    import kit3; kit3.add_kinds(G)
    E = G["ENV"]
    coll, clear_coll, marker = G["coll"], G["clear_coll"], G["marker"]
    cut, both, join, M = G["cut"], G["both"], G["join"], G["M"]
    c = coll(CNAME, G["W"]); clear_coll(c)
    k = G["_kit"](c, GX=-1.9, GZ=-1.31)
    S, F, P, L, RV, VL, B, PIN, radial, u, Y, Zc = k.S, k.F, k.P, k.L, k.RV, k.VL, k.B, k.PIN, k.radial, k.u, k.Y, k.Zc
    BL, WOOD = "blued_deep", "walnut_fig"
    MZ = -1.05

    # ---- receiver: rounded top, flat flanks with a raised border, ejection port (right), loading port (bottom)
    rc = S("RcvBody", [(0.0, 0.30, 0.25), (0.4, 0.62, 0.15), (7.6, 0.62), (7.6, -1.05), (7.3, -1.70, 0.25), (0.0, -1.55, 0.20)], 1.10, mat=BL, bev=0.005)
    both(rc, F("t", [(-0.55, -1.85), (0.55, -1.85), (0.55, 0.05, 0.05), (0.38, 0.62, 0.22), (-0.38, 0.62, 0.22), (-0.55, 0.05, 0.05)], -0.5, 8.0))
    both(rc, P("t", [(-0.55, -0.5, 0.15), (0.55, -0.5, 0.15), (0.55, 8.0), (-0.55, 8.0)], -2.0, 1.0, n=6))
    cut(rc, B("t", (0.60, 2.80, 0.85), 3.80, -0.12, x=-0.55))
    cut(rc, B("t", (0.86, 3.00, 0.70), 5.70, -1.70))
    cut(rc, B("t", (0.10, 7.00, 0.06), 3.90, 0.62))
    # shallow lowered panel on the left flank, framed by a raised border, with the model engraved in it
    cut(rc, S("t", [(0.8, -0.10, 0.10), (6.9, -0.10, 0.10), (6.9, -1.25, 0.10), (0.8, -1.25, 0.10)], 0.06, x=0.55))
    tx = E.text_mesh(G, "t", c, TEXT, u(0.16), u(0.05))
    tx.matrix_world = Matrix(((0, 0, 1, u(0.53)), (1, 0, 0, Y(3.85)), (0, 1, 0, Zc(-0.68)), (0, 0, 0, 1)))
    cut(rc, tx)
    B("RcvLifter", (0.70, 2.6, 0.12), 5.75, -1.45, mat="polished", bev=0.002)
    PIN("RcvPin1", 0.11, 1.14, 0.90, -1.30, mat="polished")
    PIN("RcvPin2", 0.11, 1.14, 4.00, -1.30, mat="polished")
    tg = S("RcvGuard", [(0.15, -1.62), (3.85, -1.62), (3.85, -2.05, 0.12), (3.35, -2.55, 0.40), (0.75, -2.55, 0.35), (0.15, -2.15, 0.20)], 0.45, mat=BL)
    cut(tg, S("t", [(0.45, -1.50), (3.55, -1.50), (3.55, -2.00, 0.10), (3.10, -2.30, 0.25), (0.95, -2.30, 0.25), (0.45, -2.00, 0.15)], 1.0))
    S("RcvTrigger", [(1.30, -1.55), (1.60, -1.55), (1.72, -1.85, 0.08), (1.80, -2.15, 0.10), (1.70, -2.22, 0.04), (1.55, -2.10, 0.08), (1.42, -1.85, 0.10)], 0.22, mat="tin_gold", bev=0.003)
    PIN("RcvSafety", 0.13, 0.62, 0.75, -1.85, mat="polished")
    PIN("RcvSafetyRed", 0.136, 0.05, 0.75, -1.85, x=0.29, mat="paint_red", bev=0.0)
    S("RcvSlideRel", [(3.95, -1.66), (4.35, -1.66), (4.40, -1.96, 0.05), (4.00, -2.06, 0.05)], 0.10, x=0.30, mat=BL, bev=0.002)
    L("BoltBody", [(2.30, 0.40), (5.30, 0.40)], Z=-0.12, mat="polished", segs=28)
    B("BoltExtractor", (0.05, 0.60, 0.12), 4.90, 0.0, x=-0.42, mat="steel", bev=0.001)

    # ---- barrel with a ventilated rib, barrel ring, brass bead; magazine tube and knurled cap
    RV("BrlBarrel", [(7.6, 0.365), (7.6, 0.56), (8.6, 0.56), (8.75, 0.415), (21.6, 0.415), (21.6, 0.365)], mat=BL, segs=36)
    S("BrlRib", [(8.7, 0.50), (21.45, 0.50), (21.45, 0.62, 0.02), (8.7, 0.62, 0.02)], 0.30, mat=M(BL, ribs=60.0), bev=0.002)
    vents = [B("t", (0.6, 0.80, 0.08), 9.55 + i * 1.10, 0.47) for i in range(11)]
    S("BrlRibPosts", [(8.7, 0.40), (21.45, 0.40), (21.45, 0.51), (8.7, 0.51)], 0.16, mat=BL, bev=0.0)
    cut(c.objects["BrlRibPosts"], join(vents))
    F("BrlRing", [(-0.30, 0.20, 0.30), (0.30, 0.20, 0.30), (0.30, -1.30, 0.30), (-0.30, -1.30, 0.30)], 20.40, 20.90, mat=BL)
    L("BrassBead", [(21.25, 0.0), (21.29, 0.06), (21.35, 0.07), (21.41, 0.06), (21.45, 0.0)], Z=0.67, mat="brass", segs=16, bev=0.0)
    L("DarkBore", [(20.90, 0.36), (21.00, 0.36)], mat="dark", bev=0.0, segs=24)
    L("MagTube", [(7.6, 0.47), (20.95, 0.47)], Z=MZ, mat=BL)
    cap = L("MagCap", [(20.95, 0.52), (21.15, 0.52), (21.45, 0.48), (21.55, 0.30)], Z=MZ, mat="polished")
    cut(cap, join([radial(B("t", (0.05, 0.18, 0.12), 21.05, MZ), a, 0.52, MZ) for a in range(0, 360, 20)]))
    PIN("MagSwivel", 0.09, 0.08, 21.30, MZ - 0.56, mat="steel", segs=12)

    # ---- pump: lofted round walnut forend (no slab sides), grooves along both flanks, steel end caps
    ps = [8.95, 9.05, 9.3, 10.0, 11.0, 12.0, 13.0, 14.0, 15.0, 16.0, 16.3, 16.45, 16.55]
    ptop = [(8.95, -0.30), (9.3, -0.22), (16.3, -0.22), (16.55, -0.30)]
    pbot = [(8.95, -1.78), (9.3, -1.92), (12.5, -1.98), (16.3, -1.92), (16.55, -1.80)]
    phw = [(8.95, 0.70), (9.3, 0.80), (11.0, 0.84), (14.0, 0.84), (16.3, 0.80), (16.55, 0.72)]
    pp = k.loft_x("Pump", ps, ptop, pbot, phw, rad=0.58, mat=WOOD, bev=0.004, n=6)
    cut(pp, L("t", [(8.0, 0.46), (17.5, 0.46)]))
    cut(pp, L("t", [(8.0, 0.43), (17.5, 0.43)], Z=MZ))
    cut(pp, join([B("t", (0.12, 6.6, 0.07), 12.75, Z, x=sx * 0.83) for sx in (1, -1) for Z in (-1.50, -1.30, -1.10, -0.90)]))
    for X in (8.95, 16.45):
        RV("PumpCap", [(X, 0.48), (X, 0.66), (X + 0.10, 0.66), (X + 0.10, 0.48)], Z=MZ, mat=BL, segs=28)
    for sx in (1, -1): B("PumpBar", (0.06, 1.8, 0.16), 8.10, -0.70, x=sx * 0.47, mat="polished", bev=0.001)

    # ---- walnut stock with a semi-pistol grip, white-line spacer, ribbed recoil pad
    st = [0.05, -0.3, -0.8, -1.3, -1.8, -2.3, -2.8, -3.3, -3.8, -4.2, -4.7, -5.2, -5.8, -6.5, -7.3, -8.0, -9.0, -10.0, -11.0, -12.0, -12.8, -13.3]
    top = [(0.05, 0.32), (-0.6, 0.12), (-2.0, -0.30), (-3.5, -0.62), (-4.4, -0.78), (-6.0, -0.98), (-13.3, -1.80)]
    bot = [(0.05, -1.55), (-0.8, -1.85), (-1.8, -2.30), (-2.8, -2.75), (-3.6, -3.05), (-4.2, -3.15), (-4.7, -3.05), (-5.2, -3.10), (-6.5, -3.85), (-8.0, -4.65), (-10.0, -5.6), (-12.0, -6.4), (-13.3, -6.85)]
    hw = [(0.05, 0.55), (-3.0, 0.55), (-5.0, 0.62), (-7.0, 0.74), (-13.3, 0.76)]
    k.loft_x("Stock", st, top, bot, hw, rad=0.38, mat=WOOD, bev=0.004)
    CHK = M(WOOD, checker=48.0)
    for sx in (1, -1):
        S("StockChk", [(-1.0, -1.05, 0.3), (-3.6, -1.45, 0.3), (-3.9, -2.85, 0.3), (-1.2, -2.25, 0.3)], 0.05, x=sx * 0.54, mat=CHK, bev=0.001)
    k.loft_x("RubberSpacer", [-13.25, -13.36], [(-13.25, -1.76), (-13.36, -1.76)], [(-13.25, -6.89), (-13.36, -6.90)],
             [(-13.25, 0.78), (-13.36, 0.79)], rad=0.40, mat="plastic_white", bev=0.001)
    pad = k.loft_x("Rubber", [-13.34, -13.9, -14.25, -14.32], [(-13.34, -1.76), (-13.9, -1.74), (-14.25, -1.80), (-14.32, -1.88)],
                   [(-13.34, -6.90), (-13.9, -6.92), (-14.25, -6.86), (-14.32, -6.78)], [(-13.34, 0.79), (-13.9, 0.80), (-14.25, 0.76), (-14.32, 0.70)], rad=0.40, mat="rubber", bev=0.003)
    cut(pad, join([B("t", (2.0, 0.40, 0.08), -13.75, -2.2 - i * 0.35) for i in range(13)]))
    PIN("StockStud", 0.09, 0.10, -10.0, -5.62, mat="steel", segs=12)

    # ---- side saddle (left side, +X) with six red shells standing brass-down
    SX = 1.09
    B("SaddlePlate", (0.12, 5.4, 1.75), 3.70, -0.42, x=0.61, mat="polymer_blk", bev=0.003)
    for i, (z0, z1) in enumerate(((-1.20, -0.86), (-0.05, 0.27))):
        band = B("SaddleBand%d" % i, (0.95, 5.4, z1 - z0), 3.70, (z0 + z1) / 2, x=SX, mat="polymer_blk", bev=0.003)
        cut(band, join([VL("t", [(z0 - 0.2, 0.405), (z1 + 0.2, 0.405)], 1.45 + j * 0.90, x=SX, segs=24) for j in range(6)]))
    for j in range(6):
        X = 1.45 + j * 0.90
        VL("BrassHead%d" % j, [(-1.95, 0.0), (-1.95, 0.43), (-1.89, 0.43), (-1.87, 0.40), (-1.38, 0.40)], X, x=SX, mat="brass", segs=24)
        VL("ShellHull%d" % j, [(-1.38, 0.39), (0.62, 0.39), (0.72, 0.36), (0.78, 0.25), (0.80, 0.0)], X, x=SX, mat="shell_red", segs=24)

    marker("Handle", c, (0, 0, 0)); marker("End", c, (0, Y(21.62), Zc(0.0)), 0.05)
    groups = {"Receiver": ["Rcv"], "Bolt": ["Bolt"], "Barrel": ["Brl"], "Mag": ["Mag"], "Pump": ["Pump"], "Stock": ["Stock"],
              "Rubber": ["Rubber"], "Saddle": ["Saddle"], "Shell": ["Shell"], "Brass": ["Brass"], "Dark": ["Dark"],
              "Handle": ["Handle"], "End": ["End"]}
    if finish:
        return G["finish_hq"](c, groups, "Shotgun.fbx", sub=sub, size=size, bake=bake)
    ms = [o for o in c.objects if o.type == 'MESH']
    return {"objects": len(ms), "tris": G["tris"](ms), "left": [o.name for o in ms if o.name.startswith("t")]}
