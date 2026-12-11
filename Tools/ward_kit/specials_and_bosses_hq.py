# specials_and_bosses_hq.py — High-Poly Cycles OPTIX PBR Sculpt Pipeline
# Builds 6 centerpiece horror packages in exact 1:1 Roblox R6 body-space stud coordinates:
#   1. SP_BruteMutant      (Anom_Brute Tank: obsidian-flesh carapace, mutated club arm, skull crown)
#   2. SP_ScreamerOnryo    (Anom_Screamer Banshee: cracked Hannya/Noh split jaw mask + floating ofuda shroud)
#   3. SP_CrawlerHaiyori   (Anom_Crawler: exposed blackened spine/ribs + elongated dragging bone scythe claws)
#   4. SP_GakiBile         (Anom_Gaki Spitter: grotesque pulsing corrosive bile sac + acid spitter maw)
#   5. Boss_KuroganeNoOni  (Raid Boss #1: High-Poly O-Yoroi Samurai Shogun + horned Kabuto/Menpo + cursed Odachi)
#   6. Boss_YomiTengu      (NEW Raid Boss #2: High-Poly Winged Storm Daitengu + 13-stud Crow Wings + Vajra Naginata)
import bpy
import bmesh
import math
import os
import sys
import json
from mathutils import Vector, Matrix, Euler, noise

ROOT = r"C:\Users\ACER\Documents\TheLastNoobian"
OUT_ROOT = os.path.join(ROOT, "Assets", "BossesSpecials_HQ")
FBX_DIR = os.path.join(OUT_ROOT, "fbx")
TEX_DIR = os.path.join(OUT_ROOT, "tex")
PREV_DIR = os.path.join(OUT_ROOT, "preview")

for _d in (FBX_DIR, TEX_DIR, PREV_DIR):
    os.makedirs(_d, exist_ok=True)

R = math.radians

# R6 rest limb centers in Roblox body space (Torso center = 0,0,0; front = -Z; up = +Y; right = +X)
REST = {
    "Torso": (0.0, 0.0, 0.0),
    "Head":  (0.0, 1.5, 0.0),
    "RArm":  (1.5, 0.0, 0.0),
    "LArm":  (-1.5, 0.0, 0.0),
    "RLeg":  (0.5, -2.0, 0.0),
    "LLeg":  (-0.5, -2.0, 0.0),
}


def r2b(x, y, z):
    """Exact Roblox stud (X right, Y up, Z back / -Z front) -> Blender (-X, Z, Y) so FBX exports 1:1 to Roblox."""
    return Vector((-x, z, y))


def clear_scene():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for m in list(bpy.data.meshes):
        bpy.data.meshes.remove(m, do_unlink=True)
    for mat in list(bpy.data.materials):
        bpy.data.materials.remove(mat, do_unlink=True)
    for img in list(bpy.data.images):
        bpy.data.images.remove(img, do_unlink=True)
    for lgt in list(bpy.data.lights):
        bpy.data.lights.remove(lgt, do_unlink=True)
    for cam in list(bpy.data.cameras):
        bpy.data.cameras.remove(cam, do_unlink=True)


def setup_optix(samples=16):
    scn = bpy.context.scene
    scn.render.engine = 'CYCLES'
    scn.cycles.samples = samples
    scn.cycles.use_denoising = True
    try:
        prefs = bpy.context.preferences.addons['cycles'].preferences
        for dev_type in ('OPTIX', 'CUDA', 'HIP', 'NONE'):
            try:
                prefs.compute_device_type = dev_type
                prefs.get_devices()
                gpu_devs = [d for d in prefs.devices if d.type != 'CPU']
                if gpu_devs and dev_type != 'NONE':
                    for d in prefs.devices:
                        d.use = (d.type != 'CPU')
                    scn.cycles.device = 'GPU'
                    break
            except Exception:
                continue
    except Exception:
        scn.cycles.device = 'CPU'


def make_obj(name, bm, mat=None, smooth=True):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = smooth
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    if mat:
        obj.data.materials.append(mat)
    return obj


def join_objs(objs, name):
    objs = [o for o in objs if o is not None]
    if not objs:
        return None
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    res = bpy.context.view_layer.objects.active
    res.name = name
    return res


def decimate_if_needed(obj, max_tris=13500):
    if obj is None:
        return
    tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    if tris <= max_tris:
        return
    ratio = max(0.15, (max_tris - 350) / max(1, tris))
    mod = obj.modifiers.new("Decimate", 'DECIMATE')
    mod.ratio = ratio
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=mod.name)


def add_handle_cube(name="Handle"):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=0.14)
    return make_obj(name, bm, None, smooth=False)


# ---- Sculpting Primitives (all inputs in Roblox stud space!) ----
def merge_tmp(bm, tmp):
    vmap = {}
    for v in tmp.verts:
        vmap[v] = bm.verts.new(v.co)
    for f in tmp.faces:
        try:
            bm.faces.new([vmap[v] for v in f.verts])
        except ValueError:
            pass
    tmp.free()


def add_box(bm, center_rbx, size_rbx, rot_deg=(0, 0, 0), bevel=0.04, bevel_segs=2):
    """Beveled armor plate / block in Roblox coordinates."""
    tmp = bmesh.new()
    bmesh.ops.create_cube(tmp, size=1.0)
    sx, sy, sz = size_rbx[0], size_rbx[2], size_rbx[1]  # Blender (X, Y=rbxZ, Z=rbxY)
    for v in tmp.verts:
        v.co = Vector((v.co.x * sx, v.co.y * sy, v.co.z * sz))
    if bevel > 0:
        bmesh.ops.bevel(tmp, geom=list(tmp.edges), offset=min(bevel, min(sx, sy, sz) * 0.38),
                        segments=bevel_segs, affect='EDGES', clamp_overlap=True)
    # Apply Roblox Euler (rx, ry, rz) mapped to Blender Euler (-rx, rz, ry) approx -> build clean matrix via r2b basis
    rx, ry, rz = R(rot_deg[0]), R(rot_deg[1]), R(rot_deg[2])
    rm_rbx = Euler((rx, ry, rz), 'YXZ').to_matrix()
    ctr = r2b(*center_rbx)
    for v in tmp.verts:
        # Convert local Blender back to rbx, rotate in rbx, convert to Blender
        p_rbx = Vector((-v.co.x, v.co.z, v.co.y))
        p_rot = rm_rbx @ p_rbx
        v.co = r2b(p_rot.x, p_rot.y, p_rot.z) + ctr
    merge_tmp(bm, tmp)


def add_curved_plate(bm, center_rbx, width, height, thick, curve_rad=1.0, rot_y_deg=0.0, tilt_x_deg=0.0, segs_u=8, segs_v=4):
    """Curved samurai lamellar plate / sode / kabuto shikoro / menpo plate."""
    tmp = bmesh.new()
    grid = []
    ry, rx = R(rot_y_deg), R(tilt_x_deg)
    rm = Euler((rx, ry, 0), 'YXZ').to_matrix()
    ctr = Vector(center_rbx)
    for iv in range(segs_v):
        fv = (iv / max(1, segs_v - 1)) - 0.5
        row = []
        for iu in range(segs_u):
            fu = (iu / max(1, segs_u - 1)) - 0.5
            ang = fu * (width / max(0.25, curve_rad))
            lx = math.sin(ang) * curve_rad
            lz = (math.cos(ang) - 1.0) * curve_rad
            ly = fv * height
            p = rm @ Vector((lx, ly, lz)) + ctr
            row.append(tmp.verts.new(r2b(p.x, p.y, p.z)))
        grid.append(row)
    for iv in range(segs_v - 1):
        for iu in range(segs_u - 1):
            tmp.faces.new((grid[iv][iu], grid[iv][iu+1], grid[iv+1][iu+1], grid[iv+1][iu]))
    bmesh.ops.solidify(tmp, geom=list(tmp.faces), thickness=thick)
    merge_tmp(bm, tmp)


def add_organic_blister(bm, center_rbx, radius_rbx, subdiv=2, noise_amp=0.18, seed=0):
    tmp = bmesh.new()
    bmesh.ops.create_icosphere(tmp, subdivisions=subdiv, radius=1.0)
    ctr = r2b(*center_rbx)
    rx, ry, rz = radius_rbx[0], radius_rbx[2], radius_rbx[1]
    for v in tmp.verts:
        nv = noise.noise(v.co * 2.3 + Vector((seed, seed * 1.3, seed * 0.6)))
        sc = 1.0 + nv * noise_amp
        v.co = Vector((v.co.x * rx * sc, v.co.y * ry * sc, v.co.z * rz * sc)) + ctr
    merge_tmp(bm, tmp)


def add_curved_tube(bm, pts_rbx, radii, segs=10, taper_tip=True, twist=0.0, noise_amp=0.0, seed=0, flat_ratio=1.0):
    pts = [r2b(p[0], p[1], p[2]) for p in pts_rbx]
    n = len(pts)
    rings = []
    for i in range(n):
        p = pts[i]
        t = (pts[1] - pts[0]).normalized() if i == 0 else ((pts[-1] - pts[-2]).normalized() if i == n - 1 else (pts[i+1] - pts[i-1]).normalized())
        up = Vector((0, 0, 1)) if abs(t.z) < 0.92 else Vector((1, 0, 0))
        u = t.cross(up).normalized()
        v = t.cross(u).normalized()
        rad = radii[i]
        frac = i / max(1, n - 1)
        ring = []
        for j in range(segs):
            ang = (j / segs) * math.tau + twist * frac
            flute = 1.0 + (0.10 * math.sin(ang * 3.0 + seed) if noise_amp > 0 else 0.0)
            pos = p + u * (math.cos(ang) * rad * flute) + v * (math.sin(ang) * rad * flute * flat_ratio)
            if noise_amp > 0:
                nv = noise.noise(pos * 4.2 + Vector((seed, seed * 0.8, 0)))
                pos += (u * math.cos(ang) + v * math.sin(ang)) * (nv * noise_amp)
            ring.append(bm.verts.new(pos))
        rings.append(ring)
    for i in range(n - 1):
        r0, r1 = rings[i], rings[i+1]
        for j in range(segs):
            jn = (j + 1) % segs
            bm.faces.new((r0[j], r0[jn], r1[jn], r1[j]))
    bc = bm.verts.new(pts[0])
    for j in range(segs):
        bm.faces.new((rings[0][(j+1)%segs], rings[0][j], bc))
    if taper_tip:
        td = (pts[-1] - pts[-2]).normalized()
        tv = bm.verts.new(pts[-1] + td * (radii[-1] * 1.5 + 0.02))
        for j in range(segs):
            bm.faces.new((rings[-1][j], rings[-1][(j+1)%segs], tv))
    else:
        tc = bm.verts.new(pts[-1])
        for j in range(segs):
            bm.faces.new((rings[-1][j], rings[-1][(j+1)%segs], tc))


def add_crystal_spire(bm, base_rbx, dir_rbx, length, base_r, sides=6, bend_rbx=(0, 0, 0), seed=0):
    p0 = Vector(base_rbx)
    d = Vector(dir_rbx).normalized()
    bend = Vector(bend_rbx)
    pts, rads = [], []
    for i in range(7):
        u = i / 6.0
        pts.append(p0 + d * (length * u) + bend * (u * u * length * 0.42))
        r = base_r * (1.12 - u * 0.7) if u < 0.18 else base_r * (max(0.0, 1.0 - (u - 0.18) / 0.82) ** 0.78)
        rads.append(max(0.012, r))
    add_curved_tube(bm, pts, rads, segs=sides, taper_tip=True, twist=0.4, noise_amp=base_r * 0.12, seed=seed)


def add_ribbon(bm, pts_rbx, widths, thick=0.028, normal_hint_rbx=None):
    """Curled cloth strip / ofuda / cape panel / wing feather."""
    tmp = bmesh.new()
    pts = [r2b(*p) for p in pts_rbx]
    n = len(pts)
    hint_b = r2b(*normal_hint_rbx).normalized() if normal_hint_rbx else None
    rows = []
    for i in range(n):
        p = pts[i]
        t = (pts[1] - pts[0]).normalized() if i == 0 else ((pts[-1] - pts[-2]).normalized() if i == n - 1 else (pts[i+1] - pts[i-1]).normalized())
        if hint_b is not None:
            ref = hint_b if abs(t.dot(hint_b)) < 0.92 else Vector((0, 0, 1))
        else:
            ref = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((0, 1, 0))
        side = t.cross(ref).normalized()
        w = widths[i] * 0.5
        rows.append((tmp.verts.new(p - side * w), tmp.verts.new(p), tmp.verts.new(p + side * w)))
    for i in range(n - 1):
        for k in range(2):
            tmp.faces.new((rows[i][k], rows[i][k+1], rows[i+1][k+1], rows[i+1][k]))
    bmesh.ops.solidify(tmp, geom=list(tmp.faces), thickness=thick)
    merge_tmp(bm, tmp)


def add_blade_curve(bm, pts_rbx, spine_widths, edge_thick=0.016, spine_thick=0.06):
    """Forged single-edged curved katana / odachi / naginata blade with triangular diamond cross-section."""
    pts = [r2b(*p) for p in pts_rbx]
    n = len(pts)
    rings = []
    for i in range(n):
        p = pts[i]
        t = (pts[1] - pts[0]).normalized() if i == 0 else ((pts[-1] - pts[-2]).normalized() if i == n - 1 else (pts[i+1] - pts[i-1]).normalized())
        # Blade width lies in the YZ-ish cutting plane (forward/up), thickness is along local X
        right = Vector((-1, 0, 0))  # Roblox +X
        if abs(t.dot(right)) > 0.9:
            right = Vector((0, 0, 1))
        chord = right.cross(t).normalized()
        right = t.cross(chord).normalized()
        w = spine_widths[i]
        st = spine_thick * (1.0 - 0.55 * (i / max(1, n - 1)))
        # 4-vert diamond cross section: spine, right-ridge, sharp edge, left-ridge
        v_spine = bm.verts.new(p - chord * (w * 0.5))
        v_r     = bm.verts.new(p + right * st)
        v_edge  = bm.verts.new(p + chord * (w * 0.5))
        v_l     = bm.verts.new(p - right * st)
        rings.append((v_spine, v_r, v_edge, v_l))
    for i in range(n - 1):
        r0, r1 = rings[i], rings[i+1]
        for j in range(4):
            jn = (j + 1) % 4
            bm.faces.new((r0[j], r0[jn], r1[jn], r1[j]))
    # Sharp kissaki tip
    td = (pts[-1] - pts[-2]).normalized()
    tip = bm.verts.new(pts[-1] + td * (spine_widths[-1] * 1.4 + 0.08))
    for j in range(4):
        bm.faces.new((rings[-1][j], rings[-1][(j+1)%4], tip))
    bc = bm.verts.new(pts[0])
    for j in range(4):
        bm.faces.new((rings[0][(j+1)%4], rings[0][j], bc))


# ---- Rich Procedural Cycles PBR Materials ----
def make_pbr_mat(name, col1, col2, col3=None, rough=0.35, metal=0.15, scale=8.0, bump_str=0.45, voronoi=False):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    n1 = nt.nodes.new("ShaderNodeTexNoise")
    n1.inputs["Scale"].default_value = scale
    n1.inputs["Detail"].default_value = 9.0
    n1.inputs["Roughness"].default_value = 0.62
    n1.inputs["Distortion"].default_value = 0.9 if voronoi else 0.35
    nt.links.new(tc.outputs["Object"], n1.inputs["Vector"])

    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.25
    ramp.color_ramp.elements[0].color = (*col1, 1.0)
    if col3 is not None:
        e1 = ramp.color_ramp.elements.new(0.56)
        e1.color = (*col2, 1.0)
        ramp.color_ramp.elements[1].position = 0.82
        ramp.color_ramp.elements[1].color = (*col3, 1.0)
    else:
        ramp.color_ramp.elements[1].position = 0.78
        ramp.color_ramp.elements[1].color = (*col2, 1.0)
    nt.links.new(n1.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])

    rr = nt.nodes.new("ShaderNodeMapRange")
    rr.inputs["From Min"].default_value = 0.2
    rr.inputs["From Max"].default_value = 0.85
    rr.inputs["To Min"].default_value = max(0.08, rough - 0.12)
    rr.inputs["To Max"].default_value = min(0.95, rough + 0.14)
    nt.links.new(n1.outputs["Fac"], rr.inputs["Value"])
    nt.links.new(rr.outputs["Result"], bsdf.inputs["Roughness"])
    bsdf.inputs["Metallic"].default_value = metal

    h_out = n1.outputs["Fac"]
    if voronoi:
        vor = nt.nodes.new("ShaderNodeTexVoronoi")
        vor.feature = 'DISTANCE_TO_EDGE'
        vor.inputs["Scale"].default_value = scale * 1.1
        nt.links.new(tc.outputs["Object"], vor.inputs["Vector"])
        add = nt.nodes.new("ShaderNodeMath")
        add.operation = 'ADD'
        nt.links.new(n1.outputs["Fac"], add.inputs[0])
        nt.links.new(vor.outputs["Distance"], add.inputs[1])
        h_out = add.outputs["Value"]

    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = bump_str
    bump.inputs["Distance"].default_value = 0.06
    nt.links.new(h_out, bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_emissive_mat(name, col=(1.0, 0.2, 0.2), strength=7.5):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (*col, 1.0)
    em.inputs["Strength"].default_value = strength
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    return mat


def smart_unwrap(objs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=R(66), island_margin=0.015)
    bpy.ops.object.mode_set(mode='OBJECT')


def bake_pbr(asset_id, objs, tex_size=1024, baked_metallic=0.28):
    setup_optix(samples=16)
    scn = bpy.context.scene
    scn.render.bake.margin = 5
    scn.render.bake.use_clear = True

    paths = {}
    channels = [
        ("color",  'DIFFUSE',   'sRGB',      {"use_pass_direct": False, "use_pass_indirect": False, "use_pass_color": True}),
        ("rough",  'ROUGHNESS', 'Non-Color', {}),
        ("normal", 'NORMAL',    'Non-Color', {}),
    ]

    for suffix, btype, cspace, flags in channels:
        img_name = f"{asset_id}_{suffix}"
        img = bpy.data.images.new(img_name, width=tex_size, height=tex_size, alpha=False)
        img.colorspace_settings.name = cspace

        temp_nodes = []
        mats_seen = set()
        for o in objs:
            for m in o.data.materials:
                if m and m not in mats_seen and m.use_nodes:
                    mats_seen.add(m)
                    node = m.node_tree.nodes.new("ShaderNodeTexImage")
                    node.image = img
                    m.node_tree.nodes.active = node
                    temp_nodes.append((m.node_tree, node))

        bpy.ops.object.select_all(action='DESELECT')
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        for k, v in flags.items():
            setattr(scn.render.bake, k, v)
        bpy.ops.object.bake(type=btype)

        out_png = os.path.join(TEX_DIR, f"{img_name}.png")
        img.filepath_raw = out_png
        img.file_format = 'PNG'
        img.save()
        paths[suffix] = out_png
        for nt, node in temp_nodes:
            nt.nodes.remove(node)

    baked_mat = bpy.data.materials.new(f"{asset_id}_BakedPBR")
    baked_mat.use_nodes = True
    nt = baked_mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Metallic"].default_value = baked_metallic
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc_n = nt.nodes.new("ShaderNodeTexImage")
    tc_n.image = bpy.data.images.load(paths["color"])
    tc_n.image.colorspace_settings.name = 'sRGB'
    nt.links.new(tc_n.outputs["Color"], bsdf.inputs["Base Color"])

    tr_n = nt.nodes.new("ShaderNodeTexImage")
    tr_n.image = bpy.data.images.load(paths["rough"])
    tr_n.image.colorspace_settings.name = 'Non-Color'
    nt.links.new(tr_n.outputs["Color"], bsdf.inputs["Roughness"])

    tn_n = nt.nodes.new("ShaderNodeTexImage")
    tn_n.image = bpy.data.images.load(paths["normal"])
    tn_n.image.colorspace_settings.name = 'Non-Color'
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tn_n.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])

    for o in objs:
        o.data.materials.clear()
        o.data.materials.append(baked_mat)
    return paths


def render_preview(asset_id, render_objs, res=(540, 540), samples=32, cam_vec=(-0.38, -0.88, 0.20)):
    setup_optix(samples=samples)
    scn = bpy.context.scene
    scn.render.resolution_x, scn.render.resolution_y = res
    scn.render.resolution_percentage = 100
    scn.render.film_transparent = True
    scn.render.image_settings.file_format = 'PNG'
    scn.render.image_settings.color_mode = 'RGBA'

    for o in bpy.data.objects:
        if o.type == 'MESH':
            o.hide_render = (o not in render_objs)

    mn = Vector((1e9, 1e9, 1e9))
    mx = Vector((-1e9, -1e9, -1e9))
    for o in render_objs:
        for v in o.data.vertices:
            wp = o.matrix_world @ v.co
            mn = Vector((min(mn.x, wp.x), min(mn.y, wp.y), min(mn.z, wp.z)))
            mx = Vector((max(mx.x, wp.x), max(mx.y, wp.y), max(mx.z, wp.z)))
    ctr = (mn + mx) * 0.5
    span = max((mx - mn).length, 1.0)

    lights = []
    def add_light(name, loc, energy, col, sz):
        ld = bpy.data.lights.new(name, 'AREA')
        ld.energy = energy; ld.color = col; ld.size = sz
        lo = bpy.data.objects.new(name, ld)
        lo.location = loc
        lo.rotation_euler = (ctr - loc).normalized().to_track_quat('-Z', 'Y').to_euler()
        scn.collection.objects.link(lo)
        lights.append(lo)

    # Note: in new r2b, Roblox front (-Z) is Blender -Y, so place camera & key light on -Y side!
    add_light("Key",  ctr + Vector((-span * 1.1, -span * 1.5, span * 1.1)), 120 * span * span, (1.0, 0.96, 0.90), span * 1.4)
    add_light("Rim",  ctr + Vector(( span * 1.3,  span * 1.2, span * 1.1)), 125 * span * span, (0.85, 0.72, 1.0), span * 1.3)
    add_light("Fill", ctr + Vector(( span * 1.1, -span * 1.2, -span * 0.2)), 55 * span * span, (0.85, 0.92, 1.0), span * 1.8)

    cam_d = bpy.data.cameras.new("PrevCam")
    cam_d.lens = 50
    cam = bpy.data.objects.new("PrevCam", cam_d)
    scn.collection.objects.link(cam)
    cam_dir = Vector(cam_vec).normalized()
    cam.location = ctr + cam_dir * (span * 1.42)
    cam.rotation_euler = (ctr - cam.location).normalized().to_track_quat('-Z', 'Y').to_euler()
    scn.camera = cam

    out_png = os.path.join(PREV_DIR, f"{asset_id}.png")
    scn.render.filepath = out_png
    bpy.ops.render.render(write_still=True)

    for lo in lights:
        bpy.data.objects.remove(lo, do_unlink=True)
    bpy.data.objects.remove(cam, do_unlink=True)
    for o in bpy.data.objects:
        o.hide_render = False
    return out_png


def export_fbx(asset_id, export_objs, active_obj):
    out_fbx = os.path.join(FBX_DIR, f"{asset_id}.fbx")
    bpy.ops.object.select_all(action='DESELECT')
    for o in export_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = active_obj
    bpy.ops.export_scene.fbx(
        filepath=out_fbx,
        use_selection=True,
        object_types={'MESH'},
        apply_scale_options='FBX_SCALE_UNITS',
        axis_forward='-Z',
        axis_up='Y',
        mesh_smooth_type='FACE',
        use_mesh_modifiers=True,
        add_leaf_bones=False,
        bake_anim=False,
        path_mode='COPY',
        embed_textures=True,
    )
    return out_fbx


# =========================================================================
# 1. SP_BruteMutant (Anom_Brute Tank — R6 body space around Torso=0,0,0)
# =========================================================================
def build_brute_mutant():
    clear_scene()
    aid = "SP_BruteMutant"
    mat_obs = make_pbr_mat(f"{aid}_Obs", (0.025, 0.015, 0.03), (0.09, 0.03, 0.07), (0.20, 0.05, 0.08), rough=0.22, metal=0.25, scale=6.5, bump_str=0.68, voronoi=True)
    mat_bone = make_pbr_mat(f"{aid}_Bone", (0.14, 0.09, 0.08), (0.48, 0.42, 0.34), rough=0.38, metal=0.05, scale=9.0, bump_str=0.5)
    mat_glow = make_emissive_mat(f"{aid}_Glow", (1.0, 0.25, 0.14), strength=8.0)

    handle = add_handle_cube("Handle")

    # Torso_Body: Asymmetric heavy obsidian-flesh hump over left shoulder, chest ribs & dorsal crystal ridge
    bm_t, bm_tb, bm_tg = bmesh.new(), bmesh.new(), bmesh.new()
    for cx, cy, cz, rx, ry, rz, sd in [
        (-0.55,  0.65,  0.05, 0.82, 0.68, 0.72, 1),
        ( 0.05,  0.32, -0.45, 0.85, 0.56, 0.38, 2),
        ( 0.00,  0.48,  0.52, 0.78, 0.62, 0.42, 3),
        ( 0.55,  0.72,  0.12, 0.52, 0.44, 0.50, 4),
    ]:
        add_organic_blister(bm_t, (cx, cy, cz), (rx, ry, rz), subdiv=3, noise_amp=0.26, seed=sd)
    # 10 colossal crystal spikes bursting from hump & spine
    for b, d, l, r, bend, sd in [
        ((-0.78, 0.95,  0.05), (-0.75, 0.72,  0.15), 1.55, 0.24, (-0.15, 0.25, 0.20), 10),
        ((-0.45, 1.10,  0.22), (-0.35, 0.88,  0.32), 1.40, 0.20, (-0.10, 0.20, 0.25), 11),
        (( 0.05, 0.95,  0.48), ( 0.08, 0.76,  0.62), 1.38, 0.19, ( 0.00, 0.22, 0.18), 12),
        (( 0.52, 0.92,  0.34), ( 0.58, 0.74,  0.38), 1.15, 0.17, ( 0.12, 0.20, 0.15), 13),
        ((-0.65, 0.60, -0.35), (-0.82, 0.35, -0.45), 0.92, 0.15, (-0.15, 0.15, 0.05), 14),
        (( 0.00, 0.35,  0.65), ( 0.02, 0.18,  0.95), 1.05, 0.16, ( 0.00, 0.25, 0.10), 15),
        ((-0.42, 0.22,  0.60), (-0.48, 0.14,  0.86), 0.85, 0.14, (-0.10, 0.20, 0.05), 16),
    ]:
        add_crystal_spire(bm_t, b, d, l, r, sides=6, bend_rbx=bend, seed=sd)
    # Protruding mutated ribcage bones framing glowing molten chest core
    for ry in (0.48, 0.18, -0.12):
        for s in (-1, 1):
            add_curved_tube(bm_tb, [
                (s * 0.86, ry, -0.15), (s * 0.72, ry - 0.06, -0.62), (s * 0.28, ry - 0.12, -0.78)
            ], [0.11, 0.095, 0.04], segs=8, taper_tip=True, seed=int(ry * 10 + s))
    # Glowing core ribs + back vents
    add_organic_blister(bm_tg, (0.0, 0.22, -0.62), (0.34, 0.42, 0.18), subdiv=2, noise_amp=0.14, seed=21)
    add_organic_blister(bm_tg, (-0.52, 0.72, 0.08), (0.36, 0.28, 0.34), subdiv=2, noise_amp=0.16, seed=22)

    t_obs = make_obj("Torso_Obs", bm_t, mat_obs)
    t_bon = make_obj("Torso_Bon", bm_tb, mat_bone)
    torso_body = join_objs([t_obs, t_bon], "Torso_Body")
    torso_glow = make_obj("Torso_Glow", bm_tg, mat_glow)

    # RArm_Body: Colossal mutated crusher club arm (centered around RArm = (1.5, 0, 0))
    bm_a, bm_ab, bm_ag = bmesh.new(), bmesh.new(), bmesh.new()
    rx0 = 1.5
    add_organic_blister(bm_a, (rx0 + 0.18,  0.35, 0.0), (0.76, 0.72, 0.76), subdiv=3, noise_amp=0.25, seed=31)
    add_organic_blister(bm_a, (rx0 + 0.22, -0.45, -0.05), (0.82, 0.86, 0.82), subdiv=3, noise_amp=0.26, seed=32)
    add_crystal_spire(bm_a, (rx0 + 0.65,  0.48, 0.18), (0.78, 0.52, 0.32), 1.10, 0.20, sides=6, seed=33)
    add_crystal_spire(bm_a, (rx0 + 0.72, -0.15, 0.28), (0.82, 0.15, 0.42), 0.92, 0.18, sides=6, seed=34)
    # 4 massive wrecking bone-claws on mutated fist
    for i, (ox, oz) in enumerate([(0.42, -0.42), (0.14, -0.50), (-0.16, -0.46), (-0.42, -0.32)]):
        add_curved_tube(bm_ab, [
            (rx0 + ox, -1.05, oz), (rx0 + ox * 0.9, -1.42, oz - 0.18), (rx0 + ox * 0.6, -1.78, oz - 0.42)
        ], [0.13, 0.095, 0.02], segs=8, taper_tip=True, seed=40 + i)
    add_organic_blister(bm_ag, (rx0 + 0.28, -0.35, -0.35), (0.28, 0.45, 0.22), subdiv=2, noise_amp=0.14, seed=45)
    rarm_body = join_objs([make_obj("RA_O", bm_a, mat_obs), make_obj("RA_B", bm_ab, mat_bone)], "RArm_Body")
    rarm_glow = make_obj("RArm_Glow", bm_ag, mat_glow)

    # Head_Body & Head_Eye (centered around Head = (0, 1.5, 0))
    bm_h, bm_he = bmesh.new(), bmesh.new()
    hy = 1.5
    add_organic_blister(bm_h, (-0.28, hy + 0.42, -0.05), (0.45, 0.36, 0.44), subdiv=2, noise_amp=0.25, seed=50)
    add_crystal_spire(bm_h, (-0.36, hy + 0.52, -0.10), (-0.55, 0.80, -0.25), 1.15, 0.16, sides=6, bend_rbx=(-0.2, 0.15, 0.25), seed=51)
    add_crystal_spire(bm_h, ( 0.32, hy + 0.46,  0.05), ( 0.62, 0.76,  0.15), 0.95, 0.14, sides=6, bend_rbx=( 0.15, 0.15, 0.25), seed=52)
    for s in (-1, 1):
        add_organic_blister(bm_he, (s * 0.22, hy + 0.14, -0.62), (0.085, 0.055, 0.04), subdiv=2, noise_amp=0.04, seed=55 + s)
    head_body = make_obj("Head_Body", bm_h, mat_obs)
    head_eye  = make_obj("Head_Eye", bm_he, mat_glow)

    solid = [torso_body, rarm_body, head_body]
    for o in solid:
        decimate_if_needed(o, 12500)
    smart_unwrap(solid)
    bake_pbr(aid, solid, 1024, baked_metallic=0.22)
    all_objs = [handle, torso_body, torso_glow, rarm_body, rarm_glow, head_body, head_eye]
    fbx = export_fbx(aid, all_objs, handle)
    prev = render_preview(aid, [torso_body, torso_glow, rarm_body, rarm_glow, head_body, head_eye])
    return {"id": aid, "fbx": fbx, "preview": prev, "parts": [o.name for o in all_objs]}


# =========================================================================
# 2. SP_ScreamerOnryo (Anom_Screamer — Cracked Noh/Hannya Mask + Ofuda Shroud)
# =========================================================================
def build_screamer_onryo():
    clear_scene()
    aid = "SP_ScreamerOnryo"
    mat_porc = make_pbr_mat(f"{aid}_Porc", (0.58, 0.56, 0.52), (0.86, 0.84, 0.78), (0.20, 0.04, 0.05), rough=0.22, metal=0.05, scale=10.0, bump_str=0.45, voronoi=True)
    mat_rope = make_pbr_mat(f"{aid}_Rope", (0.14, 0.11, 0.09), (0.36, 0.28, 0.20), rough=0.82, metal=0.0, scale=14.0, bump_str=0.55)
    mat_ofuda = make_pbr_mat(f"{aid}_Ofuda", (0.68, 0.62, 0.48), (0.82, 0.76, 0.62), (0.62, 0.10, 0.08), rough=0.80, metal=0.0, scale=8.0, bump_str=0.25)
    mat_eye = make_emissive_mat(f"{aid}_Eye", (0.68, 0.94, 1.0), strength=9.0)

    handle = add_handle_cube("Handle")

    # Head_Body: Sculpted oval cracked porcelain Hannya/Noh horror mask with unhinged split screaming jaw!
    hy = 1.5
    bm_m, bm_e = bmesh.new(), bmesh.new()
    # Sculpted oval porcelain face shell (natural human cheekbone & brow contour, NOT a square plate!)
    add_organic_blister(bm_m, ( 0.00, hy + 0.14, -0.58), (0.62, 0.54, 0.24), subdiv=3, noise_amp=0.05, seed=1)
    add_organic_blister(bm_m, (-0.36, hy - 0.18, -0.57), (0.28, 0.42, 0.20), subdiv=2, noise_amp=0.06, seed=2)
    add_organic_blister(bm_m, ( 0.36, hy - 0.18, -0.57), (0.28, 0.42, 0.20), subdiv=2, noise_amp=0.06, seed=3)
    add_organic_blister(bm_m, ( 0.00, hy - 0.62, -0.58), (0.42, 0.20, 0.20), subdiv=2, noise_amp=0.06, seed=4)
    # Sculpted porcelain nose ridge & high sinister cheekbones
    add_curved_tube(bm_m, [(0.0, hy + 0.26, -0.78), (0.0, hy + 0.04, -0.84)], [0.09, 0.11], segs=8, taper_tip=False)
    for s in (-1, 1):
        add_curved_tube(bm_m, [
            (s * 0.32, hy + 0.50, -0.46), (s * 0.45, hy + 0.84, -0.40), (s * 0.36, hy + 1.18, -0.26)
        ], [0.11, 0.075, 0.015], segs=9, taper_tip=True, seed=s * 5)
        add_curved_tube(bm_m, [
            (s * 0.22, hy + 0.14, -0.76), (s * 0.25, hy - 0.14, -0.73), (s * 0.20, hy - 0.44, -0.68)
        ], [0.042, 0.032, 0.012], segs=7, seed=s * 13)
        add_organic_blister(bm_e, (s * 0.22, hy + 0.20, -0.80), (0.088, 0.042, 0.032), subdiv=2, noise_amp=0.02, seed=s)
    # Glowing spectral void mouth inside split screaming jaw!
    add_organic_blister(bm_e, (0.0, hy - 0.28, -0.70), (0.17, 0.28, 0.09), subdiv=2, noise_amp=0.10, seed=9)
    head_body = make_obj("Head_Body", bm_m, mat_porc)
    head_eye  = make_obj("Head_Eye", bm_e, mat_eye)

    # Torso_Body: Cursed twisted shimenawa collar + 6 floating fluttering cursed ofuda spirit talismans!
    bm_r, bm_o, bm_g = bmesh.new(), bmesh.new(), bmesh.new()
    # Thick twisted shimenawa collar draped around shoulders
    pts_s, rads_s = [], []
    for i in range(18):
        ang = (i / 17.0) * math.tau
        pts_s.append((math.cos(ang) * 1.18, 0.82 + math.sin(ang * 2) * 0.14, math.sin(ang) * 0.72))
        rads_s.append(0.14 + 0.04 * math.sin(ang * 3))
    add_curved_tube(bm_r, pts_s, rads_s, segs=9, taper_tip=False, twist=5.0, noise_amp=0.02, seed=3)
    # 6 floating jagged paper ofuda strips streaming behind shoulders & ribs
    for idx, (ox, oy, oz, dx, dz) in enumerate([
        (-0.92,  0.96, 0.45, -0.35, 0.55),
        (-0.46,  1.05, 0.58, -0.15, 0.75),
        ( 0.00,  1.12, 0.62,  0.00, 0.85),
        ( 0.46,  1.05, 0.58,  0.15, 0.75),
        ( 0.92,  0.96, 0.45,  0.35, 0.55),
        ( 0.00,  0.30, 0.62,  0.05, 0.60),
    ]):
        pts = [(ox + dx * u, oy - u * 1.15 + math.sin(u * 4.5 + idx) * 0.10, oz + dz * u + math.cos(u * 3.8 + idx) * 0.12)
               for u in (0.0, 0.25, 0.5, 0.75, 1.0)]
        add_ribbon(bm_o, pts, [0.24, 0.26, 0.25, 0.22, 0.16], thick=0.025)
        # Subtle glowing spirit seal core at top of each ofuda
        add_organic_blister(bm_g, (ox + dx * 0.15, oy - 0.16, oz + dz * 0.15), (0.055, 0.12, 0.03), subdiv=1, noise_amp=0.0, seed=idx)

    torso_body = join_objs([make_obj("T_R", bm_r, mat_rope), make_obj("T_O", bm_o, mat_ofuda)], "Torso_Body")
    torso_glow = make_obj("Torso_Glow", bm_g, mat_eye)

    solid = [head_body, torso_body]
    for o in solid:
        decimate_if_needed(o, 12500)
    smart_unwrap(solid)
    bake_pbr(aid, solid, 1024, baked_metallic=0.05)
    all_objs = [handle, head_body, head_eye, torso_body, torso_glow]
    fbx = export_fbx(aid, all_objs, handle)
    prev = render_preview(aid, [head_body, head_eye, torso_body, torso_glow])
    return {"id": aid, "fbx": fbx, "preview": prev, "parts": [o.name for o in all_objs]}


# =========================================================================
# 3. SP_CrawlerHaiyori (Anom_Crawler — Exposed Spine/Ribs + Scythe Claws)
# =========================================================================
def build_crawler_haiyori():
    clear_scene()
    aid = "SP_CrawlerHaiyori"
    mat_obs = make_pbr_mat(f"{aid}_Obs", (0.03, 0.015, 0.025), (0.14, 0.025, 0.045), (0.24, 0.04, 0.06), rough=0.16, metal=0.12, scale=8.0, bump_str=0.65, voronoi=True)
    mat_bone = make_pbr_mat(f"{aid}_Bone", (0.18, 0.12, 0.10), (0.58, 0.50, 0.40), rough=0.35, metal=0.04, scale=10.0, bump_str=0.5)
    mat_glow = make_emissive_mat(f"{aid}_Glow", (0.95, 0.16, 0.24), strength=8.0)

    handle = add_handle_cube("Handle")

    # Torso_Body: Exposed jagged spine column & ragged trailing severed waist tendrils + ribs!
    bm_o, bm_b, bm_g = bmesh.new(), bmesh.new(), bmesh.new()
    # Severed lower torso ichor stump trailing blackened spinal tendrils backward/downward!
    add_organic_blister(bm_o, (0.0, -0.92, 0.05), (0.92, 0.42, 0.58), subdiv=3, noise_amp=0.28, seed=1)
    # 7 protruding spinal vertebrae ridges down the back & trailing behind
    for i in range(8):
        py = 0.72 - i * 0.28
        pz = 0.52 + (0.0 if i < 5 else (i - 4) * 0.16)
        add_crystal_spire(bm_b, (0.0, py, pz), (0.0, -0.15, 0.98), 0.48 + (i % 2) * 0.14, 0.10, sides=5, seed=i)
    # Trailing gnarled tendrils & ragged spinal cord dragging behind waist
    for k, (sx, sz, ln) in enumerate([(-0.55, 0.12, 1.35), (-0.20, 0.22, 1.65), (0.08, 0.18, 1.85), (0.38, 0.10, 1.45), (0.62, -0.05, 1.15)]):
        add_curved_tube(bm_o, [
            (sx, -0.95, sz), (sx * 1.1, -1.40, sz + ln * 0.25), (sx * 0.9, -1.75, sz + ln * 0.55), (sx * 1.2, -1.95, sz + ln * 0.85)
        ], [0.16, 0.11, 0.065, 0.018], segs=8, taper_tip=True, noise_amp=0.025, seed=10 + k)
    # Exposed cracked rib bones bursting along flanks
    for ry in (0.45, 0.12, -0.20):
        for s in (-1, 1):
            add_curved_tube(bm_b, [
                (s * 0.42, ry, 0.48), (s * 1.05, ry - 0.05, 0.10), (s * 0.96, ry - 0.10, -0.45)
            ], [0.085, 0.075, 0.03], segs=7, taper_tip=True, seed=int(ry * 12 + s))
    add_organic_blister(bm_g, (0.0, -0.92, 0.18), (0.48, 0.22, 0.34), subdiv=2, noise_amp=0.16, seed=30)
    torso_body = join_objs([make_obj("T_O", bm_o, mat_obs), make_obj("T_B", bm_b, mat_bone)], "Torso_Body")
    torso_glow = make_obj("Torso_Glow", bm_g, mat_glow)

    # RArm_Body & LArm_Body: Elongated terrifying bone-scythe dragging claws on BOTH arms!
    arm_objs = []
    for side, aname in ((1, "RArm_Body"), (-1, "LArm_Body")):
        ax = side * 1.5
        bm_ao, bm_ab = bmesh.new(), bmesh.new()
        add_organic_blister(bm_ao, (ax, -0.88, -0.05), (0.58, 0.36, 0.58), subdiv=2, noise_amp=0.22, seed=40 + side)
        for j, (ox, oz, ln) in enumerate([(0.28, -0.34, 0.92), (0.0, -0.38, 1.05), (-0.28, -0.32, 0.88)]):
            add_curved_tube(bm_ab, [
                (ax + ox * side, -0.96, oz),
                (ax + ox * side * 0.85, -1.38, oz - ln * 0.35),
                (ax + ox * side * 0.55, -1.78, oz - ln * 0.78),
            ], [0.09, 0.068, 0.015], segs=7, taper_tip=True, seed=50 + j + side)
        arm_objs.append(join_objs([make_obj(aname + "_O", bm_ao, mat_obs), make_obj(aname + "_B", bm_ab, mat_bone)], aname))

    # Head_Eye: Glowing feral blood-red crawler eyes
    bm_he = bmesh.new()
    for s in (-1, 1):
        add_organic_blister(bm_he, (s * 0.21, 1.5 + 0.14, -0.62), (0.078, 0.048, 0.035), subdiv=2, noise_amp=0.02, seed=60 + s)
    head_eye = make_obj("Head_Eye", bm_he, mat_glow)

    solid = [torso_body] + arm_objs
    for o in solid:
        decimate_if_needed(o, 12500)
    smart_unwrap(solid)
    bake_pbr(aid, solid, 1024, baked_metallic=0.10)
    all_objs = [handle, torso_body, torso_glow] + arm_objs + [head_eye]
    fbx = export_fbx(aid, all_objs, handle)
    prev = render_preview(aid, [torso_body, torso_glow] + arm_objs + [head_eye])
    return {"id": aid, "fbx": fbx, "preview": prev, "parts": [o.name for o in all_objs]}


# =========================================================================
# 4. SP_GakiBile (Anom_Gaki Spitter — Swollen Acid Bile Sac + Spitter Maw)
# =========================================================================
def build_gaki_bile():
    clear_scene()
    aid = "SP_GakiBile"
    mat_flesh = make_pbr_mat(f"{aid}_Flesh", (0.06, 0.04, 0.08), (0.16, 0.18, 0.09), (0.28, 0.34, 0.10), rough=0.14, metal=0.08, scale=7.5, bump_str=0.65, voronoi=True)
    mat_glow = make_emissive_mat(f"{aid}_Acid", (0.48, 1.0, 0.18), strength=8.5)

    handle = add_handle_cube("Handle")

    # Torso_Body & Torso_Glow: Grotesque bloated distended belly & back acid pustule cluster!
    bm_t, bm_tg = bmesh.new(), bmesh.new()
    # Main bloated corrosive belly sac bursting forward (-Z) & hunched venom hump on back (+Z)
    add_organic_blister(bm_t, ( 0.00, -0.18, -0.62), (1.08, 0.92, 0.72), subdiv=3, noise_amp=0.22, seed=1)
    add_organic_blister(bm_t, ( 0.12,  0.42,  0.62), (0.94, 0.85, 0.68), subdiv=3, noise_amp=0.24, seed=2)
    add_organic_blister(bm_t, (-0.52,  0.22, -0.42), (0.52, 0.56, 0.48), subdiv=2, noise_amp=0.22, seed=3)
    add_organic_blister(bm_t, ( 0.58, -0.08,  0.38), (0.50, 0.54, 0.48), subdiv=2, noise_amp=0.22, seed=4)
    # 12 bioluminescent translucent acid-green glowing pustule sacs bulging through the ruptured flesh!
    for i, (px, py, pz, r) in enumerate([
        (-0.34, -0.12, -1.18, 0.26), ( 0.28, -0.28, -1.16, 0.28), ( 0.02,  0.26, -1.04, 0.22),
        (-0.56, -0.42, -0.92, 0.20), ( 0.54,  0.04, -0.96, 0.21), ( 0.00, -0.62, -0.96, 0.23),
        ( 0.22,  0.52,  1.15, 0.30), (-0.36,  0.36,  1.06, 0.25), ( 0.55,  0.18,  0.96, 0.22),
        ( 0.08,  0.98,  0.76, 0.24), (-0.48,  0.84,  0.66, 0.19), ( 0.38, -0.18,  0.92, 0.21),
    ]):
        add_organic_blister(bm_tg, (px, py, pz), (r, r * 1.05, r * 0.85), subdiv=2, noise_amp=0.14, seed=10 + i)
    torso_body = make_obj("Torso_Body", bm_t, mat_flesh)
    torso_glow = make_obj("Torso_Glow", bm_tg, mat_glow)

    # Head_Body & Head_Eye: Swollen throat venom pouch + acid-dripping jaw + glowing toxic green eyes!
    hy = 1.5
    bm_h, bm_he = bmesh.new(), bmesh.new()
    add_organic_blister(bm_h, (0.0, hy - 0.34, -0.52), (0.56, 0.38, 0.42), subdiv=2, noise_amp=0.24, seed=31)
    for s in (-1, 1):
        add_curved_tube(bm_h, [
            (s * 0.26, hy - 0.12, -0.62), (s * 0.32, hy - 0.36, -0.74), (s * 0.22, hy - 0.62, -0.68)
        ], [0.09, 0.068, 0.02], segs=8, taper_tip=True, seed=35 + s)
        add_organic_blister(bm_he, (s * 0.21, hy + 0.14, -0.62), (0.085, 0.058, 0.038), subdiv=2, noise_amp=0.02, seed=40 + s)
    add_organic_blister(bm_he, (0.0, hy - 0.28, -0.86), (0.18, 0.16, 0.12), subdiv=2, noise_amp=0.10, seed=45)
    head_body = make_obj("Head_Body", bm_h, mat_flesh)
    head_eye  = make_obj("Head_Eye", bm_he, mat_glow)

    solid = [torso_body, head_body]
    for o in solid:
        decimate_if_needed(o, 12500)
    smart_unwrap(solid)
    bake_pbr(aid, solid, 1024, baked_metallic=0.08)
    all_objs = [handle, torso_body, torso_glow, head_body, head_eye]
    fbx = export_fbx(aid, all_objs, handle)
    prev = render_preview(aid, [torso_body, torso_glow, head_body, head_eye])
    return {"id": aid, "fbx": fbx, "preview": prev, "parts": [o.name for o in all_objs]}


# =========================================================================
# 5. Boss_KuroganeNoOni_HQ (Raid Boss #1 — Cursed Shogun of Shimokawa)
# Full R6 6-limb sculpted high-poly O-Yoroi samurai armor + Odachi!
# =========================================================================
def build_boss_shogun():
    clear_scene()
    aid = "Boss_KuroganeNoOni_HQ"
    mat_iron = make_pbr_mat(f"{aid}_Iron", (0.035, 0.035, 0.045), (0.095, 0.095, 0.115), (0.18, 0.18, 0.20), rough=0.28, metal=0.62, scale=9.0, bump_str=0.42, voronoi=True)
    mat_crim = make_pbr_mat(f"{aid}_Crim", (0.28, 0.022, 0.026), (0.58, 0.055, 0.052), rough=0.44, metal=0.10, scale=12.0, bump_str=0.35)
    mat_gold = make_pbr_mat(f"{aid}_Gold", (0.68, 0.48, 0.12), (0.96, 0.78, 0.26), rough=0.22, metal=0.68, scale=10.0, bump_str=0.22)
    mat_keg  = make_pbr_mat(f"{aid}_Keg",  (0.02, 0.01, 0.03), (0.09, 0.025, 0.08), (0.20, 0.04, 0.07), rough=0.18, metal=0.22, scale=7.0, bump_str=0.65, voronoi=True)
    mat_neon = make_emissive_mat(f"{aid}_Neon", (1.0, 0.14, 0.12), strength=9.0)

    handle = add_handle_cube("Handle")

    # ---- HEAD: Kabuto War Helmet + Shikoro Neck Guard + 24K Kuwagata + Oni Horns + Menpo Mask ----
    hy = 1.5
    bm_hi, bm_hc, bm_hg, bm_hk, bm_he = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()
    # Sculpted domed Kabuto bowl (sujibachi ribs)
    add_organic_blister(bm_hi, (0.0, hy + 0.32, 0.02), (0.78, 0.62, 0.80), subdiv=3, noise_amp=0.04, seed=1)
    # Visor brim (mabizashi) & 3 tiered flared shikoro neck-guard plates around back & sides
    add_curved_plate(bm_hi, (0.0, hy + 0.34, -0.78), 1.32, 0.24, 0.07, curve_rad=0.80, tilt_x_deg=-26, segs_u=10, segs_v=3)
    add_curved_plate(bm_hg, (0.0, hy + 0.32, -0.82), 1.34, 0.08, 0.08, curve_rad=0.82, tilt_x_deg=-26, segs_u=10, segs_v=2)
    for tier in range(3):
        yy = hy + 0.12 - tier * 0.20
        rr = 0.82 + tier * 0.10
        add_curved_plate(bm_hi, (0.0, yy, rr), 2.35 + tier * 0.18, 0.19, 0.07, curve_rad=rr, rot_y_deg=180, tilt_x_deg=-16, segs_u=12, segs_v=3)
        add_curved_plate(bm_hc, (0.0, yy - 0.06, rr + 0.02), 2.30 + tier * 0.18, 0.06, 0.06, curve_rad=rr + 0.02, rot_y_deg=180, tilt_x_deg=-16, segs_u=10, segs_v=2)
    # Colossal 24K Gold Kuwagata Crescent Crest + Center Sun Disc (Maedate)
    add_organic_blister(bm_hg, (0.0, hy + 0.56, -0.82), (0.22, 0.22, 0.08), subdiv=2, noise_amp=0.02, seed=2)
    for s in (-1, 1):
        add_curved_tube(bm_hg, [
            (s * 0.14, hy + 0.58, -0.82),
            (s * 0.62, hy + 0.92, -0.78),
            (s * 0.92, hy + 1.48, -0.66),
            (s * 0.66, hy + 1.98, -0.56),
        ], [0.11, 0.15, 0.11, 0.015], segs=8, taper_tip=True, flat_ratio=0.35, seed=s)
        # Twin cursed obsidian Oni horns piercing right through the Kabuto temples!
        add_crystal_spire(bm_hk, (s * 0.42, hy + 0.62, -0.22), (s * 0.48, 0.86, -0.20), 1.38, 0.15, sides=6, bend_rbx=(s * -0.18, 0.18, 0.35), seed=10 + s)
    # Snarling iron Menpo Demon Mask + 4 gilded fangs
    add_curved_plate(bm_hi, (0.0, hy - 0.18, -0.66), 1.18, 0.58, 0.10, curve_rad=0.68, segs_u=10, segs_v=4)
    add_curved_plate(bm_hc, (0.0, hy - 0.46, -0.64), 1.12, 0.22, 0.08, curve_rad=0.68, tilt_x_deg=15, segs_u=8, segs_v=3)
    for fx in (-0.28, -0.10, 0.10, 0.28):
        add_crystal_spire(bm_hg, (fx, hy - 0.32, -0.72), (0, 0.85, -0.5), 0.22, 0.045, sides=4, seed=int(fx * 20))
    # Blazing crimson Neon Oni eyes
    for s in (-1, 1):
        add_organic_blister(bm_he, (s * 0.24, hy + 0.10, -0.66), (0.10, 0.052, 0.04), subdiv=2, noise_amp=0.02, seed=s)
    head_armor = join_objs([make_obj("H_I", bm_hi, mat_iron), make_obj("H_C", bm_hc, mat_crim), make_obj("H_G", bm_hg, mat_gold), make_obj("H_K", bm_hk, mat_keg)], "Head_Armor")
    head_eye   = make_obj("Head_Eye", bm_he, mat_neon)

    # ---- TORSO: Layered O-Yoroi Cuirass + Kusazuri Tassets + Kegare Shoulder Eruption + War Cape ----
    bm_ti, bm_tc, bm_tg, bm_tk, bm_tn = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()
    # Core armored chest block
    add_box(bm_ti, (0.0, 0.05, 0.0), (2.14, 2.08, 1.18), bevel=0.14)
    # 5 horizontal overlapping lamellar armor lames (front & back) + vermilion silk odoshi lacing!
    for i in range(5):
        yy = 0.72 - i * 0.34
        add_curved_plate(bm_ti, (0.0, yy, -0.64), 2.18, 0.26, 0.09, curve_rad=2.4, segs_u=10, segs_v=3)
        add_curved_plate(bm_tc, (0.0, yy - 0.10, -0.66), 2.12, 0.09, 0.08, curve_rad=2.4, segs_u=10, segs_v=2)
        add_curved_plate(bm_ti, (0.0, yy,  0.64), 2.18, 0.26, 0.09, curve_rad=2.4, rot_y_deg=180, segs_u=10, segs_v=3)
        add_curved_plate(bm_tc, (0.0, yy - 0.10,  0.66), 2.12, 0.09, 0.08, curve_rad=2.4, rot_y_deg=180, segs_u=10, segs_v=2)
    # Ornate 24K Gold Shogun Mon Breastplate Crest & Obi Belt Buckle
    add_box(bm_tg, (0.0, 0.44, -0.71), (0.58, 0.58, 0.10), rot_deg=(0, 0, 45), bevel=0.03)
    add_box(bm_tc, (0.0, 0.44, -0.75), (0.32, 0.32, 0.08), rot_deg=(0, 0, 45), bevel=0.02)
    add_box(bm_tg, (0.0, -0.82, 0.0), (2.26, 0.26, 1.32), bevel=0.05)
    # Layered Kusazuri armored hip skirt tassets (front, back, sides)
    for ang, ox, oz in [(0, 0, -0.66), (180, 0, 0.66), (90, 1.12, 0), (-90, -1.12, 0)]:
        w = 1.65 if abs(ang) in (0, 180) else 0.96
        for k in range(3):
            add_curved_plate(bm_ti, (ox * (1 + k * 0.06), -1.12 - k * 0.26, oz * (1 + k * 0.06)), w, 0.24, 0.08, curve_rad=2.2, rot_y_deg=ang, tilt_x_deg=12, segs_u=8, segs_v=2)
            add_curved_plate(bm_tc, (ox * (1 + k * 0.06), -1.20 - k * 0.26, oz * (1 + k * 0.06)), w - 0.08, 0.07, 0.08, curve_rad=2.2, rot_y_deg=ang, tilt_x_deg=12, segs_u=6, segs_v=2)
    # Colossal asymmetrical Kegare obsidian crystal burst from upper-left back + tattered crimson war cape!
    add_organic_blister(bm_tk, (-0.58, 0.72, 0.56), (0.64, 0.56, 0.46), subdiv=3, noise_amp=0.25, seed=21)
    for b, d, l, r, sd in [
        ((-0.65, 0.88, 0.58), (-0.58, 0.72, 0.55), 1.68, 0.22, 31),
        ((-0.25, 0.85, 0.65), (-0.12, 0.75, 0.65), 1.35, 0.18, 32),
        ((-0.82, 0.55, 0.48), (-0.82, 0.42, 0.45), 1.12, 0.16, 33),
    ]:
        add_crystal_spire(bm_tk, b, d, l, r, sides=6, seed=sd)
    add_crystal_spire(bm_tn, (-0.65, 0.88, 0.58), (-0.58, 0.72, 0.55), 0.95, 0.10, sides=5, seed=31)
    add_organic_blister(bm_tn, (0.0, 0.44, -0.78), (0.14, 0.14, 0.05), subdiv=2, noise_amp=0.05, seed=39)
    # Tattered Crimson Shogun Jinbaori War Cape flowing behind back
    for cx in (-0.68, 0.0, 0.68):
        add_ribbon(bm_tc, [
            (cx, 0.92, 0.68), (cx * 1.12, 0.12, 0.96), (cx * 1.24, -0.82, 1.18), (cx * 1.34, -1.85, 1.32)
        ], [0.76, 0.82, 0.74, 0.48], thick=0.05)

    torso_armor = join_objs([make_obj("T_I", bm_ti, mat_iron), make_obj("T_C", bm_tc, mat_crim), make_obj("T_G", bm_tg, mat_gold), make_obj("T_K", bm_tk, mat_keg)], "Torso_Armor")
    torso_glow  = make_obj("Torso_Glow", bm_tn, mat_neon)

    # ---- ARMS (LArm & RArm): 4-Tier Flared Sode Pauldrons + Kote Bracers + Kegare Spikes ----
    arm_objs = []
    for side, aname in ((-1, "LArm_Armor"), (1, "RArm_Armor")):
        ax = side * 1.5
        bm_ai, bm_ac, bm_ag, bm_ak = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()
        add_box(bm_ai, (ax, 0.0, 0.0), (1.08, 2.02, 1.08), bevel=0.10)
        # 4-tier layered Sode samurai shoulder pauldron curving outward
        for k in range(4):
            yy = 0.88 - k * 0.24
            xx = ax + side * (0.52 + k * 0.08)
            add_curved_plate(bm_ai, (xx, yy, 0.0), 1.32, 0.24, 0.08, curve_rad=1.4, rot_y_deg=side * 90, tilt_x_deg=18, segs_u=8, segs_v=2)
            add_curved_plate(bm_ac, (xx + side * 0.02, yy - 0.08, 0.0), 1.26, 0.07, 0.07, curve_rad=1.4, rot_y_deg=side * 90, tilt_x_deg=18, segs_u=6, segs_v=2)
        # Top gold pauldron trim & jagged Kegare shoulder spikes
        add_box(bm_ag, (ax + side * 0.32, 1.04, 0.0), (0.68, 0.14, 1.24), rot_deg=(0, 0, side * -12), bevel=0.03)
        add_crystal_spire(bm_ak, (ax + side * 0.45, 0.96, 0.0), (side * 0.72, 0.75, 0.10), 1.08, 0.16, sides=6, seed=40 + side)
        # Armored Kote forearm vambrace + gold cuff
        add_box(bm_ai, (ax, -0.52, 0.0), (1.18, 0.76, 1.18), bevel=0.08)
        add_box(bm_ag, (ax, -0.88, 0.0), (1.22, 0.14, 1.22), bevel=0.03)
        arm_objs.append(join_objs([make_obj(aname+"I", bm_ai, mat_iron), make_obj(aname+"C", bm_ac, mat_crim), make_obj(aname+"G", bm_ag, mat_gold), make_obj(aname+"K", bm_ak, mat_keg)], aname))

    # ---- LEGS (LLeg & RLeg): Suneate Greaves + Flared Gold Knee Guards + Sabatons ----
    leg_objs = []
    for side, lname in ((-1, "LLeg_Armor"), (1, "RLeg_Armor")):
        lx, ly = side * 0.5, -2.0
        bm_li, bm_lc, bm_lg = bmesh.new(), bmesh.new(), bmesh.new()
        add_box(bm_li, (lx, ly, 0.0), (1.08, 2.02, 1.08), bevel=0.10)
        # Crimson shin lacing front plates + gold flared knee guard (tateage)
        add_box(bm_lc, (lx, ly - 0.15, -0.56), (0.86, 1.05, 0.14), bevel=0.04)
        add_box(bm_lg, (lx, ly + 0.34, -0.60), (0.94, 0.36, 0.18), rot_deg=(-14, 0, 0), bevel=0.04)
        add_box(bm_li, (lx, ly - 0.86, -0.14), (1.14, 0.34, 1.38), bevel=0.08)
        add_box(bm_lg, (lx, ly - 0.84, -0.78), (0.88, 0.16, 0.14), bevel=0.03)
        leg_objs.append(join_objs([make_obj(lname+"I", bm_li, mat_iron), make_obj(lname+"C", bm_lc, mat_crim), make_obj(lname+"G", bm_lg, mat_gold)], lname))

    # ---- HERO WEAPON (RArm): Colossal 7.6-Stud Curved Cursed Odachi Great-Katana + Crimson Neon Edge! ----
    bm_wi, bm_wc, bm_wg, bm_we = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()
    rx, ry = 1.5, -0.96
    # Diamond-wrapped Tsuka hilt extending behind fist (+Z) + Gold Kashira pommel + Ornate Tsuba guard
    add_curved_tube(bm_wc, [(rx, ry, 1.45), (rx, ry, -0.35)], [0.11, 0.12], segs=10, taper_tip=False, flat_ratio=0.72)
    add_box(bm_wg, (rx, ry, 1.50), (0.24, 0.26, 0.18), bevel=0.04)
    # Circular sculpted 24K Gold Dragon Tsuba guard
    add_curved_tube(bm_wg, [(rx, ry, -0.40), (rx, ry, -0.52)], [0.46, 0.46], segs=16, taper_tip=False)
    add_box(bm_wg, (rx, ry, -0.62), (0.22, 0.28, 0.26), bevel=0.03)
    # 7.0-stud sweeping curved forged Odachi blade extending forward (-Z) with subtle upward sori curve!
    blade_pts = []
    blade_w = []
    edge_pts = []
    for i in range(14):
        u = i / 13.0
        bz = -0.68 - u * 6.95
        by = ry + (u * u) * 0.72
        blade_pts.append((rx, by, bz))
        blade_w.append(0.36 * (1.0 - 0.30 * u))
        edge_pts.append((rx, by - blade_w[-1] * 0.48, bz))
    add_blade_curve(bm_wi, blade_pts, blade_w, spine_thick=0.075)
    # Blazing crimson Neon blood-hamon cutting edge along the full 7-stud blade!
    add_curved_tube(bm_we, edge_pts, [0.038 * (1.0 - 0.4 * (i / 13.0)) for i in range(14)], segs=6, taper_tip=True)

    rarm_odachi = join_objs([make_obj("W_I", bm_wi, mat_iron), make_obj("W_C", bm_wc, mat_crim), make_obj("W_G", bm_wg, mat_gold)], "RArm_Odachi")
    rarm_edge   = make_obj("RArm_Edge", bm_we, mat_neon)

    solid = [head_armor, torso_armor] + arm_objs + leg_objs + [rarm_odachi]
    for o in solid:
        decimate_if_needed(o, 13000)
    smart_unwrap(solid)
    bake_pbr(aid, solid, 1024, baked_metallic=0.48)
    all_objs = [handle, head_armor, head_eye, torso_armor, torso_glow] + arm_objs + leg_objs + [rarm_odachi, rarm_edge]
    fbx = export_fbx(aid, all_objs, handle)
    prev = render_preview(aid, [o for o in all_objs if o != handle], res=(600, 600), cam_vec=(-0.55, -0.82, 0.16))
    return {"id": aid, "fbx": fbx, "preview": prev, "parts": [o.name for o in all_objs]}


# =========================================================================
# 6. Boss_YomiTengu_HQ (NEW Raid Boss #2 — YOMI NO DAITENGU · Storm Lord)
# Full R6 6-limb sculpted high-poly Yamabushi armor + 13-stud Crow Wings + Vajra Naginata!
# =========================================================================
def build_boss_tengu():
    clear_scene()
    aid = "Boss_YomiTengu_HQ"
    mat_ind  = make_pbr_mat(f"{aid}_Indigo", (0.025, 0.032, 0.075), (0.065, 0.078, 0.165), (0.12, 0.14, 0.24), rough=0.45, metal=0.18, scale=10.0, bump_str=0.42)
    mat_mask = make_pbr_mat(f"{aid}_TenguRed", (0.42, 0.028, 0.025), (0.76, 0.068, 0.055), rough=0.22, metal=0.14, scale=9.0, bump_str=0.30)
    mat_gold = make_pbr_mat(f"{aid}_Gold", (0.68, 0.50, 0.14), (0.98, 0.80, 0.28), rough=0.20, metal=0.68, scale=10.0, bump_str=0.22)
    mat_wing = make_pbr_mat(f"{aid}_ObsFeather", (0.015, 0.018, 0.032), (0.045, 0.055, 0.11), (0.09, 0.12, 0.22), rough=0.26, metal=0.35, scale=12.0, bump_str=0.55, voronoi=True)
    mat_mane = make_pbr_mat(f"{aid}_WhiteMane", (0.68, 0.72, 0.78), (0.92, 0.94, 0.98), rough=0.52, metal=0.05, scale=14.0, bump_str=0.45)
    mat_cyan = make_emissive_mat(f"{aid}_StormCyan", (0.24, 0.88, 1.0), strength=9.5)

    handle = add_handle_cube("Handle")

    # ---- HEAD: Crimson Daitengu Long-Nosed Demon Mask + Tokin Pillbox Cap + White Spirit Mane ----
    hy = 1.5
    bm_hr, bm_hg, bm_hw, bm_hi, bm_he = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()
    # Sculpted Tengu Demon Mask base
    add_organic_blister(bm_hr, (0.0, hy + 0.02, -0.05), (0.68, 0.66, 0.68), subdiv=3, noise_amp=0.05, seed=1)
    # ICONIC LONG CURVED DAITENGU NOSE jutting forward (-Z)!!
    add_curved_tube(bm_hr, [
        (0.0, hy + 0.02, -0.58), (0.0, hy - 0.02, -0.96), (0.0, hy - 0.10, -1.32), (0.0, hy - 0.18, -1.52)
    ], [0.22, 0.17, 0.13, 0.08], segs=12, taper_tip=False, seed=2)
    # Furrowed fierce demon brow ridges + gilded tusks
    for s in (-1, 1):
        add_curved_tube(bm_hw, [
            (s * 0.08, hy + 0.22, -0.68), (s * 0.34, hy + 0.34, -0.66), (s * 0.56, hy + 0.28, -0.52)
        ], [0.06, 0.085, 0.03], segs=7, taper_tip=True, seed=s)
        add_crystal_spire(bm_hg, (s * 0.24, hy - 0.30, -0.66), (s * 0.12, 0.85, -0.45), 0.26, 0.055, sides=4, seed=s + 5)
        # Blazing Electric-Cyan Tengu Eyes!
        add_organic_blister(bm_he, (s * 0.25, hy + 0.14, -0.67), (0.105, 0.058, 0.042), subdiv=2, noise_amp=0.02, seed=s)
    # Traditional black & 24K gold Tokin Yamabushi Pillbox Cap perched on forehead!
    add_curved_tube(bm_hi, [(0.0, hy + 0.56, -0.22), (0.0, hy + 0.96, -0.32)], [0.34, 0.30], segs=12, taper_tip=False)
    add_curved_tube(bm_hg, [(0.0, hy + 0.56, -0.22), (0.0, hy + 0.65, -0.24)], [0.37, 0.37], segs=12, taper_tip=False)
    # Swept snow-white Tengu Spirit Mane streaming back & flaring around collar
    for k in range(7):
        ang = -0.85 + (k / 6.0) * 1.70
        sx, sz = math.sin(ang) * 0.58, math.cos(ang) * 0.52
        add_curved_tube(bm_hw, [
            (sx, hy + 0.38, sz * 0.6), (sx * 1.35, hy + 0.16, sz + 0.35), (sx * 1.55, hy - 0.35, sz + 0.65), (sx * 1.42, hy - 0.85, sz + 0.78)
        ], [0.20, 0.16, 0.11, 0.02], segs=7, taper_tip=True, noise_amp=0.02, seed=10 + k)
    head_armor = join_objs([make_obj("H_R", bm_hr, mat_mask), make_obj("H_G", bm_hg, mat_gold), make_obj("H_W", bm_hw, mat_mane), make_obj("H_I", bm_hi, mat_ind)], "Head_Armor")
    head_eye   = make_obj("Head_Eye", bm_he, mat_cyan)

    # ---- TORSO + COLOSSAL 8-STUD SPREAD OBSIDIAN CROW WINGS (13+ studs wide at 1.65x Boss Scale!!) ----
    bm_ti, bm_tg, bm_tw, bm_tm, bm_tn = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()
    add_box(bm_ti, (0.0, 0.05, 0.0), (2.12, 2.08, 1.16), bevel=0.14)
    # Yamabushi armored chest plates + braided sacred Shimenawa sash & gold lightning emblem
    add_curved_plate(bm_ti, (0.0, 0.35, -0.62), 2.05, 1.25, 0.10, curve_rad=2.2, segs_u=10, segs_v=4)
    add_box(bm_tg, (0.0, 0.42, -0.70), (0.62, 0.62, 0.10), rot_deg=(0, 0, 45), bevel=0.03)
    add_organic_blister(bm_tn, (0.0, 0.42, -0.74), (0.18, 0.18, 0.06), subdiv=2, noise_amp=0.04, seed=1)
    # Thick white-gold braided Shimenawa rope wrapped diagonally across torso & waist
    add_curved_tube(bm_tm, [
        (-1.05, 0.85, -0.58), (-0.35, 0.25, -0.68), (0.45, -0.35, -0.68), (1.08, -0.78, -0.45),
        (1.08, -0.78, 0.55), (0.0, -0.78, 0.68), (-1.08, -0.78, 0.55), (-1.08, -0.78, -0.45)
    ], [0.16, 0.18, 0.18, 0.17, 0.17, 0.19, 0.17, 0.16], segs=9, taper_tip=False, twist=6.5, noise_amp=0.02, seed=5)
    # Yamabushi white pompom sash orbs (Yuigesa) on chest!
    for py in (0.62, 0.12, -0.38):
        for s in (-1, 1):
            add_organic_blister(bm_tm, (s * 0.64, py, -0.68), (0.18, 0.18, 0.14), subdiv=2, noise_amp=0.12, seed=int(py * 10 + s))

    # COLOSSAL SPREAD OBSIDIAN CROW WINGS (3 tiers of sculpted curved feathers per wing!)
    for s in (-1, 1):
        # Sweeping sculpted wing arm bone arch (shoulder -> high wing-wrist -> outer tip)
        wing_arch = [
            (s * 0.42, 0.68, 0.58),
            (s * 1.45, 1.55, 0.88),
            (s * 2.85, 2.05, 1.15),
            (s * 4.15, 1.72, 1.35),
        ]
        add_curved_tube(bm_tw, wing_arch, [0.24, 0.20, 0.15, 0.06], segs=9, taper_tip=True, seed=20 + s)
        # Electric-cyan storm lightning vein pulsing right along the wing arch!
        add_curved_tube(bm_tn, [
            (s * 0.52, 0.72, 0.64), (s * 1.50, 1.58, 0.96), (s * 2.85, 2.05, 1.24), (s * 3.95, 1.74, 1.42)
        ], [0.065, 0.06, 0.05, 0.02], segs=6, taper_tip=True, seed=25 + s)
        # 10 long sweeping primary obsidian pinion feathers fanning outward & downward!
        for fi in range(10):
            u = fi / 9.0
            # Interpolate attachment along arch
            if u < 0.35:
                f = u / 0.35
                bx = s * (0.55 + f * 0.95); by = 0.75 + f * 0.82; bz = 0.62 + f * 0.26
            elif u < 0.70:
                f = (u - 0.35) / 0.35
                bx = s * (1.50 + f * 1.35); by = 1.57 + f * 0.46; bz = 0.88 + f * 0.27
            else:
                f = (u - 0.70) / 0.30
                bx = s * (2.85 + f * 1.25); by = 2.03 - f * 0.30; bz = 1.15 + f * 0.20
            flen = 1.85 + math.sin(u * math.pi) * 1.65 + (0.65 if u > 0.7 else 0.0)
            out_x = s * (0.28 + u * 0.82)
            dn_y  = -1.0 + u * 0.62
            bk_z  = 0.25 + u * 0.18
            fdir  = Vector((out_x, dn_y, bk_z)).normalized()
            fpts = [
                (bx, by, bz),
                (bx + fdir.x * flen * 0.35, by + fdir.y * flen * 0.35, bz + fdir.z * flen * 0.35),
                (bx + fdir.x * flen * 0.72, by + fdir.y * flen * 0.72 - 0.12, bz + fdir.z * flen * 0.72 + 0.10),
                (bx + fdir.x * flen,        by + fdir.y * flen - 0.25,        bz + fdir.z * flen + 0.22),
            ]
            add_ribbon(bm_tw, fpts, [0.46, 0.56, 0.40, 0.08], thick=0.065, normal_hint_rbx=(0.0, 0.15, 1.0))
            # Overlapping secondary covert feather tier for lush thick dark crow wings!
            c_pts = [
                (bx, by + 0.05, bz + 0.08),
                (bx + fdir.x * flen * 0.24, by + fdir.y * flen * 0.24, bz + fdir.z * flen * 0.24 + 0.10),
                (bx + fdir.x * flen * 0.50, by + fdir.y * flen * 0.50, bz + fdir.z * flen * 0.50 + 0.14),
            ]
            add_ribbon(bm_tw, c_pts, [0.44, 0.48, 0.16], thick=0.060, normal_hint_rbx=(0.0, 0.15, 1.0))
            # Secondary glowing storm feather quills on outer 4 pinions!
            if fi >= 6:
                add_curved_tube(bm_tn, fpts[:3], [0.038, 0.030, 0.014], segs=5, taper_tip=True)

    torso_armor = join_objs([make_obj("T_I", bm_ti, mat_ind), make_obj("T_G", bm_tg, mat_gold), make_obj("T_W", bm_tw, mat_wing), make_obj("T_M", bm_tm, mat_mane)], "Torso_Armor")
    torso_glow  = make_obj("Torso_Glow", bm_tn, mat_cyan)

    # ---- ARMS: Feathered Yamabushi Pauldrons + Gilded Bracers + Bird-of-Prey Talon Gauntlets ----
    arm_objs = []
    for side, aname in ((-1, "LArm_Armor"), (1, "RArm_Armor")):
        ax = side * 1.5
        bm_ai, bm_aw, bm_ag = bmesh.new(), bmesh.new(), bmesh.new()
        add_box(bm_ai, (ax, 0.0, 0.0), (1.06, 2.02, 1.06), bevel=0.10)
        # Swept feathered shoulder mantle (3 curved obsidian plumes per shoulder!)
        for k in range(3):
            add_ribbon(bm_aw, [
                (ax + side * 0.25, 0.96 - k * 0.18, -0.15 + k * 0.18),
                (ax + side * 0.75, 0.72 - k * 0.22,  0.05 + k * 0.22),
                (ax + side * 1.05, 0.28 - k * 0.25,  0.22 + k * 0.26),
            ], [0.46, 0.52, 0.14], thick=0.06)
        add_box(bm_ag, (ax, -0.48, 0.0), (1.16, 0.72, 1.16), bevel=0.08)
        # Sharp obsidian talon claws on left hand (right hand grips Naginata!)
        if side == -1:
            for j, ox in enumerate((-0.26, 0.0, 0.26)):
                add_curved_tube(bm_aw, [
                    (ax + ox, -1.02, -0.24), (ax + ox * 0.9, -1.35, -0.44), (ax + ox * 0.7, -1.62, -0.62)
                ], [0.075, 0.05, 0.012], segs=7, taper_tip=True)
        arm_objs.append(join_objs([make_obj(aname+"I", bm_ai, mat_ind), make_obj(aname+"W", bm_aw, mat_wing), make_obj(aname+"G", bm_ag, mat_gold)], aname))

    # ---- LEGS: Storm Hakama Armor + Iconic High Wooden Tengu-Geta War Stilts ----
    leg_objs = []
    for side, lname in ((-1, "LLeg_Armor"), (1, "RLeg_Armor")):
        lx, ly = side * 0.5, -2.0
        bm_li, bm_lg, bm_lr = bmesh.new(), bmesh.new(), bmesh.new()
        add_box(bm_li, (lx, ly + 0.18, 0.0), (1.16, 1.66, 1.16), bevel=0.12)
        add_box(bm_lg, (lx, ly + 0.35, -0.62), (0.86, 0.34, 0.16), rot_deg=(-12, 0, 0), bevel=0.04)
        # Crimson-lacquered Tengu-Geta platform sandal + tall center stilt tooth!
        add_box(bm_lr, (lx, ly - 0.66, -0.10), (1.12, 0.18, 1.38), bevel=0.04)
        add_box(bm_lr, (lx, ly - 0.88, -0.05), (1.04, 0.30, 0.32), bevel=0.03)
        leg_objs.append(join_objs([make_obj(lname+"I", bm_li, mat_ind), make_obj(lname+"G", bm_lg, mat_gold), make_obj(lname+"R", bm_lr, mat_mask)], lname))

    # ---- HERO WEAPON (RArm): Colossal 7.8-Stud Vajra Storm Naginata War Halberd + Cyan Lightning Edge! ----
    bm_wi, bm_wg, bm_wm, bm_we = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()
    rx, ry = 1.5, -0.96
    # Long dark-iron & gold-banded polearm shaft (+2.2 back to -4.2 front)
    add_curved_tube(bm_wi, [(rx, ry, 2.35), (rx, ry, -4.15)], [0.10, 0.11], segs=10, taper_tip=False)
    # Ornate 24K Gold 4-Prong Vajra Lightning Finial on the butt end (+Z)!
    add_organic_blister(bm_wg, (rx, ry, 2.48), (0.24, 0.24, 0.24), subdiv=2, noise_amp=0.04, seed=1)
    for k in range(4):
        ang = k * (math.pi * 0.5)
        dx, dy = math.cos(ang) * 0.34, math.sin(ang) * 0.34
        add_curved_tube(bm_wg, [(rx, ry, 2.52), (rx + dx, ry + dy, 2.86), (rx, ry, 3.22)], [0.06, 0.055, 0.02], segs=6, taper_tip=True)
    # Gilded collar + braided white storm-tassel rings near blade mount (-4.15)
    add_curved_tube(bm_wg, [(rx, ry, -3.90), (rx, ry, -4.35)], [0.18, 0.22], segs=12, taper_tip=False)
    add_organic_blister(bm_wm, (rx, ry - 0.22, -4.12), (0.14, 0.24, 0.14), subdiv=2, noise_amp=0.14, seed=2)
    # Wide sweeping curved Naginata Polearm Blade (-4.35 -> -7.55) with crackling electric-cyan edge!
    nag_pts, nag_w, edge_pts = [], [], []
    for i in range(12):
        u = i / 11.0
        bz = -4.35 - u * 3.15
        by = ry + (u * u) * 0.88
        w = 0.26 + math.sin(u * math.pi * 0.85) * 0.36
        nag_pts.append((rx, by, bz))
        nag_w.append(w)
        edge_pts.append((rx, by - w * 0.48, bz))
    add_blade_curve(bm_wi, nag_pts, nag_w, spine_thick=0.07)
    add_curved_tube(bm_we, edge_pts, [0.042 * (1.0 - 0.35 * (i / 11.0)) for i in range(12)], segs=6, taper_tip=True)

    rarm_nag  = join_objs([make_obj("W_I", bm_wi, mat_ind), make_obj("W_G", bm_wg, mat_gold), make_obj("W_M", bm_wm, mat_mane)], "RArm_Naginata")
    rarm_edge = make_obj("RArm_Edge", bm_we, mat_cyan)

    solid = [head_armor, torso_armor] + arm_objs + leg_objs + [rarm_nag]
    for o in solid:
        decimate_if_needed(o, 13500)
    smart_unwrap(solid)
    bake_pbr(aid, solid, 1024, baked_metallic=0.38)
    all_objs = [handle, head_armor, head_eye, torso_armor, torso_glow] + arm_objs + leg_objs + [rarm_nag, rarm_edge]
    fbx = export_fbx(aid, all_objs, handle)
    prev = render_preview(aid, [o for o in all_objs if o != handle], res=(640, 640), cam_vec=(-0.48, -0.86, 0.16))
    return {"id": aid, "fbx": fbx, "preview": prev, "parts": [o.name for o in all_objs]}


if __name__ == "__main__":
    sel = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "all"
    builders = {
        "brute":    build_brute_mutant,
        "screamer": build_screamer_onryo,
        "crawler":  build_crawler_haiyori,
        "gaki":     build_gaki_bile,
        "shogun":   build_boss_shogun,
        "tengu":    build_boss_tengu,
    }
    keys = list(builders.keys()) if sel == "all" else [sel]
    results = []
    for k in keys:
        r = builders[k]()
        results.append(r)
        print("BUILT:", r["id"], "parts=", len(r["parts"]))
    man_path = os.path.join(OUT_ROOT, "boss_special_manifest.json")
    with open(man_path, "w", encoding="utf-8") as f:
        json.dump(results, f, indent=2)
    print("ALL_SPECIALS_BOSSES_DONE:", len(results))
