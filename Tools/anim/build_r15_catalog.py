"""
build_r15_catalog.py — Headless Blender R6 -> R15 Biomechanical Retargeter for The Last Noobian
Generates true 15-part articulated R15 animations for EVERY Player/* (65) and Weapon/* (38) clip
(= 103 total R15 player animations), preserving exact:
  - Partial joint masks (so aim/shoot/reload/melee/flinch/jump layer cleanly over locomotion!)
  - KeyframeMarkers (Footstep L/R, etc.), Loop flags, Priorities, and durations
  - Weapon & Melee RightHand aim-line orientation (R_upper * R_lower * R_hand == R_arm)
  - Anatomical R15 multi-joint articulation: split LowerTorso/UpperTorso spine, dynamic elbows,
    swing-clearance & crouch-grounded knees (never detaching R15 hips!), and grounded ankles.

Outputs:
  - Assets/Animations/src/r15_catalog.json   (all 103 R15 clips for Studio KeyframeSequence build)
  - Assets/Animations/TLN_R15_Anims.blend    (editable R15 Blender armature + sample actions)
  - scratch/pr_previews/R15_Catalog_QA.png   (4x4 16-clip visual QA contact sheet!)

Run:
  "D:\\SteamLibrary\\steamapps\\common\\Blender\\blender.exe" --background --factory-startup --python Tools\\anim\\build_r15_catalog.py
"""

import bpy
import bmesh
import json
import math
import os
import sys
import time
from mathutils import Euler, Matrix, Quaternion, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import anim_tools as AT

SRC_DIR   = AT.SRC
OUT_JSON  = os.path.join(SRC_DIR, "r15_catalog.json")
OUT_BLEND = os.path.join(AT.ANIM, "TLN_R15_Anims.blend")
OUT_QA    = r"C:\Users\ACER\.gemini\antigravity\brain\dea537d0-9db0-44a6-bd99-0697bf83b5b3\scratch\pr_previews\R15_Catalog_QA.png"
os.makedirs(os.path.dirname(OUT_QA), exist_ok=True)

D2R = math.pi / 180.0
R2D = 180.0 / math.pi

# ==============================================================================
# 1. Exact R15 Hierarchy & Standard Blocky R15 Rig Geometry (for Blender QA & FK Gate)
#    Roblox R15 RigAttachments all have identity rest orientation (+X Right, +Y Up, -Z Fwd)
# ==============================================================================
R15_JOINTS = {
    # child_part: (parent_part, c0_pos, c1_pos, part_size, color)
    "LowerTorso":    ("HumanoidRootPart", ( 0.00, -0.35, 0.0), (0.0,  0.00, 0.0), (1.96, 0.44, 0.98), (0.06, 0.34, 0.56)),
    "UpperTorso":    ("LowerTorso",       ( 0.00,  0.22, 0.0), (0.0, -0.78, 0.0), (2.00, 1.56, 1.00), (0.08, 0.44, 0.72)),
    "Head":          ("UpperTorso",       ( 0.00,  0.78, 0.0), (0.0, -0.50, 0.0), (1.15, 1.10, 1.15), (0.96, 0.80, 0.22)),
    "LeftUpperArm":  ("UpperTorso",       (-1.45,  0.54, 0.0), (0.0,  0.34, 0.0), (0.86, 0.92, 0.86), (0.95, 0.78, 0.22)),
    "LeftLowerArm":  ("LeftUpperArm",     ( 0.00, -0.44, 0.0), (0.0,  0.38, 0.0), (0.80, 0.86, 0.80), (0.88, 0.70, 0.18)),
    "LeftHand":      ("LeftLowerArm",     ( 0.00, -0.42, 0.0), (0.0,  0.14, 0.0), (0.76, 0.30, 0.76), (0.98, 0.84, 0.34)),
    "RightUpperArm": ("UpperTorso",       ( 1.45,  0.54, 0.0), (0.0,  0.34, 0.0), (0.86, 0.92, 0.86), (0.95, 0.78, 0.22)),
    "RightLowerArm": ("RightUpperArm",    ( 0.00, -0.44, 0.0), (0.0,  0.38, 0.0), (0.80, 0.86, 0.80), (0.88, 0.70, 0.18)),
    "RightHand":     ("RightLowerArm",    ( 0.00, -0.42, 0.0), (0.0,  0.14, 0.0), (0.76, 0.30, 0.76), (0.98, 0.84, 0.34)),
    "LeftUpperLeg":  ("LowerTorso",       (-0.50, -0.22, 0.0), (0.0,  0.44, 0.0), (0.92, 0.98, 0.92), (0.52, 0.66, 0.24)),
    "LeftLowerLeg":  ("LeftUpperLeg",     ( 0.00, -0.46, 0.0), (0.0,  0.40, 0.0), (0.86, 0.88, 0.86), (0.44, 0.58, 0.20)),
    "LeftFoot":      ("LeftLowerLeg",     ( 0.00, -0.42, 0.0), (0.0,  0.14, 0.0), (0.86, 0.28, 0.98), (0.30, 0.36, 0.26)),
    "RightUpperLeg": ("LowerTorso",       ( 0.50, -0.22, 0.0), (0.0,  0.44, 0.0), (0.92, 0.98, 0.92), (0.52, 0.66, 0.24)),
    "RightLowerLeg": ("RightUpperLeg",    ( 0.00, -0.46, 0.0), (0.0,  0.40, 0.0), (0.86, 0.88, 0.86), (0.44, 0.58, 0.20)),
    "RightFoot":     ("RightLowerLeg",    ( 0.00, -0.42, 0.0), (0.0,  0.14, 0.0), (0.86, 0.28, 0.98), (0.30, 0.36, 0.26)),
}

R15_ORDER = [
    "LowerTorso", "UpperTorso", "Head",
    "LeftUpperArm", "LeftLowerArm", "LeftHand",
    "RightUpperArm", "RightLowerArm", "RightHand",
    "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
    "RightUpperLeg", "RightLowerLeg", "RightFoot",
]

R15_HRP_REST = Matrix.Translation((0.0, 2.55, 0.0))


def fk_r15(T, hrp=R15_HRP_REST):
    """Exact Roblox R15 forward kinematics in Roblox coords (+X Right, +Y Up, -Z Fwd)."""
    P = {"HumanoidRootPart": hrp.copy()}
    ident = Matrix.Identity(4)
    for part in R15_ORDER:
        p0, c0p, c1p, _, _ = R15_JOINTS[part]
        c0 = Matrix.Translation(c0p)
        c1 = Matrix.Translation(c1p)
        t = T.get(part, ident)
        P[part] = P[p0] @ c0 @ t @ c1.inverted()
    return P


def rot_x(deg):
    return Matrix.Rotation(deg * D2R, 3, 'X')


def mat4(R3, pos=(0.0, 0.0, 0.0)):
    m = R3.to_4x4()
    m.translation = Vector(pos)
    return m


# ==============================================================================
# 2. Exact R6 -> Body-Space Frame Conjugation
# ==============================================================================
R6_RC0 = {j: AT.JOINTS[j][2].to_3x3() for j in AT.ORDER}
R6_RC1 = {j: AT.JOINTS[j][3].to_3x3() for j in AT.ORDER}


def r6_to_body(joint_name, m_r6):
    """Convert an R6 Motor6D Transform into body-local (+X Right, +Y Up, -Z Fwd) (R3, pos)."""
    rc0 = R6_RC0[joint_name]
    rc1 = R6_RC1[joint_name]
    R_body = rc0 @ m_r6.to_3x3() @ rc1.transposed()
    t_body = rc0 @ m_r6.translation
    return R_body, t_body


def clamp(v, lo, hi):
    return max(lo, min(hi, v))


# ==============================================================================
# 3. Biomechanical R15 Limb Solvers
# ==============================================================================
def classify_clip(key):
    folder, name = key.split("/", 1)
    nl = name.lower()
    info = {
        "key": key, "folder": folder, "name": name,
        "is_weapon": folder == "Weapon",
        "is_rifle": ("rifle" in nl) or ("shotgun" in nl),
        "is_pistol": ("pistol" in nl) or ("revolver" in nl),
        "is_handling": any(w in nl for w in ("reload", "equip", "bolt", "pump", "revolver", "load shell")),
        "is_crouch": "crouch" in nl,
        "is_sprint": ("sprint" in nl) or ("charge dash" in nl),
        "is_walk": ("walk" in nl) or ("crouch" in nl and "idle" not in nl),
        "is_idle": "idle" in nl,
        "is_hurt": "hurt" in nl,
        "is_downed": "downed" in nl,
        "is_seated": any(w in nl for w in ("drive", "ride", "gunner")),
        "is_air": any(w in nl for w in ("jump", "fall", "vault")),
        "is_land": "land" in nl,
        "is_kick": ("kick" in nl) or ("stomp" in nl),
        "is_punch": ("punch" in nl) or ("uppercut" in nl),
        "is_fight": "fight stance" in nl,
        "is_melee": ("melee" in nl) or ("knife" in nl) or ("parry" in nl),
        "is_salute": "salute" in nl,
        "is_action_hands": any(w in nl for w in ("heal", "pickup", "harvest", "talk", "grab", "push", "throw", "charge windup")),
    }
    return info


def solve_arm_r15(R_arm, t_arm, side, info):
    """
    Decompose a body-space arm rotation R_arm into (UpperArm, LowerArm, Hand).
    For weapon / melee clips, preserves R_upper @ R_lower @ R_hand == R_arm EXACTLY
    so gun barrels & melee blades point along the exact intended sight/arc line!
    """
    # Measure forward swing pitch of the arm (+ = forward/up, - = backward)
    d = R_arm @ Vector((0.0, -1.0, 0.0))
    fwd_pitch = math.atan2(-d.z, -d.y) * R2D  # degrees

    preserve_hand = False
    elbow_deg = 16.0
    alpha = 0.52

    if info["is_weapon"]:
        preserve_hand = True
        if info["is_handling"]:
            elbow_deg = clamp(24.0 + max(0.0, fwd_pitch) * 0.22, 20.0, 44.0)
            alpha = 0.54
        elif info["is_sprint"]:
            elbow_deg = 30.0 if side == "R" else 38.0
            alpha = 0.52
        elif info["is_rifle"]:
            elbow_deg = 24.0 if side == "R" else 34.0
            alpha = 0.52
        else:
            # Pistol / Revolver
            elbow_deg = 20.0 if side == "R" else 28.0
            alpha = 0.50
    elif info["is_melee"]:
        preserve_hand = (side == "R")
        elbow_deg = clamp(26.0 + max(0.0, 50.0 - abs(fwd_pitch - 60.0)) * 0.28, 22.0, 46.0)
        alpha = 0.52
    elif info["is_fight"]:
        elbow_deg = 76.0
        alpha = 0.44
    elif info["is_punch"]:
        nl = info["name"].lower()
        if "hook" in nl or "uppercut" in nl:
            elbow_deg = clamp(82.0 - max(0.0, fwd_pitch - 75.0) * 0.35, 58.0, 86.0)
        else:
            # Jab / Cross: tight guard when chambered, snappy extension when thrown!
            ext = clamp((fwd_pitch - 50.0) / 45.0, 0.0, 1.0)
            elbow_deg = 74.0 * (1.0 - ext) + 14.0 * ext
        alpha = 0.46
    elif info["is_salute"] and side == "R":
        elbow_deg = clamp(20.0 + max(0.0, fwd_pitch) * 0.65, 20.0, 86.0)
        alpha = 0.42
    elif info["is_seated"]:
        elbow_deg = 32.0
        alpha = 0.52
    elif info["is_sprint"]:
        # Athletic sprinting arms!
        elbow_deg = clamp(54.0 + 22.0 * math.sin(clamp(fwd_pitch, -40.0, 70.0) * D2R), 42.0, 78.0)
        alpha = 0.48
    elif info["is_walk"]:
        # Natural walking arm bend: curves on forward swing, relaxes on backswing
        elbow_deg = clamp(18.0 + 16.0 * math.sin(clamp(fwd_pitch, -45.0, 60.0) * D2R), 10.0, 36.0)
        alpha = 0.52
    elif info["is_action_hands"]:
        elbow_deg = clamp(26.0 + max(0.0, fwd_pitch) * 0.28, 22.0, 56.0)
        alpha = 0.50
    elif info["is_downed"]:
        elbow_deg = 26.0
        alpha = 0.50
    elif info["is_idle"]:
        elbow_deg = 24.0 if (info["is_hurt"] and side == "L") else 14.0
        alpha = 0.50
    else:
        elbow_deg = clamp(18.0 + max(0.0, fwd_pitch) * 0.25, 14.0, 48.0)
        alpha = 0.50

    R_upper = R_arm @ rot_x(-alpha * elbow_deg)
    R_lower = rot_x(elbow_deg)
    if preserve_hand:
        # Exact identity cancellation: R_upper @ R_lower @ R_hand == R_arm!
        R_hand = rot_x(-(1.0 - alpha) * elbow_deg)
    else:
        R_hand = rot_x(-0.22 * elbow_deg)

    # Keep only tiny bounded shoulder translation (avoid detaching R15 arm sockets)
    t_clamped = Vector((clamp(t_arm.x, -0.12, 0.12), clamp(t_arm.y, -0.12, 0.12), clamp(t_arm.z, -0.12, 0.12)))
    return mat4(R_upper, t_clamped), mat4(R_lower), mat4(R_hand)


def solve_leg_r15(R_leg, t_leg, side, ty_torso, info):
    """
    Decompose a body-space leg rotation R_leg + hip lift t_leg.y into
    anatomical (UpperLeg, LowerLeg, Foot) with real knee flexion (<= 0 deg) and flat ground contact!
    Never detaches the R15 hip socket (replaces R6 hip-lift translation with knee bend).
    """
    d = R_leg @ Vector((0.0, -1.0, 0.0))
    phi = math.atan2(-d.z, -d.y) * R2D  # + = leg forward, - = leg back
    h_lift = max(0.0, t_leg.y)          # swing lift from R6 gait generator (0 in stance, 0.15..0.45 in swing)

    knee_deg = 8.0      # positive magnitude; applied as -knee_deg on LowerLeg!
    upper_comp = 0.52   # fraction of knee_deg added forward to UpperLeg
    ankle_extra = 0.0   # extra ankle pitch (+ = toes up, - = toes down)
    ground_foot = True

    if info["is_downed"]:
        knee_deg = 30.0 if side == "L" else 18.0
        upper_comp = 0.50
        ground_foot = False
        ankle_extra = -14.0
    elif info["is_seated"]:
        # Drive / Ride / Gunner: bent knees seated cleanly
        knee_deg = 74.0 if phi > 35.0 else 46.0
        upper_comp = 0.12
        ground_foot = False
        ankle_extra = -10.0
    elif info["is_crouch"]:
        # Crouch: deep athletic tactical crouch (~92..106 deg knee bend) with flat grounded soles!
        crouch_depth = clamp(-ty_torso, 0.45, 1.25)
        base_knee = clamp(88.0 + (crouch_depth - 0.85) * 30.0, 78.0, 102.0)
        swing_add = clamp(h_lift * 55.0, 0.0, 16.0)
        knee_deg = clamp(base_knee + swing_add, 78.0, 114.0)
        upper_comp = 0.56
        if h_lift > 0.03:
            ground_foot = False
            ankle_extra = 16.0
    elif info["is_air"]:
        # Jump / Fall / Vault: tucked athletic knees
        knee_deg = clamp(32.0 + max(0.0, phi) * 0.55 + h_lift * 70.0, 24.0, 82.0)
        upper_comp = 0.48
        ground_foot = False
        ankle_extra = -18.0
    elif info["is_land"]:
        drop = clamp(-ty_torso, 0.0, 1.1)
        knee_deg = clamp(18.0 + drop * 65.0, 18.0, 74.0)
        upper_comp = 0.54
    elif info["is_kick"]:
        if phi > 32.0:
            # Extending kicking leg: straightens near full extension, bent on chamber
            ext = clamp((phi - 45.0) / 45.0, 0.0, 1.0)
            knee_deg = 52.0 * (1.0 - ext) + 10.0 * ext
            upper_comp = 0.45
            ground_foot = False
            ankle_extra = -16.0
        else:
            # Planted support leg
            knee_deg = 16.0
            upper_comp = 0.52
    elif info["is_sprint"]:
        if h_lift > 0.025:
            # Athletic sprint swing knee tuck
            knee_deg = clamp(24.0 + h_lift * 165.0 + max(0.0, -phi) * 0.45, 22.0, 86.0)
            upper_comp = 0.54
            ground_foot = False
            ankle_extra = -14.0 if phi < 0 else 8.0
        else:
            # Sprint stance / push-off
            knee_deg = clamp(14.0 + max(0.0, -phi) * 0.55, 12.0, 36.0)
            upper_comp = 0.50
            ankle_extra = -14.0 if phi < -10.0 else 4.0
    elif info["is_walk"]:
        if h_lift > 0.02:
            # Natural walk swing knee bend
            knee_deg = clamp(14.0 + h_lift * 135.0, 14.0, 54.0)
            upper_comp = 0.52
            ground_foot = False
            ankle_extra = -8.0 if phi < 0 else 6.0
        else:
            # Stance heel-strike -> flat -> toe-off
            knee_deg = clamp(9.0 + max(0.0, -phi) * 0.42, 8.0, 26.0)
            upper_comp = 0.50
            ankle_extra = 6.0 if phi > 12.0 else (-10.0 if phi < -12.0 else 0.0)
    elif info["is_idle"]:
        knee_deg = 14.0 if info["is_hurt"] else 8.0
        upper_comp = 0.50
    else:
        # Action / combat stance
        drop = clamp(-ty_torso, 0.0, 1.0)
        knee_deg = clamp(10.0 + drop * 55.0 + h_lift * 90.0, 8.0, 72.0)
        upper_comp = 0.52

    R_upper = R_leg @ rot_x(upper_comp * knee_deg)
    R_lower = rot_x(-knee_deg)

    if ground_foot:
        # Keep the foot sole level with the ground during stance!
        shin_pitch = phi + upper_comp * knee_deg - knee_deg
        foot_pitch = clamp(-0.72 * shin_pitch + ankle_extra, -28.0, 34.0)
    else:
        foot_pitch = clamp(ankle_extra, -28.0, 28.0)
    R_foot = rot_x(foot_pitch)

    # Zero hip detachment translation on R15!
    return mat4(R_upper), mat4(R_lower), mat4(R_foot)


# ==============================================================================
# 4. Full Clip Retargeter (R6 KeyframeSequence JSON -> R15 KeyframeSequence JSON)
# ==============================================================================
def retarget_clip(clip, key):
    info = classify_clip(key)

    # Determine active R6 joint mask across the entire clip
    active_r6 = set()
    for kf in clip["keys"]:
        for p, pd in kf["p"].items():
            if pd.get("w", 1.0) > 0 and p in AT.JOINT_OF:
                active_r6.add(p)

    has_torso = "Torso" in active_r6
    has_legs  = ("Left Leg" in active_r6) or ("Right Leg" in active_r6)
    has_head  = "Head" in active_r6
    has_larm  = "Left Arm" in active_r6
    has_rarm  = "Right Arm" in active_r6

    r15_keys = []
    ident = Matrix.Identity(4)

    for kf in clip["keys"]:
        r6_p = kf["p"]
        out_p = {}

        # Read R6 transforms at this keyframe
        def get_r6(part_name):
            pd = r6_p.get(part_name)
            if not pd or pd.get("w", 1.0) <= 0:
                return ident, 1.0, "Linear", "In"
            return AT.cf_from(pd["c"]), pd.get("w", 1.0), pd.get("es", "Linear"), pd.get("ed", "In")

        ty_torso = 0.0
        if has_torso:
            m_rt, w_rt, es_rt, ed_rt = get_r6("Torso")
            R_torso, t_torso = r6_to_body("RootJoint", m_rt)
            ty_torso = t_torso.y

            if has_legs:
                # Full-body or lower-body clip: split spine across LowerTorso + UpperTorso!
                eul = R_torso.to_euler('YXZ')
                px, py, pz = eul.x, eul.y, eul.z
                if abs(px) > 55.0 * D2R:
                    # Prone / Downed: mostly LowerTorso so the waist doesn't kink
                    R_low = Euler((0.85 * px, 0.80 * py, 0.85 * pz), 'YXZ').to_matrix()
                else:
                    R_low = Euler((0.40 * px, 0.35 * py, 0.45 * pz), 'YXZ').to_matrix()
                R_up = R_low.transposed() @ R_torso

                # Slight R15 crouch height polish: keep feet right on the ground plane
                pos_low = t_torso.copy()
                if info["is_crouch"]:
                    pos_low.y = clamp(pos_low.y, -1.05, 0.1)

                out_p["LowerTorso"] = {"c": AT.cf_comps(mat4(R_low, pos_low)), "w": w_rt, "es": es_rt, "ed": ed_rt}
                out_p["UpperTorso"] = {"c": AT.cf_comps(mat4(R_up)),           "w": w_rt, "es": es_rt, "ed": ed_rt}
            else:
                # Upper-body overlay clip (Punch, Melee, Flinch, Healing, Throw):
                # Do NOT touch LowerTorso so legs keep walking/running underneath!
                pos_up = Vector((clamp(t_torso.x, -0.25, 0.25), clamp(t_torso.y, -0.25, 0.25), clamp(t_torso.z, -0.25, 0.25)))
                out_p["UpperTorso"] = {"c": AT.cf_comps(mat4(R_torso, pos_up)), "w": w_rt, "es": es_rt, "ed": ed_rt}

        if has_head:
            m_hd, w_hd, es_hd, ed_hd = get_r6("Head")
            R_hd, t_hd = r6_to_body("Neck", m_hd)
            out_p["Head"] = {"c": AT.cf_comps(mat4(R_hd)), "w": w_hd, "es": es_hd, "ed": ed_hd}

        if has_larm:
            m_la, w_la, es_la, ed_la = get_r6("Left Arm")
            R_la, t_la = r6_to_body("Left Shoulder", m_la)
            u_m, l_m, h_m = solve_arm_r15(R_la, t_la, "L", info)
            out_p["LeftUpperArm"] = {"c": AT.cf_comps(u_m), "w": w_la, "es": es_la, "ed": ed_la}
            out_p["LeftLowerArm"] = {"c": AT.cf_comps(l_m), "w": w_la, "es": es_la, "ed": ed_la}
            out_p["LeftHand"]     = {"c": AT.cf_comps(h_m), "w": w_la, "es": es_la, "ed": ed_la}

        if has_rarm:
            m_ra, w_ra, es_ra, ed_ra = get_r6("Right Arm")
            R_ra, t_ra = r6_to_body("Right Shoulder", m_ra)
            u_m, l_m, h_m = solve_arm_r15(R_ra, t_ra, "R", info)
            out_p["RightUpperArm"] = {"c": AT.cf_comps(u_m), "w": w_ra, "es": es_ra, "ed": ed_ra}
            out_p["RightLowerArm"] = {"c": AT.cf_comps(l_m), "w": w_ra, "es": es_ra, "ed": ed_ra}
            out_p["RightHand"]     = {"c": AT.cf_comps(h_m), "w": w_ra, "es": es_ra, "ed": ed_ra}

        if "Left Leg" in active_r6:
            m_ll, w_ll, es_ll, ed_ll = get_r6("Left Leg")
            R_ll, t_ll = r6_to_body("Left Hip", m_ll)
            u_m, l_m, f_m = solve_leg_r15(R_ll, t_ll, "L", ty_torso, info)
            out_p["LeftUpperLeg"] = {"c": AT.cf_comps(u_m), "w": w_ll, "es": es_ll, "ed": ed_ll}
            out_p["LeftLowerLeg"] = {"c": AT.cf_comps(l_m), "w": w_ll, "es": es_ll, "ed": ed_ll}
            out_p["LeftFoot"]     = {"c": AT.cf_comps(f_m), "w": w_ll, "es": es_ll, "ed": ed_ll}

        if "Right Leg" in active_r6:
            m_rl, w_rl, es_rl, ed_rl = get_r6("Right Leg")
            R_rl, t_rl = r6_to_body("Right Hip", m_rl)
            u_m, l_m, f_m = solve_leg_r15(R_rl, t_rl, "R", ty_torso, info)
            out_p["RightUpperLeg"] = {"c": AT.cf_comps(u_m), "w": w_rl, "es": es_rl, "ed": ed_rl}
            out_p["RightLowerLeg"] = {"c": AT.cf_comps(l_m), "w": w_rl, "es": es_rl, "ed": ed_rl}
            out_p["RightFoot"]     = {"c": AT.cf_comps(f_m), "w": w_rl, "es": es_rl, "ed": ed_rl}

        # Exact R15 floor-contact pass for Crouch clips: lift LowerTorso just enough so lowest boot sits flush on y=0!
        if info["is_crouch"] and "LowerTorso" in out_p and "LeftFoot" in out_p and "RightFoot" in out_p:
            P_chk = fk_r15({p: AT.cf_from(pd["c"]) for p, pd in out_p.items()})
            min_fy = min(
                (P_chk["LeftFoot"] @ Vector((0, -0.14, -0.35))).y,
                (P_chk["LeftFoot"] @ Vector((0, -0.14,  0.35))).y,
                (P_chk["RightFoot"] @ Vector((0, -0.14, -0.35))).y,
                (P_chk["RightFoot"] @ Vector((0, -0.14,  0.35))).y,
            )
            if min_fy < 0.0:
                c_low = list(out_p["LowerTorso"]["c"])
                c_low[1] = round(c_low[1] - min_fy, 5)
                out_p["LowerTorso"]["c"] = c_low

        entry = {"t": round(float(kf["t"]), 5), "p": out_p}
        # Normalize markers to [{"name": ..., "value": ...}]
        raw_m = kf.get("m")
        if raw_m:
            norm_m = []
            for m in raw_m:
                if isinstance(m, dict):
                    norm_m.append({"name": str(m.get("name", "")), "value": str(m.get("value", ""))})
                elif isinstance(m, str) and "=" in m:
                    nm, val = m.split("=", 1)
                    norm_m.append({"name": nm, "value": val})
            if norm_m:
                entry["m"] = norm_m
        r15_keys.append(entry)

    folder, name = key.split("/", 1)
    return {
        "key": key,
        "folder": folder,
        "name": name,
        "priority": clip.get("priority", "Action"),
        "loop": bool(clip.get("loop", True)),
        "keys": r15_keys,
    }


# ==============================================================================
# 5. Blender 15-Part Articulated R15 Rig & Visual QA Contact Sheet Renderer
# ==============================================================================
def build_r15_rig_blender(tag, offset=(0, 0, 0), coll=None):
    coll = coll or bpy.context.scene.collection
    arm_data = bpy.data.armatures.new("R15_" + tag)
    arm = bpy.data.objects.new("R15_" + tag, arm_data)
    coll.objects.link(arm)
    arm.location = AT.M3 @ Vector(offset)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode='EDIT')
    P = fk_r15({})
    for part in R15_ORDER:
        p0, c0p, _, _, _ = R15_JOINTS[part]
        eb = arm_data.edit_bones.new(part)
        eb.head = (0, 0, 0)
        eb.tail = (0, 0.25, 0)
        eb.matrix = AT.M4 @ (P[p0] @ Matrix.Translation(c0p))
        if p0 != "HumanoidRootPart":
            eb.parent = arm_data.edit_bones[p0]
    bpy.ops.object.mode_set(mode='OBJECT')
    for pb in arm.pose.bones:
        pb.rotation_mode = 'XYZ'
    bpy.context.view_layer.update()

    parts = {}
    for part in R15_ORDER:
        _, _, _, sz, col = R15_JOINTS[part]
        me = AT.box_mesh(tag + "_" + part, sz)
        ob = bpy.data.objects.new(tag + "_" + part, me)
        coll.objects.link(ob)
        ob.color = (*col, 1.0)
        ob.parent = arm
        ob.parent_type = 'BONE'
        ob.parent_bone = part
        bpy.context.view_layer.update()
        ob.matrix_world = arm.matrix_world @ (AT.M4 @ P[part])
        parts[part] = ob
    bpy.context.view_layer.update()
    return arm, parts


def apply_r15_pose(arm, pose_dict):
    ident = Matrix.Identity(4)
    for part in R15_ORDER:
        pb = arm.pose.bones[part]
        pb.matrix_basis = pose_dict.get(part, ident)


def check_r15_rig_gate(arm, parts, T):
    apply_r15_pose(arm, T)
    bpy.context.view_layer.update()
    P = fk_r15(T)
    off = arm.matrix_world.inverted()
    worst = 0.0
    for part, ob in parts.items():
        mr = AT.M4 @ (off @ ob.matrix_world)
        d = (mr.translation - P[part].translation).length
        r = mr.to_quaternion().rotation_difference(P[part].to_quaternion()).angle
        worst = max(worst, d, r)
    return worst


def pose_dict_from_kf(kf):
    return {p: AT.cf_from(pd["c"]) for p, pd in kf["p"].items()}


def main():
    t0 = time.time()
    pub_list = json.load(open(os.path.join(SRC_DIR, "clips_published.json"), encoding="utf-8"))
    pub_map = {c["folder"] + "/" + c["name"]: c for c in pub_list}

    target_keys = sorted(k for k in pub_map if k.startswith("Player/") or k.startswith("Weapon/"))
    print(f"[R15] Retargeting {len(target_keys)} Player + Weapon clips...")

    r15_clips = {}
    src_counts = {"new": 0, "polish": 0, "pub": 0}
    weapon_aim_max_err = 0.0

    for key in target_keys:
        folder, name = key.split("/", 1)
        nf = os.path.join(SRC_DIR, "new", f"{folder}AnimSaves__{name}.json")
        pf = os.path.join(SRC_DIR, "polish", f"{folder}__{name}.json")
        if os.path.exists(nf):
            src_clip = json.load(open(nf, encoding="utf-8"))
            src_counts["new"] += 1
        elif os.path.exists(pf):
            src_clip = json.load(open(pf, encoding="utf-8"))
            src_counts["polish"] += 1
        else:
            src_clip = pub_map[key]
            src_counts["pub"] += 1

        out_clip = retarget_clip(src_clip, key)
        r15_clips[key] = out_clip

        # Mathematical gate on Weapon/* RightHand world orientation vs R6 Right Arm!
        if folder == "Weapon" and not classify_clip(key)["is_handling"]:
            mid_kf_r6 = src_clip["keys"][len(src_clip["keys"]) // 2]
            mid_kf_15 = out_clip["keys"][len(out_clip["keys"]) // 2]
            if "Right Arm" in mid_kf_r6["p"] and mid_kf_r6["p"]["Right Arm"].get("w", 1) > 0:
                T6 = {AT.JOINT_OF[p]: AT.cf_from(pd["c"]) for p, pd in mid_kf_r6["p"].items() if pd.get("w", 1) > 0 and p in AT.JOINT_OF}
                T15 = pose_dict_from_kf(mid_kf_15)
                P6 = AT.fk(T6)
                P15 = fk_r15(T15)
                err = P6["Right Arm"].to_quaternion().rotation_difference(P15["RightHand"].to_quaternion()).angle * R2D
                weapon_aim_max_err = max(weapon_aim_max_err, err)

    # Save catalog JSON
    with open(OUT_JSON, "w", encoding="utf-8") as fh:
        json.dump(r15_clips, fh, separators=(",", ":"))
    sz_mb = os.path.getsize(OUT_JSON) / (1024 * 1024)
    print(f"[R15] Wrote {len(r15_clips)} clips -> {OUT_JSON} ({sz_mb:.2f} MB) | sources={src_counts} | max weapon aim err={weapon_aim_max_err:.4f} deg")

    # Build Blender scene, verify FK gate, and render 4x4 Visual QA Contact Sheet!
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_WORKBENCH'
    shd = sc.display.shading
    shd.light = 'STUDIO'
    shd.color_type = 'OBJECT'
    shd.show_shadows = True
    shd.show_cavity = True
    w = bpy.data.worlds.new("W")
    sc.world = w
    w.color = (0.045, 0.048, 0.062)

    # Verify mathematical FK gate on a complex crouch-walk pose
    test_arm, test_parts = build_r15_rig_blender("GateTest", offset=(0, 0, 0))
    gate_clip = r15_clips["Player/Crouch (Walk)"]
    gate_err = check_r15_rig_gate(test_arm, test_parts, pose_dict_from_kf(gate_clip["keys"][len(gate_clip["keys"]) // 4]))
    print(f"[R15] Blender FK rig gate error = {gate_err:.6f}")
    if gate_err > 1e-3:
        raise RuntimeError(f"R15 FK gate failed: {gate_err}")
    bpy.data.objects.remove(test_arm, do_unlink=True)
    for ob in test_parts.values():
        bpy.data.objects.remove(ob, do_unlink=True)

    # 16 Hero Clips arrayed on a 4x4 studio showcase grid (3/4 front view!)
    qa_clips = [
        ("Player/Idle", 0.5),
        ("Player/Walk Forward", 0.25),
        ("Player/Sprint", 0.25),
        ("Player/Crouch (Idle)", 0.5),
        ("Player/Crouch (Walk)", 0.25),
        ("Player/Jump", 0.5),
        ("Player/Downed", 0.5),
        ("Player/Drive", 0.5),
        ("Player/Punch Cross", 0.5),
        ("Player/Kick Roundhouse", 0.5),
        ("Player/Melee Heavy", 0.5),
        ("Player/Fight Stance", 0.5),
        ("Weapon/Rifle Idle", 0.5),
        ("Weapon/Rifle Aim", 0.5),
        ("Weapon/Pistol Aim", 0.5),
        ("Weapon/Shotgun Pump", 0.5),
    ]

    # Floor slab
    fme = AT.box_mesh("Floor", (38, 0.2, 34))
    flr = bpy.data.objects.new("Floor", fme)
    sc.collection.objects.link(flr)
    flr.matrix_world = AT.M4 @ Matrix.Translation((0, -0.1, 0))
    flr.color = (0.11, 0.115, 0.135, 1.0)

    for idx, (ckey, frac) in enumerate(qa_clips):
        row = idx // 4
        col = idx % 4
        ox = (col - 1.5) * 6.2
        oz = (row - 1.5) * 6.2
        arm, parts = build_r15_rig_blender(f"QA_{idx}", offset=(ox, 0, oz))
        c = r15_clips[ckey]
        kidx = min(len(c["keys"]) - 1, max(0, int(round((len(c["keys"]) - 1) * frac))))
        apply_r15_pose(arm, pose_dict_from_kf(c["keys"][kidx]))

        # For Weapon/* clips, attach a visual dark-metal rifle/pistol prop using exact ItemRegistryData gripRotX=-90!
        if ckey.startswith("Weapon/"):
            is_r = ("Rifle" in ckey) or ("Shotgun" in ckey)
            gun_len = 2.6 if is_r else 1.05
            gme = AT.box_mesh(f"Gun_{idx}", (0.18, 0.26, gun_len))
            gob = bpy.data.objects.new(f"Gun_{idx}", gme)
            sc.collection.objects.link(gob)
            gob.color = (0.14, 0.15, 0.19, 1.0)
            gob.parent = parts["RightHand"]
            gob.matrix_parent_inverse = Matrix.Identity(4)
            # In Roblox RightHand local space: grip at (0, -0.14, 0.1) rotated -90 deg X (barrel along -Z -> -Y in arm space -> forward when arm raised!)
            m_grip_r = Matrix.Translation((0.0, -0.14, 0.10)) @ Matrix.Rotation(-90.0 * D2R, 4, 'X') @ Matrix.Translation((0.0, 0.08, -gun_len * 0.35))
            gob.matrix_basis = AT.M4 @ m_grip_r @ AT.M4

    # Log foot contact metrics on core locomotion/crouch clips
    for check_k in ("Player/Idle", "Player/Walk Forward", "Player/Sprint", "Player/Crouch (Idle)", "Player/Crouch (Walk)", "Weapon/Rifle Aim"):
        c = r15_clips[check_k]
        ys = []
        for kf in c["keys"]:
            P = fk_r15(pose_dict_from_kf(kf))
            yL = (P["LeftFoot"] @ Vector((0, -0.14, 0))).y
            yR = (P["RightFoot"] @ Vector((0, -0.14, 0))).y
            ys.append(min(yL, yR))
        print(f"  [FootY] {check_k:22s}: min={min(ys):+.3f} max={max(ys):+.3f}")

    # Save editable .blend
    bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)

    # Render elevated 3/4 showcase camera
    cd = bpy.data.cameras.new("QACam")
    cam = bpy.data.objects.new("QACam", cd)
    sc.collection.objects.link(cam)
    p_cam = AT.M3 @ Vector((14.0, 16.5, -24.5))
    p_tgt = AT.M3 @ Vector((0.0, 1.8, 0.5))
    cam.location = p_cam
    cam.rotation_euler = (p_tgt - p_cam).to_track_quat('-Z', 'Y').to_euler()
    cd.lens = 36
    cd.clip_end = 300
    sc.camera = cam
    sc.render.resolution_x = 1600
    sc.render.resolution_y = 1000
    sc.render.image_settings.file_format = 'PNG'
    sc.render.filepath = OUT_QA
    bpy.ops.render.render(write_still=True)

    print(f"[R15] DONE in {time.time() - t0:.1f}s -> QA PNG: {OUT_QA}")


if __name__ == "__main__":
    main()
