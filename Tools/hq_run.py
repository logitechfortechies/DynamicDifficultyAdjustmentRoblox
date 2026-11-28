# hq_run.py - build + bake one HQ weapon in background Blender (Nov 16 2026)
#   blender -b Untitled.blend --python hq_run.py -- <builder_text_or_file> <func> [size] [--nosave] [--nobake]
# builder_text_or_file: a text block name inside the .blend (hq_guns) or a path to a .py on disk
# (which is also stored/updated as a text block of the same stem, so the .blend stays self-contained).
import bpy, sys, os, json, time, math, traceback
argv = sys.argv[sys.argv.index("--") + 1:]
src, func = argv[0], argv[1]
size = int(argv[2]) if len(argv) > 2 and argv[2].isdigit() else 2048
save = "--nosave" not in argv
bake = "--nobake" not in argv
ROOT = r"C:\Users\ACER\Documents\TheLastNoobian"
LOG = os.path.join(ROOT, "Tools", "hq_log.json")
t0 = time.time()

def log(**kw):
    kw["func"] = func; kw["elapsed"] = round(time.time() - t0, 1)
    open(LOG, "w").write(json.dumps(kw, indent=1, default=str))
    print("HQ_RESULT", json.dumps(kw, default=str))

try:
    if os.path.isfile(src):
        name = os.path.splitext(os.path.basename(src))[0]
        code = open(src, encoding="utf-8").read()
        t = bpy.data.texts.get(name) or bpy.data.texts.new(name)
        t.clear(); t.write(code)
    else:
        code = bpy.data.texts[src].as_string()
    G = {}
    exec(code, G)
    if func.startswith("preview:"):          # just render an existing collection
        info = {"preview_only": True}
        COLLS_ONLY = func.split(":", 1)[1]
    else:
        fn = G[func]
        info = fn(finish=True, bake=bake, size=size)
    # preview render of the finished collection (Cycles GPU, quick)
    cname = None
    for c in bpy.data.collections:
        if c.name in ("Marakov", "M4", "PumpShotgun", "USP", "Magnum", "Judge", "SMG", "HuntingRifle", "BowieKnife", "TacAxeHQ", "Crowbar") and c.name.lower() in func.lower().replace("_", "") + c.name.lower():
            pass
    # the builder's collection is the one that received new objects most recently: take it from info if given
    COLLS = {"build_marakov": "Marakov", "build_m4": "M4", "build_shotgun": "PumpShotgun", "build_knife": "BowieKnife",
             "build_tacaxe": "TacAxeHQ", "build_crowbar": "Crowbar", "build_usp": "USP", "build_magnum": "Magnum",
             "build_judge": "Judge", "build_smg": "SMG", "build_rifle": "HuntingRifle", "build_m4v2": "M4"}
    coll = bpy.data.collections.get(COLLS.get(func, "") if not func.startswith("preview:") else func.split(":", 1)[1])
    prev = None
    if coll is not None:
        sc = bpy.context.scene
        for lc in bpy.context.view_layer.layer_collection.children:
            for sub in [lc] + list(lc.children):
                sub.hide_viewport = False; sub.exclude = False
        for o in sc.objects: o.hide_render = (o.users_collection and o.users_collection[0] != coll)
        objs = [o for o in coll.objects if o.type == 'MESH' and not o.name.endswith(("_Handle", "_End"))]
        xs = [v for o in objs for v in [(o.matrix_world @ vv.co) for vv in o.data.vertices]]
        mn = [min(v[i] for v in xs) for i in range(3)]; mx = [max(v[i] for v in xs) for i in range(3)]
        ctr = [(mn[i] + mx[i]) / 2 for i in range(3)]; ext = max(mx[i] - mn[i] for i in range(3))
        cam_d = bpy.data.cameras.new("PrevCam"); cam = bpy.data.objects.new("PrevCam", cam_d); sc.collection.objects.link(cam)
        cam_d.type = 'ORTHO'; cam_d.ortho_scale = max(mx[1] - mn[1], (mx[2] - mn[2]) * 2.0) * 1.12
        cam.location = (ctr[0] - 10, ctr[1], ctr[2]); cam.rotation_euler = (math.radians(90), 0, math.radians(-90))
        sc.camera = cam
        sun = bpy.data.lights.new("PrevSun", 'SUN'); sun.energy = 3.0; sun.angle = math.radians(20)
        so = bpy.data.objects.new("PrevSun", sun); sc.collection.objects.link(so); so.rotation_euler = (math.radians(50), math.radians(-25), math.radians(-60))
        sc.world = sc.world or bpy.data.worlds.new("W")
        sc.world.use_nodes = True
        bg = sc.world.node_tree.nodes.get("Background")
        if bg: bg.inputs[0].default_value = (0.18, 0.19, 0.21, 1); bg.inputs[1].default_value = 1.0
        sc.render.engine = 'CYCLES'; sc.cycles.samples = 48; sc.cycles.use_denoising = True
        sc.render.resolution_x = 1600; sc.render.resolution_y = 800; sc.render.resolution_percentage = 100
        sc.render.film_transparent = False
        os.makedirs(os.path.join(ROOT, "Assets", "Weapons", "preview"), exist_ok=True)
        prev = os.path.join(ROOT, "Assets", "Weapons", "preview", coll.name + ".png")
        sc.render.filepath = prev
        bpy.ops.render.render(write_still=True)
        bpy.data.objects.remove(cam, do_unlink=True); bpy.data.objects.remove(so, do_unlink=True)
        for o in sc.objects: o.hide_render = False
    if save:
        bpy.ops.wm.save_mainfile()
    log(ok=True, info=info, preview=prev, coll=coll.name if coll else None, saved=save)
except Exception as e:
    log(ok=False, error=str(e), trace=traceback.format_exc())
