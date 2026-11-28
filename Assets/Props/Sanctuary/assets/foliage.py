"""Foliage cards on the foliage atlas (alpha cut-out). Every card is modelled on both sides
(Roblox draws one side only). Quadrants: grass (0,0.5)-(0.5,1), reeds (0.5,0.5)-(1,1),
fern (0,0)-(0.5,0.5), ivy (0.5,0)-(1,0.5)  [UV origin bottom-left]."""
import math, random
import bmesh
from mathutils import Vector, Matrix
from kit import Asset, M, TAU

Q = {"grass": (0.0, 0.5), "reeds": (0.5, 0.5), "fern": (0.0, 0.0), "ivy": (0.5, 0.0)}


def card(quad, w, h, rows=4, bend=0.0, droop=0.0, u0=0.0, u1=1.0, v0=0.0, v1=1.0):
    """Vertical card in the XZ plane, base at z=0, bending forward (-Y) by `bend` at the tip,
    droop: tip falls back down (ferns). Both faces built."""
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new("UVMap")
    qu, qv = Q[quad]
    front, back = [], []
    for j in range(rows + 1):
        t = j / rows
        y = -bend * t * t
        z = h * t - droop * t ** 3
        front.append([bm.verts.new((-w / 2 + w * i, y, z)) for i in (0, 1)])
        # back side: its own verts 0.006 behind (bmesh needs distinct verts; survives the export weld)
        back.append([bm.verts.new((-w / 2 + w * i, y + 0.006, z)) for i in (0, 1)])

    def uv(i, j):
        return Vector((qu + 0.5 * (u0 + (u1 - u0) * i), qv + 0.5 * (v0 + (v1 - v0) * j / rows)))
    for j in range(rows):
        a, b, c, d = front[j][0], front[j][1], front[j + 1][1], front[j + 1][0]
        f = bm.faces.new((a, b, c, d))
        for l, (i, jj) in zip(f.loops, ((0, j), (1, j), (1, j + 1), (0, j + 1))):
            l[uvl].uv = uv(i, jj)
        a, b, c, d = back[j][0], back[j][1], back[j + 1][1], back[j + 1][0]
        f = bm.faces.new((d, c, b, a))
        for l, (i, jj) in zip(f.loops, ((0, j + 1), (1, j + 1), (1, j), (0, j))):
            l[uvl].uv = uv(i, jj)
    bm.normal_update()
    return bm


def clump(name, quad, n, w, h, seed, tilt=10.0, bend=0.6, rows=4, spread=0.35):
    A = Asset(name, seed=seed)
    r = random.Random(seed)
    for k in range(n):
        ang = TAU * k / n + r.uniform(-0.3, 0.3)
        ww = w * r.uniform(0.8, 1.1)
        hh = h * r.uniform(0.8, 1.15)
        off = Vector((r.uniform(-spread, spread), r.uniform(-spread, spread), 0))
        m = Matrix.Translation(off) @ Matrix.Rotation(ang, 4, 'Z') @ Matrix.Rotation(math.radians(r.uniform(-tilt, tilt)), 4, 'X')
        A.add(card(quad, ww, hh, rows, bend * r.uniform(0.4, 1.2)), "foliage", m, uv="keep")
    A.meta["surface"] = {"AlphaMode": "Transparency", "DoubleSidedModelled": True}
    return A


def fern(seed=201):
    A = Asset("Fern", seed=seed)
    r = random.Random(seed)
    for k in range(9):
        ang = TAU * k / 9 + r.uniform(-0.2, 0.2)
        L = r.uniform(2.4, 3.2)
        m = Matrix.Rotation(ang, 4, 'Z') @ Matrix.Rotation(math.radians(-55 + r.uniform(-10, 10)), 4, 'X')
        A.add(card("fern", 1.3, L, 6, bend=0.0, droop=L * 0.35), "foliage", m, uv="keep")
    A.meta["surface"] = {"AlphaMode": "Transparency", "DoubleSidedModelled": True}
    return A


def ivy_curtain(seed=211, w=4.0, h=6.0):
    """Hanging ivy for torii beams, walls and terrace edges: top edge at z=0, hangs down."""
    A = Asset("Ivy_Curtain", seed=seed)
    r = random.Random(seed)
    cols = 3
    for c in range(cols):
        for layer in range(2):
            x = -w / 2 + w * (c + 0.5) / cols + r.uniform(-0.3, 0.3)
            hh = h * r.uniform(0.6, 1.0)
            m = Matrix.Translation((x, -0.08 - layer * 0.12, -hh)) @ Matrix.Rotation(math.radians(r.uniform(-4, 4)), 4, 'Y')
            A.add(card("ivy", w / cols * 1.25, hh, 5, bend=-0.25), "foliage", m, uv="keep")
    A.meta["surface"] = {"AlphaMode": "Transparency", "DoubleSidedModelled": True}
    A.meta["pivot"] = "top edge centre (hang from a beam)"
    return A


BUILDERS = {"Grass_Clump": lambda: clump("Grass_Clump", "grass", 6, 3.0, 3.0, 181),
            "Grass_Tall": lambda: clump("Grass_Tall", "grass", 8, 3.6, 4.8, 183, bend=0.9),
            "Reeds_Clump": lambda: clump("Reeds_Clump", "reeds", 5, 2.4, 5.6, 191, tilt=6, bend=0.4),
            "Fern": fern, "Ivy_Curtain": ivy_curtain}


# ------------------------------------------------------------------ conifers (conifer atlas: left = cedar, right = fir)
def spray_card(half, length, width, rows=5, droop=0.25):
    """Flat branch spray lying outward along +X from the trunk, drooping; both faces."""
    u0 = 0.0 if half == "cedar" else 0.5
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new("UVMap")
    rowsF, rowsB = [], []
    for j in range(rows + 1):
        t = j / rows
        x = length * t
        z = -droop * length * t * t
        rowsF.append([bm.verts.new((x, -width / 2 + width * i, z)) for i in (0, 1)])
        rowsB.append([bm.verts.new((x, -width / 2 + width * i, z - 0.006)) for i in (0, 1)])
    for j in range(rows):
        for grid, flip in ((rowsF, False), (rowsB, True)):
            a, b, c, d = grid[j][0], grid[j][1], grid[j + 1][1], grid[j + 1][0]
            quad = (a, b, c, d) if not flip else (d, c, b, a)
            uvs = {a: (0, j), b: (1, j), c: (1, j + 1), d: (0, j + 1)}
            f = bm.faces.new(quad)
            for l in f.loops:
                i, jj = uvs[l.vert]
                l[uvl].uv = Vector((u0 + 0.5 * i, jj / rows))
    bm.normal_update()
    return bm


def conifer(name, height, half, seed, base_spread=11.0, whorls=13):
    from kit import sh_lathe
    A = Asset(name, seed=seed)
    r = random.Random(seed)
    # trunk: tapered, slightly bent, flared root
    A.add(sh_lathe([(1.5, -0.6), (1.2, 0.4), (0.95, 1.6), (0.85, height * 0.35), (0.55, height * 0.75), (0.12, height)], 12), "wood", uv="cyl")
    for k in range(5):  # root flares
        a = TAU * k / 5 + r.uniform(-0.2, 0.2)
        from kit import sh_tube_path
        A.add(sh_tube_path([Vector((0, 0, 1.6)), Vector((math.cos(a) * 1.3, math.sin(a) * 1.3, 0.5)), Vector((math.cos(a) * 2.2, math.sin(a) * 2.2, -0.3))], [0.6, 0.45, 0.2], sides=8), "wood")
    z0 = height * 0.22
    for w in range(whorls):
        t = w / (whorls - 1)
        z = z0 + (height - z0 - 1.5) * t
        L = base_spread * (1 - t) ** 0.9 + 2.0
        n = 6 if t < 0.7 else 4
        phase = r.uniform(0, TAU)
        for k in range(n):
            a = phase + TAU * k / n + r.uniform(-0.25, 0.25)
            m = Matrix.Translation((0, 0, z)) @ Matrix.Rotation(a, 4, 'Z') @ Matrix.Rotation(math.radians(r.uniform(-12, 6)), 4, 'Y')
            A.add(spray_card(half, L * r.uniform(0.85, 1.1), L * 0.55 + 1.0, droop=0.22 + 0.1 * (1 - t)), "conifer", m, uv="keep")
            if t < 0.85:  # a second, steeper layer so the crown reads full from below
                m2 = Matrix.Translation((0, 0, z + 1.0)) @ Matrix.Rotation(a + TAU / n / 2, 4, 'Z') @ Matrix.Rotation(math.radians(-22), 4, 'Y')
                A.add(spray_card(half, L * 0.7, L * 0.4 + 0.8, droop=0.15), "conifer", m2, uv="keep")
    # leader at the top
    A.add(spray_card(half, 3.0, 1.6, droop=-0.1), "conifer", Matrix.Translation((0, 0, height - 1.0)) @ Matrix.Rotation(math.radians(-80), 4, 'Y'), uv="keep")
    A.meta["surface"] = {"AlphaMode": "Transparency", "DoubleSidedModelled": True}
    return A


BUILDERS.update({"Cedar_Tall": lambda: conifer("Cedar_Tall", 62.0, "cedar", 301, base_spread=12.0, whorls=15),
                 "Fir_Medium": lambda: conifer("Fir_Medium", 38.0, "fir", 311, base_spread=9.0, whorls=11)})
