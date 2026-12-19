# audit_all.py - smoothness audit of every published clip (run in background Blender) (Dec 15 2026)
#   blender -b --factory-startup --python audit_all.py
# Per clip: keys/s, loop seam, peak joint speed, how often the motion stops dead mid-move
# (the per-key smoothstep "pose - stop - pose" look), velocity jumps at keys (pops), and
# how much of the body each clip drives. Writes Tools\anim\audit_all.json + prints a table.
import json, math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import anim_tools as AT
from mathutils import Matrix

data = json.load(open(os.path.join(AT.SRC, "clips_published.json"), encoding="utf-8"))
REBUILT = set()
for fn in os.listdir(os.path.join(AT.SRC, "new")):
    folder, name = fn[:-5].split("__", 1)
    REBUILT.add(("Player" if folder.startswith("Player") else "Weapon") + "/" + name)

def joint_rot(clip, pose, t):
    keys = [k for k in clip["keys"] if pose in k["p"]]
    if not keys:
        return None
    k1 = next((k for k in keys if k["t"] >= t), keys[-1])
    k0 = next((k for k in reversed(keys) if k["t"] <= t), keys[0])
    a = 0 if k1["t"] == k0["t"] else (t - k0["t"]) / (k1["t"] - k0["t"])
    q0 = AT.cf_from(k0["p"][pose]["c"]).to_quaternion()
    q1 = AT.cf_from(k1["p"][pose]["c"]).to_quaternion()
    if k0["p"][pose].get("es") == "Constant":
        a = 0
    return q0.slerp(q1, a)

rows = []
for c in data:
    keys = c["keys"]
    if len(keys) < 2:
        continue
    L = max(k["t"] for k in keys)
    poses = sorted({p for k in keys for p in k["p"] if k["p"][p].get("w", 1) > 0})
    dt = 1 / 120
    n = max(2, int(L / dt))
    speeds = []                       # total angular speed (deg/s) of all joints
    peak_joint = 0
    prev = {p: joint_rot(c, p, 0) for p in poses}
    for i in range(1, n + 1):
        t = L * i / n
        tot = 0
        for p in poses:
            q = joint_rot(c, p, t)
            if q is None or prev[p] is None:
                continue
            w = prev[p].rotation_difference(q).angle / (L / n) * 180 / math.pi
            tot += w
            peak_joint = max(peak_joint, w)
            prev[p] = q
        speeds.append(tot)
    pk = max(speeds) if speeds else 0
    # dead stops: the speed falls under 12% of the peak between two moving stretches
    stops, moving, low = 0, False, False
    for s in speeds:
        if s > 0.35 * pk:
            if low and moving:
                stops += 1
            moving, low = True, False
        elif s < 0.12 * pk and moving:
            low = True
    # pops: speed jumps from one key segment to the next (at keys) relative to peak
    kt = [k["t"] for k in keys]
    seg = []
    for a, b in zip(kt, kt[1:]):
        if b - a > 1e-6:
            tot = 0
            for p in poses:
                q0, q1 = joint_rot(c, p, a), joint_rot(c, p, b)
                if q0 and q1:
                    tot += q0.rotation_difference(q1).angle / (b - a) * 180 / math.pi
            seg.append(tot)
    jumps = [abs(y - x) for x, y in zip(seg, seg[1:])]
    pop = (max(jumps) / pk * 100) if (jumps and pk) else 0
    seam = 0
    if c["loop"]:
        for p in poses:
            q0, q1 = joint_rot(c, p, 0), joint_rot(c, p, L)
            if q0 and q1:
                seam = max(seam, q0.rotation_difference(q1).angle * 180 / math.pi)
    es = {}
    for k in keys:
        for pd in k["p"].values():
            es[pd.get("es")] = es.get(pd.get("es"), 0) + 1
    marks = sum(len(k.get("m", [])) for k in keys)
    short = {"Torso": "T", "Head": "H", "Right Arm": "RA", "Left Arm": "LA", "Right Leg": "RL", "Left Leg": "LL"}
    rows.append(dict(key=c["key"], rebuilt=c["key"] in REBUILT, len=round(L, 2), keys=len(keys),
                     kps=round((len(keys) - 1) / L, 1) if L else 0, loop=c["loop"], prio=c["priority"],
                     joints="".join(short.get(p, p[:2]) for p in poses), peak_joint=round(peak_joint),
                     stops=stops, stops_per_s=round(stops / L, 1) if L else 0, pop=round(pop), seam=round(seam, 1),
                     easing=es, markers=marks))
json.dump(rows, open(os.path.join(HERE, "audit_all.json"), "w"), indent=1)
print("AUDIT_DONE", len(rows))
