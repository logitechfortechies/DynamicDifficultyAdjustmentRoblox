# spell_mats_v2.py - realistic procedural materials for the HQ spell kit (Dec 19 2026, v2)
# Replaces hq_spell_lib.make_pbr_material for the procedural presets with surface-specific shaders:
# stone (crystal speckle, strata, cracks, dirt), wood (grain, bark furrows, char), metal (hammer dents, scratches,
# patina/rust/lacquer in crevices, worn edges, a real metal MASK), fibre (rope / silk / washi), organic (moss, bone,
# leaf), crystal/liquid (ice fractures, water ripples, jade scales, obsidian). Every material exposes a node named
# METAL_VAL (its metallic value / mask) so the bake can write a proper metalness map, not a constant.
# Albedo is kept in a believable range and metals are less dark, so they still read in the Ward at night.
import bpy, math
import hq_spell_lib as H

_ORIG = H.make_pbr_material


def _in(node, name):
    for s in node.inputs:
        if s.name == name and s.enabled:
            return s
    return node.inputs[name]


def _out(node, name):
    for s in node.outputs:
        if s.name == name and s.enabled:
            return s
    return node.outputs[name]


class G:
    """tiny node-graph helper"""
    def __init__(self, mat):
        self.nt = mat.node_tree
        self.N, self.L = self.nt.nodes, self.nt.links
        self.tc = self.N.new("ShaderNodeTexCoord")
        self.geo = self.N.new("ShaderNodeNewGeometry")
        self.obj = self.tc.outputs["Object"]

    def link(self, a, b):
        self.L.new(a, b)

    def val(self, v):
        n = self.N.new("ShaderNodeValue"); n.outputs[0].default_value = v
        return n.outputs[0]

    def rgb(self, c):
        n = self.N.new("ShaderNodeRGB"); n.outputs[0].default_value = (c[0], c[1], c[2], 1.0)
        return n.outputs[0]

    def mapping(self, scale=(1, 1, 1), rot=(0, 0, 0), loc=(0, 0, 0), vec=None):
        m = self.N.new("ShaderNodeMapping")
        m.inputs["Scale"].default_value = scale
        m.inputs["Rotation"].default_value = rot
        m.inputs["Location"].default_value = loc
        self.link(vec or self.obj, m.inputs["Vector"])
        return m.outputs["Vector"]

    def noise(self, scale, detail=6.0, rough=0.6, dist=0.0, vec=None, ntype='FBM', lac=2.0, out="Fac"):
        n = self.N.new("ShaderNodeTexNoise")
        try:
            n.noise_type = ntype
        except Exception:
            pass
        n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = detail
        n.inputs["Roughness"].default_value = rough
        n.inputs["Distortion"].default_value = dist
        try:
            n.inputs["Lacunarity"].default_value = lac
        except Exception:
            pass
        self.link(vec or self.obj, n.inputs["Vector"])
        return n.outputs[out]

    def voronoi(self, scale, feature='F1', vec=None, rand=1.0, out="Distance", smooth=0.0):
        v = self.N.new("ShaderNodeTexVoronoi")
        v.feature = feature
        v.inputs["Scale"].default_value = scale
        try:
            v.inputs["Randomness"].default_value = rand
        except Exception:
            pass
        if feature == 'SMOOTH_F1':
            try:
                v.inputs["Smoothness"].default_value = smooth
            except Exception:
                pass
        self.link(vec or self.obj, v.inputs["Vector"])
        return v.outputs[out]

    def wave(self, scale, dist=6.0, detail=4.0, vec=None, kind='BANDS', direction='Z', profile='SIN'):
        w = self.N.new("ShaderNodeTexWave")
        w.wave_type = kind
        try:
            if kind == 'BANDS':
                w.bands_direction = direction
            else:
                w.rings_direction = 'SPHERICAL'
            w.wave_profile = profile
        except Exception:
            pass
        w.inputs["Scale"].default_value = scale
        w.inputs["Distortion"].default_value = dist
        w.inputs["Detail"].default_value = detail
        self.link(vec or self.obj, w.inputs["Vector"])
        return w.outputs["Fac"]

    def ramp(self, fac, stops):
        r = self.N.new("ShaderNodeValToRGB")
        els = r.color_ramp.elements
        while len(els) < len(stops):
            els.new(0.5)
        for e, (p, c) in zip(els, stops):
            e.position = p
            if isinstance(c, (int, float)):
                e.color = (c, c, c, 1.0)
            else:
                e.color = (c[0], c[1], c[2], 1.0)
        self.link(fac, r.inputs["Fac"])
        return r.outputs["Color"]

    def mix(self, fac, a, b, blend='MIX'):
        m = self.N.new("ShaderNodeMix"); m.data_type = 'RGBA'; m.blend_type = blend
        for sock, v in ((_in(m, "Factor"), fac), (_in(m, "A"), a), (_in(m, "B"), b)):
            if isinstance(v, (int, float)):
                sock.default_value = v
            elif isinstance(v, tuple):
                sock.default_value = (v[0], v[1], v[2], 1.0)
            else:
                self.link(v, sock)
        return _out(m, "Result")

    def fmix(self, fac, a, b):
        m = self.N.new("ShaderNodeMix"); m.data_type = 'FLOAT'
        for sock, v in ((_in(m, "Factor"), fac), (_in(m, "A"), a), (_in(m, "B"), b)):
            if isinstance(v, (int, float)):
                sock.default_value = v
            else:
                self.link(v, sock)
        return _out(m, "Result")

    def math(self, op, a, b=0.0, c=None, clamp=False):
        m = self.N.new("ShaderNodeMath"); m.operation = op; m.use_clamp = clamp
        for i, v in enumerate((a, b, c)):
            if v is None:
                continue
            if isinstance(v, (int, float)):
                m.inputs[i].default_value = v
            else:
                self.link(v, m.inputs[i])
        return m.outputs[0]

    def mr(self, v, fmin, fmax, tmin=0.0, tmax=1.0, clamp=True, interp='LINEAR'):
        m = self.N.new("ShaderNodeMapRange")
        m.interpolation_type = interp
        m.clamp = clamp
        m.inputs["From Min"].default_value = fmin
        m.inputs["From Max"].default_value = fmax
        m.inputs["To Min"].default_value = tmin
        m.inputs["To Max"].default_value = tmax
        self.link(v, m.inputs["Value"])
        return m.outputs["Result"]

    def bw(self, col):
        n = self.N.new("ShaderNodeRGBToBW"); self.link(col, n.inputs[0])
        return n.outputs[0]

    def ao(self, dist=0.35):
        a = self.N.new("ShaderNodeAmbientOcclusion")
        a.samples = 16
        a.inputs["Distance"].default_value = dist
        return a.outputs["AO"]

    def crevice(self, dist=0.35, lo=0.35, hi=0.95):
        """1 in crevices, 0 on open surface"""
        return self.mr(self.ao(dist), lo, hi, 1.0, 0.0)

    def edges(self, lo=0.53, hi=0.62):
        """1 on convex edges (Pointiness)"""
        return self.mr(self.geo.outputs["Pointiness"], lo, hi, 0.0, 1.0)


def _finish(g, bsdf, color, rough, metal, height, bump_str=0.5, bump_dist=0.03, emit=None):
    g.link(color, bsdf.inputs["Base Color"])
    if isinstance(rough, (int, float)):
        bsdf.inputs["Roughness"].default_value = rough
    else:
        g.link(rough, bsdf.inputs["Roughness"])
    mv = g.N.new("ShaderNodeMath"); mv.operation = 'ADD'; mv.name = "METAL_VAL"; mv.use_clamp = True
    mv.inputs[1].default_value = 0.0
    if isinstance(metal, (int, float)):
        mv.inputs[0].default_value = metal
    else:
        g.link(metal, mv.inputs[0])
    g.link(mv.outputs[0], bsdf.inputs["Metallic"])
    if height is not None:
        b = g.N.new("ShaderNodeBump")
        b.inputs["Strength"].default_value = bump_str
        b.inputs["Distance"].default_value = bump_dist
        g.link(height, b.inputs["Height"])
        g.link(b.outputs["Normal"], bsdf.inputs["Normal"])
    if emit is not None:
        bsdf.inputs["Emission Color"].default_value = (emit[0][0], emit[0][1], emit[0][2], 1.0)
        bsdf.inputs["Emission Strength"].default_value = emit[1]


# ------------------------------------------------------------------ STONE
STONE = {
    #            dark                  mid                   light                 dirt                 speck  cracks scale
    "Granite":     ((0.105, 0.102, 0.098), (0.20, 0.195, 0.185), (0.34, 0.33, 0.31), (0.05, 0.045, 0.04), 0.55, 0.55, 1.0),
    "GraniteDark": ((0.055, 0.057, 0.062), (0.11, 0.112, 0.118), (0.22, 0.22, 0.225), (0.03, 0.03, 0.032), 0.45, 0.65, 1.0),
    "Basalt":      ((0.04, 0.041, 0.044), (0.085, 0.084, 0.083), (0.17, 0.165, 0.16), (0.02, 0.02, 0.022), 0.25, 0.85, 1.2),
    "Asphalt":     ((0.028, 0.03, 0.033), (0.06, 0.062, 0.066), (0.16, 0.16, 0.158), (0.015, 0.015, 0.016), 0.9, 0.75, 1.6),
}


def mat_stone(g, bsdf, key):
    dark, mid, light, dirt, speck_amt, crack_amt, sc = STONE[key]
    big = g.noise(0.9 * sc, 5, 0.55, 0.4)
    midn = g.noise(4.5 * sc, 8, 0.62, 0.2)
    fine = g.noise(26 * sc, 6, 0.7)
    strata = g.wave(0.6 * sc, dist=16, detail=8, direction='Z')
    tone = g.math('ADD', g.math('MULTIPLY', big, 0.62), g.math('MULTIPLY', strata, 0.07))
    tone = g.math('ADD', tone, g.math('MULTIPLY', midn, 0.38))
    base = g.ramp(g.mr(tone, 0.4, 0.92), [(0.0, dark), (0.55, mid), (1.0, light)])
    # each stone a slightly different hue (warm / cool / greenish), so a wall is not one flat grey
    blk = g.bw(g.voronoi(0.32 * sc, 'F1', out="Color"))
    tint = g.ramp(blk, [(0.0, (0.86, 0.9, 1.0)), (0.35, (1.0, 1.0, 1.0)), (0.7, (1.08, 1.0, 0.9)), (1.0, (0.95, 1.02, 0.9))])
    base = g.mix(1.0, base, tint, blend='MULTIPLY')
    # crystal / aggregate speckle
    cells = g.voronoi(34 * sc, 'F1', out="Color")
    cv = g.bw(cells)
    speck_l = g.mr(cv, 0.74, 0.78)
    speck_d = g.mr(cv, 0.26, 0.22)
    base = g.mix(g.math('MULTIPLY', speck_l, speck_amt * 0.8), base, tuple(min(1.0, c * 1.35) for c in light))
    base = g.mix(g.math('MULTIPLY', speck_d, speck_amt * 0.75), base, tuple(c * 0.6 for c in dark))
    # cracks (distorted voronoi edges)
    crack_e = g.voronoi(2.2 * sc, 'DISTANCE_TO_EDGE', rand=1.0)
    crack_w = g.math('ADD', crack_e, g.math('MULTIPLY', g.noise(9 * sc, 4, 0.6), 0.025))
    cracks = g.math('MULTIPLY', g.mr(crack_w, 0.022, 0.0), crack_amt)
    hair = g.math('MULTIPLY', g.mr(g.voronoi(7 * sc, 'DISTANCE_TO_EDGE'), 0.006, 0.0), crack_amt * 0.5)
    crk = g.math('MAXIMUM', cracks, hair)
    base = g.mix(g.math('MULTIPLY', crk, 0.85), base, dirt)
    # dirt in crevices, lighter chipped edges
    base = g.mix(g.math('MULTIPLY', g.crevice(0.4), 0.8), base, dirt)
    base = g.mix(g.math('MULTIPLY', g.edges(), 0.35), base, light)
    rough = g.mr(g.math('ADD', midn, g.math('MULTIPLY', crk, 0.5)), 0.3, 0.9, 0.72, 0.97)
    if key == "Asphalt":   # tar patches are smoother
        tar = g.mr(g.noise(1.6, 3, 0.5), 0.58, 0.64)
        rough = g.fmix(tar, rough, 0.55)
        base = g.mix(g.math('MULTIPLY', tar, 0.5), base, dark)
    h = g.math('ADD', g.math('MULTIPLY', midn, 0.5), g.math('MULTIPLY', fine, 0.25))
    h = g.math('SUBTRACT', h, g.math('MULTIPLY', crk, 0.9))
    h = g.math('ADD', h, g.math('MULTIPLY', speck_l, 0.05))
    _finish(g, bsdf, base, rough, 0.0, h, 0.55, 0.04)


# ------------------------------------------------------------------ WOOD
def mat_wood(g, bsdf, key):
    if key == "CedarBark":
        v = g.mapping(scale=(3.2, 3.2, 0.55))
        furrow = g.voronoi(2.4, 'DISTANCE_TO_EDGE', vec=v)
        fib = g.noise(9, 7, 0.65, 0.3, vec=g.mapping(scale=(5, 5, 0.35)))
        plates = g.mr(furrow, 0.0, 0.09)
        col = g.ramp(fib, [(0.0, (0.05, 0.028, 0.017)), (0.45, (0.13, 0.07, 0.04)), (1.0, (0.24, 0.14, 0.085))])
        col = g.mix(g.math('SUBTRACT', 1.0, plates), col, (0.03, 0.018, 0.012))
        col = g.mix(g.math('MULTIPLY', g.edges(), 0.3), col, (0.3, 0.2, 0.13))
        col = g.mix(g.math('MULTIPLY', g.crevice(0.3), 0.7), col, (0.02, 0.015, 0.01))
        rough = g.mr(fib, 0.2, 0.8, 0.78, 0.96)
        h = g.math('ADD', g.math('MULTIPLY', plates, 0.8), g.math('MULTIPLY', fib, 0.35))
        _finish(g, bsdf, col, rough, 0.0, h, 0.75, 0.05)
    elif key == "CharredWood":
        v = g.mapping(scale=(1.6, 1.6, 0.8))
        blocks = g.voronoi(5.5, 'DISTANCE_TO_EDGE', vec=v)
        gap = g.mr(blocks, 0.05, 0.0)
        grain = g.wave(3.5, dist=8, detail=5, vec=g.mapping(scale=(1, 1, 0.3)), direction='X')
        ash = g.mr(g.noise(14, 6, 0.7), 0.62, 0.75)
        col = g.ramp(grain, [(0.0, (0.014, 0.012, 0.011)), (0.6, (0.035, 0.03, 0.027)), (1.0, (0.07, 0.058, 0.05))])
        col = g.mix(gap, col, (0.004, 0.003, 0.003))
        col = g.mix(g.math('MULTIPLY', ash, 0.55), col, (0.2, 0.19, 0.18))
        col = g.mix(g.math('MULTIPLY', g.crevice(0.25), 0.6), col, (0.08, 0.03, 0.012))   # scorched brown deep in cracks
        rough = g.fmix(gap, g.mr(grain, 0, 1, 0.5, 0.7), 0.97)
        h = g.math('SUBTRACT', g.math('MULTIPLY', grain, 0.3), g.math('MULTIPLY', gap, 1.0))
        _finish(g, bsdf, col, rough, 0.0, h, 0.8, 0.05)
    else:   # GhostBirch - pale birch, dark horizontal lenticels, peeling
        dash = g.mr(g.noise(1.0, 3, 0.5, vec=g.mapping(scale=(6, 6, 70))), 0.66, 0.7)
        grain = g.noise(3, 6, 0.6, 0.6, vec=g.mapping(scale=(2, 2, 0.5)))
        col = g.ramp(grain, [(0.0, (0.46, 0.44, 0.39)), (0.5, (0.62, 0.6, 0.54)), (1.0, (0.74, 0.72, 0.66))])
        col = g.mix(g.math('MULTIPLY', dash, 0.85), col, (0.05, 0.045, 0.04))
        col = g.mix(g.math('MULTIPLY', g.crevice(0.3), 0.6), col, (0.16, 0.14, 0.11))
        rough = g.mr(grain, 0, 1, 0.6, 0.82)
        h = g.math('SUBTRACT', g.math('MULTIPLY', grain, 0.25), g.math('MULTIPLY', dash, 0.4))
        _finish(g, bsdf, col, rough, 0.0, h, 0.5, 0.03)


# ------------------------------------------------------------------ METAL
METAL = {
    #               metal colour          patina / rust / lacquer   worn edge            metal  rough lo/hi  hammer patina_bias
    # metalness kept moderate on purpose: the Ward is a night map, and fully metallic surfaces only reflect the dark
    # sky and go black in game. Partly-metal gilt / bronze keeps its colour under street lights and spell light.
    "AntiqueBronze": ((0.50, 0.33, 0.15), (0.11, 0.26, 0.21), (0.80, 0.60, 0.34), 0.58, 0.36, 0.60, 0.6, 0.45),
    "Verdigris":     ((0.42, 0.29, 0.14), (0.16, 0.36, 0.29), (0.70, 0.52, 0.30), 0.55, 0.40, 0.65, 0.5, 0.82),
    "ForgedIron":    ((0.30, 0.30, 0.31), (0.20, 0.085, 0.035), (0.58, 0.58, 0.60), 0.60, 0.42, 0.70, 1.0, 0.5),
    "SacredGold":    ((0.86, 0.62, 0.25), (0.16, 0.035, 0.025), (0.98, 0.84, 0.50), 0.55, 0.30, 0.48, 0.25, 0.28),
    "DamascusSteel": ((0.56, 0.58, 0.61), (0.10, 0.10, 0.11), (0.85, 0.87, 0.90), 0.68, 0.24, 0.40, 0.0, 0.15),
    "MirrorBronze":  ((0.62, 0.42, 0.20), (0.12, 0.25, 0.20), (0.88, 0.70, 0.42), 0.55, 0.26, 0.42, 0.3, 0.30),
    "MoonSilver":    ((0.72, 0.73, 0.76), (0.09, 0.07, 0.10), (0.92, 0.92, 0.95), 0.62, 0.26, 0.44, 0.4, 0.35),
}


def mat_metal(g, bsdf, key):
    cm, cp, cw, metal, r_lo, r_hi, hammer, pbias = METAL[key]
    tone = g.noise(2.2, 6, 0.6, 0.3)
    base = g.mix(g.mr(tone, 0.3, 0.8), tuple(c * 0.78 for c in cm), cm)
    if key == "DamascusSteel":
        dam = g.wave(4.0, dist=14, detail=8, vec=g.mapping(scale=(1, 1, 0.35)), direction='X')
        base = g.mix(g.mr(dam, 0.35, 0.65), (0.33, 0.34, 0.37), cm)
    # hammer dents
    dents = g.voronoi(16, 'SMOOTH_F1', smooth=0.6) if hammer > 0 else None
    # scratches: two stretched noises at angles, thin line masks
    s1 = g.mr(g.noise(3.0, 2, 0.5, vec=g.mapping(scale=(1, 60, 1), rot=(0.3, 0.2, 0.7))), 0.495, 0.5, 0, 1, True, 'SMOOTHSTEP')
    s1 = g.math('MULTIPLY', g.math('SUBTRACT', 1.0, g.mr(g.noise(3.0, 2, 0.5, vec=g.mapping(scale=(1, 60, 1), rot=(0.3, 0.2, 0.7))), 0.5, 0.505)), s1)
    s2 = g.mr(g.noise(4.0, 2, 0.5, vec=g.mapping(scale=(70, 1, 1), rot=(1.1, 0.4, 0.2))), 0.497, 0.5)
    s2 = g.math('MULTIPLY', g.math('SUBTRACT', 1.0, g.mr(g.noise(4.0, 2, 0.5, vec=g.mapping(scale=(70, 1, 1), rot=(1.1, 0.4, 0.2))), 0.5, 0.503)), s2)
    scr = g.math('MAXIMUM', s1, s2, clamp=True)
    scr = g.math('MULTIPLY', scr, g.mr(g.noise(1.5, 3, 0.5), 0.45, 0.6))
    # patina / rust / lacquer: crevices + blotches
    blot = g.noise(3.4, 8, 0.66, 0.6)
    pmask = g.math('ADD', g.math('MULTIPLY', g.crevice(0.35), 0.9), g.mr(blot, 1.0 - pbias * 0.5, 1.15 - pbias * 0.5))
    pmask = g.mr(g.math('ADD', pmask, (pbias - 0.5) * 0.6), 0.45, 0.75)
    if key == "ForgedIron":   # rust has its own grainy look
        rust = g.ramp(g.noise(18, 6, 0.7), [(0.0, (0.09, 0.035, 0.015)), (0.5, cp), (1.0, (0.36, 0.17, 0.07))])
        pcol = rust
    else:
        pcol = g.mix(g.mr(g.noise(11, 5, 0.6), 0.3, 0.8), tuple(c * 0.65 for c in cp), cp)
    wear = g.math('MULTIPLY', g.edges(0.52, 0.6), g.math('SUBTRACT', 1.0, pmask))
    col = g.mix(g.math('MULTIPLY', scr, 0.35), base, cw)
    col = g.mix(wear, col, cw)
    col = g.mix(pmask, col, pcol)
    metal_out = g.math('MULTIPLY', g.math('SUBTRACT', 1.0, pmask), metal)
    rough = g.mr(tone, 0.2, 0.8, r_lo, r_hi)
    rough = g.math('ADD', rough, g.math('MULTIPLY', scr, 0.18))
    rough = g.fmix(wear, rough, r_lo * 0.7)
    rough = g.fmix(pmask, rough, 0.86)
    h = g.math('MULTIPLY', g.noise(30, 5, 0.6), 0.15)
    if dents is not None:
        h = g.math('ADD', h, g.math('MULTIPLY', dents, 0.55 * hammer))
    h = g.math('SUBTRACT', h, g.math('MULTIPLY', scr, 0.25))
    h = g.math('ADD', h, g.math('MULTIPLY', pmask, g.math('MULTIPLY', blot, 0.35)))
    _finish(g, bsdf, col, rough, metal_out, h, 0.35, 0.02)


# ------------------------------------------------------------------ FIBRE
def mat_fibre(g, bsdf, key):
    if key == "HempRope":
        fib = g.noise(6, 8, 0.7, 0.4, vec=g.mapping(scale=(9, 9, 1.0)))
        fib2 = g.noise(20, 4, 0.6, vec=g.mapping(scale=(1, 14, 14)))
        col = g.ramp(g.math('ADD', g.math('MULTIPLY', fib, 0.7), g.math('MULTIPLY', fib2, 0.3)),
                     [(0.0, (0.17, 0.12, 0.06)), (0.5, (0.36, 0.27, 0.14)), (1.0, (0.55, 0.45, 0.27))])
        stain = g.mr(g.noise(1.4, 4, 0.5), 0.6, 0.72)
        col = g.mix(g.math('MULTIPLY', stain, 0.45), col, (0.12, 0.09, 0.05))
        col = g.mix(g.math('MULTIPLY', g.crevice(0.2), 0.75), col, (0.05, 0.035, 0.02))
        rough = g.mr(fib, 0, 1, 0.82, 0.97)
        h = g.math('ADD', g.math('MULTIPLY', fib, 0.6), g.math('MULTIPLY', fib2, 0.4))
        _finish(g, bsdf, col, rough, 0.0, h, 0.6, 0.02)
    elif key == "CrimsonCord":
        fib = g.noise(5, 7, 0.65, 0.3, vec=g.mapping(scale=(10, 10, 1.0)))
        col = g.ramp(fib, [(0.0, (0.13, 0.012, 0.012)), (0.5, (0.34, 0.03, 0.028)), (1.0, (0.55, 0.08, 0.06))])
        col = g.mix(g.math('MULTIPLY', g.crevice(0.15), 0.7), col, (0.05, 0.005, 0.006))
        col = g.mix(g.math('MULTIPLY', g.edges(), 0.25), col, (0.7, 0.2, 0.15))
        rough = g.mr(fib, 0, 1, 0.48, 0.72)
        _finish(g, bsdf, col, rough, 0.0, fib, 0.4, 0.015)
    else:   # ShidePaper - washi
        f1 = g.mr(g.noise(3, 2, 0.5, vec=g.mapping(scale=(1, 50, 2), rot=(0, 0, 0.4))), 0.495, 0.505)
        f2 = g.mr(g.noise(3, 2, 0.5, vec=g.mapping(scale=(45, 1, 2), rot=(0, 0, 1.2))), 0.495, 0.505)
        pulp = g.noise(18, 6, 0.6)
        col = g.ramp(pulp, [(0.0, (0.62, 0.59, 0.52)), (1.0, (0.80, 0.77, 0.70))])
        col = g.mix(g.math('MULTIPLY', g.math('ADD', f1, f2), 0.08), col, (0.95, 0.93, 0.88))
        stain = g.mr(g.noise(1.2, 5, 0.6), 0.62, 0.78)
        col = g.mix(g.math('MULTIPLY', stain, 0.35), col, (0.5, 0.42, 0.28))
        col = g.mix(g.math('MULTIPLY', g.crevice(0.15), 0.4), col, (0.3, 0.27, 0.22))
        _finish(g, bsdf, col, g.mr(pulp, 0, 1, 0.8, 0.94), 0.0, g.math('ADD', pulp, g.math('MULTIPLY', f1, 0.3)), 0.25, 0.01)


# ------------------------------------------------------------------ ORGANIC
def mat_organic(g, bsdf, key):
    if key == "Moss":
        clump = g.voronoi(9, 'F1')
        fuzz = g.noise(40, 8, 0.75)
        big = g.noise(2.5, 5, 0.6)
        col = g.ramp(g.math('ADD', g.math('MULTIPLY', big, 0.6), g.math('MULTIPLY', fuzz, 0.4)),
                     [(0.0, (0.02, 0.04, 0.012)), (0.45, (0.06, 0.11, 0.025)), (0.8, (0.14, 0.2, 0.04)), (1.0, (0.26, 0.27, 0.08))])
        col = g.mix(g.math('MULTIPLY', g.crevice(0.2), 0.6), col, (0.012, 0.02, 0.008))
        h = g.math('ADD', g.math('MULTIPLY', g.math('SUBTRACT', 1.0, clump), 0.6), g.math('MULTIPLY', fuzz, 0.5))
        _finish(g, bsdf, col, 0.96, 0.0, h, 0.9, 0.03)
    elif key == "WitherLeaf":
        veins = g.mr(g.voronoi(6, 'DISTANCE_TO_EDGE'), 0.03, 0.0)
        spots = g.mr(g.noise(9, 4, 0.6), 0.64, 0.7)
        base = g.ramp(g.noise(2, 5, 0.6), [(0.0, (0.05, 0.06, 0.02)), (0.5, (0.12, 0.09, 0.03)), (1.0, (0.2, 0.13, 0.04))])
        col = g.mix(g.math('MULTIPLY', veins, 0.6), base, (0.22, 0.18, 0.08))
        col = g.mix(g.math('MULTIPLY', spots, 0.7), col, (0.03, 0.02, 0.01))
        _finish(g, bsdf, col, 0.78, 0.0, g.math('ADD', veins, g.math('MULTIPLY', spots, -0.3)), 0.4, 0.01)
    elif key in ("BoneThorn", "CursedBone"):
        cursed = key == "CursedBone"
        pores = g.mr(g.voronoi(55, 'F1'), 0.12, 0.05)
        cracks = g.mr(g.voronoi(3, 'DISTANCE_TO_EDGE'), 0.008, 0.0)
        tone = g.noise(3, 7, 0.6, 0.5)
        col = g.ramp(tone, [(0.0, (0.34, 0.27, 0.18)), (0.55, (0.55, 0.47, 0.34)), (1.0, (0.72, 0.66, 0.53))])
        col = g.mix(g.math('MULTIPLY', pores, 0.5), col, (0.18, 0.13, 0.08))
        col = g.mix(g.math('MULTIPLY', cracks, 0.9), col, (0.08, 0.05, 0.03))
        dirt = (0.10, 0.03, 0.12) if cursed else (0.12, 0.08, 0.04)
        col = g.mix(g.math('MULTIPLY', g.crevice(0.3), 0.85), col, dirt)
        if cursed:
            stain = g.mr(g.noise(2.2, 6, 0.65), 0.55, 0.7)
            col = g.mix(g.math('MULTIPLY', stain, 0.6), col, (0.09, 0.02, 0.12))
        rough = g.mr(tone, 0, 1, 0.45, 0.72)
        h = g.math('SUBTRACT', g.math('MULTIPLY', tone, 0.3), g.math('ADD', g.math('MULTIPLY', pores, 0.25), g.math('MULTIPLY', cracks, 0.6)))
        _finish(g, bsdf, col, rough, 0.0, h, 0.5, 0.02)
    else:   # HollowVoid
        n = g.noise(6, 5, 0.6)
        _finish(g, bsdf, g.ramp(n, [(0.0, (0.004, 0.004, 0.005)), (1.0, (0.02, 0.018, 0.022))]), 0.95, 0.0, n, 0.2, 0.02)


# ------------------------------------------------------------------ CRYSTAL / LIQUID
def mat_crystal(g, bsdf, key):
    if key == "BlackIce":
        frac = g.mr(g.voronoi(3.5, 'DISTANCE_TO_EDGE'), 0.02, 0.0)
        frost = g.mr(g.noise(12, 8, 0.7, 0.3), 0.5, 0.75)
        depth = g.noise(1.5, 5, 0.55)
        col = g.ramp(depth, [(0.0, (0.02, 0.08, 0.15)), (0.6, (0.07, 0.25, 0.42)), (1.0, (0.18, 0.45, 0.62))])
        col = g.mix(g.math('MULTIPLY', frac, 0.7), col, (0.55, 0.78, 0.9))
        col = g.mix(g.math('MAXIMUM', g.math('MULTIPLY', frost, 0.55), g.math('MULTIPLY', g.edges(), 0.8)), col, (0.78, 0.9, 0.97))
        rough = g.fmix(frost, 0.06, 0.55)
        h = g.math('SUBTRACT', g.math('MULTIPLY', frost, 0.35), g.math('MULTIPLY', frac, 0.5))
        _finish(g, bsdf, col, rough, 0.0, h, 0.35, 0.02)
    elif key == "MirrorWater":
        rip = g.wave(6, dist=4, detail=3, kind='RINGS')
        rip2 = g.noise(5, 4, 0.5, 0.8)
        col = g.ramp(rip2, [(0.0, (0.01, 0.05, 0.1)), (0.6, (0.03, 0.14, 0.24)), (1.0, (0.12, 0.36, 0.5))])
        col = g.mix(g.math('MULTIPLY', g.mr(rip, 0.8, 1.0), 0.25), col, (0.45, 0.72, 0.85))
        _finish(g, bsdf, col, g.mr(rip2, 0, 1, 0.04, 0.16), 0.0, g.math('ADD', g.math('MULTIPLY', rip, 0.3), g.math('MULTIPLY', rip2, 0.4)), 0.25, 0.02)
    elif key == "DragonJade":
        scales = g.voronoi(14, 'F1', vec=g.mapping(scale=(1, 1, 1.6)))
        edge = g.mr(g.voronoi(14, 'DISTANCE_TO_EDGE', vec=g.mapping(scale=(1, 1, 1.6))), 0.045, 0.0)
        tone = g.noise(2.5, 6, 0.6, 0.4)
        col = g.ramp(tone, [(0.0, (0.015, 0.09, 0.11)), (0.5, (0.05, 0.25, 0.28)), (1.0, (0.16, 0.45, 0.42))])
        col = g.mix(g.math('MULTIPLY', g.mr(scales, 0.0, 0.45), 0.35), col, (0.3, 0.62, 0.55))
        col = g.mix(g.math('MULTIPLY', edge, 0.8), col, (0.01, 0.04, 0.05))
        col = g.mix(g.math('MULTIPLY', g.crevice(0.3), 0.6), col, (0.005, 0.03, 0.04))
        h = g.math('SUBTRACT', g.math('MULTIPLY', g.math('SUBTRACT', 1.0, scales), 0.6), g.math('MULTIPLY', edge, 0.5))
        _finish(g, bsdf, col, g.fmix(edge, 0.22, 0.5), 0.05, h, 0.7, 0.03)
    elif key == "KegareCrystal":
        frac = g.mr(g.voronoi(4.5, 'DISTANCE_TO_EDGE'), 0.025, 0.0)
        depth = g.noise(2, 5, 0.6, 0.5)
        col = g.ramp(depth, [(0.0, (0.04, 0.005, 0.07)), (0.6, (0.2, 0.04, 0.36)), (1.0, (0.48, 0.17, 0.68))])
        col = g.mix(g.math('MULTIPLY', frac, 0.75), col, (0.75, 0.5, 0.95))
        col = g.mix(g.math('MULTIPLY', g.edges(), 0.6), col, (0.8, 0.6, 1.0))
        _finish(g, bsdf, col, g.fmix(frac, 0.1, 0.35), 0.0, g.math('SUBTRACT', depth, frac), 0.3, 0.02)
    elif key == "ObsidianBlade":
        conch = g.wave(5, dist=10, detail=5, kind='RINGS')
        col = g.ramp(conch, [(0.0, (0.012, 0.012, 0.016)), (0.7, (0.035, 0.035, 0.045)), (1.0, (0.09, 0.085, 0.11))])
        col = g.mix(g.math('MULTIPLY', g.edges(), 0.7), col, (0.42, 0.42, 0.46))
        _finish(g, bsdf, col, g.mr(conch, 0, 1, 0.06, 0.18), 0.35, conch, 0.15, 0.01)
    else:   # BloodMoon - regolith with dark maria
        maria = g.mr(g.noise(0.8, 4, 0.55, 0.6), 0.45, 0.62)
        dust = g.noise(22, 8, 0.7)
        col = g.ramp(dust, [(0.0, (0.07, 0.012, 0.01)), (0.5, (0.2, 0.04, 0.03)), (1.0, (0.34, 0.09, 0.06))])
        col = g.mix(g.math('MULTIPLY', maria, 0.75), col, (0.035, 0.006, 0.008))
        col = g.mix(g.math('MULTIPLY', g.edges(0.51, 0.56), 0.55), col, (0.5, 0.18, 0.12))
        col = g.mix(g.math('MULTIPLY', g.crevice(0.4), 0.6), col, (0.02, 0.004, 0.005))
        _finish(g, bsdf, col, g.mr(dust, 0, 1, 0.78, 0.96), 0.0, g.math('ADD', g.math('MULTIPLY', dust, 0.6), maria), 0.45, 0.03)


FAMILY = {}
for k in STONE: FAMILY[k] = mat_stone
for k in ("CedarBark", "CharredWood", "GhostBirch"): FAMILY[k] = mat_wood
for k in METAL: FAMILY[k] = mat_metal
for k in ("HempRope", "CrimsonCord", "ShidePaper"): FAMILY[k] = mat_fibre
for k in ("Moss", "WitherLeaf", "BoneThorn", "CursedBone", "HollowVoid"): FAMILY[k] = mat_organic
for k in ("BlackIce", "MirrorWater", "DragonJade", "KegareCrystal", "ObsidianBlade", "BloodMoon"): FAMILY[k] = mat_crystal


def make_pbr_material_v2(key):
    fn = FAMILY.get(key)
    if fn is None:
        return _ORIG(key)
    name = "MatV2_" + key
    ex = bpy.data.materials.get(name)
    if ex:
        return ex
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    fn(G(mat), bsdf, key)
    return mat


def install():
    """route every material request (build_scene_objects, custom_mat callers) through v2"""
    H.make_pbr_material = make_pbr_material_v2
