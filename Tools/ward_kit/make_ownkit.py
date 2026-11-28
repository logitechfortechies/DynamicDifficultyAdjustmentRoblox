# Generates ServerStorage.OwnKit (Lua) from ids.json + manifest/*.json + the kit colour table.
import json, os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__))
ids = json.load(open(os.path.join(HERE, "ids.json")))
def num(v): return ("%.3f" % v).rstrip("0").rstrip(".") if isinstance(v, float) else str(v)
def vec(a): return "{" + ", ".join(num(float(x)) for x in a) + "}"
data = []
for name in sorted(ids):
    m = json.load(open(os.path.join(HERE, "manifest", name + ".json")))
    cols = ", ".join("{p = %s, r = %s, s = %s}" % (vec(c["p"]), vec(c["r"]), vec(c["s"])) for c in m["colliders"])
    anc = []
    for a in m["anchors"]:
        extra = "".join(', %s = %s' % (k, json.dumps(v) if isinstance(v, str) else num(float(v))) for k, v in a.items() if k not in ("kind", "p", "r", "s"))
        anc.append('{kind = "%s", p = %s, r = %s, s = %s%s}' % (a["kind"], vec(a["p"]), vec(a["r"]), vec(a["s"]), extra))
    data.append('\t%s = { id = %d, colliders = { %s }, anchors = { %s } },' % (name, ids[name], cols, ", ".join(anc)))
open(os.path.join(HERE, "ownkit_data.lua"), "w").write("\n".join(data) + "\n")
print(len(data), "pieces")
