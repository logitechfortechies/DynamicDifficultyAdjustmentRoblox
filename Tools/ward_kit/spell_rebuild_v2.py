# spell_rebuild_v2.py - rebuild the 19 HQ spell models with the v2 materials and denser texture atlases (Dec 19 2026)
#   blender -b --factory-startup --python spell_rebuild_v2.py -- SK_Kiri SK_Onibi ...   (or ALL)
# Solid parts are re-unwrapped and baked to 1024 PBR sets. A spell whose solid surface is large gets 2-3 atlases
# (groups a/b/c, balanced by area) instead of one shared atlas, so big pieces (walls, ropes, rubble) keep detail.
# Glow / ofuda / seal parts are untouched (their meshes + textures are already in game).
# Output: Assets\Spells_HQ_v2\{fbx,tex,preview,manifest}. The FBX holds the solid parts only, same names as in game.
import bpy, bmesh, os, sys, json, math, time
WK = os.path.dirname(os.path.abspath(__file__))
if WK not in sys.path:
    sys.path.insert(0, WK)
import hq_spell_lib as H
import spell_kit_hq as K
import spell_kit_forbidden  # registers SK_Amaterasu / SK_Tsukuyomi
import spell_mats_v2 as MV
MV.install()
try:
    import spell_geo_v2  # optional geometry upgrades (overrides some K.SPELLS builders)
except Exception as e:
    print("geo_v2 not loaded:", e)

ROOT = os.path.join(os.path.dirname(os.path.dirname(WK)), "Assets", "Spells_HQ_v2")
D = {k: os.path.join(ROOT, k) for k in ("fbx", "tex", "preview", "manifest")}
for p in D.values():
    os.makedirs(p, exist_ok=True)
A_MAX = 55.0        # sq studs of surface per 1024 atlas before the spell gets another atlas
TEX = 1024


def area(o):
    return sum(p.area for p in o.data.polygons)


def groups_for(solids):
    tot = sum(area(o) for o in solids)
    k = max(1, min(3, math.ceil(tot / A_MAX)))
    k = min(k, len(solids))
    bins = [[[], 0.0] for _ in range(k)]
    for o in sorted(solids, key=area, reverse=True):
        b = min(bins, key=lambda x: x[1])
        b[0].append(o)
        b[1] += area(o)
    return [b[0] for b in bins if b[0]], tot


def unwrap(objs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
        while o.data.uv_layers:
            o.data.uv_layers.remove(o.data.uv_layers[0])
        o.data.uv_layers.new(name="UVMap")
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(58), island_margin=0.006, area_weight=0.0, correct_aspect=True, scale_to_bounds=False)
    bpy.ops.uv.select_all(action='SELECT')
    try:
        bpy.ops.uv.pack_islands(rotate=True, margin=0.0035, shape_method='CONCAVE')
    except Exception:
        try:
            bpy.ops.uv.pack_islands(rotate=True, margin=0.0035)
        except Exception as e:
            print("pack failed", e)
    bpy.ops.object.mode_set(mode='OBJECT')


def bake_group(piece, tag, objs):
    H.setup_cycles_optix(samples=24)
    scn = bpy.context.scene
    scn.render.bake.use_selected_to_active = False
    scn.render.bake.margin = 8
    scn.render.bake.use_clear = True
    mats = list({m for o in objs for m in o.data.materials if m and m.use_nodes})
    paths = {}

    def run(suffix, btype, cs, pf=None):
        img = bpy.data.images.new(f"{piece}_{tag}_{suffix}", width=TEX, height=TEX, alpha=False)
        img.colorspace_settings.name = cs
        temp = []
        for m in mats:
            nt = m.node_tree
            nd = nt.nodes.new("ShaderNodeTexImage")
            nd.image = img
            for x in nt.nodes:
                x.select = False
            nd.select = True
            nt.nodes.active = nd
            temp.append((nt, nd))
        bpy.ops.object.select_all(action='DESELECT')
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        if pf:
            bpy.ops.object.bake(type=btype, pass_filter=pf)
        else:
            bpy.ops.object.bake(type=btype)
        p = os.path.join(D["tex"], f"{piece}_{tag}_{suffix}.png")
        img.filepath_raw = p
        img.file_format = 'PNG'
        img.save()
        paths[suffix] = p
        for nt, nd in temp:
            nt.nodes.remove(nd)

    run("color", "DIFFUSE", "sRGB", {'COLOR'})
    run("normal", "NORMAL", "Non-Color")
    run("rough", "ROUGHNESS", "Non-Color")
    saved = []
    for m in mats:
        nt = m.node_tree
        out = next((n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL'), None)
        bsdf = next((n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'), None)
        if not out or not bsdf:
            continue
        em = nt.nodes.new("ShaderNodeEmission")
        mv = nt.nodes.get("METAL_VAL")
        if mv:
            nt.links.new(mv.outputs[0], em.inputs["Color"])
        else:
            v = bsdf.inputs["Metallic"].default_value
            em.inputs["Color"].default_value = (v, v, v, 1.0)
        old = out.inputs["Surface"].links[0].from_socket if out.inputs["Surface"].links else None
        nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
        saved.append((nt, out, old, em))
    run("metal", "EMIT", "Non-Color")
    for nt, out, old, em in saved:
        if old:
            nt.links.new(old, out.inputs["Surface"])
        nt.nodes.remove(em)
    return paths


def baked_material(piece, tag, paths):
    m = bpy.data.materials.new(f"{piece}_{tag}_PBR")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    b = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(b.outputs["BSDF"], out.inputs["Surface"])
    for suf, slot, cs in (("color", "Base Color", "sRGB"), ("rough", "Roughness", "Non-Color"), ("metal", "Metallic", "Non-Color")):
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(paths[suf], check_existing=False)
        t.image.colorspace_settings.name = cs
        nt.links.new(t.outputs["Color"], b.inputs[slot])
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = bpy.data.images.load(paths["normal"], check_existing=False)
    t.image.colorspace_settings.name = "Non-Color"
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(t.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
    return m


def export_fbx(piece, objs):
    p = os.path.join(D["fbx"], f"{piece}_v2.fbx")
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.fbx(filepath=p, use_selection=True, object_types={'MESH'}, apply_scale_options='FBX_SCALE_UNITS',
                             axis_forward='-Z', axis_up='Y', mesh_smooth_type='FACE', use_mesh_modifiers=True,
                             add_leaf_bones=False, bake_anim=False, path_mode='STRIP', embed_textures=False)
    return p


def build(piece):
    t0 = time.time()
    fn, cam_dir, dist_mult, _ = K.SPELLS[piece]
    H.clear_scene()
    fn()
    objs, meta = H.build_scene_objects(piece)
    solids = [o for o in objs if meta[o.name]["role"] == "solid" and not meta[o.name]["custom_uv"]]
    groups, tot = groups_for(solids)
    man = {"name": piece, "solid_area": round(tot, 1), "groups": {}, "parts": {}}
    tags = "abc"
    baked = []
    for i, grp in enumerate(groups):
        tag = tags[i]
        unwrap(grp)
        paths = bake_group(piece, tag, grp)
        baked.append((tag, grp, paths))
        man["groups"][tag] = {"parts": [o.name for o in grp], "area": round(sum(area(o) for o in grp), 1), "tex": paths}
    for tag, grp, paths in baked:
        m = baked_material(piece, tag, paths)
        for o in grp:
            o.data.materials.clear()
            o.data.materials.append(m)
            man["parts"][o.name] = {"group": tag, "mat": meta[o.name]["mat"], "tris": meta[o.name]["tris"], "area": round(area(o), 2)}
    for o in objs:
        if o.name not in man["parts"]:
            man["parts"][o.name] = {"group": None, "role": meta[o.name]["role"], "mat": meta[o.name]["mat"], "tris": meta[o.name]["tris"]}
    man["fbx"] = export_fbx(piece, solids) if solids else None
    old_prev = H.PREV_DIR if hasattr(H, "PREV_DIR") else None
    try:
        if old_prev:
            H.PREV_DIR = D["preview"]
        man["preview"] = H.render_cycles_preview(piece + "_v2", objs, cam_dir=cam_dir, dist_mult=dist_mult)
    finally:
        if old_prev:
            H.PREV_DIR = old_prev
    with open(os.path.join(D["manifest"], f"{piece}_v2.json"), "w", encoding="utf-8") as f:
        json.dump(man, f, indent=1)
    print(f"V2_BUILT {piece} groups={len(groups)} area={tot:.1f} solids={len(solids)} {time.time() - t0:.0f}s")


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if not argv or argv == ["ALL"]:
        argv = [k for k in K.SPELLS.keys() if k not in ("SK_Susanoo", "SK_Izanagi", "SK_Izanami")]
    for nm in argv:
        try:
            build(nm)
        except Exception as e:
            import traceback
            traceback.print_exc()
            print(f"V2_FAIL {nm} {e}")
    print("V2_DONE")
