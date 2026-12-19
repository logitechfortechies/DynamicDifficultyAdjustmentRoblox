# build_all.py - build every re-authored locomotion clip in background Blender (Dec 15 2026)
#   blender -b --factory-startup --python build_all.py -- [filter] [--render reel_name] [--ver v2]
# - builds each clip in gaits2.CLIPS (optionally only names containing <filter>; "all" = every clip)
# - metrics old vs new -> Tools\anim\build_log.json
# - writes Assets\Animations\src\new\<Folder>__<Clip>.json (KeyframeSequence data for Studio)
# - stores each clip as a cyclic Bezier action in Assets\Animations\TLN_R6_Anims.blend
# - with --render: a review reel (old grey vs new colour on a treadmill) in Captures\anim_phase2
import bpy, sys, os, json, math, importlib, traceback, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import anim_tools as AT, gait2 as G2, gaits2 as GS
for m in (AT, G2, GS): importlib.reload(m)
from mathutils import Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
FILTER = argv[0] if argv and not argv[0].startswith("--") else "all"
REEL = argv[argv.index("--render") + 1] if "--render" in argv else None
VER = argv[argv.index("--ver") + 1] if "--ver" in argv else "v2"
CAP = os.path.join(AT.ROOT, "Captures", "anim_phase2")
NEWDIR = os.path.join(AT.SRC, "new")
os.makedirs(NEWDIR, exist_ok=True)
BLEND = os.path.join(AT.ANIM, "TLN_R6_Anims.blend")
t0 = time.time()
log = {"filter": FILTER, "reel": REEL, "clips": {}}

def save_log(**kw):
    log.update(kw); log["elapsed"] = round(time.time() - t0, 1)
    with open(os.path.join(HERE, "build_log.json"), "w") as fh:
        json.dump(log, fh, indent=1, default=str)

def sample(fr, D, t):
    n = len(fr)
    x = (t / D) % 1 * n
    i0 = int(math.floor(x)) % n
    a = x - math.floor(x)
    A_, B_ = fr[i0], fr[(i0 + 1) % n]
    T = {}
    for j in AT.ORDER:
        m0 = A_.get(j) or Matrix.Identity(4); m1 = B_.get(j) or Matrix.Identity(4)
        m = m0.to_quaternion().slerp(m1.to_quaternion(), a).to_matrix().to_4x4()
        m.translation = m0.translation.lerp(m1.translation, a)
        T[j] = m
    return T

try:
    S = G2.calibrate()
    OLD = AT.load_old()
    built = {}
    REELS = {
        "reel_walk": ["Walk Forward", "Walk Back", "Walk Left", "Walk Right", "Walk Forward Left",
                      "Walk Forward Right", "Walk Back Left", "Walk Back Right", "Sprint"],
        "reel_hurt_crouch": ["Walk Forward Hurt", "Walk Hurt Back", "Walk Left Hurt", "Walk Right Hurt",
                             "Sprint Hurt", "Crouch (Walk)", "Crouch Walk Back", "Crouch Walk Left", "Crouch Walk Right"],
        "reel_rifle": [n for n in GS.CLIPS if n.startswith("Rifle")],
        "reel_pistol": [n for n in GS.CLIPS if n.startswith("Pistol")],
    }
    names = [n for n in GS.CLIPS if FILTER == "all" or FILTER.lower() in n.lower()]
    for name in names:
        folder, oldname, g = GS.CLIPS[name]
        g = dict(g)
        old = OLD.get(oldname)
        hi, rows = G2.build(g, S, g["frames"] * 4, old)
        frames = hi[::4]
        D = g["D"]
        dirdeg = g.get("dir", 0)
        rec = {"A": g["A"], "cycle": round(D, 4), "V": g["V"],
               "new": G2.metrics(frames, g["V"], D, dirdeg)}
        if old and oldname == name:
            rec["old"] = G2.metrics_old(old, g["V"], dirdeg)
            rec["old_cycle"] = AT.clip_length(old)
        meta = dict(old) if old else {"folder": folder, "priority": "Movement", "loop": True, "keys": []}
        meta["folder"] = folder
        path = os.path.join(NEWDIR, "%s__%s.json" % (folder, name))
        data = AT.export_clip(frames, D, name, meta, path)
        # footstep markers: a KeyframeMarker "Footstep" (value L / R) on the key nearest each strike
        nlo = len(frames)
        steps = []
        for side in ("L", "R"):
            for i in range(len(rows)):
                if rows[i]["st" + side] and not rows[i - 1]["st" + side]:
                    k = int(round(i / 4.0)) % nlo
                    data["keys"][k].setdefault("m", []).append({"name": "Footstep", "value": side})
                    steps.append((k, side))
        with open(path, "w", encoding="utf-8") as fh:
            json.dump(data, fh)
        rec["footsteps"] = sorted(steps)
        rec["keys"] = len(data["keys"]); rec["joints"] = sorted(data["keys"][0]["p"].keys())
        log["clips"][name] = rec
        built[name] = (frames, D, g, old if oldname == name else None)
        save_log()

    # ---- blender file: one edit rig + every clip as a cyclic action
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    arm_new, parts_new = AT.build_rig("NEW", AT.NOOB, offset=(3.5, 0, 0))
    arm_old, parts_old = AT.build_rig("OLD", AT.GREY, offset=(-3.5, 0, 0))
    gate = max(AT.check_rig(arm_new, parts_new, built[n][0][1]) for n in built)
    log["gate_max_err"] = gate
    if gate > 1e-4:
        raise RuntimeError("rig gate failed %g" % gate)
    for name, (frames, D, g, old) in built.items():
        log["clips"][name]["action"] = AT.store_action(arm_new, frames, "TLN_%s_%s" % (name, VER), D)
    AT.apply_pose(arm_new, {}); AT.apply_pose(arm_old, {})
    save_log()

    if REEL:
        sc.render.engine = 'BLENDER_WORKBENCH'
        shd = sc.display.shading
        shd.light = 'STUDIO'; shd.color_type = 'OBJECT'; shd.show_shadows = True; shd.show_cavity = True
        try: shd.shadow_intensity = 0.55
        except Exception: pass
        w = bpy.data.worlds.new("W"); sc.world = w; w.color = (0.035, 0.037, 0.045)
        sc.render.resolution_x, sc.render.resolution_y = 1280, 720
        sc.render.fps = AT.FPS
        import bmesh
        def add_box(bm, cx, cy, cz, sx, sy, sz):
            res = bmesh.ops.create_cube(bm, size=1.0)
            for v in res["verts"]:
                v.co = Vector((cx + v.co.x * sx, cy + v.co.y * sy, cz + v.co.z * sz))
        gme = bpy.data.meshes.new("Ground"); bm = bmesh.new()
        add_box(bm, 0, -0.1, 0, 60, 0.2, 140); bm.to_mesh(gme); bm.free()
        ground = bpy.data.objects.new("Ground", gme); sc.collection.objects.link(ground)
        ground.matrix_world = AT.M4 @ Matrix.Identity(4); ground.color = (0.10, 0.105, 0.12, 1)
        sme = bpy.data.meshes.new("Grid"); bm = bmesh.new()
        for k in range(-34, 35):
            add_box(bm, 0, 0.005, 2 * k, 60, 0.01, 0.22)
        for k in range(-15, 16):
            add_box(bm, 2 * k, 0.004, 0, 0.22, 0.008, 140)
        bm.to_mesh(sme); bm.free()
        grid = bpy.data.objects.new("Grid", sme); sc.collection.objects.link(grid)
        grid.color = (0.27, 0.28, 0.31, 1); grid.matrix_world = AT.M4 @ Matrix.Identity(4)

        def make_cam(name, pos, target, lens=33):
            cd = bpy.data.cameras.new(name)
            cam = bpy.data.objects.new(name, cd); sc.collection.objects.link(cam)
            p = AT.M3 @ Vector(pos); tgt = AT.M3 @ Vector(target)
            cam.location = p
            cam.rotation_euler = (tgt - p).to_track_quat('-Z', 'Y').to_euler()
            cd.lens = lens; cd.clip_end = 400
            return cam
        cam_front = make_cam("CamFront", (15.5, 6.0, -14.0), (0, 2.2, 0))
        cam_rear = make_cam("CamRear", (2.6, 6.2, 15.0), (0, 2.6, -1.5))
        SEG = 60
        plan = []                      # (start, end, clip, cam, speed, label)
        f = 1
        for name in REELS.get(REEL, list(built)):
            if name not in built:
                continue
            for cam, spd, lab in ((cam_front, 1.0, "3/4 front, real time"),
                                  (cam_rear, 1.0, "behind (game camera), real time"),
                                  (cam_front, 0.5, "3/4 front, half speed")):
                plan.append((f, f + SEG - 1, name, cam, spd, lab))
                m = sc.timeline_markers.new("s%d" % f, frame=f); m.camera = cam
                f += SEG
        sc.frame_start, sc.frame_end = 1, f - 1
        sc.camera = cam_front
        r = sc.render
        r.use_stamp = True
        for attr in dir(r):
            if attr.startswith("use_stamp_"):
                try: setattr(r, attr, False)
                except Exception: pass
        r.use_stamp_note = True; r.stamp_font_size = 22; r.stamp_background = (0, 0, 0, 0.55)

        def pose_at(scene, *_):
            fr = scene.frame_current
            seg = plan[-1]
            for s_ in plan:
                if s_[0] <= fr <= s_[1]:
                    seg = s_; break
            name = seg[2]
            frames, D, g, old = built[name]
            t = (fr - seg[0]) / AT.FPS * seg[4]
            AT.apply_pose(arm_new, sample(frames, D, t))
            for ob in parts_old.values():
                ob.hide_render = old is None
            if old:
                AT.apply_pose(arm_old, AT.eval_clip(old, t))
            th = g.get("dir", 0) * AT.D2R
            dist = g["V"] * t
            # the ground slides opposite to the travel direction (roblox x / z -> blender -x / y)
            gx, gz = -math.sin(th) * dist, math.cos(th) * dist
            grid.location.x = -(gx % 2.0)
            grid.location.y = gz % 2.0
            rec = log["clips"][name]
            o = rec.get("old")
            stats = "foot slide %.0f%%" % rec["new"]["slip_mean"] + (" (old %.0f%%)" % o["slip_mean"] if o else " (no old clip)")
            scene.render.stamp_note_text = "%s  |  grey = old, colour = new  |  %s  |  %d studs/s, %.2fs cycle  |  %s" % (
                name, stats, g["V"], D, seg[5])
        bpy.app.handlers.frame_change_pre.append(pose_at)
        r.filepath = os.path.join(CAP, "%s_" % REEL)
        try: r.image_settings.media_type = 'VIDEO'
        except Exception: pass
        r.image_settings.file_format = 'FFMPEG'
        r.ffmpeg.format = 'MPEG4'; r.ffmpeg.codec = 'H264'
        try: r.ffmpeg.constant_rate_factor = 'HIGH'
        except Exception: pass
        bpy.ops.render.render(animation=True)
        bpy.app.handlers.frame_change_pre.remove(pose_at)
        for m in list(sc.timeline_markers): sc.timeline_markers.remove(m)
        log["reel"] = [x for x in os.listdir(CAP) if x.startswith(REEL + "_")]
        log["reel_plan"] = [(a, b, n, lab) for a, b, n, c, s, lab in plan]

    for fn in ("anim_tools.py", "gait2.py", "gaits2.py", "build_all.py"):
        t = bpy.data.texts.get(fn[:-3]) or bpy.data.texts.new(fn[:-3])
        t.clear(); t.write(open(os.path.join(HERE, fn), encoding="utf-8").read())
    if os.path.exists(BLEND):
        with bpy.data.libraries.load(BLEND, link=False) as (src, dst):
            dst.actions = [a for a in src.actions if a not in bpy.data.actions]
    for a in bpy.data.actions: a.use_fake_user = True
    tmp = BLEND[:-6] + "_tmp.blend"
    bpy.ops.wm.save_as_mainfile(filepath=tmp)          # the old file is open as a library: write beside it
    os.replace(tmp, BLEND)
    save_log(ok=True, blend=BLEND)
except Exception as e:
    save_log(ok=False, error=str(e), tb=traceback.format_exc())
print("BUILD_DONE")
