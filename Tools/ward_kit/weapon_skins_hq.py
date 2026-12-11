# weapon_skins_hq.py — High-Poly 3D Custom Weapon Skin Pipeline (14 CS2/Valorant-tier Skins across all 8 firearms)
# Imports exact base firearm FBX geometry (preserving Handle=(0,0,0) & End muzzle alignment),
# adds sculpted 3D skin attachments (Oni shrouds, shimenawa wraps, curled ofuda, dragon heatshields,
# Tesla coils, ice shards, golden halos, astral bayonets), bakes crisp 1024x1024 Cycles OPTIX PBR maps,
# exports exact Studio-scale FBX with embedded textures, and renders 512x320 transparent PNG thumbnails
# for the CS2 Case Roulette & Armory UI.
import bpy
import bmesh
import math
import os
import sys
import json
import random
from mathutils import Vector, Matrix, Euler, noise

ROOT = r"C:\Users\ACER\Documents\TheLastNoobian"
WEAP_DIR = os.path.join(ROOT, "Assets", "Weapons")
SPELL_ART = os.path.join(ROOT, "Assets", "Spells_HQ", "art")
OUT_ROOT = os.path.join(ROOT, "Assets", "WeaponSkins_HQ")
FBX_DIR = os.path.join(OUT_ROOT, "fbx")
TEX_DIR = os.path.join(OUT_ROOT, "tex")
PREV_DIR = os.path.join(OUT_ROOT, "preview")
MAN_DIR = os.path.join(OUT_ROOT, "manifest")

for _d in (FBX_DIR, TEX_DIR, PREV_DIR, MAN_DIR):
    os.makedirs(_d, exist_ok=True)

R = math.radians

# Exact Studio stud-scale factors measured directly from ReplicatedStorage.HorrorGame.WeaponModel.TLN_*
BASE_GUNS = {
    "M4":           {"fbx": "M4.fbx",           "scale": 0.5594548},
    "Shotgun":      {"fbx": "Shotgun.fbx",      "scale": 0.5519929},
    "HuntingRifle": {"fbx": "HuntingRifle.fbx", "scale": 0.4952187},
    "SMG":          {"fbx": "SMG.fbx",          "scale": 0.4427678},
    "Magnum44":     {"fbx": "Magnum.fbx",       "scale": 0.8387963},
    "USP":          {"fbx": "USP.fbx",          "scale": 0.7383068},
    "Handgun":      {"fbx": "Marakov.fbx",      "scale": 0.9414961},
    "Judge":        {"fbx": "Judge.fbx",        "scale": 0.8317009},
}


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


def mat4(loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    T = Matrix.Translation(Vector(loc))
    Rm = Euler((R(rot[0]), R(rot[1]), R(rot[2])), 'XYZ').to_matrix().to_4x4()
    S = Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0))
    return T @ Rm @ S


def create_obj_from_bm(name, bm, mat=None, smooth=True):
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


# =====================================================================
# PROCEDURAL HIGH-DETAIL WEAPON SKIN SHADERS
# =====================================================================
def make_skin_mat(name, base_col, sec_col=None, pattern="solid", metal=0.85, rough=0.30,
                  scale=8.0, bump=0.14, wear_col=None, angle=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Rotation"].default_value = (0.0, R(angle), R(angle * 0.5))
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])

    # AO + Geometry Pointiness for crisp panel crevices & edge highlights
    ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
    ao.samples = 8
    ao.inputs["Distance"].default_value = 0.22
    geom = nt.nodes.new("ShaderNodeNewGeometry")

    # Fine grain noise for micro-wear & surface texture
    n_fine = nt.nodes.new("ShaderNodeTexNoise")
    n_fine.inputs["Scale"].default_value = scale * 3.5
    n_fine.inputs["Detail"].default_value = 8.0
    n_fine.inputs["Roughness"].default_value = 0.6
    nt.links.new(mp.outputs["Vector"], n_fine.inputs["Vector"])

    sec = sec_col if sec_col is not None else tuple(min(1.0, c * 1.4 + 0.04) for c in base_col)
    pat_col_sock = None
    bump_sock = n_fine.outputs["Fac"]

    if pattern == "damascus":
        wv = nt.nodes.new("ShaderNodeTexWave")
        wv.wave_type = 'BANDS'
        wv.bands_direction = 'DIAGONAL'
        wv.inputs["Scale"].default_value = scale * 1.4
        wv.inputs["Distortion"].default_value = 9.5
        wv.inputs["Detail"].default_value = 6.0
        wv.inputs["Detail Scale"].default_value = 2.0
        nt.links.new(mp.outputs["Vector"], wv.inputs["Vector"])
        cr = nt.nodes.new("ShaderNodeValToRGB")
        cr.color_ramp.elements[0].position = 0.28
        cr.color_ramp.elements[0].color = (*base_col, 1.0)
        cr.color_ramp.elements[1].position = 0.72
        cr.color_ramp.elements[1].color = (*sec, 1.0)
        nt.links.new(wv.outputs["Fac"], cr.inputs["Fac"])
        pat_col_sock = cr.outputs["Color"]
        bump_sock = wv.outputs["Fac"]

    elif pattern == "hazard":
        wv = nt.nodes.new("ShaderNodeTexWave")
        wv.wave_type = 'BANDS'
        wv.bands_direction = 'DIAGONAL'
        wv.wave_profile = 'SAW'
        wv.inputs["Scale"].default_value = scale * 0.65
        wv.inputs["Distortion"].default_value = 0.0
        nt.links.new(mp.outputs["Vector"], wv.inputs["Vector"])
        cr = nt.nodes.new("ShaderNodeValToRGB")
        cr.color_ramp.interpolation = 'CONSTANT'
        cr.color_ramp.elements[0].position = 0.0
        cr.color_ramp.elements[0].color = (*base_col, 1.0)
        cr.color_ramp.elements[1].position = 0.52
        cr.color_ramp.elements[1].color = (*sec, 1.0)
        nt.links.new(wv.outputs["Fac"], cr.inputs["Fac"])
        pat_col_sock = cr.outputs["Color"]

    elif pattern == "camo":
        vor = nt.nodes.new("ShaderNodeTexVoronoi")
        vor.feature = 'F1'
        vor.inputs["Scale"].default_value = scale * 0.9
        vor.inputs["Randomness"].default_value = 0.65
        nt.links.new(mp.outputs["Vector"], vor.inputs["Vector"])
        cr = nt.nodes.new("ShaderNodeValToRGB")
        cr.color_ramp.interpolation = 'CONSTANT'
        cr.color_ramp.elements[0].position = 0.0
        cr.color_ramp.elements[0].color = (*base_col, 1.0)
        e1 = cr.color_ramp.elements.new(0.38)
        e1.color = (*sec, 1.0)
        cr.color_ramp.elements[2].position = 0.74
        cr.color_ramp.elements[2].color = (base_col[0] * 0.65, base_col[1] * 0.70, base_col[2] * 0.65, 1.0)
        nt.links.new(vor.outputs["Color"], cr.inputs["Fac"])
        pat_col_sock = cr.outputs["Color"]

    elif pattern == "scales":
        vor = nt.nodes.new("ShaderNodeTexVoronoi")
        vor.feature = 'DISTANCE_TO_EDGE'
        vor.inputs["Scale"].default_value = scale * 2.2
        vor.inputs["Randomness"].default_value = 0.45
        nt.links.new(mp.outputs["Vector"], vor.inputs["Vector"])
        cr = nt.nodes.new("ShaderNodeValToRGB")
        cr.color_ramp.elements[0].position = 0.04
        cr.color_ramp.elements[0].color = (*sec, 1.0)
        cr.color_ramp.elements[1].position = 0.22
        cr.color_ramp.elements[1].color = (*base_col, 1.0)
        nt.links.new(vor.outputs["Distance"], cr.inputs["Fac"])
        pat_col_sock = cr.outputs["Color"]
        bump_sock = vor.outputs["Distance"]

    elif pattern == "cracks":
        vor = nt.nodes.new("ShaderNodeTexVoronoi")
        vor.feature = 'DISTANCE_TO_EDGE'
        vor.inputs["Scale"].default_value = scale * 1.15
        vor.inputs["Randomness"].default_value = 0.85
        nt.links.new(mp.outputs["Vector"], vor.inputs["Vector"])
        cr = nt.nodes.new("ShaderNodeValToRGB")
        cr.color_ramp.elements[0].position = 0.02
        cr.color_ramp.elements[0].color = (*sec, 1.0)
        cr.color_ramp.elements[1].position = 0.14
        cr.color_ramp.elements[1].color = (*base_col, 1.0)
        nt.links.new(vor.outputs["Distance"], cr.inputs["Fac"])
        pat_col_sock = cr.outputs["Color"]
        bump_sock = vor.outputs["Distance"]

    elif pattern == "swirl":
        n2 = nt.nodes.new("ShaderNodeTexNoise")
        n2.inputs["Scale"].default_value = scale * 0.55
        n2.inputs["Detail"].default_value = 6.0
        n2.inputs["Distortion"].default_value = 2.6
        nt.links.new(mp.outputs["Vector"], n2.inputs["Vector"])
        cr = nt.nodes.new("ShaderNodeValToRGB")
        cr.color_ramp.elements[0].position = 0.36
        cr.color_ramp.elements[0].color = (*base_col, 1.0)
        cr.color_ramp.elements[1].position = 0.62
        cr.color_ramp.elements[1].color = (*sec, 1.0)
        nt.links.new(n2.outputs["Fac"], cr.inputs["Fac"])
        pat_col_sock = cr.outputs["Color"]

    elif pattern == "wood":
        wv = nt.nodes.new("ShaderNodeTexWave")
        wv.wave_type = 'RINGS'
        wv.rings_direction = 'Y'
        wv.inputs["Scale"].default_value = scale * 1.1
        wv.inputs["Distortion"].default_value = 6.5
        wv.inputs["Detail"].default_value = 5.0
        nt.links.new(mp.outputs["Vector"], wv.inputs["Vector"])
        cr = nt.nodes.new("ShaderNodeValToRGB")
        cr.color_ramp.elements[0].position = 0.15
        cr.color_ramp.elements[0].color = (*base_col, 1.0)
        cr.color_ramp.elements[1].position = 0.85
        cr.color_ramp.elements[1].color = (*sec, 1.0)
        nt.links.new(wv.outputs["Fac"], cr.inputs["Fac"])
        pat_col_sock = cr.outputs["Color"]
        bump_sock = wv.outputs["Fac"]

    elif pattern == "printstream":
        # Clean pearlescent ivory with razor-sharp thin vermilion stripes
        wv = nt.nodes.new("ShaderNodeTexWave")
        wv.wave_type = 'BANDS'
        wv.bands_direction = 'DIAGONAL'
        wv.inputs["Scale"].default_value = scale * 0.5
        wv.inputs["Distortion"].default_value = 0.0
        nt.links.new(mp.outputs["Vector"], wv.inputs["Vector"])
        cr = nt.nodes.new("ShaderNodeValToRGB")
        cr.color_ramp.interpolation = 'CONSTANT'
        cr.color_ramp.elements[0].position = 0.0
        cr.color_ramp.elements[0].color = (*base_col, 1.0)
        e1 = cr.color_ramp.elements.new(0.86)
        e1.color = (*sec, 1.0)
        e2 = cr.color_ramp.elements.new(0.93)
        e2.color = (*base_col, 1.0)
        nt.links.new(wv.outputs["Fac"], cr.inputs["Fac"])
        pat_col_sock = cr.outputs["Color"]

    else:
        mix0 = nt.nodes.new("ShaderNodeMix")
        mix0.data_type = 'RGBA'
        mix0.inputs["A"].default_value = (*base_col, 1.0)
        mix0.inputs["B"].default_value = (*sec, 1.0)
        cr = nt.nodes.new("ShaderNodeValToRGB")
        cr.color_ramp.elements[0].position = 0.30
        cr.color_ramp.elements[1].position = 0.72
        nt.links.new(n_fine.outputs["Fac"], cr.inputs["Fac"])
        nt.links.new(cr.outputs["Color"], mix0.inputs["Factor"])
        pat_col_sock = mix0.outputs["Result"]

    # Multiply subtle AO into crevices
    ao_cr = nt.nodes.new("ShaderNodeValToRGB")
    ao_cr.color_ramp.elements[0].position = 0.15
    ao_cr.color_ramp.elements[0].color = (0.38, 0.38, 0.38, 1.0)
    ao_cr.color_ramp.elements[1].position = 0.85
    ao_cr.color_ramp.elements[1].color = (1.0, 1.0, 1.0, 1.0)
    nt.links.new(ao.outputs["AO"], ao_cr.inputs["Fac"])

    mix_ao = nt.nodes.new("ShaderNodeMix")
    mix_ao.data_type = 'RGBA'
    mix_ao.blend_type = 'MULTIPLY'
    mix_ao.inputs["Factor"].default_value = 0.65
    nt.links.new(pat_col_sock, mix_ao.inputs["A"])
    nt.links.new(ao_cr.outputs["Color"], mix_ao.inputs["B"])

    # Edge wear via Geometry Pointiness
    final_col = mix_ao.outputs["Result"]
    if wear_col is not None:
        pt_cr = nt.nodes.new("ShaderNodeValToRGB")
        pt_cr.color_ramp.elements[0].position = 0.515
        pt_cr.color_ramp.elements[1].position = 0.585
        nt.links.new(geom.outputs["Pointiness"], pt_cr.inputs["Fac"])
        mix_w = nt.nodes.new("ShaderNodeMix")
        mix_w.data_type = 'RGBA'
        mix_w.inputs["B"].default_value = (*wear_col, 1.0)
        nt.links.new(pt_cr.outputs["Color"], mix_w.inputs["Factor"])
        nt.links.new(final_col, mix_w.inputs["A"])
        final_col = mix_w.outputs["Result"]

    nt.links.new(final_col, bsdf.inputs["Base Color"])
    bsdf.inputs["Metallic"].default_value = metal

    # Roughness variation
    mr = nt.nodes.new("ShaderNodeMapRange")
    mr.inputs["From Min"].default_value = 0.25
    mr.inputs["From Max"].default_value = 0.78
    mr.inputs["To Min"].default_value = max(0.05, rough - 0.10)
    mr.inputs["To Max"].default_value = min(0.95, rough + 0.14)
    nt.links.new(n_fine.outputs["Fac"], mr.inputs["Value"])
    nt.links.new(mr.outputs["Result"], bsdf.inputs["Roughness"])

    # Micro-normal bump
    if bump > 0.001:
        bm_nd = nt.nodes.new("ShaderNodeBump")
        bm_nd.inputs["Strength"].default_value = bump
        bm_nd.inputs["Distance"].default_value = 0.015
        nt.links.new(bump_sock, bm_nd.inputs["Height"])
        nt.links.new(bm_nd.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def make_emissive_mat(name, col, strength=5.0):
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


def make_ofuda_mat(name, kind="sacred"):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    tc = nt.nodes.new("ShaderNodeTexCoord")
    for suf, slot, cs in (("color", "Base Color", "sRGB"), ("rough", "Roughness", "Non-Color")):
        p = os.path.join(SPELL_ART, f"ofuda_{kind}_{suf}.png")
        if os.path.exists(p):
            ti = nt.nodes.new("ShaderNodeTexImage")
            ti.image = bpy.data.images.load(p, check_existing=False)
            ti.image.colorspace_settings.name = cs
            nt.links.new(tc.outputs["UV"], ti.inputs["Vector"])
            nt.links.new(ti.outputs["Color"], bsdf.inputs[slot])
    pn = os.path.join(SPELL_ART, f"ofuda_{kind}_normal.png")
    if os.path.exists(pn):
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = bpy.data.images.load(pn, check_existing=False)
        tn.image.colorspace_settings.name = "Non-Color"
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(tc.outputs["UV"], tn.inputs["Vector"])
        nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


# =====================================================================
# SCULPTED 3D HERO ATTACHMENT BUILDERS (in base gun coordinate space)
# =====================================================================
def add_dangling_ofuda(skin_name, loc, rot=(0, 0, 0), scale=1.0, kind="sacred"):
    """Curled high-poly sacred/cursed washi ofuda charm hanging from a weapon rail."""
    bm = bmesh.new()
    W, H, T = 0.24 * scale, 0.72 * scale, 0.014 * scale
    nx, nz = 6, 16
    uv_layer = bm.loops.layers.uv.new("UVMap")

    def pt(u, v, side):
        x = (u - 0.5) * W
        z = -v * H  # hangs downward from loc
        y = side * T * 0.5 + 0.06 * scale * math.sin(v * 3.8) + 0.03 * scale * ((u - 0.5) ** 2)
        return Vector((x, y, z))

    grid_f = [[bm.verts.new(pt(ix / nx, iz / nz, 1.0)) for ix in range(nx + 1)] for iz in range(nz + 1)]
    grid_b = [[bm.verts.new(pt(ix / nx, iz / nz, -1.0)) for ix in range(nx + 1)] for iz in range(nz + 1)]

    def add_quad(v0, v1, v2, v3, u0, u1, v_0, v_1):
        f = bm.faces.new((v0, v1, v2, v3))
        uvs = [(u0, 1.0 - v_0), (u1, 1.0 - v_0), (u1, 1.0 - v_1), (u0, 1.0 - v_1)]
        for lp, uv in zip(f.loops, uvs):
            lp[uv_layer].uv = uv

    for iz in range(nz):
        for ix in range(nx):
            u0, u1 = ix / nx, (ix + 1) / nx
            v0, v1 = iz / nz, (iz + 1) / nz
            add_quad(grid_f[iz][ix], grid_f[iz][ix + 1], grid_f[iz + 1][ix + 1], grid_f[iz + 1][ix], u0, u1, v0, v1)
            add_quad(grid_b[iz][ix + 1], grid_b[iz][ix], grid_b[iz + 1][ix], grid_b[iz + 1][ix + 1], u0, u1, v0, v1)

    bmesh.ops.transform(bm, matrix=mat4(loc, rot), verts=bm.verts)
    return create_obj_from_bm(f"{skin_name}_Ofuda", bm, mat=make_ofuda_mat(f"{skin_name}_OfudaMat", kind), smooth=True)


def add_tube(bm, pts, radii, segs=10, closed_loop=False):
    n = len(pts)
    rings = []
    for i in range(n):
        p = Vector(pts[i])
        if closed_loop:
            tang = (Vector(pts[(i + 1) % n]) - Vector(pts[(i - 1) % n])).normalized()
        else:
            p0 = Vector(pts[max(0, i - 1)])
            p1 = Vector(pts[min(n - 1, i + 1)])
            tang = (p1 - p0).normalized()
        ref = Vector((0, 0, 1)) if abs(tang.z) < 0.85 else Vector((1, 0, 0))
        nr = tang.cross(ref).normalized()
        bn = tang.cross(nr).normalized()
        r = radii[i] if isinstance(radii, (list, tuple)) else radii
        ring = []
        for s in range(segs):
            a = 2.0 * math.pi * s / segs
            ring.append(bm.verts.new(p + (nr * math.cos(a) + bn * math.sin(a)) * r))
        rings.append(ring)
    limit = n if closed_loop else n - 1
    for i in range(limit):
        r0, r1 = rings[i], rings[(i + 1) % n]
        for s in range(segs):
            s2 = (s + 1) % segs
            bm.faces.new((r0[s], r0[s2], r1[s2], r1[s]))
    if not closed_loop:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])


def add_shimenawa_wrap(bm, center_y, center_z, rx, rz, turns=3, y_span=0.55, strand_r=0.042):
    """Twisted braided sacred rope wrapped tightly around a barrel or stock."""
    steps = turns * 22
    for strand in range(2):
        pts = []
        for i in range(steps + 1):
            t = i / float(steps)
            ang = t * turns * 2.0 * math.pi
            y = center_y - y_span * 0.5 + t * y_span
            twist = ang * 4.5 + strand * math.pi
            off = strand_r * 0.72
            x = math.cos(ang) * (rx + off * math.cos(twist))
            z = center_z + math.sin(ang) * (rz + off * math.sin(twist))
            pts.append(Vector((x, y, z)))
        add_tube(bm, pts, strand_r, segs=7, closed_loop=False)


def add_oni_horns(bm, y_base, z_base, spread_x=0.22, length=1.15, height=0.52, r0=0.075):
    """Twin swept sculpted Oni horns flanking the upper handguard / receiver."""
    for sx in (-1, 1):
        pts, rads = [], []
        for i in range(11):
            t = i / 10.0
            x = sx * (spread_x + t * 0.14 + math.sin(t * math.pi) * 0.08)
            y = y_base - t * length
            z = z_base + (t ** 1.45) * height + math.sin(t * math.pi) * 0.06
            pts.append(Vector((x, y, z)))
            rads.append(max(0.008, r0 * ((1.0 - t) ** 0.78)))
        add_tube(bm, pts, rads, segs=8, closed_loop=False)
        # Sculpted fang jaw plates below horns
        f_pts, f_rads = [], []
        for i in range(7):
            t = i / 6.0
            x = sx * (spread_x * 0.96 + 0.03 * (1 - t))
            y = y_base - 0.18 - t * (length * 0.65)
            z = z_base - 0.24 - math.sin(t * math.pi) * 0.12
            f_pts.append(Vector((x, y, z)))
            f_rads.append(max(0.010, r0 * 0.58 * (1.0 - t * 0.75)))
        add_tube(bm, f_pts, f_rads, segs=6, closed_loop=False)


def add_ice_shard(bm, base, direction, length, radius, sides=5):
    d = Vector(direction).normalized()
    ref = Vector((0, 0, 1)) if abs(d.z) < 0.85 else Vector((1, 0, 0))
    u = d.cross(ref).normalized()
    v = d.cross(u).normalized()
    b0 = [bm.verts.new(Vector(base) + (u * math.cos(2 * math.pi * i / sides) + v * math.sin(2 * math.pi * i / sides)) * radius) for i in range(sides)]
    mid = [bm.verts.new(Vector(base) + d * (length * 0.55) + (u * math.cos(2 * math.pi * i / sides + 0.15) + v * math.sin(2 * math.pi * i / sides + 0.15)) * (radius * 0.72)) for i in range(sides)]
    tip = bm.verts.new(Vector(base) + d * length)
    for i in range(sides):
        j = (i + 1) % sides
        bm.faces.new((b0[i], b0[j], mid[j], mid[i]))
        bm.faces.new((mid[i], mid[j], tip))
    bm.faces.new(list(reversed(b0)))


def add_box(bm, size, loc=(0, 0, 0), rot=(0, 0, 0), bevel=0.0):
    t = bmesh.new()
    bmesh.ops.create_cube(t, size=1.0)
    bmesh.ops.scale(t, vec=Vector(size), verts=t.verts)
    if bevel > 0.0:
        bmesh.ops.bevel(t, geom=list(t.edges), offset=bevel, offset_type='OFFSET', segments=2, affect='EDGES', clamp_overlap=True)
    bmesh.ops.transform(t, matrix=mat4(loc, rot), verts=t.verts)
    tmp = bpy.data.meshes.new("_bx")
    t.to_mesh(tmp)
    t.free()
    bm.from_mesh(tmp)
    bpy.data.meshes.remove(tmp)


def add_cylinder(bm, r, depth, loc=(0, 0, 0), rot=(0, 0, 0), segs=20):
    t = bmesh.new()
    bmesh.ops.create_cone(t, cap_ends=True, cap_tris=False, segments=segs, radius1=r, radius2=r, depth=depth)
    bmesh.ops.transform(t, matrix=mat4(loc, rot), verts=t.verts)
    tmp = bpy.data.meshes.new("_cy")
    t.to_mesh(tmp)
    t.free()
    bm.from_mesh(tmp)
    bpy.data.meshes.remove(tmp)


def add_solar_halo(bm, cy, cz, radius=0.46, tube_r=0.032, spikes=8):
    """Floating golden solar halo ring encircling the barrel axis (Y)."""
    segs = 32
    pts = [Vector((math.cos(2 * math.pi * i / segs) * radius, cy, cz + math.sin(2 * math.pi * i / segs) * radius)) for i in range(segs)]
    add_tube(bm, pts, tube_r, segs=8, closed_loop=True)
    for k in range(spikes):
        a = 2 * math.pi * k / spikes
        nx, nz = math.cos(a), math.sin(a)
        base = Vector((nx * radius, cy, cz + nz * radius))
        add_ice_shard(bm, base, (nx, -0.25, nz), length=0.22 if k % 2 == 0 else 0.14, radius=0.032, sides=4)


def add_heatshield(bm, y0, y1, cz, rx=0.175, rz=0.21, ribs=9, spike_spine=False):
    """Curved sculpted vented barrel heatshield (Damascus / Kagutsuchi Dragon)."""
    # Arch shell over top 210 deg of barrel
    ny = ribs * 2
    na = 10
    thick = 0.025
    outer = []
    inner = []
    for iy in range(ny + 1):
        y = y0 + (y1 - y0) * (iy / float(ny))
        ro, ri = [], []
        for ia in range(na + 1):
            a = R(-20 + 220 * (ia / float(na)))
            x_o, z_o = math.cos(a) * rx, cz + math.sin(a) * rz
            x_i, z_i = math.cos(a) * (rx - thick), cz + math.sin(a) * (rz - thick)
            ro.append(bm.verts.new(Vector((x_o, y, z_o))))
            ri.append(bm.verts.new(Vector((x_i, y, z_i))))
        outer.append(ro)
        inner.append(ri)
    for iy in range(ny):
        for ia in range(na):
            bm.faces.new((outer[iy][ia], outer[iy][ia + 1], outer[iy + 1][ia + 1], outer[iy + 1][ia]))
            bm.faces.new((inner[iy][ia + 1], inner[iy][ia], inner[iy + 1][ia], inner[iy + 1][ia + 1]))
    # Ribs & optional dorsal dragon spines
    for r in range(ribs):
        t = (r + 0.5) / float(ribs)
        yr = y0 + (y1 - y0) * t
        pts = [Vector((math.cos(R(-15 + 210 * k / 10.0)) * (rx + 0.015), yr, cz + math.sin(R(-15 + 210 * k / 10.0)) * (rz + 0.015))) for k in range(11)]
        add_tube(bm, pts, 0.022, segs=6, closed_loop=False)
        if spike_spine:
            add_ice_shard(bm, (0.0, yr, cz + rz + 0.01), (0.0, 0.35, 1.0), length=0.16, radius=0.042, sides=4)


def add_astral_bayonet(bm, glow_bm, y_front=-4.95, y_back=-2.90, cz=0.38):
    """Underbarrel forged shrine blade + glowing golden astral edge for Futsunushi M4."""
    # Gold collar mount
    add_box(bm, (0.14, 0.55, 0.16), loc=(0, y_back + 0.25, cz + 0.18), bevel=0.02)
    # Tapered diamond cross-section blade
    L = y_back - y_front
    blade_pts = [
        (y_back, 0.045, 0.16),
        (y_back - L * 0.35, 0.042, 0.14),
        (y_back - L * 0.78, 0.032, 0.10),
        (y_front, 0.004, 0.004),
    ]
    rings = []
    for yy, hw, hh in blade_pts:
        rings.append([
            bm.verts.new(Vector((0, yy, cz + hh * 0.45))),
            bm.verts.new(Vector((hw, yy, cz))),
            bm.verts.new(Vector((0, yy, cz - hh))),
            bm.verts.new(Vector((-hw, yy, cz))),
        ])
    for i in range(len(rings) - 1):
        for s in range(4):
            s2 = (s + 1) % 4
            bm.faces.new((rings[i][s], rings[i][s2], rings[i + 1][s2], rings[i + 1][s]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    # Glowing lower energy edge
    add_box(glow_bm, (0.018, L * 0.86, 0.04), loc=(0, (y_front + y_back) * 0.5 - 0.08, cz - 0.13), rot=(2.5, 0, 0))


# =====================================================================
# SKIN SPECIFICATIONS (14 HIGH-POLY SKINS ACROSS ALL 8 FIREARMS)
# =====================================================================
SKINS = [
    # ---- MIL-SPEC (BLUE) ----
    {
        "id": "WS_Marakov_NightOps", "weapon": "Handgun", "rarity": "MilSpec",
        "glow_col": (0.15, 1.0, 0.42),
        "mats": {
            "primary":   dict(base_col=(0.13, 0.15, 0.17), sec_col=(0.24, 0.27, 0.24), pattern="camo", metal=0.72, rough=0.42, scale=4.5, wear_col=(0.45, 0.48, 0.50)),
            "secondary": dict(base_col=(0.06, 0.065, 0.07), sec_col=(0.11, 0.12, 0.13), pattern="solid", metal=0.15, rough=0.68, scale=8.0),
            "accent":    dict(base_col=(0.20, 0.22, 0.24), sec_col=(0.35, 0.38, 0.40), pattern="solid", metal=0.92, rough=0.28, scale=6.0),
        },
        "extra": "marakov_nightops",
    },
    {
        "id": "WS_SMG_Hazard", "weapon": "SMG", "rarity": "MilSpec",
        "glow_col": (1.0, 0.72, 0.10),
        "mats": {
            "primary":   dict(base_col=(0.94, 0.68, 0.06), sec_col=(0.06, 0.06, 0.07), pattern="hazard", metal=0.35, rough=0.34, scale=3.2, angle=45, wear_col=(0.55, 0.56, 0.58)),
            "secondary": dict(base_col=(0.09, 0.095, 0.105), sec_col=(0.15, 0.16, 0.18), pattern="solid", metal=0.82, rough=0.38, scale=6.0),
            "accent":    dict(base_col=(0.88, 0.62, 0.05), sec_col=(0.10, 0.10, 0.10), pattern="hazard", metal=0.45, rough=0.36, scale=4.5, angle=45),
        },
        "extra": "smg_hazard",
    },
    {
        "id": "WS_Judge_SakuraBrass", "weapon": "Judge", "rarity": "MilSpec",
        "glow_col": (1.0, 0.42, 0.68),
        "mats": {
            "primary":   dict(base_col=(0.86, 0.66, 0.28), sec_col=(0.45, 0.30, 0.12), pattern="scales", metal=0.68, rough=0.28, scale=5.5, wear_col=(1.0, 0.88, 0.54)),
            "secondary": dict(base_col=(0.44, 0.12, 0.16), sec_col=(0.68, 0.24, 0.30), pattern="wood", metal=0.05, rough=0.40, scale=5.0),
            "accent":    dict(base_col=(0.94, 0.76, 0.34), sec_col=(0.64, 0.46, 0.18), pattern="solid", metal=0.72, rough=0.24, scale=6.0),
        },
        "extra": "judge_sakura",
    },
    {
        "id": "WS_Rifle_CedarStalker", "weapon": "HuntingRifle", "rarity": "MilSpec",
        "glow_col": (1.0, 0.68, 0.22),
        "mats": {
            "primary":   dict(base_col=(0.14, 0.16, 0.18), sec_col=(0.26, 0.28, 0.30), pattern="solid", metal=0.88, rough=0.36, scale=5.0, wear_col=(0.48, 0.50, 0.52)),
            "secondary": dict(base_col=(0.36, 0.17, 0.08), sec_col=(0.54, 0.28, 0.13), pattern="wood", metal=0.02, rough=0.52, scale=4.5),
            "accent":    dict(base_col=(0.72, 0.66, 0.54), sec_col=(0.52, 0.46, 0.36), pattern="solid", metal=0.0, rough=0.86, scale=9.0, bump=0.28),
        },
        "extra": "rifle_cedar",
    },
    # ---- RESTRICTED (PURPLE) ----
    {
        "id": "WS_USP_Printstream", "weapon": "USP", "rarity": "Restricted",
        "glow_col": (0.28, 0.92, 1.0),
        "mats": {
            "primary":   dict(base_col=(0.92, 0.90, 0.87), sec_col=(0.82, 0.12, 0.14), pattern="printstream", metal=0.18, rough=0.20, scale=2.6, angle=35),
            "secondary": dict(base_col=(0.055, 0.058, 0.068), sec_col=(0.11, 0.115, 0.13), pattern="solid", metal=0.12, rough=0.56, scale=10.0),
            "accent":    dict(base_col=(0.88, 0.90, 0.94), sec_col=(0.70, 0.74, 0.80), pattern="solid", metal=0.98, rough=0.12, scale=6.0),
        },
        "extra": "usp_printstream",
    },
    {
        "id": "WS_Shotgun_Damascus", "weapon": "Shotgun", "rarity": "Restricted",
        "glow_col": (0.45, 0.82, 1.0),
        "mats": {
            "primary":   dict(base_col=(0.24, 0.32, 0.42), sec_col=(0.78, 0.84, 0.92), pattern="damascus", metal=0.96, rough=0.22, scale=4.2, angle=25),
            "secondary": dict(base_col=(0.10, 0.095, 0.09), sec_col=(0.18, 0.16, 0.15), pattern="wood", metal=0.04, rough=0.58, scale=5.0),
            "accent":    dict(base_col=(0.88, 0.72, 0.28), sec_col=(0.65, 0.48, 0.16), pattern="solid", metal=0.95, rough=0.22, scale=6.0),
        },
        "extra": "shotgun_damascus",
    },
    {
        "id": "WS_M4_KitsuneAzure", "weapon": "M4", "rarity": "Restricted",
        "glow_col": (0.20, 0.86, 1.0),
        "mats": {
            "primary":   dict(base_col=(0.06, 0.10, 0.22), sec_col=(0.20, 0.72, 1.0), pattern="swirl", metal=0.65, rough=0.24, scale=2.2, wear_col=(0.75, 0.92, 1.0)),
            "secondary": dict(base_col=(0.90, 0.91, 0.94), sec_col=(0.16, 0.48, 0.88), pattern="swirl", metal=0.15, rough=0.26, scale=2.8),
            "accent":    dict(base_col=(0.76, 0.12, 0.16), sec_col=(0.92, 0.88, 0.82), pattern="solid", metal=0.35, rough=0.34, scale=6.0),
        },
        "extra": "m4_kitsune",
    },
    # ---- CLASSIFIED (PINK) ----
    {
        "id": "WS_Magnum_Raijin", "weapon": "Magnum44", "rarity": "Classified",
        "glow_col": (0.22, 0.94, 1.0),
        "mats": {
            "primary":   dict(base_col=(0.14, 0.26, 0.52), sec_col=(0.34, 0.62, 0.96), pattern="damascus", metal=0.66, rough=0.26, scale=4.0, wear_col=(0.68, 0.92, 1.0)),
            "secondary": dict(base_col=(0.10, 0.12, 0.18), sec_col=(0.20, 0.24, 0.34), pattern="solid", metal=0.14, rough=0.58, scale=8.0),
            "accent":    dict(base_col=(0.94, 0.58, 0.26), sec_col=(1.0, 0.80, 0.46), pattern="solid", metal=0.72, rough=0.22, scale=6.0),
        },
        "extra": "magnum_raijin",
    },
    {
        "id": "WS_SMG_YomiCrimson", "weapon": "SMG", "rarity": "Classified",
        "glow_col": (0.95, 0.18, 0.52),
        "mats": {
            "primary":   dict(base_col=(0.06, 0.045, 0.07), sec_col=(0.82, 0.10, 0.28), pattern="cracks", metal=0.68, rough=0.28, scale=3.8, wear_col=(0.55, 0.14, 0.35)),
            "secondary": dict(base_col=(0.10, 0.07, 0.12), sec_col=(0.24, 0.08, 0.26), pattern="solid", metal=0.25, rough=0.52, scale=7.0),
            "accent":    dict(base_col=(0.84, 0.78, 0.68), sec_col=(0.45, 0.38, 0.34), pattern="solid", metal=0.05, rough=0.45, scale=8.0, bump=0.25),
        },
        "extra": "smg_yomi",
    },
    {
        "id": "WS_Rifle_HisameFrost", "weapon": "HuntingRifle", "rarity": "Classified",
        "glow_col": (0.48, 0.96, 1.0),
        "mats": {
            "primary":   dict(base_col=(0.76, 0.88, 0.96), sec_col=(0.18, 0.52, 0.82), pattern="damascus", metal=0.90, rough=0.16, scale=3.0),
            "secondary": dict(base_col=(0.10, 0.26, 0.48), sec_col=(0.35, 0.76, 0.96), pattern="cracks", metal=0.42, rough=0.24, scale=2.8),
            "accent":    dict(base_col=(0.55, 0.90, 1.0), sec_col=(0.88, 0.97, 1.0), pattern="solid", metal=0.25, rough=0.08, scale=6.0),
        },
        "extra": "rifle_hisame",
    },
    # ---- COVERT (RED) ----
    {
        "id": "WS_Shotgun_Kagutsuchi", "weapon": "Shotgun", "rarity": "Covert",
        "glow_col": (1.0, 0.38, 0.06),
        "mats": {
            "primary":   dict(base_col=(0.10, 0.08, 0.08), sec_col=(0.95, 0.42, 0.08), pattern="scales", metal=0.84, rough=0.26, scale=4.2, wear_col=(0.96, 0.65, 0.20)),
            "secondary": dict(base_col=(0.46, 0.06, 0.06), sec_col=(0.14, 0.04, 0.04), pattern="swirl", metal=0.25, rough=0.34, scale=3.2),
            "accent":    dict(base_col=(0.88, 0.62, 0.18), sec_col=(0.45, 0.24, 0.06), pattern="solid", metal=0.96, rough=0.22, scale=6.0),
        },
        "extra": "shotgun_kagutsuchi",
    },
    {
        "id": "WS_M4_OniShogun", "weapon": "M4", "rarity": "Covert",
        "glow_col": (1.0, 0.16, 0.18),
        "mats": {
            "primary":   dict(base_col=(0.68, 0.07, 0.08), sec_col=(0.96, 0.74, 0.22), pattern="scales", metal=0.58, rough=0.24, scale=3.6, wear_col=(1.0, 0.82, 0.34)),
            "secondary": dict(base_col=(0.10, 0.09, 0.11), sec_col=(0.30, 0.06, 0.07), pattern="solid", metal=0.28, rough=0.44, scale=7.0),
            "accent":    dict(base_col=(0.98, 0.76, 0.24), sec_col=(0.72, 0.48, 0.12), pattern="solid", metal=0.72, rough=0.22, scale=6.0),
        },
        "extra": "m4_onishogun",
    },
    # ---- EXCEEDINGLY RARE SPECIAL ITEM (GOLD ★) ----
    {
        "id": "WS_Magnum_Amaterasu", "weapon": "Magnum44", "rarity": "Mythic",
        "glow_col": (1.0, 0.86, 0.28),
        "mats": {
            "primary":   dict(base_col=(1.0, 0.80, 0.26), sec_col=(0.82, 0.56, 0.14), pattern="damascus", metal=0.68, rough=0.22, scale=4.0, wear_col=(1.0, 0.96, 0.72)),
            "secondary": dict(base_col=(0.96, 0.93, 0.88), sec_col=(0.88, 0.76, 0.44), pattern="swirl", metal=0.14, rough=0.20, scale=4.0),
            "accent":    dict(base_col=(1.0, 0.86, 0.34), sec_col=(0.88, 0.62, 0.18), pattern="solid", metal=0.72, rough=0.20, scale=6.0),
        },
        "extra": "magnum_amaterasu",
    },
    {
        "id": "WS_M4_Futsunushi", "weapon": "M4", "rarity": "Mythic",
        "glow_col": (1.0, 0.84, 0.34),
        "mats": {
            "primary":   dict(base_col=(0.95, 0.94, 0.90), sec_col=(0.98, 0.78, 0.24), pattern="printstream", metal=0.38, rough=0.18, scale=2.4, angle=30),
            "secondary": dict(base_col=(0.08, 0.22, 0.20), sec_col=(0.18, 0.48, 0.40), pattern="damascus", metal=0.62, rough=0.24, scale=3.5),
            "accent":    dict(base_col=(1.0, 0.82, 0.28), sec_col=(0.82, 0.58, 0.16), pattern="solid", metal=0.72, rough=0.20, scale=6.0),
        },
        "extra": "m4_futsunushi",
    },
]


def classify_base_part(name):
    n = name.lower()
    if n.endswith("_handle") or n == "handle":
        return "handle"
    if n.endswith("_end") or n == "end":
        return "end"
    if "lens" in n:
        return "lens"
    if "reticle" in n or "fiber" in n or "dots" in n or "vents" in n:
        return "glow"
    if "grip" in n or "stock" in n or "rubber" in n or "wood" in n or "polymer" in n or "pump" in n or "foregrip" in n:
        return "secondary"
    if "brass" in n or "shell" in n or "hammer" in n or "bolt" in n or "charge" in n or "rail" in n or "saddle" in n or "logo" in n or "mag" in n:
        return "accent"
    return "primary"


def build_extra_attachments(spec, mats):
    """Builds sculpted 3D skin attachments for each skin, returning (ornament_objs, glow_obj, ofuda_obj)."""
    skin_id = spec["id"]
    kind = spec["extra"]
    orn_bm = bmesh.new()
    acc_bm = bmesh.new()
    glow_bm = bmesh.new()
    ofuda_obj = None

    if kind == "marakov_nightops":
        # Sculpted fluted tactical suppressor + tritium sights
        add_cylinder(orn_bm, 0.095, 0.72, loc=(0, -1.38, 0.475), rot=(90, 0, 0), segs=20)
        for i in range(4):
            add_cylinder(acc_bm, 0.104, 0.04, loc=(0, -1.12 - i * 0.16, 0.475), rot=(90, 0, 0), segs=18)
        add_box(glow_bm, (0.025, 0.025, 0.028), loc=(0, -0.96, 0.665))
        for sx in (-0.04, 0.04):
            add_box(glow_bm, (0.022, 0.022, 0.024), loc=(sx, 0.24, 0.662))

    elif kind == "smg_hazard":
        # Side picatinny rails + slotted muzzle brake + amber indicator
        for sx in (-0.21, 0.21):
            add_box(orn_bm, (0.05, 0.95, 0.12), loc=(sx, -0.82, 0.56), bevel=0.01)
        add_box(acc_bm, (0.17, 0.34, 0.18), loc=(0, -1.96, 0.72), bevel=0.02)
        add_box(glow_bm, (0.04, 0.72, 0.035), loc=(0.19, -0.62, 0.74))
        add_box(glow_bm, (0.04, 0.72, 0.035), loc=(-0.19, -0.62, 0.74))

    elif kind == "judge_sakura":
        # Carved brass grip collars + sculpted top rib + glowing rose front sight
        add_box(acc_bm, (0.28, 0.45, 0.08), loc=(0, 0.12, -0.38), rot=(15, 0, 0), bevel=0.015)
        add_box(acc_bm, (0.22, 1.38, 0.07), loc=(0, -0.94, 0.89), bevel=0.015)
        add_box(glow_bm, (0.036, 0.16, 0.048), loc=(0, -1.56, 0.93))

    elif kind == "rifle_cedar":
        # Sculpted shrine cloth wraps around forend & scope + glowing amber lens ring
        add_shimenawa_wrap(acc_bm, center_y=-3.65, center_z=0.36, rx=0.22, rz=0.30, turns=4, y_span=1.05, strand_r=0.042)
        add_shimenawa_wrap(acc_bm, center_y=-1.65, center_z=0.96, rx=0.24, rz=0.24, turns=3, y_span=0.68, strand_r=0.032)
        add_cylinder(glow_bm, 0.215, 0.05, loc=(0, -3.26, 0.96), rot=(90, 0, 0), segs=24)

    elif kind == "usp_printstream":
        # Sculpted match-grade angled muzzle compensator + glowing cyan dots
        add_box(orn_bm, (0.27, 0.54, 0.56), loc=(0, -1.66, 0.64), bevel=0.03)
        add_box(acc_bm, (0.30, 0.16, 0.16), loc=(0, -1.70, 0.86), bevel=0.015)
        add_box(glow_bm, (0.03, 0.03, 0.032), loc=(0, -1.36, 0.96))
        for sx in (-0.055, 0.055):
            add_box(glow_bm, (0.028, 0.028, 0.03), loc=(sx, 0.12, 0.96))

    elif kind == "shotgun_damascus":
        # Perforated curved barrel heatshield + glowing bead sight
        add_heatshield(orn_bm, -5.05, -2.35, cz=0.24, rx=0.17, rz=0.22, ribs=9, spike_spine=False)
        add_box(glow_bm, (0.045, 0.12, 0.055), loc=(0, -5.36, 0.45))

    elif kind == "m4_kitsune":
        # Twin fox-ear sight wings + glowing handguard foxfire bars + dangling sacred ofuda!
        for sx in (-1, 1):
            add_ice_shard(acc_bm, (sx * 0.14, -1.25, 1.12), (sx * 0.32, 0.35, 1.0), length=0.44, radius=0.065, sides=4)
            add_box(glow_bm, (0.025, 2.75, 0.045), loc=(sx * 0.195, -3.12, 0.80))
        add_box(glow_bm, (0.04, 0.04, 0.04), loc=(0, -0.42, 1.38))
        ofuda_obj = add_dangling_ofuda(skin_id, loc=(0.24, -2.35, 0.64), rot=(4, -12, 92), scale=1.18, kind="sacred")

    elif kind == "magnum_raijin":
        # Twin Tesla copper conductor rails & ceramic insulator rings flanking barrel + glowing cyan plasma rib!
        for sx in (-1, 1):
            add_cylinder(acc_bm, 0.036, 1.32, loc=(sx * 0.16, -1.55, 0.68), rot=(90, 0, 0), segs=12)
            for i in range(4):
                add_cylinder(orn_bm, 0.064, 0.06, loc=(sx * 0.16, -1.05 - i * 0.32, 0.68), rot=(90, 0, 0), segs=14)
            add_box(glow_bm, (0.022, 1.24, 0.036), loc=(sx * 0.135, -1.55, 0.56))
        add_box(glow_bm, (0.048, 1.32, 0.052), loc=(0, -1.56, 0.94))

    elif kind == "smg_yomi":
        # Sculpted bone dorsal horn spikes along receiver + glowing Kegare crimson core + cursed ofuda
        for i in range(5):
            y = -1.42 + i * 0.34
            add_ice_shard(acc_bm, (0.0, y, 1.08), (0.0, 0.42, 1.0), length=0.28 + (i % 2) * 0.08, radius=0.055, sides=5)
        for sx in (-1, 1):
            add_box(glow_bm, (0.025, 1.35, 0.05), loc=(sx * 0.23, -0.72, 0.58))
        add_box(glow_bm, (0.05, 0.12, 0.95), loc=(0, -0.77, -0.58))
        ofuda_obj = add_dangling_ofuda(skin_id, loc=(0.24, -1.08, 0.48), rot=(0, -10, 90), scale=0.88, kind="cursed")

    elif kind == "rifle_hisame":
        # Crystalline black-ice shards erupting along scope bridge & barrel collar + frost glow veins
        for sx in (-1, 1):
            add_ice_shard(acc_bm, (sx * 0.16, -2.95, 0.62), (sx * 0.35, -0.25, 0.9), length=0.58, radius=0.095, sides=5)
            add_ice_shard(acc_bm, (sx * 0.18, -1.95, 0.96), (sx * 0.48, 0.32, 0.85), length=0.52, radius=0.085, sides=5)
            add_ice_shard(acc_bm, (sx * 0.14, -4.65, 0.56), (sx * 0.28, -0.4, 0.85), length=0.46, radius=0.075, sides=5)
            add_box(glow_bm, (0.024, 3.85, 0.042), loc=(sx * 0.165, -3.40, 0.42))
        add_cylinder(glow_bm, 0.215, 0.05, loc=(0, -3.26, 0.96), rot=(90, 0, 0), segs=24)

    elif kind == "shotgun_kagutsuchi":
        # Sculpted jagged bronze dragon-spine heatshield + braided crimson shimenawa stock wrap + molten magma vents
        add_heatshield(acc_bm, -5.12, -2.28, cz=0.25, rx=0.175, rz=0.23, ribs=8, spike_spine=True)
        add_shimenawa_wrap(orn_bm, center_y=0.18, center_z=-0.22, rx=0.20, rz=0.34, turns=3, y_span=0.72, strand_r=0.052)
        for sx in (-1, 1):
            add_box(glow_bm, (0.024, 2.45, 0.045), loc=(sx * 0.145, -3.68, 0.28))
            add_box(glow_bm, (0.024, 1.45, 0.04), loc=(sx * 0.142, -1.32, 0.16))

    elif kind == "m4_onishogun":
        # Gilded horned Oni shroud over handguard + braided gold shimenawa collar on buffer tube + glowing ruby core + sacred ofuda!
        add_oni_horns(acc_bm, y_base=-1.65, z_base=0.98, spread_x=0.21, length=1.45, height=0.46, r0=0.082)
        add_shimenawa_wrap(acc_bm, center_y=0.65, center_z=0.72, rx=0.16, rz=0.16, turns=3, y_span=0.48, strand_r=0.036)
        for sx in (-1, 1):
            add_box(glow_bm, (0.028, 2.85, 0.06), loc=(sx * 0.198, -3.12, 0.78))
            add_box(glow_bm, (0.028, 1.30, 0.05), loc=(sx * 0.188, -0.55, 0.62))
        ofuda_obj = add_dangling_ofuda(skin_id, loc=(0.24, -2.55, 0.62), rot=(5, -14, 92), scale=1.22, kind="sacred")

    elif kind == "magnum_amaterasu":
        # Floating 24K golden solar halo ring around barrel + shrine crest wings + blinding solar-gold vents!
        add_solar_halo(acc_bm, cy=-1.52, cz=0.64, radius=0.44, tube_r=0.034, spikes=8)
        for sx in (-1, 1):
            add_ice_shard(acc_bm, (sx * 0.12, -0.55, 0.94), (sx * 0.55, 0.45, 0.75), length=0.42, radius=0.058, sides=4)
            add_box(glow_bm, (0.024, 1.42, 0.042), loc=(sx * 0.118, -1.52, 0.68))
        add_box(glow_bm, (0.055, 1.52, 0.055), loc=(0, -1.52, 0.95))

    elif kind == "m4_futsunushi":
        # Floating golden magatama fins + radiant forged bayonet blade + golden shimenawa collar + sacred ofuda!
        add_astral_bayonet(acc_bm, glow_bm, y_front=-5.25, y_back=-2.65, cz=0.34)
        add_shimenawa_wrap(acc_bm, center_y=-1.75, center_z=0.78, rx=0.22, rz=0.22, turns=2, y_span=0.38, strand_r=0.042)
        for sx in (-1, 1):
            for k in range(3):
                yy = -2.15 - k * 0.85
                add_ice_shard(acc_bm, (sx * 0.28, yy, 1.04), (sx * 0.45, 0.55, 0.72), length=0.42, radius=0.055, sides=4)
            add_box(glow_bm, (0.028, 2.95, 0.055), loc=(sx * 0.198, -3.12, 0.78))
        add_box(glow_bm, (0.055, 0.95, 0.05), loc=(0, -0.82, 1.54))
        ofuda_obj = add_dangling_ofuda(skin_id, loc=(0.25, -2.05, 0.62), rot=(4, -12, 92), scale=1.22, kind="sacred")

    out_solid = []
    if len(orn_bm.verts) > 0:
        out_solid.append(create_obj_from_bm(f"{skin_id}_Ornament", orn_bm, mat=mats["primary"], smooth=False))
    else:
        orn_bm.free()
    if len(acc_bm.verts) > 0:
        out_solid.append(create_obj_from_bm(f"{skin_id}_Trim", acc_bm, mat=mats["accent"], smooth=False))
    else:
        acc_bm.free()

    glow_obj = None
    if len(glow_bm.verts) > 0:
        glow_obj = create_obj_from_bm(f"{skin_id}_GlowExtra", glow_bm, mat=mats["glow"], smooth=True)
    else:
        glow_bm.free()

    return out_solid, glow_obj, ofuda_obj


def decimate_if_needed(obj, max_tris=15500):
    tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    if tris <= max_tris:
        return tris
    ratio = max(0.28, (max_tris - 500) / float(tris))
    mod = obj.modifiers.new("Decim", 'DECIMATE')
    mod.ratio = ratio
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=mod.name)
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def join_objs(objs, new_name):
    if not objs:
        return None
    if len(objs) == 1:
        objs[0].name = new_name
        return objs[0]
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    res = bpy.context.active_object
    res.name = new_name
    return res


def smart_unwrap_atlas(objs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        if not o.data.uv_layers:
            o.data.uv_layers.new(name="UVMap")
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.012, area_weight=0.0, correct_aspect=True, scale_to_bounds=False)
    bpy.ops.uv.pack_islands(margin=0.008)
    bpy.ops.object.mode_set(mode='OBJECT')


def bake_pbr(skin_id, solid_objs, tex_size=1024):
    setup_optix(samples=16)
    scn = bpy.context.scene
    scn.render.bake.use_selected_to_active = False
    scn.render.bake.margin = 5
    scn.render.bake.use_clear = True

    mats = list({m for o in solid_objs for m in o.data.materials if m and m.use_nodes})
    paths = {}

    def run_bake(suffix, bake_type, colorspace, pass_filter=None):
        img = bpy.data.images.new(f"{skin_id}_{suffix}", width=tex_size, height=tex_size, alpha=False)
        img.colorspace_settings.name = colorspace
        temp_nodes = []
        for m in mats:
            nt = m.node_tree
            node = nt.nodes.new("ShaderNodeTexImage")
            node.image = img
            for nd in nt.nodes:
                nd.select = False
            node.select = True
            nt.nodes.active = node
            temp_nodes.append((nt, node))

        bpy.ops.object.select_all(action='DESELECT')
        for o in solid_objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = solid_objs[0]
        if pass_filter is not None:
            bpy.ops.object.bake(type=bake_type, pass_filter=pass_filter)
        else:
            bpy.ops.object.bake(type=bake_type)

        out_path = os.path.join(TEX_DIR, f"{skin_id}_{suffix}.png")
        img.filepath_raw = out_path
        img.file_format = 'PNG'
        img.save()
        paths[suffix] = out_path
        for nt, node in temp_nodes:
            nt.nodes.remove(node)

    run_bake("color", "DIFFUSE", "sRGB", pass_filter={'COLOR'})
    run_bake("normal", "NORMAL", "Non-Color")
    run_bake("rough", "ROUGHNESS", "Non-Color")

    # Bake Metallic scalar via temporary Emission route
    saved = []
    for m in mats:
        nt = m.node_tree
        out_nd = next((n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL'), None)
        bsdf = next((n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'), None)
        if not out_nd or not bsdf:
            continue
        mv = bsdf.inputs["Metallic"].default_value
        em = nt.nodes.new("ShaderNodeEmission")
        em.inputs["Color"].default_value = (mv, mv, mv, 1.0)
        em.inputs["Strength"].default_value = 1.0
        old_from = out_nd.inputs["Surface"].links[0].from_socket if out_nd.inputs["Surface"].links else None
        nt.links.new(em.outputs["Emission"], out_nd.inputs["Surface"])
        saved.append((nt, out_nd, old_from, em))
    run_bake("metal", "EMIT", "Non-Color")
    for nt, out_nd, old_from, em in saved:
        if old_from:
            nt.links.new(old_from, out_nd.inputs["Surface"])
        nt.nodes.remove(em)

    # Assign unified baked Roblox-ready PBR material
    baked_mat = bpy.data.materials.new(f"{skin_id}_PBR")
    baked_mat.use_nodes = True
    nt = baked_mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    tc = nt.nodes.new("ShaderNodeTexCoord")

    for suf, slot, cs in (("color", "Base Color", "sRGB"), ("rough", "Roughness", "Non-Color"), ("metal", "Metallic", "Non-Color")):
        ti = nt.nodes.new("ShaderNodeTexImage")
        ti.image = bpy.data.images.load(paths[suf], check_existing=False)
        ti.image.colorspace_settings.name = cs
        nt.links.new(tc.outputs["UV"], ti.inputs["Vector"])
        nt.links.new(ti.outputs["Color"], bsdf.inputs[slot])

    tn = nt.nodes.new("ShaderNodeTexImage")
    tn.image = bpy.data.images.load(paths["normal"], check_existing=False)
    tn.image.colorspace_settings.name = "Non-Color"
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tc.outputs["UV"], tn.inputs["Vector"])
    nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])

    for o in solid_objs:
        o.data.materials.clear()
        o.data.materials.append(baked_mat)

    return paths


def render_weapon_card(skin_id, visible_objs, res=(512, 320), samples=36):
    """Renders a crisp, transparent-background angled 3/4 CS2-style studio card PNG for the weapon skin."""
    setup_optix(samples=samples)
    scn = bpy.context.scene
    scn.render.resolution_x, scn.render.resolution_y = res
    scn.render.resolution_percentage = 100
    scn.render.film_transparent = True
    scn.render.image_settings.file_format = 'PNG'
    scn.render.image_settings.color_mode = 'RGBA'

    # Hide Handle/End markers in render
    for o in bpy.data.objects:
        if o.type == 'MESH':
            o.hide_render = o not in visible_objs

    pts = [o.matrix_world @ Vector(b) for o in visible_objs for b in o.bound_box]
    mn = Vector((min(v.x for v in pts), min(v.y for v in pts), min(v.z for v in pts)))
    mx = Vector((max(v.x for v in pts), max(v.y for v in pts), max(v.z for v in pts)))
    ctr = (mn + mx) * 0.5
    span_y = mx.y - mn.y
    span_z = mx.z - mn.z
    aspect = res[0] / float(res[1])
    # Exact framing so tall pistols AND long rifles both fit 100% cleanly inside the 512x320 card!
    fit_h = max(span_z * 1.24, (span_y * 1.15) / aspect)

    # Bright neutral studio environment so satin gold, brass, and damascus gleam vividly
    if not scn.world:
        scn.world = bpy.data.worlds.new("W")
    scn.world.use_nodes = True
    bg = scn.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.58, 0.62, 0.70, 1.0)
        bg.inputs[1].default_value = 1.65

    lights = []
    def add_area(name, loc, energy, color, size):
        ld = bpy.data.lights.new(name, 'AREA')
        ld.energy = energy
        ld.color = color
        ld.size = size
        lo = bpy.data.objects.new(name, ld)
        scn.collection.objects.link(lo)
        lo.location = loc
        lo.rotation_euler = (ctr - loc).normalized().to_track_quat('-Z', 'Y').to_euler()
        lights.append(lo)

    s = max(0.8, fit_h * 0.9)
    add_area("FrontSoftbox", ctr + Vector((-2.4 * s, -0.3 * s, 0.4 * s)), 95 * s * s,  (1.0, 0.99, 0.96), 3.0 * s)
    add_area("Key",          ctr + Vector((-1.6 * s, -1.2 * s, 1.6 * s)), 115 * s * s, (1.0, 0.96, 0.90), 2.0 * s)
    add_area("Rim",          ctr + Vector((1.5 * s, 1.0 * s, 1.4 * s)),   85 * s * s,  (1.0, 0.88, 0.72), 1.8 * s)
    add_area("Fill",         ctr + Vector((-1.4 * s, 1.4 * s, -0.5 * s)), 55 * s * s,  (0.76, 0.88, 1.0), 2.4 * s)

    # Crisp 3/4 side perspective camera guaranteed to frame 100% of every handgun and rifle!
    cam_d = bpy.data.cameras.new("CardCam")
    cam_d.lens = 50
    cam_d.sensor_width = 36.0
    cam = bpy.data.objects.new("CardCam", cam_d)
    scn.collection.objects.link(cam)
    cam_dir = Vector((-1.0, -0.18, 0.13)).normalized()
    vfov = 2.0 * math.atan((cam_d.sensor_width / aspect) / (2.0 * cam_d.lens))
    dist = (fit_h * 0.55) / math.tan(vfov * 0.5) + (mx.x - mn.x) * 0.7
    cam.location = ctr + cam_dir * dist
    cam.rotation_euler = (ctr - cam.location).normalized().to_track_quat('-Z', 'Y').to_euler()
    scn.camera = cam

    try:
        scn.view_settings.view_transform = 'AgX'
        scn.view_settings.look = 'AgX - Punchy'
    except Exception:
        scn.view_settings.view_transform = 'Filmic'

    out_png = os.path.join(PREV_DIR, f"{skin_id}.png")
    scn.render.filepath = out_png
    bpy.ops.render.render(write_still=True)

    for lo in lights:
        bpy.data.objects.remove(lo, do_unlink=True)
    bpy.data.objects.remove(cam, do_unlink=True)
    for o in bpy.data.objects:
        o.hide_render = False
    return out_png


def build_skin(spec):
    clear_scene()
    skin_id = spec["id"]
    w_info = BASE_GUNS[spec["weapon"]]
    fbx_in = os.path.join(WEAP_DIR, w_info["fbx"])
    stud_scale = w_info["scale"]

    bpy.ops.import_scene.fbx(filepath=fbx_in)
    # Apply transforms so all vertices are in clean world coordinates (Handle at 0,0,0)
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    mats = {
        "primary":   make_skin_mat(f"{skin_id}_Pri", **spec["mats"]["primary"]),
        "secondary": make_skin_mat(f"{skin_id}_Sec", **spec["mats"]["secondary"]),
        "accent":    make_skin_mat(f"{skin_id}_Acc", **spec["mats"]["accent"]),
        "glow":      make_emissive_mat(f"{skin_id}_GlowMat", spec["glow_col"], strength=6.5),
    }

    handle_obj = None
    end_obj = None
    lens_objs = []
    glow_objs = []
    solid_primary = []
    solid_secondary = []

    for o in list(bpy.context.scene.objects):
        if o.type != 'MESH':
            bpy.data.objects.remove(o, do_unlink=True)
            continue
        role = classify_base_part(o.name)
        o.data.materials.clear()
        if role == "handle":
            o.name = "Handle"
            handle_obj = o
        elif role == "end":
            o.name = "End"
            end_obj = o
        elif role == "lens":
            o.name = "Lens"
            lmat = make_skin_mat(f"{skin_id}_LensMat", (0.08, 0.14, 0.22), metal=0.1, rough=0.05)
            o.data.materials.append(lmat)
            lens_objs.append(o)
        elif role == "glow":
            o.data.materials.append(mats["glow"])
            glow_objs.append(o)
        elif role == "secondary":
            o.data.materials.append(mats["secondary"])
            solid_secondary.append(o)
        elif role == "accent":
            o.data.materials.append(mats["accent"])
            solid_secondary.append(o)
        else:
            o.data.materials.append(mats["primary"])
            solid_primary.append(o)

    # Add bespoke high-poly sculpted 3D skin attachments!
    extra_solids, extra_glow, ofuda_obj = build_extra_attachments(spec, mats)
    if extra_glow:
        glow_objs.append(extra_glow)

    # Join into clean low-draw-call Roblox MeshParts (Body + Trim/Ornament <= 15.5k tris each!)
    body_obj = join_objs(solid_primary, f"{skin_id}_Body")
    trim_obj = join_objs(solid_secondary + extra_solids, f"{skin_id}_Details")
    glow_obj = join_objs(glow_objs, f"{skin_id}_Glow")
    lens_obj = join_objs(lens_objs, "Lens")

    solid_bake = [o for o in (body_obj, trim_obj) if o is not None]
    for o in solid_bake:
        decimate_if_needed(o, max_tris=15500)

    # Unwrap & bake crisp 1024x1024 Cycles OPTIX PBR atlas
    smart_unwrap_atlas(solid_bake)
    tex_paths = bake_pbr(skin_id, solid_bake, tex_size=1024)

    # Scale ALL objects about origin (Handle = 0,0,0) to exact Studio stud dimensions!
    export_objs = [o for o in (handle_obj, end_obj, body_obj, trim_obj, glow_obj, lens_obj, ofuda_obj) if o is not None]
    S = Matrix.Diagonal((stud_scale, stud_scale, stud_scale, 1.0))
    for o in export_objs:
        o.data.transform(S)
        o.data.update()

    # Export FBX with embedded PBR textures at 1:1 Studio stud scale
    out_fbx = os.path.join(FBX_DIR, f"{skin_id}.fbx")
    bpy.ops.object.select_all(action='DESELECT')
    for o in export_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = handle_obj or export_objs[0]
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

    # Render crisp transparent Cycles studio card PNG for CS2 roulette & Armory!
    render_objs = [o for o in (body_obj, trim_obj, glow_obj, lens_obj, ofuda_obj) if o is not None]
    prev_png = render_weapon_card(skin_id, render_objs, res=(512, 320), samples=36)

    total_tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in export_objs)
    max_part = max(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in export_objs)
    man = {
        "id": skin_id, "weapon": spec["weapon"], "rarity": spec["rarity"],
        "glow_col": [int(c * 255) for c in spec["glow_col"]],
        "total_tris": total_tris, "max_part_tris": max_part,
        "parts": [o.name for o in export_objs], "fbx": out_fbx, "preview": prev_png, "textures": tex_paths,
    }
    with open(os.path.join(MAN_DIR, f"{skin_id}.json"), "w", encoding="utf-8") as f:
        json.dump(man, f, indent=2)
    print(f"SKIN_BUILT {skin_id} | tris={total_tris} | max_part={max_part} | parts={len(export_objs)}")
    return man


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["all"]
    sel = argv[0]
    if sel == "batch1":
        targets = SKINS[:7]
    elif sel == "batch2":
        targets = SKINS[7:]
    elif sel == "all":
        targets = SKINS
    else:
        targets = [s for s in SKINS if s["id"] == sel]
    for s in targets:
        build_skin(s)
