# spell_yokai.py - five new spells, sculpted and baked in Blender (Dec 22 2026)
#   blender -b --factory-startup --python spell_yokai.py -- ALL | SK_Tengu SK_Tsuchigumo SK_Cocoon SK_Bonsho SK_Suzaku SK_Kuchisake
# Folklore subjects, our own designs. Output: Assets\Spells_Unknown\{fbx,tex,preview,manifest}. No emissive materials.
import os, sys
WK = os.path.dirname(os.path.abspath(__file__))
if WK not in sys.path:
    sys.path.insert(0, WK)
from spell_unknown import *


def sub(p, c, s=1.0, rot=None):
    """the same point set seen from a part at c, scaled s"""
    x, y, z = p.X - c[0], p.Y - c[1], p.Z - c[2]
    if rot is not None:
        m = rotm(*rot).T
        x, y, z = (m[0, 0] * x + m[0, 1] * y + m[0, 2] * z, m[1, 0] * x + m[1, 1] * y + m[1, 2] * z, m[2, 0] * x + m[2, 1] * y + m[2, 2] * z)
    return P3(x / s, y / s, z / s)


# =================================================================== materials
def m_feather(name, base, mid, tip, band=None, L=5.0, W=0.8, gloss=0.42, quill=0.05, qc=(0.42, 0.33, 0.20)):
    """barbs run out from the quill; colour goes base -> mid -> tip along the feather (Roblox +Y)"""
    mat, g, b = _new_mat(name)
    if not g:
        return mat
    sep = g.N.new("ShaderNodeSeparateXYZ")
    g.link(g.obj, sep.inputs[0])
    y, ax = sep.outputs["Z"], g.math('ABSOLUTE', sep.outputs["X"])
    t = g.math('ADD', g.math('MULTIPLY', y, 1.0 / L), g.math('MULTIPLY', g.math('SUBTRACT', g.noise(1.6, 6, 0.6), 0.5), 0.22))
    ph = g.math('SUBTRACT', g.math('MULTIPLY', y, 62.0), g.math('MULTIPLY', ax, 78.0))
    ph = g.math('ADD', ph, g.math('MULTIPLY', g.noise(2.6, 4, 0.6), 5.0))
    barb = g.math('ADD', g.math('MULTIPLY', g.math('SINE', ph), 0.5), 0.5)
    col = g.mix(g.mr(t, 0.05, 0.5), base, mid)
    col = g.mix(g.mr(t, 0.45, 0.95), col, tip)
    if band:
        for a, w in ((0.30, 0.05), (0.52, 0.045), (0.72, 0.04)):
            m = g.math('MULTIPLY', g.mr(g.math('ABSOLUTE', g.math('SUBTRACT', t, a)), w, w * 0.55), g.mr(ax, W * 0.03, W * 0.12))
            col = g.mix(g.math('MULTIPLY', m, 0.85), col, band)
    col = g.mix(g.math('MULTIPLY', g.math('SUBTRACT', 1.0, barb), 0.55), col, tuple(x * 0.30 for x in base))
    split = g.mr(g.noise(3.0, 3, 0.5, vec=g.mapping(scale=(1.5, 1, 5), rot=(0, 0.7, 0))), 0.31, 0.27)
    col = g.mix(g.math('MULTIPLY', split, 0.7), col, tuple(x * 0.15 for x in base))
    q = g.mr(ax, quill, quill * 0.6)
    col = g.mix(q, col, qc)
    r = g.fmix(q, g.mr(barb, 0, 1, 0.75, gloss), 0.4)
    MV._finish(g, b, col, r, 0.0, g.math('ADD', g.math('MULTIPLY', barb, 0.7), g.math('MULTIPLY', q, 1.2)), 0.55, 0.02)
    return mat


def _new_mat(name):
    import unknown_lib
    return unknown_lib._new(name)


def m_bronze_ink(name, png, rects, base="Verdigris"):
    """temple bronze with cast characters: the raised letters are rubbed bright"""
    mat, g, b = _new_mat(name)
    if not g:
        return mat
    n1 = g.noise(1.3, 9, 0.64, 0.8)
    fine = g.noise(18, 6, 0.6)
    col = g.ramp(g.math('ADD', g.math('MULTIPLY', n1, 0.8), g.math('MULTIPLY', fine, 0.2)), [(0.25, (0.095, 0.082, 0.056)), (0.5, (0.21, 0.165, 0.098)), (0.8, (0.38, 0.28, 0.15))])
    ver = g.math('MAXIMUM', g.math('MULTIPLY', g.crevice(0.6), 0.9), g.mr(g.noise(1.0, 9, 0.7, 1.0), 0.55, 0.68))
    drip = g.mr(g.noise(1.4, 7, 0.65, 0.4, vec=g.mapping(scale=(3.2, 3.2, 0.22))), 0.52, 0.72)
    ver = g.math('MAXIMUM', ver, g.math('MULTIPLY', drip, 0.8))
    vc = g.ramp(g.noise(5, 7, 0.7), [(0.25, (0.075, 0.19, 0.15)), (0.6, (0.17, 0.36, 0.29)), (0.9, (0.34, 0.50, 0.42))])
    col = g.mix(g.math('MULTIPLY', ver, 0.85), col, vc)
    ink = None
    for r in rects:
        a, _, _ = mask_img(g, png, *r)
        ink = a if ink is None else g.math('MAXIMUM', ink, a)
    front = g.mr(g.math('ABSOLUTE', _nrm(g, "X")), 0.80, 0.70)
    ink = g.math('MULTIPLY', ink, front)
    ed = g.math('MAXIMUM', g.math('MULTIPLY', g.edges(0.52, 0.58), 0.8), g.math('MULTIPLY', ink, 0.9))
    col = g.mix(ed, col, (0.52, 0.37, 0.17))
    met = g.fmix(ver, 0.85, 0.15)
    met = g.fmix(ed, met, 0.95)
    rg = g.fmix(ver, g.mr(fine, 0, 1, 0.34, 0.5), 0.86)
    rg = g.fmix(ed, rg, 0.28)
    MV._finish(g, b, col, rg, met, g.math('ADD', g.math('MULTIPLY', ink, 1.3), g.math('ADD', g.math('MULTIPLY', n1, 0.35), g.math('MULTIPLY', fine, 0.1))), 0.6, 0.035)
    return mat


def _nrm(g, ax):
    s = g.N.new("ShaderNodeSeparateXYZ")
    g.link(g.geo.outputs["Normal"], s.inputs[0])
    return s.outputs[ax]


def m_silk(name, c=((0.30, 0.29, 0.26), (0.62, 0.60, 0.54), (0.80, 0.78, 0.72))):
    mat, g, b = _new_mat(name)
    if not g:
        return mat
    a = g.noise(4, 8, 0.7, 1.4, vec=g.mapping(scale=(1, 1, 9), rot=(0.3, 0.2, 0)))
    c2 = g.noise(4, 8, 0.7, 1.2, vec=g.mapping(scale=(9, 9, 1), rot=(0, 0.6, 0.2)))
    f = g.math('MAXIMUM', a, c2)
    col = g.ramp(f, [(0.35, c[0]), (0.6, c[1]), (0.85, c[2])])
    st = g.mr(g.noise(1.2, 8, 0.7, 0.9), 0.60, 0.72)
    col = g.mix(g.math('MULTIPLY', st, 0.55), col, (0.16, 0.10, 0.06))
    col = g.mix(g.math('MULTIPLY', g.crevice(0.4), 0.8), col, (0.09, 0.075, 0.06))
    MV._finish(g, b, col, g.mr(f, 0.3, 0.9, 0.85, 0.5), 0.0, f, 0.7, 0.03)
    return mat


def m_chitin(name):
    """spider shell: near-black, brown at the joints, oily, pitted"""
    mat, g, b = _new_mat(name)
    if not g:
        return mat
    n1 = g.noise(1.8, 9, 0.66, 0.7)
    pit = g.mr(g.voronoi(20, 'F1'), 0.28, 0.06)
    col = g.ramp(n1, [(0.22, (0.012, 0.010, 0.010)), (0.52, (0.045, 0.032, 0.026)), (0.82, (0.15, 0.095, 0.060))])
    band = g.mr(g.wave(0.55, dist=3, detail=4, direction='Y'), 0.72, 0.9)
    col = g.mix(g.math('MULTIPLY', band, 0.45), col, (0.24, 0.13, 0.06))
    col = g.mix(g.math('MULTIPLY', pit, 0.5), col, (0.008, 0.007, 0.007))
    col = g.mix(g.math('MULTIPLY', g.edges(0.52, 0.6), 0.45), col, (0.28, 0.18, 0.11))
    dirt = g.math('MULTIPLY', g.crevice(0.5), 0.75)
    col = g.mix(dirt, col, (0.09, 0.070, 0.048))
    MV._finish(g, b, col, g.fmix(dirt, g.mr(n1, 0.2, 0.8, 0.22, 0.52), 0.9), 0.0, g.math('SUBTRACT', n1, g.math('MULTIPLY', pit, 0.6)), 0.6, 0.03)
    return mat


def plume(name, L, W, mat, lobes=0, bend=0.25, thick=0.022, seed=0, cup=0.10, rows=30, cols=11, taper=1.6, quill=1.0):
    """one feather: quill at the origin, blade along +Y, bent back (+Z)"""
    rnd = random.Random(seed)
    notch = [(rnd.uniform(0.25, 0.92), rnd.choice((-1, 1)), rnd.uniform(0.25, 0.65)) for _ in range(3)]

    def f(u, v):
        x = (v - 0.5) * 2
        prof = min(1.0, (u / 0.16) ** 0.7) * (1 - max(0, (u - 0.62) / 0.38) ** taper) ** 0.55
        if lobes:
            prof *= 0.80 + 0.20 * abs(math.sin(u * math.pi * lobes))
        w = W * max(0.03, prof)
        for nu, ns, nd in notch:
            if x * ns > 0:
                w *= 1 - nd * math.exp(-((u - nu) / 0.014) ** 2) * abs(x)
        return (x * w, u * L + abs(x) * W * 0.35 * (1 - u) * 0.6 - abs(x) * 0.12, bend * L * u * u * 0.5 + cup * abs(x) ** 1.5 * W)
    bm = bmesh.new()
    plate(bm, rows, cols, f, thick)
    N.tube(bm, [(0, -0.45 + 0.02, -0.01)] + [(0, L * i / 12, bend * L * (i / 12) ** 2 * 0.5 - 0.012) for i in range(13)], [0.055 * quill * W ** 0.3] + [0.055 * quill * W ** 0.3 * (1 - i / 13) + 0.004 for i in range(13)], segs=7, tip=True)
    return mk(name, bm, mat)


def lay(o, pos, y, z):
    """put a canonical feather down: blade along y, its back (+Z) towards z (Roblox space)"""
    Y = Vector(y).normalized()
    X = Y.cross(Vector(z)).normalized()
    Z = X.cross(Y)
    R = Matrix(((X.x, Y.x, Z.x, pos[0]), (X.y, Y.y, Z.y, pos[1]), (X.z, Y.z, Z.z, pos[2]), (0, 0, 0, 1)))
    C = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
    o.matrix_world = C @ R @ C.inverted() @ o.matrix_world
    bpy.context.view_layer.update()


# =================================================================== 1. TENGU
def tengu_face(p):
    q = p.mirror()
    d = smin(ell(q, (0, 0.05, 0.25), (1.26, 1.62, 1.02)), ell(q, (0, -1.08, -0.02), (0.84, 0.72, 0.84)), 0.35)
    d = smin(d, chain(q, [(0.12, 0.42, -0.94), (0.46, 0.66, -0.98), (0.88, 0.86, -0.72), (1.12, 0.78, -0.36)], [0.17, 0.25, 0.20, 0.08], 0.10), 0.09)
    d = cut(d, cap(q, (0.07, 0.62, -1.10), (0.12, 1.12, -0.90), 0.05, 0.03), 0.06)
    d = cut(d, ell(q, (0.53, 0.24, -0.98), (0.34, 0.17, 0.42), (0, 0, 13)), 0.05)
    d = smin(d, chain(q, [(0.20, 0.10, -0.95), (0.52, 0.02, -0.95), (0.90, 0.22, -0.72)], [0.055, 0.08, 0.05], 0.05), 0.045)
    nose = chain(p, [(0, 0.24, -0.80), (0, 0.10, -1.45), (0, 0.18, -2.25), (0, 0.42, -3.05)], [0.27, 0.285, 0.26, 0.30], 0.16)
    nose = smin(nose, ell(p, (0, 0.46, -3.10), (0.33, 0.32, 0.30)), 0.12)
    rings = np.sin(p.Z * 9.0 + 0.6 * vnoise(p, 2.0, 3)) * np.clip((-p.Z - 1.0) * 2, 0, 1) * np.clip((3.0 + p.Z) * 3, 0, 1)
    d = smin(d, nose - 0.012 * rings, 0.14)
    d = smin(d, ell(q, (0.23, -0.20, -1.10), (0.20, 0.16, 0.22)), 0.07)
    d = cut(d, ell(q, (0.17, -0.31, -1.22), (0.075, 0.07, 0.13)), 0.03)
    d = smin(d, ell(q, (0.80, -0.16, -0.62), (0.34, 0.30, 0.34)), 0.13)
    d = cut(d, chain(q, [(0.34, -0.20, -1.10), (0.66, -0.50, -0.92), (0.80, -0.98, -0.62)], [0.03, 0.055, 0.03]), 0.06)
    mouth = ell(q, (0, -0.80, -1.02), (0.52, 0.17, 0.52))
    mouth = smin(mouth, ell(q, (0.44, -0.92, -0.86), (0.18, 0.09, 0.40), (0, 0, -30)), 0.08)
    d = smin(d, smax(smax(mouth - 0.13, q.Z + 0.46, 0.05), -(q.Z + 1.14 - 0.34 * q.X * q.X), 0.07), 0.06)
    d = cut(d, mouth, 0.03)
    d = smin(d, ell(q, (0, -1.42, -0.62), (0.30, 0.24, 0.30)), 0.15)
    ear = chain(q, [(1.16, 0.10, 0.18), (1.40, 0.38, 0.30), (1.50, 0.78, 0.36)], [0.24, 0.22, 0.05], 0.05, flat=(1.0, 1.0, 2.2))
    d = smin(d, cut(ear, chain(q, [(1.22, 0.12, 0.04), (1.42, 0.60, 0.16)], [0.12, 0.05]), 0.04), 0.07)
    wr = np.sin(q.Y * 14 + q.X * q.X * 5) * np.clip((q.Y - 0.95) * 3, 0, 1) * np.clip((1.0 - q.X) * 2, 0, 1) * np.clip(-q.Z * 1.6, 0, 1)
    d = d - 0.018 * wr
    d = smax(d, p.Z - 0.80, 0.06)
    return d + fbm(p, 2.4, 61, 3) * 0.020


def tuft(bm, roots, n, L, r, seed, droop=(0, -1, 0), spread=0.25, segs=6, flat=0.55):
    rnd = random.Random(seed)
    for i in range(n):
        a, out = roots(i / max(1, n - 1), rnd)
        a, out, dr = Vector(a), Vector(out).normalized(), Vector(droop)
        l = L * rnd.uniform(0.65, 1.15)
        j = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1))) * spread * l
        P = curve([tuple(a), tuple(a + out * l * 0.30 + dr * l * 0.05), tuple(a + out * l * 0.45 + dr * l * 0.45 + j * 0.4), tuple(a + out * l * 0.42 + dr * l + j)], 11)
        r0 = r * rnd.uniform(0.7, 1.3)
        N.tube(bm, P, [r0 * (1 - (k / 10) ** 2 * 0.9) for k in range(11)], segs=segs, tip=True, amp=r * 0.1, seed=i, flat=flat)


def build_tengu():
    N.clear()
    random.seed(12)
    red = m_lacquer("TenguRed", (0.42, 0.030, 0.018), under=(0.06, 0.035, 0.03), chip=0.7, rough=(0.16, 0.36))
    blk = m_lacquer("TenguBlack", (0.020, 0.017, 0.018), chip=0.6)
    gold, cord = V2("SacredGold"), V2("CrimsonCord")
    white = m_hair("WhiteHair", ((0.30, 0.27, 0.22), (0.58, 0.54, 0.46), (0.80, 0.77, 0.70)))
    M = [sculpt("face", (-1.75, -2.0, -3.6), (1.75, 1.95, 0.95), 0.0255, tengu_face, red, 16500)]
    ey = m_eye("TenguEye", iris=(0.62, 0.42, 0.07), white=(0.66, 0.52, 0.20), veins=1.3)
    for sx in (-1, 1):
        M.append(eye(f"e{sx}", (sx * 0.53, 0.24, -0.68), 0.26, ey))
    bone = m_bone("TFang", ((0.22, 0.15, 0.08), (0.52, 0.43, 0.29), (0.76, 0.69, 0.54)), 2.0)
    bm = bmesh.new()
    for sx in (-1, 1):
        tooth(bm, (sx * 0.40, -0.98, -0.98), (sx * 0.44, -0.50, -1.16), 0.085, seed=2)
    for i in range(8):
        x = -0.31 + i * 0.0886
        tooth(bm, (x, -0.66, -1.14 + 0.5 * x * x), (x, -0.86, -1.18 + 0.5 * x * x), 0.052, seg=8, flat=0.7, seed=i)
    M.append(mk("teeth", bm, bone))
    bm = bmesh.new()
    for sx in (-1, 1):   # brows, moustache, beard, side hair
        tuft(bm, lambda t, r, sx=sx: ((sx * (0.16 + 0.86 * t), 0.66 + 0.22 * math.sin(t * 2.6) + r.uniform(-0.07, 0.07), -1.08 + 0.42 * t * t), (sx * 0.8, 0.9, -0.7)), 46, 0.95, 0.040, 3 + sx, droop=(sx * 0.55, 0.15, 0.1), spread=0.10)
        tuft(bm, lambda t, r, sx=sx: ((sx * (0.12 + 0.36 * t), -0.52 - 0.05 * t, -1.16 + 0.14 * t), (sx * 1.0, -0.1, -0.7)), 34, 1.15, 0.036, 9 + sx, droop=(sx * 0.35, -0.8, 0), spread=0.10)
        tuft(bm, lambda t, r, sx=sx: ((sx * (1.14 + 0.05 * r.random()), 1.0 - 1.7 * t, 0.30 + 0.25 * r.random()), (sx * 1.0, 0.1, 0.25)), 40, 2.1, 0.055, 15 + sx, droop=(sx * 0.15, -0.9, 0.2), spread=0.12)
    tuft(bm, lambda t, r: ((-0.42 + 0.84 * t, -1.36 - 0.18 * math.sin(math.pi * t), -0.72 - 0.10 * math.sin(math.pi * t)), (t - 0.5, -0.4, -0.7)), 56, 2.3, 0.045, 21, droop=(0, -1.0, -0.05), spread=0.10)
    M.append(mk("hair", bm, white, limit=13000))
    bm = bmesh.new()   # tokin: the small black cap, twelve pleats
    rows = []
    for i in range(10):
        v = i / 9
        r = 0.46 * math.cos(v * math.pi / 2) ** 0.55 + 0.02
        rows.append([(r * (1 + 0.07 * math.cos(12 * a)) * math.cos(a), 1.52 + 0.52 * v, -0.50 + r * (1 + 0.07 * math.cos(12 * a)) * math.sin(a)) for a in [k / 48 * math.tau for k in range(48)]])
    loft(bm, rows)
    M.append(mk("tokin", bm, blk))
    bm = bmesh.new()
    torus(bm, (0, 1.54, -0.50), 0.48, 0.05, n=40, seg=8)
    for sx in (-1, 1):
        N.tube(bm, curve([(sx * 0.46, 1.52, -0.50), (sx * 1.05, 1.02, -0.52), (sx * 1.24, 0.1, -0.22), (sx * 1.0, -1.1, -0.42), (sx * 0.55, -1.72, -0.66)], 26), [0.045] * 26, segs=8)
        for k in range(3):   # bonten pompoms
            ball(bm, (sx * (0.98 - 0.12 * k), -1.95 - 0.55 * k, -0.62), 0.20, 14, 10)
    M.append(mk("cords", bm, cord))
    # ---- the feather fan. Pivot = where the hand holds it; blade along +Y
    fm = [m_feather(f"FanF{i}", (0.030, 0.026, 0.026), c, t, band=(0.34, 0.30, 0.24), L=7.6, W=1.05) for i, (c, t) in enumerate((((0.13, 0.095, 0.07), (0.30, 0.22, 0.15)), ((0.10, 0.075, 0.06), (0.24, 0.17, 0.12)), ((0.16, 0.11, 0.075), (0.36, 0.27, 0.18))))]
    F = []
    n = 11
    for i in range(n):
        t = i / (n - 1) * 2 - 1
        L = 7.7 - 2.0 * abs(t) ** 1.5
        o = plume(f"pl{i}", L, 1.02 - 0.12 * abs(t), fm[i % 3], lobes=3, bend=0.10, thick=0.05, seed=i, cup=0.05, rows=40, cols=13, taper=2.0)
        move([o], (0.0, 2.55, 0.05 * (i % 2) - 0.02 * i), (0, 0, -t * 62))
        F.append(o)
    for i in range(9):   # short coverts over the roots
        t = i / 8 * 2 - 1
        o = plume(f"cv{i}", 2.7, 0.62, fm[(i + 1) % 3], bend=0.10, thick=0.05, seed=40 + i, rows=20, cols=9)
        move([o], (0, 2.45, -0.16 - 0.015 * (i % 2)), (-4, 0, -t * 66))
        F.append(o)
    bm = bmesh.new()
    cyl(bm, (0, -2.4, 0), (0, 2.6, 0), 0.20, 0.17, 20, 18)
    ball(bm, (0, -2.5, 0), 0.27, 20, 12)
    F.append(mk("handle", bm, blk))
    bm = bmesh.new()
    for y in (-2.1, -0.2, 1.9):
        torus(bm, (0, y, 0), 0.215, 0.055, n=30, seg=10)
    rows = []
    for i in range(9):   # the gilt boss that clamps the quills
        v = i / 8
        rows.append([((1.02 * math.cos(v * 1.5)) * math.cos(a), 2.75 + 0.86 * math.cos(v * 1.5) * math.sin(a), -0.22 - 0.24 * math.sin(v * 1.5)) for a in [k / 44 * math.tau for k in range(44)]])
    loft(bm, rows)
    for k in range(12):
        a = k / 12 * math.tau
        ball(bm, (0.90 * math.cos(a), 2.75 + 0.76 * math.sin(a), -0.28), 0.075, 10, 7)
    F.append(mk("gilt", bm, gold))
    bm = bmesh.new()
    for k in range(17):
        torus(bm, (0, -1.9 + k * 0.098, 0), 0.205, 0.052, n=24, seg=7)
    for s in range(3):
        N.tube(bm, curve([(0.05 * s, -2.55, 0), (0.25 + 0.1 * s, -3.4, 0.1), (0.12 * s, -4.5 - 0.3 * s, 0.05 * s)], 16), [0.045] * 16, segs=7)
        for j in range(10):
            a = j / 10 * math.tau
            y0 = -4.5 - 0.3 * s
            N.tube(bm, [(0.12 * s + 0.05 * math.cos(a), y0, 0.05 * s + 0.05 * math.sin(a)), (0.12 * s + 0.11 * math.cos(a), y0 - 0.5, 0.05 * s + 0.11 * math.sin(a)), (0.12 * s + 0.13 * math.cos(a), y0 - 1.1, 0.05 * s + 0.13 * math.sin(a))], [0.022, 0.026, 0.012], segs=5)
    F.append(mk("wrap", bm, cord))
    return finish("SK_Tengu", {"a": {"Mask": M}, "b": {"Fan": F}}, pose={"Fan": ((5.2, -3.4, 1.0), (0, 0, -16))}, cam_dir=(0.35, 1.0, 0.10))


# =================================================================== 2. TSUCHIGUMO
def spider_body(p):
    q = p.mirror()
    ab = ell(q, (0, 1.95, 2.75), (1.95, 1.62, 2.30), (-14, 0, 0))
    ab = smin(ab, ell(q, (0, 1.30, 4.85), (0.62, 0.50, 0.55)), 0.35)
    for i in range(6):   # folds round the abdomen
        z = 1.3 + i * 0.62
        ab = ab + 0.045 * np.exp(-((q.Z - z - 0.16 * q.Y) / 0.07) ** 2)
    ab = smin(ab, chain(q, [(0.62, 3.25, 1.9), (0.86, 3.30, 2.8), (0.66, 3.05, 3.7)], [0.20, 0.27, 0.16], 0.12), 0.20)
    ct = ell(q, (0, 1.42, -0.55), (1.22, 0.86, 1.38))
    ct = cut(ct, chain(p, [(0, 2.30, -1.3), (0, 2.26, -0.2)], [0.08, 0.13]), 0.14)
    for i in range(4):
        a = math.radians(38 + i * 36)
        ct = cut(ct, cap(q, (0.25, 2.25, -0.5), (0.25 + 1.2 * math.sin(a), 1.55, -0.5 - 1.3 * math.cos(a)), 0.05, 0.09), 0.09)
        ct = smin(ct, ell(q, (1.02 * math.sin(a), 1.10, -0.5 - 1.05 * math.cos(a)), (0.42, 0.36, 0.40)), 0.12)
    d = smin(ab, smin(ct, cap(p, (0, 1.6, 0.4), (0, 1.75, 1.2), 0.42, 0.40), 0.18), 0.16)
    d = smin(d, chain(p, [(0, 1.55, -1.5), (0, 1.62, -2.05)], [0.62, 0.52], 0.2), 0.2)
    return d + fbm(p, 1.9, 71, 4) * 0.055 + np.abs(vnoise(p, 9.0, 77)) * 0.014


def setae(bm, fn, n, L, r, seed):
    rnd = random.Random(seed)
    for i in range(n):
        c, d = fn(rnd)
        N.spike(bm, c, d, L * rnd.uniform(0.6, 1.3), r * rnd.uniform(0.7, 1.2), sides=4, bend=(0, -0.12 * L, 0.05), seed=i)


def leg_seg(L, r0, r1, seed, foot):
    def f(p):
        d = chain(p, [(0, 0, 0.05), (0, 0.10, -L * 0.22), (0, 0.08, -L * 0.62), (0, 0, -L + 0.05)], [r0 * 1.12, r0 * 0.92, (r0 + r1) * 0.52, r1 * (1.15 if not foot else 0.55)], 0.2)
        d = smin(d, ell(p, (0, 0, 0), (r0 * 1.38, r0 * 1.30, r0 * 1.35)), 0.10)
        if foot:
            d = smin(d, chain(p, [(0, 0, -L + 0.3), (0, -0.10, -L), (0, -0.42, -L - 0.42)], [r1 * 0.62, r1 * 0.46, 0.02], 0.06), 0.05)
        for i in range(5):
            z = -L * (0.16 + i * 0.17)
            d = d + 0.022 * np.exp(-((p.Z - z) / 0.045) ** 2)
        d = smin(d, chain(p, [(0, r0 * 0.9, -L * 0.1), (0, r0 * 0.75 + 0.05, -L * 0.6)], [0.07, 0.035], 0.03), 0.06)
        return d + fbm(p, 2.6, seed, 4) * 0.032
    return f


def build_tsuchi():
    N.clear()
    random.seed(99)
    shell = m_chitin("Chitin")
    bone = m_bone("SpBone", ((0.11, 0.075, 0.05), (0.40, 0.33, 0.23), (0.66, 0.59, 0.46)), 1.3)
    hair = m_hair("Setae", ((0.012, 0.010, 0.009), (0.055, 0.038, 0.026), (0.17, 0.11, 0.07)))
    fang = m_bone("SpFang", ((0.02, 0.014, 0.012), (0.10, 0.06, 0.04), (0.34, 0.24, 0.15)), 1.4)
    B = [sculpt("body", (-2.35, -0.1, -2.6), (2.35, 3.95, 5.6), 0.045, spider_body, shell, 18500, 1)]
    bm = bmesh.new()

    def onab(r):
        a, b = r.uniform(0, math.tau), r.uniform(0.05, 1.45)
        dr = Vector((math.cos(a) * math.sin(b), math.cos(b), math.sin(a) * math.sin(b)))
        return (dr.x * 1.93, 1.95 + dr.y * 1.60, 2.75 + dr.z * 2.28), tuple(dr + Vector((0, 0.1, 0.55)))
    setae(bm, onab, 430, 0.62, 0.030, 5)
    setae(bm, lambda r: ((r.uniform(-1.05, 1.05), 2.0 + 0.2 * r.random(), r.uniform(-1.6, 0.3)), (r.uniform(-0.5, 0.5), 1, r.uniform(-0.2, 0.7))), 120, 0.36, 0.024, 6)
    B.append(mk("setae", bm, hair, limit=9000))
    # ---- the face: a human skull grown into the front, too many eyes
    sk = 1.42
    H = [sculpt("skull", (-1.35, -1.2, -1.65), (1.35, 1.85, 1.7), 0.019, lambda p: skull(P3(p.X / sk, p.Y / sk, p.Z / sk)) * sk, bone, 13500)]
    J = [sculpt("jaw", (-1.25, -1.75, -1.6), (1.25, -0.05, 0.45), 0.019, lambda p: jaw(P3(p.X / sk, p.Y / sk, p.Z / sk)) * sk, bone, 6500)]
    teeth = m_bone("SpTeeth", ((0.10, 0.06, 0.03), (0.42, 0.33, 0.19), (0.66, 0.57, 0.40)), 2.4)
    bm, bj = bmesh.new(), bmesh.new()
    for i in range(14):
        a = math.radians(-81 + i * 12.46)
        x, z = 0.315 * math.sin(a) * sk, (-0.52 - 0.30 * math.cos(a)) * sk
        tooth(bm, (x, -0.58 * sk, z), (x * 0.98, (-0.58 - random.uniform(0.18, 0.34)) * sk, z - 0.03), 0.066 * sk, seg=9, flat=0.75, seed=i)
        tooth(bj, (x * 0.93, -0.84 * sk, z * 0.97), (x * 0.93, (-0.84 + random.uniform(0.14, 0.26)) * sk, z * 0.97 - 0.03), 0.058 * sk, seg=9, flat=0.75, seed=30 + i)
    H.append(mk("up", bm, teeth))
    J.append(mk("lo", bj, teeth))
    ey = m_eye("SpEye", iris=(0.30, 0.015, 0.012), pupil=(0.006, 0.004, 0.004), white=(0.045, 0.012, 0.012), ring=(0.30, 0.86), veins=2.0)
    for c, r in (((0.40, 0.02, -0.82), 0.24), ((-0.40, 0.02, -0.82), 0.24), ((0.24, 0.62, -1.02), 0.13), ((-0.24, 0.62, -1.02), 0.13), ((0.56, 0.70, -0.82), 0.105), ((-0.56, 0.70, -0.82), 0.105), ((0.40, 0.98, -0.80), 0.085), ((-0.40, 0.98, -0.80), 0.085)):
        H.append(eye("ey%d" % (len(H)), (c[0], c[1], c[2] * 1.02), r, ey))
    bm = bmesh.new()
    for sx in (-1, 1):   # chelicerae that hang beside the jaw
        N.tube(bm, curve([(sx * 0.78, -0.42, -0.95), (sx * 1.02, -1.05, -1.42), (sx * 0.86, -1.80, -1.62), (sx * 0.48, -2.35, -1.34)], 26), [0.25 * (1 - (i / 25) ** 1.6) ** 0.7 + 0.012 for i in range(26)], segs=14, tip=True, amp=0.010, seed=3)
    H.append(mk("fangs", bm, fang))
    bm = bmesh.new()
    tuft(bm, lambda t, r: ((0.95 * math.cos(math.pi * t), 0.95 + 0.55 * math.sin(math.pi * t), 0.55 + 0.3 * r.random()), (math.cos(math.pi * t), 0.6, 0.7)), 70, 2.4, 0.045, 31, droop=(0, -0.8, 0.45), spread=0.14)
    H.append(mk("hair", bm, m_hair("SpHair"), limit=7000))
    # ---- legs run along -Z from their joint
    UL, LL = 4.6, 6.2
    U = [sculpt("up", (-0.75, -0.75, -UL - 0.55), (0.75, 0.85, 0.75), 0.030, leg_seg(UL, 0.40, 0.27, 81, False), shell, 4200)]
    W = [sculpt("lo", (-0.6, -0.8, -LL - 0.75), (0.6, 0.75, 0.6), 0.030, leg_seg(LL, 0.29, 0.13, 83, True), shell, 4200)]
    for lst, L, r0, r1, sd in ((U, UL, 0.40, 0.27, 7), (W, LL, 0.29, 0.13, 8)):
        bm = bmesh.new()

        def on(r, L=L, r0=r0, r1=r1):
            t, a = r.random(), r.uniform(0, math.tau)
            rr = r0 + (r1 - r0) * t
            return (rr * math.cos(a), rr * math.sin(a) + 0.05, -L * t), (math.cos(a), math.sin(a), -0.55)
        setae(bm, on, 150, 0.40, 0.022, sd)
        lst.append(mk("st%d" % sd, bm, hair, limit=2600))
    leg = lambda a, y: (0, a, 0)
    return finish("SK_Tsuchigumo", {"a": {"Body": B}, "b": {"Skull": H, "Jaw": J}, "c": {"LegUpper": U, "LegLower": W}},
                  pose={"Skull": ((0, 2.0, -2.35), (8, 0, 0)), "Jaw": ((0, 2.0, -2.35), (-14, 0, 0)), "LegUpper": ((1.1, 1.6, -0.9), (38, -70, 0)), "LegLower": ((4.6, 4.4, -2.1), (-62, -70, 0))}, cam_dir=(0.55, 1.0, 0.28))


def cocoon(p):
    d = chain(p, [(0, 0.45, 0.10), (0.05, 1.6, -0.05), (-0.03, 2.9, 0.0), (0.02, 4.0, 0.12)], [0.62, 1.02, 1.10, 0.72], 0.45)
    d = smin(d, ell(p, (0.08, 4.75, 0.0), (0.62, 0.70, 0.64)), 0.30)
    d = smin(d, chain(p, [(0.75, 3.1, -0.62), (0.25, 2.5, -1.02), (-0.42, 2.3, -0.98)], [0.20, 0.17, 0.16], 0.1), 0.10)
    a = np.arctan2(p.Z, p.X)
    w = np.sin(p.Y * 11 + a * 2 + 1.6 * vnoise(p, 1.4, 5)) * 0.5 + np.sin(p.Y * 7 - a * 3 + 2.0 * vnoise(p, 1.1, 8)) * 0.5
    return d - 0.05 * w + fbm(p, 2.2, 13, 4) * 0.07


def build_cocoon():
    N.clear()
    random.seed(5)
    silk = m_silk("Silk")
    C = [sculpt("cocoon", (-1.6, -0.3, -1.6), (1.6, 5.8, 1.5), 0.036, cocoon, silk, 9500)]
    bm = bmesh.new()
    for i in range(26):
        a = i / 26 * math.tau + random.uniform(-0.1, 0.1)
        y0 = random.uniform(0.6, 4.6)
        R = random.uniform(1.8, 3.6)
        s = Vector((math.cos(a) * 0.8, y0, math.sin(a) * 0.8))
        e = Vector((math.cos(a) * R, 0.0 if i % 3 else y0 + 0.5, math.sin(a) * R))
        m = s.lerp(e, 0.5) - Vector((0, 0.25 * R * 0.3, 0))
        N.tube(bm, curve([tuple(s), tuple(m), tuple(e)], 10), [0.055 - 0.004 * k for k in range(10)], segs=5, tip=True, amp=0.008, seed=i)
    for i in range(14):   # threads wound round it
        y = 0.7 + i * 0.29
        r = 1.10 if 1.3 < y < 3.3 else 0.86
        tilt = random.uniform(-0.25, 0.25)
        N.tube(bm, [(r * math.cos(k / 24 * math.tau), y + tilt * math.cos(k / 24 * math.tau + i), r * math.sin(k / 24 * math.tau)) for k in range(24)], [0.04] * 24, segs=5, closed=True)
    C.append(mk("threads", bm, silk))
    return finish("SK_Cocoon", {"a": {"Cocoon": C}}, cam_dir=(0.4, 1.0, 0.12))


# =================================================================== 3. BONSHO
def bell_r(y):
    """outer radius of the bell, y = 0 at the lip, 9.4 at the shoulder"""
    k = [(0, 3.62), (0.35, 3.66), (0.8, 3.50), (2.0, 3.30), (4.0, 3.12), (6.0, 2.98), (7.6, 2.84), (8.5, 2.55), (9.05, 1.95), (9.35, 1.0)]
    for (a, ra), (b, rb) in zip(k, k[1:]):
        if y <= b:
            t = (y - a) / (b - a)
            return ra + (rb - ra) * t
    return k[-1][1]


def dragon_loop(p):
    q = p.mirror()
    d = chain(q, [(0, 11.35, 0), (0.55, 11.30, 0), (1.02, 10.85, 0), (1.12, 10.1, 0), (0.95, 9.45, 0)], [0.34, 0.33, 0.30, 0.30, 0.34], 0.2, flat=(1, 1, 0.9))
    a = np.arctan2(q.Y - 10.1, q.X)
    d = d - 0.035 * np.abs(np.sin(a * 14 + q.Z * 4)) * np.clip((q.Y - 9.7) * 2, 0, 1)
    hd = smin(ell(q, (1.20, 9.62, 0), (0.42, 0.40, 0.46)), ell(q, (1.55, 9.42, 0), (0.36, 0.26, 0.34)), 0.12)
    hd = cut(hd, ell(q, (1.80, 9.32, 0), (0.30, 0.09, 0.26)), 0.03)
    m = P3(q.X, q.Y, np.abs(q.Z))
    hd = smin(hd, ell(m, (1.30, 9.90, 0.24), (0.13, 0.12, 0.12)), 0.04)
    hd = smin(hd, chain(m, [(1.15, 9.95, 0.20), (0.98, 10.32, 0.36), (0.75, 10.55, 0.44)], [0.09, 0.06, 0.02], 0.03), 0.04)
    d = smin(d, hd, 0.08)
    d = smin(d, ell(p, (0, 11.75, 0), (0.30, 0.38, 0.30)), 0.12)
    return d + fbm(p, 3.0, 17, 3) * 0.02


def build_bonsho():
    N.clear()
    random.seed(108)
    br = m_bronze_ink("Bell", "bell_ink.png", ((0, 4.9, 4.6, 4.6),))
    hemp, paper = V2("HempRope"), m_paper("BShide", burn=0.6)
    seg = 96
    B = []
    bm = bmesh.new()
    ys = [0, 0.12, 0.35, 0.55, 0.8] + [0.8 + 6.8 * i / 24 for i in range(1, 25)] + [8.0, 8.5, 8.8, 9.05, 9.25, 9.35]
    out = [ring_pts((0, y, 0), bell_r(y), seg) for y in ys]
    inn = [ring_pts((0, y, 0), bell_r(y) - 0.42 - (0.12 if y < 0.5 else 0), seg) for y in ys if y < 9.0]
    loft(bm, [ring_pts((0, 0, 0), bell_r(0) - 0.40, seg)] + out, cap_ends=False)
    c = [bm.verts.new(r2b(*q)) for q in out[-1]]
    cv = bm.verts.new(r2b(0, 9.42, 0))
    for j in range(seg):
        bm.faces.new((c[j], c[(j + 1) % seg], cv))
    loft(bm, [ring_pts((0, 0, 0), bell_r(0) - 0.40, seg)] + inn[1:] + [ring_pts((0, 8.95, 0), 0.05, seg)], cap_ends=False)
    B.append(mk("shell", bm, br, limit=15000))
    bm = bmesh.new()
    for y, r in ((0.34, 0.14), (0.92, 0.09), (1.18, 0.06), (2.45, 0.07), (2.70, 0.05), (3.65, 0.05), (6.35, 0.07), (6.60, 0.05), (8.12, 0.08)):
        torus(bm, (0, y, 0), bell_r(y) + 0.02, r, n=84, seg=8)
    for k in range(4):   # four upright bands
        a = math.pi / 4 + k * math.pi / 2
        for off in (-0.10, 0, 0.10):
            N.tube(bm, [(math.cos(a + off * (1.0)) * (bell_r(y) + 0.02), y, math.sin(a + off) * (bell_r(y) + 0.02)) for y in [1.2 + 6.9 * i / 20 for i in range(21)]], [0.06 if off else 0.04] * 21, segs=7, tip=False)
        for r_ in range(4):  # bosses between the bands
            for c_ in range(5):
                b_ = a + 0.30 + c_ * (math.pi / 2 - 0.60) / 4
                y = 6.95 + r_ * 0.33
                R = bell_r(y)
                d = Vector((math.cos(b_), 0.1, math.sin(b_)))
                N.tube(bm, [tuple(d * R + Vector((0, y, 0))), tuple(d * (R + 0.16) + Vector((0, y, 0))), tuple(d * (R + 0.30) + Vector((0, y, 0)))], [0.125, 0.115, 0.05], segs=10, tip=True)
    B.append(mk("bands", bm, br, limit=17000))
    bm = bmesh.new()
    for s in (-1, 1):   # lotus where the log strikes
        yc, R = 1.82, bell_r(1.82)
        rows = [ring_pts((0, yc, s * (R - 0.02 + 0.13 * math.cos(i / 6 * 1.5))), 0.02 + 0.36 * math.sin(i / 6 * 1.5), 32, 'z') for i in range(7)]
        loft(bm, rows, cap_ends=False)
        for k in range(8):
            a = k / 8 * math.tau
            N.blob(bm, (0.56 * math.cos(a), yc + 0.56 * math.sin(a), s * (R - 0.03)), (0.19 + 0.10 * abs(math.cos(a)), 0.19 + 0.10 * abs(math.sin(a)), 0.09), 2, 0.02, k)
    B.append(mk("lotus", bm, br, sub=0))
    B.append(sculpt("loop", (-2.1, 9.0, -0.8), (2.1, 12.4, 0.8), 0.030, dragon_loop, br, 8000))
    bm = bmesh.new()
    rope(bm, curve([(3.62 * math.cos(a), 8.05 + 0.10 * math.sin(a * 3), 3.02 * math.sin(a)) for a in [0.0]] + [((bell_r(7.9) + 0.22) * math.cos(a), 7.85, (bell_r(7.9) + 0.22) * math.sin(a)) for a in [k / 28 * math.tau for k in range(29)]], 170)[6:], 0.23)
    B.append(mk("shime", bm, hemp, limit=9000))
    bm = bmesh.new()
    for k in range(8):
        a = k / 8 * math.tau + 0.2
        t = bmesh.new()
        shide(t, (0, 0, 0), w=0.55, h=1.9, seed=k)
        M = Matrix.Translation(Vector(r2b((bell_r(7.4) + 0.36) * math.sin(a), 7.65, -(bell_r(7.4) + 0.36) * math.cos(a)))) @ Matrix.Rotation(-a, 4, 'Z')
        t.transform(M)
        vm = {v: bm.verts.new(v.co) for v in t.verts}
        for f in t.faces:
            bm.faces.new([vm[v] for v in f.verts])
        t.free()
    B.append(mk("shide", bm, paper, smooth=False))
    # ---- the striking log, along Z, front = the end that hits
    wood, iron = m_wood("Log", 'y', ((0.05, 0.034, 0.024), (0.14, 0.092, 0.058), (0.27, 0.19, 0.125))), V2("ForgedIron")
    S = []
    bm = bmesh.new()
    loft(bm, [ring_pts((0, 0, -4.2 + 8.4 * i / 20), (0.66 if 0 < i < 20 else 0.56) * (1 + 0.012 * math.sin(i * 2.3)), 36, 'z') for i in range(21)])
    S.append(mk("log", bm, wood))
    bm = bmesh.new()
    for z in (-3.7, -3.2, 3.4):
        loft(bm, [ring_pts((0, 0, z + dz), 0.70, 36, 'z') for dz in (-0.14, 0.14)], cap_ends=False)
        for s in (-0.14, 0.14):
            torus(bm, (0, 0, z + s), 0.69, 0.035, axis='z', n=36, seg=7)
        for k in range(8):
            a = k / 8 * math.tau
            ball(bm, (0.71 * math.cos(a), 0.71 * math.sin(a), z), 0.055, 8, 6)
    S.append(mk("hoops", bm, iron))
    bm = bmesh.new()
    for z in (-2.2, 2.2):
        for k in range(3):
            torus(bm, (0, 0, z + k * 0.2 - 0.2), 0.70, 0.11, axis='z', n=36, seg=8)
        for sx in (-1, 1):
            rope(bm, curve([(sx * 0.62, 0.35, z), (sx * 0.72, 2.2, z), (sx * 0.55, 5.4, z)], 60), 0.13)
    S.append(mk("ropes", bm, hemp, limit=8000))
    return finish("SK_Bonsho", {"a": {"Bell": B}, "b": {"Striker": S}}, pose={"Striker": ((0, 1.9, -9.2), (0, 0, 0))}, cam_dir=(0.75, 1.0, 0.16))


# =================================================================== 4. SUZAKU
def bird_body(p):
    q = p.mirror()
    d = chain(p, [(0, 0, 1.6), (0, 0.05, 0.3), (0, 0.15, -0.9)], [0.42, 0.86, 0.72], 0.4, flat=(1, 1.05, 0.95))
    d = smin(d, chain(p, [(0, 0.35, -1.2), (0, 1.00, -1.85), (0, 1.62, -2.15), (0, 2.05, -2.55)], [0.50, 0.33, 0.27, 0.30], 0.25), 0.22)
    d = smin(d, ell(p, (0, 2.12, -2.72), (0.34, 0.34, 0.44)), 0.10)
    d = smin(d, chain(p, [(0, 2.10, -3.02), (0, 2.02, -3.40), (0, 1.78, -3.66)], [0.20, 0.13, 0.025], 0.06), 0.05)
    d = cut(d, chain(q, [(0.0, 1.97, -3.6), (0.16, 1.98, -3.15), (0.24, 2.02, -2.95)], [0.012, 0.018, 0.015]), 0.015)
    d = cut(d, ell(q, (0.30, 2.22, -2.84), (0.09, 0.085, 0.10)), 0.03)
    d = smin(d, chain(q, [(0.10, 2.38, -3.02), (0.29, 2.36, -2.88), (0.33, 2.30, -2.62)], [0.05, 0.065, 0.03], 0.03), 0.04)
    d = smin(d, ell(q, (0.62, 0.22, -0.55), (0.42, 0.40, 0.62)), 0.22)
    d = smin(d, ell(q, (0.36, -0.62, 0.55), (0.32, 0.46, 0.48)), 0.18)
    fe = np.sin(p.Z * 13 + np.abs(p.X) * 5 + 2 * vnoise(p, 2.4, 3)) * np.cos(np.arctan2(p.X, p.Y) * 9 + np.floor(p.Z * 13 / math.pi) * 1.57)
    return d - 0.018 * fe * np.clip((p.Z + 2.6) * 2, 0, 1) + fbm(p, 2.6, 91, 3) * 0.02


def m_plumage(name, a, b_, c):
    mat, g, b = _new_mat(name)
    if not g:
        return mat
    v = g.voronoi(6.5, 'F1', vec=g.mapping(scale=(1, 0.5, 1)))
    s = g.noise(9, 7, 0.65, 0.5, vec=g.mapping(scale=(5, 0.7, 5)))
    col = g.mix(g.mr(v, 0.05, 0.55), c, b_)
    col = g.mix(g.mr(v, 0.35, 0.8), col, a)
    col = g.mix(g.math('MULTIPLY', g.mr(s, 0.3, 0.7, 1, 0), 0.45), col, tuple(x * 0.35 for x in a))
    col = g.mix(g.math('MULTIPLY', g.crevice(0.4), 0.7), col, tuple(x * 0.25 for x in a))
    MV._finish(g, b, col, g.mr(s, 0, 1, 0.7, 0.42), 0.0, g.math('SUBTRACT', s, v), 0.6, 0.03)
    return mat


def build_suzaku():
    N.clear()
    random.seed(77)
    pl = m_plumage("Plumage", (0.26, 0.014, 0.008), (0.50, 0.050, 0.012), (0.74, 0.26, 0.030))
    gold = V2("SacredGold")
    QC = (0.30, 0.07, 0.02)
    fr = m_feather("SzRed", (0.24, 0.010, 0.007), (0.46, 0.030, 0.010), (0.78, 0.24, 0.020), L=5.4, W=0.5, quill=0.030, qc=QC)
    fs = m_feather("SzHackR", (0.22, 0.010, 0.007), (0.44, 0.030, 0.010), (0.66, 0.13, 0.014), L=1.1, W=0.2, quill=0.010, qc=QC)
    fg = m_feather("SzHackG", (0.34, 0.040, 0.010), (0.62, 0.15, 0.014), (0.80, 0.42, 0.050), L=1.1, W=0.2, quill=0.010, qc=QC)
    fo = m_feather("SzOr", (0.34, 0.030, 0.008), (0.60, 0.12, 0.012), (0.82, 0.42, 0.045), L=2.4, W=0.4, quill=0.026, qc=QC)
    fd = m_feather("SzDark", (0.10, 0.007, 0.007), (0.30, 0.016, 0.009), (0.60, 0.090, 0.012), band=(0.72, 0.36, 0.045), L=6.4, W=0.5, quill=0.034, qc=(0.20, 0.03, 0.012))
    B = [sculpt("bird", (-1.35, -1.35, -3.85), (1.35, 2.65, 2.2), 0.030, bird_body, pl, 15000)]
    ey = m_eye("SzEye", iris=(0.75, 0.50, 0.08), white=(0.30, 0.05, 0.02), ring=(0.35, 0.90))
    for sx in (-1, 1):
        e = eye(f"e{sx}", (0, 0, 0), 0.085, ey)
        move([e], (sx * 0.285, 2.22, -2.84), (0, -sx * 74, 0))
        B.append(e)
    for i in range(5):   # crest
        o = plume(f"cr{i}", 1.55 + 0.18 * (2 - abs(i - 2)), 0.13, fo, bend=-0.35, seed=i, rows=18, cols=6, thick=0.02)
        move([o], (0, 2.36, -2.55 + 0.02 * i), (38 + i * 13, 0, (i - 2) * 7))
        B.append(o)
    k = 0
    for ring in range(7):   # neck hackles and breast, laid like tiles
        t = ring / 6
        c = Vector((0, 1.75, -2.10)).lerp(Vector((0, 0.45, -1.15)), t)
        n = 9 + ring * 2
        for j in range(n):
            a = j / n * math.tau + ring * 0.3
            o = plume(f"hk{k}", 0.62 + 0.42 * t, 0.12 + 0.09 * t, fs if (ring + j) % 3 else fg, bend=0.30, seed=k, rows=9, cols=5, thick=0.016, quill=0.35)
            R = 0.27 + 0.36 * t
            ax = (Vector((0, 0.15, -0.55)) - Vector((0, 1.95, -2.30))).normalized()      # down the neck
            u_ = Vector((1, 0, 0))
            w_ = ax.cross(u_).normalized()
            out = u_ * math.cos(a) + w_ * math.sin(a)
            lay(o, tuple(c + out * R * 0.96), ax * (0.94 + 0.2 * t) + out * 0.24, -out)
            B.append(o)
            k += 1
    bm = bmesh.new()
    for sx in (-1, 1):   # legs tucked back, gold claws
        N.tube(bm, curve([(sx * 0.38, -0.90, 0.75), (sx * 0.40, -1.32, 1.05), (sx * 0.40, -1.50, 1.75)], 14), [0.12, 0.115, 0.11, 0.105, 0.10, 0.095, 0.09, 0.09, 0.09, 0.09, 0.09, 0.09, 0.10, 0.11], segs=10, tip=False, amp=0.01)
        for t in (-26, 0, 26):
            d = Vector((math.sin(math.radians(t)), -0.35, math.cos(math.radians(t))))
            b0 = Vector((sx * 0.40, -1.50, 1.75))
            N.tube(bm, curve([tuple(b0), tuple(b0 + d * 0.38), tuple(b0 + d * 0.62 + Vector((0, -0.25, 0)))], 9), [0.085, 0.08, 0.075, 0.07, 0.06, 0.05, 0.035, 0.02, 0.008], segs=8, tip=True)
    for a in range(9):   # breast plate of gilt drops
        t = a / 8 * 2 - 1
        ball(bm, (0.52 * math.sin(t * 1.3), 0.55 - 0.42 * math.cos(t * 1.3), -1.72 + 0.22 * t * t), 0.085, 10, 8)
    B.append(mk("gold", bm, gold))
    # ---- wing (right), root at the origin, spread along +X
    W = []
    bm = bmesh.new()
    P = curve([(0, 0, 0), (1.5, 0.38, -0.35), (3.1, 0.50, -0.20), (4.6, 0.30, 0.25), (5.7, 0.05, 0.75)], 30)
    N.tube(bm, P, [0.40 * (1 - 0.72 * i / 29) for i in range(30)], segs=14, tip=True, amp=0.02, seed=2, flat=0.7)
    W.append(mk("arm", bm, pl))
    for layer, (n, L0, L1, w, m, y0) in enumerate(((17, 4.0, 6.4, 0.44, fd, -0.10), (17, 2.4, 3.6, 0.42, fr, 0.03), (16, 1.2, 1.9, 0.34, fo, 0.15))):
        for i in range(n):
            t = i / (n - 1)
            c = Vector(P[min(29, int(t * 28))])
            ang = 176 - 92 * t ** 1.25   # from straight back to nearly sideways
            L = L0 + (L1 - L0) * math.sin(min(1, t * 1.25) * math.pi / 2) * (1 - 0.18 * max(0, t - 0.75) * 4)
            o = plume(f"w{layer}_{i}", L, w, m, bend=0.10 + 0.05 * layer, seed=layer * 40 + i, rows=22 if layer < 2 else 12, cols=7, thick=0.022)
            # canonical feather: +Y blade -> lay it flat in XZ, then turn about Y
            move([o], (0, 0, 0), (90, 0, 0))
            move([o], (c.x, c.y + y0 + 0.012 * (i % 2), c.z), (0, 180 - ang, 3))
            W.append(o)
    # ---- tail: seven long plumes with an eye at the end, along +Z
    T = []
    fe = [m_feather(f"SzTail{i}", (0.20, 0.010, 0.008), (0.48, 0.040, 0.010), (0.82, 0.36, 0.035), band=(0.78, 0.44, 0.06), L=9.0, W=0.42, quill=0.030, qc=QC) for i in range(2)]
    teal = m_lacquer("SzTeal", (0.012, 0.10, 0.12), chip=0.2, rough=(0.12, 0.25))
    for i in range(7):
        t = i - 3
        L = 9.4 - 0.75 * abs(t)
        o = plume(f"t{i}", L, 0.40, fe[i % 2], bend=0.05, seed=200 + i, rows=46, cols=7, thick=0.03)
        # the eye at the end of the plume: a gilt drop with a dark lacquer pupil, lying on the feather
        yc = L * 0.90
        zc = 0.05 * L * 0.5 * 0.81
        bm = bmesh.new()
        for sg in (-1, 1):
            loft(bm, [[(rr * math.cos(a_) * 0.86, yc + rr * math.sin(a_) * (1.35 if math.sin(a_) > 0 else 1.0), zc + sg * zz) for a_ in [k / 32 * math.tau for k in range(32)]] for rr, zz in ((0.50, 0.012), (0.47, 0.040), (0.40, 0.046), (0.37, 0.030), (0.02, 0.030))], cap_ends=False)
        eg = mk(f"eg{i}", bm, gold)
        bm = bmesh.new()
        ball(bm, (0, yc + 0.02, zc), 0.34, 24, 14, sq=(0.86, 1.12, 0.20))
        ep = mk(f"ep{i}", bm, teal)
        move([o, eg, ep], (0, 0, 0), (90, 0, 0))
        move([o, eg, ep], (0.10 * t, 0.02 * (i % 2), 0), (3 * math.cos(t), t * 8.5, 0))
        T += [o, eg, ep]
    return finish("SK_Suzaku", {"a": {"Body": B}, "b": {"WingR": W}, "c": {"Tail": T}}, mirror={"WingL": "WingR", "WingL_2": "WingR_2"}, pose={"WingR": ((0.75, 0.42, -0.65), (0, 0, 22)), "WingL": ((-0.75, 0.42, -0.65), (0, 0, -22)), "WingL_2": ((-0.75, 0.42, -0.65), (0, 0, -22)), "Tail": ((0, 0.05, 1.55), (6, 0, 0))}, cam_dir=(0.75, 0.75, 0.65))


# =================================================================== 5. KUCHISAKE
def pale_face(p):
    q = p.mirror()
    d = smin(ell(q, (0, 0.20, 0.22), (1.00, 1.42, 0.98)), ell(q, (0, -0.92, -0.04), (0.58, 0.80, 0.76)), 0.42)
    d = smin(d, ell(q, (0.60, -0.02, -0.46), (0.30, 0.24, 0.32)), 0.18)          # high cheekbones
    d = cut(d, ell(q, (0.74, -0.52, -0.62), (0.22, 0.42, 0.26), (0, 0, 14)), 0.22)   # hollow cheeks
    d = smin(d, chain(q, [(0.12, 0.36, -0.82), (0.44, 0.47, -0.76), (0.80, 0.42, -0.46)], [0.07, 0.085, 0.05], 0.08), 0.17)
    d = cut(d, ell(q, (0.41, 0.15, -0.98), (0.30, 0.20, 0.34), (0, 0, 4)), 0.10)     # sunken sockets
    c = (0.41, 0.13, -0.60)
    s_ = ell(q, c, (0.252, 0.252, 0.252))
    tilt = (q.X - 0.41) * 0.20
    d = smin(d, smax(s_, (0.190 + tilt) - q.Y - 0.05 * np.cos((q.X - 0.41) * 6.0) + 0.05, 0.02), 0.025)   # heavy upper lid
    d = smin(d, smax(s_, q.Y - (0.065 + tilt), 0.02), 0.035)
    d = cut(d, chain(q, [(0.17, 0.02, -0.92), (0.42, -0.10, -0.90), (0.66, 0.02, -0.72)], [0.012, 0.022, 0.01]), 0.03)
    d = smin(d, chain(p, [(0, 0.30, -0.84), (0, 0.02, -1.00), (0, -0.20, -1.08)], [0.075, 0.085, 0.105], 0.08), 0.09)
    d = smin(d, ell(q, (0.095, -0.25, -0.98), (0.075, 0.06, 0.11)), 0.04)
    d = cut(d, ell(q, (0.062, -0.31, -1.05), (0.032, 0.035, 0.07)), 0.02)
    # the cut, ear to ear, open to the back teeth
    path = [(0, -0.68, -0.72), (0.26, -0.64, -0.70), (0.52, -0.48, -0.60), (0.76, -0.22, -0.44), (0.93, 0.08, -0.18)]
    slit = chain(q, path, [0.150, 0.145, 0.125, 0.085, 0.015], 0.05, flat=(1, 1, 0.36))
    slit = slit + 0.020 * vnoise(p, 7.0, 71)
    d = cut(d, slit, 0.012)
    for x0 in (0.40, 0.62, 0.80):                                                    # old stitches that tore through
        d = cut(d, cap(q, (x0 - 0.02, -0.40 + (x0 - 0.40) * 0.9 + 0.12, -0.86 + (x0 - 0.4) * 0.55), (x0 - 0.05, -0.28 + (x0 - 0.40) * 0.9 + 0.12, -0.90 + (x0 - 0.4) * 0.55), 0.016), 0.01)
    d = smin(d, ell(q, (0, -1.30, -0.60), (0.18, 0.16, 0.18)), 0.12)
    hole = ell(p, (0, 0.2, 0.42), (0.86, 1.2, 0.88))
    d = cut(d, smax(hole, 0.05 - p.Z, 0.02), 0.03)
    d = smax(d, p.Z - 0.85, 0.05)
    cr = np.abs(vnoise(p, 1.6, 44) + 0.35 * vnoise(p, 5.0, 45))
    d = d + 0.022 * np.exp(-(cr / 0.012) ** 2) * np.clip((p.Y - 0.35) * 2, 0, 1)
    return d + fbm(p, 2.4, 47, 3) * 0.012


def shear_half(p):
    """one blade of a spring shear; pivot at the bow, blade up +Y, cutting edge towards -X"""
    # bow and arm
    d = chain(p, [(0, 0, 0), (0.62, 0.10, 0), (1.02, 0.62, 0), (1.06, 1.6, 0), (0.86, 2.8, 0), (0.72, 3.7, 0)], [0.20, 0.21, 0.22, 0.22, 0.24, 0.26], 0.18, flat=(1, 1, 1.15))
    # blade: a long triangle with a ground edge
    y0, y1 = 3.3, 11.4
    t = np.clip((p.Y - y0) / (y1 - y0), 0, 1)
    back = 1.18 - 1.10 * t ** 1.7
    edge = -0.10 + 0.0 * t
    prof = np.maximum(np.maximum(p.X - back, edge - p.X), np.maximum(y0 - p.Y, p.Y - y1))
    w = np.clip((p.X - edge) / np.maximum(back - edge, 0.05), 0, 1)
    th = (0.165 - 0.06 * t) * np.clip(w * 2.2, 0.06, 1) ** 0.8
    blade = smax(prof, np.abs(p.Z) - th, 0.015)
    blade = cut(blade, smax(np.abs(p.X - (edge + (back - edge) * 0.62)) - 0.07, 0.10 - np.abs(p.Z), 0.02), 0.02)
    chips = ell(p, (-0.12, 6.4, 0), (0.10, 0.16, 0.5))
    chips = np.minimum(chips, ell(p, (-0.12, 8.2, 0), (0.07, 0.10, 0.5)))
    blade = cut(blade, chips + 0.03 * vnoise(p, 9, 3), 0.01)
    d = smin(d, blade, 0.10)
    return d + fbm(p, 3.0, 57, 3) * 0.010


def build_kuchi():
    N.clear()
    random.seed(31)
    steel, cord = V2("DamascusSteel"), V2("CrimsonCord")
    rust = V2("ForgedIron")
    A = [sculpt("half", (-0.55, -0.45, -0.45), (1.6, 11.7, 0.45), 0.034, shear_half, steel, 15000)]
    bm = bmesh.new()
    for i in range(26):   # cord grip round the arm
        t = i / 25
        y = 0.95 + 2.35 * t
        x = 1.08 - 0.30 * max(0, t - 0.35)
        torus(bm, (x, y, 0), 0.255, 0.062, n=20, seg=7)
    A.append(mk("grip", bm, cord))
    porc = m_skin("Pale", ((0.30, 0.25, 0.23), (0.62, 0.56, 0.50), (0.80, 0.75, 0.68)), vein=(0.30, 0.16, 0.20))
    F = [sculpt("face", (-1.35, -1.75, -1.35), (1.35, 1.75, 1.0), 0.0195, pale_face, porc, 15000)]
    ey = m_eye("KuEye", iris=(0.055, 0.030, 0.022), white=(0.60, 0.52, 0.45), ring=(0.905, 0.965), veins=2.2)
    for sx in (-1, 1):
        F.append(eye(f"e{sx}", (sx * 0.41, 0.13, -0.60), 0.235, ey))
    teeth = m_bone("KuTeeth", ((0.24, 0.17, 0.09), (0.58, 0.49, 0.34), (0.80, 0.74, 0.60)), 2.4)
    bm = bmesh.new()
    gum = []
    for i in range(27):
        t = i / 26 * 2 - 1
        a_ = abs(t)
        x = t * 0.80
        yy = -0.67 + 0.52 * a_ ** 1.9
        z = -0.745 + 0.42 * a_ ** 1.7
        gum.append((x, yy, z + 0.10))
        w = 0.046 * (1 - 0.25 * a_)
        g_ = 0.125 * (1 - 0.62 * a_ ** 2)
        tooth(bm, (x, yy + g_, z + 0.01), (x + 0.004, yy + 0.008, z - 0.02), w, seg=9, flat=0.8, seed=i)
        tooth(bm, (x * 0.985, yy - g_, z + 0.03), (x * 0.985, yy - 0.004, z - 0.005), w * 0.92, seg=9, flat=0.8, seed=60 + i)
    F.append(mk("teeth", bm, teeth))
    bm = bmesh.new()   # raw gums behind the teeth
    for s_ in (-1, 1):
        N.tube(bm, [(x, y + s_ * 0.125 * (1 - 0.6 * (abs(x) / 0.8) ** 2), z) for x, y, z in gum], [0.085] * len(gum), segs=9, tip=False, amp=0.012, seed=2)
    F.append(mk("gums", bm, m_skin("Gum", ((0.10, 0.010, 0.012), (0.26, 0.030, 0.030), (0.42, 0.075, 0.065)), vein=(0.05, 0.005, 0.01))))
    bm = bmesh.new()
    N.blob(bm, (0, -0.42, -0.16), (0.80, 0.46, 0.34), 3, 0.08, 5)
    F.append(mk("throat", bm, V2("HollowVoid")))
    bm = bmesh.new()   # long black hair, parted in the middle
    rnd = random.Random(8)
    for i in range(230):
        sx = 1 if i % 2 else -1
        a = rnd.uniform(0.05, 1.0)
        b_ = rnd.uniform(-0.75, 1.0)
        root = Vector((sx * 0.98 * math.sin(a * 1.5) * 0.98, 1.50 - 0.32 * a * a, b_ * 0.95 * (0.4 + 0.6 * a)))
        L = rnd.uniform(3.2, 5.4)
        sway = rnd.uniform(-0.22, 0.22)
        P = curve([tuple(root - Vector((sx * 0.18, -0.10, 0))), tuple(root + Vector((sx * 0.22, -0.12, 0))), tuple(Vector((sx * (1.16 + 0.20 * rnd.random()), 0.2, root.z * 0.85 - 0.1))),
                   tuple(Vector((sx * (1.10 + 0.35 * rnd.random() + sway), -1.6, root.z * 0.8 + sway))), tuple(Vector((sx * (0.95 + 0.5 * rnd.random() + sway), 1.4 - L, root.z * 0.7 + 1.6 * sway)))], 17)
        r0 = rnd.uniform(0.045, 0.085)
        N.tube(bm, P, [r0 * (0.8 + 0.3 * math.sin(math.pi * k / 16)) * (1 - (k / 16) ** 4 * 0.9) for k in range(17)], segs=5, tip=True, seed=i, flat=0.5)
    F.append(mk("hair", bm, m_hair("KuHair"), limit=17500))
    cl = m_cloth("KuMask", (0.62, 0.60, 0.56), stain=(0.22, 0.05, 0.03), weave=40)
    bm = bmesh.new()   # the torn mask hangs from one ear

    def mf(u, v):
        x = 0.98 + 0.10 * math.sin(v * 3) - 0.05 * u
        return (x + 0.10 * math.sin(u * 6 + v * 2), -0.15 - 1.35 * u + 0.10 * math.sin(v * 9) * u, -0.62 + 0.80 * (v - 0.5) + 0.08 * math.sin(u * 5))
    plate(bm, 22, 14, mf, 0.03)
    N.tube(bm, curve([(0.98, -0.15, -0.95), (1.18, 0.25, -0.2), (1.02, -0.15, -0.25)], 14), [0.022] * 14, segs=6)
    F.append(mk("mask", bm, cl))
    return finish("SK_Kuchisake", {"a": {"BladeR": A}, "b": {"Face": F}}, mirror={"BladeL": "BladeR", "BladeL_2": "BladeR_2"},
                  pose={"BladeR": ((0, -7.5, -2.2), (0, 0, -16)), "BladeL": ((0, -7.5, -2.35), (0, 0, 16)), "BladeL_2": ((0, -7.5, -2.35), (0, 0, 16)), "Face": ((0, 3.6, 0), (0, 0, 0))}, cam_dir=(0.25, 1.0, 0.06))


def bell_ink():
    """columns of characters cast into the bell (system fonts, drawn with Blender's own image buffer)"""
    p = os.path.join(SRC, "bell_ink.png")
    if not os.path.exists(p):
        raise RuntimeError("run yokai_masks.py first")


BUILD2 = {"SK_Tengu": build_tengu, "SK_Tsuchigumo": build_tsuchi, "SK_Cocoon": build_cocoon, "SK_Bonsho": build_bonsho, "SK_Suzaku": build_suzaku, "SK_Kuchisake": build_kuchi}


def main(table):
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["ALL"]
    names = list(table) if (not argv or "ALL" in argv) else argv
    for n in names:
        t0 = time.time()
        try:
            r = table[n]()
            print("UNK_BUILT", n, "total", r["total_tris"], {k: v["tris"] for k, v in r["parts"].items()}, f"{time.time() - t0:.0f}s", flush=True)
        except Exception as e:
            import traceback
            traceback.print_exc()
            print("UNK_FAIL", n, e, flush=True)
    print("UNK_DONE", flush=True)


if __name__ == "__main__":
    main(BUILD2)
