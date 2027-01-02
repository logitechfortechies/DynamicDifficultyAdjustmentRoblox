# town_part8.py (Jan 2 2027) - the SWARM: the boat at the pier and the plane Signal took out of the sky (the helicopters: sw_heli.py)
import mathutils
SMOOTH8 = {"TK_Boat", "TK_PlaneNose", "TK_PlaneTail", "TK_PlaneWing"}
def grid(k, g, P, nu, nv, closed=False, keep=None, flip=False, thick=0.0):
    """a skin from a function P(u, v); keep(u, v) = which cells stay (torn edges); thick = a second skin inside"""
    b = bmesh.new(); V = {}
    def at(i, j):
        j = j % nv if closed else j
        if (i, j) not in V: V[(i, j)] = b.verts.new(Vector(P(i / nu, j / nv)))
        return V[(i, j)]
    for i in range(nu):
        for j in range(nv):
            if keep and not keep((i + 0.5) / nu, (j + 0.5) / nv): continue
            f = (at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1))
            try: b.faces.new(f[::-1] if flip else f)
            except ValueError: pass
    k.merge(g, b)

# ------------------------------------------------------------------------------------------------ the boat
# A small ferry that used to carry people and two cars across the bay. Bow = front (-y). z = 0 is the water line, the deck is at 8.4.
BL0, BL1, BW, DECK = -50.0, 42.0, 12.6, 8.4
def _half(y):                                                  # half width of the deck along the ship
    t = (y - BL0) / (BL1 - BL0)
    return BW * min(1.0, (max(0.0, t) / 0.34) ** 0.62) * (1.0 if t < 0.86 else 1.0 - 0.09 * ((t - 0.86) / 0.14) ** 2)
def _sheer(y):                                                 # the bow stands higher
    t = (y - BL0) / (BL1 - BL0); return DECK + 4.2 * max(0.0, 1 - t / 0.36) ** 1.8
def hullP(u, v):                                               # v: 0 = port rail, .5 = keel, 1 = starboard rail
    y = BL0 + (BL1 - BL0) * u; s = -1 if v < 0.5 else 1; w = abs(v - 0.5) * 2; h = _half(y); top = _sheer(y); bot = -4.0 + 2.4 * max(0, 1 - u / 0.3) ** 2
    z = bot + (top - bot) * (max(0.0, (w - 0.34) / 0.66) ** 0.92); fine = 0.34 + 0.66 * min(1, u / 0.42)
    x = h * (w / 0.34) * 0.86 * fine if w < 0.34 else h * (fine * 0.86 + (1 - 0.86 * fine) * ((w - 0.34) / 0.66) ** (1.6 if u < 0.3 else 0.8))
    y += (1 - u) ** 6 * -3.0 * max(0, (z / top)) if u < 0.5 else 0
    return (s * x, y, z)
def boat():
    k = Kit("TK_Boat", 81); nu, nv = 84, 56
    def vw(u):                                                 # where the water line cuts the hull
        top = _sheer(BL0 + (BL1 - BL0) * u); bot = -4.0 + 2.4 * max(0, 1 - u / 0.3) ** 2; return 0.5 - 0.5 * (0.34 + 0.66 * max(0.0, (0.5 - bot) / (top - bot)) ** (1 / 0.92))
    grid(k, "HullRed", lambda u, v: hullP(u, lerp(vw(u), 1 - vw(u), v)), nu, 34)
    grid(k, "HullNavy", lambda u, v: hullP(u, lerp(0, vw(u), v)), nu, 14); grid(k, "HullNavy", lambda u, v: hullP(u, lerp(1 - vw(u), 1, v)), nu, 14)
    for s in (0.001, 0.999):                                   # a white line along the hull and the steel edge of the deck
        grid(k, "ShipWhite", lambda u, v, s=s: (lambda p: (p[0] * 1.006 + (0.05 if s > 0.5 else -0.05), p[1], _sheer(BL0 + (BL1 - BL0) * u) - 1.1 + v * 0.45))(hullP(u, s)), nu, 1, flip=s > 0.5)
    b = bmesh.new()                                            # transom
    ring = [b.verts.new(Vector(hullP(1.0, j / nv))) for j in range(nv + 1)]; b.faces.new(ring); k.merge("HullNavy", b)
    # deck: planks over steel
    grid(k, "DeckGreen", lambda u, v: ((_half(BL0 + 0.15 + (BL1 - BL0 - 0.3) * u) - 0.05) * (2 * v - 1), BL0 + 0.15 + (BL1 - BL0 - 0.3) * u, _sheer(BL0 + 0.15 + (BL1 - BL0 - 0.3) * u) - 0.02), 60, 8, flip=False)
    for x in [-10.5 + 1.5 * i for i in range(15)]: k.box("DeckWood", (x, 17.0, DECK + 0.06), (1.38, 48.0, 0.14), bevel=0.02)
    # bulwark with a gap on both sides (y 4..14) to walk in, rails where it is open
    def bul(y0, y1, h=3.4):
        m = max(4, int((y1 - y0) / 1.1))
        for s in (-1, 1):
            E = lambda u, o, z: (s * max(0.02, _half(lerp(y0, y1, u)) - o), lerp(y0, y1, u) + (-o * 0.6 if lerp(y0, y1, u) < -46 else 0) * -1, _sheer(lerp(y0, y1, u)) + z)
            grid(k, "ShipWhite", lambda u, v: E(u, 0.0, h * v), m, 2, flip=s < 0); grid(k, "ShipWhite", lambda u, v: E(u, 0.3, h * v), m, 2, flip=s > 0)
            grid(k, "Steel", lambda u, v: E(u, -0.18 + 0.66 * v, h + 0.16), m, 1, flip=s > 0); grid(k, "Steel", lambda u, v: E(u, -0.18, h - 0.05 + 0.21 * v), m, 1, flip=s < 0); grid(k, "Steel", lambda u, v: E(u, 0.48, h - 0.05 + 0.21 * v), m, 1, flip=s > 0)
            for i in range(0, int((y1 - y0) / 2.4)):
                y = y0 + 1.2 + i * 2.4; x = _half(y) - 0.7
                if x > 1.0: k.box("ShipWhite", (s * x, y, _sheer(y) + h * 0.44), (0.8, 0.16, h * 0.86))
            q = max(1, int((y1 - y0) / 6))
            for i in range(q):
                a, c = lerp(y0, y1, i / q), lerp(y0, y1, (i + 1) / q); P0, P1 = Vector((s * (_half(a) - 0.1), a, _sheer(a))), Vector((s * (_half(c) - 0.1), c, _sheer(c))); d = P1 - P0; md = (P0 + P1) / 2
                k.push(T(md.x, md.y, md.z) @ Rz(math.degrees(math.atan2(d.y, d.x)))); k.col((0, 0, h / 2), (math.hypot(d.x, d.y) + 0.1, 0.5, h + 1)); k.pop()
    bul(-49.9, -8); bul(-8, 4); bul(14, 41.4)
    for s in (-1, 1):
        x = s * (_half(9) - 0.15)
        for y in (4.2, 13.8): k.cyl("Steel", (x, y, DECK), (x, y, DECK + 4.0), 0.22, segs=14)
        k.box("Hazard", (x, 9, DECK + 0.1), (0.7, 9.4, 0.12))
        # tyres and rope along the side
        for y in (-22, -12, -2, 18, 27, 36):
            X = s * (_half(y) + 0.42); b = bmesh.new()
            for i in range(20):
                for j in range(8):
                    def tp(i, j): t, p = i / 20 * math.tau, j / 8 * math.tau; return Vector((X + math.cos(p) * 0.34, y + math.cos(t) * (1.15 + 0.38 * math.sin(p)), 5.2 + math.sin(t) * (1.15 + 0.38 * math.sin(p))))
                    b.faces.new([b.verts.new(q) for q in (tp(i, j), tp(i + 1, j), tp(i + 1, j + 1), tp(i, j + 1))][::s])
            bmesh.ops.remove_doubles(b, verts=b.verts, dist=0.002); k.merge("CarDark", b); k.cyl("Rope", (X, y, 6.4), (s * (_half(y) - 0.1), y, DECK + 0.4), 0.09, segs=6)
    k.box("ShipWhite", (0, 41.6, DECK + 1.7), (22.6, 0.3, 3.4)); k.box("Steel", (0, 41.6, DECK + 3.5), (22.8, 0.62, 0.2), bevel=0.05); k.col((0, 41.6, DECK + 1.7), (23, 0.5, 3.4))
    k.col((0, 17, DECK - 0.9), (24.6, 50, 1.8)); k.col((0, -19, DECK - 0.7), (22, 24, 1.8))
    for i in range(4): y = -34 - i * 4; k.col((0, y, _sheer(y) - 1.0), (_half(y) * 1.8, 4.2, 1.8))
    k.col((0, 0, -0.5), (20, 80, 8)); 
    # the house: two storeys, the bridge looks over the bow
    def house(xw, y0, y1, z0, h, g="ShipWhite"):
        yc, d = (y0 + y1) / 2, y1 - y0
        k.box(g, (0, yc, z0 + h / 2), (xw, d, h), bevel=0.35, segs=3); k.box("Steel", (0, yc, z0 + h + 0.1), (xw + 1.2, d + 1.2, 0.34), bevel=0.1); k.col((0, yc, z0 + h / 2), (xw, d, h + 0.4))
    house(15, -30, -9, DECK, 8.6); house(12.5, -28, -15, DECK + 8.9, 7.2)
    z = DECK + 8.9
    for i in range(6): x = -5.0 + i * 2.0; k.box("Frame", (x, -28.05, z + 4.5), (1.9, 0.3, 2.9), bevel=0.06); k.box("CarGlass", (x, -28.2, z + 4.5), (1.56, 0.12, 2.5))
    for s in (-1, 1):
        for i in range(4): y = -26.2 + i * 2.9; k.box("Frame", (s * 6.3, y, z + 4.5), (0.3, 2.5, 2.9), bevel=0.06); k.box("CarGlass", (s * 6.44, y, z + 4.5), (0.12, 2.1, 2.5))
        for i in range(4):                                     # round windows below
            y = -26.5 + i * 4.4; k.cyl("Brass", (s * 7.46, y, DECK + 5), (s * 7.72, y, DECK + 5), 0.95, segs=28); k.cyl("CarGlass", (s * 7.6, y, DECK + 5), (s * 7.76, y, DECK + 5), 0.74, segs=28)
        k.cyl("Hazard", (s * 7.62, -11.5, DECK + 4.6), (s * 7.9, -11.5, DECK + 4.6), 1.3, segs=28); k.cyl("ShipWhite", (s * 7.6, -11.5, DECK + 4.6), (s * 7.95, -11.5, DECK + 4.6), 0.72, segs=24)
        # railing around the upper deck
        for h in (1.3, 2.5, 3.7): k.cyl("Rail", (s * 7.7, -29.4, z + h), (s * 7.7, -8.8, z + h), 0.1, segs=8)
        for i in range(8): y = -29.4 + i * 2.94; k.cyl("Rail", (s * 7.7, y, z), (s * 7.7, y, z + 3.7), 0.1, segs=8)
    for h in (1.3, 2.5, 3.7): k.cyl("Rail", (-7.7, -8.8, z + h), (7.7, -8.8, z + h), 0.1, segs=8)
    k.box("DoorSteel", (3.2, -8.9, DECK + 3.9), (3.4, 0.24, 7.4), bevel=0.08); k.box("Steel", (4.3, -8.7, DECK + 3.9), (0.3, 0.3, 0.9), bevel=0.06); k.box("CarGlass", (3.2, -8.76, DECK + 5.7), (1.3, 0.1, 1.5))
    for i in range(9): k.cyl("Rail", (-5.4, -8.55, DECK + 1 + i * 0.95), (-3.6, -8.55, DECK + 1 + i * 0.95), 0.1, segs=8)   # ladder
    for x in (-5.4, -3.6): k.cyl("Rail", (x, -8.55, DECK), (x, -8.55, DECK + 12.4), 0.12, segs=8)
    k.box("ShipWhite", (0, -11.6, z + 2.6), (5.4, 4.4, 5.2), bevel=0.3, segs=2); k.cyl("HullNavy", (0, -11.6, z + 5), (0, -11.0, z + 9.4), 1.9, segs=30, r2=1.7); k.cyl("FunnelBand", (0, -11.43, z + 6.4), (0, -11.26, z + 7.7), 1.96, segs=30, r2=1.9); k.cyl("Scorch", (0, -11.05, z + 9.0), (0, -10.98, z + 9.5), 1.5, segs=24)
    # mast, radar, horn, search lamp
    T0 = z + 7.5; k.cyl("ShipWhite", (0, -20, T0), (0, -20, T0 + 13), 0.36, segs=14, r2=0.2); k.cyl("ShipWhite", (-3.6, -20, T0 + 8), (3.6, -20, T0 + 8), 0.15, segs=10); k.box("SignWhite", (0, -21.1, T0 + 5), (5.6, 0.6, 0.7), bevel=0.2, segs=2); k.cyl("Steel", (0, -21.1, T0 + 4), (0, -21.1, T0 + 4.8), 0.5, segs=16)
    for s in (-1, 1): k.cyl("Wire", (s * 3.5, -20, T0 + 8), (s * 7.5, -9.2, z + 3.6), 0.05, segs=5); k.cyl("Wire", (s * 3.5, -20, T0 + 8), (s * 7.4, -29, z + 3.6), 0.05, segs=5)
    k.cyl("Brass", (-3.4, -26, T0 + 0.9), (-3.4, -28.0, T0 + 1.0), 0.22, segs=16, r2=0.55)
    k.cyl("Steel", (3.4, -27, T0), (3.4, -27, T0 + 1.2), 0.26, segs=12); k.cyl("CarDark", (3.4, -26.2, T0 + 2), (3.4, -28.0, T0 + 1.8), 1.0, segs=26, r2=1.15); k.cyl("LampFace", (3.4, -28.0, T0 + 1.8), (3.4, -28.06, T0 + 1.79), 1.02, segs=26); k.anchor("beam", (3.4, -28.2, T0 + 1.8))
    # the bow: windlass, bollards, anchor chain
    zb = _sheer(-41); k.cyl("Steel", (-2.4, -39, zb + 1.3), (2.4, -39, zb + 1.3), 0.75, segs=22); [k.cyl("RustDeep", (s * 1.1, -39, zb + 1.3), (s * 1.7, -39, zb + 1.3), 1.15, segs=22) for s in (-1, 1)]; k.box("Steel", (0, -39, zb + 0.35), (5.6, 2.4, 0.7), bevel=0.1); k.col((0, -39, zb + 1), (5.6, 2.6, 2.4))
    for s in (-1, 1):
        for y, zz in ((-36, _sheer(-36)), (35, DECK), (22, DECK)):
            x = s * (_half(y) - 2.0)
            for o in (-0.7, 0.7): k.cyl("Steel", (x, y + o, zz), (x, y + o, zz + 1.7), 0.42, segs=18); k.cyl("Steel", (x, y + o, zz + 1.6), (x, y + o, zz + 1.85), 0.55, segs=18)
            k.box("Steel", (x, y, zz + 0.12), (1.5, 3.2, 0.24), bevel=0.05)
    # what stands on the deck: benches along the sides, boxes with life vests, a cable drum
    for s in (-1, 1):
        for y in (20.5, 29.5):
            for j in range(3): k.box("Timber", (s * (9.0 + j * 0.62), y, DECK + 1.75), (0.52, 7.4, 0.16), bevel=0.03)
            for o in (-3, 0, 3): k.box("Steel", (s * 9.6, y + o, DECK + 0.9), (1.7, 0.2, 1.6))
            k.col((s * 9.6, y, DECK + 0.95), (2, 7.4, 1.9))
        k.box("RackOrange", (s * 9.2, 36.5, DECK + 1.3), (3.2, 4.4, 2.5), bevel=0.12); k.box("SignWhite", (s * 9.2, 36.5, DECK + 2.62), (3.4, 4.6, 0.2), bevel=0.05); k.col((s * 9.2, 36.5, DECK + 1.3), (3.2, 4.4, 2.7))
    for x in (-5.0, 5.0): k.cyl("LampOff", (x, -8.95, DECK + 8.1), (x, -8.6, DECK + 8.0), 0.5, segs=18); k.anchor("light", (x, -8.2, DECK + 7.6))
    k.anchor("name", (0, 41.8, DECK - 2.6), (11, 0.1, 1.9)); k.anchor("bridge", (0, -22, z + 1)); k.anchor("board", (-(_half(9) + 0.4), 9, DECK))
    # the gangway, down to the pier on the port side (x-): flat, as the deck and the pier are level
    k.push(T(-(_half(9) + 3.0), 9, DECK + 0.1)); k.box("Steel", (0, 0, 0), (7.4, 7.6, 0.24), bevel=0.05)
    for i in range(9): k.box("DeckWood", (-3.2 + i * 0.8, 0, 0.18), (0.66, 7.2, 0.14), bevel=0.02)
    for s in (-1, 1):
        for x in (-3.4, 3.4): k.cyl("Rail", (x, s * 3.7, 0), (x, s * 3.7, 3.6), 0.12, segs=10)
        for h in (1.9, 3.5): k.cyl("Rope", (-3.4, s * 3.7, h), (3.4, s * 3.7, h), 0.1, segs=8)
    k.col((0, 0, -0.2), (7.4, 7.6, 0.8)); k.pop()
    return k

# ------------------------------------------------------------------------------------------------ the plane: a grey transport with four propellers, high wing
R8 = 6.6
def fus(y):                                                    # radius and height of the middle line along the whole plane (nose -46 .. tail 46)
    if y < -32: t = (y + 46) / 14; return R8 * max(0.05, t) ** 0.52, -1.3 * (1 - t)
    if y > 16: t = (y - 16) / 30; return R8 * (1 - 0.78 * t ** 1.15), 3.9 * t ** 1.3
    return R8, 0.0
def skin(y, a, r=1.0):
    rr, h = fus(y); return (math.sin(a) * rr * r, y, h + math.cos(a) * rr * r * (0.96))
def torn(seed, n=36, amp=5.0):
    r = random.Random(seed); o = [r.uniform(-1, 1) for _ in range(n)]; o2 = [r.uniform(-1, 1) for _ in range(n * 3)]
    def f(v):
        x = v * n; i = int(x) % n; t = x - int(x); y = v * n * 3; j = int(y) % (n * 3)
        return (lerp(o[i], o[(i + 1) % n], t) * 0.6 + o2[j] * 0.4) * amp
    return f
def shell(k, y0, y1, edge0=None, edge1=None, holes=(), crush=None):
    nu, nv = int((y1 - y0) * 1.5), 64
    def keep(u, v):
        y = lerp(y0, y1, u)
        if edge0 and y < y0 + 5 + edge0(v): return False
        if edge1 and y > y1 - 5 + edge1(v): return False
        for hy, ha, hr in holes:
            d = math.hypot((y - hy), ((v - ha + 0.5) % 1 - 0.5) * math.tau * R8)
            if d < hr * (0.8 + 0.35 * math.sin(v * 190 + y * 3)): return False
        return True
    def P(s):
        def q(u, v):
            y = lerp(y0, y1, u); p = Vector(skin(y, v * math.tau, s))
            if crush: p = crush(p)
            return p
        return q
    grid(k, "PlaneGrey", P(1.0), nu, nv, closed=True, keep=keep, flip=True); grid(k, "PlaneIn", P(0.965), nu, nv, closed=True, keep=keep)
    # ribs and stringers: you see them where the skin is gone
    y = y0 + 1.6
    while y < y1 - 0.5:
        for j in range(48):
            v0, v1 = j / 48, (j + 1) / 48; u = (y - y0) / (y1 - y0)
            e0 = edge0 and y < y0 + 3.2 + edge0(v0); e1 = edge1 and y > y1 - 3.2 + edge1(v0)
            if e0 or e1: continue
            a, b = Vector(skin(y, v0 * math.tau, 0.94)), Vector(skin(y, v1 * math.tau, 0.94))
            if crush: a, b = crush(a), crush(b)
            k.cyl("PlaneRib", a, b, 0.17, segs=5, cap=False)
        y += 2.6
    for j in range(20):
        v = j / 20; a, b = y0 + (3.5 + edge0(v) if edge0 else 0.4), y1 - (3.5 - edge1(v) if edge1 else 0.4); m = 10
        for i in range(m):
            p, q = Vector(skin(lerp(a, b, i / m), v * math.tau, 0.95)), Vector(skin(lerp(a, b, (i + 1) / m), v * math.tau, 0.95))
            if crush: p, q = crush(p), crush(q)
            k.cyl("PlaneRib", p, q, 0.1, segs=5, cap=False)
def strips(k, r, c, n, size):                                  # torn sheet and cables around a break
    for _ in range(n):
        a = r.uniform(0, math.tau); p = Vector((c[0] + math.sin(a) * R8 * 0.96, c[1], c[2] + math.cos(a) * R8 * 0.92)); d = Vector((r.uniform(-0.5, 0.5), c[3] * r.uniform(0.5, 1), r.uniform(-0.7, 0.3))) * r.uniform(1.0, size)
        if r.random() < 0.5: k.cyl("Wire", p, p + d, 0.07, segs=5); k.cyl("Wire", p + d, p + d + Vector((r.uniform(-1, 1), c[3] * 0.4, -r.uniform(0.8, 2.4))), 0.06, segs=5)
        else:
            b = bmesh.new(); s = Vector((math.cos(a), 0, -math.sin(a))) * r.uniform(0.3, 0.9); q = [b.verts.new(x) for x in (p - s, p + s, p + d * 0.6 + s * 0.8 + Vector((0, 0, 0.3)), p + d + s * 0.2, p + d * 0.7 - s * 0.7)]; b.faces.new(q); k.merge("PlaneGrey", b)
            b = bmesh.new(); q = [b.verts.new(x) for x in (p - s, p + s, p + d * 0.6 + s * 0.8 + Vector((0, 0, 0.3)), p + d + s * 0.2, p + d * 0.7 - s * 0.7)]; b.faces.new(q[::-1]); k.merge("PlaneIn", b)
def berm(k, r, x0, x1, y0, y1, n, h):                          # the earth it pushed up
    o = [(r.uniform(0, 9), r.uniform(0, 9), r.uniform(0.25, 1.1), r.uniform(0.25, 1.1)) for _ in range(6)]; px, py = 2.5 + h * 0.5, 2.5 + h * 0.5; X0, X1, Y0, Y1 = x0 - px, x1 + px, y0 - py, y1 + py
    def H(x, y):
        e = min(1, (x - X0) / px / 1.4, (X1 - x) / px / 1.4, (y - Y0) / py / 1.4, (Y1 - y) / py / 1.4); e = max(0, e); q = sum(math.sin(x * f + a) * math.sin(y * g + b) for a, b, f, g in o) / 2.6
        return -0.5 + (h * (0.62 + 0.38 * q) + 0.35 * math.sin(x * 2.9 + y * 1.3) * math.sin(y * 3.3 - x)) * e * e * (3 - 2 * e)
    grid(k, "Mud", lambda u, v: (lerp(X0, X1, u), lerp(Y0, Y1, v), H(lerp(X0, X1, u), lerp(Y0, Y1, v))), max(8, int((X1 - X0) * 1.1)), max(8, int((Y1 - Y0) * 1.1)))
    for _ in range(n):
        s = r.uniform(0.25, 0.95); x, y = r.uniform(X0, X1), r.uniform(Y0, Y1); lump(k, "Mud", (x, y, max(-0.1, H(x, y)) + s * 0.1), (s * 1.6, s * 1.4, s * 0.9), r, sub=1)
def floorcol(k, y0, y1, h=-2.6):
    k.box("PlaneFloor", (0, (y0 + y1) / 2, h), (11.2, y1 - y0, 0.3))
    for i in range(int((y1 - y0) / 1.6)): k.box("Steel", (0, y0 + 0.8 + i * 1.6, h + 0.18), (10.4, 0.16, 0.06))
    k.col((0, (y0 + y1) / 2, h - 1.6), (11.4, y1 - y0, 3.4))
    for s in (-1, 1): k.col((s * 6.3, (y0 + y1) / 2, 1.0), (0.9, y1 - y0, 8.4))
    k.push(T(0, (y0 + y1) / 2, 6.0)); k.col((0, 0, 0), (9.5, y1 - y0, 0.9)); k.pop()

def plane_nose():
    k = Kit("TK_PlaneNose", 83); r = k.rnd; k.push(T(0, 0, 5.2) @ Rz(0) @ Rx(2.5) @ Ry(7))
    def crush(p):
        if p.y < -36: t = min(1, (-36 - p.y) / 10); p = Vector((p.x * (1 - 0.1 * t), p.y + 3.4 * t * (1 if p.z < 1 else 0.5), p.z + (0.9 * math.sin(p.x * 1.7) + 0.5 * math.sin(p.y * 2.3)) * t))
        if p.z < -4.6: p = Vector((p.x, p.y, -4.6 - (p.z + 4.6) * -0.25 + 0.25 * math.sin(p.y * 1.3)))
        return p
    shell(k, -46, 6, None, torn(5), holes=((-14, 0.28, 2.4), (-22, 0.74, 1.7)), crush=crush); floorcol(k, -34, 2); strips(k, r, (0, 2, 0, 1), 46, 6)
    # the cockpit glass: a band of flat panes, most of them gone
    for i, a in enumerate((-62, -42, -21, 0, 21, 42, 62)):
        t = math.radians(a); y = -41.2 + abs(a) * 0.045; p0, p1 = Vector(skin(y, t, 1.0)), Vector(skin(y + 2.7, t, 1.0)); c = (p0 + p1) / 2 + Vector((0, 0, 0.1)); d = (p1 - p0).normalized(); side = Vector((math.cos(t), 0, -math.sin(t)))
        for g, w, o in (("PlaneDark", 1.9, 0.10), ("CarGlass", 1.5, 0.2)):
            if g == "CarGlass" and i in (1, 4): continue
            b = bmesh.new(); nn = side.cross(d).normalized(); nn = nn if nn.dot(c - Vector((0, c.y, c.z - 3))) > 0 else -nn
            q = [b.verts.new(crush(c + side * sx * w / 2 * (0.86 if sy < 0 else 1) + d * sy * (1.75 if g == "PlaneDark" else 1.4)) + nn * o) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; f = b.faces.new(q); f.normal_update()
            if f.normal.dot(nn) < 0: f.normal_flip()
            k.merge(g, b)
    k.cyl("PlaneDark", (0, -33.75, 0), (0, -33.45, 0), 5.3, segs=48); k.box("DoorSteel", (1.6, -33.3, 0.6), (3, 0.3, 6.4), bevel=0.1)
    # seats along the walls and cargo nets, one pallet that broke loose
    for s in (-1, 1):
        for i in range(8): y = -30 + i * 3.4; k.box("Canvas", (s * 4.7, y, -0.8), (1.7, 3.0, 0.2), bevel=0.05); k.push(T(s * 5.5, y, 1.0) @ Ry(s * 12)); k.box("Canvas", (0, 0, 0), (0.16, 3.0, 3.2), bevel=0.05); k.pop(); k.cyl("Steel", (s * 3.9, y - 1.4, -0.8), (s * 3.9, y - 1.4, -2.5), 0.08, segs=6)
        for i in range(10): k.cyl("RackOrange", (s * 5.6, -31 + i * 3.0, 3.8), (s * 5.1, -30 + i * 3.0, -0.6), 0.07, segs=5)
    for i, (x, y, a) in enumerate(((-1.4, -18, 12), (1.9, -8.5, -28), (-0.6, -2.2, 40))):
        k.push(T(x, y, -2.45) @ Rz(a) @ Rx((0, 4, 14)[i])); k.box("Olive", (0, 0, 1.3), (3.6, 4.6, 2.5), bevel=0.1); k.box("Steel", (0, 0, 2.58), (3.8, 4.8, 0.14)); [k.box("Steel", (s * 1.84, yy, 1.4), (0.1, 0.5, 0.7)) for s in (-1, 1) for yy in (-1.3, 1.3)]; k.col((0, 0, 1.3), (3.6, 4.6, 2.6)); k.pop()
    # the root of the left wing, torn off
    for s, L, sd in ((1, 15, 8), (-1, 7, 9)):
        e = torn(sd, 20, 2.0); prof = lambda c, L=L: [(-7.0, 0.1), (-5.4, 1.1), (-1.5, 1.35), (3.0, 0.75), (7.4, 0.1), (3.0, -0.3), (-2, -0.6), (-5.6, -0.55)]
        P = prof(0); nn = len(P); b = bmesh.new(); rows = []
        for i in range(9): x = s * (3.4 + (L) * i / 8); rows.append([b.verts.new((x + (e(j / nn) if i == 8 else 0), q[0] - 10 + (r.uniform(-0.3, 0.3) if i > 6 else 0), q[1] + 6.2 + (r.uniform(-0.3, 0.3) if i > 6 else 0) - 0.02 * i * i)) for j, q in enumerate(P)])
        for a, c in zip(rows, rows[1:]):
            for j in range(nn): f = (a[j], a[(j + 1) % nn], c[(j + 1) % nn], c[j]); b.faces.new(f if s > 0 else f[::-1])
        bmesh.ops.recalc_face_normals(b, faces=b.faces); k.merge("PlaneGrey", b)
        for i in range(3): k.cyl("PlaneRib", (s * (3 + L), -14 + i * 4, 6.3), (s * (5.4 + L + i), -14.4 + i * 4, 5.6), 0.22, segs=6)
        k.col((s * (3.4 + L / 2), -10, 6.5), (L, 13, 1.6))
    k.pop(); berm(k, r, -9, 9, -47, -39, 50, 3.4); berm(k, r, -9.5, -5, -40, 4, 42, 1.5); berm(k, r, 5, 9.5, -40, 4, 42, 1.5)
    k.col((0, -42, 3.4), (11, 8, 7)); k.anchor("smoke", (9, -6, 11)); k.anchor("light", (0, -12, 9.6)); return k

def plane_tail():
    k = Kit("TK_PlaneTail", 84); r = k.rnd; k.push(T(0, -22, 5.6) @ Ry(-16) @ Rx(-3))
    shell(k, 6, 46, torn(15), None, holes=((26, 0.2, 2.0),)); floorcol(k, 9, 22); strips(k, r, (0, 9, 0, -1), 44, 6)
    def fin(P0, P1, chord0, chord1, th, g="PlaneGrey", n=10, torn_end=None):      # a wing from P0 to P1, chord along y
        prof = [(0.0, 0.0), (0.06, 0.5), (0.25, 1.0), (0.55, 0.8), (1.0, 0.04), (0.55, -0.8), (0.25, -1.0), (0.06, -0.5)]; b = bmesh.new(); rows = []; d = (Vector(P1) - Vector(P0)).normalized(); nn = d.cross(Vector((0, 1, 0))).normalized()
        for i in range(n + 1):
            t = i / n; c = Vector(P0).lerp(Vector(P1), t); ch = lerp(chord0, chord1, t); tt = lerp(th, th * 0.5, t)
            rows.append([b.verts.new(c + Vector((0, (q[0]) * ch, 0)) + nn * q[1] * tt + (d * r.uniform(-1.4, 1.0) if torn_end and i == n else Vector())) for q in prof])
        for a, c in zip(rows, rows[1:]):
            for j in range(8): b.faces.new((a[j], a[(j + 1) % 8], c[(j + 1) % 8], c[j]))
        b.faces.new(rows[0][::-1]); b.faces.new(rows[-1]); bmesh.ops.recalc_face_normals(b, faces=b.faces); k.merge(g, b)
    fin((0, 24, 7), (0, 37, 28), 17, 8.5, 0.75); fin((0, 41, 8.5), (0, 45.3, 27.4), 3.4, 2.2, 0.5, "PlaneDark"); fin((2, 33, 5.2), (22, 37, 5.8), 10.5, 6, 0.55); fin((-2, 33, 5.2), (-15, 35.6, 2.6), 10.5, 7.5, 0.55, torn_end=True)
    k.col((0, 36, 17), (1.6, 15, 22)); k.col((12, 38.5, 5.5), (20, 9, 1.2)); k.col((-8.5, 38, 4), (13, 9, 1.4))
    k.push(T(0, 23, -3.4) @ Rx(-13)); k.box("PlaneIn", (0, 7, 0), (9.6, 14, 0.5), bevel=0.1); [k.box("Steel", (0, 1 + i * 1.5, 0.3), (8.8, 0.2, 0.08)) for i in range(9)]; k.pop()
    for s in (-1, 1):
        for i in range(3): y = 11 + i * 3.6; k.box("Canvas", (s * 4.7, y, -0.8), (1.7, 3.0, 0.2), bevel=0.05); k.cyl("RackOrange", (s * 5.6, y, 3.8), (s * 5.1, y + 1, -0.6), 0.07, segs=5)
    k.pop(); berm(k, r, -9, 9, 16, 24, 40, 2.4); berm(k, r, -9, 9, -17, -13, 26, 1.2); k.anchor("smoke", (-3, -10, 9)); return k

def plane_wing():
    k = Kit("TK_PlaneWing", 85); r = k.rnd; e = torn(25, 16, 2.4); k.push(T(0, 0, 2.5) @ Ry(3.5) @ Rx(-4))
    P = [(-7.0, 0.1), (-6.6, 0.65), (-5.0, 1.15), (-1.5, 1.35), (3.0, 0.8), (7.4, 0.1), (3.0, -0.35), (-2, -0.65), (-5.4, -0.6), (-6.7, -0.3)]; nn = len(P); b = bmesh.new(); rows = []; n = 30
    for i in range(n + 1):
        t = i / n; s = 1 - 0.52 * t; x = -24 + 50 * t; rows.append([b.verts.new((x + (e(j / nn) if i == 0 else 0), q[0] * s + 1.6 * t, q[1] * s * (1 if t < 0.97 else 0.4) + 1.1 * t * t + 0.2 * math.sin(t * 9))) for j, q in enumerate(P)])
    for a, c in zip(rows, rows[1:]):
        for j in range(nn): b.faces.new((a[j], a[(j + 1) % nn], c[(j + 1) % nn], c[j]))
    b.faces.new(rows[-1]); bmesh.ops.recalc_face_normals(b, faces=b.faces); k.merge("PlaneGrey", b)
    for i in range(5): k.cyl("PlaneRib", (-23, -4 + i * 2, 0.2), (-26.5 - r.random() * 2, -4.4 + i * 2, r.uniform(-0.8, 0.9)), 0.2, segs=6)
    for i in range(7): x = -18 + i * 6.4; k.box("PlaneDark", (x, 4.3 - i * 0.25, 0.72 - i * 0.04), (6.0, 0.08, 0.06))
    k.col((0, 0.5, 0.6), (48, 11, 2.0))
    for q, (x, bent) in enumerate(((-13, 0), (5.5, 1))):        # two engines
        k.push(T(x, -6.5, 0.1) @ Rx(3 if bent else 0)); m = 26
        rad = lambda y: 1.9 * min(1, max(0.02, (y + 7.4) / 1.3) ** 0.5) * (1 if y < 3 else max(0.25, 1 - (y - 3) / 9))
        grid(k, "PlaneGrey", lambda u, v: (math.sin(v * math.tau) * rad(-7.3 + 15 * u), -7.3 + 15 * u, math.cos(v * math.tau) * rad(-7.3 + 15 * u) * 1.15 - 0.3), 34, m, closed=True, flip=True)
        k.cyl("PlaneDark", (0, -7.5, -0.3), (0, -7.1, -0.3), 1.35, segs=26); k.cyl("Scorch", (0.9, 3.5, -1.0), (1.5, 6.5, -1.5), 0.62, segs=18); k.cyl("Steel", (0, -9.4, -0.3), (0, -7.3, -0.3), 0.25, segs=24, r2=0.85)
        for i in range(4):
            a = math.radians(45 + 90 * i + 12 * q); d = Vector((math.sin(a), 0, math.cos(a))); L = 8.2; down = d.z < -0.2; b = bmesh.new(); rows = []
            for j in range(13):
                t = j / 12; c = Vector((0, -8.3, -0.3)) + d * (0.6 + L * t); c += Vector((0, 1, 0)) * (3.6 * t ** 3 if (down or (bent and i == 1)) else 0.25 * t); tw = math.radians(62 - 44 * t); w = 0.5 + 0.5 * min(1, t * 3) - 0.25 * t; sv = d.cross(Vector((0, 1, 0))) * math.cos(tw) + Vector((0, 1, 0)) * math.sin(tw); nv = sv.cross(d)
                rows.append([b.verts.new(c + sv * w * u + nv * v) for u, v in ((-1, 0), (0, 0.13), (1, 0), (0, -0.13))])
            for a0, c0 in zip(rows, rows[1:]):
                for j in range(4): b.faces.new((a0[j], a0[(j + 1) % 4], c0[(j + 1) % 4], c0[j]))
            b.faces.new(rows[-1]); bmesh.ops.recalc_face_normals(b, faces=b.faces); k.merge("PropBlack", b); tip = Vector((0, -8.3, -0.3)) + d * (0.6 + L * 0.98) + Vector((0, 3.6 if (down or (bent and i == 1)) else 0.25, 0)); k.box("Hazard", tip, (0.5, 0.5, 0.5), bevel=0.15)
        k.col((0, -2, -0.3), (3.8, 11, 4.4)); k.pop()
    k.pop(); berm(k, r, -22, 20, -13, -10, 60, 2.2); berm(k, r, -20, 22, -9, 8, 40, 0.6); k.anchor("smoke", (-13, -4, 5)); k.anchor("fire", (5.5, -3, 4)); return k
PIECES.update(TK_Boat=boat, TK_PlaneNose=plane_nose, TK_PlaneTail=plane_tail, TK_PlaneWing=plane_wing)
WK["COLORS"].update({"HullNavy": (0.07, 0.10, 0.17), "HullRed": (0.26, 0.09, 0.07), "ShipWhite": (0.62, 0.61, 0.57), "DeckGreen": (0.17, 0.24, 0.20), "DeckWood": (0.34, 0.26, 0.18), "FunnelBand": (0.55, 0.42, 0.16), "PlaneGrey": (0.36, 0.38, 0.40), "PlaneDark": (0.12, 0.13, 0.14), "PlaneIn": (0.33, 0.36, 0.25), "PlaneRib": (0.45, 0.46, 0.38), "PlaneFloor": (0.28, 0.29, 0.28), "PropBlack": (0.05, 0.05, 0.055)})
_bo = WK["build_objects"]
def _smooth(k):
    o, t = _bo(k)
    if k.name in SMOOTH8:
        for x in o:
            if "_Mark" not in x.name: x.data.shade_smooth(); x.data.set_sharp_from_angle(angle=math.radians(38))
    return o, t
WK["build_objects"] = _smooth
