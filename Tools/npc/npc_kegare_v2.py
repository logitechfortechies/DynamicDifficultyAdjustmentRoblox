# npc_kegare_v2.py - new Kegare corruption pieces + gear for the Dec 21 2026 anomaly roster (no glow anywhere)
#   blender -b --factory-startup --python npc_kegare_v2.py -- ALL | KH_JawRot KH_DeadEyes ...
# Every piece is authored in R6 limb-local studs (limb centre = origin, Roblox X right, Y up, -Z front), with a
# 0.14 "Handle" cube at the origin, exactly like Tools\ward_kit\kegare_horror_hq.py, so EnemyCatalogBuilder can
# weld it to the limb. Procedural Cycles materials are baked to 1024 PBR sets (color / normal / rough / metal).
# Output: Assets\NPC_HQ\kegare_v2\{fbx,tex,preview} + manifest.json
import bpy, bmesh, os, sys, json, math, time, random
from mathutils import Vector, Matrix, noise

ROOT = r"C:\Users\ACER\Documents\TheLastNoobian"
OUT = os.path.join(ROOT, "Assets", "NPC_HQ", "kegare_v2")
D = {k: os.path.join(OUT, k) for k in ("fbx", "tex", "preview")}
for _p in D.values():
    os.makedirs(_p, exist_ok=True)
TEX = 1024


def r2b(x, y, z):
    return Vector((x, -z, y))


# ------------------------------------------------------------------ scene
def clear():
    for coll in (bpy.data.objects, bpy.data.meshes, bpy.data.materials, bpy.data.images, bpy.data.lights,
                 bpy.data.cameras, bpy.data.curves, bpy.data.fonts):
        for x in list(coll):
            try:
                coll.remove(x, do_unlink=True)
            except Exception:
                try:
                    coll.remove(x)
                except Exception:
                    pass


def cycles(samples=24):
    s = bpy.context.scene
    s.render.engine = 'CYCLES'
    s.cycles.samples = samples
    s.cycles.use_denoising = True
    try:
        pr = bpy.context.preferences.addons['cycles'].preferences
        for t in ('OPTIX', 'CUDA', 'HIP'):
            try:
                pr.compute_device_type = t
                pr.get_devices()
                g = [d for d in pr.devices if d.type != 'CPU']
                if g:
                    for d in pr.devices:
                        d.use = d.type != 'CPU'
                    s.cycles.device = 'GPU'
                    return
            except Exception:
                continue
    except Exception:
        pass
    s.cycles.device = 'CPU'


def mkobj(name, bm, mat=None, smooth=True, loc=None):
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = smooth
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    if loc is not None:
        o.location = loc
    if mat:
        o.data.materials.append(mat)
    return o


def join(objs, name):
    objs = [o for o in objs if o]
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = name
    o.data.name = name
    return o


def handle():
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=0.14)
    return mkobj("Handle", bm, None, smooth=False)


def tris(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


# ------------------------------------------------------------------ geometry (Roblox-space input)
def tube(bm, pts, radii, segs=10, tip=True, amp=0.0, seed=0, flat=1.0, closed=False, twist=0.0):
    P = [r2b(*p) for p in pts]
    n = len(P)
    rings = []
    prev_u = None
    for i in range(n):
        if closed:
            t = (P[(i + 1) % n] - P[(i - 1) % n]).normalized()
        elif i == 0:
            t = (P[1] - P[0]).normalized()
        elif i == n - 1:
            t = (P[-1] - P[-2]).normalized()
        else:
            t = (P[i + 1] - P[i - 1]).normalized()
        if prev_u is None:
            up = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
            u = t.cross(up).normalized()
        else:
            u = (prev_u - t * prev_u.dot(t)).normalized()
        prev_u = u
        v = t.cross(u).normalized()
        fr = i / max(1, n - 1)
        ring = []
        for j in range(segs):
            a = j / segs * math.tau + twist * fr
            r = radii[i] * (1.0 + 0.10 * math.sin(a * 3 + seed))
            off = u * math.cos(a) * r + v * math.sin(a) * r * flat
            pos = P[i] + off
            if amp:
                nv = noise.noise(pos * 5.0 + Vector((seed * 1.3, seed * 0.7, seed * 0.2)))
                pos += off.normalized() * nv * amp
            ring.append(bm.verts.new(pos))
        rings.append(ring)
    last = n if closed else n - 1
    for i in range(last):
        r0, r1 = rings[i], rings[(i + 1) % n]
        for j in range(segs):
            k = (j + 1) % segs
            bm.faces.new((r0[j], r0[k], r1[k], r1[j]))
    if closed:
        return
    c0 = bm.verts.new(P[0])
    for j in range(segs):
        bm.faces.new((rings[0][(j + 1) % segs], rings[0][j], c0))
    d = (P[-1] - P[-2]).normalized()
    c1 = bm.verts.new(P[-1] + d * (radii[-1] * 1.5 + 0.01) if tip else P[-1])
    for j in range(segs):
        bm.faces.new((rings[-1][j], rings[-1][(j + 1) % segs], c1))


def blob(bm, c, r3, sub=2, amp=0.2, seed=0):
    t = bmesh.new()
    bmesh.ops.create_icosphere(t, subdivisions=sub, radius=1.0)
    C = r2b(*c)
    for v in t.verts:
        k = 1.0 + noise.noise(v.co * 2.3 + Vector((seed, seed * 1.7, seed * 0.4))) * amp
        v.co = Vector((v.co.x * r3[0] * k, v.co.y * r3[2] * k, v.co.z * r3[1] * k)) + C
    vm = {v: bm.verts.new(v.co) for v in t.verts}
    for f in t.faces:
        bm.faces.new([vm[v] for v in f.verts])
    t.free()


def spike(bm, base, d, length, r0, sides=7, bend=(0, 0, 0), seed=0, amp_k=0.12):
    p0, dv, bv = Vector(base), Vector(d).normalized(), Vector(bend)
    pts, rs = [], []
    for i in range(6):
        u = i / 5
        pts.append(tuple(p0 + dv * length * u + bv * (u * u * length * 0.4)))
        rs.append(max(0.008, r0 * (1.0 - u) ** 0.8))
    tube(bm, pts, rs, segs=sides, tip=True, amp=r0 * amp_k, seed=seed)


def sheet(bm, rows, cols, fn, thick=0.02):
    """fn(u, v) -> Roblox-space point; solidified grid."""
    t = bmesh.new()
    g = [[t.verts.new(r2b(*fn(r / (rows - 1), c / (cols - 1)))) for c in range(cols)] for r in range(rows)]
    for r in range(rows - 1):
        for c in range(cols - 1):
            t.faces.new((g[r][c], g[r][c + 1], g[r + 1][c + 1], g[r + 1][c]))
    bmesh.ops.solidify(t, geom=list(t.faces), thickness=thick)
    vm = {v: bm.verts.new(v.co) for v in t.verts}
    for f in t.faces:
        bm.faces.new([vm[v] for v in f.verts])
    t.free()


def head_surface(d, half=0.61, n=4.0):
    """point on a rounded-box head (superellipsoid) in direction d (Roblox space)."""
    d = Vector(d).normalized()
    k = (abs(d.x) ** n + abs(d.y) ** n + abs(d.z) ** n) ** (1.0 / n)
    return d / k * half


# ------------------------------------------------------------------ materials
def _in(nd, name):
    for s in nd.inputs:
        if s.name == name and s.enabled:
            return s
    return nd.inputs[name]


def _out(nd, name):
    for s in nd.outputs:
        if s.name == name and s.enabled:
            return s
    return nd.outputs[name]


class M:
    def __init__(self, name):
        self.m = bpy.data.materials.new(name)
        self.m.use_nodes = True
        self.nt = self.m.node_tree
        self.nt.nodes.clear()
        self.N, self.L = self.nt.nodes, self.nt.links
        self.out = self.N.new("ShaderNodeOutputMaterial")
        self.b = self.N.new("ShaderNodeBsdfPrincipled")
        self.L.new(self.b.outputs["BSDF"], self.out.inputs["Surface"])
        self.tc = self.N.new("ShaderNodeTexCoord")
        self.obj = self.tc.outputs["Object"]

    def map(self, scale=(1, 1, 1), vec=None):
        m = self.N.new("ShaderNodeMapping")
        m.inputs["Scale"].default_value = scale
        self.L.new(vec or self.obj, m.inputs["Vector"])
        return m.outputs["Vector"]

    def noise(self, scale, detail=6.0, rough=0.6, dist=0.0, vec=None):
        n = self.N.new("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = detail
        n.inputs["Roughness"].default_value = rough
        n.inputs["Distortion"].default_value = dist
        self.L.new(vec or self.obj, n.inputs["Vector"])
        return n.outputs["Fac"]

    def vor(self, scale, feat='F1', out="Distance", vec=None):
        n = self.N.new("ShaderNodeTexVoronoi")
        n.feature = feat
        n.inputs["Scale"].default_value = scale
        self.L.new(vec or self.obj, n.inputs["Vector"])
        return n.outputs[out]

    def ramp(self, fac, stops):
        r = self.N.new("ShaderNodeValToRGB")
        cr = r.color_ramp
        cr.elements[0].position, cr.elements[0].color = stops[0][0], (*stops[0][1], 1.0)
        cr.elements[1].position, cr.elements[1].color = stops[-1][0], (*stops[-1][1], 1.0)
        for p, c in stops[1:-1]:
            e = cr.elements.new(p)
            e.color = (*c, 1.0)
        self.L.new(fac, r.inputs["Fac"])
        return r.outputs["Color"]

    def rng(self, val, a, b, c, d):
        n = self.N.new("ShaderNodeMapRange")
        n.inputs["From Min"].default_value, n.inputs["From Max"].default_value = a, b
        n.inputs["To Min"].default_value, n.inputs["To Max"].default_value = c, d
        self.L.new(val, n.inputs["Value"])
        return n.outputs["Result"]

    def math(self, op, a, b=None, clamp=False):
        n = self.N.new("ShaderNodeMath")
        n.operation = op
        n.use_clamp = clamp
        for i, x in enumerate((a, b)):
            if x is None:
                continue
            if isinstance(x, (int, float)):
                n.inputs[i].default_value = x
            else:
                self.L.new(x, n.inputs[i])
        return n.outputs[0]

    def mix(self, fac, a, b):
        n = self.N.new("ShaderNodeMix")
        n.data_type = 'RGBA'
        for sock, x in ((_in(n, "Factor"), fac), (_in(n, "A"), a), (_in(n, "B"), b)):
            if isinstance(x, (int, float)):
                sock.default_value = x
            elif isinstance(x, tuple):
                sock.default_value = (*x, 1.0)
            else:
                self.L.new(x, sock)
        return _out(n, "Result")

    def finish(self, color, rough, metal, height, strength=0.5, dist=0.03):
        self.L.new(color, self.b.inputs["Base Color"])
        if isinstance(rough, (int, float)):
            self.b.inputs["Roughness"].default_value = rough
        else:
            self.L.new(rough, self.b.inputs["Roughness"])
        mv = self.N.new("ShaderNodeValue") if isinstance(metal, (int, float)) else None
        if mv:
            mv.outputs[0].default_value = metal
            metal = mv.outputs[0]
        mv2 = self.N.new("ShaderNodeMath")
        mv2.name = "METAL_VAL"
        mv2.operation = 'ADD'
        mv2.inputs[1].default_value = 0.0
        self.L.new(metal, mv2.inputs[0])
        self.L.new(mv2.outputs[0], self.b.inputs["Metallic"])
        if height is not None:
            bp = self.N.new("ShaderNodeBump")
            bp.inputs["Strength"].default_value = strength
            bp.inputs["Distance"].default_value = dist
            self.L.new(height, bp.inputs["Height"])
            self.L.new(bp.outputs["Normal"], self.b.inputs["Normal"])
        return self.m


def mat_flesh(name, dark=False):
    g = M(name)
    n1 = g.noise(9.0, 10, 0.62, 1.2)
    n2 = g.noise(38.0, 6, 0.55)
    fib = g.vor(22.0, 'DISTANCE_TO_EDGE', vec=g.map((1, 1, 3.5)))
    base = g.ramp(n1, [(0.28, (0.055, 0.016, 0.016)), (0.48, (0.12, 0.032, 0.03) if not dark else (0.07, 0.025, 0.04)),
                       (0.66, (0.10, 0.055, 0.07)), (0.86, (0.24, 0.22, 0.17))])
    col = g.mix(g.rng(fib, 0.0, 0.04, 0.22, 0.0), base, (0.04, 0.012, 0.012))
    rough = g.rng(n2, 0.3, 0.75, 0.22, 0.55)
    h = g.math('ADD', n1, g.math('MULTIPLY', fib, 0.8))
    return g.finish(col, rough, 0.0, h, 0.7, 0.04)


def mat_bone(name, teeth=False):
    g = M(name)
    n1 = g.noise(13.0, 8, 0.6)
    st = g.noise(4.0, 4, 0.5)
    hi = (0.66, 0.60, 0.46) if teeth else (0.62, 0.55, 0.42)
    col = g.ramp(n1, [(0.30, (0.08, 0.04, 0.03)), (0.52, (0.33, 0.25, 0.17)), (0.78, hi)])
    col = g.mix(g.rng(st, 0.55, 0.72, 0.0, 0.55), col, (0.16, 0.03, 0.025))
    return g.finish(col, g.rng(n1, 0.2, 0.8, 0.28, 0.5), 0.0, n1, 0.45, 0.02)


def mat_ichor(name):
    g = M(name)
    n1 = g.noise(7.0, 9, 0.65, 1.5)
    col = g.ramp(n1, [(0.3, (0.012, 0.008, 0.014)), (0.6, (0.04, 0.016, 0.05)), (0.9, (0.09, 0.02, 0.04))])
    return g.finish(col, g.rng(n1, 0.2, 0.9, 0.05, 0.22), 0.0, n1, 0.35, 0.03)


def mat_pustule(name):
    g = M(name)
    n1 = g.noise(16.0, 7, 0.6)
    veins = g.vor(9.0, 'DISTANCE_TO_EDGE')
    col = g.ramp(n1, [(0.3, (0.30, 0.24, 0.12)), (0.6, (0.46, 0.40, 0.22)), (0.85, (0.32, 0.18, 0.20))])
    col = g.mix(g.rng(veins, 0.0, 0.04, 0.8, 0.0), col, (0.16, 0.05, 0.12))
    return g.finish(col, 0.16, 0.0, g.math('ADD', n1, veins), 0.4, 0.02)


def mat_weed(name):
    g = M(name)
    n1 = g.noise(6.0, 8, 0.6, vec=g.map((1, 1, 9)))
    n2 = g.noise(30.0, 4, 0.5)
    col = g.ramp(n1, [(0.25, (0.012, 0.018, 0.008)), (0.55, (0.04, 0.06, 0.02)), (0.85, (0.10, 0.11, 0.04))])
    return g.finish(col, g.rng(n2, 0.2, 0.8, 0.12, 0.35), 0.0, n1, 0.5, 0.02)


def mat_barnacle(name):
    g = M(name)
    n1 = g.noise(24.0, 8, 0.7)
    col = g.ramp(n1, [(0.3, (0.07, 0.07, 0.065)), (0.55, (0.38, 0.36, 0.32)), (0.8, (0.58, 0.55, 0.49))])
    return g.finish(col, 0.85, 0.0, n1, 0.8, 0.02)


def mat_eye(name):
    g = M(name)
    nv = g.N.new("ShaderNodeVectorMath")
    nv.operation = 'NORMALIZE'
    g.L.new(g.obj, nv.inputs[0])
    sep = g.N.new("ShaderNodeSeparateXYZ")
    g.L.new(nv.outputs["Vector"], sep.inputs["Vector"])
    c = sep.outputs["Y"]  # 1 at the front pole
    rad = g.noise(40.0, 5, 0.6)
    vein = g.noise(14.0, 9, 0.7, 0.8)
    vmask = g.rng(g.math('ABSOLUTE', g.math('SUBTRACT', vein, 0.5)), 0.0, 0.035, 1.0, 0.0)
    sclera = g.mix(g.math('MULTIPLY', vmask, g.rng(c, 0.93, 0.2, 0.25, 1.0)), (0.70, 0.64, 0.50), (0.42, 0.05, 0.04))
    iris = g.mix(rad, (0.50, 0.53, 0.55), (0.66, 0.68, 0.68))
    pupil = g.mix(rad, (0.30, 0.31, 0.32), (0.42, 0.42, 0.43))
    col = g.mix(g.rng(c, 0.925, 0.94, 0.0, 1.0), sclera, iris)
    col = g.mix(g.rng(c, 0.983, 0.99, 0.0, 1.0), col, pupil)
    col = g.mix(g.rng(c, -0.2, -0.6, 0.0, 1.0), col, (0.22, 0.04, 0.04))
    return g.finish(col, 0.08, 0.0, rad, 0.08, 0.004)


def mat_duralumin(name):
    g = M(name)
    scr = g.noise(60.0, 4, 0.5, vec=g.map((1, 1, 18)))
    dent = g.vor(6.0, 'F1')
    grime = g.noise(3.5, 6, 0.6)
    blood = g.rng(g.noise(2.2, 8, 0.68, 1.4), 0.58, 0.64, 0.0, 1.0)
    ich = g.rng(g.noise(3.1, 8, 0.7, 2.0, vec=g.map((1.0, 1.0, 1.0))), 0.64, 0.69, 0.0, 1.0)
    metal_col = g.ramp(scr, [(0.35, (0.42, 0.43, 0.45)), (0.6, (0.56, 0.57, 0.59)), (0.75, (0.66, 0.67, 0.69))])
    metal_col = g.mix(g.rng(grime, 0.5, 0.8, 0.0, 0.6), metal_col, (0.18, 0.17, 0.15))
    col = g.mix(blood, metal_col, (0.16, 0.012, 0.012))
    col = g.mix(ich, col, (0.015, 0.01, 0.018))
    metal = g.math('MULTIPLY', g.math('SUBTRACT', 1.0, g.math('MAXIMUM', blood, ich)), 0.85)
    rough = g.math('ADD', g.rng(scr, 0.3, 0.8, 0.28, 0.55), g.math('MULTIPLY', grime, 0.12))
    h = g.math('ADD', g.math('MULTIPLY', dent, 0.6), g.math('MULTIPLY', scr, 0.25))
    return g.finish(col, rough, metal, h, 0.35, 0.02)


def mat_paint(name, c=(0.80, 0.80, 0.77)):
    g = M(name)
    n1 = g.noise(30.0, 6, 0.6)
    col = g.mix(g.rng(n1, 0.62, 0.7, 0.0, 1.0), c, (0.30, 0.30, 0.29))
    return g.finish(col, 0.62, 0.0, n1, 0.2, 0.01)


def mat_rubber(name):
    g = M(name)
    n1 = g.noise(20.0, 6, 0.6)
    col = g.ramp(n1, [(0.3, (0.018, 0.018, 0.02)), (0.8, (0.06, 0.06, 0.065))])
    return g.finish(col, 0.82, 0.0, n1, 0.3, 0.01)


# ------------------------------------------------------------------ bake / export / preview
def unwrap(objs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
        while o.data.uv_layers:
            o.data.uv_layers.remove(o.data.uv_layers[0])
        o.data.uv_layers.new(name="UVMap")
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.006, area_weight=0.0, correct_aspect=True,
                             scale_to_bounds=False)
    bpy.ops.uv.select_all(action='SELECT')
    try:
        bpy.ops.uv.pack_islands(rotate=True, margin=0.004, shape_method='CONCAVE')
    except Exception:
        bpy.ops.uv.pack_islands(rotate=True, margin=0.004)
    bpy.ops.object.mode_set(mode='OBJECT')


def bake(piece, objs):
    cycles(24)
    scn = bpy.context.scene
    scn.render.bake.use_selected_to_active = False
    scn.render.bake.margin = 8
    scn.render.bake.use_clear = True
    mats = list({m for o in objs for m in o.data.materials if m and m.use_nodes})
    paths = {}

    def run(suf, btype, cs, pf=None):
        img = bpy.data.images.new(f"{piece}_{suf}", width=TEX, height=TEX, alpha=False)
        img.colorspace_settings.name = cs
        tmp = []
        for m in mats:
            nd = m.node_tree.nodes.new("ShaderNodeTexImage")
            nd.image = img
            for x in m.node_tree.nodes:
                x.select = False
            nd.select = True
            m.node_tree.nodes.active = nd
            tmp.append((m.node_tree, nd))
        bpy.ops.object.select_all(action='DESELECT')
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        if pf:
            bpy.ops.object.bake(type=btype, pass_filter=pf)
        else:
            bpy.ops.object.bake(type=btype)
        p = os.path.join(D["tex"], f"{piece}_{suf}.png")
        img.filepath_raw = p
        img.file_format = 'PNG'
        img.save()
        paths[suf] = p
        for nt, nd in tmp:
            nt.nodes.remove(nd)

    run("color", "DIFFUSE", "sRGB", {'COLOR'})
    run("normal", "NORMAL", "Non-Color")
    run("rough", "ROUGHNESS", "Non-Color")
    saved = []
    for m in mats:
        nt = m.node_tree
        out = next((n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL'), None)
        mv = nt.nodes.get("METAL_VAL")
        em = nt.nodes.new("ShaderNodeEmission")
        if mv:
            nt.links.new(mv.outputs[0], em.inputs["Color"])
        old = out.inputs["Surface"].links[0].from_socket if out.inputs["Surface"].links else None
        nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
        saved.append((nt, out, old, em))
    run("metal", "EMIT", "Non-Color")
    for nt, out, old, em in saved:
        if old:
            nt.links.new(old, out.inputs["Surface"])
        nt.nodes.remove(em)
    # swap to the baked material so the FBX / preview show exactly what Roblox gets
    m = bpy.data.materials.new(f"{piece}_PBR")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    o_ = nt.nodes.new("ShaderNodeOutputMaterial")
    b = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(b.outputs["BSDF"], o_.inputs["Surface"])
    for suf, slot, cs in (("color", "Base Color", "sRGB"), ("rough", "Roughness", "Non-Color"), ("metal", "Metallic", "Non-Color")):
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(paths[suf], check_existing=False)
        t.image.colorspace_settings.name = cs
        nt.links.new(t.outputs["Color"], b.inputs[slot])
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = bpy.data.images.load(paths["normal"], check_existing=False)
    t.image.colorspace_settings.name = "Non-Color"
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(t.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
    for o in objs:
        o.data.materials.clear()
        o.data.materials.append(m)
    return paths


def export(piece, objs):
    p = os.path.join(D["fbx"], f"{piece}.fbx")
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.fbx(filepath=p, use_selection=True, object_types={'MESH'}, apply_scale_options='FBX_SCALE_UNITS',
                             axis_forward='-Z', axis_up='Y', mesh_smooth_type='FACE', use_mesh_modifiers=True,
                             add_leaf_bones=False, bake_anim=False, path_mode='STRIP', embed_textures=False)
    return p


def preview(piece, objs, cam_dir=(0.45, 0.85, 0.3), res=420):
    cycles(32)
    s = bpy.context.scene
    s.render.resolution_x = s.render.resolution_y = res
    s.render.film_transparent = True
    s.render.image_settings.file_format = 'PNG'
    s.render.image_settings.color_mode = 'RGBA'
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
    for nm, off, e, col in (("Key", (1.3, 1.6, 1.4), 100, (1, 0.95, 0.9)), ("Rim", (-1.5, -1.2, 1.1), 70, (0.8, 0.85, 1)),
                            ("Fill", (-1.2, 1.4, -0.3), 40, (0.9, 0.92, 1))):
        ld = bpy.data.lights.new(nm, 'AREA')
        ld.energy, ld.color, ld.size = e * span * span, col, span * 1.4
        lo = bpy.data.objects.new(nm, ld)
        lo.location = c + Vector(off) * span
        lo.rotation_euler = (c - lo.location).normalized().to_track_quat('-Z', 'Y').to_euler()
        s.collection.objects.link(lo)
        made.append(lo)
    cd = bpy.data.cameras.new("Cam")
    cam = bpy.data.objects.new("Cam", cd)
    s.collection.objects.link(cam)
    cam.location = c + Vector(cam_dir).normalized() * span * 1.7
    cam.rotation_euler = (c - cam.location).normalized().to_track_quat('-Z', 'Y').to_euler()
    s.camera = cam
    p = os.path.join(D["preview"], f"{piece}.png")
    s.render.filepath = p
    bpy.ops.render.render(write_still=True)
    for x in made + [cam]:
        bpy.data.objects.remove(x, do_unlink=True)
    for o in bpy.data.objects:
        o.hide_render = False
    return p


def apply_tf(objs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)


def cap_tris(o, limit=18500):
    t = tris(o)
    if t <= limit:
        return
    m = o.modifiers.new("Dec", 'DECIMATE')
    m.ratio = max(0.2, (limit - 300) / t)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier=m.name)


def subsurf(o, levels=1):
    m = o.modifiers.new("Sub", 'SUBSURF')
    m.levels = m.render_levels = levels
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier=m.name)


def finish(piece, parts, cam_dir=(0.45, 0.85, 0.3), join_name=None, smooth=True):
    for o in parts:
        if smooth:
            subsurf(o, 1)
        cap_tris(o)
    unwrap(parts)
    tex = bake(piece, parts)
    if join_name:
        parts = [join(parts, join_name)]
    apply_tf(parts)
    h = handle()
    fbx = export(piece, [h] + parts)
    prev = preview(piece, parts, cam_dir)
    return {"id": piece, "fbx": fbx, "tex": tex, "preview": prev, "parts": [o.name for o in parts],
            "tris": {o.name: tris(o) for o in parts}}


# ================================================================== pieces
def build_jaw():
    clear()
    pid = "KH_JawRot"
    fl, fl2, bo, te, ic = mat_flesh("Flesh"), mat_flesh("FleshDark", True), mat_bone("Bone"), mat_bone("Teeth", True), mat_ichor("Ichor")
    random.seed(4)
    objs = []
    bm = bmesh.new()
    blob(bm, (0, -0.33, -0.50), (0.27, 0.14, 0.09), 2, 0.15, 3)
    objs.append(mkobj("cav", bm, ic))

    def arc(x, y, z0, k):
        return (x, y, z0 + k * (x / 0.3) ** 2)
    xs = [-0.32 + i * 0.064 for i in range(11)]
    bm = bmesh.new()
    tube(bm, [arc(x, -0.20, -0.615, 0.13) for x in xs], [0.045] * 11, segs=10, tip=False, amp=0.012, seed=1, flat=0.7)
    objs.append(mkobj("gum_u", bm, fl))
    bm = bmesh.new()
    for i in range(10):
        if random.random() < 0.15:
            continue
        x = -0.27 + i * 0.06 + random.uniform(-0.01, 0.01)
        ln = random.uniform(0.06, 0.12) * (0.5 if random.random() < 0.2 else 1.0)
        spike(bm, arc(x, -0.22, -0.632, 0.13), (random.uniform(-0.1, 0.1), -1, random.uniform(-0.15, 0.05)), ln, 0.024, seed=i)
    objs.append(mkobj("teeth_u", bm, te))
    jaw = []
    for i in range(11):
        x = -0.34 + i * 0.068
        s = x / 0.34
        jaw.append((x, -0.50 - 0.07 * max(0.0, -s), -0.66 + 0.15 * s * s))
    pts = [(-0.38, -0.22, -0.36), (-0.37, -0.38, -0.46)] + jaw + [(0.37, -0.34, -0.46), (0.38, -0.2, -0.36)]
    bm = bmesh.new()
    tube(bm, pts, [0.05] * len(pts), segs=10, tip=False, amp=0.01, seed=5, flat=0.8)
    objs.append(mkobj("mandible", bm, bo))
    bm = bmesh.new()
    tube(bm, [(x, y + 0.05, z) for (x, y, z) in jaw], [0.04] * len(jaw), segs=9, tip=False, amp=0.012, seed=6, flat=0.7)
    objs.append(mkobj("gum_l", bm, fl2))
    bm = bmesh.new()
    for i, (x, y, z) in enumerate(jaw[1:-1]):
        if random.random() < 0.2:
            continue
        spike(bm, (x, y + 0.07, z - 0.005), (random.uniform(-0.1, 0.1), 1, random.uniform(-0.1, 0.1)),
              random.uniform(0.05, 0.1), 0.022, seed=20 + i)
    objs.append(mkobj("teeth_l", bm, te))
    bm = bmesh.new()
    tube(bm, [(0.0, -0.33, -0.42), (0.02, -0.42, -0.58), (0.06, -0.56, -0.68), (0.08, -0.70, -0.66)],
         [0.07, 0.065, 0.05, 0.03], segs=12, tip=False, amp=0.01, seed=8, flat=0.45)
    objs.append(mkobj("tongue", bm, fl2))
    for sd in (-1, 1):
        for k in range(3):
            bm = bmesh.new()
            w = random.uniform(0.045, 0.075)
            L = random.uniform(0.28, 0.46)
            x0 = sd * (0.27 + 0.045 * k)

            def f(u, v, sd=sd, k=k, w=w, L=L, x0=x0):
                n = noise.noise(Vector((u * 5, v * 3, sd * 1.7 + k))) * 0.02
                taper = 1.0 - 0.7 * u
                return (x0 + (v - 0.5) * w * taper + sd * 0.03 * u + n, -0.16 - u * L,
                        -0.585 + 0.03 * k - 0.04 * math.sin(u * 2.5) + n)
            sheet(bm, 8, 3, f, 0.018)
            objs.append(mkobj(f"flap{sd}{k}", bm, fl))
    bm = bmesh.new()
    for i, x in enumerate((-0.18, 0.04, 0.2)):
        y0 = -0.55 if x < 0 else -0.52
        tube(bm, [(x, y0, -0.68), (x + 0.01, y0 - 0.12, -0.69), (x - 0.01, y0 - 0.26, -0.68)], [0.022, 0.016, 0.01],
             segs=8, tip=False, seed=30 + i)
        blob(bm, (x - 0.01, y0 - 0.28, -0.68), (0.028, 0.04, 0.028), 1, 0.1, 40 + i)
    objs.append(mkobj("drool", bm, ic))
    body = join(objs, "KH_JawRot_Body")
    return finish(pid, [body], cam_dir=(0.35, 0.95, 0.15))


def build_chest():
    clear()
    pid = "KH_ChestBurst"
    fl, bo, ic, pu = mat_flesh("Flesh"), mat_bone("Bone"), mat_ichor("Ichor"), mat_pustule("Pus")
    random.seed(11)
    objs = []
    cx, cy = 0.05, 0.22
    loop = [(cx + 0.42 * math.cos(i / 20 * math.tau), cy + 0.52 * math.sin(i / 20 * math.tau), -0.52) for i in range(20)]
    bm = bmesh.new()
    tube(bm, loop, [0.075] * 20, segs=10, amp=0.035, seed=2, closed=True, flat=0.8)
    objs.append(mkobj("rim", bm, fl))
    bm = bmesh.new()
    blob(bm, (cx, cy, -0.49), (0.40, 0.50, 0.07), 3, 0.2, 3)
    objs.append(mkobj("cav", bm, ic))
    bm = bmesh.new()
    for sd in (-1, 1):
        for k, y in enumerate((0.58, 0.38, 0.18, -0.02)):
            pts = [(cx + sd * 0.07, y, -0.51), (cx + sd * 0.22, y + 0.03, -0.70), (cx + sd * 0.38, y - 0.01, -0.80),
                   (cx + sd * 0.50, y - 0.07, -0.72)]
            if random.random() < 0.25:
                pts = pts[:3]
            tube(bm, pts, [0.042, 0.038, 0.032, 0.022][:len(pts)], segs=8, tip=True, amp=0.006, seed=k + sd * 5)
    objs.append(mkobj("ribs", bm, bo))
    bm = bmesh.new()
    for sd in (-1, 1):
        tube(bm, [(cx + sd * 0.08, 0.62, -0.52), (cx + sd * 0.12, 0.35, -0.62), (cx + sd * 0.15, 0.08, -0.6)],
             [0.05, 0.045, 0.03], segs=6, tip=True, seed=60 + sd, flat=0.45)
    objs.append(mkobj("sternum", bm, bo))
    bm = bmesh.new()
    for i in range(9):
        a = random.uniform(0, math.tau)
        r = random.uniform(0.06, 0.1)
        blob(bm, (cx + 0.47 * math.cos(a), cy + 0.58 * math.sin(a), -0.55), (r, r * 0.9, r * 0.7), 2, 0.12, 70 + i)
    objs.append(mkobj("pus", bm, pu))
    bm = bmesh.new()
    for i in range(7):
        a = i / 7 * math.tau + 0.3
        p0 = (cx + 0.45 * math.cos(a), cy + 0.55 * math.sin(a))
        pts = []
        for k in range(5):
            t = k / 4
            pts.append((p0[0] + math.cos(a) * t * 0.5 + math.sin(t * 5 + i) * 0.04, min(0.95, p0[1] + math.sin(a) * t * 0.45), -0.515))
        tube(bm, pts, [0.03, 0.026, 0.02, 0.014, 0.008], segs=7, tip=True, amp=0.006, seed=80 + i, flat=0.5)
    for i, x in enumerate((-0.12, 0.06, 0.2)):
        tube(bm, [(cx + x, cy - 0.5, -0.56), (cx + x + 0.02, cy - 0.68, -0.6), (cx + x, cy - 0.86, -0.58)],
             [0.03, 0.022, 0.012], segs=7, tip=True, seed=90 + i)
    objs.append(mkobj("veins", bm, ic))
    body = join(objs, "KH_ChestBurst_Body")
    return finish(pid, [body], cam_dir=(0.3, 0.95, 0.2))


def build_shoulder():
    clear()
    pid = "KH_ShoulderMass"
    fl, pu, ic, bo = mat_flesh("Flesh", True), mat_pustule("Pus"), mat_ichor("Ichor"), mat_bone("Bone")
    random.seed(5)
    objs = []
    bm = bmesh.new()
    blob(bm, (0.22, 0.92, 0.0), (0.46, 0.38, 0.48), 3, 0.32, 1)
    blob(bm, (0.48, 0.62, 0.12), (0.30, 0.30, 0.32), 3, 0.3, 2)
    blob(bm, (0.08, 1.12, -0.18), (0.26, 0.22, 0.26), 2, 0.28, 3)
    blob(bm, (0.52, 0.30, -0.05), (0.18, 0.22, 0.2), 2, 0.25, 4)
    objs.append(mkobj("mass", bm, fl))
    bm = bmesh.new()
    for i in range(11):
        d = Vector((random.uniform(0.2, 1), random.uniform(0.1, 1), random.uniform(-1, 1))).normalized()
        c = Vector((0.24, 0.9, 0.0)) + Vector((d.x * 0.46, d.y * 0.38, d.z * 0.48)) * 0.92
        r = random.uniform(0.05, 0.11)
        blob(bm, tuple(c), (r, r, r), 2, 0.1, 10 + i)
    objs.append(mkobj("pus", bm, pu))
    bm = bmesh.new()
    for i in range(6):
        a0 = i / 6 * math.pi * 1.2 - 0.3
        pts = []
        for k in range(6):
            t = k / 5
            a = a0 + t * 0.9
            ca, sa = math.cos(a), math.sin(a)
            rr = 0.53 / ((abs(ca) ** 4 + abs(sa) ** 4) ** 0.25)
            pts.append((rr * ca, 0.7 - t * 1.3, rr * sa))
        tube(bm, pts, [0.035, 0.03, 0.025, 0.02, 0.014, 0.008], segs=7, tip=True, amp=0.008, seed=30 + i, flat=0.55)
    objs.append(mkobj("veins", bm, ic))
    bm = bmesh.new()
    spike(bm, (0.3, 1.15, 0.05), (0.4, 1, 0.3), 0.42, 0.07, seed=50, bend=(0.2, 0, 0.1))
    spike(bm, (0.55, 0.8, 0.25), (1, 0.4, 0.5), 0.3, 0.05, seed=51)
    objs.append(mkobj("spur", bm, bo))
    body = join(objs, "KH_ShoulderMass_Body")
    return finish(pid, [body], cam_dir=(0.9, 0.6, 0.4))


def build_weed():
    clear()
    pid = "KH_RiverWeed"
    we, ba, ic = mat_weed("Weed"), mat_barnacle("Barnacle"), mat_ichor("Slime")
    random.seed(21)
    objs = []
    bm = bmesh.new()
    for i in range(16):
        a = random.uniform(0, math.tau)
        r0 = random.uniform(0.0, 0.45)
        sx, sz = math.cos(a) * r0, math.sin(a) * r0
        out = Vector((math.cos(a), 0, math.sin(a)))
        if out.z < -0.3 and abs(out.x) < 0.6:
            out = Vector((math.copysign(1, out.x or 1), 0, 0.25)).normalized()
        L, w = random.uniform(1.0, 1.7), random.uniform(0.05, 0.09)

        def f(u, v, sx=sx, sz=sz, out=out, L=L, w=w, i=i):
            if u < 0.25:
                p = Vector((sx, 0.63, sz)).lerp(Vector((out.x * 0.64, 0.58, out.z * 0.64)), u / 0.25)
            else:
                t = (u - 0.25) / 0.75
                p = Vector((out.x * (0.66 + 0.04 * t), 0.58 - t * L, out.z * (0.66 + 0.04 * t)))
            side = Vector((-out.z, 0, out.x))
            q = p + side * ((v - 0.5) * w * (1 - 0.4 * u)) + out * (math.sin(u * 9 + i) * 0.03 + 0.012)
            return (q.x, q.y, q.z)
        sheet(bm, 14, 3, f, 0.012)
    objs.append(mkobj("weed", bm, we))
    bm = bmesh.new()
    for ci, (d, n) in enumerate((((0.9, 0.1, -0.45), 8), ((-0.45, 0.55, -0.7), 6), ((0.2, 0.8, 0.55), 7))):
        bd = Vector(d).normalized()
        for k in range(n):
            dd = (bd + Vector((random.uniform(-.25, .25), random.uniform(-.25, .25), random.uniform(-.25, .25))) * 0.6).normalized()
            p = head_surface(dd)
            r = random.uniform(0.03, 0.055)
            q0, q1 = p - dd * 0.01, p + dd * r * 0.9
            tube(bm, [tuple(q0), tuple(q0.lerp(q1, 0.5)), tuple(q1)], [r, r * 0.8, r * 0.5], segs=8, tip=False, seed=ci * 10 + k)
    objs.append(mkobj("barn", bm, ba))
    bm = bmesh.new()
    for i, x in enumerate((-0.35, 0.32, 0.05)):
        tube(bm, [(x, 0.5, -0.62), (x + 0.02, 0.2, -0.63), (x - 0.01, -0.1, -0.625)], [0.02, 0.016, 0.008], segs=7, tip=True, seed=60 + i)
    objs.append(mkobj("slime", bm, ic))
    body = join(objs, "KH_RiverWeed_Body")
    return finish(pid, [body], cam_dir=(0.6, 0.8, 0.35))


def build_eyes():
    clear()
    pid = "KH_DeadEyes"
    em, fl = mat_eye("Eye"), mat_flesh("Lid", True)
    parts = []
    for sd in (-1, 1):
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=28, v_segments=18, radius=0.074)
        bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(-math.pi / 2, 3, 'X'))
        parts.append(mkobj(f"eye{sd}", bm, em, loc=r2b(sd * 0.2, 0.13, -0.555)))
        bm = bmesh.new()
        ring = [(sd * 0.2 + 0.08 * math.cos(i / 16 * math.tau), 0.13 + 0.062 * math.sin(i / 16 * math.tau), -0.6) for i in range(16)]
        tube(bm, ring, [0.013] * 16, segs=8, closed=True, amp=0.004, seed=3 + sd)
        parts.append(mkobj(f"lid{sd}", bm, fl))
    return finish(pid, parts, cam_dir=(0.25, 1.0, 0.1), join_name="Head_Eye", smooth=False)


def build_shield():
    clear()
    pid = "GR_RiotShield"
    du, pa, ru = mat_duralumin("Dural"), mat_paint("Paint"), mat_rubber("Rubber")
    W, H = 1.55, 3.0
    cx, cy, cz = -0.12, -0.75, -0.80

    def curve(xn):
        return 0.17 * xn * xn

    def f(u, v):
        xn = (v - 0.5) * 2
        d = noise.noise(Vector((u * 6, v * 4, 1.7))) * 0.012
        return (cx + (v - 0.5) * W, cy + (u - 0.5) * H, cz + curve(xn) + d)
    bm = bmesh.new()
    sheet(bm, 30, 18, f, 0.05)
    plate = mkobj("plate", bm, du)
    zf = min(-v.co.y for v in plate.data.vertices if abs(v.co.x - cx) < 0.06)  # front-most Roblox z at the centre
    per = [f(0, i / 17) for i in range(18)] + [f(i / 29, 1) for i in range(1, 30)] + \
          [f(1, i / 17) for i in range(16, -1, -1)] + [f(i / 29, 0) for i in range(28, 0, -1)]
    bm = bmesh.new()
    tube(bm, per, [0.04] * len(per), segs=8, closed=True)
    rim = mkobj("rim", bm, ru)
    bm = bmesh.new()
    tube(bm, [(-0.35, -0.95, -0.76), (-0.3, -0.95, -0.6), (0.15, -0.95, -0.6), (0.2, -0.95, -0.76)], [0.035] * 4, segs=8, tip=False)
    tube(bm, [(-0.45, 0.05, -0.76), (-0.45, 0.05, -0.52), (0.35, 0.05, -0.52), (0.35, 0.05, -0.76)], [0.03] * 4, segs=8, tip=False, flat=0.4)
    grip = mkobj("grip", bm, ru)
    parts = [plate, rim, grip]
    fontp = next((p for p in ("C:/Windows/Fonts/YuGothB.ttc", "C:/Windows/Fonts/msgothic.ttc", "C:/Windows/Fonts/meiryob.ttc",
                              "C:/Windows/Fonts/meiryo.ttc") if os.path.exists(p)), None)
    if fontp:
        cu = bpy.data.curves.new("txt", 'FONT')
        cu.font = bpy.data.fonts.load(fontp)
        cu.body = "下川警察"
        cu.size = 0.30
        cu.align_x, cu.align_y = 'CENTER', 'CENTER'
        cu.extrude = 0.006
        cu.resolution_u = 3
        to = bpy.data.objects.new("txt", cu)
        bpy.context.scene.collection.objects.link(to)
        to.rotation_euler = (math.pi / 2, 0, math.pi)
        to.location = r2b(cx, cy + 0.95, zf - 0.007)
        bpy.ops.object.select_all(action='DESELECT')
        to.select_set(True)
        bpy.context.view_layer.objects.active = to
        bpy.ops.object.convert(target='MESH')
        to = bpy.context.view_layer.objects.active
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        for v in to.data.vertices:
            v.co.y -= curve((v.co.x - cx) / (W / 2))
        to.data.materials.clear()
        to.data.materials.append(pa)
        parts.append(to)
    body = join(parts, "Shield_Body")
    return finish(pid, [body], cam_dir=(0.3, 1.0, 0.25), smooth=False)


BUILDERS = {"KH_JawRot": build_jaw, "KH_ChestBurst": build_chest, "KH_ShoulderMass": build_shoulder,
            "KH_RiverWeed": build_weed, "KH_DeadEyes": build_eyes, "GR_RiotShield": build_shield}

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["ALL"]
    names = list(BUILDERS) if (not argv or "ALL" in argv) else argv
    man_p = os.path.join(OUT, "manifest.json")
    man = json.load(open(man_p)) if os.path.exists(man_p) else {}
    for n in names:
        t0 = time.time()
        try:
            r = BUILDERS[n]()
            r["sec"] = round(time.time() - t0, 1)
            man[n] = r
            print("BUILT", n, r["tris"], r["sec"], flush=True)
        except Exception as e:
            import traceback
            traceback.print_exc()
            print("FAILED", n, e, flush=True)
        json.dump(man, open(man_p, "w"), indent=1)
    print("NPC_KEGARE_DONE", flush=True)
