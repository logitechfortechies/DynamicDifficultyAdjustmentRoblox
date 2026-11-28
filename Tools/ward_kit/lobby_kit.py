# The Last Noobian - our own vehicle / street kit (Nov 21 2026), headless Blender.
#   blender -b --factory-startup -P lobby_kit.py -- all        (or piece names)
# Reuses ward_kit.py (Kit class, per-group meshes, marker cubes, FBX + manifest + preview).
# Replaces the Toolbox Humvee / troop truck / road with models built here.
#   LK_HMV        JGSDF High Mobility Vehicle (Toyota Kokidosha style): cab + canvas troop bay
#   LK_HMV_Wheel  its wheel (tyre + rim), modelled around the axle so TravelClient can spin it
import bpy, bmesh, math, json, os, sys, random
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
_src = open(os.path.join(HERE, "ward_kit.py"), encoding="utf-8").read()
_src = _src.replace('ROOT = r"C:\\Users\\ACER\\Documents\\TheLastNoobian"', 'ROOT = r"%s"' % os.path.join(HERE, "root"))
_src = _src.split('if __name__ == "__main__":')[0]
WK = {"__name__": "ward_kit", "__file__": os.path.join(HERE, "ward_kit.py")}
exec(compile(_src, "ward_kit.py", "exec"), WK)
Kit, T, Rz, Rx, Ry = WK["Kit"], WK["T"], WK["Rz"], WK["Rx"], WK["Ry"]
COLORS = WK["COLORS"]

OUT = os.path.join(HERE, "out")
PREV = os.path.join(HERE, "preview")
MAN = os.path.join(HERE, "manifest")
for _d in (OUT, PREV, MAN):
    os.makedirs(_d, exist_ok=True)
WK["OUT"], WK["PREV"], WK["MAN"] = OUT, PREV, MAN

COLORS.update({
    "OD": (0.26, 0.29, 0.2), "ODDark": (0.17, 0.19, 0.13), "Canvas": (0.33, 0.33, 0.24),
    "Chassis": (0.06, 0.06, 0.06), "Tyre": (0.035, 0.035, 0.035), "Rim": (0.2, 0.23, 0.15),
    "Chrome": (0.6, 0.6, 0.62), "HeadLamp": (1.0, 0.97, 0.85), "Amber": (1.0, 0.55, 0.05),
    "TailLamp": (0.75, 0.04, 0.02), "Plate": (0.92, 0.92, 0.9), "Seat": (0.1, 0.1, 0.09),
    "Strap": (0.12, 0.12, 0.08),
})

# ------------------------------------------------------------------ HMV
# studs; front = -Y; origin on the ground under the body centre
L_FRONT, L_REAR = -11.0, 10.9
HALF_W = 4.7
WHEEL_R, WHEEL_W = 2.25, 1.7
AXLE_F, AXLE_R = -6.9, 6.2
TRACK = 3.85
WHEEL_Z = WHEEL_R


def arch(k, y, side):
    """flared wheel arch over the wheel at axle y on side (-1/+1)"""
    x0 = side * (HALF_W - 0.35)
    for i in range(9):
        a0 = math.radians(180 * i / 9)
        a1 = math.radians(180 * (i + 1) / 9)
        r = WHEEL_R + 0.55
        p0 = (y - math.cos(a0) * r, WHEEL_Z + math.sin(a0) * r)
        p1 = (y - math.cos(a1) * r, WHEEL_Z + math.sin(a1) * r)
        cy, cz = (p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2
        seg = math.hypot(p1[0] - p0[0], p1[1] - p0[1])
        ang = math.degrees(math.atan2(p1[1] - p0[1], p1[0] - p0[0]))
        k.push(T(x0 + side * 0.32, cy, cz) @ Rx(ang))
        k.box("OD", (0, 0, 0), (0.75, seg + 0.05, 0.42), bevel=0.08)
        k.pop()


def hmv():
    k = Kit("LK_HMV", seed=73)
    # --- chassis rails, axles, diffs, under-tray
    for sx in (-1, 1):
        k.box("Chassis", (sx * 2.3, 0, 2.55), (0.6, 20.6, 0.9), bevel=0.06)
    for y in (AXLE_F, AXLE_R):
        k.cyl("Chassis", (-TRACK + 0.6, y, WHEEL_Z), (TRACK - 0.6, y, WHEEL_Z), 0.32, segs=10)
        k.sphere("Chassis", (0.4, y, WHEEL_Z - 0.1), 0.75, sub=2, sx=1.2, sy=1.0, sz=0.9)
        for sx in (-1, 1):  # coil springs + shocks
            for t in range(6):
                k.cyl("ODDark", (sx * 2.35, y - 0.35, WHEEL_Z + 0.5 + t * 0.22), (sx * 2.35, y + 0.35, WHEEL_Z + 0.6 + t * 0.22), 0.07, segs=6)
            k.cyl("Chrome", (sx * 2.9, y + 0.6, WHEEL_Z + 0.2), (sx * 2.6, y + 0.4, 3.6), 0.12, segs=8)
    k.cyl("Chassis", (0, AXLE_F + 1.2, 2.3), (0, AXLE_R - 1.0, 2.3), 0.22, segs=8)  # driveshaft
    k.box("Chassis", (0, -1.0, 2.15), (3.6, 4.0, 0.8), bevel=0.1)                    # transfer case
    k.cyl("Chrome", (1.6, 3.5, 2.0), (1.6, 10.6, 2.0), 0.22, segs=10)                   # exhaust
    # --- lower tub (the body sill), with bevelled edges
    k.box("OD", (0, 0.2, 3.85), (HALF_W * 2 - 0.4, 21.2, 2.1), bevel=0.22, segs=2)
    # side rub strip + steps under the doors
    for sx in (-1, 1):
        k.box("ODDark", (sx * (HALF_W - 0.1), 0.2, 3.25), (0.2, 21.0, 0.25))
        k.box("Chassis", (sx * (HALF_W + 0.05), -2.0, 2.7), (0.55, 3.2, 0.18), bevel=0.04)
        for i in range(5):
            k.box("Chrome", (sx * (HALF_W + 0.05), -3.3 + i * 0.65, 2.8), (0.5, 0.08, 0.05))
    for y in (AXLE_F, AXLE_R):
        for sx in (-1, 1):
            arch(k, y, sx)
    # --- hood: front clip with a gentle slope and a centre crease
    k.prism("OD", [(-HALF_W + 0.25, 4.9), (HALF_W - 0.25, 4.9), (HALF_W - 0.35, 6.25), (0.9, 6.45), (-0.9, 6.45), (-HALF_W + 0.35, 6.25)],
            'y', L_FRONT + 0.4, -3.9)
    for sx in (-1, 1):  # hood latches + louvres
        k.box("Chassis", (sx * (HALF_W - 0.45), L_FRONT + 1.0, 5.9), (0.25, 0.5, 0.35))
        for i in range(6):
            k.box("ODDark", (sx * 2.5, -8.2 + i * 0.55, 6.42), (1.6, 0.18, 0.06))
    # --- grille face: frame, vertical slats, headlights in square bezels, turn lamps
    gy = L_FRONT + 0.3
    k.box("OD", (0, gy, 4.9), (HALF_W * 2 - 0.4, 0.5, 2.6), bevel=0.12)
    for i in range(11):
        x = -1.9 + i * 0.38
        k.box("Chassis", (x, gy - 0.28, 5.0), (0.16, 0.12, 1.7))
    for sx in (-1, 1):
        k.box("ODDark", (sx * 3.25, gy - 0.3, 5.0), (1.5, 0.2, 1.5), bevel=0.1)
        k.cyl("Chrome", (sx * 3.25, gy - 0.32, 5.0), (sx * 3.25, gy - 0.52, 5.0), 0.58, segs=20)
        k.cyl("HeadLamp", (sx * 3.25, gy - 0.5, 5.0), (sx * 3.25, gy - 0.56, 5.0), 0.5, segs=20)
        k.box("Amber", (sx * 3.25, gy - 0.4, 3.95), (0.8, 0.2, 0.3), bevel=0.05)
    # --- front bumper: heavy bar, tow hooks, winch drum, plate
    by = L_FRONT - 0.15
    k.box("ODDark", (0, by, 3.05), (HALF_W * 2 + 0.2, 0.7, 0.85), bevel=0.12)
    for sx in (-1, 1):
        k.box("Chassis", (sx * 2.9, by - 0.35, 2.75), (0.35, 0.6, 0.35))
        k.cyl("Chassis", (sx * 2.9 - 0.25, by - 0.65, 2.65), (sx * 2.9 + 0.25, by - 0.65, 2.65), 0.2, segs=8, r2=0.2)
    k.cyl("Chassis", (-1.1, by - 0.2, 3.7), (1.1, by - 0.2, 3.7), 0.38, segs=14)
    k.box("Plate", (0, by - 0.38, 3.1), (2.4, 0.06, 0.55))
    # --- cab: A-pillars, framed windscreen (slight rake), doors with windows, roof (canvas)
    cy0, cy1 = -3.9, 0.9
    k.push(T(0, cy0 + 0.25, 6.3) @ Rx(-10))
    k.box("OD", (0, 0, 1.45), (HALF_W * 2 - 0.5, 0.35, 0.3))          # header
    k.box("OD", (0, 0, 0.05), (HALF_W * 2 - 0.5, 0.35, 0.3))          # cowl
    for sx in (-1, 0, 1):
        k.box("OD", (sx * (HALF_W - 0.4), 0, 0.75), (0.28 if sx else 0.18, 0.35, 1.45))
    for sx in (-1, 1):
        k.box("Glass", (sx * 2.15, 0.02, 0.75), (3.9, 0.08, 1.15))
        k.box("Chassis", (sx * 2.15, -0.25, 1.35), (0.08, 0.1, 1.0))   # wiper
    k.pop()
    for sx in (-1, 1):
        x = sx * (HALF_W - 0.15)
        # door: lower panel, window frame, glass, handle, hinges
        k.box("OD", (x, (cy0 + cy1) / 2, 5.75), (0.25, cy1 - cy0 - 0.3, 1.9), bevel=0.08)
        k.box("ODDark", (x + sx * 0.14, (cy0 + cy1) / 2, 5.75), (0.04, cy1 - cy0 - 0.5, 0.04))
        k.box("OD", (x, cy0 + 0.25, 7.5), (0.25, 0.3, 1.6))
        k.box("OD", (x, cy1 - 0.25, 7.5), (0.25, 0.3, 1.6))
        k.box("Glass", (x, (cy0 + cy1) / 2, 7.5), (0.08, cy1 - cy0 - 0.8, 1.35))
        k.box("Chrome", (x + sx * 0.18, cy1 - 1.0, 6.2), (0.1, 0.5, 0.12))
        for z in (5.3, 6.3):
            k.box("Chassis", (x + sx * 0.15, cy0 + 0.35, z), (0.12, 0.25, 0.3))
        # mirror on an arm
        k.cyl("Chassis", (x, cy0 + 0.3, 6.6), (x + sx * 1.0, cy0 - 0.1, 7.2), 0.06, segs=6)
        k.box("Chassis", (x + sx * 1.05, cy0 - 0.15, 7.45), (0.15, 0.55, 0.85), bevel=0.05)
        k.box("Glass", (x + sx * 1.05, cy0 - 0.15 + 0.02, 7.45), (0.17, 0.4, 0.7))
    k.box("Canvas", (0, (cy0 + cy1) / 2 + 0.2, 8.55), (HALF_W * 2 - 0.3, cy1 - cy0 + 0.4, 0.35), bevel=0.15, segs=2)
    # seats + wheel + dash (seen through the glass)
    k.box("Seat", (0, cy0 + 0.6, 6.4), (HALF_W * 2 - 0.8, 0.6, 0.5))
    for sx in (-1, 1):
        k.box("Seat", (sx * 2.1, cy1 - 1.2, 5.6), (1.8, 1.6, 0.4), bevel=0.1)
        k.box("Seat", (sx * 2.1, cy1 - 0.45, 6.6), (1.8, 0.35, 1.8), bevel=0.1)
    k.cyl("Chassis", (-2.1, cy0 + 1.2, 6.9), (-2.1, cy0 + 1.35, 7.05), 0.6, segs=16)
    # --- troop bay: tailgate box, canvas cover over bows, roll-up flaps, straps, side benches
    ry0, ry1 = cy1, L_REAR
    for sx in (-1, 1):
        k.box("OD", (sx * (HALF_W - 0.15), (ry0 + ry1) / 2, 5.6), (0.25, ry1 - ry0, 1.6), bevel=0.06)
        for i in range(4):  # side ribs on the bed
            k.box("ODDark", (sx * (HALF_W - 0.02), ry0 + 1.5 + i * 2.6, 5.5), (0.12, 0.18, 1.3))
    k.box("OD", (0, ry1 - 0.12, 5.4), (HALF_W * 2 - 0.3, 0.25, 1.2), bevel=0.06)  # tailgate
    for sx in (-1, 1):
        k.box("TailLamp", (sx * 3.6, ry1 + 0.02, 4.4), (0.6, 0.12, 0.35), bevel=0.04)
        k.box("Amber", (sx * 3.6, ry1 + 0.02, 4.0), (0.6, 0.12, 0.25), bevel=0.04)
    k.box("Plate", (0, ry1 + 0.05, 4.2), (2.2, 0.05, 0.5))
    k.box("ODDark", (0, ry1 + 0.2, 3.0), (HALF_W * 2 - 0.6, 0.6, 0.7), bevel=0.1)    # rear bumper
    k.cyl("Chassis", (0, ry1 + 0.5, 3.0), (0, ry1 + 0.9, 3.0), 0.22, segs=10)        # pintle
    # canvas: a tunnel over 5 bows, each panel bellied a little between bows
    bows = [ry0 + 0.2 + i * (ry1 - ry0 - 0.4) / 4 for i in range(5)]
    H0, H1, R = 6.35, 9.6, HALF_W - 0.2

    def prof(t):  # t 0..1 around the tunnel: side wall up, rounded shoulder, flat top
        if t < 0.3:
            s = t / 0.3
            return (-R, H0 + s * (H1 - 0.9 - H0))
        if t > 0.7:
            s = (t - 0.7) / 0.3
            return (R, H1 - 0.9 - s * (H1 - 0.9 - H0))
        a = math.pi * (1 - (t - 0.3) / 0.4)
        return (math.cos(a) * R, H1 - 0.9 + math.sin(a) * 0.9)

    NU, NV = 30, 7
    tmp = bmesh.new()
    rows = []
    for bi in range(4):
        y0, y1 = bows[bi], bows[bi + 1]
        for j in range(NV + (1 if bi == 3 else 0)):
            v = j / NV
            y = y0 + (y1 - y0) * v
            sag = math.sin(math.pi * v) * 0.16
            row = []
            for i in range(NU + 1):
                x, z = prof(i / NU)
                sx = 0 if abs(x) < 1e-6 else (1 if x > 0 else -1)
                inward = sag * (0.4 + 0.6 * (i / NU > 0.3 and i / NU < 0.7))
                if 0.3 < i / NU < 0.7:
                    z -= inward
                else:
                    x -= sx * inward
                row.append(tmp.verts.new((x, y, z)))
            rows.append(row)
    for a in range(len(rows) - 1):
        for i in range(NU):
            tmp.faces.new((rows[a][i], rows[a][i + 1], rows[a + 1][i + 1], rows[a + 1][i]))
    k.merge("Canvas", tmp)
    # front end panel of the tunnel (closes it over the cab roof)
    k.prism("Canvas", [prof(i / NU) for i in range(NU + 1)], 'y', bows[0] - 0.05, bows[0] + 0.12)
    for y in bows:  # bows (seen as ridges) + tie-down straps
        pts = [prof(i / 24) for i in range(25)]
        for i in range(24):
            (x0, z0), (x1, z1) = pts[i], pts[i + 1]
            k.cyl("Strap", (x0 * 1.02, y, z0 + 0.03), (x1 * 1.02, y, z1 + 0.03), 0.08, segs=6)
    for sx in (-1, 1):  # rolled flap at the bed rail + lashing hooks
        k.cyl("Canvas", (sx * (R + 0.05), ry0 + 0.3, H0 + 0.05), (sx * (R + 0.05), ry1 - 0.3, H0 + 0.05), 0.22, segs=10)
        for i in range(8):
            k.box("Chassis", (sx * (HALF_W - 0.02), ry0 + 0.8 + i * 1.25, 6.15), (0.12, 0.18, 0.25))
    # rear opening: rolled-up back flap and a dark interior + benches
    k.cyl("Canvas", (-R + 0.3, ry1 - 0.25, H1 - 0.35), (R - 0.3, ry1 - 0.25, H1 - 0.35), 0.32, segs=12)
    k.box("Core", (0, (ry0 + ry1) / 2, 7.2), (HALF_W * 2 - 1.8, ry1 - ry0 - 0.8, 2.5))
    for sx in (-1, 1):
        k.box("Seat", (sx * 2.9, (ry0 + ry1) / 2 + 0.5, 6.3), (1.2, ry1 - ry0 - 1.6, 0.25))
    # jerrycans on the tailgate corners + antenna whip
    for sx in (-1, 1):
        k.box("ODDark", (sx * 3.7, ry1 + 0.55, 5.7), (0.6, 0.5, 1.3), bevel=0.08)
        k.box("Chassis", (sx * 3.7, ry1 + 0.55, 6.45), (0.25, 0.25, 0.2))
    k.cyl("Chassis", (3.8, ry1 - 0.5, 6.4), (3.8, ry1 - 0.5, 6.9), 0.15, segs=8)
    k.cyl("Chassis", (3.8, ry1 - 0.5, 6.9), (3.75, ry1 - 0.2, 14.0), 0.035, segs=5)
    # colliders: body box (vehicles are anchored props; players walk around them)
    k.col((0, 0, 5.3), (HALF_W * 2, L_REAR - L_FRONT, 8.4))
    # anchors: wheel centres (Roblox piece space) for the wheel instances, headlights
    for name, (sx, y) in {"FL": (-1, AXLE_F), "FR": (1, AXLE_F), "RL": (-1, AXLE_R), "RR": (1, AXLE_R)}.items():
        k.anchor("Wheel", (sx * TRACK, y, WHEEL_Z), (WHEEL_W, WHEEL_R * 2, WHEEL_R * 2), id=name, side=sx)
    for sx in (-1, 1):
        k.anchor("Headlight", (sx * 3.25, gy - 0.6, 5.0), (0.5, 0.5, 0.5), side=sx)
    return k


def hmv_wheel():
    """one wheel around its axle (Blender X axis = the axle), centred on the origin"""
    k = Kit("LK_HMV_Wheel", seed=5)
    R, W = WHEEL_R, WHEEL_W
    # tyre: a rounded torus-ish carcass + 28 chunky tread lugs
    tmp = bmesh.new()
    NU, NV = 36, 10
    rings = []
    for i in range(NV + 1):
        a = math.pi * i / NV  # around the tyre's cross-section, inner sidewall -> tread -> outer sidewall
        cx = -math.cos(a) * W / 2
        rr = R * 0.66 + math.sin(a) * R * 0.32
        ring = []
        for j in range(NU):
            t = 2 * math.pi * j / NU
            ring.append(tmp.verts.new((cx, math.cos(t) * rr, math.sin(t) * rr)))
        rings.append(ring)
    for i in range(NV):
        for j in range(NU):
            jn = (j + 1) % NU
            tmp.faces.new((rings[i][j], rings[i][jn], rings[i + 1][jn], rings[i + 1][j]))
    k.merge("Tyre", tmp)
    for j in range(28):
        t = 360 * j / 28
        k.push(Rx(t))
        off = 0.22 if j % 2 else -0.22
        k.box("Tyre", (off, 0, R - 0.02), (W * 0.42, 0.42, 0.2), bevel=0.05)
        k.pop()
    # rim (both faces), hub, 8 lug nuts, central tyre-inflation valve
    for sx in (-1, 1):
        k.cyl("Rim", (sx * W * 0.12, 0, 0), (sx * W * 0.38, 0, 0), R * 0.66, segs=28)
        k.cyl("Rim", (sx * W * 0.38, 0, 0), (sx * W * 0.46, 0, 0), R * 0.4, segs=24)
        for i in range(8):
            a = 2 * math.pi * i / 8
            k.cyl("Chassis", (sx * W * 0.46, math.cos(a) * R * 0.28, math.sin(a) * R * 0.28),
                  (sx * W * 0.53, math.cos(a) * R * 0.28, math.sin(a) * R * 0.28), 0.09, segs=6)
        k.cyl("Chassis", (sx * W * 0.46, 0, 0), (sx * W * 0.56, 0, 0), 0.25, segs=12)
    k.col((0, 0, 0), (W, R * 2, R * 2))
    return k


PIECES = {"LK_HMV": hmv, "LK_HMV_Wheel": hmv_wheel}
WK["PIECES"].update(PIECES)


# ------------------------------------------------------------------ street / camp props
COLORS.update({
    "ConcreteT": (0.58, 0.57, 0.54), "ConcreteDark": (0.36, 0.36, 0.35), "Rebar": (0.3, 0.16, 0.08),
    "DrumPaint": (0.2, 0.27, 0.32), "Rust": (0.38, 0.17, 0.07), "Steel": (0.45, 0.46, 0.48),
    "WoodCrate": (0.45, 0.36, 0.22), "WoodPale": (0.66, 0.55, 0.38), "Rope": (0.55, 0.48, 0.33),
    "Stencil": (0.9, 0.88, 0.8), "Reflect": (0.95, 0.75, 0.1), "Net": (0.16, 0.2, 0.12), "NetLeaf": (0.25, 0.28, 0.15),
    "Pot": (0.55, 0.28, 0.17), "Soil": (0.16, 0.11, 0.07), "Leaf": (0.17, 0.34, 0.14), "LeafLight": (0.3, 0.45, 0.18),
    "Alu": (0.72, 0.73, 0.75), "Sand": (0.62, 0.55, 0.4), "Wire": (0.28, 0.28, 0.27), "BollardPaint": (0.12, 0.12, 0.13),
})


def twall():
    """concrete T-wall: 6 wide, 13.3 tall, 4.5 deep footing"""
    k = Kit("LK_TWall", seed=11)
    W, H = 6.0, 13.3
    k.box("ConcreteT", (0, 0, 0.75), (W, 4.5, 1.5), bevel=0.12, segs=2)            # footing
    k.prism("ConcreteT", [(-W / 2, 1.5), (W / 2, 1.5), (W / 2, 2.6), (-W / 2, 2.6)], 'x', -0.6, 0.6)  # placeholder (overwritten below)
    k.groups.pop("ConcreteT", None)
    k.box("ConcreteT", (0, 0, 0.75), (W, 4.5, 1.5), bevel=0.12, segs=2)
    # tapered stem: 1.2 thick at the foot, 0.9 at the top, haunch into the footing
    k.prism("ConcreteT", [(-0.6, 1.5), (0.6, 1.5), (0.45, H - 0.25), (-0.45, H - 0.25)], 'x', -W / 2, W / 2)
    k.prism("ConcreteT", [(-1.25, 1.5), (1.25, 1.5), (0.6, 2.4), (-0.6, 2.4)], 'x', -W / 2, W / 2)
    k.box("ConcreteT", (0, 0, H - 0.15), (W, 0.9, 0.3), bevel=0.1)
    # lifting eyes, chipped corners, drain notch, stencilled number, weathering streaks
    for sx in (-1, 1):
        k.cyl("Rebar", (sx * 1.6, -0.12, H - 0.05), (sx * 1.6, 0.12, H - 0.05), 0.32, segs=10)
        k.box("ConcreteDark", (sx * (W / 2 - 0.25), -0.47, H - 0.7), (0.5, 0.06, 0.9))
    k.box("ConcreteDark", (0, -2.26, 0.35), (1.2, 0.05, 0.5))
    k.box("Stencil", (0.9, -0.62, 3.6), (1.3, 0.04, 0.6))
    for i in range(5):
        x = -2.4 + i * 1.15 + k.rnd.uniform(-0.2, 0.2)
        L = k.rnd.uniform(2.5, 6.0)
        k.box("ConcreteDark", (x, -0.55, H - 0.4 - L / 2), (0.14, 0.03, L))
    k.col((0, 0, H / 2), (W, 1.2, H))
    k.col((0, 0, 0.75), (W, 4.5, 1.5))
    return k


def hesco():
    """Hesco bastion cell: 5x5x5 welded-mesh cage, geotextile liner, sand"""
    k = Kit("LK_Hesco", seed=12)
    S, H = 5.0, 5.0
    k.box("Sand", (0, 0, H / 2 - 0.1), (S - 0.12, S - 0.12, H - 0.25), bevel=0.25, segs=2)   # liner (bulges)
    k.box("Sand", (0, 0, H - 0.3), (S - 0.5, S - 0.5, 0.25))
    n = 7
    for i in range(n + 1):
        t = -S / 2 + S * i / n
        for (ax, sgn) in (("x", -1), ("x", 1), ("y", -1), ("y", 1)):
            if ax == "x":
                k.box("Wire", (t, sgn * S / 2, H / 2), (0.07, 0.07, H))
            else:
                k.box("Wire", (sgn * S / 2, t, H / 2), (0.07, 0.07, H))
        z = H * i / n
        for sgn in (-1, 1):
            k.box("Wire", (0, sgn * S / 2, z), (S, 0.07, 0.07))
            k.box("Wire", (sgn * S / 2, 0, z), (0.07, S, 0.07))
    for (x, y) in ((-1, -1), (1, -1), (-1, 1), (1, 1)):  # corner coil joints
        k.cyl("Steel", (x * S / 2, y * S / 2, 0.1), (x * S / 2, y * S / 2, H), 0.1, segs=6)
    k.col((0, 0, H / 2), (S, S, H))
    return k


def barrel():
    """55-gallon drum: 2.2 dia, 3.1 tall; ribs, chimes, bungs, rust and a dent"""
    k = Kit("LK_Barrel", seed=13)
    R, H = 1.1, 3.1
    tmp = bmesh.new()
    rings = []
    NU = 28
    zs = [0.0, 0.08, 0.12, 1.0, 1.05, 1.1, 2.0, 2.05, 2.1, 2.98, 3.02, 3.1]
    for z in zs:
        r = R * (1.035 if z in (1.05, 2.05) else 1.0) * (0.97 if z in (0.0, 3.1) else 1.0)
        ring = []
        for j in range(NU):
            a = 2 * math.pi * j / NU
            dent = 0.0
            if 1.2 < z < 2.0 and 0.3 < a < 1.1:
                dent = 0.12 * math.sin((a - 0.3) / 0.8 * math.pi)
            ring.append(tmp.verts.new((math.cos(a) * (r - dent), math.sin(a) * (r - dent), z)))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for j in range(NU):
            jn = (j + 1) % NU
            tmp.faces.new((rings[i][j], rings[i][jn], rings[i + 1][jn], rings[i + 1][j]))
    tmp.faces.new(list(reversed(rings[0])))
    tmp.faces.new(rings[-1])
    k.merge("DrumPaint", tmp)
    k.cyl("DrumPaint", (0, 0, H - 0.12), (0, 0, H - 0.05), R - 0.05, segs=NU)    # recessed lid
    for (x, y, r) in ((0.55, 0.2, 0.17), (-0.6, -0.1, 0.1)):
        k.cyl("Steel", (x, y, H - 0.06), (x, y, H + 0.02), r, segs=10)
    for i in range(4):  # rust bands + drips
        a = k.rnd.uniform(0, 2 * math.pi)
        k.push(Rz(math.degrees(a)))
        k.box("Rust", (R + 0.005, 0, k.rnd.uniform(0.2, 0.6)), (0.02, k.rnd.uniform(0.3, 0.7), k.rnd.uniform(0.3, 0.8)))
        k.pop()
    k.box("Stencil", (0, -R - 0.005, 1.55), (0.9, 0.02, 0.35))
    k.col((0, 0, H / 2), (R * 2, R * 2, H))
    return k


def bollard():
    k = Kit("LK_Bollard", seed=14)
    k.cyl("BollardPaint", (0, 0, 0), (0, 0, 4.7), 0.33, segs=18)
    k.sphere("BollardPaint", (0, 0, 4.7), 0.33, sub=2, sz=0.6)
    for z in (3.6, 4.15):
        k.cyl("Reflect", (0, 0, z), (0, 0, z + 0.22), 0.345, segs=18)
    k.cyl("Steel", (0, 0, 0), (0, 0, 0.12), 0.55, segs=18)
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        k.cyl("Steel", (math.cos(a) * 0.42, math.sin(a) * 0.42, 0.1), (math.cos(a) * 0.42, math.sin(a) * 0.42, 0.2), 0.06, segs=6)
    k.col((0, 0, 2.5), (0.7, 0.7, 5.0))
    return k


def crate():
    """long military crate 3.9 x 7.3 x 3.9 with rope handles, battens, latches"""
    k = Kit("LK_Crate", seed=15)
    W, D, H = 3.9, 7.3, 3.9
    k.box("WoodCrate", (0, 0, H / 2), (W - 0.2, D - 0.2, H - 0.2), bevel=0.05)
    for y in (-D / 2 + 0.25, D / 2 - 0.25, -D / 6, D / 6):
        k.box("WoodPale", (0, y, H / 2), (W, 0.35, H), bevel=0.04)
    for z in (0.15, H - 0.15):
        k.box("WoodPale", (0, 0, z), (W, D, 0.3), bevel=0.04)
    for sx in (-1, 1):
        for y in (-D / 3, D / 3):
            k.box("Steel", (sx * (W / 2 + 0.03), y, H - 0.6), (0.06, 0.5, 0.35))
        k.cyl("Rope", (sx * (W / 2 + 0.12), -0.6, H * 0.55), (sx * (W / 2 + 0.12), 0.6, H * 0.55), 0.09, segs=6)
    k.box("Stencil", (0, -D / 2 - 0.01, H * 0.55), (2.2, 0.03, 0.8))
    k.box("Stencil", (W / 2 + 0.01, 1.8, H * 0.5), (0.03, 1.8, 0.5))
    k.col((0, 0, H / 2), (W, D, H))
    return k


def pallet():
    """pallet 3.7 x 4.3, 0.5 high: top boards, three stringers, bottom boards"""
    k = Kit("LK_Pallet", seed=16)
    W, D = 3.7, 4.3
    for i in range(7):
        x = -W / 2 + 0.25 + i * (W - 0.5) / 6
        k.box("WoodPale", (x, 0, 0.45), (0.42, D, 0.1), bevel=0.02)
    for y in (-D / 2 + 0.25, 0, D / 2 - 0.25):
        k.box("WoodCrate", (0, y, 0.25), (W, 0.4, 0.3), bevel=0.02)
        for x in (-W / 2 + 0.3, 0, W / 2 - 0.3):
            k.box("WoodPale", (x, y, 0.25), (0.55, 0.42, 0.3))
    for x in (-W / 2 + 0.25, 0, W / 2 - 0.25):
        k.box("WoodPale", (x, 0, 0.05), (0.5, D, 0.1))
    k.col((0, 0, 0.25), (W, D, 0.5))
    return k


def plant():
    """potted shrub: terracotta pot, soil, a clump of leaves (1.7 x 4.2)"""
    k = Kit("LK_Plant", seed=17)
    k.cyl("Pot", (0, 0, 0), (0, 0, 1.4), 0.62, segs=20, r2=0.82)
    k.cyl("Pot", (0, 0, 1.3), (0, 0, 1.5), 0.86, segs=20)
    k.cyl("Soil", (0, 0, 1.4), (0, 0, 1.45), 0.76, segs=20)
    for i in range(26):
        a = k.rnd.uniform(0, 2 * math.pi)
        r = k.rnd.uniform(0.0, 0.55)
        h = k.rnd.uniform(1.2, 2.6)
        base = (math.cos(a) * r * 0.4, math.sin(a) * r * 0.4, 1.45)
        tip = (math.cos(a) * (r + 0.3), math.sin(a) * (r + 0.3), 1.45 + h)
        k.cyl("Wood", base, tip, 0.03, segs=4)
        g = "Leaf" if i % 3 else "LeafLight"
        k.sphere(g, tip, k.rnd.uniform(0.25, 0.42), sub=1, sx=1.0, sy=0.55, sz=0.8)
    k.col((0, 0, 0.75), (1.6, 1.6, 1.5))
    return k


def stepladder():
    """aluminium A-frame ladder, 8.9 tall, splayed 6.4 deep"""
    k = Kit("LK_Stepladder", seed=18)
    H, D, W = 8.6, 6.0, 2.4
    top = (0, 0, H)
    for sy in (-1, 1):
        for sx in (-1, 1):
            k.cyl("Alu", (sx * W / 2, sy * D / 2, 0), (sx * W / 2 * 0.8, sy * 0.25, H - 0.1), 0.12, segs=8)
            k.box("Rubber", (sx * W / 2, sy * D / 2, 0.1), (0.3, 0.3, 0.2))
    for i in range(1, 7):  # treads on the front side
        t = i / 7
        y = -(D / 2) * (1 - t) - 0.25 * t
        w = W * (1 - 0.2 * t)
        k.box("Alu", (0, y, H * t), (w, 0.55, 0.12), bevel=0.02)
    for i in (2, 4):  # rear braces
        t = i / 7
        y = (D / 2) * (1 - t) + 0.25 * t
        k.cyl("Alu", (-W / 2 * (1 - 0.2 * t), y, H * t), (W / 2 * (1 - 0.2 * t), y, H * t), 0.07, segs=6)
    k.box("Alu", (0, 0, H + 0.1), (W * 0.9, 1.0, 0.25), bevel=0.05)       # top cap
    k.box("Reflect", (0, -0.51, H + 0.1), (W * 0.6, 0.02, 0.15))
    for sx in (-1, 1):  # spreader bars
        k.cyl("Steel", (sx * W * 0.42, -D * 0.25, H * 0.45), (sx * W * 0.42, D * 0.25, H * 0.45), 0.04, segs=5)
    k.col((0, 0, H / 2), (W, D, H))
    return k


def camonet():
    """camouflage net draped over 4 poles (18 x 13 footprint, 4.6 high): a sagging sheet with leaf scraps"""
    k = Kit("LK_CamoNet", seed=19)
    W, D, H = 17.5, 12.5, 4.6
    poles = [(-W / 2 + 0.6, -D / 2 + 0.6), (W / 2 - 0.6, -D / 2 + 0.6), (-W / 2 + 0.6, D / 2 - 0.6), (W / 2 - 0.6, D / 2 - 0.6), (0, 0)]
    for i, (x, y) in enumerate(poles):
        k.cyl("Wood", (x, y, 0), (x, y, H + (0.6 if i == 4 else 0)), 0.1, segs=6)
    NX, NY = 26, 18
    tmp = bmesh.new()
    grid = []
    for j in range(NY + 1):
        row = []
        for i in range(NX + 1):
            x = -W / 2 + W * i / NX
            y = -D / 2 + D * j / NY
            # height: tent over the poles, sagging between, drooping at the edges
            dc = math.hypot(x / (W / 2), y / (D / 2))
            z = H + 0.6 * max(0, 1 - dc * 1.6) - 0.55 * (math.sin(math.pi * i / NX * 2) ** 2) * (math.sin(math.pi * j / NY * 2) ** 2)
            edge = min(i, NX - i, j, NY - j)
            if edge == 0:
                z -= 1.6
            elif edge == 1:
                z -= 0.5
            z += k.rnd.uniform(-0.12, 0.12)
            row.append(tmp.verts.new((x, y, z)))
        grid.append(row)
    for j in range(NY):
        for i in range(NX):
            tmp.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
    # double-sided: a copy with flipped faces
    k.merge("Net", tmp)
    tmp2 = bmesh.new()
    g2 = [[tmp2.verts.new(v) for v in [vv.co.copy() for vv in []]] for _ in []]
    tmp2.free()
    for n in range(140):  # leaf scraps hanging off the net
        i = k.rnd.randint(0, NX - 1)
        j = k.rnd.randint(0, NY - 1)
        x = -W / 2 + W * (i + 0.5) / NX
        y = -D / 2 + D * (j + 0.5) / NY
        z = H - 0.1 + k.rnd.uniform(-0.6, 0.3)
        k.push(T(x, y, z) @ Rz(k.rnd.uniform(0, 360)) @ Rx(k.rnd.uniform(-60, 60)))
        k.box("NetLeaf", (0, 0, 0), (0.6, 0.05, 0.45))
        k.pop()
    k.col((0, 0, 0.1), (0.1, 0.1, 0.1))
    return k


PIECES.update({"LK_TWall": twall, "LK_Hesco": hesco, "LK_Barrel": barrel, "LK_Bollard": bollard, "LK_Crate": crate,
               "LK_Pallet": pallet, "LK_Plant": plant, "LK_Stepladder": stepladder, "LK_CamoNet": camonet})
WK["PIECES"].update(PIECES)

COLORS.update({"RailPaint": (0.72, 0.73, 0.74), "LampGlow": (1.0, 0.96, 0.85), "Grate": (0.12, 0.12, 0.13)})


def guardrail():
    """Japanese guard-pipe rail section: 5.4 wide, 3.1 tall; posts at both ends, 2 rails, balusters"""
    k = Kit("LK_GuardRail", seed=21)
    W = 5.4
    for sx in (-1, 1):
        x = sx * (W / 2 - 0.2)
        k.cyl("RailPaint", (x, 0, 0), (x, 0, 3.0), 0.2, segs=14)
        k.sphere("RailPaint", (x, 0, 3.0), 0.21, sub=2, sz=0.7)
        k.cyl("Steel", (x, 0, 0), (x, 0, 0.12), 0.34, segs=14)
    for z in (1.15, 2.55):
        k.cyl("RailPaint", (-W / 2 + 0.2, 0, z), (W / 2 - 0.2, 0, z), 0.12, segs=12)
    for i in range(1, 8):
        x = -W / 2 + 0.2 + i * (W - 0.4) / 8
        k.cyl("RailPaint", (x, 0, 1.15), (x, 0, 2.55), 0.055, segs=8)
    k.box("Reflect", (0, -0.13, 2.55), (0.5, 0.03, 0.18))
    k.col((0, 0, 1.55), (W, 0.5, 3.1))
    return k


def lampbollard():
    """lit bollard: 3.8 tall steel post, a frosted lamp head with a cap"""
    k = Kit("LK_LampBollard", seed=22)
    k.cyl("Steel", (0, 0, 0), (0, 0, 0.15), 0.42, segs=18)
    k.cyl("RailPaint", (0, 0, 0.15), (0, 0, 3.3), 0.22, segs=18, r2=0.19)
    k.cyl("Steel", (0, 0, 3.3), (0, 0, 3.38), 0.27, segs=18)
    k.cyl("LampGlow", (0, 0, 3.38), (0, 0, 3.75), 0.24, segs=18)
    k.cyl("Steel", (0, 0, 3.75), (0, 0, 3.85), 0.3, segs=18)
    k.sphere("Steel", (0, 0, 3.85), 0.3, sub=2, sz=0.35)
    k.col((0, 0, 1.9), (0.6, 0.6, 3.8))
    k.anchor("Light", (0, 0, 3.55), (0.4, 0.4, 0.4))
    return k


def drain():
    """roadside storm drain: concrete frame 4 x 2 with a slotted steel grate"""
    k = Kit("LK_Drain", seed=23)
    W, D, H = 4.0, 2.0, 0.4
    for sx in (-1, 1):
        k.box("ConcreteT", (sx * (W / 2 - 0.2), 0, H / 2), (0.4, D, H), bevel=0.05)
    for sy in (-1, 1):
        k.box("ConcreteT", (0, sy * (D / 2 - 0.2), H / 2), (W - 0.8, 0.4, H), bevel=0.05)
    k.box("Core", (0, 0, 0.05), (W - 0.8, D - 0.8, 0.1))
    for i in range(12):
        x = -W / 2 + 0.55 + i * (W - 1.1) / 11
        k.box("Grate", (x, 0, H - 0.08), (0.1, D - 0.8, 0.12))
    k.box("Grate", (0, 0, H - 0.12), (W - 0.8, 0.1, 0.08))
    k.col((0, 0, H / 2), (W, D, H))
    return k


PIECES.update({"LK_GuardRail": guardrail, "LK_LampBollard": lampbollard, "LK_Drain": drain})
WK["PIECES"].update(PIECES)




if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["all"]
    names = list(PIECES.keys()) if (not argv or argv[0] == "all") else argv
    s = WK["run"](names)
    print("SUMMARY", json.dumps(s))
