# soldier - uniforms and gear of the five armies for blocky R15 people (Dec 24 2026). One unit = one stud, the soldier faces
# +Y, his right hand is +X, feet on 0. Every piece belongs to one body part (group name = R15 part, or R15 part + "_" + option)
# and is welded to it in the game. Only made-up flags: Sakura Country, the Federation, the Union, Dragon Nation, the Great Nation.
import bpy, math, random
from mathutils import Vector, Matrix, noise
R = math.radians
KINDS = {
    "s_steel": dict(base=(0.045, 0.047, 0.050), wear=(0.30, 0.31, 0.32), metal=1, rough=0.55, scratch=0.4, patch=0.5),
    "s_black": dict(base=(0.022, 0.022, 0.024), wear=(0.10, 0.10, 0.10), metal=0, rough=0.70, stipple=0.4, edge=0.6),
    "s_rubber": dict(base=(0.020, 0.019, 0.018), wear=(0.085, 0.078, 0.066), metal=0, rough=0.88, edge=0.7, patch=0.8, mottle=0.5),
    "s_leather": dict(base=(0.030, 0.021, 0.016), wear=(0.15, 0.10, 0.07), metal=0, rough=0.52, stipple=0.35, mottle=0.5, edge=0.9, patch=0.7),
    "s_leather_tan": dict(base=(0.165, 0.110, 0.062), wear=(0.30, 0.22, 0.14), metal=0, rough=0.68, stipple=0.3, mottle=0.5, edge=0.8, patch=0.8),
    "s_brass": dict(base=(0.40, 0.28, 0.10), wear=(0.70, 0.55, 0.30), metal=1, rough=0.36, scratch=0.3),
    "s_lens": dict(base=(0.030, 0.026, 0.020), wear=(0.10, 0.10, 0.10), metal=0, rough=0.10, edge=0.1),
    "f_ivory": dict(base=(0.62, 0.58, 0.49), wear=(0.40, 0.38, 0.33), metal=0, rough=0.85, edge=0.3, patch=0.6),
    "f_crimson": dict(base=(0.27, 0.014, 0.018), wear=(0.20, 0.08, 0.07), metal=0, rough=0.85, edge=0.3, patch=0.6),
    "f_gold": dict(base=(0.52, 0.33, 0.070), wear=(0.40, 0.30, 0.14), metal=0, rough=0.70, edge=0.3, patch=0.5),
    "f_navy": dict(base=(0.012, 0.020, 0.062), wear=(0.09, 0.10, 0.14), metal=0, rough=0.85, edge=0.3, patch=0.6),
    "f_silver": dict(base=(0.44, 0.45, 0.47), wear=(0.30, 0.30, 0.31), metal=0, rough=0.75, edge=0.3, patch=0.6),
    "f_iron": dict(base=(0.105, 0.108, 0.115), wear=(0.20, 0.20, 0.20), metal=0, rough=0.85, edge=0.3, patch=0.6),
    "f_obsidian": dict(base=(0.014, 0.013, 0.016), wear=(0.09, 0.08, 0.08), metal=0, rough=0.80, edge=0.3, patch=0.6),
    "f_emerald": dict(base=(0.010, 0.120, 0.048), wear=(0.07, 0.17, 0.10), metal=0, rough=0.85, edge=0.3, patch=0.6),
    "f_orange": dict(base=(0.56, 0.17, 0.020), wear=(0.40, 0.20, 0.10), metal=0, rough=0.85, edge=0.3, patch=0.6),
    "s_mag": dict(base=(0.032, 0.032, 0.033), wear=(0.14, 0.14, 0.14), metal=0, rough=0.60, stipple=0.3, edge=0.7),
    "s_plum": dict(base=(0.075, 0.026, 0.022), wear=(0.21, 0.10, 0.08), metal=0, rough=0.42, mottle=0.5, edge=0.5, scratch=0.25),
}
# uniforms: (pattern, cell size in studs, four colours dark->light order used by the thresholds), gear cloth colour, strap colour
CAMO = {
    "Sakura": ("blotch", 0.30, [(0.020, 0.022, 0.016), (0.090, 0.112, 0.048), (0.092, 0.058, 0.031), (0.172, 0.164, 0.098)], (0.062, 0.072, 0.036), (0.050, 0.056, 0.032)),
    "Union": ("digi", 0.040, [(0.012, 0.014, 0.010), (0.036, 0.047, 0.024), (0.070, 0.050, 0.030), (0.092, 0.104, 0.056)], (0.050, 0.060, 0.032), (0.040, 0.044, 0.026)),
    "Federation": ("blotch", 0.24, [(0.066, 0.048, 0.032), (0.145, 0.108, 0.066), (0.215, 0.168, 0.106), (0.285, 0.235, 0.158)], (0.150, 0.107, 0.060), (0.120, 0.086, 0.050)),
    "Dragon": ("digi", 0.048, [(0.024, 0.027, 0.032), (0.062, 0.069, 0.080), (0.108, 0.116, 0.126), (0.180, 0.188, 0.194)], (0.068, 0.076, 0.088), (0.046, 0.052, 0.060)),
    "Great": ("digi", 0.034, [(0.014, 0.019, 0.010), (0.034, 0.050, 0.019), (0.078, 0.066, 0.032), (0.070, 0.090, 0.034)], (0.060, 0.078, 0.030), (0.046, 0.056, 0.026)),
}


def cloth(name, cols, t="plain", size=0.05, rough=0.93, weave=95.0, dirt=0.55, fur=False, stripes=None):
    """a woven cloth: flat colour, soft blotches or square 'digital' cells, dust in the folds, weave in the normal map"""
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; N, L = nt.nodes, nt.links
    b = next(n for n in N if n.type == 'BSDF_PRINCIPLED'); co = N.new("ShaderNodeTexCoord").outputs["Object"]
    def ns(vec, scale, detail=3.0, rg=0.55, off=0.0):
        mp = N.new("ShaderNodeMapping"); mp.inputs["Location"].default_value = (off, off * 0.7, off * 1.3); L.new(vec, mp.inputs[0])
        n = N.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = scale; n.inputs["Detail"].default_value = detail; n.inputs["Roughness"].default_value = rg; L.new(mp.outputs[0], n.inputs["Vector"]); return n.outputs[0]
    def mr(x, a, c):
        n = N.new("ShaderNodeMapRange"); n.inputs["From Min"].default_value = a; n.inputs["From Max"].default_value = c; L.new(x, n.inputs["Value"]); return n.outputs[0]
    def mt(op, a, c):
        n = N.new("ShaderNodeMath"); n.operation = op
        for i, v in enumerate((a, c)):
            if isinstance(v, (int, float)): n.inputs[i].default_value = v
            elif v is not None: L.new(v, n.inputs[i])
        return n.outputs[0]
    def mx(f, a, c):
        n = N.new("ShaderNodeMix"); n.data_type = 'RGBA'
        if isinstance(f, (int, float)): n.inputs[0].default_value = f
        else: L.new(f, n.inputs[0])
        for i, v in ((6, a), (7, c)):
            if isinstance(v, tuple): n.inputs[i].default_value = (v[0], v[1], v[2], 1)
            else: L.new(v, n.inputs[i])
        return n.outputs[2]
    if t == "plain": col = mx(mr(ns(co, 5.0), 0.35, 0.7), cols[0], tuple(c * 0.72 for c in cols[0]))
    else:
        v = co
        if t == "digi":
            s = N.new("ShaderNodeVectorMath"); s.operation = 'SNAP'; L.new(co, s.inputs[0]); s.inputs[1].default_value = (size, size, size); v = s.outputs[0]
            k1, k2, k3 = 3.1, 3.6, 7.5
        else: k1, k2, k3 = 0.62 / size, 0.70 / size, 1.5 / size
        col = mx(mt('GREATER_THAN', ns(v, k1, 2.5, 0.6, 3.0), 0.52), cols[3], cols[1])
        col = mx(mt('GREATER_THAN', ns(v, k2, 2.5, 0.6, 11.0), 0.575), col, cols[2])
        col = mx(mt('GREATER_THAN', ns(v, k3, 2.0, 0.6, 23.0), 0.625), col, cols[0])
    if stripes:
        sp = N.new("ShaderNodeSeparateXYZ"); L.new(co, sp.inputs[0])
        col = mx(mt('GREATER_THAN', mt('FRACT', mt('MULTIPLY', sp.outputs[2], stripes[0]), None), 0.5), col, stripes[1])
        if len(stripes) > 2:
            col = mx(mt('GREATER_THAN', mt('FRACT', mt('MULTIPLY', mt('ADD', sp.outputs[0], sp.outputs[1]), stripes[0]), None), 0.5), col, stripes[2])
    big = ns(co, 2.6, 5.0, 0.65, 40.0)
    col = mx(mt('MULTIPLY', mr(big, 0.50, 0.75), dirt), col, (0.085, 0.070, 0.050))
    low = N.new("ShaderNodeSeparateXYZ"); L.new(co, low.inputs[0])
    col = mx(mt('MULTIPLY', mr(low.outputs[2], 1.1, 0.1), mt('MULTIPLY', big, 0.9)), col, (0.070, 0.056, 0.040))      # mud near the ground
    L.new(col, b.inputs["Base Color"]); b.inputs["Metallic"].default_value = 0.0
    L.new(mt('ADD', mt('MULTIPLY', ns(co, 30.0), 0.12), rough - 0.06), b.inputs["Roughness"])
    if fur: h = mt('ADD', mt('MULTIPLY', ns(co, 34.0, 5.0, 0.7), 1.6), mt('MULTIPLY', ns(co, 90.0, 3.0, 0.7), 0.9))
    else:
        sx = N.new("ShaderNodeSeparateXYZ"); L.new(co, sx.inputs[0])
        w1 = mt('SINE', mt('MULTIPLY', mt('ADD', sx.outputs[0], sx.outputs[1]), weave), None); w2 = mt('SINE', mt('MULTIPLY', sx.outputs[2], weave), None)
        h = mt('ADD', mt('MULTIPLY', mt('MULTIPLY', w1, w2), 0.45), mt('MULTIPLY', ns(co, 60.0), 0.5))
    bp = N.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = 0.9 if fur else 0.5; bp.inputs["Distance"].default_value = 0.02 if fur else 0.006
    L.new(h, bp.inputs["Height"]); L.new(bp.outputs[0], b.inputs["Normal"])
    return m


def contour(hw, hd, p, N):
    """N points evenly spaced on the outline: p < 4.5 a superellipse (heads, collars), else a rounded box (the blocky body)"""
    pts = []
    if p >= 4.5:
        r = min(hw, hd) * 0.17; n = 12
        for cx, cy, a0 in ((hw - r, hd - r, 0), (-hw + r, hd - r, 90), (-hw + r, -hd + r, 180), (hw - r, -hd + r, 270)):
            for i in range(n + 1): a = R(a0 + 90 * i / n); pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    else:
        for i in range(720):
            a = 2 * math.pi * i / 720; c, s = math.cos(a), math.sin(a)
            pts.append((hw * math.copysign(abs(c) ** (2 / p), c), hd * math.copysign(abs(s) ** (2 / p), s)))
    m = len(pts); d = [0.0]
    for i in range(m): d.append(d[-1] + math.dist(pts[i], pts[(i + 1) % m]))
    out, j = [], 0
    for k in range(N):
        t = d[-1] * k / N
        while d[j + 1] < t: j += 1
        f = (t - d[j]) / max(1e-9, d[j + 1] - d[j]); a, b = pts[j], pts[(j + 1) % m]; out.append((a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f))
    return out


class Sol:
    def __init__(s, G, cname, army):
        G["KINDS"].update(KINDS); s.G, s.army = G, army; s.c = G["coll"](cname, G["W"]); G["clear_coll"](s.c); s.M = G["M"]; s.rnd = random.Random(sum(map(ord, army)))
        t, size, cols, gear, strap = CAMO[army]
        s.uni = cloth("S_uni", cols, t, size); s.gear = cloth("S_gear", [gear], rough=0.90, weave=70.0); s.strap = cloth("S_strap", [strap], rough=0.88, weave=130.0, dirt=0.35); s.gearcamo = cloth("S_gearcamo", [tuple(c * 0.9 for c in k) for k in cols], t, size, rough=0.90, weave=70.0)
        s.gloves = cloth("S_glove", [(0.036, 0.034, 0.030) if army in ("Union", "Dragon") else (0.150, 0.108, 0.062) if army == "Federation" else (0.060, 0.062, 0.040)], weave=120.0)

    def tag(s, o, bev=0.0, segs=2):
        o["bev"] = bev; o["bevsegs"] = segs; return o

    def mat(s, m): return s.M(m) if isinstance(m, str) else m

    def shell(s, name, z0, z1, prof, mat, rings=20, N=36, p=5.0, cx=0.0, cy=0.0, amp=0.0, fz=4.6, fa=1.1, spots=(), seed=0.0, solid=None):
        """a closed sleeve of cloth: prof(t) -> (half width, half depth[, dx, dy]), t 0..1 from z0 to z1, with creases"""
        rs = []
        for i in range(rings + 1):
            t = i / rings; q = prof(t); hw, hd = q[0], q[1]; ox, oy = (q[2], q[3]) if len(q) > 2 else (0.0, 0.0); z = z0 + (z1 - z0) * t; rg = []
            cn = contour(hw, hd, p, N)
            for j, (x, y) in enumerate(cn):
                if amp:
                    (ax, ay), (bx, by) = cn[j - 1], cn[(j + 1) % N]; nx, ny = by - ay, ax - bx; L_ = math.hypot(nx, ny) or 1; nx, ny = nx / L_, ny / L_
                    v = Vector(((x + cx) * fa + seed, y * fa + seed * 0.37, z * fz + 0.9 * noise.noise(Vector((x * 1.7 + seed, y * 1.7, z * 1.3)))))
                    a = 1 - min(1.0, abs(noise.noise(v)) * 2.6); k = 0.45 + sum(g * math.exp(-((z - zc) / w) ** 2) for zc, w, g in spots)
                    dd = max(-0.006, amp * k * (a - 0.35) + amp * 0.4 * noise.noise(Vector((x * 3 + seed, y * 3, z * 3))))
                    e = min(1.0, min(t, 1 - t) * 9); x, y = x + nx * dd * e, y + ny * dd * e
                rg.append((cx + ox + x, cy + oy + y, z))
            rs.append(rg)
        o = s.G["loft_rings"](name, s.c, rs, mat=s.mat(mat), bev=0.0); s.tag(o)
        if solid:
            md = o.modifiers.new("s", 'SOLIDIFY'); md.thickness = solid; md.offset = -1; s.G["_apply"](o, md)
        return o

    def tube(s, name, z0, z1, hw, hd, th, mat, N=44, p=4.0, cx=0.0, cy=0.0, rings=4, wob=0.0, f0=None):
        """an open band around a body part with real thickness (belts, collars, cuffs)"""
        V, F, n = [], [], N
        for side in (0, 1):
            for i in range(rings + 1):
                t = i / rings; g = f0(t) if f0 else 0.0; q = contour(hw + g - side * th, hd + g - side * th, p, N); z = z0 + (z1 - z0) * t
                for x, y in q: V.append((cx + x, cy + y, z + wob * noise.noise(Vector((x * 2.2, y * 2.2, 3.1 + cx)))))
        at = lambda sd, i, k: sd * (rings + 1) * n + i * n + k % n
        for k in range(n):
            for i in range(rings):
                F.append((at(0, i, k), at(0, i, k + 1), at(0, i + 1, k + 1), at(0, i + 1, k))); F.append((at(1, i, k + 1), at(1, i, k), at(1, i + 1, k), at(1, i + 1, k + 1)))
            F.append((at(0, 0, k + 1), at(0, 0, k), at(1, 0, k), at(1, 0, k + 1))); F.append((at(0, rings, k), at(0, rings, k + 1), at(1, rings, k + 1), at(1, rings, k)))
        return s.mesh(name, V, F, mat)

    def mesh(s, name, V, F, mat, bev=0.0):
        me = bpy.data.meshes.new(name); me.from_pydata(V, [], F); me.update(); o = bpy.data.objects.new(name, me); s.c.objects.link(o); me.materials.append(s.mat(mat)); return s.tag(o, bev)

    def box(s, name, size, loc, mat, bev=0.02, rot=(0, 0, 0), segs=2):
        o = s.G["box"](name, s.c, size, loc, mat=s.mat(mat), bev=bev, rot=tuple(R(a) for a in rot)); o["bevsegs"] = segs; return o

    def front(s, name, pts, y0, y1, mat, bev=0.02, n=6, segs=3):
        o = s.G["prism_y"](name, s.c, s.G["rpoly"](pts, n), y0, y1, mat=s.mat(mat), bev=bev); o["bevsegs"] = segs; return o

    def side(s, name, pts, w, x, mat, bev=0.02, n=6):
        return s.G["prism"](name, s.c, s.G["rpoly"](pts, n), w, x=x, mat=s.mat(mat), bev=bev)

    def rope(s, name, pts, r, mat, cyc=False, res=6, br=1):
        o = s.G["ENV"].sweep(s.G, name, s.c, [Vector(p) for p in pts], r, mat=s.mat(mat), res=res, bres=br, cyclic=cyc); return s.tag(o)

    def cyl(s, name, r, h, loc, axis, mat, segs=24, bev=0.01):
        x, y, z = loc
        if axis == "X": return s.G["cylx"](name, s.c, r, h, y, z, x=x, segs=segs, mat=s.mat(mat), bev=bev)
        a = {"Y": (y - h / 2, y + h / 2), "Z": (z - h / 2, z + h / 2)}[axis]
        return s.G["lathe"](name, s.c, [(a[0], r), (a[1], r)], segs, x=x, z=(z if axis == "Y" else y), axis=axis, mat=s.mat(mat), bev=bev)

    # ---- flags: thin raised cloth, no real country's flag
    def slab(s, name, pts, fr, lay, mat, th=0.007):
        """flat polygon (u, v) on a frame fr = (origin, u axis, v axis, normal)"""
        O, U, V, W = fr; n = len(pts); vs = [O + U * a + V * b + W * (lay * th + d) for d in (0.0, th) for a, b in pts]
        return s.mesh(name, [tuple(v) for v in vs], [tuple(range(n))[::-1], tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], mat)

    def flag(s, name, loc, face, w, h, army=None):
        army = army or s.army; O = Vector(loc)
        U, W = {"L": ((0, 1, 0), (-1, 0, 0)), "R": ((0, 1, 0), (1, 0, 0)), "F": ((-1, 0, 0), (0, 1, 0)), "B": ((1, 0, 0), (0, -1, 0))}[face]; fr = (O, Vector(U), Vector((0, 0, 1)), Vector(W))
        a, b = w / 2, h / 2; q = lambda x0, y0, x1, y1: [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]; P = lambda i, pts, lay, m: s.slab(name + str(i), pts, fr, lay, m)
        def star(k, r1, r2, cx=0.0, cy=0.0, a0=90.0): return [(cx + (r1 if i % 2 == 0 else r2) * math.cos(R(a0 + 180.0 / k * i)), cy + (r1 if i % 2 == 0 else r2) * math.sin(R(a0 + 180.0 / k * i))) for i in range(2 * k)]
        P(0, q(-a - 0.018, -b - 0.018, a + 0.018, b + 0.018), 0, "f_obsidian")
        if army == "Sakura":
            P(1, q(-a, -b, a, b), 1, "f_ivory"); rr = b * 0.80
            for i in range(20):
                t0, t1 = R(18 * i), R(18 * (i + 1)); P(2, [(rr * math.cos(t0), rr * math.sin(t0)), (rr * math.cos(t1), rr * math.sin(t1)), (rr * 0.93 * math.cos(t1), rr * 0.93 * math.sin(t1)), (rr * 0.93 * math.cos(t0), rr * 0.93 * math.sin(t0))][::-1], 2, "f_gold")
            for i in range(5):
                t = R(90 + 72 * i); L_ = rr * 0.80; pt = [(0.06, 0.0), (0.42, -0.26), (0.72, -0.30), (0.98, -0.13), (0.86, 0.0), (0.98, 0.13), (0.72, 0.30), (0.42, 0.26)]
                P(3, [(L_ * (x * math.cos(t) - y * math.sin(t)), L_ * (x * math.sin(t) + y * math.cos(t))) for x, y in pt], 2, "f_crimson")
        elif army == "Federation":
            P(1, q(-a, -b, a, b), 1, "f_navy")
            for i in range(3): P(2, q(-a, -b * 0.90 + i * b * 0.27, a, -b * 0.90 + i * b * 0.27 + b * 0.115), 2, "f_silver")
            P(3, star(8, b * 0.62, b * 0.20, -a * 0.46, b * 0.34), 3, "f_gold"); P(4, star(4, b * 0.40, b * 0.13, -a * 0.46, b * 0.34, 135.0), 4, "f_silver")
        elif army == "Union":
            P(1, q(-a, -b * 0.45, a, b), 1, "f_crimson"); P(2, q(-a, -b, a, -b * 0.45), 1, "f_iron")
            P(3, star(5, b * 0.58, b * 0.23, 0, b * 0.26), 2, "f_gold"); P(4, star(5, b * 0.42, b * 0.165, 0, b * 0.26), 3, "f_crimson")
        elif army == "Dragon":
            P(1, [(-a, -b), (a * 0.25, -b), (-a * 0.25, b), (-a, b)], 1, "f_crimson"); P(2, [(a * 0.25, -b), (a, -b), (a, b), (-a * 0.25, b)], 1, "f_obsidian"); k = b * 1.75
            body = [(-0.42, -0.10), (-0.26, -0.34), (0.00, -0.30), (0.10, -0.10), (-0.10, 0.06), (0.02, 0.26), (0.26, 0.24)]; wd = [0.02, 0.07, 0.095, 0.10, 0.10, 0.095, 0.08]
            for (p0, w0), (p1, w1) in zip(zip(body, wd), zip(body[1:], wd[1:])):
                d = Vector((p1[0] - p0[0], p1[1] - p0[1])).normalized(); nn = Vector((-d.y, d.x)); e = d * 0.02
                P(3, [(k * (p0[0] - e.x - nn.x * w0), k * (p0[1] - e.y - nn.y * w0)), (k * (p1[0] + e.x - nn.x * w1), k * (p1[1] + e.y - nn.y * w1)), (k * (p1[0] + e.x + nn.x * w1), k * (p1[1] + e.y + nn.y * w1)), (k * (p0[0] - e.x + nn.x * w0), k * (p0[1] - e.y + nn.y * w0))], 2, "f_gold")
            for tri in ([(0.22, 0.12), (0.46, 0.16), (0.24, 0.24)], [(0.22, 0.24), (0.48, 0.24), (0.30, 0.36)], [(0.20, 0.30), (0.30, 0.34), (0.10, 0.50)], [(-0.02, -0.38), (0.12, -0.34), (0.22, -0.46)], [(-0.20, 0.02), (-0.16, 0.16), (-0.34, 0.20)], [(0.18, -0.12), (0.16, 0.00), (0.34, -0.02)]): P(4, [(k * x, k * y) for x, y in tri], 3, "f_gold")
        elif army == "Great":
            P(1, [(-a, -b), (a, -b), (-a, b)], 1, "f_emerald"); P(2, [(a, -b), (a, b), (-a, b)], 1, "f_crimson")
            for i, (t, L_, wd, lay) in enumerate(((90, 1.0, 0.20, 5), (62, 0.92, 0.19, 4), (118, 0.92, 0.19, 4), (36, 0.86, 0.17, 3), (144, 0.86, 0.17, 3), (12, 0.80, 0.14, 2), (168, 0.80, 0.14, 2))):
                k = b * 1.18; pet = [(0.0, 0.0), (0.30, -wd), (0.62, -wd * 0.95), (1.0, 0.0), (0.62, wd * 0.95), (0.30, wd)]
                P(3 + i, [(k * L_ * (x * math.cos(R(t)) - y * math.sin(R(t))), -b * 0.52 + k * L_ * (x * math.sin(R(t)) + y * math.cos(R(t)))) for x, y in pet], lay, "f_gold")
            P(11, q(-b * 0.72, -b * 0.72, b * 0.72, -b * 0.60), 2, "f_gold")

    # ---- the uniform itself
    def uniform(s, boots="s_leather", kneepads=True, sleeves=True):
        U = s.uni
        s.shell("UpperTorso_Jacket", 2.36, 4.05, lambda t: ((1.045 if t < 0.95 else 1.045 - (t - 0.95) * 0.9), (0.545 if t < 0.95 else 0.545 - (t - 0.95) * 0.9)), U, rings=19, N=44, p=7.0, amp=0.040, fz=3.2, fa=0.9, spots=((2.55, 0.25, 0.9),), seed=2.0)
        s.tube("UpperTorso_Collar", 3.95, 4.17, 0.66, 0.62, 0.05, U, N=48, p=3.2, f0=lambda t: 0.03 * t, wob=0.03)
        s.shell("LowerTorso_Waist", 1.96, 2.44, lambda t: (1.022, 0.522), U, rings=6, N=40, p=7.0, amp=0.025, seed=5.0)
        for sg, nm in ((1, "Right"), (-1, "Left")):
            sd = 7.0 + sg
            s.shell(nm + "UpperArm_Sleeve", 2.75, 4.00, lambda t: ((0.545 if t < 0.94 else 0.545 - (t - 0.94) * 0.7), (0.545 if t < 0.94 else 0.545 - (t - 0.94) * 0.7)), U, rings=16, N=32, cx=sg * 1.5, amp=0.050, spots=((2.95, 0.22, 1.1), (3.75, 0.2, 0.5)), seed=sd)
            s.shell(nm + "LowerArm_Sleeve", 2.36, 3.33, lambda t: (0.523 + 0.012 * t, 0.523 + 0.012 * t), U, rings=13, N=32, cx=sg * 1.5, amp=0.045, spots=((3.1, 0.2, 0.9), (2.5, 0.16, 0.9)), seed=sd + 3)
            s.tube(nm + "LowerArm_Cuff", 2.27, 2.45, 0.535, 0.535, 0.03, U, N=40, p=5.0, cx=sg * 1.5, wob=0.015); s.box(nm + "LowerArm_Tab", (0.03, 0.26, 0.09), (sg * (1.5 + 0.545), 0.05, 2.36), s.strap, 0.01)
            s.shell(nm + "Hand_Glove", 1.985, 2.33, lambda t: (0.522, 0.522), s.gloves, rings=4, N=28, cx=sg * 1.5, amp=0.02, seed=sd + 9)
            s.box(nm + "Hand_Knuckle", (0.07, 0.62, 0.15), (sg * (1.5 + 0.52), 0.06, 2.16), "s_rubber", 0.03, segs=3)
            for i in range(3): s.box(nm + "Hand_Rib", (0.02, 0.10, 0.12), (sg * (1.5 + 0.56), -0.14 + i * 0.20, 2.16), "s_black", 0.01)
            s.shell(nm + "UpperLeg_Trouser", 0.93, 2.20, lambda t: (0.512 + 0.012 * (1 - t), 0.530, sg * 0.012, 0.0), U, rings=16, N=32, cx=sg * 0.5, amp=0.045, spots=((1.12, 0.2, 1.1), (2.0, 0.2, 0.7)), seed=sd + 12)
            s.shell(nm + "LowerLeg_Trouser", 0.52, 1.41, lambda t: (0.512 + 0.040 * math.exp(-((t - 0.16) / 0.14) ** 2), 0.505 + 0.045 * math.exp(-((t - 0.16) / 0.14) ** 2)), U, rings=13, N=32, cx=sg * 0.5, amp=0.045, spots=((0.66, 0.14, 1.2), (1.25, 0.16, 0.8)), seed=sd + 15)
            x = sg * (0.5 + 0.535)
            s.box(nm + "UpperLeg_Pocket", (0.10, 0.56, 0.52), (x - sg * 0.01, 0.0, 1.50), U, 0.035, segs=3); s.box(nm + "UpperLeg_Flap", (0.05, 0.60, 0.17), (x + sg * 0.045, 0.0, 1.735), U, 0.018)
            for dy in (-0.18, 0.18): s.cyl(nm + "UpperLeg_Button", 0.030, 0.02, (x + sg * 0.075, dy, 1.70), "X", "s_black", 12, 0.004)
            if kneepads:
                s.front(nm + "LowerLeg_Pad", [(sg * 0.5 - 0.30, 1.02, 0.10), (sg * 0.5 + 0.30, 1.02, 0.10), (sg * 0.5 + 0.34, 1.30, 0.12), (sg * 0.5 + 0.24, 1.50, 0.12), (sg * 0.5 - 0.24, 1.50, 0.12), (sg * 0.5 - 0.34, 1.30, 0.12)], 0.50, 0.63, s.gear, 0.03)
                s.front(nm + "LowerLeg_Cap", [(sg * 0.5 - 0.22, 1.08, 0.10), (sg * 0.5 + 0.22, 1.08, 0.10), (sg * 0.5 + 0.25, 1.28, 0.10), (sg * 0.5 + 0.17, 1.43, 0.10), (sg * 0.5 - 0.17, 1.43, 0.10), (sg * 0.5 - 0.25, 1.28, 0.10)], 0.60, 0.69, "s_black", 0.035)
                for z in (1.10, 1.38): s.tube(nm + "LowerLeg_Strap", z - 0.035, z + 0.035, 0.548, 0.560, 0.02, s.strap, N=36, p=5.0, cx=sg * 0.5, rings=1)
            # boots: shaft with laces, toe cap, sole with tread
            s.shell(nm + "LowerLeg_Boot", 0.16, 0.62, lambda t: (0.515, 0.525), boots, rings=6, N=32, cx=sg * 0.5, amp=0.018, seed=sd + 18)
            s.box(nm + "LowerLeg_Tongue", (0.24, 0.05, 0.42), (sg * 0.5, 0.535, 0.38), boots, 0.02)
            for i in range(4): s.rope(nm + "LowerLeg_Lace", [(sg * 0.5 - 0.15, 0.545, 0.24 + i * 0.10), (sg * 0.5, 0.585, 0.27 + i * 0.10), (sg * 0.5 + 0.15, 0.545, 0.24 + i * 0.10)], 0.014, s.strap, res=3, br=1)
            s.shell(nm + "Foot_Boot", 0.05, 0.36, lambda t: (0.530, 0.575 - 0.045 * t, 0.0, 0.035 * (1 - t)), boots, rings=5, N=32, cx=sg * 0.5, p=5.0, amp=0.012, seed=sd + 21)
            s.front(nm + "Foot_Toe", [(sg * 0.5 - 0.42, 0.06, 0.08), (sg * 0.5 + 0.42, 0.06, 0.08), (sg * 0.5 + 0.34, 0.29, 0.14), (sg * 0.5 - 0.34, 0.29, 0.14)], 0.50, 0.655, boots, 0.05)
            so = s.shell(nm + "Foot_Sole", -0.005, 0.075, lambda t: (0.545, 0.600, 0.0, 0.040), "s_rubber", rings=1, cx=sg * 0.5, p=5.0)
            s.G["cut"](so, s.G["join"]([s.box("t", (1.3, 0.055, 0.05), (sg * 0.5, -0.50 + i * 0.13, 0.0), "s_rubber", 0.0) for i in range(9)]))
        s.tube("LowerTorso_Belt", 2.17, 2.33, 1.055, 0.555, 0.03, s.strap, N=64, p=7.0, rings=1)
        s.box("LowerTorso_Buckle", (0.24, 0.05, 0.17), (0, 0.565, 2.25), "s_steel", 0.02); s.box("LowerTorso_Buckle", (0.12, 0.06, 0.11), (0, 0.575, 2.25), "s_black", 0.015)

    # ---- pouches and vests
    def pouch(s, name, w, d, h, loc, face, mat, flap=True, buckle=True):
        """a cloth pouch; face F/B/L/R = which way it looks"""
        x, y, z = loc; a = {"F": 0, "B": 180, "R": -90, "L": 90}[face]; T = Matrix.Translation((x, y, z)) @ Matrix.Rotation(R(a), 4, 'Z')
        obs = [s.box(name, (w, d, h), (0, d / 2, 0), mat, min(w, d, h) * 0.22, segs=3)]
        if flap: obs.append(s.box(name + "Flap", (w * 1.05, d * 0.36, h * 0.34), (0, d * 0.92, h * 0.34), mat, 0.022)); obs.append(s.box(name + "FlapTop", (w * 1.05, d * 1.08, h * 0.09), (0, d * 0.56, h * 0.50), mat, 0.02))
        if buckle: obs.append(s.box(name + "Strap", (w * 0.24, 0.014, h * 0.60), (0, d * 1.11 if flap else d + 0.01, -h * 0.04), s.strap, 0.004)); obs.append(s.box(name + "Clip", (w * 0.32, 0.030, h * 0.12), (0, d * 1.13 if flap else d + 0.015, h * 0.05), "s_black", 0.008))
        for o in obs: o.data.transform(Matrix.Translation(o.location) @ o.rotation_euler.to_matrix().to_4x4()); o.location = (0, 0, 0); o.rotation_euler = (0, 0, 0); o.data.transform(T)
        return obs

    def molle(s, name, x0, x1, zs, y, sg, mat=None):
        for z in zs:
            s.box(name, (x1 - x0, 0.016, 0.062), ((x0 + x1) / 2, y + sg * 0.008, z), mat or s.strap, 0.0); k = max(2, int((x1 - x0) / 0.20))
            for i in range(k + 1): s.box(name + "Tack", (0.018, 0.024, 0.070), (x0 + 0.012 + (x1 - x0 - 0.024) * i / k, y + sg * 0.010, z), mat or s.strap, 0.0)

    def carrier(s, mat, mags="s_mag", n=3, flap=False, collar=False, tall=0.50, opt=""):
        p = "UpperTorso" + opt + "_"
        s.front(p + "PlateF", [(-0.64, 2.60, 0.10), (0.64, 2.60, 0.10), (0.68, 3.34, 0.12), (0.47, 3.84, 0.10), (-0.47, 3.84, 0.10), (-0.68, 3.34, 0.12)], 0.50, 0.685, mat, 0.055, segs=4)
        s.front(p + "PlateB", [(-0.66, 2.58, 0.10), (0.66, 2.58, 0.10), (0.70, 3.36, 0.12), (0.49, 3.88, 0.10), (-0.49, 3.88, 0.10), (-0.70, 3.36, 0.12)], -0.685, -0.50, mat, 0.055, segs=4)
        s.tube(p + "Cummer", 2.64, 3.10, 1.085, 0.585, 0.045, mat, N=64, p=7.0, rings=3, wob=0.01)
        for sg in (1, -1):
            s.side(p + "Strap", [(0.66, 3.62), (0.675, 3.92, 0.10), (0.50, 4.085, 0.10), (-0.50, 4.085, 0.10), (-0.675, 3.92, 0.10), (-0.66, 3.62), (-0.60, 3.62), (-0.60, 3.90, 0.06), (-0.46, 4.02, 0.06), (0.46, 4.02, 0.06), (0.60, 3.90, 0.06), (0.60, 3.62)], 0.25, sg * 0.79 if collar else sg * 0.80, mat, 0.018)
            s.side(p + "PadS", [(0.36, 4.03, 0.05), (0.34, 4.14, 0.06), (-0.34, 4.14, 0.06), (-0.36, 4.03, 0.05)], 0.31, sg * 0.80, mat, 0.03)
            for z in (2.74, 2.87, 3.00): s.box(p + "SideWeb", (0.016, 0.62, 0.062), (sg * 1.092, 0, z), s.strap, 0.0)
            s.box(p + "Buckle", (0.15, 0.04, 0.10), (sg * 0.78, 0.69, 3.70), "s_black", 0.012)
        s.molle(p + "WebF", -0.52, 0.52, (3.24, 3.36, 3.48), 0.685, 1); s.molle(p + "WebB", -0.56, 0.56, (2.76, 2.90, 3.04, 3.18, 3.32, 3.46), -0.685, -1)
        w = 1.14 / n
        for i in range(n):
            x = -0.57 + w * (i + 0.5); s.pouch(p + "Mag", w * 0.92, 0.17, tall, (x, 0.685, 2.62 + tall / 2), "F", mat, flap=flap, buckle=flap)
            if not flap:
                s.box(p + "MagTop", (w * 0.66, 0.105, 0.16), (x, 0.775, 2.62 + tall + 0.05), mags, 0.018); s.rope(p + "Bungee", [(x - w * 0.22, 0.862, 2.62 + tall * 0.7), (x - w * 0.10, 0.86, 2.62 + tall + 0.16), (x + w * 0.10, 0.86, 2.62 + tall + 0.16), (x + w * 0.22, 0.862, 2.62 + tall * 0.7)], 0.012, "s_black", res=4, br=1)

    def radio(s, x=-0.62, opt=""):
        p = "UpperTorso" + opt + "_"; s.pouch(p + "RadioP", 0.25, 0.17, 0.46, (x, -0.685, 3.40), "B", s.gear, flap=False, buckle=True); s.box(p + "Radio", (0.20, 0.12, 0.30), (x, -0.775, 3.72), "s_black", 0.02)
        s.cyl(p + "RadioKnob", 0.035, 0.07, (x + 0.05, -0.775, 3.90), "Z", "s_black", 16, 0.006); s.rope(p + "Antenna", [(x - 0.05, -0.775, 3.86), (x - 0.06, -0.80, 4.35), (x - 0.10, -0.86, 4.90)], 0.014, "s_black", res=5, br=1)
        s.rope(p + "Cable", [(x + 0.04, -0.78, 3.88), (x - 0.10, -0.60, 4.12), (x - 0.12, 0.30, 4.16), (x - 0.05, 0.66, 3.86), (x + 0.06, 0.72, 3.62)], 0.014, "s_black", res=6, br=1); s.box(p + "Ptt", (0.12, 0.06, 0.17), (x + 0.08, 0.725, 3.56), "s_black", 0.02)

    def beltkit(s, mat, holster=True, opt=""):
        p = "LowerTorso" + opt + "_"
        s.pouch(p + "PouchL", 0.44, 0.17, 0.36, (-1.05, 0.12, 2.16), "L", mat); s.pouch(p + "PouchB", 0.50, 0.18, 0.34, (-0.45, -0.555, 2.16), "B", mat); s.pouch(p + "PouchB2", 0.36, 0.16, 0.32, (0.30, -0.555, 2.16), "B", mat, buckle=False)
        if holster:
            s.side(p + "Holster", [(0.20, 2.30, 0.05), (-0.22, 2.30, 0.05), (-0.20, 1.98, 0.06), (0.02, 1.70, 0.06), (0.17, 1.70, 0.06)], 0.17, 1.15, "s_black", 0.03); s.side(p + "Pistol", [(-0.02, 2.30), (-0.20, 2.30), (-0.30, 2.50, 0.05), (-0.14, 2.52, 0.05)], 0.11, 1.15, "s_mag", 0.015)
        else: s.cyl(p + "Canteen", 0.17, 0.36, (1.14, -0.05, 2.12), "Z", mat, 24, 0.05); s.cyl(p + "CanteenCap", 0.07, 0.08, (1.14, -0.05, 2.34), "Z", "s_black", 16, 0.01)

    def pack(s, mat, opt="_Pack"):
        p = "UpperTorso" + opt + "_"; q = [(-0.60, 2.55, 0.16), (0.60, 2.55, 0.16), (0.58, 3.70, 0.22), (-0.58, 3.70, 0.22)]
        s.front(p + "Body", q, -1.20, -0.70, mat, 0.10, segs=4); s.front(p + "Front", [(-0.44, 2.62, 0.12), (0.44, 2.62, 0.12), (0.42, 3.15, 0.14), (-0.42, 3.15, 0.14)], -1.42, -1.16, mat, 0.07, segs=4); s.front(p + "Lid", [(-0.56, 3.55, 0.10), (0.56, 3.55, 0.10), (0.50, 3.92, 0.16), (-0.50, 3.92, 0.16)], -1.16, -0.72, mat, 0.09, segs=4)
        s.shell(p + "Roll", -0.62, 0.62, lambda t: (0.165, 0.165), s.gear, rings=14, N=20, p=2.0, amp=0.03, seed=30.0); o = s.c.objects[p + "Roll"]; o.data.transform(Matrix.Translation((0, -0.98, 2.40)) @ Matrix.Rotation(R(90), 4, 'Y'))
        for sg in (1, -1):
            s.pouch(p + "Side", 0.36, 0.17, 0.50, (sg * 0.58, -0.94, 2.96), "R" if sg > 0 else "L", mat); s.box(p + "Str", (0.06, 0.03, 1.05), (sg * 0.30, -1.215, 3.22), s.strap, 0.006); s.box(p + "RollStr", (0.07, 0.36, 0.36), (sg * 0.36, -0.98, 2.40), s.strap, 0.10, segs=3)
        for z in (3.26, 3.38, 3.50): s.box(p + "Web", (0.90, 0.016, 0.06), (0, -1.205, z), s.strap, 0.0)

    # ---- headgear
    def dome(s, name, mat, rx=0.665, ry=0.700, zc=4.66, top=5.36, edge=None, p=2.35, N=48, M_=12, th=0.055, amp=0.0, seed=0.0, k=2.5):
        """a helmet shell over the head; edge(angle) = height of the rim (angle 0 = +X, 90 = front)"""
        q = contour(1.0, 1.0, p, N); V, F = [], []
        for i in range(M_ + 1):
            for x, y in q:
                a = math.degrees(math.atan2(y, x)); ze = edge(a); t = i / M_; z = ze + (top - ze) * math.sin(t * math.pi / 2); h = max(0.0, (z - zc) / (top - zc)); f = max(0.0, 1 - h ** k) ** (1 / k) if z > zc else 1 - 0.05 * ((zc - z) / 0.4) ** 2
                if i == M_: f = 0.02
                d = amp * noise.noise(Vector((x * 2.4 + seed, y * 2.4, z * 2.4))) if amp else 0.0; V.append((x * (rx * f + d), y * (ry * f + d), z))
        for i in range(M_):
            for j in range(N): F.append((i * N + j, i * N + (j + 1) % N, (i + 1) * N + (j + 1) % N, (i + 1) * N + j))
        F.append(tuple(range(M_ * N, (M_ + 1) * N))); o = s.mesh(name, V, F, mat); md = o.modifiers.new("s", 'SOLIDIFY'); md.thickness = th; md.offset = -1; s.G["_apply"](o, md); return s.tag(o)

    def arc(s, name, rx, ry, z0, z1, a0, a1, th, mat, n=30, m=4, bow=0.0, amp=0.0, seed=0.0, p=2.35, bev=0.0):
        """a curved slab around the head from angle a0 to a1 (90 = front)"""
        V, F = [], []
        def pt(a, r_, z):
            c, q = math.cos(R(a)), math.sin(R(a)); f = 1 / (abs(c) ** p + abs(q) ** p) ** (1 / p); d = amp * (noise.noise(Vector((c * 5 + seed, q * 5, z * 5))) + 0.6 * noise.noise(Vector((c * 13 + seed, q * 13, z * 13)))) if amp else 0.0; return (c * f * (rx + r_ + d), q * f * (ry + r_ + d), z)
        for sd in (0, 1):
            for i in range(m + 1):
                for j in range(n + 1): t = i / m; V.append(pt(a0 + (a1 - a0) * j / n, (th if sd else 0) + bow * math.sin(math.pi * t) * sd, z0 + (z1 - z0) * t))
        at = lambda sd, i, j: sd * (m + 1) * (n + 1) + i * (n + 1) + j
        for i in range(m):
            for j in range(n): F.append((at(1, i, j), at(1, i, j + 1), at(1, i + 1, j + 1), at(1, i + 1, j))[::1]); F.append((at(0, i, j + 1), at(0, i, j), at(0, i + 1, j), at(0, i + 1, j + 1)))
            F.append((at(0, i, 0), at(1, i, 0), at(1, i + 1, 0), at(0, i + 1, 0))); F.append((at(1, i, n), at(0, i, n), at(0, i + 1, n), at(1, i + 1, n)))
        for j in range(n): F.append((at(0, 0, j), at(0, 0, j + 1), at(1, 0, j + 1), at(1, 0, j))); F.append((at(1, m, j), at(1, m, j + 1), at(0, m, j + 1), at(0, m, j)))
        return s.mesh(name, V, F, mat, bev)

    def goggles(s, p, z=5.00, lift=0.03):
        rx, ry = 0.70, 0.735; s.arc(p + "GogStrap", rx - 0.02, ry - 0.02, z - 0.05, z + 0.05, 118, 422, 0.025, s.strap, n=44, m=1)
        s.arc(p + "GogFrame", rx - 0.02, ry - 0.01 + lift, z - 0.15, z + 0.14, 44, 136, 0.085, "s_black", n=22, m=6, bow=0.03, bev=0.02); s.arc(p + "GogLens", rx + 0.035, ry + 0.045 + lift, z - 0.105, z + 0.10, 52, 128, 0.04, "s_lens", n=22, m=6, bow=0.03)

    def headset(s, p, mat="s_gearblk"):
        for sg in (1, -1):
            o = s.shell(p + "Cup", -0.10, 0.10, lambda t: (0.19 - 0.05 * abs(2 * t - 1) ** 3, 0.24 - 0.05 * abs(2 * t - 1) ** 3), "s_black", rings=6, N=28, p=3.0); o.data.transform(Matrix.Translation((sg * 0.655, 0.0, 4.50)) @ Matrix.Rotation(R(90), 4, 'Y')); s.box(p + "CupArm", (0.05, 0.07, 0.34), (sg * 0.70, -0.02, 4.80), "s_black", 0.015)
        s.rope(p + "Boom", [(-0.70, 0.10, 4.40), (-0.66, 0.48, 4.24), (-0.36, 0.72, 4.20), (-0.16, 0.755, 4.205)], 0.016, "s_black", res=6, br=1); o = s.shell(p + "Mic", 0, 0.12, lambda t: (0.042, 0.042), "s_black", rings=3, N=12, p=2.0); o.data.transform(Matrix.Translation((-0.20, 0.755, 4.205)) @ Matrix.Rotation(R(90), 4, 'Y'))

    def chin(s, p, y=0.12):
        for sg in (1, -1): s.rope(p + "Chin", [(sg * 0.63, y, 4.62), (sg * 0.61, y + 0.10, 4.28), (sg * 0.36, y + 0.34, 4.02), (0, y + 0.42, 3.985)], 0.020, s.strap, res=8, br=1)

    def mask(s, p, mat):
        s.arc(p + "Mask", 0.585, 0.590, 4.00, 4.60, 0, 360, 0.032, mat, n=44, m=5, bow=0.015, amp=0.010, seed=3.0, p=2.7)

    def fur(s, name, V0, mat):
        o = V0; me = o.data
        for v in me.vertices:
            n = v.normal; d = 0.030 * noise.noise(v.co * 9) + 0.034 * noise.noise(v.co * 21) + 0.018 * noise.noise(v.co * 43); v.co += n * d
        return o


def finish(s, fbx, do, bake, size, sub):
    groups = {}
    for o in list(s.c.objects):
        a = o.name.split("_"); g = a[0] + ("_" + a[1] if a[1] in ("Pack", "Hat", "Cap", "Mask", "Helmet", "Coat", "Band", "Scarf") and len(a) > 2 else ""); groups.setdefault(g, set()).add(g + "_")
    if do:
        import jp3; jp3.fix_finish(s.G); return s.G["finish_hq"](s.c, {k: list(v) for k, v in groups.items()}, fbx, sub=sub, size=size, bake=bake)
    per = {}
    for o in s.c.objects:
        g = max((k for k in groups if o.name.startswith(k + "_")), key=len); per[g] = per.get(g, 0) + s.G["tris"]([o])
    return {"objects": len(s.c.objects), "tris": sum(per.values()), "groups": per}


def build(G, army, finish_=False, bake=True, size=2048, sub="Weapons_v3"):
    s = Sol(G, "Sol" + army, army); U = s.uni; cover = s.gearcamo
    if army == "Sakura":
        s.uniform(boots="s_leather"); s.carrier(cover, flap=True, n=3, tall=0.46); s.radio(); s.beltkit(s.gear); s.pack(cover)
        s.flag("UpperTorso_Flag", (0.0, 0.705, 3.64), "F", 0.44, 0.28); s.flag("RightUpperArm_Flag", (2.062, 0.0, 3.66), "R", 0.46, 0.30)
        for z0, m in ((3.18, "f_ivory"), (3.29, "f_orange"), (3.40, "f_ivory")): s.tube("LeftUpperArm_Band_A", z0, z0 + 0.11, 0.585, 0.585, 0.03, m, N=40, p=5.0, cx=-1.5, rings=1, wob=0.0)
        s.dome("Head_Helmet_Shell", cover, edge=lambda a: 4.80 - 0.20 * math.exp(-((abs(a) - 0) / 50) ** 2) - 0.20 * math.exp(-((abs(a) - 180) / 50) ** 2) - 0.26 * math.exp(-((a + 90) / 45) ** 2), amp=0.02, seed=4.0)
        s.arc("Head_Helmet_Brim", 0.655, 0.690, 4.76, 4.84, 30, 150, 0.09, cover, n=26, m=2, bev=0.01); s.arc("Head_Helmet_Bandn", 0.668, 0.703, 4.98, 5.07, 0, 360, 0.018, s.strap, n=40, m=1); s.chin("Head_Helmet_"); s.goggles("Head_Helmet_", z=5.02)
    elif army == "Federation":
        s.uniform(boots="s_leather_tan"); s.carrier(s.gear, flap=False, n=3, tall=0.46); s.radio(); s.beltkit(s.gear); s.pack(s.gear)
        s.flag("UpperTorso_Flag", (0.0, 0.705, 3.64), "F", 0.44, 0.27); s.flag("RightUpperArm_Flag", (2.062, 0.0, 3.66), "R", 0.46, 0.28)
        s.dome("Head_Helmet_Shell", s.gear, edge=lambda a: 4.86 + 0.06 * math.exp(-((abs(a) - 0) / 42) ** 2) + 0.06 * math.exp(-((abs(a) - 180) / 42) ** 2) - 0.34 * math.exp(-((a + 90) / 40) ** 2), top=5.33, p=2.3)
        for sg in (1, -1):
            s.arc("Head_Helmet_Rail", 0.668, 0.703, 4.92, 5.02, -52 if sg > 0 else 180 - 52, 52 if sg > 0 else 180 + 52, 0.045, "s_black", n=20, m=1, bev=0.008); s.arc("Head_Helmet_Velcro", 0.60, 0.62, 5.10, 5.22, -30 if sg > 0 else 150, 30 if sg > 0 else 210, 0.055, s.strap, n=12, m=2)
        s.box("Head_Helmet_Shroud", (0.20, 0.08, 0.20), (0, 0.715, 5.03), "s_black", 0.02); s.box("Head_Helmet_ShroudIn", (0.10, 0.10, 0.10), (0, 0.725, 5.03), "s_steel", 0.012)
        for sg in (1, -1): s.cyl("Head_Helmet_Nvg", 0.085, 0.36, (sg * 0.13, 0.80, 5.27), "Y", "s_black", 24, 0.02); s.cyl("Head_Helmet_NvgLens", 0.066, 0.02, (sg * 0.13, 0.985, 5.27), "Y", "s_lens", 24, 0.004); s.cyl("Head_Helmet_NvgEye", 0.070, 0.09, (sg * 0.13, 0.595, 5.27), "Y", "s_rubber", 20, 0.01)
        s.box("Head_Helmet_NvgArm", (0.30, 0.10, 0.09), (0, 0.80, 5.19), "s_black", 0.02); s.box("Head_Helmet_NvgHinge", (0.09, 0.08, 0.16), (0, 0.755, 5.13), "s_black", 0.015); s.headset("Head_Helmet_"); s.chin("Head_Helmet_")
    elif army == "Union":
        s.uniform(boots="s_leather"); s.carrier(cover, flap=True, n=4, tall=0.50); s.radio(); s.beltkit(s.gear, holster=True); s.pack(s.gear)
        s.flag("UpperTorso_Flag", (0.0, 0.705, 3.64), "F", 0.44, 0.28); s.flag("RightUpperArm_Flag", (2.062, 0.0, 3.66), "R", 0.46, 0.30)
        tel = cloth("S_tel", [(0.56, 0.56, 0.54)], rough=0.92, dirt=0.35, stripes=(9.0, (0.022, 0.040, 0.105))); s.tube("UpperTorso_Tel", 3.93, 4.135, 0.60, 0.575, 0.05, tel, N=48, p=3.0, wob=0.02)
        furm = cloth("S_fur", [(0.060, 0.054, 0.050)], rough=0.96, fur=True, dirt=0.25); crown = cloth("S_crown", [(0.026, 0.030, 0.040)], rough=0.88)
        s.dome("Head_Hat_Crown", crown, rx=0.66, ry=0.69, zc=4.98, top=5.40, edge=lambda a: 4.72, p=2.4, k=3.2, amp=0.03, seed=8.0)
        s.fur("a", s.arc("Head_Hat_FurRing", 0.625, 0.65, 4.60, 4.98, 0, 360, 0.11, furm, n=84, m=7, bow=0.03, p=2.4), furm); s.fur("b", s.arc("Head_Hat_FurFront", 0.70, 0.725, 4.66, 5.24, 42, 138, 0.085, furm, n=34, m=11, bow=0.035, p=2.4), furm)
        for a in (0, 180): s.fur("c", s.arc("Head_Hat_FurEar", 0.70, 0.70, 4.62, 5.28, a - 44, a + 44, 0.085, furm, n=30, m=12, bow=0.035, p=2.4), furm)
        s.rope("Head_Hat_Tie", [(-0.62, 0, 5.30), (-0.30, 0.02, 5.44), (0, 0, 5.46), (0.30, -0.02, 5.44), (0.62, 0, 5.30)], 0.018, crown, res=8, br=1); s.rope("Head_Hat_Bow", [(0, 0, 5.46), (0.14, 0.12, 5.50), (0.16, -0.02, 5.47), (0, 0, 5.46), (-0.14, 0.12, 5.50), (-0.16, -0.02, 5.47), (0, 0, 5.46)], 0.016, crown, res=6, br=1)
        fr = (Vector((0, 0.852, 5.00)), Vector((-1, 0, 0)), Vector((0, 0, 1)), Vector((0, 1, 0)))
        for r_, lay, m in ((0.135, 0, "f_gold"), (0.108, 1, "f_crimson")): s.slab("Head_Hat_Star", [((r_ if i % 2 == 0 else r_ * 0.40) * math.cos(R(90 + 36 * i)), (r_ if i % 2 == 0 else r_ * 0.40) * math.sin(R(90 + 36 * i))) for i in range(10)], fr, lay, m, th=0.022)
        s.dome("Head_Helmet_Shell", cover, edge=lambda a: 4.82 - 0.16 * math.exp(-((abs(a) - 0) / 46) ** 2) - 0.16 * math.exp(-((abs(a) - 180) / 46) ** 2) - 0.28 * math.exp(-((a + 90) / 45) ** 2), amp=0.022, seed=14.0); s.goggles("Head_Helmet_", z=5.03); s.chin("Head_Helmet_"); s.headset("Head_Helmet_")
        s.mask("Head_Mask_", cloth("S_mask", [(0.020, 0.020, 0.022)], weave=140.0, dirt=0.3))
    elif army == "Dragon":
        s.uniform(boots="s_leather"); s.carrier(cover, flap=False, n=3, tall=0.50, mags="s_mag"); s.radio(); s.beltkit(s.gear); s.pack(cover)
        s.flag("UpperTorso_Flag", (0.0, 0.705, 3.64), "F", 0.44, 0.28); s.flag("RightUpperArm_Flag", (2.062, 0.0, 3.66), "R", 0.46, 0.30)
        for z0, m in ((3.20, "f_crimson"), (3.30, "f_gold"), (3.36, "f_crimson")): s.tube("LeftUpperArm_Band_A", z0, z0 + (0.06 if m == "f_gold" else 0.10), 0.585, 0.585, 0.03, m, N=40, p=5.0, cx=-1.5, rings=1)
        s.dome("Head_Helmet_Shell", cover, edge=lambda a: 4.84 - 0.05 * math.exp(-((abs(a) - 0) / 40) ** 2) - 0.05 * math.exp(-((abs(a) - 180) / 40) ** 2) - 0.32 * math.exp(-((a + 90) / 42) ** 2), top=5.37, p=2.5, amp=0.012, seed=21.0)
        for sg in (1, -1): s.arc("Head_Helmet_Rail", 0.672, 0.707, 4.90, 5.01, -50 if sg > 0 else 130, 50 if sg > 0 else 230, 0.045, "s_black", n=20, m=1, bev=0.008)
        s.box("Head_Helmet_Shroud", (0.22, 0.07, 0.17), (0, 0.72, 5.05), "s_black", 0.02); s.headset("Head_Helmet_"); s.chin("Head_Helmet_"); s.goggles("Head_Helmet_", z=5.08, lift=0.05); s.mask("Head_Mask_", cloth("S_mask", [(0.050, 0.056, 0.066)], weave=140.0, dirt=0.3))
    elif army == "Great":
        s.uniform(boots="s_leather", kneepads=False); s.beltkit(s.gear, holster=False); s.pack(s.gear); g = s.gear
        # chest rig: four pouches, crossed back
        s.tube("UpperTorso_RigBand", 2.66, 3.16, 1.075, 0.575, 0.035, g, N=64, p=7.0, rings=3, wob=0.01)
        for i in range(4): s.pouch("UpperTorso_Mag", 0.30, 0.20, 0.62, (-0.51 + i * 0.34, 0.575, 2.96), "F", g, flap=True, buckle=True)
        for sg in (1, -1): s.pouch("UpperTorso_SideP", 0.38, 0.15, 0.40, (sg * 1.07, 0.05, 2.90), "R" if sg > 0 else "L", g)
        for sg in (1, -1): s.side("UpperTorso_Strap", [(0.60, 3.10), (0.585, 3.95, 0.12), (0.46, 4.085, 0.10), (-0.46, 4.085, 0.10), (-0.585, 3.95, 0.12), (-0.60, 3.10), (-0.55, 3.10), (-0.545, 3.92, 0.08), (-0.44, 4.04, 0.06), (0.44, 4.04, 0.06), (0.545, 3.92, 0.08), (0.55, 3.10)], 0.20, sg * 0.79, g, 0.014)
        s.radio(); s.flag("RightUpperArm_Flag", (2.062, 0.0, 3.66), "R", 0.46, 0.30); s.flag("UpperTorso_Flag", (-0.45, 0.560, 3.52), "F", 0.38, 0.25)
        s.dome("Head_Hat_Crown", U, rx=0.655, ry=0.690, zc=5.02, top=5.36, edge=lambda a: 4.74, p=2.3, k=4.0, amp=0.035, seed=31.0)
        N, V, F = 72, [], []; prof = [(0.60, 4.80), (0.80, 4.775), (0.98, 4.745), (1.06, 4.735), (1.06, 4.705), (0.98, 4.71), (0.80, 4.74), (0.60, 4.765)]
        for i in range(N):
            a = 2 * math.pi * i / N; w = 0.055 * math.sin(2 * a + 0.6) + 0.030 * math.sin(3 * a + 1.0) + 0.012 * math.sin(7 * a)
            for r_, z in prof: k = max(0.0, (r_ - 0.62) / 0.44); V.append((math.cos(a) * r_, math.sin(a) * (r_ + 0.03), z + w * k * 1.6 - 0.03 * k))
        m = len(prof)
        for i in range(N):
            for j in range(m): F.append((i * m + j, ((i + 1) % N) * m + j, ((i + 1) % N) * m + (j + 1) % m, i * m + (j + 1) % m))
        s.mesh("Head_Hat_Brim", V, F, U); s.arc("Head_Hat_Loops", 0.660, 0.695, 4.83, 4.93, 0, 360, 0.022, s.strap, n=40, m=1); s.chin("Head_Hat_")
        for i in range(10): a = 36 * i + 9; s.box("Head_Hat_Loop", (0.045, 0.045, 0.12), (0.69 * math.cos(R(a)), 0.725 * math.sin(R(a)), 4.88), s.strap, 0.008, rot=(0, 0, a))
        sc = cloth("S_scarf", [(0.50, 0.49, 0.46)], rough=0.94, dirt=0.4, stripes=(5.0, (0.030, 0.030, 0.034), (0.10, 0.10, 0.105)))
        s.arc("UpperTorso_Scarf_Wrap", 0.60, 0.60, 3.92, 4.20, 0, 360, 0.12, sc, n=48, m=6, bow=0.06, amp=0.055, seed=6.0, p=2.4); s.front("UpperTorso_Scarf_Fall", [(-0.26, 4.02, 0.08), (0.30, 4.02, 0.08), (0.20, 3.38, 0.05), (-0.06, 3.46, 0.05)], 0.60, 0.72, sc, 0.035)
    return finish(s, "Sol" + army + ".fbx", finish_, bake, size, sub)


def mannequin(G, under=(0.1, 0.1, 0.1)):
    """the bare R15 block person, for the pictures only"""
    c = bpy.data.collections.new("Manne"); bpy.context.scene.collection.children.link(c); sk = bpy.data.materials.new("skin"); sk.use_nodes = True; b = sk.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (0.62, 0.38, 0.25, 1); b.inputs["Roughness"].default_value = 0.6
    dk = bpy.data.materials.new("eye"); dk.use_nodes = True; dk.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.01, 0.01, 0.01, 1)
    def bx(n, sz, loc, m=sk, bv=0.08):
        o = G["box"](n, c, sz, loc, mat=m, bev=bv); md = o.modifiers.new("b", 'BEVEL'); md.width = bv; md.segments = 5; return o
    un = bpy.data.materials.new("under"); un.use_nodes = True; un.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*[v * 0.8 for v in under], 1)
    bx("H", (1.14, 1.14, 1.14), (0, 0, 4.586), bv=0.32); bx("T", (2, 1, 1.6), (0, 0, 3.2), un); bx("L", (2, 1, 0.4), (0, 0, 2.2), un)
    for sg in (1, -1):
        for n, sz, loc in (("UA", (1, 1, 1.169), (1.5, 0, 3.369)), ("LA", (1, 1, 1.052), (1.5, 0, 2.776)), ("HA", (1, 1, 0.3), (1.5, 0, 2.15)), ("UL", (1, 1, 1.217), (0.5, 0, 1.579)), ("LL", (1, 1, 1.193), (0.5, 0, 0.799)), ("F", (1, 1, 0.3), (0.5, 0, 0.15))): bx(n, sz, (loc[0] * sg, loc[1], loc[2]), un)
        bx("E", (0.10, 0.04, 0.17), (sg * 0.20, 0.565, 4.66), dk, 0.02); bx("Br", (0.20, 0.03, 0.04), (sg * 0.21, 0.568, 4.82), dk, 0.01)
    bx("Mo", (0.24, 0.03, 0.035), (0, 0.568, 4.30), dk, 0.01)
    return c
