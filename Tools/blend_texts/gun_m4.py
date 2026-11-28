
import bpy, math
g = {}
exec(bpy.data.texts["tln_tools"].as_string(), g)
globals().update(g)
R = math.radians
W = bpy.data.collections["TLN_Weapons"]

def build_m4():
    c = coll("M4", W); clear_coll(c)
    Z = 0.56  # bore axis
    # lower: pistol grip, receiver, mag well, guard
    loftz("PolyGrip", c, [(-0.36, 0.17, 0.30, 0.15, 0.05), (-0.10, 0.175, 0.31, 0.06, 0.06), (0.12, 0.17, 0.30, -0.01, 0.05), (0.27, 0.16, 0.28, -0.05, 0.04)])
    loft("SteelLower", c, [(0.42, 0.17, 0.20, 0.34, 0.03), (-0.90, 0.17, 0.20, 0.34, 0.04)])
    loftz("SteelMagWell", c, [(0.08, 0.18, 0.40, -0.68, 0.03), (0.26, 0.17, 0.37, -0.68, 0.03)])
    box("SteelGuardBar", c, (0.07, 0.32, 0.03), loc=(0, -0.33, 0.10), bevel=0.008)
    box("SteelGuardPost", c, (0.07, 0.03, 0.15), loc=(0, -0.475, 0.17), bevel=0.008)
    box("SteelTrigger", c, (0.04, 0.035, 0.12), loc=(0, -0.29, 0.20), rot=(R(15), 0, 0), bevel=0.01)
    box("SteelSelector", c, (0.02, 0.11, 0.035), loc=(0.095, -0.04, 0.37), bevel=0.006)
    cyl("SteelMagRel", c, 0.035, 0.02, loc=(-0.095, -0.50, 0.34), axis="X", segs=10)
    # upper: receiver, rail, port, forward assist, deflector
    loft("SteelUpper", c, [(0.46, 0.19, 0.22, 0.55, 0.03), (-0.95, 0.19, 0.22, 0.55, 0.03)])
    box("SteelRail", c, (0.15, 1.38, 0.05), loc=(0, -0.25, 0.685))
    ribs("SteelRailSlot", c, 0.40, -0.90, 16, (0.17, 0.035, 0.03), z=0.70)
    box("PortCover", c, (0.012, 0.36, 0.10), loc=(-0.096, -0.22, 0.53))
    cyl("SteelFwdAssist", c, 0.045, 0.18, loc=(-0.11, 0.30, 0.52), axis="Y", segs=10)
    box("SteelDeflector", c, (0.04, 0.08, 0.10), loc=(-0.10, 0.07, 0.56), bevel=0.012)
    box("BoltCharge", c, (0.24, 0.05, 0.04), loc=(0, 0.50, 0.645), bevel=0.01)
    box("BoltChargeStem", c, (0.05, 0.12, 0.035), loc=(0, 0.44, 0.645))
    # buffer tube + stock
    tube("SteelBuffer", c, [(0.44, 0.085), (1.30, 0.085)], z=0.52, segs=12)
    cyl("SteelCastleNut", c, 0.10, 0.04, loc=(0, 0.48, 0.52), axis="Y", segs=8)
    loft("PolyStock", c, [(0.88, 0.16, 0.24, 0.50, 0.05), (1.05, 0.17, 0.30, 0.46, 0.05), (1.30, 0.18, 0.50, 0.37, 0.05), (1.48, 0.19, 0.58, 0.33, 0.04)])
    box("RubberPad", c, (0.20, 0.06, 0.60), loc=(0, 1.51, 0.33), bevel=0.02)
    # handguard
    tube("SteelDelta", c, [(-0.93, 0.19), (-1.00, 0.19)], z=Z, segs=16)
    tube("PolyHandguard", c, [(-1.00, 0.17), (-1.95, 0.165), (-2.00, 0.15)], z=Z, segs=16)
    tube("SteelHGCap", c, [(-2.00, 0.135), (-2.05, 0.12)], z=Z, segs=16)
    for row, dz in enumerate((0.07, -0.05)):
        x = math.sqrt(max(0.0, 0.168 ** 2 - dz ** 2))
        for sx in (-1, 1):
            ribs(f"PortVent{row}{'L' if sx > 0 else 'R'}", c, -1.12, -1.84, 6, (0.012, 0.055, 0.035), z=Z + dz, x=sx * x)
    # barrel, front sight, flash hider
    tube("SteelBarrel", c, [(-2.00, 0.05), (-2.70, 0.045)], z=Z, segs=12)
    box("SteelFSBase", c, (0.12, 0.10, 0.12), loc=(0, -2.20, Z), bevel=0.015)
    loftz("SteelFSTower", c, [(0.60, 0.08, 0.16, -2.20, 0.01), (0.83, 0.07, 0.07, -2.17, 0.01)])
    for sx in (-1, 1):
        box(f"SteelFSEar{sx}", c, (0.015, 0.06, 0.08), loc=(sx * 0.04, -2.17, 0.86))
    box("SteelFSPost", c, (0.018, 0.018, 0.06), loc=(0, -2.17, 0.86))
    box("SteelBayoLug", c, (0.04, 0.06, 0.06), loc=(0, -2.22, 0.475))
    tube("SteelFlash", c, [(-2.70, 0.06), (-2.90, 0.06)], z=Z, segs=12)
    for sx in (-1, 1):
        box(f"PortSlot{sx}", c, (0.012, 0.10, 0.025), loc=(sx * 0.057, -2.82, Z))
    # sights / optic
    box("SteelBUIS", c, (0.12, 0.10, 0.06), loc=(0, 0.30, 0.74), bevel=0.01)
    box("SteelBUISEar", c, (0.10, 0.03, 0.12), loc=(0, 0.31, 0.83), bevel=0.01)
    box("OpticMount", c, (0.10, 0.22, 0.06), loc=(0, -0.25, 0.74), bevel=0.01)
    tube("OpticBody", c, [(-0.10, 0.085), (-0.40, 0.085)], z=0.86, segs=12)
    cyl("OpticKnob", c, 0.03, 0.03, loc=(0.095, -0.25, 0.86), axis="X", segs=10)
    cyl("LensRear", c, 0.07, 0.012, loc=(0, -0.094, 0.86), axis="Y", segs=12)
    cyl("LensFront", c, 0.07, 0.012, loc=(0, -0.406, 0.86), axis="Y", segs=12)
    # 30-round magazine (curves forward)
    loftz("Mag", c, [(-0.66, 0.11, 0.30, -0.86, 0.02), (-0.40, 0.11, 0.30, -0.76, 0.02), (-0.10, 0.11, 0.30, -0.70, 0.02), (0.26, 0.11, 0.30, -0.68, 0.02)])
    loftz("MagBase", c, [(-0.73, 0.13, 0.33, -0.89, 0.02), (-0.66, 0.13, 0.33, -0.865, 0.02)])
    marker("Handle", c, (0, 0, 0))
    marker("End", c, (0, -2.93, Z), 0.05)
    return finish_gun(c, {"Steel": ["Steel"], "Polymer": ["Poly"], "Port": ["Port"], "Bolt": ["Bolt"], "Rubber": ["Rubber"], "Optic": ["Optic"], "Lens": ["Lens"], "Mag": ["Mag"], "Handle": ["Handle"], "End": ["End"]}, "M4.fbx")
