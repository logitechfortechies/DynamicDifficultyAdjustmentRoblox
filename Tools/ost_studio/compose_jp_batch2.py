"""
Japanese Traditional (Wagakki) x Resident Evil Survival-Horror Fusion — Batch 2 (Jo-Ha-Kyu Slow -> Fast!):
  03: Alley Contact & Horde (Horde Triggered Combat) — Slow 74 -> Fast 136 BPM, ~3:12
  05: Kurogane no Oni (Boss Fight 1 — Cursed Shogun) — Slow 72 -> Fast 142 BPM, ~3:14
  06: Yomi no Daitengu (Boss Fight 2 — Storm Lord)   — Slow 76 -> Fast 148 BPM, ~3:10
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
    export_audio,
    synth_analog_bass_note,
    synth_analog_pad_note,
    synth_arp_pulse,
    synth_bonsho_bell,
    synth_bowed_metal,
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
    synth_kane_bell,
    synth_koto_oshide,
    synth_kotsuzumi,
    synth_nohkan_hishigi,
    synth_orin_bowl,
    synth_otsuzumi,
    synth_shime_daiko,
    synth_sho_aitake,
)


# =============================================================================
# TRACK 03: ALLEY CONTACT & HORDE (HORDE TRIGGERED — SLOW 74 -> FAST 136 BPM!)
# =============================================================================
def compose_jp_horde(bank: RolandBank) -> dict:
    # 96 bars = 384 beats:
    #   Bars 0..7   (beats 0..32):   Jo — Horde Triggered! Slow 74 BPM -> 112 BPM accelerating Hyoshigi!
    #   Bars 8..43  (beats 32..176): Ha — Skirmish & Escalation (124 -> 132 BPM)
    #   Bars 44..59 (beats 176..240): Kyu I — Full Horde Peak (134 BPM)
    #   Bars 60..67 (beats 240..272): Ambush / Reload Slow-to-Fast Ramp (80 -> 122 BPM!)
    #   Bars 68..95 (beats 272..384): Kyu II — Final Horde Frenzy (136 BPM) -> smooth drop tail
    tmap = TempoMap([
        (0.0,    74.0),
        (16.0,   80.0),
        (32.0,  114.0),
        (32.1,  124.0),
        (176.0, 132.0),
        (240.0, 134.0),
        (240.2,  80.0),
        (256.0,  86.0),
        (272.0, 126.0),
        (272.1, 136.0),
        (384.0, 136.0),
    ])
    mx = DynamicMixer(tmap, total_beats=384.0, tail_sec=7.5, seed=1999)

    cycle_A = [
        (38, [50, 53, 57], [62, 62, 63, 62, 60, 62, 65, 63]),
        (38, [50, 53, 57], [62, 62, 63, 62, 67, 65, 63, 62]),
        (39, [51, 55, 58], [63, 63, 65, 63, 62, 63, 67, 65]),
        (38, [50, 53, 57], [62, 65, 63, 62, 60, 57, 60, 62]),
        (43, [55, 58, 62], [67, 67, 69, 67, 65, 63, 62, 63]),
        (39, [51, 55, 58], [63, 62, 63, 67, 65, 63, 62, 60]),
        (45, [52, 57, 61], [69, 67, 65, 63, 62, 61, 62, 64]),
        (45, [55, 58, 61], [69, 69, 70, 69, 67, 65, 64, 61]),
    ]
    cycle_H = [
        (38, [50, 57, 62, 65], [74, 74, 75, 74, 72, 74, 77, 75]),
        (41, [53, 57, 60, 65], [77, 75, 74, 72, 74, 75, 74, 72]),
        (46, [58, 62, 65, 70], [70, 70, 72, 70, 69, 70, 74, 72]),
        (45, [57, 61, 64, 69], [69, 70, 69, 67, 65, 64, 65, 69]),
        (43, [55, 58, 62, 67], [67, 69, 70, 74, 72, 70, 69, 67]),
        (39, [51, 55, 58, 63], [75, 74, 72, 70, 69, 67, 65, 63]),
        (40, [52, 56, 58, 64], [64, 67, 70, 74, 73, 70, 67, 64]),
        (45, [55, 58, 61, 67], [69, 67, 65, 64, 69, 70, 69, 64]),
    ]
    brass_motif = [
        (0.0,  62, 1.5, 0.74), (1.5, 63, 1.0, 0.70), (2.5, 62, 1.5, 0.68),
        (4.0,  65, 2.0, 0.74), (6.0, 63, 2.0, 0.70),
        (8.0,  67, 2.5, 0.78), (10.5, 65, 1.5, 0.72),
        (12.0, 62, 3.0, 0.72),
        (16.0, 70, 2.0, 0.78), (18.0, 69, 2.0, 0.74),
        (20.0, 67, 2.0, 0.76), (22.0, 65, 2.0, 0.72),
        (24.0, 64, 3.0, 0.78), (27.0, 63, 1.0, 0.74),
        (28.0, 61, 3.5, 0.80),
    ]
    shino_horde = [
        (0.0,  74, 1.5, 0.70), (1.5, 75, 0.5, 0.66), (2.0, 74, 1.0, 0.66), (3.0, 72, 1.0, 0.64),
        (4.0,  77, 2.0, 0.74), (6.0, 75, 1.0, 0.68), (7.0, 74, 1.0, 0.66),
        (8.0,  79, 2.5, 0.76), (10.5, 77, 1.5, 0.70),
        (12.0, 74, 3.0, 0.70),
        (16.0, 82, 2.0, 0.76), (18.0, 81, 1.0, 0.72), (19.0, 79, 1.0, 0.70),
        (20.0, 77, 2.0, 0.74), (22.0, 75, 2.0, 0.70),
        (24.0, 74, 1.5, 0.72), (25.5, 73, 2.5, 0.74), (28.0, 76, 3.0, 0.76),
    ]

    # Opening Horde-Triggered Omen: Bonsho + Orin + Sho Iwato + Hichiriki + Accelerating Hyoshigi Kizami!
    mx.add_stereo(synth_bonsho_bell(freq_hz=73.42, dur_sec=10.0, gain=0.42), 0.0, reverb=0.72)
    mx.add_stereo(synth_orin_bowl(freq_hz=587.33, dur_sec=8.0, vel=0.58), 0.3, reverb=0.76)
    mx.add_stereo(synth_sho_aitake(AITAKE["iwato_d"], dur_sec=mx.b2s(28.0), attack=1.6, release=2.4, gain=0.52, brightness=0.70), 0.2, reverb=0.60)
    mx.add_mono(synth_hichiriki_embai(62, mx.d2s(4.0, 4.0), glide_from_semitones=-2.0, vel=0.70), mx.b2s(4.0), pan=-0.20, reverb=0.62)
    mx.add_mono(synth_hichiriki_embai(63, mx.d2s(10.0, 4.5), glide_from_semitones=-1.5, vel=0.76), mx.b2s(10.0), pan=-0.18, reverb=0.62)
    add_hyoshigi_kizami(mx, mx.b2s(16.0), mx.d2s(16.0, 15.8), hits=19, vel_start=0.50, vel_end=0.98, pan=0.22, reverb=0.45)

    # Mid-track Ambush Slow-to-Fast Reset (bars 60..67 -> beat 272!)
    mx.add_stereo(synth_sho_aitake(AITAKE["iwato_d"], dur_sec=mx.d2s(240.0, 28.0), attack=1.2, release=2.0, gain=0.52, brightness=0.75), mx.b2s(240.0), reverb=0.64)
    mx.add_stereo(synth_kagura_suzu(dur_sec=3.0, shakes=7, vel=0.68, seed=303), mx.b2s(244.0), reverb=0.62)
    mx.add_mono(synth_nohkan_hishigi(75, mx.d2s(250.0, 4.5), vel=0.78, shriek=True), mx.b2s(250.0), pan=0.24, reverb=0.62)
    add_hyoshigi_kizami(mx, mx.b2s(256.0), mx.d2s(256.0, 15.8), hits=18, vel_start=0.52, vel_end=0.98, pan=-0.22, reverb=0.42)

    for b_bar in (0, 8, 24, 44, 60, 68):
        mx.add_mono(synth_sub_boom(2.6, 88.0, 28.0, gain=0.74), mx.b2s(b_bar * 4.0), reverb=0.42)
    for sw_bar in (7, 43, 67):
        mx.play(bank, PRESETS["rev_cymbal"], sw_bar * 4.0 + 1.0, 60, 3.0, vel=0.72, human_ms=3.0)

    for bar in range(96):
        b0 = bar * 4.0
        sec_jo = bar < 8
        sec_a = 8 <= bar < 24
        sec_b = 24 <= bar < 44
        sec_h1 = 44 <= bar < 60
        sec_amb = 60 <= bar < 68
        sec_h2 = 68 <= bar < 88
        sec_tail = bar >= 88

        horde = sec_h1 or sec_h2
        root, stab, sham_riff = cycle_H[bar % 8] if horde else cycle_A[bar % 8]

        if sec_jo or sec_amb:
            # Slow ominous Noh drums + Biwa sawari + rising Shime-daiko kizami!
            local_i = bar if sec_jo else (bar - 60)
            sb = synth_analog_bass_note(root, mx.d2s(b0, 1.8), vel=0.72, cutoff_hz=420.0 + local_i * 45.0, grit=0.28)
            mx.add_mono(sb, mx.b2s(b0), reverb=0.18)
            mx.add_mono(synth_kotsuzumi(base_hz=200.0 + local_i * 4.0, bend_ratio=1.30, vel=0.72), mx.b2s(b0 + 0.0), pan=-0.28, reverb=0.48)
            mx.add_mono(synth_otsuzumi(vel=0.70), mx.b2s(b0 + 2.5), pan=0.28, reverb=0.45)
            mx.add_mono(synth_biwa_sawari(50 if bar % 2 == 0 else 51, dur_sec=2.0, vel=0.80, sawari_amt=0.82), mx.b2s(b0 + 1.5), pan=-0.30, reverb=0.48)
            mx.play_chord(bank, PRESETS["tremolo_str"], b0, [62, 63, 68], 4.2, vel=0.44 + local_i * 0.03, strum_ms=16.0)
            if local_i >= 4:
                step_sz = 0.5 if local_i < 6 else 0.25
                for st in np.arange(0.0, 4.0, step_sz):
                    frac = ((local_i - 4) * 4.0 + st) / 16.0
                    v = 0.38 + 0.56 * min(1.0, frac)
                    mx.add_mono(synth_shime_daiko(rim=(st % 0.5 != 0), vel=v), mx.b2s(b0 + float(st)), pan=0.18, reverb=0.30)
                    mx.play(bank, PRESETS["orch_drums"], b0 + float(st), 38, 0.2, vel=v * 0.80, human_ms=2.0)
                mx.play(bank, PRESETS["taiko"], b0, 36, 0.6, vel=0.78, human_ms=3.0)
            if local_i == 0 and sec_amb:
                mx.add_stereo(synth_bowed_metal(146.83, 7.0, gain=0.18), mx.b2s(b0), reverb=0.76)
            continue

        # Fast Japanese Taiko + Shime-daiko Kizami + Kane + RE Action Combat Groove!
        bass_pat = [0, 0, 12, 0, 0, 0, 12, 7] if not horde else [0, 12, 0, 0, 12, 0, 7, 12]
        for s_idx, off in enumerate(bass_pat):
            vel = 0.86 if s_idx in (0, 3, 6) else 0.64
            sig = synth_analog_bass_note(root + off, mx.d2s(b0 + s_idx * 0.5, 0.44), vel=vel, cutoff_hz=920.0 if horde else 740.0, grit=0.46 if horde else 0.36)
            mx.add_mono(sig, mx.b2s(b0 + s_idx * 0.5), pan=0.0, gain=0.92, reverb=0.08)

        # Authentic Shime-daiko Kizami rhythm (don-ka-ka-don-ka!)
        shime_pat = [(0.0, False, 0.82), (0.5, True, 0.56), (0.75, True, 0.50), (1.0, False, 0.76),
                     (1.5, True, 0.58), (2.0, False, 0.80), (2.5, True, 0.60), (3.0, False, 0.82), (3.5, True, 0.64)]
        if horde:
            shime_pat.extend([(1.75, False, 0.68), (2.75, False, 0.72), (3.75, False, 0.80)])
        for kt, is_rim, kv in shime_pat:
            mx.add_mono(synth_shime_daiko(rim=is_rim, vel=kv), mx.b2s(b0 + kt), pan=0.22 if is_rim else -0.18, reverb=0.26)

        # O-daiko + RE Power Kick & Military Snare
        kicks = [0.0, 1.5, 2.5] if not horde else [0.0, 0.75, 1.5, 2.5, 3.25]
        for kt in kicks:
            mx.play(bank, PRESETS["power_drums"], b0 + kt, 36, 0.32, vel=0.82 if kt == 0.0 else 0.68, human_ms=3.0)
            mx.play(bank, PRESETS["taiko"], b0 + kt, 36 if kt == 0 else 40, 0.45, vel=0.80 if horde else 0.68, human_ms=3.0)
        for st in (1.0, 3.0):
            mx.play(bank, PRESETS["power_drums"], b0 + st, 38, 0.32, vel=0.80, human_ms=3.0)
            mx.play(bank, PRESETS["orch_drums"], b0 + st, 38, 0.28, vel=0.64, human_ms=3.0)

        # Piercing Atarigane / Kane Festival-Battle Bell in Horde Peaks!
        if horde:
            for kb, acc in [(0.0, True), (0.5, False), (1.0, False), (1.5, True), (2.0, True), (2.5, False), (3.0, False), (3.5, True)]:
                mx.add_mono(synth_kane_bell(accent=acc, vel=0.64 if acc else 0.44), mx.b2s(b0 + kb), pan=-0.34, reverb=0.30)

        if bar % 8 == 0:
            mx.play(bank, PRESETS["power_cymbal"], b0, 49, 1.5, vel=0.68, human_ms=3.0)
        if bar % 4 == 3:
            for fi, (ft, fn) in enumerate([(2.5, 45), (3.0, 42), (3.25, 40), (3.5, 38), (3.75, 36)]):
                mx.play(bank, PRESETS["taiko"], b0 + ft, fn, 0.35, vel=0.70 + fi * 0.04, human_ms=3.0)

        # Blazing Tsugaru Shamisen + Biwa Sawari accents + Slashing RE Horror Strings!
        for si, sn in enumerate(sham_riff):
            if sec_a and si in (3, 7):
                continue
            mx.play(bank, PRESETS["shamisen"], b0 + si * 0.5, sn, 0.40, vel=0.76 if si in (0, 2, 5) else 0.60, human_ms=4.0)
        if bar % 2 == 0:
            mx.add_mono(synth_biwa_sawari(root + 12, dur_sec=1.2, vel=0.70, sawari_amt=0.72), mx.b2s(b0), pan=-0.26, reverb=0.34)

        for sbt in ([0.0, 1.5, 2.5] if not horde else [0.0, 0.75, 1.5, 2.5, 3.25]):
            mx.play_chord(bank, PRESETS["strings"], b0 + sbt, stab, 0.36, vel=0.64 if horde else 0.54, strum_ms=4.0, human_ms=3.0)
        if horde or sec_b:
            mx.play_chord(bank, PRESETS["tremolo_str"], b0, [n + 12 for n in stab[:3]], 4.1, vel=0.48 if horde else 0.38, strum_ms=10.0)
        if horde:
            arp_notes = [stab[0] + 12, stab[1] + 12, stab[2] + 12, stab[0] + 24]
            for step in range(16):
                asig = synth_arp_pulse(arp_notes[step % 4], mx.d2s(b0 + step * 0.25, 0.20), vel=0.52 if step % 4 == 0 else 0.36, cutoff_hz=2600.0)
                mx.add_mono(asig, mx.b2s(b0 + step * 0.25), pan=-0.32 if step % 2 == 0 else 0.32, gain=0.52, reverb=0.20, delay=0.18)
            if bar % 4 == 2:
                mx.add_mono(synth_nohkan_hishigi(86, mx.d2s(b0 + 2.0, 2.2), vel=0.66, shriek=True), mx.b2s(b0 + 2.0), pan=0.22, reverb=0.55)

    for blk in (24, 32, 44, 52, 68, 76):
        is_pk = blk in (44, 52, 68, 76)
        for bt, n, dur, v in brass_motif:
            mx.play(bank, PRESETS["french_horn"], blk * 4.0 + bt, n, dur, vel=v * (0.94 if is_pk else 0.78), human_ms=5.0)
            if is_pk:
                mx.play(bank, PRESETS["brass_stab"], blk * 4.0 + bt, n - 12, dur * 0.8, vel=v * 0.76, human_ms=4.0)

    for blk in (44, 52, 68, 76):
        for bt, n, dur, v in shino_horde:
            mx.play(bank, PRESETS["shinobue"], blk * 4.0 + bt, n, dur, vel=v, human_ms=6.0)
            if bt in (0.0, 8.0, 16.0, 24.0):
                mx.add_mono(synth_hichiriki_embai(n - 12, mx.d2s(blk * 4.0 + bt, dur), glide_from_semitones=-1.5, vel=0.62), mx.b2s(blk * 4.0 + bt), pan=-0.22, reverb=0.45)

    stereo = mx.mixdown(
        rt60=2.4, predelay_ms=18.0, reverb_brightness=0.56, reverb_return=0.72,
        delay_beats=0.5, delay_feedback=0.34, delay_lp_hz=2600.0, delay_return=0.38,
        chorus_rate=0.44, chorus_depth_ms=3.8, chorus_return=0.42,
        warmth=0.30, width=1.18, low_shelf_db=2.8, mid_dip_db=-1.6, high_shelf_db=0.8,
        target_rms_db=-13.0, seed=1999,
    )
    return export_audio(stereo, OUT_DIR / "03_alley_contact_horde_combat.mp3", title="Alley Contact & Horde (Japanese x RE Slow-to-Fast Combat)")


# =============================================================================
# TRACK 05: KUROGANE NO ONI (BOSS 1 — SLOW 72 NOH RITUAL -> 142 BPM WAR FURY)
# =============================================================================
def compose_jp_boss_shogun(bank: RolandBank) -> dict:
    # 104 bars = 416 beats (~3m 14s):
    #   Bars 0..7   (beats 0..32):   Jo — Shogun Awakes! Slow 72 -> 110 BPM Noh ritual + Hyoshigi!
    #   Bars 8..43  (beats 32..176): Phase I — Odachi Duel (134 BPM)
    #   Bars 44..51 (beats 176..208): Phase II Transition ("KEGARE UNLEASHED!", 78 -> 124 BPM!)
    #   Bars 52..103 (beats 208..416): Phase II — Kegare Unleashed (140 -> 142 BPM!)
    tmap = TempoMap([
        (0.0,    72.0),
        (16.0,   78.0),
        (32.0,  112.0),
        (32.1,  134.0),
        (176.0, 134.0),
        (176.2,  78.0),
        (192.0,  86.0),
        (208.0, 128.0),
        (208.1, 140.0),
        (360.0, 142.0),
        (416.0, 142.0),
    ])
    mx = DynamicMixer(tmap, total_beats=416.0, tail_sec=8.5, seed=2000)

    prog_P1 = [
        (36, [48, 55, 60, 63]), (37, [49, 55, 61, 64]), (36, [48, 55, 60, 63]), (35, [47, 53, 59, 62]),
        (44, [56, 60, 63, 68]), (41, [53, 56, 60, 65]), (38, [50, 56, 59, 62]), (43, [55, 59, 62, 67]),
    ]
    prog_P2 = [
        (36, [48, 55, 60, 63]), (44, [56, 60, 63, 68]), (41, [53, 56, 60, 65]), (43, [55, 59, 62, 65]),
        (39, [51, 55, 58, 63]), (41, [53, 56, 60, 65]), (37, [49, 53, 56, 61]), (43, [55, 59, 62, 68]),
    ]
    theme_shogun = [
        (0.0,  60, 2.5, 0.82), (2.5, 63, 1.5, 0.78),
        (4.0,  61, 3.0, 0.84), (7.0, 60, 1.0, 0.76),
        (8.0,  67, 2.5, 0.86), (10.5, 68, 1.5, 0.82),
        (12.0, 67, 2.0, 0.84), (14.0, 65, 1.0, 0.78), (15.0, 63, 1.0, 0.76),
        (16.0, 68, 3.0, 0.86), (19.0, 67, 1.0, 0.80),
        (20.0, 65, 2.5, 0.82), (22.5, 63, 1.5, 0.78),
        (24.0, 62, 3.0, 0.84), (27.0, 63, 1.0, 0.80),
        (28.0, 67, 3.5, 0.88),
        (32.0, 72, 2.5, 0.88), (34.5, 75, 1.5, 0.84),
        (36.0, 73, 2.5, 0.86), (38.5, 72, 1.5, 0.82),
        (40.0, 79, 2.5, 0.90), (42.5, 80, 1.5, 0.86),
        (44.0, 79, 2.0, 0.88), (46.0, 77, 1.0, 0.82), (47.0, 75, 1.0, 0.80),
        (48.0, 77, 2.5, 0.88), (50.5, 75, 1.5, 0.84),
        (52.0, 74, 2.5, 0.86), (54.5, 72, 1.5, 0.82),
        (56.0, 73, 2.0, 0.86), (58.0, 72, 2.0, 0.84),
        (60.0, 71, 3.5, 0.90),
    ]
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

    # Massive Bonsho Temple Gong + Sub-Boom + Sho Shogun Omen + Accelerating Hyoshigi into Phase I & II!
    for g_bar in (0, 8, 44, 52, 76, 92):
        mx.add_stereo(synth_bonsho_bell(freq_hz=65.41, dur_sec=11.0, gain=0.48), mx.b2s(g_bar * 4.0), reverb=0.72)
        mx.add_mono(synth_sub_boom(3.0, 92.0, 28.0, gain=0.78), mx.b2s(g_bar * 4.0), reverb=0.45)
        mx.play(bank, PRESETS["power_cymbal"], g_bar * 4.0, 52, 2.0, vel=0.78, human_ms=3.0)

    mx.add_stereo(synth_sho_aitake(AITAKE["shogun_c"], dur_sec=mx.b2s(30.0), attack=1.6, release=2.4, gain=0.56, brightness=0.72), 0.2, reverb=0.65)
    mx.add_mono(synth_hichiriki_embai(60, mx.d2s(4.0, 4.5), glide_from_semitones=-2.5, vel=0.76), mx.b2s(4.0), pan=-0.18, reverb=0.62)
    mx.add_mono(synth_hichiriki_embai(61, mx.d2s(10.0, 4.5), glide_from_semitones=-2.0, vel=0.80), mx.b2s(10.0), pan=-0.16, reverb=0.62)
    add_hyoshigi_kizami(mx, mx.b2s(16.0), mx.d2s(16.0, 15.8), hits=19, vel_start=0.55, vel_end=0.98, pan=0.22, reverb=0.46)

    # Phase II Transition ("KEGARE UNLEASHED!", bars 44..51): Orin + Sho + Nohkan shriek + Hyoshigi Kizami!
    mx.add_stereo(synth_orin_bowl(freq_hz=523.25, dur_sec=9.0, vel=0.72), mx.b2s(176.0), reverb=0.78)
    mx.add_stereo(synth_sho_aitake(AITAKE["shogun_c"], dur_sec=mx.d2s(176.0, 30.0), attack=1.2, release=2.2, gain=0.58, brightness=0.82), mx.b2s(176.0), reverb=0.66)
    mx.add_mono(synth_nohkan_hishigi(84, mx.d2s(182.0, 4.5), vel=0.86, shriek=True), mx.b2s(182.0), pan=0.22, reverb=0.66)
    mx.add_stereo(synth_bowed_metal(130.81, 7.0, gain=0.22), mx.b2s(176.0), reverb=0.76)
    add_hyoshigi_kizami(mx, mx.b2s(192.0), mx.d2s(192.0, 15.8), hits=20, vel_start=0.56, vel_end=0.98, pan=-0.22, reverb=0.44)

    for sw_bar in (7, 51, 75):
        mx.play(bank, PRESETS["rev_cymbal"], sw_bar * 4.0 + 1.0, 60, 3.0, vel=0.74, human_ms=3.0)

    for bar in range(104):
        b0 = bar * 4.0
        sec_jo = bar < 8
        sec_p1a = 8 <= bar < 28
        sec_p1b = 28 <= bar < 44
        sec_trans = 44 <= bar < 52
        sec_p2a = 52 <= bar < 76
        sec_p2b = 76 <= bar < 96
        sec_tail = bar >= 96

        p2 = sec_p2a or sec_p2b
        root, chord = prog_P2[(bar - 52) % 8] if (p2 or sec_tail) else prog_P1[bar % 8]

        if bar % 2 == 0:
            pad = synth_analog_pad_note(root, mx.d2s(b0, 8.0), attack=0.6, release=1.4, cutoff_hz=620.0 if p2 else 480.0, gain=0.20)
            mx.add_stereo(pad, mx.b2s(b0), reverb=0.35)
        if sec_jo or sec_trans or sec_p1b or p2:
            mx.play_chord(bank, PRESETS["church_organ"], b0, [root, root + 12, chord[1], chord[2]], 4.0, vel=0.48 if p2 else 0.40, strum_ms=8.0)

        if sec_jo or sec_trans:
            local_i = bar if sec_jo else (bar - 44)
            # Slow dramatic Noh Samurai stance: Kotsuzumi + Otsuzumi + heavy Biwa Sawari + Gothic Choir!
            mx.add_mono(synth_kotsuzumi(base_hz=195.0, bend_ratio=1.32, vel=0.82), mx.b2s(b0 + 0.0), pan=-0.26, reverb=0.52)
            mx.add_mono(synth_otsuzumi(vel=0.80), mx.b2s(b0 + 2.0), pan=0.28, reverb=0.50)
            mx.add_mono(synth_biwa_sawari(36 if bar % 2 == 0 else 37, dur_sec=2.6, vel=0.88, sawari_amt=0.88), mx.b2s(b0 + 1.0), pan=-0.28, reverb=0.52)
            mx.play_chord(bank, PRESETS["choir_aahs"], b0, [60, 61, 67], 4.2, vel=0.56, strum_ms=16.0)
            mx.play_chord(bank, PRESETS["tremolo_str"], b0, [60, 61, 67, 72], 4.2, vel=0.54, strum_ms=14.0)
            if local_i >= 4:
                subdiv = 0.5 if local_i < 6 else 0.25
                for step in np.arange(0.0, 4.0, subdiv):
                    v = 0.42 + 0.54 * min(1.0, ((local_i - 4) * 4.0 + step) / 16.0)
                    mx.add_mono(synth_shime_daiko(rim=(step % 0.5 != 0), vel=v), mx.b2s(b0 + float(step)), pan=0.18, reverb=0.30)
                    mx.play(bank, PRESETS["timpani"], b0 + float(step), 36 if step % 1.0 == 0 else 43, 0.3, vel=v * 0.85, human_ms=3.0)
                    if step % 1.0 == 0.0:
                        mx.play(bank, PRESETS["taiko"], b0 + float(step), 36, 0.5, vel=v, human_ms=3.0)
            continue

        # Fast War Duel & Kegare Unleashed!
        for st in (0.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5):
            if not p2 and st in (1.5, 3.5):
                continue
            sig = synth_analog_bass_note(root, mx.d2s(b0 + st, 0.42), vel=0.88 if st % 1.0 == 0 else 0.68, cutoff_hz=780.0 if p2 else 620.0, grit=0.45)
            mx.add_mono(sig, mx.b2s(b0 + st), pan=0.0, gain=0.86, reverb=0.08)

        # Thunderous O-daiko + Shime-daiko Kizami + Timpani + Orchestra Snare!
        for tt in ([0.0, 0.75, 1.5, 2.0, 3.0, 3.5] if not p2 else [0.0, 0.5, 0.75, 1.5, 2.0, 2.5, 3.0, 3.5]):
            mx.play(bank, PRESETS["taiko"], b0 + tt, 36 if tt in (0.0, 2.0) else 40, 0.45, vel=0.88 if tt in (0.0, 2.0) else 0.70, human_ms=3.0)
        for kt, is_rim, kv in [(0.0, False, 0.80), (0.5, True, 0.56), (1.0, False, 0.76), (1.5, True, 0.58),
                               (2.0, False, 0.80), (2.5, True, 0.60), (3.0, False, 0.82), (3.5, True, 0.64)]:
            mx.add_mono(synth_shime_daiko(rim=is_rim, vel=kv), mx.b2s(b0 + kt), pan=0.22 if is_rim else -0.18, reverb=0.26)
        for kt in ((0.0, 1.5, 2.0, 3.5) if p2 else (0.0, 2.0, 3.5)):
            mx.play(bank, PRESETS["power_drums"], b0 + kt, 36, 0.32, vel=0.82, human_ms=3.0)
            mx.play(bank, PRESETS["timpani"], b0 + kt, root, 0.5, vel=0.72, human_ms=3.0)
        for st in ((1.0, 2.5, 3.0, 3.75) if p2 else (1.0, 3.0)):
            mx.play(bank, PRESETS["orch_drums"], b0 + st, 38, 0.26, vel=0.80 if st in (1.0, 3.0) else 0.56, human_ms=3.0)

        # Piercing Atarigane / Kane Battle Gong in Phase II!
        if p2:
            for kb, acc in [(0.0, True), (0.5, False), (1.0, False), (1.5, True), (2.0, True), (2.5, False), (3.0, False), (3.5, True)]:
                mx.add_mono(synth_kane_bell(accent=acc, vel=0.64 if acc else 0.44), mx.b2s(b0 + kb), pan=-0.34, reverb=0.30)
            if bar % 8 == 4:
                mx.add_mono(synth_nohkan_hishigi(84, mx.d2s(b0 + 2.0, 2.0), vel=0.72, shriek=True), mx.b2s(b0 + 2.0), pan=0.22, reverb=0.58)

        if bar % 8 == 0 or (p2 and bar % 4 == 0):
            mx.play(bank, PRESETS["orch_cymbal"], b0, 55, 1.8, vel=0.68 if p2 else 0.56, human_ms=3.0)

        # Blazing Tsugaru Shamisen + Biwa Sawari + Slashing Horror Strings + Gothic Choir!
        for sb in ([0.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5] if p2 else [0.0, 1.0, 1.5, 2.0, 3.0, 3.5]):
            mx.play_chord(bank, PRESETS["strings"], b0 + sb, [n + 12 for n in chord[:3]], 0.35, vel=0.64 if p2 else 0.56, strum_ms=4.0)
        mx.play_chord(bank, PRESETS["tremolo_str"], b0, [n + 12 for n in chord], 4.1, vel=0.56 if p2 else 0.44, strum_ms=10.0)
        if sec_p1b or p2:
            mx.play_chord(bank, PRESETS["choir_aahs"], b0, [chord[0], chord[2], chord[3]], 4.1, vel=0.68 if p2 else 0.56, strum_ms=16.0)

        in_sen = [60, 61, 63, 65, 67, 68, 71, 72]
        base_i = (bar * 2) % 4
        riff = [chord[2], chord[2], chord[2] + 1, chord[2], chord[1], chord[2], chord[3], chord[2]] if not p2 else [
            chord[2] + 12, chord[2] + 12, in_sen[(base_i + 1) % 8] + 12, chord[2] + 12,
            chord[1] + 12, chord[2] + 12, chord[3] + 12, chord[1] + 12,
        ]
        for si, sn in enumerate(riff):
            mx.play(bank, PRESETS["shamisen"], b0 + si * 0.5, sn, 0.40, vel=0.78 if si in (0, 2, 6) else 0.62, human_ms=4.0)
        if bar % 2 == 0:
            mx.add_mono(synth_biwa_sawari(chord[0], dur_sec=1.3, vel=0.74, sawari_amt=0.76), mx.b2s(b0), pan=-0.28, reverb=0.38)
        mx.play_chord(bank, PRESETS["trombone"], b0, [root + 12, root + 19], 1.8, vel=0.74 if p2 else 0.62, strum_ms=6.0)

    for blk, is_climax in [(12, False), (28, False), (52, True), (76, True)]:
        for bt, n, dur, v in theme_shogun:
            mx.play(bank, PRESETS["french_horn"], blk * 4.0 + bt, n, dur, vel=v * (1.0 if is_climax else 0.86), human_ms=5.0)
            if is_climax:
                mx.play(bank, PRESETS["brass_stab"], blk * 4.0 + bt, n, dur * 0.9, vel=v * 0.80, human_ms=5.0)
                mx.play(bank, PRESETS["violin_solo"], blk * 4.0 + bt, n + 12, dur, vel=v * 0.68, human_ms=6.0)
            if bt in (0.0, 16.0, 32.0, 48.0):
                mx.add_mono(synth_hichiriki_embai(n, mx.d2s(blk * 4.0 + bt, dur), glide_from_semitones=-2.0, vel=0.68), mx.b2s(blk * 4.0 + bt), pan=-0.20, reverb=0.48)

    for blk in (32, 60, 84):
        for bt, n, dur, v in shino_p2:
            mx.play(bank, PRESETS["shinobue"], blk * 4.0 + bt, n, dur, vel=v, human_ms=5.0)

    stereo = mx.mixdown(
        rt60=3.1, predelay_ms=22.0, reverb_brightness=0.56, reverb_return=0.80,
        delay_beats=0.5, delay_feedback=0.32, delay_lp_hz=2800.0, delay_return=0.34,
        chorus_rate=0.40, chorus_depth_ms=4.2, chorus_return=0.44,
        warmth=0.32, width=1.22, low_shelf_db=3.0, mid_dip_db=-1.8, high_shelf_db=0.8,
        target_rms_db=-12.8, seed=2000,
    )
    return export_audio(stereo, OUT_DIR / "05_kurogane_no_oni_boss.mp3", title="Kurogane no Oni (Japanese Noh x RE Cursed Shogun Boss)")


# =============================================================================
# TRACK 06: YOMI NO DAITENGU (BOSS 2 — SLOW 76 STORM ALTAR -> 148 BPM TEMPEST)
# =============================================================================
def compose_jp_boss_tengu(bank: RolandBank) -> dict:
    # 108 bars = 432 beats (~3m 10s):
    #   Bars 0..7   (beats 0..32):   Jo — Ring Storm Bell! Slow 76 -> 114 BPM Kagura-suzu + Sho + Nohkan!
    #   Bars 8..45  (beats 32..184): Phase I — Storm Dash-Slash (142 BPM)
    #   Bars 46..53 (beats 184..216): Eye of the Storm Transition (80 -> 130 BPM!)
    #   Bars 54..107 (beats 216..432): Phase II — Tempest of Yomi (146 -> 148 BPM!)
    tmap = TempoMap([
        (0.0,    76.0),
        (16.0,   82.0),
        (32.0,  116.0),
        (32.1,  142.0),
        (184.0, 142.0),
        (184.2,  80.0),
        (200.0,  88.0),
        (216.0, 132.0),
        (216.1, 146.0),
        (360.0, 148.0),
        (432.0, 148.0),
    ])
    mx = DynamicMixer(tmap, total_beats=432.0, tail_sec=8.5, seed=2001)

    mx.add_stereo(synth_rain_bed(mx.loop_sec, gain=0.030, dark=True, seed=606), 0.0, reverb=0.25)

    prog_storm = [
        (42, [54, 57, 61, 66]), (43, [55, 59, 62, 67]), (38, [50, 54, 57, 62]), (37, [49, 53, 56, 61]),
        (35, [47, 50, 54, 59]), (43, [55, 59, 62, 66]), (37, [49, 54, 56, 61]), (37, [49, 53, 56, 59]),
    ]
    prog_tempest = [
        (42, [54, 57, 61, 66]), (40, [52, 56, 59, 64]), (38, [50, 54, 57, 62]), (37, [49, 53, 56, 61]),
        (45, [57, 61, 64, 69]), (38, [50, 54, 57, 62]), (43, [55, 59, 62, 67]), (37, [49, 53, 56, 62]),
    ]
    mel_tengu = [
        (0.0,  78, 2.0, 0.80), (2.0, 81, 1.0, 0.76), (3.0, 79, 1.0, 0.74),
        (4.0,  79, 2.5, 0.82), (6.5, 78, 1.5, 0.76),
        (8.0,  74, 2.0, 0.78), (10.0, 76, 1.0, 0.76), (11.0, 78, 1.0, 0.78),
        (12.0, 77, 3.5, 0.84),
        (16.0, 83, 2.0, 0.84), (18.0, 81, 1.0, 0.80), (19.0, 79, 1.0, 0.78),
        (20.0, 78, 2.5, 0.82), (22.5, 74, 1.5, 0.76),
        (24.0, 76, 2.0, 0.80), (26.0, 74, 2.0, 0.78),
        (28.0, 73, 3.5, 0.84),
        (32.0, 85, 2.0, 0.86), (34.0, 86, 1.0, 0.82), (35.0, 85, 1.0, 0.80),
        (36.0, 83, 2.5, 0.84), (38.5, 81, 1.5, 0.80),
        (40.0, 81, 2.0, 0.84), (42.0, 79, 1.0, 0.80), (43.0, 78, 1.0, 0.78),
        (44.0, 77, 3.5, 0.86),
        (48.0, 88, 2.0, 0.88), (50.0, 86, 1.0, 0.84), (51.0, 85, 1.0, 0.82),
        (52.0, 83, 2.0, 0.84), (54.0, 81, 2.0, 0.80),
        (56.0, 79, 2.0, 0.84), (58.0, 78, 2.0, 0.82),
        (60.0, 77, 3.5, 0.88),
    ]

    # Storm Altar Bells (Bonsho + Kagura-suzu + Sho Tempest + Nohkan + Accelerating Hyoshigi!)
    for th_bar in (0, 8, 46, 54, 78, 96):
        mx.add_mono(synth_sub_boom(2.8, 110.0, 32.0, gain=0.80), mx.b2s(th_bar * 4.0), reverb=0.55)
        mx.add_stereo(synth_bonsho_bell(freq_hz=92.50, dur_sec=9.5, gain=0.40), mx.b2s(th_bar * 4.0), reverb=0.72)
        mx.play(bank, PRESETS["orch_cymbal"], th_bar * 4.0, 55, 2.0, vel=0.76, human_ms=3.0)

    mx.add_stereo(synth_kagura_suzu(dur_sec=3.0, shakes=8, vel=0.76, seed=611), 0.1, reverb=0.68)
    mx.add_stereo(synth_sho_aitake(AITAKE["tengu_fs"], dur_sec=mx.b2s(30.0), attack=1.4, release=2.2, gain=0.56, brightness=0.80), 0.2, reverb=0.66)
    mx.add_mono(synth_nohkan_hishigi(78, mx.d2s(4.0, 4.5), vel=0.74, shriek=False), mx.b2s(4.0), pan=0.22, reverb=0.68)
    mx.add_mono(synth_nohkan_hishigi(85, mx.d2s(10.0, 4.5), vel=0.84, shriek=True), mx.b2s(10.0), pan=0.20, reverb=0.66)
    add_hyoshigi_kizami(mx, mx.b2s(16.0), mx.d2s(16.0, 15.8), hits=19, vel_start=0.52, vel_end=0.98, pan=0.24, reverb=0.45)

    # Eye of the Storm Transition (bars 46..53 -> beat 216!)
    mx.add_stereo(synth_orin_bowl(freq_hz=739.99, dur_sec=9.0, vel=0.72), mx.b2s(184.0), reverb=0.78)
    mx.add_stereo(synth_kagura_suzu(dur_sec=3.2, shakes=8, vel=0.76, seed=612), mx.b2s(188.0), reverb=0.66)
    mx.add_stereo(synth_sho_aitake(AITAKE["tengu_fs"], dur_sec=mx.d2s(184.0, 30.0), attack=1.2, release=2.2, gain=0.58, brightness=0.85), mx.b2s(184.0), reverb=0.66)
    mx.add_stereo(synth_bowed_metal(185.0, 6.5, gain=0.20), mx.b2s(184.0), reverb=0.76)
    add_hyoshigi_kizami(mx, mx.b2s(200.0), mx.d2s(200.0, 15.8), hits=20, vel_start=0.55, vel_end=0.98, pan=-0.24, reverb=0.44)

    for sw_bar in (7, 53, 77):
        mx.play(bank, PRESETS["rev_cymbal"], sw_bar * 4.0 + 1.0, 60, 3.0, vel=0.74, human_ms=3.0)

    for bar in range(108):
        b0 = bar * 4.0
        sec_jo = bar < 8
        sec_p1a = 8 <= bar < 28
        sec_p1b = 28 <= bar < 46
        sec_eye = 46 <= bar < 54
        sec_p2a = 54 <= bar < 78
        sec_p2b = 78 <= bar < 100
        sec_tail = bar >= 100

        p2 = sec_p2a or sec_p2b
        root, chord = prog_tempest[(bar - 54) % 8] if (p2 or sec_tail) else prog_storm[bar % 8]

        if sec_jo or sec_eye:
            local_i = bar if sec_jo else (bar - 46)
            mx.add_mono(synth_kotsuzumi(base_hz=215.0, bend_ratio=1.34, vel=0.78), mx.b2s(b0), pan=-0.26, reverb=0.52)
            mx.add_mono(synth_otsuzumi(vel=0.76), mx.b2s(b0 + 2.5), pan=0.26, reverb=0.50)
            mx.add_mono(synth_biwa_sawari(42 if bar % 2 == 0 else 43, dur_sec=2.2, vel=0.80, sawari_amt=0.82), mx.b2s(b0 + 1.5), pan=-0.28, reverb=0.50)
            for si in (0, 2, 4, 6):
                mx.play(bank, PRESETS["harpsichord"], b0 + si * 0.5, chord[si // 2] + 12, 1.0, vel=0.46, human_ms=7.0)
                mx.play(bank, PRESETS["koto"], b0 + si * 0.5, chord[si // 2] + 12, 1.1, vel=0.48, human_ms=8.0)
            mx.play_chord(bank, PRESETS["tremolo_str"], b0, [66, 67, 73], 4.2, vel=0.50, strum_ms=16.0)
            mx.play_chord(bank, PRESETS["voice_oohs"], b0, [66, 73], 4.2, vel=0.50, strum_ms=18.0)
            if local_i >= 4:
                subdiv = 0.5 if local_i < 6 else 0.25
                for step in np.arange(0.0, 4.0, subdiv):
                    v = 0.44 + 0.52 * min(1.0, ((local_i - 4) * 4.0 + step) / 16.0)
                    mx.add_mono(synth_shime_daiko(rim=(step % 0.5 != 0), vel=v), mx.b2s(b0 + float(step)), pan=0.20, reverb=0.30)
                    mx.play(bank, PRESETS["taiko"], b0 + float(step), 42 if step % 1.0 == 0 else 46, 0.25, vel=v * 0.90, human_ms=3.0)
            continue

        # Fast Raijin Tempest: Baroque Harpsichord x 13-String Koto 16ths x Thunder Drums!
        arp_seq = [chord[0], chord[1], chord[2], chord[3], chord[2], chord[1], chord[3], chord[2]]
        for si in range(8):
            mx.play(bank, PRESETS["harpsichord"], b0 + si * 0.5, arp_seq[si] + 12, 0.45, vel=0.54 if si % 2 == 0 else 0.42, human_ms=4.0)
            mx.play(bank, PRESETS["koto"], b0 + si * 0.5, arp_seq[si] + 12, 0.55, vel=0.58 if si % 2 == 0 else 0.44, human_ms=4.0)
        if p2:
            for step in range(16):
                asig = synth_arp_pulse(chord[step % 4] + 24, mx.d2s(b0 + step * 0.25, 0.16), vel=0.44 if step % 4 == 0 else 0.30, cutoff_hz=3200.0)
                mx.add_mono(asig, mx.b2s(b0 + step * 0.25), pan=-0.38 if step % 2 == 0 else 0.38, gain=0.46, reverb=0.26, delay=0.20)

        for st in (0.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5):
            sig = synth_analog_bass_note(root - 12 if root > 41 else root, mx.d2s(b0 + st, 0.40), vel=0.84 if st % 1.0 == 0 else 0.62, cutoff_hz=840.0 if p2 else 660.0, grit=0.40)
            mx.add_mono(sig, mx.b2s(b0 + st), pan=0.0, gain=0.84, reverb=0.08)

        # Raijin Thunder Drum Halo: Shime-daiko Kizami + Taiko + Power Kit + Kane Storm Bell!
        for kt, is_rim, kv in [(0.0, False, 0.82), (0.5, True, 0.58), (1.0, False, 0.78), (1.5, True, 0.60),
                               (2.0, False, 0.82), (2.5, True, 0.62), (3.0, False, 0.84), (3.5, True, 0.66)]:
            mx.add_mono(synth_shime_daiko(rim=is_rim, vel=kv), mx.b2s(b0 + kt), pan=0.22 if is_rim else -0.18, reverb=0.26)
        for kt in ([0.0, 0.5, 1.5, 2.0, 3.0] if p2 else [0.0, 1.5, 2.0, 3.5]):
            mx.play(bank, PRESETS["power_drums"], b0 + kt, 36, 0.30, vel=0.82 if kt in (0.0, 2.0) else 0.68, human_ms=3.0)
        for st in (1.0, 3.0):
            mx.play(bank, PRESETS["power_drums"], b0 + st, 38, 0.30, vel=0.78, human_ms=3.0)
            mx.play(bank, PRESETS["orch_drums"], b0 + st, 38, 0.25, vel=0.64, human_ms=3.0)
        for tt, tn in [(0.0, 40), (0.75, 44), (1.5, 42), (2.25, 46), (3.0, 40), (3.5, 44)]:
            if not p2 and tt in (0.75, 2.25):
                continue
            mx.play(bank, PRESETS["taiko"], b0 + tt, tn, 0.38, vel=0.76 if tt in (0.0, 3.0) else 0.62, human_ms=3.0)
        if p2:
            for kb, acc in [(0.0, True), (0.5, False), (1.0, False), (1.5, True), (2.0, True), (2.5, False), (3.0, False), (3.5, True)]:
                mx.add_mono(synth_kane_bell(accent=acc, vel=0.64 if acc else 0.44, pitch_scale=1.12), mx.b2s(b0 + kb), pan=-0.34, reverb=0.30)
            if bar % 8 == 4:
                mx.add_mono(synth_nohkan_hishigi(85, mx.d2s(b0 + 2.0, 2.0), vel=0.76, shriek=True), mx.b2s(b0 + 2.0), pan=0.22, reverb=0.58)
            if bar % 8 == 0:
                mx.add_stereo(synth_kagura_suzu(dur_sec=1.6, shakes=5, vel=0.58, seed=660 + bar), mx.b2s(b0), reverb=0.55)
        if bar % 8 == 0:
            mx.play(bank, PRESETS["orch_cymbal"], b0, 57, 1.8, vel=0.66, human_ms=3.0)

        mx.play_chord(bank, PRESETS["tremolo_str"], b0, [n + 12 for n in chord], 4.1, vel=0.56 if p2 else 0.46, strum_ms=10.0)
        if sec_p1b or p2:
            mx.play_chord(bank, PRESETS["choir_aahs"], b0, [chord[0] + 12, chord[2] + 12], 4.1, vel=0.60 if p2 else 0.48, strum_ms=16.0)
        mx.play_chord(bank, PRESETS["french_horn"], b0, [root + 12, chord[1]], 1.8, vel=0.70 if p2 else 0.56, strum_ms=6.0)

    for blk, full in [(12, False), (28, True), (54, True), (78, True)]:
        for bt, n, dur, v in mel_tengu:
            mx.play(bank, PRESETS["violin_solo"], blk * 4.0 + bt, n, dur, vel=v * (0.94 if full else 0.82), human_ms=5.0)
            if full:
                mx.play(bank, PRESETS["shinobue"], blk * 4.0 + bt, n, dur * 0.92, vel=v * 0.80, human_ms=6.0)
            if blk in (54, 78):
                mx.play(bank, PRESETS["brass_stab"], blk * 4.0 + bt, n - 12, dur * 0.85, vel=v * 0.68, human_ms=5.0)

    stereo = mx.mixdown(
        rt60=3.2, predelay_ms=24.0, reverb_brightness=0.60, reverb_return=0.84,
        delay_beats=0.5, delay_feedback=0.36, delay_lp_hz=3200.0, delay_return=0.40,
        chorus_rate=0.44, chorus_depth_ms=4.5, chorus_return=0.46,
        warmth=0.28, width=1.24, low_shelf_db=2.6, mid_dip_db=-1.6, high_shelf_db=1.0,
        target_rms_db=-13.0, seed=2001,
    )
    return export_audio(stereo, OUT_DIR / "06_yomi_no_daitengu_boss.mp3", title="Yomi no Daitengu (Japanese Storm Altar x RE Boss)")


def main():
    bank = RolandBank()
    print("Rendering Japanese x RE Fusion Batch 2 (Jo-Ha-Kyu Horde & Dual Bosses)...")
    results = []
    for name, fn in [
        ("03 Horde Triggered (Slow 74 -> Fast 136 BPM)", compose_jp_horde),
        ("05 Boss 1: Kurogane no Oni (Slow 72 -> Fast 142 BPM)", compose_jp_boss_shogun),
        ("06 Boss 2: Yomi no Daitengu (Slow 76 -> Fast 148 BPM)", compose_jp_boss_tengu),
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
