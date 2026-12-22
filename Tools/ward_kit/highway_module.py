# highway_module.py - turns manifest\HK_*.json into the source of ServerStorage.HighwayKit (Assets\_sync\HighwayKit.lua)
import json, glob, os
HERE = os.path.dirname(os.path.abspath(__file__))
IDS = dict(HK_ServiceArea=100819413454442, HK_GasStation=133087377747117, HK_Konbini=111873732361756, HK_Motel=92274446174486, HK_Clinic=108702535821319,
           HK_Checkpoint=115176302553223, HK_Warehouse=128933925424953, HK_Tunnel=85349848694236, HK_Helipad=90489170830553, HK_SoundWall=125515063141676,
           HK_Billboard=125283060778742, HK_TollGate=130051866678310, HK_GuardRail=122134236679291, HK_GuardRailBent=105464727820010, HK_Lamp=122962403660898,
           HK_Gantry=99049485163147, HK_Overpass=108321935688491, HK_Jersey=108054699404196, HK_Sedan=107135432226789, HK_Hatch=73329613973789,
           HK_Van=75976016134202, HK_BoxTruck=127010526629561, HK_Bus=111326483152916, HK_Shrine=112252367029392)


def f(x):
    s = "%.3f" % x
    s = s.rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


def arr(a): return "{" + ",".join(f(x) for x in a) + "}"


rows = []
for n, i in IDS.items():
    p = os.path.join(HERE, "manifest", n + ".json")
    m = json.load(open(p))
    ident = [1, 0, 0, 0, 1, 0, 0, 0, 1]
    cs = []
    for c in m["colliders"]:
        flat = all(abs(a - b) < 1e-4 for a, b in zip(c["r"], ident))
        cs.append("{" + arr(c["p"]) + "," + arr(c["s"]) + ("" if flat else "," + arr(c["r"])) + "}")
    an = []
    for a in m["anchors"]:
        t = ['kind="%s"' % a["kind"], "p=" + arr(a["p"]), "r=" + arr(a["r"]), "s=" + arr(a.get("s") or [1, 1, 1])]
        for k in ("tpl", "who", "text", "id"):
            if a.get(k): t.append('%s="%s"' % (k, a[k]))
        an.append("{" + ",".join(t) + "}")
    rows.append("\t%s = { id = %d,\n\t\tcolliders = {%s},\n\t\tanchors = {%s} }," % (n, i, ",".join(cs), ",".join(an)))
src = open(os.path.join(HERE, "HighwayKit.template.lua"), encoding="utf-8").read().replace("--@DATA@", "\n".join(rows))
out = os.path.join(HERE, "..", "..", "Assets", "_sync", "HighwayKit.lua")
open(out, "w", encoding="utf-8", newline="\n").write(src)
print(len(src), "bytes", len(IDS), "pieces")
