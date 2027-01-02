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
    # ===== Dec 24 2026: two skins for every new weapon, named after Japanese folklore =====
    # Kamaitachi (PM-9): wind-grey cerakote with sickle cuts through to bright steel
    "km_wind": dict(base=(0.23, 0.27, 0.27), wear=(0.50, 0.51, 0.52), metal=0, rough=0.50, edge=0.8, scratch=0.3, patch=0.4,
                    pat=dict(t="flow", size=1.0, line=0.10, b=(0.52, 0.53, 0.55), b2=(0.05, 0.06, 0.065), mb=1, rb=0.28, hb=-0.6)),
    "km_dark": dict(base=(0.045, 0.055, 0.058), wear=(0.24, 0.26, 0.27), metal=0, rough=0.62, stipple=0.5, edge=0.6),
    # Tanuki (PM-9): burnt bronze and persimmon wood
    "tn_bronze": dict(base=(0.26, 0.155, 0.075), wear=(0.62, 0.45, 0.28), metal=1, rough=0.42, scratch=0.45, patch=0.6, mottle=0.5),
    "tn_brown": dict(base=(0.060, 0.036, 0.022), wear=(0.20, 0.14, 0.09), metal=0, rough=0.62, stipple=0.5, edge=0.6),
    "tn_persimmon": dict(base=(0.30, 0.105, 0.028), wear=(0.46, 0.24, 0.12), metal=0, rough=0.34, grain=1.0, edge=0.5, mottle=0.5),
    # Karasu Tengu (SFP9): crow-black steel with a blue feather sheen, crimson cord grip
    "kr_feather": dict(base=(0.012, 0.016, 0.034), wear=(0.36, 0.38, 0.46), metal=1, rough=0.26, scratch=0.3, patch=0.2,
                       pat=dict(t="scales", size=0.50, line=0.06, b=(0.006, 0.007, 0.012), b2=(0.030, 0.052, 0.13), mb=1, rb=0.46, hb=-0.5)),
    "kr_black": dict(base=(0.014, 0.014, 0.018), wear=(0.09, 0.09, 0.11), metal=0, rough=0.62, stipple=0.5, edge=0.5),
    "kr_crimson": dict(base=(0.20, 0.014, 0.014), wear=(0.34, 0.08, 0.07), metal=0, rough=0.70, stipple=1.0, edge=0.4),
    # Hagoromo (SFP9): the feather robe - warm white with a thin gold drift
    "hg_robe": dict(base=(0.80, 0.77, 0.70), wear=(0.52, 0.50, 0.46), metal=0, rough=0.28, edge=0.35, patch=0.2,
                    pat=dict(t="flow", size=1.6, line=0.09, b=(0.74, 0.53, 0.20), b2=(0.60, 0.66, 0.70), mb=1, rb=0.26, hb=0.1)),
    "hg_gold": dict(base=(0.72, 0.52, 0.20), wear=(0.94, 0.80, 0.50), metal=1, rough=0.26, scratch=0.25),
    "hg_sand": dict(base=(0.42, 0.36, 0.27), wear=(0.60, 0.54, 0.44), metal=0, rough=0.66, stipple=0.6, edge=0.4),
    # Kintsugi (Miroku): black urushi mended with gold seams
    "kt_urushi": dict(base=(0.012, 0.010, 0.010), wear=(0.14, 0.05, 0.03), metal=0, rough=0.14, edge=0.35, scratch=0.2,
                      pat=dict(t="bolts", size=1.5, line=0.035, b=(0.82, 0.58, 0.20), mb=1, rb=0.24, hb=0.35)),
    "kt_iron": dict(base=(0.050, 0.046, 0.044), wear=(0.40, 0.36, 0.30), metal=1, rough=0.40, scratch=0.4, mottle=0.5,
                    pat=dict(t="bolts", size=1.2, line=0.030, b=(0.82, 0.58, 0.20), mb=1, rb=0.24, hb=0.3)),
    "kt_gold": dict(base=(0.80, 0.57, 0.20), wear=(0.98, 0.84, 0.54), metal=1, rough=0.22, scratch=0.2),
    # Tsuchigumo (Miroku): the earth spider - web engraving in dark steel, clay-brown wood
    "tg_web": dict(base=(0.16, 0.155, 0.15), wear=(0.52, 0.51, 0.50), metal=1, rough=0.34, scratch=0.35, patch=0.4,
                   pat=dict(t="crackle", size=0.95, line=0.030, b=(0.018, 0.016, 0.015), mb=1, rb=0.6, hb=-0.9)),
    "tg_clay": dict(base=(0.115, 0.066, 0.040), wear=(0.30, 0.20, 0.13), metal=0, rough=0.56, grain=1.0, edge=0.7, mottle=0.8, patch=0.8),
    # Yamabiko (M1500): the mountain echo - forest camouflage in four flat tones
    "yb_camo": dict(base=(0.09, 0.10, 0.05), wear=(0.24, 0.24, 0.19), metal=0, rough=0.62, edge=0.7, scratch=0.3, patch=0.5,
                    pat=dict(t="blotch", size=1.0, cols=[(0.030, 0.034, 0.020), (0.085, 0.105, 0.048), (0.155, 0.110, 0.060), (0.215, 0.215, 0.120)])),
    "yb_steel": dict(base=(0.050, 0.054, 0.042), wear=(0.32, 0.33, 0.30), metal=1, rough=0.58, scratch=0.4, patch=0.6),
    # Okuri-okami (M1500): the wolf that walks you home - storm grey and bone
    "ok_wolf": dict(base=(0.20, 0.205, 0.215), wear=(0.44, 0.44, 0.45), metal=0, rough=0.56, edge=0.7, scratch=0.3, patch=0.5,
                    pat=dict(t="splinter", size=1.3, cols=[(0.055, 0.057, 0.062), (0.17, 0.175, 0.185), (0.33, 0.325, 0.31), (0.50, 0.48, 0.44)])),
    "ok_steel": dict(base=(0.11, 0.115, 0.125), wear=(0.52, 0.53, 0.55), metal=1, rough=0.36, scratch=0.45, patch=0.4),
    # Homeland (Type 20): the JSDF field pattern
    "jd_camo": dict(base=(0.10, 0.12, 0.06), wear=(0.26, 0.26, 0.21), metal=0, rough=0.60, edge=0.8, scratch=0.35, patch=0.5,
                    pat=dict(t="blotch", size=0.62, cols=[(0.022, 0.024, 0.017), (0.105, 0.130, 0.055), (0.125, 0.075, 0.036), (0.270, 0.255, 0.150)])),
    "jd_od": dict(base=(0.062, 0.072, 0.036), wear=(0.24, 0.25, 0.19), metal=0, rough=0.62, edge=0.8, stipple=0.4, patch=0.5),
    # Shuten-doji (Type 20): sake-red lacquer over black iron
    "sd_red": dict(base=(0.230, 0.016, 0.012), wear=(0.055, 0.028, 0.024), metal=0, rough=0.20, edge=0.9, scratch=0.4, patch=0.7, mottle=0.4),
    "sd_iron": dict(base=(0.026, 0.022, 0.021), wear=(0.32, 0.27, 0.23), metal=1, rough=0.50, scratch=0.5, patch=0.8, mottle=0.6),
    # Kappa (shovel): river-green enamel, wet slate
    "kp_green": dict(base=(0.018, 0.115, 0.075), wear=(0.26, 0.33, 0.30), metal=0, rough=0.22, edge=0.9, scratch=0.5, patch=0.9, mottle=0.5,
                     pat=dict(t="scales", size=0.62, line=0.06, b=(0.006, 0.040, 0.028), b2=(0.045, 0.19, 0.12), mb=0, rb=0.34, hb=-0.5)),
    "kp_slate": dict(base=(0.050, 0.060, 0.062), wear=(0.24, 0.27, 0.27), metal=0, rough=0.50, grain=0.8, edge=0.5),
    # Daikoku (shovel): the luck god's mallet - brass, black lacquer, red cord
    "dk_brass": dict(base=(0.55, 0.39, 0.14), wear=(0.86, 0.71, 0.42), metal=1, rough=0.30, scratch=0.5, patch=0.5, mottle=0.35),
    "dk_lacquer": dict(base=(0.014, 0.011, 0.010), wear=(0.26, 0.07, 0.04), metal=0, rough=0.13, edge=0.5),
    "dk_cord": dict(base=(0.24, 0.018, 0.016), wear=(0.40, 0.08, 0.06), metal=0, rough=0.85, weave=1.0, edge=0.3),
    # ----- the owner's weapons
    # Yomotsu (AS VAL): bone and ash from the land of the dead
    "ym_bone": dict(base=(0.52, 0.47, 0.38), wear=(0.30, 0.26, 0.20), metal=0, rough=0.52, edge=0.6, mottle=0.5, patch=0.6,
                    pat=dict(t="crackle", size=0.8, line=0.022, b=(0.10, 0.075, 0.050), mb=0, rb=0.7, hb=-0.7)),
    "ym_ash": dict(base=(0.050, 0.048, 0.050), wear=(0.30, 0.29, 0.28), metal=1, rough=0.56, scratch=0.4, mottle=0.6, patch=0.7),
    # Kagura (AS VAL): shrine white and vermilion
    "kg2_white": dict(base=(0.78, 0.76, 0.71), wear=(0.40, 0.39, 0.37), metal=0, rough=0.34, edge=0.5, scratch=0.25, patch=0.3),
    "kg2_verm": dict(base=(0.46, 0.050, 0.022), wear=(0.13, 0.045, 0.030), metal=0, rough=0.24, edge=0.7, scratch=0.3, patch=0.4),
    # Raitaro (minigun): thunder drums - copper, night blue, gold bolts
    "rt_copper": dict(base=(0.48, 0.21, 0.105), wear=(0.84, 0.54, 0.38), metal=1, rough=0.34, scratch=0.45, mottle=0.5, patch=0.5),
    "rt_night": dict(base=(0.014, 0.022, 0.060), wear=(0.32, 0.34, 0.42), metal=0, rough=0.30, edge=0.8, scratch=0.3,
                     pat=dict(t="bolts", size=1.6, line=0.032, b=(0.78, 0.56, 0.20), mb=1, rb=0.26, hb=0.2)),
    # Gashadokuro (minigun): the great skeleton - cracked bone and rust-black iron
    "gd_bone": dict(base=(0.56, 0.51, 0.42), wear=(0.26, 0.22, 0.17), metal=0, rough=0.55, edge=0.7, mottle=0.6, patch=0.8,
                    pat=dict(t="crackle", size=1.0, line=0.024, b=(0.070, 0.050, 0.035), mb=0, rb=0.75, hb=-0.8)),
    "gd_iron": dict(base=(0.045, 0.034, 0.028), wear=(0.30, 0.22, 0.16), metal=1, rough=0.62, scratch=0.5, mottle=0.9, patch=1.0),
    # Muramasa (katana): smoked blade, blood-red cord, black guard
    "mm_smoke": dict(base=(0.060, 0.056, 0.060), wear=(0.40, 0.39, 0.41), metal=1, rough=0.24, scratch=0.2, grain=0.2, edge=0.5),
    "mm_edge": dict(base=(0.50, 0.44, 0.44), wear=(0.80, 0.77, 0.77), metal=1, rough=0.24, scratch=0.2, edge=0.5),
    "mm_red": dict(base=(0.19, 0.012, 0.012), wear=(0.32, 0.06, 0.05), metal=0, rough=0.86, weave=1.0, edge=0.4),
    # Tsukuyomi (VSS, Alex's own): moonlight cut into night-blue steel, black lacquer with silver dust
    "ty_night": dict(base=(0.016, 0.022, 0.044), wear=(0.46, 0.49, 0.56), metal=1, rough=0.30, scratch=0.35, patch=0.35, mottle=0.25),
    "ty_moon": dict(base=(0.020, 0.027, 0.052), wear=(0.50, 0.53, 0.60), metal=1, rough=0.30, scratch=0.25, patch=0.25,
                    pat=dict(t="scroll", size=0.62, line=0.065, b=(0.60, 0.62, 0.66), mb=1, rb=0.26, hb=-0.7)),
    "ty_lacquer": dict(base=(0.010, 0.011, 0.019), wear=(0.20, 0.21, 0.26), metal=0, rough=0.13, edge=0.5, scratch=0.15,
                       pat=dict(t="crackle", size=1.5, line=0.020, b=(0.62, 0.64, 0.69), mb=1, rb=0.26, hb=0.25)),
    "ty_silver": dict(base=(0.56, 0.58, 0.62), wear=(0.80, 0.82, 0.86), metal=1, rough=0.24, scratch=0.3, patch=0.3),
    "ty_poly": dict(base=(0.014, 0.017, 0.030), wear=(0.12, 0.13, 0.17), metal=0, rough=0.50, stipple=0.5, edge=0.5),
    # Susanoo (SIG 552, roankhoinhuyen's own): storm waves cut into white steel, sea foam over black, light-blue metal
    "ss_white": dict(base=(0.70, 0.73, 0.76), wear=(0.30, 0.32, 0.35), metal=0, rough=0.34, edge=0.8, scratch=0.45, patch=0.6, mottle=0.25,
                     pat=dict(t="swirl", size=1.7, line=0.17, b=(0.13, 0.40, 0.62), mb=0, rb=0.28, hb=-0.6)),
    "ss_shell": dict(base=(0.72, 0.75, 0.78), wear=(0.34, 0.37, 0.40), metal=0, rough=0.42, edge=0.8, scratch=0.45, patch=0.7, mottle=0.3),
    "ss_foam": dict(base=(0.014, 0.018, 0.026), wear=(0.20, 0.22, 0.25), metal=0, rough=0.26, edge=0.5, scratch=0.2,
                    pat=dict(t="swirl", size=1.5, line=0.20, b=(0.76, 0.80, 0.84), mb=0, rb=0.32, hb=0.1)),
    "ss_black": dict(base=(0.018, 0.020, 0.025), wear=(0.26, 0.28, 0.31), metal=1, rough=0.42, scratch=0.35, patch=0.3),
    "ss_poly": dict(base=(0.018, 0.021, 0.027), wear=(0.11, 0.12, 0.14), metal=0, rough=0.62, stipple=0.5, edge=0.5),
    "ss_sky": dict(base=(0.13, 0.47, 0.74), wear=(0.66, 0.76, 0.84), metal=1, rough=0.28, scratch=0.3, patch=0.25, mottle=0.2),
    "ss_smoke": dict(base=(0.022, 0.030, 0.042), wear=(0.14, 0.17, 0.21), metal=0, rough=0.16, edge=0.5, scratch=0.3),
    # Amaterasu (M16, W1oWah's own): flames in orange lacquer, deep blue steel cut with gold, gold small parts
    "az_flame": dict(base=(0.66, 0.155, 0.012), wear=(0.30, 0.070, 0.015), metal=0, rough=0.20, edge=0.55, scratch=0.2, patch=0.3,
                     pat=dict(t="flow", size=1.5, line=0.26, b=(0.86, 0.36, 0.030), b2=(0.40, 0.055, 0.010), mb=0, rb=0.22, hb=0.0)),
    "az_blue": dict(base=(0.012, 0.030, 0.125), wear=(0.46, 0.50, 0.60), metal=1, rough=0.30, scratch=0.3, patch=0.3, mottle=0.2,
                    pat=dict(t="scroll", size=0.80, line=0.055, b=(0.70, 0.46, 0.14), mb=1, rb=0.28, hb=-0.6)),
    "az_navy": dict(base=(0.014, 0.026, 0.090), wear=(0.42, 0.46, 0.55), metal=1, rough=0.36, scratch=0.35, patch=0.35),
    "az_gold": dict(base=(0.80, 0.55, 0.17), wear=(0.96, 0.80, 0.48), metal=1, rough=0.24, scratch=0.25, patch=0.25),
    "az_grip": dict(base=(0.016, 0.022, 0.060), wear=(0.09, 0.10, 0.15), metal=0, rough=0.68, stipple=0.9, edge=0.4),
    # Zhar-Ptitsa (AK-12): the firebird - black lacquer with gold scrolls on the furniture, ember-red feathers on the metal
    "zp_lacquer": dict(base=(0.012, 0.010, 0.010), wear=(0.30, 0.055, 0.025), metal=0, rough=0.13, edge=0.55, scratch=0.15, patch=0.25,
                       pat=dict(t="swirl", size=1.25, line=0.14, b=(0.80, 0.50, 0.12), mb=1, rb=0.24, hb=0.25)),
    "zp_ember": dict(base=(0.030, 0.003, 0.003), wear=(0.34, 0.16, 0.06), metal=0, rough=0.24, edge=0.7, scratch=0.2, patch=0.25, mottle=0.2,
                     pat=dict(t="fish", size=0.86, stretch=1.9, line=0.045, quill=True, b=(0.74, 0.43, 0.09), b2=(0.170, 0.009, 0.005), mb=1, rb=0.28, hb=0.2)),
    "zp_steel": dict(base=(0.020, 0.018, 0.018), wear=(0.46, 0.38, 0.28), metal=1, rough=0.34, scratch=0.35, patch=0.35),
    "zp_gold": dict(base=(0.78, 0.52, 0.16), wear=(0.95, 0.78, 0.46), metal=1, rough=0.25, scratch=0.25, patch=0.25),
    "zp_grip": dict(base=(0.016, 0.012, 0.012), wear=(0.14, 0.05, 0.03), metal=0, rough=0.70, stipple=0.9, edge=0.4),
    # Morozko (AK-12): father frost - ice grown over pale steel, white furniture with blue shade
    "mz_ice": dict(base=(0.20, 0.34, 0.46), wear=(0.50, 0.58, 0.64), metal=1, rough=0.26, edge=0.7, scratch=0.3, patch=0.3, mottle=0.35,
                   pat=dict(t="crackle", size=1.15, line=0.034, b=(0.80, 0.87, 0.92), mb=0, rb=0.46, hb=0.5)),
    "mz_snow": dict(base=(0.66, 0.71, 0.75), wear=(0.17, 0.21, 0.25), metal=0, rough=0.46, edge=0.9, scratch=0.4, patch=0.8,
                    pat=dict(t="blotch", size=1.25, cols=[(0.19, 0.29, 0.38), (0.44, 0.55, 0.63), (0.68, 0.74, 0.78), (0.80, 0.83, 0.85)])),
    "mz_steel": dict(base=(0.20, 0.25, 0.30), wear=(0.62, 0.68, 0.73), metal=1, rough=0.34, scratch=0.4, patch=0.5, mottle=0.3),
    "mz_silver": dict(base=(0.60, 0.65, 0.70), wear=(0.84, 0.87, 0.90), metal=1, rough=0.24, scratch=0.3, patch=0.3),
    "mz_grip": dict(base=(0.085, 0.13, 0.18), wear=(0.30, 0.37, 0.43), metal=0, rough=0.70, stipple=0.9, edge=0.5),
    # Qinglong (QBZ-191): the azure dragon - jade-blue scales, old bronze
    "ql_scales": dict(base=(0.004, 0.040, 0.055), wear=(0.20, 0.30, 0.30), metal=0, rough=0.22, edge=0.7, scratch=0.2, patch=0.25, mottle=0.2,
                      pat=dict(t="fish", size=0.58, stretch=1.15, line=0.060, b=(0.55, 0.37, 0.12), b2=(0.009, 0.135, 0.155), mb=1, rb=0.30, hb=0.2)),
    "ql_bronze": dict(base=(0.27, 0.175, 0.070), wear=(0.68, 0.52, 0.28), metal=1, rough=0.34, scratch=0.35, mottle=0.5, edge=0.9, patch=0.6,
                      pat=dict(t="scroll", size=0.70, line=0.075, b=(0.030, 0.135, 0.120), mb=1, rb=0.50, hb=-0.8)),
    "ql_dark": dict(base=(0.022, 0.036, 0.040), wear=(0.46, 0.37, 0.22), metal=1, rough=0.38, scratch=0.35, patch=0.4),
    "ql_gold": dict(base=(0.62, 0.43, 0.16), wear=(0.90, 0.74, 0.44), metal=1, rough=0.26, scratch=0.25, patch=0.3),
    "ql_grip": dict(base=(0.012, 0.045, 0.052), wear=(0.10, 0.17, 0.17), metal=0, rough=0.66, stipple=0.9, edge=0.4),
    # Nian (QBZ-191): the new-year beast - vermilion lacquer with gold clouds, soot-black metal
    "nn_red": dict(base=(0.200, 0.008, 0.006), wear=(0.36, 0.12, 0.05), metal=0, rough=0.16, edge=0.6, scratch=0.2, patch=0.3, mottle=0.25,
                   pat=dict(t="swirl", size=1.50, line=0.24, b=(0.80, 0.52, 0.14), mb=1, rb=0.25, hb=0.25)),
    "nn_soot": dict(base=(0.018, 0.016, 0.016), wear=(0.40, 0.30, 0.18), metal=1, rough=0.44, scratch=0.45, patch=0.6, mottle=0.5,
                    pat=dict(t="flecks", size=0.50, amount=0.10, b=(0.72, 0.46, 0.13), mb=1, rb=0.30, hb=0.0)),
    "nn_black": dict(base=(0.018, 0.016, 0.017), wear=(0.34, 0.28, 0.22), metal=1, rough=0.40, scratch=0.35, patch=0.4),
    "nn_gold": dict(base=(0.80, 0.54, 0.16), wear=(0.96, 0.80, 0.48), metal=1, rough=0.24, scratch=0.25, patch=0.25),
    "nn_grip": dict(base=(0.050, 0.012, 0.010), wear=(0.20, 0.05, 0.04), metal=0, rough=0.68, stipple=0.9, edge=0.4),
    # Takemikazuchi (AK-12M, Alex's own): thunder and swords - dark violet lacquer with silver lightning, folded black-violet steel
    "tm_lacquer": dict(base=(0.024, 0.006, 0.054), wear=(0.20, 0.12, 0.30), metal=0, rough=0.15, edge=0.6, scratch=0.2, patch=0.25,
                       pat=dict(t="bolts", size=1.35, line=0.036, b=(0.74, 0.72, 0.84), mb=1, rb=0.24, hb=0.25)),
    "tm_fold": dict(base=(0.060, 0.050, 0.085), wear=(0.52, 0.48, 0.62), metal=1, rough=0.30, scratch=0.3, patch=0.3,
                    pat=dict(t="damascus", size=1.1, b=(0.016, 0.012, 0.026), mb=1, rb=0.46, hb=-0.25)),
    "tm_steel": dict(base=(0.022, 0.018, 0.032), wear=(0.44, 0.40, 0.54), metal=1, rough=0.34, scratch=0.35, patch=0.35),
    "tm_violet": dict(base=(0.30, 0.10, 0.58), wear=(0.72, 0.62, 0.90), metal=1, rough=0.26, scratch=0.25, patch=0.25),
    "tm_silver": dict(base=(0.62, 0.61, 0.70), wear=(0.84, 0.83, 0.90), metal=1, rough=0.24, scratch=0.25, patch=0.25),
    "tm_grip": dict(base=(0.022, 0.012, 0.042), wear=(0.13, 0.09, 0.20), metal=0, rough=0.68, stipple=0.9, edge=0.4),
    # Dong Son (STV-215): the bronze drums - rings of engraving on old bronze, dark wood-brown furniture
    "ds_bronze": dict(base=(0.240, 0.150, 0.062), wear=(0.66, 0.50, 0.28), metal=1, rough=0.36, scratch=0.35, mottle=0.5, edge=0.9, patch=0.6,
                      pat=dict(t="drum", size=0.95, line=0.10, b=(0.030, 0.085, 0.066), mb=1, rb=0.58, hb=-0.9)),
    "ds_furn": dict(base=(0.050, 0.024, 0.012), wear=(0.24, 0.15, 0.08), metal=0, rough=0.34, edge=0.6, grain=0.8, scratch=0.25, patch=0.3,
                    pat=dict(t="drum", size=1.50, line=0.060, b=(0.50, 0.33, 0.13), mb=1, rb=0.34, hb=0.2)),
    "ds_dark": dict(base=(0.040, 0.030, 0.022), wear=(0.50, 0.38, 0.22), metal=1, rough=0.40, scratch=0.35, patch=0.4),
    "ds_gold": dict(base=(0.60, 0.42, 0.17), wear=(0.88, 0.72, 0.44), metal=1, rough=0.28, scratch=0.25, patch=0.3),
    "ds_grip": dict(base=(0.030, 0.018, 0.012), wear=(0.14, 0.09, 0.06), metal=0, rough=0.68, stipple=0.9, edge=0.4),
    # Thanh Giong (STV-215): the boy with the iron horse - forged iron, bamboo furniture
    "tg2_iron": dict(base=(0.055, 0.054, 0.056), wear=(0.46, 0.45, 0.44), metal=1, rough=0.48, scratch=0.5, mottle=0.8, edge=1.0, patch=0.9,
                     pat=dict(t="damascus", size=1.4, b=(0.018, 0.017, 0.018), mb=1, rb=0.60, hb=-0.25)),
    "tg2_bamboo": dict(base=(0.034, 0.052, 0.012), wear=(0.36, 0.33, 0.14), metal=0, rough=0.34, edge=0.6, grain=0.7, scratch=0.3, patch=0.4, mottle=0.4,
                       pat=dict(t="bamboo", size=1.9, line=0.05, b=(0.012, 0.018, 0.005), mb=0, rb=0.46, hb=-0.8)),
    "tg2_dark": dict(base=(0.022, 0.022, 0.022), wear=(0.40, 0.39, 0.37), metal=1, rough=0.44, scratch=0.4, patch=0.5),
    "tg2_brass": dict(base=(0.46, 0.34, 0.15), wear=(0.80, 0.66, 0.40), metal=1, rough=0.34, scratch=0.35, patch=0.4),
    "tg2_grip": dict(base=(0.028, 0.036, 0.014), wear=(0.14, 0.16, 0.08), metal=0, rough=0.70, stipple=0.9, edge=0.4),
    # Baba Yaga (SVD): birch bark and a soot-black hut, red thread
    "by_birch": dict(base=(0.56, 0.52, 0.45), wear=(0.22, 0.17, 0.12), metal=0, rough=0.52, edge=0.7, mottle=0.35, patch=0.7,
                     pat=dict(t="birch", size=1.0, b=(0.030, 0.024, 0.020), mb=0, rb=0.74, hb=-0.7)),
    "by_soot": dict(base=(0.024, 0.021, 0.020), wear=(0.34, 0.30, 0.26), metal=1, rough=0.50, scratch=0.45, patch=0.7, mottle=0.5),
    "by_red": dict(base=(0.085, 0.006, 0.006), wear=(0.34, 0.12, 0.08), metal=0, rough=0.40, edge=0.7, scratch=0.3, patch=0.4),
    "by_bone": dict(base=(0.50, 0.44, 0.34), wear=(0.28, 0.23, 0.17), metal=0, rough=0.46, edge=0.6, mottle=0.4),
    "by_grip": dict(base=(0.030, 0.022, 0.018), wear=(0.14, 0.10, 0.08), metal=0, rough=0.72, stipple=0.9, edge=0.4),
    # Rusalka (SVD): the drowned girl - river-green depth, pale weed, tarnished silver
    "ru_water": dict(base=(0.006, 0.040, 0.040), wear=(0.20, 0.28, 0.27), metal=0, rough=0.14, edge=0.5, scratch=0.2, patch=0.3, mottle=0.4,
                     pat=dict(t="flow", size=1.3, line=0.20, b=(0.13, 0.30, 0.24), b2=(0.022, 0.110, 0.095), mb=0, rb=0.24, hb=0.1)),
    "ru_silver": dict(base=(0.26, 0.28, 0.28), wear=(0.66, 0.68, 0.68), metal=1, rough=0.34, scratch=0.4, mottle=0.9, edge=0.9, patch=0.7),
    "ru_dark": dict(base=(0.016, 0.026, 0.028), wear=(0.38, 0.42, 0.42), metal=1, rough=0.38, scratch=0.35, patch=0.4),
    "ru_grip": dict(base=(0.010, 0.030, 0.030), wear=(0.09, 0.14, 0.14), metal=0, rough=0.66, stipple=0.9, edge=0.4),
    # Leshy (PP-19): lord of the wood - bark and moss, antler
    "le_bark": dict(base=(0.034, 0.022, 0.014), wear=(0.28, 0.21, 0.14), metal=0, rough=0.66, edge=0.7, grain=1.0, mottle=0.7, patch=0.8,
                    pat=dict(t="blotch", size=0.95, soft=True, cols=[(0.016, 0.010, 0.007), (0.040, 0.025, 0.015), (0.024, 0.032, 0.010), (0.042, 0.062, 0.016)])),
    "le_moss": dict(base=(0.042, 0.050, 0.026), wear=(0.30, 0.29, 0.22), metal=1, rough=0.58, scratch=0.4, mottle=0.8, edge=0.9, patch=0.8),
    "le_antler": dict(base=(0.46, 0.37, 0.25), wear=(0.24, 0.17, 0.11), metal=0, rough=0.42, edge=0.6, grain=0.7, mottle=0.4),
    # Volk (PP-19): the grey wolf - fur-grey in strokes, black, a cold steel bolt
    "vk_fur": dict(base=(0.125, 0.130, 0.140), wear=(0.36, 0.37, 0.39), metal=0, rough=0.50, edge=0.7, scratch=0.3, patch=0.4,
                   pat=dict(t="fish", size=0.42, stretch=4.2, line=0.030, quill=False, warp=0.22, b=(0.24, 0.25, 0.27), b2=(0.034, 0.036, 0.041), mb=0, rb=0.56, hb=0.1, dome=1.2)),
    "vk_black": dict(base=(0.020, 0.021, 0.024), wear=(0.38, 0.39, 0.42), metal=1, rough=0.42, scratch=0.4, patch=0.5),
    "vk_steel": dict(base=(0.40, 0.42, 0.45), wear=(0.70, 0.72, 0.75), metal=1, rough=0.28, scratch=0.35, patch=0.3),
    # Yatagarasu (M95): the three-legged crow that shows the way - blue-black feathers, gold
    "yt_feather": dict(base=(0.007, 0.009, 0.016), wear=(0.24, 0.26, 0.32), metal=1, rough=0.26, edge=0.6, scratch=0.2, patch=0.25,
                       pat=dict(t="fish", size=0.90, stretch=2.2, line=0.030, quill=True, b=(0.12, 0.15, 0.24), b2=(0.022, 0.030, 0.062), mb=1, rb=0.30, hb=0.2)),
    "yt_black": dict(base=(0.014, 0.015, 0.019), wear=(0.40, 0.39, 0.40), metal=1, rough=0.36, scratch=0.35, patch=0.35),
    "yt_gold": dict(base=(0.62, 0.44, 0.17), wear=(0.90, 0.74, 0.45), metal=1, rough=0.27, scratch=0.3, patch=0.3),
    "yt_grip": dict(base=(0.014, 0.014, 0.018), wear=(0.10, 0.10, 0.13), metal=0, rough=0.70, stipple=0.9, edge=0.4),
    # Kuchisake (knife): the slit-mouthed woman - a mirror blade with a red edge, white paper grip
    "kc_mirror": dict(base=(0.62, 0.62, 0.64), wear=(0.84, 0.84, 0.86), metal=1, rough=0.12, scratch=0.25, patch=0.15, edge=0.5,
                      pat=dict(t="flow", size=0.9, line=0.14, b=(0.20, 0.008, 0.012), b2=(0.34, 0.06, 0.06), mb=0, rb=0.20, hb=0.0)),
    "kc_paper": dict(base=(0.66, 0.62, 0.56), wear=(0.34, 0.28, 0.24), metal=0, rough=0.60, edge=0.6, mottle=0.3, patch=0.4,
                     pat=dict(t="bolts", size=0.8, line=0.030, b=(0.24, 0.010, 0.014), mb=0, rb=0.5, hb=-0.3)),
    "kc_dark": dict(base=(0.030, 0.010, 0.012), wear=(0.40, 0.24, 0.24), metal=1, rough=0.34, scratch=0.35, patch=0.35),
    # Hikeshi (axe): the Edo fire brigade - indigo coat cloth, white wave, brass
    "hk_indigo": dict(base=(0.012, 0.028, 0.088), wear=(0.26, 0.30, 0.38), metal=0, rough=0.36, edge=0.9, scratch=0.45, patch=0.7,
                      pat=dict(t="seigaiha", size=1.15, line=0.075, b=(0.58, 0.60, 0.62), mb=0, rb=0.44, hb=0.05)),
    "hk_cloth": dict(base=(0.014, 0.030, 0.090), wear=(0.12, 0.16, 0.26), metal=0, rough=0.88, weave=1.0, edge=0.3),
    "hk_ash": dict(base=(0.30, 0.20, 0.11), wear=(0.46, 0.36, 0.24), metal=0, rough=0.48, grain=1.0, edge=0.5),
    "hk_brass": dict(base=(0.54, 0.38, 0.14), wear=(0.86, 0.70, 0.40), metal=1, rough=0.30, scratch=0.4, patch=0.4),
    # Tesso (crowbar): the iron rat - gnawed rust-brown iron, pale teeth marks
    "ts_iron": dict(base=(0.090, 0.048, 0.028), wear=(0.46, 0.38, 0.32), metal=1, rough=0.60, scratch=0.8, mottle=1.0, edge=1.0, patch=1.2,
                    pat=dict(t="crackle", size=0.9, line=0.030, b=(0.32, 0.27, 0.22), mb=1, rb=0.40, hb=-1.0)),
    "ts_wrap": dict(base=(0.12, 0.085, 0.055), wear=(0.26, 0.20, 0.14), metal=0, rough=0.88, weave=1.0, edge=0.3),
    # Ibaraki (kanabo): the demon of the gate - black iron, blood-red lacquer, gold studs
    "ib_red": dict(base=(0.170, 0.007, 0.006), wear=(0.05, 0.020, 0.018), metal=0, rough=0.18, edge=0.7, scratch=0.3, patch=0.5, mottle=0.3,
                   pat=dict(t="crackle", size=1.3, line=0.018, b=(0.66, 0.44, 0.13), mb=1, rb=0.28, hb=0.2)),
    "ib_iron": dict(base=(0.022, 0.018, 0.018), wear=(0.42, 0.34, 0.26), metal=1, rough=0.46, scratch=0.5, patch=0.7, mottle=0.6),
    "ib_gold": dict(base=(0.64, 0.44, 0.15), wear=(0.90, 0.74, 0.44), metal=1, rough=0.30, scratch=0.35, patch=0.35),
    "ib_cord": dict(base=(0.020, 0.018, 0.020), wear=(0.12, 0.10, 0.11), metal=0, rough=0.88, weave=1.0, edge=0.3),
    # Kusanagi (katana): the grass-cutter - old bronze gone green, pale ray skin, white cord
    "ks_bronze": dict(base=(0.33, 0.25, 0.12), wear=(0.68, 0.55, 0.32), metal=1, rough=0.34, scratch=0.25, mottle=0.4, edge=0.6,
                      pat=dict(t="blotch", size=1.1, soft=True, cols=[(0.34, 0.25, 0.12), (0.30, 0.24, 0.13), (0.17, 0.25, 0.18), (0.10, 0.27, 0.21)])),
    "ks_edge": dict(base=(0.66, 0.56, 0.36), wear=(0.90, 0.82, 0.62), metal=1, rough=0.24, scratch=0.2, edge=0.5),
    "ks_patina": dict(base=(0.085, 0.20, 0.155), wear=(0.46, 0.36, 0.20), metal=1, rough=0.56, mottle=0.7, edge=0.9, patch=1.0),
    "ks_white": dict(base=(0.60, 0.57, 0.49), wear=(0.42, 0.40, 0.35), metal=0, rough=0.86, weave=1.0, edge=0.3),
}

# ---------------------------------------------------------------- skins: v3 builder + finish swaps
# map: the builder's original finish -> skin finish. Finishes not listed keep the factory look.
SKINS = {
    # ---- the skins players already have, on the Dec 24 2026 models
    "WS_Marakov_NightOps": dict(mod="makarov", map={"jp_slide": "no_splinter", "jp_bright": "no_black", "jp_brown": "no_grip", "jp_brass": "no_black"}),
    "WS_SMG_Hazard": dict(mod="pm9", map={"jp_park": "hz_stripes", "jp_wood": "hz_stripes", "jp_poly": "hz_black", "grip_stipple": "hz_black"}),
    "WS_SMG_YomiCrimson": dict(mod="pm9", map={"jp_park": "yc_obsidian", "jp_wood": "yc_obsidian", "jp_poly": "yc_obsidian", "jp_steel": "yc_steel", "grip_stipple": "yc_black"}),
    "WS_Judge_SakuraBrass": dict(mod="miroku", map={"jp_raw": "sb_brass", "jp_bright": "sb_brass_plain", "jp_wood": "sb_cherry"}),
    "WS_Rifle_CedarStalker": dict(mod="m1500", map={"jp_od": "cs_cedar", "jp_steel": "cs_parker", "jp_alu": "cs_od"}),
    "WS_Rifle_HisameFrost": dict(mod="m1500", map={"jp_od": "hf_frost", "jp_steel": "hf_sapphire", "jp_alu": "hf_ice", "jp_bright": "hf_stainless"}),
    "WS_USP_Printstream": dict(mod="sfp9", map={"jp_slide": "ps_pearl", "jp_poly": "ps_pearl", "jp_steel": "ps_black", "grip_stipple": "ps_black"}),
    "WS_Shotgun_Damascus": dict(mod="m870", map={"jp_steel": "dm_damascus", "jp_bright": "dm_dark", "jp_wood": "dm_ebony"}),
    "WS_Shotgun_Kagutsuchi": dict(mod="m870", map={"jp_wood": "kg_scales", "jp_steel": "kg_bronze", "jp_bright": "kg_bronze_plain", "jp_poly": "kg_black"}),
    "WS_Shotgun_Hanafubuki": dict(mod="m870", map={"jp_wood": "hn_pearl", "jp_steel": "hn_rosegold", "jp_bright": "hn_rosegold_plain", "jp_poly": "hn_white_poly"}),
    "WS_M4_KitsuneAzure": dict(mod="m4a1", map={"jp_alu": "ka_porcelain", "jp_poly": "ka_indigo", "jp_park": "ka_navy", "grip_stipple": "ka_navy"}),
    "WS_M4_OniShogun": dict(mod="m4a1", map={"jp_alu": "os_vermilion", "jp_poly": "os_urushi", "jp_park": "os_urushi", "jp_steel": "os_nitride", "jp_bright": "os_gold"}),
    "WS_M4_Futsunushi": dict(mod="m4a1", map={"jp_alu": "fu_whitegold", "jp_poly": "fu_porcelain", "jp_park": "fu_jade", "grip_stipple": "fu_jade", "jp_steel": "fu_whitegold_plain", "jp_bright": "fu_whitegold_plain"}),
    "WS_M4_Tenku": dict(mod="m4a1", map={"jp_alu": "tk_white", "jp_poly": "tk_white_poly", "jp_park": "tk_sky", "jp_steel": "tk_gunmetal", "grip_stipple": "tk_sky"}),
    "WS_Magnum_Raijin": dict(mod="m29", map={"jp_slide": "rj_cobalt", "jp_steel": "rj_copper", "jp_bright": "rj_copper", "jp_red": "rj_copper", "jp_wood": "rj_grip"}),
    "WS_Magnum_Amaterasu": dict(mod="m29", map={"jp_slide": "am_gold", "jp_steel": "am_gold", "jp_bright": "am_gold_plain", "jp_red": "am_gold_plain", "jp_wood": "am_pearl"}),
    # ---- two new ones for every new weapon
    "WS_PM9_Kamaitachi": dict(mod="pm9", map={"jp_park": "km_wind", "jp_poly": "km_dark", "jp_wood": "km_dark", "grip_stipple": "km_dark"}),
    "WS_PM9_Tanuki": dict(mod="pm9", map={"jp_park": "tn_bronze", "jp_poly": "tn_brown", "jp_wood": "tn_persimmon", "grip_stipple": "tn_brown"}),
    "WS_SFP9_Karasu": dict(mod="sfp9", map={"jp_slide": "kr_feather", "jp_poly": "kr_black", "grip_stipple": "kr_crimson"}),
    "WS_SFP9_Hagoromo": dict(mod="sfp9", map={"jp_slide": "hg_robe", "jp_poly": "hg_sand", "jp_steel": "hg_gold", "jp_bright": "hg_gold", "grip_stipple": "hg_sand"}),
    "WS_Miroku_Kintsugi": dict(mod="miroku", map={"jp_wood": "kt_urushi", "jp_raw": "kt_iron", "jp_bright": "kt_gold"}),
    "WS_Miroku_Tsuchigumo": dict(mod="miroku", map={"jp_wood": "tg_clay", "jp_raw": "tg_web", "jp_steel": "tg_web"}),
    "WS_M1500_Yamabiko": dict(mod="m1500", map={"jp_od": "yb_camo", "jp_steel": "yb_steel", "jp_alu": "yb_steel"}),
    "WS_M1500_Okuri": dict(mod="m1500", map={"jp_od": "ok_wolf", "jp_steel": "ok_steel", "jp_alu": "ok_steel"}),
    "WS_Type20_Homeland": dict(mod="type20", map={"jp_alu": "jd_camo", "jp_poly": "jd_camo", "jp_polyg": "jd_od", "grip_stipple": "jd_od"}),
    "WS_Type20_Shuten": dict(mod="type20", map={"jp_alu": "sd_red", "jp_poly": "sd_iron", "jp_polyg": "sd_red", "jp_steel": "sd_iron"}),
    "WS_Shovel_Kappa": dict(mod="shovel", map={"jp_od": "kp_green", "jp_oak": "kp_slate", "jp_canvas": "kp_slate"}),
    "WS_Shovel_Daikoku": dict(mod="shovel", map={"jp_od": "dk_brass", "jp_oak": "dk_lacquer", "jp_canvas": "dk_cord", "jp_steel": "dk_lacquer"}),
    # ---- the owner's weapons
    "WS_ASVAL_Yomotsu": dict(mod="val3", map={"polymer_blk": "ym_bone", "grip_stipple": "ym_bone", "plum": "ym_bone", "nitride": "ym_ash", "anodized_blk": "ym_ash", "silencer": "ym_ash"}),
    "WS_ASVAL_Kagura": dict(mod="val3", map={"polymer_blk": "kg2_white", "silencer": "kg2_white", "plum": "kg2_verm", "grip_stipple": "kg2_verm", "wrap_khaki": "kg2_verm"}),
    "WS_Minigun_Raitaro": dict(mod="minigun3", map={"heat": "rt_copper", "paint_box": "rt_night", "cerakote_grey": "rt_night", "anodized_blk": "rt_night", "nitride": "rt_night"}),
    "WS_Minigun_Gashadokuro": dict(mod="minigun3", map={"paint_box": "gd_bone", "cerakote_grey": "gd_bone", "heat": "gd_iron", "anodized_blk": "gd_iron", "nitride": "gd_iron"}),
    "WS_VSS_Tsukuyomi": dict(mod="vss", map={"nitride": "ty_night", "silencer": "ty_moon", "birch": "ty_lacquer", "birch_d": "ty_silver", "plum": "ty_night", "polymer_blk": "ty_poly", "jp_alu": "ty_night", "parker": "ty_silver", "satin": "ty_silver"}),
    "WS_SIG552_Susanoo": dict(mod="sig552", map={"sg_steel": "ss_white", "sg_dark": "ss_black", "sg_polys": "ss_shell", "sg_polyh": "ss_foam", "sg_poly": "ss_poly", "grip_stipple": "ss_poly", "sg_smoke": "ss_smoke", "jp_bright": "ss_sky", "jp_park": "ss_black", "jp_alu": "ss_black", "jp_red": "ss_sky"}),
    "WS_M16_Amaterasu": dict(mod="m16", map={"jp_alu": "az_blue", "jp_poly": "az_flame", "jp_steel": "az_navy", "jp_park": "az_navy", "jp_bright": "az_gold", "grip_stipple": "az_grip"}),
    "WS_AK12M_Takemikazuchi": dict(mod="ak12m", map={"jp_park": "tm_fold", "jp_poly": "tm_lacquer", "jp_steel": "tm_steel", "jp_alu": "tm_steel", "jp_bright": "tm_violet", "grip_stipple": "tm_grip"}),
    # --- Jan 2 2027: AK-12 and QBZ-191
    "WS_AK12_ZharPtitsa": dict(mod="ak12p", map={"jp_park": "zp_ember", "jp_poly": "zp_lacquer", "jp_steel": "zp_steel", "jp_alu": "zp_steel", "jp_bright": "zp_gold", "grip_stipple": "zp_grip"}),
    "WS_AK12_Morozko": dict(mod="ak12p", map={"jp_park": "mz_ice", "jp_poly": "mz_snow", "jp_steel": "mz_steel", "jp_alu": "mz_steel", "jp_bright": "mz_silver", "grip_stipple": "mz_grip"}),
    "WS_QBZ191_Qinglong": dict(mod="qbz191p", map={"jp_park": "ql_bronze", "jp_alu": "ql_bronze", "jp_poly": "ql_scales", "jp_polyg": "ql_scales", "jp_steel": "ql_dark", "jp_bright": "ql_gold", "grip_stipple": "ql_grip"}),
    "WS_QBZ191_Nian": dict(mod="qbz191p", map={"jp_park": "nn_soot", "jp_alu": "nn_soot", "jp_poly": "nn_red", "jp_polyg": "nn_red", "jp_steel": "nn_black", "jp_bright": "nn_gold", "grip_stipple": "nn_grip"}),
    # --- Jan 2 2027: one or two for every weapon that had none
    "WS_STV215_DongSon": dict(mod="stv215p", map={"jp_park": "ds_bronze", "jp_alu": "ds_bronze", "jp_poly": "ds_furn", "jp_polyg": "ds_furn", "jp_steel": "ds_dark", "jp_bright": "ds_gold", "grip_stipple": "ds_grip"}),
    "WS_STV215_ThanhGiong": dict(mod="stv215p", map={"jp_park": "tg2_iron", "jp_alu": "tg2_iron", "jp_poly": "tg2_bamboo", "jp_polyg": "tg2_bamboo", "jp_steel": "tg2_dark", "jp_bright": "tg2_brass", "grip_stipple": "tg2_grip"}),
    "WS_SVD_BabaYaga": dict(mod="svd", map={"jp_polyg": "by_birch", "jp_park": "by_soot", "jp_steel": "by_soot", "jp_alu": "by_soot", "jp_bright": "by_bone", "grip_stipple": "by_grip", "rubber": "by_red"}),
    "WS_SVD_Rusalka": dict(mod="svd", map={"jp_polyg": "ru_water", "jp_park": "ru_silver", "jp_steel": "ru_dark", "jp_alu": "ru_dark", "jp_bright": "ru_silver", "grip_stipple": "ru_grip"}),
    "WS_PP19_Leshy": dict(mod="pp19", map={"jp_poly": "le_bark", "jp_park": "le_moss", "jp_steel": "le_moss", "jp_alu": "le_moss", "jp_bright": "le_antler", "jp_brass": "le_antler"}),
    "WS_PP19_Volk": dict(mod="pp19", map={"jp_poly": "vk_fur", "jp_park": "vk_black", "jp_steel": "vk_black", "jp_alu": "vk_black", "jp_bright": "vk_steel"}),
    "WS_M95_Yatagarasu": dict(mod="m95", map={"jp_od": "yt_feather", "jp_park": "yt_feather", "jp_alu": "yt_black", "jp_poly": "yt_black", "jp_steel": "yt_black", "jp_bright": "yt_gold", "grip_stipple": "yt_grip"}),
    "WS_Knife_Kuchisake": dict(mod="bayonet", map={"jp_blade": "kc_mirror", "jp_od": "kc_paper", "jp_steel": "kc_dark", "jp_bright": "kc_dark"}),
    "WS_Axe_Hikeshi": dict(mod="jaxe", map={"jp_red": "hk_indigo", "jp_forged": "hk_indigo", "jp_oak": "hk_ash", "fabric_black": "hk_cloth", "jp_bright": "hk_brass"}),
    "WS_Kanabo_Ibaraki": dict(mod="kanabo", map={"jp_wood": "ib_red", "jp_iron": "ib_iron", "jp_raw": "ib_gold", "jp_canvas": "ib_cord", "jp_poly": "ib_iron"}),
    "WS_Katana_Muramasa": dict(mod="katana3", map={"blade_ji": "mm_smoke", "blade_ha": "mm_edge", "ito_black": "mm_red", "cord_red": "mm_red"}),
    "WS_Katana_Kusanagi": dict(mod="katana3", map={"blade_ji": "ks_bronze", "blade_ha": "ks_edge", "iron_guard": "ks_patina", "ito_black": "ks_white", "cord_red": "ks_patina"}),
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
        elif t == "fish":                       # (Jan 2 2027) real overlapping scales / feathers in rows along the gun, tips to the rear
            sep = N.new("ShaderNodeSeparateXYZ"); L.new(warp(CO, 2.5, p.get("warp", 0.05)), sep.inputs[0])
            u = mth('DIVIDE', mth('SUBTRACT', sep.outputs[2], mth('ABSOLUTE', sep.outputs[0])), size * IN)
            v_ = mth('ADD', mth('DIVIDE', sep.outputs[1], p.get("dir", 1) * size * IN * 0.25 * p.get("stretch", 1.0)), 400.0)
            row = mth('FLOOR', v_); fv = mth('FRACT', v_); odd = mth('MODULO', row, 2.0)
            def part(shift, dv):
                fu = mth('SUBTRACT', mth('FRACT', mth('ADD', mth('ADD', u, 100.0), mth('MULTIPLY', shift, 0.5))), 0.5)
                f4 = mth('MULTIPLY', fu, 4.0); w_ = mth('ADD', fv, dv)
                return mth('MULTIPLY', mth('SQRT', mth('ADD', mth('MULTIPLY', f4, f4), mth('MULTIPLY', w_, w_))), 0.5), fu
            d1, f1 = part(odd, 0.0); d2, f2 = part(mth('ADD', odd, 1.0), 1.0)
            top = mth('LESS_THAN', d2, 1.0)        # the row in front lies on the next one: you see its round tips
            d_ = lerp(d1, d2, top); fu_ = mth('ABSOLUTE', lerp(f1, f2, top))
            base = mix(ramp(d_, p.get("from", 0.25), 0.95), base, col(p["b2"]))
            mask = ramp(d_, 1.0 - p["line"] * 1.8, 1.0 - p["line"])
            if p.get("quill"): mask = mth('MAXIMUM', mask, mth('MULTIPLY', ramp(fu_, 0.035, 0.018), ramp(d_, 0.95, 0.80)))
            height = mth('ADD', height, mth('MULTIPLY', mth('SUBTRACT', 1.0, d_), p.get("dome", 2.2)))
        elif t in ("drum", "bamboo", "birch", "seigaiha"):   # (Jan 2 2027) drawn on the side of the weapon, folded over its top
            sep = N.new("ShaderNodeSeparateXYZ"); L.new(warp(CO, 2.2, p.get("warp", 0.03)), sep.inputs[0])
            zz = mth('SUBTRACT', sep.outputs[2], mth('ABSOLUTE', sep.outputs[0]))
            U = mth('ADD', mth('DIVIDE', sep.outputs[1], size * IN), 100.0); V = mth('ADD', mth('DIVIDE', zz, size * IN), 100.0)
            def line(x, w_): return ramp(mth('ABSOLUTE', mth('SUBTRACT', x, 0.5)), w_, w_ * 0.5)
            if t == "drum":                     # bands of rings with a point, sawteeth between them
                fu = mth('SUBTRACT', mth('FRACT', U), 0.5); fv = mth('SUBTRACT', mth('FRACT', V), 0.5)
                r = mth('SQRT', mth('ADD', mth('MULTIPLY', fu, fu), mth('MULTIPLY', fv, fv)))
                w_ = p["line"] * 0.42
                mask = ramp(mth('ABSOLUTE', mth('SUBTRACT', r, 0.36)), w_, w_ * 0.5)
                mask = mth('MAXIMUM', mask, ramp(mth('ABSOLUTE', mth('SUBTRACT', r, 0.24)), w_, w_ * 0.5)); mask = mth('MAXIMUM', mask, ramp(r, 0.10, 0.07))
                at = N.new("ShaderNodeMath"); at.operation = 'ARCTAN2'; L.new(fv, at.inputs[0]); L.new(fu, at.inputs[1])
                ray = mth('ABSOLUTE', mth('SINE', mth('MULTIPLY', at.outputs[0], 6.0)))
                mask = mth('MAXIMUM', mask, mth('MULTIPLY', ramp(ray, 0.36, 0.22), mth('MULTIPLY', mth('GREATER_THAN', r, 0.11), mth('LESS_THAN', r, 0.23))))
                mask = mth('MAXIMUM', mask, mth('MULTIPLY', mth('GREATER_THAN', r, 0.40), ramp(mth('ABSOLUTE', mth('SUBTRACT', mth('ABSOLUTE', fv), 0.47)), w_, w_ * 0.5)))
            elif t == "bamboo":                 # canes side by side, a knot now and then
                cane = mth('FLOOR', mth('MULTIPLY', V, 3.2)); cv = mth('FRACT', mth('MULTIPLY', V, 3.2))
                edge_ = mth('ABSOLUTE', mth('SUBTRACT', cv, 0.5)); mask = ramp(edge_, 0.44, 0.49)
                kn = mth('FRACT', mth('ADD', mth('MULTIPLY', U, 0.30), mth('MULTIPLY', cane, 0.37))); mask = mth('MAXIMUM', mask, line(kn, 0.022))
                base = mix(ramp(mth('ABSOLUTE', mth('SUBTRACT', kn, 0.5)), 0.16, 0.0), base, col(tuple(min(c * 1.9, 0.9) for c in k["base"])))
                height = mth('SUBTRACT', height, mth('MULTIPLY', mth('MULTIPLY', edge_, edge_), 9.0))
            elif t == "birch":                  # short dark marks along the grain, darker scars
                mp1 = noise(1.0, 3.0, 0.6, sc=(14.0 / size, 5.0 / size, 40.0 / size)); mask = ramp(mp1, 0.60, 0.68)
                mask = mth('MAXIMUM', mask, mth('MULTIPLY', ramp(noise(3.2 / size, 3.0, 0.55), 0.64, 0.70), 0.9))
            else:                               # sea waves: rings in overlapping half circles
                v4 = mth('MULTIPLY', V, 4.0); row = mth('FLOOR', v4); fv = mth('FRACT', v4); odd = mth('MODULO', row, 2.0)
                def arc(shift, dv):
                    fu = mth('MULTIPLY', mth('SUBTRACT', mth('FRACT', mth('ADD', U, mth('MULTIPLY', shift, 0.5))), 0.5), 4.0); w_ = mth('ADD', fv, dv)
                    return mth('MULTIPLY', mth('SQRT', mth('ADD', mth('MULTIPLY', fu, fu), mth('MULTIPLY', w_, w_))), 0.5)
                d1 = arc(odd, 0.0); d2 = arc(mth('ADD', odd, 1.0), 1.0); top = mth('LESS_THAN', d2, 1.0); d_ = lerp(d1, d2, top)
                w_ = p["line"]; mask = ramp(mth('ABSOLUTE', mth('SUBTRACT', d_, 0.94)), w_, w_ * 0.5)
                for r_ in (0.68, 0.42): mask = mth('MAXIMUM', mask, ramp(mth('ABSOLUTE', mth('SUBTRACT', d_, r_)), w_ * 0.8, w_ * 0.4))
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
