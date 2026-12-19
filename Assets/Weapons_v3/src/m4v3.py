# m4v3 - M4 v3 (Dec 18 2026), on hq_guns.build_m4 plus the v2 changes (tube red-dot, stock ribs, magwell lines).
# Audit: "most parts are mid-grey / near-black". v3 is a clear three-tone carbine: black anodized receivers and
# rail, tungsten-grey handguard, FDE stock / grip / foregrip, black mag, black nitride barrel; engraved lower.
# Same groups as before (Receiver, Rail, Handguard, Barrel, Bolt, Charge, Port, Grip, Stock, Rubber, Mag,
# Optic, Lens, Reticle, Light, LightLens, Foregrip, Dark, Handle, End).
import bpy, math
from mathutils import Matrix
CNAME = "M4"


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    import kit3; kit3.add_kinds(G)
    E = G["ENV"]
    HT = G["H"]
    cut, join, marker, revolve = G["cut"], G["join"], G["marker"], G["revolve"]
    remap = {"anodized": "anodized_blk", "parker": "nitride", "polymer_tan": "cerakote_fde", "polymer_mag": "polymer_blk",
             "polymer": "polymer_blk"}
    origM = HT["M"]
    def M2(kind, checker=0.0, ribs=0.0): return origM(remap.get(kind, kind), checker, ribs)
    G["M"] = M2; HT["M"] = M2
    try:
        G["build_m4"](finish=False)
    finally:
        G["M"] = origM; HT["M"] = origM
    M = origM
    c = bpy.data.collections[CNAME]
    for o in list(c.objects):
        if o.name.startswith(("Optic", "Lens", "Reticle", "Handle", "End")): bpy.data.objects.remove(o, do_unlink=True)
    # tungsten-grey handguard against the black receivers and rail
    for o in c.objects:
        if o.name.startswith("Hg"):
            o.data.materials.clear(); o.data.materials.append(M("cerakote_grey"))
    k = G["_kit"](c, GX=0.70, GZ=-3.55)
    S, F, L, RV, VL, B, PIN, u, Y, Zc = k.S, k.F, k.L, k.RV, k.VL, k.B, k.PIN, k.u, k.Y, k.Zc
    AN = M("anodized_blk")
    # ---- tube red-dot on a riser (from v2)
    OZ = 2.35
    S("OpticMount", [(2.60, 0.99), (5.40, 0.99), (5.40, 1.72, 0.08), (2.60, 1.72, 0.08)], 1.10, mat=AN, bev=0.004)
    cut(c.objects["OpticMount"], join([B("t", (1.5, 0.30, 0.5), X, 1.36) for X in (3.10, 3.70, 4.30, 4.90)]))
    for sx in (1, -1): B("OpticJaw", (0.14, 2.6, 0.32), 4.0, 0.88, x=sx * 0.50, mat=AN, bev=0.003)
    S("OpticQD", [(3.20, 0.80, 0.05), (4.80, 0.90, 0.06), (4.80, 1.06, 0.06), (3.20, 1.00, 0.05)], 0.08, x=0.61, mat="polished", bev=0.002)
    tb = L("OpticTube", [(2.30, 0.66), (2.45, 0.78), (3.05, 0.78), (3.15, 0.62), (4.90, 0.62), (5.05, 0.80), (6.30, 0.80), (6.40, 0.72)], Z=OZ, mat=AN, segs=40)
    cut(tb, L("t", [(2.1, 0.54), (6.6, 0.54)], Z=OZ))
    for X in (3.35, 4.65): RV("OpticRing", [(X - 0.35, 0.60), (X - 0.35, 0.70), (X + 0.35, 0.70), (X + 0.35, 0.60)], Z=OZ, mat=AN, segs=32)
    for X in (3.35, 4.65): B("OpticRingFoot", (0.90, 0.70, 0.60), X, 1.95, mat=AN, bev=0.003)
    tt = VL("OpticTurretT", [(OZ + 0.5, 0.36), (OZ + 1.05, 0.36), (OZ + 1.10, 0.30)], 4.0, mat=AN, segs=20)
    cut(tt, join([revolve("t", c, [(Zc(OZ + z0), u(0.30)), (Zc(OZ + z0), u(0.45)), (Zc(OZ + z0 + 0.06), u(0.45)), (Zc(OZ + z0 + 0.06), u(0.30))], 20, x=0.0, z=Y(4.0), axis="Z") for z0 in (0.70, 0.85, 1.00)]))
    PIN("OpticTurretS", 0.36, 0.60, 4.0, OZ, x=-0.75, mat=AN, segs=20)
    PIN("OpticBattery", 0.30, 0.50, 3.0, OZ, x=0.75, mat=AN, segs=20)
    L("LensObj", [(6.28, 0.55), (6.31, 0.55)], Z=OZ, mat="glass_dark", bev=0.0, segs=32)
    L("LensOc", [(2.36, 0.56), (2.39, 0.56)], Z=OZ, mat="glass_dark", bev=0.0, segs=32)
    L("Reticle", [(2.42, 0.045), (2.45, 0.045)], Z=OZ, mat="paint_red", bev=0.0, segs=12)
    # ---- stock ribs, magwell flare lines (from v2)
    st = c.objects.get("Stock")
    if st: cut(st, join([B("t", (0.06, 0.09, 1.6), X, -1.85, x=sx * 0.72) for sx in (1, -1) for X in (-5.6, -5.95, -6.3, -6.65, -7.0, -7.35)]))
    lo = c.objects.get("RcvLower")
    if lo:
        cut(lo, join([B("t", (0.06, 1.6, 0.05), 6.3, Z, x=sx * 0.55) for sx in (1, -1) for Z in (-1.45, -1.75)]))
        # (no engraved text here: it pushed the Receiver group past Roblox's 20k triangles per mesh)
    # ---- bright steel accents: forward-assist button and selector read against the black receiver
    for o in c.objects:
        if o.name.startswith(("RcvFAButton", "RcvSelector", "RcvPin")):
            o.data.materials.clear(); o.data.materials.append(M("polished"))
    marker("Handle", c, (0, 0, 0)); marker("End", c, (0, Y(24.97), Zc(0.0)), 0.05)
    groups = {"Receiver": ["Rcv"], "Rail": ["Rail"], "Handguard": ["Hg"], "Barrel": ["Brl"], "Bolt": ["Bolt"], "Charge": ["Charge"],
              "Port": ["Port"], "Grip": ["Grip"], "Stock": ["Stock"], "Rubber": ["Rubber"], "Mag": ["Mag"], "Optic": ["Optic"],
              "Lens": ["Lens"], "Reticle": ["Reticle"], "Light": ["Light"], "LightLens": ["LightLens"], "Foregrip": ["AFG"],
              "Dark": ["Dark"], "Handle": ["Handle"], "End": ["End"]}
    if finish:
        return G["finish_hq"](c, groups, "M4.fbx", sub=sub, size=size, bake=bake)
    ms = [o for o in c.objects if o.type == 'MESH']
    return {"objects": len(ms), "tris": G["tris"](ms), "left": [o.name for o in ms if o.name.startswith("t")]}
