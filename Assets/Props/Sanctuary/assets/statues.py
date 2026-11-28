"""Sculpted stone pieces (metaball sculpt -> mesh -> decimate -> baked atlas):
Komainu_A / Komainu_Un (guardian lion-dog pair, ref 7/9/13), Dragon_Pillar (carved column, ref 9/13),
Rock_A..D (mossy garden boulders / stepping stones)."""
import math, random
import bpy, bmesh
from mathutils import Vector, noise
from kit import Asset, sh_box, sh_lathe, sh_beam_path, sh_cyl, sh_ball, M, TAU


def metaball_mesh(elements, resolution=0.07, decimate=None, name="mb"):
    """elements: list of (kind, (x,y,z), radius, (sx,sy,sz)). Returns a bmesh."""
    mb = bpy.data.metaballs.new(name)
    mb.resolution = resolution
    mb.render_resolution = resolution
    # with threshold 0.3 the visible surface sits at 0.575 x radius: scale radii so the
    # sizes given are the real visible ones (ellipsoid sizes = semi-axes)
    mb.threshold = 0.3
    for kind, co, r, s in elements:
        e = mb.elements.new(type=kind)
        e.co = co
        e.radius = r * 1.74
        if kind in ("ELLIPSOID", "CAPSULE", "PLANE", "CUBE"):
            e.size_x, e.size_y, e.size_z = s
    ob = bpy.data.objects.new(name, mb)
    bpy.context.scene.collection.objects.link(ob)
    if decimate:
        mod = ob.modifiers.new("dec", 'DECIMATE') if hasattr(ob, "modifiers") else None
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    bpy.data.objects.remove(ob)
    tmp = bpy.data.objects.new(name + "_m", me)
    bpy.context.scene.collection.objects.link(tmp)
    if decimate and len(me.polygons) > decimate:
        d = tmp.modifiers.new("dec", 'DECIMATE')
        d.ratio = decimate / len(me.polygons)
        dg = bpy.context.evaluated_depsgraph_get()
        me2 = bpy.data.meshes.new_from_object(tmp.evaluated_get(dg))
    else:
        me2 = me
    bm = bmesh.new()
    bm.from_mesh(me2)
    bpy.data.objects.remove(tmp)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def weather(bm, amp=0.03, freq=3.0, seed=0.0):
    """Erode a sculpt a little so it reads as old stone (no perfect blobs)."""
    for v in bm.verts:
        n = noise.noise(v.co * freq + Vector((seed, seed * 0.7, 1.3)))
        v.co += v.normal * n * amp
    bm.normal_update()


def E(co, r, s=(1, 1, 1), kind="ELLIPSOID"):
    return (kind, co, r, s)


def komainu(open_mouth=True):
    name = "Komainu_A" if open_mouth else "Komainu_Un"
    A = Asset(name, seed=61 if open_mouth else 67)
    A.bake = True
    # pedestal: stepped stone block
    A.add(sh_box(3.6, 4.6, 0.0, 0.5, 0, 0.1), "stone", bev=0.08, moss=0.6)
    A.add(sh_box(3.0, 4.0, 0.5, 2.3, 0, 0.1), "stone", bev=0.12, moss=0.25)
    A.add(sh_box(3.4, 4.4, 2.3, 2.7, 0, 0.1), "stone", bev=0.1, moss=0.6)
    z0 = 2.7
    els = [
        # hindquarters, seated
        E((-0.62, 0.75, z0 + 0.62), 1.0, (0.62, 0.9, 0.62)), E((0.62, 0.75, z0 + 0.62), 1.0, (0.62, 0.9, 0.62)),
        E((-0.7, 0.05, z0 + 0.22), 1.0, (0.36, 0.55, 0.24)), E((0.7, 0.05, z0 + 0.22), 1.0, (0.36, 0.55, 0.24)),  # hind paws
        # torso rising to a deep chest
        E((0, 0.45, z0 + 1.15), 1.0, (0.78, 0.7, 0.95)), E((0, -0.15, z0 + 1.75), 1.0, (0.75, 0.62, 0.8)),
        # front legs (straight, braced) and paws
        E((-0.48, -0.55, z0 + 0.95), 1.0, (0.26, 0.28, 0.85)), E((0.48, -0.55, z0 + 0.95), 1.0, (0.26, 0.28, 0.85)),
        E((-0.5, -0.82, z0 + 0.16), 1.0, (0.32, 0.45, 0.2)), E((0.5, -0.82, z0 + 0.16), 1.0, (0.32, 0.45, 0.2)),
        # head: skull, brow, broad muzzle, jaw
        E((0, -0.55, z0 + 2.72), 1.0, (0.78, 0.68, 0.66)), E((0, -1.08, z0 + 2.62), 1.0, (0.58, 0.42, 0.36)),
        E((0, -1.02, z0 + 2.95), 1.0, (0.62, 0.3, 0.2)),
        E((0, -1.0 - (0.12 if open_mouth else 0.0), z0 + 2.24 - (0.12 if open_mouth else 0.0)), 1.0, (0.48, 0.38, 0.2)),
        # bulging eyes
        E((-0.3, -1.12, z0 + 2.9), 0.16, kind="BALL"), E((0.3, -1.12, z0 + 2.9), 0.16, kind="BALL"),
        # ears
        E((-0.66, -0.4, z0 + 3.05), 1.0, (0.24, 0.14, 0.3)), E((0.66, -0.4, z0 + 3.05), 1.0, (0.24, 0.14, 0.3)),
    ]
    curls = []                                # carved separately so they stay crisp
    for k in range(13):
        a = math.pi * (0.08 + 0.84 * k / 12)
        for ring, (rr, zz, yy) in enumerate(((0.86, 2.62, -0.32), (0.74, 2.12, -0.12))):
            curls.append(((math.cos(a) * rr, yy + 0.12 * ring, z0 + zz + math.sin(a) * rr * 0.7), 0.17 + 0.03 * ((k + ring) % 2)))
    for k in range(5):
        for sx in (-1, 1):
            curls.append(((sx * 0.98, 0.45 + 0.24 * k, z0 + 0.9 + 0.1 * (k % 3)), 0.14))
    # flame tail rising at the back
    for k in range(6):
        t = k / 5
        els.append(E((0.0, 1.45 + 0.15 * t, z0 + 0.9 + 1.4 * t), 1.0, (0.36 - 0.1 * t, 0.26, 0.42)))
        for sx in (-1, 1):
            els.append(E((sx * (0.32 - 0.1 * t), 1.5, z0 + 1.0 + 1.3 * t), 0.2, kind="BALL"))
    if open_mouth:  # the 'a' lion rests a paw on the tama (jewel ball)
        els.append(E((0.62, -1.35, z0 + 0.42), 0.46, kind="BALL"))
    bm = metaball_mesh(els, resolution=0.06, decimate=6500, name=name)
    weather(bm, 0.03, 3.5, seed=1.0 if open_mouth else 2.0)
    A.add(bm, "stone", moss=0.5)
    from kit import sh_ball
    for (x, y, z), r in curls:                # snail-shell curls: a ball with a groove ring
        A.add(sh_ball(r, 10, 6, 0.8, z0=-r * 0.8), "stone", M((x, y, z)), moss=0.25)
        A.add(sh_lathe([(r * 0.55, r * 0.55), (r * 0.62, r * 0.68), (r * 0.4, r * 0.74)], 10), "stone", M((x, y, z)))
    for sx in (-1, 1):                        # deep-set bulging eyes with heavy brows
        A.add(sh_ball(0.15, 12, 8, 1.0, z0=-0.15), "stone", M((sx * 0.3, -1.2, z0 + 2.93)))
        A.add(sh_beam_path([Vector((sx * 0.12, -1.18, z0 + 3.12)), Vector((sx * 0.48, -1.1, z0 + 3.16))], 0.16, 0.12), "stone", bev=0.04, seg=1)
    A.add(sh_ball(0.17, 12, 8, 0.8, z0=-0.14), "stone", M((0, -1.52, z0 + 2.72)))          # nose
    for sx in (-1, 1):                        # fangs
        A.add(sh_lathe([(0.06, 0), (0.0, -0.22 if open_mouth else -0.12)], 8), "stone", M((sx * 0.2, -1.42, z0 + 2.48)))
    A.meta["note"] = "pair with Komainu_Un (mouth closed) on the other side of the stair, facing each other slightly"
    return A


def dragon_pillar():
    """Tall octagonal stone column with a dragon coiling up it, cap stone and base (ref 9/13)."""
    A = Asset("Dragon_Pillar", seed=71)
    A.bake = True
    A.add(sh_lathe([(1.8, 0.0), (1.8, 0.5), (1.5, 0.8), (1.35, 1.0)], 8, math.pi / 8), "stone", moss=0.6, bev=0.04)
    A.add(sh_lathe([(1.15, 1.0), (1.1, 8.6)], 8, math.pi / 8, cap0=False), "stone", uv="cyl", moss=0.2)
    A.add(sh_lathe([(1.25, 8.6), (1.65, 8.9), (1.75, 9.6), (1.55, 9.9), (1.65, 10.4), (1.7, 10.9), (0.0, 11.0)], 8, math.pi / 8), "stone", moss=0.8, bev=0.03)
    # carved bands on the shaft
    for zz in (2.2, 7.6):
        A.add(sh_lathe([(1.12, zz), (1.24, zz + 0.1), (1.24, zz + 0.32), (1.12, zz + 0.42)], 8, math.pi / 8, cap0=False, cap1=False), "stone", moss=0.4)
    # the dragon: a thick round body coiling up 2.4 turns, scales, fins, four clawed legs, a head
    from kit import sh_tube_path
    pts, rs, outs = [], [], []
    turns = 2.4
    n = 150
    for i in range(n + 1):
        t = i / n
        a = TAU * turns * t + 0.4
        r = 1.42 + 0.05 * math.sin(t * 50)
        pts.append(Vector((math.cos(a) * r, math.sin(a) * r, 1.2 + 6.6 * t)))
        rs.append(0.12 + 0.3 * math.sin(math.pi * min(1.0, t * 1.08)) ** 0.55)
        outs.append(Vector((math.cos(a), math.sin(a), 0)))
    A.add(sh_tube_path(pts, rs, sides=12), "stone", moss=0.25)
    for i in range(3, n - 4, 2):                 # belly scales: flat rings proud of the body
        if i % 4 == 1:
            A.add(sh_tube_path([pts[i] - (pts[i + 1] - pts[i]) * 0.3, pts[i] + (pts[i + 1] - pts[i]) * 0.3], [rs[i] * 1.12, rs[i] * 1.12], sides=12), "stone")
    for i in range(5, n - 3, 3):                 # dorsal fin spikes along the outside
        p = pts[i]
        o = outs[i]
        A.add(sh_tube_path([p + o * rs[i] * 0.6, p + o * (rs[i] + 0.28) + Vector((0, 0, 0.18))], [0.09, 0.0], sides=6), "stone")
    for i in (26, 62, 98, 128):                  # legs with three-toed claws gripping the column
        p = pts[i]
        o = outs[i]
        knee = p + Vector((0, 0, -0.35)) + o * 0.15
        foot = p + Vector((0, 0, -0.6)) - o * 0.12
        A.add(sh_tube_path([p, knee, foot], [0.16, 0.12, 0.1], sides=8), "stone", moss=0.2)
        side = Vector((-o.y, o.x, 0))
        for k in (-1, 0, 1):
            tip = foot - o * 0.22 + side * (k * 0.12) + Vector((0, 0, -0.1))
            A.add(sh_tube_path([foot, tip], [0.06, 0.0], sides=6), "stone")
    # head at the top of the coil, snarling outward (HS scales the whole head)
    HS = 1.6
    head, o = pts[-1], outs[-1]
    fwd = (o + Vector((0, 0, 0.25))).normalized()
    side = Vector((-o.y, o.x, 0))
    up = Vector((0, 0, 1))
    h0 = head + o * 0.1 * HS + up * 0.15 * HS
    P = lambda f, s_, u: h0 + fwd * (f * HS) + side * (s_ * HS) + up * (u * HS)
    A.add(sh_tube_path([P(-0.2, 0, 0), P(0.35, 0, 0), P(0.75, 0, 0)], [0.36 * HS, 0.32 * HS, 0.18 * HS], sides=12), "stone", moss=0.2)   # skull + snout
    A.add(sh_tube_path([P(0, 0, -0.22), P(0.55, 0, -0.36)], [0.2 * HS, 0.1 * HS], sides=10), "stone")                                       # open jaw
    for s_ in (-1, 1):
        A.add(sh_ball(0.1 * HS, 10, 6, 1.0, z0=-0.1 * HS), "stone", M(P(0.3, s_ * 0.24, 0.22)))                                              # eyes
        A.add(sh_tube_path([P(0, s_ * 0.18, 0.25), P(-0.3, s_ * 0.3, 0.55), P(-0.75, s_ * 0.34, 0.6)], [0.08 * HS, 0.06 * HS, 0.0], sides=8), "stone")   # horns
        A.add(sh_tube_path([P(0.72, s_ * 0.12, 0), P(1.0, s_ * 0.45, -0.1), P(1.05, s_ * 0.8, -0.45)], [0.04 * HS, 0.03 * HS, 0.0], sides=6), "stone")  # whiskers
        for k in range(3):                                                                                                                    # fangs
            A.add(sh_tube_path([P(0.45 + k * 0.1, s_ * 0.12, -0.12), P(0.45 + k * 0.1, s_ * 0.12, -0.3)], [0.035 * HS, 0.0], sides=6), "stone")
    for k in range(5):                           # mane spikes behind the head
        a2 = -0.9 + 1.8 * k / 4
        d = (-fwd * math.cos(a2) + side * math.sin(a2) * 0.8 + up * 0.3).normalized()
        A.add(sh_tube_path([P(-0.1, 0, 0), P(-0.1, 0, 0) + d * 0.55 * HS], [0.09 * HS, 0.0], sides=6), "stone")
    A.meta["note"] = "carved column; the dragon's head faces outward at the top of the coil"
    return A


def rock(name, seed, size=(3.0, 2.4, 1.6), moss=0.8):
    A = Asset(name, seed=seed)
    A.bake = True
    rnd = random.Random(seed)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=5, radius=1.0)
    sx, sy, sz = size
    for v in bm.verts:
        p = v.co.copy()
        d = 1.0 + 0.28 * noise.noise(p * 1.3 + Vector((seed, 0, 0))) + 0.1 * noise.noise(p * 3.5 + Vector((0, seed, 0)))
        # flatten the base and chip the top into facets
        p *= d
        p.x *= sx / 2; p.y *= sy / 2; p.z *= sz / 2
        if p.z < -sz * 0.2:
            p.z = -sz * 0.2 + (p.z + sz * 0.2) * 0.15
        v.co = p
    for v in bm.verts:
        v.co.z += sz * 0.2
    bm.normal_update()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    A.add(bm, "stone", moss=moss)
    return A


BUILDERS = {"Komainu_A": lambda: komainu(True), "Komainu_Un": lambda: komainu(False), "Dragon_Pillar": dragon_pillar,
            "Rock_A": lambda: rock("Rock_A", 81, (4.2, 3.4, 2.4)), "Rock_B": lambda: rock("Rock_B", 82, (2.6, 2.2, 1.6)),
            "Rock_C": lambda: rock("Rock_C", 83, (6.5, 4.8, 3.6), 0.9), "Rock_Step": lambda: rock("Rock_Step", 84, (3.0, 2.6, 0.7), 0.4)}
