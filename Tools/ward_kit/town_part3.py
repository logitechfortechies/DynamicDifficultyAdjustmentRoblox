# town_part3.py - what is left of things that were run over (Dec 25 2026): crushed cars, stumps. exec'd by town_kit.py
_hp = {**globals()}
exec(compile(open(os.path.join(HERE, "highway_props.py"), encoding="utf-8").read().split("PIECES.update(")[0].split("if __name__")[0], "highway_props.py", "exec"), _hp)
from mathutils import noise as _noise
def crush(name, fn, keep, seed, wide=1.12):
    """flatten a finished car: roof down to `keep` of its height, sides bulge, sheet metal crumples, one track mark across"""
    def b():
        k = fn(); k.name = name; r = random.Random(seed); zs = [v.co.z for bm in k.groups.values() for v in bm.verts]; H = max(zs)
        for g, bm in k.groups.items():
            if g in ("CarPaint", "Body", "Siding", "Accent", "Chrome", "Steel"): # enough points to crumple
                bmesh.ops.triangulate(bm, faces=bm.faces[:]); long = [e for e in bm.edges if e.calc_length() > 2.2]
                if long and len(bm.faces) < 9000: bmesh.ops.subdivide_edges(bm, edges=long, cuts=2, use_grid_fill=False)
            for v in bm.verts:
                p = v.co; f = max(0.0, p.z / H); n = _noise.noise_vector(Vector((p.x * 0.32 + seed, p.y * 0.26, p.z * 0.4))); m = _noise.noise_vector(Vector((p.x * 1.1, p.y * 1.0 + seed, p.z * 1.2)))
                dip = 0.16 * math.exp(-((p.y - 1.5 * n.x) / 4.5) ** 2); z = p.z * (keep + (1 - keep) * 0.28 * (1 - f)) * (1 - dip * f) + f * (n.z * 0.75 + m.z * 0.22)
                v.co = Vector((p.x * (1 + (wide - 1) * math.sin(math.pi * min(1, f * 1.2))) + f * (n.x * 0.55 + m.x * 0.2), p.y + f * (n.y * 0.7 + m.y * 0.2), max(0.03, z)))
        for g in ("CarGlass", "Glass"): # no panes left, crumbs on the road
            if g in k.groups: k.groups[g].free(); del k.groups[g]
        for _ in range(46): x, y = r.uniform(-7, 7), r.uniform(-12, 12); s = r.uniform(0.12, 0.34); k.push(T(x, y, 0.05) @ Rz(r.uniform(0, 360))); k.box("Glass", (0, 0, 0), (s, s * 0.7, 0.05)); k.pop()
        zs = [v.co.z for bm in k.groups.values() for v in bm.verts]; xs = [abs(v.co.x) for bm in k.groups.values() for v in bm.verts]; ys = [abs(v.co.y) for bm in k.groups.values() for v in bm.verts]; k.colliders = []; k.anchors = []; h = max(zs) * 0.62; k.col((0, 0, h / 2), (min(9.5, max(xs) * 1.7), max(ys) * 1.75, h)); return k
    return b
def stump():
    k = Kit("TK_Stump", 120); r = k.rnd; n = 20; b = bmesh.new(); A = []
    for z, q in ((-0.6, 1.9), (0.2, 1.45), (1.0, 1.15), (1.8, 1.05)): A.append([b.verts.new((math.cos(2 * math.pi * i / n) * q * (1 + 0.12 * math.sin(i * 1.9)), math.sin(2 * math.pi * i / n) * q * (1 + 0.12 * math.sin(i * 2.3)), z + (r.uniform(0.0, 1.9) if z > 1.5 else 0))) for i in range(n)])
    for a, c in zip(A, A[1:]):
        for i in range(n): b.faces.new((a[i], a[(i + 1) % n], c[(i + 1) % n], c[i]))
    k.merge("Bark", b)
    for i in range(26): a, q = r.uniform(0, 6.28), r.uniform(0, 0.85); p = (math.cos(a) * q, math.sin(a) * q); h = r.uniform(0.6, 2.6); k.cyl("Splinter", (p[0], p[1], 1.0), (p[0] * 1.15 + r.uniform(-0.1, 0.1), p[1] * 1.15, 1.2 + h), 0.2, segs=5, r2=0.02)
    for i in range(16): k.push(T(r.uniform(-4, 4), r.uniform(-4, 4), 0.1) @ Rz(r.uniform(0, 360))); k.box("Splinter", (0, 0, 0), (r.uniform(0.5, 1.8), 0.14, 0.1)); k.pop()
    k.col((0, 0, 0.8), (2.2, 2.2, 1.6)); return k
WK["COLORS"].update({"Bark": (0.17, 0.12, 0.085), "Splinter": (0.55, 0.42, 0.26)})
_c = _hp
PIECES.update(TD_Sedan=crush("TD_Sedan", _c["sedan"], 0.42, 1), TD_Hatch=crush("TD_Hatch", _c["hatch"], 0.40, 2), TD_Van=crush("TD_Van", _c["van"], 0.38, 3), TD_BoxTruck=crush("TD_BoxTruck", _c["boxtruck"], 0.36, 4), TD_Bus=crush("TD_Bus", _c["bus"], 0.46, 5, 1.08), TK_Stump=stump)
