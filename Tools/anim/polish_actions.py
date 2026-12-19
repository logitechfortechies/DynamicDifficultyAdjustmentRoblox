# polish_actions.py - follow-through / weight pass for every non-locomotion clip (Dec 15 2026)
#   blender -b --factory-startup --python polish_actions.py -- [filter] [--render reel_name]
# The action clips were built as key poses joined by smoothstep, so each joint starts and stops
# dead and big swings jump from still to full speed inside one frame. This drives every joint
# through a second-order spring that chases the original pose (input advanced by the spring's
# lag, so contact timing stays where it was):
#   - motion eases in and out instead of popping,
#   - limbs overshoot a touch and settle (follow-through), looser for arms / head than torso,
#   - each joint lags its parent slightly (overlap), loops are processed as loops (no seam tick).
# The end of one-shot clips is blended back onto the original so the final pose is unchanged.
import bpy, json, math, os, sys, time, traceback
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import anim_tools as AT
from mathutils import Matrix, Quaternion, Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
FILTER = argv[0] if argv and not argv[0].startswith("--") else "all"
REEL = argv[argv.index("--render") + 1] if "--render" in argv else None
OUT = os.path.join(AT.SRC, "polish"); os.makedirs(OUT, exist_ok=True)
CAP = os.path.join(AT.ROOT, "Captures", "anim_phase2")
TAU = 2 * math.pi

data = json.load(open(os.path.join(AT.SRC, "clips_published.json"), encoding="utf-8"))
REBUILT = set()
for fn in os.listdir(os.path.join(AT.SRC, "new")):
    folder, name = fn[:-5].split("__", 1)
    REBUILT.add(("Player" if folder.startswith("Player") else "Weapon") + "/" + name)
SKIP = {"Player/Drive Steer L", "Player/Drive Steer R", "Player/Ride Armed", "Weapon/Pistol Aim", "Weapon/Rifle Aim"}

STRIKE = ("Melee", "Punch", "Kick", "Parry", "Uppercut", "Stomp", "Heat", "Throw", "Push", "Charge Dash", "Knife",
          "Vault", "Pickup", "Salute", "Healing", "Grab Escape", "Grabbed Start", "Zombie Attack", "Crawler Lunge",
          "Gaki Spit", "Screamer", "Harvest")
REACT = ("Hit", "Stagger", "Get Up", "Flinch")
WEAPON = ("Reload", "Equip", "Shoot", "Bolt", "Pump", "Revolver", "Shell")
AIR = ("Jump", "Fall", "Land")

def profile(key, loop):
    n = key.split("/", 1)[1]
    if key.startswith("Weapon/") and any(w in n for w in WEAPON):
        return "weapon"
    if any(w in n for w in AIR):
        return "air"
    if any(w in n for w in REACT):
        return "react"
    if any(w in n for w in STRIKE):
        return "strike"
    return "loop" if loop else "strike"

# (frequency Hz, damping) per joint and profile: torso firm, arms / head looser = overlap
TUNE = {
    "strike": {"RootJoint": (7.0, 0.75), "Neck": (5.0, 0.55), "Right Shoulder": (6.0, 0.55), "Left Shoulder": (6.0, 0.55),
               "Right Hip": (7.5, 0.8), "Left Hip": (7.5, 0.8)},
    "react":  {"RootJoint": (6.0, 0.6), "Neck": (4.5, 0.55), "Right Shoulder": (5.0, 0.55), "Left Shoulder": (5.0, 0.55),
               "Right Hip": (7.0, 0.7), "Left Hip": (7.0, 0.7)},
    "air":    {"RootJoint": (6.5, 0.7), "Neck": (5.0, 0.6), "Right Shoulder": (5.5, 0.6), "Left Shoulder": (5.5, 0.6),
               "Right Hip": (7.0, 0.75), "Left Hip": (7.0, 0.75)},
    "weapon": {j: (9.0, 0.95) for j in AT.ORDER},
    "loop":   {"RootJoint": (4.0, 0.9), "Neck": (3.5, 0.8), "Right Shoulder": (3.8, 0.8), "Left Shoulder": (3.8, 0.8),
               "Right Hip": (4.5, 0.9), "Left Hip": (4.5, 0.9)},
}

def logq(q):
    # rotation vector of a unit quaternion (shortest arc)
    if q.w < 0: q = Quaternion((-q.w, -q.x, -q.y, -q.z))
    v = Vector((q.x, q.y, q.z)); s = v.length
    if s < 1e-9: return Vector((0, 0, 0))
    return v * (2 * math.atan2(s, q.w) / s)

def expq(r):
    a = r.length
    if a < 1e-9: return Quaternion((1, 0, 0, 0))
    return Quaternion(r / a, a)

def variant(prof, kind):
    base = TUNE[prof]
    if kind == "base":
        return base
    if kind == "damped":
        return {j: (f, min(0.95, z + 0.2)) for j, (f, z) in base.items()}
    return {j: (f * 0.8, min(0.95, z + 0.1)) for j, (f, z) in base.items()}   # "soft"

def polish(clip, prof, tune=None):
    tune = tune or TUNE[prof]
    L = max(k["t"] for k in clip["keys"])
    loop = clip["loop"]
    poses = sorted({p for k in clip["keys"] for p in k["p"] if k["p"][p].get("w", 1) > 0 and p in AT.JOINT_OF})
    joints = [AT.JOINT_OF[p] for p in poses]
    H = 240.0
    nsim = max(2, int(round(L * H)))
    dt = L / nsim
    src = dict(clip, loop=loop)
    table = [AT.eval_clip(src, i * dt) for i in range(nsim + 1)]     # the original, sampled once at 240 Hz
    def orig_i(i):
        i = i % nsim if loop else min(max(i, 0), nsim)
        return table[i]
    def orig(t):
        return AT.eval_clip(src, t)
    out_rot = {j: [None] * (nsim + 1) for j in joints}
    out_pos = {j: [None] * (nsim + 1) for j in joints}
    for j in joints:
        f, z = tune.get(j, (6.0, 0.7))
        w = TAU * f
        lag = 2 * z / w                       # ramp lag of the spring -> feed the input that much early
        lead = int(round(lag / dt))
        q_ref = orig_i(0)[j].to_quaternion()
        q_ref_inv = q_ref.inverted()
        prev_r = None
        x = v = None
        xp = vp = None
        cycles = 3 if loop else 1
        start = -nsim * (cycles - 1)
        for i in range(start, nsim + 1):
            T = orig_i(i + lead)[j]
            q = q_ref_inv @ T.to_quaternion()
            r = logq(q)
            if prev_r is not None and (r - prev_r).length > math.pi and r.length > 1e-6:
                # past half a turn the shortest arc flips side: keep the rotation vector continuous
                alt = r - r.normalized() * (2 * math.pi)
                if (alt - prev_r).length < (r - prev_r).length:
                    r = alt
            prev_r = r
            p = T.translation.copy()
            if x is None:
                x, v = r.copy(), Vector((0, 0, 0)); xp, vp = p.copy(), Vector((0, 0, 0))
            a = (r - x) * (w * w) - v * (2 * z * w)
            v = v + a * dt; x = x + v * dt
            ap = (p - xp) * (w * w) - vp * (2 * z * w)
            vp = vp + ap * dt; xp = xp + vp * dt
            if i >= 0:
                out_rot[j][i] = q_ref @ expq(x)
                out_pos[j][i] = xp.copy()
    # one-shots: ease back onto the original over the last 0.1 s so the end pose is exact
    n30 = max(2, int(round(L * 30)))
    frames = []
    for k in range(n30 + 1):
        t = L * k / n30
        i = min(nsim, int(round(t / dt)))
        T0 = orig(t)
        T = {}
        b = 0.0
        if not loop:
            tail = 0.1
            if t > L - tail:
                s = (t - (L - tail)) / tail
                b = s * s * (3 - 2 * s)
            if t < 0.02:
                b = 1.0
        for j in joints:
            q = out_rot[j][i].slerp(T0[j].to_quaternion(), b) if b > 0 else out_rot[j][i]
            m = q.to_matrix().to_4x4()
            m.translation = out_pos[j][i].lerp(T0[j].translation, b) if b > 0 else out_pos[j][i]
            T[j] = m
        frames.append((t, T))
    return frames, poses

def speed_stats(frames, poses):
    sp = []
    for (t0, A), (t1, B) in zip(frames, frames[1:]):
        tot = 0
        for p in poses:
            j = AT.JOINT_OF[p]
            tot += A[j].to_quaternion().rotation_difference(B[j].to_quaternion()).angle / (t1 - t0) * 180 / math.pi
        sp.append(tot)
    pk = max(sp) if sp else 0
    pop = max((abs(b - a) for a, b in zip(sp, sp[1:])), default=0) / pk * 100 if pk else 0
    return round(pk), round(pop)

t0 = time.time()
log = {"clips": {}}
done = {}
try:
    for clip in data:
        key = clip["key"]
        if key in REBUILT or key in SKIP or len(clip["keys"]) < 3:
            continue
        if FILTER != "all" and FILTER.lower() not in key.lower():
            continue
        prof = profile(key, clip["loop"])
        if "Shoot" in key:
            continue                          # recoil is meant to snap: leave the shots alone
        L = max(k["t"] for k in clip["keys"])
        best = None
        for kind in (("base",) if prof == "loop" else ("base", "damped", "soft")):
            frames, poses = polish(clip, prof, variant(prof, kind))
            orig_frames = [(t, AT.eval_clip(clip, t)) for t, _ in frames]
            dev = 0
            for (t, A), (_, B) in zip(frames, orig_frames):
                for p in poses:
                    j = AT.JOINT_OF[p]
                    dev = max(dev, A[j].to_quaternion().rotation_difference(B[j].to_quaternion()).angle * 180 / math.pi)
            before, after = speed_stats(orig_frames, poses), speed_stats(frames, poses)
            ok = after[0] <= before[0] * 1.08 and dev <= 15
            score = after[1] + (0 if ok else 1000)
            if best is None or score < best[0]:
                best = (score, kind, frames, poses, dev, before, after)
        score, kind, frames, poses, dev, before, after = best
        # keep the original unless the pass clearly helps: pops down by 4+ points or peaks down 10%+
        keep = score >= 1000 or (after[1] > before[1] - 4 and after[0] > before[0] * 0.9)
        keys = []
        wts = {}
        for k in clip["keys"]:
            for p, pd in k["p"].items():
                wts[p] = pd.get("w", 1)
        for idx, (t, T) in enumerate(frames):
            pd = {p: {"c": AT.cf_comps(T[AT.JOINT_OF[p]]), "w": wts.get(p, 1), "es": "Linear", "ed": "In"} for p in poses}
            keys.append({"t": round(t, 5), "p": pd})
        # keep any markers on the nearest new key
        for k in clip["keys"]:
            for m in k.get("m", []):
                nm, val = m.split("=", 1)
                best = min(range(len(keys)), key=lambda i: abs(keys[i]["t"] - k["t"]))
                keys[best].setdefault("m", []).append({"name": nm, "value": val})
        out = {"folder": clip["folder"], "name": clip["name"], "priority": clip["priority"], "loop": clip["loop"], "keys": keys}
        fn = os.path.join(OUT, "%s__%s.json" % (clip["folder"], clip["name"]))
        if keep:
            if os.path.exists(fn): os.remove(fn)
        else:
            json.dump(out, open(fn, "w", encoding="utf-8"))
        log["clips"][key] = {"profile": prof, "variant": kind, "kept_original": keep, "len": L, "keys": len(keys),
                             "peak_before": before[0], "peak_after": after[0],
                             "pop_before": before[1], "pop_after": after[1], "max_dev_deg": round(dev, 1)}
        if not keep:
            done[key] = (clip, frames)
    log["ok"] = True
except Exception as e:
    log["ok"] = False; log["error"] = str(e); log["tb"] = traceback.format_exc()

if REEL and done:
    try:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        sc = bpy.context.scene
        arm_new, parts_new = AT.build_rig("NEW", AT.NOOB, offset=(2.6, 0, 0))
        arm_old, parts_old = AT.build_rig("OLD", AT.GREY, offset=(-2.6, 0, 0))
        sc.render.engine = 'BLENDER_WORKBENCH'
        shd = sc.display.shading; shd.light = 'STUDIO'; shd.color_type = 'OBJECT'; shd.show_shadows = True; shd.show_cavity = True
        w = bpy.data.worlds.new("W"); sc.world = w; w.color = (0.035, 0.037, 0.045)
        sc.render.resolution_x, sc.render.resolution_y = 1280, 720
        import bmesh
        me = bpy.data.meshes.new("G"); bm = bmesh.new()
        res = bmesh.ops.create_cube(bm, size=1.0)
        for v in res["verts"]: v.co = Vector((v.co.x * 40, v.co.y * 0.2 - 0.1, v.co.z * 40))
        bm.to_mesh(me); bm.free()
        g = bpy.data.objects.new("Ground", me); sc.collection.objects.link(g)
        g.matrix_world = AT.M4 @ Matrix.Identity(4); g.color = (0.10, 0.105, 0.12, 1)
        def cam(name, pos, tgt, lens=40):
            cd = bpy.data.cameras.new(name); c = bpy.data.objects.new(name, cd); sc.collection.objects.link(c)
            p = AT.M3 @ Vector(pos); t = AT.M3 @ Vector(tgt); c.location = p
            c.rotation_euler = (t - p).to_track_quat('-Z', 'Y').to_euler(); cd.lens = lens; return c
        c34 = cam("C34", (9.5, 5.0, -10.5), (0, 2.4, 0))
        cside = cam("CSide", (16, 3.2, -1.0), (0, 2.6, 0), 45)
        plan, f = [], 1
        for key, (clip, frames) in done.items():
            L = max(k["t"] for k in clip["keys"])
            reps = max(1, int(math.ceil(1.6 / L)))
            for cm, spd in ((c34, 1.0), (cside, 0.5)):
                nf = int(math.ceil(L * reps / spd * 30)) + 8
                plan.append((f, f + nf - 1, key, cm, spd)); m = sc.timeline_markers.new("m%d" % f, frame=f); m.camera = cm
                f += nf
        sc.frame_start, sc.frame_end = 1, f - 1
        r = sc.render; r.use_stamp = True
        for attr in dir(r):
            if attr.startswith("use_stamp_"):
                try: setattr(r, attr, False)
                except Exception: pass
        r.use_stamp_note = True; r.stamp_font_size = 22; r.stamp_background = (0, 0, 0, 0.55)
        def sample(frames, t):
            ts = [x[0] for x in frames]
            if t >= ts[-1]: return frames[-1][1]
            i = max(0, min(len(ts) - 2, int(t / ts[-1] * (len(ts) - 1))))
            while ts[i + 1] < t: i += 1
            while ts[i] > t and i > 0: i -= 1
            a = (t - ts[i]) / (ts[i + 1] - ts[i])
            A, B = frames[i][1], frames[i + 1][1]
            T = {}
            for j in A:
                m = A[j].to_quaternion().slerp(B[j].to_quaternion(), a).to_matrix().to_4x4()
                m.translation = A[j].translation.lerp(B[j].translation, a); T[j] = m
            return T
        def pose_at(scene, *_):
            fr = scene.frame_current
            seg = plan[-1]
            for s in plan:
                if s[0] <= fr <= s[1]: seg = s; break
            key = seg[2]; clip, frames = done[key]
            L = max(k["t"] for k in clip["keys"])
            t = (fr - seg[0]) / 30.0 * seg[4]
            t = t % L if clip["loop"] else min(t % (L + 0.25), L)
            AT.apply_pose(arm_new, {j: m for j, m in sample(frames, t).items()})
            AT.apply_pose(arm_old, AT.eval_clip(clip if clip["loop"] else dict(clip, loop=False), t))
            st = log["clips"][key]
            scene.render.stamp_note_text = "%s  |  grey = old, colour = new  |  peak %d -> %d deg/s, pop %d%% -> %d%%  |  %s" % (
                key, st["peak_before"], st["peak_after"], st["pop_before"], st["pop_after"],
                "3/4, real time" if seg[4] == 1 else "side, half speed")
        bpy.app.handlers.frame_change_pre.append(pose_at)
        r.filepath = os.path.join(CAP, REEL + "_")
        try: r.image_settings.media_type = 'VIDEO'
        except Exception: pass
        r.image_settings.file_format = 'FFMPEG'; r.ffmpeg.format = 'MPEG4'; r.ffmpeg.codec = 'H264'
        try: r.ffmpeg.constant_rate_factor = 'HIGH'
        except Exception: pass
        bpy.ops.render.render(animation=True)
        log["reel"] = [x for x in os.listdir(CAP) if x.startswith(REEL + "_")]
    except Exception as e:
        log["reel_error"] = str(e); log["reel_tb"] = traceback.format_exc()
log["elapsed"] = round(time.time() - t0, 1)
json.dump(log, open(os.path.join(HERE, "polish_log.json"), "w"), indent=1)
print("POLISH_DONE")
