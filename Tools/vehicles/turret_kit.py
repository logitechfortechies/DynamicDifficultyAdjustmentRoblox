# turret_kit.py - HMV roof turret for The Last Noobian (Dec 11 2026)
#   blender -b --factory-startup --python turret_kit.py -- m2 [--nobake] [--size 2048] [--noprev]
# Reuses veh_kit.py (hq_tools materials, Cycles bake, FBX export, manifest) without touching it.
# m2 : a JGSDF 12.7 mm heavy machine gun (M2-style, a little under life size so it suits R6 gunners)
#      on a traversing ring carriage with a gun shield, modelled in the HMV's own frame (metres,
#      nose -Y, up +Z, the vehicle's right at -X), so the exported model bolts onto TLN_HMV with an
#      identity offset. Ring centre (0, 0.50), ring top z 1.96 (veh_kit build_hmv).
#      Parts: TurretYaw (carriage, post, yoke, shield; turns about Z through the ring centre)
#             TurretGun (receiver, barrel, grips, ammo can, belt; pitches about the trunnion, X axis)
#      Anchors: Muzzle, GripL, GripR (hands, for IK), Eye (gunner camera).
import os, sys, json, time, traceback, math
SRC = r"C:\Users\ACER\Documents\TheLastNoobian\Tools\vehicles\veh_kit.py"
_g = {"__name__": "veh_kit_lib", "__file__": SRC}
exec(compile(open(SRC, encoding="utf-8").read(), SRC, "exec"), _g)
globals().update({k: v for k, v in _g.items() if not k.startswith("__")})
from mathutils import Vector

RCX, RCY, RTOP = 0.0, 0.50, 1.96      # turret ring centre / top (HMV frame)
GZ = 2.27                             # bore line height
TRUN = (0.0, -0.16, 2.22)             # trunnion (pitch pivot)
SHY = -0.36                           # gun shield plane
MUZ_Y = -1.34

def build_yaw(c):
    P = "TurretYaw"
    # traversing carriage on the hull ring + roller race and bolts
    revolve(nm(P, "Turret", "carriage"), c, [(RTOP - 0.005, 0.50), (RTOP - 0.005, 0.605), (RTOP + 0.045, 0.605), (RTOP + 0.06, 0.585), (RTOP + 0.06, 0.50)],
            72, x=RCX, z=RCY, axis="Z", mat="jgsdf_plain")
    revolve(nm(P, "Turret", "race"), c, [(RTOP + 0.06, 0.53), (RTOP + 0.06, 0.57), (RTOP + 0.075, 0.57), (RTOP + 0.075, 0.53)], 72, x=RCX, z=RCY, axis="Z", mat="parker")
    for k in range(16):
        b = cyl_between(nm(P, "Turret", "bolt"), c, (RCX + 0.55, RCY, RTOP + 0.075), (RCX + 0.55, RCY, RTOP + 0.09), 0.011, 6, mat="steel")
        about(b, (RCX, RCY, 0), (0, 0, 1), 22.5 * k + 11.25)
    # traverse handles either side of the gunner
    for sx in (1, -1):
        cyl_between(nm(P, "Turret", "handlepost"), c, (sx * 0.56, RCY + 0.10, RTOP + 0.06), (sx * 0.56, RCY + 0.10, RTOP + 0.16), 0.014, 10, mat="parker")
        cyl_between(nm(P, "Turret", "handlepost"), c, (sx * 0.56, RCY - 0.10, RTOP + 0.06), (sx * 0.56, RCY - 0.10, RTOP + 0.16), 0.014, 10, mat="parker")
        cyl_between(nm(P, "Turret", "handle"), c, (sx * 0.56, RCY + 0.11, RTOP + 0.16), (sx * 0.56, RCY - 0.11, RTOP + 0.16), 0.016, 12, mat="rubber")
    # pintle post, mount plate and yoke at the front of the ring
    box(nm(P, "Turret", "mountplate"), c, (0.26, 0.24, 0.025), (0, -0.04, RTOP + 0.07), mat="jgsdf_plain", bev=0.006)
    cyl_between(nm(P, "Turret", "post"), c, (0, -0.10, RTOP + 0.08), (0, -0.12, 2.12), 0.042, 18, mat="parker")
    cyl_between(nm(P, "Turret", "postcollar"), c, (0, -0.12, 2.10), (0, -0.12, 2.135), 0.056, 18, mat="steel")
    box(nm(P, "Turret", "cradle"), c, (0.22, 0.20, 0.022), (0, -0.14, 2.14), mat="parker", bev=0.005)
    for sx in (1, -1):
        prism(nm(P, "Turret", "yoke"), c, rpoly([(-0.24, 2.13, 0.0), (-0.06, 2.13, 0.0), (-0.10, 2.25, 0.03), (-0.20, 2.25, 0.03)]), 0.014, x=sx * 0.094, mat="parker", bev=0.003)
        cyl_between(nm(P, "Turret", "trunnioncap"), c, (sx * 0.10, TRUN[1], TRUN[2]), (sx * 0.112, TRUN[1], TRUN[2]), 0.024, 14, mat="steel")
    # elevation lock / T&E stub under the receiver
    cyl_between(nm(P, "Turret", "tande"), c, (0, -0.02, 2.135), (0, 0.06, 2.17), 0.014, 10, mat="steel")
    # gun shield: front plate with barrel slot and vision block, angled wings, trim, bolts
    front = prism_y(nm(P, "Turret", "shield"), c, rpoly([(-0.50, 2.00, 0.02), (0.50, 2.00, 0.02), (0.50, 2.50, 0.0), (0.33, 2.66, 0.03), (-0.33, 2.66, 0.03), (-0.50, 2.50, 0.0)]),
                    SHY - 0.012, SHY + 0.012, mat="jgsdf", bev=0.004)
    cut(front, box("tSlot", c, (0.14, 0.10, 0.30), (0, SHY, GZ + 0.02), bev=0.0))
    cut(front, box("tVis", c, (0.34, 0.10, 0.055), (0, SHY, 2.53), bev=0.0))
    box(nm(P, "Glass", "visionblock"), c, (0.34, 0.03, 0.055), (0, SHY + 0.01, 2.53), mat="glass", bev=0.0)
    box(nm(P, "Turret", "visframe"), c, (0.38, 0.03, 0.012), (0, SHY - 0.012, 2.563), mat="jgsdf_plain", bev=0.003)
    box(nm(P, "Turret", "visframe"), c, (0.38, 0.03, 0.012), (0, SHY - 0.012, 2.497), mat="jgsdf_plain", bev=0.003)
    for sx in (1, -1):
        a = math.radians(50)
        p0 = Vector((sx * 0.50, SHY, 2.26))
        p1 = Vector((sx * (0.50 + 0.36 * math.cos(a)), SHY + 0.36 * math.sin(a), 2.26))
        box_between(nm(P, "Turret", "wing"), c, p0, p1, 0.024, 0.50, mat="jgsdf", bev=0.004)
        box_between(nm(P, "Turret", "wingtrim"), c, p0 + Vector((0, 0, 0.255)), p1 + Vector((0, 0, 0.255)), 0.034, 0.022, mat="jgsdf_plain", bev=0.004)
        for zz in (2.06, 2.46):
            cyl_between(nm(P, "Turret", "hinge"), c, (sx * 0.50, SHY, zz - 0.04), (sx * 0.50, SHY, zz + 0.04), 0.016, 10, mat="steel")
        # struts from the carriage up to the shield
        box_between(nm(P, "Turret", "strut"), c, (sx * 0.30, -0.04, RTOP + 0.06), (sx * 0.34, SHY + 0.02, 2.04), 0.035, 0.03, mat="jgsdf_plain", bev=0.006)
        for (bx, bz) in ((0.42, 2.08), (0.42, 2.42), (0.20, 2.62)):
            cyl_between(nm(P, "Turret", "shbolt"), c, (sx * bx, SHY - 0.012, bz), (sx * bx, SHY - 0.024, bz), 0.012, 6, mat="steel")
    box_between(nm(P, "Turret", "toptrim"), c, (-0.33, SHY, 2.665), (0.33, SHY, 2.665), 0.034, 0.022, mat="jgsdf_plain", bev=0.004)
    box(nm(P, "Turret", "basetrim"), c, (1.02, 0.034, 0.03), (0, SHY, 2.005), mat="jgsdf_plain", bev=0.004)

def build_gun(c):
    P = "TurretGun"
    # receiver: side silhouette, top cover, side plates and rivets
    prism(nm(P, "Turret", "receiver"), c, rpoly([(-0.30, GZ - 0.10, 0.012), (0.17, GZ - 0.10, 0.012), (0.17, GZ + 0.07, 0.012), (0.11, GZ + 0.09, 0.0), (-0.21, GZ + 0.09, 0.0), (-0.30, GZ + 0.06, 0.02)]),
          0.150, mat="parker", bev=0.004)
    prism(nm(P, "Turret", "topcover"), c, rpoly([(-0.17, GZ + 0.09, 0.0), (0.10, GZ + 0.09, 0.0), (0.10, GZ + 0.112, 0.008), (-0.13, GZ + 0.122, 0.01)]), 0.128, mat="parker", bev=0.003)
    cyl_between(nm(P, "Turret", "coverhinge"), c, (-0.066, -0.17, GZ + 0.098), (0.066, -0.17, GZ + 0.098), 0.012, 10, mat="steel")
    box(nm(P, "Turret", "latch"), c, (0.05, 0.03, 0.02), (0, 0.105, GZ + 0.11), mat="steel", bev=0.004)
    for sx in (1, -1):
        box(nm(P, "Turret", "sideplate"), c, (0.006, 0.40, 0.15), (sx * 0.077, -0.07, GZ - 0.012), mat="parker", bev=0.002)
        for (yy, zz) in ((-0.24, GZ - 0.07), (-0.24, GZ + 0.05), (-0.08, GZ - 0.07), (-0.08, GZ + 0.05), (0.08, GZ - 0.07), (0.08, GZ + 0.05)):
            cyl_between(nm(P, "Turret", "rivet"), c, (sx * 0.080, yy, zz), (sx * 0.086, yy, zz), 0.0075, 8, mat="steel")
        box(nm(P, "Turret", "lug"), c, (0.03, 0.06, 0.06), (sx * 0.072, TRUN[1], TRUN[2] - 0.01), mat="parker", bev=0.004)
    # feed tray opening (left, +X) and cartridge ejection port (bottom)
    box(nm(P, "Turret", "feedslot"), c, (0.012, 0.12, 0.05), (0.082, -0.11, GZ + 0.035), mat="dark", bev=0.0)
    box(nm(P, "Turret", "ejectport"), c, (0.09, 0.10, 0.008), (0, -0.11, GZ - 0.103), mat="dark", bev=0.0)
    # charging handle (right, -X)
    box_between(nm(P, "Turret", "chargerod"), c, (-0.078, 0.02, GZ - 0.02), (-0.135, 0.02, GZ - 0.02), 0.022, 0.03, mat="parker", bev=0.004)
    cyl_between(nm(P, "Turret", "chargeknob"), c, (-0.135, -0.01, GZ - 0.02), (-0.135, 0.05, GZ - 0.02), 0.019, 12, mat="polymer")
    # rear sight (leaf with aperture) and front sight on the barrel support
    box(nm(P, "Turret", "rsightbase"), c, (0.05, 0.04, 0.018), (0, 0.07, GZ + 0.13), mat="parker", bev=0.003)
    leaf = box(nm(P, "Turret", "rsight"), c, (0.04, 0.008, 0.055), (0, 0.07, GZ + 0.165), mat="parker", bev=0.002)
    cut(leaf, cyl_between("tAp", c, (0, 0.05, GZ + 0.172), (0, 0.09, GZ + 0.172), 0.006, 10))
    # backplate, spade grips, butterfly trigger
    box(nm(P, "Turret", "backplate"), c, (0.16, 0.032, 0.19), (0, 0.186, GZ - 0.005), mat="parker", bev=0.006)
    box(nm(P, "Turret", "bufferhousing"), c, (0.06, 0.03, 0.06), (0, 0.205, GZ + 0.03), mat="parker", bev=0.006)
    for sx in (1, -1):
        cyl_between(nm(P, "Turret", "gripstem"), c, (sx * 0.05, 0.20, GZ - 0.01), (sx * 0.062, 0.235, GZ - 0.02), 0.013, 10, mat="steel")
        cyl_between(nm(P, "Turret", "grip"), c, (sx * 0.062, 0.235, GZ - 0.02), (sx * 0.082, 0.305, GZ - 0.045), 0.021, 14, mat="rubber")
        cyl_between(nm(P, "Turret", "gripcap"), c, (sx * 0.082, 0.305, GZ - 0.045), (sx * 0.085, 0.315, GZ - 0.048), 0.023, 14, mat="steel")
    box(nm(P, "Turret", "trigger"), c, (0.07, 0.012, 0.034), (0, 0.222, GZ - 0.012), mat="steel", bev=0.003)
    # barrel support sleeve (vented), barrel, carry handle, flash hider
    lathe(nm(P, "Turret", "support"), c, [(-0.30, 0.0), (-0.30, 0.050), (-0.43, 0.050), (-0.44, 0.040), (-0.44, 0.0)], 28, x=0, z=GZ, axis="Y", mat="parker")
    for st in (-0.335, -0.395):
        for k in range(8):
            a = 2 * math.pi * k / 8 + 0.39
            box(nm(P, "Turret", "vent"), c, (0.012, 0.035, 0.012), (0.049 * math.cos(a), st, GZ + 0.049 * math.sin(a)), mat="dark", bev=0.0, rot=(0, -a, 0))
    lathe(nm(P, "Turret", "barrel"), c, [(-0.44, 0.0), (-0.44, 0.0275), (-0.80, 0.026), (-1.26, 0.024), (-1.26, 0.0)], 24, x=0, z=GZ, axis="Y", mat="parker")
    for st in (-0.52, -0.66):
        lathe(nm(P, "Turret", "clamp"), c, [(st - 0.012, 0.0), (st - 0.012, 0.033), (st + 0.012, 0.033), (st + 0.012, 0.0)], 20, x=0, z=GZ, axis="Y", mat="steel")
        cyl_between(nm(P, "Turret", "handlepost"), c, (0, st, GZ + 0.03), (0, st, GZ + 0.10), 0.010, 10, mat="steel")
    cyl_between(nm(P, "Turret", "carryhandle"), c, (0, -0.51, GZ + 0.105), (0, -0.67, GZ + 0.105), 0.016, 12, mat="polymer")
    lathe(nm(P, "Turret", "flash"), c, [(-1.26, 0.0), (-1.26, 0.029), (-1.30, 0.034), (MUZ_Y, 0.037), (MUZ_Y, 0.0)], 24, x=0, z=GZ, axis="Y", mat="parker")
    lathe(nm(P, "Turret", "bore"), c, [(MUZ_Y - 0.001, 0.0), (MUZ_Y - 0.001, 0.016), (MUZ_Y - 0.002, 0.016), (MUZ_Y - 0.002, 0.0)], 16, x=0, z=GZ, axis="Y", mat="dark")
    box(nm(P, "Turret", "fsight"), c, (0.012, 0.02, 0.05), (0, -0.40, GZ + 0.07), mat="parker", bev=0.002)
    # ammo can on the left cradle arm, belt of 12.7 mm rounds into the feed tray
    box(nm(P, "Turret", "canarm"), c, (0.06, 0.12, 0.02), (0.11, -0.09, GZ - 0.095), mat="parker", bev=0.004)
    box(nm(P, "Turret", "ammocan"), c, (0.10, 0.28, 0.17), (0.175, -0.09, GZ - 0.04), mat="jgsdf_plain", bev=0.008)
    box(nm(P, "Turret", "canlid"), c, (0.106, 0.286, 0.022), (0.175, -0.09, GZ + 0.051), mat="jgsdf_plain", bev=0.006)
    cyl_between(nm(P, "Turret", "canhandle"), c, (0.175, -0.15, GZ + 0.07), (0.175, -0.03, GZ + 0.07), 0.008, 8, mat="steel")
    box(nm(P, "Turret", "canlatch"), c, (0.02, 0.04, 0.05), (0.229, -0.09, GZ + 0.03), mat="steel", bev=0.004)
    for k in range(9):
        u = k / 8.0
        x = 0.165 + (0.084 - 0.165) * u
        z = GZ + 0.072 + math.sin(u * math.pi) * 0.03 + (0.035 - 0.072) * u
        y = -0.11
        cyl_between(nm(P, "Turret", "case%d" % k), c, (x, y + 0.045, z), (x, y - 0.025, z), 0.0105, 10, mat="brass")
        lathe(nm(P, "Turret", "tip%d" % k), c, [(y - 0.025, 0.0098), (y - 0.050, 0.0075), (y - 0.062, 0.0)], 10, x=x, z=z, axis="Y", mat="parker")
        box(nm(P, "Turret", "link%d" % k), c, (0.016, 0.05, 0.008), (x, y + 0.01, z + 0.012), mat="dark", bev=0.001)

def run_m2(bake, size, S=S_DEFAULT, do_prev=True):
    c = coll("TLN_Turret"); clear_coll(c)
    build_yaw(c)
    build_gun(c)
    for o in [o for o in c.objects if o.name.startswith("t") and "__" not in o.name]:
        bpy.data.objects.remove(o, do_unlink=True)
    pivots = {
        "TurretYaw": {"pos": (RCX, RCY, RTOP), "axis": (0, 0, 1), "kind": "yaw"},
        "TurretGun": {"pos": TRUN, "axis": (1, 0, 0), "kind": "pitch"},
    }
    anchors = {
        "Muzzle": {"pos": (0, MUZ_Y, GZ), "look": (0, -1, 0), "kind": "muzzle"},
        "GripL": {"pos": (0.075, 0.27, GZ - 0.03), "look": (0, -1, 0), "kind": "grip"},
        "GripR": {"pos": (-0.075, 0.27, GZ - 0.03), "look": (0, -1, 0), "kind": "grip"},
        "Eye": {"pos": (0, 0.62, 2.62), "look": (0, -1, 0), "kind": "cam"},
    }
    info, final = finish_vehicle(c, "TLN_Turret", S, pivots, size=size, bake=bake, anchors=anchors,
                                 static_parts=("TurretYaw", "TurretGun"))
    prev = []
    if do_prev:
        T = (0, -RCY * S, -2.25 * S)
        V = [("front", (0.9, -1.0, 0.35), 1.25, T, 35), ("rear", (-0.8, 1.0, 0.55), 1.25, T, 35),
             ("side", (1.0, 0.05, 0.1), 1.2, T, 35), ("gunner", (-0.15, 1.0, 0.45), 0.7, T, 40)]
        prev = previews(c, "TLN_Turret", V, engine="CYCLES" if bake else ("CYCLES" if IS_WIN else "BLENDER_WORKBENCH"))
    return info, prev

BUILD = {"m2": run_m2}


# ================================================================ KESTREL-G: the flyable gunship hull (Dec 11 2026)
#   blender -b --factory-startup --python turret_kit.py -- kestrelg [--nobake] [--size 2048]
# The Kestrel (veh_kit.run_heli) without its static M240 door guns, plus two M134-style miniguns on
# swinging pintle arms in the gunner windows. Each gun is a part (DoorGunL / DoorGunR, kind "mount",
# pivot at the end of the pintle arm) modelled pointing FORWARD (-Y): the game swings it outboard
# (MountedGunData M134 yawCentre). Its six-barrel pack is its own part (SpinL / SpinR, kind "spin",
# axis along the bore) so it can spin while firing. Gun parts bake into their own "Gun" atlas.
DG_ARM_Y, DG_ARM_Z = -4.42, 1.66
DG_PIV_X = 1.00
DG_BORE_Z = 0.12            # bore above the pivot
DG_MUZ_Y = -0.88            # muzzle ahead of the pivot

def _is_old_doorgun(o):
    nmx = o.name.split(".")[0]
    if not nmx.startswith("Body__Cabin__"): return False
    what = nmx.split("__")[2]
    if what not in ("pintle", "gunarm", "receiver", "topcover", "barrel", "gasblock", "flash", "spade", "ammocan", "chute"):
        return False
    loc = o.location   # (matrix_world is stale until the depsgraph updates, mid-build)
    return abs(loc.x) > 0.6 and -4.75 < loc.y < -4.15

def build_minigun(c, side):
    s = side
    G = "DoorGunL" if s > 0 else "DoorGunR"
    SP = "SpinL" if s > 0 else "SpinR"
    px, py, pz = s * DG_PIV_X, DG_ARM_Y, DG_ARM_Z
    # static pintle post and swing arm out to the window (Body)
    cyl_between(nm("Body", "Cabin", "dgpintle"), c, (s * 0.78, py, 0.78), (s * 0.80, py, 1.60), 0.036, 14, mat="jgsdf_plain")
    box_between(nm("Body", "Cabin", "dgarm"), c, (s * 0.80, py, 1.60), (px, py, pz - 0.05), 0.07, 0.05, mat="jgsdf_plain", bev=0.01)
    cyl_between(nm("Body", "Cabin", "dgsocket"), c, (px, py, pz - 0.09), (px, py, pz - 0.02), 0.04, 16, mat="parker")
    box(nm("Body", "Cabin", "dgammo"), c, (0.26, 0.40, 0.28), (s * 0.56, py + 0.30, 0.86), mat="jgsdf_plain", bev=0.012)
    box(nm("Body", "Cabin", "dgammolid"), c, (0.27, 0.41, 0.03), (s * 0.56, py + 0.30, 1.01), mat="jgsdf_plain", bev=0.008)
    # gun (part G): yoke, receiver + motor, grips, feed chute
    bz = pz + DG_BORE_Z
    box(nm(G, "Gun", "yoke"), c, (0.07, 0.09, 0.06), (px, py, pz + 0.01), mat="parker", bev=0.008)
    for sx in (1, -1):
        box(nm(G, "Gun", "cradle"), c, (0.012, 0.12, 0.13), (px + sx * 0.078, py - 0.02, pz + 0.07), mat="parker", bev=0.003)
    prism(nm(G, "Gun", "receiver"), c, rpoly([(py - 0.24, bz - 0.07, 0.01), (py + 0.06, bz - 0.07, 0.012), (py + 0.06, bz + 0.065, 0.015), (py - 0.20, bz + 0.065, 0.01), (py - 0.24, bz + 0.03, 0.01)]), 0.13, x=px, mat="parker", bev=0.004)
    cyl_between(nm(G, "Gun", "motor"), c, (px - s * 0.085, py - 0.12, bz - 0.01), (px - s * 0.085, py + 0.03, bz - 0.01), 0.034, 16, mat="anodized")
    cyl_between(nm(G, "Gun", "motorcap"), c, (px - s * 0.085, py + 0.03, bz - 0.01), (px - s * 0.085, py + 0.05, bz - 0.01), 0.028, 16, mat="steel")
    box(nm(G, "Gun", "delinker"), c, (0.05, 0.10, 0.06), (px + s * 0.09, py - 0.10, bz + 0.01), mat="parker", bev=0.005)
    for sx in (1, -1):
        cyl_between(nm(G, "Gun", "grip"), c, (px + sx * 0.065, py + 0.10, bz - 0.06), (px + sx * 0.07, py + 0.14, bz + 0.07), 0.018, 12, mat="rubber")
        box_between(nm(G, "Gun", "gripbar"), c, (px + sx * 0.06, py + 0.05, bz - 0.04), (px + sx * 0.065, py + 0.10, bz - 0.06), 0.02, 0.02, mat="steel", bev=0.003)
    box(nm(G, "Gun", "trigger"), c, (0.10, 0.015, 0.025), (px, py + 0.12, bz + 0.03), mat="steel", bev=0.003)
    # flexible feed chute from the delinker down to the ammo can
    pts = [(px + s * 0.10, py - 0.10, bz + 0.03), (px + s * 0.16, py - 0.02, bz - 0.12), (s * 0.70, py + 0.18, 1.18), (s * 0.58, py + 0.28, 1.03)]
    for i in range(len(pts) - 1):
        box_between(nm(G, "Gun", "chute%d" % i), c, pts[i], pts[i + 1], 0.075, 0.03, mat="polymer", bev=0.006)
    # six-barrel pack (part SP): barrels, clamps, front housing; spins about the bore axis
    lathe(nm(SP, "Gun", "rotorhub"), c, [(py - 0.24, 0.0), (py - 0.24, 0.058), (py - 0.29, 0.058), (py - 0.29, 0.0)], 24, x=px, z=bz, axis="Y", mat="parker")
    for k in range(6):
        a = 2 * math.pi * k / 6
        bx, bzz = px + 0.036 * math.cos(a), bz + 0.036 * math.sin(a)
        cyl_between(nm(SP, "Gun", "barrel%d" % k), c, (bx, py - 0.29, bzz), (bx, py + DG_MUZ_Y, bzz), 0.0115, 10, mat="parker")
    for st, r in ((py - 0.56, 0.052), (py + DG_MUZ_Y + 0.03, 0.050)):
        revolve(nm(SP, "Gun", "clamp"), c, [(st - 0.012, 0.030), (st - 0.012, r), (st + 0.012, r), (st + 0.012, 0.030)], 24, x=px, z=bz, axis="Y", mat="steel")
    anchors = {
        G + "_Muzzle": {"pos": (px, py + DG_MUZ_Y, bz), "look": (0, -1, 0), "kind": "muzzle"},
        G + "_GripL": {"pos": (px + 0.068, py + 0.12, bz + 0.0), "look": (0, -1, 0), "kind": "grip"},
        G + "_GripR": {"pos": (px - 0.068, py + 0.12, bz + 0.0), "look": (0, -1, 0), "kind": "grip"},
    }
    pivots = {
        G: {"pos": (px, py, pz), "axis": (0, 0, 1), "kind": "mount"},
        SP: {"pos": (px, py, bz), "axis": (0, -1, 0), "kind": "spin"},
    }
    return pivots, anchors

def run_kestrelg(bake, size, S=S_DEFAULT, do_prev=True):
    c = coll("TLN_KestrelG"); clear_coll(c)
    MX, MY = build_heli(c)
    build_heli_details(c)
    build_heli_interior(c)           # (the old M240 door guns are built in here)
    removed = 0
    for o in list(c.objects):
        if _is_old_doorgun(o):
            bpy.data.objects.remove(o, do_unlink=True); removed += 1
    build_main_rotor(c, MX, MY)
    tpos, taxis = build_tail_rotor(c)
    pivots = {
        "Body": {"pos": (0, 0, 0)},
        "RotorMain": {"pos": (MX, MY, 3.62), "axis": (0, 0, 1), "kind": "spin", "radius": 8.18},
        "RotorTail": {"pos": tuple(tpos), "axis": tuple(taxis), "kind": "spin", "radius": 1.68},
        "DoorL": {"pos": (1.21, -3.18, 1.50), "kind": "slide", "travel": (0, 1.95, 0)},
        "DoorR": {"pos": (-1.21, -3.18, 1.50), "kind": "slide", "travel": (0, 1.95, 0)},
    }
    anchors = {}
    for side in (1, -1):
        pv, an = build_minigun(c, side)
        pivots.update(pv); anchors.update(an)
    for o in [o for o in c.objects if o.name.startswith("t") and "__" not in o.name]:
        bpy.data.objects.remove(o, do_unlink=True)
    for i, x in enumerate((-0.84, -0.29, 0.29, 0.84)):
        anchors["Seat%d" % (i + 1)] = {"pos": (x, 0.55, 1.20), "look": (0, -1, 0)}
    anchors["Gunner1"] = {"pos": (0.55, -4.35, 1.20), "look": (1, 0, 0)}
    anchors["Gunner2"] = {"pos": (-0.55, -4.35, 1.20), "look": (-1, 0, 0)}
    anchors["Pilot"] = {"pos": (-0.50, -5.35, 1.20), "look": (0, -1, 0), "kind": "crew"}
    anchors["CoPilot"] = {"pos": (0.50, -5.35, 1.20), "look": (0, -1, 0), "kind": "crew"}
    info, final = finish_vehicle(c, "TLN_KestrelG", S, pivots, size=size, bake=bake, anchors=anchors,
                                 static_parts=("Body", "DoorL", "DoorR", "DoorGunL", "DoorGunR", "SpinL", "SpinR"))
    info["removed_m240_pieces"] = removed
    prev = []
    if do_prev:
        V = [("doorgun", (1.0, -0.35, 0.35), 0.32, (0, 4.4 * S, -1.6 * S), 35)]
        prev = previews(c, "TLN_KestrelG", V, engine="CYCLES" if bake else ("CYCLES" if IS_WIN else "BLENDER_WORKBENCH"))
    return info, prev

BUILD["kestrelg"] = run_kestrelg

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    what = argv[0] if argv else "m2"
    bake = "--nobake" not in argv
    prev = "--noprev" not in argv
    size = int(argv[argv.index("--size") + 1]) if "--size" in argv else 2048
    logp = os.path.join(VDIR, "log_turret_%s.json" % what)
    t0 = time.time()
    try:
        for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
        info, pv = BUILD[what](bake, size, do_prev=prev)
        res = {"ok": True, "what": what, "info": info, "previews": pv, "elapsed": round(time.time() - t0, 1)}
        try:
            bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "turret_%s.blend" % what))
        except Exception as e:
            res["save_error"] = str(e)
    except Exception as e:
        res = {"ok": False, "what": what, "error": str(e), "trace": traceback.format_exc(), "elapsed": round(time.time() - t0, 1)}
    open(logp, "w").write(json.dumps(res, indent=1, default=str))
    print("VEH_RESULT", json.dumps({k: v for k, v in res.items() if k != "info"}, default=str))
