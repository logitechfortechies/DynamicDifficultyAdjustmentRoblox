
import bpy, math
g = {}
exec(bpy.data.texts["tln_tools"].as_string(), g)
globals().update(g)
R = math.radians
W = bpy.data.collections["TLN_Weapons"]

def build_marakov():
    c = coll("Marakov", W); clear_coll(c)
    loftz("GripFrame", c, [(-0.34, 0.17, 0.37, 0.10, 0.04), (-0.10, 0.17, 0.37, 0.04, 0.05), (0.15, 0.17, 0.36, -0.02, 0.05), (0.31, 0.17, 0.34, -0.05, 0.04)])
    # wraparound bakelite panel: covers the sides and back strap, a thin steel front strap shows
    loftz("GripPanel", c, [(-0.32, 0.205, 0.335, 0.125, 0.06), (-0.10, 0.212, 0.345, 0.065, 0.07), (0.14, 0.208, 0.335, 0.005, 0.07), (0.28, 0.20, 0.31, -0.03, 0.06)], smooth=True)
    box("GripStar", c, (0.006, 0.05, 0.05), loc=(0.108, 0.05, 0.13), rot=(0, 0, 0))
    box("GripStarL", c, (0.006, 0.05, 0.05), loc=(-0.108, 0.05, 0.13))
    loft("Frame", c, [(0.22, 0.17, 0.12, 0.31, 0.02), (-0.92, 0.17, 0.10, 0.32, 0.02)])
    loft("Slide", c, [(0.26, 0.17, 0.22, 0.47, 0.05), (-0.95, 0.17, 0.22, 0.47, 0.06), (-1.03, 0.15, 0.19, 0.465, 0.06)])
    ribs("SlideSerr", c, 0.06, 0.21, 6, (0.18, 0.014, 0.15), z=0.47)
    box("SlideRearSight", c, (0.12, 0.05, 0.04), loc=(0, 0.18, 0.595), bevel=0.008)
    box("SlideFrontSight", c, (0.03, 0.06, 0.05), loc=(0, -0.92, 0.60), bevel=0.006)
    box("SlideSafety", c, (0.025, 0.11, 0.04), loc=(0.095, 0.14, 0.45), rot=(R(-8), 0, 0), bevel=0.006)
    box("DarkPort", c, (0.012, 0.22, 0.08), loc=(-0.083, -0.30, 0.49))
    cyl("DarkBore", c, 0.035, 0.012, loc=(0, -1.031, 0.462), axis="Y", segs=10)
    cyl("Hammer", c, 0.06, 0.07, loc=(0, 0.28, 0.47), axis="X", segs=12)
    box("HammerSpur", c, (0.065, 0.06, 0.05), loc=(0, 0.33, 0.525), rot=(R(-20), 0, 0), bevel=0.01)
    arc("Guard", c, -0.42, 0.27, 0.19, 0.16, 180, 360, 0.03, 0.065, segs=12)
    box("Trigger", c, (0.04, 0.035, 0.12), loc=(0, -0.37, 0.20), rot=(R(18), 0, 0), bevel=0.01)
    box("MagBase", c, (0.175, 0.33, 0.04), loc=(0, 0.11, -0.36), bevel=0.012)
    box("MagLip", c, (0.15, 0.06, 0.05), loc=(0, -0.06, -0.375), bevel=0.012)
    marker("Handle", c, (0, 0, 0))
    marker("End", c, (0, -1.06, 0.462), 0.05)
    return finish_gun(c, {"Steel": ["GripFrame", "Frame", "Guard", "Trigger"], "Slide": ["Slide"], "Grip": ["GripPanel"], "Star": ["GripStar"], "Dark": ["Dark"], "Hammer": ["Hammer"], "Mag": ["Mag"], "Handle": ["Handle"], "End": ["End"]}, "Marakov.fbx")
