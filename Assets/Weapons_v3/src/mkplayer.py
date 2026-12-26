# mkplayer.py (Dec 25 2026) - player versions of the three soldier rifles: bare rail, own iron sights, a mount for every
# attachment (AtSight, AtMuzzle, AtUnder, AtSide), a long magazine (MagExt). The AK-12's launcher becomes an attachment.
#   python mkplayer.py   -> ak12p.py, qbz191p.py, stv215p.py
import os, re
H = os.path.dirname(os.path.abspath(__file__))


def make(src, out, cname, new, reps, drop=()):
    s = open(os.path.join(H, src), encoding="utf8").read()
    lines = []
    for ln in s.split("\n"):
        ind = ln[:len(ln) - len(ln.lstrip())]
        if drop and ind and not ln.strip().startswith("return") and any(d in ln for d in drop):
            # statements on one line are split by '; ' at depth 0
            parts, depth, cur, q = [], 0, "", None
            for ch in ln.strip():
                if q:
                    cur += ch
                    if ch == q: q = None
                    continue
                if ch in "\"'": q = ch
                if ch in "([{": depth += 1
                if ch in ")]}": depth -= 1
                if ch == ";" and depth == 0: parts.append(cur.strip()); cur = ""
                else: cur += ch
            if cur.strip(): parts.append(cur.strip())
            if parts and parts[0].startswith("for ") and any(d in ln for d in drop): continue
            keep = [p for p in parts if not any(d in p for d in drop)]
            if keep: lines.append(ind + "; ".join(keep))
            continue
        lines.append(ln)
    s = "\n".join(lines)
    for a, b in [('CNAME = "%s"' % cname, 'CNAME = "%s"' % new), ('"%s.fbx"' % cname, '"%s.fbx"' % new)] + reps:
        assert s.count(a) == 1, (out, a, s.count(a))
        s = s.replace(a, b)
    open(os.path.join(H, out), "w", encoding="utf8").write(s)
    print("wrote", out, len(s))


UNDER = '''    jp3.rail(n, "RailUnder", %s, %s, %s, mat=AL)
    for o in [o for o in n.c.objects if o.name == "RailUnder"]:
        for v in o.data.vertices: v.co.z = 2 * n.Zc(%s) - v.co.z
        o.data.flip_normals()
'''

# ---- QBZ-191: flash hider instead of the can, no built-in optic or foregrip
make("qbz191.py", "qbz191p.py", "QBZ191", "QBZ191P", [
    ("for X in (9.0, 11.05, 13.10, 15.10)", "for X in (9.0, 11.05, 13.10)"),
    ("(19.4, 0.33), (19.4, 0.16)]", "(21.0, 0.33), (21.0, 0.16)]"),
    ('    jp3.ends(n, 26.60)\n', UNDER % ("9.6", "14.4", "-1.02", "-1.02") +
     '    jp3.rail_side(n, "RailSide", 15.0, 16.8, 0.76, 0.02, mat=AL)\n'
     '    jp3.flipsight(n, "SightRear", 1.05, 1.21, True); jp3.flipsight(n, "SightFront", 16.25, 1.21, False)\n'
     '    L("BrlNut", [(20.05, 0.40), (20.50, 0.40)], mat=BR, segs=6)\n'
     '    fh = RV("MzHider", [(20.45, 0.17), (20.45, 0.44), (20.70, 0.47), (22.60, 0.47), (22.75, 0.42), (22.75, 0.25)], mat=ST, segs=36)\n'
     '    cut(fh, join([radial(B("t", (0.15, 1.35, 0.6), 21.70, 0.0), a, 0.44, 0.0) for a in (30, 90, 150, 210, 270, 330)])); L("DarkBore", [(22.45, 0.24), (22.50, 0.24)], mat="dark", bev=0.0, segs=20)\n'
     '    jp3.curved_mag(n, "MagExtBody", 6.60, [-1.6, -2.3, -3.1, -3.9, -4.7, -5.5, -6.3, -7.1, -7.9], 1.08, 0.82, PG, bend=0.040, z0=-2.0, horiz=(-3.2, -4.1, -5.0, -5.9, -6.8), ribs=(-0.60, 0.60), floor=PO)\n'
     '    jp3.mounts(n, sight=(4.6, 1.23), muzzle=(20.45, 0.0), under=(12.0, -1.36), side=(15.9, 0.02, 1.04))\n'
     '    jp3.ends(n, 22.80)\n'),
    ('"Handguard": ["Hg", "Fore"]', '"Handguard": "Hg", "Sights": "Sight"'),
    ('"Bolt": ["Bolt", "Charge", "Port"]', '"Bolt": "Bolt", "Charge": "Charge", "Port": "Port"'),
    ('"Mag": "MagBody", "Optic": "Optic", "Lens": "Lens", ', '"Mag": "MagBody", "MagExt": "MagExt", '),
], drop=("MzCan", "sp, join", "DarkBore", '"Optic', '"Lens', 'OpticBody', '"ForeGrip"', "cut(o, L("))

# ---- STV-215: muzzle brake instead of the can, no red dot, no angled grip
make("stv215.py", "stv215p.py", "STV215", "STV215P", [
    ("(17.2, 0.36), (17.2, 0.17)]", "(19.0, 0.34), (19.0, 0.17)]"),
    ('    jp3.ends(n, 23.25)\n',
     '    jp3.flipsight(n, "SightRear", 1.45, 1.30, True)\n'
     '    RV("BrlCollar", [(16.55, 0.33), (16.55, 0.46), (16.95, 0.46), (16.95, 0.33)], mat=PK, segs=28)\n'
     '    mz = RV("MzBrake", [(18.30, 0.17), (18.30, 0.46), (18.55, 0.54), (20.55, 0.54), (20.75, 0.47), (20.75, 0.20)], mat=ST, segs=40)\n'
     '    cut(mz, join([S("t", [(X, -0.20, 0.10), (X + 0.40, -0.20, 0.10), (X + 0.40, 0.24, 0.10), (X, 0.24, 0.10)], 0.9, x=sx * 0.56) for sx in (1, -1) for X in (18.95, 19.60, 20.20)])); cut(mz, VL("t", [(-0.1, 0.09), (0.9, 0.09)], 19.45, segs=14)); L("DarkBore", [(20.60, 0.19), (20.70, 0.19)], mat="dark", bev=0.0, segs=20)\n'
     '    jp3.curved_mag(n, "MagExtBody", 7.32, [-0.95, -1.7, -2.6, -3.5, -4.4, -5.3, -6.2, -7.1, -8.0, -8.8], 1.16, 0.96, PK, bend=0.060, z0=-1.2, ribs=(-0.55, 0.0, 0.55), horiz=(-7.6,), floor=PK)\n'
     '    jp3.mounts(n, sight=(5.2, 1.32), muzzle=(18.30, 0.0), under=(12.6, -1.50), side=(12.6, -0.18, 1.02))\n'
     '    jp3.ends(n, 20.80)\n'),
    ('"Handguard": ["Hg", "Fore"]', '"Handguard": "Hg"'),
    ('"Bolt": ["Bolt", "Charge"]', '"Bolt": "Bolt", "Charge": "Charge"'),
    ('"Mag": "MagBody", "Optic": "Optic", "Lens": "Lens", ', '"Mag": "MagBody", "MagExt": "MagExt", '),
], drop=("MzCan", "MzKnurl", "sp, join", "DarkBore", '"Optic', '"Lens', 'OpticTube', '"ForeGrip"'))

# ---- AK-12: the launcher is an attachment of its own (group Launcher), no built-in holo sight
make("ak12.py", "ak12p.py", "AK12", "AK12P", [
    ('L("DarkTube", [(14.62, 0.79), (14.80, 0.79)]', 'L("GlDark", [(14.62, 0.79), (14.80, 0.79)]'),
    ('    jp3.mounts(n, sight=(4.75, 1.32), muzzle=(26.45, 0.0), side=(13.1, 0.02, 1.08))\n', UNDER % ("10.9", "14.3", "-1.14", "-1.14") +
     '    jp3.flipsight(n, "SightRear", 1.35, 1.30, True)\n'
     '    jp3.curved_mag(n, "MagExtBody", 7.36, [-0.95, -1.7, -2.6, -3.5, -4.4, -5.3, -6.2, -7.1, -8.0, -8.8], 1.16, 0.98, PO, bend=0.038, z0=-1.2, ribs=(-1.0, 0.0, 1.0), horiz=(-2.4, -3.4, -4.4, -5.4, -6.4, -7.4), floor=PO)\n'
     '    jp3.mounts(n, sight=(4.75, 1.32), muzzle=(22.45, 0.0), under=(12.6, -1.48), side=(13.1, 0.02, 1.08))\n'),
    ('"Mag": ["MagBody", "MagBar"], "Launcher": "Gl", "Optic": "Optic", "Lens": "Lens", ', '"Mag": ["MagBody", "MagBar"], "MagExt": "MagExt", "Launcher": "Gl", '),
], drop=('"Optic', '"Lens', "cut(hd,"))
