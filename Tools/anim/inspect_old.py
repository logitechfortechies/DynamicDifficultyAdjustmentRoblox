# inspect_old.py - summarize old clips: per joint mean rotation (deg) and swing range (Dec 15 2026)
import json, math, sys
sys.path.insert(0, r"C:\Users\ACER\Documents\TheLastNoobian\Tools\anim")
data = json.load(open(r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Animations\src\clips_old.json"))

def euler(c):
    # XYZ euler (blender convention R = Rz Ry Rx) from a 3x3 given as rows
    r00, r01, r02, r10, r11, r12, r20, r21, r22 = c[3:]
    y = math.asin(max(-1, min(1, -r20)))
    x = math.atan2(r21, r22)
    z = math.atan2(r10, r00)
    return [math.degrees(x), math.degrees(y), math.degrees(z)], c[:3]

names = sys.argv[1:] or [c["name"] for c in data]
for c in data:
    if c["name"] not in names:
        continue
    keys = c["keys"]
    L = max(k["t"] for k in keys)
    out = []
    for pose in ("Torso", "Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg"):
        vals = [euler(k["p"][pose]["c"]) for k in keys if pose in k["p"]]
        if not vals:
            continue
        rot = list(zip(*[v[0] for v in vals]))
        pos = list(zip(*[v[1] for v in vals]))
        mean = [sum(a) / len(a) for a in rot]
        rng = [max(a) - min(a) for a in rot]
        pm = [sum(a) / len(a) for a in pos]
        pr = [max(a) - min(a) for a in pos]
        out.append("%-9s rot mean (%6.1f %6.1f %6.1f) range (%5.1f %5.1f %5.1f) pos mean (%5.2f %5.2f %5.2f) range (%4.2f %4.2f %4.2f)" % (
            pose, *mean, *rng, *pm, *pr))
    print("== %s  L=%.2f keys=%d prio=%s" % (c["name"], L, len(keys), c["priority"]))
    print("\n".join(out))
