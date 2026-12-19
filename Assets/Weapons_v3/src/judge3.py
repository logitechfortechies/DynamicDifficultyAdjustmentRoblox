# judge3 - Judge .410 / .45 Colt v3 (Dec 18 2026). The Dec 16 audit called the old Judge toy-like: a slab frame,
# a box grip and one flat grey. v3 is built the Magnum v3 way: a sculpted frame (side profile x chamfered
# front section x tapered plan), a long fluted 5-shot cylinder hung under the bore, a round 3" barrel with
# a ribbed top and a full ejector underlug, and three finishes that read apart at a glance:
# black nitride frame, polished stainless cylinder, checkered rosewood grip.
#
# Inches: X forward of the frame's rear face, Z above the bore axis, x toward the gun's LEFT.
# Groups (GunKit / WeaponJuice): Steel, Cylinder (turns), Hammer, Grip, Fiber (red sight rod -> Neon),
# Dark (bore), Handle (grip centre, 2.75" under the bore like the old Judge), End (muzzle).
import bpy, math
CNAME = "Judge"
K = 0.232
GX, GZ = -0.52, -2.75
CZ = -0.50                 # cylinder axis: top chamber lines up with the bore
CR = 0.86
CH = 0.50                  # chamber circle radius
MUZ = 7.45
C0, C1 = 1.20, 3.70        # cylinder rear / front (long .410 chambers)
FF = 4.30                  # frame front
HW = 0.70                  # frame half width


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    import kit3; kit3.add_kinds(G)
    E = G["ENV"]
    coll, clear_coll, marker = G["coll"], G["clear_coll"], G["marker"]
    cut, both, join, M = G["cut"], G["both"], G["join"], G["M"]
    c = coll(CNAME, G["W"])
    clear_coll(c)
    k = G["_kit"](c, K=K, GX=GX, GZ=GZ)
    S, F, P, L, RV, B, PIN, radial, u, Y, Zc, lin = k.S, k.F, k.P, k.L, k.RV, k.B, k.PIN, k.radial, k.u, k.Y, k.Zc, k.lin
    NI, PO, ST = "nitride", "polished", "steel"

    # ================================================================== frame
    fr = S("SteelFrame", [
        (0.45, 0.78, 0.30), (FF, 0.78, 0.03), (FF, -0.30, 0.02), (FF, -0.80, 0.10),
        (FF - 0.45, -1.22, 0.45), (2.80, -1.50, 0.35), (0.95, -1.58, 0.10), (0.70, -1.66, 0.10),
        (0.50, -1.78), (0.40, -1.92), (-0.55, -1.92), (-0.45, -1.30, 0.30), (-0.30, -0.60, 0.45),
        (-0.18, 0.15, 0.45), (0.02, 0.56, 0.40)], 2.0, mat=NI, bev=0.006, n=10)
    # front section: flat flanks that roll into a rounded top strap and a narrower grip tang
    both(fr, F("t", [(-HW, -2.3, 0.04), (HW, -2.3, 0.04), (HW, 0.30, 0.28), (0.40, 0.78, 0.16),
                     (-0.40, 0.78, 0.16), (-HW, 0.30, 0.28)], -1.2, FF + 0.2, n=8))
    both(fr, P("t", [(-HW, -0.70, 0.22), (HW, -0.70, 0.22), (HW, FF + 0.05, 0.04),
                     (-HW, FF + 0.05, 0.04)], -2.4, 1.4, n=8))
    cut(fr, L("t", [(C0 - 0.06, CR + 0.05), (C1 + 0.06, CR + 0.05)], Z=CZ, segs=60))         # cylinder bed
    cut(fr, B("t", (3.0, C1 - C0 + 0.12, 0.94), (C0 + C1) / 2, CZ + 0.47))                    # window, top strap above
    cut(fr, B("t", (0.36, 0.95, 1.80), 0.20, 0.55))                                           # hammer slot
    cut(fr, B("t", (0.34, 0.66, 0.50), 1.25, -1.58))                                          # trigger slot
    cut(fr, L("t", [(FF - 0.30, 0.25), (FF + 0.3, 0.25)], Z=0.0, segs=32))                   # barrel thread bore
    # side-plate line (right) and crane line (left): engraved grooves that break up the flat flanks
    sp = [(-0.08, 0.25), (1.05, 0.25), (1.10, -0.30), (1.10, -1.02), (2.40, -1.36), (2.40, -1.46),
          (-0.40, -1.46), (-0.30, -0.50)]
    cut(fr, E.sweep(G, "t", c, [(u(-HW), Y(X), Zc(Z)) for (X, Z) in sp], u(0.016), cyclic=True,
                    kind='POLY', res=2, bres=2))
    cr = [(C1 + 0.14, 0.40), (C1 + 0.14, -1.10), (FF - 0.12, -1.10)]
    cut(fr, E.sweep(G, "t", c, [(u(HW), Y(X), Zc(Z)) for (X, Z) in cr], u(0.016), kind='POLY', res=2, bres=2))
    L("SteelBushing", [(C0 - 0.12, 0.17), (C0 - 0.05, 0.13)], Z=CZ, mat=PO, segs=24)
    # top strap: sight groove ending in a rear-sight notch
    cut(fr, B("t", (0.10, FF - 0.9, 0.05), (0.9 + FF) / 2 - 0.1, 0.785))
    cut(fr, B("t", (0.12, 0.30, 0.20), 0.62, 0.80))

    # ================================================================== barrel: round, crowned, ribbed top, full underlug
    RV("SteelBarrel", [(FF - 0.10, 0.225), (FF - 0.10, 0.44), (MUZ - 0.10, 0.44), (MUZ, 0.39), (MUZ, 0.225)], mat=NI, segs=40)
    L("Dark", [(MUZ - 0.60, 0.226), (MUZ - 0.50, 0.226)], Z=0.0, mat="dark", bev=0.0, segs=24)
    rb = S("SteelRib", [(FF - 0.05, 0.30), (MUZ - 0.08, 0.30), (MUZ - 0.08, 0.53, 0.04), (FF - 0.05, 0.53, 0.04)], 0.30, mat=NI, bev=0.003)
    cut(rb, join([B("t", (0.5, 0.025, 0.04), X, 0.535) for X in [FF + 0.25 + i * 0.075 for i in range(int((MUZ - FF - 0.9) / 0.075))]]))
    L("SteelHousing", [(FF - 0.10, 0.23), (6.60, 0.23), (6.76, 0.19), (6.84, 0.11), (6.87, 0.0)], Z=CZ - 0.02, mat=NI, segs=28)
    S("SteelWeb", [(FF - 0.10, -0.22), (6.58, -0.22), (6.58, -0.32, 0.06), (6.38, -0.52), (FF - 0.10, -0.52)], 0.30, mat=NI)
    L("SteelRodTip", [(6.87, 0.07), (6.95, 0.07)], Z=CZ - 0.02, mat=PO, segs=16)

    # ================================================================== sights: ramp front with a red fibre rod
    fs = S("SteelSightF", [(MUZ - 0.75, 0.50), (MUZ - 0.12, 0.50), (MUZ - 0.12, 0.62, 0.04), (MUZ - 0.40, 0.86, 0.03),
                           (MUZ - 0.75, 0.86, 0.02)], 0.15, mat=NI, bev=0.002)
    cut(fs, L("t", [(MUZ - 0.80, 0.055), (MUZ - 0.08, 0.055)], Z=0.78))
    L("FiberRod", [(MUZ - 0.70, 0.052), (MUZ - 0.30, 0.052)], Z=0.78, mat="paint_red", segs=12, bev=0.0)

    # ================================================================== cylinder: 5 long chambers, 5 flutes
    cy = L("Cylinder", [(C0, 0.0), (C0, 0.72), (C0 + 0.06, 0.82), (C0 + 0.14, CR), (C1 - 0.22, CR),
                        (C1 - 0.10, 0.81), (C1, 0.71), (C1, 0.0)], Z=CZ, mat=PO, segs=56, bev=0.003)
    f0, f1 = C0 + 0.55, C1 - 0.32
    cut(cy, join([radial(L("t", [(f0, 0.0), (f0 + 0.015, 0.10), (f0 + 0.06, 0.17), (f0 + 0.12, 0.21), (f1 - 0.12, 0.21),
                                 (f1 - 0.06, 0.17), (f1 - 0.015, 0.10), (f1, 0.0)], Z=GZ, segs=18), 36 + 72 * i, CR + 0.10, CZ)
                  for i in range(5)]))
    cut(cy, join([radial(L("t", [(C1 - 0.30, 0.236), (C1 + 0.12, 0.236)], Z=GZ, segs=20), 72 * i, CH, CZ) for i in range(5)]))
    cut(cy, join([radial(B("t", (0.13, 0.20, 0.14), C0 + 0.30, GZ), 36 + 72 * i, CR, CZ) for i in range(5)]))
    for i in range(5):
        plug = L("CylinderPlug", [(C1 - 0.26, 0.237), (C1 - 0.22, 0.237)], Z=GZ, mat="dark", bev=0.0, segs=16)
        radial(plug, 72 * i, CH, CZ)
        plug.name = "CylinderPlug%d" % i
    L("CylinderPin", [(C1, 0.17), (C1 + 0.05, 0.15), (C1 + 0.07, 0.10)], Z=CZ, mat=PO, segs=24)
    L("CylinderRod", [(C1, 0.13), (FF - 0.08, 0.13)], Z=CZ, mat=PO, segs=20)

    # ================================================================== hammer and trigger: polished steel against the black frame
    hm = S("Hammer", [(0.55, -0.25), (0.62, 0.20, 0.08), (0.50, 0.58, 0.12), (0.20, 0.86, 0.18),
                      (-0.16, 1.00, 0.20), (-0.46, 1.06, 0.06), (-0.54, 0.95, 0.05), (-0.32, 0.82, 0.18),
                      (-0.04, 0.60, 0.22), (0.10, -0.25, 0.08)], 0.32, mat=ST, bev=0.003, n=8)
    both(hm, F("t", [(-0.16, -0.5), (0.16, -0.5), (0.16, 0.80, 0.06), (0.12, 1.05, 0.06),
                     (-0.12, 1.05, 0.06), (-0.16, 0.80, 0.06)], -0.7, 0.8))
    top = [(-0.54, 0.95), (-0.46, 1.06), (-0.16, 1.00), (0.20, 0.86)]
    cut(hm, join([B("t", (0.5, 0.022, 0.03), X, lin(top, X)) for X in [-0.38 + i * 0.06 for i in range(6)]]))
    S("SteelTrigger", [(1.05, -1.46), (1.47, -1.46), (1.45, -1.86, 0.12), (1.36, -2.26, 0.15),
                       (1.22, -2.42, 0.06), (1.11, -2.32, 0.08), (1.15, -1.94, 0.18)], 0.32, mat=ST, bev=0.004)
    gp = [(2.60, -1.48), (2.66, -1.95), (2.45, -2.44), (2.00, -2.68), (1.20, -2.68),
          (0.70, -2.48), (0.50, -2.08), (0.48, -1.68)]
    E.sweep(G, "SteelGuard", c, [(0.0, Y(X), Zc(Z)) for (X, Z) in gp], u(0.09), mat=NI, scale_x=2.0, res=10, bres=3)

    # ================================================================== controls, screws
    S("SteelLatch", [(0.50, -0.40), (1.00, -0.40, 0.05), (1.06, -0.12, 0.06), (0.54, -0.10, 0.05)],
      0.10, x=HW + 0.04, mat=M(NI, ribs=95.0), bev=0.002)
    for (X, Z) in ((0.10, -1.25), (2.05, -1.33), (0.40, -0.20)):
        s = PIN("SteelScrew", 0.085, 0.05, X, Z, x=-(HW + 0.005), mat=PO, segs=12)
        cut(s, B("t", (0.06, 0.16, 0.025), X, Z, x=-(HW + 0.04)))

    # ================================================================== grip: checkered rosewood, compact, finger swell
    def sm(a, b, x):
        q = min(1.0, max(0.0, (x - a) / (b - a)))
        return q * q * (3 - 2 * q)
    secs = []
    Z0, Z1 = -0.90, -4.55
    N = 40
    for i in range(N + 1):
        t = i / N
        Z = Z0 + (Z1 - Z0) * t
        g = max(0.0, (Z - -1.70) / (Z1 - -1.70))
        rear = -0.28 - 0.38 * (-0.90 - Z) - 0.15 * math.sin(math.pi * min(1.0, g * 1.1)) - 0.08 * sm(0.82, 1.0, g)
        e = sm(0.02, 0.12, g) * (1 - sm(0.70, 0.85, g))
        front = 0.62 - 0.36 * (-0.90 - Z) + 0.08 * math.cos(2 * math.pi * (g - 0.18) / 0.34) * e + 0.10 * sm(0.86, 1.0, g)
        hw = 0.74 + 0.09 * math.sin(math.pi * min(1.0, g * 1.3)) - 0.08 * g
        secs.append((Z, front, rear, hw))
    for (dz, s) in ((-0.05, 0.93), (-0.09, 0.78)):
        Z, f, r, w = secs[N][0] + dz, secs[N][1], secs[N][2], secs[N][3]
        mid = (f + r) / 2
        secs.append((Z, mid + (f - mid) * s, mid + (r - mid) * s, w * s))
    rings = [(Zc(Z), Y(f), Y(r), u(w), u(min(0.42, w * 0.68)), u(min(0.60, w * 0.88))) for (Z, f, r, w) in secs]
    gp_ = G["loft_plan"]("Grip", c, rings, n=7, mat=M("rosewood", checker=52.0), bev=0.004)
    cut(gp_, S("t", [(1.2, -2.05), (-1.4, -0.53), (-1.4, 1.2), (1.2, 1.2)], 3.0))     # slanted top edge
    # smooth (uncheckered) border band and a steel grip screw with escutcheon on each side
    for sx in (1, -1):
        PIN("SteelGripScrew", 0.10, 0.05, -0.45, -2.85, x=sx * 0.86, mat=PO, segs=14)

    marker("Handle", c, (0, 0, 0))
    marker("End", c, (0, Y(MUZ), Zc(0.0)), 0.05)
    groups = {"Steel": ["Steel"], "Cylinder": ["Cylinder"], "Hammer": ["Hammer"], "Grip": ["Grip"],
              "Fiber": ["Fiber"], "Dark": ["Dark"], "Handle": ["Handle"], "End": ["End"]}
    if finish:
        return G["finish_hq"](c, groups, "Judge.fbx", sub=sub, size=size, bake=bake)
    ms = [o for o in c.objects if o.type == 'MESH']
    return {"objects": len(ms), "tris": G["tris"](ms), "left": [o.name for o in ms if o.name.startswith("t")]}
