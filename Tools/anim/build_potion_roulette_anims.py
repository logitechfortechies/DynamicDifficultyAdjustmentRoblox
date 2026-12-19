"""
Author 8 bespoke, second-order-spring-polished R15 + R6 animations in Blender for
The Last Noobian — Shrine Keeper Potion Roulette ("Kegare Cup"):
  1. Keeper_Idle       (loop, 3.0s) — serene shrine keeper breathing & poised hands
  2. Keeper_Talk       (oneshot, 1.8s) — warm expressive banter gesture & head tilt
  3. Keeper_Pour       (oneshot, 2.2s) — ritual 3-cup pour sweep left -> center -> right
  4. Keeper_Drink      (oneshot, 2.0s) — scoop cup, cheeky toast, head-back gulp & shudder
  5. Keeper_TipsyIdle  (loop, 2.6s) — playful tipsy sway, cheek-hand giggle & dreamy head tilt
  6. Keeper_TauntDance (loop, 2.0s) — joyful bouncy victory/taunt dance & arm swings
  7. Keeper_Bust       (oneshot, 2.4s) — hands-to-head dizzy stagger & dramatic counter slump
  8. Player_Drink      (oneshot, 1.6s) — crisp glass lift, toast & gulp

Exports:
  - R15 & R6 .rbxmx KeyframeSequences -> Assets\\Shop\\PR_Anims\\
  - Compact JSON manifest -> scratch\\pr_anims.json (for direct Studio KeyframeSequence injection)
  - Visual QA contact-sheet render -> scratch\\pr_previews\\PR_Anims_ContactSheet.png

Run with:
  "D:\\SteamLibrary\\steamapps\\common\\Blender\\blender.exe" --background --python Tools\\anim\\build_potion_roulette_anims.py
"""

import bpy
import json
import math
import os
import sys
from mathutils import Euler, Matrix, Quaternion, Vector
from xml.sax.saxutils import escape

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import anim_tools as AT

OUT_RBXMX = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Shop\PR_Anims"
OUT_JSON  = r"C:\Users\ACER\.gemini\antigravity\brain\dea537d0-9db0-44a6-bd99-0697bf83b5b3\scratch\pr_anims.json"
OUT_PNG   = r"C:\Users\ACER\.gemini\antigravity\brain\dea537d0-9db0-44a6-bd99-0697bf83b5b3\scratch\pr_previews\PR_Anims_ContactSheet.png"

os.makedirs(OUT_RBXMX, exist_ok=True)
os.makedirs(os.path.dirname(OUT_PNG), exist_ok=True)

D2R = math.pi / 180.0
TAU = 2.0 * math.pi
FPS = 30

# ==============================================================================
# R15 Hierarchy (matches Roblox standard R15 RigAttachments — identity rest axes:
# +X = Right, +Y = Up, -Z = Forward)
# ==============================================================================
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

# Second-order spring frequencies (Hz, damping) per joint for natural weight & overlap!
R15_SPRING = {
    "LowerTorso":    (5.2, 0.82),
    "UpperTorso":    (4.8, 0.76),
    "Head":          (4.0, 0.62),
    "LeftUpperArm":  (5.0, 0.64),
    "LeftLowerArm":  (4.6, 0.58),
    "LeftHand":      (4.2, 0.56),
    "RightUpperArm": (5.2, 0.64),
    "RightLowerArm": (4.8, 0.58),
    "RightHand":     (4.4, 0.56),
    "LeftUpperLeg":  (6.2, 0.85),
    "LeftLowerLeg":  (6.2, 0.85),
    "LeftFoot":      (6.5, 0.88),
    "RightUpperLeg": (6.2, 0.85),
    "RightLowerLeg": (6.2, 0.85),
    "RightFoot":     (6.5, 0.88),
}


def r15_xf(rot_deg=(0, 0, 0), pos=(0, 0, 0)):
    """Roblox R15 Pose CFrame from Euler XYZ degrees + translation."""
    rx, ry, rz = rot_deg
    m = Euler((rx * D2R, ry * D2R, rz * D2R), 'YXZ').to_matrix().to_4x4()
    m.translation = Vector(pos)
    return m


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
    """Interpolate a list of (time, {joint: Matrix}) with smoothstep + slerp."""
    if loop and duration > 0:
        t = t % duration
    else:
        t = max(0.0, min(duration, t))

    # Find bracketing keyframes
    k0 = key_poses[0]
    k1 = key_poses[-1]
    for i in range(len(key_poses) - 1):
        if key_poses[i][0] <= t <= key_poses[i + 1][0]:
            k0 = key_poses[i]
            k1 = key_poses[i + 1]
            break
    span = k1[0] - k0[0]
    a = 0.0 if span <= 1e-6 else smoothstep((t - k0[0]) / span)

    out = {}
    all_j = set(k0[1].keys()) | set(k1[1].keys())
    ident = Matrix.Identity(4)
    for j in all_j:
        m0 = k0[1].get(j, ident)
        m1 = k1[1].get(j, ident)
        q = m0.to_quaternion().slerp(m1.to_quaternion(), a)
        m = q.to_matrix().to_4x4()
        m.translation = m0.translation.lerp(m1.translation, a)
        out[j] = m
    return out


def spring_polish_track(key_poses, duration, loop, joint_list, spring_map, spring_scale=1.0):
    """Run a 240Hz second-order spring with phase-lead on every joint, then sample at 30 FPS!"""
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
        f, z = spring_map.get(j, (5.0, 0.72))
        f = f * spring_scale
        w = TAU * f
        lag = 2.0 * z / w
        lead = int(round(lag / dt))
        q_ref = orig_i(0).get(j, ident).to_quaternion()
        q_ref_inv = q_ref.inverted()
        prev_r = None
        x = v = xp = vp = None
        cycles = 3 if loop else 1
        start = -nsim * (cycles - 1)
        for i in range(start, nsim + 1):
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
            if i >= 0:
                out_rot[j][i] = q_ref @ expq(x)
                out_pos[j][i] = xp.copy()

    # Sample cleanly at FPS (30 Hz)
    nframes = max(2, int(round(duration * FPS)))
    keys = []
    for fi in range(nframes + 1):
        t = (fi / nframes) * duration
        si = min(nsim, int(round((fi / nframes) * nsim)))
        # Blend last 12% of non-looping clips back onto exact target end pose
        tail = 0.0 if loop else max(0.0, min(1.0, ((fi / nframes) - 0.88) / 0.12))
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
# Author all 8 R15 Animations (rich anime bartender/shrine-maiden character!)
# ==============================================================================
def pose_dict(**kwargs):
    """Build {joint: Matrix} from compact (rx, ry, rz) or ((rx,ry,rz), (px,py,pz))."""
    d = {}
    for k, val in kwargs.items():
        if len(val) == 2 and isinstance(val[0], (tuple, list)):
            d[k] = r15_xf(val[0], val[1])
        else:
            d[k] = r15_xf(val)
    return d


def build_r15_clips():
    clips = {}

    # 1. Keeper_Idle (loop, 3.0s) — serene poised shrine maiden behind the counter
    k_idle = [
        (0.00, pose_dict(
            LowerTorso=((0, 0, 0), (0, 0.0, 0)),
            UpperTorso=(-3, 2, 1),
            Head=(2, -3, 3),
            RightUpperArm=(18, -12, 12), RightLowerArm=(38, 0, 0), RightHand=(6, 0, -5),
            LeftUpperArm=(16, 12, -12),  LeftLowerArm=(34, 0, 0),  LeftHand=(5, 0, 5),
        )),
        (0.75, pose_dict(
            LowerTorso=((0, 2, 1), (0.03, 0.04, 0)),
            UpperTorso=(-1, 3, 2),
            Head=(4, 2, 5),
            RightUpperArm=(22, -14, 14), RightLowerArm=(44, 0, 0), RightHand=(10, 0, -8),
            LeftUpperArm=(14, 10, -10),  LeftLowerArm=(30, 0, 0),  LeftHand=(4, 0, 4),
        )),
        (1.50, pose_dict(
            LowerTorso=((0, 0, 0), (0, 0.01, 0)),
            UpperTorso=(-3, -2, -1),
            Head=(1, 4, -3),
            RightUpperArm=(16, -10, 10), RightLowerArm=(34, 0, 0), RightHand=(5, 0, -4),
            LeftUpperArm=(20, 14, -14),  LeftLowerArm=(42, 0, 0),  LeftHand=(8, 0, 6),
        )),
        (2.25, pose_dict(
            LowerTorso=((0, -2, -1), (-0.03, 0.04, 0)),
            UpperTorso=(-1, -3, -2),
            Head=(3, -2, -5),
            RightUpperArm=(20, -12, 12), RightLowerArm=(40, 0, 0), RightHand=(8, 0, -6),
            LeftUpperArm=(18, 12, -12),  LeftLowerArm=(38, 0, 0),  LeftHand=(6, 0, 5),
        )),
        (3.00, pose_dict(
            LowerTorso=((0, 0, 0), (0, 0.0, 0)),
            UpperTorso=(-3, 2, 1),
            Head=(2, -3, 3),
            RightUpperArm=(18, -12, 12), RightLowerArm=(38, 0, 0), RightHand=(6, 0, -5),
            LeftUpperArm=(16, 12, -12),  LeftLowerArm=(34, 0, 0),  LeftHand=(5, 0, 5),
        )),
    ]
    clips["Keeper_Idle"] = {"loop": True, "priority": "Idle", "dur": 3.0, "keys": spring_polish_track(k_idle, 3.0, True, R15_JOINTS, R15_SPRING, 0.85)}

    # 2. Keeper_Talk (oneshot, 1.8s) — warm expressive gesture, cheeky head tilt, open palms
    k_talk = [
        (0.00, pose_dict(
            LowerTorso=((0, 0, 0), (0, 0, 0)), UpperTorso=(-2, 0, 0), Head=(0, 0, 0),
            RightUpperArm=(18, -10, 12), RightLowerArm=(36, 0, 0), RightHand=(0, 0, 0),
            LeftUpperArm=(16, 10, -12),  LeftLowerArm=(34, 0, 0),  LeftHand=(0, 0, 0),
        )),
        (0.40, pose_dict(
            LowerTorso=((-4, 4, 0), (0, 0.03, -0.05)), UpperTorso=(-7, 6, 3), Head=(6, -6, 10),
            RightUpperArm=(48, -16, 22), RightLowerArm=(56, 0, 0), RightHand=(18, 15, -14),
            LeftUpperArm=(34, 14, -18),  LeftLowerArm=(46, 0, 0),  LeftHand=(12, -10, 10),
        )),
        (0.95, pose_dict(
            LowerTorso=((-5, -4, 0), (0, 0.02, -0.06)), UpperTorso=(-8, -6, -3), Head=(4, 8, -9),
            RightUpperArm=(36, -12, 18), RightLowerArm=(44, 0, 0), RightHand=(10, 8, -10),
            LeftUpperArm=(54, 18, -24),  LeftLowerArm=(60, 0, 0),  LeftHand=(20, -16, 14),
        )),
        (1.40, pose_dict(
            LowerTorso=((-2, 2, 0), (0, 0.03, -0.02)), UpperTorso=(-4, 3, 2), Head=(3, -3, 6),
            RightUpperArm=(30, -14, 16), RightLowerArm=(48, 0, 0), RightHand=(12, 6, -6),
            LeftUpperArm=(28, 12, -16),  LeftLowerArm=(44, 0, 0),  LeftHand=(10, -6, 6),
        )),
        (1.80, pose_dict(
            LowerTorso=((0, 0, 0), (0, 0, 0)), UpperTorso=(-2, 0, 0), Head=(0, 0, 0),
            RightUpperArm=(18, -10, 12), RightLowerArm=(36, 0, 0), RightHand=(0, 0, 0),
            LeftUpperArm=(16, 10, -12),  LeftLowerArm=(34, 0, 0),  LeftHand=(0, 0, 0),
        )),
    ]
    clips["Keeper_Talk"] = {"loop": False, "priority": "Action", "dur": 1.8, "keys": spring_polish_track(k_talk, 1.8, False, R15_JOINTS, R15_SPRING, 1.0)}

    # 3. Keeper_Pour (oneshot, 2.2s) — ritual 3-cup pour sweep left -> center -> right
    k_pour = [
        (0.00, pose_dict(
            LowerTorso=((0, 0, 0), (0, 0, 0)), UpperTorso=(-3, 0, 0), Head=(0, 0, 0),
            RightUpperArm=(20, -10, 12), RightLowerArm=(38, 0, 0), RightHand=(0, 0, 0),
            LeftUpperArm=(16, 10, -12),  LeftLowerArm=(36, 0, 0),  LeftHand=(0, 0, 0),
        )),
        (0.45, pose_dict(
            LowerTorso=((-6, 16, 0), (0.08, -0.04, -0.08)), UpperTorso=(-10, 18, 4), Head=(-12, 14, 6),
            RightUpperArm=(74, 24, 14), RightLowerArm=(32, 0, 0), RightHand=(-26, 0, -45),
            LeftUpperArm=(24, 14, -14), LeftLowerArm=(58, 0, 0), LeftHand=(8, 0, 8),
        )),
        (0.95, pose_dict(
            LowerTorso=((-7, 2, 0), (0.0, -0.05, -0.09)), UpperTorso=(-11, 2, 2), Head=(-14, 0, -3),
            RightUpperArm=(78, 2, 16), RightLowerArm=(30, 0, 0), RightHand=(-32, 0, -52),
            LeftUpperArm=(26, 16, -14), LeftLowerArm=(60, 0, 0), LeftHand=(10, 0, 8),
        )),
        (1.45, pose_dict(
            LowerTorso=((-6, -16, 0), (-0.08, -0.04, -0.08)), UpperTorso=(-10, -18, -4), Head=(-12, -16, -7),
            RightUpperArm=(72, -22, 24), RightLowerArm=(28, 0, 0), RightHand=(-28, 0, -48),
            LeftUpperArm=(22, 12, -16), LeftLowerArm=(54, 0, 0), LeftHand=(6, 0, 6),
        )),
        (1.85, pose_dict(
            LowerTorso=((2, -4, 0), (0, 0.04, 0)), UpperTorso=(2, -4, 2), Head=(6, 0, 8),
            RightUpperArm=(54, -14, 22), RightLowerArm=(58, 0, 0), RightHand=(18, 0, 12),
            LeftUpperArm=(20, 12, -12),  LeftLowerArm=(42, 0, 0),  LeftHand=(6, 0, 6),
        )),
        (2.20, pose_dict(
            LowerTorso=((0, 0, 0), (0, 0, 0)), UpperTorso=(-3, 0, 0), Head=(0, 0, 0),
            RightUpperArm=(20, -10, 12), RightLowerArm=(38, 0, 0), RightHand=(0, 0, 0),
            LeftUpperArm=(16, 10, -12),  LeftLowerArm=(36, 0, 0),  LeftHand=(0, 0, 0),
        )),
    ]
    clips["Keeper_Pour"] = {"loop": False, "priority": "Action", "dur": 2.2, "keys": spring_polish_track(k_pour, 2.2, False, R15_JOINTS, R15_SPRING, 1.05)}

    # 4. Keeper_Drink (oneshot, 2.0s) — reach forward, lift toast, throw head back & gulp, shudder!
    k_drink = [
        (0.00, pose_dict(
            LowerTorso=((0, 0, 0), (0, 0, 0)), UpperTorso=(-3, 0, 0), Head=(0, 0, 0),
            RightUpperArm=(20, -10, 12), RightLowerArm=(38, 0, 0), RightHand=(0, 0, 0),
            LeftUpperArm=(16, 10, -12),  LeftLowerArm=(36, 0, 0),  LeftHand=(0, 0, 0),
        )),
        (0.35, pose_dict(
            # Reach forward to scoop the glass
            LowerTorso=((-8, 8, 0), (0, -0.05, -0.10)), UpperTorso=(-12, 10, 3), Head=(-8, 6, 4),
            RightUpperArm=(66, 10, 8), RightLowerArm=(22, 0, 0), RightHand=(12, 0, 0),
            LeftUpperArm=(12, 14, -14), LeftLowerArm=(48, 0, 0), LeftHand=(6, 0, 6),
        )),
        (0.72, pose_dict(
            # Cheeky toast lift up in front of face
            LowerTorso=((2, 4, 2), (0, 0.04, 0)), UpperTorso=(3, 4, 2), Head=(6, -4, 9),
            RightUpperArm=(86, 18, 12), RightLowerArm=(82, 0, 0), RightHand=(16, -14, -12),
            LeftUpperArm=(22, 14, -16), LeftLowerArm=(56, 0, 0), LeftHand=(10, 0, 8),
        )),
        (1.18, pose_dict(
            # Head tilted way back — downing the elixir in one gulp!
            LowerTorso=((6, 0, 2), (0, 0.06, 0.05)), UpperTorso=(12, 0, 3), Head=(32, 0, 6),
            RightUpperArm=(102, 22, 14), RightLowerArm=(104, 0, 0), RightHand=(36, -18, -16),
            LeftUpperArm=(28, 12, -20),  LeftLowerArm=(64, 0, 0),  LeftHand=(12, 0, 12),
        )),
        (1.58, pose_dict(
            # Sharp spicy shudder reaction!
            LowerTorso=((-4, -6, -4), (0, -0.04, -0.03)), UpperTorso=(-6, -8, -5), Head=(-10, -16, -14),
            RightUpperArm=(42, -16, 22), RightLowerArm=(52, 0, 0), RightHand=(-10, 0, -12),
            LeftUpperArm=(34, 18, -22),  LeftLowerArm=(70, 0, 0),  LeftHand=(16, 0, 14),
        )),
        (2.00, pose_dict(
            LowerTorso=((0, 0, 0), (0, 0, 0)), UpperTorso=(-3, 0, 0), Head=(0, 0, 0),
            RightUpperArm=(20, -10, 12), RightLowerArm=(38, 0, 0), RightHand=(0, 0, 0),
            LeftUpperArm=(16, 10, -12),  LeftLowerArm=(36, 0, 0),  LeftHand=(0, 0, 0),
        )),
    ]
    clips["Keeper_Drink"] = {"loop": False, "priority": "Action2", "dur": 2.0, "keys": spring_polish_track(k_drink, 2.0, False, R15_JOINTS, R15_SPRING, 1.05)}

    # 5. Keeper_TipsyIdle (loop, 2.6s) — playfully intoxicated sway, hand near cheek giggling!
    k_tipsy = [
        (0.00, pose_dict(
            LowerTorso=((-2, 6, 6), (0.10, -0.03, 0)), UpperTorso=(-4, 8, 8), Head=(8, -10, 16),
            RightUpperArm=(24, -14, 24), RightLowerArm=(56, 0, 0), RightHand=(14, 0, -16),
            LeftUpperArm=(64, -22, -22), LeftLowerArm=(98, 0, 0), LeftHand=(18, 12, 16),
        )),
        (0.65, pose_dict(
            LowerTorso=((3, 0, 2), (0.04, 0.05, 0.02)), UpperTorso=(4, 2, 3), Head=(12, 4, 10),
            RightUpperArm=(32, -10, 28), RightLowerArm=(64, 0, 0), RightHand=(18, 0, -20),
            LeftUpperArm=(70, -24, -20), LeftLowerArm=(106, 0, 0), LeftHand=(22, 16, 20),
        )),
        (1.30, pose_dict(
            LowerTorso=((-3, -6, -6), (-0.10, -0.04, 0)), UpperTorso=(-5, -8, -9), Head=(6, 12, -18),
            RightUpperArm=(38, -8, 18),  RightLowerArm=(72, 0, 0), RightHand=(10, 0, -10),
            LeftUpperArm=(58, -18, -26), LeftLowerArm=(92, 0, 0), LeftHand=(14, 10, 12),
        )),
        (1.95, pose_dict(
            LowerTorso=((2, -2, -2), (-0.04, 0.05, -0.02)), UpperTorso=(3, -2, -3), Head=(10, -4, -10),
            RightUpperArm=(28, -12, 22), RightLowerArm=(60, 0, 0), RightHand=(14, 0, -14),
            LeftUpperArm=(66, -22, -22), LeftLowerArm=(100, 0, 0), LeftHand=(18, 14, 16),
        )),
        (2.60, pose_dict(
            LowerTorso=((-2, 6, 6), (0.10, -0.03, 0)), UpperTorso=(-4, 8, 8), Head=(8, -10, 16),
            RightUpperArm=(24, -14, 24), RightLowerArm=(56, 0, 0), RightHand=(14, 0, -16),
            LeftUpperArm=(64, -22, -22), LeftLowerArm=(98, 0, 0), LeftHand=(18, 12, 16),
        )),
    ]
    clips["Keeper_TipsyIdle"] = {"loop": True, "priority": "Movement", "dur": 2.6, "keys": spring_polish_track(k_tipsy, 2.6, True, R15_JOINTS, R15_SPRING, 0.78)}

    # 6. Keeper_TauntDance (loop, 1.8s) — bouncy anime victory / taunt dance!
    k_dance = [
        (0.00, pose_dict(
            LowerTorso=((0, 10, 7), (0.12, -0.10, 0)), UpperTorso=(-4, 12, 6), Head=(4, -10, 14),
            RightUpperArm=(78, -14, 38), RightLowerArm=(86, 0, 0), RightHand=(16, 0, -16),
            LeftUpperArm=(24, 16, -28),  LeftLowerArm=(68, 0, 0),  LeftHand=(10, 0, 12),
            RightUpperLeg=(18, 0, 5), RightLowerLeg=(-28, 0, 0),
            LeftUpperLeg=(18, 0, -5), LeftLowerLeg=(-28, 0, 0),
        )),
        (0.45, pose_dict(
            LowerTorso=((0, 0, 0), (0.0, 0.10, 0)), UpperTorso=(3, 0, 0), Head=(8, 0, 0),
            RightUpperArm=(54, -12, 32), RightLowerArm=(70, 0, 0), RightHand=(12, 0, -10),
            LeftUpperArm=(54, 12, -32),  LeftLowerArm=(70, 0, 0),  LeftHand=(12, 0, 10),
            RightUpperLeg=(4, 0, 3), RightLowerLeg=(-6, 0, 0),
            LeftUpperLeg=(4, 0, -3), LeftLowerLeg=(-6, 0, 0),
        )),
        (0.90, pose_dict(
            LowerTorso=((0, -10, -7), (-0.12, -0.10, 0)), UpperTorso=(-4, -12, -6), Head=(4, 10, -14),
            RightUpperArm=(24, -16, 28), RightLowerArm=(68, 0, 0), RightHand=(10, 0, -12),
            LeftUpperArm=(78, 14, -38),  LeftLowerArm=(86, 0, 0),  LeftHand=(16, 0, 16),
            RightUpperLeg=(18, 0, 5), RightLowerLeg=(-28, 0, 0),
            LeftUpperLeg=(18, 0, -5), LeftLowerLeg=(-28, 0, 0),
        )),
        (1.35, pose_dict(
            LowerTorso=((0, 0, 0), (0.0, 0.10, 0)), UpperTorso=(3, 0, 0), Head=(8, 0, 0),
            RightUpperArm=(54, -12, 32), RightLowerArm=(70, 0, 0), RightHand=(12, 0, -10),
            LeftUpperArm=(54, 12, -32),  LeftLowerArm=(70, 0, 0),  LeftHand=(12, 0, 10),
            RightUpperLeg=(4, 0, 3), RightLowerLeg=(-6, 0, 0),
            LeftUpperLeg=(4, 0, -3), LeftLowerLeg=(-6, 0, 0),
        )),
        (1.80, pose_dict(
            LowerTorso=((0, 10, 7), (0.12, -0.10, 0)), UpperTorso=(-4, 12, 6), Head=(4, -10, 14),
            RightUpperArm=(78, -14, 38), RightLowerArm=(86, 0, 0), RightHand=(16, 0, -16),
            LeftUpperArm=(24, 16, -28),  LeftLowerArm=(68, 0, 0),  LeftHand=(10, 0, 12),
            RightUpperLeg=(18, 0, 5), RightLowerLeg=(-28, 0, 0),
            LeftUpperLeg=(18, 0, -5), LeftLowerLeg=(-28, 0, 0),
        )),
    ]
    clips["Keeper_TauntDance"] = {"loop": True, "priority": "Action2", "dur": 1.8, "keys": spring_polish_track(k_dance, 1.8, True, R15_JOINTS, R15_SPRING, 1.05)}

    # 7. Keeper_Bust (oneshot -> holds defeated counter slump, 2.4s)
    k_bust = [
        (0.00, pose_dict(
            LowerTorso=((0, 0, 0), (0, 0, 0)), UpperTorso=(0, 0, 0), Head=(0, 0, 0),
            RightUpperArm=(20, -10, 12), RightLowerArm=(38, 0, 0),
            LeftUpperArm=(16, 10, -12),  LeftLowerArm=(36, 0, 0),
        )),
        (0.45, pose_dict(
            # Clutches head in shock!
            LowerTorso=((6, 8, 8), (0.12, 0.04, 0.06)), UpperTorso=(10, 8, 10), Head=(18, -12, 16),
            RightUpperArm=(106, -12, 34), RightLowerArm=(118, 0, 0), RightHand=(12, 0, -12),
            LeftUpperArm=(104, 12, -34),  LeftLowerArm=(118, 0, 0),  LeftHand=(12, 0, 12),
        )),
        (1.05, pose_dict(
            # Dizzy stagger to the other side
            LowerTorso=((4, -10, -12), (-0.16, -0.06, 0.04)), UpperTorso=(6, -12, -14), Head=(14, 16, -22),
            RightUpperArm=(94, -18, 38), RightLowerArm=(112, 0, 0), RightHand=(10, 0, -10),
            LeftUpperArm=(94, 18, -38),  LeftLowerArm=(112, 0, 0),  LeftHand=(10, 0, 10),
        )),
        (1.75, pose_dict(
            # Slump forward onto the shrine counter!
            LowerTorso=((-26, 0, 4), (0, -0.34, -0.22)), UpperTorso=((-34, 4, 6)), Head=(-24, -18, 28),
            RightUpperArm=(72, -24, 34), RightLowerArm=(34, 0, 0), RightHand=(-12, 0, 0),
            LeftUpperArm=(70, 24, -34),  LeftLowerArm=(34, 0, 0),  LeftHand=(-12, 0, 0),
        )),
        (2.40, pose_dict(
            # Rests dramatically defeated on counter
            LowerTorso=((-28, 0, 5), (0, -0.36, -0.24)), UpperTorso=((-36, 5, 7)), Head=(-28, -22, 32),
            RightUpperArm=(74, -26, 36), RightLowerArm=(32, 0, 0), RightHand=(-14, 0, 0),
            LeftUpperArm=(72, 26, -36),  LeftLowerArm=(32, 0, 0),  LeftHand=(-14, 0, 0),
        )),
    ]
    clips["Keeper_Bust"] = {"loop": False, "priority": "Action3", "dur": 2.4, "keys": spring_polish_track(k_bust, 2.4, False, R15_JOINTS, R15_SPRING, 0.92)}

    # 8. Player_Drink (R15 oneshot, 1.6s) — clean shot raise & gulp
    p_drink = [
        (0.00, pose_dict(
            LowerTorso=((0, 0, 0), (0, 0, 0)), UpperTorso=(0, 0, 0), Head=(0, 0, 0),
            RightUpperArm=(12, 0, 8), RightLowerArm=(24, 0, 0),
            LeftUpperArm=(10, 0, -8), LeftLowerArm=(22, 0, 0),
        )),
        (0.45, pose_dict(
            LowerTorso=((0, 4, 0), (0, 0.02, 0)), UpperTorso=(2, 4, 0), Head=(4, 0, 3),
            RightUpperArm=(84, 16, 10), RightLowerArm=(86, 0, 0), RightHand=(18, -12, -8),
            LeftUpperArm=(14, 8, -10),  LeftLowerArm=(34, 0, 0),
        )),
        (0.95, pose_dict(
            LowerTorso=((4, 0, 0), (0, 0.04, 0.04)), UpperTorso=(10, 0, 0), Head=(28, 0, 4),
            RightUpperArm=(98, 20, 12), RightLowerArm=(106, 0, 0), RightHand=(34, -16, -12),
            LeftUpperArm=(18, 8, -14),  LeftLowerArm=(42, 0, 0),
        )),
        (1.60, pose_dict(
            LowerTorso=((0, 0, 0), (0, 0, 0)), UpperTorso=(0, 0, 0), Head=(0, 0, 0),
            RightUpperArm=(12, 0, 8), RightLowerArm=(24, 0, 0),
            LeftUpperArm=(10, 0, -8), LeftLowerArm=(22, 0, 0),
        )),
    ]
    clips["Player_Drink"] = {"loop": False, "priority": "Action2", "dur": 1.6, "keys": spring_polish_track(p_drink, 1.6, False, R15_JOINTS, R15_SPRING, 1.05)}

    return clips


# ==============================================================================
# Author matching calibrated R6 Animations using Tools/anim/anim_tools.py!
# ==============================================================================
def build_r6_clips():
    S = AT.calibrate()
    R6_SPRING = {
        "RootJoint":      (5.2, 0.80),
        "Neck":           (4.2, 0.62),
        "Right Shoulder": (5.0, 0.62),
        "Left Shoulder":  (5.0, 0.62),
        "Right Hip":      (6.2, 0.84),
        "Left Hip":       (6.2, 0.84),
    }

    def r6_pose(lean=0, roll=0, twist=0, bob=0, sway=0, surge=0,
                nod=0, nyaw=0, nroll=0,
                rfwd=0, rout=0, rtwist=0,
                lfwd=0, lout=0, ltwist=0,
                rhfwd=0, lhfwd=0):
        pos = [0.0, 0.0, 0.0]
        ax_b, sg_b = S["bob"];   pos[ax_b] += sg_b * bob
        ax_s, sg_s = S["sway"];  pos[ax_s] += sg_s * sway
        ax_z, sg_z = S["surge"]; pos[ax_z] += sg_z * surge
        return {
            "RootJoint":      AT.xf((S["lean"] * lean, S["roll"] * roll, S["twist"] * twist), pos),
            "Neck":           AT.xf((S["nod"] * nod, S["nroll"] * nroll, S["nyaw"] * nyaw)),
            "Right Shoulder": AT.xf((S["armoutR"] * rout, rtwist, S["armfwdR"] * rfwd)),
            "Left Shoulder":  AT.xf((S["armoutL"] * lout, ltwist, S["armfwdL"] * lfwd)),
            "Right Hip":      AT.xf((0, 0, S["hipfwdR"] * rhfwd)),
            "Left Hip":       AT.xf((0, 0, S["hipfwdL"] * lhfwd)),
        }

    def make_r6(name, loop, priority, dur, kposes, scale=1.0):
        raw_keys = spring_polish_track(kposes, dur, loop, AT.ORDER, R6_SPRING, scale)
        # Map joint names -> Roblox R6 Pose names ("Torso", "Head", "Right Arm", ...)
        keys = []
        for k in raw_keys:
            keys.append({"t": k["t"], "p": {AT.POSE_OF[j]: c for j, c in k["p"].items()}})
        return {"loop": loop, "priority": priority, "dur": dur, "keys": keys}

    clips = {}
    clips["Keeper_Idle"] = make_r6("Keeper_Idle", True, "Idle", 3.0, [
        (0.0,  r6_pose(lean=3, roll=1, twist=2, nod=-2, nyaw=-3, nroll=3, rfwd=22, rout=8, lfwd=18, lout=8)),
        (1.5,  r6_pose(lean=2, roll=-2, twist=-2, bob=0.04, nod=-3, nyaw=4, nroll=-4, rfwd=18, rout=6, lfwd=26, lout=10)),
        (3.0,  r6_pose(lean=3, roll=1, twist=2, nod=-2, nyaw=-3, nroll=3, rfwd=22, rout=8, lfwd=18, lout=8)),
    ], 0.85)
    clips["Keeper_Talk"] = make_r6("Keeper_Talk", False, "Action", 1.8, [
        (0.0,  r6_pose(rfwd=20, rout=8, lfwd=18, lout=8)),
        (0.45, r6_pose(lean=8, twist=6, nod=-4, nyaw=-6, nroll=10, rfwd=62, rout=18, lfwd=40, lout=14)),
        (1.0,  r6_pose(lean=9, twist=-6, nod=-3, nyaw=8, nroll=-9, rfwd=42, rout=14, lfwd=66, lout=20)),
        (1.8,  r6_pose(rfwd=20, rout=8, lfwd=18, lout=8)),
    ])
    clips["Keeper_Pour"] = make_r6("Keeper_Pour", False, "Action", 2.2, [
        (0.0,  r6_pose(rfwd=20, rout=8, lfwd=18, lout=8)),
        (0.45, r6_pose(lean=14, twist=-18, nod=12, nyaw=-12, rfwd=88, rout=-14, lfwd=34, lout=10)),
        (1.0,  r6_pose(lean=15, twist=0, nod=14, rfwd=92, rout=4, lfwd=36, lout=10)),
        (1.5,  r6_pose(lean=14, twist=18, nod=12, nyaw=12, rfwd=86, rout=22, lfwd=32, lout=10)),
        (2.2,  r6_pose(rfwd=20, rout=8, lfwd=18, lout=8)),
    ])
    clips["Keeper_Drink"] = make_r6("Keeper_Drink", False, "Action2", 2.0, [
        (0.0,  r6_pose(rfwd=20, rout=8, lfwd=18, lout=8)),
        (0.35, r6_pose(lean=12, rfwd=78, rout=-6, lfwd=22, lout=10)),
        (0.75, r6_pose(lean=-4, nod=-8, nroll=8, rfwd=118, rout=-14, lfwd=32, lout=14)),
        (1.20, r6_pose(lean=-14, nod=-30, nroll=6, rfwd=136, rout=-16, lfwd=42, lout=18)),
        (1.60, r6_pose(lean=8, roll=-6, nod=10, nyaw=14, nroll=-14, rfwd=52, rout=18, lfwd=48, lout=20)),
        (2.0,  r6_pose(rfwd=20, rout=8, lfwd=18, lout=8)),
    ])
    clips["Keeper_TipsyIdle"] = make_r6("Keeper_TipsyIdle", True, "Movement", 2.6, [
        (0.0,  r6_pose(roll=10, twist=8, sway=0.12, nod=-8, nyaw=-10, nroll=16, rfwd=36, rout=20, lfwd=108, lout=-14)),
        (1.3,  r6_pose(roll=-10, twist=-8, sway=-0.12, nod=-6, nyaw=12, nroll=-18, rfwd=48, rout=18, lfwd=96, lout=-10)),
        (2.6,  r6_pose(roll=10, twist=8, sway=0.12, nod=-8, nyaw=-10, nroll=16, rfwd=36, rout=20, lfwd=108, lout=-14)),
    ], 0.78)
    clips["Keeper_TauntDance"] = make_r6("Keeper_TauntDance", True, "Action2", 1.8, [
        (0.00, r6_pose(roll=8, twist=12, bob=-0.12, sway=0.12, nroll=14, rfwd=112, rout=28, lfwd=36, lout=22, rhfwd=14, lhfwd=-10)),
        (0.45, r6_pose(bob=0.10, rfwd=72, rout=24, lfwd=72, lout=24)),
        (0.90, r6_pose(roll=-8, twist=-12, bob=-0.12, sway=-0.12, nroll=-14, rfwd=36, rout=22, lfwd=112, lout=28, rhfwd=-10, lhfwd=14)),
        (1.35, r6_pose(bob=0.10, rfwd=72, rout=24, lfwd=72, lout=24)),
        (1.80, r6_pose(roll=8, twist=12, bob=-0.12, sway=0.12, nroll=14, rfwd=112, rout=28, lfwd=36, lout=22, rhfwd=14, lhfwd=-10)),
    ], 1.05)
    clips["Keeper_Bust"] = make_r6("Keeper_Bust", False, "Action3", 2.4, [
        (0.0,  r6_pose(rfwd=20, rout=8, lfwd=18, lout=8)),
        (0.45, r6_pose(lean=-10, roll=10, nod=-16, nroll=16, rfwd=142, rout=-16, lfwd=142, lout=-16)),
        (1.05, r6_pose(lean=-6, roll=-14, nod=-12, nroll=-22, rfwd=132, rout=-12, lfwd=132, lout=-12)),
        (1.80, r6_pose(lean=56, roll=6, bob=-0.38, nod=24, nroll=28, rfwd=88, rout=28, lfwd=88, lout=28)),
        (2.40, r6_pose(lean=60, roll=7, bob=-0.42, nod=28, nroll=32, rfwd=90, rout=30, lfwd=90, lout=30)),
    ], 0.90)
    clips["Player_Drink"] = make_r6("Player_Drink", False, "Action2", 1.6, [
        (0.0,  r6_pose(rfwd=14, rout=6, lfwd=12, lout=6)),
        (0.45, r6_pose(lean=-3, nod=-6, rfwd=112, rout=-12, lfwd=22, lout=8)),
        (0.95, r6_pose(lean=-12, nod=-26, rfwd=134, rout=-14, lfwd=28, lout=12)),
        (1.60, r6_pose(rfwd=14, rout=6, lfwd=12, lout=6)),
    ])
    return clips


# ==============================================================================
# Export .rbxmx (works for BOTH R15 tree and R6 tree!)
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
        f'<bool name="Loop">{"true" if clip["loop"] else "false"}</bool>'
        f'<string name="Name">{escape(name)}</string>'
        f'<token name="Priority">{PRIO.get(clip["priority"], 2)}</token></Properties>',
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
# Visual QA Render in Blender: Line up 7 hero posed R15 mannequins side-by-side!
# ==============================================================================
def render_pose_lineup(r15_clips):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    # Build simple R15 FK previewer using Roblox->Blender axis mapping (-x, z, y)
    M4 = AT.M4
    def mat(name, col, em=0.0):
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        b.inputs["Base Color"].default_value = (*col, 1.0)
        b.inputs["Roughness"].default_value = 0.45
        if em > 0:
            b.inputs["Emission Color"].default_value = (*col, 1.0)
            b.inputs["Emission Strength"].default_value = em
        return m

    m_skin = mat("Skin", (0.95, 0.80, 0.72))
    m_dress = mat("Dress", (0.52, 0.14, 0.22))
    m_sleeve = mat("Sleeve", (0.86, 0.82, 0.78))
    m_hair = mat("Hair", (0.58, 0.34, 0.24))
    m_floor = mat("Floor", (0.08, 0.06, 0.10))

    # Simplified R15 rest offsets (Roblox studs) & box sizes
    R15_OFF = {
        "LowerTorso":    ("HumanoidRootPart", (0, -0.25, 0), (0, 0, 0), (1.4, 0.55, 0.8), m_dress),
        "UpperTorso":    ("LowerTorso",       (0, 0.25, 0),  (0, -0.65, 0), (1.6, 1.3, 0.85), m_dress),
        "Head":          ("UpperTorso",       (0, 0.65, 0),  (0, -0.55, 0), (1.15, 1.15, 1.15), m_skin),
        "LeftUpperArm":  ("UpperTorso",       (-1.1, 0.45, 0), (0, 0.45, 0), (0.55, 1.0, 0.55), m_sleeve),
        "LeftLowerArm":  ("LeftUpperArm",     (0, -0.45, 0), (0, 0.42, 0), (0.48, 0.9, 0.48), m_skin),
        "LeftHand":      ("LeftLowerArm",     (0, -0.42, 0), (0, 0.15, 0), (0.42, 0.35, 0.42), m_skin),
        "RightUpperArm": ("UpperTorso",       (1.1, 0.45, 0), (0, 0.45, 0), (0.55, 1.0, 0.55), m_sleeve),
        "RightLowerArm": ("RightUpperArm",    (0, -0.45, 0), (0, 0.42, 0), (0.48, 0.9, 0.48), m_skin),
        "RightHand":     ("RightLowerArm",    (0, -0.42, 0), (0, 0.15, 0), (0.42, 0.35, 0.42), m_skin),
        "LeftUpperLeg":  ("LowerTorso",       (-0.45, -0.25, 0), (0, 0.55, 0), (0.62, 1.15, 0.62), m_hair),
        "LeftLowerLeg":  ("LeftUpperLeg",     (0, -0.55, 0), (0, 0.52, 0), (0.54, 1.05, 0.54), m_hair),
        "LeftFoot":      ("LeftLowerLeg",     (0, -0.52, 0), (0, 0.15, 0), (0.55, 0.30, 0.85), m_dress),
        "RightUpperLeg": ("LowerTorso",       (0.45, -0.25, 0), (0, 0.55, 0), (0.62, 1.15, 0.62), m_hair),
        "RightLowerLeg": ("RightUpperLeg",    (0, -0.55, 0), (0, 0.52, 0), (0.54, 1.05, 0.54), m_hair),
        "RightFoot":     ("RightLowerLeg",    (0, -0.52, 0), (0, 0.15, 0), (0.55, 0.30, 0.85), m_dress),
    }

    showcase = [
        ("Keeper_Idle", 0.25),
        ("Keeper_Talk", 0.25),
        ("Keeper_Pour", 0.45),
        ("Keeper_Drink", 0.58),
        ("Keeper_TipsyIdle", 0.10),
        ("Keeper_TauntDance", 0.05),
        ("Keeper_Bust", 0.85),
    ]
    for idx, (cname, frac) in enumerate(showcase):
        clip = r15_clips[cname]
        ki = min(len(clip["keys"]) - 1, int(round(frac * (len(clip["keys"]) - 1))))
        pmap = clip["keys"][ki]["p"]
        xoff = (idx - 3) * 4.2
        world = {"HumanoidRootPart": Matrix.Translation(Vector((xoff, 3.0, 0)))}
        for j in R15_JOINTS:
            p0, a0, a1, sz, mt = R15_OFF[j]
            T = AT.cf_from(pmap[j]) if j in pmap else Matrix.Identity(4)
            C0 = Matrix.Translation(Vector(a0))
            C1 = Matrix.Translation(Vector(a1))
            world[j] = world[p0] @ C0 @ T @ C1.inverted()
            # Spawn box in Blender coords
            bm_cf = M4 @ world[j] @ M4
            bpy.ops.mesh.primitive_cube_add(size=1.0)
            o = bpy.context.active_object
            o.scale = (sz[0] * 0.92, sz[2] * 0.92, sz[1] * 0.92)
            bpy.ops.object.transform_apply(scale=True)
            o.matrix_world = bm_cf
            o.data.materials.append(mt)

    bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, 0.2))
    bpy.context.active_object.data.materials.append(m_floor)

    scene = bpy.context.scene
    for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE", "CYCLES"):
        try:
            scene.render.engine = eng
            break
        except TypeError:
            pass
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 420
    scene.render.filepath = OUT_PNG
    world_b = bpy.data.worlds.new("W")
    scene.world = world_b
    world_b.use_nodes = True
    bg = next((n for n in world_b.node_tree.nodes if n.type == "BACKGROUND"), None)
    if bg:
        bg.inputs["Color"].default_value = (0.05, 0.03, 0.07, 1.0)
        bg.inputs["Strength"].default_value = 1.0

    cam_d = bpy.data.cameras.new("C")
    cam_d.lens = 36
    cam = bpy.data.objects.new("C", cam_d)
    bpy.context.collection.objects.link(cam)
    cam.location = (0, -24.0, 5.2)
    cam.rotation_euler = (Vector((0, 0, 3.0)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    scene.camera = cam

    for lp, lc, le in [((8, -16, 12), (1.0, 0.90, 0.80), 4000), ((-10, -14, 10), (0.95, 0.45, 0.88), 3200)]:
        ld = bpy.data.lights.new("L", type='POINT')
        ld.color = lc; ld.energy = le
        lo = bpy.data.objects.new("L", ld)
        lo.location = lp
        bpy.context.collection.objects.link(lo)

    bpy.ops.render.render(write_still=True)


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
        print(f"R15 {name:18s}: {len(clip['keys']):2d} keys ({clip['dur']:.1f}s) -> {os.path.basename(fp)}")

    for name, clip in r6.items():
        fp = os.path.join(OUT_RBXMX, f"R6_{name}.rbxmx")
        write_rbxmx(fp, name, clip, R6_TREE)
        print(f"R6  {name:18s}: {len(clip['keys']):2d} keys ({clip['dur']:.1f}s) -> {os.path.basename(fp)}")

    with open(OUT_JSON, "w", encoding="utf-8") as fh:
        json.dump({"R15": r15, "R6": r6}, fh)

    render_pose_lineup(r15)
    print(f"ANIMS_ALL_DONE json={OUT_JSON} preview={OUT_PNG}")


if __name__ == "__main__":
    main()
