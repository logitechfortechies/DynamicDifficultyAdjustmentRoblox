# blender -b --factory-startup --python inspect_fbx_uv.py -- <fbx>  : per-object tris, UV layers, UV bounds and UV area
import bpy, sys, json
argv = sys.argv[sys.argv.index("--") + 1:]
for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
bpy.ops.import_scene.fbx(filepath=argv[0])
out = {}
for o in bpy.data.objects:
    if o.type != 'MESH': continue
    me = o.data
    info = {"tris": sum(len(p.vertices) - 2 for p in me.polygons), "uv_layers": [l.name for l in me.uv_layers],
            "mats": [m.name if m else None for m in me.materials]}
    if me.uv_layers:
        uv = me.uv_layers.active.data
        us = [d.uv.x for d in uv]; vs = [d.uv.y for d in uv]
        info["u"] = [round(min(us), 3), round(max(us), 3)]; info["v"] = [round(min(vs), 3), round(max(vs), 3)]
        area = 0.0
        for p in me.polygons:
            pts = [uv[i].uv for i in p.loop_indices]
            for k in range(1, len(pts) - 1):
                a, b, c = pts[0], pts[k], pts[k + 1]
                area += abs((b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y)) / 2
        info["uv_area"] = round(area, 4)
    out[o.name] = info
print("UVINFO " + json.dumps(out))
