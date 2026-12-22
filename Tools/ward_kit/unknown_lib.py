# unknown_lib.py - sculpting (numpy SDF -> OpenVDB mesh), materials, baking for the ??? spell models (Dec 22 2026)
# All builder input is Roblox space (X right, Y up, -Z front); 1 unit = 1 stud. No material emits light.
import bpy, bmesh, os, sys, math, json, time, random
import numpy as np
import openvdb
from mathutils import Vector, Matrix, Euler
WK = os.path.dirname(os.path.abspath(__file__))
for p in (WK, os.path.join(os.path.dirname(WK), "npc")):
    if p not in sys.path:
        sys.path.insert(0, p)
import npc_kegare_v2 as N
import hq_spell_lib as H
import spell_mats_v2 as MV
MV.install()
ROOT = os.path.join(os.path.dirname(os.path.dirname(WK)), "Assets", "Spells_Unknown")
D = {k: os.path.join(ROOT, k) for k in ("fbx", "tex", "preview", "manifest", "src")}
for _p in D.values():
    os.makedirs(_p, exist_ok=True)
N.D.update({"fbx": D["fbx"], "tex": D["tex"], "preview": D["preview"]})
SRC = D["src"]
r2b = N.r2b


# ================================================================ numpy SDF toolkit
class P3:
    def __init__(self, X, Y, Z):
        self.X, self.Y, self.Z = X, Y, Z

    def mirror(self):
        return P3(np.abs(self.X), self.Y, self.Z)


def smin(a, b, k):
    if k <= 0:
        return np.minimum(a, b)
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def cut(a, b, k=0.0):
    """a minus b"""
    return smax(a, -b, k)


def rotm(rx=0, ry=0, rz=0):
    return np.array(Euler((math.radians(rx), math.radians(ry), math.radians(rz)), 'XYZ').to_matrix(), np.float32)


def _loc(p, c, rot):
    x, y, z = p.X - c[0], p.Y - c[1], p.Z - c[2]
    if rot is None:
        return x, y, z
    m = rotm(*rot).T
    return (m[0, 0] * x + m[0, 1] * y + m[0, 2] * z, m[1, 0] * x + m[1, 1] * y + m[1, 2] * z, m[2, 0] * x + m[2, 1] * y + m[2, 2] * z)


def ell(p, c, r, rot=None):
    x, y, z = _loc(p, c, rot)
    k0 = np.sqrt((x / r[0]) ** 2 + (y / r[1]) ** 2 + (z / r[2]) ** 2)
    k1 = np.sqrt((x / r[0] ** 2) ** 2 + (y / r[1] ** 2) ** 2 + (z / r[2] ** 2) ** 2) + 1e-6
    return k0 * (k0 - 1.0) / k1


def rbox(p, c, h, r=0.05, rot=None):
    x, y, z = _loc(p, c, rot)
    qx, qy, qz = np.abs(x) - (h[0] - r), np.abs(y) - (h[1] - r), np.abs(z) - (h[2] - r)
    return np.sqrt(np.maximum(qx, 0) ** 2 + np.maximum(qy, 0) ** 2 + np.maximum(qz, 0) ** 2) + np.minimum(np.maximum(qx, np.maximum(qy, qz)), 0) - r


def cap(p, a, b, ra, rb=None, flat=None):
    """round cone from a to b; flat=(sx,sy,sz) squashes the distance per axis"""
    rb = ra if rb is None else rb
    ax, ay, az = p.X - a[0], p.Y - a[1], p.Z - a[2]
    bx, by, bz = b[0] - a[0], b[1] - a[1], b[2] - a[2]
    t = np.clip((ax * bx + ay * by + az * bz) / (bx * bx + by * by + bz * bz + 1e-9), 0, 1)
    dx, dy, dz = ax - bx * t, ay - by * t, az - bz * t
    if flat:
        dx, dy, dz = dx * flat[0], dy * flat[1], dz * flat[2]
    return np.sqrt(dx * dx + dy * dy + dz * dz) - (ra + (rb - ra) * t)


def chain(p, pts, rs, k=0.05, flat=None):
    d = None
    for i in range(len(pts) - 1):
        c = cap(p, pts[i], pts[i + 1], rs[i], rs[i + 1], flat)
        d = c if d is None else smin(d, c, k)
    return d


_lat = {}


def vnoise(p, freq, seed=0):
    """trilinear value noise in -1..1"""
    if seed not in _lat:
        _lat[seed] = np.random.default_rng(seed).uniform(-1, 1, (32, 32, 32)).astype(np.float32)
    L = _lat[seed]

    def ax(a):
        a = a * freq + 1000.0
        i = np.floor(a)
        f = a - i
        i = i.astype(np.int32)
        return i & 31, (i + 1) & 31, f * f * (3 - 2 * f)
    i0, i1, fx = ax(p.X)
    j0, j1, fy = ax(p.Y)
    k0, k1, fz = ax(p.Z)
    c00 = L[i0, j0, k0] * (1 - fx) + L[i1, j0, k0] * fx
    c10 = L[i0, j1, k0] * (1 - fx) + L[i1, j1, k0] * fx
    c01 = L[i0, j0, k1] * (1 - fx) + L[i1, j0, k1] * fx
    c11 = L[i0, j1, k1] * (1 - fx) + L[i1, j1, k1] * fx
    return (c00 * (1 - fy) + c10 * fy) * (1 - fz) + (c01 * (1 - fy) + c11 * fy) * fz


def fbm(p, freq, seed=0, oct=3):
    v, a, s = 0, 1.0, 0
    for o in range(oct):
        v = v + vnoise(p, freq * 2 ** o, seed + o) * a
        s += a
        a *= 0.5
    return v / s


def sculpt(name, lo, hi, vox, fn, mat, target=18000, smooth=1, single=False):
    """evaluate fn(P3) on a grid, mesh the zero surface, decimate to `target` triangles"""
    t0 = time.time()
    n = [int(math.ceil((hi[i] - lo[i]) / vox)) + 1 for i in range(3)]
    ax = [lo[i] + np.arange(n[i], dtype=np.float32) * vox for i in range(3)]
    X, Y, Z = np.meshgrid(*ax, indexing='ij')
    d = np.asarray(fn(P3(X, Y, Z)), np.float32)
    band = 3 * vox
    d = np.clip(d, -band, band)
    for s in (np.s_[0], np.s_[-1]):   # closed at the borders
        d[s, :, :] = np.maximum(d[s, :, :], vox)
        d[:, s, :] = np.maximum(d[:, s, :], vox)
        d[:, :, s] = np.maximum(d[:, :, s], vox)
    g = openvdb.FloatGrid(band)
    g.copyFromArray(d)
    pts, quads = g.convertToQuads(isovalue=0.0)
    pts = np.asarray(pts) * vox + np.array(lo)
    me = bpy.data.meshes.new(name)
    v = np.stack([pts[:, 0], -pts[:, 2], pts[:, 1]], -1)
    me.from_pydata(v.tolist(), [], np.asarray(quads).tolist())
    me.update()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # drop tiny floating islands
    bm.verts.ensure_lookup_table()
    seen, best = set(), []
    for vv in bm.verts:
        if vv in seen:
            continue
        stack, comp = [vv], []
        seen.add(vv)
        while stack:
            q = stack.pop()
            comp.append(q)
            for e in q.link_edges:
                w = e.other_vert(q)
                if w not in seen:
                    seen.add(w)
                    stack.append(w)
        best.append(comp)
    big = max(len(c) for c in best)
    kill = [q for c in best if len(c) < (big if single else max(40, big * 0.004)) for q in c]
    if kill:
        bmesh.ops.delete(bm, geom=kill, context='VERTS')
    bm.to_mesh(me)
    bm.free()
    if smooth:
        m = o.modifiers.new("S", 'SMOOTH')
        m.factor, m.iterations = 0.5, smooth
        activate(o)
        bpy.ops.object.modifier_apply(modifier=m.name)
    for f in o.data.polygons:
        f.use_smooth = True
    cap_to(o, target)
    if mat:
        o.data.materials.append(mat)
    print(f"  sculpt {name}: grid {n} -> {N.tris(o)} tris in {time.time() - t0:.1f}s", flush=True)
    return o


def activate(o):
    bpy.ops.object.select_all(action='DESELECT')
    o.select_set(True)
    bpy.context.view_layer.objects.active = o


def cap_to(o, limit):
    t = N.tris(o)
    if t <= limit:
        return
    m = o.modifiers.new("Dec", 'DECIMATE')
    m.ratio = limit / t * 0.985
    activate(o)
    bpy.ops.object.modifier_apply(modifier=m.name)


# ================================================================ mesh helpers (Roblox space)
def mk(name, bm, mat, smooth=True, sub=0, limit=None):
    o = N.mkobj(name, bm, mat, smooth)
    if sub:
        N.subsurf(o, sub)
    if limit:
        cap_to(o, limit)
    return o


def box(bm, c, h, rot=(0, 0, 0), bev=0.03, seg=2):
    t = bmesh.new()
    bmesh.ops.create_cube(t, size=2.0)
    for v in t.verts:
        v.co = Vector((v.co.x * h[0], v.co.y * h[1], v.co.z * h[2]))
    if bev > 0:
        bmesh.ops.bevel(t, geom=list(t.edges), offset=min(bev, min(h) * 0.9), segments=seg, affect='EDGES', profile=0.6)
    R = Euler([math.radians(a) for a in rot], 'XYZ').to_matrix()
    C = Vector(c)
    vm = {v: bm.verts.new(r2b(*(R @ v.co + C))) for v in t.verts}
    for f in t.faces:
        bm.faces.new([vm[v] for v in f.verts])
    t.free()


def cyl(bm, a, b, r0, r1=None, seg=16, rings=2, capped=True):
    r1 = r0 if r1 is None else r1
    A, B = Vector(a), Vector(b)
    pts = [tuple(A.lerp(B, i / rings)) for i in range(rings + 1)]
    rs = [r0 + (r1 - r0) * i / rings for i in range(rings + 1)]
    N.tube(bm, pts, rs, segs=seg, tip=False)


def ball(bm, c, r, u=20, v=12, sq=(1, 1, 1)):
    t = bmesh.new()
    bmesh.ops.create_uvsphere(t, u_segments=u, v_segments=v, radius=1.0)
    C = Vector(c)
    vm = {q: bm.verts.new(r2b(C.x + q.co.x * r * sq[0], C.y + q.co.z * r * sq[1], C.z + q.co.y * r * sq[2])) for q in t.verts}
    for f in t.faces:
        bm.faces.new([vm[q] for q in f.verts])
    t.free()


def ring_pts(c, r, n, axis='y', sq=1.0, a0=0.0):
    out = []
    for i in range(n):
        a = a0 + i / n * math.tau
        u, v = math.cos(a) * r, math.sin(a) * r * sq
        out.append({'y': (c[0] + u, c[1], c[2] + v), 'x': (c[0], c[1] + u, c[2] + v), 'z': (c[0] + u, c[1] + v, c[2])}[axis])
    return out


def torus(bm, c, R, r, axis='y', n=48, seg=12, sq=1.0, flat=1.0):
    N.tube(bm, ring_pts(c, R, n, axis, sq), [r] * n, segs=seg, closed=True, flat=flat)


def rope(bm, pts, r, strands=3, turns=1.6, seg=8):
    """twisted rope along a polyline"""
    V = [Vector(p) for p in pts]
    for s in range(strands):
        out = []
        for i, p in enumerate(V):
            t = (V[min(i + 1, len(V) - 1)] - V[max(i - 1, 0)]).normalized()
            up = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
            u = t.cross(up).normalized()
            w = t.cross(u)
            a = s / strands * math.tau + i * turns / 3.0
            out.append(tuple(p + (u * math.cos(a) + w * math.sin(a)) * r * 0.55))
        N.tube(bm, out, [r * 0.62] * len(out), segs=seg, tip=False)


def curve(pts, n):
    """Catmull-Rom through pts, n samples"""
    P = [Vector(p) for p in pts]
    P = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]
    out = []
    m = len(P) - 3
    for i in range(n):
        t = i / (n - 1) * m
        k = min(int(t), m - 1)
        f = t - k
        a, b, c, d = P[k], P[k + 1], P[k + 2], P[k + 3]
        out.append(tuple(0.5 * ((2 * b) + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (-a + 3 * b - 3 * c + d) * f ** 3)))
    return out


def loft(bm, rows, closed_u=True, cap_ends=True):
    """rows: list of rings (lists of Roblox points, equal length)"""
    vs = [[bm.verts.new(r2b(*p)) for p in r] for r in rows]
    n = len(rows[0])
    for i in range(len(rows) - 1):
        for j in range(n if closed_u else n - 1):
            k = (j + 1) % n
            bm.faces.new((vs[i][j], vs[i][k], vs[i + 1][k], vs[i + 1][j]))
    if cap_ends and closed_u:
        for r in (vs[0], vs[-1]):
            c = sum((v.co for v in r), Vector()) / n
            cv = bm.verts.new(c)
            for j in range(n):
                bm.faces.new((r[j], r[(j + 1) % n], cv))


def plate(bm, rows, cols, fn, thick=0.03):
    N.sheet(bm, rows, cols, fn, thick)


# ================================================================ materials
def _new(name):
    ex = bpy.data.materials.get(name)
    if ex:
        return ex, None, None
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    b = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(b.outputs["BSDF"], out.inputs["Surface"])
    return mat, MV.G(mat), b


def V2(key):
    return MV.make_pbr_material_v2(key)


def mask_img(g, png, cx, cy, w, h, flip=False, plane="front"):
    """project a mask picture onto the front (-Z) plane, centred at (cx, cy) with size w x h -> (R, G, B) sockets"""
    img = bpy.data.images.load(os.path.join(SRC, png), check_existing=True)
    img.colorspace_settings.name = "Non-Color"
    sep = g.N.new("ShaderNodeSeparateXYZ")
    g.link(g.obj, sep.inputs[0])
    sx = 1.0 if flip else -1.0
    u = g.math('ADD', g.math('MULTIPLY', sep.outputs["X"], sx / w), 0.5 - sx * cx / w)
    src = sep.outputs["Z"] if plane == "front" else sep.outputs["Y"]
    v = g.math('ADD', g.math('MULTIPLY', src, 1.0 / h), 0.5 - cy / h)
    com = g.N.new("ShaderNodeCombineXYZ")
    g.link(u, com.inputs[0])
    g.link(v, com.inputs[1])
    t = g.N.new("ShaderNodeTexImage")
    t.image = img
    t.extension = 'CLIP'
    g.link(com.outputs[0], t.inputs["Vector"])
    s2 = g.N.new("ShaderNodeSeparateColor")
    g.link(t.outputs["Color"], s2.inputs[0])
    return s2.outputs[0], s2.outputs[1], s2.outputs[2]


def m_lacquer(name, c, under=(0.20, 0.12, 0.07), chip=0.5, rough=(0.16, 0.34), dust=(0.20, 0.17, 0.13)):
    """urushi: deep coat, orange-peel, chipped edges down to the wood, dust in the corners"""
    mat, g, b = _new(name)
    if not g:
        return mat
    n1 = g.noise(3.0, 6, 0.6, 0.3)
    fine = g.noise(26, 5, 0.6)
    col = g.mix(g.mr(n1, 0.3, 0.8), tuple(x * 0.72 for x in c), c)
    crack = g.math('MULTIPLY', g.mr(g.voronoi(5.0, 'DISTANCE_TO_EDGE'), 0.012, 0.0), g.mr(g.noise(1.3, 3, 0.5), 0.48, 0.6))
    chips = g.math('MAXIMUM', g.math('MULTIPLY', g.edges(0.53, 0.60), g.mr(g.noise(7, 6, 0.7), 0.55 - chip * 0.2, 0.62 - chip * 0.2)),
                   g.mr(g.noise(3.6, 9, 0.72, 0.8), 0.74 - chip * 0.08, 0.76 - chip * 0.08))
    col = g.mix(chips, col, g.mix(g.noise(12, 5, 0.6, vec=g.mapping(scale=(1, 1, 6))), under, tuple(x * 0.45 for x in under)))
    col = g.mix(crack, col, tuple(x * 0.2 for x in c))
    dst = g.math('MULTIPLY', g.crevice(0.5), 0.55)
    col = g.mix(dst, col, dust)
    r = g.mr(fine, 0.2, 0.8, rough[0], rough[1])
    r = g.fmix(chips, r, 0.85)
    r = g.fmix(dst, r, 0.9)
    h = g.math('SUBTRACT', g.math('MULTIPLY', fine, 0.12), g.math('ADD', g.math('MULTIPLY', chips, 0.6), g.math('MULTIPLY', crack, 0.5)))
    MV._finish(g, b, col, r, 0.0, h, 0.45, 0.02)
    return mat


def m_wood(name, axis='z', c=((0.07, 0.045, 0.03), (0.17, 0.11, 0.07), (0.30, 0.21, 0.14)), worn=(0.36, 0.30, 0.24)):
    mat, g, b = _new(name)
    if not g:
        return mat
    sc = {'x': (0.35, 6, 6), 'y': (6, 0.35, 6), 'z': (6, 6, 0.35)}[axis]
    grain = g.noise(3.0, 9, 0.66, 0.8, vec=g.mapping(scale=sc))
    ring = g.wave(1.1, dist=5, detail=4, vec=g.mapping(scale=tuple(x * 0.3 for x in sc)), direction='X' if axis != 'x' else 'Y')
    col = g.ramp(g.math('ADD', g.math('MULTIPLY', grain, 0.75), g.math('MULTIPLY', ring, 0.25)), [(0.25, c[0]), (0.55, c[1]), (0.85, c[2])])
    split = g.mr(g.noise(2.2, 3, 0.5, vec=g.mapping(scale=tuple(x * 1.8 for x in sc))), 0.30, 0.26)
    col = g.mix(split, col, (0.02, 0.014, 0.01))
    col = g.mix(g.math('MULTIPLY', g.edges(0.52, 0.6), 0.55), col, worn)
    col = g.mix(g.math('MULTIPLY', g.crevice(0.4), 0.8), col, (0.03, 0.02, 0.014))
    h = g.math('SUBTRACT', g.math('MULTIPLY', grain, 0.5), g.math('MULTIPLY', split, 0.8))
    MV._finish(g, b, col, g.mr(grain, 0.2, 0.8, 0.62, 0.9), 0.0, h, 0.6, 0.025)
    return mat


def m_cloth(name, c, png=None, rect=None, ink=(0.012, 0.010, 0.010), red=(0.42, 0.03, 0.02), stain=(0.10, 0.07, 0.05), weave=60, both=True):
    mat, g, b = _new(name)
    if not g:
        return mat
    wx = g.wave(weave, dist=0.6, detail=1, direction='X')
    wz = g.wave(weave, dist=0.6, detail=1, direction='Z')
    wv = g.math('MULTIPLY', g.math('ADD', wx, wz), 0.5)
    n1 = g.noise(1.4, 7, 0.62, 0.5)
    col = g.mix(g.mr(n1, 0.35, 0.75), tuple(x * 0.62 for x in c), c)
    col = g.mix(g.math('MULTIPLY', g.math('SUBTRACT', 1.0, wv), 0.28), col, tuple(x * 0.4 for x in c))
    if png:
        r_, g_, _ = mask_img(g, png, *rect)
        col = g.mix(g.math('MULTIPLY', r_, 0.95), col, ink)
        col = g.mix(g.math('MULTIPLY', g_, 0.92), col, red)
    grime = g.mr(g.noise(0.9, 8, 0.7, 1.0), 0.52, 0.72)
    col = g.mix(g.math('MULTIPLY', grime, 0.6), col, stain)
    col = g.mix(g.math('MULTIPLY', g.crevice(0.4), 0.6), col, tuple(x * 0.25 for x in c))
    MV._finish(g, b, col, 0.92, 0.0, g.math('ADD', wv, g.math('MULTIPLY', n1, 0.6)), 0.3, 0.012)
    return mat


def m_paper(name, masks=(), c=((0.60, 0.55, 0.44), (0.80, 0.76, 0.66)), ink=(0.015, 0.012, 0.012), red=(0.50, 0.035, 0.022), burn=0.35):
    """old washi: long fibres, foxing, singed edges, brush ink"""
    mat, g, b = _new(name)
    if not g:
        return mat
    f1 = g.mr(g.noise(3, 2, 0.5, vec=g.mapping(scale=(1, 40, 3), rot=(0, 0.5, 0.4))), 0.49, 0.505)
    pulp = g.noise(9, 8, 0.66)
    col = g.ramp(pulp, [(0.2, c[0]), (0.8, c[1])])
    col = g.mix(g.math('MULTIPLY', f1, 0.10), col, tuple(min(1, x * 1.15) for x in c[1]))
    fox = g.mr(g.noise(2.0, 8, 0.72, 0.8), 0.60, 0.74)
    col = g.mix(g.math('MULTIPLY', fox, 0.55), col, (0.34, 0.22, 0.11))
    for m in masks:
        r_, g_, _ = mask_img(g, *m)
        col = g.mix(g.math('MULTIPLY', r_, 0.94), col, ink)
        col = g.mix(g.math('MULTIPLY', g_, 0.94), col, red)
    if burn:
        singe = g.math('MULTIPLY', g.edges(0.51, 0.58), g.mr(g.noise(2.6, 5, 0.6), 0.42, 0.62))
        col = g.mix(g.math('MULTIPLY', singe, burn * 2), col, (0.05, 0.03, 0.02))
    col = g.mix(g.math('MULTIPLY', g.crevice(0.35), 0.55), col, (0.20, 0.15, 0.10))
    MV._finish(g, b, col, g.mr(pulp, 0, 1, 0.78, 0.94), 0.0, g.math('ADD', pulp, g.math('MULTIPLY', f1, 0.3)), 0.35, 0.015)
    return mat


def m_skin(name, c=((0.10, 0.075, 0.07), (0.27, 0.24, 0.21), (0.44, 0.40, 0.34)), vein=(0.12, 0.05, 0.09)):
    """dead yokai hide: pores, veins, wrinkles darkened"""
    mat, g, b = _new(name)
    if not g:
        return mat
    n1 = g.noise(1.6, 9, 0.64, 0.7)
    pore = g.mr(g.voronoi(30, 'F1'), 0.30, 0.05)
    vn = g.noise(2.3, 8, 0.7, 1.2)
    veins = g.mr(g.math('ABSOLUTE', g.math('SUBTRACT', vn, 0.5)), 0.022, 0.0)
    col = g.ramp(n1, [(0.22, c[0]), (0.5, c[1]), (0.8, c[2])])
    col = g.mix(g.math('MULTIPLY', veins, 0.6), col, vein)
    col = g.mix(g.math('MULTIPLY', pore, 0.35), col, tuple(x * 0.5 for x in c[0]))
    blot = g.mr(g.noise(0.9, 7, 0.68, 0.8), 0.56, 0.72)
    col = g.mix(g.math('MULTIPLY', blot, 0.55), col, (0.16, 0.05, 0.05))
    col = g.mix(g.math('MULTIPLY', g.crevice(0.55), 0.9), col, (0.045, 0.015, 0.018))
    col = g.mix(g.math('MULTIPLY', g.edges(0.52, 0.62), 0.25), col, c[2])
    h = g.math('ADD', g.math('MULTIPLY', n1, 0.5), g.math('SUBTRACT', g.math('MULTIPLY', veins, 0.25), g.math('MULTIPLY', pore, 0.3)))
    MV._finish(g, b, col, g.mr(n1, 0.2, 0.8, 0.40, 0.68), 0.0, h, 0.6, 0.03)
    return mat


def m_bone(name, c=((0.10, 0.07, 0.045), (0.36, 0.29, 0.20), (0.62, 0.55, 0.42)), scale=1.0):
    """old buried bone: porous, hairline cracks, earth packed in the hollows, moss-brown stains"""
    mat, g, b = _new(name)
    if not g:
        return mat
    s = scale
    n1 = g.noise(1.5 * s, 9, 0.62, 0.6)
    pores = g.mr(g.voronoi(26 * s, 'F1'), 0.22, 0.04)
    cr = g.math('MAXIMUM', g.mr(g.voronoi(1.6 * s, 'DISTANCE_TO_EDGE'), 0.012, 0.0), g.math('MULTIPLY', g.mr(g.voronoi(4.2 * s, 'DISTANCE_TO_EDGE'), 0.008, 0.0), 0.6))
    cr = g.math('MULTIPLY', cr, g.mr(g.noise(0.9 * s, 4, 0.5), 0.40, 0.55))
    col = g.ramp(n1, [(0.22, c[0]), (0.48, c[1]), (0.78, c[2])])
    col = g.mix(g.math('MULTIPLY', pores, 0.4), col, (0.14, 0.09, 0.055))
    col = g.mix(g.math('MULTIPLY', cr, 0.9), col, (0.035, 0.022, 0.015))
    earth = g.math('MAXIMUM', g.math('MULTIPLY', g.crevice(0.7, 0.3, 0.92), 0.95), g.math('MULTIPLY', g.mr(g.noise(1.1 * s, 8, 0.7, 0.8), 0.58, 0.70), 0.7))
    col = g.mix(earth, col, (0.065, 0.045, 0.028))
    moss = g.math('MULTIPLY', g.mr(g.noise(1.9 * s, 7, 0.7, 0.6), 0.64, 0.72), 0.6)
    col = g.mix(moss, col, (0.07, 0.085, 0.03))
    col = g.mix(g.math('MULTIPLY', g.edges(0.52, 0.6), 0.4), col, c[2])
    h = g.math('SUBTRACT', g.math('MULTIPLY', n1, 0.5), g.math('ADD', g.math('MULTIPLY', pores, 0.25), g.math('MULTIPLY', cr, 0.9)))
    MV._finish(g, b, col, g.fmix(earth, g.mr(n1, 0, 1, 0.42, 0.7), 0.92), 0.0, h, 0.6, 0.03)
    return mat


def m_eye(name, iris=(0.55, 0.34, 0.06), pupil=(0.01, 0.008, 0.008), white=(0.66, 0.58, 0.44), slit=False, ring=(0.80, 0.945), veins=1.0):
    """eyeball looking along Roblox -Z; object origin must be the eye centre"""
    mat, g, b = _new(name)
    if not g:
        return mat
    nv = g.N.new("ShaderNodeVectorMath")
    nv.operation = 'NORMALIZE'
    g.link(g.obj, nv.inputs[0])
    sep = g.N.new("ShaderNodeSeparateXYZ")
    g.link(nv.outputs["Vector"], sep.inputs[0])
    c = sep.outputs["Y"]
    vein = g.noise(5.0, 9, 0.7, 1.0, vec=nv.outputs["Vector"])
    vm = g.mr(g.math('ABSOLUTE', g.math('SUBTRACT', vein, 0.5)), 0.03 * veins, 0.0)
    a_, b_ = ring
    rad = g.noise(18, 5, 0.6, vec=nv.outputs["Vector"])
    scl = g.mix(g.math('MULTIPLY', vm, g.mr(c, 0.93, 0.3, 0.3, 1.0)), white, (0.42, 0.03, 0.03))
    scl = g.mix(g.mr(c, 0.45, -0.1), scl, (0.24, 0.05, 0.05))
    ir = g.mix(rad, tuple(x * 0.35 for x in iris), iris)
    col = g.mix(g.mr(c, a_, a_ + 0.012), scl, ir)
    col = g.mix(g.math('MULTIPLY', g.mr(c, a_, a_ + 0.02), g.mr(c, a_ + 0.05, a_ + 0.018)), col, tuple(x * 0.12 for x in iris))
    if slit:
        pm = g.math('MULTIPLY', g.mr(g.math('ABSOLUTE', sep.outputs["X"]), 0.13, 0.10), g.mr(c, 0.84, 0.86))
    else:
        pm = g.mr(c, b_, b_ + 0.008)
    col = g.mix(pm, col, pupil)
    MV._finish(g, b, col, 0.10, 0.0, vein, 0.05, 0.01)
    return mat


def m_hair(name, c=((0.010, 0.009, 0.010), (0.035, 0.030, 0.030), (0.09, 0.075, 0.07))):
    mat, g, b = _new(name)
    if not g:
        return mat
    s = g.noise(5, 7, 0.65, 0.2, vec=g.mapping(scale=(9, 9, 0.5)))
    col = g.ramp(s, [(0.25, c[0]), (0.55, c[1]), (0.85, c[2])])
    col = g.mix(g.math('MULTIPLY', g.crevice(0.3), 0.7), col, c[0])
    MV._finish(g, b, col, g.mr(s, 0, 1, 0.45, 0.75), 0.0, s, 0.6, 0.02)
    return mat


def m_hide(name):
    """drum skin: stretched ox hide with the ink crest"""
    mat, g, b = _new(name)
    return mat, g, b


def m_sign(name, rect):
    mat, g, b = _new(name)
    if not g:
        return mat
    _, _, w = mask_img(g, "sign_paint.png", *rect)
    n = g.noise(3, 8, 0.66)
    col = g.mix(g.mr(n, 0.3, 0.8), (0.010, 0.10, 0.055), (0.016, 0.16, 0.085))
    col = g.mix(w, col, (0.72, 0.74, 0.70))
    rust = g.math('MAXIMUM', g.mr(g.noise(1.7, 9, 0.72, 1.0), 0.60, 0.64), g.math('MULTIPLY', g.edges(0.52, 0.58), 0.8))
    rc = g.ramp(g.noise(14, 6, 0.7), [(0.2, (0.05, 0.02, 0.01)), (0.55, (0.18, 0.07, 0.03)), (0.9, (0.32, 0.15, 0.06))])
    col = g.mix(rust, col, rc)
    h = g.math('ADD', g.math('MULTIPLY', rust, 0.5), g.math('MULTIPLY', n, 0.2))
    MV._finish(g, b, col, g.fmix(rust, 0.42, 0.88), g.math('MULTIPLY', g.math('SUBTRACT', 1.0, rust), 0.15), h, 0.4, 0.02)
    return mat


def m_asphalt_line(name, x0, x1):
    """road slab with a worn painted line between x0 and x1"""
    mat, g, b = _new(name)
    if not g:
        return mat
    agg = g.bw(g.voronoi(22, 'F1', out="Color"))
    n = g.noise(1.8, 8, 0.65)
    col = g.ramp(g.math('ADD', g.math('MULTIPLY', agg, 0.55), g.math('MULTIPLY', n, 0.45)), [(0.2, (0.018, 0.018, 0.02)), (0.6, (0.055, 0.055, 0.058)), (0.95, (0.17, 0.165, 0.155))])
    sep = g.N.new("ShaderNodeSeparateXYZ")
    g.link(g.obj, sep.inputs[0])
    ln = g.math('MULTIPLY', g.mr(sep.outputs["X"], x0, x0 + 0.03), g.mr(sep.outputs["X"], x1, x1 - 0.03))
    top = g.mr(g.geo.outputs["Normal"], 0.3, 0.6) if False else 1.0
    ln = g.math('MULTIPLY', ln, g.mr(g.noise(5, 8, 0.75), 0.36, 0.5))
    col = g.mix(g.math('MULTIPLY', ln, 0.9), col, (0.62, 0.60, 0.54))
    col = g.mix(g.math('MULTIPLY', g.crevice(0.4), 0.7), col, (0.05, 0.035, 0.025))
    MV._finish(g, b, col, g.mr(agg, 0, 1, 0.8, 0.96), 0.0, g.math('ADD', agg, n), 0.8, 0.03)
    return mat


# ================================================================ finishing
def shot(name, objs, cam_dir, res=720, dist=1.42, power=0.55):
    N.cycles(40)
    s = bpy.context.scene
    s.render.resolution_x = s.render.resolution_y = res
    s.render.film_transparent = False
    s.view_settings.view_transform = 'AgX' if 'AgX' in [v.name for v in bpy.types.ColorManagedViewSettings.bl_rna.properties['view_transform'].enum_items] else s.view_settings.view_transform
    if not s.world:
        s.world = bpy.data.worlds.new("W")
    s.world.use_nodes = True
    bg = s.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.055, 0.06, 0.07, 1)
        bg.inputs[1].default_value = 1.0
    s.render.image_settings.file_format = 'PNG'
    for o in bpy.data.objects:
        if o.type == 'MESH':
            o.hide_render = o not in objs
    mn, mx = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    for o in objs:
        for v in o.data.vertices:
            w = o.matrix_world @ v.co
            mn = Vector(map(min, mn, w))
            mx = Vector(map(max, mx, w))
    c, span = (mn + mx) / 2, max((mx - mn).length, 0.4)
    made = []
    for nm, off, e, col in (("Key", (1.3, 1.6, 1.4), 100, (1, 0.95, 0.9)), ("Rim", (-1.5, -1.2, 1.1), 90, (0.75, 0.83, 1)), ("Fill", (-1.2, 1.4, -0.1), 34, (0.9, 0.92, 1))):
        ld = bpy.data.lights.new(nm, 'AREA')
        ld.energy, ld.color, ld.size = e * span * span * power, col, span * 0.9
        lo = bpy.data.objects.new(nm, ld)
        lo.location = c + Vector(off) * span
        lo.rotation_euler = (c - lo.location).normalized().to_track_quat('-Z', 'Y').to_euler()
        s.collection.objects.link(lo)
        made.append(lo)
    cd = bpy.data.cameras.new("Cam")
    cam = bpy.data.objects.new("Cam", cd)
    s.collection.objects.link(cam)
    cam.location = c + Vector(cam_dir).normalized() * span * dist
    cam.rotation_euler = (c - cam.location).normalized().to_track_quat('-Z', 'Y').to_euler()
    s.camera = cam
    p = os.path.join(D["preview"], f"{name}.png")
    s.render.filepath = p
    bpy.ops.render.render(write_still=True)
    for x in made + [cam]:
        bpy.data.objects.remove(x, do_unlink=True)
    for o in bpy.data.objects:
        o.hide_render = False
    return p


def finish(piece, groups, pose=None, cam_dir=(0.45, 0.85, 0.3), scale=1.0, mirror=None, res=720, extra_uv=None):
    """groups = { tag: { part_name: [objects] } }. Each group bakes to its own 1024 PBR atlas; every part is exported
    around its own pivot (part space origin = 0,0,0). pose = { part: (loc, rot_deg) } only for the preview.
    mirror = { new_part: source_part } exports an X-mirrored copy that shares the source's texture."""
    pose = dict(pose or {})
    man = {"id": piece, "groups": {}, "parts": {}, "scale": scale}
    out = {}
    for tag, parts in groups.items():
        flat = []
        xoff = 0.0
        for pn, objs in parts.items():
            xs = [v.co.x + o.location.x for o in objs for v in o.data.vertices]
            w = max(xs) - min(xs)
            shift = xoff - min(xs)
            for o in objs:
                o["_x0"] = o.location.x
                o.location.x += shift
                flat.append(o)
            xoff += w + 4.0
        bpy.context.view_layer.update()
        N.unwrap(flat)
        others = [o for o in bpy.data.objects if o.type == 'MESH' and o not in flat]
        for o in others:
            o.hide_render = True
        tex = N.bake(f"{piece}_{tag}", flat)
        for o in others:
            o.hide_render = False
        for o in flat:
            o.location.x = o["_x0"]
        man["groups"][tag] = {"tex": tex, "parts": list(parts)}
        for pn, objs in parts.items():
            bins = []
            for o in sorted(objs, key=N.tris, reverse=True):
                b = next((b for b in bins if b[1] + N.tris(o) <= 19000), None)
                if b is None:
                    bins.append([[o], N.tris(o)])
                else:
                    b[0].append(o)
                    b[1] += N.tris(o)
            for k, (bl, _) in enumerate(bins):
                nm = pn if k == 0 else f"{pn}_{k + 1}"
                j = N.join(bl, nm)
                N.apply_tf([j])
                out[nm] = j
                if k and pn in pose:
                    pose[nm] = pose[pn]
                man["parts"][nm] = {"group": tag, "tris": N.tris(j)}
    for new, src in (mirror or {}).items():
        if src not in out:
            continue
        s = out[src]
        c = s.copy()
        c.data = s.data.copy()
        bpy.context.scene.collection.objects.link(c)
        for v in c.data.vertices:
            v.co.x = -v.co.x
        c.data.flip_normals()
        c.name = c.data.name = new
        out[new] = c
        man["parts"][new] = {"group": man["parts"][src]["group"], "tris": N.tris(c)}
    if scale != 1.0:
        for o in out.values():
            for v in o.data.vertices:
                v.co *= scale
    fbx = {}
    h = N.handle()
    man["fbx"] = N.export(piece, [h] + list(out.values()))
    bpy.data.objects.remove(h, do_unlink=True)
    # preview: assembled
    for pn, o in out.items():
        ps = pose.get(pn)
        if ps == "hide":
            o.hide_render = True
            continue
        if ps:
            loc, rot = ps
            R = Euler([math.radians(a) for a in rot], 'XYZ').to_matrix().to_4x4()
            C = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))   # roblox -> blender
            o.matrix_world = C @ (Matrix.Translation(Vector(loc) * scale) @ R) @ C.inverted()
    bpy.context.view_layer.update()
    vis = [o for pn, o in out.items() if pose.get(pn) != "hide"]
    man["preview"] = shot(piece, vis, cam_dir, res)
    shots = []
    for pn, o in out.items():
        if "_" in pn or pose.get(pn) == "hide":
            continue
        shots.append(shot(f"{piece}__{pn}", [q for m, q in out.items() if m == pn or m.startswith(pn + "_")], cam_dir, 440))
    man["total_tris"] = sum(p["tris"] for p in man["parts"].values())
    with open(os.path.join(D["manifest"], f"{piece}.json"), "w", encoding="utf-8") as f:
        json.dump(man, f, indent=1)
    return man
