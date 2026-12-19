# anim_tools.py - The Last Noobian R6 animation tools for Blender (Dec 15 2026)
# Kept as the text block "anim_tools" inside Assets\Animations\TLN_R6_Anims.blend.
#
# Coordinates: Roblox (x, y, z) with y up and the character facing -z. Blender maps them as
# (x, y, z)_blender = (-x, z, y)_roblox (the same mapping as the asset pipeline), so the
# character faces -Y in Blender with its right at -X.
# Every Motor6D is a bone whose rest frame is Part0 * C0, so a pose bone's matrix_basis is
# exactly the Motor6D.Transform (same numbers) and a KeyframeSequence Pose.CFrame.
import bpy, json, math, os
from mathutils import Matrix, Vector, Euler, Quaternion

ROOT = r"C:\Users\ACER\Documents\TheLastNoobian"
ANIM = os.path.join(ROOT, "Assets", "Animations")
SRC = os.path.join(ANIM, "src")
FPS = 30
D2R = math.pi / 180

M3 = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))      # roblox <-> blender (its own inverse)
M4 = M3.to_4x4()

def cf(x, y, z, *r):
    if not r:
        r = (1, 0, 0, 0, 1, 0, 0, 0, 1)
    return Matrix(((r[0], r[1], r[2], x), (r[3], r[4], r[5], y), (r[6], r[7], r[8], z), (0, 0, 0, 1)))

def cf_from(c):        # 12 CFrame components -> Matrix
    return cf(*c)

def cf_comps(m):       # Matrix -> 12 CFrame components (rounded)
    return [round(v, 5) for v in (m[0][3], m[1][3], m[2][3], m[0][0], m[0][1], m[0][2],
                                   m[1][0], m[1][1], m[1][2], m[2][0], m[2][1], m[2][2])]

RJ = cf(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)
NK = (-1, 0, 0, 0, 0, 1, 0, 1, 0)
RS = (0, 0, 1, 0, 1, 0, -1, 0, 0)
LS = (0, 0, -1, 0, 1, 0, 1, 0, 0)
# bone (Motor6D) -> part0, part1 (= KeyframeSequence pose name), C0, C1
JOINTS = {
    "RootJoint":      ("HumanoidRootPart", "Torso", RJ, RJ),
    "Neck":           ("Torso", "Head", cf(0, 1, 0, *NK), cf(0, -0.5, 0, *NK)),
    "Right Shoulder": ("Torso", "Right Arm", cf(1, 0.5, 0, *RS), cf(-0.5, 0.5, 0, *RS)),
    "Left Shoulder":  ("Torso", "Left Arm", cf(-1, 0.5, 0, *LS), cf(0.5, 0.5, 0, *LS)),
    "Right Hip":      ("Torso", "Right Leg", cf(1, -1, 0, *RS), cf(0.5, 1, 0, *RS)),
    "Left Hip":       ("Torso", "Left Leg", cf(-1, -1, 0, *LS), cf(-0.5, 1, 0, *LS)),
}
ORDER = ["RootJoint", "Neck", "Right Shoulder", "Left Shoulder", "Right Hip", "Left Hip"]
POSE_OF = {j: JOINTS[j][1] for j in JOINTS}
JOINT_OF = {v: k for k, v in POSE_OF.items()}
SIZES = {"Torso": (2, 2, 1), "Head": (2, 1, 1), "Right Arm": (1, 2, 1), "Left Arm": (1, 2, 1),
         "Right Leg": (1, 2, 1), "Left Leg": (1, 2, 1)}
HRP_REST = cf(0, 3, 0)

# ---------------------------------------------------------------- forward kinematics (roblox)
def fk(T, hrp=HRP_REST):
    """T: joint -> 4x4 Transform. Returns part -> world CFrame (roblox)."""
    P = {"HumanoidRootPart": hrp}
    for j in ORDER:
        p0, p1, c0, c1 = JOINTS[j]
        t = T.get(j) or Matrix.Identity(4)
        P[p1] = P[p0] @ c0 @ t @ c1.inverted()
    return P

def xf(rot_deg=(0, 0, 0), pos=(0, 0, 0)):
    m = Euler([a * D2R for a in rot_deg], 'XYZ').to_matrix().to_4x4()
    m.translation = Vector(pos)
    return m

def foot_low(P, leg):
    """lowest point of a leg box: (y, point)"""
    m = P[leg]
    best = None
    for sx in (-0.5, 0.5):
        for sz in (-0.5, 0.5):
            p = m @ Vector((sx, -1, sz))
            if best is None or p.y < best[0]:
                best = (p.y, p)
    return best

def leg_angle(P, leg):
    """world swing angle of a leg (radians, forward positive)"""
    d = P[leg].to_3x3() @ Vector((0, -1, 0))
    return math.atan2(-d.z, -d.y)

def look(P, part):
    return P[part].to_3x3() @ Vector((0, 0, -1))

# ---------------------------------------------------------------- sign calibration
def calibrate():
    """Which way each joint axis moves things, measured on the rig itself."""
    S = {}
    def ang(j, ax, deg):
        r = [0, 0, 0]; r[ax] = deg
        return fk({j: xf(r)})
    base = fk({})
    for side, hip, sh, leg, arm in (("R", "Right Hip", "Right Shoulder", "Right Leg", "Right Arm"),
                                    ("L", "Left Hip", "Left Shoulder", "Left Leg", "Left Arm")):
        S["hipfwd" + side] = 1 if leg_angle(ang(hip, 2, 10), leg) > 0 else -1
        out = abs(ang(hip, 0, 10)[leg].translation.x) > abs(base[leg].translation.x)
        S["hipout" + side] = 1 if out else -1
        S["armfwd" + side] = 1 if leg_angle(ang(sh, 2, 10), arm) > 0 else -1
        out = abs(ang(sh, 0, 10)[arm].translation.x) > abs(base[arm].translation.x)
        S["armout" + side] = 1 if out else -1
    S["lean"] = 1 if ang("RootJoint", 0, 10)["Head"].translation.z < base["Head"].translation.z else -1
    S["roll"] = 1 if ang("RootJoint", 1, 10)["Head"].translation.x > base["Head"].translation.x else -1
    S["twist"] = 1 if look(ang("RootJoint", 2, 10), "Torso").x > 0 else -1
    S["nod"] = 1 if look(ang("Neck", 0, 10), "Head").y < 0 else -1
    S["nyaw"] = 1 if look(ang("Neck", 2, 10), "Head").x > 0 else -1
    S["nroll"] = 1 if ang("Neck", 1, 10)["Head"].translation.x > base["Head"].translation.x else -1
    # translation axes of the root joint and the hips (index, sign) for world up / right
    def tr_axis(j, part, comp):
        best = None
        for ax in range(3):
            p = [0, 0, 0]; p[ax] = 1
            d = fk({j: xf((0, 0, 0), p)})[part].translation - base[part].translation
            v = d[comp]
            if best is None or abs(v) > abs(best[1]):
                best = (ax, v)
        return (best[0], 1 if best[1] > 0 else -1)
    S["bob"] = tr_axis("RootJoint", "Torso", 1)
    S["sway"] = tr_axis("RootJoint", "Torso", 0)
    S["surge"] = tr_axis("RootJoint", "Torso", 2)      # +z = back
    S["liftR"] = tr_axis("Right Hip", "Right Leg", 1)
    S["liftL"] = tr_axis("Left Hip", "Left Leg", 1)
    return S

# ---------------------------------------------------------------- old clips (KeyframeSequence data)
def load_old(path=os.path.join(SRC, "clips_old.json")):
    with open(path, encoding="utf-8") as fh:
        data = json.load(fh)
    return {c["name"]: c for c in data}

def clip_length(clip):
    return max(k["t"] for k in clip["keys"])

def eval_clip(clip, t):
    """Transforms of an old clip at time t (looped), linear pos / slerp rot like Roblox."""
    keys = clip["keys"]
    L = clip_length(clip)
    if L > 0:
        t = t % L if clip.get("loop", True) else min(max(t, 0), L)   # one-shots hold their last pose
    T = {}
    for pose in POSE_OF.values():
        ks = [k for k in keys if pose in k["p"]]
        if not ks:
            continue
        k1 = next((k for k in ks if k["t"] >= t), ks[-1])
        k0 = next((k for k in reversed(ks) if k["t"] <= t), ks[0])
        a = 0 if k1["t"] == k0["t"] else (t - k0["t"]) / (k1["t"] - k0["t"])
        m0, m1 = cf_from(k0["p"][pose]["c"]), cf_from(k1["p"][pose]["c"])
        if k0["p"][pose].get("es") == "Constant":
            a = 0
        q = m0.to_quaternion().slerp(m1.to_quaternion(), a)
        m = q.to_matrix().to_4x4()
        m.translation = m0.translation.lerp(m1.translation, a)
        T[JOINT_OF[pose]] = m
    return T

# ---------------------------------------------------------------- gait model
def hgt(phi):              # hip-to-contact height of a straight R6 leg with a 1-stud-deep foot
    return 2 * math.cos(phi) + 0.5 * math.sin(abs(phi))

def G(phi):                # distance rolled under the hip from vertical to phi (no slip)
    s = 1 if phi >= 0 else -1
    return 2 * math.sin(phi) + s * 0.5 * (1 - math.cos(phi))

def Ginv(g):
    lo, hi = -1.55, 1.55
    for _ in range(60):
        mid = (lo + hi) / 2
        if G(mid) < g: lo = mid
        else: hi = mid
    return (lo + hi) / 2

def hermite(p0, m0, p1, m1, s):
    s2, s3 = s * s, s * s * s
    return (2 * s3 - 3 * s2 + 1) * p0 + (s3 - 2 * s2 + s) * m0 + (-2 * s3 + 3 * s2) * p1 + (s3 - s2) * m1

def wrap(u):
    return u - math.floor(u)

def leg_cycle(u, g):
    """world swing angle (rad), lift (studs), in_stance for a leg whose forward contact is at u=0"""
    beta, A, D = g["beta"], g["A"], g["D"]
    u = wrap(u)
    GA = G(A)
    if u < beta:                                         # stance: roll from +A to -A at constant speed
        return Ginv(GA * (1 - 2 * u / beta)), 0.0, True
    s = (u - beta) / (1 - beta)                          # swing: -A -> +A
    m = -2 * GA / (beta * hgt(A)) * (1 - beta) * g["swing_tan"]
    phi = hermite(-A, m, A, m, s)
    lift = g["lift"] * math.sin(math.pi * min(1, s / g["lift_peak"] * 0.5) if s < g["lift_peak"] else
                                 math.pi * (0.5 + 0.5 * (s - g["lift_peak"]) / (1 - g["lift_peak"]))) ** 2
    return phi, lift, False

def periodic_blur(vals, sigma):
    n = len(vals)
    if sigma <= 0:
        return list(vals)
    w = [math.exp(-0.5 * ((k / n) / sigma) ** 2) for k in range(-n // 2, n // 2 + 1)]
    out = []
    for i in range(n):
        acc = ws = 0
        for k, wk in zip(range(-n // 2, n // 2 + 1), w):
            acc += wk * vals[(i + k) % n]; ws += wk
        out.append(acc / ws)
    return out

def make_gait(g, S, samples=None):
    """Evaluate a forward gait into a list of joint->Transform dicts over one cycle.
    g: parameters (see GAITS). Left foot strikes forward at u=0.25 (the game's convention)."""
    n = samples or g["frames"]
    D = g["D"] = g["frames"] / FPS
    g["A"] = Ginv(g["coverage"] * g["V"] * g["beta"] * D / 2)
    us = [i / n for i in range(n)]
    rows = []
    for u in us:
        phL, liftL, stL = leg_cycle(u - 0.25, g)
        phR, liftR, stR = leg_cycle(u - 0.75, g)
        c2 = math.cos(2 * math.pi * (u - 0.25))
        lean = g["lean"] + g["pitch_wobble"] * math.cos(4 * math.pi * (u - 0.25 - g.get("wobble_lag", 0.04)))
        twist = g["twist"] * math.cos(2 * math.pi * (u - 0.25 - 0.02))       # right turn while left leg leads
        sway = -g["sway"] * math.sin(2 * math.pi * (u - 0.25 - 0.03))       # over the stance foot
        roll = -g["roll"] * math.sin(2 * math.pi * (u - 0.25 - 0.06))
        armR = g["arm_amp"] * math.cos(2 * math.pi * (u - 0.25 - g["arm_lag"])) + g["arm_fwd"]
        armL = g["arm_amp"] * math.cos(2 * math.pi * (u - 0.75 - g["arm_lag"])) + g["arm_fwd"]
        rows.append(dict(u=u, phL=phL, phR=phR, liftL=liftL, liftR=liftR, stL=stL, stR=stR,
                         lean=lean, twist=twist, sway=sway, roll=roll, armR=armR, armL=armL))
    # pass 1: everything but the bob, then find the bob that keeps the stance foot on the ground
    frames = []
    for r in rows:
        T = pose_from(r, g, S, bob=0.0)
        P = fk(T)
        yL = foot_low(P, "Left Leg")[0]
        yR = foot_low(P, "Right Leg")[0]
        r["yL"], r["yR"] = yL, yR
    raw = [None] * n
    for i, r in enumerate(rows):
        c = [-r["yL"]] if r["stL"] else []
        if r["stR"]: c.append(-r["yR"])
        raw[i] = min(c) if c else None          # lowest stance foot just touches (others float)
        if len(c) == 2: raw[i] = max(c)
    # flight: hermite across the gap
    base = list(raw)
    for i in range(n):
        if base[i] is None:
            a = i
            while base[a % n] is None: a -= 1
            b = i
            while base[b % n] is None: b += 1
            va, vb = base[a % n], base[b % n]
            da = (va - base[(a - 1) % n]) if base[(a - 1) % n] is not None else 0
            db = (base[(b + 1) % n] - vb) if base[(b + 1) % n] is not None else 0
            span = b - a
            s = (i - a) / span
            # carry the take-off / landing velocities across the flight, plus a little extra lift
            raw[i] = hermite(va, da * span, vb, db * span, s) + g.get("flight_rise", 0) * math.sin(math.pi * s)
    bob = periodic_blur(raw, g["blur"])
    out = []
    for r, b in zip(rows, bob):
        r["bob"] = b + g.get("bob_offset", 0)
        out.append(pose_from(r, g, S, bob=r["bob"]))
    return out, rows

def pose_from(r, g, S, bob):
    T = {}
    rb = [0, 0, 0]
    ax, sg = S["bob"]; rb[ax] += sg * bob
    ax, sg = S["sway"]; rb[ax] += sg * r["sway"]
    T["RootJoint"] = xf((S["lean"] * r["lean"], S["roll"] * r["roll"], S["twist"] * r["twist"]), rb)
    # head: counter the twist and most of the lean, small nod after each contact
    nod = -g["head_lean_keep"] * r["lean"] + g["head_nod"] * math.cos(4 * math.pi * (r["u"] - 0.25 - 0.08))
    T["Neck"] = xf((S["nod"] * nod, S["nroll"] * (-0.5 * r["roll"]),
                    S["nyaw"] * (-g["head_counter"] * r["twist"])))
    P0 = fk({"RootJoint": T["RootJoint"]})
    for side, hip, leg, sh, arm in (("L", "Left Hip", "Left Leg", "Left Shoulder", "Left Arm"),
                                    ("R", "Right Hip", "Right Leg", "Right Shoulder", "Right Arm")):
        target = r["ph" + side]
        out = g["leg_out"]
        yaw = 0.0
        lift = [0, 0, 0]
        ax, sg = S["lift" + side]; lift[ax] += sg * r["lift" + side]
        # solve the hip swing so the leg's WORLD angle hits the target whatever the torso does
        z = target / D2R * S["hipfwd" + side]
        for _ in range(3):
            T[hip] = xf((S["hipout" + side] * out, yaw, z), lift)
            P = fk({"RootJoint": T["RootJoint"], hip: T[hip]})
            err = target - leg_angle(P, leg)
            z += err / D2R * S["hipfwd" + side]
        T[hip] = xf((S["hipout" + side] * out, yaw, z), lift)
        a = r["arm" + side] * D2R
        za = a / D2R * S["armfwd" + side]
        for _ in range(3):
            T[sh] = xf((S["armout" + side] * g["arm_out"], 0, za))
            P = fk({"RootJoint": T["RootJoint"], sh: T[sh]})
            err = a - leg_angle(P, arm)
            za += err / D2R * S["armfwd" + side]
        T[sh] = xf((S["armout" + side] * g["arm_out"], 0, za))
    return T

# ---------------------------------------------------------------- metrics
def metrics(frames, V, D):
    """slip of the planted foot, float / sink, swing clearance. frames: one cycle of Transforms."""
    n = len(frames)
    dt = D / n
    Ps = [fk(T) for T in frames]
    slips, sinks, floats, clear = [], [], [], []
    for i in range(n):
        P0, P1 = Ps[i], Ps[(i + 1) % n]
        lows = {leg: foot_low(P0, leg) for leg in ("Left Leg", "Right Leg")}
        low_leg = min(lows, key=lambda k: lows[k][0])
        y, p = lows[low_leg]
        sinks.append(min(0.0, y)); floats.append(max(0.0, y))
        # follow the same material point one frame on (the corner nearest the contact)
        loc = P0[low_leg].inverted() @ p
        p1 = P1[low_leg] @ loc
        vz = (p1.z - p.z) / dt                       # +z = back; ground moves back at V
        vx = (p1.x - p.x) / dt
        slips.append(math.hypot(vz - V, vx) / V)
        other = "Right Leg" if low_leg == "Left Leg" else "Left Leg"
        clear.append(lows[other][0])
    return dict(slip_mean=round(sum(slips) / n * 100, 1), slip_max=round(max(slips) * 100, 1),
                sink=round(min(sinks), 3), float_max=round(max(floats), 3),
                float_mean=round(sum(floats) / n, 3), swing_clear_min=round(min(clear), 3))

def metrics_old(clip, V):
    L = clip_length(clip)
    n = max(16, int(L * FPS))
    frames = [eval_clip(clip, L * i / n) for i in range(n)]
    return metrics(frames, V, L)

# ---------------------------------------------------------------- export (KeyframeSequence JSON)
def export_clip(frames, D, name, old, path):
    """frames: one cycle; writes keys at i*D/n plus a closing key equal to the first."""
    n = len(frames)
    joints = set()
    for k in old["keys"]:
        for pose, pd in k["p"].items():
            if pd.get("w", 1) > 0 and pose in JOINT_OF:
                joints.add(pose)
    keys = []
    for i in range(n + 1):
        T = frames[i % n]
        poses = {}
        for pose in joints:
            poses[pose] = {"c": cf_comps(T.get(JOINT_OF[pose]) or Matrix.Identity(4)), "w": 1, "es": "Linear", "ed": "In"}
        keys.append({"t": round(D * i / n, 5), "p": poses})
    data = {"folder": old["folder"], "name": name, "priority": old["priority"], "loop": old["loop"], "keys": keys}
    with open(path, "w", encoding="utf-8") as fh:
        json.dump(data, fh)
    return data

# ---------------------------------------------------------------- blender rig + scene
NOOB = {"Head": (0.96, 0.80, 0.19), "Right Arm": (0.96, 0.80, 0.19), "Left Arm": (0.96, 0.80, 0.19),
        "Torso": (0.05, 0.41, 0.67), "Right Leg": (0.64, 0.74, 0.28), "Left Leg": (0.64, 0.74, 0.28)}
GREY = {"Head": (0.72, 0.72, 0.72), "Right Arm": (0.72, 0.72, 0.72), "Left Arm": (0.72, 0.72, 0.72),
        "Torso": (0.42, 0.42, 0.45), "Right Leg": (0.58, 0.58, 0.58), "Left Leg": (0.58, 0.58, 0.58)}

def box_mesh(name, size):
    import bmesh
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    bm.to_mesh(me); bm.free()
    return me

def build_rig(tag, colors, offset=(0, 0, 0), coll=None):
    coll = coll or bpy.context.scene.collection
    arm_data = bpy.data.armatures.new("R6_" + tag)
    arm = bpy.data.objects.new("R6_" + tag, arm_data)
    coll.objects.link(arm)
    arm.location = M3 @ Vector(offset)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode='EDIT')
    P = fk({})
    for j in ORDER:
        p0, p1, c0, c1 = JOINTS[j]
        eb = arm_data.edit_bones.new(j)
        eb.head = (0, 0, 0); eb.tail = (0, 0.35, 0)
        eb.matrix = M4 @ (P[p0] @ c0)
        if j != "RootJoint":
            eb.parent = arm_data.edit_bones["RootJoint"]
    bpy.ops.object.mode_set(mode='OBJECT')
    for pb in arm.pose.bones:
        pb.rotation_mode = 'XYZ'
    bpy.context.view_layer.update()
    parts = {}
    for j in ORDER:
        part = JOINTS[j][1]
        ob = bpy.data.objects.new(tag + "_" + part, box_mesh(tag + "_" + part, SIZES[part]))
        coll.objects.link(ob)
        ob.color = (*colors[part], 1)
        ob.parent = arm
        ob.parent_type = 'BONE'
        ob.parent_bone = j
        bpy.context.view_layer.update()
        ob.matrix_world = arm.matrix_world @ (M4 @ P[part])
        parts[part] = ob
    bpy.context.view_layer.update()
    return arm, parts

def apply_pose(arm, T):
    for j in ORDER:
        pb = arm.pose.bones[j]
        m = T.get(j) or Matrix.Identity(4)
        pb.matrix_basis = m

def check_rig(arm, parts, T):
    """max difference between the Blender rig and fk() for a pose (gate)."""
    apply_pose(arm, T)
    bpy.context.view_layer.update()
    P = fk(T)
    off = arm.matrix_world.inverted()
    worst = 0
    for part, ob in parts.items():
        mb = off @ ob.matrix_world          # armature space (blender)
        mr = M4 @ mb                        # back to roblox
        d = (mr.translation - P[part].translation).length
        r = (mr.to_quaternion().rotation_difference(P[part].to_quaternion())).angle
        worst = max(worst, d, r)
    return worst

def store_action(arm, frames, name, D):
    """the clip as a cyclic Bezier action on the rig (editable in Blender). Best effort."""
    n = len(frames)
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    try:
        if arm.animation_data is None:
            arm.animation_data_create()
        arm.animation_data.action = act
        for j in ORDER:
            pb = arm.pose.bones[j]
            for path, idx in [("location", 0), ("location", 1), ("location", 2),
                              ("rotation_euler", 0), ("rotation_euler", 1), ("rotation_euler", 2)]:
                vals = []
                for T in frames:
                    m = T.get(j) or Matrix.Identity(4)
                    vals.append(m.translation[idx] if path == "location" else m.to_euler('XYZ')[idx])
                dp = 'pose.bones["%s"].%s' % (j, path)
                try:
                    fc = act.fcurve_ensure_for_datablock(arm, dp, index=idx)
                except Exception:
                    fc = act.fcurves.new(dp, index=idx)
                fc.keyframe_points.add(n + 1)
                for i in range(n + 1):
                    kp = fc.keyframe_points[i]
                    kp.co = (1 + i * D * FPS / n, vals[i % n])
                    kp.interpolation = 'BEZIER'
                    kp.handle_left_type = kp.handle_right_type = 'AUTO_CLAMPED'
                fc.modifiers.new('CYCLES')
                fc.update()
        return "ok"
    except Exception as e:
        return "action not stored: %s" % e
    finally:
        if arm.animation_data:
            arm.animation_data.action = None
