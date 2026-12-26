# cargo_kit.py - what you carry to the truck on the Highway, baked in Blender (Dec 23 2026)
#   blender -b --factory-startup --python cargo_kit.py -- CK_Fuel CK_Metal
# CK_Fuel: GasCan, SpiritCan. CK_Metal: RepairKit, ArmorPlate, Relic. Studs, front = -Z, origin in the middle.
# Output: Assets\Cargo_HQ\{fbx,tex,preview,manifest}. No emissive materials.
import os, sys
WK = os.path.dirname(os.path.abspath(__file__))
if WK not in sys.path:
    sys.path.insert(0, WK)
from director_kit import *
OUT = os.path.join(os.path.dirname(UL.ROOT), "Cargo_HQ")
for k in ("fbx", "tex", "preview", "manifest"):
    UL.D[k] = os.path.join(OUT, k)
    os.makedirs(UL.D[k], exist_ok=True)
N.D.update({"fbx": UL.D["fbx"], "tex": UL.D["tex"], "preview": UL.D["preview"]})
P3 = UL.P3


def fold(p):
    return P3(p.X, p.Y, -np.abs(p.Z))          # front and back the same


def can(p):
    """20 litre pressed steel can: two shells, X stamp, welded seam"""
    q = fold(p)
    d = rbox(q, (0, -0.10, 0), (0.575, 0.70, 0.255), 0.105)
    top = (q.X * 0.42 + (q.Y - 0.46) * 0.907) - 0.13
    d = smax(d, top, 0.05)                                                               # the slope the spout stands on
    pan = rbox(q, (0, -0.14, -0.285), (0.435, 0.505, 0.055), 0.05)
    d = cut(d, pan, 0.035)
    ribs = np.minimum(cap(q, (-0.36, -0.56, -0.215), (0.36, 0.28, -0.215), 0.052), cap(q, (0.36, -0.56, -0.215), (-0.36, 0.28, -0.215), 0.052))
    ribs = smin(ribs, ell(q, (0, -0.14, -0.215), (0.17, 0.17, 0.05)), 0.03)
    d = smin(d, ribs, 0.030)
    seam = rbox(q, (0, -0.10, 0), (0.598, 0.722, 0.010), 0.008)
    seam = smax(seam, top - 0.02, 0.01)
    d = smin(d, seam, 0.014)
    return d + (fbm(p, 2.1, 5) - 0.0) * 0.012                                           # knocks and dents


def build_fuel():
    N.clear()
    random.seed(77)
    iron, brass = V2("ForgedIron"), V2("AntiqueBronze")
    red = m_enamel("CanRed", (0.235, 0.030, 0.022), "cargo_jerry.png", (0, -0.13, 1.0, 1.2), ink=(0.62, 0.57, 0.45), red=(0.62, 0.50, 0.30), chip=0.62, rust=0.75, rough=(0.36, 0.60))
    A = [sculpt("can", (-0.70, -0.92, -0.38), (0.70, 0.74, 0.38), 0.0095, can, red, 11500)]
    bm = bmesh.new()
    for z in (-0.155, 0.0, 0.155):                                                       # three grips, so two people can take it
        N.tube(bm, curve([(-0.40, 0.60, z), (-0.385, 0.70, z), (-0.33, 0.745, z), (-0.06, 0.745, z), (0.10, 0.745, z), (0.155, 0.70, z), (0.165, 0.50, z)], 26), [0.030] * 26, segs=12, tip=False)
    box(bm, (-0.40, 0.645, 0), (0.016, 0.085, 0.185), (0, 0, -8), 0.01)
    box(bm, (0.165, 0.555, 0), (0.016, 0.10, 0.185), (0, 0, 6), 0.01)
    A.append(mk("grips", bm, red))
    ax = Vector((0.42, 0.907, 0)).normalized()                                           # spout on the slope
    o = Vector((0.375, 0.435, 0))
    bm = bmesh.new()
    lathe(bm, [(0.02, -0.03), (0.165, -0.03), (0.170, 0.01), (0.130, 0.035), (0.122, 0.10), (0.140, 0.11), (0.140, 0.135), (0.02, 0.135)], 44)
    neck = mk("neck", bm, red)
    bm = bmesh.new()
    lathe(bm, [(0.02, 0.135), (0.158, 0.137), (0.165, 0.150), (0.160, 0.195), (0.120, 0.222), (0.02, 0.226)], 44)
    box(bm, (0, 0.215, 0), (0.185, 0.018, 0.052), bev=0.008)
    for s in (-1, 1):
        box(bm, (0.02, 0.150, s * 0.158), (0.165, 0.030, 0.012), bev=0.006)
    cyl(bm, (-0.170, 0.150, -0.18), (-0.170, 0.150, 0.18), 0.020, seg=14)
    cyl(bm, (0.160, 0.165, -0.18), (0.160, 0.165, 0.18), 0.018, seg=14)
    box(bm, (0.205, 0.115, 0), (0.014, 0.075, 0.085), (0, 0, 14), 0.008)
    cap_ = mk("cap", bm, iron)
    move([neck, cap_], tuple(o), aim(ax))
    A += [neck, cap_]
    # ---------------------------------------------------------------- spirit oil: old square tin, sealed by a shrine
    tin = m_enamel("OldTin", (0.040, 0.034, 0.036), chip=0.45, rust=1.0, rough=(0.34, 0.62))

    def tinbox(p):
        d = rbox(p, (0, -0.10, 0), (0.50, 0.70, 0.50), 0.055)
        for y in (-0.46, -0.02, 0.32):                                                   # pressed beads
            d = cut(d, np.abs(d + 0.004) + 0 * p.X - 0.0 + np.abs(p.Y - y) * 0.9 - 0.020, 0.018)
        d = smin(d, smax(rbox(p, (0, 0.60, 0), (0.515, 0.030, 0.515), 0.03), -rbox(p, (0, 0.66, 0), (0.465, 0.05, 0.465), 0.02), 0.01), 0.010)
        d = smin(d, rbox(p, (0, -0.80, 0), (0.515, 0.025, 0.515), 0.02), 0.012)
        return d + fbm(p, 2.6, 9) * 0.020
    B = [sculpt("tin", (-0.62, -0.92, -0.62), (0.62, 0.70, 0.62), 0.0105, tinbox, tin, 8200)]
    bm = bmesh.new()
    lathe(bm, [(0.02, 0.58), (0.150, 0.58), (0.155, 0.61), (0.105, 0.625), (0.100, 0.76), (0.118, 0.765), (0.118, 0.80), (0.02, 0.80)], 40)
    B.append(mk("tneck", bm, iron))
    bm = bmesh.new()                                                                     # red wax run over the stopper

    def wax(a, r, y):
        run = 0.030 * max(0, math.sin(a * 3 + 1)) + 0.022 * max(0, math.sin(a * 5 + 2.2))
        return r * (1 + 0.05 * math.sin(a * 4 + y * 20)) + (run if y < 0.78 else 0)
    lathe(bm, [(0.02, 0.86), (0.085, 0.862), (0.125, 0.845), (0.142, 0.80), (0.138, 0.755), (0.116, 0.70), (0.106, 0.665), (0.02, 0.665)][::-1], 56, wax)
    B.append(mk("wax", bm, m_flat("Wax", (0.20, 0.018, 0.016), 0.36, bump=0.25, sc=5)))
    straw = m_flat("Straw", (0.40, 0.31, 0.17), 0.9, var=0.4, bump=0.5, sc=26)
    bm = bmesh.new()                                                                     # straw rope round the tin, tied in front
    sq_ = []
    for i in range(121):
        a = i / 120 * math.tau
        c, s = math.cos(a), math.sin(a)
        k = 0.560 / max(abs(c), abs(s)) if max(abs(c), abs(s)) > 0.80 else 0.560 / 0.80
        sq_.append((c * k, 0.40 + 0.02 * math.sin(a * 2), s * k))
    rope(bm, sq_, 0.052, turns=1.5, seg=7)
    ball(bm, (0.30, 0.40, -0.60), 0.085, 18, 12, (1, 0.8, 0.8))
    for dx in (-0.05, 0.07):
        rope(bm, curve([(0.30, 0.38, -0.62), (0.30 + dx, 0.18, -0.60), (0.30 + dx * 1.7, -0.02, -0.58)], 16), 0.034, turns=1.5, seg=6)
    B.append(mk("straw", bm, straw, limit=8600))
    pap = m_paper("Seal", (("cargo_spirit.png", -0.08, -0.17, 0.62, 1.15),))
    bm = bmesh.new()
    plate(bm, 40, 16, lambda u, v: (-0.39 + 0.62 * v, 0.405 - 1.15 * u, -0.522 - 0.006 * math.sin(u * 9 + v * 4) - 0.055 * max(0, u - 0.86) / 0.14 * v ** 2), 0.008)
    B.append(mk("seal", bm, pap))
    white = m_paper("Shide", c=((0.62, 0.59, 0.51), (0.82, 0.80, 0.73)), burn=0.2)
    for sx, yaw in ((-1, 0.0), (1, 0.0)):                                                # folded paper streamers on the sides
        bm = bmesh.new()
        for j in range(4):
            z0 = -0.10 + 0.075 * j
            plate(bm, 6, 4, lambda u, v: (sx * (0.60 + 0.016 * j + 0.02 * u), 0.36 - 0.155 * j - 0.19 * u, z0 + 0.15 * v), 0.007)
        B.append(mk("shide", bm, white))
    return finish("CK_Fuel", {"a": {"GasCan": A, "SpiritCan": B}}, pose={"GasCan": ((-0.85, 0, 0), (0, 18, 0)), "SpiritCan": ((0.75, 0, 0.1), (0, -16, 0))}, cam_dir=(0.10, 1.0, 0.28), res=1000)


def build_metal():
    N.clear()
    random.seed(78)
    iron, brass, gold = V2("ForgedIron"), V2("AntiqueBronze"), V2("SacredGold")
    olive = m_enamel("BoxOlive", (0.070, 0.078, 0.040), "cargo_tool.png", (0, -0.17, 1.6, 0.5), ink=(0.60, 0.57, 0.46), chip=0.62, rust=0.6, rough=(0.40, 0.62))
    # ---------------------------------------------------------------- tool chest: folded sheet, hipped lid, one long grip

    def chest(p):
        d = rbox(p, (0, -0.17, 0), (0.86, 0.27, 0.42), 0.035)
        for x in (-0.55, 0.55):
            d = smin(d, rbox(p, (x, -0.17, 0), (0.045, 0.275, 0.430), 0.02), 0.014)
        d = smin(d, rbox(p, (0, -0.425, 0), (0.875, 0.022, 0.435), 0.015), 0.012)
        return d + fbm(p, 2.4, 3) * 0.012

    def lid(p):
        q = P3(p.X, p.Y, np.abs(p.Z))
        d = rbox(p, (0, 0.205, 0), (0.885, 0.105, 0.445), 0.030)
        d = smax(d, (q.Z * 0.62 + (q.Y - 0.13) * 0.785) - 0.262, 0.02)
        d = smax(d, (np.abs(p.X) * 0.5 + (p.Y - 0.13) * 0.866) - 0.478, 0.02)
        d = smin(d, rbox(p, (0, 0.120, 0), (0.892, 0.028, 0.452), 0.012), 0.010)
        return d + fbm(p, 2.4, 4) * 0.012
    A = [sculpt("chest", (-0.96, -0.50, -0.52), (0.96, 0.14, 0.52), 0.0115, chest, olive, 6200), sculpt("lid", (-0.96, 0.05, -0.52), (0.96, 0.36, 0.52), 0.0105, lid, olive, 5200)]
    bm = bmesh.new()
    for s in (-1, 1):
        box(bm, (s * 0.46, 0.345, 0), (0.020, 0.050, 0.055), bev=0.012)
        cyl(bm, (s * 0.46 - 0.03, 0.368, 0), (s * 0.46 + 0.03, 0.368, 0), 0.026, seg=16)
        box(bm, (s * 0.44, 0.02, -0.452), (0.065, 0.085, 0.014), bev=0.008)                  # latches
        box(bm, (s * 0.44, 0.075, -0.476), (0.046, 0.060, 0.012), (6, 0, 0), 0.008)
        cyl(bm, (s * 0.44 - 0.05, 0.135, -0.470), (s * 0.44 + 0.05, 0.135, -0.470), 0.013, seg=12)
        N.tube(bm, ring_pts((s * 0.44, 0.0, -0.480), 0.036, 20, 'z'), [0.009] * 20, segs=8, closed=True)
        for x in (0.79, 0.62):
            for y in (-0.36, 0.02):
                ball(bm, (s * x, y, -0.440), 0.020, 12, 8, (1, 1, 0.6))
    for x in (-0.5, 0.0, 0.5):
        cyl(bm, (x - 0.09, 0.098, 0.468), (x + 0.09, 0.098, 0.468), 0.022, seg=14)          # hinges
    N.tube(bm, [(-0.46, 0.368, 0), (-0.45, 0.43, 0), (-0.40, 0.452, 0), (0.40, 0.452, 0), (0.45, 0.43, 0), (0.46, 0.368, 0)], [0.020] * 6, segs=12, tip=False)
    A.append(mk("fittings", bm, iron))
    bm = bmesh.new()
    lathe(bm, [(0.02, -0.26), (0.032, -0.26), (0.042, -0.24), (0.044, 0.24), (0.032, 0.26), (0.02, 0.26)], 24, lambda a, r, y: r * (1 + 0.05 * math.copysign(1, math.sin(a * 6))))
    g_ = mk("grip", bm, m_flat("Bakelite2", (0.030, 0.026, 0.024), 0.45))
    move([g_], (0, 0.452, 0), (0, 0, 90))
    A.append(g_)
    # ---------------------------------------------------------------- armour plate cut from something bigger
    steel = m_enamel("PlateSteel", (0.105, 0.115, 0.110), "cargo_plate.png", (0.06, 0.02, 2.2, 1.2), ink=(0.58, 0.55, 0.45), chip=0.9, rust=1.15, rough=(0.44, 0.70))

    def slab_(p):
        d = rbox(p, (0, 0, 0), (1.18, 0.68, 0.052), 0.012)
        for sx in (-1, 1):
            for sy in (-1, 1):
                d = smax(d, (sx * p.X * 0.707 + sy * p.Y * 0.707) - 1.175, 0.006)                # flame-cut corners
        edge = 0.012 * np.sin(p.X * 58 + 2 * np.sin(p.Y * 7)) * np.clip((np.abs(p.Y) - 0.60) * 12, 0, 1)
        d = d + edge * 0.5
        for x in (-1.0, -0.34, 0.34, 1.0):
            for y in (-0.52, 0.52):
                d = cut(d, cap(p, (x, y, -0.2), (x, y, 0.2), 0.042), 0.006)
        for x, y, r in ((0.63, -0.16, 0.10), (0.80, 0.07, 0.075), (-0.72, -0.24, 0.085)):       # stopped rounds
            d = cut(d, ell(p, (x, y, -0.075), (r, r, 0.055)), 0.02)
            d = smin(d, smax(ell(p, (x, y, -0.052), (r * 1.28, r * 1.28, 0.026)), -ell(p, (x, y, -0.075), (r, r, 0.055)), 0.01), 0.012)
        for x in (-0.62, 0.62):                                                               # stiffeners on the back, weld beads
            d = smin(d, rbox(p, (x, 0, 0.105), (0.035, 0.58, 0.070), 0.008), 0.004)
            for s in (-1, 1):
                d = smin(d, cap(p, (x + s * 0.045, -0.56, 0.058), (x + s * 0.045, 0.56, 0.058), 0.018 ) + 0.005 * np.sin(p.Y * 95), 0.008)
        return d + fbm(p, 1.6, 6) * 0.016
    B = [sculpt("slab", (-1.26, -0.76, -0.16), (1.26, 0.76, 0.22), 0.0098, slab_, steel, 13500)]
    bm = bmesh.new()
    for x in (-1.0, 0.34, 1.0):
        for y in (-0.52, 0.52):
            if (x, y) != (1.0, 0.52):
                cyl(bm, (x, y, -0.050), (x, y, -0.066), 0.078, seg=24)
                cyl(bm, (x, y, -0.062), (x, y, -0.112), 0.050, seg=6)
                cyl(bm, (x, y, -0.108), (x, y, -0.135), 0.026, seg=14)
    B.append(mk("bolts", bm, iron))
    # ---------------------------------------------------------------- shrine relic: gilt reliquary, flaming jewel on a lotus
    lac = m_lacquer("RelicBlack", (0.020, 0.014, 0.014), chip=0.8)
    bm = bmesh.new()
    oct_ = lambda a, r, y: r / max(math.cos((a % (math.tau / 8)) - math.pi / 8), 0.1) * math.cos(math.pi / 8)
    lathe(bm, [(0.02, -0.74), (0.56, -0.74), (0.58, -0.72), (0.58, -0.62), (0.52, -0.60), (0.47, -0.56), (0.46, -0.44), (0.50, -0.41), (0.51, -0.37), (0.02, -0.37)], 96, oct_)
    C = [mk("rbase", bm, lac)]
    bm = bmesh.new()
    for y, r in ((-0.725, 0.585), (-0.615, 0.560), (-0.390, 0.505)):
        n_ = 96
        N.tube(bm, [(math.cos(a) * oct_(a, r, 0), y, math.sin(a) * oct_(a, r, 0)) for a in [k / n_ * math.tau for k in range(n_)]], [0.017] * n_, segs=8, closed=True)
    for j in range(8):
        a = (j + 0.5) / 8 * math.tau
        ball(bm, (math.cos(a) * 0.455, -0.50, math.sin(a) * 0.455), 0.040, 14, 10)
    lathe(bm, [(0.02, -0.37), (0.20, -0.37), (0.215, -0.34), (0.13, -0.30), (0.12, -0.25), (0.20, -0.21), (0.24, -0.16), (0.02, -0.14)], 48)
    for ring_, n_, R0, L, y0, up in ((0, 12, 0.13, 0.34, -0.235, 0.30), (1, 12, 0.13, 0.28, -0.20, 0.72)):
        for j in range(n_):
            a = (j + 0.5 * ring_) / n_ * math.tau
            ca, sa = math.cos(a), math.sin(a)

            def petal(u, v, ca=ca, sa=sa, R0=R0, L=L, y0=y0, up=up):
                w = 0.105 * math.sin(math.pi * min(1, 0.18 + 0.82 * u)) ** 0.7 * (1 - 0.35 * u) * (2 * v - 1)
                rr = R0 + L * u * (1 - 0.22 * up * u)
                yy = y0 + L * up * u ** 1.6 + 0.045 * (2 * v - 1) ** 2 + 0.030 * u ** 6
                return (ca * rr - sa * w, yy, sa * rr + ca * w)
            plate(bm, 14, 9, petal, 0.014)
    C.append(mk("lotus", bm, gold, limit=9000))
    bm = bmesh.new()
    lathe(bm, [(0.01, -0.12), (0.10, -0.115), (0.19, -0.06), (0.235, 0.04), (0.230, 0.13), (0.180, 0.22), (0.10, 0.29), (0.045, 0.35), (0.01, 0.40)], 56)
    C.append(mk("jewel", bm, m_flat("Jewel", (0.050, 0.075, 0.070), 0.10, 0.0, var=0.5, bump=0.04, sc=3)))
    bm = bmesh.new()                                                                         # four pierced flames
    for j in range(4):
        a = (j + 0.5) / 4 * math.tau
        ca, sa = math.cos(a), math.sin(a)
        for w, (p0, p1, p2, p3) in ((0.030, ((0.20, -0.14), (0.33, 0.06), (0.25, 0.30), (0.02, 0.70))), (0.022, ((0.29, -0.02), (0.40, 0.14), (0.32, 0.30), (0.30, 0.46))), (0.018, ((0.27, 0.20), (0.34, 0.34), (0.24, 0.44), (0.20, 0.60)))):
            pts = curve([(ca * r_, y_, sa * r_) for r_, y_ in (p0, p1, p2, p3)], 26)
            N.tube(bm, pts, [w * (1.15 - i / 25) + 0.004 for i in range(26)], segs=10, tip=False)
    C.append(mk("flames", bm, gold))
    red_ = m_flat("RelicCord", (0.22, 0.020, 0.016), 0.8, bump=0.4, sc=20)
    bm = bmesh.new()
    n_ = 80
    rope(bm, [(math.cos(a) * 0.485, -0.485 + 0.01 * math.sin(a * 3), math.sin(a) * 0.485) for a in [k / n_ * math.tau for k in range(n_ + 1)]], 0.026, turns=1.4, seg=6)
    ball(bm, (0, -0.485, -0.505), 0.045, 14, 10)
    for dx in (-0.045, 0.045):
        rope(bm, curve([(0, -0.50, -0.52), (dx, -0.60, -0.55), (dx * 1.4, -0.70, -0.585)], 12), 0.020, turns=1.4, seg=6)
    C.append(mk("rcord", bm, red_, limit=5000))
    return finish("CK_Metal", {"a": {"RepairKit": A, "ArmorPlate": B}, "b": {"Relic": C}}, pose={"RepairKit": ((-1.05, -0.24, -0.5), (0, 16, 0)), "ArmorPlate": ((0.2, 0.15, 0.9), (0, 0, 0)), "Relic": ((0.95, 0.0, -0.4), (0, 0, 0))}, cam_dir=(0.10, 1.0, 0.30), res=1000)


def build_shop():
    """what the truck stands on while it has no wheels, and its battery"""
    N.clear()
    random.seed(79)
    iron = V2("ForgedIron")
    lead = m_flat("Lead", (0.34, 0.34, 0.35), 0.45, 0.35, var=0.3, bump=0.2)
    case = m_enamel("BattCase", (0.026, 0.027, 0.028), "cargo_batt.png", (0, -0.06, 1.0, 0.62), ink=(0.62, 0.60, 0.52), red=(0.42, 0.03, 0.02), chip=0.15, rust=0.12, rough=(0.42, 0.62))

    def batt(p):
        q = P3(np.abs(p.X), p.Y, np.abs(p.Z))
        d = rbox(p, (0, -0.06, 0), (0.56, 0.34, 0.34), 0.030)
        for i in range(5):
            d = cut(d, rbox(q, (0.09 + 0.12 * i, -0.18, 0.352), (0.012, 0.17, 0.020), 0.006), 0.008)
        d = smin(d, rbox(p, (0, 0.245, 0), (0.575, 0.055, 0.355), 0.018), 0.010)
        d = smin(d, rbox(p, (0, 0.310, 0.07), (0.50, 0.030, 0.13), 0.014), 0.008)
        return d
    A = [sculpt("batt", (-0.64, -0.46, -0.42), (0.64, 0.38, 0.42), 0.0085, batt, case, 7200)]
    bm = bmesh.new()
    for i in range(6):
        lathe(bm, [(0.01, 0.0), (0.045, 0.0), (0.045, 0.022), (0.036, 0.030), (0.01, 0.032)], 22) if False else cyl(bm, (-0.38 + 0.152 * i, 0.335, 0.07), (-0.38 + 0.152 * i, 0.362, 0.07), 0.046, seg=22)
    A.append(mk("caps", bm, m_flat("Caps", (0.36, 0.05, 0.035), 0.5)))
    bm = bmesh.new()
    for x in (-0.42, 0.42):
        cyl(bm, (x, 0.29, -0.20), (x, 0.42, -0.20), 0.062, 0.054, seg=26)
        torus(bm, (x, 0.355, -0.20), 0.078, 0.022, 'y', 26, 8)
        box(bm, (x * 0.80, 0.355, -0.20), (0.055, 0.030, 0.045), bev=0.012)
        cyl(bm, (x * 0.80, 0.355, -0.27), (x * 0.80, 0.355, -0.13), 0.016, seg=10)
    A.append(mk("posts", bm, lead))
    cab = m_flat("CableBlk", (0.030, 0.029, 0.029), 0.6)
    bm = bmesh.new()
    N.tube(bm, curve([(0.29, 0.355, -0.20), (0.14, 0.40, -0.27), (0.02, 0.36, -0.36), (0.05, 0.16, -0.40)], 26), [0.030] * 26, segs=12, tip=False)
    A.append(mk("cableb", bm, cab))
    bm = bmesh.new()
    N.tube(bm, curve([(-0.29, 0.355, -0.20), (-0.16, 0.41, -0.26), (-0.10, 0.36, -0.37), (-0.16, 0.10, -0.40)], 26), [0.030] * 26, segs=12, tip=False)
    A.append(mk("cabler", bm, m_flat("CableR2", (0.26, 0.026, 0.020), 0.55)))
    bm = bmesh.new()                                                                         # carrying strap
    plate(bm, 34, 5, lambda u, v: (-0.50 + 1.0 * u, 0.345 + 0.23 * math.sin(u * math.pi) ** 0.7, 0.24 + 0.075 * (v - 0.5)), 0.016)
    A.append(mk("strapb", bm, m_flat("Web", (0.055, 0.060, 0.036), 0.9, bump=0.5, sc=30)))
    # ---- jack stand: four legs of angle iron, ratchet post, saddle
    yel = m_enamel("StandRed", (0.200, 0.034, 0.022), chip=1.0, rust=1.1, rough=(0.42, 0.68))
    bm = bmesh.new()
    for a in range(4):
        sx, sz = (1, 1, -1, -1)[a], (1, -1, -1, 1)[a]
        p0, p1 = Vector((sx * 0.62, -0.95, sz * 0.62)), Vector((sx * 0.15, 0.32, sz * 0.15))
        for off in ((sx * 0.045, 0), (0, sz * 0.045)):
            o = Vector((off[0], 0, off[1]))
            side_ = Vector((0.10 if off[0] == 0 else 0.012, 0, 0.10 if off[1] == 0 else 0.012))
            c_, L_ = (p0 + p1) / 2 + o, (p1 - p0)
            rows = []
            for t in (0.0, 0.5, 1.0):
                q_ = p0 + L_ * t + o
                rows.append([(q_.x + s1 * side_.x * 0.5, q_.y, q_.z + s2 * side_.z * 0.5) for s1, s2 in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
            loft(bm, rows)
        box(bm, (sx * 0.62, -0.965, sz * 0.62), (0.15, 0.018, 0.15), bev=0.008)
    for y, r in ((-0.55, 0.47), (-0.05, 0.285)):
        for sx, sz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            box(bm, (sx * r, y, sz * r), (0.014 if sx else r, 0.045, 0.014 if sz else r), bev=0.006)
    box(bm, (0, 0.30, 0), (0.20, 0.07, 0.20), bev=0.02)
    B = [mk("legs", bm, yel, smooth=False)]
    bm = bmesh.new()
    cyl(bm, (0, -0.25, 0), (0, 0.74, 0), 0.085, seg=24)
    for i in range(13):
        box(bm, (0.085, -0.12 + 0.055 * i, 0), (0.022, 0.016, 0.045), (0, 0, -22), 0.004, 1)
    box(bm, (0, 0.77, 0), (0.27, 0.035, 0.17), bev=0.015)
    for s in (-1, 1):
        box(bm, (s * 0.26, 0.84, 0), (0.025, 0.075, 0.17), (0, 0, s * -14), 0.012)
    N.tube(bm, [(0.19, 0.30, -0.10), (0.42, 0.33, -0.10), (0.60, 0.22, -0.10)], [0.024, 0.024, 0.020], segs=12, tip=False)
    B.append(mk("post", bm, iron))
    return finish("CK_Shop", {"a": {"Battery": A, "JackStand": B}}, pose={"Battery": ((-0.85, -0.45, 0), (0, 18, 0)), "JackStand": ((0.8, 0, 0), (0, 24, 0))}, cam_dir=(0.10, 1.0, 0.30), res=1000)


if __name__ == "__main__":
    main({"CK_Fuel": build_fuel, "CK_Metal": build_metal, "CK_Shop": build_shop})
