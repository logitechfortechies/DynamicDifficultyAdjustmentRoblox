# kegare_horror_hq.py — High-Poly PBR Blender Kegare Corruption Kit for Shimokawa Ward Enemies
# Builds 4 modular high-poly cursed corruption attachments in exact 1:1 Roblox R6 stud coordinates:
#   1. KH_HeadIchor   (Head: weeping obsidian ichor veins + glowing Neon horror eyes)
#   2. KH_CrownGrowth (Head: asymmetric twisted obsidian-amethyst crystal horns & skull tendrils)
#   3. KH_BackSpines  (Torso: dorsal obsidian crystal spines, shoulder veins & scorched curled ofuda)
#   4. KH_ClawArm     (Arm: spiraling blackened ichor tendrils + 5 curved obsidian/bone horror claws)
# Bakes 1024x1024 Cycles OPTIX PBR maps, exports 1:1 Studio-scale FBX with embedded textures,
# and renders transparent Cycles previews + contact sheet.
import bpy
import bmesh
import math
import os
import json
import random
from mathutils import Vector, Matrix, Euler, noise

ROOT = r"C:\Users\ACER\Documents\TheLastNoobian"
OUT_ROOT = os.path.join(ROOT, "Assets", "KegareHorror_HQ")
FBX_DIR = os.path.join(OUT_ROOT, "fbx")
TEX_DIR = os.path.join(OUT_ROOT, "tex")
PREV_DIR = os.path.join(OUT_ROOT, "preview")

for _d in (FBX_DIR, TEX_DIR, PREV_DIR):
    os.makedirs(_d, exist_ok=True)

R = math.radians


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


def decimate_if_needed(obj, max_tris=14000):
    tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    if tris <= max_tris:
        return
    ratio = max(0.15, (max_tris - 400) / max(1, tris))
    mod = obj.modifiers.new("Decimate", 'DECIMATE')
    mod.ratio = ratio
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=mod.name)


# ---- Organic Sculpting Primitives (Exact Blender Z-up -> Roblox Y-up on FBX export!) ----
# Note: FBX export uses axis_forward='-Z', axis_up='Y', so in Blender:
#   Roblox +X = Blender +X
#   Roblox +Y (up) = Blender +Z
#   Roblox -Z (front) = Blender +Y   (wait: let's verify! With axis_forward='-Z', axis_up='Y':
#   In Blender, front is -Y? Let's verify using exact coordinate transform!)
# Actually Blender FBX exporter maps:
#   axis_forward='-Z', axis_up='Y' maps Blender (X, Y, Z) -> FBX/Roblox (X, Z, -Y)!
#   Check: Blender (0, 0, +1) -> Roblox (0, +1, 0) [UP]
#          Blender (0, +1, 0) -> Roblox (0, 0, -1) [FRONT (-Z in Roblox!)]
#          Blender (0, -1, 0) -> Roblox (0, 0, +1) [BACK (+Z in Roblox!)]
#          Blender (+1, 0, 0) -> Roblox (+1, 0, 0) [RIGHT (+X in Roblox!)]
def r2b(x, y, z):
    """Convert Roblox stud coordinate (X right, Y up, Z back / -Z front) to Blender (X, -Z, Y)."""
    return Vector((x, -z, y))


def add_curved_tube(bm, pts_rbx, radii, segs=12, taper_tip=True, twist=0.0, noise_amp=0.0, seed=0):
    """Swept organic sculpted horn/tendril/claw along Roblox-space 3D curve."""
    pts = [r2b(p[0], p[1], p[2]) for p in pts_rbx]
    n = len(pts)
    rings = []
    for i in range(n):
        p = pts[i]
        if i == 0:
            t = (pts[1] - pts[0]).normalized()
        elif i == n - 1:
            t = (pts[-1] - pts[-2]).normalized()
        else:
            t = (pts[i + 1] - pts[i - 1]).normalized()
        up = Vector((0, 0, 1)) if abs(t.z) < 0.92 else Vector((1, 0, 0))
        u = t.cross(up).normalized()
        v = t.cross(u).normalized()
        rad = radii[i]
        ring = []
        frac = i / max(1, n - 1)
        for j in range(segs):
            ang = (j / segs) * math.tau + twist * frac
            # Faceted / organic fluted profile
            flute = 1.0 + 0.14 * math.sin(ang * 3.0 + seed) + 0.08 * math.cos(ang * 5.0 - seed * 1.7)
            r_local = rad * flute
            pos = p + (u * math.cos(ang) + v * math.sin(ang)) * r_local
            if noise_amp > 0:
                nv = noise.noise(pos * 4.5 + Vector((seed, seed * 0.7, 0)))
                pos += (u * math.cos(ang) + v * math.sin(ang)) * (nv * noise_amp * (0.3 + 0.7 * (1.0 - frac)))
            ring.append(bm.verts.new(pos))
        rings.append(ring)

    # Side faces
    for i in range(n - 1):
        r0, r1 = rings[i], rings[i + 1]
        for j in range(segs):
            jn = (j + 1) % segs
            bm.faces.new((r0[j], r0[jn], r1[jn], r1[j]))

    # Cap base
    base_c = bm.verts.new(pts[0])
    for j in range(segs):
        jn = (j + 1) % segs
        bm.faces.new((rings[0][jn], rings[0][j], base_c))

    # Cap tip
    if taper_tip:
        tip_dir = (pts[-1] - pts[-2]).normalized()
        tip_v = bm.verts.new(pts[-1] + tip_dir * (radii[-1] * 1.6 + 0.02))
        for j in range(segs):
            jn = (j + 1) % segs
            bm.faces.new((rings[-1][j], rings[-1][jn], tip_v))
    else:
        tip_c = bm.verts.new(pts[-1])
        for j in range(segs):
            jn = (j + 1) % segs
            bm.faces.new((rings[-1][j], rings[-1][jn], tip_c))


def add_crystal_spire(bm, base_rbx, dir_rbx, length, base_r, sides=6, bend_rbx=(0, 0, 0), seed=0):
    """Multi-tiered faceted obsidian-amethyst Kegare crystal spike."""
    p0 = Vector(base_rbx)
    d = Vector(dir_rbx).normalized()
    bend = Vector(bend_rbx)
    pts = []
    rads = []
    steps = 7
    for i in range(steps):
        u = i / (steps - 1)
        pos = p0 + d * (length * u) + bend * (u * u * length * 0.45)
        # Sharp obsidian crystal taper with organic flared base collar
        if u < 0.18:
            r = base_r * (1.15 - u * 0.8)
        else:
            r = base_r * (max(0.0, 1.0 - (u - 0.18) / 0.82) ** 0.78)
        pts.append(pos)
        rads.append(max(0.012, r))
    add_curved_tube(bm, pts, rads, segs=sides, taper_tip=True, twist=0.45, noise_amp=base_r * 0.14, seed=seed)


def add_organic_blister(bm, center_rbx, radius_xyz, subdiv=2, noise_amp=0.18, seed=0):
    """Organic pulsing Kegare tumor/root mass clinging to the host."""
    tmp = bmesh.new()
    bmesh.ops.create_icosphere(tmp, subdivisions=subdiv, radius=1.0)
    ctr = r2b(*center_rbx)
    rx, ry, rz = radius_xyz[0], radius_xyz[2], radius_xyz[1]
    for v in tmp.verts:
        nval = noise.noise(v.co * 2.2 + Vector((seed, seed * 1.3, seed * 0.5)))
        sc = 1.0 + nval * noise_amp
        v.co = Vector((v.co.x * rx * sc, v.co.y * ry * sc, v.co.z * rz * sc)) + ctr
    # Merge into bm
    vmap = {}
    for v in tmp.verts:
        vmap[v] = bm.verts.new(v.co)
    for f in tmp.faces:
        bm.faces.new([vmap[v] for v in f.verts])
    tmp.free()


def add_handle_cube(name="Handle"):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=0.14)
    return make_obj(name, bm, None, smooth=False)


# ---- Procedural Cycles PBR Materials ----
def make_kegare_obsidian_mat(name):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])

    # Layered organic vein noise + crystalline voronoi ridges
    n1 = nt.nodes.new("ShaderNodeTexNoise")
    n1.inputs["Scale"].default_value = 7.5
    n1.inputs["Detail"].default_value = 9.0
    n1.inputs["Roughness"].default_value = 0.65
    n1.inputs["Distortion"].default_value = 1.6
    nt.links.new(mp.outputs["Vector"], n1.inputs["Vector"])

    vor = nt.nodes.new("ShaderNodeTexVoronoi")
    vor.feature = 'DISTANCE_TO_EDGE'
    vor.inputs["Scale"].default_value = 9.0
    nt.links.new(mp.outputs["Vector"], vor.inputs["Vector"])

    # Color: Wet obsidian black -> deep bruised indigo-amethyst -> dark dried crimson-purple edges
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.25
    ramp.color_ramp.elements[0].color = (0.022, 0.014, 0.032, 1.0)
    e1 = ramp.color_ramp.elements.new(0.58)
    e1.color = (0.068, 0.026, 0.095, 1.0)
    ramp.color_ramp.elements[1].position = 0.85
    ramp.color_ramp.elements[1].color = (0.165, 0.038, 0.075, 1.0)
    nt.links.new(n1.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])

    # Glossy tar / wet obsidian roughness (0.14..0.38)
    rramp = nt.nodes.new("ShaderNodeMapRange")
    rramp.inputs["From Min"].default_value = 0.2
    rramp.inputs["From Max"].default_value = 0.85
    rramp.inputs["To Min"].default_value = 0.14
    rramp.inputs["To Max"].default_value = 0.42
    nt.links.new(n1.outputs["Fac"], rramp.inputs["Value"])
    nt.links.new(rramp.outputs["Result"], bsdf.inputs["Roughness"])

    # Subtle metallic sheen on obsidian crystal edges
    mramp = nt.nodes.new("ShaderNodeMapRange")
    mramp.inputs["From Min"].default_value = 0.0
    mramp.inputs["From Max"].default_value = 0.25
    mramp.inputs["To Min"].default_value = 0.55
    mramp.inputs["To Max"].default_value = 0.12
    nt.links.new(vor.outputs["Distance"], mramp.inputs["Value"])
    nt.links.new(mramp.outputs["Result"], bsdf.inputs["Metallic"])

    # Rich organic vein + crystal facet bump -> baked into Normal Map!
    mix_h = nt.nodes.new("ShaderNodeMath")
    mix_h.operation = 'ADD'
    nt.links.new(n1.outputs["Fac"], mix_h.inputs[0])
    nt.links.new(vor.outputs["Distance"], mix_h.inputs[1])

    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.65
    bump.inputs["Distance"].default_value = 0.08
    nt.links.new(mix_h.outputs["Value"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_bone_claw_mat(name):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    n1 = nt.nodes.new("ShaderNodeTexNoise")
    n1.inputs["Scale"].default_value = 11.0
    n1.inputs["Detail"].default_value = 8.0
    nt.links.new(tc.outputs["Object"], n1.inputs["Vector"])

    # Charred bone-ivory to blackened bloodstained tips
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.30
    ramp.color_ramp.elements[0].color = (0.045, 0.018, 0.025, 1.0)
    e1 = ramp.color_ramp.elements.new(0.55)
    e1.color = (0.24, 0.16, 0.13, 1.0)
    ramp.color_ramp.elements[1].position = 0.80
    ramp.color_ramp.elements[1].color = (0.58, 0.50, 0.39, 1.0)
    nt.links.new(n1.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.34
    bsdf.inputs["Metallic"].default_value = 0.08

    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.5
    nt.links.new(n1.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_scorched_ofuda_mat(name):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    n1 = nt.nodes.new("ShaderNodeTexNoise")
    n1.inputs["Scale"].default_value = 9.0
    n1.inputs["Detail"].default_value = 7.0
    nt.links.new(tc.outputs["Object"], n1.inputs["Vector"])

    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.25
    ramp.color_ramp.elements[0].color = (0.06, 0.04, 0.03, 1.0)    # burnt edge
    e1 = ramp.color_ramp.elements.new(0.52)
    e1.color = (0.62, 0.12, 0.09, 1.0)                             # vermilion seal ink
    ramp.color_ramp.elements[1].position = 0.72
    ramp.color_ramp.elements[1].color = (0.76, 0.68, 0.52, 1.0)    # aged washi paper
    nt.links.new(n1.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.82
    bsdf.inputs["Metallic"].default_value = 0.0
    return mat


def make_emissive_mat(name, col=(1.0, 0.22, 0.14), strength=7.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (col[0], col[1], col[2], 1.0)
    em.inputs["Strength"].default_value = strength
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    return mat


# ---- Cycles OPTIX 1024x1024 PBR Atlas Baker ----
def smart_unwrap(objs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.02)
    bpy.ops.object.mode_set(mode='OBJECT')


def bake_pbr(asset_id, objs, tex_size=1024):
    setup_optix(samples=16)
    scn = bpy.context.scene
    scn.render.bake.margin = 6
    scn.render.bake.use_clear = True

    paths = {}
    channels = [
        ("color",  'DIFFUSE',   'sRGB',     {"use_pass_direct": False, "use_pass_indirect": False, "use_pass_color": True}),
        ("rough",  'ROUGHNESS', 'Non-Color', {}),
        ("normal", 'NORMAL',    'Non-Color', {}),
    ]

    # Bake Metallic via emission swap trick? Wait: Blender 4/5 supports bake_type='GLOSSY' or direct socket bake —
    # Simplest & 100% clean across Blender 5.x: bake Color, Roughness, Normal (and fixed low-metallic obsidian looks glossy & vibrant in Roblox without dark metallic reflections!)
    for suffix, btype, cspace, flags in channels:
        img_name = f"{asset_id}_{suffix}"
        img = bpy.data.images.new(img_name, width=tex_size, height=tex_size, alpha=False)
        img.colorspace_settings.name = cspace

        # Attach active Image Texture node to every material on objs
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

    # Replace multi-materials on objs with a single clean baked Principled BSDF material for Roblox FBX import!
    baked_mat = bpy.data.materials.new(f"{asset_id}_BakedPBR")
    baked_mat.use_nodes = True
    nt = baked_mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Metallic"].default_value = 0.22
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_col = nt.nodes.new("ShaderNodeTexImage")
    tex_col.image = bpy.data.images.load(paths["color"])
    tex_col.image.colorspace_settings.name = 'sRGB'
    nt.links.new(tex_col.outputs["Color"], bsdf.inputs["Base Color"])

    tex_rgh = nt.nodes.new("ShaderNodeTexImage")
    tex_rgh.image = bpy.data.images.load(paths["rough"])
    tex_rgh.image.colorspace_settings.name = 'Non-Color'
    nt.links.new(tex_rgh.outputs["Color"], bsdf.inputs["Roughness"])

    tex_nrm = nt.nodes.new("ShaderNodeTexImage")
    tex_nrm.image = bpy.data.images.load(paths["normal"])
    tex_nrm.image.colorspace_settings.name = 'Non-Color'
    nrm_node = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tex_nrm.outputs["Color"], nrm_node.inputs["Color"])
    nt.links.new(nrm_node.outputs["Normal"], bsdf.inputs["Normal"])

    for o in objs:
        o.data.materials.clear()
        o.data.materials.append(baked_mat)

    return paths


def render_preview(asset_id, render_objs, res=(440, 440), samples=32):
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
    span = max((mx - mn).length, 0.5)

    lights = []
    def add_light(name, loc, energy, col, sz):
        ld = bpy.data.lights.new(name, 'AREA')
        ld.energy = energy; ld.color = col; ld.size = sz
        lo = bpy.data.objects.new(name, ld)
        lo.location = loc
        lo.rotation_euler = (ctr - loc).normalized().to_track_quat('-Z', 'Y').to_euler()
        scn.collection.objects.link(lo)
        lights.append(lo)

    add_light("Key",  ctr + Vector((span * 1.4, span * 1.6, span * 1.3)), 95 * span * span, (1.0, 0.94, 0.90), span * 1.4)
    add_light("Rim",  ctr + Vector((-span * 1.5, -span * 1.3, span * 1.2)), 110 * span * span, (0.75, 0.55, 1.0), span * 1.3)
    add_light("Fill", ctr + Vector((-span * 1.2, span * 1.2, -span * 0.4)), 45 * span * span, (0.85, 0.90, 1.0), span * 1.8)

    cam_d = bpy.data.cameras.new("PrevCam")
    cam_d.lens = 50
    cam = bpy.data.objects.new("PrevCam", cam_d)
    scn.collection.objects.link(cam)
    cam_dir = Vector((0.42, 0.88, 0.25)).normalized()
    cam.location = ctr + cam_dir * (span * 1.65)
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
# MODEL 1: KH_HeadIchor (Head corruption mask + glowing Neon horror eyes)
# =========================================================================
def build_head_ichor():
    clear_scene()
    aid = "KH_HeadIchor"
    mat_obs = make_kegare_obsidian_mat(f"{aid}_Obs")
    mat_eye = make_emissive_mat(f"{aid}_Eye", (1.0, 0.78, 0.35), strength=8.5)

    handle = add_handle_cube("Handle")

    # Sculpted weeping black Kegare tar/veins framing eye sockets & dripping down cheeks (R6 Head front = -Z, rad ~0.60)
    bm_body = bmesh.new()
    for side in (-1, 1):
        # Sunken orbital rim blister around each eye
        add_organic_blister(bm_body, (side * 0.21, 0.13, -0.57), (0.145, 0.115, 0.055), subdiv=2, noise_amp=0.22, seed=side * 7)
        # Dripping black ichor tear trails curving down cheeks
        add_curved_tube(bm_body, [
            (side * 0.21, 0.08, -0.60),
            (side * 0.23, -0.06, -0.61),
            (side * 0.25, -0.22, -0.59),
            (side * 0.23, -0.37, -0.56),
        ], [0.055, 0.042, 0.032, 0.014], segs=10, noise_amp=0.012, seed=side * 11)
        # Branching temple/brow vein tendrils crawling sideways across skull
        add_curved_tube(bm_body, [
            (side * 0.28, 0.19, -0.56),
            (side * 0.42, 0.24, -0.44),
            (side * 0.56, 0.21, -0.25),
            (side * 0.59, 0.12, -0.02),
        ], [0.042, 0.034, 0.025, 0.010], segs=8, noise_amp=0.010, seed=side * 19)
        add_curved_tube(bm_body, [
            (side * 0.17, 0.21, -0.58),
            (side * 0.10, 0.33, -0.56),
            (side * 0.04, 0.43, -0.51),
        ], [0.036, 0.026, 0.011], segs=8, noise_amp=0.008, seed=side * 23)
    # Dark jagged ichor streak from mouth corner
    add_curved_tube(bm_body, [
        (0.14, -0.18, -0.59), (0.18, -0.28, -0.58), (0.20, -0.41, -0.55)
    ], [0.038, 0.028, 0.012], segs=8, noise_amp=0.008, seed=31)
    add_curved_tube(bm_body, [
        (-0.12, -0.20, -0.59), (-0.16, -0.33, -0.57), (-0.15, -0.44, -0.54)
    ], [0.034, 0.024, 0.010], segs=8, noise_amp=0.008, seed=37)

    body = make_obj(f"{aid}_Body", bm_body, mat_obs, smooth=True)

    # Fierce glowing Neon horror eyes slightly proud of the sunken black sockets
    bm_eye = bmesh.new()
    for side in (-1, 1):
        add_organic_blister(bm_eye, (side * 0.205, 0.135, -0.618), (0.068, 0.046, 0.032), subdiv=2, noise_amp=0.03, seed=side)
    eye = make_obj("Head_Eye", bm_eye, mat_eye, smooth=True)

    decimate_if_needed(body, 12000)
    smart_unwrap([body])
    bake_pbr(aid, [body], 1024)
    fbx = export_fbx(aid, [handle, body, eye], handle)
    prev = render_preview(aid, [body, eye])
    return {"id": aid, "fbx": fbx, "preview": prev, "parts": [o.name for o in (handle, body, eye)]}


# =========================================================================
# MODEL 2: KH_CrownGrowth (Asymmetric obsidian crystal skull horns & roots)
# =========================================================================
def build_crown_growth():
    clear_scene()
    aid = "KH_CrownGrowth"
    mat_obs = make_kegare_obsidian_mat(f"{aid}_Obs")
    mat_glow = make_emissive_mat(f"{aid}_Glow", (0.78, 0.18, 0.95), strength=7.5)

    handle = add_handle_cube("Handle")
    bm_body = bmesh.new()
    bm_glow = bmesh.new()

    # Organic swollen ichor base root erupting from upper-left temple/crown of Head
    add_organic_blister(bm_body, (-0.34, 0.36, -0.18), (0.34, 0.28, 0.32), subdiv=3, noise_amp=0.25, seed=3)
    add_organic_blister(bm_body, (-0.18, 0.48, 0.10), (0.28, 0.22, 0.28), subdiv=2, noise_amp=0.24, seed=5)
    add_organic_blister(bm_body, (0.36, 0.32, 0.08), (0.22, 0.18, 0.22), subdiv=2, noise_amp=0.22, seed=9)

    # 7 asymmetric twisted obsidian crystal spires bursting outward/upward like cursed antlers
    spires = [
        ((-0.34, 0.42, -0.16), (-0.52, 0.85, -0.22), 1.12, 0.15, (-0.25, 0.15, 0.35), 11),
        ((-0.44, 0.32, -0.05), (-0.75, 0.62, 0.12),  0.86, 0.115,(-0.20, 0.25, 0.25), 17),
        ((-0.24, 0.48,  0.08), (-0.28, 0.92, 0.30),  0.92, 0.12, (0.10, 0.15, 0.35),  23),
        ((-0.38, 0.26, -0.28), (-0.60, 0.40, -0.55), 0.58, 0.085,(-0.15, 0.30, 0.05), 29),
        ((-0.14, 0.52, -0.22), (-0.15, 0.88, -0.35), 0.54, 0.075,(0.05, 0.20, 0.15),  31),
        (( 0.36, 0.36,  0.08), ( 0.62, 0.78, 0.18),  0.74, 0.105,(0.15, 0.15, 0.30),  37),
        (( 0.42, 0.28, -0.08), ( 0.78, 0.50, -0.20), 0.50, 0.075,(0.10, 0.25, 0.15),  41),
    ]
    for b, d, l, r, bend, sd in spires:
        add_crystal_spire(bm_body, b, d, l, r, sides=6, bend_rbx=bend, seed=sd)

    # Curling ichor tendrils gripping down the side of the head
    add_curved_tube(bm_body, [
        (-0.36, 0.32, -0.20), (-0.52, 0.12, -0.34), (-0.55, -0.14, -0.32), (-0.48, -0.35, -0.22)
    ], [0.065, 0.050, 0.036, 0.015], segs=9, noise_amp=0.015, seed=43)
    add_curved_tube(bm_body, [
        (-0.22, 0.44, 0.18), (-0.36, 0.22, 0.48), (-0.32, -0.08, 0.56), (-0.20, -0.32, 0.52)
    ], [0.060, 0.048, 0.034, 0.014], segs=9, noise_amp=0.015, seed=47)

    # Glowing cursed fissure seams inside the crystal bases
    add_crystal_spire(bm_glow, (-0.34, 0.42, -0.16), (-0.52, 0.85, -0.22), 0.55, 0.068, sides=5, bend_rbx=(-0.25, 0.15, 0.35), seed=11)
    add_crystal_spire(bm_glow, ( 0.36, 0.36,  0.08), ( 0.62, 0.78, 0.18),  0.42, 0.052, sides=5, bend_rbx=(0.15, 0.15, 0.30), seed=37)
    add_organic_blister(bm_glow, (-0.34, 0.36, -0.18), (0.20, 0.16, 0.20), subdiv=2, noise_amp=0.15, seed=53)

    body = make_obj(f"{aid}_Body", bm_body, mat_obs, smooth=True)
    glow = make_obj(f"{aid}_Glow", bm_glow, mat_glow, smooth=True)
    decimate_if_needed(body, 13000)
    smart_unwrap([body])
    bake_pbr(aid, [body], 1024)
    fbx = export_fbx(aid, [handle, body, glow], handle)
    prev = render_preview(aid, [body, glow])
    return {"id": aid, "fbx": fbx, "preview": prev, "parts": [o.name for o in (handle, body, glow)]}


# =========================================================================
# MODEL 3: KH_BackSpines (Torso dorsal obsidian spines + scorched ofuda)
# =========================================================================
def build_back_spines():
    clear_scene()
    aid = "KH_BackSpines"
    mat_obs = make_kegare_obsidian_mat(f"{aid}_Obs")
    mat_ofuda = make_scorched_ofuda_mat(f"{aid}_Ofuda")
    mat_glow = make_emissive_mat(f"{aid}_Glow", (0.85, 0.16, 0.24), strength=7.5)

    handle = add_handle_cube("Handle")
    bm_body = bmesh.new()
    bm_ofuda = bmesh.new()
    bm_glow = bmesh.new()

    # R6 Torso is 2.0(X) x 2.0(Y) x 1.0(Z), back face is Z = +0.50, top shoulder is Y = +1.0
    # Sculpted Kegare dorsal root ridge bursting out of upper spine & right shoulder blade
    for cx, cy, cz, rx, ry, rz, sd in [
        ( 0.08,  0.55, 0.46, 0.56, 0.42, 0.26, 1),
        (-0.26,  0.22, 0.48, 0.42, 0.46, 0.22, 2),
        ( 0.46,  0.74, 0.34, 0.38, 0.30, 0.34, 3),
        ( 0.00, -0.25, 0.48, 0.32, 0.40, 0.18, 4),
    ]:
        add_organic_blister(bm_body, (cx, cy, cz), (rx, ry, rz), subdiv=3, noise_amp=0.25, seed=sd)

    # 9 jagged dorsal obsidian crystal spines arching backward & upward over shoulder
    spines = [
        (( 0.36,  0.72, 0.46), ( 0.48, 0.72, 0.60), 1.48, 0.19, ( 0.15, 0.25, 0.25), 10),
        (( 0.05,  0.62, 0.52), ( 0.08, 0.65, 0.75), 1.32, 0.17, (-0.10, 0.20, 0.20), 12),
        ((-0.34,  0.58, 0.48), (-0.42, 0.68, 0.62), 1.15, 0.15, (-0.15, 0.22, 0.20), 14),
        (( 0.58,  0.84, 0.20), ( 0.65, 0.75, 0.12), 0.96, 0.135,( 0.10, 0.25,-0.15), 16),
        ((-0.15,  0.25, 0.54), (-0.18, 0.22, 0.92), 1.05, 0.14, ( 0.00, 0.30, 0.10), 18),
        (( 0.28,  0.22, 0.52), ( 0.36, 0.25, 0.88), 0.92, 0.125,( 0.05, 0.25, 0.10), 20),
        (( 0.00, -0.15, 0.52), ( 0.04,-0.08, 0.96), 0.85, 0.115,( 0.00, 0.28, 0.05), 22),
        ((-0.44,  0.15, 0.48), (-0.58, 0.18, 0.78), 0.76, 0.105,(-0.08, 0.20, 0.08), 24),
        (( 0.02, -0.52, 0.50), (-0.05,-0.25, 0.95), 0.62, 0.09, ( 0.00, 0.25, 0.05), 26),
    ]
    for b, d, l, r, bend, sd in spines:
        add_crystal_spire(bm_body, b, d, l, r, sides=6, bend_rbx=bend, seed=sd)

    # Curling ichor vines gripping over collarbone & ribcage
    add_curved_tube(bm_body, [
        (0.42, 0.80, 0.38), (0.64, 0.98, 0.02), (0.58, 0.82, -0.44), (0.36, 0.56, -0.54)
    ], [0.09, 0.075, 0.058, 0.022], segs=10, noise_amp=0.018, seed=31)
    add_curved_tube(bm_body, [
        (-0.32, 0.68, 0.46), (-0.68, 0.88, 0.12), (-0.72, 0.68, -0.36), (-0.50, 0.42, -0.52)
    ], [0.08, 0.065, 0.050, 0.018], segs=10, noise_amp=0.016, seed=35)

    # Curled, scorched half-torn sacred Ofuda talisman fluttering off the main right dorsal spine!
    rows, cols = 10, 4
    o_verts = []
    for r in range(rows):
        u = r / (rows - 1)
        row = []
        for c in range(cols):
            v = (c / (cols - 1)) - 0.5
            # Anchor at (0.52, 1.15, 0.78) and curl downward & outward
            px = 0.54 + v * 0.30 + math.sin(u * 3.2) * 0.07
            py = 1.16 - u * 0.92
            pz = 0.82 + math.sin(u * 2.6) * 0.14 + (u * u) * 0.22 + abs(v) * 0.04
            row.append(bm_ofuda.verts.new(r2b(px, py, pz)))
        o_verts.append(row)
    for r in range(rows - 1):
        for c in range(cols - 1):
            bm_ofuda.faces.new((o_verts[r][c], o_verts[r][c+1], o_verts[r+1][c+1], o_verts[r+1][c]))
    # Give paper slight real thickness so both sides render cleanly in Roblox!
    bmesh.ops.solidify(bm_ofuda, geom=list(bm_ofuda.faces), thickness=0.022)

    # Emissive fissure ridges inside core dorsal spines
    add_crystal_spire(bm_glow, ( 0.36, 0.72, 0.46), ( 0.48, 0.72, 0.60), 0.82, 0.085, sides=5, bend_rbx=(0.15, 0.25, 0.25), seed=10)
    add_crystal_spire(bm_glow, ( 0.05, 0.62, 0.52), ( 0.08, 0.65, 0.75), 0.74, 0.078, sides=5, bend_rbx=(-0.10, 0.20, 0.20), seed=12)
    add_crystal_spire(bm_glow, (-0.15, 0.25, 0.54), (-0.18, 0.22, 0.92), 0.62, 0.068, sides=5, bend_rbx=(0.00, 0.30, 0.10), seed=18)

    o_body = make_obj(f"{aid}_Obs", bm_body, mat_obs, smooth=True)
    o_ofuda = make_obj(f"{aid}_Ofuda", bm_ofuda, mat_ofuda, smooth=True)
    body = join_objs([o_body, o_ofuda], f"{aid}_Body")
    glow = make_obj(f"{aid}_Glow", bm_glow, mat_glow, smooth=True)

    decimate_if_needed(body, 13500)
    smart_unwrap([body])
    bake_pbr(aid, [body], 1024)
    fbx = export_fbx(aid, [handle, body, glow], handle)
    prev = render_preview(aid, [body, glow])
    return {"id": aid, "fbx": fbx, "preview": prev, "parts": [o.name for o in (handle, body, glow)]}


# =========================================================================
# MODEL 4: KH_ClawArm (Forearm ichor tendrils + 5 curved bone/obsidian claws)
# =========================================================================
def build_claw_arm():
    clear_scene()
    aid = "KH_ClawArm"
    mat_obs = make_kegare_obsidian_mat(f"{aid}_Obs")
    mat_bone = make_bone_claw_mat(f"{aid}_Bone")
    mat_glow = make_emissive_mat(f"{aid}_Glow", (0.95, 0.20, 0.28), strength=7.5)

    handle = add_handle_cube("Handle")
    bm_obs = bmesh.new()
    bm_bone = bmesh.new()
    bm_glow = bmesh.new()

    # R6 Right Arm is 1.0(X) x 2.0(Y) x 1.0(Z), wrist/hand is at bottom Y = -1.0, outer side is +X = +0.5
    # 3 thick spiraling Kegare ichor vines gripping down the forearm into a gnarled gauntlet
    for k in range(3):
        pts = []
        rads = []
        base_ang = k * (math.tau / 3.0)
        for i in range(10):
            u = i / 9.0
            ang = base_ang + u * 2.6
            rad_wrap = 0.54 + 0.05 * math.sin(u * math.pi)
            px = math.cos(ang) * rad_wrap
            pz = math.sin(ang) * rad_wrap
            py = 0.22 - u * 1.24
            pts.append((px, py, pz))
            rads.append(0.085 * (1.0 - 0.35 * u) + 0.03)
        add_curved_tube(bm_obs, pts, rads, segs=9, taper_tip=False, noise_amp=0.015, seed=k * 13)

    # Swollen blackened corruption mass around knuckles & outer elbow
    add_organic_blister(bm_obs, (0.36, -0.58, 0.14), (0.34, 0.42, 0.36), subdiv=3, noise_amp=0.22, seed=5)
    add_organic_blister(bm_obs, (0.04, -0.96, -0.06), (0.56, 0.26, 0.54), subdiv=3, noise_amp=0.20, seed=7)

    # Outer forearm jagged bone/obsidian spurs erupting backwards from elbow
    add_crystal_spire(bm_obs, (0.48, -0.18, 0.26), (0.72, 0.38, 0.55), 0.72, 0.11, sides=6, bend_rbx=(0.15, 0.25, 0.15), seed=19)
    add_crystal_spire(bm_obs, (0.48, -0.48, 0.22), (0.82, 0.12, 0.48), 0.58, 0.095, sides=6, bend_rbx=(0.12, 0.18, 0.10), seed=23)

    # 5 fierce curved razor-sharp horror claws extending beneath the hand!
    claw_specs = [
        # 4 main fingers curving forward (-Z) & inward (-X)
        ( 0.34, -1.02, -0.34, 0.62, 0.072, -0.18, -0.32),
        ( 0.12, -1.04, -0.38, 0.72, 0.078, -0.14, -0.36),
        (-0.12, -1.04, -0.36, 0.68, 0.075, -0.10, -0.34),
        (-0.34, -1.01, -0.28, 0.56, 0.066, -0.05, -0.28),
        # Opposing sickle thumb claw on inner side
        (-0.42, -0.96,  0.14, 0.52, 0.074,  0.22, -0.22),
    ]
    for idx, (x0, y0, z0, ln, r0, bx, bz) in enumerate(claw_specs):
        pts = [
            (x0, y0, z0),
            (x0 + bx * 0.25, y0 - ln * 0.38, z0 + bz * 0.20),
            (x0 + bx * 0.65, y0 - ln * 0.74, z0 + bz * 0.65),
            (x0 + bx * 1.15, y0 - ln * 1.00, z0 + bz * 1.15),
        ]
        add_curved_tube(bm_bone, pts, [r0, r0 * 0.72, r0 * 0.40, 0.012], segs=8, taper_tip=True, noise_amp=0.008, seed=idx * 7)

    # Glowing cursed fissure cracks pulsing at wrist & outer spur root
    add_organic_blister(bm_glow, (0.38, -0.58, 0.16), (0.20, 0.24, 0.20), subdiv=2, noise_amp=0.14, seed=41)
    add_curved_tube(bm_glow, [
        (0.44, -0.35, 0.18), (0.48, -0.68, 0.04), (0.36, -0.96, -0.16)
    ], [0.036, 0.042, 0.032], segs=7, taper_tip=True, seed=43)

    o_obs = make_obj(f"{aid}_Obs", bm_obs, mat_obs, smooth=True)
    o_bone = make_obj(f"{aid}_Bone", bm_bone, mat_bone, smooth=True)
    body = join_objs([o_obs, o_bone], f"{aid}_Body")
    glow = make_obj(f"{aid}_Glow", bm_glow, mat_glow, smooth=True)

    decimate_if_needed(body, 13000)
    smart_unwrap([body])
    bake_pbr(aid, [body], 1024)
    fbx = export_fbx(aid, [handle, body, glow], handle)
    prev = render_preview(aid, [body, glow])
    return {"id": aid, "fbx": fbx, "preview": prev, "parts": [o.name for o in (handle, body, glow)]}


if __name__ == "__main__":
    results = [
        build_head_ichor(),
        build_crown_growth(),
        build_back_spines(),
        build_claw_arm(),
    ]
    man_path = os.path.join(OUT_ROOT, "kegare_manifest.json")
    with open(man_path, "w", encoding="utf-8") as f:
        json.dump(results, f, indent=2)
    print("KEGARE_KIT_DONE:", len(results), man_path)
