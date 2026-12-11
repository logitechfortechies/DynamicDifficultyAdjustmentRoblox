# hq_spell_lib.py — High-Poly Sculpting, Procedural Cycles PBR Shaders, OPTIX GPU Baking,
# Roblox-Ready FBX Export (< 18.5k tris/MeshPart), and Cycles Studio Preview Renderer.
# Blender 5.3.1 headless pipeline for The Last Noobian / Shimokawa Ward.
import bpy
import bmesh
import math
import os
import json
import random
from mathutils import Vector, Matrix, Euler, Quaternion, noise

ROOT = r"C:\Users\ACER\Documents\TheLastNoobian"
HQ_ROOT = os.path.join(ROOT, "Assets", "Spells_HQ")
ART_DIR = os.path.join(HQ_ROOT, "art")
FBX_DIR = os.path.join(HQ_ROOT, "fbx")
TEX_DIR = os.path.join(HQ_ROOT, "tex")
PREV_DIR = os.path.join(HQ_ROOT, "preview")
MAN_DIR = os.path.join(HQ_ROOT, "manifest")

for _d in (ART_DIR, FBX_DIR, TEX_DIR, PREV_DIR, MAN_DIR):
    os.makedirs(_d, exist_ok=True)

R = math.radians

# Global group dictionary: group_name -> {"bm": bmesh, "mat": mat_key, "role": "solid"|"ofuda"|"glow"|"seal", "custom_uv": bool}
GROUPS = {}
_TMP_MESH = [None]


def reset_groups():
    for v in GROUPS.values():
        try:
            v["bm"].free()
        except Exception:
            pass
    GROUPS.clear()


def clear_scene():
    reset_groups()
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
    _TMP_MESH[0] = None


def ensure_group(name, mat_key=None, role="solid", custom_uv=False):
    if name not in GROUPS:
        GROUPS[name] = {
            "bm": bmesh.new(),
            "mat": mat_key or name,
            "role": role,
            "custom_uv": custom_uv,
        }
    return GROUPS[name]["bm"]


def merge_bm(group_name, bm_part, mat_key=None, role="solid", custom_uv=False):
    dst = ensure_group(group_name, mat_key=mat_key, role=role, custom_uv=custom_uv)
    if _TMP_MESH[0] is None:
        _TMP_MESH[0] = bpy.data.meshes.new("_hq_tmp")
    bm_part.to_mesh(_TMP_MESH[0])
    bm_part.free()
    dst.from_mesh(_TMP_MESH[0])


def mat4(loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    T = Matrix.Translation(Vector(loc))
    Rm = Euler((R(rot[0]), R(rot[1]), R(rot[2])), 'XYZ').to_matrix().to_4x4()
    S = Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0))
    return T @ Rm @ S


def set_smooth(bm, smooth=True):
    for f in bm.faces:
        f.smooth = smooth


# =====================================================================
# HIGH-POLY SCULPTING PRIMITIVES
# =====================================================================
def displace_bm(bm, scale=2.0, strength=0.05, octaves=3, seed=0.0, mask_fn=None, along_normal=True):
    """3D fractal noise displacement in Blender's C noise engine."""
    bm.normal_update()
    off = Vector((seed * 13.7, seed * 29.3, seed * 7.1))
    for v in bm.verts:
        w = 1.0 if mask_fn is None else mask_fn(v.co)
        if w <= 1e-5:
            continue
        p = v.co * scale + off
        if along_normal:
            n = noise.fractal(p, 0.75, 2.1, octaves)
            v.co += v.normal * (n * strength * w)
        else:
            dv = noise.turbulence_vector(p, octaves, False)
            v.co += (dv - Vector((0.5, 0.5, 0.5))) * (strength * w)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)


def chiseled_stone(g, size, loc=(0, 0, 0), rot=(0, 0, 0), seed=1, subdiv=2, chip=0.06, bevel_r=0.05, mat=None):
    """Rough-hewn fractured granite block (sharp micro-bevel + multi-octave chipped edges, zero LEGO puffiness)."""
    rnd = random.Random(seed)
    p = bmesh.new()
    bmesh.ops.create_cube(p, size=1.0)
    bmesh.ops.scale(p, vec=Vector(size), verts=p.verts)
    # Slight trapezoid/wedge irregularity on corners
    for v in p.verts:
        v.co.x *= rnd.uniform(0.92, 1.06)
        v.co.y *= rnd.uniform(0.92, 1.06)
        v.co.z *= rnd.uniform(0.93, 1.05)
    # Tight crisp bevel first
    br = min(bevel_r, min(size) * 0.14)
    bmesh.ops.bevel(p, geom=list(p.edges), offset=br, offset_type='OFFSET', segments=1,
                    profile=0.5, affect='EDGES', clamp_overlap=True)
    # Subdivide faces so we can sculpt chipped granite surfaces
    if subdiv > 0:
        bmesh.ops.subdivide_edges(p, edges=list(p.edges), cuts=subdiv, use_grid_fill=True)
    # Fractured stone surface displacement (sharper near corners/edges)
    hx, hy, hz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
    off = Vector((seed * 5.3, seed * 11.9, seed * 3.7))
    p.normal_update()
    for v in p.verts:
        q = v.co * 1.45 + off
        n_coarse = noise.fractal(q, 0.65, 2.2, 3)
        n_chip = noise.fractal(q * 2.8 + Vector((4, 9, 2)), 0.55, 2.3, 2)
        # Edge factor: corners chip deeper than flat centers
        ex = abs(v.co.x) / max(0.01, hx)
        ey = abs(v.co.y) / max(0.01, hy)
        ez = abs(v.co.z) / max(0.01, hz)
        edge_f = 0.55 + 0.75 * max(0.0, (ex + ey + ez - 1.5))
        disp = (n_coarse * 0.65 + n_chip * 0.35) * chip * edge_f
        v.co += v.normal * disp
    bmesh.ops.triangulate(p, faces=p.faces)
    set_smooth(p, False)  # Crisp chiseled stone facets (normal map handles micro-roughness)
    bmesh.ops.recalc_face_normals(p, faces=p.faces)
    bmesh.ops.transform(p, matrix=mat4(loc, rot), verts=p.verts)
    merge_bm(g, p, mat_key=mat)


def gnarled_tube(g, pts, radii, segs=12, bark_amp=0.14, bark_freq=5.0, twist=0.8, seed=1,
                 cap0=True, cap1=True, smooth=True, mat=None, role="solid"):
    """Organic furrowed branch / root / briar / coil with parallel-transport frames and 3D ridge noise."""
    p = bmesh.new()
    pts = [Vector(q) for q in pts]
    n = len(pts)
    if n < 2:
        p.free()
        return
    tans = []
    for i in range(n):
        a = pts[max(0, i - 1)]
        b = pts[min(n - 1, i + 1)]
        d = b - a
        tans.append(d.normalized() if d.length > 1e-6 else Vector((0, 0, 1)))
    ref = Vector((0, 0, 1)) if abs(tans[0].z) < 0.9 else Vector((1, 0, 0))
    nrm = tans[0].cross(ref).normalized()
    rings = []
    off = Vector((seed * 7.7, seed * 3.1, seed * 19.3))
    for i in range(n):
        t = i / max(1, n - 1)
        if i > 0:
            q = tans[i - 1].rotation_difference(tans[i])
            nrm = (q @ nrm).normalized()
        bn = tans[i].cross(nrm).normalized()
        ring = []
        r0 = radii[i]
        for k in range(segs):
            ang = 2.0 * math.pi * k / segs
            # Furrowed bark ridges + 3D noise
            ridge = math.sin(ang * bark_freq + t * twist * 6.283 + seed) * 0.55
            ridge += math.sin(ang * (bark_freq * 2.0) - t * 3.5 + seed * 2.0) * 0.25
            base_pos = pts[i] + (nrm * math.cos(ang) + bn * math.sin(ang)) * r0
            n3 = noise.fractal(base_pos * 1.8 + off, 0.7, 2.0, 2) if bark_amp > 0 else 0.0
            rr = max(1e-4, r0 * (1.0 + bark_amp * (ridge * 0.65 + n3 * 0.65)))
            ring.append(p.verts.new(pts[i] + (nrm * math.cos(ang) + bn * math.sin(ang)) * rr))
        rings.append(ring)
    for i in range(n - 1):
        for k in range(segs):
            j = (k + 1) % segs
            f = p.faces.new((rings[i][k], rings[i][j], rings[i + 1][j], rings[i + 1][k]))
            f.smooth = smooth
    if cap0 and radii[0] > 1e-4:
        p.faces.new(list(reversed(rings[0])))
    if cap1 and radii[-1] > 1e-4:
        p.faces.new(rings[-1])
    bmesh.ops.remove_doubles(p, verts=p.verts, dist=1e-6)
    bmesh.ops.recalc_face_normals(p, faces=p.faces)
    merge_bm(g, p, mat_key=mat, role=role)


def twisted_braid(g, pts, strands=3, strand_r=0.14, orbit_r=0.13, turns=18.0, segs=8, closed=False,
                  taper_fn=None, mat=None):
    """True high-poly multi-strand twisted Japanese hemp shimenawa rope."""
    pts = [Vector(q) for q in pts]
    n = len(pts)
    tans = []
    for i in range(n):
        if closed:
            a, b = pts[(i - 1) % n], pts[(i + 1) % n]
        else:
            a, b = pts[max(0, i - 1)], pts[min(n - 1, i + 1)]
        d = b - a
        tans.append(d.normalized() if d.length > 1e-6 else Vector((0, 0, 1)))
    ref = Vector((0, 0, 1)) if abs(tans[0].z) < 0.9 else Vector((1, 0, 0))
    nrm = tans[0].cross(ref).normalized()
    frames = []
    for i in range(n):
        if i > 0:
            q = tans[i - 1].rotation_difference(tans[i])
            nrm = (q @ nrm).normalized()
        frames.append((nrm.copy(), tans[i].cross(nrm).normalized()))
    for s in range(strands):
        ph = 2.0 * math.pi * s / strands
        spts, srads = [], []
        count = n + 1 if closed else n
        for idx in range(count):
            i = idx % n
            t = idx / float(n if closed else max(1, n - 1))
            tf = 1.0 if taper_fn is None else taper_fn(t)
            ang = t * turns * 2.0 * math.pi + ph
            nr, bn = frames[i]
            offset = (nr * math.cos(ang) + bn * math.sin(ang)) * (orbit_r * tf)
            spts.append(pts[i] + offset)
            srads.append(max(0.015, strand_r * tf))
        gnarled_tube(g, spts, srads, segs=segs, bark_amp=0.10, bark_freq=3.0, twist=2.0,
                     seed=10 + s, cap0=not closed, cap1=not closed, smooth=True, mat=mat)


def crystal_spike(g, base, up, h, r, sides=7, steps=4, seed=1, lean=0.0, chip=0.12, mat=None, role="solid"):
    """Sharp stratified basalt / obsidian / black-ice spike with fractured stepped facets."""
    rnd = random.Random(seed)
    up = Vector(up).normalized()
    side = up.cross(Vector((0, 0, 1)) if abs(up.z) < 0.9 else Vector((1, 0, 0))).normalized()
    side2 = up.cross(side).normalized()
    p = bmesh.new()
    rings = []
    t_vals = [i / float(steps) for i in range(steps)]
    for ti, t in enumerate(t_vals):
        # Stepped crystalline taper
        k = (1.0 - t) ** 0.82
        if ti > 0:
            k *= rnd.uniform(0.86, 1.04)
        ring = []
        tw = rnd.uniform(-0.14, 0.14) * t
        for i in range(sides):
            a = 2.0 * math.pi * i / sides + tw + rnd.uniform(-0.15, 0.15)
            rr = r * k * rnd.uniform(1.0 - chip, 1.0 + chip)
            pos = (Vector(base) + up * (h * t)
                   + (side * math.cos(a) + side2 * math.sin(a)) * rr
                   + side * (lean * t * t * h))
            ring.append(p.verts.new(pos))
        rings.append(ring)
    tip = p.verts.new(Vector(base) + up * h + side * (lean * h))
    for k in range(len(rings) - 1):
        for i in range(sides):
            j = (i + 1) % sides
            p.faces.new((rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]))
    for i in range(sides):
        j = (i + 1) % sides
        p.faces.new((rings[-1][i], rings[-1][j], tip))
    p.faces.new(list(reversed(rings[0])))
    set_smooth(p, False)
    bmesh.ops.recalc_face_normals(p, faces=p.faces)
    merge_bm(g, p, mat_key=mat, role=role)


def asphalt_crater(g, radius=1.8, chunks=12, slab_h=0.28, seed=1, lift=0.38, mat=None):
    """Fractured upturned Japanese street asphalt slabs & angular rubble ring (replaces smooth clay mounds)."""
    rnd = random.Random(seed)
    # Outer upturned cracked asphalt slabs radiating outward
    for i in range(chunks):
        a = 2.0 * math.pi * i / chunks + rnd.uniform(-0.18, 0.18)
        dist = radius * rnd.uniform(0.55, 0.92)
        w = radius * rnd.uniform(0.42, 0.72)
        d = radius * rnd.uniform(0.32, 0.56)
        h = slab_h * rnd.uniform(0.65, 1.25)
        tilt = math.degrees(math.atan2(lift * rnd.uniform(0.6, 1.3), max(0.3, d)))
        loc = (math.cos(a) * dist, math.sin(a) * dist, h * 0.22 + rnd.uniform(-0.08, 0.10))
        # Tilt inner edge up away from ground
        rot_z = math.degrees(a) + 90
        chiseled_stone(g, (w, d, h), loc=loc, rot=(-tilt, rnd.uniform(-10, 10), rot_z),
                       seed=seed * 31 + i, subdiv=1, chip=0.055, bevel_r=0.025, mat=mat)
    # Scattered angular broken rubble pebbles around perimeter
    for i in range(chunks):
        a = rnd.uniform(0, 2.0 * math.pi)
        dist = radius * rnd.uniform(0.85, 1.38)
        sz = radius * rnd.uniform(0.08, 0.19)
        chiseled_stone(g, (sz * rnd.uniform(0.8, 1.4), sz * rnd.uniform(0.7, 1.3), sz * rnd.uniform(0.5, 0.9)),
                       loc=(math.cos(a) * dist, math.sin(a) * dist, sz * 0.25),
                       rot=(rnd.uniform(-35, 35), rnd.uniform(-35, 35), rnd.uniform(0, 360)),
                       seed=seed * 73 + i, subdiv=1, chip=0.04, bevel_r=0.015, mat=mat)


def curled_ofuda_mesh(g, W=0.44, H=1.35, T=0.016, curl=0.11, wave=0.04, seed=7, M=None, mat="OfudaSacred"):
    """High-subdiv curved washi paper talisman with ragged hand-torn deckle edges and exact [0,1] UVs."""
    rnd = random.Random(seed)
    p = bmesh.new()
    nx, nz = 10, 28

    def bend(x, y, z):
        u = x / (W * 0.5)
        v = z / (H * 0.5)
        # Torn subtle deckle edge irregularity on perimeter
        edge_jit = 0.0
        if abs(u) > 0.95 or abs(v) > 0.95:
            edge_jit = noise.fractal(Vector((x * 14 + seed, z * 14, 0)), 0.7, 2.0, 2) * 0.012
        bx = x + (edge_jit if abs(u) > 0.95 else 0.0)
        bz = z + (edge_jit if abs(v) > 0.95 else 0.0)
        by = y + curl * (u * u) * 0.55 + wave * math.sin(v * 2.6 + seed * 0.5)
        by += noise.fractal(Vector((x * 5 + seed, z * 5, 1)), 0.6, 2.0, 2) * 0.008
        return Vector((bx, by, bz))

    front = []
    back = []
    for iz in range(nz + 1):
        rf, rb = [], []
        z = -H * 0.5 + H * iz / nz
        for ix in range(nx + 1):
            x = -W * 0.5 + W * ix / nx
            rf.append(p.verts.new(bend(x, -T * 0.5, z)))
            rb.append(p.verts.new(bend(x, T * 0.5, z)))
        front.append(rf)
        back.append(rb)

    uvl = p.loops.layers.uv.verify()
    for iz in range(nz):
        v0, v1 = iz / nz, (iz + 1) / nz
        for ix in range(nx):
            u0, u1 = ix / nx, (ix + 1) / nx
            # Front (-Y normal)
            f1 = p.faces.new((front[iz][ix], front[iz][ix + 1], front[iz + 1][ix + 1], front[iz + 1][ix]))
            f1.smooth = True
            for lp, uv in zip(f1.loops, ((u0, v0), (u1, v0), (u1, v1), (u0, v1))):
                lp[uvl].uv = uv
            # Back (+Y normal, mirrored horizontally so kanji reads properly on back too!)
            f2 = p.faces.new((back[iz][ix], back[iz + 1][ix], back[iz + 1][ix + 1], back[iz][ix + 1]))
            f2.smooth = True
            for lp, uv in zip(f2.loops, ((1 - u0, v0), (1 - u0, v1), (1 - u1, v1), (1 - u1, v0))):
                lp[uvl].uv = uv

    # Thin paper edge walls
    for iz in range(nz):
        fL = p.faces.new((front[iz][0], front[iz + 1][0], back[iz + 1][0], back[iz][0]))
        fR = p.faces.new((front[iz][nx], back[iz][nx], back[iz + 1][nx], front[iz + 1][nx]))
        for f in (fL, fR):
            for lp in f.loops:
                lp[uvl].uv = (0.02, 0.5)
    for ix in range(nx):
        fB = p.faces.new((front[0][ix], back[0][ix], back[0][ix + 1], front[0][ix + 1]))
        fT = p.faces.new((front[nz][ix], front[nz][ix + 1], back[nz][ix + 1], back[nz][ix]))
        for f in (fB, fT):
            for lp in f.loops:
                lp[uvl].uv = (0.5, 0.02)

    bmesh.ops.recalc_face_normals(p, faces=p.faces)
    if M is not None:
        bmesh.ops.transform(p, matrix=M, verts=p.verts)
    merge_bm(g, p, mat_key=mat, role="ofuda", custom_uv=True)


def ribbon_curl(g, pts, widths, thick=0.04, rolls=None, segs_w=4, mat=None, role="solid", smooth=True):
    """Sculpted flowing ribbon (mist, spirit flame wisps, water crests, ink feathers) with tapered ends."""
    p = bmesh.new()
    pts = [Vector(q) for q in pts]
    n = len(pts)
    tans = []
    for i in range(n):
        a, b = pts[max(0, i - 1)], pts[min(n - 1, i + 1)]
        d = b - a
        tans.append(d.normalized() if d.length > 1e-6 else Vector((0, 0, 1)))
    ref = Vector((0, 0, 1)) if abs(tans[0].z) < 0.9 else Vector((1, 0, 0))
    nrm = tans[0].cross(ref).normalized()
    rings = []
    for i in range(n):
        if i > 0:
            q = tans[i - 1].rotation_difference(tans[i])
            nrm = (q @ nrm).normalized()
        bn = tans[i].cross(nrm).normalized()
        roll = 0.0 if rolls is None else rolls[i]
        nr = nrm * math.cos(roll) + bn * math.sin(roll)
        b2 = -nrm * math.sin(roll) + bn * math.cos(roll)
        w = widths[i]
        th = thick * (0.25 + 0.75 * math.sin(math.pi * i / max(1, n - 1)))
        # Diamond/lens cross-section across width
        ring = []
        pts_cs = []
        for k in range(segs_w + 1):
            u = -1.0 + 2.0 * k / segs_w
            pts_cs.append((u * w * 0.5, (1.0 - u * u) * th * 0.5))
        for k in range(segs_w - 1, 0, -1):
            u = -1.0 + 2.0 * k / segs_w
            pts_cs.append((u * w * 0.5, -(1.0 - u * u) * th * 0.5))
        for (cu, cv) in pts_cs:
            ring.append(p.verts.new(pts[i] + nr * cu + b2 * cv))
        rings.append(ring)
    m = len(rings[0])
    for i in range(n - 1):
        for k in range(m):
            j = (k + 1) % m
            f = p.faces.new((rings[i][k], rings[i][j], rings[i + 1][j], rings[i + 1][k]))
            f.smooth = smooth
    p.faces.new(list(reversed(rings[0])))
    p.faces.new(rings[-1])
    bmesh.ops.remove_doubles(p, verts=p.verts, dist=1e-6)
    bmesh.ops.recalc_face_normals(p, faces=p.faces)
    merge_bm(g, p, mat_key=mat, role=role)


def forged_blade_mesh(g, length=5.0, width=0.28, thick=0.08, curve=0.22, tip_frac=0.14, segs=28, M=None, mat=None):
    """Authentic Japanese shinogi-zukuri katana/odachi/kunai blade with razor edge and central ridge."""
    p = bmesh.new()
    rings = []
    # Cross-section: sharp cutting edge (-Y), shinogi ridges (+-X, slight +Y), spine (+Y)
    for i in range(segs):
        t = i / float(segs)
        # Sori (gentle katana curve backward toward +Y)
        z = t * length
        y_off = curve * (t * t)
        # Taper slightly along blade, sharply near kissaki (tip)
        if t < 1.0 - tip_frac:
            wf = 1.0 - 0.16 * (t / (1.0 - tip_frac))
            tf = 1.0 - 0.25 * t
        else:
            kt = (t - (1.0 - tip_frac)) / tip_frac
            wf = 0.84 * (1.0 - kt * 0.88)
            tf = 0.75 * (1.0 - kt * 0.78)
        w = width * wf
        th = thick * tf
        cs = [
            (0.0, y_off - w * 0.55, z),          # razor edge (ha)
            (th * 0.5, y_off + w * 0.10, z),     # right shinogi ridge
            (th * 0.36, y_off + w * 0.45, z),    # right spine corner
            (0.0, y_off + w * 0.52, z),          # spine apex (mune)
            (-th * 0.36, y_off + w * 0.45, z),   # left spine corner
            (-th * 0.5, y_off + w * 0.10, z),    # left shinogi ridge
        ]
        rings.append([p.verts.new(v) for v in cs])
    tip = p.verts.new((0.0, curve + width * 0.18, length))
    m = 6
    for i in range(len(rings) - 1):
        for k in range(m):
            j = (k + 1) % m
            f = p.faces.new((rings[i][k], rings[i][j], rings[i + 1][j], rings[i + 1][k]))
            f.smooth = False  # crisp forged blade bevel planes!
    for k in range(m):
        j = (k + 1) % m
        p.faces.new((rings[-1][k], rings[-1][j], tip)).smooth = False
    p.faces.new(list(reversed(rings[0])))
    bmesh.ops.recalc_face_normals(p, faces=p.faces)
    if M is not None:
        bmesh.ops.transform(p, matrix=M, verts=p.verts)
    merge_bm(g, p, mat_key=mat)


def chain_link_mesh(g, link_len=0.42, link_w=0.22, wire_r=0.055, segs_u=18, segs_v=8, M=None, mat=None):
    """True forged oval iron chain link."""
    pts = []
    straight = max(0.01, (link_len - link_w) * 0.5)
    r = link_w * 0.5
    for i in range(segs_u):
        t = i / float(segs_u)
        if t < 0.25:
            a = -math.pi * 0.5 + (t / 0.25) * math.pi
            pts.append((r * math.cos(a), 0.0, straight + r * math.sin(a)))
        elif t < 0.5:
            k = (t - 0.25) / 0.25
            pts.append((-r, 0.0, straight * (1 - 2 * k)))
        elif t < 0.75:
            a = math.pi * 0.5 + ((t - 0.5) / 0.25) * math.pi
            pts.append((r * math.cos(a), 0.0, -straight + r * math.sin(a)))
        else:
            k = (t - 0.75) / 0.25
            pts.append((r, 0.0, -straight * (1 - 2 * k)))
    # Transform points if M given
    vpts = [M @ Vector(q) if M is not None else Vector(q) for q in pts]
    vpts.append(vpts[0])
    gnarled_tube(g, vpts, [wire_r] * len(vpts), segs=segs_v, bark_amp=0.06, bark_freq=4.0,
                 seed=int((vpts[0].x + vpts[0].z) * 100) & 255, cap0=False, cap1=False, smooth=True, mat=mat)


def chain_along(g, pts, link_len=0.44, link_w=0.24, wire_r=0.055, mat=None):
    """Place interlocking 90-degree alternating forged iron chain links along a 3D polyline."""
    pts = [Vector(q) for q in pts]
    # Resample polyline by link spacing
    spacing = link_len * 0.64
    cum = [0.0]
    for i in range(1, len(pts)):
        cum.append(cum[-1] + (pts[i] - pts[i - 1]).length)
    total = cum[-1]
    count = max(2, int(total / spacing))
    for k in range(count):
        s = (k + 0.5) * total / count
        idx = 0
        while idx < len(cum) - 2 and cum[idx + 1] < s:
            idx += 1
        seg_l = max(1e-6, cum[idx + 1] - cum[idx])
        f = (s - cum[idx]) / seg_l
        pos = pts[idx].lerp(pts[idx + 1], f)
        d = (pts[idx + 1] - pts[idx]).normalized()
        rot = Vector((0, 0, 1)).rotation_difference(d).to_matrix().to_4x4()
        twist = Matrix.Rotation(math.pi * 0.5 if k % 2 else 0.0, 4, 'Z')
        M = Matrix.Translation(pos) @ rot @ twist
        chain_link_mesh(g, link_len=link_len, link_w=link_w, wire_r=wire_r, segs_u=14, segs_v=6, M=M, mat=mat)


def lathe_mesh(g, prof, segs=32, fn=None, cap0=True, cap1=True, smooth=True, M=None, mat=None, role="solid"):
    p = bmesh.new()
    rings = []
    for (r, z) in prof:
        ring = []
        for i in range(segs):
            a = 2.0 * math.pi * i / segs
            v = Vector((r * math.cos(a), r * math.sin(a), z))
            if fn is not None:
                v = fn(v, a)
            ring.append(p.verts.new(v))
        rings.append(ring)
    for k in range(len(rings) - 1):
        for i in range(segs):
            j = (i + 1) % segs
            f = p.faces.new((rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]))
            f.smooth = smooth
    if cap0 and prof[0][0] > 1e-4:
        p.faces.new(list(reversed(rings[0])))
    if cap1 and prof[-1][0] > 1e-4:
        p.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(p, faces=p.faces)
    if M is not None:
        bmesh.ops.transform(p, matrix=M, verts=p.verts)
    merge_bm(g, p, mat_key=mat, role=role)


def box_bevel(g, size, loc=(0, 0, 0), rot=(0, 0, 0), r=0.03, segs=2, M=None, mat=None, role="solid"):
    p = bmesh.new()
    bmesh.ops.create_cube(p, size=1.0)
    bmesh.ops.scale(p, vec=Vector(size), verts=p.verts)
    if r > 0:
        rr = min(r, min(size) * 0.45)
        res = bmesh.ops.bevel(p, geom=list(p.edges), offset=rr, offset_type='OFFSET', segments=segs,
                              profile=0.5, affect='EDGES', clamp_overlap=True)
        for f in res["faces"]:
            f.smooth = True
    T = mat4(loc, rot)
    if M is not None:
        T = M @ T
    bmesh.ops.transform(p, matrix=T, verts=p.verts)
    merge_bm(g, p, mat_key=mat, role=role)


def cyl_mesh(g, a, b, r1, r2=None, segs=16, smooth=True, M=None, mat=None, role="solid"):
    a, b = Vector(a), Vector(b)
    d = b - a
    if d.length < 1e-6:
        return
    p = bmesh.new()
    bmesh.ops.create_cone(p, cap_ends=True, cap_tris=False, segments=segs, radius1=r1,
                          radius2=(r1 if r2 is None else r2), depth=d.length)
    for f in p.faces:
        f.smooth = smooth and len(f.verts) == 4
    T = Matrix.Translation((a + b) * 0.5) @ Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    if M is not None:
        T = M @ T
    bmesh.ops.transform(p, matrix=T, verts=p.verts)
    merge_bm(g, p, mat_key=mat, role=role)


def uv_plane_disc(g, radius, z=0.06, segs=48, mat="SealKekkai", role="seal"):
    """Flat circular ritual decal disc with exact [0,1] UV mapping."""
    p = bmesh.new()
    ctr = p.verts.new((0.0, 0.0, z))
    ring = [p.verts.new((radius * math.cos(2 * math.pi * i / segs),
                         radius * math.sin(2 * math.pi * i / segs), z)) for i in range(segs)]
    uvl = p.loops.layers.uv.verify()
    for i in range(segs):
        j = (i + 1) % segs
        f = p.faces.new((ctr, ring[i], ring[j]))
        a0 = 2 * math.pi * i / segs
        a1 = 2 * math.pi * j / segs
        f.loops[0][uvl].uv = (0.5, 0.5)
        f.loops[1][uvl].uv = (0.5 + 0.5 * math.cos(a0), 0.5 + 0.5 * math.sin(a0))
        f.loops[2][uvl].uv = (0.5 + 0.5 * math.cos(a1), 0.5 + 0.5 * math.sin(a1))
    bmesh.ops.recalc_face_normals(p, faces=p.faces)
    merge_bm(g, p, mat_key=mat, role=role, custom_uv=True)


# =====================================================================
# PROCEDURAL CYCLES PBR MATERIAL LIBRARY (ZERO FLAT PLASTIC!)
# =====================================================================
def _load_img(filename, colorspace="sRGB"):
    path = os.path.join(ART_DIR, filename)
    img = bpy.data.images.load(path, check_existing=True)
    img.colorspace_settings.name = colorspace
    return img


def make_pbr_material(key):
    """Rich procedural Cycles shader with AO crevices, Pointiness edge-wear, Noise/Voronoi Bump."""
    existing = bpy.data.materials.get("Mat_" + key)
    if existing:
        return existing
    mat = bpy.data.materials.new("Mat_" + key)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    # ---- Image-mapped Ofuda & Origami & Seals ----
    if key in ("OfudaSacred", "OfudaCursed", "OfudaFrost"):
        stem = {"OfudaSacred": "ofuda_sacred", "OfudaCursed": "ofuda_cursed", "OfudaFrost": "ofuda_frost"}[key]
        tc = nt.nodes.new("ShaderNodeTexCoord")
        t_col = nt.nodes.new("ShaderNodeTexImage"); t_col.image = _load_img(f"{stem}_color.png", "sRGB")
        t_nrm = nt.nodes.new("ShaderNodeTexImage"); t_nrm.image = _load_img(f"{stem}_normal.png", "Non-Color")
        t_rgh = nt.nodes.new("ShaderNodeTexImage"); t_rgh.image = _load_img(f"{stem}_rough.png", "Non-Color")
        nm = nt.nodes.new("ShaderNodeNormalMap"); nm.inputs["Strength"].default_value = 0.85
        nt.links.new(tc.outputs["UV"], t_col.inputs["Vector"])
        nt.links.new(tc.outputs["UV"], t_nrm.inputs["Vector"])
        nt.links.new(tc.outputs["UV"], t_rgh.inputs["Vector"])
        nt.links.new(t_col.outputs["Color"], bsdf.inputs["Base Color"])
        nt.links.new(t_rgh.outputs["Color"], bsdf.inputs["Roughness"])
        nt.links.new(t_nrm.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
        if key == "OfudaCursed":
            bsdf.inputs["Emission Color"].default_value = (0.55, 0.10, 0.80, 1.0)
            bsdf.inputs["Emission Strength"].default_value = 0.25
        return mat

    if key == "OrigamiPaper":
        tc = nt.nodes.new("ShaderNodeTexCoord")
        for slot, fn, cs in (("Base Color", "shikigami_color.png", "sRGB"),
                             ("Roughness", "shikigami_rough.png", "Non-Color"),
                             ("Metallic", "shikigami_metal.png", "Non-Color")):
            ti = nt.nodes.new("ShaderNodeTexImage"); ti.image = _load_img(fn, cs)
            nt.links.new(tc.outputs["UV"], ti.inputs["Vector"])
            nt.links.new(ti.outputs["Color"], bsdf.inputs[slot])
        tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = _load_img("shikigami_normal.png", "Non-Color")
        nm = nt.nodes.new("ShaderNodeNormalMap"); nm.inputs["Strength"].default_value = 0.9
        nt.links.new(tc.outputs["UV"], tn.inputs["Vector"])
        nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
        return mat

    if key in ("SealKekkai", "SealYomi"):
        fn = "seal_kekkai_rgba.png" if key == "SealKekkai" else "seal_yomi_rgba.png"
        tc = nt.nodes.new("ShaderNodeTexCoord")
        ti = nt.nodes.new("ShaderNodeTexImage"); ti.image = _load_img(fn, "sRGB")
        nt.links.new(tc.outputs["UV"], ti.inputs["Vector"])
        nt.links.new(ti.outputs["Color"], bsdf.inputs["Base Color"])
        nt.links.new(ti.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 4.5
        nt.links.new(ti.outputs["Alpha"], bsdf.inputs["Alpha"])
        return mat

    # ---- Procedural Shader Presets ----
    # (colA, colB, crevice_col, edge_col, metallic, rough_lo, rough_hi, noise_scale, bump_str, voronoi_mix, emit_rgb, emit_str, trans)
    PRESETS = {
        "Granite":       ((0.10, 0.102, 0.10), (0.19, 0.188, 0.18), (0.02, 0.02, 0.022), (0.28, 0.275, 0.265), 0.0, 0.74, 0.96, 6.0, 0.62, 0.38, None, 0.0, 0.0),
        "GraniteDark":   ((0.055, 0.058, 0.062), (0.125, 0.126, 0.132), (0.014, 0.015, 0.018), (0.21, 0.215, 0.22), 0.0, 0.68, 0.94, 7.0, 0.68, 0.45, None, 0.0, 0.0),
        "Basalt":        ((0.045, 0.046, 0.048), (0.11, 0.108, 0.105), (0.012, 0.012, 0.014), (0.22, 0.21, 0.20), 0.0, 0.56, 0.88, 7.5, 0.72, 0.52, None, 0.0, 0.0),
        "Asphalt":       ((0.026, 0.028, 0.032), (0.065, 0.068, 0.072), (0.008, 0.009, 0.010), (0.13, 0.132, 0.136), 0.0, 0.76, 0.96, 15.0, 0.78, 0.48, None, 0.0, 0.0),
        "Moss":          ((0.028, 0.062, 0.022), (0.068, 0.125, 0.038), (0.010, 0.025, 0.008), (0.10, 0.16, 0.052), 0.0, 0.84, 0.98, 13.0, 0.68, 0.28, None, 0.0, 0.0),
        "CharredWood":   ((0.028, 0.021, 0.016), (0.072, 0.052, 0.036), (0.008, 0.006, 0.005), (0.14, 0.105, 0.075), 0.0, 0.74, 0.96, 9.0, 0.72, 0.22, None, 0.0, 0.0),
        "CedarBark":     ((0.065, 0.044, 0.028), (0.145, 0.098, 0.062), (0.018, 0.012, 0.008), (0.21, 0.155, 0.105), 0.0, 0.76, 0.96, 10.5, 0.75, 0.18, None, 0.0, 0.0),
        "BoneThorn":     ((0.20, 0.16, 0.12), (0.38, 0.31, 0.23), (0.05, 0.03, 0.02), (0.52, 0.44, 0.34), 0.0, 0.46, 0.74, 8.0, 0.40, 0.15, None, 0.0, 0.0),
        "WitherLeaf":    ((0.045, 0.062, 0.026), (0.11, 0.078, 0.032), (0.018, 0.022, 0.010), (0.16, 0.11, 0.05), 0.0, 0.68, 0.92, 9.5, 0.35, 0.10, None, 0.0, 0.0),
        "GhostBirch":    ((0.52, 0.50, 0.45), (0.72, 0.69, 0.62), (0.14, 0.15, 0.13), (0.82, 0.80, 0.74), 0.0, 0.54, 0.80, 8.0, 0.44, 0.16, None, 0.0, 0.0),
        "HollowVoid":    ((0.005, 0.007, 0.006), (0.012, 0.015, 0.012), (0.002, 0.002, 0.002), (0.02, 0.02, 0.02), 0.0, 0.96, 0.99, 4.0, 0.20, 0.0, None, 0.0, 0.0),
        "HempRope":      ((0.26, 0.20, 0.11), (0.44, 0.35, 0.19), (0.075, 0.055, 0.028), (0.56, 0.47, 0.28), 0.0, 0.84, 0.98, 17.0, 0.80, 0.10, None, 0.0, 0.0),
        "ShidePaper":    ((0.68, 0.65, 0.58), (0.84, 0.80, 0.73), (0.34, 0.31, 0.26), (0.90, 0.87, 0.81), 0.0, 0.80, 0.95, 12.0, 0.24, 0.05, None, 0.0, 0.0),
        "AntiqueBronze": ((0.14, 0.105, 0.05), (0.32, 0.24, 0.105), (0.045, 0.16, 0.125), (0.58, 0.46, 0.22), 0.88, 0.30, 0.62, 7.5, 0.44, 0.24, None, 0.0, 0.0),
        "Verdigris":     ((0.055, 0.16, 0.125), (0.12, 0.28, 0.21), (0.025, 0.075, 0.06), (0.36, 0.28, 0.14), 0.32, 0.58, 0.88, 9.5, 0.52, 0.28, None, 0.0, 0.0),
        "ForgedIron":    ((0.045, 0.048, 0.054), (0.12, 0.128, 0.14), (0.015, 0.014, 0.014), (0.38, 0.40, 0.45), 0.92, 0.28, 0.58, 10.5, 0.48, 0.32, None, 0.0, 0.0),
        "DamascusSteel": ((0.38, 0.42, 0.48), (0.64, 0.69, 0.76), (0.08, 0.09, 0.11), (0.86, 0.90, 0.96), 0.94, 0.16, 0.34, 15.0, 0.28, 0.14, None, 0.0, 0.0),
        "ObsidianBlade": ((0.06, 0.065, 0.095), (0.16, 0.165, 0.23), (0.015, 0.015, 0.025), (0.68, 0.56, 0.26), 0.88, 0.12, 0.28, 8.5, 0.32, 0.34, None, 0.0, 0.0),
        "SacredGold":    ((0.52, 0.36, 0.09), (0.82, 0.62, 0.18), (0.18, 0.11, 0.03), (0.96, 0.82, 0.36), 0.96, 0.16, 0.34, 8.0, 0.24, 0.10, None, 0.0, 0.0),
        "CrimsonCord":   ((0.28, 0.028, 0.024), (0.48, 0.052, 0.042), (0.08, 0.01, 0.01), (0.60, 0.10, 0.08), 0.0, 0.72, 0.92, 16.0, 0.58, 0.10, None, 0.0, 0.0),
        "BlackIce":      ((0.03, 0.10, 0.18), (0.10, 0.32, 0.52), (0.01, 0.04, 0.09), (0.42, 0.78, 0.98), 0.08, 0.05, 0.18, 6.5, 0.38, 0.48, (0.10, 0.48, 0.85), 0.45, 0.0),
        "MirrorWater":   ((0.012, 0.032, 0.058), (0.045, 0.12, 0.20), (0.005, 0.015, 0.028), (0.28, 0.62, 0.86), 0.18, 0.03, 0.14, 5.5, 0.24, 0.15, (0.08, 0.34, 0.62), 0.42, 0.0),
        "DragonJade":    ((0.038, 0.16, 0.22), (0.095, 0.36, 0.46), (0.012, 0.055, 0.085), (0.38, 0.76, 0.88), 0.22, 0.16, 0.38, 9.5, 0.60, 0.52, (0.08, 0.44, 0.64), 0.55, 0.0),
        "CursedBone":    ((0.22, 0.18, 0.16), (0.42, 0.35, 0.29), (0.05, 0.03, 0.05), (0.58, 0.50, 0.44), 0.0, 0.55, 0.85, 9.5, 0.56, 0.28, None, 0.0, 0.0),
        "KegareCrystal": ((0.10, 0.02, 0.18), (0.30, 0.05, 0.52), (0.03, 0.006, 0.06), (0.68, 0.26, 0.96), 0.16, 0.06, 0.22, 7.0, 0.44, 0.48, (0.42, 0.08, 0.82), 1.15, 0.0),
        # Emissive / Neon spirit groups (tuned for AgX so rich hue stays saturated!)
        "GlowFoxfire":   ((0.12, 0.55, 0.96), (0.42, 0.84, 1.0), (0.05, 0.28, 0.72), (0.72, 0.94, 1.0), 0.0, 0.18, 0.35, 4.5, 0.15, 0.0, (0.14, 0.58, 1.0), 2.1, 0.0),
        "GlowCore":      ((0.55, 0.88, 1.0), (0.85, 0.96, 1.0), (0.28, 0.68, 0.96), (0.96, 0.99, 1.0), 0.0, 0.10, 0.20, 4.0, 0.05, 0.0, (0.48, 0.86, 1.0), 3.6, 0.0),
        "GlowJade":      ((0.18, 0.85, 0.48), (0.52, 0.98, 0.72), (0.06, 0.42, 0.22), (0.78, 1.0, 0.85), 0.0, 0.18, 0.30, 4.0, 0.05, 0.0, (0.20, 0.92, 0.52), 3.4, 0.0),
        "GlowGold":      ((0.92, 0.62, 0.14), (1.0, 0.84, 0.38), (0.52, 0.28, 0.06), (1.0, 0.92, 0.62), 0.0, 0.18, 0.30, 5.0, 0.10, 0.0, (1.0, 0.66, 0.16), 2.6, 0.0),
        "GlowMist":      ((0.28, 0.66, 0.82), (0.58, 0.86, 0.95), (0.12, 0.34, 0.48), (0.76, 0.94, 1.0), 0.0, 0.25, 0.45, 3.8, 0.12, 0.0, (0.26, 0.68, 0.86), 1.45, 0.0),
        "GlowLightning": ((0.24, 0.68, 1.0), (0.72, 0.92, 1.0), (0.10, 0.42, 0.92), (0.92, 0.98, 1.0), 0.0, 0.10, 0.20, 6.0, 0.10, 0.0, (0.28, 0.72, 1.0), 3.8, 0.0),
        "GlowViolet":    ((0.52, 0.12, 0.92), (0.82, 0.42, 1.0), (0.20, 0.03, 0.42), (0.94, 0.68, 1.0), 0.0, 0.14, 0.28, 5.0, 0.10, 0.0, (0.58, 0.14, 0.98), 3.2, 0.0),
        "GlowCrimson":   ((0.86, 0.10, 0.08), (1.0, 0.32, 0.14), (0.38, 0.02, 0.02), (1.0, 0.52, 0.28), 0.0, 0.18, 0.32, 5.0, 0.10, 0.0, (0.92, 0.14, 0.08), 3.0, 0.0),
        "GlowEarth":     ((0.92, 0.38, 0.08), (1.0, 0.64, 0.22), (0.42, 0.12, 0.02), (1.0, 0.78, 0.42), 0.0, 0.20, 0.38, 5.0, 0.15, 0.0, (0.96, 0.40, 0.08), 2.8, 0.0),
    }

    p = PRESETS.get(key, PRESETS["Granite"])
    colA, colB, colCrev, colEdge, metal, r_lo, r_hi, n_scale, b_str, vor_m, emit_rgb, emit_str, _tr = p

    tc = nt.nodes.new("ShaderNodeTexCoord")
    geo = nt.nodes.new("ShaderNodeNewGeometry")

    # 3D Fractal Noise
    n1 = nt.nodes.new("ShaderNodeTexNoise")
    n1.inputs["Scale"].default_value = n_scale
    n1.inputs["Detail"].default_value = 9.0
    n1.inputs["Roughness"].default_value = 0.64
    n1.inputs["Distortion"].default_value = 0.35
    nt.links.new(tc.outputs["Object"], n1.inputs["Vector"])

    # Secondary fine grain
    n2 = nt.nodes.new("ShaderNodeTexNoise")
    n2.inputs["Scale"].default_value = n_scale * 4.2
    n2.inputs["Detail"].default_value = 6.0
    n2.inputs["Roughness"].default_value = 0.58
    nt.links.new(tc.outputs["Object"], n2.inputs["Vector"])

    # Optional Voronoi crack / scale pattern
    vor = nt.nodes.new("ShaderNodeTexVoronoi")
    vor.feature = 'DISTANCE_TO_EDGE'
    vor.inputs["Scale"].default_value = n_scale * 0.85
    nt.links.new(tc.outputs["Object"], vor.inputs["Vector"])

    # Mix Base Color A/B
    m_base = nt.nodes.new("ShaderNodeMix"); m_base.data_type = 'RGBA'
    m_base.inputs["A"].default_value = (*colA, 1.0)
    m_base.inputs["B"].default_value = (*colB, 1.0)
    nt.links.new(n1.outputs["Fac"], m_base.inputs["Factor"])

    # Ambient Occlusion crevice darkening
    ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
    ao.samples = 16
    ao.inputs["Distance"].default_value = 0.65
    ao_ramp = nt.nodes.new("ShaderNodeValToRGB")
    ao_ramp.color_ramp.elements[0].position = 0.25
    ao_ramp.color_ramp.elements[1].position = 0.88
    nt.links.new(ao.outputs["AO"], ao_ramp.inputs["Fac"])

    m_crev = nt.nodes.new("ShaderNodeMix"); m_crev.data_type = 'RGBA'
    m_crev.inputs["A"].default_value = (*colCrev, 1.0)
    nt.links.new(ao_ramp.outputs["Color"], m_crev.inputs["Factor"])
    nt.links.new(m_base.outputs["Result"], m_crev.inputs["B"])

    # Pointiness edge highlight / wear (strictly tight to sharp edges, subtle cap)
    pt_ramp = nt.nodes.new("ShaderNodeValToRGB")
    pt_ramp.color_ramp.elements[0].position = 0.535
    pt_ramp.color_ramp.elements[1].position = 0.66
    nt.links.new(geo.outputs["Pointiness"], pt_ramp.inputs["Fac"])

    pt_mul = nt.nodes.new("ShaderNodeMath"); pt_mul.operation = 'MULTIPLY'
    pt_mul.inputs[1].default_value = 0.45
    nt.links.new(pt_ramp.outputs["Color"], pt_mul.inputs[0])

    m_edge = nt.nodes.new("ShaderNodeMix"); m_edge.data_type = 'RGBA'
    m_edge.inputs["B"].default_value = (*colEdge, 1.0)
    nt.links.new(pt_mul.outputs["Value"], m_edge.inputs["Factor"])
    nt.links.new(m_crev.outputs["Result"], m_edge.inputs["A"])
    nt.links.new(m_edge.outputs["Result"], bsdf.inputs["Base Color"])

    # Roughness breakup
    r_map = nt.nodes.new("ShaderNodeMapRange")
    r_map.inputs["From Min"].default_value = 0.2
    r_map.inputs["From Max"].default_value = 0.8
    r_map.inputs["To Min"].default_value = r_lo
    r_map.inputs["To Max"].default_value = r_hi
    nt.links.new(n1.outputs["Fac"], r_map.inputs["Value"])
    nt.links.new(r_map.outputs["Result"], bsdf.inputs["Roughness"])

    bsdf.inputs["Metallic"].default_value = metal

    # Combined multi-scale Bump -> Normal
    b_mix = nt.nodes.new("ShaderNodeMath"); b_mix.operation = 'MULTIPLY_ADD'
    b_mix.inputs[1].default_value = 0.65
    nt.links.new(n1.outputs["Fac"], b_mix.inputs[0])
    nt.links.new(n2.outputs["Fac"], b_mix.inputs[2])

    if vor_m > 0.01:
        b_vor = nt.nodes.new("ShaderNodeMix"); b_vor.data_type = 'FLOAT'
        b_vor.inputs["Factor"].default_value = vor_m
        nt.links.new(b_mix.outputs["Value"], b_vor.inputs["A"])
        nt.links.new(vor.outputs["Distance"], b_vor.inputs["B"])
        h_out = b_vor.outputs["Result"]
    else:
        h_out = b_mix.outputs["Value"]

    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = b_str
    bump.inputs["Distance"].default_value = 0.06
    nt.links.new(h_out, bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    if emit_rgb is not None and emit_str > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*emit_rgb, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emit_str

    return mat


# =====================================================================
# CYCLES OPTIX SETUP, POLY-CAP, UV PACKING, PBR BAKING, EXPORT, PREVIEW
# =====================================================================
def setup_cycles_optix(samples=48):
    scn = bpy.context.scene
    scn.render.engine = 'CYCLES'
    prefs = bpy.context.preferences.addons['cycles'].preferences
    prefs.refresh_devices()
    used_gpu = False
    for backend in ('OPTIX', 'CUDA'):
        try:
            prefs.compute_device_type = backend
            prefs.refresh_devices()
            gpus = [d for d in prefs.devices if d.type == backend]
            if gpus:
                for d in prefs.devices:
                    d.use = (d.type == backend)
                used_gpu = True
                break
        except Exception:
            pass
    scn.cycles.device = 'GPU' if used_gpu else 'CPU'
    scn.cycles.samples = samples
    scn.cycles.use_denoising = True
    scn.cycles.max_bounces = 6
    scn.cycles.diffuse_bounces = 3
    scn.cycles.glossy_bounces = 3
    scn.cycles.transmission_bounces = 4
    scn.cycles.transparent_max_bounces = 6
    return used_gpu


def _tri_count(obj):
    me = obj.data
    return sum(max(0, len(poly.vertices) - 2) for poly in me.polygons)


def enforce_poly_cap(obj, max_tris=18000):
    tris = _tri_count(obj)
    if tris <= max_tris:
        return tris
    ratio = (max_tris * 0.96) / float(tris)
    mod = obj.modifiers.new("PolyCap", 'DECIMATE')
    mod.ratio = max(0.08, min(0.99, ratio))
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.ops.object.modifier_apply(modifier=mod.name)
    return _tri_count(obj)


def build_scene_objects(piece_name, max_tris_per_part=18000):
    """Turn GROUPS into Blender Mesh objects, enforce Roblox <20k tri limit per MeshPart, attach materials."""
    col = bpy.context.scene.collection
    objs = []
    meta = {}
    for gname, info in GROUPS.items():
        bm = info["bm"]
        if len(bm.verts) == 0 or len(bm.faces) == 0:
            continue
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new(f"{piece_name}_{gname}")
        bm.to_mesh(me)
        ob = bpy.data.objects.new(f"{piece_name}_{gname}", me)
        col.objects.link(ob)
        mat = make_pbr_material(info["mat"])
        me.materials.append(mat)
        tris = enforce_poly_cap(ob, max_tris=max_tris_per_part)
        objs.append(ob)
        meta[ob.name] = {
            "group": gname,
            "mat": info["mat"],
            "role": info["role"],
            "custom_uv": info["custom_uv"],
            "tris": tris,
        }
    return objs, meta


def unwrap_solid_atlas(solid_objs):
    """Pack non-overlapping UVs across all solid objects of a spell into one shared 0..1 atlas."""
    if not solid_objs:
        return
    bpy.ops.object.select_all(action='DESELECT')
    for o in solid_objs:
        o.select_set(True)
        if not o.data.uv_layers:
            o.data.uv_layers.new(name="UVMap")
    bpy.context.view_layer.objects.active = solid_objs[0]
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=R(62), island_margin=0.012, area_weight=0.0, correct_aspect=True, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode='OBJECT')


def bake_spell_pbr(piece_name, solid_objs, tex_size=1024):
    """Bake unified 1024x1024 PBR atlas (color+AO, normal, rough, metal) for all solid MeshParts of a spell."""
    if not solid_objs:
        return {}
    setup_cycles_optix(samples=16)
    scn = bpy.context.scene
    scn.render.bake.use_selected_to_active = False
    scn.render.bake.margin = 6
    scn.render.bake.use_clear = True

    paths = {}
    mats = list({m for o in solid_objs for m in o.data.materials if m and m.use_nodes})

    def run_bake(suffix, bake_type, colorspace, pass_filter=None):
        img = bpy.data.images.new(f"{piece_name}_{suffix}", width=tex_size, height=tex_size, alpha=False)
        img.colorspace_settings.name = colorspace
        # Add active Image Texture node to every solid material so Cycles bakes into it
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

        out_path = os.path.join(TEX_DIR, f"{piece_name}_{suffix}.png")
        img.filepath_raw = out_path
        img.file_format = 'PNG'
        img.save()
        paths[suffix] = out_path

        for nt, node in temp_nodes:
            nt.nodes.remove(node)
        return out_path

    # 1. Color (includes baked AO crevices & Pointiness edge wear!)
    run_bake("color", "DIFFUSE", "sRGB", pass_filter={'COLOR'})
    # 2. Normal (tangent space)
    run_bake("normal", "NORMAL", "Non-Color")
    # 3. Roughness
    run_bake("rough", "ROUGHNESS", "Non-Color")
    # 4. Metallic (temporarily route each material's Metallic scalar to Emission, bake EMIT)
    saved_links = []
    for m in mats:
        nt = m.node_tree
        out_nd = next((n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL'), None)
        bsdf = next((n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'), None)
        if not out_nd or not bsdf:
            continue
        met_val = bsdf.inputs["Metallic"].default_value
        em = nt.nodes.new("ShaderNodeEmission")
        em.inputs["Color"].default_value = (met_val, met_val, met_val, 1.0)
        em.inputs["Strength"].default_value = 1.0
        old_from = out_nd.inputs["Surface"].links[0].from_socket if out_nd.inputs["Surface"].links else None
        nt.links.new(em.outputs["Emission"], out_nd.inputs["Surface"])
        saved_links.append((nt, out_nd, old_from, em))
    run_bake("metal", "EMIT", "Non-Color")
    for nt, out_nd, old_from, em in saved_links:
        if old_from:
            nt.links.new(old_from, out_nd.inputs["Surface"])
        nt.nodes.remove(em)

    # Replace solid materials with ONE clean baked Roblox-ready Principled BSDF material
    baked_mat = bpy.data.materials.new(f"{piece_name}_PBR")
    baked_mat.use_nodes = True
    nt = baked_mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    tc = nt.nodes.new("ShaderNodeTexCoord")

    for suf, slot, cs in (("color", "Base Color", "sRGB"),
                          ("rough", "Roughness", "Non-Color"),
                          ("metal", "Metallic", "Non-Color")):
        ti = nt.nodes.new("ShaderNodeTexImage")
        ti.image = bpy.data.images.load(paths[suf], check_existing=False)
        ti.image.colorspace_settings.name = cs
        nt.links.new(tc.outputs["UV"], ti.inputs["Vector"])
        nt.links.new(ti.outputs["Color"], bsdf.inputs[slot])

    tn = nt.nodes.new("ShaderNodeTexImage")
    tn.image = bpy.data.images.load(paths["normal"], check_existing=False)
    tn.image.colorspace_settings.name = "Non-Color"
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nm.inputs["Strength"].default_value = 1.0
    nt.links.new(tc.outputs["UV"], tn.inputs["Vector"])
    nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])

    for o in solid_objs:
        o.data.materials.clear()
        o.data.materials.append(baked_mat)

    return paths


def export_roblox_fbx(piece_name, objs):
    """Export FBX ready for Roblox Studio 3D Importer (1 unit = 1 stud, embedded PBR textures)."""
    out_fbx = os.path.join(FBX_DIR, f"{piece_name}.fbx")
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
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


def render_cycles_preview(piece_name, objs, cam_dir=(-0.55, -1.0, 0.35), dist_mult=2.25, res=(960, 780), samples=40):
    """Dramatic dark-horror Cycles OPTIX studio preview render (using the final baked PBR + emissives)."""
    setup_cycles_optix(samples=samples)
    scn = bpy.context.scene
    scn.render.resolution_x, scn.render.resolution_y = res
    scn.render.resolution_percentage = 100
    scn.render.film_transparent = False

    # Compute exact bounding box of rendered objects
    pts = []
    for o in objs:
        for b in o.bound_box:
            pts.append(o.matrix_world @ Vector(b))
    mn = Vector((min(v.x for v in pts), min(v.y for v in pts), min(v.z for v in pts)))
    mx = Vector((max(v.x for v in pts), max(v.y for v in pts), max(v.z for v in pts)))
    ctr = (mn + mx) * 0.5
    ext = (mx - mn).length
    dist = max(1.6, ext * dist_mult * 0.62)

    # Dark moody horror backdrop + subtle ground shadow catcher pedestal
    if not scn.world:
        scn.world = bpy.data.worlds.new("PrevWorld")
    scn.world.use_nodes = True
    wnt = scn.world.node_tree
    bg = wnt.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.045, 0.052, 0.068, 1.0)
        bg.inputs[1].default_value = 0.75

    # 3-point horror studio lighting: cool moon key, warm amber rim, soft blue fill
    lights = []
    def add_area(name, loc, target, energy, color, size):
        ld = bpy.data.lights.new(name, 'AREA')
        ld.energy = energy
        ld.color = color
        ld.size = size
        lo = bpy.data.objects.new(name, ld)
        scn.collection.objects.link(lo)
        lo.location = loc
        lo.rotation_euler = (target - loc).normalized().to_track_quat('-Z', 'Y').to_euler()
        lights.append(lo)

    s = max(1.0, ext * 0.5)
    add_area("KeyLight", ctr + Vector((-1.3 * s, -1.6 * s, 1.8 * s)), ctr, 78 * s * s, (0.94, 0.96, 1.0), 1.4 * s)
    add_area("RimLight", ctr + Vector((1.5 * s, 1.4 * s, 1.2 * s)), ctr, 72 * s * s, (1.0, 0.78, 0.52), 1.2 * s)
    add_area("FillLight", ctr + Vector((1.4 * s, -1.2 * s, 0.3 * s)), ctr, 26 * s * s, (0.55, 0.72, 0.96), 1.8 * s)

    # Subtle dark slate floor plane beneath object
    bpy.ops.mesh.primitive_plane_add(size=max(12.0, ext * 6.0), location=(ctr.x, ctr.y, mn.z - 0.02))
    floor = bpy.context.active_object
    fmat = bpy.data.materials.new("_PrevFloor")
    fmat.use_nodes = True
    fbsdf = fmat.node_tree.nodes.get("Principled BSDF")
    fbsdf.inputs["Base Color"].default_value = (0.045, 0.048, 0.054, 1.0)
    fbsdf.inputs["Roughness"].default_value = 0.65
    floor.data.materials.append(fmat)

    cam_d = bpy.data.cameras.new("PrevCam")
    cam_d.lens = 52
    cam = bpy.data.objects.new("PrevCam", cam_d)
    scn.collection.objects.link(cam)
    d = Vector(cam_dir).normalized()
    cam.location = ctr + d * dist
    cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
    scn.camera = cam

    # Filmic / AgX tone mapping
    try:
        scn.view_settings.view_transform = 'AgX'
        scn.view_settings.look = 'AgX - Medium High Contrast'
    except Exception:
        scn.view_settings.view_transform = 'Filmic'

    out_png = os.path.join(PREV_DIR, f"{piece_name}.png")
    scn.render.filepath = out_png
    bpy.ops.render.render(write_still=True)

    # Clean up preview-only objects
    for lo in lights:
        bpy.data.objects.remove(lo, do_unlink=True)
    bpy.data.objects.remove(floor, do_unlink=True)
    bpy.data.objects.remove(cam, do_unlink=True)
    return out_png


def finalize_piece(piece_name, build_fn, cam_dir=(-0.55, -1.0, 0.35), dist_mult=2.25, tex_size=1024, bake=True):
    """Full end-to-end build -> UV unwrap -> Cycles OPTIX PBR bake -> FBX export -> Cycles preview -> manifest."""
    clear_scene()
    build_fn()
    objs, meta = build_scene_objects(piece_name)

    solid_objs = [o for o in objs if meta[o.name]["role"] == "solid" and not meta[o.name]["custom_uv"]]
    if solid_objs:
        unwrap_solid_atlas(solid_objs)

    tex_paths = {}
    if bake and solid_objs:
        tex_paths = bake_spell_pbr(piece_name, solid_objs, tex_size=tex_size)

    fbx_path = export_roblox_fbx(piece_name, objs)
    prev_path = render_cycles_preview(piece_name, objs, cam_dir=cam_dir, dist_mult=dist_mult)

    total_tris = sum(m["tris"] for m in meta.values())
    max_part = max((m["tris"] for m in meta.values()), default=0)
    manifest = {
        "name": piece_name,
        "total_tris": total_tris,
        "max_part_tris": max_part,
        "roblox_valid": max_part <= 20000,
        "parts": meta,
        "fbx": fbx_path,
        "textures": tex_paths,
        "preview": prev_path,
    }
    man_path = os.path.join(MAN_DIR, f"{piece_name}.json")
    with open(man_path, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2)
    print(f"HQ_BUILT {piece_name} | total_tris={total_tris} | max_part={max_part} | parts={len(objs)} | fbx={os.path.basename(fbx_path)}")
    return manifest
