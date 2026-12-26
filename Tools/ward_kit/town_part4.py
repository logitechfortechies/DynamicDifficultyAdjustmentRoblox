# town_part4.py - street furniture of the new Ward (Dec 25 2026). exec'd by town_kit.py. TS_*, front -y, origin on the ground
WK["COLORS"].update({"PostRed": (0.40, 0.07, 0.055), "BusBlue": (0.12, 0.20, 0.30), "SignWhite": (0.74, 0.73, 0.68), "LensR": (0.22, 0.03, 0.03), "LensY": (0.30, 0.20, 0.03), "LensG": (0.03, 0.18, 0.12), "Terracotta": (0.42, 0.22, 0.14), "GasGrey": (0.42, 0.44, 0.45), "BagA": (0.16, 0.18, 0.24), "BagB": (0.34, 0.13, 0.11), "BagC": (0.30, 0.29, 0.22), "CrateY": (0.46, 0.33, 0.09), "BikeA": (0.13, 0.20, 0.24), "PhoneGreen": (0.10, 0.26, 0.18)})
def ringwheel(k, c, R, th, g="Rubber", spokes=16, axis='x'):
    n = 26; P = []
    for i in range(n): a = 2 * math.pi * i / n; P.append(Vector((c[0], c[1] + math.cos(a) * R, c[2] + math.sin(a) * R)) if axis == 'x' else Vector((c[0] + math.cos(a) * R, c[1], c[2] + math.sin(a) * R)))
    for p, q in zip(P, P[1:] + P[:1]): k.cyl(g, p, q, th, segs=7, cap=False)
    C = Vector(c)
    for i in range(spokes): p = P[(i * n) // spokes]; k.cyl("Chrome", C, p, 0.018, segs=3, cap=False)
    o = Vector((0.22, 0, 0)) if axis == 'x' else Vector((0, 0.22, 0)); k.cyl("Chrome", C - o, C + o, 0.09, segs=8)
def bike(k, basket=True, seed=0):
    f, b_, R = -1.95, 1.95, 1.2; ringwheel(k, (0, f, R), R, 0.09); ringwheel(k, (0, b_, R), R, 0.09)
    c, s, h, hb = (0, 0.35, 1.25), (0, 1.0, 3.0), (0, -1.35, 3.15), (0, -1.55, 3.75)
    for p, q, r in ((c, s, 0.085), (c, h, 0.1), (s, (0, -1.3, 2.9), 0.075), (c, (0.12, b_, R), 0.05), (c, (-0.12, b_, R), 0.05), (s, (0.12, b_, R), 0.045), (s, (-0.12, b_, R), 0.045), (h, (0.13, f, R), 0.06), (h, (-0.13, f, R), 0.06)): k.cyl("BikeA", p, q, r, segs=8)
    k.cyl("Chrome", h, hb, 0.06, segs=8); k.cyl("Chrome", s, (0, 1.12, 3.5), 0.055, segs=8); k.box("Rubber", (0, 1.15, 3.6), (0.55, 1.0, 0.2), bevel=0.08, segs=2)
    for q in (-1, 1): k.cyl("Chrome", hb, (q * 0.85, -1.2, 3.85), 0.05, segs=8); k.cyl("Rubber", (q * 0.85, -1.2, 3.85), (q * 0.9, -0.75, 3.85), 0.075, segs=8)
    k.cyl("Dark", (-0.16, 0.35, 1.25), (0.16, 0.35, 1.25), 0.36, segs=18); k.cyl("Chrome", (0.3, 0.35, 1.25), (0.3, 0.9, 0.75), 0.05, segs=6); k.cyl("Chrome", (-0.3, 0.35, 1.25), (-0.3, -0.2, 1.75), 0.05, segs=6)
    for y, a in ((f, 0), (b_, 0)): # mudguards
        P = [Vector((0, y + math.cos(t_) * (R + 0.2), R + math.sin(t_) * (R + 0.2))) for t_ in [math.radians(20 + 14 * i) for i in range(11)]]
        for p, q in zip(P, P[1:]): k.cyl("Steel", p, q, 0.11, segs=5, cap=False)
    k.box("Steel", (0, 2.1, 2.62), (0.8, 1.5, 0.06)); k.cyl("Steel", (0.32, 2.5, 2.6), (0.14, b_, R), 0.03, segs=5); k.cyl("Steel", (-0.32, 2.5, 2.6), (-0.14, b_, R), 0.03, segs=5)
    if basket:
        for z in (2.75, 3.1, 3.45, 3.8):
            for a, q in (((-0.75, -2.6), (0.75, -2.6)), ((0.75, -2.6), (0.75, -1.7)), ((0.75, -1.7), (-0.75, -1.7)), ((-0.75, -1.7), (-0.75, -2.6))): k.cyl("Steel", (*a, z), (*q, z), 0.025, segs=4)
        for i in range(9): x = -0.75 + i * 1.5 / 8; k.cyl("Steel", (x, -2.6, 2.75), (x, -2.6, 3.8), 0.02, segs=4); k.cyl("Steel", (x, -1.7, 2.75), (x, -1.7, 3.8), 0.02, segs=4)
        k.box("Steel", (0, -2.15, 2.75), (1.5, 0.9, 0.04))
def TS(name, seed, fn):
    def b(): k = Kit(name, seed); fn(k); return k
    PIECES[name] = b
def s_bikes(k):
    for i in range(4): k.push(T(-3 + i * 1.9, 0, 0) @ Rz(4 * (-1) ** i) @ Ry(-5)); bike(k, i != 2); k.pop()
    k.push(T(5.4, 0.4, 0.45) @ Rz(24) @ Ry(80)); bike(k); k.pop(); k.cyl("Rail", (-4, -1.9, 0.12), (4, -1.9, 0.12), 0.1, segs=8)
    for i in range(5): k.cyl("Rail", (-3.9 + i * 1.9, -1.9, 0.1), (-3.9 + i * 1.9, -1.9, 1.7), 0.07, segs=6)
    k.col((0, 0, 1.6), (9, 4.6, 3.2))
def s_bike(k): k.push(T(0, 0, 0.45) @ Ry(82)); bike(k); k.pop(); k.col((0, 0, 0.4), (3, 5, 0.8))
def s_scooter(k):
    for y in (-2.3, 2.1): ringwheel(k, (0, y, 0.95), 0.72, 0.28, spokes=0); k.cyl("Chrome", (-0.12, y, 0.95), (0.12, y, 0.95), 0.52, segs=18)
    k.prism("BusBlue", [(-1.2, 0.9), (1.0, 0.9), (1.4, 1.9), (2.9, 2.0), (3.1, 2.6), (0.4, 3.1), (0.2, 1.4), (-1.1, 1.4)], 'x', -0.65, 0.65); k.push(T(0, -1.75, 2.3) @ Rx(-20)); k.box("BusBlue", (0, 0, 0), (1.5, 0.4, 2.6), bevel=0.16, segs=2); k.pop(); k.box("Rubber", (0, 1.5, 3.05), (1.2, 2.6, 0.45), bevel=0.18, segs=2); k.cyl("Chrome", (0, -2.3, 0.95), (0, -1.4, 3.6), 0.12, segs=8); k.box("Rubber", (0, -1.35, 3.8), (2.4, 0.22, 0.22), bevel=0.08); k.box("SignWhite", (0, -1.55, 3.6), (0.9, 0.6, 0.8), bevel=0.2, segs=2); k.cyl("LampFace", (0, -1.95, 3.55), (0, -1.84, 3.55), 0.28, segs=16)
    k.prism("BusBlue", [(-3.1, 1.7), (-2.6, 2.05), (-1.9, 1.95), (-1.6, 1.6), (-2.3, 1.75)], 'x', -0.4, 0.4); k.box("CrateY", (0, 3.0, 3.7), (1.7, 1.6, 1.4), bevel=0.1); k.cyl("Chrome", (0.6, 1.2, 0.7), (0.6, 3.1, 0.9), 0.16, segs=8); k.box("LensR", (0, 3.12, 2.4), (0.9, 0.1, 0.3)); k.cyl("Chrome", (-0.5, 0.2, 0.8), (-0.9, 0.3, 0.05), 0.05, segs=6); k.col((0, 0.2, 1.7), (1.8, 6.4, 3.4))
def s_post(k):
    k.box("Kerb", (0, 0, 0.15), (2.4, 2.2, 0.3), bevel=0.06); k.box("PostRed", (0, 0, 1.2), (0.9, 0.9, 2.0), bevel=0.06); k.box("PostRed", (0, 0, 3.7), (2.4, 2.0, 3.2), bevel=0.22, segs=3); k.box("PostRed", (0, 0, 5.4), (2.6, 2.2, 0.34), bevel=0.14, segs=2)
    for x in (-0.55, 0.55): k.box("Dark", (x, -1.02, 4.5), (0.86, 0.06, 0.2)); k.box("Chrome", (x, -1.05, 4.64), (0.96, 0.1, 0.05))
    k.box("SignWhite", (0, -1.02, 3.3), (1.8, 0.05, 1.3)); k.box("Dark", (0.5, -1.04, 2.45), (0.2, 0.05, 0.24)); k.col((0, 0, 2.8), (2.4, 2.0, 5.6))
def s_phone(k):
    k.box("Kerb", (0, 0, 0.15), (3.8, 3.8, 0.3), bevel=0.06); k.box("Frame", (0, 0, 8.4), (3.7, 3.7, 0.9), bevel=0.1); k.box("PhoneGreen", (0, -1.86, 8.4), (3.2, 0.06, 0.6))
    for x in (-1.7, 1.7):
        for y in (-1.7, 1.7): k.box("Frame", (x, y, 4.2), (0.24, 0.24, 7.8), bevel=0.04)
    for (x, y, sx, sy) in ((-1.7, 0, 0.06, 3.1), (1.7, 0, 0.06, 3.1), (0, 1.7, 3.1, 0.06)):
        k.box("Glass", (x, y, 5.0), (sx, sy, 6.0)); k.box("Frame", (x, y, 1.9), (max(sx, 0.12), max(sy, 0.12), 0.16)); k.box("Frame", (x, y, 1.1), (max(sx, 0.1), max(sy, 0.1), 1.5))
    k.push(T(-1.6, -1.75, 0) @ Rz(-52)); k.box("Frame", (1.55, 0, 0.7), (3.1, 0.12, 0.3)); k.box("Frame", (1.55, 0, 7.8), (3.1, 0.12, 0.2)); [k.box("Frame", (x, 0, 4.2), (0.16, 0.12, 7.2)) for x in (0.08, 3.02)]; k.box("Glass", (1.55, 0, 4.3), (2.8, 0.05, 6.8)); k.pop()
    k.box("PhoneGreen", (0, 1.2, 4.4), (1.7, 0.8, 1.9), bevel=0.12, segs=2); k.box("Dark", (0.35, 0.78, 4.6), (0.6, 0.05, 0.8)); k.box("PhoneGreen", (-0.55, 0.7, 4.5), (0.36, 0.3, 1.6), bevel=0.1); k.box("Steel", (0, 1.0, 3.2), (2.6, 1.0, 0.12), bevel=0.03); P = [(-0.55, 0.65, 3.7), (-0.8, 0.5, 2.6), (-0.4, 0.2, 1.6), (-0.1, 0.0, 1.9)]; [k.cyl("Wire", a, b, 0.05, segs=5) for a, b in zip(P, P[1:])]
    k.col((0, 1.6, 4.3), (3.6, 0.4, 8.6)); [k.col((x, 0, 4.3), (0.4, 3.6, 8.6)) for x in (-1.7, 1.7)]; k.col((0, 0, 8.4), (3.7, 3.7, 0.9))
def s_bus(k):
    for x in (-7.4, 0, 7.4): k.box("BusBlue", (x, 1.8, 4.6), (0.4, 0.4, 9.2), bevel=0.05)
    k.push(T(0, 0.3, 9.3) @ Rx(4)); k.box("BusBlue", (0, 0, 0), (16.4, 5.0, 0.36), bevel=0.08); k.pop(); [k.box("BusBlue", (x, 0.2, 8.9), (0.3, 4.4, 0.4)) for x in (-7.4, 0, 7.4)]
    k.box("Glass", (-3.7, 1.8, 5.2), (6.8, 0.08, 6.0)); shards(k, 0.4, 7.0, 2.2, 8.2, 1.76); [k.box("BusBlue", (x, 1.8, z), (7, 0.2, 0.2)) for x in (-3.7, 3.7) for z in (2.1, 8.3)]
    k.box("Boards", (-1.0, 0.8, 1.7), (11, 1.5, 0.22), bevel=0.05); [k.box("Steel", (x, 0.8, 0.8), (0.2, 1.2, 1.6)) for x in (-5.4, -1, 3.4)]
    k.box("SignBox", (6.0, 1.55, 5.4), (2.6, 0.3, 4.4), bevel=0.05); k.box("SignFace", (6.0, 1.38, 5.4), (2.3, 0.05, 4.0)); k.anchor("poster", (6.0, 1.33, 5.4), (2.3, 0.1, 4.0))
    k.cyl("Steel", (-9.4, -1.6, 0), (-9.4, -1.6, 8.4), 0.13, segs=10); k.cyl("SignWhite", (-9.4, -1.72, 8.0), (-9.4, -1.48, 8.0), 1.15, segs=32); k.cyl("BusBlue", (-9.4, -1.75, 8.0), (-9.4, -1.45, 8.0), 0.8, segs=32); k.box("SignWhite", (-9.4, -1.6, 5.0), (1.7, 0.14, 2.6), bevel=0.03); k.cyl("Kerb", (-9.4, -1.6, 0), (-9.4, -1.6, 0.5), 0.9, segs=20)
    k.col((0, 1.8, 4.6), (15.4, 0.6, 9.2)); k.col((0, 0.3, 9.3), (16.4, 5, 0.5)); k.col((-1, 0.8, 1.0), (11, 1.5, 2.0))
def s_light(k):
    """traffic light, lying lamps like in the real thing, dead"""
    k.cyl("Steel", (0, 0, 0), (0, 0, 17.5), 0.36, segs=14, r2=0.26); k.cyl("Steel", (0, 0, 0), (0, 0, 0.6), 0.7, segs=14); k.cyl("Steel", (0, 0, 16.2), (0, -11.5, 17.0), 0.18, segs=10); k.cyl("Steel", (0, 0, 14.4), (0, -5, 16.4), 0.1, segs=8)
    k.push(T(0, -9.6, 16.0)); k.push(Rz(90)); k.box("Steel", (0, 0, 0), (4.4, 0.7, 1.5), bevel=0.2, segs=2)
    for x, g in ((-1.4, "LensG"), (0, "LensY"), (1.4, "LensR")): k.cyl(g, (x, -0.34, 0), (x, -0.4, 0), 0.54, segs=24); k.cyl("Dark", (x, -0.3, 0), (x, -0.95, 0.1), 0.64, segs=20, cap=False)
    k.pop(); k.pop(); k.push(T(0.75, 0, 9.4)); k.box("Steel", (0, 0, 0), (0.9, 0.9, 2.2), bevel=0.1); k.box("LensR", (0.47, 0, 0.55), (0.05, 0.7, 0.8)); k.box("LensG", (0.47, 0, -0.5), (0.05, 0.7, 0.8)); k.pop(); k.box("CrateY", (0, -0.55, 4.0), (0.7, 0.5, 1.1), bevel=0.08); k.col((0, 0, 8.7), (0.9, 0.9, 17.5))
def s_sign(k):
    k.cyl("Steel", (0, 0, 0), (0, 0, 9.6), 0.13, segs=10); b = [(0, -1.35), (1.45, 1.1), (-1.45, 1.1)]
    k.push(T(0, -0.16, 8.4)); k.prism("PostRed", b, 'y', -0.05, 0.05); k.prism("SignWhite", [(x * 0.86, z * 0.86 + 0.02) for x, z in b], 'y', -0.07, -0.05); k.prism("PostRed", [(x * 0.76, z * 0.76 + 0.03) for x, z in b], 'y', -0.09, -0.07); k.box("SignWhite", (0, -0.1, 0.45), (1.3, 0.02, 0.42)); k.pop()
    k.box("BusBlue", (0, -0.14, 5.9), (1.7, 0.08, 1.7), bevel=0.02); k.box("SignWhite", (0, -0.2, 5.9), (0.3, 0.02, 1.1)); k.box("SignWhite", (0, -0.2, 4.7), (1.7, 0.05, 0.5)); k.col((0, 0, 4.8), (0.6, 0.6, 9.6))
def s_fence(k):
    for x in (-3.9, 0, 3.9): k.cyl("SignWhite", (x, 0, 0), (x, 0, 3.3), 0.16, segs=10); k.cyl("Dark", (x, 0, 0), (x, 0, 0.12), 0.3, segs=12)
    for z in (3.2, 2.1, 1.0): k.cyl("SignWhite", (-3.9, 0, z), (3.9, 0, z), 0.12, segs=8)
    k.col((0, 0, 1.7), (8.2, 0.5, 3.4))
def s_bins(k):
    for i, g in enumerate(("Accent2", "BusBlue", "Steel")):
        x = -2.3 + i * 2.3; k.box(g, (x, 0, 1.9), (2.0, 1.9, 3.8), bevel=0.14, segs=2); k.box("Dark", (x, -0.96, 3.0), (0.9, 0.05, 0.9) if i else (1.2, 0.05, 0.5)); k.box("SignWhite", (x, -0.97, 2.0), (1.1, 0.04, 0.7)); k.box("Steel", (x, 0, 3.86), (2.1, 2.0, 0.16), bevel=0.04)
    for _ in range(16): k.push(T(k.rnd.uniform(-4, 4), k.rnd.uniform(-3, 0.4), 0.18) @ Rz(k.rnd.uniform(0, 180)) @ Rx(90)); k.cyl(k.rnd.choice(["Chrome", "GoodsRed", "GoodsGreen", "GoodsBlue"]), (0, 0, -0.3), (0, 0, 0.3), 0.16, segs=10); k.pop()
    k.col((0, 0, 2), (6.8, 2, 4))
def s_dump(k):
    k.prism("Accent2", [(-2.6, 0.9), (2.4, 0.9), (2.8, 4.8), (-3.0, 4.2)], 'x', -4.2, 4.2); [k.box("Accent2", (x, 0, 2.6), (0.22, 5.0, 3.2)) for x in (-4.25, -1.4, 1.4, 4.25)]; k.push(T(0, 2.7, 4.8) @ Rx(-62)); k.box("Dark", (0, -2.7, 0), (8.3, 5.4, 0.2), bevel=0.05); k.pop()
    for x in (-3.6, 3.6):
        for y in (-1.9, 1.9): k.cyl("Rubber", (x - 0.25, y, 0.45), (x + 0.25, y, 0.45), 0.45, segs=14)
    k.box("Dark", (0, 0, 4.2), (8.0, 4.8, 0.2)); [k.sphere("Dark", (k.rnd.uniform(-3, 3), k.rnd.uniform(-1.4, 1.4), 4.6), k.rnd.uniform(0.8, 1.2), sub=2, sz=0.8) for _ in range(6)]; k.col((0, 0, 2.4), (8.6, 5.6, 4.8))
def s_aframe(k):
    for s in (-1, 1): k.push(T(0, s * 0.8, 2.1) @ Rx(s * 13)); k.box("Wood", (0, 0, 0), (2.8, 0.2, 4.3), bevel=0.05); k.box("CarDark", (0, s * 0.12, 0.1), (2.3, 0.04, 3.5)); k.pop()
    k.anchor("board", (0, -1.0, 2.2), (2.2, 0.1, 3.2)); k.col((0, 0, 2.1), (2.8, 2.4, 4.2))
def s_crates(k):
    for (x, y, n) in ((-1.2, 0, 4), (1.3, 0.1, 3), (0.1, -2.0, 2)):
        for i in range(n):
            k.push(T(x, y, i * 1.35) @ Rz(k.rnd.uniform(-7, 7))); g = "CrateY" if (i + n) % 2 else "PostRed"
            for s in (-1, 1): k.box(g, (0, s * 0.75, 0.65), (2.2, 0.14, 1.3), bevel=0.03); k.box(g, (s * 1.05, 0, 0.65), (0.14, 1.6, 1.3), bevel=0.03)
            k.box(g, (0, 0, 0.08), (2.1, 1.5, 0.12)); [k.cyl("Wood", (-0.75 + a * 0.5, -0.45 + b * 0.45, 0.1), (-0.75 + a * 0.5, -0.45 + b * 0.45, 1.25), 0.17, segs=8) for a in range(4) for b in range(3) if k.rnd.random() < 0.7]; k.pop()
    k.col((0, -0.6, 2.2), (5, 4, 4.4))
def s_gas(k):
    for x in (-1.0, 1.0): k.cyl("GasGrey", (x, 0, 0.3), (x, 0, 4.4), 0.8, segs=22); k.sphere("GasGrey", (x, 0, 4.4), 0.8, sub=3, sz=0.55); k.cyl("Steel", (x, 0, 4.8), (x, 0, 5.4), 0.2, segs=10); k.cyl("GasGrey", (x, 0, 4.9), (x, 0, 5.5), 0.5, segs=16, cap=False); k.cyl("GasGrey", (x, 0, 0), (x, 0, 0.4), 0.7, segs=18); k.cyl("Wire", (x, -0.2, 5.2), (0, 0.7, 5.9), 0.07, segs=6); k.cyl("Accent", (x, 0, 2.4), (x, 0, 2.9), 0.81, segs=22)
    k.box("Steel", (0, 0.95, 3.0), (3.4, 0.12, 0.2)); k.box("AC", (0, 0.9, 6.0), (1.3, 0.6, 1.0), bevel=0.06); k.col((0, 0, 2.7), (3.6, 1.7, 5.4))
def s_pots(k):
    r = k.rnd
    for i in range(7):
        x, y, s = -3.4 + i * 1.15, r.uniform(-0.4, 0.4), r.uniform(0.7, 1.15); g = r.choice(["Terracotta", "Terracotta", "SignWhite", "Kerb"]); k.cyl(g, (x, y, 0), (x, y, 1.0 * s), 0.36 * s, segs=14, r2=0.55 * s); k.cyl(g, (x, y, 0.9 * s), (x, y, 1.08 * s), 0.62 * s, segs=14); k.cyl("Mud", (x, y, 0.95 * s), (x, y, 1.02 * s), 0.5 * s, segs=12)
        for _ in range(16): a = r.uniform(0, 360); k.push(T(x, y, 1.0 * s) @ Rz(a) @ Rx(r.uniform(5, 48))); h = r.uniform(0.7, 1.9) * s; k.prism("Leafs", [(-0.03, 0), (0.03, 0), (0.17, h * 0.55), (0, h), (-0.17, h * 0.55)], 'y', 0, 0.015); k.pop()
    k.col((0, 0, 0.6), (8.4, 1.4, 1.2))
def case_(k, g, s): k.box(g, (0, 0, s[2] / 2 + 0.18), s, bevel=0.18, segs=2); [k.box("Dark", (0, -s[1] / 2 - 0.02, 0.5 + q * s[2] * 0.22), (s[0] * 0.8, 0.05, 0.06)) for q in range(4)]; [k.cyl("Rubber", (x, y, 0.1), (x + 0.12, y, 0.1), 0.14, segs=8) for x in (-s[0] * 0.38, s[0] * 0.3) for y in (-s[1] * 0.3, s[1] * 0.3)]; [k.cyl("Steel", (x, s[1] * 0.3, s[2]), (x, s[1] * 0.3, s[2] + 1.3), 0.05, segs=6) for x in (-0.4, 0.4)]; k.cyl("Rubber", (-0.45, s[1] * 0.3, s[2] + 1.3), (0.45, s[1] * 0.3, s[2] + 1.3), 0.08, segs=6)
def s_bags(k):
    k.push(T(-2.4, 0.3, 0) @ Rz(14)); case_(k, "BagA", (1.9, 1.0, 2.8)); k.pop(); k.push(T(0.5, -0.8, 0.5) @ Rz(60) @ Rx(88)); case_(k, "BagB", (1.7, 0.9, 2.4)); k.pop(); k.push(T(2.8, 0.9, 0) @ Rz(-32)); case_(k, "BagC", (1.5, 0.9, 2.1)); k.pop(); k.push(T(1.9, -2.1, 0)); k.box("BagC", (0, 0, 0.7), (2.6, 1.3, 1.3), bevel=0.4, segs=3); k.cyl("BagC", (-0.7, 0, 1.3), (0.7, 0, 1.6), 0.08, segs=6); k.pop()
    for _ in range(14): k.push(T(k.rnd.uniform(-2, 3), k.rnd.uniform(-3.4, 0.5), 0.1) @ Rz(k.rnd.uniform(0, 360))); k.box(k.rnd.choice(["Blanket", "Mattress", "BagA", "Curtain", "Paper"]), (0, 0, 0), (k.rnd.uniform(0.7, 1.7), k.rnd.uniform(0.5, 1.2), 0.12), bevel=0.05, segs=2); k.pop()
    k.col((-1.2, 0, 1.0), (4.6, 2.2, 2.0))
def s_stroller(k):
    for x in (-0.8, 0.8):
        for y in (-1.3, 1.2): ringwheel(k, (x, y, 0.5), 0.42, 0.08, spokes=8)
        k.cyl("Steel", (x, -1.3, 0.5), (x, 1.3, 3.6), 0.06, segs=8); k.cyl("Steel", (x, 1.2, 0.5), (x, -0.3, 2.4), 0.06, segs=8)
    k.cyl("Rubber", (-0.8, 1.35, 3.65), (0.8, 1.35, 3.65), 0.09, segs=8); k.push(T(0, -0.1, 1.7) @ Rx(18)); k.box("BagA", (0, 0, 0), (1.5, 1.7, 0.2), bevel=0.08); k.box("BagA", (0, 0.85, 0.9), (1.5, 0.2, 1.9), bevel=0.08); k.pop()
    P = [(math.cos(a) * 1.25, 0.6 - math.sin(a) * 0.0) for a in (0,)]; [k.push(T(0, 0.7, 2.8) @ Rx(20 + q * 26)) or k.box("BagA", (0, -0.55, 0.95), (1.6, 1.0, 0.07), bevel=0.02) or k.pop() for q in range(3)]; k.col((0, 0, 1.6), (1.9, 3.0, 3.2))
def s_kiosk(k):
    k.box("PhoneGreen", (0, 0.6, 2.1), (9, 4.6, 4.2), bevel=0.08); k.box("Steel", (0, 0.6, 9.2), (10.4, 7.0, 0.5), bevel=0.08); [k.box("Steel", (x, y, 6.6), (0.3, 0.3, 5)) for x in (-4.3, 4.3) for y in (-1.5, 2.7)]; k.box("PhoneGreen", (0, 2.8, 6.6), (9, 0.2, 4.8)); k.box("SignBox", (0, -2.7, 8.6), (10, 0.4, 1.5), bevel=0.05); k.box("SignFace", (0, -2.92, 8.6), (9.6, 0.05, 1.2)); k.anchor("sign", (0, -3.0, 8.6), (9.6, 0.1, 1.2)); k.box("Trim", (0, -1.2, 4.3), (9.2, 2.6, 0.2), bevel=0.05)
    goods_row(k, -4.2, 4.2, -1.6, 4.4, 0.7, 0.9, 0.8); goods_row(k, -4.2, 4.2, -0.6, 4.4, 0.7, 1.4, 0.7); [k.box("ShelfSteel", (0, 2.3, z), (8.8, 1.0, 0.1)) or goods_row(k, -4.2, 4.2, 2.3, z + 0.05, 0.7, 0.9, 0.7) for z in (5.4, 6.6, 7.8)]
    for i in range(7): k.push(T(-3.9 + i * 1.3, -1.78, 2.6) @ Rx(-12)); k.box("Paper", (0, 0, 0), (1.0, 0.05, 1.5)); k.pop()
    k.col((0, 0.6, 2.1), (9, 4.6, 4.4)); k.col((0, 2.8, 6.6), (9, 0.4, 5)); k.col((0, 0.6, 9.2), (10.4, 7, 0.5))
for n, s_, f in (("Bikes", 401, s_bikes), ("Bike", 402, s_bike), ("Scooter", 403, s_scooter), ("PostBox", 404, s_post), ("Phone", 405, s_phone), ("BusStop", 406, s_bus), ("TrafficLight", 407, s_light), ("Sign", 408, s_sign), ("Fence", 409, s_fence), ("Bins", 410, s_bins), ("Dumpster", 411, s_dump), ("Board", 412, s_aframe),
                 ("Crates", 413, s_crates), ("Gas", 414, s_gas), ("Pots", 415, s_pots), ("Bags", 416, s_bags), ("Stroller", 417, s_stroller), ("Kiosk", 418, s_kiosk)): TS("TS_" + n, s_, f)
