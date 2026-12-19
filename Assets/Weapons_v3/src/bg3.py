# bg3.py - build / bake one v3 gun in a background Blender, so Alex's open Blender session is never touched (Dec 18 2026)
#   blender -b --factory-startup --python bg3.py -- <module> <geo|finish> [size]
# geo:    geometry only + three Cycles preview renders -> preview\<Coll>_geo_<view>.png
# finish: bevel, one atlas, bake 2K PBR, FBX -> Weapons_v3\<Coll>.fbx + tex\, previews of the baked result,
#         .blend saved to Weapons_v3\blend\<Coll>.blend
# The result (ok / info / error) goes to preview\<module>_<mode>.json and stdout (BG3_RESULT ...).
import bpy, sys, os, json, time, traceback, importlib
SRC = os.path.dirname(os.path.abspath(__file__))
if SRC not in sys.path: sys.path.insert(0, SRC)
argv = sys.argv[sys.argv.index("--") + 1:]
mod, mode = argv[0], argv[1]
size = int(argv[2]) if len(argv) > 2 else 2048
ROOT3 = os.path.dirname(SRC)
OUTD = os.path.join(ROOT3, "preview")
os.makedirs(OUTD, exist_ok=True)
CNAMES = {"magnum3": "Magnum"}
res = {"mod": mod, "mode": mode}
t0 = time.time()
try:
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    import env3, run3
    G = env3.load()
    m = importlib.import_module(mod)
    finish = (mode == "finish")
    info = m.build(G, finish=finish, bake=finish, size=size)
    res["info"] = info
    cname = getattr(m, "CNAME", CNAMES.get(mod, mod))
    views = tuple(argv[3].split(",")) if len(argv) > 3 else ("right34", "left34", "side")
    res["renders"] = run3.render(cname, views=views, samples=40, res=(1400, 788), tag=("" if finish else "_geo"))["paths"]
    bd = os.path.join(ROOT3, "blend"); os.makedirs(bd, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(bd, cname + (".blend" if finish else "_geo.blend")))
    res["ok"] = True
except Exception:
    res["ok"] = False
    res["error"] = traceback.format_exc()
res["s"] = round(time.time() - t0, 1)
open(os.path.join(OUTD, mod + "_" + mode + ".json"), "w").write(json.dumps(res, indent=1, default=str))
print("BG3_RESULT", json.dumps(res, default=str)[:4000])
