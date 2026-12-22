# spell_old20.py - the 20 older spells rebuilt to the level of the ??? ones (Dec 22 2026)
#   blender -b --factory-startup --python spell_old20.py -- ALL | SK_Kiri SK_Suikyo ...
# Same names, sizes and pivots as the old models, so SpellService / SpellClient keep working. No emissive materials.
import os, sys
WK = os.path.dirname(os.path.abspath(__file__))
if WK not in sys.path:
    sys.path.insert(0, WK)
from spell_unknown import *
from spell_yokai import sub, _new_mat, _nrm, tuft


# =================================================================== materials
def m_scales(name, c=((0.012, 0.075, 0.085), (0.040, 0.20, 0.21), (0.15, 0.40, 0.36)), belly=(0.46, 0.47, 0.38), rough=(0.20, 0.46), k=5.2, n=9.0, metal=0.0):
    """dragon hide; needs the vertex attribute "body" = (arc length, angle from the back 0..pi, 0)"""
    mat, g, b = _new_mat(name)
    if not g:
        return mat
    at = g.N.new("ShaderNodeAttribute")
    at.attribute_name = "body"
    s = g.N.new("ShaderNodeSeparateXYZ")
    g.link(at.outputs["Vector"], s.inputs[0])
    u, a = g.math('MULTIPLY', s.outputs["X"], k), g.math('MULTIPLY', s.outputs["Y"], n / math.pi)
    com = g.N.new("ShaderNodeCombineXYZ")
    g.link(g.math('MULTIPLY', g.math('ADD', u, a), 0.7071), com.inputs[0])
    g.link(g.math('MULTIPLY', g.math('SUBTRACT', u, a), 0.7071), com.inputs[1])
    edge = g.mr(g.voronoi(1.0, 'DISTANCE_TO_EDGE', vec=com.outputs[0], rand=0.10), 0.0, 0.16)
    cell = g.bw(g.voronoi(1.0, 'F1', vec=com.outputs[0], rand=0.10, out="Color"))
    dome = g.voronoi(1.0, 'F1', vec=com.outputs[0], rand=0.10)
    n1 = g.noise(1.2, 7, 0.62, 0.5)
    col = g.ramp(g.math('ADD', g.math('MULTIPLY', n1, 0.6), g.math('MULTIPLY', cell, 0.4)), [(0.25, c[0]), (0.52, c[1]), (0.82, c[2])])
    col = g.mix(g.mr(dome, 0.30, 0.05, 0.0, 0.35), col, tuple(min(1, x * 1.7) for x in c[2]))
    col = g.mix(g.math('MULTIPLY', g.math('SUBTRACT', 1.0, edge), 0.88), col, tuple(x * 0.35 for x in c[0]))
    # belly plates
    bm_ = g.mr(s.outputs["Y"], 2.25, 2.40)
    band = g.math('PINGPONG', g.math('MULTIPLY', s.outputs["X"], 2.6), 1.0)
    bc = g.mix(g.mr(band, 0.10, 0.0), g.mix(g.noise(4, 7, 0.65), tuple(x * 0.55 for x in belly), belly), tuple(x * 0.2 for x in belly))
    col = g.mix(bm_, col, bc)
    col = g.mix(g.math('MULTIPLY', g.crevice(0.4), 0.7), col, tuple(x * 0.3 for x in c[0]))
    h = g.fmix(bm_, g.math('SUBTRACT', g.math('MULTIPLY', edge, 1.0), g.math('MULTIPLY', dome, 0.5)), g.mr(band, 0.0, 0.2))
    MV._finish(g, b, col, g.fmix(edge, 0.75, g.mr(n1, 0.2, 0.8, rough[0], rough[1])), metal, h, 0.8, 0.045)
    return mat


def m_ice(name):
    mat, g, b = _new_mat(name)
    if not g:
        return mat
    deep = g.noise(0.9, 6, 0.6, 0.8)
    veil = g.noise(3.2, 8, 0.7, 1.6, vec=g.mapping(scale=(1, 1, 0.35)))
    crack = g.math('MULTIPLY', g.mr(g.math('ABSOLUTE', g.math('SUBTRACT', g.noise(1.1, 7, 0.62, 2.2, vec=g.mapping(scale=(1.3, 1.3, 0.55))), 0.5)), 0.012, 0.0), g.mr(g.noise(0.8, 3, 0.5), 0.42, 0.58))
    bub = g.mr(g.voronoi(16, 'F1'), 0.16, 0.07)
    col = g.ramp(deep, [(0.25, (0.055, 0.17, 0.24)), (0.52, (0.16, 0.37, 0.46)), (0.80, (0.42, 0.64, 0.70))])
    col = g.mix(g.math('MULTIPLY', g.mr(veil, 0.52, 0.72), 0.75), col, (0.72, 0.84, 0.87))
    col = g.mix(g.math('MULTIPLY', crack, 0.8), col, (0.86, 0.94, 0.96))
    col = g.mix(g.math('MULTIPLY', bub, 0.5), col, (0.75, 0.87, 0.90))
    frost = g.math('MAXIMUM', g.math('MULTIPLY', g.edges(0.51, 0.57), 0.9), g.math('MULTIPLY', g.crevice(0.4), 0.7))
    col = g.mix(frost, col, (0.80, 0.88, 0.90))
    MV._finish(g, b, col, g.fmix(frost, g.mr(veil, 0.3, 0.8, 0.07, 0.24), 0.72), 0.0, g.math('ADD', g.math('MULTIPLY', veil, 0.5), g.math('SUBTRACT', g.math('MULTIPLY', frost, 0.4), g.math('MULTIPLY', crack, 0.5))), 0.4, 0.03)
    return mat


def m_mossy(name, base=((0.075, 0.073, 0.070), (0.17, 0.165, 0.155), (0.32, 0.31, 0.285)), moss=0.55, sc=1.0, strata=0.0):
    """weathered stone with moss and lichen where rain sits"""
    mat, g, b = _new_mat(name)
    if not g:
        return mat
    n1 = g.noise(1.5 * sc, 10, 0.66, 0.6)
    fine = g.noise(22 * sc, 7, 0.72)
    sp = g.bw(g.voronoi(62 * sc, 'F1', out="Color"))
    t = g.math('ADD', g.math('MULTIPLY', n1, 0.75), g.math('MULTIPLY', fine, 0.25))
    if strata:
        t = g.math('ADD', g.math('MULTIPLY', t, 1 - strata), g.math('MULTIPLY', g.wave(1.6 * sc, dist=5, detail=7, direction='Z'), strata))
    col = g.ramp(t, [(0.25, base[0]), (0.52, base[1]), (0.82, base[2])])
    col = g.mix(g.mr(sp, 0.82, 0.90, 0, 0.16), col, tuple(min(1, x * 1.35) for x in base[2]))
    cr = g.math('MULTIPLY', g.mr(g.voronoi(1.7 * sc, 'DISTANCE_TO_EDGE'), 0.014, 0.0), g.mr(g.noise(1.1, 4, 0.5), 0.45, 0.58))
    col = g.mix(g.math('MULTIPLY', cr, 0.9), col, (0.02, 0.018, 0.016))
    cv = g.crevice(0.55)
    col = g.mix(g.math('MULTIPLY', cv, 0.85), col, (0.035, 0.030, 0.024))
    lich = g.math('MULTIPLY', g.mr(g.noise(3.4 * sc, 8, 0.72, 0.6), 0.60, 0.66), 0.55)
    col = g.mix(lich, col, (0.36, 0.38, 0.28))
    up = g.mr(_nrm(g, "Z"), 0.05, 0.75)
    ms = g.math('MULTIPLY', g.mr(g.math('ADD', g.noise(1.9 * sc, 9, 0.7, 0.5), g.math('ADD', g.math('MULTIPLY', up, 0.22), g.math('MULTIPLY', cv, 0.16))), 0.80 - moss * 0.35, 0.90 - moss * 0.35), 1.0)
    mc = g.ramp(g.noise(24, 8, 0.75), [(0.2, (0.020, 0.036, 0.010)), (0.5, (0.060, 0.095, 0.022)), (0.85, (0.17, 0.20, 0.050))])
    if moss:
        col = g.mix(ms, col, mc)
    col = g.mix(g.math('MULTIPLY', g.edges(0.53, 0.61), 0.35), col, base[2])
    h = g.math('ADD', g.math('MULTIPLY', n1, 0.5), g.math('SUBTRACT', g.math('MULTIPLY', fine, 0.25), g.math('MULTIPLY', cr, 0.8)))
    if moss:
        h = g.math('ADD', h, g.math('MULTIPLY', ms, g.math('MULTIPLY', g.noise(34, 6, 0.75), 0.6)))
    MV._finish(g, b, col, g.mr(fine, 0, 1, 0.74, 0.97), 0.0, h, 0.7, 0.045)
    return mat


def m_bark(name, c=((0.030, 0.020, 0.014), (0.105, 0.070, 0.046), (0.24, 0.17, 0.115)), moss=0.4, sc=1.0):
    mat, g, b = _new_mat(name)
    if not g:
        return mat
    fur = g.voronoi(2.2 * sc, 'DISTANCE_TO_EDGE', vec=g.mapping(scale=(2.4, 2.4, 0.5)))
    fib = g.noise(5 * sc, 9, 0.7, 0.7, vec=g.mapping(scale=(4, 4, 0.55)))
    pl = g.mr(fur, 0.0, 0.10)
    col = g.ramp(fib, [(0.25, c[0]), (0.52, c[1]), (0.82, c[2])])
    col = g.mix(g.math('MULTIPLY', g.math('SUBTRACT', 1.0, pl), 0.85), col, tuple(x * 0.4 for x in c[0]))
    col = g.mix(g.math('MULTIPLY', g.edges(0.52, 0.6), 0.45), col, (0.36, 0.28, 0.20))
    col = g.mix(g.math('MULTIPLY', g.crevice(0.5), 0.85), col, (0.012, 0.009, 0.007))
    if moss:
        up = g.mr(_nrm(g, "Z"), -0.1, 0.8)
        ms = g.mr(g.math('ADD', g.noise(1.7, 9, 0.7, 0.5), g.math('MULTIPLY', up, 0.24)), 0.80 - moss * 0.3, 0.88 - moss * 0.3)
        col = g.mix(ms, col, g.ramp(g.noise(24, 8, 0.75), [(0.2, (0.022, 0.040, 0.010)), (0.5, (0.065, 0.105, 0.022)), (0.85, (0.19, 0.22, 0.055))]))
    MV._finish(g, b, col, g.mr(fib, 0.2, 0.8, 0.78, 0.96), 0.0, g.math('ADD', g.math('MULTIPLY', pl, 0.8), g.math('MULTIPLY', fib, 0.5)), 0.85, 0.05)
    return mat


def m_flame_bronze(name):
    """blackened bronze that has sat in fire: heat colours on the rims, soot in the folds"""
    mat, g, b = _new_mat(name)
    if not g:
        return mat
    n1 = g.noise(1.6, 9, 0.65, 0.6)
    fine = g.noise(20, 6, 0.65)
    col = g.ramp(n1, [(0.25, (0.075, 0.050, 0.034)), (0.5, (0.20, 0.115, 0.060)), (0.8, (0.40, 0.235, 0.105))])
    heat = g.mr(g.noise(0.9, 6, 0.6, 0.9), 0.48, 0.66)
    col = g.mix(g.math('MULTIPLY', heat, 0.65), col, g.ramp(g.noise(1.4, 5, 0.6), [(0.3, (0.30, 0.055, 0.030)), (0.55, (0.24, 0.085, 0.16)), (0.8, (0.10, 0.13, 0.25))]))
    soot = g.math('MAXIMUM', g.math('MULTIPLY', g.crevice(0.6), 0.95), g.math('MULTIPLY', g.mr(g.noise(1.3, 8, 0.7, 0.7), 0.58, 0.70), 0.8))
    col = g.mix(soot, col, (0.018, 0.015, 0.014))
    ed = g.math('MULTIPLY', g.edges(0.52, 0.585), g.math('SUBTRACT', 1.0, g.math('MULTIPLY', soot, 0.6)))
    col = g.mix(ed, col, (0.72, 0.44, 0.17))
    MV._finish(g, b, col, g.fmix(ed, g.fmix(soot, g.mr(fine, 0, 1, 0.32, 0.5), 0.9), 0.24), g.fmix(ed, g.fmix(soot, 0.75, 0.1), 0.9), g.math('ADD', g.math('MULTIPLY', n1, 0.4), g.math('MULTIPLY', fine, 0.15)), 0.45, 0.025)
    return mat


def m_porcelain(name, png, rect):
    """old lacquered mask: gofun white with painted red, hairline cracks, dirt in the folds"""
    mat, g, b = _new_mat(name)
    if not g:
        return mat
    n1 = g.noise(2.2, 8, 0.64, 0.4)
    col = g.ramp(n1, [(0.25, (0.52, 0.47, 0.39)), (0.55, (0.72, 0.68, 0.59)), (0.85, (0.82, 0.79, 0.71))])
    k, r_, au = mask_img(g, png, *rect)
    fr = g.mr(_nrm(g, "Y"), 0.05, 0.30)   # blender +Y = the front
    wear = g.mr(g.noise(6, 8, 0.72), 0.34, 0.48)
    col = g.mix(g.math('MULTIPLY', g.math('MULTIPLY', r_, fr), wear), col, (0.44, 0.030, 0.020))
    col = g.mix(g.math('MULTIPLY', g.math('MULTIPLY', k, fr), wear), col, (0.018, 0.014, 0.014))
    gd = g.math('MULTIPLY', g.math('MULTIPLY', au, fr), wear)
    col = g.mix(gd, col, (0.72, 0.50, 0.18))
    cr = g.math('MULTIPLY', g.mr(g.voronoi(2.6, 'DISTANCE_TO_EDGE'), 0.007, 0.0), g.mr(g.noise(1.0, 4, 0.5), 0.46, 0.56))
    chip = g.math('MULTIPLY', g.edges(0.54, 0.60), g.mr(g.noise(5, 7, 0.7), 0.52, 0.58))
    col = g.mix(cr, col, (0.06, 0.04, 0.03))
    col = g.mix(chip, col, (0.24, 0.16, 0.09))
    d = g.math('MULTIPLY', g.crevice(0.5), 0.75)
    col = g.mix(d, col, (0.10, 0.065, 0.045))
    MV._finish(g, b, col, g.fmix(d, g.mr(n1, 0, 1, 0.24, 0.42), 0.85), g.math('MULTIPLY', gd, 0.6), g.math('SUBTRACT', g.math('MULTIPLY', n1, 0.2), g.math('ADD', cr, chip)), 0.4, 0.02)
    return mat


def body_attr(bm, vs, arc, ang):
    pass


def snake(bm, P, R, seg=44, squash=1.0, up0=(0, 1, 0), relief=0.0, tail=True):
    """a tube that remembers (arc length, angle from the back) for m_scales; angle is mirrored so there is no seam"""
    lay = bm.verts.layers.float_vector.get("body") or bm.verts.layers.float_vector.new("body")
    V = [Vector(p) for p in P]
    n = len(V)
    up = Vector(up0).normalized()
    arc, rows = 0.0, []
    for i in range(n):
        t = (V[min(i + 1, n - 1)] - V[max(i - 1, 0)]).normalized()
        up = (up - t * up.dot(t)).normalized()
        sd = t.cross(up)
        if i:
            arc += (V[i] - V[i - 1]).length
        row = []
        for j in range(seg):
            a = j / seg * math.tau
            am = min(a, math.tau - a)
            r = R[i] * (1 + relief * math.sin(arc * 9.0) * (1 if am > 2.3 else 0.35))
            q = V[i] + up * math.cos(a) * r * squash + sd * math.sin(a) * r
            v = bm.verts.new(r2b(*q))
            v[lay] = Vector((arc, am, 0))
            row.append(v)
        rows.append(row)
    for i in range(n - 1):
        for j in range(seg):
            k = (j + 1) % seg
            bm.faces.new((rows[i][j], rows[i][k], rows[i + 1][k], rows[i + 1][j]))
    for r in (rows[0], rows[-1]):
        c = bm.verts.new(sum((v.co for v in r), Vector()) / seg)
        c[lay] = r[0][lay]
        for j in range(seg):
            bm.faces.new((r[j], r[(j + 1) % seg], c))
    return arc


def attr_from_curve(o, P):
    """body attribute for a sculpted mesh, from the nearest point of a spine curve"""
    V = np.array(P, np.float32)
    A = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(V, axis=0), axis=1))])
    me = o.data
    co = np.empty(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    q = np.stack([co[:, 0], co[:, 2], -co[:, 1]], -1)
    d = ((q[:, None, :] - V[None]) ** 2).sum(-1)
    i = d.argmin(1)
    off = q - V[i]
    ang = np.abs(np.arctan2(np.sqrt(off[:, 0] ** 2 + off[:, 2] ** 2 * 0.15), off[:, 1]))
    at = me.attributes.new("body", 'FLOAT_VECTOR', 'POINT')
    at.data.foreach_set("vector", np.stack([A[i], ang, ang * 0], -1).astype(np.float32).ravel())


def slab(bm, c, w, h, d, rot, seed, bev=0.06):
    """broken street slab: a rough polygon plate"""
    rnd = random.Random(seed)
    n = rnd.randint(5, 7)
    R = Euler([math.radians(a) for a in rot], 'XYZ').to_matrix()
    t = bmesh.new()
    top, bot = [], []
    for i in range(n):
        a = i / n * math.tau + rnd.uniform(-0.25, 0.25)
        k = rnd.uniform(0.78, 1.08)
        top.append(t.verts.new((w * k * math.cos(a), h / 2, d * k * math.sin(a))))
        bot.append(t.verts.new((w * k * 0.93 * math.cos(a), -h / 2, d * k * 0.93 * math.sin(a))))
    t.faces.new(top)
    t.faces.new(bot[::-1])
    for i in range(n):
        t.faces.new((top[i], bot[i], bot[(i + 1) % n], top[(i + 1) % n]))
    bmesh.ops.recalc_face_normals(t, faces=t.faces)
    bmesh.ops.triangulate(t, faces=[f for f in t.faces if len(f.verts) > 4])
    bmesh.ops.subdivide_edges(t, edges=t.edges, cuts=3, use_grid_fill=True)
    for v in t.verts:
        q = v.co * 2.3 + Vector((seed, 0, 0))
        v.co += Vector((mnoise.noise(q), mnoise.noise(q + Vector((9, 0, 0))), mnoise.noise(q + Vector((0, 9, 0))))) * min(h, 0.5) * 0.28
    C = Vector(c)
    vm = {v: bm.verts.new(r2b(*(R @ v.co + C))) for v in t.verts}
    for f in t.faces:
        bm.faces.new([vm[v] for v in f.verts])
    t.free()


def ofuda(bm, c, w, h, rot=(0, 0, 0), curl=0.25, seed=0, thick=0.02):
    """a paper strip hanging from c"""
    R = Euler([math.radians(a) for a in rot], 'XYZ').to_matrix()
    C = Vector(c)

    def f(u, v):
        x = (v - 0.5) * w
        q = Vector((x, -u * h, -0.02 - curl * h * 0.25 * u * u * math.sin(2.2 * u + seed) + 0.03 * w * math.cos((v - 0.5) * 4 + seed)))
        q = R @ q + C
        return (q.x, q.y, q.z)
    plate(bm, 20, 9, f, thick)


def chain_links(bm, P, r, L, seg=9, n=18):
    """interlocked oval links along the polyline P (evenly spaced)"""
    V = [Vector(p) for p in P]
    acc, pos = [0.0], 0.0
    for a, b in zip(V, V[1:]):
        acc.append(acc[-1] + (b - a).length)
    tot, i, k, out = acc[-1], 0, 0, []
    while pos <= tot:
        while i < len(V) - 2 and acc[i + 1] < pos:
            i += 1
        t = (pos - acc[i]) / max(1e-6, acc[i + 1] - acc[i])
        c, d = V[i].lerp(V[i + 1], t), (V[i + 1] - V[i]).normalized()
        up = Vector((0, 1, 0)) if abs(d.y) < 0.9 else Vector((1, 0, 0))
        s = d.cross(up).normalized()
        w = d.cross(s)
        e = s if k % 2 else w
        pts = []
        for j in range(n):
            a = j / n * math.tau
            pts.append(tuple(c + d * math.cos(a) * L * 0.62 + e * math.sin(a) * L * 0.40))
        N.tube(bm, pts, [r] * n, segs=seg, closed=True, amp=r * 0.06, seed=k)
        pos += L * 0.86
        k += 1
    return k


def lathe(bm, prof, seg=64, fn=None):
    """prof = [(r, y)]; fn(angle, r, y) -> r"""
    rows = []
    for r, y in prof:
        rows.append([((fn(a, r, y) if fn else r) * math.cos(a), y, (fn(a, r, y) if fn else r) * math.sin(a)) for a in [k / seg * math.tau for k in range(seg)]])
    loft(bm, rows)


# =================================================================== FIRE
def fox(p):
    q = p.mirror()
    d = smin(ell(q, (0, 0.10, 0.20), (1.02, 0.98, 0.80)), ell(q, (0, -0.45, -0.10), (0.66, 0.66, 0.72)), 0.35)
    d = smin(d, chain(p, [(0, -0.10, -0.55), (0, -0.42, -1.05), (0, -0.60, -1.42)], [0.42, 0.29, 0.13], 0.15), 0.22)   # muzzle
    d = smin(d, ell(p, (0, -0.52, -1.50), (0.13, 0.10, 0.10)), 0.03)
    d = smin(d, chain(q, [(0.14, 0.28, -0.70), (0.42, 0.42, -0.62), (0.70, 0.50, -0.40)], [0.08, 0.10, 0.07], 0.06), 0.14)
    d = cut(d, chain(q, [(0.24, 0.10, -0.90), (0.50, 0.20, -0.78), (0.80, 0.42, -0.50)], [0.045, 0.075, 0.02], 0.03), 0.030)   # narrow eyes
    d = smin(d, ell(q, (0.62, -0.20, -0.32), (0.36, 0.30, 0.36)), 0.16)
    d = cut(d, chain(q, [(0, -0.72, -1.30), (0.20, -0.68, -1.05), (0.50, -0.42, -0.66)], [0.025, 0.035, 0.012]), 0.03)
    ear = chain(q, [(0.56, 0.72, 0.02), (0.76, 1.24, 0.08), (0.90, 1.78, 0.16)], [0.34, 0.24, 0.02], 0.08, flat=(1, 1, 1.9))
    ear = cut(ear, chain(q, [(0.60, 0.86, -0.16), (0.78, 1.24, -0.10), (0.87, 1.56, -0.04)], [0.17, 0.13, 0.01]), 0.04)
    d = smin(d, ear, 0.10)
    d = cut(d, ell(p, (0, 0, 0.55), (0.86, 0.90, 0.72)), 0.04)
    return smax(d, p.Z - 0.52, 0.04) + fbm(p, 2.6, 3, 3) * 0.010


def build_kitsune():
    N.clear()
    random.seed(9)
    A = [sculpt("fox", (-1.35, -1.35, -1.75), (1.35, 1.95, 0.75), 0.0195, fox, m_porcelain("FoxFace", "fox_paint.png", (0, 0.25, 3.0, 3.6)), 13000)]
    gold, cord = V2("SacredGold"), V2("CrimsonCord")
    bm, bg = bmesh.new(), bmesh.new()
    for sx in (-1, 1):
        rope(bm, curve([(sx * 0.98, 0.16, 0.18), (sx * 1.22, -0.35, 0.10), (sx * 1.16, -1.10, 0.16), (sx * 1.24, -1.62, 0.22)], 40), 0.052)
        ball(bg, (sx * 1.02, 0.18, 0.12), 0.13, 16, 10)
        for k in range(2):
            c = (sx * (1.19 + 0.10 * k), -1.72 - 0.10 * k, 0.12 + 0.18 * k)
            ball(bg, c, 0.145, 20, 14)
            torus(bg, c, 0.146, 0.018, n=22, seg=6)
        for j in range(14):
            a = j / 14 * math.tau
            b0 = (sx * 1.22 + 0.04 * math.cos(a), -1.62, 0.30 + 0.04 * math.sin(a))
            N.tube(bm, [b0, (b0[0] + 0.05 * math.cos(a), -2.0, b0[2] + 0.05 * math.sin(a)), (b0[0] + 0.07 * math.cos(a), -2.35, b0[2] + 0.07 * math.sin(a))], [0.016, 0.02, 0.008], segs=5)
    A += [mk("cords", bm, cord, limit=5000), mk("bells", bg, gold)]
    return finish("SK_Kitsunebi", {"a": {"Mask": A}}, cam_dir=(0.35, 1.0, 0.10))


def build_ofuda():
    N.clear()
    pm = m_paper("Fuda", (("ofuda_ink.png", 0, 0, 0.50, 1.44),), burn=0.7)

    def f(u, v):
        x = (v - 0.5) * 0.49
        return (x, 0.72 - u * 1.44, -0.03 * math.cos((v - 0.5) * 3) + 0.05 * math.sin(u * 5.0) * (0.4 + u) - 0.03)
    bm = bmesh.new()
    plate(bm, 44, 16, f, 0.018)
    A = [mk("paper", bm, pm)]
    bm = bmesh.new()
    for k in range(3):
        torus(bm, (0, 0.60 + 0.022 * k, -0.03), 0.250, 0.013, axis='y', n=30, seg=6, sq=0.24)
    N.tube(bm, curve([(0.05, 0.62, -0.10), (0.12, 0.48, -0.11), (0.08, 0.30, -0.10)], 10), [0.012] * 10, segs=6)
    N.tube(bm, curve([(-0.02, 0.62, -0.10), (-0.10, 0.50, -0.11), (-0.12, 0.34, -0.10)], 10), [0.012] * 10, segs=6)
    A.append(mk("cord", bm, V2("CrimsonCord")))
    return finish("SK_Ofuda", {"a": {"Ofuda": A}}, cam_dir=(0.35, 0.95, 0.12), res=520)


def build_onibi():
    """a dead man's skull hung in a wrought-iron fire basket; the flames themselves are particles"""
    N.clear()
    random.seed(31)
    iron, char = V2("ForgedIron"), m_bone("Burnt", ((0.022, 0.018, 0.016), (0.12, 0.085, 0.062), (0.46, 0.39, 0.29)), 1.5)
    s, off = 0.62, (0, 0.62, 0.06)

    def sk(p):
        return skull(P3((p.X - off[0]) / s, (p.Y - off[1]) / s, (p.Z - off[2]) / s)) * s

    def jw(p):
        return jaw(sub(p, (0, 0.62 - 0.05, 0.06), s, (-16, 0, 0))) * s
    A = [sculpt("skull", (-0.62, 0.05, -0.68), (0.62, 1.48, 0.82), 0.0105, sk, char, 9000), sculpt("jaw", (-0.55, -0.30, -0.70), (0.55, 0.62, 0.30), 0.0110, jw, char, 3600)]
    teeth = m_bone("OnTeeth", ((0.06, 0.04, 0.025), (0.30, 0.23, 0.14), (0.55, 0.46, 0.32)), 2.4)
    bm = bmesh.new()
    for i in range(14):
        a = math.radians(-81 + i * 12.46)
        if i in (3, 10):
            continue
        x, z = 0.315 * math.sin(a) * s, (-0.52 - 0.30 * math.cos(a)) * s + off[2]
        tooth(bm, (x, -0.58 * s + off[1], z), (x, -0.76 * s + off[1], z - 0.01), 0.050 * s, seg=8, flat=0.75, seed=i)
    A.append(mk("teeth", bm, teeth))
    bm = bmesh.new()
    n = 8
    for k in range(n):   # basket ribs, hammered, one of them broken
        a = k / n * math.tau + 0.2
        c_, s_ = math.cos(a), math.sin(a)
        pts = [(0.14 * c_, -0.62, 0.14 * s_), (0.62 * c_, -0.50, 0.62 * s_), (0.93 * c_, 0.0, 0.93 * s_), (0.98 * c_, 0.50, 0.98 * s_), (1.04 * c_, 0.74, 1.04 * s_)]
        if k == 5:
            pts = pts[:3] + [(1.12 * c_, 0.22, 1.12 * s_)]
        N.tube(bm, curve(pts, 18), [0.052 + 0.012 * math.sin(i * 1.7) for i in range(18)], segs=8, tip=False, amp=0.008, seed=k, flat=0.7)
        if k != 5:
            N.tube(bm, curve([(1.04 * c_, 0.74, 1.04 * s_), (1.10 * c_, 0.90, 1.10 * s_), (1.00 * c_, 0.98, 1.00 * s_)], 9), [0.045, 0.043, 0.04, 0.035, 0.03, 0.025, 0.02, 0.014, 0.006], segs=7)
    for y, R in ((-0.52, 0.56), (0.02, 0.95), (0.56, 1.00)):
        torus(bm, (0, y, 0), R, 0.055, n=60, seg=9, flat=0.75)
    lathe(bm, [(0.02, -0.72), (0.16, -0.70), (0.30, -0.62), (0.28, -0.56), (0.02, -0.55)], 28)
    for k in range(3):   # three bars up to the ring it hung from
        a = k / 3 * math.tau + 0.3
        N.tube(bm, curve([(0.98 * math.cos(a), 0.56, 0.98 * math.sin(a)), (0.80 * math.cos(a), 1.30, 0.80 * math.sin(a)), (0.10 * math.cos(a), 1.82, 0.10 * math.sin(a))], 16), [0.042] * 16, segs=8, tip=False, amp=0.006, seed=40 + k)
    torus(bm, (0, 1.95, 0), 0.15, 0.040, axis='z', n=26, seg=9)
    chain_links(bm, [(0.02, 2.14, 0), (0.10, 2.40, 0.05), (0.32, 2.36, 0.14)], 0.030, 0.17, seg=7, n=14)
    B = [mk("basket", bm, iron, limit=11000)]
    bm = bmesh.new()   # charcoal bed
    for i in range(20):
        a, r = random.uniform(0, math.tau), random.uniform(0, 0.62) ** 0.8
        N.blob(bm, (r * math.cos(a), -0.40 + 0.10 * random.random(), r * math.sin(a)), (random.uniform(0.10, 0.19), random.uniform(0.07, 0.12), random.uniform(0.09, 0.15)), 2, 0.30, i)
    B.append(mk("coals", bm, V2("CharredWood"), smooth=False))
    return finish("SK_Onibi", {"a": {"Lantern": A + B}}, cam_dir=(0.45, 1.0, 0.18))


def lion_head(p):
    """head of the fire god: a broad cast-bronze shishi-dragon, jaws open, mouth at the origin side of -Z"""
    q = p.mirror()
    d = ell(q, (0, 0.55, 0.50), (1.55, 1.25, 1.45))
    d = smin(d, chain(p, [(0, 0.42, -0.3), (0, 0.36, -1.2), (0, 0.30, -1.95)], [1.05, 0.86, 0.62], 0.3, flat=(0.80, 1.25, 1)), 0.32)   # upper snout
    d = smin(d, ell(q, (0.36, 0.52, -2.30), (0.36, 0.28, 0.34)), 0.12)
    d = cut(d, ell(q, (0.36, 0.52, -2.58), (0.15, 0.13, 0.22), (0, -14, 0)), 0.05)
    for i in range(4):   # wrinkles over the snout
        z = -1.85 + 0.36 * i
        d = cut(d, chain(q, [(0.02, 0.98 + 0.06 * i, z), (0.42, 0.90 + 0.06 * i, z - 0.05), (0.80, 0.55, z + 0.05)], [0.035, 0.05, 0.02]), 0.05)
    d = smin(d, chain(q, [(0.22, 1.10, -0.72), (0.70, 1.42, -0.82), (1.25, 1.52, -0.30), (1.62, 1.32, 0.35)], [0.26, 0.34, 0.27, 0.08], 0.14), 0.14)   # brows
    d = cut(d, ell(q, (0.80, 0.98, -0.80), (0.40, 0.27, 0.40), (0, 0, 18)), 0.06)
    d = smin(d, ell(q, (0.78, 0.96, -0.52), (0.33, 0.30, 0.33)), 0.03)
    d = smin(d, ell(q, (1.18, 0.35, -0.20), (0.62, 0.55, 0.70)), 0.22)
    lip = chain(q, [(0.0, -0.02, -2.40), (0.55, -0.02, -2.10), (0.95, -0.02, -1.20), (1.18, -0.20, -0.30)], [0.18, 0.20, 0.19, 0.16], 0.06)
    d = smin(d, lip, 0.10)
    jawd = chain(q, [(0, -1.65, -1.75), (0.48, -1.60, -1.50), (0.86, -1.30, -0.70), (1.12, -0.62, 0.25)], [0.34, 0.33, 0.32, 0.38], 0.15, flat=(1, 1.05, 1))
    jawd = smin(jawd, ell(q, (0, -1.72, -1.0), (0.72, 0.26, 1.05)), 0.15)
    d = smin(d, jawd, 0.12)
    d = cut(d, chain(p, [(0, -0.72, -2.4), (0, -0.72, -0.9), (0, -0.45, 0.2)], [0.74, 0.72, 0.42], 0.1, flat=(0.92, 1.05, 1)), 0.08)
    d = smin(d, chain(p, [(0, -0.95, 0.10), (0, -1.12, -0.9), (0, -0.98, -1.6), (0, -0.78, -1.95)], [0.42, 0.38, 0.32, 0.14], 0.1, flat=(0.7, 1.5, 1)), 0.05)   # tongue
    ear = chain(q, [(1.50, 0.92, 0.55), (1.98, 1.22, 0.85), (2.30, 1.55, 1.25)], [0.32, 0.27, 0.05], 0.06, flat=(1, 1.7, 1))
    d = smin(d, cut(ear, chain(q, [(1.62, 1.02, 0.42), (2.10, 1.34, 0.86)], [0.13, 0.05]), 0.05), 0.08)
    # curls of the mane, cast like flames
    for (c, r, tw) in (((1.45, 0.05, 0.85), 0.55, 0), ((1.35, -0.70, 1.05), 0.50, 1), ((0.62, 1.72, 0.55), 0.50, 2), ((1.15, 1.70, 1.05), 0.50, 3), ((0.0, 1.88, 0.85), 0.48, 4), ((0.80, -1.35, 0.75), 0.42, 5)):
        e = ell(q, c, (r, r, r * 0.72))
        a = np.arctan2(q.Y - c[1], q.X - c[0])
        rr = np.sqrt((q.Y - c[1]) ** 2 + (q.X - c[0]) ** 2 + 1e-6)
        e = e + 0.060 * np.sin(a + rr * 15 / r * 0.55 + tw)
        d = smin(d, e, 0.10)
    return d + fbm(p, 1.8, 13, 3) * 0.035


def build_kagutsuchi():
    N.clear()
    random.seed(70)
    br, gold = m_flame_bronze("FireBronze"), V2("SacredGold")
    A = [sculpt("head", (-2.6, -2.35, -3.0), (2.6, 2.75, 2.1), 0.036, lion_head, br, 18500)]
    ey = m_eye("KgEye", iris=(0.70, 0.30, 0.05), white=(0.66, 0.50, 0.22), slit=True, ring=(0.62, 0.95), veins=0.6)
    for sx in (-1, 1):
        A.append(eye(f"e{sx}", (sx * 0.80, 0.96, -0.62), 0.27, ey))
    fang = m_bone("KgFang", ((0.16, 0.10, 0.05), (0.46, 0.37, 0.24), (0.74, 0.66, 0.50)), 1.6)
    bm = bmesh.new()
    for sx in (-1, 1):
        tooth(bm, (sx * 0.60, -0.05, -2.02), (sx * 0.66, -0.92, -2.28), 0.17, seed=1)
        tooth(bm, (sx * 0.50, -1.42, -1.72), (sx * 0.52, -0.62, -1.98), 0.15, seed=2)
        for i in range(5):
            t = i / 4
            tooth(bm, (sx * (0.74 + 0.26 * t), -0.10, -1.66 + 1.05 * t), (sx * (0.74 + 0.27 * t), -0.46 + 0.10 * t, -1.72 + 1.05 * t), 0.105, seg=8, flat=0.75, seed=3 + i)
            tooth(bm, (sx * (0.62 + 0.26 * t), -1.36 + 0.22 * t, -1.42 + 0.9 * t), (sx * (0.62 + 0.26 * t), -0.98 + 0.18 * t, -1.48 + 0.9 * t), 0.095, seg=8, flat=0.75, seed=13 + i)
    for i in range(5):
        x = -0.32 + i * 0.16
        tooth(bm, (x, -0.10, -2.34 + 0.4 * x * x), (x, -0.36, -2.42 + 0.4 * x * x), 0.075, seg=8, flat=0.75, seed=30 + i)
        tooth(bm, (x, -1.44, -2.00 + 0.4 * x * x), (x, -1.18, -2.06 + 0.4 * x * x), 0.070, seg=8, flat=0.75, seed=40 + i)
    A.append(mk("fangs", bm, fang))
    B = []
    bm = bmesh.new()
    for sx in (-1, 1):   # horns
        P = curve([(sx * 0.62, 1.62, 0.15), (sx * 1.00, 2.55, 0.45), (sx * 1.65, 3.25, 1.15), (sx * 1.60, 3.75, 2.15)], 40)
        N.tube(bm, P, [(0.36 * (1 - i / 39) ** 0.7 + 0.015) * (1 + 0.07 * math.sin(i * 1.5) * (1 - i / 39)) for i in range(40)], segs=16, tip=True, amp=0.01, seed=3)
    B.append(mk("horns", bm, br))
    bm = bmesh.new()
    rnd = random.Random(4)
    for ring_ in range(3):   # a mane of bronze flames laid back over the neck
        m = 13 + 2 * ring_
        for i in range(m):
            a = -0.55 + (math.pi + 1.1) * i / (m - 1)
            R = 1.45 + 0.22 * ring_
            s = Vector((R * math.cos(a), 0.35 + R * 0.95 * math.sin(a), 0.85 + 0.42 * ring_))
            out = Vector((math.cos(a), math.sin(a), 0))
            L = rnd.uniform(1.3, 2.3) * (1.1 - 0.1 * ring_)
            wv = rnd.uniform(-0.35, 0.35)
            side = Vector((-out.y, out.x, 0))
            P = curve([tuple(s), tuple(s + out * L * 0.32 + Vector((0, 0, L * 0.30)) + side * wv * 0.5), tuple(s + out * L * 0.50 + Vector((0, 0.10, L * 0.72)) - side * wv * 0.6), tuple(s + out * L * 0.82 + Vector((0, 0.30, L * 1.0)) + side * wv)], 15)
            N.tube(bm, P, [0.24 * math.sin(min(1, (k / 14 + 0.10) * 1.5) * math.pi / 2) * (1 - (k / 14) ** 1.6) + 0.008 for k in range(15)], segs=8, tip=True, amp=0.012, seed=i, flat=0.45)
    B.append(mk("mane", bm, br, limit=15500))
    bm = bmesh.new()
    for sx in (-1, 1):   # gilt whiskers and the ring through the nose
        for k in range(2):
            P = curve([(sx * 0.62, 0.36 - 0.18 * k, -2.25), (sx * 1.35, 0.70 - 0.5 * k, -2.65), (sx * 2.0, 0.30 - 0.7 * k, -2.05), (sx * 2.5, 0.75 - 0.7 * k, -1.35)], 26)
            N.tube(bm, P, [0.060 * (1 - i / 25) + 0.008 for i in range(26)], segs=8, tip=True)
    torus(bm, (0, 0.12, -2.62), 0.34, 0.055, axis='x', n=34, seg=9)
    B.append(mk("gilt", bm, gold))
    return finish("SK_Kagutsuchi", {"a": {"Head": A}, "b": {"Mane": B}}, cam_dir=(0.55, 1.0, 0.12), scale=1.15)


# =================================================================== WOOD
def build_ibara():
    N.clear()
    random.seed(14)
    bark = m_bark("Briar", ((0.028, 0.017, 0.013), (0.095, 0.052, 0.038), (0.22, 0.13, 0.085)), moss=0.25, sc=1.6)
    thorn = m_bone("Thorn", ((0.10, 0.03, 0.022), (0.30, 0.17, 0.10), (0.60, 0.48, 0.32)), 2.0)
    asp = V2("Asphalt")
    A = []
    bm, bt, bl, br_ = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()
    rnd = random.Random(3)
    vines = []
    for k in range(9):
        a = k / 9 * math.tau + rnd.uniform(-0.2, 0.2)
        r = rnd.uniform(0.25, 0.7)
        H_ = rnd.uniform(2.2, 4.0) if k % 3 else 4.0
        lean = rnd.uniform(0.6, 1.5)
        tw = rnd.choice((-1, 1)) * rnd.uniform(1.0, 2.2)
        pts = [(r * math.cos(a), -0.35, r * math.sin(a))]
        for j in range(1, 7):
            t = j / 6
            aa = a + tw * t
            R = r + lean * math.sin(t * math.pi * 0.8) + (0.65 * t * t if k % 3 else -0.1 * t)
            y = H_ * math.sin(t * math.pi * 0.62) - (0.9 * max(0, t - 0.7) * 3 * (k % 2))
            pts.append((R * math.cos(aa), y, R * math.sin(aa)))
        P = curve(pts, 44)
        R0 = rnd.uniform(0.20, 0.30) if k % 3 else 0.34
        N.tube(bm, P, [(R0 * (1 - i / 43) ** 0.75 + 0.022) * (1 + 0.14 * nz(i * 0.45, k, 0)) for i in range(44)], segs=12, tip=True, amp=0.022, seed=k)
        vines.append((P, R0))
        # a thinner runner wound round it
        Q = []
        for i in range(44):
            an = i * 0.42 + k
            u = Vector(P[i])
            rr = R0 * (1 - i / 43) ** 0.75 + 0.08
            Q.append((u.x + rr * math.cos(an), u.y + 0.05 * math.sin(an), u.z + rr * math.sin(an)))
        N.tube(bm, Q[2:40], [0.055 * (1 - i / 40) + 0.012 for i in range(38)], segs=6, tip=True, seed=k + 20)
        for i in range(4, 42, 2):
            u = Vector(P[i])
            t = (Vector(P[i + 1]) - Vector(P[i - 1])).normalized()
            for z in range(2):
                d = Vector((rnd.uniform(-1, 1), rnd.uniform(-0.4, 1), rnd.uniform(-1, 1)))
                d = (d - t * d.dot(t)).normalized()
                rr = R0 * (1 - i / 43) ** 0.75
                L = rnd.uniform(0.18, 0.42) * (0.6 + rr * 2)
                b0 = u + d * rr * 0.75
                tooth(bt, tuple(b0), tuple(b0 + d * L), 0.055 + 0.06 * L, seg=7, flat=0.8, seed=i, bend=tuple(-t * L * 0.45))
        for i in range(8, 43, 5):
            if rnd.random() < 0.62:
                u = Vector(P[i])
                d = Vector((rnd.uniform(-1, 1), rnd.uniform(0, 1), rnd.uniform(-1, 1))).normalized()
                sd = d.cross(Vector((0.2, 1, 0.1))).normalized()
                L, W = rnd.uniform(0.32, 0.55), rnd.uniform(0.10, 0.17)
                nr = d.cross(sd)
                plate(bl, 9, 7, lambda a_, b_, u=u, d=d, sd=sd, nr=nr, L=L, W=W: tuple(u + d * (0.1 + a_ * L) + sd * ((b_ - 0.5) * 2 * W * math.sin(math.pi * min(1, a_ * 0.92 + 0.06)) ** 0.8 * (1 + 0.12 * math.sin(a_ * 40))) + nr * (0.10 * abs(b_ - 0.5) + 0.16 * a_ * a_)), 0.012)
    A.append(mk("vines", bm, bark, limit=15500))
    A.append(mk("thorns", bt, thorn, limit=6500))
    B = [mk("leaves", bl, V2("WitherLeaf"))]
    # wild roses, half dead
    for k, (vi, at, sc) in enumerate(((0, 40, 0.36), (3, 41, 0.33), (5, 38, 0.30), (7, 41, 0.26), (1, 36, 0.24))):
        c = Vector(vines[vi][0][at])
        ax = (c - Vector((0, 1.2, 0))).normalized()
        s1 = ax.cross(Vector((0.3, 0.2, 1))).normalized()
        s2 = ax.cross(s1)
        for ring_, (np_, rad, open_) in enumerate(((3, 0.35, 0.10), (5, 0.62, 0.38), (6, 0.95, 0.85), (7, 1.10, 1.25))):
            for i in range(np_):
                a = i / np_ * math.tau + ring_ * 0.7 + rnd.uniform(-0.1, 0.1)
                o = s1 * math.cos(a) + s2 * math.sin(a)
                sd = ax.cross(o)

                def pf(u, v, o=o, sd=sd, rad=rad, open_=open_, a=a):
                    w = (v - 0.5) * 2
                    rr = sc * rad * (0.18 + u * (0.35 + 0.55 * open_ / 1.25))
                    up = sc * (1.05 - 0.45 * open_) * u - sc * 0.35 * open_ * u ** 3
                    ww = sc * rad * 0.75 * math.sin(min(1, u * 0.75 + 0.18) * math.pi) ** 0.6
                    return tuple(c + ax * up + o * (rr - sc * 0.16 * w * w * rad) + sd * w * ww + ax * 0.03 * math.sin(w * 7 + a))
                plate(br_, 9, 9, pf, 0.010)
    rose = m_cloth("Rose", (0.40, 0.022, 0.026), stain=(0.07, 0.018, 0.016), weave=20)
    B.append(mk("roses", br_, rose, limit=7500))
    bm = bmesh.new()
    for k in range(9):
        a = k / 9 * math.tau + rnd.uniform(-0.15, 0.15)
        r = rnd.uniform(1.15, 1.75)
        slab(bm, (r * math.cos(a), 0.10 + 0.10 * rnd.random(), r * math.sin(a)), rnd.uniform(0.42, 0.72), 0.26, rnd.uniform(0.36, 0.6), (rnd.uniform(14, 30) * math.sin(a), 0, -rnd.uniform(14, 30) * math.cos(a)), k + 3)
    for k in range(16):
        a, r = rnd.uniform(0, math.tau), rnd.uniform(0.3, 2.2)
        N.blob(bm, (r * math.cos(a), 0.06, r * math.sin(a)), (rnd.uniform(0.08, 0.2),) * 3, 1, 0.35, k)
    B.append(mk("street", bm, asp, smooth=False, limit=5000))
    return finish("SK_Ibara", {"a": {"Briars": A}, "b": {"Bloom": B}}, cam_dir=(0.4, 1.0, 0.30))


def tree_spirit(p):
    q = p.mirror()
    a = np.arctan2(p.Z, p.X)
    rad = np.sqrt(p.X ** 2 + p.Z ** 2 + 1e-6)
    y = p.Y
    R = 1.02 + 0.62 * np.exp(-np.clip(y, 0, 9) * 1.35) - 0.05 * y + 0.10 * np.sin(a * 5 + y * 0.9) + 0.055 * np.sin(a * 11 - y * 1.7)
    d = np.maximum((rad - R) * 0.72, y - 3.25 - 0.55 * vnoise(P3(p.X * 1.6, p.Y * 0, p.Z * 1.6), 1.0, 4) - 0.35 * p.Z * 0.6)
    d = np.maximum(d, -y - 0.55)
    rs = np.random.default_rng(6)
    for k in range(9):   # roots
        t = k / 9 * math.tau + 0.25
        L = 1.75 + 0.75 * rs.random()
        w = 0.6 * (rs.random() - 0.5)
        c_, s_ = math.cos(t), math.sin(t)
        d = smin(d, chain(p, [(0.75 * c_, 1.05, 0.75 * s_), (1.30 * c_, 0.40, 1.30 * s_), ((1.0 + L * 0.5) * math.cos(t + w * 0.5), 0.10, (1.0 + L * 0.5) * math.sin(t + w * 0.5)), ((0.8 + L) * math.cos(t + w), -0.18, (0.8 + L) * math.sin(t + w))], [0.42, 0.34, 0.24, 0.08], 0.12), 0.22)
    # broken crown and two stubs like antlers
    d = smin(d, chain(q, [(0.72, 2.7, 0.05), (1.28, 3.25, 0.05), (1.45, 3.75, -0.12)], [0.30, 0.20, 0.07], 0.1), 0.16)
    d = smin(d, chain(q, [(1.28, 3.25, 0.05), (1.80, 3.35, 0.20)], [0.15, 0.04], 0.1), 0.10)
    # the face, grown into the trunk (front = -Z)
    d = smin(d, chain(q, [(0.14, 2.26, -1.06), (0.45, 2.52, -1.04), (0.86, 2.44, -0.70)], [0.13, 0.19, 0.12], 0.1), 0.10)   # brow burls
    d = cut(d, ell(q, (0.44, 2.06, -1.10), (0.27, 0.22, 0.66), (0, 0, 12)), 0.05)
    d = smin(d, chain(p, [(0, 2.26, -0.98), (0.03, 1.92, -1.12), (0.0, 1.68, -1.20)], [0.09, 0.10, 0.13], 0.06), 0.07)
    mouth = smin(ell(p, (0.02, 1.02, -1.20), (0.46, 0.40, 0.72)), ell(q, (0.42, 1.20, -1.10), (0.20, 0.17, 0.50), (0, 0, 35)), 0.08)
    d = smin(d, smax(smax(mouth - 0.10, p.Z + 0.80, 0.05), -(p.Z + 1.34), 0.05), 0.06)
    d = cut(d, mouth, 0.06)
    d = cut(d, chain(q, [(0.50, 1.72, -1.10), (0.68, 1.20, -1.05), (0.52, 0.62, -1.18)], [0.03, 0.05, 0.03]), 0.06)
    g_ = np.sin(a * 26 + 3.0 * vnoise(p, 1.3, 9) + y * 0.7)
    return d - 0.020 * g_ * np.clip(y * 2, 0, 1) + fbm(p, 2.2, 15, 4) * 0.055


def build_kodama():
    N.clear()
    random.seed(52)
    bark = m_bark("SpiritBark", ((0.045, 0.031, 0.022), (0.150, 0.106, 0.072), (0.33, 0.255, 0.185)), moss=0.46, sc=0.9)
    A = [sculpt("trunk", (-2.85, -0.5, -2.6), (2.85, 4.1, 2.5), 0.040, tree_spirit, bark, 17500)]
    B = []
    ey = m_eye("KoEye", iris=(0.42, 0.22, 0.035), white=(0.055, 0.036, 0.020), ring=(0.40, 0.86), veins=0.1)
    for sx in (-1, 1):
        B.append(eye(f"e{sx}", (sx * 0.43, 2.03, -0.66), 0.120, ey))
    bm = bmesh.new()
    rope(bm, [((1.10 + 0.06 * math.sin(3 * a)) * math.cos(a) * 1.0, 0.0, 0) and ((1.17 + 0.05 * math.sin(5 * a)) * math.cos(a), 3.02 + 0.06 * math.sin(a), (1.17 + 0.05 * math.sin(5 * a)) * math.sin(a)) for a in [k / 100 * math.tau for k in range(101)]], 0.155)
    B.append(mk("shime", bm, V2("HempRope"), limit=6000))
    bm = bmesh.new()
    for i in range(5):
        a = -math.pi / 2 + (-1.75, -1.05, 1.05, 1.75, 3.1)[i]
        t = bmesh.new()
        shide(t, (0, 0, 0), w=0.28, h=0.86, seed=i)
        M = Matrix.Translation(Vector(r2b(1.36 * math.cos(a), 2.94, 1.36 * math.sin(a)))) @ Matrix.Rotation(a + math.pi / 2, 4, 'Z').inverted()
        t.transform(M)
        vm = {v: bm.verts.new(v.co) for v in t.verts}
        for f in t.faces:
            bm.faces.new([vm[v] for v in f.verts])
        t.free()
    B.append(mk("shide", bm, m_paper("KShide", burn=0.4), smooth=False))
    bm, bs = bmesh.new(), bmesh.new()
    rnd = random.Random(8)
    for k in range(17):   # bracket fungus and little caps
        a = rnd.uniform(0, math.tau)
        if abs(math.sin(a) + 1) < 0.35:
            continue
        y = rnd.uniform(0.35, 2.3)
        R = 1.02 + 0.62 * math.exp(-y * 1.35) - 0.05 * y
        r = rnd.uniform(0.13, 0.30)
        rows = []
        for i in range(6):
            u = i / 5
            rows.append([(R * 0.98 * math.cos(a) + r * (1 - u ** 3) * math.cos(b), y + 0.10 * r / 0.2 * u, R * 0.98 * math.sin(a) + r * (1 - u ** 3) * math.sin(b)) for b in [j / 20 * math.tau for j in range(20)]])
        loft(bm, rows)
    for k in range(26):   # ferns and shoots in the crown
        a = rnd.uniform(0, math.tau)
        r = rnd.uniform(0.2, 0.95)
        L = rnd.uniform(0.35, 0.85)
        c = Vector((r * math.cos(a), 3.05, r * math.sin(a)))
        o = Vector((math.cos(a), 0, math.sin(a)))
        P = curve([tuple(c), tuple(c + Vector((0, L * 0.7, 0)) + o * L * 0.25), tuple(c + Vector((0, L * 0.75, 0)) + o * L * 0.95)], 9)
        N.tube(bs, P, [0.016] * 9, segs=5)
        sd = o.cross(Vector((0, 1, 0)))
        for i in range(2, 9):
            for s_ in (-1, 1):
                q = Vector(P[i])
                w = 0.20 * L * (1.1 - i / 9)
                plate(bs, 3, 3, lambda u, v, q=q, s_=s_, w=w: tuple(q + sd * s_ * (u * w * 1.6) + o * (v - 0.5) * 0.10 * (1 - u) + Vector((0, -0.05 * u, 0))), 0.008)
    B.append(mk("fungus", bm, m_bone("Fungus", ((0.18, 0.09, 0.04), (0.46, 0.30, 0.15), (0.72, 0.60, 0.42)), 2.0)))
    leaf = m_mossy("Fern", ((0.022, 0.050, 0.012), (0.060, 0.120, 0.026), (0.150, 0.230, 0.060)), moss=0, sc=2)
    B.append(mk("ferns", bs, leaf, limit=8000))
    return finish("SK_Kodama", {"a": {"Trunk": A}, "b": {"Shrine": B}}, cam_dir=(0.35, 1.0, 0.22))


# =================================================================== EARTH
def build_shimenawa():
    """one eighth of the ward (post, rope arc, paper, salt): the game places it eight times round the circle"""
    N.clear()
    random.seed(88)
    R, h = 8.0, 1.75
    w8 = math.tau / 8
    wood = m_wood("Post", 'z', ((0.05, 0.037, 0.028), (0.145, 0.110, 0.082), (0.29, 0.235, 0.185)))
    A = []
    bm = bmesh.new()
    loft(bm, [ring_pts((R + 0.02 * math.sin(i), -0.35 + i * 0.29, 0.02 * math.cos(i * 1.3)), 0.21 * (1 + 0.05 * nz(i * 0.6, 2, 1)) * (0.93 if i > 8 else 1), 20) for i in range(11)])
    A.append(mk("post", bm, wood))
    bm = bmesh.new()
    lathe(bm, [(0.02, 0), (0.26, 0.0), (0.27, 0.10), (0.22, 0.20), (0.10, 0.34), (0.02, 0.40)], 28)
    A.append(move([mk("cap", bm, V2("ForgedIron"))], (R, 2.52, 0))[0])
    P = []
    for i in range(46):   # rope from this post to the next, sagging a little
        t = i / 45
        a = t * w8
        s = 4 * t * (1 - t)
        P.append(((R + 0.30) * math.cos(a), h - 0.34 * s, (R + 0.30) * math.sin(a)))
    bm = bmesh.new()
    rope(bm, P, 0.285, turns=1.15, seg=10)
    for k in range(3):   # the lashing round the post
        torus(bm, (R, h - 0.10 + 0.10 * k, 0), 0.265, 0.055, n=28, seg=8)
    for i in range(5):   # straw tassel
        a = w8 * 0.5
        c = Vector(((R + 0.30) * math.cos(a), h - 0.40, (R + 0.30) * math.sin(a)))
        for j in range(6):
            b_ = (i * 6 + j) / 30 * math.tau
            r = 0.05 + 0.022 * i
            N.tube(bm, [tuple(c + Vector((r * math.cos(b_), 0, r * math.sin(b_)))), tuple(c + Vector((r * 1.7 * math.cos(b_), -0.35, r * 1.7 * math.sin(b_)))), tuple(c + Vector((r * 2.2 * math.cos(b_), -0.72 - 0.05 * (j % 3), r * 2.2 * math.sin(b_))))], [0.022, 0.024, 0.010], segs=5)
    A.append(mk("rope", bm, V2("HempRope"), limit=8000))
    bm = bmesh.new()
    for t_ in (0.24, 0.76):
        a = t_ * w8
        t = bmesh.new()
        shide(t, (0, 0, 0), w=0.52, h=1.35, seed=int(t_ * 10))
        rr = R + 0.36
        M = Matrix.Translation(Vector(r2b(rr * math.cos(a), h - 0.42, rr * math.sin(a)))) @ Matrix.Rotation(-a - math.pi / 2 + math.pi, 4, 'Z')
        t.transform(M)
        vm = {v: bm.verts.new(v.co) for v in t.verts}
        for f in t.faces:
            bm.faces.new([vm[v] for v in f.verts])
        t.free()
    A.append(mk("shide", bm, m_paper("WShide", burn=0.3), smooth=False))
    bm = bmesh.new()   # morijio: a cone of salt on a dark dish
    lathe(bm, [(0.02, 0.10), (0.26, 0.10), (0.18, 0.30), (0.03, 0.50), (0.005, 0.52)], 40, lambda a, r, y: r * (1 + 0.05 * nz(math.cos(a) * 3, y * 6, math.sin(a) * 3)))
    salt = move([mk("salt", bm, m_bone("Salt", ((0.52, 0.52, 0.50), (0.74, 0.74, 0.72), (0.86, 0.86, 0.84)), 6.0))], (R + 0.72, 0, 0.42))
    bm = bmesh.new()
    lathe(bm, [(0.02, 0.0), (0.20, 0.0), (0.40, 0.09), (0.42, 0.14), (0.36, 0.12), (0.02, 0.08)], 40)
    dish = move([mk("dish", bm, m_lacquer("Dish", (0.030, 0.028, 0.030)))], (R + 0.72, 0, 0.42))
    return finish("SK_Shimenawa", {"a": {"RopeSeg": A + salt + dish}}, cam_dir=(0.9, 0.35, 0.35))


def castle_wall(p):
    rs = np.random.default_rng(17)
    pts = []
    rowh = 1.22
    for r in range(-1, 8):   # rough courses of big fitted stones
        off = rs.uniform(-0.5, 0.5)
        for c in range(-6, 7):
            pts.append((c * 1.95 + off + (r % 2) * 0.95 + rs.uniform(-0.42, 0.42), r * rowh - 0.4 + rs.uniform(-0.30, 0.30)))
    lean = 0.17
    zf = np.abs(p.Z) + 0.0
    y = p.Y
    u = p.X * (1 + 0.012 * y)
    f1 = np.full(u.shape, 9.0, np.float32)
    f2 = np.full(u.shape, 9.0, np.float32)
    idx = np.zeros(u.shape, np.int16)
    wob = 0.10 * vnoise(p, 1.4, 3)
    side = np.where(p.Z > 0, 0.85, 0.0)
    for i, (a, b) in enumerate(pts):
        d = np.sqrt(((u + side - a) * 0.80) ** 2 + (y - b) ** 2) + wob
        m = d < f1
        f2 = np.where(m, f1, np.minimum(f2, d))
        idx = np.where(m, i, idx)
        f1 = np.where(m, d, f1)
    gap = f2 - f1
    prot = rs.uniform(-0.10, 0.13, len(pts))[idx]
    bulge = 0.30 * (1 - np.exp(-gap * 3.4)) + prot * np.clip(gap * 3, 0, 1)
    top = 6.15 + 0.32 * vnoise(P3(p.X, p.Y * 0, p.Z * 0), 0.55, 21)
    hx = 6.25 - 0.10 * y
    d = np.maximum(zf - (1.72 - lean * y - 0.30 + bulge), np.maximum(y - top + 0.30 - 0.8 * bulge, np.abs(p.X) - hx + 0.30 - 0.6 * bulge))
    d = np.maximum(d, -y - 0.45)
    d = d * 0.80
    # bites out of the top corners
    d = cut(d, ell(p, (5.9, 6.3, 0.2), (1.25, 1.0, 2.0)) + 0.2 * vnoise(p, 1.3, 8), 0.08)
    d = cut(d, ell(p, (-3.1, 6.7, -0.6), (0.9, 0.7, 1.4)) + 0.2 * vnoise(p, 1.6, 9), 0.08)
    return d + fbm(p, 1.9, 23, 4) * 0.075


def build_ishigaki():
    N.clear()
    random.seed(41)
    st = m_mossy("Castle", ((0.070, 0.068, 0.064), (0.175, 0.168, 0.155), (0.34, 0.325, 0.295)), moss=0.52, sc=0.55)
    W = [sculpt("wall", (-6.6, -0.6, -2.3), (6.6, 6.9, 2.3), 0.066, castle_wall, st, 19000)]
    B = []
    rnd = random.Random(5)
    bm = bmesh.new()
    for s in (-1, 1):   # the street it broke through
        for k in range(8):
            x = -6.0 + k * 1.72 + rnd.uniform(-0.3, 0.3)
            slab(bm, (x, 0.20 + rnd.uniform(0, 0.2), s * rnd.uniform(1.95, 2.25)), rnd.uniform(0.75, 1.15), 0.42, rnd.uniform(0.5, 0.75), (s * rnd.uniform(24, 46), rnd.uniform(-15, 15), rnd.uniform(-10, 10)), k + 40 * (s + 2))
    for k in range(18):
        N.blob(bm, (rnd.uniform(-6, 6), 0.12, rnd.choice((-1, 1)) * rnd.uniform(1.9, 2.5)), (rnd.uniform(0.12, 0.32),) * 3, 1, 0.35, k)
    B.append(mk("street", bm, V2("Asphalt"), smooth=False, limit=7000))
    bm = bmesh.new()
    sag = curve([(-5.9, 4.9, -1.30), (-3.0, 4.35, -1.52), (0, 4.15, -1.60), (3.0, 4.35, -1.52), (5.9, 4.9, -1.30)], 130)
    rope(bm, sag, 0.19, turns=1.3, seg=8)
    B.append(mk("rope", bm, V2("HempRope"), limit=6000))
    bm = bmesh.new()
    for i, x in enumerate((-4.4, -1.6, 1.5, 4.3)):
        shide(bm, (x, 4.32 + 0.022 * x * x, -1.78), w=0.52, h=1.45, seed=i)
    B.append(mk("shide", bm, m_paper("IShide", burn=0.4), smooth=False))
    return finish("SK_Ishigaki", {"a": {"Wall": W}, "b": {"Street": B}}, cam_dir=(0.35, 1.0, 0.18))


def rock_spikes(p):
    """split slate: every spike is a bundle of flat cleavage planes, chipped along its edges, with ledges where layers broke off"""
    d = None
    rs = np.random.default_rng(12)
    for (bx, bz, tx, ty, tz, r) in ((0.0, 0.1, 0.35, 4.00, -0.55, 0.98), (-0.85, -0.35, -1.80, 2.75, -1.00, 0.70), (0.90, -0.50, 1.75, 2.45, -1.15, 0.64), (0.25, 0.95, 0.60, 2.35, 1.60, 0.66), (-0.70, 0.80, -1.55, 1.85, 1.35, 0.54), (0.35, -1.10, 0.55, 1.65, -1.95, 0.50)):
        a, b = Vector((bx, -0.75, bz)), Vector((tx, ty, tz))
        ax = (b - a).normalized()
        s1 = ax.cross(Vector((0, 0, 1))).normalized()
        s2 = ax.cross(s1)
        L = (b - a).length
        ox, oy, oz = p.X - a.x, p.Y - a.y, p.Z - a.z
        t = ox * ax.x + oy * ax.y + oz * ax.z
        u = ox * s1.x + oy * s1.y + oz * s1.z
        v = ox * s2.x + oy * s2.y + oz * s2.z
        warp = 0.05 * vnoise(p, 1.3, 7)
        saw = t * 1.55 + 0.35 * vnoise(p, 0.8, 11) + rs.uniform(0, 1)
        saw = (saw - np.floor(saw)) * 0.075                 # broken layers: a sharp little step every 0.65 studs
        e = None
        ph = rs.uniform(0, 1)
        n = 5
        for k in range(n):
            an = (k + ph + rs.uniform(-0.20, 0.20)) / n * math.tau
            off = r * rs.uniform(0.78, 1.10)
            c_, s_ = math.cos(an), math.sin(an)
            f = u * c_ + v * s_ - off * (1 - t / L) + (saw if k % 2 else 0.35 * saw) + warp
            e = f if e is None else np.maximum(e, f)
        for k in range(6):                                  # chips off the edges
            an = rs.uniform(0, math.tau)
            h = rs.uniform(0.15, 0.85) * L
            tl = rs.uniform(-0.55, 0.75)
            c_, s_ = math.cos(an), math.sin(an)
            f = (u * c_ + v * s_ - r * (1 - h / L) * rs.uniform(0.70, 0.92)) + (t - h) * tl
            e = np.maximum(e, np.where(np.abs(t - h) < 0.9, f, -9.0) if k > 3 else f - 0.10)
        e = np.maximum(e * 0.85, t - L * 0.985)
        d = e if d is None else np.minimum(d, e)
    d = smin(d, ell(p, (0, -0.62, 0), (1.95, 0.60, 1.85)) + 0.20 * np.abs(vnoise(p, 1.8, 5)), 0.05)
    d = np.maximum(d, -p.Y - 0.62)
    return d + fbm(p, 4.5, 33, 3) * 0.020


def build_iwanami():
    N.clear()
    random.seed(2)
    st = m_mossy("Slate", ((0.048, 0.050, 0.054), (0.125, 0.125, 0.125), (0.275, 0.265, 0.245)), moss=0.0, sc=1.0, strata=0.05)
    A = [sculpt("spikes", (-2.45, -0.75, -2.35), (2.45, 4.1, 2.25), 0.030, rock_spikes, st, 8200, 0, True)]
    bm = bmesh.new()
    rnd = random.Random(7)
    for k in range(8):
        a = k / 8 * math.tau + rnd.uniform(-0.2, 0.2)
        r = rnd.uniform(1.65, 1.95)
        slab(bm, (r * math.cos(a), 0.10, r * math.sin(a)), rnd.uniform(0.40, 0.62), 0.24, rnd.uniform(0.32, 0.50), (rnd.uniform(22, 42) * math.sin(a), 0, -rnd.uniform(22, 42) * math.cos(a)), k + 60)
    A.append(mk("street", bm, V2("Asphalt"), smooth=False, limit=2400))
    return finish("SK_Iwanami", {"a": {"Spikes": A}}, cam_dir=(0.45, 1.0, 0.22))


# =================================================================== WATER
def censer_foot(p):
    """one leg: a beast mask above a paw"""
    q = p.mirror()
    d = chain(p, [(0, 1.05, -0.05), (0, 0.62, -0.22), (0, 0.24, -0.12), (0, 0.08, -0.22)], [0.27, 0.21, 0.15, 0.20], 0.08)
    d = smin(d, ell(q, (0.10, 0.07, -0.34), (0.075, 0.08, 0.13)), 0.03)
    d = smin(d, ell(q, (0.0, 0.08, -0.38), (0.070, 0.085, 0.13)), 0.03)
    m = ell(q, (0, 0.92, -0.24), (0.27, 0.26, 0.20))
    m = smin(m, ell(q, (0.12, 1.02, -0.38), (0.10, 0.07, 0.08)), 0.03)
    m = cut(m, ell(q, (0.11, 0.94, -0.44), (0.055, 0.045, 0.07)), 0.02)
    m = smin(m, ell(q, (0, 0.86, -0.46), (0.085, 0.07, 0.07)), 0.03)
    m = cut(m, ell(q, (0, 0.75, -0.42), (0.15, 0.045, 0.10)), 0.02)
    m = smin(m, ell(q, (0.22, 1.08, -0.18), (0.08, 0.10, 0.06)), 0.04)
    return smin(d, m, 0.07) + fbm(p, 5, 7, 3) * 0.010


def lion_knob(p):
    q = p.mirror()
    d = smin(ell(p, (0, 0.20, 0.12), (0.26, 0.22, 0.34)), ell(p, (0, 0.40, -0.16), (0.22, 0.22, 0.22)), 0.10)
    d = smin(d, ell(q, (0, 0.33, -0.34), (0.13, 0.10, 0.11)), 0.05)
    d = cut(d, ell(q, (0, 0.27, -0.40), (0.10, 0.03, 0.09)), 0.02)
    d = cut(d, ell(q, (0.09, 0.45, -0.33), (0.045, 0.035, 0.05)), 0.02)
    d = smin(d, ell(q, (0.17, 0.58, -0.10), (0.06, 0.09, 0.05)), 0.03)
    d = smin(d, chain(q, [(0.15, 0.18, -0.16), (0.17, 0.02, -0.24)], [0.09, 0.08], 0.03), 0.05)
    d = smin(d, chain(q, [(0.18, 0.16, 0.26), (0.21, 0.02, 0.16)], [0.11, 0.08], 0.03), 0.05)
    d = smin(d, chain(p, [(0, 0.30, 0.42), (0, 0.55, 0.50), (0, 0.72, 0.38)], [0.09, 0.12, 0.03], 0.04), 0.05)
    for i in range(9):
        t = i / 9 * math.tau
        d = smin(d, ell(p, (0.21 * math.cos(t), 0.42 + 0.21 * math.sin(t), -0.04), (0.075, 0.075, 0.07)), 0.02)
    return d + fbm(p, 6, 3, 3) * 0.008


def build_kiri():
    N.clear()
    random.seed(16)
    br, gold = V2("AntiqueBronze"), V2("SacredGold")
    A = []
    foot = [sculpt("foot%d" % k, (-0.40, -0.1, -0.62), (0.40, 1.35, 0.30), 0.0185, censer_foot, br, 3000) for k in range(3)]
    for k, o in enumerate(foot):
        a = k * 120
        move([o], (1.02 * math.sin(math.radians(-a)) * -1 * -1, 0.62, -1.02 * math.cos(math.radians(a))), (0, a, 0))
        A.append(o)
    prof = [(0.05, 1.28), (0.55, 1.24), (1.02, 1.36), (1.34, 1.66), (1.43, 2.00), (1.36, 2.32), (1.16, 2.52), (1.12, 2.62), (1.36, 2.70), (1.38, 2.80), (1.22, 2.82), (1.08, 2.76), (1.02, 2.5), (0.05, 2.2)]
    P = curve([(r, y, 0) for r, y in prof], 60)
    bm = bmesh.new()
    lathe(bm, [(max(0.02, q[0]), q[1]) for q in P], 72)
    A.append(mk("bowl", bm, br))
    bm = bmesh.new()
    for y, r, t in ((1.72, 1.385, 0.035), (2.24, 1.405, 0.035)):
        torus(bm, (0, y, 0), r, t, n=72, seg=8)
    for k in range(18):   # cloud scrolls between the bands
        a = k / 18 * math.tau
        c = Vector((1.44 * math.cos(a), 1.98, 1.44 * math.sin(a)))
        o, s = Vector((math.cos(a), 0, math.sin(a))), Vector((-math.sin(a), 0, math.cos(a)))
        pts = []
        for i in range(22):
            t = i / 21
            b = t * 8.6
            r = 0.17 * (1 - t * 0.82)
            pts.append(tuple(c + s * (r * math.cos(b) - 0.05) + Vector((0, 1, 0)) * r * math.sin(b)))
        N.tube(bm, pts, [0.030] * 22, segs=6)
    A.append(mk("bands", bm, gold, limit=8000))
    bm = bmesh.new()
    for sx in (-1, 1):   # upright ear handles
        pts = curve([(sx * 1.22, 2.55, -0.32), (sx * 1.62, 2.85, -0.36), (sx * 1.72, 3.35, -0.22), (sx * 1.72, 3.40, 0.22), (sx * 1.62, 2.85, 0.36), (sx * 1.22, 2.55, 0.32)], 40)
        N.tube(bm, pts, [0.095] * 40, segs=10, tip=False, amp=0.008)
    # lid: a pierced dome
    ribs = 12
    for k in range(ribs):
        a = k / ribs * math.tau
        pts = [(1.14 * math.cos(t) * math.cos(a), 2.84 + 0.66 * math.sin(t), 1.14 * math.cos(t) * math.sin(a)) for t in [i / 12 * 1.35 for i in range(13)]]
        N.tube(bm, pts, [0.062] * 13, segs=8, tip=False)
        for i in range(2):
            t0 = 0.30 + 0.42 * i
            am = a + math.pi / ribs
            r = 1.14 * math.cos(t0)
            c = Vector((r * math.cos(am), 2.84 + 0.66 * math.sin(t0), r * math.sin(am)))
            torus_pts = []
            s = Vector((-math.sin(am), 0, math.cos(am)))
            up = Vector((-math.sin(t0) * math.cos(am), math.cos(t0) * 0.7, -math.sin(t0) * math.sin(am))).normalized()
            for j in range(16):
                b = j / 16 * math.tau
                q = 0.62 * r * math.pi / ribs
                torus_pts.append(tuple(c + s * math.cos(b) * q + up * math.sin(b) * 0.135))
            N.tube(bm, torus_pts, [0.032] * 16, segs=7, closed=True)
    torus(bm, (0, 2.86, 0), 1.16, 0.075, n=64, seg=9)
    lathe(bm, [(0.02, 3.44), (0.36, 3.44), (0.42, 3.50), (0.34, 3.58), (0.02, 3.60)], 36)
    A.append(mk("lid", bm, br, limit=14000))
    kn = sculpt("knob", (-0.45, -0.05, -0.55), (0.45, 0.85, 0.65), 0.0175, lion_knob, gold, 3600)
    A += move([kn], (0, 3.58, 0), (0, 0, 0), 1.08)
    bm = bmesh.new()
    ash = [(0.02, 2.62), (0.5, 2.60), (0.98, 2.52), (1.05, 2.48)]
    lathe(bm, ash, 40, lambda a, r, y: r)
    A.append(mk("ash", bm, m_bone("Ash", ((0.10, 0.10, 0.10), (0.24, 0.235, 0.23), (0.40, 0.39, 0.38)), 3)))
    B = []
    st = m_mossy("Plinth", moss=0.5, sc=1.4)
    bm = bmesh.new()   # the square stone it stands on
    box(bm, (0, 0.16, 0), (1.50, 0.20, 1.50), bev=0.07, seg=3)
    box(bm, (0, 0.46, 0), (1.28, 0.14, 1.28), bev=0.05, seg=3)
    bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if e.calc_length() > 0.5], cuts=5, use_grid_fill=True)
    for v in bm.verts:
        v.co += Vector((nz(*(v.co * 2)), nz(*(v.co * 2 + Vector((7, 0, 0)))), nz(*(v.co * 2 + Vector((0, 7, 0)))))) * 0.035
    B.append(mk("plinth", bm, st))
    return finish("SK_Kiri", {"a": {"Censer": A + B}}, cam_dir=(0.45, 1.0, 0.22))


def ice_spear(p):
    """needles of black-blue ice frozen together; point up (the game turns it over)"""
    d = None
    rs = np.random.default_rng(5)
    for (bx, bz, tx, ty, tz, r) in ((0, 0, 0.0, 4.15, 0.0, 0.66), (0.55, 0.15, 1.05, 2.75, 0.30, 0.40), (-0.50, 0.32, -0.95, 2.35, 0.72, 0.38), (0.10, -0.60, 0.22, 2.55, -1.12, 0.38), (-0.45, -0.38, -1.15, 1.75, -0.92, 0.32), (0.45, 0.62, 0.85, 1.65, 1.25, 0.30), (0.70, -0.42, 1.55, 1.35, -0.82, 0.26), (-0.65, 0.05, -1.60, 1.20, 0.10, 0.25)):
        a, b = Vector((bx, 0.45, bz)), Vector((tx, ty, tz))
        ax = (b - a).normalized()
        s1 = ax.cross(Vector((0.1, 0, 1))).normalized()
        s2 = ax.cross(s1)
        L = (b - a).length
        ox, oy, oz = p.X - a.x, p.Y - a.y, p.Z - a.z
        t = ox * ax.x + oy * ax.y + oz * ax.z
        u, v = ox * s1.x + oy * s1.y + oz * s1.z, ox * s2.x + oy * s2.y + oz * s2.z
        w = np.where(t > 0, np.clip(1 - t / L, 0, 1) ** 0.72, np.clip(1 + t / 0.55, 0, 1))
        e, ph = None, rs.uniform(0, 1)
        for k in range(6):
            an = (k + ph) / 6 * math.tau
            f = u * math.cos(an) + v * math.sin(an) - r * rs.uniform(0.82, 1.0) * w
            e = f if e is None else np.maximum(e, f)
        e = np.maximum(e * 0.9, np.maximum(t - L, -t - 0.5))
        d = e if d is None else np.minimum(d, e)
    core = ell(p, (0, 0.52, 0), (0.95, 0.46, 0.90)) + 0.16 * vnoise(p, 2.6, 9)
    d = smin(d, core, 0.06)
    return d + fbm(p, 3.0, 19, 3) * 0.022


def build_hisame():
    N.clear()
    A = [sculpt("ice", (-1.85, -0.05, -1.85), (1.85, 4.25, 1.85), 0.032, ice_spear, m_ice("Ice"), 6400, 0)]
    return finish("SK_Hisame", {"a": {"Ice": A}}, cam_dir=(0.4, 1.0, 0.16))


def build_suikyo():
    N.clear()
    random.seed(24)
    silver, br = V2("MoonSilver"), V2("AntiqueBronze")
    st = m_mossy("PoolStone", ((0.055, 0.055, 0.056), (0.145, 0.143, 0.138), (0.30, 0.295, 0.28)), moss=0.62, sc=1.1)
    M = []
    cy, tilt = 1.62, -12
    R = 1.10

    def petal(a, r, y):
        return r * (1 + 0.075 * abs(math.cos(a * 4)) ** 0.7)
    bm = bmesh.new()   # the eight-lobed mirror: polished face to the front, cast back
    pf = [(0.02, 0.055), (R * 0.80, 0.055), (R * 0.84, 0.095), (R * 0.90, 0.115), (R * 0.96, 0.095), (R, 0.04), (R, -0.05), (R * 0.95, -0.10), (R * 0.72, -0.075), (R * 0.68, -0.12), (R * 0.40, -0.09), (R * 0.36, -0.14), (0.20, -0.12), (0.17, -0.24), (0.02, -0.26)]
    rows = []
    for r, z in pf:
        rows.append([((petal(a, r, 0) if r > R * 0.82 else r) * math.cos(a), (petal(a, r, 0) if r > R * 0.82 else r) * math.sin(a), -z) for a in [k / 96 * math.tau for k in range(96)]])
    loft(bm, rows)
    M.append(mk("mirror", bm, silver))
    bm = bmesh.new()
    for k in range(8):   # clouds and beads in the rim
        a = k / 8 * math.tau + math.pi / 8
        ball(bm, (R * 0.92 * math.cos(a), R * 0.92 * math.sin(a), -0.12), 0.055, 12, 8)
        for j in range(2):
            pts = []
            for i in range(18):
                t = i / 17
                b = a + (0.10 + 0.20 * j) * (1 if j else -1) + 0.0
                rr = 0.075 * (1 - t * 0.75)
                c = Vector((R * 0.90 * math.cos(b), R * 0.90 * math.sin(b), -0.125))
                pts.append((c.x + rr * math.cos(t * 7), c.y + rr * math.sin(t * 7), c.z))
            N.tube(bm, pts, [0.014] * 18, segs=5)
    M.append(mk("relief", bm, silver))
    M = move(M, (0, cy, 0), (tilt, 0, 0))
    bm = bmesh.new()   # bronze wave stand
    for sx in (-1, 1):
        N.tube(bm, curve([(sx * 1.25, 0.10, 0.10), (sx * 1.38, 0.62, 0.05), (sx * 1.10, 1.02, -0.02), (sx * 0.72, 0.92, -0.10), (sx * 0.62, 0.62, -0.10), (sx * 0.82, 0.52, -0.10)], 34), [0.15 * (1 - (i / 33) ** 2 * 0.72) for i in range(34)], segs=12, tip=True, amp=0.01)
        N.tube(bm, curve([(sx * 1.30, 0.35, 0.10), (sx * 1.62, 0.55, 0.12), (sx * 1.72, 0.85, 0.10), (sx * 1.55, 0.98, 0.08), (sx * 1.46, 0.84, 0.08)], 24), [0.10 * (1 - (i / 23) ** 2 * 0.7) for i in range(24)], segs=10, tip=True)
    N.tube(bm, curve([(-1.25, 0.16, 0.08), (0, 0.32, -0.02), (1.25, 0.16, 0.08)], 20), [0.13] * 20, segs=12, tip=False)
    N.tube(bm, curve([(0, 0.30, 0.35), (0, 0.95, 0.30), (0, 1.45, 0.16)], 12), [0.09] * 12, segs=10, tip=False)
    M.append(mk("stand", bm, br))
    B = []
    rnd = random.Random(6)
    bm = bmesh.new()   # the pool and its stones
    lathe(bm, [(0.02, 0.10), (0.9, 0.10), (1.8, 0.10), (2.38, 0.09), (2.45, -0.2)], 72, lambda a, r, y: r * (1 + 0.05 * math.sin(a * 3 + 1) * (r / 2.4)))
    wm, g, b_ = _new_mat("PoolWater")
    n = g.noise(1.1, 6, 0.55, 0.9)
    f_ = g.noise(7, 5, 0.6, 1.5)
    wc = g.ramp(n, [(0.25, (0.012, 0.040, 0.046)), (0.55, (0.030, 0.085, 0.090)), (0.85, (0.085, 0.17, 0.165))])
    wc = g.mix(g.math('MULTIPLY', g.crevice(0.6), 0.7), wc, (0.030, 0.040, 0.022))
    MV._finish(g, b_, wc, g.mr(f_, 0.2, 0.8, 0.04, 0.12), 0.0, g.math('ADD', n, g.math('MULTIPLY', f_, 0.3)), 0.22, 0.02)
    B.append(mk("water", bm, wm))
    bm = bmesh.new()
    for k in range(19):
        a = k / 19 * math.tau + rnd.uniform(-0.08, 0.08)
        r = 2.42 * (1 + 0.05 * math.sin(a * 3 + 1)) + rnd.uniform(-0.05, 0.12)
        s = rnd.uniform(0.30, 0.52)
        N.blob(bm, (r * math.cos(a), s * 0.32, r * math.sin(a)), (s * rnd.uniform(0.9, 1.2), s * rnd.uniform(0.65, 0.95), s * rnd.uniform(0.85, 1.15)), 3, 0.18, k)
    for k in range(16):
        a, r = rnd.uniform(0, math.tau), rnd.uniform(2.55, 2.85)
        s = rnd.uniform(0.09, 0.18)
        N.blob(bm, (r * math.cos(a), s * 0.5, r * math.sin(a)), (s, s * 0.8, s), 2, 0.2, 50 + k)
    B.append(mk("stones", bm, st, limit=12000))
    bm = bmesh.new()
    for k in range(5):   # lily pads and one closed lotus
        a, r = rnd.uniform(0.3, 2.6) + (math.pi if k % 2 else 0), rnd.uniform(1.65, 2.05)
        s = rnd.uniform(0.18, 0.30)
        c = Vector((r * math.cos(a), 0.125 + 0.004 * k, r * math.sin(a)))
        plate(bm, 7, 26, lambda u, v, c=c, s=s, a=a: (c.x + s * u * math.cos(a + 0.18 + v * (math.tau - 0.36)), c.y + 0.025 * u * u, c.z + s * u * math.sin(a + 0.18 + v * (math.tau - 0.36))), 0.012)
    B.append(mk("lily", bm, m_mossy("Lily", ((0.020, 0.045, 0.016), (0.050, 0.110, 0.036), (0.120, 0.200, 0.070)), moss=0, sc=2)))
    return finish("SK_Suikyo", {"a": {"Mirror": M}, "b": {"Pool": B}}, cam_dir=(0.35, 1.0, 0.34))


def dragon_head(p):
    """river dragon, snout to -Z, neck leaves at +Z; about 3.4 long"""
    q = p.mirror()
    d = ell(q, (0, 0.10, 0.45), (0.78, 0.66, 0.92))
    d = smin(d, chain(p, [(0, 0.10, -0.15), (0, 0.02, -0.95), (0, 0.00, -1.75)], [0.60, 0.44, 0.34], 0.2, flat=(0.95, 1.25, 1)), 0.22)
    d = smin(d, ell(q, (0.20, 0.17, -1.95), (0.21, 0.17, 0.22)), 0.08)
    d = cut(d, ell(q, (0.21, 0.19, -2.12), (0.08, 0.075, 0.12)), 0.03)
    d = smin(d, chain(q, [(0.20, 0.46, -0.52), (0.46, 0.62, -0.50), (0.72, 0.60, -0.10), (0.92, 0.72, 0.42)], [0.13, 0.17, 0.13, 0.03], 0.06), 0.07)
    d = cut(d, ell(q, (0.46, 0.38, -0.50), (0.22, 0.145, 0.24), (0, 0, 14)), 0.035)
    d = smin(d, ell(q, (0.62, -0.02, -0.05), (0.32, 0.30, 0.42)), 0.12)
    for i in range(3):
        z = -1.55 + i * 0.30
        d = cut(d, chain(q, [(0.02, 0.38 + 0.05 * i, z), (0.24, 0.34 + 0.05 * i, z - 0.04), (0.42, 0.16, z + 0.04)], [0.018, 0.028, 0.012]), 0.03)
    d = smin(d, chain(q, [(0, -0.18, -1.98), (0.28, -0.18, -1.78), (0.42, -0.18, -1.0), (0.56, -0.26, -0.20)], [0.10, 0.11, 0.10, 0.08], 0.04), 0.05)
    jw = chain(q, [(0, -0.86, -1.55), (0.22, -0.84, -1.40), (0.38, -0.68, -0.70), (0.52, -0.34, 0.15)], [0.15, 0.155, 0.16, 0.20], 0.08)
    jw = smin(jw, ell(q, (0, -0.86, -0.85), (0.34, 0.13, 0.85)), 0.08)
    d = smin(d, jw, 0.08)
    d = cut(d, chain(p, [(0, -0.48, -1.9), (0, -0.46, -0.9), (0, -0.32, -0.05)], [0.27, 0.29, 0.14], 0.08, flat=(0.80, 1, 1)), 0.05)
    d = smin(d, chain(p, [(0, -0.52, 0.0), (0, -0.62, -0.8), (0, -0.46, -1.45)], [0.18, 0.15, 0.05], 0.05, flat=(0.75, 1.5, 1)), 0.03)
    ear = chain(q, [(0.70, 0.36, 0.55), (1.05, 0.46, 0.92), (1.30, 0.62, 1.32)], [0.15, 0.13, 0.02], 0.04, flat=(1, 1.7, 1))
    d = smin(d, ear, 0.06)
    d = smin(d, chain(p, [(0, 0.05, 0.9), (0, -0.05, 1.6)], [0.66, 0.60], 0.2), 0.2)
    return d + fbm(p, 3.0, 63, 3) * 0.018


def build_mizuchi():
    N.clear()
    random.seed(83)
    sc = m_scales("River")
    A = []
    spine = curve([(0.6, -0.9, 8.6), (-0.9, 0.5, 7.0), (-1.35, 1.8, 5.0), (0.2, 1.5, 3.4), (1.45, 0.9, 1.8), (1.0, 2.6, 0.5), (-0.35, 4.7, 0.6), (-0.35, 6.4, 0.3), (0, 7.05, -0.9)], 150)
    rr = []
    for i in range(150):
        t = i / 149
        rr.append((0.20 + 0.86 * math.sin(min(1, t * 1.35) * math.pi / 2) ** 0.8) * (1 - 0.22 * max(0, t - 0.7) / 0.3))
    bm = bmesh.new()
    snake(bm, spine, rr, seg=46)
    A.append(mk("body", bm, sc))
    hs = 1.36
    hd = sculpt("head", (-1.45, -1.15, -2.35), (1.45, 1.05, 1.95), 0.0235, dragon_head, sc, 13500)
    attr_from_curve(hd, [(0, -0.02 + 0.0 * i, -2.3 + i * 0.1) for i in range(44)])
    H_ = [hd]
    ey = m_eye("MzEye", iris=(0.55, 0.42, 0.08), white=(0.60, 0.56, 0.38), slit=True, ring=(0.55, 0.95), veins=0.5)
    for sx in (-1, 1):
        H_.append(eye(f"e{sx}", (sx * 0.44, 0.37, -0.42), 0.155, ey))
    horn = m_bone("Antler", ((0.10, 0.075, 0.05), (0.36, 0.28, 0.18), (0.66, 0.57, 0.42)), 1.6)
    bm = bmesh.new()
    for sx in (-1, 1):
        P = curve([(sx * 0.36, 0.60, 0.35), (sx * 0.62, 1.20, 0.85), (sx * 1.02, 1.62, 1.55), (sx * 1.05, 2.20, 2.25)], 30)
        N.tube(bm, P, [(0.135 * (1 - i / 29) ** 0.7 + 0.012) * (1 + 0.08 * nz(i, 1, 0)) for i in range(30)], segs=12, tip=True, amp=0.010, seed=1)
        for (k, d_) in ((9, (0.10, 0.62, -0.25)), (17, (0.55, 0.45, 0.12)), (22, (-0.18, 0.50, -0.15))):
            b0 = Vector(P[k])
            e = b0 + Vector((sx * d_[0], d_[1], d_[2]))
            N.tube(bm, curve([tuple(b0), tuple(b0.lerp(e, 0.5) + Vector((sx * 0.08, -0.03, 0))), tuple(e)], 12), [0.080 * (1 - i / 11) ** 0.7 + 0.010 for i in range(12)], segs=9, tip=True, seed=k)
    fang = m_bone("MzFang", ((0.22, 0.15, 0.08), (0.52, 0.44, 0.30), (0.78, 0.72, 0.58)), 2.0)
    bt = bmesh.new()
    for sx in (-1, 1):
        tooth(bt, (sx * 0.27, -0.22, -1.72), (sx * 0.29, -0.62, -1.84), 0.070, seed=1)
        tooth(bt, (sx * 0.23, -0.72, -1.46), (sx * 0.25, -0.36, -1.60), 0.062, seed=2)
        for i in range(8):
            t = i / 7
            tooth(bt, (sx * (0.36 + 0.14 * t), -0.24, -1.5 + 1.15 * t), (sx * (0.36 + 0.14 * t), -0.42, -1.53 + 1.15 * t), 0.042, seg=7, seed=3 + i)
            tooth(bt, (sx * (0.27 + 0.16 * t), -0.68 + 0.14 * t, -1.25 + 1.05 * t), (sx * (0.27 + 0.16 * t), -0.50 + 0.12 * t, -1.29 + 1.05 * t), 0.038, seg=7, seed=20 + i)
    H_ += [mk("horns", bm, horn), mk("fangs", bt, fang)]
    fin = m_hair("Mane", ((0.020, 0.065, 0.070), (0.10, 0.24, 0.23), (0.42, 0.58, 0.50)))
    bm = bmesh.new()
    for sx in (-1, 1):   # barbels
        N.tube(bm, curve([(sx * 0.34, 0.02, -1.95), (sx * 0.85, 0.28, -2.45), (sx * 1.45, -0.10, -2.10), (sx * 1.95, -0.55, -1.20), (sx * 1.85, -0.30, -0.40)], 32), [0.055 * (1 - i / 31) + 0.007 for i in range(32)], segs=8, tip=True)
        tuft(bm, lambda t, r, sx=sx: ((sx * (0.62 + 0.10 * r.random()), 0.45 - 1.05 * t, 0.70 + 0.15 * r.random()), (sx * 0.9, 0.1, 0.7)), 30, 1.35, 0.055, 5 + sx, droop=(sx * 0.10, -0.15, 0.85), spread=0.14)
    tuft(bm, lambda t, r: ((-0.45 + 0.9 * t, 0.62 + 0.12 * math.sin(math.pi * t), 0.55 + 0.25 * r.random()), (t - 0.5, 1.0, 0.5)), 40, 1.5, 0.060, 11, droop=(0, 0.12, 0.90), spread=0.14)
    tuft(bm, lambda t, r: ((-0.24 + 0.48 * t, -0.95, -1.25 + 0.5 * r.random()), (0, -1.0, 0.1)), 22, 0.75, 0.034, 12, droop=(0, -0.7, 0.35), spread=0.12)
    H_.append(mk("mane", bm, fin, limit=8500))
    move(H_, (0, 7.05, -1.55), (-10, 0, 0), hs)
    B = []
    bm = bmesh.new()   # the crest down the back: swept fins
    for i in range(6, 142, 3):
        a, c, e = Vector(spine[i - 1]), Vector(spine[i]), Vector(spine[min(149, i + 1)])
        t = (e - a).normalized()
        up = (Vector((0, 1, 0)) - t * t.y)
        up = (up if up.length > 0.05 else Vector((0, 0, 1))).normalized()
        s = t.cross(up)
        L = 0.55 + 0.75 * math.sin(math.pi * min(1, i / 120))
        r = rr[i]
        plate(bm, 7, 6, lambda u, v, c=c, t=t, up=up, s=s, L=L, r=r: tuple(c + up * (r * 0.92 + u * L) - t * (0.18 + 0.75 * L * u ** 1.4) + t * ((v - 0.5) * 0.52 * (1 - u) ** 0.8) + s * 0.05 * math.sin(u * 5 + v * 3)), 0.035)
    B.append(mk("crest", bm, fin, limit=9000))
    bm = bmesh.new()   # forelegs with claws
    clw = bmesh.new()
    lay = bm.verts.layers.float_vector.new("body")
    for sx, at in ((-1, 104), (1, 98)):
        b0 = Vector(spine[at])
        P = curve([tuple(b0 + Vector((sx * 0.45, 0, -0.1))), tuple(b0 + Vector((sx * 1.55, -0.35, -0.25))), tuple(b0 + Vector((sx * 1.75, -0.95, -1.35))), tuple(b0 + Vector((sx * 1.65, -1.05, -1.95)))], 26)
        snake(bm, P, [0.42 - 0.20 * math.sin(min(1, i / 20) * math.pi / 2) for i in range(26)], seg=18)
        w = Vector(P[-1])
        for k in range(4):
            an = math.radians(-45 + 30 * k)
            dr = Vector((math.sin(an), -0.10, -math.cos(an))) if k < 3 else Vector((-sx * 0.6, -0.3, 0.6))
            Q = curve([tuple(w), tuple(w + dr * 0.42 + Vector((0, 0.14, 0))), tuple(w + dr * 0.78 + Vector((0, -0.08, 0)))], 9)
            snake(bm, Q, [0.15, 0.145, 0.14, 0.13, 0.13, 0.125, 0.12, 0.11, 0.10], seg=10)
            tooth(clw, Q[-1], tuple(Vector(Q[-1]) + dr * 0.42 + Vector((0, -0.30, 0))), 0.095, seed=k)
    B.append(mk("legs", bm, sc))
    B.append(mk("claws", clw, fang))
    C = []

    def wave(p):   # the flood it rides on
        a = np.arctan2(p.Z - 2.2, p.X)
        r = np.sqrt((p.X / 3.1) ** 2 + ((p.Z - 2.2) / 5.2) ** 2 + 1e-6)
        top = 1.55 * np.exp(-((r - 0.92) / 0.20) ** 2) * (0.75 + 0.35 * np.sin(a * 5 + 2 * vnoise(p, 0.5, 2))) * np.clip(1.15 - 0.10 * (p.Z - 2.2), 0.4, 1.7) + 0.42 * np.clip(1.15 - r, 0, 1)
        top = top + 0.16 * np.sin(p.Z * 2.7 + p.X * 1.3 + 2 * vnoise(p, 0.8, 5)) * np.clip(1.2 - r, 0, 1)
        d = (p.Y - top) * 0.55
        d = np.maximum(d, (r - 1.18) * 1.4)
        d = np.maximum(d, -p.Y - 0.35)
        return d + fbm(p, 1.7, 6, 4) * 0.09
    w_, g, b = _new_mat("Flood")
    n1 = g.noise(1.2, 8, 0.66, 1.2)
    z = g.N.new("ShaderNodeSeparateXYZ")
    g.link(g.obj, z.inputs[0])
    foam = g.math('MAXIMUM', g.mr(g.math('ADD', g.math('MULTIPLY', z.outputs["Z"], 0.30), g.math('MULTIPLY', n1, 0.8)), 0.62, 0.86), g.math('MULTIPLY', g.edges(0.52, 0.58), 0.8))
    foam = g.math('MULTIPLY', foam, g.mr(g.voronoi(5.5, 'DISTANCE_TO_EDGE', vec=g.mapping(scale=(1, 1, 1))), 0.26, 0.02, 0.35, 1.0))
    col = g.ramp(n1, [(0.25, (0.014, 0.060, 0.075)), (0.55, (0.040, 0.135, 0.150)), (0.85, (0.12, 0.27, 0.28))])
    col = g.mix(foam, col, (0.72, 0.80, 0.80))
    MV._finish(g, b, col, g.fmix(foam, 0.10, 0.75), 0.0, g.math('ADD', n1, g.math('MULTIPLY', foam, 0.5)), 0.6, 0.05)
    C.append(sculpt("wave", (-4.1, -0.45, -4.4), (4.1, 3.4, 8.9), 0.085, wave, w_, 11000))
    return finish("SK_Mizuchi", {"a": {"Body": A + B}, "b": {"Head": H_}, "c": {"Flood": C}}, cam_dir=(0.75, 1.0, 0.25), scale=0.92)


# =================================================================== METAL
def build_yaiba():
    """one forged kunai, point to -Z; the cast throws a fan of them"""
    N.clear()
    random.seed(6)
    st, iron, cord = V2("DamascusSteel"), V2("ForgedIron"), V2("CrimsonCord")

    def blade(p):
        t = np.clip((-p.Z + 0.1) / 3.0, 0, 1)
        w = 0.62 * np.where(t < 0.28, 0.42 + 0.58 * np.sin(t / 0.28 * math.pi / 2), np.clip((1 - t) / 0.72, 0, 1) ** 0.86)
        h = 0.20 * np.clip(1 - np.abs(p.X) / np.maximum(w, 0.02), 0, 1) ** 0.85 * np.clip((1 - t) * 6, 0, 1) ** 0.4 + 0.012
        d = np.maximum(np.abs(p.X) - w, np.abs(p.Y) - h)
        d = np.maximum(d * 0.7, np.maximum(-p.Z - 2.95, p.Z + 0.05))
        d = cut(d, cap(p, (0, 0.17, -0.45), (0, 0.10, -1.75), 0.055, 0.02), 0.02)
        d = cut(d, cap(p, (0, -0.17, -0.45), (0, -0.10, -1.75), 0.055, 0.02), 0.02)
        return d + fbm(p, 4, 3, 3) * 0.006
    A = [sculpt("blade", (-0.72, -0.28, -3.05), (0.72, 0.28, 0.12), 0.0175, blade, st, 6500, 0)]
    bm = bmesh.new()
    cyl(bm, (0, 0, -0.10), (0, 0, 2.05), 0.135, 0.12, 16, 8)
    lathe_rows = [ring_pts((0, 0, -0.12 + 0.05 * i), 0.24 - 0.02 * abs(i - 2), 24, 'z') for i in range(5)]
    loft(bm, lathe_rows)
    torus(bm, (0, 0, 2.38), 0.34, 0.085, axis='x', n=40, seg=12)
    A.append(mk("tang", bm, iron))
    bm = bmesh.new()
    for i in range(22):
        torus(bm, (0, 0, 0.16 + i * 0.083), 0.170, 0.050, axis='z', n=20, seg=7)
    for s in (-1, 1):
        N.tube(bm, curve([(0, 0.18 * s, 1.95), (0.22 * s, 0.05, 2.45), (0.42 * s, -0.25, 3.0), (0.30 * s, -0.10, 3.6)], 20), [0.045] * 20, segs=6)
    A.append(mk("wrap", bm, cord))
    bm = bmesh.new()
    ofuda(bm, (0, 0.10, 2.62), 0.36, 1.15, (78, 0, 0), 0.4, 2)
    A.append(mk("tag", bm, m_paper("YTag", (("ofuda_ink.png", 0, -0.5, 0.36, 1.1),), burn=0.6)))
    return finish("SK_Yaiba", {"a": {"Kunai": A}}, cam_dir=(1.0, 0.55, 0.55))


def vajra_prong(p):
    """one curved claw of the gokosho, root at the origin, along +Y"""
    d = chain(p, [(0, 0, 0), (0.42, 0.22, 0), (0.62, 0.72, 0), (0.50, 1.28, 0), (0.12, 1.72, 0)], [0.17, 0.165, 0.15, 0.125, 0.02], 0.08, flat=(1, 1, 1.15))
    d = smin(d, chain(p, [(0.42, 0.22, 0), (0.70, 0.06, 0), (0.86, 0.20, 0), (0.78, 0.34, 0)], [0.10, 0.085, 0.06, 0.02], 0.04), 0.06)
    d = smin(d, chain(p, [(0.62, 0.72, 0), (0.88, 0.86, 0), (0.96, 1.10, 0)], [0.09, 0.07, 0.012], 0.04), 0.06)
    return d + fbm(p, 4, 8, 3) * 0.008


def build_inazuma():
    N.clear()
    random.seed(77)
    br, gold = V2("MirrorBronze"), V2("SacredGold")
    lac = m_lacquer("DrumRed", (0.34, 0.030, 0.020), chip=0.7, rough=(0.2, 0.4))
    A = []
    prongs = []
    for k in range(4):
        o = sculpt("pr%d" % k, (-0.30, -0.25, -0.28), (1.10, 1.85, 0.28), 0.0185, vajra_prong, br, 2300)
        prongs.append(move([o], (0, 3.35, 0), (0, 45 + 90 * k, 0))[0])
    A += prongs
    bm = bmesh.new()   # grip, lotus collars, centre spike
    prof = [(0.02, -0.55), (0.10, -0.2), (0.20, 0.35), (0.30, 0.80), (0.22, 1.05), (0.24, 1.30), (0.44, 1.52), (0.28, 1.72), (0.24, 1.95), (0.36, 2.20), (0.38, 2.40), (0.36, 2.60), (0.24, 2.85), (0.28, 3.05), (0.46, 3.22), (0.30, 3.42), (0.22, 3.70), (0.24, 4.2), (0.14, 4.85), (0.02, 5.35)]
    P = curve([(r, y, 0) for r, y in prof], 90)
    lathe(bm, [(max(0.015, q[0]), q[1]) for q in P], 40, lambda a, r, y: r * (1 + (0.06 * math.cos(4 * a) if y > 3.45 or y < 1.2 else 0)))
    A.append(mk("shaft", bm, br))
    bm = bmesh.new()
    for y, r in ((1.52, 0.42), (3.22, 0.44)):
        for k in range(12):
            a = k / 12 * math.tau
            for s in (-1, 1):
                N.blob(bm, (r * math.cos(a), y + s * 0.11, r * math.sin(a)), (0.10, 0.13, 0.10), 2, 0.02, k)
        torus(bm, (0, y, 0), r + 0.03, 0.045, n=40, seg=8)
    for k in range(4):   # demon-eye bosses on the grip
        a = k / 4 * math.tau
        ball(bm, (0.36 * math.cos(a), 2.40, 0.36 * math.sin(a)), 0.135, 16, 12)
    A.append(mk("lotus", bm, gold, limit=8000))
    B = []
    # Raijin's ring of thunder drums behind it
    cy, R = 3.05, 2.05
    bm = bmesh.new()
    torus(bm, (0, cy, 0.62), R, 0.075, axis='z', n=80, seg=10)
    for sx in (-1, 1):
        N.tube(bm, curve([(sx * 1.45, 1.60, 0.62), (sx * 0.90, 0.75, 0.55), (sx * 0.30, 0.05, 0.30)], 16), [0.085] * 16, segs=10, tip=False)
    B.append(mk("hoop", bm, V2("ForgedIron")))
    bd, bh, bs = bmesh.new(), bmesh.new(), bmesh.new()
    for k in range(7):
        a = math.radians(-32 + k * (244 / 6))
        c = Vector((R * math.cos(a), cy + R * math.sin(a), 0.62))
        r = 0.42
        loft(bd, [[tuple(c + Vector(((r + 0.07 * math.sin(math.pi * i / 6)) * math.cos(b), (r + 0.07 * math.sin(math.pi * i / 6)) * math.sin(b), -0.34 + 0.68 * i / 6))) for b in [j / 30 * math.tau for j in range(30)]] for i in range(7)])
        for s in (-1, 1):
            loft(bh, [[tuple(c + Vector((rr * math.cos(b), rr * math.sin(b), s * (0.345 + 0.02 * (1 - rr / r))))) for b in [j / 30 * math.tau for j in range(30)]] for rr in (r + 0.01, r * 0.66, r * 0.33, 0.02)])
            for j in range(14):
                b = j / 14 * math.tau
                ball(bs, tuple(c + Vector(((r + 0.02) * math.cos(b), (r + 0.02) * math.sin(b), s * 0.29))), 0.032, 7, 5)
    hide, g, b_ = _new_mat("DrumHide")
    n = g.noise(2.6, 8, 0.64, 0.6)
    col = g.ramp(n, [(0.25, (0.30, 0.22, 0.13)), (0.55, (0.54, 0.43, 0.28)), (0.85, (0.70, 0.60, 0.44))])
    ink = None
    for k in range(7):
        a = math.radians(-32 + k * (244 / 6))
        i_, _, _ = mask_img(g, "tomoe.png", R * math.cos(a), cy + R * math.sin(a), 0.78, 0.78)
        ink = i_ if ink is None else g.math('MAXIMUM', ink, i_)
    col = g.mix(g.math('MULTIPLY', ink, 0.92), col, (0.020, 0.015, 0.015))
    col = g.mix(g.math('MULTIPLY', g.crevice(0.25), 0.8), col, (0.06, 0.035, 0.02))
    MV._finish(g, b_, col, 0.62, 0.0, n, 0.3, 0.02)
    B += [mk("drums", bd, lac), mk("hides", bh, hide), mk("studs", bs, gold)]
    rnd = random.Random(4)
    bm = bmesh.new()
    for k in range(11):
        a = k / 11 * math.tau + rnd.uniform(-0.15, 0.15)
        r = rnd.uniform(1.05, 1.9)
        slab(bm, (r * math.cos(a), 0.10 + 0.08 * rnd.random(), r * math.sin(a)), rnd.uniform(0.42, 0.75), 0.28, rnd.uniform(0.36, 0.6), (rnd.uniform(14, 32) * math.sin(a), 0, -rnd.uniform(14, 32) * math.cos(a)), k + 90)
    for k in range(12):
        a, r = rnd.uniform(0, math.tau), rnd.uniform(0.3, 2.2)
        N.blob(bm, (r * math.cos(a), 0.06, r * math.sin(a)), (rnd.uniform(0.08, 0.2),) * 3, 1, 0.35, k)
    B.append(mk("street", bm, V2("Asphalt"), smooth=False, limit=5000))
    return finish("SK_Inazuma", {"a": {"Vajra": A}, "b": {"Drums": B}}, cam_dir=(0.35, 1.0, 0.14))


def build_kanashibari():
    N.clear()
    random.seed(35)
    iron, br, cord = V2("ForgedIron"), V2("AntiqueBronze"), V2("CrimsonCord")
    A = []
    bm = bmesh.new()   # a great iron stake with a hammered head
    rows = []
    for i in range(24):
        t = i / 23
        y = -0.5 + 3.75 * t
        r = 0.17 + 0.15 * t
        if t > 0.90:
            r = 0.32 + 0.13 * math.sin((t - 0.90) / 0.10 * math.pi)
        rows.append([(r * (abs(math.cos(a)) ** 0.5) * math.copysign(1, math.cos(a)) * (1 + 0.02 * nz(i, math.cos(a) * 2, 1)), y, r * (abs(math.sin(a)) ** 0.5) * math.copysign(1, math.sin(a))) for a in [k / 32 * math.tau + 0.05 for k in range(32)]])
    loft(bm, rows)
    torus(bm, (0, 1.95, 0), 0.62, 0.115, n=44, seg=12)   # the ring all chains run to
    for a in (0.5, 0.5 + math.pi):
        box(bm, (0.40 * math.cos(a), 1.95, 0.40 * math.sin(a)), (0.18, 0.09, 0.10), rot=(0, -math.degrees(a), 0), bev=0.03)
    A.append(mk("stake", bm, iron))
    bm = bmesh.new()
    rnd = random.Random(9)
    for k in range(6):
        a = k / 6 * math.tau + 0.2
        P = curve([(0.70 * math.cos(a), 1.92, 0.70 * math.sin(a)), (1.10 * math.cos(a + 0.06), 1.35, 1.10 * math.sin(a + 0.06)), (1.55 * math.cos(a + 0.03), 0.55, 1.55 * math.sin(a + 0.03)), (1.80 * math.cos(a), -0.12, 1.80 * math.sin(a))], 30)
        chain_links(bm, P, 0.062, 0.34, seg=8, n=16)
    for w in range(2):   # and round the stake
        P = [((0.36 + 0.03 * w) * math.cos(t), 0.55 + 0.42 * w + 0.20 * t / math.tau, (0.36 + 0.03 * w) * math.sin(t)) for t in [i / 26 * math.tau * 1.15 for i in range(27)]]
        chain_links(bm, P, 0.055, 0.30, seg=7, n=14)
    B = [mk("chains", bm, iron, limit=18000)]
    bm = bmesh.new()   # an old sea-chest lock
    c = Vector((0, 1.28, -0.66))
    box(bm, tuple(c), (0.42, 0.40, 0.17), bev=0.07, seg=4)
    N.tube(bm, curve([tuple(c + Vector((-0.25, 0.34, 0))), tuple(c + Vector((-0.25, 0.70, 0.02))), tuple(c + Vector((0, 0.88, 0.05))), tuple(c + Vector((0.25, 0.70, 0.02))), tuple(c + Vector((0.25, 0.34, 0)))], 26), [0.075] * 26, segs=12, tip=False)
    for sx in (-1, 1):
        for sy in (-1, 1):
            ball(bm, tuple(c + Vector((sx * 0.33, sy * 0.30, -0.17))), 0.05, 10, 7)
    loft(bm, [ring_pts(tuple(c + Vector((0, -0.04, -0.17 - 0.03 * i))), 0.165 - 0.05 * i, 26, 'z') for i in range(3)])
    for i in range(2):
        torus(bm, tuple(c + Vector((0, -0.04, -0.18))), 0.24 + 0.06 * i, 0.020, axis='z', n=34, seg=7)
    A.append(mk("lock", bm, br))
    bm = bmesh.new()
    box(bm, tuple(c + Vector((0, -0.06, -0.215))), (0.022, 0.07, 0.02), bev=0.006)
    A.append(mk("key", bm, V2("HollowVoid")))
    bm = bmesh.new()
    pm = m_paper("KFuda", (("ofuda_ink.png", 0, 2.42, 0.44, 1.25),), burn=0.6)
    ofuda(bm, (0, 3.06, -0.36), 0.44, 1.28, (0, 0, 3), 0.25, 1)
    ofuda(bm, (0.36, 2.92, 0.02), 0.40, 1.10, (0, -90, -4), 0.3, 3)
    ofuda(bm, (-0.36, 2.98, 0.02), 0.40, 1.15, (0, 90, 5), 0.3, 5)
    A.append(mk("fuda", bm, pm))
    bm = bmesh.new()
    for k in range(4):
        torus(bm, (0, 2.62 + 0.07 * k, 0), 0.375, 0.040, n=36, seg=7)
    A.append(mk("cord", bm, cord))
    bm = bmesh.new()
    for k in range(9):
        a = k / 9 * math.tau + rnd.uniform(-0.15, 0.15)
        r = rnd.uniform(0.55, 1.35)
        slab(bm, (r * math.cos(a), 0.06, r * math.sin(a)), rnd.uniform(0.30, 0.52), 0.22, rnd.uniform(0.28, 0.44), (rnd.uniform(10, 26) * math.sin(a), 0, -rnd.uniform(10, 26) * math.cos(a)), k + 130)
    B.append(mk("street", bm, V2("Asphalt"), smooth=False, limit=3500))
    C = []
    bm = bmesh.new()   # a straight run of the same chain, 6 studs along -Z: the cast throws these out
    chain_links(bm, [(0, 0, 0), (0, 0, -6.0)], 0.075, 0.42, seg=8, n=16)
    C.append(mk("run", bm, iron))
    return finish("SK_Kanashibari", {"a": {"Stake": A}, "b": {"Chains": B}, "c": {"Run": C}}, pose={"Run": "hide"}, cam_dir=(0.4, 1.0, 0.22))


def build_futsunushi():
    N.clear()
    random.seed(50)
    gold, iron, hemp = V2("SacredGold"), V2("ForgedIron"), V2("HempRope")
    # odachi, point down: tip at y -0.9, guard at 5.9, pommel at 9.0; edge to -X, a slight curve
    st, g, b = _new_mat("OdachiSteel")
    sep = g.N.new("ShaderNodeSeparateXYZ")
    g.link(g.obj, sep.inputs[0])
    at = g.N.new("ShaderNodeAttribute")
    at.attribute_name = "body"
    s2 = g.N.new("ShaderNodeSeparateXYZ")
    g.link(at.outputs["Vector"], s2.inputs[0])
    grain = g.wave(3.0, dist=9, detail=7, vec=g.mapping(scale=(1, 1, 0.22)), direction='X')
    steel = g.mix(g.mr(grain, 0.3, 0.7), (0.24, 0.25, 0.27), (0.40, 0.41, 0.43))
    ham = g.mr(g.math('ADD', s2.outputs["X"], g.math('MULTIPLY', g.math('SUBTRACT', g.noise(2.6, 6, 0.6, 0.4), 0.5), 0.55)), 0.36, 0.30)
    col = g.mix(ham, steel, (0.78, 0.80, 0.81))
    grime = g.math('MULTIPLY', g.mr(g.noise(1.2, 8, 0.7, 0.8), 0.60, 0.72), 0.5)
    col = g.mix(grime, col, (0.10, 0.085, 0.075))
    MV._finish(g, b, col, g.fmix(ham, g.mr(grain, 0, 1, 0.20, 0.32), 0.42), 0.72, g.math('ADD', g.math('MULTIPLY', grain, 0.1), g.math('MULTIPLY', ham, 0.15)), 0.25, 0.012)
    A = []
    bm = bmesh.new()
    lay = bm.verts.layers.float_vector.new("body")
    rows = []
    n = 60
    for i in range(n):
        t = i / (n - 1)
        y = -0.95 + 6.95 * t
        cx = 0.34 * math.sin(t * math.pi * 0.95) - 0.10
        w = 0.60 + 0.10 * t
        tip = max(0.0, 1 - t / 0.105)
        e = -w + tip ** 1.4 * w * 1.75      # the edge sweeps up to the back at the point
        prof = [(e, 0.004, 0.0), (e + (w - e) * 0.30, 0.085, 0.30), (e + (w - e) * 0.60, 0.150, 0.60), (e + (w - e) * 0.68, 0.168, 0.68), (e + (w - e) * 0.94, 0.125, 0.94), (w, 0.03, 1.0)]
        ring_ = [(x, z, f) for x, z, f in prof] + [(x, -z, f) for x, z, f in prof[::-1]]
        row = []
        for x, z, f in ring_:
            v = bm.verts.new(r2b(cx + x, y, z * (1 - 0.85 * tip)))
            v[lay] = Vector((f, t, 0))
            row.append(v)
        rows.append(row)
    m = len(rows[0])
    for i in range(n - 1):
        for j in range(m):
            k = (j + 1) % m
            bm.faces.new((rows[i][j], rows[i][k], rows[i + 1][k], rows[i + 1][j]))
    bm.faces.new(rows[0][::-1])
    bm.faces.new(rows[-1])
    A.append(mk("blade", bm, st, sub=1, limit=9000))
    bm = bmesh.new()   # habaki, tsuba with openwork, caps
    box(bm, (-0.08, 5.85, 0), (0.70, 0.30, 0.20), bev=0.05, seg=3)
    rows = []
    for (r, y) in ((0.02, 6.10), (1.02, 6.10), (1.10, 6.14), (1.12, 6.22), (1.10, 6.30), (1.02, 6.34), (0.02, 6.34)):
        rows.append([(-0.08 + r * (1 + 0.07 * abs(math.cos(2 * a)) ** 0.6) * math.cos(a), y, r * 0.86 * (1 + 0.07 * abs(math.cos(2 * a)) ** 0.6) * math.sin(a)) for a in [k / 72 * math.tau for k in range(72)]])
    loft(bm, rows)
    for k in range(8):
        a = k / 8 * math.tau + 0.39
        N.blob(bm, (-0.08 + 0.72 * math.cos(a), 6.36, 0.62 * math.sin(a)), (0.17, 0.05, 0.15), 2, 0.05, k)
        N.blob(bm, (-0.08 + 0.72 * math.cos(a), 6.08, 0.62 * math.sin(a)), (0.17, 0.05, 0.15), 2, 0.05, k)
    box(bm, (-0.12, 6.52, 0), (0.42, 0.14, 0.28), bev=0.06, seg=3)
    box(bm, (-0.22, 9.02, 0), (0.42, 0.16, 0.28), bev=0.09, seg=3)
    A.append(mk("fittings", bm, gold))
    bm = bmesh.new()
    for i in range(1):
        P = curve([(-0.12, 6.5, 0), (-0.15, 7.6, 0), (-0.22, 9.0, 0)], 30)
        loft(bm, [ring_pts(q, 0.36, 26, 'y', 0.66) for q in P])
    A.append(mk("ray", bm, m_skin("RaySkin", ((0.42, 0.40, 0.35), (0.62, 0.60, 0.53), (0.74, 0.72, 0.65)), vein=(0.5, 0.48, 0.42))))
    bm = bmesh.new()   # crossed silk wrap
    for s in (-1, 1):
        for ph in range(2):
            pts = []
            for i in range(150):
                t = i / 149
                a = s * t * math.tau * 6.5 + ph * math.pi
                x0 = -0.12 - 0.10 * t
                rr = 0.385 + 0.022 * math.sin(a * 2 + s)
                pts.append((x0 + rr * math.cos(a), 6.68 + 2.18 * t, rr * 0.68 * math.sin(a)))
            N.tube(bm, pts, [0.075] * 150, segs=6, flat=0.5)
    cloth_ = m_cloth("Tsuka", (0.030, 0.028, 0.034), stain=(0.05, 0.035, 0.03), weave=50)
    A.append(mk("wrap", bm, cloth_, limit=7500))
    B = []
    bm = bmesh.new()
    rope(bm, [(-0.08 + 1.02 * math.cos(a), 5.30 + 0.10 * math.sin(a * 2), 0.74 * math.sin(a)) for a in [k / 70 * math.tau for k in range(71)]], 0.185, turns=1.4)
    rope(bm, curve([(0.55, 5.32, -0.62), (0.95, 4.7, -0.80), (0.85, 3.9, -0.72), (1.05, 3.35, -0.76)], 34), 0.105)
    B.append(mk("rope", bm, hemp, limit=6500))
    bm = bmesh.new()
    for i, (x, z, ry) in enumerate(((-0.75, -0.78, 12), (0.10, -0.94, 0), (0.80, 0.72, 160), (-0.35, 0.90, 190))):
        t = bmesh.new()
        shide(t, (0, 0, 0), w=0.42, h=1.35, seed=i)
        t.transform(Matrix.Translation(Vector(r2b(x, 5.16, z))) @ Matrix.Rotation(math.radians(ry), 4, 'Z'))
        vm = {v: bm.verts.new(v.co) for v in t.verts}
        for f in t.faces:
            bm.faces.new([vm[v] for v in f.verts])
        t.free()
    B.append(mk("shide", bm, m_paper("FShide", burn=0.3), smooth=False))
    rnd = random.Random(12)
    bm = bmesh.new()   # the street heaves up round the blade
    for ring_, (cnt, r0, tl) in enumerate(((7, 1.10, 44), (10, 2.10, 28), (12, 2.95, 14))):
        for k in range(cnt):
            a = k / cnt * math.tau + rnd.uniform(-0.14, 0.14)
            r = r0 + rnd.uniform(-0.12, 0.2)
            slab(bm, (r * math.cos(a), 0.36 - 0.12 * ring_, r * math.sin(a)), rnd.uniform(0.55, 0.85), 0.36, rnd.uniform(0.45, 0.7), ((tl + rnd.uniform(-6, 8)) * math.sin(a), 0, -(tl + rnd.uniform(-6, 8)) * math.cos(a)), k + 30 * ring_)
    for k in range(22):
        a, r = rnd.uniform(0, math.tau), rnd.uniform(0.9, 3.2)
        N.blob(bm, (r * math.cos(a), 0.12, r * math.sin(a)), (rnd.uniform(0.10, 0.28),) * 3, 1, 0.35, k)
    B.append(mk("street", bm, V2("Asphalt"), smooth=False, limit=8500))
    return finish("SK_Futsunushi", {"a": {"Odachi": A}, "b": {"Street": B}}, cam_dir=(0.45, 1.0, 0.16))


# =================================================================== FORBIDDEN
def oni_skull(p):
    """a demon's skull: heavy brow, horn roots, fangs; looks to -Z"""
    q = p.mirror()
    d = smin(ell(q, (0, 0.62, 0.45), (1.42, 1.22, 1.55)), ell(q, (0, 0.35, -0.62), (1.18, 0.78, 0.80)), 0.25)
    d = smin(d, rbox(q, (0, -0.58, -0.86), (0.72, 0.55, 0.58), 0.28), 0.22)
    d = smin(d, chain(q, [(0.06, 0.52, -1.42), (0.50, 0.66, -1.42), (0.98, 0.72, -1.12), (1.28, 0.42, -0.62)], [0.17, 0.25, 0.23, 0.13], 0.1), 0.12)
    d = smin(d, chain(q, [(0.40, -0.32, -1.34), (0.82, -0.28, -1.16), (1.18, -0.10, -0.66)], [0.20, 0.215, 0.15], 0.1), 0.12)
    d = smin(d, ell(q, (0.78, 1.36, -0.55), (0.46, 0.42, 0.46)), 0.22)     # horn roots
    d = cut(d, ell(q, (1.55, 0.35, -0.35), (0.36, 0.62, 0.70)), 0.2)
    d = smin(d, chain(q, [(1.12, -0.10, -0.75), (1.40, -0.06, -0.20), (1.32, 0.02, 0.35)], [0.13, 0.10, 0.12], 0.06, flat=(1.4, 0.9, 1)), 0.07)
    d = cut(d, ell(q, (0.56, 0.17, -1.45), (0.40, 0.30, 0.78), (0, 0, 20)), 0.08)
    d = cut(d, smin(ell(q, (0.14, -0.36, -1.50), (0.13, 0.24, 0.42)), ell(q, (0, -0.12, -1.46), (0.10, 0.20, 0.36)), 0.05), 0.04)
    for i in range(6):
        a = math.radians(7 + i * 14.5)
        x, z = 0.70 * math.sin(a), -0.82 - 0.62 * math.cos(a)
        d = smin(d, cap(q, (x, -0.72, z + 0.02), (x, -1.12, z), 0.080, 0.10), 0.05)
    d = cut(d, ell(q, (0.92, -0.72, -0.95), (0.20, 0.26, 0.26)), 0.12)
    for pts in ([(-0.25, 1.35, -1.05), (-0.42, 1.62, -0.45), (-0.20, 1.78, 0.25), (-0.38, 1.72, 0.85)], [(0.72, 1.25, 0.55), (1.05, 0.95, 0.90), (1.10, 0.55, 1.15)]):
        d = cut(d, chain(p, pts, [0.05, 0.045, 0.035, 0.015][:len(pts)], 0.02), 0.03)
    return d + fbm(p, 1.9, 91, 4) * 0.040


def oni_jaw(p):
    q = p.mirror()
    d = chain(q, [(0, -1.95, -1.30), (0.42, -1.92, -1.22), (0.86, -1.70, -0.66), (1.12, -1.35, 0.02)], [0.25, 0.245, 0.22, 0.23], 0.1, flat=(1.1, 0.8, 1.1))
    d = smin(d, chain(q, [(1.12, -1.38, 0.02), (1.24, -0.72, 0.16), (1.28, -0.25, 0.10)], [0.25, 0.20, 0.13], 0.1, flat=(1.7, 1, 0.8)), 0.10)
    d = smin(d, ell(q, (0.18, -2.12, -1.36), (0.24, 0.16, 0.18)), 0.10)
    for i in range(6):
        a = math.radians(7 + i * 14.5)
        x, z = 0.64 * math.sin(a), -0.76 - 0.58 * math.cos(a)
        d = smin(d, cap(q, (x, -1.90, z), (x, -1.60, z), 0.095, 0.10), 0.06)
    return d + fbm(p, 2.1, 95, 4) * 0.032


def build_yomibaku():
    N.clear()
    random.seed(66)
    bone = m_bone("OniBone", ((0.055, 0.040, 0.034), (0.25, 0.19, 0.145), (0.52, 0.45, 0.35)), 0.8)
    obs = V2("ObsidianBlade")
    A = [sculpt("skull", (-1.95, -1.35, -2.0), (1.95, 2.05, 2.25), 0.0300, oni_skull, bone, 14500), sculpt("jaw", (-1.7, -2.4, -1.75), (1.7, 0.0, 0.5), 0.0300, oni_jaw, bone, 5200)]
    fang = m_bone("YFang", ((0.14, 0.09, 0.05), (0.44, 0.35, 0.23), (0.70, 0.62, 0.47)), 1.6)
    bm = bmesh.new()
    for i in range(12):
        sg = -1 if i < 6 else 1
        j = i % 6
        a = math.radians(7 + j * 14.5) * sg
        x, z = 0.70 * math.sin(a), -0.82 - 0.62 * math.cos(a)
        L = 0.72 if j == 2 else random.uniform(0.24, 0.36)
        tooth(bm, (x, -1.10, z), (x * 1.02, -1.10 - L, z - 0.05), 0.115 if j == 2 else 0.095, seg=10, flat=0.8, seed=i)
        x, z = 0.64 * math.sin(a), -0.76 - 0.58 * math.cos(a)
        L = 0.62 if j == 3 else random.uniform(0.20, 0.32)
        tooth(bm, (x, -1.62, z), (x * 1.03, -1.62 + L, z - 0.04), 0.105 if j == 3 else 0.085, seg=10, flat=0.8, seed=20 + i)
    A.append(mk("teeth", bm, fang))
    horn = m_bone("YHorn", ((0.014, 0.012, 0.012), (0.070, 0.055, 0.045), (0.32, 0.26, 0.19)), 1.0)
    bm = bmesh.new()
    for sx in (-1, 1):
        P = curve([(sx * 0.80, 1.45, -0.62), (sx * 1.55, 2.10, -0.95), (sx * 2.35, 2.75, -0.70), (sx * 2.60, 3.65, -0.05)], 44)
        N.tube(bm, P, [(0.40 * (1 - i / 43) ** 0.72 + 0.016) * (1 + 0.075 * math.sin(i * 1.45) * (1 - i / 43)) for i in range(44)], segs=18, tip=True, amp=0.012, seed=7)
    A.append(mk("horns", bm, horn))
    move(A, (0, 1.55, -0.1), (-16, 0, 0), 0.98)    # half sunk, looking up
    B = []
    rnd = random.Random(13)
    bm = bmesh.new()
    for ring_, (cnt, r0, tl, y) in enumerate(((11, 2.35, -20, 0.10), (13, 3.05, -10, 0.14))):   # slabs that tip INTO the pit
        for k in range(cnt):
            a = k / cnt * math.tau + rnd.uniform(-0.1, 0.1)
            r = r0 + rnd.uniform(-0.1, 0.15)
            slab(bm, (r * math.cos(a), y, r * math.sin(a)), rnd.uniform(0.55, 0.85), 0.34, rnd.uniform(0.5, 0.72), (tl * math.sin(a), 0, -tl * math.cos(a)), k + 25 * ring_)
    B.append(mk("street", bm, V2("Asphalt"), smooth=False, limit=6500))
    bm = bmesh.new()
    for k in range(15):   # black glass teeth round the rim
        a = k / 15 * math.tau + rnd.uniform(-0.12, 0.12)
        r = rnd.uniform(2.25, 3.15)
        H_ = rnd.uniform(0.9, 2.1)
        c, o = Vector((r * math.cos(a), -0.2, r * math.sin(a))), Vector((math.cos(a), 0, math.sin(a)))
        t_ = c - o * H_ * 0.42 + Vector((0, H_ + 0.2, 0))
        s = o.cross(Vector((0, 1, 0)))
        rows = []
        for i in range(6):
            u = i / 5
            m = c.lerp(t_, u)
            w = 0.30 * (1 - u) ** 0.8 + 0.008
            rows.append([tuple(m + o * w * math.cos(b) * 0.7 + s * w * math.sin(b) + Vector((0, 0.06 * math.sin(b * 2 + k), 0))) for b in [j / 6 * math.tau + 0.3 * k for j in range(6)]])
        loft(bm, rows)
    B.append(mk("glass", bm, obs, smooth=False))
    bm = bmesh.new()
    pm = m_paper("YFuda", (("ofuda_ink.png", 0, 2.2, 0.5, 1.4),), burn=1.0)
    ofuda(bm, (0, 2.98, -1.42), 0.50, 1.40, (-30, 0, 6), 0.3, 4)
    B.append(mk("fuda", bm, pm))
    bm = bmesh.new()
    lathe(bm, [(0.02, 0.03), (1.4, 0.03), (2.35, 0.08), (2.5, -0.1)], 48)
    B.append(mk("pit", bm, V2("HollowVoid")))
    return finish("SK_YomiBaku", {"a": {"Skull": A}, "b": {"Pit": B}}, cam_dir=(0.35, 1.0, 0.45))


def build_shikigami():
    """a crow folded from black-lacquered washi; wings are layered paper blades. Faces -Z."""
    N.clear()
    random.seed(33)
    dark = m_paper("CrowPaper", (), c=((0.020, 0.017, 0.020), (0.070, 0.060, 0.064)), burn=0.0)
    red = m_paper("CrowRed", (("ofuda_ink.png", 0, 1.9, 1.0, 2.6),), c=((0.26, 0.022, 0.018), (0.46, 0.050, 0.035)), burn=0.4)
    A = []

    def fold(bm, quads, th=0.03):
        """crisp folded panels: list of 3/4-corner polygons"""
        for q in quads:
            V = [Vector(p) for p in q]
            nrm = (V[1] - V[0]).cross(V[2] - V[0]).normalized() * th * 0.5
            t = bmesh.new()
            a = [t.verts.new(p + nrm) for p in V]
            b = [t.verts.new(p - nrm) for p in V]
            t.faces.new(a)
            t.faces.new(b[::-1])
            for i in range(len(V)):
                t.faces.new((a[i], b[i], b[(i + 1) % len(V)], a[(i + 1) % len(V)]))
            bmesh.ops.recalc_face_normals(t, faces=t.faces)
            bmesh.ops.bevel(t, geom=list(t.edges), offset=th * 0.24, segments=2, affect='EDGES')
            vm = {v: bm.verts.new(r2b(*v.co)) for v in t.verts}
            for f in t.faces:
                bm.faces.new([vm[v] for v in f.verts])
            t.free()
    bm = bmesh.new()
    Q = []
    for sx in (-1, 1):   # body, breast, neck, head, beak: a real crane-style fold
        Q += [[(0, 2.30, -0.55), (sx * 0.62, 1.95, 0.15), (0, 1.35, -0.75)], [(0, 1.35, -0.75), (sx * 0.62, 1.95, 0.15), (0, 1.30, 0.95)],
              [(0, 2.30, -0.55), (0, 2.42, 0.55), (sx * 0.62, 1.95, 0.15)], [(sx * 0.62, 1.95, 0.15), (0, 2.42, 0.55), (0, 1.95, 1.75)], [(sx * 0.62, 1.95, 0.15), (0, 1.95, 1.75), (0, 1.30, 0.95)],
              [(0, 2.30, -0.55), (sx * 0.40, 2.05, -0.72), (0, 2.62, -1.45)], [(sx * 0.40, 2.05, -0.72), (0, 1.35, -0.75), (sx * 0.24, 2.05, -1.42)], [(sx * 0.40, 2.05, -0.72), (sx * 0.24, 2.05, -1.42), (0, 2.62, -1.45)],
              [(0, 2.62, -1.45), (sx * 0.24, 2.05, -1.42), (sx * 0.26, 2.32, -1.88)], [(0, 2.62, -1.45), (sx * 0.26, 2.32, -1.88), (0, 2.52, -2.05)], [(sx * 0.24, 2.05, -1.42), (0, 2.02, -1.95), (sx * 0.26, 2.32, -1.88)]]
    fold(bm, Q, 0.05)
    A.append(mk("body", bm, dark, smooth=False))
    bm = bmesh.new()
    Q = []
    for sx in (-1, 1):
        Q += [[(0, 2.52, -2.03), (sx * 0.20, 2.30, -1.90), (0, 2.26, -2.95)], [(sx * 0.19, 2.22, -1.90), (0, 2.08, -1.95), (0, 2.12, -2.62)]]
        Q += [[(0, 1.98, -0.62), (sx * 0.44, 1.72, -0.40), (0, 1.40, -0.82)]]   # red breast
        Q += [[(sx * 0.10, 1.40, 0.35), (sx * 0.24, 0.95, 0.62), (sx * 0.16, 1.02, 0.80)], [(sx * 0.24, 0.95, 0.62), (sx * 0.34, 0.72, 0.36), (sx * 0.20, 0.86, 0.70)], [(sx * 0.24, 0.95, 0.62), (sx * 0.12, 0.72, 0.34), (sx * 0.24, 0.86, 0.72)]]
    fold(bm, Q, 0.05)
    A.append(mk("beak", bm, red, smooth=False))
    ey = m_eye("CrowEye", iris=(0.50, 0.020, 0.015), white=(0.05, 0.02, 0.02), ring=(0.30, 0.82), veins=0.2)
    for sx in (-1, 1):
        e = eye(f"e{sx}", (0, 0, 0), 0.075, ey)
        move([e], (sx * 0.225, 2.36, -1.72), (0, -sx * 80, 0))
        A.append(e)
    B = []
    bm, br_ = bmesh.new(), bmesh.new()
    for sx in (-1, 1):
        n = 13
        for i in range(n):   # paper blades: creased down the middle, cut to a point
            t = i / (n - 1)
            root = Vector((sx * (0.42 + 1.55 * t ** 0.9), 2.22 + 0.34 * math.sin(t * 2.2), -0.10 - 0.42 * math.sin(t * 2.6) + 0.02 * i))
            ang = math.radians(168 - 88 * t ** 1.15)       # from straight back to nearly sideways
            L = 1.55 + 1.35 * math.sin(min(1, t * 1.1) * math.pi / 2)
            d = Vector((sx * math.sin(ang), 0.10 + 0.12 * t, -math.cos(ang))).normalized()
            s = d.cross(Vector((0, 1, 0))).normalized()
            up = s.cross(d)
            w = 0.26 - 0.05 * t
            mid, tip = root + d * L * 0.62, root + d * L
            for q in (1, -1):
                a_, b_, c_ = root + s * q * w * 0.55 - up * 0.02, root + d * L * 0.55 + s * q * w - up * 0.09, tip
                fold(bm if i % 4 else br_, [[tuple(root + up * 0.05), tuple(a_), tuple(b_), tuple(mid + up * 0.05)], [tuple(mid + up * 0.05), tuple(b_), tuple(c_)]], 0.028)
        # wing arm: three folded panels on top
        P = [Vector((sx * 0.25, 2.34, -0.42)), Vector((sx * 1.15, 2.72, -0.72)), Vector((sx * 2.05, 2.55, -0.30)), Vector((sx * 2.55, 2.36, 0.18))]
        for a_, b_ in zip(P, P[1:]):
            dn = Vector((0, -0.16, 0.52))
            fold(bm, [[tuple(a_), tuple(b_), tuple(b_ + dn), tuple(a_ + dn)], [tuple(a_), tuple(b_), tuple(b_ + Vector((0, -0.20, 0.10))), tuple(a_ + Vector((0, -0.20, 0.10)))]], 0.045)
    for i in range(7):   # tail fan
        t = i - 3
        a = math.radians(t * 11)
        d = Vector((math.sin(a), -0.10, math.cos(a))).normalized()
        s = d.cross(Vector((0, 1, 0))).normalized()
        root = Vector((0.04 * t, 1.98 + 0.012 * (3 - abs(t)), 1.25))
        L = 2.55 - 0.16 * abs(t)
        for q in (1, -1):
            fold(bm if i % 3 else br_, [[tuple(root + Vector((0, 0.04, 0))), tuple(root + s * q * 0.10), tuple(root + d * L * 0.82 + s * q * 0.24 - Vector((0, 0.05, 0))), tuple(root + d * L + Vector((0, 0.03, 0)))]], 0.028)
    B += [mk("blades", bm, dark, smooth=False), mk("redblades", br_, red, smooth=False)]
    return finish("SK_Shikigami", {"a": {"Crow": A + B}}, cam_dir=(0.6, 0.9, 0.75))


def build_amaterasu():
    """Yata no Kagami as a sun: polished bronze face, eight lobes, cast clouds, flame rays. In the X-Y plane, face to -Z."""
    N.clear()
    random.seed(1)
    gold, br, mir = V2("SacredGold"), V2("AntiqueBronze"), V2("MirrorBronze")
    A = []

    def lobes(a, r):
        return r * (1 + 0.055 * abs(math.cos(a * 4)) ** 0.6)
    bm = bmesh.new()
    rows = []
    for r, z in ((0.02, 0.12), (1.0, 0.115), (1.42, 0.10), (1.45, 0.17), (1.52, 0.20), (1.60, 0.17), (1.63, 0.10), (2.02, 0.10), (2.06, 0.17), (2.16, 0.21), (2.27, 0.16), (2.30, 0.02), (2.26, -0.14), (2.1, -0.18), (1.6, -0.12), (1.5, -0.18), (0.4, -0.14), (0.35, -0.26), (0.02, -0.28)):
        rows.append([((lobes(a, r) if r > 1.7 else r) * math.cos(a), (lobes(a, r) if r > 1.7 else r) * math.sin(a), -z) for a in [k / 112 * math.tau for k in range(112)]])
    loft(bm, rows)
    A.append(mk("disc", bm, mir))
    bm = bmesh.new()
    for k in range(16):   # cloud scrolls in the band
        a = k / 16 * math.tau
        o, s = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        c = o * 1.83 + Vector((0, 0, -0.115))
        for q in (-1, 1):
            pts = []
            for i in range(20):
                t = i / 19
                b = t * 7.6
                r = 0.145 * (1 - 0.80 * t)
                pts.append(tuple(c + s * q * (0.13 + r * math.cos(b) - 0.05) + o * (r * math.sin(b))))
            N.tube(bm, pts, [0.026] * 20, segs=6)
        ball(bm, tuple(o * 2.17 + Vector((0, 0, -0.20))), 0.055, 10, 8)
    # the three-legged crow, low relief on the back; a sixteen-petal crest at the front centre
    for k in range(16):
        a = k / 16 * math.tau
        N.blob(bm, (0.30 * math.cos(a), 0.30 * math.sin(a), -0.13), (0.10 + 0.08 * abs(math.cos(a)), 0.10 + 0.08 * abs(math.sin(a)), 0.045), 2, 0.01, k)
    ball(bm, (0, 0, -0.13), 0.13, 18, 10, sq=(1, 1, 0.6))
    A.append(mk("relief", bm, gold, limit=13000))
    B = []
    bm = bmesh.new()
    for k in range(16):   # rays: straight blades between tongues of flame
        a = k / 16 * math.tau
        o, s = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        if k % 2 == 0:
            rows = []
            for i in range(9):
                t = i / 8
                c = o * (2.20 + 1.30 * t)
                w = 0.20 * (1 - t) ** 0.8 + 0.006
                rows.append([tuple(c + s * w), tuple(c + Vector((0, 0, -0.10 * (1 - t) - 0.004))), tuple(c - s * w), tuple(c + Vector((0, 0, 0.10 * (1 - t) + 0.004)))])
            loft(bm, rows)
        else:
            for q, L in ((0, 1.12), (-1, 0.78), (1, 0.78)):
                P = curve([tuple(o * 2.18 + s * q * 0.16), tuple(o * (2.18 + L * 0.40) + s * (q * 0.30 + 0.12)), tuple(o * (2.18 + L * 0.72) + s * (q * 0.30 - 0.10)), tuple(o * (2.18 + L) + s * (q * 0.34 + 0.07))], 16)
                N.tube(bm, P, [0.135 * (1 - (i / 15) ** 1.5) + 0.006 for i in range(16)], segs=9, tip=True, flat=0.6)
    B.append(mk("rays", bm, gold))
    bm = bmesh.new()
    torus(bm, (0, 0, 0.02), 2.92, 0.045, axis='z', n=112, seg=9)
    for k in range(8):   # magatama on the hoop
        a = (k + 0.5) / 8 * math.tau
        c = Vector((2.92 * math.cos(a), 2.92 * math.sin(a), 0.02))
        pts = curve([tuple(c), tuple(c + Vector((0.16 * math.cos(a + 1.2), 0.16 * math.sin(a + 1.2), 0))), tuple(c + Vector((0.28 * math.cos(a + 0.3), 0.28 * math.sin(a + 0.3), 0)))], 12)
        N.tube(bm, pts, [0.12 * (1 - (i / 11) ** 1.4) + 0.012 for i in range(12)], segs=10, tip=True)
    B.append(mk("hoop", bm, V2("DragonJade") if False else br))
    return finish("SK_Amaterasu", {"a": {"Mirror": A + B}}, cam_dir=(0.35, 1.0, 0.10))


def blood_moon(p):
    r = np.sqrt(p.X ** 2 + p.Y ** 2 + p.Z ** 2 + 1e-6)
    d = r - 1.92
    rs = np.random.default_rng(4)
    for k in range(64):   # craters: bowl + raised rim
        v = rs.normal(size=3)
        v /= np.linalg.norm(v)
        R = 0.08 + 0.52 * rs.random() ** 3.2
        c = v * 1.92
        e = np.sqrt((p.X - c[0]) ** 2 + (p.Y - c[1]) ** 2 + (p.Z - c[2]) ** 2) / R
        d = d + R * 0.30 * np.clip(1 - e * e, 0, 1) ** 0.8 - R * 0.13 * np.exp(-((e - 1.05) / 0.22) ** 2)
    # a crack that runs round it
    cr = np.abs(vnoise(p, 0.55, 8) + 0.30 * vnoise(p, 1.9, 9))
    d = d + 0.055 * np.exp(-(cr / 0.018) ** 2)
    return d + fbm(p, 1.7, 41, 5) * 0.050


def build_tsukuyomi():
    N.clear()
    random.seed(19)
    silver, br = V2("MoonSilver"), V2("AntiqueBronze")
    mat, g, b = _new_mat("BloodMoonB")
    maria = g.mr(g.noise(0.62, 5, 0.58, 0.8), 0.46, 0.60)
    dust = g.noise(9, 10, 0.74)
    ray = g.mr(g.noise(1.6, 9, 0.75, 0.4), 0.60, 0.74)
    col = g.ramp(dust, [(0.25, (0.20, 0.040, 0.028)), (0.52, (0.38, 0.095, 0.058)), (0.82, (0.56, 0.21, 0.13))])
    col = g.mix(g.math('MULTIPLY', maria, 0.80), col, g.ramp(dust, [(0.25, (0.055, 0.012, 0.014)), (0.8, (0.15, 0.036, 0.030))]))
    col = g.mix(g.math('MULTIPLY', ray, 0.45), col, (0.66, 0.34, 0.23))
    col = g.mix(g.math('MULTIPLY', g.edges(0.51, 0.56), 0.55), col, (0.70, 0.36, 0.24))
    col = g.mix(g.math('MULTIPLY', g.crevice(0.35), 0.8), col, (0.030, 0.006, 0.008))
    MV._finish(g, b, col, g.mr(dust, 0, 1, 0.80, 0.97), 0.0, g.math('ADD', dust, g.math('MULTIPLY', ray, 0.3)), 0.7, 0.04)
    A = [sculpt("moon", (-2.2, -2.2, -2.2), (2.2, 2.2, 2.2), 0.036, blood_moon, mat, 16500)]
    B = []
    bm = bmesh.new()   # a flat lunar dial: two hoops, twelve marks, eight phases
    for R, t in ((3.18, 0.075), (2.62, 0.045)):
        torus(bm, (0, 0, 0), R, t, n=112, seg=10)
    for k in range(48):
        a = k / 48 * math.tau
        o, s = Vector((math.cos(a), 0, math.sin(a))), Vector((-math.sin(a), 0, math.cos(a)))
        big = k % 4 == 0
        box(bm, tuple(o * 2.90), (0.20 if big else 0.10, 0.045, 0.045 if big else 0.018), rot=(0, -math.degrees(a), 0), bev=0.012, seg=1)
    B.append(mk("dial", bm, br, limit=9000))
    bm = bmesh.new()
    for k in range(8):   # moon phases riding the outer hoop
        a = (k + 0.5) / 8 * math.tau
        c = Vector((3.18 * math.cos(a), 0, 3.18 * math.sin(a)))
        ball(bm, tuple(c), 0.19, 20, 14)
        torus(bm, tuple(c), 0.23, 0.026, n=26, seg=6)
    B.append(mk("phases", bm, silver))
    bm = bmesh.new()   # the crescent blade standing across the moon
    n = 56
    rows = []
    for i in range(n):
        t = i / (n - 1) * 2 - 1
        a = t * 1.92 + math.pi / 2 * 0
        Ro, w = 2.30, 0.62 * (1 - abs(t) ** 2.2) + 0.012
        d_ = Vector((math.cos(a), math.sin(a), 0))
        ce = Vector((-0.10, 0, 0))
        out, inn = ce + d_ * Ro, ce + d_ * (Ro - w)
        th = 0.10 * (1 - abs(t) ** 2.5) + 0.006
        md = out.lerp(inn, 0.62)
        rows.append([tuple(out), tuple(md + Vector((0, 0, -th))), tuple(inn + Vector((0, 0, -th * 0.6))), tuple(inn + Vector((0, 0, th * 0.6))), tuple(md + Vector((0, 0, th)))])
    loft(bm, rows)
    o = mk("crescent", bm, silver, sub=1, limit=6000)
    B += move([o], (0.08, 0, 0), (18, 0, 24))
    return finish("SK_Tsukuyomi", {"a": {"Moon": A}, "b": {"Dial": B}}, cam_dir=(0.45, 1.0, 0.35))


BUILD3 = {"SK_Kitsunebi": build_kitsune, "SK_Ofuda": build_ofuda, "SK_Onibi": build_onibi, "SK_Kagutsuchi": build_kagutsuchi, "SK_Ibara": build_ibara, "SK_Kodama": build_kodama,
          "SK_Shimenawa": build_shimenawa, "SK_Ishigaki": build_ishigaki, "SK_Iwanami": build_iwanami, "SK_Kiri": build_kiri, "SK_Hisame": build_hisame, "SK_Suikyo": build_suikyo,
          "SK_Mizuchi": build_mizuchi, "SK_Yaiba": build_yaiba, "SK_Inazuma": build_inazuma, "SK_Kanashibari": build_kanashibari, "SK_Futsunushi": build_futsunushi,
          "SK_YomiBaku": build_yomibaku, "SK_Shikigami": build_shikigami, "SK_Amaterasu": build_amaterasu, "SK_Tsukuyomi": build_tsukuyomi}

if __name__ == "__main__":
    from spell_yokai import main
    main(BUILD3)
