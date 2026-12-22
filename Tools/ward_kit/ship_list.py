# ship_list.py: what has to be uploaded for the spell models, and the Studio table built from the ids
#   python ship_list.py list SK_A SK_B ...     prints the texture urls (json) for upload_image
#   python ship_list.py table                  writes SpellModelIds.lua from ids.json {"tex": {file: id}, "fbx": {name: id}}
import json, os, sys
ROOT = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Spells_Unknown"
IDS = os.path.join(ROOT, "manifest", "_ids_dec22b.json")
OUT = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\_sync\SpellModelIds.lua"
MAPS = ("color", "normal", "rough", "metal")


def flat(p):
    """a metalness map that is black everywhere is not worth an upload"""
    from PIL import Image
    return Image.open(p).convert("L").resize((64, 64)).getextrema()[1] < 10


def need(name):
    m = json.load(open(os.path.join(ROOT, "manifest", name + ".json"), encoding="utf-8"))
    out = {}
    for tag in m["groups"]:
        fs = []
        for k in MAPS:
            f = f"{name}_{tag}_{k}.png"
            p = os.path.join(ROOT, "tex", f)
            fs.append(f if os.path.exists(p) and not (k == "metal" and flat(p)) else None)
        out[tag] = fs
    return m, out


cmd = sys.argv[1]
if cmd == "list":
    urls = []
    for n in sys.argv[2:]:
        for fs in need(n)[1].values():
            urls += ["http://localhost:8765/Spells_Unknown/tex/" + f for f in fs if f]
    print(len(urls))
    print(json.dumps(urls))
elif cmd == "put":   # put tex|fbx  name=id ...
    ids = json.load(open(IDS)) if os.path.exists(IDS) else {"tex": {}, "fbx": {}}
    for a in sys.argv[3:]:
        k, v = a.split("=")
        ids[sys.argv[2]][k] = v
    json.dump(ids, open(IDS, "w"), indent=1)
    print({k: len(v) for k, v in ids.items()})
elif cmd == "table":
    ids = json.load(open(IDS))
    L = ["-- made by Tools\\ward_kit\\ship_list.py (Dec 22 2026): uploaded FBX + PBR ids of the spell models", "return {"]
    for name, fid in sorted(ids["fbx"].items()):
        m, nd = need(name)
        parts = {}
        for pn, p in m["parts"].items():
            b = pn.rsplit("_", 1)[0] if pn.rsplit("_", 1)[-1].isdigit() else pn
            parts[b] = p["group"]
        gs = ", ".join("%s = { %s }" % (t, ", ".join('"%s"' % ids["tex"][f] if f else '""' for f in fs)) for t, fs in nd.items())
        ps = ", ".join('["%s"] = "%s"' % kv for kv in parts.items())
        L.append("\t%s = { model = %s, parts = { %s }, groups = { %s } }," % (name, fid, ps, gs))
    L.append("}")
    open(OUT, "w", encoding="ascii").write("\n".join(L) + "\n")
    print("wrote", len(ids["fbx"]))
