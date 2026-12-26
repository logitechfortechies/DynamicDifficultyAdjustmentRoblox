# town_part2.py - ground, underground, railway, quay and furniture of the new Ward (exec'd by town_kit.py)
WK["COLORS"].update({"AsphaltOld": (0.13, 0.13, 0.135), "AsphaltPatch": (0.075, 0.075, 0.08), "Paving": (0.50, 0.47, 0.42), "PavingB": (0.42, 0.36, 0.32), "Cast": (0.20, 0.19, 0.18), "Water": (0.02, 0.02, 0.025),
    "TrainWhite": (0.74, 0.74, 0.72), "TrainBand": (0.10, 0.30, 0.26), "Seat": (0.36, 0.12, 0.13), "Gravel": (0.34, 0.33, 0.31), "Rail2": (0.36, 0.30, 0.26), "HullGrey": (0.4, 0.42, 0.43)})
TOP = 0.25   # street surface above the land

def crack(k, r, x, y, L, a, z=TOP):
    p = Vector((x, y)); a = math.radians(a)
    for _ in range(int(L / 1.1)):
        a += r.uniform(-0.5, 0.5); q = p + Vector((math.cos(a), math.sin(a))) * 1.1; w = r.uniform(0.04, 0.11); k.push(T((p.x + q.x) / 2, (p.y + q.y) / 2, z + 0.006) @ Rz(math.degrees(a))); k.box("Dark", (0, 0, 0), (1.2, w, 0.014)); k.pop(); p = q

def manhole(k, x, y, z=TOP):
    k.cyl("Cast", (x, y, z - 0.1), (x, y, z + 0.03), 1.5, segs=32); k.cyl("Dark", (x, y, z - 0.1), (x, y, z + 0.018), 1.6, segs=32)
    for q in range(6): k.box("Cast", (x, y - 1.0 + q * 0.4, z + 0.04), (2 * math.sqrt(max(0.1, 1.3 ** 2 - (q * 0.4 - 1.0) ** 2)), 0.16, 0.03))

def drain(k, x, y, z=TOP, yaw=0):
    k.push(T(x, y, z) @ Rz(yaw)); k.box("Dark", (0, 0, 0.012), (2.6, 1.0, 0.02))
    for q in range(9): k.box("Cast", (-1.2 + q * 0.3, 0, 0.03), (0.1, 1.0, 0.04))
    k.pop()

def worn(k, r, x0, x1, y, w, z=TOP, gap=0.12):
    x = x0
    while x < x1:
        L = min(r.uniform(0.7, 2.6), x1 - x)
        if r.random() > gap: k.box("LineWhite", (x + L / 2, y + r.uniform(-0.015, 0.015), z + 0.012), (L - 0.04, w * r.uniform(0.86, 1), 0.02))
        x += L

def road(name, seed):
    """24 long (x), 40 wide (y): two tanks can pass each other"""
    k = Kit(name, seed); r = k.rnd; W = 40; k.box("Asphalt", (0, 0, TOP - 0.6), (24, W, 1.2)); k.col((0, 0, TOP - 0.6), (24, W, 1.2))
    for s in (-1, 1): k.box("Trim", (0, s * (W / 2 - 0.5), TOP + 0.01), (24, 1.0, 0.04)); worn(k, r, -12, 12, s * (W / 2 - 1.6), 0.4); drain(k, r.uniform(-8, 8), s * (W / 2 - 0.6))
    for x0 in (-10.5, 1.5): worn(k, r, x0, x0 + 7.5, 0, 0.45)
    for s in (-1, 1): # ruts of tracks and tyres, a little darker than the road
        for y in (6.4, 13.4): x = -12.0; [None for _ in range(0)]; k.box("AsphaltOld", (0, s * y, TOP + 0.002), (24, r.uniform(1.6, 2.2), 0.008))
    for _ in range(6): w, h = r.uniform(2, 7), r.uniform(1.6, 5); k.box("AsphaltPatch" if r.random() < 0.6 else "AsphaltOld", (r.uniform(-8, 8), r.uniform(-15, 15), TOP + 0.006), (w, h, 0.012))
    for _ in range(11): crack(k, r, r.uniform(-10, 8), r.uniform(-17, 17), r.uniform(4, 11), r.uniform(0, 360))
    manhole(k, r.uniform(-7, 7), r.choice([-9.6, 9.8])); return k

def walk():
    """pavement 24 x 8, kerb on the -y side"""
    k = Kit("TK_Walk", 72); r = k.rnd; z = TOP + 0.6
    k.box("Kerb", (0, -3.65, z - 0.65), (24, 0.7, 1.3), bevel=0.08, segs=2)
    for i in range(12):
        for j in range(3):
            if r.random() < 0.985: k.box("Paving" if (i + j) % 2 else "PavingB", (-11 + i * 2, -2.05 + j * 2.42, z - 0.45 + r.uniform(-0.035, 0.02)), (1.95, 2.37, 0.9), bevel=0.035)
    k.box("Core", (0, 0.35, z - 0.62), (24, 7.3, 1.0))
    for i in range(12): k.box("Tactile", (-11 + i * 2, 0.6, z + 0.03), (1.9, 0.62, 0.07), bevel=0.02)
    k.box("Cast", (6, 2.9, z + 0.01), (2.2, 1.2, 0.05)); k.col((0, 0, z - 0.6), (24, 8, 1.2)); return k

def corner():
    k = Kit("TK_WalkCorner", 73); z = TOP + 0.6; n = 10; R = 3.4; pts = [(4, 4), (-4, 4), (-4, -4 + R)] ; pts = [(-4, 4), (-4, -4 + R)] + [(-4 + R - R * math.cos(a), -4 + R - R * math.sin(a)) for a in [math.pi / 2 * i / n for i in range(1, n)]] + [(-4 + R, -4), (4, -4), (4, 4)]
    k.prism("Kerb", pts, 'z', z - 1.2, z - 0.03); sm = [(x + (0.7 if x < 3.9 else 0) * (1 if x < 0 else 0), y + (0.7 if y < 0 else 0)) for x, y in pts]; k.prism("Paving", sm, 'z', z - 0.5, z)
    k.box("Tactile", (-0.4, -0.4, z + 0.03), (3.4, 3.4, 0.07), bevel=0.02); k.col((0.4, 0.4, z - 0.6), (7.2, 7.2, 1.2)); return k

def cross():
    """the Hoshizora crossing, 56 x 56: people cross in every direction, tanks can turn"""
    k = Kit("TK_Cross", 74); r = k.rnd; S = 56; k.box("Asphalt", (0, 0, TOP - 0.6), (S, S, 1.2)); k.col((0, 0, TOP - 0.6), (S, S, 1.2))
    def stripe(x, y, L, w, a):
        k.push(T(x, y, 0) @ Rz(a)); worn(k, r, -L / 2, L / 2, 0, w, gap=0.1); k.pop()
    for s in (-1, 1):
        for i in range(12): stripe(-17.6 + i * 3.2, s * 23.4, 7.4, 1.6, 90); stripe(s * 23.4, -17.6 + i * 3.2, 7.4, 1.6, 0)
    for d in (45, 135):
        for i in range(-7, 8):
            if i or d == 45: q = i * 3.0; stripe(q * math.cos(math.radians(d)), q * math.sin(math.radians(d)), 6.4, 1.35, d + 90)
    for _ in range(16): crack(k, r, r.uniform(-23, 20), r.uniform(-23, 20), r.uniform(5, 15), r.uniform(0, 360))
    for _ in range(8): k.box("AsphaltPatch", (r.uniform(-20, 20), r.uniform(-20, 20), TOP + 0.004), (r.uniform(2, 7), r.uniform(2, 6), 0.012))
    manhole(k, 9.5, -4.5); manhole(k, -12, 13.5); return k

def lane():
    """back lane 24 x 28: old asphalt, concrete gutters with lids. One tank with room to turn"""
    k = Kit("TK_Lane", 75); r = k.rnd; k.box("AsphaltOld", (0, 0, TOP - 0.6), (24, 28, 1.2)); k.col((0, 0, TOP - 0.6), (24, 28, 1.2))
    for y in (-13.2, 13.2):
        for i in range(12): k.box("Trim", (-11 + i * 2, y, TOP + 0.03 + r.uniform(-0.02, 0.03)), (1.94, 1.5, 0.1), bevel=0.03)
    worn(k, r, -12, 12, -11.6, 0.34, gap=0.35); worn(k, r, -12, 12, 11.6, 0.34, gap=0.35)
    for _ in range(9): k.box("AsphaltPatch" if r.random() < 0.5 else "Asphalt", (r.uniform(-9, 9), r.uniform(-9, 9), TOP + 0.004), (r.uniform(2, 7), r.uniform(1.5, 4), 0.012))
    for _ in range(14): crack(k, r, r.uniform(-10, 8), r.uniform(-11, 11), r.uniform(4, 10), r.uniform(0, 360))
    manhole(k, r.uniform(-6, 6), r.uniform(-5, 5)); return k

def plaza():
    k = Kit("TK_Plaza", 76); r = k.rnd; z = TOP + 0.05
    k.box("Core", (0, 0, z - 0.7), (24, 24, 1.0)); k.col((0, 0, z - 0.6), (24, 24, 1.2))
    for i in range(8):
        for j in range(8):
            if r.random() > 0.02: k.box("PavingB" if (i % 4 == 0 or j % 4 == 0) else "Paving", (-10.5 + i * 3, -10.5 + j * 3, z - 0.3 + r.uniform(-0.04, 0.02)), (2.94, 2.94, 0.6), bevel=0.04)
    return k

def ground12():
    k = Kit("TK_Ground", 77); k.box("FloorTile", (0, 0, 0.35), (12, 12, 1.0)); k.col((0, 0, 0.35), (12, 12, 1.0)); return k   # top at 0.85 = pavement

def stonewall(k, W, H, seed, batter=0.12, curve=None, th=2.2, moss=0.12, z0=-0.5):
    """dry stone wall of fitted blocks (ishigaki), front -y. curve = radius: bends round a centre at y=-curve (a ring seen from inside)"""
    r = random.Random(seed); z = z0; row = 0
    while z < H:
        h = r.uniform(1.7, 2.7) * (1.15 if z < 4 else 1); h = min(h, H - z) if H - z < 3.2 else h; x = -W / 2 - (0 if row % 2 else r.uniform(0, 1.2))
        while x < W / 2:
            w = r.uniform(2.0, 4.6); a, b = max(x, -W / 2), min(x + w, W / 2)
            if b - a > 0.35:
                cx, off = (a + b) / 2, batter * (z + h / 2); m = T(cx, off + th / 2, z + h / 2) if not curve else T(math.sin(cx / curve) * (curve + off + th / 2), math.cos(cx / curve) * (curve + off + th / 2) - curve, z + h / 2) @ Rz(-math.degrees(cx / curve))
                k.push(m @ Rx(r.uniform(-2.5, 2.5)) @ Rz(r.uniform(-2, 2))); g = "Moss" if r.random() < moss else ("StoneDark" if r.random() < 0.35 else "Stone"); k.box(g, (0, r.uniform(-0.16, 0.12), 0), (b - a - 0.1, th, h - 0.1), bevel=0.24, segs=2); k.pop()
            x += w
        z += h; row += 1

def stone():
    k = Kit("TK_Stone", 81); stonewall(k, 24, 16, 5); k.push(T(0, 1.8, 8) @ Rx(-6.8)); k.col((0, 0.35, 0), (24, 3, 16.5)); k.pop(); return k

def wellwall():
    """one eighth of the well chamber: radius 44, 30 high, seen from inside"""
    k = Kit("TK_WellWall", 82); R = 44; W = R * math.pi / 4 * 1.012; stonewall(k, W, 30, 9, batter=0.05, curve=R, th=3.0, moss=0.2)
    for i in range(4): a = (i - 1.5) * math.pi / 16; k.push(T(math.sin(a) * (R + 1.9), math.cos(a) * (R + 1.9) - R, 15) @ Rz(-math.degrees(a))); k.col((0, 0.6, 0), (9.2, 3.2, 31)); k.pop()
    return k

def wellfloor():
    """paving round the well: rings of slabs, radius 45"""
    k = Kit("TK_WellFloor", 83); r = k.rnd
    for q, (r0, r1) in enumerate(((10, 15), (15, 20.5), (20.5, 26.5), (26.5, 33), (33, 39.5), (39.5, 46.5))):
        n = int(2 * math.pi * r1 / 6.4)
        for i in range(n):
            a0, a1 = 2 * math.pi * (i + 0.012 * 1) / n, 2 * math.pi * (i + 0.985) / n; dz = r.uniform(-0.12, 0.05); g = "StoneDark" if r.random() < 0.3 else ("Moss" if r.random() < 0.08 else "Stone")
            k.prism(g, [((r0 + 0.08) * math.cos(a0), (r0 + 0.08) * math.sin(a0)), ((r1 - 0.06) * math.cos(a0), (r1 - 0.06) * math.sin(a0)), ((r1 - 0.06) * math.cos((a0 + a1) / 2) * 1.006, (r1 - 0.06) * math.sin((a0 + a1) / 2) * 1.006), ((r1 - 0.06) * math.cos(a1), (r1 - 0.06) * math.sin(a1)), ((r0 + 0.08) * math.cos(a1), (r0 + 0.08) * math.sin(a1))], 'z', -1.0, dz)
    k.cyl("StoneDark", (0, 0, -1.4), (0, 0, -0.35), 46.5, segs=64); k.col((0, 0, -0.55), (93, 93, 1.0)); return k

def rope(k, pts, rad, twist=True):
    for a, b in zip(pts, pts[1:]): k.cyl("Rope", a, b, rad, segs=10)
    if twist:
        L = 0
        for a, b in zip(pts, pts[1:]):
            a, b = Vector(a), Vector(b); d = b - a; n = max(1, int(d.length / (rad * 1.7)))
            for i in range(n): c = a + d * ((i + 0.5) / n); u = d.normalized(); s = u.orthogonal().normalized(); k.cyl("Rope", c - u * rad * 0.62 + s * rad * 0.2, c + u * rad * 0.62 - s * rad * 0.2, rad * 1.13, segs=8, cap=False)

def paper(k, p, L=2.4, w=0.62, yaw=0):
    """a zigzag of white paper on a sacred rope"""
    k.push(T(*p) @ Rz(yaw)); x = 0
    for i in range(4): k.box("Ofuda", (x, 0, -0.3 - i * 0.55), (w, 0.03, 0.6)); x += 0.2 if i % 2 == 0 else -0.2
    k.pop()

def well():
    """the well under the castle. Radius 9, the lid is broken, the ropes are torn"""
    k = Kit("TK_Well", 84); r = k.rnd; R = 8.6
    for lv in range(3):
        n = 18; z = lv * 1.35
        for i in range(n):
            a = 2 * math.pi * (i + 0.5 * (lv % 2)) / n
            if lv == 2 and 2 < i < 6: continue
            k.push(T(math.cos(a) * R, math.sin(a) * R, z + 0.66) @ Rz(math.degrees(a) + r.uniform(-3, 3)) @ Ry(r.uniform(-3, 3))); k.box("Moss" if r.random() < 0.15 else ("StoneDark" if r.random() < 0.4 else "Stone"), (0, 0, 0), (2.2, 2.88, 1.3), bevel=0.22, segs=2); k.pop()
    k.cyl("StoneDark", (0, 0, -30), (0, 0, 0.1), 7.7, segs=40, cap=False); k.cyl("Water", (0, 0, 0.7), (0, 0, 0.9), 7.6, segs=48)
    for i in range(12): a = 2 * math.pi * i / 12; k.push(T(math.cos(a) * R, math.sin(a) * R, 2) @ Rz(math.degrees(a))); k.col((0, 0, 0), (2.4, 4.7, 4.1)); k.pop()
    k.col((0, 0, -0.2), (14, 14, 1.4))
    for (x, y, a, b) in ((-10.5, -7, 20, 62), (9.5, 9.5, 200, 70), (12.2, -5.5, 95, 12)): # halves of the wooden lid
        k.push(T(x, y, 1.2) @ Rz(a) @ Rx(-b * 0.3))
        for q in range(5): k.box("Timber", (-4 + q * 2, 0, 0.3), (1.9, r.uniform(6, 9.5), 0.5), bevel=0.06)
        for yy in (-2, 2): k.box("Timber", (0, yy, 0.7), (9.6, 0.8, 0.4), bevel=0.05)
        k.pop()
    P = []
    for i in range(6): # posts, rope between them, two of them torn
        a = 2 * math.pi * i / 6 + 0.26; x, y = math.cos(a) * 13.5, math.sin(a) * 13.5; k.cyl("Timber", (x, y, -0.4), (x + r.uniform(-0.3, 0.3), y + r.uniform(-0.3, 0.3), 9.6), 0.72, segs=14); k.col((x, y, 4.6), (1.4, 1.4, 9.4)); P.append(Vector((x, y, 8.0)))
        for q in range(5): k.push(T(x, y, 3 + q * 1.1) @ Rz(math.degrees(a) + 90 + r.uniform(-50, 50))); k.box("Ofuda", (0, -0.76, 0), (0.7, 0.03, 1.5)); k.box("Ink", (0, -0.785, 0.1), (0.14, 0.02, 1.0)); k.pop()
        for q in range(3): k.cyl("Rope", (x, y, 7.6 + q * 0.42), (x, y, 7.95 + q * 0.42), 0.95, segs=14)
    for i in range(6):
        a, b = P[i], P[(i + 1) % 6]; torn = i in (1, 4); pts = [tuple(a.lerp(b, s / 10) + Vector((0, 0, -2.0 * (1 - (2 * s / 10 - 1) ** 2)))) for s in range(11)]
        if torn: rope(k, pts[:3] + [tuple(Vector(pts[2]) + Vector((0, 0, -2.4))), tuple(Vector(pts[2]) + Vector((0.4, 0.2, -5.6)))], 0.42)
        else:
            rope(k, pts, 0.42); y_ = math.degrees(math.atan2(b.y - a.y, b.x - a.x))
            for s in (2, 4, 6, 8): paper(k, (pts[s][0], pts[s][1], pts[s][2] - 0.4), yaw=y_)
    return k

def tunnel():
    """service tunnel 24 long (y), 18 wide, 14 high: concrete ribs, pipes, cable trays, dead lamps, standing water in the gutters"""
    k = Kit("TK_Tunnel", 85); r = k.rnd; n = 18
    def arc(R, h0): return [(-R, 0)] + [(-R, h0)] + [(-R * math.cos(math.pi * i / n), h0 + (13.6 - h0 + (R - 9.0)) * math.sin(math.pi * i / n)) for i in range(1, n)] + [(R, h0), (R, 0)]
    a, b_ = arc(9.0, 6.4), arc(10.2, 6.4); b = bmesh.new(); A = [[b.verts.new((x, y, z)) for x, z in a] for y in (-12, -4, 4, 12)]
    for q in range(3):
        for i in range(len(a) - 1): b.faces.new((A[q][i], A[q + 1][i], A[q + 1][i + 1], A[q][i + 1]))
    bmesh.ops.recalc_face_normals(b, faces=b.faces); bmesh.ops.reverse_faces(b, faces=b.faces) if b.faces[:][len(a) // 2].normal.z > 0 else None; k.merge("Core", b)
    for y in (-11.4, -3.8, 3.8, 11.4):
        for (p, q) in zip(a, a[1:]):
            c = ((p[0] + q[0]) / 2 * 0.975, y, (p[1] + q[1]) / 2 * 0.99); L = math.hypot(q[0] - p[0], q[1] - p[1]); k.push(T(*c) @ Ry(-math.degrees(math.atan2(q[1] - p[1], q[0] - p[0])))); k.box("Trim", (0, 0, 0), (L + 0.1, 0.9, 0.5), bevel=0.05); k.pop()
    k.box("Concrete", (0, 0, -0.5), (14.6, 24, 1.0)); k.box("Core", (0, 0, -0.9), (18, 24, 0.9))
    for s in (-1, 1):
        k.box("Water", (s * 8.1, 0, -0.35), (1.5, 24, 0.1)); k.box("Trim", (s * 7.3, 0, -0.02), (0.3, 24, 0.3), bevel=0.04)
        for q in range(3): k.cyl("Pipe", (s * (8.35 - q * 0.1), -12, 7.4 + q * 1.0), (s * (8.35 - q * 0.1), 12, 7.4 + q * 1.0), 0.32 - q * 0.05, segs=12)
        for y in (-8, 0, 8): k.box("RustDeep", (s * 8.4, y, 8.3), (0.9, 0.24, 2.9)); k.col((s * 9.4, 0, 7), (1.0, 24, 14.6))
    k.box("Steel", (5.4, 0, 11.4), (1.8, 24, 0.16)); k.box("Steel", (4.55, 0, 11.6), (0.12, 24, 0.5)); k.box("Steel", (6.25, 0, 11.6), (0.12, 24, 0.5))
    for q in range(4): k.cyl("Wire", (4.9 + q * 0.32, -12, 11.6), (4.9 + q * 0.32, 12, 11.6), 0.11, segs=6)
    k.box("LampOff", (-1.4, 0, 13.0), (0.9, 5.6, 0.3), bevel=0.05); k.box("Frame", (-1.4, 0, 13.2), (1.2, 6, 0.2)); k.anchor("light", (-1.4, 0, 12.2))
    k.col((0, 0, -0.5), (20, 24, 1.0)); k.col((0, 0, 14.3), (20, 24, 1.2))
    for s in (-1, 1): k.push(T(s * 7.0, 0, 12.4) @ Ry(s * 42)); k.col((0, 0, 0.7), (6, 24, 1.0)); k.pop()
    debris(k, -6, 6, -11, 11, 16); return k

def tunnel_mouth(name, solid):
    """end wall of the tunnel, 22 x 16, front -y. solid=False: a doorway 9 x 10.5"""
    k = Kit(name, 86); k.push(T(0, 0, 0)); D = [] if solid else [(-4.5, 4.5, 0, 10.5)]
    k.wall("Core", 22, -1, 16, 1.4, D)
    for a, b, za, zb in _runs(22, -1, 16, D): k.col(((a + b) / 2, 0.7, (za + zb) / 2), (b - a, 1.4, zb - za))
    if not solid:
        for x in (-4.8, 4.8): k.box("Hazard", (x, 0.6, 5.3), (0.8, 1.9, 10.8), bevel=0.06)
        k.box("Hazard", (0, 0.6, 10.9), (10.4, 1.9, 0.9), bevel=0.06); k.box("SignBox", (0, -0.3, 13.2), (8, 0.5, 2.2), bevel=0.06); k.box("SignFace", (0, -0.58, 13.2), (7.6, 0.06, 1.8)); k.anchor("sign", (0, -0.7, 13.2), (7.6, 0.1, 1.8))
    k.pop(); return k

def bigdoor():
    """the steel door of the service tunnel, 9 x 10.5, shut. The story opens it"""
    k = Kit("TK_BigDoor", 87); k.box("Steel", (0, 0, 5.25), (9, 0.7, 10.5), bevel=0.06)
    for x in (-3, 0, 3): k.box("Steel", (x, -0.42, 5.25), (0.5, 0.3, 10.2), bevel=0.04)
    for z in (1.0, 5.2, 9.6): k.box("Steel", (0, -0.45, z), (8.8, 0.36, 0.5), bevel=0.04)
    for q in range(9): k.push(T(-4.1 + q * 1.02, -0.38, 2.6) @ Ry(35)); k.box("Hazard" if q % 2 else "Dark", (0, 0, 0), (0.5, 0.05, 1.5)); k.pop()
    k.cyl("RustDeep", (2.0, -0.9, 6.6), (2.0, -0.6, 6.6), 0.9, segs=24); k.cyl("Steel", (2.0, -0.95, 6.6), (2.0, -0.4, 6.6), 0.2, segs=12); k.col((0, 0, 5.25), (9, 1.0, 10.5)); return k

def hall():
    """underpass hall, one bay 24 x 24 x 14: floor, ceiling, lamps, one column in each corner quarter is left to the builder"""
    k = Kit("TK_Hall", 88); r = k.rnd; floor(k, 24, 24, z=0.0, g="FloorTile"); k.box("Core", (0, 0, 14.6), (24, 24, 1.2)); k.col((0, 0, 14.6), (24, 24, 1.2)); ceiling(k, 24, 24, 13.4, lights=((-6, 0, False), (6, 0, True)), missing=0.12)
    k.box("Tactile", (0, 0, 0.04), (0.7, 24, 0.07)); debris(k, -11, 11, -11, 11, 14); return k

def hallwall():
    k = Kit("TK_HallWall", 89); k.wall("InTile", 24, 0, 14, 1.0); k.col((0, 0.5, 7), (24, 1, 14)); k.box("Trim", (0, -0.08, 0.5), (24, 0.2, 1.0), bevel=0.04); k.box("Accent2", (0, -0.03, 10.4), (24, 0.08, 0.9))
    for x in (-7.5, 0, 7.5): k.box("Frame", (x, -0.14, 6.0), (5.0, 0.3, 6.6), bevel=0.06); k.box("SignFace", (x, -0.31, 6.0), (4.5, 0.04, 6.1)); k.anchor("poster", (x, -0.36, 6.0), (4.5, 0.1, 6.1))
    return k

def hallcol():
    k = Kit("TK_HallColumn", 90); column(k, 0, 0, 0, 13.4, 2.4, "InTile"); k.box("Accent2", (0, 0, 10.4), (2.46, 2.46, 0.9)); return k

def entry():
    """way down to the underpass: 20 wide, comes in from -y at street level, goes down 22 along +y (32 long). Origin = top step"""
    k = Kit("TK_Entry", 91); stairs(k, 0, 0, 14, 0.0, -11, 17.6, rails=(-1, 1)); k.box("Core", (0, 17, -11.5), (17.6, 6, 1.0)); k.box("FloorTile", (0, 17, -11.0), (17.6, 6, 0.1)); k.col((0, 17, -11.45), (17.6, 6, 1.0)); stairs(k, 0, 20, 34, -11, -22, 17.6, rails=(-1, 1))
    for i in range(3): yy = (0, 14, 20)[i]; k.cyl("Rail", (0, yy, (0, -11, -11)[i]), (0, yy + (14, 0.1, 14)[i], (-11, -11, -22)[i] + 3.4), 0.01, segs=3)
    for s in (-1, 1):
        k.push(T(s * 9.4, 17, 0)); k.box("InTile", (0, 0, -10.3), (1.2, 34, 24), ); k.col((0, 0, -9.6), (1.2, 34, 26)); k.box("Trim", (0, 0, 3.3), (1.7, 34.4, 0.5), bevel=0.08); k.box("Skin", (s * 0.65, 0, 1.5), (0.1, 34, 3.4)); k.pop()
    k.box("Core", (0, 27.5, 1.2), (20, 13.4, 1.0)); k.col((0, 27.5, 1.2), (20, 13.4, 1.0)); k.box("InTile", (0, 21.4, -2.2), (17.6, 0.8, 6.2)); k.col((0, 21.4, -2.2), (17.6, 0.8, 6.2))
    # roof over the steps
    for x in (-8.8, 8.8):
        for y in (0.6, 11, 21): k.box("Steel", (x, y, 7.4), (0.6, 0.6, 8.6), bevel=0.05)
        k.box("Steel", (x, 10.8, 11.8), (0.5, 22, 0.7))
    k.push(T(0, 10.8, 12.4) @ Rx(-3)); k.box("Siding", (0, 0, 0), (20.4, 24.4, 0.3)); k.col((0, 0, 0), (20.4, 24.4, 0.4)); k.pop()
    for y in (2, 8, 14, 20): k.box("Steel", (0, y, 11.9), (17.6, 0.4, 0.6))
    signboard(k, 0, -0.9, 11.6, 18, 2.6, legs=False); return k

def shoring():
    """wall of the dig: rusted sheet piles, steel beams across, 24 x 26, front -y"""
    k = Kit("TK_Shoring", 92); n = 12; p = []
    for i in range(n): x = -12 + i * 2; p += [(x, 0.0), (x + 0.7, 0.0), (x + 1.0, 0.8), (x + 1.7, 0.8)]
    p.append((12, 0.0)); back = [(x, y + 0.25) for x, y in reversed(p)]; b = bmesh.new(); z0, z1 = -1.0, 26.0
    f, g = [b.verts.new((x, y, z0)) for x, y in p], [b.verts.new((x, y, z1)) for x, y in p]
    for i in range(len(p) - 1): b.faces.new((f[i], f[i + 1], g[i + 1], g[i]))
    k.merge("SteelPile", b); k.prism("SteelPile", p + back, 'z', z1, z1 + 0.05)
    for z in (6.5, 14.5, 22): k.box("RustDeep", (0, -0.55, z), (24, 0.2, 1.4)); k.box("RustDeep", (0, -0.2, z), (24, 0.8, 0.14)); k.box("RustDeep", (0, -0.95, z), (24, 0.16, 1.8))
    k.col((0, 0.5, 12.5), (24, 1.4, 27)); return k

def scaffold():
    """tube scaffold with decks and a stair, 14 x 7, two decks (z 9 and 18)"""
    k = Kit("TK_Scaffold", 93); r = k.rnd; H = 22
    for x in (-7, 0, 7):
        for y in (-3.2, 3.2):
            k.cyl("Rail", (x, y, 0), (x, y, H), 0.14, segs=8); k.box("Boards", (x, y, 0.08), (1.4, 1.4, 0.16)); k.col((x, y, H / 2), (0.4, 0.4, H))
    for z in (4.4, 9, 13.4, 18, 21.4):
        for y in (-3.2, 3.2): k.cyl("Rail", (-7.5, y, z), (7.5, y, z), 0.11, segs=8)
        for x in (-7, 0, 7): k.cyl("Rail", (x, -3.7, z), (x, 3.7, z), 0.11, segs=8)
    for x0, x1, z in ((-7, 0, 0), (0, 7, 9)): k.cyl("Rail", (x0, 3.3, z), (x1, 3.3, z + 9), 0.09, segs=6)
    for z, xa, xb in ((9, -7.4, 7.4), (18, -7.4, 7.4)):
        for q in range(5):
            y = -2.7 + q * 1.35; a, b = xa, xb
            if y < -1.2: a, b = (xa, 0.2) if z == 9 else (-0.2, xb)
            k.box("Boards", ((a + b) / 2, y, z + 0.2), (b - a, 1.28, 0.2), bevel=0.02)
        k.col((0, 0.95, z + 0.15), (14.8, 4.4, 0.3)); k.col(((xa + 0.2) / 2 if z == 9 else (xb - 0.2) / 2, -2.2, z + 0.15), (7.5, 2.4, 0.3))
    k.push(T(3.6, -2.2, 0)); k.push(Rz(90)); stairs(k, 0, -3.6 + 0.2, 3.6, 0.0, 9.3, 2.2, g="Boards", rails=(-1, 1)); k.pop(); k.pop()
    k.push(T(-3.6, -2.2, 9)); k.push(Rz(-90)); stairs(k, 0, -3.4, 3.6, 0.3, 9.3, 2.2, g="Boards", rails=(-1, 1)); k.pop(); k.pop(); return k

def pump():
    k = Kit("TK_Pump", 94); k.box("Steel", (0, 0, 0.4), (7.4, 3.8, 0.5), bevel=0.06)
    for s in (-1, 1): k.box("Rubber", (0, s * 1.7, 0.2), (7.6, 0.5, 0.4), bevel=0.05)
    k.box("Hazard", (-1.6, 0, 2.2), (3.6, 3.0, 3.1), bevel=0.14, segs=2)
    for q in range(8): k.box("Dark", (-1.6 - 1.2 + q * 0.34, -1.53, 2.3), (0.16, 0.05, 1.9))
    k.cyl("Accent2", (1.2, 0, 1.9), (3.0, 0, 1.9), 1.35, segs=28); k.cyl("Accent2", (3.0, 0, 1.9), (3.5, 0, 1.9), 1.65, segs=28); k.cyl("Pipe", (2.2, 0, 2.8), (2.2, 0, 4.4), 0.6, segs=18); k.cyl("Pipe", (2.2, 0, 4.4), (2.2, 0, 4.6), 0.95, segs=18); k.cyl("Rubber", (3.4, 0, 1.9), (5.2, 0.4, 1.0), 0.62, segs=16)
    k.box("SignBox", (-1.6, -1.6, 4.4), (1.8, 0.8, 1.3), bevel=0.06); k.cyl("Accent", (-1.1, -2.05, 4.5), (-1.1, -1.95, 4.5), 0.22, segs=16); k.cyl("Dark", (-2.0, -2.05, 4.5), (-2.0, -1.95, 4.5), 0.3, segs=18); k.cyl("Pipe", (-2.8, 0.9, 3.6), (-2.8, 0.9, 5.4), 0.2, segs=10)
    k.anchor("svc", (-1.6, -2.2, 4.4), id="pump"); k.col((0, 0, 2.0), (7.4, 3.8, 4.0)); return k

def worklight():
    k = Kit("TK_WorkLight", 95)
    for a in (90, 210, 330): k.cyl("Hazard", (0, 0, 5.4), (math.cos(math.radians(a)) * 2.0, math.sin(math.radians(a)) * 2.0, 0), 0.1, segs=8)
    k.cyl("Hazard", (0, 0, 4.6), (0, 0, 8.4), 0.13, segs=10); k.box("Steel", (0, 0, 8.4), (4.2, 0.2, 0.2))
    for x in (-1.3, 1.3): k.push(T(x, -0.2, 8.9) @ Rx(-22)); k.box("CarDark", (0, 0.1, 0), (2.0, 0.6, 1.4), bevel=0.08); k.box("LampFace", (0, -0.24, 0), (1.7, 0.05, 1.1)); k.box("Steel", (0, -0.32, 0), (0.06, 0.04, 1.1)); k.pop()
    k.anchor("light", (0, -1.4, 8.6)); k.col((0, 0, 3), (1.4, 1.4, 6)); return k

def timberframe():
    """mine support for the rock tunnel, opening 14 x 13"""
    k = Kit("TK_Timber", 96); r = k.rnd
    for s in (-1, 1): k.push(T(s * 7.6, 0, 0) @ Ry(-s * 4)); k.box("Timber", (0, 0, 6.6), (1.3, 1.3, 13.4), bevel=0.12); k.col((0, 0, 6.6), (1.3, 1.3, 13.4)); k.pop()
    k.box("Timber", (0, 0, 13.6), (17.4, 1.5, 1.5), bevel=0.14); k.col((0, 0, 13.6), (17.4, 1.5, 1.5))
    for s in (-1, 1): k.push(T(s * 5.6, 0, 11.9) @ Ry(s * 45)); k.box("Timber", (0, 0, 0), (0.8, 0.9, 4.4), bevel=0.08); k.pop()
    for q in range(6): k.box("Boards", (r.uniform(-0.3, 0.3), -5 + q * 2, 14.5), (17, 1.7, 0.3), bevel=0.03)
    k.cyl("Wire", (-6.6, -6, 12.6), (-6.6, 6, 12.6), 0.1, segs=6); return k

def lift():
    """open construction lift, deck 14 x 12. The builder moves the whole model"""
    k = Kit("TK_Lift", 97); k.box("Steel", (0, 0, -0.35), (14, 12, 0.7), bevel=0.05)
    for i in range(13): k.box("RustDeep", (-6 + i, 0, 0.03), (0.12, 11.6, 0.06))
    k.col((0, 0, -0.35), (14, 12, 0.7)); railing(k, (-6.9, -5.9), (-6.9, 5.9), 0, 4.2); railing(k, (6.9, -5.9), (6.9, 5.9), 0, 4.2); railing(k, (-6.9, 5.9), (6.9, 5.9), 0, 4.2)
    for x in (-6.8, 6.8): k.box("Hazard", (x, 5.6, 7), (0.7, 0.7, 14), bevel=0.05); k.col((x, 5.6, 7), (0.7, 0.7, 14))
    k.box("Hazard", (0, 5.6, 14), (14.3, 0.8, 0.8), bevel=0.05); k.box("SignBox", (5.6, -4.6, 3.4), (1.0, 0.7, 1.8), bevel=0.06); k.box("Steel", (5.6, -4.6, 1.3), (0.3, 0.3, 2.6)); k.cyl("Accent", (5.6, -5.02, 3.8), (5.6, -4.92, 3.8), 0.26, segs=16); k.anchor("svc", (5.6, -5.1, 3.6), id="lift"); return k

def rails():
    """railway on legs, 24 long (x), deck at z 20"""
    k = Kit("TK_Viaduct", 98); H = 20.0
    k.box("Core", (0, 0, H - 1.0), (24, 22, 2.0), bevel=0.1); k.col((0, 0, H - 1.0), (24, 22, 2.0))
    for s in (-1, 1): k.box("Skin", (0, s * 10.7, H + 1.4), (24, 0.7, 3.0)); k.box("Trim", (0, s * 10.7, H + 3.0), (24, 1.1, 0.4), bevel=0.06); k.col((0, s * 10.7, H + 1.5), (24, 0.8, 3.2))
    for y in (-6.5, 6.5): k.box("Skin", (0, y, (H - 3) / 2), (3.6, 3.6, H - 3), bevel=0.25, segs=2); k.col((0, y, (H - 3) / 2), (3.6, 3.6, H - 3)); k.box("Trim", (0, y, 0.7), (4.4, 4.4, 1.4), bevel=0.12)
    k.box("Core", (0, 0, H - 3.0), (4.4, 20, 2.2), bevel=0.2); k.box("Gravel", (0, 0, H + 0.2), (24, 19, 0.5))
    for y in (-5, 5):
        for i in range(10): k.box("Trim", (-10.8 + i * 2.4, y, H + 0.55), (0.9, 6.4, 0.4), bevel=0.05)
        for s in (-1, 1): k.box("Rail2", (0, y + s * 2.1, H + 1.05), (24, 0.24, 0.6)); k.box("Rail2", (0, y + s * 2.1, H + 0.8), (24, 0.6, 0.12))
    return k

def mast():
    k = Kit("TK_Mast", 99); k.box("Steel", (0, 0, 9), (0.8, 0.8, 18), bevel=0.05); k.box("Steel", (0, 0, 15.6), (0.5, 18, 0.6))
    for y in (-5, 5): k.cyl("RustDeep", (0, y, 15.4), (0, y, 13.4), 0.14, segs=8); k.cyl("Wire", (-12, y, 13.2), (12, y, 13.2), 0.07, segs=5); k.cyl("Wire", (-12, y, 15.0), (12, y, 15.0), 0.07, segs=5)
    return k

def train():
    """one car of the Yomikawa line, 56 x 10 x 12, doors open, you can walk through"""
    k = Kit("TK_Train", 100); r = k.rnd; L, W, z0, H = 56.0, 9.6, 2.4, 9.6; k.box("Steel", (0, 0, z0 - 0.4), (L, W, 0.8), bevel=0.08); k.box("FloorTile", (0, 0, z0 + 0.04), (L - 0.6, W - 0.6, 0.1)); k.col((0, 0, z0 - 0.4), (L, W, 0.8))
    doors = [(-22, -17), (-6.5, -1.5), (9, 14), (20.5, 25.5)]
    for s, yaw in ((-1, 0), (1, 180)):
        k.push(Rz(yaw) @ T(0, -W / 2, 0)); D = [(a, b, z0, z0 + 7.6) for a, b in doors]; Wn = [(b + 0.9, a2 - 0.9, z0 + 3.2, z0 + 7.0) for (a, b), (a2, b2) in zip(doors, doors[1:])]
        k.wall("TrainWhite", L, z0, z0 + H, 0.36, D + Wn)
        for a, b, za, zb in _runs(L, z0, z0 + H, D): k.col(((a + b) / 2, 0.2, (za + zb) / 2), (b - a, 0.4, zb - za))
        for a, b, za, zb in _runs(L, z0 + 1.4, z0 + 2.5, D): k.box("TrainBand", ((a + b) / 2, -0.03, z0 + 1.95), (b - a, 0.06, 1.1))
        for a, b, za, zb in _runs(L, z0 + 7.7, z0 + 8.2, []): k.box("TrainBand", ((a + b) / 2, -0.03, z0 + 7.95), (b - a, 0.06, 0.4))
        for w in Wn: k.box("CarGlass", ((w[0] + w[1]) / 2, 0.18, (w[2] + w[3]) / 2), (w[1] - w[0], 0.08, w[3] - w[2])); k.box("Frame", ((w[0] + w[1]) / 2, 0.1, w[2]), (w[1] - w[0] + 0.3, 0.34, 0.2)); k.box("Seat", ((w[0] + w[1]) / 2, 1.3, z0 + 1.6), (w[1] - w[0] + 1, 1.6, 0.6), bevel=0.14, segs=2); k.box("Seat", ((w[0] + w[1]) / 2, 0.6, z0 + 2.9), (w[1] - w[0] + 1, 0.4, 2.0), bevel=0.12, segs=2); k.col(((w[0] + w[1]) / 2, 1.2, z0 + 1.2), (w[1] - w[0] + 1, 1.8, 2.2))
        for a, b in doors:
            for x in (a + 0.7, b - 0.7): k.box("TrainWhite", (x, 0.5, z0 + 3.8), (1.4, 0.16, 7.5)); k.box("CarGlass", (x, 0.42, z0 + 5.2), (0.9, 0.05, 2.8))
        k.cyl("Rail", (-L / 2 + 2, 2.2, z0 + 7.4), (L / 2 - 2, 2.2, z0 + 7.4), 0.08, segs=6)
        for i in range(22): x = -L / 2 + 3 + i * 2.4; k.cyl("Rail", (x, 2.2, z0 + 7.4), (x + r.uniform(-0.3, 0.3), 2.2 + r.uniform(-0.3, 0.3), z0 + 6.2), 0.03, segs=5); k.cyl("Trim", (x, 2.18, z0 + 5.9), (x, 2.26, z0 + 5.9), 0.36, segs=12)
        k.pop()
    pr = [(-W / 2, z0 + H), (-W / 2 + 0.7, z0 + H + 0.9), (-W / 4, z0 + H + 1.5), (0, z0 + H + 1.65), (W / 4, z0 + H + 1.5), (W / 2 - 0.7, z0 + H + 0.9), (W / 2, z0 + H)]; k.prism("Steel", pr, 'x', -L / 2, L / 2); k.col((0, 0, z0 + H + 0.8), (L, W, 1.6))
    for s in (-1, 1):
        x = s * (L / 2 - 0.2); k.box("TrainWhite", (x, -3.4, z0 + H / 2), (0.4, 2.8, H)); k.box("TrainWhite", (x, 3.4, z0 + H / 2), (0.4, 2.8, H)); k.box("TrainWhite", (x, 0, z0 + H - 0.9), (0.4, 4.2, 1.8)); k.col((x, -3.4, z0 + H / 2), (0.4, 2.8, H)); k.col((x, 3.4, z0 + H / 2), (0.4, 2.8, H))
        for y in (-3.3, 3.3): k.box("CarGlass", (x + s * 0.1, y, z0 + 5.4), (0.3, 1.9, 3.0))
        for q in (-1, 1): # wheels
            for y in (-2.1, 2.1): k.cyl("Rail2", (s * 18 + q * 3.4, y - 0.25, 1.35), (s * 18 + q * 3.4, y + 0.25, 1.35), 1.35, segs=24)
        k.box("CarDark", (s * 18, 0, 1.5), (10, 5.4, 1.2), bevel=0.1)
    for x in (-8, 8): k.box("AC", (x, 0, z0 + H + 2.0), (9, 5, 1.3), bevel=0.2)
    k.box("CarDark", (0, 0, 1.2), (18, 6.4, 1.8), bevel=0.12); debris(k, -25, 25, -2, 2, 12); return k

def quay():
    """harbour wall 24 long, water side -y, 12 deep, top = land"""
    k = Kit("TK_Quay", 101); r = k.rnd; k.box("Concrete", (0, 5.5, TOP - 9), (24, 13, 18), bevel=0.12); k.box("Trim", (0, -0.7, TOP + 0.1), (24, 1.6, 0.5), bevel=0.1); k.col((0, 5.5, TOP - 9), (24, 13, 18))
    for x in (-8, 8): k.cyl("Cast", (x, 1.6, TOP), (x, 1.6, TOP + 1.7), 0.6, segs=18); k.cyl("Cast", (x, 1.6, TOP + 1.5), (x, 1.6, TOP + 2.1), 0.95, segs=18, r2=0.8); k.col((x, 1.6, 1), (1.6, 1.6, 2.4))
    for x in (-10, -4, 2, 8): # tyres on chains
        for i in range(16): a = 2 * math.pi * i / 16; b = a + 2 * math.pi / 16; k.cyl("Rubber", (x + math.cos(a) * 1.3, -1.5, -3 + math.sin(a) * 1.3), (x + math.cos(b) * 1.3, -1.5, -3 + math.sin(b) * 1.3), 0.52, segs=10)
        k.cyl("RustDeep", (x, -1.4, -1.8), (x, -1.4, TOP), 0.09, segs=6)
    k.box("Hazard", (0, 0.45, TOP + 0.02), (24, 0.6, 0.04)); return k

def hedgehog():
    k = Kit("TK_Hedgehog", 102)
    for m in (Rx(45) @ Rz(0), Rx(45) @ Ry(90), Ry(45) @ Rx(90)):
        k.push(T(0, 0, 2.7) @ Rz(20) @ m); k.box("SteelPile", (0, 0, 0), (0.18, 0.95, 7.6)); k.box("SteelPile", (0, 0.45, 0), (0.95, 0.16, 7.6)); k.box("SteelPile", (0, -0.45, 0), (0.95, 0.16, 7.6)); k.pop()
    k.box("SteelPile", (0, 0, 2.7), (1.3, 1.3, 1.3), bevel=0.1); k.col((0, 0, 2.2), (3.4, 3.4, 4.4)); return k

def wire():
    k = Kit("TK_Wire", 103); r = k.rnd; R = 1.7; N = 26 * 14; p = None
    for i in range(N + 1):
        a = i / 26 * 2 * math.pi; q = Vector((-7 + 14 * i / N, math.cos(a) * R * r.uniform(0.96, 1.04), R + 0.05 + math.sin(a) * R)); 
        if p is not None: k.cyl("Steel", p, q, 0.035, segs=4, cap=False)
        if i % 4 == 0: k.box("Steel", tuple(q), (0.22, 0.05, 0.05)); k.box("Steel", tuple(q), (0.05, 0.05, 0.22))
        p = q
    k.col((0, 0, 1.6), (14, 2.6, 3.2)); return k

def curb_planter():
    k = Kit("TK_Planter", 104); r = k.rnd; k.box("Kerb", (0, 0, 0.9), (9, 3.4, 1.8), bevel=0.14, segs=2); k.box("Mud", (0, 0, 1.85), (8.2, 2.6, 0.1)); k.col((0, 0, 0.95), (9, 3.4, 1.9))
    for _ in range(70): x, y = r.uniform(-3.9, 3.9), r.uniform(-1.1, 1.1); k.push(T(x, y, 1.9) @ Rz(r.uniform(0, 360)) @ Rx(r.uniform(-24, 24))); k.prism("Leafs", [(-0.16, 0), (0.16, 0), (0.03, r.uniform(0.8, 2.0))], 'y', 0, 0.02); k.pop()
    return k
WK["COLORS"]["Leafs"] = (0.17, 0.22, 0.10)

# ------------------------------------------------------------------ furniture
def F(name, seed, fn):
    def b(): k = Kit(name, seed); fn(k); return k
    PIECES[name] = b
def hospbed(k):
    k.box("Steel", (0, 0, 1.7), (3.6, 7.6, 0.24), bevel=0.05); k.box("Mattress", (0, 0, 2.15), (3.4, 7.3, 0.7), bevel=0.2, segs=3); k.box("Sheet", (0.1, -1.2, 2.45), (3.7, 4.6, 0.3), bevel=0.14, segs=2); k.box("Mattress", (0, 2.9, 2.7), (2.4, 1.3, 0.5), bevel=0.2, segs=3)
    for y in (-3.8, 3.8): k.box("Body", (0, y, 2.4), (3.6, 0.2, 2.6), bevel=0.08)
    for x in (-1.6, 1.6):
        for y in (-3.4, 3.4): k.cyl("Rail", (x, y, 0.3), (x, y, 1.7), 0.09, segs=8); k.cyl("Rubber", (x - 0.1, y, 0.28), (x + 0.1, y, 0.28), 0.28, segs=12)
        for z in (2.9, 3.4): k.cyl("Rail", (x * 1.12, -1.6, z), (x * 1.12, 2.4, z), 0.06, segs=6)
        for y in (-1.6, 0.4, 2.4): k.cyl("Rail", (x * 1.12, y, 1.7), (x * 1.12, y, 3.4), 0.06, segs=6)
    k.cyl("Rail", (2.4, 3.2, 0.1), (2.4, 3.2, 7.0), 0.07, segs=8); k.cyl("Rail", (2.0, 3.2, 6.9), (2.8, 3.2, 6.9), 0.05, segs=6); k.box("Sheet", (2.7, 3.2, 6.2), (0.6, 0.16, 1.1), bevel=0.06); k.col((0, 0, 1.5), (3.8, 7.8, 3.0))
def screen(k):
    for x in (-3.4, 0, 3.4): k.cyl("Rail", (x, 0, 0.2), (x, 0, 7), 0.08, segs=8); k.box("Rail", (x, 0, 0.15), (0.2, 2, 0.12))
    for x in (-1.7, 1.7):
        for q in range(7): k.box("HospGreen", (x - 1.35 + q * 0.45, 0.09 * (1 if q % 2 else -1), 3.9), (0.46, 0.06, 5.7), bevel=0.02)
        k.cyl("Rail", (x - 1.7, 0, 6.9), (x + 1.7, 0, 6.9), 0.06, segs=6)
    k.col((0, 0, 3.6), (7, 0.4, 7))
def cabinet_(k):
    k.box("Body", (0, 0.1, 3.6), (4.4, 1.8, 7.2), bevel=0.06); k.box("Dark", (0, -0.82, 5.3), (4.0, 0.06, 3.0))
    for z in (4.4, 5.3, 6.2): k.box("ShelfSteel", (0, -0.6, z), (3.9, 0.6, 0.08)); goods_row(k, -1.8, 1.8, -0.55, z + 0.04, 0.4, 0.7, 0.7)
    for x in (-1.05, 1.05): k.box("Frame", (x, -0.9, 5.3), (2.0, 0.08, 3.1)); k.box("Glass", (x, -0.95, 5.3), (1.7, 0.04, 2.8)); k.box("Body", (x, -0.86, 1.9), (2.0, 0.1, 3.2), bevel=0.04)
    k.col((0, 0.1, 3.6), (4.4, 1.9, 7.2))
def sofa(k):
    k.box("Cushion", (0, 0, 1.2), (8, 3, 1.2), bevel=0.25, segs=3); k.box("Cushion", (0, 1.2, 2.6), (8, 0.9, 2.6), bevel=0.25, segs=3)
    for x in (-3.9, 3.9): k.box("Cushion", (x, 0, 1.9), (0.8, 3, 2.0), bevel=0.2, segs=3)
    k.col((0, 0, 1.4), (8.6, 3.2, 2.8))
F("TF_HospBed", 201, hospbed); F("TF_Screen", 202, screen); F("TF_Cabinet", 203, cabinet_); F("TF_Sofa", 204, sofa)
F("TF_Shelf", 205, lambda k: gondola(k, 0, 0, 11)); F("TF_ShelfDown", 206, lambda k: gondola(k, 0, 0, 11, fallen=True)); F("TF_Fridge", 207, lambda k: fridges(k, 0, 0, 11, doors=3)); F("TF_Counter", 208, lambda k: counter(k, 0, 0, 10))
F("TF_Table", 209, lambda k: table_set(k, 0, 0)); F("TF_TableDown", 210, lambda k: table_set(k, 0, 0, tipped=True)); F("TF_Desk", 211, lambda k: desk(k, 0, 0)); F("TF_Lockers", 212, lambda k: locker_row(k, 0, 0, 5)); F("TF_Bed", 213, lambda k: bed(k, 0, 0))
F("TF_Rack", 214, lambda k: rack(k, 0, 0, 1, h=11.0, levels=3)); F("TF_Pallet", 215, lambda k: pallet(k, 0, 0, load=2)); F("TF_Mess", 216, lambda k: debris(k, -5.5, 5.5, -5.5, 5.5, 26, big=2))
PIECES.update(TK_RoadA=lambda: road("TK_RoadA", 71), TK_RoadB=lambda: road("TK_RoadB", 171), TK_Walk=walk, TK_WalkCorner=corner, TK_Cross=cross, TK_Lane=lane, TK_Plaza=plaza, TK_Ground=ground12, TK_Stone=stone, TK_WellWall=wellwall, TK_WellFloor=wellfloor, TK_Well=well,
    TK_Tunnel=tunnel, TK_TunnelDoor=lambda: tunnel_mouth("TK_TunnelDoor", False), TK_BigDoor=bigdoor, TK_Hall=hall, TK_HallWall=hallwall, TK_HallColumn=hallcol, TK_Entry=entry, TK_Shoring=shoring, TK_Scaffold=scaffold, TK_Pump=pump, TK_WorkLight=worklight, TK_Timber=timberframe,
    TK_Lift=lift, TK_Viaduct=rails, TK_Mast=mast, TK_Train=train, TK_Quay=quay, TK_Hedgehog=hedgehog, TK_Wire=wire, TK_Planter=curb_planter)
