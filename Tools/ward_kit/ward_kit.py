# Shimokawa Ward building kit (Nov 17 2026) - headless Blender builder.
#   blender -b --factory-startup -P ward_kit.py -- all
#   blender -b --factory-startup -P ward_kit.py -- WK_Arcade WK_Cabinet
# Every piece is built in studs (1 Blender unit = 1 stud), front facing Blender -Y,
# origin at the ground centre of the footprint. Geometry is merged into one mesh per
# material group (object "<piece>_<Group>", big groups split as Group1, Group2...).
# Marker cubes MarkO (0,0,0), MarkUp (0,0,10), MarkFwd (0,-10,0) let Studio recover the
# exact origin, scale and facing after import. Roblox maps Blender (x, y, z) -> (-x, z, y).
# Outputs: Assets\Props\Ward\<piece>.fbx, Tools\ward_kit\manifest\<piece>.json
# (colliders + anchors in Roblox piece space), Tools\ward_kit\preview\<piece>.png
import bpy, bmesh, math, json, os, sys, random
from mathutils import Vector, Matrix

ROOT = r"C:\Users\ACER\Documents\TheLastNoobian"
OUT = os.path.join(ROOT, "Assets", "Props", "Ward")
TOOLS = os.path.join(ROOT, "Tools", "ward_kit")
PREV = os.path.join(TOOLS, "preview")
MAN = os.path.join(TOOLS, "manifest")
for _d in (OUT, PREV, MAN):
    os.makedirs(_d, exist_ok=True)

MAXTRI = 18000
UVS = 1.0 / 8.0
CB = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))

COLORS = {
    "Brick": (0.45, 0.25, 0.18), "Tile": (0.86, 0.84, 0.79), "Concrete": (0.6, 0.59, 0.56),
    "Trim": (0.76, 0.75, 0.71), "Frame": (0.55, 0.57, 0.6), "Glass": (0.3, 0.42, 0.48),
    "Core": (0.07, 0.07, 0.08), "Curtain": (0.72, 0.66, 0.5), "Lit": (1.0, 0.8, 0.5),
    "Boards": (0.5, 0.38, 0.25), "Rail": (0.24, 0.25, 0.27), "Panel": (0.75, 0.8, 0.82),
    "AC": (0.88, 0.88, 0.85), "ACDark": (0.15, 0.15, 0.15), "Pipe": (0.42, 0.42, 0.42),
    "Door": (0.34, 0.38, 0.42), "Lamp": (1.0, 0.95, 0.8), "Tank": (0.7, 0.72, 0.75),
    "Siding": (0.82, 0.76, 0.62), "Roof": (0.25, 0.27, 0.3), "Block": (0.66, 0.65, 0.6),
    "Wood": (0.42, 0.28, 0.16), "Cloth": (0.13, 0.17, 0.32), "Shutter": (0.62, 0.63, 0.64),
    "Screen": (0.05, 0.05, 0.08), "Lights": (0.7, 0.35, 1.0), "Interior": (0.16, 0.1, 0.2),
    "Floor": (0.22, 0.1, 0.28), "Ceiling": (0.05, 0.05, 0.06), "Counter": (0.3, 0.3, 0.36),
    "Body": (0.92, 0.92, 0.9), "Side": (0.85, 0.2, 0.25), "CtrlPanel": (0.12, 0.12, 0.14),
    "Ball": (0.9, 0.1, 0.1), "Buttons": (0.95, 0.8, 0.1), "Bezel": (0.06, 0.06, 0.07),
    "Marquee": (1.0, 0.6, 0.2), "Prize": (0.95, 0.6, 0.7), "SignBox": (0.3, 0.3, 0.32),
    "SignFace": (1.0, 1.0, 1.0), "SignEdge": (0.3, 0.9, 1.0), "Leaves": (0.2, 0.35, 0.15),
    "Grate": (0.33, 0.33, 0.35), "Lantern": (0.85, 0.15, 0.1), "Stone": (0.55, 0.53, 0.5),
    "Plaster": (0.84, 0.8, 0.72), "Shoji": (0.95, 0.92, 0.82), "Insulator": (0.9, 0.9, 0.88),
    "Rubber": (0.05, 0.05, 0.05), "Nosing": (0.85, 0.7, 0.2), "RedLight": (1.0, 0.1, 0.05),
}


def T(x, y, z): return Matrix.Translation((x, y, z))
def Rz(d): return Matrix.Rotation(math.radians(d), 4, 'Z')
def Rx(d): return Matrix.Rotation(math.radians(d), 4, 'X')
def Ry(d): return Matrix.Rotation(math.radians(d), 4, 'Y')
def r3(v): return [round(float(a), 3) for a in v]


class Kit:
    def __init__(self, name, seed=1):
        self.name = name
        self.groups = {}
        self.ms = [Matrix.Identity(4)]
        self.colliders = []
        self.anchors = []
        self.rnd = random.Random(seed)

    @property
    def M(self): return self.ms[-1]
    def push(self, m): self.ms.append(self.M @ m)
    def pop(self): self.ms.pop()

    def bm(self, g):
        b = self.groups.get(g)
        if b is None:
            b = bmesh.new()
            self.groups[g] = b
        return b

    def merge(self, g, tmp):
        b = self.bm(g)
        M = self.M
        vm = {}
        for v in tmp.verts:
            vm[v] = b.verts.new(M @ v.co)
        for f in tmp.faces:
            try:
                b.faces.new([vm[v] for v in f.verts])
            except ValueError:
                pass
        tmp.free()

    def box(self, g, c, s, bevel=0.0, segs=1):
        if min(s) <= 1e-4:
            return
        tmp = bmesh.new()
        bmesh.ops.create_cube(tmp, size=1.0)
        for v in tmp.verts:
            v.co = Vector((c[0] + v.co.x * s[0], c[1] + v.co.y * s[1], c[2] + v.co.z * s[2]))
        if bevel > 0:
            bv = min(bevel, min(s) * 0.45)
            try:
                bmesh.ops.bevel(tmp, geom=list(tmp.verts) + list(tmp.edges), offset=bv, offset_type='OFFSET',
                                segments=segs, profile=0.5, affect='EDGES', clamp_overlap=True)
            except Exception as ex:
                print("bevel failed", ex)
        self.merge(g, tmp)

    def cyl(self, g, p0, p1, r, segs=8, cap=True, r2=None):
        p0 = Vector(p0); p1 = Vector(p1)
        d = p1 - p0
        L = d.length
        if L < 1e-4:
            return
        tmp = bmesh.new()
        bmesh.ops.create_cone(tmp, cap_ends=cap, cap_tris=False, segments=segs, radius1=r,
                              radius2=(r if r2 is None else r2), depth=L)
        q = d.normalized().to_track_quat('Z', 'Y')
        mx = T(*((p0 + p1) / 2)) @ q.to_matrix().to_4x4()
        for v in tmp.verts:
            v.co = mx @ v.co
        self.merge(g, tmp)

    def sphere(self, g, c, r, sub=2, sx=1.0, sy=1.0, sz=1.0):
        tmp = bmesh.new()
        bmesh.ops.create_icosphere(tmp, subdivisions=sub, radius=r)
        for v in tmp.verts:
            v.co = Vector((c[0] + v.co.x * sx, c[1] + v.co.y * sy, c[2] + v.co.z * sz))
        self.merge(g, tmp)

    def prism(self, g, pts, axis, a0, a1):
        """2D outline extruded: axis 'x': (u,v)->(w,u,v); 'y': (u,w,v); 'z': (u,v,w)"""
        tmp = bmesh.new()
        def P(u, v, w):
            if axis == 'x': return Vector((w, u, v))
            if axis == 'y': return Vector((u, w, v))
            return Vector((u, v, w))
        bot = [tmp.verts.new(P(u, v, a0)) for (u, v) in pts]
        top = [tmp.verts.new(P(u, v, a1)) for (u, v) in pts]
        n = len(pts)
        tmp.faces.new(bot)
        tmp.faces.new(list(reversed(top)))
        for i in range(n):
            j = (i + 1) % n
            tmp.faces.new((bot[i], bot[j], top[j], top[i]))
        bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
        self.merge(g, tmp)

    def _frame(self, c):
        M = self.M
        p = M @ Vector(c)
        R = M.to_3x3().normalized()
        Rr = CB @ R @ CB.transposed()
        return r3(CB @ p), [round(Rr[i][j], 5) for i in range(3) for j in range(3)]

    def col(self, c, s, **kw):
        p, r = self._frame(c)
        rec = {"p": p, "r": r, "s": r3((s[0], s[2], s[1]))}
        rec.update(kw)
        self.colliders.append(rec)

    def anchor(self, kind, c, s=(1, 1, 1), **kw):
        """anchor box; its display face is Blender local -Y = Roblox local -Z (Enum.NormalId.Front)"""
        p, r = self._frame(c)
        rec = {"kind": kind, "p": p, "r": r, "s": r3((s[0], s[2], s[1]))}
        rec.update(kw)
        self.anchors.append(rec)

    def wall(self, g, L, z0, z1, t, holes=()):
        xa0, xb0 = -L / 2, L / 2
        hs = [(max(h[0], xa0), min(h[1], xb0), max(h[2], z0), min(h[3], z1)) for h in holes]
        xs = sorted(set([xa0, xb0] + [h[0] for h in hs] + [h[1] for h in hs]))
        zs = sorted(set([z0, z1] + [h[2] for h in hs] + [h[3] for h in hs]))
        for j in range(len(zs) - 1):
            za, zb = zs[j], zs[j + 1]
            if zb - za < 1e-4:
                continue
            run = None
            for i in range(len(xs) - 1):
                xa, xb = xs[i], xs[i + 1]
                if xb - xa < 1e-4:
                    continue
                cx, cz = (xa + xb) / 2, (za + zb) / 2
                inside = any(h[0] < cx < h[1] and h[2] < cz < h[3] for h in hs)
                if not inside:
                    run = (run[0], xb) if run else (xa, xb)
                elif run:
                    self.box(g, ((run[0] + run[1]) / 2, t / 2, cz), (run[1] - run[0], t, zb - za))
                    run = None
            if run:
                self.box(g, ((run[0] + run[1]) / 2, t / 2, (za + zb) / 2), (run[1] - run[0], t, zb - za))


def side(which, W, D):
    """frame for a facade: local x runs left->right seen from outside, outer face at y=0, inward +y"""
    if which == 'front': return T(0, -D / 2, 0)
    if which == 'back': return T(0, D / 2, 0) @ Rz(180)
    if which == 'left': return T(-W / 2, 0, 0) @ Rz(-90)
    return T(W / 2, 0, 0) @ Rz(90)


# ------------------------------------------------------------------ shared details
WIN_STYLES = ["dark", "dark", "curtain", "curtain", "lit", "boards", "dark", "curtain"]


def window(k, xa, xb, za, zb, t, style=None, mull=1, sill=True, grille=False, glass="Glass"):
    style = style or k.rnd.choice(WIN_STYLES)
    w, h = xb - xa, zb - za
    cx, cz = (xa + xb) / 2, (za + zb) / 2
    fy, ft = t * 0.45, 0.16
    k.box("Frame", (cx, fy, zb - ft / 2), (w, 0.24, ft))
    k.box("Frame", (cx, fy, za + ft / 2), (w, 0.24, ft))
    k.box("Frame", (xa + ft / 2, fy, cz), (ft, 0.24, h - 2 * ft))
    k.box("Frame", (xb - ft / 2, fy, cz), (ft, 0.24, h - 2 * ft))
    for i in range(1, mull + 1):
        k.box("Frame", (xa + w * i / (mull + 1), fy + 0.03, cz), (0.12, 0.18, h - 2 * ft))
    if style != "broken":
        k.box(glass, (cx, fy + 0.04, cz), (w - 2 * ft + 0.04, 0.05, h - 2 * ft + 0.04))
    if style == "curtain":
        k.box("Curtain", (cx - w * 0.18, t + 0.2, cz - 0.1), (w * 0.6, 0.08, h - 0.3))
    elif style == "lit":
        k.box("Lit", (cx, t + 1.0, cz), (w + 0.6, 0.1, h + 0.4))
    elif style == "boards":
        for i in range(3):
            z = za + h * (0.2 + 0.3 * i)
            k.push(T(cx, -0.12, z) @ Ry(k.rnd.uniform(-9, 9)))
            k.box("Boards", (0, 0, 0), (w + 0.8, 0.12, 0.6), bevel=0.03)
            k.pop()
    if sill:
        k.box("Trim", (cx, -0.15, za - 0.11), (w + 0.5, 0.5, 0.22), bevel=0.05)
    if grille:
        n = max(2, int(w / 0.55))
        for i in range(n + 1):
            x = xa + 0.15 + (w - 0.3) * i / n
            k.box("Rail", (x, -0.3, cz), (0.07, 0.07, h + 0.1))
        k.box("Rail", (cx, -0.3, za + 0.2), (w + 0.2, 0.1, 0.12))
        k.box("Rail", (cx, -0.3, zb - 0.2), (w + 0.2, 0.1, 0.12))
        for x in (xa - 0.02, xb + 0.02):
            for z in (za + 0.2, zb - 0.2):
                k.box("Rail", (x, -0.16, z), (0.1, 0.3, 0.1))
    return style


def door(k, xa, xb, za, zb, t, kind="steel"):
    w, h = xb - xa, zb - za
    cx = (xa + xb) / 2
    fy = t * 0.5
    k.box("Frame", (cx, fy, zb - 0.1), (w, 0.3, 0.2))
    k.box("Frame", (xa + 0.1, fy, za + h / 2), (0.2, 0.3, h))
    k.box("Frame", (xb - 0.1, fy, za + h / 2), (0.2, 0.3, h))
    if kind == "steel":
        k.box("Door", (cx, fy + 0.05, za + (h - 0.2) / 2), (w - 0.4, 0.18, h - 0.2), bevel=0.03)
        k.box("Door", (cx, fy - 0.06, za + h * 0.55), (w - 1.2, 0.04, h * 0.6))
        k.cyl("Rail", (xb - 0.6, fy - 0.05, za + 3.6), (xb - 0.6, fy - 0.32, za + 3.6), 0.06, segs=8)
        k.box("Rail", (xb - 0.85, fy - 0.36, za + 3.6), (0.6, 0.1, 0.12))
        k.box("Rail", (cx, fy - 0.05, za + h - 1.2), (0.7, 0.06, 0.25))  # nameplate
    elif kind == "glass":
        for i in range(2):
            x0 = xa + 0.2 + (w - 0.4) * i / 2
            x1 = xa + 0.2 + (w - 0.4) * (i + 1) / 2
            k.box("Frame", ((x0 + x1) / 2, fy, za + 0.2), (x1 - x0, 0.2, 0.4))
            k.box("Frame", ((x0 + x1) / 2, fy, zb - 0.35), (x1 - x0, 0.2, 0.3))
            k.box("Frame", (x0 + 0.08, fy, za + h / 2), (0.16, 0.2, h - 0.4))
            k.box("Frame", (x1 - 0.08, fy, za + h / 2), (0.16, 0.2, h - 0.4))
            k.box("Glass", ((x0 + x1) / 2, fy, za + h / 2), (x1 - x0 - 0.3, 0.05, h - 0.7))
            hx = x1 - 0.45 if i == 0 else x0 + 0.45
            k.cyl("Rail", (hx, fy - 0.2, za + 2.6), (hx, fy - 0.2, za + 5.2), 0.06, segs=8)
    elif kind == "wood":
        k.box("Wood", (cx, fy + 0.05, za + (h - 0.2) / 2), (w - 0.4, 0.2, h - 0.2), bevel=0.03)
        for i in range(4):
            k.box("Wood", (cx, fy - 0.08, za + 1 + i * (h - 2) / 3), (w - 0.9, 0.06, 0.12))
        k.cyl("Rail", (xb - 0.6, fy - 0.08, za + 3.4), (xb - 0.6, fy - 0.3, za + 3.4), 0.07, segs=8)


def ac_unit(k, x, y, z, yaw=0):
    k.push(T(x, y, z) @ Rz(yaw))
    k.box("AC", (0, 0, 1.25), (2.6, 1.0, 2.0), bevel=0.1, segs=2)
    k.cyl("ACDark", (0.35, -0.47, 1.25), (0.35, -0.53, 1.25), 0.72, segs=20)
    for i in range(5):
        k.box("AC", (0.35, -0.55, 0.65 + i * 0.3), (1.5, 0.04, 0.05))
    k.box("AC", (0.35, -0.56, 1.25), (0.05, 0.04, 1.5))
    k.box("ACDark", (-0.95, -0.52, 1.25), (0.35, 0.04, 1.6))
    k.box("ACDark", (0, 0, 0.12), (2.3, 0.8, 0.24))
    k.cyl("Pipe", (1.3, 0.2, 0.7), (1.6, 0.2, 0.7), 0.08, segs=6)
    k.pop()


def balcony(k, xa, xb, z, depth, rail="bars", ac=True, laundry=True):
    w = xb - xa
    cx = (xa + xb) / 2
    k.box("Concrete", (cx, -depth / 2, z - 0.3), (w, depth, 0.6), bevel=0.06)
    if rail == "bars":
        H = 3.6
        ry = -depth + 0.15
        posts = max(2, int(w / 3.2) + 1)
        for i in range(posts):
            k.box("Rail", (xa + 0.15 + (w - 0.3) * i / (posts - 1), ry, z + H / 2), (0.16, 0.16, H))
        k.cyl("Rail", (xa + 0.1, ry, z + H), (xb - 0.1, ry, z + H), 0.1, segs=8)
        k.box("Rail", (cx, ry, z + 0.25), (w - 0.2, 0.12, 0.12))
        n = int((w - 0.3) / 0.45)
        for i in range(1, n):
            k.box("Rail", (xa + 0.15 + (w - 0.3) * i / n, ry, z + H / 2 + 0.1), (0.06, 0.06, H - 0.4))
        for x in (xa + 0.1, xb - 0.1):
            k.cyl("Rail", (x, ry, z + H), (x, -0.1, z + H), 0.08, segs=6)
            m = int(depth / 0.45)
            for i in range(1, m):
                k.box("Rail", (x, ry + (depth - 0.25) * i / m, z + H / 2 + 0.1), (0.06, 0.06, H - 0.4))
    elif rail == "panel":
        H = 3.4
        k.box("Panel", (cx, -depth + 0.15, z + H / 2), (w - 0.3, 0.12, H - 0.3))
        k.box("Rail", (cx, -depth + 0.15, z + H), (w, 0.3, 0.2), bevel=0.05)
        for x in (xa + 0.1, xb - 0.1):
            k.box("Panel", (x, -depth / 2, z + H / 2), (0.12, depth - 0.3, H - 0.3))
            k.box("Rail", (x, -depth / 2, z + H), (0.3, depth, 0.2), bevel=0.05)
    else:
        H = 3.6
        k.box("Concrete", (cx, -depth + 0.3, z + 1.4), (w, 0.5, 2.8), bevel=0.05)
        k.cyl("Rail", (xa + 0.2, -depth + 0.3, z + H), (xb - 0.2, -depth + 0.3, z + H), 0.09, segs=8)
    k.box("Panel", (xb + 0.08, -depth / 2, z + 3.8), (0.12, depth - 0.2, 7.0))
    if ac and k.rnd.random() < 0.7:
        x = xa + 1.6 if k.rnd.random() < 0.5 else xb - 1.6
        ac_unit(k, x, -depth * 0.5, z)
    if laundry and k.rnd.random() < 0.6:
        zz = z + 9.3
        for x in (xa + 0.6, xb - 0.6):
            k.box("Rail", (x, -depth * 0.35, zz + 0.6), (0.08, depth * 0.7, 0.08))
            k.box("Rail", (x, -depth * 0.7, zz + 0.25), (0.08, 0.08, 0.8))
        k.cyl("Rail", (xa + 0.6, -depth * 0.7, zz), (xb - 0.6, -depth * 0.7, zz), 0.05, segs=6)
        for i in range(k.rnd.randint(2, 5)):
            x = xa + 1.2 + k.rnd.uniform(0, w - 2.4)
            k.box("Curtain", (x, -depth * 0.7, zz - 1.0), (k.rnd.uniform(0.8, 1.6), 0.06, k.rnd.uniform(1.2, 2.0)))


def band(k, W, D, zc, h, out, g="Trim"):
    k.box(g, (0, -D / 2 - out / 2, zc), (W + 2 * out, out, h))
    k.box(g, (0, D / 2 + out / 2, zc), (W + 2 * out, out, h))
    k.box(g, (-W / 2 - out / 2, 0, zc), (out, D, h))
    k.box(g, (W / 2 + out / 2, 0, zc), (out, D, h))


def parapet(k, W, D, z0, h, th, g="Concrete"):
    k.box(g, (0, -D / 2 + th / 2, z0 + h / 2), (W, th, h))
    k.box(g, (0, D / 2 - th / 2, z0 + h / 2), (W, th, h))
    k.box(g, (-W / 2 + th / 2, 0, z0 + h / 2), (th, D - 2 * th, h))
    k.box(g, (W / 2 - th / 2, 0, z0 + h / 2), (th, D - 2 * th, h))
    c = 0.15
    k.box("Trim", (0, -D / 2 + th / 2, z0 + h + 0.1), (W + 2 * c, th + 2 * c, 0.2))
    k.box("Trim", (0, D / 2 - th / 2, z0 + h + 0.1), (W + 2 * c, th + 2 * c, 0.2))
    k.box("Trim", (-W / 2 + th / 2, 0, z0 + h + 0.1), (th + 2 * c, D - 2 * th - 2 * c, 0.2))
    k.box("Trim", (W / 2 - th / 2, 0, z0 + h + 0.1), (th + 2 * c, D - 2 * th - 2 * c, 0.2))


def water_tank(k, x, y, z):
    k.push(T(x, y, z))
    for (a, b) in ((-1.8, -1.8), (1.8, -1.8), (-1.8, 1.8), (1.8, 1.8)):
        k.box("Rail", (a, b, 1.5), (0.25, 0.25, 3.0))
    for s in (-1.8, 1.8):
        k.push(T(0, s, 1.5) @ Ry(55)); k.box("Rail", (0, 0, 0), (0.12, 0.12, 4.4)); k.pop()
        k.push(T(s, 0, 1.5) @ Rx(55)); k.box("Rail", (0, 0, 0), (0.12, 0.12, 4.4)); k.pop()
    k.box("Rail", (0, 0, 3.0), (4.2, 4.2, 0.25))
    k.cyl("Tank", (0, 0, 3.12), (0, 0, 7.0), 2.3, segs=28)
    k.cyl("Tank", (0, 0, 7.0), (0, 0, 7.6), 2.3, segs=28, r2=1.3)
    k.cyl("Tank", (0, 0, 7.6), (0, 0, 7.9), 0.6, segs=16)
    for zz in (4.2, 5.6):
        k.cyl("Rail", (0, 0, zz - 0.06), (0, 0, zz + 0.06), 2.36, segs=28)
    k.cyl("Pipe", (2.15, 0, 3.6), (2.15, 0, 0.2), 0.15, segs=8)
    for i in range(8):
        k.box("Rail", (-2.45, 0, 3.4 + i * 0.5), (0.1, 0.8, 0.08))
    k.pop()


def hisashi(k, xa, xb, z, depth, g="Roof"):
    ang = 18.0
    L = depth / math.cos(math.radians(ang))
    w = xb - xa
    k.push(T((xa + xb) / 2, -depth / 2, z) @ Rx(ang))
    k.box(g, (0, 0, 0), (w, L, 0.2))
    n = max(2, int(w / 0.8))
    for i in range(n + 1):
        k.cyl(g, (-w / 2 + i * w / n, -L / 2, 0.14), (-w / 2 + i * w / n, L / 2, 0.14), 0.12, segs=6)
    k.cyl(g, (-w / 2, -L / 2, 0.1), (w / 2, -L / 2, 0.1), 0.16, segs=8)
    k.pop()
    for x in (xa + 0.3, xb - 0.3):
        k.push(T(x, -depth * 0.45, z - 0.9) @ Rx(-40)); k.box("Rail", (0, 0, 0), (0.1, 0.1, depth * 1.1)); k.pop()


def gable_roof(k, W, D, z0, rise, over, g="Roof", gable_g="Siding"):
    half = D / 2 + over
    slope = rise / (D / 2)
    ze = z0 - over * slope
    ang = math.degrees(math.atan(slope))
    Ls = math.hypot(half, half * slope)
    Wr = W + 2 * over
    for s in (-1, 1):
        cy = s * half / 2
        cz = (ze + z0 + rise) / 2
        k.push(T(0, cy, cz) @ Rx(-s * ang))
        k.box(g, (0, 0, 0), (Wr, Ls, 0.35))
        n = int(Wr / 0.9)
        for i in range(n + 1):
            x = -Wr / 2 + i * Wr / n
            k.cyl(g, (x, -Ls / 2, 0.24), (x, Ls / 2, 0.24), 0.2, segs=6)
        k.cyl(g, (-Wr / 2, -s * Ls / 2, 0.1), (Wr / 2, -s * Ls / 2, 0.1), 0.26, segs=8)
        k.pop()
    k.cyl(g, (-Wr / 2, 0, z0 + rise + 0.3), (Wr / 2, 0, z0 + rise + 0.3), 0.5, segs=12)
    for sx in (-1, 1):
        k.cyl(g, (sx * Wr / 2, 0, z0 + rise + 0.3), (sx * (Wr / 2 + 0.25), 0, z0 + rise + 0.3), 0.62, segs=12)
    for sx in (-1, 1):
        k.prism(gable_g, [(-D / 2, z0), (D / 2, z0), (0, z0 + rise)], 'x', sx * W / 2 - 0.6, sx * W / 2)
        # barge boards
        for s in (-1, 1):
            k.push(T(sx * (Wr / 2), s * half / 2, (ze + z0 + rise) / 2) @ Rx(-s * ang))
            k.box("Wood", (0, 0, -0.15), (0.25, Ls, 0.6))
            k.pop()


def shopfront(k, xa, xb, za, zb, t, door_w=4.0, shutter=None, lit=None):
    w = xb - xa
    cx = (xa + xb) / 2
    fy = t * 0.4
    k.box("Frame", (cx, fy, za + 0.45), (w, 0.3, 0.9))
    k.box("Frame", (cx, fy, zb - 0.12), (w, 0.3, 0.24))
    tz = zb - 2.6
    k.box("Frame", (cx, fy, tz), (w, 0.3, 0.22))
    dl, dr = cx - door_w / 2, cx + door_w / 2
    n = max(2, int(w / 3.4))
    for i in range(n + 1):
        x = xa + w * i / n
        if dl - 0.2 < x < dr + 0.2 and 0 < i < n:
            continue
        k.box("Frame", (x, fy, (za + zb) / 2), (0.2, 0.32, zb - za))
    for x in (dl, dr):
        k.box("Frame", (x, fy, (za + zb) / 2), (0.24, 0.34, zb - za))
    k.box("Glass", ((xa + dl) / 2, fy + 0.05, (za + 0.9 + tz) / 2), (dl - xa, 0.05, tz - za - 0.9))
    k.box("Glass", ((dr + xb) / 2, fy + 0.05, (za + 0.9 + tz) / 2), (xb - dr, 0.05, tz - za - 0.9))
    k.box("Glass", (cx, fy + 0.05, (tz + zb) / 2), (w, 0.05, zb - tz))
    door(k, dl, dr, za, tz, t * 0.8, kind="glass")
    lit = (k.rnd.random() < 0.5) if lit is None else lit
    k.box("Lit" if lit else "Core", (cx, t + 1.2, (za + zb) / 2), (w + 0.4, 0.1, zb - za))
    if shutter:
        n = int(shutter / 0.32)
        for i in range(n):
            k.box("Shutter", (cx, -0.25, zb - 0.2 - i * 0.32), (w + 0.2, 0.12, 0.28), bevel=0.04)
        k.box("Shutter", (xa - 0.05, -0.2, zb - shutter / 2), (0.25, 0.4, shutter))
        k.box("Shutter", (xb + 0.05, -0.2, zb - shutter / 2), (0.25, 0.4, shutter))


def core(k, W, D, t, z0, z1, inset=1.4):
    k.box("Core", (0, 0, (z0 + z1) / 2), (W - 2 * (t + inset), D - 2 * (t + inset), z1 - z0))


def downpipe(k, x, top, bottom=0.6, r=0.22):
    k.cyl("Pipe", (x, -0.35, top), (x, -0.35, bottom), r, segs=10)
    z = bottom + 2.0
    while z < top:
        k.box("Pipe", (x, -0.18, z), (0.6, 0.36, 0.14))
        z += 6.0


# ------------------------------------------------------------------ pieces
def walkup_a():
    k = Kit("WK_Walkup_A", 11)
    W, D, t = 36.0, 22.0, 0.8
    L = [0.0, 13.0, 25.0, 37.0]
    top = L[-1]
    bays = [-12.0, 0.0, 12.0]
    k.box("Concrete", (0, 0, 0.6), (W + 0.4, D + 0.4, 1.2), bevel=0.08)
    core(k, W, D, t, 1.2, top - 0.2)
    # front
    k.push(side('front', W, D))
    holes = []
    for c in bays:
        holes.append((-3.2, 3.2, 1.2, 10.0) if c == 0 else (c - 3.6, c + 3.6, 3.6, 9.0))
    for f in (1, 2):
        z = L[f]
        for c in bays:
            holes.append((c - 4.2, c + 1.4, z + 0.4, z + 8.8))
            holes.append((c + 2.4, c + 4.8, z + 4.0, z + 8.4))
    k.wall("Brick", W, 1.2, top, t, holes)
    for c in bays:
        if c == 0:
            door(k, -3.2, 3.2, 1.2, 10.0, t, kind="glass")
            k.box("Concrete", (0, -2.0, 10.6), (9.0, 4.0, 0.5), bevel=0.06)
            k.box("Lamp", (-2.5, -2.0, 10.3), (0.8, 0.8, 0.12))
            k.box("Lamp", (2.5, -2.0, 10.3), (0.8, 0.8, 0.12))
            k.box("Concrete", (0, -1.3, 0.75), (8.0, 2.6, 0.5))
            k.box("Trim", (-5.2, -0.06, 7.5), (3.2, 0.12, 1.4))
            k.anchor("label", (-5.2, -0.16, 7.5), (3.0, 0.1, 1.2))
        else:
            window(k, c - 3.6, c + 3.6, 3.6, 9.0, t, mull=1, grille=True)
    for f in (1, 2):
        z = L[f]
        for c in bays:
            window(k, c - 4.2, c + 1.4, z + 0.4, z + 8.8, t, mull=1, sill=False)
            window(k, c + 2.4, c + 4.8, z + 4.0, z + 8.4, t, mull=0, glass="Panel")
            balcony(k, c - 5.9, c + 5.9, z, 3.4, rail="bars")
        k.col((0, -1.7, z + 1.9), (W, 3.4, 4.4))
    k.pop()
    # back
    k.push(side('back', W, D))
    holes = [(c - 3.4, c + 3.4, L[f] + 3.4, L[f] + 8.6) for f in range(3) for c in bays]
    k.wall("Brick", W, 1.2, top, t, holes)
    for f in range(3):
        for c in bays:
            window(k, c - 3.4, c + 3.4, L[f] + 3.4, L[f] + 8.6, t, mull=1, grille=(f == 0))
            if k.rnd.random() < 0.6:
                x = c + 5.0 if c < 12 else c - 5.0
                ac_unit(k, x, -0.9, L[f] + 0.9)
                k.box("Rail", (x, -0.6, L[f] + 0.8), (2.8, 1.2, 0.12))
    k.pop()
    # sides
    for s in ('left', 'right'):
        k.push(side(s, W, D))
        Ls = D - 2 * t
        holes = [(-1.6, 1.6, L[f] + 4.6, L[f] + 8.0) for f in range(3)]
        k.wall("Brick", Ls, 1.2, top, t, holes)
        for f in range(3):
            window(k, -1.6, 1.6, L[f] + 4.6, L[f] + 8.0, t, mull=0, glass="Panel", style="dark")
        downpipe(k, Ls / 2 - 0.9, top + 1.6)
        if s == 'left':
            k.box("ACDark", (-4, -0.4, 3.0), (1.4, 0.8, 2.0), bevel=0.06)
            k.cyl("Pipe", (-4, -0.3, 1.2), (-4, -0.3, 2.0), 0.1)
        k.pop()
    for z in (L[1], L[2]):
        band(k, W, D, z, 0.8, 0.25)
    band(k, W, D, 1.35, 0.3, 0.1)
    # roof
    k.box("Concrete", (0, 0, top + 0.3), (W, D, 0.6))
    parapet(k, W, D, top + 0.6, 2.2, 0.5)
    water_tank(k, 9, 4, top + 0.6)
    k.box("Concrete", (-11, 5, top + 2.2), (6, 6, 3.2), bevel=0.06)
    k.box("Door", (-11, 1.95, top + 1.9), (2.4, 0.2, 2.6))
    k.cyl("Rail", (-2, 6, top + 0.6), (-2, 6, top + 6.5), 0.08)
    for zz in (4.5, 5.5, 6.2):
        k.cyl("Rail", (-3.4, 6, top + zz), (-0.6, 6, top + zz), 0.04, segs=6)
    k.col((0, 0, (top + 2.8) / 2), (W, D, top + 2.8))
    return k


def walkup_b():
    k = Kit("WK_Walkup_B", 22)
    W, D, t = 44.0, 20.0, 0.8
    L = [0.0, 13.0, 25.0, 37.0, 49.0]
    top = L[-1]
    units = [-16.0, -8.0, 0.0, 8.0, 16.0]
    k.box("Concrete", (0, 0, 0.6), (W + 0.4, D + 0.4, 1.2), bevel=0.08)
    core(k, W, D, t, 1.2, top - 0.2)
    k.push(side('front', W, D))
    holes = [(-6.5, 1.5, 1.2, 10.4)]
    gw = (-17.0, 7.0, 15.0)
    for x in gw:
        holes.append((x - 2.8, x + 2.8, 4.0, 9.4))
    for f in (1, 2, 3):
        z = L[f]
        for u in units:
            holes.append((u - 2.6, u + 0.8, z + 0.4, z + 8.0))
            holes.append((u + 1.8, u + 3.6, z + 4.2, z + 7.6))
    k.wall("Tile", W, 1.2, top, t, holes)
    door(k, -6.5, 1.5, 1.2, 10.4, t, kind="glass")
    k.box("Concrete", (-2.5, -2.2, 11.0), (11.0, 4.4, 0.5), bevel=0.06)
    k.box("Lamp", (-2.5, -2.2, 10.7), (1.0, 1.0, 0.12))
    k.box("Trim", (-9.4, -0.06, 8.2), (3.8, 0.12, 1.5))
    k.anchor("label", (-9.4, -0.16, 8.2), (3.6, 0.1, 1.3))
    for x in gw:
        window(k, x - 2.8, x + 2.8, 4.0, 9.4, t, mull=1, grille=True)
    for f in (1, 2, 3):
        z = L[f]
        for u in units:
            door(k, u - 2.6, u + 0.8, z + 0.4, z + 8.0, t, kind="steel")
            window(k, u + 1.8, u + 3.6, z + 4.2, z + 7.6, t, mull=0, glass="Panel", grille=True, sill=False)
            k.box("ACDark", (u + 2.7, -0.3, z + 2.2), (1.4, 0.5, 1.8), bevel=0.05)
            k.box("Lamp", (u - 0.9, -1.8, z + 11.25), (0.9, 0.9, 0.2))
        k.box("Concrete", (0, -1.9, z - 0.3), (W, 3.8, 0.6), bevel=0.05)
        k.box("Concrete", (0, -3.55, z + 1.6), (W, 0.5, 3.2), bevel=0.05)
        k.box("Trim", (0, -3.55, z + 3.3), (W + 0.1, 0.7, 0.2))
        k.cyl("Rail", (-W / 2 + 0.3, -3.55, z + 4.0), (W / 2 - 0.3, -3.55, z + 4.0), 0.09, segs=8)
        for i in range(12):
            x = -W / 2 + 0.3 + (W - 0.6) * i / 11
            k.cyl("Rail", (x, -3.55, z + 3.4), (x, -3.55, z + 4.0), 0.06, segs=6)
        k.col((0, -1.9, z + 2.0), (W, 3.8, 4.6))
    k.box("Concrete", (0, -1.9, top - 0.3), (W, 3.8, 0.6))
    k.pop()
    # stair tower on the right end
    sx0 = W / 2 + 3.5
    k.box("Tile", (sx0, -D / 2 + 4.5, (top + 3) / 2), (7, 9, top + 3), bevel=0.05)
    for f in (1, 2, 3):
        k.box("Panel", (sx0, -D / 2 - 0.06, L[f] + 6.0), (2.2, 0.15, 8.0))
    k.box("Door", (sx0, -D / 2 - 0.05, 5.0), (3.2, 0.2, 7.6))
    k.box("Concrete", (sx0, -D / 2 - 1.2, 9.4), (5.0, 2.4, 0.4))
    k.col((sx0, -D / 2 + 4.5, (top + 3) / 2), (7, 9, top + 3))
    # back
    k.push(side('back', W, D))
    holes = [(x - 3.0, x + 3.0, 3.8, 9.2) for x in units]
    for f in (1, 2, 3):
        for u in units:
            holes.append((u - 3.2, u + 2.0, L[f] + 0.4, L[f] + 8.6))
    k.wall("Tile", W, 1.2, top, t, holes)
    for x in units:
        window(k, x - 3.0, x + 3.0, 3.8, 9.2, t, mull=1, grille=True)
    for f in (1, 2, 3):
        z = L[f]
        for u in units:
            window(k, u - 3.2, u + 2.0, z + 0.4, z + 8.6, t, mull=1, sill=False)
            balcony(k, u - 3.9, u + 3.9, z, 3.0, rail="panel")
        k.col((0, -1.5, z + 1.9), (W, 3.0, 4.2))
    k.pop()
    for s in ('left', 'right'):
        k.push(side(s, W, D))
        Ls = D - 2 * t
        holes = [] if s == 'right' else [(-2.0, 2.0, L[f] + 4.4, L[f] + 8.2) for f in range(4)]
        k.wall("Tile", Ls, 1.2, top, t, holes)
        for h in holes:
            window(k, h[0], h[1], h[2], h[3], t, mull=0, glass="Panel", style="dark")
        downpipe(k, (Ls / 2 - 0.9) if s == 'left' else (Ls / 2 - 8.0), top + 1.6)
        k.pop()
    for z in L[1:4]:
        band(k, W, D, z, 0.7, 0.2)
    k.box("Concrete", (0, 0, top + 0.3), (W, D, 0.6))
    parapet(k, W, D, top + 0.6, 2.0, 0.5)
    water_tank(k, -14, 3, top + 0.6)
    for i in range(4):
        ac_unit(k, 4 + i * 3.2, 6.5, top + 0.6, yaw=180)
    k.cyl("Rail", (10, -4, top + 0.6), (10, -4, top + 3.2), 0.07)
    k.cyl("Tank", (10, -4.6, top + 3.6), (10, -4.0, top + 3.2), 0.9, segs=16, r2=0.15)
    k.col((0, 0, (top + 2.6) / 2), (W, D, top + 2.6))
    return k


def house():
    k = Kit("WK_House", 33)
    W, D, t = 16.0, 12.0, 0.6
    L = [0.0, 10.5, 20.5]
    top = L[-1]
    oy = 2.5
    k.push(T(0, oy, 0))
    k.box("Concrete", (0, 0, 0.5), (W + 0.4, D + 0.4, 1.0), bevel=0.06)
    core(k, W, D, t, 1.0, top - 0.2, inset=1.2)
    k.push(side('front', W, D))
    holes = [(-6.2, -2.8, 1.0, 9.4), (0.0, 6.4, 3.2, 8.6), (-5.8, 1.4, L[1] + 0.4, L[1] + 8.4), (3.0, 6.2, L[1] + 4.0, L[1] + 8.0)]
    k.wall("Siding", W, 1.0, top, t, holes)
    door(k, -6.2, -2.8, 1.0, 9.4, t, kind="wood")
    window(k, 0.0, 6.4, 3.2, 8.6, t, mull=1)
    window(k, -5.8, 1.4, L[1] + 0.4, L[1] + 8.4, t, mull=1, sill=False)
    window(k, 3.0, 6.2, L[1] + 4.0, L[1] + 8.0, t, mull=0, glass="Panel")
    k.box("Frame", (3.2, -0.3, 9.0), (6.8, 0.6, 0.6), bevel=0.05)
    k.box("Frame", (-2.2, -0.3, L[1] + 8.9), (7.6, 0.6, 0.6), bevel=0.05)
    hisashi(k, -6.9, -2.1, 10.2, 1.8)
    hisashi(k, -0.6, 7.0, 9.8, 1.4)
    balcony(k, -6.6, 2.2, L[1], 3.2, rail="bars", ac=False)
    k.col((-2.2, -1.6, L[1] + 1.9), (8.8, 3.2, 4.4))
    k.box("Concrete", (-4.5, -1.0, 0.6), (4.0, 2.0, 0.4))
    k.box("Trim", (-7.2, -0.05, 6.2), (1.0, 0.1, 0.5))
    k.anchor("label", (-7.2, -0.12, 6.2), (0.9, 0.1, 0.45))
    k.box("Lamp", (-7.2, -0.2, 8.6), (0.4, 0.3, 0.5))
    k.pop()
    k.push(side('back', W, D))
    holes = [(-6, -1, 3.6, 8.4), (2, 6, 5.0, 8.4), (-6, -1, L[1] + 3.6, L[1] + 8.4), (2, 6, L[1] + 3.6, L[1] + 8.4)]
    k.wall("Siding", W, 1.0, top, t, holes)
    for h in holes:
        window(k, h[0], h[1], h[2], h[3], t, mull=1 if h[1] - h[0] > 4.5 else 0)
    k.box("ACDark", (4, -0.2, 9.5), (0.8, 0.4, 0.8))
    k.pop()
    for s in ('left', 'right'):
        k.push(side(s, W, D))
        Ls = D - 2 * t
        holes = [(-2.0, 1.0, 4.4, 8.2), (-2.0, 1.0, L[1] + 4.4, L[1] + 8.2)]
        k.wall("Siding", Ls, 1.0, top, t, holes)
        for h in holes:
            window(k, h[0], h[1], h[2], h[3], t, mull=0, glass="Panel")
        if s == 'right':
            ac_unit(k, 3.0, -1.0, 1.0)
            k.box("ACDark", (-4.2, -0.35, 3.2), (1.0, 0.7, 1.6), bevel=0.05)
        downpipe(k, Ls / 2 - 0.6, top, 1.0, 0.16)
        k.pop()
    for (x, y) in ((-W / 2, -D / 2), (W / 2, -D / 2), (-W / 2, D / 2), (W / 2, D / 2)):
        k.box("Trim", (x, y, top / 2 + 0.5), (0.5, 0.5, top - 1.0))
    band(k, W, D, L[1], 0.4, 0.15)
    gable_roof(k, W, D, top, 5.5, 1.4)
    k.col((0, 0, top / 2), (W, D, top))
    k.col((0, 0, top + 2.5), (W + 2, D + 2, 5.0))
    k.pop()
    # lot: block wall with gate and a car space
    def bwall(x0, y0, x1, y1):
        Lw = math.hypot(x1 - x0, y1 - y0)
        a = math.degrees(math.atan2(y1 - y0, x1 - x0))
        k.push(T((x0 + x1) / 2, (y0 + y1) / 2, 0) @ Rz(a))
        k.box("Block", (0, 0, 2.2), (Lw, 0.6, 4.4))
        n = int(Lw / 1.3)
        for i in range(1, 4):
            k.box("Concrete", (0, -0.31, i * 1.1), (Lw, 0.03, 0.06))
        for i in range(1, n):
            k.box("Concrete", (-Lw / 2 + i * Lw / n, -0.31, 2.2), (0.06, 0.03, 4.4))
        k.box("Trim", (0, 0, 4.5), (Lw + 0.1, 0.8, 0.2))
        k.col((0, 0, 2.3), (Lw, 0.6, 4.6))
        k.pop()
    bwall(-11, -10, -6.8, -10)
    bwall(-1.8, -10, -0.6, -10)
    bwall(-11, -10, -11, 10)
    bwall(11, -10, 11, 10)
    bwall(-11, 10, 11, 10)
    for x in (-6.8, -1.8):
        k.box("Block", (x, -10, 2.6), (1.0, 1.0, 5.2), bevel=0.05)
        k.box("Trim", (x, -10, 5.3), (1.2, 1.2, 0.2))
    k.box("ACDark", (-1.8, -10.6, 3.4), (0.9, 0.3, 1.1), bevel=0.04)
    k.box("Trim", (-6.8, -10.52, 3.6), (0.8, 0.05, 1.4))
    k.anchor("nameplate", (-6.8, -10.6, 3.6), (0.7, 0.1, 1.3))
    for i in range(5):
        k.box("Stone", (-4.3, -9.0 + i * 1.6, 0.08), (1.6, 1.1, 0.16), bevel=0.05)
    k.box("Concrete", (5.5, -4.0, 0.06), (10.6, 11.6, 0.12))
    for (x, y, r) in ((-9.4, -8.5, 1.3), (-9.6, -6.6, 1.1), (-8.6, -7.4, 1.2), (9.6, 8.6, 1.4)):
        k.sphere("Leaves", (x, y, 1.3 + r * 0.5), r, sub=2, sz=0.85)
    k.cyl("Wood", (-9.2, 7.5, 0), (-9.2, 7.5, 6.5), 0.22, segs=8)
    for (dx, dy, dz, r) in ((0, 0, 7.4, 1.8), (0.9, 0.4, 6.6, 1.3), (-0.8, -0.3, 6.8, 1.2), (0.2, -0.6, 8.4, 1.1)):
        k.sphere("Leaves", (-9.2 + dx, 7.5 + dy, dz), r, sub=2)
    return k


def shop_tall():
    k = Kit("WK_ShopTall", 44)
    W, D, t = 22.0, 24.0, 0.8
    L = [0.0, 15.0, 27.0, 39.0, 51.0, 63.0, 75.0]
    top = L[-1]
    k.box("Concrete", (0, 0, 0.4), (W + 0.4, D + 0.4, 0.8))
    core(k, W, D, t, 0.8, top - 0.2)
    k.push(side('front', W, D))
    holes = [(-9.6, 9.6, 0.8, 12.6)] + [(-9.4, 9.4, L[f] + 2.2, L[f] + 9.2) for f in range(1, 6)]
    k.wall("Concrete", W, 0.8, top, t, holes)
    shopfront(k, -9.6, 9.6, 0.8, 12.6, t, door_w=4.0, shutter=4.2)
    k.box("Shutter", (0, -0.6, 13.3), (20.0, 1.2, 1.3), bevel=0.06)
    k.box("SignBox", (0, -0.45, 14.4), (21.4, 0.6, 1.2))
    k.anchor("band", (0, -0.8, 14.4), (21.0, 0.1, 1.0))
    for f in range(1, 6):
        z = L[f]
        window(k, -9.4, 9.4, z + 2.2, z + 9.2, t, mull=3)
        k.box("SignBox", (0, -0.35, z + 10.4), (19.0, 0.5, 1.5))
        k.anchor("tenant", (0, -0.65, z + 10.4), (18.6, 0.1, 1.3), floor=f)
    for zb in range(16, 61, 14):
        k.anchor("vsign", (-W / 2 + 1.0, 0, zb), (1, 1, 1))
    k.pop()
    for s in ('left', 'right'):
        k.push(side(s, W, D))
        Ls = D - 2 * t
        holes = [(-Ls / 2 + 2.5, -Ls / 2 + 5.5, L[f] + 4.0, L[f] + 8.4) for f in range(1, 6)]
        k.wall("Concrete", Ls, 0.8, top, t, holes)
        for h in holes:
            window(k, h[0], h[1], h[2], h[3], t, mull=0, glass="Panel")
        if s == 'right':
            for f in range(1, 6):
                ac_unit(k, 4.0, -0.9, L[f] + 1.0)
                k.box("Rail", (4.0, -0.6, L[f] + 0.9), (2.8, 1.2, 0.12))
            k.cyl("Pipe", (6.5, -0.4, top), (6.5, -0.4, 0.8), 0.25, segs=10)
            k.cyl("Pipe", (7.2, -0.4, top), (7.2, -0.4, 0.8), 0.12, segs=8)
        k.pop()
    k.push(side('back', W, D))
    holes = [(x - 2.6, x + 2.6, L[f] + 3.6, L[f] + 8.6) for f in range(1, 6) for x in (-6.0, 6.0)]
    k.wall("Concrete", W, 0.8, top, t, holes + [(-2.0, 2.0, 0.8, 9.0)])
    for h in holes:
        window(k, h[0], h[1], h[2], h[3], t, mull=1)
    door(k, -2.0, 2.0, 0.8, 9.0, t, kind="steel")
    # fire escape (decor)
    for f in range(1, 6):
        z = L[f]
        k.box("Grate", (0, -1.6, z - 0.1), (16.0, 3.2, 0.2))
        k.cyl("Rail", (-8, -3.1, z + 3.4), (8, -3.1, z + 3.4), 0.07, segs=6)
        for x in range(-8, 9, 2):
            k.box("Rail", (x, -3.1, z + 1.7), (0.08, 0.08, 3.4))
        k.box("Rail", (0, -3.1, z + 0.3), (16.0, 0.1, 0.1))
        if f < 5:
            run = 12.0
            ang = math.degrees(math.atan2(12.0, run))
            sx = -2.0 if f % 2 else 2.0
            k.push(T(sx, -1.6, z + 6.0) @ Ry(ang if f % 2 else -ang))
            Ls2 = math.hypot(12.0, run)
            k.box("Rail", (0, -0.75, 0), (Ls2, 0.12, 0.5))
            k.box("Rail", (0, 0.75, 0), (Ls2, 0.12, 0.5))
            for i in range(15):
                k.box("Grate", (-Ls2 / 2 + 0.6 + i * (Ls2 - 1.2) / 14, 0, 0.1), (0.7, 1.4, 0.08))
            k.pop()
    k.pop()
    for z in L[1:6]:
        band(k, W, D, z + 0.4, 0.6, 0.18)
    k.box("Concrete", (0, 0, top + 0.3), (W, D, 0.6))
    parapet(k, W, D, top + 0.6, 1.8, 0.5)
    bz = top + 3.2
    for x in (-8.0, -2.7, 2.7, 8.0):
        k.box("Rail", (x, -6.0, (top + 0.6 + bz + 7) / 2), (0.35, 0.35, bz + 7 - top - 0.6))
        k.box("Rail", (x, -2.0, top + 3.6), (0.3, 0.3, 6.0))
        k.push(T(x, -4.0, top + 4.0) @ Rx(-38)); k.box("Rail", (0, 0, 0), (0.2, 0.2, 6.2)); k.pop()
    k.box("SignBox", (0, -6.2, bz + 3.5), (18.6, 0.6, 7.4), bevel=0.05)
    k.anchor("roofsign", (0, -6.6, bz + 3.5), (18.0, 0.1, 6.8))
    k.box("Grate", (0, -7.0, bz - 0.4), (18.6, 1.4, 0.15))
    for x in (-7.0, -2.3, 2.3, 7.0):
        k.cyl("Rail", (x, -6.6, bz - 0.3), (x, -8.4, bz - 1.0), 0.06, segs=6)
        k.box("Lamp", (x, -8.5, bz - 1.1), (0.7, 0.5, 0.3))
    water_tank(k, 5.5, 6.5, top + 0.6)
    k.col((0, 0, (top + 2.4) / 2), (W, D, top + 2.4))
    return k


def izakaya_front(k, xa, xb, za, zb, t):
    w = xb - xa
    cx = (xa + xb) / 2
    fy = t * 0.4
    k.box("Wood", (cx, fy, zb - 0.3), (w, 0.5, 0.6))
    k.box("Wood", (cx, fy, za + 0.3), (w, 0.5, 0.6))
    for x in (xa + 0.3, xb - 0.3):
        k.box("Wood", (x, fy - 0.1, (za + zb) / 2), (0.6, 0.7, zb - za))
    dl, dr = cx - 1.5, cx + 3.5
    # lattice either side of the sliding door
    for (a, b) in ((xa + 0.6, dl), (dr, xb - 0.6)):
        n = int((b - a) / 0.32)
        for i in range(n + 1):
            k.box("Wood", (a + (b - a) * i / n, fy - 0.15, (za + zb) / 2), (0.1, 0.12, zb - za - 1.2))
        k.box("Shoji", ((a + b) / 2, fy + 0.15, (za + zb) / 2), (b - a, 0.05, zb - za - 1.2))
        k.box("Wood", ((a + b) / 2, fy - 0.15, za + 3.5), (b - a, 0.14, 0.14))
    # sliding door: two panels, one half open
    for (x0, x1, dy) in ((dl, dl + 2.6, 0.0), (dl + 1.6, dl + 4.2, -0.2)):
        k.box("Wood", ((x0 + x1) / 2, fy + dy, za + 0.15 + 4.2), (x1 - x0, 0.15, 0.2))
        k.box("Wood", ((x0 + x1) / 2, fy + dy, za + 0.7), (x1 - x0, 0.15, 0.3))
        for x in (x0 + 0.1, x1 - 0.1):
            k.box("Wood", (x, fy + dy, za + 4.4), (0.2, 0.16, 8.4))
        for i in range(1, 6):
            k.box("Wood", ((x0 + x1) / 2, fy + dy - 0.03, za + 0.85 + i * 1.32), (x1 - x0, 0.06, 0.06))
        k.box("Shoji", ((x0 + x1) / 2, fy + dy + 0.02, za + 4.4), (x1 - x0 - 0.2, 0.03, 7.6))
    k.box("Lit", ((dl + dr) / 2, t + 1.2, (za + zb) / 2), (w, 0.1, zb - za))
    # noren on a rod
    k.cyl("Wood", (dl - 0.4, -0.5, za + 8.6), (dr + 0.4, -0.5, za + 8.6), 0.08, segs=8)
    for i in range(4):
        x0 = dl + i * (dr - dl) / 4
        k.box("Cloth", (x0 + (dr - dl) / 8, -0.5, za + 7.3), ((dr - dl) / 4 - 0.08, 0.05, 2.5))
    # red lanterns
    for x in (xa + 1.3, xb - 1.3):
        k.cyl("Rail", (x, -0.8, zb + 0.6), (x, -0.8, za + 9.6), 0.03, segs=6)
        k.sphere("Lantern", (x, -0.8, za + 8.6), 0.7, sub=2, sz=1.35)
        k.cyl("Wood", (x, -0.8, za + 9.5), (x, -0.8, za + 9.75), 0.42, segs=12)
        k.cyl("Wood", (x, -0.8, za + 7.5), (x, -0.8, za + 7.7), 0.42, segs=12)
        k.anchor("lantern", (x, -0.8, za + 8.6), (1.4, 1.4, 1.8))
    # menu board stand
    k.push(T(xb - 2.5, -2.2, za))
    k.box("Wood", (0, 0, 2.0), (1.6, 0.12, 2.8))
    k.box("Bezel", (0, -0.07, 2.2), (1.3, 0.03, 2.2))
    k.box("Wood", (0, 0.5, 1.4), (1.4, 0.08, 2.6))
    k.pop()
    k.box("Wood", (cx, -0.4, zb + 1.2), (w - 1.0, 0.4, 2.0), bevel=0.05)
    k.anchor("izakaya", (cx, -0.65, zb + 1.2), (w - 1.6, 0.1, 1.6))


def shop_low():
    k = Kit("WK_ShopLow", 55)
    W, D, t = 26.0, 20.0, 0.8
    L = [0.0, 14.0, 26.0, 38.0]
    top = L[-1]
    k.box("Concrete", (0, 0, 0.4), (W + 0.4, D + 0.4, 0.8))
    core(k, W, D, t, 0.8, top - 0.2)
    k.push(side('front', W, D))
    holes = [(-12.2, -0.4, 0.8, 11.0), (1.0, 12.2, 0.8, 11.0)]
    for f in (1, 2):
        for c in (-6.5, 6.5):
            holes.append((c - 4.5, c + 4.5, L[f] + 3.0, L[f] + 8.8))
    k.wall("Plaster", W, 0.8, top, t, holes)
    izakaya_front(k, -12.2, -0.4, 0.8, 11.0, t)
    shopfront(k, 1.0, 12.2, 0.8, 11.0, t, door_w=3.6, shutter=5.4, lit=False)
    k.box("SignBox", (6.6, -0.45, 12.4), (11.6, 0.6, 1.6))
    k.anchor("band", (6.6, -0.8, 12.4), (11.2, 0.1, 1.4))
    for f in (1, 2):
        for c in (-6.5, 6.5):
            st = window(k, c - 4.5, c + 4.5, L[f] + 3.0, L[f] + 8.8, t, mull=1)
            if st in ("dark", "lit") and k.rnd.random() < 0.6:
                for i in range(18):
                    k.box("Wood", (c, -0.35, L[f] + 8.6 - i * 0.18), (9.2, 0.04, 0.1))
        k.box("SignBox", (-W / 2 + 1.2, -0.9, L[f] + 6.0), (1.0, 1.4, 5.0), bevel=0.05)
        k.push(T(-W / 2 + 0.7, -0.9, L[f] + 6.0) @ Rz(90))
        k.anchor("small", (0, 0, 0), (1.2, 0.1, 4.6))
        k.pop()
    k.pop()
    for s in ('left', 'right', 'back'):
        k.push(side(s, W, D))
        Ls = W if s == 'back' else D - 2 * t
        holes = [(-3, 1, L[f] + 4.2, L[f] + 8.2) for f in (1, 2)]
        if s == 'back':
            holes.append((-2.0, 2.0, 0.8, 9.0))
        k.wall("Plaster", Ls, 0.8, top, t, holes)
        for h in holes[:2]:
            window(k, h[0], h[1], h[2], h[3], t, mull=0, glass="Panel")
        if s == 'back':
            door(k, -2.0, 2.0, 0.8, 9.0, t, kind="steel")
            ac_unit(k, 6.0, -1.0, 0.8)
            k.box("ACDark", (-7.0, -0.8, 1.6), (2.4, 1.4, 1.6), bevel=0.05)
        downpipe(k, Ls / 2 - 0.8, top + 1.4)
        k.pop()
    hisashi(k, -13.0, 0.0, 12.0, 0.0001)  # placeholder, replaced below
    k.groups.pop("Roof", None)
    k.push(T(0, -D / 2, 0))
    hisashi(k, -13.0, 0.4, 14.2, 2.6)
    k.pop()
    band(k, W, D, L[1], 0.6, 0.2)
    band(k, W, D, L[2], 0.6, 0.2)
    k.box("Concrete", (0, 0, top + 0.3), (W, D, 0.6))
    parapet(k, W, D, top + 0.6, 1.6, 0.5)
    for i in range(3):
        ac_unit(k, -8 + i * 3.4, 5.5, top + 0.6, yaw=180)
    k.col((0, 0, (top + 2.2) / 2), (W, D, top + 2.2))
    return k


def screen_tower():
    k = Kit("WK_ScreenTower", 66)
    W, D, t = 40.0, 34.0, 0.8
    L = [0.0, 16.0] + [16.0 + 12.0 * i for i in range(1, 8)]
    top = L[-1]
    k.box("Stone", (0, 0, 0.5), (W + 0.6, D + 0.6, 1.0), bevel=0.06)
    core(k, W, D, t, 1.0, top - 0.2)
    k.push(side('front', W, D))
    holes = [(-18.0, 18.0, 1.0, 13.0)]
    for f in range(1, len(L) - 1):
        for i in range(5):
            x0 = -18 + i * 7.2
            holes.append((x0 + 0.5, x0 + 6.7, L[f] + 1.4, L[f] + 10.6))
    k.wall("Stone", W, 1.0, top, t, holes)
    shopfront(k, -18.0, 18.0, 1.0, 13.0, t, door_w=6.0, lit=True)
    k.box("Frame", (0, -2.6, 14.0), (W - 2, 5.2, 0.6), bevel=0.08)
    for x in (-12, -4, 4, 12):
        k.box("Lamp", (x, -3.0, 13.66), (1.4, 1.4, 0.1))
    k.box("SignBox", (0, -0.5, 15.3), (W - 2, 0.6, 1.4))
    k.anchor("band", (0, -0.85, 15.3), (W - 3, 0.1, 1.2))
    for f in range(1, len(L) - 1):
        for i in range(5):
            x0 = -18 + i * 7.2
            window(k, x0 + 0.5, x0 + 6.7, L[f] + 1.4, L[f] + 10.6, t, mull=1, sill=False,
                   style=k.rnd.choice(["dark", "dark", "lit", "dark", "boards"]))
    for i in range(6):
        k.box("Frame", (-18 + i * 7.2, -0.45, (16 + top) / 2), (0.35, 0.9, top - 16))
    sw, sh, sz = 30.0, 17.0, 46.0
    k.box("Frame", (0, -1.7, sz + sh / 2), (sw + 1.4, 1.8, sh + 1.4), bevel=0.12, segs=2)
    k.box("Screen", (0, -2.65, sz + sh / 2), (sw, 0.1, sh))
    k.anchor("screen", (0, -2.75, sz + sh / 2), (sw, 0.1, sh))
    for x in (-12, 0, 12):
        k.box("Rail", (x, -0.8, sz + sh + 1.0), (0.3, 1.6, 0.3))
        k.box("Rail", (x, -0.8, sz - 1.0), (0.3, 1.6, 0.3))
    k.pop()
    for s in ('left', 'right', 'back'):
        k.push(side(s, W, D))
        Ls = W if s == 'back' else D - 2 * t
        n = 5 if s == 'back' else 4
        holes = []
        for f in range(1, len(L) - 1):
            for i in range(n):
                x0 = -Ls / 2 + 1.5 + i * (Ls - 3) / n
                holes.append((x0 + 0.6, x0 + (Ls - 3) / n - 0.6, L[f] + 2.4, L[f] + 9.6))
        if s == 'back':
            holes.append((-2.5, 2.5, 1.0, 10.0))
        k.wall("Stone", Ls, 1.0, top, t, holes)
        for h in holes:
            if h[2] > 5:
                window(k, h[0], h[1], h[2], h[3], t, mull=1, sill=False, style=k.rnd.choice(["dark", "dark", "lit", "curtain"]))
        if s == 'back':
            door(k, -2.5, 2.5, 1.0, 10.0, t, kind="steel")
        k.pop()
    for z in L[1:-1]:
        band(k, W, D, z + 0.3, 0.6, 0.2, "Frame")
    k.box("Concrete", (0, 0, top + 0.3), (W, D, 0.6))
    parapet(k, W, D, top + 0.6, 2.2, 0.6, g="Stone")
    for (x, y) in ((-W / 2 + 1, -D / 2 + 1), (W / 2 - 1, -D / 2 + 1)):
        k.box("Frame", (x, y, top + 6), (0.6, 0.6, 10.8))
    k.box("Frame", (0, -D / 2 + 1, top + 11.2), (W - 1, 0.6, 0.6))
    k.box("Frame", (0, -D / 2 + 1, top + 7.0), (W - 1, 0.4, 0.4))
    k.cyl("Rail", (8, 6, top + 0.6), (8, 6, top + 22), 0.25, segs=10, r2=0.08)
    k.sphere("RedLight", (8, 6, top + 22.2), 0.35, sub=1)
    for (x, y) in ((-W / 2 + 1, -D / 2 + 1), (W / 2 - 1, -D / 2 + 1)):
        k.sphere("RedLight", (x, y, top + 11.8), 0.3, sub=1)
    for i in range(5):
        ac_unit(k, -14 + i * 3.2, 10, top + 0.6, yaw=180)
    k.col((0, 0, (top + 2.8) / 2), (W, D, top + 2.8))
    return k


def arcade():
    k = Kit("WK_Arcade", 77)
    W, D, t = 34.0, 30.0, 0.8
    G, top = 15.0, 27.0
    iw, idp = W / 2 - t, D / 2 - t
    k.box("Concrete", (0, 0, 0.3), (W + 0.4, D + 0.4, 0.6))
    k.box("Floor", (0, 0, 0.62), (W - 2 * t, D - 2 * t, 0.04))
    k.col((0, 0, 0.3), (W, D, 0.6))
    core(k, W, D, t, G, top - 0.2)
    k.box("Ceiling", (0, 0, G - 0.4), (W - 2 * t, D - 2 * t, 0.8))
    k.col((0, 0, (G - 0.8 + top + 2.0) / 2), (W, D, top + 2.0 - G + 0.8))
    for i in range(5):
        k.box("Lights", (-12 + i * 6, 0, G - 0.86), (0.35, D - 4, 0.12))
    for j in range(4):
        k.box("Lights", (0, -10.5 + j * 7, G - 0.87), (W - 4, 0.25, 0.1))
    # interior lining
    k.box("Interior", (-iw + 0.05, 0, G / 2), (0.1, D - 2 * t, G - 1.0))
    k.box("Interior", (iw - 0.05, 0, G / 2), (0.1, D - 2 * t, G - 1.0))
    k.box("Interior", (0, idp - 0.05, G / 2), (W - 2 * t, 0.1, G - 1.0))
    for (x, y) in ((-6.0, -4.0), (6.0, -4.0)):
        k.box("Interior", (x, y, G / 2), (1.6, 1.6, G - 1.0), bevel=0.08)
        k.box("Lights", (x, y, 4.0), (1.7, 1.7, 0.12))
        k.col((x, y, G / 2), (1.6, 1.6, G))
    for z in (2.0, 9.0):
        k.box("Lights", (-iw + 0.12, 0, z), (0.06, D - 3, 0.12))
        k.box("Lights", (iw - 0.12, 0, z), (0.06, D - 3, 0.12))
    for y in (-6.0, 0.0, 6.0):
        k.anchor("poster", (iw - 0.2, y, 6.0), (0.1, 3.4, 4.6)) if False else None
    # prize counter at the back right
    k.box("Counter", (9.0, idp - 2.0, 1.9), (10.0, 2.4, 2.6), bevel=0.06)
    k.box("Glass", (9.0, idp - 2.0, 3.6), (10.0, 2.4, 0.8))
    k.box("Frame", (9.0, idp - 2.0, 3.25), (10.2, 2.6, 0.1))
    k.box("Lights", (9.0, idp - 3.25, 2.9), (10.0, 0.1, 0.12))
    k.col((9.0, idp - 2.0, 2.0), (10.0, 2.4, 4.0))
    k.anchor("counter", (9.0, idp - 0.2, 7.0), (9.0, 0.1, 2.0))
    k.box("Door", (-9.0, idp - 0.15, 4.6), (3.6, 0.2, 7.8))
    k.box("Lamp", (-9.0, idp - 0.3, 9.0), (1.4, 0.1, 0.5))
    # cabinet / crane / vending anchors (piece origin at the floor; floor top z = 0.64)
    for i in range(7):
        x = -9.0 + i * 3.0
        k.anchor("cabinet", (x, 0.8, 0.64), (2.6, 3.2, 5.5))
        k.push(T(x, 4.2, 0.64) @ Rz(180))
        k.anchor("cabinet", (0, 0, 0), (2.6, 3.2, 5.5))
        k.pop()
    for i in range(5):
        k.push(T(-iw + 2.0, -9.0 + i * 4.2, 0.64) @ Rz(90))
        k.anchor("crane", (0, 0, 0), (3.6, 3.6, 7.2))
        k.pop()
    for i in range(3):
        k.push(T(iw - 1.4, -9.0 + i * 4.0, 0.64) @ Rz(-90))
        k.anchor("vending", (0, 0, 0), (3, 2, 7))
        k.pop()
    # front
    k.push(side('front', W, D))
    holes = [(-15.4, 15.4, 0.6, 12.4), (-14.0, 14.0, G + 2.0, G + 9.0)]
    k.wall("Tile", W, 0.6, top, t, holes)
    fy = t * 0.4
    k.box("Frame", (0, fy, 12.25), (30.8, 0.3, 0.3))
    k.box("Frame", (0, fy, 9.6), (30.8, 0.3, 0.24))
    for x in (-15.3, -10.0, -4.2, 4.2, 10.0, 15.3):
        k.box("Frame", (x, fy, 6.5), (0.22, 0.34, 11.8))
    for (a, b) in ((-15.3, -4.2), (4.2, 15.3)):
        k.box("Frame", ((a + b) / 2, fy, 1.0), (b - a, 0.3, 0.8))
        k.box("Glass", ((a + b) / 2, fy + 0.04, 5.3), (b - a, 0.05, 8.4))
        k.box("Glass", ((a + b) / 2, fy + 0.5, 5.3), (4.0, 0.05, 8.4))  # door leaf slid open behind
    k.box("Glass", (0, fy + 0.04, 10.95), (30.8, 0.05, 2.4))
    k.box("Frame", (0, -0.1, 0.62), (8.4, 1.0, 0.06))
    k.box("Panel", (0, -1.0, G + 5.5), (W - 1.0, 0.25, 9.6))
    for x in range(-16, 17, 4):
        k.box("Frame", (x, -1.2, G + 5.5), (0.2, 0.2, 9.6))
    k.box("SignBox", (0, -1.0, G + 5.5), (W - 2.6, 0.5, 7.4))
    k.anchor("arcadesign", (0, -1.32, G + 5.5), (W - 3.0, 0.1, 7.0))
    k.box("SignBox", (0, -0.9, 13.6), (W, 0.8, 1.7))
    k.anchor("band", (0, -1.35, 13.6), (W - 1, 0.1, 1.4))
    k.box("Lights", (0, -1.36, 12.7), (W, 0.08, 0.12))
    k.col((-9.8, 0.4, 6.5), (11.2, 0.8, 12.0))
    k.col((9.8, 0.4, 6.5), (11.2, 0.8, 12.0))
    k.col((0, 0.4, 11.0), (8.4, 0.8, 3.0))
    k.col((-16.2, 0.4, 6.5), (1.6, 0.8, 12.0))
    k.col((16.2, 0.4, 6.5), (1.6, 0.8, 12.0))
    k.col((0, 0.4, (12.4 + top) / 2 + 1), (W, 0.8, top - 12.4 + 2))
    k.pop()
    for s in ('left', 'right', 'back'):
        k.push(side(s, W, D))
        Ls = W if s == 'back' else D - 2 * t
        holes = [(-2.0, 2.0, 0.6, 8.6)] if s == 'back' else []
        k.wall("Tile", Ls, 0.6, top, t, [(-Ls / 2 + 3, Ls / 2 - 3, G + 3.0, G + 8.0)] if s != 'back' else holes)
        if s != 'back':
            window(k, -Ls / 2 + 3, Ls / 2 - 3, G + 3.0, G + 8.0, t, mull=4, style="dark")
        else:
            door(k, -2.0, 2.0, 0.6, 8.6, t, kind="steel")
            ac_unit(k, 8.0, -1.0, 0.6)
            ac_unit(k, 11.0, -1.0, 0.6)
        downpipe(k, Ls / 2 - 0.8, top + 1.6)
        k.col((0, t / 2, (0.6 + top + 2) / 2), (Ls, t, top + 1.4))
        k.pop()
    k.box("Concrete", (0, 0, top + 0.3), (W, D, 0.6))
    parapet(k, W, D, top + 0.6, 1.6, 0.5)
    for i in range(4):
        ac_unit(k, -10 + i * 3.2, 8, top + 0.6, yaw=180)
    return k


def cabinet():
    k = Kit("WK_Cabinet", 88)
    prof = [(-0.9, 0.0), (1.6, 0.0), (1.6, 4.9), (1.2, 5.5), (-0.35, 5.5), (-0.15, 4.65), (0.15, 4.55),
            (-0.45, 3.05), (-1.6, 2.8), (-1.6, 2.35), (-0.9, 2.2)]
    k.prism("Body", prof, 'x', -1.18, 1.18)
    for sx in (-1, 1):
        a, b = sx * 1.18, sx * 1.3
        k.prism("Side", prof, 'x', min(a, b), max(a, b))
    # screen (tilted back)
    ang = math.degrees(math.atan2(0.6, 1.5))
    k.push(T(0, -0.15, 3.8) @ Rx(-ang))
    k.box("Bezel", (0, -0.02, 0), (2.3, 0.06, 1.62))
    k.box("Screen", (0, -0.06, 0), (2.0, 0.04, 1.4))
    k.anchor("screen", (0, -0.1, 0), (2.0, 0.1, 1.4))
    k.pop()
    # marquee (leans forward)
    k.push(T(0, -0.25, 5.075) @ Rx(math.degrees(math.atan2(0.2, 0.85))))
    k.box("Marquee", (0, -0.03, 0), (2.3, 0.06, 0.78))
    k.anchor("marquee", (0, -0.08, 0), (2.2, 0.1, 0.7))
    k.pop()
    # control panel
    pang = math.degrees(math.atan2(0.25, 1.15))
    k.push(T(0, -1.025, 2.925) @ Rx(pang))
    k.box("CtrlPanel", (0, 0, 0.03), (2.36, 1.18, 0.06))
    for px in (-0.6, 0.55):
        k.cyl("Rubber", (px - 0.15, 0.1, 0.06), (px - 0.15, 0.1, 0.1), 0.15, segs=16)
        k.cyl("Rail", (px - 0.15, 0.1, 0.06), (px - 0.15, 0.1, 0.45), 0.03, segs=8)
        k.sphere("Ball", (px - 0.15, 0.1, 0.5), 0.11, sub=2)
        for j in range(2):
            for i in range(3):
                k.cyl("Buttons", (px + 0.2 + i * 0.2, -0.1 + j * 0.22, 0.06), (px + 0.2 + i * 0.2, -0.1 + j * 0.22, 0.12), 0.07, segs=14)
    k.cyl("Buttons", (0.0, 0.35, 0.06), (0.0, 0.35, 0.1), 0.05, segs=12)
    k.pop()
    # coin door, speakers, feet
    k.box("Bezel", (0, -0.92, 1.15), (0.9, 0.05, 1.2))
    for x in (-0.18, 0.18):
        k.box("Marquee", (x, -0.95, 1.45), (0.1, 0.04, 0.24))
    for x in (-0.85, 0.85):
        k.box("Bezel", (x, -0.3, 4.62), (0.5, 0.08, 0.14))
    for (x, y) in ((-1.0, -0.7), (1.0, -0.7), (-1.0, 1.4), (1.0, 1.4)):
        k.cyl("Rubber", (x, y, 0.0), (x, y, 0.08), 0.12, segs=8)
    k.col((0, 0, 2.75), (2.6, 3.2, 5.5))
    return k


def crane():
    k = Kit("WK_Crane", 99)
    w = 3.6
    k.box("Body", (0, 0, 1.3), (w, w, 2.6), bevel=0.12, segs=2)
    k.box("Side", (0, -1.81, 1.3), (w - 0.6, 0.04, 2.0))
    k.box("Bezel", (1.0, -1.83, 1.45), (1.2, 0.06, 1.2))
    k.box("Glass", (1.0, -1.86, 1.45), (1.0, 0.04, 1.0))
    k.box("CtrlPanel", (-0.7, -1.95, 2.45), (1.6, 0.6, 0.25), bevel=0.05)
    k.cyl("Rail", (-1.0, -2.0, 2.55), (-1.0, -2.0, 2.95), 0.035, segs=8)
    k.sphere("Ball", (-1.0, -2.0, 3.0), 0.12, sub=2)
    k.cyl("Buttons", (-0.3, -2.0, 2.55), (-0.3, -2.0, 2.62), 0.13, segs=16)
    gz0, gz1 = 2.6, 6.2
    for (x, y) in ((-1.7, -1.7), (1.7, -1.7), (-1.7, 1.7), (1.7, 1.7)):
        k.box("Frame", (x, y, (gz0 + gz1) / 2), (0.2, 0.2, gz1 - gz0))
    gc = (gz0 + gz1) / 2
    k.box("Glass", (0, -1.72, gc), (3.2, 0.05, gz1 - gz0))
    k.box("Glass", (0, 1.72, gc), (3.2, 0.05, gz1 - gz0))
    k.box("Glass", (-1.72, 0, gc), (0.05, 3.2, gz1 - gz0))
    k.box("Glass", (1.72, 0, gc), (0.05, 3.2, gz1 - gz0))
    k.box("Marquee", (0, 0, gz1 + 0.5), (w, w, 1.0), bevel=0.1, segs=2)
    k.anchor("marquee", (0, -1.86, gz1 + 0.5), (3.2, 0.1, 0.8))
    k.box("Rail", (0, 0, gz1 - 0.15), (3.3, 0.12, 0.12))
    k.box("Rail", (0.4, 0, gz1 - 0.3), (0.3, 3.3, 0.12))
    k.cyl("Rail", (0.4, -0.3, gz1 - 0.35), (0.4, -0.3, gz1 - 1.3), 0.02, segs=6)
    k.cyl("Rail", (0.4, -0.3, gz1 - 1.3), (0.4, -0.3, gz1 - 1.6), 0.18, segs=12)
    for a in range(3):
        r = math.radians(a * 120)
        x0, y0 = 0.4 + math.cos(r) * 0.15, -0.3 + math.sin(r) * 0.15
        x1, y1 = 0.4 + math.cos(r) * 0.45, -0.3 + math.sin(r) * 0.45
        k.cyl("Rail", (x0, y0, gz1 - 1.6), (x1, y1, gz1 - 2.2), 0.03, segs=6)
        k.cyl("Rail", (x1, y1, gz1 - 2.2), (x0 + (x1 - x0) * 0.5, y0 + (y1 - y0) * 0.5, gz1 - 2.6), 0.03, segs=6)
    k.box("Bezel", (1.05, -1.0, 2.9), (0.9, 0.9, 0.6))
    for i in range(26):
        x = k.rnd.uniform(-1.4, 0.4)
        y = k.rnd.uniform(-1.4, 1.4)
        k.sphere("Prize", (x, y, 2.85 + k.rnd.uniform(0, 0.4)), k.rnd.uniform(0.26, 0.4), sub=1, sz=0.8)
    k.col((0, 0, 3.6), (3.6, 3.9, 7.2))
    return k


def underpass():
    k = Kit("WK_Underpass", 111)
    W, y0, y1, depth, t = 13.0, -14.0, 14.0, 10.0, 0.8
    Lw = y1 - y0
    for sx in (-1, 1):
        x = sx * (W / 2 - t / 2)
        k.box("Tile", (x, 0, (-depth - 0.6 + 1.0) / 2), (t, Lw, depth + 1.6))
        k.col((x, 0, (-depth - 0.6 + 1.0) / 2), (t, Lw, depth + 1.6))
        k.box("Trim", (x, 0, 1.1), (t + 0.3, Lw, 0.2))
        k.box("Glass", (x, 0, 2.5), (0.06, Lw, 2.6))
        for y in range(int(y0), int(y1) + 1, 4):
            k.box("Frame", (x, y, 2.5), (0.16, 0.16, 2.8))
        k.cyl("Frame", (x, y0, 3.9), (x, y1, 3.9), 0.1, segs=10)
        k.col((x, 0, 2.5), (0.4, Lw, 2.8))
        for y in (-8.0, -2.0, 4.0, 10.0):
            z = -depth + 7.5 if y > 5 else -max(0.5, (y - y0) * 10.0 / 20.8) + 5.0
            k.box("Lamp", (x - sx * 0.45, y, z), (0.1, 1.2, 0.4))
        k.box("Lights", (x - sx * 0.42, 0, -depth + 0.4), (0.06, Lw, 0.1))
    # end wall (bottom) + shutter + balustrade above the street
    k.box("Tile", (0, y1 - t / 2, (-depth - 0.6 + 1.0) / 2), (W, t, depth + 1.6))
    k.col((0, y1 - t / 2, (-depth - 0.6 + 1.0) / 2), (W, t, depth + 1.6))
    k.box("Glass", (0, y1 - t / 2, 2.5), (W, 0.06, 2.6))
    k.cyl("Frame", (-W / 2, y1 - t / 2, 3.9), (W / 2, y1 - t / 2, 3.9), 0.1, segs=10)
    k.col((0, y1 - t / 2, 2.5), (W, 0.4, 2.8))
    k.box("Shutter", (0, y1 - t - 0.3, -depth + 3.9), (8.4, 0.6, 0.8))
    for i in range(22):
        k.box("Shutter", (0, y1 - t - 0.1, -depth + 3.4 - i * 0.32 + 0.16), (8.0, 0.12, 0.28), bevel=0.04)
    k.box("SignBox", (0, y1 - t - 0.3, -depth + 5.4), (8.0, 0.4, 1.4))
    k.anchor("b1sign", (0, y1 - t - 0.55, -depth + 5.4), (7.6, 0.1, 1.2))
    # stairs (left half)
    n = 13
    rise, run = depth / n, 1.6
    for i in range(n):
        ztop = -(i + 1) * rise
        yc = y0 + i * run + run / 2
        k.box("Stone", (-3.15, yc, ztop - 0.4), (5.9, run, 0.8))
        k.box("Nosing", (-3.15, y0 + i * run + 0.12, ztop + 0.01), (5.9, 0.24, 0.04))
    sl = math.degrees(math.atan2(depth, n * run))
    Lr = math.hypot(depth, n * run)
    k.push(T(-3.15, y0 + n * run / 2, -depth / 2) @ Rx(-sl))
    k.col((0, 0, -0.5), (5.9, Lr, 1.0), ramp=True)
    k.pop()
    yb = y0 + n * run
    k.box("Stone", (0, (yb + y1 - t) / 2, -depth - 0.3), (W - 2 * t, y1 - t - yb, 0.6))
    k.col((0, (yb + y1 - t) / 2 - 0.5, -depth - 0.3), (W - 2 * t, y1 - t - yb + 1, 0.6))
    # escalators (right half): two 2.4-wide escalators, 30 degrees
    ez = depth
    erun = ez / math.tan(math.radians(30))
    ey0 = y0 + 2.0
    for ex in (1.6, 4.4):
        k.box("Grate", (ex, y0 + 1.0, -0.15), (2.4, 2.0, 0.3))
        k.box("Grate", (ex, ey0 + erun + 1.0, -ez - 0.15), (2.4, 2.0, 0.3))
        steps = 25
        for i in range(steps):
            f = (i + 0.5) / steps
            k.box("Grate", (ex, ey0 + erun * f, -ez * f - 0.2), (2.0, erun / steps, 0.4))
            k.box("Rubber", (ex, ey0 + erun * f - erun / steps / 2 + 0.05, -ez * f + 0.01), (2.0, 0.06, 0.04))
        k.push(T(ex, ey0 + erun / 2, -ez / 2) @ Rx(-30))
        Le = erun / math.cos(math.radians(30))
        for sx in (-1, 1):
            k.box("Frame", (sx * 1.25, 0, 0.3), (0.12, Le + 3.0, 1.0))
            k.box("Glass", (sx * 1.25, 0, 1.6), (0.05, Le + 2.0, 1.8))
            k.box("Rubber", (sx * 1.25, 0, 2.6), (0.18, Le + 2.4, 0.16), bevel=0.06)
        k.col((0, 0, -0.5), (2.4, Le, 1.0), ramp=True)
        k.pop()
        k.col((ex, y0 + 1.0, -0.15), (2.4, 2.0, 0.3))
        k.col((ex, ey0 + erun + 1.0, -ez - 0.15), (2.4, 2.0, 0.3))
    k.box("Frame", (0.2, 0, -depth / 2), (0.4, Lw - 2, depth))
    k.box("Stone", (3.0, (ey0 + erun + 2.0 + y1 - t) / 2, -depth - 0.3), (6.0, y1 - t - ey0 - erun - 2.0, 0.6))
    # glass canopy: arched ribs every 4 studs, glass strips, neon under the ribs
    cz0, rise_c = 8.5, 2.0
    segs = 8
    def arc_pt(i):
        a = math.pi * i / segs
        return (-math.cos(a) * W / 2, cz0 + math.sin(a) * rise_c)
    ribs = [y0 + 0.5 + j * 4.0 for j in range(6)]
    for y in ribs:
        for sx in (-1, 1):
            k.cyl("Frame", (sx * (W / 2 - 0.4), y, 1.0), (sx * (W / 2 - 0.4), y, cz0), 0.16, segs=10)
        for i in range(segs):
            (xa, za), (xb, zb) = arc_pt(i), arc_pt(i + 1)
            k.cyl("Frame", (xa, y, za), (xb, y, zb), 0.14, segs=8)
            k.cyl("Lights", (xa, y, za - 0.2), (xb, y, zb - 0.2), 0.05, segs=6)
    for i in range(segs):
        (xa, za), (xb, zb) = arc_pt(i), arc_pt(i + 1)
        L2 = math.hypot(xb - xa, zb - za)
        a = math.degrees(math.atan2(zb - za, xb - xa))
        k.push(T((xa + xb) / 2, (ribs[0] + ribs[-1]) / 2, (za + zb) / 2 + 0.1) @ Ry(-a))
        k.box("Glass", (0, 0, 0), (L2, ribs[-1] - ribs[0], 0.06))
        k.pop()
    for sx in (-1, 1):
        k.box("Frame", (sx * (W / 2 - 0.4), (ribs[0] + ribs[-1]) / 2, cz0), (0.3, ribs[-1] - ribs[0], 0.3))
    k.box("SignBox", (0, y0 - 0.2, cz0 - 1.0), (W - 1.6, 0.5, 1.6))
    k.anchor("band", (0, y0 - 0.5, cz0 - 1.0), (W - 2.0, 0.1, 1.4))
    k.box("Trim", (0, y0 - 0.15, 0.1), (W, 0.3, 0.2))
    return k


def pole():
    k = Kit("WK_Pole", 121)
    H = 34.0
    k.cyl("Concrete", (0, 0, -0.5), (0, 0, H), 0.62, segs=16, r2=0.42)
    k.cyl("Concrete", (0, 0, H), (0, 0, H + 0.3), 0.42, segs=16, r2=0.25)
    for i in range(16):
        z = 7.5 + i * 1.2
        a = math.radians(90 if i % 2 else -90)
        k.cyl("Rail", (0, 0, z), (math.cos(a) * 1.0, math.sin(a) * 1.0, z), 0.05, segs=6)
    for (z, Lc) in ((H - 1.2, 6.0), (H - 3.6, 5.0)):
        k.box("Rail", (0, -0.62, z), (Lc, 0.3, 0.35))
        k.box("Rail", (0, -0.45, z - 0.3), (0.5, 0.5, 0.9))
        for sx in (-1, 1):
            k.push(T(sx * Lc / 4, -0.62, z - 0.9) @ Ry(sx * 55)); k.box("Rail", (0, 0, 0), (0.08, 0.08, Lc * 0.55)); k.pop()
        for x in (-Lc / 2 + 0.4, -Lc / 4, Lc / 4, Lc / 2 - 0.4):
            k.cyl("Insulator", (x, -0.62, z + 0.18), (x, -0.62, z + 0.8), 0.1, segs=10)
            for j in range(3):
                k.cyl("Insulator", (x, -0.62, z + 0.3 + 0.17 * j), (x, -0.62, z + 0.37 + 0.17 * j), 0.2, segs=12)
            k.anchor("wire", (x, -0.62, z + 0.85), (0.2, 0.2, 0.2))
    k.box("Rail", (0, 1.0, H - 7.4), (1.2, 1.6, 0.25))
    k.cyl("Tank", (0, 1.6, H - 9.9), (0, 1.6, H - 7.3), 0.85, segs=22)
    k.cyl("Tank", (0, 1.6, H - 7.3), (0, 1.6, H - 7.0), 0.85, segs=22, r2=0.62)
    for i in range(10):
        a = math.radians(i * 36)
        k.box("Tank", (math.cos(a) * 0.9, 1.6 + math.sin(a) * 0.9, H - 8.6), (0.1, 0.1, 2.2))
    for x in (-0.35, 0.35):
        k.cyl("Insulator", (x, 1.6, H - 7.0), (x, 1.6, H - 6.3), 0.1, segs=10)
    k.cyl("Pipe", (0.35, 1.6, H - 6.3), (0.4, -0.5, H - 3.4), 0.03, segs=6)
    k.cyl("Rail", (0, -0.4, 16.0), (0, -4.5, 17.4), 0.09, segs=8)
    k.box("Rail", (0, -4.8, 17.4), (0.6, 1.2, 0.35), bevel=0.08)
    k.box("Lamp", (0, -4.8, 17.18), (0.42, 0.9, 0.08))
    k.anchor("light", (0, -4.8, 17.0), (0.4, 0.4, 0.4))
    k.box("SignBox", (0, -0.62, 9.5), (0.8, 0.06, 2.2))
    k.anchor("poletag", (0, -0.7, 9.5), (0.7, 0.1, 2.0))
    k.box("Trim", (0, -0.62, 5.6), (0.7, 0.06, 0.9))
    k.cyl("Pipe", (0.5, 0.45, 2.0), (0.5, 0.45, H - 8.0), 0.08, segs=8)
    for z in range(4, int(H - 9), 5):
        k.cyl("Rail", (0.0, 0.0, z), (0.5, 0.45, z), 0.03, segs=6)
    k.col((0, 0, H / 2), (1.3, 1.3, H))
    return k


def vsign():
    k = Kit("WK_VertSign", 131)
    H, Wd, Th = 12.0, 2.8, 1.0
    yc = -(0.6 + Wd / 2)
    k.box("SignBox", (0, yc, H / 2), (Th, Wd, H), bevel=0.08, segs=2)
    for sx in (-1, 1):
        k.box("SignFace", (sx * (Th / 2 + 0.01), yc, H / 2), (0.04, Wd - 0.3, H - 0.3))
        for zz in (0.1, H - 0.1):
            k.box("SignEdge", (sx * (Th / 2 + 0.03), yc, zz), (0.05, Wd, 0.1))
        for yy in (yc - Wd / 2 + 0.05, yc + Wd / 2 - 0.05):
            k.box("SignEdge", (sx * (Th / 2 + 0.03), yy, H / 2), (0.05, 0.1, H))
        k.push(T(sx * (Th / 2 + 0.07), yc, H / 2) @ Rz(90 if sx > 0 else -90))
        k.anchor("face", (0, 0, 0), (Wd - 0.3, 0.1, H - 0.3))
        k.pop()
    for z in (1.0, H - 1.0):
        k.box("Rail", (0, -0.35, z), (0.3, 0.7, 0.3))
        k.box("Rail", (0, -0.05, z), (1.2, 0.1, 0.9))
        for x in (-0.4, 0.4):
            k.cyl("Rail", (x, 0, z - 0.3), (x, -0.12, z - 0.3), 0.05, segs=6)
    k.box("SignBox", (0, yc, H + 0.15), (Th + 0.2, Wd + 0.2, 0.3), bevel=0.05)
    k.cyl("Pipe", (0, -0.2, H - 1.4), (0, -0.2, 0.8), 0.06, segs=6)
    return k


def hsign():
    k = Kit("WK_HangSign", 141)
    k.box("Rail", (0, -0.05, 0), (0.8, 0.1, 0.8))
    k.box("Rail", (0, -1.8, 0.1), (0.14, 3.5, 0.14))
    k.push(T(0, -0.9, -0.55) @ Rx(-30)); k.box("Rail", (0, 0, 0), (0.08, 0.08, 1.9)); k.pop()
    yc = -2.2
    for y in (yc - 0.9, yc + 0.9):
        for i in range(4):
            k.box("Rail", (0, y, -0.15 - i * 0.18), (0.06, 0.06, 0.16))
    k.box("SignBox", (0, yc, -1.6), (0.5, 2.6, 1.6), bevel=0.05)
    for sx in (-1, 1):
        k.box("SignFace", (sx * 0.26, yc, -1.6), (0.03, 2.4, 1.4))
        k.push(T(sx * 0.3, yc, -1.6) @ Rz(90 if sx > 0 else -90))
        k.anchor("face", (0, 0, 0), (2.4, 0.1, 1.4))
        k.pop()
    return k


PIECES = {
    "WK_Walkup_A": walkup_a, "WK_Walkup_B": walkup_b, "WK_House": house, "WK_ShopTall": shop_tall,
    "WK_ShopLow": shop_low, "WK_ScreenTower": screen_tower, "WK_Arcade": arcade, "WK_Cabinet": cabinet,
    "WK_Crane": crane, "WK_Underpass": underpass, "WK_Pole": pole, "WK_VertSign": vsign, "WK_HangSign": hsign,
}


# ------------------------------------------------------------------ output
_mats = {}


def mat(g):
    m = _mats.get(g)
    if m is None:
        m = bpy.data.materials.new("WK_" + g)
        c = COLORS.get(g, (0.8, 0.0, 0.8))
        m.diffuse_color = (c[0], c[1], c[2], 1.0)
        _mats[g] = m
    return m


def clear_scene():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for me in list(bpy.data.meshes):
        bpy.data.meshes.remove(me)
    for c in list(bpy.data.cameras):
        bpy.data.cameras.remove(c)


def build_objects(k):
    col = bpy.context.scene.collection
    objs, tris = [], {}
    for g, b in k.groups.items():
        bmesh.ops.triangulate(b, faces=b.faces[:])
        uvl = b.loops.layers.uv.verify()
        for f in b.faces:
            n = f.normal
            ax = max(range(3), key=lambda i: abs(n[i]))
            for l in f.loops:
                co = l.vert.co
                if ax == 0: u, v = co.y, co.z
                elif ax == 1: u, v = co.x, co.z
                else: u, v = co.x, co.y
                l[uvl].uv = (u * UVS, v * UVS)
        faces = list(b.faces)
        nt = len(faces)
        if nt <= MAXTRI:
            parts = [(g, b)]
        else:
            parts = []
            chunks = math.ceil(nt / MAXTRI)
            for ci in range(chunks):
                nb = bmesh.new()
                uv2 = nb.loops.layers.uv.verify()
                vm = {}
                for f in faces[ci * MAXTRI:(ci + 1) * MAXTRI]:
                    vs = []
                    for v in f.verts:
                        if v not in vm:
                            vm[v] = nb.verts.new(v.co)
                        vs.append(vm[v])
                    try:
                        nf = nb.faces.new(vs)
                    except ValueError:
                        continue
                    for ln, lo in zip(nf.loops, f.loops):
                        ln[uv2].uv = lo[uvl].uv
                parts.append((g + str(ci + 1), nb))
        for (nm, bb) in parts:
            me = bpy.data.meshes.new(k.name + "_" + nm)
            bb.to_mesh(me)
            ob = bpy.data.objects.new(k.name + "_" + nm, me)
            col.objects.link(ob)
            me.materials.append(mat(g))
            objs.append(ob)
            tris[nm] = len(me.polygons)
    for (nm, p) in (("MarkO", (0, 0, 0)), ("MarkUp", (0, 0, 10)), ("MarkFwd", (0, -10, 0))):
        b = bmesh.new()
        bmesh.ops.create_cube(b, size=0.2)
        for v in b.verts:
            v.co += Vector(p)
        me = bpy.data.meshes.new(k.name + "_" + nm)
        b.to_mesh(me)
        b.free()
        ob = bpy.data.objects.new(k.name + "_" + nm, me)
        col.objects.link(ob)
        me.materials.append(mat("Core"))
        objs.append(ob)
    return objs, tris


def export(k, objs):
    for o in bpy.context.scene.objects:
        o.select_set(False)
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    path = os.path.join(OUT, k.name + ".fbx")
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={'MESH'},
                             apply_scale_options='FBX_SCALE_UNITS', axis_forward='-Z', axis_up='Y',
                             mesh_smooth_type='FACE', use_mesh_modifiers=True, add_leaf_bones=False, bake_anim=False)
    return path


def preview(k, objs, suffix="", dirv=(-0.55, -1.0, 0.45), dist=1.15):
    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_WORKBENCH'
    sh = sc.display.shading
    sh.light = 'STUDIO'
    sh.color_type = 'MATERIAL'
    sh.show_shadows = True
    sh.show_cavity = True
    sc.render.resolution_x = 960
    sc.render.resolution_y = 720
    mn = Vector((1e9, 1e9, 1e9))
    mx = Vector((-1e9, -1e9, -1e9))
    for o in objs:
        for v in o.data.vertices:
            for i in range(3):
                mn[i] = min(mn[i], v.co[i]); mx[i] = max(mx[i], v.co[i])
    c = (mn + mx) / 2
    size = (mx - mn).length
    cd = bpy.data.cameras.new("cam")
    cd.lens = 35
    cd.clip_end = 5000
    cam = bpy.data.objects.new("cam", cd)
    sc.collection.objects.link(cam)
    cam.location = c + Vector(dirv).normalized() * size * dist
    cam.rotation_euler = (c - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.camera = cam
    sc.render.filepath = os.path.join(PREV, k.name + suffix + ".png")
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam, do_unlink=True)


def run(names):
    summary = {}
    for nm in names:
        clear_scene()
        k = PIECES[nm]()
        objs, tris = build_objects(k)
        path = export(k, objs)
        preview(k, objs)
        if nm in ("WK_Arcade", "WK_Underpass"):
            preview(k, objs, "_b", dirv=(0.3, -1.0, 1.4), dist=0.9)
        man = {"name": k.name, "groups": tris, "colliders": k.colliders, "anchors": k.anchors, "fbx": path}
        with open(os.path.join(MAN, k.name + ".json"), "w") as f:
            json.dump(man, f)
        summary[nm] = {"tris": sum(tris.values()), "groups": len(tris), "colliders": len(k.colliders), "anchors": len(k.anchors)}
        print("BUILT", nm, json.dumps(summary[nm]))
    return summary


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["all"]
    names = list(PIECES.keys()) if (not argv or argv[0] == "all") else argv
    s = run(names)
    print("SUMMARY", json.dumps(s))
