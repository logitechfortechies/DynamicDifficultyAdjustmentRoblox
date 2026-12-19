# rifle3 - bolt-action hunting rifle v3 (Dec 18 2026), reworked from hq_guns2.build_rifle.
# Audit: dull walnut and dull blued steel at similar values. v3: oiled figured walnut with checkered panels,
# an ebony forend tip and grip cap with white-line spacers, deep polished bluing, a gold trigger, a black
# scope, an engraved receiver. Same groups and Handle: Steel, Bolt, Wood, Rubber, Scope, Lens, Dark.
import bpy, math
from mathutils import Matrix
CNAME = "HuntingRifle"


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    import kit3; kit3.add_kinds(G)
    E = G["ENV"]
    coll, clear_coll, marker = G["coll"], G["clear_coll"], G["marker"]
    cut, both, join, M, lathe, revolve = G["cut"], G["both"], G["join"], G["M"], G["lathe"], G["revolve"]
    c = coll(CNAME, G["W"]); clear_coll(c)
    k = G["_kit"](c, GX=-2.6, GZ=-2.4)
    S, F, L, RV, VL, B, PIN, radial, u, Y, Zc, lin = k.S, k.F, k.L, k.RV, k.VL, k.B, k.PIN, k.radial, k.u, k.Y, k.Zc, k.lin
    BL, WOOD, SC = "blued_deep", "walnut_fig", "anodized_blk"

    # ---- receiver: round-top action, ejection port, bolt raceway, recoil lug, scope bases
    rc = L("SteelReceiver", [(0.0, 0.66), (8.6, 0.66)], mat=BL, segs=40)
    both(rc, F("t", [(-0.70, -0.55), (0.70, -0.55), (0.70, 0.75), (-0.70, 0.75)], -0.5, 9.0))
    cut(rc, B("t", (0.90, 2.80, 0.90), 3.40, 0.35, x=-0.55))
    cut(rc, L("t", [(-0.5, 0.43), (9.0, 0.43)]))
    tx = E.text_mesh(G, "t", c, "TLN  MODEL 70   .308 WIN", u(0.15), u(0.05))
    tx.matrix_world = Matrix(((0, 0, 1, u(0.66)), (1, 0, 0, Y(5.6)), (0, 1, 0, Zc(-0.05)), (0, 0, 0, 1)))
    cut(rc, tx)
    B("SteelLug", (1.0, 0.30, 0.50), 8.2, -0.85, mat=BL, bev=0.002)
    for X in (1.2, 6.8): B("SteelBase", (0.80, 1.20, 0.26), X, 0.76, mat=BL, bev=0.003)
    tg = S("SteelGuard", [(0.8, -1.60), (3.2, -1.60), (3.2, -2.30, 0.10), (2.95, -2.75, 0.30), (1.05, -2.75, 0.25), (0.8, -2.30, 0.12)], 0.46, mat=BL, bev=0.004)
    cut(tg, S("t", [(1.05, -1.55), (2.95, -1.55), (2.95, -2.25, 0.08), (2.72, -2.50, 0.18), (1.28, -2.50, 0.18), (1.05, -2.25, 0.10)], 1.0))
    S("SteelPlate", [(3.1, -1.65), (7.2, -1.65), (7.2, -1.90, 0.06), (3.1, -1.90, 0.06)], 0.95, mat=BL, bev=0.003)
    PIN("SteelPlateScrew", 0.10, 0.04, 6.85, -1.92, mat="polished", segs=12)
    S("SteelTrigger", [(1.85, -1.60), (2.15, -1.60), (2.22, -1.90, 0.08), (2.28, -2.25, 0.10), (2.18, -2.32, 0.04), (2.04, -2.20, 0.08), (1.93, -1.90, 0.10)], 0.24, mat="tin_gold", bev=0.003)
    S("SteelSafety", [(0.25, 0.30), (0.95, 0.30, 0.05), (1.00, 0.55, 0.06), (0.30, 0.55, 0.06)], 0.14, x=-0.40, mat="polished", bev=0.002)

    # ---- bolt: bright, jewelled body, bent handle with a ball knob (right side)
    L("Bolt", [(-1.60, 0.30), (-1.45, 0.42), (-0.10, 0.42), (0.00, 0.40), (8.0, 0.40)], mat="polished", segs=32)
    cut(c.objects["Bolt"], join([B("t", (0.9, 0.06, 0.3), 2.2 + i * 0.5, 0.42) for i in range(4)]))
    PIN("BoltRoot", 0.24, 0.70, 2.85, 0.05, x=-0.75, mat="polished", segs=20)
    stem = lathe("BoltStem", c, [(0.0, u(0.20)), (u(-1.45), u(0.20)), (u(-1.55), u(0.13)), (u(-1.70), u(0.32)), (u(-2.00), u(0.42)), (u(-2.32), u(0.32)), (u(-2.48), u(0.08))], 24, x=0.0, z=0.0, axis="X", mat="polished", bev=0.002)
    stem.location = (u(-1.0), Y(2.85), Zc(0.05))
    stem.rotation_euler = (0.0, math.radians(-38.0), 0.0)

    # ---- barrel: tapered sporter contour, crowned muzzle
    L("SteelBarrel", [(8.6, 0.50), (10.5, 0.50), (11.0, 0.42), (22.0, 0.36), (30.5, 0.30)], mat=BL, segs=36)
    RV("SteelCrown", [(30.45, 0.15), (30.45, 0.30), (30.62, 0.26), (30.62, 0.15)], mat=BL, segs=36)
    L("DarkBore", [(30.5, 0.148), (30.64, 0.148)], mat="dark", bev=0.0, segs=20)

    # ---- stock: Monte Carlo figured walnut with an ebony forend tip and grip cap
    st = [21.5, 20.5, 19.0, 17.0, 15.0, 13.0, 11.0, 9.5, 8.6, 7.5, 6.0, 4.0, 2.0, 0.8, 0.0, -0.6, -1.2, -1.8, -2.4, -3.0, -3.6, -4.2, -4.8, -5.4, -6.2, -7.2, -8.4, -9.6, -10.8, -12.0, -12.8]
    top = [(22.4, -0.25), (19.0, -0.30), (9.0, -0.38), (8.6, -0.45), (0.0, -0.60), (-0.6, -0.55), (-1.8, -0.35), (-3.0, -0.10), (-5.0, 0.15), (-7.0, 0.25), (-8.0, 0.22), (-12.8, 0.05)]
    bot = [(22.4, -1.15), (21.5, -1.25), (19.0, -1.45), (12.0, -1.70), (8.6, -1.80), (3.0, -1.70), (0.8, -1.95), (0.0, -2.30), (-0.6, -2.75), (-1.2, -3.20), (-1.8, -3.60), (-2.4, -3.90), (-3.0, -4.05), (-3.6, -4.05), (-4.2, -3.90), (-4.8, -3.75), (-5.4, -3.75), (-6.2, -3.95), (-7.2, -4.30), (-8.4, -4.70), (-9.6, -5.10), (-10.8, -5.45), (-12.0, -5.75), (-12.8, -5.90)]
    hw = [(22.4, 0.50), (21.5, 0.55), (19.0, 0.72), (12.0, 0.80), (8.6, 0.84), (3.0, 0.86), (0.0, 0.80), (-1.8, 0.70), (-3.6, 0.66), (-5.4, 0.72), (-8.0, 0.80), (-12.8, 0.80)]
    stock = k.loft_x("Wood", st, top, bot, hw, rad=0.42, mat=WOOD, bev=0.005, n=5)
    cut(stock, L("t", [(8.0, 0.56), (23.0, 0.56)]))
    cut(stock, L("t", [(-0.5, 0.70), (8.8, 0.70)]))
    cut(stock, B("t", (2.0, 7.0, 0.5), 4.0, -1.55))
    spf = k.loft_x("WoodSpacerF", [21.5, 21.58], top, bot, hw, rad=0.42, mat="plastic_white", bev=0.001, n=5)
    cut(spf, L("t", [(21.0, 0.56), (23.0, 0.56)]))
    tip = k.loft_x("WoodTip", [21.58, 21.9, 22.2, 22.35, 22.42], top, bot, [(21.58, 0.55), (22.2, 0.52), (22.42, 0.44)], rad=0.42, mat="ebony", bev=0.004, n=5)
    cut(tip, L("t", [(21.0, 0.56), (23.0, 0.56)]))
    S("WoodCheek", [(-4.2, 0.10, 0.4), (-10.8, 0.05, 0.6), (-10.8, -2.60, 0.8), (-4.6, -2.00, 0.8)], 0.30, x=0.78, mat=WOOD, bev=0.006)
    CHK = M(WOOD, checker=48.0)
    for sx in (1, -1):
        S("WoodChkWrist", [(-1.2, -1.2, 0.3), (-4.0, -1.5, 0.3), (-4.4, -3.4, 0.3), (-1.4, -2.8, 0.3)], 0.06, x=sx * lin(hw, -2.8), mat=CHK, bev=0.001)
        S("WoodChkFore", [(11.0, -0.6, 0.3), (18.0, -0.5, 0.3), (18.0, -1.25, 0.3), (11.0, -1.40, 0.3)], 0.06, x=sx * lin(hw, 14.5), mat=CHK, bev=0.001)
    # grip cap: white spacer + ebony cap
    B("WoodGripSpacer", (0.92, 0.62, 0.04), -3.3, -4.07, mat="plastic_white", bev=0.001)
    B("WoodGripCap", (0.90, 0.60, 0.10), -3.3, -4.14, mat="ebony", bev=0.003)
    # recoil pad with a white-line spacer
    k.loft_x("RubberSpacer", [-12.75, -12.86], [(-12.75, 0.05), (-12.86, 0.05)], [(-12.75, -5.90), (-12.86, -5.92)], [(-12.75, 0.80), (-12.86, 0.81)], rad=0.42, mat="plastic_white", bev=0.001)
    pad = k.loft_x("Rubber", [-12.84, -13.3, -13.65, -13.75], [(-12.84, 0.05), (-13.75, -0.05)], [(-12.84, -5.92), (-13.75, -5.80)], [(-12.84, 0.81), (-13.3, 0.82), (-13.75, 0.74)], rad=0.42, mat="rubber", bev=0.003)
    cut(pad, join([B("t", (2.0, 0.30, 0.08), -13.7, -0.6 - i * 0.42) for i in range(12)]))
    PIN("SteelStudF", 0.10, 0.14, 17.0, -1.62, mat="polished", segs=12)
    PIN("SteelStudR", 0.10, 0.14, -10.0, -5.30, mat="polished", segs=12)

    # ---- scope: black, polished ring screws, gold power ring index
    SZ = 1.75
    L("Scope", [(-2.2, 0.72), (-1.9, 0.78), (-0.2, 0.78), (0.3, 0.52), (7.0, 0.52), (8.2, 0.98), (11.3, 0.98), (11.5, 0.90)], Z=SZ, mat=SC, segs=40)
    cut(c.objects["Scope"], L("t", [(10.6, 0.86), (11.6, 0.86)], Z=SZ))
    cut(c.objects["Scope"], L("t", [(-2.4, 0.62), (-1.9, 0.62)], Z=SZ))
    tt = VL("ScopeTurretT", [(SZ, 0.46), (SZ + 0.90, 0.46), (SZ + 0.95, 0.40)], 3.6, mat=SC, segs=24)
    cut(tt, join([revolve("t", c, [(Zc(SZ + z0), u(0.40)), (Zc(SZ + z0), u(0.55)), (Zc(SZ + z0 + 0.06), u(0.55)), (Zc(SZ + z0 + 0.06), u(0.40))], 24, x=0.0, z=Y(3.6), axis="Z") for z0 in (0.45, 0.60, 0.75)]))
    ts = PIN("ScopeTurretS", 0.46, 0.95, 3.6, SZ, x=-0.45, mat=SC, segs=24)
    cut(ts, join([revolve("t", c, [(u(x0), u(0.40)), (u(x0), u(0.55)), (u(x0 - 0.06), u(0.55)), (u(x0 - 0.06), u(0.40))], 24, x=Y(3.6), z=Zc(SZ), axis="X") for x0 in (-0.50, -0.65, -0.80)]))
    L("ScopePower", [(-0.15, 0.82), (0.45, 0.82)], Z=SZ, mat=SC, segs=32)
    L("ScopeIndex", [(0.46, 0.80), (0.52, 0.80)], Z=SZ, mat="tin_gold", segs=32)
    for X in (1.2, 6.8):
        RV("ScopeRing", [(X - 0.42, 0.52), (X - 0.42, 0.68), (X + 0.42, 0.68), (X + 0.42, 0.52)], Z=SZ, mat=SC, segs=32)
        B("ScopeRingFoot", (0.90, 0.84, 0.75), X, 1.25, mat=SC, bev=0.003)
        for sx in (1, -1): PIN("ScopeRingScrew", 0.07, 0.10, X, SZ + 0.2, x=sx * 0.62, mat="polished", segs=10)
    L("LensObj", [(11.45, 0.85), (11.48, 0.85)], Z=SZ, mat="glass_dark", bev=0.0, segs=32)
    L("LensOc", [(-2.18, 0.60), (-2.15, 0.60)], Z=SZ, mat="glass_dark", bev=0.0, segs=32)

    marker("Handle", c, (0, 0, 0)); marker("End", c, (0, Y(30.64), Zc(0.0)), 0.05)
    groups = {"Steel": ["Steel"], "Bolt": ["Bolt"], "Wood": ["Wood"], "Rubber": ["Rubber"], "Scope": ["Scope"], "Lens": ["Lens"],
              "Dark": ["Dark"], "Handle": ["Handle"], "End": ["End"]}
    if finish:
        return G["finish_hq"](c, groups, "HuntingRifle.fbx", sub=sub, size=size, bake=bake)
    ms = [o for o in c.objects if o.type == 'MESH']
    return {"objects": len(ms), "tris": G["tris"](ms), "left": [o.name for o in ms if o.name.startswith("t")]}
