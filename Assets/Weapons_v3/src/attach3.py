# attach3 - the attachment kit (Dec 24 2026): every sight, muzzle, grip and light as its own part, one atlas for all, same
# finishes as the guns. Inches on the same scale as the guns. Each piece sits on its own spot along X (step 14 in) and
# carries a marker "At_<Id>" where it meets the gun: sights = top of the rail, muzzles = barrel shoulder (points forward),
# grips = bottom of the under rail, light = face of the side rail (left side).
#   RDS   micro red dot        HOLO  holographic sight     LPVO  1-8x scope      SCOPE  5-25x marksman scope
#   SUPR  rifle suppressor     SUPP  pistol suppressor     COMP  compensator     BRAKE  muzzle brake (.308)
#   VGRIP vertical grip        AGRIP angled grip           PGRIP grip with a bipod inside        LIGHT light + laser box
import jp3, math
CNAME = "Attach"
STEP = 16.0
ORDER = ["RDS", "HOLO", "LPVO", "SCOPE", "SUPR", "SUPP", "COMP", "BRAKE", "VGRIP", "AGRIP", "PGRIP", "LIGHT"]


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    n = jp3.start(G, CNAME, GX=0.0, GZ=0.0)
    S, F, P, L, RV, VL, B, PIN, radial, cut, both, join = n.S, n.F, n.P, n.L, n.RV, n.VL, n.B, n.PIN, n.radial, n.cut, n.both, n.join
    ST, AL, PO, BR, PG = "jp_steel", "jp_alu", "jp_poly", "jp_bright", "jp_polyg"
    at = {k: (i % 6) * STEP for i, k in enumerate(ORDER)}
    row = {k: (0.0 if i < 6 else -14.0) for i, k in enumerate(ORDER)}
    def mk(k, z=0.0): n.marker("At_" + k, n.c, (0.0, n.Y(at[k]), n.Zc(row[k] + z)), 0.05)

    def clamp(k, X0, X1, zt, w=0.98):
        """rail clamp under a sight: base, jaw, cross bolts"""
        Z = row[k]
        S(k + "_Clamp", [(X0, Z - 0.02), (X1, Z - 0.02), (X1, Z + zt, 0.06), (X0, Z + zt, 0.06)], w, mat=AL, bev=0.005)
        for sx in (1, -1): S(k + "_Jaw", [(X0 + 0.06, Z - 0.30, 0.04), (X1 - 0.06, Z - 0.30, 0.04), (X1 - 0.06, Z + 0.10), (X0 + 0.06, Z + 0.10)], 0.13, x=sx * (w / 2 - 0.02), mat=AL, bev=0.004)
        for X in (X0 + 0.32, X1 - 0.32): PIN(k + "_Bolt", 0.14, 0.12, X, Z - 0.08, x=-(w / 2 + 0.08), mat=BR, segs=6)

    # ================= RDS: micro dot on a riser
    k = "RDS"; X = at[k]; Z = row[k]; OZ = Z + 1.00
    clamp(k, X - 0.80, X + 0.80, 0.34)
    S("RDS_Riser", [(X - 0.62, Z + 0.30), (X + 0.62, Z + 0.30), (X + 0.70, OZ - 0.42, 0.10), (X - 0.70, OZ - 0.42, 0.10)], 0.78, mat=AL, bev=0.006); cut(n.c.objects["RDS_Riser"], B("t", (1.4, 0.62, 0.14), X, Z + 0.46))
    tb = L("RDS_Tube", [(X - 1.02, 0.50), (X - 0.95, 0.56), (X + 0.98, 0.56), (X + 1.08, 0.62), (X + 1.30, 0.62), (X + 1.34, 0.58)], Z=OZ, mat=AL, segs=48)
    F0 = F("RDS_Body", [(-0.52, OZ - 0.60, 0.12), (0.52, OZ - 0.60, 0.12), (0.60, OZ, 0.3), (0.42, OZ + 0.56, 0.2), (-0.42, OZ + 0.56, 0.2), (-0.60, OZ, 0.3)], X - 0.78, X + 0.72, mat=AL, bev=0.008, n=7)
    for o in (tb, F0): cut(o, L("t", [(X - 1.5, 0.445), (X + 1.6, 0.445)], Z=OZ, segs=44))
    PIN("RDS_Knob", 0.40, 0.34, X - 0.05, OZ + 0.02, x=-0.70, mat=AL, segs=32); cut(n.c.objects["RDS_Knob"], join([n.B("t", (0.5, 0.06, 0.06), X - 0.05 + 0.41 * math.cos(math.radians(a)), OZ + 0.02 + 0.41 * math.sin(math.radians(a)), x=-0.78) for a in range(0, 360, 20)]))
    PIN("RDS_KnobCap", 0.30, 0.05, X - 0.05, OZ + 0.02, x=-0.88, mat=ST, segs=28)
    VL("RDS_Elev", [(OZ + 0.50, 0.24), (OZ + 0.74, 0.24), (OZ + 0.78, 0.20)], X - 0.05, mat=AL, segs=26); B("RDS_ElevSlot", (0.30, 0.05, 0.02), X - 0.05, OZ + 0.785, mat=BR, bev=0.0)
    L("RDSLens_F", [(X + 1.12, 0.45), (X + 1.16, 0.45)], Z=OZ, mat="glass_dark", bev=0.0, segs=40); L("RDSLens_B", [(X - 0.86, 0.45), (X - 0.82, 0.45)], Z=OZ, mat="glass_dark", bev=0.0, segs=40)
    n.marker("Eye_RDS", n.c, (0, n.Y(X - 0.86), n.Zc(OZ)), 0.05); mk(k)

    # ================= HOLO: window sight with a hood
    k = "HOLO"; X = at[k]; Z = row[k]; OZ = Z + 1.12
    clamp(k, X - 1.55, X + 1.75, 0.34, w=1.02)
    S("HOLO_Base", [(X - 1.70, Z + 0.30), (X + 1.85, Z + 0.30), (X + 1.85, Z + 0.66, 0.12), (X - 1.70, Z + 0.72, 0.18)], 1.16, mat=PO, bev=0.010, n=7)
    hd = F("HOLO_Hood", [(-0.74, Z + 0.42), (0.74, Z + 0.42), (0.74, OZ + 0.42, 0.24), (0.52, OZ + 0.66, 0.16), (-0.52, OZ + 0.66, 0.16), (-0.74, OZ + 0.42, 0.24)], X - 0.55, X + 1.55, mat=AL, bev=0.008, n=7)
    cut(hd, F("t", [(-0.60, OZ - 0.42, 0.10), (0.60, OZ - 0.42, 0.10), (0.60, OZ + 0.40, 0.18), (0.44, OZ + 0.53, 0.12), (-0.44, OZ + 0.53, 0.12), (-0.60, OZ + 0.40, 0.18)], X - 1.0, X + 2.0, n=6))
    both(hd, S("t", [(X - 0.60, Z), (X + 1.60, Z), (X + 1.60, OZ + 0.2, 0.3), (X + 1.20, OZ + 0.9, 0.3), (X - 0.30, OZ + 0.9, 0.3), (X - 0.60, OZ + 0.35, 0.3)], 3.0, n=6))
    for d in (0.0, 0.30): PIN("HOLO_Btn", 0.10, 0.06, X - 1.25 + d, Z + 0.52, x=0.59, mat="rubber", segs=18)
    L("HOLO_Batt", [(X + 1.0, 0.30), (X + 1.95, 0.30), (X + 2.02, 0.25)], x=-0.62, Z=Z + 0.52, mat=PO, segs=26)
    for sx in (1, -1): jp3.screw(n, "HOLO_Screw", X - 0.25, OZ - 0.20, sx * 0.745, 0.08, mat=BR)
    B("HOLOLens_W", (1.19, 0.05, 0.94), X + 0.95, OZ + 0.05, mat="glass_dark", bev=0.0)
    n.marker("Eye_HOLO", n.c, (0, n.Y(X - 0.55), n.Zc(OZ + 0.03)), 0.05); mk(k)

    # ================= LPVO and SCOPE: the shared scope builder on two rings
    def scope(k, X0, X1, OZ, r, obj, oc, rings, T):
        jp3.scope(n, X0, X1, OZ, r=r, obj=obj, oc=oc, mat=AL, turret=T, name=k + "_", lens=k + "Lens_", segs=32, fine=False)
        for Xr in rings:
            jp3.ring(n, Xr, OZ, row[k], r=r, w=0.80, mat=ST, name=k + "_")
            clamp(k, Xr - 0.42, Xr + 0.42, 0.22, w=1.0)
        n.marker("Eye_" + k, n.c, (0, n.Y(X0), n.Zc(OZ)), 0.05); mk(k)
    k = "LPVO"; X = at[k]; scope(k, X - 4.9, X + 5.1, row[k] + 1.38, 0.62, (0.66, 0.9), (0.88, 2.4), (X - 1.55, X + 1.75), X + 0.1)
    k = "SCOPE"; X = at[k]; scope(k, X - 6.4, X + 7.2, row[k] + 1.62, 0.62, (1.14, 3.2), (0.90, 2.5), (X - 1.9, X + 2.0), X + 0.05)
    PIN("SCOPE_Wheel", 0.74, 0.18, X + 0.05, row[k] + 1.62, x=1.22, mat=AL, segs=32); cut(n.c.objects["SCOPE_Wheel"], join([B("t", (0.4, 0.07, 0.07), X + 0.05 + 0.75 * math.cos(math.radians(a)), row[k] + 1.62 + 0.75 * math.sin(math.radians(a)), x=1.22) for a in range(0, 360, 20)]))
    L("SCOPE_Shade", [(X + 7.10, 1.13), (X + 9.0, 1.13), (X + 9.05, 1.10)], Z=row[k] + 1.62, mat=AL, segs=32); cut(n.c.objects["SCOPE_Shade"], L("t", [(X + 7.0, 1.02), (X + 9.4, 1.02)], Z=row[k] + 1.62, segs=32))

    # ================= muzzles: X = the barrel shoulder, forward = +X
    def can(k, len_, r, bands, mat):
        X = at[k]; Z = row[k]
        c_ = RV(k + "_Tube", [(X - 0.05, 0.24), (X - 0.05, r * 0.72), (X + 0.12, r * 0.80), (X + 0.50, r * 0.80), (X + 0.62, r), (X + len_ - 0.10, r), (X + len_, r - 0.09), (X + len_, 0.20)], Z=Z, mat=mat, segs=36)
        cut(c_, join([radial(B("t", (0.10, 0.44, 0.10), X + 0.28, Z), a, r * 0.80, Z) for a in range(0, 360, 30)]))
        for b in bands: cut(c_, RV("t", [(X + b, r - 0.035), (X + b, r + 0.2), (X + b + 0.09, r + 0.2), (X + b + 0.09, r - 0.035)], Z=Z, segs=36))
        cap = RV(k + "_Cap", [(X + len_ - 0.02, 0.19), (X + len_ - 0.02, r - 0.12), (X + len_ + 0.05, r - 0.16), (X + len_ + 0.05, 0.19)], Z=Z, mat=BR, segs=30)
        cut(cap, join([radial(PIN("t", 0.05, 0.3, X + len_ + 0.03, Z + r * 0.62, x=0.0, segs=10), a, 0.0, Z) for a in (0,)]))
        L(k + "_Dark", [(X + len_ - 0.35, 0.20), (X + len_ - 0.30, 0.20)], Z=Z, mat="dark", bev=0.0, segs=20)
        n.marker("Tip_" + k, n.c, (0, n.Y(X + len_ + 0.05), n.Zc(Z)), 0.05); mk(k)
        return X, Z
    X, Z = can("SUPR", 6.9, 0.78, (0.95, 1.10, 5.9, 6.05), ST); jp3.mark(n, "SUPR_Txt", "5.56  減音器", X + 3.4, Z + 0.0, 0.79, 0.24)
    X, Z = can("SUPP", 5.6, 0.62, (0.85, 4.8), ST); jp3.mark(n, "SUPP_Txt", "9mm", X + 2.8, Z, 0.63, 0.20)
    k = "COMP"; X = at[k]; Z = row[k]
    cb = RV("COMP_Body", [(X - 0.05, 0.18), (X - 0.05, 0.44), (X + 0.10, 0.50), (X + 2.35, 0.50), (X + 2.42, 0.45), (X + 2.42, 0.20)], Z=Z, mat=ST, segs=44)
    cut(cb, join([B("t", (0.62, 0.30, 0.8), X + 0.80 + 0.52 * i, Z + 0.45) for i in range(3)])); cut(cb, join([PIN("t", 0.11, 2.0, X + 0.80 + 0.52 * i, Z + 0.05, segs=16) for i in range(3)])); cut(cb, join([B("t", (0.2, 0.36, 1.2), X + 0.22, Z, x=sx * 0.52) for sx in (1, -1)]))
    L("COMP_Dark", [(X + 2.1, 0.20), (X + 2.14, 0.20)], Z=Z, mat="dark", bev=0.0, segs=18); n.marker("Tip_COMP", n.c, (0, n.Y(X + 2.42), n.Zc(Z)), 0.05); mk(k)
    k = "BRAKE"; X = at[k]; Z = row[k]
    bb = F("BRAKE_Body", [(-0.68, Z - 0.40, 0.14), (0.68, Z - 0.40, 0.14), (0.78, Z, 0.2), (0.68, Z + 0.40, 0.14), (-0.68, Z + 0.40, 0.14), (-0.78, Z, 0.2)], X + 0.35, X + 2.75, mat=ST, bev=0.008, n=6)
    RV("BRAKE_Collar", [(X - 0.05, 0.18), (X - 0.05, 0.46), (X + 0.40, 0.50), (X + 0.40, 0.18)], Z=Z, mat=ST, segs=36)
    cut(bb, join([S("t", [(X + 0.72 + 0.68 * i, Z - 0.24, 0.05), (X + 1.12 + 0.68 * i, Z - 0.24, 0.05), (X + 0.98 + 0.68 * i, Z + 0.24, 0.05), (X + 0.58 + 0.68 * i, Z + 0.24, 0.05)], 3.0) for i in range(3)])); cut(bb, L("t", [(X, 0.21), (X + 3.5, 0.21)], Z=Z, segs=24))
    n.marker("Tip_BRAKE", n.c, (0, n.Y(X + 2.75), n.Zc(Z)), 0.05); mk(k)

    # ================= under-barrel: hang from the rail, Z = the rail's lower face
    def hang(k, X0, X1):
        Z = row[k]
        S(k + "_Clamp", [(X0, Z + 0.02), (X1, Z + 0.02), (X1 - 0.04, Z - 0.42, 0.08), (X0 + 0.04, Z - 0.42, 0.08)], 1.10, mat=PO, bev=0.006)
        for sx in (1, -1): S(k + "_Jaw", [(X0 + 0.05, Z - 0.12), (X1 - 0.05, Z - 0.12), (X1 - 0.05, Z + 0.28, 0.05), (X0 + 0.05, Z + 0.28, 0.05)], 0.14, x=sx * 0.50, mat=PO, bev=0.005)
        PIN(k + "_Bolt", 0.13, 1.24, (X0 + X1) / 2, Z - 0.20, mat=BR, segs=16)
        return Z
    k = "VGRIP"; X = at[k]; Z = hang(k, X - 0.95, X + 0.95)
    vg = VL("VGRIP_Body", [(Z - 0.38, 0.70), (Z - 0.55, 0.70), (Z - 1.0, 0.62), (Z - 1.7, 0.66), (Z - 2.4, 0.62), (Z - 3.1, 0.68), (Z - 3.4, 0.72), (Z - 3.5, 0.62)], X, mat=PO, segs=32)
    cut(vg, join([n.revolve("t", n.c, [(n.Zc(z), n.u(0.60)), (n.Zc(z), n.u(0.88)), (n.Zc(z + 0.09), n.u(0.88)), (n.Zc(z + 0.09), n.u(0.60))], 32, x=0.0, z=n.Y(X), axis="Z") for z in [Z - 1.10 - 0.42 * i for i in range(5)]]))
    VL("VGRIP_Cap", [(Z - 3.44, 0.62), (Z - 3.58, 0.60), (Z - 3.62, 0.54)], X, mat=AL, segs=36); mk(k)
    k = "AGRIP"; X = at[k]; Z = hang(k, X - 1.9, X + 1.9)
    ag = S("AGRIP_Body", [(X - 2.05, Z - 0.36, 0.08), (X + 2.05, Z - 0.36, 0.10), (X + 1.95, Z - 0.62, 0.15), (X + 0.6, Z - 0.92, 0.8), (X - 0.95, Z - 1.72, 0.5), (X - 1.75, Z - 1.80, 0.2), (X - 2.05, Z - 1.2, 0.3)], 1.12, mat=PO, bev=0.012, n=8)
    cut(ag, join([B("t", (2.0, 0.09, 0.10), X + 1.4 - 0.34 * i, Z - 0.80 - 0.0 * i) for i in range(1)])); cut(ag, S("t", [(X - 1.55, Z - 0.62, 0.15), (X - 0.2, Z - 0.62, 0.15), (X - 1.1, Z - 1.35, 0.15), (X - 1.6, Z - 1.40, 0.15)], 3.0))
    for sx in (1, -1): S("AGRIP_Panel", [(X + 1.6, Z - 0.44, 0.05), (X + 0.4, Z - 0.44, 0.1), (X - 0.05, Z - 0.70, 0.15), (X + 0.45, Z - 0.78, 0.2), (X + 1.55, Z - 0.58, 0.05)], 0.06, x=sx * 0.57, mat=n.M("grip_stipple", checker=26.0), bev=0.002)
    mk(k)
    k = "PGRIP"; X = at[k]; Z = hang(k, X - 0.95, X + 0.95)
    pg = VL("PGRIP_Body", [(Z - 0.38, 0.66), (Z - 0.60, 0.68), (Z - 1.1, 0.60), (Z - 3.2, 0.60), (Z - 3.5, 0.66), (Z - 3.72, 0.66)], X, mat=PO, segs=40)
    cut(pg, join([B("t", (2.0, 0.10, 2.0), X + d, Z - 2.1) for d in (-0.62, 0.62)])); cut(pg, join([B("t", (0.2, 0.30, 2.0), X, Z - 2.1, x=sx * 0.62) for sx in (1, -1)]))
    for sx in (1, -1):
        VL("PGRIP_Foot", [(Z - 3.70, 0.24), (Z - 4.05, 0.26), (Z - 4.18, 0.20)], X, x=sx * 0.30, mat="rubber", segs=22); PIN("PGRIP_Btn", 0.16, 0.08, X, Z - 0.82, x=sx * 0.64, mat=BR, segs=20)
    mk(k)

    # ================= LIGHT: short light with a laser box on the left rail face (x = 0 is the rail face, outward = +x)
    k = "LIGHT"; X = at[k]; Z = row[k]; cx = 0.62
    F("LIGHT_Mount", [(-0.30, Z - 0.44, 0.05), (0.14, Z - 0.44, 0.05), (0.14, Z + 0.44, 0.05), (-0.30, Z + 0.44, 0.05)], X - 0.7, X + 0.7, mat=AL, bev=0.005); cut(n.c.objects["LIGHT_Mount"], F("t", [(-0.4, Z - 0.34), (0.02, Z - 0.34), (0.02, Z + 0.34), (-0.4, Z + 0.34)], X - 2, X + 2))
    lt = L("LIGHT_Body", [(X - 1.75, 0.40), (X - 1.68, 0.46), (X - 1.0, 0.46), (X - 0.95, 0.42), (X + 0.70, 0.42), (X + 1.05, 0.56), (X + 1.95, 0.56), (X + 2.0, 0.52)], x=cx, Z=Z, mat=AL, segs=44)
    cut(lt, L("t", [(X + 1.55, 0.48), (X + 2.4, 0.48)], x=cx, Z=Z, segs=40)); cut(lt, join([radial(B("t", (0.07, 0.62, 0.06), X - 1.34, Z, x=cx), 0, 0.0, Z)]))
    RV("LIGHT_Bezel", [(X + 1.92, 0.44), (X + 1.92, 0.58), (X + 2.08, 0.58), (X + 2.08, 0.44)], x=cx, Z=Z, mat=ST, segs=40)
    L("LIGHTLens_L", [(X + 1.72, 0.47), (X + 1.76, 0.47)], x=cx, Z=Z, mat="glass_dark", bev=0.0, segs=36)
    F("LIGHT_Laser", [(cx - 0.24, Z + 0.34), (cx + 0.24, Z + 0.34), (cx + 0.24, Z + 0.82, 0.08), (cx - 0.24, Z + 0.82, 0.08)], X - 0.55, X + 0.95, mat=PO, bev=0.006)
    L("LIGHTLens_R", [(X + 0.94, 0.09), (X + 0.965, 0.09)], x=cx, Z=Z + 0.60, mat="glass_dark", bev=0.0, segs=18); L("LIGHT_Switch", [(X - 1.90, 0.26), (X - 1.74, 0.26)], x=cx, Z=Z, mat="rubber", segs=26)
    n.marker("Tip_LIGHT", n.c, (n.u(cx), n.Y(X + 2.08), n.Zc(Z)), 0.05); mk(k)

    groups = {}
    for k in ORDER:
        groups[k] = k + "_"
        if any(o.name.startswith(k + "Lens") for o in n.c.objects): groups[k + "Lens"] = k + "Lens"
    for o in n.c.objects:
        if o.name.startswith(("At_", "Eye_", "Tip_")): groups[o.name] = o.name
    n.marker("Handle", n.c, (0, 0, 0)); n.marker("End", n.c, (0, n.Y(5 * STEP), 0), 0.05)
    return jp3.finish(n, groups, "Attach.fbx", finish, bake, size, sub)
