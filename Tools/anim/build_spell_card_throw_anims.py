"""
build_spell_card_throw_anims.py — Author 4 bespoke second-order-spring-polished
R15 + R6 Spell Talisman Card-Throw animations in Blender for The Last Noobian
(matching the Kegare Cup 3D talisman throw style for B / N / H / CapsLock casts!):

  1. Spell_CardThrow         (oneshot, 0.68s, Action2) — Crisp 2-finger Onmyodo draw
     to chest/cheek -> snapping forearm & wrist flick forward launch -> taut follow-through!
  2. Spell_CardThrow_Mythic  (oneshot, 1.05s, Action3) — Dramatic sweeping two-hand
     sacred seal poise (left hand channeling chest-level, right hand raising glowing
     mythic card high) -> coiled torso twist -> radiant explosive forward launch!

Exports (100% LOCAL — zero Studio writes):
  - Assets/Shop/Spell_Anims/R15_Spell_CardThrow.rbxmx
  - Assets/Shop/Spell_Anims/R6_Spell_CardThrow.rbxmx
  - Assets/Shop/Spell_Anims/R15_Spell_CardThrow_Mythic.rbxmx
  - Assets/Shop/Spell_Anims/R6_Spell_CardThrow_Mythic.rbxmx
  - scratch/spell_card_anims.json  (compact manifest for Studio KeyframeSequence injection)
  - scratch/spell_previews/Spell_CardThrow_ContactSheet.png  (1920x920 Blender EEVEE QA strip
    showing 6 key progression frames for BOTH Standard & Mythic throws with a 3D glowing spell card!)

Run:
  "D:\\SteamLibrary\\steamapps\\common\\Blender\\blender.exe" --background --factory-startup --python Tools\\anim\\build_spell_card_throw_anims.py
"""

import bpy
import bmesh
import json
import math
import os
import sys
from mathutils import Euler, Matrix, Quaternion, Vector
from xml.sax.saxutils import escape

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import anim_tools as AT

ART_DIR   = r"C:\Users\ACER\.gemini\antigravity\brain\dea537d0-9db0-44a6-bd99-0697bf83b5b3"
OUT_RBXMX = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Shop\Spell_Anims"
OUT_JSON  = os.path.join(ART_DIR, "scratch", "spell_card_anims.json")
OUT_PNG   = os.path.join(ART_DIR, "scratch", "spell_previews", "Spell_CardThrow_ContactSheet.png")
CARD_STD_PNG = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Shop\Spell_Cards\SpellCard_Kitsunebi.png"
CARD_MYT_PNG = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Shop\Spell_Cards\SpellCard_Amaterasu.png"

os.makedirs(OUT_RBXMX, exist_ok=True)
os.makedirs(os.path.dirname(OUT_PNG), exist_ok=True)

D2R = math.pi / 180.0
TAU = 2.0 * math.pi
FPS = 30

R15_TREE = {
    "HumanoidRootPart": ["LowerTorso"],
    "LowerTorso":       ["UpperTorso", "LeftUpperLeg", "RightUpperLeg"],
    "UpperTorso":       ["Head", "LeftUpperArm", "RightUpperArm"],
    "Head":             [],
    "LeftUpperArm":     ["LeftLowerArm"],
    "LeftLowerArm":     ["LeftHand"],
    "LeftHand":         [],
    "RightUpperArm":    ["RightLowerArm"],
    "RightLowerArm":    ["RightHand"],
    "RightHand":        [],
    "LeftUpperLeg":     ["LeftLowerLeg"],
    "LeftLowerLeg":     ["LeftFoot"],
    "LeftFoot":         [],
    "RightUpperLeg":    ["RightLowerLeg"],
    "RightLowerLeg":    ["RightFoot"],
    "RightFoot":        [],
}

R15_JOINTS = [
    "LowerTorso", "UpperTorso", "Head",
    "LeftUpperArm", "LeftLowerArm", "LeftHand",
    "RightUpperArm", "RightLowerArm", "RightHand",
    "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
    "RightUpperLeg", "RightLowerLeg", "RightFoot",
]

# Snappy martial / Onmyodo second-order spring tuning (crisp wrist whip + controlled overshoot!)
R15_SPRING = {
    "LowerTorso":    (6.2, 0.80),
    "UpperTorso":    (5.8, 0.72),
    "Head":          (4.8, 0.65),
    "LeftUpperArm":  (6.0, 0.64),
    "LeftLowerArm":  (5.6, 0.58),
    "LeftHand":      (5.2, 0.54),
    "RightUpperArm": (7.2, 0.62),
    "RightLowerArm": (6.8, 0.56),
    "RightHand":     (6.5, 0.50),
    "LeftUpperLeg":  (6.5, 0.85),
    "LeftLowerLeg":  (6.5, 0.85),
    "LeftFoot":      (6.8, 0.88),
    "RightUpperLeg": (6.5, 0.85),
    "RightLowerLeg": (6.5, 0.85),
    "RightFoot":     (6.8, 0.88),
}


def r15_xf(rot_deg=(0, 0, 0), pos=(0, 0, 0)):
    rx, ry, rz = rot_deg
    m = Euler((rx * D2R, ry * D2R, rz * D2R), 'YXZ').to_matrix().to_4x4()
    m.translation = Vector(pos)
    return m


def pose_dict(**kwargs):
    d = {}
    for k, val in kwargs.items():
        if len(val) == 2 and isinstance(val[0], (tuple, list)):
            d[k] = r15_xf(val[0], val[1])
        else:
            d[k] = r15_xf(val)
    return d


def logq(q):
    if q.w < 0:
        q = Quaternion((-q.w, -q.x, -q.y, -q.z))
    v = Vector((q.x, q.y, q.z))
    s = v.length
    if s < 1e-9:
        return Vector((0, 0, 0))
    return v * (2.0 * math.atan2(s, q.w) / s)


def expq(r):
    a = r.length
    if a < 1e-9:
        return Quaternion((1, 0, 0, 0))
    return Quaternion(r / a, a)


def smoothstep(a):
    a = max(0.0, min(1.0, a))
    return a * a * (3.0 - 2.0 * a)


def eval_key_poses(key_poses, duration, loop, t):
    t = (t % duration) if (loop and duration > 0) else max(0.0, min(duration, t))
    k0, k1 = key_poses[0], key_poses[-1]
    for i in range(len(key_poses) - 1):
        if key_poses[i][0] <= t <= key_poses[i + 1][0]:
            k0, k1 = key_poses[i], key_poses[i + 1]
            break
    span = k1[0] - k0[0]
    a = 0.0 if span <= 1e-6 else smoothstep((t - k0[0]) / span)
    out = {}
    ident = Matrix.Identity(4)
    for j in (set(k0[1].keys()) | set(k1[1].keys())):
        m0 = k0[1].get(j, ident)
        m1 = k1[1].get(j, ident)
        q = m0.to_quaternion().slerp(m1.to_quaternion(), a)
        m = q.to_matrix().to_4x4()
        m.translation = m0.translation.lerp(m1.translation, a)
        out[j] = m
    return out


def spring_polish_track(key_poses, duration, loop, joint_list, spring_map, spring_scale=1.0):
    H = 240.0
    nsim = max(4, int(round(duration * H)))
    dt = duration / nsim
    ident = Matrix.Identity(4)

    active = [j for j in joint_list if any(j in kp[1] for kp in key_poses)]
    table = [eval_key_poses(key_poses, duration, loop, i * dt) for i in range(nsim + 1)]

    def orig_i(i):
        i = (i % nsim) if loop else max(0, min(nsim, i))
        return table[i]

    out_rot = {j: [None] * (nsim + 1) for j in active}
    out_pos = {j: [None] * (nsim + 1) for j in active}

    for j in active:
        f, z = spring_map.get(j, (6.0, 0.68))
        f = f * spring_scale
        w = TAU * f
        lag = 2.0 * z / w
        lead = int(round(lag / dt))
        q_ref = orig_i(0).get(j, ident).to_quaternion()
        q_ref_inv = q_ref.inverted()
        prev_r = None
        x = v = xp = vp = None
        for i in range(0, nsim + 1):
            T = orig_i(i + lead).get(j, ident)
            q = q_ref_inv @ T.to_quaternion()
            r = logq(q)
            if prev_r is not None and (r - prev_r).length > math.pi and r.length > 1e-6:
                alt = r - r.normalized() * TAU
                if (alt - prev_r).length < (r - prev_r).length:
                    r = alt
            prev_r = r
            p = T.translation
            if x is None:
                x, v = r.copy(), Vector((0, 0, 0))
                xp, vp = p.copy(), Vector((0, 0, 0))
            else:
                a_r = (w * w) * (r - x) - (2.0 * z * w) * v
                v += a_r * dt
                x += v * dt
                a_p = (w * w) * (p - xp) - (2.0 * z * w) * vp
                vp += a_p * dt
                xp += vp * dt
            out_rot[j][i] = q_ref @ expq(x)
            out_pos[j][i] = xp.copy()

    nframes = max(2, int(round(duration * FPS)))
    keys = []
    for fi in range(nframes + 1):
        t = (fi / nframes) * duration
        si = min(nsim, int(round((fi / nframes) * nsim)))
        tail = 0.0 if loop else max(0.0, min(1.0, ((fi / nframes) - 0.86) / 0.14))
        poses = {}
        for j in active:
            q = out_rot[j][si]
            p = out_pos[j][si]
            if tail > 0.0:
                endT = table[nsim].get(j, ident)
                q = q.slerp(endT.to_quaternion(), smoothstep(tail))
                p = p.lerp(endT.translation, smoothstep(tail))
            m = q.to_matrix().to_4x4()
            m.translation = p
            poses[j] = AT.cf_comps(m)
        keys.append({"t": round(t, 4), "p": poses})
    return keys


# ==============================================================================
# Author R15 Spell Card-Throw Animations (Upper-body focused so players can
# cast smoothly while running/strafing in combat — no foot lock!)
# ==============================================================================
def build_r15_clips():
    clips = {}

    # 1. Spell_CardThrow (oneshot, 0.68s) — Fast Onmyodo 2-finger Talisman Card Flick!
    #    Phase 1 (0.00->0.16s): Draw card sharply across chest to left shoulder/cheek, torso coils right
    #    Phase 2 (0.16->0.26s): Coiled hold & wrist cocked back (anticipation beat!)
    #    Phase 3 (0.26->0.38s): Whip right arm straight forward-out with explosive wrist snap!
    #    Phase 4 (0.38->0.52s): Taut Onmyo follow-through pointing two fingers at target
    #    Phase 5 (0.52->0.68s): Clean return to ready stance
    std_keys = [
        (0.00, pose_dict(
            UpperTorso=(0, 0, 0), Head=(0, 0, 0),
            RightUpperArm=(12, 0, 8), RightLowerArm=(24, 0, 0), RightHand=(0, 0, 0),
            LeftUpperArm=(10, 0, -8), LeftLowerArm=(22, 0, 0),  LeftHand=(0, 0, 0),
        )),
        (0.16, pose_dict(
            # Draw card tight across chest toward left collar, coil right shoulder back slightly
            UpperTorso=(-4, 24, -4), Head=(2, -20, 4),
            RightUpperArm=(62, 46, -12), RightLowerArm=(106, 0, 0), RightHand=(24, -22, -32),
            LeftUpperArm=(42, -22, -16), LeftLowerArm=(78, 0, 0),   LeftHand=(12, 16, 14),
        )),
        (0.24, pose_dict(
            # Peak coiled anticipation beat right before flick!
            UpperTorso=(-6, 30, -5), Head=(3, -26, 5),
            RightUpperArm=(68, 52, -16), RightLowerArm=(114, 0, 0), RightHand=(34, -28, -40),
            LeftUpperArm=(48, -26, -18), LeftLowerArm=(86, 0, 0),   LeftHand=(14, 18, 18),
        )),
        (0.37, pose_dict(
            # Whipping horizontal/forward talisman card launch snap!
            UpperTorso=(-9, -24, 5), Head=(4, 20, -4),
            RightUpperArm=(96, -18, 22), RightLowerArm=(10, 0, 0),  RightHand=(-22, 26, 36),
            LeftUpperArm=(-16, 26, -24), LeftLowerArm=(54, 0, 0),   LeftHand=(6, 0, 12),
        )),
        (0.50, pose_dict(
            # Crisp held follow-through blade-hand pointing forward
            UpperTorso=(-6, -16, 3), Head=(2, 14, -3),
            RightUpperArm=(88, -12, 18), RightLowerArm=(18, 0, 0),  RightHand=(-14, 18, 24),
            LeftUpperArm=(6, 14, -14),   LeftLowerArm=(42, 0, 0),   LeftHand=(4, 0, 6),
        )),
        (0.68, pose_dict(
            UpperTorso=(0, 0, 0), Head=(0, 0, 0),
            RightUpperArm=(12, 0, 8), RightLowerArm=(24, 0, 0), RightHand=(0, 0, 0),
            LeftUpperArm=(10, 0, -8), LeftLowerArm=(22, 0, 0),  LeftHand=(0, 0, 0),
        )),
    ]
    clips["Spell_CardThrow"] = {
        "loop": False, "priority": "Action2", "dur": 0.68,
        "release_t": 0.34,
        "keys": spring_polish_track(std_keys, 0.68, False, R15_JOINTS, R15_SPRING, 1.15),
    }

    # 2. Spell_CardThrow_Mythic (oneshot, 1.05s) — Grand Covert / Ultimate / Mythic Invocation Launch!
    #    Phase 1 (0.00->0.26s): Sweep Mythic card high overhead/beside face while left hand snaps Kuji seal at chest!
    #    Phase 2 (0.26->0.46s): Radiant dramatic hold — head tilted up, chest proud, card blazing overhead!
    #    Phase 3 (0.46->0.60s): Explosive forward-downward slicing card cast with full torso torque!
    #    Phase 4 (0.60->0.82s): Powerful heroic extended Onmyo palm follow-through
    #    Phase 5 (0.82->1.05s): Controlled return to stance
    myt_keys = [
        (0.00, pose_dict(
            LowerTorso=((0, 0, 0), (0, 0, 0)), UpperTorso=(0, 0, 0), Head=(0, 0, 0),
            RightUpperArm=(14, 0, 10), RightLowerArm=(26, 0, 0), RightHand=(0, 0, 0),
            LeftUpperArm=(12, 0, -10), LeftLowerArm=(24, 0, 0),  LeftHand=(0, 0, 0),
        )),
        (0.26, pose_dict(
            # Sweep mythic card high & clear above right shoulder; left hand forms crisp chest seal
            LowerTorso=((4, 18, -3), (0, 0.04, 0.04)),
            UpperTorso=(10, 26, -6), Head=(10, -18, 6),
            RightUpperArm=(146, -26, 38), RightLowerArm=(22, 0, 0),  RightHand=(16, -14, -18),
            LeftUpperArm=(60, -28, -14),  LeftLowerArm=(92, 0, 0),   LeftHand=(14, 18, 16),
        )),
        (0.44, pose_dict(
            # Peak charged invocation hold — heroic clear overhead silhouette!
            LowerTorso=((6, 24, -4), (0, 0.06, 0.06)),
            UpperTorso=(14, 32, -8), Head=(12, -22, 8),
            RightUpperArm=(158, -32, 44), RightLowerArm=(16, 0, 0),  RightHand=(22, -18, -22),
            LeftUpperArm=(66, -34, -12),  LeftLowerArm=(98, 0, 0),   LeftHand=(18, 22, 20),
        )),
        (0.58, pose_dict(
            # Explosive whipping cast straight forward!
            LowerTorso=((-8, -22, 4), (0, -0.06, -0.10)),
            UpperTorso=((-14, -32, 6)), Head=(6, 26, -5),
            RightUpperArm=(98, -10, 14), RightLowerArm=(8, 0, 0),   RightHand=(-26, 22, 34),
            LeftUpperArm=(-24, 28, -30), LeftLowerArm=(58, 0, 0),   LeftHand=(-10, 0, 14),
        )),
        (0.80, pose_dict(
            # Heroic resonant follow-through
            LowerTorso=((-5, -14, 2), (0, -0.03, -0.06)),
            UpperTorso=((-8, -20, 4)), Head=(4, 16, -3),
            RightUpperArm=(92, -8, 12), RightLowerArm=(14, 0, 0),   RightHand=(-16, 14, 22),
            LeftUpperArm=(12, 16, -18), LeftLowerArm=(46, 0, 0),    LeftHand=(4, 0, 8),
        )),
        (1.05, pose_dict(
            LowerTorso=((0, 0, 0), (0, 0, 0)), UpperTorso=(0, 0, 0), Head=(0, 0, 0),
            RightUpperArm=(14, 0, 10), RightLowerArm=(26, 0, 0), RightHand=(0, 0, 0),
            LeftUpperArm=(12, 0, -10), LeftLowerArm=(24, 0, 0),  LeftHand=(0, 0, 0),
        )),
    ]
    clips["Spell_CardThrow_Mythic"] = {
        "loop": False, "priority": "Action3", "dur": 1.05,
        "release_t": 0.54,
        "keys": spring_polish_track(myt_keys, 1.05, False, R15_JOINTS, R15_SPRING, 1.08),
    }

    return clips


# ==============================================================================
# Author Matching Calibrated R6 Spell Card-Throw Animations
# ==============================================================================
def build_r6_clips():
    S = AT.calibrate()
    R6_SPRING = {
        "RootJoint":      (6.0, 0.78),
        "Neck":           (4.8, 0.64),
        "Right Shoulder": (7.0, 0.58),
        "Left Shoulder":  (5.8, 0.62),
    }
    R6_UPPER = ["RootJoint", "Neck", "Right Shoulder", "Left Shoulder"]

    def r6_pose(lean=0, roll=0, twist=0, bob=0, sway=0, surge=0,
                nod=0, nyaw=0, nroll=0,
                rfwd=0, rout=0, rtwist=0,
                lfwd=0, lout=0, ltwist=0):
        pos = [0.0, 0.0, 0.0]
        ax_b, sg_b = S["bob"];   pos[ax_b] += sg_b * bob
        ax_s, sg_s = S["sway"];  pos[ax_s] += sg_s * sway
        ax_z, sg_z = S["surge"]; pos[ax_z] += sg_z * surge
        return {
            "RootJoint":      AT.xf((S["lean"] * lean, S["roll"] * roll, S["twist"] * twist), pos),
            "Neck":           AT.xf((S["nod"] * nod, S["nroll"] * nroll, S["nyaw"] * nyaw)),
            "Right Shoulder": AT.xf((S["armoutR"] * rout, rtwist, S["armfwdR"] * rfwd)),
            "Left Shoulder":  AT.xf((S["armoutL"] * lout, ltwist, S["armfwdL"] * lfwd)),
        }

    def make_r6(priority, dur, release_t, kposes, scale=1.0):
        raw_keys = spring_polish_track(kposes, dur, False, R6_UPPER, R6_SPRING, scale)
        keys = [{"t": k["t"], "p": {AT.POSE_OF[j]: c for j, c in k["p"].items()}} for k in raw_keys]
        return {"loop": False, "priority": priority, "dur": dur, "release_t": release_t, "keys": keys}

    clips = {}
    clips["Spell_CardThrow"] = make_r6("Action2", 0.68, 0.34, [
        (0.00, r6_pose(rfwd=14, rout=6, lfwd=12, lout=6)),
        (0.16, r6_pose(lean=5,  twist=-26, nod=-2, nyaw=22, nroll=4,  rfwd=96,  rout=-38, rtwist=-24, lfwd=68, lout=-18)),
        (0.24, r6_pose(lean=7,  twist=-32, nod=-3, nyaw=28, nroll=5,  rfwd=106, rout=-44, rtwist=-32, lfwd=76, lout=-22)),
        (0.37, r6_pose(lean=10, twist=28,  nod=-4, nyaw=-22, nroll=-4, rfwd=102, rout=20,  rtwist=28,  lfwd=-18, lout=26)),
        (0.50, r6_pose(lean=6,  twist=18,  nod=-2, nyaw=-14, nroll=-2, rfwd=94,  rout=14,  rtwist=16,  lfwd=10,  lout=14)),
        (0.68, r6_pose(rfwd=14, rout=6, lfwd=12, lout=6)),
    ], 1.15)

    clips["Spell_CardThrow_Mythic"] = make_r6("Action3", 1.05, 0.54, [
        (0.00, r6_pose(rfwd=14, rout=8, lfwd=12, lout=8)),
        (0.26, r6_pose(lean=-10, twist=-28, bob=0.05, nod=-12, nyaw=20, nroll=8,  rfwd=152, rout=26,  rtwist=-22, lfwd=88, lout=-30)),
        (0.44, r6_pose(lean=-14, twist=-36, bob=0.07, nod=-16, nyaw=26, nroll=10, rfwd=164, rout=32,  rtwist=-28, lfwd=96, lout=-36)),
        (0.58, r6_pose(lean=16,  twist=34,  bob=-0.06, surge=0.10, nod=-6, nyaw=-26, nroll=-6, rfwd=104, rout=14, rtwist=30, lfwd=-26, lout=32)),
        (0.80, r6_pose(lean=10,  twist=22,  bob=-0.03, surge=0.06, nod=-4, nyaw=-16, nroll=-3, rfwd=96,  rout=10, rtwist=18, lfwd=14,  lout=18)),
        (1.05, r6_pose(rfwd=14, rout=8, lfwd=12, lout=8)),
    ], 1.08)

    return clips


# ==============================================================================
# Export .rbxmx KeyframeSequences
# ==============================================================================
PRIO = {"Idle": 0, "Movement": 1, "Action": 2, "Action2": 3, "Action3": 4, "Action4": 5, "Core": 1000}
IDENT = [0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1]


def write_rbxmx(filepath, name, clip, tree):
    ref = [0]
    def rid():
        ref[0] += 1
        return f"RBX{ref[0]}"
    def num(v):
        s = repr(float(v))
        return "0" if s in ("0.0", "-0.0") else s
    def cframe_xml(c):
        names = ["X", "Y", "Z", "R00", "R01", "R02", "R10", "R11", "R12", "R20", "R21", "R22"]
        return '<CoordinateFrame name="CFrame">' + "".join(f"<{n}>{num(v)}</{n}>" for n, v in zip(names, c)) + "</CoordinateFrame>"

    def build_pose(node_name, pose_map):
        kids = "".join(build_pose(ch, pose_map) for ch in tree.get(node_name, []))
        has = node_name in pose_map
        c = pose_map[node_name] if has else IDENT
        w = 1 if has else 0
        if not has and not kids and node_name != "HumanoidRootPart":
            return ""
        return (
            f'<Item class="Pose" referent="{rid()}"><Properties>'
            f'{cframe_xml(c)}<token name="EasingDirection">0</token>'
            f'<token name="EasingStyle">0</token><float name="MaskWeight">0</float>'
            f'<string name="Name">{escape(node_name)}</string>'
            f'<float name="Weight">{num(w)}</float></Properties>{kids}</Item>'
        )

    parts = [
        '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
        'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4"><External>null</External><External>nil</External>',
        f'<Item class="KeyframeSequence" referent="{rid()}"><Properties>'
        f'<float name="AuthoredHipHeight">2</float>'
        f'<bool name="Loop">false</bool>'
        f'<string name="Name">{escape(name)}</string>'
        f'<token name="Priority">{PRIO.get(clip["priority"], 3)}</token></Properties>',
    ]
    for k in clip["keys"]:
        root_xml = build_pose("HumanoidRootPart", k["p"])
        parts.append(
            f'<Item class="Keyframe" referent="{rid()}"><Properties>'
            f'<string name="Name">Keyframe</string><float name="Time">{num(k["t"])}</float></Properties>'
            f'{root_xml}</Item>'
        )
    parts.append("</Item></roblox>")
    with open(filepath, "w", encoding="utf-8") as fh:
        fh.write("".join(parts))


# ==============================================================================
# Visual QA Contact Sheet in Blender EEVEE:
#   Top Row    : 6 progression keyframes of Standard Spell_CardThrow (R15) + glowing Kitsunebi card!
#   Bottom Row : 6 progression keyframes of Mythic Spell_CardThrow_Mythic (R15) + blazing Amaterasu card!
# ==============================================================================
def render_contact_sheet(r15_clips):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE", "CYCLES"):
        try:
            sc.render.engine = eng
            break
        except TypeError:
            pass

    w = bpy.data.worlds.new("AnimQAWorld")
    sc.world = w
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.016, 0.012, 0.026, 1.0)
    bg.inputs["Strength"].default_value = 0.85

    def mat(name, col, metal=0.0, rough=0.45, em=0.0):
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        b.inputs["Base Color"].default_value = (*col, 1.0)
        b.inputs["Metallic"].default_value = metal
        b.inputs["Roughness"].default_value = rough
        if em > 0:
            b.inputs["Emission Color"].default_value = (*col, 1.0)
            b.inputs["Emission Strength"].default_value = em
        return m

    m_skin   = mat("Skin",   (0.92, 0.78, 0.68), rough=0.52)
    m_coat   = mat("Coat",   (0.14, 0.16, 0.24), rough=0.48)
    m_trim   = mat("Trim",   (0.68, 0.14, 0.20), rough=0.42)
    m_pants  = mat("Pants",  (0.10, 0.10, 0.14), rough=0.58)
    m_gold   = mat("Gold",   (0.96, 0.78, 0.34), metal=0.90, rough=0.22, em=0.6)
    m_cyan   = mat("Cyan",   (0.32, 0.82, 1.00), em=3.2)
    m_amber  = mat("Amber",  (1.00, 0.74, 0.22), em=3.6)
    m_head   = mat("HeadTxt",(1.00, 0.84, 0.42), em=1.5)
    m_sub    = mat("SubTxt", (0.78, 0.82, 0.92), em=1.0)
    m_floor  = mat("Floor",  (0.05, 0.04, 0.08), rough=0.40)

    R15_OFF = {
        "LowerTorso":    ("HumanoidRootPart", (0, -0.25, 0),  (0, 0, 0),     (1.4, 0.55, 0.8),  m_coat),
        "UpperTorso":    ("LowerTorso",       (0, 0.25, 0),   (0, -0.65, 0), (1.6, 1.3, 0.85),  m_coat),
        "Head":          ("UpperTorso",       (0, 0.65, 0),   (0, -0.55, 0), (1.12, 1.12, 1.12),m_skin),
        "LeftUpperArm":  ("UpperTorso",       (-1.1, 0.45, 0),(0, 0.45, 0),  (0.54, 1.0, 0.54), m_trim),
        "LeftLowerArm":  ("LeftUpperArm",     (0, -0.45, 0),  (0, 0.42, 0),  (0.46, 0.9, 0.46), m_skin),
        "LeftHand":      ("LeftLowerArm",     (0, -0.42, 0),  (0, 0.15, 0),  (0.40, 0.35, 0.40),m_skin),
        "RightUpperArm": ("UpperTorso",       (1.1, 0.45, 0), (0, 0.45, 0),  (0.54, 1.0, 0.54), m_trim),
        "RightLowerArm": ("RightUpperArm",    (0, -0.45, 0),  (0, 0.42, 0),  (0.46, 0.9, 0.46), m_skin),
        "RightHand":     ("RightLowerArm",    (0, -0.42, 0),  (0, 0.15, 0),  (0.40, 0.35, 0.40),m_skin),
        "LeftUpperLeg":  ("LowerTorso",       (-0.45, -0.25, 0),(0, 0.55, 0),(0.60, 1.15, 0.60),m_pants),
        "LeftLowerLeg":  ("LeftUpperLeg",     (0, -0.55, 0),  (0, 0.52, 0),  (0.52, 1.05, 0.52),m_pants),
        "LeftFoot":      ("LeftLowerLeg",     (0, -0.52, 0),  (0, 0.15, 0),  (0.54, 0.30, 0.85),m_trim),
        "RightUpperLeg": ("LowerTorso",       (0.45, -0.25, 0),(0, 0.55, 0), (0.60, 1.15, 0.60),m_pants),
        "RightLowerLeg": ("RightUpperLeg",    (0, -0.55, 0),  (0, 0.52, 0),  (0.52, 1.05, 0.52),m_pants),
        "RightFoot":     ("RightLowerLeg",    (0, -0.52, 0),  (0, 0.15, 0),  (0.54, 0.30, 0.85),m_trim),
    }

    def add_txt(s, loc, sz, m):
        bpy.ops.object.text_add(location=loc, rotation=(math.radians(90), 0, 0))
        o = bpy.context.active_object
        o.data.body = s; o.data.size = sz
        o.data.align_x = 'CENTER'; o.data.align_y = 'CENTER'
        o.data.extrude = 0.02
        o.data.materials.append(m)
        if hasattr(o, "visible_shadow"):
            o.visible_shadow = False
        return o

    M4 = AT.M4
    rows = [
        ("Spell_CardThrow",        "ROW 1: STANDARD SPELL CARD THROW (0.68s  |  B / N / H / CAPS LOCK)",  4.6, m_cyan,  [0.00, 0.22, 0.34, 0.54, 0.72, 0.96]),
        ("Spell_CardThrow_Mythic", "ROW 2: MYTHIC / COVERT / ULTIMATE THROW (1.05s  |  INVOCATION LAUNCH)", -4.8, m_amber, [0.00, 0.24, 0.42, 0.56, 0.76, 0.96]),
    ]
    labels_std = ["1. READY (0.00s)", "2. DRAW (0.15s)", "3. COIL (0.24s)", "4. LAUNCH! (0.37s)", "5. FOLLOW (0.50s)", "6. RECOVER (0.66s)"]
    labels_myt = ["1. READY (0.00s)", "2. RAISE (0.25s)", "3. CHARGE! (0.44s)", "4. LAUNCH! (0.58s)", "5. FOLLOW (0.80s)", "6. RECOVER (1.02s)"]

    add_txt("THE LAST NOOBIAN  -  BLENDER SPELL TALISMAN CARD-THROW ANIMATIONS (R15 & R6)", (0, -2.0, 9.8), 0.62, m_head)

    for r_idx, (cname, rtitle, z_base, card_mat, fracs) in enumerate(rows):
        clip = r15_clips[cname]
        add_txt(rtitle, (0, -2.0, z_base + 3.45), 0.42, card_mat)
        lbls = labels_std if r_idx == 0 else labels_myt
        for idx, frac in enumerate(fracs):
            ki = min(len(clip["keys"]) - 1, int(round(frac * (len(clip["keys"]) - 1))))
            pmap = clip["keys"][ki]["p"]
            # Place left-to-right in BLENDER X (remember M4 negates Roblox X, so pass xoff in Blender world!)
            x_bl = (idx - 2.5) * 4.55
            # Turn character ~42 deg to the right (facing toward camera-right) so forward throw reads cleanly left->right!
            root_cf = Euler((0, math.radians(-132), 0), 'YXZ').to_matrix().to_4x4()
            place_bl = Matrix.Translation(Vector((x_bl, 0.0, z_base)))
            world = {"HumanoidRootPart": root_cf}
            for j in R15_JOINTS:
                p0, a0, a1, sz, mt = R15_OFF[j]
                T = AT.cf_from(pmap[j]) if j in pmap else Matrix.Identity(4)
                world[j] = world[p0] @ Matrix.Translation(Vector(a0)) @ T @ Matrix.Translation(Vector(a1)).inverted()
                bm_cf = place_bl @ (M4 @ world[j] @ M4)
                bpy.ops.mesh.primitive_cube_add(size=1.0)
                o = bpy.context.active_object
                o.scale = (sz[0] * 0.90, sz[2] * 0.90, sz[1] * 0.90)
                bpy.ops.object.transform_apply(scale=True)
                o.matrix_world = bm_cf
                o.data.materials.append(mt)
                if hasattr(o, "visible_shadow"):
                    o.visible_shadow = False

            # Spawn a glowing 3D Talisman Card held cleanly at RightHand fingertips (or soaring forward on launch frames 3 & 4!)
            if idx < 5:
                rh_bl = place_bl @ (M4 @ world["RightHand"] @ M4)
                bpy.ops.mesh.primitive_cube_add(size=1.0)
                card = bpy.context.active_object
                card.scale = (0.68, 0.06, 1.02)
                bpy.ops.object.transform_apply(scale=True)
                if idx >= 3:
                    # Card launched briskly forward along character's LookVector (-Z in Roblox)!
                    dist = 2.15 + (idx - 3) * 1.15
                    fly_rb = root_cf @ Matrix.Translation(Vector((0.35, 0.85, -dist)))
                    card.matrix_world = place_bl @ (M4 @ fly_rb @ M4) @ Euler((math.radians(78), 0, math.radians(32 + idx * 35)), 'XYZ').to_matrix().to_4x4()
                else:
                    card.matrix_world = rh_bl @ Matrix.Translation(Vector((0, -0.35, -0.42))) @ Euler((math.radians(14), 0, math.radians(18)), 'XYZ').to_matrix().to_4x4()
                card.data.materials.append(card_mat)
                if hasattr(card, "visible_shadow"):
                    card.visible_shadow = False

            add_txt(lbls[idx], (x_bl, -2.0, z_base - 3.25), 0.34, m_sub)

    # Dark clean matte backdrop (no harsh overlapping shadows)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 6.0, 0.0))
    bk = bpy.context.active_object
    bk.scale = (44, 0.2, 30)
    bk.data.materials.append(m_floor)

    cd = bpy.data.cameras.new("QACam")
    cd.type = 'ORTHO'
    cd.ortho_scale = 34.5
    cam = bpy.data.objects.new("QACam", cd)
    sc.collection.objects.link(cam)
    cam.location = Vector((0, -24.0, 0.6))
    cam.rotation_euler = Euler((math.radians(90), 0, 0), 'XYZ')
    sc.camera = cam

    for lp, lc, le in [((10, -18, 12), (1.0, 0.92, 0.84), 8500), ((-12, -16, 6), (0.68, 0.82, 1.0), 5500), ((0, -14, -10), (1.0, 0.72, 0.45), 4200)]:
        ld = bpy.data.lights.new("L", type='POINT')
        ld.color = lc; ld.energy = le
        if hasattr(ld, "use_shadow"):
            ld.use_shadow = False
        lo = bpy.data.objects.new("L", ld)
        lo.location = lp
        sc.collection.objects.link(lo)

    sc.render.resolution_x = 1920
    sc.render.resolution_y = 1080
    sc.render.image_settings.file_format = 'PNG'
    sc.render.filepath = OUT_PNG
    bpy.ops.render.render(write_still=True)
    print(f"Rendered Card-Throw QA Contact Sheet -> {OUT_PNG} ({os.path.getsize(OUT_PNG)} bytes)")


def main():
    r15 = build_r15_clips()
    r6  = build_r6_clips()

    R6_TREE = {
        "HumanoidRootPart": ["Torso"],
        "Torso": ["Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg"],
    }

    for name, clip in r15.items():
        fp = os.path.join(OUT_RBXMX, f"R15_{name}.rbxmx")
        write_rbxmx(fp, name, clip, R15_TREE)
        print(f"R15 {name:24s}: {len(clip['keys']):2d} keys ({clip['dur']:.2f}s) -> {os.path.basename(fp)}")

    for name, clip in r6.items():
        fp = os.path.join(OUT_RBXMX, f"R6_{name}.rbxmx")
        write_rbxmx(fp, name, clip, R6_TREE)
        print(f"R6  {name:24s}: {len(clip['keys']):2d} keys ({clip['dur']:.2f}s) -> {os.path.basename(fp)}")

    with open(OUT_JSON, "w", encoding="utf-8") as fh:
        json.dump({"R15": r15, "R6": r6}, fh)
    print(f"Saved animation manifest -> {OUT_JSON} ({os.path.getsize(OUT_JSON)} bytes)")

    render_contact_sheet(r15)


if __name__ == "__main__":
    main()
