# town_part6.py (Jan 2 2027, Alex: "the staircase inside is quite narrow, make it bigger so npcs and zombies can enter")
# The stair gets a tower of its own behind the house: 5.6 more depth. Two flights of 5.5, a landing of 5.4, 39 degrees. Same origin as before.
def flight(k, x, y0, y1, z0, z1, w, rails):
    n = 12; dy, dz = (y1 - y0) / n, (z1 - z0) / n
    for i in range(n):
        k.box("Concrete", (x, y0 + dy * (i + 0.5), z0 + dz * (i + 1) - dz * 0.5), (w, abs(dy) + 0.02, dz), bevel=0.03)
        k.box("Nosing", (x, y0 + dy * (i + 0.07), z0 + dz * (i + 1) + 0.012), (w - 0.3, 0.13, 0.03))
    for s in (-1, 1): k.prism("Concrete", [(y0, z0), (y1, z1 - 0.15), (y1, z1 - 1.25), (y0 + (y1 - y0) * 0.12, z0)], 'x', x + s * w / 2 - 0.15, x + s * w / 2 + 0.15)
    k.prism("Core", [(y0 + (y1 - y0) * 0.1, z0), (y1, z1 - 0.55), (y1, z1 - 1.1), (y0 + (y1 - y0) * 0.17, z0)], 'x', x - w / 2 + 0.16, x + w / 2 - 0.16)
    L = math.hypot(y1 - y0, z1 - z0); a = math.degrees(math.atan2(z1 - z0, y1 - y0))
    k.push(T(x, (y0 + y1) / 2, (z0 + z1) / 2) @ Rx(a)); k.col((0, 0, -0.4), (w, L, 0.8)); k.pop()
    for s in rails:
        px = x + s * (w / 2 - 0.1); m = 5
        for i in range(m + 1): yy, zz = y0 + (y1 - y0) * i / m, z0 + (z1 - z0) * i / m; k.cyl("Rail", (px, yy, zz), (px, yy, zz + 3.4), 0.08, segs=8)
        for h in (3.4, 2.3, 1.2): k.cyl("Rail", (px, y0, z0 + h), (px, y1, z1 + h), 0.1 if h > 3 else 0.055, segs=8)

def stair(mid=False):
    k = Kit("TK_StairM" if mid else "TK_Stair", 14); W = 5.5; X = 2.92; YA, YB, YW = -2.6, 5.4, 11.6
    flight(k, -X, YA, YB, 0.0, 6.5, W, (1,)); flight(k, X, YB, YA, 6.5, 13.0, W, (-1,))
    # landing
    yl = (YB + YW - 0.8) / 2; dl = YW - 0.8 - YB
    k.box("Core", (0, yl, 6.1), (11.4, dl, 0.8), bevel=0.06); k.col((0, yl, 6.1), (11.4, dl, 0.8)); k.box("FloorTile", (0, yl, 6.52), (11.4, dl, 0.06)); k.box("Nosing", (X, YB + 0.14, 6.57), (W - 0.2, 0.24, 0.05))
    # where you come out
    ft = YA + 6
    k.box("Core", (0, -6 + ft / 2, 12.45), (12, ft, 0.9)); k.box("FloorTile", (0, -6 + ft / 2, 12.95), (12, ft, 0.1)); k.col((0, -6 + ft / 2, 12.5), (12, ft, 1.0))
    k.box("Nosing", (X, YA - 0.14, 13.02), (W - 0.2, 0.24, 0.05))
    if not mid: railing(k, (-5.7, YA + 0.05), (0.15, YA + 0.05), 13.0)
    # closed under the landing
    k.box("InWall", (0, YB + 0.25, 2.85), (11.4, 0.5, 5.7)); k.col((0, YB + 0.25, 2.85), (11.4, 0.5, 5.7)); k.box("Trim", (X, YB - 0.05, 0.35), (W, 0.12, 0.7), bevel=0.03)
    # the tower
    k.push(T(0, YW, 0) @ Rz(180)); h = (-3.4, 3.4, 8.1, 11.7)
    wall(k, "Skin", 12, 0, FH, 0.8, [], [h]); window(k, *h, 0.8, style="dark", mull=3); belt(k); joints(k, zs=(3.2, 6.4), xs=(-4.4, 4.4))
    k.box("Trim", (0, -0.16, 7.9), (7.6, 0.36, 0.34), bevel=0.05); downpipe(k, 5.3, FH, bottom=0.0)
    k.box("Frame", (-1.6, -0.1, 4.6), (1.3, 0.22, 1.7), bevel=0.04)
    for i in range(6): k.box("Dark", (-1.6, -0.22, 3.95 + i * 0.25), (1.1, 0.04, 0.08))
    k.pop()
    sy = (6.2 + YW) / 2; sd = YW - 6.2
    for s in (-1, 1):
        k.box("Skin", (s * 5.6, sy, FH / 2), (0.8, sd, FH)); k.col((s * 5.6, sy, FH / 2), (0.8, sd, FH)); k.box("InWall", (s * 5.17, sy - 0.4, FH / 2), (0.06, sd - 0.8, FH))
        k.box("Trim", (s * 6.07, sy, FH - 0.42), (0.2, sd + 0.2, 0.84), bevel=0.05); k.box("Dark", (s * 6.01, sy, 6.4), (0.03, sd, 0.07)); k.box("Trim", (s * 6.05, sy, 0.4), (0.16, sd, 1.0), bevel=0.04)
    k.cyl("Rail", (-5.0, YB + 0.3, 9.7), (-5.0, YW - 0.9, 9.7), 0.1, segs=8); k.cyl("Rail", (5.0, YB + 0.3, 9.7), (5.0, YW - 0.9, 9.7), 0.1, segs=8); k.cyl("Rail", (-5.0, YW - 1.0, 9.7), (-3.6, YW - 1.0, 9.7), 0.1, segs=8)
    k.box("LampOff", (0, YW - 1.1, 12.3), (3.2, 0.5, 0.3), bevel=0.05)
    if not mid: # the last one goes on above the roof, into the stair house: room for a tall head
        up = 4.4; z0 = FH; zc = z0 + up
        k.box("Skin", (0, YW - 0.4, z0 + up / 2), (12, 0.8, up)); k.col((0, YW - 0.4, z0 + up / 2), (12, 0.8, up)); k.box("InWall", (0, YW - 0.83, z0 + up / 2), (11, 0.06, up))
        for s in (-1, 1):
            k.box("Skin", (s * 5.6, sy, z0 + up / 2), (0.8, sd + 0.2, up)); k.col((s * 5.6, sy, z0 + up / 2), (0.8, sd + 0.2, up)); k.box("InWall", (s * 5.17, sy - 0.4, z0 + up / 2), (0.06, sd - 0.8, up))
        k.box("Concrete", (0, 8.6, zc + 0.25), (12.5, 6.6, 0.5), bevel=0.06); k.col((0, 8.6, zc + 0.25), (12.5, 6.6, 0.5)); k.box("Trim", (0, YW + 0.1, zc + 0.65), (12.7, 0.5, 0.5), bevel=0.06)
        for s in (-1, 1): k.box("Trim", (s * 6.1, 8.9, zc + 0.65), (0.5, 5.6, 0.5), bevel=0.06)
        for i in range(4): k.box("Dark", (-3.6 + i * 2.4, YW + 0.02, z0 + 2.4), (1.5, 0.05, 1.1)); k.box("Trim", (-3.6 + i * 2.4, YW + 0.1, z0 + 1.75), (1.8, 0.25, 0.2), bevel=0.03)
    return k

def roofbox():
    """stair house on the roof; its back is open at the bottom, where the tower comes in"""
    k = Kit("TK_RoofBox", 16)
    k.push(T(0, -6, 0)); wall(k, "Skin", 12, 0, 10.5, 0.8, [(-0.5, 5.4, 0, 9)]); doorframe(k, -0.5, 5.4, 0, 9, 0.8); k.pop()
    for s in (-1, 1): k.box("Skin", (s * 5.6, 0, 5.25), (0.8, 12, 10.5)); k.col((s * 5.6, 0, 5.25), (0.8, 12, 10.5)); k.box("InWall", (s * 5.17, 0, 5.25), (0.06, 11, 10.5))
    k.box("Skin", (0, 5.6, 7.6), (12, 0.8, 5.8)); k.col((0, 5.6, 7.6), (12, 0.8, 5.8)); k.box("Core", (0, 5.6, 4.6), (11.4, 0.9, 0.5), bevel=0.04)
    slab(k, 13, 13, 11.3, 0.8); water_tank(k, -2.5, 2.0, 11.3); k.box("LampOff", (0, 0, 10.35), (3.2, 0.6, 0.24), bevel=0.04)
    return k
PIECES.update(TK_Stair=stair, TK_StairM=lambda: stair(True), TK_RoofBox=roofbox)
