# katana3 - katana (admin weapon, Dec 23 2026). Our own mesh, inches along the sword: X from the pommel toward the tip,
# Z up = back of the blade, edge down (it curves up toward the tip). Dark polished steel with a bright wavy temper line,
# brass collar, black iron guard with a cut-out wave, black silk wrap over pale ray skin, brass fittings, red cord.
# Groups: Blade, Edge, Collar, Guard, Grip, Skin, Fittings, Cord, Handle, End.
import bpy, math
from mathutils import Vector
CNAME = "Katana"


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    import kit3; K = kit3.add_kinds(G)
    K["blade_ji"] = dict(base=(0.200, 0.208, 0.225), wear=(0.50, 0.51, 0.53), metal=1, rough=0.20, scratch=0.22, patch=0.15, grain=0.18, edge=0.5)
    K["blade_ha"] = dict(base=(0.66, 0.67, 0.68), wear=(0.86, 0.87, 0.88), metal=1, rough=0.27, scratch=0.18, patch=0.1, edge=0.5)
    K["iron_guard"] = dict(base=(0.026, 0.023, 0.022), wear=(0.22, 0.17, 0.12), metal=1, rough=0.58, mottle=0.7, scratch=0.2, patch=0.6)
    K["ito_black"] = dict(base=(0.020, 0.020, 0.024), wear=(0.075, 0.075, 0.085), metal=0, rough=0.86, weave=1.0, edge=0.45)
    K["same"] = dict(base=(0.47, 0.44, 0.36), wear=(0.72, 0.69, 0.60), metal=0, rough=0.55, stipple=1.0, edge=0.4)
    K["cord_red"] = dict(base=(0.24, 0.018, 0.016), wear=(0.40, 0.08, 0.06), metal=0, rough=0.85, weave=1.0, edge=0.3)
    E = G["ENV"]
    coll, clear_coll, marker, prism, rpoly, loft_rings = G["coll"], G["clear_coll"], G["marker"], G["prism"], G["rpoly"], G["loft_rings"]
    cut, both, fuse, join, M = G["cut"], G["both"], G["fuse"], G["join"], G["M"]
    c = coll(CNAME, G["W"]); clear_coll(c)
    k = G["_kit"](c, GX=8.4, GZ=0.0)
    S, F, L, RV, B, PIN, u, Y, Zc, lin = k.S, k.F, k.L, k.RV, k.B, k.PIN, k.u, k.Y, k.Zc, k.lin
    X0, X1 = 11.05, 39.6                                             # guard face, tip

    def sori(X):                                                     # the curve of the whole sword, deepest near the guard end
        t = (X - 11.0) / 28.6
        return 1.70 * t ** 1.75 if t > 0 else 0.10 * (t * 2.4) ** 2
    width = [(11.05, 1.22), (14, 1.19), (24, 1.05), (33, 0.93), (36.8, 0.88), (39.6, 0.0)]
    thick = [(11.05, 0.285), (24, 0.245), (36.8, 0.18), (38.8, 0.11), (39.6, 0.015)]

    def back(X): return sori(X) + (0.0 if X < 36.8 else -0.86 * ((X - 36.8) / 2.8) ** 2.4)

    def edgez(X):
        if X < 36.6: return sori(X) - lin(width, X)
        t = (X - 36.6) / 3.0
        return sori(X) - lin(width, 36.6) * (1 - t ** 2.1) + (back(39.6) - sori(39.6)) * t ** 2.1

    def rings(pr, zfrom=None):
        out = []
        xs = [X0 + (36.6 - X0) * i / 46 for i in range(47)] + [36.9, 37.2, 37.5, 37.8, 38.1, 38.4, 38.7, 38.95, 39.2, 39.4, 39.54]
        for X in xs:
            zb, ze = back(X), edgez(X)
            t = lin(thick, X)
            zr = zb - (zb - ze) * 0.30                                # ridge line
            zm = zb + 0.035 * min(1, t / 0.2)                         # peaked back
            pts = [(0.0, zm), (t * 0.40, zb), (t / 2 + pr, zr), (t * 0.20 + pr, zr + (ze - zr) * 0.72), (0.010 + pr, ze), (-0.010 - pr, ze), (-t * 0.20 - pr, zr + (ze - zr) * 0.72), (-t / 2 - pr, zr), (-t * 0.40, zb)]
            out.append([(u(px), Y(X), Zc(pz)) for px, pz in pts])
        return out
    bl = loft_rings("Blade", c, rings(0.0), mat="blade_ji", bev=0.0008)
    # groove near the back, with a companion scratch line
    for sx in (1, -1):
        top = [(X, back(X) - 0.115) for X in [12.6 + 0.9 * i for i in range(19)]]
        low = [(X, back(X) - 0.245) for X in reversed([12.6 + 0.9 * i for i in range(19)])]
        cut(bl, S("t", top + low, 0.07, x=sx * 0.150, n=2))
    # temper line: the lower part of the blade again, a hair proud, cut along a wave
    ed = loft_rings("Edge", c, rings(0.0035), mat="blade_ha", bev=0.0006)
    wave = []
    n = 190
    for i in range(n + 1):
        X = X0 - 0.3 + (39.9 - X0 + 0.3) * i / n
        hh = 0.34 + 0.085 * math.sin(X * 2.35) + 0.055 * math.sin(X * 5.1 + 1.3) + 0.03 * math.sin(X * 11.7)
        if X > 36.6: hh = 0.34 + 0.05 * math.sin(X * 2.35)
        wave.append((X, (edgez(min(X, 39.55)) + hh) if X < 39.0 else edgez(39.55) + 0.30))
    both(ed, S("t", wave + [(40.2, -2.4), (X0 - 0.5, -2.4)], 0.9, n=2))
    # ---- collar, washers and guard
    S("CollarBody", [(10.95, 0.10, 0.02), (12.15, 0.12, 0.05), (12.05, -1.26, 0.05), (10.95, -1.32, 0.02)], 0.40, mat="tin_gold", bev=0.004)
    cx, cz = 10.72, -0.60

    def oval(rx, rz, n_=56, wob=0.0):
        return [(rx * math.sin(a) * (1 + wob * math.cos(4 * a)), cz + rz * math.cos(a) * (1 + wob * math.cos(4 * a))) for a in [j / n_ * math.tau for j in range(n_)]]
    gd = F("GuardPlate", oval(1.42, 1.56, 72, 0.045), 10.58, 10.80, mat="iron_guard", bev=0.006, n=2)
    for sx in (1, -1):                                               # cut-out waves either side of the tang
        pts = [(sx * (0.62 + 0.16 * math.sin(j / 12 * math.pi * 1.0) + 0.02 * j / 12), cz + 0.78 - 1.56 * j / 12) for j in range(13)]
        pts2 = [(sx * (1.00 + 0.10 * math.sin(j / 12 * math.pi * 3.0)), cz + 0.62 - 1.24 * j / 12) for j in reversed(range(13))]
        cut(gd, F("t", pts + pts2, 10.3, 11.1, n=2))
    rim = F("GuardRim", oval(1.47, 1.61, 72, 0.045), 10.56, 10.82, mat="iron_guard", bev=0.006, n=2)
    cut(rim, F("t", oval(1.30, 1.44, 72, 0.045), 10.2, 11.2, n=2))
    for Xa, Xb in ((10.82, 10.90), (10.48, 10.56)): F("FittingsSeppa", oval(0.56, 0.86, 40), Xa, Xb, mat="tin_gold", bev=0.003, n=2)
    # ---- grip: ray skin under a diamond wrap, collar and pommel
    st = [0.35, 0.9, 2.0, 3.5, 5.0, 6.5, 8.0, 9.4, 10.45]
    top = [(X, sori(X) + v) for X, v in ((0.35, -0.02), (3.0, -0.06), (6.0, -0.08), (9.0, -0.02), (10.45, 0.02))]
    bot = [(X, sori(X) + v) for X, v in ((0.35, -1.22), (3.0, -1.12), (6.0, -1.08), (9.0, -1.18), (10.45, -1.26))]
    hw = [(0.35, 0.42), (3.0, 0.385), (6.0, 0.375), (9.0, 0.40), (10.45, 0.43)]
    k.loft_x("SkinCore", st, top, bot, hw, rad=0.36, mat="same", bev=0.002, n=6)
    # flat silk bands: they cross on the sides, a raised twist at every crossing
    n_ = 17
    pitch = (9.75 - 0.95) / n_
    for phase in (0, 1):
        pts = []
        for i in range(n_ * 16 + 1):
            t = i / 16
            X = 0.95 + pitch * t
            a = (1 if phase == 0 else -1) * t * math.pi                # one over the back, one under the edge: they cross on the cheeks
            zc_, hz, hx = (lin(top, X) + lin(bot, X)) / 2, (lin(top, X) - lin(bot, X)) / 2, lin(hw, X)
            sa, ca = math.sin(a), math.cos(a)
            q = (abs(sa) ** 3.2 + abs(ca) ** 3.2) ** (-1 / 3.2)      # rounded box, like the core
            lift = 0.035 + 0.030 * (phase if int(t) % 2 else 1 - phase) * abs(ca)
            pts.append((X, ca * q * (hx + lift), zc_ + sa * q * (hz + lift)))
        rows = []
        for i, (X, x, z) in enumerate(pts):
            j0, j1 = pts[max(i - 1, 0)], pts[min(i + 1, len(pts) - 1)]
            d = Vector((j1[1] - j0[1], j1[0] - j0[0], j1[2] - j0[2])).normalized()
            zc_ = (lin(top, X) + lin(bot, X)) / 2
            nrm = Vector((x, 0, z - zc_)); nrm = (nrm - d * nrm.dot(d)).normalized()
            side = d.cross(nrm).normalized()
            p = Vector((x, X, z)); w_, h_ = 0.165, 0.045
            ring = [p + side * w_ - nrm * h_, p + side * w_ + nrm * h_ * 0.4, p + side * w_ * 0.5 + nrm * h_ * 1.25, p + nrm * h_ * 1.4, p - side * w_ * 0.5 + nrm * h_ * 1.25, p - side * w_ + nrm * h_ * 0.4, p - side * w_ - nrm * h_]
            rows.append([(u(v.x), Y(v.y), Zc(v.z)) for v in ring])
        loft_rings("GripIto%d" % phase, c, rows, mat="ito_black", bev=0.0)
    cs = [(0.05, 0.60), (0.40, 0.98), (0.95, 1.0)]
    k.loft_x("FittingsPommel", [0.0, 0.06, 0.2, 0.5, 0.95], [(0.0, sori(0) - 0.20), (0.06, sori(0) - 0.08), (0.2, sori(0) + 0.02), (0.95, sori(0.95) + 0.04)],
             [(0.0, sori(0) - 1.02), (0.06, sori(0) - 1.16), (0.2, sori(0) - 1.27), (0.95, sori(0.95) - 1.24)], [(0.0, 0.30), (0.06, 0.40), (0.2, 0.46), (0.95, 0.47)], rad=0.36, mat="iron_guard", bev=0.004, n=6)
    k.loft_x("FittingsFuchi", [9.75, 9.85, 10.45, 10.50], [(9.75, 0.03), (10.5, 0.06)], [(9.75, -1.23), (10.5, -1.31)], [(9.75, 0.44), (9.85, 0.475), (10.45, 0.475), (10.5, 0.46)], rad=0.38, mat="iron_guard", bev=0.004, n=6)
    for X in (0.62, 10.10): RV_ = PIN("FittingsPin", 0.075, 1.02, X, sori(X) - 0.60, mat="tin_gold", segs=14)
    for sx, X in ((1, 6.4), (-1, 3.9)):                               # little brass ornaments under the wrap
        for j, (dx, dz, r) in enumerate(((0, 0, 0.13), (0.24, 0.05, 0.10), (-0.24, -0.04, 0.10), (0.42, 0.0, 0.07), (-0.42, 0.02, 0.07))):
            PIN("FittingsMenuki", r, 0.10, X + dx, sori(X) - 0.56 + dz, x=sx * 0.415, mat="tin_gold", segs=14)
    # short red cord knotted at the pommel, hanging in the wind
    P3 = lambda X, Z, x=0.0: (u(x), Y(X), Zc(Z))
    E.sweep(G, "CordA", c, [P3(0.45, -1.30, 0.0), P3(0.05, -1.75, 0.18), P3(-0.55, -2.45, 0.10), P3(-0.75, -3.45, 0.22)], u(0.085), mat=M("cord_red"))
    E.sweep(G, "CordB", c, [P3(0.45, -1.30, 0.0), P3(0.30, -1.85, -0.16), P3(-0.10, -2.65, -0.22), P3(-0.15, -3.75, -0.12)], u(0.085), mat=M("cord_red"))
    for X, Z, x in ((-0.75, -3.6, 0.22), (-0.15, -3.9, -0.12)):
        k.VL("CordTassel", [(Z - 0.85, 0.20), (Z - 0.15, 0.17), (Z + 0.02, 0.15), (Z + 0.12, 0.07)], X, x=x, mat="cord_red", segs=16)

    marker("Handle", c, (0, 0, 0)); marker("End", c, (0, Y(39.55), Zc(back(39.55))), 0.04)
    groups = {"Blade": ["Blade"], "Edge": ["Edge"], "Collar": ["Collar"], "Guard": ["Guard"], "Grip": ["Grip"], "Skin": ["Skin"], "Fittings": ["Fittings"], "Cord": ["Cord"], "Handle": ["Handle"], "End": ["End"]}
    if finish:
        return G["finish_hq"](c, groups, "Katana.fbx", sub=sub, size=size, bake=bake)
    ms = [o for o in c.objects if o.type == 'MESH']
    return {"objects": len(ms), "tris": G["tris"](ms), "left": [o.name for o in ms if o.name.startswith("t")]}
