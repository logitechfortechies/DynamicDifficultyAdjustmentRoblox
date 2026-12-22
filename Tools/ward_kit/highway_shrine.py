# highway_shrine.py - roadside shrine hall you can walk into (Dec 22 2026)
#   blender -b --factory-startup -P highway_shrine.py -- all
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
exec(compile(open(os.path.join(HERE, "highway_lib.py"), encoding="utf-8").read(), "highway_lib.py", "exec"), globals())


def loft_roof(k, g, secs, n=16, th=0.7, lift=2.2):
    """secs = [(half x, half y, z)] from the eaves up; corners sweep up like a temple roof"""
    def ring(hx, hy, z, t, dz):
        pts = []
        for a, b in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
            for i in range(n):
                f = i / n; x, y = a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f
                c = abs(2 * f - 1) ** 3.5
                pts.append((x * hx, y * hy, z + lift * c * (1 - t) ** 2 + dz))
        return pts
    tmp = bmesh.new(); m = len(secs); R0, R1 = [], []
    for j, (hx, hy, z) in enumerate(secs):
        t = j / (m - 1); R0.append([tmp.verts.new(p) for p in ring(hx, hy, z, t, 0)]); R1.append([tmp.verts.new(p) for p in ring(hx * 0.985, hy * 0.985, z, t, -th)])
    N = 4 * n
    for A, B in zip(R0, R0[1:]):
        for i in range(N): tmp.faces.new((A[i], A[(i + 1) % N], B[(i + 1) % N], B[i]))
    for A, B in zip(R1, R1[1:]):
        for i in range(N): tmp.faces.new((B[i], B[(i + 1) % N], A[(i + 1) % N], A[i]))
    for i in range(N): tmp.faces.new((R1[0][i], R1[0][(i + 1) % N], R0[0][(i + 1) % N], R0[0][i]))
    tmp.faces.new(R0[-1])
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces); k.merge(g, tmp)


def shrine():
    k = Kit("HK_Shrine", 77)
    W, D, zb, zd, H = 56.0, 42.0, 1.2, 2.6, 15.0
    # stone base, timber deck all round
    k.box("Concrete", (0, 0, zb / 2), (W + 14, D + 14, zb), bevel=0.2, segs=2); k.col((0, 0, zb / 2), (W + 14, D + 14, zb))
    for i in range(14): k.box("Block", (-W / 2 - 4.5 + i * 5, -D / 2 - 7.06, 0.55), (4.8, 0.14, 1.0), bevel=0.05)
    k.box("Boards", (0, 0, zd - 0.15), (W + 7, D + 7, 0.3)); k.col((0, 0, zd - 0.7), (W + 7, D + 7, 1.4))
    for i in range(17):
        for s in (-1, 1): k.box("Wood", (-W / 2 - 2 + i * 3.75, s * (D / 2 + 3.2), (zb + zd) / 2 - 0.1), (0.6, 0.6, zd - zb - 0.2))
    k.box("Tatami", (0, 1, zd + 0.03), (W - 3, D - 5, 0.06))
    for i in range(9): k.box("Dark", (-W / 2 + 1.5 + i * (W - 3) / 8, 1, zd + 0.07), (0.22, D - 5, 0.03))
    for i in range(1, 5): k.box("Dark", (0, -D / 2 + 3.5 + i * 7.4, zd + 0.07), (W - 3, 0.22, 0.03))
    # front steps: 24 wide
    for i in range(4): k.box("Boards", (0, -D / 2 - 5.4 - i * 1.5 + 1.4, zd - 0.45 - i * 0.62), (24, 1.7, 0.35), bevel=0.05)
    k.push(T(0, -D / 2 - 6.0, 1.15) @ Rx(22)); k.col((0, 0, 0), (24, 8.2, 0.5)); k.pop()
    for s in (-1, 1): k.push(T(s * 12.6, -D / 2 - 6.0, 1.9) @ Rx(22)); k.box("Accent", (0, 0, 0), (0.6, 8.4, 1.0), bevel=0.1); k.pop()
    # lacquered columns
    xs = (-W / 2 + 1, -14, 14, W / 2 - 1)
    for x in xs:
        for y in (-D / 2 + 1, D / 2 - 1):
            k.cyl("Accent", (x, y, zd), (x, y, H), 0.95, segs=22); k.cyl("Concrete", (x, y, zd - 0.1), (x, y, zd + 0.5), 1.4, segs=22, r2=1.1); k.col((x, y, (zd + H) / 2), (1.8, 1.8, H - zd))
            for z in (H - 1.4, H - 0.6): k.box("Accent", (x, y, z), (4.4 - (H - z), 1.0, 0.7), bevel=0.1); k.box("Accent", (x, y, z), (1.0, 4.4 - (H - z), 0.7), bevel=0.1)
    for y in (-D / 2 + 1, D / 2 - 1): k.box("Accent", (0, y, H - 2.6), (W, 0.8, 1.2), bevel=0.08); k.box("Wood", (0, y, H - 0.1), (W + 3, 1.2, 0.8), bevel=0.08)
    for x in (xs[0], xs[-1]): k.box("Accent", (x, 0, H - 2.6), (0.8, D, 1.2), bevel=0.08); k.box("Wood", (x, 0, H - 0.1), (1.2, D + 3, 0.8), bevel=0.08)
    # walls: back whole with two ways out, sides with lattice windows, front open between the inner columns
    k.push(T(0, 0, 0) @ side('back', W - 1, D - 1))
    ds = [(-20, -13, zd, 11), (13, 20, zd, 11)]; wall(k, "Plaster", W - 2, zd, H - 3, 0.7, ds, [], skin="InWall", skirting=False)
    for d in ds: doorframe(k, d[0], d[1], d[2], d[3], 0.7, "Wood")
    k.pop()
    for sd in ('left', 'right'):
        k.push(side(sd, W - 1, D - 1)); ws = [(-15, -5, zd + 3, 10.5), (5, 15, zd + 3, 10.5)]
        wall(k, "Plaster", D - 2, zd, H - 3, 0.7, [(-3.6, 3.6, zd, 11)] if sd == 'left' else [], ws, skin="InWall", skirting=False)
        if sd == 'left': doorframe(k, -3.6, 3.6, zd, 11, 0.7, "Wood")
        for a, b, za, zc in ws:
            k.box("Paper", ((a + b) / 2, 0.35, (za + zc) / 2), (b - a, 0.05, zc - za)); k.col(((a + b) / 2, 0.35, (za + zc) / 2), (b - a, 0.4, zc - za))
            for i in range(9): k.box("Wood", (a + (b - a) * i / 8, 0.25, (za + zc) / 2), (0.18, 0.22, zc - za))
            for i in range(5): k.box("Wood", ((a + b) / 2, 0.24, za + (zc - za) * i / 4), (b - a, 0.2, 0.18))
        k.box("Wood", (0, -0.05, zd + 1.4), (D - 2, 0.2, 2.6)) if sd == 'right' else None
        k.pop()
    for s in (-1, 1): # front: lattice doors, two folded back, one off its rail on the floor
        for j, (cx, yaw, lean) in enumerate(((s * 24.6, 0, 0), (s * 20.6, 0, 0), (s * 14.4, 78 * s, 0))):
            k.push(T(cx, -D / 2 + 1, zd) @ Rz(yaw)); frame_door(k, 4.2 if j < 2 else 4.6); k.pop()
    k.push(T(6, -10, zd + 0.35) @ Rz(24) @ Rx(-88)); frame_door(k, 4.6, solid=False); k.pop()
    # inner room at the back with the altar
    for s in (-1, 1): partition(k, s * 17.5, 8, 19, 0, H - 3.2, g="InWall", t=0.6, z0=zd)
    k.box("Accent", (0, 8, H - 4.2), (16, 0.7, 1.0), bevel=0.08)
    k.box("Wood", (0, 15.5, zd + 0.6), (18, 7, 1.2), bevel=0.08); k.col((0, 15.5, zd + 0.6), (18, 7, 1.2)); k.box("Wood", (0, 16.8, zd + 2.2), (13, 4.0, 2.0), bevel=0.08); k.col((0, 16.8, zd + 1.9), (13, 4.0, 2.6)); k.box("Cloth", (0, 14.74, zd + 2.3), (12.4, 0.08, 1.9))
    k.box("Wood", (0, 17.6, zd + 5.4), (5.0, 2.8, 4.2), bevel=0.08); k.box("Nosing", (0, 16.16, zd + 5.4), (2.0, 0.1, 3.2)); k.prism("Roof", [(-3.6, zd + 7.4), (3.6, zd + 7.4), (0, zd + 9.6)], 'y', 15.4, 19.4); k.cyl("Chrome", (0, 16.0, zd + 5.6), (0, 16.12, zd + 5.6), 0.85, segs=28)
    for s in (-1, 1):
        k.cyl("Paper", (s * 5, 15.6, zd + 3.3), (s * 5, 15.6, zd + 4.8), 0.32, segs=14); k.cyl("Chrome", (s * 3.9, 15.4, zd + 3.2), (s * 3.9, 15.4, zd + 4.6), 0.28, segs=14, r2=0.42); k.box("Wood", (s * 7.6, 12.6, zd + 1.2), (2.6, 1.2, 2.2), bevel=0.06); k.col((s * 7.6, 12.6, zd + 1.2), (2.6, 1.2, 2.2))
        for q in range(5): k.sphere("Rope", (s * 4.9 + (q - 2) * 0.24, 14.9, zd + 3.45), 0.17)
        k.push(T(s * 21, 13, zd)); carton(k, 0, 0, 0, (2.6, 2.4, 2.0), collide=True); k.pop()
        for y in (-12, 2): # hanging lanterns, unlit
            k.cyl("Dark", (s * 9, y, H - 3), (s * 9, y, H - 0.5), 0.05, segs=5); k.cyl("Paper", (s * 9, y, H - 5.6), (s * 9, y, H - 3.2), 0.95, segs=18)
            for z in (H - 5.7, H - 3.1): k.cyl("Dark", (s * 9, y, z - 0.12), (s * 9, y, z + 0.12), 0.75, segs=18)
    # offering box, bell rope, twisted straw rope with paper strips over the way in
    k.box("Wood", (0, -D / 2 + 3.6, zd + 1.5), (7.6, 3.2, 3.0), bevel=0.1); k.col((0, -D / 2 + 3.6, zd + 1.5), (7.6, 3.2, 3.0))
    for i in range(12): k.box("Dark", (-3.3 + i * 0.6, -D / 2 + 3.6, zd + 3.03), (0.34, 2.6, 0.06))
    k.sphere("Nosing", (0, -D / 2 - 0.2, H - 3.6), 0.85, sub=3); k.cyl("Rope", (0, -D / 2 - 0.2, zd + 4.6), (0, -D / 2 - 0.2, H - 4.2), 0.28, segs=10)
    N = 60
    for st in (0, math.pi):
        pr = None
        for i in range(N + 1):
            f = i / N; x = -13 + 26 * f; r = 0.75 * (0.45 + 0.55 * math.sin(math.pi * f)); a = f * 46 + st
            p = Vector((x, -D / 2 - 0.9 + 0.6 * r * math.cos(a), H - 3.4 - 1.5 * math.sin(math.pi * f) + 0.6 * r * math.sin(a)))
            if pr is not None: k.cyl("Rope", pr, p, r * 0.62, segs=9, cap=False)
            pr = p
    for x in (-8, -2.8, 2.8, 8):
        zt = H - 4.7 - 1.5 * math.cos(x / 13 * math.pi / 2)
        for q in range(4): k.push(T(x + (0.35 if q % 2 else -0.1), -D / 2 - 1.5, zt - q * 0.75) @ Rz(k.rnd.uniform(-14, 14))); k.box("Paper", (0, 0, 0), (0.7, 0.03, 0.8)); k.pop()
    # rafters, roof, ridge
    for i in range(36):
        x = -W / 2 - 8 + i * (W + 16) / 35
        for s in (-1, 1): k.push(T(x, s * (D / 2 + 3.4), H - 0.35) @ Rx(-s * 9)); k.box("Wood", (0, 0, 0), (0.5, 12, 0.6)); k.pop()
    for i in range(28):
        y = -D / 2 - 6 + i * (D + 12) / 27
        for s in (-1, 1): k.push(T(s * (W / 2 + 3.6), y, H - 0.35) @ Ry(s * 9)); k.box("Wood", (0, 0, 0), (12, 0.5, 0.6)); k.pop()
    slab(k, W + 2, D + 2, H + 0.9, 0.4, "Boards")
    secs = [(W / 2 + 10, D / 2 + 10, H - 0.5)]
    for t in (0.12, 0.25, 0.4, 0.55, 0.7, 0.85, 1.0): secs.append((W / 2 + 10 - 17 * t, (D / 2 + 10) * (1 - t) + 1.1 * t, H - 0.5 + 15.5 * (0.42 * t + 0.58 * t * t)))
    loft_roof(k, "Roof", secs)
    for s in (-1, 1): # colliders under the roof planes: nobody falls through, bullets stop
        k.push(T(0, s * 19, H + 4.2) @ Rx(-s * 24)); k.col((0, 0, 0), (W + 6, 27, 0.8)); k.pop()
    zr = H + 15.4
    k.box("Roof", (0, 0, zr), (W - 12, 2.2, 1.6), bevel=0.3, segs=2); k.box("Trim", (0, 0, zr + 1.0), (W - 11, 1.2, 0.7), bevel=0.2, segs=2)
    for s in (-1, 1): k.push(T(s * (W / 2 - 6), 0, zr + 1.4) @ Ry(-s * 24)); k.box("Roof", (0, 0, 0), (1.8, 2.8, 3.2), bevel=0.4, segs=2); k.pop(); k.push(T(s * (W / 2 - 11), 0, zr + 3.0)); [k.push(Rx(q * 38)) or k.box("Wood", (0, 0, 1.8), (0.7, 0.7, 7.2)) or k.pop() for q in (-1, 1)]; k.pop()
    debris(k, -22, 22, -14, 6, n=16)
    k.anchor("sign", (0, -D / 2 + 0.52, H - 5.6), (0.1, 0.1, 0.1))
    for a in ((9, -6), (-9, -6), (0, 12)): k.anchor("light", (a[0], a[1], H - 4))
    for x, y, tp in ((-22, 16, "Loot_Safe"), (22, 17, "Loot_Duffel"), (24, -12, "Loot_Relief"), (-24, -14, "Loot_FirstAid")): k.push(T(x, y, zd)); k.anchor("loot", (0, 0, 0), tpl=tp); k.pop()
    for x, y in ((-10, 0), (12, -4), (0, 10), (-20, 12), (20, 12)): k.anchor("spawn", (x, y, zd))
    k.anchor("npc", (9, -13, zd), who="keeper")
    return k


def frame_door(k, w, h=8.6, solid=True):
    for x in (-w / 2, w / 2): k.box("Wood", (x, 0, h / 2), (0.3, 0.3, h))
    for z in (0.15, 2.4, h - 0.15): k.box("Wood", (0, 0, z), (w, 0.28, 0.3))
    k.box("Wood", (0, 0, 1.2), (w, 0.12, 2.2)); k.box("Paper", (0, 0.06, (2.4 + h) / 2), (w - 0.2, 0.03, h - 2.5))
    for i in range(1, 6): k.box("Wood", (-w / 2 + w * i / 6, 0, (2.4 + h) / 2), (0.12, 0.16, h - 2.5))
    for i in range(1, 7): k.box("Wood", (0, 0, 2.4 + (h - 2.4) * i / 7), (w, 0.15, 0.12))
    if solid: k.col((0, 0, h / 2), (w, 0.4, h))


PIECES = {"HK_Shrine": shrine}
WK["COLORS"].update({"Tatami": (0.55, 0.52, 0.34), "Rope": (0.62, 0.53, 0.33), "Cloth": (0.42, 0.10, 0.10), "Carpet": (0.36, 0.16, 0.14)})
if __name__ == "__main__":
    build(PIECES, ["HK_Shrine"], {"HK_Shrine": [("_front", (0.0, -1.0, 0.06), 0.8, []), ("_top", (0.05, -0.35, 1.0), 0.9, ["Roof", "Boards", "Trim"])]})
