# solbg - build / bake one army's uniform in a background Blender: -- <army> <geo|finish> [size] [hide options, comma list]
import bpy, sys, os, json, time, traceback
SRC = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, SRC)
argv = sys.argv[sys.argv.index("--") + 1:]; army, mode = argv[0], argv[1]; size = int(argv[2]) if len(argv) > 2 else 2048; hide = argv[3].split(",") if len(argv) > 3 and argv[3] else []
ROOT3 = os.path.dirname(SRC); OUTD = os.path.join(ROOT3, "preview"); res = {"army": army, "mode": mode}; t0 = time.time()
try:
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    import env3, studio3, soldier
    G = env3.load(); fin = mode == "finish"; res["info"] = soldier.build(G, army, fin, fin, size); c = bpy.data.collections["Sol" + army]
    if fin:
        bd = os.path.join(ROOT3, "blend"); os.makedirs(bd, exist_ok=True); bpy.ops.wm.save_as_mainfile(filepath=os.path.join(bd, "Sol" + army + ".blend"))
    soldier.mannequin(G, soldier.CAMO[army][2][1])
    for o in c.objects: o.hide_render = any(("_" + h) in o.name for h in hide)
    vis = [o for o in c.objects if not o.hide_render]
    try:
        p = bpy.context.preferences.addons['cycles'].preferences; p.compute_device_type = 'OPTIX'; p.refresh_devices()
        for d in p.devices: d.use = (d.type == 'OPTIX')
    except Exception: pass
    ctr, sz = studio3.setup(vis, res=(620, 940), samples=40, gpu=True); res["renders"] = []
    for nm, v in (("front", (0.55, 1.0, 0.16)), ("back", (-0.65, -1.0, 0.24))):
        f = os.path.join(OUTD, "Sol%s_%s_%s.png" % (army, mode, nm)); studio3.shot(f, ctr, sz, v, lens=70, dist=1.42); res["renders"].append(f)
    res["ok"] = True
except Exception: res["ok"] = False; res["error"] = traceback.format_exc()
res["s"] = round(time.time() - t0, 1); open(os.path.join(OUTD, "Sol%s_%s.json" % (army, mode)), "w").write(json.dumps(res, indent=1, default=str)); print("SOL_RESULT", res["ok"], res["s"])
