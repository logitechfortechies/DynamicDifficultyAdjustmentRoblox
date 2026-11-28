
# bld_hospital: Shimokawa General Hospital (ward north lot). Blender units = studs.
# Roblox (x,y,z) = Blender (-x, z, y). Front (entrance) faces Blender +X = Roblox -X (the road).
exec(bpy.data.texts["tln_tools"].as_string())
import random
rnd = random.Random(7)
C = coll("BLD_Hospital", coll("TLN_Props"))
clear_coll(C)

FH = 12.0          # floor height
NF = 4             # floors
X0, X1 = -36.0, -2.0   # building depth (back .. front)
Y0, Y1 = -32.0, 32.0   # building length
H = FH * NF

def b(name, size, loc): return box(name, C, size, loc=loc)

# ---- lot ----
b("Ground_Lot", (88, 90, 0.4), (0, 0, 0.2))
for i in range(7):   # parking bays on the front lot
    y = -30 + i * 6
    b(f"Paint_bay{i}", (9, 0.25, 0.05), (30, y, 0.42))
b("Paint_bayend", (0.25, 36, 0.05), (34.5, -12, 0.42))
for i in range(5):   # ambulance lane hatching
    b(f"Paint_hatch{i}", (0.3, 5, 0.05), (6 + i * 2.2, 14, 0.42))

# ---- main block ----
b("Walls_main", (X1 - X0, Y1 - Y0, H), ((X0 + X1) / 2, 0, H / 2 + 0.4))
# annex (2 floors) behind, north end
b("Walls_annex", (20, 18, FH * 2), (X0 + 10, Y1 + 9, FH + 0.4))
# floor bands
for f in range(1, NF + 1):
    z = f * FH + 0.4
    b(f"Trim_bandF{f}", (X1 - X0 + 0.8, 0.8, 0.9), ((X0 + X1) / 2, Y0 - 0.0, z))
    b(f"Trim_bandB{f}", (X1 - X0 + 0.8, 0.8, 0.9), ((X0 + X1) / 2, Y1 + 0.0, z))
    b(f"Trim_bandL{f}", (0.8, Y1 - Y0 + 0.8, 0.9), (X1, 0, z))
    b(f"Trim_bandR{f}", (0.8, Y1 - Y0 + 0.8, 0.9), (X0, 0, z))
# parapet
b("Trim_parapetF", (0.8, Y1 - Y0 + 0.8, 2.0), (X1, 0, H + 1.4))
b("Trim_parapetB", (0.8, Y1 - Y0 + 0.8, 2.0), (X0, 0, H + 1.4))
b("Trim_parapetL", (X1 - X0, 0.8, 2.0), ((X0 + X1) / 2, Y0, H + 1.4))
b("Trim_parapetR", (X1 - X0, 0.8, 2.0), ((X0 + X1) / 2, Y1, H + 1.4))
b("Trim_annexTop", (20.6, 18.6, 0.9), (X0 + 10, Y1 + 9, FH * 2 + 0.4))

broken = set()
def window(prefix, x, y, z, w, h, axis, boarded=False, broke=False):
    """window on a wall facing +x/-x (axis 'x') or +y/-y (axis 'y'); x/y is the wall surface"""
    t = 0.15
    if axis in ("x+", "x-"):
        s = 1 if axis == "x+" else -1
        if broke:
            b(f"Hole_{prefix}", (0.1, w, h), (x + s * 0.03, y, z))
        else:
            b(f"Glass_{prefix}", (0.1, w, h), (x + s * 0.06, y, z))
        b(f"Frame_{prefix}t", (0.3, w + 0.4, t * 2), (x + s * 0.12, y, z + h / 2))
        b(f"Frame_{prefix}b", (0.6, w + 0.6, t * 2), (x + s * 0.25, y, z - h / 2))   # sill
        b(f"Frame_{prefix}l", (0.3, t * 2, h), (x + s * 0.12, y - w / 2, z))
        b(f"Frame_{prefix}r", (0.3, t * 2, h), (x + s * 0.12, y + w / 2, z))
        b(f"Frame_{prefix}m", (0.25, t, h), (x + s * 0.12, y, z))                    # mullion
        if boarded:
            for k in range(3):
                b(f"Wood_{prefix}{k}", (0.25, w + 0.6, 0.7), (x + s * 0.35, y, z - h / 3 + k * h / 3))
    else:
        s = 1 if axis == "y+" else -1
        if broke:
            b(f"Hole_{prefix}", (w, 0.1, h), (x, y + s * 0.03, z))
        else:
            b(f"Glass_{prefix}", (w, 0.1, h), (x, y + s * 0.06, z))
        b(f"Frame_{prefix}t", (w + 0.4, 0.3, t * 2), (x, y + s * 0.12, z + h / 2))
        b(f"Frame_{prefix}b", (w + 0.6, 0.6, t * 2), (x, y + s * 0.25, z - h / 2))
        b(f"Frame_{prefix}l", (t * 2, 0.3, h), (x - w / 2, y + s * 0.12, z))
        b(f"Frame_{prefix}r", (t * 2, 0.3, h), (x + w / 2, y + s * 0.12, z))
        b(f"Frame_{prefix}m", (t, 0.25, h), (x, y + s * 0.12, z))
        if boarded:
            for k in range(3):
                b(f"Wood_{prefix}{k}", (w + 0.6, 0.25, 0.7), (x, y + s * 0.35, z - h / 3 + k * h / 3))

wi = 0
for f in range(NF):
    zc = f * FH + 0.4 + 6.2
    # long sides (front +x, back -x): windows every 4 studs
    for k in range(15):
        y = Y0 + 4 + k * 4.0
        if f == 0 and abs(y) < 9:      # entrance bay on the front
            pass
        else:
            br = rnd.random() < 0.12
            bo = (f == 0 and rnd.random() < 0.7) or (not br and rnd.random() < 0.06)
            window(f"F{wi}", X1, y, zc, 3.0, 5.0, "x+", boarded=bo, broke=br); wi += 1
        br = rnd.random() < 0.1
        window(f"B{wi}", X0, y, zc, 3.0, 5.0, "x-", broke=br, boarded=(f == 0)); wi += 1
    # short sides
    for k in range(7):
        x = X0 + 3 + k * 4.6
        window(f"S{wi}", x, Y0, zc, 3.0, 5.0, "y-", broke=rnd.random() < 0.1, boarded=(f == 0)); wi += 1
        if f >= 2:
            window(f"N{wi}", x, Y1, zc, 3.0, 5.0, "y+", broke=rnd.random() < 0.1); wi += 1
# annex windows (north side)
for f in range(2):
    zc = f * FH + 0.4 + 6.2
    for k in range(4):
        x = X0 + 3 + k * 4.6
        window(f"A{wi}", x, Y1 + 18, zc, 3.0, 5.0, "y+", boarded=(f == 0), broke=rnd.random() < 0.15); wi += 1

# ---- entrance: recessed glass doors, porte-cochere, ramp ----
b("Hole_entry", (0.2, 14, 9), (X1 + 0.05, 0, 5.0))           # dark recess behind doors
for k in range(4):
    yy = -5.25 + k * 3.5
    b(f"Glass_door{k}", (0.12, 3.2, 8.2), (X1 + 0.12, yy, 4.6))
    b(f"Frame_door{k}", (0.3, 0.3, 8.6), (X1 + 0.2, yy - 1.75, 4.7))
b("Frame_doorTop", (0.4, 14.4, 0.6), (X1 + 0.2, 0, 9.2))
for k in range(5):   # planks across the doors
    b(f"Wood_door{k}", (0.3, 15, 0.8), (X1 + 0.5, rnd.uniform(-0.6, 0.6), 1.6 + k * 1.6))
b("Canopy_slab", (16, 18, 1.0), (X1 + 8, 0, 10.4))
b("Canopy_fascia", (16.4, 18.4, 0.5), (X1 + 8, 0, 9.7))
for (cx, cy) in ((X1 + 15, -8), (X1 + 15, 8)):
    cyl(f"Canopy_col{cx}{cy}", C, 0.7, 10, loc=(cx, cy, 5.2), axis="Z", segs=12)
b("Trim_ramp", (6, 18, 0.5), (X1 + 3, 0, 0.65))
b("Trim_curb", (0.5, 18, 0.6), (X1 + 6.2, 0, 0.7))
# entrance sign board above the canopy (text added in Roblox)
b("Sign_entry", (0.4, 16, 2.2), (X1 + 16.3, 0, 12.0))

# ---- roof ----
b("Roof_slab", (X1 - X0 - 0.2, Y1 - Y0 - 0.2, 0.3), ((X0 + X1) / 2, 0, H + 0.55))
b("Walls_penthouse", (9, 11, 6), (X0 + 8, -18, H + 3.4))
b("Walls_tankbase", (6, 6, 1.0), (X0 + 9, 14, H + 1.0))
cyl("Metal_tank", C, 2.6, 5.0, loc=(X0 + 9, 14, H + 4.0), axis="Z", segs=16)
for k in range(6):
    b(f"Metal_ac{k}", (2.6, 3.2, 2.2), (X0 + 20 + (k % 2) * 4, -6 + (k // 2) * 5, H + 1.8))
# rooftop name sign: frame + board facing the road
for k in range(3):
    b(f"Metal_signleg{k}", (0.4, 0.4, 7), (X1 - 3, -12 + k * 12, H + 4.0))
b("Metal_signbrace", (0.3, 26, 0.3), (X1 - 3, 0, H + 3.0))
b("Sign_roof", (0.6, 28, 5.0), (X1 - 2.6, 0, H + 6.4))

# ---- stains and damage (RE look) ----
for k in range(40):
    side = rnd.choice(["x+", "x-", "y-"])
    h = rnd.uniform(3, 14)
    z = rnd.uniform(4, H - 2) - h / 2
    w = rnd.uniform(0.4, 1.4)
    if side == "x+": b(f"Stain_{k}", (0.06, w, h), (X1 + 0.04, rnd.uniform(Y0 + 1, Y1 - 1), max(h / 2 + 0.5, z)))
    elif side == "x-": b(f"Stain_{k}", (0.06, w, h), (X0 - 0.04, rnd.uniform(Y0 + 1, Y1 - 1), max(h / 2 + 0.5, z)))
    else: b(f"Stain_{k}", (w, 0.06, h), (rnd.uniform(X0 + 1, X1 - 1), Y0 - 0.04, max(h / 2 + 0.5, z)))
# scorch over two broken upper windows
b("Stain_scorchA", (0.07, 6, 9), (X1 + 0.05, -20, 3 * FH + 3))
b("Stain_scorchB", (0.07, 5, 7), (X1 + 0.05, 22, 2 * FH + 5))

# ---- lot boundary: low wall + fence, gap at the entrance drive ----
def wallrun(name, a, bb, gap=None):
    (ax, ay), (bx, by) = a, bb
    L = math.hypot(bx - ax, by - ay)
    mx, my = (ax + bx) / 2, (ay + by) / 2
    if ax == bx:
        b(f"Trim_lw{name}", (0.8, L, 1.4), (mx, my, 1.1))
        n = int(L / 2.5)
        for i in range(n + 1):
            yy = ay + (by - ay) * i / max(1, n)
            if gap and gap[0] < yy < gap[1]: continue
            b(f"Fence_p{name}{i}", (0.2, 0.2, 3.2), (ax, yy, 3.4))
        b(f"Fence_rt{name}", (0.12, L, 0.15), (mx, my, 4.9))
        b(f"Fence_rb{name}", (0.12, L, 0.15), (mx, my, 2.2))
    else:
        b(f"Trim_lw{name}", (L, 0.8, 1.4), (mx, my, 1.1))
        n = int(L / 2.5)
        for i in range(n + 1):
            xx = ax + (bx - ax) * i / max(1, n)
            if gap and gap[0] < xx < gap[1]: continue
            b(f"Fence_p{name}{i}", (0.2, 0.2, 3.2), (xx, ay, 3.4))
        b(f"Fence_rt{name}", (L, 0.12, 0.15), (mx, my, 4.9))
        b(f"Fence_rb{name}", (L, 0.12, 0.15), (mx, my, 2.2))
# front fence (Blender x=+43.5) split for the drive (y -14..14)
wallrun("FrontA", (43.5, -44.5), (43.5, -14))
wallrun("FrontB", (43.5, 14), (43.5, 44.5))
wallrun("North", (-43.5, 44.5), (43.5, 44.5))
wallrun("South", (-43.5, -44.5), (43.5, -44.5))
wallrun("Back", (-43.5, -44.5), (-43.5, 44.5))
# gate posts
for yy in (-14.5, 14.5):
    b(f"Trim_gatepost{yy}", (1.6, 1.6, 4.5), (43.5, yy, 2.6))
b("Sign_gate", (0.4, 8, 3), (44.6, -20, 3.0))

# ---- quarantine checkpoint at the drive (WWZ) ----
def sandbag(name, x, y, z, rot):
    o = box(name, C, (1.6, 0.8, 0.5), loc=(x, y, z), rot=(0, 0, rot), bevel=0.18)
    return o
k = 0
for row in range(3):
    for i in range(7):
        sandbag(f"Sand_{k}", 36 - row * 0.1, -10 + i * 1.55 + (row % 2) * 0.75, 0.65 + row * 0.5, math.pi / 2); k += 1
for (yy) in (-13, 13):
    b(f"Jersey_{yy}", (1.6, 6, 2.6), (40, yy, 1.7))
b("Sign_quarantine", (0.2, 5, 2.5), (36.6, 0, 3.6))
