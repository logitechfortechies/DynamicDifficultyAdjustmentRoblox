import bpy, sys, json, traceback
argv = sys.argv[sys.argv.index("--") + 1:]
src, func = argv[0], argv[1]
try:
    code = open(src, encoding="utf-8").read()
    G = {}; exec(code, G)
    r = G[func](finish=False)
    import bpy
    c = bpy.data.collections[argv[2]]
    rows = []
    for o in c.objects:
        if o.type != 'MESH': continue
        vs = [o.matrix_world @ v.co for v in o.data.vertices]
        if not vs: rows.append((o.name, 0, "EMPTY")); continue
        mn = [round(min(v[i] for v in vs), 3) for i in range(3)]; mx = [round(max(v[i] for v in vs), 3) for i in range(3)]
        rows.append((o.name, len(o.data.polygons), mn, mx))
    print("HQ_DEBUG", json.dumps({"result": r, "objects": rows}, default=str))
except Exception:
    print("HQ_DEBUG_ERR", traceback.format_exc())
