# Spell props, set 2 (Nov 17 2026): Onibi wisp, Kodama tree spirit, Ishigaki stone wall,
# Iwanami rock spikes. Headless Blender:
#   blender -b --factory-startup -P spell_kit2.py -- all | SK_Onibi SK_Kodama SK_Ishigaki SK_Iwanami
# Same conventions as spell_kit.py / ally_r6.py (groups <Group>, markers, 1 unit = 1 stud,
# origin at the ground centre unless noted, front = Blender -Y).
import bpy, bmesh, math, os, sys, json, random
from mathutils import Vector, Matrix
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import ally_r6 as A
import spell_kit as SK

R = math.radians
A.COL.update({"Ghost": (160, 220, 255), "Core": (240, 250, 255), "Bark": (96, 70, 46), "Paint": (176, 40, 36), "Mask": (232, 214, 180),
              "Hair": (20, 18, 18), "Moss": (70, 96, 48), "Stone": (128, 124, 116), "StoneDark": (88, 86, 82), "Rock": (110, 104, 96),
              "RockDark": (70, 66, 62)})


def lathe_fn(g, prof, segs=32, fn=None, smooth=True, cap0=True, cap1=True):
    """lathe whose radius can vary with angle: fn(theta, z, r) -> (r, theta)"""
    p = bmesh.new()
    rings = []
    for (r, z) in prof:
        ring = []
        for i in range(segs):
            th = 2 * math.pi * i / segs
            rr, tt = (r, th) if fn is None else fn(th, z, r)
            ring.append(p.verts.new((rr * math.cos(tt), rr * math.sin(tt), z)))
        rings.append(ring)
    for k in range(len(rings) - 1):
        a, b = rings[k], rings[k + 1]
        for i in range(segs):
            j = (i + 1) % segs
            f = p.faces.new((a[i], a[j], b[j], b[i]))
            f.smooth = smooth
    if cap0 and prof[0][0] > 1e-4:
        p.faces.new(list(reversed(rings[0])))
    if cap1 and prof[-1][0] > 1e-4:
        p.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(p, faces=p.faces)
    return p


def put(g, p, M=None):
    if M is not None:
        bmesh.ops.transform(p, matrix=M, verts=p.verts)
    A.merge(g, p)


def blob(g, r, c, scale=(1, 1, 1), noise=0.0, seed=1, segs=16, smooth=True):
    rnd = random.Random(seed)
    p = bmesh.new()
    bmesh.ops.create_uvsphere(p, u_segments=segs, v_segments=max(6, segs // 2), radius=r)
    for v in p.verts:
        f = 1 + (rnd.uniform(-noise, noise) if noise else 0)
        v.co = Vector((v.co.x * scale[0] * f + c[0], v.co.y * scale[1] * f + c[1], v.co.z * scale[2] * f + c[2]))
    for f in p.faces:
        f.smooth = smooth
    A.merge(g, p)


# ------------------------------------------------------------------ SK_Onibi (origin = flame centre)
def onibi():
    prof = [(0.05, 0.0), (0.32, 0.08), (0.52, 0.32), (0.6, 0.62), (0.56, 0.95), (0.44, 1.3), (0.3, 1.65), (0.16, 1.98), (0.06, 2.25), (0.01, 2.45)]
    prof = [(r, z - 0.85) for (r, z) in prof]

    def licks(th, z, r):
        t = (z + 0.85) / 2.45
        return r * (1 + 0.2 * math.sin(5 * th + z * 5.5) * t), th + z * 0.9
    put("Ghost", lathe_fn("Ghost", prof, segs=40, fn=licks))
    inner = [(r * 0.55, z * 0.8 - 0.05) for (r, z) in prof]
    put("Core", lathe_fn("Core", inner, segs=28, fn=lambda th, z, r: (r * (1 + 0.12 * math.sin(4 * th - z * 6)), th - z * 0.7)))
    for k in range(3):
        a = 2 * math.pi * k / 3
        blob("Core", 0.09, (math.cos(a) * 0.85, math.sin(a) * 0.85, -0.2 + 0.25 * k), segs=10)


# ------------------------------------------------------------------ SK_Kodama (kokeshi-like tree spirit)
def kodama():
    rnd = random.Random(5)
    # roots spreading over the ground
    for k in range(6):
        a = 2 * math.pi * k / 6 + rnd.uniform(-0.2, 0.2)
        pts, rad = [], []
        for i in range(12):
            t = i / 11
            d = 0.45 + t * rnd.uniform(1.2, 1.7)
            pts.append(Vector((math.cos(a + 0.25 * t) * d, math.sin(a + 0.25 * t) * d, 0.35 * (1 - t) ** 1.5 - 0.05)))
            rad.append(0.2 * (1 - t) + 0.03)
        SK.sweep("Bark", pts, rad, segs=8, cap1=False)
    # carved body with vertical bark grooves
    body = [(0.78, 0.0), (0.7, 0.15), (0.6, 0.45), (0.56, 0.9), (0.55, 1.4), (0.52, 1.85), (0.46, 2.0)]
    put("Bark", lathe_fn("Bark", body, segs=48, fn=lambda th, z, r: (r * (1 + 0.035 * math.sin(16 * th + z * 1.5)), th)))
    # painted kokeshi bands and flower dots
    for (z0, z1, g) in ((0.62, 0.74, "Paint"), (1.28, 1.36, "Hair"), (1.58, 1.72, "Paint")):
        r0 = 0.575
        put(g, lathe_fn(g, [(r0, z0), (r0 + 0.012, z0 + 0.01), (r0 + 0.012, z1 - 0.01), (r0, z1)], segs=48, smooth=False, cap0=False, cap1=False))
    for k in range(6):
        a = 2 * math.pi * k / 6
        blob("Paint", 0.08, (math.cos(a) * 0.565, math.sin(a) * 0.565, 1.05), scale=(1, 1, 1), segs=10)
    # head: a lacquered round head with a black hair cap, closed painted eyes and cheeks
    hz, hr = 2.55, 0.64
    blob("Mask", hr, (0, 0, hz), scale=(1, 1, 0.92), segs=28)
    cap = []
    for i in range(10):
        t = R(26 + 62 * i / 9)
        cap.append((hr * 1.025 * math.cos(t), hz + hr * 0.92 * 1.025 * math.sin(t)))
    put("Hair", lathe_fn("Hair", cap, segs=40, cap0=False, cap1=True))
    for sx in (-1, 1):
        pts = []
        for i in range(9):
            t = R(200 + 140 * i / 8)
            x = sx * 0.22 + 0.11 * math.cos(t)
            z = hz + 0.02 + 0.06 * math.sin(t) + 0.04
            y = -math.sqrt(max(0.0, (hr * 0.995) ** 2 - x * x - ((z - hz) / 0.92) ** 2)) - 0.01
            pts.append(Vector((x, y, z)))
        SK.sweep("Face", pts, [0.022] * len(pts), segs=6)
        blob("Paint", 0.075, (sx * 0.34, -0.53, hz - 0.17), scale=(1, 0.35, 0.7), segs=12)
    blob("Face", 0.035, (0, -0.6, hz - 0.22), scale=(1.6, 0.4, 1), segs=10)
    # leaf sprout crown
    for k in range(5):
        a = 2 * math.pi * k / 5
        d = Vector((math.cos(a) * 0.6, math.sin(a) * 0.6, 1.0)).normalized()
        c = Vector((0, 0, hz + hr * 0.85)) + d * 0.35
        M = Matrix.Translation(c) @ Vector((0, 0, 1)).rotation_difference(d).to_matrix().to_4x4() @ Matrix.Rotation(a, 4, 'Z')
        leaf = [(0.16 * math.sin(math.pi * k2 / 10) * s, -0.3 + 0.6 * (k2 / 10)) for s in (1, -1) for k2 in (range(11) if s > 0 else range(10, -1, -1))]
        SK.strip("Leaf", leaf, 0.02, M)
    SK.sweep("Bark", [Vector((0, 0, hz + 0.5)), Vector((0.05, 0.02, hz + 0.75)), Vector((0.12, 0.0, hz + 0.95))], [0.05, 0.035, 0.015], segs=8)
    # moss clumps at the foot
    for k in range(7):
        a = rnd.uniform(0, 2 * math.pi)
        blob("Moss", rnd.uniform(0.18, 0.3), (math.cos(a) * 0.75, math.sin(a) * 0.75, 0.08), scale=(1.4, 1.4, 0.45), noise=0.25, seed=k, segs=12)


# ------------------------------------------------------------------ SK_Ishigaki (castle stone wall)
def ishigaki(L=14.0, H=6.0, T=3.0):
    rnd = random.Random(11)

    def front(z):  # the wall leans back and curves up (musha-gaeshi)
        return -T / 2 + 0.1 * z + 0.018 * z * z
    # core so no gaps show through
    A.rbox("StoneDark", (L - 0.4, T * 0.4, H - 0.4), (0, 0.75, (H - 0.4) / 2), r=0.1, segs=1)
    z = 0.0
    row = 0
    while z < H - 0.55:
        h = rnd.uniform(0.85, 1.25)
        if H - 0.45 - (z + h) < 0.7:
            h = H - 0.45 - z
        x = -L / 2 + (0.6 if row % 2 else 0.0)
        while x < L / 2 - 0.4:
            w = min(rnd.uniform(1.3, 2.5), L / 2 - x)
            if w < 0.5:
                break
            d = rnd.uniform(1.6, 2.2)
            zc = z + h / 2
            y = front(zc) + d / 2 - rnd.uniform(0.0, 0.08)
            g = "StoneDark" if rnd.random() < 0.3 else "Stone"
            A.rbox(g, (w - 0.06, d, h - 0.06), (x + w / 2, y, zc), r=0.13, segs=2,
                   rot=(rnd.uniform(-2, 2) - math.degrees(math.atan(0.1 + 0.036 * zc)), rnd.uniform(-2.5, 2.5), rnd.uniform(-1.5, 1.5)))
            if rnd.random() < 0.18:
                blob("Moss", rnd.uniform(0.18, 0.32), (x + w * rnd.uniform(0.3, 0.7), y - d / 2 + 0.1, zc + h / 2 - 0.04), scale=(1.6, 0.8, 0.35),
                     noise=0.25, seed=int(x * 10 + zc * 100), segs=10)
            x += w
        z += h
        row += 1
    # cap stones
    x = -L / 2
    while x < L / 2 - 0.3:
        w = min(rnd.uniform(2.2, 3.2), L / 2 - x)
        A.rbox("Stone", (w - 0.05, T * 0.95, 0.55), (x + w / 2, front(H) + T * 0.45, H - 0.2), r=0.14, segs=2,
               rot=(0, rnd.uniform(-1, 1), rnd.uniform(-1, 1)))
        x += w


# ------------------------------------------------------------------ SK_Iwanami (rock spikes)
def spike(g, base, height, r0, lean, seed):
    rnd = random.Random(seed)
    p = bmesh.new()
    sides = 7
    offs = [rnd.uniform(0.75, 1.15) for _ in range(sides)]
    rings = []
    n = 6
    for i in range(n + 1):
        t = i / n
        r = r0 * (1 - t) ** 1.2 + 0.02
        tw = t * 0.6
        ring = []
        for k in range(sides):
            a = 2 * math.pi * k / sides + tw
            rr = r * offs[k] * (1 + rnd.uniform(-0.06, 0.06))
            ring.append(p.verts.new((base[0] + math.cos(a) * rr + lean[0] * t * height, base[1] + math.sin(a) * rr + lean[1] * t * height, base[2] + t * height)))
        rings.append(ring)
    for i in range(n):
        for k in range(sides):
            j = (k + 1) % sides
            p.faces.new((rings[i][k], rings[i][j], rings[i + 1][j], rings[i + 1][k]))
    p.faces.new(list(reversed(rings[0])))
    p.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(p, faces=p.faces)
    A.merge(g, p)


def iwanami():
    spike("Rock", (0, 0, -0.5), 4.4, 0.95, (0.08, -0.12), 1)
    spike("Rock", (0.85, 0.3, -0.4), 2.8, 0.62, (0.25, 0.05), 2)
    spike("RockDark", (-0.75, 0.45, -0.4), 2.2, 0.55, (-0.3, 0.1), 3)
    spike("RockDark", (0.1, -0.85, -0.3), 1.6, 0.45, (0.05, -0.35), 4)
    rnd = random.Random(9)
    for k in range(8):
        a = rnd.uniform(0, 2 * math.pi)
        d = rnd.uniform(1.0, 1.8)
        blob("RockDark" if k % 2 else "Rock", rnd.uniform(0.14, 0.3), (math.cos(a) * d, math.sin(a) * d, 0.05), scale=(1.2, 1, 0.7), noise=0.3, seed=k, segs=8, smooth=False)


PIECES = {"SK_Onibi": onibi, "SK_Kodama": kodama, "SK_Ishigaki": ishigaki, "SK_Iwanami": iwanami}
PREV_CAM = {"SK_Onibi": ((-0.4, -1.0, 0.25), 6.5, (0, 0, 0.2)), "SK_Kodama": ((-0.45, -1.0, 0.3), 9.5, (0, 0, 1.6)),
            "SK_Ishigaki": ((-0.6, -1.0, 0.35), 24.0, (0, 0, 2.6)), "SK_Iwanami": ((-0.6, -1.0, 0.35), 10.5, (0, 0, 1.6))}


def run(names):
    for nm in names:
        A.clear_scene()
        A.G.clear()
        A.NAME = nm
        PIECES[nm]()
        objs, marks, tris = A.build_objects()
        A.OUT_FBX = os.path.join(SK.OUT, nm + ".fbx")
        A.export(objs + marks)
        d, dist, tgt = PREV_CAM[nm]
        A.render(os.path.join(A.PREV, nm + ".png"), objs, d, dist=dist, target=tgt, res=(900, 700))
        with open(os.path.join(A.MAN, nm + ".json"), "w") as f:
            json.dump({"name": nm, "groups": tris, "colliders": [], "anchors": [], "fbx": A.OUT_FBX}, f)
        print("BUILT", nm, json.dumps({"tris": sum(tris.values()), "groups": tris}))


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["all"]
    run(list(PIECES.keys()) if (not argv or argv[0] == "all") else argv)
