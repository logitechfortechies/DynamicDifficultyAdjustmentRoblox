"""
Batch 2 Composer — The Last Noobian (Resident Evil x Japanese Survival-Horror OST)
  03: Alley Contact & Horde (Combat / Peak Theme)              — 122 BPM, 104 bars (~3:25)
  05: Kurogane no Oni (Boss Fight 1 — Cursed Shogun)           — 134 BPM, 120 bars (~3:35)
  06: Yomi no Daitengu (Boss Fight 2 — Storm Lord Tempest)     — 140 BPM, 124 bars (~3:33)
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
    synth_analog_bass_note,
    synth_analog_pad_note,
    synth_arp_pulse,
    synth_bonsho_bell,
    synth_bowed_metal,
    synth_rain_bed,
    synth_sub_boom,
)


# =============================================================================
# TRACK 03: ALLEY CONTACT & HORDE (COMBAT / PEAK THEME) — 122 BPM, ~3:25
# =============================================================================
def compose_combat_horde(bank: RolandBank) -> dict:
    bpm = 122.0
    total_bars = 104  # 104 * 4 * (60/122) = 204.59s (3m 25s)
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=7.5, seed=1999)

    # Key: D Phrygian / In-Sen Minor (D, Eb, F, G, A, Bb, C)
    # 8-bar tactical horror chord cycle:
    # (bass_midi, stab_chord, shamisen_riff_8steps)
    cycle_A = [
        (38, [50, 53, 57], [62, 62, 63, 62, 60, 62, 65, 63]),  # Dm
        (38, [50, 53, 57], [62, 62, 63, 62, 67, 65, 63, 62]),  # Dm
        (39, [51, 55, 58], [63, 63, 65, 63, 62, 63, 67, 65]),  # Eb (Phrygian bII bite!)
        (38, [50, 53, 57], [62, 65, 63, 62, 60, 57, 60, 62]),  # Dm
        (43, [55, 58, 62], [67, 67, 69, 67, 65, 63, 62, 63]),  # Gm
        (39, [51, 55, 58], [63, 62, 63, 67, 65, 63, 62, 60]),  # Eb
        (45, [52, 57, 61], [69, 67, 65, 63, 62, 61, 62, 64]),  # A7(b9) tension
        (45, [55, 58, 61], [69, 69, 70, 69, 67, 65, 64, 61]),  # A7(b9) resolve!
    ]

    # Horde Peak intensified cycle (higher tension chromatic shift)
    cycle_H = [
        (38, [50, 57, 62, 65], [74, 74, 75, 74, 72, 74, 77, 75]),  # Dm
        (41, [53, 57, 60, 65], [77, 75, 74, 72, 74, 75, 74, 72]),  # F
        (46, [58, 62, 65, 70], [70, 70, 72, 70, 69, 70, 74, 72]),  # Bb
        (45, [57, 61, 64, 69], [69, 70, 69, 67, 65, 64, 65, 69]),  # A7
        (43, [55, 58, 62, 67], [67, 69, 70, 74, 72, 70, 69, 67]),  # Gm
        (39, [51, 55, 58, 63], [75, 74, 72, 70, 69, 67, 65, 63]),  # Eb
        (40, [52, 56, 58, 64], [64, 67, 70, 74, 73, 70, 67, 64]),  # Edim7 horror!
        (45, [55, 58, 61, 67], [69, 67, 65, 64, 69, 70, 69, 64]),  # A7(b9)
    ]

    # Urgent Brass / Strings tactical motif (per 8-bar block)
    brass_motif = [
        (0.0,  62, 1.5, 0.72), (1.5, 63, 1.0, 0.68), (2.5, 62, 1.5, 0.66),
        (4.0,  65, 2.0, 0.72), (6.0, 63, 2.0, 0.68),
        (8.0,  67, 2.5, 0.76), (10.5, 65, 1.5, 0.70),
        (12.0, 62, 3.0, 0.70),
        (16.0, 70, 2.0, 0.76), (18.0, 69, 2.0, 0.72),
        (20.0, 67, 2.0, 0.74), (22.0, 65, 2.0, 0.70),
        (24.0, 64, 3.0, 0.76), (27.0, 63, 1.0, 0.72),
        (28.0, 61, 3.5, 0.78),
    ]

    # Piercing Shinobue war-alarm counter-melody during Horde Peak (bars 40..55 & 80..95)
    shino_horde = [
        (0.0,  74, 1.5, 0.68), (1.5, 75, 0.5, 0.64), (2.0, 74, 1.0, 0.64), (3.0, 72, 1.0, 0.62),
        (4.0,  77, 2.0, 0.72), (6.0, 75, 1.0, 0.66), (7.0, 74, 1.0, 0.64),
        (8.0,  79, 2.5, 0.74), (10.5, 77, 1.5, 0.68),
        (12.0, 74, 3.0, 0.68),
        (16.0, 82, 2.0, 0.74), (18.0, 81, 1.0, 0.70), (19.0, 79, 1.0, 0.68),
        (20.0, 77, 2.0, 0.72), (22.0, 75, 2.0, 0.68),
        (24.0, 74, 1.5, 0.70), (25.5, 73, 2.5, 0.72), (28.0, 76, 3.0, 0.74),
    ]

    # Sub-drop impacts on major combat phase shifts
    for boom_bar in (0, 8, 24, 40, 56, 64, 80):
        mx.add_mono(synth_sub_boom(2.6, 86.0, 29.0, gain=0.68), boom_bar * 4.0 * mx.beat_sec, reverb=0.40)

    # Reverse cymbal swells leading into drops
    for sw_bar in (7, 23, 39, 63, 79):
        mx.play(bank, PRESETS["rev_cymbal"], sw_bar * 4.0 + 1.5, 60, 2.5, vel=0.65, human_ms=4.0)

    for bar in range(total_bars):
        b0 = bar * 4.0
        sec_intro = bar < 8
        sec_a = 8 <= bar < 24
        sec_b = 24 <= bar < 40
        sec_h1 = 40 <= bar < 56     # Horde Peak 1
        sec_brk = 56 <= bar < 64    # Tactical Reload / Dread Breakdown
        sec_a2 = 64 <= bar < 80     # Counterattack Surge
        sec_h2 = 80 <= bar < 96     # Horde Peak 2 Climax
        sec_out = bar >= 96         # Sustain loop bridge

        horde = sec_h1 or sec_h2
        root, stab, sham_riff = cycle_H[bar % 8] if horde else cycle_A[bar % 8]

        # 1. Driving 90s Gritty Analog Pulsing Synth Bass (signature Capcom/RE survival combat pulse!)
        if not sec_brk:
            # 8th-note syncopated pulsing synth bass with octave bounce
            bass_pat = [0, 0, 12, 0, 0, 0, 12, 7] if not horde else [0, 12, 0, 0, 12, 0, 7, 12]
            b_cut = 540.0 if sec_intro else (920.0 if horde else 740.0)
            b_grit = 0.28 if sec_intro else (0.48 if horde else 0.36)
            for s_idx, off in enumerate(bass_pat):
                vel = 0.84 if s_idx in (0, 3, 6) else 0.64
                if sec_intro and s_idx in (2, 5):
                    continue
                sig = synth_analog_bass_note(root + off, 0.44 * mx.beat_sec, vel=vel, cutoff_hz=b_cut, grit=b_grit)
                mx.add_mono(sig, (b0 + s_idx * 0.5) * mx.beat_sec, pan=0.0, gain=0.95, reverb=0.10)
        else:
            # Breakdown: ominous slow pulsing sub-bass + dark bowed metal
            sig = synth_analog_bass_note(root, 1.8 * mx.beat_sec, vel=0.72, cutoff_hz=380.0, grit=0.22)
            mx.add_mono(sig, b0 * mx.beat_sec, pan=0.0, gain=0.90, reverb=0.18)
            mx.add_mono(sig, (b0 + 2.0) * mx.beat_sec, pan=0.0, gain=0.78, reverb=0.18)
            if bar in (56, 60):
                mx.add_stereo(synth_bowed_metal(146.83, 6.0, gain=0.16), b0 * mx.beat_sec, reverb=0.72)

        # 2. Hyoshigi Wooden Clappers (sharp Japanese tactical alert clicks!)
        if sec_intro or sec_brk or (bar % 4 == 3):
            for wb_t, wb_n, wb_v in [(0.0, 76, 0.52), (0.5, 79, 0.44), (3.0, 76, 0.55), (3.5, 81, 0.48)]:
                if sec_brk and wb_t > 1.0:
                    continue
                mx.play(bank, PRESETS["woodblock"], b0 + wb_t, wb_n, 0.2, vel=wb_v, human_ms=3.0)

        # 3. Percussion: Power Drums + Military Snare + Layered Taiko
        if sec_intro:
            # Building tribal Taiko & tight rimshots
            mx.play(bank, PRESETS["taiko"], b0 + 0.0, 38, 0.5, vel=0.66, human_ms=4.0)
            mx.play(bank, PRESETS["taiko"], b0 + 1.5, 40, 0.4, vel=0.52, human_ms=5.0)
            mx.play(bank, PRESETS["taiko"], b0 + 2.5, 38, 0.5, vel=0.62, human_ms=4.0)
            if bar >= 4:
                mx.play(bank, PRESETS["orch_drums"], b0 + 1.0, 38, 0.3, vel=0.54, human_ms=4.0)
                mx.play(bank, PRESETS["orch_drums"], b0 + 3.0, 38, 0.3, vel=0.58, human_ms=4.0)
                for hh in np.arange(0.0, 4.0, 0.5):
                    mx.play(bank, PRESETS["power_drums"], b0 + float(hh), 42, 0.15, vel=0.32, human_ms=3.0)
        elif sec_brk:
            # Heartbeat Taiko during reload breakdown
            mx.play(bank, PRESETS["taiko"], b0 + 0.0, 36, 0.6, vel=0.58, human_ms=5.0)
            mx.play(bank, PRESETS["taiko"], b0 + 0.75, 36, 0.5, vel=0.44, human_ms=5.0)
            if bar == 63:
                # Snare build roll into Counterattack!
                for r_step in np.arange(0.0, 4.0, 0.25):
                    v = 0.32 + 0.58 * (r_step / 4.0)
                    mx.play(bank, PRESETS["orch_drums"], b0 + float(r_step), 38, 0.2, vel=v, human_ms=3.0)
        else:
            # Full driving survival-horror combat groove!
            kicks = [0.0, 1.5, 2.5] if not horde else [0.0, 0.75, 1.5, 2.5, 3.25]
            for kt in kicks:
                mx.play(bank, PRESETS["power_drums"], b0 + kt, 36, 0.35, vel=0.84 if kt == 0.0 else 0.70, human_ms=3.0)
            # Punchy layered gated + military snare on 2 & 4 (+ ghost notes)
            for st in (1.0, 3.0):
                mx.play(bank, PRESETS["power_drums"], b0 + st, 38, 0.35, vel=0.82, human_ms=3.0)
                mx.play(bank, PRESETS["orch_drums"], b0 + st, 38, 0.30, vel=0.62, human_ms=4.0)
            # Ghost snare urgency
            mx.play(bank, PRESETS["orch_drums"], b0 + 2.25, 40, 0.2, vel=0.38, human_ms=4.0)
            mx.play(bank, PRESETS["orch_drums"], b0 + 3.75, 40, 0.2, vel=0.42, human_ms=4.0)
            # Crisp 8th/16th hi-hat drive
            hh_step = 0.25 if (horde or sec_b) else 0.5
            for hh in np.arange(0.0, 4.0, hh_step):
                v = 0.42 if (hh % 1.0 == 0.0) else (0.30 if (hh % 0.5 == 0.0) else 0.20)
                mx.play(bank, PRESETS["power_drums"], b0 + float(hh), 42, 0.14, vel=v, human_ms=3.0)
            # War Taiko accents on downbeats & turnarounds
            mx.play(bank, PRESETS["taiko"], b0 + 0.0, 38, 0.55, vel=0.78 if horde else 0.64, human_ms=4.0)
            mx.play(bank, PRESETS["taiko"], b0 + 2.5, 38, 0.50, vel=0.68 if horde else 0.54, human_ms=5.0)
            if bar % 4 == 3:
                # Taiko & Tom fill on bar 4!
                for fi, (ft, fn) in enumerate([(2.5, 45), (3.0, 42), (3.25, 40), (3.5, 38), (3.75, 36)]):
                    mx.play(bank, PRESETS["taiko"], b0 + ft, fn, 0.35, vel=0.68 + fi * 0.04, human_ms=4.0)
            # Crash cymbals on 8-bar starts
            if bar % 8 == 0:
                mx.play(bank, PRESETS["power_cymbal"], b0, 49, 1.5, vel=0.68, human_ms=3.0)

        # 4. Tremolo & Staccato Horror Strings (RE tactical dread!)
        if sec_intro or sec_brk:
            # High dissonant horror string cluster (D + Eb / A + Bb!)
            mx.play_chord(bank, PRESETS["tremolo_str"], b0, [62, 63, 69], 4.2, vel=0.42 if sec_intro else 0.48, strum_ms=20.0)
        else:
            # Urgent rhythmic stabbing horror chords (1, 1.5, 2.5, 3.5)
            stab_beats = [0.0, 1.5, 2.5] if not horde else [0.0, 0.75, 1.5, 2.5, 3.25]
            for sbt in stab_beats:
                mx.play_chord(bank, PRESETS["strings"], b0 + sbt, stab, 0.38, vel=0.66 if horde else 0.56, strum_ms=5.0, human_ms=4.0)
            # High terrifying tremolo sustain layer on Horde Peak & B
            if horde or sec_b or sec_a2:
                mx.play_chord(bank, PRESETS["tremolo_str"], b0, [n + 12 for n in stab[:3]], 4.1, vel=0.48 if horde else 0.38, strum_ms=12.0)

        # 5. Aggressive Tsugaru Shamisen Ostinato (cuts cleanly over combat!)
        if sec_a or sec_b or sec_h1 or sec_a2 or sec_h2 or sec_out:
            for si, sn in enumerate(sham_riff):
                if sec_a and si in (3, 7):
                    continue
                v = 0.72 if si in (0, 2, 5) else 0.56
                mx.play(bank, PRESETS["shamisen"], b0 + si * 0.5, sn, 0.42, vel=v, human_ms=5.0)

        # 6. Ticking 90s Analog Synth Arpeggio during Horde Peak & Counterattack
        if horde or sec_a2:
            arp_notes = [stab[0] + 12, stab[1] + 12, stab[2] + 12, stab[0] + 24]
            for step in range(16):
                an = arp_notes[step % 4]
                v = 0.54 if (step % 4 == 0) else 0.38
                asig = synth_arp_pulse(an, 0.20 * mx.beat_sec, vel=v, cutoff_hz=2600.0 if horde else 2000.0)
                pan = -0.32 if (step % 2 == 0) else 0.32
                mx.add_mono(asig, (b0 + step * 0.25) * mx.beat_sec, pan=pan, gain=0.58 if horde else 0.42, reverb=0.22, delay=0.20)

        # 7. Low Contrabass + Dark Pad weight
        if bar % 2 == 0:
            pad = synth_analog_pad_note(root, 8.0 * mx.beat_sec, attack=0.8, release=1.4, cutoff_hz=550.0, gain=0.18)
            mx.add_stereo(pad, b0 * mx.beat_sec, reverb=0.25)

    # Brass Tactical Stabs & Counter-Melodies (B, A2, Horde Peaks)
    for blk in (24, 32, 40, 48, 64, 72, 80, 88):
        is_peak = blk in (40, 48, 80, 88)
        for bt, n, dur, v in brass_motif:
            mx.play(bank, PRESETS["french_horn"], blk * 4.0 + bt, n, dur, vel=v * (0.95 if is_peak else 0.78), human_ms=6.0)
            if is_peak:
                mx.play(bank, PRESETS["brass_stab"], blk * 4.0 + bt, n - 12, dur * 0.8, vel=v * 0.78, human_ms=5.0)

    # Piercing Shinobue Flute during Horde Peaks
    for blk in (40, 48, 80, 88):
        for bt, n, dur, v in shino_horde:
            mx.play(bank, PRESETS["shinobue"], blk * 4.0 + bt, n, dur, vel=v, human_ms=7.0)

    stereo = mx.mixdown(
        rt60=2.4,
        predelay_ms=18.0,
        reverb_brightness=0.55,
        reverb_return=0.72,
        delay_beats=0.5,
        delay_feedback=0.34,
        delay_lp_hz=2600.0,
        delay_return=0.38,
        chorus_rate=0.45,
        chorus_depth_ms=3.8,
        chorus_return=0.42,
        warmth=0.30,
        width=1.18,
        low_shelf_db=2.8,
        mid_dip_db=-1.6,
        high_shelf_db=0.8,
        target_rms_db=-13.2,
        seed=1999,
    )
    return export_audio(stereo, OUT_DIR / "03_alley_contact_horde_combat.mp3", title="Alley Contact & Horde (Combat Theme)")


# =============================================================================
# TRACK 05: KUROGANE NO ONI (BOSS FIGHT 1 — CURSED SHOGUN) — 134 BPM, ~3:35
# =============================================================================
def compose_boss_shogun(bank: RolandBank) -> dict:
    bpm = 134.0
    total_bars = 120  # 120 * 4 * (60/134) = 214.93s (3m 35s)
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=8.5, seed=2000)

    # Key: C Minor (Harmonic Minor + In-Sen: C, Db, Eb, F, G, Ab, B)
    # Epic RE2 Birkin / RE3 Nemesis x Cursed Samurai Warlord chord cycles:
    prog_P1 = [
        (36, [48, 55, 60, 63]),  # Cm
        (37, [49, 55, 61, 64]),  # Db / Cm(b2) menacing!
        (36, [48, 55, 60, 63]),  # Cm
        (35, [47, 53, 59, 62]),  # Bdim7 / G7(b9)
        (44, [56, 60, 63, 68]),  # Ab
        (41, [53, 56, 60, 65]),  # Fm
        (38, [50, 56, 59, 62]),  # Ddim7 horror!
        (43, [55, 59, 62, 67]),  # G7 (massive dominant!)
    ]

    prog_P2 = [
        (36, [48, 55, 60, 63]),  # Cm
        (44, [56, 60, 63, 68]),  # Ab
        (41, [53, 56, 60, 65]),  # Fm
        (43, [55, 59, 62, 65]),  # G7
        (39, [51, 55, 58, 63]),  # Eb (tragic heroic grandeur!)
        (41, [53, 56, 60, 65]),  # Fm
        (37, [49, 53, 56, 61]),  # Db (Neapolitan Japanese war drama!)
        (43, [55, 59, 62, 68]),  # G7(b9) -> explosive return to Cm!
    ]

    # Kurogane no Oni menacing Brass & Choir Boss Theme (16-bar heroic-horror arc)
    theme_shogun = [
        (0.0,  60, 2.5, 0.82), (2.5, 63, 1.5, 0.78),
        (4.0,  61, 3.0, 0.84), (7.0, 60, 1.0, 0.76),  # Db menacing In-Sen drop!
        (8.0,  67, 2.5, 0.86), (10.5, 68, 1.5, 0.82),
        (12.0, 67, 2.0, 0.84), (14.0, 65, 1.0, 0.78), (15.0, 63, 1.0, 0.76),
        (16.0, 68, 3.0, 0.86), (19.0, 67, 1.0, 0.80),
        (20.0, 65, 2.5, 0.82), (22.5, 63, 1.5, 0.78),
        (24.0, 62, 3.0, 0.84), (27.0, 63, 1.0, 0.80),
        (28.0, 67, 3.5, 0.88),
        # Second half rises higher with tragic RE2 Birkin drama!
        (32.0, 72, 2.5, 0.88), (34.5, 75, 1.5, 0.84),
        (36.0, 73, 2.5, 0.86), (38.5, 72, 1.5, 0.82),
        (40.0, 79, 2.5, 0.90), (42.5, 80, 1.5, 0.86),
        (44.0, 79, 2.0, 0.88), (46.0, 77, 1.0, 0.82), (47.0, 75, 1.0, 0.80),
        (48.0, 77, 2.5, 0.88), (50.5, 75, 1.5, 0.84),
        (52.0, 74, 2.5, 0.86), (54.5, 72, 1.5, 0.82),
        (56.0, 73, 2.0, 0.86), (58.0, 72, 2.0, 0.84),
        (60.0, 71, 3.5, 0.90),  # B natural harmonic-minor climax!
    ]

    # Fierce piercing Shinobue war cry in Phase II (8-bar blocks)
    shino_p2 = [
        (0.0,  84, 1.5, 0.74), (1.5, 85, 0.5, 0.70), (2.0, 84, 1.0, 0.70), (3.0, 82, 1.0, 0.68),
        (4.0,  80, 2.0, 0.76), (6.0, 79, 2.0, 0.72),
        (8.0,  77, 1.5, 0.74), (9.5, 79, 1.5, 0.72), (11.0, 80, 1.0, 0.70),
        (12.0, 79, 3.0, 0.76),
        (16.0, 87, 2.0, 0.78), (18.0, 85, 1.0, 0.74), (19.0, 84, 1.0, 0.72),
        (20.0, 80, 2.0, 0.76), (22.0, 79, 2.0, 0.72),
        (24.0, 77, 1.5, 0.74), (25.5, 75, 1.5, 0.72), (27.0, 74, 1.0, 0.70),
        (28.0, 79, 3.5, 0.78),
    ]

    # Massive Bronze War Gong + Sub-Boom on Boss Awakening & Phase II Kegare Unleashed!
    for gong_bar in (0, 48, 56, 80, 100):
        mx.add_stereo(synth_bonsho_bell(freq_hz=65.41, dur_sec=11.0, gain=0.48), gong_bar * 4.0 * mx.beat_sec, reverb=0.72)
        mx.add_mono(synth_sub_boom(3.2, 92.0, 28.0, gain=0.78), gong_bar * 4.0 * mx.beat_sec, reverb=0.45)
        mx.play(bank, PRESETS["power_cymbal"], gong_bar * 4.0, 52, 2.2, vel=0.78, human_ms=3.0)  # China gong crash!

    for sw_bar in (7, 55, 79, 99):
        mx.play(bank, PRESETS["rev_cymbal"], sw_bar * 4.0 + 1.0, 60, 3.0, vel=0.72, human_ms=3.0)

    for bar in range(total_bars):
        b0 = bar * 4.0
        sec_intro = bar < 8
        sec_p1a = 8 <= bar < 28
        sec_p1b = 28 <= bar < 48
        sec_trans = 48 <= bar < 56    # Phase II Transition ("KEGARE UNLEASHED!")
        sec_p2a = 56 <= bar < 80
        sec_p2b = 80 <= bar < 100
        sec_final = 100 <= bar < 112
        sec_loop = bar >= 112

        p2 = sec_p2a or sec_p2b or sec_final
        root, chord = prog_P2[(bar - 56) % 8] if (p2 or sec_loop) else prog_P1[bar % 8]

        # 1. Gothic Organ + Analog Sub-Drone Horror Foundation
        if bar % 2 == 0:
            pad = synth_analog_pad_note(root, 8.0 * mx.beat_sec, attack=0.6, release=1.4, cutoff_hz=620.0 if p2 else 480.0, gain=0.22)
            mx.add_stereo(pad, b0 * mx.beat_sec, reverb=0.35)
        if sec_intro or sec_trans or sec_p1b or p2:
            mx.play_chord(bank, PRESETS["church_organ"], b0, [root, root + 12, chord[1], chord[2]], 4.0, vel=0.50 if p2 else 0.42, strum_ms=8.0)

        # 2. Relentless Low Contrabass + Analog Bass War Ostinato
        if not sec_intro and not sec_trans:
            # Galloping 1-e-&-a / 8th-note RE boss bass engine!
            pat = [0.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5]
            for st in pat:
                v = 0.88 if (st % 1.0 == 0.0) else 0.68
                if not p2 and st in (1.5, 3.5):
                    continue
                sig = synth_analog_bass_note(root, 0.42 * mx.beat_sec, vel=v, cutoff_hz=780.0 if p2 else 620.0, grit=0.45 if p2 else 0.32)
                mx.add_mono(sig, (b0 + st) * mx.beat_sec, pan=0.0, gain=0.88, reverb=0.10)
            mx.play(bank, PRESETS["contrabass"], b0, root + 12, 3.8, vel=0.72, human_ms=5.0)
        elif sec_intro:
            mx.play(bank, PRESETS["contrabass"], b0, root + 12, 3.9, vel=0.66, human_ms=6.0)

        # 3. Thunderous O-Taiko + Timpani + Orchestra War Drums
        if sec_intro:
            # Slow ominous war-drum summon call (1, 1.75, 2.5)
            for tt, tv in [(0.0, 0.82), (0.75, 0.62), (2.0, 0.78), (2.75, 0.66)]:
                mx.play(bank, PRESETS["taiko"], b0 + tt, 36, 0.7, vel=tv, human_ms=5.0)
                mx.play(bank, PRESETS["timpani"], b0 + tt, root, 0.8, vel=tv * 0.85, human_ms=5.0)
            if bar == 7:
                for step in np.arange(0.0, 4.0, 0.25):
                    v = 0.40 + 0.55 * (step / 4.0)
                    mx.play(bank, PRESETS["taiko"], b0 + float(step), 38, 0.25, vel=v, human_ms=3.0)
                    mx.play(bank, PRESETS["orch_drums"], b0 + float(step), 38, 0.2, vel=v * 0.85, human_ms=3.0)
        elif sec_trans:
            # Phase II Transition: ominous dread bars 48..51 -> monstrous crescendo roll bars 52..55!
            if bar < 52:
                mx.play(bank, PRESETS["taiko"], b0, 34, 1.0, vel=0.76, human_ms=6.0)
                mx.play(bank, PRESETS["timpani"], b0, 36, 1.2, vel=0.72, human_ms=6.0)
                if bar == 48:
                    mx.add_stereo(synth_bowed_metal(130.81, 7.0, gain=0.22), b0 * mx.beat_sec, reverb=0.76)
            else:
                # Accelerating war-drum & timpani crescendo!
                subdiv = 0.5 if bar < 54 else 0.25
                prog_frac = (bar - 52) / 4.0
                for step in np.arange(0.0, 4.0, subdiv):
                    v = 0.42 + 0.54 * min(1.0, prog_frac + step / 16.0)
                    mx.play(bank, PRESETS["timpani"], b0 + float(step), 36 if step % 1.0 == 0 else 43, 0.3, vel=v, human_ms=3.0)
                    mx.play(bank, PRESETS["orch_drums"], b0 + float(step), 38, 0.22, vel=v * 0.85, human_ms=3.0)
                    if step % 1.0 == 0.0:
                        mx.play(bank, PRESETS["taiko"], b0 + float(step), 36, 0.5, vel=v, human_ms=4.0)
        else:
            # Relentless War Drums (Phase 1 = heavy war march; Phase 2 = double-time furious bombardment!)
            taiko_pts = [0.0, 0.75, 1.5, 2.0, 3.0, 3.5] if not p2 else [0.0, 0.5, 0.75, 1.5, 2.0, 2.5, 3.0, 3.5]
            for tt in taiko_pts:
                v = 0.88 if tt in (0.0, 2.0) else 0.70
                mx.play(bank, PRESETS["taiko"], b0 + tt, 36 if tt in (0.0, 2.0) else 40, 0.45, vel=v, human_ms=4.0)
            # Orchestral Bass Drum + Snare + Power Kick punch
            for kt in (0.0, 1.5, 2.0, 3.5) if p2 else (0.0, 2.0, 3.5):
                mx.play(bank, PRESETS["power_drums"], b0 + kt, 36, 0.35, vel=0.84, human_ms=3.0)
                mx.play(bank, PRESETS["timpani"], b0 + kt, root, 0.5, vel=0.72, human_ms=4.0)
            # Military marching snare
            sn_pts = (1.0, 2.5, 3.0, 3.75) if p2 else (1.0, 3.0)
            for st in sn_pts:
                mx.play(bank, PRESETS["orch_drums"], b0 + st, 38, 0.28, vel=0.80 if st in (1.0, 3.0) else 0.56, human_ms=3.0)
                if st in (1.0, 3.0):
                    mx.play(bank, PRESETS["power_drums"], b0 + st, 38, 0.32, vel=0.74, human_ms=3.0)
            # Concert Crash Cymbals on 4-bar / 8-bar peaks
            if bar % 8 == 0 or (p2 and bar % 4 == 0):
                mx.play(bank, PRESETS["orch_cymbal"], b0, 55, 1.8, vel=0.68 if p2 else 0.56, human_ms=4.0)
            if bar % 8 == 7:
                # Dramatic war-drum turnaround fill
                for fi, ft in enumerate([2.5, 2.75, 3.0, 3.25, 3.5, 3.75]):
                    mx.play(bank, PRESETS["taiko"], b0 + ft, 42 - fi, 0.3, vel=0.72 + fi * 0.04, human_ms=3.0)

        # 4. Slashing Horror Tremolo Strings & Staccato String Ostinato
        if sec_intro or sec_trans:
            mx.play_chord(bank, PRESETS["tremolo_str"], b0, [60, 61, 67, 72], 4.2, vel=0.62 if sec_trans else 0.52, strum_ms=14.0)
        else:
            # Ferocious RE2/RE3 rhythmic staccato string chugs
            str_beats = [0.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5] if p2 else [0.0, 1.0, 1.5, 2.0, 3.0, 3.5]
            for sb in str_beats:
                mx.play_chord(bank, PRESETS["strings"], b0 + sb, [n + 12 for n in chord[:3]], 0.36, vel=0.66 if p2 else 0.58, strum_ms=4.0, human_ms=4.0)
            # Soaring high tremolo dread layer
            mx.play_chord(bank, PRESETS["tremolo_str"], b0, [n + 12 for n in chord], 4.1, vel=0.58 if p2 else 0.46, strum_ms=10.0)

        # 5. Gothic Horror Choir (signature RE Boss terror!)
        if sec_intro or sec_p1b or sec_trans or p2:
            c_vel = 0.72 if p2 else (0.58 if sec_p1b else 0.52)
            mx.play_chord(bank, PRESETS["choir_aahs"], b0, [chord[0], chord[2], chord[3]], 4.1, vel=c_vel, strum_ms=18.0)

        # 6. Blazing Tsugaru Shamisen Boss Ostinato (Phase 1, Phase 2, Loop Tail)
        if not sec_intro and not sec_trans:
            # Ferocious In-Sen / Harmonic minor rapid Shamisen riff!
            in_sen = [60, 61, 63, 65, 67, 68, 71, 72]
            base_i = (bar * 2) % 4
            riff = [
                chord[2], chord[2], chord[2] + 1, chord[2],
                chord[1], chord[2], chord[3], chord[2],
            ] if not p2 else [
                chord[2] + 12, chord[2] + 12, in_sen[(base_i + 1) % 8] + 12, chord[2] + 12,
                chord[1] + 12, chord[2] + 12, chord[3] + 12, chord[1] + 12,
            ]
            for si, sn in enumerate(riff):
                v = 0.76 if si in (0, 2, 6) else 0.60
                mx.play(bank, PRESETS["shamisen"], b0 + si * 0.5, sn, 0.40, vel=v, human_ms=4.0)

        # 7. Menacing Low Trombone/Brass Power Chords on downbeats
        if not sec_intro and not sec_trans:
            mx.play_chord(bank, PRESETS["trombone"], b0, [root + 12, root + 19], 1.8, vel=0.76 if p2 else 0.64, strum_ms=6.0)
            if p2:
                mx.play_chord(bank, PRESETS["brass_stab"], b0 + 2.0, [chord[0], chord[1], chord[2]], 1.4, vel=0.72, strum_ms=5.0)

    # Shogun's Main Leitmotif (Heavy French Horns + Brass + High Strings/Choir)
    for blk, is_climax in [(12, False), (28, False), (56, True), (80, True)]:
        for bt, n, dur, v in theme_shogun:
            mx.play(bank, PRESETS["french_horn"], blk * 4.0 + bt, n, dur, vel=v * (1.0 if is_climax else 0.86), human_ms=6.0)
            if is_climax:
                mx.play(bank, PRESETS["brass_stab"], blk * 4.0 + bt, n, dur * 0.9, vel=v * 0.82, human_ms=5.0)
                mx.play(bank, PRESETS["violin_solo"], blk * 4.0 + bt, n + 12, dur, vel=v * 0.68, human_ms=7.0)

    # Piercing Shinobue War Flute solos (Phase 1 B, Phase 2 A & B, Final Stand)
    for blk in (36, 64, 88, 100):
        for bt, n, dur, v in shino_p2:
            mx.play(bank, PRESETS["shinobue"], blk * 4.0 + bt, n, dur, vel=v, human_ms=6.0)

    stereo = mx.mixdown(
        rt60=3.1,
        predelay_ms=22.0,
        reverb_brightness=0.54,
        reverb_return=0.80,
        delay_beats=0.5,
        delay_feedback=0.32,
        delay_lp_hz=2800.0,
        delay_return=0.34,
        chorus_rate=0.40,
        chorus_depth_ms=4.2,
        chorus_return=0.45,
        warmth=0.32,
        width=1.22,
        low_shelf_db=3.0,
        mid_dip_db=-1.8,
        high_shelf_db=0.8,
        target_rms_db=-12.8,
        seed=2000,
    )
    return export_audio(stereo, OUT_DIR / "05_kurogane_no_oni_boss.mp3", title="Kurogane no Oni (Boss Fight — Cursed Shogun)")


# =============================================================================
# TRACK 06: YOMI NO DAITENGU (BOSS FIGHT 2 — STORM LORD) — 140 BPM, ~3:33
# =============================================================================
def compose_boss_tengu(bank: RolandBank) -> dict:
    bpm = 140.0
    total_bars = 124  # 124 * 4 * (60/140) = 212.57s (3m 33s)
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=8.5, seed=2001)

    # Roaring high-altitude storm wind (seamless bed)
    storm_wind = synth_rain_bed(mx.loop_sec, gain=0.032, dark=True, seed=606)
    mx.add_stereo(storm_wind, 0.0, gain=1.0, reverb=0.25)

    # Key: F# Minor (Baroque-Gothic RE Code: Veronica Alexia x Raijin Storm Lord!)
    # F#m -> G (Phrygian bII!) -> D -> C#7 -> Bm -> G -> C#7sus4 -> C#7
    prog_storm = [
        (42, [54, 57, 61, 66]),  # F#m
        (43, [55, 59, 62, 67]),  # G (storm Phrygian lift!)
        (38, [50, 54, 57, 62]),  # D
        (37, [49, 53, 56, 61]),  # C#7
        (35, [47, 50, 54, 59]),  # Bm
        (43, [55, 59, 62, 66]),  # Gmaj7
        (37, [49, 54, 56, 61]),  # C#7sus4
        (37, [49, 53, 56, 59]),  # C#7
    ]

    # Tempest Phase II progression (soaring dark orchestral storm!)
    prog_tempest = [
        (42, [54, 57, 61, 66]),  # F#m
        (40, [52, 56, 59, 64]),  # E
        (38, [50, 54, 57, 62]),  # D
        (37, [49, 53, 56, 61]),  # C#7
        (45, [57, 61, 64, 69]),  # A (dramatic sky split!)
        (38, [50, 54, 57, 62]),  # D
        (43, [55, 59, 62, 67]),  # G (Neapolitan!)
        (37, [49, 53, 56, 62]),  # C#7(b9)
    ]

    # Soaring Gothic-Tempest Violin & Shinobue theme (16-bar melodic sweep!)
    mel_tengu = [
        (0.0,  78, 2.0, 0.80), (2.0, 81, 1.0, 0.76), (3.0, 79, 1.0, 0.74),
        (4.0,  79, 2.5, 0.82), (6.5, 78, 1.5, 0.76),
        (8.0,  74, 2.0, 0.78), (10.0, 76, 1.0, 0.76), (11.0, 78, 1.0, 0.78),
        (12.0, 77, 3.5, 0.84),  # E#5 harmonic minor edge!
        (16.0, 83, 2.0, 0.84), (18.0, 81, 1.0, 0.80), (19.0, 79, 1.0, 0.78),
        (20.0, 78, 2.5, 0.82), (22.5, 74, 1.5, 0.76),
        (24.0, 76, 2.0, 0.80), (26.0, 74, 2.0, 0.78),
        (28.0, 73, 3.5, 0.84),
        # Second 8 bars: soaring upper octave sky-piercing climax!
        (32.0, 85, 2.0, 0.86), (34.0, 86, 1.0, 0.82), (35.0, 85, 1.0, 0.80),
        (36.0, 83, 2.5, 0.84), (38.5, 81, 1.5, 0.80),
        (40.0, 81, 2.0, 0.84), (42.0, 79, 1.0, 0.80), (43.0, 78, 1.0, 0.78),
        (44.0, 77, 3.5, 0.86),
        (48.0, 88, 2.0, 0.88), (50.0, 86, 1.0, 0.84), (51.0, 85, 1.0, 0.82),
        (52.0, 83, 2.0, 0.84), (54.0, 81, 2.0, 0.80),
        (56.0, 79, 2.0, 0.84), (58.0, 78, 2.0, 0.82),
        (60.0, 77, 3.5, 0.88),
    ]

    # Lightning thunder cracks & Storm Altar bell tolls
    for th_bar in (0, 8, 52, 60, 84, 108):
        mx.add_mono(synth_sub_boom(2.8, 110.0, 32.0, gain=0.80), th_bar * 4.0 * mx.beat_sec, reverb=0.55)
        mx.add_stereo(synth_bonsho_bell(freq_hz=92.50, dur_sec=9.5, gain=0.38), th_bar * 4.0 * mx.beat_sec, reverb=0.72)  # F#2 Storm Bell
        mx.play(bank, PRESETS["orch_cymbal"], th_bar * 4.0, 55, 2.0, vel=0.76, human_ms=3.0)

    for sw_bar in (7, 59, 83, 107):
        mx.play(bank, PRESETS["rev_cymbal"], sw_bar * 4.0 + 1.0, 60, 3.0, vel=0.72, human_ms=3.0)

    for bar in range(total_bars):
        b0 = bar * 4.0
        sec_intro = bar < 8
        sec_p1a = 8 <= bar < 32
        sec_p1b = 32 <= bar < 52
        sec_eye = 52 <= bar < 60      # Eye of the Storm (Phase II Transition!)
        sec_p2a = 60 <= bar < 84
        sec_p2b = 84 <= bar < 108
        sec_final = 108 <= bar < 116
        sec_loop = bar >= 116

        p2 = sec_p2a or sec_p2b or sec_final
        root, chord = prog_tempest[(bar - 60) % 8] if (p2 or sec_loop) else prog_storm[bar % 8]

        # 1. Swirling Baroque-Gothic Harpsichord & Koto 16th-note Tempest Arpeggios!
        #    (Pure Resident Evil Code: Veronica / Japanese Storm Lord elegance!)
        arp_seq = [chord[0], chord[1], chord[2], chord[3], chord[2], chord[1], chord[3], chord[2]]
        if not sec_eye:
            for si in range(8):
                n = arp_seq[si]
                v_h = 0.56 if (si % 2 == 0) else 0.44
                mx.play(bank, PRESETS["harpsichord"], b0 + si * 0.5, n + 12, 0.45, vel=v_h, human_ms=4.0)
                if p2 or sec_p1b or sec_loop:
                    mx.play(bank, PRESETS["koto"], b0 + si * 0.5, n + 12, 0.55, vel=v_h * 0.92, human_ms=5.0)
            # Extra sparkling 16th lightning arpeggio in Phase II!
            if p2:
                for step in range(16):
                    an = chord[step % 4] + 24
                    asig = synth_arp_pulse(an, 0.16 * mx.beat_sec, vel=0.44 if step % 4 == 0 else 0.30, cutoff_hz=3200.0)
                    mx.add_mono(asig, (b0 + step * 0.25) * mx.beat_sec, pan=-0.38 if step % 2 == 0 else 0.38, gain=0.48, reverb=0.28, delay=0.22)
        else:
            # Eye of the storm: sparse eerie harpsichord + ethereal choir suspense
            for si in (0, 2, 4, 6):
                mx.play(bank, PRESETS["harpsichord"], b0 + si * 0.5, chord[si // 2] + 12, 1.1, vel=0.46, human_ms=8.0)

        # 2. Raijin Thunder Drums (Rapid Taiko + Triplet/16th Timpani + Power Kit)
        if sec_intro:
            # Rapid thunder-drum summons building across 8 bars
            for tt in (0.0, 1.5, 2.5, 3.5):
                mx.play(bank, PRESETS["taiko"], b0 + tt, 42 if tt == 0 else 45, 0.4, vel=0.68, human_ms=4.0)
            if bar >= 4:
                for step in np.arange(0.0, 4.0, 0.5):
                    mx.play(bank, PRESETS["timpani"], b0 + float(step), root, 0.35, vel=0.45 + 0.08 * (bar - 4), human_ms=4.0)
        elif sec_eye:
            if bar < 56:
                mx.play(bank, PRESETS["timpani"], b0, root, 1.2, vel=0.66, human_ms=6.0)
                mx.add_stereo(synth_bowed_metal(185.0, 6.0, gain=0.18), b0 * mx.beat_sec, reverb=0.76)
            else:
                # Furious Raijin thunder-drum crescendo roll into Phase II Tempest!
                subdiv = 0.5 if bar < 58 else 0.25
                frac = (bar - 56) / 4.0
                for step in np.arange(0.0, 4.0, subdiv):
                    v = 0.44 + 0.52 * min(1.0, frac + step / 16.0)
                    mx.play(bank, PRESETS["taiko"], b0 + float(step), 42 if step % 1.0 == 0 else 46, 0.25, vel=v, human_ms=3.0)
                    mx.play(bank, PRESETS["orch_drums"], b0 + float(step), 38, 0.2, vel=v * 0.85, human_ms=3.0)
        else:
            # Fast 140 BPM airborne tempest groove (galloping double kick + Raijin taiko halo!)
            kicks = [0.0, 0.5, 1.5, 2.0, 3.0] if p2 else [0.0, 1.5, 2.0, 3.5]
            for kt in kicks:
                mx.play(bank, PRESETS["power_drums"], b0 + kt, 36, 0.3, vel=0.82 if kt in (0.0, 2.0) else 0.68, human_ms=3.0)
            for st in (1.0, 3.0):
                mx.play(bank, PRESETS["power_drums"], b0 + st, 38, 0.3, vel=0.80, human_ms=3.0)
                mx.play(bank, PRESETS["orch_drums"], b0 + st, 38, 0.25, vel=0.64, human_ms=3.0)
            # Swirling Raijin Taiko patterns
            for tt, tn in [(0.0, 40), (0.75, 44), (1.5, 42), (2.25, 46), (3.0, 40), (3.5, 44)]:
                if not p2 and tt in (0.75, 2.25):
                    continue
                mx.play(bank, PRESETS["taiko"], b0 + tt, tn, 0.38, vel=0.74 if tt in (0.0, 3.0) else 0.60, human_ms=4.0)
            # Fast hi-hat / ride hurricane shimmer
            for hh in np.arange(0.0, 4.0, 0.5):
                mx.play(bank, PRESETS["power_drums"], b0 + float(hh), 51 if p2 else 42, 0.22, vel=0.38 if hh % 1.0 == 0 else 0.26, human_ms=3.0)
            if bar % 8 == 0:
                mx.play(bank, PRESETS["orch_cymbal"], b0, 57, 1.8, vel=0.66, human_ms=3.0)
            if bar % 8 == 7:
                for fi, ft in enumerate([2.5, 2.75, 3.0, 3.25, 3.5, 3.75]):
                    mx.play(bank, PRESETS["timpani"], b0 + ft, root + (fi % 3) * 2, 0.3, vel=0.70 + fi * 0.04, human_ms=3.0)

        # 3. Driving Storm Bass + Tremolo Tempest Strings
        if not sec_eye:
            for st in (0.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5):
                if sec_intro and st % 1.0 != 0.0:
                    continue
                v = 0.84 if st % 1.0 == 0.0 else 0.62
                sig = synth_analog_bass_note(root - 12 if root > 41 else root, 0.40 * mx.beat_sec, vel=v, cutoff_hz=840.0 if p2 else 660.0, grit=0.40)
                mx.add_mono(sig, (b0 + st) * mx.beat_sec, pan=0.0, gain=0.84, reverb=0.10)
            mx.play_chord(bank, PRESETS["tremolo_str"], b0, [n + 12 for n in chord], 4.1, vel=0.58 if p2 else 0.48, strum_ms=10.0)
            if p2 or sec_p1b:
                for sb in (0.0, 1.0, 2.0, 3.0):
                    mx.play_chord(bank, PRESETS["strings"], b0 + sb, chord, 0.45, vel=0.62, strum_ms=4.0, human_ms=4.0)
        else:
            mx.play_chord(bank, PRESETS["tremolo_str"], b0, [66, 67, 73], 4.2, vel=0.50, strum_ms=18.0)

        # 4. Ethereal Storm Choir (Voice Oohs + Choir Aahs) & Brass
        if sec_intro or sec_p1b or sec_eye or p2:
            mx.play_chord(bank, PRESETS["choir_aahs"], b0, [chord[0] + 12, chord[2] + 12], 4.1, vel=0.62 if p2 else 0.48, strum_ms=16.0)
            if p2 or sec_eye:
                mx.play_chord(bank, PRESETS["voice_oohs"], b0, [chord[1] + 12, chord[3] + 12], 4.1, vel=0.52, strum_ms=20.0)
        if not sec_intro and not sec_eye:
            mx.play_chord(bank, PRESETS["french_horn"], b0, [root + 12, chord[1]], 1.8, vel=0.72 if p2 else 0.58, strum_ms=6.0)

    # Soaring Violin + Piercing Shinobue Tempest Melody
    for blk, full in [(12, False), (32, True), (60, True), (84, True)]:
        for bt, n, dur, v in mel_tengu:
            mx.play(bank, PRESETS["violin_solo"], blk * 4.0 + bt, n, dur, vel=v * (0.96 if full else 0.84), human_ms=6.0)
            if full:
                mx.play(bank, PRESETS["shinobue"], blk * 4.0 + bt, n, dur * 0.92, vel=v * 0.78, human_ms=7.0)
            if blk in (60, 84):
                mx.play(bank, PRESETS["brass_stab"], blk * 4.0 + bt, n - 12, dur * 0.85, vel=v * 0.70, human_ms=6.0)

    stereo = mx.mixdown(
        rt60=3.2,
        predelay_ms=24.0,
        reverb_brightness=0.60,
        reverb_return=0.84,
        delay_beats=0.5,
        delay_feedback=0.36,
        delay_lp_hz=3200.0,
        delay_return=0.40,
        chorus_rate=0.44,
        chorus_depth_ms=4.5,
        chorus_return=0.48,
        warmth=0.28,
        width=1.24,
        low_shelf_db=2.6,
        mid_dip_db=-1.6,
        high_shelf_db=1.0,
        target_rms_db=-13.0,
        seed=2001,
    )
    return export_audio(stereo, OUT_DIR / "06_yomi_no_daitengu_boss.mp3", title="Yomi no Daitengu (Boss Fight — Storm Lord)")


def main():
    bank = RolandBank()
    print(f"Roland Bank ready ({len(bank.instruments)} instruments). Rendering Batch 2...")
    results = []
    for name, fn in [
        ("03 Combat / Alley Contact & Horde", compose_combat_horde),
        ("05 Boss 1 / Kurogane no Oni", compose_boss_shogun),
        ("06 Boss 2 / Yomi no Daitengu", compose_boss_tengu),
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
