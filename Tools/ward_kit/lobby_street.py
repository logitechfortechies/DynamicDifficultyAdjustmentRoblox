# lobby_street.py - the street from the square to the vehicle hall (Dec 26 2026): asphalt, kerbs, covered gutters, lines, manholes
#   blender -b --factory-startup -P lobby_street.py       world x = -5.15 - bx, world z = 119 + by
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
_s = open(os.path.join(HERE, "highway_kit.py"), encoding="utf-8").read().split("PIECES.update(")[0]
exec(compile(_s, "highway_kit.py", "exec"), globals())
PIECES = {}
X = lambda wx: -(wx + 5.15)
Y = lambda wz: wz - 119.0
Z0, Z1, Z2, Z3, TOP = 39.0, 53.0, 186.0, 194.0, 1.86
def H(wz):
    if wz <= Z0: return 0.10
    if wz < Z1: return 0.10 + (TOP - 0.10) * (wz - Z0) / (Z1 - Z0)
    if wz <= Z2: return TOP
    return TOP + 0.80 * min(1.0, (wz - Z2) / (Z3 - Z2))
def strip(k, g, wx0, wx1, wz0, wz1, up0, up1):
    """a band that follows the road: up0 / up1 = its underside / top over the asphalt"""
    zs = [wz0] + [z for z in (Z0, Z1, Z2, Z3) if wz0 < z < wz1] + [wz1]
    pts = [(Y(z), H(z) + up1) for z in zs] + [(Y(z), H(z) + up0) for z in reversed(zs)]
    a, b = sorted((X(wx0), X(wx1))); k.prism(g, pts, 'x', a, b)
def flat(k, g, wx, wz, sx, sz, up, th=0.03, yaw=0, bevel=0.0): k.push(T(X(wx), Y(wz), H(wz) + up) @ Rz(yaw)); k.box(g, (0, 0, 0), (sx, sz, th), bevel=bevel); k.pop()


def street():
    k = Kit("MU_Street", 31); r = random.Random(4)
    strip(k, "Asphalt", -10.3, 0.7, Z0, Z3, -1.5, 0.0)
    # patches where somebody opened the road
    for wx, wz, sx, sz in ((-7.2, 71, 3.0, 9.0), (-2.4, 118, 2.4, 13.0), (-6.0, 160, 4.2, 5.2)): flat(k, "AsphaltNew", wx, wz, sx, sz, 0.006, 0.02)
    # kerbs in stones of four studs, sidewalk in slabs, a covered gutter along each kerb
    def kerb(wx0, wx1, wz0, wz1, up=0.34):
        z = wz0
        while z < wz1 - 0.01: e = min(wz1, z + 4.0); strip(k, "Trim", wx0, wx1, z + 0.03, e - 0.03, -1.5, up); z = e
    def lids(wx, wz0, wz1):
        z = wz0
        while z < wz1 - 0.5:
            e = min(wz1, z + 2.0); grate = int(z) % 26 == 1
            strip(k, "Steel" if grate else "Concrete", wx - 0.55, wx + 0.55, z + 0.04, e - 0.04, -0.4, 0.045)
            if grate: [strip(k, "Dark", wx - 0.42, wx + 0.42, z + 0.2 + i * 0.28, z + 0.32 + i * 0.28, 0.03, 0.052) for i in range(6)]
            else: [flat(k, "Dark", wx + s * 0.2, e, 0.12, 0.34, 0.05, 0.012) for s in (-1, 1)]
            z = e
    SQ0, SQ1 = 147.0, 185.0                                             # here the street opens to the square
    kerb(-10.9, -10.3, Z0 + 2, SQ0); kerb(-10.9, -10.3, SQ1, Z3 - 1); kerb(0.7, 1.3, Z0 + 2, Z3 - 1); lids(-9.72, Z0 + 1, Z3 - 1); lids(0.12, Z0 + 1, Z3 - 1)
    def slabs(wx0, wx1, wz0, wz1, n):
        strip(k, "Concrete", wx0, wx1, wz0, wz1, -1.5, 0.27); w = (wx1 - wx0) / n; z = wz0
        while z < wz1 - 0.01:
            e = min(wz1, z + 2.6)
            for i in range(n): strip(k, "Tile", wx0 + w * i + 0.03, wx0 + w * (i + 1) - 0.03, z + 0.03, e - 0.03, 0.2, 0.33 + r.uniform(-0.006, 0.006))
            z = e
    slabs(-14.7, -10.9, Z0 + 2, SQ0, 2); slabs(1.3, 3.95, Z0 + 2, Z3 - 1, 1); slabs(-14.7, -10.9, SQ1, Z3 - 1, 2)
    kerb(-15.1, -14.7, Z0 + 2, SQ0, 0.36)
    # the yellow line for blind people, the way every street of this country has it
    z = Z0 + 4
    while z < SQ0 - 2: strip(k, "Hazard", -13.3, -12.3, z, z + 1.9, 0.3, 0.352); [[k.cyl("Hazard", (X(-13.1 + 0.2 * a), Y(z + 0.25 + 0.28 * b), H(z + 0.25 + 0.28 * b) + 0.35), (X(-13.1 + 0.2 * a), Y(z + 0.25 + 0.28 * b), H(z + 0.25 + 0.28 * b) + 0.378), 0.06, segs=6, r2=0.04) for a in range(4)] for b in range(6)] if int(z) % 3 == 0 else [strip(k, "Hazard", -13.15 + 0.24 * a, -13.07 + 0.24 * a, z + 0.15, z + 1.75, 0.34, 0.378) for a in range(4)]; z += 2.0
    # the slope down to the square
    a, b = X(-10.3), X(-17.4)
    k.prism("Block", [(a, TOP - 1.5), (a, TOP + 0.02), (b, 1.02), (b, 0.2)], 'y', Y(SQ0), Y(SQ1))
    # white: edges, middle, the crossing at the square, the stop line at the hall
    for wx in (-8.85, -0.75):
        z = Z0 + 7
        while z < Z3 - 2:
            e = min(z + 11.0, Z3 - 2)
            if not (e > 153.5 and z < 163.5): strip(k, "LineWhite", wx - 0.16, wx + 0.16, z, e, 0.0, 0.022)
            z = e
    z = 64.0
    while z < 146: strip(k, "LineWhite", -4.95, -4.65, z, z + 5.0, 0.0, 0.022); z += 10.0
    for i in range(7): flat(k, "LineWhite", -9.0 + i * 1.4, 158.5, 0.78, 7.6, 0.012, 0.024)
    flat(k, "LineWhite", -4.8, 166.0, 8.0, 0.8, 0.012, 0.024); flat(k, "LineWhite", -4.8, 56.5, 8.0, 0.8, 0.012, 0.024)
    # manholes: iron, a ring, a pattern
    for wx, wz in ((-3.2, 88), (-6.6, 134), (-3.4, 175)):
        c = (X(wx), Y(wz)); h = H(wz)
        k.cyl("Trim", (c[0], c[1], h - 0.2), (c[0], c[1], h + 0.016), 1.42, segs=40); k.cyl("Dark", (c[0], c[1], h - 0.2), (c[0], c[1], h + 0.024), 1.24, segs=40); k.cyl("Pipe", (c[0], c[1], h), (c[0], c[1], h + 0.04), 1.17, segs=40)
        for q in range(3):
            for a in range(8 + 6 * q): t = 2 * math.pi * a / (8 + 6 * q) + q * 0.2; R_ = 0.36 + q * 0.31; k.push(T(c[0] + R_ * math.cos(t), c[1] + R_ * math.sin(t), h + 0.048) @ Rz(math.degrees(t))); k.box("Dark", (0, 0, 0), (0.18, 0.1, 0.02)); k.pop()
    # bollards at the square, a red one for the fire main
    for i in range(6):
        wz = 149.5 + i * 6.6
        if 153 < wz < 165: continue
        x, y = X(-11.4), Y(wz); g = TOP - 0.12
        k.cyl("Dark", (x, y, g), (x, y, g + 0.18), 0.36, segs=22); k.cyl("Steel", (x, y, g), (x, y, g + 2.7), 0.2, segs=22); k.sphere("Steel", (x, y, g + 2.7), 0.2, sub=2); k.cyl("Reflector", (x, y, g + 2.1), (x, y, g + 2.36), 0.208, segs=22); k.col((x, y, g + 1.4), (0.5, 0.5, 2.8))
    x, y = X(2.9), Y(143); g = TOP + 0.32
    k.cyl("Accent", (x, y, g), (x, y, g + 2.5), 0.36, segs=26); k.sphere("Accent", (x, y, g + 2.5), 0.4, sub=3, sz=0.7); k.cyl("Accent", (x, y, g), (x, y, g + 0.22), 0.56, segs=26); k.cyl("Accent", (x - 0.72, y, g + 1.75), (x + 0.72, y, g + 1.75), 0.2, segs=18); k.cyl("Steel", (x + 0.72, y, g + 1.75), (x + 0.86, y, g + 1.75), 0.16, segs=6); k.cyl("Steel", (x, y, g + 2.74), (x, y, g + 2.92), 0.13, segs=5); k.col((x, y, g + 1.4), (1.2, 0.9, 2.9))
    # what you walk on
    def slope(wx0, wx1, za, zb, up):
        c = (X((wx0 + wx1) / 2), Y((za + zb) / 2), (H(za) + H(zb)) / 2 + up); L = math.hypot(zb - za, H(zb) - H(za)); a = math.degrees(math.atan2(H(zb) - H(za), zb - za))
        k.push(T(*c) @ Rx(a)); k.col((0, 0, -0.7), (wx1 - wx0, L, 1.4)); k.pop()
    for za, zb in ((Z0, Z1), (Z1, Z2), (Z2, Z3)): slope(-10.3, 0.7, za, zb, 0.0); slope(0.7, 3.95, za, zb, 0.33)
    slope(-15.1, -10.3, Z0, Z1, 0.33); slope(-15.1, -10.3, Z1, SQ0, 0.33); slope(-15.1, -10.3, SQ1, Z2, 0.33); slope(-15.1, -10.3, Z2, Z3, 0.33)
    L = math.hypot(7.1, TOP - 1.0); an = math.degrees(math.atan2(TOP - 1.0, 7.1))
    k.push(T((a_ := (X(-10.3) + X(-17.4)) / 2), Y((SQ0 + SQ1) / 2), (TOP + 1.0) / 2) @ Ry(an)); k.col((0, 0, -0.5), (L, SQ1 - SQ0, 1.0)); k.pop()
    return k


PIECES.update({"MU_Street": street})
VIEWS = {"MU_Street": [("_a", (0.5, -1.0, 0.55), 0.5, [])]}
if __name__ == "__main__":
    build(PIECES, list(PIECES), VIEWS)
