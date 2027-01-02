# town_pack.py - all pieces of the new Ward in three FBX files (fewer uploads). blender -b --factory-startup -P town_pack.py
import os, sys, json
HERE = os.path.dirname(os.path.abspath(__file__))
exec(compile(open(os.path.join(HERE, "town_kit.py"), encoding="utf-8").read().split('if __name__ == "__main__":')[0], "town_kit.py", "exec"), globals())
WK["PIECES"] = PIECES
P2 = [n for n in PIECES if n.startswith("TK_") and n not in ("TK_Stump", "TK_StairM")]; cut = P2.index("TK_RoadA")
PACKS = {"TOWN_SW": ["TK_Boat", "TK_PlaneNose", "TK_PlaneTail", "TK_PlaneWing"], "TOWN_GL": ["TK_RimWin", "TK_RimWinB", "TK_RimShop", "TK_RimBalcony", "TK_RimDoor", "TK_Shards"], "TOWN_ST": ["TK_Stair", "TK_StairM", "TK_RoofBox"], "TOWN_M": ["TK_StairM"], "TOWN_A": P2[:cut], "TOWN_B": P2[cut:], "TOWN_F": [n for n in PIECES if n.startswith("TF_")], "TOWN_C": ["TC_Turret", "TC_Wall", "TC_Gate"], "TOWN_K": ["TC_Keep"], "TOWN_KB": ["TC_Base"], "TOWN_D": [n for n in PIECES if n.startswith("TD_")] + ["TK_Stump"], "TOWN_S": [n for n in PIECES if n.startswith("TS_")]}
want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(PACKS)
for pk in want:
    WK["clear_scene"](); objs = []; first = True; data = {}
    for nm in PACKS[pk]:
        k = PIECES[nm]()
        for g in list(k.groups):
            if len(k.groups[g].faces) == 0: k.groups.pop(g)
        o, tris = WK["build_objects"](k)
        for x in o:
            if "_Mark" in x.name:
                if first: x.name = "PACK_" + x.name.split("_")[-1]; objs.append(x)
                else: bpy.data.objects.remove(x, do_unlink=True)
            else: objs.append(x)
        first = False; data[nm] = {"colliders": k.colliders, "anchors": k.anchors, "groups": tris}
    class Q: name = pk
    path = WK["export"](Q, objs); json.dump(data, open(os.path.join(WK["MAN"], pk + ".json"), "w")); print("PACK", pk, len(objs), os.path.getsize(path) // 1024, "kb", sum(sum(d["groups"].values()) for d in data.values()), "tris", [o.name for o in objs if ".00" in o.name][:5])
