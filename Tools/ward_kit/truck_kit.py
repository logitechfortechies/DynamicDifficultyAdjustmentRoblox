# truck_kit.py - what you bolt onto the Highway truck, baked in Blender (Dec 23 2026)
#   blender -b --factory-startup --python truck_kit.py -- TK_Side TK_Ward TK_Road
# TK_Side: ArmorWood, ArmorSteel, Slats. TK_Ward: ArmorLacquer, RamSpiked. TK_Road: RamBar, Tank, Snorkel, Exhaust, Rack.
# Studs. Side pieces run along X with the outside at -Z; the rams face -Z. Output: Assets\Truck_HQ. No emissive materials.
import os, sys
WK = os.path.dirname(os.path.abspath(__file__))
if WK not in sys.path:
    sys.path.insert(0, WK)
from director_kit import *
OUT = os.path.join(os.path.dirname(UL.ROOT), "Truck_HQ")
for k in ("fbx", "tex", "preview", "manifest"):
    UL.D[k] = os.path.join(OUT, k)
    os.makedirs(UL.D[k], exist_ok=True)
N.D.update({"fbx": UL.D["fbx"], "tex": UL.D["tex"], "preview": UL.D["preview"]})
OL = (0.070, 0.078, 0.040)


def bolt(bm, x, y, z, r=0.075, n=6):
    cyl(bm, (x, y, z), (x, y, z - r * 0.30), r * 1.5, seg=20)
    cyl(bm, (x, y, z - r * 0.25), (x, y, z - r * 1.1), r, seg=n)
    cyl(bm, (x, y, z - r * 1.05), (x, y, z - r * 1.5), r * 0.5, seg=12)


def tubes(bm, pts, r, seg=14, n=None):
    P = curve(pts, n) if n else pts
    N.tube(bm, P, [r] * len(P), segs=seg, tip=False)


def rough_plank(bm, L, h, d, c, seed, rot=0.0):
    """sawn plank: split ends, waney edge"""
    rnd = random.Random(seed)
    nx = 22
    rows = []
    for i in range(nx + 1):
        t = i / nx
        x = -L / 2 + L * t
        e = 0.05 * math.sin(t * 9 + seed) + 0.03 * math.sin(t * 23 + seed * 2)
        k = 1 - 0.05 * (abs(t - 0.5) * 2) ** 8
        ring_ = []
        for (sy, sz) in ((-1, -1), (-0.55, -1.03), (0, -1.05), (0.55, -1.03), (1, -1), (1.02, 0), (1, 1), (0, 1), (-1, 1), (-1.02, 0)):
            ring_.append((c[0] + x + (rnd.uniform(-0.05, 0.05) if i in (0, nx) else 0), c[1] + sy * (h / 2 + e * (0.5 if sy > 0 else 0.35)) * k + x * math.tan(rot), c[2] + sz * d / 2 + 0.012 * math.sin(t * 31 + sy * 3 + seed)))
        rows.append(ring_)
    loft(bm, rows)


def build_side():
    N.clear()
    random.seed(11)
    iron = V2("ForgedIron")
    # ---- timber: four old boards on two steel straps, tied with rope
    wood = m_wood("Board", 'x', ((0.045, 0.032, 0.022), (0.125, 0.088, 0.058), (0.235, 0.180, 0.125)), (0.30, 0.255, 0.20))
    A = []
    for i in range(4):
        bm = bmesh.new()
        rough_plank(bm, 11.3 - 0.35 * (i % 2), 0.50, 0.17, (0.12 * (-1) ** i, -0.83 + 0.555 * i, 0.0), i * 3 + 1, 0.004 * (-1) ** i)
        A.append(mk("board", bm, wood))
    strap = m_enamel("StrapSteel", (0.060, 0.058, 0.052), chip=0.9, rust=1.3, rough=(0.45, 0.72))
    bm = bmesh.new()
    for x in (-4.3, -0.2, 4.1):
        box(bm, (x, 0, -0.125), (0.20, 1.16, 0.030), bev=0.02)
        box(bm, (x, 1.13, 0.03), (0.20, 0.035, 0.18), bev=0.02)
        box(bm, (x, -1.13, 0.03), (0.20, 0.035, 0.18), bev=0.02)
        for i in range(4):
            bolt(bm, x + 0.07 * (-1) ** i, -0.83 + 0.555 * i, -0.15, 0.058)
    A.append(mk("straps", bm, strap))
    bm = bmesh.new()
    for x0 in (-2.4, 2.1):
        for k in range(3):
            x = x0 + 0.17 * k
            rope(bm, curve([(x, 1.10, 0.13), (x + 0.02, 1.14, -0.02), (x + 0.03, 1.02, -0.14), (x + 0.05, 0.3, -0.165), (x + 0.02, -0.5, -0.165), (x + 0.03, -1.03, -0.14), (x, -1.14, 0.0), (x, -1.08, 0.13)], 34), 0.060, turns=1.5, seg=6)
        rope(bm, curve([(x0 - 0.1, 0.40, -0.21), (x0 + 0.18, 0.46, -0.25), (x0 + 0.44, 0.40, -0.21)], 14), 0.060, turns=1.5, seg=6)
        rope(bm, curve([(x0 + 0.20, 0.44, -0.24), (x0 + 0.34, 0.10, -0.24), (x0 + 0.28, -0.25, -0.22)], 14), 0.050, turns=1.5, seg=6)
    A.append(mk("lash", bm, m_flat("Hemp", (0.30, 0.225, 0.125), 0.92, var=0.4, bump=0.5, sc=22), limit=8000))
    # ---- steel: five plates, overlapped, welded and bolted
    steel = m_enamel("SidePlate", (0.080, 0.088, 0.062), "cargo_plate.png", (-0.35, 0.02, 2.6, 1.42), ink=(0.56, 0.53, 0.43), chip=0.75, rust=0.85, rough=(0.42, 0.66))
    B = []
    for i in range(5):
        x = -4.6 + 2.3 * i
        zz = -0.035 if i % 2 else 0.035
        bm = bmesh.new()

        def pl(p, x=x, zz=zz, i=i):
            d = rbox(p, (x, 0.02 * (-1) ** i, zz), (1.24, 1.08 - 0.03 * (i % 2), 0.055), 0.014)
            for sx in (-1, 1):
                d = smax(d, (sx * (p.X - x) + p.Y * -1.0) * 0.707 - 1.52, 0.01)
            rn = random.Random(i * 7 + 2)
            for k in range(2):
                cx, cy, r = x + rn.uniform(-0.8, 0.8), rn.uniform(-0.7, 0.7), rn.uniform(0.07, 0.12)
                d = cut(d, ell(p, (cx, cy, zz - 0.075), (r, r, 0.05)), 0.02)
            for sy in (-1, 1):
                d = smin(d, cap(p, (x - 1.22, sy * 1.03, zz - 0.045), (x + 1.22, sy * 1.03, zz - 0.045), 0.030) + 0.008 * np.sin(p.X * 60), 0.012)
            return d + fbm(p, 0.9, 4 + i) * 0.035
        B.append(sculpt("plate%d" % i, (x - 1.32, -1.18, -0.19), (x + 1.32, 1.18, 0.19), 0.021, pl, steel, 1900))
    bm = bmesh.new()
    for i in range(5):
        x = -4.6 + 2.3 * i
        zz = -0.09 if i % 2 else -0.02
        for sx in (-1, 1):
            for y in (-0.78, 0.0, 0.78):
                bolt(bm, x + sx * 0.98, y, zz, 0.062)
    for y in (0.55, -0.55):
        box(bm, (0, y, 0.12), (5.6, 0.07, 0.045), bev=0.02)
    B.append(mk("plbolts", bm, strap, limit=6000))
    # ---- windscreen slats
    grn = m_enamel("SlatPaint", (0.062, 0.070, 0.042), chip=0.8, rust=0.7)
    bm = bmesh.new()
    for i in range(4):
        box(bm, (0, -0.42 + 0.28 * i, 0), (3.32, 0.115, 0.022), (-32, 0, 0), 0.012)
    for x in (-3.36, -1.12, 1.12, 3.36):
        box(bm, (x, 0, 0.03), (0.045, 0.60, 0.13), bev=0.02)
    for y in (-0.61, 0.61):
        box(bm, (0, y, 0.03), (3.42, 0.035, 0.12), bev=0.02)
    C = [mk("slats", bm, grn)]
    bm = bmesh.new()
    for x in (-3.0, 3.0):
        for y in (-0.655, 0.655):
            cyl(bm, (x - 0.16, y, 0.10), (x + 0.16, y, 0.10), 0.045, seg=14)
    for x in (-3.36, -1.12, 1.12, 3.36):
        for y in (-0.45, 0.45):
            bolt(bm, x, y, -0.10, 0.036)
    C.append(mk("slatfit", bm, strap))
    return finish("TK_Side", {"a": {"ArmorWood": A}, "b": {"ArmorSteel": B, "Slats": C}}, pose={"ArmorWood": ((0, 1.6, 0), (0, 0, 0)), "ArmorSteel": ((0, -1.0, 0), (0, 0, 0)), "Slats": ((0, -3.1, 0), (0, 0, 0))}, cam_dir=(0.25, 1.0, 0.18), res=1000)


def build_ward():
    N.clear()
    random.seed(12)
    brass, iron = V2("AntiqueBronze"), V2("ForgedIron")
    lac = m_lacquer("SaneBlack", (0.026, 0.017, 0.017), chip=0.75, rough=(0.20, 0.42))
    red = m_lacquer("SaneRed", (0.150, 0.014, 0.012), chip=0.75, rough=(0.22, 0.42))
    cord = m_flat("Odoshi", (0.210, 0.020, 0.016), 0.82, bump=0.45, sc=24)
    # ---- laced plates like the skirt of a suit of armour, 11.4 long
    A = []
    for r in range(4):
        y1 = 1.02 - 0.56 * r
        bm = bmesh.new()
        n_ = 156

        def lame(u, v, y1=y1, r=r):
            x = -5.65 + 11.3 * v
            s = (v * 44) % 1.0
            return (x, y1 - 0.62 * u, 0.02 + 0.03 * r * 0 - 0.105 * u - 0.030 * abs(math.sin(s * math.pi)) - 0.012 * math.sin(v * 21 + r))
        plate(bm, 7, n_, lame, 0.050)
        A.append(mk("lame", bm, red if r == 0 else lac, limit=2300))
    bm = bmesh.new()
    for r in range(4):
        y1 = 1.02 - 0.56 * r
        for j in range(45):
            x = -5.45 + 10.9 * j / 44
            zf = 0.02 - 0.040
            tubes(bm, [(x, y1 - 0.02, zf - 0.02), (x, y1 - 0.16, zf - 0.055), (x + 0.012, y1 - 0.30, zf - 0.075)], 0.030, 5)
    A.append(mk("odoshi", bm, cord, limit=5200))
    bm = bmesh.new()
    box(bm, (0, 1.09, 0.0), (5.70, 0.055, 0.115), bev=0.025)
    for x in (-5.4, -2.7, 0.0, 2.7, 5.4):                                                 # chrysanthemum-less round bosses, plain family of rings
        ball(bm, (x, 1.09, -0.12), 0.085, 18, 10, (1, 1, 0.6))
        torus(bm, (x, 1.09, -0.115), 0.12, 0.018, 'z', 26, 7)
    for x in (-5.62, 5.62):
        box(bm, (x, -0.05, -0.10), (0.05, 1.10, 0.13), bev=0.02)
    A.append(mk("rail", bm, brass, limit=3400))
    pap = m_paper("TruckSeal", (("cargo_safe.png", 0.0, 0.0, 0.62, 1.15),))
    for x, a in ((-3.6, 3), (-1.2, -4), (1.25, 2), (3.7, -3)):
        bm = bmesh.new()
        plate(bm, 26, 9, lambda u, v: (-0.31 + 0.62 * v, 0.575 - 1.15 * u, -0.02 * math.sin(u * 8 + v * 2) - 0.05 * u ** 2), 0.010)
        q = mk("tseal", bm, pap)
        move([q], (x, 0.30, -0.245), (0, 0, a))
        A.append(q)
    # ---- the ram: two forged blades meeting in a prow, spikes, a straw rope across it
    ram = m_enamel("RamPaint", (0.140, 0.022, 0.018), chip=1.0, rust=1.0, rough=(0.40, 0.66))

    def prow(p):
        q = P3(np.abs(p.X), p.Y, p.Z)
        face = q.X * 0.30 + p.Y * 0.0
        d = rbox(P3(q.X, p.Y, p.Z - face), (2.1, 0, 0), (2.25, 1.26, 0.10), 0.03)
        d = smax(d, (q.X * 0.26 + p.Y * 0.966) - 1.42, 0.03)
        lip = rbox(P3(q.X, p.Y, p.Z - face), (2.1, -1.22, -0.10), (2.27, 0.10, 0.20), 0.04)
        d = smin(d, lip, 0.05)
        for y in (-0.55, 0.25):
            d = smin(d, rbox(P3(q.X, p.Y, p.Z - face), (2.1, y, 0.16), (2.1, 0.07, 0.12), 0.02), 0.02)
        d = smin(d, rbox(p, (0, -0.02, -0.06), (0.11, 1.26, 0.16), 0.05), 0.04)
        return d + fbm(p, 0.8, 8) * 0.05
    B = [sculpt("prow", (-4.5, -1.5, -0.45), (4.5, 1.5, 1.75), 0.036, prow, ram, 9000)]
    bm = bmesh.new()
    for x in (-3.7, -2.65, -1.6, -0.62, 0.62, 1.6, 2.65, 3.7):
        zf = abs(x) * 0.30 - 0.10
        for y in ((-0.72, 0.62) if abs(x) > 1 else (-0.72,)):
            lathe_ = bmesh.new()
            lathe(lathe_, [(0.02, 0.0), (0.20, 0.0), (0.205, 0.05), (0.135, 0.09), (0.125, 0.20), (0.095, 0.62), (0.030, 1.05), (0.004, 1.12)], 8, None)
            o = mk("spike", lathe_, iron, smooth=False)
            move([o], (x, y, zf), aim((x * 0.05, 0.10, -1)))
            B.append(o)
    bm.free()
    bm = bmesh.new()                                                                        # shimenawa: thick in the middle
    P = curve([(-4.0, 0.95, 1.02), (-2.2, 0.55, 0.38), (0, 0.34, -0.34), (2.2, 0.55, 0.38), (4.0, 0.95, 1.02)], 70)
    for s in range(3):
        out, rr = [], []
        for i, c in enumerate(P):
            t = i / 69
            th = 0.09 + 0.13 * math.sin(t * math.pi) ** 1.3
            a = s / 3 * math.tau + i * 0.42
            out.append((c[0], c[1] + th * 0.62 * math.cos(a), c[2] - 0.10 + th * 0.62 * math.sin(a)))
            rr.append(th * 0.66)
        N.tube(bm, out, rr, segs=9, tip=False)
    B.append(mk("shimenawa", bm, m_flat("RamStraw", (0.37, 0.285, 0.155), 0.92, var=0.4, bump=0.5, sc=20), limit=5200))
    white = m_paper("RamShide", c=((0.60, 0.57, 0.49), (0.80, 0.78, 0.71)), burn=0.4)
    for x in (-2.0, 0.0, 2.0):
        bm = bmesh.new()
        for j in range(4):
            x0 = x - 0.16 + 0.11 * (j % 2) + 0.03 * j
            plate(bm, 6, 4, lambda u, v: (x0 + 0.24 * v, 0.20 + 0.10 * abs(x) - 0.20 * j - 0.24 * u, abs(x) * 0.30 - 0.40 - 0.02 * j - 0.03 * u), 0.010)
        B.append(mk("rshide", bm, white))
    return finish("TK_Ward", {"a": {"ArmorLacquer": A}, "b": {"RamSpiked": B}}, pose={"ArmorLacquer": ((0, 1.7, 0), (0, 0, 0)), "RamSpiked": ((0, -1.6, 0), (0, 0, 0))}, cam_dir=(0.30, 1.0, 0.20), res=1000)


def build_road():
    N.clear()
    random.seed(13)
    iron = V2("ForgedIron")
    blk = m_enamel("BarBlack", (0.030, 0.031, 0.030), chip=0.8, rust=0.8, rough=(0.38, 0.62))
    ol = m_enamel("KitOlive", OL, chip=0.65, rust=0.7)
    # ---- bull bar with a kick plate
    bm = bmesh.new()
    tubes(bm, [(-4.1, -0.9, 0.55), (-4.05, 0.2, 0.25), (-3.7, 0.98, 0.0), (-2.6, 1.18, -0.10), (0, 1.22, -0.16), (2.6, 1.18, -0.10), (3.7, 0.98, 0.0), (4.05, 0.2, 0.25), (4.1, -0.9, 0.55)], 0.135, 16, 80)
    tubes(bm, [(-4.05, 0.10, 0.28), (-2.6, 0.22, -0.10), (0, 0.26, -0.18), (2.6, 0.22, -0.10), (4.05, 0.10, 0.28)], 0.115, 14, 50)
    for x in (-2.7, -1.0, 1.0, 2.7):
        z = -0.10 - 0.05 * (1 - abs(x) / 3)
        tubes(bm, [(x, 1.19, z), (x, 0.24, z - 0.02), (x * 1.02, -0.62, z + 0.06)], 0.095, 12)
    A = [mk("bars", bm, blk, limit=7000)]

    def kick(p):
        d = rbox(P3(p.X, p.Y, p.Z - 0.035 * p.X ** 2 + (p.Y + 0.8) * 0.35), (0, -0.86, -0.02), (4.0, 0.42, 0.055), 0.02)
        for x in (-3.1, -2.3, -1.5, 1.5, 2.3, 3.1):
            d = cut(d, cap(p, (x, -0.98, -0.8), (x, -0.98, 1.6), 0.0) - 0.0 + np.maximum(np.abs(p.X - x) - 0.24, np.abs(p.Y + 0.92) - 0.055) * 0 - 0.10, 0.01)
        return d + fbm(p, 0.8, 3) * 0.04
    A.append(sculpt("kick", (-4.2, -1.45, -0.5), (4.2, -0.35, 1.0), 0.034, kick, ol, 4200))
    bm = bmesh.new()
    for x in (-3.4, -0.9, 0.9, 3.4):
        bolt(bm, x, -0.62, 0.035 * x * x - 0.13, 0.07)
    for s in (-1, 1):                                                                       # tow shackles
        x = s * 2.0
        torus(bm, (x, -1.12, -0.02), 0.17, 0.052, 'x', 28, 10)
        box(bm, (x, -0.98, 0.10), (0.085, 0.14, 0.14), bev=0.02)
    A.append(mk("barfit", bm, iron))
    # ---- extra tank: long can in a cradle
    red = m_enamel("TankPaint", OL, "cargo_jerry.png", (0.2, 0.10, 1.3, 1.1), ink=(0.58, 0.55, 0.45), red=(0.55, 0.12, 0.06), chip=0.7, rust=0.8)

    def tank(p):
        d = rbox(p, (0, 0, 0), (1.75, 0.70, 0.50), 0.20)
        for x in (-1.25, -0.62, 0.0, 0.62, 1.25):
            d = cut(d, np.abs(d) + np.abs(p.X - x) * 0.8 - 0.035, 0.03)
        d = smin(d, rbox(p, (0, 0, 0), (1.78, 0.014, 0.525), 0.01), 0.02)
        return d + fbm(p, 1.0, 12) * 0.035
    B = [sculpt("tank", (-1.92, -0.85, -0.65), (1.92, 0.85, 0.65), 0.020, tank, red, 6200)]
    bm = bmesh.new()
    for x in (-0.95, 0.95):
        pr = [(x, 0.60, 0.53), (x, 0.735, 0.34), (x, 0.735, -0.34), (x, 0.60, -0.535), (x, 0.0, -0.545), (x, -0.60, -0.535), (x, -0.735, -0.34), (x, -0.735, 0.34), (x, -0.60, 0.53)]
        for a, b in zip(pr, pr[1:]):
            c = [(a[i] + b[i]) / 2 for i in range(3)]
            v = Vector(b) - Vector(a)
            box(bm, c, (0.10, v.length / 2 + 0.02, 0.022), (math.degrees(math.atan2(v.z, v.y)), 0, 0), 0.010)
        bolt(bm, x, 0.30, -0.56, 0.05)
        box(bm, (x, 0, 0.60), (0.16, 0.55, 0.06), bev=0.02)
    lathe(bm, [(0.02, 0.66), (0.17, 0.66), (0.175, 0.73), (0.14, 0.75), (0.14, 0.80), (0.20, 0.81), (0.205, 0.90), (0.17, 0.93), (0.02, 0.935)], 28)
    fit = mk("cradle", bm, blk)
    B.append(fit)
    # ---- snorkel with a mushroom head
    bm = bmesh.new()
    tubes(bm, [(0, -1.62, 0.55), (0, -1.42, 0.30), (0, -1.15, 0.05), (0, -0.7, 0.0), (0, 1.05, 0.0)], 0.170, 22, 30)
    lathe(bm, [(0.02, 0.98), (0.20, 0.98), (0.205, 1.02), (0.175, 1.05), (0.175, 1.16), (0.30, 1.20), (0.355, 1.26), (0.355, 1.40), (0.32, 1.44), (0.27, 1.60), (0.12, 1.70), (0.02, 1.71)], 40)
    for j in range(20):
        a = j / 20 * math.tau
        box(bm, (0.352 * math.cos(a), 1.33, 0.352 * math.sin(a)), (0.014, 0.065, 0.020), (0, -math.degrees(a), 0), 0.006, 1)
    C = [mk("snork", bm, blk, limit=5200)]
    bm = bmesh.new()
    for y in (-0.55, 0.65):
        torus(bm, (0, y, 0), 0.180, 0.028, 'y', 32, 8)
        box(bm, (0, y, 0.24), (0.10, 0.05, 0.09), bev=0.015)
        cyl(bm, (0.10, y, -0.20), (0.24, y, -0.20), 0.026, seg=10)
    C.append(mk("snkfit", bm, iron))
    # ---- exhaust stack: pierced heat shield, rain flap
    soot = m_enamel("StackSteel", (0.085, 0.074, 0.066), chip=0.9, rust=1.35, rough=(0.45, 0.75))
    bm = bmesh.new()
    lathe(bm, [(0.02, -1.75), (0.150, -1.75), (0.150, 1.42), (0.165, 1.46), (0.165, 1.52), (0.130, 1.53), (0.128, 1.30), (0.02, 1.28)], 32)
    ball(bm, (0, 1.55, 0.155), 0.045, 12, 8)
    box(bm, (0, 1.62, 0.02), (0.165, 0.012, 0.165), (24, 0, 0), 0.008)
    D = [mk("stack", bm, soot)]

    def shield(p):
        r = np.sqrt(p.X ** 2 + p.Z ** 2)
        d = np.maximum(np.abs(r - 0.225) - 0.014, np.abs(p.Y + 0.05) - 1.02)
        a = np.arctan2(p.Z, p.X)
        for row in range(9):
            y = -0.85 + 0.20 * row
            n_ = 9
            s_ = (a / math.tau * n_ + 0.5 * (row % 2)) % 1.0 - 0.5
            hole = np.sqrt((s_ * math.tau * 0.225 / n_) ** 2 + ((p.Y - y) * 0.62) ** 2) - 0.040
            d = smax(d, -hole, 0.006)
        return d
    D.append(sculpt("shield", (-0.30, -1.15, -0.30), (0.30, 1.05, 0.30), 0.0125, shield, blk, 6400))
    bm = bmesh.new()
    for y in (-0.98, 0.88):
        torus(bm, (0, y, 0), 0.232, 0.024, 'y', 32, 8)
        box(bm, (0, y, 0.30), (0.09, 0.045, 0.09), bev=0.015)
    D.append(mk("stkfit", bm, iron))
    # ---- roof rack: tube frame with slats, 7.9 x 8.4
    bm = bmesh.new()
    for y, r in ((0.42, 0.085), (0.0, 0.075)):
        tubes(bm, [(-3.55, y, -4.15), (3.55, y, -4.15), (3.9, y, -3.8), (3.9, y, 3.8), (3.55, y, 4.15), (-3.55, y, 4.15), (-3.9, y, 3.8), (-3.9, y, -3.8), (-3.55, y, -4.15), (-3.4, y, -4.15)], r, 10)
    for x in (-3.9, 3.9):
        for z in (-3.6, -1.8, 0.0, 1.8, 3.6):
            cyl(bm, (x, 0.0, z), (x, 0.42, z), 0.055, seg=10)
            cyl(bm, (x * 0.985, -0.34, z), (x, 0.0, z), 0.070, seg=10) if abs(z) > 1 else None
    for z in (-2.4, 0.0, 2.4):
        for zz in (-4.15, 4.15):
            cyl(bm, (z, 0.0, zz), (z, 0.42, zz), 0.055, seg=10)
    for z in [-3.6 + 0.9 * i for i in range(9)]:
        cyl(bm, (-3.9, 0.0, z), (3.9, 0.0, z), 0.050, seg=10)
    E_ = [mk("rack", bm, blk, limit=9000)]
    bm = bmesh.new()
    for x in (-2.7, -0.9, 0.9, 2.7):
        box(bm, (x, 0.062, 0), (0.42, 0.016, 4.05), bev=0.010)
        for z in [-3.6 + 0.9 * i for i in range(9)]:
            ball(bm, (x, 0.080, z), 0.045, 10, 6, (1, 0.5, 1))
    E_.append(mk("deck", bm, ol))
    return finish("TK_Road", {"a": {"RamBar": A, "Tank": B}, "b": {"Snorkel": C, "Exhaust": D, "Rack": E_}},
                  pose={"RamBar": ((-2.2, 1.9, 0), (0, 0, 0)), "Tank": ((4.4, 2.0, 0), (0, 0, 0)), "Snorkel": ((-5.6, -1.6, 0), (0, 0, 0)), "Exhaust": ((-4.4, -1.6, 0), (0, 0, 0)), "Rack": ((1.6, -2.0, 0.6), (-50, 0, 0))}, cam_dir=(0.10, 1.0, 0.16), res=1000)


if __name__ == "__main__":
    main({"TK_Side": build_side, "TK_Ward": build_ward, "TK_Road": build_road})
