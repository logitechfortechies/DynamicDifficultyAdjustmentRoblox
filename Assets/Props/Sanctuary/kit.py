"""Sanctuary modelling kit (Blender bpy, headless).

Units: 1 Blender unit = 1 Roblox stud. Assets face -Y in Blender (front), which lands
on Roblox -Z (LookVector) through the project's FBX path (Blender x,y,z -> Roblox -x,z,y).

Every piece is built as a bmesh in local space, bevelled, UV-projected for TILING
materials (out/tex/<mat>_*.png, see texgen.py), transformed, then merged into the asset.
Export splits the asset into one mesh per material (one SurfaceAppearance each) and
chunks any mesh over the Roblox per-MeshPart triangle limit.
"""
import bpy, bmesh, math, json, os, random
from mathutils import Vector, Matrix, noise

ROOT = os.path.dirname(os.path.abspath(__file__))
TEX = os.path.join(ROOT, "out", "tex")
FBXDIR = os.path.join(ROOT, "out", "fbx")
PREV = os.path.join(ROOT, "out", "preview")
for d in (FBXDIR, PREV):
    os.makedirs(d, exist_ok=True)

MATS = ["stone", "stone_moss", "stone_blocks", "wood", "lacquer_red", "lacquer_blue", "lacquer_black",
        "plaster", "roof_tile", "paper", "bronze", "foliage", "conifer"]
# studs covered by one repeat of each texture
TILE = {"stone": 4, "stone_moss": 4, "stone_blocks": 8, "wood": 3, "lacquer_red": 4, "lacquer_blue": 4,
        "lacquer_black": 4, "plaster": 6, "roof_tile": 5, "paper": 3, "bronze": 2, "foliage": 1, "conifer": 1}
MAX_TRIS = 18000  # Roblox MeshPart limit is 20k; keep headroom
TAU = math.tau


# ============================================================================ shapes
def sh_lathe(profile, seg=24, phase=0.0, cap0=True, cap1=True):
    """Revolve (r, z) points around Z. seg=6 + phase=30deg gives a flat-sided hexagon."""
    bm = bmesh.new()
    rings = []
    for r, z in profile:
        ring = []
        for i in range(seg):
            a = phase + TAU * i / seg
            ring.append(bm.verts.new((r * math.cos(a), r * math.sin(a), z)))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for i in range(seg):
            j = (i + 1) % seg
            try:
                bm.faces.new((a[i], a[j], b[j], b[i]))
            except ValueError:
                pass
    if cap0 and profile[0][0] > 1e-4:
        bm.faces.new(list(reversed(rings[0])))
    if cap1 and profile[-1][0] > 1e-4:
        bm.faces.new(rings[-1])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    return bm


def sh_cyl(r0, r1, z0, z1, seg=24, phase=0.0):
    return sh_lathe([(r0, z0), (r1, z1)], seg, phase)


def sh_box(sx, sy, z0, z1, cx=0.0, cy=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x = cx + v.co.x * sx
        v.co.y = cy + v.co.y * sy
        v.co.z = z0 + (v.co.z + 0.5) * (z1 - z0)
    bm.normal_update()
    return bm


def sh_prism(poly, z0, z1):
    """Extrude a 2D polygon (counter-clockwise, XY) from z0 to z1."""
    bm = bmesh.new()
    lo = [bm.verts.new((x, y, z0)) for x, y in poly]
    hi = [bm.verts.new((x, y, z1)) for x, y in poly]
    n = len(poly)
    bm.faces.new(list(reversed(lo)))
    bm.faces.new(hi)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    return bm


def sh_beam_path(points, w, h, up=Vector((0, 0, 1)), caps=True):
    """Rectangular section swept along a polyline; w/h can be per-point lists."""
    bm = bmesh.new()
    pts = [Vector(p) for p in points]
    n = len(pts)
    ws = w if isinstance(w, (list, tuple)) else [w] * n
    hs = h if isinstance(h, (list, tuple)) else [h] * n
    rings = []
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
        side = t.cross(up)
        if side.length < 1e-6:
            side = t.cross(Vector((1, 0, 0)))
        side.normalize()
        u = side.cross(t).normalized()
        hw, hh = ws[i] / 2, hs[i] / 2
        rings.append([bm.verts.new(p + side * sx * hw + u * sy * hh)
                      for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    for a, b in zip(rings, rings[1:]):
        for k in range(4):
            l = (k + 1) % 4
            bm.faces.new((a[k], a[l], b[l], b[k]))
    if caps:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    return bm


def sh_tube_path(points, radii, sides=10, caps=True, up=Vector((0, 0, 1))):
    """Round-section sweep along a polyline (radii per point or one value): snakes, horns, ropes."""
    bm = bmesh.new()
    pts = [Vector(p) for p in points]
    n = len(pts)
    rs = radii if isinstance(radii, (list, tuple)) else [radii] * n
    rings = []
    prev_side = None
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
        side = t.cross(up) if prev_side is None else prev_side - t * prev_side.dot(t)
        if side.length < 1e-6:
            side = t.cross(Vector((1, 0, 0)))
        side.normalize()
        prev_side = side
        u = side.cross(t).normalized()
        rings.append([bm.verts.new(p + (side * math.cos(TAU * k / sides) + u * math.sin(TAU * k / sides)) * max(rs[i], 0.005)) for k in range(sides)])
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            l = (k + 1) % sides
            bm.faces.new((a[k], a[l], b[l], b[k]))
    if caps:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    return bm


def sh_ball(r, seg=16, rings=10, squash=1.0, z0=0.0):
    prof = []
    for i in range(rings + 1):
        a = -math.pi / 2 + math.pi * i / rings
        prof.append((max(r * math.cos(a), 0.0), z0 + r * squash * (math.sin(a) + 1)))
    return sh_lathe(prof, seg, cap0=False, cap1=False)


def sh_heightfield(nx, ny, x0, x1, y0, y1, fz, thickness=0.0, under=None, face="up"):
    """Grid over a rectangle with height fz(x, y). thickness>0 adds a parallel underside
    (z - thickness, or under(x, y)) and closes the rim, giving a solid slab."""
    bm = bmesh.new()
    top = [[bm.verts.new((x0 + (x1 - x0) * i / nx, y0 + (y1 - y0) * j / ny, 0)) for i in range(nx + 1)] for j in range(ny + 1)]
    for row in top:
        for v in row:
            v.co.z = fz(v.co.x, v.co.y)
    for j in range(ny):
        for i in range(nx):
            bm.faces.new((top[j][i], top[j][i + 1], top[j + 1][i + 1], top[j + 1][i]))
    if thickness > 0 or under:
        bot = [[bm.verts.new((v.co.x, v.co.y, under(v.co.x, v.co.y) if under else v.co.z - thickness)) for v in row] for row in top]
        for j in range(ny):
            for i in range(nx):
                bm.faces.new((bot[j][i], bot[j + 1][i], bot[j + 1][i + 1], bot[j][i + 1]))
        rim = [(top[0][i], bot[0][i]) for i in range(nx + 1)] + [(top[j][nx], bot[j][nx]) for j in range(1, ny + 1)] \
            + [(top[ny][i], bot[ny][i]) for i in range(nx - 1, -1, -1)] + [(top[j][0], bot[j][0]) for j in range(ny - 1, 0, -1)]
        for k in range(len(rim)):
            a, b = rim[k], rim[(k + 1) % len(rim)]
            try:
                bm.faces.new((a[0], a[1], b[1], b[0]))
            except ValueError:
                pass
    if thickness > 0 or under:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    else:
        bm.normal_update()
        avg = sum((f.normal.z for f in bm.faces), 0.0)
        if (face == "up" and avg < 0) or (face == "down" and avg > 0):
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.normal_update()
    return bm


# ============================================================================ helpers
def M(loc=(0, 0, 0), rot=(0, 0, 0), scale=None):
    m = Matrix.Translation(Vector(loc)) @ (Matrix.Rotation(rot[2], 4, 'Z') @ Matrix.Rotation(rot[1], 4, 'Y') @ Matrix.Rotation(rot[0], 4, 'X'))
    if scale is not None:
        s = scale if isinstance(scale, (tuple, list)) else (scale, scale, scale)
        m = m @ Matrix.Diagonal((s[0], s[1], s[2], 1.0))
    return m


def bevel(bm, width, seg=2, angle=30.0):
    edges = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > math.radians(angle)]
    if edges:
        bmesh.ops.bevel(bm, geom=edges, offset=width, segments=seg, profile=0.5, affect='EDGES', clamp_overlap=True)
    bm.normal_update()


def project_uv(bm, layer, mode, tile, rnd):
    off = Vector((rnd.random(), rnd.random()))
    for f in bm.faces:
        n = f.normal
        if mode == "cyl" and abs(n.z) < 0.75:
            rad = sum(Vector((l.vert.co.x, l.vert.co.y)).length for l in f.loops) / len(f.loops)
            angs = [math.atan2(l.vert.co.y, l.vert.co.x) for l in f.loops]
            if max(angs) - min(angs) > math.pi:
                angs = [a + TAU if a < 0 else a for a in angs]
            for l, a in zip(f.loops, angs):
                l[layer].uv = Vector((a * max(rad, 0.3) / tile, l.vert.co.z / tile)) + off
            continue
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for l in f.loops:
            c = l.vert.co
            if az >= ax and az >= ay:
                uv = (c.x, c.y)
            elif ax >= ay:
                uv = (c.y * (1 if n.x > 0 else -1), c.z)
            else:
                uv = (c.x * (-1 if n.y > 0 else 1), c.z)
            l[layer].uv = Vector(uv) / tile + off


class Asset:
    def __init__(self, name, seed=1):
        self.name = name
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.rnd = random.Random(seed)
        self.seed = seed
        self.meta = {}

    def add(self, piece, mat, m=None, uv="box", tile=None, moss=0.0, bev=0.0, seg=2, ang=30.0, smooth=True):
        """Merge a local-space bmesh. moss: 0..1 share of upward faces that get stone_moss."""
        if bev > 0:
            bevel(piece, bev, seg, ang)
        lay = piece.loops.layers.uv.verify()
        if uv != "keep":
            project_uv(piece, lay, uv, tile or TILE[mat], self.rnd)
        if m is not None:
            bmesh.ops.transform(piece, matrix=m, verts=piece.verts)
        piece.normal_update()
        mi = MATS.index(mat)
        moss_i = MATS.index("stone_moss")
        vmap = {v: self.bm.verts.new(v.co) for v in piece.verts}
        for f in piece.faces:
            try:
                nf = self.bm.faces.new([vmap[v] for v in f.verts])
            except ValueError:
                continue
            idx = mi
            if moss > 0 and mat in ("stone", "stone_blocks") and f.normal.z > 0.35:
                c = f.calc_center_median()
                nz = noise.noise(c * 0.45 + Vector((self.seed * 7.1, 3.3, 1.7)))
                if nz + (f.normal.z - 0.35) * 0.6 > 0.55 - moss * 1.1:
                    idx = moss_i
            nf.material_index = idx
            nf.smooth = smooth
            for lo, ln in zip(f.loops, nf.loops):
                ln[self.uv].uv = lo[lay].uv
        piece.free()

    # ---------------------------------------------------------------- output
    def _mesh_for(self, idx, faces):
        bm = bmesh.new()
        uv = bm.loops.layers.uv.new("UVMap")
        vmap = {}
        for f in faces:
            vs = []
            for v in f.verts:
                if v not in vmap:
                    vmap[v] = bm.verts.new(v.co)
                vs.append(vmap[v])
            try:
                nf = bm.faces.new(vs)
            except ValueError:
                continue
            nf.smooth = f.smooth
            for lo, ln in zip(f.loops, nf.loops):
                ln[uv].uv = lo[self.uv].uv
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
        bmesh.ops.triangulate(bm, faces=bm.faces, quad_method='BEAUTY', ngon_method='BEAUTY')
        return bm

    def build(self):
        """Create one Blender object per material (chunked under MAX_TRIS)."""
        objs = []
        groups = {}
        for f in self.bm.faces:
            groups.setdefault(f.material_index, []).append(f)
        for idx, faces in sorted(groups.items()):
            mat = MATS[idx]
            tris = sum(len(f.verts) - 2 for f in faces)
            chunks = [faces]
            if tris > MAX_TRIS:
                ext = Vector((0, 0, 0))
                cs = [f.calc_center_median() for f in faces]
                lo = Vector((min(c.x for c in cs), min(c.y for c in cs), min(c.z for c in cs)))
                hi = Vector((max(c.x for c in cs), max(c.y for c in cs), max(c.z for c in cs)))
                axis = max(range(3), key=lambda a: hi[a] - lo[a])
                order = sorted(range(len(faces)), key=lambda i: cs[i][axis])
                k = math.ceil(tris / MAX_TRIS)
                per = math.ceil(len(order) / k)
                chunks = [[faces[i] for i in order[s:s + per]] for s in range(0, len(order), per)]
            for ci, ch in enumerate(chunks):
                bm = self._mesh_for(idx, ch)
                name = f"{self.name}_{mat}" + (f"_{ci + 1}" if len(chunks) > 1 else "")
                me = bpy.data.meshes.new(name)
                bm.to_mesh(me)
                bm.free()
                try:
                    me.set_sharp_from_angle(angle=math.radians(40))
                except Exception:
                    pass
                me.materials.append(blender_mat(mat))
                ob = bpy.data.objects.new(name, me)
                ob["tln_mat"] = mat
                bpy.context.scene.collection.objects.link(ob)
                objs.append(ob)
        self.objs = objs
        return objs

    def export(self):
        objs = self.objs
        # orientation marker: a small tetrahedron outside the front-right corner. SanctuaryKit
        # compares where it lands after import with where it should be, undoes any import turn,
        # then deletes it. (Size/centre below are computed without it.)
        lo0 = Vector((1e9, 1e9, 1e9)); hi0 = -lo0
        for o in objs:
            for v in o.data.vertices:
                lo0 = Vector(map(min, lo0, v.co)); hi0 = Vector(map(max, hi0, v.co))
        mk = Vector((hi0.x + 1.5, lo0.y - 1.5, lo0.z))
        mb = bmesh.new()
        r = 0.25
        vs = [mb.verts.new(mk + Vector(d)) for d in ((r, 0, 0), (-r, r, 0), (-r, -r, 0), (0, 0, r * 1.6))]
        for f in ((0, 1, 2), (0, 3, 1), (1, 3, 2), (2, 3, 0)):
            mb.faces.new([vs[i] for i in f])
        bmesh.ops.recalc_face_normals(mb, faces=mb.faces)
        mme = bpy.data.meshes.new(self.name + "_marker")
        mb.to_mesh(mme); mb.free()
        mob = bpy.data.objects.new(self.name + "_marker", mme)
        bpy.context.scene.collection.objects.link(mob)
        self.meta["marker"] = [round(-mk.x, 4), round(mk.z + r * 0.8, 4), round(mk.y, 4)]  # bbox centre, Roblox axes
        for o in bpy.context.scene.objects:
            o.select_set(o in objs or o == mob)
        bpy.context.view_layer.objects.active = objs[0]
        path = os.path.join(FBXDIR, self.name + ".fbx")
        bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={'MESH'},
                                 mesh_smooth_type='OFF', use_mesh_modifiers=False, add_leaf_bones=False,
                                 axis_forward='-Z', axis_up='Y', apply_scale_options='FBX_SCALE_ALL')
        bpy.data.objects.remove(mob)
        lo = Vector((1e9, 1e9, 1e9)); hi = -lo
        parts = {}
        total = 0
        for o in objs:
            for v in o.data.vertices:
                lo = Vector(map(min, lo, v.co)); hi = Vector(map(max, hi, v.co))
            t = len(o.data.polygons)
            total += t
            plo = Vector((min(v.co.x for v in o.data.vertices), min(v.co.y for v in o.data.vertices), min(v.co.z for v in o.data.vertices)))
            phi = Vector((max(v.co.x for v in o.data.vertices), max(v.co.y for v in o.data.vertices), max(v.co.z for v in o.data.vertices)))
            c, s = (plo + phi) / 2, phi - plo
            parts[o.name] = {"mat": o["tln_mat"], "tris": t,
                             # Roblox space: (x, y, z) = (-bx, bz, by)
                             "center": [round(-c.x, 4), round(c.z, 4), round(c.y, 4)],
                             "size": [round(s.x, 4), round(s.z, 4), round(s.y, 4)]}
        size = hi - lo
        c = (lo + hi) / 2
        man = {"name": self.name, "tris": total,
               "size": [round(size.x, 3), round(size.z, 3), round(size.y, 3)],
               "center": [round(-c.x, 3), round(c.z, 3), round(c.y, 3)],
               "pivot": "Blender origin = asset ground centre; front faces Roblox -Z",
               "parts": parts}
        man.update(self.meta)
        with open(os.path.join(FBXDIR, self.name + ".json"), "w") as fh:
            json.dump(man, fh, indent=1)
        return man


# ============================================================================ baked atlas (Makarov method)
BAKEDIR = os.path.join(ROOT, "out", "tex_assets")
os.makedirs(BAKEDIR, exist_ok=True)


def _single_object(A):
    """All faces in one object, one material slot per material (for baking to one atlas)."""
    me = bpy.data.meshes.new(A.name)
    bm = A.bm.copy()
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bmesh.ops.triangulate(bm, faces=bm.faces, quad_method='BEAUTY', ngon_method='BEAUTY')
    used = sorted({f.material_index for f in bm.faces})
    remap = {mi: k for k, mi in enumerate(used)}
    for f in bm.faces:
        f.material_index = remap[f.material_index]
    bm.to_mesh(me)
    bm.free()
    try:
        me.set_sharp_from_angle(angle=math.radians(40))
    except Exception:
        pass
    for mi in used:
        me.materials.append(blender_mat(MATS[mi]))
    ob = bpy.data.objects.new(A.name, me)
    ob["tln_mat"] = "baked"
    bpy.context.scene.collection.objects.link(ob)
    return ob, [MATS[mi] for mi in used]


def bake_atlas(A, size=1024, ao_samples=48, reuse=False):
    """Build the asset as ONE mesh with ONE unique texture set, like hq_tools.finish_hq:
    tiling materials + baked ambient occlusion + edge wear folded into colour.
    Writes out/tex_assets/<name>_{color,normal,rough,metal}.png. Returns [object]."""
    import numpy as np
    sc = bpy.context.scene
    ob, mats = _single_object(A)
    me = ob.data
    if len(me.polygons) > MAX_TRIS:
        raise RuntimeError(f"{A.name}: {len(me.polygons)} tris is over one MeshPart; use build() instead")
    src = me.uv_layers["UVMap"]
    atlas = me.uv_layers.new(name="Atlas")
    me.uv_layers.active = atlas
    src.active_render = True
    for o in sc.objects:
        o.select_set(o == ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.004, area_weight=0.0, scale_to_bounds=True)
    bpy.ops.object.mode_set(mode='OBJECT')
    # (layer pointers go stale across edit mode: look them up again by name)
    me.uv_layers.active = me.uv_layers["Atlas"]
    me.uv_layers["UVMap"].active_render = True
    sc.render.engine = 'CYCLES'
    sc.cycles.device = 'CPU'
    sc.render.bake.margin = 6
    sc.render.bake.use_clear = True
    # explicit UV node so tiling textures keep reading UVMap while the bake writes to Atlas
    targets = {}
    for m in me.materials:
        nt = m.node_tree
        uvn = nt.nodes.get("tln_uv") or nt.nodes.new("ShaderNodeUVMap")
        uvn.name = "tln_uv"
        uvn.uv_map = "UVMap"
        for n in nt.nodes:
            if n.type == 'TEX_IMAGE' and n.name != "tln_bake":
                nt.links.new(uvn.outputs[0], n.inputs[0])
    imgs = {}

    def target(kind, noncolor):
        img = bpy.data.images.new(f"{A.name}_{kind}", size, size, alpha=False, float_buffer=True)
        if noncolor:
            img.colorspace_settings.name = "Non-Color"
        for m in me.materials:
            nt = m.node_tree
            t = nt.nodes.get("tln_bake") or nt.nodes.new("ShaderNodeTexImage")
            t.name = "tln_bake"
            t.image = img
            nt.nodes.active = t
        imgs[kind] = img
        return img

    def px(img):
        a = np.array(img.pixels[:], dtype=np.float32).reshape(size, size, 4)[..., :3]
        return a[::-1]  # Blender stores bottom row first

    existing = {k: os.path.join(BAKEDIR, f"{A.name}_{k}.png") for k in ("color", "normal", "rough", "metal")}
    if reuse and all(os.path.exists(p) for p in existing.values()):
        paths = existing
        mats_used = mats
        me.uv_layers.remove(me.uv_layers["UVMap"])
        me.materials.clear()
        bm_ = bpy.data.materials.new(A.name + "_baked")
        me.materials.append(bm_)
        ob.name = A.name + "_baked"
        ob["tln_mat"] = "baked:" + A.name
        A.objs = [ob]
        A.meta["baked"] = {"size": size, "maps": {k: os.path.basename(v) for k, v in paths.items()}, "source_materials": mats_used, "reused": True}
        return [ob]
    sc.cycles.samples = 1
    target("albedo", False)
    bpy.ops.object.bake(type='DIFFUSE', pass_filter={'COLOR'})
    albedo = px(imgs["albedo"])
    target("rough", True)
    bpy.ops.object.bake(type='ROUGHNESS')
    rough = px(imgs["rough"])[..., 0]
    target("normal", True)
    bpy.ops.object.bake(type='NORMAL', normal_space='TANGENT')
    normal = px(imgs["normal"])
    sc.cycles.samples = ao_samples
    sc.world = sc.world or bpy.data.worlds.new("bakeworld")
    target("ao", True)
    bpy.ops.object.bake(type='AO')
    ao = px(imgs["ao"])[..., 0]
    # edge mask: Cycles bevel normal vs true normal, baked through an emission swap
    saved = []
    for m in me.materials:
        nt = m.node_tree
        out = next(n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL')
        old = out.inputs["Surface"].links[0].from_socket if out.inputs["Surface"].links else None
        bev = nt.nodes.new("ShaderNodeBevel"); bev.samples = 8; bev.inputs["Radius"].default_value = 0.06
        geo = nt.nodes.new("ShaderNodeNewGeometry")
        dot = nt.nodes.new("ShaderNodeVectorMath"); dot.operation = 'DOT_PRODUCT'
        em = nt.nodes.new("ShaderNodeEmission")
        nt.links.new(bev.outputs[0], dot.inputs[0]); nt.links.new(geo.outputs["Normal"], dot.inputs[1])
        nt.links.new(dot.outputs["Value"], em.inputs["Color"])
        nt.links.new(em.outputs[0], out.inputs["Surface"])
        saved.append((nt, out, old, (bev, geo, dot, em)))
    sc.cycles.samples = 16
    target("edge", True)
    bpy.ops.object.bake(type='EMIT')
    edge = np.clip((1.0 - px(imgs["edge"])[..., 0]) * 6.0, 0, 1)
    for nt, out, old, nodes in saved:
        if old:
            nt.links.new(old, out.inputs["Surface"])
        for n in nodes:
            nt.nodes.remove(n)
    # composite: AO darkens crevices, worn edges lighten and roughen
    occ = np.clip(ao, 0, 1) ** 0.9
    col = albedo * (0.38 + 0.62 * occ)[..., None]
    col = col + (np.array([0.62, 0.58, 0.52]) - col) * (edge * 0.2)[..., None]
    rough = np.clip(rough + edge * 0.06 + (1 - occ) * 0.05, 0, 1)
    metal = np.zeros_like(rough)
    if "bronze" in mats:
        metal = np.clip(1.0 - rough, 0, 1) * 0.0
    from PIL import Image

    def save(a, suffix, srgb):
        a = np.clip(a, 0, 1)
        if srgb:  # bake is linear; PNG colour maps are sRGB
            a = np.where(a <= 0.0031308, a * 12.92, 1.055 * np.power(a, 1 / 2.4) - 0.055)
        im = Image.fromarray((a * 255 + 0.5).astype(np.uint8))
        p = os.path.join(BAKEDIR, f"{A.name}_{suffix}.png")
        im.save(p)
        return p
    paths = {"color": save(col, "color", True), "normal": save(normal, "normal", False),
             "rough": save(rough, "rough", False), "metal": save(metal, "metal", False)}
    # final mesh: Atlas becomes the only UV channel, one material that shows the bake
    me.uv_layers.remove(me.uv_layers["UVMap"])
    me.materials.clear()
    bm_ = bpy.data.materials.new(A.name + "_baked")
    bm_.use_nodes = True
    nt = bm_.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    for k, inp, nc in (("color", "Base Color", False), ("rough", "Roughness", True)):
        t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(paths[k])
        if nc:
            t.image.colorspace_settings.name = "Non-Color"
        nt.links.new(t.outputs[0], bsdf.inputs[inp])
    t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(paths["normal"]); t.image.colorspace_settings.name = "Non-Color"
    nm = nt.nodes.new("ShaderNodeNormalMap"); nt.links.new(t.outputs[0], nm.inputs["Color"]); nt.links.new(nm.outputs[0], bsdf.inputs["Normal"])
    me.materials.append(bm_)
    ob.name = A.name + "_baked"
    ob["tln_mat"] = "baked:" + A.name
    A.objs = [ob]
    A.meta["baked"] = {"size": size, "maps": {k: os.path.basename(v) for k, v in paths.items()}, "source_materials": mats}
    return [ob]


# ============================================================================ scene / preview
_matcache = {}


def blender_mat(name):
    if name in _matcache:
        return _matcache[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs[0], out.inputs[0])

    def img(suffix, noncolor):
        p = os.path.join(TEX, f"{name}_{suffix}.png")
        if not os.path.exists(p):
            return None
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(p, check_existing=True)
        if noncolor:
            t.image.colorspace_settings.name = "Non-Color"
        return t
    c = img("color", False)
    if c:
        nt.links.new(c.outputs[0], bsdf.inputs["Base Color"])
    r = img("rough", True)
    if r:
        nt.links.new(r.outputs[0], bsdf.inputs["Roughness"])
    mt = img("metal", True)
    if mt:
        nt.links.new(mt.outputs[0], bsdf.inputs["Metallic"])
    nm = img("normal", True)
    if nm:
        nn = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(nm.outputs[0], nn.inputs["Color"])
        nt.links.new(nn.outputs[0], bsdf.inputs["Normal"])
    if name in ("foliage", "conifer") and c:
        nt.links.new(c.outputs["Alpha"], bsdf.inputs["Alpha"])
        try:
            m.surface_render_method = 'DITHERED'
        except Exception:
            pass
    if name == "paper":
        bsdf.inputs["Emission Color"].default_value = (1.0, 0.78, 0.5, 1)
        bsdf.inputs["Emission Strength"].default_value = 1.5
    _matcache[name] = m
    return m


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _matcache.clear()


def preview(name, objs, angle=(-35, 22), res=(1280, 720), samples=24, fog=True, cam_dist=1.0):
    """Cycles CPU still: warm low sun, sepia sky, ground plane."""
    sc = bpy.context.scene
    lo = Vector((1e9, 1e9, 1e9)); hi = -lo
    for o in objs:
        for v in o.data.vertices:
            w = o.matrix_world @ v.co
            lo = Vector(map(min, lo, w)); hi = Vector(map(max, hi, w))
    ctr = (lo + hi) / 2
    rad = (hi - lo).length / 2
    # ground
    gme = bpy.data.meshes.new("ground")
    gb = bmesh.new()
    bmesh.ops.create_grid(gb, x_segments=1, y_segments=1, size=rad * 6)
    uvl = gb.loops.layers.uv.new("UVMap")
    for f in gb.faces:
        for l in f.loops:
            l[uvl].uv = Vector((l.vert.co.x, l.vert.co.y)) / 6
    gb.to_mesh(gme)
    gb.free()
    gme.materials.append(blender_mat("stone_moss"))
    g = bpy.data.objects.new("ground", gme)
    g.location.z = lo.z - 0.01
    sc.collection.objects.link(g)
    # world
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.62, 0.52, 0.38, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    sc.world = w
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", 'SUN'))
    sun.data.energy = 3.2
    sun.data.color = (1.0, 0.82, 0.6)
    sun.data.angle = math.radians(4)
    sun.rotation_euler = (math.radians(58), 0, math.radians(-40))
    sc.collection.objects.link(sun)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.lens = 40
    az, el = math.radians(angle[0]), math.radians(angle[1])
    vfov = 2 * math.atan(36.0 * res[1] / res[0] / 2 / cam.data.lens)
    d = rad / math.tan(vfov / 2) * 1.05 * cam_dist
    cam.location = ctr + Vector((math.sin(az) * d * math.cos(el), -math.cos(az) * d * math.cos(el), math.sin(el) * d))
    look = (ctr - cam.location).normalized()
    cam.rotation_euler = look.to_track_quat('-Z', 'Y').to_euler()
    sc.collection.objects.link(cam)
    sc.camera = cam
    if fog:
        vol = bpy.data.materials.new("fog")
        vol.use_nodes = True
        nt = vol.node_tree
        nt.nodes.remove(nt.nodes["Principled BSDF"])
        pv = nt.nodes.new("ShaderNodeVolumePrincipled")
        pv.inputs["Color"].default_value = (0.85, 0.72, 0.52, 1)
        pv.inputs["Density"].default_value = 0.004
        nt.links.new(pv.outputs[0], nt.nodes["Material Output"].inputs["Volume"])
        w.node_tree.links.new(pv.outputs[0], w.node_tree.nodes["World Output"].inputs["Volume"]) if False else None
    sc.render.engine = 'CYCLES'
    sc.cycles.device = 'CPU'
    sc.cycles.samples = samples
    sc.cycles.use_denoising = True
    try:
        sc.cycles.denoiser = 'OPENIMAGEDENOISE'
    except Exception:
        pass
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.view_settings.view_transform = 'AgX'
    sc.view_settings.look = 'AgX - Medium High Contrast' if 'AgX - Medium High Contrast' in [i.name for i in []] else 'None'
    sc.render.filepath = os.path.join(PREV, name + ".png")
    bpy.ops.render.render(write_still=True)
    return sc.render.filepath
