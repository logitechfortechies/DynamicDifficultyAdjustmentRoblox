# magnum3 - .44 Magnum v3 (Dec 16 2026). Heavy-frame satin stainless revolver with a full-length
# top shroud (three lightening ports showing the barrel), ejector-rod housing underneath, fluted
# 6-shot cylinder hung below the bore, black hammer/trigger, checkered target grip.
# Our own design; RE Requiem's big revolver is the mood reference only.
#
# Inches: X forward of the frame's rear face, Z above the bore axis, x toward the gun's LEFT.
# Groups (GunKit / WeaponJuice): Steel, Cylinder (turns on its axis), Hammer, Grip,
# Vents (red sight insert -> Neon), Dark (bore), Handle (grip centre, 2.9" under the bore), End (muzzle).
import bpy, math

K = 0.232
GX, GZ = -0.50, -2.90
CZ = -0.54
CR = 0.90
MUZ = 9.70
C0, C1 = 1.25, 3.10        # cylinder rear / front
FF = 3.70                  # frame front


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    E = G["ENV"]
    coll, clear_coll, marker = G["coll"], G["clear_coll"], G["marker"]
    cut, both, join, M = G["cut"], G["both"], G["join"], G["M"]
    c = coll("Magnum", G["W"])
    clear_coll(c)
    k = G["_kit"](c, K=K, GX=GX, GZ=GZ)
    S, F, P, L, B, PIN, radial, u, Y, Zc, lin = k.S, k.F, k.P, k.L, k.B, k.PIN, k.radial, k.u, k.Y, k.Zc, k.lin
    ST, BL, PO = "satin", "blued", "polished"

    # ================================================================== frame
    fr = S("SteelFrame", [
        (0.45, 0.78, 0.30), (FF, 0.78, 0.03), (FF, -0.30, 0.02), (FF, -0.85, 0.10),
        (FF - 0.40, -1.32, 0.50), (2.70, -1.60, 0.35), (0.95, -1.60, 0.10), (0.70, -1.68, 0.10),
        (0.50, -1.80), (0.40, -1.95), (-0.55, -1.95), (-0.45, -1.30, 0.30), (-0.30, -0.60, 0.45),
        (-0.18, 0.15, 0.45), (0.02, 0.56, 0.40)], 2.0, mat=ST, bev=0.006, n=10)
    both(fr, F("t", [(-0.72, -2.3, 0.04), (0.72, -2.3, 0.04), (0.72, 0.30, 0.25), (0.42, 0.78, 0.14),
                     (-0.42, 0.78, 0.14), (-0.72, 0.30, 0.25)], -1.2, FF + 0.2, n=8))
    both(fr, P("t", [(-0.72, -0.70, 0.22), (0.72, -0.70, 0.22), (0.72, FF + 0.05, 0.04),
                     (-0.72, FF + 0.05, 0.04)], -2.4, 1.4, n=8))
    cut(fr, L("t", [(C0 - 0.06, 0.95), (C1 + 0.06, 0.95)], Z=CZ, segs=60))      # cylinder bed
    cut(fr, B("t", (3.0, C1 - C0 + 0.12, 0.98), (C0 + C1) / 2, CZ + 0.49))       # window, top strap above
    cut(fr, B("t", (0.36, 0.95, 1.80), 0.20, 0.55))                              # hammer slot
    cut(fr, B("t", (0.34, 0.66, 0.50), 1.25, -1.62))                             # trigger slot
    # side-plate line (right) and crane line (left)
    sp = [(-0.08, 0.25), (1.05, 0.25), (1.10, -0.30), (1.10, -1.05), (2.30, -1.40), (2.30, -1.50),
          (-0.40, -1.50), (-0.30, -0.50)]
    cut(fr, E.sweep(G, "t", c, [(u(-0.72), Y(X), Zc(Z)) for (X, Z) in sp], u(0.016), cyclic=True,
                    kind='POLY', res=2, bres=2))
    cr = [(C1 + 0.14, 0.40), (C1 + 0.14, -1.18), (FF - 0.10, -1.18)]
    cut(fr, E.sweep(G, "t", c, [(u(0.72), Y(X), Zc(Z)) for (X, Z) in cr], u(0.016), kind='POLY', res=2, bres=2))
    L("SteelBushing", [(C0 - 0.12, 0.17), (C0 - 0.05, 0.13)], Z=0.0, mat=PO, segs=24)

    # ================================================================== top shroud with ports
    sh = S("SteelShroud", [(FF - 0.10, 0.78), (MUZ - 0.14, 0.78, 0.03), (MUZ, 0.62, 0.03), (MUZ, -0.18, 0.03),
                           (MUZ - 0.10, -0.30, 0.03), (FF - 0.10, -0.30)], 1.2, mat=ST, bev=0.005, n=8)
    both(sh, F("t", [(-0.30, 0.78, 0.08), (0.30, 0.78, 0.08), (0.42, 0.60, 0.05), (0.42, -0.18, 0.10),
                     (0.34, -0.30, 0.06), (-0.34, -0.30, 0.06), (-0.42, -0.18, 0.10), (-0.42, 0.60, 0.05)],
               FF - 0.2, MUZ + 0.2, n=8))
    for (X0, X1) in ((4.35, 5.40), (5.70, 6.75), (7.05, 8.10)):                     # lightening ports
        cut(sh, S("t", [(X0, -0.04, 0.22), (X1, -0.04, 0.22), (X1, 0.40, 0.22), (X0, 0.40, 0.22)], 2.0, n=10))
    cut(sh, L("t", [(MUZ - 0.8, 0.215), (MUZ + 0.3, 0.215)], Z=0.0, segs=32))       # bore
    cut(sh, L("t", [(MUZ - 0.06, 0.215), (MUZ + 0.05, 0.33)], Z=0.0, segs=32))      # recessed crown
    L("SteelTube", [(FF - 0.10, 0.30), (MUZ - 0.20, 0.30)], Z=0.0, mat=PO, segs=28)  # barrel seen through the ports
    L("Dark", [(MUZ - 0.62, 0.218), (MUZ - 0.52, 0.218)], Z=0.0, mat="dark", bev=0.0, segs=24)
    B("SteelRibTop", (0.40, 4.90, 0.014), 6.45, 0.782, mat=M(ST, ribs=55.0), bev=0.001)

    # ================================================================== ejector-rod housing under the shroud
    L("SteelHousing", [(FF - 0.10, 0.24), (8.50, 0.24), (8.65, 0.21), (8.74, 0.13), (8.77, 0.0)], Z=CZ, mat=ST, segs=28)
    S("SteelWeb", [(FF - 0.10, -0.26), (8.48, -0.26), (8.48, -0.36, 0.06), (8.28, -0.56), (FF - 0.10, -0.56)], 0.30, mat=ST)

    # ================================================================== sights
    sr = S("SteelSightR", [(0.42, 0.76), (1.20, 0.76), (1.20, 0.84, 0.04), (0.86, 0.93, 0.06),
                           (0.50, 1.03, 0.04), (0.42, 1.03, 0.02)], 0.46, mat=BL, bev=0.003)
    both(sr, F("t", [(-0.23, 0.72), (0.23, 0.72), (0.23, 0.97, 0.05), (0.16, 1.06, 0.04),
                     (-0.16, 1.06, 0.04), (-0.23, 0.97, 0.05)], 0.3, 1.4))
    cut(sr, B("t", (0.11, 0.30, 0.16), 0.48, 1.01))
    PIN("SteelSightScrew", 0.05, 0.10, 0.78, 0.86, x=-0.24, mat=PO)
    S("SteelSightF", [(MUZ - 0.62, 0.76), (MUZ - 0.16, 0.76), (MUZ - 0.16, 0.82, 0.04), (MUZ - 0.50, 1.04, 0.03),
                      (MUZ - 0.62, 1.04, 0.02)], 0.13, mat=BL, bev=0.002)
    B("Vents", (0.136, 0.06, 0.16), MUZ - 0.60, 0.94, mat="paint_red", bev=0.0)

    # ================================================================== cylinder
    cy = L("Cylinder", [(C0, 0.0), (C0, 0.76), (C0 + 0.06, 0.87), (C0 + 0.14, CR), (C1 - 0.22, CR),
                        (C1 - 0.10, 0.86), (C1, 0.76), (C1, 0.0)], Z=CZ, mat=PO, segs=48, bev=0.003)
    f0, f1 = C0 + 0.50, C1 - 0.26
    cut(cy, join([radial(L("t", [(f0, 0.0), (f0 + 0.015, 0.10), (f0 + 0.06, 0.17), (f0 + 0.12, 0.21), (f1 - 0.12, 0.21),
                                 (f1 - 0.06, 0.17), (f1 - 0.015, 0.10), (f1, 0.0)], Z=GZ, segs=18), 30 + 60 * i, CR + 0.10, CZ)
                  for i in range(6)]))
    cut(cy, join([radial(L("t", [(C1 - 0.26, 0.235), (C1 + 0.12, 0.235)], Z=GZ, segs=18), 60 * i, 0.54, CZ) for i in range(6)]))
    cut(cy, join([radial(B("t", (0.13, 0.20, 0.14), C0 + 0.30, GZ), 30 + 60 * i, CR, CZ) for i in range(6)]))
    for i in range(6):
        plug = L("CylinderPlug", [(C1 - 0.22, 0.236), (C1 - 0.18, 0.236)], Z=GZ, mat="dark", bev=0.0, segs=16)
        radial(plug, 60 * i, 0.54, CZ)
        plug.name = "CylinderPlug%d" % i
    L("CylinderPin", [(C1, 0.17), (C1 + 0.05, 0.15), (C1 + 0.07, 0.10)], Z=CZ, mat=PO, segs=24)
    L("CylinderRod", [(C1, 0.13), (FF - 0.08, 0.13)], Z=CZ, mat=PO, segs=20)

    # ================================================================== hammer (black)
    hm = S("Hammer", [(0.55, -0.25), (0.62, 0.20, 0.08), (0.50, 0.58, 0.12), (0.20, 0.86, 0.18),
                      (-0.16, 1.00, 0.20), (-0.48, 1.08, 0.06), (-0.56, 0.97, 0.05), (-0.32, 0.84, 0.18),
                      (-0.04, 0.60, 0.22), (0.10, -0.25, 0.08)], 0.32, mat=BL, bev=0.003, n=8)
    both(hm, F("t", [(-0.16, -0.5), (0.16, -0.5), (0.16, 0.80, 0.06), (0.12, 1.05, 0.06),
                     (-0.12, 1.05, 0.06), (-0.16, 0.80, 0.06)], -0.7, 0.8))
    top = [(-0.56, 0.97), (-0.48, 1.08), (-0.16, 1.00), (0.20, 0.86)]
    cut(hm, join([B("t", (0.5, 0.022, 0.03), X, lin(top, X)) for X in [-0.40 + i * 0.06 for i in range(6)]]))

    # ================================================================== trigger (black) and guard
    S("SteelTrigger", [(1.05, -1.48), (1.47, -1.48), (1.45, -1.88, 0.12), (1.36, -2.30, 0.15),
                       (1.22, -2.46, 0.06), (1.11, -2.36, 0.08), (1.15, -1.96, 0.18)], 0.32, mat=BL, bev=0.004)
    gp = [(2.55, -1.56), (2.62, -2.00), (2.42, -2.48), (1.98, -2.72), (1.20, -2.72),
          (0.70, -2.52), (0.50, -2.12), (0.48, -1.70)]
    E.sweep(G, "SteelGuard", c, [(0.0, Y(X), Zc(Z)) for (X, Z) in gp], u(0.09), mat=ST, scale_x=2.0, res=10, bres=3)

    # ================================================================== controls, screws
    S("SteelLatch", [(0.50, -0.40), (1.00, -0.40, 0.05), (1.06, -0.12, 0.06), (0.54, -0.10, 0.05)],
      0.10, x=0.76, mat=M(BL, ribs=95.0), bev=0.002)
    for (X, Z) in ((0.10, -1.25), (2.00, -1.38), (0.40, -0.20)):
        s = PIN("SteelScrew", 0.085, 0.05, X, Z, x=-0.725, mat=PO, segs=12)
        cut(s, B("t", (0.06, 0.16, 0.025), X, Z, x=-0.76))

    # ================================================================== grip: checkered target grip
    def sm(a, b, x):
        q = min(1.0, max(0.0, (x - a) / (b - a)))
        return q * q * (3 - 2 * q)
    secs = []
    # lofted from above the frame and trimmed on a slant below, so the rubber wraps up the backstrap
    Z0, Z1 = -0.90, -5.15
    N = 44
    for i in range(N + 1):
        t = i / N
        Z = Z0 + (Z1 - Z0) * t
        g = max(0.0, (Z - -1.70) / (Z1 - -1.70))              # 0 at the trigger-guard line, 1 at the butt
        rear = -0.28 - 0.38 * (-0.90 - Z) - 0.16 * math.sin(math.pi * min(1.0, g * 1.1)) - 0.10 * sm(0.82, 1.0, g)
        e = sm(0.02, 0.10, g) * (1 - sm(0.80, 0.90, g))
        front = 0.62 - 0.37 * (-0.90 - Z) + 0.09 * math.cos(2 * math.pi * (g - 0.14) / 0.25) * e + 0.12 * sm(0.86, 1.0, g)
        hw = 0.78 + 0.09 * math.sin(math.pi * min(1.0, g * 1.4)) - 0.10 * g
        secs.append((Z, front, rear, hw))
    for (dz, s) in ((-0.05, 0.93), (-0.09, 0.78)):                                    # rounded bottom edge
        Z, f, r, w = secs[N][0] + dz, secs[N][1], secs[N][2], secs[N][3]
        mid = (f + r) / 2
        secs.append((Z, mid + (f - mid) * s, mid + (r - mid) * s, w * s))
    rings = [(Zc(Z), Y(f), Y(r), u(w), u(min(0.44, w * 0.70)), u(min(0.62, w * 0.90))) for (Z, f, r, w) in secs]
    gp_ = G["loft_plan"]("Grip", c, rings, n=7, mat=M("rubber_hogue", checker=26.0), bev=0.004)
    cut(gp_, S("t", [(1.2, -2.05), (-1.4, -0.53), (-1.4, 1.2), (1.2, 1.2)], 3.0))   # slanted top edge

    marker("Handle", c, (0, 0, 0))
    marker("End", c, (0, Y(MUZ), Zc(0.0)), 0.05)
    groups = {"Steel": ["Steel"], "Cylinder": ["Cylinder"], "Hammer": ["Hammer"], "Grip": ["Grip"],
              "Vents": ["Vents"], "Dark": ["Dark"], "Handle": ["Handle"], "End": ["End"]}
    if finish:
        return G["finish_hq"](c, groups, "Magnum.fbx", sub=sub, size=size, bake=bake)
    ms = [o for o in c.objects if o.type == 'MESH']
    return {"objects": len(ms), "tris": G["tris"](ms), "left": [o.name for o in ms if o.name.startswith("t")]}
