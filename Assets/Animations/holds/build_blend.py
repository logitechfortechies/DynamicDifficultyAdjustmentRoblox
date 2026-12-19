# build_blend.py - The Last Noobian hold poses: build TLN_Holds.blend (R6 + R15 rigs, one action per clip)
# and export every action to a binary KeyframeSequence .rbxm for upload (Dec 16 2026).
#   blender -b --factory-startup -P build_blend.py -- <holds_dir>
# <holds_dir> holds holds.py, src/current_holds.json; writes TLN_Holds.blend, out/*.rbxm, out/manifest.json.
# Edit later: open TLN_Holds.blend, change an action, run the text block "export_holds".
import bpy, sys, os, json, math

HERE = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import holds as H
from mathutils import Matrix, Vector

M3 = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))       # roblox <-> blender (its own inverse)
M4 = M3.to_4x4()
FPS = 30

EXPORT_SRC = r'''
# export_holds - write every TLN hold action in this file to out/<Folder>__<Clip>[_R15].rbxm
import bpy, json, os, sys
HERE = bpy.path.abspath("//")
sys.path.insert(0, HERE)
import holds as H

def export(outdir=os.path.join(HERE, "out")):
    os.makedirs(outdir, exist_ok=True)
    scn = bpy.context.scene
    made = []
    for act in bpy.data.actions:
        raw = act.get("tln_meta")
        if not raw:
            continue
        meta = json.loads(raw)
        rig = bpy.data.objects[meta["armature"]]
        rig.animation_data.action = act
        if hasattr(rig.animation_data, "action_slot") and len(act.slots):
            rig.animation_data.action_slot = act.slots[0]
        keys = []
        for k in meta["keys"]:
            f = 1 + k["t"] * 30
            scn.frame_set(int(f), subframe=f - int(f))
            p = {}
            for part, pd in k["p"].items():
                e = dict(pd)
                bone = meta["bone_of"].get(part)
                if bone and pd.get("w", 1) > 0:
                    e["c"] = H.comps(rig.pose.bones[bone].matrix_basis)
                p[part] = e
            keys.append({"t": k["t"], "p": p, "m": k.get("m")})
        clip = {"key": meta["key"], "loop": meta["loop"], "priority": meta["priority"], "keys": keys}
        fn = meta["file"]
        with open(os.path.join(outdir, fn), "wb") as fh:       # Open Cloud wants binary .rbxm
            fh.write(H.to_rbxm(clip))
        made.append({"rig": meta["rig"], "key": meta["key"], "file": fn, "keys": len(keys)})
    with open(os.path.join(outdir, "manifest.json"), "w") as fh:
        json.dump(made, fh, indent=1)
    print("EXPORTED", len(made))
    return made

if __name__ == "__main__":
    export()
'''


def box_mesh(name, size, center=(0, 0, 0)):
    sx, sy, sz = size[0] / 2, size[1] / 2, size[2] / 2
    vs = []
    for x in (-sx, sx):
        for y in (-sy, sy):
            for z in (-sz, sz):
                vs.append(tuple(M3 @ Vector((x + center[0], y + center[1], z + center[2]))))
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    me = bpy.data.meshes.new(name)
    me.from_pydata(vs, [], faces)
    return me


def build_rig(rig, name, offset, coll):
    J, order = H.RIGS[rig]
    sizes = H.R6_SIZE if rig == "R6" else H.R15_SIZE
    data = bpy.data.armatures.new(name)
    arm = bpy.data.objects.new(name, data)
    coll.objects.link(arm)
    arm.location = M3 @ Vector(offset)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode='EDIT')
    hrp = H.T(0, 3, 0) if rig == "R6" else H.T(0, 3.2, 0)
    P = H.fk(rig, {}, hrp)
    for part in order:
        p0, c0, c1 = J[part]
        eb = data.edit_bones.new(part)
        eb.head = (0, 0, 0)
        eb.tail = (0, 0.3, 0)
        eb.matrix = M4 @ (P[p0] @ c0)
        if p0 != "HumanoidRootPart":
            eb.parent = data.edit_bones[p0]
    bpy.ops.object.mode_set(mode='OBJECT')
    for pb in arm.pose.bones:
        pb.rotation_mode = 'QUATERNION'
    bpy.context.view_layer.update()
    parts = {}
    skin, torso, leg = (0.96, 0.80, 0.19), (0.05, 0.41, 0.67), (0.64, 0.74, 0.28)
    for part in order:
        ob = bpy.data.objects.new(name + "_" + part, box_mesh(name + "_" + part, sizes[part]))
        coll.objects.link(ob)
        ob.color = (*(torso if "Torso" in part else (leg if ("Leg" in part or "Foot" in part) else skin)), 1)
        ob.parent = arm
        ob.parent_type = 'BONE'
        ob.parent_bone = part
        bpy.context.view_layer.update()
        ob.matrix_world = arm.matrix_world @ (M4 @ P[part])
        parts[part] = ob
    bpy.context.view_layer.update()
    return arm, parts, P


GUN_PROXY = {
    "rifle": [((0.16, 0.45, 1.4), (0, 0.28, -0.25)), ((0.14, 0.24, 1.9), (0, 0.32, -1.9)), ((0.14, 0.36, 1.0), (0, 0.22, 0.75)),
              ((0.12, 0.42, 0.18), (0, -0.18, 0.05)), ((0.12, 0.45, 0.25), (0, -0.25, -0.55)), ((0.1, 0.2, 0.45), (0, 0.72, -0.3))],
    "pistol": [((0.12, 0.26, 1.15), (0, 0.4, -0.4)), ((0.12, 0.5, 0.22), (0, 0.0, 0.1))],
    "knife": [((0.04, 0.2, 1.1), (0, 0, -0.88)), ((0.12, 0.18, 0.57), (0, 0, 0))],
}


def add_weapon(arm, parts, P, rig, kind, grip, coll, hidden):
    hand = "RightHand" if rig == "R15" else "Right Arm"
    W = P[hand] @ grip
    obs = []
    for i, (sz, c) in enumerate(GUN_PROXY[kind]):
        ob = bpy.data.objects.new("%s_%s_%d" % (arm.name, kind, i), box_mesh("%s_%s_%d" % (arm.name, kind, i), sz, c))
        coll.objects.link(ob)
        ob.color = (0.12, 0.12, 0.13, 1)
        ob.parent = arm
        ob.parent_type = 'BONE'
        ob.parent_bone = hand
        bpy.context.view_layer.update()
        ob.matrix_world = arm.matrix_world @ (M4 @ W)
        ob.hide_viewport = hidden
        ob.hide_render = hidden
        obs.append(ob)
    return obs


def store_clip(arm, rig, key, clip, fname):
    J, order = H.RIGS[rig]
    act = bpy.data.actions.new("%s|%s" % (rig, key))
    act.use_fake_user = True
    if arm.animation_data is None:
        arm.animation_data_create()
    arm.animation_data.action = act
    last = {}
    for k in clip["keys"]:
        f = 1 + k["t"] * FPS
        for part, pd in k["p"].items():
            if part not in J or pd.get("w", 1) <= 0:
                continue
            m = H.cfc(pd["c"])
            pb = arm.pose.bones[part]
            q = m.to_quaternion()
            if part in last and last[part].dot(q) < 0:       # stay on one hemisphere between keys
                q.negate()
            last[part] = q
            pb.location = m.translation
            pb.rotation_quaternion = q
            pb.keyframe_insert("location", frame=f)
            pb.keyframe_insert("rotation_quaternion", frame=f)
    meta = {"armature": arm.name, "rig": rig, "key": key, "loop": clip["loop"], "priority": clip["priority"],
            "file": fname, "bone_of": {p: p for p in J},
            "keys": [{"t": k["t"], "p": {p: {kk: vv for kk, vv in pd.items()} for p, pd in k["p"].items()}, "m": k.get("m")}
                     for k in clip["keys"]]}
    act["tln_meta"] = json.dumps(meta)
    arm.animation_data.action = None
    return act


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    prefs = bpy.context.preferences.edit
    prefs.keyframe_new_interpolation_type = 'LINEAR'
    scn = bpy.context.scene
    scn.render.fps = FPS
    cur = json.load(open(os.path.join(HERE, "src", "current_holds.json")))
    new, h15, h6 = H.build_all(cur)
    coll = scn.collection
    r6, p6, P6 = build_rig("R6", "TLN_R6", (3.5, 0, 0), coll)
    r15, p15, P15 = build_rig("R15", "TLN_R15", (-3.5, 0, 0), coll)
    add_weapon(r15, p15, P15, "R15", "rifle", H.GRIP_R15["rifle"], coll, False)
    add_weapon(r15, p15, P15, "R15", "pistol", H.GRIP_R15["pistol"], coll, True)
    add_weapon(r15, p15, P15, "R15", "knife", H.MELEE_GRIP_R15["1H"], coll, True)
    add_weapon(r6, p6, P6, "R6", "rifle", H.GRIP_R6["rifle"], coll, False)
    add_weapon(r6, p6, P6, "R6", "pistol", H.GRIP_R6["pistol"], coll, True)
    add_weapon(r6, p6, P6, "R6", "knife", H.MELEE_GRIP_R6["1H"], coll, True)
    n = 0
    for k in sorted(new):
        rig, key = k.split("|", 1)
        arm = r15 if rig == "R15" else r6
        fname = "%s%s.rbxm" % (key.replace("/", "__"), "_R15" if rig == "R15" else "")
        store_clip(arm, rig, key, new[k], fname)
        n += 1
    # show the rifle aim / rifle idle when the file opens
    for arm, nm in ((r15, "R15|Weapon/Rifle Aim"), (r6, "R6|Weapon/Rifle Idle")):
        arm.animation_data.action = bpy.data.actions[nm]
    # text blocks: the solver, the exporter, a readme
    for nm, src in (("holds.py", open(os.path.join(HERE, "holds.py")).read()), ("export_holds", EXPORT_SRC),
                    ("README", README)):
        t = bpy.data.texts.new(nm)
        t.write(src)
    # camera-free viewport defaults are fine; save
    out_blend = os.path.join(HERE, "TLN_Holds.blend")
    bpy.ops.wm.save_as_mainfile(filepath=out_blend)
    # export from the actions just stored (the uploaded files come out of Blender)
    ns = {}
    exec(compile(EXPORT_SRC.replace('HERE = bpy.path.abspath("//")', 'HERE = %r' % HERE), "export_holds", "exec"), ns)
    made = ns["export"](os.path.join(HERE, "out"))
    print("BUILD_DONE actions=%d exported=%d blend=%s" % (n, len(made), out_blend))


README = """TLN_Holds.blend - weapon hold poses, Dec 16 2026
Rigs: TLN_R15 (default blocky R15 joints) and TLN_R6. Bones are named after the Roblox parts; a pose bone's
location / rotation_quaternion is exactly the Motor6D / AnimationConstraint Transform (Pose.CFrame).
Each action is one clip, named RIG|Folder/Clip; its custom property tln_meta keeps the clip's times, weights,
easing, markers, priority and loop flag. Weapon proxies (rifle / pistol / knife) ride on the right hand with
the game's grips; unhide the one you need.
To change a hold: edit the action (keep the key frames), then run the text block export_holds. It writes
out/*.rbxm; upload those and put the new ids in AnimIds (R6) / AnimIdsR15 (R15).
The holds themselves come from holds.py (IK solve), run by build_blend.py.
"""

main()
