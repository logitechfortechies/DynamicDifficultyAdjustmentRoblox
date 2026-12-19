import sys, os, math, json
HERE = r"C:\Users\ACER\Documents\TheLastNoobian\Tools\anim"
sys.path.insert(0, HERE)
import anim_tools as AT, gait2 as G2, gaits as GA, gaits2 as GS
S1 = AT.calibrate(); S2 = G2.calibrate()
g1 = dict(GA.GAITS["Walk Forward"]); g2 = dict(GS.CLIPS["Walk Forward"][2])
f1, r1 = AT.make_gait(g1, S1, samples=64)
f2, r2 = G2.build(g2, S2, 64)
out = []
for i in range(0, 64, 4):
    P1 = AT.fk(f1[i]); P2 = AT.fk(f2[i])
    out.append("%2d bob %.3f %.3f | L %.1f %.1f | R %.1f %.1f | lat L %.2f %.2f | footL y %.3f %.3f x %.3f %.3f z %.3f %.3f" % (
        i, r1[i]["bob"], r2[i]["bob"],
        AT.leg_angle(P1, "Left Leg") / AT.D2R, AT.leg_angle(P2, "Left Leg") / AT.D2R,
        AT.leg_angle(P1, "Right Leg") / AT.D2R, AT.leg_angle(P2, "Right Leg") / AT.D2R,
        G2.leg_lat(P1, "Left Leg") / AT.D2R, G2.leg_lat(P2, "Left Leg") / AT.D2R,
        AT.foot_low(P1, "Left Leg")[0], AT.foot_low(P2, "Left Leg")[0],
        AT.foot_low(P1, "Left Leg")[1].x, AT.foot_low(P2, "Left Leg")[1].x,
        AT.foot_low(P1, "Left Leg")[1].z, AT.foot_low(P2, "Left Leg")[1].z))
print("DBG\n" + "\n".join(out))
print("M1", AT.metrics(f1[::4], 13, g1["D"]), "M2", G2.metrics(f2[::4], 13, g2["D"], 0))
