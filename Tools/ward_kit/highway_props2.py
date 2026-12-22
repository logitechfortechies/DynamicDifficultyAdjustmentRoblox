# highway_props2.py - tunnel with portal, helicopter pad, sound wall, billboard, toll gate (Dec 22 2026)
#   blender -b --factory-startup -P highway_props2.py -- all
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
_n = __name__; __name__ = "lib"
exec(compile(open(os.path.join(HERE, "highway_props.py"), encoding="utf-8").read(), "highway_props.py", "exec"), globals())
__name__ = _n
PIECES = {}


def tube_y(k, g, outline, y0, y1, cuts=1):
    """open strip (x, z) swept along y, given as a closed thin outline"""
    tmp = bmesh.new(); rings = []
    for i in range(cuts + 1):
        y = y0 + (y1 - y0) * i / cuts; rings.append([tmp.verts.new((x, y, z)) for x, z in outline])
    n = len(outline)
    for a, b in zip(rings, rings[1:]):
        for i in range(n): tmp.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    for r in (rings[0], rings[-1]):
        for i in range(n // 2 - 1): tmp.faces.new((r[i], r[i + 1], r[n - 2 - i], r[n - 1 - i]))
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces); k.merge(g, tmp)


def arch_pts(hw, h0, h, n=20):
    """straight wall to h0, then half ellipse up to h"""
    return [(-hw, 0)] + [(-hw * math.cos(math.pi * i / n), h0 + (h - h0) * math.sin(math.pi * i / n)) for i in range(n + 1)] + [(hw, 0)]


def tunnel():
    k = Kit("HK_Tunnel", 21)
    L, hw, h0, h = 92.0, 29.0, 13.0, 25.0
    y0, y1 = -L / 2, L / 2
    inn = arch_pts(hw, h0, h); out = arch_pts(hw + 2.2, h0, h + 2.2)
    tube_y(k, "Concrete", inn + list(reversed(out)), y0, y1, 8)
    # tiled walls up to 9, painted band, ribs every 11.5
    for s in (-1, 1):
        k.box("InTile", (s * (hw - 0.12), 0, 5.2), (0.24, L, 8.0)); k.box("Accent2", (s * (hw - 0.14), 0, 9.5), (0.26, L, 0.5))
        k.box("Concrete", (s * (hw - 1.9), 0, 0.5), (3.8, L, 1.0), bevel=0.08); k.box("Hazard", (s * (hw - 3.82), 0, 0.6), (0.06, L, 0.5)); k.col((s * (hw - 1.9), 0, 0.5), (3.8, L, 1.0))
        k.col((s * (hw + 0.8), 0, 9), (2.0, L, 18)); k.push(T(s * 21.5, 0, 22.4) @ Ry(s * 38)); k.col((0, 0, 1), (20, L, 2)); k.pop()
        for i in range(12): # lamps, dead; two of them hang
            y = y0 + 5 + i * (L - 10) / 11
            k.push(T(s * 15.5, y, 23.2) @ Ry(s * (28 if k.rnd.random() < 0.85 else 62))); k.box("Steel", (0, 0, 0), (1.8, 3.4, 0.4), bevel=0.06); k.box("LampFace" if i % 4 == 0 else "LampOff", (0, 0, -0.24), (1.3, 3.0, 0.12)); k.pop()
            if i % 4 == 0 and s > 0: k.anchor("light", (s * 13, y, 21))
        k.cyl("Pipe", (s * (hw - 0.7), y0 + 1, 11.2), (s * (hw - 0.7), y1 - 1, 11.2), 0.35, segs=10); k.cyl("Rail", (s * (hw - 0.5), y0 + 1, 12.2), (s * (hw - 0.5), y1 - 1, 12.2), 0.16, segs=8)
        for y in (-24, 22): # emergency cabinets
            k.box("TailRed", (s * (hw - 0.6), y, 5), (0.9, 3.0, 4.2), bevel=0.08); k.box("Glass", (s * (hw - 1.08), y, 5.6), (0.06, 2.2, 2.2)); k.box("SignGreen", (s * (hw - 0.4), y + 6, 7.4), (0.3, 4.0, 1.6), bevel=0.05); k.box("Paper", (s * (hw - 0.57), y + 6, 7.4), (0.03, 3.4, 1.1))
    k.col((0, 0, h + 1.2), (34, L, 2.4))
    ribs = arch_pts(hw - 0.05, h0, h - 0.05); ribi = arch_pts(hw - 0.6, h0, h - 0.6)
    for i in range(9): tube_y(k, "Concrete", ribi + list(reversed(ribs)), y0 + 2 + i * 11 - 0.4, y0 + 2 + i * 11 + 0.4)
    for y in (-22, 20): # jet fans
        for x in (-6.5, 6.5):
            k.cyl("Steel", (x, y - 4, 21.2), (x, y + 4, 21.2), 1.9, segs=26, cap=False); k.cyl("Steel", (x, y - 4, 21.2), (x, y + 4, 21.2), 1.7, segs=26, cap=False); k.cyl("Dark", (x, y - 0.4, 21.2), (x, y + 0.4, 21.2), 0.6, segs=14)
            for a in range(7): k.push(T(x, y, 21.2) @ Ry(a * 51.4) @ T(0, 0, 1.1) @ Rz(35)); k.box("Steel", (0, 0, 0), (0.7, 0.08, 1.3)); k.pop()
            for q in (-3, 3): k.box("Steel", (x, y + q, 23.6), (0.3, 0.3, 1.6))
    # portal face (front) with wings and cornice; the arch is cut out as strips
    W, H = 118.0, 40.0
    pts = arch_pts(hw, h0, h, 24)[1:-1]
    for a, b in zip(pts, pts[1:]): k.prism("Block", [(a[0], a[1]), (b[0], b[1]), (b[0], H), (a[0], H)], 'y', y0 - 2.5, y0 + 1)
    for s in (-1, 1):
        k.box("Block", (s * (W / 2 + hw) / 2, y0 - 0.75, H / 2), (W / 2 - hw, 3.5, H)); k.col((s * (W / 2 + hw) / 2, y0 - 0.75, H / 2), (W / 2 - hw, 3.5, H))
        k.box("Concrete", (s * (hw + 3.4), y0 - 3.2, 20), (4.4, 3.4, 40), bevel=0.3, segs=2); k.col((s * (hw + 3.4), y0 - 3.2, 20), (4.4, 3.4, 40))
        k.push(T(s * W / 2, y0, 0) @ Rz(-s * 26)); k.box("Block", (s * 14, 0, 13), (30, 3, 26)); k.box("Concrete", (s * 14, 0, 26.4), (30.6, 4, 1.0), bevel=0.15); k.col((s * 14, 0, 13), (30, 3, 26)); k.pop()
        k.box("Hazard", (s * (hw - 0.4), y0 - 2.7, 6), (1.6, 0.2, 12))
    k.box("Concrete", (0, y0 - 1.6, H + 0.8), (W + 3, 6, 1.8), bevel=0.25, segs=2); k.col((0, y0 - 0.75, 33), (W, 3.5, 15))
    voi = arch_pts(hw, h0, h, 24); voo = arch_pts(hw + 2.6, h0, h + 2.6, 24); tube_y(k, "Concrete", voi + list(reversed(voo)), y0 - 3.1, y0 - 2.3)
    k.box("Concrete", (0, y0 - 3.2, 33.2), (30, 1.0, 6.4), bevel=0.2, segs=2); k.anchor("sign", (0, y0 - 3.78, 33.2), (28, 0.1, 5.0))
    return k


def helipad():
    k = Kit("HK_Helipad", 22)
    R = 22.0
    k.prism("Concrete", [(-R - 1.6, 0), (R + 1.6, 0), (R, 0.7), (-R, 0.7)], 'y', -R, R)
    for s in (-1, 1): k.prism("Concrete", [(s * R, 0), (s * (R + 1.6), 0), (s * R, 0.7)], 'x', -R, R)
    k.col((0, 0, 0.35), (2 * R, 2 * R, 0.7))
    for s in (-1, 1):
        k.push(T(s * (R + 0.7), 0, 0.28) @ Ry(s * 24)); k.col((0, 0, 0), (2.2, 2 * R, 0.3)); k.pop(); k.push(T(0, s * (R + 0.7), 0.28) @ Rx(-s * 24)); k.col((0, 0, 0), (2 * R, 2.2, 0.3)); k.pop()
        for q in (-1, 1): k.box("LineWhite", (s * (R - 1.4), 0, 0.72), (0.8, 2 * R - 2.4, 0.05)); k.box("LineWhite", (0, s * (R - 1.4), 0.72), (2 * R - 2.4, 0.8, 0.05))
        k.box("Hazard", (s * 5.4, 0, 0.73), (2.4, 17, 0.05))
    k.box("Hazard", (0, 0, 0.73), (8.6, 2.6, 0.05))
    n = 56
    for i in range(n):
        if i % 14 in (3,) or k.rnd.random() < 0.04: continue
        a, b = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
        k.prism("LineWhite", [(15.2 * math.cos(a), 15.2 * math.sin(a)), (16.6 * math.cos(a), 16.6 * math.sin(a)), (16.6 * math.cos(b), 16.6 * math.sin(b)), (15.2 * math.cos(b), 15.2 * math.sin(b))], 'z', 0.7, 0.745)
    for i in range(12):
        t = i / 12 * 4; side, f = int(t), (t % 1) * 2 - 1 + 1 / 3
        p = [(f * R * 0.9, -R + 0.5), (R - 0.5, f * R * 0.9), (-f * R * 0.9, R - 0.5), (-R + 0.5, -f * R * 0.9)][side]
        k.cyl("Steel", (p[0], p[1], 0.7), (p[0], p[1], 0.95), 0.42, segs=14); k.cyl("Reflector", (p[0], p[1], 0.95), (p[0], p[1], 1.3), 0.3, segs=14, r2=0.18)
    # wind sock on a mast, fire box, fuel hose stand
    k.cyl("RailPost", (R + 4, -R + 3, 0), (R + 4, -R + 3, 15), 0.2, segs=10, r2=0.13); k.box("Concrete", (R + 4, -R + 3, 0.4), (2, 2, 0.8), bevel=0.1)
    for i in range(5): r0, r1 = 1.0 - i * 0.13, 0.87 - i * 0.13; k.cyl("TailRed" if i % 2 == 0 else "Paper", (R + 4 + 0.4 + i * 1.3, -R + 3, 14.4 - i * 0.35), (R + 4 + 1.7 + i * 1.3, -R + 3, 14.05 - i * 0.35), r0, segs=16, r2=r1, cap=False)
    k.box("TailRed", (R + 3.6, 4, 2.2), (2.2, 3.0, 4.4), bevel=0.12, segs=2); k.box("Glass", (R + 2.46, 4, 2.8), (0.06, 2.0, 2.2)); k.col((R + 3.6, 4, 2.2), (2.2, 3, 4.4))
    k.anchor("light", (0, 0, 12))
    return k


def soundwall():
    k = Kit("HK_SoundWall", 23)
    L = 24.0
    extrude_x(k, "Concrete", [(-0.8, 0), (-0.55, 3.2), (0.55, 3.2), (0.8, 0)], -L / 2, L / 2, 1)
    for i in range(4):
        x = -9 + i * 6
        for s in (-1, 1): k.box("RailPost", (x + 3 * s, 0, 8.6), (0.12, 1.0, 11.0)) if False else None
        k.box("RailPost", (x - 3, 0, 8.7), (0.14, 0.9, 11)); k.box("RailPost", (x - 3, -0.42, 8.7), (0.7, 0.12, 11)); k.box("RailPost", (x - 3, 0.42, 8.7), (0.7, 0.12, 11))
        for q in range(2): # lower metal cassettes
            k.box("Accent2", (x, 0, 4.4 + q * 2.2), (5.7, 0.5, 2.1), bevel=0.08)
            for z in range(4): k.box("Dark", (x, -0.26, 3.75 + q * 2.2 + z * 0.42), (5.2, 0.05, 0.14))
        if i != 1: k.box("Glass", (x, 0, 10.8), (5.7, 0.14, 6.0)); k.box("RailPost", (x, 0, 7.75), (5.7, 0.4, 0.3)); k.box("RailPost", (x, 0, 13.9), (5.7, 0.4, 0.3))
        else: k.box("RailPost", (x, 0, 7.75), (5.7, 0.4, 0.3))
    k.box("RailPost", (L / 2, 0, 8.7), (0.14, 0.9, 11)); k.col((0, 0, 7), (L, 1.4, 14))
    return k


def billboard():
    k = Kit("HK_Billboard", 24)
    for x in (-13, 13):
        k.box("Concrete", (x, 0, 0.6), (4, 5, 1.2), bevel=0.15); k.cyl("RustDeep", (x, 0, 1), (x, 0, 34), 0.75, segs=16); k.push(T(x, 3.4, 9) @ Rx(-22)); k.cyl("RustDeep", (0, 0, -9.5), (0, 0, 9.5), 0.32, segs=8); k.pop(); k.col((x, 0, 9), (1.6, 1.6, 18))
    k.box("Siding", (0, -1.2, 27), (42, 1.0, 16)); k.box("RustDeep", (0, -1.2, 35.2), (43, 1.4, 0.7), bevel=0.08); k.box("RustDeep", (0, -1.2, 18.8), (43, 1.4, 0.7), bevel=0.08)
    for s in (-1, 1): k.box("RustDeep", (s * 21.2, -1.2, 27), (0.7, 1.4, 16.6), bevel=0.08)
    k.box("Steel", (0, -3.4, 17.6), (42, 3, 0.2)); railing(k, (-21, -4.8), (21, -4.8), 17.7, 3.0, collide=False)
    for i in range(6): x = -17.5 + i * 7; k.cyl("Steel", (x, -1.6, 35.4), (x, -6.0, 36.4), 0.1, segs=6); k.box("LampOff", (x, -6.2, 36.2), (2.2, 0.7, 0.5), bevel=0.1)
    k.anchor("sign", (0, -1.78, 27), (41, 0.1, 15.4)); k.col((0, -1.2, 27), (43, 1.6, 17))
    return k


def tollgate():
    """four lanes under one roof: booths stand between the lanes (15 clear each)"""
    k = Kit("HK_TollGate", 25)
    zt = 19.0
    for x in (-26, -8.7, 8.7, 26):
        k.box("Concrete", (x, 0, 0.35), (4.2, 34, 0.7), bevel=0.15, segs=2); k.col((x, 0, 0.35), (4.2, 34, 0.7))
        k.cyl("Hazard", (x, -16, 0.7), (x, -16, 4.2), 0.8, segs=18); k.col((x, -16, 2), (1.6, 1.6, 4))
        for y in (-9, 9): k.box("Concrete", (x, y, zt / 2), (1.8, 1.8, zt), bevel=0.12); k.col((x, y, zt / 2), (1.8, 1.8, zt))
        # booth
        k.box("Siding", (x, 0, 2.4), (3.8, 8, 3.4), bevel=0.05); k.box("Steel", (x, 0, 11.2), (4.2, 8.6, 0.6), bevel=0.1); k.col((x, 0, 2.4), (3.8, 8, 3.4)); k.col((x, 0, 11.2), (4.2, 8.6, 0.6))
        for sx in (-1, 1):
            for sy in (-1, 1): k.box("Steel", (x + sx * 1.8, sy * 3.9, 7.5), (0.24, 0.24, 7))
            if k.rnd.random() < 0.6: k.box("Glass", (x + sx * 1.8, 0, 7.5), (0.08, 7.6, 6.6)); k.col((x + sx * 1.8, 0, 7.5), (0.3, 7.8, 6.8))
        k.box("Dark", (x, 1.5, 4.6), (1.6, 1.2, 1.0), bevel=0.06)
        k.box("Steel", (x + 2.4, -4.8, 3.2), (0.9, 0.9, 2.6), bevel=0.08); k.push(T(x + 2.4, -4.8, 4.2) @ Ry(-k.rnd.choice([4, 62, 78])))
        for i in range(6): k.box("Hazard" if i % 2 == 0 else "Paper", (1.2 + i * 1.7, 0, 0), (1.7, 0.18, 0.5))
        k.pop()
    slab(k, 72, 26, zt + 1.8, 1.8, "Concrete"); k.box("Accent2", (0, -13.1, zt + 1.2), (73, 0.6, 3.6), bevel=0.1); k.box("Accent2", (0, 13.1, zt + 1.2), (73, 0.6, 3.6), bevel=0.1)
    for i in range(10): x = -32 + i * 7.1; k.box("LampOff" if i % 3 else "LampFace", (x, 0, zt - 0.1), (1.2, 6, 0.3), bevel=0.05)
    for x in (-17.4, 0, 17.4): k.box("SignGreen", (x, -13.6, zt + 1.3), (12, 0.4, 3.0), bevel=0.08); k.anchor("sign", (x, -13.84, zt + 1.3), (11.6, 0.1, 2.7)); k.anchor("light", (x, 0, zt - 1.5))
    k.anchor("spawn", (0, 4, 0)); k.anchor("spawn", (-17, -2, 0))
    return k


PIECES.update({"HK_Tunnel": tunnel, "HK_Helipad": helipad, "HK_SoundWall": soundwall, "HK_Billboard": billboard, "HK_TollGate": tollgate})
WK["COLORS"].update({"LineWhite": (0.72, 0.71, 0.66)})
if _n == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["all"]
    build(PIECES, list(PIECES) if argv[0] == "all" else argv, {"HK_Tunnel": [("_b", (0.12, -1.0, 0.08), 0.8, [])]})
