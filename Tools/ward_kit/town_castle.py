# town_castle.py - Yomikawa castle, the new one (Dec 25 2026). Alex: "Castle looks tame". exec'd after town_part2.py
#   TC_Keep  five storeys on nothing (origin = foot of the keep), shell hole in the east side, top floor half burnt out
#   TC_Base  stone base 34 high under it, black water running down, the torn rope;  TC_Turret, TC_Wall, TC_Gate
WK["COLORS"].update({"CPlaster": (0.60, 0.58, 0.53), "CBoard": (0.075, 0.066, 0.06), "CBeam": (0.10, 0.075, 0.058), "CTile": (0.15, 0.155, 0.165), "CTileB": (0.105, 0.108, 0.115), "Char": (0.022, 0.02, 0.019), "Ichor": (0.008, 0.008, 0.01), "Bronze": (0.20, 0.27, 0.22), "Rope": (0.62, 0.54, 0.36)})

def roof_pt(hx0, hy0, z0, hx1, hy1, z1, lift, s, u, tt):
    hx, hy = lerp(hx0, hx1, tt), lerp(hy0, hy1, tt); z = z0 + (z1 - z0) * (tt ** 1.4) + lift * abs(u) ** 4 * (1 - tt) ** 2
    return [(u * hx, -hy, z), (hx, u * hy, z), (-u * hx, hy, z), (-hx, -u * hy, z)][s]

def croof(k, hx0, hy0, z0, hx1, hy1, z1, lift=3.0, th=0.9, ribs=1.55, top=False):
    """curved tiled roof between two storeys: deck, underside, rafters, round tile rows, hips"""
    a = (hx0, hy0, z0, hx1, hy1, z1, lift); m, n = 7, 26
    for dz, g, flip in ((0, "CTile", False), (-th, "CBeam", True)):
        b = bmesh.new()
        for s in range(4):
            G = [[b.verts.new(Vector(roof_pt(*a, s, -1 + 2 * i / n, j / m)) + Vector((0, 0, dz * (1 - 0.3 * j / m)))) for j in range(m + 1)] for i in range(n + 1)]
            for i in range(n):
                for j in range(m): q = (G[i][j], G[i + 1][j], G[i + 1][j + 1], G[i][j + 1]); b.faces.new(q[::-1] if flip else q)
        k.merge(g, b)
    for s in range(4):
        h0, h1 = (hx0, hx1) if s % 2 == 0 else (hy0, hy1); N = int(h0 * 2 / ribs)
        for i in range(1, N):
            c = -h0 + 2 * h0 * i / N; tend = 1.0 if abs(c) <= h1 else (h0 - abs(c)) / max(1e-6, h0 - h1); P = []
            if tend < 0.04: continue
            for j in range(6): tt = tend * j / 5; h = lerp(h0, h1, tt); P.append(Vector(roof_pt(*a, s, max(-1, min(1, c / h)), tt)) + Vector((0, 0, 0.12)))
            for p, q in zip(P, P[1:]): k.cyl("CTileB", p, q, 0.3, segs=6, cap=False)
            d = [Vector((0, -1, 0)), Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((-1, 0, 0))][s]; k.cyl("CTile", P[0] - d * 0.1, P[0] + d * 0.35, 0.44, segs=10)
        for i in range(int(h0 * 2 / 2.4)): # rafters under the eaves
            c = -h0 + 1.6 + i * 2.4; tt = min(0.42, (h0 - abs(c)) / max(1e-6, h0 - h1) if h0 > h1 else 0.42)
            if tt < 0.05: continue
            p, q = [Vector(roof_pt(*a, s, max(-1, min(1, c / lerp(h0, h1, x))), x)) + Vector((0, 0, -th - 0.35)) for x in (0.02, tt)]; k.cyl("CBeam", p, q, 0.32, segs=4)
        # eave board
        P = [Vector(roof_pt(*a, s, -1 + 2 * i / 24, 0)) + Vector((0, 0, -0.55)) for i in range(25)]
        for p, q in zip(P, P[1:]): k.cyl("CBeam", p, q, 0.5, segs=4)
    for s in range(4): # hips with an end piece
        P = [Vector(roof_pt(*a, s, 1, j / 8)) + Vector((0, 0, 0.45)) for j in range(9)]
        for p, q in zip(P, P[1:]): k.cyl("CTileB", p, q, 0.85, segs=8); k.cyl("CTile", p + Vector((0, 0, 0.75)), q + Vector((0, 0, 0.75)), 0.5, segs=8)
        d = (P[0] - P[1]).normalized(); k.sphere("CTileB", tuple(P[0] + d * 0.5 + Vector((0, 0, 0.5))), 1.15, sub=2, sz=1.35); k.cyl("CTileB", P[0] + d * 0.8 + Vector((0, 0, 1.6)), P[0] + d * 2.0 + Vector((0, 0, 3.0)), 0.34, segs=6, r2=0.06)

def cwall(k, r, hx, hy, z0, z1, split=0.52, wins=True, bay=6.0):
    """one storey: dark boards below, plaster with barred windows above, beams"""
    zs = lerp(z0, z1, split)
    for s in range(4):
        L = 2 * (hx if s % 2 == 0 else hy); k.push([T(0, -hy, 0), T(hx, 0, 0) @ Rz(90), T(0, hy, 0) @ Rz(180), T(-hx, 0, 0) @ Rz(-90)][s])
        z = z0
        while z < zs - 0.1: # weather boards
            x = -L / 2
            while x < L / 2 - 0.05:
                w = min(r.uniform(4, 8), L / 2 - x); k.push(T(x + w / 2, 0.1, z + 0.72) @ Rx(-7)); k.box("CBoard", (0, 0, 0), (w - 0.06, 0.26, 1.5)); k.pop(); x += w
            z += 1.24
        n = max(2, int(round(L / bay)))
        for i in range(n + 1): k.box("CBeam", (-L / 2 + L * i / n, -0.16, (z0 + zs) / 2), (0.46, 0.42, zs - z0))
        nx, nz = int(L / 2.4), max(2, int((z1 - zs) / 2.0)); W = {}
        if wins:
            for i in range(n):
                if (i % 2 == 0) == (n % 2 == 1) or n < 4: W[i] = (-L / 2 + L * (i + 0.5) / n - bay * 0.32, -L / 2 + L * (i + 0.5) / n + bay * 0.32)
        w0, w1 = zs + (z1 - zs) * 0.16, zs + (z1 - zs) * 0.76
        for i in range(nx):
            for j in range(nz):
                cx, cz = -L / 2 + L * (i + 0.5) / nx, zs + (z1 - zs) * (j + 0.5) / nz; k.box("CPlaster", (cx, 0.3, cz), (L / nx + 0.01, 0.6, (z1 - zs) / nz + 0.01))
        for a, b in W.values():
            k.box("Char", ((a + b) / 2, -0.02, (w0 + w1) / 2), (b - a, 0.1, w1 - w0)); m = int((b - a) / 0.62)
            for q in range(m + 1): k.box("CBeam", (a + (b - a) * q / m, -0.2, (w0 + w1) / 2), (0.26, 0.3, w1 - w0))
            for zz in (w0 - 0.15, w1 + 0.15): k.box("CBeam", ((a + b) / 2, -0.26, zz), (b - a + 1.0, 0.56, 0.42), bevel=0.04)
        for zz in (z0 + 0.3, zs, z1 - 0.4): k.box("CBeam", (0, -0.2, zz), (L + 0.6, 0.7, 0.7), bevel=0.06)
        k.pop()
    for sx in (-1, 1):
        for sy in (-1, 1): k.box("CBeam", (sx * hx, sy * hy, (z0 + z1) / 2), (1.3, 1.3, z1 - z0), bevel=0.08)

def gable(k, W, H, D, face=True):
    """dormer: ridge along y, front at y=0 (outward -y), W wide, H high, D deep"""
    def slope(s, g, off):
        b = bmesh.new(); n = 8
        def P(i, y): f = i / n; return Vector((s * W / 2 * (1 - f), y, H * (f ** 1.25) + off + 0.8 * (1 - f) ** 3))
        A, B_ = [b.verts.new(P(i, 0)) for i in range(n + 1)], [b.verts.new(P(i, D)) for i in range(n + 1)]
        for i in range(n): q = (A[i], B_[i], B_[i + 1], A[i + 1]); b.faces.new(q if s < 0 else q[::-1])
        k.merge(g, b)
        if off == 0:
            for j in range(int(D / 1.5)):
                y = 0.7 + j * 1.5; q = [P(i, y) + Vector((0, 0, 0.12)) for i in range(0, n + 1, 2)]
                for a, c in zip(q, q[1:]): k.cyl("CTileB", a, c, 0.3, segs=6, cap=False)
            q = [P(i, -0.1) for i in range(n + 1)]
            for a, c in zip(q, q[1:]): k.cyl("CBeam", a + Vector((0, 0, -0.5)), c + Vector((0, 0, -0.5)), 0.75, segs=4); k.cyl("CTileB", a + Vector((0, 0.2, 0.3)), c + Vector((0, 0.2, 0.3)), 0.5, segs=8)
    for s in (-1, 1): slope(s, "CTile", 0); slope(s, "CBeam", -0.7)
    k.prism("CPlaster", [(-W * 0.40, 0), (W * 0.40, 0), (0, H * 0.86)], 'y', 1.6, 2.2); k.cyl("CBeam", (0, 1.3, H * 0.62), (0, 1.8, H * 0.62), H * 0.12, segs=8)
    for q in range(-4, 5): x = q * W * 0.07; h = H * 0.86 * (1 - abs(x) / (W * 0.4)); k.box("CBeam", (x, 1.5, h / 2), (0.22, 0.3, h))
    k.cyl("CTileB", (0, -0.3, H + 0.3), (0, D, H + 0.3), 0.85, segs=10); k.cyl("CTile", (0, -0.2, H + 1.1), (0, D, H + 1.1), 0.5, segs=8); k.sphere("CTileB", (0, -0.4, H + 1.0), 1.2, sub=2, sz=1.4)

def shachi(k, x, y, z, s=1.0, face=1):
    """the fish on the ridge, tail up"""
    k.push(T(x, y, z) @ Rz(0 if face > 0 else 180) @ Matrix.Scale(s, 4)); P = []
    for i in range(13):
        f = i / 12; a = math.radians(-20 + 125 * f); P.append((Vector((2.6 - 3.4 * math.sin(a) * 0.9 - f * 0.6, 0, 1.2 + 6.4 * f ** 1.1)), 1.7 * (1 - f) ** 0.6 + 0.3))
    for (p, r0), (q, r1) in zip(P, P[1:]): k.cyl("Bronze", p, q, r0, segs=10, r2=r1)
    k.sphere("Bronze", tuple(P[0][0] + Vector((0.4, 0, -0.1))), 1.45, sub=2)
    for i in range(2, 11): p, r0 = P[i]; k.prism("Bronze", [(p.x - r0, p.z - 0.4), (p.x - r0 - 0.9, p.z + 0.5), (p.x - r0, p.z + 0.5)], 'y', -0.08, 0.08)
    e = P[-1][0]
    for a in (-46, -16, 16, 46): k.push(T(*e) @ Ry(a)); k.prism("Bronze", [(-0.35, 0), (0.35, 0), (0.8, 2.8), (0, 2.2), (-0.8, 2.8)], 'y', -0.1, 0.1); k.pop()
    for s_ in (-1, 1): k.push(T(1.6, s_ * 1.0, 1.6) @ Rz(s_ * 40)); k.prism("Bronze", [(0, 0), (-1.6, 1.5), (-0.2, 1.3)], 'y', -0.08, 0.08); k.pop()
    k.pop()

def blast(k, c, rad, seed, skip=("Ichor", "Bronze", "Rope", "Ofuda")):
    """take out everything inside a ragged ellipsoid: small pieces whole, big sheets face by face"""
    r = random.Random(seed); nz = [Vector((r.uniform(-1, 1), r.uniform(-1, 1), r.uniform(-1, 1))).normalized() for _ in range(26)]; am = [r.uniform(-0.2, 0.2) for _ in nz]
    def inside(p):
        d = Vector(((p.x - c[0]) / rad[0], (p.y - c[1]) / rad[1], (p.z - c[2]) / rad[2])); L = d.length
        if L > 1.5: return False
        if L < 0.3: return True
        u = d / L; return L < 1 + sum(a * max(0, u.dot(n)) ** 6 for a, n in zip(am, nz)) * 1.6
    for g, b in k.groups.items():
        if g in skip: continue
        seen, kill = set(), []
        for f in b.faces:
            if f in seen: continue
            isl, st = [], [f]; seen.add(f)
            while st:
                x = st.pop(); isl.append(x)
                for e in x.edges:
                    for o in e.link_faces:
                        if o not in seen: seen.add(o); st.append(o)
            if len(isl) > 160: kill += [x for x in isl if inside(x.calc_center_median())]
            else:
                m = Vector((0, 0, 0)); [m.__iadd__(x.calc_center_median()) for x in isl]
                if inside(m / len(isl)): kill += isl
        bmesh.ops.delete(b, geom=kill, context='FACES')

TIERS = [(42, 34, 0, 17, 9, 8.0), (35, 27.5, 24, 15, 8, 7.0), (28, 21.5, 44.5, 14, 7.5, 6.6), (21.5, 16, 64, 13, 7, 6.0), (15, 11, 81.5, 12, 7, 0)]  # half x, half y, foot, wall height, overhang, rise of the skirt
def keep():
    k = Kit("TC_Keep", 301); r = k.rnd
    for i, (hx, hy, z0, h, ov, rise) in enumerate(TIERS):
        cwall(k, r, hx, hy, z0, z0 + h, split=0.56 if i < 4 else 0.2, bay=6.2 if i < 4 else 5.0); k.box("Char", (0, 0, z0 + h / 2), (2 * hx - 5, 2 * hy - 5, h)); k.col((0, 0, z0 + h / 2), (2 * hx, 2 * hy, h))
        if i < 4: n = TIERS[i + 1]; croof(k, hx + ov, hy + ov, z0 + h - 2.2, n[0] + 0.4, n[1] + 0.4, n[2] + 0.6, lift=3.6 - i * 0.3)
    # gables: front and back on the second and fourth roof, sides on the first and third
    for z, y, W, H in ((38, 32.5, 26, 14), (75.4, 19.5, 17, 10)):
        for s in (0, 180): k.push(Rz(s) @ T(0, -y, z)); gable(k, W, H, y - 8); k.pop()
    for z, x, W, H in ((16, 47, 30, 16), (57.4, 32, 19, 11)):
        for s in (90, -90): k.push(Rz(s) @ T(0, -x, z)); gable(k, W, H, x - 14); k.pop()
    for s in (-1, 1): # two small ones at the front of the first roof
        k.push(T(s * 21, -40.5, 16)); gable(k, 17, 10, 12); k.pop()
    # top storey: gallery with a rail, hip and gable roof along x
    hx, hy, z0, h, ov, _ = TIERS[4]; k.box("CBeam", (0, 0, z0 + 0.9), (2 * hx + 7, 2 * hy + 7, 0.7))
    for s, L, o in ((0, 2 * hx + 6.6, hy + 3.2), (90, 2 * hy + 6.6, hx + 3.2), (180, 2 * hx + 6.6, hy + 3.2), (-90, 2 * hy + 6.6, hx + 3.2)):
        k.push(Rz(s) @ T(0, -o, z0 + 1.2)); n = int(L / 3)
        for i in range(n + 1): k.box("Accent", (-L / 2 + L * i / n, 0, 1.7), (0.36, 0.36, 3.4), bevel=0.04)
        for zz in (3.4, 2.1): k.box("Accent", (0, 0, zz), (L + 1.2, 0.3, 0.34), bevel=0.04)
        k.pop()
    zt = z0 + h; croof(k, hx + ov, hy + ov, zt - 1.6, hx * 0.86, hy * 0.42, zt + 7.4, lift=4.2)
    for s in (90, -90): k.push(Rz(s) @ T(0, -hx - 1.0, zt + 5.4)); gable(k, 2 * hy * 0.92, 9.0, hx + 1.0); k.pop()
    k.box("CTileB", (0, 0, zt + 15.4), (2 * hx + 3, 1.7, 2.4), bevel=0.2); k.box("CTile", (0, 0, zt + 16.8), (2 * hx + 4, 2.2, 0.6), bevel=0.15)
    # the shell: through the east side of storeys two and three; the fire: north west half of the top
    blast(k, (31, -13, 45), (15, 14, 15), 5); blast(k, (-12, 5, 97), (17, 13, 15), 9); blast(k, (-34, -34, 19), (10, 9, 7), 13)
    for c, q, n_, L in (((27, -13, 45), 15, 34, (5, 15)), ((-9, 3, 92), 14, 30, (5, 13)), ((-32, -31, 17), 9, 14, (4, 9))): # what still hangs there
        for _ in range(n_):
            p = Vector(c) + Vector((r.uniform(-1, 1) * q, r.uniform(-1, 1) * q * 0.8, r.uniform(-0.9, 0.7) * q)); d = Vector((r.uniform(-1, 1), r.uniform(-1, 1), r.uniform(-0.9, 0.6))).normalized() * r.uniform(*L); k.cyl("Char", p - d / 2, p + d / 2, r.uniform(0.28, 0.6), segs=4)
    for i in range(9): # rafters of the burnt roof, against the sky
        x = -14 + i * 2.6; k.cyl("Char", (x, 13 - i * 0.2, zt - 1), (x + r.uniform(-0.6, 0.6), r.uniform(0.5, 3), zt + r.uniform(8, 15)), 0.42, segs=4)
    for s in (-1, 1): shachi(k, s * (hx - 0.4), 0, zt + 16.6, 1.0, s)
    # black water from the windows
    for _ in range(20):
        s = r.randrange(4); t_ = r.randrange(0, 4); hx, hy, z0, h, ov, rise = TIERS[t_]; L = hx if s % 2 == 0 else hy; k.push([T(0, -hy, 0), T(hx, 0, 0) @ Rz(90), T(0, hy, 0) @ Rz(180), T(-hx, 0, 0) @ Rz(-90)][s]); x = r.uniform(-L * 0.85, L * 0.85); z = z0 + h * r.uniform(0.6, 0.8); w = r.uniform(0.5, 1.7)
        while z > z0 + 0.4: st = r.uniform(1.2, 2.6); k.box("Ichor", (x, -0.36, z - st / 2), (w, 0.16, st + 0.1), bevel=0.05); z -= st; x += r.uniform(-0.18, 0.18); w = max(0.25, w * r.uniform(0.8, 1.1))
        k.pop()
    return k

def cbase(name, hx, hy, H, seed, batter=0.30, flows=26, ropes=True):
    k = Kit(name, seed); r = k.rnd
    def off(z): return (H - z) * batter * (0.55 + 0.45 * (1 - z / H))
    for s in range(4):
        L = hx if s % 2 == 0 else hy; o = hy if s % 2 == 0 else hx; k.push(Rz(90 * s)); z, row = -2.0, 0
        while z < H - 0.2:
            h = min(r.uniform(2.9, 4.4), H - z) if H - z > 4.6 else H - z; zc = z + h / 2; w2 = L + off(max(0, zc)); x = -w2 - (r.uniform(0, 3) if row % 2 else 0); dy = -(o + off(max(0, zc))); tilt = math.degrees(math.atan(batter * (0.55 + 0.9 * (1 - max(0, zc) / H))))
            while x < w2:
                w = r.uniform(3.6, 8.6); a, b = max(x, -w2), min(x + w, w2)
                if b - a > 0.6:
                    edge = a <= -w2 + 0.01 or b >= w2 - 0.01; k.push(T((a + b) / 2, dy + 1.5 + r.uniform(-0.2, 0.2), zc) @ Rx(-tilt) @ Rz(r.uniform(-1.6, 1.6))); k.box("Stone" if edge and r.random() < 0.7 else ("Moss" if r.random() < 0.08 else ("StoneDark" if r.random() < 0.5 else "Stone")), (0, 0, 0), (b - a - 0.14, 3.4, h - 0.12), bevel=0.34); k.pop()
                x += w
            z += h; row += 1
        for q in range(flows // 4): # black water down the stones
            x = r.uniform(-L * 0.9, L * 0.9); z = H + 0.2; w = r.uniform(0.8, 4.4)
            while z > -1.5: st = r.uniform(1.4, 2.6); k.push(T(x, -(o + off(max(0, z - st / 2))) - 0.42, z - st / 2) @ Rx(-math.degrees(math.atan(batter * (0.55 + 0.9 * (1 - max(0, z) / H)))))); k.box("Ichor", (0, 0, 0), (w, 0.4, st * 1.08), bevel=0.16, segs=2); k.pop(); z -= st; x += r.uniform(-0.4, 0.4); w = max(0.5, min(6, w * r.uniform(0.84, 1.2)))
        k.pop()
    k.box("StoneDark", (0, 0, H - 0.6), (2 * hx - 0.6, 2 * hy - 0.6, 1.2))
    for q in range(4): z = H * (q + 0.5) / 4; o = off(z); k.col((0, 0, z), (2 * (hx + o), 2 * (hy + o), H / 4 + 0.05))
    if ropes: # one great rope round the front, snapped in the middle
        y = -(hy + off(H * 0.62)) - 1.6
        for s in (-1, 1):
            pts = [(s * (hx + 4) * (1 - f), y - 0.6 * math.sin(f * 3), H * 0.70 - 7.5 * math.sin(f * math.pi * 0.5)) for f in [i / 9 for i in range(8)]]; e = pts[-1]; pts += [(e[0] - s * 1.0, y - 1.0, e[2] - 5), (e[0] - s * 0.6, y - 1.4, e[2] - 11)]; rope(k, pts, 1.15)
            for i in (1, 3, 5): k.push(T(pts[i][0], pts[i][1] - 0.9, pts[i][2] - 0.8) @ Matrix.Scale(2.6, 4)); paper(k, (0, 0, 0)); k.pop()
    return k

def turret():
    k = Kit("TC_Turret", 305); r = k.rnd; cwall(k, r, 13, 11, 0, 13, bay=5); k.box("Char", (0, 0, 6.5), (22, 18, 13)); croof(k, 18.5, 16.5, 11.2, 9.4, 7.6, 17.5, lift=2.8); cwall(k, r, 9, 7.2, 17, 28, bay=4.6); k.box("Char", (0, 0, 22), (15, 12, 11)); croof(k, 15, 13, 26.4, 7.4, 2.6, 33.5, lift=3.0)
    for s in (90, -90): k.push(Rz(s) @ T(0, -9.2, 31.6)); gable(k, 11, 7, 9.2); k.pop()
    k.box("CTileB", (0, 0, 39.4), (19, 1.5, 1.9), bevel=0.2); blast(k, (9, -9, 28), (9, 9, 8), 31); k.col((0, 0, 8), (26, 22, 16)); k.col((0, 0, 24), (18, 14.4, 18)); return k

def cwallpiece():
    """castle wall 24 long, stone foot, plaster, loopholes, tiled top. front -y"""
    k = Kit("TC_Wall", 306); r = k.rnd; stonewall(k, 24, 4.6, 33, batter=0.06, th=2.6, moss=0.1, z0=-1.5)
    for i in range(10):
        for j in range(4): k.box("CPlaster", (-10.8 + i * 2.4, 1.5, 5.7 + j * 2.1), (2.41, 1.5, 2.11))
    for x in (-8, 0, 8): k.box("Char", (x, 0.72, 9), (0.9, 0.1, 2.0)); k.box("Char", (x + 4, 0.72, 9), (1.3, 0.1, 1.3))
    k.box("CBeam", (0, 0.6, 4.7), (24, 0.4, 0.5)); k.box("CBeam", (0, 0.6, 12.7), (24, 0.5, 0.6))
    for s in (-1, 1):
        k.push(T(0, 1.5, 15.4) @ Rx(s * 34)); k.box("CTile", (0, s * 1.7, 0), (24, 3.6, 0.4))
        for i in range(16): k.cyl("CTileB", (-11.25 + i * 1.5, s * 0.1, 0.3), (-11.25 + i * 1.5, s * 3.6, 0.3), 0.3, segs=6)
        k.pop()
    k.cyl("CTileB", (-12, 1.5, 15.9), (12, 1.5, 15.9), 0.7, segs=10); k.col((0, 1.5, 7.5), (24, 2.8, 17)); return k

def cgate():
    """great gate, opening 16 x 15, one leaf torn off"""
    k = Kit("TC_Gate", 307); r = k.rnd
    for s in (-1, 1):
        k.push(T(s * 15, 0, 0)); k.push(T(0, -6, 0)); stonewall(k, 14, 17, 41 + s, batter=0.05, th=2.6, z0=-1.5); k.pop(); k.push(Rz(180) @ T(0, -6, 0)); stonewall(k, 14, 17, 51 + s, batter=0.05, th=2.6, z0=-1.5); k.pop(); k.push(Rz(90 * s) @ T(0, -7, 0)); stonewall(k, 12, 17, 61, batter=0.05, th=2.6, z0=-1.5); k.pop(); k.push(Rz(-90 * s) @ T(0, -7, 0)); stonewall(k, 12, 17, 71, batter=0.0, th=2.6, z0=-1.5); k.pop(); k.box("StoneDark", (0, 0, 8), (10, 9, 17)); k.col((0, 0, 8.2), (14, 12, 17.6)); k.pop()
        k.box("CBeam", (s * 7.4, 0, 7.6), (1.7, 2.2, 16.6), bevel=0.12)
    k.box("CBeam", (0, 0, 15.8), (18, 2.6, 2.0), bevel=0.15)
    def leaf():
        for q in range(5): k.box("CBoard", (0.75 + q * 1.35, 0, 7), (1.3, 0.5, 14), bevel=0.05)
        for z in (2, 5, 9, 12.4):
            k.box("RustDeep", (3.4, -0.3, z), (6.6, 0.16, 0.7), bevel=0.03)
            for q in range(6): k.sphere("RustDeep", (0.7 + q * 1.1, -0.4, z), 0.2, sub=1)
    k.push(T(-6.6, 0.2, 0.3) @ Rz(72)); leaf(); k.pop(); k.push(T(3, 7, 0.4) @ Rz(24) @ Rx(86)); leaf(); k.pop()
    k.push(T(0, 0, 17)); cwall(k, r, 21, 6.6, 0, 11, bay=5.2); k.box("Char", (0, 0, 5.5), (38, 10, 11)); croof(k, 27, 12.6, 9.4, 16, 2.6, 17.5, lift=3.2)
    for s in (90, -90): k.push(Rz(s) @ T(0, -18, 15.4)); gable(k, 11, 7.6, 18); k.pop()
    k.box("CTileB", (0, 0, 23.6), (37, 1.6, 2.0), bevel=0.2); shachi(k, 16.5, 0, 24.4, 0.7, 1); blast(k, (-19, -5, 13), (11, 10, 9), 77); k.col((0, 0, 6.5), (42, 13.2, 13)); k.pop(); return k
PIECES.update(TC_Keep=keep, TC_Base=lambda: cbase("TC_Base", 50, 42, 34, 302), TC_Turret=turret, TC_Wall=cwallpiece, TC_Gate=cgate)
