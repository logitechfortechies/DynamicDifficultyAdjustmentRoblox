# bgskin.py - build / bake one weapon skin (skin3.SKINS) in a background Blender (Dec 19 2026)
#   blender -b --factory-startup --python bgskin.py -- <skin id> <geo|finish> [size]
# geo:    the v3 gun with the skin finishes, 3 Cycles previews -> preview\<CNAME>_geo_<skin>_<view>.png
# finish: bevel, atlas, 2K PBR bake, FBX -> Assets\Skins\<skin>\ (tex\<CNAME>_*.png), previews, .blend,
#         then a UV check against the base gun's FBX (Weapons_v3\<gun>.fbx): uv_match = true means the skin can
#         use the base gun's mesh asset with its own four maps.
import bpy, sys, os, json, time, traceback, importlib
SRC = os.path.dirname(os.path.abspath(__file__))
if SRC not in sys.path: sys.path.insert(0, SRC)
argv = sys.argv[sys.argv.index("--") + 1:]
skin, mode = argv[0], argv[1]
size = int(argv[2]) if len(argv) > 2 else 2048
ROOT3 = os.path.dirname(SRC)
ASSETS = os.path.dirname(ROOT3)
OUTD = os.path.join(ROOT3, "preview")
CNAMES = {"magnum3": "Magnum"}
res = {"skin": skin, "mode": mode}
t0 = time.time()


def uv_check(cname, fbx_name):
    import numpy as np
    base = os.path.join(ROOT3, fbx_name)
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=base)
    imported = [o for o in bpy.data.objects if o not in before]
    mine = {o.name: o for o in bpy.data.collections[cname].objects if o.type == 'MESH'}
    out, ok = {}, True
    for o in imported:
        if o.type != 'MESH': continue
        nm = o.name.split(".")[0]
        if nm.endswith(("_Handle", "_End")) or "_At" in nm: continue
        s = mine.get(nm)
        if s is None: out[nm] = "missing in skin"; ok = False; continue
        a, b = o.data, s.data
        if len(a.loops) != len(b.loops) or len(a.polygons) != len(b.polygons):
            out[nm] = "topology %d/%d loops" % (len(a.loops), len(b.loops)); ok = False; continue
        ua = np.empty(len(a.loops) * 2, dtype=np.float32); ub = np.empty(len(b.loops) * 2, dtype=np.float32)
        a.uv_layers.active.data.foreach_get("uv", ua); b.uv_layers.active.data.foreach_get("uv", ub)
        d = float(np.abs(ua - ub).max()) if len(ua) else 0.0
        out[nm] = round(d, 6)
        if d > 1e-4: ok = False
    for o in imported: bpy.data.objects.remove(o, do_unlink=True)
    return ok, out


try:
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    import env3, run3, skin3
    G = env3.load()
    spec = skin3.SKINS[skin]
    m = importlib.import_module(spec["mod"])
    wrapped = skin3.wrap(G["M"], spec["map"])
    G["M"] = wrapped
    if isinstance(G.get("H"), dict): G["H"]["M"] = wrapped     # the shape helpers (hq_tools) look M up here
    finish = (mode == "finish")
    sub = os.path.join("Skins", skin)
    info = m.build(G, finish=finish, bake=finish, size=size, sub=sub)
    res["info"] = info
    cname = getattr(m, "CNAME", CNAMES.get(spec["mod"], spec["mod"]))
    res["cname"] = cname
    res["renders"] = run3.render(cname, views=("right34", "left34", "side"), samples=48, res=(1400, 788),
                                 tag=("_" if finish else "_geo_") + skin)["paths"]
    bd = os.path.join(ASSETS, sub); os.makedirs(bd, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(bd, skin + (".blend" if finish else "_geo.blend")))
    if finish:
        fbx_name = os.path.basename(info["fbx"][0] if isinstance(info.get("fbx"), (list, tuple)) else str(info.get("fbx")))
        res["uv_match"], res["uv_detail"] = uv_check(cname, fbx_name)
    res["ok"] = True
except Exception:
    res["ok"] = False
    res["error"] = traceback.format_exc()
res["s"] = round(time.time() - t0, 1)
os.makedirs(OUTD, exist_ok=True)
open(os.path.join(OUTD, "skin_" + skin + "_" + mode + ".json"), "w").write(json.dumps(res, indent=1, default=str))
print("BGSKIN_RESULT", json.dumps(res, default=str)[:3000])
