# npc_highway_kit.py - gear for the Tokyo Death Highway anomalies (Dec 22 2026), same rules as npc_kegare_v2.py
#   blender -b --factory-startup --python npc_highway_kit.py -- ALL | GR_NailBat ...
import sys, os, math, random, json, time
sys.path.insert(0, r"C:\Users\ACER\Documents\TheLastNoobian\Tools\npc")
import bpy, bmesh
from mathutils import Vector, Matrix, noise
import npc_kegare_v2 as K
from npc_kegare_v2 import M, r2b, tube, blob, spike, sheet, mkobj, join, finish, clear, head_surface


# ------------------------------------------------------------------ materials
def grime(g, col, amt=0.6, lo=0.5, hi=0.78, c=(0.05, 0.042, 0.036), scale=3.2):
    return g.mix(g.math('MULTIPLY', g.rng(g.noise(scale, 8, 0.66, 0.8), lo, hi, 0.0, 1.0), amt), col, c)


def bloody(g, col, lo=0.60, hi=0.67, scale=2.6, c=(0.12, 0.008, 0.008)):
    b = g.rng(g.noise(scale, 9, 0.7, 1.6), lo, hi, 0.0, 1.0)
    return g.mix(b, col, c), b


def mat_leather(name):
    g = M(name)
    pores = g.vor(70.0, 'F1')
    n = g.noise(6.0, 8, 0.6)
    col = g.ramp(n, [(0.3, (0.016, 0.014, 0.013)), (0.6, (0.04, 0.034, 0.03)), (0.85, (0.10, 0.082, 0.066))])
    col, b = bloody(g, col, 0.62, 0.7)
    return g.finish(col, g.rng(n, 0.3, 0.8, 0.62, 0.38), 0.0, g.math('ADD', pores, g.math('MULTIPLY', n, 0.6)), 0.35, 0.01)


def mat_steel(name, dark=False):
    g = M(name)
    scr = g.noise(44.0, 5, 0.55, vec=g.map((1, 9, 1)))
    rust = g.rng(g.noise(5.0, 9, 0.7), 0.55, 0.68, 0.0, 1.0)
    base = g.ramp(scr, [(0.35, (0.16, 0.16, 0.17) if dark else (0.36, 0.36, 0.37)), (0.75, (0.30, 0.30, 0.31) if dark else (0.58, 0.58, 0.59))])
    col = g.mix(rust, base, (0.17, 0.07, 0.03))
    metal = g.math('MULTIPLY', g.math('SUBTRACT', 1.0, rust), 0.9)
    return g.finish(col, g.rng(scr, 0.3, 0.8, 0.3, 0.6), metal, scr, 0.3, 0.01)


def mat_glass(name):
    g = M(name)
    n = g.noise(9.0, 6, 0.6)
    edge = g.vor(13.0, 'DISTANCE_TO_EDGE')
    col = g.ramp(n, [(0.3, (0.30, 0.42, 0.38)), (0.7, (0.55, 0.66, 0.62))])
    col = g.mix(g.rng(edge, 0.0, 0.03, 0.75, 0.0), col, (0.86, 0.90, 0.88))
    col, b = bloody(g, col, 0.54, 0.62, 3.4)
    return g.finish(col, g.math('ADD', 0.06, g.math('MULTIPLY', b, 0.25)), 0.0, edge, 0.2, 0.01)


def mat_webbing(name):
    g = M(name)
    wv = g.vor(60.0, 'F1', vec=g.map((1, 3, 3)))
    n = g.noise(5.0, 7, 0.6)
    col = g.ramp(n, [(0.3, (0.035, 0.036, 0.04)), (0.8, (0.10, 0.10, 0.105))])
    col, b = bloody(g, col, 0.55, 0.64)
    return g.finish(col, 0.86, 0.0, wv, 0.5, 0.01)


def mat_redcan(name):
    g = M(name)
    n = g.noise(12.0, 8, 0.6)
    chip = g.rng(g.noise(8.0, 9, 0.72), 0.60, 0.66, 0.0, 1.0)
    col = g.ramp(n, [(0.3, (0.24, 0.022, 0.016)), (0.8, (0.40, 0.045, 0.03))])
    col = grime(g, col, 0.75, 0.42, 0.75)
    col = g.mix(chip, col, (0.20, 0.12, 0.08))
    return g.finish(col, g.rng(n, 0.2, 0.8, 0.34, 0.56), 0.0, g.math('SUBTRACT', n, chip), 0.35, 0.012)


def mat_wood(name):
    g = M(name)
    grain = g.noise(7.0, 9, 0.62, 1.4, vec=g.map((7, 7, 0.7)))
    col = g.ramp(grain, [(0.3, (0.14, 0.075, 0.035)), (0.55, (0.34, 0.20, 0.10)), (0.8, (0.50, 0.33, 0.18))])
    col = grime(g, col, 0.55)
    col, b = bloody(g, col, 0.47, 0.56, 1.9)
    return g.finish(col, g.rng(grain, 0.2, 0.8, 0.62, 0.42), 0.0, grain, 0.45, 0.012)


def mat_tape(name):
    g = M(name)
    n = g.noise(26.0, 5, 0.5, vec=g.map((1, 1, 5)))
    col = g.ramp(n, [(0.3, (0.42, 0.39, 0.33)), (0.8, (0.62, 0.59, 0.52))])
    col = grime(g, col, 0.8, 0.4, 0.7)
    return g.finish(col, 0.85, 0.0, n, 0.4, 0.008)


def mat_shell(name):
    """helmet paint: white with a red centre stripe, road rash down to the grey fibre, blood"""
    g = M(name)
    sep = g.N.new("ShaderNodeSeparateXYZ")
    g.L.new(g.obj, sep.inputs["Vector"])
    ax = g.math('ABSOLUTE', sep.outputs["X"])
    stripe = g.math('MULTIPLY', g.rng(ax, 0.150, 0.158, 1.0, 0.0), g.rng(ax, 0.0, 0.001, 1.0, 1.0))
    pin = g.math('MULTIPLY', g.rng(ax, 0.180, 0.184, 0.0, 1.0), g.rng(ax, 0.206, 0.210, 1.0, 0.0))
    n = g.noise(20.0, 7, 0.6)
    col = g.mix(g.rng(n, 0.3, 0.8, 0.0, 0.25), (0.62, 0.61, 0.58), (0.45, 0.44, 0.41))
    col = g.mix(stripe, col, (0.34, 0.025, 0.022))
    col = g.mix(pin, col, (0.02, 0.02, 0.022))
    rash = g.rng(g.noise(3.4, 10, 0.76, 0.6, vec=g.map((1.0, 1.0, 2.6))), 0.56, 0.60, 0.0, 1.0)
    col = g.mix(rash, col, (0.17, 0.165, 0.16))
    col = grime(g, col, 0.45)
    col, b = bloody(g, col, 0.60, 0.65, 2.1)
    rough = g.math('ADD', 0.18, g.math('ADD', g.math('MULTIPLY', rash, 0.5), g.math('MULTIPLY', n, 0.12)))
    return g.finish(col, rough, 0.0, g.math('SUBTRACT', g.math('MULTIPLY', n, 0.15), rash), 0.4, 0.012)


def mat_visor(name):
    g = M(name)
    cr = g.vor(5.0, 'DISTANCE_TO_EDGE', vec=g.map((1, 1, 1)))
    cr2 = g.vor(12.0, 'DISTANCE_TO_EDGE')
    n = g.noise(8.0, 6, 0.6)
    col = g.ramp(n, [(0.3, (0.010, 0.011, 0.013)), (0.8, (0.035, 0.038, 0.045))])
    lines = g.math('MAXIMUM', g.rng(cr, 0.0, 0.018, 1.0, 0.0), g.math('MULTIPLY', g.rng(cr2, 0.0, 0.012, 0.7, 0.0), g.rng(n, 0.5, 0.6, 0.0, 1.0)))
    col = g.mix(lines, col, (0.55, 0.57, 0.58))
    col, b = bloody(g, col, 0.60, 0.68, 3.0)
    return g.finish(col, g.math('ADD', 0.05, g.math('MULTIPLY', lines, 0.4)), 0.0, g.math('SUBTRACT', 1.0, lines), 0.3, 0.008)


# ================================================================== pieces
def build_wheel():  # Right Arm: the wheel came off with the driver
    clear()
    pid = "GR_SteeringWheel"
    le, st, ru, ic = mat_leather("Leather"), mat_steel("Steel", True), K.mat_rubber("Plastic"), K.mat_ichor("Ichor")
    C = Vector((0.0, -1.42, -0.82))
    R = 0.74

    def P(a, r=R, x=0.0):
        return (C.x + x, C.y + r * math.sin(a), C.z + r * math.cos(a))
    objs = []
    bm = bmesh.new()
    n = 72
    tube(bm, [P(i / n * math.tau, R, 0.05) for i in range(n)],
         [0.078 + 0.010 * max(0.0, math.sin(i / n * math.tau * 18)) for i in range(n)], segs=12, closed=True, amp=0.004, seed=2)
    objs.append(mkobj("rim", bm, le))
    bm = bmesh.new()  # stitching along the inner rim
    for i in range(0, 60):
        a = i / 60 * math.tau
        tube(bm, [P(a, R - 0.082, 0.03), P(a + 0.05, R - 0.082, 0.07)], [0.007, 0.007], segs=5, tip=False)
    objs.append(mkobj("stitch", bm, mat_tape("Thread")))
    bm = bmesh.new()
    for a in (0.25, math.pi - 0.25, -math.pi / 2):
        for off in (-0.05, 0.05):
            tube(bm, [P(a + off, 0.16, -0.05), P(a + off * 0.7, 0.42, -0.01), P(a + off * 0.55, R - 0.05, 0.05)],
                 [0.040, 0.034, 0.030], segs=8, tip=False, flat=0.55)
    objs.append(mkobj("spokes", bm, st))
    bm = bmesh.new()
    blob(bm, (C.x + 0.02, C.y, C.z), (0.10, 0.20, 0.20), 3, 0.05, 4)
    objs.append(mkobj("horn", bm, ru))
    bm = bmesh.new()  # snapped column with splines
    tube(bm, [(C.x - 0.06, C.y, C.z), (C.x - 0.30, C.y - 0.01, C.z + 0.02), (C.x - 0.42, C.y - 0.03, C.z + 0.03)], [0.085, 0.075, 0.05],
         segs=16, tip=False, amp=0.01, seed=7)
    for i in range(10):
        a = i / 10 * math.tau
        tube(bm, [(C.x - 0.10, C.y + 0.085 * math.sin(a), C.z + 0.085 * math.cos(a)), (C.x - 0.34, C.y + 0.074 * math.sin(a), C.z + 0.074 * math.cos(a))],
             [0.012, 0.010], segs=5, tip=False)
    objs.append(mkobj("column", bm, st))
    random.seed(3)
    bm = bmesh.new()
    for i in range(6):
        y0, z0 = C.y + random.uniform(-0.05, 0.05), C.z + random.uniform(-0.05, 0.05)
        pts = [(C.x - 0.36, y0, z0)]
        for k in range(1, 7):
            t = k / 6
            pts.append((C.x - 0.36 - 0.10 * math.sin(t * 3 + i), y0 - t * random.uniform(0.45, 0.8), z0 + 0.12 * math.sin(t * 4 + i * 1.7)))
        tube(bm, pts, [0.016] * 7, segs=6, tip=False, seed=i)
    objs.append(mkobj("loom", bm, ru))
    bm = bmesh.new()
    for i in range(5):
        a = math.pi / 2 + random.uniform(-0.5, 0.5)
        blob(bm, P(a, R, 0.05), (0.10, 0.06, 0.09), 2, 0.3, 20 + i)
    objs.append(mkobj("gore", bm, ic))
    return finish(pid, [join(objs, "GR_SteeringWheel_Body")], cam_dir=(1.0, 0.35, 0.15), smooth=False)


def build_glass():  # Torso: through the windscreen, still wearing the belt
    clear()
    pid = "KH_GlassShards"
    gl, we, st, fl, ic = mat_glass("Glass"), mat_webbing("Belt"), mat_steel("Buckle"), K.mat_flesh("Flesh", True), K.mat_ichor("Ichor")
    random.seed(8)
    objs = []
    bm = bmesh.new()

    def belt(u, v):  # left shoulder, over the chest, to the right hip, then round to the back at the top
        t = u
        x = 0.62 - 1.34 * t
        y = 1.02 - 1.86 * t
        z = -0.545 - 0.03 * math.sin(t * math.pi)
        if t < 0.12:
            k = t / 0.12
            y, z = 1.03, 0.50 - 1.04 * k
            x = 0.70 - 0.08 * k
        w = 0.20
        nx, ny = 0.81, -0.585
        s = (v - 0.5) * w
        return (x + nx * s, y - ny * s if t >= 0.12 else y, z + (s * 0.0) + 0.006 * math.sin(v * 9 + u * 40))
    sheet(bm, 60, 6, belt, 0.022)
    objs.append(mkobj("belt", bm, we))
    bm = bmesh.new()

    def tail(u, v):
        return (-0.72 - 0.10 * math.sin(u * 2.2), -0.82 - u * 0.85, -0.54 - 0.12 * math.sin(u * 3.2) + (v - 0.5) * 0.18)
    sheet(bm, 18, 5, tail, 0.022)
    objs.append(mkobj("tail", bm, we))
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, verts=bm.verts, vec=(0.20, 0.06, 0.26))
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.018, segments=3, affect='EDGES')
    objs.append(mkobj("buckle", bm, st, smooth=False, loc=r2b(-0.70, -0.80, -0.58)))
    shards, wounds, drips = bmesh.new(), bmesh.new(), bmesh.new()
    spots = [(-0.52, 0.62), (-0.18, 0.40), (-0.62, 0.18), (0.36, 0.20), (0.10, -0.12), (0.62, -0.30), (-0.30, -0.42), (0.34, -0.62),
             (-0.05, 0.76), (0.72, 0.42), (0.02, -0.78), (-0.78, 0.80), (0.52, 0.74)]
    for i, (x, y) in enumerate(spots):
        L = random.uniform(0.30, 0.72)
        w = random.uniform(0.12, 0.26)
        th = random.uniform(0.018, 0.028)
        d = Vector((x * 0.55 + random.uniform(-0.35, 0.35), random.uniform(-0.45, 0.45), -1.0)).normalized()
        side = d.cross(Vector((random.uniform(-1, 1), random.uniform(-1, 1), 0.1))).normalized()
        nrm = d.cross(side).normalized()
        b0 = Vector((x, y, -0.44))
        prof = [(-0.5, 0.0), (0.5, 0.0), (0.62 * random.uniform(0.6, 1.0), random.uniform(0.35, 0.6)), (random.uniform(-0.1, 0.25), 1.0),
                (-0.55 * random.uniform(0.5, 1.0), random.uniform(0.45, 0.75))]
        fr, bk = [], []
        for (a, t) in prof:
            p = b0 + side * (a * w) + d * (t * L)
            fr.append(shards.verts.new(r2b(*(p + nrm * th))))
            bk.append(shards.verts.new(r2b(*(p - nrm * th))))
        shards.faces.new(fr)
        shards.faces.new(list(reversed(bk)))
        for a in range(5):
            b = (a + 1) % 5
            shards.faces.new((fr[a], bk[a], bk[b], fr[b]))
        blob(wounds, (x, y, -0.50), (w * 0.85, w * 0.6, 0.055), 2, 0.35, 30 + i)
        ln = random.uniform(0.25, 0.75)
        tube(drips, [(x, y - 0.04, -0.515), (x + 0.02, y - ln * 0.5, -0.518), (x - 0.01, max(-0.98, y - ln), -0.514)],
             [0.034, 0.024, 0.010], segs=7, tip=True, amp=0.006, seed=60 + i, flat=0.45)
    bmesh.ops.bevel(shards, geom=list(shards.edges), offset=0.006, segments=1, affect='EDGES')
    objs.append(mkobj("shards", shards, gl, smooth=False))
    objs.append(mkobj("wounds", wounds, fl))
    objs.append(mkobj("drips", drips, ic))
    return finish(pid, [join(objs, "KH_GlassShards_Body")], cam_dir=(0.35, 1.0, 0.25), smooth=False)


def build_helmet():  # Head: a full-face lid that takes three rounds before it splits
    clear()
    pid = "GR_RacerHelmet"
    sh, vi, ru, st = mat_shell("Shell"), mat_visor("Visor"), K.mat_rubber("Rubber"), mat_steel("Vent", True)
    NU, NV = 96, 64

    def surf(a, e, half, n=3.1):  # a: 0 = front (-Z), e: -pi/2..pi/2
        d = Vector((math.sin(a) * math.cos(e), math.sin(e), -math.cos(a) * math.cos(e)))
        p = head_surface(d, half, n)
        p.y = p.y * 1.02 + 0.03
        if d.z < 0 and e < -0.05:  # the chin bar pushes forward
            k = max(0.0, -d.z) ** 2 * min(1.0, (-e - 0.05) / 0.35)
            p.z -= 0.16 * k
        return p

    def opening(a, e):
        a = (a + math.pi) % math.tau - math.pi
        return abs(a) < 1.18 and -0.20 < e < 0.50 - 0.10 * (abs(a) / 1.18) ** 2
    bm = bmesh.new()
    lo = -1.02
    grid = [[bm.verts.new(r2b(*surf(i / NU * math.tau, lo + (math.pi / 2 - lo) * j / NV, 0.735))) for i in range(NU)] for j in range(NV)]
    top = bm.verts.new(r2b(*surf(0, math.pi / 2, 0.735)))
    for j in range(NV - 1):
        for i in range(NU):
            a, e = (i + 0.5) / NU * math.tau, lo + (math.pi / 2 - lo) * (j + 0.5) / NV
            if opening(a, e):
                continue
            bm.faces.new((grid[j][i], grid[j][(i + 1) % NU], grid[j + 1][(i + 1) % NU], grid[j + 1][i]))
    for i in range(NU):
        bm.faces.new((grid[NV - 1][i], grid[NV - 1][(i + 1) % NU], top))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.solidify(bm, geom=list(bm.faces), thickness=0.055)
    shell = mkobj("shell", bm, sh)
    bm = bmesh.new()

    def vis(u, v):
        a, e = -1.24 + 2.48 * v, -0.25 + 0.80 * u
        p = surf(a, e, 0.728)
        return (p.x * 1.004, p.y, p.z * 1.004)
    sheet(bm, 26, 48, vis, 0.02)
    visor = mkobj("visor", bm, vi)
    rubber = bmesh.new()
    ring = []
    for i in range(80):
        t = i / 80 * math.tau
        a = 1.18 * max(-1, min(1, 1.25 * math.cos(t)))
        e = 0.15 + 0.35 * max(-1, min(1, 1.25 * math.sin(t)))
        p = surf(a, e, 0.745)
        ring.append(tuple(p))
    tube(rubber, ring, [0.022] * 80, segs=8, closed=True)
    neck = [tuple(surf(i / 72 * math.tau, lo, 0.72)) for i in range(72)]
    tube(rubber, neck, [0.038] * 72, segs=8, closed=True)
    rub = mkobj("rubber", rubber, ru)
    vent = bmesh.new()
    for k in (-2, -1, 0, 1, 2):
        p = surf(k * 0.12, -0.52, 0.745)
        tube(vent, [(p.x - 0.03, p.y + 0.05, p.z - 0.01), (p.x + 0.03, p.y - 0.05, p.z - 0.01)], [0.018, 0.018], segs=8, tip=False, flat=0.6)
    for sd in (-1, 1):
        p = surf(sd * 1.38, 0.12, 0.745)
        for r, o in ((0.115, 0.02), (0.075, 0.045)):
            tube(vent, [(p.x - sd * 0.02, p.y, p.z), (p.x + sd * o, p.y, p.z)], [r, r * 0.92], segs=24, tip=False)
        q = surf(sd * 0.30, 1.02, 0.745)
        tube(vent, [(q.x, q.y + 0.004, q.z - 0.10), (q.x, q.y + 0.02, q.z), (q.x, q.y + 0.01, q.z + 0.12)], [0.03, 0.045, 0.02], segs=10, tip=True, flat=0.5)
    ven = mkobj("vents", vent, st)
    return finish(pid, [join([shell, visor, rub, ven], "Helmet_Body")], cam_dir=(0.55, 1.0, 0.2), smooth=False)


def build_cans():  # Torso back: the pump attendant carried two cans home
    clear()
    pid = "GR_FuelCans"
    rc, st, we, ru = mat_redcan("Can"), mat_steel("Cap"), mat_webbing("Strap"), K.mat_rubber("Spout")
    objs = []
    for sd in (-1, 1):
        cx, cy, cz = sd * 0.50, 0.08, 0.86
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, verts=bm.verts, vec=(0.88, 0.44, 1.32))
        for v in bm.verts:  # sloped top corner by the spout
            if v.co.z > 0 and v.co.x * sd > 0:
                v.co.z -= 0.16
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.075, segments=5, affect='EDGES')
        objs.append(mkobj(f"can{sd}", bm, rc, loc=r2b(cx, cy, cz)))
        bm = bmesh.new()
        for face in (-1, 1):  # pressed X ribs and the border bead
            z = cz + face * 0.222
            for (x0, y0, x1, y1) in ((-0.30, -0.48, 0.30, 0.40), (0.30, -0.48, -0.30, 0.40)):
                tube(bm, [(cx + x0, cy + y0, z), (cx + (x0 + x1) / 2, cy + (y0 + y1) / 2, z), (cx + x1, cy + y1, z)], [0.032] * 3, segs=8, tip=True, flat=0.6)
            per = [(-0.35, -0.55), (0.35, -0.55), (0.35, 0.44), (-0.35, 0.44)]
            pts = []
            for i in range(4):
                a, b = per[i], per[(i + 1) % 4]
                for k in range(8):
                    pts.append((cx + a[0] + (b[0] - a[0]) * k / 8, cy + a[1] + (b[1] - a[1]) * k / 8, z))
            tube(bm, pts, [0.018] * len(pts), segs=6, closed=True)
        for k in (-0.11, 0.0, 0.11):
            tube(bm, [(cx - sd * 0.28, cy + 0.62, cz + k), (cx - sd * 0.24, cy + 0.80, cz + k), (cx + sd * 0.08, cy + 0.80, cz + k), (cx + sd * 0.12, cy + 0.58, cz + k)],
                 [0.028] * 4, segs=8, tip=False)
        objs.append(mkobj(f"ribs{sd}", bm, rc))
        bm = bmesh.new()
        tube(bm, [(cx + sd * 0.30, cy + 0.44, cz), (cx + sd * 0.36, cy + 0.60, cz)], [0.085, 0.085], segs=20, tip=False)
        tube(bm, [(cx + sd * 0.355, cy + 0.585, cz), (cx + sd * 0.385, cy + 0.665, cz)], [0.11, 0.11], segs=20, tip=False)
        objs.append(mkobj(f"cap{sd}", bm, st))
    bm = bmesh.new()
    tube(bm, [(0.88, 0.76, 0.86), (0.98, 0.95, 0.80), (1.05, 0.98, 0.62), (1.08, 0.78, 0.50)], [0.05, 0.05, 0.045, 0.04], segs=12, tip=False)
    objs.append(mkobj("spout", bm, ru))
    bm = bmesh.new()
    for y in (0.42, -0.34):
        def strap(u, v, y=y):
            t = u * math.tau
            x = 1.02 * max(-1, min(1, 1.35 * math.cos(t)))
            z = 0.52 + 0.60 * max(-1, min(1, 1.35 * math.sin(t)))
            return (x * 1.01, y + (v - 0.5) * 0.13, z)
        sheet(bm, 80, 4, strap, 0.024)
    for sd in (-1, 1):
        def sling(u, v, sd=sd):
            t = u
            z = 0.60 - 1.16 * min(1, t / 0.45)
            y = 1.03 if t < 0.45 else 1.03 - (t - 0.45) / 0.55 * 1.7
            return (sd * 0.52 + (v - 0.5) * 0.16, y + 0.0, z if t < 0.45 else -0.56)
        sheet(bm, 40, 4, sling, 0.024)
    objs.append(mkobj("straps", bm, we))
    return finish(pid, [join(objs, "GR_FuelCans_Body")], cam_dir=(0.5, -1.0, 0.3), smooth=False)


def build_bat():  # Right Arm: the gang's nail bat
    clear()
    pid = "GR_NailBat"
    wo, ta, st, ic = mat_wood("Wood"), mat_tape("Tape"), mat_steel("Nail"), K.mat_ichor("Ichor")
    A, B = Vector((0.02, -0.92, 0.62)), Vector((0.10, -1.30, -2.75))
    ax = (B - A).normalized()

    def at(t):
        return A + (B - A) * t
    prof = [(0.0, 0.085), (0.012, 0.10), (0.03, 0.085), (0.05, 0.056), (0.15, 0.054), (0.30, 0.066), (0.45, 0.092), (0.60, 0.122),
            (0.75, 0.140), (0.90, 0.143), (0.965, 0.135), (0.99, 0.105), (1.0, 0.05)]
    bm = bmesh.new()
    tube(bm, [tuple(at(t)) for t, _ in prof], [r for _, r in prof], segs=28, tip=True, amp=0.004, seed=1)
    objs = [mkobj("bat", bm, wo)]
    u = ax.cross(Vector((0, 1, 0))).normalized()
    v = ax.cross(u).normalized()
    bm = bmesh.new()  # grip tape wound in a spiral
    n = 260
    tube(bm, [tuple(at(0.05 + 0.24 * i / n) + (u * math.cos(i * 0.36) + v * math.sin(i * 0.36)) * (0.058 + 0.010 * i / n)) for i in range(n)],
         [0.022] * n, segs=5, tip=False, flat=0.35)
    objs.append(mkobj("tape", bm, ta))
    random.seed(12)
    bm = bmesh.new()
    for i in range(34):
        t = 0.58 + 0.38 * random.random()
        a = i * 2.399
        d = (u * math.cos(a) + v * math.sin(a) + ax * random.uniform(-0.25, 0.25)).normalized()
        c = at(t)
        L = random.uniform(0.20, 0.32)
        bend = d.cross(ax) * random.uniform(-0.05, 0.05)
        tube(bm, [tuple(c), tuple(c + d * L * 0.6), tuple(c + d * L + bend)], [0.013, 0.012, 0.008], segs=7, tip=True, seed=i)
        o = c - d * 0.142  # the head on the other side
        tube(bm, [tuple(o), tuple(o - d * 0.02)], [0.030, 0.028], segs=10, tip=False)
    objs.append(mkobj("nails", bm, st))
    bm = bmesh.new()
    for i in range(9):
        t = random.uniform(0.62, 0.97)
        a = random.uniform(0, math.tau)
        c = at(t) + (u * math.cos(a) + v * math.sin(a)) * 0.13
        blob(bm, tuple(c), (0.06, 0.04, 0.09), 2, 0.4, 70 + i)
    objs.append(mkobj("gore", bm, ic))
    return finish(pid, [join(objs, "GR_NailBat_Body")], cam_dir=(1.0, 0.2, 0.25), smooth=False)


BUILDERS = {"GR_SteeringWheel": build_wheel, "KH_GlassShards": build_glass, "GR_RacerHelmet": build_helmet,
            "GR_FuelCans": build_cans, "GR_NailBat": build_bat}

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["ALL"]
    names = list(BUILDERS) if (not argv or "ALL" in argv) else argv
    man_p = os.path.join(K.OUT, "manifest_highway.json")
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
    print("HIGHWAY_KIT_DONE", flush=True)
