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


# ================================================================================================ WHEELS (Dec 26 2026): the trucks
# TLN_HMV  (Pacific Coalition) after the M1151A1: wide, flat, plates bolted on, an open bed behind the cab. Same size, seats, doors, wheels and roof
#          ring as the truck it replaces, so everything that hangs on it (Tokoyo Death Highway: rack, armour, plow, tanks) still fits.
#          Its own parts: Hood (with the engine under it), four doors, four wheels, TurretYaw, TurretGun.
# TLN_Tigr (Iron Pact) after the GAZ Tigr-M: tall, narrow glass, a closed armoured box.
KINDS.update({
    "tyre": dict(base=(0.018, 0.018, 0.018), wear=(0.055, 0.050, 0.045), metal=0, rough=0.90, stipple=0.25, edge=0.4, mottle=0.4),
    "cast": dict(base=(0.085, 0.086, 0.088), wear=(0.24, 0.24, 0.24), metal=1, rough=0.62, mottle=0.5, edge=0.6),
    "hose": dict(base=(0.014, 0.014, 0.015), wear=(0.05, 0.05, 0.05), metal=0, rough=0.7, edge=0.2),
    "redpaint": dict(base=(0.30, 0.020, 0.014), wear=(0.4, 0.38, 0.36), metal=0, rough=0.5, edge=0.6, scratch=0.3),
    "olive": dict(base=(0.062, 0.068, 0.040), wear=(0.22, 0.22, 0.20), metal=0, rough=0.62, edge=0.7, scratch=0.35, patch=0.3),
    "canvas2": dict(base=(0.108, 0.104, 0.070), wear=(0.18, 0.17, 0.13), metal=0, rough=0.94, weave=1.0, edge=0.2, mottle=0.35),
    "seat2": dict(base=(0.052, 0.054, 0.042), wear=(0.13, 0.13, 0.11), metal=0, rough=0.9, weave=0.8, edge=0.25),
    "screenoff": dict(base=(0.010, 0.014, 0.016), wear=(0.03, 0.03, 0.03), metal=0, rough=0.16, edge=0.0),
    "dial": dict(base=(0.30, 0.30, 0.27), wear=(0.4, 0.4, 0.4), metal=0, rough=0.4, edge=0.0),
})
HARD |= {"side", "plateside", "gril", "hoodtop", "fender", "armor", "bumper", "roof", "wall", "gshield", "panel", "bedside", "doorplate", "engine"}
PATCHES["TLN_HMV2"] = [("FlagL", (3, .70, .96), (-1, 0, 0), .26), ("FlagR", (-3, .70, .96), (1, 0, 0), .26), ("NumL", (3, -.26, .96), (-1, 0, 0), .28), ("NumR", (-3, -.26, .96), (1, 0, 0), .28), ("FlagB", (-.12, 5, .94), (0, -1, 0), .20)]
PATCHES["TLN_Tigr"] = [("FlagL", (3, .60, .99), (-1, 0, 0), .24), ("FlagR", (-3, .60, .99), (1, 0, 0), .24), ("NumL", (3, -.24, .99), (-1, 0, 0), .26), ("NumR", (-3, -.24, .99), (1, 0, 0), .26), ("FlagB", (.74, 5, 1.98), (0, -1, 0), .18)]
TK_SRC = os.path.join(HERE, "turret_kit.py")
WR, WX, WY = .465, .88, 1.65
RCX, RCY, RTOP, GZ, TRUN, SHY, MUZ_Y = 0.0, 0.50, 1.96, 2.27, (0.0, -0.16, 2.22), -0.36, -1.34
def old_gun(c):
    """the .50 of turret_kit, in the new paint"""
    s = open(TK_SRC, encoding="utf-8").read(); s = s[s.index("def build_gun(c):"):s.index("def run_m2(")]; s = s.replace('"jgsdf_plain"', '"vpd"').replace('"jgsdf"', '"vp"'); exec(compile(s, "gun", "exec"), globals()); globals()["build_gun"](c)

def proto_wheel(c, r=WR, w=.33, name="PWheel", style="mt", nuts=8, rim=.60):
    """a tyre with real blocks, a two-piece rim; +X is the outside, centred on the axle"""
    P = nm(name, "Run", "x"); h = w / 2; ri = r * rim
    revolve(P + "tyre", c, [(-h, ri), (-h - .004, ri + (r - ri) * .45), (-h + .006, r - .045), (-h + .035, r - .020), (-h * .5, r - .014), (h * .5, r - .014), (h - .035, r - .020), (h - .006, r - .045), (h + .004, ri + (r - ri) * .45), (h, ri)], 64, x=0, z=0, axis="X", mat="tyre", bev=0.0)
    b = Bits(); n = 30
    for k in range(n):
        a = 2 * math.pi * k / n; da = math.pi / n
        for s in (-1, 1):
            t = a + (da if s > 0 else 0); R_ = Matrix.Rotation(t, 4, 'X')
            q = bmesh.new(); bmesh.ops.create_cube(q, size=1.0); b._add(q, R_ @ Matrix.Translation((s * w * .13, 0, r - .008)) @ Matrix.Rotation(s * .35, 4, 'Z') @ Matrix.Diagonal((w * .23, r * .105, .024, 1)))      # the middle
            q = bmesh.new(); bmesh.ops.create_cube(q, size=1.0); b._add(q, R_ @ Matrix.Translation((s * w * .385, 0, r - .012)) @ Matrix.Rotation(s * -.12, 4, 'Z') @ Matrix.Diagonal((w * .20, r * .125, .026, 1)))   # the shoulder
            q = bmesh.new(); bmesh.ops.create_cube(q, size=1.0); b._add(q, R_ @ Matrix.Translation((s * (h - .001), 0, r - .052)) @ Matrix.Diagonal((.012, r * .085, .050, 1)))                                       # and down the side
    b.done(P + "tread", c, "tyre", 0.0)
    for (x, r1, r2) in ((h + .001, ri + (r - ri) * .30, ri + (r - ri) * .42),): revolve(P + "ringside", c, [(x, r1), (x + .005, r1 + .004), (x + .005, r2 - .004), (x, r2)], 56, x=0, z=0, axis="X", mat="tyre", bev=0.0)
    lathe_x(P + "rim", c, [(-h + .02, 0), (-h + .02, ri * .92), (-h + .002, ri * .96), (-h + .002, ri * 1.03), (-h + .03, ri * 1.03)], 48, "vpd")
    lathe_x(P + "dish", c, [(h - .16, 0), (h - .16, ri * .30), (h - .14, ri * .36), (h - .075, ri * .60), (h - .066, ri * .74), (h - .040, ri * .80), (h - .018, ri * .86), (h + .010, ri * .90), (h + .010, ri * 1.03), (h - .02, ri * 1.03), (h - .055, ri * .92), (h - .10, ri * .74), (h - .19, ri * .40), (h - .19, 0)], 48, "vpd")
    b = Bits()
    for k in range(16): a = 2 * math.pi * k / 16; b.cyl((h + .008, ri * .965 * math.cos(a), ri * .965 * math.sin(a)), (h + .022, ri * .965 * math.cos(a), ri * .965 * math.sin(a)), .0095, 6)
    b.done(P + "rimbolts", c, "steel", 0.0); b = Bits()
    for k in range(nuts): a = 2 * math.pi * (k + .5) / nuts; b.cyl((h - .076, ri * .665 * math.cos(a), ri * .665 * math.sin(a)), (h - .046, ri * .665 * math.cos(a), ri * .665 * math.sin(a)), .016, 6)
    b.done(P + "nuts", c, "steel", 0.0)
    lathe_x(P + "hub", c, [(h - .16, 0), (h - .16, ri * .28), (h - .06, ri * .26), (h - .045, ri * .20), (h - .010, ri * .19), (h - .002, ri * .15), (h - .002, 0)], 32, "vpd")
    b = Bits(); b.tube([(h - .004, .02, .02), (h + .012, ri * .30, ri * .25), (h - .03, ri * .62, ri * .52), (h + .004, ri * .70, ri * .58)], .008, 6); b.cyl((h - .004, 0, 0), (h + .012, 0, 0), .020, 10); b.done(P + "airline", c, "hose", 0.0)

def spread_wheels(spots, spare=None):
    """copies of the baked wheel: {part: (x, y, z)}; the outside of the rim looks away from the middle"""
    def f(c, v, protos):
        out = []; pr = protos["PWheel"]
        for pn, (x, y, z) in spots.items(): out.append(copies(c, "%s_%s_Run" % (v, pn), pr, [Matrix.Translation((x, y, z)) @ (Matrix.Identity(4) if x > 0 else Matrix.Rotation(math.pi, 4, 'Z'))], pn, "Run"))
        if spare: out.append(copies(c, "%s_Body_Run" % v, pr, [spare], "Body", "Run"))
        return out
    return f

def xpress(c, N, x, s, y0, y1, z0, z1, d=.012, w=.05):
    """the X pressed into a flat plate, and a frame round it"""
    b = Bits(); xx = x + s * d / 2
    b.bar((xx, y0, z0), (xx, y1, z1), d, w); b.bar((xx + s * .0012, y0, z1), (xx + s * .0012, y1, z0), d, w)
    for (a, q) in (((y0, z0), (y1, z0)), ((y0, z1), (y1, z1))): b.bar((xx + s * .003, a[0] - w * .4, a[1]), (xx + s * .003, q[0] + w * .4, q[1]), d, w * .8)
    for y in (y0, y1): b.bar((xx + s * .0022, y, z0 + w * .4), (xx + s * .0022, y, z1 - w * .4), d, w * .8)
    b.done(N("press"), c, "vp", .004)

def jerry(c, N, p, mat="olive"):
    """a 20 litre can, broad side to the back"""
    x, y, z = p; o = box(N("jerry"), c, (.165, .33, .44), (x, y, z), mat=mat, bev=.026); b = Bits()
    for s in (-1, 1): b.bar((x + s * .084, y - .11, z - .16), (x + s * .084, y + .11, z + .12), .008, .022); b.bar((x + s * .084, y + .11, z - .16), (x + s * .084, y - .11, z + .12), .008, .022)
    b.done(N("jerrypress"), c, mat, .003); b = Bits()
    for dx in (-.045, 0, .045): b.tube([(x + dx, y - .10, z + .215), (x + dx, y - .08, z + .262), (x + dx, y + .05, z + .262), (x + dx, y + .07, z + .215)], .010, 6)
    b.cyl((x, y + .115, z + .21), (x, y + .13, z + .262), .030, 12); b.done(N("jerrytop"), c, mat, 0.0)

def can50(c, N, p, rot=0, mat="olive"):
    """a steel ammunition box"""
    M_ = Matrix.Translation(p) @ Matrix.Rotation(R(rot), 4, 'Z'); o = box(N("ammocan"), c, (.16, .30, .19), (0, 0, 0), mat=mat, bev=.008); o.matrix_basis = M_
    o = box(N("ammolid"), c, (.17, .31, .022), (0, 0, .102), mat=mat, bev=.006); o.matrix_basis = M_; b = Bits(); b.tube([(0, -.05, .113), (0, -.05, .140), (0, .05, .140), (0, .05, .113)], .006, 6); b.box((.05, .012, .08), (0, -.156, .06)); o = b.done(N("ammobits"), c, "gunsteel"); o.matrix_basis = M_

def glassp(c, part, name, size, loc, rot=(0, 0, 0)):
    g = box(nm(part, "Glass", name), c, size, loc, mat="glass", bev=0.0, rot=rot); return g

def front_arch(y, out=.66, top=1.06, flat=.46, z0=.2, knee=.80): return [(y - out, z0), (y + out, z0), (y + out, knee), (y + flat, top), (y - flat, top), (y - out, knee)]

def build_hmv_new(c):
    H = lambda w: nm("Body", "Hull", w); C = lambda w: nm("Body", "Cabin", w); Hd = lambda w: nm("Hood", "Hull", w); T = lambda w: nm("TurretYaw", "Turret", w)
    # ------------------------------------------------------------ tub: from the firewall back
    tub = prism_y(H("tub"), c, [(-1.00, .54), (1.00, .54), (1.07, .64), (1.07, 1.17), (-1.07, 1.17), (-1.07, .64)], -.80, 2.43, mat="vp", bev=.012)
    cut(tub, box("tIn", c, (1.98, 3.02, .90), (0, .82, 1.13), mat="interior", bev=0.0))
    for s in (-1, 1):
        cut(tub, prism("tArch", c, front_arch(WY), .52, x=s * .96, mat="dark", bev=0.0))
        for (a, b) in ((-.70, .18), (.26, 1.10)): cut(tub, box("tDO", c, (.34, b - a, .62), (s * 1.02, (a + b) / 2, .95), mat="vpd", bev=0.0))
        # inside of the arches, flaps, side step with its armour lip
        prism(H("liner"), c, [(p[0], p[1]) for p in front_arch(WY, .64, 1.045, .45, .56, .79)], .03, x=s * .70, mat="dark", bev=0.0)
        prism(H("arch"), c, [(WY - .69, .64), (WY - .69, .81), (WY - .475, 1.09), (WY + .475, 1.09), (WY + .69, .81), (WY + .69, .64), (WY + .655, .64), (WY + .655, .80), (WY + .46, 1.055), (WY - .46, 1.055), (WY - .655, .80), (WY - .655, .64)], .035, x=s * 1.082, mat="pad", bev=.004)
        prism(H("flap"), c, [(WY + .70, .66), (WY + .72, .66), (WY + .74, .30), (WY + .72, .30)], .34, x=s * .90, mat="pad", bev=0.0)
        box(H("step"), c, (.15, 1.72, .05), (s * 1.10, .20, .575), mat="vpd", bev=.010); b = Bits(); [b.box((.12, .012, .010), (s * 1.10, -.58 + i * .066, .604)) for i in range(25)]; [b.box((.10, .05, .12), (s * 1.04, y, .56)) for y in (-.5, .2, .9)]; b.done(H("stepgrip"), c, "vpd")
    # ------------------------------------------------------------ the front without its hood: rails, radiator, engine, fender liners, bumper
    F = Bits()
    for s in (-1, 1): F.box((.09, 4.72, .15), (s * .43, .02, .47)); F.box((.06, 1.50, .05), (s * .56, -1.56, .98)); F.box((.05, .05, .42), (s * .56, -2.26, .78)); F.box((.05, .05, .46), (s * .56, -.86, .76))
    for y in (-2.30, -1.05, .9, 2.25): F.box((.86, .10, .10), (0, y, .47))
    F.done(H("frame"), c, "vpd", .008)
    for s in (-1, 1): prism(H("liner"), c, [(p[0], p[1]) for p in front_arch(-WY, .64, 1.00, .45, .52, .79)], .025, x=s * .60, mat="dark", bev=0.0); prism(H("wellt"), c, [(-WY - .62, .80), (-WY - .44, 1.01), (-WY + .44, 1.01), (-WY + .62, .80), (-WY + .64, .82), (-WY + .45, 1.035), (-WY - .45, 1.035), (-WY - .64, .82)], .42, x=s * .82, mat="dark", bev=0.0)
    wall = box(H("wall"), c, (2.06, .05, .72), (0, -.79, .94), mat="vpd", bev=.008)
    box(C("radiator"), c, (.96, .09, .46), (0, -2.10, .84), mat="cast", bev=.010); b = Bits(); [b.box((.90, .014, .006), (0, -2.152, .64 + i * .017)) for i in range(25)]; b.done(C("radfins"), c, "dark"); b = Bits(); b.box((1.02, .11, .06), (0, -2.10, 1.09)); b.cyl((.30, -2.10, 1.12), (.30, -2.10, 1.155), .035, 14); b.done(C("radtop"), c, "cast", .006)
    lathe(C("fanring"), c, [(-2.03, .20), (-2.03, .235), (-1.96, .235), (-1.96, .20)], 36, x=0, z=.84, axis="Y", mat="polymer", bev=0.0); b = Bits()
    for k in range(7): a = 2 * math.pi * k / 7; b.bar((.03 * math.cos(a), -1.99, .84 + .03 * math.sin(a)), (.19 * math.cos(a), -1.995, .84 + .19 * math.sin(a)), .05, .012)
    b.cyl((0, -2.02, .84), (0, -1.90, .84), .045, 16); b.done(C("fan"), c, "polymer")
    prism_y(C("engine"), c, [(-.16, .58), (.16, .58), (.20, .80), (.36, 1.00), (.24, 1.08), (-.24, 1.08), (-.36, 1.00), (-.20, .80)], -1.88, -1.12, mat="cast", bev=.014); box(C("oilpan"), c, (.28, .60, .14), (0, -1.45, .52), mat="cast", bev=.03)
    for s in (-1, 1):
        o = box(C("valve"), c, (.16, .70, .09), (s * .29, -1.50, 1.075), mat="redpaint" if False else "olive", bev=.022, rot=(0, R(s * 38), 0)); b = Bits(); [b.cyl((s * .315, -1.78 + i * .185, 1.115), (s * .33, -1.78 + i * .185, 1.135), .011, 6) for i in range(4)]
        for i in range(4): b.tube([(s * .345, -1.78 + i * .185, .99), (s * .41, -1.78 + i * .185, .96), (s * .43, -1.78 + i * .185, .88)], .026, 10)
        b.tube([(s * .43, -1.80, .88), (s * .43, -1.20, .86), (s * .42, -1.02, .70), (s * .40, -.86, .46)], .036, 10); b.done(C("manifold"), c, "hot_metal")
    lathe(C("airbox"), c, [(1.08, 0), (1.08, .15), (1.10, .175), (1.17, .175), (1.185, .16), (1.19, 0)], 36, x=0, z=-1.46, axis="Z", mat="polymer", bev=.004); b = Bits(); b.tube([(-.13, -1.44, 1.13), (-.30, -1.34, 1.15), (-.55, -1.08, 1.12), (-.72, -.95, 1.12)], .050, 12); b.done(C("airhose"), c, "hose"); b = Bits()
    b.tube([(.22, -1.92, 1.02), (.26, -2.0, 1.08), (.30, -2.05, 1.06)], .028, 10); b.tube([(-.20, -1.90, .66), (-.32, -1.98, .66), (-.38, -2.05, .68)], .028, 10); b.tube([(.40, -1.25, 1.02), (.55, -1.05, 1.06), (.60, -.82, 1.04)], .013, 8); b.tube([(.10, -1.15, 1.08), (.12, -.95, 1.12), (.30, -.82, 1.10)], .012, 8); b.tube([(-.10, -1.15, 1.08), (-.05, -.98, 1.10), (-.22, -.82, 1.08)], .010, 8); b.done(C("hoses"), c, "hose")
    b = Bits(); [b.cyl((x, -1.965, z), (x, -1.925, z), r_, 18) for (x, z, r_) in ((0, .66, .085), (.20, .98, .06), (-.22, .95, .07))]; b.done(C("pulleys"), c, "steel"); b = Bits(); b.tube([(-.085, -1.945, .66), (-.29, -1.945, .95), (-.20, -1.945, 1.02), (.19, -1.945, 1.04), (.26, -1.945, .97), (.085, -1.945, .64), (0, -1.945, .575), (-.085, -1.945, .66)], .010, 6); b.done(C("belt"), c, "rubber")
    box(C("washer"), c, (.18, .16, .22), (.52, -1.00, 1.02), mat="dial", bev=.02); box(C("relay"), c, (.22, .14, .16), (-.40, -.90, 1.06), mat="polymer", bev=.012)
    # bumper, brush guard, winch, shackles
    prism(H("bumper"), c, rpoly([(-2.60, .50, .02), (-2.42, .50, 0), (-2.42, .74, 0), (-2.60, .72, .03)], 4), 2.06, mat="vp", bev=.012); b = Bits()
    for s in (-1, 1):
        b.tube([(s * .56, -2.56, .70), (s * .56, -2.60, .92), (s * .56, -2.58, 1.10), (s * .52, -2.545, 1.20), (s * .40, -2.545, 1.225), (0, -2.545, 1.225)], .026, 10); b.tube([(s * .56, -2.60, .88), (s * .80, -2.58, .88), (s * .975, -2.52, .90), (s * 1.0, -2.48, 1.0), (s * .985, -2.49, 1.12), (s * .85, -2.555, 1.155), (s * .55, -2.575, 1.155)], .022, 10); b.tube([(s * .20, -2.56, .72), (s * .20, -2.60, .92), (s * .20, -2.56, 1.22)], .018, 8)
    b.tube([(-.56, -2.60, .92), (.56, -2.60, .92)], .020, 8); b.done(H("brush"), c, "vpd")
    for s in (-1, 1):
        o = prism(H("eye"), c, rpoly([(-2.74, .55, .05), (-2.58, .52, 0), (-2.58, .70, 0), (-2.72, .68, .05)], 4), .05, x=s * .74, mat="vpd", bev=.008); cut(o, cylx("tE", c, .032, .2, -2.68, .615, x=s * .74, segs=16, bev=0.0)); tb = Bits(); tb.tube([(s * .74 - .06, -2.68, .615), (s * .74 - .07, -2.76, .59), (s * .74, -2.80, .58), (s * .74 + .07, -2.76, .59), (s * .74 + .06, -2.68, .615)], .017, 8); tb.cyl((s * .74 - .085, -2.68, .615), (s * .74 + .085, -2.68, .615), .017, 8); tb.done(H("shackle"), c, "gunsteel")
    lathe(H("winch"), c, [(-.26, 0), (-.26, .085), (-.23, .085), (-.23, .062), (.23, .062), (.23, .085), (.26, .085), (.26, 0)], 28, x=-2.47, z=.83, axis="X", mat="cable", bev=0.0); box(H("winchbox"), c, (.16, .22, .20), (-.36, -2.46, .83), mat="vpd", bev=.014); box(H("fair"), c, (.30, .04, .10), (0, -2.615, .63), mat="gunsteel", bev=.01); b = Bits(); b.cyl((0, -2.64, .62), (0, -2.67, .60), .03, 10); b.done(H("hook"), c, "redpaint")
    bolts_at(c, H, [(x, -2.60, z) for x in (-.94, -.48, .48, .94) for z in (.55, .67)], (0, -1, 0), r=.014)
    # ------------------------------------------------------------ the hood: one big lid, wide and flat
    top = prism(Hd("hoodtop"), c, [(-2.33, 1.02), (-2.285, 1.205), (-.80, 1.345), (-.80, 1.27), (-2.235, 1.13), (-2.27, 1.02)], 1.40, mat="vp", bev=.014)
    for s in (-1, 1):
        o = prism(Hd("fender"), c, [(-2.36, .76), (-2.36, 1.02), (-2.31, 1.165), (-.80, 1.30), (-.80, .64), (-WY + .66, .64), (-WY + .66, .80), (-WY + .46, 1.06), (-WY - .46, 1.06), (-WY - .60, .88), (-2.28, .76)], .40, x=s * .87, mat="vp", bev=.012)
        cut(o, prism("tFi", c, [(-2.27, .70), (-2.27, 1.02), (-2.24, 1.10), (-.70, 1.24), (-.70, .60), (-.90, .60), (-.90, 1.10), (-2.2, 1.06)], .36, x=s * .84, bev=0.0)) if False else None
        prism(Hd("arch"), c, [(-WY + .69, .64), (-WY + .69, .81), (-WY + .475, 1.09), (-WY - .475, 1.09), (-WY - .635, .89), (-WY - .60, .87), (-WY - .46, 1.055), (-WY + .46, 1.055), (-WY + .655, .80), (-WY + .655, .64)], .035, x=s * 1.075, mat="pad", bev=.004)
        # lamps in square pits, marker lamps under them, side markers
        box(Hd("lamppit"), c, (.30, .05, .24), (s * .845, -2.352, .925), mat="vpd", bev=.012); lamp(c, Hd, (s * .845, -2.392, .945), .086); b = Bits(); [b.tube([(s * .845 + dx, -2.38, .845), (s * .845 + dx, -2.425, .86), (s * .845 + dx, -2.425, 1.03), (s * .845 + dx, -2.38, 1.045)], .008, 6) for dx in (-.055, .055)]; b.tube([(s * .845 - .10, -2.425, .945), (s * .845 + .10, -2.425, .945)], .008, 6); b.done(Hd("lampguard"), c, "vpd")
        box(Hd("marker"), c, (.13, .03, .05), (s * .90, -2.372, 1.085), mat="vpd", bev=.006); box(Hd("markerglass"), c, (.10, .012, .032), (s * .90, -2.392, 1.085), mat="lens", bev=0.0); box(Hd("sidemark"), c, (.012, .10, .035), (s * 1.074, -2.24, .96), mat="lensr" if False else "lens", bev=0.0)
        # latches, hinges, lifting eyes
        b = Bits(); b.box((.05, .15, .028), (s * .80, -2.20, 1.205), (R(5), 0, 0)); b.cyl((s * .80 - .04, -2.27, 1.19), (s * .80 + .04, -2.27, 1.19), .013, 8); b.done(Hd("latch"), c, "rubber", .005); b = Bits(); [b.tube([(s * .60 + dx, y, z), (s * .60 + dx, y, z + .055), (s * .60 + dx, y + .10, z + .062), (s * .60 + dx, y + .10, z + .01)], .013, 6) for (dx, y, z) in ((0, -2.12, 1.215), (0, -1.02, 1.32))]; b.done(Hd("lift"), c, "vpd")
    sl = math.atan2(.14, 1.485); hp = lambda x, y, h=0: Vector((x, y - h * math.sin(sl), 1.205 + (y + 2.285) * math.tan(sl) + h)); hn = Vector((0, -math.sin(sl), math.cos(sl)))
    # a raised vent panel and its slats, seams, bolts, the air scoop on the right
    M_ = Matrix.Translation(hp(.22, -1.62, .002)) @ Matrix.Rotation(sl, 4, 'X'); pre = set(c.objects); louvres(c, Hd, -.30, .30, -.24, .24, 0, 10, tilt=40)
    for o in set(c.objects) - pre: o.matrix_basis = M_ @ o.matrix_basis
    b = Bits(); [b.bar(hp(x, -2.24, .004), hp(x, -.83, .004), .020, .010) for x in (-.66, .66)]; b.bar(hp(-.66, -1.02, .004), hp(.66, -1.02, .004), .016, .010); b.done(Hd("seams"), c, "vpd"); bolts_at(c, Hd, [hp(x, y, .002) for x in (-.60, -.30, 0, .30, .60) for y in (-.90,)] + [hp(s * .60, y, .002) for s in (-1, 1) for y in (-1.95, -1.70, -1.45, -1.20)], hn)
    o = prism(Hd("scoop"), c, rpoly([(-1.30, 1.27, 0), (-1.34, 1.38, .03), (-.95, 1.44, .04), (-.86, 1.33, 0)], 4), .34, x=-.44, mat="vp", bev=.014); box(Hd("scoopmouth"), c, (.27, .03, .075), (-.44, -1.325, 1.335), mat="dark", bev=0.0, rot=(R(16), 0, 0)); b = Bits(); [b.box((.27, .012, .010), (-.44, -1.345, 1.305 + i * .022)) for i in range(4)]; b.done(Hd("scoopslat"), c, "vpd")
    towcable(c, Hd, [hp(.58, -2.10, .02), hp(.615, -1.7, .02), hp(.60, -1.2, .02), hp(.61, -.90, .02)], r=.012)
    # the grille: seven tall slots in two rows, leaning back
    gr = prism(Hd("gril"), c, [(-2.335, .70), (-2.375, .72), (-2.345, 1.05), (-2.30, 1.18), (-2.26, 1.17), (-2.30, 1.04)], 1.36, mat="vp", bev=.010)
    for i in range(9): x = -.52 + i * .13; [cut(gr, box("tS", c, (.078, .30, h_), (x, -2.33, z_), bev=0.0)) for (z_, h_) in ((.815, .15), (1.005, .15))]
    box(Hd("grilldark"), c, (1.24, .012, .40), (0, -2.268, .91), mat="dark", bev=0.0)
    # ------------------------------------------------------------ windshield, cab, roof
    rk = R(17); wz = lambda t: (-.80 + t * .54 * math.sin(rk), 1.345 + t * .54 * math.cos(rk))
    y0, z0 = wz(0); y1, z1 = wz(1); fr = prism(H("frame2"), c, [(y0 - .045, z0 - .015), (y0 + .045, z0 - .03), (y1 + .045, z1 + .0), (y1 - .045, z1 + .015)], 2.08, mat="vp", bev=.010)
    for s in (-1, 1): cut(fr, prism("tW", c, [(wz(.12)[0] - .2, wz(.12)[1]), (wz(.12)[0] + .2, wz(.12)[1]), (wz(.88)[0] + .2, wz(.88)[1]), (wz(.88)[0] - .2, wz(.88)[1])], .86, x=s * .50, bev=0.0)); ym, zm = wz(.5); glassp(c, "Body", "wind", (.88, .030, .43), (s * .50, ym, zm), (-rk, 0, 0))
    bolts_at(c, H, [(x, wz(t)[0] - .045, wz(t)[1] + .004) for t in (.06, .94) for x in np.linspace(-.96, .96, 11)], (0, -math.cos(rk), math.sin(rk)), r=.010); b = Bits()
    for s in (-1, 1): wp = lambda x, t, h: Vector((s * x, *wz(t))) + Vector((0, -math.cos(rk), math.sin(rk))) * h; b.cyl(wp(.14, -.02, .03), wp(.14, -.02, .075), .024, 10); b.bar(wp(.14, -.02, .070), wp(.42, .50, .060), .014, .010); b.bar(wp(.27, .20, .045), wp(.62, .78, .045), .016, .020)
    b.done(H("wiper"), c, "gunsteel"); box(H("cowl"), c, (2.10, .10, .06), (0, -.80, 1.335), mat="vp", bev=.014)
    rf = box(H("roof"), c, (2.10, 1.80, .075), (0, .265, 1.875), mat="vp", bev=.016); cut(rf, cyl_between("tR", c, (0, RCY, 1.7), (0, RCY, 2.1), .485, 48)); box(H("rooffront"), c, (2.08, .10, .05), (0, -.625, 1.868), mat="vp", bev=.012)
    revolve(H("ring"), c, [(1.90, .485), (1.90, .60), (1.955, .60), (1.955, .485)], 64, x=0, z=RCY, axis="Z", mat="vpd", bev=.003); bolts_at(c, H, [(.565 * math.cos(2 * math.pi * k / 20), RCY + .565 * math.sin(2 * math.pi * k / 20), 1.952) for k in range(20)], (0, 0, 1), r=.011)
    bolts_at(c, H, [(s * 1.0, y, 1.912) for s in (-1, 1) for y in np.linspace(-.55, 1.08, 8)], (0, 0, 1)); b = Bits(); [b.tube([(s * .86 - .05, y, 1.90), (s * .86 - .05, y, 1.965), (s * .86 + .05, y, 1.965), (s * .86 + .05, y, 1.90)], .013, 6) for s in (-1, 1) for y in (-.50, 1.02)]; b.done(H("lift"), c, "vpd")
    for s in (-1, 1):
        for (y, w) in ((-.725, .15), (.22, .15), (1.13, .15)): box(H("pillar"), c, (.09, w, 1.16), (s * .985, y, 1.27), mat="vp", bev=.012)
        box(H("rail"), c, (.09, 1.92, .07), (s * 1.035, .20, 1.838), mat="vp", bev=.012); box(H("sill"), c, (.05, 1.90, .06), (s * 1.055, .20, .635), mat="vpd", bev=.010)
    rw = box(H("wall"), c, (2.08, .055, .70), (0, 1.165, 1.52), mat="vp", bev=.010); cut(rw, box("tRW", c, (.66, .3, .28), (0, 1.165, 1.63), bev=0.0)); glassp(c, "Body", "rear", (.70, .025, .32), (0, 1.165, 1.63)); b = Bits(); [b.box((.76, .02, .035), (0, 1.20, z)) for z in (1.475, 1.785)]; [b.box((.035, .02, .34), (x, 1.20, 1.63)) for x in (-.36, .36)]; b.done(H("rwframe"), c, "vpd", .004)
    box(H("wall2"), c, (1.98, .04, .52), (0, 1.17, .93), mat="interior", bev=.006)
    # roof kit: a flat antenna, a round one, the box of the radio, a roll
    box(H("flatant"), c, (.24, .24, .05), (.72, -.32, 1.945), mat="vpd", bev=.012); lathe(H("dome"), c, [(1.91, 0), (1.91, .085), (1.975, .085), (2.0, .06), (2.005, 0)], 28, x=-.74, z=-.36, axis="Z", mat="vpd", bev=.004)
    # ------------------------------------------------------------ the bed: plates, bows, canvas
    for s in (-1, 1):
        prism(H("bedside"), c, [(1.20, 1.17), (1.20, 1.44), (2.43, 1.44), (2.43, 1.17)], .045, x=s * 1.045, mat="vp", bev=.008); bolts_at(c, H, [(s * 1.068, y, z) for y in np.linspace(1.28, 2.35, 7) for z in (1.215, 1.395)], (s, 0, 0)); b = Bits(); b.tube([(s * 1.045, 1.22, 1.445), (s * 1.045, 1.22, 1.47), (s * 1.045, 2.40, 1.47), (s * 1.045, 2.40, 1.445)], .014, 8)
        [b.box((.03, .05, .06), (s * 1.045, y, 1.455)) for y in (1.5, 1.82, 2.14)]; b.done(H("bedrail"), c, "vpd")
        roll(c, H, (s * 1.03, 1.26, 1.775), (s * 1.03, 2.38, 1.775), .060, mat="canvas2")
    bw = Bits()
    for y in (1.24, 1.82, 2.39): bw.tube([(-1.045, y, 1.18), (-1.045, y, 1.78), (-1.00, y, 1.84), (-.90, y, 1.865), (.90, y, 1.865), (1.00, y, 1.84), (1.045, y, 1.78), (1.045, y, 1.18)], .024, 10)
    for x in (-.92, 0, .92): bw.tube([(x, 1.24, 1.866), (x, 2.39, 1.866)], .018, 8)
    bw.done(H("bows"), c, "vpd"); sag = lambda t: -.020 * (math.sin(math.pi * ((t * 2) % 1)) ** 2); rings = []
    for i in range(17):
        t = i / 16; y = 1.18 + 1.25 * t; k = sag(t); rings.append([(-1.075, y, 1.74), (-1.075, y, 1.80), (-1.01, y, 1.875), (-.90, y, 1.895), (-.45, y, 1.897 + k), (0, y, 1.897 + k * .8), (.45, y, 1.897 + k), (.90, y, 1.895), (1.01, y, 1.875), (1.075, y, 1.80), (1.075, y, 1.74), (1.062, y, 1.74), (1.062, y, 1.795), (1.0, y, 1.862), (.90, y, 1.882), (0, y, 1.884 + k * .8), (-.90, y, 1.882), (-1.0, y, 1.862), (-1.062, y, 1.795), (-1.062, y, 1.74)])
    loft_rings(H("canvas"), c, rings, mat="canvas2", bev=0.0); roll(c, H, (-.94, 2.42, 1.80), (.94, 2.42, 1.80), .055, mat="canvas2"); b = Bits()
    for x in (-.6, 0, .6): b.box((.035, .010, .20), (x, 2.482, 1.74))
    for s in (-1, 1):
        for y in (1.42, 1.82, 2.22): b.bar((s * 1.08, y, 1.72), (s * 1.066, y, 1.46), .006, .022)
    b.done(H("straps"), c, "strap")
    # the back: gate, spare wheel, cans, lamps, hook, steps
    box(H("panel"), c, (1.92, .055, .50), (0, 2.425, .935), mat="vp", bev=.012); b = Bits()
    for x in (-.94, 0, .94): b.box((.05, .02, .46), (x, 2.46, .935))
    for z in (.72, 1.155): b.box((1.90, .02, .045), (0, 2.46, z))
    b.done(H("gateribs"), c, "vp", .004); b = Bits(); [b.cyl((s * .80 - .07, 2.46, .70), (s * .80 + .07, 2.46, .70), .020, 8) for s in (-1, 1)]; [b.tube([(s * .985, 2.45, 1.13), (s * 1.02, 2.40, 1.30)], .009, 6) for s in (-1, 1)]; b.done(H("gatehinge"), c, "gunsteel")
    b = Bits(); b.box((.10, .10, .34), (.55, 2.49, 1.12)); b.cyl((.55, 2.50, 1.24), (.55, 2.66, 1.24), .035, 12); b.box((.36, .03, .06), (.55, 2.50, 1.24)); b.done(H("sparearm"), c, "vpd", .006)
    b = Bits(); b.box((.62, .36, .025), (-.62, 2.62, .80)); [b.box((.025, .025, .44), (x, y, 1.02)) for x in (-.93, -.62, -.31) for y in (2.46, 2.79)]; [b.box((.62, .02, .03), (-.62, y, z)) for (y, z) in ((2.79, .93), (2.79, 1.20), (2.46, 1.20))]; b.done(H("canrack"), c, "vpd", .004)
    jerry(c, H, (-.775, 2.62, 1.035)); jerry(c, H, (-.465, 2.62, 1.035)); b = Bits(); [b.box((.18, .345, .022), (x, 2.62, 1.13)) for x in (-.775, -.465)]; b.done(H("canstrap"), c, "strap")
    for s in (-1, 1):
        box(H("tailbox"), c, (.13, .07, .30), (s * 1.005, 2.45, 1.0), mat="vpd", bev=.010); lamp(c, H, (s * 1.005, 2.49, 1.075), .042, (0, 1, 0), "lensr"); lamp(c, H, (s * 1.005, 2.49, .975), .036, (0, 1, 0), "lens"); box(H("reflect"), c, (.07, .012, .05), (s * 1.005, 2.488, .885), mat="lensr", bev=0.0)
        o = prism(H("eyer"), c, rpoly([(2.44, .56, 0), (2.62, .60, .05), (2.62, .74, .05), (2.44, .76, 0)], 4), .05, x=s * .70, mat="vpd", bev=.008); cut(o, cylx("tE", c, .030, .2, 2.555, .665, x=s * .70, segs=16, bev=0.0))
    prism(H("bumper"), c, rpoly([(2.42, .50, 0), (2.56, .52, .02), (2.56, .66, .02), (2.42, .68, 0)], 4), 1.96, mat="vp", bev=.010); b = Bits(); b.box((.14, .10, .14), (0, 2.59, .59)); b.tube([(0, 2.62, .64), (0, 2.72, .66), (0, 2.75, .60), (0, 2.70, .545), (0, 2.64, .545)], .022, 8); b.done(H("pintle"), c, "gunsteel", .006)
    box(H("bstep"), c, (.42, .16, .028), (0, 2.63, .47), mat="deck", bev=.006)
    # side kit. left: a net roll, a box of ammunition boxes. right: spade, axe, exhaust
    roll(c, H, (1.145, 1.34, 1.315), (1.145, 2.30, 1.315), .085, mat="tarp"); b = Bits(); [b.box((.10, .035, .24), (1.115, y, 1.29)) for y in (1.45, 2.18)]; b.done(H("netstrap"), c, "strap")
    b = Bits(); b.cyl((-1.095, 1.30, 1.36), (-1.095, 2.08, 1.36), .017, 10); b.done(H("toolrod"), c, "wood_log"); b = Bits(); b.box((.022, .26, .20), (-1.095, 2.20, 1.36)); b.box((.03, .04, .09), (-1.095, 1.29, 1.36)); [b.box((.04, .05, .06), (-1.080, y, 1.36)) for y in (1.48, 1.95)]; b.done(H("toolhead"), c, "gunsteel", .004)
    b = Bits(); b.cyl((-1.095, 1.42, 1.25), (-1.095, 2.24, 1.25), .015, 10); b.done(H("toolrod"), c, "wood_log"); b = Bits(); b.box((.03, .13, .09), (-1.095, 1.36, 1.235)); [b.box((.04, .05, .05), (-1.080, y, 1.25)) for y in (1.60, 2.10)]; b.done(H("toolhead"), c, "gunsteel", .004)
    lathe(H("cap"), c, [(0, 0), (0, .075), (.02, .075), (.028, .055), (.028, 0)], 24, x=0, z=0, axis="X", mat="vpd", bev=.003).location = (1.07, 1.29, .98)
    # mirrors on double arms, whips, the thick jammer pole
    for s in (-1, 1):
        b = Bits(); b.tube([(s * 1.05, -.76, 1.36), (s * 1.22, -.84, 1.34), (s * 1.30, -.88, 1.36), (s * 1.30, -.88, 1.72), (s * 1.22, -.84, 1.76), (s * 1.05, -.70, 1.78)], .012, 8); b.done(H("mirrorarm"), c, "gunsteel"); o = box(H("mirror"), c, (.17, .05, .30), (s * 1.285, -.885, 1.55), mat="vpd", bev=.014, rot=(0, 0, R(s * -8))); box(H("mirrorface"), c, (.145, .010, .27), (s * 1.281, -.858, 1.55), mat="lens", bev=0.0, rot=(0, 0, R(s * -8)))
    whip(c, H, (.97, 2.36, 1.50), 1.9); whip(c, H, (-.97, 2.36, 1.50), 1.9); b = Bits(); b.box((.10, .10, .12), (.99, 1.21, 1.93)); b.cyl((.99, 1.21, 1.96), (.99, 1.21, 2.06), .035, 14); b.done(H("jambase"), c, "vpd", .006); lathe(H("jammer"), c, [(2.06, 0), (2.06, .028), (2.10, .034), (2.62, .034), (2.66, .026), (2.67, 0)], 20, x=.99, z=1.21, axis="Z", mat="canvas2", bev=0.0)
    # ------------------------------------------------------------ underneath
    for wy in (-WY, WY):
        lathe(H("diff"), c, [(wy + a, r_) for (a, r_) in ((-.22, 0), (-.22, .10), (-.10, .17), (.10, .17), (.18, .10), (.18, 0))], 24, x=0, z=WR + .02, axis="Y", mat="vpd", bev=0.0); b = Bits(); sp = Bits()
        for s in (-1, 1):
            b.cyl((s * .15, wy, WR + .02), (s * .72, wy, WR), .034, 12)
            for dy in (-.17, .17): b.bar((s * .30, wy + dy, .40), (s * .72, wy + dy * .3, .34), .06, .045); b.bar((s * .34, wy + dy, .66), (s * .70, wy + dy * .3, .62), .05, .040)
            b.box((.07, .16, .34), (s * .715, wy, .48)); b.cyl((s * .60, wy + .10, .38), (s * .52, wy + .10, .92), .032, 12); pts = [(s * (.595 - .075 * t) + .062 * math.cos(t * 7 * 2 * math.pi), wy + .10 + .062 * math.sin(t * 7 * 2 * math.pi), .44 + .44 * t) for t in np.linspace(0, 1, 71)]; sp.tube(pts, .011, 6)
        b.done(H("arms"), c, "vpd", .004); sp.done(H("spring"), c, "gunsteel")
    b = Bits(); b.cyl((0, -1.45, .50), (0, WY, .50), .035, 12); b.box((.36, .46, .26), (0, -.30, .50)); b.done(H("shaft"), c, "vpd", .008); b = Bits(); b.tube([(-.40, -.86, .46), (-.60, -.6, .43), (-.62, .20, .43)], .032, 10); b.tube([(-.62, .95, .43), (-.66, 1.10, .43), (-.95, 1.16, .44), (-1.12, 1.17, .44)], .032, 10); b.done(H("pipe"), c, "hot_metal"); lathe(H("muffler"), c, [(.18, 0), (.18, .09), (.22, .105), (.92, .105), (.96, .09), (.96, 0)], 24, x=-.62, z=.43, axis="Y", mat="hot_metal", bev=0.0)
    box(H("tank"), c, (.52, .80, .24), (.58, .58, .42), mat="vpd", bev=.03); box(H("skid"), c, (.96, 1.30, .022), (0, -1.68, .325), mat="vpd", bev=.006)
    # ------------------------------------------------------------ doors: flat armour, small thick glass, big hinges
    for (part, s, ya, yb) in (("DoorFL", 1, -.70, .18), ("DoorFR", -1, -.70, .18), ("DoorRL", 1, .26, 1.10), ("DoorRR", -1, .26, 1.10)):
        D = lambda w, part=part: nm(part, "Hull", w); xo = s * 1.075; yc = (ya + yb) / 2; L = yb - ya - .02; a, b_ = ya + .01, yb - .01; ch = .10 if part[4] == "F" else 0
        pl = prism(D("doorplate"), c, [(a, .645), (b_, .645), (b_, 1.795), (a + ch, 1.795), (a, 1.60)], .075, x=xo, mat="vp", bev=.010); wy0, wy1 = (a + .19, b_ - .13); cut(pl, box("tDW", c, (.4, wy1 - wy0, .34), (xo, (wy0 + wy1) / 2, 1.53), mat="vpd", bev=0.0)); glassp(c, part, "win", (.050, wy1 - wy0 + .02, .36), (xo - s * .006, (wy0 + wy1) / 2, 1.53))
        b = Bits(); xf = xo + s * .046
        for z in (1.335, 1.725): b.box((.022, wy1 - wy0 + .12, .055), (xf, (wy0 + wy1) / 2, z))
        for y in (wy0 - .0325, wy1 + .0325): b.box((.020, .055, .334), (xf, y, 1.53))
        b.done(D("winframe"), c, "vp", .005); bolts_at(c, D, [(xf + s * .011, y, z) for z in (1.335, 1.725) for y in np.linspace(wy0 - .02, wy1 + .02, 5)] + [(xf + s * .011, y, 1.53) for y in (wy0 - .03, wy1 + .03)], (s, 0, 0), r=.010)
        xpress(c, D, xo + s * .036, s, a + .09, b_ - .09, .72, 1.20); b = Bits()
        for z in (.76, 1.16, 1.60 if part[4] == "R" else 1.52): b.box((.030, .13, .05), (xo + s * .044, a + .065, z)); b.cyl((xo + s * .050, a - .005, z - .045), (xo + s * .050, a - .005, z + .045), .018, 10)
        b.done(D("hinge"), c, "vpd", .004); b = Bits(); b.box((.012, .15, .07), (xo + s * .042, b_ - .12, 1.265)); b.tube([(xo + s * .045, b_ - .18, 1.265), (xo + s * .075, b_ - .17, 1.265), (xo + s * .075, b_ - .07, 1.265), (xo + s * .045, b_ - .06, 1.265)], .010, 8); b.tube([(xo + s * .04, yc - .05, .690), (xo + s * .075, yc - .05, .682), (xo + s * .075, yc + .05, .682), (xo + s * .04, yc + .05, .690)], .012, 8); b.done(D("handle"), c, "gunsteel")
        I = lambda w, part=part: nm(part, "Cabin", w); box(I("panel"), c, (.022, L - .06, .60), (xo - s * .050, yc, .97), mat="interior", bev=.008); b = Bits(); b.box((.02, L * .5, .20), (xo - s * .070, yc + .05, .83)); b.tube([(xo - s * .06, b_ - .30, 1.20), (xo - s * .11, b_ - .30, 1.20), (xo - s * .11, b_ - .10, 1.20), (xo - s * .06, b_ - .10, 1.20)], .012, 8); b.box((.03, .22, .035), (xo - s * .07, b_ - .20, 1.06)); b.done(I("inner"), c, "polymer", .004)
        b = Bits(); [b.box((.016, wy1 - wy0 + .08, .03), (xo - s * .045, (wy0 + wy1) / 2, z)) for z in (1.35, 1.71)]; b.done(I("inframe"), c, "interior", .003)
    # ------------------------------------------------------------ inside
    box(C("floor"), c, (1.94, 3.18, .03), (0, .80, .690), mat="deck", bev=0.0); prism(C("tunnel"), c, rpoly([(-.76, .70, 0), (1.12, .70, 0), (1.12, 1.02, .03), (-.76, 1.10, .03)], 4), .44, mat="interior", bev=.018); box(C("dash"), c, (1.98, .26, .22), (0, -.64, 1.17), mat="interior", bev=.020); box(C("dashtop"), c, (1.98, .34, .045), (0, -.65, 1.295), mat="polymer", bev=.014)
    b = Bits(); dl = Bits()
    for (x, z, r_) in ((-.66, 1.20, .046), (-.55, 1.20, .046), (-.44, 1.215, .030), (-.36, 1.215, .030), (-.44, 1.145, .030), (-.36, 1.145, .030)): b.cyl((x, -.515, z), (x, -.500, z), r_, 20); dl.cyl((x, -.502, z), (x, -.498, z), r_ * .82, 20); dl.bar((x, -.497, z), (x + r_ * .5, -.497, z + r_ * .4), .003, .004)
    b.done(C("gauges"), c, "polymer"); dl.done(C("dials"), c, "screenoff"); b = Bits(); [b.cyl((-.28 + i * .05, -.512, 1.12), (-.28 + i * .05, -.492, 1.12), .009, 8) for i in range(6)]; [b.box((.012, .03, .03), (.62 + i * .045, -.50, 1.20)) for i in range(4)]; b.done(C("switches"), c, "steel")
    box(C("tablet"), c, (.34, .05, .24), (.10, -.44, 1.36), mat="polymer", bev=.014, rot=(R(-14), 0, 0)); box(C("tabletface"), c, (.27, .006, .17), (.10, -.416, 1.366), mat="screenoff", bev=0.0, rot=(R(-14), 0, 0)); b = Bits(); b.cyl((.10, -.47, 1.10), (.10, -.46, 1.34), .018, 10); b.done(C("tabletarm"), c, "gunsteel")
    sw = Vector((-.48, -.40, 1.27)); M_ = Matrix.Translation(sw) @ Matrix.Rotation(R(-62), 4, 'X'); o = revolve(C("steer"), c, [(-.014, .175), (0, .167), (.014, .175), (.014, .195), (0, .203), (-.014, .195)], 40, x=0, z=0, axis="Z", mat="rubber", bev=0.0); o.matrix_basis = M_ @ o.matrix_basis; b = Bits(); [b.bar((0, 0, -.01), (.18 * math.cos(R(a)), .18 * math.sin(R(a)), 0), .030, .012) for a in (90, 210, 330)]; b.cyl((0, 0, -.03), (0, 0, .018), .045, 18); o = b.done(C("spokes"), c, "polymer"); o.matrix_basis = M_
    b = Bits(); b.cyl(sw + Vector((0, -.02, -.01)), (-.48, -.66, 1.03), .028, 12); b.cyl((-.12, -.12, 1.05), (-.13, -.16, 1.27), .010, 8); b.cyl((-.13, -.16, 1.25), (-.13, -.165, 1.30), .022, 12); b.cyl((.06, .02, 1.04), (.06, -.02, 1.20), .010, 8); b.box((.03, .03, .07), (.06, -.02, 1.22)); [b.box((.07, .02, .10), (x, -.70, .82), (R(25), 0, 0)) for x in (-.62, -.44)]; b.done(C("levers"), c, "polymer")
    box(C("radio"), c, (.40, .30, .26), (0, .84, 1.17), mat="olive", bev=.012); box(C("radio2"), c, (.36, .28, .14), (0, .84, 1.38), mat="olive", bev=.010); b = Bits(); [b.cyl((-.15 + i * .06, .69, 1.23), (-.15 + i * .06, .672, 1.23), .014, 10) for i in range(6)]; [b.tube([(x, .69, 1.04), (x, .66, 1.12), (x, .66, 1.26), (x, .69, 1.30)], .008, 6) for x in (-.18, .18)]; b.done(C("radiobits"), c, "gunsteel"); b = Bits(); b.tube([(.12, .68, 1.36), (.20, .60, 1.20), (.24, .50, 1.30), (.26, .35, 1.12)], .008, 6); b.box((.05, .05, .16), (.26, .33, 1.16)); b.done(C("handset"), c, "hose")
    for (x, y) in ((-.48, -.10), (.48, -.10), (-.48, .70), (.48, .70)):
        bag(c, C, (x, y - .01, .93), (.52, .52, .15), 0, mat="seat2", straps=0); pre = set(c.objects); bag(c, C, (0, 0, 0), (.50, .66, .13), 0, mat="seat2", straps=0)
        for o in set(c.objects) - pre: o.matrix_basis = Matrix.Translation((x, y + .29, 1.25)) @ Matrix.Rotation(R(78), 4, 'X') @ o.matrix_basis
        b = Bits(); [b.box((.04, .46, .04), (x + dx, y, z)) for dx in (-.20, .20) for z in (.72, .84)]; [b.box((.04, .04, .16), (x + dx, y + dy, .78)) for dx in (-.20, .20) for dy in (-.20, .20)]; [b.tube([(x + dx, y + .22, .84), (x + dx, y + .30, 1.05), (x + dx, y + .37, 1.52)], .014, 8) for dx in (-.20, .20)]; b.done(C("seatframe"), c, "gunsteel"); b = Bits(); [b.bar((x + dx, y + .255, 1.50), (x + dx * .7, y + .17, 1.04), .045, .006) for dx in (-.12, .12)]; b.box((.36, .035, .008), (x, y + .02, 1.012)); b.done(C("belts"), c, "strap")
    for s in (-1, 1):
        bag(c, C, (s * .78, 1.82, .94), (.36, 1.16, .11), 0, mat="seat2", straps=0); box(C("benchback"), c, (.045, 1.10, .30), (s * .985, 1.82, 1.24), mat="seat2", bev=.018); b = Bits(); [b.box((.30, .035, .20), (s * .80, y, .80)) for y in (1.32, 1.82, 2.32)]; b.box((.035, 1.12, .035), (s * .62, 1.82, .885)); b.done(C("benchleg"), c, "interior")
        b = Bits(); b.tube([(s * .93, -.50, 1.76), (s * .90, -.48, 1.72), (s * .90, .0, 1.74), (s * .93, .02, 1.78)], .012, 8); b.done(C("grab"), c, "gunsteel")
    can50(c, C, (0, 1.36, .81)); can50(c, C, (0, 1.70, .81)); can50(c, C, (.20, 1.36, .81), 4); box(C("firstaid"), c, (.26, .09, .20), (-.28, 1.12, 1.55), mat="olive", bev=.012)
    box(C("gplate"), c, (.44, .40, .04), (0, .50, 1.13), mat="deck", bev=.008); b = Bits(); b.box((.30, .30, .10), (0, .50, 1.07)); b.done(C("gbase"), c, "interior", .01); b = Bits(); [b.tube([(s * .36, .50, 1.88), (s * .30, .52, 1.55), (s * .16, .56, 1.42)], .010, 6) for s in (-1, 1)]; b.box((.32, .10, .02), (0, .56, 1.41)); b.done(C("sling"), c, "strap")
    box(C("exting"), c, (.02, .10, .20), (.23, -.42, .92), mat="gunsteel", bev=0.0); lathe(C("bottle"), c, [(.80, 0), (.80, .045), (1.02, .045), (1.06, .02), (1.09, .02), (1.09, 0)], 18, x=.275, z=-.42, axis="Z", mat="redpaint", bev=.002)
    # ------------------------------------------------------------ the turret: a ring of plates and glass round the gunner
    revolve(T("carriage"), c, [(RTOP - .003, .495), (RTOP - .003, .640), (RTOP + .045, .640), (RTOP + .060, .620), (RTOP + .060, .495)], 64, x=0, z=RCY, axis="Z", mat="vpd", bev=.003); bolts_at(c, T, [(.60 * math.cos(2 * math.pi * (k + .5) / 16), RCY + .60 * math.sin(2 * math.pi * (k + .5) / 16), RTOP + .052) for k in range(16)], (0, 0, 1), r=.012)
    z0, z1 = RTOP + .055, RTOP + .60; oct_ = lambda r_, a: Vector((r_ * math.sin(R(a)), RCY - r_ * math.cos(R(a)), 0))
    def gplate(a0, a1, r0, r1, zt, win=None, zb=None):
        """an armour plate between two angles (0 = forward), leaning in to the top"""
        zb = z0 if zb is None else zb; p, q = oct_(r0, a0), oct_(r0, a1); p2, q2 = oct_(r1, a0), oct_(r1, a1); ax = (q - p).normalized(); up = ((p2 + q2) / 2 - (p + q) / 2 + Vector((0, 0, zt - zb))).normalized(); n_ = ax.cross(up).normalized(); m_ = (p + q) / 2; n_ = n_ if n_.dot(m_ - Vector((0, RCY, 0))) > 0 else -n_
        th = .028; bm = bmesh.new(); vs = [bm.verts.new(v + n_ * k) for k in (0, th) for v in (p + Vector((0, 0, zb)), q + Vector((0, 0, zb)), q2 + Vector((0, 0, zt)), p2 + Vector((0, 0, zt)))]; [bm.faces.new([vs[i] for i in f]) for f in ((0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0))]; bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); o = HQ["_new"](T("gshield"), c, bm, "vp", .006)
        M_ = Matrix((( ax.x, n_.x, up.x, m_.x), (ax.y, n_.y, up.y, m_.y), (ax.z, n_.z, up.z, 0), (0, 0, 0, 1))); L_ = (zt - zb) / up.z; base = m_ + Vector((0, 0, zb))
        if win:
            (w_, h_, f_) = win; cc = base + up * (L_ * f_); t_ = box("tGW", c, (w_, .3, h_), (0, 0, 0), bev=0.0); RM = Matrix(((ax.x, n_.x, up.x, 0), (ax.y, n_.y, up.y, 0), (ax.z, n_.z, up.z, 0), (0, 0, 0, 1))); t_.matrix_basis = Matrix.Translation(cc) @ RM; bpy.context.view_layer.update(); cut(o, t_)
            g = glassp(c, "TurretYaw", "gwin", (w_ + .02, .045, h_ + .02), (0, 0, 0)); g.matrix_basis = Matrix.Translation(cc + n_ * .012) @ RM; b = Bits(); [b.box((w_ + .09, .020, .034), (0, .036, sz * (h_ / 2 + .017))) for sz in (-1, 1)]; [b.box((.034, .018, h_ - .001), (sx * (w_ / 2 + .017), .036, 0)) for sx in (-1, 1)]; [b.cyl((sx * w_ * k, .044, sz * (h_ / 2 + .017)), (sx * w_ * k, .056, sz * (h_ / 2 + .017)), .009, 6) for sx in (-1, 1) for sz in (-1, 1) for k in (.15, .48)]; f2 = b.done(T("gframe"), c, "vpd", .003); f2.matrix_basis = Matrix.Translation(cc) @ RM
        b = Bits(); [b.box((.05, .05, .012), (sx * (q - p).length * .38, -.02, .03)) for sx in (-1, 1)]; f2 = b.done(T("gfoot"), c, "vpd"); f2.matrix_basis = Matrix.Translation(base) @ Matrix(((ax.x, n_.x, up.x, 0), (ax.y, n_.y, up.y, 0), (ax.z, n_.z, up.z, 0), (0, 0, 0, 1)))
        return base, ax, up, n_, L_
    r0, r1 = .690, .655
    for s in (-1, 1):
        gplate(s * 12, s * 47, r0 + .05, r1 + .02, z1 + .06, (.22, .20, .66)); gplate(s * 47, s * 93, r0 + .02, r1, z1 + .02, (.30, .22, .62)); gplate(s * 93, s * 138, r0, r1, z1 - .04, (.26, .20, .60)); b = Bits()
        for a in (12, 47, 93, 138): u = oct_(r0 + .045, s * a); v = oct_(r1 + .035, s * a); b.cyl(u + Vector((0, 0, z0)), v + Vector((0, 0, z1 - (.04 if a > 120 else 0))), .020, 8)
        b.done(T("gpost"), c, "vpd"); b = Bits(); p = oct_(.50, s * 100); b.tube([p + Vector((0, 0, z0 - .02)), p + Vector((0, 0, z0 + .09)), oct_(.50, s * 75) + Vector((0, 0, z0 + .09)), oct_(.50, s * 75) + Vector((0, 0, z0 - .02))], .015, 8); b.done(T("ghandle"), c, "rubber")
    b = Bits(); b.box((.46, .030, .14), (0, RCY - .752, z0 + .065)); b.done(T("gfront"), c, "vp", .006); b = Bits(); b.tube([oct_(r1 + .02, -12) + Vector((0, 0, z1 + .06)), oct_(r1 + .02, 12) + Vector((0, 0, z1 + .06))], .018, 8); b.done(T("gtop"), c, "vpd")
    box(T("mountplate"), c, (.26, .26, .028), (0, -.03, RTOP + .070), mat="vpd", bev=.006); b = Bits(); b.cyl((0, -.10, RTOP + .08), (0, -.12, 2.12), .042, 18); b.box((.22, .20, .022), (0, -.14, 2.14)); [b.box((.014, .17, .12), (s * .094, -.15, 2.19)) for s in (-1, 1)]; [b.cyl((s * .085, TRUN[1], TRUN[2]), (s * .116, TRUN[1], TRUN[2]), .024, 14) for s in (-1, 1)]; b.cyl((0, -.02, 2.135), (0, .06, 2.17), .014, 10); b.done(T("post"), c, "gunsteel", .003)
    can50(c, T, (.36, RCY - .10, z0 + .11), 90)
    old_gun(c); proto_wheel(c)

def run_hmv2(bake, size, do_prev=True, S=S_DEFAULT):
    c = coll("TLN_HMV2"); clear_coll(c); build_hmv_new(c); clean_tools(c)
    piv = {"Hood": {"pos": (0, -.82, 1.30), "axis": (1, 0, 0), "kind": "hood", "angle": 0}, "TurretYaw": {"pos": (0, RCY, RTOP), "axis": (0, 0, 1), "kind": "yaw"}, "TurretGun": {"pos": TRUN, "axis": (1, 0, 0), "kind": "pitch"}}
    sp = {"WheelFL": (WX, -WY, WR), "WheelFR": (-WX, -WY, WR), "WheelRL": (WX, WY, WR), "WheelRR": (-WX, WY, WR)}
    for k, p in sp.items(): piv[k] = {"pos": p, "axis": (1, 0, 0), "kind": "wheel", "radius": WR}
    for (part, s, ya) in (("DoorFL", 1, -.70), ("DoorFR", -1, -.70), ("DoorRL", 1, .26), ("DoorRR", -1, .26)): piv[part] = {"pos": (s * 1.115, ya + .005, 1.20), "axis": (0, 0, 1), "kind": "hinge", "angle": 70 * s}
    anc = {"Muzzle": {"pos": (0, MUZ_Y, GZ)}, "GripL": {"pos": (.075, .27, GZ - .03)}, "GripR": {"pos": (-.075, .27, GZ - .03)}, "Eye": {"pos": (0, .62, 2.72)}, "HeadL": {"pos": (.845, -2.40, .945)}, "HeadR": {"pos": (-.845, -2.40, .945)}, "TailL": {"pos": (1.005, 2.50, 1.075), "look": (0, 1, 0)}, "TailR": {"pos": (-1.005, 2.50, 1.075), "look": (0, 1, 0)}}
    info, out = finish_afv(c, "TLN_HMV2", piv, spread_wheels(sp, Matrix.Translation((.55, 2.70, 1.24)) @ Matrix.Rotation(math.pi / 2, 4, 'Z')), anc, size, bake, S)
    return info, (shots_w(c, "TLN_HMV2") if do_prev else [])


# ================================================================================================ TIGR (Iron Pact)
TW, TX, TY, TZ = .49, .91, 1.62, 0.0      # wheel radius, half the track, half the wheelbase
TGZ = 2.46; TTR = (0.0, -.16, 2.41); TMZ = -1.62; TTOP = 2.135
def crew_seat(c, C, x, y, z=.92):
    bag(c, C, (x, y - .01, z), (.50, .52, .14), 0, mat="seat2", straps=0); pre = set(c.objects); bag(c, C, (0, 0, 0), (.48, .72, .12), 0, mat="seat2", straps=0)
    for o in set(c.objects) - pre: o.matrix_basis = Matrix.Translation((x, y + .29, z + .36)) @ Matrix.Rotation(R(80), 4, 'X') @ o.matrix_basis
    b = Bits(); b.box((.36, .40, .16), (x, y, z - .15)); [b.tube([(x + dx, y + .22, z - .08), (x + dx, y + .30, z + .13), (x + dx, y + .37, z + .64)], .014, 8) for dx in (-.19, .19)]; b.done(C("seatframe"), c, "gunsteel", .006); b = Bits(); [b.bar((x + dx, y + .245, z + .62), (x + dx * .7, y + .17, z + .12), .045, .006) for dx in (-.12, .12)]; b.box((.34, .035, .008), (x, y + .02, z + .078)); b.done(C("belts"), c, "strap")

def build_tigr(c):
    H = lambda w: nm("Body", "Hull", w); C = lambda w: nm("Body", "Cabin", w); T = lambda w: nm("TurretYaw", "Turret", w); G = lambda w: nm("TurretGun", "Turret", w); Bk = lambda w: nm("DoorBack", "Hull", w)
    ZB, ZT = 1.34, 2.08; WB, WT = 1.10, .93                                    # belt line and roof: height and half width
    sx = lambda z: WB if z <= ZB else WB + (WT - WB) * (z - ZB) / (ZT - ZB)     # half width of the body at a height
    lean = math.atan2(WB - WT, ZT - ZB)
    # ------------------------------------------------------------ the armoured box
    box_ = prism_y(H("tub"), c, [(-1.02, .58), (1.02, .58), (WB, .70), (WB, ZB), (WT, ZT), (-WT, ZT), (-WB, ZB), (-WB, .70)], -1.20, 2.44, mat="vp", bev=.014)
    cut(box_, prism("tWs", c, [(-1.6, 1.42), (-1.215, 1.42), (-.80, 2.10), (-.80, 2.6), (-1.6, 2.6)], 3.0, bev=0.0))
    cut(box_, prism_y("tIn", c, [(-.98, .72), (.98, .72), (WB - .10, .80), (WB - .10, ZB), (WT - .09, ZT - .08), (-WT + .09, ZT - .08), (-WB + .10, ZB), (-WB + .10, .80)], -.74, 2.60, mat="interior", bev=0.0))
    cut(box_, prism("tIn2", c, [(-1.10, .72), (-.70, .72), (-.70, 1.98), (-.84, 1.94), (-1.10, 1.48)], 1.84, mat="interior", bev=0.0))
    cut(box_, cyl_between("tR", c, (0, RCY, 1.8), (0, RCY, 2.4), .47, 48))
    for s in (-1, 1):
        cut(box_, prism("tArch", c, front_arch(TY, .68, 1.10, .47, .3, .84), .50, x=s * .98, mat="dark", bev=0.0)); cut(box_, prism("tArchF", c, front_arch(-TY, .68, 1.10, .47, .3, .84), .50, x=s * .98, mat="dark", bev=0.0))
        for (a, b) in ((-.74, .16), (.24, .92)): cut(box_, box("tDO", c, (.5, b - a, 1.12), (s * 1.06, (a + b) / 2, 1.36), mat="vpd", bev=0.0))
        prism(H("arch"), c, [(TY - .71, .68), (TY - .71, .85), (TY - .485, 1.13), (TY + .485, 1.13), (TY + .71, .85), (TY + .71, .60), (TY + .675, .60), (TY + .675, .84), (TY + .47, 1.095), (TY - .47, 1.095), (TY - .675, .84), (TY - .675, .68)], .12, x=s * 1.10, mat="pad", bev=.006)
        prism(H("flap"), c, [(TY + .72, .66), (TY + .74, .66), (TY + .76, .28), (TY + .74, .28)], .32, x=s * .94, mat="pad", bev=0.0); prism(H("liner"), c, front_arch(TY, .66, 1.085, .46, .60, .83), .03, x=s * .735, mat="dark", bev=0.0)
        # rear side panel: narrow glass, a round shooting port with its lid, bolts, seams
        n_ = Vector((s * math.cos(lean), 0, math.sin(lean))); u_ = Vector((-s * math.sin(lean), 0, math.cos(lean))); q = lambda y, z, h=0: Vector((s * sx(z), y, z)) + n_ * h; RM = Matrix(((0, n_.x, u_.x, 0), (1, 0, 0, 0), (0, n_.z, u_.z, 0), (0, 0, 0, 1)))
        def onside(o, y, z, h=0): o.matrix_basis = Matrix.Translation(q(y, z, h)) @ RM @ o.matrix_basis
        for (y, w_) in ((1.36, .34), (1.98, .34)):
            f = Bits(); [f.box((w_ + .12, .030, .045), (0, .012, sz * .145)) for sz in (-1, 1)]; [f.box((.045, .028, .244), (sx_ * (w_ / 2 + .037), .012, 0)) for sx_ in (-1, 1)]; [f.cyl((sx_ * (w_ / 2 + .037), .026, sz * .145), (sx_ * (w_ / 2 + .037), .040, sz * .145), .011, 6) for sx_ in (-1, 1) for sz in (-1, 1)]; o = f.done(H("winframe"), c, "vp", .005); onside(o, y, 1.72); o = box(H("winglass"), c, (w_ + .03, .012, .25), (0, .004, 0), mat="lens", bev=0.0); onside(o, y, 1.72)
            f = Bits(); f.cyl((0, 0, 0), (0, .022, 0), .060, 20); f.cyl((0, .022, 0), (0, .036, 0), .042, 16); f.box((.016, .012, .11), (.030, .038, .04), (0, R(20), 0)); o = f.done(H("port"), c, "vpd", .003); onside(o, y, 1.47)
        f = Bits(); [f.bar(q(y, ZB + .02, .004), q(y, ZT - .05, .004), .018, .010) for y in (1.06, 1.67)]; f.done(H("seams"), c, "vpd"); bolts_at(c, H, [q(y, ZT - .055, 0) for y in np.linspace(1.10, 2.34, 8)] + [Vector((s * WB, y, 1.27)) for y in np.linspace(1.02, 2.34, 8)], n_, r=.012)
        box(H("belt"), c, (.03, 3.50, .045), (s * (WB + .008), .68, ZB - .005), mat="vpd", bev=.008)
        # step, tool box between the wheels, exhaust on the right
        b = Bits(); b.box((.17, 1.58, .035), (s * 1.10, .09, .585)); [b.box((.14, .012, .010), (s * 1.10, -.62 + i * .074, .607)) for i in range(20)]; [b.box((.12, .04, .16), (s * 1.02, y, .60)) for y in (-.55, .09, .75)]; b.done(H("step"), c, "vpd", .006)
    # ------------------------------------------------------------ the nose: a high narrow bonnet between flat wings
    bon = prism_y(H("hoodtop"), c, [(-.74, .98), (.74, .98), (.70, 1.34), (.60, 1.42), (-.60, 1.42), (-.70, 1.34)], -2.40, -1.16, mat="vp", bev=.016); cut(bon, prism("tB", c, [(-2.8, 1.20), (-2.41, 1.205), (-1.10, 1.425), (-1.10, 1.8), (-2.8, 1.8)], 2.4, bev=0.0)); cut(bon, prism("tB2", c, [(-2.8, .9), (-2.36, .9), (-2.42, 1.24), (-2.8, 1.24)], 2.4, bev=0.0))
    ba = math.atan2(.22, 1.31); bp = lambda x, y, h=0: Vector((x, y - h * math.sin(ba), 1.205 + (y + 2.41) * math.tan(ba) + h)); bn = Vector((0, -math.sin(ba), math.cos(ba)))
    for s in (-1, 1):
        o = prism(H("fender"), c, [(-2.40, .70), (-2.44, .92), (-2.36, 1.10), (-1.14, 1.20), (-1.14, .70), (-TY + .68, .70), (-TY + .68, .84), (-TY + .47, 1.10), (-TY - .47, 1.085), (-TY - .64, .88), (-TY - .66, .70)], .42, x=s * .89, mat="vp", bev=.014)
        prism(H("arch"), c, [(-TY + .71, .68), (-TY + .71, .85), (-TY + .485, 1.13), (-TY - .485, 1.115), (-TY - .67, .89), (-TY - .635, .87), (-TY - .47, 1.080), (-TY + .47, 1.095), (-TY + .675, .84), (-TY + .675, .68)], .12, x=s * 1.10, mat="pad", bev=.006); prism(H("liner"), c, front_arch(-TY, .66, 1.07, .46, .55, .83), .03, x=s * .70, mat="dark", bev=0.0)
        lampx = s * .90; box(H("lamppit"), c, (.30, .05, .20), (lampx, -2.425, .915), mat="vpd", bev=.014); lamp(c, H, (lampx - s * .065, -2.462, .925), .070); lamp(c, H, (lampx + s * .085, -2.458, .925), .045, kind="lens"); b = Bits(); [b.tube([(lampx + dx, -2.44, .83), (lampx + dx, -2.50, .84), (lampx + dx, -2.50, 1.01), (lampx + dx, -2.44, 1.02)], .010, 6) for dx in (-.14, -.02, .14)]; b.tube([(lampx - .15, -2.50, .925), (lampx + .15, -2.50, .925)], .010, 6); b.done(H("lampguard"), c, "vpd")
        box(H("marker"), c, (.14, .06, .05), (s * .92, -2.33, 1.135), mat="vpd", bev=.008); box(H("markerglass"), c, (.11, .012, .032), (s * .92, -2.366, 1.135), mat="lens", bev=0.0)
        b = Bits(); b.box((.10, .05, .03), bp(s * .60, -2.30, .012), (ba, 0, 0)); b.box((.05, .12, .02), bp(s * .66, -1.30, .010), (ba, 0, 0)); b.done(H("latch"), c, "pad", .004)
        # mirrors on a big frame
        b = Bits(); b.tube([(s * .98, -1.02, 1.50), (s * 1.24, -1.14, 1.50), (s * 1.30, -1.16, 1.56), (s * 1.30, -1.16, 1.92), (s * 1.24, -1.12, 1.98), (s * .92, -.86, 1.98)], .013, 8); b.done(H("mirrorarm"), c, "gunsteel"); box(H("mirror"), c, (.19, .055, .32), (s * 1.29, -1.165, 1.74), mat="vpd", bev=.016, rot=(0, 0, R(s * -8))); box(H("mirrorface"), c, (.16, .010, .285), (s * 1.286, -1.135, 1.74), mat="lens", bev=0.0, rot=(0, 0, R(s * -8)))
    # bonnet: two grilles, a centre rib, bolts; the front: bars across, a badge of nobody
    for s in (-1, 1):
        M_ = Matrix.Translation(bp(s * .30, -1.52, .002)) @ Matrix.Rotation(ba, 4, 'X'); pre = set(c.objects); louvres(c, H, -.20, .20, -.17, .17, 0, 7, tilt=40)
        for o in set(c.objects) - pre: o.matrix_basis = M_ @ o.matrix_basis
    b = Bits(); b.bar(bp(0, -2.36, .004), bp(0, -1.18, .004), .06, .014); [b.bar(bp(-.60, y, .003), bp(.60, y, .003), .016, .010) for y in (-1.84,)]; b.done(H("rib"), c, "vp", .004); bolts_at(c, H, [bp(x, y, .002) for x in (-.52, -.26, .26, .52) for y in (-2.28, -1.92)], bn)
    box(H("grilldark"), c, (1.10, .02, .30), (0, -2.378, 1.01), mat="dark", bev=0.0); b = Bits(); [b.box((1.12, .05, .028), (0, -2.402, .885 + i * .062), (R(-30), 0, 0)) for i in range(5)]; [b.box((.035, .06, .32), (x, -2.405, 1.01)) for x in (-.56, -.19, .19, .56)]; b.done(H("gril"), c, "vp", .004)
    prism(H("bumper"), c, rpoly([(-2.66, .52, .03), (-2.44, .46, 0), (-2.44, .80, 0), (-2.62, .80, .03)], 4), 2.16, mat="vp", bev=.014); box(H("bumpinset"), c, (.72, .02, .16), (0, -2.665, .67), mat="dark", bev=0.0); lathe(H("winch"), c, [(-.24, 0), (-.24, .07), (-.21, .07), (-.21, .052), (.21, .052), (.21, .07), (.24, .07), (.24, 0)], 24, x=-2.64, z=.67, axis="X", mat="cable", bev=0.0); b = Bits()
    b.cyl((-.16, -2.70, .60), (.16, -2.70, .60), .016, 8); b.box((.30, .03, .03), (0, -2.69, .735)); b.done(H("fair"), c, "gunsteel"); b = Bits(); [b.tube([(s * .30, -2.63, .80), (s * .30, -2.66, 1.02), (s * .30, -2.58, 1.22), (s * .30, -2.44, 1.26)], .022, 8) for s in (-1, 1)]; [b.tube([(-.30, y, z), (.30, y, z)], .018, 8) for (y, z) in ((-2.66, 1.0), (-2.585, 1.20))]; b.done(H("brush"), c, "vpd")
    for s in (-1, 1): b = Bits(); b.tube([(s * .66, -2.60, .62), (s * .66, -2.74, .62), (s * .66, -2.78, .55), (s * .66, -2.72, .49), (s * .66, -2.66, .51)], .024, 8); b.box((.08, .08, .10), (s * .66, -2.62, .62)); b.done(H("hook"), c, "gunsteel")
    # ------------------------------------------------------------ windshield: two thick flat panes
    a0, a1 = Vector((0, -1.215, 1.42)), Vector((0, -.80, 2.10)); wl = (a1 - a0).length; wt = math.atan2(.415, .68); wq = lambda x, t, h=0: Vector((x, a0.y + (a1.y - a0.y) * t - h * math.cos(wt), a0.z + (a1.z - a0.z) * t + h * math.sin(wt)))
    fr = prism(H("frame2"), c, [(a0.y - .02, a0.z - .02), (a0.y + .06, a0.z - .06), (a1.y + .06, a1.z - .035), (a1.y - .02, a1.z)], 1.84, mat="vp", bev=.010)
    for s in (-1, 1):
        cut(fr, prism("tW", c, [(wq(0, .13).y - .3, wq(0, .13).z), (wq(0, .13).y + .3, wq(0, .13).z), (wq(0, .86).y + .3, wq(0, .86).z), (wq(0, .86).y - .3, wq(0, .86).z)], .78, x=s * .445, bev=0.0)); cut(box_, prism("tW2", c, [(wq(0, .13).y - .3, wq(0, .13).z), (wq(0, .13).y + .5, wq(0, .13).z), (wq(0, .86).y + .3, wq(0, .86).z), (wq(0, .86).y - .3, wq(0, .86).z)], .78, x=s * .445, bev=0.0)); m = wq(s * .445, .495, -.02); glassp(c, "Body", "wind", (.80, .040, wl * .76), m, (-wt, 0, 0))
        b = Bits(); b.bar(wq(s * .05, .03, .045), wq(s * .40, .50, .045), .014, .010); b.bar(wq(s * .20, .20, .030), wq(s * .60, .80, .030), .018, .022); b.cyl(wq(s * .05, .03, 0), wq(s * .05, .03, .06), .024, 10); b.done(H("wiper"), c, "gunsteel")
    bolts_at(c, H, [wq(x, t, .018) for t in (.055, .94) for x in np.linspace(-.84, .84, 9)] + [wq(x, t, .018) for x in (-.875, 0, .875) for t in (.3, .5, .7)], (0, -math.cos(wt), math.sin(wt)), r=.012)
    # ------------------------------------------------------------ roof: ring, hatch lids, smoke tubes, a searchlight, rails
    revolve(H("ring"), c, [(ZT - .02, .47), (ZT - .02, .60), (TTOP - .004, .60), (TTOP - .004, .47)], 64, x=0, z=RCY, axis="Z", mat="vpd", bev=.003); bolts_at(c, H, [(.565 * math.cos(2 * math.pi * k / 20), RCY + .565 * math.sin(2 * math.pi * k / 20), TTOP - .005) for k in range(20)], (0, 0, 1), r=.011)
    box(H("hatchlid"), c, (.60, .52, .04), (.32, 1.62, ZT + .025), mat="vp", bev=.012); box(H("hatchlid"), c, (.60, .52, .04), (-.32, 1.62, ZT + .025), mat="vp", bev=.012); b = Bits(); [b.box((.10, .08, .05), (s * .62, 1.62 + dy, ZT + .04)) for s in (-1, 1) for dy in (-.16, .16)]; [b.tube([(s * .20, 1.56, ZT + .045), (s * .20, 1.56, ZT + .09), (s * .20, 1.70, ZT + .09), (s * .20, 1.70, ZT + .045)], .011, 6) for s in (-1, 1)]; b.done(H("hatchbits"), c, "vpd", .004)
    for s in (-1, 1): smoke_tubes(c, H, (s * .70, -.60, ZT + .09), (s * .42, -1, .55), 3, .115, L=.22, r=.043, spread=9); b = Bits(); b.tube([(s * .82, 1.00, ZT), (s * .82, 1.00, ZT + .08), (s * .82, 2.34, ZT + .08), (s * .82, 2.34, ZT)], .014, 8); b.done(H("rail"), c, "vpd")
    lamp(c, H, (0, -.70, ZT + .13), .085); b = Bits(); b.cyl((0, -.65, ZT), (0, -.65, ZT + .06), .022, 10); b.box((.20, .03, .03), (0, -.65, ZT + .05)); b.done(H("spotpost"), c, "vpd"); bolts_at(c, H, [(s * .84, y, ZT) for s in (-1, 1) for y in np.linspace(-.55, .85, 6)], (0, 0, 1)); whip(c, H, (.78, 2.36, ZT), 1.6); whip(c, H, (-.78, -.66, ZT), 1.2)
    bag(c, H, (.45, 2.16, ZT + .16), (.62, .36, .26), 3); roll(c, H, (-.75, 2.14, ZT + .10), (.05, 2.14, ZT + .10), .095)
    # the breathing pipe up the right corner
    b = Bits(); b.tube([(-1.00, -1.42, 1.18), (-1.06, -1.22, 1.24), (-1.06, -1.02, 1.46), (-.99, -.76, 1.98), (-.985, -.72, 2.16)], .048, 14); b.done(H("snorkel"), c, "vpd"); box(H("snorkelhead"), c, (.13, .16, .13), (-.985, -.735, 2.22), mat="vpd", bev=.022); box(H("snorkelmouth"), c, (.10, .012, .09), (-.985, -.82, 2.22), mat="dark", bev=0.0); b = Bits(); [b.box((.13, .03, .035), p) for p in ((-1.03, -.98, 1.54), (-1.01, -.84, 1.82))]; b.done(H("snorkelclip"), c, "gunsteel")
    # ------------------------------------------------------------ the back: a frame, one wide door with the spare wheel, ladder, lamps
    fr = prism_y(H("backframe"), c, [(-1.0, .70), (1.0, .70), (WB - .015, .80), (WB - .015, ZB), (WT - .015, ZT - .02), (-WT + .015, ZT - .02), (-WB + .015, ZB), (-WB + .015, .80)], 2.38, 2.47, mat="vp", bev=.010); cut(fr, box("tBD", c, (1.10, .3, 1.16), (0, 2.445, 1.36), bev=0.0))
    for s in (-1, 1):
        box(H("tailbox"), c, (.16, .07, .26), (s * .90, 2.485, .98), mat="vpd", bev=.010); lamp(c, H, (s * .90, 2.525, 1.045), .045, (0, 1, 0), "lensr"); lamp(c, H, (s * .90, 2.525, .93), .038, (0, 1, 0), "lens"); b = Bits(); [b.tube([(s * .66, 2.47, z), (s * .66, 2.54, z), (s * .82, 2.54, z), (s * .82, 2.47, z)], .012, 6) for z in (1.30, 1.55, 1.80)]; b.done(H("ladder"), c, "vpd")
    prism(H("bumper"), c, rpoly([(2.44, .50, 0), (2.64, .52, .02), (2.64, .72, .02), (2.44, .74, 0)], 4), 2.10, mat="vp", bev=.012); b = Bits(); b.box((.14, .10, .14), (0, 2.67, .62)); b.tube([(0, 2.70, .67), (0, 2.80, .69), (0, 2.83, .63), (0, 2.78, .575), (0, 2.72, .575)], .022, 8); b.done(H("pintle"), c, "gunsteel", .006); jerry(c, H, (-.80, 2.62, .95)) if False else None
    pl = box(Bk("doorplate"), c, (1.07, .07, 1.13), (0, 2.475, 1.36), mat="vp", bev=.014); cut(pl, box("tBW", c, (.34, .3, .24), (.22, 2.47, 1.72), bev=0.0)); glassp(c, "DoorBack", "win", (.38, .045, .28), (.22, 2.47, 1.72)); b = Bits(); [b.box((.46, .025, .05), (.22, 2.52, z)) for z in (1.575, 1.865)]; [b.box((.05, .023, .238), (x, 2.52, 1.72)) for x in (.025, .415)]; b.done(Bk("winframe"), c, "vp", .004)
    b = Bits(); [b.box((.16, .04, .07), (-.48, 2.52, z)) for z in (.94, 1.36, 1.78)]; [b.cyl((-.545, 2.53, z - .06), (-.545, 2.53, z + .06), .024, 10) for z in (.94, 1.36, 1.78)]; b.box((.12, .035, .05), (.44, 2.525, 1.36)); b.tube([(.40, 2.53, 1.36), (.40, 2.58, 1.36), (.49, 2.58, 1.36), (.49, 2.53, 1.36)], .011, 6); b.done(Bk("hinge"), c, "vpd", .004); box(nm("DoorBack", "Cabin", "panel"), c, (1.0, .02, 1.05), (0, 2.43, 1.36), mat="interior", bev=.008)
    b = Bits(); b.box((.30, .05, .30), (-.08, 2.53, 1.17)); b.cyl((-.08, 2.53, 1.17), (-.08, 2.69, 1.17), .045, 14); b.done(Bk("sparearm"), c, "vpd", .006)
    # ------------------------------------------------------------ doors: the lower half straight, the upper half leans in with the body
    for (part, s, ya, yb) in (("DoorFL", 1, -.74, .16), ("DoorFR", -1, -.74, .16), ("DoorRL", 1, .24, .92), ("DoorRR", -1, .24, .92)):
        D = lambda w, part=part: nm(part, "Hull", w); I = lambda w, part=part: nm(part, "Cabin", w); a, b_ = ya + .01, yb - .01; yc = (a + b_) / 2; L = b_ - a; zlo, zhi = .81, 1.922
        n_ = Vector((s * math.cos(lean), 0, math.sin(lean))); u_ = Vector((-s * math.sin(lean), 0, math.cos(lean))); RM = Matrix(((0, n_.x, u_.x, 0), (1, 0, 0, 0), (0, n_.z, u_.z, 0), (0, 0, 0, 1))); q = lambda y, z, h=0: Vector((s * sx(z), y, z)) + n_ * h
        o = box(D("doorplate"), c, (.075, L, ZB - zlo), (s * (WB - .012), yc, (ZB + zlo) / 2), mat="vp", bev=.010); ul = (zhi - ZB) / math.cos(lean); up = box(D("panel"), c, (L, .075, ul), (0, 0, 0), mat="vp", bev=.010); up.matrix_basis = Matrix.Translation(q(yc, (ZB + zhi) / 2, -.012)) @ RM; bpy.context.view_layer.update()
        ww, wh = L - (.34 if part[4] == "F" else .28), .27; t_ = box("tDW", c, (ww, .4, wh), (0, 0, 0), bev=0.0); t_.matrix_basis = Matrix.Translation(q(yc + (.05 if part[4] == "F" else 0), 1.66)) @ RM; bpy.context.view_layer.update(); cut(up, t_); wc = q(yc + (.05 if part[4] == "F" else 0), 1.66); g = glassp(c, part, "win", (ww + .02, .050, wh + .02), (0, 0, 0)); g.matrix_basis = Matrix.Translation(wc - n_ * .010) @ RM
        f = Bits(); [f.box((ww + .13, .026, .050), (0, .034, sz * (wh / 2 + .025))) for sz in (-1, 1)]; [f.box((.050, .024, wh - .001), (sx_ * (ww / 2 + .025), .034, 0)) for sx_ in (-1, 1)]; [f.cyl((x, .046, sz * (wh / 2 + .025)), (x, .058, sz * (wh / 2 + .025)), .010, 6) for sz in (-1, 1) for x in np.linspace(-ww / 2, ww / 2, 5)]; o = f.done(D("winframe"), c, "vp", .004); o.matrix_basis = Matrix.Translation(wc) @ RM
        f = Bits(); f.cyl((0, .024, 0), (0, .044, 0), .055, 20); f.cyl((0, .044, 0), (0, .058, 0), .038, 16); f.box((.014, .012, .10), (.026, .060, .036), (0, R(20), 0)); o = f.done(D("port"), c, "vpd", .003); o.matrix_basis = Matrix.Translation(q(yc, 1.42)) @ RM
        f = Bits(); xo = s * (WB + .026)
        for z in (.92, 1.24): f.box((.030, .15, .055), (xo, a + .075, z)); f.cyl((xo + s * .008, a - .008, z - .05), (xo + s * .008, a - .008, z + .05), .020, 10)
        f.box((.020, .16, .07), (xo, b_ - .12, 1.20)); f.tube([(xo, b_ - .18, 1.20), (xo + s * .035, b_ - .17, 1.20), (xo + s * .035, b_ - .07, 1.20), (xo, b_ - .06, 1.20)], .011, 8); [f.bar((xo - s * .003, y0_, z0_), (xo - s * .003, y1_, z1_), .012, .030) for (y0_, z0_, y1_, z1_) in ((a + .20, .90, b_ - .10, .90), (a + .20, 1.08, b_ - .10, 1.08))]; f.done(D("hinge"), c, "vpd", .004)
        box(I("panel"), c, (.02, L - .06, .46), (s * (WB - .062), yc, 1.08), mat="interior", bev=.006); f = Bits(); f.box((.03, L * .6, .16), (s * (WB - .082), yc, .98)); f.tube([(s * (WB - .07), b_ - .28, 1.20), (s * (WB - .12), b_ - .28, 1.20), (s * (WB - .12), b_ - .08, 1.20), (s * (WB - .07), b_ - .08, 1.20)], .012, 8); f.done(I("inner"), c, "polymer", .004)
    # ------------------------------------------------------------ underneath
    F = Bits()
    for s in (-1, 1): F.box((.10, 4.80, .16), (s * .45, .02, .52))
    for y in (-2.30, -1.0, .9, 2.25): F.box((.90, .10, .11), (0, y, .52))
    F.done(H("frame"), c, "vpd", .008)
    for wy in (-TY, TY):
        lathe(H("diff"), c, [(wy + a, r_) for (a, r_) in ((-.22, 0), (-.22, .10), (-.10, .17), (.10, .17), (.18, .10), (.18, 0))], 24, x=0, z=TW + .06, axis="Y", mat="vpd", bev=0.0); b = Bits()
        for s in (-1, 1):
            b.cyl((s * .15, wy, TW + .06), (s * .74, wy, TW), .036, 12); b.box((.10, .20, .40), (s * .735, wy, .51)); b.cyl((s * .60, wy + .12, .40), (s * .54, wy + .12, .98), .045, 14); b.cyl((s * .58, wy + .12, .62), (s * .54, wy + .12, .98), .060, 14)
            for dy in (-.18, .18): b.bar((s * .32, wy + dy, .42), (s * .74, wy + dy * .3, .36), .07, .05); b.bar((s * .36, wy + dy, .70), (s * .72, wy + dy * .3, .66), .05, .045)
        b.done(H("arms"), c, "vpd", .004)
    b = Bits(); b.cyl((0, -TY, .54), (0, TY, .54), .036, 12); b.box((.40, .50, .28), (0, -.30, .54)); b.done(H("shaft"), c, "vpd", .008); b = Bits(); b.tube([(-.40, -1.0, .50), (-.62, -.6, .46), (-.64, .15, .46)], .034, 10); b.tube([(-.64, .90, .46), (-.70, 1.02, .46), (-1.0, 1.02, .46), (-1.16, 1.02, .45)], .034, 10); b.done(H("pipe"), c, "hot_metal"); lathe(H("muffler"), c, [(.13, 0), (.13, .10), (.17, .115), (.87, .115), (.91, .10), (.91, 0)], 24, x=-.64, z=.46, axis="Y", mat="hot_metal", bev=0.0); box(H("tank"), c, (.50, .80, .26), (.62, .48, .46), mat="vpd", bev=.03); box(H("skid"), c, (1.0, 1.36, .024), (0, -1.70, .38), mat="vpd", bev=.006)
    # ------------------------------------------------------------ inside
    box(C("floor"), c, (1.94, 3.16, .03), (0, .84, .735), mat="deck", bev=0.0); prism(C("tunnel"), c, rpoly([(-.98, .74, 0), (1.05, .74, 0), (1.05, 1.02, .03), (-.98, 1.10, .03)], 4), .40, mat="interior", bev=.018); box(C("dash"), c, (1.86, .30, .24), (0, -.98, 1.24), mat="interior", bev=.02); box(C("dashtop"), c, (1.86, .36, .045), (0, -.99, 1.38), mat="polymer", bev=.014)
    b = Bits(); dl = Bits()
    for (x, z, r_) in ((.66, 1.27, .048), (.54, 1.27, .048), (.43, 1.285, .030), (.35, 1.285, .030), (.43, 1.215, .030), (.35, 1.215, .030)): b.cyl((x, -.835, z), (x, -.820, z), r_, 20); dl.cyl((x, -.822, z), (x, -.818, z), r_ * .82, 20)
    b.done(C("gauges"), c, "polymer"); dl.done(C("dials"), c, "screenoff"); box(C("radio"), c, (.36, .20, .20), (-.05, -.80, 1.22), mat="olive", bev=.012); sw = Vector((.48, -.72, 1.33)); M_ = Matrix.Translation(sw) @ Matrix.Rotation(R(-58), 4, 'X')
    o = revolve(C("steer"), c, [(-.014, .180), (0, .172), (.014, .180), (.014, .200), (0, .208), (-.014, .200)], 40, x=0, z=0, axis="Z", mat="rubber", bev=0.0); o.matrix_basis = M_ @ o.matrix_basis; b = Bits(); [b.bar((0, 0, -.01), (.185 * math.cos(R(a)), .185 * math.sin(R(a)), 0), .030, .012) for a in (0, 180, 270)]; b.cyl((0, 0, -.03), (0, 0, .018), .05, 18); o = b.done(C("spokes"), c, "polymer"); o.matrix_basis = M_; b = Bits(); b.cyl(sw + Vector((0, -.02, -.01)), (.48, -.98, 1.10), .028, 12); [b.cyl((x, -.30, 1.04), (x, -.36, 1.28), .010, 8) for x in (-.06, .06)]; [b.cyl((x, -.36, 1.26), (x, -.365, 1.31), .022, 12) for x in (-.06, .06)]; b.done(C("levers"), c, "polymer")
    for (x, y) in ((.48, -.24), (-.48, -.24), (.48, .52), (-.48, .52)): crew_seat(c, C, x, y, .98)
    for s in (-1, 1):
        bag(c, C, (s * .74, 1.78, 1.02), (.36, 1.16, .11), 0, mat="seat2", straps=0); box(C("benchback"), c, (.045, 1.10, .34), (s * .935, 1.78, 1.36), mat="seat2", bev=.018, rot=(0, R(-s * 8), 0)); b = Bits(); [b.box((.30, .035, .24), (s * .76, y, .86)) for y in (1.28, 1.78, 2.28)]; b.box((.035, 1.12, .035), (s * .58, 1.78, .96)); b.done(C("benchleg"), c, "interior")
    can50(c, C, (0, 1.40, .85)); can50(c, C, (0, 1.76, .85)); box(C("gplate"), c, (.44, .40, .04), (0, .50, 1.30), mat="deck", bev=.008); b = Bits(); b.box((.28, .28, .28), (0, .50, 1.15)); b.done(C("gbase"), c, "interior", .01)
    # ------------------------------------------------------------ the gun ring: a flat shield in front, two wings, the 12.7
    zr = TTOP; revolve(T("carriage"), c, [(zr - .003, .47), (zr - .003, .625), (zr + .045, .625), (zr + .058, .605), (zr + .058, .47)], 64, x=0, z=RCY, axis="Z", mat="vpd", bev=.003); bolts_at(c, T, [(.585 * math.cos(2 * math.pi * (k + .5) / 16), RCY + .585 * math.sin(2 * math.pi * (k + .5) / 16), zr + .050) for k in range(16)], (0, 0, 1), r=.012)
    sh = prism_y(T("gshield"), c, rpoly([(-.46, zr + .05, .02), (.46, zr + .05, .02), (.46, zr + .50, 0), (.30, zr + .66, .03), (-.30, zr + .66, .03), (-.46, zr + .50, 0)], 4), -.335, -.307, mat="vp", bev=.004); cut(sh, box("tSl", c, (.17, .2, .36), (0, -.32, TGZ + .02), bev=0.0)); cut(sh, box("tSv", c, (.26, .2, .10), (.27, -.32, TGZ + .10), bev=0.0)); glassp(c, "TurretYaw", "gwin", (.28, .040, .12), (.27, -.318, TGZ + .10)); b = Bits(); [b.box((.34, .022, .030), (.27, -.342, TGZ + .10 + dz)) for dz in (-.066, .066)]; [b.box((.030, .020, .100), (.27 + dx, -.342, TGZ + .10)) for dx in (-.146, .146)]; b.done(T("gframe"), c, "vpd", .003)
    for s in (-1, 1):
        w0, w1 = Vector((s * .462, -.318, 0)), Vector((s * .70, .10, 0)); d = (w1 - w0).normalized(); n2 = Vector((d.y, -d.x, 0)); zz = [zr + .05, zr + .50, zr + .42]; bm = bmesh.new(); vs = [bm.verts.new(v + n2 * k) for k in (0, .026) for v in (w0 + Vector((0, 0, zz[0])), w1 + Vector((0, 0, zz[0])), w1 + Vector((0, 0, zz[2])), w0 + Vector((0, 0, zz[1])))]; [bm.faces.new([vs[i] for i in f_]) for f_ in ((0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0))]; bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); HQ["_new"](T("gshield"), c, bm, "vp", .005)
        b = Bits(); [b.cyl(w0 + Vector((0, 0, z)), w0 + Vector((0, 0, z + .08)), .018, 10) for z in (zr + .10, zr + .36)]; b.bar((s * .30, .06, zr + .06), (s * .34, -.30, zr + .30), .035, .025); b.box((.05, .05, .05), (s * .56, -.12, zr + .07)); b.tube([(s * .54, .56, zr + .05), (s * .54, .56, zr + .15), (s * .54, .34, zr + .15), (s * .54, .34, zr + .05)], .015, 8); b.done(T("gbits"), c, "vpd")
        lid = box(T("ringlid"), c, (.44, .90, .035), (s * .86, RCY + .10, zr + .24), mat="vp", bev=.012, rot=(0, R(s * 58), 0)); b = Bits(); [b.bar((s * .58, RCY + dy, zr + .04), (s * .80, RCY + dy, zr + .20), .035, .025) for dy in (-.22, .30)]; b.done(T("lidarm"), c, "vpd")
    b = Bits(); b.box((.26, .26, .028), (0, -.03, zr + .068)); b.cyl((0, -.10, zr + .07), (0, -.13, TTR[2] - .10), .045, 18); b.box((.20, .20, .024), (0, -.15, TTR[2] - .09)); [b.box((.014, .16, .14), (s * .088, -.16, TTR[2] - .02)) for s in (-1, 1)]; [b.cyl((s * .08, TTR[1], TTR[2]), (s * .112, TTR[1], TTR[2]), .024, 14) for s in (-1, 1)]; b.done(T("post"), c, "gunsteel", .003)
    gz = TGZ; prism(G("receiver"), c, rpoly([(-.44, gz - .075, .02), (.14, gz - .085, .015), (.17, gz + .055, .02), (-.44, gz + .060, .015)], 4), .115, mat="gunsteel", bev=.005); prism(G("cover"), c, rpoly([(-.30, gz + .055, 0), (.10, gz + .052, 0), (.08, gz + .095, .015), (-.26, gz + .100, .015)], 4), .125, mat="gunsteel", bev=.005); lathe(G("barrel"), c, [(-.42, 0), (-.42, .040), (-.50, .040), (-.52, .029), (-1.30, .024), (-1.30, 0)], 24, x=0, z=gz, axis="Y", mat="gunsteel", bev=0.0); lathe(G("gastube"), c, [(-.44, 0), (-.44, .018), (-.98, .018), (-1.0, .026), (-1.06, .026), (-1.06, 0)], 14, x=0, z=gz - .052, axis="Y", mat="gunsteel", bev=0.0)
    mb = lathe(G("brake"), c, [(-1.28, 0), (-1.28, .030), (-1.31, .046), (-1.40, .050), (-1.60, .046), (TMZ, .036), (TMZ, 0)], 24, x=0, z=gz, axis="Y", mat="gunsteel", bev=.002); [cut(mb, box("tMb", c, (.14, .030, .036), (0, -1.37 - i * .062, gz), bev=0.0)) for i in range(4)]; cyl_between(G("bore"), c, (0, TMZ + .004, gz), (0, TMZ - .002, gz), .014, 12, mat="dark", bev=0.0)
    b = Bits(); b.box((.030, .30, .045), (0, -.64, gz + .075)); b.box((.012, .02, .06), (0, -1.16, gz + .055)); b.box((.05, .10, .02), (0, .02, gz + .105)); b.box((.04, .008, .06), (0, .05, gz + .135)); b.cyl((-.058, -.04, gz), (-.12, -.04, gz), .012, 8); b.cyl((-.12, -.07, gz), (-.12, -.01, gz), .016, 10); b.box((.14, .03, .16), (0, .175, gz - .01)); [b.cyl((s * .055, .19, gz - .01), (s * .075, .30, gz - .045), .019, 12) for s in (-1, 1)]; b.done(G("bits"), c, "gunsteel", .003)
    box(G("ammobox"), c, (.13, .34, .24), (-.17, -.14, gz - .06), mat="olive", bev=.012); b = Bits(); b.box((.14, .35, .024), (-.17, -.14, gz + .068)); [b.box((.012, .02, .16), (-.238, -.14 + dy, gz - .04)) for dy in (-.10, .10)]; b.done(G("ammolid"), c, "olive", .003); b = Bits()
    for k in range(7): u = k / 6; x = -.150 + u * .09; z = gz + .078 + math.sin(u * math.pi) * .03 - u * .03; b.cyl((x, -.09, z), (x, -.20, z), .0105, 8)
    b.done(G("belt"), c, "brass"); proto_wheel(c, TW, .32, nuts=10, rim=.56)

def run_tigr(bake, size, do_prev=True, S=S_DEFAULT):
    c = coll("TLN_Tigr"); clear_coll(c); build_tigr(c); clean_tools(c)
    piv = {"TurretYaw": {"pos": (0, RCY, TTOP), "axis": (0, 0, 1), "kind": "yaw"}, "TurretGun": {"pos": TTR, "axis": (1, 0, 0), "kind": "pitch"}, "DoorBack": {"pos": (-.545, 2.53, 1.36), "axis": (0, 0, 1), "kind": "hinge", "angle": -95}}
    sp = {"WheelFL": (TX, -TY, TW), "WheelFR": (-TX, -TY, TW), "WheelRL": (TX, TY, TW), "WheelRR": (-TX, TY, TW)}
    for k, p in sp.items(): piv[k] = {"pos": p, "axis": (1, 0, 0), "kind": "wheel", "radius": TW}
    for (part, s, ya) in (("DoorFL", 1, -.74), ("DoorFR", -1, -.74), ("DoorRL", 1, .24), ("DoorRR", -1, .24)): piv[part] = {"pos": (s * 1.134, ya + .002, 1.20), "axis": (0, 0, 1), "kind": "hinge", "angle": 70 * s}
    anc = {"Muzzle": {"pos": (0, TMZ, TGZ)}, "GripL": {"pos": (.068, .27, TGZ - .03)}, "GripR": {"pos": (-.068, .27, TGZ - .03)}, "Eye": {"pos": (0, .62, TGZ + .42)}, "HeadL": {"pos": (.835, -2.47, .925)}, "HeadR": {"pos": (-.835, -2.47, .925)}, "TailL": {"pos": (.90, 2.53, 1.045), "look": (0, 1, 0)}, "TailR": {"pos": (-.90, 2.53, 1.045), "look": (0, 1, 0)}}
    def spread(c_, v, protos):
        out = spread_wheels(sp)(c_, v, protos); out.append(copies(c_, "%s_DoorBack_Run" % v, protos["PWheel"], [Matrix.Translation((-.08, 2.73, 1.17)) @ Matrix.Rotation(math.pi / 2, 4, 'Z')], "DoorBack", "Run")); return out
    info, out = finish_afv(c, "TLN_Tigr", piv, spread, anc, size, bake, S)
    return info, (shots_w(c, "TLN_Tigr") if do_prev else [])

def shots_w(c, name, k=1.12):
    T_ = (0, 0, -1.6); hide = [q for q in os.environ.get("TLN_HIDE", "").split(",") if q]
    for o in c.objects:
        if o.get("part") in hide: o.hide_render = True
    V = [("front", (.95, -1.0, .40), k, T_, 42), ("rear", (-.95, 1.0, .46), k, T_, 42), ("side", (1.0, -.02, .06), k * 1.05, T_, 42), ("top", (.25, -.45, 1.0), k, T_, 42), ("nose", (-.42, -1.0, .16), k * .75, (0, -2, -1.6), 42), ("eng", (-.5, -1.0, .85), k * .42, (0, -6.0, -3), 42), ("cab", (-1.0, -.55, .35), k * .36, (0, -.5, -2), 42), ("back", (.35, 1.0, .30), k * .5, (0, 8.0, -2.4), 42), ("wheel", (1.0, -.5, .1), k * .30, (3.5, -6.6, -4.6), 42)]
    if QUICK: V = [v for v in V if v[0] in (sys.argv[sys.argv.index("--views") + 1].split(",") if "--views" in sys.argv else ("front", "rear"))]
    return previews(c, name, V, res=(1280, 720) if not QUICK else (1100, 620), samples=48 if not QUICK else 10)


# ================================================================================================ AIRCRAFT (Dec 26 2026)
# TLN_Blackhawk (Coalition) the Kestrel's own hull in the new paint, with wings; TLN_Apache after the AH-64E
# TLN_Hind (Pact) after the Mi-24, TLN_Hip after the Mi-8. The mast stands on x = 0; the ground is z = 0.
# Parts: Body, RotorMain, RotorTail (kind "spin"), TurretYaw + TurretGun (the gun under the nose), DoorL / DoorR, DoorGunL / R, Missile1..n
KINDS.update({
    "lensg": dict(base=(0.012, 0.055, 0.030), wear=(0.05, 0.05, 0.05), metal=0, rough=0.14, edge=0.0),
    "rotor2": dict(base=(0.030, 0.031, 0.033), wear=(0.17, 0.17, 0.17), metal=0, rough=0.62, edge=0.5, scratch=0.25, mottle=0.3),
    "tipy": dict(base=(0.42, 0.30, 0.030), wear=(0.3, 0.3, 0.28), metal=0, rough=0.6, edge=0.5, scratch=0.3),
    "missile": dict(base=(0.050, 0.055, 0.042), wear=(0.2, 0.2, 0.19), metal=0, rough=0.55, edge=0.5, scratch=0.2),
    "alu": dict(base=(0.30, 0.31, 0.32), wear=(0.5, 0.5, 0.5), metal=1, rough=0.5, edge=0.5, scratch=0.4),
})
AIR_HARD = {"plateside", "armor", "wingbox", "cheek", "exbox", "gridnose", "boxy", "pylon"}
def old_code(first, last, names=(), swaps=()):
    """functions of veh_kit again, in the new paint, nothing that glows, no badges"""
    s = open(SRC, encoding="utf-8").read(); s = s[s.index("def %s(" % first):s.index("def %s(" % last)]
    a = s.find("    # hinomaru roundels"); 
    if a >= 0: b = s.index("    # rivet strips", a); s = s[:a] + s[b:]
    for x, y in (('"jgsdf_plain"', '"vpd"'), ('"jgsdf"', '"vp"'), ('nm(P, "Neon", "mfd")', 'nm(P, "Cabin", "mfd")'), ('nm(P, "Neon", "domelight")', 'nm(P, "Cabin", "domelight")'), ('"Neon"', '"Hull"'), ('"neon_white"', '"lightglass"'), ('"neon_red"', '"lensr"'), ('"neon_green"', '"lensg"'), ('"screen"', '"screenoff"'), ('"polymer_od"', '"olive"'), ('"paint_red"', '"redpaint"'), ('"paint_yellow"', '"tipy"'), ('"seat"', '"seat2"'), ('"rotor"', '"rotor2"')) + tuple(swaps): s = s.replace(x, y)
    exec(compile(s, "old", "exec"), globals())

def stations(cols, y0, y1, step=.12, n=56):
    """rings through (y, zb, zt, hw, zc, pu, pd)"""
    ks = list(zip(*cols)); out = []; y = y0
    while y < y1 + 1e-6: out.append(se_ring(y, *[catmull(list(zip(ks[0], ks[j])), y) for j in range(1, 7)], n=n)); y += step
    return out
def at_station(cols, y): ks = list(zip(*cols)); return [catmull(list(zip(ks[0], ks[j])), y) for j in range(1, 7)]
def skin_x(cols, y, z):
    """half width of the skin at a place"""
    zb, zt, hw, zc, pu, pd = at_station(cols, y); h, p = (zt - zc, pu) if z >= zc else (zc - zb, pd); k = min(abs(z - zc) / max(h, 1e-6), 1.0); return hw * (1 - k ** p) ** (1 / p)

def glazed(c, part, rings, cells, r=.022, st="Hull", mat="vp", th=.012, inset=.004):
    """a canopy of flat panes: rings of the same number of points, one behind the other; cells = {(i, j)} that are glass, None = all"""
    b = Bits(); done = set()
    def edge(p, q):
        k = tuple(sorted((tuple(round(v, 4) for v in p), tuple(round(v, 4) for v in q))))
        if k in done or (Vector(p) - Vector(q)).length < 1e-3: return
        done.add(k); b.cyl(p, q, r, 8)
    gm = bmesh.new()
    for i in range(len(rings) - 1):
        for j in range(len(rings[0]) - 1):
            q = [Vector(rings[i][j]), Vector(rings[i][j + 1]), Vector(rings[i + 1][j + 1]), Vector(rings[i + 1][j])]
            for k in range(4): edge(q[k], q[(k + 1) % 4])
            if cells is not None and (i, j) not in cells: continue
            n = (q[1] - q[0]).cross(q[3] - q[0]) + (q[3] - q[2]).cross(q[1] - q[2]) * -1; n = n.normalized() if n.length > 1e-6 else Vector((0, 0, 1))
            vs = [gm.verts.new(p + n * k) for k in (-th / 2, th / 2) for p in q]
            for f in ((0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)):
                try: gm.faces.new([vs[x] for x in f])
                except ValueError: pass
    for i in range(len(rings)):
        for j in range(len(rings[0]) - 1): edge(rings[i][j], rings[i][j + 1])
    b.done(nm(part, st, "canopyframe"), c, mat); bmesh.ops.recalc_face_normals(gm, faces=gm.faces[:]); HQ["_new"](nm(part, "Glass", "canopy"), c, gm, "glass", 0.0)

def air_wheel(c, N, p, r, w, hub="vpd"):
    x, y, z = p; h = w / 2; lathe(N("tyre"), c, [(x - h, 0), (x - h, r * .52), (x - h, r * .84), (x - h * .72, r * .97), (x - h * .3, r), (x + h * .3, r), (x + h * .72, r * .97), (x + h, r * .84), (x + h, r * .52), (x + h, 0)], 44, x=y, z=z, axis="X", mat="tyre", bev=0.0)
    lathe(N("hub"), c, [(x - h - .006, 0), (x - h - .006, r * .5), (x + h + .006, r * .5), (x + h + .006, 0)], 32, x=y, z=z, axis="X", mat=hub, bev=0.0); b = Bits(); [b.cyl((x + s * (h + .004), y + r * .32 * math.cos(a), z + r * .32 * math.sin(a)), (x + s * (h + .022), y + r * .32 * math.cos(a), z + r * .32 * math.sin(a)), .012, 6) for s in (-1, 1) for a in [2 * math.pi * k / 8 for k in range(8)]]; b.cyl((x - h - .03, y, z), (x + h + .03, y, z), r * .16, 14); b.done(N("hubbolts"), c, "steel")

def main_rotor(c, hub, rad, nb, chord, root, tip=.06, sweep=.0, twist=9.0, droop=.010, a0=0.0, hubr=.30, cuff=.75, mat="rotor2"):
    """blades counter-clockwise from above, with their cuffs, dampers, links and a real head"""
    P = "RotorMain"; hx, hy, hz = hub
    for i in range(nb):
        a = a0 + 360.0 * i / nb; tr = rad * (1 - tip)
        blade(c, P, "blade%d" % i, root, tr, lambda r: chord * min(1.0, .62 + .38 * (r - root) / (rad * .10)), lambda r: .20 - .10 * min((r - root) / (rad * .10), 1.0), lambda r: 7.0 - twist * (r - root) / rad, lambda r: -droop * max(r - .9, 0) ** 1.5, lambda r: 0.0, hub, a, n=30)
        blade(c, P, "tip%d" % i, tr, rad, lambda r: chord * (1 - .45 * sweep * ((r - tr) / (rad - tr)) ** 1.3), lambda r: .095, lambda r: 7.0 - twist, lambda r: -droop * (r - .9) ** 1.5, lambda r: -.5 * chord * sweep * ((r - tr) / (rad - tr)) ** 1.5, hub, a, n=8, mat="tipy" if sweep == 0 else mat)
        L = root - .1; ob = [box(nm(P, "Rotor", "arm"), c, (L - .12, .17, .13), (hx + (L + .12) / 2, hy, hz), mat="cast", bev=.022), cylx(nm(P, "Rotor", "bearing"), c, .13, .17, hy, hz, x=hx + L * .45, segs=24, mat="rubber"), cylx(nm(P, "Rotor", "cuff"), c, .105, .16, hy, hz, x=hx + L, segs=22, mat="steel"),
              box(nm(P, "Rotor", "horn"), c, (.10, .28, .05), (hx + L * .55, hy + .18, hz - .07), mat="steel", bev=.010), cyl_between(nm(P, "Rotor", "link"), c, (hx + L * .55, hy + .29, hz - .08), (hx + .30, hy + .26, hz - .40), .022, 10, mat="steel"), cyl_between(nm(P, "Rotor", "damper"), c, (hx + hubr * .9, hy - .17, hz + .03), (hx + L * .92, hy - .10, hz + .02), .042, 14, mat="vpd")]
        b = Bits(); [b.cyl((hx + L * k, hy + dy, hz - .08), (hx + L * k, hy + dy, hz + .085), .018, 8) for k in (.82, .96) for dy in (-.05, .05)]; ob.append(b.done(nm(P, "Rotor", "pins"), c, "steel"))
        for o in ob: about(o, hub, (0, 0, 1), a)
    lathe(nm(P, "Rotor", "hub"), c, [(hz - .17, 0), (hz - .17, hubr * .85), (hz - .10, hubr * 1.12), (hz + .09, hubr * 1.12), (hz + .15, hubr * .8), (hz + .20, hubr * .5), (hz + .20, 0)], 40, x=hx, z=hy, axis="Z", mat="cast"); lathe(nm(P, "Rotor", "swash"), c, [(hz - .46, 0), (hz - .46, .34), (hz - .42, .37), (hz - .36, .37), (hz - .33, .33), (hz - .33, 0)], 40, x=hx, z=hy, axis="Z", mat="steel"); lathe(nm(P, "Rotor", "shaft"), c, [(hz - .75, 0), (hz - .75, .14), (hz - .15, .13), (hz - .15, 0)], 28, x=hx, z=hy, axis="Z", mat="steel")

def tail_rotor(c, pos, axis, rad, nb, chord, angs=None, mat="rotor2", ringtip=True):
    P = "RotorTail"; pos, axis = Vector(pos), Vector(axis).normalized(); obs = []; angs = angs or [360.0 * i / nb for i in range(nb)]
    for i, a in enumerate(angs):
        obs.append(blade(c, P, "tblade%d" % i, .17, rad * .90, lambda r: chord, lambda r: .11, lambda r: 9.0 - 8.0 * r / rad, lambda r: 0.0, lambda r: 0.0, (0, 0, .05 if i % 2 else -.0) if len(angs) == 4 and angs != [0, 90, 180, 270] else (0, 0, 0), a, n=14, nfoil=24)); obs.append(blade(c, P, "ttip%d" % i, rad * .90, rad, lambda r: chord, lambda r: .11, lambda r: 1.0, lambda r: 0.0, lambda r: 0.0, (0, 0, .05 if i % 2 else -.0) if len(angs) == 4 and angs != [0, 90, 180, 270] else (0, 0, 0), a, n=2, nfoil=24, mat="tipy" if ringtip else mat))
        o = box(nm(P, "Rotor", "tyoke"), c, (.30, .09, .07), (.17, 0, 0), mat="steel", bev=.010); about(o, (0, 0, 0), (0, 0, 1), a); obs.append(o)
    obs.append(lathe(nm(P, "Rotor", "thub"), c, [(-.16, 0), (-.16, .10), (-.06, .13), (.07, .13), (.13, .07), (.15, 0)], 28, x=0, z=0, axis="Z", mat="steel", bev=0.0)); M_ = Matrix.Translation(pos) @ axis.to_track_quat('Z', 'Y').to_matrix().to_4x4()
    for o in obs: o.matrix_basis = M_ @ o.matrix_basis

def rocket_pod(c, N, p, L=1.55, r=.21, n=(1, 6, 12), nose=True, mat="vp"):
    """a launcher full of tubes, looking forward"""
    x, y, z = p; y0, y1 = y - L / 2, y + L / 2; body = lathe(N("pod"), c, [(y0, 0), (y0, r * .96), (y0 + .03, r), (y1 - .16, r), (y1, r * .82), (y1, 0)], 40, x=x, z=z, axis="Y", mat=mat, bev=.004); hd = Bits(); rg = Bits()
    for k, m in enumerate(n):
        rr = (r * .80) * k / max(len(n) - 1, 1)
        for i in range(m): a = 2 * math.pi * (i + .5 * (k % 2)) / m; q = (x + rr * math.cos(a), z + rr * math.sin(a)); hd.cyl((q[0], y0 - .004, q[1]), (q[0], y0 + .004, q[1]), .034, 14); rg.cyl((q[0], y0 - .012, q[1]), (q[0], y0 + .010, q[1]), .040, 14)
    rg.done(N("podrings"), c, "vpd"); hd2 = Bits(); [None for _ in ()]
    for k, m in enumerate(n):
        rr = (r * .80) * k / max(len(n) - 1, 1)
        for i in range(m): a = 2 * math.pi * (i + .5 * (k % 2)) / m; q = (x + rr * math.cos(a), z + rr * math.sin(a)); hd2.cyl((q[0], y0 - .0135, q[1]), (q[0], y0 - .010, q[1]), .032, 14)
    hd.b.free(); hd2.done(N("podholes"), c, "dark"); b = Bits(); [b.cyl((x, yy, z), (x, yy + .035, z), r * 1.02, 36) for yy in (y0 + .30, y1 - .40)]; b.done(N("podbands"), c, "vpd")

def pylon_(c, N, top, p, L=1.0, w=.12, mat="vp"):
    """from the wing (top) down to what hangs on it"""
    x, y, z = p; prism(N("pylon"), c, rpoly([(y - L * .5, top, 0), (y + L * .42, top, 0), (y + L * .34, z, .03), (y - L * .34, z, .05)], 4), w, x=x, mat=mat, bev=.012); b = Bits(); [b.box((w * .9, .06, .07), (x, y + d, z - .02)) for d in (-.22, .22)]; [b.box((w * 2.4, .035, .03), (x, y + d, z - .03)) for d in (-.22, .22)]; b.done(N("pylonfeet"), c, "gunsteel", .004)

def hellfires(c, first, x, y, z, dx=.23, dz=.25, L=1.63, r=.089, part=lambda n: "Missile%d" % n, rail="Body"):
    """four missiles on one launcher: numbers first .. first + 3"""
    N0 = lambda w: nm(rail, "Arms", w); b = Bits(); b.box((.10, 1.10, .12), (x, y, z)); [b.box((2 * dx + .10, .10, .05), (x, y + d, z + s * dz * .5)) for d in (-.30, .30) for s in (-1, 1)]; [b.box((.05, 1.30, .05), (x + sx * dx * .82, y, z + sz * dz * .5 + sz * .02)) for sx in (-1, 1) for sz in (-1, 1)]; b.done(N0("rail"), c, "vpd", .006); n = first
    for (sx, sz) in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
        N = lambda w, n=n: nm(part(n), "Arms", w); mx, mz = x + sx * dx * .82, z + sz * (dz * .5 + .02) + (.115 if sz > 0 else -.115); y0 = y - L / 2 - .05
        lathe(N("body"), c, [(y0 + .02, 0), (y0 + .06, r * .55), (y0 + .16, r * .92), (y0 + .22, r), (y0 + L, r), (y0 + L, 0)], 28, x=mx, z=mz, axis="Y", mat="missile", bev=0.0); lathe(N("seeker"), c, [(y0 - .012, 0), (y0 - .002, r * .36), (y0 + .03, r * .56), (y0 + .06, r * .62), (y0 + .06, 0)], 22, x=mx, z=mz, axis="Y", mat="lens", bev=0.0); f = Bits()
        for k in range(4): a = math.pi / 4 + k * math.pi / 2; d = Vector((math.cos(a), 0, math.sin(a))); [f.bar(Vector((mx, y0 + yy, mz)) + d * r * .8, Vector((mx, y0 + yy + ly * .35, mz)) + d * (r + ln), .008, ly) for (yy, ly, ln) in ((L - .22, .24, .10), (.42, .10, .055))]
        f.done(N("fins"), c, "missile"); b = Bits(); [b.cyl((mx, y0 + yy, mz), (mx, y0 + yy + .02, mz), r * 1.03, 28) for yy in (.62, .98)]; b.done(N("bands"), c, "tipy"); n += 1
    return n

def pilot_seat(c, C, x, y, z, w=.46, armour=True):
    bag(c, C, (x, y, z), (w, .46, .10), 0, mat="seat2", straps=0); pre = set(c.objects); bag(c, C, (0, 0, 0), (w * .94, .70, .10), 0, mat="seat2", straps=0)
    for o in set(c.objects) - pre: o.matrix_basis = Matrix.Translation((x, y + .27, z + .38)) @ Matrix.Rotation(R(78), 4, 'X') @ o.matrix_basis
    b = Bits(); b.box((w + .06, .50, .16), (x, y, z - .12))
    if armour: b.box((w + .08, .035, .86), (x, y + .38, z + .36), (R(-12), 0, 0)); [b.box((.03, .42, .34), (x + s * (w / 2 + .035), y + .06, z + .14)) for s in (-1, 1)]
    b.done(C("seatbucket"), c, "olive", .012); b = Bits(); [b.bar((x + dx, y + .285, z + .68), (x + dx * .6, y + .17, z + .10), .045, .006) for dx in (-.11, .11)]; b.done(C("belts"), c, "strap"); b = Bits(); b.tube([(x, y - .42, z - .20), (x, y - .30, z + .02), (x, y - .33, z + .20)], .014, 8); b.box((.04, .05, .11), (x, y - .33, z + .24)); b.tube([(x + w * .62, y + .12, z - .04), (x + w * .62, y - .26, z + .10)], .013, 8); b.done(C("sticks"), c, "polymer")

def shots_a(c, name, k=.80, dz=-2.0):
    T_ = (0, 0, dz); hide = [q for q in os.environ.get("TLN_HIDE", "").split(",") if q]
    for o in c.objects:
        if o.get("part") in hide: o.hide_render = True
    V = [("front", (.85, -1.0, .30), k, T_, 42), ("rear", (-1.0, .9, .45), k, T_, 42), ("side", (1.0, -.02, .05), k * 1.05, T_, 42), ("top", (.25, -.45, 1.0), k, T_, 42), ("nose", (.55, -1.0, .22), k * .42, (0, -20, dz - 1.5), 42), ("wing", (1.0, -.8, .10), k * .36, (4, -2, dz - 2.5), 42), ("low", (.9, -1.0, -.02), k * .8, T_, 42)]
    if QUICK: V = [v for v in V if v[0] in (sys.argv[sys.argv.index("--views") + 1].split(",") if "--views" in sys.argv else ("front", "rear"))]
    return previews(c, name, V, res=(1280, 720) if not QUICK else (1100, 620), samples=48 if not QUICK else 10)


# ================================================================================================ APACHE (Pacific Coalition)
AP = [(-5.62, 1.12, 1.40, .20, 1.26, 3, 3), (-5.35, 1.00, 1.54, .34, 1.26, 3.4, 3.4), (-4.9, .88, 1.60, .45, 1.24, 4, 4), (-4.2, .80, 1.66, .50, 1.22, 4.5, 4.5), (-3.0, .76, 1.76, .54, 1.22, 4.5, 4.5), (-1.9, .76, 2.10, .58, 1.35, 4.2, 4.5), (-1.2, .76, 2.62, .62, 1.5, 4, 4.5), (0, .77, 2.76, .63, 1.6, 4, 4.5), (1.0, .82, 2.74, .61, 1.65, 3.8, 4.2), (2.0, 1.02, 2.56, .54, 1.72, 3.3, 3.6), (3.0, 1.30, 2.32, .43, 1.80, 3, 3), (4.5, 1.47, 2.15, .34, 1.80, 2.8, 2.8), (6.5, 1.60, 2.05, .27, 1.82, 2.8, 2.8), (8.45, 1.68, 2.02, .20, 1.85, 2.8, 2.8)]
APG = dict(yaw=(0, -4.05, .84), gun=(0, -4.05, .60), muzzle=(0, -5.72, .585))
def build_apache(c):
    H = lambda w: nm("Body", "Hull", w); C = lambda w: nm("Body", "Cabin", w); A = lambda w: nm("Body", "Arms", w); T = lambda w: nm("TurretYaw", "Arms", w); G = lambda w: nm("TurretGun", "Arms", w)
    hull = loft_rings(H("skin"), c, stations(AP, -5.62, 8.45, .15, 48), mat="vp", bev=0.0)
    # the two cockpits, open at the top
    cut(hull, prism("tC1", c, [(-5.0, 1.02), (-3.32, 1.02), (-3.32, 2.6), (-5.0, 2.6)], .80, mat="interior", bev=0.0)); cut(hull, prism("tC2", c, [(-3.12, 1.32), (-1.62, 1.32), (-1.62, 3.2), (-3.12, 3.2)], .84, mat="interior", bev=0.0))
    P_ = lambda y, ws, zs, wm, zm, wt, zt: [(ws, y, zs), (wm, y, zm), (wt, y, zt), (-wt, y, zt), (-wm, y, zm), (-ws, y, zs)]
    rg = [P_(-5.20, .37, 1.545, .35, 1.565, .26, 1.60), P_(-4.42, .475, 1.655, .455, 2.02, .31, 2.13), P_(-3.38, .52, 1.735, .490, 2.10, .335, 2.23), P_(-3.02, .535, 1.775, .505, 2.28, .345, 2.58), P_(-1.98, .565, 2.02, .520, 2.42, .360, 2.72), P_(-1.52, .585, 2.30, .545, 2.55, .390, 2.735)]
    glazed(c, "Body", rg, {(i, j) for i in range(4) for j in range(5)}, r=.020)
    b = Bits(); [b.bar((s * .56, -1.95, 2.10), (s * .56, -1.50, 2.42), .03, .30) for s in (-1, 1)]; b.done(H("boxy"), c, "vp", .006); prism(H("canback"), c, [(-1.99, 2.02), (-1.99, 2.71), (-1.45, 2.76), (-1.45, 2.30)], .98, mat="vp", bev=.03)
    # long cheeks: the avionics bays
    for s in (-1, 1):
        rings = []
        for (y, x1, z0, z1) in ((-5.05, .52, 1.08, 1.34), (-4.70, .74, .95, 1.44), (-4.35, .86, .88, 1.48), (-3.0, .92, .86, 1.50), (-1.4, .92, .88, 1.52), (-.75, .84, .96, 1.50), (-.35, .62, 1.10, 1.42)):
            rings.append([(s * .30, y, z0 + .02), (s * (x1 - .10), y, z0), (s * x1, y, z0 + .12), (s * x1, y, z1 - .14), (s * (x1 - .13), y, z1), (s * .30, y, z1 + .10)])
        loft_rings(H("cheek"), c, rings, mat="vp", bev=.014); b = Bits()
        for (y0, y1) in ((-4.28, -3.52), (-3.46, -2.62), (-2.56, -1.72)): [b.bar((s * .923, a[0], a[1]), (s * .923, e[0], e[1]), .012, .012) for (a, e) in (((y0, .99), (y1, .99)), ((y0, 1.36), (y1, 1.36)), ((y0, .99), (y0, 1.36)), ((y1, .99), (y1, 1.36)))]
        b.done(H("cheekline"), c, "vpd"); bolts_at(c, H, [(s * .915, y, z) for y in np.linspace(-4.2, -1.8, 13) for z in (.965, 1.385)], (s, 0, 0), r=.009, h=.010); b = Bits(); b.box((.17, .75, .025), (s * .93, -2.3, .83)); b.box((.15, .45, .025), (s * .90, -1.10, .90)); [b.tube([(s * .60, y, z), (s * .72, y, z), (s * .72, y + .18, z), (s * .60, y + .18, z)], .012, 6) for (y, z) in ((-2.0, 1.72), (-1.35, 1.95), (-.9, 2.25))]; b.done(H("steps"), c, "vpd", .005)
    # nose: the big sensor drum, the small night eye above it
    b = Bits(); b.cyl((-.10, -5.78, 1.23), (.10, -5.78, 1.23), .15, 24); b.box((.12, .30, .24), (0, -5.62, 1.24)); b.done(H("sensorneck"), c, "vpd", .010)
    for s in (-1, 1): lathe(H("drum"), c, [(s * .09, 0), (s * .09, .215), (s * .12, .235), (s * .29, .235), (s * .33, .20), (s * .33, 0)], 36, x=-5.80, z=1.23, axis="X", mat="vp", bev=.004)
    b = Bits(); b.box((.17, .02, .20), (.21, -6.034, 1.25)); b.box((.15, .02, .26), (-.205, -6.034, 1.23)); b.done(H("lensframe"), c, "vpd", .004); box(H("lens1"), c, (.13, .014, .15), (.21, -6.048, 1.25), mat="lens", bev=0.0); lathe(H("lens2"), c, [(-6.055, 0), (-6.055, .055), (-6.03, .06), (-6.03, 0)], 22, x=-.205, z=1.295, axis="Y", mat="lens", bev=0.0); lathe(H("lens3"), c, [(-6.055, 0), (-6.055, .035), (-6.03, .04), (-6.03, 0)], 18, x=-.205, z=1.165, axis="Y", mat="lensr", bev=0.0)
    lathe(H("pnvs"), c, [(1.50, 0), (1.50, .12), (1.60, .14), (1.72, .14), (1.78, .09), (1.79, 0)], 28, x=0, z=-5.62, axis="Z", mat="vp", bev=.004); box(H("pnvslens"), c, (.15, .02, .10), (0, -5.757, 1.675), mat="lens", bev=0.0)
    # upper deck, engines, air intakes, the black-hole exhausts
    TOPD = [(-1.55, 2.50, 2.70, .32, 2.55, 3, 3), (-.9, 2.45, 2.94, .52, 2.55, 3.2, 3), (0, 2.45, 3.02, .56, 2.55, 3.4, 3), (1.2, 2.40, 2.96, .52, 2.55, 3.2, 3), (2.2, 2.30, 2.74, .40, 2.45, 2.8, 2.8), (3.0, 2.20, 2.44, .24, 2.30, 2.6, 2.6)]
    loft_rings(H("doghouse"), c, stations(TOPD, -1.55, 3.0, .13, 40), mat="vp", bev=0.0); b = Bits()
    for s in (-1, 1):
        ex, ez = s * .99, 2.26; NC = [(-.42, -.33, .33, .30, 0, 3.4, 3.4), (-.30, -.38, .38, .34, 0, 3.4, 3.4), (.4, -.40, .40, .36, 0, 3.4, 3.4), (1.5, -.38, .38, .34, 0, 3.2, 3.2), (2.05, -.30, .30, .27, 0, 3, 3)]
        o = loft_rings(H("nacelle"), c, [[(x + ex, y, z + ez) for (x, y, z) in rr] for rr in stations(NC, -.42, 2.05, .13, 40)], mat="vp", bev=0.0); revolve(H("intakelip"), c, [(-.47, .20), (-.47, .27), (-.38, .29), (-.38, .20)], 32, x=ex, z=ez, axis="Y", mat="alu", bev=0.0); lathe(H("intake"), c, [(-.455, 0), (-.455, .20), (-.43, .20), (-.43, 0)], 28, x=ex, z=ez, axis="Y", mat="dark", bev=0.0); lathe(H("bullet"), c, [(-.56, 0), (-.52, .06), (-.44, .10), (-.43, 0)], 20, x=ex, z=ez, axis="Y", mat="vpd", bev=0.0)
        prism(H("shoulder"), c, [(-.35, 2.0), (2.0, 2.0), (1.7, 2.50), (-.2, 2.55)], .50, x=s * .62, mat="vp", bev=.04)
        for k in range(3):
            o = box(H("exbox"), c, (.20, .52, .34), (s * (1.02 + .02 * k), 2.22 + k * .23, 2.28 - .02 * k), mat="hot_metal", bev=.026, rot=(0, 0, R(-s * 34))); o = box(H("exhole"), c, (.02, .16, .25), (s * (1.135 + .02 * k), 2.36 + k * .23, 2.28 - .02 * k), mat="dark", bev=0.0, rot=(0, 0, R(-s * 34)))
        [b.box((.012, .10, .05), (s * 1.345, y, z)) for y in (-.05, .55, 1.15) for z in (2.10, 2.42)]
        # the wing: thick, short, two pylons
        rings = []
        for k in range(9): f = k / 8; x = s * (.50 + 2.05 * f); ch = 1.12 - .22 * f; rings.append([(x, .22 + .10 * f + cc, 1.60 + h) for (cc, h) in foil(ch, .16, 32)])
        loft_rings(H("wing"), c, rings, mat="vp", bev=0.0); lathe(H("wingtip"), c, [(.24, 0), (.30, .05), (.55, .085), (1.10, .085), (1.22, .04), (1.24, 0)], 20, x=s * 2.57, z=1.60, axis="Y", mat="vpd", bev=0.0); lamp(c, H, (s * 2.60, .26, 1.60), .035, (0, -1, 0), "lensr" if s > 0 else "lensg")
        pylon_(c, A, 1.60, (s * 1.45, .72, 1.34), .85); rocket_pod(c, A, (s * 1.45, .62, 1.10)); pylon_(c, A, 1.58, (s * 2.12, .75, 1.33), .80); hellfires(c, 1 if s > 0 else 5, s * 2.12, .60, 1.05)
        # wheels: a leg swept back, a shock
        w = Vector((s * 1.04, -2.18, .36)); b2 = Bits(); b2.tube([(s * .52, -2.75, 1.02), (s * .80, -2.62, .92), (s * .84, -2.25, .50), (s * .86, -2.18, .36)], .062, 14); b2.cyl((s * .86, -2.18, .36), (s * .93, -2.18, .36), .07, 16); b2.cyl((s * .80, -2.35, .55), (s * .62, -1.72, 1.10), .042, 14); b2.done(H("leg"), c, "vpd"); b2 = Bits(); b2.cyl((s * .82, -2.40, .50), (s * .74, -2.12, .76), .030, 12); b2.done(H("piston"), c, "steel"); air_wheel(c, H, w, .36, .22)
    b.done(H("latch"), c, "steel")
    # panel lines and rivets along the boom, vents, antennas
    b = Bits()
    for y in (3.1, 4.3, 5.5, 6.7): zb, zt, hw, zc, pu, pd = at_station(AP, y); ring = se_ring(y, zb - .004, zt + .004, hw + .004, zc, pu, pd, n=36); b.tube(ring + [ring[0]], .007, 5)
    b.done(H("seams"), c, "vpd"); bolts_at(c, H, [(s * (skin_x(AP, y, 1.98) - .004), y, 1.98) for s in (-1, 1) for y in np.linspace(2.6, 7.2, 24)], (1, 0, 0), r=.008, h=.008) if False else None
    prism(H("ant"), c, [(4.6, 2.14), (4.95, 2.12), (4.90, 2.46), (4.78, 2.46)], .022, mat="dark", bev=.002); prism(H("ant"), c, [(3.3, 1.36), (3.65, 1.40), (3.58, 1.10), (3.46, 1.10)], .022, mat="dark", bev=.002); whip(c, H, (0, 3.6, 2.24), 1.1, (0, .9, .45))
    # tail: fin, stabilator, wheel, gearbox
    rings = []
    for k in range(13): f = k / 12; z = 1.86 + 2.26 * f; ch = 1.62 * (1 - f) + .82 * f; le = 6.72 * (1 - f) + 7.98 * f; th = .30 * (1 - f) + .13 * f; rings.append([(h, le + cc, z) for (cc, h) in foil(ch, th / ch, 40)])
    loft_rings(H("fin"), c, rings, mat="vp", bev=0.0); lathe(H("gearbox"), c, [(-.02, 0), (-.02, .17), (.12, .20), (.26, .17), (.30, .08), (.30, 0)], 28, x=8.32, z=3.42, axis="X", mat="vp", bev=0.0); lamp(c, H, (0, 8.82, 4.05), .035, (0, 1, .2), "lens")
    rings = []
    for k in range(11): x = -1.72 + 3.44 * k / 10; f = abs(x) / 1.72; ch = .98 - .20 * f; rings.append([(x, 7.98 + .08 * f + cc, 1.60 + h) for (cc, h) in foil(ch, .11, 28)])
    loft_rings(H("stab"), c, rings, mat="vp", bev=0.0); b = Bits(); b.tube([(0, 7.75, 1.72), (0, 8.15, .75), (0, 8.42, .26)], .050, 14); [b.box((.022, .16, .22), (s * .085, 8.44, .27)) for s in (-1, 1)]; b.done(H("tailleg"), c, "vpd", .003); air_wheel(c, H, (0, 8.46, .20), .20, .11)
    # belly light, countermeasure boxes, wire cutters
    lathe(H("belly"), c, [(.80, 0), (.80, .12), (.72, .13), (.70, 0)], 24, x=0, z=-3.2, axis="Z", mat="vpd", bev=0.0); lamp(c, H, (0, -3.2, .70), .10, (0, 0, -1)); [box(H("boxy"), c, (.05, .42, .20), (s * .30, 5.6, 1.86), mat="vpd", bev=.008) for s in (-1, 1)]; b = Bits(); [b.cyl((s * .322, 5.45 + i * .06, 1.80 + j * .06), (s * .334, 5.45 + i * .06, 1.80 + j * .06), .020, 8) for s in (-1, 1) for i in range(6) for j in range(3)]; b.done(H("flares"), c, "alu"); prism(H("cutter"), c, [(-3.0, 2.62), (-2.6, 2.70), (-2.72, 2.95), (-2.80, 2.95)], .022, mat="steel", bev=.002)
    # ------------------------------------------------------------ inside
    for (y, z) in ((-4.12, 1.32), (-2.42, 1.62)):
        pilot_seat(c, C, 0, y, z); box(C("coaming"), c, (.70, .22, .04), (0, y - .72, z + .44), mat="polymer", bev=.012); box(C("panelbox"), c, (.70, .08, .40), (0, y - .70, z + .23), mat="polymer", bev=.010, rot=(R(-12), 0, 0)); [box(C("mfd"), c, (.21, .012, .19), (dx, y - .655, z + .26), mat="screenoff", bev=0.0, rot=(R(-12), 0, 0)) for dx in (-.21, .21)]; b = Bits(); [b.cyl((dx, y - .660, z + .09), (dx, y - .635, z + .09), .011, 8) for dx in np.linspace(-.28, .28, 9)]; b.done(C("knobs"), c, "steel"); [box(C("console"), c, (.13, .95, .20), (s * .345, y - .08, z + .02), mat="polymer", bev=.010) for s in (-1, 1)]
    box(C("floor"), c, (.78, 1.62, .03), (0, -4.16, 1.04), mat="deck", bev=0.0); box(C("floor"), c, (.82, 1.44, .03), (0, -2.37, 1.34), mat="deck", bev=0.0); box(C("blast"), c, (.78, .03, .72), (0, -3.22, 1.75), mat="glass" if False else "polymer", bev=.004)
    # ------------------------------------------------------------ the 30 mm under the nose
    yx, yy, yz = APG["yaw"]; lathe(T("ring"), c, [(yz - .09, 0), (yz - .09, .24), (yz - .02, .28), (yz + .03, .28), (yz + .03, 0)], 32, x=0, z=yy, axis="Z", mat="vpd", bev=.004); b = Bits(); [b.box((.05, .26, .30), (s * .15, yy, yz - .20)) for s in (-1, 1)]; [b.cyl((s * .12, yy, .60), (s * .20, yy, .60), .06, 16) for s in (-1, 1)]; b.done(T("yoke"), c, "vpd", .012)
    gz = .585; box(G("receiver"), c, (.20, .66, .20), (0, yy + .06, gz + .01), mat="gunsteel", bev=.016); box(G("feeder"), c, (.17, .28, .15), (0, yy + .10, gz + .13), mat="gunsteel", bev=.014); lathe(G("barrel"), c, [(yy - .26, 0), (yy - .26, .062), (yy - .44, .058), (yy - .47, .036), (yy - 1.52, .029), (yy - 1.52, .044), (yy - 1.66, .044), (yy - 1.67, 0)], 24, x=0, z=gz, axis="Y", mat="gunsteel", bev=0.0); b = Bits(); [b.tube([(s * .075, yy - .24, gz - .045), (s * .075, yy - .62, gz - .03), (s * .03, yy - .74, gz)], .013, 8) for s in (-1, 1)]; b.tube([(.10, yy + .20, gz + .10), (.24, yy + .30, gz + .16), (.24, yy + .34, gz + .26)], .045, 10); b.done(G("springs"), c, "steel")
    # ------------------------------------------------------------ rotors, the radar on top of the mast
    main_rotor(c, (0, 0, 3.62), 7.30, 4, .53, 1.05, tip=.07, sweep=.9, a0=38, hubr=.27); lathe(H("mast"), c, [(2.90, 0), (2.90, .26), (3.12, .20), (3.30, .17), (3.30, 0)], 28, x=0, z=0, axis="Z", mat="steel", bev=0.0)
    lathe(H("radarmast"), c, [(3.75, 0), (3.75, .11), (4.18, .10), (4.24, .20), (4.28, .20), (4.28, 0)], 24, x=0, z=0, axis="Z", mat="vpd", bev=0.0); lathe(H("radome"), c, [(4.26, 0), (4.26, .40), (4.32, .50), (4.50, .53), (4.66, .47), (4.76, .30), (4.80, 0)], 44, x=0, z=0, axis="Z", mat="vp", bev=0.0); revolve(H("radomeband"), c, [(4.44, .525), (4.44, .54), (4.50, .54), (4.50, .525)], 44, x=0, z=0, axis="Z", mat="vpd", bev=0.0)
    tail_rotor(c, (.42, 8.32, 3.42), (1, 0, 0), 1.40, 4, .25, angs=[20, 75, 200, 255], ringtip=False)


# ================================================================================================ windows, sheets and seams that follow a rounded skin
def skin(cols, y, t):
    zb, zt, hw, zc, pu, pd = at_station(cols, y); ca, sa = math.cos(t), math.sin(t); p = pu if sa >= 0 else pd
    return Vector((hw * math.copysign(abs(ca) ** (2 / p), ca), y, zc + ((zt - zc) if sa >= 0 else -(zc - zb)) * abs(sa) ** (2 / p)))
def skin_n(cols, y, t):
    e = .012; a = skin(cols, y, t + e) - skin(cols, y, t - e); b = skin(cols, y + .03, t) - skin(cols, y - .03, t); n = a.cross(b)
    if n.length < 1e-9: n = Vector((math.cos(t), 0, math.sin(t)))
    n.normalize(); m = at_station(cols, y); o = skin(cols, y, t) - Vector((0, y, m[3])); return n if n.dot(o) >= 0 else -n
def t_of(cols, y, z, side):
    zb, zt, hw, zc, pu, pd = at_station(cols, y); up = z >= zc; h, p = ((zt - zc), pu) if up else ((zc - zb), pd); k = min(abs(z - zc) / max(h, 1e-6), .9995); a = math.asin(k ** (p / 2)) * (1 if up else -1); return a if side > 0 else math.pi - a
def y_of(cols, x, z, y0, y1):
    def f(y):
        zb, zt, hw, zc, pu, pd = at_station(cols, y); h, p = ((zt - zc), pu) if z >= zc else ((zc - zb), pd); return abs(x / hw) ** p + abs((z - zc) / h) ** p - 1
    for _ in range(34):
        m = (y0 + y1) / 2
        if f(m) > 0: y0 = m
        else: y1 = m
    return y1
def patch(cols, q, mode, side=1, n=(9, 9), rnd=.25, span=(-5.6, -3.5)):
    """points and normals of a four-sided (or, rnd = 1, round) piece of skin; q in (y, z) for "yz", (x, z) for "xz" """
    P, N = [], []
    for i in range(n[0] + 1):
        P.append([]); N.append([])
        for j in range(n[1] + 1):
            u, v = 2 * i / n[0] - 1, 2 * j / n[1] - 1; du, dv = u * math.sqrt(1 - v * v / 2), v * math.sqrt(1 - u * u / 2); u, v = (u * (1 - rnd) + du * rnd + 1) / 2, (v * (1 - rnd) + dv * rnd + 1) / 2
            a = [(q[0][k] * (1 - u) + q[1][k] * u) * (1 - v) + (q[3][k] * (1 - u) + q[2][k] * u) * v for k in (0, 1)]
            if mode == "yz": y, z, s = a[0], a[1], side
            else: y, z, s = y_of(cols, a[0], a[1], *span), a[1], (1 if a[0] >= 0 else -1)
            t = t_of(cols, y, z, s); P[-1].append(skin(cols, y, t)); N[-1].append(skin_n(cols, y, t))
    return P, N
def sheet(name, c, P, N, o0, o1, mat, bev=0.0):
    """a solid between two offsets of a patch"""
    bm = bmesh.new(); a, b = len(P), len(P[0]); V = [[[bm.verts.new(P[i][j] + N[i][j] * o) for j in range(b)] for i in range(a)] for o in (o0, o1)]
    for k in (0, 1):
        for i in range(a - 1):
            for j in range(b - 1): bm.faces.new([V[k][i][j], V[k][i + 1][j], V[k][i + 1][j + 1], V[k][i][j + 1]][::1 if k else -1])
    rim = [(i, 0) for i in range(a)] + [(a - 1, j) for j in range(1, b)] + [(i, b - 1) for i in range(a - 2, -1, -1)] + [(0, j) for j in range(b - 2, 0, -1)]
    for m in range(len(rim)): p, q = rim[m], rim[(m + 1) % len(rim)]; bm.faces.new([V[0][p[0]][p[1]], V[0][q[0]][q[1]], V[1][q[0]][q[1]], V[1][p[0]][p[1]]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); return HQ["_new"](name, c, bm, mat, bev)
def rim_of(P, N, o):
    a, b = len(P), len(P[0]); rim = [(i, 0) for i in range(a)] + [(a - 1, j) for j in range(1, b)] + [(i, b - 1) for i in range(a - 2, -1, -1)] + [(0, j) for j in range(b - 2, 0, -1)]; return [P[i][j] + N[i][j] * o for (i, j) in rim]
def pane(c, part, hull, cols, q, mode="yz", side=1, rnd=.25, r=.015, depth=.20, st="Hull", mat="vpd", span=(-5.6, -3.5), glass=True, n=(9, 9)):
    P, N = patch(cols, q, mode, side, n, rnd, span); cut(hull, sheet("tPane", c, P, N, -depth, .09, "interior"))
    if glass: sheet(nm(part, "Glass", "pane"), c, P, N, -.024, -.012, "glass")
    b = Bits(); L = rim_of(P, N, -.004); b.tube(L + [L[0]], r, 7); b.done(nm(part, st, "paneframe"), c, mat)
def port(c, part, hull, cols, y, z, rad, side, **k): pane(c, part, hull, cols, [(y - rad, z - rad), (y + rad, z - rad), (y + rad, z + rad), (y - rad, z + rad)], "yz", side, rnd=1.0, **k)
def seam(c, N, cols, pts, side, r=.006, closed=True, mat="vpd", what="seam"):
    """a thin line on the skin through (y, z) places"""
    L = []; pts = pts + [pts[0]] if closed else pts
    for (a, b) in zip(pts, pts[1:]):
        k = max(2, int(math.hypot(b[0] - a[0], b[1] - a[1]) / .10)); L += [skin(cols, a[0] + (b[0] - a[0]) * i / k, t_of(cols, a[0] + (b[0] - a[0]) * i / k, a[1] + (b[1] - a[1]) * i / k, side)) for i in range(k + (0 if closed else 1))]
    b = Bits(); b.tube(L + ([L[0]] if closed else []), r, 5); b.done(N(what), c, mat)
def ringseam(c, N, cols, ys, r=.006):
    b = Bits()
    for y in ys: L = [skin(cols, y, 2 * math.pi * k / 48) for k in range(48)]; b.tube(L + [L[0]], r, 5)
    b.done(N("seam"), c, "vpd")
def rivets(c, N, cols, pts, side, r=.007): b = Bits(); [b.cyl(p, p + n * .006, r, 6) for (p, n) in [(skin(cols, y, t_of(cols, y, z, side)), skin_n(cols, y, t_of(cols, y, z, side))) for (y, z) in pts]]; b.done(N("rivets"), c, "vpd")

def dome(c, part, S_, ribs, lines, n=16, r=.018, th=.012, mat="vp"):
    """a blown canopy: S_ = (y, sill, top, half width, squareness); frame tubes only on some ribs and lines"""
    def ring(y, zs, zt, w, p, o=0.0): return [Vector(((w + o) * math.copysign(abs(math.cos(a)) ** (2 / p), math.cos(a)), y, zs + (zt - zs + o) * abs(math.sin(a)) ** (2 / p))) for a in [math.pi * k / n for k in range(n + 1)]]
    A, B = [ring(*s) for s in S_], [ring(*s, o=-th) for s in S_]; bm = bmesh.new(); V = [[[bm.verts.new(p) for p in rr] for rr in X] for X in (A, B)]; m = len(A)
    for i in range(m - 1):
        for j in range(n): bm.faces.new([V[0][i][j], V[0][i][j + 1], V[0][i + 1][j + 1], V[0][i + 1][j]]); bm.faces.new([V[1][i][j], V[1][i + 1][j], V[1][i + 1][j + 1], V[1][i][j + 1]])
        for j in (0, n): bm.faces.new([V[0][i][j], V[0][i + 1][j], V[1][i + 1][j], V[1][i][j]])
    for i in (0, m - 1):
        for j in range(n): bm.faces.new([V[0][i][j], V[1][i][j], V[1][i][j + 1], V[0][i][j + 1]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); HQ["_new"](nm(part, "Glass", "dome"), c, bm, "glass", 0.0); b = Bits()
    for i in ribs: b.tube(A[i], r, 8)
    for (j, i0, i1) in lines: b.tube([A[i][j] for i in range(i0, i1 + 1)], r, 8)
    [b.tube([A[i][j] for i in range(m)], r * 1.25, 8) for j in (0, n)]; b.done(nm(part, "Hull", "canopyframe"), c, mat)

def twin_wheel(c, N, p, r, w, gap): [air_wheel(c, N, (p[0] + s * gap, p[1], p[2]), r, w) for s in (-1, 1)]

def tv3_deck(c, H, dy=0.0, dz=0.0):
    """two engines side by side in front of the mast, their dust filters, the fan, the gearbox cover: the Hind and the Hip share it"""
    D = [(-2.35, 2.55, 2.72, .52, 2.62, 3, 3), (-2.0, 2.50, 3.02, .74, 2.66, 3.2, 3), (-1.2, 2.45, 3.14, .80, 2.66, 3.2, 3), (-.2, 2.45, 3.22, .82, 2.66, 3.2, 3), (.7, 2.45, 3.18, .78, 2.66, 3, 3), (1.6, 2.42, 3.02, .62, 2.62, 2.8, 2.8), (2.5, 2.40, 2.76, .40, 2.54, 2.5, 2.5), (3.0, 2.38, 2.58, .22, 2.46, 2.4, 2.4)]
    mv = lambda rr: [(x, y + dy, z + dz) for (x, y, z) in rr]; loft_rings(H("deckfair"), c, [mv(rr) for rr in stations(D, -2.35, 3.0, .13, 44)], mat="vp", bev=0.0); b = Bits()
    for s in (-1, 1):
        ex, ez = s * .43, 3.02 + dz; q = lambda y: y + dy; lathe(H("nacelle"), c, [(q(-2.30), 0), (q(-2.30), .30), (q(-2.22), .345), (q(-1.9), .36), (q(-.35), .37), (q(.05), .30), (q(.10), 0)], 40, x=ex, z=ez, axis="Y", mat="vp", bev=0.0)
        lathe(H("filter"), c, [(q(-2.98), 0), (q(-2.97), .10), (q(-2.90), .20), (q(-2.76), .275), (q(-2.62), .30), (q(-2.52), .295), (q(-2.50), 0)], 36, x=ex, z=ez, axis="Y", mat="vp", bev=0.0); revolve(H("filterring"), c, [(q(-2.56), .29), (q(-2.56), .385), (q(-2.44), .40), (q(-2.28), .385), (q(-2.28), .30)], 40, x=ex, z=ez, axis="Y", mat="vp", bev=0.0); lathe(H("filterdark"), c, [(q(-2.50), 0), (q(-2.50), .37), (q(-2.40), .37), (q(-2.40), 0)], 32, x=ex, z=ez, axis="Y", mat="dark", bev=0.0); revolve(H("filterband"), c, [(q(-2.72), .285), (q(-2.72), .297), (q(-2.68), .303), (q(-2.68), .285)], 36, x=ex, z=ez, axis="Y", mat="vpd", bev=0.0)
        # the exhaust: an oval pipe that turns outward
        rings = []
        for k in range(8):
            f = k / 7; a = R(20 + 58 * f); cx, cy, cz = s * (.60 + .56 * f), dy - .52 + .60 * f ** .8, ez - .05 + .02 * f; rings.append([(cx + s * (-math.cos(a)) * (.20 + .03 * f) * math.cos(t) * -1 * 0 + s * math.cos(a) * -(.21 + .03 * f) * math.cos(t), cy + math.sin(a) * (.21 + .03 * f) * math.cos(t), cz + (.27 + .02 * f) * math.sin(t)) for t in [2 * math.pi * j / 28 for j in range(28)]])
        loft_rings(H("exhaust"), c, rings, mat="hot_metal", bev=0.0); e = rings[-1]; m = Vector([sum(p[k] for p in e) / 28 for k in range(3)]); d = (m - Vector([sum(p[k] for p in rings[-2]) / 28 for k in range(3)])).normalized(); hole = [[tuple(m + (Vector(p) - m) * f2 + d * o) for p in e] for (f2, o) in ((.90, -.01), (.90, .006))]; loft_rings(H("exhaustdark"), c, hole, mat="dark", bev=0.0)
        [b.box((.012, .10, .045), (s * .803, dy + y, z + dz)) for y in (-1.75, -1.05) for z in (2.82,)]; [b.tube([(s * .80, dy + y, 2.70 + dz), (s * .92, dy + y, 2.66 + dz), (s * .92, dy + y + .20, 2.66 + dz), (s * .80, dy + y + .20, 2.70 + dz)], .012, 6) for y in (-1.5, .35, 1.1)]
        [box(H("grillplate"), c, (.02, .34, .20), (s * .775, dy + y, 2.86 + dz), mat="dark", bev=0.0) for y in (.55,)]; [b.box((.022, .33, .016), (s * .790, dy + .55, 2.78 + dz + .045 * k)) for k in range(5)]
    # the fan intake in the middle, on top
    lathe(H("fan"), c, [(dy - 1.42, 0), (dy - 1.42, .20), (dy - 1.36, .235), (dy - .9, .25), (dy - .2, .16), (dy - .1, 0)], 32, x=0, z=3.28 + dz, axis="Y", mat="vp", bev=0.0); lathe(H("fandark"), c, [(dy - 1.426, 0), (dy - 1.426, .185), (dy - 1.40, .185), (dy - 1.40, 0)], 28, x=0, z=3.28 + dz, axis="Y", mat="dark", bev=0.0); f = Bits(); [f.bar((0, dy - 1.43, 3.28 + dz), (.18 * math.cos(a), dy - 1.43, 3.28 + dz + .18 * math.sin(a)), .035, .006) for a in [2 * math.pi * k / 9 for k in range(9)]]; f.done(H("fanblades"), c, "steel"); b.done(H("deckbits"), c, "vpd"); lathe(H("mast"), c, [(3.05 + dz, 0), (3.05 + dz, .30), (3.24 + dz, .24), (3.50 + dz, .19), (3.50 + dz, 0)], 30, x=0, z=dy, axis="Z", mat="steel", bev=0.0)

def flare_box(c, H, p, side, rows=4, cols_=8, face=(1, 0, 0)):
    x, y, z = p; box(H("boxy"), c, (.09, .10 + .065 * cols_, .08 + .065 * rows), (x, y, z), mat="vpd", bev=.008); b = Bits(); [b.cyl((x + side * .044, y + (i - (cols_ - 1) / 2) * .065, z + (j - (rows - 1) / 2) * .065), (x + side * .056, y + (i - (cols_ - 1) / 2) * .065, z + (j - (rows - 1) / 2) * .065), .024, 10) for i in range(cols_) for j in range(rows)]; b.done(H("flares"), c, "alu")

def swept_fin(c, N, y0, z0, y1, z1, ch0, ch1, th0=.30, th1=.13, cant=0.0, mat="vp"):
    rings = []
    for k in range(13): f = k / 12; ch = ch0 * (1 - f) + ch1 * f; th = th0 * (1 - f) + th1 * f; rings.append([(h + cant * f, y0 * (1 - f) + y1 * f + cc, z0 + (z1 - z0) * f) for (cc, h) in foil(ch, th / ch, 40)])
    return loft_rings(N("fin"), c, rings, mat=mat, bev=0.0)
def stabil(c, N, span, y, z, ch, tipch, dih=0.0, mat="vp"):
    rings = []
    for k in range(11): x = -span + 2 * span * k / 10; f = abs(x) / span; cc_ = ch * (1 - f) + tipch * f; rings.append([(x, y + (ch - cc_) * .6 + cc, z + dih * f + h) for (cc, h) in foil(cc_, .12, 28)])
    loft_rings(N("stab"), c, rings, mat=mat, bev=0.0)
def cab_panel(c, C, x, y, z, w=.74, screens=2):
    box(C("panelbox"), c, (w, .09, .46), (x, y, z), mat="polymer", bev=.012, rot=(R(-14), 0, 0)); box(C("coaming"), c, (w + .04, .26, .04), (x, y - .06, z + .25), mat="polymer", bev=.012); k = w / (screens + .4); [box(C("mfd"), c, (.20, .012, .17), (x + (i - (screens - 1) / 2) * k, y + .052, z + .06), mat="screenoff", bev=0.0, rot=(R(-14), 0, 0)) for i in range(screens)]; b = Bits(); [b.cyl((x + (i - 5) * w * .085, y + .078, z - .10 - .06 * j), (x + (i - 5) * w * .085, y + .090, z - .10 - .06 * j), .012, 8) for i in range(11) for j in range(2)]; [b.cyl((x + (i - (screens - 1) / 2) * k + k / 2, y + .05, z + .06), (x + (i - (screens - 1) / 2) * k + k / 2, y + .062, z + .06), .040, 16) for i in range(screens - 1)]; b.done(C("gauges"), c, "steel")

def run_apache(bake, size, do_prev=True, S=S_DEFAULT):
    HARD.clear(); HARD.update(AIR_HARD); c = coll("TLN_Apache"); clear_coll(c); build_apache(c); clean_tools(c)
    piv = {"RotorMain": {"pos": (0, 0, 3.62), "axis": (0, 0, 1), "kind": "spin", "radius": 7.30}, "RotorTail": {"pos": (.42, 8.32, 3.42), "axis": (1, 0, 0), "kind": "spin", "radius": 1.40}, "TurretYaw": {"pos": APG["yaw"], "axis": (0, 0, 1), "kind": "yaw"}, "TurretGun": {"pos": APG["gun"], "axis": (1, 0, 0), "kind": "pitch"}}
    for n in range(8): s = 1 if n < 4 else -1; k = n % 4; piv["Missile%d" % (n + 1)] = {"pos": (s * 2.12 + (-1, 1, -1, 1)[k] * .19, .60, 1.05 + (-1, -1, 1, 1)[k] * .26), "kind": "missile"}
    anc = {"Muzzle": {"pos": APG["muzzle"]}, "Rocket1": {"pos": (1.45, -.20, 1.10)}, "Rocket2": {"pos": (-1.45, -.20, 1.10)}, "Pilot": {"pos": (0, -2.42, 1.68)}, "Gunner": {"pos": (0, -4.12, 1.38)}, "Eye": {"pos": (0, -5.9, 1.25)}, "NavPort": {"pos": (2.60, .22, 1.60)}, "NavStbd": {"pos": (-2.60, .22, 1.60)}, "TailLight": {"pos": (0, 8.85, 4.05), "look": (0, 1, 0)}, "HeadL": {"pos": (0, -3.2, .68), "look": (0, -.7, -.7)}}
    info, out = finish_afv(c, "TLN_Apache", piv, lambda c_, v, p: [], anc, size, bake, S)
    return info, (shots_a(c, "TLN_Apache") if do_prev else [])


# ================================================================================================ HIND (Iron Pact)
HN = [(-5.98, 1.00, 1.24, .13, 1.12, 2.3, 2.3), (-5.80, .86, 1.40, .30, 1.13, 2.4, 2.4), (-5.45, .74, 1.54, .43, 1.15, 2.6, 2.7), (-5.0, .68, 1.64, .51, 1.17, 2.9, 3), (-4.4, .64, 1.74, .56, 1.2, 3.1, 3.2), (-3.6, .61, 1.90, .61, 1.24, 3.2, 3.4), (-2.9, .59, 2.24, .68, 1.32, 3.3, 3.6), (-2.3, .57, 2.60, .79, 1.44, 3.5, 3.8), (-1.4, .56, 2.72, .86, 1.5, 3.7, 4), (0, .56, 2.74, .87, 1.52, 3.7, 4), (1.4, .62, 2.72, .84, 1.55, 3.6, 3.8), (2.4, .92, 2.62, .70, 1.66, 3.1, 3.2), (3.3, 1.30, 2.46, .52, 1.82, 2.6, 2.7), (4.5, 1.52, 2.36, .40, 1.9, 2.3, 2.4), (6.5, 1.68, 2.28, .32, 1.96, 2.2, 2.2), (8.6, 1.80, 2.22, .24, 2.01, 2.2, 2.2), (9.9, 1.86, 2.18, .17, 2.02, 2.2, 2.2)]
HIG = dict(yaw=(0, -4.72, .66), gun=(0, -4.72, .46), muzzle=(0, -6.28, .46), hub=(0, 0, 3.98), tail=(.36, 10.42, 3.84))
def hind_wing(c, H, A, s):
    X0, X1 = .70, 3.02; zz = lambda x: 2.16 - .52 * (x - X0) / (X1 - X0); rings = []
    for k in range(9): f = k / 8; x = s * (X0 + (X1 - X0) * f); ch = 1.55 - .42 * f; rings.append([(x, -.42 + .22 * f + cc, zz(abs(x)) + h) for (cc, h) in foil(ch, .13, 32)])
    loft_rings(H("wing"), c, rings, mat="vp", bev=0.0); prism(H("wingplate"), c, rpoly([(-.30, 1.74, .05), (.98, 1.74, .05), (.80, 1.06, .05), (-.20, 1.06, .05)], 4), .07, x=s * 3.03, mat="vp", bev=.012); lamp(c, H, (s * 3.075, -.18, 1.66), .034, (0, -1, 0), "lensr" if s > 0 else "lensg")
    pylon_(c, A, zz(1.55), (s * 1.55, .30, 1.60), 1.0); rocket_pod(c, A, (s * 1.55, .22, 1.31), L=1.75, r=.255, n=(1, 7, 12)); pylon_(c, A, zz(2.35), (s * 2.35, .32, 1.46), .92); rocket_pod(c, A, (s * 2.35, .22, 1.17), L=1.75, r=.255, n=(1, 7, 12)); first = 1 if s > 0 else 5; b = Bits(); b.box((.09, .95, .07), (s * 3.03, .30, 1.03)); [b.box((.34, .07, .05), (s * 3.03, .30 + d, z)) for d in (-.32, .34) for z in (1.02,)]; b.done(A("rail"), c, "vpd", .006)
    # launch tubes: two and two, the missiles look out of them
    for i, (dx, mz) in enumerate(((-.115, .88), (.115, .88), (-.115, 1.13 + .02), (.115, 1.13 + .02))):
        x = s * (3.03 + (dx if i < 2 else dx * 1.35)); y0, y1 = -.75, 1.12; revolve(A("tube"), c, [(y0, .078), (y0, .098), (y0 + .06, .098), (y0 + .07, .090), (y1 - .07, .090), (y1 - .06, .098), (y1, .098), (y1, .078)], 26, x=x, z=mz, axis="Y", mat="olive", bev=0.0); lathe(A("tubeend"), c, [(y1 - .03, 0), (y1 - .03, .08), (y1 - .01, .08), (y1 - .01, 0)], 20, x=x, z=mz, axis="Y", mat="dark", bev=0.0); N = lambda w, n=first + i: nm("Missile%d" % n, "Arms", w); lathe(N("body"), c, [(y0 - .16, 0), (y0 - .12, .022), (y0 - .02, .050), (y0 + .10, .068), (y0 + .16, .072), (y1 - .06, .072), (y1 - .06, 0)], 24, x=x, z=mz, axis="Y", mat="missile", bev=0.0); q = Bits(); q.cyl((x, y0 + .02, mz), (x, y0 + .04, mz), .063, 22); q.done(N("bands"), c, "tipy")

def build_hind(c):
    H = lambda w: nm("Body", "Hull", w); C = lambda w: nm("Body", "Cabin", w); A = lambda w: nm("Body", "Arms", w); T = lambda w: nm("TurretYaw", "Arms", w); G = lambda w: nm("TurretGun", "Arms", w)
    hull = loft_rings(H("skin"), c, stations(HN, -5.98, 9.9, .13, 52), mat="vp", bev=0.0)
    cut(hull, loft_rings("tCav", c, [se_ring(y, *at_station(HN, y), n=48, inset=.055) for y in np.arange(-2.28, 1.51, .125)], mat="interior", bev=0.0)); cut(hull, prism("tC1", c, [(-4.98, 1.05), (-3.98, 1.05), (-3.98, 2.8), (-4.98, 2.8)], .76, mat="interior", bev=0.0)); cut(hull, prism("tC2", c, [(-3.62, 1.42), (-2.56, 1.42), (-2.56, 3.2), (-3.62, 3.2)], .90, mat="interior", bev=0.0))
    # two blown canopies with flat armoured windscreens
    dome(c, "Body", [(-5.26, 1.56, 1.60, .30, 2.6), (-4.86, 1.62, 2.12, .40, 3.0), (-4.70, 1.64, 2.24, .445, 2.6), (-4.45, 1.67, 2.32, .475, 2.4), (-4.15, 1.72, 2.33, .490, 2.4), (-3.86, 1.78, 2.28, .50, 2.4)], (1, 5), ((5, 0, 1), (11, 0, 1)))
    dome(c, "Body", [(-3.92, 1.80, 2.02, .46, 2.8), (-3.52, 1.88, 2.66, .47, 3.0), (-3.36, 1.92, 2.80, .515, 2.6), (-3.10, 2.00, 2.88, .545, 2.4), (-2.80, 2.12, 2.88, .560, 2.4), (-2.52, 2.26, 2.82, .570, 2.4)], (1, 5), ((5, 0, 1), (11, 0, 1)))
    loft_rings(H("canback"), c, [se_ring(y, zb, zt, hw, zb + .30, 2.6, 3, n=40) for (y, zb, zt, hw) in ((-2.54, 2.0, 2.85, .585), (-2.35, 2.05, 2.86, .62), (-2.1, 2.1, 2.84, .68), (-1.8, 2.15, 2.80, .72))], mat="vp", bev=0.0); loft_rings(H("canback"), c, [se_ring(y, 1.60, zt, hw, 1.78, 2.6, 3, n=40) for (y, zt, hw) in ((-3.88, 2.30, .515), (-3.78, 2.16, .53), (-3.70, 1.98, .55))], mat="vp", bev=0.0)
    for s in (-1, 1): # armour slabs over the crew, the cabin door in two halves, windows, vents
        P, N = patch(HN, [(-4.95, .98), (-4.02, .98), (-4.02, 1.56), (-4.95, 1.50)], "yz", s, rnd=.06); sheet(H("slab"), c, P, N, -.01, .030, "vp", .006); P, N = patch(HN, [(-3.78, .98), (-2.72, .98), (-2.72, 1.80), (-3.78, 1.70)], "yz", s, rnd=.06); sheet(H("slab"), c, P, N, -.01, .030, "vp", .006); rivets(c, H, HN, [(y, z) for y in np.linspace(-4.88, -4.10, 7) for z in (1.03, 1.46)] + [(y, z) for y in np.linspace(-3.70, -2.80, 8) for z in (1.03, 1.67)], s, r=.011)
        for y in (-1.98, -1.36, -.74): pane(c, "Body", hull, HN, [(y - .21, 1.74), (y + .21, 1.74), (y + .21, 2.14), (y - .21, 2.14)], side=s, rnd=.34, r=.018)
        seam(c, H, HN, [(-1.68, .72), (-.40, .72), (-.40, 2.30), (-1.68, 2.30)], s, r=.009); seam(c, H, HN, [(-1.68, 1.58), (-.40, 1.58)], s, r=.009, closed=False); b = Bits(); [b.box((.05, .16, .035), (s * (skin_x(HN, y, z) + .012), y, z)) for (y, z) in ((-.55, 1.70), (-.55, 1.44), (-1.52, 2.26), (-.60, 2.26), (-1.52, .78), (-.60, .78))]; b.done(H("latch"), c, "steel"); seam(c, H, HN, [(1.55, 1.2), (2.35, 1.25), (2.35, 2.0), (1.55, 2.0)], s); seam(c, H, HN, [(.35, .85), (1.25, .85), (1.25, 1.45), (.35, 1.45)], s)
        hind_wing(c, H, A, s); rivets(c, H, HN, [(y, z) for y in np.linspace(3.0, 9.2, 32) for z in (2.0,)], s, r=.008); rivets(c, H, HN, [(y, z) for y in np.linspace(-2.2, 1.4, 22) for z in (.70, 2.40)], s, r=.008)
        # main leg and wheel
        b = Bits(); b.tube([(s * .72, 1.35, .98), (s * 1.10, 1.22, .86), (s * 1.36, 1.10, .50), (s * 1.40, 1.08, .40)], .060, 14); b.cyl((s * 1.40, 1.08, .40), (s * 1.48, 1.08, .40), .075, 16); b.cyl((s * .74, .80, 1.10), (s * 1.34, 1.06, .60), .036, 12); b.done(H("leg"), c, "vpd"); b = Bits(); b.cyl((s * 1.36, 1.10, .52), (s * 1.20, 1.18, .78), .042, 12); b.done(H("piston"), c, "steel"); air_wheel(c, H, (s * 1.60, 1.08, .40), .40, .25); flare_box(c, H, (s * (skin_x(HN, 4.2, 1.92) + .035), 4.2, 1.92), s, 4, 8); P, N = patch(HN, [(.55, .62), (1.7, .72), (1.7, 1.18), (.55, 1.10)], "yz", s, rnd=.1); sheet(H("geardoor"), c, P, N, -.01, .010, "vpd", 0.0)
    ringseam(c, H, HN, (-2.45, 1.48, 2.6, 3.9, 5.2, 6.5, 7.8)); tv3_deck(c, H)
    # nose: guidance pod, sight box, air data boom, nose wheels, antennas
    lathe(H("guide"), c, [(-5.55, 0), (-5.54, .05), (-5.48, .09), (-5.38, .115), (-5.0, .115), (-4.9, .06), (-4.88, 0)], 26, x=.33, z=.62, axis="Y", mat="vp", bev=0.0); revolve(H("guideband"), c, [(-5.39, .112), (-5.39, .122), (-5.36, .122), (-5.36, .112)], 26, x=.33, z=.62, axis="Y", mat="vpd", bev=0.0); prism(H("guidefoot"), c, [(-5.30, .62), (-5.0, .62), (-4.98, .82), (-5.32, .82)], .05, x=.33, mat="vpd", bev=.006); box(H("sightbox"), c, (.30, .62, .30), (-.33, -5.16, .64), mat="vp", bev=.04); box(H("sightlens"), c, (.19, .014, .15), (-.33, -5.476, .65), mat="lens", bev=0.0); b = Bits(); [b.box((.24, .03, .022), (-.33, -5.475, .65 + d)) for d in (-.09, .09)]; b.done(H("sightlip"), c, "vpd")
    b = Bits(); b.tube([(-.36, -5.05, 1.55), (-.42, -5.45, 1.58), (-.42, -6.75, 1.52)], .021, 10); b.cyl((-.42, -6.95, 1.51), (-.42, -6.75, 1.52), .012, 8); [b.bar((-.42 + x0, -6.50, 1.53 + z0), (-.42 - x0, -6.50, 1.53 - z0), .06, .004) for (x0, z0) in ((.09, 0), (0, .09))]; b.done(H("airboom"), c, "steel"); b = Bits(); b.tube([(0, -3.30, .72), (0, -3.42, .50), (0, -3.44, .24)], .050, 12); b.cyl((-.17, -3.44, .24), (.17, -3.44, .24), .035, 12); b.done(H("leg"), c, "vpd"); twin_wheel(c, H, (0, -3.44, .24), .24, .12, .13); lamp(c, H, (0, -2.75, .55), .11, (0, -.5, -1)); prism(H("ant"), c, [(3.1, 2.44), (3.6, 2.40), (3.52, 2.78), (3.36, 2.78)], .022, mat="dark", bev=.002); prism(H("ant"), c, [(2.6, .98), (3.0, 1.12), (2.90, .74), (2.78, .74)], .022, mat="dark", bev=.002); b = Bits(); [b.cyl((.0, 4.0 + .1, 2.38), (.0, 4.1, 2.58), .010, 6)]; b.tube([(0, 4.1, 2.58), (0, 8.9, 2.95)], .005, 5); b.done(H("wire"), c, "steel"); lathe(H("beacon"), c, [(2.28, 0), (2.28, .06), (2.36, .055), (2.40, 0)], 18, x=0, z=5.9, axis="Z", mat="lensr", bev=0.0)
    # tail
    swept_fin(c, H, 8.25, 1.96, 10.12, 4.12, 1.72, .86, .30, .14); stabil(c, H, 1.62, 8.05, 2.02, .98, .74); tx, ty, tz = HIG["tail"]; lathe(H("gearbox"), c, [(-.12, 0), (-.12, .13), (.02, .19), (.20, .17), (.27, .09), (.27, 0)], 28, x=ty, z=tz, axis="X", mat="vp", bev=0.0); b = Bits(); b.tube([(0, 9.25, 1.90), (0, 9.62, 1.42), (0, 9.86, 1.30)], .034, 10); b.done(H("skid"), c, "vpd"); lamp(c, H, (0, 11.0, 4.02), .032, (0, 1, .1), "lens")
    # ------------------------------------------------------------ inside
    for (y, z) in ((-4.38, 1.34), (-3.02, 1.74)): pilot_seat(c, C, 0, y, z, w=.44); cab_panel(c, C, 0, y - .50, z + .06, .60 if y < -4 else .72); [box(C("console"), c, (.12, .75, .18), (s * .34, y - .02, z - .02), mat="polymer", bev=.010) for s in (-1, 1)]
    box(C("floor"), c, (.80, 1.12, .03), (0, -4.55, 1.065), mat="deck", bev=0.0); box(C("floor"), c, (.92, 1.14, .03), (0, -3.14, 1.435), mat="deck", bev=0.0); box(C("floor"), c, (1.62, 3.70, .04), (0, -.40, .72), mat="deck", bev=0.0); box(C("bench"), c, (.62, 2.9, .07), (0, -.35, 1.12), mat="seat2", bev=.02); box(C("benchback"), c, (.07, 2.9, .62), (0, -.35, 1.50), mat="seat2", bev=.02); b = Bits(); [b.cyl((s * .26, y, .74), (s * .26, y, 1.10), .018, 8) for s in (-1, 1) for y in np.linspace(-1.7, 1.0, 5)]; b.tube([(0, -1.8, 1.10), (0, -1.8, 2.5)], .018, 8); b.tube([(0, 1.1, 1.10), (0, 1.1, 2.5)], .018, 8); b.tube([(0, -1.8, 1.84), (0, 1.1, 1.84)], .018, 8); b.done(C("benchframe"), c, "steel"); b = Bits(); [b.bar((s * .04, y, 1.78), (s * .30, y, 1.17), .045, .006) for s in (-1, 1) for y in np.linspace(-1.55, .85, 8)]; b.done(C("belts"), c, "strap"); [bag(c, C, (s * .55, 1.12, .86), (.34, .30, .24), 0, mat="olive", straps=1) for s in (-1, 1)]
    # ------------------------------------------------------------ the twin 23 mm under the nose
    yx, yy, yz = HIG["yaw"]; gz = HIG["gun"][2]; lathe(T("ring"), c, [(yz - .10, 0), (yz - .10, .25), (yz - .02, .29), (yz + .06, .29), (yz + .06, 0)], 32, x=0, z=yy, axis="Z", mat="vpd", bev=.004); [prism(T("cheek"), c, rpoly([(yy - .20, yz - .06, .03), (yy + .20, yz - .06, .03), (yy + .15, gz - .10, .06), (yy - .15, gz - .10, .06)], 4), .05, x=s * .20, mat="vp", bev=.010) for s in (-1, 1)]; b = Bits(); b.cyl((-.24, yy, gz), (.24, yy, gz), .055, 18); b.done(T("trunnion"), c, "steel"); prism(G("cradle"), c, rpoly([(yy - .34, gz - .10, .04), (yy + .26, gz - .10, .05), (yy + .26, gz + .10, .05), (yy - .34, gz + .10, .04)], 4), .30, x=0, mat="vpd", bev=.012)
    for s in (-1, 1): lathe(G("barrel"), c, [(yy - .33, 0), (yy - .33, .044), (yy - .62, .040), (yy - .64, .027), (yy - 1.40, .023), (yy - 1.40, .036), (yy - 1.54, .036), (yy - 1.55, 0)], 20, x=s * .055, z=gz, axis="Y", mat="gunsteel", bev=0.0)
    b = Bits(); b.box((.20, .035, .06), (0, yy - .92, gz)); b.done(G("clamp"), c, "gunsteel", .004); b = Bits(); b.tube([(-.13, yy + .10, gz + .04), (-.25, yy + .16, gz + .12), (-.25, yy + .20, gz + .30)], .045, 10); b.done(G("feedarm"), c, "steel")
    main_rotor(c, HIG["hub"], 8.20, 5, .57, 1.10, tip=.05, sweep=0.0, a0=22, hubr=.33); tail_rotor(c, HIG["tail"], (1, 0, 0), 1.72, 3, .29)

def air_run(name, build, hub, rad, tail, taxis, trad, extra, anc):
    def run(bake, size, do_prev=True, S=S_DEFAULT):
        HARD.clear(); HARD.update(AIR_HARD); c = coll(name); clear_coll(c); got = build(c); clean_tools(c); piv = {"RotorMain": {"pos": hub, "axis": (0, 0, 1), "kind": "spin", "radius": rad}, "RotorTail": {"pos": tail, "axis": taxis, "kind": "spin", "radius": trad}}; piv.update(extra); an = dict(anc)
        if got: piv.update(got[0]); an.update(got[1])
        info, out = finish_afv(c, name, piv, lambda c_, v, p: [], an, size, bake, S); return info, (shots_a(c, name) if do_prev else [])
    return run
_hm = {"Missile%d" % (4 * (s < 0) + i + 1): {"pos": (s * (3.03 + (dx if i < 2 else dx * 1.35)), .18, mz), "kind": "missile"} for s in (1, -1) for i, (dx, mz) in enumerate(((-.115, .88), (.115, .88), (-.115, 1.15), (.115, 1.15)))}
run_hind = air_run("TLN_Hind", build_hind, HIG["hub"], 8.20, HIG["tail"], (1, 0, 0), 1.72, dict({"TurretYaw": {"pos": HIG["yaw"], "axis": (0, 0, 1), "kind": "yaw"}, "TurretGun": {"pos": HIG["gun"], "axis": (1, 0, 0), "kind": "pitch"}}, **_hm),
    dict({"Muzzle": {"pos": HIG["muzzle"]}, "Pilot": {"pos": (0, -3.02, 1.80)}, "Gunner": {"pos": (0, -4.38, 1.40)}, "Eye": {"pos": (-.33, -5.55, .65)}, "Rocket1": {"pos": (1.55, -.70, 1.31)}, "Rocket2": {"pos": (-1.55, -.70, 1.31)}, "Rocket3": {"pos": (2.35, -.70, 1.17)}, "Rocket4": {"pos": (-2.35, -.70, 1.17)}, "NavPort": {"pos": (3.075, -.2, 1.66)}, "NavStbd": {"pos": (-3.075, -.2, 1.66)}, "TailLight": {"pos": (0, 11.03, 4.02), "look": (0, 1, 0)}, "HeadL": {"pos": (0, -2.75, .52), "look": (0, -.7, -.7)}}, **{"Seat%d" % (i + 1): {"pos": ((1 if i % 2 == 0 else -1) * .30, -1.5 + (i // 2) * .80, 1.16), "look": ((1 if i % 2 == 0 else -1), 0, 0)} for i in range(8)}))


# ================================================================================================ HIP (Iron Pact transport)
MI = [(-5.62, 1.10, 1.66, .26, 1.36, 2.1, 2.1), (-5.50, .92, 1.92, .50, 1.40, 2.1, 2.2), (-5.25, .76, 2.18, .76, 1.44, 2.2, 2.3), (-4.9, .66, 2.40, .97, 1.48, 2.3, 2.5), (-4.4, .58, 2.56, 1.12, 1.5, 2.4, 2.7), (-3.8, .54, 2.64, 1.20, 1.5, 2.5, 2.9), (-2.8, .52, 2.68, 1.24, 1.5, 2.6, 3.1), (0, .52, 2.70, 1.25, 1.5, 2.6, 3.1), (2.0, .52, 2.70, 1.25, 1.5, 2.6, 3.1), (2.9, .62, 2.70, 1.20, 1.55, 2.6, 3), (3.8, .98, 2.68, 1.00, 1.75, 2.5, 2.7), (4.7, 1.48, 2.64, .72, 2.0, 2.4, 2.4), (5.5, 1.80, 2.58, .50, 2.16, 2.3, 2.3), (7.5, 2.00, 2.50, .35, 2.24, 2.2, 2.2), (9.8, 2.12, 2.44, .25, 2.28, 2.2, 2.2), (10.7, 2.16, 2.40, .18, 2.28, 2.2, 2.2)]
MIG = dict(hub=(0, 0, 3.98), tail=(.38, 11.02, 4.14), R=8.90)
def door_guns(c, dx=0.0, dy=0.0, dz=0.0):
    """the old six-barrel door guns, moved"""
    import re
    if "DG_PIV_X" not in globals():
        t = open(os.path.join(HERE, "turret_kit.py"), encoding="utf-8").read(); t = t[t.index("DG_ARM_Y, DG_ARM_Z"):t.index("def run_kestrelg(")]
        for x, y in (('"jgsdf_plain"', '"vpd"'), ('"Gun"', '"Arms"'), ('"anodized"', '"steel"')): t = t.replace(x, y)
        exec(compile(t, "guns", "exec"), globals())
    pv, an = {}, {}
    for side in (1, -1):
        pre = set(c.objects); a, b = globals()["build_minigun"](c, side); d = Vector((side * dx, dy, dz))
        for o in set(c.objects) - pre: o.location = o.location + d
        for (src, dst) in ((a, pv), (b, an)):
            for k, v in src.items(): v = dict(v); v["pos"] = tuple(Vector(v["pos"]) + d); dst[k] = v
    return pv, an

def build_hip(c):
    H = lambda w: nm("Body", "Hull", w); C = lambda w: nm("Body", "Cabin", w); A = lambda w: nm("Body", "Arms", w)
    hull = loft_rings(H("skin"), c, stations(MI, -5.62, 10.7, .13, 60), mat="vp", bev=0.0); cut(hull, loft_rings("tCav", c, [se_ring(y, *at_station(MI, y), n=56, inset=.055) for y in np.arange(-5.42, 3.21, .125)], mat="interior", bev=0.0))
    # the glass nose: two big front panes, side panes, four low ones
    S5 = (-5.62, -3.9)
    for s in (-1, 1):
        q = lambda L: [(s * x, z) for (x, z) in L]; pane(c, "Body", hull, MI, q([(.035, 1.62), (.52, 1.60), (.60, 2.10), (.035, 2.20)]), "xz", rnd=.10, r=.018, mat="vp", span=S5, n=(10, 10)); pane(c, "Body", hull, MI, q([(.58, 1.60), (.88, 1.60), (.86, 2.02), (.665, 2.09)]), "xz", rnd=.10, r=.018, mat="vp", span=S5); pane(c, "Body", hull, MI, q([(.05, .98), (.40, 1.02), (.46, 1.36), (.05, 1.36)]), "xz", rnd=.16, r=.016, mat="vp", span=S5); pane(c, "Body", hull, MI, q([(.47, 1.05), (.74, 1.10), (.80, 1.36), (.53, 1.36)]), "xz", rnd=.16, r=.016, mat="vp", span=S5)
        pane(c, "Body", hull, MI, [(-4.80, 1.62), (-4.08, 1.62), (-4.08, 2.20), (-4.66, 2.14)], side=s, rnd=.14, r=.020, mat="vp"); pane(c, "Body", hull, MI, [(.10, 2.44), (.40, 2.40), (.40, 2.50), (.10, 2.52)] if False else [(-4.74, 1.02), (-4.30, 1.00), (-4.30, 1.32), (-4.74, 1.32)], side=s, rnd=.2, r=.014)
        for y in ((-1.02, -.18, .66, 1.50) if s > 0 else (-1.86, -1.02, -.18, .66, 1.50)): port(c, "Body", hull, MI, y, 1.74, .215, s, r=.020, mat="vp")
        port(c, "Body", hull, MI, 2.35, 1.80, .17, s, r=.018, mat="vp")
        P, N = patch(MI, [(-4.62, .74), (-3.98, .72), (-3.98, 1.52), (-4.62, 1.52)], "yz", s, rnd=.08); sheet(H("slab"), c, P, N, -.01, .026, "vp", .006); rivets(c, H, MI, [(y, z) for y in np.linspace(-4.55, -4.05, 5) for z in (.80, 1.44)], s, r=.011)
    # left: the door slid open; right: the gunner's window without glass
    DR = [(-3.72, .70), (-2.86, .70), (-2.86, 2.16), (-3.72, 2.16)]; P, N = patch(MI, DR, "yz", 1, (10, 14), .12); cut(hull, sheet("tDoor", c, P, N, -.30, .10, "interior")); b = Bits(); L = rim_of(P, N, 0); b.tube(L + [L[0]], .022, 8); b.done(H("doorframe"), c, "vp")
    P, N = patch(MI, [(y + 1.00, z) for (y, z) in DR], "yz", 1, (10, 14), .12); sheet(H("slidedoor"), c, P, N, .045, .085, "vp", .005); P, N = patch(MI, [(-2.44, 1.50), (-2.14, 1.50), (-2.14, 1.98), (-2.44, 1.98)], "yz", 1, rnd=1.0); sheet(H("doorglass"), c, P, N, .084, .090, "lens"); b = Bits(); L = rim_of(P, N, .088); b.tube(L + [L[0]], .016, 7); b.done(H("doorrim"), c, "vpd"); seam(c, H, MI, [(-3.85, .66), (-1.78, .66)], 1, r=.020, closed=False, mat="steel", what="track"); seam(c, H, MI, [(-3.85, 2.21), (-1.78, 2.21)], 1, r=.020, closed=False, mat="steel", what="track")
    pane(c, "Body", hull, MI, [(-3.62, 1.32), (-2.92, 1.32), (-2.92, 2.10), (-3.62, 2.10)], side=-1, rnd=.12, r=.022, mat="vp", glass=False, depth=.30); seam(c, H, MI, [(-3.72, .70), (-2.82, .70), (-2.82, 2.18), (-3.72, 2.18)], -1, r=.009)
    ringseam(c, H, MI, (-3.95, -2.75, -1.45, -.15, 1.15, 2.05, 2.72, 5.0, 6.4, 7.8, 9.2)); b = Bits(); L = [skin(MI, y, -math.pi / 2) for y in np.linspace(2.72, 5.0, 16)]; b.tube(L, .008, 5); b.done(H("clamseam"), c, "vpd"); [seam(c, H, MI, [(2.80, 1.55), (4.1, 1.95)], s, r=.007, closed=False) for s in (-1, 1)]; b = Bits(); [b.box((.05, .16, .05), (s * (skin_x(MI, 2.72, z) + .012), 2.72, z)) for s in (-1, 1) for z in (1.0, 1.6, 2.2)]; b.done(H("hinge"), c, "vpd", .006)
    for s in (-1, 1): rivets(c, H, MI, [(y, z) for y in np.linspace(-2.6, 2.5, 34) for z in (.66, 2.36)], s, r=.008); rivets(c, H, MI, [(y, 2.26) for y in np.linspace(5.2, 10.2, 30)], s, r=.008)
    tv3_deck(c, H)
    # the two tanks on the sides, heater in front of the right one
    for s in (-1, 1):
        TK = [(-1.62, -.16, .16, .14, 0, 2.1, 2.1), (-1.50, -.34, .34, .26, 0, 2.2, 2.2), (-1.25, -.46, .46, .33, 0, 2.4, 2.4), (1.15, -.46, .46, .33, 0, 2.4, 2.4), (1.42, -.34, .34, .25, 0, 2.2, 2.2), (1.55, -.15, .15, .13, 0, 2.1, 2.1)]; loft_rings(H("tank"), c, [[(x + s * 1.52, y, z + 1.10) for (x, y, z) in rr] for rr in stations(TK, -1.62, 1.55, .11, 36)], mat="vp", bev=0.0); b = Bits()
        for y in (-.85, .75): b.tube([(s * 1.20, y, 1.62), (s * 1.40, y, 1.585), (s * 1.62, y, 1.585), (s * 1.86, y, 1.40), (s * 1.868, y, 1.1), (s * 1.82, y, .78), (s * 1.55, y, .632), (s * 1.18, y, .70)], .018, 8)
        b.cyl((s * 1.52, -.05, 1.56), (s * 1.52, -.05, 1.59), .07, 16); b.done(H("tankband"), c, "vpd")
        # the frame that carries the rockets, over the tank
        b = Bits(); b.tube([(s * 1.12, -.55, 2.10), (s * 2.42, -.55, 1.86)], .050, 12); b.tube([(s * 1.12, .55, 2.10), (s * 2.42, .55, 1.86)], .050, 12); b.tube([(s * 2.42, -.80, 1.86), (s * 2.42, .85, 1.86)], .055, 12); b.tube([(s * 1.16, -.55, 1.72), (s * 2.36, -.55, 1.84)], .034, 10); b.tube([(s * 1.16, .55, 1.72), (s * 2.36, .55, 1.84)], .034, 10); b.tube([(s * 1.12, -.55, 2.10), (s * 2.36, .55, 1.87)], .026, 10); b.done(A("frame"), c, "vp"); pylon_(c, A, 1.86, (s * 2.42, .02, 1.63), .80); rocket_pod(c, A, (s * 2.42, -.02, 1.35), L=1.75, r=.255, n=(1, 7, 12)); lamp(c, H, (s * 2.44, -.86, 1.86), .032, (0, -1, 0), "lensr" if s > 0 else "lensg")
        # main leg
        b = Bits(); b.tube([(s * 1.02, .98, .66), (s * 1.72, 1.36, .43)], .055, 14); b.tube([(s * 1.02, 1.85, .66), (s * 1.70, 1.42, .43)], .050, 14); b.cyl((s * 1.21, 1.42, 1.95), (s * 1.62, 1.40, .86), .055, 14); b.done(H("leg"), c, "vpd"); b = Bits(); b.cyl((s * 1.60, 1.40, .92), (s * 1.70, 1.39, .50), .036, 12); b.done(H("piston"), c, "steel"); air_wheel(c, H, (s * 1.88, 1.38, .43), .43, .27); flare_box(c, H, (s * (skin_x(MI, 6.0, 2.20) + .035), 6.0, 2.20), s, 4, 8)
    lathe(H("heater"), c, [(-2.35, 0), (-2.35, .13), (-2.28, .17), (-1.62, .19), (-1.50, .14), (-1.50, 0)], 28, x=-1.44, z=1.32, axis="Y", mat="vp", bev=0.0); lathe(H("heaterin"), c, [(-2.356, 0), (-2.356, .11), (-2.34, .11), (-2.34, 0)], 24, x=-1.44, z=1.32, axis="Y", mat="dark", bev=0.0)
    # nose wheels, eye under the nose, lamp, air data tubes, wipers, antennas
    b = Bits(); b.tube([(0, -4.05, .60), (0, -4.10, .32)], .060, 12); b.tube([(0, -3.55, .60), (0, -4.06, .36)], .032, 10); b.cyl((-.20, -4.10, .30), (.20, -4.10, .30), .040, 12); b.done(H("leg"), c, "vpd"); twin_wheel(c, H, (0, -4.10, .30), .30, .15, .16); lathe(H("eyeneck"), c, [(.80, 0), (.80, .09), (.66, .10), (.66, 0)], 20, x=.0, z=-5.0, axis="Z", mat="vpd", bev=0.0); lathe(H("eyeball"), c, [(.68, 0), (.68, .13), (.62, .17), (.52, .175), (.42, .14), (.36, .07), (.355, 0)], 32, x=0, z=-5.0, axis="Z", mat="vp", bev=0.0); box(H("eyelens"), c, (.15, .02, .13), (0, -5.165, .53), mat="lens", bev=0.0); lamp(c, H, (.0, -2.9, .50), .12, (0, -.5, -1))
    b = Bits(); [(b.tube([(s * .30, -5.18, 2.22), (s * .36, -5.45, 2.30), (s * .36, -5.95, 2.30)], .014, 8), b.tube([(s * .20, -5.52, 1.72), (s * .34, -5.40, 2.02)], .008, 6)) for s in (-1, 1)]; b.done(H("probes"), c, "steel"); prism(H("ant"), c, [(4.0, 2.66), (4.4, 2.64), (4.32, 3.00), (4.18, 3.00)], .022, mat="dark", bev=.002); prism(H("ant"), c, [(-1.9, .54), (-1.5, .54), (-1.60, .28), (-1.72, .28)], .022, mat="dark", bev=.002); b = Bits(); b.cyl((0, 4.9, 2.62), (0, 4.9, 2.82), .010, 6); b.tube([(0, 4.9, 2.82), (0, 9.8, 3.0)], .005, 5); b.done(H("wire"), c, "steel"); lathe(H("beacon"), c, [(2.44, 0), (2.44, .06), (2.52, .055), (2.56, 0)], 18, x=0, z=7.0, axis="Z", mat="lensr", bev=0.0)
    swept_fin(c, H, 9.35, 2.22, 10.75, 4.42, 1.55, .84, .30, .14); stabil(c, H, 1.38, 8.55, 2.28, .82, .66); tx, ty, tz = MIG["tail"]; lathe(H("gearbox"), c, [(-.12, 0), (-.12, .13), (.02, .19), (.22, .17), (.29, .09), (.29, 0)], 28, x=ty, z=tz, axis="X", mat="vp", bev=0.0); b = Bits(); b.tube([(0, 9.55, 2.18), (0, 10.0, 1.60), (0, 10.28, 1.46)], .036, 10); b.tube([(0, 10.3, 2.2), (0, 10.0, 1.62)], .022, 8); b.done(H("skid"), c, "vpd"); lamp(c, H, (0, 11.62, 4.30), .032, (0, 1, .1), "lens")
    # ------------------------------------------------------------ inside
    box(C("floor"), c, (1.90, 7.2, .04), (0, -.35, .74), mat="deck", bev=0.0); box(C("floor"), c, (1.50, 1.0, .04), (0, -4.35, .86), mat="deck", bev=0.0); [box(C("bulk"), c, (.38, .04, 1.32), (s * .74, -3.86, 1.48), mat="interior", bev=.006) for s in (-1, 1)]
    for s in (-1, 1): pilot_seat(c, C, s * .50, -4.30, 1.22); cab_panel(c, C, s * .42, -4.98, 1.32, .66)
    box(C("console"), c, (.26, .95, .30), (0, -4.45, 1.02), mat="polymer", bev=.015); box(C("overhead"), c, (.60, .60, .08), (0, -4.45, 2.36), mat="polymer", bev=.012); b = Bits(); [b.cyl((x, y, 2.32), (x, y, 2.29), .012, 8) for x in np.linspace(-.24, .24, 7) for y in (-4.62, -4.45, -4.28)]; b.done(C("knobs"), c, "steel")
    for s in (-1, 1):
        y0 = -2.35 if s < 0 else -1.60; box(C("bench"), c, (.40, 1.95 - y0, .05), (s * .92, (y0 + 1.95) / 2, 1.16), mat="seat2", bev=.016); box(C("benchback"), c, (.04, 1.95 - y0, .50), (s * 1.135, (y0 + 1.95) / 2, 1.44), mat="seat2", bev=.012); b = Bits(); [b.cyl((s * .76, y, .76), (s * .76, y, 1.14), .016, 8) for y in np.linspace(y0 + .1, 1.85, 6)]; b.tube([(s * .74, y0, 1.15), (s * .74, 1.95, 1.15)], .016, 8); b.done(C("benchframe"), c, "steel"); b = Bits(); [b.bar((s * 1.10, y, 1.64), (s * .82, y, 1.20), .045, .006) for y in np.linspace(y0 + .25, 1.70, 7)]; b.done(C("belts"), c, "strap")
    b = Bits(); [b.tube([p + Vector((0, 0, 0)) for p in [skin(MI, y, a) * 1.0 + (Vector((0, y, 1.5)) - skin(MI, y, a)) * .055 for a in np.linspace(-.3, math.pi + .3, 24)]], .022, 6) for y in np.linspace(-2.7, 2.7, 8)]; b.done(C("ribs"), c, "interior"); b = Bits(); b.tube([(.30, -3.6, 2.38), (.30, 2.6, 2.38)], .012, 6); b.done(C("rail"), c, "steel"); [bag(c, C, (.0, y, .92), (.62, .46, .30), 0, mat="olive", straps=2) for y in (2.45, 2.95)]
    main_rotor(c, MIG["hub"], MIG["R"], 5, .54, 1.10, tip=.05, sweep=0.0, a0=22, hubr=.33); tail_rotor(c, MIG["tail"], (1, 0, 0), 1.75, 3, .27); return door_guns(c, .13, 1.18, -.02)
run_hip = air_run("TLN_Hip", build_hip, MIG["hub"], MIG["R"], MIG["tail"], (1, 0, 0), 1.75, {},
    dict({"Pilot": {"pos": (-.50, -4.30, 1.28)}, "CoPilot": {"pos": (.50, -4.30, 1.28)}, "Gunner1": {"pos": (.62, -3.05, 1.10), "look": (1, 0, 0)}, "Gunner2": {"pos": (-.62, -3.05, 1.10), "look": (-1, 0, 0)}, "Rocket1": {"pos": (2.42, -.95, 1.35)}, "Rocket2": {"pos": (-2.42, -.95, 1.35)}, "Eye": {"pos": (0, -5.2, .53)}, "NavPort": {"pos": (2.44, -.9, 1.86)}, "NavStbd": {"pos": (-2.44, -.9, 1.86)}, "TailLight": {"pos": (0, 11.65, 4.30), "look": (0, 1, 0)}, "HeadL": {"pos": (0, -2.9, .46), "look": (0, -.7, -.7)}},
         **{"Seat%d" % (i + 1): {"pos": ((-1 if i % 2 else 1) * .90, -1.25 + (i // 2) * .85, 1.20), "look": ((1 if i % 2 else -1), 0, 0)} for i in range(8)}))

# ================================================================================================ BLACK HAWK (Pacific Coalition transport): the old hull, no badges, wings with rockets
def build_hawk(c):
    A = lambda w: nm("Body", "Arms", w); H = lambda w: nm("Body", "Hull", w); C = lambda w: nm("Body", "Cabin", w)
    if "TOP_DONE" not in globals(): old_code("build_heli", "blade", swaps=(('"Gear"', '"Hull"'), ('win.append(prism("tFront", c, rpoly(fw, 5), 0.74, x=side * 0.43, mat="vp", bev=0.0))', 'pass'))); old_code("build_heli_details", "run_heli", swaps=(('"Gear"', '"Hull"'),)); globals()["TOP_DONE"] = 1
    MX, MY = globals()["build_heli"](c); globals()["build_heli_details"](c); globals()["build_heli_interior"](c)
    for o in list(c.objects):
        w = o.name.split(".")[0].split("__")
        if len(w) == 3 and w[2] in ("nav_port", "nav_stbd"): bpy.data.objects.remove(o, do_unlink=True); continue
        if len(w) == 3 and w[1] == "Cabin" and w[2] in ("pintle", "gunarm", "receiver", "topcover", "barrel", "gasblock", "flash", "spade", "ammocan", "chute") and abs(o.location.x) > .6 and -4.75 < o.location.y < -4.15: bpy.data.objects.remove(o, do_unlink=True)
    skn = next(o for o in c.objects if o.name.startswith("Body__Hull__skin")); [pane(c, "Body", skn, FUS, [(s * .055, 1.51), (s * .60, 1.47), (s * .74, 1.94), (s * .055, 2.12)], "xz", rnd=.12, r=.017, mat="vp", span=(-7.8, -5.4), n=(12, 12)) for s in (-1, 1)]
    for o in list(c.objects): # nothing of the inside may look out through the skin
        w = o.name.split(".")[0].split("__")
        if len(w) == 3 and w[1] == "Cabin" and w[2] in ("bulk", "glare", "panel", "overhead", "quilt", "ckfloor", "floor", "bezel", "mfd"):
            apply_all(o); cut_ = hull_solid("tIn", c, -7.42, .95, .05, mat="interior"); m = o.modifiers.new("b", 'BOOLEAN'); m.operation = 'INTERSECT'; m.object = cut_; m.solver = 'EXACT'; HQ["_apply"](o, m); bpy.data.objects.remove(cut_, do_unlink=True)
            if len(o.data.polygons) == 0: bpy.data.objects.remove(o, do_unlink=True)
    WY = -2.55
    for s in (-1, 1): # wings on the cabin roof, a pod outside, a tank inside
        rings = []
        for k in range(7): f = k / 6; x = s * (.98 + 1.86 * f); ch = 1.05 - .15 * f; rings.append([(x, WY - .55 + .06 * f + cc, 2.38 - .10 * f + h) for (cc, h) in foil(ch, .15, 28)])
        loft_rings(H("wing"), c, rings, mat="vp", bev=0.0); b = Bits(); b.tube([(s * 1.17, WY + .10, 1.30), (s * 2.05, WY + .02, 2.28)], .038, 12); b.tube([(s * 1.17, WY - .38, 1.62), (s * 2.02, WY - .28, 2.28)], .028, 12); b.done(H("wingstrut"), c, "vpd"); box(H("wingroot"), c, (.24, 1.15, .24), (s * 1.02, WY, 2.38), mat="vp", bev=.05); box(H("wingcap"), c, (.05, .92, .14), (s * 2.86, WY - .02, 2.28), mat="vp", bev=.03); lamp(c, H, (s * 2.89, WY - .40, 2.28), .03, (0, -1, 0), "lensr" if s > 0 else "lensg")
        pylon_(c, A, 2.29, (s * 2.52, WY, 2.05), .84); rocket_pod(c, A, (s * 2.52, WY - .02, 1.82), L=1.62, r=.215)
    main_rotor(c, (MX, MY, 3.62), 8.18, 4, .53, 1.05, tip=.07, sweep=.9, a0=45, hubr=.30); lathe(H("mast"), c, [(3.0, 0), (3.0, .26), (3.20, .19), (3.30, .17), (3.30, 0)], 28, x=MX, z=MY, axis="Z", mat="steel", bev=0.0); tail_rotor(c, (-.40, 7.98, 3.66), (-math.cos(R(20)), 0, math.sin(R(20))), 1.68, 4, .26, ringtip=False)
    pv, an = door_guns(c); pv["DoorL"] = {"pos": (1.21, -3.18, 1.50), "kind": "slide", "travel": (0, 1.95, 0)}; pv["DoorR"] = {"pos": (-1.21, -3.18, 1.50), "kind": "slide", "travel": (0, 1.95, 0)}
    for i, x in enumerate((-.84, -.29, .29, .84)): an["Seat%d" % (i + 1)] = {"pos": (x, .55, 1.20), "look": (0, -1, 0)}
    return pv, an
run_hawk = air_run("TLN_Blackhawk", build_hawk, (0, -1.75, 3.62), 8.18, (-.40, 7.98, 3.66), (-math.cos(R(20)), 0, math.sin(R(20))), 1.68, {},
    {"Pilot": {"pos": (-.50, -5.35, 1.20)}, "CoPilot": {"pos": (.50, -5.35, 1.20)}, "Gunner1": {"pos": (.55, -4.35, 1.20), "look": (1, 0, 0)}, "Gunner2": {"pos": (-.55, -4.35, 1.20), "look": (-1, 0, 0)}, "Rocket1": {"pos": (2.52, -3.42, 1.82)}, "Rocket2": {"pos": (-2.52, -3.42, 1.82)}, "Eye": {"pos": (0, -7.2, .57)}, "NavPort": {"pos": (2.89, -2.97, 2.28)}, "NavStbd": {"pos": (-2.89, -2.97, 2.28)}, "TailLight": {"pos": (0, 8.58, 3.9), "look": (0, 1, 0)}, "HeadL": {"pos": (0, -5.6, .44), "look": (0, -.7, -.7)}})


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


# ================================================================================================ Jan 1 2027: things on wheels and the big swimmer: BTR-80A, LAV-25, AAV7
HARD |= {"boat", "bow", "eaak", "podbox", "cabin", "bed"}
def wheel_parts(spots, piv, r, names=None):
    """eight (or six) wheels as rollers: RoadL1 ... so the vehicle code turns them like road wheels; the first ones steer"""
    sp = {}
    for s, t in ((1, "L"), (-1, "R")):
        for i, (x, y, z, st) in enumerate(spots):
            pn = "Road%s%d" % (t, i + 1); sp[pn] = (s * x, y, z); piv[pn] = {"pos": (s * x, y, z), "axis": (1, 0, 0), "kind": "roller", "radius": r, "road": True}
            if st: piv[pn]["steer"] = st
    return sp
def suspension(c, H, x, ys, z, r):
    """a strut, an arm and a drive shaft behind every wheel"""
    b = Bits()
    for s in (-1, 1):
        for y in ys: b.cyl((s * (x - .62), y, z + .06), (s * (x - .13), y, z), .050, 12); b.bar((s * (x - .66), y + .12, z - .12), (s * (x - .16), y, z - .10), .12, .05); b.cyl((s * (x - .30), y + .10, z - .04), (s * (x - .44), y + .12, z + .62), .050, 12); b.cyl((s * (x - .34), y + .11, z + .20), (s * (x - .42), y + .12, z + .56), .075, 14)
    b.done(H("susp"), c, "vpd")
def side_boxes(c, H, s, x, items, mat="vp"):
    for (y, z, L, h, d) in items: box(H("cargo"), c, (d, L, h), (s * x, y, z), mat=mat, bev=.018); q = Bits(); [q.box((.02, .09, .05), (s * (x + d / 2 + .006), y + L * f, z + h * .22)) for f in (-.28, .28)]; q.done(H("shelflug"), c, "vpd")

B8 = dict(x=1.235, r=.565, ys=(-2.42, -1.02, .98, 2.38)); B8_T = (0.0, -.62)
def build_btr(c):
    H = lambda w: nm("Body", "Hull", w); T = lambda w: nm("TurretYaw", "Turret", w); G = lambda w: nm("TurretGun", "Turret", w); X, WR_, YS = B8["x"], B8["r"], B8["ys"]
    hull = prism(H("boat"), c, [(-3.78, 1.16), (-3.10, .50), (3.20, .50), (3.72, .98), (3.66, 1.86), (3.40, 2.02), (-1.92, 2.04), (-2.62, 1.80), (-3.78, 1.34)], 3.2, mat="vp", bev=.014)
    both(hull, prism_y("tS", c, [(-.86, .40), (.86, .40), (1.44, 1.20), (1.44, 1.34), (1.00, 2.10), (-1.00, 2.10), (-1.44, 1.34), (-1.44, 1.20)], -4.2, 4.2, bev=0.0))
    for s in (-1, 1):
        for y in YS: cut(hull, cylx("tW", c, .665, .56, y, .60, x=s * (X + .02), segs=28, bev=0.0))
    suspension(c, H, X, YS, WR_, WR_)
    # the edge that runs round the hull, fenders, the wave board folded on the nose
    for s in (-1, 1):
        prism_y(H("fender"), c, [(s * 1.40, 1.235), (s * 1.50, 1.245), (s * 1.50, 1.285), (s * 1.40, 1.30)][::s], -3.30, 3.62, mat="vp", bev=.005)
        # doors between the second and the third axle, upper half to the front, lower half a step
        M_ = lambda y, z, h=0: (s * (1.44 - (z - 1.34) * .44 / .76 + h * .87), y, z + h * .5)
        sl = math.atan2(.44, .76); o = box(H("doorplate"), c, (.04, .78, .74), (0, 0, 0), mat="vp", bev=.016); o.matrix_basis = Matrix.Translation(M_(-.02, 1.68, .018)) @ Matrix.Rotation(-s * sl, 4, 'Y'); q = Bits()
        for dy in (-.32, .32): q.cyl(M_(-.02 + dy, 1.98, .045), M_(-.02 + dy, 1.90, .045), .022, 8)
        q.tube([M_(.18, 1.62, .03), M_(.18, 1.62, .075), M_(.02, 1.62, .075), M_(.02, 1.62, .03)], .012, 6); q.done(H("hinge"), c, "vpd"); box(H("plate"), c, (.03, .78, .52), (s * 1.335, -.02, .95), mat="vp", bev=.012, rot=(0, s * .72 * 0, 0)).location.x = s * 1.20; st = Bits(); st.tube([(s * 1.22, -.30, .74), (s * 1.38, -.30, .70), (s * 1.38, .26, .70), (s * 1.22, .26, .74)], .016, 6); st.done(H("step"), c, "vpd")
        # firing ports with their round covers, periscopes over them
        for y in (-1.50, .72, 1.42, 2.12): p = Vector(M_(y, 1.60, .01)); n = Vector((s * .87, 0, .5)).normalized(); q = Bits(); q.cyl(p - n * .01, p + n * .028, .085, 20); q.cyl(p + n * .02, p + n * .045, .030, 10); q.done(H("port"), c, "vpd"); o = box(H("periglass"), c, (.014, .17, .06), (0, 0, 0), mat="lens", bev=0.0); o.matrix_basis = Matrix.Translation(M_(y, 1.90, .016)) @ Matrix.Rotation(-s * sl, 4, 'Y')
        # extra plates bolted over the slope: the armour kit
        for (y0, y1) in ((-2.42, -1.74), (.44, 1.06), (1.10, 1.74), (1.78, 2.44), (2.48, 3.10)):
            o = box(H("tile"), c, (.055, y1 - y0 - .02, .30), (0, 0, 0), mat="vp", bev=.012); o.matrix_basis = Matrix.Translation(M_((y0 + y1) / 2, 1.475 if y0 > 0 else 1.475, .045)) @ Matrix.Rotation(-s * sl, 4, 'Y'); bolts_at(c, H, [M_(y, z, .072) for y in (y0 + .08, y1 - .08) for z in (1.39, 1.56)], (s * .87, 0, .5), .014, .012)
        side_boxes(c, H, s, 1.30, ((2.84, 1.40, .0, .0, .0),)[:0]); lathe(H("exhaust"), c, [(-.62, 0), (-.62, .085), (-.55, .12), (.52, .12), (.60, .085), (.84, .060), (.84, 0)], 24, x=s * 1.36, z=1.62, axis="Y", mat="hot_metal", bev=0.0).location = (0, 2.94, 0); q = Bits(); [q.tube([(s * 1.36 + .125 * math.cos(a), y, 1.62 + .125 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 15)], .010, 6) for y in (2.50, 2.90, 3.30)]; [q.bar((s * 1.20, y, 1.60), (s * 1.30, y, 1.60), .05, .03) for y in (2.56, 3.26)]; q.done(H("exhbits"), c, "vpd")
        # nose: lamps in cages, tow hooks
        lamp(c, H, (s * 1.02, -3.44, 1.50), .088, guard=True); lamp(c, H, (s * .74, -3.50, 1.48), .055, kind="lens"); q = Bits(); q.cyl((s * 1.02, -3.34, 1.36), (s * 1.02, -3.40, 1.50), .025, 8); q.cyl((s * .74, -3.40, 1.36), (s * .74, -3.46, 1.48), .020, 8); q.done(H("lampfoot"), c, "vpd"); lamp(c, H, (s * 1.18, 3.70, 1.44), .045, (0, 1, 0), "lensr")
        b = Bits(); b.tube([(s * .62, -3.46, .84), (s * .62, -3.62, .80), (s * .62, -3.66, .90), (s * .62, -3.56, .96)], .024, 8); b.done(H("hook"), c, "gunsteel"); towcable(c, H, [(s * 1.02, -1.5, 2.06), (s * 1.05, 0, 2.06), (s * 1.03, 1.6, 2.06), (s * .96, 2.8, 2.04)], r=.015)
    wb = slab(c, H, "plate", (-3.70, 1.385), (-3.02, 1.665), 1.90, .030, bev=.010); q = Bits(); ga = math.atan2(.46, 1.16); [q.bar((x, -3.64, 1.44), (x, -3.06, 1.68), .04, .03) for x in (-.72, -.24, .24, .72)]; q.done(H("wavebits"), c, "vpd")
    # the crew's windows with their plates up, the two hatches, periscopes
    for s in (-1, 1):
        M2 = Matrix.Translation((s * .48, -2.28, 1.925)) @ Matrix.Rotation(math.atan2(.24, .70), 4, 'X'); o = box(H("gsglass"), c, (.58, .30, .03), (0, 0, 0), mat="lens", bev=0.0); o.matrix_basis = M2; q = Bits(); q.box((.66, .03, .05), (0, -.17, .005)); q.box((.66, .03, .05), (0, .17, .005)); q.box((.03, .36, .05), (-.32, 0, .005)); q.box((.03, .36, .05), (.32, 0, .005)); o = q.done(H("winframe"), c, "vpd"); o.matrix_basis = M2
        o = box(H("plate"), c, (.64, .36, .028), (0, 0, 0), mat="vp", bev=.008); o.matrix_basis = Matrix.Translation((s * .48, -2.02, 2.135)) @ Matrix.Rotation(R(-14), 4, 'X'); hatch(c, H, s * .50, -1.52, 2.03, .26, handle=90); [periscope(c, H, (s * .50 + dx, -1.88, 2.03), yw, .16) for (dx, yw) in ((-.16, 12), (.16, -12))]
    hatch(c, H, -.45, .46, 2.03, .30, handle=90); hatch(c, H, .45, .46, 2.03, .30, handle=90); box(H("deck"), c, (1.72, 1.50, .05), (0, 2.60, 2.04), mat="vp", bev=.010); louvres(c, H, -.72, -.10, 2.02, 2.60, 2.065, 7, tilt=30); louvres(c, H, .10, .72, 2.02, 2.60, 2.065, 7, tilt=30); louvres(c, H, -.60, .60, 2.80, 3.18, 2.065, 5, tilt=-30); bolts_at(c, H, [(x, y, 2.065) for x in (-.80, 0, .80) for y in (1.92, 2.70, 3.28)], (0, 0, 1))
    box(H("rearbox"), c, (1.50, .05, .56), (0, 3.70, 1.40), mat="vp", bev=.012); lathe(H("cap"), c, [(3.70, 0), (3.70, .30), (3.76, .30), (3.78, .26), (3.78, 0)], 40, x=0, z=.82, axis="Y", mat="vpd", bev=.004); jerry(c, H, (-.56, 3.86, 1.34)); jerry(c, H, (.56, 3.86, 1.34)); roll(c, H, (-.66, 3.30, 2.16), (.66, 3.30, 2.16), .10)
    # ------------------------------------------------------------ turret: a low ring, the gun above the roof in its cradle
    tx, ty = B8_T; P = lambda x, y, z: Vector((tx + x, ty + y, z)); Z0 = 2.04; lathe(T("ring"), c, [(Z0 - .02, 0), (Z0 - .02, .80), (Z0 + .05, .80), (Z0 + .05, 0)], 56, x=tx, z=ty, axis="Z", mat="vpd", bev=.004)
    lathe(T("shell"), c, [(Z0 + .05, 0), (Z0 + .05, .74), (Z0 + .10, .76), (Z0 + .36, .56), (Z0 + .40, .50), (Z0 + .41, 0)], 10, x=tx, z=ty, axis="Z", mat="vp", bev=.012)
    for s in (-1, 1): prism(T("body"), c, rpoly([(ty - .34, Z0 + .30, 0), (ty + .46, Z0 + .30, 0), (ty + .40, Z0 + .74, .05), (ty - .16, Z0 + .76, .07)], 4), .07, x=tx + s * .26, mat="vp", bev=.012); smoke_tubes(c, T, P(s * .60, .34, Z0 + .28), (s * .62, .50, .42), 3, .115, L=.22, r=.045, spread=6); aps_tubes(c, T, (tx, ty), s, (40, 86), .66, Z0 + .36, .55)
    gunner_sight(c, T, tx, ty - .44, ty - .10, Z0 + .28, Z0 + .58, tx - .48, .26); hatch(c, T, tx + .0, ty + .34, Z0 + .39, .20, handle=90); gz, gy = Z0 + .56, ty - .22; B8["trun"] = (tx, ty + .06, gz); box(G("mantlet"), c, (.42, .74, .30), (tx, ty + .02, gz), mat="vp", bev=.022); box(G("rwsight"), c, (.17, .30, .20), (tx + .36, ty - .06, gz + .08), mat="vp", bev=.014); cyl_between(G("rwlens"), c, (tx + .36, ty - .215, gz + .10), (tx + .36, ty - .225, gz + .10), .055, 20, mat="lens", bev=0.0)
    lathe(G("barrel"), c, [(gy, 0), (gy, .070), (gy - .30, .066), (gy - .32, .046), (gy - .86, .042), (gy - .88, .033), (gy - 1.90, .028), (gy - 1.92, .042), (gy - 2.12, .042), (gy - 2.14, .028), (gy - 2.14, 0)], 24, x=tx, z=gz, axis="Y", mat="gunsteel", bev=0.0); cyl_between(G("bore"), c, (tx, gy - 2.12, gz), (tx, gy - 2.142, gz), .018, 14, mat="dark", bev=0.0); lathe(G("coax"), c, [(gy + .04, 0), (gy + .04, .028), (gy - .42, .018), (gy - .42, 0)], 16, x=tx - .15, z=gz + .07, axis="Y", mat="gunsteel", bev=0.0)
    B8["muzzle"] = (tx, gy - 2.16, gz); B8["coax"] = (tx - .15, gy - .44, gz + .07); whip(c, H, (1.02, .20, 2.02), 2.3); whip(c, H, (-1.02, 1.60, 2.02), 2.0); proto_wheel(c, WR_, .34, nuts=8, rim=.50)
def run_w8(vname, build, D, T_, zring, eye, deck, head, tail, bake, size, do_prev, S, rear=5.4, roof=False, extra=None, steer=(1.0, .62, 0, 0)):
    c = coll(vname); clear_coll(c); build(c); clean_tools(c); tx, ty = T_; piv = {"TurretYaw": {"pos": (tx, ty, zring), "axis": (0, 0, 1), "kind": "yaw"}, "TurretGun": {"pos": D["trun"], "axis": (1, 0, 0), "kind": "pitch"}}
    if roof: piv["RoofYaw"] = {"pos": D["roof"], "axis": (0, 0, 1), "kind": "yaw"}; piv["RoofGun"] = {"pos": D["roofgun"], "axis": (1, 0, 0), "kind": "pitch"}
    sp = wheel_parts([(D["x"], y, D["r"], st) for y, st in zip(D["ys"], steer)], piv, D["r"]); D2 = dict(D); D2.setdefault("mg", D.get("coax", D["muzzle"])); D2.setdefault("coax", D["muzzle"]); anc = mbt_anchors(D2, T_, (D.get("drv", (.48, -1.9, .95))), eye, tail, head, deck, 2.5, rear)
    if not roof: anc.pop("RoofGun")
    anc.update(extra or {}); info, out = finish_afv(c, vname, piv, spread_wheels(sp, D.get("spare")), anc, size, bake, S); return info, shots_w(c, vname) if do_prev else []
def run_btr(bake, size, do_prev=True, S=S_DEFAULT): return run_w8("TLN_BTR80", build_btr, B8, B8_T, 2.04, (-.48, -1.10, 2.50), (.80, .9, 2.06, .8), (1.02, -3.46, 1.50), (1.18, 3.71, 1.44), bake, size, do_prev, S)

L8 = dict(x=1.08, r=.52, ys=(-1.98, -.80, .62, 1.80)); L8_T = (0.0, .42)
def build_lav(c):
    H = lambda w: nm("Body", "Hull", w); T = lambda w: nm("TurretYaw", "Turret", w); G = lambda w: nm("TurretGun", "Turret", w); X, WR_, YS = L8["x"], L8["r"], L8["ys"]
    hull = prism(H("boat"), c, [(-3.20, 1.06), (-2.64, .48), (2.84, .48), (3.12, .80), (3.06, 1.76), (2.98, 1.84), (-1.10, 1.84), (-3.20, 1.16)], 2.9, mat="vp", bev=.014)
    both(hull, prism_y("tS", c, [(-.74, .36), (.74, .36), (1.24, 1.02), (1.24, 1.20), (.96, 1.92), (-.96, 1.92), (-1.24, 1.20), (-1.24, 1.02)], -4, 4, bev=0.0)); ga = math.atan2(.68, 2.10); gn = Vector((0, -math.sin(ga), math.cos(ga))); gp = lambda x, y, h=0: Vector((x, y, 1.16 + (y + 3.20) * math.tan(ga))) + gn * h
    for s in (-1, 1):
        for y in YS: cut(hull, cylx("tW", c, .62, .50, y, .56, x=s * (X + .04), segs=28, bev=0.0))
    suspension(c, H, X, YS, WR_, WR_); sl = math.atan2(.28, .72)
    for s in (-1, 1):
        M_ = lambda y, z, h=0: (s * (1.24 - (z - 1.20) * .28 / .72 + h * .93), y, z + h * .36)
        for y in YS: prism(H("fender"), c, [(y - .60, .92), (y - .46, 1.14), (y + .46, 1.14), (y + .60, .92), (y + .57, .90), (y + .44, 1.11), (y - .44, 1.11), (y - .57, .90)], .18, x=s * 1.17, mat="pad", bev=0.0)
        # plates of the armour kit on the slope, in two rows
        for (y0, y1) in ((-1.50, -.74), (-.70, .06), (.10, .86), (.90, 1.66), (1.70, 2.46)):
            for (z, h) in ((1.345, .25), (1.625, .25)):
                if z > 1.5 and y0 < -1.2: continue
                o = box(H("tile"), c, (.050, y1 - y0 - .02, h), (0, 0, 0), mat="vp", bev=.010); o.matrix_basis = Matrix.Translation(M_((y0 + y1) / 2, z, .036)) @ Matrix.Rotation(-s * sl, 4, 'Y'); bolts_at(c, H, [M_(y, z, .060) for y in (y0 + .07, y1 - .07)], (s * .93, 0, .36), .015, .012)
        box(H("lampbox"), c, (.24, .14, .15), (s * .92, -2.90, 1.36), mat="vpd", bev=.014); lamp(c, H, (s * .92, -2.975, 1.36), .060, guard=True); lamp(c, H, (s * 1.00, 3.11, 1.30), .045, (0, 1, 0), "lensr"); side_boxes(c, H, s, 1.20, ((2.70, 1.42, .48, .30, .16),)); tow = Bits(); tow.tube([(s * .56, -2.92, .84), (s * .56, -3.10, .78), (s * .56, -3.16, .86), (s * .56, -3.04, .94)], .022, 8); tow.done(H("hook"), c, "gunsteel")
        # two doors behind, one on each side, with their windows; propellers under them
        box(H("doorplate"), c, (.74, .05, .96), (s * .42, 3.10, 1.30), mat="vp", bev=.018); q = Bits(); [q.cyl((s * .80, 3.13, z - .06), (s * .80, 3.13, z + .06), .022, 8) for z in (.98, 1.62)]; q.tube([(s * .14, 3.12, 1.20), (s * .14, 3.17, 1.20), (s * .14, 3.17, 1.40), (s * .14, 3.12, 1.40)], .012, 6); q.done(H("hinge"), c, "vpd"); box(H("gsglass"), c, (.20, .02, .10), (s * .42, 3.13, 1.56), mat="lens", bev=0.0)
        revolve(H("propring"), c, [(3.02, .20), (3.02, .225), (3.20, .225), (3.20, .20)], 32, x=s * .62, z=.66, axis="Y", mat="vpd", bev=.003); q = Bits(); [q.bar((s * .62, 3.11, .66), (s * .62 + .19 * math.cos(a), 3.11 + .03, .66 + .19 * math.sin(a)), .09, .012) for a in (.4, 1.97, 3.54, 5.11)]; q.cyl((s * .62, 3.00, .66), (s * .62, 3.18, .66), .040, 12); q.done(H("prop"), c, "gunsteel")
        towcable(c, H, [(s * .88, -.7, 1.86), (s * .90, .6, 1.86), (s * .88, 1.9, 1.86), (s * .80, 2.7, 1.86)], r=.014)
    slab(c, H, "plate", tuple(gp(0, -3.02)[1:]), tuple(gp(0, -2.30)[1:]), 1.60, .026, bev=.010); m = Matrix.Translation(gp(-.50, -1.66, .012)) @ Matrix.Rotation(ga, 4, 'X'); pre = set(c.objects); louvres(c, H, -.40, .40, -.34, .30, 0, 9, tilt=35)
    for o in set(c.objects) - pre: o.matrix_basis = m @ o.matrix_basis
    hatch(c, H, .50, -1.02, 1.84, .28, handle=90); [periscope(c, H, (.50 + q, -1.40 + abs(q) * .22, 1.80), yw, .17) for (q, yw) in ((-.23, 24), (0, 0), (.23, -24))]; lathe(H("exhaust"), c, [(-.46, 0), (-.46, .07), (-.40, .10), (.40, .10), (.46, .07), (.66, .05), (.66, 0)], 22, x=-1.16, z=1.72, axis="Y", mat="hot_metal", bev=0.0).location = (0, -.66, 0); q = Bits(); [q.box((.13, .30, .012), (-1.16, -1.0 + i * .34, 1.835)) for i in range(3)]; q.done(H("exhbits"), c, "vpd")
    for s in (-1, 1): box(H("cargolip"), c, (.72, .98, .04), (s * .42, 2.24, 1.85), mat="vpd", bev=.008); box(H("cargo"), c, (.66, .90, .045), (s * .42, 2.24, 1.88), mat="vp", bev=.012)
    roll(c, H, (-.60, 2.90, 1.95), (.60, 2.90, 1.95), .09); [jerry(c, H, (x, 3.24, 1.16)) for x in (0,)][:0]; whip(c, H, (-.84, 2.60, 1.84), 2.2)
    # ------------------------------------------------------------ turret: flat plates, the long thin gun
    tx, ty = L8_T; P = lambda x, y, z: Vector((tx + x, ty + y, z)); Z0 = 1.84; lathe(T("ring"), c, [(Z0 - .02, 0), (Z0 - .02, .86), (Z0 + .06, .86), (Z0 + .06, 0)], 56, x=tx, z=ty, axis="Z", mat="vpd", bev=.004); ringp = lambda pts: [(tx + x, ty + y) for (x, y) in sym(pts)]
    sh = plan_loft(T("shell"), c, [(Z0 + .06, ringp([(.46, -.98), (.80, -.60), (.92, .10), (.84, .74), (.56, .96)])), (Z0 + .30, ringp([(.46, -1.02), (.82, -.62), (.94, .10), (.86, .76), (.58, 1.00)])), (Z0 + .58, ringp([(.40, -.66), (.66, -.44), (.76, .10), (.72, .66), (.50, .86)]))], mat="vp", bev=.014); cut(sh, box("tM", c, (.44, .80, .40), P(0, -.96, Z0 + .32), bev=0.0)); zr = Z0 + .58
    for s in (-1, 1):
        for i, (a, b) in enumerate(((-.56, .02), (.06, .66))): o = loft_rings(T("case"), c, [[P(s * .90, y, Z0 + .10), P(s * 1.00, y, Z0 + .12), P(s * 1.00, y, Z0 + .32), P(s * .84, y, Z0 + .54), P(s * .76, y, Z0 + .54)] for y in (a, b)], mat="vp", bev=.012)
        smoke_tubes(c, T, P(s * .72, -.60, Z0 + .40), (s * .46, -.85, .34), 4, .105, L=.22, r=.043, spread=7, rows=1); aps_tubes(c, T, (tx, ty), s, (58, 100), .84, zr - .06, .6); box(T("bustle"), c, (.50, .30, .30), P(s * .30, 1.08, Z0 + .34), mat="vp", bev=.016); hatch(c, T, tx + s * .36, ty + .28, zr - .01, .24, handle=90); [periscope(c, T, (tx + s * .36 + math.sin(R(a)) * .32, ty + .28 - math.cos(R(a)) * .32, zr - .01), a, .13) for a in (-60, 0, 60)]
    gunner_sight(c, T, tx, ty - .58, ty - .16, zr - .12, zr + .22, tx - .40, .30); gz, gy = Z0 + .32, ty - .72; L8["trun"] = (tx, ty - .46, gz); prism(G("mantlet"), c, rpoly([(gy + .42, gz - .18, 0), (gy + .42, gz + .18, 0), (gy - .10, gz + .16, .05), (gy - .34, gz + .09, .04), (gy - .34, gz - .09, .04), (gy - .10, gz - .18, .05)], 4), .40, x=tx, mat="vp", bev=.014)
    lathe(G("barrel"), c, [(gy - .30, 0), (gy - .30, .064), (gy - .62, .060), (gy - .64, .040), (gy - 1.90, .030), (gy - 1.92, .044), (gy - 2.08, .044), (gy - 2.10, .030), (gy - 2.10, 0)], 24, x=tx, z=gz, axis="Y", mat="gunsteel", bev=0.0); cyl_between(G("bore"), c, (tx, gy - 2.08, gz), (tx, gy - 2.102, gz), .016, 14, mat="dark", bev=0.0); lathe(G("coax"), c, [(gy - .10, 0), (gy - .10, .026), (gy - .52, .018), (gy - .52, 0)], 16, x=tx + .13, z=gz + .05, axis="Y", mat="gunsteel", bev=0.0); L8["muzzle"] = (tx, gy - 2.12, gz); L8["coax"] = (tx + .13, gy - .54, gz + .05)
    # the machine gun on the roof
    lx, ly, lz = tx - .42, ty + .02, zr + .34; mp = Bits(); mp.cyl((lx, ly, zr - .02), (lx, ly, lz - .05), .028, 12); mp.box((.08, .26, .05), (lx, ly, lz - .05)); mp.done(T("lgmount"), c, "vpd"); box(T("lg"), c, (.07, .50, .10), (lx, ly + .06, lz + .02), mat="gunsteel", bev=.008); lathe(T("lgbarrel"), c, [(ly - .18, 0), (ly - .18, .022), (ly - .56, .016), (ly - .56, .024), (ly - .66, .024), (ly - .66, 0)], 16, x=lx, z=lz + .03, axis="Y", mat="gunsteel", bev=0.0); whip(c, T, P(.58, .80, zr - .04), 2.0); rack(c, T, .60, ty + 1.22, ty + 1.54, Z0 + .18, Z0 + .48, 6); bag(c, T, P(0, 1.38, Z0 + .30), (.80, .26, .24)); proto_wheel(c, WR_, .30, nuts=8, rim=.50)
def run_lav(bake, size, do_prev=True, S=S_DEFAULT): L8["drv"] = (.50, -1.0, .9); return run_w8("TLN_LAV25", build_lav, L8, L8_T, 1.84, (-.40, -.20, 2.47), (.55, 1.9, 1.90, .5), (.92, -2.99, 1.36), (1.00, 3.12, 1.30), bake, size, do_prev, S, rear=4.8)

AA = dict(x=1.36, pitch=.152, half=.046, front=(-3.10, 1.02, .290), rear=(2.78, .86, .270), front_proto="PSprocket", rear_proto="PIdler", roads=[(-2.20 + i * .80, .330 + .062, .330) for i in range(6)], tops=[(y, 1.02, .085) for y in (-1.6, 1.4)], sag=.020); AA_T = (-.78, -1.22)
def build_aav(c):
    H = lambda w: nm("Body", "Hull", w); T = lambda w: nm("TurretYaw", "Turret", w); G = lambda w: nm("TurretGun", "Turret", w); Rm = lambda w: nm("Ramp", "Hull", w)
    tub = prism(H("tub"), c, [(-3.30, .62), (-3.70, 1.02), (-3.70, 1.20), (3.56, 1.20), (3.56, .50), (-2.90, .46)], 2.06, mat="vp", bev=.014)
    hull = prism(H("boat"), c, [(-3.92, 1.22), (-3.64, .98), (3.60, .98), (3.60, 2.30), (-2.36, 2.34), (-3.30, 2.02), (-3.96, 1.50)], 3.6, mat="vp", bev=.014); both(hull, prism_y("tS", c, [(-1.62, .9), (1.62, .9), (1.62, 1.60), (1.44, 2.36), (-1.44, 2.36), (-1.62, 1.60)], -4.6, 4.6, bev=0.0))
    cut(hull, box("tBay", c, (1.70, 2.9, 1.20), (0, 2.30, 1.50), mat="interior", bev=0.0)); cut(tub, box("tBay2", c, (1.70, 2.9, .60), (0, 2.30, .96), mat="interior", bev=0.0))
    for s in (-1, 1):
        # the zigzag plates: eight a side, each one a flat diamond with a fold
        for i in range(8):
            a, b = -2.96 + i * .80 + .010, -2.96 + (i + 1) * .80 - .010
            for (z0, z1, x0, x1) in ((1.18, 1.62, 1.62, 1.60), (1.66, 2.10, 1.60, 1.51)):
                m = (a + b) / 2; o = loft_rings(H("eaak"), c, [[(s * (x0 - .03), y, z0), (s * (x0 + d), y, z0 + .03), (s * (x1 + d), y, z1 - .03), (s * (x1 - .03), y, z1)] for (y, d) in ((a, .05), (m, .135), (b, .05))], mat="vp", bev=.010)
            bolts_at(c, H, [(s * 1.68, y, z) for y in (a + .07, b - .07) for z in (1.24, 1.56)], (s, 0, .05), .016, .012)
        prism(H("skirt"), c, [(-2.96, 1.16), (3.50, 1.16), (3.50, .98), (-2.70, .98)], .030, x=s * 1.60, mat="vp", bev=.005); prism(H("mudguard"), c, [(-3.96, 1.16), (-3.60, 1.26), (-3.00, 1.28), (-3.00, 1.24), (-3.58, 1.22), (-3.92, 1.12)], .54, x=s * 1.35, mat="vp", bev=.004)
        box(H("lampbox"), c, (.34, .20, .20), (s * 1.24, -3.70, 1.72), mat="vp", bev=.018); lamp(c, H, (s * 1.24 - .075, -3.805, 1.725), .058); lamp(c, H, (s * 1.24 + .075, -3.805, 1.725), .058, kind="lens"); gb = Bits(); [gb.tube([(s * 1.24 + xx, -3.58, 1.62), (s * 1.24 + xx, -3.86, 1.60), (s * 1.24 + xx, -3.86, 1.82), (s * 1.24 + xx, -3.56, 1.90)], .013, 6) for xx in (-.19, 0, .19)]; gb.done(H("lampguard"), c, "vpd"); lamp(c, H, (s * 1.40, 3.61, 2.06), .048, (0, 1, 0), "lensr")
        # water jets in their cans behind, hooks, cable
        revolve(H("propring"), c, [(3.40, .20), (3.40, .235), (3.76, .22), (3.76, .195)], 32, x=s * 1.30, z=1.36, axis="Y", mat="vpd", bev=.003); cyl_between(H("pit"), c, (s * 1.30, 3.58, 1.36), (s * 1.30, 3.60, 1.36), .20, 24, mat="dark", bev=0.0); prism(H("rearflap"), c, [(3.40, 1.00), (3.60, .98), (3.66, .56), (3.635, .56), (3.57, .95), (3.40, .97)], .54, x=s * 1.36, mat="pad", bev=0.0); towcable(c, H, [(s * 1.34, -1.9, 2.36), (s * 1.38, -.2, 2.35), (s * 1.36, 1.6, 2.35), (s * 1.30, 3.0, 2.35)])
        for (y) in (.60, 1.86): box(H("cargolip"), c, (.98, 1.16, .05), (s * .52, y + .2, 2.34), mat="vpd", bev=.010); box(H("cargo"), c, (.90, 1.08, .055), (s * .52, y + .2, 2.38), mat="vp", bev=.014)
    tow_eyes(c, H, .70, -3.74, 1.06); slab(c, H, "bow", (-3.90, 1.545), (-3.34, 2.03), 2.70, .05, bev=.012); q = Bits(); [q.bar((x, -3.90, 1.60), (x, -3.34, 2.08), .05, .03) for x in (-1.1, -.55, 0, .55, 1.1)]; q.done(H("bowribs"), c, "vpd")
    # driver and commander on the left in their little towers
    for (x, y, r, z) in ((.84, -1.98, .34, 2.30), (.84, -.98, .36, 2.33)): lathe(H("cupola"), c, [(z - .02, 0), (z - .02, r + .06), (z + .16, r + .03), (z + .20, r - .02), (z + .20, 0)], 36, x=x, z=y, axis="Z", mat="vp", bev=.006); hatch(c, H, x, y, z + .19, r - .07, handle=90); [periscope(c, H, (x + math.sin(R(a)) * (r + .02), y - math.cos(R(a)) * (r + .02), z + .06), a, .15) for a in (-80, -40, 0, 40, 80)]
    louvres(c, H, -.30, .40, -2.00, -1.40, 2.335, 9, tilt=35); louvres(c, H, -.20, .40, -1.20, -.40, 2.335, 11, tilt=35); bolts_at(c, H, [(x, y, 2.34) for x in (-1.34, 1.34) for y in np.linspace(-.2, 3.4, 9)], (0, 0, 1)); roll(c, H, (-1.0, 3.20, 2.46), (1.0, 3.20, 2.46), .11); bag(c, H, (-.60, 2.86, 2.52), (.70, .40, .30)); bag(c, H, (.40, 2.86, 2.52), (.80, .42, .30), 3); lathe(H("exhaust"), c, [(2.30, 0), (2.30, .12), (2.56, .12), (2.58, .10), (2.58, 0)], 22, x=.10, z=-.14, axis="Z", mat="hot_metal", bev=0.0)
    for s in (-1, 1): # the benches
        box(nm("Body", "Hull", "bench"), c, (.34, 2.3, .06), (s * .66, 2.16, 1.02), mat="seat2", bev=.014)
    # the ramp: the whole back, with a small door in it
    box(Rm("plate"), c, (1.66, .09, 1.48), (0, 3.62, 1.44), mat="vp", bev=.016); box(Rm("doorplate"), c, (.62, .03, 1.10), (.34, 3.68, 1.44), mat="vp", bev=.012); q = Bits(); [q.cyl((.68, 3.69, z - .07), (.68, 3.69, z + .07), .022, 8) for z in (1.10, 1.78)]; q.tube([(.10, 3.69, 1.36), (.10, 3.74, 1.36), (.10, 3.74, 1.56), (.10, 3.69, 1.56)], .012, 6); [q.box((.10, .05, 1.36), (x, 3.69, 1.44)) for x in (-.72, -.30)]; q.done(Rm("rampbits"), c, "vpd"); box(Rm("gsglass"), c, (.18, .02, .09), (.34, 3.70, 1.80), mat="lens", bev=0.0)
    # ------------------------------------------------------------ the little turret on the right: a heavy machine gun and a grenade gun side by side
    tx, ty = AA_T; P = lambda x, y, z: Vector((tx + x, ty + y, z)); Z0 = 2.34; lathe(T("ring"), c, [(Z0 - .03, 0), (Z0 - .03, .60), (Z0 + .06, .60), (Z0 + .06, 0)], 48, x=tx, z=ty, axis="Z", mat="vpd", bev=.004); ringp = lambda pts: [(tx + x, ty + y) for (x, y) in sym(pts)]
    sh = plan_loft(T("shell"), c, [(Z0 + .06, ringp([(.34, -.72), (.58, -.44), (.64, .10), (.54, .56), (.34, .70)])), (Z0 + .30, ringp([(.34, -.76), (.60, -.46), (.66, .10), (.56, .58), (.36, .72)])), (Z0 + .58, ringp([(.28, -.44), (.46, -.28), (.50, .10), (.44, .46), (.28, .56)]))], mat="vp", bev=.014); cut(sh, box("tM", c, (.56, .60, .36), P(0, -.76, Z0 + .32), bev=0.0)); zr = Z0 + .58; hatch(c, T, tx, ty + .14, zr - .01, .25, handle=90); [periscope(c, T, (tx + math.sin(R(a)) * .36, ty + .12 - math.cos(R(a)) * .34, zr - .03), a, .13) for a in (-100, -50, 0, 50, 100)]
    for s in (-1, 1): smoke_tubes(c, T, P(s * .60, .30, Z0 + .34), (s * .80, -.45, .36), 4, .105, L=.22, r=.043, spread=7); aps_tubes(c, T, (tx, ty), s, (48, 104), .58, zr - .05, .6)
    gz, gy = Z0 + .32, ty - .50; AA["trun"] = (tx, ty - .30, gz); box(G("mantlet"), c, (.52, .34, .30), (tx, gy, gz), mat="vp", bev=.020); lathe(G("barrel"), c, [(gy - .10, 0), (gy - .10, .040), (gy - .42, .038), (gy - .44, .024), (gy - 1.10, .018), (gy - 1.10, .028), (gy - 1.20, .028), (gy - 1.20, 0)], 20, x=tx - .13, z=gz + .02, axis="Y", mat="gunsteel", bev=0.0); lathe(G("glbarrel"), c, [(gy - .10, 0), (gy - .10, .062), (gy - .34, .060), (gy - .36, .042), (gy - .70, .040), (gy - .70, .052), (gy - .80, .052), (gy - .80, 0)], 24, x=tx + .13, z=gz, axis="Y", mat="gunsteel", bev=0.0); cyl_between(G("bore"), c, (tx + .13, gy - .79, gz), (tx + .13, gy - .802, gz), .030, 16, mat="dark", bev=0.0)
    box(G("rwsight"), c, (.18, .26, .18), (tx, gy + .04, gz + .24), mat="vp", bev=.014); cyl_between(G("rwlens"), c, (tx, gy - .095, gz + .25), (tx, gy - .105, gz + .25), .055, 20, mat="lens", bev=0.0); AA["muzzle"] = (tx + .13, gy - .82, gz); AA["coax"] = (tx - .13, gy - 1.22, gz + .02); whip(c, H, (1.30, .0, 2.34), 2.4); whip(c, H, (-1.30, .0, 2.34), 2.4)
    proto_link(c, .52, AA["pitch"], horns=1, style="pad"); proto_road(c, .330, .40, dish=.05, holes=6); proto_sprocket(c, .290 + .046, .44, 11); proto_road(c, .27, .38, name="PIdler", spokes=6, dish=.03); proto_roller(c, .085, .32)
def run_aav(bake, size, do_prev=True, S=S_DEFAULT):
    c = coll("TLN_AAV7"); clear_coll(c); build_aav(c); clean_tools(c); tx, ty = AA_T; piv = {"TurretYaw": {"pos": (tx, ty, 2.34), "axis": (0, 0, 1), "kind": "yaw"}, "TurretGun": {"pos": AA["trun"], "axis": (1, 0, 0), "kind": "pitch"}, "Ramp": {"pos": (0, 3.60, .72), "axis": (1, 0, 0), "kind": "ramp", "angle": 104}}
    AA["mg"] = AA["coax"]; anc = mbt_anchors(AA, AA_T, (.84, -1.9, 1.2), (tx, ty - .6, 2.90), (1.40, 3.62, 2.06), (1.24, -3.82, 1.725), (.60, 1.4, 1.1, .9), 2.8, 5.9); anc.pop("RoofGun"); info, out = finish_afv(c, "TLN_AAV7", piv, lambda c_, v, p: running_gear(c_, v, p, AA, piv), anc, size, bake, S); return info, shots(c, "TLN_AAV7") if do_prev else []


# ================================================================================================ Jan 1 2027: HIMARS and the GRAD
HARD |= {"cabwall", "podframe", "chassis", "bonnet"}
KINDS.setdefault("alu", dict(base=(0.30, 0.31, 0.32), wear=(0.5, 0.5, 0.5), metal=1, rough=0.5, edge=0.5, scratch=0.4))
def truck_frame(c, H, x, ys, r, y0, y1, z=.86):
    """two rails, cross members, axles, springs, drive shaft"""
    b = Bits()
    for s in (-1, 1): b.box((.09, y1 - y0, .22), (s * .42, (y0 + y1) / 2, z))
    for q in np.linspace(y0 + .1, y1 - .1, 7): b.box((.84, .08, .14), (0, q, z))
    b.done(H("chassis"), c, "vpd", .008); b = Bits()
    for y in ys:
        b.cyl((-x + .12, y, r), (x - .12, y, r), .075, 14); b.cyl((0, y - .02, r), (0, y + .02, r), .02, 8); t = bmesh.new(); bmesh.ops.create_uvsphere(t, u_segments=18, v_segments=12, radius=.19); b._add(t, Matrix.Translation((0, y, r)))
        for s in (-1, 1): b.tube(arc((s * .50, y - .52, z - .06), (s * .50, y + .52, z - .06), -.05, 8), .035, 6); b.cyl((s * .60, y + .16, r + .05), (s * .52, y + .20, z + .05), .035, 10)
    b.cyl((0, ys[0] + .2, r + .04), (0, ys[-1] - .2, r + .04), .045, 12); b.done(H("susp"), c, "vpd")
def step_ladder(c, H, s, x, y, z0, z1, w=.44):
    b = Bits(); n = 3
    for i in range(n): z = z0 + (z1 - z0) * i / (n - 1); b.box((.16, w, .03), (s * x, y, z))
    for d in (-w / 2, w / 2): b.bar((s * x, y + d, z0 - .04), (s * x, y + d, z1 + .08), .03, .04)
    b.done(H("step"), c, "vpd")

def truck_bits(c, H, x, ys, y0, y1, bed):
    """what hangs on a truck: leaf springs, brake pots, hoses, cable looms, tie-downs, a tool board, bolts on the bed"""
    b = Bits(); h = Bits(); k = Bits()
    for y in ys:
        for s in (-1, 1):
            [b.tube([(s * .50, y - .50 + i * .045, .78 - i * .018), (s * .50, y, .66 - i * .020), (s * .50, y + .50 - i * .045, .78 - i * .018)], .022, 6) for i in range(6)]; b.cyl((s * .30, y + .06, .62), (s * .30, y + .30, .62), .085, 18); b.cyl((s * .30, y + .16, .62), (s * .30, y + .18, .62), .095, 18); h.tube(smooth([(s * .30, y + .30, .62), (s * .34, y + .42, .74), (s * .40, y + .40, .90)], 6), .012, 6); b.cyl((s * .62, y - .22, .58), (s * .54, y - .30, 1.00), .040, 12); [k.cyl((s * (x - .20), y + .10 * math.cos(a), .58 + .10 * math.sin(a)), (s * (x - .17), y + .10 * math.cos(a), .58 + .10 * math.sin(a)), .014, 6) for a in np.linspace(0, 2 * math.pi, 9)[:-1]]
    [b.cyl((s * .58, yy, 1.02), (s * .58, yy + .55, 1.02), .085, 18) for s in (-1, 1) for yy in (-.2, .45)]; [b.tube([(s * .58 + .09 * math.cos(a), yy, 1.02 + .09 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 15)], .008, 5) for s in (-1, 1) for yy in (-.1, .25, .55, .9)]
    for i, s in enumerate((-1, 1, -1)): h.tube(smooth([(s * (.44 + .03 * i), y0 + .3, 1.00), (s * (.46 + .03 * i), (y0 + y1) / 2 - .4, .97), (s * (.44 + .03 * i), (y0 + y1) / 2 + .6, 1.00), (s * .40, y1 - .2, .97)], 10), .014, 6)
    for s in (-1, 1):
        for y in np.linspace(bed[0] + .15, bed[1] - .15, 8): k.tube([(s * bed[2], y - .05, bed[3]), (s * bed[2], y - .05, bed[3] + .05), (s * bed[2], y + .05, bed[3] + .05), (s * bed[2], y + .05, bed[3])], .010, 6); k.box((.07, .16, .012), (s * bed[2], y, bed[3] + .004)); [k.cyl((s * bed[2], y + d, bed[3]), (s * bed[2], y + d, bed[3] + .018), .010, 6) for d in (-.07, .07)]
    [k.cyl((xx, yy, bed[3]), (xx, yy, bed[3] + .010), .012, 6) for xx in np.linspace(-bed[2] + .15, bed[2] - .15, 9) for yy in np.linspace(bed[0] + .1, bed[1] - .1, 14)]
    for s in (-1, 1): # shovel and pick on the side of the bed
        y, z, xx = (bed[0] + bed[1]) / 2, bed[3] - .07, bed[2] + .07; k.cyl((s * xx, y - .6, z), (s * xx, y + .4, z), .017, 10); k.box((.03, .24, .17), (s * xx, y - .70, z)); [k.box((.05, .03, .07), (s * xx, y + d, z)) for d in (-.3, .2)]
    b.done(H("springs"), c, "vpd"); h.done(H("hoses"), c, "hose"); k.done(H("bedbits"), c, "vpd")
HI = dict(x=.985, r=.58, ys=(-2.42, 1.20, 2.52)); HI_T = (0.0, 1.62)
def build_himars(c):
    H = lambda w: nm("Body", "Hull", w); T = lambda w: nm("TurretYaw", "Turret", w); G = lambda w: nm("TurretGun", "Turret", w); X, WR_, YS = HI["x"], HI["r"], HI["ys"]; truck_frame(c, H, X, YS, WR_, -3.30, 3.40, .92)
    # the cab: flat, tall, armoured, thick small windows
    cab = prism(H("cabwall"), c, [(-3.50, 1.00), (-3.56, 1.16), (-3.52, 1.72), (-3.18, 2.58), (-1.60, 2.62), (-1.52, 2.50), (-1.52, 1.00)], 2.36, mat="vp", bev=.018)
    for s in (-1, 1): cut(cab, cylx("tW", c, .74, .62, YS[0], .66, x=s * 1.02, segs=28, bev=0.0))
    sl = math.atan2(.34, .86)
    for s in (-1, 1):
        o = box(H("windscreen"), c, (.92, .05, .62), (0, 0, 0), mat="lens", bev=.006); o.matrix_basis = Matrix.Translation((s * .53, -3.335, 2.16)) @ Matrix.Rotation(-sl, 4, 'X'); q = Bits(); q.box((1.02, .05, .06), (0, -.01, .33)); q.box((1.02, .05, .06), (0, -.01, -.33)); [q.box((.06, .05, .66), (k * .49, -.01, 0)) for k in (-1, 1)]; [q.cyl((k * .46, -.03, h), (k * .46, -.05, h), .016, 6) for k in (-1, 0, 1) for h in (-.33, .33)]; q.tube([(-.30, -.05, -.28), (.10, -.06, .22)], .010, 6); o = q.done(H("winframe"), c, "vpd"); o.matrix_basis = Matrix.Translation((s * .53, -3.335, 2.16)) @ Matrix.Rotation(-sl, 4, 'X')
        # door: a thick plate with its window, hinges, handle
        box(H("doorplate"), c, (.05, .94, 1.34), (s * 1.20, -2.16, 1.84), mat="vp", bev=.014); box(H("gsglass"), c, (.03, .58, .44), (s * 1.222, -2.20, 2.18), mat="lens", bev=.004); q = Bits(); [q.box((.05, .68, .05), (s * 1.225, -2.20, z)) for z in (1.94, 2.42)]; [q.box((.05, .05, .50), (s * 1.225, y, 2.18)) for y in (-2.51, -1.89)]; [q.cyl((s * 1.24, -2.66, z - .08), (s * 1.24, -2.66, z + .08), .026, 8) for z in (1.44, 2.30)]; q.box((.04, .16, .05), (s * 1.24, -1.80, 1.66)); [q.cyl((s * 1.22, y, z), (s * 1.245, y, z), .018, 6) for y in (-2.56, -1.76) for z in (1.28, 1.74)]; q.done(H("hinge"), c, "vpd")
        # lamps in the bumper, mirrors, steps, mudguards
        box(H("lampbox"), c, (.34, .12, .20), (s * .92, -3.60, 1.10), mat="vpd", bev=.014); lamp(c, H, (s * .92 - .075, -3.665, 1.10), .066); lamp(c, H, (s * .92 + .075, -3.665, 1.10), .050, kind="lens"); q = Bits(); q.tube([(s * 1.18, -3.30, 2.30), (s * 1.42, -3.46, 2.34), (s * 1.42, -3.46, 1.86), (s * 1.18, -3.34, 1.84)], .014, 6); q.box((.20, .035, .36), (s * 1.44, -3.47, 2.10)); q.done(H("mirror"), c, "vpd"); step_ladder(c, H, s, 1.14, -1.66, .62, 1.10); prism(H("mudguard"), c, [(-3.16, .96), (-2.98, 1.30), (-1.86, 1.30), (-1.68, .96), (-1.72, .94), (-1.89, 1.265), (-2.95, 1.265), (-3.12, .94)], .36, x=s * 1.02, mat="pad", bev=0.0)
        for (a, b_) in ((YS[1], YS[2]),): prism(H("mudguard"), c, [(a - .74, .90), (a - .52, 1.28), (b_ + .52, 1.28), (b_ + .74, .90), (b_ + .71, .88), (b_ + .50, 1.25), (a - .50, 1.25), (a - .71, .88)], .40, x=s * 1.0, mat="vpd", bev=.004)
        lamp(c, H, (s * .98, 3.47, 1.00), .050, (0, 1, 0), "lensr"); box(H("tailbox"), c, (.26, .06, .14), (s * .98, 3.44, 1.00), mat="vpd", bev=.008)
        # boxes between the cab and the axles, fuel tank, air bottles
        box(H("cargo"), c, (.50, .92, .58), (s * .92, -.82, .96), mat="vp", bev=.022) if s > 0 else lathe(H("tank"), c, [(-1.32, 0), (-1.32, .26), (-1.28, .29), (-.34, .29), (-.30, .26), (-.30, 0)], 30, x=-.92, z=.92, axis="Y", mat="vp", bev=0.0); q = Bits(); [q.tube([(s * .92 + .30 * math.cos(a), y, .92 + .30 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 17)], .010, 6) for y in (-1.10, -.56)] if s < 0 else [q.box((.02, .12, .06), (s * 1.18, y, 1.10)) for y in (-1.06, -.58)]; q.done(H("shelflug"), c, "vpd")
    box(H("bumper"), c, (2.34, .16, .26), (0, -3.58, .86), mat="vp", bev=.020); tow_eyes(c, H, .46, -3.60, .88); q = Bits(); [q.box((.86, .02, .035), (0, -3.555, 1.22 + i * .075), (R(25), 0, 0)) for i in range(5)]; q.done(H("grille"), c, "vpd"); box(H("plate"), c, (1.90, 1.22, .05), (0, -2.34, 2.63), mat="vp", bev=.012); hatch(c, H, .40, -2.20, 2.65, .28, handle=90); [lathe(H("marker"), c, [(2.60, 0), (2.60, .035), (2.66, .030), (2.67, 0)], 14, x=x, z=-3.08, axis="Z", mat="lensr", bev=0.0) for x in (-.5, 0, .5)]; whip(c, H, (-.96, -1.66, 2.60), 2.2); whip(c, H, (.96, -1.66, 2.60), 2.2)
    # behind the cab: spare wheel, power unit, winch; the bed with its turning ring
    box(H("cargo"), c, (1.50, .46, 1.16), (.30, -1.22, 1.72), mat="vp", bev=.020); louvres_side = Bits(); [louvres_side.box((.90, .02, .05), (.30, -.985, 1.50 + i * .09), (R(-30), 0, 0)) for i in range(8)]; louvres_side.done(H("slats"), c, "vpd"); HI["spare"] = Matrix.Translation((-.72, -1.10, 1.66)) @ Matrix.Rotation(math.pi / 2, 4, 'Z')
    box(H("bed"), c, (2.24, 3.60, .10), (0, 1.62, 1.32), mat="vp", bev=.014); bolts_at(c, H, [(s * 1.04, y, 1.37) for s in (-1, 1) for y in np.linspace(.0, 3.3, 9)], (0, 0, 1)); q = Bits(); [q.cyl((s * 1.00, y, .70), (s * 1.00, y, 1.28), .060, 14) for s in (-1, 1) for y in (3.34,)]; [q.cyl((s * 1.00, 3.34, .66), (s * 1.00, 3.34, .70), .13, 20) for s in (-1, 1)]; q.done(H("jacks"), c, "vpd")
    truck_bits(c, H, X, YS, -3.2, 3.3, (-.1, 3.4, 1.06, 1.37)); tx, ty = HI_T; P = lambda x, y, z: Vector((tx + x, ty + y, z)); lathe(T("ring"), c, [(1.36, 0), (1.36, .78), (1.44, .78), (1.46, .74), (1.46, 0)], 56, x=tx, z=ty, axis="Z", mat="vpd", bev=.005); box(T("body"), c, (1.50, 1.56, .18), P(0, .40, 1.54), mat="vp", bev=.018)
    for s in (-1, 1): prism(T("body"), c, [(ty + .50, 1.60), (ty + 1.34, 1.60), (ty + 1.34, 1.98), (ty + 1.16, 2.06), (ty + .84, 2.06)], .09, x=tx + s * .74, mat="vp", bev=.014); q = Bits(); q.cyl(P(s * .52, -.16, 1.62), P(s * .52, .50, 1.86), .060, 14); q.cyl(P(s * .52, .46, 1.845), P(s * .52, .92, 2.01), .036, 12); q.done(T("rams"), c, "alu")
    # the pod: six tubes in a frame, front end over the cab's back
    HI["trun"] = (tx, ty + 1.16, 1.98); gz = 2.10; y0, y1 = ty - 2.30, ty + 1.72; fr = Bits()
    for (x, z) in ((-.60, gz - .44), (.60, gz - .44), (-.60, gz + .44), (.60, gz + .44)): fr.box((.09, y1 - y0, .09), (tx + x, (y0 + y1) / 2, z))
    for y in np.linspace(y0 + .05, y1 - .05, 7):
        for z in (gz - .44, gz + .44): fr.box((1.28, .07, .07), (tx, y, z))
        for x in (-.60, .60): fr.box((.07, .07, .94), (tx + x, y, gz))
    for s in (-1, 1):
        for a, b_ in zip(np.linspace(y0 + .05, y1 - .05, 7), np.linspace(y0 + .05, y1 - .05, 7)[1:]): fr.bar((tx + s * .60, a, gz - .42), (tx + s * .60, b_, gz + .42), .04, .04)
    fr.done(G("podframe"), c, "vp", .008); tb = Bits(); cp = Bits(); ds = Bits()
    for i in range(3):
        for j in range(2): x, z = tx + (i - 1) * .355, gz + (j - .5) * .40; tb.cyl((x, y0 + .06, z), (x, y1 - .06, z), .158, 24); cp.cyl((x, y0 + .058, z), (x, y0 + .046, z), .140, 24); ds.cyl((x, y1 - .06, z), (x, y1 - .048, z), .140, 24); [tb.cyl((x, y, z), (x, y + .05, z), .168, 24) for y in np.linspace(y0 + .5, y1 - .6, 4)]
    tb.done(G("tubes"), c, "vpd"); cp.done(G("tubecap"), c, "pad"); ds.done(G("tubeback"), c, "dark"); box(G("plate"), c, (1.18, .92, .05), (tx, ty + .70, gz - .52), mat="vp", bev=.010); HI["muzzle"] = (tx, y0 - .02, gz)
    cab_lines(c, H, 1.18, -3.0, -1.6, 1.10, 2.50); roll(c, H, (-.70, 3.20, 1.46), (.70, 3.20, 1.46), .09); towcable(c, H, [(1.02, .1, 1.40), (1.04, 1.2, 1.40), (1.02, 2.4, 1.40), (.9, 3.1, 1.40)], r=.015); proto_wheel(c, WR_, .36, nuts=10, rim=.52)
def cab_lines(c, H, x, y0, y1, z0, z1):
    b = Bits()
    for s in (-1, 1): [b.cyl((s * x, y, z), (s * (x + .010), y, z), .012, 6) for y in np.linspace(y0, y1, 12) for z in (z0, z1)]; [b.cyl((s * x, y, z), (s * (x + .010), y, z), .012, 6) for y in (y0, y1) for z in np.linspace(z0, z1, 9)]
    b.done(H("cabbolts"), c, "vpd")
def run_himars(bake, size, do_prev=True, S=S_DEFAULT): HI["drv"] = (.50, -2.2, 1.3); return run_w8("TLN_HIMARS", build_himars, HI, HI_T, 1.40, (0, -2.6, 2.7), (.70, .2, 1.5, .8), (.92, -3.68, 1.10), (.98, 3.48, 1.00), bake, size, do_prev, S, rear=5.2, steer=(1.0, 0, 0))

GR_ = dict(x=.985, r=.58, ys=(-2.55, 1.18, 2.52)); GR_T = (0.0, 1.50)
def build_grad(c):
    H = lambda w: nm("Body", "Hull", w); T = lambda w: nm("TurretYaw", "Turret", w); G = lambda w: nm("TurretGun", "Turret", w); X, WR_, YS = GR_["x"], GR_["r"], GR_["ys"]; truck_frame(c, H, X, YS, WR_, -3.60, 3.50, .90)
    # a truck with a nose: bonnet, high round mudguards, a cab with rounded corners
    bn = loft_rings(H("bonnet"), c, [[(x * k, y, z) for (x, z) in ((-.52, 1.00), (-.56, 1.34), (-.50, 1.60), (-.34, 1.70), (.34, 1.70), (.50, 1.60), (.56, 1.34), (.52, 1.00))] for (y, k) in ((-3.72, .96), (-3.60, 1.0), (-2.05, 1.14))], mat="vp", bev=.016); gr = Bits(); [gr.box((.030, .03, .46), (-.42 + i * .084, -3.735, 1.30)) for i in range(11)]; gr.box((1.02, .03, .05), (0, -3.735, 1.545)); gr.box((1.02, .03, .05), (0, -3.735, 1.055)); gr.done(H("grille"), c, "vpd"); box(H("pit"), c, (.96, .01, .50), (0, -3.722, 1.30), mat="dark", bev=0.0)
    cab = prism(H("cabwall"), c, rpoly([(-2.10, 1.02, 0), (-2.10, 1.66, .03), (-1.86, 2.44, .10), (-.72, 2.46, .12), (-.62, 2.30, .08), (-.62, 1.02, 0)], 5), 2.16, mat="vp", bev=.050)
    for s in (-1, 1):
        prism(H("fender"), c, [(-3.44, 1.02), (-3.34, 1.28), (-3.06, 1.46), (-2.30, 1.48), (-1.98, 1.26), (-1.84, .94), (-1.88, .92), (-2.02, 1.23), (-2.32, 1.44), (-3.04, 1.42), (-3.30, 1.25), (-3.40, 1.00)], .52, x=s * .84, mat="vp", bev=.010); lamp(c, H, (s * .86, -3.50, 1.30), .095, guard=True); box(H("lampbox"), c, (.20, .14, .20), (s * .86, -3.40, 1.30), mat="vp", bev=.020)
        o = box(H("windscreen"), c, (.86, .03, .54), (0, 0, 0), mat="lens", bev=.006); sl = math.atan2(.24, .78); o.matrix_basis = Matrix.Translation((s * .48, -2.006, 2.06)) @ Matrix.Rotation(-sl, 4, 'X'); q = Bits(); [q.box((.94, .04, .035), (0, -.005, k * .285)) for k in (-1, 1)]; [q.box((.035, .04, .58), (k * .445, -.005, 0)) for k in (-1, 1)]; q.tube([(-.26, -.03, -.24), (.12, -.04, .18)], .010, 6); o = q.done(H("winframe"), c, "vpd"); o.matrix_basis = Matrix.Translation((s * .48, -2.006, 2.06)) @ Matrix.Rotation(-sl, 4, 'X')
        box(H("doorplate"), c, (.03, .96, 1.24), (s * 1.085, -1.34, 1.76), mat="vp", bev=.016); box(H("gsglass"), c, (.02, .74, .42), (s * 1.10, -1.32, 2.14), mat="lens", bev=.004); q = Bits(); [q.box((.03, .80, .035), (s * 1.104, -1.32, z)) for z in (1.91, 2.37)]; [q.box((.03, .035, .48), (s * 1.104, y, 2.14)) for y in (-1.71, -.93)]; q.box((.035, .15, .04), (s * 1.115, -.98, 1.70)); [q.cyl((s * 1.11, -1.84, z - .06), (s * 1.11, -1.84, z + .06), .020, 8) for z in (1.40, 2.00)]; q.done(H("hinge"), c, "vpd"); q = Bits(); q.tube([(s * 1.06, -2.02, 2.10), (s * 1.34, -2.14, 2.14), (s * 1.34, -2.14, 1.84), (s * 1.06, -2.04, 1.80)], .013, 6); q.box((.18, .03, .32), (s * 1.36, -2.15, 1.99)); q.done(H("mirror"), c, "vpd"); step_ladder(c, H, s, 1.04, -1.34, .60, .98)
        prism(H("mudguard"), c, [(YS[1] - .74, .90), (YS[1] - .52, 1.28), (YS[2] + .52, 1.28), (YS[2] + .74, .90), (YS[2] + .71, .88), (YS[2] + .50, 1.25), (YS[1] - .50, 1.25), (YS[1] - .71, .88)], .40, x=s * 1.0, mat="vpd", bev=.004); lamp(c, H, (s * .92, 3.57, .98), .050, (0, 1, 0), "lensr"); box(H("tailbox"), c, (.24, .06, .14), (s * .92, 3.54, .98), mat="vpd", bev=.008); lathe(H("tank"), c, [(-.50, 0), (-.50, .27), (-.46, .30), (.42, .30), (.46, .27), (.46, 0)], 30, x=s * .88, z=.90, axis="Y", mat="vp", bev=0.0); q = Bits(); [q.tube([(s * .88 + .31 * math.cos(a), y, .90 + .31 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 17)], .010, 6) for y in (-.28, .24)]; q.done(H("shelflug"), c, "vpd")
    box(H("bumper"), c, (2.10, .16, .24), (0, -3.78, .84), mat="vp", bev=.018); tow_eyes(c, H, .44, -3.80, .86); box(H("plate"), c, (1.60, .96, .03), (0, -1.28, 2.46), mat="vp", bev=.012); hatch(c, H, -.42, -1.24, 2.46, .25, handle=90); GR_["spare"] = Matrix.Translation((.62, -.30, 1.66)) @ Matrix.Rotation(math.pi / 2, 4, 'Z'); box(H("cargo"), c, (.72, .40, .92), (-.44, -.30, 1.62), mat="vp", bev=.020)
    lathe(H("exhaust"), c, [(1.30, 0), (1.30, .09), (1.36, .11), (2.10, .11), (2.16, .07), (2.60, .055), (2.60, 0)], 22, x=-.98, z=-.34, axis="Z", mat="hot_metal", bev=0.0); box(H("bed"), c, (2.10, 3.40, .09), (0, 1.78, 1.30), mat="vp", bev=.012); bolts_at(c, H, [(s * .98, y, 1.345) for s in (-1, 1) for y in np.linspace(.2, 3.3, 9)], (0, 0, 1)); q = Bits(); [q.cyl((s * .96, 3.40, .66), (s * .96, 3.40, 1.26), .055, 14) for s in (-1, 1)]; [q.cyl((s * .96, 3.40, .62), (s * .96, 3.40, .66), .12, 20) for s in (-1, 1)]; q.done(H("jacks"), c, "vpd"); whip(c, H, (.98, -.66, 2.34), 2.2)
    truck_bits(c, H, X, YS, -3.4, 3.4, (.12, 3.4, 1.00, 1.345)); tx, ty = GR_T; P = lambda x, y, z: Vector((tx + x, ty + y, z)); lathe(T("ring"), c, [(1.33, 0), (1.33, .66), (1.42, .66), (1.44, .62), (1.44, 0)], 52, x=tx, z=ty, axis="Z", mat="vpd", bev=.005); box(T("body"), c, (1.20, 1.30, .16), P(0, .10, 1.50), mat="vp", bev=.016)
    cab_lines(c, H, 1.08, -1.9, -.72, 1.12, 2.34)
    for s in (-1, 1): prism(T("body"), c, [(ty - .30, 1.56), (ty + .62, 1.56), (ty + .50, 1.96), (ty + .10, 1.96)], .09, x=tx + s * .52, mat="vp", bev=.014)
    q = Bits(); q.cyl(P(-.72, .10, 1.58), P(-.72, .10, 1.74), .17, 22); q.cyl(P(-.84, .10, 1.74), P(-.60, .10, 1.74), .030, 10); q.done(T("rams"), c, "vpd"); box(T("gsight"), c, (.16, .22, .28), P(-.82, -.34, 1.86), mat="vpd", bev=.014)
    # forty tubes: four rows of ten, three bands round them
    GR_["trun"] = (tx, ty + .30, 1.92); gz = 2.24; y0, y1 = ty - 1.55, ty + 1.48; tb = Bits(); ds = Bits(); nose = Bits(); W_ = .148
    for i in range(10):
        for j in range(4): x, z = tx + (i - 4.5) * W_, gz + (j - 1.5) * W_; tb.cyl((x, y0, z), (x, y1, z), .070, 14); ds.cyl((x, y1 - .002, z), (x, y1 + .004, z), .058, 12); ds.cyl((x, y0 + .004, z), (x, y0 - .004, z), .060, 12); nose.cyl((x, y0 - .004, z), (x, y0 - .03, z), .050, 12, .018)
    tb.done(G("tubes"), c, "vp"); ds.done(G("tubeback"), c, "dark"); nose.done(G("tubenose"), c, "vpd"); fr = Bits()
    for y in (y0 + .22, ty - .10, ty + .92): fr.box((1.56, .09, .05), (tx, y, gz - .32)); fr.box((1.56, .09, .05), (tx, y, gz + .32)); [fr.box((.05, .09, .68), (tx + s * .765, y, gz)) for s in (-1, 1)]
    for s in (-1, 1): fr.box((.08, 1.60, .10), (tx + s * .52, ty + .42, gz - .38))
    fr.done(G("podframe"), c, "vpd", .008); GR_["muzzle"] = (tx, y0 - .05, gz); roll(c, H, (-.60, 3.28, 1.43), (.60, 3.28, 1.43), .085); jerry(c, H, (-.96, .30, 1.58)); towcable(c, H, [(1.0, .3, 1.38), (1.02, 1.2, 1.38), (1.0, 2.4, 1.38), (.88, 3.2, 1.38)], r=.015); proto_wheel(c, WR_, .34, nuts=8, rim=.50)
def run_grad(bake, size, do_prev=True, S=S_DEFAULT): GR_["drv"] = (.46, -1.4, 1.3); return run_w8("TLN_Grad", build_grad, GR_, GR_T, 1.38, (0, -1.9, 2.5), (.70, .3, 1.45, .8), (.86, -3.52, 1.30), (.92, 3.58, .98), bake, size, do_prev, S, rear=5.2, steer=(1.0, 0, 0))


# ================================================================================================ Jan 1 2027: F-35B (Pacific Coalition) and MiG-29K (Iron Pact)
# Parts: Body, Gear (the wheels: the game hides them in the air), Missile1..4 under the wings. Guns fire from a fixed pod / the wing root.
AIR_HARD |= {"intake", "pylon", "wedge"}
def foil_h(f, t): return 5 * t * (0.2969 * math.sqrt(max(f, 0)) - 0.126 * f - 0.3516 * f ** 2 + 0.2843 * f ** 3 - 0.1036 * f ** 4)
def wing_z(secs, z, thick):
    """the height of a wing's skin at (x, y), +1 = top, -1 = under it"""
    def f(x, y, up=1):
        x = abs(x); k = 0
        while k < len(secs) - 2 and secs[k + 1][0] < x: k += 1
        (x0, a0, b0, d0), (x1, a1, b1, d1) = secs[k], secs[k + 1]; u = min(max((x - x0) / (x1 - x0), 0), 1); a, b, d = a0 + (a1 - a0) * u, b0 + (b1 - b0) * u, d0 + (d1 - d0) * u; ch = b - a; return z + d + up * foil_h(min(max((y - a) / ch, 0), 1), max(thick * ch, .050))
    def at(x, q): # a place along the chord, 0 front edge .. 1 back edge
        x = abs(x); k = 0
        while k < len(secs) - 2 and secs[k + 1][0] < x: k += 1
        (x0, a0, b0, _), (x1, a1, b1, _) = secs[k], secs[k + 1]; u = min(max((x - x0) / (x1 - x0), 0), 1); a, b = a0 + (a1 - a0) * u, b0 + (b1 - b0) * u; return a + (b - a) * q
    return f, at
def wing_skin(c, N, secs, z, thick, x0, x1, spars, ribs, hinge=None, lead=None, panels=()):
    """lines, rivets, hinges, round covers and discharge wicks on both sides of a wing"""
    f, at = wing_z(secs, z, thick); ln = Bits(); rv = Bits(); hb = Bits(); xs = np.linspace(x0, x1, 15)
    for s in (-1, 1):
        for up in (1, -1):
            P = lambda x, y, h=0: Vector((s * x, y, f(x, y, up) + up * h))
            for q in list(spars) + [v for v in (hinge, lead) if v]:
                L = [P(x, at(x, q), .001) for x in xs]; ln.tube(L, .0055 if q not in (hinge, lead) else .010, 5)
            for q in spars:
                for x in np.linspace(x0, x1, 34): y = at(x, q) + .045; p = P(x, y); rv.cyl(p - Vector((0, 0, up * .004)), p + Vector((0, 0, up * .004)), .0075, 6)
            for x in ribs:
                qs = np.linspace(.06, .96, 12); ln.tube([P(x, at(x, q), .001) for q in qs], .0055, 5)
                for q in np.linspace(.08, .94, 22): p = P(x + .045, at(x + .045, q)); rv.cyl(p - Vector((0, 0, up * .004)), p + Vector((0, 0, up * .004)), .0075, 6)
            for (x, q, w, l) in panels:
                y = at(x, q); cs = [P(x + a * w / 2, y + b * l / 2, .002) for (a, b) in ((-1, -1), (1, -1), (1, 1), (-1, 1), (-1, -1))]; ln.tube(cs, .0055, 5); [rv.cyl(P(x + a * w * .42, y + b * l * .42) - Vector((0, 0, up * .004)), P(x + a * w * .42, y + b * l * .42) + Vector((0, 0, up * .005)), .010, 6) for a in (-1, 0, 1) for b in (-1, 1)]
            if hinge:
                for x in np.linspace(x0 + .25, x1 - .2, 5): p = P(x, at(x, hinge)); hb.box((.07, .20, .030), p); hb.cyl(p + Vector((-.05, 0, up * .012)), p + Vector((.05, 0, up * .012)), .016, 8)
        for x in np.linspace(x0 + .3, x1 - .1, 6): y = at(x, .995); hb.cyl((s * x, y, f(x, y)), (s * x, y + .14, f(x, y)), .005, 5)
    ln.done(N("lines"), c, "vpd"); rv.done(N("rivets"), c, "vpd"); hb.done(N("hinges"), c, "vpd")
def on_skin(cols, x, y, top=True):
    zb, zt, hw, zc, pu, pd = at_station(cols, y); k = min(abs(x) / max(hw, 1e-6), .9999); return zc + (zt - zc) * (1 - k ** pu) ** (1 / pu) if top else zc - (zc - zb) * (1 - k ** pd) ** (1 / pd)
def skin_line(c, N, cols, pts, top=True, r=.0065, closed=True, riv=.0, mirror=True):
    """a line on the back or the belly through (x, y) places, with rivets inside it"""
    b = Bits(); q = Bits(); pts = pts + [pts[0]] if closed else pts
    for s in ((1, -1) if mirror else (1,)):
        L = []
        for (p0, p1) in zip(pts, pts[1:]): n = max(2, int(math.hypot(p1[0] - p0[0], p1[1] - p0[1]) / .12)); L += [(p0[0] + (p1[0] - p0[0]) * i / n, p0[1] + (p1[1] - p0[1]) * i / n) for i in range(n)]
        L.append(pts[-1]); V = [Vector((s * x, y, on_skin(cols, x, y, top) + (.001 if top else -.001))) for (x, y) in L]; b.tube(V, r, 5)
        if riv:
            cx, cy = sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts)
            for (x, y) in L[::1]: u = Vector((cx - x, cy - y)); d = u.length; x2, y2 = x + u.x / d * riv, y + u.y / d * riv; z = on_skin(cols, x2, y2, top); k = 1 if top else -1; q.cyl((s * x2, y2, z - k * .004), (s * x2, y2, z + k * .005), .0080, 6)
    b.done(N("lines"), c, "vpd"); q.done(N("rivets"), c, "vpd") if riv else q.b.free()
def fuselage_skin(c, N, cols, sides, rings_):
    """covers with rivets on both flanks: sides = (y0, y1, z0, z1)"""
    for s in (-1, 1):
        for (y0, y1, z0, z1) in sides: seam(c, N, cols, [(y0, z0), (y1, z0), (y1, z1), (y0, z1)], s, r=.0060); rivets(c, N, cols, [(y, z) for y in np.linspace(y0 + .06, y1 - .06, max(3, int((y1 - y0) / .11))) for z in (z0 + .045, z1 - .045)], s, r=.0080)
    for y in rings_:
        b = Bits(); [b.cyl(p - n * .003, p + n * .005, .0080, 6) for (p, n) in [(skin(cols, y + .06, 2 * math.pi * k / 56), skin_n(cols, y + .06, 2 * math.pi * k / 56)) for k in range(56)]]; b.done(N("rivets"), c, "vpd")
def fin_skin(c, N, s, x0, x1, root, tip, z0, z1, th, rudder=.72):
    ln = Bits(); rv = Bits(); hb = Bits(); g = lambda f: (x0 + (x1 - x0) * f, root[0] + (tip[0] - root[0]) * f, root[1] + (tip[1] - root[1]) * f, z0 + (z1 - z0) * f)
    for o in (-1, 1):
        def P(f, q, h=.001): x, a, b, z = g(f); ch = b - a; return Vector((s * x + o * (foil_h(q, max(th * ch, .045)) + h), a + ch * q, z))
        for q in (.16, .42, rudder): ln.tube([P(f, q) for f in np.linspace(.04, .97, 12)], .010 if q == rudder else .0055, 5); [rv.cyl(P(f, q + .03, -.004), P(f, q + .03, .005), .0075, 6) for f in np.linspace(.05, .95, 26)]
        for f in (.10, .36, .62, .88): ln.tube([P(f, q) for q in np.linspace(.05, .95, 9)], .0055, 5); [rv.cyl(P(f + .02, q, -.004), P(f + .02, q, .005), .0075, 6) for q in np.linspace(.08, .92, 16)]
        for f in (.2, .5, .8): p = P(f, rudder, .004); hb.box((.03, .18, .06), p)
    ln.done(N("lines"), c, "vpd"); rv.done(N("rivets"), c, "vpd"); hb.done(N("hinges"), c, "vpd")
def nozzle_inside(c, H, x, y, z, r0, r1, L):
    """the burner: a ring of plates, three flame rings on spokes, the turbine's blades at the end"""
    b = Bits(); [b.bar((x + r0 * math.cos(a), y, z + r0 * math.sin(a)), (x + r1 * math.cos(a), y + L, z + r1 * math.sin(a)), r1 * .30, .010, (math.cos(a), 0, math.sin(a))) for a in np.linspace(0, 2 * math.pi, 21)[:-1]]; [b.tube([(x + r0 * k * math.cos(a), y + .05, z + r0 * k * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 29)], .016, 6) for k in (.35, .62, .88)]; [b.cyl((x, y + .05, z), (x + r0 * .95 * math.cos(a), y + .05, z + r0 * .95 * math.sin(a)), .010, 6) for a in np.linspace(0, 2 * math.pi, 9)[:-1]]; b.done(H("burner"), c, "hot_metal"); q = Bits(); [q.bar((x + r0 * .2 * math.cos(a), y + .012, z + r0 * .2 * math.sin(a)), (x + r0 * .9 * math.cos(a), y + .012, z + r0 * .9 * math.sin(a)), .05, .006, (0, 1, .5)) for a in np.linspace(0, 2 * math.pi, 27)[:-1]]; q.cyl((x, y - .02, z), (x, y + .09, z), r0 * .2, 18, .02); q.done(H("turbine"), c, "steel")
def wing(c, N, what, secs, z, mat="vp", thick=.045, n=30):
    """a flat wing through sections (x, leading edge y, trailing edge y, dz)"""
    for s in (-1, 1):
        rings = []
        for (x, a, b, dz) in secs: ch = b - a; rings.append([(s * x, a + q, z + dz + h) for (q, h) in foil(ch, max(thick * ch, .050), n)])
        loft_rings(N(what), c, rings, mat=mat, bev=0.0)
def wing_lines(c, N, s, pts, z):
    b = Bits(); [b.bar((s * p[0], p[1], z), (s * q[0], q[1], z), .014, .012) for (p, q) in pts]; b.done(N("seam"), c, "vpd")
def tail_fin(c, N, s, x0, x1, root, tip, z0, z1, th=.055):
    rings = []
    for k in range(9): f = k / 8; a, b = root[0] + (tip[0] - root[0]) * f, root[1] + (tip[1] - root[1]) * f; rings.append([(s * (x0 + (x1 - x0) * f) + h, a + q, z0 + (z1 - z0) * f) for (q, h) in foil(b - a, max(th * (b - a), .045), 30)])
    loft_rings(N("fin"), c, rings, mat="vp", bev=0.0)
def jet_gear(c, nose, main, r=.34):
    """three legs with doors: their own part, the game puts it away in the air"""
    N = lambda w: nm("Gear", "Hull", w); b = Bits()
    (ny, nz), (mx, my, mz) = nose, main; b.cyl((0, ny, r), (0, ny + .10, nz), .062, 14); b.cyl((0, ny, r * .9), (0, ny + .05, nz * .6), .085, 14); b.cyl((0, ny + .05, nz * .55), (0, ny + .62, nz), .035, 10); [b.cyl((s * .15, ny, r), (0, ny, r), .035, 10) for s in (-1, 1)]; [air_wheel(c, N, (s * .17, ny, r), r, .17) for s in (-1, 1)]
    for s in (-1, 1): b.cyl((s * mx, my, r * 1.1), (s * (mx - .12), my - .02, mz), .075, 14); b.cyl((s * mx, my, r * 1.0), (s * (mx - .07), my, mz * .62), .100, 14); b.cyl((s * (mx - .05), my, mz * .5), (s * (mx - .55), my + .1, mz), .040, 10); b.cyl((s * mx, my, r * 1.15), (s * (mx + .20), my, r * 1.15), .05, 12); air_wheel(c, N, (s * (mx + .18), my, r * 1.15), r * 1.15, .26)
    for (x, y, z, k) in ((0, ny, r, 1), (mx, my, r * 1.1, 1), (-mx, my, r * 1.1, 1)):
        b.bar((x - .05, y + .07, z + .10), (x, y + .24, z + .26), .05, .022); b.bar((x, y + .24, z + .26), (x - .0, y + .07, z + .44), .05, .022); b.cyl((x - .05, y + .24, z + .26), (x + .05, y + .24, z + .26), .020, 8); [b.cyl((x, y + .02, zz), (x, y + .02, zz + .03), .100, 18) for zz in (z + .46, z + .60, z + .80)]
    b.done(N("leg"), c, "alu"); h = Bits()
    for (x, y, z, t) in ((.03, ny - .07, r, nz), (mx + .04, my - .09, r * 1.1, mz), (-mx - .04, my - .09, r * 1.1, mz)): h.tube(smooth([(x, y, z), (x + .03, y - .05, z + .25), (x, y, z + .5), (x - .02, y - .02, t - .05)], 6), .010, 6); h.tube(smooth([(x - .05, y, z), (x - .08, y - .03, z + .3), (x - .05, y, z + .55), (x - .05, y, t - .05)], 6), .008, 6)
    h.done(N("hoses"), c, "hose"); d = Bits(); [d.cyl((s * .22, ny + .3, nz - .28), (s * .05, ny + .32, nz - .05), .016, 8) for s in (-1, 1)]; [d.cyl((s * (mx + .28), my, mz - .34), (s * (mx + .02), my, mz - .1), .018, 8) for s in (-1, 1)]; [d.cyl((s * .26, ny + yy, nz - .36 + zz), (s * .262, ny + yy, nz - .36 + zz), .010, 6) for s in (-1, 1) for yy in np.linspace(-.2, .8, 9) for zz in (0, .32)]; d.done(N("doorarms"), c, "steel"); [box(N("geardoor"), c, (.03, 1.10, .46), (s * .24, ny + .30, nz - .20), mat="vp", bev=.008) for s in (-1, 1)]; [box(N("geardoor"), c, (.03, 1.20, .60), (s * (mx + .30), my, mz - .26), mat="vp", bev=.008, rot=(0, s * R(8), 0)) for s in (-1, 1)]
def jet_cockpit(c, hull, y0, y1, z0, z1, w, seat):
    cut(hull, box("tCock", c, (w * 2, y1 - y0, z1 - z0), (0, (y0 + y1) / 2, (z0 + z1) / 2), mat="interior", bev=0.0)); C = lambda w_: nm("Body", "Cabin", w_); pilot_seat(c, C, *seat); cab_panel(c, C, 0, y0 + .22, z0 + .42, w * 1.7, 2); [box(C("console"), c, (.16, (y1 - y0) * .6, .30), (s * (w - .09), (y0 + y1) / 2 - .1, z0 + .22), mat="polymer", bev=.012) for s in (-1, 1)]; b = Bits(); b.cyl((0, seat[1] - .46, z0 + .05), (0, seat[1] - .44, z0 + .44), .020, 8); b.box((.05, .05, .12), (0, seat[1] - .44, z0 + .48)); b.done(C("stick"), c, "polymer")
def bomb_rack(c, H, k, x, y, z, L=2.5, r=.090, body="missile", fins=True):
    """a pylon with a guided missile on it; the missile is its own part"""
    s = 1 if x > 0 else -1; prism(H("pylon"), c, rpoly([(y - .70, z + .20, 0), (y + .78, z + .20, 0), (y + .60, z + .52, 0), (y - .30, z + .52, 0)], 3), .10, x=x, mat="vp", bev=.010); M = lambda w: nm("Missile%d" % k, "Hull", w); lathe(M("body"), c, [(y - L / 2, 0), (y - L / 2 + .05, r * .55), (y - L / 2 + .20, r), (y + L / 2 - .04, r), (y + L / 2, r * .8), (y + L / 2, 0)], 26, x=x, z=z + .08, axis="Y", mat=body, bev=0.0); lathe(M("glass"), c, [(y - L / 2 - .002, 0), (y - L / 2 + .05, r * .56), (y - L / 2 + .07, r * .56), (y - L / 2 + .07, 0)], 22, x=x, z=z + .08, axis="Y", mat="lens", bev=0.0); b = Bits()
    for (yy, hh, ll) in ((y - L * .16, .22, .22), (y + L * .42, .24, .26)):
        for a in (45, 135, 225, 315): d = Vector((math.cos(R(a)), 0, math.sin(R(a)))); p = Vector((x, yy, z + .08)); b.bar(p + d * r * .8, p + d * (r + hh), .012, ll, (0, 1, 0))
    b.done(M("fins"), c, body); q = Bits(); [q.tube([(x + (r + .004) * math.cos(a), yy, z + .08 + (r + .004) * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 17)], .006, 5) for yy in (y - L * .28, y + L * .2)]; q.done(M("band"), c, "tipy"); return {"pos": (x, y, z + .08), "kind": "missile"}

F3C = [(-7.80, 2.02, 2.06, .02, 2.04, 2, 2), (-7.55, 1.94, 2.15, .15, 2.04, 2.0, 2.0), (-7.0, 1.82, 2.30, .36, 2.03, 2.0, 2.2), (-6.0, 1.66, 2.54, .66, 2.02, 2.0, 2.4), (-5.0, 1.52, 2.76, .92, 2.02, 2.1, 2.6), (-4.0, 1.42, 2.92, 1.10, 2.04, 2.2, 2.9), (-3.0, 1.36, 3.02, 1.34, 2.08, 2.4, 3.2), (-2.0, 1.34, 3.10, 1.66, 2.12, 2.6, 3.4), (-.8, 1.33, 3.16, 1.90, 2.15, 2.8, 3.6), (1.0, 1.34, 3.12, 1.96, 2.16, 2.8, 3.6), (2.8, 1.40, 2.96, 1.88, 2.15, 2.8, 3.4), (4.4, 1.52, 2.76, 1.56, 2.13, 2.6, 2.9), (5.6, 1.64, 2.62, 1.06, 2.12, 2.3, 2.4), (6.5, 1.72, 2.54, .68, 2.12, 2.0, 2.0)]
F3_ = {}
def build_f35(c):
    KINDS["vp"].update(camo=1, camo2=(P0 * .88,) * 3, camoscale=.16)   # one grey, hardly any pattern
    H = lambda w: nm("Body", "Hull", w); hull = loft_rings(H("fuselage"), c, stations(F3C, -7.80, 6.5, .13, 64), mat="vp", bev=0.0)
    # the intakes: slanted boxes that grow out of the sides, black inside
    for s in (-1, 1):
        rr = []
        for (y, x0, x1, z0, z1) in ((-4.10, .96, 1.52, 1.62, 2.44), (-3.4, .96, 1.74, 1.50, 2.52), (-2.2, 1.0, 1.98, 1.40, 2.56), (-.6, 1.0, 2.06, 1.36, 2.52), (1.6, 1.0, 2.04, 1.38, 2.42), (3.4, .9, 1.80, 1.50, 2.34)):
            sk = .26 if y < -4 else .16 if y < -3 else 0; rr.append([(s * x0, y + sk, z0 + .06), (s * (x0 + .1), y + sk, z0), (s * (x1 - .18), y, z0 + .02), (s * x1, y - sk * .2, z0 + .26), (s * (x1 - .04), y - sk, z1 - .22), (s * (x1 - .22), y - sk, z1), (s * x0, y - sk * .4, z1 - .02)])
        o = loft_rings(H("intake"), c, rr, mat="vp", bev=.012); a = rr[0]; m = sum((Vector(p) for p in a), Vector()) / 7; loft_rings(H("intakedark"), c, [[tuple(m + (Vector(p) - m) * .90 + Vector((0, d, 0))) for p in a] for d in (-.012, .004)], mat="dark", bev=0.0)
        lp = Bits(); L = [tuple(m + (Vector(p) - m) * .96 + Vector((0, -.012, 0))) for p in a]; lp.tube(L + [L[0]], .018, 6); lp.done(H("lip"), c, "vpd")
    N = H; WG = [(1.70, -1.55, 4.00, 0), (2.6, -.60, 3.86, .01), (3.9, .78, 3.64, .02), (5.25, 2.20, 3.42, .03), (5.38, 2.52, 3.38, .03)]; SG = [(1.10, 4.75, 7.30, 0), (1.9, 5.25, 7.52, 0), (3.30, 6.42, 7.66, 0), (3.38, 6.66, 7.60, 0)]; wing(c, N, "wing", WG, 2.34, thick=.046); wing(c, N, "stab", SG, 2.16, thick=.044)
    wing_skin(c, N, WG, 2.34, .046, 2.05, 5.20, (.28, .46, .62), (2.35, 3.05, 3.75, 4.45, 5.05), hinge=.80, lead=.10, panels=((2.7, .37, .30, .42), (3.4, .54, .28, .36), (4.1, .37, .26, .32), (4.75, .54, .22, .26))); wing_skin(c, N, SG, 2.16, .044, 1.45, 3.25, (.30, .58), (1.7, 2.3, 2.9), panels=((2.0, .44, .24, .30),))
    for s in (-1, 1):
        FN = (1.22, 2.02, (3.30, 6.15), (5.55, 6.72), 2.58, 4.42); tail_fin(c, N, s, *FN); fin_skin(c, N, s, *FN, .055); b = Bits(); b.cyl((s * 5.38, 2.55, 2.37), (s * 5.38, 3.30, 2.37), .035, 8); b.done(H("wingtip"), c, "vpd")
        for y in (4.95, 5.35): q = Bits(); q.cyl((s * 1.60, y, 2.60), (s * 1.60, y + .3, 2.60), .06, 12); q.done(H("bump"), c, "vp")
        lamp(c, H, (s * 5.34, 2.44, 2.37), .035, (0, -1, 0), "lensr" if s > 0 else "lensg")
        for (y, z, L) in ((-5.3, 2.10, .50), (4.6, 2.20, .60)): P, N_ = patch(F3C, [(y, z), (y + L, z), (y + L, z + .07), (y, z + .07)], "yz", s, n=(6, 2), rnd=.1); sheet(H("formlight"), c, P, N_, -.004, .008, "lightglass")   # unlit strips
        # bolts round the intake and along its edges
        q = Bits(); [q.cyl((s * 2.045, y, z), (s * 2.065, y, z), .010, 6) for y in np.linspace(-1.9, 1.5, 24) for z in (1.72, 2.20)]; [q.bar((s * 2.056, y, 1.68), (s * 2.056, y, 2.24), .010, .012) for y in (-1.95, -1.0, -.1, .8, 1.6)]; q.done(H("intakebits"), c, "vpd")
    fuselage_skin(c, N, F3C, ((-6.9, -6.35, 1.92, 2.20), (-6.2, -5.5, 1.84, 2.20), (-5.4, -4.7, 1.74, 2.12), (-5.35, -4.75, 2.20, 2.44), (4.5, 5.2, 1.84, 2.36), (5.3, 5.95, 1.88, 2.32)), (-6.3, -3.1, .2, 2.2, 4.1, 5.6))
    # the belly: two weapon bays with saw-toothed doors, gear bays, covers. The back: covers on both sides of the spine
    for (x0, x1) in ((.28, .76), (.80, 1.28)): skin_line(c, N, F3C, [(x0, -1.9), ((x0 + x1) / 2, -2.06), (x1, -1.9), (x1, 1.5), ((x0 + x1) / 2, 1.66), (x0, 1.5)], False, riv=.05)
    skin_line(c, N, F3C, [(.04, -5.3), (.26, -5.3), (.26, -4.2), (.04, -4.2)], False, riv=.04); skin_line(c, N, F3C, [(.30, 2.1), (1.10, 2.1), (1.02, 3.3), (.30, 3.3)], False, riv=.05); skin_line(c, N, F3C, [(.20, 3.7), (.80, 3.7), (.62, 5.1), (.20, 5.1)], False, riv=.05)
    for q in ([(.72, -2.3), (1.20, -2.1), (1.30, -1.2), (.78, -1.2)], [(.78, -1.0), (1.35, -1.0), (1.35, .1), (.78, .1)], [(.44, .9), (1.05, .9), (1.05, 2.0), (.44, 2.0)], [(.36, 2.3), (1.0, 2.3), (.88, 3.4), (.36, 3.4)], [(.24, 3.9), (.76, 3.9), (.58, 5.2), (.24, 5.2)], [(1.45, -.9), (1.72, -.9), (1.72, .6), (1.45, .6)]): skin_line(c, N, F3C, q, True, riv=.05)
    # the fan behind the cockpit under its big door, panels, the engine's nozzle with its teeth
    o = loft_rings(H("plateside"), c, [[(x * k, y, z) for (x, z) in ((-.64, 2.98), (-.60, 3.14), (-.30, 3.22), (.30, 3.22), (.60, 3.14), (.64, 2.98))] for (y, k) in ((-2.62, .86), (-2.50, 1.0), (-.92, 1.0), (-.80, .90))], mat="vp", bev=.014); ringseam(c, N, F3C, (-6.3, -3.1, .2, 2.2, 4.1, 5.6))
    b = Bits(); [b.bar((s * .62, y0, 3.10), (s * .62, y1, 3.10), .012, .02) for s in (-1, 1) for (y0, y1) in ((-.5, .8),)]; b.done(H("seams"), c, "vpd"); louvres(c, H, -.34, .34, -.30, .62, 3.12, 8, tilt=30)
    revolve(H("nozzle"), c, [(6.30, .56), (6.30, .70), (6.9, .66), (7.55, .52), (7.78, .47), (7.74, .44), (7.0, .54)], 48, x=0, z=2.13, axis="Y", mat="hot_metal", bev=.004); q = Bits(); [q.bar((.66 * math.cos(a), 6.9, 2.13 + .66 * math.sin(a)), (.475 * math.cos(a), 7.74, 2.13 + .475 * math.sin(a)), .11, .016, (math.cos(a), 0, math.sin(a))) for a in np.linspace(0, 2 * math.pi, 17)[:-1]]; q.done(H("petals"), c, "hot_metal"); lathe(H("nozzledark"), c, [(6.6, 0), (6.6, .52), (6.66, .52), (6.66, 0)], 36, x=0, z=2.13, axis="Y", mat="dark", bev=0.0); nozzle_inside(c, H, 0, 6.68, 2.13, .50, .45, 1.0)
    # cockpit: a one-piece canopy with one bow in it
    jet_cockpit(c, hull, -5.45, -3.45, 2.06, 3.2, .42, (0, -4.15, 2.06, .46)); dome(c, "Body", [(-5.95, 2.54, 2.58, .16, 2.1), (-5.6, 2.56, 2.86, .36, 2.2), (-5.1, 2.60, 3.14, .46, 2.2), (-4.5, 2.68, 3.34, .50, 2.2), (-3.9, 2.78, 3.40, .50, 2.2), (-3.3, 2.90, 3.34, .44, 2.2), (-2.75, 3.00, 3.20, .30, 2.1)], (0, 2, 6), ((0, 0, 6), (16, 0, 6)), r=.020)
    q = (0, -6.55, 1.72); b = Bits(); b.done(H("nothing"), c, "vpd") if False else None; o = plan_loft(H("wedge"), c, [(1.60, [(-.17, -6.72), (.17, -6.72), (.20, -6.25), (-.20, -6.25)]), (1.80, [(-.24, -6.80), (.24, -6.80), (.27, -6.18), (-.27, -6.18)])], mat="lens", bev=.006)
    # the gun in a pod under the belly, four missiles
    lathe(H("gunpod"), c, [(-2.90, 0), (-2.80, .10), (-2.50, .20), (-2.1, .25), (.2, .25), (.9, .16), (1.3, .03), (1.3, 0)], 32, x=0, z=1.20, axis="Y", mat="vp", bev=0.0); g = Bits(); [g.cyl((.035 * math.cos(a), -2.70, 1.20 + .035 * math.sin(a)), (.035 * math.cos(a), -3.02, 1.20 + .035 * math.sin(a)), .016, 8) for a in np.linspace(0, 2 * math.pi, 5)[:-1]]; g.done(H("gunbarrel"), c, "gunsteel"); F3_["m"] = {k: bomb_rack(c, H, k, x, y, 1.66) for (k, x, y) in ((1, 2.75, 1.35), (2, -2.75, 1.35), (3, 3.95, 2.20), (4, -3.95, 2.20))}
    jet_gear(c, (-4.95, 1.56), (1.78, 1.95, 1.50)); b = Bits(); b.cyl((0, -7.78, 2.04), (0, -8.02, 2.04), .012, 6); b.done(H("probe"), c, "gunsteel")

MGC = [(-8.60, 2.10, 2.14, .02, 2.12, 2, 2), (-8.3, 2.02, 2.26, .14, 2.13, 2, 2), (-7.6, 1.86, 2.46, .33, 2.15, 2, 2), (-6.8, 1.74, 2.62, .48, 2.16, 2, 2.1), (-5.9, 1.66, 2.74, .58, 2.18, 2, 2.2), (-5.0, 1.64, 2.84, .62, 2.20, 2.1, 2.3), (-4.0, 1.68, 2.98, .62, 2.24, 2.1, 2.3), (-3.0, 1.76, 3.06, .60, 2.28, 2.0, 2.3), (-1.8, 1.90, 3.04, .58, 2.32, 2, 2.4), (.2, 2.02, 2.92, .54, 2.34, 2, 2.6), (2.4, 2.04, 2.78, .48, 2.34, 2, 2.6), (4.6, 2.06, 2.66, .40, 2.32, 2, 2.4), (6.6, 2.10, 2.56, .28, 2.30, 2, 2), (7.9, 2.16, 2.46, .14, 2.30, 2, 2)]
MG_ = {}
def build_mig(c):
    KINDS["vp"].update(camo=1, camo2=(P0 * .70,) * 3, camoscale=.20)   # two greys, large fields
    H = lambda w: nm("Body", "Hull", w); N = H; hull = loft_rings(H("fuselage"), c, stations(MGC, -8.60, 7.9, .13, 56), mat="vp", bev=0.0)
    # the body between the engines: thin at the edge, wide, it runs into the wing
    mid = [(y, hw, zt) for (y, hw, zt) in ((-4.9, .50, .10), (-4.3, .78, .13), (-3.2, 1.18, .17), (-2.0, 1.56, .21), (-.6, 1.84, .25), (1.6, 1.90, .27), (3.8, 1.88, .25), (5.6, 1.80, .20), (6.9, 1.66, .13))]; loft_rings(H("body"), c, [[(x * hw, y, 2.34 + z * zt) for (x, z) in ((1, 0), (.86, .42), (.60, .80), (.25, 1), (-.25, 1), (-.60, .80), (-.86, .42), (-1, 0), (-.86, -.5), (-.5, -.8), (.5, -.8), (.86, -.5))] for (y, hw, zt) in mid], mat="vp", bev=0.0)
    for s in (-1, 1):
        # an engine in its box: a slanted intake, a round end
        rr = []; n = 28
        for (y, w, h0, h1, p) in ((-2.55, .44, 1.10, 2.16, 5), (-2.0, .46, 1.04, 2.20, 5), (-.8, .48, 1.00, 2.26, 4.5), (1.0, .50, 1.02, 2.30, 4), (3.0, .52, 1.14, 2.34, 3.2), (4.8, .54, 1.30, 2.36, 2.6), (6.2, .53, 1.40, 2.40, 2.1), (7.0, .50, 1.44, 2.38, 2)):
            zc, hh = (h0 + h1) / 2, (h1 - h0) / 2; ring = []
            for k in range(n):
                a = 2 * math.pi * k / n; cx, sx = math.cos(a), math.sin(a); px, pz = w * math.copysign(abs(cx) ** (2 / p), cx), hh * math.copysign(abs(sx) ** (2 / p), sx); ring.append((s * .98 + px, y + (-(pz / hh) * .34 if y < -2.5 else -(pz / hh) * .12 if y < -1.9 else 0), zc + pz))
            rr.append(ring)
        loft_rings(H("nacelle"), c, rr, mat="vp", bev=0.0); a = rr[0]; m = sum((Vector(p) for p in a), Vector()) / n; loft_rings(H("intakedark"), c, [[tuple(m + (Vector(p) - m) * .88 + Vector((0, d, 0))) for p in a] for d in (-.012, .004)], mat="dark", bev=0.0); lp = Bits(); L = [tuple(m + (Vector(p) - m) * .95 + Vector((0, -.012, 0))) for p in a]; lp.tube(L + [L[0]], .020, 6); lp.done(H("lip"), c, "vpd")
        revolve(H("nozzle"), c, [(6.9, .44), (6.9, .50), (7.3, .50), (7.9, .42), (8.05, .38), (8.02, .35), (7.4, .42)], 40, x=s * .98, z=1.91, axis="Y", mat="hot_metal", bev=.004); q = Bits(); [q.bar((s * .98 + .495 * math.cos(t), 7.3, 1.91 + .495 * math.sin(t)), (s * .98 + .385 * math.cos(t), 8.03, 1.91 + .385 * math.sin(t)), .085, .014, (math.cos(t), 0, math.sin(t))) for t in np.linspace(0, 2 * math.pi, 17)[:-1]]; q.done(H("petals"), c, "hot_metal"); lathe(H("nozzledark"), c, [(7.3, 0), (7.3, .41), (7.36, .41), (7.36, 0)], 32, x=s * .98, z=1.91, axis="Y", mat="dark", bev=0.0)
        FN = (1.72, 2.02, (2.95, 6.75), (6.05, 7.35), 2.46, 4.90); tail_fin(c, N, s, *FN, .045); fin_skin(c, N, s, *FN, .045, .76); box(H("finbase"), c, (.20, 3.9, .16), (s * 1.72, 4.9, 2.50), mat="vp", bev=.030); louvres(c, H, *sorted((s * .98 - .30, s * .98 + .30)), -1.30, -.70, 2.55, 5, tilt=-30); lamp(c, H, (s * 5.80, 3.10, 2.36), .035, (0, -1, 0), "lensr" if s > 0 else "lensg")
        b = Bits(); b.cyl((s * 5.82, 3.0, 2.34), (s * 5.82, 4.15, 2.34), .04, 8); b.done(H("wingtip"), c, "vpd"); nozzle_inside(c, H, s * .98, 7.05, 1.91, .40, .36, .95)
        # covers along the engine box, flare boxes in front of the fins
        q = Bits(); rv = Bits()
        for (y0, y1, x, z0, z1) in ((-1.7, -.7, .475, 1.30, 2.00), (-.6, .6, .492, 1.30, 2.02), (.7, 1.9, .508, 1.34, 2.06), (2.0, 3.0, .520, 1.42, 2.10), (3.1, 4.3, .532, 1.56, 2.14)):
            X = s * (.98 + x + .004); [q.bar(p, e, .010, .012) for (p, e) in (((X, y0, z0), (X, y1, z0)), ((X, y0, z1), (X, y1, z1)), ((X, y0, z0), (X, y0, z1)), ((X, y1, z0), (X, y1, z1)))]; [rv.cyl((X - s * .003, y, z), (X + s * .006, y, z), .0085, 6) for y in np.linspace(y0 + .06, y1 - .06, 11) for z in (z0 + .05, z1 - .05)]
        q.done(H("lines"), c, "vpd"); rv.done(H("rivets"), c, "vpd"); box(H("boxy"), c, (.16, 1.0, .14), (s * 1.72, 2.55, 2.62), mat="vp", bev=.020); fl = Bits(); [fl.cyl((s * 1.72 + dx, 2.12 + i * .095, 2.685), (s * 1.72 + dx, 2.12 + i * .095, 2.700), .030, 10) for dx in (-.038, .038) for i in range(10)]; fl.done(H("flares"), c, "alu")
        for k in range(5): y = -3.0 + k * .36; louvres(c, H, *sorted((s * 1.02, s * 1.36)), y, y + .26, 2.505 + .006 * k, 4, tilt=-35, depth=.03)
    WM = [(1.60, -.70, 3.70, 0), (2.8, .40, 3.88, 0), (4.3, 1.80, 4.06, 0), (5.75, 3.10, 4.24, 0), (5.84, 3.34, 4.20, 0)]; SM = [(1.50, 5.60, 8.05, 0), (2.4, 6.35, 8.35, 0), (3.72, 7.50, 8.66, 0), (3.80, 7.75, 8.62, 0)]; wing(c, N, "wing", WM, 2.34, thick=.050); wing(c, N, "stab", SM, 2.10, thick=.044)
    wing_skin(c, N, WM, 2.34, .050, 2.10, 5.65, (.26, .44, .60), (2.5, 3.2, 3.9, 4.6, 5.3), hinge=.78, lead=.11, panels=((2.8, .35, .30, .40), (3.5, .52, .28, .34), (4.25, .35, .24, .30), (4.9, .52, .20, .24))); wing_skin(c, N, SM, 2.10, .044, 1.75, 3.65, (.30, .58), (2.1, 2.7, 3.3), panels=((2.4, .44, .24, .30),)); ringseam(c, N, MGC, (-7.2, -5.95, -2.9, .4, 3.0, 5.2))
    fuselage_skin(c, N, MGC, ((-7.1, -6.5, 2.02, 2.32), (-6.4, -5.7, 1.94, 2.30), (-5.6, -4.9, 1.90, 2.26), (-5.5, -4.9, 2.34, 2.56), (-4.8, -4.1, 1.92, 2.20)), (-7.2, -5.95)); skin_line(c, N, MGC, [(.05, -5.6), (.30, -5.6), (.30, -4.4), (.05, -4.4)], False, riv=.04)
    for q in ([(.06, -2.5), (.36, -2.5), (.36, -1.5), (.06, -1.5)], [(.06, -1.3), (.34, -1.3), (.34, 0), (.06, 0)], [(.06, .4), (.32, .4), (.32, 1.8), (.06, 1.8)], [(.05, 2.2), (.28, 2.2), (.26, 3.6), (.05, 3.6)]): skin_line(c, N, MGC, q, True, riv=.04)
    jet_cockpit(c, hull, -5.60, -3.60, 2.12, 3.2, .40, (0, -4.28, 2.12, .46)); dome(c, "Body", [(-6.15, 2.68, 2.72, .16, 2.1), (-5.8, 2.70, 2.98, .34, 2.1), (-5.35, 2.74, 3.22, .43, 2.1), (-4.8, 2.80, 3.40, .47, 2.1), (-4.2, 2.90, 3.46, .47, 2.1), (-3.6, 3.00, 3.42, .42, 2.1), (-3.0, 3.06, 3.26, .28, 2.1)], (0, 2, 6), ((0, 0, 6), (16, 0, 6)), r=.022)
    lathe(H("irst"), c, [(2.66, 0), (2.66, .13), (2.78, .13), (2.86, .09), (2.89, 0)], 24, x=.16, z=-6.42, axis="Z", mat="lens", bev=0.0); b = Bits(); b.cyl((0, -8.58, 2.12), (0, -9.10, 2.12), .016, 8); [b.bar((s * .40, -6.9, 2.58), (s * .40, -7.5, 2.50), .02, .05) for s in (-1, 1)]; b.done(H("probe"), c, "gunsteel"); g = Bits(); g.cyl((.96, -3.2, 2.46), (.90, -4.5, 2.44), .035, 12); g.done(H("gunbarrel"), c, "gunsteel"); box(H("gunfair"), c, (.20, 1.3, .12), (.92, -3.5, 2.48), mat="vp", bev=.030)
    MG_["m"] = {k: bomb_rack(c, H, k, x, y, 1.66, 2.7, .095) for (k, x, y) in ((1, 2.70, 1.95), (2, -2.70, 1.95), (3, 3.95, 2.75), (4, -3.95, 2.75))}; rocket_pod(c, H, (0, 1.2, 1.50), 1.9, .20, (1, 6, 12)) if False else None; jet_gear(c, (-5.05, 1.68), (1.55, 1.60, 1.20))
def run_jet(vname, build, D, guns, seat, tail, bake, size, do_prev, S):
    HARD.clear(); HARD.update(AIR_HARD); c = coll(vname); clear_coll(c); build(c); clean_tools(c); piv = {"Gear": {"pos": (0, 0, 0), "kind": "gear"}}
    for k, v in D["m"].items(): piv["Missile%d" % k] = v
    anc = {"Gun": {"pos": guns}, "Pilot": {"pos": seat}, "Jet1": {"pos": tail[0], "look": (0, 1, 0)}, "ExitL": {"pos": (2.6, seat[1], 0)}, "ExitR": {"pos": (-2.6, seat[1], 0)}}
    if len(tail) > 1: anc["Jet2"] = {"pos": tail[1], "look": (0, 1, 0)}
    for i in range(4): anc["Rail%d" % (i + 1)] = {"pos": (D["m"][i + 1]["pos"][0], D["m"][i + 1]["pos"][1] - 1.3, D["m"][i + 1]["pos"][2])}
    info, out = finish_afv(c, vname, piv, lambda c_, v, p: [], anc, size, bake, S); return info, shots_j(c, vname) if do_prev else []
def shots_j(c, name):
    T_ = (0, 0, -2.0); V = [("front", (.95, -1.0, .40), 1.05, T_, 42), ("rear", (-.95, 1.0, .46), 1.05, T_, 42), ("side", (1.0, -.02, .10), 1.05, T_, 42), ("top", (.10, -.25, 1.0), 1.10, T_, 42), ("nose", (-.45, -1.0, .25), .55, (0, -12, -1.5), 42)]
    if QUICK: V = [v for v in V if v[0] in (sys.argv[sys.argv.index("--views") + 1].split(",") if "--views" in sys.argv else ("front", "rear"))]
    return previews(c, name, V, res=(1280, 720) if not QUICK else (1100, 620), samples=48 if not QUICK else 10)
def run_f35(bake, size, do_prev=True, S=S_DEFAULT): return run_jet("TLN_F35", build_f35, F3_, (0, -3.05, 1.20), (0, -4.15, 2.5), [(0, 7.8, 2.13)], bake, size, do_prev, S)
def run_mig(bake, size, do_prev=True, S=S_DEFAULT): return run_jet("TLN_MiG29", build_mig, MG_, (.90, -4.55, 2.44), (0, -4.28, 2.56), [(.98, 8.1, 1.91), (-.98, 8.1, 1.91)], bake, size, do_prev, S)


# ================================================================================================ Jan 1 2027: AH-1Z VIPER (Pacific Coalition) and Ka-52K (Iron Pact)
VP = [(-5.70, 1.26, 1.44, .16, 1.34, 2.4, 2.4), (-5.45, 1.10, 1.58, .30, 1.34, 2.6, 2.8), (-5.0, .96, 1.70, .41, 1.34, 3.0, 3.4), (-4.2, .86, 1.84, .47, 1.34, 3.4, 4), (-3.0, .80, 2.02, .50, 1.36, 3.6, 4.2), (-1.9, .78, 2.34, .53, 1.42, 3.8, 4.4), (-1.1, .78, 2.66, .58, 1.52, 3.8, 4.4), (.2, .80, 2.70, .60, 1.56, 3.8, 4.4), (1.3, .90, 2.58, .56, 1.60, 3.4, 4), (2.2, 1.10, 2.34, .46, 1.66, 3, 3.4), (3.2, 1.34, 2.16, .34, 1.74, 2.6, 2.8), (5.0, 1.50, 2.08, .27, 1.80, 2.4, 2.4), (7.2, 1.66, 2.08, .21, 1.88, 2.2, 2.2), (8.2, 1.78, 2.06, .14, 1.94, 2, 2)]
VPG = dict(yaw=(0, -4.55, .90), gun=(0, -4.55, .68), muzzle=(0, -5.86, .67))
def heli_wing(c, H, s, x0, x1, y, z, ch0, ch1, drop=0.0, sweep=.14, th=.15):
    rings = []
    for k in range(9): f = k / 8; x = s * (x0 + (x1 - x0) * f); ch = ch0 + (ch1 - ch0) * f; rings.append([(x, y + sweep * f + q, z - drop * f + h) for (q, h) in foil(ch, th, 32)])
    loft_rings(H("wing"), c, rings, mat="vp", bev=0.0)
def nose_gun(c, T, G, D, barrels=3, r=.026, L=1.10):
    yx, yy, yz = D["yaw"]; gz = D["gun"][2]; lathe(T("ring"), c, [(yz - .09, 0), (yz - .09, .22), (yz - .02, .26), (yz + .03, .26), (yz + .03, 0)], 32, x=0, z=yy, axis="Z", mat="vpd", bev=.004); b = Bits(); [b.box((.05, .26, .28), (s * .14, yy, yz - .19)) for s in (-1, 1)]; [b.cyl((s * .11, yy, gz), (s * .19, yy, gz), .06, 16) for s in (-1, 1)]; b.done(T("yoke"), c, "vpd", .012)
    box(G("receiver"), c, (.19, .52, .20), (0, yy + .04, gz), mat="gunsteel", bev=.016); box(G("feeder"), c, (.16, .24, .14), (.02, yy + .10, gz + .13), mat="gunsteel", bev=.014); q = Bits(); y0, y1 = yy - .20, yy - .20 - L
    if barrels == 1: q.cyl((0, y0, gz), (0, y1, gz), r * 1.2, 16); q.cyl((0, y1 + .14, gz), (0, y1, gz), r * 1.8, 16)
    else:
        for k in range(barrels): a = 2 * math.pi * k / barrels + .5; q.cyl((.042 * math.cos(a), y0, gz + .042 * math.sin(a)), (.042 * math.cos(a), y1, gz + .042 * math.sin(a)), r * .75, 12)
        [q.cyl((0, y, gz), (0, y - .04, gz), .078, 20) for y in (y0, y0 - .40, y1 + .10)]
    q.done(G("barrel"), c, "gunsteel"); D["muzzle"] = (0, y1 - .03, gz)
def sill(c, H, rows, drop=.24, w=.045, mat="vp"):
    """closes the gap between the canopy's lower edge and the hull: a plate all along it, bolted"""
    b = Bits(); q = Bits()
    for s in (-1, 1):
        for (y0, x0, z0), (y1, x1, z1) in zip(rows, rows[1:]):
            b.bar((s * (x0 - .004), y0 - .01, z0 - drop / 2 + .01), (s * (x1 - .004), y1 + .01, z1 - drop / 2 + .01), w, drop); n = max(2, int((y1 - y0) / .12))
            for i in range(n): f = (i + .5) / n; p = Vector((s * (x0 + (x1 - x0) * f + w / 2 - .004), y0 + (y1 - y0) * f, z0 + (z1 - z0) * f - .05)); q.cyl(p - Vector((s * .004, 0, 0)), p + Vector((s * .007, 0, 0)), .010, 6)
    (y0, x0, z0) = rows[0]; b.bar((-x0, y0 + .01, z0 - .07), (x0, y0 + .01, z0 - .07), .05, .20); b.done(H("slab"), c, mat, .006); q.done(H("sillbolts"), c, "steel")
def heli_bits(c, H, cols, steps, handles):
    """steps, grab handles and little covers on the flanks"""
    b = Bits()
    for s in (-1, 1):
        for (y, z) in steps: x = skin_x(cols, y, z); b.box((.10, .20, .03), (s * (x + .05), y, z)); b.bar((s * x, y - .08, z - .05), (s * (x + .09), y - .08, z), .02, .02); b.bar((s * x, y + .08, z - .05), (s * (x + .09), y + .08, z), .02, .02)
        for (y, z) in handles: x = skin_x(cols, y, z); b.tube([(s * (x - .01), y - .10, z), (s * (x + .05), y - .10, z), (s * (x + .05), y + .10, z), (s * (x - .01), y + .10, z)], .012, 6)
    b.done(H("steps"), c, "vpd", .004)
def build_viper(c):
    H = lambda w: nm("Body", "Hull", w); C = lambda w: nm("Body", "Cabin", w); A = lambda w: nm("Body", "Arms", w); T = lambda w: nm("TurretYaw", "Arms", w); G = lambda w: nm("TurretGun", "Arms", w); hull = loft_rings(H("skin"), c, stations(VP, -5.70, 8.2, .14, 48), mat="vp", bev=0.0)
    cut(hull, prism("tC1", c, [(-4.95, 1.14), (-3.62, 1.14), (-3.62, 2.8), (-4.95, 2.8)], .72, mat="interior", bev=0.0)); cut(hull, prism("tC2", c, [(-3.44, 1.36), (-2.06, 1.36), (-2.06, 3.2), (-3.44, 3.2)], .76, mat="interior", bev=0.0))
    # one long canopy: narrow, flat on the sides, two seats behind each other
    P_ = lambda y, ws, zs, wm, zm, wt, zt: [(ws, y, zs), (wm, y, zm), (wt, y, zt), (-wt, y, zt), (-wm, y, zm), (-ws, y, zs)]
    glazed(c, "Body", [P_(-5.12, .34, 1.66, .31, 1.69, .20, 1.72), P_(-4.44, .43, 1.78, .41, 2.12, .25, 2.24), P_(-3.62, .46, 1.88, .44, 2.24, .28, 2.38), P_(-3.32, .47, 1.92, .45, 2.34, .29, 2.56), P_(-2.40, .50, 2.12, .47, 2.50, .31, 2.72), P_(-1.90, .52, 2.34, .49, 2.58, .34, 2.74)], {(i, j) for i in range(5) for j in range(5) if i != 2}, r=.019); sill(c, H, [(-5.12, .34, 1.66), (-4.44, .43, 1.78), (-3.62, .46, 1.88), (-3.32, .47, 1.92), (-2.40, .50, 2.12), (-1.90, .52, 2.34)]); loft_rings(H("slab"), c, [[(k * x, y, z) for (x, z) in (((.455, zs - .02), (.44, zm), (.28, zt), (-.28, zt), (-.44, zm), (-.455, zs - .02)))] for (y, zs, zm, zt, k) in ((-3.64, 1.88, 2.25, 2.39, 1.01), (-3.30, 1.93, 2.35, 2.57, 1.03))], mat="vp", bev=.008)
    heli_bits(c, H, VP, ((-4.0, 1.02), (-2.5, 1.00), (-1.4, 1.02)), ((-3.5, 1.62), (-2.0, 1.90), (-.8, 2.2))); fuselage_skin(c, H, VP, ((-5.2, -4.7, 1.16, 1.42), (-1.75, -1.0, 1.66, 2.10), (-.9, -.1, 1.66, 2.06), (.0, .8, 1.66, 2.06), (.9, 1.6, 1.30, 1.80), (2.4, 3.2, 1.44, 1.92), (3.4, 4.0, 1.56, 1.92), (5.0, 5.6, 1.66, 1.94), (6.2, 7.0, 1.74, 1.98)), (1.4, 3.1, 5.6, 6.9)); rivets_boom = [rivets(c, H, VP, [(y, z) for y in np.linspace(2.5, 7.7, 48) for z in (1.80,)], s_, r=.0085) for s_ in (-1, 1)]; [skin_line(c, H, VP, q_, False, riv=.04) for q_ in ([(.05, -3.3), (.30, -3.3), (.30, -2.5), (.05, -2.5)], [(.05, -2.3), (.34, -2.3), (.34, -1.3), (.05, -1.3)], [(.05, -.6), (.36, -.6), (.36, .5), (.05, .5)])]; prism(H("canback"), c, [(-1.94, 2.14), (-1.94, 2.73), (-1.20, 2.80), (-1.20, 2.40)], .78, mat="vp", bev=.03)
    # the ball on the nose, its windows
    o = loft_rings(H("ball"), c, [se_ring(y, 1.30 - r, 1.30 + r, r, 1.30, 2.1, 2.1, n=32) for (y, r) in ((-6.16, .05), (-6.13, .17), (-6.04, .26), (-5.90, .30), (-5.72, .28), (-5.58, .20))], mat="vp", bev=0.0); box(H("boxy"), c, (.25, .26, .21), (.075, -6.05, 1.345), mat="vpd", bev=.018); box(H("lens1"), c, (.20, .012, .16), (.075, -6.182, 1.345), mat="lens", bev=.003); box(H("boxy"), c, (.15, .24, .14), (-.145, -6.03, 1.25), mat="vpd", bev=.014); box(H("lens2"), c, (.105, .012, .095), (-.145, -6.153, 1.25), mat="lens", bev=.003); b = Bits(); b.cyl((-.32, -5.86, 1.30), (.32, -5.86, 1.30), .09, 20); b.done(H("ballaxle"), c, "vpd")
    for s in (-1, 1):
        # long ammunition cheek, engine, intake, turned-up exhaust, wing with its three places, skids
        loft_rings(H("cheek"), c, [[(s * .26, y, z0), (s * (x1 - .08), y, z0), (s * x1, y, z0 + .12), (s * x1, y, z1 - .14), (s * (x1 - .12), y, z1), (s * .26, y, z1 + .08)] for (y, x1, z0, z1) in ((-4.3, .48, .96, 1.30), (-3.9, .66, .88, 1.40), (-2.4, .74, .84, 1.48), (-.6, .76, .84, 1.50), (.4, .70, .90, 1.48), (.9, .54, 1.02, 1.40))], mat="vp", bev=.014); bolts_at(c, H, [(s * .745, y, z) for y in np.linspace(-3.4, .2, 15) for z in (.98, 1.34)], (s, 0, 0), r=.009, h=.010)
        ex, ez = s * .70, 2.36; NC = [(-.66, -.27, .27, .26, 0, 3.2, 3.2), (-.50, -.32, .32, .30, 0, 3.2, 3.2), (.5, -.34, .34, .32, 0, 3.2, 3.2), (1.5, -.31, .31, .29, 0, 3, 3), (2.1, -.24, .24, .23, 0, 2.6, 2.6)]; loft_rings(H("nacelle"), c, [[(x + ex, y, z + ez) for (x, y, z) in rr] for rr in stations(NC, -.66, 2.1, .13, 40)], mat="vp", bev=0.0); revolve(H("intakelip"), c, [(-.72, .16), (-.72, .22), (-.64, .24), (-.64, .16)], 32, x=ex, z=ez, axis="Y", mat="alu", bev=0.0); lathe(H("intake"), c, [(-.70, 0), (-.70, .165), (-.67, .165), (-.67, 0)], 28, x=ex, z=ez, axis="Y", mat="dark", bev=0.0)
        rr = [[(ex + s * .16 * f + .24 * math.cos(t) * (1 - .1 * f), 2.0 + .62 * f - .10 * math.sin(t) * f, ez + .16 * f + .22 * math.sin(t)) for t in [2 * math.pi * j / 26 for j in range(26)]] for f in np.linspace(0, 1, 6)]; loft_rings(H("exhaust"), c, rr, mat="hot_metal", bev=0.0); e = rr[-1]; m = Vector([sum(p[k] for p in e) / 26 for k in range(3)]); loft_rings(H("exhaustdark"), c, [[tuple(m + (Vector(p) - m) * .88 + Vector((0, d, 0))) for p in e] for d in (-.01, .008)], mat="dark", bev=0.0)
        heli_wing(c, H, s, .50, 2.20, -.10, 1.52, 1.10, .90, .06); pylon_(c, A, 1.50, (s * 1.15, .40, 1.28), .82); rocket_pod(c, A, (s * 1.15, .30, 1.05), L=1.60, r=.20); pylon_(c, A, 1.48, (s * 1.80, .44, 1.27), .78); hellfires(c, 1 if s > 0 else 5, s * 1.80, .30, .99); prism(H("wingplate"), c, rpoly([(-.10, 1.34, .04), (1.06, 1.34, .04), (1.00, 1.62, .04), (.0, 1.64, .04)], 4), .05, x=s * 2.20, mat="vp", bev=.010); lathe(A("tiprail"), c, [(-.70, 0), (-.62, .050), (-.50, .064), (1.10, .064), (1.14, 0)], 20, x=s * 2.30, z=1.50, axis="Y", mat="missile", bev=0.0); lamp(c, H, (s * 2.24, -.14, 1.60), .030, (0, -1, 0), "lensr" if s > 0 else "lensg")
        b = Bits(); sx = 1.08; b.tube(smooth([(s * sx, -3.30, .32), (s * sx, -3.05, .16), (s * sx, -2.6, .11), (s * sx, 0, .11), (s * sx, .95, .11)], 6), .055, 12)
        for y in (-2.25, .20): b.tube(smooth([(s * .34, y, .86), (s * .66, y, .80), (s * .92, y, .56), (s * sx, y, .12)], 6), .050, 12)
        b.bar((s * .76, -1.9, .50), (s * .76, -1.2, .50), .16, .025); b.done(H("skid"), c, "vpd"); flare_box(c, H, (s * (skin_x(VP, 4.4, 1.80) + .035), 4.4, 1.80), s, 3, 8); seam(c, H, VP, [(1.5, 1.2), (2.2, 1.3), (2.2, 1.9), (1.5, 1.95)], s)
    ringseam(c, H, VP, (1.4, 3.1, 4.3, 5.6, 6.9)); loft_rings(H("doghouse"), c, stations([(-1.5, 2.52, 2.72, .30, 2.56, 3, 3), (-.9, 2.48, 3.02, .44, 2.56, 3.2, 3), (.2, 2.46, 3.10, .46, 2.56, 3.4, 3), (1.3, 2.40, 2.94, .40, 2.52, 3, 3), (2.4, 2.20, 2.54, .24, 2.36, 2.6, 2.6)], -1.5, 2.4, .13, 40), mat="vp", bev=0.0)
    swept_fin(c, H, 7.30, 1.72, 8.55, 3.72, 1.50, .74, .26, .12); stabil(c, H, 1.35, 5.90, 1.84, .86, .70); [prism(H("endplate"), c, rpoly([(5.85, 1.52, .05), (6.75, 1.52, .05), (6.62, 2.34, .05), (6.20, 2.34, .05)], 4), .04, x=s * 1.36, mat="vp", bev=.006) for s in (-1, 1)]; lathe(H("gearbox"), c, [(-.02, 0), (-.02, .15), (.12, .18), (.24, .15), (.28, .07), (.28, 0)], 28, x=8.60, z=3.20, axis="X", mat="vp", bev=0.0); b = Bits(); b.tube([(0, 7.9, 1.80), (0, 8.3, 1.30), (0, 8.5, 1.20)], .030, 10); b.done(H("tailskid"), c, "vpd"); lamp(c, H, (0, 9.10, 3.60), .032, (0, 1, .1), "lens"); lamp(c, H, (0, -3.6, .78), .09, (0, -.4, -1)); prism(H("cutter"), c, [(-2.9, 2.62), (-2.5, 2.72), (-2.62, 3.0), (-2.70, 3.0)], .022, mat="steel", bev=.002); whip(c, H, (0, 3.9, 2.12), 1.0, (0, .9, .45)); prism(H("ant"), c, [(5.0, 2.06), (5.35, 2.06), (5.28, 2.36), (5.16, 2.36)], .022, mat="dark", bev=.002)
    for (y, z) in ((-4.24, 1.44), (-2.74, 1.66)): pilot_seat(c, C, 0, y, z, w=.42); cab_panel(c, C, 0, y - .50, z + .04, .60); [box(C("console"), c, (.11, .8, .18), (s * .31, y - .02, z - .04), mat="polymer", bev=.010) for s in (-1, 1)]
    box(C("floor"), c, (.70, 1.30, .03), (0, -4.28, 1.155), mat="deck", bev=0.0); box(C("floor"), c, (.74, 1.36, .03), (0, -2.75, 1.375), mat="deck", bev=0.0); nose_gun(c, T, G, VPG, 3); main_rotor(c, (0, 0, 3.66), 7.30, 4, .56, 1.05, tip=.07, sweep=.8, a0=38, hubr=.27); lathe(H("mast"), c, [(3.0, 0), (3.0, .24), (3.2, .19), (3.36, .16), (3.36, 0)], 28, x=0, z=0, axis="Z", mat="steel", bev=0.0); tail_rotor(c, (.40, 8.60, 3.20), (1, 0, 0), 1.48, 4, .25, angs=[20, 110, 200, 290], ringtip=False)
def run_viper(bake, size, do_prev=True, S=S_DEFAULT):
    HARD.clear(); HARD.update(AIR_HARD); KINDS["vp"].update(camo=1, camo2=(P0 * .74,) * 3, camoscale=.30); c = coll("TLN_Viper"); clear_coll(c); build_viper(c); clean_tools(c)
    piv = {"RotorMain": {"pos": (0, 0, 3.66), "axis": (0, 0, 1), "kind": "spin", "radius": 7.30}, "RotorTail": {"pos": (.40, 8.60, 3.20), "axis": (1, 0, 0), "kind": "spin", "radius": 1.48}, "TurretYaw": {"pos": VPG["yaw"], "axis": (0, 0, 1), "kind": "yaw"}, "TurretGun": {"pos": VPG["gun"], "axis": (1, 0, 0), "kind": "pitch"}}
    for n in range(8): s = 1 if n < 4 else -1; k = n % 4; piv["Missile%d" % (n + 1)] = {"pos": (s * 1.80 + (-1, 1, -1, 1)[k] * .19, .30, .99 + (-1, -1, 1, 1)[k] * .26), "kind": "missile"}
    anc = {"Muzzle": {"pos": VPG["muzzle"]}, "Rocket1": {"pos": (1.15, -.52, 1.05)}, "Rocket2": {"pos": (-1.15, -.52, 1.05)}, "Pilot": {"pos": (0, -2.74, 1.72)}, "Gunner": {"pos": (0, -4.24, 1.50)}, "Eye": {"pos": (0, -6.0, 1.30)}, "NavPort": {"pos": (2.26, -.16, 1.60)}, "NavStbd": {"pos": (-2.26, -.16, 1.60)}, "TailLight": {"pos": (0, 9.12, 3.60), "look": (0, 1, 0)}, "HeadL": {"pos": (0, -3.6, .76), "look": (0, -.7, -.7)}}
    info, out = finish_afv(c, "TLN_Viper", piv, lambda c_, v, p: [], anc, size, bake, S); return info, (shots_a(c, "TLN_Viper") if do_prev else [])

KA = [(-5.55, 1.16, 1.44, .22, 1.30, 2.3, 2.3), (-5.30, .98, 1.66, .46, 1.30, 2.5, 2.6), (-4.8, .80, 1.86, .68, 1.28, 2.8, 3), (-4.0, .70, 2.06, .82, 1.28, 3.1, 3.4), (-3.0, .66, 2.40, .88, 1.32, 3.3, 3.8), (-2.0, .66, 2.66, .90, 1.40, 3.4, 4), (-.8, .66, 2.76, .88, 1.46, 3.5, 4), (.8, .70, 2.74, .84, 1.52, 3.4, 3.8), (2.0, .86, 2.60, .72, 1.58, 3.1, 3.4), (3.4, 1.08, 2.38, .54, 1.66, 2.8, 3), (5.2, 1.30, 2.18, .38, 1.72, 2.5, 2.6), (7.2, 1.48, 2.06, .26, 1.76, 2.3, 2.3), (8.3, 1.60, 1.98, .16, 1.80, 2, 2)]
KAG = dict(yaw=(-1.02, -1.10, 1.10), gun=(-1.10, -1.10, .98), muzzle=(-1.10, -3.60, .98))
def build_ka52(c):
    H = lambda w: nm("Body", "Hull", w); C = lambda w: nm("Body", "Cabin", w); A = lambda w: nm("Body", "Arms", w); T = lambda w: nm("TurretYaw", "Arms", w); G = lambda w: nm("TurretGun", "Arms", w); hull = loft_rings(H("skin"), c, stations(KA, -5.55, 8.3, .14, 52), mat="vp", bev=0.0); cut(hull, prism("tC1", c, [(-4.55, 1.12), (-2.55, 1.12), (-2.55, 3.2), (-4.55, 3.2)], 1.36, mat="interior", bev=0.0))
    # a wide cabin for two side by side: flat thick panes in heavy frames
    P_ = lambda y, ws, zs, wm, zm, wt, zt: [(ws, y, zs), (wm, y, zm), (wt, y, zt), (0, y, zt + .03), (-wt, y, zt), (-wm, y, zm), (-ws, y, zs)]
    glazed(c, "Body", [P_(-4.84, .60, 1.80, .56, 1.84, .40, 1.90), P_(-4.18, .74, 1.92, .70, 2.34, .52, 2.50), P_(-3.20, .80, 2.10, .76, 2.52, .58, 2.74), P_(-2.45, .84, 2.36, .80, 2.64, .62, 2.80)], {(i, j) for i in range(3) for j in range(6)}, r=.030); sill(c, H, [(-4.84, .60, 1.80), (-4.18, .74, 1.92), (-3.20, .80, 2.10), (-2.45, .84, 2.36)], .30, .06); heli_bits(c, H, KA, ((-3.9, .98), (-3.1, .98), (-1.6, 1.0)), ((-3.0, 1.70), (-1.7, 1.95), (-.9, 2.2)))
    fuselage_skin(c, H, KA, ((-5.1, -4.6, 1.06, 1.50), (-2.4, -1.6, 1.10, 1.95), (-1.4, -.7, 1.10, 1.95), (-.5, .3, 1.10, 1.95), (.5, 1.1, 1.10, 1.95), (2.3, 3.0, 1.24, 1.96), (3.2, 3.8, 1.34, 1.90), (5.0, 5.7, 1.46, 1.90), (6.0, 6.5, 1.56, 1.86)), (1.1, 2.7, 5.4)); [rivets(c, H, KA, [(y, z) for y in np.linspace(-4.1, -3.0, 12) for z in (1.22, 1.78)], s_, r=.010) for s_ in (-1, 1)]; [skin_line(c, H, KA, q_, False, riv=.05) for q_ in ([(.06, -2.7), (.56, -2.7), (.56, -1.6), (.06, -1.6)], [(.06, -1.4), (.60, -1.4), (.60, -.2), (.06, -.2)], [(.06, .2), (.56, .2), (.56, 1.2), (.06, 1.2)])]
    for s_ in (-1, 1): [lathe(H("warn"), c, [(0, 0), (.02, .07), (.10, .09), (.16, .06), (.18, 0)], 20, x=y_, z=z_, axis="X", mat="lens", bev=0.0).__setattr__("matrix_basis", Matrix.Translation((s_ * (skin_x(KA, y_, z_) - .01), 0, 0)) @ Matrix.Scale(s_, 4, (1, 0, 0))) for (y_, z_) in ((-4.6, 1.62), (5.8, 1.84))]; box(H("boxy"), c, (.22, .5, .20), (s_ * (skin_x(KA, 2.6, 1.0) + .02), 2.7, 1.04), mat="vpd", bev=.02)
    loft_rings(H("canback"), c, [se_ring(y, 2.0, zt, hw, 2.3, 3, 3, n=40) for (y, zt, hw) in ((-2.50, 2.83, .83), (-2.2, 2.86, .85), (-1.5, 2.84, .84))], mat="vp", bev=0.0)
    # nose: a radar under a round cap, the ball below it
    o = loft_rings(H("radome"), c, [se_ring(y, 1.30 - r, 1.30 + r, r * 1.15, 1.30, 2.2, 2.2, n=36) for (y, r) in ((-6.30, .03), (-6.24, .16), (-6.05, .28), (-5.80, .36), (-5.50, .40), (-5.30, .40))], mat="vp", bev=0.0); b = Bits(); L = se_ring(-5.50, .895, 1.705, .465, 1.30, 2.2, 2.2, n=36); b.tube(L + [L[0]], .012, 6); b.done(H("seams"), c, "vpd"); loft_rings(H("ball"), c, [se_ring(y, .70 - r, .70 + r, r, .70, 2.1, 2.1, n=28) for (y, r) in ((-5.20, .04), (-5.16, .15), (-5.06, .22), (-4.92, .24), (-4.78, .18))], mat="vp", bev=0.0); box(H("lens1"), c, (.17, .02, .14), (.05, -5.185, .75), mat="lens", bev=.004); lathe(H("belly"), c, [(.94, 0), (.94, .20), (.80, .22), (.78, 0)], 28, x=0, z=-4.92, axis="Z", mat="vpd", bev=0.0)
    for s in (-1, 1):
        # engines outside on the shoulders, with their dust filters
        ex, ez = s * .98, 2.42; NC = [(-1.30, -.30, .30, .30, 0, 2.6, 2.6), (-1.10, -.35, .35, .34, 0, 2.6, 2.6), (.3, -.37, .37, .36, 0, 2.6, 2.6), (1.4, -.33, .33, .32, 0, 2.5, 2.5), (1.9, -.26, .26, .25, 0, 2.4, 2.4)]; loft_rings(H("nacelle"), c, [[(x + ex, y, z + ez) for (x, y, z) in rr] for rr in stations(NC, -1.30, 1.9, .13, 40)], mat="vp", bev=0.0); lathe(H("filter"), c, [(-1.86, 0), (-1.85, .08), (-1.78, .18), (-1.64, .25), (-1.50, .28), (-1.42, .27), (-1.40, 0)], 36, x=ex, z=ez, axis="Y", mat="vp", bev=0.0); revolve(H("filterring"), c, [(-1.48, .26), (-1.48, .33), (-1.36, .35), (-1.26, .34), (-1.26, .28)], 40, x=ex, z=ez, axis="Y", mat="vpd", bev=0.0); prism(H("shoulder"), c, [(-1.2, 2.10), (1.7, 2.10), (1.4, 2.62), (-1.0, 2.66)], .46, x=s * .66, mat="vp", bev=.04)
        rr = [[(ex + s * (.05 + .34 * f ** 1.4) + .24 * math.cos(t) * (1 - .2 * f), 1.82 + .44 * f + .10 * math.cos(t) * f * -s, ez + .04 * f + .25 * math.sin(t)) for t in [2 * math.pi * j / 26 for j in range(26)]] for f in np.linspace(0, 1, 7)]; loft_rings(H("exhaust"), c, rr, mat="hot_metal", bev=0.0); e = rr[-1]; m = Vector([sum(p[k] for p in e) / 26 for k in range(3)]); d_ = (m - Vector([sum(p[k] for p in rr[-2]) / 26 for k in range(3)])).normalized(); loft_rings(H("exhaustdark"), c, [[tuple(m + (Vector(p) - m) * .88 + d_ * o_) for p in e] for o_ in (-.01, .008)], mat="dark", bev=0.0)
        heli_wing(c, H, s, .70, 3.30, -.15, 1.70, 1.30, 1.00, .10, .16, .13); pylon_(c, A, 1.64, (s * 1.62, .44, 1.40), .95); rocket_pod(c, A, (s * 1.62, .34, 1.13), L=1.75, r=.245, n=(1, 7, 12)); pylon_(c, A, 1.60, (s * 2.55, .46, 1.34), .90); b = Bits(); b.box((.44, .9, .06), (s * 2.55, .44, 1.30)); b.done(A("rail"), c, "vpd", .006)
        for i, (dx, mz) in enumerate(((-.16, 1.02), (.16, 1.02), (-.16, 1.20), (.16, 1.20))):
            x = s * (2.55 + dx); y0, y1 = -.70, 1.30; revolve(A("tube"), c, [(y0, .070), (y0, .088), (y1, .088), (y1, .070)], 24, x=x, z=mz, axis="Y", mat="olive", bev=0.0); N_ = lambda w, n=(1 if s > 0 else 5) + i: nm("Missile%d" % n, "Arms", w); lathe(N_("body"), c, [(y0 - .14, 0), (y0 - .10, .022), (y0 - .02, .046), (y0 + .10, .062), (y0 + .16, .064), (y1 - .06, .064), (y1 - .06, 0)], 22, x=x, z=mz, axis="Y", mat="missile", bev=0.0)
        b = Bits(); [b.box((.20, .05, .42), (s * (2.55), y, 1.11)) for y in (-.4, .9)]; b.done(A("band"), c, "vpd", .006) if False else b.b.free(); prism(H("wingplate"), c, rpoly([(-.16, 1.40, .05), (1.30, 1.40, .05), (1.20, 1.78, .05), (.0, 1.80, .05)], 4), .07, x=s * 3.30, mat="vp", bev=.012); lathe(H("wingpod"), c, [(-.66, 0), (-.60, .07), (-.40, .13), (1.20, .13), (1.44, .06), (1.46, 0)], 26, x=s * 3.36, z=1.60, axis="Y", mat="vp", bev=0.0); lamp(c, H, (s * 3.36, -.68, 1.60), .030, (0, -1, 0), "lensr" if s > 0 else "lensg")
        # wheels
        b = Bits(); b.tube([(s * .74, 1.70, 1.0), (s * 1.02, 1.62, .84), (s * 1.16, 1.56, .46), (s * 1.18, 1.55, .38)], .055, 14); b.cyl((s * 1.18, 1.55, .38), (s * 1.26, 1.55, .38), .07, 16); b.cyl((s * .74, 1.25, 1.05), (s * 1.14, 1.52, .60), .034, 12); b.done(H("leg"), c, "vpd"); air_wheel(c, H, (s * 1.36, 1.55, .38), .38, .22); flare_box(c, H, (s * (skin_x(KA, 4.2, 1.72) + .035), 4.2, 1.72), s, 4, 7); seam(c, H, KA, [(1.2, 1.1), (2.0, 1.15), (2.0, 1.9), (1.2, 1.95)], s); rivets(c, H, KA, [(y, 1.9) for y in np.linspace(2.6, 7.6, 26)], s, r=.008)
        # doors with their thick windows
        seam(c, H, KA, [(-4.20, 1.16), (-2.95, 1.16), (-2.95, 2.04), (-4.20, 1.86)], s, r=.010)
        # the tail plane's end fins
    stabil(c, H, 2.05, 7.10, 1.86, 1.00, .80); [loft_rings(H("endplate"), c, [[(s * 2.06 + h, 6.95 + .34 * f + q, 1.20 + 1.60 * f) for (q, h) in foil(1.15 - .35 * abs(f - .4), .09, 28)] for f in np.linspace(0, 1, 7)], mat="vp", bev=0.0) for s in (-1, 1)]; swept_fin(c, H, 6.60, 1.96, 8.05, 3.46, 1.80, .90, .24, .11); ringseam(c, H, KA, (1.1, 2.7, 4.0, 5.4, 6.6)); b = Bits(); b.tube([(0, -3.90, .74), (0, -4.02, .48), (0, -4.04, .24)], .046, 12); b.cyl((-.16, -4.04, .24), (.16, -4.04, .24), .032, 12); b.done(H("leg"), c, "vpd"); twin_wheel(c, H, (0, -4.04, .24), .24, .12, .13); lamp(c, H, (0, -3.0, .62), .10, (0, -.5, -1)); lamp(c, H, (0, 8.95, 3.34), .032, (0, 1, .1), "lens"); b = Bits(); b.tube([(.50, -5.2, 1.62), (.56, -5.6, 1.66), (.56, -6.7, 1.62)], .018, 8); b.done(H("probe"), c, "steel")
    loft_rings(H("doghouse"), c, stations([(-1.9, 2.62, 2.80, .36, 2.66, 3, 3), (-1.2, 2.58, 3.10, .56, 2.66, 3.2, 3), (0, 2.56, 3.26, .62, 2.66, 3.4, 3), (1.4, 2.46, 3.04, .54, 2.60, 3, 3), (2.6, 2.24, 2.62, .32, 2.42, 2.6, 2.6)], -1.9, 2.6, .13, 40), mat="vp", bev=0.0)
    for s in (-1, 1): pilot_seat(c, C, s * .36, -3.26, 1.42, w=.42)
    cab_panel(c, C, 0, -4.10, 1.56, 1.22, 4); box(C("console"), c, (.20, .95, .26), (0, -3.5, 1.34), mat="polymer", bev=.012); box(C("floor"), c, (1.32, 1.96, .03), (0, -3.54, 1.135), mat="deck", bev=0.0)
    # the 30 mm on the right side, in its own frame
    yx, yy, yz = KAG["yaw"]; gx, gy, gz = KAG["gun"]; box(T("yoke"), c, (.16, .70, .46), (-.92, yy, yz - .02), mat="vpd", bev=.020); q = Bits(); q.cyl((-.90, yy, gz), (-1.02, yy, gz), .09, 20); q.done(T("yokepin"), c, "vpd"); box(G("receiver"), c, (.22, 1.20, .26), (gx, yy + .05, gz), mat="gunsteel", bev=.020); box(G("feeder"), c, (.20, .46, .20), (gx, yy + .10, gz + .22), mat="gunsteel", bev=.016); lathe(G("barrel"), c, [(yy - .50, 0), (yy - .50, .070), (yy - .90, .064), (yy - .92, .044), (yy - 2.20, .032), (yy - 2.22, .050), (yy - 2.48, .050), (yy - 2.50, 0)], 24, x=gx, z=gz, axis="Y", mat="gunsteel", bev=0.0); KAG["muzzle"] = (gx, yy - 2.52, gz)
    # two rotors, one over the other: the upper one is the part "RotorTail", it turns the other way
    main_rotor(c, (0, 0, 3.86), 7.25, 3, .53, 1.00, tip=.10, sweep=1.0, a0=20, hubr=.27); pre = set(c.objects); main_rotor(c, (0, 0, 5.04), 7.25, 3, .53, 1.00, tip=.10, sweep=1.0, a0=80, hubr=.25)
    for o in set(c.objects) - pre: o.name = o.name.replace("RotorMain__", "RotorTail__")
    lathe(H("mast"), c, [(3.18, 0), (3.18, .30), (3.34, .24), (3.60, .19), (3.60, 0)], 30, x=0, z=0, axis="Z", mat="steel", bev=0.0); lathe(H("mast2"), c, [(3.6, 0), (3.6, .11), (4.72, .10), (4.72, 0)], 24, x=0, z=0, axis="Z", mat="steel", bev=0.0)
def run_ka52(bake, size, do_prev=True, S=S_DEFAULT):
    HARD.clear(); HARD.update(AIR_HARD); KINDS["vp"].update(camo=1, camo2=(P0 * .62,) * 3, camoscale=.30); c = coll("TLN_Ka52"); clear_coll(c); build_ka52(c); clean_tools(c)
    piv = {"RotorMain": {"pos": (0, 0, 3.86), "axis": (0, 0, 1), "kind": "spin", "radius": 7.25}, "RotorTail": {"pos": (0, 0, 5.04), "axis": (0, 0, -1), "kind": "spin", "radius": 7.25}, "TurretYaw": {"pos": KAG["yaw"], "axis": (0, 0, 1), "kind": "yaw"}, "TurretGun": {"pos": KAG["gun"], "axis": (1, 0, 0), "kind": "pitch"}}
    for n in range(8): s = 1 if n < 4 else -1; k = n % 4; piv["Missile%d" % (n + 1)] = {"pos": (s * (2.55 + (-.16, .16, -.16, .16)[k]), .30, (1.02, 1.02, 1.20, 1.20)[k]), "kind": "missile"}
    anc = {"Muzzle": {"pos": KAG["muzzle"]}, "Rocket1": {"pos": (1.62, -.58, 1.13)}, "Rocket2": {"pos": (-1.62, -.58, 1.13)}, "Pilot": {"pos": (-.36, -3.26, 1.48)}, "Gunner": {"pos": (.36, -3.26, 1.48)}, "Eye": {"pos": (0, -5.3, .75)}, "NavPort": {"pos": (3.38, -.70, 1.60)}, "NavStbd": {"pos": (-3.38, -.70, 1.60)}, "TailLight": {"pos": (0, 8.97, 3.34), "look": (0, 1, 0)}, "HeadL": {"pos": (0, -3.0, .60), "look": (0, -.7, -.7)}}
    info, out = finish_afv(c, "TLN_Ka52", piv, lambda c_, v, p: [], anc, size, bake, S); return info, (shots_a(c, "TLN_Ka52") if do_prev else [])


BUILD_AFV = {}
for _k, _f in (("leo", "run_leo"), ("t90", "run_t90"), ("bmpt", "run_bmpt"), ("btr", "run_btr"), ("lav", "run_lav"), ("aav", "run_aav"), ("himars", "run_himars"), ("grad", "run_grad"), ("mig", "run_mig"), ("f35", "run_f35"), ("viper", "run_viper"), ("ka52", "run_ka52")):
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
