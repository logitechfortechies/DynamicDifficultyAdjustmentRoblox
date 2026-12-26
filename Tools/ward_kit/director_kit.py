# director_kit.py - Signal 121.5 (the Broadcaster) and Oracle Kagura, sculpted and baked in Blender (Dec 23 2026)
#   blender -b --factory-startup --python director_kit.py -- DK_Signal DK_Oracle
# Same characters as the old part-built OverseerModel, same framing (head centre 1.6 studs above the root, front = -Z).
# Folklore subjects, our own designs. Output: Assets\Directors_HQ\{fbx,tex,preview,manifest}. No emissive materials.
import os, sys
WK = os.path.dirname(os.path.abspath(__file__))
if WK not in sys.path:
    sys.path.insert(0, WK)
from spell_yokai import *
import unknown_lib as UL
from spell_old20 import m_porcelain, lathe, ofuda

OUT = os.path.join(os.path.dirname(UL.ROOT), "Directors_HQ")
for k in ("fbx", "tex", "preview", "manifest"):
    UL.D[k] = os.path.join(OUT, k)
    os.makedirs(UL.D[k], exist_ok=True)
N.D.update({"fbx": UL.D["fbx"], "tex": UL.D["tex"], "preview": UL.D["preview"]})


# =================================================================== helpers
def aim(d, up=(0, 1, 0)):
    """Euler degrees that turn +Y into direction d"""
    e = Vector((0, 1, 0)).rotation_difference(Vector(d).normalized()).to_euler('XYZ')
    return tuple(math.degrees(a) for a in e)


def disc(bm, prof, seg=96, fn=None):
    """lathe around Z: prof = [(r, z)]"""
    loft(bm, [[((fn(a, r, z) if fn else r) * math.cos(a), (fn(a, r, z) if fn else r) * math.sin(a), z) for a in [k / seg * math.tau for k in range(seg)]] for r, z in prof])


def drape(bm, rows, cols, fn, tear=None, thick=0.035, closed=False):
    """cloth over any surface fn(u, v) -> point; tear(u, v) -> True where the weave is gone"""
    t = bmesh.new()
    g = [[t.verts.new(r2b(*fn(r / (rows - 1), c / (cols if closed else cols - 1)))) for c in range(cols)] for r in range(rows)]
    for r in range(rows - 1):
        for c in range(cols if closed else cols - 1):
            k = (c + 1) % cols
            if not (tear and tear((r + 0.5) / (rows - 1), (c + 0.5) / cols)):
                t.faces.new((g[r][c], g[r][k], g[r + 1][k], g[r + 1][c]))
    bmesh.ops.delete(t, geom=[v for v in t.verts if not v.link_faces], context='VERTS')
    for it in range(4):
        new = {}
        for v in t.verts:
            nb = [e.other_vert(v) for e in v.link_edges if e.is_boundary]
            if len(nb) == 2:
                new[v] = v.co.lerp((nb[0].co + nb[1].co) / 2, 0.55)
        for v, c in new.items():
            v.co = c
    bmesh.ops.recalc_face_normals(t, faces=t.faces)
    bmesh.ops.solidify(t, geom=list(t.faces), thickness=thick)
    vm = {v: bm.verts.new(v.co) for v in t.verts}
    for f in t.faces:
        bm.faces.new([vm[v] for v in f.verts])
    t.free()


def tube_rows(P, rx, rz=None, seg=36, fn=None):
    """rings along the polyline P for loft(); rx/rz per point; fn(i, a) -> radius factor"""
    V = [Vector(p) for p in P]
    rz = rz or rx
    rows, u0 = [], None
    for i, c in enumerate(V):
        t = (V[min(i + 1, len(V) - 1)] - V[max(i - 1, 0)]).normalized()
        ref = u0 if u0 is not None else (Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0)))
        w = t.cross(ref).normalized()
        u = w.cross(t).normalized()
        u0 = u
        rows.append([tuple(c + w * math.cos(a) * rx[i] * (fn(i, a) if fn else 1) + u * math.sin(a) * rz[i] * (fn(i, a) if fn else 1)) for a in [k / seg * math.tau for k in range(seg)]])
    return rows


def m_enamel(name, c, png=None, rect=None, ink=(0.62, 0.58, 0.48), red=(0.45, 0.03, 0.02), chip=0.5, rust=0.55, rough=(0.38, 0.58)):
    """old equipment paint: chipped to primer and bare steel, rust creeping out of the chips, soot, printed lettering"""
    mat, g, b = UL._new(name)
    if not g:
        return mat
    n1 = g.noise(1.7, 8, 0.62, 0.4)
    fine = g.noise(26, 5, 0.6)
    col = g.mix(g.mr(n1, 0.3, 0.75), tuple(x * 0.68 for x in c), c)
    col = g.mix(g.math('MULTIPLY', g.mr(fine, 0.45, 0.7), 0.16), col, tuple(min(1, x * 1.5) for x in c))
    ink_m = None
    if png:
        k, r_, _ = mask_img(g, png, *rect)
        fr = g.mr(UL_nrm(g, "Y"), 0.25, 0.6)
        wear = g.mr(g.noise(9, 7, 0.7), 0.30, 0.42)
        ink_m = g.math('MULTIPLY', g.math('MULTIPLY', k, fr), wear)
        col = g.mix(ink_m, col, ink)
        col = g.mix(g.math('MULTIPLY', g.math('MULTIPLY', r_, fr), wear), col, red)
    big = g.noise(3.2, 9, 0.72, 0.7)
    ed = g.edges(0.525, 0.60)
    ch = g.math('MAXIMUM', g.math('MULTIPLY', ed, g.mr(g.noise(6, 8, 0.72), 0.55 - 0.2 * chip, 0.62 - 0.2 * chip)), g.mr(big, 0.74 - 0.10 * chip, 0.76 - 0.10 * chip))
    halo = g.math('MAXIMUM', g.math('MULTIPLY', ed, 0.6), g.mr(big, 0.66 - 0.10 * chip, 0.76 - 0.10 * chip))
    drip = g.mr(g.noise(2.0, 7, 0.65, 0.5, vec=g.mapping(scale=(3.4, 3.4, 0.25))), 0.56, 0.74)
    ru = g.math('MULTIPLY', g.math('MAXIMUM', g.math('MULTIPLY', halo, 0.85), g.math('MULTIPLY', drip, 0.7)), rust * 1.4, clamp=True)
    rc = g.ramp(g.noise(14, 7, 0.72), [(0.2, (0.055, 0.022, 0.012)), (0.55, (0.20, 0.075, 0.028)), (0.9, (0.36, 0.17, 0.07))])
    col = g.mix(ru, col, rc)
    steel = g.mr(g.noise(8, 6, 0.7), 0.48, 0.56)
    col = g.mix(ch, col, (0.33, 0.32, 0.31))
    col = g.mix(g.math('MULTIPLY', ch, steel), col, rc)
    met = g.math('MULTIPLY', ch, g.math('SUBTRACT', 1.0, steel))
    dirt = g.crevice(0.5)
    col = g.mix(g.math('MULTIPLY', dirt, 0.85), col, (0.022, 0.018, 0.016))
    rg = g.fmix(ru, g.mr(n1, 0, 1, *rough), 0.88)
    rg = g.fmix(met, rg, 0.36)
    h = g.math('ADD', g.math('MULTIPLY', fine, 0.12), g.math('SUBTRACT', g.math('MULTIPLY', ru, 0.35), g.math('MULTIPLY', ch, 0.6)))
    MV._finish(g, b, col, rg, met, h, 0.5, 0.02)
    return mat


def UL_nrm(g, ax):
    return globals()["_nrm"](g, ax)


from spell_yokai import _nrm  # noqa: E402


def m_flat(name, c, rough=0.5, metal=0.0, var=0.25, bump=0.15, sc=8.0):
    """plain worn material (rubber, glass, wire)"""
    mat, g, b = UL._new(name)
    if not g:
        return mat
    n = g.noise(sc, 7, 0.64, 0.3)
    col = g.mix(g.mr(n, 0.3, 0.75), tuple(x * (1 - var) for x in c), tuple(min(1, x * (1 + var)) for x in c))
    col = g.mix(g.math('MULTIPLY', g.crevice(0.3), 0.7), col, tuple(x * 0.25 for x in c))
    MV._finish(g, b, col, g.mr(n, 0, 1, max(0.03, rough - 0.1), min(1, rough + 0.12)), metal, n, bump, 0.012)
    return mat


def m_jade(name):
    mat, g, b = UL._new(name)
    if not g:
        return mat
    n = g.noise(2.4, 8, 0.66, 1.4)
    v = g.mr(g.math('ABSOLUTE', g.math('SUBTRACT', g.noise(1.6, 7, 0.7, 1.6), 0.5)), 0.05, 0.0)
    col = g.ramp(n, [(0.2, (0.035, 0.13, 0.085)), (0.5, (0.10, 0.27, 0.18)), (0.85, (0.33, 0.50, 0.37))])
    col = g.mix(g.math('MULTIPLY', v, 0.5), col, (0.55, 0.62, 0.50))
    col = g.mix(g.math('MULTIPLY', g.crevice(0.3), 0.7), col, (0.05, 0.04, 0.02))
    MV._finish(g, b, col, g.mr(n, 0, 1, 0.16, 0.30), 0.0, n, 0.08, 0.01)
    return mat


# =================================================================== SIGNAL 121.5
HS, HC = 0.66, (0.0, 1.74, -0.86)         # hannya: scale and place on the screen


def hz(p):
    return -0.78 + 0.62 * (np.abs(p.X) / 0.85) ** 2


def hannya_full(p):
    q = p.mirror()
    d = smin(ell(q, (0, 0.30, 0.20), (1.02, 1.22, 0.92)), ell(q, (0, -0.55, -0.02), (0.74, 0.78, 0.80)), 0.32)
    d = smin(d, ell(q, (0.40, 1.03, -0.42), (0.30, 0.26, 0.26)), 0.20)
    d = smin(d, chain(q, [(0.10, 0.47, -0.90), (0.32, 0.68, -0.92), (0.62, 0.84, -0.73), (0.90, 0.80, -0.40)], [0.08, 0.115, 0.10, 0.05], 0.08), 0.11)
    d = cut(d, cap(q, (0.065, 0.56, -1.04), (0.11, 1.02, -0.92), 0.045, 0.02), 0.05)
    d = cut(d, chain(q, [(0.15, 1.00, -0.92), (0.40, 1.20, -0.78), (0.70, 1.16, -0.52)], [0.015, 0.025, 0.01]), 0.05)
    d = cut(d, ell(q, (0.47, 0.38, -1.00), (0.35, 0.22, 0.38), (0, 0, 9)), 0.07)
    c = (0.46, 0.37, -0.64)
    s_ = ell(q, c, (0.285, 0.285, 0.285))
    tilt = (q.X - 0.46) * 0.52
    d = smin(d, smax(s_, (0.418 + tilt) - q.Y, 0.02), 0.03)
    d = smin(d, smax(s_, q.Y - (0.268 + tilt * 0.6), 0.02), 0.035)
    for i in range(3):
        d = cut(d, chain(q, [(0.20, 0.18 - 0.09 * i, -0.96), (0.48, 0.05 - 0.10 * i, -0.90), (0.80, 0.16 - 0.10 * i, -0.60)], [0.010, 0.020, 0.008]), 0.035)
    d = smin(d, ell(q, (0.70, -0.02, -0.55), (0.34, 0.24, 0.32)), 0.14)
    d = smin(d, chain(p, [(0, 0.46, -0.90), (0, 0.10, -1.10), (0, -0.13, -1.22)], [0.09, 0.12, 0.15], 0.08), 0.10)
    d = smin(d, ell(q, (0.145, -0.15, -1.05), (0.125, 0.105, 0.16)), 0.05)
    d = cut(d, ell(q, (0.09, -0.24, -1.15), (0.048, 0.05, 0.10)), 0.025)
    d = cut(d, chain(q, [(0.20, -0.16, -1.10), (0.52, -0.22, -0.92), (0.86, -0.02, -0.60)], [0.02, 0.04, 0.02]), 0.06)
    d = smin(d, chain(q, [(0, -0.50, -0.98), (0.36, -0.46, -0.90), (0.66, -0.30, -0.70), (0.90, -0.05, -0.42)], [0.055, 0.06, 0.055, 0.03], 0.03), 0.05)
    d = smin(d, chain(q, [(0, -1.06, -0.90), (0.34, -0.99, -0.82), (0.62, -0.72, -0.62), (0.88, -0.26, -0.36)], [0.055, 0.06, 0.05, 0.03], 0.03), 0.05)
    d = smin(d, ell(q, (0, -1.27, -0.52), (0.34, 0.22, 0.32)), 0.14)
    mouth = chain(q, [(0, -0.78, -0.92), (0.34, -0.72, -0.86), (0.62, -0.50, -0.68), (0.86, -0.16, -0.42)], [0.235, 0.225, 0.175, 0.04], 0.08, flat=(1, 1, 0.42))
    d = cut(d, mouth, 0.03)
    ear = chain(q, [(0.96, 0.22, -0.05), (1.14, 0.44, 0.05), (1.24, 0.74, 0.12)], [0.13, 0.12, 0.02], 0.04)
    d = smin(d, cut(ear, chain(q, [(1.02, 0.26, -0.18), (1.16, 0.56, -0.06)], [0.07, 0.03]), 0.03), 0.05)
    d = cut(d, ell(p, (0, 0.05, 0.40), (0.86, 1.20, 0.92)), 0.04)
    d = smax(d, p.Z - 0.30, 0.04)
    cr = np.abs(vnoise(p, 1.5, 61) + 0.35 * vnoise(p, 5.0, 62))
    d = d + 0.035 * np.exp(-(cr / 0.011) ** 2) * np.clip((p.X - 0.12) * 3, 0, 1) * np.clip((p.Y - 0.2) * 2, 0, 1)      # one real crack
    return d + fbm(p, 2.6, 63, 3) * 0.010


def hannya_up(p):
    return smax(hannya_full(p), hz(p) + 0.02 - p.Y, 0.025)


def hannya_jaw(p):
    return smax(hannya_full(p), p.Y - (hz(p) - 0.02), 0.025)


def tv_box(p):
    q = p.mirror()
    d = rbox(p, (0, 1.58, -0.10), (1.30, 1.14, 0.86), 0.20)
    d = smin(d, rbox(p, (0, 1.50, 0.66), (0.94, 0.82, 0.56), 0.28), 0.16)
    d = smin(d, rbox(p, (0, 1.48, 1.12), (0.46, 0.42, 0.24), 0.14), 0.08)
    hole = rbox(p, (0, 1.79, -0.98), (0.99, 0.76, 0.48), 0.26)
    frame = rbox(p, (0, 1.79, -0.94), (1.11, 0.88, 0.09), 0.30)
    d = smin(d, frame, 0.03)
    d = cut(d, hole, 0.05)
    d = cut(d, rbox(p, (0, 0.66, -1.02), (1.19, 0.195, 0.085), 0.05), 0.02)
    for i in range(7):
        d = cut(d, rbox(p, (-0.36 + 0.085 * i, 0.66, -0.95), (0.022, 0.125, 0.10), 0.018), 0.006)
    for i in range(8):
        d = cut(d, rbox(q, (1.32, 1.02 + 0.155 * i, 0.12), (0.10, 0.036, 0.44), 0.03), 0.012)
        d = cut(d, rbox(p, (0, 1.02 + 0.13 * i, 1.40), (0.34, 0.025, 0.12), 0.02), 0.01)
    d = cut(d, ell(p, (-1.46, 2.72, -0.72), (0.46, 0.42, 0.54)), 0.14)
    d = cut(d, ell(p, (1.50, 0.62, 0.25), (0.30, 0.34, 0.46)), 0.12)
    for x, y in ((-1.17, 0.52), (1.17, 0.52), (-1.17, 2.60), (1.17, 2.60)):
        d = smin(d, ell(p, (x, y, -0.955), (0.055, 0.055, 0.035)), 0.008)
    return d + fbm(p, 1.6, 71, 3) * 0.012 + vnoise(p, 9.0, 72) * 0.0025


def shard(bm, pts, z, th=0.022, tilt=0.0):
    c = (sum(x for x, _ in pts) / len(pts), sum(y for _, y in pts) / len(pts))
    f = [bm.verts.new(r2b(x, y, z + tilt * (x - c[0]))) for x, y in pts]
    k = [bm.verts.new(r2b(x, y, z + th + tilt * (x - c[0]))) for x, y in pts]
    bm.faces.new(f)
    bm.faces.new(list(reversed(k)))
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        bm.faces.new((f[i], k[i], k[j], f[j]))


def cable(bm, P, r, n=26, seg=8, seed=0):
    N.tube(bm, curve(P, n), [r] * n, segs=seg, tip=False, amp=r * 0.05, seed=seed)


def plug(bm, a, d, r):
    d = Vector(d).normalized()
    a = Vector(a)
    N.tube(bm, [tuple(a - d * 0.02), tuple(a + d * 0.10), tuple(a + d * 0.11), tuple(a + d * 0.15), tuple(a + d * 0.155), tuple(a + d * 0.24), tuple(a + d * 0.27)],
           [r * 1.45, r * 1.45, r * 1.1, r * 1.1, r * 0.62, r * 0.62, r * 0.30], segs=12, tip=False)


def build_signal():
    N.clear()
    random.seed(1215)
    rnd = random.Random(1215)
    iron, brass, gold = V2("ForgedIron"), V2("AntiqueBronze"), V2("SacredGold")
    rubber = m_flat("Cable", (0.030, 0.028, 0.028), 0.55)
    cordr = m_flat("CableRed", (0.20, 0.022, 0.018), 0.5)
    # ---------------------------------------------------------------- television
    paint = m_enamel("TvPaint", (0.120, 0.128, 0.112), "tv_panel.png", (0, 0.66, 2.4, 0.42), chip=0.55, rust=0.6)
    T = [sculpt("tv", (-1.62, 0.30, -1.20), (1.62, 2.92, 1.52), 0.021, tv_box, paint, 15500)]
    bm = bmesh.new()
    lathe(bm, [(0.02, 0), (0.125, 0), (0.130, 0.012), (0.125, 0.045), (0.108, 0.05), (0.104, 0.15), (0.092, 0.168), (0.02, 0.170)], 60, lambda a, r, y: r * (1 + (0.035 * math.copysign(1, math.sin(a * 15)) if 0.049 < y < 0.16 else 0)))
    k1 = mk("knob", bm, m_flat("Bakelite", (0.055, 0.032, 0.022), 0.28))
    k2 = k1.copy()
    k2.data = k1.data.copy()
    bpy.context.scene.collection.objects.link(k2)
    move([k1], (0.41, 0.69, -0.925), (-90, 0, 0))
    move([k2], (0.74, 0.69, -0.925), (-90, 0, 0))
    bm = bmesh.new()
    box(bm, (0.41 + 0.045, 0.76, -1.103), (0.010, 0.030, 0.006), (0, 0, -32), 0.003, 1)
    box(bm, (0.74 - 0.07, 0.735, -1.103), (0.010, 0.030, 0.006), (0, 0, 58), 0.003, 1)
    box(bm, (1.03, 0.68, -0.95), (0.055, 0.075, 0.030), bev=0.01)
    T += [k1, k2, mk("switch", bm, brass)]
    # antenna: one straight, one snapped sideways, a shrine paper tied to it
    bm = bmesh.new()
    ball(bm, (0, 2.74, 0.42), 0.20, 28, 14, (1, 0.55, 1))
    for P in ([(-0.06, 2.80, 0.42), (-0.52, 3.55, 0.50), (-0.86, 4.10, 0.56)], [(0.06, 2.80, 0.42), (0.46, 3.30, 0.46), (1.02, 3.28, 0.58)]):
        N.tube(bm, [P[0], tuple(Vector(P[0]).lerp(Vector(P[1]), 0.98)), P[1]], [0.028, 0.028, 0.028], segs=12, tip=False)
        N.tube(bm, [P[1], P[2]], [0.018, 0.016], segs=10, tip=False)
        ball(bm, P[2], 0.036, 14, 8)
    T.append(mk("antenna", bm, V2("MoonSilver")))
    # megaphones
    red = m_enamel("HornPaint", (0.215, 0.050, 0.036), chip=0.9, rust=0.9, rough=(0.34, 0.55))
    dark = m_flat("HornIn", (0.050, 0.040, 0.036), 0.7)
    for s in (-1, 1):
        d = Vector((s * 0.40, 0.30, -0.86)).normalized()
        o = Vector((s * 1.00, 2.92, 0.34))
        bm = bmesh.new()
        lathe(bm, [(0.02, -0.30), (0.17, -0.30), (0.19, -0.28), (0.19, -0.06), (0.15, 0.0), (0.105, 0.05), (0.12, 0.25), (0.17, 0.48), (0.26, 0.70), (0.40, 0.86), (0.545, 0.94), (0.575, 0.955), (0.585, 0.985), (0.565, 1.01), (0.54, 1.0),
                   (0.40, 0.90), (0.25, 0.72), (0.16, 0.50), (0.11, 0.30), (0.02, 0.28)], 56, lambda a, r, y: r * (1 + 0.012 * math.sin(a * 3 + y * 4)))
        h = mk("horn", bm, red, limit=5200)
        bm = bmesh.new()
        lathe(bm, [(0.015, 0.42), (0.10, 0.44), (0.15, 0.62), (0.175, 0.80), (0.155, 0.83), (0.12, 0.72), (0.015, 0.70)], 36)
        hi = mk("hornin", bm, dark)
        move([h, hi], tuple(o), aim(d))
        bm = bmesh.new()
        for z in (-0.02, 0.30):
            box(bm, (s * 0.96, 2.76, 0.40 + z * 0.8), (0.05, 0.13, 0.018), (0, 0, s * -10), 0.008)
        box(bm, (s * 0.96, 2.70, 0.50), (0.15, 0.022, 0.24), (0, s * 14, 0), 0.01)
        for z in (0.32, 0.66):
            cyl(bm, (s * 0.96, 2.70, z), (s * 0.96, 2.755, z), 0.034, seg=6)
        T += [h, hi, mk("bracket", bm, iron)]
        bm = bmesh.new()
        e = o - d * 0.28
        cable(bm, [tuple(e), (s * 1.02, 2.96, 0.86), (s * 0.70, 2.55, 1.16), (s * 0.40, 1.95, 1.34)], 0.030, seed=s)
        T.append(mk("hornwire", bm, rubber))
    pap = m_paper("SigFuda", (("ofuda_ink.png", 0, 0, 0.50, 1.44),), burn=0.7)
    bm = bmesh.new()
    ofuda(bm, (0, 0.72, 0), 0.49, 1.44, curl=0.10, seed=2)
    f0 = mk("f0", bm, pap)
    fudas = []
    for i in range(5):
        c = f0.copy()
        c.data = f0.data.copy()
        bpy.context.scene.collection.objects.link(c)
        fudas.append(c)
    bpy.data.objects.remove(f0, do_unlink=True)
    T += move([fudas[0]], (1.335, 1.72, -0.28), (0, 90, 7), 0.72)
    # ---------------------------------------------------------------- the broken tube
    glass = m_flat("TubeGlass", (0.040, 0.056, 0.052), 0.10, 0.0, 0.35, 0.05, 3.0)
    bm = bmesh.new()
    box(bm, (0, 1.79, -0.545), (1.0, 0.78, 0.02), bev=0.01)
    void = mk("void", bm, m_flat("TubeVoid", (0.010, 0.010, 0.011), 0.85))
    bm = bmesh.new()
    n = 23
    for i in range(n):                                                                    # what is left of the glass, all round the hole
        a0, a1 = i / n * math.tau, (i + 1) / n * math.tau

        def edge(a, k):
            c, s_ = math.cos(a), math.sin(a)
            r = min(0.985 / max(1e-3, abs(c)), 0.755 / max(1e-3, abs(s_)))
            r = min(r, 1.10)
            return (c * r * k, 1.79 + s_ * r * k)
        ky = rnd.uniform(0.60, 0.80)
        am = (a0 + a1) / 2 + rnd.uniform(-0.06, 0.06)
        shard(bm, [edge(a0, 1.0), edge((a0 + a1) / 2, 1.0), edge(a1, 1.0), edge(a1, rnd.uniform(0.86, 0.95)), edge(am, ky), edge(a0, rnd.uniform(0.86, 0.95))], -0.80 - 0.05 * rnd.random(), tilt=rnd.uniform(-0.12, 0.12))
    S = [void, mk("shards", bm, glass, smooth=False)]
    # ---------------------------------------------------------------- hannya
    face = m_porcelain("Hannya", "hannya_paint.png", (0, 0.10, 2.6, 3.4))
    M = [sculpt("hann", (-1.42, -1.62, -1.50), (1.42, 1.62, 0.42), 0.0185, hannya_up, face, 15500, single=True)]
    J = [sculpt("jaw", (-1.10, -1.70, -1.10), (1.10, 0.10, 0.42), 0.0185, hannya_jaw, face, 6500, single=True)]
    em = m_eye("HannEye", iris=(0.40, 0.20, 0.03), pupil=(0.004, 0.003, 0.003), white=(0.44, 0.27, 0.075), ring=(0.83, 0.972), veins=0.0)
    for s in (-1, 1):
        M.append(eye("eye", (s * 0.46, 0.37, -0.64), 0.245, em))
    bu, bl = bmesh.new(), bmesh.new()

    def lip(x, up):
        t = min(1, abs(x) / 0.90)
        return (x, (-0.52 + 0.46 * t ** 1.9) if up else (-1.03 + 0.76 * t ** 2.1), (-0.90 + 0.46 * t ** 1.7) if up else (-0.82 + 0.44 * t ** 1.7))
    for s in (-1, 1):
        for i in range(6):
            x = s * (0.055 + 0.112 * i)
            fang = i == 3
            a = lip(x, True)
            tooth(bu, a, (x * 1.01, a[1] - (0.34 if fang else 0.155), a[2] - (0.07 if fang else 0.0)), 0.075 if fang else 0.056, flat=0.62, seed=i + s)
            a = lip(x * 0.96, False)
            fang = i == 4
            tooth(bl, a, (x * 0.97, a[1] + (0.33 if fang else 0.145), a[2] - (0.06 if fang else 0.0)), 0.070 if fang else 0.054, flat=0.62, seed=i + 9 * s)
    M.append(mk("teethU", bu, gold))
    J.append(mk("teethL", bl, gold))
    bm = bmesh.new()
    for s in (-1, 1):
        P = curve([(s * 0.44, 1.10, -0.40), (s * 0.60, 1.56, -0.62), (s * 0.92, 2.06, -0.58), (s * 1.04, 2.66, -0.22)], 34)
        N.tube(bm, P, [0.185 * (1 - (i / 33) ** 1.5 * 0.94) * (1 + 0.05 * math.sin(i * 2.2) * (1 - i / 33)) for i in range(34)], segs=20, tip=True, amp=0.008, seed=s)
    M.append(mk("horns", bm, m_bone("HannHorn", ((0.045, 0.028, 0.020), (0.16, 0.10, 0.065), (0.42, 0.31, 0.19)), 1.4)))
    bm = bmesh.new()
    for i in range(78):                                                                    # hair torn loose at the temples
        s = 1 if i % 2 else -1
        x, L = rnd.uniform(0.62, 0.98), rnd.uniform(1.0, 2.3)
        P = curve([(s * x * 0.8, 1.16 + rnd.uniform(-0.1, 0.12), 0.12), (s * (x + 0.10), 0.98, -0.18 + rnd.uniform(-0.16, 0.12)), (s * (1.04 + rnd.uniform(0, 0.16)), 0.30, -0.24 + rnd.uniform(-0.2, 0.2)), (s * (1.02 + rnd.uniform(-0.1, 0.3)), 1.0 - L, -0.30 + rnd.uniform(-0.3, 0.2))], 15) if i < 58 else curve([(s * rnd.uniform(0.05, 0.30), 1.26, 0.05), (s * rnd.uniform(0.10, 0.34), 1.20, -0.52), (s * rnd.uniform(0.18, 0.60), 0.78, -1.04), (s * rnd.uniform(0.30, 0.95), rnd.uniform(-0.1, 0.35), -1.10 + rnd.uniform(0, 0.35))], 15)
        r0 = rnd.uniform(0.018, 0.034)
        N.tube(bm, P, [r0 * (1 - (k / 15) ** 3 * 0.85) for k in range(15)], segs=5, tip=True, seed=i, flat=0.6)
    M.append(mk("hair", bm, m_hair("HannHair"), limit=6000))
    move(M, HC, s=HS)
    move(J, HC, s=HS)
    # ---------------------------------------------------------------- the relay rack in his chest
    grey = m_enamel("RackPaint", (0.105, 0.118, 0.116), chip=0.30, rust=0.22)
    dial = m_paper("Dial", (("rack_ink.png", 0, -0.70, 1.6, 1.6),), c=((0.52, 0.45, 0.31), (0.72, 0.66, 0.50)), burn=0.0)
    bm = bmesh.new()
    box(bm, (0, -0.72, 0.02), (0.84, 0.98, 0.42), bev=0.05, seg=3)
    for y, h in ((-0.33, 0.425), (-1.33, 0.255)):
        box(bm, (0, y, -0.445), (0.79, h, 0.030), bev=0.014)
    box(bm, (0, -1.665, -0.44), (0.79, 0.055, 0.028), bev=0.012)
    for sx in (-1, 1):
        cyl(bm, (sx * 0.38, -1.33, -0.46), (sx * 0.38, -1.33, -0.515), 0.315, 0.305, 40, 1)
    R = [mk("rack", bm, grey)]
    bm = bmesh.new()
    box(bm, (0, -0.815, -0.482), (0.62, 0.052, 0.010), bev=0.004, seg=1)
    for sx in (-1, 1):
        cyl(bm, (sx * 0.38, -1.33, -0.505), (sx * 0.38, -1.33, -0.522), 0.285, seg=40, rings=1)
    R.append(mk("dials", bm, dial, smooth=False))
    bm = bmesh.new()
    for y in (0.04, -0.70, -1.12, -1.54):
        for sx in (-1, 1):
            ball(bm, (sx * 0.735, y, -0.476), 0.026, 12, 8, (1, 1, 0.6))
    for sx in (-1, 1):
        torus(bm, (sx * 0.38, -1.33, -0.522), 0.298, 0.020, 'z', 44, 8)
        ball(bm, (sx * 0.38, -1.47, -0.53), 0.030, 14, 8, (1, 1, 0.7))
    for x, y in ((-0.20, -0.66), (0.20, -0.66), (0, -0.70)):
        cyl(bm, (x, y, -0.47), (x, y, -0.57), 0.036, seg=20, rings=1)
    box(bm, (0, -0.60, -0.52), (0.085, 0.045, 0.040), bev=0.01)
    for i in range(6):
        cyl(bm, (-0.50 + 0.2 * i, -1.665, -0.46), (-0.50 + 0.2 * i, -1.665, -0.498), 0.030, seg=14, rings=1)
    R.append(mk("fittings", bm, brass))
    bm = bmesh.new()
    for sx, a in ((-1, 38), (1, -22)):
        a = math.radians(90 + a)
        c = (sx * 0.38, -1.47, -0.535)
        N.tube(bm, [c, (c[0] + math.cos(a) * 0.36, c[1] + math.sin(a) * 0.36, -0.535)], [0.008, 0.004], segs=6, tip=False)
    R.append(mk("needles", bm, m_flat("Needle", (0.30, 0.02, 0.015), 0.4)))
    bm = bmesh.new()
    cable(bm, [(-0.30, -1.665, -0.50), (-0.34, -1.95, -0.72), (0.02, -2.02, -0.74), (0.10, -1.665, -0.50)], 0.026)
    cable(bm, [(0.30, -1.665, -0.50), (0.44, -1.90, -0.70), (0.62, -1.80, -0.60), (0.50, -1.665, -0.50)], 0.026, seed=3)
    tape = [(-0.36, -0.70, -0.545), (-0.20, -0.70, -0.548), (0, -0.665, -0.565), (0.20, -0.70, -0.548), (0.36, -0.70, -0.545)]
    plate(bm, 24, 3, lambda u, v: tuple(Vector(curve(tape, 24)[int(round(u * 23))]) + Vector((0, 0, 0.040 * (v - 0.5)))), 0.006)
    R.append(mk("patch", bm, cordr))
    # tape reel (own part, spins): built round the origin, axis Z
    bm = bmesh.new()

    def spokes(a, r, z):
        return r
    disc(bm, [(0.02, -0.052), (0.10, -0.052), (0.105, -0.040), (0.105, 0.040), (0.02, 0.040)], 40)
    for z in (-0.040, 0.034):
        for k in range(3):
            a0 = k * math.tau / 3
            rows = []
            for i in range(10):
                t = i / 9
                r = 0.10 + 0.245 * t
                w = 0.33 + 0.40 * (2 * t - 1) ** 2
                rows.append([(math.cos(a0 + w * j) * r, math.sin(a0 + w * j) * r) for j in (-1, -0.5, 0, 0.5, 1)])
            v0 = [[bm.verts.new(r2b(x, y, z)) for x, y in r_] for r_ in rows]
            v1 = [[bm.verts.new(r2b(x, y, z + 0.008)) for x, y in r_] for r_ in rows]
            for i in range(9):
                for j in range(4):
                    bm.faces.new((v0[i][j], v0[i][j + 1], v0[i + 1][j + 1], v0[i + 1][j]))
                    bm.faces.new((v1[i][j], v1[i + 1][j], v1[i + 1][j + 1], v1[i][j + 1]))
            for i in range(9):
                for j in (0, 4):
                    bm.faces.new((v0[i][j], v0[i + 1][j], v1[i + 1][j], v1[i][j]))
        torus(bm, (0, 0, z + 0.004), 0.352, 0.012, 'z', 56, 6)
    reel = mk("reel", bm, V2("MoonSilver"))
    bm = bmesh.new()
    disc(bm, [(0.10, -0.026), (0.275, -0.026), (0.278, -0.02), (0.278, 0.022), (0.275, 0.028), (0.10, 0.028)], 64, lambda a, r, z: r * (1 + 0.004 * math.sin(a * 5)))
    RE = [reel, mk("tape", bm, m_flat("Tape", (0.085, 0.045, 0.028), 0.32, 0.0, 0.25, 0.4, 40.0))]
    # ---------------------------------------------------------------- operator's coat
    wool = m_cloth("Coat", (0.040, 0.039, 0.044), stain=(0.10, 0.075, 0.055), weave=46)
    OPEN = 38

    def coat(u, v):
        a = math.radians(OPEN + v * (360 - 2 * OPEN))
        fold = math.sin(a * 9 + 1.3 * math.sin(a * 2)) * 0.5 + math.sin(a * 15 + 2) * 0.25
        sh = max(0.0, 1 - u / 0.07)
        rx = 1.12 * (1 - 0.40 * sh * sh) - 0.10 * math.exp(-((u - 0.30) / 0.10) ** 2) + 0.34 * max(0, u - 0.34)
        rz = 0.66 * (1 - 0.36 * sh * sh) - 0.07 * math.exp(-((u - 0.30) / 0.10) ** 2) + 0.42 * max(0, u - 0.34)
        k = 1 + (0.034 + 0.110 * max(0, u - 0.18)) * fold + 0.02 * nz(a * 2, u * 5, 3)
        flare = 0.16 * max(0, u - 0.25) * (1 if v < 0.5 else -1) * math.exp(-(min(v, 1 - v) / 0.08) ** 2)
        x, z = math.sin(a) * rx * k + flare, -math.cos(a) * rz * k
        return (x, 0.36 - 3.95 * u - 0.10 * sh * sh * 0, z + 0.10 * max(0, u - 0.5))

    def tear(u, v):
        a = v * 20
        edge_ = 0.80 + 0.13 * nz(a * 0.9, 1, 7) + 0.10 * nz(a * 2.7, 4, 2) + 0.06 * nz(a * 7, 9, 5)
        hole = nz(v * 26, u * 17, 11) > 0.60 and u > 0.42
        return u > edge_ or hole
    bm = bmesh.new()
    drape(bm, 74, 116, coat, tear, 0.034)
    C = [mk("coat", bm, wool, limit=15000)]

    def collar(u, v):
        a = math.radians(30 + v * 300)
        return (math.sin(a) * (0.70 + 0.34 * u) * (1 + 0.03 * math.sin(a * 6)), 0.30 + 0.46 * u - 0.06 * math.cos(a) + 0.03 * nz(a * 3, u, 1), -math.cos(a) * (0.50 + 0.30 * u) + 0.02)
    bm = bmesh.new()
    drape(bm, 12, 64, collar, lambda u, v: u > 0.90 + 0.12 * nz(v * 21, 3, 3), 0.045)
    for s in (-1, 1):                                                                      # lapels
        plate(bm, 26, 8, lambda u, v: (s * (0.62 + 0.10 * v * math.sin(u * 2.8) + 0.05 * u + 0.16 * v * (1 - u)), 0.34 - 1.55 * u, -0.56 - 0.05 * math.sin(v * 3) - 0.05 * math.sin(u * 3)), 0.035)
    C.append(mk("collar", bm, wool, limit=6000))
    bm = bmesh.new()
    for i in range(4):
        disc_at = (0.76, -0.62 - 0.36 * i, -0.62)
        ball(bm, disc_at, 0.062, 20, 10, (1, 1, 0.45))
    C.append(mk("buttons", bm, brass))
    A = []
    for s in (-1, 1):
        P = curve([(s * 0.96, 0.16, 0.04), (s * 1.38, -0.08, 0.04), (s * 1.62, -0.78, -0.02), (s * 1.56, -1.36, -0.30), (s * 1.42, -1.72, -0.62)], 34)
        rad = [0.30 + 0.06 * math.sin(i / 33 * 3.0) + 0.10 * (i / 33) ** 3 for i in range(34)]
        wr = lambda i, a: 1 + 0.082 * math.sin(i * 0.95 + 1.6 * math.sin(a + s) + 0.8 * math.sin(2 * a)) * (0.4 + 0.6 * math.exp(-((i - 17) / 7) ** 2)) + 0.060 * nz(i * 0.35, a * 1.5, s)
        rows = tube_rows(P, rad, [r * 0.92 for r in rad], 34, wr)
        inner = tube_rows(P[-12:], [r - 0.045 for r in rad[-12:]], None, 34, lambda i, a: wr(i + 22, a))
        bm = bmesh.new()
        loft(bm, rows + list(reversed(inner)), cap_ends=True)
        A.append(mk("sleeve", bm, wool, limit=5200))
        # hands made of cable
        bm, bp = bmesh.new(), bmesh.new()
        w = Vector((s * 1.42, -1.70, -0.60))
        for i in range(5):
            f = (i - 2) / 2
            t0 = w + Vector((0.09 * f, 0.02, 0.05 * f))
            if s > 0:                                                                      # right: closed round the microphone
                ang = f * 0.5
                tip = Vector((1.36 + 0.02 * f, -1.98 - 0.10 * i + 0.1, -1.02))
                Q = [tuple(w + Vector((0.05 * f, 0.30, 0.22))), tuple(t0), (1.42 + 0.17 * math.cos(ang), -1.92 - 0.075 * i, -0.78), (1.40, -1.95 - 0.075 * i, -1.10), (1.24, -1.94 - 0.075 * i, -1.08), tuple(Vector((1.22, -1.93 - 0.075 * i, -0.95)))]
            else:                                                                          # left: open, reaching out
                Q = [tuple(w + Vector((0.05 * f, 0.30, 0.22))), tuple(t0), tuple(w + Vector((0.24 * f, -0.26, -0.18))), tuple(w + Vector((0.40 * f, -0.62 + 0.08 * abs(f), -0.34 - 0.08 * i))), tuple(w + Vector((0.46 * f + 0.02, -0.92 + 0.14 * abs(f), -0.30 - 0.10 * i)))]
            cable(bm, Q, 0.055, 30, 10, i + 10 * s)
            C2 = curve(Q, 30)
            plug(bp, C2[-1], Vector(C2[-1]) - Vector(C2[-3]), 0.040)
        A.append(mk("fingers", bm, rubber))
        A.append(mk("tips", bp, brass))
        bm = bmesh.new()
        for k in range(3):
            torus(bm, (s * 1.42, -1.74 - 0.05 * k, -0.62 - 0.04 * k), 0.150, 0.030, 'y', 26, 8)
        A.append(mk("tapeR", bm, cordr))
    # vintage microphone
    bm = bmesh.new()
    lathe(bm, [(0.02, -0.75), (0.085, -0.75), (0.095, -0.70), (0.080, -0.30), (0.10, -0.10), (0.13, -0.04), (0.13, 0.0), (0.02, 0.0)], 30)
    m1 = mk("michandle", bm, m_flat("MicBody", (0.035, 0.034, 0.036), 0.35, 0.6))
    bm = bmesh.new()
    lathe(bm, [(0.02, 0.0), (0.15, 0.0), (0.205, 0.10), (0.215, 0.28), (0.185, 0.43), (0.10, 0.53), (0.02, 0.555)], 40)
    for i in range(9):
        y = 0.05 + 0.055 * i
        r = np.interp(y, [0, 0.10, 0.28, 0.43, 0.53], [0.15, 0.205, 0.215, 0.185, 0.10])
        torus(bm, (0, y, 0), float(r), 0.014, 'y', 40, 6)
    torus(bm, (0, 0.27, 0), 0.226, 0.024, 'x', 40, 8)
    m2 = mk("michead", bm, V2("MoonSilver"))
    move([m1, m2], (1.31, -1.66, -0.93), aim((-0.16, 1, -0.22)))
    A += [m1, m2]
    # ---------------------------------------------------------------- shrine rope, papers, tail of cables
    bm = bmesh.new()

    def belt(y, tilt, rx, rz, n=80):
        return [(math.cos(a) * rx, y + tilt * math.cos(a) + 0.03 * math.sin(a * 3), math.sin(a) * rz) for a in [k / n * math.tau for k in range(n + 1)]]
    rope(bm, belt(-1.80, 0.09, 1.14, 0.84), 0.135, turns=0.95, seg=9)
    B = [mk("shime", bm, V2("HempRope"), limit=11000)]
    bm = bmesh.new()
    for i, x in enumerate((-0.86, -0.02, 0.88)):
        shide(bm, (x, -1.92, -0.99 + 0.22 * abs(x)), 0.28, 0.86, i + 1)
    B.append(mk("shide", bm, m_paper("SigShide", burn=0.6), smooth=False))
    B += move([fudas[1]], (-0.50, -2.34, -1.06), (-8, 0, 8), 0.72)
    B += move([fudas[2]], (0.46, -2.38, -1.07), (-10, 0, -9), 0.70)
    B += move([fudas[3]], (-1.36, -0.72, -0.34), (0, 62, 5), 0.60)
    B += move([fudas[4]], (0.30, -0.08, 0.76), (6, 180, -6), 0.90)
    bm, bp, br = bmesh.new(), bmesh.new(), bmesh.new()
    for i in range(19):
        a = i / 19 * math.tau
        x, z = 0.52 * math.cos(a), 0.10 + 0.26 * math.sin(a)
        L = rnd.uniform(2.0, 3.6)
        sw = rnd.uniform(-0.35, 0.35)
        Q = [(x, -1.45, z), (x * 1.15, -2.2, z * 1.2), (x * 1.25 + sw * 0.6, -1.6 - L * 0.6, z * 1.5 + 0.12), (x * 0.9 + sw, -1.6 - L, z * 1.2 + 0.30)]
        r = rnd.choice((0.036, 0.046, 0.060))
        cable(br if i % 5 == 0 else bm, Q, r, 30, 8, i)
        C2 = curve(Q, 30)
        plug(bp, C2[-1], Vector(C2[-1]) - Vector(C2[-3]), r * 0.9)
    B += [mk("tail", bm, rubber, limit=8000), mk("tailR", br, cordr), mk("plugs", bp, brass)]
    # ---------------------------------------------------------------- paper lantern (own part, axis Y, round the origin)
    lp = m_paper("Chochin", (("chochin_ink.png", 0, 0, 1.0, 1.10),), c=((0.62, 0.50, 0.33), (0.82, 0.72, 0.52)), burn=0.25)
    bm = bmesh.new()
    prof = []
    for i in range(46):
        t = i / 45
        prof.append((0.27 + 0.20 * math.sin(math.pi * t) ** 0.55 + 0.012 * math.cos(t * math.tau * 11), -0.52 + 1.04 * t))
    lathe(bm, [(0.02, -0.52)] + prof + [(0.02, 0.52)], 56, lambda a, r, y: r * (1 - (0.16 * math.exp(-((a - 4.2) / 0.35) ** 2 - ((y + 0.12) / 0.22) ** 2) if r > 0.1 else 0)))
    L_ = [mk("paper", bm, lp, limit=8000)]
    bm = bmesh.new()
    for s in (-1, 1):
        lathe(bm, [(0.02, s * 0.50), (0.29, s * 0.50), (0.31, s * 0.53), (0.30, s * 0.60), (0.24, s * 0.62), (0.02, s * 0.62)], 40)
    torus(bm, (0, 0.62, 0), 0.23, 0.014, 'x', 30, 6)
    L_.append(mk("caps", bm, m_lacquer("LanCap", (0.022, 0.018, 0.018))))
    bm = bmesh.new()
    for i in range(16):
        a = i / 16 * math.tau
        N.tube(bm, [(0.03 * math.cos(a), -0.62, 0.03 * math.sin(a)), (0.055 * math.cos(a), -0.85, 0.055 * math.sin(a)), (0.05 * math.cos(a), -1.12 - 0.03 * (i % 3), 0.05 * math.sin(a))], [0.012, 0.014, 0.007], segs=5)
    ball(bm, (0, -0.64, 0), 0.055, 14, 8)
    L_.append(mk("tassel", bm, V2("CrimsonCord")))
    return finish("DK_Signal", {"a": {"TV": T, "Screen": S}, "b": {"Mask": M, "Jaw": J}, "c": {"Rack": R, "Reel": RE, "Lantern": L_}, "d": {"Coat": C}, "e": {"Arms": A, "Ropes": B}},
                  pose={"Reel": ((-0.36, -0.42, -0.53), (0, 0, 20)), "Lantern": ((-2.5, -0.9, -0.5), (0, 0, 0))}, cam_dir=(0.28, 1.0, 0.10), res=1100)


# =================================================================== ORACLE KAGURA
KS, KC = 0.80, (0.0, 1.62, -0.54)


def kfox(p):
    """a carved kitsune mask: triangular face, long narrow ridged snout, slanted eyes, soft cheekbones, small smiling mouth"""
    q = p.mirror()
    d = ell(q, (0, 0.34, 0.30), (0.97, 0.76, 0.70))
    d = smin(d, cap(P3(p.X * 0.94, p.Y, p.Z), (0, 0.12, 0.0), (0, -0.58, -0.58), 0.58, 0.15), 0.22)                                                                       # face runs down to a narrow chin
    d = smin(d, ell(q, (0.52, 0.02, -0.20), (0.40, 0.30, 0.36), (0, 0, 24)), 0.22)                                                                                           # cheeks
    d = smin(d, chain(P3(p.X * 1.12, p.Y, p.Z), [(0, 0.34, -0.38), (0, 0.02, -0.80), (0, -0.28, -1.20), (0, -0.46, -1.52)], [0.24, 0.27, 0.205, 0.115], 0.14), 0.20)         # snout
    d = smin(d, chain(p, [(0, -0.44, -0.50), (0, -0.60, -0.98), (0, -0.585, -1.38)], [0.26, 0.155, 0.070], 0.12), 0.10)                                                       # under jaw
    d = smin(d, ell(p, (0, -0.43, -1.60), (0.100, 0.072, 0.068)), 0.025)
    d = smin(d, chain(q, [(0.13, 0.28, -0.60), (0.36, 0.44, -0.49), (0.60, 0.56, -0.30), (0.80, 0.70, -0.02)], [0.05, 0.080, 0.070, 0.03], 0.06), 0.22)                       # brow
    d = cut(d, chain(q, [(0.17, 0.05, -0.92), (0.36, 0.17, -0.78), (0.62, 0.31, -0.58), (0.86, 0.50, -0.28)], [0.016, 0.060, 0.055, 0.010], 0.03), 0.030)                     # eyes
    d = cut(d, chain(q, [(0, -0.555, -1.54), (0.12, -0.55, -1.30), (0.24, -0.48, -0.98), (0.40, -0.30, -0.74)], [0.014, 0.024, 0.024, 0.008], 0.02), 0.022)                   # the smile
    d = cut(d, chain(q, [(0.055, -0.40, -1.68), (0.10, -0.42, -1.62)], [0.020, 0.014], 0.01), 0.010)                                                                        # nostrils
    ear = chain(q, [(0.52, 0.80, 0.10), (0.70, 1.36, 0.12), (0.86, 2.02, 0.20)], [0.34, 0.24, 0.012], 0.08, flat=(1, 1, 1.9))
    ear = cut(ear, chain(q, [(0.56, 0.94, -0.10), (0.72, 1.36, -0.05), (0.83, 1.76, 0.02)], [0.17, 0.135, 0.01]), 0.035)
    d = smin(d, ear, 0.09)
    d = cut(d, ell(p, (0, 0.14, 0.62), (0.84, 0.84, 0.72)), 0.04)
    cr = np.abs(vnoise(p, 1.7, 81) + 0.35 * vnoise(p, 5.0, 82))
    d = d + 0.014 * np.exp(-(cr / 0.010) ** 2) * np.clip((-p.X - 0.25) * 3, 0, 1) * np.clip((p.Y - 0.1) * 2, 0, 1)
    return smax(d, p.Z - 0.46, 0.04) + fbm(p, 2.6, 83, 3) * 0.007


def scalp(p):
    return smin(ell(p, (0, 1.80, 0.20), (0.84, 0.82, 0.70)), cap(p, (0, 1.30, 0.34), (0, 0.55, 0.30), 0.24, 0.24), 0.16)


def fist(p):
    d = rbox(p, (0, 0, 0), (0.13, 0.17, 0.10), 0.07)
    for i in range(4):
        y = 0.115 - 0.076 * i
        d = smin(d, chain(p, [(0.12, y, 0.02), (0.13, y, -0.12), (0.02, y - 0.005, -0.17), (-0.06, y - 0.01, -0.10)], [0.042, 0.042, 0.040, 0.034], 0.015), 0.018)
    d = smin(d, chain(p, [(-0.12, 0.05, 0.02), (-0.14, 0.13, -0.09), (-0.04, 0.17, -0.16)], [0.048, 0.044, 0.036], 0.02), 0.025)
    return smin(d, cap(p, (0, -0.02, 0.05), (0.02, -0.05, 0.46), 0.100, 0.085), 0.06)


def comma(p):
    d = ell(p, (0, 0.10, 0), (0.17, 0.17, 0.105))
    d = smin(d, chain(p, [(0.02, 0.06, 0), (0.13, -0.09, 0), (0.09, -0.24, 0), (-0.03, -0.31, 0)], [0.135, 0.115, 0.075, 0.022], 0.05), 0.05)
    d = cut(d, cap(p, (-0.01, 0.13, -0.3), (-0.01, 0.13, 0.3), 0.038), 0.015)
    return d + fbm(p, 6, 91, 2) * 0.004


def suzu_bell(bm, c, r, seed=0):
    ball(bm, c, r, 20, 12)
    torus(bm, c, r * 1.01, r * 0.10, 'y', 24, 6)
    cyl(bm, (c[0], c[1] + r * 0.9, c[2]), (c[0], c[1] + r * 1.35, c[2]), r * 0.18, seg=8, rings=1)


def build_oracle():
    N.clear()
    random.seed(888)
    rnd = random.Random(888)
    gold, cordr = V2("SacredGold"), V2("CrimsonCord")
    # ---------------------------------------------------------------- mask, crown
    M = [sculpt("kfox", (-1.20, -1.20, -2.00), (1.20, 2.16, 0.66), 0.0170, kfox, m_porcelain("KaguraFace", "kagura_paint.png", (0, 0.25, 3.0, 3.6)), 16500)]
    move(M, KC, s=KS)
    K = []
    bm = bmesh.new()
    band = lambda u: (math.sin(u) * 0.93, 2.16 + 0.05 * math.cos(u), -math.cos(u) * 0.90 + 0.04)
    for y, r in ((0.0, 0.030), (0.105, 0.020)):
        P = [tuple(Vector(band(math.radians(-128 + 256 * i / 60))) + Vector((0, y, 0))) for i in range(61)]
        N.tube(bm, P, [r] * 61, segs=10, tip=False)
    plate(bm, 60, 3, lambda u, v: tuple(Vector(band(math.radians(-126 + 252 * u))) + Vector((0, 0.105 * v, 0))), 0.018)
    for i in range(7):                                                                     # openwork flames standing on the band
        t = (i - 3) / 3
        a = math.radians(64 * t)
        b0 = Vector(band(a)) + Vector((0, 0.10, 0))
        h = 0.62 - 0.30 * abs(t)
        w = 0.15 - 0.03 * abs(t)
        R = Matrix.Rotation(-a, 3, 'Y')
        for q_, k in ((1.0, 0.017), (0.55, 0.012)):
            loopP = []
            for j in range(29):
                s = j / 28 * math.tau
                yy = (0.5 - 0.5 * math.cos(s))
                xx = math.sin(s) * w * q_ * (1 - yy * 0.75) * (1 + 0.35 * math.sin(yy * 5.5))
                loopP.append(tuple(b0 + R @ Vector((xx + 0.03 * math.sin(yy * 6), yy * h * (0.35 + 0.65 * q_), 0))))
            N.tube(bm, loopP[:-1], [k] * 28, segs=7, closed=True)
        ball(bm, tuple(b0 + Vector((0, 0.05, -0.02))), 0.030, 12, 8)
    dz = Vector(band(0)) + Vector((0, 0.36, -0.035))                                        # the sun disc
    for r in (0.165, 0.115):
        torus(bm, tuple(dz), r, 0.014, 'z', 36, 7)
    for j in range(16):
        a = j / 16 * math.tau
        N.tube(bm, [tuple(dz + Vector((math.cos(a) * 0.17, math.sin(a) * 0.17, 0))), tuple(dz + Vector((math.cos(a) * 0.245, math.sin(a) * 0.245, 0)))], [0.013, 0.003], segs=6)
    for s in (-1, 1):                                                                      # hanging chains with leaves
        root = Vector((s * 0.94, 2.10, -0.10))
        ball(bm, tuple(root), 0.075, 20, 12, (0.6, 1, 1))
        for c in range(5):
            L = 0.62 + 0.10 * (c % 2)
            z = -0.10 + 0.05 * (c - 2)
            for j in range(9):
                torus(bm, (s * 0.985, 2.04 - j * L / 9, z), 0.020, 0.006, 'x' if j % 2 else 'z', 10, 5)
            t = 2.02 - L
            plate(bm, 8, 5, lambda u, v: (s * 0.985 + 0.008 * math.sin(u * 4 + c), t - 0.15 * u, z + 0.048 * (v - 0.5) * 2 * math.sin(math.pi * min(1, u * 0.85 + 0.15))), 0.008)
    K.append(mk("crown", bm, gold, limit=15500))
    bm = bmesh.new()
    ball(bm, tuple(dz), 0.098, 24, 14, (1, 1, 0.45))
    K.append(mk("cabochon", bm, m_lacquer("Coral", (0.40, 0.035, 0.022), rough=(0.10, 0.22), chip=0.1)))
    bm = bmesh.new()
    for s in (-1, 1):
        rope(bm, curve([(s * 0.95, 2.08, 0.02), (s * 1.08, 1.50, -0.12), (s * 1.02, 0.70, -0.36), (s * 0.96, 0.02, -0.52)], 44), 0.036, turns=1.4, seg=6)
        c = Vector((s * 0.96, -0.02, -0.52))
        ball(bm, tuple(c), 0.075, 16, 10)
        for j in range(26):
            a = j / 26 * math.tau
            r = 0.030 + 0.022 * (j % 3)
            N.tube(bm, [tuple(c + Vector((r * math.cos(a), -0.04, r * math.sin(a)))), tuple(c + Vector((r * 1.5 * math.cos(a), -0.24, r * 1.5 * math.sin(a)))), tuple(c + Vector((r * 1.6 * math.cos(a), -0.50, r * 1.6 * math.sin(a))))], [0.012, 0.014, 0.007], segs=5)
    K.append(mk("cords", bm, cordr, limit=9000))
    # ---------------------------------------------------------------- hair
    hw = m_hair("KaguraHair", ((0.24, 0.225, 0.22), (0.52, 0.50, 0.485), (0.80, 0.78, 0.75)))
    HAIR = [sculpt("scalp", (-0.98, 0.30, -0.82), (0.98, 2.70, 1.0), 0.032, scalp, hw, 2600)]
    bm = bmesh.new()
    for i in range(330):
        s = 1 if i % 2 else -1
        k = i % 5
        a = rnd.uniform(0.04, 1.0)
        zf = rnd.uniform(-0.80, 1.0)
        root = Vector((s * 0.80 * math.sin(a * 1.5), 2.63 - 0.42 * a * a - 0.05 * zf * zf, 0.06 + zf * 0.66 * (0.45 + 0.55 * a)))
        if k == 0:                                                                         # side locks, cut straight at the chest
            y1, x1, z1 = -0.10 + rnd.uniform(-0.04, 0.04), s * (0.92 + rnd.uniform(-0.06, 0.10)), -0.40 + rnd.uniform(-0.10, 0.08)
            root.z = -0.38 + rnd.uniform(-0.12, 0.10)
            Q = [tuple(root - Vector((s * 0.16, -0.03, 0))), tuple(root), (s * (0.97 + 0.05 * rnd.random()), 1.75, z1 + 0.10), (s * (0.98 + 0.05 * rnd.random()), 0.95, z1 + 0.04), (x1, y1, z1)]
        else:
            L = rnd.uniform(3.4, 5.0)
            bx = rnd.uniform(0.10, 1.0)
            z1 = 0.62 + rnd.uniform(-0.12, 0.30) - 0.30 * bx
            Q = [tuple(root - Vector((s * 0.16, -0.03, 0))), tuple(root), (s * (0.40 + 0.55 * bx), 1.55, z1 + 0.06), (s * (0.30 + 0.72 * bx) + 0.05 * math.sin(i), 0.25, z1 + 0.12), (s * (0.20 + 0.85 * bx) + 0.12 * math.sin(i * 1.7), 2.0 - L * 0.75, z1 + 0.16), (s * (0.10 + 0.80 * bx) + 0.20 * math.sin(i * 0.9), 2.2 - L, z1 + 0.10 + 0.15 * math.cos(i))]
        n = 17
        P = curve(Q, n)
        r0 = rnd.uniform(0.045, 0.080)
        N.tube(bm, P, [r0 * (0.8 + 0.3 * math.sin(math.pi * j / 16)) * ((1 - (j / 16) ** 5 * 0.45) if k == 0 else (1 - (j / 16) ** 4 * 0.88)) for j in range(n)], segs=5, tip=True, seed=i, flat=0.5)
    HAIR.append(mk("hair", bm, hw, limit=18500))
    bm = bmesh.new()
    for s in (-1, 1):
        lathe_ = bmesh.new()
        lathe_.free()
        for y in (0.42, 0.50, 0.58):
            torus(bm, (s * 0.98, y, -0.36), 0.135, 0.030, 'y', 24, 7)
    HAIR.append(mk("ties", bm, cordr))
    bm = bmesh.new()                                                                        # white paper sleeve on the back hair
    lathe(bm, [(0.40, -1.15), (0.44, -1.13), (0.47, -0.70), (0.44, -0.30), (0.40, -0.28)], 48, lambda a, r, y: r * (1 + 0.03 * math.sin(a * 7)))
    HAIR.append(move([mk("paper", bm, m_paper("HairPaper", burn=0.0))], (0, -0.05, 0.80))[0])
    bm = bmesh.new()
    for y in (-0.36, -0.80, -1.16):
        torus(bm, (0, y - 0.02, 0.80), 0.465, 0.030, 'y', 44, 7)
    HAIR.append(mk("ties2", bm, cordr))
    # ---------------------------------------------------------------- the eight-lobed mirror (own part, spins round its axis through the origin)
    br = m_bronze_ink("Yata", "yata_ink.png", ((0, 0, 3.6, 3.6),))
    lobe = lambda a, r, z: r * (1 + 0.055 * abs(math.cos(4 * a)) ** 0.6 * min(1, max(0, (r - 1.15) / 0.4)))
    bm = bmesh.new()
    disc(bm, [(0.02, 0.055), (1.30, 0.055), (1.60, 0.04), (1.66, 0.0), (1.64, -0.055), (1.58, -0.075), (1.52, -0.055), (1.50, -0.030), (1.20, -0.026), (1.16, -0.060), (1.10, -0.060), (1.06, -0.026), (0.76, -0.030), (0.72, -0.070), (0.64, -0.075), (0.60, -0.035), (0.02, -0.035)], 160, lobe)
    MI = [mk("disc", bm, br, limit=15500)]
    bm = bmesh.new()
    disc(bm, [(0.02, -0.090), (0.30, -0.080), (0.50, -0.058), (0.58, -0.036), (0.56, -0.02), (0.02, -0.02)], 72)
    MI.append(mk("glass", bm, V2("MirrorBronze")))
    bm = bmesh.new()
    for j in range(8):
        a = (j + 0.5) / 8 * math.tau
        ball(bm, (math.cos(a) * 1.35, math.sin(a) * 1.35, -0.045), 0.070, 18, 10, (1, 1, 0.7))
        a = j / 8 * math.tau
        torus(bm, (math.cos(a) * 1.79, math.sin(a) * 1.79, -0.01), 0.050, 0.014, 'z', 18, 6)
        suzu_bell(bm, (math.cos(a) * 1.90, math.sin(a) * 1.90, -0.01), 0.072)
    MI.append(mk("bosses", bm, gold))
    # ---------------------------------------------------------------- robes
    white = m_cloth("Kosode", (0.66, 0.63, 0.58), stain=(0.30, 0.24, 0.17), weave=58)
    chi = m_cloth("Chihaya", (0.70, 0.67, 0.61), "chihaya_ink.png", (0, -1.1, 4.4, 3.6), ink=(0.10, 0.22, 0.13), red=(0.40, 0.035, 0.025), stain=(0.32, 0.26, 0.18), weave=52)
    scar = m_cloth("Hakama", (0.360, 0.030, 0.022), stain=(0.12, 0.020, 0.018), weave=44)
    gb = m_cloth("Obi", (0.46, 0.31, 0.10), stain=(0.20, 0.10, 0.05), weave=80)
    bm = bmesh.new()

    def torso(u, v):
        a = v * math.tau
        y = 0.62 - 1.45 * u
        rx = np.interp(u, [0, 0.10, 0.22, 0.55, 1], [0.30, 0.44, 0.84, 0.70, 0.62])
        rz = np.interp(u, [0, 0.10, 0.22, 0.55, 1], [0.28, 0.36, 0.44, 0.42, 0.42])
        k = 1 + 0.018 * math.sin(a * 11 + u * 7) * u + 0.012 * nz(a * 3, u * 6, 2)
        return (math.sin(a) * rx * k, y, -math.cos(a) * rz * k)
    drape(bm, 40, 72, torso, None, 0.03, closed=True)
    RB = [mk("kosode", bm, white, limit=5200)]
    for kk, (mt, off, w) in enumerate(((white, 0.0, 0.10), (scar, 0.035, 0.085), (white, 0.070, 0.13))):   # crossed collars
        bm = bmesh.new()
        for s in ((1, -1) if kk % 2 else (-1, 1)):
            C_ = curve([(s * 0.10, 0.66 - off * 0.4, 0.34), (s * 0.40, 0.58 - off * 0.6, 0.06), (s * (0.40 - off * 0.2), 0.36 - off, -0.36), (s * 0.12, 0.02 - off, -0.50), (-s * 0.26, -0.44, -0.47)], 40)
            plate(bm, 40, 5, lambda u, v: tuple(Vector(C_[int(round(u * 39))]) + Vector((s * w * (v - 0.2) * (1 if u > 0.3 else 0.5), 0.05 * (v - 0.5), -0.045 - 0.018 * kk - 0.03 * math.sin(v * math.pi)))), 0.03)
        RB.append(mk("collar", bm, mt))

    def skirt(u, v):
        a = v * math.tau
        y = -0.66 - 3.05 * u
        rx = 0.62 + 0.60 * u ** 0.85
        rz = 0.42 + 0.56 * u ** 0.85
        ph = a * 15
        tri = 2 * abs((ph / math.tau) % 1 - 0.5) * 2 - 1
        k = 1 + (0.02 + 0.075 * u) * tri + 0.05 * u * math.sin(a * 2 + 0.6)
        return (math.sin(a) * rx * k, y + 0.05 * u * math.sin(a * 3), -math.cos(a) * rz * k + 0.16 * u * u)
    bm = bmesh.new()
    drape(bm, 46, 180, skirt, lambda u, v: u > 0.955 + 0.05 * nz(v * 30, 2, 2), 0.028, closed=True)
    RB.append(mk("hakama", bm, scar, limit=15000))
    bm = bmesh.new()
    for y, r in ((-0.60, 0.085), (-0.70, 0.085), (-0.80, 0.085)):
        N.tube(bm, [(math.sin(a) * 0.66, y, -math.cos(a) * 0.46) for a in [j / 60 * math.tau for j in range(60)]], [r] * 60, segs=8, closed=True, flat=0.45)
    RB.append(mk("obi", bm, gb))
    bm = bmesh.new()                                                                       # big flat bow of the hakama
    for s in (-1, 1):
        plate(bm, 24, 8, lambda u, v: (s * (0.04 + 0.44 * math.sin(u * math.pi) ** 0.7), -0.70 + 0.12 * math.cos(u * math.pi) + 0.10 * (v - 0.5) - 0.05 * u, -0.56 - 0.07 * math.sin(u * math.pi * 2)), 0.028)
        plate(bm, 30, 8, lambda u, v: (s * (0.05 + 0.12 * u) + 0.13 * (v - 0.5) + 0.02 * math.sin(u * 9), -0.74 - 1.45 * u, -0.57 - 0.20 * u ** 0.8 - 0.03 * math.sin(u * 7 + s)), 0.026)
    RB.append(mk("bow", bm, scar))
    OPN = 24

    def coat(u, v):
        a = math.radians(OPN + v * (360 - 2 * OPN))
        sh = max(0.0, 1 - u / 0.13)
        rx = 1.02 * (1 - 0.52 * sh ** 1.6) + 0.22 * max(0, u - 0.2)
        rz = 0.60 * (1 - 0.40 * sh ** 1.6) + 0.24 * max(0, u - 0.2)
        fold = math.sin(a * 7 + 1.1 * math.sin(a * 2)) * 0.6 + math.sin(a * 13 + 1) * 0.3
        k = 1 + (0.008 + 0.055 * u) * fold
        return (math.sin(a) * rx * k, 0.52 - 2.35 * u, -math.cos(a) * rz * k + 0.05 * u)
    bm = bmesh.new()
    drape(bm, 52, 110, coat, None, 0.024)
    CH = [mk("chihaya", bm, chi, limit=11000)]
    for s in (-1, 1):                                                                      # wide hanging sleeves
        P = curve([(s * 0.78, 0.26, 0.02), (s * 1.18, 0.10, 0.0), (s * 1.52, -0.16, -0.22), (s * 1.74, -0.40, -0.58)], 30)
        rows = []
        for i, c in enumerate(P):
            t = i / 29
            tp = (Vector(P[min(i + 1, 29)]) - Vector(P[max(i - 1, 0)])).normalized()
            side = Vector((0, 1, 0)).cross(tp).normalized()
            hgt = 0.34 + 1.75 * min(1, max(0, (t - 0.10) / 0.55)) ** 0.8
            wd = 0.30 - 0.12 * t
            r_ = []
            for j in range(44):
                a = j / 44 * math.tau
                y = 0.5 + 0.5 * math.cos(a)                                                 # 1 top .. 0 bottom
                off = math.sin(a) * wd * (0.35 + 0.65 * y ** 0.5) * (1 - 0.15 * t)
                off += (1 - y) * 0.055 * math.sin(t * 13 + (1 - y) * 3 + s)
                r_.append(tuple(Vector(c) + side * off + Vector((0, 0.17 - (1 - y) * hgt, 0)) + tp * 0.06 * (1 - y) * math.sin(t * 6)))
            rows.append(r_)
        inner = [[tuple(Vector(p_) * 0.97 + Vector(P[i]) * 0.03) for p_ in rows[i]] for i in range(29, 12, -1)]
        bm = bmesh.new()
        loft(bm, rows + inner)
        CH.append(mk("sleeve", bm, chi, limit=6000))
        bm = bmesh.new()                                                                   # red cord laced through the cuff
        low = rows[28]
        for j in range(5, 40, 4):
            p0, p1 = Vector(low[j]), Vector(low[(j + 2) % 44])
            N.tube(bm, [tuple(p0), tuple((p0 + p1) / 2 + Vector((0, 0, -0.05))), tuple(p1)], [0.022] * 3, segs=6, tip=False)
        CH.append(mk("lace", bm, cordr))
    bm = bmesh.new()                                                                       # chest cord and tassels
    rope(bm, curve([(-0.42, -0.02, -0.60), (-0.16, -0.14, -0.70), (0.16, -0.14, -0.70), (0.42, -0.02, -0.60)], 24), 0.036, turns=1.4, seg=6)
    for s in (-1, 1):
        rope(bm, curve([(s * 0.03, -0.14, -0.72), (s * 0.24, -0.02, -0.74), (s * 0.30, -0.22, -0.74), (s * 0.05, -0.18, -0.73)], 26), 0.030, turns=1.4, seg=6)
        rope(bm, curve([(s * 0.04, -0.17, -0.73), (s * 0.12, -0.52, -0.76), (s * 0.15, -0.88, -0.80)], 24), 0.030, turns=1.4, seg=6)
        c = Vector((s * 0.15, -0.90, -0.80))
        ball(bm, tuple(c), 0.060, 14, 8)
        for j in range(18):
            a = j / 18 * math.tau
            N.tube(bm, [tuple(c + Vector((0.035 * math.cos(a), -0.03, 0.035 * math.sin(a)))), tuple(c + Vector((0.055 * math.cos(a), -0.38, 0.055 * math.sin(a))))], [0.012, 0.007], segs=5)
    CH.append(mk("chestcord", bm, cordr, limit=6000))
    doll = m_bone("Doll", ((0.40, 0.34, 0.27), (0.62, 0.56, 0.47), (0.76, 0.71, 0.62)), 0.5)
    h1 = sculpt("fistR", (-0.28, -0.32, -0.30), (0.28, 0.32, 0.60), 0.0105, fist, doll, 3600)
    h2 = h1.copy()
    h2.data = h1.data.copy()
    bpy.context.scene.collection.objects.link(h2)
    move([h1], (1.79, -0.50, -0.80), (-14, 10, -8), 1.0)
    move([h2], (-1.78, -0.50, -0.78), (24, -16, 16), 1.0)
    CH += [h1, h2]
    # ---------------------------------------------------------------- bell wand (own part: grip at the origin, pointing up)
    bm = bmesh.new()
    lathe(bm, [(0.02, -0.42), (0.050, -0.42), (0.058, -0.38), (0.046, -0.30), (0.046, 0.40), (0.060, 0.44), (0.050, 0.50), (0.030, 0.56), (0.022, 1.28), (0.02, 1.30)], 26)
    Z = [mk("handle", bm, m_lacquer("WandRed", (0.33, 0.022, 0.016)))]
    bm = bmesh.new()
    for y, n_, R_ in ((0.62, 8, 0.27), (0.86, 5, 0.20), (1.08, 3, 0.13)):
        torus(bm, (0, y, 0), R_, 0.012, 'y', 40, 6)
        for j in range(n_):
            a = (j + 0.5 * (n_ % 2)) / n_ * math.tau
            c = (math.cos(a) * R_, y - 0.085, math.sin(a) * R_)
            N.tube(bm, [(0, y + 0.02, 0), (c[0] * 0.6, y + 0.03, c[2] * 0.6), (c[0], y, c[2])], [0.010] * 3, segs=6, tip=False)
            suzu_bell(bm, c, 0.068, j)
    ball(bm, (0, 1.32, 0), 0.060, 18, 12, (1, 1.3, 1))
    lathe(bm, [(0.02, 0.44), (0.085, 0.45), (0.095, 0.475), (0.085, 0.50), (0.02, 0.51)], 30)
    Z.append(mk("bells", bm, gold, limit=9500))
    for i, c in enumerate(((0.10, 0.24, 0.12), (0.52, 0.36, 0.09), (0.40, 0.035, 0.025), (0.66, 0.63, 0.57), (0.17, 0.06, 0.20))):   # five ribbons
        bm = bmesh.new()
        a0 = math.radians(150 + 30 * i)
        plate(bm, 40, 6, lambda u, v: (math.cos(a0) * (0.05 + 0.34 * u ** 0.8) + 0.10 * (v - 0.5) * math.sin(a0) + 0.05 * math.sin(u * 7 + i), -0.36 - 1.75 * u + 0.06 * math.sin(u * 9 + i), math.sin(a0) * (0.05 + 0.34 * u ** 0.8) - 0.10 * (v - 0.5) * math.cos(a0) + 0.06 * math.cos(u * 6 + i * 2)), 0.014)
        Z.append(mk("ribbon", bm, m_cloth("Rib%d" % i, c, weave=90)))
    # ---------------------------------------------------------------- jade comma bead (own part, floats round her)
    G = [sculpt("maga", (-0.30, -0.42, -0.20), (0.36, 0.36, 0.20), 0.0085, comma, m_jade("Jade"), 4200)]
    bm = bmesh.new()
    torus(bm, (-0.01, 0.20, 0), 0.085, 0.017, 'x', 26, 6)
    rope(bm, curve([(-0.01, 0.28, 0), (0.03, 0.46, 0.02), (-0.02, 0.62, 0)], 18), 0.020, turns=1.4, seg=6)
    for s in (-1, 1):
        torus(bm, (-0.02 + s * 0.06, 0.64, 0), 0.055, 0.014, 'z', 20, 6)
    c = Vector((-0.02, -0.36, 0))
    ball(bm, tuple(c), 0.040, 12, 8)
    for j in range(14):
        a = j / 14 * math.tau
        N.tube(bm, [tuple(c + Vector((0.02 * math.cos(a), -0.02, 0.02 * math.sin(a)))), tuple(c + Vector((0.036 * math.cos(a), -0.30, 0.036 * math.sin(a))))], [0.010, 0.006], segs=5)
    G.append(mk("magacord", bm, cordr))
    return finish("DK_Oracle", {"a": {"Mask": M, "Crown": K}, "b": {"Hair": HAIR}, "c": {"Mirror": MI, "Suzu": Z, "Magatama": G}, "d": {"Robe": RB}, "e": {"Chihaya": CH}},
                  pose={"Mirror": ((0, 1.66, 0.72), (0, 0, 0)), "Suzu": ((1.80, -0.50, -0.86), (-18, 0, -10)), "Magatama": ((-2.0, 1.9, -0.6), (0, 0, 12))}, cam_dir=(0.28, 1.0, 0.10), res=1100)


if __name__ == "__main__":
    main({"DK_Signal": build_signal, "DK_Oracle": build_oracle})
