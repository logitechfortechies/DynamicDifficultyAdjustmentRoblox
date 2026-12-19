import bpy, sys, os
HERE = r"C:\Users\ACER\Documents\TheLastNoobian\Tools\anim"
sys.path.insert(0, HERE)
import anim_tools as AT, gait2 as G2, gaits2 as GS
from mathutils import Vector, Matrix
clip = sys.argv[sys.argv.index("--") + 1]
S = G2.calibrate(); OLD = AT.load_old()
folder, oldname, g = GS.CLIPS[clip]; g = dict(g); old = OLD[oldname]
fr, rows = G2.build(g, S, g["frames"], old)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
an, pn = AT.build_rig("NEW", AT.NOOB, offset=(2.2, 0, 0))
ao, po = AT.build_rig("OLD", AT.GREY, offset=(-2.2, 0, 0))
AT.apply_pose(an, fr[0]); AT.apply_pose(ao, AT.eval_clip(old, 0))
sc.render.engine = 'BLENDER_WORKBENCH'
sh = sc.display.shading; sh.light = 'STUDIO'; sh.color_type = 'OBJECT'
w = bpy.data.worlds.new("W"); sc.world = w; w.color = (0.05, 0.05, 0.06)
def cam(name, pos, tgt):
    cd = bpy.data.cameras.new(name); c = bpy.data.objects.new(name, cd); sc.collection.objects.link(c)
    p = AT.M3 @ Vector(pos); t = AT.M3 @ Vector(tgt); c.location = p
    c.rotation_euler = (t - p).to_track_quat('-Z', 'Y').to_euler(); cd.lens = 50; return c
sc.render.resolution_x, sc.render.resolution_y = 900, 500
for nm, pos in (("rear", (0, 4.5, 14)), ("top", (0, 16, 0.01))):
    sc.camera = cam(nm, pos, (0, 2.5, 0))
    sc.render.filepath = os.path.join(AT.ROOT, "Captures", "anim_phase2", "_dbg_%s.png" % nm)
    bpy.ops.render.render(write_still=True)
print("STILL_DONE")
