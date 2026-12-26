# world_map_frame.py - the frame of the world map on the wall of the command center (Dec 25 2026)
#   blender -b --factory-startup -P world_map_frame.py -- all
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
_s = open(os.path.join(HERE, "sanctuary_war.py"), encoding="utf-8").read().split("\nPIECES.update(")[0]
exec(compile(_s, "sanctuary_war.py", "exec"), globals())
PIECES = {}


def worldmap():
    k = Kit("SW_WorldMap", 21)
    W, H, z, r = 17.4, 11.6, 6.5, 0.62
    ax, az = W / 2 + r / 2 - 0.05, H / 2 + r / 2 - 0.05
    k.box("Boards", (0, -0.06, z), (W + 0.2, 0.12, H + 0.2), bevel=0.02)
    for s in (-1, 1):
        k.box("Wood", (0, -0.2, z + s * az), (W + 2 * r - 0.1, 0.40, r), bevel=0.11, segs=4)
        k.box("Wood", (s * ax, -0.185, z), (r, 0.37, H - 0.12), bevel=0.11, segs=4)
        k.box("Dark", (0, -0.20, z + s * (H / 2 - 0.02)), (W - 0.1, 0.24, 0.07), bevel=0.012)
        k.box("Dark", (s * (W / 2 - 0.02), -0.20, z), (0.07, 0.235, H - 0.24), bevel=0.012)
        for t in (-1, 1):                                                       # brass on the corners
            k.box("Brass", (s * (ax - 0.36), -0.415, z + t * az), (1.36, 0.05, 0.44), bevel=0.018, segs=2)
            k.box("Brass", (s * ax, -0.409, z + t * (az - 0.46)), (0.44, 0.05, 1.0), bevel=0.018, segs=2)
            for dx, dz in ((0, 0), (-0.8, 0), (0, -0.74)):
                p = (s * (ax + dx), -0.43, z + t * (az + dz)); k.cyl("Brass", p, (p[0], -0.475, p[2]), 0.085, segs=16, r2=0.06)
    k.box("Brass", (0, -0.41, z - az), (3.0, 0.05, 0.36), bevel=0.018, segs=2)   # the name plate
    k.box("Dark", (0, -0.437, z - az), (2.7, 0.02, 0.22), bevel=0.004)
    for x in (-6.2, 6.2):                                                       # it hangs on two chains from the wall
        k.cyl("Brass", (x, -0.18, z + az + 0.30), (x, -0.18, z + az + 0.46), 0.10, segs=14)
        for i in range(6):
            k.push(T(x, -0.16, z + az + 0.52 + i * 0.17) @ Rz(90 * (i % 2)))
            n = 14; ring = [(0.075 * math.cos(2 * math.pi * j / n), 0, 0.12 * math.sin(2 * math.pi * j / n)) for j in range(n + 1)]
            for a, b in zip(ring, ring[1:]): k.cyl("Steel", a, b, 0.024, segs=7)
            k.pop()
        k.cyl("Steel", (x, 0.0, z + az + 1.55), (x, -0.26, z + az + 1.55), 0.12, segs=14); k.cyl("Steel", (x, -0.26, z + az + 1.55), (x, -0.30, z + az + 1.55), 0.17, segs=16)
    k.anchor("worldmap", (0, -0.17, z), (W, 0.1, H))
    return k


PIECES.update({"SW_WorldMap": worldmap})
VIEWS = {"SW_WorldMap": [("_front", (-0.35, -1.0, 0.12), 0.8, []), ("_corner", (-0.9, -0.8, 0.5), 0.8, [])]}
if __name__ == "__main__":
    build(PIECES, list(PIECES), VIEWS)
