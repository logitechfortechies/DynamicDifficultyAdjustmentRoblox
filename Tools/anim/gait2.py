# gait2.py - general R6 gait builder: any direction, strafe shuffle, limp, crouch, held weapons (Dec 15 2026)
# Kept as the text block "gait2" inside TLN_R6_Anims.blend. Uses the rig / FK in anim_tools.
#
# Conventions (same as the game's clips, so LocoBlend keeps working):
#   phase u in [0,1); the LEFT foot strikes at u = 0.25 (forward travel); right at 0.25 + betaL.
#   Backward travel is the forward gait played in reverse about u = 0.25, so a switch between
#   forward and backward clips at the same phase finds the feet where they were.
import math
from mathutils import Matrix, Vector, Euler
import anim_tools as AT

D2R = AT.D2R

# ---------------------------------------------------------------- foot geometry (straight R6 legs)
def h_fwd(p):  return 2 * math.cos(p) + 0.5 * math.sin(abs(p))          # hip height over the contact edge
def G_fwd(p):  return 2 * math.sin(p) + (1 if p >= 0 else -1) * 0.5 * (1 - math.cos(p))
def G_out(p):  return 2 * math.sin(p) + ((1 - math.cos(p)) if p > 0 else 0.0)   # sideways, + = outward

def inv(fn, g, lo=-1.55, hi=1.55):
    for _ in range(60):
        mid = (lo + hi) / 2
        if fn(mid) < g: lo = mid
        else: hi = mid
    return (lo + hi) / 2

def hermite(p0, m0, p1, m1, s):
    s2, s3 = s * s, s * s * s
    return (2 * s3 - 3 * s2 + 1) * p0 + (s3 - 2 * s2 + s) * m0 + (-2 * s3 + 3 * s2) * p1 + (s3 - s2) * m1

def wrap(u): return u - math.floor(u)

def lift_curve(s, peak):
    w = 0.5 * s / peak if s < peak else 0.5 + 0.5 * (s - peak) / (1 - peak)
    return math.sin(math.pi * w) ** 2

# ---------------------------------------------------------------- one leg
def leg_walk(v, A, beta, tan, lift, peak):
    """forward-type cycle. v = phase since this leg's strike. -> (angle, lift, stance)"""
    v = wrap(v)
    GA = G_fwd(A)
    if v < beta:
        return inv(G_fwd, GA * (1 - 2 * v / beta)), 0.0, True
    s = (v - beta) / (1 - beta)
    m = -2 * GA / (beta * h_fwd(A)) * (1 - beta) * tan
    return hermite(-A, m, A, m, s), lift * lift_curve(s, peak), False

def leg_shuffle(v, A, lead, tan, lift, peak):
    """sideways shuffle: each leg steps twice per cycle. -> (outward angle, lift, stance)
    lead leg: lands out and rolls in; trail leg: pushes from under the hip out."""
    GA = G_out(A)
    if lead:
        v = wrap((v - 0.25) * 2)
        if v < 0.5:
            s = v / 0.5
            return inv(G_out, GA * (1 - s), -0.5, 1.55), 0.0, True
        s = (v - 0.5) / 0.5
        m = -A * tan
        return hermite(0, m, A, m, s), lift * lift_curve(s, peak), False
    v = wrap(v * 2)
    if v < 0.5:
        s = v / 0.5
        return inv(G_out, GA * s, -0.5, 1.55), 0.0, True
    s = (v - 0.5) / 0.5
    m = A * tan
    return hermite(A, m, 0, m, s), lift * lift_curve(s, peak), False

# ---------------------------------------------------------------- whole-body cycle
def leg_lat(P, leg):
    d = P[leg].to_3x3() @ Vector((0, -1, 0))
    return math.atan2(d.x, -d.y)

def calibrate():
    S = AT.calibrate()
    for side, hip, leg, sh, arm in (("R", "Right Hip", "Right Leg", "Right Shoulder", "Right Arm"),
                                    ("L", "Left Hip", "Left Leg", "Left Shoulder", "Left Arm")):
        S["hiplat" + side] = 1 if leg_lat(AT.fk({hip: AT.xf((10, 0, 0))}), leg) > 0 else -1
        S["armlat" + side] = 1 if leg_lat(AT.fk({sh: AT.xf((10, 0, 0))}), arm) > 0 else -1
    return S

def euler_deg(m):
    e = m.to_euler('XYZ')
    return [e.x / D2R, e.y / D2R, e.z / D2R]

def base_from_old(clip):
    """mean local euler (deg) and position of every pose of an old clip"""
    out = {}
    for pose in AT.POSE_OF.values():
        ms = [AT.cf_from(k["p"][pose]["c"]) for k in clip["keys"] if pose in k["p"]]
        if not ms:
            continue
        eu = [euler_deg(m) for m in ms]
        out[pose] = {"rot": [sum(e[i] for e in eu) / len(eu) for i in range(3)],
                     "pos": [sum(m.translation[i] for m in ms) / len(ms) for i in range(3)]}
    return out

def build(g, S, samples, old=None):
    """-> (frames: list of joint->Transform over one cycle, rows: per-sample channel values)"""
    n = samples
    D = g["D"] = g["frames"] / AT.FPS
    V = g["V"]
    th = g.get("dir", 0) * D2R
    mode = g.get("mode", "walk")
    rev = math.cos(th) < -1e-6
    base = base_from_old(old) if (old and g.get("use_old_base")) else {}
    c = g.get("coverage", 0.9)
    if mode == "walk":
        bL = g.get("betaL", g.get("beta", 0.5))
        bR = g.get("betaR", 1 - bL if "betaL" in g else bL)
        sR = g.get("strikeR", 0.25 + (bL if "betaL" in g else 0.5))   # right strike phase
        AL = inv(G_fwd, c * V * bL * D / 2)
        AR = inv(G_fwd, c * V * bR * D / 2)
        g["A"] = [round(AL / D2R, 1), round(AR / D2R, 1)]
    else:
        AS = inv(G_out, c * V * D / 4, 0, 1.55)
        g["A"] = [round(AS / D2R, 1)]
        sR = 0.75
    kf, kl = abs(math.cos(th)), math.sin(th) * (-1 if rev else 1)
    rows = []
    for i in range(n):
        u = i / n
        ue = wrap(0.5 - u) if rev else u
        r = {"u": u, "ue": ue}
        if mode == "walk":
            pL, lL, stL = leg_walk(ue - 0.25, AL, bL, g["swing_tan"], g.get("liftL", g["lift"]), g["lift_peak"])
            pR, lR, stR = leg_walk(ue - sR, AR, bR, g["swing_tan"], g.get("liftR", g["lift"]), g["lift_peak"])
            r.update(fL=pL * kf, fR=pR * kf, lL=pL * kl, lR=pR * kl, liftL=lL, liftR=lR, stL=stL, stR=stR)
        else:
            left = g["dir"] < 0
            oL, lL, stL = leg_shuffle(u, AS, left, g["swing_tan"], g["lift"], g["lift_peak"])
            oR, lR, stR = leg_shuffle(u, AS, not left, g["swing_tan"], g["lift"], g["lift_peak"])
            fw = g.get("shuffle_fwd", 0) * D2R
            r.update(fL=fw * math.cos(4 * math.pi * u), fR=fw * math.cos(4 * math.pi * (u + 0.25)),
                     lL=-oL, lR=oR, liftL=lL, liftR=lR, stL=stL, stR=stR)
        w2 = 4 * math.pi * (ue - 0.25 - g.get("wobble_lag", 0.04))
        r["lean"] = g.get("lean", 0) + g.get("pitch_wobble", 0) * math.cos(w2)
        r["twist"] = g.get("twist", 0) * math.cos(2 * math.pi * (ue - 0.25 - 0.02)) * kf
        if mode == "walk":
            r["sway"] = -g.get("sway", 0) * math.sin(2 * math.pi * (ue - 0.25 - 0.03))
            r["roll"] = -g.get("roll", 0) * math.sin(2 * math.pi * (ue - 0.25 - 0.06)) + g.get("roll_base", 0)
        else:
            sg = 1 if g["dir"] > 0 else -1
            r["sway"] = g.get("sway", 0) * math.cos(4 * math.pi * (u - 0.05)) * sg
            r["roll"] = sg * g.get("roll_base", 0) + g.get("roll", 0) * math.cos(4 * math.pi * (u - 0.1)) * sg
        amp = g.get("arm_amp", 0)
        r["armR"] = amp * math.cos(2 * math.pi * (ue - 0.25 - g.get("arm_lag", 0.06))) * (kf if mode == "walk" else 0.3) + g.get("arm_fwd", 0)
        r["armL"] = amp * math.cos(2 * math.pi * (ue - 0.25 - (sR - 0.25) - g.get("arm_lag", 0.06))) * (kf if mode == "walk" else 0.3) + g.get("arm_fwd", 0)
        r["bounce"] = math.cos(w2)
        rows.append(r)
    # bob: the planted foot sits on the ground (solve) or a fixed crouch height (fixed)
    if g.get("ground", "solve") == "solve":
        for r in rows:
            P = AT.fk(pose(r, g, S, 0.0, base))
            r["yL"] = AT.foot_low(P, "Left Leg")[0]
            r["yR"] = AT.foot_low(P, "Right Leg")[0]
        raw = []
        for r in rows:
            cands = ([-r["yL"]] if r["stL"] else []) + ([-r["yR"]] if r["stR"] else [])
            raw.append(max(cands) if cands else None)
        base_raw = list(raw)
        for i in range(n):
            if base_raw[i] is None:
                a = i
                while base_raw[a % n] is None: a -= 1
                b = i
                while base_raw[b % n] is None: b += 1
                va, vb = base_raw[a % n], base_raw[b % n]
                da = va - base_raw[(a - 1) % n] if base_raw[(a - 1) % n] is not None else 0
                db = base_raw[(b + 1) % n] - vb if base_raw[(b + 1) % n] is not None else 0
                span = b - a
                s = (i - a) / span
                raw[i] = hermite(va, da * span, vb, db * span, s) + g.get("flight_rise", 0) * math.sin(math.pi * s)
        bob = AT.periodic_blur(raw, g.get("blur", 0.03))
    else:
        bob = [-g.get("root_drop", 0) + g.get("bob_amp", 0) * r["bounce"] for r in rows]
    frames = []
    for r, b in zip(rows, bob):
        r["bob"] = b
        frames.append(pose(r, g, S, b, base))
    return frames, rows

def pose(r, g, S, bob, base):
    T = {}
    tb = base.get("Torso", {}).get("rot", [0, 0, 0]) if g.get("keep_torso") else [0, 0, 0]
    ka = g.get("keep_torso_axes", (1, 1, 1))           # e.g. drop a kept roll that tips the hips
    tb = [tb[0] * ka[0], tb[1] * ka[1], tb[2] * ka[2]]
    rb = [0, 0, 0]
    ax, sg = S["bob"]; rb[ax] += sg * bob
    ax, sg = S["sway"]; rb[ax] += sg * r["sway"]
    T["RootJoint"] = AT.xf((tb[0] + S["lean"] * r["lean"], tb[1] + S["roll"] * r["roll"],
                            tb[2] + S["twist"] * r["twist"]), rb)
    hb = base.get("Head", {}).get("rot", [0, 0, 0]) if g.get("keep_head") else [0, 0, 0]
    # the head undoes most of the torso lean (kept poses already include their own), then nods
    # a little just after each foot strike
    keep = (r["lean"] - g.get("lean", 0)) * 0.5 if g.get("keep_head") else r["lean"] * g.get("head_lean_keep", 0.6)
    nod = -keep + g.get("head_nod", 0) * math.cos(4 * math.pi * (r["ue"] - 0.25 - 0.08))
    T["Neck"] = AT.xf((hb[0] + S["nod"] * nod, hb[1] + S["nroll"] * (-0.5 * r["roll"]),
                       hb[2] + S["nyaw"] * (-g.get("head_counter", 0.8) * r["twist"])))
    Troot = T["RootJoint"]
    adduct = g.get("adduct_max", 5) * D2R
    for side, hip, leg, sh, arm in (("L", "Left Hip", "Left Leg", "Left Shoulder", "Left Arm"),
                                    ("R", "Right Hip", "Right Leg", "Right Shoulder", "Right Arm")):
        out_sign = -1 if side == "L" else 1                  # +X is outward for the right leg
        f = r["f" + side] + g.get("leg_base", 0) * D2R
        lat = r["l" + side] + out_sign * g.get("leg_out", 1.5) * D2R
        # never swing a leg in through the other one
        if side == "L": lat = min(lat, adduct)
        else: lat = max(lat, -adduct)
        lift = [0, 0, 0]
        ax, sg = S["lift" + side]; lift[ax] += sg * r["lift" + side]
        z = f / D2R * S["hipfwd" + side]
        x = lat / D2R * S["hiplat" + side]
        for _ in range(4):
            T[hip] = AT.xf((x, 0, z), lift)
            P = AT.fk({"RootJoint": Troot, hip: T[hip]})
            z += (f - AT.leg_angle(P, leg)) / D2R * S["hipfwd" + side]
            x += (lat - leg_lat(P, leg)) / D2R * S["hiplat" + side]
        T[hip] = AT.xf((x, 0, z), lift)
        if g.get("arms") == "fixed" and arm in base:
            ar = base[arm]["rot"]
            sway = g.get("arm_sway", 0) * r["bounce"]
            T[sh] = AT.xf((ar[0], ar[1], ar[2] + S["armfwd" + side] * sway))
        else:
            a = r["arm" + side] * D2R
            al = out_sign * g.get("arm_out", 4) * D2R
            za = a / D2R * S["armfwd" + side]
            xa = al / D2R * S["armlat" + side]
            for _ in range(4):
                T[sh] = AT.xf((xa, 0, za))
                P = AT.fk({"RootJoint": Troot, sh: T[sh]})
                za += (a - AT.leg_angle(P, arm)) / D2R * S["armfwd" + side]
                xa += (al - leg_lat(P, arm)) / D2R * S["armlat" + side]
            T[sh] = AT.xf((xa, 0, za))
        if g.get("fixed_arm") == arm and arm in base:      # e.g. the hurt clips' arm clutching the side
            ar = base[arm]["rot"]
            T[sh] = AT.xf(tuple(ar))
    return T

# ---------------------------------------------------------------- metrics (any travel direction)
def metrics(frames, V, D, dirdeg=0):
    n = len(frames)
    dt = D / n
    th = dirdeg * D2R
    vg = Vector((-math.sin(th), 0, math.cos(th))) * V     # ground velocity seen by a character in place
    Ps = [AT.fk(T) for T in frames]
    slips, sinks, floats, clear = [], [], [], []
    for i in range(n):
        P0, P1 = Ps[i], Ps[(i + 1) % n]
        lows = {leg: AT.foot_low(P0, leg) for leg in ("Left Leg", "Right Leg")}
        low_leg = min(lows, key=lambda k: lows[k][0])
        y = lows[low_leg][0]
        sinks.append(min(0.0, y)); floats.append(max(0.0, y))
        # slide of the planted foot: of the feet touching the ground (within 0.04 of the lowest),
        # the one holding still is the one carrying the weight
        best = None
        for leg, (yy, p) in lows.items():
            if yy > y + 0.04:
                continue
            loc = P0[leg].inverted() @ p
            v = (P1[leg] @ loc - p) / dt
            s = math.hypot(v.x - vg.x, v.z - vg.z) / V
            best = s if best is None else min(best, s)
        if y < 0.04:                                         # in flight nothing can slide
            slips.append(best)
        other = "Right Leg" if low_leg == "Left Leg" else "Left Leg"
        clear.append(lows[other][0])
    return dict(slip_mean=round(sum(slips) / len(slips) * 100, 1), slip_max=round(max(slips) * 100, 1),
                sink=round(min(sinks), 3), float_max=round(max(floats), 3),
                float_mean=round(sum(floats) / n, 3), swing_clear_min=round(min(clear), 3))

def metrics_old(clip, V, dirdeg=0):
    L = AT.clip_length(clip)
    n = max(16, int(round(L * AT.FPS)))
    return metrics([AT.eval_clip(clip, L * i / n) for i in range(n)], V, L, dirdeg)
