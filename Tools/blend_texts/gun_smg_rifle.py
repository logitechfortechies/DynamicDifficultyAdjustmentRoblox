
import bpy, math
g = {}
exec(bpy.data.texts["tln_tools"].as_string(), g)
globals().update(g)
R = math.radians
W = bpy.data.collections["TLN_Weapons"]

def build_smg():
    c = coll("SMG", W); clear_coll(c)
    Z = 0.45
    loftz("PolyGrip", c, [(-0.32, 0.16, 0.28, 0.13, 0.05), (-0.05, 0.165, 0.29, 0.05, 0.06), (0.16, 0.16, 0.28, -0.01, 0.05), (0.30, 0.15, 0.26, -0.04, 0.04)])
    loft("PolyLower", c, [(0.30, 0.16, 0.16, 0.30, 0.04), (-0.34, 0.16, 0.16, 0.30, 0.04)])
    arc("PolyGuard", c, -0.29, 0.23, 0.13, 0.12, 180, 360, 0.03, 0.07, segs=12)
    box("SteelTrigger", c, (0.04, 0.035, 0.11), loc=(0, -0.26, 0.17), rot=(R(15), 0, 0), bevel=0.01)
    box("SteelSelector", c, (0.02, 0.10, 0.035), loc=(0.085, 0.05, 0.33), bevel=0.006)
    tube("SteelReceiver", c, [(0.55, 0.14), (-1.00, 0.14)], z=Z, segs=16)
    loft("SteelRecLow", c, [(0.50, 0.20, 0.14, 0.37, 0.02), (-1.00, 0.20, 0.14, 0.37, 0.02)])
    loft("SteelEndCap", c, [(0.55, 0.22, 0.30, 0.43, 0.04), (0.62, 0.22, 0.30, 0.43, 0.04)])
    box("PortEject", c, (0.012, 0.26, 0.08), loc=(-0.14, -0.30, 0.47))
    loftz("SteelMagWell", c, [(0.20, 0.14, 0.26, -0.55, 0.02), (0.36, 0.14, 0.26, -0.55, 0.02)])
    box("SteelMagRel", c, (0.06, 0.03, 0.08), loc=(0, -0.40, 0.25))
    loftz("Mag", c, [(-0.62, 0.09, 0.20, -0.92, 0.02), (-0.38, 0.09, 0.20, -0.75, 0.02), (-0.10, 0.09, 0.20, -0.62, 0.02), (0.30, 0.09, 0.20, -0.55, 0.02)])
    loftz("MagBase", c, [(-0.67, 0.11, 0.22, -0.95, 0.02), (-0.61, 0.11, 0.22, -0.915, 0.02)])
    loft("PolyHandguard", c, [(-1.00, 0.27, 0.30, 0.38, 0.08), (-1.68, 0.25, 0.26, 0.40, 0.08), (-1.74, 0.22, 0.22, 0.41, 0.07)])
    ribs("PolyHGRib", c, -1.12, -1.58, 5, (0.27, 0.025, 0.26), z=0.385)
    tube("SteelCockTube", c, [(-0.90, 0.05), (-1.88, 0.05)], z=0.58, segs=12)
    box("PortSlot", c, (0.012, 0.42, 0.025), loc=(0.05, -1.30, 0.58))
    box("BoltStem", c, (0.12, 0.03, 0.03), loc=(0.10, -1.30, 0.58))
    box("BoltKnob", c, (0.05, 0.05, 0.06), loc=(0.17, -1.30, 0.59), bevel=0.012)
    hood = arc("SteelHood", c, 0, 0, 0.065, 0.065, 0, 360, 0.015, 0.10, segs=16)
    hood.rotation_euler = (0, 0, R(90)); hood.location = (0, -1.85, 0.72)
    box("SteelHoodBase", c, (0.06, 0.08, 0.10), loc=(0, -1.85, 0.62))
    box("SteelFrontPost", c, (0.015, 0.015, 0.06), loc=(0, -1.85, 0.69))
    tube("SteelBarrel", c, [(-1.74, 0.05), (-2.12, 0.05)], z=Z, segs=12)
    tube("SteelLugs", c, [(-2.02, 0.065), (-2.12, 0.065)], z=Z, segs=6, smooth=False)
    cyl("SteelDrum", c, 0.07, 0.10, loc=(0, 0.38, 0.67), axis="X", segs=10)
    box("SteelDrumBase", c, (0.10, 0.10, 0.06), loc=(0, 0.38, 0.59))
    for sx in (-1, 1):
        tube(f"SteelRod{sx}", c, [(0.60, 0.025), (1.22, 0.025)], x=sx * 0.08, z=0.48, segs=8)
    loft("RubberButt", c, [(1.20, 0.20, 0.52, 0.32, 0.05), (1.28, 0.20, 0.52, 0.32, 0.05)])
    marker("Handle", c, (0, 0, 0))
    marker("End", c, (0, -2.15, Z), 0.05)
    return finish_gun(c, {"Steel": ["Steel"], "Polymer": ["Poly"], "Port": ["Port"], "Bolt": ["Bolt"], "Rubber": ["Rubber"], "Mag": ["Mag"], "Handle": ["Handle"], "End": ["End"]}, "SMG.fbx")

def build_rifle():
    c = coll("HuntingRifle", W); clear_coll(c)
    H = 0.15
    Z = 0.55
    S = 0.83
    secs = [(2.05, 0.20, 0.62, 0.05), (1.60, 0.20, 0.58, 0.07), (0.90, 0.17, 0.36, 0.17), (0.40, 0.15, 0.26, 0.08), (0.12, 0.15, 0.28, 0.08), (-0.12, 0.18, 0.30, 0.19), (-0.90, 0.18, 0.28, 0.21), (-1.80, 0.16, 0.22, 0.24), (-2.25, 0.14, 0.18, 0.26)]
    loft("WoodStock", c, [(y, w, h, zc + H, 0.05) for (y, w, h, zc) in secs], smooth=True)
    loftz("WoodGrip", c, [(-0.20, 0.14, 0.24, 0.10, 0.05), (0.0, 0.15, 0.27, 0.0, 0.05), (0.18, 0.15, 0.30, -0.06, 0.05)], smooth=True)
    loft("RubberPad", c, [(2.05, 0.205, 0.625, 0.05 + H, 0.05), (2.13, 0.205, 0.625, 0.05 + H, 0.05)])
    arc("SteelGuard", c, -0.36, 0.20, 0.14, 0.13, 180, 360, 0.025, 0.06, segs=12)
    box("SteelTrigger", c, (0.035, 0.03, 0.11), loc=(0, -0.33, 0.15), rot=(R(15), 0, 0), bevel=0.008)
    box("SteelFloor", c, (0.12, 0.42, 0.03), loc=(0, -0.66, 0.215), bevel=0.01)
    tube("SteelReceiver", c, [(0.32, 0.10), (-0.78, 0.10)], z=Z, segs=16)
    tube("SteelBarrel", c, [(-0.78, 0.075), (-1.20, 0.068), (-3.45, 0.05)], z=Z, segs=12)
    cyl("PortCrown", c, 0.028, 0.01, loc=(0, -3.452, Z), axis="Y", segs=10)
    box("PortEject", c, (0.012, 0.30, 0.07), loc=(-0.098, -0.20, Z + 0.02))
    # bolt (separate part so it can cycle)
    tube("BoltBody", c, [(0.44, 0.065), (0.30, 0.065)], z=Z, segs=12)
    arm = box("BoltArm", c, (0.24, 0.04, 0.04), loc=(-0.178, 0.18, 0.481), rot=(0, R(-35), 0), bevel=0.01)
    sphere("BoltKnob", c, 0.045, loc=(-0.29, 0.18, 0.40), segs=10)
    # scope
    tube("ScopeTube", c, [(0.18, 0.065), (-1.02, 0.065)], z=S, segs=14)
    tube("ScopeEye", c, [(0.45, 0.095), (0.30, 0.09), (0.18, 0.065)], z=S, segs=14)
    tube("ScopeObj", c, [(-1.02, 0.065), (-1.20, 0.11), (-1.40, 0.11)], z=S, segs=14)
    cyl("ScopeTurretTop", c, 0.045, 0.10, loc=(0, -0.45, S + 0.10), axis="Z", segs=10)
    cyl("ScopeTurretSide", c, 0.045, 0.10, loc=(-0.10, -0.45, S), axis="X", segs=10)
    for y in (-0.05, -0.68):
        box(f"SteelMount{y}", c, (0.15, 0.10, 0.17), loc=(0, y, 0.72), bevel=0.02)
    cyl("LensEye", c, 0.085, 0.01, loc=(0, 0.455, S), axis="Y", segs=14)
    cyl("LensObj", c, 0.10, 0.01, loc=(0, -1.405, S), axis="Y", segs=14)
    for y in (1.45, -1.75):
        cyl(f"SteelSwivel{y}", c, 0.035, 0.02, loc=(0, y, 0.0 + (0.02 if y > 0 else 0.30)), axis="X", segs=8)
    marker("Handle", c, (0, 0, 0))
    marker("End", c, (0, -3.48, Z), 0.05)
    return finish_gun(c, {"Steel": ["Steel"], "Wood": ["Wood"], "Rubber": ["Rubber"], "Port": ["Port"], "Bolt": ["Bolt"], "Scope": ["Scope"], "Lens": ["Lens"], "Handle": ["Handle"], "End": ["End"]}, "HuntingRifle.fbx")
