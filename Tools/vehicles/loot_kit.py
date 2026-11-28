# loot_kit.py - human-scale loot and interaction props for The Last Noobian (Nov 20 2026)
#   blender -b --factory-startup --python loot_kit.py -- [--nobake] [--noprev]
# Built on veh_kit (same pipeline). Every prop sits side by side along +X in one scene so they
# share ONE baked atlas ("Loot" set): one FBX + 4 textures for the whole set. Parts are named
# "<Prop><Piece>" (RifleCaseBody, RifleCaseLid, LockerDoor ...); manifest anchors "<Prop>Origin"
# give each prop's origin (back of the footprint on the floor, front toward -Y).
import bpy, math, os, sys, json, time, traceback
from mathutils import Vector, Matrix
_here = os.path.dirname(os.path.abspath(__file__)) if "__file__" in globals() else os.getcwd()
_vk = open(os.path.join(_here, "veh_kit.py"), encoding="utf-8").read().split('if __name__ == "__main__":')[0]
exec(compile(_vk, "veh_kit.py", "exec"), globals())

KINDS.update({
    "cardboard": dict(base=(0.40, 0.24, 0.10), wear=(0.62, 0.47, 0.30), metal=0, rough=0.88, edge=0.6, scratch=0.12, patch=0.5, mottle=0.25, dirt=0.5, dirtz=0.25),
    "tape": dict(base=(0.52, 0.40, 0.20), wear=(0.70, 0.60, 0.42), metal=0, rough=0.32, edge=0.2, scratch=0.2),
    "paper": dict(base=(0.74, 0.71, 0.62), wear=(0.85, 0.83, 0.76), metal=0, rough=0.92, edge=0.15, mottle=0.25),
    "foam": dict(base=(0.025, 0.025, 0.03), wear=(0.06, 0.06, 0.065), metal=0, rough=0.96, stipple=1.0, edge=0.1),
    "paint_grey": dict(base=(0.20, 0.21, 0.22), wear=(0.45, 0.46, 0.47), metal=0, rough=0.48, edge=0.9, scratch=0.6, patch=0.5, dirt=0.4, dirtz=0.3),
    "paint_safe": dict(base=(0.025, 0.045, 0.035), wear=(0.30, 0.30, 0.31), metal=0, rough=0.38, edge=0.9, scratch=0.5),
    "enamel": dict(base=(0.78, 0.78, 0.74), wear=(0.30, 0.30, 0.31), metal=0, rough=0.35, edge=0.8, scratch=0.4, patch=0.3),
    "duffel": dict(base=(0.07, 0.08, 0.05), wear=(0.16, 0.17, 0.12), metal=0, rough=0.9, weave=1.0, edge=0.3, dirt=0.6, dirtz=0.2),
})

PROPS = []   # (name, origin_x) filled as built
SPACING = 2.6

def P(prop, piece, what): return nm(prop + piece, "Loot", what)

# ---------------------------------------------------------------- relief boxes (Supply)
def relief_boxes(c, X):
    pr = "Relief"
    def carton(cx, cy, z0, w, d, h, yaw, tag, open_flaps=False):
        objs = []
        b = box(P(pr, "Body", "box" + tag), c, (w, d, h), (cx, cy, z0 + h / 2), mat="cardboard", bev=0.006)
        objs.append(b)
        # tape along the top seam and down the ends
        objs.append(box(P(pr, "Body", "tape" + tag), c, (0.055, d + 0.004, 0.004), (cx, cy, z0 + h + 0.001), mat="tape", bev=0.0))
        for sx in (1, -1):
            objs.append(box(P(pr, "Body", "tapeend" + tag), c, (0.055, 0.004, 0.10), (cx, cy + sx * (d / 2 + 0.001), z0 + h - 0.05), mat="tape", bev=0.0))
        # printed relief label (red band + white panel) on the front
        objs.append(box(P(pr, "Body", "band" + tag), c, (w * 0.86, 0.003, 0.05), (cx, cy - d / 2 - 0.001, z0 + h * 0.72), mat="paint_red", bev=0.0))
        objs.append(box(P(pr, "Body", "label" + tag), c, (w * 0.42, 0.003, h * 0.28), (cx, cy - d / 2 - 0.001, z0 + h * 0.38), mat="paper", bev=0.0))
        # corrugation edge lines on the sides (fold creases)
        for sx in (1, -1):
            objs.append(box(P(pr, "Body", "crease" + tag), c, (0.003, d * 0.96, 0.006), (cx + sx * (w / 2 + 0.0015), cy, z0 + h - 0.012), mat="cardboard", bev=0.0))
        if open_flaps:
            for sx in (1, -1):
                f = box(P(pr, "Body", "flap" + tag), c, (w / 2, d * 0.98, 0.006), (cx + sx * w / 4, cy, z0 + h + 0.003), mat="cardboard", bev=0.002)
                about(f, (cx + sx * w / 2, cy, z0 + h), (0, 1, 0), sx * 35)
                objs.append(f)
        for o in objs: about(o, (cx, cy, z0), (0, 0, 1), yaw)
    carton(X - 0.27, -0.24, 0.0, 0.50, 0.40, 0.36, 3, "a")
    carton(X + 0.27, -0.25, 0.0, 0.50, 0.40, 0.36, -4, "b")
    carton(X - 0.02, -0.26, 0.36, 0.44, 0.36, 0.30, 9, "c", open_flaps=True)
    # a few cans inside the open box
    for i, (dx, dy) in enumerate(((-0.08, -0.05), (0.06, -0.02), (0.0, 0.07))):
        lathe(P(pr, "Body", "can%d" % i), c, [(0.36, 0.0), (0.36, 0.035), (0.37, 0.04), (0.52, 0.04), (0.53, 0.035), (0.53, 0.0)], 20,
              x=X - 0.02 + dx, z=-0.26 + dy, axis="Z", mat="steel")
    return pr

# ---------------------------------------------------------------- first-aid wall cabinet (Medical)
def first_aid(c, X):
    pr = "FirstAid"
    W, D, H = 0.46, 0.15, 0.56
    z0 = 0.0
    shell = box(P(pr, "Body", "shell"), c, (W, D, H), (X, -D / 2, z0 + H / 2), mat="enamel", bev=0.01)
    cut(shell, box("tIn", c, (W - 0.03, D, H - 0.03), (X, -D / 2 - 0.02, z0 + H / 2), bev=0.0))
    box(P(pr, "Body", "shelf"), c, (W - 0.03, D - 0.02, 0.01), (X, -D / 2 + 0.005, z0 + H * 0.5), mat="enamel", bev=0.002)
    for i, (dx, h) in enumerate(((-0.13, 0.12), (-0.05, 0.09), (0.07, 0.14))):
        lathe(P(pr, "Body", "bottle%d" % i), c, [(z0 + H * 0.5 + 0.005, 0.0), (z0 + H * 0.5 + 0.005, 0.025), (z0 + H * 0.5 + h, 0.025), (z0 + H * 0.5 + h + 0.015, 0.012), (z0 + H * 0.5 + h + 0.03, 0.012), (z0 + H * 0.5 + h + 0.03, 0.0)],
              16, x=X + dx, z=-0.07, axis="Z", mat=("plastic_white" if i != 1 else "glass_dark"))
    box(P(pr, "Body", "gauze"), c, (0.16, 0.08, 0.06), (X + 0.08, -0.07, z0 + 0.05), mat="paper", bev=0.01)
    # the door (hinged on its left edge, +X side seen from the front is the viewer's left? front faces -Y: viewer's left = +X)
    door = box(P(pr, "Door", "door"), c, (W, 0.02, H), (X, -D - 0.01, z0 + H / 2), mat="enamel", bev=0.006)
    box(P(pr, "Door", "crossv"), c, (0.06, 0.006, 0.20), (X, -D - 0.022, z0 + H * 0.58), mat="plastic_green", bev=0.002)
    box(P(pr, "Door", "crossh"), c, (0.20, 0.006, 0.06), (X, -D - 0.022, z0 + H * 0.58), mat="plastic_green", bev=0.002)
    box(P(pr, "Door", "handle"), c, (0.02, 0.025, 0.10), (X - W / 2 + 0.04, -D - 0.032, z0 + H * 0.5), mat="steel", bev=0.005)
    box(P(pr, "Door", "sticker"), c, (0.18, 0.003, 0.05), (X, -D - 0.021, z0 + 0.10), mat="paper", bev=0.0)
    for zz in (z0 + 0.08, z0 + H - 0.08):
        cyl_between(P(pr, "Body", "hinge"), c, (X + W / 2 - 0.005, -D - 0.012, zz - 0.04), (X + W / 2 - 0.005, -D - 0.012, zz + 0.04), 0.008, 10, mat="steel")
    return pr, {"pos": (X + W / 2, -D - 0.01, z0 + H / 2), "axis": (0, 0, 1), "kind": "hinge", "angle": 105}

# ---------------------------------------------------------------- rifle hard case (Weapon)
def rifle_case(c, X):
    pr = "RifleCase"
    L, Wd, Hb, Hl = 1.06, 0.38, 0.075, 0.055
    y0 = -0.26
    def shell(name, z0, h, piece):
        o = box(P(pr, piece, name), c, (L, Wd, h), (X, y0, z0 + h / 2), mat="polymer", bev=0.025)
        o["bevsegs"] = 3
        # moulded ribs across the case
        for i in range(7):
            rx = X - L / 2 + 0.12 + i * (L - 0.24) / 6
            box(P(pr, piece, name + "rib%d" % i), c, (0.03, Wd + 0.006, h * 0.7), (rx, y0, z0 + h / 2), mat="polymer", bev=0.006)
        return o
    shell("base", 0.0, Hb, "Body")
    box(P(pr, "Body", "foam"), c, (L - 0.05, Wd - 0.05, 0.03), (X, y0, Hb - 0.005), mat="foam", bev=0.004)
    # cut-out shape in the foam (a rifle silhouette groove)
    box(P(pr, "Body", "groove"), c, (0.80, 0.08, 0.008), (X, y0 + 0.04, Hb + 0.011), mat="dark", bev=0.0)
    shell("lid", Hb, Hl, "Lid")
    for i in range(3):
        lx = X - 0.32 + i * 0.32
        box(P(pr, "Lid", "latch%d" % i), c, (0.07, 0.03, 0.06), (lx, y0 - Wd / 2 - 0.012, Hb + 0.005), mat="steel", bev=0.006)
    box(P(pr, "Body", "handle"), c, (0.18, 0.035, 0.03), (X, y0 - Wd / 2 - 0.03, Hb * 0.55), mat="rubber", bev=0.01)
    for sx in (1, -1):
        box(P(pr, "Body", "handlepost"), c, (0.02, 0.03, 0.03), (X + sx * 0.08, y0 - Wd / 2 - 0.015, Hb * 0.55), mat="polymer", bev=0.004)
    box(P(pr, "Lid", "stencil"), c, (0.22, 0.12, 0.003), (X + 0.25, y0, Hb + Hl + 0.0015), mat="paint_white", bev=0.0)
    return pr, {"pos": (X, y0 + Wd / 2, Hb), "axis": (1, 0, 0), "kind": "hinge", "angle": -100}

# ---------------------------------------------------------------- ammo can
def ammo_can(c, X):
    pr = "AmmoCan"
    L, Wd, H = 0.30, 0.16, 0.19
    y0 = -0.2
    b = box(P(pr, "Body", "can"), c, (L, Wd, H), (X, y0, H / 2), mat="jgsdf_plain", bev=0.008)
    for sx in (1, -1):
        box(P(pr, "Body", "rib"), c, (0.006, Wd + 0.004, H * 0.8), (X + sx * L * 0.3, y0, H * 0.45), mat="jgsdf_plain", bev=0.002)
    box(P(pr, "Lid", "lid"), c, (L + 0.01, Wd + 0.01, 0.03), (X, y0, H + 0.012), mat="jgsdf_plain", bev=0.006)
    box(P(pr, "Lid", "latch"), c, (0.05, 0.03, 0.06), (X - L / 2 - 0.012, y0, H - 0.01), mat="steel", bev=0.005)
    box(P(pr, "Lid", "handle"), c, (0.13, 0.015, 0.012), (X, y0, H + 0.035), mat="steel", bev=0.004)
    box(P(pr, "Body", "stencil"), c, (0.16, 0.003, 0.05), (X, y0 - Wd / 2 - 0.002, H * 0.5), mat="paint_yellow", bev=0.0)
    # a second can beside it, closed
    for o in [box(P(pr, "Body", "can2"), c, (L, Wd, H), (X + 0.02, y0 + 0.19, H / 2), mat="jgsdf_plain", bev=0.008),
              box(P(pr, "Body", "lid2"), c, (L + 0.01, Wd + 0.01, 0.03), (X + 0.02, y0 + 0.19, H + 0.012), mat="jgsdf_plain", bev=0.006)]:
        about(o, (X + 0.02, y0 + 0.19, 0), (0, 0, 1), 7)
    return pr, {"pos": (X, y0 + Wd / 2, H), "axis": (1, 0, 0), "kind": "hinge", "angle": -95}

# ---------------------------------------------------------------- locker (Armory / Evidence)
def locker(c, X):
    pr = "Locker"
    W, D, H = 0.62, 0.50, 1.82
    sh = box(P(pr, "Body", "shell"), c, (W, D, H), (X, -D / 2, H / 2 + 0.06), mat="paint_grey", bev=0.008)
    cut(sh, box("tIn", c, (W - 0.03, D, H - 0.03), (X, -D / 2 - 0.02, H / 2 + 0.06), bev=0.0))
    box(P(pr, "Body", "plinth"), c, (W - 0.02, D - 0.02, 0.06), (X, -D / 2, 0.03), mat="dark", bev=0.004)
    for k in range(3):
        box(P(pr, "Body", "shelf%d" % k), c, (W - 0.04, D - 0.04, 0.012), (X, -D / 2, 0.45 + k * 0.42), mat="paint_grey", bev=0.003)
    box(P(pr, "Body", "boxes"), c, (0.26, 0.30, 0.16), (X - 0.1, -D / 2 + 0.02, 0.54), mat="jgsdf_plain", bev=0.01)
    door = box(P(pr, "Door", "door"), c, (W, 0.022, H - 0.02), (X, -D - 0.011, H / 2 + 0.06), mat="paint_grey", bev=0.006)
    for k in range(6):   # vents
        cut(door, box("tV", c, (0.30, 0.05, 0.012), (X, -D - 0.011, H - 0.16 - k * 0.035), bev=0.0))
        cut(door, box("tV", c, (0.30, 0.05, 0.012), (X, -D - 0.011, 0.30 + k * 0.035), bev=0.0))
    box(P(pr, "Door", "handle"), c, (0.03, 0.04, 0.16), (X - W / 2 + 0.06, -D - 0.035, H * 0.55), mat="steel", bev=0.008)
    box(P(pr, "Door", "hasp"), c, (0.05, 0.02, 0.07), (X - W / 2 + 0.06, -D - 0.03, H * 0.45), mat="steel", bev=0.004)
    cyl_between(P(pr, "Door", "shackle"), c, (X - W / 2 + 0.06, -D - 0.05, H * 0.43 - 0.01), (X - W / 2 + 0.06, -D - 0.05, H * 0.43 + 0.03), 0.006, 8, mat="steel")
    box(P(pr, "Door", "padlock"), c, (0.05, 0.022, 0.045), (X - W / 2 + 0.06, -D - 0.05, H * 0.43 - 0.03), mat="brass", bev=0.006)
    box(P(pr, "Door", "plate"), c, (0.22, 0.004, 0.08), (X, -D - 0.024, H - 0.06), mat="paper", bev=0.0)
    return pr, {"pos": (X + W / 2, -D - 0.011, H / 2), "axis": (0, 0, 1), "kind": "hinge", "angle": 110}

# ---------------------------------------------------------------- combination safe (WardSecrets)
def safe(c, X):
    pr = "Safe"
    W, D, H = 0.50, 0.48, 0.62
    sh = box(P(pr, "Body", "shell"), c, (W, D, H), (X, -D / 2, H / 2 + 0.04), mat="paint_safe", bev=0.02)
    cut(sh, box("tIn", c, (W - 0.08, D, H - 0.08), (X, -D / 2 - 0.05, H / 2 + 0.04), bev=0.0))
    for sx in (1, -1):
        box(P(pr, "Body", "foot"), c, (0.06, 0.06, 0.04), (X + sx * 0.19, -0.06, 0.02), mat="dark", bev=0.006)
        box(P(pr, "Body", "foot"), c, (0.06, 0.06, 0.04), (X + sx * 0.19, -D + 0.06, 0.02), mat="dark", bev=0.006)
    box(P(pr, "Body", "cash"), c, (0.18, 0.10, 0.06), (X, -D / 2 + 0.05, 0.12), mat="paper", bev=0.008)
    door = box(P(pr, "Door", "door"), c, (W - 0.09, 0.05, H - 0.09), (X, -D + 0.02, H / 2 + 0.04), mat="paint_safe", bev=0.01)
    lathe(P(pr, "Door", "dial"), c, [(-D - 0.005, 0.0), (-D - 0.005, 0.06), (-D - 0.025, 0.058), (-D - 0.035, 0.045), (-D - 0.04, 0.0)], 40, x=X, z=H * 0.62, axis="Y", mat="brass")
    revolve(P(pr, "Door", "dialring"), c, [(-D - 0.003, 0.064), (-D - 0.003, 0.074), (-D - 0.012, 0.074), (-D - 0.012, 0.064)], 40, x=X, z=H * 0.62, axis="Y", mat="steel")
    cyl_between(P(pr, "Door", "handlebar"), c, (X, -D - 0.005, H * 0.38), (X, -D - 0.06, H * 0.38), 0.012, 10, mat="steel")
    for k in range(3):
        ang = 90 * k
        sp = cyl_between(P(pr, "Door", "spoke%d" % k), c, (X, -D - 0.06, H * 0.38), (X + 0.07, -D - 0.06, H * 0.38), 0.009, 10, mat="steel")
        about(sp, (X, -D - 0.06, H * 0.38), (0, 1, 0), ang + 30)
    for zz in (0.15, H - 0.08):
        cyl_between(P(pr, "Body", "hinge"), c, (X + W / 2 - 0.04, -D - 0.01, zz - 0.05), (X + W / 2 - 0.04, -D - 0.01, zz + 0.05), 0.018, 14, mat="steel")
    box(P(pr, "Door", "brand"), c, (0.14, 0.003, 0.03), (X, -D - 0.006, H - 0.06), mat="gold", bev=0.0)
    return pr, {"pos": (X + W / 2 - 0.045, -D + 0.02, H / 2), "axis": (0, 0, 1), "kind": "hinge", "angle": 100}

# ---------------------------------------------------------------- clipboard note (files)
def clipboard(c, X):
    pr = "Clipboard"
    y0 = -0.2
    box(P(pr, "Body", "board"), c, (0.23, 0.32, 0.006), (X, y0, 0.003), mat="wood_pale", bev=0.002)
    box(P(pr, "Body", "paper"), c, (0.21, 0.29, 0.002), (X, y0 - 0.008, 0.007), mat="paper", bev=0.0)
    box(P(pr, "Body", "paper2"), c, (0.21, 0.29, 0.002), (X + 0.006, y0 - 0.012, 0.0085), mat="paper", bev=0.0)
    box(P(pr, "Body", "clip"), c, (0.10, 0.04, 0.012), (X, y0 + 0.14, 0.014), mat="steel", bev=0.004)
    cyl_between(P(pr, "Body", "clipbar"), c, (X - 0.04, y0 + 0.13, 0.021), (X + 0.04, y0 + 0.13, 0.021), 0.004, 8, mat="steel")
    for k in range(9):
        box(P(pr, "Body", "line%d" % k), c, (0.16 - (k % 3) * 0.03, 0.004, 0.0006), (X - 0.01, y0 + 0.09 - k * 0.025, 0.0102), mat="dark", bev=0.0)
    return pr

# ---------------------------------------------------------------- duffel bag (death bag)
def duffel(c, X):
    pr = "Duffel"
    rings = []
    for k in range(16):
        t = k / 15
        yy = -0.40 + 0.80 * t
        squash = math.sin(math.pi * t) ** 0.35
        r = 0.19 * (0.55 + 0.45 * squash)
        ring = [(X + r * 1.12 * math.cos(a), yy * 0.95, 0.13 + r * 0.62 * math.sin(a)) for a in
                [2 * math.pi * i / 28 for i in range(28)]]
        rings.append([(p[0], p[1] - 0.35, max(p[2], 0.0)) for p in ring])
    loft_rings(P(pr, "Body", "bag"), c, rings, mat="duffel", bev=0.0)
    for yy in (-0.62, -0.08):
        box(P(pr, "Body", "strap"), c, (0.34, 0.04, 0.005), (X, yy, 0.255), mat="fabric_black", bev=0.002)
    box(P(pr, "Body", "zip"), c, (0.012, 0.66, 0.008), (X, -0.35, 0.255), mat="steel", bev=0.002)
    box(P(pr, "Body", "handle"), c, (0.05, 0.30, 0.012), (X + 0.05, -0.35, 0.262), mat="fabric_black", bev=0.004)
    box(P(pr, "Body", "patch"), c, (0.003, 0.10, 0.05), (X + 0.212, -0.35, 0.13), mat="paint_red", bev=0.0)
    return pr

BUILD = [("Relief", relief_boxes), ("FirstAid", first_aid), ("RifleCase", rifle_case), ("AmmoCan", ammo_can),
         ("Locker", locker), ("Safe", safe), ("Clipboard", clipboard), ("Duffel", duffel)]

def run_loot(bake, size, S=S_DEFAULT, do_prev=True):
    c = coll("TLN_Loot"); clear_coll(c)
    pivots = {"Body": {"pos": (0, 0, 0)}}
    anchors = {}
    for i, (name, fn) in enumerate(BUILD):
        X = i * SPACING
        r = fn(c, X)
        if isinstance(r, tuple):
            pr, pv = r
            piece = "Door" if pr in ("FirstAid", "Locker", "Safe") else "Lid"
            pivots[pr + piece] = pv
        anchors[name + "Origin"] = {"pos": (X, 0, 0), "look": (0, -1, 0), "kind": "origin"}
    for o in [o for o in c.objects if o.name.startswith("t") and "__" not in o.name]:
        bpy.data.objects.remove(o, do_unlink=True)
    info, final = finish_vehicle(c, "TLN_Loot", S, pivots, size=size, bake=bake, anchors=anchors, static_parts=())
    prev = []
    if do_prev:
        V = [("all", (0.25, -1.0, 0.55), 0.55, (0, 0, 0), 35)]
        for i, (name, _) in enumerate(BUILD):
            V.append((name, (0.5, -1.0, 0.6), 0.09 if name not in ("Locker",) else 0.16, (i * SPACING * S - (len(BUILD) - 1) * SPACING * S / 2, 0, (0.9 if name == "Locker" else 0.2) * S - 2.0), 35))
        prev = previews(c, "TLN_Loot", V, engine="CYCLES" if (bake or IS_WIN) else "BLENDER_WORKBENCH", res=(960, 640), samples=24)
    return info, prev

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    bake = "--nobake" not in argv
    prev = "--noprev" not in argv
    size = int(argv[argv.index("--size") + 1]) if "--size" in argv else 2048
    logp = os.path.join(VDIR, "log_loot.json")
    t0 = time.time()
    try:
        for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
        info, pv = run_loot(bake, size, do_prev=prev)
        res = {"ok": True, "info": info, "previews": pv, "elapsed": round(time.time() - t0, 1)}
        try: bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "loot.blend"))
        except Exception as e: res["save_error"] = str(e)
    except Exception as e:
        res = {"ok": False, "error": str(e), "trace": traceback.format_exc(), "elapsed": round(time.time() - t0, 1)}
    open(logp, "w").write(json.dumps(res, indent=1, default=str))
    print("LOOT_RESULT", json.dumps({k: v for k, v in res.items() if k != "info"}, default=str))
