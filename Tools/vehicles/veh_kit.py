# veh_kit.py - JGSDF vehicles for The Last Noobian (Nov 20 2026)
#   blender -b --factory-startup --python veh_kit.py -- heli [--nobake] [--size 2048] [--noprev]
#   blender -b --factory-startup --python veh_kit.py -- hmv
# Built on hq_tools (the weapon pipeline: bevel, weighted normals, procedural PBR materials,
# Cycles bake of colour / roughness / metal / normal with AO folded into colour).
# Modelled in METRES: nose toward -Y, up +Z, the vehicle's right side at -X. Baked in metres,
# then scaled by S studs per metre and exported. Object names are "<Part>__<Set>__<what>":
#   Part = animation part (Body, RotorMain, RotorTail, DoorL, DoorR, WheelFL ...)
#   Set  = texture set (one baked atlas per set). "Glass" and "Neon" sets are not baked.
# Output: Assets/Props/Vehicles/<V>.fbx, Assets/Props/Vehicles/tex/<V>_<Set>_<map>.png,
#         Tools/vehicles/manifest/<V>.json (parts, pivots in Roblox studs, sets),
#         Tools/vehicles/preview/<V>_<view>.jpg
import bpy, bmesh, math, os, sys, json, time, traceback
from mathutils import Vector, Matrix

IS_WIN = os.name == "nt"
ROOT = r"C:\Users\ACER\Documents\TheLastNoobian" if IS_WIN else os.environ.get("TLN_ROOT", "/home/claude/vroot")
TXT = os.path.join(ROOT, "Tools", "blend_texts")
VDIR = os.path.join(ROOT, "Tools", "vehicles")
OUT = os.path.join(ROOT, "Assets", "Props", "Vehicles")
for d in (OUT, os.path.join(VDIR, "manifest"), os.path.join(VDIR, "preview")):
    os.makedirs(d, exist_ok=True)

# ---------------------------------------------------------------- load hq_tools (patched)
for nm in ("tln_tools", "hq_tools"):
    t = bpy.data.texts.get(nm) or bpy.data.texts.new(nm)
    t.clear(); t.write(open(os.path.join(TXT, nm + ".py"), encoding="utf-8").read())
_src = bpy.data.texts["hq_tools"].as_string()
_CAMO = '''    base = col(k["base"])
    if k.get("camo", 0) > 0:
        cm = ramp(noise(k.get("camoscale", 0.35), 2.5, 0.55), 0.47, 0.53)
        base = mix(cm, base, col(k["camo2"]))
'''
_DIRT = '''    if k.get("dirt", 0) > 0:
        sepd = N.new("ShaderNodeSeparateXYZ"); L.new(tc.outputs["Object"], sepd.inputs[0])
        dz = ramp(sepd.outputs[2], k.get("dirtz", 0.9), 0.0)
        dm = mth('MULTIPLY', mth('MULTIPLY', dz, ramp(noise(2.2, 4.0, 0.6), 0.3, 0.75)), k["dirt"], clamp=True)
        colr = mix(dm, colr, col(k.get("mud", (0.085, 0.07, 0.045))))
    rough = mth('ADD', k["rough"],'''
assert '    base = col(k["base"])\n' in _src and "    rough = mth('ADD', k[\"rough\"]," in _src
_src = _src.replace('    base = col(k["base"])\n', _CAMO, 1)
_src = _src.replace("    rough = mth('ADD', k[\"rough\"],", _DIRT, 1)
HQ = {}
exec(_src, HQ)
HQ["ASSETS"] = os.path.join(ROOT, "Assets")
for _k, _v in HQ.items():
    if not _k.startswith("__"):
        globals()[_k] = _v
R = math.radians

KINDS.update({
    "jgsdf": dict(base=(0.050, 0.062, 0.036), camo=1, camo2=(0.072, 0.052, 0.032), camoscale=0.32,
                  wear=(0.20, 0.21, 0.19), metal=0, rough=0.64, edge=0.75, scratch=0.35, patch=0.5, dirt=0.9, dirtz=0.95),
    "jgsdf_plain": dict(base=(0.055, 0.066, 0.042), wear=(0.20, 0.21, 0.19), metal=0, rough=0.6, edge=0.7, scratch=0.3, patch=0.4, dirt=0.7, dirtz=0.7),
    "interior": dict(base=(0.16, 0.17, 0.155), wear=(0.32, 0.33, 0.33), metal=0, rough=0.6, edge=0.6, scratch=0.4, patch=0.6),
    "deck": dict(base=(0.035, 0.037, 0.038), wear=(0.25, 0.25, 0.26), metal=0, rough=0.7, edge=0.9, scratch=0.9, stipple=0.4, patch=1.0),
    "rotor": dict(base=(0.022, 0.023, 0.025), wear=(0.20, 0.20, 0.21), metal=0, rough=0.5, edge=0.6, scratch=0.25),
    "hot_metal": dict(base=(0.10, 0.085, 0.075), wear=(0.35, 0.30, 0.26), metal=1, rough=0.55, mottle=0.8, scratch=0.2),
    "canvas": dict(base=(0.075, 0.082, 0.052), wear=(0.17, 0.17, 0.13), metal=0, rough=0.92, weave=1.0, edge=0.25, dirt=0.6, dirtz=0.9),
    "tire": dict(base=(0.016, 0.016, 0.017), wear=(0.06, 0.055, 0.05), metal=0, rough=0.88, stipple=0.25, edge=0.3, dirt=1.0, dirtz=0.55),
    "seat": dict(base=(0.045, 0.05, 0.035), wear=(0.12, 0.12, 0.10), metal=0, rough=0.88, weave=0.7, edge=0.3),
    "glass": dict(base=(0.02, 0.03, 0.035), wear=(0.05, 0.05, 0.05), metal=0, rough=0.05, edge=0.0),
    "neon_white": dict(base=(1.0, 0.95, 0.8), wear=(1, 1, 1), metal=0, rough=0.3, edge=0.0),
    "neon_red": dict(base=(1.0, 0.05, 0.03), wear=(1, 1, 1), metal=0, rough=0.3, edge=0.0),
    "neon_green": dict(base=(0.1, 1.0, 0.2), wear=(1, 1, 1), metal=0, rough=0.3, edge=0.0),
    "neon_amber": dict(base=(1.0, 0.45, 0.02), wear=(1, 1, 1), metal=0, rough=0.3, edge=0.0),
    "screen": dict(base=(0.05, 0.25, 0.12), wear=(1, 1, 1), metal=0, rough=0.3, edge=0.0),
})
UNBAKED = {"Glass", "Neon"}
S_DEFAULT = 4.0   # studs per metre: the ward is built at ~4.2 studs/m (9-stud doors); R6 = 5 studs

# ---------------------------------------------------------------- helpers
def nm(part, st, what): return "%s__%s__%s" % (part, st, what)

def dup(o, name):
    n = o.copy(); n.data = o.data.copy(); n.name = name; n.data.name = name
    for cl in o.users_collection: cl.objects.link(n)
    return n

def set_mat(o, kind):
    o.data.materials.clear(); o.data.materials.append(M(kind) if isinstance(kind, str) else kind)
    return o

def cyl_between(name, c, p0, p1, r, segs=16, mat=None, bev=0.002):
    p0, p1 = Vector(p0), Vector(p1); d = p1 - p0; L = d.length
    o = lathe(name, c, [(-L / 2, r), (L / 2, r)], segs, axis="Z", mat=mat, bev=bev)
    o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = d.normalized().to_track_quat('Z', 'Y')
    o.location = (p0 + p1) / 2
    return o

def box_between(name, c, p0, p1, w, h, mat=None, bev=0.004, up=(0, 0, 1)):
    """a beam of cross-section w x h from p0 to p1"""
    p0, p1 = Vector(p0), Vector(p1); d = p1 - p0; L = d.length
    o = box(name, c, (w, L, h), (0, 0, 0), mat=mat, bev=bev)
    q = d.normalized().to_track_quat('Y', 'Z')
    o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = q; o.location = (p0 + p1) / 2
    return o

def catmull(keys, y):
    n = len(keys)
    if y <= keys[0][0]: return keys[0][1]
    if y >= keys[-1][0]: return keys[-1][1]
    i = 0
    while keys[i + 1][0] < y: i += 1
    y0, v0 = keys[max(i - 1, 0)]; y1, v1 = keys[i]; y2, v2 = keys[i + 1]; y3, v3 = keys[min(i + 2, n - 1)]
    t = (y - y1) / (y2 - y1)
    m1 = (v2 - v0) / (y2 - y0) * (y2 - y1) if y2 != y0 else 0
    m2 = (v3 - v1) / (y3 - y1) * (y2 - y1) if y3 != y1 else 0
    t2, t3 = t * t, t * t * t
    return (2 * t3 - 3 * t2 + 1) * v1 + (t3 - 2 * t2 + t) * m1 + (-2 * t3 + 3 * t2) * v2 + (t3 - t2) * m2

def se_ring(y, zb, zt, hw, zc, pu, pd, n=48, inset=0.0, x0=0.0):
    """superellipse cross-section in the XZ plane at station y; pu / pd = squareness above / below zc"""
    hu, hd, w = max(zt - zc - inset, 0.004), max(zc - zb - inset, 0.004), max(hw - inset, 0.004)
    pts = []
    for i in range(n):
        a = 2 * math.pi * i / n
        ca, sa = math.cos(a), math.sin(a)
        p = pu if sa >= 0 else pd
        x = w * math.copysign(abs(ca) ** (2 / p), ca)
        z = zc + (hu if sa >= 0 else -hd) * abs(sa) ** (2 / p)
        pts.append((x0 + x, y, z))
    return pts

def foil(chord, thick, n=28):
    """symmetric NACA 00xx loop: [(c, h)] with c from 0 (leading edge) to chord"""
    pts = []
    for i in range(n):
        a = 2 * math.pi * i / n
        xc = 0.5 * (1 - math.cos(a))
        yt = 5 * thick * (0.2969 * math.sqrt(xc) - 0.126 * xc - 0.3516 * xc ** 2 + 0.2843 * xc ** 3 - 0.1036 * xc ** 4)
        yt = max(yt, thick * 0.04)
        pts.append((xc * chord, yt if i <= n // 2 else -yt))
    return pts

def about(o, centre, axis, ang_deg):
    """rotate an object about a world axis through centre"""
    Mx = Matrix.Translation(Vector(centre)) @ Matrix.Rotation(R(ang_deg), 4, Vector(axis)) @ Matrix.Translation(-Vector(centre))
    o.matrix_basis = Mx @ o.matrix_basis
    return o

def mirror_x(o, name):
    """mirrored copy across X = 0 (world)"""
    n = dup(o, name)
    n.matrix_basis = Matrix.Scale(-1, 4, Vector((1, 0, 0))) @ o.matrix_basis
    return n

def apply_all(o):
    _select([o])
    with bpy.context.temp_override(active_object=o, object=o, selected_objects=[o], selected_editable_objects=[o]):
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if o.matrix_world.determinant() < 0 or o.get("flipped"):
        pass
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(o.data); bm.free()

# ---------------------------------------------------------------- finish / bake / export
MAXTRI = 18000

def _split_big(o, maxtri=MAXTRI):
    """split a mesh object into pieces of at most maxtri triangles (keeps UVs + materials)"""
    me = o.data
    if len(me.polygons) <= maxtri:
        return [o]
    bm = bmesh.new(); bm.from_mesh(me)
    uvl = bm.loops.layers.uv.active
    faces = list(bm.faces)
    # sort faces spatially so each chunk is a compact region (helps culling)
    ax = max(range(3), key=lambda i: max(v.co[i] for v in bm.verts) - min(v.co[i] for v in bm.verts))
    faces.sort(key=lambda f: f.calc_center_median()[ax])
    out = []
    nchunks = math.ceil(len(faces) / maxtri)
    for ci in range(nchunks):
        nb = bmesh.new()
        uv2 = nb.loops.layers.uv.new("UVMap") if uvl is not None else None
        vm = {}
        for f in faces[ci * maxtri:(ci + 1) * maxtri]:
            vs = []
            for v in f.verts:
                if v not in vm: vm[v] = nb.verts.new(v.co)
                vs.append(vm[v])
            try:
                nf = nb.faces.new(vs)
            except ValueError:
                continue
            nf.material_index = f.material_index; nf.smooth = f.smooth
            if uvl is not None:
                for ln, lo in zip(nf.loops, f.loops): ln[uv2].uv = lo[uvl].uv
        nme = bpy.data.meshes.new(o.name + str(ci + 1))
        nb.to_mesh(nme); nb.free()
        for m in me.materials: nme.materials.append(m)
        no = bpy.data.objects.new(o.name + str(ci + 1), nme)
        for cl in o.users_collection: cl.objects.link(no)
        out.append(no)
    bm.free()
    bpy.data.objects.remove(o, do_unlink=True)
    return out

def _unwrap(objs):
    _select(objs)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=R(66), island_margin=0.002, area_weight=0.0)
    bpy.ops.uv.select_all(action='SELECT')
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(margin=0.002)
    bpy.ops.object.mode_set(mode='OBJECT')

def finish_vehicle(c, vname, S, pivots, size=2048, bake=True, static_parts=("Body",), anchors=None):
    t0 = time.time()
    objs = [o for o in c.objects if o.type == 'MESH']
    for o in objs:
        apply_all(o)
        bevel_obj(o)
    buckets = {}
    for o in objs:
        bits = o.name.split("__")
        part, st = bits[0], (bits[1] if len(bits) > 1 else "Hull")
        st = st.split(".")[0]
        buckets.setdefault((part, st), []).append(o)
    joined = {}
    for (part, st), lst in buckets.items():
        j = join(lst, "%s_%s_%s" % (vname, part, st))
        shade(j)
        j["part"], j["set"] = part, st
        joined[(part, st)] = j
    sets = {}
    for (part, st), o in joined.items(): sets.setdefault(st, []).append(o)
    info = {"sets": {}, "tris": 0}
    for st, lst in sets.items():
        if st in UNBAKED:
            continue
        _unwrap(lst)
        if bake:
            # only this set + the static body occlude while baking (rotors / doors / wheels move)
            for o in c.objects:
                o.hide_render = not (o in lst or o.get("part") in static_parts)
            paths = HQ["bake_set"](lst, "%s_%s" % (vname, st), size, sub=os.path.join("Props", "Vehicles"))
            for o in c.objects: o.hide_render = False
            bm_ = baked_material("%s_%s" % (vname, st), paths)
            for o in lst:
                o.data.materials.clear(); o.data.materials.append(bm_)
            info["sets"][st] = paths
        print("SET", st, "done", round(time.time() - t0, 1))
    # scale to studs and split big meshes
    final = []
    for o in list(joined.values()):
        o.scale = (S, S, S); apply_all(o)
        part_, set_ = o.get("part"), o.get("set")
        for p in _split_big(o):
            p["part"], p["set"] = part_, set_
            final.append(p)
    for o in final:
        info["tris"] += len(o.data.polygons)
    info["objects"] = {o.name: len(o.data.polygons) for o in final}
    # markers: exact origin / up / forward after import
    marks = []
    for (mn, p) in (("MarkO", (0, 0, 0)), ("MarkUp", (0, 0, 10)), ("MarkFwd", (0, -10, 0))):
        m = box("%s_%s" % (vname, mn), c, (0.2, 0.2, 0.2), p, mat="dark", bev=0.0)
        marks.append(m)
    # export
    allm = final + marks
    _select(allm)
    path = os.path.join(OUT, vname + ".fbx")
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={'MESH'},
                             apply_scale_options='FBX_SCALE_UNITS', axis_forward='-Z', axis_up='Y',
                             mesh_smooth_type='FACE', use_mesh_modifiers=True, add_leaf_bones=False, bake_anim=False)
    info["fbx"] = path
    # manifest (Roblox space: (x, y, z) -> (-x, z, y), studs)
    def rb(v): return [round(-v[0] * S, 4), round(v[2] * S, 4), round(v[1] * S, 4)]
    def rbdir(v): return [round(-v[0], 5), round(v[2], 5), round(v[1], 5)]
    man = {"name": vname, "studsPerMetre": S, "parts": {}, "sets": {}, "objects": info["objects"], "tris": info["tris"]}
    for part, pv in pivots.items():
        man["parts"][part] = {"pivot": rb(pv["pos"]), "axis": rbdir(pv.get("axis", (0, 0, 1))), "kind": pv.get("kind", "fixed")}
        for k2 in ("travel", "angle", "radius"):
            if k2 in pv: man["parts"][part][k2] = (rb(pv[k2]) if k2 == "travel" else pv[k2] * (S if k2 == "radius" else 1))
    man["anchors"] = {}
    for an, a in (anchors or {}).items():
        man["anchors"][an] = {"pos": rb(a["pos"]), "look": rbdir(a.get("look", (0, -1, 0))), "kind": a.get("kind", "seat")}
    for st, paths in info["sets"].items():
        man["sets"][st] = {k: os.path.basename(p) for k, p in paths.items()}
    with open(os.path.join(VDIR, "manifest", vname + ".json"), "w") as f:
        json.dump(man, f, indent=1)
    info["elapsed"] = round(time.time() - t0, 1)
    return info, final

# ---------------------------------------------------------------- previews
def previews(c, vname, views, engine="CYCLES", res=(1280, 720), samples=32):
    sc = bpy.context.scene
    objs = [o for o in c.objects if o.type == 'MESH' and "_Mark" not in o.name]
    mn = Vector((1e9, 1e9, 1e9)); mx = Vector((-1e9, -1e9, -1e9))
    for o in objs:
        for v in o.data.vertices:
            w = o.matrix_world @ v.co
            for i in range(3): mn[i] = min(mn[i], w[i]); mx[i] = max(mx[i], w[i])
    ctr = (mn + mx) / 2; size = (mx - mn).length
    sc.world = sc.world or bpy.data.worlds.new("W"); sc.world.use_nodes = True
    bg = sc.world.node_tree.nodes.get("Background")
    if bg: bg.inputs[0].default_value = (0.32, 0.34, 0.36, 1); bg.inputs[1].default_value = 0.9
    sun = bpy.data.lights.new("PrevSun", 'SUN'); sun.energy = 3.2; sun.angle = R(12)
    so = bpy.data.objects.new("PrevSun", sun); sc.collection.objects.link(so); so.rotation_euler = (R(48), R(-18), R(-42))
    # ground plane for contact
    gp = box("PrevGround", sc.collection, (size * 3, size * 3, 0.01), (ctr.x, ctr.y, mn.z - 0.006), mat="deck", bev=0.0)
    sc.render.engine = engine
    if engine == "CYCLES":
        sc.cycles.samples = samples; sc.cycles.use_denoising = True
        try:
            prefs = bpy.context.preferences.addons['cycles'].preferences
            prefs.compute_device_type = 'OPTIX'; prefs.get_devices()
            for d in prefs.devices: d.use = (d.type == 'OPTIX')
            sc.cycles.device = 'GPU'
        except Exception: pass
    else:
        sh = sc.display.shading; sh.light = 'STUDIO'; sh.color_type = 'MATERIAL'; sh.show_shadows = True; sh.show_cavity = True
    sc.render.resolution_x, sc.render.resolution_y = res; sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = 'JPEG'; sc.render.image_settings.quality = 82
    out = []
    for (vn, dirv, dist, look, lens) in views:
        cd = bpy.data.cameras.new("PrevCam"); cd.lens = lens; cd.clip_end = 2000
        cam = bpy.data.objects.new("PrevCam", cd); sc.collection.objects.link(cam)
        tgt = ctr + Vector(look)
        cam.location = tgt + Vector(dirv).normalized() * size * dist
        cam.rotation_euler = (tgt - cam.location).to_track_quat('-Z', 'Y').to_euler()
        sc.camera = cam
        p = os.path.join(VDIR, "preview", "%s_%s.jpg" % (vname, vn))
        sc.render.filepath = p
        bpy.ops.render.render(write_still=True)
        bpy.data.objects.remove(cam, do_unlink=True)
        out.append(p)
    bpy.data.objects.remove(so, do_unlink=True); bpy.data.objects.remove(gp, do_unlink=True)
    return out

# ================================================================ KESTREL: JGSDF utility helicopter
# UH-60JA-style, our own build. Fuselage stations (metres): y, zbot, ztop, half-width, zc, pu, pd
FUS = [
    (-7.80, 1.10, 1.20, 0.04, 1.15, 2.2, 2.2),
    (-7.62, 0.94, 1.46, 0.36, 1.17, 2.3, 2.4),
    (-7.30, 0.80, 1.66, 0.62, 1.20, 2.4, 2.8),
    (-6.70, 0.70, 1.93, 0.84, 1.25, 2.6, 3.2),
    (-6.00, 0.64, 2.20, 0.98, 1.30, 2.8, 3.6),
    (-5.30, 0.62, 2.38, 1.08, 1.32, 3.0, 4.0),
    (-4.50, 0.62, 2.43, 1.15, 1.35, 3.2, 4.2),
    (-3.50, 0.62, 2.43, 1.17, 1.35, 3.2, 4.2),
    (-1.00, 0.62, 2.43, 1.17, 1.35, 3.2, 4.2),
    (0.20, 0.64, 2.42, 1.15, 1.38, 3.0, 4.0),
    (1.20, 0.86, 2.40, 1.00, 1.50, 2.8, 3.4),
    (2.20, 1.45, 2.54, 0.68, 1.95, 2.4, 2.6),
    (3.00, 1.76, 2.61, 0.47, 2.15, 2.2, 2.2),
    (5.00, 1.96, 2.68, 0.38, 2.30, 2.1, 2.1),
    (7.00, 2.16, 2.80, 0.30, 2.46, 2.1, 2.1),
    (7.70, 2.26, 2.86, 0.26, 2.54, 2.1, 2.1),
]
def fus(y):
    cols = list(zip(*FUS))
    keys = lambda j: list(zip(cols[0], cols[j]))
    return tuple(catmull(keys(j), y) for j in range(1, 7))

def fus_rings(y0, y1, step=0.12, inset=0.0, n=56, fine_nose=True):
    ys = []
    y = y0
    while y < y1 - 1e-6:
        ys.append(y)
        st = step * (0.45 if (fine_nose and y < -7.0) else 1.0)
        y += st
    ys.append(y1)
    return [se_ring(yy, *fus(yy), n=n, inset=inset) for yy in ys]

def hull_solid(name, c, y0, y1, inset=0.0, mat=None, step=0.12):
    return loft_rings(name, c, fus_rings(y0, y1, step, inset), mat=mat, bev=0.0, cap=True)

def thin_shell(name, c, y0, y1, a, b, mat):
    """the band of hull between insets a and b (a < b); negative = outside the skin"""
    o = hull_solid(name, c, y0, y1, a, mat=mat)
    cut(o, hull_solid("tIn", c, y0 - 0.2, y1 + 0.2, b, mat=mat))
    return o

def side_cutter(name, c, pts, side, x_in=0.0, x_out=1.9, rnd=6):
    """outline (y, z[, r]) extruded along X on one side: side = +1 (left / port) or -1 (right / starboard)"""
    w = x_out - x_in
    return prism(name, c, rpoly(pts, rnd), w, x=side * (x_in + w / 2), mat="jgsdf", bev=0.0)

def build_heli(c):
    P = "Body"
    # ---- fuselage shell: outer skin, hollow cockpit + cabin (interior faces take the cutter's material)
    hull = hull_solid(nm(P, "Hull", "skin"), c, -7.80, 7.70, 0.0, mat="jgsdf")
    cut(hull, hull_solid("tCab", c, -7.30, 0.95, 0.045, mat="interior"))
    # glazing shell (recessed 2 cm) and door shells (outside the skin)
    gshell = thin_shell("tGlass", c, -7.55, -4.0, 0.016, 0.028, "glass")
    # ---- panel lines: grooves round the skin and round the cockpit doors / access panels
    band = thin_shell("tBand", c, -7.9, 7.8, -0.02, 0.007, "dark")
    def groove_ring(y, w=0.012):
        g = dup(band, "tG")
        mod = g.modifiers.new("b", 'BOOLEAN'); mod.operation = 'INTERSECT'
        slab = box("tSlab", c, (4.0, w, 6.0), (0, y, 2.0), bev=0.0); mod.object = slab; mod.solver = 'EXACT'
        HQ["_apply"](g, mod); bpy.data.objects.remove(slab, do_unlink=True)
        cut(hull, g)
    def groove_outline(pts, side, w=0.012):
        outer = side_cutter("tGo", c, pts, side, 0.3)
        inner_pts = []
        for p_ in pts:
            inner_pts.append(p_)
        # shrink the outline by w (rectangular outlines: move each corner toward the centre)
        cy = sum(p_[0] for p_ in pts) / len(pts); cz = sum(p_[1] for p_ in pts) / len(pts)
        inner_pts = [(p_[0] - math.copysign(w, p_[0] - cy), p_[1] - math.copysign(w, p_[1] - cz)) + tuple(p_[2:]) for p_ in pts]
        inner = side_cutter("tGi", c, inner_pts, side, 0.2)
        cut(outer, inner)
        g = dup(band, "tG")
        mod = g.modifiers.new("b", 'BOOLEAN'); mod.operation = 'INTERSECT'; mod.object = outer; mod.solver = 'EXACT'
        HQ["_apply"](g, mod); bpy.data.objects.remove(outer, do_unlink=True)
        cut(hull, g)
    for y in (-6.32, -4.80, -1.95, 0.55, 2.05, 3.10, 5.40):
        groove_ring(y)
    for side in (1, -1):
        groove_outline([(-6.24, 0.84, 0.06), (-4.84, 0.84, 0.06), (-4.84, 2.22, 0.10), (-6.10, 2.18, 0.14)], side)     # cockpit door
        groove_outline([(-7.05, 1.02, 0.04), (-6.45, 1.00, 0.04), (-6.45, 1.40, 0.04), (-7.00, 1.42, 0.04)], side)     # avionics bay
        groove_outline([(-1.75, 1.10, 0.04), (-0.35, 1.10, 0.04), (-0.35, 1.95, 0.04), (-1.75, 1.95, 0.04)], side)     # aft cabin panel
        groove_outline([(3.40, 2.05, 0.03), (4.10, 2.05, 0.03), (4.10, 2.45, 0.03), (3.40, 2.45, 0.03)], side)         # boom access
    bpy.data.objects.remove(band, do_unlink=True)
    # ---- openings ------------------------------------------------------------------
    win = []
    for side in (1, -1):
        # front windscreen panes (x 0.05..0.80)
        fw = [(-7.50, 1.47, 0.03), (-6.30, 1.62, 0.06), (-6.30, 2.12, 0.06), (-6.75, 2.02, 0.06), (-7.30, 1.70, 0.04)]
        win.append(prism("tFront", c, rpoly(fw, 5), 0.74, x=side * 0.43, mat="jgsdf", bev=0.0))
        # chin windows
        ch = [(-7.40, 0.98, 0.05), (-6.62, 0.86, 0.05), (-6.62, 1.32, 0.05), (-7.25, 1.36, 0.05)]
        win.append(prism("tChin", c, rpoly(ch, 5), 0.55, x=side * 0.38, mat="jgsdf", bev=0.0))
        # cockpit door windows (upper, big) + lower
        win.append(side_cutter("tCkU", c, [(-6.15, 1.48, 0.05), (-4.90, 1.48, 0.05), (-4.90, 2.16, 0.08), (-5.90, 2.12, 0.12)], side, 0.62))
        win.append(side_cutter("tCkL", c, [(-5.75, 0.98, 0.05), (-5.10, 0.98, 0.05), (-5.10, 1.32, 0.05), (-5.75, 1.32, 0.05)], side, 0.62))
        # gunner window
        win.append(side_cutter("tGun", c, [(-4.66, 1.46, 0.07), (-4.16, 1.46, 0.07), (-4.16, 2.08, 0.07), (-4.66, 2.08, 0.07)], side, 0.62))
    panes = []
    for i, wc in enumerate(win):
        g = dup(gshell, nm(P, "Glass", "pane%d" % i))
        mod = g.modifiers.new("b", 'BOOLEAN'); mod.operation = 'INTERSECT'; mod.object = wc; mod.solver = 'EXACT'
        HQ["_apply"](g, mod)
        set_mat(g, "glass"); g["bev"] = 0.0
        panes.append(g)
        cut(hull, wc)              # removes the cutter
    bpy.data.objects.remove(gshell, do_unlink=True)
    # cabin door openings (both sides) - the doors themselves are separate parts
    DOOR = [(-4.06, 0.80, 0.08), (-2.30, 0.80, 0.08), (-2.30, 2.20, 0.10), (-4.06, 2.20, 0.10)]
    for side in (1, -1):
        cut(hull, side_cutter("tDoor", c, DOOR, side, 0.55))
    # ---- sliding cabin doors ----------------------------------------------------------
    for side, part in ((1, "DoorL"), (-1, "DoorR")):
        d = thin_shell(nm(part, "Hull", "panel"), c, -4.30, -2.0, -0.055, -0.004, "jgsdf")
        out = [(-4.12, 0.74, 0.1), (-2.24, 0.74, 0.1), (-2.24, 2.27, 0.12), (-4.12, 2.27, 0.12)]
        mod = d.modifiers.new("b", 'BOOLEAN'); mod.operation = 'INTERSECT'; mod.object = side_cutter("tD", c, out, side, 0.4); mod.solver = 'EXACT'
        HQ["_apply"](d, mod)
        for o in [o for o in c.objects if o.name.startswith("tD")]: bpy.data.objects.remove(o, do_unlink=True)
        dg = thin_shell("tDG", c, -4.30, -2.0, -0.036, -0.022, "glass")
        for j, (ya, yb) in enumerate(((-3.86, -3.28), (-3.04, -2.46))):
            wcut = side_cutter("tDW", c, [(ya, 1.56, 0.07), (yb, 1.56, 0.07), (yb, 2.04, 0.07), (ya, 2.04, 0.07)], side, 0.4)
            g = dup(dg, nm(part, "Glass", "win%d" % j))
            mod = g.modifiers.new("b", 'BOOLEAN'); mod.operation = 'INTERSECT'; mod.object = wcut; mod.solver = 'EXACT'
            HQ["_apply"](g, mod); g["bev"] = 0.0
            cut(d, wcut)
        bpy.data.objects.remove(dg, do_unlink=True)
        d["bev"] = 0.006
        # handle + rollers
        x = side * 1.205
        box(nm(part, "Hull", "handle"), c, (0.05, 0.22, 0.05), (x, -2.42, 1.45), mat="steel", bev=0.01)
        for zz in (0.76, 2.24):
            cylx(nm(part, "Hull", "roller%d" % int(zz * 10)), c, 0.035, 0.06, -2.32, zz, x=side * 1.19, segs=12, mat="steel")
    # door tracks (Body)
    for side in (1, -1):
        for zz in (0.735, 2.255):
            box(nm(P, "Hull", "track"), c, (0.05, 4.2, 0.05), (side * 1.175 if zz < 1 else side * 1.12, -2.05, zz), mat="steel", bev=0.008)
    # ---- upper deck: transmission fairing, engines, exhausts, mast ----------------------
    TOP = [(-3.80, 2.32, 2.46, 0.40, 2.36, 3.0, 3.0), (-3.30, 2.32, 2.98, 0.76, 2.40, 3.0, 3.0), (-2.40, 2.32, 3.16, 0.84, 2.42, 3.2, 3.0),
           (-0.80, 2.32, 3.20, 0.86, 2.42, 3.2, 3.0), (0.80, 2.32, 3.08, 0.76, 2.42, 3.0, 3.0), (1.90, 2.34, 2.80, 0.52, 2.44, 2.6, 2.6),
           (2.70, 2.42, 2.66, 0.28, 2.50, 2.4, 2.4)]
    cols = list(zip(*TOP))
    rings = []
    yy = -3.8
    while yy <= 2.70 + 1e-6:
        prm = [catmull(list(zip(cols[0], cols[j])), yy) for j in range(1, 7)]
        rings.append(se_ring(yy, *prm, n=48)); yy += 0.15
    loft_rings(nm(P, "Hull", "fairing"), c, rings, mat="jgsdf", bev=0.0)
    for side in (1, -1):
        x = side * 0.88
        lathe(nm(P, "Hull", "nacelle"), c, [(-2.62, 0.0), (-2.62, 0.30), (-2.55, 0.37), (-2.35, 0.41), (0.55, 0.41), (0.95, 0.36), (1.05, 0.30), (1.05, 0.0)],
              40, x=x, z=2.86, axis="Y", mat="jgsdf", bev=0.0)
        lathe(nm(P, "Hull", "intake"), c, [(-2.66, 0.0), (-2.66, 0.25), (-2.60, 0.27), (-2.60, 0.0)], 32, x=x, z=2.86, axis="Y", mat="dark", bev=0.0)
        revolve(nm(P, "Hull", "intakelip"), c, [(-2.64, 0.26), (-2.64, 0.31), (-2.56, 0.31), (-2.56, 0.26)], 32, x=x, z=2.86, axis="Y", mat="steel")
        # IR suppressor: a flattened duct angled out and up
        ex = box(nm(P, "Hull", "exhaust"), c, (0.34, 1.25, 0.34), (side * 1.15, 1.55, 2.90), mat="hot_metal", bev=0.05, rot=(R(6), 0, R(side * 22)))
        for k in range(5):
            box(nm(P, "Hull", "louvre"), c, (0.02, 0.18, 0.30), (side * 1.25, 1.12 + k * 0.2, 2.90), mat="hot_metal", bev=0.004, rot=(0, 0, R(side * 22)))
        # cowling latches / panel strips
        for yk in (-1.9, -1.0, -0.1):
            box(nm(P, "Hull", "latch"), c, (0.06, 0.12, 0.03), (side * 1.27, yk, 2.86), mat="steel", bev=0.01)
    MX, MY = 0.0, -1.75
    lathe(nm(P, "Hull", "mast"), c, [(2.95, 0.26), (3.30, 0.21), (3.30, 0.17), (3.50, 0.16)], 36, x=MX, z=MY, axis="Z", mat="steel")
    lathe(nm(P, "Hull", "swash"), c, [(3.18, 0.0), (3.18, 0.37), (3.24, 0.39), (3.30, 0.37), (3.30, 0.0)], 48, x=MX, z=MY, axis="Z", mat="steel")
    # ---- tail: pylon, stabilator, tail-rotor gearbox ------------------------------------------
    rings = []
    for k in range(13):
        z = 2.45 + (4.40 - 2.45) * k / 12
        f = k / 12
        chord = 1.75 * (1 - f) + 0.95 * f
        le = 6.55 * (1 - f) + 7.62 * f
        th = 0.34 * (1 - f) + 0.16 * f
        rings.append([(h * 1.0, le + cc, z) for (cc, h) in foil(chord, th / chord, 40)])
    loft_rings(nm(P, "Hull", "pylon"), c, rings, mat="jgsdf", bev=0.0)
    lathe(nm(P, "Hull", "trgear"), c, [(0.0, 0.0), (0.0, 0.17), (-0.12, 0.21), (-0.30, 0.19), (-0.36, 0.0)], 32, x=7.98, z=3.66, axis="X", mat="jgsdf", bev=0.0)
    rings = []
    for k in range(11):
        x = -2.2 + 4.4 * k / 10
        f = abs(x) / 2.2
        chord = 0.92 - 0.22 * f
        rings.append([(x, 7.52 + 0.1 * f + cc, 2.16 + h) for (cc, h) in foil(chord, 0.12, 32)])
    loft_rings(nm(P, "Hull", "stab"), c, rings, mat="jgsdf", bev=0.0)
    # tail wheel
    cyl_between(nm(P, "Hull", "twstrut"), c, (0, 6.15, 2.0), (0, 6.35, 0.36), 0.06, 16, mat="steel")
    for side in (1, -1):
        box(nm(P, "Hull", "twfork"), c, (0.03, 0.12, 0.34), (side * 0.10, 6.40, 0.30), mat="steel", bev=0.006)
    lathe(nm(P, "Gear", "tailwheel"), c, [(-0.07, 0.10), (-0.07, 0.19), (-0.05, 0.23), (0.05, 0.23), (0.07, 0.19), (0.07, 0.10)], 36, x=6.42, z=0.23, axis="X", mat="tire")
    cylx(nm(P, "Gear", "tailhub"), c, 0.11, 0.16, 6.42, 0.23, segs=24, mat="jgsdf_plain")
    # ---- main landing gear ------------------------------------------------------------
    box(nm(P, "Hull", "dragbeam"), c, (2.9, 0.16, 0.12), (0, -4.45, 0.56), mat="jgsdf_plain", bev=0.02)
    for side in (1, -1):
        X = side * 1.42
        cyl_between(nm(P, "Hull", "oleo"), c, (X, -4.45, 0.45), (side * 1.18, -4.30, 1.30), 0.075, 20, mat="jgsdf_plain")
        cyl_between(nm(P, "Hull", "piston"), c, (X, -4.45, 0.38), (side * 1.33, -4.40, 0.75), 0.05, 20, mat="steel")
        box(nm(P, "Hull", "sponson"), c, (0.22, 0.6, 0.35), (side * 1.12, -4.30, 1.32), mat="jgsdf", bev=0.05)
        lathe(nm(P, "Gear", "mainwheel"), c, [(X + a, r) for (a, r) in ((-0.12, 0.17), (-0.12, 0.33), (-0.09, 0.385), (0.09, 0.385), (0.12, 0.33), (0.12, 0.17))],
              48, x=-4.45, z=0.385, axis="X", mat="tire")
        cylx(nm(P, "Gear", "mainhub"), c, 0.18, 0.26, -4.45, 0.385, x=X, segs=32, mat="jgsdf_plain")
        cylx(nm(P, "Gear", "hubcap"), c, 0.08, 0.30, -4.45, 0.385, x=X, segs=20, mat="steel")
        box(nm(P, "Hull", "step"), c, (0.18, 0.5, 0.04), (side * 1.24, -3.1, 0.55), mat="deck", bev=0.01)
        cyl_between(nm(P, "Hull", "stepbar"), c, (side * 1.12, -3.3, 0.66), (side * 1.24, -3.3, 0.55), 0.02, 10, mat="steel")
    return MX, MY

def blade(c, part, name, r0, r1, chord_fn, th_fn, twist_fn, droop_fn, le_fn, hub, ang, n=30, nfoil=30, mat="rotor"):
    """one rotor blade from radius r0 to r1 along +X (then turned by ang about the hub's Z)"""
    rings = []
    for k in range(n + 1):
        r = r0 + (r1 - r0) * k / n
        ch, th, tw, dz, le = chord_fn(r), th_fn(r), R(twist_fn(r)), droop_fn(r), le_fn(r)
        ring = []
        for (cc, h) in foil(ch, th, nfoil):
            yy = le + 0.25 * ch - cc          # leading edge toward +Y (counter-clockwise rotor)
            zz = h
            y2 = yy * math.cos(tw) - zz * math.sin(tw)
            z2 = yy * math.sin(tw) + zz * math.cos(tw)
            ring.append((hub[0] + r, hub[1] + y2, hub[2] + dz + z2))
        rings.append(ring)
    o = loft_rings(nm(part, "Rotor", name), c, rings, mat=mat, bev=0.0)
    about(o, hub, (0, 0, 1), ang)
    return o

def build_main_rotor(c, MX, MY):
    P = "RotorMain"; HZ = 3.62; hub = (MX, MY, HZ)
    for i in range(4):
        a = 45 + 90 * i
        blade(c, P, "blade%d" % i, 1.00, 7.58, lambda r: 0.40 + 0.13 * min((r - 1.0) / 0.5, 1.0),
              lambda r: 0.20 - 0.10 * min((r - 1.0) / 0.6, 1.0), lambda r: 6.0 - 10.0 * (r - 1.0) / 7.2,
              lambda r: -0.012 * max(r - 0.9, 0) ** 1.5, lambda r: 0.0, hub, a, n=34)
        blade(c, P, "tip%d" % i, 7.58, 8.18, lambda r: 0.53 - 0.24 * ((r - 7.58) / 0.6) ** 1.4,
              lambda r: 0.095, lambda r: -4.0, lambda r: -0.012 * (r - 0.9) ** 1.5 - 0.06 * ((r - 7.58) / 0.6) ** 2,
              lambda r: -0.24 * ((r - 7.58) / 0.6) ** 1.6, hub, a, n=10, mat="steel")
        # spindle, elastomeric bearing, cuff
        arm = box(nm(P, "Rotor", "spindle%d" % i), c, (0.72, 0.17, 0.15), (MX + 0.62, MY, HZ), mat="steel", bev=0.02)
        brg = cylx(nm(P, "Rotor", "bearing%d" % i), c, 0.14, 0.22, MY, HZ, x=MX + 0.40, segs=28, mat="rubber")
        cuff = cylx(nm(P, "Rotor", "cuff%d" % i), c, 0.11, 0.18, MY, HZ, x=MX + 0.96, segs=24, mat="steel")
        horn = box(nm(P, "Rotor", "horn%d" % i), c, (0.10, 0.26, 0.05), (MX + 0.46, MY + 0.17, HZ - 0.08), mat="steel", bev=0.01)
        link = cyl_between(nm(P, "Rotor", "link%d" % i), c, (MX + 0.46, MY + 0.27, HZ - 0.10), (MX + 0.34, MY + 0.27, 3.30), 0.025, 12, mat="steel")
        damper = cyl_between(nm(P, "Rotor", "damper%d" % i), c, (MX + 0.30, MY - 0.16, HZ + 0.02), (MX + 0.70, MY - 0.10, HZ + 0.02), 0.045, 16, mat="jgsdf_plain")
        for o in (arm, brg, cuff, horn, link, damper):
            about(o, hub, (0, 0, 1), a)
    lathe(nm(P, "Rotor", "hub"), c, [(3.46, 0.0), (3.46, 0.30), (3.52, 0.36), (3.70, 0.36), (3.76, 0.30), (3.76, 0.0)], 48, x=MX, z=MY, axis="Z", mat="steel")
    # bifilar vibration absorber on top
    lathe(nm(P, "Rotor", "bifbase"), c, [(3.76, 0.0), (3.76, 0.16), (3.92, 0.14), (3.98, 0.10), (3.98, 0.0)], 32, x=MX, z=MY, axis="Z", mat="steel")
    for i in range(4):
        a = 90 * i
        arm = box(nm(P, "Rotor", "bifarm%d" % i), c, (0.55, 0.10, 0.06), (MX + 0.30, MY, 3.90), mat="steel", bev=0.015)
        wt = cyl_between(nm(P, "Rotor", "bifwt%d" % i), c, (MX + 0.58, MY - 0.13, 3.90), (MX + 0.58, MY + 0.13, 3.90), 0.075, 20, mat="jgsdf_plain")
        for o in (arm, wt): about(o, hub, (0, 0, 1), a)

def build_tail_rotor(c):
    P = "RotorTail"
    pos = Vector((-0.40, 7.98, 3.66)); axis = Vector((-math.cos(R(20)), 0, math.sin(R(20))))
    objs = []
    for i in range(4):
        objs.append(blade(c, P, "tblade%d" % i, 0.20, 1.68, lambda r: 0.26, lambda r: 0.10, lambda r: 4.0 - 4.0 * r / 1.68,
                          lambda r: 0.0, lambda r: 0.0, (0, 0, 0), 90 * i, n=14, nfoil=24))
    objs.append(lathe(nm(P, "Rotor", "thub"), c, [(-0.10, 0.0), (-0.10, 0.14), (0.06, 0.16), (0.12, 0.08), (0.14, 0.0)], 32, x=0, z=0, axis="Z", mat="steel"))
    for i in range(4):
        o = box(nm(P, "Rotor", "tyoke%d" % i), c, (0.26, 0.08, 0.06), (0.16, 0, 0), mat="steel", bev=0.01)
        about(o, (0, 0, 0), (0, 0, 1), 90 * i); objs.append(o)
    Mx = Matrix.Translation(pos) @ axis.to_track_quat('Z', 'Y').to_matrix().to_4x4()
    for o in objs: o.matrix_basis = Mx @ o.matrix_basis
    return pos, axis

def build_heli_details(c):
    P = "Body"
    # wire-strike cutters
    prism(nm(P, "Hull", "wsc_top"), c, [(-4.45, 2.42), (-3.85, 2.42), (-3.85, 2.95), (-3.95, 2.97)], 0.03, x=0, mat="steel", bev=0.003)
    prism(nm(P, "Hull", "wsc_low"), c, [(-7.10, 0.86), (-6.55, 0.70), (-6.55, 0.62), (-7.15, 0.46)], 0.03, x=0, mat="steel", bev=0.003)
    # pitot tubes, FLIR, searchlight
    for side in (1, -1):
        cyl_between(nm(P, "Hull", "pitot"), c, (side * 0.32, -6.15, 2.22), (side * 0.32, -6.75, 2.32), 0.014, 10, mat="steel")
        cyl_between(nm(P, "Hull", "wiper"), c, (side * 0.42, -7.28, 1.58), (side * 0.30, -6.62, 1.98), 0.008, 8, mat="dark")
    cyl_between(nm(P, "Hull", "flirstem"), c, (0, -7.02, 0.86), (0, -7.02, 0.74), 0.06, 16, mat="jgsdf_plain")
    lathe(nm(P, "Hull", "flir"), c, [(0.74, 0.0), (0.74, 0.10), (0.68, 0.16), (0.58, 0.17), (0.48, 0.14), (0.42, 0.06), (0.41, 0.0)], 32, x=0, z=-7.02, axis="Z", mat="jgsdf_plain")
    box(nm(P, "Glass", "flirlens"), c, (0.12, 0.03, 0.10), (0, -7.18, 0.57), mat="glass", bev=0.0)
    lathe(nm(P, "Hull", "searchcup"), c, [(0.62, 0.0), (0.62, 0.15), (0.50, 0.17), (0.46, 0.15), (0.46, 0.0)], 32, x=0, z=-5.6, axis="Z", mat="steel")
    lathe(nm(P, "Neon", "searchlens"), c, [(0.47, 0.0), (0.47, 0.145), (0.455, 0.0)], 32, x=0, z=-5.6, axis="Z", mat="neon_white")
    # nav / beacon lights
    lathe(nm(P, "Neon", "nav_port"), c, [(2.40, 0.0), (2.40, 0.05), (2.46, 0.0)], 16, x=1.05, z=-4.85, axis="Z", mat="neon_red")
    lathe(nm(P, "Neon", "nav_stbd"), c, [(2.40, 0.0), (2.40, 0.05), (2.46, 0.0)], 16, x=-1.05, z=-4.85, axis="Z", mat="neon_green")
    lathe(nm(P, "Neon", "beacon_top"), c, [(4.36, 0.0), (4.36, 0.07), (4.45, 0.05), (4.48, 0.0)], 20, x=0, z=8.35, axis="Z", mat="neon_red")
    lathe(nm(P, "Neon", "beacon_low"), c, [(0.66, 0.0), (0.66, 0.07), (0.57, 0.05), (0.55, 0.0)], 20, x=0, z=-1.2, axis="Z", mat="neon_red")
    box(nm(P, "Neon", "tail_white"), c, (0.06, 0.04, 0.08), (0, 8.55, 3.9), mat="neon_white", bev=0.0)
    # antennas
    prism(nm(P, "Hull", "ant_top"), c, [(1.30, 3.02), (1.62, 3.02), (1.55, 3.32), (1.45, 3.32)], 0.025, x=0, mat="dark", bev=0.002)
    prism(nm(P, "Hull", "ant_low"), c, [(-2.8, 0.62), (-2.4, 0.62), (-2.48, 0.36), (-2.6, 0.36)], 0.025, x=0, mat="dark", bev=0.002)
    cyl_between(nm(P, "Hull", "whip"), c, (0, 4.2, 2.66), (0.0, 5.6, 3.05), 0.01, 8, mat="dark")
    # rescue hoist over the starboard door
    box_between(nm(P, "Hull", "hoistarm"), c, (-0.70, -3.20, 2.62), (-1.52, -3.20, 2.50), 0.14, 0.12, mat="jgsdf_plain", bev=0.02)
    lathe(nm(P, "Hull", "hoistdrum"), c, [(-1.40, 0.0), (-1.40, 0.13), (-1.36, 0.16), (-1.68, 0.16), (-1.72, 0.12), (-1.72, 0.0)], 28, x=-3.20, z=2.47, axis="X", mat="jgsdf_plain")
    cyl_between(nm(P, "Hull", "hoistcable"), c, (-1.62, -3.20, 2.33), (-1.62, -3.20, 1.95), 0.008, 6, mat="steel")
    revolve(nm(P, "Hull", "hoisthook"), c, [(-0.05, 0.05), (-0.05, 0.075), (0.05, 0.075), (0.05, 0.05)], 16, x=-1.62, z=1.88, axis="X", mat="paint_yellow")
    # hinomaru roundels on both sides of the boom (white ring, red disc)
    for side in (1, -1):
        for (a, b, r, kind, tag) in ((-0.010, 0.0, 0.31, "paint_white", "w"), (-0.016, -0.008, 0.25, "paint_red", "r")):
            sh = thin_shell("tR", c, 3.9, 5.3, a, b, kind)
            cutter = cylx("tCyl", c, r, 0.55, 4.6, 2.30, x=side * 0.48, segs=56)
            mod = sh.modifiers.new("b", 'BOOLEAN'); mod.operation = 'INTERSECT'; mod.object = cutter; mod.solver = 'EXACT'
            HQ["_apply"](sh, mod); bpy.data.objects.remove(cutter, do_unlink=True)
            sh.name = nm(P, "Hull", "roundel_%s%d" % (tag, side)); sh["bev"] = 0.0
    # rivet strips / panel straps along the cabin and boom
    for side in (1, -1):
        for yy in (-4.75, -2.15, 0.6):
            box(nm(P, "Hull", "frame"), c, (0.012, 0.035, 1.25), (side * 1.172, yy, 1.45), mat="jgsdf", bev=0.004)
        box(nm(P, "Hull", "fuelcap"), c, (0.02, 0.16, 0.16), (side * 1.13, 0.4, 1.05), mat="steel", bev=0.01)

def build_heli_interior(c):
    P = "Body"
    box(nm(P, "Cabin", "floor"), c, (2.22, 5.70, 0.05), (0, -2.10, 0.735), mat="deck", bev=0.006)
    box(nm(P, "Cabin", "ckfloor"), c, (1.75, 2.20, 0.05), (0, -6.0, 0.80), mat="deck", bev=0.006)
    for k in range(18):
        box(nm(P, "Cabin", "strip%d" % k), c, (2.0, 0.035, 0.012), (0, -4.70 + k * 0.30, 0.765), mat="steel", bev=0.003)
    # cockpit bulkhead wings
    for side in (1, -1):
        box(nm(P, "Cabin", "bulk"), c, (0.52, 0.05, 1.55), (side * 0.86, -4.78, 1.55), mat="interior", bev=0.01)
    # pilot seats
    for side in (1, -1):
        x = side * 0.50; y = -5.35
        box(nm(P, "Cabin", "seatbase"), c, (0.42, 0.42, 0.30), (x, y, 0.95), mat="jgsdf_plain", bev=0.02)
        box(nm(P, "Cabin", "seatpan"), c, (0.50, 0.50, 0.10), (x, y - 0.02, 1.15), mat="seat", bev=0.04)
        box(nm(P, "Cabin", "seatback"), c, (0.50, 0.10, 0.70), (x, y + 0.27, 1.52), mat="seat", bev=0.04, rot=(R(-12), 0, 0))
        box(nm(P, "Cabin", "armour"), c, (0.56, 0.05, 0.85), (x, y + 0.36, 1.50), mat="polymer_od", bev=0.015, rot=(R(-12), 0, 0))
        for sx in (1, -1):
            box(nm(P, "Cabin", "wing"), c, (0.04, 0.55, 0.45), (x + sx * 0.29, y + 0.05, 1.32), mat="polymer_od", bev=0.012)
        box(nm(P, "Cabin", "headrest"), c, (0.30, 0.10, 0.20), (x, y + 0.36, 2.0), mat="seat", bev=0.03)
        for sx in (1, -1):
            box(nm(P, "Cabin", "harness"), c, (0.05, 0.015, 0.55), (x + sx * 0.12, y + 0.20, 1.48), mat="fabric_black", bev=0.002, rot=(R(-12), 0, 0))
        cyl_between(nm(P, "Cabin", "cyclic"), c, (x, -5.95, 0.82), (x, -5.85, 1.25), 0.02, 12, mat="steel")
        box(nm(P, "Cabin", "cyclicgrip"), c, (0.05, 0.06, 0.14), (x, -5.85, 1.30), mat="rubber", bev=0.015)
        cyl_between(nm(P, "Cabin", "collective"), c, (x + side * 0.30, -5.15, 0.95), (x + side * 0.31, -5.60, 1.10), 0.02, 12, mat="steel")
        box(nm(P, "Cabin", "pedal"), c, (0.10, 0.06, 0.16), (x - 0.12, -6.42, 0.95), mat="steel", bev=0.01, rot=(R(-20), 0, 0))
        box(nm(P, "Cabin", "pedal"), c, (0.10, 0.06, 0.16), (x + 0.12, -6.42, 0.95), mat="steel", bev=0.01, rot=(R(-20), 0, 0))
    # instrument panel, glareshield, screens
    box(nm(P, "Cabin", "panel"), c, (1.70, 0.10, 0.52), (0, -6.56, 1.40), mat="polymer", bev=0.015, rot=(R(-14), 0, 0))
    box(nm(P, "Cabin", "glare"), c, (1.72, 0.36, 0.05), (0, -6.66, 1.68), mat="polymer", bev=0.015)
    for x in (-0.66, -0.34, 0.34, 0.66):
        box(nm(P, "Neon", "mfd"), c, (0.25, 0.012, 0.21), (x, -6.50, 1.43), mat="screen", bev=0.0, rot=(R(-14), 0, 0))
        box(nm(P, "Cabin", "bezel"), c, (0.30, 0.02, 0.26), (x, -6.508, 1.43), mat="polymer", bev=0.006, rot=(R(-14), 0, 0))
    box(nm(P, "Cabin", "console"), c, (0.34, 1.25, 0.40), (0, -5.75, 0.98), mat="polymer", bev=0.02)
    box(nm(P, "Cabin", "overhead"), c, (0.60, 0.90, 0.10), (0, -5.55, 2.27), mat="polymer", bev=0.015)
    for k in range(10):
        cyl_between(nm(P, "Cabin", "knob%d" % k), c, (-0.12 + (k % 5) * 0.06, -6.0 + (k // 5) * 0.3, 1.18), (-0.12 + (k % 5) * 0.06, -6.0 + (k // 5) * 0.3, 1.21), 0.014, 10, mat="steel")
    # troop seats: rear row facing forward + two gunner seats facing out
    def troop_seat(x, y, yaw):
        objs = [box(nm(P, "Cabin", "tpan"), c, (0.46, 0.42, 0.06), (0, -0.02, 1.16), mat="seat", bev=0.02),
                box(nm(P, "Cabin", "tback"), c, (0.46, 0.05, 0.56), (0, 0.20, 1.50), mat="seat", bev=0.02)]
        for sx in (1, -1):
            objs.append(cyl_between(nm(P, "Cabin", "tleg"), c, (sx * 0.21, -0.18, 0.76), (sx * 0.21, -0.18, 1.14), 0.016, 10, mat="steel"))
            objs.append(cyl_between(nm(P, "Cabin", "tpost"), c, (sx * 0.23, 0.24, 0.76), (sx * 0.23, 0.24, 2.30), 0.018, 10, mat="steel"))
        objs.append(cyl_between(nm(P, "Cabin", "tbar"), c, (-0.24, 0.24, 1.80), (0.24, 0.24, 1.80), 0.016, 10, mat="steel"))
        for o in objs:
            o.matrix_basis = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(R(yaw), 4, 'Z') @ o.matrix_basis
    for x in (-0.84, -0.29, 0.29, 0.84):
        troop_seat(x, 0.62, 0)
    troop_seat(0.55, -4.35, 90)
    troop_seat(-0.55, -4.35, -90)
    # ceiling quilting, grab rails, combat lights
    for i in range(6):
        for side in (1, -1):
            box(nm(P, "Cabin", "quilt"), c, (0.86, 0.86, 0.04), (side * 0.46, -4.25 + i * 0.9, 2.355), mat="fabric_black", bev=0.03)
    for side in (1, -1):
        cyl_between(nm(P, "Cabin", "rail"), c, (side * 0.62, -4.4, 2.25), (side * 0.62, 0.5, 2.25), 0.018, 10, mat="steel")
    for yy in (-3.6, -1.9, -0.2):
        box(nm(P, "Neon", "domelight"), c, (0.16, 0.10, 0.03), (0, yy, 2.31), mat="neon_red", bev=0.0)
    lathe(nm(P, "Cabin", "extinguisher"), c, [(1.0, 0.0), (1.0, 0.07), (1.45, 0.07), (1.52, 0.04), (1.58, 0.0)], 20, x=0.95, z=0.86, axis="Z", mat="paint_red")
    # door guns (M240-style) on pintles in the gunner windows, pointing outboard
    for side in (1, -1):
        def gx(v): return side * v
        cyl_between(nm(P, "Cabin", "pintle"), c, (gx(0.78), -4.42, 0.78), (gx(0.82), -4.42, 1.62), 0.035, 14, mat="jgsdf_plain")
        box_between(nm(P, "Cabin", "gunarm"), c, (gx(0.80), -4.42, 1.62), (gx(1.02), -4.42, 1.68), 0.06, 0.05, mat="jgsdf_plain", bev=0.01)
        box_between(nm(P, "Cabin", "receiver"), c, (gx(0.86), -4.42, 1.76), (gx(1.30), -4.42, 1.76), 0.10, 0.14, mat="parker", bev=0.012)
        box_between(nm(P, "Cabin", "topcover"), c, (gx(0.95), -4.42, 1.85), (gx(1.25), -4.42, 1.85), 0.09, 0.04, mat="parker", bev=0.008)
        cyl_between(nm(P, "Cabin", "barrel"), c, (gx(1.30), -4.42, 1.76), (gx(1.86), -4.42, 1.76), 0.022, 16, mat="parker")
        cyl_between(nm(P, "Cabin", "gasblock"), c, (gx(1.55), -4.42, 1.72), (gx(1.62), -4.42, 1.72), 0.03, 12, mat="parker")
        cyl_between(nm(P, "Cabin", "flash"), c, (gx(1.86), -4.42, 1.76), (gx(1.96), -4.42, 1.76), 0.032, 16, mat="parker")
        for dy in (-0.07, 0.07):
            box_between(nm(P, "Cabin", "spade"), c, (gx(0.86), -4.42 + dy, 1.76), (gx(0.74), -4.42 + dy, 1.70), 0.03, 0.12, mat="polymer", bev=0.008)
        box(nm(P, "Cabin", "ammocan"), c, (0.10, 0.26, 0.18), (gx(1.02), -4.60, 1.62), mat="jgsdf_plain", bev=0.01)
        box_between(nm(P, "Cabin", "chute"), c, (gx(1.02), -4.52, 1.70), (gx(1.06), -4.46, 1.76), 0.06, 0.03, mat="polymer", bev=0.005)

def run_heli(bake, size, S=S_DEFAULT, do_prev=True):
    c = coll("TLN_Kestrel"); clear_coll(c)
    MX, MY = build_heli(c)
    build_heli_details(c)
    build_heli_interior(c)
    build_main_rotor(c, MX, MY)
    tpos, taxis = build_tail_rotor(c)
    for o in [o for o in c.objects if o.name.startswith("t") and "__" not in o.name]:
        bpy.data.objects.remove(o, do_unlink=True)
    pivots = {
        "Body": {"pos": (0, 0, 0)},
        "RotorMain": {"pos": (MX, MY, 3.62), "axis": (0, 0, 1), "kind": "spin", "radius": 8.18},
        "RotorTail": {"pos": tuple(tpos), "axis": tuple(taxis), "kind": "spin", "radius": 1.68},
        "DoorL": {"pos": (1.21, -3.18, 1.50), "kind": "slide", "travel": (0, 1.95, 0)},
        "DoorR": {"pos": (-1.21, -3.18, 1.50), "kind": "slide", "travel": (0, 1.95, 0)},
    }
    anchors = {}
    for i, x in enumerate((-0.84, -0.29, 0.29, 0.84)):
        anchors["Seat%d" % (i + 1)] = {"pos": (x, 0.55, 1.20), "look": (0, -1, 0)}
    anchors["Gunner1"] = {"pos": (0.55, -4.35, 1.20), "look": (1, 0, 0)}
    anchors["Gunner2"] = {"pos": (-0.55, -4.35, 1.20), "look": (-1, 0, 0)}
    anchors["Pilot"] = {"pos": (-0.50, -5.35, 1.20), "look": (0, -1, 0), "kind": "crew"}
    anchors["CoPilot"] = {"pos": (0.50, -5.35, 1.20), "look": (0, -1, 0), "kind": "crew"}
    anchors["BoardL"] = {"pos": (1.9, -3.2, 0.0), "look": (-1, 0, 0), "kind": "board"}
    anchors["BoardR"] = {"pos": (-1.9, -3.2, 0.0), "look": (1, 0, 0), "kind": "board"}
    info, final = finish_vehicle(c, "TLN_Kestrel", S, pivots, size=size, bake=bake, anchors=anchors)
    prev = []
    if do_prev:
        for o in final:
            if o.get("part") == "DoorL": o.location.y += 1.95 * S      # show the cabin through the open door
        V = [("front", (0.85, -1.0, 0.32), 0.78, (0, 0, -0.6 * S), 35), ("rear", (-1.0, 0.9, 0.55), 0.85, (0, 0, -0.6 * S), 35),
             ("side", (1.0, 0.0, 0.06), 0.95, (0, 0, -0.6 * S), 35), ("cabin", (1.0, 0.1, 0.18), 0.30, (0, -2.6 * S, -0.7 * S), 30),
             ("nose", (0.35, -1.0, 0.18), 0.42, (0, -5.5 * S, -0.9 * S), 35)]
        prev = previews(c, "TLN_Kestrel", V, engine="CYCLES" if bake else ("CYCLES" if IS_WIN else "BLENDER_WORKBENCH"))
    return info, prev



# ================================================================ HMV: JGSDF high-mobility vehicle (Humvee-style)
# Right-hand drive (Japan): the driver sits on the right (-X). Wheels: r 0.465, centres x +-0.88, y +-1.65.
WR, WX, WY = 0.465, 0.88, 1.65

def build_wheel(c, part, x, y):
    side = 1 if x > 0 else -1
    def X(a): return x + side * a          # a > 0 = outboard
    prof = [(-0.165, 0.29), (-0.165, 0.40), (-0.155, 0.43), (-0.13, 0.455), (-0.09, 0.465), (0.09, 0.465), (0.13, 0.455), (0.155, 0.43), (0.165, 0.40), (0.165, 0.29)]
    lathe(nm(part, "Wheel", "tire"), c, [(X(a), r) for (a, r) in prof], 72, x=y, z=WR, axis="X", mat="tire", bev=0.0)
    # sidewall ring + chevron tread lugs
    for i in range(40):
        ang = 360.0 * i / 40
        for row in (-1, 1):
            lug = box(nm(part, "Wheel", "lug"), c, (0.12, 0.085, 0.022), (X(row * 0.07), y, WR + 0.468), mat="tire", bev=0.006,
                      rot=(0, 0, R(row * 18)))
            about(lug, (x, y, WR), (1, 0, 0), ang + (4.5 if row > 0 else 0))
    # rim: dish, beadlock ring, hub, lug nuts
    rim = [(-0.13, 0.0), (-0.13, 0.12), (-0.10, 0.15), (-0.06, 0.16), (0.02, 0.26), (0.10, 0.29), (0.14, 0.30), (0.14, 0.285), (0.10, 0.27), (0.04, 0.24), (0.02, 0.0)]
    lathe(nm(part, "Wheel", "rim"), c, [(X(a), r) for (a, r) in rim], 56, x=y, z=WR, axis="X", mat="jgsdf_plain", bev=0.0)
    revolve(nm(part, "Wheel", "beadlock"), c, [(X(0.13), 0.255), (X(0.13), 0.305), (X(0.16), 0.305), (X(0.16), 0.255)], 56, x=y, z=WR, axis="X", mat="jgsdf_plain")
    for i in range(12):
        bo = cylx(nm(part, "Wheel", "bolt"), c, 0.012, 0.03, y, WR + 0.28, x=X(0.17), segs=8, mat="steel")
        about(bo, (x, y, WR), (1, 0, 0), 30 * i)
    lathe(nm(part, "Wheel", "hub"), c, [(X(0.0), 0.0), (X(0.0), 0.10), (X(0.06), 0.095), (X(0.09), 0.06), (X(0.10), 0.0)], 28, x=y, z=WR, axis="X", mat="steel")
    for i in range(8):
        nut = cylx(nm(part, "Wheel", "nut"), c, 0.016, 0.04, y, WR + 0.13, x=X(0.03), segs=6, mat="steel")
        about(nut, (x, y, WR), (1, 0, 0), 45 * i)
    cylx(nm(part, "Wheel", "ctis"), c, 0.012, 0.10, y + 0.05, WR + 0.05, x=X(0.12), segs=8, mat="steel")

def build_hmv(c):
    P = "Body"
    # ---- lower tub: solid body shell, hollow crew / cargo area, wheel wells
    tub = prism_y(nm(P, "Body", "tub"), c, rpoly([(-1.02, 0.55, 0.03), (1.02, 0.55, 0.03), (1.08, 0.64, 0.02), (1.08, 1.17, 0.02), (-1.08, 1.17, 0.02), (-1.08, 0.64, 0.02)], 4),
                  -2.36, 2.42, mat="jgsdf", bev=0.0)
    cut(tub, box("tIn", c, (1.94, 3.28, 0.80), (0, 0.80, 1.06), mat="interior", bev=0.0))   # crew + cargo hollow
    for wy in (-WY, WY):
        for side in (1, -1):
            arch = [(wy - 0.64, 0.20, 0.0), (wy + 0.64, 0.20, 0.0), (wy + 0.64, 1.04, 0.20), (wy - 0.64, 1.04, 0.20)]
            cut(tub, prism("tArch", c, rpoly(arch, 6), 0.50, x=side * 0.95, mat="dark", bev=0.0))
    # door openings
    for side in (1, -1):
        for (ya, yb) in ((-0.70, 0.18), (0.26, 1.10)):
            cut(tub, box("tDO", c, (0.30, yb - ya, 0.60), (side * 1.02, (ya + yb) / 2, 0.93), mat="jgsdf", bev=0.0))
    # ---- hood: lofted, crowned centre, sloping down to the grille
    rings = []
    for k in range(12):
        f = k / 11; y = -2.32 + (1.52) * f
        top = 1.235 + 0.075 * f; side_t = 1.17 + 0.03 * f
        rings.append([(xx, y, zz) for (xx, zz) in rpoly([(-1.085, 1.10, 0.0), (1.085, 1.10, 0.0), (1.085, side_t, 0.03), (0.58, top, 0.08), (-0.58, top, 0.08), (-1.085, side_t, 0.03)], 4)])
    loft_rings(nm(P, "Body", "hood"), c, rings, mat="jgsdf", bev=0.0)
    box(nm(P, "Body", "cowl"), c, (2.10, 0.14, 0.06), (0, -0.74, 1.30), mat="jgsdf", bev=0.02)
    for side in (1, -1):
        box(nm(P, "Body", "latch"), c, (0.05, 0.16, 0.02), (side * 0.80, -2.18, 1.22), mat="rubber", bev=0.006, rot=(R(-12), 0, 0))
        box(nm(P, "Body", "hinge"), c, (0.10, 0.05, 0.04), (side * 0.75, -0.80, 1.31), mat="steel", bev=0.01)
    # ---- grille, lights, bumper, winch
    grille = box(nm(P, "Body", "grille"), c, (1.70, 0.06, 0.50), (0, -2.37, 0.92), mat="jgsdf", bev=0.015)
    for i in range(9):
        cut(grille, box("tSlot", c, (0.045, 0.08, 0.36), (-0.32 + i * 0.08, -2.40, 0.92), bev=0.0))
    box(nm(P, "Body", "radiator"), c, (0.80, 0.02, 0.38), (0, -2.33, 0.92), mat="dark", bev=0.0)
    for side in (1, -1):
        cut(grille, cyl_between("tHL", c, (side * 0.62, -2.45, 0.93), (side * 0.62, -2.30, 0.93), 0.105, 32))
        revolve(nm(P, "Body", "bezel"), c, [(-2.42, 0.095), (-2.42, 0.12), (-2.38, 0.12), (-2.38, 0.095)], 40, x=side * 0.62, z=0.93, axis="Y", mat="steel")
        lathe(nm(P, "Neon", "headlight"), c, [(-2.39, 0.0), (-2.39, 0.09), (-2.37, 0.0)], 32, x=side * 0.62, z=0.93, axis="Y", mat="neon_white")
        box(nm(P, "Neon", "turn"), c, (0.10, 0.03, 0.06), (side * 0.93, -2.36, 1.12), mat="neon_amber", bev=0.0)
        box(nm(P, "Body", "blackout"), c, (0.10, 0.06, 0.07), (side * 0.93, -2.36, 1.04), mat="jgsdf_plain", bev=0.01)
        revolve(nm(P, "Body", "shackle"), c, [(side * 0.62 - 0.02, 0.05), (side * 0.62 - 0.02, 0.07), (side * 0.62 + 0.02, 0.07), (side * 0.62 + 0.02, 0.05)],
                20, x=-2.56, z=0.55, axis="X", mat="steel")
    box(nm(P, "Body", "bumper"), c, (2.08, 0.18, 0.22), (0, -2.47, 0.58), mat="jgsdf_plain", bev=0.02)
    for side in (1, -1):
        box(nm(P, "Body", "bumperarm"), c, (0.10, 0.30, 0.12), (side * 0.45, -2.30, 0.58), mat="jgsdf_plain", bev=0.01)
    lathe(nm(P, "Body", "winch"), c, [(-0.32, 0.0), (-0.32, 0.10), (-0.28, 0.10), (-0.28, 0.075), (0.28, 0.075), (0.28, 0.10), (0.32, 0.10), (0.32, 0.0)], 32, x=-2.47, z=0.36, axis="X", mat="jgsdf_plain")
    box(nm(P, "Body", "fairlead"), c, (0.26, 0.06, 0.10), (0, -2.58, 0.40), mat="steel", bev=0.01)
    box(nm(P, "Body", "plate_f"), c, (0.34, 0.012, 0.12), (0.62, -2.565, 0.58), mat="paint_white", bev=0.004)
    # ---- windshield frame + glass (raked)
    rake = R(14)
    def ws(xc, w):
        g = box(nm(P, "Glass", "windshield"), c, (w, 0.012, 0.50), (xc, -0.73, 1.57), mat="glass", bev=0.0, rot=(-rake, 0, 0))
        g["bev"] = 0.0
    ws(0.52, 0.86); ws(-0.52, 0.86)
    for xc in (-1.02, 0.0, 1.02):
        box(nm(P, "Body", "wspost"), c, (0.07 if xc else 0.10, 0.07, 0.58), (xc, -0.73, 1.57), mat="jgsdf", bev=0.012, rot=(-rake, 0, 0))
    box(nm(P, "Body", "wsbottom"), c, (2.10, 0.08, 0.07), (0, -0.79, 1.31), mat="jgsdf", bev=0.012)
    box(nm(P, "Body", "wstop"), c, (2.10, 0.09, 0.07), (0, -0.66, 1.83), mat="jgsdf", bev=0.012)
    for side in (1, -1):
        cyl_between(nm(P, "Body", "wiper"), c, (side * 0.30, -0.78, 1.34), (side * 0.62, -0.70, 1.70), 0.008, 8, mat="dark")
    # ---- roof, pillars, turret ring, rear wall
    roof = box(nm(P, "Body", "roof"), c, (2.12, 1.86, 0.07), (0, 0.22, 1.865), mat="jgsdf", bev=0.025)
    cut(roof, cyl_between("tRing", c, (0, 0.50, 1.7), (0, 0.50, 2.0), 0.48, 48))
    revolve(nm(P, "Body", "ring"), c, [(1.86, 0.48), (1.86, 0.58), (1.96, 0.58), (1.96, 0.48)], 64, x=0, z=0.50, axis="Z", mat="jgsdf_plain")
    for k in range(12):
        bo = cyl_between(nm(P, "Body", "ringbolt"), c, (0.53, 0.50, 1.96), (0.53, 0.50, 1.98), 0.012, 6, mat="steel")
        about(bo, (0, 0.50, 0), (0, 0, 1), 30 * k)
    box(nm(P, "Body", "pintle"), c, (0.10, 0.10, 0.20), (0, -0.04, 2.02), mat="jgsdf_plain", bev=0.015)
    for side in (1, -1):
        for yy in (0.22, 1.13):
            box(nm(P, "Body", "pillar"), c, (0.07, 0.08, 0.70), (side * 1.045, yy, 1.50), mat="jgsdf", bev=0.012)
        box(nm(P, "Body", "drip"), c, (0.03, 1.86, 0.03), (side * 1.07, 0.22, 1.83), mat="jgsdf", bev=0.008)
    box(nm(P, "Body", "rearwall"), c, (2.12, 0.06, 0.66), (0, 1.15, 1.51), mat="jgsdf", bev=0.01)
    box(nm(P, "Glass", "rearwin"), c, (0.70, 0.07, 0.26), (0, 1.15, 1.60), mat="glass", bev=0.0)
    # ---- canvas canopy over the cargo bed (open at the back), bows, rolled flap, tailgate
    rings_o = [se_ring(y, 1.16, 1.84, 1.075, 1.17, 6.0, 8.0, n=40) for y in [1.18 + k * 0.1 for k in range(13)]]
    can = loft_rings(nm(P, "Body", "canvas"), c, rings_o, mat="canvas", bev=0.0)
    cut(can, loft_rings("tCi", c, [se_ring(y, 1.05, 1.80, 1.035, 1.17, 6.0, 8.0, n=40) for y in (1.25, 2.6)], mat="interior", bev=0.0))
    for yy in (1.30, 1.85, 2.38):
        bow = [se_ring(yy + d, 1.16, 1.855, 1.085, 1.17, 6.0, 8.0, n=40) for d in (-0.02, 0.02)]
        b = loft_rings(nm(P, "Body", "bow"), c, bow, mat="jgsdf_plain", bev=0.0)
        cut(b, loft_rings("tBi", c, [se_ring(yy + d, 1.0, 1.82, 1.05, 1.17, 6.0, 8.0, n=40) for d in (-0.1, 0.1)], bev=0.0))
    lathe(nm(P, "Body", "rollflap"), c, [(-0.96, 0.0), (-0.96, 0.07), (0.96, 0.07), (0.96, 0.0)], 20, x=2.36, z=1.78, axis="X", mat="canvas")
    for side in (1, -1):
        box(nm(P, "Body", "strap"), c, (0.04, 0.012, 0.16), (side * 0.6, 2.42, 1.74), mat="fabric_black", bev=0.003)
    box(nm(P, "Body", "tailgate"), c, (1.94, 0.06, 0.48), (0, 2.42, 0.93), mat="jgsdf", bev=0.015)
    for side in (1, -1):
        box(nm(P, "Neon", "tail"), c, (0.12, 0.02, 0.10), (side * 0.96, 2.435, 0.98), mat="neon_red", bev=0.0)
        box(nm(P, "Body", "tailhouse"), c, (0.16, 0.05, 0.16), (side * 0.96, 2.42, 0.98), mat="jgsdf_plain", bev=0.01)
        box(nm(P, "Body", "step"), c, (0.30, 0.16, 0.03), (side * 0.55, 2.52, 0.50), mat="deck", bev=0.006)
    box(nm(P, "Body", "plate_r"), c, (0.34, 0.012, 0.12), (-0.40, 2.45, 0.75), mat="paint_white", bev=0.004)
    box(nm(P, "Body", "pintlehook"), c, (0.10, 0.12, 0.10), (0, 2.50, 0.58), mat="steel", bev=0.015)
    # spare tyre on the tailgate (left), jerry cans (right)
    lathe(nm(P, "Body", "spare"), c, [(2.47, 0.20), (2.47, 0.36), (2.49, 0.39), (2.59, 0.39), (2.61, 0.36), (2.61, 0.20)], 56, x=0.55, z=1.20, axis="Y", mat="tire")
    lathe(nm(P, "Body", "sparehub"), c, [(2.48, 0.0), (2.48, 0.20), (2.60, 0.20), (2.60, 0.0)], 32, x=0.55, z=1.20, axis="Y", mat="jgsdf_plain")
    for k, xx in enumerate((-0.72, -0.44)):
        box(nm(P, "Body", "jerry%d" % k), c, (0.17, 0.30, 0.46), (xx, 2.62, 1.05), mat="jgsdf_plain", bev=0.03)
        box(nm(P, "Body", "jerrycap%d" % k), c, (0.05, 0.05, 0.05), (xx + 0.05, 2.62, 1.30), mat="steel", bev=0.01)
        box(nm(P, "Body", "jerrystrap%d" % k), c, (0.19, 0.32, 0.03), (xx, 2.62, 1.12), mat="fabric_black", bev=0.005)
    # ---- mirrors, antennas, steps
    for side in (1, -1):
        cyl_between(nm(P, "Body", "mirrorarm"), c, (side * 1.07, -0.74, 1.40), (side * 1.30, -0.86, 1.46), 0.014, 10, mat="steel")
        box(nm(P, "Body", "mirror"), c, (0.05, 0.17, 0.25), (side * 1.32, -0.86, 1.50), mat="polymer", bev=0.012)
        box(nm(P, "Glass", "mirrorface"), c, (0.012, 0.15, 0.22), (side * 1.32, -0.888, 1.50), mat="glass", bev=0.0)
        cyl_between(nm(P, "Body", "antbase"), c, (side * 0.98, 2.30, 1.84), (side * 0.98, 2.30, 1.95), 0.03, 12, mat="dark")
        cyl_between(nm(P, "Body", "whip"), c, (side * 0.98, 2.30, 1.95), (side * 0.98, 2.10, 3.0), 0.006, 6, mat="dark")
        box(nm(P, "Body", "sidestep"), c, (0.16, 1.70, 0.035), (side * 1.12, 0.20, 0.55), mat="deck", bev=0.008)
        for yy in (-0.5, 0.9):
            box(nm(P, "Body", "stepbracket"), c, (0.06, 0.06, 0.08), (side * 1.07, yy, 0.58), mat="jgsdf_plain", bev=0.008)
    # ---- underbody: frame, axles, diffs, arms, shocks, exhaust, tank
    for side in (1, -1):
        box(nm(P, "Body", "rail"), c, (0.10, 4.50, 0.14), (side * 0.45, 0.05, 0.47), mat="jgsdf_plain", bev=0.01)
    for wy in (-WY, WY):
        lathe(nm(P, "Body", "diff"), c, [(wy + a, r) for (a, r) in ((-0.22, 0.0), (-0.22, 0.10), (-0.10, 0.17), (0.10, 0.17), (0.18, 0.10), (0.18, 0.0))], 24, x=0, z=WR, axis="Y", mat="jgsdf_plain")
        for side in (1, -1):
            cyl_between(nm(P, "Body", "halfshaft"), c, (side * 0.15, wy, WR), (side * 0.70, wy, WR), 0.035, 14, mat="steel")
            box_between(nm(P, "Body", "lowerarm"), c, (side * 0.30, wy - 0.15, 0.36), (side * 0.72, wy, 0.33), 0.08, 0.05, mat="jgsdf_plain", bev=0.01)
            box_between(nm(P, "Body", "upperarm"), c, (side * 0.32, wy - 0.12, 0.66), (side * 0.70, wy, 0.66), 0.07, 0.05, mat="jgsdf_plain", bev=0.01)
            cyl_between(nm(P, "Body", "shock"), c, (side * 0.62, wy + 0.18, 0.36), (side * 0.55, wy + 0.18, 0.86), 0.04, 14, mat="paint_yellow")
            cyl_between(nm(P, "Body", "shockbody"), c, (side * 0.61, wy + 0.18, 0.55), (side * 0.55, wy + 0.18, 0.86), 0.05, 14, mat="jgsdf_plain")
    cyl_between(nm(P, "Body", "exhaust"), c, (-0.55, -1.0, 0.40), (-0.70, 2.30, 0.42), 0.035, 14, mat="hot_metal")
    lathe(nm(P, "Body", "muffler"), c, [(0.20, 0.0), (0.20, 0.10), (0.25, 0.12), (0.95, 0.12), (1.0, 0.10), (1.0, 0.0)], 24, x=-0.62, z=0.42, axis="Y", mat="hot_metal")
    box(nm(P, "Body", "tank"), c, (0.50, 0.70, 0.26), (0.55, 0.55, 0.42), mat="jgsdf_plain", bev=0.03)
    box(nm(P, "Body", "skid"), c, (1.0, 1.20, 0.03), (0, -1.65, 0.30), mat="jgsdf_plain", bev=0.01)
    # ---- doors (hinged at the front edge, open outward)
    for (part, side, ya, yb) in (("DoorFL", 1, -0.70, 0.18), ("DoorFR", -1, -0.70, 0.18), ("DoorRL", 1, 0.26, 1.10), ("DoorRR", -1, 0.26, 1.10)):
        xo = side * 1.065; yc = (ya + yb) / 2; L = yb - ya - 0.02
        box(nm(part, "Body", "skin"), c, (0.07, L, 0.58), (xo, yc, 0.90), mat="jgsdf", bev=0.015)
        box(nm(part, "Body", "upper"), c, (0.06, L, 0.08), (xo, yc, 1.79), mat="jgsdf", bev=0.012)
        for yy in (ya + 0.05, yb - 0.05):
            box(nm(part, "Body", "post"), c, (0.06, 0.07, 0.62), (xo, yy, 1.50), mat="jgsdf", bev=0.012)
        box(nm(part, "Body", "sill"), c, (0.065, L, 0.06), (xo, yc, 1.21), mat="jgsdf", bev=0.012)
        box(nm(part, "Glass", "win"), c, (0.02, L - 0.12, 0.52), (xo, yc, 1.50), mat="glass", bev=0.0)
        box(nm(part, "Body", "handle"), c, (0.03, 0.16, 0.04), (xo + side * 0.04, yb - 0.18, 1.08), mat="steel", bev=0.01)
        for k in range(4):
            for zz in (0.72, 1.08):
                cylx(nm(part, "Body", "bolt"), c, 0.014, 0.02, ya + 0.12 + k * (L - 0.2) / 3, zz, x=xo + side * 0.037, segs=8, mat="steel")
        box(nm(part, "Cabin", "panel"), c, (0.02, L - 0.06, 0.52), (xo - side * 0.045, yc, 0.90), mat="interior", bev=0.01)
    # ---- wheels
    for (part, x, y) in (("WheelFL", WX, -WY), ("WheelFR", -WX, -WY), ("WheelRL", WX, WY), ("WheelRR", -WX, WY)):
        build_wheel(c, part, x, y)

def build_hmv_interior(c):
    P = "Body"
    box(nm(P, "Cabin", "floor"), c, (1.92, 3.25, 0.03), (0, 0.80, 0.675), mat="deck", bev=0.006)
    box(nm(P, "Cabin", "tunnel"), c, (0.42, 1.90, 0.40), (0, 0.15, 0.86), mat="interior", bev=0.03)
    box(nm(P, "Cabin", "dash"), c, (1.96, 0.30, 0.26), (0, -0.62, 1.16), mat="interior", bev=0.03)
    box(nm(P, "Cabin", "dashtop"), c, (1.96, 0.34, 0.05), (0, -0.64, 1.30), mat="polymer", bev=0.015)
    for k in range(4):
        cyl_between(nm(P, "Neon", "gauge%d" % k), c, (-0.75 + k * 0.10, -0.465, 1.20), (-0.75 + k * 0.10, -0.47, 1.20), 0.035, 16, mat="screen")
    # steering wheel on the right (-X)
    sw_c = Vector((-0.48, -0.42, 1.28))
    whl = revolve(nm(P, "Cabin", "steer"), c, [(-0.018, 0.17), (-0.018, 0.20), (0.018, 0.20), (0.018, 0.17)], 40, x=0, z=0, axis="Z", mat="rubber")
    hubo = lathe(nm(P, "Cabin", "steerhub"), c, [(-0.03, 0.0), (-0.03, 0.05), (0.03, 0.05), (0.03, 0.0)], 20, x=0, z=0, axis="Z", mat="polymer")
    spk = [box(nm(P, "Cabin", "spoke%d" % k), c, (0.17, 0.025, 0.015), (0.09, 0, 0), mat="polymer", bev=0.004) for k in range(3)]
    for k, sp in enumerate(spk): about(sp, (0, 0, 0), (0, 0, 1), 90 + 120 * k)
    for o in [whl, hubo] + spk:
        o.matrix_basis = Matrix.Translation(sw_c) @ Matrix.Rotation(R(-62), 4, 'X') @ o.matrix_basis
    cyl_between(nm(P, "Cabin", "column"), c, sw_c + Vector((0, -0.03, -0.02)), (-0.48, -0.66, 1.05), 0.03, 14, mat="polymer")
    box(nm(P, "Cabin", "shifter"), c, (0.04, 0.04, 0.18), (-0.12, -0.10, 1.12), mat="polymer", bev=0.01)
    box(nm(P, "Cabin", "radio"), c, (0.40, 0.34, 0.30), (0, 0.85, 1.20), mat="jgsdf_plain", bev=0.02)
    for k in range(6):
        cyl_between(nm(P, "Cabin", "radioknob%d" % k), c, (-0.15 + k * 0.06, 0.67, 1.24), (-0.15 + k * 0.06, 0.665, 1.24), 0.014, 10, mat="steel")
    def seat(x, y):
        box(nm(P, "Cabin", "seatpan"), c, (0.50, 0.50, 0.12), (x, y, 0.92), mat="seat", bev=0.04)
        box(nm(P, "Cabin", "seatback"), c, (0.50, 0.12, 0.62), (x, y + 0.28, 1.24), mat="seat", bev=0.04, rot=(R(-10), 0, 0))
        box(nm(P, "Cabin", "seatframe"), c, (0.44, 0.44, 0.20), (x, y, 0.77), mat="jgsdf_plain", bev=0.02)
        for sx in (1, -1):
            box(nm(P, "Cabin", "bolster"), c, (0.06, 0.46, 0.10), (x + sx * 0.25, y, 0.99), mat="seat", bev=0.025)
    for (x, y) in ((-0.48, -0.10), (0.48, -0.10), (-0.48, 0.70), (0.48, 0.70)):
        seat(x, y)
    for side in (1, -1):
        box(nm(P, "Cabin", "bench"), c, (0.36, 1.10, 0.10), (side * 0.78, 1.82, 0.95), mat="seat", bev=0.03)
        box(nm(P, "Cabin", "benchback"), c, (0.08, 1.10, 0.40), (side * 0.98, 1.82, 1.22), mat="seat", bev=0.025)
        box(nm(P, "Cabin", "benchleg"), c, (0.30, 1.0, 0.25), (side * 0.78, 1.82, 0.78), mat="jgsdf_plain", bev=0.015)
    box(nm(P, "Cabin", "gunnerstep"), c, (0.50, 0.40, 0.05), (0, 0.50, 1.12), mat="deck", bev=0.01)
    cyl_between(nm(P, "Cabin", "gunnerpost"), c, (0, 0.50, 0.68), (0, 0.50, 1.10), 0.04, 14, mat="steel")
    for side in (1, -1):
        cyl_between(nm(P, "Cabin", "grab"), c, (side * 0.95, -0.55, 1.75), (side * 0.95, 0.05, 1.78), 0.015, 10, mat="steel")
        box(nm(P, "Cabin", "rifle_rack"), c, (0.06, 0.08, 0.40), (side * 0.18, -0.25, 1.05), mat="jgsdf_plain", bev=0.008)

def run_hmv(bake, size, S=S_DEFAULT, do_prev=True):
    c = coll("TLN_HMV"); clear_coll(c)
    build_hmv(c)
    build_hmv_interior(c)
    for o in [o for o in c.objects if o.name.startswith("t") and "__" not in o.name]:
        bpy.data.objects.remove(o, do_unlink=True)
    pivots = {"Body": {"pos": (0, 0, 0)}}
    for (part, x, y) in (("WheelFL", WX, -WY), ("WheelFR", -WX, -WY), ("WheelRL", WX, WY), ("WheelRR", -WX, WY)):
        pivots[part] = {"pos": (x, y, WR), "axis": (1, 0, 0), "kind": "wheel", "radius": WR}
    for (part, side, ya) in (("DoorFL", 1, -0.70), ("DoorFR", -1, -0.70), ("DoorRL", 1, 0.26), ("DoorRR", -1, 0.26)):
        pivots[part] = {"pos": (side * 1.065, ya + 0.01, 1.20), "axis": (0, 0, 1), "kind": "hinge", "angle": 70 * side}
    anchors = {
        "Driver": {"pos": (-0.48, -0.10, 0.98), "look": (0, -1, 0), "kind": "driver"},
        "Passenger": {"pos": (0.48, -0.10, 0.98), "look": (0, -1, 0)},
        "RearR": {"pos": (-0.48, 0.70, 0.98), "look": (0, -1, 0)},
        "RearL": {"pos": (0.48, 0.70, 0.98), "look": (0, -1, 0)},
        "Gunner": {"pos": (0, 0.50, 1.15), "look": (0, -1, 0), "kind": "gunner"},
        "BenchL1": {"pos": (0.74, 1.50, 1.00), "look": (-1, 0, 0)}, "BenchL2": {"pos": (0.74, 2.12, 1.00), "look": (-1, 0, 0)},
        "BenchR1": {"pos": (-0.74, 1.50, 1.00), "look": (1, 0, 0)}, "BenchR2": {"pos": (-0.74, 2.12, 1.00), "look": (1, 0, 0)},
        "ExitL": {"pos": (1.75, 0.2, 0.0), "kind": "exit"}, "ExitR": {"pos": (-1.75, 0.2, 0.0), "kind": "exit"},
        "ExitRear": {"pos": (0, 3.2, 0.0), "kind": "exit"},
    }
    info, final = finish_vehicle(c, "TLN_HMV", S, pivots, size=size, bake=bake, anchors=anchors,
                                 static_parts=("Body",))
    prev = []
    if do_prev:
        V = [("front", (0.9, -1.0, 0.40), 0.95, (0, 0, -0.2 * S), 35), ("rear", (-0.9, 1.0, 0.45), 0.95, (0, 0, -0.2 * S), 35),
             ("side", (1.0, 0.0, 0.05), 1.05, (0, 0, -0.2 * S), 35), ("top", (0.4, 0.2, 1.0), 0.85, (0, 0, 0), 35),
             ("low", (0.8, -1.0, -0.05), 0.85, (0, 0, -0.4 * S), 35)]
        prev = previews(c, "TLN_HMV", V, engine="CYCLES" if bake else ("CYCLES" if IS_WIN else "BLENDER_WORKBENCH"))
    return info, prev

# ---------------------------------------------------------------- main
BUILDERS = {"heli": lambda bake, size, prev: run_heli(bake, size, do_prev=prev),
            "hmv": lambda bake, size, prev: run_hmv(bake, size, do_prev=prev)}

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    what = argv[0] if argv else "heli"
    bake = "--nobake" not in argv
    prev = "--noprev" not in argv
    size = int(argv[argv.index("--size") + 1]) if "--size" in argv else 2048
    logp = os.path.join(VDIR, "log_%s.json" % what)
    t0 = time.time()
    try:
        for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
        info, pv = BUILDERS[what](bake, size, prev)
        res = {"ok": True, "what": what, "info": info, "previews": pv, "elapsed": round(time.time() - t0, 1)}
        try:
            bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "%s.blend" % what))
        except Exception as e:
            res["save_error"] = str(e)
    except Exception as e:
        res = {"ok": False, "what": what, "error": str(e), "trace": traceback.format_exc(), "elapsed": round(time.time() - t0, 1)}
    open(logp, "w").write(json.dumps(res, indent=1, default=str))
    print("VEH_RESULT", json.dumps({k: v for k, v in res.items() if k != "info"}, default=str))
