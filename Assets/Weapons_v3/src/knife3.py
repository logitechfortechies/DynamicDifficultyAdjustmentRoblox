# knife3 - Bowie knife v3 (CombatKnife, Dec 18 2026), reworked from hq_guns.build_knife.
# v3: the blade reads as two finishes (stonewashed flats against a bright polished edge bevel and clip swedge),
# spine jimping, a rounded brass guard, a stacked-leather grip with red fibre spacers, a brass pommel with a
# lanyard hole. Same layout and Handle as before, so the hold and MeleeServer's tilt still fit.
# Inches along the weapon (X toward the tip, Z up = spine, edge down). Groups: Blade, Brass, Grip, Handle, End.
import bpy, math
CNAME = "BowieKnife"


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    import kit3; kit3.add_kinds(G)
    coll, clear_coll, marker = G["coll"], G["clear_coll"], G["marker"]
    cut, both, join, M, loft_rings = G["cut"], G["both"], G["join"], G["M"], G["loft_rings"]
    c = coll(CNAME, G["W"]); clear_coll(c)
    k = G["_kit"](c, GX=-2.4, GZ=-0.22)
    S, F, L, B, u, Y, Zc, lin = k.S, k.F, k.L, k.B, k.u, k.Y, k.Zc, k.lin

    # ---- blade: 8-point section with a ground swedge on the clip, flats + edge bevels
    spine = [(0.0, 0.45), (5.0, 0.45), (5.6, 0.40), (6.4, 0.27), (7.2, 0.08), (7.75, -0.08), (8.0, -0.12)]
    edge = [(0.0, -0.98), (0.25, -0.98), (0.35, -0.86), (0.55, -0.86), (0.75, -1.02), (3.0, -1.10), (5.4, -1.04),
            (6.5, -0.88), (7.25, -0.60), (7.75, -0.32), (8.0, -0.12)]
    thick = [(0.0, 0.25), (4.8, 0.23), (6.3, 0.17), (7.4, 0.09), (8.0, 0.02)]
    swedge = [(0.0, 0.0), (5.0, 0.0), (5.6, 0.07), (6.5, 0.11), (8.0, 0.09)]

    def ring(X):
        Zs, Ze = lin(spine, X), lin(edge, X)
        t = lin(thick, X); e = min(0.018, t)
        s = lin(swedge, X)
        ts = t * (1.0 - min(1.0, s / 0.11) * 0.85)
        Zg = Ze + 0.52 * (Zs - Ze)
        pts = [(ts / 2, Zs), (t / 2, Zs - s - 0.002), (t / 2, Zg), (e / 2, Ze),
               (-e / 2, Ze), (-t / 2, Zg), (-t / 2, Zs - s - 0.002), (-ts / 2, Zs)]
        return [(u(px), Y(X), Zc(pz)) for (px, pz) in pts]

    st = [0.0, 0.25, 0.35, 0.55, 0.75, 1.5, 2.5, 3.5, 4.5, 5.0, 5.3, 5.6, 6.0, 6.4, 6.8, 7.2, 7.5, 7.75, 7.9, 7.97, 7.995]
    bl = loft_rings("Blade", c, [ring(X) for X in st], mat="satin", bev=0.0012)
    bl.data.materials.append(M("polished"))
    for kk in range(len(st) - 1):                       # swedges + edge bevels + edge flat -> polished
        for i in (0, 2, 3, 4, 6):
            bl.data.polygons[kk * 8 + i].material_index = 1
    for sx in (1, -1):                                  # fuller
        cut(bl, S("t", [(1.0, 0.09, 0.06), (4.6, 0.165, 0.05), (4.6, 0.225, 0.05), (1.0, 0.245, 0.06)], 0.08, x=sx * 0.13))
    cut(bl, join([B("t", (0.4, 0.045, 0.05), 0.35 + i * 0.11, 0.45) for i in range(8)]))   # spine jimping

    # ---- brass guard (rounded section) with ball quillons, brass ferrule
    gd = S("BrassGuard", [(-0.30, 0.98, 0.15), (0.0, 0.98, 0.15), (0.0, -1.48, 0.15), (-0.30, -1.48, 0.15)], 0.44, mat="brass", bev=0.003)
    both(gd, F("t", [(-0.22, -1.55, 0.14), (0.22, -1.55, 0.14), (0.22, 1.05, 0.14), (-0.22, 1.05, 0.14)], -0.5, 0.2, n=6))
    for Zq in (1.04, -1.54):
        L("BrassQuillon", [(-0.33, 0.0), (-0.24, 0.13), (-0.15, 0.16), (-0.06, 0.13), (0.03, 0.0)], Z=Zq, mat="brass", segs=20, bev=0.0)

    # ---- stacked leather grip (fine rings), red / black fibre spacers at both ends
    top = [(-0.28, 0.40), (-1.5, 0.43), (-3.0, 0.38), (-4.45, 0.46)]
    bot = [(-0.28, -0.80), (-1.0, -0.94), (-1.8, -0.78), (-2.6, -0.88), (-3.6, -0.95), (-4.45, -0.90)]
    hw = [(-0.28, 0.40), (-2.5, 0.46), (-4.45, 0.44)]
    k.loft_x("Grip", [-0.50, -0.8, -1.2, -1.6, -2.0, -2.4, -2.8, -3.2, -3.6, -4.0, -4.22], top, bot, hw, rad=0.34,
             mat=M("leather", ribs=40.0), bev=0.003)
    for (x0, x1, m) in ((-0.28, -0.36, "plastic_red"), (-0.36, -0.42, "dark"), (-0.42, -0.50, "plastic_red"),
                        (-4.22, -4.30, "plastic_red"), (-4.30, -4.36, "dark"), (-4.36, -4.42, "plastic_red")):
        k.loft_x("GripSpacer", [x0, x1], top, bot, [(X, w + 0.008) for (X, w) in hw], rad=0.34, mat=m, bev=0.001)
    pm = k.loft_x("BrassPommel", [-4.40, -4.55, -4.80, -4.95], [(-4.40, 0.50), (-4.55, 0.55), (-4.80, 0.52), (-4.95, 0.38)],
                  [(-4.40, -0.94), (-4.55, -1.0), (-4.80, -0.98), (-4.95, -0.85)], [(-4.40, 0.48), (-4.55, 0.50), (-4.80, 0.48), (-4.95, 0.40)],
                  rad=0.3, mat="brass", bev=0.003)
    cut(pm, k.PIN("t", 0.12, 2.0, -4.70, -0.25))

    marker("Handle", c, (0, 0, 0)); marker("End", c, (0, Y(7.98), Zc(-0.11)), 0.03)
    groups = {"Blade": ["Blade"], "Brass": ["Brass"], "Grip": ["Grip"], "Handle": ["Handle"], "End": ["End"]}
    if finish:
        return G["finish_hq"](c, groups, "BowieKnife.fbx", sub=sub, size=size, bake=bake)
    ms = [o for o in c.objects if o.type == 'MESH']
    return {"objects": len(ms), "tris": G["tris"](ms), "left": [o.name for o in ms if o.name.startswith("t")]}
