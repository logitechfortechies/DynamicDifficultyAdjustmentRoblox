"""Garden props: Stone_Urn (ref 1/13), Fountain (tiered basin, ref 8), Bridge_Plank (arched plank
bridge with rails, ref 1/5), Stone_Steps kit, Terrace_Wall kit."""
import math
from mathutils import Vector
from kit import Asset, sh_lathe, sh_box, sh_beam_path, sh_cyl, M, TAU
from shrines import balustrade


def stone_urn():
    A = Asset("Stone_Urn", seed=91)
    A.bake = True
    A.add(sh_lathe([(1.5, 0.0), (1.5, 0.35), (1.2, 0.55), (0.75, 0.75), (0.7, 1.6), (0.95, 1.85), (1.0, 2.05)], 8, math.pi / 8), "stone", moss=0.6, bev=0.03)
    prof = [(0.0, 2.05), (1.2, 2.05), (1.75, 2.35), (2.1, 2.9), (2.2, 3.5), (2.1, 4.0), (1.9, 4.3), (2.05, 4.45), (2.05, 4.6),
            (1.8, 4.62), (1.75, 4.2), (0.0, 4.05)]
    A.add(sh_lathe(prof, 32, cap0=False, cap1=False), "stone", uv="cyl", moss=0.55)
    for k in range(8):  # carved bosses round the belly
        a = TAU * k / 8
        A.add(sh_lathe([(0.0, 0.0), (0.3, 0.02), (0.32, 0.12), (0.0, 0.2)], 12), "stone", M((math.cos(a) * 2.18, math.sin(a) * 2.18, 3.45), (0, math.pi / 2, a)))
    A.meta["water_y"] = 4.25
    return A


def fountain():
    A = Asset("Fountain", seed=93)
    A.bake = True
    # outer basin: a low curved wall (ring) with a rolled lip
    A.add(sh_lathe([(6.0, 0.0), (6.0, 1.3), (6.35, 1.5), (6.35, 1.8), (5.7, 1.85), (5.6, 0.4), (0.0, 0.35)], 48, cap0=True, cap1=False), "stone", uv="cyl", moss=0.5)
    # central stem and tiers
    A.add(sh_lathe([(1.6, 0.35), (1.6, 0.9), (0.9, 1.3), (0.7, 3.2), (0.95, 3.5)], 16), "stone", uv="cyl", moss=0.3)
    A.add(sh_lathe([(0.9, 3.4), (2.9, 3.55), (3.15, 3.9), (3.0, 4.15), (2.7, 4.05), (0.6, 3.8)], 36), "stone", moss=0.6)
    A.add(sh_lathe([(0.55, 3.8), (0.5, 5.6), (0.7, 5.8)], 16), "stone", uv="cyl")
    A.add(sh_lathe([(0.6, 5.7), (1.8, 5.85), (1.95, 6.15), (1.8, 6.35), (1.6, 6.25), (0.45, 6.1)], 28), "stone", moss=0.6)
    A.add(sh_lathe([(0.4, 6.1), (0.35, 7.0), (0.55, 7.15), (0.45, 7.5), (0.2, 7.9), (0.0, 8.0)], 16), "stone", moss=0.3)
    A.meta["water"] = [{"radius": 5.6, "y": 1.2}, {"radius": 2.8, "y": 4.0}, {"radius": 1.7, "y": 6.2}]
    A.meta["note"] = "placer adds water discs (Glass, transparent) + a falling-water ParticleEmitter at each tier lip"
    return A


def bridge_plank(span=22.0, width=5.0, rise=2.4):
    """Gently arched plank bridge on log stringers, posts and double rails."""
    A = Asset("Bridge_Plank", seed=95)
    n = int(span / 0.9)
    def z_at(x):
        t = x / (span / 2)
        return rise * (1 - t * t) + 0.6
    for i in range(n):
        x0 = -span / 2 + span * i / n + 0.04
        x1 = -span / 2 + span * (i + 1) / n - 0.04
        xm = (x0 + x1) / 2
        z = z_at(xm)
        slope = math.atan2(z_at(x1) - z_at(x0), x1 - x0)
        A.add(sh_box(x1 - x0, width + (0.3 if i % 3 == 0 else 0.0), -0.28, 0.0), "wood", M((xm, 0, z), (0, -slope, 0)), bev=0.03, seg=1)
    for s in (-1, 1):
        pts = [Vector((x, s * (width / 2 - 0.5), z_at(x) - 0.55)) for x in [-span / 2 + span * k / 24 for k in range(25)]]
        A.add(sh_beam_path(pts, 0.7, 0.7), "wood", bev=0.12, seg=2)
        # rails following the arch
        rail = [(x, s * (width / 2 + 0.1)) for x in [-span / 2 + span * k / 8 for k in range(9)]]
        for k, (x, y) in enumerate(rail):
            z = z_at(x)
            A.add(sh_box(0.34, 0.34, z - 0.4, z + 2.4, x, y), "wood", bev=0.04, seg=1)
        for zz in (2.3, 1.1):
            pts = [Vector((x, s * (width / 2 + 0.1), z_at(x) + zz)) for x in [-span / 2 + span * k / 24 for k in range(25)]]
            A.add(sh_beam_path(pts, 0.26, 0.22), "wood", bev=0.04, seg=1)
    for x in (-span / 2 + 0.6, -span / 6, span / 6, span / 2 - 0.6):  # piers into the water
        for s in (-1, 1):
            A.add(sh_cyl(0.4, 0.36, -3.0, z_at(x) - 0.5, 12), "wood", M((x, s * (width / 2 - 0.5), 0)), uv="cyl")
    A.meta["note"] = "deck top runs from 0.6 at the ends to %.1f mid-span; pivot = centre at water level" % (rise + 0.6)
    return A


def stone_steps(n=6, width=8.0, tread=1.3, rise=0.7):
    """Modular flight of mossy dressed-stone steps with cheek stones (for slopes and terraces)."""
    A = Asset("Stone_Steps", seed=97)
    for k in range(n):
        z1 = (k + 1) * rise
        y0 = -n * tread / 2 + k * tread
        A.add(sh_box(width, tread + 0.3, z1 - rise - 0.2, z1, 0, y0 + tread / 2 + 0.15), "stone", bev=0.08, moss=0.55)
    for s in (-1, 1):
        A.add(sh_beam_path([Vector((s * (width / 2 + 0.55), -n * tread / 2, rise + 0.4)), Vector((s * (width / 2 + 0.55), n * tread / 2, n * rise + 0.6))], 1.1, 1.3), "stone", bev=0.1, moss=0.6)
    A.meta["note"] = "bottom step at y=-%.1f (front), top at +%.1f, height %.1f" % (n * tread / 2, n * tread / 2, n * rise)
    return A


def terrace_wall(length=16.0, height=4.0):
    """Modular retaining wall of cut stone with a cap course (stack along the terraces)."""
    A = Asset("Terrace_Wall", seed=99)
    A.add(sh_box(length, 1.6, 0.0, height - 0.4), "stone_blocks", bev=0.06, moss=0.5)
    A.add(sh_box(length + 0.2, 2.0, height - 0.4, height), "stone", bev=0.1, moss=0.75)
    return A


BUILDERS = {"Stone_Urn": stone_urn, "Fountain": fountain, "Bridge_Plank": bridge_plank,
            "Stone_Steps": stone_steps, "Terrace_Wall": terrace_wall}
