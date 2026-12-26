# museum_kit.py - the vehicle hall of the Sanctuary (Dec 26 2026): the motor pool without its racks, the boards, the rope
#   blender -b --factory-startup -P museum_kit.py -- all
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
_s = open(os.path.join(HERE, "highway_kit.py"), encoding="utf-8").read().split("PIECES.update(")[0]
_a, _b = _s.split("def warehouse():", 1)
# the same hall, made for vehicles: no racks, no goods, no forklift, no office stairs in the middle of the floor
_b = _b.replace('Kit("HK_Warehouse", 71)', 'Kit("MU_Hall", 71)')
_i = _b.index("    # racks: three lanes the truck fits through"); _j = _b.index("    for x, y, on in ((-30, 0, True)")
_b = _b[:_i] + "    hall_floor(k)\n" + _b[_j:]
_i = _b.index("    debris(k, -48"); _j = _b.index("    return k", _i)
_b = _b[:_i] + _b[_j:]
_b = _b.replace("for x, y, on in ((-30, 0, True), (0, 0, False), (30, -10, True), (0, 22, True)):", "for x, y, on in ((-39, 4, True), (-19.5, 4, True), (0, 4, True), (19.5, 4, True), (39, 4, True), (-30, -20, True), (0, -20, True), (30, -20, True)):")
_b = _b.replace("for x in range(-48, 49, 12): k.box(\"Trim\", (x, 0, 0.115), (0.12, D - 2, 0.03))", "pass")
_b = _b.replace("roller(k, -42, -20, 0.1, 16, 1.2, drop=0.1); roller(k, 20, 42, 0.1, 16, 1.2, drop=0.42)", "roller(k, -42, -20, 0.1, 16, 1.2, drop=0.1); roller(k, 20, 42, 0.1, 16, 1.2, drop=0.1)")
exec(compile(_a + "def warehouse():" + _b, "highway_kit.py", "exec"), globals())
PIECES = {}
# where the vehicles stand (Blender x, y; the front of the hall is -y)
BAYS = [(-40, 8, 17.4, 41), (-17, 2.5, 16.4, 30), (6, 8, 17.4, 41), (29, 8, 17.4, 41)]   # Abrams, Bradley | T-80BVM, T-14


def drum(k, x, y, g="Olive", z=0.1):
    k.cyl(g, (x, y, z), (x, y, z + 3.4), 1.12, segs=28)
    for h in (0.05, 1.15, 2.25, 3.3): k.cyl(g, (x, y, z + h), (x, y, z + h + 0.12), 1.18, segs=28)
    k.cyl("Steel", (x + 0.6, y, z + 3.4), (x + 0.6, y, z + 3.52), 0.2, segs=12)


def tyre(k, x, y, z, r=1.9, w=1.3):
    k.cyl("CarDark", (x, y, z), (x, y, z + w), r, segs=34); k.cyl("Dark", (x, y, z + w - 0.02), (x, y, z + w + 0.03), r * 0.56, segs=26)
    for a in range(26):
        t = a * math.pi / 13; k.push(T(x + r * math.cos(t), y + r * math.sin(t), z + w / 2) @ Rz(math.degrees(t))); k.box("CarDark", (0, 0, 0), (0.16, 0.26, w * 0.96)); k.pop()


def bench(k, x, y, L, yaw=0):
    k.push(T(x, y, 0.1) @ Rz(yaw))
    k.box("Wood", (0, 0, 3.3), (L, 2.6, 0.26), bevel=0.05)
    for s in (-1, 1):
        for d in (-1, 1): k.box("Steel", (s * (L / 2 - 0.4), d * 1.0, 1.6), (0.24, 0.24, 3.2), bevel=0.03)
    k.box("Steel", (0, 0, 0.9), (L - 0.5, 2.2, 0.12), bevel=0.02)
    k.box("Olive", (-L * 0.28, 0.1, 1.5), (2.2, 1.5, 1.1), bevel=0.08); k.box("Accent", (L * 0.2, 0, 1.45), (1.6, 1.2, 1.0), bevel=0.06); k.box("Rail", (L * 0.2, 0, 2.02), (0.9, 0.12, 0.12), bevel=0.03)
    k.box("Steel", (L / 2 - 1.2, -0.7, 3.75), (0.7, 1.1, 0.6), bevel=0.08); k.box("Steel", (L / 2 - 1.2, -1.35, 3.9), (0.9, 0.24, 0.5), bevel=0.04); k.cyl("Rail", (L / 2 - 1.7, -1.6, 3.7), (L / 2 - 0.7, -1.6, 3.7), 0.05, segs=8)  # the vice
    k.box("ShelfSteel", (0, 1.25, 5.6), (L - 0.3, 0.1, 3.8), bevel=0.02)                                                      # tool wall
    r = random.Random(int(x * 7 + y))
    for i in range(int(L / 0.85)):
        X = -L / 2 + 0.7 + i * 0.85; h = r.uniform(0.9, 2.0); q = r.choice((0, 1, 2)); Z = 7.1
        k.cyl("Dark", (X, 1.2, Z), (X, 1.05, Z), 0.05, segs=6)
        if q == 0: k.box("Rail", (X, 1.12, Z - h / 2), (0.14, 0.07, h), bevel=0.02); k.cyl("Rail", (X, 1.16, Z - 0.05), (X, 1.08, Z - 0.05), 0.2, segs=12); k.cyl("Rail", (X, 1.16, Z - h), (X, 1.08, Z - h), 0.16, segs=12)
        elif q == 1: k.box("Accent", (X, 1.12, Z - h * 0.75), (0.2, 0.14, h * 0.5), bevel=0.04); k.box("Rail", (X, 1.12, Z - h * 0.25), (0.08, 0.07, h * 0.5))
        else: k.box("Wood", (X, 1.12, Z - h * 0.6), (0.14, 0.12, h * 0.8), bevel=0.03); k.box("Steel", (X, 1.1, Z - 0.16), (0.62, 0.24, 0.26), bevel=0.04)
    k.col((0, 0.2, 2.0), (L, 2.8, 4.0)); k.pop()


def hall_floor(k):
    for bx, by, bw, bl in BAYS:                                      # a painted bay for each vehicle, worn where they drive
        if not bw: continue
        for s in (-1, 1): k.box("Nosing", (bx + s * bw / 2, by, 0.112), (0.34, bl, 0.02))
        k.box("Nosing", (bx, by + bl / 2, 0.112), (bw + 0.34, 0.34, 0.02))
        for s in (-1, 1): k.box("Nosing", (bx + s * (bw / 2 - 1.3), by - bl / 2, 0.112), (2.6, 0.34, 0.02))
    for i in range(34): k.push(T(-49.5 + i * 3.0, -17.4, 0.113) @ Rz(35)); k.box("Trim", (0, 0, 0), (0.5, 1.9, 0.02)); k.pop()    # the walk
    bench(k, 47.6, 4.5, 12, -90)
    for x, y, g in ((48.6, 27.6, "Olive"), (46.0, 28.2, "Accent"), (48.4, 24.9, "Olive")): drum(k, x, y, g); k.col((x, y, 1.8), (2.2, 2.2, 3.4))
    for i in range(4): tyre(k, 47.8 + 0.15 * (i % 2), 19.6, 0.1 + i * 1.34)
    k.col((47.9, 19.6, 2.8), (3.8, 3.8, 5.4))
    tyre(k, 44.6, 21.6, 0.1); k.col((44.6, 21.6, 0.7), (3.8, 3.8, 1.3))
    k.push(T(47.8, 13.8, 0.1)); k.box("Accent", (0, 0, 2.2), (2.4, 3.4, 3.6), bevel=0.08)                                          # tool cabinet on wheels
    for i in range(5): k.box("Accent", (-1.22, 0, 0.85 + i * 0.68), (0.06, 3.1, 0.58), bevel=0.03); k.box("Rail", (-1.29, 0, 1.0 + i * 0.68), (0.08, 1.6, 0.07), bevel=0.02)
    for a in (-0.9, 0.9):
        for b in (-1.3, 1.3): k.cyl("CarDark", (a - 0.12, b, 0.22), (a + 0.12, b, 0.22), 0.22, segs=14)
    k.col((0, 0, 2.1), (2.4, 3.4, 4.2)); k.pop()


def board():
    """what stands in front of a vehicle: a steel lectern, its face tilted back to the reader (front = -y)"""
    k = Kit("MU_Board", 5)
    k.box("Dark", (0, 0.35, 0.09), (3.6, 2.6, 0.18), bevel=0.05, segs=2)
    for sx in (-1, 1):
        for sy in (-1, 1): k.cyl("Steel", (sx * 1.5, 0.35 + sy * 1.0, 0.17), (sx * 1.5, 0.35 + sy * 1.0, 0.27), 0.11, segs=6)
    for s in (-1, 1): k.box("Olive", (s * 1.05, 0.5, 1.75), (0.34, 0.34, 3.2), bevel=0.05, segs=2); k.prism("Olive", [(0.62, 0.18), (1.5, 0.18), (0.62, 1.25)], 'x', s * 1.05 - 0.05, s * 1.05 + 0.05)
    k.box("Olive", (0, 0.5, 2.2), (1.9, 0.16, 0.3), bevel=0.04)
    k.push(T(0, 0.28, 4.35) @ Rx(-28))
    W, H = 6.0, 4.0
    k.box("Olive", (0, 0.16, 0), (W + 0.36, 0.16, H + 0.36), bevel=0.05, segs=2)
    for s in (-1, 1): k.box("Steel", (0, 0.02, s * (H / 2 + 0.08)), (W + 0.4, 0.24, 0.2), bevel=0.05, segs=2); k.box("Steel", (s * (W / 2 + 0.08), 0.02, 0), (0.2, 0.24, H), bevel=0.05, segs=2)
    k.box("Dark", (0, 0.06, 0), (W, 0.06, H))
    for s in (-1, 1):
        for t in (-1, 1): k.cyl("Brass", (s * (W / 2 + 0.08), -0.10, t * (H / 2 + 0.08)), (s * (W / 2 + 0.08), -0.14, t * (H / 2 + 0.08)), 0.07, segs=12)
    k.box("Steel", (0, 0.34, -0.6), (2.6, 0.2, 0.5), bevel=0.05)
    k.anchor("board", (0, 0.02, 0), (W - 0.06, 0.05, H - 0.06)); k.pop()
    k.col((0, 0.4, 2.6), (5.6, 1.6, 5.2))
    return k


def rope():
    """two posts and a chain, eight studs"""
    k = Kit("MU_Rope", 6)
    for s in (-1, 1):
        k.cyl("Dark", (s * 4, 0, 0), (s * 4, 0, 0.14), 0.72, segs=30, r2=0.66); k.cyl("Dark", (s * 4, 0, 0.14), (s * 4, 0, 0.3), 0.66, segs=30, r2=0.2)
        k.cyl("Steel", (s * 4, 0, 0.2), (s * 4, 0, 3.2), 0.13, segs=18); k.cyl("Steel", (s * 4, 0, 2.86), (s * 4, 0, 3.0), 0.2, segs=18); k.sphere("Steel", (s * 4, 0, 3.32), 0.24, sub=2)
    n = 26; P = [(-3.84 + 7.68 * i / n, 0, 2.93 - 0.82 * (1 - ((2 * i / n) - 1) ** 2)) for i in range(n + 1)]
    for i, (a, b) in enumerate(zip(P, P[1:])):
        c = [(a[j] + b[j]) / 2 for j in range(3)]; ang = math.degrees(math.atan2(b[2] - a[2], b[0] - a[0]))
        k.push(T(*c) @ Ry(-ang) @ Rx(90 * (i % 2)))
        m = 10; ring = [(0.20 * math.cos(2 * math.pi * j / m), 0, 0.085 * math.sin(2 * math.pi * j / m)) for j in range(m + 1)]
        for p, q in zip(ring, ring[1:]): k.cyl("Rail", p, q, 0.026, segs=6)
        k.pop()
    k.col((0, 0, 1.7), (8.2, 0.4, 3.4))
    return k


def chock():
    """a pair of wheel chocks on a rope"""
    k = Kit("MU_Chock", 7)
    for s in (-1, 1): k.prism("Hazard", [(s * 1.05, 0.0), (s * 2.35, 0.0), (s * 1.45, 1.0), (s * 1.2, 1.0)], 'x', -0.5, 0.5); k.cyl("Steel", (-0.55, s * 1.55, 0.5), (-0.62, s * 1.55, 0.5), 0.12, segs=12)
    for i in range(12): a, b = (-0.66, -1.55 + 3.1 * i / 12), (-0.66, -1.55 + 3.1 * (i + 1) / 12); f = lambda y: 0.5 - 0.46 * (1 - (y / 1.55) ** 2); k.cyl("Wood", (a[0], a[1], f(a[1])), (b[0], b[1], f(b[1])), 0.05, segs=7)
    return k


def apron():
    """the flight line beside the helipad: concrete in panels, a yellow place for each helicopter (nose to -x in the game), rings, two fire trolleys"""
    k = Kit("MU_Apron", 9)
    W, D = 98.0, 118.0; nx, ny = 7, 8; pw, pd = W / nx, D / ny
    k.box("Dark", (0, 0, 0.05), (W - 0.6, D - 0.6, 0.28))
    for i in range(nx):
        for j in range(ny): k.box("Concrete", (-W / 2 + pw * (i + .5), -D / 2 + pd * (j + .5), 0.02), (pw - 0.12, pd - 0.12, 0.56), bevel=0.05)
    k.col((0, 0, 0.0), (W, D, 0.6))
    z = 0.312
    for y in (-36, 0, 36):
        for s in (-1, 1): k.box("Nosing", (0, y + s * 14.4, z), (84, 0.42, 0.024))
        k.box("Nosing", (-42, y, z), (0.42, 29.2, 0.024))                       # behind the tail
        for s in (-1, 1): k.box("Nosing", (42, y + s * 11.4, z), (0.42, 6.4, 0.024))   # open at the nose
        k.box("Nosing", (3, y, z), (76, 0.34, 0.024)); k.box("Nosing", (33, y, z), (0.42, 7, 0.024))
        for x in (-30, -10, 12):
            for s in (-1, 1):
                k.cyl("Dark", (x, y + s * 7.6, 0.30), (x, y + s * 7.6, 0.318), 0.42, segs=22)
                n = 14; ring = [(x + 0.26 * math.cos(2 * math.pi * j / n), y + s * 7.6 + 0.26 * math.sin(2 * math.pi * j / n), 0.36) for j in range(n + 1)]
                for a, b in zip(ring, ring[1:]): k.cyl("Steel", a, b, 0.045, segs=7)
    k.box("Nosing", (46.4, 0, z), (0.42, D - 4, 0.024))                         # the way along the noses
    for i in range(28): k.push(T(47.7, -D / 2 + 5 + i * 4.0, z) @ Rz(35)); k.box("Trim", (0, 0, 0), (0.45, 1.8, 0.024)); k.pop()
    for x, y in ((38, -18), (38, 18)):                                          # fire trolleys between the machines
        k.push(T(x, y, 0.3) @ Rz(12))
        for s in (-1, 1): k.cyl("CarDark", (s * 0.92, 0.2, 0.75), (s * 1.2, 0.2, 0.75), 0.75, segs=28); k.cyl("Steel", (s * 1.18, 0.2, 0.75), (s * 1.24, 0.2, 0.75), 0.42, segs=20)
        k.cyl("Steel", (-0.95, 0.2, 0.75), (0.95, 0.2, 0.75), 0.09, segs=10)
        k.cyl("Accent", (0, 0, 0.7), (0, 0, 3.7), 0.82, segs=34); k.sphere("Accent", (0, 0, 3.7), 0.82, sub=3, sz=0.45); k.cyl("Steel", (0, 0, 4.0), (0, 0, 4.4), 0.16, segs=14); k.cyl("Rail", (-0.4, 0, 4.4), (0.4, 0, 4.4), 0.07, segs=10)
        k.box("Trim", (0, -0.83, 2.5), (0.95, 0.05, 0.9), bevel=0.02)
        for s in (-1, 1): k.cyl("Steel", (s * 0.62, 0.62, 0.8), (s * 0.62, 1.25, 4.3), 0.07, segs=10)
        k.cyl("Steel", (-0.62, 1.25, 4.3), (0.62, 1.25, 4.3), 0.08, segs=10)
        for i in range(3): R_ = 0.46; k.push(T(0, 0.98, 2.2 + i * 0.13)); n = 18; ring = [(R_ * math.cos(2 * math.pi * j / n), 0.1 * (i - 1), R_ * math.sin(2 * math.pi * j / n)) for j in range(n + 1)]; [k.cyl("CarDark", a, b, 0.075, segs=8) for a, b in zip(ring, ring[1:])]; k.pop()
        k.col((0, 0.2, 2.2), (2.5, 2.2, 4.4)); k.pop()
    return k


PIECES.update({"MU_Hall": warehouse, "MU_Apron": apron, "MU_Board": board, "MU_Rope": rope, "MU_Chock": chock})
CUT = ["CeilTile", "Grid", "Lamp", "LampOff", "Roof", "RustDeep", "Steel"]
VIEWS = {"MU_Hall": [("_top", (0.02, -0.55, 1.0), 0.86, CUT)], "MU_Board": [("_front", (-0.35, -1.0, 0.35), 0.8, [])], "MU_Rope": [], "MU_Chock": [], "MU_Apron": [("_top", (0.1, -0.6, 1.0), 0.8, [])]}
if __name__ == "__main__":
    build(PIECES, [n for n in PIECES if sys.argv[-1] in ("all", n) or n in sys.argv[-1].split(",")], VIEWS)
