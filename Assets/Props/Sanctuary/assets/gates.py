"""Torii (red myojin and mossy stone) and the Korean roofed gate (iljumun)."""
import math
from mathutils import Vector
from kit import Asset, sh_cyl, sh_box, sh_beam_path, sh_lathe, M, TAU
from roofs import roof


def _torii(A, mat_pillar, mat_top, mat_tie, span=15.0, height=20.0, r=0.95, moss=0.0, stone=False):
    lean = math.radians(1.6)
    for s in (-1, 1):
        x = s * span / 2
        # pillar with inward lean (lathe along local Z, rotated about Y)
        A.add(sh_lathe([(r * 1.05, 0.0), (r, 0.3), (r * 0.86, height - 1.2), (r * 0.9, height - 0.6)], 28, cap0=True, cap1=True),
              mat_pillar, M((x, 0, 0), (0, -s * lean, 0)), uv="cyl", moss=moss * 0.3)
        # base: black sleeve (red) or plinth stone (stone)
        if stone:
            A.add(sh_lathe([(r * 1.5, 0.0), (r * 1.5, 0.5), (r * 1.25, 0.8), (r * 1.1, 1.0)], 6, math.pi / 6), "stone", M((x, 0, 0)), moss=moss)
        else:
            A.add(sh_lathe([(r * 1.18, 0.0), (r * 1.18, 1.6), (r * 1.08, 1.75)], 28), "lacquer_black", M((x, 0, 0)), uv="cyl")
            A.add(sh_lathe([(r * 1.45, -0.05), (r * 1.45, 0.25), (r * 1.25, 0.4)], 6, math.pi / 6), "stone", M((x, 0, 0)), moss=0.5)
        # daiwa ring at the top
        top_x = x - s * math.sin(lean) * (height - 0.6)
        A.add(sh_cyl(r * 1.08, r * 1.08, height - 0.9, height - 0.25, 28), mat_tie if not stone else mat_pillar, M((top_x, 0, 0)), uv="cyl")
    # nuki: tie beam through both pillars, ends protrude
    zn = height * 0.74
    A.add(sh_box(span + 4.6, 0.8, zn, zn + 1.15), mat_tie, bev=0.06, moss=moss)
    # gakuzuka strut + plaque
    zs = height - 0.25
    A.add(sh_box(0.95, 0.75, zn + 1.15, zs), mat_tie, bev=0.05)
    A.add(sh_box(2.0, 0.25, zn + 1.5, zs - 0.4, cy=-0.5), "lacquer_black" if not stone else "stone", bev=0.06)
    A.add(sh_box(1.6, 0.1, zn + 1.75, zs - 0.65, cy=-0.66), "wood")
    # shimaki (straight) + kasagi (curved, upturned ends)
    A.add(sh_box(span + 6.0, 1.05, zs, zs + 0.95), mat_tie, bev=0.06, moss=moss * 0.5)
    half = span / 2 + 4.3
    pts, ws, hs = [], [], []
    n = 32
    for i in range(n + 1):
        t = -1 + 2 * i / n
        x = t * half
        sag = 0.9 * abs(t) ** 2.4 + 0.5 * max(0.0, abs(t) - 0.8) ** 1.5 * 6
        pts.append(Vector((x, 0, zs + 0.95 + 0.62 + sag)))
        ws.append(1.5 - 0.25 * abs(t))
        hs.append(1.25 - 0.3 * abs(t))
    A.add(sh_beam_path(pts, ws, hs), mat_top, bev=0.1, moss=moss)


def torii_red():
    A = Asset("Torii_Red", seed=12)
    _torii(A, "lacquer_red", "lacquer_black", "lacquer_red")
    return A


def torii_stone():
    A = Asset("Torii_Stone", seed=14)
    _torii(A, "stone", "stone", "stone", span=14.0, height=18.0, r=1.15, moss=0.75, stone=True)
    return A


def gate_korean():
    """Iljumun: two lacquered pillars on stone plinths, double lintels, bracket clusters,
    big tiled hip roof with swept corners and plaster ridge banding."""
    A = Asset("Gate_Korean", seed=21)
    span, ph = 9.0, 10.4
    for s in (-1, 1):
        x = s * span / 2
        A.add(sh_lathe([(1.35, 0.0), (1.35, 0.55), (1.1, 0.8), (1.0, 0.95)], 8, math.pi / 8), "stone", M((x, 0, 0)), moss=0.5, bev=0.04)
        A.add(sh_lathe([(0.82, 0.95), (0.86, 3.0), (0.84, 7.0), (0.76, ph)], 28, cap0=True, cap1=True), "lacquer_red", M((x, 0, 0)), uv="cyl")
        # front/back raking struts (dwitgidung) for stability, a Korean gate signature
        for d in (-1, 1):
            p0 = Vector((x, d * 3.0, 0.6)); p1 = Vector((x, d * 0.6, 6.2))
            A.add(sh_beam_path([p0, p1], 0.42, 0.42), "wood", bev=0.05, seg=1)
            A.add(sh_lathe([(0.6, 0.0), (0.6, 0.4), (0.45, 0.6)], 8, math.pi / 8), "stone", M((x, d * 3.0, 0)), moss=0.6)
    # lintels (changbang / pyeongbang) with protruding ends
    A.add(sh_box(span + 2.8, 0.9, ph - 1.9, ph - 0.9), "lacquer_red", bev=0.06)
    A.add(sh_box(span + 3.4, 1.15, ph - 0.7, ph + 0.3), "lacquer_red", bev=0.06)
    A.add(sh_box(span + 2.0, 1.5, ph + 0.3, ph + 0.62), "wood", bev=0.05)
    # bracket clusters (gongpo): stacked bearing blocks and cantilever arms
    for bx in (-span / 2, -span / 6, span / 6, span / 2):
        z = ph + 0.62
        A.add(sh_box(1.2, 1.2, z, z + 0.55, cx=bx), "wood", bev=0.06)
        A.add(sh_box(0.55, 3.6, z + 0.55, z + 1.05, cx=bx), "lacquer_red", bev=0.05)
        A.add(sh_box(2.8, 0.55, z + 0.55, z + 1.05, cx=bx), "lacquer_red", bev=0.05)
        for cy_ in (-1.5, 0.0, 1.5):
            A.add(sh_box(0.8, 0.8, z + 1.05, z + 1.4, cx=bx, cy=cy_), "wood", bev=0.05)
        A.add(sh_box(0.55, 5.0, z + 1.4, z + 1.9, cx=bx), "lacquer_red", bev=0.05)
        for cy_ in (-2.2, 0.0, 2.2):
            A.add(sh_box(0.8, 0.8, z + 1.9, z + 2.25, cx=bx, cy=cy_), "wood", bev=0.05)
    A.add(sh_box(span + 3.0, 0.9, ph + 2.55, ph + 3.0), "wood", bev=0.05)
    # the roof
    roof(A, 0, 0, a=span / 2 + 4.6, b=4.4, z_eave=ph + 2.5, H=4.2, sori=1.7, upturn=1.5,
         spacing=0.85, tile_h=0.2, res=4, wall_a=span / 2 + 1.0, wall_b=1.6)
    return A


BUILDERS = {"Torii_Red": torii_red, "Torii_Stone": torii_stone, "Gate_Korean": gate_korean}
