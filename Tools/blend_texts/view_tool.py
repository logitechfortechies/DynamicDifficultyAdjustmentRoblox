import bpy
def view(colls, axis='FRONT', shading='RANDOM'):
    names = set(colls)
    for lc in bpy.context.view_layer.layer_collection.children:
        lc.hide_viewport = False
        for sub in lc.children:
            sub.hide_viewport = sub.collection.name not in names
        if lc.collection.name not in ("TLN_Anomalies", "TLN_Weapons", "TLN_Props"):
            lc.hide_viewport = True
    win = bpy.context.window_manager.windows[0]
    area = next(a for a in win.screen.areas if a.type == 'VIEW_3D')
    region = next(r for r in area.regions if r.type == 'WINDOW')
    sp = area.spaces.active
    sp.shading.type = 'SOLID'
    sp.shading.color_type = shading
    sp.overlay.show_overlays = False
    bpy.ops.object.select_all(action='DESELECT')
    for n in names:
        for o in bpy.data.collections[n].objects: o.select_set(True)
    with bpy.context.temp_override(window=win, area=area, region=region):
        bpy.ops.view3d.view_axis(type=axis)
        bpy.ops.view3d.view_selected()
    bpy.ops.object.select_all(action='DESELECT')
