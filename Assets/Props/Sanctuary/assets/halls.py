"""Hero buildings: Main_Hall (two-storey pavilion, blue columns, high platform, refs 7/9)
and Pagoda (five tiers, the skyline landmark in the fog)."""
import math
from mathutils import Vector
from kit import Asset, sh_box, sh_cyl, sh_lathe, sh_beam_path, M, TAU
from roofs import roof
from shrines import terrace, steps, balustrade, shoji, deck, column, timber_wall


def bracket(A, x, y, z, out=Vector((0, -1, 0)), mat="wood", accent="lacquer_red", scale=1.0):
    """Simplified tokyo bracket set on a column top: bearing block, two stacked arms, small blocks."""
    s = scale
    A.add(sh_box(1.3 * s, 1.3 * s, z, z + 0.55 * s, x, y), mat, bev=0.06)
    side = Vector((-out.y, out.x, 0))
    for lvl, (L, h) in enumerate(((3.0, 0.5), (4.4, 0.5))):
        z0 = z + 0.55 * s + lvl * 0.95 * s
        A.add(sh_box((abs(side.x) * L + abs(out.x) * 0.5) * s, (abs(side.y) * L + abs(out.y) * 0.5) * s, z0, z0 + h * s, x, y), accent, bev=0.04)
        A.add(sh_box((abs(out.x) * L + abs(side.x) * 0.5) * s, (abs(out.y) * L + abs(side.y) * 0.5) * s, z0, z0 + h * s, x, y), accent, bev=0.04)
        for k in (-1, 0, 1):
            for v in (side, out):
                p = Vector((x, y, 0)) + v * (k * L / 2 * s)
                A.add(sh_box(0.75 * s, 0.75 * s, z0 + h * s, z0 + (h + 0.42) * s, p.x, p.y), mat, bev=0.04)


def main_hall():
    A = Asset("Main_Hall", seed=41)
    pz = 3.8                                         # platform top
    terrace(A, -17.5, 17.5, -14.5, 14.5, pz, moss=0.4)
    steps(A, 0.0, -14.8, 9.0, pz, 5, tread=1.3)
    # wooden balustrade round the platform (gap for the stair)
    e = 16.6
    fy = -13.6
    balustrade(A, [(-5.2, fy), (-e, fy), (-e, 13.6), (e, 13.6), (e, fy), (5.2, fy)], pz, h=2.5)
    # ground storey: outer colonnade of blue columns, lit lattice core
    H1 = 10.6
    xs = [-12.0, -7.2, -2.4, 2.4, 7.2, 12.0]
    ys = [-10.0, -3.4, 3.4, 10.0]
    for x in xs:
        for y in (ys[0], ys[-1]):
            column(A, x, y, pz, pz + H1, r=0.82)
    for y in ys[1:-1]:
        for x in (xs[0], xs[-1]):
            column(A, x, y, pz, pz + H1, r=0.82)
    # tie beams on the colonnade
    for y in (ys[0], ys[-1]):
        A.add(sh_box(24.8, 0.9, pz + H1 - 1.4, pz + H1 - 0.5, 0, y), "lacquer_red", bev=0.05)
        A.add(sh_box(25.4, 1.2, pz + H1 - 0.5, pz + H1 + 0.3, 0, y), "wood", bev=0.05)
    for x in (xs[0], xs[-1]):
        A.add(sh_box(0.9, 20.8, pz + H1 - 1.4, pz + H1 - 0.5, x, 0), "lacquer_red", bev=0.05)
        A.add(sh_box(1.2, 21.4, pz + H1 - 0.5, pz + H1 + 0.3, x, 0), "wood", bev=0.05)
    for x in xs:
        bracket(A, x, ys[0], pz + H1 + 0.3, Vector((0, -1, 0)), scale=0.8)
        bracket(A, x, ys[-1], pz + H1 + 0.3, Vector((0, 1, 0)), scale=0.8)
    # inner sanctum (lit lattice walls, open front doors) under the upper storey
    fz = pz
    W, D = 7.2, 6.0
    timber_wall(A, (-W, -D), (W, -D), fz, fz + H1 - 1.4, [("window", 0.4, 4.4, 1.6, 7.6), ("door", 4.8, 9.6, 0, 8.0), ("window", 10.0, 14.0, 1.6, 7.6)], frame="lacquer_red")
    timber_wall(A, (W, -D), (W, D), fz, fz + H1 - 1.4, [("window", 1.2, 5.6, 1.6, 7.6), ("window", 6.4, 10.8, 1.6, 7.6)], frame="lacquer_red")
    timber_wall(A, (W, D), (-W, D), fz, fz + H1 - 1.4, [], frame="lacquer_red")
    timber_wall(A, (-W, D), (-W, -D), fz, fz + H1 - 1.4, [("window", 1.2, 5.6, 1.6, 7.6), ("window", 6.4, 10.8, 1.6, 7.6)], frame="lacquer_red")
    deck(A, -W, W, -D, D, fz + 0.5, plank=1.2)
    A.add(sh_box(2 * W, 2 * D, fz + H1 - 1.9, fz + H1 - 1.4, 0, 0), "wood")
    # lower skirt roof, flat where the upper storey stands
    z1 = pz + H1 + 2.4
    roof(A, 0, 0, a=16.6, b=14.2, z_eave=z1, H=3.4, sori=1.5, upturn=1.4, spacing=1.0, tile_h=0.22, res=3,
         wall_a=12.0, wall_b=10.0, plateau=5.6)
    # upper storey on the plateau
    uz = z1 + 3.4 + 0.25
    deck(A, -10.6, 10.6, -8.0, 8.0, uz + 0.3, plank=1.2)
    H2 = 8.0
    uxs = [-8.4, -2.8, 2.8, 8.4]
    for x in uxs:
        for y in (-6.4, 6.4):
            column(A, x, y, uz + 0.3, uz + H2, r=0.62, base="lacquer_red")
    for y in (-2.1, 2.1):
        for x in (uxs[0], uxs[-1]):
            column(A, x, y, uz + 0.3, uz + H2, r=0.62, base="lacquer_red")
    balustrade(A, [(-10.2, -7.6), (10.2, -7.6), (10.2, 7.6), (-10.2, 7.6), (-10.2, -7.6)], uz + 0.3, h=2.0, mat="lacquer_red")
    # lit lattice screens between the inner upper columns (front and back), banners hang inside
    for y, sgn in ((-6.4, 1), (6.4, -1)):
        for x0, x1 in zip(uxs, uxs[1:]):
            m = M((0, y, 0))
            shoji(A, m, x0 + 0.65, x1 - 0.65, uz + 0.4, uz + H2 - 1.6, depth=0.0, frame="lacquer_red", cell_u=0.7, cell_z=1.0)
    for x, y in ((-5.6, -5.2), (0.0, -5.2), (5.6, -5.2)):
        A.add(sh_box(1.8, 0.08, uz + 2.2, uz + H2 - 1.0, x, y + 0.6), "paper", smooth=False)   # hanging banners
    A.add(sh_box(18.0, 14.0, uz + H2 - 0.6, uz + H2, 0, 0), "wood")
    for x in uxs:
        bracket(A, x, -6.4, uz + H2, Vector((0, -1, 0)), scale=0.7)
        bracket(A, x, 6.4, uz + H2, Vector((0, 1, 0)), scale=0.7)
    roof(A, 0, 0, a=14.0, b=11.0, z_eave=uz + H2 + 2.0, H=6.8, sori=1.6, upturn=1.6, spacing=1.0, tile_h=0.22, res=3,
         wall_a=8.4, wall_b=6.4, kind="irimoya", gable_m=4.8)
    A.meta["lights"] = [{"pos_studs_roblox": [x, round(pz + 5, 2), 0], "range": 24, "brightness": 1.5, "color": [255, 186, 120]} for x in (-4, 4)] + \
        [{"pos_studs_roblox": [0, round(uz + 4, 2), 0], "range": 24, "brightness": 1.3, "color": [255, 186, 120]}]
    A.meta["interior"] = {"floor_y": round(pz + 0.5, 2), "use": "shrine altar (purify) inside the sanctum; komainu pair at the stair foot"}
    return A


def pagoda():
    A = Asset("Pagoda", seed=47)
    pz = 2.4
    terrace(A, -11.5, 11.5, -11.5, 11.5, pz, moss=0.5)
    steps(A, 0.0, -11.8, 6.0, pz, 2, tread=1.2, cheeks=False)
    z = pz
    w = 7.0
    tiers = 5
    for i in range(tiers):
        h = 8.0 if i == 0 else 5.6
        # corner + intermediate columns
        for sx in (-1, 1):
            for sy in (-1, 1):
                A.add(sh_cyl(0.55, 0.5, z, z + h, 16), "lacquer_red", M((sx * w, sy * w, 0)), uv="cyl")
        # walls: plaster panels with a central red door (studded) on each face
        for k in range(4):
            ang = k * math.pi / 2
            m = M((0, 0, 0), (0, 0, ang))
            A.add(sh_box(2 * w - 1.0, 0.4, z, z + h - 0.9, 0, -w + 0.05), "plaster", m)
            dw = min(3.2, w * 0.7)
            A.add(sh_box(dw, 0.5, z, z + h * 0.72, 0, -w - 0.05), "lacquer_red", m, bev=0.04)
            for r in range(3):
                for c in range(-2, 3):
                    A.add(sh_ball(0.09, 6, 4) if False else sh_cyl(0.1, 0.06, 0, 0.12, 6), "bronze",
                          m @ M((c * dw / 6, -w - 0.3, z + h * 0.72 * (0.25 + 0.25 * r)), (math.pi / 2, 0, 0)))
            A.add(sh_box(2 * w + 0.6, 0.7, z + h - 0.9, z + h, 0, -w), "wood", m, bev=0.04)
        # bracket clusters at the corners and mid-sides
        for sx, sy, out in ((-1, -1, Vector((0, -1, 0))), (1, -1, Vector((0, -1, 0))), (-1, 1, Vector((0, 1, 0))), (1, 1, Vector((0, 1, 0)))):
            bracket(A, sx * w, sy * w, z + h, out, scale=0.62)
        a = w + 3.6 - i * 0.15
        roof(A, 0, 0, a=a, b=a, z_eave=z + h + 1.5, H=2.4, sori=1.5, upturn=1.3, spacing=0.95, tile_h=0.2,
             res=3 if i == 0 else 2, wall_a=w, wall_b=w, plateau=a - (w - 1.1 if i < tiers - 1 else 0.6) if i < tiers - 1 else None,
             ridge=False)
        z = z + h + 1.5 + 2.4 + 0.1
        w = w - 1.15
    # sorin spire: base, nine bronze rings, water flame, jewel
    top = z - 0.6
    A.add(sh_lathe([(1.6, top), (1.6, top + 0.8), (1.0, top + 1.3), (0.6, top + 1.6)], 8, math.pi / 8), "roof_tile", bev=0.0)
    A.add(sh_cyl(0.32, 0.26, top + 1.5, top + 11.5, 16), "bronze", uv="cyl")
    for k in range(9):
        zz = top + 2.4 + k * 0.85
        A.add(sh_lathe([(0.3, zz), (0.95, zz + 0.05), (1.0, zz + 0.2), (0.3, zz + 0.25)], 20), "bronze")
    A.add(sh_lathe([(0.3, top + 10.3), (1.1, top + 10.8), (0.9, top + 11.4), (0.3, top + 11.6)], 12), "bronze")
    A.add(sh_lathe([(0.0, top + 11.5), (0.45, top + 11.7), (0.5, top + 12.1), (0.25, top + 12.5), (0.0, top + 12.9)], 14), "bronze")
    A.meta["lights"] = [{"pos_studs_roblox": [0, round(pz + 5, 2), 0], "range": 18, "brightness": 1.2, "color": [255, 186, 120]}]
    return A


BUILDERS = {"Main_Hall": main_hall, "Pagoda": pagoda}
