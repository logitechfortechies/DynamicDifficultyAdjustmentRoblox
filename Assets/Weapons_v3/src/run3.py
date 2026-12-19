# run3 - build / render helpers for the v3 guns inside the open Blender (Dec 16 2026)
#   import run3; run3.build("magnum3", finish=False)   # geometry
#   run3.render("Magnum", ["right34", "left34", "side"])
import bpy, sys, os, importlib, time
SRC = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.path.dirname(SRC), "preview")
if SRC not in sys.path: sys.path.insert(0, SRC)

def _mods():
    import env3, studio3
    importlib.reload(env3); importlib.reload(studio3)
    return env3, studio3

def build(name, finish=False, bake=False, size=2048):
    env3, _ = _mods()
    G = env3.load()
    m = importlib.import_module(name); importlib.reload(m)
    t0 = time.time()
    info = m.build(G, finish=finish, bake=bake, size=size)
    info["s"] = round(time.time() - t0, 1)
    return info

def render(cname, views=("right34", "left34", "side"), samples=96, res=(1600, 900), tag=""):
    _, studio3 = _mods()
    c = bpy.data.collections[cname]
    vis = [o for o in c.objects if o.type == 'MESH' and not o.name.endswith(("Handle", "End"))]
    hidden = []
    for o in bpy.context.scene.objects:
        if o.users_collection and o.users_collection[0].name == "Studio": continue
        if o not in vis and not o.hide_render: o.hide_render = True; hidden.append(o)
    ctr, size = studio3.setup(vis, res=res, samples=samples, gpu=True)
    try:
        prefs = bpy.context.preferences.addons['cycles'].preferences
        prefs.compute_device_type = 'OPTIX'; prefs.refresh_devices()
        for d in prefs.devices: d.use = (d.type == 'OPTIX')
    except Exception: pass
    os.makedirs(OUT, exist_ok=True)
    paths = []
    for v in views:
        p = os.path.join(OUT, "%s%s_%s.png" % (cname, tag, v))
        studio3.shot(p, ctr, size, studio3.VIEWS[v], ortho=(v == "side"))
        paths.append(p)
    for o in hidden: o.hide_render = False
    return {"paths": paths}
