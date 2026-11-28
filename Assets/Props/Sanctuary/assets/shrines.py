"""Shrine buildings: Shrine_House (plaster and timber hall with lit shoji on a stone terrace,
irimoya roof) and Shrine_Gable (small gabled shrine with bell-arched katomado windows).
Building kit helpers are reused by halls.py and pagoda.py."""
import math
from mathutils import Vector
from kit import Asset, sh_box, sh_cyl, sh_lathe, sh_beam_path, sh_prism, M, TAU
from roofs import roof


# ------------------------------------------------------------------ kit
def terrace(A, x0, x1, y0, y1, z1, mat="stone_blocks", moss=0.45):
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    A.add(sh_box(x1 - x0, y1 - y0, 0.0, z1 - 0.35, cx, cy), mat, bev=0.08, moss=moss)
    A.add(sh_box(x1 - x0 + 0.6, y1 - y0 + 0.6, z1 - 0.35, z1, cx, cy), "stone", bev=0.1, moss=moss)


def steps(A, cx, y_edge, width, z_top, n, tread=1.25, direction=-1, mat="stone", moss=0.4, cheeks=True):
    rise = z_top / (n + 1)
    for k in range(1, n + 1):
        h = z_top - k * rise
        y0 = y_edge + direction * (k - 1) * tread
        y1 = y_edge + direction * k * tread
        A.add(sh_box(width, abs(y1 - y0) + 0.02, 0.0, h, cx, (y0 + y1) / 2), mat, bev=0.06, moss=moss)
    if cheeks:  # side walls of the stair (sodekabe)
        L = n * tread
        for s in (-1, 1):
            p0 = Vector((cx + s * (width / 2 + 0.45), y_edge, z_top + 0.6))
            p1 = Vector((cx + s * (width / 2 + 0.45), y_edge + direction * L, rise + 0.6))
            A.add(sh_beam_path([p0, p1], 0.9, 1.2), "stone", bev=0.08, moss=moss)


def balustrade(A, pts, z, h=2.4, mat="wood", post=0.32, cap="bronze", step=2.6):
    P = [Vector((p[0], p[1], z)) for p in pts]
    posts = []
    for a, b in zip(P, P[1:]):
        L = (b - a).length
        n = max(1, int(math.ceil(L / step)))
        for i in range(n):
            posts.append(a + (b - a) * (i / n))
    posts.append(P[-1])
    for p in posts:
        A.add(sh_box(post, post, z, z + h, p.x, p.y), mat, bev=0.04, seg=1)
        if cap:
            A.add(sh_lathe([(0, 0), (0.2, 0.02), (0.24, 0.14), (0.16, 0.26), (0.05, 0.42), (0, 0.48)], 10), cap, M((p.x, p.y, z + h)))
    for zz, w, hh in ((z + h - 0.1, 0.28, 0.22), (z + h * 0.45, 0.16, 0.16), (z + 0.25, 0.22, 0.16)):
        A.add(sh_beam_path([Vector((p.x, p.y, zz)) for p in P], w, hh, caps=True), mat, bev=0.03, seg=1)


def shoji(A, m, u0, u1, z0, z1, depth=0.0, bar=0.09, cell_u=0.62, cell_z=0.85, frame="wood", lit=True):
    """Shoji screen in a wall's local frame (u along the wall, y = depth, z up)."""
    w = u1 - u0
    fw = 0.22
    for (a, b, c, d) in ((u0, u0 + fw, z0, z1), (u1 - fw, u1, z0, z1), (u0, u1, z0, z0 + fw), (u0, u1, z1 - fw, z1)):
        A.add(sh_box(b - a, 0.3, c, d, (a + b) / 2, depth), frame, m, bev=0.02, seg=1)
    nu = max(1, int(round((w - 2 * fw) / cell_u)))
    for i in range(1, nu):
        u = u0 + fw + (w - 2 * fw) * i / nu
        A.add(sh_box(bar, 0.14, z0 + fw, z1 - fw, u, depth - 0.06), frame, m)
    nz = max(1, int(round((z1 - z0 - 2 * fw) / cell_z)))
    for j in range(1, nz):
        z = z0 + fw + (z1 - z0 - 2 * fw) * j / nz
        A.add(sh_box(w - 2 * fw, 0.14, z - bar / 2, z + bar / 2, (u0 + u1) / 2, depth - 0.06), frame, m)
    A.add(sh_box(w - 2 * fw + 0.02, 0.04, z0 + fw - 0.01, z1 - fw + 0.01, (u0 + u1) / 2, depth + 0.05), "paper", m, smooth=False)


def timber_wall(A, p0, p1, z0, z1, openings=(), post_step=3.6, post=0.55, frame="wood", infill="plaster", lit=True):
    """Wall from p0 to p1 (outside on the left-hand side when walking p0->p1 = local -Y).
    openings: list of (kind, u0, u1, sill, head) with kind 'window' (shoji) or 'door'."""
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    L = d.length
    m = M((p0.x, p0.y, 0), (0, 0, math.atan2(d.y, d.x)))
    cuts = {0.0, L}
    for k, a, b, *_ in openings:
        cuts.update((a, b))
    u = post_step
    while u < L - post_step * 0.5:
        if not any(a - 0.4 < u < b + 0.4 for _, a, b, *__ in openings):
            cuts.add(u)
        u += post_step
    cuts = sorted(cuts)
    sill_top = z0 + 0.5
    for u in cuts:
        A.add(sh_box(post, post, z0, z1, u, 0.0), frame, m, bev=0.04, seg=1)
    A.add(sh_box(L + post, post + 0.1, z0, sill_top, L / 2, 0.0), frame, m, bev=0.04, seg=1)          # dodai
    A.add(sh_box(L + post, post + 0.15, z1 - 0.7, z1, L / 2, 0.0), frame, m, bev=0.04, seg=1)          # keta
    nag = z0 + (z1 - z0) * 0.72
    A.add(sh_box(L + post, 0.3, nag, nag + 0.45, L / 2, -0.32), frame, m, bev=0.03, seg=1)              # nageshi (outer band)
    for a, b in zip(cuts, cuts[1:]):
        mid = (a + b) / 2
        op = next((o for o in openings if o[1] - 1e-6 <= a and b <= o[2] + 1e-6), None)
        ia, ib = a + post / 2, b - post / 2
        if op is None:
            A.add(sh_box(ib - ia, 0.3, sill_top, z1 - 0.7, mid, 0.05), infill, m)
            continue
        kind, oa, ob, sill, head = op
        if kind == "window":
            A.add(sh_box(ib - ia, 0.3, sill_top, z0 + sill, mid, 0.05), infill, m)
            A.add(sh_box(ib - ia, 0.4, z0 + sill - 0.25, z0 + sill, mid, 0.0), frame, m, bev=0.03, seg=1)
            shoji(A, m, ia, ib, z0 + sill, z0 + head, depth=0.05, frame=frame)
            A.add(sh_box(ib - ia, 0.3, z0 + head, z1 - 0.7, mid, 0.05), infill, m)
            if lit:
                A.meta.setdefault("glow", []).append({"wall": [round(p0.x, 2), round(p0.y, 2), round(p1.x, 2), round(p1.y, 2)], "u": [round(ia, 2), round(ib, 2)], "z": [round(z0 + sill, 2), round(z0 + head, 2)]})
        else:  # door: lintel and transom above, sliding shoji leaves parked open in front of the wall
            A.add(sh_box(ib - ia + post, post, z0 + head, z0 + head + 0.5, mid, 0.0), frame, m, bev=0.04, seg=1)
            A.add(sh_box(ib - ia, 0.3, z0 + head + 0.5, z1 - 0.7, mid, 0.05), infill, m)
    for k, oa, ob, sill, head in openings:
        if k == "door":
            w = (ob - oa) / 2
            for s, uu in ((-1, oa - w - 0.1), (1, ob + 0.1)):
                if 0 <= uu and uu + w <= L:
                    shoji(A, m, uu, uu + w, z0 + 0.55, z0 + head - 0.1, depth=-0.55, frame=frame)


def deck(A, x0, x1, y0, y1, z, plank=1.0, along="x", mat="wood", posts=True):
    if along == "x":
        n = max(1, int(round((y1 - y0) / plank)))
        for i in range(n):
            ya = y0 + (y1 - y0) * i / n + 0.03
            yb = y0 + (y1 - y0) * (i + 1) / n - 0.03
            A.add(sh_box(x1 - x0, yb - ya, z - 0.3, z, (x0 + x1) / 2, (ya + yb) / 2), mat, bev=0.03, seg=1)
    else:
        n = max(1, int(round((x1 - x0) / plank)))
        for i in range(n):
            xa = x0 + (x1 - x0) * i / n + 0.03
            xb = x0 + (x1 - x0) * (i + 1) / n - 0.03
            A.add(sh_box(xb - xa, y1 - y0, z - 0.3, z, (xa + xb) / 2, (y0 + y1) / 2), mat, bev=0.03, seg=1)
    A.add(sh_box(x1 - x0, y1 - y0, z - 0.9, z - 0.3, (x0 + x1) / 2, (y0 + y1) / 2), mat)  # joists block


def column(A, x, y, z0, z1, r=0.7, mat="lacquer_blue", base="stone"):
    A.add(sh_lathe([(r * 1.6, z0), (r * 1.6, z0 + 0.35), (r * 1.3, z0 + 0.6), (r * 1.15, z0 + 0.75)], 8, math.pi / 8), base, M((x, y, 0)), moss=0.35)
    A.add(sh_lathe([(r * 1.02, z0 + 0.7), (r, z0 + 1.2), (r * 0.94, z1 - 0.5), (r * 1.05, z1 - 0.3), (r * 1.05, z1)], 28), mat, M((x, y, 0)), uv="cyl")


# ------------------------------------------------------------------ Shrine_House (ref: lit-shoji hall on a stone terrace)
def shrine_house():
    A = Asset("Shrine_House", seed=31)
    tz = 3.2                                  # terrace top
    terrace(A, -15.5, 15.5, -12.5, 10.0, tz)
    steps(A, 0.0, -12.8, 7.0, tz, 4)
    fz = tz + 0.6                             # floor
    W, D, H = 11.0, 6.0, 9.2                  # half width, half depth, wall height
    # stone footing course under the timber walls
    A.add(sh_box(2 * W + 1.2, 2 * D + 1.2, tz, fz, 0, 0), "stone", bev=0.06, moss=0.3)
    # floor + ceiling
    deck(A, -W, W, -D, D, fz + 0.5, plank=1.1)
    A.add(sh_box(2 * W, 2 * D, fz + H - 0.7, fz + H - 0.4, 0, 0), "wood")
    # walls (counter-clockwise so the outside is local -Y)
    timber_wall(A, (-W, -D), (W, -D), fz, fz + H, [("window", 1.6, 7.2, 2.6, 7.0), ("door", 8.6, 13.4, 0, 7.6), ("window", 14.8, 20.4, 2.6, 7.0)])
    timber_wall(A, (W, -D), (W, D), fz, fz + H, [("window", 2.2, 5.6, 2.6, 7.0), ("window", 6.4, 9.8, 2.6, 7.0)])
    timber_wall(A, (W, D), (-W, D), fz, fz + H, [("window", 3.0, 7.0, 4.6, 7.0), ("window", 15.0, 19.0, 4.6, 7.0)])
    timber_wall(A, (-W, D), (-W, -D), fz, fz + H, [("window", 2.2, 5.6, 2.6, 7.0), ("window", 6.4, 9.8, 2.6, 7.0)])
    # engawa veranda along the front with its own posts and rail
    deck(A, -W - 1.0, W + 1.0, -D - 3.2, -D - 0.3, fz + 0.5, plank=1.0, along="y")
    for x in (-W - 0.6, -W / 3, W / 3, W + 0.6):
        A.add(sh_box(0.45, 0.45, tz, fz + 0.2, x, -D - 2.9), "wood", bev=0.04, seg=1)
    # roof posts at the veranda edge carrying the deep eave
    for x in (-W - 0.6, W + 0.6):
        A.add(sh_box(0.5, 0.5, fz + 0.5, fz + H, x, -D - 2.9), "wood", bev=0.04, seg=1)
    A.add(sh_box(2 * W + 1.6, 0.5, fz + H - 0.7, fz + H, 0, -D - 2.9), "wood", bev=0.04, seg=1)
    roof(A, 0, -0.8, a=W + 3.6, b=D + 4.4, z_eave=fz + H + 0.4, H=6.4, sori=1.6, upturn=1.1,
         spacing=0.9, tile_h=0.2, res=3, wall_a=W, wall_b=D, kind="irimoya", gable_m=4.6)
    A.meta["lights"] = [{"pos_studs_roblox": [x, round(fz + 5.5, 2), 0], "range": 22, "brightness": 1.6, "color": [255, 190, 120]} for x in (-6, 0, 6)]
    A.meta["interior"] = {"floor_y": round(fz + 0.5, 2), "door": "front centre, 4.8 wide x 7.6 tall", "use": "stash / gunsmith room"}
    return A


# ------------------------------------------------------------------ Shrine_Gable (ref: small shrine with bell windows)
def bell_outline(cx, w, z0, h, n=26):
    """Katomado (bell-shaped window) outline, counter-clockwise, in (u, z)."""
    pts = []
    zs = z0 + h * 0.5
    for i in range(n + 1):                    # right side going up, then the arch
        t = i / n
        z = z0 + h * t
        if z <= zs:
            hw = w / 2
        else:
            k = (z - zs) / (z0 + h - zs)
            hw = w / 2 * (1 - k ** 1.5) ** 0.8 + w * 0.08 * math.sin(math.pi * min(1, k * 2.2)) * (1 - k)
        pts.append((cx + max(hw, 0.0), z))
    for i in range(n - 1, -1, -1):
        u, z = pts[i]
        pts.append((2 * cx - u, z))
    out = []
    for p in pts:                             # drop duplicate apex
        if not out or (abs(out[-1][0] - p[0]) > 1e-4 or abs(out[-1][1] - p[1]) > 1e-4):
            out.append(p)
    return out


def bell_window(A, m, cx, w, z0, h, depth=0.0, frame="wood"):
    outline = bell_outline(cx, w, z0, h)
    loop = [Vector((u, depth - 0.05, z)) for u, z in outline] + [Vector((outline[0][0], depth - 0.05, outline[0][1]))]
    A.add(sh_beam_path(loop, 0.24, 0.3, up=Vector((0, -1, 0))), frame, m, bev=0.02, seg=1)
    # paper pane in the outline (prism in the u-z plane)
    A.add(sh_prism(outline, -0.02, 0.02), "paper", m @ M((0, depth + 0.08, 0), (math.pi / 2, 0, 0)), smooth=False)
    # vertical lattice bars clipped to the arch
    zs_top = {}
    for i in range(1, 6):
        u = cx - w / 2 + w * i / 6
        top = max((z for uu, z in outline if abs(uu - u) < w / 12), default=z0 + h * 0.5)
        A.add(sh_box(0.08, 0.1, z0, top - 0.08, u, depth - 0.02), frame, m)
    for zz in (z0 + h * 0.18, z0 + h * 0.36):
        A.add(sh_box(w - 0.1, 0.1, zz - 0.04, zz + 0.04, cx, depth - 0.02), frame, m)


def shrine_gable():
    A = Asset("Shrine_Gable", seed=37)
    pz = 1.2
    A.add(sh_box(14.0, 10.0, 0, pz - 0.3, 0, 0), "stone_blocks", bev=0.08, moss=0.5)
    A.add(sh_box(14.6, 10.6, pz - 0.3, pz, 0, 0), "stone", bev=0.08, moss=0.5)
    steps(A, 0.0, -5.3, 5.0, pz, 2, tread=1.0, cheeks=False)
    W, D, H = 5.6, 3.8, 8.6
    fz = pz
    for x in (-W, -W / 3, W / 3, W):
        A.add(sh_box(0.7, 0.7, fz, fz + H, x, -D), "lacquer_black", bev=0.05)
    for x in (-W, W):
        A.add(sh_box(0.7, 0.7, fz, fz + H, x, D), "lacquer_black", bev=0.05)
    # nuki tie beams (front) and head beam
    A.add(sh_box(2 * W + 1.6, 0.5, fz + H * 0.72, fz + H * 0.72 + 0.55, 0, -D), "lacquer_black", bev=0.04)
    A.add(sh_box(2 * W + 1.2, 0.8, fz + H - 0.6, fz + H, 0, -D), "lacquer_black", bev=0.04)
    A.add(sh_box(2 * W + 1.2, 0.8, fz + H - 0.6, fz + H, 0, D), "lacquer_black", bev=0.04)
    for s in (-1, 1):
        A.add(sh_box(0.8, 2 * D + 0.7, fz + H - 0.6, fz + H, s * W, 0), "lacquer_black", bev=0.04)
    # front: central double door of vertical boards, bell windows in the side bays
    mf = M((0, -D, 0))
    A.add(sh_box(2 * W / 3 - 0.7, 0.25, fz + 0.3, fz + H * 0.72, 0, 0.1), "wood", mf)
    for i in range(-3, 4):
        A.add(sh_box(0.06, 0.08, fz + 0.3, fz + H * 0.72, i * 0.5, -0.06), "wood", mf)
    A.add(sh_box(0.1, 0.1, fz + 0.3, fz + H * 0.72, 0, -0.08), "lacquer_black", mf)
    for s in (-1, 1):
        cxw = s * (W / 3 + W) / 2
        bw = 2 * W / 3 - 0.9
        A.add(sh_box(bw + 0.2, 0.25, fz + 0.3, fz + 1.6, cxw, 0.1), "wood", mf)
        bell_window(A, mf, cxw, bw * 0.78, fz + 1.6, H * 0.72 - 1.75)
        A.add(sh_box(bw + 0.2, 0.25, fz + H * 0.72 - 0.15, fz + H - 0.6, cxw, 0.12), "wood", mf)
        # side walls: vertical board walls
        x = s * W
        A.add(sh_box(0.3, 2 * D - 0.7, fz + 0.3, fz + H - 0.6, x, 0), "wood")
    A.add(sh_box(2 * W - 0.7, 0.3, fz + 0.3, fz + H - 0.6, 0, D), "wood")
    A.add(sh_box(2 * W, 2 * D, fz, fz + 0.3, 0, 0), "wood")
    A.add(sh_box(2 * W, 2 * D, fz + H - 0.95, fz + H - 0.6, 0, 0), "wood")
    # gable to the front (tsumairi), as in the reference: ridge runs front-to-back
    roof(A, 0, 0, a=D + 3.2, b=W + 2.8, z_eave=fz + H + 0.4, H=3.9, sori=1.4, upturn=1.4,
         spacing=0.85, tile_h=0.18, res=4, wall_a=D + 0.4, wall_b=W, kind="gable", gable_mat="plaster", rot=math.pi / 2, gable_base_z=fz + H - 0.6)
    A.meta["lights"] = [{"pos_studs_roblox": [0, round(fz + 4, 2), 0], "range": 16, "brightness": 1.3, "color": [255, 190, 120]}]
    return A


BUILDERS = {"Shrine_House": shrine_house, "Shrine_Gable": shrine_gable}
