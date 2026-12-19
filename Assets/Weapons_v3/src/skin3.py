# skin3 - weapon skins on the real v3 guns (Dec 19 2026)
# A skin is the v3 gun's own builder run with some finishes swapped for skin finishes, then baked to its
# own 2K PBR set. Same geometry, same atlas UVs (checked against the base .blend), so in Roblox a skin is
# the base gun's mesh asset with the skin's four maps. No Neon, no glow, no glued-on spikes: every effect
# is a real material (paint, lacquer, engraving, Damascus folds, pearl, jade) baked into colour /
# roughness / metalness / normal.
#   blender -b --factory-startup --python bgskin.py -- <skin id> <geo|finish> [size]
import bpy, math

IN = 0.232          # builder units per inch (hq_guns _kit K)
_MATS = {}

# ---------------------------------------------------------------- skin finishes
# Same fields as hq_tools KINDS (base, wear, metal, rough, scratch, mottle, stipple, grain, edge, patch),
# plus an optional `pat` (pattern) that mixes in a second finish `b` (colour), `mb` (metal), `rb` (rough),
# `hb` (relief: + raised, - engraved), or gives a multi-colour camo (`cols`).
F = {
    # --- Night Ops: urban splinter cerakote
    "no_splinter": dict(base=(0.20, 0.21, 0.22), wear=(0.42, 0.43, 0.45), metal=0, rough=0.52, edge=0.8, scratch=0.35, patch=0.4,
                        pat=dict(t="splinter", size=1.05, cols=[(0.030, 0.032, 0.036), (0.15, 0.16, 0.17), (0.075, 0.09, 0.115), (0.27, 0.28, 0.29)])),
    "no_grip": dict(base=(0.018, 0.018, 0.020), wear=(0.09, 0.09, 0.095), metal=0, rough=0.72, stipple=1.0, edge=0.4),
    "no_black": dict(base=(0.020, 0.021, 0.024), wear=(0.40, 0.41, 0.43), metal=1, rough=0.42, scratch=0.45, patch=0.35),
    # --- Hoshizora Hazard: worn yellow / black hazard paint
    "hz_stripes": dict(base=(0.78, 0.52, 0.035), wear=(0.32, 0.33, 0.34), metal=0, rough=0.50, edge=1.0, scratch=0.7, patch=1.3,
                       pat=dict(t="stripes", width=0.55, angle=45, b=(0.022, 0.022, 0.024), mb=0, rb=0.55)),
    "hz_black": dict(base=(0.022, 0.022, 0.024), wear=(0.34, 0.35, 0.36), metal=0, rough=0.52, edge=0.9, scratch=0.4, patch=0.5),
    # --- Sakura Brass: engraved antique brass, lacquered cherrywood
    "sb_brass": dict(base=(0.62, 0.44, 0.17), wear=(0.90, 0.76, 0.46), metal=1, rough=0.30, scratch=0.25, patch=0.5, mottle=0.35,
                     pat=dict(t="scroll", size=0.55, line=0.07, b=(0.10, 0.065, 0.030), mb=1, rb=0.55, hb=-0.9)),
    "sb_brass_plain": dict(base=(0.66, 0.47, 0.18), wear=(0.92, 0.80, 0.50), metal=1, rough=0.24, scratch=0.25, patch=0.3),
    "sb_cherry": dict(base=(0.30, 0.060, 0.035), wear=(0.50, 0.20, 0.12), metal=0, rough=0.16, grain=1.0, edge=0.35,
                      pat=dict(t="flecks", size=0.45, amount=0.06, b=(0.86, 0.52, 0.60), mb=0, rb=0.22, hb=0.0)),
    # --- Cedar Stalker: weathered cedar, olive parkerising
    "cs_cedar": dict(base=(0.33, 0.135, 0.060), wear=(0.58, 0.46, 0.36), metal=0, rough=0.60, grain=1.0, edge=0.6, mottle=0.7, patch=1.2),
    "cs_parker": dict(base=(0.075, 0.085, 0.060), wear=(0.30, 0.31, 0.30), metal=1, rough=0.66, scratch=0.3, patch=0.5),
    "cs_od": dict(base=(0.085, 0.10, 0.055), wear=(0.26, 0.28, 0.21), metal=0, rough=0.56, edge=0.8, scratch=0.35, patch=0.4),
    # --- Printstream Ivory: pearl white with black + vermilion flow lines
    "ps_pearl": dict(base=(0.84, 0.83, 0.80), wear=(0.60, 0.60, 0.60), metal=0, rough=0.24, edge=0.25, patch=0.2,
                     pat=dict(t="flow", size=1.4, line=0.24, b=(0.020, 0.020, 0.024), b2=(0.62, 0.06, 0.03), mb=0, rb=0.30, hb=0.0)),
    "ps_black": dict(base=(0.016, 0.016, 0.018), wear=(0.30, 0.31, 0.32), metal=1, rough=0.38, scratch=0.4, patch=0.3),
    # --- Kurogane Damascus: folded steel, ebony
    "dm_damascus": dict(base=(0.50, 0.51, 0.53), wear=(0.75, 0.76, 0.78), metal=1, rough=0.28, scratch=0.25, patch=0.2,
                        pat=dict(t="damascus", size=0.9, b=(0.07, 0.072, 0.080), mb=1, rb=0.48, hb=-0.25)),
    "dm_dark": dict(base=(0.10, 0.10, 0.11), wear=(0.45, 0.46, 0.48), metal=1, rough=0.30, scratch=0.3, patch=0.2),
    "dm_ebony": dict(base=(0.022, 0.017, 0.014), wear=(0.12, 0.09, 0.07), metal=0, rough=0.20, grain=1.0, edge=0.35),
    # --- Kitsune Azure: porcelain with indigo brush swirls
    "ka_porcelain": dict(base=(0.86, 0.87, 0.89), wear=(0.55, 0.56, 0.58), metal=0, rough=0.18, edge=0.3, patch=0.2,
                         pat=dict(t="swirl", size=1.8, line=0.22, b=(0.035, 0.075, 0.30), mb=0, rb=0.22, hb=0.0)),
    "ka_indigo": dict(base=(0.030, 0.060, 0.22), wear=(0.40, 0.42, 0.48), metal=0, rough=0.26, edge=0.6, scratch=0.3,
                      pat=dict(t="swirl", size=1.8, line=0.10, b=(0.80, 0.82, 0.86), mb=0, rb=0.2, hb=0.0)),
    "ka_navy": dict(base=(0.018, 0.028, 0.080), wear=(0.30, 0.32, 0.38), metal=0, rough=0.48, stipple=0.4, edge=0.5),
    # --- Raijin Thunder: cobalt anodised steel with copper lightning
    "rj_cobalt": dict(base=(0.035, 0.085, 0.30), wear=(0.55, 0.58, 0.64), metal=1, rough=0.30, scratch=0.3, patch=0.25,
                      pat=dict(t="bolts", size=1.3, line=0.035, b=(0.78, 0.38, 0.20), mb=1, rb=0.26, hb=-0.6)),
    "rj_copper": dict(base=(0.70, 0.34, 0.20), wear=(0.92, 0.62, 0.46), metal=1, rough=0.28, scratch=0.3, mottle=0.3),
    "rj_grip": dict(base=(0.014, 0.020, 0.040), wear=(0.07, 0.08, 0.11), metal=0, rough=0.80, stipple=0.75, edge=0.35),
    # --- Yomi Crimson: obsidian with crimson crackle (lacquer in the cracks, not lit)
    "yc_obsidian": dict(base=(0.010, 0.009, 0.011), wear=(0.20, 0.19, 0.20), metal=0, rough=0.12, edge=0.35, scratch=0.25,
                        pat=dict(t="crackle", size=0.75, line=0.05, b=(0.48, 0.020, 0.045), mb=0, rb=0.30, hb=-0.5)),
    "yc_black": dict(base=(0.016, 0.014, 0.016), wear=(0.12, 0.11, 0.12), metal=0, rough=0.70, stipple=1.0, edge=0.4),
    "yc_steel": dict(base=(0.05, 0.035, 0.040), wear=(0.40, 0.30, 0.32), metal=1, rough=0.34, scratch=0.35),
    # --- Hisame Frostbite: winter splinter stock, sapphire bluing
    "hf_frost": dict(base=(0.74, 0.80, 0.84), wear=(0.45, 0.47, 0.50), metal=0, rough=0.50, edge=0.7, scratch=0.3, patch=0.5,
                     pat=dict(t="blotch", size=1.4, cols=[(0.80, 0.86, 0.90), (0.42, 0.58, 0.70), (0.13, 0.24, 0.36), (0.93, 0.95, 0.96)])),
    "hf_sapphire": dict(base=(0.018, 0.045, 0.14), wear=(0.50, 0.53, 0.60), metal=1, rough=0.22, scratch=0.35, patch=0.25),
    "hf_ice": dict(base=(0.40, 0.55, 0.66), wear=(0.70, 0.75, 0.78), metal=0, rough=0.42, edge=0.7, scratch=0.3),
    "hf_stainless": dict(base=(0.62, 0.64, 0.67), wear=(0.82, 0.83, 0.85), metal=1, rough=0.20, scratch=0.4),
    # --- Kagutsuchi Dragon: crimson dragon-scale lacquer, aged bronze
    "kg_scales": dict(base=(0.16, 0.012, 0.010), wear=(0.62, 0.40, 0.20), metal=0, rough=0.16, edge=0.5, patch=0.3,
                      pat=dict(t="scales", size=0.36, line=0.09, b=(0.020, 0.004, 0.004), b2=(0.46, 0.035, 0.025), mb=0, rb=0.34, hb=-0.7)),
    "kg_bronze": dict(base=(0.42, 0.25, 0.11), wear=(0.78, 0.60, 0.38), metal=1, rough=0.34, scratch=0.3, mottle=0.5,
                      pat=dict(t="scales", size=0.42, line=0.08, b=(0.12, 0.07, 0.035), b2=(0.50, 0.32, 0.15), mb=1, rb=0.55, hb=-0.6)),
    "kg_bronze_plain": dict(base=(0.50, 0.31, 0.14), wear=(0.85, 0.66, 0.42), metal=1, rough=0.24, scratch=0.3),
    "kg_black": dict(base=(0.018, 0.014, 0.013), wear=(0.20, 0.16, 0.14), metal=0, rough=0.50, stipple=0.4, edge=0.5),
    # --- Oni Shogun: vermilion and black urushi with gold leaf
    "os_vermilion": dict(base=(0.56, 0.045, 0.025), wear=(0.10, 0.03, 0.02), metal=0, rough=0.11, edge=0.55, patch=0.2,
                         pat=dict(t="flecks", size=0.30, amount=0.10, b=(0.86, 0.62, 0.20), mb=1, rb=0.22, hb=0.15)),
    "os_urushi": dict(base=(0.012, 0.010, 0.010), wear=(0.40, 0.05, 0.03), metal=0, rough=0.10, edge=0.6, patch=0.2,
                      pat=dict(t="flecks", size=0.30, amount=0.10, b=(0.86, 0.62, 0.20), mb=1, rb=0.22, hb=0.15)),
    "os_gold": dict(base=(0.85, 0.62, 0.20), wear=(1.0, 0.86, 0.55), metal=1, rough=0.20, scratch=0.2),
    "os_nitride": dict(base=(0.018, 0.018, 0.020), wear=(0.36, 0.30, 0.20), metal=1, rough=0.40, scratch=0.4),
    # --- Amaterasu Sovereign: engraved 24K gold, ivory pearl
    "am_gold": dict(base=(0.88, 0.64, 0.20), wear=(1.0, 0.88, 0.58), metal=1, rough=0.16, scratch=0.15, patch=0.2,
                    pat=dict(t="scroll", size=0.45, line=0.06, b=(0.30, 0.17, 0.04), mb=1, rb=0.48, hb=-0.9)),
    "am_gold_plain": dict(base=(0.90, 0.66, 0.22), wear=(1.0, 0.90, 0.60), metal=1, rough=0.12, scratch=0.15),
    "am_pearl": dict(base=(0.88, 0.85, 0.78), wear=(0.70, 0.68, 0.62), metal=0, rough=0.20, edge=0.3,
                     pat=dict(t="pearl", size=0.35, b=(0.82, 0.84, 0.88), b2=(0.92, 0.84, 0.80), mb=0, rb=0.16, hb=0.1)),
    # --- Futsunushi Astral: white gold with star engraving, jade, porcelain
    "fu_whitegold": dict(base=(0.80, 0.74, 0.56), wear=(0.96, 0.92, 0.80), metal=1, rough=0.18, scratch=0.2, patch=0.2,
                         pat=dict(t="stars", size=0.22, amount=0.10, b=(0.12, 0.10, 0.06), mb=1, rb=0.5, hb=-0.8)),
    "fu_whitegold_plain": dict(base=(0.82, 0.76, 0.58), wear=(0.96, 0.92, 0.80), metal=1, rough=0.22, scratch=0.25),
    "fu_jade": dict(base=(0.040, 0.26, 0.15), wear=(0.30, 0.55, 0.42), metal=0, rough=0.14, edge=0.3, mottle=0.6,
                    pat=dict(t="blotch", size=0.8, soft=True, cols=[(0.030, 0.20, 0.11), (0.08, 0.36, 0.22), (0.18, 0.48, 0.34), (0.02, 0.13, 0.08)])),
    "fu_porcelain": dict(base=(0.88, 0.88, 0.86), wear=(0.60, 0.58, 0.52), metal=0, rough=0.20, edge=0.3,
                         pat=dict(t="stars", size=0.30, amount=0.06, b=(0.78, 0.60, 0.22), mb=1, rb=0.25, hb=-0.3)),
    # --- ??? Tenku (M4): cloud-marbled white cerakote, sky-blue anodising, gunmetal
    "tk_white": dict(base=(0.86, 0.88, 0.90), wear=(0.40, 0.42, 0.45), metal=0, rough=0.34, edge=0.45, scratch=0.2, patch=0.25,
                     pat=dict(t="blotch", size=1.3, soft=True, cols=[(0.90, 0.91, 0.93), (0.80, 0.83, 0.87), (0.88, 0.90, 0.92), (0.74, 0.78, 0.83)])),
    "tk_white_poly": dict(base=(0.84, 0.86, 0.88), wear=(0.55, 0.57, 0.60), metal=0, rough=0.55, stipple=0.5, edge=0.4),
    "tk_sky": dict(base=(0.16, 0.48, 0.80), wear=(0.70, 0.78, 0.86), metal=1, rough=0.28, scratch=0.25, patch=0.2, mottle=0.25),
    "tk_gunmetal": dict(base=(0.10, 0.11, 0.125), wear=(0.48, 0.50, 0.53), metal=1, rough=0.36, scratch=0.35),
    # --- ??? Hanafubuki (shotgun): pearl white with sakura-petal inlay, rose gold
    "hn_pearl": dict(base=(0.90, 0.88, 0.87), wear=(0.70, 0.66, 0.64), metal=0, rough=0.20, edge=0.3, patch=0.2,
                     pat=dict(t="flecks", size=0.34, amount=0.14, b=(0.88, 0.40, 0.56), mb=0, rb=0.24, hb=0.05)),
    "hn_rosegold": dict(base=(0.80, 0.50, 0.42), wear=(0.96, 0.78, 0.70), metal=1, rough=0.22, scratch=0.2, patch=0.2,
                        pat=dict(t="scroll", size=0.5, line=0.06, b=(0.30, 0.13, 0.10), mb=1, rb=0.5, hb=-0.8)),
    "hn_rosegold_plain": dict(base=(0.84, 0.54, 0.46), wear=(0.98, 0.82, 0.74), metal=1, rough=0.18, scratch=0.2),
    "hn_satin": dict(base=(0.62, 0.60, 0.62), wear=(0.84, 0.82, 0.84), metal=1, rough=0.28, scratch=0.3),
    "hn_white_poly": dict(base=(0.86, 0.84, 0.84), wear=(0.60, 0.56, 0.56), metal=0, rough=0.50, stipple=0.4, edge=0.4),
}

# ---------------------------------------------------------------- skins: v3 builder + finish swaps
# map: the builder's original finish -> skin finish. Finishes not listed keep the factory look.
SKINS = {
    "WS_Marakov_NightOps": dict(mod="marakov3", map={
        "blued_deep": "no_splinter", "steel": "no_splinter", "bakelite_red": "no_grip", "brass": "no_black", "copper": "no_black", "polished": "no_black"}),
    "WS_SMG_Hazard": dict(mod="smg3", map={
        "cerakote_grey": "hz_stripes", "cerakote_fde": "hz_stripes", "polymer_blk": "hz_black", "anodized_blk": "hz_black"}),
    "WS_Judge_SakuraBrass": dict(mod="judge3", map={
        "nitride": "sb_brass", "steel": "sb_brass", "polished": "sb_brass_plain", "rosewood": "sb_cherry"}),
    "WS_Rifle_CedarStalker": dict(mod="rifle3", map={
        "walnut_fig": "cs_cedar", "blued_deep": "cs_parker", "anodized_blk": "cs_od", "tin_gold": "cs_parker", "ebony": "cs_od"}),
    "WS_USP_Printstream": dict(mod="usp3", map={
        "satin": "ps_pearl", "polymer_blk": "ps_pearl", "tin_gold": "ps_black", "nitride": "ps_black"}),
    "WS_Shotgun_Damascus": dict(mod="shotgun3", map={
        "blued_deep": "dm_damascus", "steel": "dm_damascus", "polished": "dm_dark", "walnut_fig": "dm_ebony", "tin_gold": "dm_dark"}),
    "WS_M4_KitsuneAzure": dict(mod="m4v3", map={
        "anodized": "ka_porcelain", "anodized_blk": "ka_porcelain", "cerakote_grey": "ka_indigo", "polymer_tan": "ka_indigo",
        "cerakote_fde": "ka_indigo", "polymer_mag": "ka_navy", "polymer_blk": "ka_navy", "polymer": "ka_navy"}),
    "WS_Magnum_Raijin": dict(mod="magnum3", map={
        "satin": "rj_cobalt", "blued": "rj_copper", "polished": "rj_copper", "paint_red": "rj_copper", "rubber_hogue": "rj_grip"}),
    "WS_SMG_YomiCrimson": dict(mod="smg3", map={
        "cerakote_grey": "yc_obsidian", "cerakote_fde": "yc_obsidian", "polymer_blk": "yc_obsidian", "anodized_blk": "yc_obsidian",
        "nitride": "yc_steel", "steel": "yc_steel", "grip_stipple": "yc_black", "rubber": "yc_black"}),
    "WS_Rifle_HisameFrost": dict(mod="rifle3", map={
        "walnut_fig": "hf_frost", "blued_deep": "hf_sapphire", "anodized_blk": "hf_ice", "ebony": "hf_ice", "tin_gold": "hf_stainless"}),
    "WS_Shotgun_Kagutsuchi": dict(mod="shotgun3", map={
        "walnut_fig": "kg_scales", "blued_deep": "kg_bronze", "steel": "kg_bronze", "polished": "kg_bronze_plain",
        "tin_gold": "kg_bronze_plain", "polymer_blk": "kg_black"}),
    "WS_M4_OniShogun": dict(mod="m4v3", map={
        "anodized": "os_vermilion", "anodized_blk": "os_vermilion", "cerakote_grey": "os_urushi", "polymer_tan": "os_urushi",
        "cerakote_fde": "os_urushi", "polymer_mag": "os_urushi", "polymer_blk": "os_urushi", "polymer": "os_urushi",
        "parker": "os_nitride", "polished": "os_gold"}),
    "WS_Magnum_Amaterasu": dict(mod="magnum3", map={
        "satin": "am_gold", "blued": "am_gold", "polished": "am_gold_plain", "paint_red": "am_gold_plain", "rubber_hogue": "am_pearl"}),
    "WS_M4_Futsunushi": dict(mod="m4v3", map={
        "anodized": "fu_whitegold", "anodized_blk": "fu_whitegold", "cerakote_grey": "fu_jade", "polymer_mag": "fu_jade",
        "polymer_tan": "fu_porcelain", "cerakote_fde": "fu_porcelain", "polymer_blk": "fu_porcelain", "polymer": "fu_porcelain",
        "parker": "fu_whitegold_plain", "polished": "fu_whitegold_plain"}),
    # ??? tier (0.5%)
    "WS_M4_Tenku": dict(mod="m4v3", map={
        "anodized": "tk_white", "anodized_blk": "tk_white", "cerakote_grey": "tk_sky", "polymer_mag": "tk_sky",
        "polymer_tan": "tk_white_poly", "cerakote_fde": "tk_white_poly", "polymer_blk": "tk_gunmetal", "polymer": "tk_gunmetal",
        "parker": "tk_gunmetal", "nitride": "tk_gunmetal"}),
    "WS_Shotgun_Hanafubuki": dict(mod="shotgun3", map={
        "walnut_fig": "hn_pearl", "blued_deep": "hn_rosegold", "steel": "hn_satin", "polished": "hn_rosegold_plain",
        "tin_gold": "hn_rosegold_plain", "polymer_blk": "hn_white_poly"}),
}


# ---------------------------------------------------------------- material builder
def wrap(orig_M, mapping):
    """G["M"] replacement: finishes in `mapping` become skin finishes, the rest stay factory"""
    def M2(kind, checker=0.0, ribs=0.0):
        sk = mapping.get(kind)
        if sk is None: return orig_M(kind, checker, ribs)
        return skin_mat(sk, checker, ribs)
    return M2


def skin_mat(name, checker=0.0, ribs=0.0):
    key = "SK_%s_%g_%g" % (name, checker, ribs)
    if key in _MATS and _MATS[key].name in bpy.data.materials: return _MATS[key]
    old = bpy.data.materials.get(key)
    if old: bpy.data.materials.remove(old)
    k = dict(base=(0.5, 0.5, 0.5), wear=(0.8, 0.8, 0.8), metal=0, rough=0.5, scratch=0.0, mottle=0.0, stipple=0.0,
             grain=0.0, weave=0.0, edge=1.0, patch=1.0, pat=None)
    k.update(F[name])
    m = bpy.data.materials.new(key); m.use_nodes = True
    nt = m.node_tree; N, L = nt.nodes, nt.links
    bsdf = next(n for n in N if n.type == 'BSDF_PRINCIPLED')
    tc = N.new("ShaderNodeTexCoord")
    CO = tc.outputs["Object"]

    def val(v):
        n = N.new("ShaderNodeValue"); n.outputs[0].default_value = v; return n.outputs[0]
    def col(c):
        n = N.new("ShaderNodeRGB"); n.outputs[0].default_value = (c[0], c[1], c[2], 1); return n.outputs[0]
    def mth(op, a, b=None, clamp=False):
        n = N.new("ShaderNodeMath"); n.operation = op; n.use_clamp = clamp
        for i, s in enumerate((a, b)):
            if s is None: continue
            if isinstance(s, (int, float)): n.inputs[i].default_value = s
            else: L.new(s, n.inputs[i])
        return n.outputs[0]
    def lerp(a, b, f):
        return mth('ADD', a, mth('MULTIPLY', mth('SUBTRACT', b, a), f))
    def mapped(scale, rot=(0, 0, 0), vec=None):
        mp = N.new("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = scale if hasattr(scale, "__len__") else (scale, scale, scale)
        mp.inputs["Rotation"].default_value = rot
        L.new(vec or CO, mp.inputs["Vector"]); return mp.outputs["Vector"]
    def pv(size, rot=(0, 0, 0), sc=(1, 1, 1), vec=None):
        s = 1.0 / (size * IN)
        return mapped((s * sc[0], s * sc[1], s * sc[2]), rot, vec)
    def noise(scale, detail=6.0, rough=0.6, sc=(1, 1, 1), vec=None):
        n = N.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = detail; n.inputs["Roughness"].default_value = rough
        L.new(mapped(sc, vec=vec), n.inputs["Vector"]); return n.outputs[0]
    def noise_in(size, detail=3.0, rough=0.5):
        return noise(1.0 / (size * IN), detail, rough)
    def ramp(x, lo, hi):
        n = N.new("ShaderNodeMapRange"); n.inputs["From Min"].default_value = lo; n.inputs["From Max"].default_value = hi
        L.new(x, n.inputs["Value"]); return n.outputs[0]
    def mix(f, a, b, blend='MIX'):
        n = N.new("ShaderNodeMix"); n.data_type = 'RGBA'; n.blend_type = blend
        if isinstance(f, (int, float)): n.inputs[0].default_value = f
        else: L.new(f, n.inputs[0])
        L.new(a, n.inputs[6]); L.new(b, n.inputs[7]); return n.outputs[2]
    def cramp(x, cols, soft=False, stops=None):
        n = N.new("ShaderNodeValToRGB"); cr = n.color_ramp
        cr.interpolation = 'LINEAR' if soft else 'CONSTANT'
        stops = stops or [i / len(cols) for i in range(len(cols))]
        while len(cr.elements) < len(cols): cr.elements.new(0.5)
        for e, p, c in zip(cr.elements, stops, cols):
            e.position = p; e.color = (c[0], c[1], c[2], 1)
        L.new(x, n.inputs["Fac"]); return n.outputs["Color"]
    def red(c):
        n = N.new("ShaderNodeSeparateColor"); L.new(c, n.inputs[0]); return n.outputs[0]
    def vor(vec, feature='F1', dist='EUCLIDEAN', rnd=1.0):
        n = N.new("ShaderNodeTexVoronoi"); n.feature = feature; n.distance = dist
        n.inputs["Scale"].default_value = 1.0
        if "Randomness" in n.inputs: n.inputs["Randomness"].default_value = rnd
        L.new(vec, n.inputs["Vector"]); return n
    def wave(vec, kind='BANDS', direction='Y', distortion=6.0, detail=3.0, dscale=1.5, phase=0.0):
        n = N.new("ShaderNodeTexWave"); n.wave_type = kind
        if kind == 'BANDS': n.bands_direction = direction
        else: n.rings_direction = 'SPHERICAL'
        n.inputs["Scale"].default_value = 1.0
        n.inputs["Distortion"].default_value = distortion
        n.inputs["Detail"].default_value = detail
        n.inputs["Detail Scale"].default_value = dscale
        if "Phase Offset" in n.inputs: n.inputs["Phase Offset"].default_value = phase
        L.new(vec, n.inputs["Vector"]); return n.outputs["Fac"]
    def thin(fac, line):            # thin line where a sine wave crosses its middle
        d = mth('ABSOLUTE', mth('SUBTRACT', mth('MULTIPLY', fac, 2.0), 1.0))
        return ramp(d, line, line * 0.45)
    def warp(vec, size, amt):       # noise-displaced coordinates (organic edges)
        n = N.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = 1.0 / (size * IN)
        n.inputs["Detail"].default_value = 3.0
        L.new(vec, n.inputs["Vector"])
        sub = N.new("ShaderNodeVectorMath"); sub.operation = 'SUBTRACT'
        L.new(n.outputs["Color"], sub.inputs[0]); sub.inputs[1].default_value = (0.5, 0.5, 0.5)
        sc = N.new("ShaderNodeVectorMath"); sc.operation = 'SCALE'
        L.new(sub.outputs[0], sc.inputs[0]); sc.inputs["Scale"].default_value = amt * IN
        add = N.new("ShaderNodeVectorMath"); add.operation = 'ADD'
        L.new(vec, add.inputs[0]); L.new(sc.outputs[0], add.inputs[1]); return add.outputs[0]

    # ---- base finish (as hq_tools M): mottle and grain first, then the skin pattern on top
    base = col(k["base"])
    if k["mottle"] > 0:
        base = mix(mth('MULTIPLY', ramp(noise(14.0, 5.0, 0.7), 0.35, 0.7), k["mottle"]), base, col(tuple(c * 0.45 for c in k["base"])))
    fine = noise(120.0, 5.0, 0.6)
    big = noise(9.0, 4.0, 0.65)
    height = mth('MULTIPLY', fine, 0.25)
    if k["grain"] > 0:
        g = noise(7.0, 6.0, 0.7, sc=(26, 1.6, 26))
        base = mix(ramp(g, 0.35, 0.68), base, col(tuple(c * 0.38 for c in k["base"])))
        height = mth('ADD', height, mth('MULTIPLY', g, 0.9))
    metal = val(float(k["metal"]))
    rough0 = val(float(k["rough"]))
    p = k["pat"]
    if p:
        t, size = p["t"], p.get("size", 1.0)
        mask, mask2 = None, None
        if t == "stripes":
            sep = N.new("ShaderNodeSeparateXYZ"); L.new(pv(1.0, vec=warp(CO, 3.0, 0.05)), sep.inputs[0])
            a = math.radians(p.get("angle", 45))
            s = mth('ADD', mth('MULTIPLY', sep.outputs[1], math.cos(a)), mth('MULTIPLY', sep.outputs[2], math.sin(a)))
            f = mth('FRACT', mth('DIVIDE', s, 2.0 * p["width"]))
            mask = ramp(f, 0.49, 0.51)
        elif t == "splinter":
            v1 = vor(pv(size, rot=(0.35, 0.25, 0.6), sc=(1, 0.55, 1)), dist='CHEBYCHEV')
            c = cramp(red(v1.outputs["Color"]), p["cols"][:3])
            v2 = vor(pv(size * 0.42, rot=(0.9, 0.1, 0.3), sc=(1, 0.5, 1)), dist='CHEBYCHEV')
            base = mix(mth('GREATER_THAN', red(v2.outputs["Color"]), 0.80), c, col(p["cols"][3]))
        elif t == "blotch":
            n1 = noise(1.0 / (size * IN), 3.0, 0.55, vec=warp(CO, size * 2, 0.4))
            base = cramp(ramp(n1, 0.28, 0.72), p["cols"], soft=p.get("soft", False), stops=[0.0, 0.38, 0.58, 0.80])
        elif t == "scroll":
            mask = thin(wave(pv(size, vec=warp(CO, size * 3, 0.5)), 'RINGS', distortion=9.0, detail=3.0), p["line"])
            mask = mth('MULTIPLY', mask, ramp(noise_in(size * 4), 0.40, 0.48))
        elif t == "flow":
            v = pv(size, rot=(0.0, 0.0, 0.0), sc=(1, 0.55, 1), vec=warp(CO, size * 2.0, size * 0.9))
            mask = thin(wave(v, 'BANDS', 'DIAGONAL', distortion=4.0, detail=2.0), p["line"])
            mask2 = thin(wave(v, 'BANDS', 'DIAGONAL', distortion=4.0, detail=2.0, phase=1.6), p["line"] * 0.45)
            fade = ramp(noise_in(size * 3.0), 0.30, 0.52)
            mask = mth('MULTIPLY', mask, fade); mask2 = mth('MULTIPLY', mask2, fade)
        elif t == "damascus":
            fac = wave(pv(size, sc=(1, 0.25, 1)), 'BANDS', 'Z', distortion=14.0, detail=8.0, dscale=2.5)
            mask = ramp(fac, 0.38, 0.62)
        elif t == "swirl":
            mask = thin(wave(pv(size), 'RINGS', distortion=5.0, detail=2.0), p["line"])
            mask = mth('MULTIPLY', mask, ramp(noise_in(size * 1.6), 0.42, 0.56))
        elif t == "bolts" or t == "crackle":
            v = vor(pv(size, vec=warp(CO, size * 0.7, size * 0.30)), feature='DISTANCE_TO_EDGE')
            mask = ramp(v.outputs["Distance"], p["line"], p["line"] * 0.35)
            if t == "bolts":
                mask = mth('MULTIPLY', mask, ramp(noise_in(size * 1.8), 0.50, 0.56))
            else:
                v2 = vor(pv(size * 0.38, vec=warp(CO, size * 0.3, size * 0.12)), feature='DISTANCE_TO_EDGE')
                mask = mth('MAXIMUM', mask, mth('MULTIPLY', ramp(v2.outputs["Distance"], p["line"] * 0.6, p["line"] * 0.2),
                                                  ramp(noise_in(size * 1.2), 0.46, 0.54)))
        elif t == "scales":
            vv = pv(size, sc=(1.0, 0.8, 1.25))
            cell = vor(vv)
            edge_ = vor(vv, feature='DISTANCE_TO_EDGE')
            base = mix(ramp(cell.outputs["Distance"], 0.65, 0.1), base, col(p["b2"]))
            mask = ramp(edge_.outputs["Distance"], p["line"], p["line"] * 0.4)
        elif t == "flecks":
            v = vor(pv(size, vec=warp(CO, size, 0.6)))
            mask = mth('MULTIPLY', mth('GREATER_THAN', red(v.outputs["Color"]), 1.0 - p["amount"]),
                       ramp(v.outputs["Distance"], 0.46, 0.40))
        elif t == "stars":
            v = vor(pv(size))
            mask = mth('MULTIPLY', mth('GREATER_THAN', red(v.outputs["Color"]), 1.0 - p["amount"]),
                       ramp(v.outputs["Distance"], 0.13, 0.08))
        elif t == "pearl":
            mask = ramp(noise_in(size, 4.0, 0.6), 0.42, 0.62)
            mask2 = ramp(wave(pv(size * 0.6), 'BANDS', 'Z', distortion=10.0, detail=4.0), 0.55, 0.9)
        if mask is not None:
            base = mix(mask, base, col(p["b"]))
            metal = lerp(metal, float(p.get("mb", k["metal"])), mask)
            rough0 = lerp(rough0, float(p.get("rb", k["rough"])), mask)
            height = mth('ADD', height, mth('MULTIPLY', mask, p.get("hb", 0.0)))
        if mask2 is not None:
            base = mix(mth('MULTIPLY', mask2, 0.85), base, col(p["b2"]))

    # ---- edge wear, rubbed patches, scratches, stipple (as hq_tools M)
    bv = N.new("ShaderNodeBevel"); bv.samples = 6; bv.inputs["Radius"].default_value = 0.012
    geo = N.new("ShaderNodeNewGeometry")
    dot = N.new("ShaderNodeVectorMath"); dot.operation = 'DOT_PRODUCT'
    L.new(bv.outputs[0], dot.inputs[0]); L.new(geo.outputs["Normal"], dot.inputs[1])
    edge = ramp(mth('SUBTRACT', 1.0, dot.outputs["Value"]), 0.015, 0.22)
    breakup = ramp(big, 0.36, 0.62)
    wmask = mth('MULTIPLY', mth('MULTIPLY', edge, mth('ADD', mth('MULTIPLY', breakup, 0.75), 0.25)), k["edge"], clamp=True)
    patch = mth('MULTIPLY', ramp(noise(5.0, 3.0, 0.7), 0.60, 0.74), 0.35 * k["edge"] * k["patch"])
    wmask = mth('MAXIMUM', wmask, patch)
    if k["scratch"] > 0:
        s1 = ramp(noise(34.0, 2.0, 0.5, sc=(1, 0.045, 1)), 0.66, 0.72)
        s2 = ramp(noise(30.0, 2.0, 0.5, sc=(0.05, 1, 1.4)), 0.68, 0.73)
        sc_ = mth('MULTIPLY', mth('MAXIMUM', s1, s2), k["scratch"])
        wmask = mth('MAXIMUM', wmask, mth('MULTIPLY', sc_, 0.55))
        height = mth('SUBTRACT', height, mth('MULTIPLY', sc_, 0.5))
    if k["stipple"] > 0:
        vn = N.new("ShaderNodeTexVoronoi"); vn.inputs["Scale"].default_value = 260.0
        L.new(CO, vn.inputs["Vector"])
        height = mth('ADD', height, mth('MULTIPLY', vn.outputs["Distance"], 1.6 * k["stipple"]))
    if checker > 0 or ribs > 0:
        sep = N.new("ShaderNodeSeparateXYZ"); L.new(CO, sep.inputs[0])
        y, z = sep.outputs[1], sep.outputs[2]
        if checker > 0:
            a = mth('ABSOLUTE', mth('SUBTRACT', mth('FRACT', mth('MULTIPLY', mth('ADD', y, z), checker)), 0.5))
            b = mth('ABSOLUTE', mth('SUBTRACT', mth('FRACT', mth('MULTIPLY', mth('SUBTRACT', y, z), checker)), 0.5))
            height = mth('ADD', height, mth('MULTIPLY', mth('MINIMUM', a, b), 7.0))
        if ribs > 0:
            a = mth('ABSOLUTE', mth('SUBTRACT', mth('FRACT', mth('MULTIPLY', y, ribs)), 0.5))
            height = mth('ADD', height, mth('MULTIPLY', a, 5.0))
    colr = mix(wmask, base, col(k["wear"]))
    colr = mix(mth('MULTIPLY', mth('SUBTRACT', big, 0.5), 0.5, clamp=True), colr, col((0.55, 0.55, 0.55)), blend='MULTIPLY')
    rough = mth('ADD', rough0, mth('MULTIPLY', mth('SUBTRACT', fine, 0.5), 0.18))
    rough = mth('ADD', rough, mth('MULTIPLY', mth('SUBTRACT', big, 0.5), 0.14))
    rough = mth('SUBTRACT', rough, mth('MULTIPLY', wmask, 0.12 if k["metal"] else -0.10), clamp=True)
    bump = N.new("ShaderNodeBump"); bump.inputs["Strength"].default_value = 0.55; bump.inputs["Distance"].default_value = 0.004
    L.new(height, bump.inputs["Height"])
    L.new(colr, bsdf.inputs["Base Color"]); L.new(rough, bsdf.inputs["Roughness"])
    L.new(metal, bsdf.inputs["Metallic"]); L.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    _MATS[key] = m
    return m
