
# hq_guns - high-detail weapon builders on hq_tools (Nov 11 2026)
import bpy, math
H = {}
exec(bpy.data.texts["hq_tools"].as_string(), H)
globals().update({k: v for k, v in H.items() if not k.startswith("__")})
W = bpy.data.collections["TLN_Weapons"]

def lerp(a, b, t): return a + (b - a) * t

def star(cy, cz, r_out, r_in, rot=90.0):
    pts = []
    for i in range(10):
        a = math.radians(rot + i * 36.0); r = r_out if i % 2 == 0 else r_in
        pts.append((cy + r * math.cos(a), cz + r * math.sin(a)))
    return pts

# ---------------------------------------------------------------- Marakov (PM-style 9x18 pistol)
def build_marakov(finish=False, bake=True, size=2048):
    c = coll("Marakov", W); clear_coll(c)
    ZB = 0.475                                   # bore axis
    # grip rake: front strap and backstrap as lines in the side view
    def fs(z): return lerp(-0.040, -0.215, (z + 0.34) / 0.60)
    def bs(z): return lerp(0.300, 0.105, (z + 0.34) / 0.60)

    # ---- slide: side silhouette intersected with a round-topped front section
    s = prism("Slide", c, rpoly([(0.30, 0.365), (0.30, 0.575, 0.03), (0.21, 0.602, 0.05), (-1.02, 0.602, 0.02), (-1.02, 0.42), (-0.965, 0.365, 0.02)]), 0.4, mat="blued", bev=0.003)
    both(s, prism_y("t", c, rpoly([(-0.083, 0.30), (0.083, 0.30), (0.083, 0.535, 0.012), (0.052, 0.604, 0.04), (-0.052, 0.604, 0.04), (-0.083, 0.535, 0.012)], 5), 0.5, -1.2))
    cut(s, lathe("t", c, [(-1.10, 0.056), (-0.80, 0.056)], 32, z=ZB))                       # muzzle opening
    cut(s, box("t", c, (0.135, 0.26, 0.16), (-0.056, -0.27, 0.57)))                           # ejection port (right side + top)
    serr = []
    for i in range(14):
        y0 = 0.055 + i * 0.0155
        o = [(y0, 0.388), (y0 + 0.0075, 0.388), (y0 + 0.0195, 0.568), (y0 + 0.012, 0.568)]
        for sx in (1, -1): serr.append(prism("t", c, o, 0.012, x=sx * 0.083))
    cut(s, join(serr))
    cut(s, box("t", c, (0.022, 0.5, 0.008), (0, -0.60, 0.602)))                              # sighting groove along the top
    rs = prism("SlideRearSight", c, rpoly([(0.275, 0.598), (0.275, 0.648, 0.006), (0.205, 0.648, 0.006), (0.185, 0.598)]), 0.078, mat="blued", bev=0.003)
    cut(rs, box("t", c, (0.024, 0.2, 0.05), (0, 0.23, 0.648)))
    prism("SlideFrontSight", c, rpoly([(-0.905, 0.598), (-0.912, 0.640, 0.004), (-0.960, 0.640, 0.004), (-0.990, 0.598)]), 0.022, mat="blued", bev=0.002)
    prism("SlideSafety", c, rpoly([(0.255, 0.498, 0.012), (0.255, 0.536, 0.012), (0.085, 0.548, 0.008), (0.062, 0.527, 0.008), (0.085, 0.506, 0.008)]), 0.016, x=0.091, mat="blued", bev=0.003)
    cylx("SlideSafetyPivot", c, 0.032, 0.02, 0.232, 0.517, x=0.092, mat="blued")
    box("SlideSafetyPad", c, (0.03, 0.045, 0.02), (0.097, 0.085, 0.54), mat="blued", bev=0.003)
    box("SlideExtractor", c, (0.008, 0.17, 0.024), (-0.0845, -0.055, 0.505), mat="steel", bev=0.002)
    lathe("BarrelHood", c, [(-0.405, 0.060), (-0.135, 0.060)], 32, z=ZB, mat="steel")
    revolve("BarrelTube", c, [(-1.058, 0.030), (-1.058, 0.046), (-1.050, 0.050), (-0.80, 0.050), (-0.80, 0.030)], 32, z=ZB, mat="steel")
    lathe("DarkBore", c, [(-0.96, 0.0305), (-0.80, 0.0305)], 24, z=ZB, mat="dark", bev=0)

    # ---- frame
    prism("SteelFrame", c, rpoly([(0.30, 0.365), (0.30, 0.30, 0.02), (0.16, 0.25, 0.03), (-0.60, 0.25, 0.015), (-0.665, 0.30, 0.02), (-0.665, 0.365)]), 0.160, mat="blued", bev=0.008)
    zs = (-0.34, -0.20, -0.05, 0.10, 0.27)
    loft_plan("SteelGripCore", c, [(z, fs(z), bs(z), 0.080, 0.035, 0.060) for z in zs], mat="blued", bev=0.008)
    g = prism("SteelGuard", c, rpoly([(-0.185, 0.275), (-0.200, 0.068, 0.06), (-0.500, 0.052, 0.10), (-0.580, 0.275)]), 0.074, mat="blued", bev=0.008)
    cut(g, prism("t", c, rpoly([(-0.236, 0.31), (-0.246, 0.104, 0.045), (-0.486, 0.092, 0.075), (-0.540, 0.31)]), 0.2))
    prism("SteelTrigger", c, rpoly([(-0.335, 0.262), (-0.298, 0.262), (-0.303, 0.165, 0.02), (-0.336, 0.108, 0.008), (-0.356, 0.117, 0.008), (-0.347, 0.172, 0.03)]), 0.042, mat="steel", bev=0.006)
    prism("SteelStop", c, rpoly([(-0.195, 0.332, 0.008), (-0.195, 0.360, 0.008), (-0.430, 0.360, 0.008), (-0.452, 0.346, 0.006), (-0.430, 0.330, 0.008)]), 0.014, x=0.086, mat="blued", bev=0.003)
    box("SteelStopPad", c, (0.026, 0.05, 0.022), (0.094, -0.215, 0.349), mat="blued", bev=0.003)
    for i, (y, z, r) in enumerate(((-0.565, 0.292, 0.020), (0.215, 0.312, 0.017), (-0.318, 0.282, 0.014))):
        cylx(f"SteelPin{i}", c, r, 0.166, y, z, mat="steel", bev=0.002)
    box("SteelCatch", c, (0.075, 0.05, 0.06), (0, 0.318, -0.340), mat="blued", bev=0.006)

    # ---- one-piece wraparound grip, checkered, with a star medallion
    zg = (-0.326, -0.20, -0.05, 0.10, 0.226)
    loft_plan("Grip", c, [(z, fs(z) + 0.078, bs(z) + 0.024, 0.101, 0.018, 0.088) for z in zg], n=8, mat=M("bakelite", checker=34.0), bev=0.010)
    for i, sx in enumerate((1, -1)):
        cylx(f"LogoDisc{i}", c, 0.060, 0.006, 0.092, -0.035, x=sx * 0.1015, segs=32, mat="bakelite", bev=0.002)
        prism(f"LogoStar{i}", c, star(0.092, -0.035, 0.044, 0.018), 0.006, x=sx * 0.1055, mat="bakelite", bev=0.0015)

    # ---- hammer, magazine
    prism("Hammer", c, rpoly([(0.300, 0.372), (0.362, 0.400, 0.02), (0.388, 0.500, 0.03), (0.362, 0.566, 0.03), (0.312, 0.552, 0.02), (0.303, 0.46, 0.02)]), 0.055, mat="blued", bev=0.006)
    zm = (-0.34, -0.10, 0.10, 0.225)
    loft_plan("MagBody", c, [(z, fs(z) + 0.032, bs(z) - 0.045, 0.058, 0.012, 0.012) for z in zm], n=3, mat="blued", bev=0.003)
    prism("MagBase", c, rpoly([(0.300, -0.336), (0.300, -0.374, 0.008), (-0.030, -0.374, 0.008), (-0.108, -0.394, 0.012), (-0.118, -0.376, 0.008), (-0.050, -0.336)]), 0.150, mat="blued", bev=0.006)
    lathe("MagCase", c, [(0.035, 0.0), (0.035, 0.030), (-0.085, 0.030), (-0.085, 0.0)], 20, z=0.238, mat="brass", bev=0.002)
    lathe("MagBullet", c, [(-0.082, 0.0), (-0.082, 0.0275), (-0.130, 0.0225), (-0.160, 0.012), (-0.171, 0.0)], 20, z=0.238, mat="copper", bev=0)

    marker("Handle", c, (0, 0, 0)); marker("End", c, (0, -1.06, ZB), 0.05)
    groups = {"Steel": ["Steel"], "Slide": ["Slide"], "Barrel": ["Barrel"], "Grip": ["Grip"], "Logo": ["Logo"], "Dark": ["Dark"], "Hammer": ["Hammer"], "Mag": ["Mag"], "Handle": ["Handle"], "End": ["End"]}
    if finish: return finish_hq(c, groups, "Marakov.fbx", size=size, bake=bake)
    return {"objects": len(c.objects), "tris": tris([o for o in c.objects if o.type == 'MESH'])}


# ---------------------------------------------------------------- M4A1 carbine (Nov 12 2026)
# Laid out in inches on a real AR-15 (X = inches forward of the lower
# receiver's rear face, Z = inches above the bore), then scaled by K to the
# Marakov's units so bevels, edge wear and texture scale match it.
# Handle = the pistol grip's centre. Muzzle toward -Y, the shooter's right is -X.
def build_m4(finish=False, bake=True, size=2048):
    c = coll("M4", W); clear_coll(c)
    K = 0.232; GX, GZ = 0.70, -3.55
    def u(v): return v * K
    def Y(X): return -(X - GX) * K
    def Zc(Z): return (Z - GZ) * K
    def _r(p): return (u(p[2]),) if len(p) > 2 else ()
    def side(pts): return [(Y(p[0]), Zc(p[1])) + _r(p) for p in pts]
    def front(pts): return [(u(p[0]), Zc(p[1])) + _r(p) for p in pts]
    def plan(pts): return [(u(p[0]), Y(p[1])) + _r(p) for p in pts]
    def S(name, pts, w, x=0.0, mat=None, bev=0.004, n=6):
        return prism(name, c, rpoly(side(pts), n), u(w), x=u(x), mat=mat, bev=bev)
    def F(name, pts, X0, X1, mat=None, bev=0.004, n=6):
        return prism_y(name, c, rpoly(front(pts), n), Y(X0), Y(X1), mat=mat, bev=bev)
    def L(name, prof, x=0.0, Z=0.0, mat=None, bev=0.003, segs=32):
        return lathe(name, c, [(Y(X), u(r)) for (X, r) in prof], segs, x=u(x), z=Zc(Z), mat=mat, bev=bev)
    def RV(name, loop, x=0.0, Z=0.0, mat=None, bev=0.003, segs=32):
        return revolve(name, c, [(Y(X), u(r)) for (X, r) in loop], segs, x=u(x), z=Zc(Z), mat=mat, bev=bev)
    def B(name, sz, X, Z, x=0.0, mat=None, bev=0.004):
        return box(name, c, (u(sz[0]), u(sz[1]), u(sz[2])), (u(x), Y(X), Zc(Z)), mat=mat, bev=bev)
    def PIN(name, r, w, X, Z, x=0.0, mat="steel", bev=0.002, segs=14):
        return cylx(name, c, u(r), u(w), Y(X), Zc(Z), x=u(x), segs=segs, mat=mat, bev=bev)
    def VCYL(name, r, Z0, Z1, X, x=0.0, segs=16):
        return lathe(name, c, [(Zc(Z0), u(r)), (Zc(Z1), u(r))], segs, x=u(x), z=Y(X), axis="Z", bev=0.0)
    def radial(o, a, R, cz, cx=0.0):
        o.location.x = u(cx + math.sin(math.radians(a)) * R)
        o.location.z = Zc(cz) + u(math.cos(math.radians(a)) * R)
        o.rotation_euler = (0.0, math.radians(a), 0.0)
        return o
    def slot(length, width, depth, X, a, R, cz, cx=0.0):
        hw, hl = u(width) / 2, u(length) / 2
        o = prism_z("t", c, rpoly([(-hw, -hl, hw), (hw, -hl, hw), (hw, hl, hw), (-hw, hl, hw)], 4), -u(depth) / 2, u(depth) / 2)
        o.location.y = Y(X)
        return radial(o, a, R, cz, cx)
    def octagon(ff, cz, r):
        Rv = ff / 2 / math.cos(math.radians(22.5))
        return [(Rv * math.sin(math.radians(22.5 + 45 * k)), cz + Rv * math.cos(math.radians(22.5 + 45 * k)), r) for k in range(8)]
    FDE = M("polymer_tan"); GRIPTEX = M("polymer_tan", checker=26.0)

    # ---- upper receiver: flat-top, ejection port, forward assist, deflector
    up = S("RcvUpper", [(0.0, -0.69), (7.2, -0.69), (7.2, 0.62), (0.0, 0.62)], 0.90, mat="anodized", bev=0.005, n=2)
    both(up, F("t", [(-0.45, -0.80), (0.45, -0.80), (0.45, 0.28, 0.06), (0.39, 0.62, 0.05), (-0.39, 0.62, 0.05), (-0.45, 0.28, 0.06)], -0.5, 7.6))
    cut(up, B("t", (0.62, 2.50, 0.72), 3.30, -0.04, x=-0.46))
    cut(up, B("t", (0.46, 0.70, 0.32), 0.15, 0.56))
    L("RcvFAHousing", [(0.45, 0.25), (1.55, 0.25), (1.95, 0.08)], x=-0.60, Z=0.10, mat="anodized", segs=24)
    B("RcvFAWeb", (0.24, 1.30, 0.36), 1.05, 0.10, x=-0.47, mat="anodized")
    fa = L("RcvFAButton", [(0.08, 0.27), (0.45, 0.27)], x=-0.60, Z=0.10, mat="anodized", segs=24, bev=0.002)
    cut(fa, join([radial(B("t", (0.07, 0.10, 0.20), 0.08, 0.10), a, 0.24, 0.10, -0.60) for a in range(0, 360, 30)]))
    S("RcvDeflector", [(1.50, -0.05), (2.02, -0.05), (2.02, 0.52, 0.04), (1.72, 0.52, 0.06)], 0.20, x=-0.53, mat="anodized")
    L("RcvBarrelNut", [(7.15, 0.60), (7.40, 0.60)], mat="anodized")
    # dust cover hanging open, bolt carrier visible in the port
    S("PortCover", [(2.05, -0.46), (4.55, -0.46), (4.55, -1.18, 0.06), (2.05, -1.18, 0.06)], 0.05, x=-0.505, mat="anodized", bev=0.002)
    B("PortCoverLock", (0.06, 0.25, 0.12), 4.25, -0.70, x=-0.54, mat="anodized", bev=0.002)
    L("PortHinge", [(1.95, 0.045), (4.65, 0.045)], x=-0.48, Z=-0.46, mat="steel", segs=12, bev=0.001)
    bc = L("BoltCarrier", [(1.95, 0.42), (4.20, 0.42)], mat="parker")
    cut(bc, join([B("t", (0.20, 0.05, 0.36), 2.35 + i * 0.12, 0.0, x=-0.42) for i in range(9)]))
    L("BoltHead", [(4.20, 0.30), (4.55, 0.30)], mat="parker", segs=24)
    # charging handle
    B("ChargeStem", (0.40, 0.72, 0.18), 0.20, 0.52, mat="anodized", bev=0.002)
    prism_z("ChargeHandle", c, rpoly(plan([(-0.20, 0.0), (0.20, 0.0), (0.20, -0.08), (0.78, -0.10, 0.06), (0.80, -0.36, 0.10), (0.25, -0.44, 0.10), (-0.25, -0.44, 0.10), (-0.80, -0.36, 0.10), (-0.78, -0.10, 0.06), (-0.20, -0.08)]), 6), Zc(0.47), Zc(0.64), mat="anodized", bev=0.003)
    B("ChargeLatch", (0.36, 0.26, 0.07), -0.24, 0.67, x=0.52, mat="anodized", bev=0.002)

    # ---- lower receiver: magwell, guard, trigger, pins, controls
    lo = S("RcvLower", [(0.0, -0.69), (8.05, -0.69), (8.30, -1.00, 0.18), (7.95, -1.45, 0.12), (7.70, -1.60, 0.05), (2.30, -1.60), (1.00, -1.60, 0.15), (0.0, -1.35, 0.30)], 0.90, mat="anodized", bev=0.005)
    fuse(lo, S("t", [(4.85, -1.30), (7.80, -1.30), (7.70, -2.95, 0.05), (7.83, -3.08, 0.03), (4.76, -3.08, 0.03), (4.90, -2.95)], 1.10, mat="anodized"))
    cut(lo, B("t", (0.92, 2.56, 2.0), 6.30, -2.55))
    def mwf(Z): return 7.80 + (Z + 1.30) * 0.0606
    cut(lo, join([B("t", (1.3, 0.12, 0.06), mwf(Z), Z) for Z in (-1.85, -2.05, -2.25, -2.45, -2.65)]))
    tg = S("RcvGuard", [(2.20, -1.55), (4.95, -1.55), (4.95, -2.00, 0.10), (4.55, -2.38, 0.25), (2.60, -2.38, 0.20), (2.20, -2.00, 0.15)], 0.42, mat="anodized")
    cut(tg, S("t", [(2.45, -1.40), (4.72, -1.40), (4.72, -1.95, 0.08), (4.45, -2.14, 0.18), (2.75, -2.14, 0.15), (2.45, -1.95, 0.10)], 1.0))
    S("RcvTrigger", [(2.62, -1.45), (2.90, -1.45), (2.98, -1.75, 0.08), (3.10, -2.05, 0.10), (3.02, -2.12, 0.04), (2.88, -2.02, 0.08), (2.72, -1.75, 0.10)], 0.22, mat="parker", bev=0.003)
    PIN("RcvPinHammer", 0.09, 0.96, 1.75, -1.00)
    PIN("RcvPinTrigger", 0.09, 0.96, 2.75, -1.12)
    PIN("RcvPinRear", 0.12, 0.96, 0.50, -0.98)
    PIN("RcvPinRearHead", 0.17, 0.06, 0.50, -0.98, x=0.49)
    PIN("RcvPinFront", 0.12, 0.96, 8.02, -1.05)
    PIN("RcvPinFrontHead", 0.17, 0.06, 8.02, -1.05, x=0.49)
    PIN("RcvSelBase", 0.24, 0.06, 1.95, -0.95, x=0.47, mat="anodized")
    S("RcvSelector", [(1.85, -0.86, 0.05), (2.95, -0.79, 0.05), (3.00, -0.95, 0.05), (1.85, -1.04, 0.05)], 0.07, x=0.52, mat="anodized", bev=0.002)
    S("RcvBoltCatch", [(4.52, -0.80), (4.88, -0.80), (4.88, -1.38, 0.05), (4.60, -1.45, 0.08)], 0.08, x=0.48, mat="anodized", bev=0.002)
    PIN("RcvMagRelease", 0.20, 0.10, 5.25, -1.12, x=-0.50, mat="anodized")
    S("RcvFence", [(5.55, -0.90), (5.72, -0.90), (5.72, -1.45), (5.55, -1.45)], 0.10, x=-0.49, mat="anodized", bev=0.002)

    # ---- buffer tube, castle nut, stock, butt pad
    L("RcvEndPlate", [(-0.02, 0.54), (-0.16, 0.54)], Z=-0.05, mat="anodized")
    PIN("RcvSlingQD", 0.12, 0.25, -0.09, -0.15, x=0.58, mat="steel")
    cn = L("RcvCastleNut", [(-0.16, 0.52), (-0.46, 0.52)], Z=-0.05, mat="parker")
    cut(cn, join([radial(B("t", (0.14, 0.34, 0.24), -0.31, -0.05), a, 0.52, -0.05) for a in range(0, 360, 45)]))
    L("RcvTube", [(-0.46, 0.50), (-7.30, 0.50)], Z=-0.05, mat="anodized")
    key = B("RcvTubeKey", (0.34, 6.6, 0.22), -3.90, -0.52, mat="anodized", bev=0.003)
    cut(key, join([VCYL("t", 0.07, -0.9, -0.2, X) for X in (-1.45, -1.85, -2.25, -2.65, -3.05, -3.45)]))
    st = S("Stock", [(-3.85, 0.60, 0.15), (-8.55, 0.85, 0.20), (-8.55, -3.60, 0.15), (-8.10, -3.62, 0.25), (-5.30, -1.05, 0.80), (-4.35, -0.76, 0.30), (-3.85, -0.70, 0.15)], 1.80, mat=FDE, bev=0.006)
    both(st, F("t", [(-0.74, 0.90, 0.42), (0.74, 0.90, 0.42), (0.68, -0.60, 0.20), (0.58, -3.70, 0.10), (-0.58, -3.70, 0.10), (-0.68, -0.60, 0.20)], -9.2, -3.5))
    cut(st, S("t", [(-7.935, -2.908, 0.1), (-7.135, -2.178, 0.1), (-6.965, -2.362, 0.1), (-7.765, -3.092, 0.1)], 3.0))
    for sx in (1, -1):
        cut(st, S("t", [(-5.20, -0.55, 0.15), (-8.05, -0.35, 0.15), (-8.05, -2.55, 0.30), (-6.20, -1.00, 0.40)], 0.30, x=sx * 0.71))
    S("StockLever", [(-4.20, -0.72, 0.05), (-5.60, -0.95, 0.08), (-5.60, -1.18, 0.08), (-4.20, -0.95, 0.06)], 0.30, mat="polymer", bev=0.003)
    bp = S("Rubber", [(-8.48, 0.90, 0.15), (-8.95, 0.90, 0.18), (-8.95, -3.64, 0.18), (-8.48, -3.64, 0.10)], 1.70, mat="rubber", bev=0.004)
    both(bp, F("t", [(-0.76, 0.95, 0.42), (0.76, 0.95, 0.42), (0.70, -0.60, 0.20), (0.62, -3.75, 0.12), (-0.62, -3.75, 0.12), (-0.70, -0.60, 0.20)], -9.2, -8.3))
    cut(bp, join([B("t", (2.0, 0.10, 0.07), -8.95, 0.62 - i * 0.36) for i in range(12)]))

    # ---- pistol grip (finger swell, palm swell, beavertail)
    def gf(t): return lerp(2.32, 0.75, t) + 0.12 * math.exp(-((t - 0.42) / 0.12) ** 2)
    def gr(t): return lerp(0.78, -1.05, t) - 0.10 * math.sin(math.pi * t)
    secs = []
    for t in (0.0, 0.12, 0.26, 0.40, 0.55, 0.70, 0.85, 0.96, 1.0):
        Z = lerp(-1.50, -5.65, t)
        hw = 0.50 + 0.07 * math.sin(math.pi * min(t, 0.95))
        f, r = gf(t), gr(t)
        if t >= 1.0: hw -= 0.05; f -= 0.05; r += 0.05
        secs.append((Zc(Z), Y(f), Y(r), u(hw), u(0.30), u(0.45)))
    loft_plan("Grip", c, secs, n=8, mat=GRIPTEX, bev=0.006)
    S("GripTail", [(1.00, -1.48), (0.12, -1.48, 0.10), (-0.05, -1.62, 0.10), (0.12, -1.80, 0.10), (0.85, -1.80)], 0.86, mat=GRIPTEX, bev=0.005)

    # ---- 30-round polymer magazine (curves forward), floorplate, grip ribs
    def ms(Z): return 1.05 * ((-1.40 - Z) / 6.0) ** 2
    msecs = []
    for Z in (-1.40, -2.60, -3.80, -5.00, -6.20, -7.10, -7.36):
        s = ms(Z)
        msecs.append((Zc(Z), Y(7.47 + s), Y(5.07 + s), u(0.44), u(0.22), u(0.12)))
    mg = loft_plan("Mag", c, msecs, n=6, mat="polymer_mag", bev=0.004)
    s1 = ms(-7.36)
    loft_plan("MagFloor", c, [(Zc(-7.30), Y(7.55 + s1), Y(5.00 + s1), u(0.50), u(0.25), u(0.14)), (Zc(-7.62), Y(7.62 + s1), Y(4.98 + s1), u(0.52), u(0.26), u(0.14)), (Zc(-7.78), Y(7.50 + s1), Y(5.06 + s1), u(0.48), u(0.20), u(0.12))], n=6, mat="polymer_mag", bev=0.004)
    cuts = []
    for sx in (1, -1):
        cuts.append(S("t", [(5.55 + ms(-4.1), -4.1), (6.95 + ms(-4.1), -4.1), (6.95 + ms(-6.3), -6.3), (5.55 + ms(-6.3), -6.3)], 0.06, x=sx * 0.44))
        for k in range(4):
            Z = -6.55 - k * 0.14
            cuts.append(B("t", (0.06, 2.0, 0.06), 6.27 + ms(Z), Z, x=sx * 0.44))
    cut(mg, join(cuts))

    # ---- free-float M-LOK handguard, continuous top rail, folding sights
    HC = -0.205
    hg = F("Hg", octagon(1.65, HC, 0.12), 7.30, 20.95, mat="anodized", bev=0.004)
    cut(hg, F("t", octagon(1.40, HC, 0.08), 7.0, 21.5))
    sl = []
    for a in (45, 90, 135, 180, 225, 270, 315):
        for j in range(7):
            sl.append(slot(1.26, 0.276, 0.6, 8.75 + j * 1.62, a, 0.825, HC))
    cut(hg, join(sl))
    hg["bevsegs"] = 1
    rp = [(-0.30, 0.60), (0.30, 0.60), (0.30, 0.68), (0.418, 0.80), (0.418, 0.88), (0.34, 0.99), (-0.34, 0.99), (-0.418, 0.88), (-0.418, 0.80), (-0.30, 0.68)]
    rl = F("Rail", rp, 0.02, 20.92, mat="anodized", bev=0.003, n=2)
    cut(rl, join([B("t", (1.0, 0.206, 0.20), 0.25 + j * 0.394, 0.99) for j in range(52)]))
    rl["bevsegs"] = 1
    S("RailBUISRear", [(0.10, 0.97), (1.20, 0.97), (1.20, 1.30, 0.08), (0.95, 1.42, 0.08), (0.15, 1.36, 0.08)], 0.95, mat="polymer", bev=0.004)
    B("RailBUISRearAp", (0.55, 0.55, 0.12), 0.70, 1.44, mat="polymer", bev=0.003)
    S("RailBUISFront", [(19.40, 0.97), (20.60, 0.97), (20.60, 1.25, 0.08), (19.62, 1.45, 0.10), (19.40, 1.30, 0.06)], 0.85, mat="polymer", bev=0.004)

    # ---- barrel, low-profile gas block, A2 birdcage
    L("BrlBarrel", [(7.0, 0.40), (14.60, 0.40), (14.70, 0.34), (22.75, 0.31)], mat="parker")
    L("BrlGasBlock", [(14.70, 0.50), (15.55, 0.50)], mat="parker")
    B("BrlGasTop", (0.45, 0.85, 0.32), 15.12, 0.48, mat="parker", bev=0.004)
    L("BrlGasTube", [(7.20, 0.09), (14.80, 0.09)], Z=0.55, mat="steel", segs=12, bev=0.0015)
    fh = RV("BrlFlash", [(22.70, 0.17), (22.70, 0.40), (22.92, 0.43), (24.80, 0.43), (24.95, 0.38), (24.95, 0.17)], mat="parker", segs=40)
    cut(fh, join([radial(B("t", (0.13, 1.45, 0.40), 23.95, 0.0), a, 0.33, 0.0) for a in (0, 60, -60, 120, -120)]))
    L("DarkBore", [(22.76, 0.165), (22.80, 0.165)], mat="dark", bev=0.0, segs=24)

    # ---- weapon light (right side) on an M-LOK mount
    LX, LZ = -1.38, -0.30
    prof = [(18.20, 0.34), (18.32, 0.40), (18.60, 0.40), (18.62, 0.37)]
    X = 18.62
    while X < 20.15:
        prof += [(X + 0.02, 0.34), (X + 0.10, 0.34), (X + 0.12, 0.37), (X + 0.22, 0.37)]
        X += 0.22
    prof += [(20.42, 0.38)]
    L("Light", prof, x=LX, Z=LZ, mat="anodized", segs=20, bev=0.0015)
    RV("LightHead", [(20.40, 0.30), (20.40, 0.39), (20.70, 0.52), (21.36, 0.52), (21.36, 0.45), (20.80, 0.40)], x=LX, Z=LZ, mat="anodized", segs=24)
    L("LightReflector", [(20.80, 0.08), (21.30, 0.44)], x=LX, Z=LZ, mat="stainless", bev=0.0, segs=24)
    L("LightLens", [(21.31, 0.45), (21.33, 0.45)], x=LX, Z=LZ, mat="glass_dark", bev=0.0, segs=24)
    L("LightTailCap", [(17.95, 0.20), (18.20, 0.28)], x=LX, Z=LZ, mat="rubber", segs=20)
    B("LightMount", (0.42, 1.20, 0.55), 19.60, LZ, x=-1.00, mat="anodized", bev=0.004)

    # ---- angled foregrip
    af = S("AFG", [(13.20, -0.98), (17.55, -0.98), (17.62, -1.25, 0.18), (17.10, -2.30, 0.35), (16.70, -2.22, 0.25), (13.20, -1.30, 0.20)], 1.05, mat=FDE, bev=0.006)
    both(af, F("t", [(-0.53, -0.90), (0.53, -0.90), (0.53, -1.60, 0.20), (0.30, -2.42, 0.25), (-0.30, -2.42, 0.25), (-0.53, -1.60, 0.20)], 13.0, 17.8))
    cut(af, join([B("t", (1.2, 0.09, 0.14), X, -1.30 - (X - 13.2) * 0.263) for X in (14.0, 14.6, 15.2, 15.8)]))

    # ---- holographic sight (EXPS-style) with QD mount
    OX0, OX1 = 2.55, 6.45
    S("OpticBase", [(OX0, 0.99), (OX1, 0.99), (OX1, 1.42, 0.08), (OX0, 1.42, 0.08)], 1.20, mat="anodized", bev=0.004)
    for sx in (1, -1): B("OpticJaw", (0.14, 1.20, 0.32), 3.70, 0.88, x=sx * 0.50, mat="anodized", bev=0.003)
    S("OpticQD", [(3.00, 0.80, 0.05), (4.60, 0.90, 0.06), (4.60, 1.06, 0.06), (3.00, 1.00, 0.05)], 0.08, x=0.61, mat="anodized", bev=0.002)
    S("OpticBody", [(2.60, 1.38), (6.40, 1.38), (6.40, 2.05, 0.20), (2.60, 2.05, 0.20)], 1.12, mat="anodized", bev=0.005)
    hd = F("OpticHood", [(-0.78, 1.95), (0.78, 1.95), (0.78, 2.85, 0.32), (0.50, 3.18, 0.30), (-0.50, 3.18, 0.30), (-0.78, 2.85, 0.32)], 3.20, 5.40, mat="anodized", bev=0.005)
    cut(hd, F("t", [(-0.62, 2.08), (0.62, 2.08), (0.62, 2.80, 0.24), (0.42, 3.02, 0.22), (-0.42, 3.02, 0.22), (-0.62, 2.80, 0.24)], 3.0, 5.6))
    B("Lens", (1.26, 0.05, 0.96), 4.35, 2.55, mat="glass_dark", bev=0.0)
    RV("Reticle", [(4.28, 0.17), (4.28, 0.21), (4.30, 0.21), (4.30, 0.17)], Z=2.55, mat="paint_red", bev=0.0)
    L("ReticleDot", [(4.28, 0.035), (4.30, 0.035)], Z=2.55, mat="paint_red", bev=0.0, segs=12)
    for i, X in enumerate((3.05, 3.45, 3.85)): B("OpticBtn%d" % i, (0.08, 0.30, 0.20), X, 1.72, x=0.58, mat="rubber", bev=0.002)
    PIN("OpticTurret", 0.15, 0.12, 5.45, 1.72, x=-0.60, mat="anodized", segs=24)
    L("OpticBattery", [(6.40, 0.26), (6.62, 0.26)], Z=1.70, mat="anodized", segs=24)

    marker("Handle", c, (0, 0, 0)); marker("End", c, (0, Y(24.97), Zc(0.0)), 0.05)
    groups = {"Receiver": ["Rcv"], "Rail": ["Rail"], "Handguard": ["Hg"], "Barrel": ["Brl"], "Bolt": ["Bolt"], "Charge": ["Charge"],
              "Port": ["Port"], "Grip": ["Grip"], "Stock": ["Stock"], "Rubber": ["Rubber"], "Mag": ["Mag"], "Optic": ["Optic"],
              "Lens": ["Lens"], "Reticle": ["Reticle"], "Light": ["Light"], "LightLens": ["LightLens"], "Foregrip": ["AFG"],
              "Dark": ["Dark"], "Handle": ["Handle"], "End": ["End"]}
    if finish: return finish_hq(c, groups, "M4.fbx", size=size, bake=bake)
    meshes = [o for o in c.objects if o.type == 'MESH']
    return {"objects": len(meshes), "tris": tris(meshes), "leftover_cutters": [o.name for o in meshes if o.name.startswith("t")]}


# ---------------------------------------------------------------- shared inch-layout kit (Nov 12 2026)
# Helpers for builders laid out in inches (X forward from a reference face,
# Z above the bore), scaled by K to the Marakov's units, Handle at (GX, GZ).
def _kit(c, K=0.232, GX=0.0, GZ=0.0):
    from types import SimpleNamespace as NS
    def u(v): return v * K
    def Y(X): return -(X - GX) * K
    def Zc(Z): return (Z - GZ) * K
    def _r(p): return (u(p[2]),) if len(p) > 2 else ()
    def side(pts): return [(Y(p[0]), Zc(p[1])) + _r(p) for p in pts]
    def front(pts): return [(u(p[0]), Zc(p[1])) + _r(p) for p in pts]
    def plan(pts): return [(u(p[0]), Y(p[1])) + _r(p) for p in pts]
    def S(name, pts, w, x=0.0, mat=None, bev=0.004, n=6):
        return prism(name, c, rpoly(side(pts), n), u(w), x=u(x), mat=mat, bev=bev)
    def F(name, pts, X0, X1, mat=None, bev=0.004, n=6):
        return prism_y(name, c, rpoly(front(pts), n), Y(X0), Y(X1), mat=mat, bev=bev)
    def P(name, pts, Z0, Z1, mat=None, bev=0.004, n=6):
        return prism_z(name, c, rpoly(plan(pts), n), Zc(Z0), Zc(Z1), mat=mat, bev=bev)
    def L(name, prof, x=0.0, Z=0.0, mat=None, bev=0.003, segs=32):
        return lathe(name, c, [(Y(X), u(r)) for (X, r) in prof], segs, x=u(x), z=Zc(Z), mat=mat, bev=bev)
    def RV(name, loop, x=0.0, Z=0.0, mat=None, bev=0.003, segs=32):
        return revolve(name, c, [(Y(X), u(r)) for (X, r) in loop], segs, x=u(x), z=Zc(Z), mat=mat, bev=bev)
    def VL(name, prof, X, x=0.0, mat=None, bev=0.002, segs=24):   # vertical lathe: prof [(Z, r)]
        return lathe(name, c, [(Zc(Z), u(r)) for (Z, r) in prof], segs, x=u(x), z=Y(X), axis="Z", mat=mat, bev=bev)
    def B(name, sz, X, Z, x=0.0, mat=None, bev=0.004):
        return box(name, c, (u(sz[0]), u(sz[1]), u(sz[2])), (u(x), Y(X), Zc(Z)), mat=mat, bev=bev)
    def PIN(name, r, w, X, Z, x=0.0, mat="steel", bev=0.002, segs=14):
        return cylx(name, c, u(r), u(w), Y(X), Zc(Z), x=u(x), segs=segs, mat=mat, bev=bev)
    def radial(o, a, R, cz, cx=0.0):
        o.location.x = u(cx + math.sin(math.radians(a)) * R)
        o.location.z = Zc(cz) + u(math.cos(math.radians(a)) * R)
        o.rotation_euler = (0.0, math.radians(a), 0.0)
        return o
    def lin(pts, X):   # piecewise-linear lookup, pts = [(X, v)] in any order
        pts = sorted(pts)
        if X <= pts[0][0]: return pts[0][1]
        for (x0, v0), (x1, v1) in zip(pts, pts[1:]):
            if X <= x1: return v0 + (v1 - v0) * (X - x0) / (x1 - x0)
        return pts[-1][1]
    def loft_x(name, stations, top, bot, hw, rad=0.35, mat=None, bev=0.004, n=4):
        """organic shapes (stocks, grips) lofted along the bore from rounded-rect slices"""
        rings = []
        for X in stations:
            t, b, w = lin(top, X), lin(bot, X), lin(hw, X)
            r = min(rad, w * 0.62, (t - b) * 0.3)
            pts = rpoly([(-w, b, r), (w, b, r), (w, t, r), (-w, t, r)], n)
            rings.append([(u(px), Y(X), Zc(pz)) for (px, pz) in pts])
        return loft_rings(name, c, rings, mat=mat, bev=bev)
    return NS(**{k: v for k, v in locals().items() if callable(v)})

# ---------------------------------------------------------------- 870-style police shotgun (Nov 12 2026)
# Inches: X forward of the receiver's rear face, Z above the bore. 14" barrel,
# ribbed pump on the magazine tube (Pump group, so it can be animated), side
# saddle with six shells on the left, synthetic stock with a semi-pistol grip.
def build_shotgun(finish=False, bake=True, size=2048):
    c = coll("PumpShotgun", W); clear_coll(c)
    k = _kit(c, GX=-1.9, GZ=-1.31)
    S, F, L, RV, VL, B, PIN, radial = k.S, k.F, k.L, k.RV, k.VL, k.B, k.PIN, k.radial
    MZ = -1.05   # magazine tube axis

    # ---- receiver: rounded top, ejection port (right), loading port (bottom)
    rc = S("RcvBody", [(0.0, 0.30, 0.25), (0.4, 0.62, 0.15), (7.6, 0.62), (7.6, -1.05), (7.3, -1.70, 0.25), (0.0, -1.55, 0.20)], 1.10, mat="parker", bev=0.005)
    both(rc, F("t", [(-0.55, -1.85), (0.55, -1.85), (0.55, 0.05, 0.05), (0.38, 0.62, 0.22), (-0.38, 0.62, 0.22), (-0.55, 0.05, 0.05)], -0.5, 8.0))
    cut(rc, B("t", (0.60, 2.80, 0.85), 3.80, -0.12, x=-0.55))
    cut(rc, B("t", (0.86, 3.00, 0.70), 5.70, -1.70))
    cut(rc, B("t", (0.10, 7.00, 0.06), 3.90, 0.62))
    B("RcvLifter", (0.70, 2.6, 0.12), 5.75, -1.45, mat="steel", bev=0.002)
    PIN("RcvPin1", 0.11, 1.14, 0.90, -1.30)
    PIN("RcvPin2", 0.11, 1.14, 4.00, -1.30)
    tg = S("RcvGuard", [(0.15, -1.62), (3.85, -1.62), (3.85, -2.05, 0.12), (3.35, -2.55, 0.40), (0.75, -2.55, 0.35), (0.15, -2.15, 0.20)], 0.45, mat="parker")
    cut(tg, S("t", [(0.45, -1.50), (3.55, -1.50), (3.55, -2.00, 0.10), (3.10, -2.30, 0.25), (0.95, -2.30, 0.25), (0.45, -2.00, 0.15)], 1.0))
    S("RcvTrigger", [(1.30, -1.55), (1.60, -1.55), (1.72, -1.85, 0.08), (1.80, -2.15, 0.10), (1.70, -2.22, 0.04), (1.55, -2.10, 0.08), (1.42, -1.85, 0.10)], 0.22, mat="parker", bev=0.003)
    PIN("RcvSafety", 0.13, 0.62, 0.75, -1.85, mat="steel")
    PIN("RcvSafetyRed", 0.136, 0.05, 0.75, -1.85, x=0.29, mat="paint_red", bev=0.0)
    S("RcvSlideRel", [(3.95, -1.66), (4.35, -1.66), (4.40, -1.96, 0.05), (4.00, -2.06, 0.05)], 0.10, x=0.30, mat="parker", bev=0.002)
    L("BoltBody", [(2.30, 0.40), (5.30, 0.40)], Z=-0.12, mat="stainless", segs=28)
    B("BoltExtractor", (0.05, 0.60, 0.12), 4.90, 0.0, x=-0.42, mat="steel", bev=0.001)

    # ---- barrel (hollow), barrel ring, bead; magazine tube and knurled cap
    RV("BrlBarrel", [(7.6, 0.365), (7.6, 0.56), (8.6, 0.56), (8.75, 0.415), (21.6, 0.415), (21.6, 0.365)], mat="parker", segs=36)
    F("BrlRing", [(-0.30, 0.20, 0.30), (0.30, 0.20, 0.30), (0.30, -1.30, 0.30), (-0.30, -1.30, 0.30)], 20.40, 20.90, mat="parker")
    B("BrlBeadBase", (0.12, 0.22, 0.08), 21.33, 0.43, mat="parker", bev=0.001)
    L("BrassBead", [(21.25, 0.0), (21.29, 0.06), (21.35, 0.07), (21.41, 0.06), (21.45, 0.0)], Z=0.48, mat="brass", segs=16, bev=0.0)
    L("DarkBore", [(20.90, 0.36), (21.00, 0.36)], mat="dark", bev=0.0, segs=24)
    L("MagTube", [(7.6, 0.47), (20.95, 0.47)], Z=MZ, mat="parker")
    cap = L("MagCap", [(20.95, 0.52), (21.15, 0.52), (21.45, 0.48), (21.55, 0.30)], Z=MZ, mat="parker")
    cut(cap, join([radial(B("t", (0.05, 0.18, 0.12), 21.05, MZ), a, 0.52, MZ) for a in range(0, 360, 20)]))
    PIN("MagSwivel", 0.09, 0.08, 21.30, MZ - 0.56, mat="steel", segs=12)

    # ---- pump: cups the barrel, longitudinal grooves, action bars into the receiver
    pp = S("Pump", [(9.0, -0.25, 0.15), (16.5, -0.25, 0.15), (16.6, -1.0, 0.35), (16.5, -1.92, 0.18), (9.0, -1.92, 0.18), (8.9, -1.0, 0.35)], 1.70, mat="polymer", bev=0.005)
    both(pp, F("t", [(-0.80, -1.95, 0.42), (0.80, -1.95, 0.42), (0.82, -0.85, 0.25), (0.58, -0.22, 0.22), (-0.58, -0.22, 0.22), (-0.82, -0.85, 0.25)], 8.5, 17.0))
    cut(pp, L("t", [(8.0, 0.46), (17.5, 0.46)]))
    cut(pp, join([B("t", (0.10, 6.4, 0.07), 12.75, Z, x=sx * 0.84) for sx in (1, -1) for Z in (-1.48, -1.32, -1.16, -1.00)]))
    for sx in (1, -1): B("PumpBar", (0.06, 1.8, 0.16), 8.10, -0.70, x=sx * 0.47, mat="steel", bev=0.001)

    # ---- synthetic stock lofted from slices, semi-pistol grip, ribbed recoil pad
    st = [0.05, -0.3, -0.8, -1.3, -1.8, -2.3, -2.8, -3.3, -3.8, -4.2, -4.7, -5.2, -5.8, -6.5, -7.3, -8.0, -9.0, -10.0, -11.0, -12.0, -12.8, -13.3]
    top = [(0.05, 0.32), (-0.6, 0.12), (-2.0, -0.30), (-3.5, -0.62), (-4.4, -0.78), (-6.0, -0.98), (-13.3, -1.80)]
    bot = [(0.05, -1.55), (-0.8, -1.85), (-1.8, -2.30), (-2.8, -2.75), (-3.6, -3.05), (-4.2, -3.15), (-4.7, -3.05), (-5.2, -3.10), (-6.5, -3.85), (-8.0, -4.65), (-10.0, -5.6), (-12.0, -6.4), (-13.3, -6.85)]
    hw = [(0.05, 0.55), (-3.0, 0.55), (-5.0, 0.62), (-7.0, 0.74), (-13.3, 0.76)]
    k.loft_x("Stock", st, top, bot, hw, rad=0.38, mat="polymer", bev=0.004)
    pad = k.loft_x("Rubber", [-13.25, -13.9, -14.25, -14.32], [(-13.25, -1.76), (-13.9, -1.74), (-14.25, -1.80), (-14.32, -1.88)],
                   [(-13.25, -6.89), (-13.9, -6.92), (-14.25, -6.86), (-14.32, -6.78)], [(-13.25, 0.79), (-13.9, 0.80), (-14.25, 0.76), (-14.32, 0.70)], rad=0.40, mat="rubber", bev=0.003)
    cut(pad, join([B("t", (2.0, 0.40, 0.08), -13.75, -2.2 - i * 0.35) for i in range(13)]))
    PIN("StockStud", 0.09, 0.10, -10.0, -5.62, mat="steel", segs=12)

    # ---- side saddle (left side, +X) with six shells standing brass-down
    SX = 1.09
    B("SaddlePlate", (0.12, 5.4, 1.75), 3.70, -0.42, x=0.61, mat="polymer", bev=0.003)
    for i, (z0, z1) in enumerate(((-1.20, -0.86), (-0.05, 0.27))):
        band = B("SaddleBand%d" % i, (0.95, 5.4, z1 - z0), 3.70, (z0 + z1) / 2, x=SX, mat="polymer", bev=0.003)
        cut(band, join([VL("t", [(z0 - 0.2, 0.405), (z1 + 0.2, 0.405)], 1.45 + j * 0.90, x=SX, segs=24) for j in range(6)]))
    for j in range(6):
        X = 1.45 + j * 0.90
        VL("BrassHead%d" % j, [(-1.95, 0.0), (-1.95, 0.43), (-1.89, 0.43), (-1.87, 0.40), (-1.38, 0.40)], X, x=SX, mat="brass", segs=24)
        VL("ShellHull%d" % j, [(-1.38, 0.39), (0.62, 0.39), (0.72, 0.36), (0.78, 0.25), (0.80, 0.0)], X, x=SX, mat="plastic_red", segs=24)

    marker("Handle", c, (0, 0, 0)); marker("End", c, (0, k.Y(21.62), k.Zc(0.0)), 0.05)
    groups = {"Receiver": ["Rcv"], "Bolt": ["Bolt"], "Barrel": ["Brl"], "Mag": ["Mag"], "Pump": ["Pump"], "Stock": ["Stock"],
              "Rubber": ["Rubber"], "Saddle": ["Saddle"], "Shell": ["Shell"], "Brass": ["Brass"], "Dark": ["Dark"],
              "Handle": ["Handle"], "End": ["End"]}
    if finish: return finish_hq(c, groups, "Shotgun.fbx", size=size, bake=bake)
    meshes = [o for o in c.objects if o.type == 'MESH']
    return {"objects": len(meshes), "tris": tris(meshes), "leftover_cutters": [o.name for o in meshes if o.name.startswith("t")]}


# ---------------------------------------------------------------- melee: Bowie, tactical axe, crowbar (Nov 12 2026)
# Inches along the weapon (X toward the business end, Z up = spine / spike,
# edge down), Handle at the grip centre, same scale as the guns.
def _ring6(k, X, Zs, Zg, Ze, t, e=0.02):
    pts = [(t / 2, Zs), (t / 2, Zg), (e / 2, Ze), (-e / 2, Ze), (-t / 2, Zg), (-t / 2, Zs)]
    return [(k.u(px), k.Y(X), k.Zc(pz)) for (px, pz) in pts]

def build_knife(finish=False, bake=True, size=1024):
    c = coll("BowieKnife", W); clear_coll(c)
    k = _kit(c, GX=-2.4, GZ=-0.22)
    lin = k.lin
    spine = [(0.0, 0.45), (5.2, 0.45), (6.4, 0.30), (7.3, 0.10), (8.0, -0.10)]
    edge = [(0.0, -0.98), (0.25, -0.98), (0.35, -0.88), (0.55, -0.88), (0.75, -1.02), (3.0, -1.08), (5.5, -1.02), (6.6, -0.85), (7.3, -0.58), (7.8, -0.28), (8.0, -0.10)]
    thick = [(0.0, 0.26), (5.0, 0.24), (6.5, 0.16), (7.5, 0.08), (8.0, 0.02)]
    rings = []
    for X in (0.0, 0.25, 0.35, 0.55, 0.75, 1.5, 2.5, 3.5, 4.5, 5.2, 5.8, 6.4, 6.9, 7.3, 7.6, 7.8, 7.9, 7.96, 7.99):
        Zs, Ze = lin(spine, X), lin(edge, X)
        rings.append(_ring6(k, X, Zs, Ze + 0.55 * (Zs - Ze), Ze, lin(thick, X), e=min(0.02, lin(thick, X))))
    bl = loft_rings("Blade", c, rings, mat="stainless", bev=0.0015)
    for sx in (1, -1):
        cut(bl, k.S("t", [(1.0, 0.09, 0.06), (4.7, 0.165, 0.05), (4.7, 0.225, 0.05), (1.0, 0.245, 0.06)], 0.08, x=sx * 0.13))
    k.S("BrassGuard", [(-0.30, 0.95, 0.15), (0.0, 0.95, 0.15), (0.0, -1.45, 0.15), (-0.30, -1.45, 0.15)], 0.42, mat="brass", bev=0.003)
    for Zq in (1.02, -1.52): k.L("BrassQuillon", [(-0.33, 0.0), (-0.24, 0.13), (-0.15, 0.16), (-0.06, 0.13), (0.03, 0.0)], Z=Zq, mat="brass", segs=20, bev=0.0)
    st = [-0.28, -0.6, -1.0, -1.4, -1.8, -2.2, -2.6, -3.0, -3.4, -3.8, -4.2, -4.45]
    k.loft_x("Grip", st, [(-0.28, 0.40), (-1.5, 0.43), (-3.0, 0.38), (-4.45, 0.46)],
             [(-0.28, -0.80), (-1.0, -0.94), (-1.8, -0.78), (-2.6, -0.88), (-3.6, -0.95), (-4.45, -0.90)],
             [(-0.28, 0.40), (-2.5, 0.46), (-4.45, 0.44)], rad=0.34, mat="walnut", bev=0.004)
    for X in (-1.5, -3.4): k.PIN("BrassPin", 0.11, 0.97, X, -0.22, mat="brass", bev=0.001)
    pm = k.loft_x("BrassPommel", [-4.40, -4.55, -4.80, -4.95], [(-4.40, 0.50), (-4.55, 0.55), (-4.80, 0.52), (-4.95, 0.38)],
                  [(-4.40, -0.94), (-4.55, -1.0), (-4.80, -0.98), (-4.95, -0.85)], [(-4.40, 0.48), (-4.55, 0.50), (-4.80, 0.48), (-4.95, 0.40)], rad=0.3, mat="brass", bev=0.003)
    cut(pm, k.PIN("t", 0.12, 2.0, -4.70, -0.25))
    marker("Handle", c, (0, 0, 0)); marker("End", c, (0, k.Y(7.98), k.Zc(-0.10)), 0.03)
    groups = {"Blade": ["Blade"], "Brass": ["Brass"], "Grip": ["Grip"], "Handle": ["Handle"], "End": ["End"]}
    if finish: return finish_hq(c, groups, "BowieKnife.fbx", size=size, bake=bake)
    ms = [o for o in c.objects if o.type == 'MESH']
    return {"objects": len(ms), "tris": tris(ms), "leftover_cutters": [o.name for o in ms if o.name.startswith("t")]}

def build_tacaxe(finish=False, bake=True, size=1024):
    c = coll("TacAxeHQ", W); clear_coll(c)
    k = _kit(c, GX=3.0, GZ=0.0)
    k.loft_x("Haft", [0.3, 1.0, 6.5, 10.0, 14.0, 17.0, 18.7], [(0.3, 0.58), (18.7, 0.52)], [(0.3, -0.58), (18.7, -0.52)], [(0.3, 0.44), (18.7, 0.40)], rad=0.35, mat="polymer", bev=0.004)
    gs = [0.4 + i * 0.25 for i in range(27)] + [7.0]
    gr = k.loft_x("Grip", gs, [(0.4, 0.70), (6.6, 0.68), (7.0, 0.60)],
                  [(0.4, -0.72), (1.2, -0.80), (1.9, -0.71), (2.6, -0.80), (3.3, -0.71), (4.0, -0.80), (4.7, -0.71), (5.4, -0.76), (6.6, -0.70), (7.0, -0.62)],
                  [(0.4, 0.52), (6.6, 0.51), (7.0, 0.46)], rad=0.36, mat="rubber", bev=0.003)
    gc = []
    for X in [1.0 + i * 0.5 for i in range(12)]:
        gc += [k.B("t", (1.3, 0.08, 0.16), X, 0.70), k.B("t", (0.16, 0.08, 1.7), X, -0.02, x=0.52), k.B("t", (0.16, 0.08, 1.7), X, -0.02, x=-0.52)]
    cut(gr, join(gc))
    kn = k.loft_x("GripKnob", [0.0, 0.08, 0.45, 0.6], [(0.0, 0.62), (0.08, 0.74), (0.45, 0.74), (0.6, 0.66)],
                  [(0.0, -0.86), (0.08, -0.98), (0.45, -0.95), (0.6, -0.76)], [(0.0, 0.46), (0.08, 0.56), (0.45, 0.56), (0.6, 0.52)], rad=0.3, mat="rubber", bev=0.003)
    cut(kn, k.PIN("t", 0.15, 2.0, 0.30, -0.52))
    head = [(17.75, 3.25), (18.10, 1.0, 0.3), (18.45, 0.75, 0.15), (18.45, -0.75, 0.1), (18.80, -2.0, 0.6), (19.40, -4.50, 0.12),
            (17.2, -4.38, 3.0), (14.20, -3.95, 0.1), (14.55, -3.55, 0.3), (15.40, -2.90, 1.0), (16.25, -1.60, 0.8), (16.45, -0.75, 0.15), (16.45, 0.75, 0.15), (17.0, 1.0, 0.3)]
    wedge = [(-0.015, -4.62), (0.015, -4.62), (0.07, -3.8), (0.20, -1.0), (0.60, -0.82), (0.60, 0.82), (0.24, 1.05), (0.05, 3.35),
             (-0.05, 3.35), (-0.24, 1.05), (-0.60, 0.82), (-0.60, -0.82), (-0.20, -1.0), (-0.07, -3.8)]
    hd = k.S("Head", head, 1.24, mat="anodized", bev=0.003)
    both(hd, k.F("t", wedge, 13.5, 20.0, n=2))
    band = [(19.25, -3.95), (18.2, -3.85), (17.0, -3.80), (15.8, -3.62), (14.6, -3.42), (13.8, -3.4), (13.8, -6.0), (19.9, -6.0), (19.9, -4.0)]
    ed = k.S("Edge", head, 1.24, mat="stainless", bev=0.002)
    both(ed, k.S("t", band, 1.4, n=2))
    both(ed, k.F("t", [(x + (0.006 if x > 0 else -0.006), z) for (x, z) in wedge], 13.5, 20.0, n=2))
    for sx in (1, -1): k.S("HeadTang", [(13.4, -0.52, 0.15), (16.6, -0.62), (16.6, 0.62), (13.4, 0.52, 0.15)], 0.10, x=sx * 0.47, mat="anodized", bev=0.002)
    for X in (14.2, 15.4):
        k.PIN("SteelBolt", 0.13, 1.18, X, 0.0, mat="steel", bev=0.001, segs=6)
    marker("Handle", c, (0, 0, 0)); marker("End", c, (0, k.Y(19.38), k.Zc(-4.48)), 0.04)
    groups = {"Grip": ["Grip"], "Haft": ["Haft"], "Head": ["Head"], "Edge": ["Edge"], "Steel": ["Steel"], "Handle": ["Handle"], "End": ["End"]}
    if finish: return finish_hq(c, groups, "TacAxe.fbx", size=size, bake=bake)
    ms = [o for o in c.objects if o.type == 'MESH']
    return {"objects": len(ms), "tris": tris(ms), "leftover_cutters": [o.name for o in ms if o.name.startswith("t")]}

def build_crowbar(finish=False, bake=True, size=1024):
    c = coll("Crowbar", W); clear_coll(c)
    k = _kit(c, GX=4.5, GZ=0.0)
    RV6 = 0.375 / math.cos(math.radians(30))          # 3/4" hex, vertex radius
    def hexring(X, Z, tX, tZ, rl, rn):
        L_ = math.hypot(tX, tZ); tX, tZ = tX / L_, tZ / L_
        nX, nZ = -tZ, tX
        out = []
        for i in range(6):
            a = math.radians(30 + 60 * i)
            lx, ln = math.cos(a) * rl, math.sin(a) * rn
            out.append((k.u(lx), k.Y(X + ln * nX), k.Zc(Z + ln * nZ)))
        return out
    rings = [hexring(X, 0.0, 1, 0, RV6, RV6) for X in (0.9, 2.0, 12.0, 24.0, 25.0)]
    CX, CZ, R = 25.0, -1.95, 1.95
    th = 90.0
    while th > -75.0:
        th -= 15.0
        a = math.radians(th)
        rings.append(hexring(CX + R * math.cos(a), CZ + R * math.sin(a), math.sin(a), -math.cos(a), RV6, RV6))
    bar = loft_rings("Bar", c, rings, mat="paint_red_worn", bev=0.004)
    a = math.radians(-75.0); tX, tZ = math.sin(a), -math.cos(a)
    X0, Z0 = CX + R * math.cos(a), CZ + R * math.sin(a)
    claw = []
    for s, rl, rn in ((0.0, RV6, RV6), (0.7, RV6 * 1.08, RV6 * 0.80), (1.3, RV6 * 1.22, RV6 * 0.48), (1.8, RV6 * 1.30, RV6 * 0.22), (2.05, RV6 * 1.28, RV6 * 0.07)):
        claw.append(hexring(X0 + tX * s, Z0 + tZ * s, tX, tZ, rl, rn))
    cw = loft_rings("Claw", c, claw, mat="steel", bev=0.002)
    sl = k.B("t", (0.13, 1.3, 1.2), X0 + tX * 1.6, Z0 + tZ * 1.6)
    sl.rotation_euler = (math.atan2(tZ, -tX), 0.0, 0.0)
    cut(cw, sl)
    ch = []
    for X, Z, rl, rn in ((0.9, 0.0, RV6, RV6), (0.6, 0.05, RV6 * 1.06, RV6 * 0.72), (0.25, 0.12, RV6 * 1.16, RV6 * 0.34), (0.0, 0.16, RV6 * 1.16, RV6 * 0.10)):
        ch.append(hexring(X, Z, -1.0, 0.16, rl, rn))
    loft_rings("Chisel", c, ch, mat="steel", bev=0.002)
    marker("Handle", c, (0, 0, 0)); marker("End", c, (0, k.Y(X0 + tX * 2.0), k.Zc(Z0 + tZ * 2.0)), 0.04)
    groups = {"Bar": ["Bar"], "Claw": ["Claw"], "Chisel": ["Chisel"], "Handle": ["Handle"], "End": ["End"]}
    if finish: return finish_hq(c, groups, "Crowbar.fbx", size=size, bake=bake)
    ms = [o for o in c.objects if o.type == 'MESH']
    return {"objects": len(ms), "tris": tris(ms), "leftover_cutters": [o.name for o in ms if o.name.startswith("t")]}
