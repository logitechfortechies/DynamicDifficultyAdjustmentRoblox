"""
100% PURE TRADITIONAL JAPANESE (WAGAKKI) FULL-ORCHESTRA OST — Batch 1:
  Saved into audio/ost_japanese/ (audio/ost/ stays untouched for comparison!)
  01: Kamiyama Shrine (Calm / Safe Room)            — 62 BPM, ~3:36, Seamless Loop
  02: Shimokawa Yokai Patrol (Gameplay / Explore)   — 64 -> 84 -> 64 BPM, ~3:45, Seamless Loop
  04: Onmyo Shrine Vault (Gacha / Reliquary)        — 88 BPM, ~3:16, Seamless Loop
  08: Kaidan Blackout (Haunted Shrine Dark Ambient) — 56 BPM, ~3:25, Seamless Loop
  ZERO Western instruments!
"""

from __future__ import annotations

import json
import sys
import time
from pathlib import Path

import numpy as np

THIS_DIR = Path(__file__).resolve().parent
ROOT = THIS_DIR.parent.parent
OUT_DIR = ROOT / "audio" / "ost_japanese"
sys.path.insert(0, str(THIS_DIR))

from engine import PRESETS, RolandBank, TrackMixer, export_audio, synth_bonsho_bell, synth_rain_bed
from jp_instruments import (
    AITAKE,
    DynamicMixer,
    TempoMap,
    add_hyoshigi_kizami,
    synth_biwa_sawari,
    synth_hichiriki_embai,
    synth_hyoshigi,
    synth_kagura_suzu,
    synth_koto_oshide,
    synth_kotsuzumi,
    synth_nohkan_hishigi,
    synth_orin_bowl,
    synth_otsuzumi,
    synth_shime_daiko,
    synth_sho_aitake,
)
from jp_orchestra import (
    synth_chappa,
    synth_dora_gong,
    synth_jushichigen_bass,
    synth_kokyu_bowed,
    synth_mokugyo,
    synth_odaiko,
    synth_okedo_daiko,
    synth_ryuteki,
    synth_tsugaru_tataki,
)


# =============================================================================
# TRACK 01: KAMIYAMA SHRINE (100% PURE JAPANESE CALM / SAFE ROOM) — ~3:36
# =============================================================================
def compose_fulljp_calm(bank: RolandBank) -> dict:
    bpm = 62.0
    total_bars = 56  # 56 * 4 * (60/62) = 216.77s (3m 37s)
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=9.5, seed=1101)

    # Gentle rain falling on cedar temple eaves
    mx.add_stereo(synth_rain_bed(mx.loop_sec, gain=0.025, dark=False, seed=111), 0.0, reverb=0.16)

    # D In-Sen / Hirajoshi / Yo meditative progression:
    # (17-string bass root, 13-string koto 5-note voicing, sho key)
    prog_A = [
        (38, [50, 57, 62, 63, 67], "ichi_d"),   # D In-Sen (D-A-D-Eb-G)
        (34, [46, 53, 57, 62, 65], "ichi_d"),   # Bb warm shelter
        (43, [55, 58, 62, 67, 69], "insen_d"),  # Gm
        (45, [52, 57, 62, 64, 67], "ichi_d"),   # A sus4
        (38, [50, 57, 62, 65, 69], "ichi_d"),   # Dm
        (39, [51, 58, 62, 67, 70], "insen_d"),  # Eb (In-Sen poetic sigh!)
        (43, [50, 55, 60, 62, 67], "ichi_d"),   # G sus
        (45, [52, 57, 60, 64, 67], "insen_d"),  # Am7 -> D
    ]
    prog_B = [
        (34, [46, 53, 57, 62, 65], "ichi_d"),   # Bb
        (36, [48, 55, 60, 62, 67], "ichi_d"),   # C sus2 (Yo warmth!)
        (45, [52, 57, 60, 64, 69], "ichi_d"),   # Am
        (38, [50, 57, 62, 65, 69], "ichi_d"),   # Dm
        (43, [50, 55, 58, 62, 67], "insen_d"),  # Gm
        (39, [51, 58, 62, 67, 70], "insen_d"),  # Eb
        (45, [52, 57, 62, 64, 67], "ichi_d"),   # Asus4
        (45, [52, 57, 60, 64, 69], "ichi_d"),   # Am
    ]

    arp_1 = [0, 1, 2, 4, 3, 2, 1, 2]
    arp_2 = [0, 2, 1, 4, 3, 4, 2, 1]

    # Soulful Japanese In-Sen / Yo melodies for Kokyu (bowed lute), Ryuteki & Shakuhachi
    mel_A = [
        (0.0,  74, 2.5, 0.68), (2.5, 75, 1.5, 0.62),  # D -> Eb In-Sen sigh!
        (4.0,  77, 2.5, 0.70), (6.5, 74, 1.5, 0.62),
        (8.0,  72, 2.0, 0.66), (10.0, 69, 2.0, 0.60),
        (12.0, 69, 3.5, 0.62),
        (16.0, 74, 2.0, 0.70), (18.0, 77, 2.0, 0.72),
        (20.0, 75, 2.5, 0.70), (22.5, 74, 1.5, 0.64),
        (24.0, 72, 2.0, 0.64), (26.0, 69, 2.0, 0.60),
        (28.0, 67, 1.5, 0.58), (29.5, 69, 2.5, 0.60),
    ]
    mel_B = [
        (0.0,  77, 3.0, 0.72), (3.0, 79, 1.0, 0.66),
        (4.0,  81, 2.5, 0.74), (6.5, 79, 1.5, 0.66),
        (8.0,  76, 3.0, 0.68), (11.0, 74, 1.0, 0.62),
        (12.0, 74, 3.5, 0.66),
        (16.0, 77, 2.0, 0.70), (18.0, 79, 2.0, 0.72),
        (20.0, 79, 2.5, 0.74), (22.5, 77, 1.5, 0.66),
        (24.0, 75, 3.0, 0.70), (27.0, 74, 1.0, 0.62),
        (28.0, 72, 3.5, 0.64),
    ]
    shaku_C = [
        (1.0,  74, 3.0, 0.68), (4.5, 72, 3.0, 0.62),
        (8.0,  69, 3.6, 0.66), (13.0, 67, 2.6, 0.58),
        (16.5, 70, 2.5, 0.64), (19.5, 69, 2.0, 0.60), (21.5, 65, 2.4, 0.56),
        (24.0, 63, 3.2, 0.62), (28.0, 62, 3.6, 0.60),
    ]

    # Temple Bells, Buddhist Orin Bowls & Shrine Maiden Kagura-suzu
    for bbar in (0, 24, 32, 48):
        mx.add_stereo(synth_bonsho_bell(freq_hz=73.42, dur_sec=11.5, gain=0.30), bbar * 4.0 * mx.beat_sec, reverb=0.78)
    for obar, ofreq in [(0, 587.33), (8, 880.0), (16, 587.33), (24, 880.0), (32, 587.33), (40, 880.0), (52, 587.33)]:
        mx.add_stereo(synth_orin_bowl(freq_hz=ofreq, dur_sec=8.5, vel=0.56), (obar * 4.0 + 0.5) * mx.beat_sec, reverb=0.80)
    for sbar in (3, 11, 23, 31, 39, 47, 51):
        mx.add_stereo(synth_kagura_suzu(dur_sec=1.7, shakes=3, vel=0.40, seed=120 + sbar), (sbar * 4.0 + 2.5) * mx.beat_sec, reverb=0.74)

    # Continuous breathing Gagaku Sho (笙) shrine clouds across all movements!
    for sbar in range(0, total_bars, 4):
        skey = "insen_d" if (sbar % 8 == 4) else "ichi_d"
        sg = 0.52 if (24 <= sbar < 48) else 0.44
        mx.add_stereo(synth_sho_aitake(AITAKE[skey], dur_sec=15.5, attack=2.6, release=3.4, gain=sg, brightness=0.58),
                      sbar * 4.0 * mx.beat_sec, reverb=0.70)

    for bar in range(total_bars):
        b0 = bar * 4.0
        root, koto_v, _ = prog_B[bar - 24] if (24 <= bar < 32) else prog_A[bar % 8]
        in_intro = bar < 8
        in_a1 = 8 <= bar < 16
        in_a2 = 16 <= bar < 24
        in_b = 24 <= bar < 32
        in_c = 32 <= bar < 40
        in_a3 = 40 <= bar < 48
        in_outro = bar >= 48

        # 1. Warm Deep 17-String Bass Koto (Jushichigen) — the velvet anchor of the sanctuary!
        mx.add_mono(synth_jushichigen_bass(root, dur_sec=4.2 * mx.beat_sec, vel=0.68 if (in_intro or in_outro) else 0.78, seed=1100 + bar),
                    b0 * mx.beat_sec, pan=-0.08, reverb=0.46)
        if in_a2 or in_b or in_a3:
            mx.add_mono(synth_jushichigen_bass(root + 7, dur_sec=2.0 * mx.beat_sec, vel=0.58, seed=1200 + bar),
                        (b0 + 2.0) * mx.beat_sec, pan=-0.12, reverb=0.48)

        # 2. Delicate 13-String Koto Arpeggios + Oshide Pitch Bends + Sararin Glissandos!
        if not in_c:
            pat = arp_1 if bar % 2 == 0 else arp_2
            dyn = [0.68, 0.50, 0.58, 0.66, 0.54, 0.58, 0.48, 0.46]
            sc = 0.80 if (in_intro or in_outro) else 0.96
            for step, idx in enumerate(pat):
                if bar == 55 and step >= 5:
                    continue
                mx.play(bank, PRESETS["koto"], b0 + step * 0.5, koto_v[idx] + 12, 1.5, vel=dyn[step] * sc, human_ms=14.0,
                        pan_override=-0.26 if step % 2 == 0 else 0.28)
            # Signature Koto Oshide string-press bend!
            if bar % 2 == 1:
                mx.add_mono(synth_koto_oshide(62 if bar % 4 == 1 else 67, bend_semitones=1.0, dur_sec=2.5, vel=0.64),
                            (b0 + 2.0) * mx.beat_sec, pan=0.34, reverb=0.60)
            # Ethereal Koto sararin glissando into Bridge B & Reprise A3!
            if bar in (23, 39):
                for gi, gn in enumerate([50, 57, 62, 63, 67, 69, 74, 75, 79, 81, 86]):
                    mx.play(bank, PRESETS["koto"], b0 + 2.2 + gi * 0.15, gn, 1.8, vel=0.48 + gi * 0.02, human_ms=6.0)
        else:
            # Interlude C: Meditative Zen Shrine (Koto Oshide + Biwa + soft Mokugyo + Kotsuzumi + Shakuhachi!)
            mx.add_mono(synth_koto_oshide(62 if bar % 2 == 0 else 67, bend_semitones=1.0, dur_sec=3.0, vel=0.62),
                        (b0 + 0.5) * mx.beat_sec, pan=0.32, reverb=0.64)
            mx.add_mono(synth_biwa_sawari(root + 12, dur_sec=2.6, vel=0.52, sawari_amt=0.42), (b0 + 2.0) * mx.beat_sec, pan=-0.34, reverb=0.60)
            mx.add_mono(synth_kotsuzumi(base_hz=185.0, bend_ratio=1.22, vel=0.42), (b0 + 3.0) * mx.beat_sec, pan=-0.24, reverb=0.64)

        # 3. Soft meditative Buddhist Mokugyo temple woodblock pulse (A2, C, A3)
        if in_a2 or in_c or in_a3:
            for mt in (0.0, 2.0):
                mx.add_mono(synth_mokugyo(freq_hz=380.0 if mt == 0 else 410.0, vel=0.28), (b0 + mt) * mx.beat_sec, pan=0.22, reverb=0.62)

        # 4. Sustained warm low Kokyu (Japanese bowed lute) harmony pad in A2, B, A3!
        if in_a2 or in_b or in_a3:
            mx.add_mono(synth_kokyu_bowed(koto_v[1], 4.2 * mx.beat_sec, vel=0.50 if in_b else 0.42, glide_from=-1.0),
                        b0 * mx.beat_sec, pan=-0.30, reverb=0.66)
            mx.add_mono(synth_kokyu_bowed(koto_v[2], 4.2 * mx.beat_sec, vel=0.46 if in_b else 0.38, glide_from=0.0),
                        b0 * mx.beat_sec, pan=0.28, reverb=0.66)

        # 5. Soft poetic Biwa accents in A1, B, A3
        if (in_a1 or in_b or in_a3) and bar % 2 == 0:
            mx.add_mono(synth_biwa_sawari(koto_v[0], dur_sec=2.5, vel=0.50, sawari_amt=0.38), (b0 + 0.25) * mx.beat_sec, pan=-0.36, reverb=0.58)

    # Pure Japanese Melodic Voices:
    # A1 (bars 8..15): Weeping Kokyu solo!
    for bt, n, dur, v in mel_A:
        mx.add_mono(synth_kokyu_bowed(n, dur * mx.beat_sec, vel=v, glide_from=-1.0), (8 * 4.0 + bt) * mx.beat_sec, pan=-0.12, reverb=0.64, delay=0.20)
    # A2 (bars 16..23): Noble Ryuteki (Dragon Flute) + Kokyu harmony!
    for bt, n, dur, v in mel_A:
        mx.add_mono(synth_ryuteki(n, dur * mx.beat_sec, vel=v * 0.94, glide_from=-1.0), (16 * 4.0 + bt) * mx.beat_sec, pan=0.14, reverb=0.64, delay=0.22)
        mx.add_mono(synth_kokyu_bowed(n - 12, dur * mx.beat_sec, vel=v * 0.68), (16 * 4.0 + bt) * mx.beat_sec, pan=-0.20, reverb=0.62)
    # Bridge B (bars 24..31): Emotional Ryuteki + Shakuhachi + Kokyu trio!
    for bt, n, dur, v in mel_B:
        mx.add_mono(synth_ryuteki(n, dur * mx.beat_sec, vel=v * 0.92, glide_from=-1.0), (24 * 4.0 + bt) * mx.beat_sec, pan=0.16, reverb=0.66, delay=0.22)
        mx.add_mono(synth_kokyu_bowed(n - 12, dur * mx.beat_sec, vel=v * 0.80, glide_from=-1.0), (24 * 4.0 + bt) * mx.beat_sec, pan=-0.18, reverb=0.64)
    # Interlude C (bars 32..39): Zen Shakuhachi solo + distant mournful Hichiriki answer!
    for bt, n, dur, v in shaku_C:
        mx.play(bank, PRESETS["shakuhachi"], 32 * 4.0 + bt, n, dur, vel=v, human_ms=16.0)
    mx.add_mono(synth_hichiriki_embai(69, 3.8, glide_from_semitones=-2.0, vel=0.46), (38 * 4.0 + 1.0) * mx.beat_sec, pan=-0.24, reverb=0.74, delay=0.25)
    # Reprise A3 (bars 40..47): Full warm Kokyu + Ryuteki + Koto harmony!
    for bt, n, dur, v in mel_A:
        mx.add_mono(synth_kokyu_bowed(n, dur * mx.beat_sec, vel=v * 0.96, glide_from=-1.0), (40 * 4.0 + bt) * mx.beat_sec, pan=-0.14, reverb=0.64)
        mx.add_mono(synth_ryuteki(n, dur * mx.beat_sec, vel=v * 0.84, glide_from=-1.0), (40 * 4.0 + bt) * mx.beat_sec, pan=0.16, reverb=0.66)

    stereo = mx.mixdown(
        rt60=4.0, predelay_ms=28.0, reverb_brightness=0.50, reverb_return=0.94,
        delay_beats=0.75, delay_feedback=0.38, delay_lp_hz=2600.0, delay_return=0.46,
        chorus_rate=0.28, chorus_depth_ms=4.5, chorus_return=0.44,
        warmth=0.18, width=1.22, low_shelf_db=2.2, mid_dip_db=-1.2, high_shelf_db=0.6,
        target_rms_db=-15.5, seed=1101,
    )
    return export_audio(stereo, OUT_DIR / "01_jp_kamiyama_shrine_calm.mp3", title="Kamiyama Shrine (Pure Traditional Japanese Calm)")


# =============================================================================
# TRACK 02: SHIMOKAWA YOKAI PATROL (100% PURE JAPANESE EXPLORE: 64->84->64 BPM)
# =============================================================================
def compose_fulljp_explore(bank: RolandBank) -> dict:
    tmap = TempoMap([
        (0.0,   64.0),
        (112.0, 66.0),
        (176.0, 84.0),   # Creeping Yokai Dread acceleration!
        (192.0, 64.0),   # Sudden haunted shrine silence
        (240.0, 72.0),
        (272.0, 64.0),   # Seamless loop return
    ])
    mx = DynamicMixer(tmap, total_beats=272.0, tail_sec=9.5, seed=2202)

    mx.add_stereo(synth_rain_bed(mx.loop_sec, gain=0.036, dark=True, seed=222), 0.0, reverb=0.24)

    # E Hirajoshi (E, F#, G, B, C) & E Iwato (E, F, A, Bb, D)
    roots = [40, 41, 48, 47]  # E2, F2 (b2 chill!), C3, B2

    # Giant Bonsho Temple Bells + Buddhist Orin + Suffocating Sho Clouds
    for bbar, bf in [(0, 82.41), (16, 82.41), (32, 87.31), (44, 82.41), (60, 82.41)]:
        mx.add_stereo(synth_bonsho_bell(freq_hz=bf, dur_sec=11.5, gain=0.34), mx.b2s(bbar * 4.0), reverb=0.80)
    for obar in (4, 20, 44, 56):
        mx.add_stereo(synth_orin_bowl(freq_hz=659.25, dur_sec=9.0, vel=0.56), mx.b2s(obar * 4.0 + 1.0), reverb=0.82)
    for sbar, skey, sg in [(0, "hyojo_e", 0.50), (16, "hira_e", 0.54), (32, "hira_e", 0.62), (44, "hyojo_e", 0.46), (56, "hira_e", 0.50)]:
        mx.add_stereo(synth_sho_aitake(AITAKE[skey], dur_sec=17.0, attack=2.5, release=3.2, gain=sg, brightness=0.60), mx.b2s(sbar * 4.0), reverb=0.72)

    # Haunting Solo Japanese Winds: Hichiriki Embai + Shakuhachi + Nohkan!
    hichi_phrases = [
        (8 * 4.0 + 1.0,  64, 4.0, -2.0, 0.64),
        (10 * 4.0 + 2.0, 65, 3.8, -1.5, 0.68),  # F natural Phrygian/Iwato!
        (13 * 4.0 + 0.5, 71, 4.2, -2.5, 0.66),
        (16 * 4.0 + 1.0, 64, 4.5, -2.0, 0.62),
        (52 * 4.0 + 1.0, 71, 4.2, -2.5, 0.64),
        (55 * 4.0 + 1.5, 65, 4.0, -1.5, 0.66),
    ]
    for bt, mn, db, gl, v in hichi_phrases:
        mx.add_mono(synth_hichiriki_embai(mn, mx.d2s(bt, db), glide_from_semitones=gl, vel=v), mx.b2s(bt), pan=-0.24, reverb=0.72, delay=0.25)

    shaku_patrol = [
        (2.0, 64, 3.5, 0.64), (6.5, 67, 2.5, 0.58), (10.0, 66, 3.5, 0.60), (15.0, 65, 3.0, 0.56),
        (20.0, 71, 3.5, 0.66), (24.5, 72, 2.5, 0.60), (27.5, 71, 3.5, 0.56), (33.0, 67, 3.0, 0.54), (37.0, 64, 4.0, 0.52),
    ]
    for bt, n, dur, v in shaku_patrol:
        mx.play(bank, PRESETS["shakuhachi"], 20 * 4.0 + bt, n, dur, vel=v, human_ms=16.0)

    mx.add_mono(synth_nohkan_hishigi(76, 4.0, vel=0.60, shriek=False), mx.b2s(28 * 4.0 + 1.5), pan=0.28, reverb=0.76)
    mx.add_mono(synth_nohkan_hishigi(77, 3.4, vel=0.72, shriek=True), mx.b2s(38 * 4.0 + 2.0), pan=0.26, reverb=0.72)

    for bar in range(68):
        b0 = bar * 4.0
        root = roots[bar % 4]
        sec_intro = bar < 8
        sec_a = 8 <= bar < 20
        sec_b = 20 <= bar < 32
        sec_c = 32 <= bar < 44     # Creeping acceleration 66 -> 84 BPM!
        sec_d = 44 <= bar < 52     # Haunted alley silence
        sec_e = 52 <= bar < 62
        sec_out = bar >= 62

        # 1. Deep 17-String Bass Koto + Ghostly Eerie Kokyu Bowed Swells
        if bar % 2 == 0:
            mx.add_mono(synth_jushichigen_bass(root - 12 if root > 45 else root, dur_sec=mx.d2s(b0, 6.0), vel=0.72 if sec_c else 0.60, seed=2200 + bar),
                        mx.b2s(b0), pan=0.0, reverb=0.52)
            # Weeping eerie Kokyu minor-2nd & tritone swells!
            k_n = 64 if (bar % 4 == 0) else (65 if sec_c else 71)
            mx.add_mono(synth_kokyu_bowed(k_n, mx.d2s(b0, 7.2), vel=0.56 if sec_c else 0.44, glide_from=-1.0, eerie=True),
                        mx.b2s(b0 + 0.5), pan=-0.26 if bar % 4 == 0 else 0.26, reverb=0.72)

        # 2. Sparse Koto Hirajoshi lonely plucks + Oshide pitch bends (replaces lonely RE piano!)
        if sec_intro or sec_a or sec_e or sec_out:
            if bar % 2 == 0:
                hiraj = [64, 66, 67, 71, 72, 76, 77]
                for ii, (off, hi) in enumerate([(0.5, 0), (2.0, 2), (3.0, 4)]):
                    mx.play(bank, PRESETS["koto"], b0 + off, hiraj[(bar + hi) % len(hiraj)], 2.2, vel=0.52 - ii * 0.05, human_ms=18.0,
                            pan_override=-0.30 if ii % 2 == 0 else 0.34)
            else:
                mx.add_mono(synth_koto_oshide(64, bend_semitones=1.0, dur_sec=2.6, vel=0.58), mx.b2s(b0 + 1.5), pan=0.32, reverb=0.64)

        # 3. Phantom Noh Kotsuzumi / Otsuzumi + Ghostly Mokugyo temple knocks + Biwa Sawari!
        if sec_a or sec_b or sec_e:
            mx.add_mono(synth_mokugyo(freq_hz=370.0, vel=0.38), mx.b2s(b0 + 0.0), pan=0.28, reverb=0.66)
            if bar % 2 == 0:
                mx.add_mono(synth_kotsuzumi(base_hz=195.0, bend_ratio=1.28, vel=0.58), mx.b2s(b0 + 1.5), pan=-0.32, reverb=0.62)
                mx.add_mono(synth_biwa_sawari(52 if bar % 4 == 0 else 53, dur_sec=2.6, vel=0.68, sawari_amt=0.78), mx.b2s(b0 + 3.0), pan=0.30, reverb=0.60)
            else:
                mx.add_mono(synth_otsuzumi(vel=0.54), mx.b2s(b0 + 2.5), pan=0.30, reverb=0.58)

        # 4. Creeping Dread Acceleration (Section C: bars 32..43, 66 -> 84 BPM!)
        if sec_c:
            # Accelerating O-daiko heartbeat + Shime-daiko + Mokugyo + Biwa Sawari + dissonant Kokyu!
            mx.add_mono(synth_odaiko(freq_hz=55.0, vel=0.76, dur_sec=1.0), mx.b2s(b0), reverb=0.45)
            mx.add_mono(synth_odaiko(freq_hz=52.0, vel=0.56, dur_sec=0.8), mx.b2s(b0 + 0.75), reverb=0.45)
            mx.add_mono(synth_kotsuzumi(base_hz=208.0, bend_ratio=1.32, vel=0.68), mx.b2s(b0 + 2.0), pan=-0.28, reverb=0.50)
            for s in (0.0, 1.5, 2.5, 3.5):
                mx.add_mono(synth_shime_daiko(rim=(s in (1.5, 3.5)), vel=0.50), mx.b2s(b0 + s), pan=0.24, reverb=0.38)
            mx.add_mono(synth_kokyu_bowed(70 if bar % 2 == 0 else 65, mx.d2s(b0, 4.2), vel=0.62, glide_from=-1.0, eerie=True),
                        mx.b2s(b0), pan=0.22, reverb=0.64)
            if bar % 2 == 0:
                mx.add_mono(synth_biwa_sawari(40 if bar % 4 == 0 else 41, dur_sec=2.0, vel=0.78, sawari_amt=0.84), mx.b2s(b0 + 0.5), pan=-0.30, reverb=0.54)
            if bar == 42:
                add_hyoshigi_kizami(mx, mx.b2s(b0 + 1.0), mx.d2s(b0 + 1.0, 5.5), hits=10, vel_start=0.48, vel_end=0.86, pan=0.26, reverb=0.54)

        # 5. Haunted Corridor False Calm (Section D: bars 44..51) — Kagura-suzu + sparse high Koto + Mokugyo!
        if sec_d:
            if bar in (45, 47, 49):
                for i, mn in enumerate([76, 77, 83, 76, 71, 72]):
                    mx.play(bank, PRESETS["koto"], b0 + i * 0.62, mn, 1.5, vel=0.42 - i * 0.03, human_ms=22.0)
            if bar in (46, 50):
                mx.add_stereo(synth_kagura_suzu(dur_sec=1.6, shakes=4, vel=0.54, seed=280 + bar), mx.b2s(b0 + 2.0), reverb=0.74)
            if bar == 48:
                mx.add_mono(synth_hyoshigi(pitch_scale=0.95, vel=0.58), mx.b2s(b0 + 1.0), pan=-0.38, reverb=0.78)

    stereo = mx.mixdown(
        rt60=4.3, predelay_ms=32.0, reverb_brightness=0.46, reverb_return=0.98,
        delay_beats=0.75, delay_feedback=0.46, delay_lp_hz=2300.0, delay_return=0.54,
        chorus_rate=0.26, chorus_depth_ms=5.0, chorus_return=0.42,
        warmth=0.22, width=1.24, low_shelf_db=2.8, mid_dip_db=-1.6, high_shelf_db=0.0,
        target_rms_db=-15.0, seed=2202,
    )
    return export_audio(stereo, OUT_DIR / "02_jp_shimokawa_yokai_explore.mp3", title="Shimokawa Yokai Patrol (Pure Traditional Japanese Explore)")


# =============================================================================
# TRACK 04: ONMYO SHRINE VAULT (100% PURE JAPANESE GACHA / RELIQUARY) — ~3:16
# =============================================================================
def compose_fulljp_gacha(bank: RolandBank) -> dict:
    bpm = 88.0
    total_bars = 72  # 72 * 4 * (60/88) = 196.36s (3m 16s)
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=8.5, seed=4404)

    mx.add_stereo(synth_rain_bed(mx.loop_sec, gain=0.015, dark=False, seed=444), 0.0, reverb=0.14)

    # A Minor / Hirajoshi / Yo / Oshiki Gagaku sacred lantern vault progression
    prog_vault = [
        (33, [45, 52, 57, 59, 60, 64], [72, 76, 79]),  # Am9
        (29, [41, 48, 52, 57, 59, 64], [71, 76, 81]),  # Fmaj7(#11)
        (38, [50, 57, 60, 64, 65, 69], [72, 74, 77]),  # Dm9
        (40, [47, 52, 57, 59, 64, 67], [71, 74, 76]),  # Esus4
        (33, [45, 52, 57, 59, 60, 64], [72, 76, 83]),  # Am9
        (31, [43, 50, 55, 59, 62, 64], [74, 76, 79]),  # G6 (Yo brightness!)
        (29, [41, 48, 52, 57, 60, 64], [72, 76, 81]),  # Fmaj7
        (40, [47, 52, 55, 59, 62, 64], [71, 76, 79]),  # Em7
    ]
    prog_mythic = [
        (29, [41, 48, 52, 57, 60, 64], [76, 79, 81]),  # Fmaj7
        (31, [43, 50, 55, 59, 62, 64], [74, 79, 83]),  # G6
        (40, [47, 52, 55, 59, 62, 64], [74, 76, 79]),  # Em7
        (33, [45, 52, 57, 59, 60, 64], [76, 79, 84]),  # Am9
        (38, [50, 57, 60, 64, 65, 69], [74, 77, 81]),  # Dm9
        (31, [43, 50, 55, 59, 62, 67], [74, 79, 83]),  # G13
        (36, [48, 55, 59, 62, 64, 67], [76, 79, 83]),  # Cmaj9 (Golden Relic Reveal!)
        (40, [47, 52, 57, 59, 62, 64], [76, 79, 81]),  # Esus4
    ]

    koto_pat = [0, 2, 3, 5, 4, 3, 2, 4]
    koto_vel = [0.70, 0.52, 0.60, 0.66, 0.54, 0.58, 0.50, 0.56]

    mel_vault = [
        (0.0,  76, 1.5, 0.70), (1.5, 79, 1.0, 0.64), (2.5, 76, 1.5, 0.62),
        (4.0,  71, 2.5, 0.68), (6.5, 72, 1.5, 0.62),
        (8.0,  74, 2.0, 0.70), (10.0, 72, 1.0, 0.62), (11.0, 69, 1.0, 0.58),
        (12.0, 71, 3.0, 0.66), (15.0, 69, 1.0, 0.58),
        (16.0, 69, 2.5, 0.68), (18.5, 72, 1.5, 0.64),
        (20.0, 74, 2.5, 0.70), (22.5, 76, 1.5, 0.66),
        (24.0, 79, 2.0, 0.72), (26.0, 76, 2.0, 0.66),
        (28.0, 74, 1.5, 0.64), (29.5, 71, 2.5, 0.62),
    ]
    mel_mythic = [
        (0.0,  81, 2.5, 0.74), (2.5, 79, 1.5, 0.68),
        (4.0,  79, 2.0, 0.72), (6.0, 76, 2.0, 0.66),
        (8.0,  74, 2.5, 0.70), (10.5, 76, 1.5, 0.66),
        (12.0, 79, 3.5, 0.74),
        (16.0, 77, 2.0, 0.70), (18.0, 76, 1.0, 0.66), (19.0, 74, 1.0, 0.64),
        (20.0, 79, 2.5, 0.74), (22.5, 76, 1.5, 0.68),
        (24.0, 83, 3.0, 0.76), (27.0, 81, 1.0, 0.70),
        (28.0, 79, 3.5, 0.70),
    ]

    # Sacred Shrine Kagura-suzu & Orin chimes marking Gacha chapters!
    for sb in (0, 8, 24, 40, 48, 56, 66):
        mx.add_stereo(synth_kagura_suzu(dur_sec=1.8, shakes=5, vel=0.58, seed=450 + sb), sb * 4.0 * mx.beat_sec, reverb=0.70)
        mx.add_stereo(synth_orin_bowl(freq_hz=880.0 if sb >= 40 else 440.0, dur_sec=7.5, vel=0.54), (sb * 4.0 + 0.25) * mx.beat_sec, reverb=0.74)

    # Heavenly Imperial Gagaku Sho (Oshiki A cluster!) hovering gently throughout & soaring in Mythic Bridge C!
    for sbar in range(0, total_bars, 8):
        in_c = 40 <= sbar < 56
        mx.add_stereo(synth_sho_aitake(AITAKE["oshiki_a"], dur_sec=21.0, attack=2.2, release=3.0, gain=0.58 if in_c else 0.34, brightness=0.80 if in_c else 0.60),
                      sbar * 4.0 * mx.beat_sec, reverb=0.68)

    for bar in range(total_bars):
        b0 = bar * 4.0
        in_intro = bar < 8
        in_a = 8 <= bar < 24
        in_b = 24 <= bar < 40
        in_c = 40 <= bar < 56
        in_a2 = 56 <= bar < 66
        in_out = bar >= 66

        root, k_arp, spark = prog_mythic[(bar - 40) % 8] if in_c else prog_vault[bar % 8]

        # 1. Hypnotic Dual 13-String Koto Weaving Pattern (left & right stereo silk cascade!)
        g_sc = 0.85 if (in_intro or in_out) else 1.0
        for step, idx in enumerate(koto_pat):
            if bar == 71 and step >= 6:
                continue
            mx.play(bank, PRESETS["koto"], b0 + step * 0.5, k_arp[idx] + 12, 1.35, vel=koto_vel[step] * g_sc, human_ms=10.0, pan_override=-0.30)
            if step in (0, 2, 4, 6):
                mx.play(bank, PRESETS["koto"], b0 + step * 0.5 + 0.25, k_arp[(idx + 2) % 6] + 12, 1.2, vel=0.46 * g_sc, human_ms=11.0, pan_override=0.32)

        # Expressive Koto Oshide bends & crisp Shamisen counter-grooves!
        if (in_a or in_b or in_a2) and bar % 2 == 1:
            mx.add_mono(synth_koto_oshide(69 if bar % 4 == 1 else 64, bend_semitones=1.0, dur_sec=1.9, vel=0.56), (b0 + 3.0) * mx.beat_sec, pan=0.36, reverb=0.54)
        if in_a or in_b or in_c or in_a2:
            # Playful syncopated Shamisen pluck accents
            for sh_t, sh_i in [(0.5, 2), (1.5, 4), (3.0, 3)]:
                mx.play(bank, PRESETS["shamisen"], b0 + sh_t, k_arp[sh_i] + 12, 0.55, vel=0.48 if not in_c else 0.56, human_ms=8.0, pan_override=0.22)

        # 2. Deep Warm 17-String Bass Koto (Jushichigen) Walking Groove!
        if in_a or in_b or in_c or in_a2:
            bv = 0.80 if in_c else 0.72
            mx.add_mono(synth_jushichigen_bass(root + 12, dur_sec=1.6 * mx.beat_sec, vel=bv, seed=4400 + bar), (b0 + 0.0) * mx.beat_sec, pan=0.0, reverb=0.30)
            mx.add_mono(synth_jushichigen_bass(root + 19, dur_sec=1.0 * mx.beat_sec, vel=bv * 0.82, seed=4500 + bar), (b0 + 1.5) * mx.beat_sec, pan=-0.06, reverb=0.30)
            mx.add_mono(synth_jushichigen_bass(root + 12, dur_sec=1.3 * mx.beat_sec, vel=bv * 0.88, seed=4600 + bar), (b0 + 2.5) * mx.beat_sec, pan=0.0, reverb=0.30)
        elif bar % 2 == 0:
            mx.add_mono(synth_jushichigen_bass(root + 12, dur_sec=4.0 * mx.beat_sec, vel=0.58, seed=4700 + bar), b0 * mx.beat_sec, pan=0.0, reverb=0.44)

        # 3. Nocturnal Japanese Shrine Matsuri Pulse: Soft O-daiko + Okedo + Kotsuzumi + Chappa + Hyoshigi!
        if in_a or in_b or in_c or in_a2:
            mx.add_mono(synth_odaiko(freq_hz=65.41, vel=0.54 if not in_c else 0.64, dur_sec=0.7), (b0 + 0.0) * mx.beat_sec, pan=0.0, reverb=0.36)
            mx.add_mono(synth_odaiko(freq_hz=65.41, vel=0.42, dur_sec=0.6), (b0 + 2.5) * mx.beat_sec, pan=0.0, reverb=0.36)
            mx.add_mono(synth_okedo_daiko(freq_hz=152.0, rim=False, vel=0.48), (b0 + 1.0) * mx.beat_sec, pan=-0.18, reverb=0.38)
            mx.add_mono(synth_kotsuzumi(base_hz=215.0, bend_ratio=1.24, vel=0.52), (b0 + 3.0) * mx.beat_sec, pan=-0.28, reverb=0.44)
            for ch_t in (0.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5):
                mx.add_mono(synth_chappa(open_cym=False, vel=0.28 if ch_t % 1.0 == 0 else 0.18), (b0 + ch_t) * mx.beat_sec, pan=0.32, reverb=0.34)
            # Soft Hyoshigi roulette anticipation ticks in B & C!
            if in_b or in_c:
                mx.add_mono(synth_hyoshigi(pitch_scale=1.16, vel=0.26), (b0 + 1.5) * mx.beat_sec, pan=0.34, reverb=0.42)
                mx.add_mono(synth_hyoshigi(pitch_scale=1.22, vel=0.24), (b0 + 3.5) * mx.beat_sec, pan=-0.32, reverb=0.42)

        # 4. Mythic Ascension Bridge C (bars 40..55): Lush Kokyu Harmony + Cascading Koto Glissandos + Hichiriki glow!
        if in_c:
            mx.add_mono(synth_kokyu_bowed(k_arp[2] + 12, 4.1 * mx.beat_sec, vel=0.52, glide_from=-1.0), b0 * mx.beat_sec, pan=-0.28, reverb=0.60)
            mx.add_mono(synth_kokyu_bowed(k_arp[4] + 12, 4.1 * mx.beat_sec, vel=0.46), b0 * mx.beat_sec, pan=0.28, reverb=0.60)
            if bar in (46, 54):
                for ri, rn in enumerate([60, 62, 64, 67, 69, 72, 74, 76, 79, 81, 84, 86]):
                    mx.play(bank, PRESETS["koto"], b0 + 0.5 + ri * 0.16, rn, 1.8, vel=0.54 + ri * 0.02, human_ms=5.0)
                mx.add_stereo(synth_kagura_suzu(dur_sec=1.6, shakes=5, vel=0.62, seed=490 + bar), (b0 + 0.5) * mx.beat_sec, reverb=0.68)

    # Pure Japanese Melodies across A, B, C, A':
    for bt, n, dur, v in mel_vault:
        mx.add_mono(synth_ryuteki(n, dur * mx.beat_sec, vel=v * 0.90, glide_from=-1.0), (8 * 4.0 + bt) * mx.beat_sec, pan=-0.12, reverb=0.56, delay=0.20)
        mx.play(bank, PRESETS["koto"], 16 * 4.0 + bt, n, dur, vel=v, human_ms=10.0)
        mx.add_mono(synth_kokyu_bowed(n - 12, dur * mx.beat_sec, vel=v * 0.68), (16 * 4.0 + bt) * mx.beat_sec, pan=0.18, reverb=0.56)
        mx.add_mono(synth_ryuteki(n, dur * mx.beat_sec, vel=v * 0.90, glide_from=-1.0), (56 * 4.0 + bt) * mx.beat_sec, pan=-0.12, reverb=0.56)
        mx.play(bank, PRESETS["koto"], 56 * 4.0 + bt, n, dur * 0.85, vel=v * 0.66, human_ms=11.0)

    shaku_b = [
        (2.0, 69, 3.0, 0.62), (6.0, 71, 2.5, 0.58), (10.0, 72, 3.0, 0.62), (14.0, 69, 2.5, 0.56),
        (18.0, 76, 3.0, 0.64), (22.0, 74, 2.5, 0.58), (26.0, 72, 3.0, 0.60), (30.0, 71, 3.0, 0.56),
        (34.0, 69, 3.5, 0.62), (38.0, 74, 2.5, 0.60), (42.0, 76, 3.5, 0.64), (48.0, 71, 4.0, 0.58),
    ]
    for bt, n, dur, v in shaku_b:
        mx.play(bank, PRESETS["shakuhachi"], 24 * 4.0 + bt, n, dur, vel=v, human_ms=14.0)

    for rep, base_bar in enumerate((40, 48)):
        for bt, n, dur, v in mel_mythic:
            mx.play(bank, PRESETS["shinobue"], base_bar * 4.0 + bt, n, dur * 0.92, vel=v * (0.84 if rep == 0 else 0.94), human_ms=9.0)
            mx.add_mono(synth_ryuteki(n, dur * mx.beat_sec, vel=v * 0.78, glide_from=-1.0), (base_bar * 4.0 + bt) * mx.beat_sec, pan=-0.16, reverb=0.58)
            if rep == 1 and bt in (0.0, 12.0, 24.0):
                mx.add_mono(synth_hichiriki_embai(n - 12, dur * mx.beat_sec, glide_from_semitones=-2.0, vel=0.58), (base_bar * 4.0 + bt) * mx.beat_sec, pan=0.22, reverb=0.60)

    stereo = mx.mixdown(
        rt60=3.2, predelay_ms=22.0, reverb_brightness=0.58, reverb_return=0.84,
        delay_beats=0.75, delay_feedback=0.38, delay_lp_hz=3200.0, delay_return=0.44,
        chorus_rate=0.38, chorus_depth_ms=4.4, chorus_return=0.46,
        warmth=0.18, width=1.22, low_shelf_db=2.2, mid_dip_db=-1.0, high_shelf_db=1.0,
        target_rms_db=-14.5, seed=4404,
    )
    return export_audio(stereo, OUT_DIR / "04_jp_onmyo_shrine_gacha.mp3", title="Onmyo Shrine Vault (Pure Traditional Japanese Gacha)")


# =============================================================================
# TRACK 08: KAIDAN BLACKOUT (100% PURE JAPANESE HAUNTED SHRINE DARK AMBIENT)
# =============================================================================
def compose_fulljp_blackout(bank: RolandBank) -> dict:
    bpm = 56.0
    total_bars = 48  # 48 * 4 * (60/56) = 205.71s (3m 26s)
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=10.5, seed=8808)

    # Pure eerie mountain/temple night wind (ZERO electrical synth hum — 100% ancient Japanese Kaidan horror!)
    mx.add_stereo(synth_rain_bed(mx.loop_sec, gain=0.044, dark=True, seed=888), 0.0, reverb=0.38)

    # Suffocating icy Sho Iwato (A-Bb-Eb-E) clusters breathing through the entire 3m 26s!
    for sbar in (0, 10, 20, 30, 40):
        mx.add_stereo(synth_sho_aitake(AITAKE["iwato_a"], dur_sec=24.0, attack=3.4, release=4.2, gain=0.56, brightness=0.56),
                      sbar * 4.0 * mx.beat_sec, reverb=0.84)

    # Giant Bonsho temple tolls, dark shimmering Dora gong, and Buddhist Orin singing bowls!
    for bbar, bf in [(0, 55.0), (16, 58.27), (32, 55.0)]:
        mx.add_stereo(synth_bonsho_bell(freq_hz=bf, dur_sec=14.0, gain=0.40), bbar * 4.0 * mx.beat_sec, reverb=0.86)
    for dbar in (12, 28, 42):
        mx.add_stereo(synth_dora_gong(freq_hz=82.41, dur_sec=12.0, vel=0.46), dbar * 4.0 * mx.beat_sec, reverb=0.86)
    for obar, ofreq in [(3, 440.0), (14, 466.16), (25, 622.25), (37, 440.0)]:
        mx.add_stereo(synth_orin_bowl(freq_hz=ofreq, dur_sec=11.5, vel=0.66), obar * 4.0 * mx.beat_sec, reverb=0.88)

    # Eerie ghostly Buddhist Mokugyo chanting knocks echoing irregularly in empty darkness
    for mbar in (4, 5, 17, 18, 29, 30, 41):
        for off, v in [(0.0, 0.36), (1.5, 0.32), (3.0, 0.38)]:
            mx.add_mono(synth_mokugyo(freq_hz=355.0, vel=v), (mbar * 4.0 + off) * mx.beat_sec, pan=-0.38 if mbar % 2 == 0 else 0.38, reverb=0.84, delay=0.35)

    # Startling Biwa Sawari ghost-story stings, distant Hyoshigi corridor cracks, and Kagura-suzu spirit rattles!
    for jbar, jn in [(6, 45), (13, 46), (21, 51), (29, 45), (36, 46), (44, 45)]:
        mx.add_mono(synth_biwa_sawari(jn, dur_sec=3.4, vel=0.82, sawari_amt=0.90), (jbar * 4.0 + 1.5) * mx.beat_sec, pan=-0.40 if jbar % 2 == 0 else 0.40, reverb=0.78)
    for hbar in (9, 22, 34):
        mx.add_mono(synth_hyoshigi(pitch_scale=0.92, vel=0.68), (hbar * 4.0 + 3.0) * mx.beat_sec, pan=0.44, reverb=0.84, delay=0.32)
    for kbar in (7, 19, 31, 43):
        mx.add_stereo(synth_kagura_suzu(dur_sec=2.0, shakes=4, vel=0.58, seed=840 + kbar), (kbar * 4.0 + 2.0) * mx.beat_sec, reverb=0.84)

    # Weeping eerie Kokyu (bowed Japanese lute) dissonances + Ghostly Nohkan breath + Mournful Hichiriki wails!
    for cbar, cn in [(4, 57), (12, 58), (20, 63), (28, 58), (36, 57), (42, 63)]:
        mx.add_mono(synth_kokyu_bowed(cn, 11.0, vel=0.52, glide_from=-1.0, eerie=True), cbar * 4.0 * mx.beat_sec, pan=-0.28 if cbar % 8 == 4 else 0.28, reverb=0.84)
        mx.add_mono(synth_jushichigen_bass(cn - 24, dur_sec=7.0, vel=0.64, seed=8800 + cbar), cbar * 4.0 * mx.beat_sec, pan=0.0, reverb=0.72)

    mx.add_mono(synth_nohkan_hishigi(69, 5.2, vel=0.58, shriek=False), (15 * 4.0 + 1.0) * mx.beat_sec, pan=0.30, reverb=0.86)
    mx.add_mono(synth_hichiriki_embai(63, 5.6, glide_from_semitones=-2.5, vel=0.54), (26 * 4.0 + 0.5) * mx.beat_sec, pan=-0.28, reverb=0.86)
    mx.add_mono(synth_nohkan_hishigi(75, 4.0, vel=0.64, shriek=True), (38 * 4.0 + 1.5) * mx.beat_sec, pan=0.26, reverb=0.86)
    # Single distant eerie Shakuhachi breath in bar 22
    mx.play(bank, PRESETS["shakuhachi"], 22 * 4.0 + 0.5, 69, 5.0, vel=0.46, human_ms=25.0)

    stereo = mx.mixdown(
        rt60=5.6, predelay_ms=44.0, reverb_brightness=0.38, reverb_return=1.10,
        delay_beats=1.25, delay_feedback=0.50, delay_lp_hz=1900.0, delay_return=0.60,
        chorus_rate=0.20, chorus_depth_ms=6.0, chorus_return=0.48,
        warmth=0.20, width=1.26, low_shelf_db=3.0, mid_dip_db=-1.6, high_shelf_db=-0.6,
        target_rms_db=-16.0, seed=8808,
    )
    return export_audio(stereo, OUT_DIR / "08_jp_kaidan_blackout_ambient.mp3", title="Kaidan Blackout (Pure Traditional Japanese Dark Ambient)")


def main():
    bank = RolandBank()
    print("Rendering 100% Pure Traditional Japanese Batch 1 -> audio/ost_japanese/ ...")
    results = []
    for name, fn in [
        ("01 Pure JP Calm Shrine", compose_fulljp_calm),
        ("02 Pure JP Yokai Explore (Slow->Creeping)", compose_fulljp_explore),
        ("04 Pure JP Onmyo Shrine Gacha", compose_fulljp_gacha),
        ("08 Pure JP Kaidan Blackout Ambient", compose_fulljp_blackout),
    ]:
        t0 = time.time()
        print(f"  -> Rendering {name}...", flush=True)
        info = fn(bank)
        dt = time.time() - t0
        info["render_sec"] = round(dt, 1)
        results.append(info)
        print(f"     DONE in {dt:.1f}s | dur={info['duration_sec']}s | {info['size_kb']} KB | RMS={info['rms_db']} dB | Peak={info['peak_db']} dB")
    print(json.dumps(results, indent=2))


if __name__ == "__main__":
    main()
