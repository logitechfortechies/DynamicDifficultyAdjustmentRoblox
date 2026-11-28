# hq_guns2 - the rest of the HQ weapon lineup on hq_tools / hq_guns._kit (Nov 16 2026)
# USP .45, .44 Magnum, Judge .410, 9mm SMG, bolt-action hunting rifle. Inch layouts, same K scale
# as the Marakov / M4 so edge wear and texture density match. Groups keep the part names the
# animations and GunKit use (Slide, Mag, Hammer, Cylinder, Bolt, Stock, Scope, Lens, Pump ...).
import bpy, math
HG = {}
exec(bpy.data.texts["hq_guns"].as_string(), HG)
globals().update({k: v for k, v in HG.items() if not k.startswith("__") and k != "H"})
W = bpy.data.collections["TLN_Weapons"]

# bead-blasted satin stainless (the Requiem look), gentler than the mirror "stainless" kind
KINDS["satin"] = dict(base=(0.50, 0.51, 0.53), wear=(0.74, 0.75, 0.77), metal=1, rough=0.46, scratch=0.22, patch=0.5)
KINDS["polymer_grey"] = dict(base=(0.055, 0.057, 0.060), wear=(0.16, 0.16, 0.17), metal=0, rough=0.60, stipple=0.6, edge=0.5, patch=0.4)

def _report(c):
    ms = [o for o in c.objects if o.type == 'MESH']
    return {"objects": len(ms), "tris": tris(ms), "leftover_cutters": [o.name for o in ms if o.name.startswith("t")]}

def _grip_sections(k, zs, front, rear, hw, rf, rr):
    """loft_plan sections from inch tables: zs list, front/rear = [(Z, X)] piecewise, hw = [(Z, halfwidth)]"""
    out = []
    for Z in zs:
        out.append((k.Zc(Z), k.Y(k.lin(front, Z)), k.Y(k.lin(rear, Z)), k.u(k.lin(hw, Z)), k.u(rf), k.u(rr)))
    return out

# ---------------------------------------------------------------- USP .45 (polymer service pistol)
# X forward of the slide's rear face, Z above the bore. Handle = grip centre.
def build_usp(finish=False, bake=True, size=2048):
    c = coll("USP", W); clear_coll(c)
    k = _kit(c, GX=0.75, GZ=-3.2)
    S, F, L, RV, VL, B, PIN, radial = k.S, k.F, k.L, k.RV, k.VL, k.B, k.PIN, k.radial
    POLY = M("polymer"); GRIP = M("polymer", checker=22.0)

    # ---- slide: tall squared slide, flat top with a sighting rib, rounded upper corners
    sl = S("Slide", [(0.0, -0.46), (7.05, -0.46), (7.05, 0.30, 0.10), (6.85, 0.66, 0.22), (0.0, 0.66, 0.06)], 1.10, mat="blued", bev=0.004, n=4)
    both(sl, F("t", [(-0.55, -0.60), (0.55, -0.60), (0.55, 0.30, 0.04), (0.42, 0.66, 0.18), (-0.42, 0.66, 0.18), (-0.55, 0.30, 0.04)], -0.5, 7.5))
    cut(sl, L("t", [(6.0, 0.36), (7.5, 0.36)]))                                             # muzzle opening
    cut(sl, B("t", (0.60, 1.70, 0.62), 5.00, 0.22, x=-0.48))                                 # ejection port, right side
    cut(sl, B("t", (0.90, 8.0, 0.70), 3.5, -0.78))                                            # hollow underside over the frame rails
    gr = []
    for sx in (1, -1):
        for i in range(8):   # rear cocking serrations, slanted
            X = 0.45 + i * 0.16
            gr.append(S("t", [(X, -0.40), (X + 0.06, -0.40), (X + 0.14, 0.52), (X + 0.08, 0.52)], 0.05, x=sx * 0.55))
        for i in range(6):   # front serrations
            X = 5.35 + i * 0.16
            gr.append(S("t", [(X, -0.40), (X + 0.06, -0.40), (X + 0.14, 0.45), (X + 0.08, 0.45)], 0.05, x=sx * 0.55))
    cut(sl, join(gr))
    cut(sl, B("t", (0.18, 5.4, 0.04), 3.6, 0.66))                                           # top rib groove
    S("SlideRearSight", [(0.28, 0.64), (0.98, 0.64), (0.98, 0.90, 0.05), (0.40, 0.90, 0.05), (0.28, 0.78)], 0.92, mat="blued", bev=0.003)
    cut(c.objects["SlideRearSight"], B("t", (0.14, 0.4, 0.3), 0.60, 0.92))
    S("SlideFrontSight", [(6.20, 0.64), (6.42, 0.64), (6.42, 0.86, 0.03), (6.30, 0.86, 0.03), (6.20, 0.74)], 0.14, mat="blued", bev=0.002)
    # three-dot sights: small white squares on the rear faces, facing the shooter (+Y).
    # (Nov 17: the front dot used to be a pin rotated about the world origin, which threw it 1.3 units sideways.)
    for sx in (0.26, -0.26): B("Dots", (0.10, 0.10, 0.10), 0.27, 0.80, x=sx, mat="paint_white", bev=0.0)
    B("DotsF", (0.08, 0.08, 0.08), 6.19, 0.78, mat="paint_white", bev=0.0)
    B("SlideExtractor", (0.05, 0.9, 0.16), 4.25, 0.12, x=-0.53, mat="steel", bev=0.001)
    L("SteelBarrel", [(5.1, 0.30), (7.12, 0.30)], mat="stainless")
    L("DarkBore", [(7.0, 0.225), (7.14, 0.225)], mat="dark", bev=0.0, segs=24)
    L("SteelGuideRod", [(5.3, 0.14), (7.0, 0.14)], Z=-0.28, mat="stainless", segs=16)

    # ---- polymer frame: dust cover with an accessory rail, beavertail, trigger guard
    fr = S("Polymer", [(-0.35, -1.25), (7.0, -1.25), (7.0, -0.52, 0.04), (-0.35, -0.52, 0.04)], 1.26, mat=POLY, bev=0.005)
    both(fr, F("t", [(-0.63, -1.40), (0.63, -1.40), (0.63, -0.40, 0.12), (-0.63, -0.40, 0.12)], -0.6, 7.2))
    cut(fr, join([B("t", (1.5, 0.20, 0.20), 4.7 + i * 0.39, -1.25) for i in range(6)]))   # rail slots
    S("PolymerBeaver", [(-0.95, -1.05, 0.15), (-0.30, -0.95), (-0.30, -1.45), (-0.80, -1.45, 0.15)], 0.95, mat=POLY, bev=0.004)
    tg = S("PolymerGuard", [(1.95, -1.20), (4.45, -1.20), (4.45, -2.00, 0.10), (4.20, -2.42, 0.25), (2.25, -2.42, 0.25), (1.95, -2.05, 0.10)], 0.46, mat=POLY, bev=0.004)
    cut(tg, S("t", [(2.25, -1.10), (4.18, -1.10), (4.18, -1.95, 0.08), (3.95, -2.15, 0.18), (2.50, -2.15, 0.18), (2.25, -1.95, 0.10)], 1.0))
    cut(tg, join([B("t", (1.0, 0.40, 0.06), 4.45, -2.05 - i * 0.14) for i in range(3)]))   # finger grooves on the guard front (no overlap: joined cutters must not intersect each other)
    S("SteelTrigger", [(2.70, -1.15), (3.02, -1.15), (3.08, -1.45, 0.08), (3.12, -1.85, 0.10), (3.02, -1.92, 0.04), (2.88, -1.80, 0.08), (2.78, -1.45, 0.10)], 0.26, mat="steel", bev=0.003)
    S("SteelRelease", [(0.95, -0.70), (2.75, -0.70, 0.05), (2.85, -0.48, 0.05), (2.60, -0.40, 0.05), (1.05, -0.42, 0.05)], 0.08, x=0.65, mat="blued", bev=0.002)
    PIN("SteelPinA", 0.11, 1.30, 1.55, -0.95, mat="blued")
    PIN("SteelPinB", 0.11, 1.30, 3.95, -0.95, mat="blued")
    S("SteelTakedown", [(3.80, -0.75), (4.20, -0.75, 0.04), (4.20, -1.05, 0.04), (3.80, -1.05)], 0.08, x=0.66, mat="blued", bev=0.002)
    for sx in (1, -1): S("PolymerMagRel", [(1.75, -1.22), (2.30, -1.22, 0.05), (2.30, -1.62, 0.08), (1.80, -1.62, 0.08)], 0.14, x=sx * 0.68, mat=POLY, bev=0.003)

    # ---- grip: raked polymer grip with a checkered front and back strap, palm swell
    zs = (-1.20, -1.60, -2.10, -2.60, -3.10, -3.60, -4.10, -4.60, -5.00, -5.20)
    front = [(-1.20, 2.05), (-2.0, 1.95), (-3.0, 1.70), (-4.0, 1.40), (-5.2, 1.08)]
    rear = [(-1.20, -0.30), (-1.8, -0.55), (-2.6, -0.90), (-3.6, -1.20), (-4.6, -1.40), (-5.2, -1.50)]
    hw = [(-1.20, 0.62), (-2.2, 0.66), (-3.2, 0.68), (-4.4, 0.64), (-5.2, 0.60)]
    loft_plan("Grip", c, _grip_sections(k, zs, front, rear, hw, 0.28, 0.42), n=8, mat=GRIP, bev=0.006)
    # magazine: floorplate below the grip, tube above (hidden) so the part has a sensible pivot
    fp = [(-5.18, 1.14), (-5.55, 1.20), (-5.70, 1.05)]
    rp = [(-5.18, -1.56), (-5.55, -1.62), (-5.70, -1.48)]
    loft_plan("Mag", c, _grip_sections(k, (-5.18, -5.40, -5.55, -5.70), fp, rp, [(-5.18, 0.63), (-5.70, 0.58)], 0.18, 0.22), n=6, mat="polymer_mag", bev=0.004)
    loft_plan("MagTube", c, _grip_sections(k, (-5.0, -3.0, -1.3), [(-5.0, 1.0), (-1.3, 1.85)], [(-5.0, -1.3), (-1.3, -0.1)], [(-5.0, 0.44), (-1.3, 0.44)], 0.12, 0.12), n=4, mat="blued", bev=0.002)

    # ---- hammer: exposed rounded spur
    S("Hammer", [(-0.10, -0.58), (0.35, -0.58), (0.45, -0.20, 0.06), (0.20, 0.10, 0.12), (-0.35, 0.10, 0.12), (-0.45, -0.15, 0.08), (-0.25, -0.50, 0.06)], 0.30, mat="blued", bev=0.004)
    cut(c.objects["Hammer"], join([B("t", (0.5, 0.05, 0.12), -0.30 + i * 0.1, 0.12) for i in range(5)]))

    marker("Handle", c, (0, 0, 0)); marker("End", c, (0, k.Y(7.12), k.Zc(0.0)), 0.05)
    groups = {"Slide": ["Slide"], "Dots": ["Dots"], "Steel": ["Steel"], "Polymer": ["Polymer"], "Grip": ["Grip"], "Mag": ["Mag"],
              "Hammer": ["Hammer"], "Dark": ["Dark"], "Handle": ["Handle"], "End": ["End"]}
    if finish: return finish_hq(c, groups, "USP.fbx", size=size, bake=bake)
    return _report(c)


# ---------------------------------------------------------------- .44 Magnum (heavy-frame revolver, 6" shrouded barrel, top rail)
# X forward of the frame's rear face, Z above the bore. Stainless, with a black rubber grip.
def _cyl_flutes(k, c, X0, X1, Z, n, R, depth, w):
    """n flute cutters around a cylinder axis at Z, between X0 and X1"""
    out = []
    for i in range(n):
        a = 360.0 * i / n + 180.0 / n
        b = k.B("t", (w, X1 - X0, depth * 2), (X0 + X1) / 2, Z)
        k.radial(b, a, R, Z)
        out.append(b)
    return out

def build_magnum(finish=False, bake=True, size=2048):
    c = coll("Magnum", W); clear_coll(c)
    k = _kit(c, GX=0.55, GZ=-2.9)
    S, F, L, RV, VL, B, PIN, radial = k.S, k.F, k.L, k.RV, k.VL, k.B, k.PIN, k.radial
    ST = "satin"; CZ = -0.05                            # cylinder axis is just under the bore line
    GRIP = M("rubber"); 

    # ---- frame: top strap, cylinder window, front barrel housing, grip tang
    fr = S("Steel", [(0.0, -0.95, 0.20), (0.0, 0.60, 0.15), (0.45, 1.05, 0.12), (4.40, 1.05, 0.08), (4.40, -1.05, 0.10), (1.60, -1.05), (1.45, -1.10), (0.55, -1.10, 0.15), (0.30, -1.55, 0.20)], 0.86, mat=ST, bev=0.004)
    both(fr, F("t", [(-0.43, -2.2), (0.43, -2.2), (0.43, 1.10, 0.14), (-0.43, 1.10, 0.14)], -0.5, 4.6))
    cut(fr, B("t", (2.0, 1.78, 1.92), 2.30, CZ))                                             # cylinder window
    cut(fr, L("t", [(4.0, 0.36), (4.6, 0.36)]))                                                # forcing cone bore into the barrel
    # top rail on the strap, with a short rear sight block
    rl = S("Rail", [(0.70, 1.03), (4.30, 1.03), (4.30, 1.31, 0.03), (0.70, 1.31, 0.03)], 0.82, mat="blued", bev=0.003, n=2)
    cut(rl, join([B("t", (1.0, 0.20, 0.20), 0.95 + i * 0.394, 1.31) for i in range(9)]))
    rl["bevsegs"] = 1
    rs = S("RailSight", [(0.10, 1.03), (0.70, 1.03), (0.70, 1.47, 0.04), (0.20, 1.47, 0.04), (0.10, 1.25)], 0.80, mat="blued", bev=0.003)
    cut(rs, B("t", (0.13, 0.5, 0.25), 0.40, 1.49))
    # cylinder release (left, +X), side plate line, screws
    S("SteelLatch", [(0.35, -0.10), (1.25, -0.10, 0.05), (1.30, 0.22, 0.08), (0.45, 0.28, 0.08)], 0.10, x=0.48, mat=ST, bev=0.002)
    for X, Z in ((0.75, -0.75), (3.95, -0.75)): PIN("SteelScrew", 0.09, 0.90, X, Z, mat="steel", segs=12)
    # trigger guard loop, trigger
    tg = S("SteelGuard", [(1.55, -1.00), (3.45, -1.00), (3.45, -1.60, 0.12), (3.05, -2.10, 0.35), (1.95, -2.10, 0.30), (1.55, -1.70, 0.18)], 0.44, mat=ST, bev=0.004)
    cut(tg, S("t", [(1.80, -0.95), (3.22, -0.95), (3.22, -1.55, 0.10), (2.92, -1.88, 0.22), (2.12, -1.88, 0.22), (1.80, -1.60, 0.15)], 1.0))
    S("SteelTrigger", [(2.35, -1.00), (2.65, -1.00), (2.72, -1.30, 0.08), (2.80, -1.62, 0.10), (2.70, -1.70, 0.04), (2.55, -1.58, 0.08), (2.44, -1.30, 0.10)], 0.26, mat="steel", bev=0.003)

    # ---- cylinder: 6 chambers, flutes, a chamfered front, the ratchet / extractor star at the rear
    cy = L("Cylinder", [(1.40, 0.80), (1.48, 0.88), (3.05, 0.88), (3.15, 0.80)], Z=CZ, mat=ST, segs=48, bev=0.002)
    cut(cy, join(_cyl_flutes(k, c, 1.75, 2.85, CZ, 6, 0.98, 0.16, 0.42)))
    cut(cy, join([radial(L("t", [(1.30, 0.24), (3.3, 0.24)], Z=CZ), a, 0.56, CZ) for a in range(0, 360, 60)]))
    cut(cy, L("t", [(1.30, 0.26), (1.50, 0.26)], Z=CZ))                                        # ratchet recess
    L("CylinderStar", [(1.41, 0.22), (1.49, 0.22)], Z=CZ, mat="steel", segs=12)
    for a in range(0, 360, 60):
        b = B("CylinderBrass", (0.42, 0.06, 0.42), 1.42, CZ, mat="brass", bev=0.0)
        radial(b, a, 0.56, CZ)
    L("CylinderPin", [(0.95, 0.12), (4.2, 0.12)], Z=CZ, mat="steel", segs=14)
    # crane / ejector rod under the barrel, housed in the underlug
    L("SteelEjector", [(3.10, 0.16), (6.40, 0.16)], Z=CZ - 0.80, mat="steel", segs=16)

    # ---- barrel: 6" shrouded heavy barrel, full underlug, vented rib, front sight with a red insert
    br = S("SteelShroud", [(4.30, -1.10, 0.10), (10.40, -1.10, 0.18), (10.40, 0.55, 0.14), (4.30, 0.55, 0.10)], 0.92, mat=ST, bev=0.004)
    both(br, F("t", [(-0.36, -1.20, 0.10), (0.36, -1.20, 0.10), (0.46, -0.30, 0.10), (0.46, 0.55, 0.45), (-0.46, 0.55, 0.45), (-0.46, -0.30, 0.10)], 4.0, 10.6))
    cut(br, L("t", [(4.2, 0.34), (10.6, 0.34)]))
    cut(br, L("t", [(5.6, 0.19), (10.6, 0.19)], Z=CZ - 0.80))                                 # ejector rod channel
    cut(br, join([B("t", (1.2, 0.42, 0.16), 5.3 + i * 0.78, 0.55) for i in range(6)]))        # rib vents
    RV("SteelBarrel", [(4.2, 0.215), (4.2, 0.33), (10.45, 0.33), (10.45, 0.215)], mat="blued", segs=32)
    L("DarkBore", [(10.3, 0.214), (10.46, 0.214)], mat="dark", bev=0.0, segs=24)
    cut(c.objects["SteelShroud"], B("t", (1.2, 2.0, 0.04), 6.9, 0.56))                        # rib top channel
    S("SteelRib", [(4.30, 0.55), (10.30, 0.55), (10.30, 0.74, 0.03), (4.30, 0.74, 0.03)], 0.30, mat=ST, bev=0.002)
    cut(c.objects["SteelRib"], join([B("t", (1.0, 0.42, 0.3), 5.3 + i * 0.78, 0.74) for i in range(6)]))
    S("SteelFrontSight", [(9.55, 0.72), (10.30, 0.72), (10.30, 1.02, 0.04), (9.95, 1.10, 0.04), (9.55, 0.80)], 0.16, mat=ST, bev=0.002)
    B("VentsInsert", (0.06, 0.55, 0.14), 10.0, 0.95, x=-0.09, mat="paint_red", bev=0.0)
    B("VentsInsert2", (0.06, 0.55, 0.14), 10.0, 0.95, x=0.09, mat="paint_red", bev=0.0)

    # ---- hammer: wide checkered spur
    hm = S("Hammer", [(-0.15, -0.30), (0.35, -0.30), (0.45, 0.20, 0.08), (0.30, 0.62, 0.10), (-0.20, 0.95, 0.12), (-0.52, 0.98, 0.10), (-0.56, 0.80, 0.10), (-0.25, 0.55, 0.08)], 0.34, mat="steel", bev=0.004)
    cut(hm, join([B("t", (0.5, 0.05, 0.14), -0.50 + i * 0.08, 1.00) for i in range(4)]))

    # ---- grip: finger-grooved rubber, covers the tang, pebbled
    zs = (-0.95, -1.30, -1.70, -2.10, -2.50, -2.90, -3.30, -3.70, -4.10, -4.50, -4.75)
    front = [(-0.95, 1.55), (-1.30, 1.60), (-1.70, 1.42), (-2.10, 1.52), (-2.50, 1.32), (-2.90, 1.42), (-3.30, 1.20), (-3.70, 1.26), (-4.10, 1.02), (-4.50, 0.96), (-4.75, 0.90)]
    rear = [(-0.95, -0.20), (-1.6, -0.55), (-2.4, -0.95), (-3.4, -1.30), (-4.3, -1.55), (-4.75, -1.62)]
    hw = [(-0.95, 0.52), (-1.8, 0.62), (-3.0, 0.68), (-4.2, 0.64), (-4.75, 0.58)]
    loft_plan("Grip", c, _grip_sections(k, zs, front, rear, hw, 0.34, 0.44), n=8, mat=GRIP, bev=0.006)
    loft_plan("GripBase", c, _grip_sections(k, (-4.74, -4.92, -5.02), [(-4.74, 0.90), (-5.02, 0.78)], [(-4.74, -1.62), (-5.02, -1.50)], [(-4.74, 0.58), (-5.02, 0.50)], 0.30, 0.38), n=6, mat=GRIP, bev=0.004)

    marker("Handle", c, (0, 0, 0)); marker("End", c, (0, k.Y(10.46), k.Zc(0.0)), 0.05)
    groups = {"Steel": ["Steel"], "Rail": ["Rail"], "Cylinder": ["Cylinder"], "Hammer": ["Hammer"], "Grip": ["Grip"], "Vents": ["Vents"],
              "Dark": ["Dark"], "Handle": ["Handle"], "End": ["End"]}
    if finish: return finish_hq(c, groups, "Magnum.fbx", size=size, bake=bake)
    return _report(c)


# ---------------------------------------------------------------- Judge (.410 / .45 Colt 5-shot, 3" barrel, matte stainless, ribbed rubber grip)
def build_judge(finish=False, bake=True, size=2048):
    c = coll("Judge", W); clear_coll(c)
    k = _kit(c, GX=0.45, GZ=-2.75)
    S, F, L, RV, VL, B, PIN, radial = k.S, k.F, k.L, k.RV, k.VL, k.B, k.PIN, k.radial
    ST = "satin"; CZ = -0.05

    # ---- frame: a long cylinder window for the 2.5" chambers, rounded top strap, no rail
    fr = S("Steel", [(0.0, -0.95, 0.20), (0.0, 0.55, 0.15), (0.45, 0.98, 0.12), (4.70, 0.98, 0.08), (4.70, -1.00, 0.10), (1.70, -1.00), (1.60, -1.05), (0.55, -1.05, 0.15), (0.30, -1.50, 0.20)], 0.84, mat=ST, bev=0.004)
    both(fr, F("t", [(-0.42, -2.2), (0.42, -2.2), (0.42, 1.00, 0.26), (-0.42, 1.00, 0.26)], -0.5, 5.0))
    cut(fr, B("t", (2.0, 2.45, 1.80), 2.45, CZ))                                             # cylinder window
    cut(fr, L("t", [(4.3, 0.33), (4.9, 0.33)]))
    rs = S("SteelRearSight", [(0.45, 0.94), (1.15, 0.94), (1.15, 1.18, 0.04), (0.55, 1.18, 0.04), (0.45, 1.04)], 0.60, mat=ST, bev=0.002)
    cut(rs, B("t", (0.12, 0.5, 0.2), 0.80, 1.20))
    S("SteelLatch", [(0.35, -0.12), (1.20, -0.12, 0.05), (1.25, 0.18, 0.08), (0.45, 0.24, 0.08)], 0.10, x=0.47, mat=ST, bev=0.002)
    for X, Z in ((0.75, -0.70), (4.25, -0.70)): PIN("SteelScrew", 0.09, 0.88, X, Z, mat="steel", segs=12)
    tg = S("SteelGuard", [(1.70, -0.95), (3.65, -0.95), (3.65, -1.55, 0.12), (3.25, -2.05, 0.35), (2.10, -2.05, 0.30), (1.70, -1.65, 0.18)], 0.42, mat=ST, bev=0.004)
    cut(tg, S("t", [(1.95, -0.90), (3.42, -0.90), (3.42, -1.50, 0.10), (3.12, -1.83, 0.22), (2.28, -1.83, 0.22), (1.95, -1.55, 0.15)], 1.0))
    S("SteelTrigger", [(2.50, -0.95), (2.80, -0.95), (2.87, -1.25, 0.08), (2.95, -1.58, 0.10), (2.85, -1.66, 0.04), (2.70, -1.54, 0.08), (2.59, -1.25, 0.10)], 0.26, mat="steel", bev=0.003)

    # ---- cylinder: 5 long chambers, 5 flutes, rear ratchet
    cy = L("Cylinder", [(1.45, 0.72), (1.53, 0.80), (3.55, 0.80), (3.65, 0.72)], Z=CZ, mat=ST, segs=48, bev=0.002)
    cut(cy, join(_cyl_flutes(k, c, 1.85, 3.30, CZ, 5, 0.88, 0.14, 0.40)))
    cut(cy, join([radial(L("t", [(1.35, 0.235), (3.8, 0.235)], Z=CZ), a, 0.50, CZ) for a in range(0, 360, 72)]))
    cut(cy, L("t", [(1.35, 0.24), (1.55, 0.24)], Z=CZ))
    L("CylinderStar", [(1.46, 0.20), (1.54, 0.20)], Z=CZ, mat="steel", segs=10)
    for a in range(0, 360, 72):
        b = B("CylinderBrass", (0.40, 0.06, 0.40), 1.47, CZ, mat="brass", bev=0.0)
        radial(b, a, 0.50, CZ)
    L("CylinderPin", [(1.0, 0.11), (4.5, 0.11)], Z=CZ, mat="steel", segs=14)
    L("SteelEjector", [(3.60, 0.15), (6.60, 0.15)], Z=CZ - 0.72, mat="steel", segs=16)

    # ---- barrel: 3" round barrel with a half-length ejector shroud, fibre-optic front sight
    RV("SteelBarrel", [(4.6, 0.215), (4.6, 0.44), (7.60, 0.44), (7.60, 0.215)], mat=ST, segs=36)
    L("DarkBore", [(7.45, 0.214), (7.62, 0.214)], mat="dark", bev=0.0, segs=24)
    sh = S("SteelShroud", [(4.70, -1.15, 0.10), (6.75, -1.15, 0.22), (6.75, -0.10), (4.70, -0.10)], 0.70, mat=ST, bev=0.004)
    both(sh, F("t", [(-0.35, -1.25), (0.35, -1.25), (0.35, -0.3, 0.3), (-0.35, -0.3, 0.3)], 4.5, 7.0))
    cut(sh, L("t", [(4.5, 0.46), (7.0, 0.46)]))
    cut(sh, L("t", [(6.0, 0.17), (7.0, 0.17)], Z=CZ - 0.72))
    S("SteelFrontSight", [(6.95, 0.40), (7.55, 0.40), (7.55, 0.78, 0.04), (7.20, 0.86, 0.04), (6.95, 0.50)], 0.16, mat=ST, bev=0.002)
    L("FiberRod", [(7.05, 0.05), (7.50, 0.05)], Z=0.70, mat="paint_red", segs=12, bev=0.0)
    cut(c.objects["SteelFrontSight"], L("t", [(7.0, 0.055), (7.55, 0.055)], Z=0.70))

    # ---- hammer: short checkered spur
    hm = S("Hammer", [(-0.15, -0.25), (0.35, -0.25), (0.42, 0.20, 0.08), (0.28, 0.58, 0.10), (-0.15, 0.86, 0.12), (-0.45, 0.88, 0.10), (-0.48, 0.72, 0.10), (-0.22, 0.50, 0.08)], 0.32, mat="steel", bev=0.004)
    cut(hm, join([B("t", (0.5, 0.05, 0.14), -0.42 + i * 0.08, 0.90) for i in range(4)]))

    # ---- grip: "ribber" rubber grip, horizontal ribs cut across it
    zs = (-0.90, -1.30, -1.80, -2.30, -2.80, -3.30, -3.80, -4.20, -4.45)
    front = [(-0.90, 1.45), (-1.6, 1.42), (-2.4, 1.25), (-3.2, 1.08), (-4.0, 0.95), (-4.45, 0.88)]
    rear = [(-0.90, -0.15), (-1.6, -0.50), (-2.4, -0.85), (-3.3, -1.15), (-4.1, -1.38), (-4.45, -1.45)]
    hw = [(-0.90, 0.50), (-1.8, 0.60), (-3.0, 0.66), (-4.0, 0.62), (-4.45, 0.56)]
    gr = loft_plan("Grip", c, _grip_sections(k, zs, front, rear, hw, 0.34, 0.44), n=8, mat="rubber", bev=0.005)
    ribs = []
    for i in range(11):   # shallow side grooves only (a through-cut would slice the grip into slabs)
        Z = -1.45 - i * 0.26
        for sx in (1, -1): ribs.append(B("t", (0.14, 3.2, 0.07), 0.4, Z, x=sx * (k.lin(hw, Z) - 0.01)))
    cut(gr, join(ribs))
    loft_plan("GripBase", c, _grip_sections(k, (-4.44, -4.62, -4.72), [(-4.44, 0.88), (-4.72, 0.76)], [(-4.44, -1.45), (-4.72, -1.33)], [(-4.44, 0.56), (-4.72, 0.48)], 0.30, 0.38), n=6, mat="rubber", bev=0.004)

    marker("Handle", c, (0, 0, 0)); marker("End", c, (0, k.Y(7.62), k.Zc(0.0)), 0.05)
    groups = {"Steel": ["Steel"], "Cylinder": ["Cylinder"], "Hammer": ["Hammer"], "Grip": ["Grip"], "Fiber": ["Fiber"],
              "Dark": ["Dark"], "Handle": ["Handle"], "End": ["End"]}
    if finish: return finish_hq(c, groups, "Judge.fbx", size=size, bake=bake)
    return _report(c)


# ---------------------------------------------------------------- 9mm SMG (tubular upper, polymer lower, folding strut stock, 30-round stick mag)
# X forward of the receiver's rear cap, Z above the bore. Handle = pistol grip centre.
def build_smg(finish=False, bake=True, size=2048):
    c = coll("SMG", W); clear_coll(c)
    k = _kit(c, GX=2.4, GZ=-3.1)
    S, F, L, RV, VL, B, PIN, radial = k.S, k.F, k.L, k.RV, k.VL, k.B, k.PIN, k.radial
    POLY = M("polymer"); GRIP = M("polymer", checker=24.0)

    # ---- upper receiver: steel tube, rear cap, flat-top rail, ejection port (right), cocking slot (left)
    up = RV("SteelTube", [(0.3, 0.60), (0.3, 0.76), (9.2, 0.76), (9.2, 0.60)], mat="parker", segs=40)
    cut(up, B("t", (0.60, 1.60, 0.70), 4.30, 0.15, x=-0.65))                                 # ejection port
    cut(up, B("t", (0.30, 3.20, 0.20), 3.40, 0.50, x=0.70))                                  # cocking handle slot
    L("SteelCap", [(-0.35, 0.55), (-0.10, 0.78), (0.35, 0.78)], mat="parker", segs=40)
    PIN("SteelCapLoop", 0.18, 0.08, -0.25, -0.55, mat="steel", segs=16)
    cut(c.objects["SteelCapLoop"], PIN("t", 0.10, 0.2, -0.25, -0.55))
    rl = S("SteelRail", [(1.0, 0.72), (8.6, 0.72), (8.6, 1.02, 0.03), (1.0, 1.02, 0.03)], 0.82, mat="anodized", bev=0.003, n=2)
    cut(rl, join([B("t", (1.0, 0.20, 0.20), 1.25 + i * 0.394, 1.02) for i in range(18)]))
    rl["bevsegs"] = 1
    # sights: rear aperture block, hooded front post
    rs = S("SteelRearSight", [(0.55, 1.00), (1.45, 1.00), (1.45, 1.40, 0.06), (0.65, 1.40, 0.06), (0.55, 1.20)], 0.80, mat="parker", bev=0.003)
    cut(rs, L("t", [(0.3, 0.07), (1.7, 0.07)], Z=1.28))
    fs = RV("SteelFrontHood", [(8.3, 0.36), (8.3, 0.44), (8.9, 0.44), (8.9, 0.36)], Z=1.32, mat="parker", segs=24)
    cut(fs, B("t", (1.2, 0.8, 0.5), 8.6, 1.00))
    B("SteelFrontPost", (0.06, 0.30, 0.36), 8.6, 1.14, mat="parker", bev=0.001)
    B("SteelFrontBase", (0.5, 0.60, 0.28), 8.6, 0.90, mat="parker", bev=0.002)

    # ---- bolt: seen in the port, the charging handle on the left
    bt = L("Bolt", [(1.6, 0.58), (5.4, 0.58)], mat="parker", segs=28)
    cut(bt, B("t", (1.4, 1.6, 0.4), 4.5, 0.6, x=-0.6))
    B("BoltHandle", (0.60, 0.40, 0.24), 2.60, 0.56, x=0.95, mat="parker", bev=0.003)
    PIN("BoltKnob", 0.22, 0.30, 2.60, 0.56, x=1.30, mat="rubber", segs=16)

    # ---- lower: polymer trigger housing, magwell ahead of the guard, pistol grip
    lo = S("Polymer", [(1.6, -0.55, 0.10), (7.6, -0.55, 0.10), (7.6, -1.55, 0.15), (6.3, -1.55), (6.3, -2.30, 0.10), (5.0, -2.30, 0.10), (5.0, -1.55), (1.6, -1.55, 0.15)], 1.30, mat=POLY, bev=0.005)
    both(lo, F("t", [(-0.65, -2.5), (0.65, -2.5), (0.65, -0.3, 0.18), (-0.65, -0.3, 0.18)], 1.0, 8.0))
    cut(lo, S("t", [(5.25, -1.0), (6.05, -1.0), (6.05, -2.6), (5.25, -2.6)], 0.92))             # magwell opening
    tg = S("PolymerGuard", [(2.70, -1.50), (5.05, -1.50), (5.05, -2.15, 0.10), (4.80, -2.55, 0.25), (2.95, -2.55, 0.25), (2.70, -2.15, 0.12)], 0.44, mat=POLY, bev=0.004)
    cut(tg, S("t", [(2.95, -1.40), (4.80, -1.40), (4.80, -2.10, 0.08), (4.58, -2.30, 0.18), (3.15, -2.30, 0.18), (2.95, -2.10, 0.10)], 1.0))
    S("SteelTrigger", [(3.45, -1.45), (3.75, -1.45), (3.82, -1.75, 0.08), (3.88, -2.05, 0.10), (3.78, -2.12, 0.04), (3.64, -2.00, 0.08), (3.53, -1.75, 0.10)], 0.24, mat="parker", bev=0.003)
    S("SteelSelector", [(2.00, -0.95, 0.05), (2.95, -0.88, 0.05), (3.00, -1.05, 0.05), (2.00, -1.15, 0.05)], 0.08, x=0.70, mat="parker", bev=0.002)
    PIN("SteelSelBase", 0.22, 0.06, 2.05, -1.05, x=0.67, mat="parker")
    PIN("PolymerMagRel", 0.20, 0.12, 4.85, -1.95, x=-0.68, mat=POLY)
    zs = (-1.50, -1.90, -2.40, -2.90, -3.40, -3.90, -4.40, -4.80, -5.00)
    front = [(-1.50, 3.45), (-2.4, 3.25), (-3.4, 2.90), (-4.4, 2.55), (-5.0, 2.35)]
    rear = [(-1.50, 1.45), (-2.2, 1.10), (-3.2, 0.75), (-4.2, 0.45), (-5.0, 0.30)]
    hw = [(-1.50, 0.58), (-2.5, 0.64), (-3.6, 0.66), (-4.6, 0.62), (-5.0, 0.56)]
    loft_plan("Grip", c, _grip_sections(k, zs, front, rear, hw, 0.30, 0.42), n=8, mat=GRIP, bev=0.006)
    loft_plan("GripCap", c, _grip_sections(k, (-4.98, -5.18, -5.28), [(-4.98, 2.36), (-5.28, 2.26)], [(-4.98, 0.30), (-5.28, 0.40)], [(-4.98, 0.56), (-5.28, 0.50)], 0.26, 0.34), n=6, mat=POLY, bev=0.004)

    # ---- magazine: 30-round stick, slight forward lean, witness holes, floorplate
    def mz(Z): return 0.08 * (-2.3 - Z) / 6.0
    msecs = [(k.Zc(Z), k.Y(6.0 + mz(Z)), k.Y(5.3 + mz(Z)), k.u(0.44), k.u(0.10), k.u(0.10)) for Z in (-2.3, -3.5, -4.7, -5.9, -7.1, -8.2)]
    mg = loft_plan("Mag", c, msecs, n=4, mat="parker", bev=0.003)
    cut(mg, join([B("t", (1.2, 0.08, 0.08), 5.65 + mz(Z), Z) for Z in (-3.6, -4.6, -5.6, -6.6, -7.6)]))
    s1 = mz(-8.2)
    loft_plan("MagFloor", c, [(k.Zc(-8.15), k.Y(6.06 + s1), k.Y(5.24 + s1), k.u(0.48), k.u(0.10), k.u(0.10)), (k.Zc(-8.45), k.Y(6.06 + s1), k.Y(5.24 + s1), k.u(0.48), k.u(0.10), k.u(0.10)), (k.Zc(-8.6), k.Y(5.98 + s1), k.Y(5.32 + s1), k.u(0.44), k.u(0.08), k.u(0.08))], n=4, mat="polymer_mag", bev=0.003)

    # ---- handguard: ribbed polymer sleeve over the front of the tube, vertical foregrip
    hg = RV("PolymerGuard2", [(6.4, 0.77), (6.4, 0.98), (9.0, 0.98), (9.0, 0.77)], mat=POLY, segs=40)
    cut(hg, join([radial(B("t", (0.14, 3.0, 0.20), 7.7, 0.0), a, 0.98, 0.0) for a in range(15, 360, 30) if not (75 <= a <= 105)]))
    fg = S("PolymerFore", [(7.0, -0.90, 0.10), (7.95, -0.90, 0.10), (7.80, -2.00, 0.20), (7.95, -3.00, 0.35), (7.10, -3.05, 0.35), (7.15, -2.00, 0.20)], 0.95, mat=POLY, bev=0.005)
    both(fg, F("t", [(-0.47, -3.2), (0.47, -3.2), (0.47, -0.8, 0.22), (-0.47, -0.8, 0.22)], 6.8, 8.2))
    cut(fg, join([B("t", (0.14, 0.08, 1.1), X, -2.35, x=sx * 0.46) for sx in (1, -1) for X in (7.25, 7.45, 7.65)]))   # vertical side grooves

    # ---- barrel and threaded muzzle
    RV("SteelBarrel", [(8.9, 0.18), (8.9, 0.34), (10.35, 0.34), (10.35, 0.18)], mat="parker", segs=28)
    mt = L("SteelThread", [(9.65, 0.355), (10.30, 0.355)], mat="parker", segs=28)
    cut(mt, join([L("t", [(9.70 + i * 0.12, 0.40), (9.76 + i * 0.12, 0.40)]) for i in range(5)]))
    L("DarkBore", [(10.2, 0.178), (10.37, 0.178)], mat="dark", bev=0.0, segs=20)

    # ---- stock: side-folding twin-strut stock, extended, with a polymer butt plate
    S("StockHinge", [(-0.60, -0.70, 0.10), (0.10, -0.70, 0.10), (0.10, 0.50, 0.10), (-0.60, 0.50, 0.10)], 0.90, mat="parker", bev=0.004)
    PIN("StockHingePin", 0.16, 1.0, -0.25, -0.10, mat="steel", segs=16)
    for Z in (0.30, -0.50): L("StockStrut", [(-0.55, 0.21), (-8.60, 0.21)], Z=Z, mat="parker", segs=20)
    for X in (-3.0, -6.0): B("StockBrace", (0.42, 0.30, 1.20), X, -0.10, mat="parker", bev=0.003)
    bp = S("StockPlate", [(-8.40, 1.10, 0.25), (-9.10, 1.20, 0.25), (-9.10, -1.90, 0.25), (-8.40, -1.80, 0.25)], 1.20, mat=POLY, bev=0.005)
    cut(bp, join([B("t", (2.0, 0.30, 0.07), -9.1, 0.80 - i * 0.36) for i in range(7)]))
    PIN("StockSwivel", 0.09, 0.10, -8.0, -0.95, mat="steel", segs=12)

    marker("Handle", c, (0, 0, 0)); marker("End", c, (0, k.Y(10.37), k.Zc(0.0)), 0.05)
    groups = {"Steel": ["Steel"], "Bolt": ["Bolt"], "Polymer": ["Polymer"], "Grip": ["Grip"], "Mag": ["Mag"], "Stock": ["Stock"],
              "Dark": ["Dark"], "Handle": ["Handle"], "End": ["End"]}
    if finish: return finish_hq(c, groups, "SMG.fbx", size=size, bake=bake)
    return _report(c)


# ---------------------------------------------------------------- bolt-action hunting rifle (walnut Monte Carlo stock, 22" barrel, 3-9x scope)
# X forward of the receiver's rear face, Z above the bore. Handle = the stock's wrist.
def build_rifle(finish=False, bake=True, size=2048):
    c = coll("HuntingRifle", W); clear_coll(c)
    k = _kit(c, GX=-2.6, GZ=-2.4)
    S, F, L, RV, VL, B, PIN, radial = k.S, k.F, k.L, k.RV, k.VL, k.B, k.PIN, k.radial

    # ---- receiver: round-top action with a flat bottom, ejection port, bolt raceway, recoil lug
    rc = L("SteelReceiver", [(0.0, 0.66), (8.6, 0.66)], mat="blued", segs=40)
    both(rc, F("t", [(-0.70, -0.55), (0.70, -0.55), (0.70, 0.75), (-0.70, 0.75)], -0.5, 9.0))
    cut(rc, B("t", (0.90, 2.80, 0.90), 3.40, 0.35, x=-0.55))                                  # ejection port, right
    cut(rc, L("t", [(-0.5, 0.43), (9.0, 0.43)]))                                                # bolt raceway
    B("SteelLug", (1.0, 0.30, 0.50), 8.2, -0.85, mat="blued", bev=0.002)
    for X in (1.2, 6.8): B("SteelBase", (0.80, 1.20, 0.26), X, 0.76, mat="blued", bev=0.003)     # scope bases
    # trigger guard and floorplate
    tg = S("SteelGuard", [(0.8, -1.60), (3.2, -1.60), (3.2, -2.30, 0.10), (2.95, -2.75, 0.30), (1.05, -2.75, 0.25), (0.8, -2.30, 0.12)], 0.46, mat="blued", bev=0.004)
    cut(tg, S("t", [(1.05, -1.55), (2.95, -1.55), (2.95, -2.25, 0.08), (2.72, -2.50, 0.18), (1.28, -2.50, 0.18), (1.05, -2.25, 0.10)], 1.0))
    S("SteelPlate", [(3.1, -1.65), (7.2, -1.65), (7.2, -1.90, 0.06), (3.1, -1.90, 0.06)], 0.95, mat="blued", bev=0.003)
    S("SteelTrigger", [(1.85, -1.60), (2.15, -1.60), (2.22, -1.90, 0.08), (2.28, -2.25, 0.10), (2.18, -2.32, 0.04), (2.04, -2.20, 0.08), (1.93, -1.90, 0.10)], 0.24, mat="steel", bev=0.003)
    S("SteelSafety", [(0.25, 0.30), (0.95, 0.30, 0.05), (1.00, 0.55, 0.06), (0.30, 0.55, 0.06)], 0.14, x=-0.40, mat="blued", bev=0.002)

    # ---- bolt: shroud at the rear, body in the raceway, a bent handle with a ball knob (right side)
    L("Bolt", [(-1.60, 0.30), (-1.45, 0.42), (-0.10, 0.42), (0.00, 0.40), (8.0, 0.40)], mat="stainless", segs=32)
    cut(c.objects["Bolt"], join([B("t", (0.9, 0.06, 0.3), 2.2 + i * 0.5, 0.42) for i in range(4)]))
    # handle: a short root out of the right side (-X), then a stem angled down 38 deg ending in a ball knob.
    # The stem is modelled about its own origin and then placed + rotated, so the rotation pivots at the root.
    k.PIN("BoltRoot", 0.24, 0.70, 2.85, 0.05, x=-0.75, mat="stainless", segs=20)
    u = k.u
    stem = lathe("BoltStem", c, [(0.0, u(0.20)), (u(-1.45), u(0.20)), (u(-1.55), u(0.13)), (u(-1.70), u(0.32)), (u(-2.00), u(0.42)), (u(-2.32), u(0.32)), (u(-2.48), u(0.08))], 24, x=0.0, z=0.0, axis="X", mat="stainless", bev=0.002)
    stem.location = (u(-1.0), k.Y(2.85), k.Zc(0.05))
    stem.rotation_euler = (0.0, math.radians(-38.0), 0.0)

    # ---- barrel: tapered sporter contour, crowned muzzle
    L("SteelBarrel", [(8.6, 0.50), (10.5, 0.50), (11.0, 0.42), (22.0, 0.36), (30.5, 0.30)], mat="blued", segs=36)
    RV("SteelCrown", [(30.45, 0.15), (30.45, 0.30), (30.62, 0.26), (30.62, 0.15)], mat="blued", segs=36)
    L("DarkBore", [(30.5, 0.148), (30.64, 0.148)], mat="dark", bev=0.0, segs=20)

    # ---- stock: Monte Carlo walnut, lofted along the bore; barrel channel cut; checkered wrist and forend
    st = [21.5, 20.5, 19.0, 17.0, 15.0, 13.0, 11.0, 9.5, 8.6, 7.5, 6.0, 4.0, 2.0, 0.8, 0.0, -0.6, -1.2, -1.8, -2.4, -3.0, -3.6, -4.2, -4.8, -5.4, -6.2, -7.2, -8.4, -9.6, -10.8, -12.0, -12.8]
    top = [(21.5, -0.25), (19.0, -0.30), (9.0, -0.38), (8.6, -0.45), (0.0, -0.60), (-0.6, -0.55), (-1.8, -0.35), (-3.0, -0.10), (-5.0, 0.15), (-7.0, 0.25), (-8.0, 0.22), (-12.8, 0.05)]
    bot = [(21.5, -1.25), (19.0, -1.45), (12.0, -1.70), (8.6, -1.80), (3.0, -1.70), (0.8, -1.95), (0.0, -2.30), (-0.6, -2.75), (-1.2, -3.20), (-1.8, -3.60), (-2.4, -3.90), (-3.0, -4.05), (-3.6, -4.05), (-4.2, -3.90), (-4.8, -3.75), (-5.4, -3.75), (-6.2, -3.95), (-7.2, -4.30), (-8.4, -4.70), (-9.6, -5.10), (-10.8, -5.45), (-12.0, -5.75), (-12.8, -5.90)]
    hw = [(21.5, 0.55), (19.0, 0.72), (12.0, 0.80), (8.6, 0.84), (3.0, 0.86), (0.0, 0.80), (-1.8, 0.70), (-3.6, 0.66), (-5.4, 0.72), (-8.0, 0.80), (-12.8, 0.80)]
    stock = k.loft_x("Wood", st, top, bot, hw, rad=0.42, mat="walnut", bev=0.005, n=5)
    cut(stock, L("t", [(8.0, 0.56), (23.0, 0.56)]))                                           # barrel channel
    cut(stock, L("t", [(-0.5, 0.70), (8.8, 0.70)]))                                            # action inletting
    cut(stock, B("t", (2.0, 7.0, 0.5), 4.0, -1.55))                                            # floorplate recess
    # cheekpiece: a raised pad on the left side (+X) of the butt
    cp = S("WoodCheek", [(-4.2, 0.10, 0.4), (-10.8, 0.05, 0.6), (-10.8, -2.60, 0.8), (-4.6, -2.00, 0.8)], 0.30, x=0.78, mat="walnut", bev=0.006)
    # checkering panels as thin shells pressed onto the wrist and forend
    CHK = M("walnut", checker=30.0)
    for sx in (1, -1):
        S("WoodChkWrist", [(-1.2, -1.2, 0.3), (-4.0, -1.5, 0.3), (-4.4, -3.4, 0.3), (-1.4, -2.8, 0.3)], 0.06, x=sx * k.lin(hw, -2.8), mat=CHK, bev=0.001)
        S("WoodChkFore", [(11.0, -0.6, 0.3), (18.0, -0.5, 0.3), (18.0, -1.25, 0.3), (11.0, -1.40, 0.3)], 0.06, x=sx * k.lin(hw, 14.5), mat=CHK, bev=0.001)
    # recoil pad, swivel studs, grip cap
    pad = k.loft_x("Rubber", [-12.75, -13.3, -13.65, -13.75], [(-12.75, 0.05), (-13.75, -0.05)], [(-12.75, -5.90), (-13.75, -5.80)], [(-12.75, 0.80), (-13.3, 0.82), (-13.75, 0.74)], rad=0.42, mat="rubber", bev=0.003)
    cut(pad, join([B("t", (2.0, 0.30, 0.08), -13.7, -0.6 - i * 0.42) for i in range(12)]))
    PIN("SteelStudF", 0.10, 0.14, 17.0, -1.62, mat="steel", segs=12)
    PIN("SteelStudR", 0.10, 0.14, -10.0, -5.30, mat="steel", segs=12)
    B("SteelGripCap", (0.90, 0.60, 0.08), -3.3, -4.08, mat="blued", bev=0.002)

    # ---- scope: 1" tube, objective bell, ocular, turrets, rings; lenses as their own group
    SZ = 1.75
    L("Scope", [(-2.2, 0.72), (-1.9, 0.78), (-0.2, 0.78), (0.3, 0.52), (7.0, 0.52), (8.2, 0.98), (11.3, 0.98), (11.5, 0.90)], Z=SZ, mat="anodized", segs=40)
    cut(c.objects["Scope"], L("t", [(10.6, 0.86), (11.6, 0.86)], Z=SZ))
    cut(c.objects["Scope"], L("t", [(-2.4, 0.62), (-1.9, 0.62)], Z=SZ))
    tt = VL("ScopeTurretT", [(SZ, 0.46), (SZ + 0.90, 0.46), (SZ + 0.95, 0.40)], 3.6, mat="anodized", segs=24)
    cut(tt, join([revolve("t", c, [(k.Zc(SZ + z0), k.u(0.40)), (k.Zc(SZ + z0), k.u(0.55)), (k.Zc(SZ + z0 + 0.06), k.u(0.55)), (k.Zc(SZ + z0 + 0.06), k.u(0.40))], 24, x=0.0, z=k.Y(3.6), axis="Z") for z0 in (0.45, 0.60, 0.75)]))
    ts = PIN("ScopeTurretS", 0.46, 0.95, 3.6, SZ, x=-0.45, mat="anodized", segs=24)
    cut(ts, join([revolve("t", c, [(k.u(x0), k.u(0.40)), (k.u(x0), k.u(0.55)), (k.u(x0 - 0.06), k.u(0.55)), (k.u(x0 - 0.06), k.u(0.40))], 24, x=k.Y(3.6), z=k.Zc(SZ), axis="X") for x0 in (-0.50, -0.65, -0.80)]))
    L("ScopePower", [(-0.15, 0.82), (0.45, 0.82)], Z=SZ, mat="anodized", segs=32)
    for X in (1.2, 6.8):
        rg = RV("ScopeRing", [(X - 0.42, 0.52), (X - 0.42, 0.68), (X + 0.42, 0.68), (X + 0.42, 0.52)], Z=SZ, mat="anodized", segs=32)
        B("ScopeRingFoot", (0.90, 0.84, 0.75), X, 1.25, mat="anodized", bev=0.003)
        for sx in (1, -1): PIN("ScopeRingScrew", 0.07, 0.10, X, SZ + 0.2, x=sx * 0.62, mat="steel", segs=10)
    L("LensObj", [(11.45, 0.85), (11.48, 0.85)], Z=SZ, mat="glass_dark", bev=0.0, segs=32)
    L("LensOc", [(-2.18, 0.60), (-2.15, 0.60)], Z=SZ, mat="glass_dark", bev=0.0, segs=32)

    marker("Handle", c, (0, 0, 0)); marker("End", c, (0, k.Y(30.64), k.Zc(0.0)), 0.05)
    groups = {"Steel": ["Steel"], "Bolt": ["Bolt"], "Wood": ["Wood"], "Rubber": ["Rubber"], "Scope": ["Scope"], "Lens": ["Lens"],
              "Dark": ["Dark"], "Handle": ["Handle"], "End": ["End"]}
    if finish: return finish_hq(c, groups, "HuntingRifle.fbx", size=size, bake=bake)
    return _report(c)


# ---------------------------------------------------------------- M4 v2 (Nov 16 2026)
# Alex: the in-game M4 "looks quite bad". The geometry is fine; the problem is that every surface bakes to
# near-black (anodized base 2.6% grey) and the box holo reads as a lump. v2 keeps the carbine, lightens the
# finishes with stronger edge wear, swaps the holo for a tube red-dot, ribs the stock and flares the magwell.
KINDS["anodized_lt"] = dict(base=(0.052, 0.054, 0.058), wear=(0.30, 0.31, 0.32), metal=0, rough=0.52, scratch=0.28, edge=0.9, patch=0.35)
KINDS["parker_lt"] = dict(base=(0.085, 0.088, 0.090), wear=(0.36, 0.37, 0.38), metal=1, rough=0.60, scratch=0.3, patch=0.4)
KINDS["polymer_fde"] = dict(base=(0.20, 0.15, 0.09), wear=(0.32, 0.26, 0.18), metal=0, rough=0.60, stipple=0.5, edge=0.5, patch=0.4)

def build_m4v2(finish=False, bake=True, size=2048):
    remap = {"anodized": "anodized_lt", "parker": "parker_lt", "polymer_tan": "polymer_grey", "polymer_mag": "polymer_fde", "polymer": "polymer_grey"}
    HT = HG["H"]                      # hq_tools' own namespace: _new() resolves string materials through its M
    origM = HT["M"]
    def M2(kind, checker=0.0, ribs=0.0): return origM(remap.get(kind, kind), checker, ribs)
    HG["M"] = M2; HT["M"] = M2
    try:
        HG["build_m4"](finish=False)
    finally:
        HG["M"] = origM; HT["M"] = origM
    c = bpy.data.collections["M4"]
    for o in list(c.objects):
        if o.name.startswith(("Optic", "Lens", "Reticle", "Handle", "End")): bpy.data.objects.remove(o, do_unlink=True)
    k = _kit(c, GX=0.70, GZ=-3.55)
    S, F, L, RV, VL, B, PIN, radial = k.S, k.F, k.L, k.RV, k.VL, k.B, k.PIN, k.radial
    AN = M2("anodized")
    # ---- tube red-dot on a riser: mount, 30 mm tube, objective bell, turrets, lenses, glowing dot
    OZ = 2.35
    S("OpticMount", [(2.60, 0.99), (5.40, 0.99), (5.40, 1.72, 0.08), (2.60, 1.72, 0.08)], 1.10, mat=AN, bev=0.004)
    cut(c.objects["OpticMount"], join([B("t", (1.5, 0.30, 0.5), X, 1.36) for X in (3.10, 3.70, 4.30, 4.90)]))
    for sx in (1, -1): B("OpticJaw", (0.14, 2.6, 0.32), 4.0, 0.88, x=sx * 0.50, mat=AN, bev=0.003)
    S("OpticQD", [(3.20, 0.80, 0.05), (4.80, 0.90, 0.06), (4.80, 1.06, 0.06), (3.20, 1.00, 0.05)], 0.08, x=0.61, mat=AN, bev=0.002)
    tb = L("OpticTube", [(2.30, 0.66), (2.45, 0.78), (3.05, 0.78), (3.15, 0.62), (4.90, 0.62), (5.05, 0.80), (6.30, 0.80), (6.40, 0.72)], Z=OZ, mat=AN, segs=40)
    cut(tb, L("t", [(2.1, 0.54), (6.6, 0.54)], Z=OZ))
    for X in (3.35, 4.65): RV("OpticRing", [(X - 0.35, 0.60), (X - 0.35, 0.70), (X + 0.35, 0.70), (X + 0.35, 0.60)], Z=OZ, mat=AN, segs=32)
    for X in (3.35, 4.65): B("OpticRingFoot", (0.90, 0.70, 0.60), X, 1.95, mat=AN, bev=0.003)
    tt = VL("OpticTurretT", [(OZ + 0.5, 0.36), (OZ + 1.05, 0.36), (OZ + 1.10, 0.30)], 4.0, mat=AN, segs=20)
    cut(tt, join([revolve("t", c, [(k.Zc(OZ + z0), k.u(0.30)), (k.Zc(OZ + z0), k.u(0.45)), (k.Zc(OZ + z0 + 0.06), k.u(0.45)), (k.Zc(OZ + z0 + 0.06), k.u(0.30))], 20, x=0.0, z=k.Y(4.0), axis="Z") for z0 in (0.70, 0.85, 1.00)]))
    PIN("OpticTurretS", 0.36, 0.60, 4.0, OZ, x=-0.75, mat=AN, segs=20)
    PIN("OpticBattery", 0.30, 0.50, 3.0, OZ, x=0.75, mat=AN, segs=20)
    L("LensObj", [(6.28, 0.55), (6.31, 0.55)], Z=OZ, mat="glass_dark", bev=0.0, segs=32)
    L("LensOc", [(2.36, 0.56), (2.39, 0.56)], Z=OZ, mat="glass_dark", bev=0.0, segs=32)
    L("Reticle", [(2.42, 0.045), (2.45, 0.045)], Z=OZ, mat="paint_red", bev=0.0, segs=12)
    # ---- stock ribs (grip texture) and a QD cup; magwell flare lines; brass deflector edge
    st = c.objects.get("Stock")
    if st: cut(st, join([B("t", (0.06, 0.09, 1.6), X, -1.85, x=sx * 0.72) for sx in (1, -1) for X in (-5.6, -5.95, -6.3, -6.65, -7.0, -7.35)]))
    lo = c.objects.get("RcvLower")
    if lo: cut(lo, join([B("t", (0.06, 1.6, 0.05), 6.3, Z, x=sx * 0.55) for sx in (1, -1) for Z in (-1.45, -1.75)]))
    marker("Handle", c, (0, 0, 0)); marker("End", c, (0, k.Y(24.97), k.Zc(0.0)), 0.05)
    groups = {"Receiver": ["Rcv"], "Rail": ["Rail"], "Handguard": ["Hg"], "Barrel": ["Brl"], "Bolt": ["Bolt"], "Charge": ["Charge"],
              "Port": ["Port"], "Grip": ["Grip"], "Stock": ["Stock"], "Rubber": ["Rubber"], "Mag": ["Mag"], "Optic": ["Optic"],
              "Lens": ["Lens"], "Reticle": ["Reticle"], "Light": ["Light"], "LightLens": ["LightLens"], "Foregrip": ["AFG"],
              "Dark": ["Dark"], "Handle": ["Handle"], "End": ["End"]}
    if finish: return finish_hq(c, groups, "M4.fbx", size=size, bake=bake)
    return _report(c)
