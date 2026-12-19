# ward_tex.py - seamless weathered PBR texture sets for the Shimokawa Ward kit (Dec 18 2026)
#   blender -b --factory-startup -P ward_tex.py -- [set ...]       (default: every set)
# The ward kit meshes carry box-projected UVs at 1 UV unit = 8 studs (ward_kit.py, UVS = 1/8), so one
# 1024 px tile = 8 studs = 128 px per stud. Every pattern below is periodic on the tile (wrapped value noise,
# integer brick / tile / rib counts), so the maps repeat without seams.
# The audit (Dec 16): 12,436 ward MeshParts had plain Roblox materials and no decay - "a tidy town at night".
# These sets bake the decay in: rain streaks, damp stains, cracks, chipped paint, rust bleed, moss, grime.
# Colour maps are near-neutral so the part Color (each building's own hue) still tints them in Studio
# (MaterialVariant colour maps are multiplied by BasePart.Color).
# Outputs: Assets\Props\Ward\tex\<Set>_{color,normal,rough[,metal]}.png and a Blender preview render
# Assets\Props\Ward\tex\preview_<sets>.png (each set on a lit wall section, Cycles).
import os, sys, math, zlib, struct, time
import numpy as np

ROOT = r"C:\Users\ACER\Documents\TheLastNoobian"
OUT = os.path.join(ROOT, "Assets", "Props", "Ward", "tex")
os.makedirs(OUT, exist_ok=True)
R = 1024


# ------------------------------------------------------------------ periodic noise
def vnoise(cx, cy, seed):
    """value noise with cx x cy cells across the tile, wrapping at the edges"""
    g = np.random.default_rng(seed).random((cy, cx)).astype(np.float32)
    def axis(n):
        t = np.arange(R, dtype=np.float32) * n / R
        i0 = np.floor(t).astype(np.int64)
        f = t - i0
        return i0 % n, (i0 + 1) % n, f * f * (3 - 2 * f)
    x0, x1, sx = axis(cx)
    y0, y1, sy = axis(cy)
    a, b = g[np.ix_(y0, x0)], g[np.ix_(y0, x1)]
    c, d = g[np.ix_(y1, x0)], g[np.ix_(y1, x1)]
    top = a + (b - a) * sx[None, :]
    bot = c + (d - c) * sx[None, :]
    return top + (bot - top) * sy[:, None]


def fbm(cx, cy, octaves, seed, gain=0.5):
    s = np.zeros((R, R), np.float32); amp = 1.0; tot = 0.0
    for o in range(octaves):
        nx, ny = cx * 2 ** o, cy * 2 ** o
        if nx > R or ny > R: break
        s += vnoise(nx, ny, seed + 101 * o) * amp; tot += amp; amp *= gain
    return s / tot


def sat(x): return np.clip(x, 0.0, 1.0)
def band(x, lo, hi): return sat((x - lo) / (hi - lo))


def ridges(cx, oct, seed, width):
    """thin, jagged crack lines, only in some areas of the tile (rough high-gain noise, masked)"""
    r = 1.0 - np.abs(fbm(cx, cx, oct, seed, gain=0.68) * 2.0 - 1.0)
    lines = band(r, 1.0 - width, 1.0 - width * 0.3)
    return lines * band(fbm(3, 3, 3, seed + 9), 0.55, 0.70)


def streaks(cx, cy, seed, lo=0.55, hi=0.85):
    """vertical rain / rust runs: narrow across, long down the tile"""
    s = fbm(cx, cy, 4, seed)
    fade = fbm(4, 2, 3, seed + 7)
    return band(s, lo, hi) * band(fade, 0.35, 0.65)


def bond(nx, ny, mortar_px, seed, offset=0.5):
    """running bond: per-unit random value, mortar mask, distance-to-edge (px). ny must be even."""
    rows = (np.arange(R, dtype=np.float32) * ny / R)[:, None]
    cols = (np.arange(R, dtype=np.float32) * nx / R)[None, :]
    ri = np.floor(rows).astype(np.int64)
    cc = cols + (ri % 2) * offset
    ci = np.floor(cc).astype(np.int64) % nx
    fx = cc - np.floor(cc)
    fy = rows - ri
    d = np.minimum(np.minimum(fx, 1 - fx) * R / nx, np.minimum(fy, 1 - fy) * R / ny)
    mort = sat(1.0 - (d - mortar_px * 0.5) / 1.2)
    rnd = np.random.default_rng(seed).random((ny, nx)).astype(np.float32)
    val = rnd[np.broadcast_to(ri % ny, ci.shape), ci]
    return val, mort, d


def normal_from(h, strength):
    """OpenGL (green up) tangent-space normal map from a height field, wrapped"""
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * strength     # rows go down, v goes up
    n = np.stack([-dx, dy, np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n * 0.5 + 0.5


def write_png(path, arr):
    a = (np.clip(arr, 0, 1) * 255.0 + 0.5).astype(np.uint8)
    if a.ndim == 2: a = np.repeat(a[..., None], 3, -1)
    h, w, _ = a.shape
    raw = b"".join(b"\x00" + a[y].tobytes() for y in range(h))
    def chunk(t, d): return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b"")
    open(path, "wb").write(png)


def tint(lum, rgb): return lum[..., None] * np.array(rgb, np.float32)
def mixc(a, b, t): return a + (b - a) * t[..., None]


# ------------------------------------------------------------------ sets (colour values are display / sRGB)
def s_plaster(seed=11):
    base = fbm(6, 6, 6, seed); fine = fbm(96, 96, 3, seed + 1)
    st = streaks(120, 3, seed + 2); damp = band(fbm(3, 3, 5, seed + 3), 0.56, 0.80)
    crack = ridges(8, 7, seed + 4, 0.02)
    spall = band(fbm(16, 16, 4, seed + 5), 0.80, 0.84)                       # chipped-off patches
    lum = 0.86 + 0.05 * (base - 0.5) + 0.05 * (fine - 0.5) - 0.30 * st - 0.10 * damp - 0.40 * crack - 0.20 * spall
    col = tint(lum, (1.0, 0.985, 0.95))
    col = mixc(col, tint(lum, (0.88, 0.90, 0.82)), damp * 0.5)                # damp patches go green-grey
    h = 0.55 * fine + 0.35 * base - 1.2 * crack - 0.6 * spall
    rough = 0.88 + 0.06 * (fine - 0.5) - 0.12 * damp
    return col, normal_from(h, 6.0), rough, None


def s_concrete(seed=21):
    base = fbm(5, 5, 6, seed); fine = fbm(128, 128, 3, seed + 1)
    st = streaks(90, 3, seed + 2, 0.50, 0.80); damp = band(fbm(3, 3, 5, seed + 3), 0.55, 0.78)
    crack = ridges(8, 7, seed + 4, 0.02)
    y = np.arange(R)[:, None]; x = np.arange(R)[None, :]
    seam = np.maximum(band(3.0 - np.minimum(y % 256, 256 - y % 256), 0.0, 2.0) + 0 * x,
                      band(3.0 - np.minimum(x % 512, 512 - x % 512), 0.0, 2.0) + 0 * y)   # form-panel joints (2 x 4 studs)
    hx, hy = (x % 256) - 128, (y % 256) - 128
    tie = band(12.0 - np.sqrt(hx.astype(np.float32) ** 2 + hy.astype(np.float32) ** 2), 0.0, 3.0)   # tie holes every 2 studs
    lum = 0.66 + 0.06 * (base - 0.5) + 0.06 * (fine - 0.5) - 0.28 * st - 0.10 * damp - 0.35 * crack - 0.25 * seam - 0.40 * tie
    col = tint(lum, (1.0, 0.99, 0.97))
    col = mixc(col, tint(lum, (0.82, 0.86, 0.78)), damp * 0.5)
    h = 0.5 * fine + 0.3 * base - 1.0 * crack - 0.8 * seam - 1.5 * tie
    rough = 0.90 + 0.05 * (fine - 0.5)
    return col, normal_from(h, 6.0), rough, None


def s_tile(seed=31):
    # small glazed facade tiles (about 0.8 x 0.22 studs), running bond, grimy grout
    val, mort, d = bond(10, 36, 3.0, seed)
    fine = fbm(128, 128, 2, seed + 1); st = streaks(140, 3, seed + 2, 0.52, 0.82)
    chip = band(fbm(40, 40, 3, seed + 3), 0.83, 0.86) * (1 - mort)
    lum = (0.80 + 0.12 * (val - 0.5)) * (1 - mort) + 0.42 * mort
    lum = lum - 0.30 * st - 0.25 * chip + 0.03 * (fine - 0.5)
    col = tint(lum, (1.0, 0.98, 0.94))
    h = sat(d / 3.0) - 0.6 * chip + 0.05 * fine
    rough = (0.32 + 0.10 * val) * (1 - mort) + 0.92 * mort + 0.3 * st
    return col, normal_from(h, 3.0), sat(rough), None


def s_brick(seed=41):
    val, mort, d = bond(12, 32, 4.0, seed)
    fine = fbm(96, 96, 3, seed + 1); st = streaks(110, 3, seed + 2); moss = band(fbm(4, 4, 5, seed + 3), 0.62, 0.80)
    chip = band(fbm(30, 30, 3, seed + 4), 0.80, 0.84) * (1 - mort)
    lum = (0.78 + 0.22 * (val - 0.5) + 0.08 * (fine - 0.5)) * (1 - mort) + 0.55 * mort - 0.25 * st - 0.2 * chip
    col = tint(lum, (1.0, 0.95, 0.90))
    col = mixc(col, tint(lum, (0.70, 0.80, 0.55)), moss * mort * 0.8)
    h = sat(d / 4.0) * (0.85 + 0.15 * fine) - 0.5 * chip
    rough = 0.82 + 0.1 * mort
    return col, normal_from(h, 3.5), sat(rough + 0 * fine), None


def s_block(seed=51):
    # concrete block wall: 6 x 12 units per tile (1.33 x 0.67 studs)
    val, mort, d = bond(6, 12, 4.0, seed)
    fine = fbm(128, 128, 3, seed + 1); pores = band(fbm(256, 256, 1, seed + 2), 0.78, 0.86)
    st = streaks(80, 3, seed + 3, 0.5, 0.8); damp = band(fbm(3, 3, 5, seed + 4), 0.55, 0.78)
    lum = (0.66 + 0.07 * (val - 0.5) + 0.07 * (fine - 0.5)) * (1 - mort) + 0.52 * mort - 0.25 * pores - 0.3 * st - 0.2 * damp
    col = tint(lum, (1.0, 0.99, 0.96))
    h = sat(d / 5.0) + 0.3 * fine - 0.4 * pores
    rough = 0.92 + 0 * fine
    return col, normal_from(h, 4.0), sat(rough), None


def rust_col(lum): return tint(lum, (0.62, 0.32, 0.16))


def s_siding(seed=61):
    # corrugated steel siding (vertical ribs, 24 per tile), flaking paint, rust bleeding from the joints
    x = np.arange(R, dtype=np.float32)[None, :]
    y = np.arange(R, dtype=np.float32)[:, None]
    rib = 0.5 + 0.5 * np.cos(2 * math.pi * x * 24 / R) + 0 * y
    flake = band(fbm(14, 14, 5, seed), 0.64, 0.69)
    runs = streaks(150, 2, seed + 1, 0.48, 0.80)
    joint = band(4.0 - np.minimum(y % 512, 512 - y % 512), 0.0, 3.0) + 0 * x
    rust = sat(flake + runs * 0.8 + joint * 0.8)
    fine = fbm(128, 128, 2, seed + 2)
    paint = tint(0.80 + 0.05 * (fine - 0.5) - 0.12 * runs + 0 * x, (1.0, 0.99, 0.96))
    col = mixc(paint, rust_col(0.75 + 0.4 * (fine - 0.5) + 0 * x), rust)
    col *= (0.88 + 0.12 * rib)[..., None]
    h = rib * 1.0 + 0.05 * fine - 0.08 * flake
    rough = 0.55 + 0.35 * rust
    return col, normal_from(h, 14.0), sat(rough), sat(0.15 * (1 - rust))


def s_roof(seed=71):
    # corrugated roofing (ribs across the tile, 20 per tile), heavy rust, moss and dirt in the troughs
    x = np.arange(R, dtype=np.float32)[None, :]
    rib = 0.5 + 0.5 * np.cos(2 * math.pi * x * 20 / R) + 0 * np.arange(R)[:, None]
    fine = fbm(128, 128, 2, seed)
    rust = sat(band(fbm(10, 10, 5, seed + 1), 0.48, 0.62) + streaks(12, 60, seed + 2, 0.5, 0.8))
    moss = band(fbm(6, 6, 5, seed + 3), 0.58, 0.72) * (1 - rib) ** 1.5
    paint = tint(0.80 + 0.06 * (fine - 0.5) + 0 * x, (1.0, 1.0, 1.0))
    col = mixc(paint, rust_col(0.72 + 0.4 * (fine - 0.5)), rust * 0.85)
    col = mixc(col, tint(0.55 + 0 * fine, (0.55, 0.70, 0.35)), moss)
    col *= (0.85 + 0.15 * rib)[..., None]
    h = rib + 0.06 * fine + 0.25 * moss
    rough = 0.6 + 0.3 * rust + 0.2 * moss
    return col, normal_from(h, 12.0), sat(rough), sat(0.2 * (1 - rust) * (1 - moss))


def s_planks(seed=81):
    # weathered horizontal boards, 16 per tile (0.5 stud), long grain along U, butt joints, nails
    y = np.arange(R, dtype=np.float32)[:, None]
    x = np.arange(R, dtype=np.float32)[None, :]
    row = np.floor(y * 16 / R).astype(np.int64)
    rng = np.random.default_rng(seed)
    shade = rng.random(16).astype(np.float32)[row % 16]
    jx = (rng.random(16) * R).astype(np.float32)[row % 16]
    fy = y * 16 / R - row
    seam = band(3.0 - np.minimum(fy, 1 - fy) * R / 16, 0.0, 2.5) + 0 * x
    dj = np.abs(((x - jx + R / 2) % R) - R / 2)
    joint = band(3.0 - dj, 0.0, 2.0)
    grain = fbm(3, 96, 5, seed + 1)
    rot = band(fbm(8, 8, 5, seed + 2), 0.62, 0.78)
    nail = band(4.0 - np.sqrt((dj - 10.0) ** 2 + ((fy - 0.5) * R / 16) ** 2), 0.0, 1.5)
    lum = 0.66 + 0.16 * (shade - 0.5) + 0.22 * (grain - 0.5) - 0.45 * sat(seam + joint) - 0.25 * rot
    col = tint(lum, (1.0, 0.97, 0.92))
    col = mixc(col, tint(lum + 0 * x, (0.75, 0.42, 0.25)), nail * 0.9)         # rusty nail heads
    h = 0.6 * grain - 1.0 * sat(seam + joint) - 0.4 * rot + 0.3 * nail
    rough = 0.85 + 0.08 * rot
    return col, normal_from(h, 5.0), sat(rough + 0 * x), None


def s_metal(seed=91):
    # painted steel (frames, doors, rails, pipes, AC units, tanks): chipped paint, rust bleed, grime
    fine = fbm(96, 96, 3, seed)
    chip = band(fbm(18, 18, 5, seed + 1), 0.64, 0.68)
    scr = band(fbm(256, 8, 2, seed + 2), 0.80, 0.84)
    runs = streaks(130, 3, seed + 3, 0.52, 0.82)
    rust = sat(chip + 0.7 * runs)
    paint = tint(0.82 + 0.05 * (fine - 0.5) - 0.15 * scr, (1.0, 1.0, 0.98))
    col = mixc(paint, rust_col(0.75 + 0.35 * (fine - 0.5)), rust)
    h = 0.1 * fine - 0.4 * chip - 0.2 * scr
    rough = 0.48 + 0.4 * rust + 0.1 * scr
    return col, normal_from(h, 5.0), sat(rough), sat(0.25 * (1 - rust) + 0.5 * scr * (1 - rust))


def s_shutter(seed=101):
    # roller shutter: horizontal slats every 0.25 stud (32 per tile), rust in the folds, grime
    y = np.arange(R, dtype=np.float32)[:, None]
    x = np.arange(R, dtype=np.float32)[None, :]
    fy = (y * 32 / R) % 1.0
    slat = (0.5 - 0.5 * np.cos(2 * math.pi * fy)) + 0 * x
    fold = band(0.08 - np.minimum(fy, 1 - fy), 0.0, 0.06) + 0 * x
    fine = fbm(96, 96, 2, seed)
    runs = streaks(140, 3, seed + 1, 0.5, 0.8)
    rust = sat(fold * band(fbm(12, 12, 4, seed + 2), 0.45, 0.6) + 0.8 * runs)
    paint = tint(0.80 + 0.05 * (fine - 0.5) - 0.1 * fold, (1.0, 1.0, 1.0))
    col = mixc(paint, rust_col(0.7 + 0.3 * (fine - 0.5)), rust)
    h = slat * 1.0 + 0.04 * fine
    rough = 0.5 + 0.35 * rust
    return col, normal_from(h, 8.0), sat(rough), sat(0.35 * (1 - rust))


SETS = {"Plaster": s_plaster, "Concrete": s_concrete, "Tile": s_tile, "Brick": s_brick, "Block": s_block,
        "Siding": s_siding, "Roof": s_roof, "Planks": s_planks, "Metal": s_metal, "Shutter": s_shutter}


def preview(names, files):
    import bpy
    sc = bpy.context.scene
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    n = len(names)
    for i, nm in enumerate(names):
        me = bpy.data.meshes.new(nm)
        s = 4.0
        me.from_pydata([(-s, 0, 0), (s, 0, 0), (s, 0, 2 * s), (-s, 0, 2 * s)], [], [(0, 1, 2, 3)])
        me.uv_layers.new()
        for li, uv in zip(range(4), [(0, 0), (1, 0), (1, 1), (0, 1)]): me.uv_layers[0].data[li].uv = uv
        ob = bpy.data.objects.new(nm, me); sc.collection.objects.link(ob)
        ob.location = ((i - (n - 1) / 2) * 8.6, 0, 0)
        m = bpy.data.materials.new(nm); m.use_nodes = True
        N, L = m.node_tree.nodes, m.node_tree.links
        bs = N["Principled BSDF"]
        def tex(p, cs):
            t = N.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(p); t.image.colorspace_settings.name = cs; return t
        L.new(tex(files[nm]["color"], "sRGB").outputs[0], bs.inputs["Base Color"])
        L.new(tex(files[nm]["rough"], "Non-Color").outputs[0], bs.inputs["Roughness"])
        if "metal" in files[nm]: L.new(tex(files[nm]["metal"], "Non-Color").outputs[0], bs.inputs["Metallic"])
        nm_ = N.new("ShaderNodeNormalMap"); L.new(tex(files[nm]["normal"], "Non-Color").outputs[0], nm_.inputs["Color"])
        L.new(nm_.outputs[0], bs.inputs["Normal"])
        ob.data.materials.append(m)
    cam_d = bpy.data.cameras.new("C"); cam_d.type = 'ORTHO'; cam_d.ortho_scale = n * 8.6 + 1
    cam = bpy.data.objects.new("C", cam_d); sc.collection.objects.link(cam)
    cam.location = (0, -30, 4); cam.rotation_euler = (math.radians(90), 0, 0); sc.camera = cam
    sun = bpy.data.lights.new("S", 'SUN'); sun.energy = 3.5
    so = bpy.data.objects.new("S", sun); sc.collection.objects.link(so); so.rotation_euler = (math.radians(65), math.radians(-35), math.radians(-20))
    sc.world = bpy.data.worlds.new("W"); sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.25, 0.27, 0.3, 1)
    sc.render.engine = 'CYCLES'; sc.cycles.samples = 24; sc.cycles.use_denoising = True
    try:
        prefs = bpy.context.preferences.addons['cycles'].preferences
        prefs.compute_device_type = 'OPTIX'; prefs.get_devices()
        for d in prefs.devices: d.use = (d.type == 'OPTIX')
        sc.cycles.device = 'GPU'
    except Exception: pass
    sc.render.resolution_x = 300 * n; sc.render.resolution_y = 330
    p = os.path.join(OUT, "preview_" + "_".join(names) + ".png")
    sc.render.filepath = p
    bpy.ops.render.render(write_still=True)
    return p


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    names = argv or list(SETS)
    files = {}
    t0 = time.time()
    for nm in names:
        col, nrm, rough, metal = SETS[nm]()
        f = {}
        for key, arr in (("color", col), ("normal", nrm), ("rough", rough), ("metal", metal)):
            if arr is None: continue
            p = os.path.join(OUT, "TLNWard_%s_%s.png" % (nm, key)); write_png(p, arr); f[key] = p
        files[nm] = f
        print("WARDTEX", nm, "ok", round(time.time() - t0, 1))
    try:
        print("WARDTEX preview", preview(names, files))
    except Exception as e:
        print("WARDTEX preview failed", e)
