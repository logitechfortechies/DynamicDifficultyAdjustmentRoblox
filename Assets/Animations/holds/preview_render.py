# render.py - old vs new hold previews (block rigs + gun proxies), Workbench, for checking only
import sys, json, math, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import holds as H
from mathutils import Matrix, Vector

M3 = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))
M4 = M3.to_4x4()
OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "/home/claude/holds/preview"
os.makedirs(OUT, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
scn = bpy.context.scene
scn.render.engine = "BLENDER_WORKBENCH"
scn.display.shading.light = "STUDIO"
scn.display.shading.color_type = "OBJECT"
scn.display.shading.show_shadows = True
scn.display.shading.show_cavity = True
scn.render.resolution_x, scn.render.resolution_y = 460, 460
scn.world = bpy.data.worlds.new("w")
scn.world.color = (0.16, 0.16, 0.18)

MATS = {}


def box(name, size, cfr, col, center=(0, 0, 0)):
    sx, sy, sz = size[0] / 2, size[1] / 2, size[2] / 2
    cx, cy, cz = center
    vs = []
    for x in (-sx, sx):
        for y in (-sy, sy):
            for z in (-sz, sz):
                vs.append(M3 @ Vector((x + cx, y + cy, z + cz)))
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in vs], [], faces)
    ob = bpy.data.objects.new(name, me)
    ob.matrix_world = M4 @ cfr @ M4
    ob.color = (*col, 1)
    scn.collection.objects.link(ob)
    return ob


GUNS = {
    "rifle": [((0.16, 0.45, 1.4), (0, 0.28, -0.25), (0.22, 0.22, 0.24)), ((0.14, 0.24, 1.9), (0, 0.32, -1.9), (0.18, 0.18, 0.2)),
              ((0.14, 0.36, 1.0), (0, 0.22, 0.75), (0.25, 0.2, 0.15)), ((0.12, 0.42, 0.18), (0, -0.18, 0.05), (0.1, 0.1, 0.1)),
              ((0.12, 0.45, 0.25), (0, -0.25, -0.55), (0.1, 0.1, 0.1)), ((0.1, 0.2, 0.45), (0, 0.72, -0.3), (0.1, 0.1, 0.1)),
              ((0.1, 0.1, 0.1), (0, 0.25, -1.91), (0.9, 0.2, 0.2))],
    "pistol": [((0.12, 0.26, 1.15), (0, 0.4, -0.4), (0.2, 0.2, 0.22)), ((0.12, 0.5, 0.22), (0, 0.0, 0.1), (0.12, 0.12, 0.12))],
    "knife": [((0.04, 0.2, 1.1), (0, 0, -0.88), (0.75, 0.75, 0.8)), ((0.12, 0.18, 0.57), (0, 0, 0), (0.15, 0.12, 0.1))],
}
SKIN = (0.95, 0.78, 0.25)
TORSO = (0.12, 0.42, 0.75)
LEG = (0.35, 0.55, 0.2)


def draw_rig(rig, Tm, origin, tag, weapon, grip):
    hrp = H.T(*origin) @ (H.T(0, 3, 0) if rig == "R6" else H.T(0, 3.2, 0))
    P = H.fk(rig, Tm, hrp)
    sizes = H.R6_SIZE if rig == "R6" else dict(H.R15_SIZE)
    if rig == "R15":
        for p in list(sizes):
            if "Arm" in p:
                sizes[p] = (0.62, sizes[p][1], 0.62)
            elif "Hand" in p:
                sizes[p] = (0.5, 0.32, 0.5)
    for p, cfr in P.items():
        if p == "HumanoidRootPart":
            continue
        col = TORSO if "Torso" in p else (LEG if ("Leg" in p or "Foot" in p) else SKIN)
        if p == "Head":
            col = (0.98, 0.85, 0.35)
        box(tag + p, sizes[p], cfr, col)
    hand = P["RightHand"] if rig == "R15" else P["Right Arm"]
    W = hand @ grip
    for i, (sz, c, col) in enumerate(GUNS[weapon]):
        box(tag + "gun%d" % i, sz, W, col, center=c)
    return P


def key_T(clip, idx=0):
    kf = clip["keys"][idx]
    return {p: H.cfc(pd["c"]) for p, pd in kf["p"].items() if pd.get("w", 1) > 0 and p != "HumanoidRootPart"}


OLD_R15_GRIP = {"pistol": H.T(0, -0.1578 + 0.01, 0.15) @ H.angles(-90, 0, 0),
                "rifle": H.T(0, -0.1578 - 0.05, 0.10) @ H.angles(-81, -4, 0)}
OLD_MELEE_R15 = H.T(0, -0.1578 - 0.05, -0.15)
OLD_MELEE_R6 = H.T(0, -1, -0.15)


def cam(name, loc, target, lens=40):
    cd = bpy.data.cameras.new(name)
    cd.lens = lens
    co = bpy.data.objects.new(name, cd)
    scn.collection.objects.link(co)
    loc_b = M3 @ Vector(loc)
    tgt_b = M3 @ Vector(target)
    co.location = loc_b
    d = (tgt_b - loc_b)
    co.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    return co


def main():
    cur = json.load(open("/home/claude/holds/current_holds.json"))
    new, h15, h6 = H.build_all(cur)
    rows = [("Rifle Idle", "Weapon/Rifle Idle", "rifle"), ("Rifle Aim", "Weapon/Rifle Aim", "rifle"),
            ("Pistol Idle", "Weapon/Pistol Idle", "pistol"), ("Pistol Aim", "Weapon/Pistol Aim", "pistol"),
            ("Knife Ready", "Player/Melee 1H Ready", "knife")]
    only = os.environ.get("ROWS")
    if only:
        rows = [r for r in rows if r[0] in only.split(",")]
    n = 0
    shots = []
    for ri, (label, key, wpn) in enumerate(rows):
        for ci, (rig, which) in enumerate((("R15", "old"), ("R15", "new"), ("R6", "old"), ("R6", "new"))):
            ox = n * 40.0
            n += 1
            k = rig + "|" + key
            clip = cur[k] if which == "old" or k not in new else new[k]
            Tm = key_T(clip)
            if wpn == "knife":
                if rig == "R15":
                    grip = OLD_MELEE_R15 if which == "old" else H.MELEE_GRIP_R15["1H"]
                else:
                    grip = OLD_MELEE_R6 if which == "old" else H.MELEE_GRIP_R6["1H"]
            elif rig == "R15":
                grip = OLD_R15_GRIP[wpn] if which == "old" else H.GRIP_R15[wpn]
            else:
                grip = H.GRIP_R6[wpn]
            draw_rig(rig, Tm, (ox, 0, 0), "%s_%s_%s_" % (label, rig, which), wpn, grip)
            box("floor%d" % n, (6, 0.2, 6), H.T(ox, -0.1, 0), (0.3, 0.3, 0.32))
            for view, loc, tgt in (("front", (ox + 4.2, 5.2, -7.8), (ox + 0.2, 3.5, -0.8)),
                                   ("side", (ox + 8.0, 4.4, -1.6), (ox, 3.5, -1.0))):
                c = cam("cam_%d_%s" % (n, view), loc, tgt, lens=42)
                scn.camera = c
                fn = os.path.join(OUT, "%d_%d_%s_%s.png" % (ri, ci, label.replace(" ", "_"), view))
                scn.render.filepath = fn
                # hide everything that is not this rig
                for ob in scn.collection.objects:
                    ob.hide_render = not (ob.name.startswith("%s_%s_%s_" % (label, rig, which)) or ob.name == "floor%d" % n)
                bpy.ops.render.render(write_still=True)
                shots.append(fn)
    print("RENDERED", len(shots))


main()
