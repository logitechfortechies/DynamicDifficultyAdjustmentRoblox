# casings.py: three spent cases (pistol, rifle, 12 gauge) and one loose rifle round, real lathe meshes with
# textures drawn from numbers (no bake). blender -b --factory-startup --python casings.py
import bpy, os, math, numpy as np
ROOT = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Impact_HQ"
SEG = 40
rng = np.random.default_rng(5)

def fbm(h, w, n, seed, oct=5):
    r = np.random.default_rng(seed); out = np.zeros((h, w)); a = 1; t = 0
    for o in range(oct):
        k = n * 2 ** o; g = r.random((k + 1, k + 1)); g[:, -1] = g[:, 0]
        y = np.linspace(0, k, h, endpoint=False); x = np.linspace(0, k, w, endpoint=False)
        yi, xi = y.astype(int), x.astype(int); fy, fx = (y - yi)[:, None], (x - xi)[None]
        fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
        v = (g[yi][:, xi] * (1 - fy) * (1 - fx) + g[yi + 1][:, xi] * fy * (1 - fx) + g[yi][:, xi + 1] * (1 - fy) * fx + g[yi + 1][:, xi + 1] * fy * fx)
        out += a * v; t += a; a *= .5
    return out / t

def save(name, arr):
    h, w = arr.shape[:2]
    if arr.ndim == 2: arr = np.repeat(arr[..., None], 3, 2)
    im = bpy.data.images.new(name, w, h, alpha=False)
    px = np.ones((h, w, 4), np.float32); px[..., :3] = np.clip(arr, 0, 1); im.pixels.foreach_set(px.ravel())
    im.filepath_raw = os.path.join(ROOT, name + ".png"); im.file_format = "PNG"; im.save()

def lathe(name, prof):
    # prof: (radius, z, v) from the outside mouth down round the base and up the inside
    V, F, UV = [], [], []
    for (r, z, v) in prof:
        for s in range(SEG):
            a = s / SEG * 2 * math.pi; V.append((r * math.cos(a), z, r * math.sin(a)))
    n = len(prof)
    for i in range(n - 1):
        for s in range(SEG):
            t = (s + 1) % SEG; a, b, c, d = i * SEG + s, i * SEG + t, (i + 1) * SEG + t, (i + 1) * SEG + s
            F.append((a, b, c, d)); u0, u1 = s / SEG, (s + 1) / SEG; v0, v1 = prof[i][2], prof[i + 1][2]
            UV.append(((u0, v0), (u1, v0), (u1, v1), (u0, v1)))
    me = bpy.data.meshes.new(name); me.from_pydata(V, [], F); me.update()
    lay = me.uv_layers.new(name="UVMap"); k = 0
    for f in UV:
        for c in f: lay.data[k].uv = c; k += 1
    ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
    for p in me.polygons: p.use_smooth = True
    bpy.context.view_layer.objects.active = ob; ob.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.remove_doubles(threshold=1e-5)
    bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode="OBJECT")
    m = ob.modifiers.new("e", "EDGE_SPLIT"); m.split_angle = math.radians(38); bpy.ops.object.modifier_apply(modifier="e")
    ob.select_set(False); return ob

for o in list(bpy.data.objects): bpy.data.objects.remove(o)
def case(R, L, neck=None, head=.10, bullet=None):
    # y runs along the case, base at -L/2. v: outside 0.25..0.9, base 0..0.2, inside .92..1
    p = []; b = -L / 2; t = L / 2
    if bullet:
        for k in range(12):
            q = k / 11; r = neck * math.sin(q * math.pi / 2) ** .75 * .97; p.append((max(r, 1e-4), t + bullet * (1 - q), .93 + .06 * (1 - q)))
    else:
        p += [(R * .80 if not neck else neck * .82, b + L * .3, 1.0), (R * .84 if not neck else neck * .84, t - L * .02, .93), (R * .93 if not neck else neck * .93, t, .915)]
    if neck: p += [(neck, t, .90), (neck, t - L * .17, .80), (R * .955, t - L * .27, .72)]
    else: p += [(R * .985, t, .90)]
    p += [(R, b + L * (head + .09), .34), (R * .965, b + L * head, .32), (R * .84, b + L * (head - .01), .31), (R * .84, b + L * (head * .55), .29), (R * 1.0, b + L * (head * .48), .28), (R * 1.0, b + L * .012, .25), (R * .96, b, .235), (R * .43, b, .10), (R * .41, b + L * .010, .095), (R * .37, b + L * .004, .09), (R * .16, b + L * .004, .04), (R * .10, b + L * .02, .02), (1e-4, b + L * .022, .0)]
    return p
lathe("Casing_Pistol", case(.050, .19, head=.13))
lathe("Casing_Rifle", case(.052, .40, neck=.031, head=.07))
lathe("Round_Rifle", case(.052, .40, neck=.031, head=.07, bullet=.17))
R, L = .092, .56; b, t = -L / 2, L / 2
sh = [(R * .86, b + L * .3, 1.), (R * .87, t - .02, .93), (R * .90, t, .92), (R * .955, t - .004, .91)]
n = 26                                       # ribbed plastic hull
for k in range(n + 1): sh.append((R * (.965 + .012 * math.cos(k * math.pi)), t - .02 - (L * .74 - .02) * k / n, .90 - .46 * k / n))
sh += [(R * 1.0, b + L * .255, .43), (R * 1.0, b + L * .05, .29), (R * 1.13, b + L * .045, .28), (R * 1.13, b + .006, .25), (R * 1.08, b, .235), (R * .40, b, .10), (R * .38, b + .005, .095), (R * .34, b + .002, .09), (R * .13, b + .002, .04), (R * .08, b + .012, .02), (1e-4, b + .013, 0.)]
lathe("Casing_12ga", sh)

H = W = 512; v = (np.arange(H) + .5)[:, None] / H * np.ones((1, W)); u = np.ones((H, 1)) * (np.arange(W) + .5)[None] / W
def ss(a, b, x): q = np.clip((x - a) / (b - a), 0, 1); return q * q * (3 - 2 * q)
n1, n2 = fbm(H, W, 6, 1), fbm(H, W, 24, 2); scr = np.zeros((H, W))
for k in range(150):
    y0, x0, a, ln = rng.integers(0, H), rng.integers(0, W), rng.uniform(-.5, .5) + (1.57 if rng.random() < .3 else 0), rng.integers(20, 160)
    for s in range(ln): scr[int(y0 + s * math.sin(a)) % H, int(x0 + s * math.cos(a)) % W] = rng.uniform(.4, 1) if s % 40 else .8
def brass(tint):
    c = np.array(tint)[None, None] * (.62 + .5 * n1[..., None]); c = c * (1 - .22 * ss(.55, .8, n2)[..., None]); c = c + scr[..., None] * np.array([.16, .13, .07])
    soot = ss(.70, .95, v + (n1 - .5) * .22); c = c * (1 - .72 * soot[..., None]); inside = (v > .915)[..., None]; c = np.where(inside, c * .35, c)
    ring = np.exp(-((v - .30) / .012) ** 2)[..., None]; c = c * (1 - .55 * ring)
    prim = (v < .092)[..., None]; c = np.where(prim, np.array([.60, .56, .50]) * (.7 + .4 * n1[..., None]), c); c = c * (1 - .7 * ss(.045, .02, v)[..., None])
    rough = np.clip(.26 + .32 * n1 + .35 * soot - .1 * scr, 0, 1); metal = np.clip(1 - .55 * soot, 0, 1); return c, rough, metal
c, r, m = brass((.80, .58, .27)); save("casing_brass_c", c); save("casing_brass_r", r); save("casing_brass_m", m)
hull = ((v > .435) & (v < .915))[..., None]; red = np.array([.43, .035, .03]) * (.75 + .45 * n1[..., None]) + scr[..., None] * .10
pr = np.zeros((H, W))                        # worn white print band on the hull
band = ss(.60, .61, v) * ss(.70, .69, v); pr = band * ((np.sin(u * 2 * np.pi * 22) > .1) & (n2 > .42))
c2 = np.where(hull, red * (1 - .75 * pr[..., None]) + .62 * pr[..., None], c); c2 = np.where((v > .93)[..., None], .05, c2)
save("casing_12ga_c", c2); save("casing_12ga_r", np.where(hull[..., 0], .42 + .25 * n1, r)); save("casing_12ga_m", np.where(hull[..., 0] | (v > .91), 0, m))
for o in bpy.data.objects: o.select_set(True)
bpy.ops.export_scene.fbx(filepath=os.path.join(ROOT, "Casings.fbx"), use_selection=True, apply_scale_options="FBX_SCALE_ALL", object_types={"MESH"}, mesh_smooth_type="FACE", axis_forward="-Z", axis_up="Y")
print("UNK_BUILT casings", [(o.name, len(o.data.polygons), tuple(round(x, 3) for x in o.dimensions)) for o in bpy.data.objects])
# quick look
import mathutils
for k, o in enumerate(bpy.data.objects):
    o.location = (k * .3 - .4, 0, 0); o.rotation_euler = (.35, .2, .5)
    kind = "12ga" if "12" in o.name else "brass"; mt = bpy.data.materials.new(o.name); mt.use_nodes = True; bs = mt.node_tree.nodes["Principled BSDF"]
    for key, s in (("c", "Base Color"), ("r", "Roughness"), ("m", "Metallic")):
        tn = mt.node_tree.nodes.new("ShaderNodeTexImage"); tn.image = bpy.data.images.load(os.path.join(ROOT, f"casing_{kind}_{key}.png")); mt.node_tree.links.new(tn.outputs[0], bs.inputs[s])
        if key != "c": tn.image.colorspace_settings.name = "Non-Color"
    o.data.materials.append(mt)
sc = bpy.context.scene; cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); cam.location = (0, -2.2, .9); cam.rotation_euler = (math.radians(68), 0, 0); cam.data.lens = 70; sc.camera = cam
for loc, e in (((-2, -2, 3), 160), ((2, -1, 1.5), 60)):
    l = bpy.data.objects.new("l", bpy.data.lights.new("l", "AREA")); l.data.energy = e; l.data.size = 1.5; l.location = loc; l.rotation_euler = (-mathutils.Vector(loc)).to_track_quat("-Z", "Y").to_euler(); sc.collection.objects.link(l)
sc.world = sc.world or bpy.data.worlds.new("w"); sc.world.use_nodes = True; sc.world.node_tree.nodes["Background"].inputs[0].default_value = (.35, .37, .4, 1)
sc.render.engine = "CYCLES"; sc.cycles.samples = 24; sc.render.resolution_x, sc.render.resolution_y = 1000, 420; sc.render.filepath = os.path.join(ROOT, "_casings.png"); bpy.ops.render.render(write_still=True)
print("UNK_BUILT render done")
