# museum_kit2.py - the second flight line of the Sanctuary (Jan 2 2027): an avenue between the new helicopters and the jets, a forecourt for the trucks
#   blender -b --factory-startup -P museum_kit2.py
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
exec(compile(open(os.path.join(HERE, "museum_kit.py"), encoding="utf-8").read().split("\nPIECES.update({")[0], "museum_kit.py", "exec"), globals())
W, D = 202.0, 118.0
# the game: x = -x here, the noses look to +x here. Stands: (nose x, length, centre y, width)
STANDS = [(90, 66, -34, 46), (90, 66, 34, 46), (18, 76, -34, 48), (18, 76, 34, 48)]
TRUCKS = [(-60, 39, -49, 17), (-60, 39, -25, 17), (-60, 39, 25, 17), (-60, 39, 49, 17)]
def ringlet(k, x, y):
    k.cyl("Dark", (x, y, 0.30), (x, y, 0.318), 0.42, segs=22)
    n = 14; ring = [(x + 0.26 * math.cos(2 * math.pi * j / n), y + 0.26 * math.sin(2 * math.pi * j / n), 0.36) for j in range(n + 1)]
    for a, b in zip(ring, ring[1:]): k.cyl("Steel", a, b, 0.045, segs=7)
def trolley(k, x, y, a=12):
    k.push(T(x, y, 0.3) @ Rz(a))
    for s in (-1, 1): k.cyl("CarDark", (s * 0.92, 0.2, 0.75), (s * 1.2, 0.2, 0.75), 0.75, segs=28); k.cyl("Steel", (s * 1.18, 0.2, 0.75), (s * 1.24, 0.2, 0.75), 0.42, segs=20)
    k.cyl("Steel", (-0.95, 0.2, 0.75), (0.95, 0.2, 0.75), 0.09, segs=10)
    k.cyl("Accent", (0, 0, 0.7), (0, 0, 3.7), 0.82, segs=34); k.sphere("Accent", (0, 0, 3.7), 0.82, sub=3, sz=0.45); k.cyl("Steel", (0, 0, 4.0), (0, 0, 4.4), 0.16, segs=14); k.cyl("Rail", (-0.4, 0, 4.4), (0.4, 0, 4.4), 0.07, segs=10)
    k.box("Trim", (0, -0.83, 2.5), (0.95, 0.05, 0.9), bevel=0.02)
    for s in (-1, 1): k.cyl("Steel", (s * 0.62, 0.62, 0.8), (s * 0.62, 1.25, 4.3), 0.07, segs=10)
    k.cyl("Steel", (-0.62, 1.25, 4.3), (0.62, 1.25, 4.3), 0.08, segs=10)
    for i in range(3):
        R_ = 0.46; k.push(T(0, 0.98, 2.2 + i * 0.13)); n = 18; ring = [(R_ * math.cos(2 * math.pi * j / n), 0.1 * (i - 1), R_ * math.sin(2 * math.pi * j / n)) for j in range(n + 1)]; [k.cyl("CarDark", a, b, 0.075, segs=8) for a, b in zip(ring, ring[1:])]; k.pop()
    k.col((0, 0.2, 2.2), (2.5, 2.2, 4.4)); k.pop()
def ladder(k, x, y, a): # the steps a pilot climbs: two rails, ten treads, hooks at the top, small wheels
    k.push(T(x, y, 0.3) @ Rz(a)); H = 9.3
    for s in (-1, 1):
        k.cyl("Accent", (s * 0.9, -2.3, 0.5), (s * 0.9, 1.5, H), 0.11, segs=12); k.cyl("Accent", (s * 0.9, 1.5, H), (s * 0.9, 2.3, H + 0.1), 0.11, segs=12); k.cyl("CarDark", (s * 0.9, 2.1, H + 0.1), (s * 0.9, 2.5, H + 0.1), 0.17, segs=14)
        k.cyl("Steel", (s * 0.9, 1.25, H - 0.6), (s * 0.9, 2.0, 0.5), 0.09, segs=10); k.cyl("Accent", (s * 0.9, -2.3, 3.3), (s * 0.9, 1.2, H + 2.3), 0.07, segs=10)
        for t in (0.0, 0.5, 1.0): k.cyl("Accent", (s * 0.9, -2.3 + 3.5 * t, 0.5 + (H - 1.2) * t), (s * 0.9, -2.3 + 3.5 * t, 3.3 + (H - 1.0) * t), 0.06, segs=8)
        for yy in (-2.3, 2.0): k.cyl("CarDark", (s * 0.78, yy, 0.42), (s * 1.02, yy, 0.42), 0.42, segs=22); k.cyl("Steel", (s * 0.76, yy, 0.42), (s * 1.04, yy, 0.42), 0.2, segs=14)
    for yy in (-2.3, 2.0): k.cyl("Steel", (-0.9, yy, 0.5), (0.9, yy, 0.5), 0.08, segs=10)
    for i in range(10): q = (i + 0.5) / 10; k.box("Steel", (0, -2.3 + 3.8 * q, 0.5 + (H - 0.5) * q), (1.7, 0.62, 0.09), bevel=0.02); k.box("Trim", (0, -2.59 + 3.8 * q, 0.5 + (H - 0.5) * q), (1.7, 0.06, 0.11))
    k.col((0, 0, H / 2), (2.2, 4.8, H)); k.pop()
def apron2():
    k = Kit("MU_Apron2", 10)
    nx, ny = 14, 8; pw, pd = W / nx, D / ny
    k.box("Dark", (0, 0, 0.05), (W - 0.6, D - 0.6, 0.28))
    for i in range(nx):
        for j in range(ny): k.box("Concrete", (-W / 2 + pw * (i + .5), -D / 2 + pd * (j + .5), 0.02), (pw - 0.12, pd - 0.12, 0.56), bevel=0.05)
    k.col((0, 0, 0.0), (W, D, 0.6))
    z = 0.312
    for nose, L, y, wd in STANDS + TRUCKS:
        h, tail, big = wd / 2, nose - L, wd > 20
        for s in (-1, 1): k.box("Nosing", ((nose + tail) / 2, y + s * h, z), (L, 0.42, 0.024))
        k.box("Nosing", (tail, y, z), (0.42, wd + 0.42, 0.024))
        for s in (-1, 1): k.box("Nosing", (nose, y + s * (h - (3.6 if big else 1.6)), z), (0.42, 7.2 if big else 3.2, 0.024))
        if big:
            k.box("Nosing", ((nose + tail) / 2, y, z), (L - 8, 0.34, 0.024)); k.box("Nosing", (nose - 9, y, z), (0.42, 7, 0.024))
            for x in (nose - 14, nose - 34, nose - 54):
                for s in (-1, 1): ringlet(k, x, y + s * 8.4)
    # the avenue between them: two lines, the hazard ticks beside them, studs in the middle
    for s in (-1, 1):
        k.box("Nosing", (0, s * 9.2, z), (W - 4, 0.42, 0.024))
        for i in range(49): k.push(T(-W / 2 + 5 + i * 4.0, s * 8.1, z) @ Rz(35 * s)); k.box("Trim", (0, 0, 0), (0.45, 1.5, 0.024)); k.pop()
    for i in range(24): x = -W / 2 + 7 + i * 8.2; k.cyl("Steel", (x, 0, 0.30), (x, 0, 0.35), 0.34, segs=20, r2=0.26)
    for x, y, a in ((22, -12.6, 12), (22, 12.6, 190), (-57, -13, 20), (-57, 13, 170)): trolley(k, x, y, a)
    ladder(k, 2.2, -26.2, 180); ladder(k, 2.2, 26.2, 0)      # at the cockpits of the jets, on the side of the avenue
    return k
PIECES.update({"MU_Apron2": apron2})
build(PIECES, ["MU_Apron2"], {"MU_Apron2": [("_top", (0.1, -0.6, 1.0), 0.8, [])]})
