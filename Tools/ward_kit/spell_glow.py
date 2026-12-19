# spell_glow.py - give a spell's "glow" meshes real textures instead of flat Neon (Dec 19 2026)
#   blender -b --factory-startup --python spell_glow.py -- SK_Kiri [size]
# The HQ spell kit only baked the solid parts; its glow parts (flame / mist ribbons, cores, eyes, runes) were
# exported with no UVs and became plain Neon in Roblox. This rebuilds the spell with its own builder, keeps the
# same glow meshes (same names and geometry as the in-game parts), unwraps them into one atlas and bakes:
#   <piece>_glow_color.png : the glow material's colour (two-tone noise + wisp streaks)
#   <piece>_glow_emit.png  : a greyscale emissive mask (streaky, brighter cores, soft dark gaps)
# and exports Assets\Spells_HQ\glow\<piece>_glow.fbx (glow meshes only) + manifest\<piece>_glow.json with each
# part's emissive tint. In Roblox: SurfaceAppearance ColorMap + EmissiveMaskContent + EmissiveTint, no Neon.
import bpy, sys, os, json, math
WK = os.path.dirname(os.path.abspath(__file__))
if WK not in sys.path: sys.path.insert(0, WK)
import hq_spell_lib as H
import spell_kit_hq as K
import spell_kit_forbidden  # registers SK_Amaterasu / SK_Tsukuyomi in K.SPELLS

argv = sys.argv[sys.argv.index("--") + 1:]
piece = argv[0]
size = int(argv[1]) if len(argv) > 1 else 1024
GLOW_DIR = os.path.join(H.HQ_ROOT, "glow"); os.makedirs(GLOW_DIR, exist_ok=True)
res = {"piece": piece}

H.clear_scene()
K.SPELLS[piece][0]()
objs, meta = H.build_scene_objects(piece)
glow = [o for o in objs if meta[o.name]["role"] == "glow"]
res["glow_parts"] = [o.name for o in glow]
if not glow:
    print("GLOW_RESULT " + json.dumps(dict(res, ok=True, note="no glow parts")))
    sys.exit(0)

# ---- per-part emissive tint / strength from the kit's glow materials
tints = {}
for o in glow:
    m = o.data.materials[0]
    b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    c = b.inputs["Emission Color"].default_value
    tints[o.name] = {"tint": [round(c[0], 4), round(c[1], 4), round(c[2], 4)],
                     "kit_strength": round(b.inputs["Emission Strength"].default_value, 3), "mat": meta[o.name]["mat"]}

# ---- UV atlas over the glow parts only
bpy.ops.object.select_all(action='DESELECT')
for o in glow:
    o.select_set(True)
    if not o.data.uv_layers: o.data.uv_layers.new(name="UVMap")
bpy.context.view_layer.objects.active = glow[0]
bpy.ops.object.mode_set(mode='EDIT')
bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=0.01, area_weight=0.0, correct_aspect=True, scale_to_bounds=False)
bpy.ops.uv.pack_islands(margin=0.006)
bpy.ops.object.mode_set(mode='OBJECT')

# ---- wisp mask node group added to every glow material: streaky bands + noise, 0.25..1
def add_mask(nt):
    N, L = nt.nodes, nt.links
    tc = N.new("ShaderNodeTexCoord")
    # warped coordinates so the wisps flow instead of forming regular stripes
    wn = N.new("ShaderNodeTexNoise"); wn.inputs["Scale"].default_value = 1.3; wn.inputs["Detail"].default_value = 3.0
    L.new(tc.outputs["Object"], wn.inputs["Vector"])
    wa = N.new("ShaderNodeVectorMath"); wa.operation = 'MULTIPLY_ADD'
    L.new(wn.outputs["Color"], wa.inputs[0]); wa.inputs[1].default_value = (0.9, 0.9, 0.9)
    L.new(tc.outputs["Object"], wa.inputs[2])
    wv = N.new("ShaderNodeTexWave"); wv.wave_type = 'BANDS'; wv.bands_direction = 'Z'
    wv.inputs["Scale"].default_value = 1.1; wv.inputs["Distortion"].default_value = 16.0
    wv.inputs["Detail"].default_value = 6.0; wv.inputs["Detail Scale"].default_value = 2.2
    if "Detail Roughness" in wv.inputs: wv.inputs["Detail Roughness"].default_value = 0.65
    L.new(wa.outputs[0], wv.inputs["Vector"])
    nz = N.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = 4.5; nz.inputs["Detail"].default_value = 8.0
    nz.inputs["Roughness"].default_value = 0.62
    L.new(wa.outputs[0], nz.inputs["Vector"])
    mx = N.new("ShaderNodeMath"); mx.operation = 'MULTIPLY'
    L.new(wv.outputs["Fac"], mx.inputs[0]); L.new(nz.outputs["Fac"], mx.inputs[1])
    mr = N.new("ShaderNodeMapRange")
    mr.inputs["From Min"].default_value = 0.05; mr.inputs["From Max"].default_value = 0.48
    mr.inputs["To Min"].default_value = 0.25; mr.inputs["To Max"].default_value = 1.0
    L.new(mx.outputs[0], mr.inputs["Value"])
    return mr.outputs["Result"]

H.setup_cycles_optix(samples=12)
sc = bpy.context.scene
sc.render.bake.use_selected_to_active = False; sc.render.bake.margin = 6; sc.render.bake.use_clear = True
mats = list({o.data.materials[0] for o in glow})
masks = {m: add_mask(m.node_tree) for m in mats}

def bake(suffix, btype, cs, pass_filter=None):
    img = bpy.data.images.new(f"{piece}_glow_{suffix}", size, size, alpha=False)
    img.colorspace_settings.name = cs
    tmp = []
    for m in mats:
        nt = m.node_tree; n = nt.nodes.new("ShaderNodeTexImage"); n.image = img
        for x in nt.nodes: x.select = False
        n.select = True; nt.nodes.active = n; tmp.append((nt, n))
    bpy.ops.object.select_all(action='DESELECT')
    for o in glow: o.select_set(True)
    bpy.context.view_layer.objects.active = glow[0]
    if pass_filter: bpy.ops.object.bake(type=btype, pass_filter=pass_filter)
    else: bpy.ops.object.bake(type=btype)
    p = os.path.join(H.TEX_DIR, f"{piece}_glow_{suffix}.png")
    img.filepath_raw = p; img.file_format = 'PNG'; img.save()
    for nt, n in tmp: nt.nodes.remove(n)
    return p, img

# colour: the kit's two-tone glow colour, darkened in the gaps by the mask
for m in mats:
    nt = m.node_tree; b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    src = b.inputs["Base Color"].links[0].from_socket if b.inputs["Base Color"].is_linked else None
    mixn = nt.nodes.new("ShaderNodeMix"); mixn.data_type = 'RGBA'; mixn.blend_type = 'MULTIPLY'
    mixn.inputs[0].default_value = 0.55
    if src: nt.links.new(src, mixn.inputs[6])
    else: mixn.inputs[6].default_value = b.inputs["Base Color"].default_value
    gray = nt.nodes.new("ShaderNodeCombineColor")
    for i in range(3): nt.links.new(masks[m], gray.inputs[i])
    nt.links.new(gray.outputs[0], mixn.inputs[7])
    nt.links.new(mixn.outputs[2], b.inputs["Base Color"])
color_path, color_img = bake("color", 'DIFFUSE', 'sRGB', pass_filter={'COLOR'})

# emissive mask: route the mask to a white emission and bake EMIT
saved = []
for m in mats:
    nt = m.node_tree
    out = next(n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL')
    old = out.inputs["Surface"].links[0].from_socket if out.inputs["Surface"].is_linked else None
    em = nt.nodes.new("ShaderNodeEmission"); em.inputs["Color"].default_value = (1, 1, 1, 1)
    nt.links.new(masks[m], em.inputs["Strength"])
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    saved.append((nt, out, old, em))
emit_path, emit_img = bake("emit", 'EMIT', 'Non-Color')
for nt, out, old, em in saved:
    if old: nt.links.new(old, out.inputs["Surface"])
    nt.nodes.remove(em)

# ---- preview material: baked colour + emissive mask x tint (what Roblox will show)
for o in glow:
    t = tints[o.name]["tint"]
    pm = bpy.data.materials.new(o.name + "_GlowBaked"); pm.use_nodes = True
    nt = pm.node_tree; b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    ci = nt.nodes.new("ShaderNodeTexImage"); ci.image = color_img
    ei = nt.nodes.new("ShaderNodeTexImage"); ei.image = emit_img
    nt.links.new(ci.outputs[0], b.inputs["Base Color"])
    b.inputs["Emission Color"].default_value = (t[0], t[1], t[2], 1)
    nt.links.new(ei.outputs[0], b.inputs["Emission Strength"])
    b.inputs["Roughness"].default_value = 0.35
    o.data.materials.clear(); o.data.materials.append(pm)

# ---- export the glow parts only
fbx = os.path.join(GLOW_DIR, f"{piece}_glow.fbx")
bpy.ops.object.select_all(action='DESELECT')
for o in glow: o.select_set(True)
bpy.context.view_layer.objects.active = glow[0]
bpy.ops.export_scene.fbx(filepath=fbx, use_selection=True, object_types={'MESH'}, apply_scale_options='FBX_SCALE_UNITS',
                         axis_forward='-Z', axis_up='Y', mesh_smooth_type='FACE', use_mesh_modifiers=True,
                         add_leaf_bones=False, bake_anim=False, path_mode='COPY', embed_textures=False)
prev = H.render_cycles_preview(piece + "_glow", objs, cam_dir=K.SPELLS[piece][1], dist_mult=K.SPELLS[piece][2])
res.update(ok=True, fbx=fbx, color=color_path, emit=emit_path, preview=prev, parts=tints,
           tris={o.name: meta[o.name]["tris"] for o in glow})
json.dump(res, open(os.path.join(H.MAN_DIR, f"{piece}_glow.json"), "w"), indent=1)
print("GLOW_RESULT " + json.dumps(res)[:1500])
