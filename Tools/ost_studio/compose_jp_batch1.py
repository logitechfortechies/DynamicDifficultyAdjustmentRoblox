"""
Japanese Traditional (Wagakki) x Resident Evil Survival-Horror Fusion — Batch 1:
  01: Kamiyama Sanctuary (Calm / Safe Room)          — 64 BPM, ~3:26, Seamless Loop
  02: Shimokawa Night Patrol (Gameplay / Explore)    — 66 -> 84 -> 66 BPM, ~3:38, Seamless Loop
  04: Onmyo Reliquary (Gacha / Cases / Merchant)     — 86 BPM, ~3:16, Seamless Loop
  08: Ward Blackout & Interiors (Kaidan Dark Drone)  — 58 BPM, ~3:19, Seamless Loop
"""

from __future__ import annotations

import json
import sys
import time
from pathlib import Path

import numpy as np

THIS_DIR = Path(__file__).resolve().parent
ROOT = THIS_DIR.parent.parent
OUT_DIR = ROOT / "audio" / "ost"
sys.path.insert(0, str(THIS_DIR))

from engine import (
    PRESETS,
    RolandBank,
    TrackMixer,
    export_audio,
    synth_analog_pad_note,
    synth_bonsho_bell,
    synth_bowed_metal,
    synth_fluorescent_hum,
    synth_rain_bed,
    synth_sub_boom,
)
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


# =============================================================================
# TRACK 01: KAMIYAMA SANCTUARY (CALM / JAPANESE SHRINE x RE SAVE ROOM) — ~3:26
# =============================================================================
def compose_jp_calm(bank: RolandBank) -> dict:
    bpm = 64.0
    total_bars = 56  # 56 * 4 * (60/64) = 210.0s (3m 30s)
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=9.5, seed=1996)

    # Gentle rain on Kamiyama Shrine eaves
    mx.add_stereo(synth_rain_bed(mx.loop_sec, gain=0.024, dark=False, seed=101), 0.0, reverb=0.14)

    # D Minor + Japanese In-Sen (D, Eb, G, A, C) Save Room chords
    prog_A = [
        (38, [50, 57, 62, 64, 65], [50, 57, 60, 64]),  # Dm9
        (34, [46, 53, 57, 60, 62], [46, 53, 57, 62]),  # Bbmaj7
        (43, [55, 58, 62, 65, 69], [43, 55, 58, 65]),  # Gm9
        (45, [52, 57, 62, 64, 67], [45, 52, 57, 62]),  # A7sus4
        (38, [50, 57, 62, 64, 65], [50, 57, 60, 64]),  # Dm9
        (39, [51, 58, 62, 65, 67], [39, 51, 58, 62]),  # Ebmaj7 (In-Sen sigh!)
        (43, [50, 55, 58, 62, 65], [43, 50, 58, 62]),  # Gm7
        (45, [52, 55, 58, 61, 64], [45, 52, 55, 61]),  # A7(b9)
    ]
    prog_B = [
        (34, [46, 53, 57, 62, 65], [46, 53, 57, 62]),  # Bbmaj7
        (36, [48, 55, 60, 62, 64], [48, 55, 60, 64]),  # Cadd9
        (45, [52, 57, 60, 64, 67], [45, 52, 60, 64]),  # Am7
        (38, [50, 57, 62, 65, 69], [50, 57, 62, 65]),  # Dm(add9)
        (43, [50, 55, 58, 62, 65], [43, 50, 58, 65]),  # Gm7
        (39, [51, 58, 62, 67, 70], [39, 51, 58, 67]),  # Ebmaj7
        (45, [52, 57, 62, 64, 67], [45, 52, 57, 62]),  # A7sus4
        (45, [52, 55, 61, 64, 67], [45, 52, 61, 64]),  # A7
    ]
    prog_C = [
        (38, [50, 57, 62, 65, 69], [50, 57, 62, 69]),  # Dm
        (36, [48, 55, 60, 62, 67], [48, 55, 60, 67]),  # Csus2
        (34, [46, 53, 57, 62, 65], [46, 53, 57, 65]),  # Bbmaj7
        (45, [52, 57, 60, 64, 69], [45, 52, 60, 64]),  # Am
        (43, [50, 55, 58, 62, 65], [43, 50, 58, 62]),  # Gm7
        (38, [50, 57, 60, 64, 65], [50, 57, 60, 64]),  # Dm9
        (39, [51, 58, 62, 65, 67], [39, 51, 58, 62]),  # Ebmaj7
        (45, [52, 57, 61, 64, 67], [45, 52, 61, 64]),  # A7
    ]

    def get_chord(bar: int):
        if 24 <= bar < 32:
            return prog_B[bar - 24]
        if 32 <= bar < 40:
            return prog_C[bar - 32]
        return prog_A[bar % 8]

    arp_1 = [0, 1, 2, 4, 3, 2, 1, 2]
    arp_2 = [0, 1, 3, 4, 2, 4, 3, 1]

    mel_A = [
        (0.0,  74, 2.5, 0.58), (2.5, 75, 1.5, 0.54),  # D -> Eb In-Sen touch!
        (4.0,  77, 2.5, 0.60), (6.5, 74, 1.5, 0.52),
        (8.0,  72, 2.0, 0.56), (10.0, 69, 2.0, 0.50),
        (12.0, 69, 3.5, 0.52),
        (16.0, 74, 2.0, 0.60), (18.0, 77, 2.0, 0.62),
        (20.0, 75, 2.5, 0.60), (22.5, 74, 1.5, 0.54),
        (24.0, 70, 2.0, 0.54), (26.0, 69, 2.0, 0.52),
        (28.0, 67, 1.5, 0.48), (29.5, 69, 2.5, 0.50),
    ]
    mel_B = [
        (0.0,  77, 3.0, 0.64), (3.0, 79, 1.0, 0.58),
        (4.0,  81, 2.5, 0.66), (6.5, 79, 1.5, 0.58),
        (8.0,  76, 3.0, 0.60), (11.0, 74, 1.0, 0.54),
        (12.0, 74, 3.5, 0.58),
        (16.0, 77, 2.0, 0.62), (18.0, 79, 2.0, 0.64),
        (20.0, 79, 2.5, 0.64), (22.5, 77, 1.5, 0.56),
        (24.0, 76, 3.0, 0.60), (27.0, 74, 1.0, 0.54),
        (28.0, 73, 3.5, 0.56),
    ]
    cello_B = [
        (0.0,  53, 3.8, 0.60), (4.0, 55, 3.8, 0.62),
        (8.0,  57, 3.8, 0.58), (12.0, 53, 3.8, 0.56),
        (16.0, 58, 3.8, 0.62), (20.0, 55, 3.8, 0.60),
        (24.0, 57, 3.8, 0.62), (28.0, 55, 1.8, 0.56), (30.0, 52, 1.8, 0.52),
    ]
    shaku_C = [
        (1.0,  74, 2.8, 0.62), (4.5, 72, 3.0, 0.56),
        (8.0,  69, 3.5, 0.58), (13.0, 67, 2.5, 0.52),
        (16.5, 70, 2.5, 0.58), (19.5, 69, 2.0, 0.54), (21.5, 65, 2.2, 0.50),
        (24.0, 63, 3.2, 0.56), (28.0, 64, 3.6, 0.54),
    ]

    # Sacred Shrine Landmarks: Bonsho Temple Bell + Buddhist Orin Singing Bowl + Soft Kagura-suzu!
    for bell_bar in (0, 24, 32, 48):
        mx.add_stereo(synth_bonsho_bell(freq_hz=73.42, dur_sec=11.0, gain=0.26), bell_bar * 4.0 * mx.beat_sec, reverb=0.76)
    for orin_bar, ofreq in [(0, 587.33), (8, 880.0), (16, 587.33), (32, 587.33), (40, 880.0), (52, 587.33)]:
        mx.add_stereo(synth_orin_bowl(freq_hz=ofreq, dur_sec=8.0, vel=0.52), (orin_bar * 4.0 + 0.5) * mx.beat_sec, reverb=0.78)
    for suzu_bar in (3, 15, 31, 39, 51):
        mx.add_stereo(synth_kagura_suzu(dur_sec=1.6, shakes=3, vel=0.38, seed=110 + suzu_bar), (suzu_bar * 4.0 + 2.5) * mx.beat_sec, reverb=0.72)

    # Ethereal Gagaku Sho (笙) shrine breath clouds drifting gently through Intro, Interlude C, and Outro!
    for sbar, key, sgain in [(0, "ichi_d", 0.42), (4, "insen_d", 0.36), (32, "ichi_d", 0.48), (36, "insen_d", 0.44), (48, "ichi_d", 0.38)]:
        mx.add_stereo(synth_sho_aitake(AITAKE[key], dur_sec=14.0, attack=2.4, release=3.2, gain=sgain, brightness=0.55), sbar * 4.0 * mx.beat_sec, reverb=0.68)

    for bar in range(total_bars):
        b0 = bar * 4.0
        root, arp, pad_v = get_chord(bar)
        in_intro = bar < 8
        in_a1 = 8 <= bar < 16
        in_a2 = 16 <= bar < 24
        in_b = 24 <= bar < 32
        in_c = 32 <= bar < 40
        in_a3 = 40 <= bar < 48
        in_outro = bar >= 48

        # 1. Warm Analog Sub-Pad cocoon
        pad_g = 0.16 if (in_intro or in_outro) else (0.20 if (in_b or in_a3) else 0.18)
        pad_lo = synth_analog_pad_note(root, 4.0 * mx.beat_sec, attack=1.3, release=2.2, cutoff_hz=760.0, gain=pad_g)
        mx.add_stereo(pad_lo, b0 * mx.beat_sec, reverb=0.34)

        # 2. Iconic RE Save Room Felt Piano arpeggio + Koto Oshide bends!
        if not in_c:
            pat = arp_1 if (bar % 2 == 0) else arp_2
            dyn = [0.64, 0.48, 0.56, 0.64, 0.52, 0.56, 0.46, 0.44]
            scale = 0.80 if (in_intro or in_outro) else 0.94
            for step, idx in enumerate(pat):
                if bar == 55 and step >= 5:
                    continue
                mx.play(bank, PRESETS["felt_piano"], b0 + step * 0.5, arp[idx], 1.4, vel=dyn[step] * scale, human_ms=13.0)
            mx.play(bank, PRESETS["felt_piano"], b0, root, 3.7, vel=0.52 * scale, human_ms=9.0)
        else:
            # Interlude C: Pure Mountain Shrine Stillness (Rhodes + Koto Oshide + soft Kotsuzumi + Shakuhachi!)
            mx.play_chord(bank, PRESETS["rhodes"], b0, pad_v, 3.8, vel=0.50, strum_ms=28.0, human_ms=12.0)
            if bar % 2 == 0:
                mx.add_mono(synth_kotsuzumi(base_hz=190.0, bend_ratio=1.22, vel=0.38), (b0 + 3.0) * mx.beat_sec, pan=-0.30, reverb=0.62)

        # 3. Authentic 13-String Koto (with Oshide pitch bends!) + Soft Biwa meditative plucks
        if in_intro or in_a1 or in_a2 or in_c or in_a3 or in_outro:
            k_vel = 0.50 if in_c else (0.44 if (in_a1 or in_a2 or in_a3) else 0.38)
            mx.play(bank, PRESETS["koto"], b0 + 1.5, arp[3] + 12, 1.3, vel=k_vel, human_ms=14.0)
            mx.play(bank, PRESETS["koto"], b0 + 3.0, arp[1] + 12, 1.4, vel=k_vel * 0.90, human_ms=14.0)
            # Signature Koto Oshide string-press bend on every 2nd bar (D -> Eb or G -> Ab!)
            if bar % 2 == 1:
                bend_n = 62 if (bar % 4 == 1) else 67
                mx.add_mono(synth_koto_oshide(bend_n, bend_semitones=1.0, dur_sec=2.3, vel=0.56), (b0 + 2.0) * mx.beat_sec, pan=0.34, reverb=0.58)
            if (in_a2 or in_c or in_a3) and bar % 2 == 0:
                mx.add_mono(synth_biwa_sawari(root + 12, dur_sec=2.2, vel=0.46, sawari_amt=0.42), (b0 + 0.5) * mx.beat_sec, pan=-0.34, reverb=0.56)

        # 4. Rhodes + Balanced Slow Strings (cleaner headroom so Piano & Koto shine!)
        if in_a2 or in_b or in_a3:
            mx.play_chord(bank, PRESETS["rhodes"], b0, pad_v, 3.7, vel=0.48, strum_ms=24.0, human_ms=11.0)
        if in_a2 or in_b or in_a3 or (in_outro and bar < 52):
            s_vel = 0.44 if in_b else (0.40 if in_a3 else (0.34 if in_a2 else 0.28))
            voicing = [pad_v[0] + 12, pad_v[1] + 12, pad_v[2] + 12]
            mx.play_chord(bank, PRESETS["slow_strings"], b0, voicing, 4.1, vel=s_vel, strum_ms=20.0, human_ms=10.0)

        if in_a1 or in_a2 or in_b or in_a3:
            mx.play(bank, PRESETS["acoustic_bass"], b0, root, 3.6, vel=0.50 if not in_b else 0.58, human_ms=8.0)

    # Save Room Piano + Cello melodies
    for blk_bar, vel_mul in [(8, 0.94), (16, 1.00), (40, 1.04)]:
        for bt, n, dur, v in mel_A:
            mx.play(bank, PRESETS["re_piano"], blk_bar * 4.0 + bt, n, dur, vel=v * vel_mul, human_ms=14.0)
        if blk_bar == 40:
            for bt, n, dur, v in mel_A:
                mx.play(bank, PRESETS["cello"], blk_bar * 4.0 + bt, n - 24, dur, vel=v * 0.78, human_ms=14.0)

    for bt, n, dur, v in mel_B:
        mx.play(bank, PRESETS["re_piano"], 24 * 4.0 + bt, n, dur, vel=v * 0.96, human_ms=12.0)
        mx.play(bank, PRESETS["violin_solo"], 24 * 4.0 + bt, n, dur * 1.05, vel=v * 0.62, human_ms=14.0)
    for bt, n, dur, v in cello_B:
        mx.play(bank, PRESETS["cello"], 24 * 4.0 + bt, n, dur, vel=v, human_ms=12.0)

    # Interlude C: Shakuhachi solo + soft distant Hichiriki echo at bar 38!
    for bt, n, dur, v in shaku_C:
        mx.play(bank, PRESETS["shakuhachi"], 32 * 4.0 + bt, n, dur, vel=v, human_ms=16.0)
    mx.add_mono(synth_hichiriki_embai(69, 3.4, glide_from_semitones=-2.0, vel=0.42), (38 * 4.0 + 1.0) * mx.beat_sec, pan=-0.24, reverb=0.72, delay=0.25)

    stereo = mx.mixdown(
        rt60=3.9, predelay_ms=28.0, reverb_brightness=0.48, reverb_return=0.92,
        delay_beats=0.75, delay_feedback=0.38, delay_lp_hz=2400.0, delay_return=0.46,
        chorus_rate=0.32, chorus_depth_ms=4.8, chorus_return=0.52,
        warmth=0.20, width=1.22, low_shelf_db=2.0, mid_dip_db=-1.2, high_shelf_db=0.5,
        target_rms_db=-15.5, seed=1996,
    )
    return export_audio(stereo, OUT_DIR / "01_kamiyama_sanctuary_calm.mp3", title="Kamiyama Sanctuary (Japanese Shrine x RE Safe Room)")


# =============================================================================
# TRACK 02: SHIMOKAWA NIGHT PATROL (GAMEPLAY: SLOW 66 -> CREEPING 84 -> 66 BPM)
# =============================================================================
def compose_jp_gameplay(bank: RolandBank) -> dict:
    # 68 bars = 272 beats, breathing slowly at 66 BPM -> creeping up to 84 BPM during dread peak -> settling back to 66 BPM!
    tmap = TempoMap([
        (0.0,   66.0),
        (112.0, 68.0),   # Bars 0..27: Slow nocturnal alley patrol (66-68 BPM)
        (176.0, 84.0),   # Bars 28..43: Creeping Kegare tension acceleration (68 -> 84 BPM!)
        (192.0, 66.0),   # Bars 44..47: Sudden drop into eerie corridor silence (66 BPM)
        (240.0, 74.0),   # Bars 48..59: Uneasy patrol return
        (272.0, 66.0),   # Bars 60..67: Seamless return to 66 BPM Bar 0!
    ])
    mx = DynamicMixer(tmap, total_beats=272.0, tail_sec=9.5, seed=1998)

    mx.add_stereo(synth_rain_bed(mx.loop_sec, gain=0.034, dark=True, seed=202), 0.0, reverb=0.22)

    drone_cycle = [
        (28, [40, 47, 52, 55]),  # E1 / Em
        (29, [41, 47, 52, 55]),  # F1 / Em/F (Phrygian b2 dread!)
        (36, [48, 52, 55, 59]),  # C2 / Cmaj7
        (35, [47, 51, 54, 57]),  # B1 / B7
    ]
    rpd_piano_1 = [
        (0.0,  64, 3.0, 0.58), (3.0, 67, 1.0, 0.48),
        (4.0,  66, 2.5, 0.54), (6.5, 65, 1.5, 0.48),
        (8.0,  64, 3.5, 0.56),
        (12.0, 71, 2.0, 0.58), (14.0, 72, 2.0, 0.50),
        (16.0, 71, 2.5, 0.56), (18.5, 67, 1.5, 0.48),
        (20.0, 65, 3.0, 0.54), (23.0, 64, 1.0, 0.46),
        (24.0, 62, 2.5, 0.48), (26.5, 63, 1.5, 0.52),
        (28.0, 64, 3.5, 0.48),
    ]
    rpd_piano_2 = [
        (0.0,  76, 2.5, 0.54), (2.5, 79, 1.5, 0.48),
        (4.0,  77, 3.0, 0.56), (7.0, 76, 1.0, 0.46),
        (8.0,  72, 2.5, 0.52), (10.5, 71, 1.5, 0.46),
        (12.0, 70, 3.0, 0.54), (15.0, 71, 1.0, 0.46),
        (16.0, 76, 2.0, 0.56), (18.0, 83, 2.0, 0.50),
        (20.0, 84, 2.5, 0.54), (22.5, 83, 1.5, 0.46),
        (24.0, 79, 2.0, 0.50), (26.0, 77, 2.0, 0.50),
        (28.0, 75, 3.5, 0.46),
    ]
    shaku_patrol = [
        (2.0,  64, 3.5, 0.60), (6.5, 67, 2.5, 0.54),
        (10.0, 66, 3.5, 0.56), (15.0, 65, 3.0, 0.52),
        (20.0, 71, 3.5, 0.62), (24.5, 72, 2.5, 0.56), (27.5, 71, 3.5, 0.52),
        (33.0, 67, 3.0, 0.52), (37.0, 64, 4.0, 0.50),
    ]

    # Temple Bonsho Bells + Buddhist Orin + Spectral Sho Aitake clouds!
    for bell_bar, freq in [(0, 82.41), (16, 82.41), (32, 87.31), (44, 82.41), (60, 82.41)]:
        mx.add_stereo(synth_bonsho_bell(freq_hz=freq, dur_sec=11.0, gain=0.30), mx.b2s(bell_bar * 4.0), reverb=0.80)
    for orin_bar in (4, 20, 44, 56):
        mx.add_stereo(synth_orin_bowl(freq_hz=659.25, dur_sec=8.5, vel=0.52), mx.b2s(orin_bar * 4.0 + 1.0), reverb=0.80)
    for sbar, skey, sg in [(0, "hyojo_e", 0.44), (16, "hira_e", 0.48), (32, "hira_e", 0.56), (44, "hyojo_e", 0.42), (56, "hira_e", 0.44)]:
        mx.add_stereo(synth_sho_aitake(AITAKE[skey], dur_sec=16.0, attack=2.5, release=3.2, gain=sg, brightness=0.58), mx.b2s(sbar * 4.0), reverb=0.72)

    # Haunting Hichiriki embai & Nohkan ghostly wind phrases!
    mx.add_mono(synth_hichiriki_embai(64, 4.5, glide_from_semitones=-2.0, vel=0.58), mx.b2s(12 * 4.0 + 1.0), pan=-0.26, reverb=0.72, delay=0.25)
    mx.add_mono(synth_hichiriki_embai(65, 4.2, glide_from_semitones=-1.5, vel=0.62), mx.b2s(14 * 4.0 + 2.0), pan=-0.22, reverb=0.72, delay=0.25)
    mx.add_mono(synth_nohkan_hishigi(76, 3.8, vel=0.56, shriek=False), mx.b2s(28 * 4.0 + 1.5), pan=0.28, reverb=0.74)
    mx.add_mono(synth_nohkan_hishigi(77, 3.2, vel=0.66, shriek=True), mx.b2s(38 * 4.0 + 2.0), pan=0.26, reverb=0.72)
    mx.add_mono(synth_hichiriki_embai(71, 4.8, glide_from_semitones=-2.5, vel=0.54), mx.b2s(54 * 4.0 + 1.0), pan=-0.22, reverb=0.72)

    # Bowed metal horror textures
    for mb_bar, mf in [(24, 164.81), (34, 174.61), (39, 233.08), (47, 155.56)]:
        mx.add_stereo(synth_bowed_metal(mf, 7.5, gain=0.14), mx.b2s(mb_bar * 4.0), reverb=0.80)

    for bar in range(68):
        b0 = bar * 4.0
        root, chord_v = drone_cycle[bar % 4]
        sec_intro = bar < 8
        sec_a = 8 <= bar < 20
        sec_b = 20 <= bar < 32
        sec_c = 32 <= bar < 44     # Creeping acceleration up to 84 BPM!
        sec_d = 44 <= bar < 52     # Eerie corridor silence!
        sec_e = 52 <= bar < 62
        sec_out = bar >= 62

        # 1. Deep Brooding Analog Sub-Drone
        if bar % 2 == 0:
            d_note = 28 if (bar % 8 < 4) else (29 if bar % 8 == 4 else 35)
            pad = synth_analog_pad_note(d_note + 12, mx.d2s(b0, 8.0), attack=2.0, release=3.0, cutoff_hz=560.0 if sec_c else 440.0, detune_cents=12.0, gain=0.22 if sec_c else 0.18)
            mx.add_stereo(pad, mx.b2s(b0), reverb=0.45)

        # 2. Authentic Noh Kotsuzumi & Otsuzumi phantom strikes + Biwa Sawari ghost-story plucks!
        if sec_a or sec_b or sec_e:
            if bar % 2 == 0:
                mx.add_mono(synth_kotsuzumi(base_hz=195.0, bend_ratio=1.28, vel=0.52), mx.b2s(b0 + 1.5), pan=-0.32, reverb=0.60)
                mx.add_mono(synth_biwa_sawari(52 if bar % 4 == 0 else 53, dur_sec=2.4, vel=0.62, sawari_amt=0.72), mx.b2s(b0 + 3.0), pan=0.32, reverb=0.58)
            else:
                mx.add_mono(synth_otsuzumi(vel=0.48), mx.b2s(b0 + 2.5), pan=0.30, reverb=0.56)
                mx.add_mono(synth_koto_oshide(64, bend_semitones=1.0, dur_sec=2.0, vel=0.48), mx.b2s(b0 + 1.0), pan=-0.36, reverb=0.60)

        # 3. Creeping Dread Acceleration (Section C: bars 32..43, 68 -> 84 BPM!)
        if sec_c:
            # Accelerating heartbeat + tight dry Shime-daiko & Noh drums + creepy tremolo clusters!
            mx.add_mono(synth_sub_boom(1.2, 68.0, 32.0, gain=0.44), mx.b2s(b0), reverb=0.35)
            mx.add_mono(synth_sub_boom(0.9, 62.0, 30.0, gain=0.34), mx.b2s(b0 + 0.75), reverb=0.35)
            mx.add_mono(synth_kotsuzumi(base_hz=205.0, bend_ratio=1.30, vel=0.62), mx.b2s(b0 + 2.0), pan=-0.26, reverb=0.48)
            for s in (0.0, 1.5, 2.5, 3.5):
                mx.add_mono(synth_shime_daiko(rim=(s in (1.5, 3.5)), vel=0.46), mx.b2s(b0 + s), pan=0.22, reverb=0.36)
            t_chords = [[52, 59, 64], [53, 59, 65], [52, 55, 60, 64], [51, 57, 63]]
            mx.play_chord(bank, PRESETS["tremolo_str"], b0, t_chords[bar % 4], 4.2, vel=0.48, strum_ms=26.0)
            if bar % 2 == 0:
                mx.add_mono(synth_biwa_sawari(40 if bar % 4 == 0 else 41, dur_sec=2.0, vel=0.72, sawari_amt=0.80), mx.b2s(b0 + 0.5), pan=-0.30, reverb=0.52)
            # Sudden sharp Hyoshigi crack warning at bar 42 before dropping to eerie corridor silence!
            if bar == 42:
                add_hyoshigi_kizami(mx, mx.b2s(b0 + 1.0), mx.d2s(b0 + 1.0, 5.5), hits=9, vel_start=0.45, vel_end=0.82, pan=0.26, reverb=0.52)

        # 4. Eerie Corridor False Calm (Section D: bars 44..51) — Music Box + Kagura-suzu spirit rattle!
        if sec_d:
            if bar in (45, 47, 49):
                for i, mn in enumerate([76, 79, 77, 76, 71, 72]):
                    mx.play(bank, PRESETS["music_box"], b0 + i * 0.62, mn, 1.2, vel=0.34 - i * 0.02, human_ms=20.0)
            if bar in (46, 50):
                mx.add_stereo(synth_kagura_suzu(dur_sec=1.5, shakes=4, vel=0.48, seed=250 + bar), mx.b2s(b0 + 2.0), reverb=0.72)

        if sec_a or sec_b or sec_c or sec_e:
            mx.play(bank, PRESETS["contrabass"], b0, root + 12, 3.7, vel=0.48 if not sec_c else 0.58, human_ms=10.0)
        if bar in (2, 5, 63, 65):
            for idx, (bt_o, pn) in enumerate([(0.5, 64), (2.0, 67), (3.0, 65)]):
                mx.play(bank, PRESETS["re_piano"], b0 + bt_o, pn, 2.4, vel=0.44 - idx * 0.04, human_ms=18.0)

    for bt, n, dur, v in rpd_piano_1:
        mx.play(bank, PRESETS["re_piano"], 8 * 4.0 + bt, n, dur, vel=v, human_ms=16.0)
    for bt, n, dur, v in rpd_piano_2:
        mx.play(bank, PRESETS["re_piano"], 52 * 4.0 + bt, n, dur, vel=v, human_ms=16.0)
    for bt, n, dur, v in shaku_patrol:
        mx.play(bank, PRESETS["shakuhachi"], 20 * 4.0 + bt, n, dur, vel=v, human_ms=16.0)

    stereo = mx.mixdown(
        rt60=4.2, predelay_ms=32.0, reverb_brightness=0.44, reverb_return=0.96,
        delay_beats=0.75, delay_feedback=0.46, delay_lp_hz=2200.0, delay_return=0.56,
        chorus_rate=0.28, chorus_depth_ms=5.2, chorus_return=0.50,
        warmth=0.24, width=1.24, low_shelf_db=2.6, mid_dip_db=-1.6, high_shelf_db=-0.3,
        target_rms_db=-15.0, seed=1998,
    )
    return export_audio(stereo, OUT_DIR / "02_shimokawa_night_patrol_gameplay.mp3", title="Shimokawa Night Patrol (Japanese x RE Exploration)")


# =============================================================================
# TRACK 04: ONMYO RELIQUARY (GACHA — RE4 SERENITY x SHINTO SHRINE VAULT) — ~3:16
# =============================================================================
def compose_jp_gacha(bank: RolandBank) -> dict:
    bpm = 86.0
    total_bars = 72  # 72 * 4 * (60/86) = 200.93s (3m 21s)
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=8.5, seed=2005)

    mx.add_stereo(synth_rain_bed(mx.loop_sec, gain=0.015, dark=False, seed=404), 0.0, reverb=0.14)

    prog_vault = [
        (33, [45, 52, 57, 59, 60, 64], [52, 55, 59, 64], [72, 76, 79]),  # Am9
        (29, [41, 48, 52, 57, 59, 64], [48, 52, 57, 59], [71, 76, 81]),  # Fmaj7(#11)
        (38, [50, 57, 60, 64, 65, 69], [50, 53, 57, 64], [72, 74, 77]),  # Dm9
        (40, [47, 52, 56, 59, 62, 65], [47, 50, 56, 62], [71, 74, 76]),  # E7(b9)
        (33, [45, 52, 57, 59, 60, 64], [52, 55, 59, 64], [72, 76, 83]),  # Am9
        (31, [43, 50, 55, 59, 62, 64], [50, 55, 59, 64], [74, 76, 79]),  # G6
        (29, [41, 48, 52, 57, 60, 64], [48, 52, 57, 60], [72, 76, 81]),  # Fmaj7
        (40, [47, 52, 57, 59, 64, 67], [47, 52, 57, 59], [71, 76, 79]),  # Esus4
    ]
    prog_mythic = [
        (29, [41, 48, 52, 57, 60, 64], [53, 57, 60, 64], [76, 79, 81]),
        (31, [43, 50, 55, 59, 62, 64], [55, 59, 62, 64], [74, 79, 83]),
        (40, [47, 52, 55, 59, 62, 64], [52, 55, 59, 62], [74, 76, 79]),
        (33, [45, 52, 57, 59, 60, 64], [52, 57, 59, 64], [76, 79, 84]),
        (38, [50, 57, 60, 64, 65, 69], [53, 57, 60, 64], [74, 77, 81]),
        (31, [43, 50, 55, 59, 62, 67], [53, 57, 59, 64], [74, 79, 83]),
        (36, [48, 55, 59, 62, 64, 67], [52, 55, 59, 62], [76, 79, 83]),
        (40, [47, 52, 56, 59, 62, 65], [50, 56, 59, 62], [76, 77, 80]),
    ]

    gt_pat = [0, 2, 3, 5, 4, 3, 2, 4]
    gt_vel = [0.66, 0.48, 0.56, 0.62, 0.50, 0.54, 0.46, 0.52]

    mel_vault = [
        (0.0,  76, 1.5, 0.62), (1.5, 79, 1.0, 0.56), (2.5, 76, 1.5, 0.54),
        (4.0,  71, 2.5, 0.60), (6.5, 72, 1.5, 0.54),
        (8.0,  74, 2.0, 0.62), (10.0, 72, 1.0, 0.54), (11.0, 69, 1.0, 0.50),
        (12.0, 71, 3.0, 0.58), (15.0, 68, 1.0, 0.50),
        (16.0, 69, 2.5, 0.60), (18.5, 72, 1.5, 0.56),
        (20.0, 74, 2.5, 0.62), (22.5, 76, 1.5, 0.58),
        (24.0, 79, 2.0, 0.64), (26.0, 76, 2.0, 0.58),
        (28.0, 74, 1.5, 0.56), (29.5, 71, 2.5, 0.54),
    ]
    mel_mythic = [
        (0.0,  81, 2.5, 0.66), (2.5, 79, 1.5, 0.60),
        (4.0,  79, 2.0, 0.64), (6.0, 76, 2.0, 0.58),
        (8.0,  74, 2.5, 0.62), (10.5, 76, 1.5, 0.58),
        (12.0, 79, 3.5, 0.66),
        (16.0, 77, 2.0, 0.62), (18.0, 76, 1.0, 0.58), (19.0, 74, 1.0, 0.56),
        (20.0, 79, 2.5, 0.66), (22.5, 76, 1.5, 0.60),
        (24.0, 83, 3.0, 0.68), (27.0, 81, 1.0, 0.62),
        (28.0, 80, 3.5, 0.62),
    ]

    # Sacred Shrine Kagura-suzu & Orin chimes marking Gacha Vault openings & Mythic Bridge!
    for sb in (0, 8, 24, 40, 48, 56, 66):
        mx.add_stereo(synth_kagura_suzu(dur_sec=1.6, shakes=4, vel=0.52, seed=420 + sb), sb * 4.0 * mx.beat_sec, reverb=0.68)
        mx.add_stereo(synth_orin_bowl(freq_hz=880.0 if sb >= 40 else 440.0, dur_sec=7.0, vel=0.48), (sb * 4.0 + 0.25) * mx.beat_sec, reverb=0.72)

    # Heavenly Gagaku Sho (Oshiki A cluster!) floating over the Mythic Ascension Bridge (bars 40..55)!
    mx.add_stereo(synth_sho_aitake(AITAKE["oshiki_a"], dur_sec=20.0, attack=2.0, release=2.8, gain=0.48, brightness=0.75), 40 * 4.0 * mx.beat_sec, reverb=0.66)
    mx.add_stereo(synth_sho_aitake(AITAKE["oshiki_a"], dur_sec=20.0, attack=1.8, release=2.8, gain=0.52, brightness=0.82), 48 * 4.0 * mx.beat_sec, reverb=0.66)

    for bar in range(total_bars):
        b0 = bar * 4.0
        in_intro = bar < 8
        in_a = 8 <= bar < 24
        in_b = 24 <= bar < 40
        in_c = 40 <= bar < 56
        in_a2 = 56 <= bar < 66
        in_out = bar >= 66

        root, gt_arp, rh_v, spark = prog_mythic[(bar - 40) % 8] if in_c else prog_vault[bar % 8]

        if bar % 2 == 0:
            pad = synth_analog_pad_note(root + 12, 8.0 * mx.beat_sec, attack=1.4, release=2.2, cutoff_hz=1000.0 if in_c else 820.0, gain=0.16)
            mx.add_stereo(pad, b0 * mx.beat_sec, reverb=0.40)
            mx.play_chord(bank, PRESETS["halo_pad"], b0, [rh_v[0] + 12, rh_v[2] + 12], 8.2, vel=0.34 if in_c else 0.28, strum_ms=30.0)

        # RE4 Serenity Nylon Guitar + 13-String Koto woven together!
        g_scale = 0.85 if (in_intro or in_out) else 1.0
        for step, idx in enumerate(gt_pat):
            if bar == 71 and step >= 6:
                continue
            mx.play(bank, PRESETS["nylon_guitar"], b0 + step * 0.5, gt_arp[idx], 1.1, vel=gt_vel[step] * g_scale, human_ms=10.0)
            if step in (0, 2, 5):
                mx.play(bank, PRESETS["koto"], b0 + step * 0.5, gt_arp[idx] + 12, 1.3, vel=0.44 * g_scale, human_ms=11.0)
            if step in (3, 6):
                mx.play(bank, PRESETS["harp"], b0 + step * 0.5, gt_arp[idx] + 12, 1.5, vel=0.36 * g_scale, human_ms=12.0)

        # Expressive Koto Oshide string bend on alternate bars
        if (in_a or in_b or in_a2) and bar % 2 == 1:
            mx.add_mono(synth_koto_oshide(69 if bar % 4 == 1 else 64, bend_semitones=1.0, dur_sec=1.9, vel=0.52), (b0 + 3.0) * mx.beat_sec, pan=0.36, reverb=0.52)

        if not in_intro and not in_out:
            mx.play_chord(bank, PRESETS["fm_rhodes"], b0, rh_v, 3.6, vel=0.48 if not in_c else 0.52, strum_ms=22.0, human_ms=9.0)
            if bar % 2 == 1:
                mx.play_chord(bank, PRESETS["vibraphone"], b0 + 2.0, [n + 12 for n in rh_v[:3]], 1.8, vel=0.42, strum_ms=18.0, human_ms=11.0)

        if in_a or in_b or in_c or in_a2:
            b_vel = 0.60 if in_c else 0.54
            mx.play(bank, PRESETS["fretless_bass"], b0 + 0.0, root + 12, 1.4, vel=b_vel, human_ms=6.0)
            mx.play(bank, PRESETS["fretless_bass"], b0 + 1.5, root + 19, 0.9, vel=b_vel * 0.80, human_ms=8.0)
            mx.play(bank, PRESETS["fretless_bass"], b0 + 2.5, root + 12, 1.2, vel=b_vel * 0.88, human_ms=7.0)

            # Silky Brush Kit + Japanese Kotsuzumi + subtle Hyoshigi roulette ticks!
            mx.play(bank, PRESETS["brush_drums"], b0 + 0.0, 36, 0.4, vel=0.48, human_ms=5.0)
            mx.play(bank, PRESETS["brush_drums"], b0 + 2.5, 36, 0.4, vel=0.38, human_ms=6.0)
            mx.play(bank, PRESETS["brush_drums"], b0 + 1.0, 38, 0.35, vel=0.36, human_ms=7.0)
            mx.add_mono(synth_kotsuzumi(base_hz=215.0, bend_ratio=1.24, vel=0.42), (b0 + 3.0) * mx.beat_sec, pan=-0.26, reverb=0.42)
            for hh in (0.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5):
                mx.play(bank, PRESETS["brush_drums"], b0 + hh, 42, 0.2, vel=0.22 if hh % 1.0 == 0 else 0.14, human_ms=6.0)
            if in_b or in_c:
                mx.add_mono(synth_hyoshigi(pitch_scale=1.18, vel=0.22), (b0 + 1.5) * mx.beat_sec, pan=0.32, reverb=0.40)
                mx.add_mono(synth_hyoshigi(pitch_scale=1.24, vel=0.20), (b0 + 3.5) * mx.beat_sec, pan=-0.30, reverb=0.40)

        if in_c:
            mx.play_chord(bank, PRESETS["slow_strings"], b0, [n + 12 for n in rh_v[:3]], 4.1, vel=0.42, strum_ms=20.0)
            if bar % 2 == 0:
                mx.play_chord(bank, PRESETS["voice_oohs"], b0, [rh_v[0] + 12, rh_v[2] + 12], 7.8, vel=0.38, strum_ms=26.0)
            # Sparkling Japanese Koto & Harp Mythic Glissando on bars 46 & 54!
            if bar in (46, 54):
                for ri, rn in enumerate([60, 62, 64, 67, 69, 72, 74, 76, 79, 81, 84]):
                    mx.play(bank, PRESETS["koto"], b0 + 0.5 + ri * 0.18, rn, 1.6, vel=0.48 + ri * 0.02, human_ms=5.0)
                    mx.play(bank, PRESETS["harp"], b0 + 0.55 + ri * 0.18, rn, 1.8, vel=0.38, human_ms=6.0)

    for bt, n, dur, v in mel_vault:
        mx.play(bank, PRESETS["vibraphone"], 8 * 4.0 + bt, n, dur, vel=v, human_ms=10.0)
        mx.play(bank, PRESETS["koto"], 16 * 4.0 + bt, n, dur, vel=v * 0.96, human_ms=10.0)
        mx.play(bank, PRESETS["vibraphone"], 56 * 4.0 + bt, n, dur, vel=v * 0.94, human_ms=10.0)
        mx.play(bank, PRESETS["koto"], 56 * 4.0 + bt, n, dur * 0.85, vel=v * 0.62, human_ms=12.0)

    shaku_b = [
        (2.0, 69, 3.0, 0.56), (6.0, 71, 2.5, 0.52), (10.0, 72, 3.0, 0.56), (14.0, 68, 2.5, 0.50),
        (18.0, 76, 3.0, 0.56), (22.0, 74, 2.5, 0.52), (26.0, 72, 3.0, 0.54), (30.0, 71, 3.0, 0.50),
        (34.0, 69, 3.5, 0.56), (38.0, 74, 2.5, 0.54), (42.0, 76, 3.5, 0.58), (48.0, 71, 4.0, 0.52),
    ]
    for bt, n, dur, v in shaku_b:
        mx.play(bank, PRESETS["shakuhachi"], 24 * 4.0 + bt, n, dur, vel=v, human_ms=14.0)

    for rep, base_bar in enumerate((40, 48)):
        for bt, n, dur, v in mel_mythic:
            mx.play(bank, PRESETS["shinobue"], base_bar * 4.0 + bt, n, dur * 0.92, vel=v * (0.76 if rep == 0 else 0.86), human_ms=10.0)
            mx.play(bank, PRESETS["violin_solo"], base_bar * 4.0 + bt, n, dur, vel=v * 0.72, human_ms=11.0)
            mx.play(bank, PRESETS["celesta"], base_bar * 4.0 + bt, n, dur, vel=v * 0.44, human_ms=12.0)

    stereo = mx.mixdown(
        rt60=3.1, predelay_ms=22.0, reverb_brightness=0.58, reverb_return=0.82,
        delay_beats=0.75, delay_feedback=0.38, delay_lp_hz=3200.0, delay_return=0.45,
        chorus_rate=0.40, chorus_depth_ms=4.5, chorus_return=0.52,
        warmth=0.20, width=1.20, low_shelf_db=2.0, mid_dip_db=-1.0, high_shelf_db=1.0,
        target_rms_db=-14.5, seed=2005,
    )
    return export_audio(stereo, OUT_DIR / "04_onmyo_reliquary_gacha.mp3", title="Onmyo Reliquary (Japanese Shrine x RE4 Merchant Gacha)")


# =============================================================================
# TRACK 08: WARD BLACKOUT & INTERIORS (KAIDAN GHOST-STORY DARK AMBIENT) — ~3:19
# =============================================================================
def compose_jp_blackout(bank: RolandBank) -> dict:
    bpm = 58.0
    total_bars = 48  # 198.62s (3m 19s)
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=10.0, seed=19991)

    mx.add_stereo(synth_rain_bed(mx.loop_sec, gain=0.040, dark=True, seed=808), 0.0, reverb=0.35)
    mx.add_stereo(synth_fluorescent_hum(mx.loop_sec, mains_hz=50.0, gain=0.026), 0.0, reverb=0.18)

    drone_seq = [33, 33, 34, 33, 39, 34, 33, 40]  # A1 / Bb1 / Eb2 Iwato blackout!

    # Suffocating icy Sho Iwato clusters breathing in the pitch-black ward corridors!
    for sbar in (0, 12, 24, 36):
        mx.add_stereo(synth_sho_aitake(AITAKE["iwato_a"], dur_sec=22.0, attack=3.2, release=4.0, gain=0.48, brightness=0.52), sbar * 4.0 * mx.beat_sec, reverb=0.82)

    # Stark Buddhist Orin singing bowls & giant Bonsho temple tolls
    for obar, ofreq in [(2, 440.0), (14, 466.16), (26, 622.25), (38, 440.0)]:
        mx.add_stereo(synth_orin_bowl(freq_hz=ofreq, dur_sec=11.0, vel=0.62), obar * 4.0 * mx.beat_sec, reverb=0.86)
    for bbar, bf in [(0, 55.0), (16, 58.27), (32, 55.0)]:
        mx.add_stereo(synth_bonsho_bell(freq_hz=bf, dur_sec=13.0, gain=0.34), bbar * 4.0 * mx.beat_sec, reverb=0.85)

    # Sudden chilling Biwa Sawari stings, distant Hyoshigi corridor cracks & Kagura-suzu spirit rattles!
    for jbar, jn in [(6, 45), (13, 46), (21, 51), (29, 45), (37, 46), (43, 45)]:
        mx.add_mono(synth_biwa_sawari(jn, dur_sec=3.2, vel=0.76, sawari_amt=0.88), (jbar * 4.0 + 1.5) * mx.beat_sec, pan=-0.38 if jbar % 2 == 0 else 0.38, reverb=0.75)
    for hbar in (10, 22, 34):
        mx.add_mono(synth_hyoshigi(pitch_scale=0.92, vel=0.64), (hbar * 4.0 + 3.0) * mx.beat_sec, pan=0.42, reverb=0.82, delay=0.30)
    for kbar in (8, 18, 30, 41):
        mx.add_stereo(synth_kagura_suzu(dur_sec=1.8, shakes=3, vel=0.52, seed=820 + kbar), (kbar * 4.0 + 2.0) * mx.beat_sec, reverb=0.82)

    # Ghostly Nohkan breath & mournful Hichiriki whispers
    mx.add_mono(synth_nohkan_hishigi(69, 4.8, vel=0.52, shriek=False), (15 * 4.0 + 1.0) * mx.beat_sec, pan=0.30, reverb=0.84)
    mx.add_mono(synth_hichiriki_embai(63, 5.2, glide_from_semitones=-2.0, vel=0.48), (27 * 4.0 + 0.5) * mx.beat_sec, pan=-0.28, reverb=0.84)
    mx.add_mono(synth_nohkan_hishigi(75, 3.6, vel=0.58, shriek=True), (39 * 4.0 + 1.5) * mx.beat_sec, pan=0.26, reverb=0.84)

    for mbar, mf, mdur in [(4, 110.0, 9.0), (19, 155.56, 9.5), (35, 116.54, 9.5)]:
        mx.add_stereo(synth_bowed_metal(mf, mdur, gain=0.16), mbar * 4.0 * mx.beat_sec, reverb=0.85)
    for sbar in (8, 22, 36):
        mx.add_mono(synth_sub_boom(4.0, 54.0, 26.0, gain=0.52), sbar * 4.0 * mx.beat_sec, reverb=0.65)

    for bar in range(0, total_bars, 2):
        b0 = bar * 4.0
        droot = drone_seq[(bar // 2) % len(drone_seq)]
        pad = synth_analog_pad_note(droot, 8.2 * mx.beat_sec, attack=2.8, release=3.8, cutoff_hz=300.0, detune_cents=16.0, lfo_hz=0.11, gain=0.26)
        mx.add_stereo(pad, b0 * mx.beat_sec, reverb=0.55)
        if bar % 4 == 0:
            mx.play(bank, PRESETS["contrabass"], b0, droot, 12.0, vel=0.46, human_ms=20.0)
            if 12 <= bar <= 38:
                cluster = [57, 58, 63] if (bar % 8 == 4) else [57, 64, 69]
                mx.play_chord(bank, PRESETS["bowed_glass"], b0 + 1.0, cluster, 12.0, vel=0.34, strum_ms=65.0)
                if bar in (16, 28):
                    mx.play_chord(bank, PRESETS["tremolo_str"], b0 + 2.0, [57, 58], 10.0, vel=0.36, strum_ms=50.0)

    stereo = mx.mixdown(
        rt60=5.4, predelay_ms=42.0, reverb_brightness=0.36, reverb_return=1.08,
        delay_beats=1.25, delay_feedback=0.50, delay_lp_hz=1800.0, delay_return=0.60,
        chorus_rate=0.22, chorus_depth_ms=6.5, chorus_return=0.54,
        warmth=0.24, width=1.26, low_shelf_db=3.2, mid_dip_db=-1.8, high_shelf_db=-0.8,
        target_rms_db=-16.2, seed=19991,
    )
    return export_audio(stereo, OUT_DIR / "08_ward_blackout_ambient.mp3", title="Ward Blackout & Interiors (Japanese Kaidan x RE Dark Ambient)")


def main():
    bank = RolandBank()
    print("Rendering Japanese x RE Fusion Batch 1 (Calm, Gameplay, Gacha, Blackout)...")
    results = []
    for name, fn in [
        ("01 Calm / Japanese Shrine x RE Safe Room", compose_jp_calm),
        ("02 Gameplay / Slow->Creeping Night Patrol", compose_jp_gameplay),
        ("04 Gacha / RE4 Serenity x Shinto Vault", compose_jp_gacha),
        ("08 Blackout / Kaidan x RE Dark Ambient", compose_jp_blackout),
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
