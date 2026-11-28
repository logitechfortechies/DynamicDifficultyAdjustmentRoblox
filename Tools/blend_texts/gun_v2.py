
import bpy, bmesh, math
g = {}
exec(bpy.data.texts["tln_tools"].as_string(), g)
globals().update(g)
R = math.radians
W = bpy.data.collections["TLN_Weapons"]

def plate(name, c, pts, thick, x=0.0):
    """polygon (y, z) extruded along X - blades, axe heads"""
    bm = bmesh.new()
    hw = thick / 2
    a = [bm.verts.new((x + hw, y, z)) for (y, z) in pts]
    b = [bm.verts.new((x - hw, y, z)) for (y, z) in pts]
    n = len(pts)
    bm.faces.new(a)
    bm.faces.new(list(reversed(b)))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((a[i], b[i], b[j], a[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4], quad_method='BEAUTY', ngon_method='EAR_CLIP')
    return obj_from_bm(bm, name, c, False)

def ring(name, c, r_in, r_out, y0, y1, x=0.0, z=0.0, segs=16):
    """an open ring along Y (ghost ring sight)"""
    bm = bmesh.new()
    rs = []
    for (y, r) in ((y0, r_out), (y1, r_out), (y1, r_in), (y0, r_in)):
        rs.append([bm.verts.new((x + r * math.cos(2 * math.pi * i / segs), y, z + r * math.sin(2 * math.pi * i / segs))) for i in range(segs)])
    for k in range(4):
        A, B = rs[k], rs[(k + 1) % 4]
        for i in range(segs):
            j = (i + 1) % segs
            bm.faces.new((A[i], A[j], B[j], B[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return obj_from_bm(bm, name, c, True)

def rail(prefix, c, y0, y1, z, w=0.13, h=0.05, x=0.0):
    """picatinny: a bar with cross slots, from y0 (rear) to y1 (front)"""
    L = y0 - y1
    box(prefix, c, (w, L, h), loc=(x, (y0 + y1) / 2, z))
    n = max(2, int(L / 0.09))
    ribs(prefix + "Slot", c, y0 - 0.04, y1 + 0.04, n, (w + 0.01, 0.035, h * 0.6), z=z + h * 0.35, x=x)

def done(c, groups, fbx, finish):
    marker("Handle", c, (0, 0, 0))
    if finish:
        return finish_gun(c, groups, fbx)
    return (c.name, len(c.objects))

# ---------------------------------------------------------------- Marakov (M1934-style)
def build_marakov(finish=False):
    c = coll("Marakov", W); clear_coll(c)
    loftz("SteelGripFrame", c, [(-0.34, 0.16, 0.34, 0.12, 0.04), (-0.10, 0.16, 0.35, 0.05, 0.05), (0.16, 0.16, 0.34, -0.02, 0.05), (0.31, 0.16, 0.32, -0.06, 0.04)])
    loftz("Grip", c, [(-0.31, 0.20, 0.30, 0.14, 0.06), (-0.10, 0.205, 0.32, 0.075, 0.07), (0.14, 0.20, 0.31, 0.01, 0.07), (0.27, 0.195, 0.28, -0.025, 0.06)], smooth=True)
    for i, sx in enumerate((1, -1)):
        cyl(f"Logo{i}", c, 0.05, 0.012, loc=(sx * 0.101, 0.07, 0.10), axis="X", segs=14)
    loft("SteelFrame", c, [(0.24, 0.16, 0.12, 0.31, 0.02), (-0.60, 0.16, 0.12, 0.32, 0.03), (-0.66, 0.15, 0.10, 0.33, 0.03)])
    arc("SteelGuard", c, -0.36, 0.27, 0.18, 0.15, 180, 360, 0.03, 0.065, segs=14)
    box("SteelTrigger", c, (0.04, 0.035, 0.12), loc=(0, -0.33, 0.20), rot=(R(18), 0, 0), bevel=0.01)
    box("SteelSafety", c, (0.02, 0.15, 0.035), loc=(0.088, 0.02, 0.33), rot=(R(-10), 0, 0), bevel=0.006)
    cyl("DarkPin", c, 0.022, 0.172, loc=(0, -0.52, 0.32), axis="X", segs=8)
    loft("Slide", c, [(0.30, 0.165, 0.21, 0.47, 0.045), (-0.50, 0.165, 0.21, 0.47, 0.05), (-0.58, 0.142, 0.18, 0.48, 0.065), (-0.98, 0.142, 0.18, 0.48, 0.065), (-1.02, 0.13, 0.165, 0.48, 0.06)])
    ribs("SlideSerr", c, 0.08, 0.25, 7, (0.172, 0.014, 0.15), z=0.47)
    box("DarkPort", c, (0.012, 0.20, 0.07), loc=(-0.083, -0.24, 0.50))
    box("SlideFront", c, (0.025, 0.05, 0.05), loc=(0, -0.94, 0.585), bevel=0.006)
    for i, sx in enumerate((1, -1)):
        box(f"SlideRear{i}", c, (0.04, 0.05, 0.05), loc=(sx * 0.035, 0.24, 0.595), bevel=0.006)
    tube("BarrelMuzzle", c, [(-1.00, 0.05), (-1.045, 0.05)], z=0.48, segs=12)
    cyl("DarkBore", c, 0.03, 0.012, loc=(0, -1.047, 0.48), axis="Y", segs=10)
    cyl("Hammer", c, 0.07, 0.065, loc=(0, 0.31, 0.49), axis="X", segs=14)
    cyl("DarkHammerHole", c, 0.028, 0.07, loc=(0, 0.33, 0.51), axis="X", segs=10)
    box("MagBase", c, (0.165, 0.30, 0.04), loc=(0, 0.12, -0.36), bevel=0.012)
    loftz("MagSpur", c, [(-0.50, 0.14, 0.08, -0.08, 0.03), (-0.44, 0.15, 0.11, -0.06, 0.035), (-0.36, 0.155, 0.13, -0.03, 0.035)])
    marker("End", c, (0, -1.06, 0.48), 0.05)
    return done(c, {"Steel": ["Steel"], "Slide": ["Slide"], "Barrel": ["Barrel"], "Grip": ["Grip"], "Logo": ["Logo"], "Dark": ["Dark"], "Hammer": ["Hammer"], "Mag": ["Mag"], "Handle": ["Handle"], "End": ["End"]}, "Marakov.fbx", finish)

# ---------------------------------------------------------------- M4 (tactical)
def build_m4(finish=False):
    c = coll("M4", W); clear_coll(c)
    Z = 0.56
    loftz("PolyGrip", c, [(-0.36, 0.17, 0.30, 0.15, 0.05), (-0.10, 0.175, 0.31, 0.06, 0.06), (0.12, 0.17, 0.30, -0.01, 0.05), (0.27, 0.16, 0.28, -0.05, 0.04)])
    loft("SteelLower", c, [(0.42, 0.17, 0.20, 0.34, 0.03), (-0.90, 0.17, 0.20, 0.34, 0.04)])
    loftz("SteelMagWell", c, [(0.08, 0.18, 0.40, -0.68, 0.03), (0.26, 0.17, 0.37, -0.68, 0.03)])
    box("PolyGuardBar", c, (0.07, 0.32, 0.035), loc=(0, -0.33, 0.10), bevel=0.01)
    box("PolyGuardPost", c, (0.07, 0.035, 0.15), loc=(0, -0.475, 0.17), bevel=0.01)
    box("SteelTrigger", c, (0.04, 0.035, 0.12), loc=(0, -0.29, 0.20), rot=(R(15), 0, 0), bevel=0.01)
    box("SteelSelector", c, (0.02, 0.11, 0.035), loc=(0.095, -0.04, 0.37), bevel=0.006)
    cyl("SteelMagRel", c, 0.035, 0.02, loc=(-0.095, -0.50, 0.34), axis="X", segs=10)
    loft("SteelUpper", c, [(0.46, 0.19, 0.22, 0.55, 0.03), (-0.95, 0.19, 0.22, 0.55, 0.03)])
    box("PortCover", c, (0.012, 0.36, 0.10), loc=(-0.096, -0.22, 0.53))
    cyl("SteelFwdAssist", c, 0.045, 0.18, loc=(-0.11, 0.30, 0.52), axis="Y", segs=10)
    box("SteelDeflector", c, (0.04, 0.08, 0.10), loc=(-0.10, 0.07, 0.56), bevel=0.012)
    box("BoltCharge", c, (0.26, 0.05, 0.04), loc=(0, 0.50, 0.645), bevel=0.01)
    box("BoltChargeStem", c, (0.05, 0.12, 0.035), loc=(0, 0.44, 0.645))
    rail("RailTop", c, 0.44, -2.06, 0.6925, w=0.15, h=0.065)
    loft("RailHG", c, [(-0.93, 0.26, 0.26, 0.545, 0.075), (-2.06, 0.26, 0.26, 0.545, 0.075)])
    for i in range(5):
        y = -1.10 - i * 0.19
        for k, sx in enumerate((-1, 1)):
            box(f"PortMlok{i}{k}", c, (0.012, 0.12, 0.045), loc=(sx * 0.131, y, 0.545))
        box(f"PortMlokB{i}", c, (0.08, 0.12, 0.012), loc=(0, y, 0.414))
    tube("SteelBarrel", c, [(-2.06, 0.045), (-2.50, 0.042)], z=Z, segs=12)
    tube("SteelBrake", c, [(-2.50, 0.062), (-2.74, 0.062)], z=Z, segs=12)
    for i in range(3):
        for k, sx in enumerate((-1, 1)):
            box(f"PortBrake{i}{k}", c, (0.012, 0.035, 0.05), loc=(sx * 0.058, -2.55 - i * 0.06, Z))
    cyl("PortBore", c, 0.03, 0.012, loc=(0, -2.745, Z), axis="Y", segs=10)
    box("SteelFlipF", c, (0.11, 0.14, 0.05), loc=(0, -1.95, 0.75), bevel=0.01)
    box("SteelFlipR", c, (0.12, 0.12, 0.05), loc=(0, 0.33, 0.75), bevel=0.01)
    # holographic sight + flip magnifier behind it
    box("OpticBase", c, (0.20, 0.40, 0.10), loc=(0, -0.42, 0.775), bevel=0.015)
    for k, sx in enumerate((-1, 1)):
        box(f"OpticPost{k}", c, (0.03, 0.24, 0.17), loc=(sx * 0.085, -0.44, 0.905), bevel=0.008)
    box("OpticHood", c, (0.20, 0.26, 0.03), loc=(0, -0.44, 1.0), bevel=0.008)
    box("LensHolo", c, (0.14, 0.012, 0.13), loc=(0, -0.50, 0.89))
    box("OpticButtons", c, (0.03, 0.10, 0.04), loc=(-0.11, -0.30, 0.80))
    box("OpticMagMount", c, (0.12, 0.14, 0.10), loc=(0, 0.06, 0.775), bevel=0.012)
    tube("OpticMag", c, [(-0.06, 0.07), (0.20, 0.07), (0.24, 0.078)], z=0.89, segs=14)
    cyl("LensMagF", c, 0.06, 0.01, loc=(0, -0.065, 0.89), axis="Y", segs=12)
    cyl("LensMagR", c, 0.065, 0.01, loc=(0, 0.245, 0.89), axis="Y", segs=12)
    cyl("OpticMagHinge", c, 0.03, 0.10, loc=(-0.07, 0.06, 0.83), axis="Y", segs=8)
    # weapon light on the right side
    box("RailSideMount", c, (0.05, 0.16, 0.06), loc=(-0.15, -1.90, 0.56))
    tube("Light", c, [(-1.78, 0.05), (-1.98, 0.05), (-2.00, 0.065), (-2.08, 0.065)], x=-0.20, z=0.56, segs=12)
    cyl("LightLens", c, 0.055, 0.01, loc=(-0.20, -2.085, 0.56), axis="Y", segs=12)
    # angled foregrip
    loft("PolyAFG", c, [(-1.25, 0.10, 0.04, 0.40, 0.015), (-1.35, 0.11, 0.13, 0.36, 0.03), (-1.60, 0.11, 0.10, 0.37, 0.03), (-1.70, 0.10, 0.03, 0.405, 0.01)])
    # stock
    tube("SteelBuffer", c, [(0.44, 0.085), (1.30, 0.085)], z=0.52, segs=12)
    cyl("SteelCastleNut", c, 0.10, 0.04, loc=(0, 0.48, 0.52), axis="Y", segs=8)
    loft("PolyStock", c, [(0.86, 0.17, 0.24, 0.50, 0.04), (0.98, 0.19, 0.34, 0.45, 0.05), (1.36, 0.19, 0.52, 0.36, 0.05), (1.44, 0.19, 0.54, 0.355, 0.04)])
    box("PolyStockLever", c, (0.06, 0.30, 0.05), loc=(0, 1.02, 0.29), bevel=0.012)
    box("RubberPad", c, (0.20, 0.05, 0.56), loc=(0, 1.465, 0.355), bevel=0.02)
    loftz("Mag", c, [(-0.66, 0.11, 0.30, -0.86, 0.02), (-0.40, 0.11, 0.30, -0.76, 0.02), (-0.10, 0.11, 0.30, -0.70, 0.02), (0.26, 0.11, 0.30, -0.68, 0.02)])
    loftz("MagBase", c, [(-0.73, 0.13, 0.33, -0.89, 0.02), (-0.66, 0.13, 0.33, -0.865, 0.02)])
    marker("End", c, (0, -2.76, Z), 0.05)
    return done(c, {"Steel": ["Steel"], "Polymer": ["Poly"], "Rail": ["Rail"], "Port": ["Port"], "Bolt": ["Bolt"], "Rubber": ["Rubber"], "Optic": ["Optic"], "Lens": ["Lens"], "Mag": ["Mag"], "Light": ["Light"], "LightLens": ["LightLens"], "Handle": ["Handle"], "End": ["End"]}, "M4.fbx", finish)

# ---------------------------------------------------------------- pump shotgun (tactical, M4 stock, vertical foregrip)
def build_shotgun(finish=False):
    c = coll("PumpShotgun", W); clear_coll(c)
    ZB, ZT = 0.64, 0.45
    loftz("PolyGrip", c, [(-0.36, 0.17, 0.30, 0.15, 0.05), (-0.10, 0.175, 0.31, 0.06, 0.06), (0.12, 0.17, 0.30, -0.01, 0.05), (0.30, 0.17, 0.28, -0.06, 0.04)])
    loft("SteelReceiver", c, [(0.34, 0.21, 0.40, 0.53, 0.04), (0.26, 0.21, 0.44, 0.52, 0.04), (-1.00, 0.21, 0.44, 0.52, 0.04)])
    box("PortEject", c, (0.012, 0.40, 0.14), loc=(-0.106, -0.42, 0.60))
    box("PortLoad", c, (0.12, 0.46, 0.012), loc=(0, -0.62, 0.297))
    arc("SteelGuard", c, -0.20, 0.30, 0.17, 0.15, 180, 360, 0.03, 0.07, segs=14)
    box("SteelTrigger", c, (0.04, 0.035, 0.12), loc=(0, -0.17, 0.22), rot=(R(15), 0, 0), bevel=0.01)
    box("SteelSafety", c, (0.22, 0.04, 0.04), loc=(0, 0.02, 0.34))
    box("SteelSlideRel", c, (0.02, 0.06, 0.08), loc=(0.11, -0.05, 0.40))
    rail("RailTop", c, 0.20, -0.95, 0.765, w=0.13, h=0.05)
    box("SteelGhostBase", c, (0.16, 0.14, 0.05), loc=(0, 0.10, 0.815), bevel=0.01)
    for k, sx in enumerate((-1, 1)):
        box(f"SteelGhostEar{k}", c, (0.025, 0.10, 0.14), loc=(sx * 0.07, 0.10, 0.88), bevel=0.006)
    ring("SteelGhostRing", c, 0.03, 0.045, 0.125, 0.075, z=0.875, segs=14)
    # side saddle (left side)
    box("PolySaddle", c, (0.03, 0.60, 0.30), loc=(0.118, -0.48, 0.55), bevel=0.01)
    for i in range(5):
        y = -0.26 - i * 0.11
        cyl(f"Shell{i}", c, 0.042, 0.24, loc=(0.165, y, 0.57), axis="Z", segs=10)
        cyl(f"Brass{i}", c, 0.044, 0.05, loc=(0.165, y, 0.43), axis="Z", segs=10)
    tube("SteelBarrel", c, [(-1.00, 0.08), (-3.05, 0.075)], z=ZB, segs=14)
    cyl("PortBore", c, 0.055, 0.012, loc=(0, -3.055, ZB), axis="Y", segs=12)
    tube("SteelTube", c, [(-1.00, 0.068), (-2.80, 0.068)], z=ZT, segs=12)
    tube("SteelTubeCap", c, [(-2.80, 0.075), (-2.90, 0.07)], z=ZT, segs=12)
    box("SteelClamp", c, (0.17, 0.08, 0.32), loc=(0, -2.70, (ZB + ZT) / 2), bevel=0.015)
    box("SteelFront", c, (0.035, 0.06, 0.10), loc=(0, -2.98, ZB + 0.10), bevel=0.006)
    box("FiberFront", c, (0.02, 0.06, 0.025), loc=(0, -2.98, ZB + 0.155))
    # pump + vertical foregrip (one group: it slides together)
    loft("Pump", c, [(-1.12, 0.20, 0.20, ZT, 0.06), (-1.16, 0.23, 0.23, ZT, 0.07), (-1.86, 0.23, 0.23, ZT, 0.07), (-1.90, 0.20, 0.20, ZT, 0.06)])
    for i in range(6):
        y = -1.24 - i * 0.11
        for k, sx in enumerate((-1, 1)):
            box(f"PortPump{i}{k}", c, (0.012, 0.035, 0.12), loc=(sx * 0.116, y, ZT))
    loftz("PumpVFG", c, [(-0.16, 0.13, 0.15, -1.52, 0.045), (0.00, 0.14, 0.16, -1.51, 0.05), (0.36, 0.14, 0.16, -1.50, 0.05)])
    box("PumpVFGCap", c, (0.15, 0.17, 0.03), loc=(0, -1.52, -0.17), bevel=0.01)
    for k, sx in enumerate((-1, 1)):
        box(f"SteelBar{k}", c, (0.012, 0.18, 0.04), loc=(sx * 0.09, -1.06, ZT))
    # M4-style stock on a buffer tube
    box("SteelAdapter", c, (0.19, 0.16, 0.30), loc=(0, 0.42, 0.56), bevel=0.02)
    tube("SteelBuffer", c, [(0.48, 0.085), (1.30, 0.085)], z=0.58, segs=12)
    cyl("SteelCastleNut", c, 0.10, 0.04, loc=(0, 0.52, 0.58), axis="Y", segs=8)
    loft("PolyStock", c, [(0.86, 0.17, 0.24, 0.56, 0.04), (0.98, 0.19, 0.34, 0.51, 0.05), (1.36, 0.19, 0.52, 0.42, 0.05), (1.44, 0.19, 0.54, 0.415, 0.04)])
    box("PolyStockLever", c, (0.06, 0.30, 0.05), loc=(0, 1.02, 0.35), bevel=0.012)
    box("RubberPad", c, (0.20, 0.05, 0.56), loc=(0, 1.465, 0.415), bevel=0.02)
    marker("End", c, (0, -3.07, ZB), 0.05)
    return done(c, {"Steel": ["Steel"], "Polymer": ["Poly"], "Pump": ["Pump"], "Port": ["Port"], "Rail": ["Rail"], "Shell": ["Shell"], "Brass": ["Brass"], "Rubber": ["Rubber"], "Fiber": ["Fiber"], "Handle": ["Handle"], "End": ["End"]}, "PumpShotgun.fbx", finish)

# ---------------------------------------------------------------- Magnum (big railed stainless revolver)
def build_magnum(finish=False):
    c = coll("Magnum", W); clear_coll(c)
    ZB, ZC = 0.64, 0.52
    loftz("Grip", c, [(-0.40, 0.20, 0.26, 0.17, 0.07), (-0.30, 0.21, 0.30, 0.14, 0.08), (-0.20, 0.20, 0.27, 0.11, 0.08), (-0.08, 0.21, 0.31, 0.08, 0.08), (0.04, 0.20, 0.28, 0.05, 0.08), (0.16, 0.20, 0.30, 0.02, 0.08), (0.30, 0.19, 0.26, 0.01, 0.07)], smooth=True)
    loftz("SteelGripFrame", c, [(0.24, 0.17, 0.24, 0.05, 0.03), (0.36, 0.18, 0.30, 0.04, 0.04)])
    box("SteelRecoilShield", c, (0.22, 0.10, 0.44), loc=(0, 0.10, 0.54), bevel=0.03)
    box("SteelTopStrap", c, (0.18, 0.60, 0.08), loc=(0, -0.20, 0.77), bevel=0.02)
    box("SteelBottom", c, (0.18, 0.58, 0.12), loc=(0, -0.20, 0.33), bevel=0.02)
    box("SteelFrontFrame", c, (0.21, 0.12, 0.48), loc=(0, -0.53, 0.55), bevel=0.03)
    fluted("Cylinder", c, 0.04, -0.46, 0.21, 0.045, z=ZC, n=6)
    tube("SteelBarrel", c, [(-0.58, 0.085), (-1.78, 0.085)], z=ZB, segs=14)
    loft("SteelLug", c, [(-0.58, 0.16, 0.20, 0.52, 0.05), (-1.74, 0.16, 0.20, 0.52, 0.05), (-1.78, 0.14, 0.17, 0.53, 0.05)])
    box("SteelRib", c, (0.12, 1.02, 0.06), loc=(0, -1.09, 0.73))
    rail("RailTop", c, -0.60, -1.58, 0.785, w=0.12, h=0.05)
    for i in range(3):
        for k, sx in enumerate((-1, 1)):
            box(f"Vents{i}{k}", c, (0.012, 0.03, 0.06), loc=(sx * 0.085, -1.64 - i * 0.045, ZB + 0.02))
    cyl("VentsBore", c, 0.04, 0.012, loc=(0, -1.785, ZB), axis="Y", segs=10)
    box("SteelFrontSight", c, (0.03, 0.08, 0.10), loc=(0, -1.70, 0.77), bevel=0.006)
    box("SteelRearSight", c, (0.14, 0.10, 0.06), loc=(0, 0.02, 0.83), bevel=0.01)
    box("Hammer", c, (0.07, 0.12, 0.16), loc=(0, 0.20, 0.76), rot=(R(-25), 0, 0), bevel=0.015)
    box("HammerSpur", c, (0.08, 0.10, 0.04), loc=(0, 0.27, 0.85), rot=(R(-30), 0, 0), bevel=0.01)
    arc("SteelGuard", c, -0.12, 0.26, 0.17, 0.15, 180, 360, 0.032, 0.07, segs=14)
    box("SteelTrigger", c, (0.045, 0.035, 0.13), loc=(0, -0.10, 0.20), rot=(R(15), 0, 0), bevel=0.01)
    box("SteelLatch", c, (0.02, 0.08, 0.05), loc=(0.10, 0.06, 0.62), bevel=0.006)
    marker("End", c, (0, -1.80, ZB), 0.05)
    return done(c, {"Steel": ["Steel"], "Cylinder": ["Cylinder"], "Hammer": ["Hammer"], "Grip": ["Grip"], "Rail": ["Rail"], "Vents": ["Vents"], "Handle": ["Handle"], "End": ["End"]}, "Magnum.fbx", finish)

# ---------------------------------------------------------------- SMG (Uzi-style)
def build_smg(finish=False):
    c = coll("SMG", W); clear_coll(c)
    Z = 0.52
    loft("SteelRecv", c, [(0.56, 0.20, 0.24, 0.52, 0.03), (-0.80, 0.20, 0.26, 0.52, 0.03)])
    ribs("SteelTopRib", c, 0.48, -0.66, 14, (0.205, 0.025, 0.02), z=0.65)
    box("DarkSlot", c, (0.03, 0.62, 0.012), loc=(0, -0.20, 0.652))
    box("BoltKnob", c, (0.07, 0.09, 0.07), loc=(0, -0.42, 0.69), bevel=0.015)
    box("PortEject", c, (0.012, 0.22, 0.10), loc=(-0.101, -0.20, 0.56))
    cyl("SteelNut", c, 0.085, 0.07, loc=(0, -0.835, Z), axis="Y", segs=14)
    tube("SteelBarrel", c, [(-0.87, 0.045), (-1.14, 0.045)], z=Z, segs=12)
    cyl("DarkBore", c, 0.03, 0.012, loc=(0, -1.145, Z), axis="Y", segs=10)
    box("SteelFSBase", c, (0.16, 0.10, 0.05), loc=(0, -0.72, 0.665), bevel=0.01)
    for k, sx in enumerate((-1, 1)):
        box(f"SteelFSEar{k}", c, (0.025, 0.09, 0.13), loc=(sx * 0.06, -0.72, 0.74), bevel=0.006)
    box("SteelFSPost", c, (0.02, 0.02, 0.09), loc=(0, -0.72, 0.73))
    box("SteelRSBase", c, (0.16, 0.10, 0.06), loc=(0, 0.44, 0.67), bevel=0.01)
    for k, sx in enumerate((-1, 1)):
        box(f"SteelRSEar{k}", c, (0.025, 0.09, 0.12), loc=(sx * 0.06, 0.44, 0.74), bevel=0.006)
    loftz("SteelGripFrame", c, [(-0.42, 0.15, 0.27, 0.07, 0.04), (0.40, 0.15, 0.29, 0.00, 0.04)])
    loftz("Poly", c, [(-0.40, 0.19, 0.25, 0.075, 0.06), (-0.10, 0.195, 0.27, 0.05, 0.07), (0.30, 0.19, 0.27, 0.015, 0.06)], smooth=True)
    box("SteelGripSafety", c, (0.09, 0.04, 0.30), loc=(0, 0.20, 0.05), rot=(R(-8), 0, 0), bevel=0.012)
    loftz("Mag", c, [(-0.98, 0.10, 0.20, 0.13, 0.02), (-0.42, 0.10, 0.21, 0.08, 0.02)])
    box("MagBase", c, (0.12, 0.24, 0.04), loc=(0, 0.135, -0.99), bevel=0.012)
    arc("SteelGuard", c, -0.26, 0.30, 0.16, 0.16, 180, 360, 0.03, 0.07, segs=14)
    box("SteelTrigger", c, (0.04, 0.035, 0.12), loc=(0, -0.22, 0.24), rot=(R(15), 0, 0), bevel=0.01)
    box("SteelSelector", c, (0.025, 0.07, 0.05), loc=(0.085, -0.02, 0.36), bevel=0.008)
    box("StockHinge", c, (0.20, 0.10, 0.18), loc=(0, 0.60, 0.48), bevel=0.02)
    for k, sx in enumerate((-1, 1)):
        box(f"StockStrut{k}", c, (0.025, 1.10, 0.035), loc=(sx * 0.085, 0.06, 0.37))
    box("StockButt", c, (0.20, 0.05, 0.22), loc=(0, -0.52, 0.30), bevel=0.015)
    marker("End", c, (0, -1.16, Z), 0.05)
    return done(c, {"Steel": ["Steel"], "Polymer": ["Poly"], "Dark": ["Dark"], "Bolt": ["Bolt"], "Port": ["Port"], "Mag": ["Mag"], "Stock": ["Stock"], "Handle": ["Handle"], "End": ["End"]}, "SMG.fbx", finish)

# ---------------------------------------------------------------- engraved .410 revolver
def build_judge(finish=False):
    c = coll("Judge", W); clear_coll(c)
    ZB, ZC = 0.62, 0.51
    loftz("Wood", c, [(-0.38, 0.19, 0.27, 0.16, 0.07), (-0.10, 0.20, 0.30, 0.09, 0.08), (0.16, 0.20, 0.29, 0.03, 0.08), (0.30, 0.19, 0.26, 0.01, 0.07)], smooth=True)
    for k, sx in enumerate((-1, 1)):
        cyl(f"GoldMedal{k}", c, 0.045, 0.012, loc=(sx * 0.10, 0.07, 0.02), axis="X", segs=14)
    box("GoldButt", c, (0.20, 0.28, 0.03), loc=(0, 0.16, -0.39), bevel=0.01)
    loftz("SteelGripFrame", c, [(0.24, 0.17, 0.24, 0.05, 0.03), (0.36, 0.18, 0.30, 0.04, 0.04)])
    box("SteelRecoilShield", c, (0.21, 0.10, 0.42), loc=(0, 0.10, 0.53), bevel=0.03)
    box("SteelTopStrap", c, (0.17, 0.74, 0.08), loc=(0, -0.27, 0.74), bevel=0.02)
    box("SteelBottom", c, (0.17, 0.72, 0.12), loc=(0, -0.27, 0.32), bevel=0.02)
    box("SteelFrontFrame", c, (0.20, 0.12, 0.46), loc=(0, -0.68, 0.53), bevel=0.03)
    fluted("Cylinder", c, 0.04, -0.62, 0.19, 0.04, z=ZC, n=5)
    for k, y in enumerate((0.035, -0.615)):
        tube(f"GoldBand{k}", c, [(y + 0.012, 0.193), (y - 0.012, 0.193)], z=ZC, segs=20, cap0=False, cap1=False)
    tube("SteelBarrel", c, [(-0.74, 0.09), (-1.16, 0.085)], z=ZB, segs=14)
    loft("SteelLug", c, [(-0.74, 0.10, 0.12, 0.48, 0.04), (-1.10, 0.10, 0.12, 0.48, 0.04)])
    box("SteelRib", c, (0.10, 0.42, 0.05), loc=(0, -0.95, 0.72))
    box("GoldFront", c, (0.03, 0.07, 0.10), loc=(0, -1.10, 0.75), bevel=0.006)
    cyl("DarkBore", c, 0.06, 0.012, loc=(0, -1.165, ZB), axis="Y", segs=12)
    for k, y in enumerate((-0.80, -1.10)):
        tube(f"GoldRing{k}", c, [(y + 0.01, 0.092), (y - 0.01, 0.092)], z=ZB, segs=16, cap0=False, cap1=False)
    # "engraving": thin gold scroll curls inlaid on both sides of the frame
    curls = [(-0.68, 0.55, 0.065, 0.0, 300), (-0.68, 0.55, 0.035, 120, 400), (0.10, 0.56, 0.07, 180, 470), (0.10, 0.56, 0.035, 0, 270),
             (-0.20, 0.33, 0.045, 90, 360), (-0.45, 0.33, 0.045, 270, 540), (-0.30, 0.745, 0.03, 0, 220), (-0.50, 0.745, 0.03, 180, 400)]
    for i, (cy, cz, r, a0, a1) in enumerate(curls):
        for k, sx in enumerate((-1, 1)):
            o = arc(f"GoldScroll{i}{k}", c, cy, cz, r, r * (0.6 if cz > 0.7 or cz < 0.4 else 1.0), a0, a1, 0.01, 0.008, segs=12)
            half = {(-0.68): 0.101, 0.10: 0.106}.get(cy, 0.086)
            o.location.x = sx * (half + 0.003)
    box("GoldHammer", c, (0.07, 0.12, 0.16), loc=(0, 0.20, 0.74), rot=(R(-25), 0, 0), bevel=0.015)
    box("GoldHammerSpur", c, (0.08, 0.10, 0.04), loc=(0, 0.27, 0.83), rot=(R(-30), 0, 0), bevel=0.01)
    arc("SteelGuard", c, -0.13, 0.25, 0.17, 0.15, 180, 360, 0.032, 0.07, segs=14)
    box("GoldTrigger", c, (0.045, 0.035, 0.13), loc=(0, -0.11, 0.19), rot=(R(15), 0, 0), bevel=0.01)
    box("SteelRearSight", c, (0.12, 0.08, 0.05), loc=(0, 0.0, 0.80), bevel=0.01)
    marker("End", c, (0, -1.18, ZB), 0.05)
    return done(c, {"Steel": ["Steel"], "Cylinder": ["Cylinder"], "Gold": ["Gold"], "Wood": ["Wood"], "Dark": ["Dark"], "Handle": ["Handle"], "End": ["End"]}, "Judge.fbx", finish)

# ---------------------------------------------------------------- melee: Bowie knife, tactical axe
# same axes as the guns: grip at the origin, business end toward -Y, edge down (-Z)
def build_knife(finish=False):
    c = coll("Knife", W); clear_coll(c)
    loft("Grip", c, [(0.33, 0.09, 0.12, -0.01, 0.035), (0.20, 0.105, 0.15, 0.0, 0.04), (-0.05, 0.10, 0.14, 0.0, 0.04), (-0.22, 0.095, 0.13, 0.0, 0.035)], smooth=True)
    for i, y in enumerate((0.12, -0.12)):
        loft(f"BrassSpacer{i}", c, [(y + 0.012, 0.106, 0.15, 0.0, 0.04), (y - 0.012, 0.106, 0.15, 0.0, 0.04)])
    box("BrassGuard", c, (0.10, 0.045, 0.40), loc=(0, -0.245, 0.0), bevel=0.012)
    loft("BrassPommel", c, [(0.33, 0.10, 0.13, -0.01, 0.04), (0.40, 0.11, 0.145, -0.02, 0.045)])
    blade = [(-0.26, 0.075), (-0.95, 0.075), (-1.10, 0.05), (-1.32, 0.0), (-1.22, -0.06), (-1.05, -0.115), (-0.80, -0.135), (-0.40, -0.135), (-0.26, -0.13)]
    plate("Blade", c, blade, 0.03)
    band = [(-0.28, -0.085), (-0.80, -0.09), (-1.03, -0.07), (-1.20, -0.025), (-1.315, 0.0), (-1.22, -0.06), (-1.05, -0.115), (-0.80, -0.135), (-0.40, -0.135), (-0.28, -0.13)]
    plate("Edge", c, band, 0.034)
    clip = [(-0.95, 0.075), (-1.10, 0.05), (-1.30, 0.004), (-1.10, 0.03), (-0.97, 0.058)]
    plate("EdgeClip", c, clip, 0.034)
    marker("End", c, (0, -1.32, 0.0), 0.05)
    return done(c, {"Grip": ["Grip"], "Brass": ["Brass"], "Blade": ["Blade"], "Edge": ["Edge"], "Handle": ["Handle"], "End": ["End"]}, "Knife.fbx", finish)

def build_axe(finish=False):
    c = coll("TacAxe", W); clear_coll(c)
    loft("Grip", c, [(0.42, 0.13, 0.20, 0.02, 0.05), (0.32, 0.14, 0.22, 0.02, 0.05), (0.10, 0.12, 0.18, 0.0, 0.045), (-0.60, 0.11, 0.16, 0.0, 0.04), (-1.40, 0.11, 0.17, 0.0, 0.04), (-1.95, 0.11, 0.17, 0.0, 0.04)])
    for i in range(14):
        box(f"Wrap{i}", c, (0.135, 0.04, 0.19), loc=(0, 0.28 - i * 0.05, 0.0), rot=(R(12), 0, 0), bevel=0.01)
    head = [(-1.93, 0.07), (-1.94, -0.18), (-2.00, -0.40), (-2.02, -0.58), (-1.82, -0.62), (-1.58, -0.60), (-1.34, -0.52), (-1.40, -0.43), (-1.56, -0.30), (-1.66, -0.12), (-1.68, 0.08), (-1.72, 0.14), (-1.80, 0.52), (-1.86, 0.14)]
    plate("Head", c, head, 0.07)
    plate("Edge", c, [(-2.02, -0.58), (-1.82, -0.62), (-1.58, -0.60), (-1.34, -0.52), (-1.37, -0.47), (-1.59, -0.545), (-1.82, -0.565), (-1.975, -0.53)], 0.074)
    plate("EdgeSpike", c, [(-1.76, 0.36), (-1.80, 0.52), (-1.84, 0.36)], 0.074)
    for i, y in enumerate((-1.75, -1.87)):
        cyl(f"SteelBolt{i}", c, 0.025, 0.09, loc=(0, y, -0.01), axis="X", segs=8)
    marker("End", c, (0, -2.0, -0.6), 0.05)
    return done(c, {"Grip": ["Grip"], "Wrap": ["Wrap"], "Head": ["Head"], "Edge": ["Edge"], "Steel": ["Steel"], "Handle": ["Handle"], "End": ["End"]}, "TacAxe.fbx", finish)

BUILDERS = {"Marakov": build_marakov, "M4": build_m4, "PumpShotgun": build_shotgun, "Magnum": build_magnum, "SMG": build_smg, "Judge": build_judge, "Knife": build_knife, "TacAxe": build_axe}
