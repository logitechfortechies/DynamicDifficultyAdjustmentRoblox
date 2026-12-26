# jp3 - shared pieces for the Japanese line-up (Dec 24 2026): finishes, rails, screws, sights, grips, curved magazines and
# real markings (Japanese fonts of the PC, thin raised paint, no booleans). Every builder: K = jp3.start(G, CNAME, GX, GZ).
import bpy, math, os
from mathutils import Matrix
from types import SimpleNamespace as NS

FONTS = [r"C:\Windows\Fonts\YuGothB.ttc", r"C:\Windows\Fonts\msgothic.ttc", r"C:\Windows\Fonts\meiryob.ttc", r"C:\Windows\Fonts\arialbd.ttf"]
# UP/LOW/FUR: finishes sit apart in value so each gun reads as several materials
KINDS = {
    "jp_steel": dict(base=(0.022, 0.023, 0.026), wear=(0.38, 0.39, 0.41), metal=1, rough=0.42, scratch=0.45, patch=0.4, mottle=0.2),
    "jp_slide": dict(base=(0.022, 0.023, 0.026), wear=(0.38, 0.39, 0.41), metal=1, rough=0.40, scratch=0.45, patch=0.4, mottle=0.2),   # a slide / frame a skin can colour on its own
    "jp_blade": dict(base=(0.30, 0.31, 0.325), wear=(0.62, 0.63, 0.65), metal=1, rough=0.36, scratch=0.55, patch=0.5, mottle=0.2),
    "jp_brass": dict(base=(0.42, 0.29, 0.11), wear=(0.70, 0.55, 0.30), metal=1, rough=0.36, scratch=0.4, patch=0.6, mottle=0.4),
    "jp_brown": dict(base=(0.085, 0.034, 0.020), wear=(0.22, 0.11, 0.07), metal=0, rough=0.42, mottle=0.5, edge=0.6, scratch=0.3, patch=0.4),
    "jp_steelmark": dict(base=(0.20, 0.20, 0.21), wear=(0.34, 0.34, 0.35), metal=1, rough=0.5, edge=0.3, patch=0.3),
    "jp_yellow": dict(base=(0.36, 0.22, 0.030), wear=(0.24, 0.22, 0.19), metal=0, rough=0.55, edge=1.0, scratch=0.7, patch=1.4, mottle=0.4),
    "jp_park": dict(base=(0.070, 0.073, 0.074), wear=(0.34, 0.35, 0.36), metal=1, rough=0.60, scratch=0.35, patch=0.6, mottle=0.35),
    "jp_alu": dict(base=(0.030, 0.031, 0.034), wear=(0.40, 0.41, 0.43), metal=1, rough=0.50, edge=0.8, scratch=0.35, patch=0.35, mottle=0.2),
    "jp_poly": dict(base=(0.036, 0.037, 0.037), wear=(0.15, 0.15, 0.15), metal=0, rough=0.62, stipple=0.55, edge=0.6, patch=0.4),
    "jp_polyg": dict(base=(0.070, 0.072, 0.066), wear=(0.21, 0.21, 0.19), metal=0, rough=0.62, stipple=0.5, edge=0.6, patch=0.4),
    "jp_od": dict(base=(0.046, 0.053, 0.031), wear=(0.21, 0.22, 0.17), metal=0, rough=0.60, edge=0.9, scratch=0.45, patch=0.5, mottle=0.35),
    "jp_wood": dict(base=(0.112, 0.048, 0.021), wear=(0.30, 0.17, 0.085), metal=0, rough=0.42, grain=1.0, edge=0.7, mottle=0.6, patch=0.5),
    "jp_oak": dict(base=(0.27, 0.155, 0.074), wear=(0.46, 0.32, 0.19), metal=0, rough=0.58, grain=1.0, edge=0.7, mottle=0.45, patch=0.6),
    "jp_bright": dict(base=(0.46, 0.47, 0.49), wear=(0.70, 0.71, 0.73), metal=1, rough=0.30, scratch=0.6, patch=0.5),
    "jp_raw": dict(base=(0.17, 0.165, 0.16), wear=(0.48, 0.48, 0.49), metal=1, rough=0.50, scratch=0.7, patch=0.9, mottle=0.7),
    "jp_iron": dict(base=(0.060, 0.052, 0.046), wear=(0.30, 0.28, 0.26), metal=1, rough=0.62, scratch=0.4, patch=0.8, mottle=0.9),
    "jp_red": dict(base=(0.30, 0.030, 0.020), wear=(0.20, 0.17, 0.155), metal=0, rough=0.52, edge=1.0, scratch=0.85, patch=1.7, mottle=0.45),
    "jp_white": dict(base=(0.62, 0.61, 0.57), wear=(0.32, 0.32, 0.31), metal=0, rough=0.6, edge=0.4, patch=0.6),
    "jp_canvas": dict(base=(0.105, 0.108, 0.068), wear=(0.24, 0.24, 0.17), metal=0, rough=0.92, weave=1.0, edge=0.35, mottle=0.3),
}


def start(G, cname, GX, GZ):
    import kit3; kit3.add_kinds(G)
    G["KINDS"].update(KINDS)
    c = G["coll"](cname, G["W"]); G["clear_coll"](c)
    k = G["_kit"](c, GX=GX, GZ=GZ)
    n = NS(**vars(k)); n.G, n.c, n.k = G, c, k
    for a in ("cut", "both", "fuse", "join", "M", "marker", "loft_plan", "loft_rings", "revolve"): setattr(n, a, G[a])
    n.E = G["ENV"]
    n.P3 = lambda X, Z, x=0.0: (k.u(x), k.Y(X), k.Zc(Z))
    return n


def finish(n, groups, fbx, do, bake, size, sub):
    groups = {g: ([p] if isinstance(p, str) else list(p)) for g, p in groups.items()}
    groups.setdefault("Handle", ["Handle"]); groups.setdefault("End", ["End"])
    for o in n.c.objects:
        if o.name.startswith("At"): groups.setdefault(o.name, [o.name])
    fix_finish(n.G)
    if do: return n.G["finish_hq"](n.c, groups, fbx, sub=sub, size=size, bake=bake)
    ms = [o for o in n.c.objects if o.type == 'MESH']
    per = {}
    for o in ms:
        g = max(((g, len(p)) for g, ps in groups.items() for p in ps if o.name.startswith(p)), key=lambda t: t[1], default=(o.name, 0))[0]
        per[g] = per.get(g, 0) + n.G["tris"]([o])
    return {"objects": len(ms), "tris": n.G["tris"](ms), "groups": per, "left": [o.name for o in ms if o.name.startswith("t")]}


def ends(n, X, Z=0.0):
    n.marker("Handle", n.c, (0, 0, 0)); n.marker("End", n.c, (0, n.Y(X), n.Zc(Z)), 0.05)


def rail(n, name, X0, X1, Z, mat="jp_alu", w=0.84, h=0.34, x=0.0):
    """a real Picatinny rail: dovetail section, slots every 0.394 in"""
    s = w / 0.84
    o = n.F(name, [(x + a * s, Z + b * h / 0.34) for a, b in ((-0.31, -0.02), (0.31, -0.02), (0.31, 0.06), (0.42, 0.16), (0.42, 0.25), (0.33, 0.34), (-0.33, 0.34), (-0.42, 0.25), (-0.42, 0.16), (-0.31, 0.06))], X0, X1, mat=mat, bev=0.0015)
    k = int((X1 - X0 - 0.25) / 0.394)
    off = (X1 - X0 - (k - 1) * 0.394) / 2
    n.cut(o, n.join([n.B("t", (w + 0.3, 0.206, 0.24), X0 + off + i * 0.394, Z + h, x=x) for i in range(k)]))
    o["bevsegs"] = 1
    return o


def rail_side(n, name, X0, X1, x, Z, mat="jp_alu", sgn=1):
    """a short rail standing off a side face (x = the face, sgn = outward)"""
    o = n.F(name, [(x + sgn * b, Z + a) for a, b in ((-0.31, -0.02), (0.31, -0.02), (0.31, 0.06), (0.40, 0.14), (0.40, 0.21), (0.32, 0.28), (-0.32, 0.28), (-0.40, 0.21), (-0.40, 0.14), (-0.31, 0.06))], X0, X1, mat=mat, bev=0.0015)
    k = int((X1 - X0 - 0.2) / 0.394); off = (X1 - X0 - (k - 1) * 0.394) / 2
    n.cut(o, n.join([n.B("t", (0.22, 0.206, 1.1), X0 + off + i * 0.394, Z, x=x + sgn * 0.28) for i in range(k)]))
    o["bevsegs"] = 1
    return o


def screw(n, name, X, Z, x, r=0.10, mat="jp_park", hexa=True, h=0.05):
    """a screw head on a side face with a hex or slot recess"""
    s = 1 if x > 0 else -1
    o = n.PIN(name, r, h, X, Z, x=x, mat=mat, segs=20, bev=0.0015)
    t = n.PIN("t", r * 0.52, 0.06, X, Z, x=x + s * (h / 2 + 0.005), segs=6) if hexa else n.B("t", (0.05, r * 1.7, 0.035), X, Z, x=x + s * h / 2)
    n.cut(o, t)
    return o


def mark(n, name, text, X, Z, x, size, mat="jp_white", sp=1.0):
    """painted marking on a side face; x > 0 = left side (reads with the muzzle to the left), x < 0 = right side"""
    cu = bpy.data.curves.new(name + "_txt", 'FONT')
    for f in FONTS:
        if os.path.exists(f):
            try: cu.font = bpy.data.fonts.load(f, check_existing=True); break
            except Exception: pass
    cu.body, cu.size, cu.resolution_u = text, n.u(size), 1
    cu.align_x = cu.align_y = 'CENTER'; cu.space_character = sp
    tmp = bpy.data.objects.new(name + "_tmp", cu); n.c.objects.link(tmp)
    me = bpy.data.meshes.new_from_object(tmp.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(tmp, do_unlink=True); bpy.data.curves.remove(cu)
    s = 1 if x > 0 else -1
    # text X -> rearward on the left side, forward on the right; text Y -> up; normal -> outward
    R = Matrix(((0, 0, s, n.u(x + s * 0.004)), (s, 0, 0, n.Y(X)), (0, 1, 0, n.Zc(Z)), (0, 0, 0, 1)))
    me.transform(R)
    o = bpy.data.objects.new(name, me); n.c.objects.link(o); o["bev"] = 0.0
    me.materials.append(n.M(mat))
    return o


def secs(n, zs, front, rear, hw, rf=0.3, rr=0.42):
    return [(n.Zc(Z), n.Y(n.lin(front, Z)), n.Y(n.lin(rear, Z)), n.u(n.lin(hw, Z)), n.u(rf), n.u(rr)) for Z in zs]


def grip(n, name, zs, front, rear, hw, mat="grip_stipple", rf=0.32, rr=0.45, cap="jp_poly", flutes=()):
    g = n.loft_plan(name, n.c, secs(n, zs, front, rear, hw, rf, rr), n=8, mat=mat, bev=0.006)
    if flutes: n.cut(g, n.join([n.B("t", (1.9, 0.12, 0.09), n.lin(front, Z) + 0.0, Z) for Z in flutes]))
    zb = min(zs)
    f, r, w = n.lin(front, zb), n.lin(rear, zb), n.lin(hw, zb)
    n.loft_plan(name + "Cap", n.c, [(n.Zc(zb + 0.02), n.Y(f + 0.03), n.Y(r - 0.03), n.u(w + 0.02), n.u(0.26), n.u(0.34)), (n.Zc(zb - 0.14), n.Y(f + 0.01), n.Y(r - 0.01), n.u(w), n.u(0.26), n.u(0.34)), (n.Zc(zb - 0.20), n.Y(f - 0.06), n.Y(r + 0.06), n.u(w - 0.06), n.u(0.22), n.u(0.30))], n=6, mat=cap, bev=0.004)
    return g


def curved_mag(n, name, cx, zs, half, w, mat, rib=None, bend=0.03, z0=-2.0, floor="jp_poly", ribs=(-0.55, 0.0, 0.55), horiz=()):
    """box magazine that curves forward: cx = centre X at z0"""
    def mx(Z): return cx + bend * (z0 - Z) ** 2 * (1 if Z < z0 else 0)
    pts = [(mx(z) + half, z) for z in zs] + [(mx(z) - half, z) for z in reversed(zs)]
    o = n.S(name, pts, w, mat=mat, bev=0.006)
    for sx in (1, -1):
        for d in ribs:
            n.S(name + "Rib", [(mx(z) + d + 0.09, z) for z in zs[1:-1]] + [(mx(z) + d - 0.09, z) for z in reversed(zs[1:-1])], 0.055, x=sx * (w / 2 + 0.012), mat=rib or mat, bev=0.003)
        for z in horiz:
            n.B(name + "Bar", (0.055, half * 1.7, 0.10), mx(z), z, x=sx * (w / 2 + 0.012), mat=rib or mat, bev=0.003)
    zb = zs[-1]; X = mx(zb)
    n.S(name + "Floor", [(X + half + 0.10, zb + 0.10, 0.05), (X + half + 0.16, zb - 0.16, 0.08), (X - half - 0.12, zb - 0.16, 0.08), (X - half - 0.10, zb + 0.10, 0.05)], w + 0.12, mat=floor, bev=0.004)
    return o, mx


def scope(n, X0, X1, Z, r=0.59, obj=(1.0, 2.2), oc=(0.86, 2.0), mat="jp_alu", turret=None, name="Optic", lens="Lens", segs=44, fine=True):
    """a rifle scope: ocular bell, 30 mm tube, objective bell, turrets with knurls, hollow ends"""
    rO, lO = obj; rE, lE = oc
    tb = n.L(name + "Tube", [(X0, rE - 0.05), (X0 + 0.10, rE), (X0 + lE, rE), (X0 + lE + 0.45, r), (X1 - lO - 0.7, r), (X1 - lO, rO), (X1 - 0.10, rO), (X1, rO - 0.05)], Z=Z, mat=mat, segs=segs)
    n.cut(tb, n.L("t", [(X0 - 0.2, rE - 0.16), (X0 + 0.35, rE - 0.16)], Z=Z, segs=segs)); n.cut(tb, n.L("t", [(X1 - 0.8, rO - 0.13), (X1 + 0.3, rO - 0.13)], Z=Z, segs=segs))
    n.L(lens + "Oc", [(X0 + 0.20, rE - 0.17), (X0 + 0.26, rE - 0.17)], Z=Z, mat="glass_dark", bev=0.0, segs=36)
    n.L(lens + "Obj", [(X1 - 0.36, rO - 0.14), (X1 - 0.30, rO - 0.14)], Z=Z, mat="glass_dark", bev=0.0, segs=36)
    zr = n.RV(name + "Zoom", [(X0 + lE * 0.42, rE - 0.02), (X0 + lE * 0.42, rE + 0.07), (X0 + lE * 0.80, rE + 0.07), (X0 + lE * 0.80, rE - 0.02)], Z=Z, mat="rubber", segs=segs)
    n.cut(zr, n.join([n.radial(n.B("t", (0.09, 1.2, 0.09), X0 + lE * 0.6, Z), a, rE + 0.085, Z) for a in range(0, 360, 15 if fine else 24)]))
    n.VL(name + "Throw", [(Z + rE - 0.02, 0.10), (Z + rE + 0.42, 0.13), (Z + rE + 0.46, 0.09)], X0 + lE * 0.61, mat=mat, segs=14)
    T = turret if turret is not None else (X0 + X1) / 2 - 0.2
    n.S(name + "Saddle", [(T - 0.62, Z - r * 0.7, 0.12), (T + 0.62, Z - r * 0.7, 0.12), (T + 0.62, Z + r + 0.10, 0.16), (T - 0.62, Z + r + 0.10, 0.16)], 1.34, mat=mat, bev=0.006)
    d = n.VL(name + "DrumT", [(Z + r + 0.05, 0.42), (Z + r + 0.20, 0.42), (Z + r + 0.22, 0.47), (Z + r + 0.62, 0.47), (Z + r + 0.70, 0.41)], T, mat=mat, segs=30)
    n.cut(d, n.join([n.B("t", (0.05, 0.05, 0.34), T + 0.48 * math.cos(math.radians(a)), Z + r + 0.44, x=0.48 * math.sin(math.radians(a))) for a in range(0, 360, 20 if fine else 36)]))
    for sx, nm in ((-1, "DrumS"), (1, "DrumP")):
        n.PIN(name + nm, 0.42, 0.44, T, Z, x=sx * 0.86, mat=mat, segs=30)
        n.PIN(name + nm + "Cap", 0.34, 0.08, T, Z, x=sx * 1.12, mat="jp_park", segs=26)
    n.VL(name + "Tick", [(Z + r + 0.70, 0.05), (Z + r + 0.705, 0.05)], T - 0.28, mat="jp_white", segs=10)
    return tb


def ring(n, X, Z, Zbase, r=0.59, w=0.72, mat="jp_alu", name="Optic"):
    """a scope ring standing on the rail, split line and four screws"""
    n.RV(name + "Ring", [(X - w / 2, r - 0.01), (X - w / 2, r + 0.13), (X + w / 2, r + 0.13), (X + w / 2, r - 0.01)], Z=Z, mat=mat, segs=36)
    n.S(name + "RingFoot", [(X - w / 2, Zbase), (X + w / 2, Zbase), (X + w / 2, Z - r * 0.4), (X - w / 2, Z - r * 0.4)], 0.86, mat=mat, bev=0.004)
    for sx in (1, -1):
        n.B(name + "RingLug", (0.22, w * 0.92, 0.36), X, Z, x=sx * (r + 0.16), mat=mat, bev=0.004)
        for d in (-0.2, 0.2): n.VL(name + "RingScrew", [(Z + 0.17, 0.065), (Z + 0.23, 0.065)], X + d, x=sx * (r + 0.17), mat="jp_bright", segs=10)


def trigger(n, X, Z, mat="jp_steel", name="RcvTrigger", w=0.26, s=1.0):
    return n.S(name, [(X, Z), (X + 0.32, Z), (X + 0.38, Z - 0.35 * s, 0.10), (X + 0.50, Z - 0.80 * s, 0.10), (X + 0.40, Z - 0.88 * s, 0.05), (X + 0.24, Z - 0.70 * s, 0.10), (X + 0.10, Z - 0.35 * s, 0.12)], w, mat=mat, bev=0.004)


def guard(n, name, X0, X1, Z0, Z1, mat, w=0.50, t=0.20, r=0.35):
    o = n.S(name, [(X0, Z0), (X1, Z0), (X1, Z1, r), (X0, Z1, r)], w, mat=mat, bev=0.005)
    n.cut(o, n.S("t", [(X0 + t, Z0 + 0.3), (X1 - t, Z0 + 0.3), (X1 - t, Z1 + t, r * 0.7), (X0 + t, Z1 + t, r * 0.7)], w + 1))
    return o


def mounts(n, sight=None, muzzle=None, under=None, side=None):
    """attachment points, exported as tiny parts like Handle / End: (X, Z) or (X, Z, x)"""
    for nm, p in (("AtSight", sight), ("AtMuzzle", muzzle), ("AtUnder", under), ("AtSide", side)):
        if p: n.marker(nm, n.c, (n.u(p[2] if len(p) > 2 else 0.0), n.Y(p[0]), n.Zc(p[1])), 0.05)


AT = {"AtSight": "AtSight", "AtMuzzle": "AtMuzzle", "AtUnder": "AtUnder", "AtSide": "AtSide"}


def flipsight(n, name, X, Z, rear=True, mat="jp_steel"):
    """flip-up iron sight, standing"""
    n.S(name + "Base", [(X - 0.55, Z), (X + 0.55, Z), (X + 0.55, Z + 0.26, 0.08), (X - 0.55, Z + 0.26, 0.08)], 0.92, mat=mat, bev=0.004)
    o = n.F(name + "Leaf", [(-0.34, Z + 0.20), (0.34, Z + 0.20), (0.34, Z + 1.02, 0.10), (0.22, Z + 1.30, 0.10), (-0.22, Z + 1.30, 0.10), (-0.34, Z + 1.02, 0.10)], X - 0.10, X + 0.10, mat=mat, bev=0.003)
    if rear:
        n.cut(o, n.L("t", [(X - 0.3, 0.075), (X + 0.3, 0.075)], Z=Z + 0.98, segs=18))
        n.cut(o, n.B("t", (0.30, 0.5, 0.30), X, Z + 0.52))
    else:
        n.cut(o, n.B("t", (0.44, 0.5, 0.80), X, Z + 1.02))
        n.VL(name + "Post", [(Z + 0.55, 0.05), (Z + 0.98, 0.040)], X, mat="jp_bright", segs=10)
    n.PIN(name + "Pin", 0.07, 1.02, X, Z + 0.17, mat="jp_bright", segs=12)
    return o


def fix_finish(G):
    """finish_hq treats only Handle and End as markers: teach it the attachment points too"""
    src = G.get("_jp3_patched")
    if src: return
    import types, re, inspect
    code = bpy.data.texts["hq_tools"].as_string()
    a = code.index("def finish_hq("); b = code.index("\ndef bake_set(")
    f = code[a:b].replace('if o.name not in ("Handle", "End"): bevel_obj(o)', 'if o.name not in ("Handle", "End") and not o.name.startswith(("At", "Eye_", "Tip_")): bevel_obj(o)')
    f = f.replace('if g not in ("Handle", "End"):', 'if g not in ("Handle", "End") and not g.startswith(("At", "Eye_", "Tip_")):')
    H = G["H"] if isinstance(G.get("H"), dict) else G
    exec(f, H); G["finish_hq"] = H["finish_hq"]; G["_jp3_patched"] = True


class restyle:
    """run an older builder in the house style: its finishes are swapped for the shared ones (skins still map on top)"""
    def __init__(self, G, mapping): self.G, self.m = G, mapping
    def __enter__(self):
        import kit3; kit3.add_kinds(self.G); self.G["KINDS"].update(KINDS)
        G, mp = self.G, self.m
        self.old = G["M"]; self.oldH = G["H"]["M"] if isinstance(G.get("H"), dict) else None
        def M2(kind, checker=0.0, ribs=0.0): return self.old(mp.get(kind, kind), checker, ribs)
        G["M"] = M2
        if self.oldH is not None: G["H"]["M"] = M2
        return self
    def __exit__(self, *a):
        self.G["M"] = self.old
        if self.oldH is not None: self.G["H"]["M"] = self.oldH
