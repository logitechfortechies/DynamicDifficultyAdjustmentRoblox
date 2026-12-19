import sys
HERE = r"C:\Users\ACER\Documents\TheLastNoobian\Tools\anim"
sys.path.insert(0, HERE)
import anim_tools as AT, gait2 as G2, gaits2 as GS
S = G2.calibrate()
OLD = AT.load_old()
folder, oldname, g = GS.CLIPS["Rifle Walk Forward"]
g = dict(g)
old = OLD[oldname]
print("g keys", {k: g[k] for k in ("use_old_base", "keep_torso", "keep_head", "arms") if k in g})
base = G2.base_from_old(old)
for p, v in base.items():
    print("BASE", p, [round(x, 1) for x in v["rot"]], [round(x, 2) for x in v["pos"]])
fr, rows = G2.build(g, S, g["frames"], old)
T0 = AT.eval_clip(old, 0)
for j in AT.ORDER:
    print("J", j, "old", [round(x, 1) for x in G2.euler_deg(T0[j])], "new", [round(x, 1) for x in G2.euler_deg(fr[0][j])])
