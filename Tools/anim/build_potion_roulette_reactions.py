"""
Author 5 brand-new spring-polished R15 + R6 Keeper Reaction animations in Blender for
The Last Noobian — Shrine Keeper Potion Roulette ("Kegare Cup"):
  1. Keeper_Suspicious (oneshot, 1.8s) — leans forward across counter, hand on chin, squinting side-eye tilt
  2. Keeper_Shock      (oneshot, 1.5s) — dramatic recoil backward, arms flying up & dizzy head snap
  3. Keeper_SmugLaugh  (oneshot, 1.9s) — cocky lean-back shoulder chuckle, pointing smugly across table
  4. Keeper_GavelSlam  (oneshot, 1.4s) — raises right hand high & slams Judge Gavel onto the counter
  5. Keeper_Nervous    (loop,    2.0s) — high-overload trembling fidget, fanning cheek & glancing side-to-side

Exports R15 & R6 .rbxmx KeyframeSequences -> Assets/Shop/PR_Anims/
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import build_potion_roulette_anims as BASE

OUT_RBXMX = BASE.OUT_RBXMX
os.makedirs(OUT_RBXMX, exist_ok=True)

R15_TREE = BASE.R15_TREE
R15_JOINTS = BASE.R15_JOINTS
R15_SPRING = BASE.R15_SPRING
pose_dict = BASE.pose_dict
spring_polish_track = BASE.spring_polish_track
write_rbxmx = BASE.write_rbxmx


def build_r15_reactions():
    clips = {}

    # 1. Keeper_Suspicious (oneshot, 1.8s) — leans forward, chin on right hand, suspicious head tilt
    k_susp = [
        (0.00, pose_dict(
            LowerTorso=((0, 0, 0), (0, 0, 0)), UpperTorso=(-2, 0, 0), Head=(0, 0, 0),
            RightUpperArm=(18, -10, 12), RightLowerArm=(36, 0, 0), RightHand=(0, 0, 0),
            LeftUpperArm=(16, 10, -12), LeftLowerArm=(34, 0, 0), LeftHand=(0, 0, 0),
        )),
        (0.45, pose_dict(
            LowerTorso=((-10, 6, 0), (0, -0.06, -0.22)), UpperTorso=(-16, 8, 4), Head=(12, -14, 15),
            RightUpperArm=(78, -24, -18), RightLowerArm=(118, 0, 0), RightHand=(12, 18, -10),
            LeftUpperArm=(28, 16, -24), LeftLowerArm=(46, 0, 0), LeftHand=(8, 0, 12),
        )),
        (1.15, pose_dict(
            LowerTorso=((-12, -4, 0), (0, -0.07, -0.24)), UpperTorso=(-18, -6, -3), Head=(14, 16, -14),
            RightUpperArm=(82, -22, -16), RightLowerArm=(120, 0, 0), RightHand=(14, 14, -8),
            LeftUpperArm=(34, 20, -20), LeftLowerArm=(54, 0, 0), LeftHand=(10, -8, 10),
        )),
        (1.80, pose_dict(
            LowerTorso=((0, 0, 0), (0, 0, 0)), UpperTorso=(-2, 0, 0), Head=(0, 0, 0),
            RightUpperArm=(18, -10, 12), RightLowerArm=(36, 0, 0), RightHand=(0, 0, 0),
            LeftUpperArm=(16, 10, -12), LeftLowerArm=(34, 0, 0), LeftHand=(0, 0, 0),
        )),
    ]
    clips["Keeper_Suspicious"] = {
        "loop": False, "priority": "Action2", "dur": 1.8,
        "keys": spring_polish_track(k_susp, 1.8, False, R15_JOINTS, R15_SPRING, 1.05),
    }

    # 2. Keeper_Shock (oneshot, 1.5s) — dramatic recoil backward, arms flying up & stagger!
    k_shock = [
        (0.00, pose_dict(
            LowerTorso=((0, 0, 0), (0, 0, 0)), UpperTorso=(-2, 0, 0), Head=(0, 0, 0),
            RightUpperArm=(18, -10, 12), RightLowerArm=(36, 0, 0), RightHand=(0, 0, 0),
            LeftUpperArm=(16, 10, -12), LeftLowerArm=(34, 0, 0), LeftHand=(0, 0, 0),
        )),
        (0.24, pose_dict(
            LowerTorso=((14, -6, -6), (0, 0.08, 0.28)), UpperTorso=(18, -8, -8), Head=(-22, 10, -14),
            RightUpperArm=(118, -18, 42), RightLowerArm=(54, 0, 0), RightHand=(-18, 0, -16),
            LeftUpperArm=(114, 18, -44), LeftLowerArm=(58, 0, 0), LeftHand=(-18, 0, 16),
        )),
        (0.70, pose_dict(
            LowerTorso=((8, 8, 6), (0.08, -0.02, 0.16)), UpperTorso=(10, 10, 8), Head=(-12, -12, 14),
            RightUpperArm=(86, -24, 16), RightLowerArm=(98, 0, 0), RightHand=(10, 0, -10),
            LeftUpperArm=(78, 22, -16), LeftLowerArm=(92, 0, 0), LeftHand=(10, 0, 10),
        )),
        (1.15, pose_dict(
            LowerTorso=((-4, -3, -2), (-0.04, -0.03, 0.04)), UpperTorso=(-6, -4, -3), Head=(8, 6, -6),
            RightUpperArm=(42, -16, 14), RightLowerArm=(64, 0, 0), RightHand=(6, 0, -6),
            LeftUpperArm=(38, 16, -14), LeftLowerArm=(58, 0, 0), LeftHand=(6, 0, 6),
        )),
        (1.50, pose_dict(
            LowerTorso=((0, 0, 0), (0, 0, 0)), UpperTorso=(-2, 0, 0), Head=(0, 0, 0),
            RightUpperArm=(18, -10, 12), RightLowerArm=(36, 0, 0), RightHand=(0, 0, 0),
            LeftUpperArm=(16, 10, -12), LeftLowerArm=(34, 0, 0), LeftHand=(0, 0, 0),
        )),
    ]
    clips["Keeper_Shock"] = {
        "loop": False, "priority": "Action3", "dur": 1.5,
        "keys": spring_polish_track(k_shock, 1.5, False, R15_JOINTS, R15_SPRING, 1.25),
    }

    # 3. Keeper_SmugLaugh (oneshot, 1.9s) — cocky lean-back shoulder chuckle & playful point!
    k_smug = [
        (0.00, pose_dict(
            LowerTorso=((0, 0, 0), (0, 0, 0)), UpperTorso=(-2, 0, 0), Head=(0, 0, 0),
            RightUpperArm=(18, -10, 12), RightLowerArm=(36, 0, 0), RightHand=(0, 0, 0),
            LeftUpperArm=(16, 10, -12), LeftLowerArm=(34, 0, 0), LeftHand=(0, 0, 0),
        )),
        (0.35, pose_dict(
            LowerTorso=((10, 10, 4), (0, 0.06, 0.12)), UpperTorso=(12, 12, 6), Head=(-16, -10, 12),
            RightUpperArm=(74, -6, 12), RightLowerArm=(22, 0, 0), RightHand=(12, 0, -8),
            LeftUpperArm=(42, 26, -16), LeftLowerArm=(102, 0, 0), LeftHand=(16, -12, 10),
        )),
        (0.68, pose_dict(
            LowerTorso=((6, 8, -4), (0, -0.02, 0.08)), UpperTorso=(8, 10, -4), Head=(-8, -6, -8),
            RightUpperArm=(64, -8, 14), RightLowerArm=(26, 0, 0), RightHand=(8, 0, -6),
            LeftUpperArm=(48, 28, -18), LeftLowerArm=(110, 0, 0), LeftHand=(18, -14, 12),
        )),
        (1.02, pose_dict(
            LowerTorso=((12, 10, 5), (0, 0.07, 0.14)), UpperTorso=(14, 12, 7), Head=(-18, -12, 14),
            RightUpperArm=(80, -4, 10), RightLowerArm=(18, 0, 0), RightHand=(14, 0, -8),
            LeftUpperArm=(42, 26, -16), LeftLowerArm=(104, 0, 0), LeftHand=(16, -12, 10),
        )),
        (1.42, pose_dict(
            LowerTorso=((4, 4, 2), (0, 0.02, 0.04)), UpperTorso=(4, 6, 3), Head=(-4, -4, 6),
            RightUpperArm=(46, -10, 12), RightLowerArm=(32, 0, 0), RightHand=(6, 0, -4),
            LeftUpperArm=(30, 18, -14), LeftLowerArm=(66, 0, 0), LeftHand=(10, -6, 6),
        )),
        (1.90, pose_dict(
            LowerTorso=((0, 0, 0), (0, 0, 0)), UpperTorso=(-2, 0, 0), Head=(0, 0, 0),
            RightUpperArm=(18, -10, 12), RightLowerArm=(36, 0, 0), RightHand=(0, 0, 0),
            LeftUpperArm=(16, 10, -12), LeftLowerArm=(34, 0, 0), LeftHand=(0, 0, 0),
        )),
    ]
    clips["Keeper_SmugLaugh"] = {
        "loop": False, "priority": "Action2", "dur": 1.9,
        "keys": spring_polish_track(k_smug, 1.9, False, R15_JOINTS, R15_SPRING, 1.15),
    }

    # 4. Keeper_GavelSlam (oneshot, 1.4s) — dramatic gavel raise & forceful slam!
    k_gavel = [
        (0.00, pose_dict(
            LowerTorso=((0, 0, 0), (0, 0, 0)), UpperTorso=(-2, 0, 0), Head=(0, 0, 0),
            RightUpperArm=(18, -10, 12), RightLowerArm=(36, 0, 0), RightHand=(0, 0, 0),
            LeftUpperArm=(16, 10, -12), LeftLowerArm=(34, 0, 0), LeftHand=(0, 0, 0),
        )),
        (0.42, pose_dict(
            LowerTorso=((8, -14, -4), (0, 0.06, 0.08)), UpperTorso=(12, -16, -6), Head=(-12, 14, -8),
            RightUpperArm=(148, -10, 22), RightLowerArm=(46, 0, 0), RightHand=(-24, 0, 0),
            LeftUpperArm=(28, 18, -22), LeftLowerArm=(48, 0, 0), LeftHand=(8, 0, 8),
        )),
        (0.64, pose_dict(
            LowerTorso=((-14, 12, 5), (0, -0.09, -0.18)), UpperTorso=(-20, 14, 6), Head=(16, -10, 8),
            RightUpperArm=(42, -18, 6), RightLowerArm=(24, 0, 0), RightHand=(34, 0, -6),
            LeftUpperArm=(22, 14, -26), LeftLowerArm=(40, 0, 0), LeftHand=(6, 0, 10),
        )),
        (0.95, pose_dict(
            LowerTorso=((-10, 8, 3), (0, -0.06, -0.12)), UpperTorso=(-14, 10, 4), Head=(10, -6, 5),
            RightUpperArm=(46, -16, 8), RightLowerArm=(28, 0, 0), RightHand=(24, 0, -4),
            LeftUpperArm=(20, 12, -20), LeftLowerArm=(38, 0, 0), LeftHand=(4, 0, 8),
        )),
        (1.40, pose_dict(
            LowerTorso=((0, 0, 0), (0, 0, 0)), UpperTorso=(-2, 0, 0), Head=(0, 0, 0),
            RightUpperArm=(18, -10, 12), RightLowerArm=(36, 0, 0), RightHand=(0, 0, 0),
            LeftUpperArm=(16, 10, -12), LeftLowerArm=(34, 0, 0), LeftHand=(0, 0, 0),
        )),
    ]
    clips["Keeper_GavelSlam"] = {
        "loop": False, "priority": "Action3", "dur": 1.4,
        "keys": spring_polish_track(k_gavel, 1.4, False, R15_JOINTS, R15_SPRING, 1.20),
    }

    # 5. Keeper_Nervous (loop, 2.0s) — high-overload fidgeting, fanning face, quick side glances
    k_nerv = [
        (0.00, pose_dict(
            LowerTorso=((-3, 4, 3), (0.04, 0.0, -0.03)), UpperTorso=(-4, 5, 4), Head=(4, -14, 8),
            RightUpperArm=(74, -20, 10), RightLowerArm=(112, 0, 0), RightHand=(24, 10, -18),
            LeftUpperArm=(24, 18, -16), LeftLowerArm=(54, 0, 0), LeftHand=(10, 0, 8),
        )),
        (0.50, pose_dict(
            LowerTorso=((-2, -4, -3), (-0.04, 0.03, -0.02)), UpperTorso=(-3, -5, -4), Head=(2, 16, -9),
            RightUpperArm=(76, -18, 16), RightLowerArm=(104, 0, 0), RightHand=(-18, -12, 14),
            LeftUpperArm=(28, 20, -18), LeftLowerArm=(60, 0, 0), LeftHand=(12, -8, 10),
        )),
        (1.00, pose_dict(
            LowerTorso=((-4, 5, 4), (0.05, -0.01, -0.04)), UpperTorso=(-5, 6, 5), Head=(6, -12, 10),
            RightUpperArm=(72, -22, 8), RightLowerArm=(114, 0, 0), RightHand=(26, 12, -20),
            LeftUpperArm=(26, 18, -16), LeftLowerArm=(56, 0, 0), LeftHand=(8, 0, 8),
        )),
        (1.50, pose_dict(
            LowerTorso=((-2, -5, -4), (-0.05, 0.03, -0.02)), UpperTorso=(-3, -6, -5), Head=(3, 14, -10),
            RightUpperArm=(78, -16, 18), RightLowerArm=(102, 0, 0), RightHand=(-20, -14, 16),
            LeftUpperArm=(28, 22, -18), LeftLowerArm=(62, 0, 0), LeftHand=(14, -8, 12),
        )),
        (2.00, pose_dict(
            LowerTorso=((-3, 4, 3), (0.04, 0.0, -0.03)), UpperTorso=(-4, 5, 4), Head=(4, -14, 8),
            RightUpperArm=(74, -20, 10), RightLowerArm=(112, 0, 0), RightHand=(24, 10, -18),
            LeftUpperArm=(24, 18, -16), LeftLowerArm=(54, 0, 0), LeftHand=(10, 0, 8),
        )),
    ]
    clips["Keeper_Nervous"] = {
        "loop": True, "priority": "Movement", "dur": 2.0,
        "keys": spring_polish_track(k_nerv, 2.0, True, R15_JOINTS, R15_SPRING, 1.15),
    }
    return clips


def build_r6_reactions():
    # Reuse BASE's R6 helpers directly!
    R6_JOINTS = ["Torso", "Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg"]
    R6_SPRING = {
        "Torso": (5.0, 0.78), "Head": (4.2, 0.64),
        "Right Arm": (5.0, 0.62), "Left Arm": (5.0, 0.62),
        "Right Leg": (6.0, 0.85), "Left Leg": (6.0, 0.85),
    }

    # Pull r6_pose cleanly by inspecting BASE source or defining compact matching R6 helper
    from mathutils import Euler, Vector
    D2R = BASE.D2R
    def r6_pose(lean=0, twist=0, roll=0, bob=0, sway=0, nod=0, nyaw=0, nroll=0,
                rfwd=16, rout=8, lfwd=14, lout=8):
        def m_r(rx, ry, rz, pos=(0, 0, 0)):
            m = Euler((rx * D2R, ry * D2R, rz * D2R), 'YXZ').to_matrix().to_4x4()
            m.translation = Vector(pos)
            return m
        return {
            "Torso":     m_r(lean, twist, roll, (sway, bob, 0)),
            "Head":      m_r(nod, nyaw, nroll),
            "Right Arm": m_r(rfwd, 0, rout),
            "Left Arm":  m_r(lfwd, 0, -lout),
        }

    def make_r6(loop, prio, dur, kps, sc=1.0):
        return {
            "loop": loop, "priority": prio, "dur": dur,
            "keys": spring_polish_track(kps, dur, loop, R6_JOINTS, R6_SPRING, sc),
        }

    return {
        "Keeper_Suspicious": make_r6(False, "Action2", 1.8, [
            (0.00, r6_pose()),
            (0.45, r6_pose(lean=14, twist=8, bob=-0.06, nod=10, nyaw=-14, nroll=14, rfwd=102, rout=-14, lfwd=34, lout=18)),
            (1.15, r6_pose(lean=16, twist=-6, bob=-0.07, nod=12, nyaw=16, nroll=-14, rfwd=106, rout=-12, lfwd=38, lout=16)),
            (1.80, r6_pose()),
        ], 1.05),
        "Keeper_Shock": make_r6(False, "Action3", 1.5, [
            (0.00, r6_pose()),
            (0.24, r6_pose(lean=-18, twist=-8, roll=-8, bob=0.08, nod=-20, nyaw=10, nroll=-14, rfwd=132, rout=34, lfwd=128, lout=36)),
            (0.70, r6_pose(lean=-10, twist=10, roll=8, sway=0.08, nod=-10, nyaw=-12, nroll=14, rfwd=96, rout=18, lfwd=90, lout=18)),
            (1.15, r6_pose(lean=6, twist=-4, nod=8, nyaw=6, nroll=-6, rfwd=48, rout=12, lfwd=44, lout=12)),
            (1.50, r6_pose()),
        ], 1.20),
        "Keeper_SmugLaugh": make_r6(False, "Action2", 1.9, [
            (0.00, r6_pose()),
            (0.35, r6_pose(lean=-12, twist=10, roll=5, bob=0.06, nod=-14, nyaw=-10, nroll=12, rfwd=84, rout=12, lfwd=64, lout=-14)),
            (0.68, r6_pose(lean=-8, twist=8, roll=-4, bob=-0.02, nod=-6, nyaw=-6, nroll=-8, rfwd=74, rout=14, lfwd=70, lout=-16)),
            (1.02, r6_pose(lean=-14, twist=12, roll=6, bob=0.07, nod=-16, nyaw=-12, nroll=14, rfwd=88, rout=10, lfwd=64, lout=-14)),
            (1.90, r6_pose()),
        ], 1.15),
        "Keeper_GavelSlam": make_r6(False, "Action3", 1.4, [
            (0.00, r6_pose()),
            (0.42, r6_pose(lean=-12, twist=-14, bob=0.06, nod=-12, nyaw=14, rfwd=156, rout=18, lfwd=32, lout=16)),
            (0.64, r6_pose(lean=20, twist=14, bob=-0.09, nod=14, nyaw=-10, rfwd=46, rout=6, lfwd=26, lout=20)),
            (0.95, r6_pose(lean=14, twist=10, bob=-0.06, nod=10, nyaw=-6, rfwd=50, rout=8, lfwd=24, lout=16)),
            (1.40, r6_pose()),
        ], 1.20),
        "Keeper_Nervous": make_r6(True, "Movement", 2.0, [
            (0.00, r6_pose(lean=4, twist=5, roll=4, sway=0.04, nod=4, nyaw=-14, nroll=8, rfwd=96, rout=12, lfwd=36, lout=14)),
            (0.50, r6_pose(lean=3, twist=-5, roll=-4, sway=-0.04, bob=0.03, nod=2, nyaw=16, nroll=-9, rfwd=102, rout=18, lfwd=40, lout=16)),
            (1.00, r6_pose(lean=5, twist=6, roll=5, sway=0.05, nod=6, nyaw=-12, nroll=10, rfwd=94, rout=10, lfwd=38, lout=14)),
            (1.50, r6_pose(lean=3, twist=-6, roll=-5, sway=-0.05, bob=0.03, nod=3, nyaw=14, nroll=-10, rfwd=104, rout=20, lfwd=42, lout=18)),
            (2.00, r6_pose(lean=4, twist=5, roll=4, sway=0.04, nod=4, nyaw=-14, nroll=8, rfwd=96, rout=12, lfwd=36, lout=14)),
        ], 1.15),
    }


def main():
    R6_TREE = {
        "HumanoidRootPart": ["Torso"],
        "Torso": ["Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg"],
    }
    r15 = build_r15_reactions()
    r6 = build_r6_reactions()
    for name, clip in r15.items():
        fp = os.path.join(OUT_RBXMX, f"R15_{name}.rbxmx")
        write_rbxmx(fp, name, clip, R15_TREE)
        print(f"R15 {name:18s}: {len(clip['keys']):2d} keys -> {os.path.basename(fp)}")
    for name, clip in r6.items():
        fp = os.path.join(OUT_RBXMX, f"R6_{name}.rbxmx")
        write_rbxmx(fp, name, clip, R6_TREE)
        print(f"R6  {name:18s}: {len(clip['keys']):2d} keys -> {os.path.basename(fp)}")
    print("REACTIONS_DONE")


if __name__ == "__main__":
    main()
