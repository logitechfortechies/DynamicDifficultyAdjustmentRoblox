# spell_unknown.py - the five ??? (0.5%) spells, sculpted and baked in Blender (Dec 22 2026)
#   blender -b --factory-startup --python spell_unknown.py -- ALL | SK_Hyakki SK_HyakkiFuda SK_Katashiro SK_Gashadokuro
#                                                             SK_Oboroguruma SK_Susanoo SK_SusanooStorm
# Folklore subjects, our own designs. Output: Assets\Spells_Unknown\{fbx,tex,preview,manifest}. No emissive materials.
import os, sys, math, random, time
WK = os.path.dirname(os.path.abspath(__file__))
if WK not in sys.path:
    sys.path.insert(0, WK)
from unknown_lib import *
from mathutils import noise as mnoise


def nz(*a):
    return mnoise.noise(Vector(a))


def move(objs, loc, rot=(0, 0, 0), s=1.0):
    """rigidly move finished objects (Roblox space): verts only, so Object-space shaders keep their look"""
    R = Euler([math.radians(a) for a in rot], 'XYZ').to_matrix().to_4x4()
    C = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
    M = C @ Matrix.Translation(Vector(loc)) @ R @ Matrix.Scale(s, 4) @ C.inverted()
    for o in objs:
        o.matrix_world = M @ o.matrix_world
    bpy.context.view_layer.update()
    return objs


def eye(name, c, r, mat):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=36, v_segments=24, radius=r)
    bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(-math.pi / 2, 3, 'X'))
    return N.mkobj(name, bm, mat, loc=r2b(*c))


def tooth(bm, base, tip, r, seg=9, flat=1.0, seed=0, bend=(0, 0, 0)):
    A, B, V = Vector(base), Vector(tip), Vector(bend)
    pts, rs = [], []
    for i in range(7):
        u = i / 6
        pts.append(tuple(A.lerp(B, u) + V * (u * u)))
        rs.append(max(0.006, r * (1 - u ** 1.7) ** 0.75))
    N.tube(bm, pts, rs, segs=seg, tip=True, amp=r * 0.05, seed=seed, flat=flat)


def cloth(bm, x0, x1, y0, y1, rows, cols, zfn, tear, thick=0.035):
    """hanging cloth from y1 down to y0; tear(x, v) -> True where the weave is gone"""
    t = bmesh.new()
    g = []
    for r in range(rows):
        v = r / (rows - 1)
        row = []
        for c in range(cols):
            x = x0 + (x1 - x0) * c / (cols - 1)
            y = y1 + (y0 - y1) * v
            row.append(t.verts.new(r2b(x, y, zfn(x, v))))
        g.append(row)
    for r in range(rows - 1):
        for c in range(cols - 1):
            if not tear(x0 + (x1 - x0) * (c + 0.5) / (cols - 1), (r + 0.5) / (rows - 1)):
                t.faces.new((g[r][c], g[r][c + 1], g[r + 1][c + 1], g[r + 1][c]))
    bmesh.ops.delete(t, geom=[v for v in t.verts if not v.link_faces], context='VERTS')
    for it in range(5):
        new = {}
        for v in t.verts:
            nb = [e.other_vert(v) for e in v.link_edges if e.is_boundary]
            if len(nb) == 2:
                new[v] = v.co.lerp((nb[0].co + nb[1].co) / 2, 0.62)
        for v, c in new.items():
            v.co = c
    for v in t.verts:
        if any(e.is_boundary for e in v.link_edges):
            v.co.z += 0.05 * nz(v.co.x * 9, v.co.z * 9, 5)
            v.co.x += 0.03 * nz(v.co.x * 11, v.co.z * 7, 9)
    bmesh.ops.solidify(t, geom=list(t.faces), thickness=thick)
    vm = {v: bm.verts.new(v.co) for v in t.verts}
    for f in t.faces:
        bm.faces.new([vm[v] for v in f.verts])
    t.free()


def shide(bm, top, w=0.34, h=1.1, seed=0):
    """zig-zag shrine paper"""
    x, y, z = top
    for k in range(4):
        dx = (0.10 if k % 2 else -0.06) * (1 + 0.15 * k)
        box(bm, (x + dx, y - h * (k + 0.5) / 4, z - 0.035 * k), (w / 2, h / 8 + 0.02, 0.012), rot=(6 * (-1) ** k, 10 * nz(seed, k, 1), 14 * (-1) ** k), bev=0.004, seg=1)


# =================================================================== demon faces
def oni_mask(p):
    q = p.mirror()
    d = smin(ell(q, (0, 0.05, 0.25), (1.30, 1.62, 1.05)), ell(q, (0, -1.05, -0.05), (0.92, 0.75, 0.85)), 0.35)
    d = smin(d, ell(q, (0.62, 1.14, -0.32), (0.36, 0.36, 0.36)), 0.22)
    d = smin(d, chain(q, [(0.10, 0.34, -0.94), (0.42, 0.50, -1.00), (0.84, 0.88, -0.76), (1.10, 0.96, -0.38)], [0.17, 0.23, 0.20, 0.09], 0.10), 0.09)
    d = cut(d, cap(q, (0.075, 0.52, -1.10), (0.11, 1.00, -0.92), 0.05, 0.03), 0.06)
    d = cut(d, ell(q, (0.52, 0.19, -1.00), (0.35, 0.18, 0.44), (0, 0, 17)), 0.05)
    d = smin(d, chain(q, [(0.20, 0.05, -0.95), (0.50, -0.05, -0.95), (0.88, 0.20, -0.72)], [0.055, 0.08, 0.05], 0.05), 0.045)
    d = cut(d, chain(q, [(0.24, -0.09, -1.02), (0.55, -0.20, -0.96), (0.86, 0.02, -0.76)], [0.02, 0.035, 0.02]), 0.04)
    d = smin(d, chain(q, [(0, 0.32, -0.92), (0, -0.02, -1.18), (0, -0.27, -1.32)], [0.13, 0.17, 0.21], 0.10), 0.11)
    d = smin(d, ell(q, (0.21, -0.30, -1.08), (0.18, 0.145, 0.21)), 0.06)
    d = cut(d, ell(q, (0.135, -0.41, -1.24), (0.07, 0.07, 0.15)), 0.03)
    for i in range(3):   # snarl wrinkles over the nose bridge
        y = 0.12 - i * 0.105
        d = cut(d, chain(q, [(0.02, y, -1.16 - i * 0.05), (0.18, y + 0.05, -1.05 - i * 0.03)], [0.018, 0.012]), 0.03)
    d = smin(d, ell(q, (0.80, -0.16, -0.60), (0.33, 0.27, 0.35)), 0.13)
    d = cut(d, chain(q, [(0.30, -0.24, -1.12), (0.66, -0.42, -0.95), (0.92, -0.86, -0.60)], [0.03, 0.055, 0.04]), 0.06)
    mouth = smin(ell(q, (0.0, -0.82, -1.02), (0.70, 0.33, 0.66)), ell(q, (0.62, -0.62, -0.80), (0.30, 0.23, 0.52), (0, 0, 30)), 0.10)
    d = smin(d, smax(smax(mouth - 0.115, q.Z + 0.46, 0.05), -(q.Z + 1.17 - 0.34 * q.X * q.X), 0.07), 0.05)
    d = cut(d, mouth, 0.03)
    d = smin(d, ell(q, (0, -1.42, -0.66), (0.33, 0.24, 0.30)), 0.15)
    d = cut(d, chain(q, [(0.0, -1.20, -0.98), (0.40, -1.24, -0.80)], [0.03, 0.02]), 0.05)
    ear = chain(q, [(1.20, 0.05, 0.20), (1.50, 0.42, 0.34), (1.74, 0.92, 0.46)], [0.26, 0.24, 0.03], 0.05, flat=(1.0, 1.0, 2.2))
    d = smin(d, cut(ear, chain(q, [(1.28, 0.10, 0.04), (1.62, 0.70, 0.20)], [0.13, 0.05]), 0.04), 0.07)
    wr = np.sin(q.Y * 15 + q.X * q.X * 5) * np.clip((q.Y - 0.85) * 3, 0, 1) * np.clip((1.0 - q.X) * 2, 0, 1) * np.clip(-q.Z * 1.6, 0, 1)
    d = d - 0.018 * wr
    d = smax(d, p.Z - 0.80, 0.06)
    return d + fbm(p, 2.4, 5, 3) * 0.022


def cart_face(p):
    q = p.mirror()
    d = smin(ell(q, (0, 0.05, 0.32), (1.44, 1.42, 1.0)), rbox(q, (0, -0.1, 0.45), (1.26, 1.15, 0.78), 0.5), 0.3)
    d = smin(d, ell(q, (0, -1.10, -0.10), (1.06, 0.42, 0.78)), 0.25)
    d = smin(d, chain(q, [(0.10, 0.47, -0.92), (0.46, 0.68, -0.96), (0.92, 0.98, -0.70), (1.20, 1.04, -0.30)], [0.15, 0.20, 0.17, 0.07], 0.1), 0.09)
    d = cut(d, cap(q, (0.08, 0.66, -1.08), (0.13, 1.06, -0.86), 0.045, 0.03), 0.06)
    d = cut(d, ell(q, (0.60, 0.27, -0.95), (0.40, 0.31, 0.40)), 0.05)
    s = ell(q, (0.60, 0.27, -0.52), (0.47, 0.47, 0.47))
    d = smin(d, smax(s, (0.36 + (q.X - 0.6) * 0.46) - q.Y, 0.03), 0.05)
    d = smin(d, smax(s, q.Y - (0.07 + (q.X - 0.6) * 0.20), 0.03), 0.05)
    for i in range(3):   # bags under the eyes
        k = 0.12 * i
        d = cut(d, chain(q, [(0.22 - 0.02 * i, 0.02 - k, -0.88 + 0.03 * i), (0.62, -0.20 - k, -0.86 + 0.06 * i), (1.02 + 0.04 * i, 0.04 - k, -0.58 + 0.05 * i)], [0.018, 0.03, 0.015]), 0.045)
    d = smin(d, chain(q, [(0, 0.34, -0.78), (0, -0.02, -1.04), (0, -0.12, -1.10)], [0.15, 0.20, 0.23], 0.1), 0.12)
    d = smin(d, ell(q, (0.27, -0.16, -0.90), (0.21, 0.16, 0.22)), 0.07)
    d = cut(d, ell(q, (0.17, -0.27, -1.05), (0.09, 0.07, 0.15)), 0.03)
    d = smin(d, ell(q, (1.02, -0.30, -0.42), (0.40, 0.44, 0.40)), 0.16)
    d = cut(d, chain(q, [(0.40, -0.12, -0.98), (0.86, -0.38, -0.84), (1.18, -0.95, -0.46)], [0.03, 0.07, 0.04]), 0.07)
    mouth = smin(ell(q, (0, -0.80, -0.86), (0.90, 0.36, 0.72)), ell(q, (0.80, -0.62, -0.62), (0.28, 0.20, 0.42), (0, 0, 30)), 0.12)
    d = smin(d, smax(smax(mouth - 0.13, q.Z + 0.22, 0.06), -(q.Z + 1.10 - 0.32 * q.X * q.X), 0.08), 0.07)
    d = cut(d, mouth, 0.04)
    wr = np.sin(q.Y * 19 + np.cos(q.X * 3) * 2.4) * np.clip((q.Y - 0.98) * 4, 0, 1) * np.clip((1.15 - q.X) * 2, 0, 1) * np.clip(-q.Z * 2, 0, 1)
    d = d - 0.02 * wr
    d = smax(d, p.Z - 0.62, 0.05)
    return d + fbm(p, 2.0, 9, 4) * 0.035 + vnoise(p, 13, 12) * 0.006


# =================================================================== 1. HYAKKI - the night-parade war standard
def build_hyakki():
    N.clear()
    random.seed(108)
    blk = m_lacquer("LacBlack", (0.020, 0.017, 0.018), chip=0.6)
    red = m_lacquer("LacRed", (0.36, 0.030, 0.020), under=(0.05, 0.035, 0.03), chip=0.75, rough=(0.20, 0.40))
    gold, iron, cord, hemp = V2("SacredGold"), V2("ForgedIron"), V2("CrimsonCord"), V2("HempRope")
    paper = m_paper("ShideP", burn=0.6)
    cl = m_cloth("Banner", (0.40, 0.045, 0.035), "banner_ink.png", (0, 6.15, 2.86, 7.15), stain=(0.055, 0.030, 0.025))
    A = []
    bm = bmesh.new()
    cyl(bm, (0, -1.4, 0), (0, 12.6, 0), 0.155, 0.125, 20, 26)
    cyl(bm, (-2.0, 9.86, -0.06), (2.0, 9.86, -0.06), 0.095, 0.095, 16, 12)
    A.append(mk("pole", bm, blk))
    bm = bmesh.new()
    for y in (0.6, 3.4, 5.2, 7.6, 9.55, 10.2, 12.3):
        torus(bm, (0, y, 0), 0.165, 0.045, n=28, seg=10)
    for sx in (-1, 1):
        cyl(bm, (sx * 2.0, 9.86, -0.06), (sx * 2.22, 9.86, -0.06), 0.13, 0.06, 18, 3)
        torus(bm, (sx * 1.98, 9.86, -0.06), 0.115, 0.035, axis='x', n=24, seg=8)
    A.append(mk("gold", bm, gold))

    def zf(x, v):
        return -0.17 - 0.34 * v * (0.35 + 0.65 * math.sin(v * 5.2 + x * 0.9)) + 0.10 * math.sin(x * 4.1 + v * 3.0) * (0.25 + v)

    def tear(x, v):
        edge = 0.90 + 0.10 * nz(x * 1.9, 3.1, 0) - 0.14 * max(0.0, nz(x * 5.5, 9.2, 0))
        side = 1.43 - 0.16 * v * abs(nz(v * 9, 4.0 + (x > 0) * 7, 0))
        hole = nz(x * 1.7 + 11, v * 7.5, 2.2) > 0.50 - 0.16 * v and v > 0.32
        return v > edge or abs(x) > side or hole
    bm = bmesh.new()
    cloth(bm, -1.45, 1.45, 2.35, 9.72, 84, 34, zf, tear)
    A.append(mk("cloth", bm, cl))
    bm = bmesh.new()
    for i in range(10):
        x = -1.32 + i * 0.293
        torus(bm, (x, 9.80, -0.10), 0.145, 0.026, axis='x', n=22, seg=7)
    A.append(mk("ties", bm, cord))
    bm = bmesh.new()
    rope(bm, curve([(-1.95, 9.74, -0.24), (-1.0, 9.12, -0.42), (0, 8.92, -0.48), (1.0, 9.12, -0.42), (1.95, 9.74, -0.24)], 54), 0.105)
    A.append(mk("shime", bm, hemp))
    bm = bmesh.new()
    for i, x in enumerate((-1.3, -0.45, 0.45, 1.3)):
        shide(bm, (x, 9.0 + 0.16 * abs(x), -0.50), seed=i)
    A.append(mk("shide", bm, paper, smooth=False))
    bm, bg = bmesh.new(), bmesh.new()
    for sx in (-1, 1):
        for k in range(3):
            x, z = sx * 2.08 + 0.10 * math.cos(k * 2.1), -0.06 + 0.10 * math.sin(k * 2.1)
            L = 1.0 + 0.42 * k
            N.tube(bm, curve([(sx * 2.06, 9.8, -0.06), (x, 9.8 - L * 0.5, z), (x * 1.01, 9.8 - L, z)], 10), [0.026] * 10, segs=7)
            ball(bg, (x * 1.01, 9.8 - L - 0.13, z), 0.155, 22, 14)
            torus(bg, (x * 1.01, 9.8 - L - 0.14, z), 0.156, 0.018, n=24, seg=6)
        for j in range(16):
            a = j / 16 * math.tau
            N.tube(bm, [(sx * 2.08 + 0.05 * math.cos(a), 8.0, -0.06 + 0.05 * math.sin(a)), (sx * 2.08 + 0.10 * math.cos(a), 7.6, -0.06 + 0.10 * math.sin(a)),
                        (sx * 2.08 + 0.13 * math.cos(a), 7.1 - 0.08 * nz(j, sx, 0), -0.06 + 0.13 * math.sin(a))], [0.018, 0.022, 0.012], segs=5)
    A.append(mk("tassels", bm, cord))
    A.append(mk("suzu", bg, gold))

    # ---- the oni mask that crowns the pole
    B = [sculpt("oni", (-2.0, -2.0, -1.75), (2.0, 2.0, 1.0), 0.0235, oni_mask, red, 15500)]
    bone, dark = m_bone("Fang", ((0.20, 0.13, 0.07), (0.50, 0.41, 0.27), (0.74, 0.67, 0.52)), 2.0), m_bone("Horn", ((0.02, 0.016, 0.014), (0.10, 0.075, 0.055), (0.42, 0.34, 0.24)), 1.2)
    ey = m_eye("OniEye", iris=(0.60, 0.40, 0.08), white=(0.62, 0.47, 0.16), slit=True, veins=1.4)
    for sx in (-1, 1):
        B.append(eye(f"e{sx}", (sx * 0.52, 0.19, -0.70), 0.27, ey))
    bm = bmesh.new()
    for sx in (-1, 1):
        tooth(bm, (sx * 0.47, -0.52, -0.96), (sx * 0.54, -1.18, -1.20), 0.125, seed=1)
        tooth(bm, (sx * 0.31, -1.10, -0.98), (sx * 0.33, -0.55, -1.20), 0.105, seed=2)
    for i in range(7):
        x = -0.30 + i * 0.10
        tooth(bm, (x, -0.48, -1.10 + 0.5 * x * x), (x, -0.76, -1.16 + 0.5 * x * x), 0.062, seg=8, flat=0.7, seed=i)
    for i in range(6):
        x = -0.22 + i * 0.088
        tooth(bm, (x, -1.13, -1.06 + 0.5 * x * x), (x, -0.90, -1.12 + 0.5 * x * x), 0.054, seg=8, flat=0.7, seed=20 + i)
    B.append(mk("teeth", bm, bone))
    bm = bmesh.new()
    N.blob(bm, (0, -0.80, -0.48), (0.80, 0.42, 0.13), 3, 0.12, 5)
    B.append(mk("throat", bm, V2("HollowVoid")))
    bm = bmesh.new()
    for sx in (-1, 1):
        P = curve([(sx * 0.60, 1.25, -0.30), (sx * 0.86, 1.78, -0.50), (sx * 1.12, 2.40, -0.36), (sx * 1.02, 3.00, 0.02), (sx * 0.78, 3.30, 0.34)], 34)
        N.tube(bm, P, [(0.265 * (1 - i / 33) ** 0.72 + 0.012) * (1 + 0.075 * math.sin(i * 1.9) * (1 - i / 33)) for i in range(34)], segs=16, tip=True, amp=0.008, seed=4)
    B.append(mk("horns", bm, dark))
    bm = bmesh.new()
    for i in range(62):
        a = -0.15 + (i / 61) * (math.pi + 0.3)
        ring = random.uniform(0.75, 1.0)
        s = Vector((math.cos(a) * 1.22 * ring, 0.25 + math.sin(a) * 1.30 * ring, 0.55 + random.uniform(-0.1, 0.25)))
        out = Vector((math.cos(a), 0.55 * math.sin(a), 0))
        L = random.uniform(1.8, 3.6)
        P = [s, s + out * 0.42 + Vector((0, 0.18, 0.22)), s + out * 0.72 + Vector((0, -L * 0.42, 0.46)), s + out * (0.62 + 0.3 * random.random()) + Vector((0.2 * random.uniform(-1, 1), -L, 0.42 + 0.3 * random.random()))]
        P = curve([tuple(x) for x in P], 13)
        r0 = random.uniform(0.045, 0.085)
        N.tube(bm, P, [r0 * (0.75 + 0.5 * math.sin(math.pi * min(1, k / 12 + 0.12))) * (1 - (k / 12) ** 3 * 0.85) for k in range(13)], segs=6, tip=True, amp=0.012, seed=i, flat=0.55)
    B.append(mk("mane", bm, m_hair("Mane"), limit=8500))
    move(B, (0, 11.55, -0.72), (-7, 0, 0), 1.02)

    # ---- the war drum
    C = []
    cy, cz = 1.72, -1.35
    bm = bmesh.new()
    loft(bm, [ring_pts((0, cy, cz - 0.95 + 1.9 * i / 18), 1.18 + 0.23 * math.sin(math.pi * i / 18), 60, 'z') for i in range(19)])
    C.append(mk("barrel", bm, red))
    mat, g, b = _hide_mat((0, cy, 2.24, 2.24))
    bm = bmesh.new()
    for s in (-1, 1):
        rows = []
        for i in range(9):
            r = 1.235 * (1 - i / 8) + 0.02
            bul = 0.055 * (1 - (r / 1.235) ** 2)
            rows.append(ring_pts((0, cy, cz + s * (0.955 + bul)), r, 60, 'z'))
        loft(bm, rows, cap_ends=True)
        loft(bm, [ring_pts((0, cy, cz + s * (0.955 - k * 0.075)), 1.24 + 0.012 * k, 60, 'z') for k in range(4)], cap_ends=False)
    C.append(mk("hide", bm, mat))
    bm = bmesh.new()
    for s in (-1, 1):
        for row_ in range(2):
            for i in range(34):
                a = (i + 0.5 * row_) / 34 * math.tau
                zz = cz + s * (0.885 - row_ * 0.125)
                R = 1.262 + row_ * 0.016
                ball(bm, (R * math.cos(a), cy + R * math.sin(a), zz), 0.046, 8, 6)
    for sx in (-1, 1):
        torus(bm, (sx * 1.46, cy - 0.10, cz), 0.21, 0.038, axis='z', n=26, seg=8)
        box(bm, (sx * 1.40, cy + 0.10, cz), (0.10, 0.16, 0.16), bev=0.03)
    C.append(mk("studs", bm, iron))
    bm = bmesh.new()
    for s in (-1, 1):
        box(bm, (0, 0.30, cz + s * 0.62), (1.35, 0.13, 0.13), bev=0.035)
        for sx in (-1, 1):
            box(bm, (sx * 0.98, 0.72, cz + s * 0.62), (0.13, 0.62, 0.12), rot=(0, 0, -sx * 24), bev=0.035)
    for sx in (-1, 1):
        box(bm, (sx * 1.18, 0.30, cz), (0.12, 0.12, 0.80), bev=0.035)
    C.append(mk("stand", bm, blk))
    bm = bmesh.new()
    for k in range(-1, 2):
        torus(bm, (0, cy, cz + k * 0.11), 1.425, 0.05, axis='z', n=64, seg=8)
    C.append(mk("belt", bm, cord))
    return finish("SK_Hyakki", {"a": {"Standard": A}, "b": {"Mask": B}, "c": {"Drum": C}}, cam_dir=(0.42, 0.95, 0.10))


def _hide_mat(rect):
    mat = bpy.data.materials.new("Hide")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    b = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(b.outputs["BSDF"], out.inputs["Surface"])
    g = MV.G(mat)
    n = g.noise(2.4, 8, 0.64, 0.6)
    ink, _, _ = mask_img(g, "drum_ink.png", *rect)
    col = g.ramp(n, [(0.25, (0.27, 0.18, 0.10)), (0.55, (0.52, 0.40, 0.25)), (0.85, (0.68, 0.57, 0.40))])
    col = g.mix(g.math('MULTIPLY', ink, 0.92), col, (0.018, 0.014, 0.014))
    st = g.mr(g.noise(1.3, 9, 0.72, 1.0), 0.60, 0.68)
    col = g.mix(g.math('MULTIPLY', st, 0.7), col, (0.13, 0.020, 0.015))
    col = g.mix(g.math('MULTIPLY', g.crevice(0.3), 0.8), col, (0.05, 0.03, 0.02))
    MV._finish(g, b, col, g.mr(n, 0.2, 0.8, 0.5, 0.75), 0.0, n, 0.3, 0.02)
    return mat, g, b


# =================================================================== the command ofuda stuck to every thrall's forehead
def build_fuda():
    N.clear()
    pm = m_paper("Fuda", (("fuda_ink.png", 0, -0.86, 0.66, 1.66),), burn=0.8)
    cord = V2("CrimsonCord")

    def f(u, v):
        x = (v - 0.5) * 0.66 * (1 - 0.03 * u)
        y = -u * 1.70
        z = -0.02 - 0.10 * math.sin(u * 2.2) - 0.16 * max(0, u - 0.72) ** 1.3 * 6 * (0.6 + 0.4 * math.sin(v * 5)) + 0.03 * math.cos((v - 0.5) * 3)
        return (x, y, z)
    bm = bmesh.new()
    plate(bm, 46, 20, f, 0.022)
    o1 = mk("paper", bm, pm)
    bm = bmesh.new()
    for sx in (-1, 1):
        N.tube(bm, curve([(sx * 0.30, -0.04, -0.02), (sx * 0.38, -0.30, -0.05), (sx * 0.36, -0.75, -0.08)], 12), [0.022] * 12, segs=7)
        ball(bm, (sx * 0.36, -0.79, -0.08), 0.045, 12, 8)
    o2 = mk("cord", bm, cord)
    return finish("SK_HyakkiFuda", {"a": {"Fuda": [o1, o2]}}, cam_dir=(0.35, 0.95, 0.12), res=520)


# =================================================================== 2. KATASHIRO - folded ofuda soldier
def pleat(c, rx, rz, n, zig, sq=2.6, ph=0.0, jag=0.0, seed=0):
    out = []
    for i in range(n):
        a = i / n * math.tau + ph
        ca, sa = math.cos(a), math.sin(a)
        k = (abs(ca) ** sq + abs(sa) ** sq) ** (-1.0 / sq)
        k *= 1 + zig * (1 if i % 2 else -1)
        out.append((c[0] + rx * ca * k, c[1] + (jag * nz(i * 0.7, seed, 0) if jag else 0), c[2] + rz * sa * k))
    return out


def build_katashiro():
    N.clear()
    random.seed(7)
    kp = m_paper("KataPaper", (("kata_ink.png", 0, 2.4, 3.0, 4.8),), burn=0.7)
    crest = m_paper("KataCrest", (("kata_crest.png", 0, 3.86, 1.15, 1.15),), c=((0.66, 0.61, 0.50), (0.84, 0.80, 0.71)), burn=0.4)
    facep = m_paper("KataFace", (("kata_face.png", 0, 5.00, 0.66, 1.36),), c=((0.68, 0.60, 0.42), (0.84, 0.77, 0.58)), burn=0.8)
    hat = m_paper("KataHat", (("kata_ink.png", 0, 5.75, 3.2, 1.6),), c=((0.46, 0.39, 0.27), (0.68, 0.60, 0.45)), burn=1.0)
    flag = m_paper("KataFlag", (("kata_flag.png", 0, 7.15, 0.92, 2.3),), burn=0.9)
    cord, steel, blk = V2("CrimsonCord"), V2("DamascusSteel"), m_lacquer("KLac", (0.022, 0.018, 0.018), chip=0.7)
    gold = V2("SacredGold")
    body = []
    bm = bmesh.new()   # hakama: 30 knife pleats, singed hem
    rows = []
    for i in range(15):
        t = i / 14
        rows.append(pleat((0, 2.86 - 2.72 * t, 0.02 * t), 0.60 + 0.70 * t ** 0.85, 0.40 + 0.58 * t ** 0.9, 60, 0.015 + 0.085 * t, jag=0.16 * (t > 0.99), seed=3))
    loft(bm, rows)
    body.append(mk("hakama", bm, kp, smooth=False))
    bm = bmesh.new()   # kimono body
    prof = [(2.80, 0.62, 0.42), (3.10, 0.64, 0.44), (3.45, 0.72, 0.47), (3.85, 0.84, 0.50), (4.20, 0.94, 0.50), (4.45, 0.98, 0.46), (4.62, 0.82, 0.40), (4.76, 0.46, 0.32), (4.90, 0.27, 0.25)]
    loft(bm, [pleat((0, y, 0), a, b, 44, 0.006, 3.0) for y, a, b in prof])
    body.append(mk("torso", bm, crest))
    bm = bmesh.new()   # crossed lapels, three layers
    for k in range(3):
        for sx in (-1, 1):
            off = 0.035 * k

            def f(u, v, sx=sx, off=off, k=k):
                x = sx * (0.42 - 0.62 * u) + sx * (v - 0.5) * 0.20 + sx * 0.05 * k
                y = 4.78 - 1.85 * u
                z = -(0.36 + 0.17 * math.sin(min(1, u * 1.5) * math.pi / 2)) - 0.045 - (0.02 if sx > 0 else 0) + off * 0.6
                return (x, y, z)
            plate(bm, 12, 4, f, 0.022)
    body.append(mk("lapels", bm, kp, smooth=False))
    bm = bmesh.new()
    loft(bm, [pleat((0, 2.68 + 0.52 * i / 5, 0), 0.70 + 0.03 * math.sin(i / 5 * math.pi), 0.50 + 0.02 * math.sin(i / 5 * math.pi), 44, 0.004, 3.0) for i in range(6)])
    body.append(mk("obi", bm, blk))
    bm = bmesh.new()   # mizuhiki cord and knot
    for k in range(4):
        N.tube(bm, pleat((0, 2.84 + 0.065 * k, 0), 0.745, 0.545, 44, 0.0, 3.0), [0.03] * 44, segs=7, closed=True)
    for sx in (-1, 1):
        for k in range(3):
            r = 0.17 + 0.05 * k
            N.tube(bm, [(sx * (0.06 + r + r * math.cos(a)), 2.94 + r * 0.72 * math.sin(a), -0.62 - 0.03 * k) for a in [i / 22 * math.tau for i in range(22)]], [0.022] * 22, segs=6, closed=True)
        N.tube(bm, curve([(0, 2.94, -0.62), (sx * 0.12, 2.5, -0.74), (sx * 0.20, 2.05, -0.80)], 10), [0.028] * 10, segs=6)
    body.append(mk("knot", bm, cord))
    bm = bmesh.new()   # blank paper head under the hanging face-ofuda
    ball(bm, (0, 5.22, 0), 0.50, 28, 18, (0.86, 1.08, 0.88))
    cyl(bm, (0, 4.70, 0), (0, 5.0, 0), 0.22, 0.24, 18, 2)
    body.append(mk("head", bm, kp))
    bm = bmesh.new()

    def ff(u, v):
        x = (v - 0.5) * 0.66
        return (x, 5.68 - 1.36 * u, -0.50 - 0.05 * math.cos(x * 4) - 0.13 * u * u + 0.04 * math.sin(u * 7) * u)
    plate(bm, 26, 12, ff, 0.02)
    body.append(mk("face", bm, facep))
    bm = bmesh.new()   # pleated kasa
    rows = [pleat((0, 6.52 - 1.04 * (i / 12) ** 0.86, 0), 0.05 + 1.55 * i / 12, 0.05 + 1.55 * i / 12, 72, 0.028 * min(1, i / 4), 2.0, jag=0.06 * (i == 12), seed=8) for i in range(13)]
    rows += [pleat((0, 6.40 - 1.0 * (i / 12) ** 0.86, 0), 0.05 + 1.50 * i / 12, 0.05 + 1.50 * i / 12, 72, 0.028 * min(1, i / 4), 2.0) for i in range(12, -1, -2)]
    loft(bm, rows)
    body.append(mk("kasa", bm, hat, smooth=False))
    bm = bmesh.new()
    torus(bm, (0, 6.50, 0), 0.14, 0.05, n=22, seg=8)
    for sx in (-1, 1):
        N.tube(bm, curve([(sx * 0.62, 5.88, -0.1), (sx * 0.47, 5.2, -0.18), (sx * 0.16, 4.72, -0.42), (0, 4.62, -0.46)], 14), [0.026] * 14, segs=6)
    body.append(mk("hatcord", bm, cord))
    bm = bmesh.new()   # back banner
    cyl(bm, (0, 3.0, 0.55), (0, 8.55, 0.72), 0.045, 0.04, 12, 8)
    cyl(bm, (-0.06, 8.38, 0.71), (0.98, 8.38, 0.71), 0.034, 0.03, 10, 3)
    body.append(mk("fpole", bm, blk))
    bm = bmesh.new()

    def tz(x, v):
        return 0.72 + 0.16 * v * math.sin(v * 5 + x * 2.5)
    cloth(bm, -0.46, 0.46, 6.0, 8.3, 30, 12, tz, lambda x, v: v > 0.90 + 0.12 * nz(x * 6, 2, 0), 0.02)
    fo = mk("flag", bm, flag)
    move([fo], (0.50, 0, 0))
    body.append(fo)

    def arm(sx, hand, spear):
        """parts around the shoulder pivot; hand = where the fist closes"""
        out = []
        H_ = Vector(hand)
        dirv = H_.normalized()
        side = Vector((1, 0, 0)) if abs(dirv.x) < 0.8 else Vector((0, 1, 0))
        u = (side - dirv * side.dot(dirv)).normalized()
        w = dirv.cross(u)
        L = H_.length
        bm = bmesh.new()
        rows = []
        for i in range(12):
            t = i / 11
            c = dirv * (L * 0.90 * t)
            ru, rw = 0.30 + 0.17 * t, 0.36 + 0.36 * t ** 1.2
            drop = Vector((0, -0.34 * t ** 1.5, 0))
            ring = []
            for j in range(40):
                a = j / 40 * math.tau
                k = 1 + (0.02 + 0.05 * t) * (1 if j % 2 else -1)
                ring.append(tuple(c + drop * (0.5 - 0.5 * math.sin(a)) + u * math.cos(a) * ru * k + w * math.sin(a) * rw * k))
            rows.append(ring)
        for i in range(4, 0, -1):    # inside of the sleeve
            t = i / 4
            rows.append([tuple(Vector(p) * 0.0 + (dirv * (L * 0.90 * t * 0.9)) + (Vector(p) - dirv * (L * 0.90)) * 0.72) for p in rows[11]])
        loft(bm, rows)
        out.append(mk("sleeve", bm, kpA, smooth=False))
        bm = bmesh.new()
        N.tube(bm, [tuple(dirv * L * t) for t in (0.35, 0.6, 0.85, 1.0)], [0.15, 0.14, 0.12, 0.13], segs=10, tip=False)
        box(bm, tuple(H_), (0.13, 0.17, 0.17), bev=0.05)
        for k in range(4):
            torus(bm, (H_.x, H_.y, H_.z + 0.12 - 0.08 * k), 0.12, 0.045, axis='z', n=16, seg=7)
        out.append(mk("fist", bm, kpA))
        bm, bc = bmesh.new(), bmesh.new()    # laced paper shoulder lames
        for k in range(6):
            def fs(uu, v, k=k):
                a = (v - 0.5) * 1.5
                rr = 0.60 + 0.045 * k + 0.05 * uu
                return (sx * (0.02 + rr * math.cos(a) * 0.95), 0.32 - 0.21 * k - 0.27 * uu, rr * math.sin(a) * 1.05)
            plate(bm, 5, 16, fs, 0.035)
            for m in range(6):
                a = (m / 5 - 0.5) * 1.3
                rr = 0.67 + 0.045 * k
                box(bc, (sx * (0.02 + rr * math.cos(a) * 0.95), 0.16 - 0.21 * k, rr * math.sin(a) * 1.05), (0.022, 0.085, 0.035), rot=(0, -math.degrees(a) * sx, 0), bev=0.01, seg=1)
        out.append(mk("sode", bm, kpA))
        out.append(mk("lace", bc, cord))
        if spear:
            hx, hy = H_.x, H_.y
            bm = bmesh.new()
            cyl(bm, (hx, hy, 3.0), (hx, hy, -5.0), 0.075, 0.07, 14, 30)
            out.append(mk("shaft", bm, blk))
            bm = bmesh.new()

            def fw(uu, v):
                a = uu * 30 + 0.0
                return (hx + 0.095 * math.cos(a), hy + 0.095 * math.sin(a), 2.4 - uu * 6.6 + (v - 0.5) * 0.20)
            plate(bm, 170, 3, fw, 0.012)
            out.append(mk("wrap", bm, kpA))
            bm = bmesh.new()
            rows = []
            for i in range(22):
                t = i / 21
                z = -5.0 - 1.95 * t
                ww = 0.09 + 0.155 * math.sin(min(1, t * 1.7) * math.pi * 0.62) * (1 - max(0, t - 0.55) / 0.45) ** 0.9 * (1 if t < 0.999 else 0.02) if t > 0.07 else 0.085
                ww = max(0.006, ww * (1 - max(0, t - 0.92) / 0.08 * 0.9))
                th = max(0.004, 0.052 * (1 - t ** 3))
                rows.append([(hx + ww, hy, z), (hx + ww * 0.45, hy + th, z), (hx + ww * 0.12, hy + th * 0.55, z), (hx - ww * 0.12, hy + th * 0.55, z), (hx - ww * 0.45, hy + th, z),
                             (hx - ww, hy, z), (hx - ww * 0.45, hy - th, z), (hx - ww * 0.12, hy - th * 0.55, z), (hx + ww * 0.12, hy - th * 0.55, z), (hx + ww * 0.45, hy - th, z)])
            loft(bm, rows)
            out.append(mk("blade", bm, steel, smooth=False))
            bm = bmesh.new()
            for z in (-4.92, -4.72, 2.92):
                torus(bm, (hx, hy, z), 0.095, 0.034, axis='z', n=20, seg=8)
            out.append(mk("fit", bm, gold))
            bm = bmesh.new()
            for j in range(34):
                a = j / 34 * math.tau
                r = 0.10 + 0.05 * (j % 3)
                N.tube(bm, curve([(hx + 0.08 * math.cos(a), hy + 0.08 * math.sin(a), -4.70), (hx + (r + 0.10) * math.cos(a), hy + (r + 0.08) * math.sin(a) - 0.10, -4.52),
                                  (hx + r * math.cos(a), hy - 0.52 + 0.10 * math.sin(a) - 0.12 * nz(j, 1, 1), -4.42)], 7), [0.02] * 7, segs=5)
            out.append(mk("tassel", bm, cord))
        return out
    global kpA
    kpA = m_paper("KataArm", (("kata_ink.png", 0, 0, 3.0, 3.0),), burn=0.8)
    R = arm(1, (0.06, -1.05, -1.05), True)
    L = arm(-1, (2.00, -1.00, -1.95), False)
    return finish("SK_Katashiro", {"a": {"Body": body}, "b": {"ArmR": R, "ArmL": L}},
                  pose={"ArmR": ((0.98, 4.34, 0), (0, 0, 0)), "ArmL": ((-0.98, 4.34, 0), (0, 0, 0))}, cam_dir=(0.62, 0.85, 0.16))


# =================================================================== 3. GASHADOKURO - the starving giant
def skull(p):
    q = p.mirror()
    d = smin(ell(q, (0, 0.47, 0.17), (0.71, 0.68, 0.90)), ell(q, (0, 0.30, -0.42), (0.60, 0.40, 0.42)), 0.12)
    d = smin(d, ell(q, (0, -0.08, -0.18), (0.44, 0.42, 0.50)), 0.12)
    d = smin(d, rbox(q, (0, -0.40, -0.54), (0.31, 0.27, 0.27), 0.14), 0.10)
    d = smin(d, chain(q, [(0.03, 0.15, -0.80), (0.28, 0.21, -0.80), (0.52, 0.12, -0.66), (0.62, 0.0, -0.46)], [0.09, 0.115, 0.10, 0.06], 0.05), 0.07)
    d = smin(d, chain(q, [(0.20, -0.26, -0.78), (0.40, -0.25, -0.68), (0.58, -0.15, -0.44)], [0.10, 0.105, 0.075], 0.05), 0.06)
    d = cut(d, ell(q, (0.80, 0.10, -0.30), (0.20, 0.36, 0.38)), 0.12)
    d = smin(d, chain(q, [(0.56, -0.16, -0.46), (0.70, -0.14, -0.16), (0.66, -0.10, 0.12)], [0.065, 0.05, 0.06], 0.03, flat=(1.5, 0.9, 1.0)), 0.035)
    d = cut(d, ell(q, (0.285, 0.0, -0.86), (0.205, 0.175, 0.42), (0, 0, 14)), 0.045)
    d = cut(d, ell(q, (0.25, -0.02, -0.40), (0.17, 0.14, 0.30)), 0.05)
    d = cut(d, smin(ell(q, (0.075, -0.27, -0.88), (0.075, 0.13, 0.24)), ell(q, (0.0, -0.14, -0.86), (0.055, 0.11, 0.20)), 0.03), 0.02)
    d = smin(d, chain(q, [(0, -0.05, -0.90), (0, -0.13, -0.95)], [0.045, 0.02]), 0.03)
    for i in range(7):     # tooth roots
        a = math.radians(6 + i * 12.5)
        x, z = 0.315 * math.sin(a), -0.52 - 0.30 * math.cos(a)
        d = smin(d, cap(q, (x, -0.44, z + 0.01), (x, -0.63, z), 0.038, 0.046), 0.03)
    d = cut(d, ell(q, (0.44, -0.42, -0.62), (0.10, 0.13, 0.13)), 0.08)
    # crushed hole and cracks (one side only)
    hole = ell(p, (-0.44, 0.92, -0.22), (0.24, 0.24, 0.24)) + vnoise(p, 7, 3) * 0.075
    inner = ell(p, (0, 0.46, 0.15), (0.60, 0.57, 0.78))
    shellcut = smax(hole, -inner - 0.55, 0.0)
    d = cut(d, shellcut, 0.012)
    d = np.where(hole < 0.03, np.maximum(d, -inner), d)
    for pts in ([(-0.30, 0.82, -0.52), (-0.16, 0.66, -0.76), (-0.20, 0.50, -0.86), (-0.10, 0.34, -0.86)], [(-0.62, 0.86, 0.02), (-0.70, 0.70, 0.30), (-0.62, 0.62, 0.55)], [(-0.24, 1.08, -0.02), (-0.02, 1.16, 0.22), (0.10, 1.08, 0.52)]):
        d = cut(d, chain(p, pts, [0.022, 0.018, 0.014, 0.008][:len(pts)], 0.01), 0.008)
    d = cut(d, ell(q, (0, -0.28, 0.45), (0.17, 0.2, 0.24)), 0.05)
    return d + fbm(p, 3.2, 21, 4) * 0.016


def jaw(p):
    q = p.mirror()
    d = chain(q, [(0, -0.93, -0.80), (0.20, -0.92, -0.76), (0.42, -0.84, -0.42), (0.55, -0.70, -0.06)], [0.125, 0.12, 0.105, 0.11], 0.05, flat=(1.15, 0.78, 1.15))
    d = smin(d, chain(q, [(0.55, -0.72, -0.06), (0.60, -0.42, 0.05), (0.62, -0.20, 0.06)], [0.13, 0.10, 0.065], 0.05, flat=(1.7, 1, 0.8)), 0.05)
    d = smin(d, chain(q, [(0.58, -0.50, -0.08), (0.585, -0.26, -0.20)], [0.08, 0.035], 0.05, flat=(1.8, 1, 0.8)), 0.05)
    d = smin(d, ell(q, (0.10, -1.03, -0.82), (0.13, 0.08, 0.09)), 0.06)
    for i in range(7):
        a = math.radians(6 + i * 12.5)
        x, z = 0.29 * math.sin(a), -0.50 - 0.29 * math.cos(a)
        d = smin(d, cap(q, (x, -0.92, z), (x, -0.78, z), 0.046, 0.05), 0.035)
    return d + fbm(p, 3.2, 27, 4) * 0.014


def longbone(p, L, r, two=False):
    if not two:
        d = chain(p, [(0.05, 0.02, 0), (0.0, -0.28, 0), (0.02, -L * 0.5, 0.05), (0, -L + 0.30, 0), (0, -L + 0.05, 0)], [r * 1.5, r * 0.95, r * 0.80, r * 0.95, r * 1.25], 0.12)
        d = smin(d, ell(p, (0.10, 0.02, 0), (r * 1.9, r * 1.7, r * 1.8)), 0.10)
        d = smin(d, ell(p, (r * 1.1, -L + 0.06, 0), (r * 1.15, r * 1.2, r * 1.35)), 0.06)
        d = smin(d, ell(p, (-r * 1.1, -L + 0.06, 0), (r * 1.15, r * 1.2, r * 1.35)), 0.06)
        d = cut(d, ell(p, (0, -L + 0.18, r * 1.9), (r * 0.9, r * 1.1, r)), 0.05)
    else:
        a = chain(p, [(0.10, 0.10, 0.04), (0.13, -0.35, 0.06), (0.20, -L * 0.5, 0.0), (0.12, -L + 0.18, 0), (0.09, -L, 0)], [r * 1.25, r * 0.85, r * 0.66, r * 0.75, r * 1.0], 0.1)
        b = chain(p, [(-0.11, 0.0, -0.02), (-0.15, -0.35, -0.05), (-0.22, -L * 0.5, -0.04), (-0.15, -L + 0.18, 0), (-0.12, -L, 0)], [r * 1.05, r * 0.7, r * 0.62, r * 0.85, r * 1.2], 0.1)
        d = smin(a, b, 0.015)
        d = smin(d, ell(p, (0.07, 0.17, 0.10), (r * 1.25, r * 1.4, r * 1.0)), 0.08)
    return d + fbm(p, 2.6, 31, 4) * 0.016


FINGERS = [(-0.30, -13, 0.96), (-0.10, -4, 1.10), (0.10, 5, 1.04), (0.29, 14, 0.86)]


def hand(p):
    d = None
    rs = np.random.default_rng(3)
    for i in range(8):       # carpals
        c = (-0.21 + 0.14 * (i % 4), -0.10 - 0.15 * (i // 4), 0.02 * (-1) ** i)
        e = ell(p, c, (0.095, 0.095, 0.10))
        d = e if d is None else smin(d, e, 0.02)

    def finger(d, root, ang, k, thumb=False):
        a = math.radians(ang)
        dr = Vector((math.sin(a), -math.cos(a), 0))
        P = Vector(root)
        seg = [0.52, 0.42, 0.30, 0.30] if not thumb else [0.36, 0.36, 0.34]
        curl = [6, 22, 26, 22] if not thumb else [18, 22, 20]
        th = 0.0
        r = 0.078
        for s, L in enumerate(seg):
            th += math.radians(curl[s])
            v = Vector((dr.x * math.cos(th), dr.y * math.cos(th), -math.sin(th)))
            Q = P + v * L * k
            last = s == len(seg) - 1
            b = chain(p, [tuple(P + v * 0.02), tuple(P.lerp(Q, 0.5)), tuple(Q - v * 0.02)], [r * 1.35, r * 0.72, r * (1.28 if not last else 0.10)], 0.05)
            d = smin(d, b, 0.012)
            P = Q
            r *= 0.90
        return d
    for x, ang, k in FINGERS:
        d = finger(d, (x * 0.72, -0.30, 0.0), ang, k)
    d = finger(d, (0.30, -0.12, -0.05), 52, 0.95, True)
    return d + fbm(p, 4.0, 41, 3) * 0.011


def vertebra(p):
    d = smin(rbox(p, (0, 0, -0.06), (0.21, 0.125, 0.17), 0.07), ell(p, (0, 0.09, -0.06), (0.23, 0.05, 0.19)), 0.03)
    d = smin(d, ell(p, (0, -0.09, -0.06), (0.23, 0.05, 0.19)), 0.03)
    q = p.mirror()
    d = smin(d, chain(q, [(0.12, 0.02, 0.10), (0.30, 0.05, 0.16), (0.44, 0.07, 0.20)], [0.07, 0.05, 0.065], 0.03), 0.04)
    d = smin(d, chain(p, [(0, 0.0, 0.14), (0, -0.05, 0.34), (0, -0.16, 0.56)], [0.08, 0.055, 0.075], 0.03, flat=(1.4, 1, 1)), 0.05)
    return d + fbm(p, 6, 51, 3) * 0.010


def build_gasha():
    N.clear()
    random.seed(44)
    bone = m_bone("Bone", scale=1.0)
    boneS = m_bone("BoneSkull", ((0.11, 0.075, 0.05), (0.40, 0.33, 0.23), (0.66, 0.59, 0.46)), 1.3)
    teeth = m_bone("Teeth", ((0.10, 0.06, 0.03), (0.42, 0.33, 0.19), (0.66, 0.57, 0.40)), 2.4)
    hemp, paper = V2("HempRope"), m_paper("GShide", burn=1.0)
    rag = m_cloth("Rag", (0.10, 0.075, 0.060), stain=(0.03, 0.022, 0.018), weave=26)
    iron = V2("ForgedIron")
    # skull pivot = top of the neck, jaw pivot = the hinge
    SK = [sculpt("skull", (-0.95, -0.85, -1.15), (0.95, 1.30, 1.20), 0.0135, skull, boneS, 15800)]
    bm = bmesh.new()
    for i in range(14):
        a = math.radians(-81 + i * 12.46)
        if i in (2, 9):
            continue
        x, z = 0.315 * math.sin(a), -0.52 - 0.30 * math.cos(a)
        w = 0.050 if abs(i - 6.5) < 3 else 0.060
        L = (0.17 if abs(i - 6.5) > 2 else 0.14) * random.uniform(0.85, 1.1) + (0.07 if i in (4, 10) else 0)
        N.tube(bm, [(x, -0.60, z), (x * 1.01, -0.60 - L * 0.55, z - 0.012), (x * 0.99, -0.60 - L, z)], [w * 0.8, w, w * (0.35 if i in (4, 10) else 0.72)], segs=10, tip=False, amp=0.006, seed=i, flat=0.72)
    SK.append(mk("upper", bm, teeth, sub=1, limit=2600))
    JW = [sculpt("jaw", (-0.85, -1.20, -1.10), (0.85, -0.05, 0.30), 0.0135, jaw, boneS, 8200)]
    bm = bmesh.new()
    for i in range(14):
        a = math.radians(-81 + i * 12.46)
        if i in (5, 11):
            continue
        x, z = 0.29 * math.sin(a), -0.50 - 0.29 * math.cos(a)
        L = 0.15 * random.uniform(0.8, 1.1)
        N.tube(bm, [(x, -0.80, z), (x, -0.80 + L * 0.55, z - 0.01), (x, -0.80 + L, z)], [0.042, 0.05, 0.036], segs=10, tip=False, amp=0.006, seed=40 + i, flat=0.72)
    JW.append(mk("lower", bm, teeth, sub=1, limit=2400))
    move(JW, (0, 0.18, -0.05))        # hinge at the origin

    # torso, y = 0 at the shoulders
    spine = curve([(0, -5.2, 0.10), (0, -3.6, 0.42), (0, -2.0, 0.80), (0, -0.7, 0.72), (0, 0.25, 0.28), (0, 0.85, -0.18)], 19)
    vb = sculpt("vert", (-0.62, -0.40, -0.36), (0.62, 0.30, 0.75), 0.02, vertebra, bone, 760)
    T = []
    for i, c in enumerate(spine):
        a, b = Vector(spine[max(0, i - 1)]), Vector(spine[min(len(spine) - 1, i + 1)])
        t = (b - a).normalized()
        o = vb.copy()
        o.data = vb.data.copy()
        bpy.context.scene.collection.objects.link(o)
        s = 1.12 if i < 11 else 1.12 - (i - 10) * 0.055
        move([o], c, (math.degrees(math.atan2(t.z, t.y)), random.uniform(-5, 5), random.uniform(-3, 3)), s)
        T.append(o)
    bpy.data.objects.remove(vb, do_unlink=True)
    RB = []
    ws = [0.62, 0.82, 0.96, 1.02, 1.05, 1.04, 0.98, 0.88, 0.72, 0.52]
    bm = bmesh.new()
    for i, w in enumerate(ws):
        y = 0.02 - 0.275 * i
        zs = np.interp(y, [p_[1] for p_ in spine], [p_[2] for p_ in spine])
        for sx in (-1, 1):
            P = [(sx * 0.12, y + 0.03, zs + 0.05), (sx * 0.62 * w, y + 0.10, zs + 0.16), (sx * 1.22 * w, y - 0.12, zs - 0.42), (sx * 1.26 * w, y - 0.40, zs - 1.10), (sx * 0.86 * w, y - 0.60, zs - 1.62), (sx * 0.24, y - 0.62 + 0.03 * i, zs - 1.82)]
            n = 30
            if i >= 7:
                P = P[:5 if i == 7 else 4]
            if (i, sx) in ((3, -1), (5, 1)):    # broken ribs
                P = P[:4]
            P = curve(P, n)
            k = [0.098 * (1 - 0.35 * j / (n - 1)) * (1 + 0.06 * math.sin(j * 1.3 + i)) for j in range(n)]
            N.tube(bm, P, k, segs=12, tip=i >= 7, amp=0.014, seed=i * 3 + sx, flat=0.62)
    RB.append(mk("ribs", bm, bone))

    def girdle(p):
        q = p.mirror()
        d = chain(p, [(0, -0.40, -1.13), (0, -0.75, -1.12), (0, -1.6, -1.02), (0, -2.02, -0.92)], [0.20, 0.15, 0.17, 0.06], 0.05, flat=(0.72, 1.0, 1.9))
        d = smin(d, chain(q, [(0.16, -0.36, -1.12), (0.75, -0.16, -1.02), (1.25, -0.02, -0.60), (1.62, 0.02, -0.10)], [0.11, 0.075, 0.075, 0.12], 0.05), 0.04)
        sc = ell(q, (1.02, -0.72, 0.86), (0.50, 0.80, 0.085), (12, -26, 12))
        sc = cut(sc, ell(q, (1.02, -0.95, 0.80), (0.20, 0.30, 0.09), (12, -26, 12)), 0.03)
        sc = smin(sc, chain(q, [(0.66, -0.42, 1.06), (1.20, -0.20, 0.86), (1.62, 0.06, 0.20)], [0.05, 0.085, 0.13], 0.05), 0.05)
        sc = smin(sc, ell(q, (1.52, -0.12, 0.05), (0.17, 0.21, 0.19)), 0.06)
        d = smin(d, sc, 0.02)
        return d + fbm(p, 2.6, 61, 4) * 0.018
    RB.append(sculpt("girdle", (-2.0, -2.25, -1.55), (2.0, 0.35, 1.35), 0.030, girdle, bone, 7000))
    # what is left of the shrine rope that once bound it, and burial rags
    bm = bmesh.new()
    loop = [(0.98 * math.sin(a), 0.36 - 0.52 * (1 - math.cos(a)) * 0.62, 0.42 - 1.02 * (1 - math.cos(a)) * 0.92 + 0.35) for a in [i / 70 * math.tau for i in range(71)]]
    rope(bm, loop, 0.135, turns=1.25, seg=8)
    RB.append(mk("rope", bm, hemp))
    bm = bmesh.new()
    for i, a in enumerate((2.35, 2.85, 3.42, 3.95)):
        shide(bm, (0.98 * math.sin(a), 0.26 - 0.32 * (1 - math.cos(a)), 0.77 - 0.94 * (1 - math.cos(a)) - 0.10), 0.26, 0.85, i)
    RB.append(mk("shide", bm, paper, smooth=False))
    bm = bmesh.new()
    for i in range(11):
        sx = -1 if i % 2 else 1
        x0 = sx * random.uniform(0.45, 1.25)
        yy = random.uniform(-0.9, -0.25)
        zz = -0.95 + 0.55 * (abs(x0) - 0.4) if i < 7 else 1.0
        w, L, s = random.uniform(0.18, 0.36), random.uniform(1.1, 2.3), i * 1.7
        t0 = bmesh.new()

        def zf(x, v, zz=zz, s=s):
            return zz - 0.10 * v * math.sin(v * 6 + s) - 0.05 * math.sin(x * 9 + s)
        cloth(bm, x0 - w, x0 + w, yy - L, yy, 20, 8, zf, lambda x, v, s=s: v > 0.78 + 0.25 * nz(x * 5, s, 0) or nz(x * 4, v * 6, s) > 0.34, 0.02)
        t0.free()
    RB.append(mk("rags", bm, rag))
    # arms: each bone hangs along -Y from its joint
    U = [sculpt("humerus", (-0.55, -2.75, -0.50), (0.60, 0.42, 0.50), 0.022, lambda p: longbone(p, 2.30, 0.150), bone, 5200)]
    F = [sculpt("forearm", (-0.60, -2.45, -0.50), (0.55, 0.50, 0.50), 0.020, lambda p: longbone(p, 2.05, 0.120, True), bone, 6200)]
    HD = [sculpt("hand", (-1.05, -2.15, -1.65), (1.55, 0.18, 0.35), 0.0165, hand, bone, 15500)]
    bm = bmesh.new()    # a snapped shackle still on the wrist
    torus(bm, (0, -1.72, 0), 0.33, 0.07, n=44, seg=10, sq=0.85, flat=1.7)
    for k in range(5):
        c = (0.36 + 0.02 * k, -1.86 - 0.19 * k, 0.02)
        N.tube(bm, [(c[0] + (0.075 * math.cos(a) if k % 2 else 0), c[1] + 0.13 * math.sin(a), c[2] + (0.075 * math.cos(a) if k % 2 == 0 else 0)) for a in [i / 18 * math.tau for i in range(18)]], [0.028] * 18, segs=7, closed=True)
    F.append(mk("shackle", bm, iron))
    return finish("SK_Gashadokuro", {"a": {"Skull": SK, "Jaw": JW}, "b": {"Spine": T, "Ribs": RB}, "c": {"UpperArm": U, "ForeArm": F, "HandR": HD}},
                  scale=4.0, mirror={"HandL": "HandR"}, cam_dir=(0.50, 0.95, 0.12),
                  pose={"Skull": ((0, 1.30, -0.35), (12, 0, 0)), "Jaw": ((0, 1.13, -0.31), (30, 0, 0)), "UpperArm": ((1.66, -0.05, 0), (-38, 0, 30)),
                        "ForeArm": ((2.78, -1.65, -1.20), (-98, 0, 6)), "HandR": ((2.94, -1.40, -3.20), (-62, 0, 0)), "HandL": "hide"})


# =================================================================== 4. OBOROGURUMA - the ox-cart with a demon's face
def build_oboro():
    N.clear()
    random.seed(12)
    blk = m_lacquer("CartBlack", (0.024, 0.019, 0.020), chip=0.8, rough=(0.18, 0.42))
    red = m_lacquer("CartRed", (0.26, 0.026, 0.018), chip=0.8, rough=(0.25, 0.5))
    wd = m_wood("CartWood", 'z')
    wx = m_wood("CartWoodX", 'x')
    wv = m_wood("CartWoodY", 'y')
    gold, iron, cord = V2("AntiqueBronze"), V2("ForgedIron"), V2("CrimsonCord")
    bam = m_wood("Bamboo", 'x', ((0.09, 0.075, 0.035), (0.26, 0.22, 0.11), (0.44, 0.38, 0.21)), (0.5, 0.45, 0.3))
    A = []
    Y0, Y1 = 5.0, 10.2
    X, Z = 3.45, 4.2
    bm = bmesh.new()   # chassis
    for sx in (-1, 1):
        box(bm, (sx * 2.7, 4.62, -1.6), (0.26, 0.24, 6.6), bev=0.06)
        P = curve([(sx * 2.7, 4.62, -8.0), (sx * 2.62, 4.40, -10.0), (sx * 2.45, 3.70, -12.6), (sx * 2.40, 3.45, -13.8)], 20)
        N.tube(bm, P, [0.27 - 0.006 * i for i in range(20)], segs=14, tip=True, amp=0.02, seed=sx)
    for z in (-7.0, -4.4, -1.4, 1.6, 4.4):
        box(bm, (0, 4.60, z), (2.85, 0.16, 0.2), bev=0.05)
    cyl(bm, (-5.3, 4.2, 0.2), (5.3, 4.2, 0.2), 0.30, 0.30, 20, 10)
    A.append(mk("chassis", bm, wd))
    bm = bmesh.new()
    box(bm, (0.5, 3.52, -13.1), (2.6, 0.17, 0.2), rot=(0, 4, 3), bev=0.05)     # snapped yoke
    for i in range(9):
        box(bm, (-3.05 + i * 0.762, 4.92, 0.0), (0.36, 0.09, 4.45), rot=(0, 0.4 * nz(i, 0, 0), 0), bev=0.03)
    A.append(mk("floor", bm, wx))
    bm = bmesh.new()   # frame posts and rails
    for sx in (-1, 1):
        for z in (-Z, -1.4, 1.4, Z):
            box(bm, (sx * X, (Y0 + Y1) / 2, z), (0.17, (Y1 - Y0) / 2 + 0.1, 0.17), bev=0.045)
        for y in (Y0 + 0.1, 6.55, 8.9, Y1):
            box(bm, (sx * X, y, 0), (0.13, 0.13, Z + 0.1), bev=0.035)
    for y in (Y0 + 0.1, Y1):
        for z in (-Z, Z):
            box(bm, (0, y, z), (X, 0.14, 0.14), bev=0.035)
    A.append(mk("frame", bm, blk))
    bm = bmesh.new()   # lower panels
    for sx in (-1, 1):
        for z0 in (-2.8, 0, 2.8):
            box(bm, (sx * (X - 0.02), 5.82, z0), (0.06, 0.62, 1.24), bev=0.02)
    for k in range(4):
        box(bm, (0, 5.7 + 1.25 * k, Z - 0.02), (X - 0.15, 0.6, 0.05), bev=0.02)
    A.append(mk("panels", bm, red))
    bm = bmesh.new()   # lattice windows
    for sx in (-1, 1):
        for z0 in (-2.8, 0, 2.8):
            for i in range(9):
                if random.random() < 0.12:
                    continue
                box(bm, (sx * X, 7.72, z0 - 1.08 + i * 0.27), (0.035, 1.10, 0.035), rot=(random.uniform(-2, 2), 0, 0), bev=0.01, seg=1)
            for j in range(6):
                box(bm, (sx * X, 6.85 + j * 0.36, z0), (0.028, 0.03, 1.2), bev=0.01, seg=1)
    A.append(mk("lattice", bm, wv, smooth=False))
    bm = bmesh.new()   # bamboo blinds, half fallen, behind the lattice
    for sx in (-1, 1):
        for z0 in (-2.8, 0, 2.8):
            n = random.randint(12, 24)
            for j in range(n):
                sag = 0.05 * nz(j * 0.6, z0, sx)
                cyl(bm, (sx * (X - 0.28), 8.78 - j * 0.085, z0 - 1.16), (sx * (X - 0.28 + sag), 8.78 - j * 0.085 + sag * 2, z0 + 1.16), 0.034, 0.034, 6, 1)
    A.append(mk("blinds", bm, m_wood("BambooZ", 'z', ((0.09, 0.075, 0.035), (0.26, 0.22, 0.11), (0.44, 0.38, 0.21)), (0.5, 0.45, 0.3))))
    R_ = []
    def roof(u, v, dy=0.0, ox=5.0, oz=6.1):
        x = (v - 0.5) * 2 * ox
        z = (u - 0.5) * 2 * oz
        s = abs(x) / ox
        arch = 1.95 * (1 - s ** 2.1) + 0.50 * max(0, s - 0.72) ** 1.5 * 7
        flare = 0.42 * (abs(z) / oz) ** 3
        return (x, Y1 + 0.08 + arch + flare + dy, z)
    bm = bmesh.new()
    plate(bm, 34, 48, roof, 0.16)
    R_.append(mk("roof", bm, blk))
    bm = bmesh.new()   # roof battens + ridge
    for i in range(15):
        u = 0.02 + i / 14 * 0.96
        P = [roof(u, 0.02 + 0.96 * j / 30, 0.10) for j in range(31)]
        N.tube(bm, P, [0.075] * 31, segs=8, tip=False)
    for v in (0.5, 0.27, 0.73):
        N.tube(bm, [roof(j / 24, v, 0.20) for j in range(25)], [0.17 if v == 0.5 else 0.11] * 25, segs=10, tip=False)
    R_.append(mk("battens", bm, red))
    bm = bmesh.new()
    for u in (0.0, 1.0):
        N.tube(bm, [roof(u, j / 40, 0.0) for j in range(41)], [0.13] * 41, segs=10, tip=False)
    for sx in (-1, 1):
        for z in (-Z, -1.4, 1.4, Z):
            for y in (Y0 + 0.1, 6.55, 8.9, Y1):
                ball(bm, (sx * (X + 0.17), y, z), 0.12, 14, 8, (0.45, 1, 1))
    for z in (-6.1, 6.1):
        ball(bm, (0, Y1 + 2.6, z), 0.36, 20, 12, (1, 1, 0.4))
    for sx in (-1, 1):
        for z in (-9.4, -11.4):
            zz = z
            yy = 4.42 if z > -10 else 4.02
            torus(bm, (sx * (2.64 if z > -10 else 2.52), yy, zz), 0.28, 0.06, axis='z', n=26, seg=8)
    R_.append(mk("fittings", bm, gold))
    bm = bmesh.new()   # torn cords and tassels under the eaves
    for sx in (-1, 1):
        for i in range(5):
            z = -5.4 + i * 2.7
            x = sx * 4.55
            y = Y1 + 0.4
            L = random.uniform(1.4, 3.0)
            N.tube(bm, curve([(x, y, z), (x + 0.12 * sx, y - L * 0.5, z + 0.15), (x + 0.05 * sx, y - L, z + 0.05)], 12), [0.055] * 12, segs=7)
            for j in range(12):
                a = j / 12 * math.tau
                N.tube(bm, [(x + 0.05 * sx + 0.05 * math.cos(a), y - L, z + 0.05 + 0.05 * math.sin(a)), (x + 0.05 * sx + 0.14 * math.cos(a), y - L - 0.35, z + 0.05 + 0.14 * math.sin(a)),
                            (x + 0.05 * sx + 0.17 * math.cos(a), y - L - 0.85 + 0.1 * nz(j, i, sx), z + 0.05 + 0.17 * math.sin(a))], [0.03, 0.035, 0.015], segs=5)
    P = curve([(-2.5, 4.3, -10.4), (-1.0, 3.3, -11.3), (0.6, 3.4, -11.2), (2.5, 4.3, -10.4)], 40)
    rope(bm, P, 0.13, seg=7)
    R_.append(mk("cords", bm, cord))

    # ---- the face
    skin = m_skin("CartSkin")
    K = 2.55
    B = [sculpt("face", (-1.75, -1.75, -1.75), (1.75, 1.75, 0.85), 0.0235, cart_face, skin, 16800)]
    ey = m_eye("CartEye", iris=(0.40, 0.07, 0.03), white=(0.56, 0.45, 0.27), ring=(0.915, 0.972), veins=2.2)
    for sx in (-1, 1):
        e = eye(f"ce{sx}", (sx * 0.60, 0.27, -0.55), 0.385, ey)
        e.rotation_euler = (0, 0, math.radians(sx * 5))
        B.append(e)
    bpy.context.view_layer.update()
    tm = m_bone("CartTeeth", ((0.05, 0.03, 0.02), (0.34, 0.25, 0.13), (0.60, 0.49, 0.30)), 2.2)
    bm = bmesh.new()
    for i in range(13):
        s = (i / 12 - 0.5) * 2
        x = s * 0.74
        z = -1.16 + 0.42 * s * s
        big = i in (2, 10)
        L = (0.42 if big else random.uniform(0.17, 0.27))
        tooth(bm, (x, -0.50 + 0.03 * s * s, z), (x + 0.02 * s, -0.50 - L, z - 0.03), 0.085 if big else 0.064, seg=9, flat=0.8, seed=i)
    for i in range(12):
        s = (i / 11 - 0.5) * 2
        x = s * 0.68
        z = -1.12 + 0.42 * s * s
        big = i in (1, 10)
        L = (0.36 if big else random.uniform(0.13, 0.22))
        tooth(bm, (x, -1.14 + 0.06 * s * s, z), (x, -1.14 + L, z - 0.02), 0.08 if big else 0.058, seg=9, flat=0.8, seed=30 + i)
    B.append(mk("cteeth", bm, tm))
    bm = bmesh.new()
    N.blob(bm, (0, -0.78, -0.26), (1.02, 0.46, 0.15), 3, 0.12, 6)
    B.append(mk("cthroat", bm, V2("HollowVoid")))
    bm = bmesh.new()

    def tongue(u, v):
        P = curve([(0, -0.88, -0.35), (0.02, -0.86, -0.95), (0.05, -1.10, -1.36), (0.10, -1.62, -1.42), (0.10, -2.12, -1.30)], 25)[int(round(u * 24))]
        w = 0.36 * (1 - 0.15 * u) * (1 if u < 0.8 else math.sqrt(max(0.02, 1 - ((u - 0.8) / 0.2) ** 2)))
        c = (v - 0.5) * 2
        return (P[0] + c * w, P[1] + 0.06 * (c * c) - 0.05 * math.exp(-(c * 6) ** 2) + 0.012 * nz(u * 22, v * 9, 1), P[2] - 0.05 * (1 - c * c))
    plate(bm, 25, 15, tongue, 0.10)
    B.append(mk("tongue", bm, m_skin("Tongue", ((0.07, 0.015, 0.02), (0.22, 0.05, 0.05), (0.36, 0.13, 0.11)), (0.10, 0.02, 0.05)), sub=1, limit=2600))
    bm = bmesh.new()
    for i in range(70):
        a = -0.35 + i / 69 * (math.pi + 0.7)
        s = Vector((math.cos(a) * 1.32, 0.15 + math.sin(a) * 1.28, 0.05 + 0.3 * random.random()))
        o = Vector((math.cos(a), math.sin(a) * 0.8, 0))
        L = random.uniform(0.7, 1.7)
        P = curve([tuple(s), tuple(s + o * 0.20 + Vector((0, 0.05, -0.18))), tuple(s + o * 0.30 + Vector((0, -L * 0.45, -0.25))), tuple(s + o * 0.20 + Vector((random.uniform(-0.15, 0.15), -L, -0.18)))], 10)
        r0 = random.uniform(0.022, 0.042)
        N.tube(bm, P, [r0 * (1 - (k / 9) ** 3 * 0.8) for k in range(10)], segs=5, tip=True, amp=0.008, seed=i, flat=0.6)
    B.append(mk("chair", bm, m_hair("CartHair", ((0.012, 0.011, 0.012), (0.05, 0.045, 0.045), (0.16, 0.15, 0.145))), limit=5200))
    move(B, (0, 7.55, -4.35), (0, 0, 0), K)

    # ---- wheel (axis X, pivot = hub)
    W = []
    Rr = 4.15
    n = 96

    def band(r0, r1, hw, rnd, wob=0.0, seed=0):
        rows = []
        for i in range(n + 1):
            a = (i % n) / n * math.tau
            k = wob * nz(math.cos(a) * 3 + seed, math.sin(a) * 3, 0)
            prof = [(r0 + rnd, -hw), (r1 - rnd, -hw), (r1, -hw + rnd), (r1, hw - rnd), (r1 - rnd, hw), (r0 + rnd, hw), (r0, hw - rnd), (r0, -hw + rnd)]
            rows.append([(x, (r + k) * math.cos(a), (r + k) * math.sin(a)) for r, x in prof])
        return rows
    bm = bmesh.new()
    loft(bm, band(3.42, 4.02, 0.30, 0.07, 0.03), cap_ends=False)
    W.append(mk("felloe", bm, m_wood("WheelWood", 'y')))
    bm = bmesh.new()
    loft(bm, band(4.00, Rr, 0.36, 0.05, 0.04, 5), cap_ends=False)
    for i in range(24):
        a = i / 24 * math.tau
        for s in (-1, 1):
            ball(bm, (s * 0.31, 3.72 * math.cos(a), 3.72 * math.sin(a)), 0.085, 10, 6, (0.5, 1, 1))
    for i in range(12):
        a = (i + 0.5) / 12 * math.tau
        box(bm, (0, 4.17 * math.cos(a), 4.17 * math.sin(a)), (0.40, 0.09, 0.20), rot=(math.degrees(a), 0, 0), bev=0.03)
    W.append(mk("tyre", bm, iron))
    bm = bmesh.new()
    for i in range(21):
        a = i / 21 * math.tau
        if i == 13:     # one spoke is snapped
            r1 = 2.1
        else:
            r1 = 3.50
        c = (0.7 + r1) / 2
        box(bm, (0, c * math.cos(a), c * math.sin(a)), (0.115, (r1 - 0.7) / 2, 0.155), rot=(math.degrees(a), 0, 1.2 * nz(i, 0, 0)), bev=0.045)
    prof = [(-0.95, 0.42), (-0.80, 0.55), (-0.55, 0.62), (-0.38, 0.82), (-0.2, 0.90), (0.2, 0.90), (0.38, 0.82), (0.55, 0.62), (0.80, 0.55), (0.95, 0.42)]
    loft(bm, [ring_pts((x, 0, 0), r, 40, 'x') for x, r in prof])
    W.append(mk("spokes", bm, m_wood("SpokeWood", 'x', ((0.06, 0.04, 0.028), (0.15, 0.10, 0.065), (0.27, 0.19, 0.125)))))
    bm = bmesh.new()
    for x in (-0.86, -0.46, 0.46, 0.86):
        torus(bm, (x, 0, 0), 0.585 if abs(x) < 0.6 else 0.50, 0.055, axis='x', n=40, seg=8)
    for s in (-1, 1):
        loft(bm, [ring_pts((s * x, 0, 0), r, 28, 'x') for x, r in ((0.95, 0.40), (1.08, 0.40), (1.20, 0.30), (1.28, 0.14))])
    W.append(mk("hubmetal", bm, gold))
    return finish("SK_Oboroguruma", {"a": {"Cart": A}, "b": {"Face": B}, "c": {"Wheel": W}, "d": {"Roof": R_}},
                  pose={"Wheel": ((4.62, 4.2, 0.2), (0, 0, 0))}, cam_dir=(0.62, 0.92, 0.22))


# =================================================================== 5. SUSANOO - Kusanagi, the seven-branched storm sword
def build_susanoo():
    N.clear()
    random.seed(8)
    steel, bronze, gold, cord = V2("DamascusSteel"), V2("AntiqueBronze"), V2("SacredGold"), V2("CrimsonCord")
    A = []
    TOP = 10.6      # blade y 0 (tip) .. TOP

    def sect(y, w, th, cx=0.0, tilt=0.0):
        pts = [(1, 0), (0.62, 0.55), (0.30, 1.0), (0.17, 0.62), (0, 0.52), (-0.17, 0.62), (-0.30, 1.0), (-0.62, 0.55), (-1, 0), (-0.62, -0.55), (-0.30, -1.0), (-0.17, -0.62), (0, -0.52), (0.17, -0.62), (0.30, -1.0), (0.62, -0.55)]
        return [(cx + a * w, y + a * w * tilt, b * th) for a, b in pts]
    bm = bmesh.new()
    rows = []
    for i in range(60):
        t = i / 59
        y = t * TOP
        w = 0.62 * min(1, (t / 0.16) ** 0.62 + 0.004) * (1 - 0.20 * math.sin(max(0, min(1, (t - 0.12) / 0.75)) * math.pi)) + (0.06 if t > 0.93 else 0)
        w *= 1 + 0.018 * nz(y * 2.2, 0, 0)
        rows.append(sect(y, max(0.008, w), max(0.005, 0.150 * min(1, t / 0.10 + 0.05))))
    loft(bm, rows)
    A.append(mk("blade", bm, steel, smooth=False, sub=0))
    bm = bmesh.new()   # the six side branches
    for i, (y, sx) in enumerate(((3.2, 1), (4.3, -1), (5.4, 1), (6.5, -1), (7.6, 1), (8.7, -1))):
        P = curve([(sx * 0.30, y + 0.35, 0), (sx * 0.98, y + 0.18, 0), (sx * 1.36, y - 0.42, 0), (sx * 1.40, y - 1.28, 0)], 18)
        rows = []
        for j, p_ in enumerate(P):
            t = j / 17
            a, b = Vector(P[max(0, j - 1)]), Vector(P[min(17, j + 1)])
            d_ = (b - a).normalized()
            nrm = Vector((-d_.y, d_.x, 0))
            w, th = 0.25 * (1 - t) ** 0.65 + 0.004, 0.115 * (1 - t) ** 0.5 + 0.004
            c = Vector(p_)
            rows.append([tuple(c + nrm * w * u_ + Vector((0, 0, v_ * th))) for u_, v_ in ((1, 0), (0.45, 0.8), (0, 1), (-0.45, 0.8), (-1, 0), (-0.45, -0.8), (0, -1), (0.45, -0.8))])
        loft(bm, rows)
    A.append(mk("branches", bm, steel, smooth=False))

    def guard(p):
        q = p.mirror()
        d = rbox(p, (0, 10.75, 0), (0.95, 0.20, 0.30), 0.10)
        d = smin(d, chain(q, [(0.75, 10.75, 0), (1.35, 10.62, 0), (1.62, 10.20, 0), (1.42, 9.90, 0), (1.22, 10.02, 0)], [0.20, 0.17, 0.13, 0.10, 0.07], 0.06), 0.08)
        d = smin(d, ell(p, (0, 10.72, 0), (0.44, 0.44, 0.40)), 0.08)
        d = cut(d, ell(p, (0, 10.72, -0.42), (0.20, 0.24, 0.12)), 0.03)
        d = cut(d, ell(p, (0, 10.72, 0.42), (0.20, 0.24, 0.12)), 0.03)
        for k in range(5):
            x = 0.42 + k * 0.17
            d = cut(d, cap(q, (x, 10.50, -0.31), (x + 0.04, 10.98, -0.31), 0.022), 0.02)
            d = cut(d, cap(q, (x, 10.50, 0.31), (x + 0.04, 10.98, 0.31), 0.022), 0.02)
        d = smin(d, chain(p, [(0, 13.35, 0), (0, 13.62, 0)], [0.22, 0.30], 0.05), 0.05)
        ring = np.sqrt((np.sqrt((p.X / 1.0) ** 2 + (p.Y - 14.45) ** 2) - 0.78) ** 2 + p.Z ** 2) - 0.165 - 0.03 * np.sin(np.arctan2(p.Y - 14.45, p.X) * 16)
        return smin(d, ring, 0.08) + fbm(p, 4, 71, 3) * 0.010
    A.append(sculpt("guard", (-2.0, 9.6, -0.7), (2.0, 15.6, 0.7), 0.028, guard, bronze, 9000))
    bm = bmesh.new()   # cord-wrapped grip
    cyl(bm, (0, 10.9, 0), (0, 13.5, 0), 0.20, 0.19, 18, 8)
    for s in (0, math.pi):
        P = [(0.235 * math.cos(a), 10.98 + 2.40 * i / 150, 0.235 * math.sin(a)) for i, a in enumerate([s + i / 150 * math.tau * 9 for i in range(151)])]
        N.tube(bm, P, [0.062] * 151, segs=7, tip=False)
    for sx in (-1, 1):
        N.tube(bm, curve([(0.1 * sx, 13.75, -0.1), (0.75 * sx, 13.2, -0.35), (0.95 * sx, 12.0, -0.30), (0.80 * sx, 10.9, -0.42)], 24), [0.05] * 24, segs=7)
        for j in range(14):
            a = j / 14 * math.tau
            N.tube(bm, [(0.80 * sx + 0.05 * math.cos(a), 10.9, -0.42 + 0.05 * math.sin(a)), (0.80 * sx + 0.13 * math.cos(a), 10.4, -0.42 + 0.13 * math.sin(a)), (0.80 * sx + 0.15 * math.cos(a), 9.75, -0.42 + 0.15 * math.sin(a))], [0.028, 0.034, 0.014], segs=5)
    A.append(mk("grip", bm, cord))

    def magatama(p):
        d = chain(p, [(0, 0.38, 0), (0.24, 0.10, 0), (0.20, -0.30, 0), (-0.10, -0.58, 0), (-0.42, -0.62, 0)], [0.40, 0.33, 0.25, 0.15, 0.03], 0.14)
        return cut(d, cap(p, (-0.04, 0.42, -1), (-0.04, 0.42, 1), 0.10), 0.04)
    M = [sculpt("mag", (-0.85, -0.95, -0.5), (0.85, 0.95, 0.5), 0.020, magatama, m_lacquer("Jade", (0.035, 0.24, 0.15), under=(0.10, 0.26, 0.17), chip=0.15, rough=(0.08, 0.20), dust=(0.03, 0.08, 0.05)), 2600)]
    bm = bmesh.new()
    torus(bm, (-0.04, 0.62, 0), 0.20, 0.03, axis='x', n=24, seg=7)
    M.append(mk("magcord", bm, cord))

    # ---- what the storm tears off the highway
    def trunk(p):
        d = chain(p, [(0, -3.6, 0), (0.15, -1.2, 0.1), (-0.1, 1.4, 0), (0.05, 3.4, -0.1)], [0.98, 0.72, 0.62, 0.55], 0.2)
        d = smin(d, chain(p, [(0.1, 0.9, 0), (1.1, 1.9, 0.35), (1.6, 3.0, 0.5)], [0.36, 0.22, 0.10], 0.1), 0.15)
        d = smin(d, chain(p, [(0, -0.4, 0), (-1.0, 0.5, -0.5), (-1.35, 1.3, -0.7)], [0.32, 0.18, 0.07], 0.1), 0.15)
        for k in range(5):
            a = k / 5 * math.tau
            d = smin(d, chain(p, [(0.5 * math.cos(a), -3.2, 0.5 * math.sin(a)), (1.5 * math.cos(a), -4.0 - 0.2 * k % 0.5, 1.5 * math.sin(a)), (2.3 * math.cos(a + 0.2), -4.35, 2.3 * math.sin(a + 0.2))], [0.40, 0.20, 0.05], 0.1), 0.2)
        d = d + vnoise(P3(p.X * 3.4, p.Y * 0.55, p.Z * 3.4), 1.0, 81) * 0.085
        return np.maximum(d, p.Y - (2.9 + 0.7 * vnoise(P3(p.X, p.Y * 0, p.Z), 3.2, 82)))
    TR = [sculpt("trunk", (-2.9, -5.0, -2.9), (2.9, 3.7, 2.9), 0.045, trunk, V2("CedarBark"), 9000)]

    def slab(p):
        out = np.maximum(np.maximum(np.abs(p.X + 0.25 * p.Z) - 2.6, np.abs(p.Z) - 1.9), np.abs(p.X * 0.7 - p.Z) - 2.5)
        d = np.maximum(out + 0.45 * fbm(p, 1.1, 91, 3), np.abs(p.Y + 0.05 * np.sin(p.X)) - 0.42 + 0.10 * fbm(p, 1.7, 93, 3))
        return cut(d, chain(p, [(-2.4, 0.42, 0.7), (-0.8, 0.40, 0.2), (0.3, 0.42, -0.5), (1.9, 0.40, -0.9)], [0.07, 0.05, 0.06, 0.03], 0.02), 0.02) + vnoise(p, 9, 94) * 0.018
    SL = [sculpt("slab", (-3.4, -0.8, -2.8), (3.4, 0.8, 2.8), 0.042, slab, m_asphalt_line("RoadSlab", -0.35, 0.35), 6500)]
    bm = bmesh.new()
    for k, (x, z) in enumerate(((2.2, 0.6), (1.6, -1.1), (-2.2, -0.6), (-1.5, 1.3))):
        sx = 1 if x > 0 else -1
        N.tube(bm, curve([(x, -0.05, z), (x + sx * 0.8, -0.1, z + 0.1), (x + sx * (1.2 + 0.2 * k), 0.25, z + 0.25)], 8), [0.045] * 8, segs=7)
    SL.append(mk("rebar", bm, V2("ForgedIron")))
    bm = bmesh.new()   # W-beam guard rail ripped off its posts
    prof = [(0.42, 0.0), (0.34, -0.10), (0.24, -0.22), (0.12, -0.10), (0.0, 0.0), (-0.12, -0.10), (-0.24, -0.22), (-0.34, -0.10), (-0.42, 0.0)]
    prof = prof + [(y, z + 0.055) for y, z in reversed(prof)]
    rows = []
    for i in range(46):
        t = i / 45
        x = -4.2 + 8.4 * t
        by, bz = 0.9 * math.sin(t * 2.6) + 0.5 * max(0, t - 0.7) * 4, -1.5 * t * t + 0.3 * math.sin(t * 7)
        tw = 0.9 * t * t + 0.25 * math.sin(t * 5)
        rows.append([(x, by + y * math.cos(tw) - z * math.sin(tw), bz + y * math.sin(tw) + z * math.cos(tw)) for y, z in prof])
    loft(bm, rows)
    box(bm, (-2.6, -0.15, 0.28), (0.10, 1.35, 0.15), rot=(8, 0, 16), bev=0.03)
    box(bm, (0.9, 0.55, -0.05), (0.10, 1.25, 0.15), rot=(-24, 0, -30), bev=0.03)
    RL = [mk("rail", bm, V2("ForgedIron"))]

    def sg(u, v):
        x, y = (v - 0.5) * 4.4, (u - 0.5) * 2.75
        return (x, y, 0.30 * math.sin(x * 0.7 + 0.5) + 0.55 * max(0, x - 0.9) ** 1.4 * -0.5 + 0.12 * math.sin(y * 2 + x))
    bm = bmesh.new()
    plate(bm, 22, 34, sg, 0.07)
    SG = [mk("sign", bm, m_sign("HwySign", (0, 0, 4.4, 2.75)))]
    bm = bmesh.new()
    for x in (-1.2, 1.0):
        N.tube(bm, curve([(x, 1.5, 0.56), (x, 0, 0.58), (x + 0.1, -1.6, 0.60), (x + 0.5, -3.1, 1.0)], 16), [0.10] * 16, segs=12, tip=False)
    SG.append(mk("signpost", bm, V2("ForgedIron")))
    return finish("SK_Susanoo", {"a": {"Kusanagi": A}, "b": {"Magatama": M, "Trunk": TR}, "c": {"Slab": SL, "Rail": RL, "Sign": SG}},
                  pose={"Magatama": ((-2.6, 7.0, 0), (0, 0, 0)), "Trunk": ((6.5, 6, 2), (20, 30, 40)), "Slab": ((-6.2, 2.6, 0), (55, 20, 10)), "Rail": ((-6.0, 11.2, 0), (0, 0, 20)), "Sign": ((6.2, 12.0, 0), (10, -20, -14))},
                  cam_dir=(0.25, 1.0, 0.08))


def build_storm():
    """three nested storm walls; cylindrical UVs for the tileable cloud texture (funnel_rgba.png), no bake"""
    N.clear()
    objs = []
    Ht = 46.0
    for k, (rk, seg, turns) in enumerate(((1.0, 56, 3), (0.72, 48, 2), (0.45, 40, 2))):
        bm = bmesh.new()
        uvl = bm.loops.layers.uv.new("UVMap")
        rings = 34
        vs = []
        for i in range(rings + 1):
            t = i / rings
            r = (2.1 + 13.5 * t ** 1.9 + 0.9 * math.sin(t * 9 + k)) * rk
            cx, cz = 1.8 * math.sin(t * 4.2 + k) * t, 1.8 * math.cos(t * 3.4 + k) * t
            vs.append([bm.verts.new(r2b(cx + r * math.cos(j / seg * math.tau) * (1 + 0.05 * math.sin(3 * j / seg * math.tau + t * 11)), t * Ht, cz + r * math.sin(j / seg * math.tau))) for j in range(seg)])
        for i in range(rings):
            for j in range(seg):
                f = bm.faces.new((vs[i][j], vs[i][(j + 1) % seg], vs[i + 1][(j + 1) % seg], vs[i + 1][j]))
                f.smooth = True
                for lp, (u, v) in zip(f.loops, ((j, i), (j + 1, i), (j + 1, i + 1), (j, i + 1))):
                    lp[uvl].uv = (u / seg * turns, v / rings)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new(f"Wall{k + 1}")
        bm.to_mesh(me)
        bm.free()
        o = bpy.data.objects.new(f"Wall{k + 1}", me)
        bpy.context.scene.collection.objects.link(o)
        objs.append(o)
    mat = bpy.data.materials.new("Storm")
    mat.use_nodes = True
    nt = mat.node_tree
    b = nt.nodes.get("Principled BSDF")
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = bpy.data.images.load(os.path.join(SRC, "funnel_rgba.png"))
    nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
    nt.links.new(t.outputs["Alpha"], b.inputs["Alpha"])
    b.inputs["Roughness"].default_value = 1.0
    for o in objs:
        o.data.materials.append(mat)
    h = N.handle()
    fbx = N.export("SK_SusanooStorm", [h] + objs)
    bpy.data.objects.remove(h, do_unlink=True)
    prev = N.preview("SK_SusanooStorm", objs, (0.2, 1.0, 0.05), 520)
    man = {"id": "SK_SusanooStorm", "fbx": fbx, "preview": prev, "parts": {o.name: {"tris": N.tris(o)} for o in objs}, "total_tris": sum(N.tris(o) for o in objs), "groups": {}}
    json.dump(man, open(os.path.join(D["manifest"], "SK_SusanooStorm.json"), "w"), indent=1)
    return man


BUILD = {"SK_Hyakki": build_hyakki, "SK_HyakkiFuda": build_fuda, "SK_Katashiro": build_katashiro, "SK_Gashadokuro": build_gasha,
         "SK_Oboroguruma": build_oboro, "SK_Susanoo": build_susanoo, "SK_SusanooStorm": build_storm}

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["ALL"]
    names = list(BUILD) if (not argv or "ALL" in argv) else argv
    for n in names:
        t0 = time.time()
        try:
            r = BUILD[n]()
            print("UNK_BUILT", n, "total", r["total_tris"], {k: v["tris"] for k, v in r["parts"].items()}, f"{time.time() - t0:.0f}s", flush=True)
        except Exception as e:
            import traceback
            traceback.print_exc()
            print("UNK_FAIL", n, e, flush=True)
    print("UNK_DONE", flush=True)
