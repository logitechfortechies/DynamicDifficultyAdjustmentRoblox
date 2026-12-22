"""build_all_cards.py - tarot card faces for the twenty older spells and the five yokai, drawn from the game's own models
(same gilded frame and helpers as build_unknown_cards.py; the five ??? cards stay as they are).
  blender.exe -b --factory-startup --python Tools\\build_all_cards.py [-- Kitsunebi Tengu ...]
  -> Assets\\Shop\\Spell_Cards\\SpellCard_<Id>.png (512x768)
"""
import sys, os, math, json, random, traceback
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Matrix, Vector
import build_spell_cards_blender as B
import build_unknown_cards as U
from build_unknown_cards import T, RX, RY, RZ, I

FX = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\SpellFX\tex"
FIRE, SMOKE = os.path.join(FX, "fx_fire_flip8.png"), os.path.join(FX, "fx_smoke_flip4.png")


def S(k):
    return Matrix.Scale(k, 4)


def groups(name):
    m = json.load(open(os.path.join(U.ROOT, "manifest", name + ".json"), encoding="utf-8"))
    g = {}
    for pn, p in m["parts"].items():
        b = pn.rsplit("_", 1)[0] if pn.rsplit("_", 1)[-1].isdigit() else pn
        g[b] = p["group"]
    U.GROUPS[name] = g
    return g


def put(name, poses=None, at=I):
    """the model; poses = { group: [matrix...] } or None for every piece at `at` (a matrix or a list of them)"""
    g = groups(name)
    ats = at if isinstance(at, list) else [at]
    return U.assemble(name, poses or {k: ats for k in g})


def flame(name, loc, size, cell, em, tint, rot=0):
    o = U.sprite(name, FIRE, loc, size, cell, em=1, tint=(255, 255, 255), rot=rot)
    nt = o.data.materials[0].node_tree
    tex = next(n for n in nt.nodes if n.type == "TEX_IMAGE")
    e = next(n for n in nt.nodes if n.type == "EMISSION")
    mix = next(n for n in nt.nodes if n.type == "MIX_SHADER")
    bw, ramp = nt.nodes.new("ShaderNodeRGBToBW"), nt.nodes.new("ShaderNodeValToRGB")
    c = B.srgb_to_lin(tint)
    el = ramp.color_ramp.elements
    el[0].position, el[0].color = 0.10, (c[0] * 0.18, c[1] * 0.05, c[2] * 0.10, 1)
    el[1].position, el[1].color = 1.0, tuple(v + (1 - v) * w for v, w in zip(c, (0.5, 0.42, 0.10) if c[0] > c[2] else (0.10, 0.42, 0.5))) + (1,)
    for pos, k in ((0.42, 0.45), (0.74, 1.0)):
        q = el.new(pos)
        q.color = tuple(min(1, v * k) for v in c) + (1,)
    al = nt.nodes.new("ShaderNodeMath"); al.operation = 'MULTIPLY'
    sm = nt.nodes.new("ShaderNodeMapRange"); sm.inputs["From Min"].default_value, sm.inputs["From Max"].default_value = 0.10, 0.45
    L = nt.links.new
    L(tex.outputs["Color"], bw.inputs[0]); L(bw.outputs[0], ramp.inputs[0]); L(ramp.outputs[0], e.inputs["Color"])
    L(bw.outputs[0], sm.inputs["Value"]); L(sm.outputs[0], al.inputs[0]); L(tex.outputs["Alpha"], al.inputs[1]); L(al.outputs[0], mix.inputs[0])
    e.inputs["Strength"].default_value = em
    return o


def fit(main, extra=(), c=(0, 0.7, 0), h=2.0, rot=(0, 0, 180), k=1.0):
    """frames `main`; `extra` pieces keep their place beside it and may run out of the picture"""
    root = B.fit_objects_to_window(main, target_center=c, target_height=h, rot_deg=rot)
    for o in extra:
        o.parent = root
    if k != 1.0:
        off = root.location - Vector(c)
        root.scale = root.scale * k
        root.location = Vector(c) + off * k
    bpy.context.view_layer.update()
    return root


def fire(n, z, tint, seed=1, w=0.72, big=(0.46, 0.8), small=(0.24, 0.42), em=1.7, front=0.1, back=1.7):
    r = random.Random(seed)
    for k in range(n):
        x = -w + 2 * w * k / max(1, n - 1)
        b = k % 2 == 0
        if not b and front is None:
            continue
        sz = r.uniform(*big) if b else r.uniform(*small)
        flame("Fire%d_%d" % (seed, k), (x + r.uniform(-0.04, 0.04), (back if b else front) + k * 0.004, z + sz * 0.36 + r.uniform(-0.05, 0.05)), sz,
              (r.randrange(8), r.randrange(2, 5), 8), em * 0.95, tint)


def flames(spots, tint, em=1.7, seed=3):
    r = random.Random(seed)
    for k, (x, y, z, sz, rot) in enumerate(spots):
        flame("Fl%d_%d" % (seed, k), (x, y + k * 0.004, z), sz, (r.randrange(8), r.randrange(2, 5), 8), em * 0.95, tint, rot)


def smoke(spots, tint, em=0.35, seed=5):
    r = random.Random(seed)
    for k, (x, y, z, sz) in enumerate(spots):
        U.sprite("Sm%d_%d" % (seed, k), SMOKE, (x, y, z), sz, (r.randrange(4), r.randrange(4), 4), em=em, tint=tint, rot=r.uniform(0, 360))


def one(name, x, z, sz, y=1.6, tint=(255, 255, 255), em=1.0, rot=0):
    U.sprite(name + str(x) + str(z), os.path.join(FX, name + ".png"), (x, y, z), sz, (0, 0, 1), em=em, tint=tint, rot=rot)


def lights(key, rim, top, k=1.0):
    B.add_card_lights([((-1.5, -2.6, 1.6), (0, 0.7, 0.1), key, 160 * k, 1.4), ((1.8, -1.8, -0.5), (0, 0.7, 0), rim, 95 * k, 1.4), ((0, 2.2, 1.5), (0, 0.8, 0.3), top, 110 * k, 1.2)])


C = {}


def card(sky, accent):
    def deco(f):
        def run():
            id_ = f.__name__
            sc = B.build_tarot_card_studio(id_, *sky, accent)
            f()
            U.finish(sc, id_)
        C[f.__name__] = run
        return f
    return deco


# ------------------------------------------------------------------ FIRE
@card(((24, 40, 74), (12, 18, 36), (34, 54, 92)), (110, 196, 255))
def Kitsunebi():
    U.moon((150, 190, 226), z=0.40, R=0.56, em=0.5)
    o = put("SK_Kitsunebi")
    B.fit_objects_to_window(o, target_center=(0, 0.6, 0.05), target_height=1.75, rot_deg=(-4, 0, 196))
    fire(16, -1.30, (40, 120, 255), seed=2, w=0.70, big=(0.6, 0.95), small=(0.36, 0.55))
    flames([(-0.55, 1.5, 0.2, 0.5, 20), (0.55, 1.5, 0.3, 0.5, -20), (-0.42, 1.6, 0.75, 0.42, 25), (0.40, 1.6, 0.8, 0.42, -22)], (40, 120, 255), em=1.4)
    lights((236, 242, 255), (110, 186, 255), (150, 210, 255))


@card(((28, 44, 66), (12, 18, 30), (40, 60, 84)), (150, 210, 255))
def Onibi():
    U.halo((150, 176, 196), z=0.30, R=0.60)
    o = put("SK_Onibi")
    x = put("SK_Onibi", at=[T(-1.5, 1.5, 2.6) @ RY(24) @ S(0.5), T(1.45, 1.9, 2.8) @ RY(-30) @ S(0.44)])
    fit(o, x, (0, 0.7, -0.06), 1.62, (-6, 0, 190))
    fire(14, -1.30, (70, 150, 235), seed=4, w=0.70, big=(0.5, 0.8), small=(0.34, 0.5))
    flames([(0.0, 1.35, 0.10, 1.5, 0), (-0.52, 1.5, 0.62, 0.5, 0), (0.52, 1.5, 0.72, 0.46, 0)], (70, 150, 235), em=1.1)
    lights((226, 238, 255), (140, 200, 255), (180, 216, 255))


@card(((82, 34, 14), (30, 12, 8), (98, 42, 18)), (255, 128, 48))
def Kagutsuchi():
    U.moon((226, 120, 46), z=0.46, R=0.58, em=0.55)
    o = put("SK_Kagutsuchi")
    fit(o, (), (0, 0.6, 0.32), 1.6, (14, 0, 208), 1.14)
    flames([(0.04 + 0.1 * (k % 3 - 1), -0.1 + 0.03 * k, -0.28 - 0.13 * k, 0.34 + 0.10 * k, 180 + (k % 3 - 1) * 14) for k in range(8)], (255, 92, 16), em=1.9)
    fire(16, -1.32, (255, 84, 14), seed=6, w=0.70, big=(0.55, 0.9), small=(0.36, 0.5))
    lights((255, 230, 206), (255, 128, 52), (255, 170, 90), 1.25)


# ------------------------------------------------------------------ WOOD
@card(((40, 52, 34), (18, 24, 18), (54, 66, 42)), (120, 200, 92))
def Ibara():
    U.moon((150, 40, 36), z=0.42, R=0.58, em=0.5)
    o = put("SK_Ibara")
    x = put("SK_Ibara", at=[T(-2.7, 0, 2.6) @ RY(70) @ S(0.85), T(2.8, 0, 2.4) @ RY(160) @ S(0.8), T(-1.9, 0, -2.0) @ RY(220) @ S(0.55), T(2.2, 0, -1.7) @ RY(300) @ S(0.5)])
    fit(o, x, (0, 0.7, -0.22), 1.6, (-10, 0, 190))
    one("fx_petal", -0.45, 0.62, 0.12, 0.1, (170, 30, 34), 0.9, 30)
    one("fx_petal", 0.38, 0.30, 0.10, 0.1, (170, 30, 34), 0.9, 110)
    one("fx_petal", 0.10, 0.92, 0.09, 0.1, (170, 30, 34), 0.9, 200)
    lights((255, 240, 220), (196, 96, 70), (170, 210, 140), 1.2)


@card(((46, 66, 44), (20, 30, 22), (62, 82, 54)), (150, 220, 120))
def Kodama():
    U.halo((196, 200, 128), z=0.42, R=0.60)
    o = put("SK_Kodama")
    fit(o, (), (0, 0.7, -0.16), 1.7, (-7, 0, 192), 1.12)
    r = random.Random(4)
    for k in range(16):
        one("fx_leaf", r.uniform(-0.6, 0.6), r.uniform(-1.0, 1.05), r.uniform(0.07, 0.13), 0.05 if k % 2 else 1.4, (140, 186, 86), 0.8, r.uniform(0, 360))
    lights((255, 248, 226), (190, 220, 140), (220, 236, 170))


# ------------------------------------------------------------------ EARTH
@card(((74, 58, 34), (28, 22, 16), (92, 72, 42)), (255, 214, 140))
def Kekkai():
    U.moon((226, 196, 136), z=0.52, R=0.50, em=0.5)
    o = put("SK_Shimenawa", at=[RY(45 * k + 22.5) for k in range(8)])
    o += put("SK_Ofuda", at=[T(0, 6.6, 0) @ S(5.0)] + [T(math.sin(a) * 6.2, 3.4, math.cos(a) * 6.2) @ RY(math.degrees(a)) @ S(1.7) for a in (0.9, 2.2, 4.0, 5.4)])
    fit(o, (), (0, 0.9, -0.08), 1.7, (-26, 0, 180), 1.12)
    one("fx_seal_onmyo", 0, -0.02, 1.15, 2.0, (255, 214, 140), 0.45)
    lights((255, 244, 220), (255, 206, 130), (255, 230, 180))


@card(((60, 58, 54), (24, 22, 22), (78, 74, 66)), (200, 190, 170))
def Ishigaki():
    U.moon((196, 186, 166), z=0.52, R=0.50, em=0.45)
    o = put("SK_Ishigaki")
    fit(o, (), (0, 0.7, -0.34), 1.3, (-9, 0, 208), 1.2)
    smoke([(-0.5, 0.2, -0.78, 0.6), (0.0, 0.15, -0.84, 0.7), (0.5, 0.2, -0.78, 0.6), (-0.25, 1.4, -0.4, 0.8), (0.4, 1.4, -0.4, 0.8)], (170, 158, 138), 0.28)
    lights((255, 246, 228), (214, 190, 150), (236, 226, 200), 1.2)


@card(((66, 50, 34), (26, 20, 16), (84, 64, 42)), (210, 165, 110))
def Iwanami():
    U.moon((206, 160, 104), z=0.40, R=0.58, em=0.5)
    o = put("SK_Iwanami", at=S(1.25))
    x = put("SK_Iwanami", at=[T(-2.7, 0, 2.6) @ RY(80) @ S(1.15), T(2.8, 0, 2.2) @ RY(200) @ S(1.05), T(-1.6, 0, -2.6) @ RY(130) @ S(0.62), T(2.0, 0, -2.4) @ RY(250) @ S(0.55)])
    fit(o, x, (0, 0.7, -0.16), 1.55, (-8, 0, 186), 1.1)
    smoke([(-0.5, 0.1, -0.86, 0.7), (0.05, 0.05, -0.92, 0.8), (0.52, 0.1, -0.84, 0.7)], (150, 128, 100), 0.3)
    lights((255, 240, 214), (232, 170, 100), (240, 206, 150), 1.25)


# ------------------------------------------------------------------ WATER
@card(((50, 68, 80), (20, 28, 36), (68, 88, 100)), (135, 206, 235))
def Kiri():
    U.halo((170, 190, 196), z=0.42, R=0.60)
    o = put("SK_Kiri")
    B.fit_objects_to_window(o, target_center=(0, 0.7, -0.28), target_height=1.5, rot_deg=(-7, 0, 200))
    smoke([(0.0, 1.2, 0.60, 0.8), (-0.3, 1.3, 0.82, 0.9), (0.32, 1.3, 0.92, 0.9), (0.02, 1.35, 1.12, 1.0), (-0.45, 0.12, -0.92, 0.7), (0.45, 0.12, -0.92, 0.7), (0.0, 0.1, -0.98, 0.8)], (206, 224, 232), 0.42)
    lights((240, 248, 255), (140, 196, 226), (200, 226, 240))


@card(((34, 62, 84), (14, 24, 36), (48, 82, 106)), (120, 224, 255))
def Hisame():
    U.moon((170, 206, 226), z=0.46, R=0.54, em=0.45)
    down = RX(180)
    P = [T(0, 0, 0) @ down @ S(1.5), T(-2.5, 3.6, 2.2) @ RZ(8) @ down @ RY(60) @ S(0.9), T(2.5, 2.6, 2.4) @ RZ(-7) @ down @ RY(140) @ S(0.95), T(-1.9, -4.4, 1.2) @ RZ(5) @ down @ RY(200) @ S(0.62), T(2.1, -4.8, 1.0) @ RZ(-4) @ down @ RY(20) @ S(0.58)]
    o = put("SK_Hisame", at=P)
    B.fit_objects_to_window(o, target_center=(0, 0.7, 0.0), target_height=2.15, rot_deg=(4, 0, 180))
    for x, z, h in ((-0.5, 0.2, 0.9), (0.48, 0.4, 1.0), (-0.12, -0.7, 0.7), (0.3, -0.5, 0.8)):
        one("fx_ice_shard", x, z, 0.16, 0.1, (190, 232, 250), 0.6, 180 + x * 20)
    lights((236, 248, 255), (110, 200, 240), (190, 232, 255), 1.15)


@card(((28, 66, 68), (12, 28, 32), (40, 86, 88)), (95, 230, 220))
def Suikyo():
    U.halo((170, 200, 186), z=0.42, R=0.60)
    o = put("SK_Suikyo")
    fit(o, (), (0, 0.7, -0.14), 1.5, (-22, 0, 188), 1.15)
    lights((244, 252, 250), (96, 206, 200), (190, 236, 230), 1.2)


@card(((22, 58, 76), (10, 22, 32), (32, 78, 98)), (68, 178, 255))
def Mizuchi():
    U.moon((160, 206, 214), z=0.42, R=0.58, em=0.5)
    o = put("SK_Mizuchi")
    B.fit_objects_to_window(o, target_center=(0, 0.7, -0.04), target_height=2.1, rot_deg=(-6, 0, 206))
    smoke([(-0.48, 0.1, -0.86, 0.6), (0.0, 0.05, -0.94, 0.7), (0.5, 0.1, -0.84, 0.6)], (206, 230, 236), 0.4)
    lights((244, 250, 255), (90, 190, 220), (190, 230, 240), 1.2)


# ------------------------------------------------------------------ METAL
@card(((58, 62, 70), (22, 24, 30), (76, 82, 92)), (210, 220, 235))
def Yaiba():
    U.moon((186, 194, 206), z=0.34, R=0.60, em=0.45)
    P = [RZ(0) @ RY(0) @ T(0, 0, 0) @ RZ(-17 * k) @ RX(90) @ T(0, 0, -4.4) for k in range(-2, 3)]
    o = put("SK_Yaiba", at=P)
    fit(o, (), (0, 0.6, 0.02), 1.75, (-6, 0, 180), 1.12)
    one("fx_seal_onmyo", 0, -0.62, 0.9, 1.9, (210, 220, 235), 0.35)
    lights((250, 252, 255), (200, 214, 236), (236, 240, 250), 1.25)


@card(((40, 58, 74), (16, 22, 32), (54, 78, 98)), (140, 228, 255))
def Inazuma():
    U.halo((196, 176, 112), z=0.30, R=0.62)
    one("fx_lightning_a", -0.34, 0.45, 1.5, 1.7, (190, 230, 250), 1.5, 8)
    one("fx_lightning_b", 0.36, 0.40, 1.5, 1.7, (190, 230, 250), 1.5, -8)
    o = put("SK_Inazuma")
    B.fit_objects_to_window(o, target_center=(0, 0.6, -0.12), target_height=1.9, rot_deg=(-6, 0, 186))
    lights((250, 250, 244), (130, 206, 240), (220, 240, 250), 1.2)


@card(((66, 56, 38), (26, 22, 18), (84, 72, 48)), (224, 188, 108))
def Kanashibari():
    U.moon((196, 160, 96), z=0.42, R=0.58, em=0.45)
    g = groups("SK_Kanashibari")
    P = {k: [I] for k in g if k != "Run"}
    # runs of chain hauled tight into the four corners
    o = put("SK_Kanashibari", P)
    x = put("SK_Kanashibari", {"Run": [T(0, 2.3, 0.3) @ RY(a) @ RX(p) @ S(0.8) for a, p in ((90, 34), (-90, 34), (84, 62), (-84, 62), (96, 6), (-96, 6), (100, -24), (-100, -24))]})
    fit(o, x, (0, 0.7, -0.12), 1.45, (-7, 0, 186))
    lights((255, 246, 226), (226, 176, 96), (250, 222, 160), 1.25)


@card(((72, 58, 28), (28, 22, 14), (92, 74, 36)), (245, 218, 130))
def Futsunushi():
    U.halo((236, 204, 120), z=0.40, R=0.62)
    U.moon((226, 196, 120), z=0.40, R=0.44, em=0.5)
    o = put("SK_Futsunushi")
    B.fit_objects_to_window(o, target_center=(0, 0.7, -0.04), target_height=2.2, rot_deg=(-6, 0, 204))
    lights((255, 248, 226), (246, 200, 100), (255, 232, 170), 1.25)


# ------------------------------------------------------------------ FORBIDDEN
@card(((48, 26, 62), (18, 10, 26), (64, 36, 82)), (204, 88, 255))
def YomiBaku():
    U.moon((112, 62, 140), z=0.44, R=0.58, em=0.55)
    o = put("SK_YomiBaku")
    B.fit_objects_to_window(o, target_center=(0, 0.7, -0.12), target_height=1.7, rot_deg=(-10, 0, 194))
    smoke([(-0.5, 0.1, -0.86, 0.7), (0.0, 0.05, -0.92, 0.8), (0.5, 0.1, -0.86, 0.7), (-0.3, 1.5, 0.3, 0.9), (0.35, 1.5, 0.2, 0.9)], (92, 58, 112), 0.4)
    lights((250, 238, 255), (176, 90, 220), (206, 150, 236), 1.25)


@card(((70, 20, 30), (26, 10, 16), (88, 28, 38)), (232, 74, 104))
def Shikigami():
    U.moon((186, 40, 52), z=0.36, R=0.62, em=0.55)
    o = put("SK_Shikigami", at=RX(34))
    x = put("SK_Shikigami", at=[T(-2.4, 5.6, 4) @ RY(28) @ RZ(18) @ RX(30) @ S(0.5), T(2.7, 7.0, 5) @ RY(-24) @ RZ(-16) @ RX(24) @ S(0.42)])
    fit(o, x, (0, 0.6, -0.34), 1.5, (0, 0, 196), 1.14)
    r = random.Random(7)
    for k in range(9):
        one("fx_feather", r.uniform(-0.6, 0.6), r.uniform(-1.05, 0.6), r.uniform(0.12, 0.2), 0.05 if k % 2 else 1.4, (40, 26, 34), 0.5, r.uniform(0, 360))
    lights((255, 240, 236), (232, 80, 90), (246, 160, 160), 1.3)


@card(((84, 62, 20), (32, 22, 10), (106, 78, 26)), (255, 214, 72))
def Amaterasu():
    U.halo((255, 212, 96), z=0.30, R=0.66)
    o = put("SK_Amaterasu")
    B.fit_objects_to_window(o, target_center=(0, 0.6, 0.28), target_height=1.42, rot_deg=(0, 0, 196))
    fire(18, -1.32, (255, 128, 20), seed=9, w=0.70, big=(0.66, 1.05), small=(0.4, 0.6))
    lights((255, 248, 224), (255, 180, 80), (255, 224, 150), 1.3)


@card(((62, 16, 36), (22, 8, 16), (80, 24, 46)), (238, 42, 102))
def Tsukuyomi():
    U.moon((150, 26, 50), z=0.10, R=0.66, em=0.5)
    o = put("SK_Tsukuyomi")
    B.fit_objects_to_window(o, target_center=(0, 0.6, 0.08), target_height=1.5, rot_deg=(-22, 0, 190))
    one("fx_seal_forbidden", 0, -0.72, 0.8, 1.9, (238, 60, 102), 0.5)
    lights((255, 236, 236), (236, 60, 100), (250, 150, 170), 1.3)


# ------------------------------------------------------------------ YOKAI AND SACRED BEASTS
@card(((56, 62, 40), (24, 26, 18), (74, 82, 52)), (164, 190, 120))
def Tengu():
    U.moon((196, 190, 140), z=0.46, R=0.56, em=0.45)
    o = put("SK_Tengu", {"Mask": [T(0.2, 0.8, -3.4) @ RY(-38) @ S(1.55)], "Fan": [T(0.4, 1.6, 1.8) @ RZ(-10)]})
    fit(o, (), (0, 0.6, 0.0), 2.25, (-2, 0, 184), 1.04)
    r = random.Random(3)
    for k in range(12):
        one("fx_leaf", r.uniform(-0.62, 0.62), r.uniform(-1.05, 1.0), r.uniform(0.07, 0.12), 0.0, (150, 126, 58), 0.8, r.uniform(0, 360))
    lights((255, 244, 224), (214, 190, 120), (240, 226, 170), 1.2)


@card(((64, 58, 40), (24, 22, 18), (82, 74, 50)), (206, 172, 108))
def Bonsho():
    U.halo((206, 172, 108), z=0.44, R=0.60)
    o = put("SK_Bonsho", {"Bell": [RY(180)]})
    x = put("SK_Bonsho", {"Striker": [T(-8.3, 1.8, 0.6) @ RY(90)]})
    fit(o, x, (0.10, 0.7, 0.0), 1.95, (-5, 0, 180))
    one("fx_shock_ring", 0, -0.86, 1.5, 1.6, (206, 172, 108), 0.5)
    lights((255, 246, 224), (222, 176, 100), (246, 222, 166), 1.25)


@card(((58, 48, 36), (22, 18, 14), (76, 62, 46)), (176, 140, 104))
def Tsuchigumo():
    U.moon((186, 156, 116), z=0.42, R=0.60, em=0.5)
    b = T(0, 2.6, 0.4) @ RX(16)
    skull = b @ T(0, 1.45, -2.35) @ RX(-6)
    P = {"Body": [b @ T(0, -0.55, 0)], "Skull": [skull], "Jaw": [skull @ RX(-22)], "LegUpper": [], "LegLower": []}

    def look(p, q, up):
        z = (p - q).normalized()
        x = up.cross(z).normalized()
        y = z.cross(x)
        return Matrix(((x.x, y.x, z.x, p.x), (x.y, y.y, z.y, p.y), (x.z, y.z, z.z, p.z), (0, 0, 0, 1)))
    # Roblox-space matrices -> Blender-space (same axes swap as T / RX / RY)
    K = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
    br = K.inverted() @ b @ K
    for k, (deg, r) in enumerate(((26, 6.6), (58, 6.8), (104, 6.8), (146, 7.4))):
        for side in (-1, 1):
            a = math.radians(deg)
            j = br @ Vector((side * 1.02, 1.05, -1.25 + k * 0.55))
            tip = Vector((side * math.sin(a) * r, 0.05, -math.cos(a) * r))
            if k == 0:
                tip = Vector((side * 3.0, 9.4 if side == 1 else 7.6, -4.2))  # the front pair is raised to stab
            d = tip - j
            L1, L2, dist = 4.6, 6.45, min(d.length, 11)
            u = d.normalized()
            al = (L1 * L1 - L2 * L2 + dist * dist) / (2 * dist)
            pole = Vector((side * 0.5, 1, 0))
            pole = (pole - u * pole.dot(u)).normalized()
            kn = j + u * al + pole * math.sqrt(max(0, L1 * L1 - al * al))
            P["LegUpper"].append(K @ look(j, kn, Vector((0, 1, 0))) @ K.inverted())
            P["LegLower"].append(K @ look(kn, j + u * dist, Vector((kn.x, 0.01, kn.z)).normalized()) @ K.inverted())
    o = put("SK_Tsuchigumo", P)
    x = put("SK_Cocoon", at=[T(-3.9, -4.6, -4.4) @ RY(30) @ S(0.62), T(3.7, -5.0, -4.2) @ RY(200) @ S(0.66), T(0.2, -5.6, -5.0) @ RY(120) @ S(0.56)])
    fit(o, x, (0, 0.7, 0.12), 2.0, (-8, 0, 186), 1.14)
    smoke([(-0.5, 0.1, -0.9, 0.6), (0.0, 0.05, -0.96, 0.7), (0.5, 0.1, -0.9, 0.6)], (140, 118, 92), 0.3)
    lights((255, 242, 222), (220, 160, 100), (240, 206, 156), 1.4)


@card(((86, 34, 18), (32, 12, 10), (106, 44, 24)), (255, 96, 44))
def Suzaku():
    U.moon((236, 140, 60), z=0.40, R=0.58, em=0.55)
    b = RX(58)
    o = put("SK_Suzaku", {"Body": [b], "WingR": [b @ T(0.75, 0.42, -0.65) @ RZ(20) @ RY(18)], "WingL": [b @ T(-0.75, 0.42, -0.65) @ RZ(-20) @ RY(-18)], "Tail": [b @ T(0, 0.05, 1.55) @ RX(4)]})
    fit(o, (), (0, 0.6, 0.08), 2.1, (0, 0, 10), 1.12)
    fire(18, -1.32, (255, 80, 16), seed=12, w=0.70, big=(0.66, 1.1), small=(0.4, 0.6))
    lights((255, 238, 220), (255, 130, 60), (255, 190, 110), 1.3)


@card(((52, 16, 22), (18, 8, 12), (68, 24, 30)), (198, 44, 58))
def Kuchisake():
    U.moon((150, 26, 34), z=0.50, R=0.54, em=0.5)
    o = put("SK_Kuchisake", {"Face": [T(0, 6.6, -1.6) @ RX(-3) @ RZ(6) @ S(1.9)], "BladeR": [T(0, 0, 0.5) @ RZ(-22)], "BladeL": [T(0, 0, 0.25) @ RZ(22)]})
    B.fit_objects_to_window(o, target_center=(0, 0.6, 0.0), target_height=2.25, rot_deg=(0, 0, 182))
    smoke([(-0.5, 0.05, -1.0, 0.6), (0.0, 0.05, -1.04, 0.7), (0.5, 0.05, -1.0, 0.6)], (50, 22, 28), 0.5)
    lights((255, 238, 232), (214, 50, 60), (236, 130, 130), 1.3)


if __name__ == "__main__":
    want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(C)
    for n in want:
        U.MATS.clear()
        try:
            C[n]()
        except Exception:
            print("CARD_FAILED", n)
            traceback.print_exc()
    print("ALL_CARDS_DONE", flush=True)
