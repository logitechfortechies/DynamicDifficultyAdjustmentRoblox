"""Stone lanterns (toro): Kasuga (tall hexagonal), Yukimi (snow-viewing, wide umbrella), Oki (small)."""
import math
from mathutils import Vector
import bmesh
from kit import Asset, sh_lathe, sh_cyl, sh_box, sh_beam_path, sh_ball, M, TAU


def sh_poly_lathe(profile, sides=6, sub=6, phase=None, lift=None):
    """Like sh_lathe but on a regular polygon outline with `sub` verts per side.
    profile: (corner_radius, z). lift(ring_index, corner_factor) -> (dz, dr) for curled roofs."""
    if phase is None:
        phase = math.pi / sides
    seg = sides * sub
    sector = TAU / sides
    bm = bmesh.new()
    rings = []
    for ri, (r, z) in enumerate(profile):
        ring = []
        for i in range(seg):
            a = phase + TAU * i / seg
            delta = (a - phase) % sector
            d = r * math.cos(math.pi / sides) / math.cos(delta - math.pi / sides) if r > 0 else 0.0
            cf = 1.0 - min(delta, sector - delta) / (sector / 2)
            dz, dr = lift(ri, cf) if lift else (0.0, 0.0)
            d += dr
            ring.append(bm.verts.new((d * math.cos(a), d * math.sin(a), z + dz)))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for i in range(seg):
            j = (i + 1) % seg
            try:
                bm.faces.new((a[i], a[j], b[j], b[i]))
            except ValueError:
                pass
    if profile[0][0] > 1e-4:
        bm.faces.new(list(reversed(rings[0])))
    if profile[-1][0] > 1e-4:
        bm.faces.new(rings[-1])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bm.normal_update()
    return bm


def hex_firebox(A, z0, z1, r, mat="stone", open_sides=(1, 4), moss=0.0, sides=6):
    """Hexagonal fire chamber: corner posts, sill and lintel rings, solid carved panels,
    open window sides with a paper screen set back (lit from inside in Roblox)."""
    h = z1 - z0
    ap = r * math.cos(math.pi / sides)          # apothem
    side_len = 2 * r * math.sin(math.pi / sides)
    A.add(sh_poly_lathe([(r * 1.02, z0), (r * 1.02, z0 + 0.14)], sides, 2), mat, bev=0.03, moss=moss)
    A.add(sh_poly_lathe([(r * 1.02, z1 - 0.14), (r * 1.02, z1)], sides, 2), mat, bev=0.03, moss=moss)
    for i in range(sides):
        a = math.pi / sides + TAU * i / sides           # corner angle
        c = Vector((math.cos(a), math.sin(a), 0)) * (r * 0.93)
        A.add(sh_box(0.2, 0.2, z0 + 0.14, z1 - 0.14), mat, M((c.x, c.y, 0), (0, 0, a)), bev=0.03)
        mid = TAU * i / sides + TAU / sides                # side normal angle
        rot = (0, 0, mid + math.pi / 2)
        n = Vector((math.cos(mid), math.sin(mid), 0))
        inner_h = h - 0.28
        if i in open_sides:
            # window: two thin mullions + paper pane set back
            for k in (-1, 1):
                p = n * (ap * 0.96) + Vector((-n.y, n.x, 0)) * (k * side_len * 0.18)
                A.add(sh_box(0.06, 0.08, z0 + 0.14, z1 - 0.14), mat, M((p.x, p.y, 0), rot))
            p = n * (ap * 0.82)
            A.add(sh_box(side_len * 0.8, 0.03, z0 + 0.16, z1 - 0.16), "paper", M((p.x, p.y, 0), rot), smooth=False)
        else:
            p = n * (ap * 0.9)
            A.add(sh_box(side_len * 0.82, 0.16, z0 + 0.14, z1 - 0.14), mat, M((p.x, p.y, 0), rot), bev=0.025)
            # carved roundel (sun / moon) on the panel
            disc = sh_cyl(0.19, 0.17, 0.0, 0.05, 16)
            A.add(disc, mat, M((n.x * (ap * 0.98), n.y * (ap * 0.98), z0 + h * 0.55), (math.pi / 2, 0, mid - math.pi / 2)))
    # inner glow core (paper), visible through the windows
    A.add(sh_poly_lathe([(r * 0.62, z0 + 0.15), (r * 0.62, z1 - 0.15)], sides, 1), "paper", smooth=False)
    A.meta.setdefault("lights", []).append({"pos_studs_roblox": [0, round((z0 + z1) / 2, 2), 0], "range": 14, "brightness": 1.4, "color": [255, 196, 130]})


def curled_roof(A, z0, z1, r_eave, r_top, sides=6, curl=0.22, mat="stone", moss=0.6, thick=0.22):
    """Concave hexagonal kasa with warabite curls at the corners."""
    prof = []
    steps = 9
    for k in range(steps + 1):
        t = k / steps
        r = r_eave + (r_top - r_eave) * (1 - (1 - t) ** 1.8)   # concave sweep
        z = z0 + thick + (z1 - z0 - thick) * t
        prof.append((r, z))
    under = [(r_eave * 0.82, z0), (r_eave, z0 + 0.02)]

    def lift(ri, cf):
        # eave ring rises toward each corner (curl), fading up the roof
        if ri >= len(under) + 4:
            return 0.0, 0.0
        w = max(0.0, 1.0 - ri / (len(under) + 4))
        return curl * (cf ** 4) * w * 1.6, 0.12 * (cf ** 4) * w
    A.add(sh_poly_lathe(under + prof, sides, 8, lift=lift), mat, moss=moss, bev=0.0)


def jewel(A, z0, scale=1.0, mat="stone", moss=0.3):
    s = scale
    A.add(sh_lathe([(0.0, z0), (0.28 * s, z0), (0.3 * s, z0 + 0.12 * s), (0.18 * s, z0 + 0.2 * s), (0.22 * s, z0 + 0.26 * s), (0.0, z0 + 0.26 * s)], 16), mat, moss=moss)
    A.add(sh_lathe([(0.0, z0 + 0.24 * s), (0.2 * s, z0 + 0.3 * s), (0.27 * s, z0 + 0.45 * s), (0.22 * s, z0 + 0.6 * s), (0.1 * s, z0 + 0.74 * s), (0.0, z0 + 0.86 * s)], 18), mat, moss=moss)


def kasuga():
    A = Asset("Lantern_Kasuga", seed=3)
    A.bake = True
    # kiso: base slab + lotus-petal step
    A.add(sh_poly_lathe([(1.45, 0.0), (1.45, 0.32), (1.3, 0.38)], 6, 6), "stone", moss=0.45, bev=0.05)
    A.add(sh_poly_lathe([(1.22, 0.38), (1.05, 0.56), (0.62, 0.72), (0.52, 0.8)], 6, 8), "stone", moss=0.5)
    for i in range(12):  # lotus petals
        a = TAU * i / 12
        A.add(sh_ball(0.22, 10, 6, 0.55), "stone", M((math.cos(a) * 0.86, math.sin(a) * 0.86, 0.46), (0, 0.5, a), (1.6, 0.9, 1.0)), moss=0.4)
    # sao: round shaft with a central knot ring
    A.add(sh_lathe([(0.5, 0.78), (0.42, 0.95), (0.4, 2.0), (0.47, 2.06), (0.47, 2.2), (0.4, 2.26), (0.38, 3.3), (0.46, 3.5)], 28, cap0=False, cap1=False), "stone", uv="cyl", moss=0.15)
    # chudai: flared hex platform
    A.add(sh_poly_lathe([(0.48, 3.48), (0.85, 3.7), (1.12, 3.9), (1.18, 4.08), (1.1, 4.16), (0.95, 4.22)], 6, 6), "stone", moss=0.55)
    hex_firebox(A, 4.22, 5.45, 0.9, moss=0.3)
    curled_roof(A, 5.45, 6.55, 1.62, 0.32, curl=0.26, moss=0.7)
    jewel(A, 6.5, 1.05, moss=0.25)
    return A


def yukimi():
    A = Asset("Lantern_Yukimi", seed=5)
    A.bake = True
    legs = 3
    for i in range(legs):
        a = TAU * i / legs + math.pi / 2
        out = Vector((math.cos(a), math.sin(a), 0))
        pts = [out * 1.55 + Vector((0, 0, 0.0)), out * 1.42 + Vector((0, 0, 0.5)), out * 1.12 + Vector((0, 0, 1.0)), out * 0.72 + Vector((0, 0, 1.38)), out * 0.42 + Vector((0, 0, 1.52))]
        A.add(sh_beam_path(pts, [0.42, 0.38, 0.34, 0.3, 0.3], [0.34, 0.32, 0.3, 0.28, 0.28]), "stone", bev=0.06, moss=0.4)
        A.add(sh_cyl(0.3, 0.25, 0.0, 0.12, 12), "stone", M((out.x * 1.55, out.y * 1.55, 0)))
    A.add(sh_lathe([(0.0, 1.45), (0.7, 1.45), (0.95, 1.58), (0.98, 1.7), (0.85, 1.76), (0.0, 1.76)], 6, math.pi / 6), "stone", moss=0.5)
    hex_firebox(A, 1.76, 2.66, 0.72, open_sides=(1, 4), moss=0.2)
    # the wide umbrella kasa (round, slightly hexed), thick rim, snow-catching top
    prof = [(1.4, 2.64), (2.25, 2.7), (2.32, 2.82), (2.2, 2.94), (1.7, 3.12), (1.0, 3.36), (0.45, 3.52), (0.3, 3.56)]

    def lift(ri, cf):
        return (0.12 * cf ** 3, 0.05 * cf ** 3) if ri <= 3 else (0.0, 0.0)
    A.add(sh_poly_lathe(prof, 6, 10, lift=lift), "stone", moss=0.8)
    jewel(A, 3.52, 0.9, moss=0.4)
    return A


def oki():
    """Small placed lantern for path edges and rock tops (square body, pyramid cap)."""
    A = Asset("Lantern_Oki", seed=9)
    A.bake = True
    A.add(sh_poly_lathe([(0.62, 0.0), (0.62, 0.18), (0.5, 0.26)], 4, 4, phase=math.pi / 4), "stone", moss=0.5, bev=0.03)
    A.add(sh_poly_lathe([(0.32, 0.26), (0.3, 0.9), (0.42, 1.0)], 4, 4, phase=math.pi / 4), "stone", moss=0.2)
    A.add(sh_poly_lathe([(0.6, 1.0), (0.62, 1.12)], 4, 4, phase=math.pi / 4), "stone", moss=0.6, bev=0.03)
    hex_firebox(A, 1.12, 1.82, 0.56, open_sides=(0, 2), sides=4)
    prof = [(0.92, 1.82), (0.95, 1.9), (0.72, 2.12), (0.3, 2.4), (0.12, 2.46)]

    def lift(ri, cf):
        return (0.08 * cf ** 4, 0.04 * cf ** 4) if ri <= 1 else (0.0, 0.0)
    A.add(sh_poly_lathe(prof, 4, 8, phase=math.pi / 4, lift=lift), "stone", moss=0.8)
    jewel(A, 2.42, 0.7, moss=0.4)
    return A


BUILDERS = {"Lantern_Kasuga": kasuga, "Lantern_Yukimi": yukimi, "Lantern_Oki": oki}
