"""
build_potion_roulette_hq_pbr.py — High-Poly Sculpted & Cycles-Baked 4-Map PBR Suite
for The Last Noobian — Shrine Keeper Potion Roulette ("Kegare Cup")

ZERO Neon / ZERO flat-glow parts: every single model has rich procedural Cycles PBR shaders
(wood grain, urushi lacquer, hammered antique brass, woven velvet cloth, washi shoji paper,
wrought iron, embossed leather, aged Oni bone, obsidian crystal, mahogany, rose-bronze,
stitched knit plush fabric) baked via Cycles OPTIX GPU to 4-map PBR atlases:
  <Piece>_color.png (sRGB + baked AO crevices + edge wear)
  <Piece>_normal.png (tangent-space micro-grain & relief normals)
  <Piece>_rough.png (physical roughness variation)
  <Piece>_metal.png (physical metallic mask)

Builds all 9 hero models -> Assets/PotionRoulette_HQ/{fbx,tex,preview,manifest}/
  1. PR_TableStage     (2048px PBR) — Carved cedar/lacquer counter, velvet mat & brass coasters, iron stands, grimoires
  2. PR_BottleShelf    (2048px PBR) — Shrine torii arch back-bar, washi shoji panels, hanging lantern, 40 sculpted bottles
  3. PR_Scoreboard     (1024px PBR) — Cedar/brass frame, slate face, sculpted horned Oni skull + jade eyes, meter tubes
  4. PR_PotionGlass    (1024px PBR) — Edo Kiriko 16-flute cut crystal chalice, hammered gold crest collar, swirled liquid
  5. PR_ShrineBell     (1024px PBR) — Fluted rose-bronze handbell, lotus petal relief, ebony handle & brass finial
  6. PR_JudgeGavel     (1024px PBR) — Lathe-turned mahogany head, riveted brass bands, ribbed grip & pommel
  7. PR_SpiritumBottle (1024px PBR) — 12-faceted obsidian decanter, gold neck braid, wax seal, parchment label, ruby stopper
  8. PR_SpiritLighter  (1024px PBR) — Engraved antique copper-brass flip-lighter, 5-barrel hinge, embossed flame crest
  9. PR_KeeperPlushie  (1024px PBR) — Stitched knit chibi Keeper plushie, pleated dress, obi bow, layered hair & ribbon ears

Run with:
  "D:\\SteamLibrary\\steamapps\\common\\Blender\\blender.exe" --background --factory-startup --python Tools\\build_potion_roulette_hq_pbr.py -- [piece ...]
"""

import bpy
import bmesh
import json
import math
import os
import random
import sys
from mathutils import Euler, Matrix, Vector, noise

ROOT = r"C:\Users\ACER\Documents\TheLastNoobian"
HQ_ROOT = os.path.join(ROOT, "Assets", "PotionRoulette_HQ")
FBX_DIR = os.path.join(HQ_ROOT, "fbx")
TEX_DIR = os.path.join(HQ_ROOT, "tex")
PREV_DIR = os.path.join(HQ_ROOT, "preview")
MAN_DIR = os.path.join(HQ_ROOT, "manifest")
for _d in (FBX_DIR, TEX_DIR, PREV_DIR, MAN_DIR):
    os.makedirs(_d, exist_ok=True)

R = math.radians
TAU = 2.0 * math.pi
# Exact Roblox stud scale matching original meter->stud GLB import (1m = 3.5714 studs)
M2S = 1.0 / 0.28


# ==============================================================================
# SCENE & CYCLES OPTIX GPU SETUP
# ==============================================================================
def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def setup_cycles_optix(samples=16):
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
    return used_gpu


# ==============================================================================
# PROCEDURAL PHYSICAL PBR SHADER LIBRARY (ZERO NEON / ZERO EMISSION)
# ==============================================================================
def _build_base_pbr(name, col_a, col_b, crev, metal, r_lo, r_hi,
                    pattern="noise", scale=8.0, stretch=(1.0, 1.0, 1.0),
                    bump_str=0.28, bump_scale=24.0, ao_dist=0.14, edge_tint=None, edge_amt=0.18):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    N, L = nt.nodes, nt.links
    N.clear()

    out = N.new("ShaderNodeOutputMaterial")
    bsdf = N.new("ShaderNodeBsdfPrincipled")
    L.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = N.new("ShaderNodeTexCoord")
    mp = N.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = stretch
    L.new(tc.outputs["Object"], mp.inputs["Vector"])

    # Primary macro texture pattern (wood grain / weave / hammered metal / noise)
    if pattern == "wood":
        wv = N.new("ShaderNodeTexWave")
        wv.wave_type = 'BANDS'
        wv.bands_direction = 'X'
        wv.wave_profile = 'SIN'
        wv.inputs["Scale"].default_value = scale
        wv.inputs["Distortion"].default_value = 6.5
        wv.inputs["Detail"].default_value = 8.0
        wv.inputs["Detail Scale"].default_value = 2.0
        L.new(mp.outputs["Vector"], wv.inputs["Vector"])
        fac_sock = wv.outputs["Fac"]
    elif pattern == "weave":
        w1 = N.new("ShaderNodeTexWave")
        w1.wave_type = 'BANDS'; w1.bands_direction = 'X'
        w1.inputs["Scale"].default_value = scale; w1.inputs["Distortion"].default_value = 0.8
        L.new(mp.outputs["Vector"], w1.inputs["Vector"])
        w2 = N.new("ShaderNodeTexWave")
        w2.wave_type = 'BANDS'; w2.bands_direction = 'Y'
        w2.inputs["Scale"].default_value = scale; w2.inputs["Distortion"].default_value = 0.8
        L.new(mp.outputs["Vector"], w2.inputs["Vector"])
        mx = N.new("ShaderNodeMath"); mx.operation = 'MULTIPLY'
        L.new(w1.outputs["Fac"], mx.inputs[0]); L.new(w2.outputs["Fac"], mx.inputs[1])
        fac_sock = mx.outputs["Value"]
    elif pattern == "hammered":
        vor = N.new("ShaderNodeTexVoronoi")
        vor.feature = 'SMOOTH_F1'
        vor.inputs["Scale"].default_value = scale
        L.new(mp.outputs["Vector"], vor.inputs["Vector"])
        fac_sock = vor.outputs["Distance"]
    else:
        nz = N.new("ShaderNodeTexNoise")
        nz.inputs["Scale"].default_value = scale
        nz.inputs["Detail"].default_value = 9.0
        nz.inputs["Roughness"].default_value = 0.62
        L.new(mp.outputs["Vector"], nz.inputs["Vector"])
        fac_sock = nz.outputs["Fac"]

    cr = N.new("ShaderNodeValToRGB")
    cr.color_ramp.elements[0].position = 0.25
    cr.color_ramp.elements[0].color = (*col_a, 1.0)
    cr.color_ramp.elements[1].position = 0.78
    cr.color_ramp.elements[1].color = (*col_b, 1.0)
    L.new(fac_sock, cr.inputs["Fac"])

    # Baked Ambient Occlusion crevice darkening
    ao = N.new("ShaderNodeAmbientOcclusion")
    ao.samples = 16
    ao.inputs["Distance"].default_value = ao_dist
    inv = N.new("ShaderNodeMath"); inv.operation = 'SUBTRACT'; inv.inputs[0].default_value = 1.0
    L.new(ao.outputs["AO"], inv.inputs[1])
    pw = N.new("ShaderNodeMath"); pw.operation = 'POWER'; pw.inputs[1].default_value = 1.35
    L.new(inv.outputs["Value"], pw.inputs[0])

    mix_ao = N.new("ShaderNodeMix"); mix_ao.data_type = 'RGBA'
    L.new(pw.outputs["Value"], mix_ao.inputs[0])
    L.new(cr.outputs["Color"], mix_ao.inputs[6])
    mix_ao.inputs[7].default_value = (*crev, 1.0)
    color_out = mix_ao.outputs[2]

    # Subtle Geometry Pointiness edge highlight (real physical wear on lacquer/brass/stone!)
    if edge_tint is not None and edge_amt > 0.0:
        geo = N.new("ShaderNodeNewGeometry")
        pramp = N.new("ShaderNodeMapRange")
        pramp.inputs["From Min"].default_value = 0.52
        pramp.inputs["From Max"].default_value = 0.64
        pramp.inputs["To Min"].default_value = 0.0
        pramp.inputs["To Max"].default_value = edge_amt
        L.new(geo.outputs["Pointiness"], pramp.inputs["Value"])
        mix_e = N.new("ShaderNodeMix"); mix_e.data_type = 'RGBA'
        L.new(pramp.outputs["Result"], mix_e.inputs[0])
        L.new(color_out, mix_e.inputs[6])
        mix_e.inputs[7].default_value = (*edge_tint, 1.0)
        color_out = mix_e.outputs[2]

    L.new(color_out, bsdf.inputs["Base Color"])

    # Roughness variation from macro + micro noise
    mr = N.new("ShaderNodeMapRange")
    mr.inputs["To Min"].default_value = r_lo
    mr.inputs["To Max"].default_value = r_hi
    L.new(fac_sock, mr.inputs["Value"])
    L.new(mr.outputs["Result"], bsdf.inputs["Roughness"])

    bsdf.inputs["Metallic"].default_value = metal

    # Multi-scale Bump -> Normal
    nz_fine = N.new("ShaderNodeTexNoise")
    nz_fine.inputs["Scale"].default_value = bump_scale
    nz_fine.inputs["Detail"].default_value = 10.0
    nz_fine.inputs["Roughness"].default_value = 0.65
    L.new(mp.outputs["Vector"], nz_fine.inputs["Vector"])

    mix_h = N.new("ShaderNodeMath"); mix_h.operation = 'ADD'
    m1 = N.new("ShaderNodeMath"); m1.operation = 'MULTIPLY'; m1.inputs[1].default_value = 0.65
    m2 = N.new("ShaderNodeMath"); m2.operation = 'MULTIPLY'; m2.inputs[1].default_value = 0.35
    L.new(fac_sock, m1.inputs[0]); L.new(nz_fine.outputs["Fac"], m2.inputs[0])
    L.new(m1.outputs["Value"], mix_h.inputs[0]); L.new(m2.outputs["Value"], mix_h.inputs[1])

    bp = N.new("ShaderNodeBump")
    bp.inputs["Strength"].default_value = bump_str
    bp.inputs["Distance"].default_value = 0.015
    L.new(mix_h.outputs["Value"], bp.inputs["Height"])
    L.new(bp.outputs["Normal"], bsdf.inputs["Normal"])
    return m


def make_materials():
    return {
        # Rich charred dark cedar & warm hinoki timber
        "cedar_dark":   _build_base_pbr("M_CedarDark",  (0.052, 0.028, 0.018), (0.115, 0.062, 0.036), (0.014, 0.008, 0.006),
                                        0.02, 0.36, 0.62, "wood", 7.5, (1.0, 4.5, 1.0), 0.36, 26.0, 0.20, (0.18, 0.11, 0.07), 0.20),
        "hinoki_warm":  _build_base_pbr("M_HinokiWarm", (0.145, 0.076, 0.038), (0.265, 0.148, 0.076), (0.045, 0.022, 0.012),
                                        0.02, 0.28, 0.50, "wood", 6.5, (4.2, 1.0, 1.0), 0.30, 22.0, 0.18, (0.34, 0.21, 0.12), 0.18),
        "ebony":        _build_base_pbr("M_EbonyWood",  (0.030, 0.022, 0.020), (0.072, 0.050, 0.042), (0.008, 0.006, 0.006),
                                        0.04, 0.24, 0.44, "wood", 10.0, (1.0, 1.0, 4.5), 0.22, 30.0, 0.12, (0.14, 0.11, 0.09), 0.22),
        "mahogany":     _build_base_pbr("M_Mahogany",   (0.24, 0.052, 0.048),  (0.44, 0.115, 0.088),  (0.07, 0.014, 0.014),
                                        0.04, 0.22, 0.42, "wood", 9.0, (3.5, 1.0, 1.0), 0.26, 28.0, 0.12, (0.56, 0.22, 0.15), 0.20),
        # Urushi vermilion lacquer (satin-glossy traditional Japanese lacquerware!)
        "lacquer_red":  _build_base_pbr("M_LacquerRed", (0.38, 0.038, 0.032),  (0.56, 0.068, 0.052),  (0.11, 0.012, 0.012),
                                        0.05, 0.16, 0.30, "noise", 12.0, (1, 1, 1), 0.12, 36.0, 0.16, (0.72, 0.24, 0.16), 0.22),
        # Metals: antique hammered brass, brushed gold, rose-bronze, wrought iron, copper
        "brass":        _build_base_pbr("M_AntBrass",   (0.54, 0.38, 0.14),    (0.82, 0.62, 0.25),    (0.16, 0.11, 0.04),
                                        0.92, 0.22, 0.44, "hammered", 18.0, (1, 1, 1), 0.24, 42.0, 0.14, (0.94, 0.80, 0.44), 0.26),
        "gold_inlay":   _build_base_pbr("M_GoldInlay",  (0.72, 0.54, 0.18),    (0.95, 0.78, 0.34),    (0.26, 0.18, 0.06),
                                        0.95, 0.18, 0.34, "noise", 16.0, (1, 1, 1), 0.16, 40.0, 0.10, (1.0, 0.90, 0.58), 0.22),
        "rose_bronze":  _build_base_pbr("M_RoseBronze", (0.56, 0.34, 0.36),    (0.84, 0.58, 0.56),    (0.18, 0.09, 0.10),
                                        0.88, 0.20, 0.38, "hammered", 22.0, (1, 1, 1), 0.22, 46.0, 0.12, (0.94, 0.76, 0.72), 0.26),
        "copper":       _build_base_pbr("M_AntCopper",  (0.46, 0.22, 0.14),    (0.72, 0.40, 0.26),    (0.14, 0.07, 0.05),
                                        0.90, 0.24, 0.46, "hammered", 20.0, (1, 1, 1), 0.24, 44.0, 0.10, (0.88, 0.60, 0.42), 0.28),
        "iron":         _build_base_pbr("M_WroughtIron",(0.075, 0.078, 0.088), (0.165, 0.168, 0.182), (0.025, 0.022, 0.024),
                                        0.86, 0.36, 0.62, "hammered", 16.0, (1, 1, 1), 0.36, 38.0, 0.16, (0.30, 0.31, 0.34), 0.26),
        # Textiles, paper, slate, leather, bone, gemstones (ZERO NEON!)
        "velvet":       _build_base_pbr("M_VelvetCloth",(0.048, 0.028, 0.072), (0.095, 0.058, 0.138), (0.015, 0.008, 0.024),
                                        0.0, 0.78, 0.94, "weave", 48.0, (1, 1, 1), 0.28, 64.0, 0.12, (0.16, 0.10, 0.22), 0.15),
        "washi":        _build_base_pbr("M_WashiPaper", (0.72, 0.56, 0.44),    (0.88, 0.74, 0.60),    (0.40, 0.26, 0.22),
                                        0.0, 0.68, 0.86, "noise", 14.0, (2.2, 1.0, 0.8), 0.22, 48.0, 0.24, None, 0.0),
        "slate":        _build_base_pbr("M_ChalkSlate", (0.040, 0.042, 0.048), (0.078, 0.082, 0.092), (0.018, 0.018, 0.022),
                                        0.02, 0.68, 0.86, "noise", 12.0, (1, 1, 1), 0.22, 38.0, 0.12, None, 0.0),
        "leather_red":  _build_base_pbr("M_LeatherRed", (0.28, 0.038, 0.036),  (0.44, 0.072, 0.062),  (0.08, 0.012, 0.012),
                                        0.0, 0.52, 0.74, "noise", 22.0, (1, 1, 1), 0.30, 52.0, 0.12, (0.56, 0.16, 0.12), 0.20),
        "leather_ink":  _build_base_pbr("M_LeatherInk", (0.045, 0.055, 0.098), (0.092, 0.112, 0.175), (0.014, 0.016, 0.030),
                                        0.0, 0.54, 0.76, "noise", 22.0, (1, 1, 1), 0.30, 52.0, 0.12, (0.18, 0.20, 0.28), 0.20),
        "paper":        _build_base_pbr("M_AgedPaper",  (0.60, 0.51, 0.36),    (0.80, 0.71, 0.54),    (0.32, 0.25, 0.16),
                                        0.0, 0.74, 0.90, "wood", 24.0, (1.0, 1.0, 6.0), 0.26, 48.0, 0.10, None, 0.0),
        "wax_crimson":  _build_base_pbr("M_WaxCrimson", (0.46, 0.028, 0.052),  (0.68, 0.065, 0.098),  (0.14, 0.008, 0.016),
                                        0.02, 0.28, 0.44, "noise", 16.0, (1, 1, 1), 0.24, 34.0, 0.08, (0.82, 0.16, 0.20), 0.18),
        # Oni skull bone, dark striated horn, polished jade gemstone eyes
        "oni_bone":     _build_base_pbr("M_OniBone",    (0.20, 0.175, 0.185),  (0.38, 0.34, 0.33),    (0.05, 0.042, 0.048),
                                        0.05, 0.44, 0.72, "noise", 11.0, (1, 1, 1), 0.38, 36.0, 0.14, (0.54, 0.50, 0.46), 0.24),
        "oni_horn":     _build_base_pbr("M_OniHorn",    (0.065, 0.050, 0.058), (0.155, 0.122, 0.130), (0.018, 0.014, 0.018),
                                        0.08, 0.34, 0.58, "wood", 18.0, (1.0, 1.0, 4.0), 0.42, 34.0, 0.12, (0.28, 0.24, 0.24), 0.22),
        "jade_gem":     _build_base_pbr("M_JadeGem",    (0.08, 0.44, 0.24),    (0.24, 0.82, 0.46),    (0.02, 0.14, 0.08),
                                        0.10, 0.08, 0.18, "noise", 14.0, (1, 1, 1), 0.10, 26.0, 0.08, (0.52, 0.96, 0.66), 0.25),
        # Bottles & glass (rich glossy stained glass / obsidian crystal, ZERO neon!)
        "obsidian":     _build_base_pbr("M_Obsidian",   (0.06, 0.022, 0.042),  (0.16, 0.048, 0.095),  (0.015, 0.005, 0.012),
                                        0.18, 0.08, 0.18, "noise", 12.0, (1, 1, 1), 0.14, 30.0, 0.10, (0.34, 0.12, 0.24), 0.28),
        "ruby_gem":     _build_base_pbr("M_RubyCrystal",(0.48, 0.025, 0.085),  (0.84, 0.090, 0.20),   (0.14, 0.008, 0.025),
                                        0.14, 0.06, 0.16, "noise", 16.0, (1, 1, 1), 0.12, 28.0, 0.08, (0.98, 0.34, 0.44), 0.30),
        "bot_plum":     _build_base_pbr("M_BotPlum",    (0.36, 0.065, 0.24),   (0.68, 0.145, 0.44),   (0.10, 0.018, 0.07),
                                        0.12, 0.08, 0.20, "noise", 10.0, (1, 1, 1), 0.10, 24.0, 0.10, (0.86, 0.34, 0.62), 0.24),
        "bot_amethyst": _build_base_pbr("M_BotAmethyst",(0.18, 0.075, 0.42),   (0.38, 0.175, 0.72),   (0.05, 0.020, 0.14),
                                        0.12, 0.08, 0.20, "noise", 10.0, (1, 1, 1), 0.10, 24.0, 0.10, (0.58, 0.36, 0.88), 0.24),
        "bot_amber":    _build_base_pbr("M_BotAmber",   (0.46, 0.19, 0.04),    (0.78, 0.38, 0.10),    (0.14, 0.05, 0.01),
                                        0.12, 0.08, 0.20, "noise", 10.0, (1, 1, 1), 0.10, 24.0, 0.10, (0.94, 0.62, 0.24), 0.24),
        "cork":         _build_base_pbr("M_Cork",       (0.42, 0.28, 0.16),    (0.62, 0.45, 0.28),    (0.18, 0.11, 0.06),
                                        0.0, 0.78, 0.94, "noise", 34.0, (1, 1, 1), 0.44, 62.0, 0.08, None, 0.0),
        # Plushie stitched fabrics (knit skin, pink plush fleece, navy shrine dress, crimson silk bow, glossy eyes)
        "plush_pink":   _build_base_pbr("M_PlushPink",  (0.76, 0.38, 0.52),    (0.94, 0.58, 0.70),    (0.44, 0.18, 0.28),
                                        0.0, 0.76, 0.92, "weave", 44.0, (1, 1, 1), 0.28, 60.0, 0.10, (0.98, 0.72, 0.80), 0.14),
        "plush_skin":   _build_base_pbr("M_PlushSkin",  (0.84, 0.68, 0.60),    (0.96, 0.84, 0.76),    (0.58, 0.42, 0.36),
                                        0.0, 0.72, 0.88, "weave", 54.0, (1, 1, 1), 0.20, 64.0, 0.10, None, 0.0),
        "plush_dress":  _build_base_pbr("M_PlushDress", (0.10, 0.09, 0.15),    (0.19, 0.17, 0.26),    (0.035, 0.030, 0.055),
                                        0.0, 0.76, 0.92, "weave", 46.0, (1, 1, 1), 0.28, 58.0, 0.12, (0.28, 0.26, 0.36), 0.14),
        "plush_white":  _build_base_pbr("M_PlushWhite", (0.78, 0.75, 0.70),    (0.94, 0.92, 0.88),    (0.50, 0.46, 0.42),
                                        0.0, 0.74, 0.90, "weave", 52.0, (1, 1, 1), 0.22, 60.0, 0.08, None, 0.0),
        "plush_bow":    _build_base_pbr("M_PlushBow",   (0.52, 0.045, 0.075),  (0.76, 0.10, 0.14),    (0.18, 0.015, 0.025),
                                        0.05, 0.38, 0.56, "weave", 60.0, (1, 1, 1), 0.18, 56.0, 0.08, (0.88, 0.24, 0.28), 0.16),
        "plush_eye":    _build_base_pbr("M_PlushEye",   (0.06, 0.025, 0.055),  (0.16, 0.07, 0.14),    (0.02, 0.01, 0.02),
                                        0.08, 0.08, 0.18, "noise", 16.0, (1, 1, 1), 0.06, 20.0, 0.05, None, 0.0),
        # Glossy liquid & crystal glass (for PotionGlass & Scoreboard tubes — ZERO neon!)
        "crystal_glass": _build_base_pbr("M_CrystalGlass",(0.86, 0.90, 0.96),  (0.98, 0.99, 1.0),     (0.60, 0.66, 0.76),
                                        0.06, 0.05, 0.12, "noise", 12.0, (1, 1, 1), 0.08, 22.0, 0.06, None, 0.0),
        "elixir_liq":   _build_base_pbr("M_ElixirLiq",  (0.74, 0.24, 0.50),    (0.96, 0.44, 0.70),    (0.42, 0.12, 0.28),
                                        0.04, 0.08, 0.18, "noise", 14.0, (1, 1, 1), 0.16, 28.0, 0.06, None, 0.0),
        "elixir_foam":  _build_base_pbr("M_ElixirFoam", (0.86, 0.72, 0.80),    (0.98, 0.90, 0.94),    (0.64, 0.50, 0.58),
                                        0.0, 0.24, 0.42, "hammered", 36.0, (1, 1, 1), 0.30, 56.0, 0.06, None, 0.0),
        "tube_plum":    _build_base_pbr("M_TubePlum",   (0.56, 0.12, 0.48),    (0.86, 0.26, 0.74),    (0.24, 0.05, 0.20),
                                        0.08, 0.10, 0.22, "noise", 12.0, (1, 1, 1), 0.10, 26.0, 0.06, None, 0.0),
        "tube_jade":    _build_base_pbr("M_TubeJade",   (0.10, 0.52, 0.26),    (0.24, 0.86, 0.46),    (0.04, 0.22, 0.10),
                                        0.08, 0.10, 0.22, "noise", 12.0, (1, 1, 1), 0.10, 26.0, 0.06, None, 0.0),
    }


# ==============================================================================
# HIGH-POLY GEOMETRY BUILDER HELPERS (authored in meters, scaled to studs at export)
# ==============================================================================
def smooth_obj(o, auto_angle_deg=None):
    for p in o.data.polygons:
        p.use_smooth = True


def add_box(name, loc, dim, mat, rot=(0, 0, 0), bevel=0.012, segs=3):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=[R(a) for a in rot])
    o = bpy.context.active_object
    o.name = name
    o.scale = dim
    bpy.ops.object.transform_apply(scale=True)
    if bevel > 0:
        b = o.modifiers.new("Bevel", 'BEVEL')
        b.width = min(bevel, min(dim) * 0.34)
        b.segments = segs
        bpy.ops.object.modifier_apply(modifier=b.name)
    smooth_obj(o)
    o.data.materials.append(mat)
    return o


def add_cyl(name, loc, r1, r2, depth, mat, rot=(0, 0, 0), verts=32, bevel=0.0):
    bpy.ops.mesh.primitive_cone_add(
        vertices=verts, radius1=r1, radius2=r2, depth=depth,
        location=loc, rotation=[R(a) for a in rot],
    )
    o = bpy.context.active_object
    o.name = name
    if bevel > 0:
        b = o.modifiers.new("Bevel", 'BEVEL')
        b.width = min(bevel, min(r1 if r1 > 0 else r2, depth) * 0.3)
        b.segments = 2
        bpy.ops.object.modifier_apply(modifier=b.name)
    smooth_obj(o)
    o.data.materials.append(mat)
    return o


def add_sphere(name, loc, r, mat, scale=(1, 1, 1), rot=(0, 0, 0), segs=28, rings=18):
    bpy.ops.mesh.primitive_uv_sphere_add(
        segments=segs, ring_count=rings, radius=r,
        location=loc, rotation=[R(a) for a in rot],
    )
    o = bpy.context.active_object
    o.name = name
    o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    smooth_obj(o)
    o.data.materials.append(mat)
    return o


def add_torus(name, loc, maj_r, min_r, mat, rot=(0, 0, 0), maj_seg=36, min_seg=14, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_torus_add(
        major_segments=maj_seg, minor_segments=min_seg,
        major_radius=maj_r, minor_radius=min_r,
        location=loc, rotation=[R(a) for a in rot],
    )
    o = bpy.context.active_object
    o.name = name
    if scale != (1, 1, 1):
        o.scale = scale
        bpy.ops.object.transform_apply(scale=True)
    smooth_obj(o)
    o.data.materials.append(mat)
    return o


def add_lathe(name, profile_rz, loc, mat, segs=36, cap_bottom=True, cap_top=True,
              flute_n=0, flute_amp=0.0, rot=(0, 0, 0), smooth=True):
    bm = bmesh.new()
    rings = []
    for r, z in profile_rz:
        ring = []
        for i in range(segs):
            ang = TAU * i / segs
            rr = r * (1.0 + flute_amp * math.cos(flute_n * ang)) if (flute_n > 0 and r > 1e-4) else r
            ring.append(bm.verts.new((rr * math.cos(ang), rr * math.sin(ang), z)))
        rings.append(ring)
    for k in range(len(rings) - 1):
        r0, r1 = rings[k], rings[k + 1]
        for i in range(segs):
            ni = (i + 1) % segs
            bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))
    if cap_bottom and profile_rz[0][0] > 1e-4:
        bm.faces.new(list(reversed(rings[0])))
    if cap_top and profile_rz[-1][0] > 1e-4:
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name + "_m")
    bm.to_mesh(mesh)
    bm.free()
    o = bpy.data.objects.new(name, mesh)
    o.location = loc
    o.rotation_euler = [R(a) for a in rot]
    bpy.context.collection.objects.link(o)
    if smooth:
        smooth_obj(o)
    o.data.materials.append(mat)
    return o


def add_tube(name, pts, radii, mat, segs=16, cap0=True, cap1=True, rib_amp=0.0, rib_freq=0.0):
    """Swept circular cross-section tube along a 3D polyline (for curved horns, braids, bows)."""
    bm = bmesh.new()
    rings = []
    npts = len(pts)
    prev_u = None
    for idx, p in enumerate(pts):
        pv = Vector(p)
        if idx == 0:
            tang = (Vector(pts[1]) - pv).normalized()
        elif idx == npts - 1:
            tang = (pv - Vector(pts[-2])).normalized()
        else:
            tang = (Vector(pts[idx + 1]) - Vector(pts[idx - 1])).normalized()
        if prev_u is None:
            ref = Vector((0, 0, 1)) if abs(tang.z) < 0.9 else Vector((1, 0, 0))
            u = tang.cross(ref).normalized()
        else:
            u = (prev_u - tang * prev_u.dot(tang)).normalized()
        v = tang.cross(u).normalized()
        prev_u = u
        r = radii[idx] if isinstance(radii, (list, tuple)) else radii
        if rib_amp > 0 and rib_freq > 0:
            t = idx / max(1, npts - 1)
            r = r * (1.0 + rib_amp * math.sin(t * rib_freq * TAU))
        ring = []
        for s in range(segs):
            a = TAU * s / segs
            pos = pv + (u * math.cos(a) + v * math.sin(a)) * r
            ring.append(bm.verts.new(pos))
        rings.append(ring)
    for k in range(len(rings) - 1):
        r0, r1 = rings[k], rings[k + 1]
        for s in range(segs):
            ns = (s + 1) % segs
            bm.faces.new((r0[s], r0[ns], r1[ns], r1[s]))
    if cap0:
        bm.faces.new(list(reversed(rings[0])))
    if cap1:
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name + "_m")
    bm.to_mesh(mesh)
    bm.free()
    o = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(o)
    smooth_obj(o)
    o.data.materials.append(mat)
    return o


def join_objects(objs, name):
    objs = [o for o in objs if o is not None]
    if not objs:
        return None
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    res = bpy.context.active_object
    res.name = name
    res.data.name = name
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    bpy.ops.object.select_all(action='DESELECT')
    return res


def _tri_count(o):
    return sum(max(0, len(p.vertices) - 2) for p in o.data.polygons)


def enforce_poly_cap(o, max_tris=18500):
    t = _tri_count(o)
    if t <= max_tris:
        return t
    mod = o.modifiers.new("PolyCap", 'DECIMATE')
    mod.ratio = max(0.08, min(0.99, (max_tris * 0.95) / float(t)))
    bpy.ops.object.select_all(action='DESELECT')
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier=mod.name)
    return _tri_count(o)


# ==============================================================================
# CYCLES OPTIX 4-MAP PBR BAKING, FBX EXPORT & STUDIO PREVIEW RENDERER
# ==============================================================================
def unwrap_and_bake_pbr(piece_name, objs, tex_size=1024, skip_bake_names=()):
    """Unwrap all bakeable MeshParts into one shared UV atlas and Cycles-bake 4 PBR maps."""
    bake_objs = [o for o in objs if o.name not in skip_bake_names]
    if not bake_objs:
        return {}

    # 1. Scale entire scene from meters -> Roblox studs BEFORE baking so AO distances & export match 1:1!
    for o in objs:
        o.location = o.location * M2S
        o.scale = o.scale * M2S
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

    # Cap triangles per MeshPart (<18.5k) before UV unwrap
    for o in objs:
        enforce_poly_cap(o, 18000)

    # 2. Smart UV Project + Pack Islands across all bake_objs into unified 0..1 atlas
    bpy.ops.object.select_all(action='DESELECT')
    for o in bake_objs:
        o.select_set(True)
        if not o.data.uv_layers:
            o.data.uv_layers.new(name="UVMap")
    bpy.context.view_layer.objects.active = bake_objs[0]
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=R(62), island_margin=0.008, area_weight=0.0, correct_aspect=True, scale_to_bounds=False)
    bpy.ops.uv.pack_islands(margin=0.005)
    bpy.ops.object.mode_set(mode='OBJECT')

    # Also ensure non-baked objects (like transparent GlassOuter) have clean UVs
    for o in objs:
        if o.name in skip_bake_names:
            bpy.ops.object.select_all(action='DESELECT')
            o.select_set(True)
            if not o.data.uv_layers:
                o.data.uv_layers.new(name="UVMap")
            bpy.context.view_layer.objects.active = o
            bpy.ops.object.mode_set(mode='EDIT')
            bpy.ops.mesh.select_all(action='SELECT')
            bpy.ops.uv.smart_project(angle_limit=R(66), island_margin=0.01)
            bpy.ops.object.mode_set(mode='OBJECT')

    # 3. Cycles OPTIX GPU 4-map PBR bake
    setup_cycles_optix(samples=16)
    scn = bpy.context.scene
    scn.render.bake.use_selected_to_active = False
    scn.render.bake.margin = 6
    scn.render.bake.use_clear = True

    mats = list({m for o in bake_objs for m in o.data.materials if m and m.use_nodes})
    paths = {}

    def run_bake(suffix, bake_type, colorspace, pass_filter=None):
        img = bpy.data.images.new(f"{piece_name}_{suffix}", width=tex_size, height=tex_size, alpha=False)
        img.colorspace_settings.name = colorspace
        tmp_nodes = []
        for m in mats:
            nt = m.node_tree
            node = nt.nodes.new("ShaderNodeTexImage")
            node.image = img
            for nd in nt.nodes:
                nd.select = False
            node.select = True
            nt.nodes.active = node
            tmp_nodes.append((nt, node))

        bpy.ops.object.select_all(action='DESELECT')
        for o in bake_objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = bake_objs[0]

        if pass_filter is not None:
            bpy.ops.object.bake(type=bake_type, pass_filter=pass_filter)
        else:
            bpy.ops.object.bake(type=bake_type)

        out_path = os.path.join(TEX_DIR, f"{piece_name}_{suffix}.png")
        img.filepath_raw = out_path
        img.file_format = 'PNG'
        img.save()
        paths[suffix] = out_path

        for nt, node in tmp_nodes:
            nt.nodes.remove(node)
        return out_path

    # Bake Color (with procedural grain + baked AO + edge wear), Normal, Roughness, Metalness
    run_bake("color", "DIFFUSE", "sRGB", pass_filter={'COLOR'})
    run_bake("normal", "NORMAL", "Non-Color")
    run_bake("rough", "ROUGHNESS", "Non-Color")

    saved_links = []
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
        saved_links.append((nt, out_nd, old_from, em))
    run_bake("metal", "EMIT", "Non-Color")
    for nt, out_nd, old_from, em in saved_links:
        if old_from:
            nt.links.new(old_from, out_nd.inputs["Surface"])
        nt.nodes.remove(em)

    # 4. Replace multi-material slots on bake_objs with ONE unified baked PBR material
    #    (so Roblox FBX imports clean single-material MeshParts with zero _mesh2 splitting!)
    baked_mat = bpy.data.materials.new(f"{piece_name}_BakedPBR")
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

    for o in bake_objs:
        o.data.materials.clear()
        o.data.materials.append(baked_mat)

    return paths


def export_fbx(piece_name, objs):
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
        embed_textures=False,
    )
    return out_fbx


def render_preview(piece_name, objs, cam_dir=(-0.48, -1.0, 0.42), dist_mult=2.25, res=(960, 720), samples=36):
    setup_cycles_optix(samples=samples)
    scn = bpy.context.scene
    scn.render.resolution_x, scn.render.resolution_y = res
    scn.render.resolution_percentage = 100
    scn.render.film_transparent = False

    pts = [o.matrix_world @ Vector(b) for o in objs for b in o.bound_box]
    mn = Vector((min(v.x for v in pts), min(v.y for v in pts), min(v.z for v in pts)))
    mx = Vector((max(v.x for v in pts), max(v.y for v in pts), max(v.z for v in pts)))
    ctr = (mn + mx) * 0.5
    ext = (mx - mn).length
    dist = max(1.2, ext * dist_mult * 0.60)

    if not scn.world:
        scn.world = bpy.data.worlds.new("PrevWorld")
    scn.world.use_nodes = True
    bg = scn.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.042, 0.036, 0.048, 1.0)
        bg.inputs[1].default_value = 0.85

    lights = []
    def add_area(name, loc, target, energy, color, size):
        ld = bpy.data.lights.new(name, 'AREA')
        ld.energy = energy; ld.color = color; ld.size = size
        lo = bpy.data.objects.new(name, ld)
        scn.collection.objects.link(lo)
        lo.location = loc
        lo.rotation_euler = (target - loc).normalized().to_track_quat('-Z', 'Y').to_euler()
        lights.append(lo)

    s = max(0.8, ext * 0.5)
    # Warm candlelit Japanese izakaya studio lighting (amber key, subtle cool rim, soft warm fill)
    add_area("KeyL",  ctr + Vector((-1.3 * s, -1.6 * s, 1.7 * s)), ctr, 85 * s * s, (1.0, 0.90, 0.78), 1.4 * s)
    add_area("RimL",  ctr + Vector((1.5 * s,  1.4 * s, 1.2 * s)),  ctr, 64 * s * s, (0.76, 0.84, 1.0), 1.2 * s)
    add_area("FillL", ctr + Vector((1.4 * s, -1.2 * s, 0.4 * s)),  ctr, 32 * s * s, (1.0, 0.82, 0.68), 1.8 * s)

    bpy.ops.mesh.primitive_plane_add(size=max(12.0, ext * 6.0), location=(ctr.x, ctr.y, mn.z - 0.02))
    floor = bpy.context.active_object
    fmat = bpy.data.materials.new("_PrevFloor")
    fmat.use_nodes = True
    fbsdf = fmat.node_tree.nodes.get("Principled BSDF")
    fbsdf.inputs["Base Color"].default_value = (0.045, 0.040, 0.048, 1.0)
    fbsdf.inputs["Roughness"].default_value = 0.58
    floor.data.materials.append(fmat)

    cam_d = bpy.data.cameras.new("PrevCam")
    cam_d.lens = 50
    cam = bpy.data.objects.new("PrevCam", cam_d)
    scn.collection.objects.link(cam)
    d = Vector(cam_dir).normalized()
    cam.location = ctr + d * dist
    cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
    scn.camera = cam

    try:
        scn.view_settings.view_transform = 'AgX'
        scn.view_settings.look = 'AgX - Medium High Contrast'
    except Exception:
        scn.view_settings.view_transform = 'Filmic'

    out_png = os.path.join(PREV_DIR, f"{piece_name}.png")
    scn.render.filepath = out_png
    bpy.ops.render.render(write_still=True)

    for lo in lights:
        bpy.data.objects.remove(lo, do_unlink=True)
    bpy.data.objects.remove(floor, do_unlink=True)
    bpy.data.objects.remove(cam, do_unlink=True)
    return out_png


def finalize(piece_name, objs, tex_size=1024, skip_bake_names=(), cam_dir=(-0.48, -1.0, 0.42), dist_mult=2.25):
    tex = unwrap_and_bake_pbr(piece_name, objs, tex_size=tex_size, skip_bake_names=skip_bake_names)
    fbx = export_fbx(piece_name, objs)
    prev = render_preview(piece_name, objs, cam_dir=cam_dir, dist_mult=dist_mult)

    pts = [o.matrix_world @ Vector(b) for o in objs for b in o.bound_box]
    mn = [round(min(v[i] for v in pts), 3) for i in range(3)]
    mx = [round(max(v[i] for v in pts), 3) for i in range(3)]
    sz = [round(mx[i] - mn[i], 3) for i in range(3)]
    part_meta = {o.name: {"tris": _tri_count(o), "baked": o.name not in skip_bake_names} for o in objs}
    man = {
        "name": piece_name,
        "total_tris": sum(v["tris"] for v in part_meta.values()),
        "max_part_tris": max((v["tris"] for v in part_meta.values()), default=0),
        "size_studs": sz,
        "parts": part_meta,
        "fbx": fbx,
        "textures": tex,
        "preview": prev,
    }
    with open(os.path.join(MAN_DIR, f"{piece_name}.json"), "w", encoding="utf-8") as fh:
        json.dump(man, fh, indent=2)
    print(f"PR_HQ_BUILT {piece_name:18s} | tris={man['total_tris']:6d} | max={man['max_part_tris']:5d} | parts={len(objs)} | studs={sz}")
    return man


# ==============================================================================
# 1. PR_TableStage — Carved Hinoki & Lacquer Shrine Bar Counter (ZERO GLOW!)
# ==============================================================================
def build_table_stage():
    clear_scene()
    M = make_materials()

    # Countertop: planked warm hinoki top with beveled seams + mitered dark-cedar overhang lip + brass corner studs
    top_parts = []
    for i in range(5):
        py = -0.39 + i * 0.195
        top_parts.append(add_box(f"Plank_{i}", (0, py, 0.832), (2.38, 0.190, 0.056), M["hinoki_warm"], bevel=0.008, segs=3))
    top_parts.extend([
        add_box("TopLipF", (0, -0.52, 0.830), (2.46, 0.052, 0.076), M["cedar_dark"], bevel=0.014, segs=3),
        add_box("TopLipB", (0,  0.52, 0.830), (2.46, 0.052, 0.076), M["cedar_dark"], bevel=0.014, segs=3),
        add_box("TopLipL", (-1.215, 0, 0.830), (0.052, 1.06, 0.076), M["cedar_dark"], bevel=0.014, segs=3),
        add_box("TopLipR", ( 1.215, 0, 0.830), (0.052, 1.06, 0.076), M["cedar_dark"], bevel=0.014, segs=3),
        # Subtle inlaid brass rail under front edge
        add_box("FrontBrassInlay", (0, -0.546, 0.830), (2.36, 0.012, 0.014), M["brass"], bevel=0.003, segs=2),
    ])
    for sx in (-1.205, 1.205):
        for sy in (-0.515, 0.515):
            top_parts.append(add_box(f"TopCorner_{sx}_{sy}", (sx, sy, 0.832), (0.088, 0.088, 0.082), M["brass"], bevel=0.008, segs=2))
    o_top = join_objects(top_parts, "PR_CounterTop")

    # Carved counter cabinet body: stepped plinth, paneled vermilion lacquer frame, kumiko slats, brass fittings & rivets
    body_parts = [
        add_box("PlinthLow",  (0, 0, 0.035), (2.32, 0.94, 0.070), M["cedar_dark"], bevel=0.012, segs=3),
        add_box("PlinthStep", (0, 0, 0.088), (2.24, 0.87, 0.042), M["lacquer_red"], bevel=0.008, segs=2),
        add_box("CoreBody",   (0, 0, 0.445), (2.16, 0.80, 0.69),  M["cedar_dark"], bevel=0.012, segs=2),
        add_box("FrontFrameT",(0, -0.425, 0.750), (2.22, 0.046, 0.062), M["lacquer_red"], bevel=0.010, segs=3),
        add_box("FrontFrameB",(0, -0.425, 0.135), (2.22, 0.046, 0.062), M["lacquer_red"], bevel=0.010, segs=3),
        add_box("BackFrameT", (0,  0.425, 0.750), (2.22, 0.046, 0.062), M["lacquer_red"], bevel=0.010, segs=3),
        add_box("BackFrameB", (0,  0.425, 0.135), (2.22, 0.046, 0.062), M["lacquer_red"], bevel=0.010, segs=3),
    ]
    # Vertical carved kumiko slats & horizontal mid-rail
    body_parts.append(add_box("MidRailF", (0, -0.420, 0.445), (2.12, 0.028, 0.030), M["lacquer_red"], bevel=0.005, segs=2))
    for i in range(11):
        x = -1.00 + i * 0.20
        body_parts.append(add_box(f"SlatF_{i}", (x, -0.422, 0.445), (0.040, 0.036, 0.58), M["hinoki_warm"], bevel=0.007, segs=2))
        body_parts.append(add_box(f"SlatB_{i}", (x,  0.422, 0.445), (0.040, 0.036, 0.58), M["hinoki_warm"], bevel=0.007, segs=2))
    # 4 corner posts + sculpted brass brackets + rivets
    for sx in (-1.10, 1.10):
        for sy in (-0.42, 0.42):
            body_parts.append(add_box(f"Post_{sx}_{sy}", (sx, sy, 0.44), (0.095, 0.095, 0.76), M["lacquer_red"], bevel=0.014, segs=3))
            body_parts.append(add_box(f"BrkT_{sx}_{sy}", (sx * 1.01, sy * 1.01, 0.765), (0.112, 0.112, 0.048), M["brass"], bevel=0.006, segs=2))
            body_parts.append(add_box(f"BrkB_{sx}_{sy}", (sx * 1.01, sy * 1.01, 0.115), (0.112, 0.112, 0.048), M["brass"], bevel=0.006, segs=2))
            for rz in (0.115, 0.765):
                body_parts.append(add_sphere(f"Riv_{sx}_{sy}_{rz}", (sx * 1.05, sy * 1.06, rz), 0.010, M["gold_inlay"], segs=12, rings=8))
    o_body = join_objects(body_parts, "PR_CounterBody")

    # Woven Velvet Ritual Mat + Brushed Antique-Gold Inlaid Coasters (NO NEON GLOW!)
    mat_parts = [
        add_box("MatCloth",   (0, -0.04, 0.864), (1.18, 0.44, 0.010), M["velvet"], bevel=0.004, segs=3),
        add_box("MatTrimF",   (0, -0.245, 0.870), (1.14, 0.014, 0.005), M["gold_inlay"], bevel=0.002, segs=2),
        add_box("MatTrimB",   (0,  0.165, 0.870), (1.14, 0.014, 0.005), M["gold_inlay"], bevel=0.002, segs=2),
        add_box("MatTrimL",   (-0.57, -0.04, 0.870), (0.014, 0.41, 0.005), M["gold_inlay"], bevel=0.002, segs=2),
        add_box("MatTrimR",   ( 0.57, -0.04, 0.870), (0.014, 0.41, 0.005), M["gold_inlay"], bevel=0.002, segs=2),
    ]
    for cx in (-0.34, 0.0, 0.34):
        mat_parts.append(add_cyl(f"CoasterPad_{cx}", (cx, -0.04, 0.869), 0.128, 0.122, 0.006, M["cedar_dark"], verts=36, bevel=0.002))
        mat_parts.append(add_torus(f"CoasterOut_{cx}", (cx, -0.04, 0.872), 0.124, 0.0055, M["gold_inlay"], maj_seg=36, min_seg=10))
        mat_parts.append(add_torus(f"CoasterIn_{cx}",  (cx, -0.04, 0.872), 0.092, 0.0038, M["brass"], maj_seg=30, min_seg=10))
        for k in range(6):
            rad = R(k * 60)
            mat_parts.append(add_box(
                f"HexTick_{cx}_{k}",
                (cx + math.cos(rad) * 0.108, -0.04 + math.sin(rad) * 0.108, 0.872),
                (0.022, 0.008, 0.004), M["gold_inlay"], rot=(0, 0, k * 60), bevel=0.001, segs=1,
            ))
    o_mat = join_objects(mat_parts, "PR_RitualMat")

    # Hammered Wrought-Iron Tiered Pedestal Stands & Serving Plates
    stand_parts = []
    for tag, sx, sy, h in [("L_High", -0.96, 0.24, 0.34), ("L_Low", -1.04, -0.14, 0.12), ("R_Mid", 0.96, 0.08, 0.20)]:
        foot_prof = [(0.105, 0.0), (0.098, 0.016), (0.068, 0.028), (0.036, 0.045),
                     (0.022, h * 0.45), (0.032, h * 0.52), (0.020, h * 0.58),
                     (0.026, h - 0.015), (0.148, h), (0.175, h + 0.022), (0.165, h + 0.026), (0.145, h + 0.008)]
        stand_parts.append(add_lathe(f"Stand_{tag}", foot_prof, (sx, sy, 0.862), M["iron"], segs=32))
        stand_parts.append(add_torus(f"Rim_{tag}", (sx, sy, 0.886 + h), 0.170, 0.0085, M["brass"], maj_seg=32, min_seg=10))
        stand_parts.append(add_torus(f"Collar_{tag}", (sx, sy, 0.862 + h * 0.52), 0.033, 0.007, M["brass"], maj_seg=22, min_seg=8))
    for tag, sx in [("PlateL", -0.82), ("PlateR", 0.78)]:
        p_prof = [(0.105, 0.0), (0.148, 0.018), (0.142, 0.022), (0.102, 0.007)]
        stand_parts.append(add_lathe(tag, p_prof, (sx, -0.22, 0.862), M["iron"], segs=28))
        stand_parts.append(add_torus(tag + "_Rim", (sx, -0.22, 0.882), 0.145, 0.0045, M["brass"], maj_seg=28, min_seg=8))
    o_stands = join_objects(stand_parts, "PR_SideStands")

    # Stacked Antique Leather-Bound Shrine Grimoires with raised spine ribs, brass corners & clasps
    book_parts = []
    for bi, (bx, by, bz, bw, bd, bh, rotz, lmat) in enumerate([
        (-0.82, 0.08, 0.888, 0.28, 0.21, 0.050, 14, M["leather_red"]),
        (-0.80, 0.10, 0.935, 0.24, 0.18, 0.044, -9, M["leather_ink"]),
    ]):
        book_parts.append(add_box(f"BkCov_{bi}", (bx, by, bz), (bw, bd, bh), lmat, rot=(0, 0, rotz), bevel=0.007, segs=3))
        book_parts.append(add_box(f"BkPg_{bi}",  (bx + 0.005, by, bz), (bw - 0.016, bd - 0.016, bh - 0.011), M["paper"], rot=(0, 0, rotz), bevel=0.002, segs=1))
        # Raised spine bands + brass clasp on fore-edge
        rad = R(rotz)
        ca, sa = math.cos(rad), math.sin(rad)
        for ri in range(4):
            off_y = (-0.32 + ri * 0.21) * bd
            px = bx + (-bw * 0.50) * ca - off_y * sa
            py = by + (-bw * 0.50) * sa + off_y * ca
            book_parts.append(add_box(f"SpineRib_{bi}_{ri}", (px, py, bz), (0.012, 0.014, bh + 0.006), M["gold_inlay"], rot=(0, 0, rotz), bevel=0.003, segs=2))
        cx = bx + (bw * 0.50) * ca
        cy = by + (bw * 0.50) * sa
        book_parts.append(add_box(f"Clasp_{bi}", (cx, cy, bz), (0.018, 0.044, bh + 0.006), M["brass"], rot=(0, 0, rotz), bevel=0.003, segs=2))
    o_books = join_objects(book_parts, "PR_BookStack")

    return finalize("PR_TableStage", [o_top, o_body, o_mat, o_stands, o_books], tex_size=2048,
                    cam_dir=(-0.45, -1.0, 0.44), dist_mult=2.05)


# ==============================================================================
# 2. PR_BottleShelf — Shrine Back-Bar, Washi Shoji Screens & 40 Sculpted Bottles
# ==============================================================================
def build_bottle_shelf():
    clear_scene()
    M = make_materials()

    # Heavy shrine base cabinet + sweeping upturned Torii eaves + gothic arch + kumiko mullions + bronze lantern
    frame_parts = [
        add_box("ShelfBase",  (0, 0.0, 0.45),  (3.62, 0.50, 0.90), M["cedar_dark"], bevel=0.016, segs=3),
        add_box("BasePlinth", (0, -0.02, 0.04),(3.72, 0.56, 0.08), M["cedar_dark"], bevel=0.012, segs=2),
        add_box("BaseTrim",   (0, -0.25, 0.87),(3.68, 0.05, 0.05), M["lacquer_red"], bevel=0.008, segs=2),
        add_box("ShelfCrown", (0, -0.02, 2.52),(3.86, 0.58, 0.12), M["cedar_dark"], bevel=0.016, segs=3),
    ]
    # Cabinet front recessed doors + brass ring handles
    for dx in (-1.30, -0.44, 0.44, 1.30):
        frame_parts.append(add_box(f"Door_{dx}", (dx, -0.252, 0.45), (0.76, 0.028, 0.70), M["hinoki_warm"], bevel=0.008, segs=2))
        frame_parts.append(add_torus(f"DoorPull_{dx}", (dx + (0.24 if dx < 0 else -0.24), -0.272, 0.47), 0.036, 0.007, M["brass"], rot=(90, 0, 0), maj_seg=20, min_seg=8))

    # Sweeping curved Torii kasagi crown beam (16 curved segments for genuine Japanese roof silhouette!)
    for k in range(16):
        t = (k + 0.5) / 16.0 * 2.0 - 1.0
        at = abs(t)
        kx = t * 2.04
        kz = 2.66 + (at ** 2.4) * 0.18
        ang_y = -math.degrees(math.atan2(2.4 * 0.18 * (at ** 1.4) * (1 if t >= 0 else -1), 2.04))
        frame_parts.append(add_box(f"Kasagi_{k}", (kx, -0.06, kz), (0.28, 0.20, 0.105), M["lacquer_red"], rot=(0, ang_y, 0), bevel=0.010, segs=2))
        frame_parts.append(add_box(f"KasagiCap_{k}", (kx, -0.06, kz + 0.065), (0.285, 0.23, 0.036), M["cedar_dark"], rot=(0, ang_y, 0), bevel=0.006, segs=2))

    # 4 vertical shrine pillars with vermilion lacquer inlays & brass capitals
    for px in (-1.74, -0.78, 0.78, 1.74):
        frame_parts.append(add_box(f"Pillar_{px}", (px, -0.04, 1.68), (0.14, 0.46, 1.62), M["cedar_dark"], bevel=0.014, segs=3))
        frame_parts.append(add_box(f"PTrim_{px}",  (px, -0.265, 1.68), (0.068, 0.048, 1.56), M["lacquer_red"], bevel=0.008, segs=2))
        frame_parts.append(add_box(f"PCapT_{px}",  (px, -0.265, 2.42), (0.165, 0.09, 0.065), M["brass"], bevel=0.006, segs=2))
        frame_parts.append(add_box(f"PCapB_{px}",  (px, -0.265, 0.94), (0.165, 0.09, 0.065), M["brass"], bevel=0.006, segs=2))

    # Curved 18-segment gothic-shrine center arch + brass inner trim + kumiko mullions
    for k in range(18):
        a0 = R(k * 10.0); a1 = R((k + 1) * 10.0); am = (a0 + a1) * 0.5
        seg_len = 0.72 * (a1 - a0) + 0.042
        frame_parts.append(add_box(f"Arch_{k}", (math.cos(am) * 0.72, -0.02, 1.72 + math.sin(am) * 0.72),
                                   (seg_len, 0.17, 0.098), M["lacquer_red"], rot=(0, -math.degrees(am) + 90, 0), bevel=0.008, segs=2))
        frame_parts.append(add_box(f"ArchBr_{k}", (math.cos(am) * 0.65, -0.055, 1.72 + math.sin(am) * 0.65),
                                   (seg_len * 0.96, 0.065, 0.032), M["brass"], rot=(0, -math.degrees(am) + 90, 0), bevel=0.004, segs=2))
    for cx in (-0.42, -0.14, 0.14, 0.42):
        frame_parts.append(add_box(f"CenV_{cx}", (cx, 0.175, 1.68), (0.026, 0.032, 1.52), M["cedar_dark"], bevel=0.004, segs=2))
    for cz in (1.26, 1.66, 2.06):
        frame_parts.append(add_box(f"CenH_{cz}", (0.0, 0.175, cz), (1.44, 0.032, 0.028), M["cedar_dark"], bevel=0.004, segs=2))

    # Left & Right shelf planks + shoji mullions
    shelf_zs = (0.94, 1.32, 1.70, 2.08)
    for side_x in (-1.26, 1.26):
        for sz in shelf_zs:
            frame_parts.append(add_box(f"Plank_{side_x}_{sz}", (side_x, 0.0, sz), (0.93, 0.37, 0.038), M["hinoki_warm"], bevel=0.007, segs=2))
            frame_parts.append(add_box(f"PlankTrim_{side_x}_{sz}", (side_x, -0.185, sz), (0.93, 0.018, 0.018), M["brass"], bevel=0.003, segs=1))
        for bi in range(4):
            bx = side_x - 0.30 + bi * 0.20
            frame_parts.append(add_box(f"Mul_{side_x}_{bi}", (bx, 0.165, 1.68), (0.024, 0.032, 1.56), M["cedar_dark"], bevel=0.004, segs=1))

    # Ornate hanging bronze shrine lantern on -X pillar
    frame_parts.extend([
        add_box("LanternArm", (-1.90, -0.18, 2.26), (0.30, 0.055, 0.055), M["lacquer_red"], bevel=0.008, segs=2),
        add_box("LanternBrace", (-1.82, -0.18, 2.16), (0.18, 0.04, 0.04), M["brass"], rot=(0, -45, 0), bevel=0.005, segs=2),
        add_cyl("LanternChain", (-1.98, -0.18, 2.20), 0.012, 0.012, 0.10, M["iron"], verts=12),
        add_cyl("LanternRoof", (-1.98, -0.18, 2.13), 0.16, 0.04, 0.08, M["brass"], verts=6, bevel=0.006),
        add_cyl("LanternBody", (-1.98, -0.18, 2.00), 0.11, 0.11, 0.20, M["washi"], verts=6),
        add_cyl("LanternBase", (-1.98, -0.18, 1.88), 0.13, 0.09, 0.05, M["brass"], verts=6, bevel=0.005),
    ])
    o_frame = join_objects(frame_parts, "PR_ShelfFrame")

    # Warm handmade Washi rice-paper shoji screens (NO NEON GLOW!)
    bg_parts = [
        add_box("WashiL", (-1.26, 0.20, 1.68), (0.86, 0.030, 1.52), M["washi"], bevel=0.004, segs=1),
        add_box("WashiR", ( 1.26, 0.20, 1.68), (0.86, 0.030, 1.52), M["washi"], bevel=0.004, segs=1),
        add_box("WashiC", ( 0.00, 0.22, 1.72), (1.40, 0.030, 1.50), M["washi"], bevel=0.004, segs=1),
    ]
    o_bg = join_objects(bg_parts, "PR_BackGlowPanel")

    # 40 High-detail sculpted bottles with cork stoppers & gold neck rings (ZERO NEON!)
    profiles = [
        [(0.042, 0.0), (0.048, 0.13), (0.032, 0.185), (0.016, 0.215), (0.017, 0.285), (0.023, 0.296)],
        [(0.052, 0.0), (0.058, 0.08), (0.032, 0.13), (0.044, 0.17), (0.019, 0.22), (0.024, 0.245)],  # double-gourd
        [(0.038, 0.0), (0.044, 0.16), (0.017, 0.205), (0.016, 0.255), (0.021, 0.265)],
        [(0.048, 0.0), (0.060, 0.08), (0.048, 0.145), (0.019, 0.185), (0.021, 0.248)],
    ]
    buckets = [[], [], []]
    bmats = [M["bot_plum"], M["bot_amethyst"], M["bot_amber"]]
    idx = 0
    for side_x in (-1.26, 1.26):
        for sz in shelf_zs:
            for slot in range(5):
                bx = side_x - 0.34 + slot * 0.17 + ((idx % 3) - 1) * 0.012
                by = -0.02 + ((idx % 2) * 0.05)
                prof = profiles[idx % len(profiles)]
                b_idx = idx % 3
                b_obj = add_lathe(f"Bot_{idx}", prof, (bx, by, sz + 0.019), bmats[b_idx], segs=16)
                top_z = sz + 0.019 + prof[-1][1]
                cork = add_cyl(f"Cork_{idx}", (bx, by, top_z + 0.012), 0.013, 0.016, 0.028, M["cork"], verts=12, bevel=0.002)
                ring = add_torus(f"Neck_{idx}", (bx, by, top_z - 0.014), 0.020, 0.004, M["brass"], maj_seg=14, min_seg=6)
                buckets[b_idx].extend([b_obj, cork, ring])
                idx += 1
    o_bm = join_objects(buckets[0], "PR_ShelfBottles_Magenta")
    o_bv = join_objects(buckets[1], "PR_ShelfBottles_Violet")
    o_ba = join_objects(buckets[2], "PR_ShelfBottles_Amber")

    return finalize("PR_BottleShelf", [o_frame, o_bg, o_bm, o_bv, o_ba], tex_size=2048,
                    cam_dir=(-0.38, -1.0, 0.22), dist_mult=2.15)


# ==============================================================================
# 3. PR_Scoreboard — Carved Slate Frame, High-Poly Horned Oni Skull & Tubes
# ==============================================================================
def build_scoreboard():
    clear_scene()
    M = make_materials()

    # Carved dark cedar frame + riveted brass corners + rear easel strut + brass tube fittings
    frame_parts = [
        add_box("BoardBack", (0, 0.032, 0.44), (0.64, 0.052, 0.80), M["cedar_dark"], bevel=0.012, segs=3),
        add_box("BorderT", (0, -0.016, 0.82), (0.69, 0.074, 0.064), M["cedar_dark"], bevel=0.012, segs=3),
        add_box("BorderB", (0, -0.016, 0.06), (0.69, 0.074, 0.064), M["cedar_dark"], bevel=0.012, segs=3),
        add_box("BorderL", (-0.31, -0.016, 0.44), (0.064, 0.074, 0.78), M["cedar_dark"], bevel=0.012, segs=3),
        add_box("BorderR", ( 0.31, -0.016, 0.44), (0.064, 0.074, 0.78), M["cedar_dark"], bevel=0.012, segs=3),
        add_box("InnerTrimT", (0, -0.022, 0.788), (0.58, 0.025, 0.016), M["lacquer_red"], bevel=0.004, segs=2),
        add_box("InnerTrimB", (0, -0.022, 0.092), (0.58, 0.025, 0.016), M["lacquer_red"], bevel=0.004, segs=2),
        add_box("EaselStrut", (0, 0.20, 0.34), (0.10, 0.042, 0.72), M["cedar_dark"], rot=(22, 0, 0), bevel=0.008, segs=2),
        add_box("FootBar", (0, 0.02, 0.02), (0.74, 0.19, 0.042), M["cedar_dark"], bevel=0.010, segs=3),
    ]
    for cx in (-0.325, 0.325):
        for cz in (0.06, 0.82):
            frame_parts.append(add_box(f"Corner_{cx}_{cz}", (cx, -0.026, cz), (0.088, 0.086, 0.088), M["brass"], bevel=0.008, segs=2))
            frame_parts.append(add_sphere(f"CRiv_{cx}_{cz}", (cx * 0.98, -0.070, cz), 0.011, M["gold_inlay"], segs=12, rings=8))
    for tx in (-0.38, 0.38):
        cap_p = [(0.046, 0.0), (0.044, 0.022), (0.032, 0.046), (0.016, 0.062)]
        frame_parts.append(add_lathe(f"CapT_{tx}", cap_p, (tx, -0.02, 0.74), M["brass"], segs=22))
        frame_parts.append(add_lathe(f"CapB_{tx}", [(0.044, 0.0), (0.046, 0.036), (0.036, 0.052)], (tx, -0.02, 0.09), M["brass"], segs=22))
        # Mounting rings attaching tube to frame
        for tz in (0.20, 0.68):
            frame_parts.append(add_box(f"Mount_{tx}_{tz}", (tx * 0.89, -0.02, tz), (0.08, 0.032, 0.028), M["iron"], bevel=0.004, segs=2))
    o_frame = join_objects(frame_parts, "PR_BoardFrame")

    # Slate chalkboard face (exact front plane for SurfaceGui)
    o_face = add_box("PR_BoardFace", (0, -0.005, 0.44), (0.56, 0.016, 0.70), M["slate"], bevel=0.0)
    o_face.data.name = "PR_BoardFace"

    # Side meter columns (EXACT names preserved for PotionRouletteClient!)
    o_tk = add_cyl("PR_TubeKeeper_mesh", (-0.38, -0.02, 0.44), 0.027, 0.027, 0.60, M["tube_plum"], verts=24)
    o_tk.data.name = "PR_TubeKeeper_mesh"
    o_tp = add_cyl("PR_TubePlayer_mesh", ( 0.38, -0.02, 0.44), 0.027, 0.027, 0.60, M["tube_jade"], verts=24)
    o_tp.data.name = "PR_TubePlayer_mesh"

    # High-Poly Sculpted Horned Oni Skull Topper + Polished Jade Cabochon Eyes (ZERO NEON!)
    skull_parts = [
        # Anatomical cranium + prominent brow arch + zygomatic cheekbones + maxilla snout
        add_sphere("Cranium",  (0, -0.015, 0.96),  0.122, M["oni_bone"], scale=(1.06, 0.98, 0.96), segs=32, rings=22),
        add_box("BrowRidge",   (0, -0.105, 0.975), (0.175, 0.068, 0.044), M["oni_bone"], rot=(12, 0, 0), bevel=0.016, segs=3),
        add_box("NasalBridge", (0, -0.132, 0.925), (0.046, 0.075, 0.072), M["oni_bone"], rot=(18, 0, 0), bevel=0.012, segs=3),
        add_box("Snout",       (0, -0.126, 0.875), (0.118, 0.135, 0.070), M["oni_bone"], rot=(10, 0, 0), bevel=0.020, segs=3),
        add_sphere("CheekL",  (-0.095, -0.078, 0.910), 0.056, M["oni_bone"], scale=(1.05, 1.15, 0.80), segs=20, rings=14),
        add_sphere("CheekR",  ( 0.095, -0.078, 0.910), 0.056, M["oni_bone"], scale=(1.05, 1.15, 0.80), segs=20, rings=14),
        # Dark recessed orbital rings
        add_torus("SocketL",  (-0.052, -0.116, 0.942), 0.032, 0.010, M["oni_horn"], rot=(82, 0, -14), maj_seg=22, min_seg=8),
        add_torus("SocketR",  ( 0.052, -0.116, 0.942), 0.032, 0.010, M["oni_horn"], rot=(82, 0,  14), maj_seg=22, min_seg=8),
    ]
    # Carved upper Oni fangs & incisors
    for fx, fz, fl, fr in [(-0.044, 0.835, 0.042, 0.011), (0.044, 0.835, 0.042, 0.011),
                           (-0.020, 0.842, 0.024, 0.008), (0.0, 0.842, 0.022, 0.008), (0.020, 0.842, 0.024, 0.008)]:
        skull_parts.append(add_cyl(f"Fang_{fx}", (fx, -0.172, fz), 0.002, fr, fl, M["oni_bone"], rot=(8, 0, 0), verts=12))
    # Twin curved ribbed Oni horns swept cleanly via add_tube!
    for side in (-1, 1):
        h_pts, h_rad = [], []
        for k in range(14):
            t = k / 13.0
            hx = side * (0.085 + 0.175 * t + 0.035 * math.sin(t * math.pi))
            hy = -0.01 - 0.075 * (t ** 1.3)
            hz = 0.99 + 0.095 * t + 0.065 * (t ** 2)
            h_pts.append((hx, hy, hz))
            h_rad.append(0.038 * ((1.0 - t) ** 0.72) + 0.004)
        skull_parts.append(add_tube(f"Horn_{side}", h_pts, h_rad, M["oni_horn"], segs=18, rib_amp=0.10, rib_freq=9.0))
    # Antique brass ring charm on right horn
    skull_parts.append(add_torus("HornRingR", (0.175, -0.035, 1.045), 0.032, 0.0075, M["gold_inlay"], rot=(15, 52, 0), maj_seg=22, min_seg=10))
    o_skull = join_objects(skull_parts, "PR_SkullTopper")

    # Polished jade-emerald cabochon gemstone eyes (NO NEON!)
    eye_parts = [
        add_sphere("EyeL", (-0.050, -0.118, 0.942), 0.024, M["jade_gem"], scale=(1.15, 0.72, 0.90), segs=18, rings=12),
        add_sphere("EyeR", ( 0.050, -0.118, 0.942), 0.024, M["jade_gem"], scale=(1.15, 0.72, 0.90), segs=18, rings=12),
    ]
    o_eyes = join_objects(eye_parts, "PR_SkullEyes")

    return finalize("PR_Scoreboard", [o_frame, o_face, o_tk, o_tp, o_skull, o_eyes], tex_size=1024,
                    cam_dir=(-0.38, -1.0, 0.25), dist_mult=2.25)


# ==============================================================================
# 4. PR_PotionGlass — Edo Kiriko 16-Flute Cut-Crystal Chalice (ZERO GLOW!)
# ==============================================================================
def build_potion_glass():
    clear_scene()
    M = make_materials()

    # Fluted Japanese cut-crystal outer chalice (kept transparent Glass in Studio!)
    outer_prof = [
        (0.041, 0.000), (0.046, 0.006), (0.048, 0.034), (0.052, 0.078),
        (0.059, 0.146), (0.062, 0.155), (0.059, 0.159), (0.055, 0.152),
        (0.046, 0.040), (0.038, 0.035),
    ]
    o_glass = add_lathe("PR_GlassOuter_mesh", outer_prof, (0, 0, 0), M["crystal_glass"],
                        segs=48, flute_n=16, flute_amp=0.028, smooth=True)
    o_glass.data.name = "PR_GlassOuter_mesh"

    # Hammered antique-gold collar with beaded rims & embossed circular shrine crest facing -Y
    band_parts = [
        add_torus("BandMain", (0, 0, 0.034), 0.049, 0.0046, M["gold_inlay"], maj_seg=36, min_seg=12),
        add_torus("BandLo",   (0, 0, 0.026), 0.048, 0.0026, M["brass"], maj_seg=32, min_seg=10),
        add_torus("BandHi",   (0, 0, 0.042), 0.049, 0.0026, M["brass"], maj_seg=32, min_seg=10),
        add_cyl("CrestBase",  (0, -0.050, 0.034), 0.011, 0.010, 0.006, M["gold_inlay"], rot=(90, 0, 0), verts=20, bevel=0.0015),
        add_sphere("CrestGem",(0, -0.053, 0.034), 0.006, M["ruby_gem"], scale=(1.0, 0.55, 1.0), segs=14, rings=10),
    ]
    o_band = join_objects(band_parts, "PR_GlassRuneBand_mesh")

    # Swirled inner liquid body & frothy meniscus ring (EXACT names preserved!)
    liq_prof = [
        (0.039, 0.038), (0.044, 0.044), (0.048, 0.084), (0.052, 0.125), (0.048, 0.129), (0.032, 0.125), (0.0, 0.123),
    ]
    o_liq = add_lathe("PR_LiquidCore_mesh", liq_prof, (0, 0, 0), M["elixir_liq"], segs=32, cap_top=False)
    o_liq.data.name = "PR_LiquidCore_mesh"

    o_foam = add_torus("PR_LiquidFoam_mesh", (0, 0, 0.127), 0.044, 0.0075, M["elixir_foam"], maj_seg=32, min_seg=12, scale=(1.0, 1.0, 0.45))
    o_foam.data.name = "PR_LiquidFoam_mesh"

    return finalize("PR_PotionGlass", [o_glass, o_band, o_liq, o_foam], tex_size=1024,
                    skip_bake_names=("PR_GlassOuter_mesh",),
                    cam_dir=(-0.42, -1.0, 0.40), dist_mult=2.45)


# ==============================================================================
# 5. PR_ShrineBell — Fluted Rose-Bronze Temple Handbell & Ebony Grip
# ==============================================================================
def build_shrine_bell():
    clear_scene()
    M = make_materials()

    bell_prof = [
        (0.088, 0.000), (0.085, 0.012), (0.074, 0.030), (0.059, 0.072),
        (0.049, 0.118), (0.038, 0.145), (0.022, 0.160),
    ]
    grip_prof = [
        (0.022, 0.160), (0.016, 0.185), (0.014, 0.215), (0.024, 0.252), (0.021, 0.270), (0.012, 0.280),
    ]
    parts = [
        add_lathe("BellSkirt", bell_prof, (0, 0, 0), M["rose_bronze"], segs=40, flute_n=12, flute_amp=0.024),
        add_torus("SoundBow1", (0, 0, 0.010), 0.086, 0.0065, M["gold_inlay"], maj_seg=36, min_seg=12),
        add_torus("SoundBow2", (0, 0, 0.026), 0.077, 0.0038, M["brass"], maj_seg=36, min_seg=10),
        add_torus("WaistBand", (0, 0, 0.125), 0.047, 0.0055, M["gold_inlay"], maj_seg=32, min_seg=10),
        add_lathe("EbonyGrip", grip_prof, (0, 0, 0), M["ebony"], segs=28),
        add_torus("GripFerrule1", (0, 0, 0.164), 0.023, 0.005, M["brass"], maj_seg=24, min_seg=10),
        add_torus("GripFerrule2", (0, 0, 0.274), 0.019, 0.005, M["brass"], maj_seg=24, min_seg=10),
        add_sphere("LotusFinial", (0, 0, 0.294), 0.018, M["gold_inlay"], scale=(0.95, 0.95, 1.35), segs=20, rings=14),
        # Internal bronze clapper ball peeking under skirt
        add_sphere("Clapper", (0, 0, 0.016), 0.018, M["brass"], segs=16, rings=12),
    ]
    # 8 raised lotus petal relief medallions around bell waist
    for k in range(8):
        a = R(k * 45)
        parts.append(add_sphere(f"Petal_{k}", (math.cos(a) * 0.062, math.sin(a) * 0.062, 0.068), 0.014, M["gold_inlay"],
                                scale=(0.45, 0.9, 1.65), rot=(0, 14, k * 45), segs=12, rings=8))
    o_bell = join_objects(parts, "PR_ShrineBell")
    return finalize("PR_ShrineBell", [o_bell], tex_size=1024, cam_dir=(-0.45, -1.0, 0.35), dist_mult=2.4)


# ==============================================================================
# 6. PR_JudgeGavel — Lathe-Turned Mahogany & Riveted Brass Gavel
# ==============================================================================
def build_judge_gavel():
    clear_scene()
    M = make_materials()

    # Turned mahogany head along X (profile rotated 90 deg around Y)
    head_prof = [
        (0.044, -0.100), (0.056, -0.092), (0.056, -0.072), (0.052, -0.064),
        (0.058, -0.032), (0.060,  0.000), (0.058,  0.032),
        (0.052,  0.064), (0.056,  0.072), (0.056,  0.092), (0.044,  0.100),
    ]
    grip_prof = [
        (0.018, 0.0), (0.016, 0.06), (0.019, 0.14), (0.024, 0.21), (0.022, 0.255), (0.016, 0.268),
    ]
    parts = [
        add_lathe("GavelHead", head_prof, (0, 0, 0.062), M["mahogany"], segs=36, rot=(0, 90, 0)),
        add_torus("BandL", (-0.068, 0, 0.062), 0.056, 0.0075, M["gold_inlay"], rot=(0, 90, 0), maj_seg=32, min_seg=12),
        add_torus("BandR", ( 0.068, 0, 0.062), 0.056, 0.0075, M["gold_inlay"], rot=(0, 90, 0), maj_seg=32, min_seg=12),
        add_torus("CenterBand", (0, 0, 0.062), 0.060, 0.0055, M["brass"], rot=(0, 90, 0), maj_seg=32, min_seg=10),
        add_lathe("GavelHandle", grip_prof, (0, -0.01, 0.062), M["mahogany"], segs=24, rot=(90, 0, 0), flute_n=8, flute_amp=0.03),
        add_torus("HandleCollar", (0, -0.062, 0.062), 0.019, 0.0045, M["brass"], rot=(90, 0, 0), maj_seg=22, min_seg=8),
        add_sphere("Pommel", (0, -0.284, 0.062), 0.024, M["gold_inlay"], scale=(1.0, 1.15, 1.0), segs=20, rings=14),
    ]
    for sx in (-0.068, 0.068):
        for k in range(6):
            a = R(k * 60)
            parts.append(add_sphere(f"GRiv_{sx}_{k}", (sx, math.cos(a) * 0.061, 0.062 + math.sin(a) * 0.061), 0.0055, M["brass"], segs=10, rings=8))
    o_gavel = join_objects(parts, "PR_JudgeGavel")
    return finalize("PR_JudgeGavel", [o_gavel], tex_size=1024, cam_dir=(-0.52, -1.0, 0.45), dist_mult=2.3)


# ==============================================================================
# 7. PR_SpiritumBottle — 12-Faceted Obsidian Decanter, Wax Seal & Ruby Stopper
# ==============================================================================
def build_spiritum_bottle():
    clear_scene()
    M = make_materials()

    # 12-faceted cut obsidian decanter body
    dec_prof = [
        (0.066, 0.000), (0.076, 0.012), (0.074, 0.024), (0.094, 0.068),
        (0.100, 0.145), (0.078, 0.222), (0.034, 0.262), (0.029, 0.338), (0.041, 0.356), (0.034, 0.362),
    ]
    stopper_prof = [
        (0.020, 0.358), (0.028, 0.372), (0.038, 0.400), (0.028, 0.432), (0.006, 0.452),
    ]
    parts = [
        add_lathe("DecanterBody", dec_prof, (0, 0, 0), M["obsidian"], segs=12, smooth=False),
        add_torus("FootRing", (0, 0, 0.014), 0.077, 0.0065, M["brass"], maj_seg=24, min_seg=10),
        add_torus("ShoulderRing", (0, 0, 0.258), 0.040, 0.0075, M["gold_inlay"], maj_seg=24, min_seg=10),
        add_torus("NeckWire1", (0, 0, 0.285), 0.033, 0.0042, M["gold_inlay"], maj_seg=22, min_seg=8),
        add_torus("NeckWire2", (0, 0, 0.305), 0.032, 0.0042, M["gold_inlay"], maj_seg=22, min_seg=8),
        add_torus("LipBand", (0, 0, 0.352), 0.041, 0.005, M["brass"], maj_seg=24, min_seg=10),
        add_lathe("RubyStopper", stopper_prof, (0, 0, 0), M["ruby_gem"], segs=8, smooth=False),
        # Embossed aged parchment talisman label + crimson wax seal medallion on front (-Y)!
        add_box("LabelPaper", (0, -0.096, 0.142), (0.082, 0.010, 0.112), M["paper"], bevel=0.003, segs=2),
        add_box("LabelBorder",(0, -0.098, 0.142), (0.070, 0.008, 0.098), M["wax_crimson"], bevel=0.002, segs=1),
        add_box("LabelInner", (0, -0.099, 0.142), (0.062, 0.007, 0.090), M["paper"], bevel=0.001, segs=1),
        add_cyl("WaxSeal",    (0, -0.045, 0.244), 0.022, 0.020, 0.010, M["wax_crimson"], rot=(74, 0, 0), verts=18, bevel=0.003),
        add_torus("WaxRim",   (0, -0.048, 0.242), 0.018, 0.004, M["gold_inlay"], rot=(74, 0, 0), maj_seg=18, min_seg=8),
    ]
    o_bot = join_objects(parts, "PR_SpiritumBottle")
    return finalize("PR_SpiritumBottle", [o_bot], tex_size=1024, cam_dir=(-0.40, -1.0, 0.28), dist_mult=2.4)


# ==============================================================================
# 8. PR_SpiritLighter — Engraved Copper-Brass Shrine Flip-Lighter
# ==============================================================================
def build_spirit_lighter():
    clear_scene()
    M = make_materials()

    parts = [
        add_box("CaseLower", (0, 0, 0.056), (0.092, 0.038, 0.112), M["copper"], bevel=0.008, segs=3),
        add_box("CaseLid",   (0, 0, 0.138), (0.092, 0.038, 0.046), M["copper"], bevel=0.008, segs=3),
        # Recessed seam & gold engraved front/back frame trim
        add_box("SeamTrim",  (0, 0, 0.113), (0.088, 0.034, 0.008), M["ebony"], bevel=0.001, segs=1),
        add_box("FrontPlate",(0, -0.019, 0.056), (0.072, 0.005, 0.088), M["brass"], bevel=0.002, segs=2),
        add_box("LidPlate",  (0, -0.019, 0.138), (0.072, 0.005, 0.026), M["brass"], bevel=0.002, segs=2),
        # Embossed crimson-enamel & gold flame medallion on front (-Y)
        add_torus("CrestRing", (0, -0.022, 0.056), 0.022, 0.004, M["gold_inlay"], rot=(90, 0, 0), maj_seg=24, min_seg=10),
        add_sphere("CrestFlame", (0, -0.022, 0.056), 0.018, M["wax_crimson"], scale=(0.82, 0.38, 1.25), segs=16, rings=12),
    ]
    # 5-barrel articulated brass hinge on +X edge
    for k in range(5):
        hz = 0.098 + k * 0.008
        parts.append(add_cyl(f"Hinge_{k}", (0.048, 0, hz), 0.0065, 0.0065, 0.007, M["gold_inlay"] if k % 2 == 0 else M["brass"], verts=14))
    o_light = join_objects(parts, "PR_SpiritLighter")
    return finalize("PR_SpiritLighter", [o_light], tex_size=1024, cam_dir=(-0.48, -1.0, 0.34), dist_mult=2.5)


# ==============================================================================
# 9. PR_KeeperPlushie — High-Poly Stitched Knit Chibi Shrine Keeper Plushie
# ==============================================================================
def build_keeper_plushie():
    clear_scene()
    M = make_materials()

    # Pleated shrine dress skirt (fluted lathe!)
    skirt_prof = [(0.094, 0.004), (0.092, 0.022), (0.078, 0.075), (0.054, 0.145), (0.048, 0.155)]
    parts = [
        add_lathe("Dress", skirt_prof, (0, 0, 0), M["plush_dress"], segs=40, flute_n=10, flute_amp=0.055),
        # White kimono collar + layered pleated lapel
        add_box("CollarL", (-0.018, -0.044, 0.130), (0.042, 0.028, 0.040), M["plush_white"], rot=(12, 0, 22), bevel=0.008, segs=2),
        add_box("CollarR", ( 0.018, -0.044, 0.130), (0.042, 0.028, 0.040), M["plush_white"], rot=(12, 0, -22), bevel=0.008, segs=2),
        # Crimson silk obi bow + twin ribbon tails!
        add_sphere("BowKnot",  (0, -0.064, 0.120), 0.015, M["plush_bow"], scale=(1.1, 0.75, 0.95), segs=16, rings=12),
        add_sphere("BowLoopL", (-0.024, -0.060, 0.122), 0.020, M["plush_bow"], scale=(1.3, 0.55, 0.85), rot=(0, 12, -16), segs=16, rings=12),
        add_sphere("BowLoopR", ( 0.024, -0.060, 0.122), 0.020, M["plush_bow"], scale=(1.3, 0.55, 0.85), rot=(0, -12, 16), segs=16, rings=12),
        add_box("BowTailL", (-0.014, -0.068, 0.092), (0.016, 0.008, 0.048), M["plush_bow"], rot=(-12, 0, -14), bevel=0.003, segs=2),
        add_box("BowTailR", ( 0.014, -0.068, 0.092), (0.016, 0.008, 0.048), M["plush_bow"], rot=(-12, 0,  14), bevel=0.003, segs=2),
        # Seated plush limbs + white sleeve cuffs
        add_sphere("LegL", (-0.048, -0.072, 0.036), 0.033, M["plush_dress"], scale=(0.86, 1.38, 0.86), segs=18, rings=12),
        add_sphere("LegR", ( 0.048, -0.072, 0.036), 0.033, M["plush_dress"], scale=(0.86, 1.38, 0.86), segs=18, rings=12),
        add_sphere("ArmL", (-0.076, -0.012, 0.106), 0.029, M["plush_dress"], scale=(0.85, 0.85, 1.34), rot=(0,  34, 0), segs=18, rings=12),
        add_sphere("ArmR", ( 0.076, -0.012, 0.106), 0.029, M["plush_dress"], scale=(0.85, 0.85, 1.34), rot=(0, -34, 0), segs=18, rings=12),
        add_sphere("HandL",(-0.094, -0.022, 0.076), 0.018, M["plush_skin"], segs=14, rings=10),
        add_sphere("HandR",( 0.094, -0.022, 0.076), 0.018, M["plush_skin"], segs=14, rings=10),
        # Chibi head + hair crown + sculpted anime bangs + side locks
        add_sphere("Head",    (0, 0.0, 0.222),   0.096, M["plush_skin"], scale=(1.06, 0.98, 0.96), segs=32, rings=22),
        add_sphere("HairCap", (0, 0.014, 0.236), 0.104, M["plush_pink"], scale=(1.08, 1.03, 0.98), segs=28, rings=20),
    ]
    # Layered sculpted front bangs & side hair locks
    for bx, bz, rotz, sc in [(-0.048, 0.268, 16, 0.85), (-0.016, 0.272, 6, 1.0), (0.018, 0.272, -6, 1.0), (0.048, 0.268, -16, 0.85)]:
        parts.append(add_sphere(f"Bang_{bx}", (bx, -0.088, bz), 0.026, M["plush_pink"], scale=(0.75, 0.55, 1.45 * sc), rot=(18, 0, rotz), segs=14, rings=10))
    for sx in (-1, 1):
        parts.append(add_sphere(f"SideLock_{sx}", (sx * 0.092, -0.042, 0.195), 0.030, M["plush_pink"], scale=(0.65, 0.72, 1.85), rot=(6, sx * 14, 0), segs=16, rings=12))
        # Twin floppy ribbon-tied ears + gold bell tie!
        parts.append(add_sphere(f"Ear_{sx}", (sx * 0.118, 0.002, 0.198), 0.042, M["plush_pink"], scale=(0.68, 0.56, 2.05), rot=(0, sx * -24, 0), segs=18, rings=14))
        parts.append(add_torus(f"EarTie_{sx}", (sx * 0.104, 0.002, 0.258), 0.024, 0.007, M["plush_bow"], rot=(0, sx * -24, 0), maj_seg=18, min_seg=8))
        # Glossy eyes + catchlights + rosy blush ovals
        parts.append(add_sphere(f"Eye_{sx}", (sx * 0.040, -0.088, 0.214), 0.017, M["plush_eye"], scale=(0.88, 0.52, 1.18), segs=16, rings=12))
        parts.append(add_sphere(f"EyeHi_{sx}", (sx * 0.036, -0.096, 0.221), 0.0045, M["plush_white"], segs=10, rings=8))
        parts.append(add_sphere(f"Blush_{sx}", (sx * 0.060, -0.080, 0.195), 0.012, M["plush_pink"], scale=(1.25, 0.36, 0.65), segs=12, rings=8))

    o_plush = join_objects(parts, "PR_KeeperPlushie")
    return finalize("PR_KeeperPlushie", [o_plush], tex_size=1024, cam_dir=(-0.38, -1.0, 0.24), dist_mult=2.35)


BUILDERS = {
    "PR_TableStage":     build_table_stage,
    "PR_BottleShelf":    build_bottle_shelf,
    "PR_Scoreboard":     build_scoreboard,
    "PR_PotionGlass":    build_potion_glass,
    "PR_ShrineBell":     build_shrine_bell,
    "PR_JudgeGavel":     build_judge_gavel,
    "PR_SpiritumBottle": build_spiritum_bottle,
    "PR_SpiritLighter":  build_spirit_lighter,
    "PR_KeeperPlushie":  build_keeper_plushie,
}


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(BUILDERS.keys())
    results = {}
    for name in argv:
        if name not in BUILDERS:
            print(f"SKIP unknown piece: {name}")
            continue
        results[name] = BUILDERS[name]()
    print("ALL_PR_HQ_DONE:", json.dumps({k: v["total_tris"] for k, v in results.items()}))


if __name__ == "__main__":
    main()
