# afv_kit.py - tracked fighting vehicles for The Last Noobian (Dec 26 2026)
#   blender -b --factory-startup --python afv_kit.py -- bradley | bmp3  [--nobake] [--size 2048] [--noprev] [--quick]
# TLN_Bradley (Pacific Coalition) after the M2A4E1: wide, flat plates, sharp edges, tiles all over it.
# TLN_BMP3    (Iron Pact) after the BMP-3: low, a boat's nose, a round turret, a long gun next to a thin one.
# No badges, no numbers, no real flags. Same rules as veh_kit (metres, nose -Y, up +Z, the vehicle's right at -X).
#   * The paint is neutral: the colour maps come out with alpha (SurfaceAppearance.AlphaMode = Overlay), so the colour of the
#     MeshPart is the paint and the map only adds dirt, wear, shadow and everything that is not painted.
#   * Track links, road wheels, sprockets, idlers and rollers are baked once ("Run" set) and copied.
#   * Each track comes three times, a third of a link apart: the game shows one of them at a time, so it runs.
import os, sys, json, time, traceback, math
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "veh_kit.py")
_g = {"__name__": "veh_kit_lib", "__file__": SRC}
exec(compile(open(SRC, encoding="utf-8").read(), SRC, "exec"), _g)
globals().update({k: v for k, v in _g.items() if not k.startswith("__")})
import bpy, bmesh
import numpy as np
from mathutils import Vector, Matrix

P0 = 0.18      # the neutral paint, linear
KINDS.update({
    "vp":  dict(base=(P0, P0, P0), camo=1, camo2=(P0 * .60, P0 * .60, P0 * .60), camoscale=0.42, wear=(0.36, 0.35, 0.33), metal=0, rough=0.66, edge=0.55, scratch=0.22, patch=0.18, dirt=0.75, dirtz=1.05, mud=(0.105, 0.085, 0.058)),
    "vpd": dict(base=(P0 * .86,) * 3, wear=(0.34, 0.33, 0.31), metal=0, rough=0.62, edge=0.7, scratch=0.3, patch=0.2, dirt=0.75, dirtz=1.05, mud=(0.105, 0.085, 0.058)),
    "gunsteel": dict(base=(0.040, 0.041, 0.043), wear=(0.17, 0.17, 0.17), metal=1, rough=0.55, edge=0.8, scratch=0.3),
    "track": dict(base=(0.052, 0.047, 0.042), wear=(0.24, 0.235, 0.22), metal=1, rough=0.62, edge=1.0, scratch=0.5, mottle=0.5),
    "pad": dict(base=(0.016, 0.016, 0.016), wear=(0.05, 0.045, 0.04), metal=0, rough=0.9, stipple=0.25, edge=0.5, mottle=0.4),
    "lens": dict(base=(0.018, 0.030, 0.040), wear=(0.05, 0.05, 0.05), metal=0, rough=0.12, edge=0.0),
    "lensr": dict(base=(0.085, 0.020, 0.016), wear=(0.05, 0.05, 0.05), metal=0, rough=0.14, edge=0.0),
    "tarp": dict(base=(0.105, 0.098, 0.066), wear=(0.17, 0.16, 0.12), metal=0, rough=0.95, weave=1.0, edge=0.2, mottle=0.3),
    "strap": dict(base=(0.045, 0.043, 0.032), wear=(0.10, 0.10, 0.08), metal=0, rough=0.92, weave=0.8, edge=0.2),
    "wood_log": dict(base=(0.12, 0.075, 0.042), wear=(0.24, 0.17, 0.10), metal=0, rough=0.85, grain=1.0, edge=0.4),
    "cloth_grey": dict(base=(0.085, 0.085, 0.080), wear=(0.15, 0.15, 0.14), metal=0, rough=0.95, weave=1.0, edge=0.2),
    "cable": dict(base=(0.09, 0.088, 0.084), wear=(0.24, 0.24, 0.24), metal=1, rough=0.55, edge=0.5),
    "lightglass": dict(base=(0.50, 0.50, 0.46), wear=(0.5, 0.5, 0.5), metal=0, rough=0.2, edge=0.0),
    "interior": dict(base=(0.23, 0.26, 0.235), wear=(0.32, 0.33, 0.33), metal=0, rough=0.6, edge=0.6, scratch=0.3, patch=0.3),
})
PAINT = ("vp", "vpd")
HARD = {"tub", "upper", "glplate", "wedge", "case", "deck", "tile", "body", "shell", "neck", "skirt", "sideplate", "towbox", "isu", "gsight", "pano", "bustle", "plate", "cargo", "rearbox"}
QUICK = "--quick" in sys.argv


class Bits:
    """many small simple pieces in one object: bolts, slats, rails"""
    def __init__(s): s.b = bmesh.new()
    def _add(s, tmp, m):
        me = bpy.data.meshes.new("tmpb"); tmp.transform(m); tmp.to_mesh(me); tmp.free(); s.b.from_mesh(me); bpy.data.meshes.remove(me)
    def box(s, size, loc, rot=(0, 0, 0)):
        t = bmesh.new(); bmesh.ops.create_cube(t, size=1.0)
        s._add(t, Matrix.Translation(loc) @ Matrix.Rotation(rot[2], 4, 'Z') @ Matrix.Rotation(rot[1], 4, 'Y') @ Matrix.Rotation(rot[0], 4, 'X') @ Matrix.Diagonal((*size, 1))); return s
    def cyl(s, a, b, r, segs=8, r2=None):
        a, b = Vector(a), Vector(b); d = b - a; t = bmesh.new()
        bmesh.ops.create_cone(t, cap_ends=True, segments=segs, radius1=r, radius2=r if r2 is None else r2, depth=d.length)
        s._add(t, Matrix.Translation((a + b) / 2) @ d.normalized().to_track_quat('Z', 'Y').to_matrix().to_4x4()); return s
    def bar(s, a, b, w, h, up=(0, 0, 1)):
        a, b = Vector(a), Vector(b); d = b - a; t = bmesh.new(); bmesh.ops.create_cube(t, size=1.0)
        s._add(t, Matrix.Translation((a + b) / 2) @ d.normalized().to_track_quat('Y', 'Z').to_matrix().to_4x4() @ Matrix.Diagonal((w, d.length, h, 1))); return s
    def tube(s, pts, r, segs=8):
        """a bent pipe through points"""
        pts = [Vector(p) for p in pts]; rings = []; b = s.b; prev = None
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            if prev is None: n = d.orthogonal().normalized()
            else: n = (prev - d * prev.dot(d)).normalized()
            prev = n; q = d.cross(n)
            rings.append([b.verts.new(p + (n * math.cos(2 * math.pi * k / segs) + q * math.sin(2 * math.pi * k / segs)) * r) for k in range(segs)])
        for A, B in zip(rings, rings[1:]):
            for k in range(segs): j = (k + 1) % segs; b.faces.new((A[k], A[j], B[j], B[k]))
        b.faces.new(list(reversed(rings[0]))); b.faces.new(rings[-1]); return s
    def done(s, name, c, mat, bev=0.0):
        bmesh.ops.recalc_face_normals(s.b, faces=s.b.faces[:]); return HQ["_new"](name, c, s.b, mat, bev)


def arc(p0, p1, sag, n=10, axis=(0, 0, 1)):
    p0, p1 = Vector(p0), Vector(p1); ax = Vector(axis); return [p0.lerp(p1, i / n) + ax * sag * 4 * (i / n) * (1 - i / n) for i in range(n + 1)]
def smooth(pts, k=6):
    """catmull-rom through points"""
    P = [Vector(p) for p in pts]; out = []
    for i in range(len(P) - 1):
        a, b, c_, d = P[max(i - 1, 0)], P[i], P[i + 1], P[min(i + 2, len(P) - 1)]
        for j in range(k):
            t = j / k; out.append(0.5 * ((2 * b) + (c_ - a) * t + (2 * a - 5 * b + 4 * c_ - d) * t * t + (3 * b - a - 3 * c_ + d) * t ** 3))
    return out + [P[-1]]
def plan_loft(name, c, rings, mat, bev=0.01):
    """[(z, [(x, y), ...]), ...] same number of points"""
    return loft_rings(name, c, [[(x, y, z) for (x, y) in pts] for (z, pts) in rings], mat=mat, bev=bev)
def sym(right): # (x > 0 half, front to rear) -> the whole outline
    return right + [(-x, y) for (x, y) in reversed(right)]


# ================================================================================================ running gear, once
def lathe_x(name, c, prof, segs, mat, bev=0.0): return lathe(name, c, prof, segs, x=0, z=0, axis="X", mat=mat, bev=bev)

def proto_link(c, W, PITCH, pin=0.021, horns=1, style="pad"):
    """a link in its own frame: along Y, the ground side at -Z, W wide. The path runs through the pins."""
    P = nm("PLink", "Run", "x"); L = PITCH
    b = Bits(); b.box((W * 0.94, L * 0.74, 0.030), (0, 0, 0.0))
    for s in (-1, 1): b.box((0.05, L * 0.98, 0.046), (s * (W / 2 - 0.028), 0, 0))
    b.cyl((-W / 2 + 0.004, L / 2, 0), (W / 2 - 0.004, L / 2, 0), pin, 7)
    b.box((W * 0.16, L * 0.5, 0.020), (0, 0, 0.022))
    b.done(P + "body", c, "track", 0.0)
    h = Bits()
    for x in ([0.0] if horns == 1 else [-0.05, 0.05]):
        t = bmesh.new(); bmesh.ops.create_cube(t, size=1.0)
        for v in t.verts:
            k = 0.42 if v.co.z > 0 else 1.0; v.co = Vector((v.co.x * 0.034, v.co.y * L * 0.62 * k, 0.015 + (0.075 if v.co.z > 0 else 0.0)))
        h._add(t, Matrix.Translation((x, 0, 0)))
    h.done(P + "horn", c, "track", 0.0)
    if style == "pad":
        b = Bits()
        for s in (-1, 1): b.box((W * 0.37, L * 0.66, 0.036), (s * W * 0.215, 0, -0.030))
        b.done(P + "pad", c, "pad", 0.0)
    else:
        b = Bits()
        for s in (-1, 1): b.box((W * 0.30, 0.026, 0.034), (s * W * 0.24, L * 0.22, -0.028)); b.box((W * 0.30, 0.026, 0.034), (s * W * 0.24, -L * 0.22, -0.028))
        b.box((W * 0.20, 0.026, 0.034), (0, 0, -0.028)); b.done(P + "grouser", c, "track", 0.0)

def proto_road(c, r, w, holes=0, name="PRoad", spokes=0, dish=0.05):
    """a pair of tyres with a gap for the horn; +X is the outside"""
    P = nm(name, "Run", "x"); g = 0.030
    for s in (-1, 1):
        a, b = (g, w / 2) if s > 0 else (-w / 2, -g)
        lathe_x(P + "tyre", c, [(a, r * .80), (a, r - .010), (a + .010, r), (b - .010, r), (b, r - .010), (b, r * .80)], 40, "pad")
        lathe_x(P + "rim", c, [(a + .004, r * .60), (a + .004, r * .82), (b + (.006 if s > 0 else -.0), r * .82), (b + (.006 if s > 0 else 0), r * .74), (b - (.03 if s > 0 else .0), r * .60)], 40, "vpd")
    face = lathe_x(P + "disc", c, [(-w * .28, 0), (-w * .28, r * .62), (w / 2 - .035, r * .66), (w / 2 - .035 - dish, r * .40), (w / 2 - .02 - dish * .4, r * .30), (w / 2 - .01, r * .27), (w / 2 + .012, r * .24), (w / 2 + .022, r * .20), (w / 2 + .022, 0)], 40, "vpd")
    b = Bits()
    for k in range(10):
        a = 2 * math.pi * k / 10; p = (w / 2 - .02 - dish * .4, r * .335 * math.cos(a), r * .335 * math.sin(a)); b.cyl(p, (p[0] + .022, p[1], p[2]), .0135, 6)
    for k in range(6):
        a = 2 * math.pi * k / 6; b.cyl((w / 2 + .02, r * .13 * math.cos(a), r * .13 * math.sin(a)), (w / 2 + .032, r * .13 * math.cos(a), r * .13 * math.sin(a)), .010, 6)
    if spokes:
        for k in range(spokes):
            a = 2 * math.pi * (k + .5) / spokes; b.bar((w / 2 - .030 - dish * .55, r * .36 * math.cos(a), r * .36 * math.sin(a)), (w / 2 - .018, r * .66 * math.cos(a), r * .66 * math.sin(a)), .030, .034)
    b.done(P + "bolts", c, "vpd", 0.0)
    if holes:
        for k in range(holes):
            a = 2 * math.pi * k / holes; p = (0, r * .52 * math.cos(a), r * .52 * math.sin(a)); cut(face, cyl_between("tH", c, (w * .1, p[1], p[2]), (w, p[1], p[2]), r * .085, 12, bev=0.0))

def proto_sprocket(c, r, w, teeth, name="PSprocket"):
    P = nm(name, "Run", "x")
    for s in (-1, 1):
        x = s * (w / 2 - .04); pts = []
        for k in range(teeth):
            for (da, rr) in ((-.27, r - .055), (-.13, r + .012), (.13, r + .012), (.27, r - .055)): a = 2 * math.pi * (k + da) / teeth; pts.append((rr * math.cos(a), rr * math.sin(a)))
        prism(P + "ring%d" % s, c, pts, .028, x=x, mat="track", bev=0.0)
        b = Bits()
        for k in range(teeth): a = 2 * math.pi * (k + .5) / teeth; b.cyl((x + .012, r * .66 * math.cos(a), r * .66 * math.sin(a)), (x + .026, r * .66 * math.cos(a), r * .66 * math.sin(a)), .013, 6)
        b.done(P + "bolts%d" % s, c, "steel", 0.0)
    lathe_x(P + "drum", c, [(-w * .30, 0), (-w * .30, r * .56), (w / 2 - .055, r * .60), (w / 2 - .055, r * .42), (w / 2 - .02, r * .36), (w / 2 + .010, r * .30), (w / 2 + .010, 0)], 36, "vpd")

def proto_roller(c, r, w, name="PRoller"):
    P = nm(name, "Run", "x")
    for s in (-1, 1): a, b = (.03, w / 2) if s > 0 else (-w / 2, -.03); lathe_x(P + "t%d" % s, c, [(a, r * .5), (a, r), (b, r), (b, r * .5)], 24, "pad")
    lathe_x(P + "hub", c, [(-w * .46, 0), (-w * .46, r * .52), (w * .46, r * .52), (w / 2 + .008, r * .36), (w / 2 + .008, 0)], 20, "vpd")

def hull_of(circles, n=48):
    """outside of a set of circles (y, z, r): convex hull, as points from the front bottom round"""
    pts = [(cy + r * math.cos(2 * math.pi * k / n), cz + r * math.sin(2 * math.pi * k / n)) for (cy, cz, r) in circles for k in range(n)]
    pts = sorted(set((round(a, 5), round(b, 5)) for a, b in pts)); cr = lambda o, a, b: (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lo = []
    for p in pts:
        while len(lo) > 1 and cr(lo[-2], lo[-1], p) <= 0: lo.pop()
        lo.append(p)
    up = []
    for p in reversed(pts):
        while len(up) > 1 and cr(up[-2], up[-1], p) <= 0: up.pop()
        up.append(p)
    return lo[:-1] + up[:-1]

def track_loop(front, rear, roads, tops, half, sag=0.03, step=.01):
    """closed path of the pins, front and rear: (y, z, r) of sprocket and idler. Counted along the bottom to the rear first."""
    H = hull_of([(y, z, r + half) for (y, z, r) in [front, rear] + roads])
    ys = [p[0] for p in H]; zt = max(p[1] for p in H if front[0] < p[0] < rear[0])
    loop = []
    n = len(H)
    for i in range(n):
        a, b = Vector(H[i]), Vector(H[(i + 1) % n]); L = (b - a).length; m = max(1, int(L / step))
        for j in range(m):
            p = a.lerp(b, j / m)
            if p.y > max(front[1], rear[1]) + .05 and front[0] + .12 < p.x < rear[0] - .12: # the top run hangs between the rollers
                xs = sorted([front[0]] + [t[0] for t in tops] + [rear[0]]); k = max(i_ for i_, v in enumerate(xs[:-1]) if v <= p.x); u = (p.x - xs[k]) / (xs[k + 1] - xs[k])
                za = [front[1] + front[2] + half] + [t[1] + t[2] + half for t in tops] + [rear[1] + rear[2] + half]
                p = Vector((p.x, za[k] * (1 - u) + za[k + 1] * u - sag * 4 * u * (1 - u)))
            loop.append(p)
    return loop

def lay(loop, pitch, phase):
    """matrices (in the Y Z plane) for links along the loop; the pitch is stretched a little so that they close"""
    P = loop + [loop[0]]; seg = [(b - a).length for a, b in zip(P, P[1:])]; tot = sum(seg); n = round(tot / pitch); step = tot / n; out = []
    cum = np.concatenate([[0], np.cumsum(seg)]); ys = np.array([p.x for p in P]); zs = np.array([p.y for p in P])
    at = lambda d: Vector((float(np.interp(d % tot, cum, ys)), float(np.interp(d % tot, cum, zs))))
    for i in range(n):
        d = (i + phase) * step; a, b = at(d - step / 2), at(d + step / 2); m = (a + b) / 2; t = (b - a).normalized()
        # Y of the link along the way it lies, its -Z (the ground side) to the outside
        out.append(Matrix(((1, 0, 0, 0), (0, t.x, -t.y, m.x), (0, t.y, t.x, m.y), (0, 0, 0, 1))))
    return out, n, step

def copies(c, name, proto, mats, part, st):
    """one mesh out of many copies of a baked one, with its UVs"""
    src = proto.data; nv, nl, nf = len(src.vertices), len(src.loops), len(src.polygons)
    co = np.empty(nv * 3, np.float32); src.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
    li = np.empty(nl, np.int32); src.loops.foreach_get("vertex_index", li); uv = np.empty(nl * 2, np.float32); src.uv_layers.active.data.foreach_get("uv", uv)
    nr = np.empty(nl * 3, np.float32); src.corner_normals.foreach_get("vector", nr); nr = nr.reshape(-1, 3)
    ls = np.empty(nf, np.int32); src.polygons.foreach_get("loop_start", ls); lt = np.empty(nf, np.int32); src.polygons.foreach_get("loop_total", lt)
    k = len(mats); V = np.concatenate([co @ np.array(m.to_3x3()).T + np.array(m.translation) for m in mats]); N = np.concatenate([nr @ np.array(m.to_3x3().inverted().transposed()).T for m in mats])
    me = bpy.data.meshes.new(name); me.vertices.add(nv * k); me.vertices.foreach_set("co", V.astype(np.float32).ravel()); me.loops.add(nl * k)
    flip = mats[0].determinant() < 0
    me.loops.foreach_set("vertex_index", np.concatenate([li + i * nv for i in range(k)])); me.polygons.add(nf * k)
    me.polygons.foreach_set("loop_start", np.concatenate([ls + i * nl for i in range(k)])); me.polygons.foreach_set("loop_total", np.tile(lt, k))
    ul = me.uv_layers.new(name="UVMap"); ul.data.foreach_set("uv", np.tile(uv, k)); me.update(calc_edges=True)
    me.polygons.foreach_set("use_smooth", np.ones(nf * k, bool))
    if flip: me.flip_normals()
    else:
        N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-6); me.normals_split_custom_set(N.tolist())
    for m in src.materials: me.materials.append(m)
    o = bpy.data.objects.new(name, me); c.objects.link(o); o["part"], o["set"] = part, st; return o


# ================================================================================================ finish
def paint_mask(objs, name, size):
    """white where it is painted"""
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; mats = {m for o in objs for m in o.data.materials if m}
    img = bpy.data.images.new(name + "_mask", size, size, alpha=False); img.colorspace_settings.name = "Non-Color"; keep = []
    for m in mats:
        N, L = m.node_tree.nodes, m.node_tree.links; bsdf = next(n for n in N if n.type == 'BSDF_PRINCIPLED'); out = next(n for n in N if n.type == 'OUTPUT_MATERIAL' and n.is_active_output)
        e = N.new("ShaderNodeEmission"); v = 1.0 if m.name.split("_")[1] in PAINT else 0.0; e.inputs["Color"].default_value = (v, v, v, 1); L.new(e.outputs[0], out.inputs["Surface"]); keep.append((m, e, bsdf, out))
        n = N.get("BAKE") or N.new("ShaderNodeTexImage"); n.name = "BAKE"; n.image = img; N.active = n
    HQ["_select"](objs); sc.cycles.samples = 4; bpy.ops.object.bake(type='EMIT', use_clear=True); sc.cycles.samples = 16
    for (m, e, bsdf, out) in keep: m.node_tree.links.new(bsdf.outputs[0], out.inputs["Surface"]); m.node_tree.nodes.remove(e)
    a = np.empty(size * size * 4, np.float32); img.pixels.foreach_get(a); bpy.data.images.remove(img); return a.reshape(-1, 4)[:, 0]

def s2l(x): return np.where(x <= .04045, x / 12.92, ((x + .055) / 1.055) ** 2.4)
def l2s(x): x = np.clip(x, 0, 1); return np.where(x <= .0031308, x * 12.92, 1.055 * x ** (1 / 2.4) - .055)

def overlay(path, mask, size):
    """colour map -> what lies on the paint (rgb) and how much of it (alpha)"""
    img = bpy.data.images.load(path, check_existing=False); a = np.empty(size * size * 4, np.float32); img.pixels.foreach_get(a); a = a.reshape(-1, 4)
    C = s2l(a[:, :3]); need = np.where(C < P0, 1 - C / P0, (C - P0) / (1 - P0)).max(axis=1); need = np.clip(need * 1.01, 0.004, 1)   # Roblox blends the two in linear light
    O = l2s(np.clip((C - (1 - need[:, None]) * P0) / need[:, None], 0, 1)); C = a[:, :3]
    m = np.clip(mask, 0, 1)[:, None]; al = need[:, None] * m + (1 - m); rgb = O * m + C * (1 - m)
    out = bpy.data.images.new("ov", size, size, alpha=True); out.alpha_mode = 'STRAIGHT'; out.pixels.foreach_set(np.concatenate([rgb, al], 1).astype(np.float32).ravel())
    p = path.replace("_color.png", "_overlay.png"); out.filepath_raw = p; out.file_format = 'PNG'; out.save(); bpy.data.images.remove(out); bpy.data.images.remove(img); return p

def finish_afv(c, vname, pivots, spread, anchors, size=2048, bake=True, S=S_DEFAULT):
    """spread(c, protos) makes the copies out of the baked prototypes: {name: object}"""
    t0 = time.time(); objs = [o for o in c.objects if o.type == 'MESH']
    for o in objs:
        apply_all(o); w = o.name.split("__")[2].split(".")[0]; hard = w in HARD
        if hard: HQ["bevel_obj"](o, angle=11)   # flat plates: every fold gets its edge, no soft shading over it
        else: bevel_obj(o)
        if hard: o.data.polygons.foreach_set("use_smooth", np.zeros(len(o.data.polygons), bool))
    buckets = {}
    for o in objs:
        bits = o.name.split("__"); buckets.setdefault((bits[0], bits[1].split(".")[0]), []).append(o)
    joined = {}
    for (part, st), lst in buckets.items():
        j = join(lst, "%s_%s_%s" % (vname, part, st)); shade(j); j["part"], j["set"] = part, st; joined[(part, st)] = j
    print("BUILT", round(time.time() - t0, 1)); sets = {}
    for (part, st), o in joined.items(): sets.setdefault(st, []).append(o)
    info = {"sets": {}, "tris": 0}
    for st, lst in sets.items():
        if st in UNBAKED: continue
        if st == "Run": # spread out, so that they do not shade each other
            for i, o in enumerate(lst): o.location = (0, 100 + i * 3, 0)
            HQ["_select"](lst); bpy.context.view_layer.update()
        _unwrap(lst)
        if bake:
            for o in c.objects: o.hide_render = not (o in lst or (st != "Run" and o["part"] in ("Body", "TurretYaw", "TurretGun", "RoofYaw", "RoofGun") and not (st == "Hull" and o["part"] != "Body")))
            nme = "%s_%s" % (vname, st); paths = HQ["bake_set"](lst, nme, size, sub=os.path.join("Props", "Vehicles"))
            paths["overlay"] = overlay(paths["color"], paint_mask(lst, nme, size), size)
            for o in c.objects: o.hide_render = False
            mt = baked_material(nme, paths)
            for o in lst: o.data.materials.clear(); o.data.materials.append(mt)
            info["sets"][st] = paths
        if st == "Run":
            for o in lst: o.location = (0, 0, 0)
        print("SET", st, round(time.time() - t0, 1))
    protos = {k[0]: o for k, o in joined.items() if k[1] == "Run"}; final = [o for k, o in joined.items() if k[1] != "Run"] + spread(c, vname, protos)
    for o in protos.values(): bpy.data.objects.remove(o, do_unlink=True)
    out = []
    for o in final:
        o.scale = (S, S, S); HQ["_select"]([o])
        with bpy.context.temp_override(active_object=o, object=o, selected_objects=[o], selected_editable_objects=[o]): bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        pt, st = o["part"], o["set"]
        for p in _split_big(o): p["part"], p["set"] = pt, st; out.append(p)
    info["objects"] = {o.name: len(o.data.polygons) for o in out}; info["tris"] = sum(info["objects"].values())
    info["shown"] = sum(n for k, n in info["objects"].items() if not ("Track" in k and ("b_" in k or "c_" in k)))
    marks = [box("%s_%s" % (vname, mn), c, (.2, .2, .2), p, mat="dark", bev=0.0) for (mn, p) in (("MarkO", (0, 0, 0)), ("MarkUp", (0, 0, 10)), ("MarkFwd", (0, -10, 0)))]
    HQ["_select"](out + marks); path = os.path.join(OUT, vname + ".fbx")
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={'MESH'}, apply_scale_options='FBX_SCALE_UNITS', axis_forward='-Z', axis_up='Y', mesh_smooth_type='FACE', use_mesh_modifiers=True, add_leaf_bones=False, bake_anim=False)
    rb = lambda v: [round(-v[0] * S, 4), round(v[2] * S, 4), round(v[1] * S, 4)]; rd = lambda v: [round(-v[0], 5), round(v[2], 5), round(v[1], 5)]
    man = {"name": vname, "studsPerMetre": S, "tris": info["tris"], "shown": info["shown"], "objects": info["objects"], "parts": {}, "anchors": {}, "sets": {}}
    for part, pv in pivots.items():
        man["parts"][part] = {"pivot": rb(pv["pos"]), "axis": rd(pv.get("axis", (0, 0, 1))), "kind": pv.get("kind", "fixed")}
        for k2, v2 in pv.items():
            if k2 not in ("pos", "axis", "kind"): man["parts"][part][k2] = v2 * S if k2 in ("radius", "pitch") else v2
    for an, a in anchors.items(): man["anchors"][an] = {"pos": rb(a["pos"]), "look": rd(a.get("look", (0, -1, 0)))}
    for st, p in info["sets"].items(): man["sets"][st] = {k: os.path.basename(v) for k, v in p.items()}
    man["patches"] = find_patches(PATCHES.get(vname, []), out, S, rb, rd)
    json.dump(man, open(os.path.join(VDIR, "manifest", vname + ".json"), "w"), indent=1); info["fbx"] = path; info["elapsed"] = round(time.time() - t0, 1)
    for m in marks: m.hide_render = True
    for o in out: # only the first phase of a track in the pictures
        if o["part"].startswith("Track") and o["part"][-1] in "bc": o.hide_render = True
    return info, out

PATCHES = { # where a flag patch or a number can sit: name, where to look from (x, y, z), the way in, size (all metres)
    "TLN_Bradley": [("FlagL", (3, .10, 2.30), (-1, 0, 0), .34), ("FlagR", (-3, .62, 2.30), (1, 0, 0), .30), ("NumL", (3, .60, 2.30), (-1, 0, 0), .32), ("NumR", (-3, .05, 2.30), (1, 0, 0), .30), ("FlagB", (.0, 5, 1.62), (0, -1, 0), .30)],
    "TLN_T14": [("FlagL", (3, -2.42, .93), (-1, 0, 0), .26), ("FlagR", (-3, -2.42, .93), (1, 0, 0), .26), ("NumL", (3, -1.42, .93), (-1, 0, 0), .28), ("NumR", (-3, -1.42, .93), (1, 0, 0), .28), ("FlagB", (.50, 5, 2.16), (0, -1, 0), .28), ("NumB", (-.50, 5, 2.16), (0, -1, 0), .28)],
    "TLN_T80": [("FlagF", (-.78, -2.84 - 2 * .293, 1.14 + 2 * .956), (0, .293, -.956), .30)] + [(n + ("L" if s > 0 else "R"), (T_[0] * s, T_[1] - .22, T_[2] + 1.355), (-T_[0] * s / k, d_y / k, d_z / k), z) for s in (1, -1) for (n, T_, d_y, d_z, k, z) in (
        ("Flag", (1.13 + .4 * .40, -.70 - .25 * .40, .485 + .4), .25, -1.0, 1.0, .22), ("Num", (1.56, .795, .22), -.795, 0, 1.0, .28))],
    "TLN_Abrams": [("FlagL", (3, 1.55, 1.82), (-1, 0, 0), .30), ("FlagR", (-3, 1.55, 1.82), (1, 0, 0), .30), ("NumL", (3, 2.12, 1.80), (-1, 0, 0), .30), ("NumR", (-3, 2.12, 1.80), (1, 0, 0), .30), ("FlagB", (1.62, 5, 1.12), (0, -1, 0), .20)],
}
PATCHES["TLN_T80"] = PATCHES["TLN_T80"][:1] + [("FlagL", (1.70, -1.15, 2.60), (-.42, .27, -.87), .22), ("FlagR", (-1.70, -1.15, 2.60), (.42, .27, -.87), .22), ("NumL", (1.56, .575, 1.575), (-.89, -.45, 0), .28), ("NumR", (-1.56, .575, 1.575), (.89, -.45, 0), .28)]
def find_patches(lst, out, S, rb, rd):
    """the exact place and facing of each patch on the finished surface"""
    from mathutils.bvhtree import BVHTree
    dg = bpy.context.evaluated_depsgraph_get(); trees = [(o, BVHTree.FromObject(o, dg)) for o in out if o["set"] != "Run"]; res = {}
    for (name, org, d, size) in lst:
        d = Vector(d).normalized(); s = d.cross(Vector((0, 0, 1))).normalized(); u = s.cross(d); hits = []
        for (a, b) in ((0, 0), (-.42, -.42), (.42, -.42), (-.42, .42), (.42, .42)):
            p = (Vector(org) + (s * a + u * b) * size) * S; best = None
            for o, t in trees:
                h = t.ray_cast(p, d)
                if h[0] is not None and (best is None or h[3] < best[0]): best = (h[3], o["part"], h[0], h[1])
            hits.append(best)
        m = hits[0]
        if m is None: print("PATCH", name, "nothing there"); continue
        dep = [h[0] if h else 99 for h in hits]; n = m[3]; out_ = min(dep); print("PATCH", name, m[1], [round(x - m[0], 2) for x in dep], [round(x, 2) for x in n])
        res[name] = {"part": m[1], "pos": rb((m[2] + d * (out_ - m[0])) / S if max(dep) - out_ < .35 else m[2] / S), "normal": rd(n if n.dot(d) < 0 else -n), "size": round(size * S, 3)}
    return res

def running_gear(c, vname, protos, spec, parts):
    """tracks (three phases), road wheels, sprocket, idler, rollers, both sides"""
    out = []; X = spec["x"]; loop = track_loop(spec["front"], spec["rear"], spec["roads"], spec["tops"], spec["half"], spec.get("sag", .03))
    for side, tag in ((1, "L"), (-1, "R")):
        T = Matrix.Translation((side * X, 0, 0)); turn = Matrix.Identity(4) if side > 0 else Matrix.Rotation(math.pi, 4, 'Z')
        for ph, k in ((0, "a"), (1 / 3, "b"), (2 / 3, "c")):
            ms, n, step = lay(loop, spec["pitch"], ph); pn = "Track%s%s" % (tag, k)
            out.append(copies(c, "%s_%s_Run" % (vname, pn), protos["PLink"], [T @ m for m in ms], pn, "Run")); parts[pn] = {"pos": (side * X, 0, 0), "axis": (1, 0, 0), "kind": "track", "side": tag, "phase": round(ph, 4), "pitch": step}
        spec["links"] = n
        for i, (y, z, r) in enumerate(spec["roads"]):
            pn = "Road%s%d" % (tag, i + 1); m = T @ Matrix.Translation((0, y, z)) @ turn; out.append(copies(c, "%s_%s_Run" % (vname, pn), protos["PRoad"], [m], pn, "Run")); parts[pn] = {"pos": (side * X, y, z), "axis": (1, 0, 0), "kind": "roller", "radius": r, "road": True}
        for (key, pr) in (("front", spec["front_proto"]), ("rear", spec["rear_proto"])):
            y, z, r = spec[key]; pn = ("Front" if key == "front" else "Rear") + tag; m = T @ Matrix.Translation((0, y, z)) @ turn
            out.append(copies(c, "%s_%s_Run" % (vname, pn), protos[pr], [m], pn, "Run")); parts[pn] = {"pos": (side * X, y, z), "axis": (1, 0, 0), "kind": "roller", "radius": r + spec["half"]}
        out.append(copies(c, "%s_Tops%s_Run" % (vname, tag), protos["PRoller"], [T @ Matrix.Translation((0, y, z)) @ turn for (y, z, r) in spec["tops"]], "Tops" + tag, "Run"))
    return out


# ================================================================================================ shared fittings
def periscope(c, N, p, yaw=0, w=.20, mat="vpd"):
    """a glass block in a hood; it looks along -Y turned by yaw (degrees)"""
    a = R(yaw); q = lambda x, y, z: (p[0] + x * math.cos(a) - y * math.sin(a), p[1] + x * math.sin(a) + y * math.cos(a), p[2] + z)
    o = prism(N("peri"), c, rpoly([(-.055, 0, 0), (.075, 0, 0), (.075, .06, .01), (.02, .105, .02), (-.055, .105, .01)], 3), w, mat=mat, bev=.006); o.matrix_basis = Matrix.Translation(p) @ Matrix.Rotation(a, 4, 'Z')
    g = box(N("periglass"), c, (w * .82, .012, .055), (0, 0, 0), mat="lens", bev=0.0); g.matrix_basis = Matrix.Translation(q(0, -.058, .062)) @ Matrix.Rotation(a, 4, 'Z')

def hatch(c, N, x, y, z, r, th=.045, mat="vp", handle=0, segs=36):
    lathe(N("hatchring"), c, [(z - .02, 0), (z - .02, r + .055), (z + .022, r + .055), (z + .035, r + .035), (z + .035, 0)], segs, x=x, z=y, axis="Z", mat="vpd", bev=.004)
    lathe(N("hatchlid"), c, [(z + .03, 0), (z + .03, r), (z + .03 + th * .7, r), (z + .03 + th, r - .035), (z + .03 + th * 1.25, 0)], segs, x=x, z=y, axis="Z", mat=mat, bev=.004)
    b = Bits(); a = R(handle); h = Vector((math.cos(a), math.sin(a), 0)); s = Vector((-h.y, h.x, 0)); o = Vector((x, y, z + .03 + th))
    b.box((.20, .10, .06), o - h * (r + .03) + Vector((0, 0, -.02)), (0, 0, a + math.pi / 2)); b.cyl(o - h * (r + .06) - s * .11 + Vector((0, 0, .0)), o - h * (r + .06) + s * .11, .022, 8)
    b.tube([o + h * r * .45 - s * .07, o + h * r * .45 - s * .07 + Vector((0, 0, .05)), o + h * r * .45 + s * .07 + Vector((0, 0, .05)), o + h * r * .45 + s * .07], .010, 6); b.done(N("hatchbits"), c, "vpd")

def louvres(c, N, x0, x1, y0, y1, z, n, tilt=35, mat="vpd", depth=.045):
    """an air grille in the deck: frame, dark pit, slats along X"""
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2; box(N("pit"), c, (x1 - x0, y1 - y0, .012), (cx, cy, z + .004), mat="dark", bev=0.0); f = Bits(); w = .035
    for s in (-1, 1): f.box((x1 - x0 + 2 * w, w, depth), (cx, cy + s * ((y1 - y0) / 2 + w / 2), z + depth / 2)); f.box((w, y1 - y0, depth), (cx + s * ((x1 - x0) / 2 + w / 2), cy, z + depth / 2))
    f.done(N("grframe"), c, mat, .005); b = Bits()
    for i in range(n): b.box((x1 - x0, (y1 - y0) / n * .86, .008), (cx, y0 + (y1 - y0) * (i + .5) / n, z + depth * .55), (R(tilt), 0, 0))
    b.box((.02, y1 - y0, depth * .8), (cx, cy, z + depth * .45)); b.done(N("slats"), c, mat)

def lamp(c, N, p, r, look=(0, -1, 0), kind="lightglass", guard=False):
    p, d = Vector(p), Vector(look).normalized(); cyl_between(N("lampcan"), c, p + d * -.07, p, r * 1.12, 24, mat="vpd", bev=.004); cyl_between(N("lampglass"), c, p - d * .005, p + d * .008, r * .95, 24, mat=kind, bev=0.0)
    if guard:
        b = Bits(); u = Vector((0, 0, 1)); s = d.cross(u).normalized()
        for k in (-1, 0, 1): b.tube([p + s * k * r * 1.1 - u * r * 1.5 - d * .05, p + s * k * r * 1.1 - u * r * 1.3 + d * .10, p + s * k * r * 1.1 + u * r * 1.3 + d * .10, p + s * k * r * 1.1 + u * r * 1.6 - d * .05], .011, 6)
        b.tube([p - s * r * 1.1 + d * .10, p + s * r * 1.1 + d * .10], .011, 6); b.done(N("lampguard"), c, "vpd")

def smoke_tubes(c, N, base, aim, n, gap, L=.26, r=.050, spread=7, rows=1, mat="vpd", up=(0, 0, 1)):
    """grenade launchers side by side"""
    base, aim = Vector(base), Vector(aim).normalized(); s = aim.cross(Vector(up)).normalized(); u = s.cross(aim); b = Bits(); caps = Bits()
    for j in range(rows):
        for i in range(n):
            k = i - (n - 1) / 2; d = (aim + s * math.tan(R(spread * k)) + u * math.tan(R(8 * j))).normalized(); p = base + s * gap * k + u * gap * 1.05 * j
            b.cyl(p, p + d * L, r, 18); b.cyl(p - d * .03, p, r * .7, 12); b.cyl(p + d * (L - .03), p + d * (L - .012), r * 1.08, 18); caps.cyl(p + d * (L - .002), p + d * (L + .012), r * .86, 18, r * .7)
    b.bar(base - s * gap * n / 2 - u * r * 1.1, base + s * gap * n / 2 - u * r * 1.1, .08, .025); b.done(N("smoke"), c, mat); caps.done(N("smokecaps"), c, "pad")

def bolts_at(c, N, pts, d, r=.012, h=.012, mat="vpd", segs=6):
    b = Bits(); d = Vector(d).normalized()
    for p in pts: b.cyl(p, Vector(p) + d * h, r, segs)
    b.done(N("bolts"), c, mat)

def bag(c, N, p, size, rot=0, mat="tarp", straps=2):
    """a full kit bag"""
    sx, sy, sz = size; rings = []; n = 12
    for i in range(n + 1):
        t = i / n; f = (1 - abs(2 * t - 1) ** 5) ** .4 if 0 < t < 1 else .35
        rings.append([(x_, (t - .5) * sy, z_) for (x_, _, z_) in se_ring(0, -sz / 2 * f, sz / 2 * f, sx / 2 * f, -sz * .04, 2.6, 4.0, n=20)])
    o = loft_rings(N("bag"), c, rings, mat=mat, bev=0.0); M_ = Matrix.Translation(p) @ Matrix.Rotation(R(rot), 4, 'Z'); o.matrix_basis = M_
    for k in range(straps):
        y = sy * ((k + 1) / (straps + 1) - .5); a = [[(x_, y + d, z_) for (x_, _, z_) in se_ring(0, -sz / 2 * 1.02, sz / 2 * 1.03, sx / 2 * 1.02, -sz * .04, 2.6, 4.0, n=20)] for d in (-.02, .02)]
        q = loft_rings(N("strap"), c, a, mat="strap", bev=0.0, cap=False); q.matrix_basis = M_

def roll(c, N, a, b, r, mat="tarp"):
    a, b = Vector(a), Vector(b); d = (b - a); L = d.length; prof = [(-L / 2, 0), (-L / 2, r * .7), (-L / 2 + .02, r * .94), (-L / 6, r * 1.02), (L / 6, r * .97), (L / 2 - .02, r * .95), (L / 2, r * .7), (L / 2, 0)]
    o = lathe(N("roll"), c, prof, 22, axis="Z", mat=mat, bev=0.0); q = d.normalized().to_track_quat('Z', 'Y').to_matrix().to_4x4(); o.matrix_basis = Matrix.Translation((a + b) / 2) @ q
    for k in (-.28, .28): s = lathe(N("rollstrap"), c, [(k * L - .02, r * .9), (k * L - .02, r * 1.05), (k * L + .02, r * 1.05), (k * L + .02, r * .9)], 22, axis="Z", mat="strap", bev=0.0); s.matrix_basis = Matrix.Translation((a + b) / 2) @ q

def whip(c, N, p, h, lean=(0, .10, 1)):
    p = Vector(p); d = Vector(lean).normalized(); lathe(N("antbase"), c, [(p.z - .02, 0), (p.z - .02, .055), (p.z + .03, .055), (p.z + .06, .035), (p.z + .15, .028), (p.z + .17, .012), (p.z + .17, 0)], 18, x=p.x, z=p.y, axis="Z", mat="pad", bev=0.0)
    q = p + Vector((0, 0, .16)); b = Bits(); b.cyl(q, q + d * h * .5, .008, 6, .006); b.cyl(q + d * h * .5, q + d * h, .006, 6, .003); b.done(N("whip"), c, "gunsteel")

def towcable(c, N, pts, r=.016, ends=True):
    b = Bits(); q = smooth(pts, 8); b.tube(q, r, 8)
    if ends:
        for i, (a, z) in enumerate(((q[0], q[1]), (q[-1], q[-2]))): d = (a - z).normalized(); b.cyl(a - d * .02, a + d * .09, r * 1.9, 10); b.cyl(a + d * .09, a + d * .13, r * 2.6, 10)
    b.done(N("cable"), c, "cable"); k = Bits()
    for f in (.16, .38, .62, .84): p = q[int(f * (len(q) - 1))]; k.box((.05, .05, .03), p)
    k.done(N("clips"), c, "vpd")


# ================================================================================================ BRADLEY
BR = dict(x=1.325, pitch=.152, half=.045, front=(-2.70, .80, .295), rear=(2.62, .74, .255), front_proto="PSprocket", rear_proto="PIdler",
          roads=[(-2.02 + i * .765, .305 + .062, .305) for i in range(6)], tops=[(-1.64, .985, .085), (-.10, .985, .085), (1.44, .985, .085)], sag=.022)
def tile(c, N, p, size, rot=(0, 0, 0), out=1, lug=True):
    """a reactive armour box: chamfered face, two bolts, a lug; the outside is +X * out before rot"""
    w, l, h = size; M_ = Matrix.Translation(p) @ Matrix.Rotation(rot[2], 4, 'Z') @ Matrix.Rotation(rot[1], 4, 'Y') @ Matrix.Rotation(rot[0], 4, 'X')
    b = Bits(); t = bmesh.new(); bmesh.ops.create_cube(t, size=1.0)
    for v in t.verts:
        f = v.co.x * out > 0; v.co = Vector((v.co.x * w, v.co.y * (l - (.05 if f else 0)), v.co.z * (h - (.05 if f else 0))))
    b._add(t, Matrix.Identity(4)); o = b.done(N("tile"), c, "vp", .008); o.matrix_basis = M_
    k = Bits()
    for sy in (-1, 1): k.cyl((out * w / 2, sy * l * .30, 0), (out * (w / 2 + .014), sy * l * .30, 0), .016, 6)
    if lug: k.box((.018, l * .24, .02), (out * (w / 2 + .008), 0, h * .28)); k.box((w * .7, .05, .022), (0, 0, h / 2 + .008))
    o = k.done(N("tilebits"), c, "vpd"); o.matrix_basis = M_

def build_bradley(c):
    H = lambda w: nm("Body", "Hull", w); T = lambda w: nm("TurretYaw", "Turret", w); G = lambda w: nm("TurretGun", "Turret", w); Rm = lambda w: nm("Ramp", "Hull", w)
    # ------------------------------------------------------------ hull
    tub = prism(H("tub"), c, [(-2.95, .60), (-3.24, .98), (-3.24, 1.16), (3.20, 1.16), (3.20, .56), (2.95, .46), (-2.62, .46)], 2.06, mat="vp", bev=.014)
    up = prism_y(H("upper"), c, [(-1.60, 1.10), (1.60, 1.10), (1.60, 1.46), (1.34, 1.97), (-1.34, 1.97), (-1.60, 1.46)], -3.30, 3.20, mat="vp", bev=.014)
    k = prism("tG", c, [(-3.6, 1.04), (-3.30, 1.10), (-1.42, 1.975), (-1.42, 2.6), (-3.6, 2.6)], 4.2, bev=0.0); cut(up, k)                       # the long glacis
    k = prism("tG2", c, [(-3.6, 1.12), (-3.27, 1.12), (-2.95, .5), (-3.6, .5)], 4.2, bev=0.0); cut(up, k)
    cut(up, box("tBay", c, (1.56, 2.02, 1.40), (0, 2.25, 1.16), mat="interior", bev=0.0)); cut(tub, box("tBay2", c, (1.56, 2.02, .70), (0, 2.25, .92), mat="interior", bev=0.0))   # where the squad sits
    gl = math.atan2(.875, 1.88); gn = Vector((0, -math.sin(gl), math.cos(gl))); gp = lambda x, y: (x, y, 1.10 + (y + 3.30) * math.tan(gl))    # a point on the glacis
    # plates and welds on the glacis
    for (x, w) in ((-.78, 1.30), (.98, .62)):
        o = box(H("glplate"), c, (w, 1.36, .05), gp(x, -2.34), mat="vp", bev=.010, rot=(gl, 0, 0)); o.location += gn * .022
    b = Bits()
    for x in (-1.36, -1.12, -.40, -.16, .74, 1.22):
        for y in (-2.90, -2.34, -1.78): p = Vector(gp(x, y)) + gn * .045; b.cyl(p, p + gn * .016, .018, 6)
    b.done(H("glbolts"), c, "vpd")
    # engine grille and access door, right of the driver
    m = Matrix.Translation(Vector(gp(-.80, -2.0)) + gn * .046) @ Matrix.Rotation(gl, 4, 'X'); pre = set(c.objects); louvres(c, H, -.44, .44, -.30, .26, 0, 9, tilt=40)
    for o in set(c.objects) - pre: o.matrix_basis = m @ o.matrix_basis
    # driver: hatch, periscopes
    hatch(c, H, .72, -1.10, 1.965, .30, handle=90)
    for (dx, dy, yaw) in ((-.27, -.31, 28), (0, -.42, 0), (.27, -.31, -28)): periscope(c, H, (.72 + dx, -1.10 + dy, 1.96), yaw, .18)
    # tiles on the nose, a row on the lower plate
    lo = math.atan2(.38, .29)
    for i in range(6): tile(c, H, (-.85 + i * .34, -3.155, .83), (.10, .31, .34), rot=(0, 0, -math.pi / 2), out=1)
    for s in (-1, 1):
        # tow eyes, lamp clusters
        o = prism(H("eye"), c, rpoly([(-3.44, .66, .05), (-3.20, .60, 0), (-3.16, .82, 0), (-3.40, .80, .05)], 4), .06, x=s * .62, mat="vpd", bev=.008); cut(o, cylx("tE", c, .035, .2, -3.36, .73, x=s * .62, segs=16, bev=0.0))
        tb = Bits(); tb.tube([(s * .62 - .09, -3.36, .73), (s * .62 - .09, -3.46, .70), (s * .62, -3.52, .68), (s * .62 + .09, -3.46, .70), (s * .62 + .09, -3.36, .73)], .022, 8); tb.cyl((s * .62 - .12, -3.36, .73), (s * .62 + .12, -3.36, .73), .024, 8); tb.done(H("shackle"), c, "gunsteel")
        x = s * 1.36; box(H("lampbox"), c, (.34, .16, .20), (x, -3.16, 1.30), mat="vpd", bev=.012)
        lamp(c, H, (x - .075, -3.25, 1.31), .062); lamp(c, H, (x + .075, -3.25, 1.31), .062, kind="lens"); g = Bits()
        for xx in (-.20, 0, .20): g.tube([(x + xx, -3.02, 1.24), (x + xx, -3.32, 1.20), (x + xx, -3.33, 1.42), (x + xx, -3.02, 1.52)], .014, 6)
        g.tube([(x - .20, -3.325, 1.31), (x + .20, -3.325, 1.31)], .014, 6); g.done(H("lampguard"), c, "vpd")
        # front mudguard and the sponson edge
        o = prism(H("mudguard"), c, [(-3.30, 1.13), (-3.06, 1.17), (-3.06, 1.14), (-3.42, 1.03), (-3.47, .88), (-3.49, .88), (-3.45, 1.05)], .60, x=s * 1.325, mat="pad", bev=0.0)
        o = prism(H("rearflap"), c, [(3.10, 1.12), (3.30, 1.10), (3.36, .74), (3.33, .74), (3.27, 1.07), (3.10, 1.09)], .60, x=s * 1.325, mat="pad", bev=0.0)
    # side skirts: hinged plates, then two rows of tiles over them
    for s in (-1, 1):
        xs = s * 1.645; ys = [-2.98, -1.86, -.74, .38, 1.50, 2.74]
        for i, (a, z) in enumerate(zip(ys, ys[1:])):
            pts = [(a + .01, 1.47), (a + .01, .74 if i else 1.02), (a + (.24 if i == 0 else .01), .66), (z - .01, .66), (z - .01, 1.47)] if i == 0 else [(a + .01, 1.47), (a + .01, .66), (z - .01, .66), (z - .01, 1.47)] if i < 4 else [(a + .01, 1.47), (a + .01, .66), (z - .26, .66), (z - .01, .92), (z - .01, 1.47)]
            prism(H("skirt"), c, pts, .035, x=xs, mat="vp", bev=.006)
            hb = Bits()
            for y in (a + .20, z - .20): hb.box((.05, .16, .05), (xs + s * .005, y, 1.47)); hb.cyl((xs + s * .02, y - .09, 1.495), (xs + s * .02, y + .09, 1.495), .018, 8)
            hb.done(H("hinge"), c, "vpd")
        for r_, z in enumerate((1.265, .915)):
            for i in range(14 if r_ == 0 else 12):
                y = (-2.74 if r_ == 0 else -2.36) + i * .385; tile(c, H, (s * 1.735, y, z), (.13, .365, .325), rot=(0, s * R(-3 if r_ == 0 else 4), 0), out=s, lug=r_ == 0)
        # a row on the sloping side above, thinner
        sl = math.atan2(.26, .51)
        for i in range(9):
            y = -1.30 + i * .44; o = Vector((s * 1.475, y, 1.735)); tile(c, H, o + Vector((s * math.cos(sl), 0, math.sin(sl))) * .035, (.07, .41, .40), rot=(0, -s * sl, 0), out=s, lug=False)
        # tow cable along the top edge
        towcable(c, H, [(s * 1.30, -.95, 2.0), (s * 1.29, 0, 2.005), (s * 1.30, 1.2, 2.005), (s * 1.29, 2.5, 2.0), (s * 1.20, 2.9, 2.0)])
    # roof: cargo hatch, bolts, exhaust, fuel caps, vents
    box(H("cargolip"), c, (1.42, 1.18, .05), (0, 2.12, 1.985), mat="vpd", bev=.010); box(H("cargo"), c, (1.30, 1.06, .055), (0, 2.12, 2.03), mat="vp", bev=.014); hb = Bits()
    for x in (-.45, .45): hb.box((.22, .14, .06), (x, 1.54, 2.03)); hb.cyl((x - .13, 1.50, 2.055), (x + .13, 1.50, 2.055), .028, 10)
    hb.tube([(-.20, 2.50, 2.055), (-.20, 2.50, 2.11), (.20, 2.50, 2.11), (.20, 2.50, 2.055)], .013, 6); hb.done(H("cargobits"), c, "vpd")
    for (x, y, yaw) in ((-.95, 2.55, 90), (-.95, 2.15, 90), (.95, 2.55, -90), (.95, 2.15, -90), (-.40, 2.95, 180), (.40, 2.95, 180)): periscope(c, H, (x, y, 1.965), yaw, .18)
    lathe(H("vent"), c, [(1.96, 0), (1.96, .15), (2.05, .15), (2.09, .11), (2.10, 0)], 28, x=-1.02, z=1.62, axis="Z", mat="vpd", bev=.004)
    for (x, y) in ((1.10, 1.45), (-1.10, -.85)): lathe(H("cap"), c, [(1.96, 0), (1.96, .10), (1.995, .10), (2.01, .075), (2.01, 0)], 22, x=x, z=y, axis="Z", mat="vpd", bev=.003)
    louvres(c, H, -1.22, -.62, -1.30, -.98, 1.968, 5, tilt=-40); pts = [(x, y, 1.968) for y in (1.30, 2.96) for x in np.linspace(-1.2, 1.2, 9)]; bolts_at(c, H, pts, (0, 0, 1))
    # exhaust on the right shoulder, in front of the turret
    o = prism(H("exhaust"), c, rpoly([(-.70, 1.95, 0), (-.20, 1.95, 0), (-.20, 2.10, .03), (-.62, 2.10, .05)], 4), .24, x=-1.18, mat="hot_metal", bev=.010); eb = Bits()
    for i in range(6): eb.box((.20, .035, .012), (-1.18, -.62 + i * .075, 2.105), (R(-30), 0, 0))
    eb.done(H("exhslats"), c, "hot_metal")
    # tools and bags on the deck
    tl = Bits(); tl.cyl((1.02, -.75, 2.01), (1.02, .30, 2.01), .018, 8); tl.done(H("toolrod"), c, "wood_log"); tl = Bits(); tl.box((.16, .24, .02), (1.02, .42, 2.01)); tl.box((.05, .05, .05), (1.02, -.45, 2.0)); tl.box((.05, .05, .05), (1.02, .10, 2.0)); tl.done(H("toolhead"), c, "gunsteel")
    # rear: plate round the ramp, two stowage boxes, lamps, pintle
    for s in (-1, 1):
        box(H("rearbox"), c, (.50, .30, .72), (s * 1.17, 3.36, 1.50), mat="vp", bev=.018); box(H("rearlid"), c, (.44, .02, .62), (s * 1.17, 3.515, 1.50), mat="vpd", bev=.008); rb = Bits()
        for z in (1.32, 1.68): rb.box((.04, .03, .10), (s * (1.17 - .20), 3.52, z)); rb.cyl((s * (1.17 + .22), 3.52, z - .06), (s * (1.17 + .22), 3.52, z + .06), .016, 8)
        rb.done(H("rearbits"), c, "vpd"); box(H("tailbox"), c, (.20, .08, .14), (s * 1.42, 3.23, 1.04), mat="vpd", bev=.010); lamp(c, H, (s * 1.46, 3.285, 1.04), .035, (0, 1, 0), "lensr"); lamp(c, H, (s * 1.37, 3.285, 1.04), .035, (0, 1, 0), "lens")
        o = prism(H("eyer"), c, rpoly([(3.18, .60, 0), (3.40, .64, .05), (3.40, .80, .05), (3.18, .84, 0)], 4), .06, x=s * .92, mat="vpd", bev=.008); cut(o, cylx("tE", c, .035, .2, 3.33, .72, x=s * .92, segs=16, bev=0.0))
        hb = Bits(); [hb.tube([(s * .86, 3.21, z), (s * .86, 3.27, z), (s * .98, 3.27, z), (s * .98, 3.21, z)], .012, 6) for z in (1.10, 1.26)]; hb.done(H("steps"), c, "vpd")
    box(H("frame"), c, (1.72, .06, .08), (0, 3.21, 1.90), mat="vpd", bev=.010); [box(H("framev"), c, (.08, .06, 1.32), (s * .82, 3.21, 1.24), mat="vpd", bev=.010) for s in (-1, 1)]
    # ------------------------------------------------------------ inside
    box(H("floor"), c, (1.54, 2.0, .03), (0, 2.24, .60), mat="deck", bev=0.0)
    for s in (-1, 1):
        box(H("bench"), c, (.40, 1.70, .09), (s * .56, 2.20, 1.02), mat="seat", bev=.02); box(H("benchback"), c, (.07, 1.70, .46), (s * .745, 2.20, 1.36), mat="seat", bev=.02); sb = Bits()
        for y in (1.45, 2.2, 2.95): sb.box((.36, .03, .38), (s * .56, y, .80))
        for y in (1.75, 2.62): sb.box((.05, .05, .50), (s * .70, y, 1.40))
        sb.done(H("benchleg"), c, "interior")
    box(H("inlamp"), c, (.10, .34, .03), (0, 2.1, 1.84), mat="lightglass", bev=0.0); box(H("inboxes"), c, (1.2, .16, .5), (0, 1.33, 1.42), mat="interior", bev=.02)
    # ------------------------------------------------------------ the ramp
    o = box(Rm("plate"), c, (1.54, .09, 1.32), (0, 3.235, 1.22), mat="vp", bev=.014); box(Rm("in"), c, (1.42, .02, 1.20), (0, 3.18, 1.22), mat="interior", bev=.008)
    box(Rm("door"), c, (.62, .035, .98), (-.34, 3.29, 1.20), mat="vp", bev=.016); rb = Bits()
    for z in (.86, 1.54): rb.box((.12, .05, .09), (-.68, 3.30, z)); rb.cyl((-.68, 3.325, z - .07), (-.68, 3.325, z + .07), .022, 8)
    rb.box((.20, .03, .035), (-.12, 3.325, 1.22), (0, R(20), 0)); rb.cyl((-.05, 3.30, 1.20), (-.05, 3.335, 1.20), .03, 12)
    for x in np.linspace(-.68, .68, 7): rb.cyl((x, 3.28, .64), (x, 3.293, .64), .014, 6); rb.cyl((x, 3.28, 1.80), (x, 3.293, 1.80), .014, 6)
    rb.cyl((-.70, 3.25, .555), (.70, 3.25, .555), .035, 12); rb.done(Rm("bits"), c, "vpd"); periscope(c, Rm, (.36, 3.29, 1.56), 180, .22)
    for i in range(2): tile(c, Rm, (.42, 3.335, .84 + i * .36), (.09, .48, .33), rot=(0, 0, math.pi / 2), out=1, lug=False)
    # ------------------------------------------------------------ turret (ring centre x -.10, y .22)
    tx, ty = BR_T; pl = lambda pts, dx=0: [(tx + x, ty + y) for (x, y) in pts]
    lathe(T("ring"), c, [(1.96, 0), (1.96, .90), (2.02, .90), (2.02, 0)], 56, x=tx, z=ty, axis="Z", mat="vpd", bev=.004)
    bot = [(.46, -1.12), (.98, -.52), (1.02, .62), (.70, 1.16), (-.70, 1.16), (-1.02, .62), (-.98, -.52), (-.46, -1.12)]
    f = lambda k, dy=0: [(x * k, y * k + dy) for (x, y) in bot]
    body = plan_loft(T("body"), c, [(2.02, pl(f(.93))), (2.16, pl(bot)), (2.38, pl(bot)), (2.66, pl(f(.80, .05)))], mat="vp", bev=.016)
    cut(body, box("tMant", c, (.46, .60, .42), (tx, ty - 1.12, 2.36), bev=0.0))
    roof = lambda x, y: (tx + x, ty + y, 2.66)
    # front cheeks: tiles on the two slanted plates, sides and back corners
    for s in (-1, 1):
        a = math.atan2(.60, .52); d = Vector((math.sin(a) * s, -math.cos(a), 0)); m_ = Vector((tx + s * .72, ty - .82, 2.27))
        for z in (2.17, 2.42): tile(c, T, (m_.x + d.x * .07, m_.y + d.y * .07, z), (.11, .60, .235), rot=(0, 0, math.atan2(d.y, d.x)), out=1, lug=False)
        for i in range(3):
            if s < 0 or i == 2: [tile(c, T, (tx + s * 1.075, ty - .30 + i * .385, z), (.11, .37, .235), out=s, lug=z > 2.3) for z in (2.17, 2.42)]
        smoke_tubes(c, T, (tx + s * .62, ty - 1.20, 2.10), (s * .45, -1, .32), 4, .115, L=.20, r=.045, spread=9)
        # Iron-fist style launchers and the four flat sensors
    # missile box on the left
    bx = tx + 1.32
    prism(T("towbox"), c, rpoly([(ty - .98, 2.10, .03), (ty + .66, 2.10, .03), (ty + .66, 2.56, .03), (ty - .86, 2.56, .03), (ty - .98, 2.48, .02)], 4), .46, x=bx, mat="vp", bev=.012)
    o = box(T("towface"), c, (.42, .035, .38), (bx, ty - .985, 2.30), mat="vpd", bev=.008)
    for dx in (-.105, .105): cyl_between(T("towtube"), c, (bx + dx, ty - 1.02, 2.30), (bx + dx, ty - .97, 2.30), .088, 28, mat="vpd", bev=.004); cyl_between(T("towcap"), c, (bx + dx, ty - 1.032, 2.30), (bx + dx, ty - 1.0, 2.30), .074, 28, mat="pad", bev=.004)
    tb = Bits(); tb.box((.16, .34, .20), (tx + 1.03, ty - .18, 2.30)); tb.cyl((tx + .98, ty - .18, 2.30), (tx + 1.12, ty - .18, 2.30), .13, 20)
    for y in (-.60, 0, .45): tb.box((.47, .05, .47), (bx, ty + y, 2.33))
    tb.done(T("towarm"), c, "vpd", .006); bolts_at(c, T, [(bx + .232, ty + y, z) for y in np.linspace(-.75, .58, 7) for z in (2.16, 2.50)], (1, 0, 0))
    # gunner's sight (right front), commander's viewer (right rear)
    prism(T("isu"), c, rpoly([(ty - .78, 2.55, 0), (ty - .20, 2.60, 0), (ty - .20, 2.98, .03), (ty - .62, 2.98, .05), (ty - .78, 2.86, .03)], 4), .46, x=tx - .50, mat="vp", bev=.012)
    for (dx, w) in ((-.115, .18), (.10, .20)): box(T("isudoor"), c, (w + .03, .02, .27), (tx - .50 + dx, ty - .785, 2.745), mat="vpd", bev=.006); box(T("isuglass"), c, (w - .02, .02, .21), (tx - .50 + dx, ty - .795, 2.745), mat="lens", bev=0.0)
    box(T("isuhood"), c, (.52, .20, .03), (tx - .50, ty - .84, 2.925), mat="vpd", bev=.008, rot=(R(-8), 0, 0)); cx, cy = tx - .52, ty + .62
    lathe(T("civbase"), c, [(2.62, 0), (2.62, .23), (2.76, .22), (2.78, .19), (2.78, 0)], 32, x=cx, z=cy, axis="Z", mat="vpd", bev=.005); lathe(T("civ"), c, [(2.78, 0), (2.78, .175), (3.10, .175), (3.15, .14), (3.16, 0)], 32, x=cx, z=cy, axis="Z", mat="vp", bev=.006)
    box(T("civwin"), c, (.21, .09, .19), (cx, cy - .15, 2.95), mat="vpd", bev=.010); box(T("civglass"), c, (.165, .02, .145), (cx, cy - .194, 2.95), mat="lens", bev=0.0); box(T("civhood"), c, (.24, .12, .02), (cx, cy - .18, 3.055), mat="vpd", bev=.006)
    # hatches with their glass
    hatch(c, T, tx + .40, ty + .12, 2.655, .27, handle=90); hatch(c, T, tx - .42, ty + .16, 2.655, .25, handle=90)
    for a in (-60, -20, 20, 60, 100, 140): q = R(a - 90); periscope(c, T, (tx + .40 + math.cos(q) * .37, ty + .12 + math.sin(q) * .37, 2.65), a, .16)
    # active protection: two launchers on arms, four small flat radars
    for (s, y) in ((1, .92), (-1, 1.02)):
        p = Vector((tx + s * .80, ty + y, 2.60)); lathe(T("apsbase"), c, [(p.z - .04, 0), (p.z - .04, .15), (p.z + .10, .14), (p.z + .12, .11), (p.z + .12, 0)], 26, x=p.x, z=p.y, axis="Z", mat="vpd", bev=.004)
        box(T("apshead"), c, (.20, .22, .20), p + Vector((0, 0, .23)), mat="vp", bev=.018)
        for dx in (-.15, .15): d = Vector((s * .75, -.25, .35)).normalized(); q = p + Vector((dx, 0, .24)); cyl_between(T("apstube"), c, q - d * .16, q + d * .22, .062, 20, mat="vpd", bev=.004); cyl_between(T("apscap"), c, q + d * .21, q + d * .232, .050, 20, mat="pad", bev=0.0)
    for (x, y, a) in ((.52, -.98, 40), (-.76, -.76, -40), (.62, 1.02, 140), (-.62, 1.10, -140)):
        q = Matrix.Translation(roof(x, y - .0)) @ Matrix.Rotation(R(a), 4, 'Z'); o = box(T("radar"), c, (.24, .06, .17), (0, 0, 0), mat="vpd", bev=.010); o.matrix_basis = q @ Matrix.Translation((0, 0, .05)); o = box(T("radarface"), c, (.20, .012, .13), (0, 0, 0), mat="vpd", bev=0.0); o.matrix_basis = q @ Matrix.Translation((0, -.034, .05))
    # the rack behind, full
    rk = Bits(); yb = ty + 1.16
    for z in (2.12, 2.34, 2.56): rk.tube([(tx - .82, yb - .05, z), (tx - .84, yb + .52, z), (tx - .74, yb + .60, z), (tx + .74, yb + .60, z), (tx + .84, yb + .52, z), (tx + .82, yb - .05, z)], .016, 8)
    for x in np.linspace(-.74, .74, 7): rk.cyl((tx + x, yb + .60, 2.12), (tx + x, yb + .60, 2.56), .011, 6); rk.cyl((tx + x, yb, 2.12), (tx + x, yb + .60, 2.12), .011, 6)
    for s in (-1, 1): [rk.cyl((tx + s * .835, yb + y, 2.12), (tx + s * .835, yb + y, 2.56), .011, 6) for y in (.12, .34)]
    rk.done(T("rack"), c, "vpd"); bag(c, T, (tx - .52, yb + .28, 2.32), (.48, .52, .36), 4); bag(c, T, (tx + .02, yb + .30, 2.30), (.46, .50, .34), -3, "cloth_grey"); bag(c, T, (tx + .52, yb + .27, 2.33), (.44, .50, .38), 2); roll(c, T, (tx - .70, yb + .30, 2.60), (tx + .40, yb + .33, 2.60), .11); box(T("mre"), c, (.32, .40, .16), (tx + .60, yb + .30, 2.60), mat="tarp", bev=.01)
    whip(c, T, roof(.66, .72), 2.3); whip(c, T, roof(-.72, .40), 2.1, (.02, .14, 1)); lathe(T("wind"), c, [(2.66, 0), (2.66, .035), (2.70, .03), (2.70, .014), (2.98, .014), (2.98, .04), (3.06, .04), (3.06, 0)], 14, x=tx + .10, z=ty + .86, axis="Z", mat="vpd", bev=0.0)
    lift = Bits()
    for (x, y) in ((.50, -.70), (-.12, -.78), (.70, .30), (-.76, -.05)): p = Vector(roof(x, y)); lift.tube([p + Vector((-.05, 0, -.01)), p + Vector((-.05, 0, .06)), p + Vector((.05, 0, .06)), p + Vector((.05, 0, -.01))], .014, 6)
    lift.done(T("lift"), c, "vpd"); bolts_at(c, T, [roof(x, y) for (x, y) in ((.1, -.55), (.1, -.25), (.1, .05), (.1, .35), (.1, .60), (-.02, -.55), (-.02, .60))], (0, 0, 1))
    # ------------------------------------------------------------ the gun (trunnion y ty - .80, bore z 2.38)
    gz, gy = 2.38, ty - .80
    prism(G("mantlet"), c, rpoly([(gy - .10, gz - .19, .05), (gy + .16, gz - .20, 0), (gy + .16, gz + .20, 0), (gy - .10, gz + .19, .06), (gy - .30, gz + .10, .05), (gy - .30, gz - .10, .05)], 5), .42, x=tx, mat="vp", bev=.012)
    lathe(G("sleeve"), c, [(gy - .28, 0), (gy - .28, .098), (gy - .52, .092), (gy - .56, .070), (gy - .56, 0)], 32, x=tx, z=gz, axis="Y", mat="vpd", bev=.004)
    lathe(G("barrel"), c, [(gy - .54, 0), (gy - .54, .052), (gy - 1.10, .047), (gy - 1.12, .040), (gy - 2.05, .034), (gy - 2.05, 0)], 28, x=tx, z=gz, axis="Y", mat="gunsteel", bev=.002)
    for i in range(7): lathe(G("rib"), c, [(gy - .62 - i * .066, 0), (gy - .62 - i * .066, .060), (gy - .645 - i * .066, .060), (gy - .645 - i * .066, 0)], 24, x=tx, z=gz, axis="Y", mat="gunsteel", bev=0.0)
    mz = gy - 2.03; br = lathe(G("brake"), c, [(mz, 0), (mz, .040), (mz - .03, .052), (mz - .25, .052), (mz - .28, .044), (mz - .28, 0)], 28, x=tx, z=gz, axis="Y", mat="gunsteel", bev=.003)
    for i in range(3): cut(br, box("tB", c, (.20, .034, .045), (tx, mz - .075 - i * .07, gz), bev=0.0))
    cyl_between(G("bore"), c, (tx, mz - .275, gz), (tx, mz - .284, gz), .017, 14, mat="dark", bev=0.0)
    lathe(G("coax"), c, [(gy - .28, 0), (gy - .28, .030), (gy - .46, .026), (gy - .46, 0)], 16, x=tx - .15, z=gz + .02, axis="Y", mat="gunsteel", bev=0.0)
    BR["muzzle"] = (tx, mz - .29, gz); BR["coax"] = (tx - .15, gy - .47, gz + .02); BR["trun"] = (tx, gy, gz)
    # ------------------------------------------------------------ what turns
    proto_link(c, .533, BR["pitch"]); proto_road(c, .305, .42, dish=.045, spokes=0); proto_sprocket(c, .295 + .045, .46, 11); proto_road(c, .255, .40, name="PIdler", spokes=6, dish=.03); proto_roller(c, .085, .36)
BR_T = (-.10, .22)

def run_bradley(bake, size, do_prev=True, S=S_DEFAULT):
    c = coll("TLN_Bradley"); clear_coll(c); build_bradley(c); clean_tools(c); tx, ty = BR_T
    piv = {"TurretYaw": {"pos": (tx, ty, 2.0), "axis": (0, 0, 1), "kind": "yaw"}, "TurretGun": {"pos": BR["trun"], "axis": (1, 0, 0), "kind": "pitch"}, "Ramp": {"pos": (0, 3.25, .555), "axis": (1, 0, 0), "kind": "ramp", "angle": 104}}
    anc = {"Muzzle": {"pos": BR["muzzle"]}, "Coax": {"pos": BR["coax"]}, "Missile": {"pos": (tx + 1.32, ty - 1.05, 2.30)}, "Driver": {"pos": (.72, -.95, 1.0)}, "Gunner": {"pos": (tx + .40, ty + .14, 1.55)}, "Commander": {"pos": (tx - .42, ty + .18, 1.55)},
           "Eye": {"pos": (tx - .50, ty - .75, 2.80)}, "ExitRear": {"pos": (0, 5.0, 0), "look": (0, 1, 0)}, "ExitL": {"pos": (2.6, 0, 0)}, "ExitR": {"pos": (-2.6, 0, 0)}, "HeadL": {"pos": (1.29, -3.27, 1.31)}, "HeadR": {"pos": (-1.43, -3.27, 1.31)}, "TailL": {"pos": (1.46, 3.30, 1.04), "look": (0, 1, 0)}, "TailR": {"pos": (-1.46, 3.30, 1.04), "look": (0, 1, 0)}}
    for i in range(3):
        for s, t in ((1, "L"), (-1, "R")): anc["Bench%s%d" % (t, i + 1)] = {"pos": (s * .56, 1.62 + i * .58, 1.06), "look": (-s, 0, 0)}
    info, out = finish_afv(c, "TLN_Bradley", piv, lambda c_, v, p: running_gear(c_, v, p, BR, piv), anc, size, bake, S)
    return info, shots(c, "TLN_Bradley") if do_prev else []

def clean_tools(c):
    for o in [o for o in c.objects if "__" not in o.name]: bpy.data.objects.remove(o, do_unlink=True)

def shots(c, name):
    V = [("front", (.95, -1.0, .40), 1.22, (0, 0, -3.4), 42), ("rear", (-.95, 1.0, .46), 1.22, (0, 0, -3.4), 42), ("side", (1.0, -.02, .06), 1.30, (0, 0, -3.4), 42), ("top", (.25, -.45, 1.0), 1.25, (0, 0, -3), 42), ("nose", (-.42, -1.0, .16), .95, (0, -5, -3.6), 42)]
    if QUICK: V = [v for v in V if v[0] in (sys.argv[sys.argv.index("--views") + 1].split(",") if "--views" in sys.argv else ("front", "rear"))]
    return previews(c, name, V, res=(1280, 720) if not QUICK else (1100, 620), samples=48 if not QUICK else 10)


# ================================================================================================ T-14
TK = dict(x=1.50, pitch=.164, half=.048, front=(-3.78, .84, .290), rear=(3.52, .82, .315), front_proto="PIdler", rear_proto="PSprocket",
          roads=[(-2.98 + i * .925, .35 + .064, .35) for i in range(7)], tops=[(y, 1.075, .085) for y in (-2.35, -.75, .85, 2.35)], sag=.020)
TK_T = (0.0, .42)
def slab(c, N, name, a, b, w, th, mat="vp", bev=.010, x=0.0):
    """a flat plate between two points of the side view, w wide, th thick, its underside on the line"""
    a, b = Vector((0, *a)), Vector((0, *b)); d = (b - a).normalized(); n = Vector((0, -d.z, d.y)); n = n if n.z >= 0 else -n
    return prism(N(name), c, [(a.y, a.z), (b.y, b.z), (b.y + n.y * th, b.z + n.z * th), (a.y + n.y * th, a.z + n.z * th)], w, x=x, mat=mat, bev=bev)

def build_t14(c):
    H = lambda w: nm("Body", "Hull", w); T = lambda w: nm("TurretYaw", "Turret", w); G = lambda w: nm("TurretGun", "Turret", w)
    # ------------------------------------------------------------ hull: long and flat, a very shallow nose
    prism(H("tub"), c, [(-3.92, .62), (-4.32, .98), (-4.32, 1.08), (4.26, 1.08), (4.18, .62), (3.86, .47), (-3.50, .47)], 2.36, mat="vp", bev=.016)
    up = prism_y(H("upper"), c, [(-1.80, 1.04), (1.80, 1.04), (1.80, 1.40), (1.44, 1.66), (-1.44, 1.66), (-1.80, 1.40)], -4.40, 4.26, mat="vp", bev=.016)
    cut(up, prism("tG", c, [(-4.8, .92), (-4.40, 1.02), (-2.42, 1.665), (-2.42, 2.3), (-4.8, 2.3)], 4.4, bev=0.0)); cut(up, prism("tR", c, [(4.02, 1.70), (4.40, .90), (4.8, .9), (4.8, 1.8)], 4.4, bev=0.0))
    gl = math.atan2(.645, 1.98); gn = Vector((0, -math.sin(gl), math.cos(gl))); gp = lambda x, y, h=0: Vector((x, y, 1.02 + (y + 4.40) * math.tan(gl))) + gn * h
    # the nose: two rows of big armour wedges
    for r_, (y0, y1) in enumerate(((-4.24, -3.42), (-3.36, -2.60))):
        n = 4
        for i in range(n):
            w = 2.76 / n; x = -1.38 + w * (i + .5); a, b = gp(0, y0), gp(0, y1)
            o = slab(c, H, "wedge", (a.y, a.z), (b.y, b.z), w - .035, .105 if r_ == 0 else .085, x=x, bev=.020); q = Bits(); m = (a + b) / 2 + gn * (.11 if r_ == 0 else .09)
            for sx in (-1, 1): q.tube([m + Vector((x + sx * .14 - .05, 0, -.01)), m + Vector((x + sx * .14 - .05, 0, 0)) + gn * .04, m + Vector((x + sx * .14 + .05, 0, 0)) + gn * .04, m + Vector((x + sx * .14 + .05, 0, -.01))], .011, 6)
            q.done(H("wedgelug"), c, "vpd")
    box(H("splash"), c, (2.70, .05, .13), gp(0, -2.50, .03), mat="vpd", bev=.012, rot=(R(-20), 0, 0))
    # two hatches side by side, glass in front of them
    for s in (-1, 1):
        hatch(c, H, s * .60, -1.72, 1.655, .30, handle=90)
        for (dx, yaw) in ((-.24, 22), (0, 0), (.24, -22)): periscope(c, H, (s * .60 + dx, -2.14 + abs(dx) * .22, 1.655), yaw, .18)
        # nose corners: rounded mudguard, lamps behind bars, tow eye
        gx = s * 1.50; prof = [(-4.62, .92), (-4.58, 1.12), (-4.42, 1.24), (-4.10, 1.33), (-3.70, 1.40), (-3.70, 1.36), (-4.08, 1.29), (-4.38, 1.205), (-4.54, 1.10), (-4.585, .92)]
        prism(H("mudguard"), c, prof, .60, x=gx, mat="vp", bev=.006); prism(H("flap"), c, [(-4.625, .95), (-4.605, .95), (-4.56, .58), (-4.58, .58)], .56, x=gx, mat="pad", bev=0.0)
        box(H("lampbox"), c, (.44, .20, .17), (s * 1.42, -4.24, 1.36), mat="vpd", bev=.020)
        for i, k in enumerate(("lightglass", "lens", "lightglass")): lamp(c, H, (s * 1.42 + (i - 1) * .135, -4.352, 1.365), .050, kind=k)
        gb = Bits(); [gb.tube([(s * 1.42 + xx, -4.10, 1.29), (s * 1.42 + xx, -4.42, 1.27), (s * 1.42 + xx, -4.42, 1.45), (s * 1.42 + xx, -4.12, 1.52)], .013, 6) for xx in (-.24, 0, .24)]; gb.tube([(s * 1.42 - .24, -4.42, 1.36), (s * 1.42 + .24, -4.42, 1.36)], .013, 6); gb.done(H("lampguard"), c, "vpd")
        o = prism(H("eye"), c, rpoly([(-4.50, .82, .06), (-4.24, .74, 0), (-4.20, .98, 0), (-4.46, .97, .05)], 4), .07, x=s * .80, mat="vpd", bev=.010); cut(o, cylx("tE", c, .042, .2, -4.40, .88, x=s * .80, segs=16, bev=0.0))
        # ---- sides: big flat armour cases in front, bars round the engine, rubber below
        xs = 1.86; y0, L = -3.92, 1.00
        for i in range(5):
            a, b = y0 + i * L + .012, y0 + (i + 1) * L - .012; rings = []
            for (y, k) in ((a, 1.0), (b, 1.0)):
                rings.append([(s * (xs - .06), y, .70), (s * (xs + .055), y, .74), (s * (xs + .10), y, 1.10), (s * (xs + .035), y, 1.45), (s * (xs - .06), y, 1.50)])
            if i == 0: rings[0] = [(px, py + (.30 if pz < .9 else .0), pz) for (px, py, pz) in rings[0]]
            loft_rings(H("case"), c, rings, mat="vp", bev=.018); q = Bits()
            for y in (a + .14, b - .14):
                q.cyl((s * (xs + .075), y, .92), (s * (xs + .10), y, .92), .022, 6); q.cyl((s * (xs + .06), y, 1.28), (s * (xs + .085), y, 1.28), .022, 6); q.box((.16, .09, .035), (s * (xs - .05), y, 1.515))
            q.tube([(s * (xs + .02), (a + b) / 2 - .10, 1.47), (s * (xs + .05), (a + b) / 2 - .10, 1.53), (s * (xs + .05), (a + b) / 2 + .10, 1.53), (s * (xs + .02), (a + b) / 2 + .10, 1.47)], .013, 6); q.done(H("casebits"), c, "vpd")
        for i in range(5): prism(H("rubber"), c, [(y0 + .30 * (i == 0) + i * L + .01, .72), (y0 + (i + 1) * L - .01, .72), (y0 + (i + 1) * L - .01, .47), (y0 + .30 * (i == 0) + i * L + .01, .47)], .022, x=s * (xs - .01), mat="pad", bev=0.0)
        ya, yb = 1.12, 4.12; bars = Bits()
        for z in np.linspace(.70, 1.62, 10): bars.bar((s * (xs + .13), ya, z), (s * (xs + .13), yb, z), .045, .012)
        for y in np.linspace(ya, yb, 6): bars.bar((s * (xs + .12), y, .66), (s * (xs + .12), y, 1.66), .025, .05); bars.bar((s * 1.72, y, 1.36), (s * (xs + .12), y, 1.36), .03, .03)
        bars.done(H("bars"), c, "vpd"); prism(H("sideplate"), c, [(1.12, 1.44), (4.05, 1.44), (4.05, .98), (3.70, .72), (1.12, .72)], .03, x=s * (xs - .03), mat="vp", bev=.006)
    # ------------------------------------------------------------ the engine deck: raised, four grilles, caps
    ek = plan_loft(H("deck"), c, [(1.64, [(1.40, 1.58), (1.40, 4.06), (-1.40, 4.06), (-1.40, 1.58)]), (1.80, [(1.28, 1.72), (1.28, 4.00), (-1.28, 4.00), (-1.28, 1.72)])], mat="vp", bev=.016)
    for s in (-1, 1): louvres(c, H, *sorted((s * .18, s * 1.12)), 1.98, 2.72, 1.80, 9, tilt=s * 38, mat="vpd"); louvres(c, H, *sorted((s * .18, s * 1.12)), 2.98, 3.72, 1.80, 9, tilt=-s * 38, mat="vpd")
    for (x, y) in ((0, 2.35), (0, 3.35), (1.22, 1.88)): lathe(H("cap"), c, [(1.79, 0), (1.79, .085), (1.825, .085), (1.84, .06), (1.84, 0)], 22, x=x, z=y, axis="Z", mat="vpd", bev=.003)
    bolts_at(c, H, [(x, y, 1.80) for y in (1.84, 2.86, 3.88) for x in np.linspace(-1.2, 1.2, 9)], (0, 0, 1)); rl = Bits()
    for s in (-1, 1): rl.tube([(s * 1.24, 1.90, 1.80), (s * 1.24, 1.90, 1.95), (s * 1.24, 3.80, 1.95), (s * 1.24, 3.80, 1.80)], .016, 8); rl.cyl((s * 1.24, 2.86, 1.80), (s * 1.24, 2.86, 1.95), .013, 8)
    rl.done(H("rails"), c, "vpd")
    # behind: exhausts, two drums, the log, cables, lamps
    for s in (-1, 1):
        o = prism(H("exh"), c, rpoly([(4.02, 1.12, 0), (4.30, 1.12, .02), (4.24, 1.46, .03), (3.98, 1.46, 0)], 4), .62, x=s * 1.22, mat="hot_metal", bev=.012); eb = Bits(); [eb.box((.56, .012, .05), (s * 1.22, 4.29 - .017 * i, 1.17 + i * .065), (R(28), 0, 0)) for i in range(5)]; eb.done(H("exhslat"), c, "hot_metal")
        q = (s * .56, 4.50, 1.50); lathe(H("drum"), c, [(q[0] - .49, 0), (q[0] - .49, .24), (q[0] - .47, .275), (q[0] - .17, .275), (q[0] - .155, .285), (q[0] - .14, .275), (q[0] + .14, .275), (q[0] + .155, .285), (q[0] + .17, .275), (q[0] + .47, .275), (q[0] + .49, .24), (q[0] + .49, 0)], 36, x=q[1], z=q[2], axis="X", mat="vp", bev=0.0)
        br = Bits()
        for dx in (-.32, .32): br.tube([(q[0] + dx, 4.16, 1.30), (q[0] + dx, 4.30, 1.215), (q[0] + dx, 4.50, 1.205), (q[0] + dx, 4.72, 1.29), (q[0] + dx, 4.79, 1.50), (q[0] + dx, 4.72, 1.71), (q[0] + dx, 4.50, 1.795), (q[0] + dx, 4.28, 1.70), (q[0] + dx, 4.12, 1.58)], .016, 6)
        br.cyl((q[0] + .10, 4.50, 1.77), (q[0] + .10, 4.50, 1.81), .035, 10); br.done(H("drumstrap"), c, "vpd"); lamp(c, H, (s * 1.66, 4.20, 1.33), .045, (0, 1, 0), "lensr")
        o = prism(H("eyer"), c, rpoly([(4.16, .74, 0), (4.40, .78, .06), (4.40, .95, .05), (4.16, 1.00, 0)], 4), .07, x=s * .86, mat="vpd", bev=.010); cut(o, cylx("tE", c, .042, .2, 4.31, .865, x=s * .86, segs=16, bev=0.0))
        prism(H("rearflap"), c, [(4.02, 1.04), (4.30, 1.00), (4.36, .60), (4.335, .60), (4.27, .97), (4.02, 1.01)], .58, x=s * 1.50, mat="pad", bev=0.0)
    log = lathe(H("log"), c, [(-1.42, 0), (-1.42, .105), (-1.0, .115), (0, .108), (.9, .116), (1.42, .104), (1.42, 0)], 20, x=4.36, z=1.02, axis="X", mat="wood_log", bev=0.0); st = Bits()
    for x in (-1.05, 1.05): st.tube([(x, 4.18, 1.10), (x, 4.30, 1.145), (x, 4.44, 1.12), (x, 4.49, 1.02), (x, 4.42, .91), (x, 4.24, .92)], .014, 6)
    st.done(H("logstrap"), c, "strap"); towcable(c, H, [(1.36, -1.3, 1.69), (1.37, -.2, 1.69), (1.36, 1.0, 1.70), (1.35, 1.52, 1.70)]); towcable(c, H, [(-1.36, -1.3, 1.69), (-1.37, -.2, 1.69), (-1.36, 1.0, 1.70), (-1.35, 1.52, 1.70)])
    # ------------------------------------------------------------ turret: nobody in it, a thin shell of flat plates over a narrow neck
    tx, ty = TK_T; P = lambda x, y, z: Vector((tx + x, ty + y, z))
    lathe(T("ring"), c, [(1.64, 0), (1.64, 1.10), (1.70, 1.10), (1.70, 0)], 64, x=tx, z=ty, axis="Z", mat="vpd", bev=.004)
    half = lambda k, dx=0, dy=0: [(tx + x, ty + y) for (x, y) in sym([(x * k + dx, y * k + dy) for (x, y) in ((.44, -1.86), (.98, -1.30), (1.44, -.20), (1.44, 1.10), (1.16, 2.10))])]
    neck = lambda k: [(tx + x, ty + y) for (x, y) in sym([(x * k, y * k) for (x, y) in ((.50, -1.22), (.92, -.92), (1.02, -.10), (1.02, .90), (.86, 1.60))])]
    plan_loft(T("neck"), c, [(1.69, neck(.96)), (1.98, neck(1.0))], mat="vpd", bev=.010)
    sh = plan_loft(T("shell"), c, [(1.965, half(.955)), (2.17, half(1.0)), (2.40, half(.945, 0, .02)), (2.60, half(.74, 0, .12))], mat="vp", bev=.018)
    cut(sh, box("tM", c, (.80, 1.10, .62), P(0, -1.86, 2.16), bev=0.0))
    # panel lines and handles on the shell
    ln = Bits(); 
    for s in (-1, 1):
        for y in (-.62, .42, 1.42): ln.bar(P(s * 1.40 * (.86 if y < -.3 else 1), y, 2.20), P(s * 1.06 * (.90 if y < -.3 else 1), y * .80 + .10, 2.59), .022, .016)
        ln.bar(P(s * .42, -1.72, 2.415), P(s * .34, -1.26, 2.60), .022, .016); [ln.tube([P(s * 1.24, y - .10, 2.44), P(s * 1.31, y - .10, 2.47), P(s * 1.31, y + .10, 2.47), P(s * 1.24, y + .10, 2.44)], .012, 6) for y in (0, .95)]
    ln.done(T("seams"), c, "vpd")
    # active protection: five big tubes a side under the shell, and four flat radars
    for s in (-1, 1):
        tb = Bits(); cp = Bits()
        for i in range(5):
            a = R(14 + i * 15); d = Vector((s * math.sin(a), -math.cos(a), .10)).normalized(); p = P(s * (.70 + .085 * i), -1.26 + i * .295, 1.835)
            tb.cyl(p - d * .10, p + d * .50, .083, 20); tb.cyl(p + d * .42, p + d * .47, .092, 20); cp.cyl(p + d * .495, p + d * .512, .070, 20, .060)
        tb.done(T("aps"), c, "vpd"); cp.done(T("apscaps"), c, "pad")
        for (x, y, a, z) in ((1.02, -.92, 62, 2.21), (1.20, 1.86, 118, 2.20)):
            q = Matrix.Translation(P(s * x, y, z)) @ Matrix.Rotation(R(a) * s, 4, 'Z') @ Matrix.Rotation(R(8), 4, 'X'); o = box(T("radar"), c, (.46, .07, .27), (0, 0, 0), mat="vpd", bev=.014); o.matrix_basis = q @ Matrix.Translation((0, -.05, 0)); o = box(T("radarface"), c, (.39, .012, .205), (0, 0, 0), mat="vp", bev=.004); o.matrix_basis = q @ Matrix.Translation((0, -.090, 0)); bb = Bits()
            [bb.cyl((sx * .205, -.084, sz * .112), (sx * .205, -.098, sz * .112), .010, 6) for sx in (-1, 1) for sz in (-1, 1)]; o = bb.done(T("radarbolts"), c, "vpd"); o.matrix_basis = q
        # grenade turntables on the roof, a dozen short tubes each
        q = P(s * .80, 1.36, 2.565); lathe(T("mortarbase"), c, [(q.z - .03, 0), (q.z - .03, .25), (q.z + .06, .25), (q.z + .075, .22), (q.z + .075, 0)], 32, x=q.x, z=q.y, axis="Z", mat="vpd", bev=.004)
        box(T("mortar"), c, (.34, .30, .15), q + Vector((0, 0, .14)), mat="vp", bev=.020, rot=(R(-16), 0, R(-s * 24))); tb = Bits(); cp = Bits(); M_ = Matrix.Translation(q + Vector((0, 0, .15))) @ Matrix.Rotation(R(-s * 24), 4, 'Z') @ Matrix.Rotation(R(-16), 4, 'X')
        for i in range(4):
            for j in range(3): a = M_ @ Vector((-.12 + i * .08, -.10 + j * .10, .05)); b = M_ @ Vector((-.12 + i * .08, -.13 + j * .10, .17)); tb.cyl(a, b, .032, 14); cp.cyl(b, b + (b - a).normalized() * .008, .025, 14)
        tb.done(T("mortartubes"), c, "vpd"); cp.done(T("mortarcaps"), c, "pad")
    # gunner's sight, front left
    prism(T("gsight"), c, rpoly([(ty - 1.12, 2.44, 0), (ty - .44, 2.56, 0), (ty - .44, 2.90, .03), (ty - .98, 2.90, .06), (ty - 1.12, 2.80, .03)], 4), .50, x=tx + .56, mat="vp", bev=.014)
    for (dx, w) in ((-.115, .19), (.115, .19)): box(T("gsdoor"), c, (w + .02, .02, .26), P(.56 + dx, -1.128, 2.665), mat="vpd", bev=.006); box(T("gsglass"), c, (w - .03, .02, .20), P(.56 + dx, -1.138, 2.665), mat="lens", bev=0.0)
    box(T("gshood"), c, (.54, .18, .028), P(.56, -1.17, 2.855), mat="vpd", bev=.008, rot=(R(-8), 0, 0))
    RY = lambda w: nm("RoofYaw", "Turret", w); RG = lambda w: nm("RoofGun", "Turret", w)
    # the commander's sight with the machine gun beside it
    q = P(-.36, .30, 2.58); lathe(RY("panobase"), c, [(q.z, 0), (q.z, .40), (q.z + .07, .40), (q.z + .10, .34), (q.z + .16, .33), (q.z + .16, 0)], 40, x=q.x, z=q.y, axis="Z", mat="vpd", bev=.005)
    prism(RY("pano"), c, rpoly([(q.y - .24, q.z + .16, 0), (q.y + .24, q.z + .16, 0), (q.y + .24, q.z + .60, .04), (q.y - .16, q.z + .62, .05), (q.y - .24, q.z + .54, .03)], 4), .36, x=q.x + .06, mat="vp", bev=.014)
    box(RY("panowin"), c, (.29, .02, .27), (q.x + .06, q.y - .248, q.z + .37), mat="vpd", bev=.008); box(RY("panoglass"), c, (.235, .02, .20), (q.x + .06, q.y - .258, q.z + .37), mat="lens", bev=0.0)
    gx = q.x - .24; gz = q.z + .40; box(RY("mgcradle"), c, (.12, .46, .10), (gx, q.y - .02, gz - .085), mat="vpd", bev=.010); TK["roof"] = (q.x, q.y, q.z); TK["roofgun"] = (gx, q.y - .02, gz); box(RG("mg"), c, (.095, .58, .135), (gx, q.y - .04, gz), mat="gunsteel", bev=.010)
    lathe(RG("mgbarrel"), c, [(q.y - .32, 0), (q.y - .32, .030), (q.y - .50, .028), (q.y - .52, .019), (q.y - 1.30, .017), (q.y - 1.30, .027), (q.y - 1.42, .030), (q.y - 1.42, 0)], 18, x=gx, z=gz + .01, axis="Y", mat="gunsteel", bev=0.0)
    box(RG("mgbox"), c, (.20, .36, .26), (gx - .17, q.y + .06, gz - .03), mat="vp", bev=.016); bl = Bits(); [bl.box((.02, .07, .035), (gx - .06 - .012 * i, q.y - .02, gz + .055 + .012 * math.sin(i))) for i in range(4)]; bl.done(RG("mgbelt"), c, "brass")
    box(RG("mglamp"), c, (.10, .12, .10), (gx + .02, q.y - .18, gz + .13), mat="vpd", bev=.010); cyl_between(RG("mglens"), c, (gx + .02, q.y - .235, gz + .13), (gx + .02, q.y - .247, gz + .13), .037, 18, mat="lens", bev=0.0)
    # roof plates, launcher caps, masts, the box behind
    for (x, y, w, l) in ((.36, .32, .62, .74), (0, 1.02, .90, .46), (.10, -.52, .50, .60)): box(T("plate"), c, (w, l, .03), P(x, y, 2.60), mat="vp", bev=.010); bolts_at(c, T, [P(x + sx * (w / 2 - .05), y + sy * (l / 2 - .05), 2.61) for sx in (-1, 1) for sy in (-1, 0, 1)], (0, 0, 1))
    cp = Bits(); [cp.cyl(P(.16 + i * .135, .14 + j * .18, 2.61), P(.16 + i * .135, .14 + j * .18, 2.632), .050, 18) for i in range(4) for j in range(3)]; cp.done(T("vlscaps"), c, "vpd")
    for (x, y) in ((.62, 1.92), (-.62, 1.92)): whip(c, T, P(x, y - .10, 2.50), 2.3)
    lathe(T("mast"), c, [(2.56, 0), (2.56, .05), (2.64, .045), (2.64, .018), (3.02, .018), (3.02, .055), (3.10, .055), (3.14, .03), (3.14, 0)], 16, x=tx + .02, z=ty + 1.62, axis="Z", mat="vpd", bev=0.0)
    for (x, y) in ((.30, 1.62), (-.28, 1.62)): lathe(T("nav"), c, [(2.55, 0), (2.55, .07), (2.60, .07), (2.635, .045), (2.645, 0)], 20, x=tx + x, z=ty + y, axis="Z", mat="vpd", bev=0.0)
    for s in (-1, 1): box(T("bustle"), c, (.94, .34, .42), P(s * .50, 2.24, 2.17), mat="vp", bev=.022); bt = Bits(); bt.box((.20, .02, .05), P(s * .50, 2.42, 2.26)); bt.box((.05, .02, .12), P(s * .16, 2.42, 2.20)); bt.box((.05, .02, .12), P(s * .84, 2.42, 2.20)); bt.done(T("bustlebits"), c, "vpd")
    roll(c, T, P(-.80, 2.26, 2.47), P(.10, 2.26, 2.47), .10); lift = Bits()
    for (x, y) in ((.86, -.62), (-.86, -.62), (.98, .60), (-.98, .60)): p = P(x, y, 2.52); lift.tube([p + Vector((-.05, 0, -.02)), p + Vector((-.05, 0, .07)), p + Vector((.05, 0, .07)), p + Vector((.05, 0, -.02))], .015, 6)
    lift.done(T("lift"), c, "vpd")
    # ------------------------------------------------------------ the long gun
    gz, gy = 2.17, ty - 1.42
    prism(G("mantlet"), c, rpoly([(gy - .10, gz - .27, .04), (gy + .40, gz - .27, 0), (gy + .40, gz + .27, 0), (gy + .02, gz + .27, .05), (gy - .42, gz + .17, .05), (gy - .46, gz - .15, .06)], 5), .72, x=tx, mat="vp", bev=.018)
    lathe(G("collar"), c, [(gy - .42, 0), (gy - .42, .165), (gy - .62, .150), (gy - .66, .120), (gy - .66, 0)], 36, x=tx, z=gz, axis="Y", mat="vpd", bev=.006)
    prof = [(gy - .60, 0), (gy - .60, .112)]; y = gy - .64
    for i in range(4): prof += [(y, .112 - i * .004), (y - .98, .110 - i * .004), (y - 1.0, .100 - i * .004), (y - 1.03, .100 - i * .004)]; y -= 1.05
    prof += [(y, .094), (y - .10, .094), (y - .10, 0)]; lathe(G("barrel"), c, prof, 36, x=tx, z=gz, axis="Y", mat="vp", bev=.003)
    for i in range(4): lathe(G("clamp"), c, [(gy - 1.10 - i * 1.05, .10), (gy - 1.10 - i * 1.05, .119 - i * .004), (gy - 1.135 - i * 1.05, .119 - i * .004), (gy - 1.135 - i * 1.05, .10)], 32, x=tx, z=gz, axis="Y", mat="vpd", bev=0.0)
    mz = y - .10; revolve(G("muzzle"), c, [(mz + .02, .0625), (mz + .02, .092), (mz - .28, .090), (mz - .30, .084), (mz - .30, .0625)], 36, x=tx, z=gz, axis="Y", mat="gunsteel", bev=.003); cyl_between(G("bore"), c, (tx, mz - .10, gz), (tx, mz - .11, gz), .062, 24, mat="dark", bev=0.0); box(G("mref"), c, (.05, .10, .045), (tx, mz - .20, gz + .105), mat="gunsteel", bev=.006)
    lathe(G("coax"), c, [(gy - .40, 0), (gy - .40, .032), (gy - .60, .028), (gy - .60, 0)], 16, x=tx - .25, z=gz + .06, axis="Y", mat="gunsteel", bev=0.0)
    TK["muzzle"] = (tx, mz - .30, gz); TK["coax"] = (tx - .25, gy - .61, gz + .06); TK["trun"] = (tx, gy + .20, gz); TK["mg"] = (gx, TK["roof"][1] - 1.44, TK["roofgun"][2] + .01)
    proto_link(c, .58, TK["pitch"], horns=2, style="grouser"); proto_road(c, .35, .46, dish=.055, holes=0, spokes=5); proto_sprocket(c, .315 + .048, .50, 13); proto_road(c, .29, .44, name="PIdler", spokes=8, dish=.03); proto_roller(c, .085, .38)

def run_t14(bake, size, do_prev=True, S=S_DEFAULT):
    c = coll("TLN_T14"); clear_coll(c); build_t14(c); clean_tools(c); tx, ty = TK_T
    piv = {"TurretYaw": {"pos": (tx, ty, 1.66), "axis": (0, 0, 1), "kind": "yaw"}, "TurretGun": {"pos": TK["trun"], "axis": (1, 0, 0), "kind": "pitch"}, "RoofYaw": {"pos": TK["roof"], "axis": (0, 0, 1), "kind": "yaw"}, "RoofGun": {"pos": TK["roofgun"], "axis": (1, 0, 0), "kind": "pitch"}}
    anc = {"Muzzle": {"pos": TK["muzzle"]}, "Coax": {"pos": TK["coax"]}, "RoofGun": {"pos": TK["mg"]}, "Driver": {"pos": (.60, -1.55, .85)}, "Gunner": {"pos": (-.60, -1.55, .85)}, "Commander": {"pos": (0, -1.55, .85)}, "Eye": {"pos": (tx + .56, ty - 1.12, 2.75)},
           "ExitRear": {"pos": (0, 6.3, 0), "look": (0, 1, 0)}, "ExitL": {"pos": (2.9, 0, 0)}, "ExitR": {"pos": (-2.9, 0, 0)}, "HeadL": {"pos": (1.42, -4.36, 1.365)}, "HeadR": {"pos": (-1.42, -4.36, 1.365)}, "TailL": {"pos": (1.66, 4.21, 1.33), "look": (0, 1, 0)}, "TailR": {"pos": (-1.66, 4.21, 1.33), "look": (0, 1, 0)}}
    for s, t in ((1, "L"), (-1, "R")):
        for i in range(2): anc["Deck%s%d" % (t, i + 1)] = {"pos": (s * 1.10, 2.35 + i * 1.0, 1.86), "look": (s, 0, 0)}   # soldiers ride on the engine deck
    info, out = finish_afv(c, "TLN_T14", piv, lambda c_, v, p: running_gear(c_, v, p, TK, piv), anc, size, bake, S)
    return info, shots(c, "TLN_T14") if do_prev else []


# ================================================================================================ T-80BVM (Iron Pact)
T8 = dict(x=1.46, pitch=.160, half=.047, front=(-2.98, .82, .270), rear=(2.86, .80, .305), front_proto="PIdler", rear_proto="PSprocket",
          roads=[(y, .335 + .063, .335) for y in (-2.40, -1.58, -.64, .18, 1.12, 1.94)], tops=[(y, 1.03, .085) for y in (-1.95, -.55, .85, 1.95)], sag=.020)
T8_T = (0.0, -.22)
def build_t80(c):
    H = lambda w: nm("Body", "Hull", w); T = lambda w: nm("TurretYaw", "Turret", w); G = lambda w: nm("TurretGun", "Turret", w)
    prism(H("tub"), c, [(-3.30, .60), (-3.62, .86), (-3.60, .98), (3.40, 1.00), (3.36, .66), (3.06, .46), (-2.94, .46)], 2.30, mat="vp", bev=.016)
    up = prism_y(H("upper"), c, [(-1.74, .97), (1.74, .97), (1.74, 1.30), (1.56, 1.36), (-1.56, 1.36), (-1.74, 1.30)], -3.62, 3.40, mat="vp", bev=.014)
    cut(up, prism("tG", c, [(-4.2, .78), (-3.62, .90), (-2.10, 1.365), (-2.10, 2.0), (-4.2, 2.0)], 4.4, bev=0.0))
    ga = math.atan2(1.365 - .90, 1.52); gn = Vector((0, -math.sin(ga), math.cos(ga))); gp = lambda x, y, h=0: Vector((x, y, .90 + (y + 3.62) * math.tan(ga))) + gn * h
    # the nose: a carpet of flat boxes in five columns, the middle one broken by the driver's glass
    for r_, (y0, y1) in enumerate(((-3.54, -3.10), (-3.06, -2.62), (-2.58, -2.16))):
        for i in range(6):
            x = -1.30 + i * .52
            if r_ == 2 and abs(x) < .40: continue
            a, b = gp(0, y0), gp(0, y1); slab(c, H, "wedge", (a.y, a.z), (b.y, b.z), .490, .085, x=x, bev=.012); m = (a + b) / 2 + gn * .088; q = Bits()
            for (sx, sy) in ((-1, -1), (1, -1), (-1, 1), (1, 1)): p = m + Vector((x + sx * .19, 0, 0)) + (b - a).normalized() * sy * .16; q.cyl(p, p + gn * .012, .014, 6)
            q.done(H("wedgelug"), c, "vpd")
    bx = Bits(); [bx.box((.34, .012, .38), (-1.38 + i * .345, -3.60 + (i % 2) * .012, .66), (R(-6), 0, 0)) for i in range(9)]; bx.done(H("noseflap"), c, "pad")
    prism(H("splash"), c, [(-2.12, 1.35), (-2.09, 1.35), (-2.04, 1.52), (-2.07, 1.52)], 2.5, mat="vpd", bev=.006)
    hatch(c, H, 0, -1.66, 1.355, .27, handle=90); [periscope(c, H, (dx, -2.00 + abs(dx) * .18, 1.355), yw, .19) for (dx, yw) in ((-.23, 24), (0, 0), (.23, -24))]
    for s in (-1, 1):
        gx = s * 1.47; prof = [(-3.94, .84), (-3.92, 1.02), (-3.78, 1.15), (-3.48, 1.24), (-3.10, 1.30), (-3.10, 1.26), (-3.46, 1.20), (-3.74, 1.11), (-3.875, 1.00), (-3.895, .84)]
        prism(H("mudguard"), c, prof, .62, x=gx, mat="vp", bev=.005); prism(H("flap"), c, [(-3.945, .87), (-3.925, .87), (-3.88, .50), (-3.90, .50)], .58, x=gx, mat="pad", bev=0.0)
        box(H("lampbox"), c, (.24, .16, .20), (s * 1.12, -3.42, 1.19), mat="vpd", bev=.020); lamp(c, H, (s * 1.12, -3.505, 1.19), .080, guard=True); lamp(c, H, (s * 1.36, -3.44, 1.20), .045, kind="lens")
        o = prism(H("eye"), c, rpoly([(-3.80, .74, .05), (-3.52, .68, 0), (-3.50, .90, 0), (-3.76, .89, .05)], 4), .07, x=s * .72, mat="vpd", bev=.010); cut(o, cylx("tE", c, .040, .2, -3.68, .80, x=s * .72, segs=16, bev=0.0))
        # sides: flat plate on top, soft cases with straps in front, bars at the engine, rubber under it
        xs = 1.78; prism(H("sideplate"), c, [(-3.10, 1.28), (3.28, 1.28), (3.28, .98), (2.98, .80), (-2.96, .80), (-3.10, .98)], .035, x=s * xs, mat="vp", bev=.005)
        for i in range(6): prism(H("rubber"), c, [(-3.00 + i * .98 + .01, .82), (-3.00 + (i + 1) * .98 - .01, .82), (-3.00 + (i + 1) * .98 - .01, .50), (-3.00 + i * .98 + (.22 if i == 0 else .01), .50)], .022, x=s * (xs - .005), mat="pad", bev=0.0)
        for j, z in enumerate((1.115, .815)):
            for i in range(8):
                y = -2.80 + i * .56 + j * .02; se = []
                for t_, f in ((-.5, .80), (-.44, .97), (0, 1.0), (.44, .97), (.5, .80)): se.append([(s * (xs + .035 + x_), y + t_ * .53, z + z_ * f) for (x_, z_) in ((0, -.140), (.075 * f, -.132), (.105 * f, -.07), (.105 * f, .07), (.075 * f, .132), (0, .140))])
                loft_rings(H("softcase"), c, se, mat="tarp" if False else "vp", bev=.012); q = Bits()
                for dy in (-.14, .14): q.bar((s * (xs + .142), y + dy, z - .13), (s * (xs + .142), y + dy, z + .13), .045, .010); q.box((.05, .06, .05), (s * (xs + .10), y + dy, z + .145))
                q.done(H("straps"), c, "strap")
        ya, yb = 1.72, 3.44; bars = Bits()
        for z in np.linspace(.66, 1.42, 9): bars.bar((s * (xs + .20), ya, z), (s * (xs + .20), yb, z), .040, .012)
        for y in np.linspace(ya, yb, 4): bars.bar((s * (xs + .19), y, .62), (s * (xs + .19), y, 1.46), .025, .05); bars.bar((s * (xs - .02), y, 1.22), (s * (xs + .19), y, 1.22), .03, .03)
        bars.done(H("bars"), c, "vpd")
        # boxes on the shelf over the tracks
        for (y0, y1, h) in ((-2.35, -1.30, .15), (-.10, .95, .17), (1.05, 1.95, .16)):
            box(H("shelfbox"), c, (.34, y1 - y0, h), (s * 1.56, (y0 + y1) / 2, 1.36 + h / 2 - .02), mat="vp", bev=.018); q = Bits(); [q.box((.02, .10, .06), (s * 1.735, y0 + (y1 - y0) * f, 1.36 + h - .06)) for f in (.25, .75)]; q.done(H("shelflug"), c, "vpd")
        lamp(c, H, (s * 1.60, 3.41, 1.24), .042, (0, 1, 0), "lensr"); prism(H("rearflap"), c, [(3.20, 1.14), (3.44, 1.10), (3.50, .66), (3.475, .66), (3.41, 1.07), (3.20, 1.11)], .58, x=s * 1.47, mat="pad", bev=0.0)
        o = prism(H("eyer"), c, rpoly([(3.34, .72, 0), (3.58, .76, .05), (3.58, .92, .05), (3.34, .96, 0)], 4), .07, x=s * .92, mat="vpd", bev=.010); cut(o, cylx("tE", c, .040, .2, 3.49, .84, x=s * .92, segs=16, bev=0.0))
    # behind the turret: the intake tower, two rows of grilles, the big square exhaust, log and cables
    box(H("deck"), c, (2.30, 1.55, .10), (0, 2.42, 1.385), mat="vp", bev=.014); box(H("cargo"), c, (1.70, .42, .26), (0, 1.52, 1.47), mat="vp", bev=.018)
    louvres(c, H, -.76, .76, 1.36, 1.68, 1.60, 6, tilt=-30)
    for s in (-1, 1): louvres(c, H, *sorted((s * .10, s * 1.00)), 1.92, 2.48, 1.435, 8, tilt=s * 30); louvres(c, H, *sorted((s * .10, s * 1.00)), 2.66, 3.08, 1.435, 6, tilt=-30)
    bolts_at(c, H, [(x, y, 1.435) for y in (1.80, 2.57, 3.15) for x in np.linspace(-1.08, 1.08, 9)], (0, 0, 1))
    ex = box(H("exh"), c, (1.86, .30, .46), (0, 3.50, 1.16), mat="hot_metal", bev=.014); cut(ex, box("tX", c, (1.72, .20, .36), (0, 3.62, 1.16), bev=0.0)); sl = Bits(); [sl.box((1.72, .012, .10), (0, 3.60, 1.02 + i * .070), (R(38), 0, 0)) for i in range(5)]; [sl.box((.02, .12, .36), (x, 3.58, 1.16)) for x in (-.43, 0, .43)]; sl.done(H("exhslat"), c, "hot_metal")
    lathe(H("log"), c, [(-1.36, 0), (-1.36, .10), (-.9, .112), (0, .105), (.9, .113), (1.36, .10), (1.36, 0)], 20, x=3.56, z=.80, axis="X", mat="wood_log", bev=0.0); st = Bits(); [st.tube([(x, 3.38, .88), (x, 3.50, .922), (x, 3.64, .90), (x, 3.69, .80), (x, 3.62, .69), (x, 3.42, .70)], .014, 6) for x in (-1.0, 1.0)]; st.done(H("logstrap"), c, "strap")
    towcable(c, H, [(1.20, 1.30, 1.40), (1.24, 1.9, 1.45), (1.22, 2.9, 1.45), (1.10, 3.30, 1.44)]); towcable(c, H, [(-1.20, 1.30, 1.40), (-1.24, 1.9, 1.45), (-1.22, 2.9, 1.45), (-1.10, 3.30, 1.44)])
    # ------------------------------------------------------------ turret: a low dome behind a collar of wedges
    tx, ty = T8_T; P = lambda x, y, z: Vector((tx + x, ty + y, z)); Z0 = 1.355
    lathe(T("ring"), c, [(Z0 - .02, 0), (Z0 - .02, 1.12), (Z0 + .05, 1.12), (Z0 + .05, 0)], 64, x=tx, z=ty, axis="Z", mat="vpd", bev=.004)
    def dome(k, z, n=40, dy=0.0):
        pts = []
        for i in range(n):
            a = 2 * math.pi * i / n; s_, c_ = math.sin(a), math.cos(a); e = 2.35; x_ = 1.30 * k * math.copysign(abs(s_) ** (2 / e), s_); y_ = -1.22 * k * math.copysign(abs(c_) ** (2 / e), c_); pts.append((tx + x_, ty + y_ + dy, z))
        return pts
    loft_rings(T("dome"), c, [dome(k, Z0 + z, dy=d) for (z, k, d) in ((.02, .90, 0), (.10, .985, 0), (.22, 1.0, 0), (.36, .955, .01), (.48, .855, .03), (.565, .70, .05), (.61, .50, .06), (.625, .02, .06))], mat="vp", bev=0.0)
    lathe(T("weld"), c, [(Z0 + .52, .82), (Z0 + .535, .845), (Z0 + .55, .82)], 48, x=tx, z=ty + .04, axis="Z", mat="vpd", bev=0.0)
    r0 = lambda a: 1.0 / math.sqrt((math.sin(a) / 1.30) ** 2 + (math.cos(a) / 1.22) ** 2); pol = lambda a, r, z: (tx + math.sin(a) * r, ty - math.cos(a) * r, z)
    for s in (-1, 1):
        A = [16, 33, 50, 67, 86]
        for i in range(4):
            a, b = R(A[i] + .8), R(A[i + 1] - .8); k = 1.0 - .10 * (i == 3)
            up_ = [[pol(s * q, r0(q) + dr * k, Z0 + z) for (dr, z) in ((-.30, .575), (-.24, .625), (.36, .345), (.33, .300), (-.05, .33))] for q in (a, b)]; lo_ = [[pol(s * q, r0(q) + dr * k, Z0 + z) for (dr, z) in ((-.05, .270), (.33, .285), (.36, .245), (.10, .035), (.02, .050))] for q in (a, b)]
            loft_rings(T("wedge"), c, up_, mat="vp", bev=.014); loft_rings(T("wedge"), c, lo_, mat="vp", bev=.014); q = Bits(); m = (a + b) / 2
            for da in (-.07, .07):
                p = Vector(pol(s * (m + da), r0(m) + .10, Z0 + .475)); n = (Vector((math.sin(s * m), -math.cos(s * m), 2.0))).normalized(); q.cyl(p - n * .01, p + n * .018, .018, 8)
            p = Vector(pol(s * m, r0(m) - .06, Z0 + .56)); q.box((.10, .05, .035), p, (0, 0, s * m)); q.done(T("wedgelug"), c, "vpd")
        smoke_tubes(c, T, pol(s * R(98), 1.40, Z0 + .30), (s * .62, -.78, .30), 4, .125, L=.25, r=.048, spread=6)
        # stowage boxes round the back, bars outside them
        for (a, b) in ((104, 128), (130, 154)): loft_rings(T("cargo"), c, [[pol(s * R(q), r, Z0 + z) for (r, z) in ((1.16, .06), (1.60, .06), (1.60, .42), (1.50, .47), (1.10, .47))] for q in (a, b)], mat="vp", bev=.016)
        bars = Bits()
        for z in np.linspace(.0, .56, 7): bars.tube([pol(s * R(q), 1.84, Z0 + z) for q in np.linspace(100, 176, 11)], .012, 6)
        for q in (100, 119, 138, 157, 176): bars.tube([pol(s * R(q), 1.84, Z0 - .03), pol(s * R(q), 1.84, Z0 + .60)], .014, 6); bars.tube([pol(s * R(q), 1.20, Z0 + .28), pol(s * R(q), 1.84, Z0 + .28)], .014, 6)
        bars.done(T("bars"), c, "vpd")
    lathe(T("snorkel"), c, [(-1.02, 0), (-1.02, .14), (-1.00, .155), (.30, .155), (.31, .165), (.36, .165), (.37, .155), (1.00, .155), (1.02, .14), (1.02, 0)], 32, x=ty + 1.40, z=Z0 + .28, axis="X", mat="vp", bev=0.0); st = Bits(); [st.tube([(tx + x, ty + 1.40 + .17 * math.cos(q), Z0 + .28 + .17 * math.sin(q)) for q in np.linspace(-1.2, 4.0, 12)], .014, 6) for x in (-.62, .72)]; st.done(T("snorkelstrap"), c, "strap")
    # commander right, gunner left; the big sight, the infrared eye, the long machine gun
    zc = Z0 + .60; hatch(c, T, tx + .46, ty + .18, zc - .02, .26, handle=90); lathe(T("cupola"), c, [(zc - .10, 0), (zc - .10, .40), (zc + .05, .40), (zc + .09, .36), (zc + .09, 0)], 40, x=tx - .46, z=ty + .16, axis="Z", mat="vp", bev=.005); hatch(c, T, tx - .46, ty + .20, zc + .08, .25, handle=-90)
    for yw in (-50, -18, 18, 50): q = R(yw); periscope(c, T, (tx - .46 + math.sin(q) * .34, ty + .16 - math.cos(q) * .34, zc + .08), yw, .13)
    prism(T("gsight"), c, rpoly([(ty - .74, zc - .16, 0), (ty - .20, zc - .06, 0), (ty - .20, zc + .24, .03), (ty - .62, zc + .24, .05), (ty - .74, zc + .15, .03)], 4), .44, x=tx + .50, mat="vp", bev=.012); box(T("gsdoor"), c, (.36, .02, .22), (tx + .50, ty - .745, zc + .035), mat="vpd", bev=.006); box(T("gsglass"), c, (.29, .02, .16), (tx + .50, ty - .755, zc + .035), mat="lens", bev=0.0); box(T("gshood"), c, (.48, .15, .024), (tx + .50, ty - .79, zc + .195), mat="vpd", bev=.006, rot=(R(-8), 0, 0))
    lathe(T("ireye"), c, [(-.16, 0), (-.16, .13), (.06, .13), (.09, .10), (.09, 0)], 28, x=tx + .90, z=ty - .62, axis="Z", mat="vpd", bev=.004).location = (0, 0, Z0 + .60); cyl_between(T("irglass"), c, (tx + .90, ty - .75, Z0 + .57), (tx + .90, ty - .762, Z0 + .57), .075, 20, mat="lens", bev=0.0)
    RY = lambda w: nm("RoofYaw", "Turret", w); RG = lambda w: nm("RoofGun", "Turret", w)
    gx, gy_, gz_ = tx - .46, ty - .16, zc + .36; mp = Bits(); mp.cyl((gx, gy_, zc + .05), (gx, gy_, gz_ - .06), .035, 12); mp.box((.12, .34, .06), (gx, gy_ + .02, gz_ - .07)); mp.tube([(gx - .06, gy_ + .42, gz_ - .02), (gx - .10, gy_ + .56, gz_ - .02), (gx + .10, gy_ + .56, gz_ - .02), (gx + .06, gy_ + .42, gz_ - .02)], .014, 6); mp.done(RY("mgmount"), c, "vpd"); T8["roof"] = (tx - .46, ty + .16, zc + .09); T8["roofgun"] = (gx, gy_ + .02, gz_ - .04)
    box(RG("mg"), c, (.10, .66, .14), (gx, gy_ + .10, gz_ + .02), mat="gunsteel", bev=.010); lathe(RG("mgbarrel"), c, [(gy_ - .22, 0), (gy_ - .22, .034), (gy_ - .34, .032), (gy_ - .36, .021), (gy_ - 1.14, .018), (gy_ - 1.14, .030), (gy_ - 1.30, .040), (gy_ - 1.30, 0)], 18, x=gx, z=gz_ + .03, axis="Y", mat="gunsteel", bev=0.0)
    box(RG("mgbox"), c, (.18, .34, .24), (gx + .16, gy_ + .02, gz_ - .04), mat="vp", bev=.014); bl = Bits(); [bl.box((.02, .07, .035), (gx + .055 + .012 * i, gy_, gz_ + .08 + .012 * math.sin(i))) for i in range(4)]; bl.done(RG("mgbelt"), c, "brass")
    whip(c, T, P(.70, .82, Z0 + .48), 2.2); lathe(T("mast"), c, [(zc - .02, 0), (zc - .02, .045), (zc + .05, .04), (zc + .05, .016), (zc + .38, .016), (zc + .38, .05), (zc + .45, .05), (zc + .48, .03), (zc + .48, 0)], 16, x=tx + .02, z=ty + .82, axis="Z", mat="vpd", bev=0.0)
    lf = Bits(); [lf.tube([P(x, y, Z0 + .56) + Vector((-.05, 0, -.03)), P(x, y, Z0 + .56) + Vector((-.05, 0, .06)), P(x, y, Z0 + .56) + Vector((.05, 0, .06)), P(x, y, Z0 + .56) + Vector((.05, 0, -.03))], .015, 6) for (x, y) in ((.78, .10), (-.90, -.10), (0, 1.0))]; lf.done(T("lift"), c, "vpd"); roll(c, T, P(-.86, 1.16, Z0 + .56), P(-.10, 1.30, Z0 + .56), .09)
    # ------------------------------------------------------------ the gun: a sleeve in four pieces and the swelling two thirds out
    gz, gy = Z0 + .29, ty - 1.10
    prism(G("mantlet"), c, rpoly([(gy + .30, gz - .22, 0), (gy + .30, gz + .22, 0), (gy - .16, gz + .20, .05), (gy - .22, gz - .18, .05)], 5), .56, x=tx, mat="vp", bev=.018); lathe(G("boot"), c, [(gy - .16, 0), (gy - .16, .19), (gy - .24, .20), (gy - .32, .175), (gy - .40, .18), (gy - .50, .135), (gy - .50, 0)], 32, x=tx, z=gz, axis="Y", mat="tarp", bev=0.0)
    prof = [(gy - .46, 0), (gy - .46, .108)]; y = gy - .50
    for i in range(2): prof += [(y, .108), (y - .92, .104), (y - .94, .092), (y - .97, .092)]; y -= .99
    prof += [(y, .100), (y - .40, .098), (y - .44, .128), (y - .50, .135), (y - 1.16, .135), (y - 1.22, .126), (y - 1.26, .094)]; y -= 1.28
    prof += [(y, .094), (y - .88, .088), (y - .90, .080), (y - .93, .080), (y - .95, .088), (y - 1.55, .084), (y - 1.57, 0)]; lathe(G("barrel"), c, prof, 36, x=tx, z=gz, axis="Y", mat="vp", bev=.003); mz = y - 1.57
    revolve(G("muzzle"), c, [(mz + .02, .0625), (mz + .02, .088), (mz - .16, .086), (mz - .18, .080), (mz - .18, .0625)], 36, x=tx, z=gz, axis="Y", mat="gunsteel", bev=.003); cyl_between(G("bore"), c, (tx, mz - .06, gz), (tx, mz - .07, gz), .062, 24, mat="dark", bev=0.0)
    lathe(G("coax"), c, [(gy - .12, 0), (gy - .12, .030), (gy - .34, .026), (gy - .34, 0)], 16, x=tx - .22, z=gz + .06, axis="Y", mat="gunsteel", bev=0.0)
    T8["muzzle"] = (tx, mz - .18, gz); T8["coax"] = (tx - .22, gy - .35, gz + .06); T8["trun"] = (tx, gy + .20, gz); T8["mg"] = (gx, gy_ - 1.31, gz_ + .03)
    proto_link(c, .56, T8["pitch"], horns=2, style="pad"); proto_road(c, .335, .44, dish=.05, holes=0, spokes=8); proto_sprocket(c, .305 + .047, .48, 12); proto_road(c, .27, .42, name="PIdler", spokes=6, dish=.03); proto_roller(c, .085, .36)

def run_t80(bake, size, do_prev=True, S=S_DEFAULT):
    c = coll("TLN_T80"); clear_coll(c); build_t80(c); clean_tools(c); tx, ty = T8_T
    piv = {"TurretYaw": {"pos": (tx, ty, 1.36), "axis": (0, 0, 1), "kind": "yaw"}, "TurretGun": {"pos": T8["trun"], "axis": (1, 0, 0), "kind": "pitch"}, "RoofYaw": {"pos": T8["roof"], "axis": (0, 0, 1), "kind": "yaw"}, "RoofGun": {"pos": T8["roofgun"], "axis": (1, 0, 0), "kind": "pitch"}}
    anc = {"Muzzle": {"pos": T8["muzzle"]}, "Coax": {"pos": T8["coax"]}, "RoofGun": {"pos": T8["mg"]}, "Driver": {"pos": (0, -1.50, .70)}, "Gunner": {"pos": (tx + .46, ty + .18, .95)}, "Commander": {"pos": (tx - .46, ty + .20, .95)}, "Eye": {"pos": (tx + .50, ty - .75, 1.99)},
           "ExitRear": {"pos": (0, 5.4, 0), "look": (0, 1, 0)}, "ExitL": {"pos": (2.8, 0, 0)}, "ExitR": {"pos": (-2.8, 0, 0)}, "HeadL": {"pos": (1.12, -3.52, 1.19)}, "HeadR": {"pos": (-1.12, -3.52, 1.19)}, "TailL": {"pos": (1.60, 3.42, 1.24), "look": (0, 1, 0)}, "TailR": {"pos": (-1.60, 3.42, 1.24), "look": (0, 1, 0)}}
    for s, t in ((1, "L"), (-1, "R")):
        for i in range(2): anc["Deck%s%d" % (t, i + 1)] = {"pos": (s * .95, 2.20 + i * .85, 1.45), "look": (s, 0, 0)}
    info, out = finish_afv(c, "TLN_T80", piv, lambda c_, v, p: running_gear(c_, v, p, T8, piv), anc, size, bake, S)
    return info, shots(c, "TLN_T80") if do_prev else []


# ================================================================================================ ABRAMS M1A2 (Pacific Coalition)
AB = dict(x=1.46, pitch=.170, half=.048, front=(-3.36, .84, .300), rear=(3.02, .82, .310), front_proto="PIdler", rear_proto="PSprocket",
          roads=[(y, .318 + .064, .318) for y in (-2.74, -1.90, -1.14, -.38, .38, 1.14, 1.90)], tops=[(y, 1.06, .09) for y in (-1.9, 1.5)], sag=.022)
AB_T = (0.0, .06)
def build_abrams(c):
    H = lambda w: nm("Body", "Hull", w); T = lambda w: nm("TurretYaw", "Turret", w); G = lambda w: nm("TurretGun", "Turret", w)
    prism(H("tub"), c, [(-3.42, .48), (-3.94, .94), (-3.94, 1.02), (3.84, 1.02), (3.84, .74), (3.56, .48)], 2.28, mat="vp", bev=.016)
    up = prism_y(H("upper"), c, [(-1.74, 1.00), (1.74, 1.00), (1.74, 1.38), (1.70, 1.42), (-1.70, 1.42), (-1.74, 1.38)], -3.96, 3.86, mat="vp", bev=.014)
    cut(up, prism("tG", c, [(-4.6, .90), (-3.95, 1.03), (-2.05, 1.422), (-2.05, 2.0), (-4.6, 2.0)], 4.6, bev=0.0)); ga = math.atan2(.392, 1.90); gn = Vector((0, -math.sin(ga), math.cos(ga))); gp = lambda x, y, h=0: Vector((x, y, 1.03 + (y + 3.95) * math.tan(ga))) + gn * h
    # driver in the middle, three glasses; plates and bolts on the long nose
    lathe(H("hatchring"), c, [(1.30, 0), (1.30, .40), (1.40, .40), (1.42, .37), (1.42, 0)], 36, x=0, z=-2.24, axis="Z", mat="vpd", bev=.005); hatch(c, H, 0, -2.20, 1.40, .30, handle=90); [periscope(c, H, (dx, -2.60 + abs(dx) * .30, 1.335 + abs(dx) * .06), yw, .20) for (dx, yw) in ((-.27, 28), (0, 0), (.27, -28))]
    for s in (-1, 1):
        a, b = gp(0, -3.60), gp(0, -2.70); slab(c, H, "plate", (a.y, a.z), (b.y, b.z), .74, .022, x=s * .92, bev=.006); bolts_at(c, H, [gp(s * .92 + sx * .31, y, .022) for sx in (-1, 0, 1) for y in (-3.52, -3.15, -2.78)], gn)
        # lamps in their boxes behind bars
        box(H("lampbox"), c, (.42, .20, .19), (s * 1.34, -3.36, 1.26), mat="vp", bev=.016); [lamp(c, H, (s * 1.34 + dx, -3.468, 1.265), .062, kind=k) for (dx, k) in ((-.10, "lightglass"), (.10, "lens"))]; gb = Bits()
        for xx in (-.23, .23): gb.tube([(s * 1.34 + xx, -3.20, 1.20), (s * 1.34 + xx, -3.52, 1.16), (s * 1.34 + xx, -3.54, 1.38), (s * 1.34 + xx, -3.22, 1.44)], .015, 6)
        [gb.tube([(s * 1.34 - .23, -3.53, z), (s * 1.34 + .23, -3.53, z)], .013, 6) for z in (1.22, 1.38)]; gb.done(H("lampguard"), c, "vpd")
        gx = s * 1.47; prism(H("mudguard"), c, [(-4.02, .92), (-3.98, 1.10), (-3.60, 1.20), (-3.60, 1.17), (-3.955, 1.075), (-3.985, .92)], .60, x=gx, mat="vp", bev=.004); prism(H("flap"), c, [(-4.03, .95), (-4.01, .95), (-3.93, .56), (-3.95, .56)], .58, x=gx, mat="pad", bev=0.0)
        o = prism(H("eye"), c, rpoly([(-4.12, .78, .05), (-3.80, .70, 0), (-3.74, .94, 0), (-4.08, .93, .05)], 4), .08, x=s * .78, mat="vpd", bev=.010); cut(o, cylx("tE", c, .045, .2, -3.99, .85, x=s * .78, segs=16, bev=0.0))
        # skirts: seven flat plates, tiles on the first five
        xs = 1.80; E = [-3.62, -2.70, -1.78, -.86, .06, .98, 1.90, 2.80]
        for i in range(7):
            a, b = E[i] + .008, E[i + 1] - .008; pf = [(a, 1.38), (b, 1.38), (b, .62), (a + (.34 if i == 0 else 0), .62), (a, .62 + (.36 if i == 0 else 0))]
            if i == 6: pf = [(a, 1.38), (b, 1.38), (b, 1.06), (b - .36, .72), (a, .62)]
            prism(H("skirt"), c, pf, .055 if i < 4 else .03, x=s * xs, mat="vp", bev=.007); q = Bits(); [q.cyl((s * (xs + .02), y, z), (s * (xs + .045), y, z), .018, 6) for y in (a + .12, b - .12) for z in (1.30, .98)]; q.box((.05, .16, .03), (s * (xs - .02), (a + b) / 2, 1.40)); q.done(H("skirtbits"), c, "vpd")
        for i in range(5):
            for k in range(2):
                y = E[i] + .23 + k * .46
                if i == 0 and k == 0: continue
                tile(c, H, (s * (xs + .115), y, 1.02), (.13, .435, .56), out=s, lug=False)
        # rail, fuel cap, cable on the deck
        towcable(c, H, [(s * 1.58, -1.7, 1.44), (s * 1.60, -.4, 1.44), (s * 1.58, 1.4, 1.46), (s * 1.50, 2.9, 1.50)], r=.018); lathe(H("cap"), c, [(1.41, 0), (1.41, .10), (1.445, .10), (1.46, .07), (1.46, 0)], 24, x=s * 1.28, z=-1.60, axis="Z", mat="vpd", bev=.003)
        lamp(c, H, (s * 1.60, 3.87, 1.34), .048, (0, 1, 0), "lensr"); box(H("tailbox"), c, (.24, .05, .14), (s * 1.60, 3.86, 1.34), mat="vpd", bev=.008); prism(H("rearflap"), c, [(3.62, 1.10), (3.88, 1.06), (3.94, .60), (3.915, .60), (3.85, 1.03), (3.62, 1.07)], .58, x=s * 1.47, mat="pad", bev=0.0)
        o = prism(H("eyer"), c, rpoly([(3.80, .66, 0), (4.06, .72, .05), (4.06, .90, .05), (3.80, .94, 0)], 4), .08, x=s * .86, mat="vpd", bev=.010); cut(o, cylx("tE", c, .045, .2, 3.97, .81, x=s * .86, segs=16, bev=0.0))
    # engine deck: a step up, long grilles, three grille doors behind
    prism(H("deck"), c, [(1.34, 1.40), (1.48, 1.54), (3.86, 1.54), (3.86, 1.40)], 3.36, mat="vp", bev=.012)
    for s in (-1, 1): louvres(c, H, *sorted((s * .92, s * 1.56)), 1.72, 3.60, 1.54, 22, tilt=28); louvres(c, H, *sorted((s * .12, s * .80)), 2.90, 3.60, 1.54, 9, tilt=28)
    box(H("plate"), c, (1.36, .92, .025), (0, 2.16, 1.545), mat="vp", bev=.006); bolts_at(c, H, [(x, y, 1.555) for y in (1.76, 2.16, 2.56) for x in (-.62, -.31, 0, .31, .62) if not (y == 2.16 and abs(x) < .6)], (0, 0, 1))
    rp = box(H("rearbox"), c, (3.30, .06, .72), (0, 3.87, 1.16), mat="vp", bev=.010)
    for (x0, x1) in ((-1.38, -.50), (-.44, .44), (.50, 1.38)):
        box(H("rgrillpit"), c, (x1 - x0, .012, .50), ((x0 + x1) / 2, 3.902, 1.18), mat="dark", bev=0.0); q = Bits(); w = .04
        for z in (.91, 1.45): q.box((x1 - x0 + .06, .05, w), ((x0 + x1) / 2, 3.92, z))
        for x in (x0, x1): q.box((w, .05, .56), (x, 3.92, 1.18))
        for i in range(9): q.box((x1 - x0, .008, .060), ((x0 + x1) / 2, 3.925, .945 + i * .058), (R(-35), 0, 0))
        q.done(H("rgrill"), c, "vpd")
    box(H("phone"), c, (.20, .10, .26), (-1.62, 3.90, 1.06), mat="vpd", bev=.010)
    # ------------------------------------------------------------ turret: a long flat wedge with cheeks, a rack full of kit behind
    tx, ty = AB_T; P = lambda x, y, z: Vector((tx + x, ty + y, z)); Z0 = 1.43
    lathe(T("ring"), c, [(Z0 - .02, 0), (Z0 - .02, 1.16), (Z0 + .08, 1.16), (Z0 + .08, 0)], 64, x=tx, z=ty, axis="Z", mat="vpd", bev=.004)
    ringp = lambda pts: [(tx + x, ty + y) for (x, y) in sym(pts)]
    sh = plan_loft(T("shell"), c, [(Z0 + .05, ringp([(.46, -1.66), (1.46, -1.04), (1.56, .20), (1.44, 1.35), (1.36, 2.34)])), (Z0 + .20, ringp([(.46, -1.84), (1.62, -1.14), (1.74, .20), (1.64, 1.38), (1.52, 2.42)])), (Z0 + .56, ringp([(.46, -1.46), (1.46, -.84), (1.60, .24), (1.54, 1.38), (1.46, 2.40)])), (Z0 + .80, ringp([(.42, -.72), (1.16, -.34), (1.34, .34), (1.36, 1.38), (1.30, 2.32)]))], mat="vp", bev=.018)
    cut(sh, box("tM", c, (.86, 1.30, .60), P(0, -1.70, Z0 + .32), bev=0.0)); ln = Bits()
    for s in (-1, 1):
        ln.bar(P(s * .98, -1.44, Z0 + .235), P(s * .92, -1.10, Z0 + .575), .020, .014); ln.bar(P(s * 1.66, -.42, Z0 + .235), P(s * 1.52, -.30, Z0 + .575), .020, .014); [ln.tube([P(s * 1.50, y - .10, Z0 + .60), P(s * 1.57, y - .10, Z0 + .64), P(s * 1.57, y + .10, Z0 + .64), P(s * 1.50, y + .10, Z0 + .60)], .012, 6) for y in (.30,)]
        # stowage along the side, smoke tubes, the box of the active defence with its two radar faces
        box(T("cargo"), c, (.22, 1.10, .40), P(s * 1.66, 1.78, Z0 + .40), mat="vp", bev=.018); q = Bits(); [q.box((.02, .10, .06), P(s * 1.775, y, Z0 + .53)) for y in (1.45, 1.78, 2.11)]; q.done(T("cargobits"), c, "vpd")
        smoke_tubes(c, T, P(s * 1.66, .98, Z0 + .44), (s * .70, -.70, .34), 3, .125, L=.22, r=.050, spread=8, rows=2)
        box(T("pano"), c, (.30, .84, .40), P(s * 1.74, .16, Z0 + .48), mat="vp", bev=.024); box(T("plate"), c, (.24, .50, .22), P(s * 1.76, .10, Z0 + .78), mat="vp", bev=.020); q = Bits(); q.box((.10, .70, .05), P(s * 1.60, .16, Z0 + .26)); [q.cyl(P(s * 1.88, -.14 + i * .20, Z0 + .52), P(s * 1.905, -.14 + i * .20, Z0 + .52), .065, 18) for i in range(3)]; q.done(T("apsbits"), c, "vpd")
        for (y, a) in ((-.30, 38), (.66, 128)):
            M_ = Matrix.Translation(P(s * 1.78, y, Z0 + .48)) @ Matrix.Rotation(R(a) * s, 4, 'Z'); o = box(T("radar"), c, (.34, .06, .34), (0, 0, 0), mat="vpd", bev=.012); o.matrix_basis = M_; o = box(T("radarface"), c, (.27, .014, .27), (0, 0, 0), mat="vp", bev=.004); o.matrix_basis = M_ @ Matrix.Translation((0, -.036, 0))
        whip(c, T, P(s * 1.10, 2.12, Z0 + .78), 2.4)
    ln.done(T("seams"), c, "vpd"); zr = Z0 + .80
    # roof: the gunner's house, the round eye, two hatches, the loader's gun and the remote gun
    prism(T("gsight"), c, rpoly([(ty - .74, zr - .20, 0), (ty + .02, zr - .02, 0), (ty + .02, zr + .20, .03), (ty - .58, zr + .22, .05), (ty - .74, zr + .10, .03)], 4), .50, x=tx - .62, mat="vp", bev=.014); [box(T("gsdoor"), c, (.20, .02, .22), P(-.62 + dx, -.748, zr - .005), mat="vpd", bev=.006) for dx in (-.115, .115)]; [box(T("gsglass"), c, (.15, .02, .16), P(-.62 + dx, -.758, zr - .005), mat="lens", bev=0.0) for dx in (-.115, .115)]
    q = P(.56, -.08, zr); lathe(T("citv"), c, [(q.z - .02, 0), (q.z - .02, .25), (q.z + .06, .25), (q.z + .08, .20), (q.z + .42, .20), (q.z + .46, .17), (q.z + .46, 0)], 36, x=q.x, z=q.y, axis="Z", mat="vp", bev=.005); box(T("citvwin"), c, (.26, .06, .24), q + Vector((0, -.185, .27)), mat="vpd", bev=.010); box(T("citvglass"), c, (.19, .02, .16), q + Vector((0, -.218, .27)), mat="lens", bev=0.0)
    hatch(c, T, tx - .56, ty + .66, zr + .02, .28, handle=90); [periscope(c, T, (tx - .56 + math.sin(R(a)) * .42, ty + .66 - math.cos(R(a)) * .42, zr), a, .16) for a in (-90, -45, 45, 90)]; hatch(c, T, tx + .56, ty + .66, zr, .30, handle=90)
    lathe(T("cupola"), c, [(zr - .01, .50), (zr + .05, .50), (zr + .05, .46), (zr - .01, .46)], 40, x=tx - .56, z=ty + .66, axis="Z", mat="vpd", bev=0.0)
    # the remote gun (12.7 mm) in front of the commander
    RY = lambda w: nm("RoofYaw", "Turret", w); RG = lambda w: nm("RoofGun", "Turret", w)
    gx, gy_, gz_ = tx - .56, ty + .16, zr + .40; AB["roof"] = (gx, gy_, zr); AB["roofgun"] = (gx, gy_, gz_); lathe(RY("rwbase"), c, [(zr - .01, 0), (zr - .01, .19), (zr + .09, .19), (zr + .12, .15), (zr + .20, .13), (zr + .20, 0)], 30, x=gx, z=gy_, axis="Z", mat="vpd", bev=.004); [box(RY("rwarm"), c, (.05, .26, .30), (gx + s * .15, gy_, gz_ - .06), mat="vp", bev=.012) for s in (-1, 1)]; box(RY("rwfoot"), c, (.36, .24, .06), (gx, gy_, gz_ - .20), mat="vp", bev=.010)
    box(RG("mg"), c, (.10, .64, .13), (gx, gy_ + .02, gz_ + .02), mat="gunsteel", bev=.010); lathe(RG("mgbarrel"), c, [(gy_ - .28, 0), (gy_ - .28, .036), (gy_ - .66, .034), (gy_ - .68, .021), (gy_ - 1.28, .018), (gy_ - 1.28, .026), (gy_ - 1.38, .026), (gy_ - 1.38, 0)], 18, x=gx, z=gz_ + .03, axis="Y", mat="gunsteel", bev=0.0)
    box(RG("mgbox"), c, (.20, .34, .26), (gx + .28, gy_ + .05, gz_ - .02), mat="vp", bev=.014); box(RG("rwsight"), c, (.17, .28, .20), (gx - .27, gy_ - .02, gz_ + .02), mat="vp", bev=.014); cyl_between(RG("rwlens"), c, (gx - .27, gy_ - .162, gz_ + .04), (gx - .27, gy_ - .172, gz_ + .04), .055, 20, mat="lens", bev=0.0); bl = Bits(); [bl.box((.02, .07, .035), (gx + .06 + .028 * i, gy_ + .02, gz_ + .07 + .015 * math.sin(i))) for i in range(5)]; bl.done(RG("mgbelt"), c, "brass")
    # the loader's gun with its little shield
    lx, ly, lz = tx + .56, ty + .24, zr + .30; mp = Bits(); mp.cyl((lx, ly, zr), (lx, ly, lz - .05), .030, 12); mp.box((.08, .26, .05), (lx, ly, lz - .05)); mp.tube([(lx - .30, ly + .02, zr + .02), (lx - .18, ly - .03, zr + .08), (lx + .18, ly - .03, zr + .08), (lx + .30, ly + .02, zr + .02)], .018, 6); mp.done(T("lgmount"), c, "vpd")
    box(T("lg"), c, (.07, .50, .10), (lx, ly + .06, lz + .02), mat="gunsteel", bev=.008); lathe(T("lgbarrel"), c, [(ly - .18, 0), (ly - .18, .022), (ly - .56, .016), (ly - .56, .024), (ly - .66, .024), (ly - .66, 0)], 16, x=lx, z=lz + .03, axis="Y", mat="gunsteel", bev=0.0)
    for s in (-1, 1): box(T("shield"), c, (.30, .022, .34), (lx + s * .20, ly - .14 + .05, lz + .06), mat="vp", bev=.008, rot=(R(-8), 0, R(s * 16)))
    box(T("plate"), c, (1.02, .74, .025), P(.46, 1.76, zr + .005), mat="vp", bev=.006); box(T("plate"), c, (1.02, .74, .025), P(-.62, 1.76, zr + .005), mat="vp", bev=.006); bolts_at(c, T, [P(x0 + sx * .45, 1.76 + sy * .31, zr + .017) for x0 in (.46, -.62) for sx in (-1, -.33, .33, 1) for sy in (-1, 1)], (0, 0, 1))
    lathe(T("mast"), c, [(zr - .02, 0), (zr - .02, .045), (zr + .06, .04), (zr + .06, .016), (zr + .44, .016), (zr + .44, .05), (zr + .51, .05), (zr + .54, .03), (zr + .54, 0)], 16, x=tx + .04, z=ty + 2.18, axis="Z", mat="vpd", bev=0.0)
    # the rack behind: rails, bags, rolls, a can
    rk = Bits(); y0, y1 = ty + 2.36, ty + 3.02
    for z in (.18, .36, .56): rk.tube([(tx - 1.36, y0, Z0 + z), (tx - 1.36, y1, Z0 + z), (tx + 1.36, y1, Z0 + z), (tx + 1.36, y0, Z0 + z)], .016, 8)
    for x in np.linspace(-1.36, 1.36, 8): rk.tube([(tx + x, y1, Z0 + .16), (tx + x, y1, Z0 + .58)], .013, 6)
    for i in range(7): rk.bar((tx - 1.36, y0 + .05 + i * .095, Z0 + .17), (tx + 1.36, y0 + .05 + i * .095, Z0 + .17), .05, .012)
    rk.done(T("rack"), c, "vpd"); bag(c, T, P(-.92, 2.70, Z0 + .37), (.62, .54, .38), 4); bag(c, T, P(-.24, 2.70, Z0 + .35), (.58, .52, .34), -5); bag(c, T, P(.42, 2.71, Z0 + .37), (.60, .54, .38), 3); box(T("ammocan"), c, (.34, .46, .32), P(1.02, 2.68, Z0 + .34), mat="vp", bev=.016); roll(c, T, P(-1.1, 2.70, Z0 + .66), P(.10, 2.72, Z0 + .66), .11); roll(c, T, P(.28, 2.68, Z0 + .62), P(1.22, 2.70, Z0 + .60), .09)
    lf = Bits(); [lf.tube([P(x, y, zr - .02) + Vector((-.05, 0, 0)), P(x, y, zr + .07) + Vector((-.05, 0, 0)), P(x, y, zr + .07) + Vector((.05, 0, 0)), P(x, y, zr - .02) + Vector((.05, 0, 0))], .015, 6) for (x, y) in ((1.12, .10), (-1.12, .10), (1.16, 1.32), (-1.20, 1.32))]; lf.done(T("lift"), c, "vpd")
    # ------------------------------------------------------------ the gun
    gz, gy = Z0 + .32, ty - 1.46
    prism(G("body"), c, rpoly([(gy + .30, gz - .24, 0), (gy + .30, gz + .26, 0), (gy - .16, gz + .20, .04), (gy - .40, gz + .10, .05), (gy - .40, gz - .14, .05), (gy - .20, gz - .24, .04)], 5), .80, x=tx, mat="vp", bev=.018); lathe(G("collar"), c, [(gy - .36, 0), (gy - .36, .160), (gy - .56, .150), (gy - .60, .125), (gy - .60, 0)], 36, x=tx, z=gz, axis="Y", mat="vpd", bev=.005)
    prof = [(gy - .54, 0), (gy - .54, .116)]; y = gy - .58
    for i in range(2): prof += [(y, .114), (y - .74, .110), (y - .76, .098), (y - .79, .098)]; y -= .81
    prof += [(y, .110), (y - .06, .110), (y - .10, .142), (y - .16, .150), (y - .74, .150), (y - .80, .140), (y - .84, .100)]; y -= .86
    prof += [(y, .100), (y - .86, .094), (y - .88, .084), (y - .91, .084), (y - .93, .092), (y - 1.36, .088), (y - 1.38, 0)]; lathe(G("barrel"), c, prof, 36, x=tx, z=gz, axis="Y", mat="vp", bev=.003); mz = y - 1.38
    revolve(G("muzzle"), c, [(mz + .02, .060), (mz + .02, .080), (mz - .20, .078), (mz - .22, .072), (mz - .22, .060)], 36, x=tx, z=gz, axis="Y", mat="gunsteel", bev=.003); cyl_between(G("bore"), c, (tx, mz - .08, gz), (tx, mz - .09, gz), .059, 24, mat="dark", bev=0.0); box(G("mref"), c, (.05, .10, .06), (tx, mz - .06, gz + .10), mat="gunsteel", bev=.006); lathe(G("coax"), c, [(gy - .34, 0), (gy - .34, .030), (gy - .52, .026), (gy - .52, 0)], 16, x=tx - .28, z=gz + .02, axis="Y", mat="gunsteel", bev=0.0)
    AB["muzzle"] = (tx, mz - .22, gz); AB["coax"] = (tx - .28, gy - .53, gz + .02); AB["trun"] = (tx, gy + .20, gz); AB["mg"] = (gx, gy_ - 1.39, gz_ + .03)
    proto_link(c, .62, AB["pitch"], horns=1, style="pad"); proto_road(c, .318, .46, dish=.050, spokes=0); proto_sprocket(c, .310 + .048, .52, 11); proto_road(c, .30, .44, name="PIdler", spokes=0, dish=.03); proto_roller(c, .09, .40)

def run_abrams(bake, size, do_prev=True, S=S_DEFAULT):
    c = coll("TLN_Abrams"); clear_coll(c); build_abrams(c); clean_tools(c); tx, ty = AB_T
    piv = {"TurretYaw": {"pos": (tx, ty, 1.43), "axis": (0, 0, 1), "kind": "yaw"}, "TurretGun": {"pos": AB["trun"], "axis": (1, 0, 0), "kind": "pitch"}, "RoofYaw": {"pos": AB["roof"], "axis": (0, 0, 1), "kind": "yaw"}, "RoofGun": {"pos": AB["roofgun"], "axis": (1, 0, 0), "kind": "pitch"}}
    anc = {"Muzzle": {"pos": AB["muzzle"]}, "Coax": {"pos": AB["coax"]}, "RoofGun": {"pos": AB["mg"]}, "Driver": {"pos": (0, -2.10, .72)}, "Gunner": {"pos": (tx - .56, ty + .10, 1.10)}, "Commander": {"pos": (tx - .56, ty + .66, 1.15)}, "Loader": {"pos": (tx + .56, ty + .66, 1.15)}, "Eye": {"pos": (tx - .62, ty - .76, 2.22)},
           "ExitRear": {"pos": (0, 5.8, 0), "look": (0, 1, 0)}, "ExitL": {"pos": (2.8, 0, 0)}, "ExitR": {"pos": (-2.8, 0, 0)}, "HeadL": {"pos": (1.34, -3.48, 1.26)}, "HeadR": {"pos": (-1.34, -3.48, 1.26)}, "TailL": {"pos": (1.60, 3.89, 1.34), "look": (0, 1, 0)}, "TailR": {"pos": (-1.60, 3.89, 1.34), "look": (0, 1, 0)}}
    for s, t in ((1, "L"), (-1, "R")):
        for i in range(2): anc["Deck%s%d" % (t, i + 1)] = {"pos": (s * 1.20, 3.20 + i * .10 if False else 2.55 + i * .85, 1.60), "look": (s, 0, 0)}
    info, out = finish_afv(c, "TLN_Abrams", piv, lambda c_, v, p: running_gear(c_, v, p, AB, piv), anc, size, bake, S)
    return info, shots(c, "TLN_Abrams") if do_prev else []


# ================================================================================================ Jan 1 2027: LEOPARD 2A8, T-90M, BMPT
def nose_lamps(c, H, x, y, z, w=.40, kinds=("lightglass", "lens")):
    for s in (-1, 1):
        box(H("lampbox"), c, (w, .18, .17), (s * x, y + .10, z), mat="vpd", bev=.016); n = len(kinds)
        for i, k in enumerate(kinds): lamp(c, H, (s * (x + (i - (n - 1) / 2) * w / n), y - .002, z + .005), min(.062, w / n * .40), kind=k)
        gb = Bits()
        for xx in (-w / 2 - .02, 0, w / 2 + .02): gb.tube([(s * x + xx, y + .16, z - .09), (s * x + xx, y - .07, z - .10), (s * x + xx, y - .07, z + .10), (s * x + xx, y + .16, z + .15)], .013, 6)
        gb.tube([(s * x - w / 2, y - .07, z), (s * x + w / 2, y - .07, z)], .013, 6); gb.done(H("lampguard"), c, "vpd")
def tow_eyes(c, H, x, y, z, back=False, shackle=True):
    k = 1 if back else -1
    for s in (-1, 1):
        o = prism(H("eye"), c, rpoly([(y + k * .26, z - .06, .05), (y, z - .12, 0), (y, z + .12, 0), (y + k * .24, z + .09, .05)][::1 if not back else -1], 4), .08, x=s * x, mat="vpd", bev=.010); cut(o, cylx("tE", c, .042, .2, y + k * .16, z, x=s * x, segs=16, bev=0.0))
        if shackle:
            yy = y + k * .16; tb = Bits(); tb.tube([(s * x - .09, yy, z), (s * x - .09, yy + k * .10, z - .03), (s * x, yy + k * .16, z - .05), (s * x + .09, yy + k * .10, z - .03), (s * x + .09, yy, z)], .022, 8); tb.cyl((s * x - .12, yy, z), (s * x + .12, yy, z), .024, 8); tb.done(H("shackle"), c, "gunsteel")
def fan_grille(c, N, x, y, z, r, n=26):
    """a round radiator outlet: ring, pit, hub, blades"""
    lathe(N("fanring"), c, [(z - .01, r), (z + .055, r), (z + .055, r + .05), (z - .01, r + .05)], 48, x=x, z=y, axis="Z", mat="vpd", bev=.004); lathe(N("pit"), c, [(z + .002, 0), (z + .002, r + .01), (z + .008, r + .01), (z + .008, 0)], 48, x=x, z=y, axis="Z", mat="dark", bev=0.0); b = Bits()
    for k in range(n): a = 2 * math.pi * k / n; b.bar((x + .10 * math.cos(a), y + .10 * math.sin(a), z + .032), (x + r * math.cos(a + .18), y + r * math.sin(a + .18), z + .032), .016, .030)
    for q in (.42, .74): b.tube([(x + r * q * math.cos(a), y + r * q * math.sin(a), z + .045) for a in np.linspace(0, 2 * math.pi, 29)], .008, 6)
    b.cyl((x, y, z), (x, y, z + .055), .11, 20); b.done(N("fan"), c, "vpd")
def aps_box(c, T, p, s, L=.86, h=.40, tubes=3):
    """the box of an active defence on the turret's side, two flat radars, launch tubes: outside = X * s"""
    p = Vector(p); box(T("pano"), c, (.28, L, h), p, mat="vp", bev=.024); box(T("plate"), c, (.24, L * .60, .20), p + Vector((s * .02, -.06, h / 2 + .09)), mat="vp", bev=.018); q = Bits()
    for i in range(tubes): y = -.22 + i * .20; q.cyl(p + Vector((s * .13, y, .04)), p + Vector((s * .17, y, .04)), .065, 18)
    q.box((.10, L * .84, .05), p + Vector((-s * .12, 0, -h / 2 - .01))); q.done(T("apsbits"), c, "vpd")
    for (y, a) in ((-L / 2 - .03, 38), (L / 2 + .05, 128)):
        M_ = Matrix.Translation(p + Vector((s * .03, y, .02))) @ Matrix.Rotation(R(a) * s, 4, 'Z'); o = box(T("radar"), c, (.33, .06, .33), (0, 0, 0), mat="vpd", bev=.012); o.matrix_basis = M_; o = box(T("radarface"), c, (.26, .014, .26), (0, 0, 0), mat="vp", bev=.004); o.matrix_basis = M_ @ Matrix.Translation((0, -.036, 0))
def aps_tubes(c, T, c0, s, angs, r=1.55, z=0, tilt=.35):
    """the other kind: short tubes looking up and out, round the turret"""
    tb = Bits(); cp = Bits()
    for a in angs:
        q = R(a); d = Vector((s * math.sin(q), -math.cos(q), tilt)).normalized(); p = Vector((c0[0] + s * math.sin(q) * r, c0[1] - math.cos(q) * r, z)); tb.cyl(p - d * .10, p + d * .28, .072, 18); tb.cyl(p + d * .20, p + d * .25, .080, 18); cp.cyl(p + d * .275, p + d * .29, .060, 18, .052); tb.box((.10, .10, .05), p - d * .06 - Vector((0, 0, .06)))
    tb.done(T("aps"), c, "vpd"); cp.done(T("apscaps"), c, "pad")
def remote_gun(c, D, gx, gy, zr, h=.40, box_side=1, L=1.28):
    """a machine gun nobody has to hold: RoofYaw and RoofGun"""
    RY = lambda w: nm("RoofYaw", "Turret", w); RG = lambda w: nm("RoofGun", "Turret", w); gz = zr + h; D["roof"] = (gx, gy, zr); D["roofgun"] = (gx, gy, gz); D["mg"] = (gx, gy - L - .12, gz + .03)
    lathe(RY("rwbase"), c, [(zr - .01, 0), (zr - .01, .19), (zr + .09, .19), (zr + .12, .15), (zr + .20, .13), (zr + .20, 0)], 30, x=gx, z=gy, axis="Z", mat="vpd", bev=.004); [box(RY("rwarm"), c, (.05, .26, .30), (gx + s * .15, gy, gz - .06), mat="vp", bev=.012) for s in (-1, 1)]; box(RY("rwfoot"), c, (.36, .24, .05), (gx, gy, gz - .20), mat="vpd", bev=.008)
    box(RG("mg"), c, (.10, .64, .13), (gx, gy + .02, gz + .02), mat="gunsteel", bev=.010); lathe(RG("mgbarrel"), c, [(gy - .28, 0), (gy - .28, .036), (gy - .66, .034), (gy - .68, .021), (gy - L, .018), (gy - L, .028), (gy - L - .10, .028), (gy - L - .10, 0)], 18, x=gx, z=gz + .03, axis="Y", mat="gunsteel", bev=0.0)
    k = box_side; box(RG("mgbox"), c, (.20, .34, .26), (gx + k * .28, gy + .05, gz - .02), mat="vp", bev=.014); box(RG("rwsight"), c, (.17, .28, .20), (gx - k * .27, gy - .02, gz + .02), mat="vp", bev=.014); cyl_between(RG("rwlens"), c, (gx - k * .27, gy - .162, gz + .04), (gx - k * .27, gy - .172, gz + .04), .055, 20, mat="lens", bev=0.0)
    bl = Bits(); [bl.box((.02, .07, .035), (gx + k * (.06 + .028 * i), gy + .02, gz + .07 + .015 * math.sin(i))) for i in range(5)]; bl.done(RG("mgbelt"), c, "brass")
def gunner_sight(c, T, tx, y0, y1, z0, z1, x, w=.48):
    prism(T("gsight"), c, rpoly([(y0, z0, 0), (y1, z0 + .12, 0), (y1, z1, .03), (y0 + .15, z1 + .01, .05), (y0, z1 - .10, .03)], 4), w, x=x, mat="vp", bev=.014); zc = (z0 + z1) / 2
    for dx in (-.24 * w, .24 * w): box(T("gsdoor"), c, (w * .43, .02, (z1 - z0) * .62), (x + dx, y0 - .006, zc), mat="vpd", bev=.006); box(T("gsglass"), c, (w * .32, .02, (z1 - z0) * .46), (x + dx, y0 - .016, zc), mat="lens", bev=0.0)
def pano_sight(c, T, x, y, z, h=.50, r=.19):
    lathe(T("citv"), c, [(z - .02, 0), (z - .02, r + .05), (z + .06, r + .05), (z + .08, r), (z + h - .05, r), (z + h, r - .03), (z + h, 0)], 36, x=x, z=y, axis="Z", mat="vp", bev=.005); box(T("citvwin"), c, (.25, .06, .22), (x, y - r + .012, z + h * .58), mat="vpd", bev=.010); box(T("citvglass"), c, (.18, .02, .15), (x, y - r - .022, z + h * .58), mat="lens", bev=0.0)
def big_gun(c, G, D, tx, gy, gz, r0, sections, fume=None, clamp=True, coax=(-.24, .06), mat="vp", muzzle=.18):
    """a tank gun in its heat sleeve: sections = [(length, radius)], fume = index of the thick one"""
    prof = [(gy + .04, 0), (gy + .04, r0)]; y = gy; cl = []
    for i, (L, r) in enumerate(sections):
        if i == fume: prof += [(y - .02, r - .03), (y - .07, r), (y - L + .07, r), (y - L + .02, r - .03)]
        else: prof += [(y - .005, r), (y - L + .03, r - .002), (y - L + .025, r - .012), (y - L, r - .012)]; cl.append((y - L + .05, r))
        y -= L
    prof += [(y, 0)]; lathe(G("barrel"), c, prof, 36, x=tx, z=gz, axis="Y", mat=mat, bev=.003)
    if clamp:
        for (q, r) in cl: lathe(G("clamp"), c, [(q, r - .01), (q, r + .008), (q - .035, r + .008), (q - .035, r - .01)], 32, x=tx, z=gz, axis="Y", mat="vpd", bev=0.0)
    revolve(G("muzzle"), c, [(y + .02, .0625), (y + .02, .086), (y - muzzle + .02, .084), (y - muzzle, .078), (y - muzzle, .0625)], 36, x=tx, z=gz, axis="Y", mat="gunsteel", bev=.003); cyl_between(G("bore"), c, (tx, y - .05, gz), (tx, y - .06, gz), .062, 24, mat="dark", bev=0.0); box(G("mref"), c, (.05, .09, .045), (tx, y - muzzle * .5, gz + .10), mat="gunsteel", bev=.006)
    cx, cz = coax; lathe(G("coax"), c, [(gy + .30, 0), (gy + .30, .030), (gy + .02, .026), (gy + .02, 0)], 16, x=tx + cx, z=gz + cz, axis="Y", mat="gunsteel", bev=0.0)
    D["muzzle"] = (tx, y - muzzle, gz); D["coax"] = (tx + cx, gy, gz + cz)
def rack(c, T, x, y0, y1, z0, z1, post=8):
    rk = Bits()
    for z in np.linspace(z0, z1, 4): rk.tube([(-x, y0, z), (-x, y1, z), (x, y1, z), (x, y0, z)], .015, 8)
    for q in np.linspace(-x, x, post): rk.tube([(q, y1, z0 - .02), (q, y1, z1 + .02)], .012, 6)
    for q in np.linspace(y0 + .05, y1 - .05, 6): rk.bar((-x, q, z0), (x, q, z0), .05, .012)
    rk.done(T("rack"), c, "vpd")
def mbt_anchors(D, T_, drv, eye, tail, head, deck, half=2.9, rear=5.9):
    tx, ty = T_; a = {"Muzzle": {"pos": D["muzzle"]}, "Coax": {"pos": D["coax"]}, "RoofGun": {"pos": D["mg"]}, "Driver": {"pos": drv}, "Gunner": {"pos": (tx - .5, ty + .2, .95)}, "Commander": {"pos": (tx - .5, ty + .8, 1.0)}, "Eye": {"pos": eye}, "ExitRear": {"pos": (0, rear, 0), "look": (0, 1, 0)}, "ExitL": {"pos": (half, 0, 0)}, "ExitR": {"pos": (-half, 0, 0)},
       "HeadL": {"pos": head}, "HeadR": {"pos": (-head[0], head[1], head[2])}, "TailL": {"pos": tail, "look": (0, 1, 0)}, "TailR": {"pos": (-tail[0], tail[1], tail[2]), "look": (0, 1, 0)}}
    for s, t in ((1, "L"), (-1, "R")):
        for i in range(2): a["Deck%s%d" % (t, i + 1)] = {"pos": (s * deck[0], deck[1] + i * deck[3], deck[2]), "look": (s, 0, 0)}
    return a
def run_mbt(vname, build, D, T_, zring, anc, bake, size, do_prev, S, roof=True):
    c = coll(vname); clear_coll(c); build(c); clean_tools(c)
    piv = {"TurretYaw": {"pos": (T_[0], T_[1], zring), "axis": (0, 0, 1), "kind": "yaw"}, "TurretGun": {"pos": D["trun"], "axis": (1, 0, 0), "kind": "pitch"}}
    if roof: piv["RoofYaw"] = {"pos": D["roof"], "axis": (0, 0, 1), "kind": "yaw"}; piv["RoofGun"] = {"pos": D["roofgun"], "axis": (1, 0, 0), "kind": "pitch"}
    info, out = finish_afv(c, vname, piv, lambda c_, v, p: running_gear(c_, v, p, D, piv), anc(), size, bake, S); return info, shots(c, vname) if do_prev else []


# ================================================================================================ LEOPARD 2A8 (Pacific Coalition)
LE = dict(x=1.50, pitch=.184, half=.050, front=(-3.28, .84, .300), rear=(3.22, .84, .320), front_proto="PIdler", rear_proto="PSprocket",
          roads=[(y, .35 + .066, .35) for y in (-2.62, -1.80, -.98, -.16, .66, 1.48, 2.30)], tops=[(y, 1.10, .09) for y in (-2.1, -.6, .9, 2.2)], sag=.018)
LE_T = (0.0, -.10)
def build_leo(c):
    H = lambda w: nm("Body", "Hull", w); T = lambda w: nm("TurretYaw", "Turret", w); G = lambda w: nm("TurretGun", "Turret", w)
    prism(H("tub"), c, [(-3.40, .50), (-3.84, .94), (-3.84, 1.04), (3.74, 1.04), (3.74, .78), (3.40, .50)], 2.32, mat="vp", bev=.016)
    up = prism_y(H("upper"), c, [(-1.84, 1.02), (1.84, 1.02), (1.84, 1.46), (1.76, 1.54), (-1.76, 1.54), (-1.84, 1.46)], -3.86, 3.78, mat="vp", bev=.014)
    cut(up, prism("tG", c, [(-4.5, .96), (-3.86, 1.08), (-1.86, 1.545), (-1.86, 2.2), (-4.5, 2.2)], 4.6, bev=0.0)); ga = math.atan2(.465, 2.0); gn = Vector((0, -math.sin(ga), math.cos(ga))); gp = lambda x, y, h=0: Vector((x, y, 1.08 + (y + 3.86) * math.tan(ga))) + gn * h
    # the extra plate over the nose, in four pieces, bolted
    for (x, w, y0, y1) in ((-.64, 1.24, -3.74, -2.98), (.64, 1.24, -3.74, -2.98), (.62, 1.28, -2.94, -2.16), (-1.06, .40, -2.94, -2.16)):
        a, b = gp(0, y0), gp(0, y1); slab(c, H, "plate", (a.y, a.z), (b.y, b.z), w, .060, x=x, bev=.012); bolts_at(c, H, [gp(x + sx * (w / 2 - .08), y, .060) for sx in (-1, 1) for y in (y0 + .09, (y0 + y1) / 2, y1 - .09)], gn, .016, .014)
    lo = slab(c, H, "plate", (-3.78, .98), (-3.44, .56), 2.10, .05, bev=.010); 
    # driver on the right
    dx = -.66; hatch(c, H, dx, -1.62, 1.54, .30, handle=90); [periscope(c, H, (dx + q, -2.06 + abs(q) * .25, 1.50), yw, .19) for (q, yw) in ((-.26, 26), (0, 0), (.26, -26))]; box(H("splash"), c, (1.06, .04, .10), (dx, -2.24, 1.50), mat="vpd", bev=.008, rot=(R(-18), 0, 0))
    nose_lamps(c, H, 1.42, -3.52, 1.27, .40); tow_eyes(c, H, .80, -3.82, .80)
    for s in (-1, 1):
        gx = s * 1.50; prism(H("mudguard"), c, [(-3.96, .96), (-3.93, 1.12), (-3.70, 1.20), (-3.30, 1.25), (-3.30, 1.215), (-3.69, 1.165), (-3.90, 1.09), (-3.925, .96)], .62, x=gx, mat="vp", bev=.004); prism(H("flap"), c, [(-3.965, 1.0), (-3.945, 1.0), (-3.90, .56), (-3.92, .56)], .60, x=gx, mat="pad", bev=0.0)
        # skirts: three thick boxes with a shaped lower edge in front, thin plates and rubber behind
        xs = 1.86
        for i in range(3):
            a, b = -3.48 + i * .86 + .010, -3.48 + (i + 1) * .86 - .010; pf = [(a, 1.44), (b, 1.44), (b, .66), (a + (.30 if i == 0 else 0), .66), (a, .66 + (.34 if i == 0 else 0))]
            prism(H("case"), c, pf, .13, x=s * (xs + .045), mat="vp", bev=.016); q = Bits(); [q.cyl((s * (xs + .10), y, z), (s * (xs + .130), y, z), .024, 6) for y in (a + .14, b - .14) for z in (1.32, .84 if i else 1.10)]
            q.tube([(s * (xs + .10), (a + b) / 2 - .10, 1.18), (s * (xs + .15), (a + b) / 2 - .10, 1.18), (s * (xs + .15), (a + b) / 2 + .10, 1.18), (s * (xs + .10), (a + b) / 2 + .10, 1.18)], .012, 6); q.box((.12, .12, .03), (s * (xs - .01), (a + b) / 2, 1.45)); q.done(H("casebits"), c, "vpd")
        E = [-.90, .05, 1.00, 1.95, 2.90, 3.62]
        for i in range(5):
            a, b = E[i] + .008, E[i + 1] - .008; pf = [(a, 1.42), (b, 1.42), (b, .86), (a, .86)] if i < 4 else [(a, 1.42), (b, 1.42), (b, 1.14), (b - .30, .86), (a, .86)]
            prism(H("skirt"), c, pf, .035, x=s * xs, mat="vp", bev=.006); q = Bits(); [q.cyl((s * (xs + .012), y, z), (s * (xs + .034), y, z), .016, 6) for y in (a + .12, b - .12) for z in (1.34, .94)]; q.box((.03, b - a - .16, .03), (s * (xs + .02), (a + b) / 2, 1.16)); q.done(H("skirtbits"), c, "vpd")
            if i < 4: prism(H("rubber"), c, [(a, .88), (b, .88), (b, .58), (a, .58)], .022, x=s * (xs - .004), mat="pad", bev=0.0)
        # smoke, tools, cable, tail
        towcable(c, H, [(s * 1.60, -1.5, 1.56), (s * 1.63, -.3, 1.56), (s * 1.60, 1.3, 1.57), (s * 1.55, 2.3, 1.60)], r=.018)
        lamp(c, H, (s * 1.62, 3.80, 1.36), .048, (0, 1, 0), "lensr"); box(H("tailbox"), c, (.26, .05, .16), (s * 1.62, 3.79, 1.36), mat="vpd", bev=.008); prism(H("rearflap"), c, [(3.52, 1.14), (3.80, 1.10), (3.86, .60), (3.835, .60), (3.77, 1.07), (3.52, 1.11)], .60, x=s * 1.50, mat="pad", bev=0.0)
        box(H("shelfbox"), c, (.32, .74, .15), (s * 1.60, 2.98, 1.61), mat="vp", bev=.016)
    tow_eyes(c, H, .88, 3.72, .82, True)
    # engine deck: two round outlets, side grilles; the back plate with its long exhaust grilles
    prism(H("deck"), c, [(1.50, 1.52), (1.60, 1.60), (3.74, 1.60), (3.78, 1.52)], 2.86, mat="vp", bev=.012)
    for s in (-1, 1): fan_grille(c, H, s * .74, 3.02, 1.60, .46); louvres(c, H, *sorted((s * .20, s * 1.32)), 1.78, 2.38, 1.60, 10, tilt=s * 30)
    bolts_at(c, H, [(x, y, 1.60) for y in (1.68, 2.48, 3.62) for x in np.linspace(-1.3, 1.3, 9)], (0, 0, 1)); box(H("rearbox"), c, (3.10, .06, .62), (0, 3.80, 1.22), mat="vp", bev=.010)
    for s in (-1, 1):
        x0, x1 = sorted((s * .30, s * 1.36)); box(H("rgrillpit"), c, (x1 - x0, .012, .30), ((x0 + x1) / 2, 3.832, 1.32), mat="dark", bev=0.0); q = Bits(); [q.box((x1 - x0, .010, .045), ((x0 + x1) / 2, 3.848, 1.20 + i * .050), (R(-35), 0, 0)) for i in range(6)]
        [q.box((x1 - x0 + .05, .05, .03), ((x0 + x1) / 2, 3.84, z)) for z in (1.155, 1.485)]; [q.box((.03, .05, .36), (x, 3.84, 1.32)) for x in (x0, (x0 + x1) / 2, x1)]; q.done(H("rgrill"), c, "hot_metal")
    jb = Bits(); [jb.box((.30, .14, .40), (x, 3.90, 1.02)) for x in (-.22, .22)]; jb.done(H("cargo"), c, "vp", .014); st = Bits(); [st.box((.34, .17, .035), (x, 3.895, z)) for x in (-.22, .22) for z in (.92, 1.12)]; st.done(H("canstrap"), c, "strap")
    # ------------------------------------------------------------ turret: a long flat box behind two arrow heads
    tx, ty = LE_T; P = lambda x, y, z: Vector((tx + x, ty + y, z)); Z0 = 1.56
    lathe(T("ring"), c, [(Z0 - .03, 0), (Z0 - .03, 1.14), (Z0 + .07, 1.14), (Z0 + .07, 0)], 64, x=tx, z=ty, axis="Z", mat="vpd", bev=.004); ringp = lambda pts: [(tx + x, ty + y) for (x, y) in sym(pts)]
    sh = plan_loft(T("shell"), c, [(Z0 + .05, ringp([(.40, -1.34), (1.44, -1.10), (1.50, .10), (1.46, 1.30), (1.40, 2.20)])), (Z0 + .30, ringp([(.40, -1.40), (1.50, -1.14), (1.56, .10), (1.52, 1.30), (1.46, 2.26)])), (Z0 + .74, ringp([(.40, -1.10), (1.34, -.90), (1.46, .10), (1.44, 1.30), (1.38, 2.22)])), (Z0 + .80, ringp([(.38, -1.00), (1.24, -.80), (1.38, .10), (1.36, 1.30), (1.30, 2.16)]))], mat="vp", bev=.016)
    cut(sh, box("tM", c, (.80, 1.20, .62), P(0, -1.34, Z0 + .34), bev=0.0))
    for s in (-1, 1):
        # the arrow: an upper and a lower wedge that meet in one sharp edge
        rows = [(.42, -2.18), (.98, -1.96), (1.56, -1.52)]; U, L_ = [], []
        for (x, yt) in rows:
            yb = -1.18 if x < 1.5 else -.72
            U.append([P(s * x, yt, Z0 + .36), P(s * x, yt + .03, Z0 + .40), P(s * x * .98, yb - .02, Z0 + .80), P(s * x * .98, yb + .30, Z0 + .80), P(s * x, yb + .30, Z0 + .36)])
            L_.append([P(s * x, yt, Z0 + .345), P(s * x, yb + .25, Z0 + .345), P(s * x * .97, yb + .25, Z0 + .07), P(s * x * .97, yb - .10, Z0 + .07), P(s * x, yt + .02, Z0 + .31)])
        for (a, b) in ((0, 1), (1, 2)):
            sh_ = lambda q, f: [Vector((v.x + (f * s), v.y, v.z)) for v in q]
            loft_rings(T("wedge"), c, [sh_(U[a], .008), sh_(U[b], -.008)], mat="vp", bev=.014); loft_rings(T("wedge"), c, [sh_(L_[a], .008), sh_(L_[b], -.008)], mat="vp", bev=.014)
        q = Bits()
        for (x, y, z) in ((.70, -1.50, .70), (1.26, -1.26, .70), (.70, -1.86, .55), (1.26, -1.58, .55)): p = P(s * x, y, Z0 + z); n = Vector((0, -.42, 1)).normalized(); q.cyl(p - n * .04, p + n * .020, .022, 8)
        q.done(T("wedgelug"), c, "vpd")
        # side modules, then boxes and the smoke tubes behind them
        for (a, b) in ((-.66, .16), (.18, .98)):
            o = loft_rings(T("case"), c, [[P(s * 1.50, y, Z0 + .10), P(s * 1.66, y, Z0 + .12), P(s * 1.72, y, Z0 + .40), P(s * 1.60, y, Z0 + .74), P(s * 1.46, y, Z0 + .78)] for y in (a, b)], mat="vp", bev=.014); q = Bits(); [q.cyl(P(s * 1.66, y, Z0 + .58), P(s * 1.70, y, Z0 + .595), .020, 6) for y in (a + .12, b - .12)]; [q.cyl(P(s * 1.67, y, Z0 + .24), P(s * 1.705, y, Z0 + .24), .020, 6) for y in (a + .12, b - .12)]; q.done(T("casebits"), c, "vpd")
        aps_box(c, T, P(s * 1.68, 1.42, Z0 + .50), s, .78, .40); smoke_tubes(c, T, P(s * 1.60, 2.02, Z0 + .30), (s * .80, -.50, .34), 4, .118, L=.22, r=.048, spread=7, rows=2); whip(c, T, P(s * 1.06, 2.06, Z0 + .78), 2.4)
    zr = Z0 + .80; gunner_sight(c, T, tx, ty - .86, ty - .10, zr - .10, zr + .24, tx - .66, .50); pano_sight(c, T, tx - .62, ty + .22, zr, .58, .19)
    hatch(c, T, tx - .62, ty + .80, zr + .02, .29, handle=90); [periscope(c, T, (tx - .62 + math.sin(R(a)) * .42, ty + .80 - math.cos(R(a)) * .42, zr), a, .15) for a in (-120, -75, -30, 30, 75, 120)]; hatch(c, T, tx + .56, ty + .66, zr, .30, handle=90)
    remote_gun(c, LE, tx + .54, ty - .02, zr, .40, 1)
    for (x, y, w, l) in ((.0, 1.52, 1.00, .76), (-.94, 1.62, .62, .70), (.94, 1.62, .62, .70), (.10, -.62, .62, .50)): box(T("plate"), c, (w, l, .028), P(x, y, zr + .006), mat="vp", bev=.006); bolts_at(c, T, [P(x + sx * (w / 2 - .06), y + sy * (l / 2 - .06), zr + .018) for sx in (-1, 0, 1) for sy in (-1, 1)], (0, 0, 1))
    box(T("gsight"), c, (.34, .46, .20), P(.30, .10, zr + .08), mat="vp", bev=.018); lathe(T("mast"), c, [(zr - .02, 0), (zr - .02, .045), (zr + .06, .04), (zr + .06, .016), (zr + .44, .016), (zr + .44, .05), (zr + .51, .05), (zr + .54, .03), (zr + .54, 0)], 16, x=tx, z=ty + 2.06, axis="Z", mat="vpd", bev=0.0)
    for s in (-1, 1): box(T("bustle"), c, (1.30, .26, .46), P(s * .68, 2.34, Z0 + .40), mat="vp", bev=.018); q = Bits(); [q.box((.05, .02, .12), P(s * .68 + dx, 2.48, Z0 + .44)) for dx in (-.42, .42)]; q.box((.22, .02, .05), P(s * .68, 2.48, Z0 + .52)); q.done(T("bustlebits"), c, "vpd")
    rack(c, T, 1.34, ty + 2.46, ty + 2.96, Z0 + .18, Z0 + .58); bag(c, T, P(-.86, 2.70, Z0 + .36), (.72, .40, .32)); bag(c, T, P(.02, 2.70, Z0 + .35), (.62, .40, .30), 4); roll(c, T, P(.46, 2.62, Z0 + .28), P(1.24, 2.62, Z0 + .28), .10); roll(c, T, P(.46, 2.80, Z0 + .30), P(1.24, 2.80, Z0 + .30), .11)
    gz, gy = Z0 + .36, ty - 1.52
    prism(G("mantlet"), c, rpoly([(gy + .50, gz - .26, 0), (gy + .50, gz + .26, 0), (gy + .04, gz + .26, .05), (gy - .22, gz + .12, .05), (gy - .22, gz - .12, .05), (gy + .04, gz - .26, .05)], 5), .74, x=tx, mat="vp", bev=.018); lathe(G("collar"), c, [(gy - .18, 0), (gy - .18, .17), (gy - .40, .155), (gy - .44, .125), (gy - .44, 0)], 36, x=tx, z=gz, axis="Y", mat="vpd", bev=.006)
    LE["trun"] = (tx, ty - 1.00, gz); big_gun(c, G, LE, tx, gy - .42, gz, .112, [(1.15, .110), (1.05, .106), (.90, .142), (1.10, .100), (1.05, .094)], fume=2, coax=(.25, .05))
    proto_link(c, .60, LE["pitch"], horns=2, style="pad"); proto_road(c, .35, .46, dish=.06, holes=8); proto_sprocket(c, .320 + .050, .50, 12); proto_road(c, .30, .44, name="PIdler", spokes=8, dish=.03); proto_roller(c, .09, .38)
def run_leo(bake, size, do_prev=True, S=S_DEFAULT): return run_mbt("TLN_Leopard", build_leo, LE, LE_T, 1.56, lambda: mbt_anchors(LE, LE_T, (-.66, -1.55, .80), (-.66, -.98, 2.44), (1.62, 3.81, 1.36), (1.42, -3.53, 1.27), (1.10, 2.35, 1.66, .85), 2.95, 5.9), bake, size, do_prev, S)


# ================================================================================================ the hull of the T-90M and the BMPT (Iron Pact)
TN = dict(x=1.50, pitch=.150, half=.047, front=(-3.06, .80, .260), rear=(2.92, .80, .310), front_proto="PIdler", rear_proto="PSprocket",
          roads=[(-2.34 + i * .86, .375 + .063, .375) for i in range(6)], tops=[(y, 1.06, .085) for y in (-1.7, .35, 2.1)], sag=.022)
def t90_hull(c, H, bustle=True):
    prism(H("tub"), c, [(-3.30, .62), (-3.58, .90), (-3.56, 1.00), (3.46, 1.02), (3.42, .68), (3.12, .46), (-2.96, .46)], 2.34, mat="vp", bev=.016)
    up = prism_y(H("upper"), c, [(-1.78, .98), (1.78, .98), (1.78, 1.32), (1.60, 1.40), (-1.60, 1.40), (-1.78, 1.32)], -3.60, 3.48, mat="vp", bev=.014)
    cut(up, prism("tG", c, [(-4.3, .78), (-3.60, .92), (-2.14, 1.405), (-2.14, 2.0), (-4.3, 2.0)], 4.6, bev=0.0)); ga = math.atan2(.485, 1.46); gn = Vector((0, -math.sin(ga), math.cos(ga))); gp = lambda x, y, h=0: Vector((x, y, .92 + (y + 3.60) * math.tan(ga))) + gn * h
    # the nose: big flat cases, three wide ones and a broken row round the driver's glass
    for r_, (y0, y1) in enumerate(((-3.52, -3.02), (-2.97, -2.47))):
        for i in range(4):
            x = -1.14 + i * .76; a, b = gp(0, y0), gp(0, y1); slab(c, H, "wedge", (a.y, a.z), (b.y, b.z), .725, .105, x=x, bev=.016); m = (a + b) / 2 + gn * .108; q = Bits()
            for (sx, sy) in ((-1, -1), (1, -1), (-1, 1), (1, 1)): p = m + Vector((x + sx * .30, 0, 0)) + (b - a).normalized() * sy * .18; q.cyl(p, p + gn * .014, .018, 6)
            q.tube([m + Vector((x - .09, 0, -.01)), m + Vector((x - .09, 0, 0)) + gn * .04, m + Vector((x + .09, 0, 0)) + gn * .04, m + Vector((x + .09, 0, -.01))], .010, 6); q.done(H("wedgelug"), c, "vpd")
    for s in (-1, 1): a, b = gp(0, -2.43), gp(0, -2.17); slab(c, H, "wedge", (a.y, a.z), (b.y, b.z), .90, .070, x=s * .98, bev=.014)
    bx = Bits(); [bx.box((.36, .012, .34), (-1.26 + i * .36, -3.60 + (i % 2) * .012, .68), (R(-6), 0, 0)) for i in range(8)]; bx.done(H("noseflap"), c, "pad")
    hatch(c, H, 0, -1.72, 1.40, .27, handle=90); [periscope(c, H, (dx, -2.06 + abs(dx) * .18, 1.40), yw, .20) for (dx, yw) in ((-.24, 22), (0, 0), (.24, -22))]; nose_lamps(c, H, 1.30, -3.40, 1.26, .36); tow_eyes(c, H, .74, -3.56, .78)
    for s in (-1, 1):
        gx = s * 1.50; prism(H("mudguard"), c, [(-3.90, .86), (-3.88, 1.04), (-3.74, 1.17), (-3.44, 1.26), (-3.06, 1.32), (-3.06, 1.28), (-3.42, 1.22), (-3.70, 1.13), (-3.835, 1.02), (-3.855, .86)], .62, x=gx, mat="vp", bev=.005); prism(H("flap"), c, [(-3.905, .90), (-3.885, .90), (-3.84, .50), (-3.86, .50)], .58, x=gx, mat="pad", bev=0.0)
        # sides: hard cases on the first two thirds, rubber under them, bars at the engine
        xs = 1.82
        for i in range(5):
            a, b = -3.06 + i * .92 + .010, -3.06 + (i + 1) * .92 - .010
            o = loft_rings(H("case"), c, [[(s * (xs - .05), y, .76), (s * (xs + .07), y, .80), (s * (xs + .10), y, 1.08), (s * (xs + .045), y, 1.34), (s * (xs - .05), y, 1.38)] for y in (a, b)], mat="vp", bev=.016); q = Bits()
            for y in (a + .13, b - .13): q.cyl((s * (xs + .08), y, .94), (s * (xs + .107), y, .94), .020, 6); q.cyl((s * (xs + .06), y, 1.22), (s * (xs + .090), y, 1.22), .020, 6); q.box((.14, .08, .03), (s * (xs - .04), y, 1.395))
            q.bar((s * (xs + .085), (a + b) / 2, .84), (s * (xs + .085), (a + b) / 2, 1.30), .05, .018); q.done(H("casebits"), c, "vpd"); prism(H("rubber"), c, [(a, .80), (b, .80), (b, .46), (a + (.24 if i == 0 else 0), .46)], .022, x=s * (xs - .005), mat="pad", bev=0.0)
        ya, yb = 1.60, 3.50; bars = Bits()
        for z in np.linspace(.66, 1.46, 10): bars.bar((s * (xs + .16), ya, z), (s * (xs + .16), yb, z), .042, .012)
        for y in np.linspace(ya, yb, 5): bars.bar((s * (xs + .15), y, .62), (s * (xs + .15), y, 1.50), .025, .05); bars.bar((s * (xs - .08), y, 1.22), (s * (xs + .15), y, 1.22), .03, .03)
        bars.done(H("bars"), c, "vpd"); prism(H("sideplate"), c, [(1.56, 1.36), (3.36, 1.36), (3.36, 1.02), (3.06, .82), (1.56, .82)], .03, x=s * (xs - .05), mat="vp", bev=.005)
        for (y0, y1, h) in ((-2.20, -1.20, .16), (.35, 1.30, .18), (1.40, 2.30, .16)): box(H("shelfbox"), c, (.34, y1 - y0, h), (s * 1.60, (y0 + y1) / 2, 1.40 + h / 2 - .02), mat="vp", bev=.018); q = Bits(); [q.box((.02, .10, .06), (s * 1.775, y0 + (y1 - y0) * f, 1.40 + h - .06)) for f in (.25, .75)]; q.done(H("shelflug"), c, "vpd")
        lamp(c, H, (s * 1.64, 3.49, 1.26), .042, (0, 1, 0), "lensr"); prism(H("rearflap"), c, [(3.26, 1.16), (3.50, 1.12), (3.56, .64), (3.535, .64), (3.47, 1.09), (3.26, 1.13)], .58, x=s * 1.50, mat="pad", bev=0.0)
        q = (s * .58, 3.78, 1.36); lathe(H("drum"), c, [(q[0] - .48, 0), (q[0] - .48, .22), (q[0] - .46, .255), (q[0] - .17, .255), (q[0] - .155, .265), (q[0] - .14, .255), (q[0] + .14, .255), (q[0] + .155, .265), (q[0] + .17, .255), (q[0] + .46, .255), (q[0] + .48, .22), (q[0] + .48, 0)], 36, x=q[1], z=q[2], axis="X", mat="vp", bev=0.0); br = Bits()
        for dx in (-.31, .31): br.tube([(q[0] + dx, 3.44, 1.20), (q[0] + dx, 3.60, 1.10), (q[0] + dx, 3.78, 1.085), (q[0] + dx, 3.98, 1.17), (q[0] + dx, 4.05, 1.36), (q[0] + dx, 3.98, 1.55), (q[0] + dx, 3.78, 1.635), (q[0] + dx, 3.58, 1.55), (q[0] + dx, 3.44, 1.44)], .015, 6)
        br.done(H("drumstrap"), c, "vpd")
    tow_eyes(c, H, .92, 3.42, .80, True); prism(H("deck"), c, [(1.28, 1.38), (1.40, 1.47), (3.40, 1.47), (3.46, 1.38)], 2.50, mat="vp", bev=.014)
    for s in (-1, 1): louvres(c, H, *sorted((s * .10, s * 1.08)), 2.52, 3.16, 1.47, 9, tilt=-30)
    louvres(c, H, -1.05, 1.05, 1.72, 2.18, 1.47, 7, tilt=30); bolts_at(c, H, [(x, y, 1.47) for y in (1.52, 2.34, 3.30) for x in np.linspace(-1.12, 1.12, 9)], (0, 0, 1))
    ex = prism(H("exh"), c, rpoly([(2.20, 1.10, 0), (2.78, 1.10, .02), (2.78, 1.34, .02), (2.20, 1.34, 0)], 4), .20, x=1.90, mat="hot_metal", bev=.012); sl = Bits(); [sl.box((.012, .09, .20), (2.004, 2.28 + i * .105, 1.22), (0, 0, R(28))) for i in range(5)]; sl.done(H("exhslat"), c, "hot_metal")
    lathe(H("log"), c, [(-1.36, 0), (-1.36, .10), (-.9, .112), (0, .105), (.9, .113), (1.36, .10), (1.36, 0)], 20, x=3.66, z=.90, axis="X", mat="wood_log", bev=0.0); st = Bits(); [st.tube([(x, 3.46, .98), (x, 3.58, 1.02), (x, 3.74, 1.00), (x, 3.79, .90), (x, 3.72, .79), (x, 3.50, .80)], .014, 6) for x in (-1.0, 1.0)]; st.done(H("logstrap"), c, "strap")
    for s in (-1, 1): towcable(c, H, [(s * 1.24, -1.5, 1.42), (s * 1.27, -.2, 1.43), (s * 1.26, .9, 1.43), (s * 1.16, 1.5, 1.49), (s * 1.15, 3.0, 1.50)])
def t90_gear(c): proto_link(c, .58, TN["pitch"], horns=2, style="pad"); proto_road(c, .375, .44, dish=.06, holes=6); proto_sprocket(c, .310 + .047, .48, 14); proto_road(c, .26, .42, name="PIdler", spokes=8, dish=.03); proto_roller(c, .085, .36)

T9 = dict(TN); T9_T = (0.0, -.26)
def build_t90(c):
    H = lambda w: nm("Body", "Hull", w); T = lambda w: nm("TurretYaw", "Turret", w); G = lambda w: nm("TurretGun", "Turret", w); t90_hull(c, H); tx, ty = T9_T; P = lambda x, y, z: Vector((tx + x, ty + y, z)); Z0 = 1.40
    lathe(T("ring"), c, [(Z0 - .02, 0), (Z0 - .02, 1.14), (Z0 + .06, 1.14), (Z0 + .06, 0)], 64, x=tx, z=ty, axis="Z", mat="vpd", bev=.004); ringp = lambda pts: [(tx + x, ty + y) for (x, y) in sym(pts)]
    # a welded turret: cheeks that run back at a sharp angle, a flat roof, a box for the shells behind
    sh = plan_loft(T("shell"), c, [(Z0 + .05, ringp([(.44, -1.26), (1.16, -.84), (1.42, .02), (1.20, .90), (.72, 1.24)])), (Z0 + .34, ringp([(.44, -1.34), (1.22, -.90), (1.50, .02), (1.26, .94), (.74, 1.30)])), (Z0 + .60, ringp([(.44, -1.00), (1.02, -.66), (1.28, .04), (1.10, .86), (.66, 1.20)])), (Z0 + .68, ringp([(.40, -.74), (.84, -.46), (1.06, .06), (.94, .78), (.58, 1.08)]))], mat="vp", bev=.014)
    cut(sh, box("tM", c, (.74, 1.00, .56), P(0, -1.20, Z0 + .30), bev=0.0))
    for s in (-1, 1):
        # big cases over the cheeks: front pair, side pair
        edge = [(.40, -1.34), (1.24, -.90), (1.54, .02), (1.40, .58)]; out_ = [(.44, -1.86), (1.44, -1.30), (1.80, .00), (1.64, .60)]
        for i in range(3):
            (a, b), (a2, b2) = (edge[i], edge[i + 1]), (out_[i], out_[i + 1]); n = 2 if i == 0 else 2 if i == 1 else 1
            for k in range(n):
                f0, f1 = k / n + .012, (k + 1) / n - .012; le = lambda u, v, f: (u[0] + (v[0] - u[0]) * f, u[1] + (v[1] - u[1]) * f); rr = []
                for f in (f0, f1): e, o_ = le(a, b, f), le(a2, b2, f); rr.append([P(s * e[0], e[1], Z0 + .10), P(s * (e[0] * .55 + o_[0] * .45), e[1] * .55 + o_[1] * .45, Z0 + .06), P(s * o_[0], o_[1], Z0 + .32), P(s * o_[0], o_[1], Z0 + .37), P(s * (e[0] * .80 + o_[0] * .20), e[1] * .80 + o_[1] * .20, Z0 + .66), P(s * e[0] * .90, e[1] * .90, Z0 + .66)])
                loft_rings(T("wedge"), c, rr, mat="vp", bev=.016); m = sum((v for v in rr[0] + rr[1]), Vector()) / 12; q = Bits(); top = (rr[0][3] + rr[0][4] + rr[1][3] + rr[1][4]) / 4; nn = (top - Vector((tx, ty, Z0 + .1))).normalized(); q.tube([top + Vector((-.06, 0, -.02)), top + Vector((-.06, 0, 0)) + nn * .05, top + Vector((.06, 0, 0)) + nn * .05, top + Vector((.06, 0, -.02))], .011, 6)
                for v in (rr[0][4] * .8 + rr[0][3] * .2, rr[1][4] * .8 + rr[1][3] * .2): v = v.lerp(top, .25); q.cyl(v - nn * .01, v + nn * .022, .018, 6)
                q.done(T("wedgelug"), c, "vpd")
        smoke_tubes(c, T, P(s * 1.46, .76, Z0 + .44), (s * .72, -.62, .34), 6, .108, L=.22, r=.045, spread=6); aps_tubes(c, T, (tx, ty), s, (18, 40, 64, 88), 1.36, Z0 + .70, .55)
        # bars round the back
        bars = Bits()
        for z in np.linspace(.02, .58, 7): bars.tube([P(s * 1.52, .98, Z0 + z), P(s * 1.50, 1.60, Z0 + z), P(s * 1.44, 2.44, Z0 + z), P(s * 1.24, 2.62, Z0 + z), P(0, 2.62, Z0 + z)], .012, 6)
        for (x, y) in ((1.52, .98), (1.49, 1.72), (1.44, 2.44), (.80, 2.62), (.30, 2.62)): bars.tube([P(s * x, y, Z0 - .02), P(s * x, y, Z0 + .62)], .014, 6)
        bars.tube([P(s * 1.16, 1.60, Z0 + .30), P(s * 1.49, 1.72, Z0 + .30)], .014, 6); bars.done(T("bars"), c, "vpd"); [ch.cyl(P(s * (.12 + i * .13), 2.62, Z0 + .00), P(s * (.12 + i * .13), 2.62, Z0 - .20), .012, 6) for ch in [Bits()] for i in range(1)]
        box(T("radar"), c, (.30, .08, .26), P(s * .96, -.60, Z0 + .84), mat="vpd", bev=.012, rot=(R(6), 0, -s * R(40))); box(T("radarface"), c, (.24, .014, .20), P(s * .99, -.642, Z0 + .84), mat="vp", bev=.004, rot=(R(6), 0, -s * R(40)))
    box(T("bustle"), c, (2.16, 1.02, .50), P(0, 1.84, Z0 + .34), mat="vp", bev=.022); q = Bits(); [q.box((.30, .30, .02), P(x, 1.86, Z0 + .60)) for x in (-.66, 0, .66)]; [q.cyl(P(x, y, Z0 + .59), P(x, y, Z0 + .615), .018, 6) for x in np.linspace(-.96, .96, 7) for y in (1.42, 2.26)]; [q.box((.05, .03, .12), P(x, 2.36, Z0 + .40)) for x in (-.7, .7)]; q.done(T("bustlebits"), c, "vpd")
    lathe(T("snorkel"), c, [(-.98, 0), (-.98, .13), (-.96, .145), (.96, .145), (.98, .13), (.98, 0)], 30, x=ty + 2.44, z=Z0 + .46, axis="X", mat="vp", bev=0.0)
    zr = Z0 + .68; gunner_sight(c, T, tx, ty - .78, ty - .14, zr - .16, zr + .20, tx + .52, .46); pano_sight(c, T, tx + .02, ty + .28, zr, .54, .18)
    hatch(c, T, tx + .48, ty + .36, zr - .01, .26, handle=90); lathe(T("cupola"), c, [(zr - .10, 0), (zr - .10, .39), (zr + .04, .39), (zr + .08, .35), (zr + .08, 0)], 40, x=tx - .48, z=ty + .34, axis="Z", mat="vp", bev=.005); hatch(c, T, tx - .48, ty + .36, zr + .07, .25, handle=-90); [periscope(c, T, (tx - .48 + math.sin(R(a)) * .33, ty + .34 - math.cos(R(a)) * .33, zr + .07), a, .13) for a in (-60, -20, 20, 60)]
    remote_gun(c, T9, tx - .44, ty - .26, zr, .38, -1, 1.20); whip(c, T, P(.72, .96, Z0 + .62), 2.3); whip(c, T, P(-.72, .96, Z0 + .62), 2.0)
    lathe(T("mast"), c, [(zr - .02, 0), (zr - .02, .045), (zr + .05, .04), (zr + .05, .016), (zr + .38, .016), (zr + .38, .05), (zr + .45, .05), (zr + .48, .03), (zr + .48, 0)], 16, x=tx + .10, z=ty + .98, axis="Z", mat="vpd", bev=0.0)
    gz, gy = Z0 + .30, ty - 1.20; T9["trun"] = (tx, ty - .92, gz); prism(G("mantlet"), c, rpoly([(gy + .30, gz - .23, 0), (gy + .30, gz + .23, 0), (gy - .20, gz + .20, .05), (gy - .28, gz - .18, .05)], 5), .62, x=tx, mat="vp", bev=.018); lathe(G("boot"), c, [(gy - .22, 0), (gy - .22, .20), (gy - .32, .205), (gy - .42, .175), (gy - .52, .18), (gy - .62, .14), (gy - .62, 0)], 32, x=tx, z=gz, axis="Y", mat="tarp", bev=0.0)
    big_gun(c, G, T9, tx, gy - .58, gz, .110, [(1.00, .108), (1.00, .104), (.92, .138), (.95, .096), (.90, .090)], fume=2, coax=(-.24, .06)); t90_gear(c)
def run_t90(bake, size, do_prev=True, S=S_DEFAULT): return run_mbt("TLN_T90", build_t90, T9, T9_T, 1.40, lambda: mbt_anchors(T9, T9_T, (0, -1.56, .72), (.52, -1.06, 2.16), (1.64, 3.50, 1.26), (1.30, -3.41, 1.26), (1.00, 1.95, 1.53, .85), 2.95, 5.8), bake, size, do_prev, S)


# ================================================================================================ BMPT (Iron Pact): two thin guns, four missiles
BT = dict(TN); BT_T = (0.0, -.30)
def build_bmpt(c):
    H = lambda w: nm("Body", "Hull", w); T = lambda w: nm("TurretYaw", "Turret", w); G = lambda w: nm("TurretGun", "Turret", w); t90_hull(c, H); tx, ty = BT_T; P = lambda x, y, z: Vector((tx + x, ty + y, z)); Z0 = 1.40
    # a raised deck between nose and engine, a box for a grenade gunner on both sides of the driver
    plan_loft(H("deck"), c, [(1.38, [(1.52, -1.34), (1.52, 1.34), (-1.52, 1.34), (-1.52, -1.34)]), (1.58, [(1.38, -1.18), (1.38, 1.24), (-1.38, 1.24), (-1.38, -1.18)])], mat="vp", bev=.014)
    for s in (-1, 1):
        box(H("cargo"), c, (.36, 1.30, .30), (s * 1.44, -1.86, 1.50), mat="vp", bev=.020); q = Bits(); q.cyl((s * 1.44, -2.50, 1.53), (s * 1.44, -2.84, 1.55), .050, 18); q.cyl((s * 1.44, -2.80, 1.55), (s * 1.44, -2.86, 1.55), .058, 18); q.done(H("gl"), c, "gunsteel"); hatch(c, H, s * .74, -1.30, 1.50, .24, handle=90); periscope(c, H, (s * .74, -1.66, 1.42), 0, .18)
    Z0 = 1.57; lathe(T("ring"), c, [(Z0 - .02, 0), (Z0 - .02, 1.06), (Z0 + .06, 1.06), (Z0 + .06, 0)], 64, x=tx, z=ty, axis="Z", mat="vpd", bev=.004); ringp = lambda pts: [(tx + x, ty + y) for (x, y) in sym(pts)]
    plan_loft(T("shell"), c, [(Z0 + .05, ringp([(.40, -1.10), (.96, -.76), (1.16, .10), (1.10, .94), (.70, 1.30)])), (Z0 + .26, ringp([(.40, -1.16), (1.02, -.80), (1.22, .10), (1.16, .98), (.72, 1.36)])), (Z0 + .46, ringp([(.38, -.84), (.80, -.58), (.98, .12), (.94, .88), (.60, 1.22)]))], mat="vp", bev=.014); zr = Z0 + .46
    # the two towers that carry the guns and, outside, the missiles
    for s in (-1, 1):
        prism(T("body"), c, rpoly([(ty - .46, zr - .02, 0), (ty + .66, zr - .02, 0), (ty + .60, zr + .56, .06), (ty - .28, zr + .58, .08)], 4), .15, x=tx + s * .52, mat="vp", bev=.014); q = Bits(); [q.cyl(P(s * .60, y, zr + z), P(s * .622, y, zr + z), .020, 6) for (y, z) in ((-.2, .12), (.5, .12), (-.1, .46), (.45, .46))]; q.done(T("seams"), c, "vpd")
        aps_tubes(c, T, (tx, ty), s, (24, 50, 78), 1.10, Z0 + .40, .45); smoke_tubes(c, T, P(s * 1.16, .84, Z0 + .34), (s * .72, -.62, .34), 6, .108, L=.22, r=.045, spread=6); box(T("bustle"), c, (.84, .40, .36), P(s * .46, 1.50, Z0 + .28), mat="vp", bev=.018); whip(c, T, P(s * .80, 1.26, zr - .04), 2.2)
        # missiles in pairs, in long boxes that go up and down with the guns
        for k in range(2):
            z = zr + .22 + k * .30; x = tx + s * .90; o = prism_y(G("tile"), c, rpoly([(x - .135, z - .13, .03), (x + .135, z - .13, .03), (x + .135, z + .13, .03), (x - .135, z + .13, .03)], 3), ty - 1.30, ty + .56, mat="vp", bev=.008); q = Bits(); [q.box((.30, .035, .29), (x, y, z)) for y in (ty - 1.24, ty - .62, ty + .02, ty + .50)]; q.done(G("tilebits"), c, "vpd"); cyl_between(G("tubecap"), c, (x, ty - 1.31, z), (x, ty - 1.325, z), .10, 24, mat="pad", bev=0.0)
        box(G("gsight"), c, (.16, .46, .44), (tx + s * .69, ty - .20, zr + .36), mat="vpd", bev=.016)
    gz, gy = zr + .32, ty - .44; BT["trun"] = (tx, ty + .02, gz); box(G("mantlet"), c, (.84, .96, .44), (tx, ty - .06, gz), mat="vp", bev=.026); box(G("shelf"), c, (.74, .50, .16), (tx, ty + .10, gz + .28), mat="vp", bev=.018)
    for s in (-1, 1):
        x = tx + s * .18; lathe(G("barrel"), c, [(gy + .10, 0), (gy + .10, .075), (gy - .34, .070), (gy - .36, .050), (gy - .95, .046), (gy - .97, .036), (gy - 2.10, .030), (gy - 2.12, .046), (gy - 2.34, .046), (gy - 2.36, .030), (gy - 2.36, 0)], 24, x=x, z=gz, axis="Y", mat="gunsteel", bev=0.0); bb = Bits(); [bb.tube([(x + .040 * math.cos(a), gy - .97, gz + .040 * math.sin(a)), (x + .038 * math.cos(a), gy - 2.0, gz + .038 * math.sin(a))], .006, 6) for a in np.linspace(0, 2 * math.pi, 7)[:-1]]; bb.done(G("barrelribs"), c, "gunsteel"); cyl_between(G("bore"), c, (x, gy - 2.33, gz), (x, gy - 2.362, gz), .018, 14, mat="dark", bev=0.0)
    lathe(G("coax"), c, [(gy + .04, 0), (gy + .04, .030), (gy - .52, .020), (gy - .52, 0)], 16, x=tx, z=gz + .14, axis="Y", mat="gunsteel", bev=0.0); BT["muzzle"] = (tx, gy - 2.38, gz); BT["coax"] = (tx, gy - .54, gz + .14); BT["missile"] = (tx + .90, ty - 1.36, zr + .52)
    gunner_sight(c, T, tx, ty - .74, ty - .34, zr - .08, zr + .22, tx - .96 + .34, .30); pano_sight(c, T, tx, ty + .86, zr - .02, .96, .18); lathe(T("mast"), c, [(zr - .04, 0), (zr - .04, .045), (zr + .05, .04), (zr + .05, .016), (zr + .60, .016), (zr + .60, .05), (zr + .67, .05), (zr + .70, .03), (zr + .70, 0)], 16, x=tx + .34, z=ty + 1.16, axis="Z", mat="vpd", bev=0.0); t90_gear(c)
def run_bmpt(bake, size, do_prev=True, S=S_DEFAULT):
    def anc():
        BT["mg"] = BT["coax"]; a = mbt_anchors(BT, BT_T, (0, -1.56, .72), (-.62, -1.06, 2.14), (1.64, 3.50, 1.26), (1.30, -3.41, 1.26), (1.00, 1.95, 1.53, .85), 2.95, 5.8); del a["RoofGun"]; a["Missile"] = {"pos": BT["missile"]}; return a
    return run_mbt("TLN_BMPT", build_bmpt, BT, BT_T, 1.57, anc, bake, size, do_prev, S, roof=False)


BUILD_AFV = {}
for _k, _f in (("leo", "run_leo"), ("t90", "run_t90"), ("bmpt", "run_bmpt"), ("btr", "run_btr"), ("lav", "run_lav"), ("aav", "run_aav"), ("himars", "run_himars"), ("grad", "run_grad"), ("mig", "run_mig"), ("f35", "run_f35")):
    if _f in globals(): BUILD_AFV[_k] = globals()[_f]
if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    what = argv[0]; size = int(argv[argv.index("--size") + 1]) if "--size" in argv else 2048; t0 = time.time()
    try:
        for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
        info, pv = BUILD_AFV[what]("--nobake" not in argv, size, "--noprev" not in argv); res = {"ok": True, "what": what, "info": info, "previews": pv, "elapsed": round(time.time() - t0, 1)}
        if IS_WIN: bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "%s.blend" % what))
    except Exception as e: res = {"ok": False, "what": what, "error": str(e), "trace": traceback.format_exc()}
    json.dump(res, open(os.path.join(VDIR, "log_%s.json" % what), "w"), indent=1, default=str)
    print("VEH_RESULT", json.dumps({k: v for k, v in res.items() if k != "info"}, default=str), json.dumps({k: res.get("info", {}).get(k) for k in ("tris", "shown", "elapsed")}))
