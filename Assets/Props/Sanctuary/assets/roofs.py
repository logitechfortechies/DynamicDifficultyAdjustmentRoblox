"""Curved East-Asian roofs with real tile geometry (gates, shrines, halls, pagoda).

roof(A, ..., kind=) with kind:
  "hip"      yosemune: four slopes meeting at a short ridge
  "irimoya"  hip-and-gable: hip below, a gable (tsuma) above with a vertical triangular
             board, the classic Japanese temple roof
  "gable"    kirizuma: two slopes, bargeboards at the ends
Every roof has: a concave 'sori' profile, corners swept up, a corrugated top surface of round
tiles running down each slope, a downward-facing wooden soffit, fascia, exposed rafters,
hip/ridge caps with plaster banding, onigawara end blocks and round eave-end tiles.
"""
import math
from mathutils import Vector
from kit import sh_heightfield, sh_beam_path, sh_cyl, sh_box, sh_lathe, sh_prism, M


class RoofShape:
    def __init__(self, a, b, z_eave, H, sori=1.6, upturn=1.0, kind="hip", gable_m=None, plateau=None):
        self.a, self.b, self.z, self.H, self.sori, self.U, self.kind = a, b, z_eave, H, sori, upturn, kind
        self.mmax = b if kind != "hip" else min(a, b)
        if plateau is not None:          # skirt roof (mokoshi / pagoda tier): flat inside the storey above
            self.mmax = plateau
        self.ms = gable_m if gable_m is not None else b * 0.42   # irimoya: hip zone depth

    def m(self, x, y):
        dx, dy = self.a - abs(x), self.b - abs(y)
        if self.kind == "gable":
            return dy
        if self.kind == "irimoya" and dx > self.ms:
            return dy                       # gable region: depends on y only
        return min(dx, dy)

    def base(self, x, y):
        m = max(0.0, min(self.m(x, y), self.mmax))
        t = m / self.mmax
        h = self.z + self.H * (t ** self.sori)
        cx = min(abs(x) / self.a, 1.0)
        cy = min(abs(y) / self.b, 1.0)
        h += self.U * (cx * cy) ** 3.2 * (1 - t) ** 1.5
        return h

    def front_panel(self, x, y):
        dx, dy = self.a - abs(x), self.b - abs(y)
        if self.kind == "gable" or (self.kind == "irimoya" and dx > self.ms):
            return True
        return dy <= dx


def roof(A, cx, cy, a, b, z_eave, H, sori=1.6, upturn=1.0, spacing=0.9, tile_h=0.2, res=4,
         thick=0.55, wall_a=None, wall_b=None, ridge=True, ridge_plaster=True, wood="wood",
         kind="hip", gable_m=None, gable_mat="plaster", rafters=True, end_tiles=True, rot=0.0, gable_base_z=None, plateau=None):
    R = RoofShape(a, b, z_eave, H, sori, upturn, kind, gable_m, plateau)
    T = R.base

    def corr(x, y):
        s = (x if R.front_panel(x, y) else y) / spacing
        return tile_h * abs(math.sin(math.pi * s)) ** 0.55

    def top(x, y):
        return T(x, y) + corr(x, y)
    nx = max(8, int(round(2 * a / spacing * res)))
    ny = max(8, int(round(2 * b / spacing * res)))
    m = M((cx, cy, 0), (0, 0, rot))   # rot=pi/2 turns the ridge to run front-to-back (gable to the front)
    A.add(sh_heightfield(nx, ny, -a, a, -b, b, top, face="up"), "roof_tile", m)
    A.add(sh_heightfield(max(6, nx // 6), max(6, ny // 6), -a, a, -b, b, lambda x, y: T(x, y) - thick, face="down"), wood, m)
    # fascia band round the eave
    rim = []
    steps = 24
    for i in range(steps + 1):
        rim.append((-a + 2 * a * i / steps, -b))
    for i in range(1, steps + 1):
        rim.append((a, -b + 2 * b * i / steps))
    for i in range(1, steps + 1):
        rim.append((a - 2 * a * i / steps, b))
    for i in range(1, steps + 1):
        rim.append((-a, b - 2 * b * i / steps))
    pts = [Vector((x, y, T(x, y) - thick * 0.45)) for x, y in rim]
    A.add(sh_beam_path(pts, 0.32, thick * 1.15), wood, m)
    # rafters
    wa = wall_a if wall_a is not None else a * 0.62
    wb = wall_b if wall_b is not None else b * 0.5
    if rafters:
        for side in (-1, 1):
            x = -wa
            while x <= wa + 1e-6:
                y0, y1 = side * wb, side * (b - 0.25)
                A.add(sh_beam_path([Vector((x, y0, T(x, y0) - thick - 0.15)), Vector((x, y1, T(x, y1) - thick - 0.12))], 0.3, 0.3), wood, m, bev=0.05, seg=1)
                x += 1.0
            if kind != "gable":
                y = -wb
                while y <= wb + 1e-6:
                    x0, x1 = side * wa, side * (a - 0.25)
                    A.add(sh_beam_path([Vector((x0, y, T(x0, y) - thick - 0.15)), Vector((x1, y, T(x1, y) - thick - 0.12))], 0.3, 0.3), wood, m, bev=0.05, seg=1)
                    y += 1.0
    # round eave-end tiles
    if end_tiles:
        def end_tile(px, py, ang):
            A.add(sh_cyl(0.24, 0.24, 0.0, 0.16, 10), "roof_tile", m @ M((px, py, top(px, py) - 0.06), (math.pi / 2, 0, ang - math.pi / 2)))
        k = -int(a / spacing) - 1
        while k * spacing <= a:
            x = (k + 0.5) * spacing
            if abs(x) < a - 0.3:
                end_tile(x, -b + 0.05, -math.pi / 2)
                end_tile(x, b - 0.05, math.pi / 2)
            k += 1
        if kind != "gable":
            k = -int(b / spacing) - 1
            while k * spacing <= b:
                y = (k + 0.5) * spacing
                if abs(y) < b - 0.3:
                    end_tile(-a + 0.05, y, math.pi)
                    end_tile(a - 0.05, y, 0.0)
                k += 1
    # hip ridges
    if kind in ("hip", "irimoya"):
        ms = R.ms if kind == "irimoya" else b
        hx = a - ms if kind == "irimoya" else max(0.0, a - b)
        hy = b - ms
        if plateau is not None:
            hx, hy = a - plateau, b - plateau
        for sx in (-1, 1):
            for sy in (-1, 1):
                pts = []
                n = 16
                for i in range(n + 1):
                    t = i / n
                    x = sx * (a - (a - hx) * t)
                    y = sy * (b - (b - hy) * t)
                    pts.append(Vector((x * 0.995, y * 0.995, top(x, y) + 0.18 + 0.35 * (1 - t) ** 6)))
                A.add(sh_beam_path(pts, 0.55, 0.42), "roof_tile", m, bev=0.08, seg=1)
                tip = pts[0]
                A.add(sh_lathe([(0, 0), (0.22, 0.05), (0.26, 0.35), (0.12, 0.6), (0, 0.65)], 10), "roof_tile", m @ M((tip.x, tip.y, tip.z + 0.1)))
    # gable boards (irimoya: vertical triangle above the hip; gable: at the wall ends) + bargeboards
    if kind in ("irimoya", "gable"):
        gx = (a - R.ms) if kind == "irimoya" else (wall_a if wall_a is not None else a - 1.2)
        for sx in (-1, 1):
            x = sx * gx
            n = 14
            yb = (b - R.ms) if kind == "irimoya" else (wall_b if wall_b is not None else b * 0.8)
            # board: straight base between the two ends of the curved roof line, in the YZ plane
            poly = [(yb - 2 * yb * i / n, T(x, yb - 2 * yb * i / n) - 0.12) for i in range(n + 1)]
            zb = poly[0][1]
            if gable_base_z is not None and gable_base_z < zb:   # carry the board down to the wall plate
                poly = [(-yb, gable_base_z), (yb, gable_base_z)] + poly
                zb = gable_base_z
            A.add(sh_prism(poly, -0.18, 0.18), gable_mat, m @ M((x, 0, 0), (math.pi / 2, 0, math.pi / 2)))
            # timber frame on the board: base beam + king post
            A.add(sh_box(0.5, 2 * yb, zb - 0.1, zb + 0.45, cx=0, cy=0), wood, m @ M((x + sx * 0.12, 0, 0)))
            A.add(sh_box(0.45, 0.45, zb + 0.45, T(x, 0) - 0.2), wood, m @ M((x + sx * 0.14, 0, 0)))
            # bargeboards (hafu) following the slope, curling at the foot
            for sy in (-1, 1):
                pts = []
                for i in range(n + 1):
                    y = sy * (b - 0.1) * i / n
                    bx = (x + sx * 0.32) if kind == "irimoya" else sx * (a - 0.12)
                    pts.append(Vector((bx, y, T(x if kind == "irimoya" else sx * (a - 0.05), y) + tile_h + 0.05)))
                A.add(sh_beam_path(pts, 0.32, 0.65), wood, m, bev=0.05, seg=1)
            # gable-end tiles along the roof edge for pure gables
            if kind == "gable":
                rpts = [Vector((sx * (a - 0.15), y, top(sx * (a - 0.15), y) + 0.15)) for y in [-(b) + 2 * b * i / 20 for i in range(21)]]
                A.add(sh_beam_path(rpts, 0.55, 0.4), "roof_tile", m, bev=0.06, seg=1)
    # main ridge
    if ridge and plateau is None:
        if kind == "hip":
            rx = max(0.0, a - b)
        elif kind == "irimoya":
            rx = a - R.ms
        else:
            rx = a
        if rx > 0.01:
            zr = T(0, 0) + tile_h + 0.25
            A.add(sh_box(2 * rx + 0.6, 0.7, zr - 0.35, zr + 0.45), "roof_tile", m, bev=0.06)
            if ridge_plaster:
                for sy in (-1, 1):
                    A.add(sh_box(2 * rx + 0.4, 0.06, zr - 0.25, zr + 0.2, cy=sy * 0.36), "plaster", m)
            A.add(sh_box(2 * rx + 0.8, 0.9, zr + 0.45, zr + 0.75), "roof_tile", m, bev=0.08)
            for sx in (-1, 1):
                px = sx * (rx + 0.35)
                A.add(sh_box(0.7, 1.0, zr - 0.4, zr + 1.0, cx=px), "roof_tile", m, bev=0.12)
                A.add(sh_beam_path([Vector((px, 0, zr + 0.9)), Vector((px + sx * 0.25, 0, zr + 1.4)), Vector((px + sx * 0.6, 0, zr + 1.65))], [0.5, 0.4, 0.25], [0.5, 0.4, 0.25]), "roof_tile", m, bev=0.06)
    return R
