"""
Batch 1 Composer — The Last Noobian (Resident Evil x Japanese Survival-Horror OST)
  01: Kamiyama Sanctuary (Calm / Safe Room Theme)      — 66 BPM, 56 bars (~3:24)
  02: Shimokawa Night Patrol (Gameplay / Explore Theme) — 74 BPM, 68 bars (~3:40)
  04: Onmyo Reliquary (Gacha / Cases / Merchant Theme)  — 88 BPM, 72 bars (~3:16)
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
    synth_rain_bed,
    synth_sub_boom,
)


# =============================================================================
# TRACK 01: KAMIYAMA SANCTUARY (CALM / RE SAVE ROOM THEME) — 66 BPM, ~3:24
# =============================================================================
def compose_calm_sanctuary(bank: RolandBank) -> dict:
    bpm = 66.0
    total_bars = 56  # 56 * 4 * (60/66) = 203.64s (3m 24s)
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=9.0, seed=1996)

    # Gentle rain outside the mountain shrine (100% seamless periodic noise)
    rain = synth_rain_bed(mx.loop_sec, gain=0.026, dark=False, seed=101)
    mx.add_stereo(rain, 0.0, gain=1.0, reverb=0.12)

    # Harmonic progressions (D Minor — RE1 Safe Haven / RE2 Secure Place voice-leading)
    # Each chord = (bass_root, arp_notes_5, pad_voicing)
    prog_A = [
        (38, [50, 57, 62, 64, 65], [50, 57, 60, 64]),  # Dm9
        (34, [46, 53, 57, 60, 62], [46, 53, 57, 62]),  # Bbmaj7
        (43, [55, 58, 62, 65, 69], [43, 55, 58, 65]),  # Gm9
        (45, [52, 57, 62, 64, 67], [45, 52, 57, 62]),  # A7sus4
        (38, [50, 57, 62, 64, 65], [50, 57, 60, 64]),  # Dm9
        (39, [51, 58, 62, 65, 67], [39, 51, 58, 62]),  # Ebmaj7 (In-Sen bittersweet color!)
        (43, [50, 55, 58, 62, 65], [43, 50, 58, 62]),  # Gm7
        (45, [52, 55, 58, 61, 64], [45, 52, 55, 61]),  # A7(b9) -> resolves cleanly to Dm9
    ]

    prog_B = [
        (34, [46, 53, 57, 62, 65], [46, 53, 57, 62]),  # Bbmaj7
        (36, [48, 55, 60, 62, 64], [48, 55, 60, 64]),  # Cadd9
        (45, [52, 57, 60, 64, 67], [45, 52, 60, 64]),  # Am7
        (38, [50, 57, 62, 65, 69], [50, 57, 62, 65]),  # Dm(add9)
        (43, [50, 55, 58, 62, 65], [43, 50, 58, 65]),  # Gm7
        (39, [51, 58, 62, 67, 70], [39, 51, 58, 67]),  # Ebmaj7 (In-Sen lift)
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

    # Section layout (56 bars):
    # 0..7:   Intro (prog_A)
    # 8..15:  Theme A1 (prog_A)
    # 16..23: Theme A2 (prog_A)
    # 24..31: Bridge B (prog_B) — emotional string & cello peak
    # 32..39: Interlude C (prog_C) — shrine wind, Rhodes, Koto, Shakuhachi solo
    # 40..47: Reprise A3 (prog_A) — full warm ensemble
    # 48..55: Outro (prog_A) — strips softly back to Bar 0

    def get_chord(bar: int):
        if 24 <= bar < 32:
            return prog_B[bar - 24]
        if 32 <= bar < 40:
            return prog_C[bar - 32]
        return prog_A[bar % 8]

    # Iconic RE Save Room broken-chord felt piano arpeggio indices (8 eighth-notes per bar)
    arp_pat_1 = [0, 1, 2, 4, 3, 2, 1, 2]
    arp_pat_2 = [0, 1, 3, 4, 2, 4, 3, 1]

    # Haunting nostalgic Save Room upper piano melody (relative to 8-bar A block: (beat_in_8bars, midi, dur, vel))
    melody_A = [
        (0.0,  74, 2.5, 0.56), (2.5, 76, 1.5, 0.52),
        (4.0,  77, 2.5, 0.60), (6.5, 74, 1.5, 0.50),
        (8.0,  72, 2.0, 0.55), (10.0, 69, 2.0, 0.48),
        (12.0, 69, 3.5, 0.52),
        (16.0, 74, 2.0, 0.58), (18.0, 77, 2.0, 0.62),
        (20.0, 75, 2.5, 0.58), (22.5, 74, 1.5, 0.52),  # Eb5 In-Sen sigh!
        (24.0, 70, 2.0, 0.54), (26.0, 69, 2.0, 0.50),
        (28.0, 67, 1.5, 0.48), (29.5, 69, 2.5, 0.50),
    ]

    # Emotional Bridge B soaring melody (Strings / Piano / Cello duet)
    melody_B_high = [
        (0.0,  77, 3.0, 0.64), (3.0, 79, 1.0, 0.58),
        (4.0,  81, 2.5, 0.66), (6.5, 79, 1.5, 0.58),
        (8.0,  76, 3.0, 0.60), (11.0, 74, 1.0, 0.54),
        (12.0, 74, 3.5, 0.58),
        (16.0, 77, 2.0, 0.62), (18.0, 79, 2.0, 0.65),
        (20.0, 79, 2.5, 0.66), (22.5, 77, 1.5, 0.58),
        (24.0, 76, 3.0, 0.62), (27.0, 74, 1.0, 0.54),
        (28.0, 73, 3.5, 0.56),  # C#5 leading tone warmth!
    ]
    cello_B = [
        (0.0,  53, 3.8, 0.62), (4.0, 55, 3.8, 0.64),
        (8.0,  57, 3.8, 0.60), (12.0, 53, 3.8, 0.58),
        (16.0, 58, 3.8, 0.64), (20.0, 55, 3.8, 0.62),
        (24.0, 57, 3.8, 0.64), (28.0, 55, 1.8, 0.58), (30.0, 52, 1.8, 0.54),
    ]

    # Peaceful haunting Shakuhachi solo in Interlude C (Japanese In-Sen & Aeolian)
    shaku_C = [
        (1.0,  74, 2.8, 0.58), (4.5, 72, 3.0, 0.54),
        (8.0,  69, 3.5, 0.56), (13.0, 67, 2.5, 0.50),
        (16.5, 70, 2.5, 0.56), (19.5, 69, 2.0, 0.52), (21.5, 65, 2.2, 0.48),
        (24.0, 63, 3.2, 0.54), (28.0, 64, 3.6, 0.52),
    ]

    # Distant Bonsho temple bell on key landmarks
    for bell_bar in (0, 24, 32, 48):
        bell = synth_bonsho_bell(freq_hz=73.42, dur_sec=10.5, gain=0.22)  # Low D2 bronze bell
        mx.add_stereo(bell, bell_bar * 4 * mx.beat_sec, gain=1.0, reverb=0.72)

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

        # 1. Warm Analog Sub-Pad (continuous safe-room cocoon!)
        pad_gain = 0.17 if (in_intro or in_outro) else (0.24 if (in_b or in_a3) else 0.20)
        pad_cut = 720.0 if (in_intro or in_outro) else (1050.0 if in_b else 860.0)
        # Root + fifth analog warmth
        pad_lo = synth_analog_pad_note(root, 4.0 * mx.beat_sec, attack=1.2, release=2.2, cutoff_hz=pad_cut, gain=pad_gain)
        pad_hi = synth_analog_pad_note(root + 12, 4.0 * mx.beat_sec, attack=1.5, release=2.4, cutoff_hz=pad_cut * 1.15, gain=pad_gain * 0.55)
        mx.add_stereo(pad_lo, b0 * mx.beat_sec, gain=1.0, reverb=0.32)
        mx.add_stereo(pad_hi, b0 * mx.beat_sec, gain=1.0, reverb=0.45)

        # 2. Felt Piano signature Save Room arpeggio (gentle, human, breathing)
        if not in_c:
            pat = arp_pat_1 if (bar % 2 == 0) else arp_pat_2
            # Subtle crescendo-decrescendo dynamic arc inside each bar
            dyn_arc = [0.62, 0.48, 0.54, 0.64, 0.52, 0.56, 0.46, 0.44]
            scale = 0.78 if (in_intro or in_outro) else (0.96 if in_b else 0.90)
            for step, idx in enumerate(pat):
                # In the final 2 bars of outro, space out notes delicately
                if bar == 55 and step >= 5:
                    continue
                n = arp[idx]
                mx.play(bank, PRESETS["felt_piano"], b0 + step * 0.5, n, 1.35, vel=dyn_arc[step] * scale, human_ms=13.0)
            # Soft deep piano bass octave on beat 1
            mx.play(bank, PRESETS["felt_piano"], b0, root, 3.6, vel=0.52 * scale, human_ms=9.0)
        else:
            # In Interlude C, warm Rhodes chords carry the shrine stillness
            mx.play_chord(bank, PRESETS["rhodes"], b0, pad_v, 3.8, vel=0.52, strum_ms=26.0, human_ms=12.0)

        # 3. Rhodes Electric Piano gentle harmonic swells (A2, B, A3)
        if in_a2 or in_b or in_a3:
            v_rh = 0.50 if in_a2 else 0.56
            mx.play_chord(bank, PRESETS["rhodes"], b0, pad_v, 3.7, vel=v_rh, strum_ms=24.0, human_ms=11.0)
            if bar % 2 == 1:
                mx.play(bank, PRESETS["rhodes"], b0 + 2.5, arp[-1] + 12, 1.4, vel=0.38, human_ms=14.0)

        # 4. Plucked Koto & Harp Japanese shrine shimmer
        if in_intro and bar % 2 == 1:
            mx.play(bank, PRESETS["koto"], b0 + 2.0, arp[2] + 12, 1.4, vel=0.36, human_ms=15.0)
            mx.play(bank, PRESETS["koto"], b0 + 3.0, arp[4] + 12, 1.4, vel=0.32, human_ms=15.0)
        elif in_a1 or in_a2 or in_c or in_a3:
            k_vel = 0.44 if in_c else 0.38
            mx.play(bank, PRESETS["koto"], b0 + 1.5, arp[3] + 12, 1.2, vel=k_vel, human_ms=14.0)
            mx.play(bank, PRESETS["koto"], b0 + 3.0, arp[1] + 12, 1.4, vel=k_vel * 0.88, human_ms=14.0)
            if in_c or in_a3:
                mx.play(bank, PRESETS["harp"], b0 + 0.5, arp[2] + 12, 1.8, vel=0.36, human_ms=12.0)
                mx.play(bank, PRESETS["harp"], b0 + 2.5, arp[4] + 12, 1.8, vel=0.34, human_ms=12.0)

        # 5. Slow Strings lush emotional swells (A2, B, A3, gentle fade in Outro first half)
        if in_a2 or in_b or in_a3 or (in_outro and bar < 52):
            s_vel = 0.58 if in_b else (0.52 if in_a3 else (0.42 if in_a2 else 0.32))
            voicing = [pad_v[0] + 12, pad_v[1] + 12, pad_v[2] + 12]
            if in_b or in_a3:
                voicing.append(pad_v[3] + 12)
            mx.play_chord(bank, PRESETS["slow_strings"], b0, voicing, 4.1, vel=s_vel, strum_ms=18.0, human_ms=10.0)

        # 6. Warm Acoustic Bass roots (A1, A2, B, A3)
        if in_a1 or in_a2 or in_b or in_a3:
            mx.play(bank, PRESETS["acoustic_bass"], b0, root, 3.6, vel=0.52 if not in_b else 0.62, human_ms=8.0)

        # 7. Distant Furin wind-chime Celesta glints on select bars
        if bar in (3, 7, 15, 23, 31, 35, 39, 47, 51):
            for ci, cn in enumerate([74, 76, 81, 86]):
                mx.play(bank, PRESETS["celesta"], b0 + 2.5 + ci * 0.35, cn, 1.5, vel=0.30 - ci * 0.03, human_ms=18.0)

    # Layer melodies across their 8-bar blocks
    for blk_bar, vel_mul, prof in [
        (8,  0.92, PRESETS["re_piano"]),
        (16, 1.00, PRESETS["re_piano"]),
        (40, 1.04, PRESETS["re_piano"]),
    ]:
        for bt, n, dur, v in melody_A:
            mx.play(bank, prof, blk_bar * 4.0 + bt, n, dur, vel=v * vel_mul, human_ms=14.0)
        # Double softly with Cello an octave lower in A3 for rich nostalgic finale
        if blk_bar == 40:
            for bt, n, dur, v in melody_A:
                mx.play(bank, PRESETS["cello"], blk_bar * 4.0 + bt, n - 24, dur, vel=v * 0.80, human_ms=14.0)

    # Bridge B duet: Violin/Piano high + Cello warm counter-line
    for bt, n, dur, v in melody_B_high:
        mx.play(bank, PRESETS["re_piano"], 24 * 4.0 + bt, n, dur, vel=v * 0.95, human_ms=12.0)
        mx.play(bank, PRESETS["violin_solo"], 24 * 4.0 + bt, n, dur * 1.05, vel=v * 0.72, human_ms=14.0)
    for bt, n, dur, v in cello_B:
        mx.play(bank, PRESETS["cello"], 24 * 4.0 + bt, n, dur, vel=v, human_ms=12.0)

    # Interlude C Shakuhachi solo
    for bt, n, dur, v in shaku_C:
        mx.play(bank, PRESETS["shakuhachi"], 32 * 4.0 + bt, n, dur, vel=v, human_ms=16.0)

    stereo = mx.mixdown(
        rt60=3.8,
        predelay_ms=28.0,
        reverb_brightness=0.46,
        reverb_return=0.92,
        delay_beats=0.75,
        delay_feedback=0.38,
        delay_lp_hz=2300.0,
        delay_return=0.48,
        chorus_rate=0.32,
        chorus_depth_ms=5.0,
        chorus_return=0.58,
        warmth=0.22,
        width=1.22,
        low_shelf_db=2.2,
        mid_dip_db=-1.2,
        high_shelf_db=0.4,
        target_rms_db=-15.5,
        seed=1996,
    )
    return export_audio(stereo, OUT_DIR / "01_kamiyama_sanctuary_calm.mp3", title="Kamiyama Sanctuary (Calm / Safe Room)")


# =============================================================================
# TRACK 02: SHIMOKAWA NIGHT PATROL (GAMEPLAY / EXPLORE THEME) — 74 BPM, ~3:40
# =============================================================================
def compose_gameplay_explore(bank: RolandBank) -> dict:
    bpm = 74.0
    total_bars = 68  # 68 * 4 * (60/74) = 220.54s (3m 40s)
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=9.5, seed=1998)

    # Eerie night wind in quarantined Shimokawa alleys
    wind = synth_rain_bed(mx.loop_sec, gain=0.036, dark=True, seed=202)
    mx.add_stereo(wind, 0.0, gain=1.0, reverb=0.22)

    # Key: E Minor (Hirajoshi: E, F#, G, B, C + Phrygian dread b2=F and tritone Bb)
    # 4-bar chord cycle: Em -> Em/F (Phrygian dread!) -> Cmaj7(b5) -> B7sus4/B7(b9)
    drone_cycle = [
        (28, [40, 47, 52, 55]),  # E1 / Em
        (29, [41, 47, 52, 55]),  # F1 / Em/F (chilling b2 bass tension!)
        (36, [48, 52, 55, 59]),  # C2 / Cmaj7
        (35, [47, 51, 54, 57]),  # B1 / B7 (ominous dominant)
    ]

    # Sparse iconic RE2 RPD Front Hall lonely piano phrases (per 8-bar block)
    rpd_piano_1 = [
        (0.0,  64, 3.0, 0.56), (3.0, 67, 1.0, 0.48),
        (4.0,  66, 2.5, 0.52), (6.5, 65, 1.5, 0.46),  # F# -> F natural chill!
        (8.0,  64, 3.5, 0.54),
        (12.0, 71, 2.0, 0.56), (14.0, 72, 2.0, 0.50),
        (16.0, 71, 2.5, 0.54), (18.5, 67, 1.5, 0.46),
        (20.0, 65, 3.0, 0.52), (23.0, 64, 1.0, 0.44),
        (24.0, 62, 2.5, 0.48), (26.5, 63, 1.5, 0.50),  # D# leading dread
        (28.0, 64, 3.5, 0.46),
    ]

    # Higher ghostly piano variation (for later patrol return)
    rpd_piano_2 = [
        (0.0,  76, 2.5, 0.52), (2.5, 79, 1.5, 0.46),
        (4.0,  77, 3.0, 0.54), (7.0, 76, 1.0, 0.44),
        (8.0,  72, 2.5, 0.50), (10.5, 71, 1.5, 0.46),
        (12.0, 70, 3.0, 0.52), (15.0, 71, 1.0, 0.44),  # Bb tritone chill!
        (16.0, 76, 2.0, 0.54), (18.0, 83, 2.0, 0.50),
        (20.0, 84, 2.5, 0.54), (22.5, 83, 1.5, 0.46),
        (24.0, 79, 2.0, 0.48), (26.0, 77, 2.0, 0.50),
        (28.0, 75, 3.5, 0.46),
    ]

    # Haunting breathy Shakuhachi phrases emerging from fog (Section B: bars 20..31)
    shaku_patrol = [
        (2.0,  64, 3.5, 0.58), (6.5, 67, 2.5, 0.52),
        (10.0, 66, 3.5, 0.55), (15.0, 65, 3.0, 0.50),
        (20.0, 71, 3.5, 0.60), (24.5, 72, 2.5, 0.56), (27.5, 71, 3.5, 0.52),
        (33.0, 67, 3.0, 0.50), (37.0, 64, 4.0, 0.48),
    ]

    # Creeping Cello lament during Section C (bars 32..43)
    cello_dread = [
        (0.0,  40, 3.8, 0.64), (4.0, 41, 3.8, 0.66),
        (8.0,  43, 2.5, 0.62), (10.5, 41, 1.5, 0.58), (12.0, 40, 3.8, 0.60),
        (16.0, 47, 3.5, 0.68), (20.0, 48, 2.5, 0.66), (22.5, 47, 1.5, 0.62),
        (24.0, 46, 3.8, 0.68),  # Bb tritone horror bend!
        (28.0, 47, 3.8, 0.64),
        (32.0, 48, 3.8, 0.66), (36.0, 47, 3.8, 0.62),
        (40.0, 43, 2.0, 0.58), (42.0, 41, 2.0, 0.56), (44.0, 40, 3.8, 0.54),
    ]

    # Distant Temple Bonsho Bells & Tubular Bell tolls
    for bell_bar, freq in [(0, 82.41), (16, 82.41), (32, 87.31), (44, 82.41), (60, 82.41)]:
        mx.add_stereo(synth_bonsho_bell(freq_hz=freq, dur_sec=11.0, gain=0.28), bell_bar * 4.0 * mx.beat_sec, reverb=0.78)

    # Eerie bowed metal horror textures creeping in Section C and D
    for mb_bar, mf in [(24, 164.81), (34, 174.61), (39, 233.08), (47, 155.56), (56, 164.81)]:
        mx.add_stereo(synth_bowed_metal(mf, 7.5, gain=0.14), mb_bar * 4.0 * mx.beat_sec, reverb=0.80)

    for bar in range(total_bars):
        b0 = bar * 4.0
        root, chord_v = drone_cycle[bar % 4]
        sec_intro = bar < 8
        sec_a = 8 <= bar < 20
        sec_b = 20 <= bar < 32
        sec_c = 32 <= bar < 44
        sec_d = 44 <= bar < 52   # False calm / eerie corridor pause
        sec_e = 52 <= bar < 62   # Return of patrol + deeper tension
        sec_out = bar >= 62

        # 1. Deep Analog Sub-Drone (changes every 2 bars for brooding weight)
        if bar % 2 == 0:
            d_note = 28 if (bar % 8 < 4) else (29 if bar % 8 == 4 else 35)
            d_cut = 420.0 if (sec_intro or sec_d or sec_out) else (620.0 if sec_c else 500.0)
            d_gain = 0.24 if sec_c else (0.17 if sec_d else 0.20)
            pad = synth_analog_pad_note(d_note + 12, 8.0 * mx.beat_sec, attack=2.0, release=3.0, cutoff_hz=d_cut, detune_cents=12.0, gain=d_gain)
            mx.add_stereo(pad, b0 * mx.beat_sec, gain=1.0, reverb=0.45)

        # 2. Bowed Glass ghostly shimmer (B, C, D, E)
        if (sec_b or sec_c or sec_d or sec_e) and bar % 4 == 0:
            bg_notes = [64, 71] if not sec_c else [64, 65, 70]  # E+F+Bb horror cluster in C!
            mx.play_chord(bank, PRESETS["bowed_glass"], b0, bg_notes, 14.0, vel=0.38 if not sec_c else 0.44, strum_ms=40.0)

        # 3. Minimalist Heartbeat Sub-Pulse (B, C, E) — deep cinematic RE tension
        if sec_b or sec_c or sec_e:
            hb_gain = 0.36 if sec_c else 0.24
            if bar % 2 == 0 or sec_c:
                mx.add_mono(synth_sub_boom(1.4, 68.0, 34.0, gain=hb_gain), b0 * mx.beat_sec, pan=0.0, reverb=0.35)
                mx.add_mono(synth_sub_boom(1.0, 62.0, 32.0, gain=hb_gain * 0.72), (b0 + 0.75) * mx.beat_sec, pan=0.0, reverb=0.35)
            # Soft muted low Taiko shadow pulse in C & E
            if sec_c or (sec_e and bar % 2 == 1):
                mx.play(bank, PRESETS["taiko"], b0 + 2.0, 38, 0.8, vel=0.34 if sec_c else 0.24, human_ms=12.0)
                if sec_c:
                    mx.play(bank, PRESETS["taiko"], b0 + 3.5, 36, 0.6, vel=0.28, human_ms=14.0)

        # 4. Sparse Shamisen / Koto ghostly plucks echoing in damp alleys
        if (sec_a or sec_b or sec_e) and bar % 2 == 1:
            hirajoshi = [52, 54, 55, 59, 60, 64, 66, 67]
            n1 = hirajoshi[(bar * 3) % len(hirajoshi)]
            n2 = hirajoshi[(bar * 3 + 2) % len(hirajoshi)]
            mx.play(bank, PRESETS["shamisen"], b0 + 1.5, n1, 0.8, vel=0.36, human_ms=16.0, pan_override=-0.35)
            mx.play(bank, PRESETS["koto"], b0 + 3.0, n2 + 12, 1.3, vel=0.32, human_ms=18.0, pan_override=0.38)

        # 5. Creeping Tremolo Horror Strings & Slow Strings (Section C & E)
        if sec_c:
            # Classic RE Mansion dissonant minor-2nd & tritone tremolo swells!
            t_chords = [
                [52, 59, 64],      # Em hollow
                [53, 59, 65],      # F-B-F tritone terror!
                [52, 55, 60, 64],  # C/E uneasy
                [51, 57, 63],      # B dim7 / B7
            ]
            mx.play_chord(bank, PRESETS["tremolo_str"], b0, t_chords[bar % 4], 4.2, vel=0.46, strum_ms=30.0)
            # Subtle Pizzicato ticking unease
            for step in (0.0, 1.5, 2.5):
                mx.play(bank, PRESETS["pizzicato"], b0 + step, chord_v[int(step) % len(chord_v)], 0.4, vel=0.36, human_ms=10.0)
        elif sec_e:
            mx.play_chord(bank, PRESETS["slow_strings"], b0, [c + 12 for c in chord_v[:3]], 4.2, vel=0.40, strum_ms=24.0)

        # 6. False Calm Corridor (Section D: bars 44..51) — haunting lonely music box & tubular bell
        if sec_d:
            if bar in (45, 47, 49):
                mb_seq = [76, 79, 77, 76, 71, 72]
                for i, mn in enumerate(mb_seq):
                    mx.play(bank, PRESETS["music_box"], b0 + i * 0.62, mn, 1.2, vel=0.34 - i * 0.02, human_ms=22.0)
            if bar == 48:
                mx.play(bank, PRESETS["tubular_bell"], b0 + 0.5, 52, 4.5, vel=0.52, human_ms=10.0)

        # 7. Contrabass low dark anchor (A, B, C, E)
        if sec_a or sec_b or sec_c or sec_e:
            mx.play(bank, PRESETS["contrabass"], b0, root + 12, 3.7, vel=0.48 if not sec_c else 0.60, human_ms=10.0)

        # 8. Intro / Outro sparse lonely piano drops
        if bar in (2, 5, 63, 65):
            for idx, (bt_o, pn) in enumerate([(0.5, 64), (2.0, 67), (3.0, 65)]):
                mx.play(bank, PRESETS["re_piano"], b0 + bt_o, pn, 2.4, vel=0.42 - idx * 0.04, human_ms=18.0)

    # Layer RPD lonely piano phrases
    for bt, n, dur, v in rpd_piano_1:
        mx.play(bank, PRESETS["re_piano"], 8 * 4.0 + bt, n, dur, vel=v, human_ms=16.0)
    for bt, n, dur, v in rpd_piano_2:
        mx.play(bank, PRESETS["re_piano"], 52 * 4.0 + bt, n, dur, vel=v, human_ms=16.0)
    # Echoing partial reprise in bars 16..19
    for bt, n, dur, v in rpd_piano_1[:8]:
        mx.play(bank, PRESETS["felt_piano"], 16 * 4.0 + bt, n + 12, dur, vel=v * 0.78, human_ms=18.0)

    # Layer Shakuhachi in B (bars 20..31)
    for bt, n, dur, v in shaku_patrol:
        mx.play(bank, PRESETS["shakuhachi"], 20 * 4.0 + bt, n, dur, vel=v, human_ms=16.0)

    # Layer Cello dread in C (bars 32..43)
    for bt, n, dur, v in cello_dread:
        mx.play(bank, PRESETS["cello"], 32 * 4.0 + bt, n, dur, vel=v, human_ms=12.0)

    stereo = mx.mixdown(
        rt60=4.2,
        predelay_ms=32.0,
        reverb_brightness=0.42,
        reverb_return=0.98,
        delay_beats=0.75,
        delay_feedback=0.48,
        delay_lp_hz=2100.0,
        delay_return=0.58,
        chorus_rate=0.28,
        chorus_depth_ms=5.5,
        chorus_return=0.52,
        warmth=0.25,
        width=1.24,
        low_shelf_db=2.8,
        mid_dip_db=-1.6,
        high_shelf_db=-0.5,
        target_rms_db=-15.2,
        seed=1998,
    )
    return export_audio(stereo, OUT_DIR / "02_shimokawa_night_patrol_gameplay.mp3", title="Shimokawa Night Patrol (Gameplay / Explore)")


# =============================================================================
# TRACK 04: ONMYO RELIQUARY (GACHA / CASES / RE4 MERCHANT THEME) — 88 BPM, ~3:16
# =============================================================================
def compose_gacha_reliquary(bank: RolandBank) -> dict:
    bpm = 88.0
    total_bars = 72  # 72 * 4 * (60/88) = 196.36s (3m 16s)
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=8.5, seed=2005)

    # Soft sanctuary lantern warmth bed
    bed = synth_rain_bed(mx.loop_sec, gain=0.016, dark=False, seed=404)
    mx.add_stereo(bed, 0.0, gain=1.0, reverb=0.14)

    # Key: A Minor — Seductive, hypnotic RE4 "Serenity" (Merchant) x Mysterious Shrine Vault
    # Chord format: (bass, guitar_arp_6, rhodes_voicing, sparkle_top)
    prog_vault = [
        (33, [45, 52, 57, 59, 60, 64], [52, 55, 59, 64], [72, 76, 79]),  # Am9
        (29, [41, 48, 52, 57, 59, 64], [48, 52, 57, 59], [71, 76, 81]),  # Fmaj7(#11) — hypnotic mystic glow!
        (38, [50, 57, 60, 64, 65, 69], [50, 53, 57, 64], [72, 74, 77]),  # Dm9
        (40, [47, 52, 56, 59, 62, 65], [47, 50, 56, 62], [71, 74, 76]),  # E7(b9) — dark velvet turnaround!
        (33, [45, 52, 57, 59, 60, 64], [52, 55, 59, 64], [72, 76, 83]),  # Am9
        (31, [43, 50, 55, 59, 62, 64], [50, 55, 59, 64], [74, 76, 79]),  # G6(add9)
        (29, [41, 48, 52, 57, 60, 64], [48, 52, 57, 60], [72, 76, 81]),  # Fmaj7
        (40, [47, 52, 57, 59, 64, 67], [47, 52, 57, 59], [71, 76, 79]),  # Esus4 -> E
    ]

    # Bridge C ("★ Mythic Pull Ascension" — shimmering prestigious lift!)
    prog_mythic = [
        (29, [41, 48, 52, 57, 60, 64], [53, 57, 60, 64], [76, 79, 81]),  # Fmaj7
        (31, [43, 50, 55, 59, 62, 64], [55, 59, 62, 64], [74, 79, 83]),  # G6
        (40, [47, 52, 55, 59, 62, 64], [52, 55, 59, 62], [74, 76, 79]),  # Em7
        (33, [45, 52, 57, 59, 60, 64], [52, 57, 59, 64], [76, 79, 84]),  # Am9
        (38, [50, 57, 60, 64, 65, 69], [53, 57, 60, 64], [74, 77, 81]),  # Dm9
        (31, [43, 50, 55, 59, 62, 67], [53, 57, 59, 64], [74, 79, 83]),  # G13
        (36, [48, 55, 59, 62, 64, 67], [52, 55, 59, 62], [76, 79, 83]),  # Cmaj9 (golden reveal!)
        (40, [47, 52, 56, 59, 62, 65], [50, 56, 59, 62], [76, 77, 80]),  # E7(b9) back to Am9!
    ]

    # Hypnotic RE4-Serenity-style acoustic guitar / harp 8th-note pattern
    gt_pat = [0, 2, 3, 5, 4, 3, 2, 4]
    gt_vel = [0.68, 0.50, 0.58, 0.64, 0.52, 0.56, 0.48, 0.54]

    # Smooth mysterious Vibraphone + Koto main melody (16-bar cycle for A & A')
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

    # Mythic Ascension soaring melody (Bridge C: bars 40..55, 8 bars x 2)
    mel_mythic = [
        (0.0,  81, 2.5, 0.66), (2.5, 79, 1.5, 0.60),
        (4.0,  79, 2.0, 0.64), (6.0, 76, 2.0, 0.58),
        (8.0,  74, 2.5, 0.62), (10.5, 76, 1.5, 0.58),
        (12.0, 79, 3.5, 0.66),
        (16.0, 77, 2.0, 0.62), (18.0, 76, 1.0, 0.58), (19.0, 74, 1.0, 0.56),
        (20.0, 79, 2.5, 0.66), (22.5, 76, 1.5, 0.60),
        (24.0, 83, 3.0, 0.68), (27.0, 81, 1.0, 0.62),
        (28.0, 80, 3.5, 0.62),  # G#5 velvet mystique
    ]

    for bar in range(total_bars):
        b0 = bar * 4.0
        in_intro = bar < 8
        in_a = 8 <= bar < 24
        in_b = 24 <= bar < 40
        in_c = 40 <= bar < 56
        in_a2 = 56 <= bar < 66
        in_out = bar >= 66

        root, gt_arp, rh_v, spark = prog_mythic[(bar - 40) % 8] if in_c else prog_vault[bar % 8]

        # 1. Dreamy Halo / Analog Pad foundation
        if bar % 2 == 0:
            p_gain = 0.21 if in_c else (0.15 if (in_intro or in_out) else 0.17)
            pad = synth_analog_pad_note(root + 12, 8.0 * mx.beat_sec, attack=1.4, release=2.2, cutoff_hz=1100.0 if in_c else 840.0, gain=p_gain)
            mx.add_stereo(pad, b0 * mx.beat_sec, gain=1.0, reverb=0.40)
            mx.play_chord(bank, PRESETS["halo_pad"], b0, [rh_v[0] + 12, rh_v[2] + 12], 8.2, vel=0.38 if in_c else 0.30, strum_ms=30.0)

        # 2. Iconic RE4-Serenity Nylon Guitar & Harp hypnotic arpeggio
        g_scale = 0.85 if (in_intro or in_out) else 1.0
        for step, idx in enumerate(gt_pat):
            if bar == 71 and step >= 6:
                continue
            mx.play(bank, PRESETS["nylon_guitar"], b0 + step * 0.5, gt_arp[idx], 1.1, vel=gt_vel[step] * g_scale, human_ms=10.0)
            if step in (0, 3, 6):
                mx.play(bank, PRESETS["harp"], b0 + step * 0.5, gt_arp[idx] + 12, 1.5, vel=0.38 * g_scale, human_ms=12.0)

        # 3. Velvet FM Rhodes + Vibraphone noir jazz-horror harmony
        if not in_intro and not in_out:
            mx.play_chord(bank, PRESETS["fm_rhodes"], b0, rh_v, 3.6, vel=0.52 if not in_c else 0.58, strum_ms=22.0, human_ms=9.0)
            if bar % 2 == 1:
                mx.play_chord(bank, PRESETS["vibraphone"], b0 + 2.0, [n + 12 for n in rh_v[:3]], 1.8, vel=0.44, strum_ms=18.0, human_ms=11.0)

        # 4. Smooth Fretless Bass hypnotic groove (A, B, C, A')
        if in_a or in_b or in_c or in_a2:
            b_vel = 0.62 if in_c else 0.56
            mx.play(bank, PRESETS["fretless_bass"], b0 + 0.0, root + 12, 1.4, vel=b_vel, human_ms=6.0)
            mx.play(bank, PRESETS["fretless_bass"], b0 + 1.5, root + 19, 0.9, vel=b_vel * 0.80, human_ms=8.0)  # Fifth
            mx.play(bank, PRESETS["fretless_bass"], b0 + 2.5, root + 12, 1.2, vel=b_vel * 0.88, human_ms=7.0)
            if bar % 2 == 1:
                mx.play(bank, PRESETS["fretless_bass"], b0 + 3.5, root + 15, 0.45, vel=b_vel * 0.72, human_ms=8.0)

        # 5. Subtle Reliquary Roulette Pulse (silky Brush drums + soft woodblock ticks)
        if in_a or in_b or in_c or in_a2:
            # Soft heartbeat kick + silky brush tap & rimshot
            mx.play(bank, PRESETS["brush_drums"], b0 + 0.0, 36, 0.4, vel=0.50, human_ms=5.0)
            mx.play(bank, PRESETS["brush_drums"], b0 + 2.5, 36, 0.4, vel=0.40, human_ms=6.0)
            mx.play(bank, PRESETS["brush_drums"], b0 + 1.0, 38, 0.35, vel=0.38, human_ms=7.0)  # Brush tap
            mx.play(bank, PRESETS["brush_drums"], b0 + 3.0, 37, 0.3, vel=0.34, human_ms=7.0)   # Crisp rimshot
            for hh in (0.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5):
                v_hh = 0.24 if (hh % 1.0 == 0.0) else 0.16
                mx.play(bank, PRESETS["brush_drums"], b0 + hh, 42, 0.2, vel=v_hh, human_ms=6.0)
            # Subtle roulette-wheel crystalline tick in Section B & C
            if in_b or in_c:
                mx.play(bank, PRESETS["woodblock"], b0 + 1.5, 76, 0.2, vel=0.22, human_ms=5.0)
                mx.play(bank, PRESETS["woodblock"], b0 + 3.5, 79, 0.2, vel=0.20, human_ms=5.0)

        # 6. Koto & Celesta Mythic Relic sparkles
        if in_b or in_c:
            # 16th-note crystalline Koto ornament on beat 3-4 every other bar
            if bar % 2 == 0:
                for si, sn in enumerate(spark):
                    mx.play(bank, PRESETS["koto"], b0 + 2.5 + si * 0.375, sn, 1.0, vel=0.44 if in_c else 0.38, human_ms=9.0)
            else:
                for si, sn in enumerate(reversed(spark)):
                    mx.play(bank, PRESETS["celesta"], b0 + 2.75 + si * 0.33, sn + 12, 1.4, vel=0.36 if in_c else 0.28, human_ms=11.0)
        elif in_intro and bar % 2 == 1:
            mx.play(bank, PRESETS["celesta"], b0 + 3.0, spark[1] + 12, 1.6, vel=0.30, human_ms=14.0)

        # 7. Ethereal Voice Oohs & Slow Strings in B & Mythic Bridge C
        if in_b and bar % 2 == 0:
            mx.play_chord(bank, PRESETS["voice_oohs"], b0, [rh_v[1] + 12, rh_v[3] + 12], 7.8, vel=0.36, strum_ms=30.0)
        if in_c:
            mx.play_chord(bank, PRESETS["slow_strings"], b0, [n + 12 for n in rh_v], 4.1, vel=0.52, strum_ms=20.0)
            if bar % 2 == 0:
                mx.play_chord(bank, PRESETS["voice_oohs"], b0, [rh_v[0] + 12, rh_v[2] + 12], 7.8, vel=0.44, strum_ms=26.0)
            # Cascading Mythic Harp flourish on bar 46 (Cmaj9 golden reveal!) and bar 54
            if bar in (46, 54):
                run = [60, 64, 67, 71, 74, 76, 79, 83, 88]
                for ri, rn in enumerate(run):
                    mx.play(bank, PRESETS["harp"], b0 + 0.5 + ri * 0.22, rn, 1.8, vel=0.46 + ri * 0.02, human_ms=6.0)

    # Melodies
    # Section A (bars 8..15 & 16..23): Vibraphone -> Koto + Rhodes lead
    for bt, n, dur, v in mel_vault:
        mx.play(bank, PRESETS["vibraphone"], 8 * 4.0 + bt, n, dur, vel=v, human_ms=10.0)
        mx.play(bank, PRESETS["koto"], 16 * 4.0 + bt, n, dur, vel=v * 0.92, human_ms=10.0)
        mx.play(bank, PRESETS["vibraphone"], 16 * 4.0 + bt, n - 12, dur, vel=v * 0.62, human_ms=11.0)

    # Section B (bars 24..39): Mysterious Shakuhachi + Music Box whispers over the vault groove
    shaku_b = [
        (2.0, 69, 3.0, 0.52), (6.0, 71, 2.5, 0.50), (10.0, 72, 3.0, 0.54), (14.0, 68, 2.5, 0.48),
        (18.0, 76, 3.0, 0.54), (22.0, 74, 2.5, 0.50), (26.0, 72, 3.0, 0.52), (30.0, 71, 3.0, 0.48),
        (34.0, 69, 3.5, 0.54), (38.0, 74, 2.5, 0.52), (42.0, 76, 3.5, 0.56), (48.0, 71, 4.0, 0.50),
    ]
    for bt, n, dur, v in shaku_b:
        mx.play(bank, PRESETS["shakuhachi"], 24 * 4.0 + bt, n, dur, vel=v, human_ms=14.0)

    # Bridge C (bars 40..47 & 48..55): Shimmering Violin/Celesta/Koto Mythic Ascension
    for rep, base_bar in enumerate((40, 48)):
        for bt, n, dur, v in mel_mythic:
            mx.play(bank, PRESETS["violin_solo"], base_bar * 4.0 + bt, n, dur, vel=v * (0.85 if rep == 0 else 0.96), human_ms=10.0)
            mx.play(bank, PRESETS["celesta"], base_bar * 4.0 + bt, n, dur, vel=v * 0.52, human_ms=12.0)

    # Reprise A' (bars 56..63)
    for bt, n, dur, v in mel_vault:
        mx.play(bank, PRESETS["vibraphone"], 56 * 4.0 + bt, n, dur, vel=v * 0.96, human_ms=10.0)
        mx.play(bank, PRESETS["koto"], 56 * 4.0 + bt, n, dur * 0.8, vel=v * 0.56, human_ms=12.0)

    stereo = mx.mixdown(
        rt60=3.1,
        predelay_ms=22.0,
        reverb_brightness=0.58,
        reverb_return=0.82,
        delay_beats=0.75,
        delay_feedback=0.38,
        delay_lp_hz=3200.0,
        delay_return=0.45,
        chorus_rate=0.42,
        chorus_depth_ms=4.5,
        chorus_return=0.55,
        warmth=0.20,
        width=1.20,
        low_shelf_db=2.0,
        mid_dip_db=-1.0,
        high_shelf_db=1.0,
        target_rms_db=-14.5,
        seed=2005,
    )
    return export_audio(stereo, OUT_DIR / "04_onmyo_reliquary_gacha.mp3", title="Onmyo Reliquary (Gacha / Cases Theme)")


def main():
    bank = RolandBank()
    print(f"Roland Bank ready ({len(bank.instruments)} instruments). Rendering Batch 1...")
    results = []
    for name, fn in [
        ("01 Calm / Sanctuary", compose_calm_sanctuary),
        ("02 Gameplay / Night Patrol", compose_gameplay_explore),
        ("04 Gacha / Onmyo Reliquary", compose_gacha_reliquary),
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
