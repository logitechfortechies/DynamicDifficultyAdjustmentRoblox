# gunship_kit.py - Raijin 1-1 weapons package + hand grenade for The Last Noobian (Nov 23 2026)
#   blender -b --factory-startup --python gunship_kit.py -- esss [--nobake] [--size 1024] [--noprev]
#   blender -b --factory-startup --python gunship_kit.py -- grenade
# Reuses veh_kit.py (hq_tools materials, Cycles bake, FBX export, manifest) without touching it.
# esss    : ESSS stub wings + two M299-style launchers per side + eight Hellfire-style missiles, modelled
#           in the KESTREL's own frame (metres, nose -Y, up +Z), so the exported model bolts onto
#           TLN_Kestrel with an identity offset. Parts: Body (wings, pylons, launchers) and Missile1..8
#           (separate, so each one can disappear as it fires). Missile order matches GunshipPath.RAILS:
#           1..4 = Roblox -X side (Blender +X), inboard upper, inboard lower, outboard upper, outboard lower.
# grenade : a JGSDF fragmentation hand grenade (body, fuze, spoon, pin), Body only.
import os, sys, json, time, traceback, math
SRC = r"C:\Users\ACER\Documents\TheLastNoobian\Tools\vehicles\veh_kit.py"
_g = {"__name__": "veh_kit_lib", "__file__": SRC}
exec(compile(open(SRC, encoding="utf-8").read(), SRC, "exec"), _g)
globals().update({k: v for k, v in _g.items() if not k.startswith("__")})
from mathutils import Vector

def orient(o, centre, d=(0, -1, 0)):
    o.rotation_mode = 'QUATERNION'
    o.rotation_quaternion = Vector(d).normalized().to_track_quat('Z', 'X')
    o.location = Vector(centre)
    return o

# ---------------------------------------------------------------- missile (Hellfire-style)
ML, MR = 1.63, 0.089
def missile(c, part, x, y, z):
    s0 = lambda s: (x, y - s, z)          # s = distance toward the nose (Blender -Y)
    prof = [(-ML / 2, 0.0), (-ML / 2, MR * 0.9), (-ML / 2 + 0.03, MR), (ML / 2 - 0.20, MR), (ML / 2 - 0.12, MR * 0.92),
            (ML / 2 - 0.07, MR * 0.75), (ML / 2 - 0.07, 0.0)]
    orient(lathe(nm(part, "Arms", "body"), c, prof, 28, axis="Z", mat="jgsdf_plain", bev=0.0), s0(0))
    orient(lathe(nm(part, "Glass", "seeker"), c, [(0.0, 0.0), (0.0, MR * 0.74), (0.03, MR * 0.62), (0.055, MR * 0.38), (0.07, 0.0)],
                 24, axis="Z", mat="glass", bev=0.0), s0(ML / 2 - 0.07))
    for (a, b, kind) in ((0.42, 0.50, "paint_yellow"), (-0.30, -0.25, "paint_red")):
        orient(lathe(nm(part, "Arms", "band"), c, [(a, 0.0), (a, MR * 1.012), (b, MR * 1.012), (b, 0.0)], 28, axis="Z", mat=kind, bev=0.0), s0(0))
    for (s, chord, span) in ((0.30, 0.17, 0.20), (-0.70, 0.13, 0.19)):
        for ang in (45, 135):
            box(nm(part, "Arms", "fin"), c, (span * 2, chord, 0.008), s0(s), mat="jgsdf_plain", bev=0.0, rot=(0, R(ang), 0))
    # launch lug on top (slides in the rail)
    box(nm(part, "Arms", "lug"), c, (0.03, 0.5, 0.025), (x, y, z + MR + 0.01), mat="steel", bev=0.003)

# ---------------------------------------------------------------- ESSS stub wings + launchers
WY = -3.05                                   # wing / launcher station (cabin roof, above the doors)
ROOT_X, ROOT_Z, TIP_X, TIP_Z = 1.12, 2.45, 3.75, 2.22
PYLONS = (2.35, 3.35)
UPPER_Z, LOWER_Z = 2.025, 1.675               # missile centres (GunshipPath.RAILS / 4 studs per metre)

def wing_z(ax):
    return ROOT_Z + (ax - ROOT_X) / (TIP_X - ROOT_X) * (TIP_Z - ROOT_Z)

def build_esss(c):
    P = "Body"
    for side in (1, -1):
        sx = lambda v: side * v
        box_between(nm(P, "Arms", "wing"), c, (sx(ROOT_X), WY, ROOT_Z), (sx(TIP_X), WY, TIP_Z), 0.95, 0.11, mat="jgsdf_plain", bev=0.025)
        box_between(nm(P, "Arms", "spar"), c, (sx(ROOT_X), WY - 0.3, ROOT_Z - 0.06), (sx(TIP_X), WY - 0.3, TIP_Z - 0.06), 0.06, 0.05, mat="parker", bev=0.008)
        box(nm(P, "Arms", "rootfair"), c, (0.16, 1.15, 0.26), (sx(ROOT_X - 0.02), WY, ROOT_Z - 0.02), mat="jgsdf_plain", bev=0.04)
        box(nm(P, "Arms", "tipcap"), c, (0.05, 0.9, 0.12), (sx(TIP_X + 0.02), WY, TIP_Z), mat="jgsdf_plain", bev=0.02)
        for bx in PYLONS:
            x = sx(bx)
            wz = wing_z(bx) - 0.055
            top = UPPER_Z + MR + 0.06
            box(nm(P, "Arms", "pylon"), c, (0.07, 0.62, max(0.05, wz - top + 0.02)), (x, WY, (wz + top) / 2), mat="jgsdf_plain", bev=0.01)
            for mz in (UPPER_Z, LOWER_Z):
                box(nm(P, "Arms", "rail"), c, (0.08, 1.32, 0.05), (x, WY + 0.04, mz + MR + 0.035), mat="parker", bev=0.008)
            inb = x - side * 0.13
            box(nm(P, "Arms", "spine"), c, (0.035, 1.24, (UPPER_Z - LOWER_Z) + 0.32), (inb, WY + 0.04, (UPPER_Z + LOWER_Z) / 2 + 0.07), mat="parker", bev=0.01)
            for mz in (UPPER_Z, LOWER_Z):
                box(nm(P, "Arms", "arm"), c, (0.13, 0.12, 0.035), (x - side * 0.065, WY + 0.55, mz + MR + 0.035), mat="parker", bev=0.006)
                box(nm(P, "Arms", "arm"), c, (0.13, 0.12, 0.035), (x - side * 0.065, WY - 0.47, mz + MR + 0.035), mat="parker", bev=0.006)
            box(nm(P, "Arms", "cable"), c, (0.03, 0.9, 0.03), (inb - side * 0.03, WY + 0.04, LOWER_Z - 0.1), mat="rubber", bev=0.008)

def run_esss(bake, size, S=S_DEFAULT, do_prev=True):
    c = coll("TLN_ESSS"); clear_coll(c)
    build_esss(c)
    pivots = {"Body": {"pos": (0, 0, 0)}}
    k = 0
    for side in (1, -1):
        for bx in PYLONS:
            for mz in (UPPER_Z, LOWER_Z):
                k += 1
                missile(c, "Missile%d" % k, side * bx, WY, mz)
                pivots["Missile%d" % k] = {"pos": (side * bx, WY, mz), "kind": "missile"}
    for o in [o for o in c.objects if o.name.startswith("t") and "__" not in o.name]:
        bpy.data.objects.remove(o, do_unlink=True)
    info, final = finish_vehicle(c, "TLN_ESSS", S, pivots, size=size, bake=bake, static_parts=("Body",))
    prev = []
    if do_prev:
        V = [("front", (0.9, -1.0, 0.35), 1.3, (0, -WY * S, -2.0 * S), 35), ("side", (1.0, 0.1, 0.12), 1.0, (0, -WY * S, -2.0 * S), 35)]
        prev = previews(c, "TLN_ESSS", V, engine="CYCLES" if bake else "BLENDER_WORKBENCH")
    return info, prev

# ---------------------------------------------------------------- hand grenade
def build_grenade(c):
    P = "Body"
    G = 1.6  # a little larger than life so it reads in a Roblox hand
    body = [(0.0, 0.0), (0.0, 0.020 * G), (0.012 * G, 0.031 * G), (0.030 * G, 0.034 * G), (0.052 * G, 0.032 * G),
            (0.068 * G, 0.026 * G), (0.078 * G, 0.016 * G), (0.080 * G, 0.0)]
    lathe(nm(P, "Arms", "body"), c, body, 32, axis="Z", mat="jgsdf_plain", bev=0.0)
    for k in range(6):
        z = (0.012 + k * 0.011) * G
        lathe(nm(P, "Arms", "groove%d" % k), c, [(z, 0.0), (z, 0.0345 * G), (z + 0.002 * G, 0.0345 * G), (z + 0.002 * G, 0.0)], 32, axis="Z", mat="jgsdf", bev=0.0)
    lathe(nm(P, "Arms", "band"), c, [(0.036 * G, 0.0), (0.036 * G, 0.0348 * G), (0.042 * G, 0.0348 * G), (0.042 * G, 0.0)], 32, axis="Z", mat="paint_yellow", bev=0.0)
    lathe(nm(P, "Arms", "fuze"), c, [(0.078 * G, 0.0), (0.078 * G, 0.011 * G), (0.098 * G, 0.011 * G), (0.104 * G, 0.008 * G), (0.106 * G, 0.0)], 20, axis="Z", mat="steel", bev=0.0)
    box_between(nm(P, "Arms", "spoon"), c, (0.012 * G, 0.0, 0.103 * G), (0.032 * G, 0.0, 0.060 * G), 0.012 * G, 0.004 * G, mat="steel", bev=0.001)
    box_between(nm(P, "Arms", "spoon2"), c, (-0.006 * G, 0.0, 0.106 * G), (0.012 * G, 0.0, 0.103 * G), 0.012 * G, 0.004 * G, mat="steel", bev=0.001)
    cyl_between(nm(P, "Arms", "pin"), c, (-0.016 * G, 0.0, 0.094 * G), (0.016 * G, 0.0, 0.094 * G), 0.0016 * G, 8, mat="steel")
    for k in range(10):
        a0, a1 = k / 10 * 2 * math.pi, (k + 1) / 10 * 2 * math.pi
        r = 0.011 * G; cx, cz = -0.026 * G, 0.094 * G
        cyl_between(nm(P, "Arms", "ring%d" % k), c, (cx + math.cos(a0) * r, 0.0, cz + math.sin(a0) * r), (cx + math.cos(a1) * r, 0.0, cz + math.sin(a1) * r), 0.0014 * G, 6, mat="steel")

def run_grenade(bake, size, S=S_DEFAULT, do_prev=True):
    c = coll("TLN_Grenade"); clear_coll(c)
    build_grenade(c)
    for o in [o for o in c.objects if o.name.startswith("t") and "__" not in o.name]:
        bpy.data.objects.remove(o, do_unlink=True)
    info, final = finish_vehicle(c, "TLN_Grenade", S, {"Body": {"pos": (0, 0, 0)}}, size=size, bake=bake, static_parts=("Body",))
    prev = []
    if do_prev:
        prev = previews(c, "TLN_Grenade", [("hero", (0.8, -1.0, 0.45), 1.4, (0, 0, -0.3), 35)], engine="CYCLES" if bake else "BLENDER_WORKBENCH")
    return info, prev

BUILD = {"esss": run_esss, "grenade": run_grenade}

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    what = argv[0] if argv else "esss"
    bake = "--nobake" not in argv
    prev = "--noprev" not in argv
    size = int(argv[argv.index("--size") + 1]) if "--size" in argv else 1024
    logp = os.path.join(VDIR, "log_%s.json" % what)
    t0 = time.time()
    try:
        for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
        info, pv = BUILD[what](bake, size, do_prev=prev)
        res = {"ok": True, "what": what, "info": info, "previews": pv, "elapsed": round(time.time() - t0, 1)}
        try:
            bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "%s.blend" % what))
        except Exception as e:
            res["save_error"] = str(e)
    except Exception as e:
        res = {"ok": False, "what": what, "error": str(e), "trace": traceback.format_exc(), "elapsed": round(time.time() - t0, 1)}
    open(logp, "w").write(json.dumps(res, indent=1, default=str))
    print("VEH_RESULT", json.dumps({k: v for k, v in res.items() if k != "info"}, default=str))
