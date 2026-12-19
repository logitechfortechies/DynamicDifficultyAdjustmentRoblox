# holds.py - The Last Noobian: gun and melee hold poses for R6 and R15 (Dec 16 2026)
#
# Rebuilds the arm channels of the weapon hold clips so the hands are actually on the weapons:
#   R15: two-bone IK (shoulder / elbow hinge / wrist) puts the RightHand where the gun's grip needs it,
#        with the gun placed by design (rifle butt in the shoulder pocket, pistol two-handed at eye line,
#        low-ready across the body). Left hand on the foregrip / cupping the pistol.
#   R6:  the arm is one rigid part and the gun continues it, so the barrel direction sets the arm. The idle
#        holds turn from "gun hanging at the right hip" into a low ready across the body; the left arm aims
#        at the support point with the same maths as TwoHandGrip (so runtime and clip agree).
# Legs, torso, head, timing, markers, priorities and loop flags are kept from the published clips; the
# arms keep the clip's own small sway / recoil as a delta on top of the new hold.
#
# Coordinates are Roblox (+X right, +Y up, -Z forward). A Motor6D / AnimationConstraint pose is
#   Part1 = Part0 * C0 * Transform * C1:Inverse()
# Grip convention (WeaponController / WeaponDisplayService):  Handle = Hand * GripC0.
import json, math, copy
try:
    import bpy  # noqa: F401  (the bpy module provides mathutils outside Blender)
except ImportError:
    pass
from mathutils import Matrix, Vector, Quaternion

D2R = math.pi / 180.0


def cf(x, y, z, *r):
    if not r:
        r = (1, 0, 0, 0, 1, 0, 0, 0, 1)
    return Matrix(((r[0], r[1], r[2], x), (r[3], r[4], r[5], y), (r[6], r[7], r[8], z), (0, 0, 0, 1)))


def cfc(c):
    return cf(*c)


def comps(m):
    return [round(v, 5) for v in (m[0][3], m[1][3], m[2][3], m[0][0], m[0][1], m[0][2],
                                   m[1][0], m[1][1], m[1][2], m[2][0], m[2][1], m[2][2])]


def T(x, y, z):
    return Matrix.Translation((x, y, z))


def RX(d):
    return Matrix.Rotation(d * D2R, 4, 'X')


def RY(d):
    return Matrix.Rotation(d * D2R, 4, 'Y')


def RZ(d):
    return Matrix.Rotation(d * D2R, 4, 'Z')


def angles(rx, ry, rz):          # CFrame.Angles = Rx * Ry * Rz
    return RX(rx) @ RY(ry) @ RZ(rz)


def rot_only(m):
    r = m.to_3x3().to_4x4()
    return r


def frame(pos, fwd, up=(0, 1, 0)):
    """CFrame at pos whose LookVector is fwd, up as close to `up` as possible."""
    z = -Vector(fwd).normalized()
    x = Vector(up).cross(z).normalized()
    y = z.cross(x)
    return Matrix(((x.x, y.x, z.x, pos[0]), (x.y, y.y, z.y, pos[1]), (x.z, y.z, z.z, pos[2]), (0, 0, 0, 1)))


def rot_angle(m):
    q = m.to_quaternion()
    return abs(q.angle) / D2R if q.angle <= math.pi else (2 * math.pi - q.angle) / D2R


# ------------------------------------------------------------------------------------------- rigs
RJ = (-1, 0, 0, 0, 0, 1, 0, 1, 0)
NK = (-1, 0, 0, 0, 0, 1, 0, 1, 0)
RS = (0, 0, 1, 0, 1, 0, -1, 0, 0)
LS = (0, 0, -1, 0, 1, 0, 1, 0, 0)
R6J = {   # part1: (part0, C0, C1)
    "Torso":     ("HumanoidRootPart", cf(0, 0, 0, *RJ), cf(0, 0, 0, *RJ)),
    "Head":      ("Torso", cf(0, 1, 0, *NK), cf(0, -0.5, 0, *NK)),
    "Right Arm": ("Torso", cf(1, 0.5, 0, *RS), cf(-0.5, 0.5, 0, *RS)),
    "Left Arm":  ("Torso", cf(-1, 0.5, 0, *LS), cf(0.5, 0.5, 0, *LS)),
    "Right Leg": ("Torso", cf(1, -1, 0, *RS), cf(0.5, 1, 0, *RS)),
    "Left Leg":  ("Torso", cf(-1, -1, 0, *LS), cf(-0.5, 1, 0, *LS)),
}
R6_ORDER = ["Torso", "Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg"]
R6_SIZE = {"Torso": (2, 2, 1), "Head": (2, 1, 1), "Right Arm": (1, 2, 1), "Left Arm": (1, 2, 1),
           "Right Leg": (1, 2, 1), "Left Leg": (1, 2, 1)}

# default (blocky) R15 body, read from CreateHumanoidModelFromDescription on Dec 16 2026
R15J = {
    "LowerTorso":    ("HumanoidRootPart", T(0, -1, 0), T(0, -0.2, 0)),
    "UpperTorso":    ("LowerTorso", T(0, 0.2, 0), T(0, -0.849, 0)),
    "Head":          ("UpperTorso", T(0, 0.849, 0), T(0, -0.576, 0)),
    "RightUpperArm": ("UpperTorso", T(0.972, 0.598, 0), T(-0.501, 0.419, 0)),
    "RightLowerArm": ("RightUpperArm", T(0, -0.355, 0), T(0, 0.275, 0)),
    "RightHand":     ("RightLowerArm", T(0, -0.532, 0), T(0, 0.132, 0)),
    "LeftUpperArm":  ("UpperTorso", T(-0.972, 0.598, 0), T(0.501, 0.419, 0)),
    "LeftLowerArm":  ("LeftUpperArm", T(0, -0.355, 0), T(0, 0.275, 0)),
    "LeftHand":      ("LeftLowerArm", T(0, -0.532, 0), T(0, 0.132, 0)),
    "RightUpperLeg": ("LowerTorso", T(0.498, -0.2, 0), T(0, 0.471, 0)),
    "RightLowerLeg": ("RightUpperLeg", T(0, -0.449, 0), T(0, 0.413, 0)),
    "RightFoot":     ("RightLowerLeg", T(0, -0.596, 0), T(0, 0.106, 0)),
    "LeftUpperLeg":  ("LowerTorso", T(-0.498, -0.2, 0), T(0, 0.471, 0)),
    "LeftLowerLeg":  ("LeftUpperLeg", T(0, -0.449, 0), T(0, 0.413, 0)),
    "LeftFoot":      ("LeftLowerLeg", T(0, -0.596, 0), T(0, 0.106, 0)),
}
R15_ORDER = ["LowerTorso", "UpperTorso", "Head", "RightUpperArm", "RightLowerArm", "RightHand",
             "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperLeg", "RightLowerLeg", "RightFoot",
             "LeftUpperLeg", "LeftLowerLeg", "LeftFoot"]
R15_SIZE = {"LowerTorso": (1.99, 0.40, 1.0), "UpperTorso": (1.94, 1.70, 1.0), "Head": (1.16, 1.18, 1.16),
            "RightUpperArm": (1.0, 1.24, 1.0), "RightLowerArm": (1.0, 1.12, 1.0), "RightHand": (0.98, 0.32, 1.03),
            "LeftUpperArm": (1.0, 1.24, 1.0), "LeftLowerArm": (1.0, 1.12, 1.0), "LeftHand": (0.98, 0.32, 1.03),
            "RightUpperLeg": (0.99, 1.36, 0.97), "RightLowerLeg": (0.99, 1.30, 0.97), "RightFoot": (1.0, 0.31, 1.0),
            "LeftUpperLeg": (0.99, 1.36, 0.97), "LeftLowerLeg": (0.99, 1.30, 0.97), "LeftFoot": (1.0, 0.31, 1.0)}
RIGS = {"R6": (R6J, R6_ORDER), "R15": (R15J, R15_ORDER)}


def fk(rig, Tm, hrp=None):
    J, order = RIGS[rig]
    P = {"HumanoidRootPart": hrp if hrp is not None else Matrix.Identity(4)}
    for p in order:
        p0, c0, c1 = J[p]
        P[p] = P[p0] @ c0 @ Tm.get(p, Matrix.Identity(4)) @ c1.inverted()
    return P


def joint_T(rig, part, P0, P1):
    """Transform that puts part at P1 given its parent at P0."""
    _, c0, c1 = RIGS[rig][0][part]
    return c0.inverted() @ P0.inverted() @ P1 @ c1


# ------------------------------------------------------------------------------------------- grips
R6_GRIP_ATT = T(0, -1, 0) @ RX(-90)
R15_GRIP_ATT = T(0, -0.1578, 0) @ RX(-90)        # RightGripAttachment, default body
GRIP_R6 = {"pistol": T(0, -0.94, 0.15) @ angles(-90, 0, 0),
           "rifle":  T(0, -1.0, 0.10) @ angles(-81, -4, 0)}
# R15 (WeaponController / WeaponDisplayService from Dec 16): the R6 grip taken relative to the hand's
# own RightGripAttachment, so the gun lands in the fist whatever the avatar's proportions.
GRIP_R15 = {k: R15_GRIP_ATT @ R6_GRIP_ATT.inverted() @ v for k, v in GRIP_R6.items()}

# melee (MeleeServer.showWeapon from Dec 16): weapon = hand * (0, gripY, -0.15) * Rx(tilt). The tilt cocks the
# wrist so the blade / haft runs along the forearm's line instead of square to it.
MELEE_TILT = {"1H": -60, "2H": -25}
MELEE_GRIP_R6 = {k: T(0, -1, -0.15) @ RX(v) for k, v in MELEE_TILT.items()}
MELEE_GRIP_R15 = {k: T(0, -0.1578 - 0.05, -0.15) @ RX(v) for k, v in MELEE_TILT.items()}

# gun geometry in Handle space (GunKit TLN_M4 / TLN_Marakov, read from Studio)
RIFLE_BUTT = Vector((0, 0.25, 1.25))
RIFLE_FORE = Vector((0, 0.25, -1.91))
PISTOL_SUPPORT = T(-0.34, -0.16, 0.06)            # TwoHandGrip's cupping point


# ------------------------------------------------------------------------------------------- R15 IK
def r15_arm(side, hand_cf, pole, wrist_w=1.0, wrist_fixed=None, wrist_point=None):
    """Arm Transforms (shoulder, elbow, wrist) in UpperTorso space.
    hand_cf: wanted RightHand/LeftHand CFrame (UpperTorso space), or None with wrist_point given.
    pole: preferred elbow direction. Returns dict part->Transform and diagnostics."""
    s = "Right" if side == "R" else "Left"
    _, C0s, C1s = R15J[s + "UpperArm"]
    _, C0e, C1e = R15J[s + "LowerArm"]
    _, C0w, C1w = R15J[s + "Hand"]
    S = C0s.translation
    W = (hand_cf @ C1w.translation) if hand_cf is not None else Vector(wrist_point)
    u = C0e.translation - C1s.translation
    l = C0w.translation - C1e.translation
    w = W - S
    dist = w.length

    def span(b):
        return (u + (RX(b).to_3x3() @ l)).length
    lo, hi = 0.0, 165.0
    if dist >= span(0):
        beta = 0.0
    elif dist <= span(165):
        beta = 165.0
    else:
        for _ in range(60):
            mid = (lo + hi) / 2
            if span(mid) > dist:
                lo = mid
            else:
                hi = mid
        beta = (lo + hi) / 2
    v = u + (RX(beta).to_3x3() @ l)
    q0 = v.normalized().rotation_difference(w.normalized())
    Ru0 = q0.to_matrix()
    pole = Vector(pole).normalized()
    best = None
    for k in range(0, 360, 2):
        Rs = Matrix.Rotation(k * D2R, 3, w.normalized()) @ Ru0
        Ru = Rs.to_4x4()
        Pua = T(*S) @ Ru @ C1s.inverted()
        Pla = Pua @ C0e @ RX(beta) @ C1e.inverted()
        elbow = (Pua @ C0e).translation
        e_dir = (elbow - (S + w * 0.5)).normalized()
        if hand_cf is not None:
            Tw = C0w.inverted() @ Pla.inverted() @ hand_cf @ C1w
            bend = rot_angle(Tw)
        else:
            Tw = wrist_fixed if wrist_fixed is not None else Matrix.Identity(4)
            bend = 0
        score = e_dir.dot(pole) - wrist_w * bend / 90.0
        if best is None or score > best[0]:
            best = (score, Ru, Tw, bend, elbow)
    _, Ru, Tw, bend, elbow = best
    Tw = rot_only(Tw)
    out = {s + "UpperArm": Ru, s + "LowerArm": RX(beta), s + "Hand": Tw}
    reach = dist / span(0)
    return out, {"elbow_deg": beta, "wrist_deg": bend, "reach": reach, "elbow": tuple(round(c, 2) for c in elbow)}


# ------------------------------------------------------------------------------------------- R6 arms
def r6_arm_for(side, arm_cf_rot, nudge=None, max_shift=0.3):
    """Transform of a rigid R6 arm with the given world rotation (Torso space), optional nudge of
    the arm's position (studs, Torso space), clamped."""
    part = "Right Arm" if side == "R" else "Left Arm"
    _, C0, C1 = R6J[part]
    Tr = rot_only(C0).inverted() @ rot_only(arm_cf_rot) @ rot_only(C1)
    if nudge is not None:
        n = Vector(nudge)
        if n.length > max_shift:
            n = n.normalized() * max_shift
        t = rot_only(C0).inverted().to_3x3() @ n
        Tr = T(*t) @ Tr
    return Tr


def r6_left_to(target):
    """Same maths as TwoHandGrip.solve (R6): aim the left arm's hand point at target, up to 0.45 stretch."""
    _, C0, C1 = R6J["Left Arm"]
    hand0 = C1.inverted() @ Vector((0, -1, 0))
    want = C0.inverted() @ Vector(target)
    a, b = hand0.normalized(), want.normalized()
    rot = a.rotation_difference(b).to_matrix().to_4x4()
    stretch = max(0.0, min(want.length - hand0.length, 0.45))
    return T(*(b * stretch)) @ rot


# ------------------------------------------------------------------------------------------- holds
def left_support(G, far_local, near_local, frac=0.93):
    """TwoHandGrip's rule: slide the support hold back toward the magwell until the left arm reaches it."""
    _, C0s, C1s = R15J["LeftUpperArm"]
    _, C0e, C1e = R15J["LeftLowerArm"]
    _, C0w, C1w = R15J["LeftHand"]
    S = C0s.translation
    span = ((C0e.translation - C1s.translation).length + (C0w.translation - C1e.translation).length) * frac
    far, near = G @ Vector(far_local), G @ Vector(near_local)
    for i in range(0, 41):
        p = far.lerp(near, i / 40)
        if (p - S).length <= span:
            return p
    return near


def gun_from_butt(butt_pos, fwd, up=(0, 1, 0)):
    G = frame((0, 0, 0), fwd, up)
    return T(*(Vector(butt_pos) - G.to_3x3() @ RIFLE_BUTT)) @ G


BLADE_AIM = -45   # degrees about the waist (negative = chest turns right, left shoulder forward)
BLADE_LOW = -35


def holds_r15():
    """Hold poses: name -> (dict part->Transform, info)."""
    H = {}
    # left hand under the handguard: wrist a little below / behind the support point
    FORE_W = RIFLE_FORE + Vector((0.05, -0.32, 0.30))
    NEAR_W = Vector((0.05, -0.30, -0.55))
    # Long guns are held bladed: the upper torso turns right about the waist (left shoulder forward),
    # which is the only way a default R15 left arm (1.7 studs, shoulders 1.9 apart) reaches a 4-stud rifle.
    # G0 = gun in the unbladed upper-torso frame (U0, facing the aim), G = the same in the bladed frame.
    # ---- rifle aim: barrel level, butt into the right shoulder, cheek down to the sights
    G0 = frame((0.15, 0.45, -1.00), (0, 0, -1))
    G = RY(-BLADE_AIM) @ G0
    hand = G @ GRIP_R15["rifle"].inverted()
    R, iR = r15_arm("R", hand, pole=(0.8, -0.45, 0.3), wrist_w=2.5)
    L, iL = r15_arm("L", None, pole=(-0.35, -0.9, 0.2), wrist_point=left_support(G, FORE_W, NEAR_W),
                    wrist_fixed=RX(20) @ RZ(-25))
    H["Rifle Aim"] = ({**R, **L}, {"gun": G0, "blade": BLADE_AIM, "R": iR, "L": iL})
    # ---- rifle low ready: muzzle 30 deg down and 20 deg across the body, slightly bladed
    fwd = Vector((-math.sin(20 * D2R), math.sin(-30 * D2R), -math.cos(20 * D2R))).normalized()
    G0 = frame((0.05, 0.00, -1.00), fwd)
    G = RY(-BLADE_LOW) @ G0
    hand = G @ GRIP_R15["rifle"].inverted()
    R, iR = r15_arm("R", hand, pole=(0.8, -0.45, 0.3), wrist_w=2.5)
    L, iL = r15_arm("L", None, pole=(-0.5, -0.85, 0.1), wrist_point=left_support(G, FORE_W, NEAR_W),
                    wrist_fixed=RX(20) @ RZ(-25))
    H["Rifle Idle"] = ({**R, **L}, {"gun": G0, "blade": BLADE_LOW, "R": iR, "L": iL})
    # ---- pistol aim: two hands, arms long, sights just under the right eye, barrels converging a touch
    G = frame((0.35, 0.85, -1.65), Vector((-math.sin(10 * D2R), 0.0, -math.cos(10 * D2R))).normalized())
    hand = G @ GRIP_R15["pistol"].inverted()
    R, iR = r15_arm("R", hand, pole=(0.6, -0.75, 0.2), wrist_w=2.5)
    L, iL = r15_arm("L", None, pole=(-0.7, -0.7, 0.1), wrist_point=G @ Vector((-0.40, -0.12, 0.42)),
                    wrist_fixed=RZ(-25))
    H["Pistol Aim"] = ({**R, **L}, {"gun": G, "R": iR, "L": iL})
    # ---- pistol low ready: both hands in front of the belly, muzzle ~38 deg down
    G = frame((0.30, -0.45, -1.30), Vector((-math.sin(18 * D2R), math.sin(-38 * D2R), -math.cos(18 * D2R))).normalized(), up=(0, 0.6, -0.8))
    hand = G @ GRIP_R15["pistol"].inverted()
    R, iR = r15_arm("R", hand, pole=(0.6, -0.75, 0.2), wrist_w=2.5)
    L, iL = r15_arm("L", None, pole=(-0.6, -0.7, 0.4), wrist_point=G @ Vector((-0.40, -0.12, 0.42)),
                    wrist_fixed=RZ(-25))
    H["Pistol Idle"] = ({**R, **L}, {"gun": G, "R": iR, "L": iL})
    # ---- knife ready: blade forward in front of the right hip, left fist up as a guard
    W = frame((0.72, -0.28, -1.12), Vector((-0.22, 0.22, -0.95)).normalized())
    hand = W @ MELEE_GRIP_R15["1H"].inverted()
    R, iR = r15_arm("R", hand, pole=(0.7, -0.7, 0.2), wrist_w=1.5)
    L, iL = r15_arm("L", None, pole=(-0.6, -0.8, 0.1), wrist_point=(-0.42, 0.10, -0.80), wrist_fixed=RX(10))
    H["Melee 1H Ready"] = ({**R, **L}, {"gun": W, "R": iR, "L": iL})
    return H


def holds_r6():
    H = {}
    # rifle low ready: barrel forward-down and across the body (the gun continues the arm)
    fwd = Vector((-0.40, -0.50, -0.77)).normalized()
    G = frame((0, 0, 0), fwd)
    arm = G @ GRIP_R6["rifle"].inverted()
    Tr = r6_arm_for("R", arm)
    P = fk("R6", {"Right Arm": Tr})
    gun = P["Right Arm"] @ GRIP_R6["rifle"]
    Tr = r6_arm_for("R", arm, nudge=(-0.22, 0.12, -0.10))
    P = fk("R6", {"Right Arm": Tr})
    gun = P["Right Arm"] @ GRIP_R6["rifle"]
    Tl = r6_left_to(gun @ RIFLE_FORE)
    H["Rifle Idle"] = ({"Right Arm": Tr, "Left Arm": Tl}, {"gun": gun})
    # pistol low ready: muzzle 45 deg down in front of the belly, left hand cupping
    fwd = Vector((-0.42, -0.62, -0.66)).normalized()
    G = frame((0, 0, 0), fwd, up=(0, 0.6, -0.8))
    arm = G @ GRIP_R6["pistol"].inverted()
    Tr = r6_arm_for("R", arm, nudge=(-0.25, 0.10, -0.12))
    P = fk("R6", {"Right Arm": Tr})
    gun = P["Right Arm"] @ GRIP_R6["pistol"]
    Tl = r6_left_to((gun @ PISTOL_SUPPORT).translation)
    H["Pistol Idle"] = ({"Right Arm": Tr, "Left Arm": Tl}, {"gun": gun})
    return H


# ------------------------------------------------------------------------------------------- clips
def mean_pose(clip, part):
    qs, ts = [], []
    for kf in clip["keys"]:
        pd = kf["p"].get(part)
        if pd and pd.get("w", 1) > 0:
            m = cfc(pd["c"])
            qs.append(m.to_quaternion())
            ts.append(m.translation)
    if not qs:
        return Matrix.Identity(4)
    q0 = qs[0]
    acc = Vector((0, 0, 0, 0))
    for q in qs:
        v = Vector((q.w, q.x, q.y, q.z))
        if v.dot(Vector((q0.w, q0.x, q0.y, q0.z))) < 0:
            v = -v
        acc += v
    n = math.sqrt(sum(c * c for c in acc))          # (mathutils normalizes a 4D Vector as 3D)
    qm = Quaternion((acc[0] / n, acc[1] / n, acc[2] / n, acc[3] / n))
    tm = sum(ts, Vector((0, 0, 0))) / len(ts)
    return T(*tm) @ qm.to_matrix().to_4x4()


def scaled_delta(D, s):
    q = D.to_quaternion()
    qs = Quaternion().slerp(q, s)
    return T(*(D.translation * s)) @ qs.to_matrix().to_4x4()


def rebuild(orig, hold, ref_clip=None, s=1.0, extra=None, pre=None):
    """New clip: every part in `hold` becomes hold * (sway delta of the original), parts in `pre` become
    pre * original (a mask-only container pose is switched on with the pre value), the rest is kept."""
    ref = ref_clip or orig
    means = {p: mean_pose(ref, p) for p in hold}
    new = copy.deepcopy(orig)
    for kf in new["keys"]:
        for p, Hm in hold.items():
            pd = kf["p"].get(p)
            if pd is None or pd.get("w", 1) == 0:
                continue
            D = means[p].inverted() @ cfc(pd["c"])
            pd["c"] = comps(Hm @ scaled_delta(D, s))
        if pre:
            for p, E in pre.items():
                pd = kf["p"].get(p)
                if pd is None:
                    continue
                if pd.get("w", 1) > 0:
                    pd["c"] = comps(E @ cfc(pd["c"]))
                else:
                    pd["c"] = comps(E)
                    pd["w"] = 1
        if extra:
            for p, E in extra.items():
                pd = kf["p"].get(p)
                if pd is not None and pd.get("w", 1) > 0:
                    pd["c"] = comps(cfc(pd["c"]) @ E)
    return new


PLAN = {
    # clip suffix -> (hold name, sway scale, reference clip suffix or None)
    "Idle": ("Idle", 0.8, None), "Walk Forward": ("Idle", 0.6, None), "Walk Back": ("Idle", 0.6, None),
    "Walk Left": ("Idle", 0.6, None), "Walk Right": ("Idle", 0.6, None), "Walk Hurt": ("Idle", 0.6, None),
    "Crouch Idle": ("Idle", 0.8, None), "Crouch Walk": ("Idle", 0.6, None), "Crouch Walk Back": ("Idle", 0.6, None),
    "Crouch Walk Left": ("Idle", 0.6, None), "Crouch Walk Right": ("Idle", 0.6, None),
    "Aim": ("Aim", 0.8, None), "Shoot": ("Aim", 1.0, "Aim"),
}
R15_ARM_PARTS = ["RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm", "LeftHand"]


def build_all(cur):
    """cur: 'RIG|Folder/Clip' -> clip dict (from current_holds.json). Returns the new clips (same keys)."""
    out = {}
    h15 = holds_r15()
    h6 = holds_r6()
    for gun in ("Pistol", "Rifle"):
        for suffix, (hname, s, refsfx) in PLAN.items():
            key = "Weapon/%s %s" % (gun, suffix)
            # R15
            o = cur["R15|" + key]
            ref = cur["R15|Weapon/%s %s" % (gun, refsfx)] if refsfx else None
            hold, info = h15["%s %s" % (gun, hname)]
            extra, pre = None, None
            blade = info.get("blade")
            if blade:
                pre = {"Head": RY(-blade)}                   # the face keeps looking where the gun points
                if suffix != "Shoot":                        # Shoot rides on Aim's torso
                    pre["UpperTorso"] = RY(blade)
            if gun == "Rifle" and hname == "Aim":
                extra = {"Head": RX(-6) @ RZ(-5)}           # cheek down toward the sights
            out["R15|" + key] = rebuild(o, hold, ref, s, extra, pre)
            # R6: aims / shots keep their arms (rigid arms can't do better); idles and moves get the low ready
            if hname == "Idle":
                o6 = cur["R6|" + key]
                out["R6|" + key] = rebuild(o6, h6["%s Idle" % gun][0], None, s)
    # knife ready
    o = cur["R15|Player/Melee 1H Ready"]
    out["R15|Player/Melee 1H Ready"] = rebuild(o, h15["Melee 1H Ready"][0], None, 0.8)
    o6 = cur["R6|Player/Melee 1H Ready"]
    m = mean_pose(o6, "Right Arm")
    _, C0, C1 = R6J["Right Arm"]
    world = rot_only(C0) @ rot_only(m) @ rot_only(C1).inverted()
    Tr = r6_arm_for("R", RY(16) @ world, nudge=(-0.15, 0.05, -0.05))
    out["R6|Player/Melee 1H Ready"] = rebuild(o6, {"Right Arm": Tr}, None, 0.8)
    for k, c in out.items():
        c["key"] = k.split("|", 1)[1]
        c["rig"] = k.split("|", 1)[0]
    return out, h15, h6


# ------------------------------------------------------------------------------------------- rbxmx
PRIO = {"Idle": 0, "Movement": 1, "Action": 2, "Action2": 3, "Action3": 4, "Action4": 5, "Core": 1000}
STYLE = {"Linear": 0, "Constant": 1, "Elastic": 2, "Cubic": 3, "Bounce": 4, "CubicV2": 5}
DIRN = {"In": 0, "Out": 1, "InOut": 2}


def to_rbxmx(clip):
    from xml.sax.saxutils import escape
    ref = [0]

    def rid():
        ref[0] += 1
        return "RBX%d" % ref[0]

    def num(v):
        s = repr(float(v))
        return "0" if s in ("0.0", "-0.0") else s

    def cfx(c):
        names = ["X", "Y", "Z", "R00", "R01", "R02", "R10", "R11", "R12", "R20", "R21", "R22"]
        return '<CoordinateFrame name="CFrame">' + "".join("<%s>%s</%s>" % (n, num(v), n) for n, v in zip(names, c)) + "</CoordinateFrame>"

    def pose(name, pd, kids):
        return ('<Item class="Pose" referent="%s"><Properties>%s<token name="EasingDirection">%d</token>'
                '<token name="EasingStyle">%d</token><float name="MaskWeight">0</float><string name="Name">%s</string>'
                '<float name="Weight">%s</float></Properties>%s</Item>') % (
            rid(), cfx(pd["c"]), DIRN.get(pd.get("ed", "In"), 0), STYLE.get(pd.get("es", "Linear"), 0),
            escape(name), num(pd.get("w", 1)), kids)

    parts = ['<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
             'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4"><External>null</External><External>nil</External>',
             '<Item class="KeyframeSequence" referent="%s"><Properties><float name="AuthoredHipHeight">2</float>'
             '<bool name="Loop">%s</bool><string name="Name">%s</string><token name="Priority">%d</token></Properties>' % (
                 rid(), "true" if clip["loop"] else "false", escape(clip["key"].split("/", 1)[1]), PRIO[clip["priority"]])]
    for k in clip["keys"]:
        p = k["p"]
        kids = {}
        for n, pd in p.items():
            kids.setdefault(pd.get("par"), []).append(n)

        def emit(n):
            return pose(n, p[n], "".join(emit(c) for c in sorted(kids.get(n, []))))
        roots = "".join(emit(n) for n in sorted(kids.get(None, [])))
        marks = "".join('<Item class="KeyframeMarker" referent="%s"><Properties><string name="Name">%s</string>'
                        '<string name="Value">%s</string></Properties></Item>' % (rid(), escape(m["name"]), escape(m.get("value", "")))
                        for m in (k.get("m") or []))
        parts.append('<Item class="Keyframe" referent="%s"><Properties><string name="Name">Keyframe</string>'
                     '<float name="Time">%s</float></Properties>%s%s</Item>' % (rid(), num(k["t"]), roots, marks))
    parts.append("</Item></roblox>")
    return "".join(parts)



# ------------------------------------------------------------------------------------------- rbxm (binary)
# Open Cloud only takes Animation uploads as binary .rbxm. Same encoder as Tools\anim\json_to_rbxm.py
# (proven on the R15 catalog uploads), but the pose tree comes from each pose's recorded parent.
import struct as _st

_PRIO = {"Idle": 0, "Movement": 1, "Action": 2, "Action2": 3, "Action3": 4, "Action4": 5, "Core": 1000}


def _il32(vals):
    n = len(vals)
    b = [bytearray(n) for _ in range(4)]
    for i, u in enumerate(vals):
        b[0][i] = (u >> 24) & 0xFF
        b[1][i] = (u >> 16) & 0xFF
        b[2][i] = (u >> 8) & 0xFF
        b[3][i] = u & 0xFF
    return bytes(b[0] + b[1] + b[2] + b[3])


def _refs(refs):
    zz, prev = [], 0
    for r in refs:
        d = r - prev
        prev = r
        zz.append(((d << 1) ^ (d >> 31)) & 0xFFFFFFFF)
    return _il32(zz)


def _floats(vals):
    out = []
    for f in vals:
        u = _st.unpack("<I", _st.pack("<f", float(f)))[0]
        out.append(((u << 1) | (u >> 31)) & 0xFFFFFFFF)
    return _il32(out)


def _strings(vals):
    return b"".join(_st.pack("<I", len(s.encode("utf-8"))) + s.encode("utf-8") for s in vals)


def _cframes(cfs):
    rot = b"".join(_st.pack("<B9f", 0, *c[3:12]) for c in cfs)
    return rot + _floats([c[0] for c in cfs]) + _floats([c[1] for c in cfs]) + _floats([c[2] for c in cfs])


def _chunk(name4, payload):
    return name4 + _st.pack("<III", 0, len(payload), 0) + payload


def _prop(tid, name, dtype, body):
    nb = name.encode("utf-8")
    return _chunk(b"PROP", _st.pack("<II", tid, len(nb)) + nb + _st.pack("<B", dtype) + body)


def _inst(tid, cls, refs):
    nb = cls.encode("utf-8")
    return _chunk(b"INST", _st.pack("<II", tid, len(nb)) + nb + _st.pack("<BI", 0, len(refs)) + _refs(refs))


STYLE_E = {"Linear": 0, "Constant": 1, "Elastic": 2, "Cubic": 3, "Bounce": 4, "CubicV2": 5}
DIR_E = {"In": 0, "Out": 1, "InOut": 2}


def to_rbxm(clip):
    nxt = [0]

    def alloc():
        r = nxt[0]
        nxt[0] += 1
        return r
    kfs = alloc()
    pairs = [(kfs, -1)]
    kf_refs, kf_times = [], []
    p_refs, p_names, p_cfs, p_w, p_es, p_ed = [], [], [], [], [], []
    m_refs, m_names, m_vals = [], [], []
    for k in clip["keys"]:
        kr = alloc()
        kf_refs.append(kr)
        kf_times.append(float(k["t"]))
        pairs.append((kr, kfs))
        p = k["p"]
        kids = {}
        for n, pd in p.items():
            kids.setdefault(pd.get("par"), []).append(n)

        def emit(n, parent):
            r = alloc()
            pd = p[n]
            p_refs.append(r)
            p_names.append(n)
            p_cfs.append(pd["c"])
            p_w.append(float(pd.get("w", 1)))
            p_es.append(STYLE_E.get(pd.get("es", "Linear"), 0))
            p_ed.append(DIR_E.get(pd.get("ed", "In"), 0))
            pairs.append((r, parent))
            for c in sorted(kids.get(n, [])):
                emit(c, r)
        for n in sorted(kids.get(None, [])):
            emit(n, kr)
        for mk in (k.get("m") or []):
            mr = alloc()
            m_refs.append(mr)
            m_names.append(str(mk.get("name", "Marker")))
            m_vals.append(str(mk.get("value", "")))
            pairs.append((mr, kr))
    marks = len(m_refs) > 0
    out = bytearray(b"<roblox!\x89\xff\r\n\x1a\n")
    out += _st.pack("<HIIII", 0, 4 if marks else 3, nxt[0], 0, 0)
    out += _inst(0, "KeyframeSequence", [kfs])
    out += _inst(1, "Keyframe", kf_refs)
    out += _inst(2, "Pose", p_refs)
    if marks:
        out += _inst(3, "KeyframeMarker", m_refs)
    out += _prop(0, "AuthoredHipHeight", 0x04, _floats([2.0]))
    out += _prop(0, "Loop", 0x02, bytes([1 if clip.get("loop") else 0]))
    out += _prop(0, "Name", 0x01, _strings([clip["key"].split("/", 1)[1]]))
    out += _prop(0, "Priority", 0x12, _il32([_PRIO.get(clip.get("priority", "Action"), 2)]))
    out += _prop(1, "Name", 0x01, _strings(["Keyframe"] * len(kf_refs)))
    out += _prop(1, "Time", 0x04, _floats(kf_times))
    out += _prop(2, "CFrame", 0x10, _cframes(p_cfs))
    out += _prop(2, "EasingDirection", 0x12, _il32(p_ed))
    out += _prop(2, "EasingStyle", 0x12, _il32(p_es))
    out += _prop(2, "Name", 0x01, _strings(p_names))
    out += _prop(2, "Weight", 0x04, _floats(p_w))
    if marks:
        out += _prop(3, "Name", 0x01, _strings(m_names))
        out += _prop(3, "Value", 0x01, _strings(m_vals))
    out += _chunk(b"PRNT", _st.pack("<BI", 0, len(pairs)) + _refs([c for c, _ in pairs]) + _refs([p for _, p in pairs]))
    out += _chunk(b"END\x00", b"</roblox>")
    return bytes(out)
