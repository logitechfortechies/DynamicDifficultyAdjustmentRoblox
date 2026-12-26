# marakov3 - Marakov (PM-style 9x18) v3 (Dec 18 2026), reworked from hq_guns.build_marakov.
# Audit: flat-sided slide and frame, near-black everywhere. v3: the slide's flanks roll into a round top and its
# nose tapers in plan; the frame's dust cover and trigger guard get rounded sections; deep polished bluing with
# bright wear, a red-brown bakelite grip, polished hammer / trigger / pins, a brass star. Engraved slide.
# Units as the original (the Marakov set the scale for the whole lineup). Same groups and Handle.
import bpy, math
from mathutils import Matrix
CNAME = "Marakov"
TEXT = "TLN  PM  9x18"


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    import kit3; kit3.add_kinds(G)
    E = G["ENV"]
    g = G
    coll, clear_coll, marker = g["coll"], g["clear_coll"], g["marker"]
    cut, both, join, M = g["cut"], g["both"], g["join"], g["M"]
    prism, prism_y, prism_z, rpoly = g["prism"], g["prism_y"], g["prism_z"], g["rpoly"]
    lathe, revolve, box, cylx, loft_plan, star, lerp = g["lathe"], g["revolve"], g["box"], g["cylx"], g["loft_plan"], g["star"], g["lerp"]
    c = coll(CNAME, g["W"]); clear_coll(c)
    BL, PO = "blued_deep", "polished"
    ZB = 0.475
    def fs(z): return lerp(-0.040, -0.215, (z + 0.34) / 0.60)
    def bs(z): return lerp(0.300, 0.105, (z + 0.34) / 0.60)

    # ---- slide: side silhouette x round-shouldered front section x nose tapered in plan
    s = prism("Slide", c, rpoly([(0.30, 0.365), (0.30, 0.575, 0.03), (0.21, 0.602, 0.05), (-1.02, 0.602, 0.02), (-1.02, 0.42), (-0.965, 0.365, 0.02)]), 0.4, mat=BL, bev=0.003)
    both(s, prism_y("t", c, rpoly([(-0.083, 0.30), (0.083, 0.30), (0.083, 0.470, 0.02), (0.073, 0.552, 0.03), (0.042, 0.604, 0.035),
                                   (-0.042, 0.604, 0.035), (-0.073, 0.552, 0.03), (-0.083, 0.470, 0.02)], 6), 0.5, -1.2))
    both(s, prism_z("t", c, rpoly([(-0.083, 0.40), (0.083, 0.40), (0.083, -0.86, 0.05), (0.064, -1.03, 0.02), (-0.064, -1.03, 0.02), (-0.083, -0.86, 0.05)], 6), 0.2, 0.7))
    cut(s, lathe("t", c, [(-1.10, 0.056), (-0.80, 0.056)], 32, z=ZB))
    cut(s, box("t", c, (0.135, 0.26, 0.16), (-0.056, -0.27, 0.57)))
    serr = []
    for i in range(14):
        y0 = 0.055 + i * 0.0155
        o = [(y0, 0.388), (y0 + 0.0075, 0.388), (y0 + 0.0195, 0.545), (y0 + 0.012, 0.545)]
        for sx in (1, -1): serr.append(prism("t", c, o, 0.012, x=sx * 0.083))
    cut(s, join(serr))
    cut(s, box("t", c, (0.022, 0.5, 0.008), (0, -0.60, 0.602)))
    tx = E.text_mesh(g, "t", c, TEXT, 0.030, 0.012)
    tx.matrix_world = Matrix(((0, 0, 1, 0.083), (1, 0, 0, -0.52), (0, 1, 0, 0.432), (0, 0, 0, 1)))
    cut(s, tx)
    rs = prism("SlideRearSight", c, rpoly([(0.275, 0.598), (0.275, 0.648, 0.006), (0.205, 0.648, 0.006), (0.185, 0.598)]), 0.078, mat=BL, bev=0.003)
    cut(rs, box("t", c, (0.024, 0.2, 0.05), (0, 0.23, 0.648)))
    prism("SlideFrontSight", c, rpoly([(-0.905, 0.598), (-0.912, 0.640, 0.004), (-0.960, 0.640, 0.004), (-0.990, 0.598)]), 0.022, mat=BL, bev=0.002)
    prism("SlideSafety", c, rpoly([(0.255, 0.498, 0.012), (0.255, 0.536, 0.012), (0.085, 0.548, 0.008), (0.062, 0.527, 0.008), (0.085, 0.506, 0.008)]), 0.016, x=0.088, mat=BL, bev=0.003)
    cylx("SlideSafetyPivot", c, 0.032, 0.02, 0.232, 0.517, x=0.089, mat=PO)
    box("SlideSafetyPad", c, (0.03, 0.045, 0.02), (0.094, 0.085, 0.54), mat=BL, bev=0.003)
    box("SlideExtractor", c, (0.008, 0.17, 0.024), (-0.0845, -0.055, 0.505), mat=PO, bev=0.002)
    lathe("BarrelHood", c, [(-0.405, 0.060), (-0.135, 0.060)], 32, z=ZB, mat="steel")
    revolve("BarrelTube", c, [(-1.058, 0.030), (-1.058, 0.046), (-1.050, 0.050), (-0.80, 0.050), (-0.80, 0.030)], 32, z=ZB, mat="steel")
    lathe("DarkBore", c, [(-0.96, 0.0305), (-0.80, 0.0305)], 24, z=ZB, mat="dark", bev=0)

    # ---- frame: rounded dust cover and guard sections
    fr = prism("SteelFrame", c, rpoly([(0.30, 0.365), (0.30, 0.30, 0.02), (0.16, 0.25, 0.03), (-0.60, 0.25, 0.015), (-0.665, 0.30, 0.02), (-0.665, 0.365)]), 0.160, mat=BL, bev=0.006)
    both(fr, prism_y("t", c, rpoly([(-0.080, 0.24, 0.035), (0.080, 0.24, 0.035), (0.080, 0.38), (-0.080, 0.38)], 6), 0.5, -0.8))
    zs = (-0.34, -0.20, -0.05, 0.10, 0.27)
    loft_plan("SteelGripCore", c, [(z, fs(z), bs(z), 0.080, 0.035, 0.060) for z in zs], mat=BL, bev=0.008)
    gd = prism("SteelGuard", c, rpoly([(-0.185, 0.275), (-0.200, 0.068, 0.06), (-0.500, 0.052, 0.10), (-0.580, 0.275)]), 0.074, mat=BL, bev=0.006)
    cut(gd, prism("t", c, rpoly([(-0.236, 0.31), (-0.246, 0.104, 0.045), (-0.486, 0.092, 0.075), (-0.540, 0.31)]), 0.2))
    both(gd, prism_y("t", c, rpoly([(-0.037, 0.02, 0.02), (0.037, 0.02, 0.02), (0.037, 0.30), (-0.037, 0.30)], 6), 0.1, -0.7))
    prism("SteelTrigger", c, rpoly([(-0.335, 0.262), (-0.298, 0.262), (-0.303, 0.165, 0.02), (-0.336, 0.108, 0.008), (-0.356, 0.117, 0.008), (-0.347, 0.172, 0.03)]), 0.042, mat=PO, bev=0.006)
    prism("SteelStop", c, rpoly([(-0.195, 0.332, 0.008), (-0.195, 0.360, 0.008), (-0.430, 0.360, 0.008), (-0.452, 0.346, 0.006), (-0.430, 0.330, 0.008)]), 0.014, x=0.086, mat=BL, bev=0.003)
    box("SteelStopPad", c, (0.026, 0.05, 0.022), (0.094, -0.215, 0.349), mat=BL, bev=0.003)
    for i, (y, z, r) in enumerate(((-0.565, 0.292, 0.020), (0.215, 0.312, 0.017), (-0.318, 0.282, 0.014))):
        cylx(f"SteelPin{i}", c, r, 0.166, y, z, mat=PO, bev=0.002)
    box("SteelCatch", c, (0.075, 0.05, 0.06), (0, 0.318, -0.340), mat=BL, bev=0.006)

    # ---- one-piece wraparound grip, red-brown checkered bakelite, brass star medallion
    zg = (-0.326, -0.20, -0.05, 0.10, 0.226)
    loft_plan("Grip", c, [(z, fs(z) + 0.078, bs(z) + 0.024, 0.101, 0.018, 0.088) for z in zg], n=8, mat=M("bakelite_red", checker=40.0), bev=0.010)
    for i, sx in enumerate((1, -1)):
        cylx(f"LogoDisc{i}", c, 0.060, 0.006, 0.092, -0.035, x=sx * 0.1015, segs=32, mat="bakelite_red", bev=0.002)
        prism(f"LogoStar{i}", c, star(0.092, -0.035, 0.044, 0.018), 0.006, x=sx * 0.1055, mat="brass", bev=0.0015)

    # ---- hammer (polished), magazine with a visible brass round
    prism("Hammer", c, rpoly([(0.300, 0.372), (0.362, 0.400, 0.02), (0.388, 0.500, 0.03), (0.362, 0.566, 0.03), (0.312, 0.552, 0.02), (0.303, 0.46, 0.02)]), 0.055, mat=PO, bev=0.006)
    zm = (-0.34, -0.10, 0.10, 0.225)
    loft_plan("MagBody", c, [(z, fs(z) + 0.032, bs(z) - 0.045, 0.058, 0.012, 0.012) for z in zm], n=3, mat=BL, bev=0.003)
    prism("MagBase", c, rpoly([(0.300, -0.336), (0.300, -0.374, 0.008), (-0.030, -0.374, 0.008), (-0.108, -0.394, 0.012), (-0.118, -0.376, 0.008), (-0.050, -0.336)]), 0.150, mat=BL, bev=0.006)
    lathe("MagCase", c, [(0.035, 0.0), (0.035, 0.030), (-0.085, 0.030), (-0.085, 0.0)], 20, z=0.238, mat="brass", bev=0.002)
    lathe("MagBullet", c, [(-0.082, 0.0), (-0.082, 0.0275), (-0.130, 0.0225), (-0.160, 0.012), (-0.171, 0.0)], 20, z=0.238, mat="copper", bev=0)

    marker("Handle", c, (0, 0, 0)); marker("End", c, (0, -1.06, ZB), 0.05)
    groups = {"Steel": ["Steel"], "Slide": ["Slide"], "Barrel": ["Barrel"], "Grip": ["Grip"], "Logo": ["Logo"], "Dark": ["Dark"], "Hammer": ["Hammer"], "Mag": ["Mag"], "Handle": ["Handle"], "End": ["End"]}
    if finish:
        return g["finish_hq"](c, groups, "Marakov.fbx", sub=sub, size=size, bake=bake)
    ms = [o for o in c.objects if o.type == 'MESH']
    return {"objects": len(ms), "tris": g["tris"](ms), "left": [o.name for o in ms if o.name.startswith("t")]}
