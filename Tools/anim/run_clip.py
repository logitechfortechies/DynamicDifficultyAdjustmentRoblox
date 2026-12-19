# run_clip.py - build / check / preview one re-authored clip in background Blender (Dec 15 2026)
#   blender -b --factory-startup --python run_clip.py -- "<clip name>" <check|render> [version]
# check : rig gate (Blender rig vs FK), metrics old vs new, writes src\new_<clip>.json
# render: same, plus the comparison video and side-view filmstrip in Captures\anim_phase2,
#         and saves Assets\Animations\TLN_R6_Anims.blend (rigs, the clip as a cyclic action, texts)
import bpy, sys, os, json, math, importlib, traceback, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import anim_tools as AT
import gaits as GA
importlib.reload(AT); importlib.reload(GA)
from mathutils import Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:]
CLIP, MODE = argv[0], argv[1]
VER = argv[2] if len(argv) > 2 else "v1"
OLD_NAME = argv[3] if len(argv) > 3 else CLIP
SAFE = CLIP.replace(" ", "_").replace("(", "").replace(")", "").lower()
CAP = os.path.join(AT.ROOT, "Captures", "anim_phase2")
BLEND = os.path.join(AT.ANIM, "TLN_R6_Anims.blend")
LOG = os.path.join(HERE, "run_log.json")
t0 = time.time()
out = {"clip": CLIP, "mode": MODE, "ver": VER}

def done(**kw):
    out.update(kw); out["elapsed"] = round(time.time() - t0, 1)
    with open(LOG, "w") as fh:
        json.dump(out, fh, indent=1, default=str)
    print("RUN_RESULT", json.dumps(out, default=str))

try:
    S = AT.calibrate()
    out["signs"] = {k: v for k, v in S.items()}
    old = AT.load_old()[OLD_NAME]
    g = dict(GA.GAITS[CLIP])
    up = 4
    hi, rows = AT.make_gait(g, S, samples=g["frames"] * up)
    frames = hi[::up]
    D = g["D"]
    out["A_deg"] = round(g["A"] / AT.D2R, 1)
    out["cycle_s"] = round(D, 4)
    out["new"] = AT.metrics(frames, g["V"], D)
    out["new_hires"] = AT.metrics(hi, g["V"], D)
    out["old"] = AT.metrics_old(old, g["V"])
    out["old_cycle_s"] = AT.clip_length(old)
    out["bob_range"] = [round(min(r["bob"] for r in rows), 3), round(max(r["bob"] for r in rows), 3)]
    es = {}
    for k in old["keys"]:
        for p in k["p"].values():
            es[p.get("es")] = es.get(p.get("es"), 0) + 1
    out["old_easing"] = es
    data = AT.export_clip(frames, D, CLIP, old, os.path.join(AT.SRC, "new_%s.json" % SAFE))
    out["export_keys"] = len(data["keys"])

    # ---- scene + gate
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    arm_new, parts_new = AT.build_rig("NEW", AT.NOOB, offset=(3.5, 0, 0))
    arm_old, parts_old = AT.build_rig("OLD", AT.GREY, offset=(-3.5, 0, 0))
    gate = 0
    for T in (frames[0], frames[len(frames) // 3], AT.eval_clip(old, 0.21), AT.eval_clip(old, 0.5)):
        gate = max(gate, AT.check_rig(arm_new, parts_new, T))
    out["gate_max_err"] = round(gate, 7)
    if gate > 1e-4:
        raise RuntimeError("rig gate failed: %g" % gate)
    out["action"] = AT.store_action(arm_new, frames, "TLN_" + CLIP + "_" + VER, D)

    if MODE == "render":
        def sample(fr, t):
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

        # look
        sc.render.engine = 'BLENDER_WORKBENCH'
        shd = sc.display.shading
        shd.light = 'STUDIO'; shd.color_type = 'OBJECT'
        shd.show_shadows = True; shd.show_cavity = True
        try:
            shd.shadow_intensity = 0.55
        except Exception:
            pass
        w = bpy.data.worlds.new("W"); sc.world = w; w.color = (0.035, 0.037, 0.045)
        sc.render.resolution_x, sc.render.resolution_y = 1280, 720
        sc.render.fps = AT.FPS
        # treadmill ground
        import bmesh
        gme = bpy.data.meshes.new("Ground")
        bm = bmesh.new()
        def add_box(bm, cx, cy, cz, sx, sy, sz):
            res = bmesh.ops.create_cube(bm, size=1.0)
            for v in res["verts"]:
                v.co = Vector((cx + v.co.x * sx, cy + v.co.y * sy, cz + v.co.z * sz))
        add_box(bm, 0, -0.1, 0, 30, 0.2, 140)
        bm.to_mesh(gme); bm.free()
        ground = bpy.data.objects.new("Ground", gme); sc.collection.objects.link(ground)
        ground.matrix_world = AT.M4 @ Matrix.Identity(4); ground.color = (0.10, 0.105, 0.12, 1)
        sme = bpy.data.meshes.new("Stripes")
        bm = bmesh.new()
        for k in range(-34, 35):
            add_box(bm, 0, 0.005, 2 * k, 30, 0.01, 0.35)
        for xk in (-9.0, -6.0, 6.0, 9.0):
            add_box(bm, xk, 0.004, 0, 0.12, 0.008, 140)
        bm.to_mesh(sme); bm.free()
        stripes = bpy.data.objects.new("Stripes", sme); sc.collection.objects.link(stripes)
        stripes.color = (0.30, 0.31, 0.34, 1)
        stripes.matrix_world = AT.M4 @ Matrix.Identity(4)

        def make_cam(name, pos, target, lens=35, ortho=None):
            cd = bpy.data.cameras.new(name)
            cam = bpy.data.objects.new(name, cd); sc.collection.objects.link(cam)
            p = AT.M3 @ Vector(pos); tgt = AT.M3 @ Vector(target)
            cam.location = p
            cam.rotation_euler = (tgt - p).to_track_quat('-Z', 'Y').to_euler()
            cd.lens = lens
            if ortho:
                cd.type = 'ORTHO'; cd.ortho_scale = ortho
            cd.clip_end = 400
            return cam
        cam_front = make_cam("CamFront", (15.5, 6.0, -14.0), (0, 2.4, 0), lens=33)
        cam_rear = make_cam("CamRear", (2.6, 6.2, 15.0), (0, 2.8, -1.5), lens=33)
        cam_side = make_cam("CamSide", (24, 2.6, 0), (0, 2.6, 0), ortho=7.0)

        old_len = AT.clip_length(old)
        V = g["V"]
        SEGS = [(1, 120, cam_front, 1.0, "3/4 front - real time"),
                (121, 240, cam_rear, 1.0, "behind (game camera) - real time"),
                (241, 480, cam_front, 0.5, "3/4 front - half speed")]
        for a, b, cam, spd, lab in SEGS:
            m = sc.timeline_markers.new("seg%d" % a, frame=a); m.camera = cam
        sc.camera = cam_front
        sc.frame_start, sc.frame_end = 1, 480
        r = sc.render
        r.use_stamp = True
        for attr in dir(r):
            if attr.startswith("use_stamp_"):
                try: setattr(r, attr, False)
                except Exception: pass
        r.use_stamp_note = True
        r.stamp_font_size = 22
        r.stamp_background = (0, 0, 0, 0.55)
        title = "%s  |  grey = OLD clip (%.2fs cycle)   colour = NEW clip (%.2fs cycle)  |  %d studs/s" % (CLIP, old_len, D, V)

        def pose_at(scene, *_):
            f = scene.frame_current
            seg = SEGS[-1]
            for s_ in SEGS:
                if s_[0] <= f <= s_[1]:
                    seg = s_; break
            t = (f - seg[0]) / AT.FPS * seg[3]
            AT.apply_pose(arm_new, sample(frames, t))
            AT.apply_pose(arm_old, AT.eval_clip(old, t))
            stripes.location.y = (V * t) % 2.0
            scene.render.stamp_note_text = title + "  |  " + seg[4]
        bpy.app.handlers.frame_change_pre.append(pose_at)

        vid = os.path.join(CAP, "%s_%s_" % (SAFE, VER))
        r.filepath = vid
        try:
            r.image_settings.media_type = 'VIDEO'
        except Exception:
            pass
        r.image_settings.file_format = 'FFMPEG'
        r.ffmpeg.format = 'MPEG4'
        r.ffmpeg.codec = 'H264'
        try:
            r.ffmpeg.constant_rate_factor = 'HIGH'
        except Exception:
            pass
        bpy.ops.render.render(animation=True)
        made = [f for f in os.listdir(CAP) if f.startswith("%s_%s_" % (SAFE, VER)) and f.endswith(".mp4")]
        out["video"] = made

        # ---- side filmstrip: 8 phases, NEW (top) / OLD (bottom)
        bpy.app.handlers.frame_change_pre.remove(pose_at)
        for m in list(sc.timeline_markers):
            sc.timeline_markers.remove(m)
        r.use_stamp = False
        try:
            r.image_settings.media_type = 'IMAGE'
        except Exception:
            pass
        r.image_settings.file_format = 'PNG'
        r.resolution_x, r.resolution_y = 300, 420
        sc.camera = cam_side
        stripes.location.y = 0
        tiles = []
        import numpy as np
        for row, (arm, parts, other) in enumerate(((arm_new, parts_new, parts_old), (arm_old, parts_old, parts_new))):
            for ob in parts.values(): ob.hide_render = False
            for ob in other.values(): ob.hide_render = True
            off = 3.5 if row == 0 else -3.5
            cam_side.location = AT.M3 @ Vector((off + 24, 2.6, 0))
            rowt = []
            for k in range(8):
                if row == 0:
                    AT.apply_pose(arm, sample(frames, D * k / 8))
                else:
                    AT.apply_pose(arm, AT.eval_clip(old, old_len * k / 8))
                bpy.context.view_layer.update()
                fp = os.path.join(CAP, "_tile.png")
                r.filepath = fp
                bpy.ops.render.render(write_still=True)
                img = bpy.data.images.load(fp, check_existing=False)
                a = np.array(img.pixels[:], dtype=np.float32).reshape(img.size[1], img.size[0], 4)
                bpy.data.images.remove(img)
                rowt.append(a)
            tiles.append(np.concatenate(rowt, axis=1))
        sheet = np.concatenate([tiles[1], tiles[0]], axis=0)       # blender rows are bottom-up: NEW on top
        H, W = sheet.shape[0], sheet.shape[1]
        im = bpy.data.images.new("sheet", W, H, alpha=True)
        im.pixels.foreach_set(sheet.ravel())
        im.filepath_raw = os.path.join(CAP, "%s_%s_filmstrip.png" % (SAFE, VER))
        im.file_format = 'PNG'
        im.save()
        out["filmstrip"] = im.filepath_raw
        try: os.remove(os.path.join(CAP, "_tile.png"))
        except Exception: pass
        for ob in list(parts_new.values()) + list(parts_old.values()):
            ob.hide_render = False

        # keep the tools in the .blend and save it
        for fn in ("anim_tools.py", "gaits.py", "run_clip.py"):
            t = bpy.data.texts.get(fn[:-3]) or bpy.data.texts.new(fn[:-3])
            t.clear(); t.write(open(os.path.join(HERE, fn), encoding="utf-8").read())
        if os.path.exists(BLEND):
            # keep earlier clips: append this run's action into the existing file instead of overwriting
            with bpy.data.libraries.load(BLEND, link=False) as (src, dst):
                dst.actions = [n for n in src.actions if n not in bpy.data.actions]
            for a in bpy.data.actions: a.use_fake_user = True
        bpy.ops.wm.save_as_mainfile(filepath=BLEND)
        out["blend"] = BLEND
    done(ok=True)
except Exception as e:
    done(ok=False, error=str(e), tb=traceback.format_exc())
