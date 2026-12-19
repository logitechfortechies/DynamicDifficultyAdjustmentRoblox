"""
Japanese x Resident Evil Dynamic Jo-Ha-Kyu (Slow-to-Fast) Exact-Duration Cues:
  07: Final Evac — Raijin Inbound (Extraction) — EXACTLY 60.0s (82 -> 162 BPM!)
  09: Last Breath — Downed / Bleeding Out      — EXACTLY 20.0s (64 -> 160 BPM!)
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
# TRACK 07: FINAL EVAC — RAIJIN INBOUND (EXACTLY 60.0s, SLOW -> FAST JO-HA-KYU)
# =============================================================================
def compose_extraction_60s(bank: RolandBank) -> dict:
    # 32 bars = 128 beats, accelerating continuously from 82 BPM -> 162 BPM, scaled to EXACTLY 60.0s!
    # Jo (bars 0..5, beats 0..24):   82 -> 114 BPM  (~15s slow ominous Japanese evac warning -> kizami!)
    # Ha (bars 6..21, beats 24..88): 126 -> 144 BPM (~28s blazing Japanese x RE sprint!)
    # Kyu (bars 22..31, beats 88..128): 146 -> 162 BPM (~17s fever-pitch final boarding climax + dome!)
    tmap = TempoMap([
        (0.0,   82.0),
        (16.0,  94.0),
        (24.0, 118.0),
        (24.1, 128.0),
        (56.0, 138.0),
        (88.0, 148.0),
        (120.0, 162.0),
        (128.0, 162.0),
    ])
    mx = DynamicMixer(tmap, total_beats=128.0, tail_sec=5.0, exact_sec=60.0, seed=1997)

    # F Minor + Japanese In-Sen (F, Gb, Ab, Bb, C, Db, Eb)
    prog = [
        (41, [53, 56, 60, 65]),  # Fm
        (37, [49, 53, 56, 61]),  # Db
        (39, [51, 55, 58, 63]),  # Eb
        (36, [48, 52, 55, 60]),  # C7
        (34, [46, 53, 56, 61]),  # Bbm7
        (42, [54, 58, 61, 66]),  # Gb (In-Sen bII dramatic Japanese lift!)
        (36, [48, 53, 55, 60]),  # Csus4
        (36, [48, 52, 55, 61]),  # C7(b9)
    ]

    # Opening dramatic Bonsho temple bell + Sho aitake omen + Kagura-suzu spirit warning!
    mx.add_stereo(synth_bonsho_bell(freq_hz=87.31, dur_sec=9.0, gain=0.45), 0.0, reverb=0.72)  # F2 bell
    mx.add_mono(synth_sub_boom(2.6, 92.0, 30.0, gain=0.72), 0.0, reverb=0.40)
    mx.add_stereo(synth_sho_aitake(AITAKE["evac_f"], dur_sec=mx.b2s(22.0), attack=1.4, release=2.2, gain=0.52, brightness=0.72), 0.2, reverb=0.55)
    mx.add_stereo(synth_kagura_suzu(dur_sec=2.2, shakes=5, vel=0.70, seed=701), mx.b2s(4.0), reverb=0.62)

    # Accelerating Kabuki Hyoshigi kizami launching from Jo into Ha (bars 4..5 -> beat 24)!
    add_hyoshigi_kizami(mx, mx.b2s(16.0), mx.d2s(16.0, 7.8), hits=15, vel_start=0.55, vel_end=0.96, pan=0.22, reverb=0.42)
    # Second frantic Hyoshigi burst launching from Ha into Kyu (bar 21 -> beat 88)!
    add_hyoshigi_kizami(mx, mx.b2s(84.0), mx.d2s(84.0, 3.85), hits=11, vel_start=0.68, vel_end=0.98, pan=-0.20, reverb=0.38)

    # Major drop impacts at beat 24 (Ha Sprint!), beat 88 (Kyu Final 17s!), and beat 122 (Dome Finish!)
    for d_beat in (24.0, 88.0, 122.0):
        mx.add_mono(synth_sub_boom(2.2, 98.0, 30.0, gain=0.78), mx.b2s(d_beat), reverb=0.42)
        mx.play(bank, PRESETS["power_cymbal"], d_beat, 52, 2.0, vel=0.78, human_ms=2.0)  # China gong crash
    mx.add_stereo(synth_bonsho_bell(freq_hz=87.31, dur_sec=7.5, gain=0.48), mx.b2s(88.0), reverb=0.65)
    mx.add_stereo(synth_bonsho_bell(freq_hz=87.31, dur_sec=6.0, gain=0.55), mx.b2s(122.0), reverb=0.75)

    # Reverse cymbal risers into Ha & Kyu
    mx.play(bank, PRESETS["rev_cymbal"], 20.5, 60, 3.5, vel=0.74, human_ms=2.0)
    mx.play(bank, PRESETS["rev_cymbal"], 84.5, 60, 3.5, vel=0.78, human_ms=2.0)

    # Mournful Hichiriki embai warning call during slow Jo intro (beats 4..16)
    mx.add_mono(synth_hichiriki_embai(65, mx.d2s(4.0, 3.5), glide_from_semitones=-2.0, vel=0.72), mx.b2s(4.0), pan=-0.18, reverb=0.60, delay=0.22)
    mx.add_mono(synth_hichiriki_embai(66, mx.d2s(8.0, 3.2), glide_from_semitones=-1.5, vel=0.76), mx.b2s(8.0), pan=-0.15, reverb=0.60, delay=0.22)
    mx.add_mono(synth_hichiriki_embai(72, mx.d2s(12.0, 3.8), glide_from_semitones=-2.5, vel=0.80), mx.b2s(12.0), pan=-0.12, reverb=0.60, delay=0.22)

    # Soaring heroic Japanese x RE melody in Ha (bars 6..21) and Kyu (bars 22..29)
    mel_sprint = [
        (0.0,  77, 1.5, 0.84), (1.5, 78, 0.5, 0.80), (2.0, 77, 1.0, 0.80), (3.0, 75, 1.0, 0.78),
        (4.0,  73, 2.0, 0.82), (6.0, 72, 2.0, 0.78),
        (8.0,  75, 2.5, 0.84), (10.5, 77, 1.5, 0.82),
        (12.0, 72, 3.5, 0.84),
        (16.0, 77, 1.5, 0.86), (17.5, 80, 1.0, 0.84), (18.5, 82, 1.5, 0.86),
        (20.0, 85, 2.0, 0.90), (22.0, 84, 2.0, 0.86),
        (24.0, 82, 2.0, 0.88), (26.0, 80, 2.0, 0.84),
        (28.0, 76, 3.5, 0.90),
    ]

    for bar in range(32):
        b0 = bar * 4.0
        in_jo = bar < 6
        in_ha = 6 <= bar < 22
        in_kyu = 22 <= bar < 30
        in_dome = bar >= 30   # Final synchronized Japanese 'dome' climax ending!

        root, chord = prog[(bar - 6) % 8] if not in_jo else prog[bar % 4]

        # Final 2 bars (bars 30..31): dramatic Kabuki/Taiko 'dome' stop at beat 122!
        if in_dome:
            if bar == 30:
                # 4 ferocious accented hits -> HUGE FINAL DOME on beat 122!
                for hit_b in (120.0, 120.5, 121.0, 121.5):
                    mx.play(bank, PRESETS["taiko"], hit_b, 38, 0.35, vel=0.90, human_ms=2.0)
                    mx.add_mono(synth_shime_daiko(rim=False, vel=0.92), mx.b2s(hit_b), pan=0.15, reverb=0.32)
                    mx.add_mono(synth_kane_bell(accent=True, vel=0.80), mx.b2s(hit_b), pan=-0.25, reverb=0.40)
                # Final synchronized chord + Biwa sawari + Nohkan hishigi + Choir + Brass DOME on beat 122!
                mx.play_chord(bank, PRESETS["brass_stab"], 122.0, [41, 53, 60, 65], 3.5, vel=0.95, strum_ms=4.0)
                mx.play_chord(bank, PRESETS["choir_aahs"], 122.0, [53, 60, 65, 72], 4.0, vel=0.86, strum_ms=8.0)
                mx.play(bank, PRESETS["taiko"], 122.0, 34, 2.0, vel=0.98, human_ms=2.0)
                mx.add_mono(synth_biwa_sawari(41, dur_sec=3.8, vel=0.95, sawari_amt=0.85), mx.b2s(122.0), pan=-0.20, reverb=0.52)
                mx.add_mono(synth_hyoshigi(pitch_scale=1.05, vel=0.95), mx.b2s(122.0), pan=0.25, reverb=0.50)
                mx.add_mono(synth_nohkan_hishigi(89, dur_sec=2.4, vel=0.86, shriek=True), mx.b2s(122.0), pan=0.18, reverb=0.65)
                mx.add_stereo(synth_sho_aitake(AITAKE["evac_f"], dur_sec=3.5, attack=0.3, release=2.0, gain=0.55), mx.b2s(122.0), reverb=0.65)
            continue

        # 1. RE 1998 Ticking 16th-Note Countdown Synth Arp (accelerates smoothly with TempoMap!)
        arp_notes = [chord[0] + 12, chord[2] + 12, chord[1] + 12, chord[3] + 12]
        subdiv = 0.5 if bar < 3 else 0.25
        steps = int(round(4.0 / subdiv))
        for si in range(steps):
            an = arp_notes[si % 4]
            v = (0.48 if in_jo else (0.64 if in_ha else 0.72)) * (1.0 if si % 4 == 0 else 0.70)
            cut = 1600.0 if in_jo else (2800.0 if in_ha else 3600.0)
            asig = synth_arp_pulse(an, mx.d2s(b0 + si * subdiv, subdiv * 0.85), vel=v, cutoff_hz=cut)
            mx.add_mono(asig, mx.b2s(b0 + si * subdiv), pan=-0.34 if si % 2 == 0 else 0.34, gain=0.68, reverb=0.20, delay=0.18)

        # 2. Jo Phase: Slow eerie Japanese Noh drums, Biwa sawari, and creeping analog bass
        if in_jo:
            # Slow dark sub-pulse & Noh Kotsuzumi / Otsuzumi ritual tension
            sig_b = synth_analog_bass_note(root - 12 if root > 38 else root, mx.d2s(b0, 1.8), vel=0.72, cutoff_hz=480.0, grit=0.28)
            mx.add_mono(sig_b, mx.b2s(b0), reverb=0.16)
            mx.add_mono(synth_kotsuzumi(base_hz=205.0, bend_ratio=1.30, vel=0.78), mx.b2s(b0 + 0.0), pan=-0.26, reverb=0.48)
            mx.add_mono(synth_otsuzumi(vel=0.76), mx.b2s(b0 + 2.5), pan=0.28, reverb=0.45)
            # Jagged Biwa sawari ghost warnings!
            mx.add_mono(synth_biwa_sawari(chord[0], dur_sec=2.0, vel=0.82, sawari_amt=0.78), mx.b2s(b0 + 1.5), pan=-0.30, reverb=0.42)
            mx.play_chord(bank, PRESETS["tremolo_str"], b0, [65, 66, 72], 4.1, vel=0.48, strum_ms=16.0)
            # Bars 4..5: Rising Shime-daiko kizami & military snare crescendo into Ha!
            if bar >= 4:
                step_sz = 0.5 if bar == 4 else 0.25
                for st in np.arange(0.0, 4.0, step_sz):
                    frac = ((bar - 4) * 4.0 + st) / 8.0
                    v = 0.40 + 0.55 * frac
                    mx.add_mono(synth_shime_daiko(rim=(st % 0.5 != 0), vel=v), mx.b2s(b0 + float(st)), pan=0.18, reverb=0.30)
                    mx.play(bank, PRESETS["orch_drums"], b0 + float(st), 38, 0.2, vel=v * 0.85, human_ms=2.0)
                mx.play(bank, PRESETS["taiko"], b0, 36, 0.6, vel=0.82, human_ms=3.0)
            continue

        # 3. Ha & Kyu: Blazing Japanese Taiko Ensemble + Kane Bell + RE Breakbeat!
        # Driving SH-101 bass
        for si in range(8):
            v = 0.88 if si % 2 == 0 else 0.66
            sb = synth_analog_bass_note(root - 12 if root > 39 else root, mx.d2s(b0 + si * 0.5, 0.42), vel=v, cutoff_hz=880.0 if in_kyu else 740.0, grit=0.44)
            mx.add_mono(sb, mx.b2s(b0 + si * 0.5), pan=0.0, gain=0.88, reverb=0.08)

        # Authentic Japanese Shime-daiko Kizami pattern (don-ka-ka-don-ka-don-ka-ka!)
        kizami_pat = [(0.0, False, 0.85), (0.5, True, 0.58), (0.75, True, 0.52), (1.0, False, 0.78),
                      (1.5, True, 0.60), (2.0, False, 0.84), (2.5, True, 0.62), (3.0, False, 0.86), (3.5, True, 0.68)]
        if in_kyu:
            kizami_pat.extend([(1.75, False, 0.70), (2.75, False, 0.74), (3.25, True, 0.62), (3.75, False, 0.82)])
        for kt, is_rim, kv in kizami_pat:
            mx.add_mono(synth_shime_daiko(rim=is_rim, vel=kv), mx.b2s(b0 + kt), pan=0.22 if is_rim else -0.18, reverb=0.28)

        # Booming O-daiko + Power Kick + Military Snare
        for kt in (0.0, 1.5, 2.5) if in_ha else (0.0, 0.75, 1.5, 2.5, 3.25):
            mx.play(bank, PRESETS["taiko"], b0 + kt, 36 if kt == 0 else 40, 0.45, vel=0.86 if kt == 0 else 0.72, human_ms=3.0)
            mx.play(bank, PRESETS["power_drums"], b0 + kt, 36, 0.30, vel=0.80, human_ms=2.0)
        for st in (1.0, 3.0):
            mx.play(bank, PRESETS["orch_drums"], b0 + st, 38, 0.25, vel=0.82, human_ms=2.0)
            mx.play(bank, PRESETS["power_drums"], b0 + st, 38, 0.28, vel=0.72, human_ms=2.0)

        # Piercing Atarigane / Kane Festival-War Gong Bell in Kyu (final 17s frenzy!)
        if in_kyu:
            for kb, acc in [(0.0, True), (0.5, False), (1.0, False), (1.5, True), (2.0, True), (2.5, False), (3.0, False), (3.5, True)]:
                mx.add_mono(synth_kane_bell(accent=acc, vel=0.68 if acc else 0.48), mx.b2s(b0 + kb), pan=-0.35, reverb=0.32)

        # Blazing Tsugaru Shamisen & Biwa sawari accents
        sham_seq = [chord[2] + 12, chord[2] + 12, chord[3] + 12, chord[2] + 12, chord[1] + 12, chord[2] + 12, chord[0] + 12, chord[1] + 12]
        for si, sn in enumerate(sham_seq):
            mx.play(bank, PRESETS["shamisen"], b0 + si * 0.5, sn, 0.40, vel=0.78 if si in (0, 2, 5) else 0.62, human_ms=3.0)
        if bar % 2 == 0:
            mx.add_mono(synth_biwa_sawari(chord[0], dur_sec=1.2, vel=0.72, sawari_amt=0.70), mx.b2s(b0), pan=-0.28, reverb=0.35)

        # Slashing RE Horror Tremolo Strings + Brass + Choir in Kyu
        mx.play_chord(bank, PRESETS["tremolo_str"], b0, [n + 12 for n in chord], 4.1, vel=0.58 if in_kyu else 0.46, strum_ms=8.0)
        for sb in (0.0, 1.5, 2.5):
            mx.play_chord(bank, PRESETS["strings"], b0 + sb, chord, 0.35, vel=0.60, strum_ms=4.0)
        if in_kyu:
            mx.play_chord(bank, PRESETS["choir_aahs"], b0, [chord[0], chord[2], chord[3]], 4.1, vel=0.66, strum_ms=12.0)
            mx.play_chord(bank, PRESETS["brass_stab"], b0, chord[:3], 1.4, vel=0.76, strum_ms=4.0)
            if bar % 4 == 2:
                mx.add_mono(synth_nohkan_hishigi(89, dur_sec=1.3, vel=0.70, shriek=True), mx.b2s(b0 + 2.0), pan=0.22, reverb=0.55)
        if bar in (6, 14, 22, 26):
            mx.play(bank, PRESETS["orch_cymbal"], b0, 55, 1.6, vel=0.68, human_ms=2.0)

    # Layer Heroic Sprint Melody across Ha (bars 6..13 & 14..21) and Kyu (bars 22..29)
    for base_b, is_kyu in [(6 * 4.0, False), (14 * 4.0, False), (22 * 4.0, True)]:
        for bt, n, dur, v in mel_sprint:
            mx.play(bank, PRESETS["violin_solo"], base_b + bt, n, dur, vel=v * (1.0 if is_kyu else 0.88), human_ms=4.0)
            mx.play(bank, PRESETS["shinobue"], base_b + bt, n, dur * 0.92, vel=v * (0.86 if is_kyu else 0.72), human_ms=5.0)
            mx.play(bank, PRESETS["french_horn"], base_b + bt, n - 12, dur, vel=v * 0.82, human_ms=4.0)
            if is_kyu and bt in (0.0, 8.0, 16.0, 24.0):
                mx.add_mono(synth_hichiriki_embai(n - 12, mx.d2s(base_b + bt, dur), glide_from_semitones=-1.5, vel=0.68), mx.b2s(base_b + bt), pan=-0.22, reverb=0.45)

    stereo = mx.mixdown_oneshot(
        rt60=2.3,
        predelay_ms=18.0,
        reverb_brightness=0.58,
        reverb_return=0.74,
        delay_sec=0.28,
        delay_feedback=0.34,
        delay_lp_hz=3000.0,
        delay_return=0.38,
        warmth=0.30,
        width=1.20,
        low_shelf_db=2.8,
        mid_dip_db=-1.5,
        high_shelf_db=1.0,
        target_rms_db=-12.8,
        fade_out_sec=0.9,
        seed=1997,
    )
    return export_audio(stereo, OUT_DIR / "07_final_evac_extraction_60s.mp3", title="Final Evac — Raijin Inbound (60s Japanese x RE Extraction)")


# =============================================================================
# TRACK 09: LAST BREATH — DOWNED / BLEEDING OUT (EXACTLY 20.0s, SLOW -> PANIC!)
# =============================================================================
def compose_downed_20s(bank: RolandBank) -> dict:
    # 10 bars = 40 beats, accelerating dramatically from 64 BPM shock -> 160 BPM critical bleed-out!
    # Scaled mathematically to EXACTLY 20.00 seconds!
    tmap = TempoMap([
        (0.0,   64.0),
        (12.0,  82.0),   # Bars 0..2: Shock, concussion tinnitus ring, slow heavy heartbeat (~7.4s)
        (28.0, 130.0),   # Bars 3..6: Bleeding out, frantic accelerating pulse & dread (~7.2s)
        (40.0, 162.0),   # Bars 7..9: Final critical 5 seconds panic -> stark flatline cutoff! (~5.4s)
    ])
    mx = DynamicMixer(tmap, total_beats=40.0, tail_sec=3.5, exact_sec=20.0, seed=2026)

    # 1. Knockdown Sub-Boom + Piercing Buddhist Orin Singing Bowl (concussion ear-ringing!)
    mx.add_mono(synth_sub_boom(2.6, 86.0, 26.0, gain=0.92), 0.0, reverb=0.45)
    mx.add_stereo(synth_orin_bowl(freq_hz=1174.66, dur_sec=8.5, vel=0.78), 0.04, reverb=0.78)  # High D6 ringing in ears!
    mx.add_stereo(synth_orin_bowl(freq_hz=587.33, dur_sec=9.0, vel=0.62), 0.12, reverb=0.78)   # D5 resonant altar bowl

    # 2. Suffocating Sho Iwato (D-Eb-Ab-C) cluster breathing underneath the whole 20 seconds!
    mx.add_stereo(synth_sho_aitake(AITAKE["iwato_d"], dur_sec=11.0, attack=1.2, release=2.0, gain=0.48, brightness=0.62), 0.3, reverb=0.68)
    mx.add_stereo(synth_sho_aitake(AITAKE["iwato_d"], dur_sec=8.0, attack=0.8, release=1.4, gain=0.62, brightness=0.88), 11.2, reverb=0.62)

    # 3. Bowed metal claustrophobia swell rising in second half
    mx.add_stereo(synth_bowed_metal(155.56, dur_sec=9.5, gain=0.22), 7.0, reverb=0.78)

    # 4. Accelerating Kabuki Hyoshigi clacks building panic from 8s -> 18.8s!
    add_hyoshigi_kizami(mx, 8.2, 10.6, hits=17, vel_start=0.40, vel_end=0.95, pan=0.24, reverb=0.42)

    # 5. Lonely dying RE Felt Piano + Koto Oshide bends during the slow shock opening (0..8s)
    shock_notes = [
        (0.5, 74, 2.2, 0.56),   # D5
        (3.0, 75, 2.0, 0.52),   # Eb5 (In-Sen sigh)
        (5.5, 69, 2.4, 0.48),   # A4
        (8.0, 68, 2.5, 0.54),   # Ab4 (Iwato tritone dread!)
        (10.5, 62, 2.8, 0.50),  # D4
    ]
    for bt, n, dur, v in shock_notes:
        mx.play(bank, PRESETS["felt_piano"], bt, n, dur, vel=v, human_ms=14.0)
    mx.add_mono(synth_koto_oshide(62, bend_semitones=1.0, dur_sec=2.4, vel=0.74), mx.b2s(2.0), pan=0.32, reverb=0.58)
    mx.add_mono(synth_koto_oshide(67, bend_semitones=1.0, dur_sec=2.2, vel=0.76), mx.b2s(6.5), pan=-0.30, reverb=0.58)

    # 6. Mournful Hichiriki embai cry (bars 3..6) -> Piercing Nohkan hishigi shriek (bars 7..9)!
    mx.add_mono(synth_hichiriki_embai(62, mx.d2s(12.0, 4.5), glide_from_semitones=-2.0, vel=0.74), mx.b2s(12.0), pan=-0.16, reverb=0.62)
    mx.add_mono(synth_hichiriki_embai(63, mx.d2s(17.0, 4.5), glide_from_semitones=-1.5, vel=0.80), mx.b2s(17.0), pan=-0.14, reverb=0.62)
    mx.add_mono(synth_hichiriki_embai(68, mx.d2s(22.0, 5.0), glide_from_semitones=-2.0, vel=0.86), mx.b2s(22.0), pan=-0.12, reverb=0.62)
    # Screaming Nohkan spirit shrieks in final critical 5 seconds!
    mx.add_mono(synth_nohkan_hishigi(75, mx.d2s(28.0, 3.5), vel=0.82, shriek=True), mx.b2s(28.0), pan=0.22, reverb=0.60)
    mx.add_mono(synth_nohkan_hishigi(80, mx.d2s(32.5, 4.5), vel=0.90, shriek=True), mx.b2s(32.5), pan=0.20, reverb=0.60)

    # 7. Kagura-suzu spirits closing in during final 6 seconds!
    mx.add_stereo(synth_kagura_suzu(dur_sec=2.6, shakes=7, vel=0.72, seed=901), mx.b2s(26.0), reverb=0.55)
    mx.add_stereo(synth_kagura_suzu(dur_sec=2.8, shakes=10, vel=0.86, seed=902), mx.b2s(32.0), reverb=0.50)

    # 8. Beat-by-beat Accelerating Heartbeat, Noh Drums, Shime-daiko, Biwa & Creeping Horror Strings!
    for bar in range(10):
        b0 = bar * 4.0
        # Final bar: abrupt stark cutoff at beat 38.0 (19.0s -> ringing final Orin/Biwa death blow to 20.0s!)
        if bar == 9:
            for st in (36.0, 36.5, 37.0, 37.5):
                mx.add_mono(synth_sub_boom(0.45, 72.0, 30.0, gain=0.84), mx.b2s(st), reverb=0.25)
                mx.add_mono(synth_shime_daiko(rim=False, vel=0.92), mx.b2s(st), pan=-0.15, reverb=0.30)
            # Final stark Biwa sawari + Orin singing bowl + Sub-drop at beat 38.0!
            mx.add_mono(synth_biwa_sawari(38, dur_sec=2.2, vel=0.98, sawari_amt=0.90), mx.b2s(38.0), pan=0.0, reverb=0.58)
            mx.add_stereo(synth_orin_bowl(freq_hz=1174.66, dur_sec=2.2, vel=0.82), mx.b2s(38.0), reverb=0.72)
            mx.add_mono(synth_sub_boom(1.8, 76.0, 24.0, gain=0.90), mx.b2s(38.0), reverb=0.50)
            mx.add_mono(synth_hyoshigi(pitch_scale=0.94, vel=0.96), mx.b2s(38.0), pan=0.0, reverb=0.55)
            continue

        # Heartbeat double-thump (lub-dub!) accelerating automatically with TempoMap!
        hb_beats = [(0.0, 0.72), (0.65, 0.50)] if bar < 3 else [(0.0, 0.80), (0.6, 0.58), (2.0, 0.78), (2.6, 0.56)]
        if bar >= 6:
            hb_beats = [(0.0, 0.88), (0.5, 0.66), (1.0, 0.84), (1.5, 0.64), (2.0, 0.88), (2.5, 0.66), (3.0, 0.86), (3.5, 0.68)]
        for hbt, hbv in hb_beats:
            mx.add_mono(synth_sub_boom(0.55, 68.0, 30.0, gain=hbv * 0.82), mx.b2s(b0 + hbt), reverb=0.28)

        # Noh Kotsuzumi & Otsuzumi anxious pulses (bars 2..8)
        if bar >= 2:
            mx.add_mono(synth_kotsuzumi(base_hz=210.0 + bar * 6.0, bend_ratio=1.32, vel=0.66 + bar * 0.03), mx.b2s(b0 + 1.0), pan=-0.28, reverb=0.42)
            mx.add_mono(synth_otsuzumi(vel=0.64 + bar * 0.03), mx.b2s(b0 + 3.0), pan=0.28, reverb=0.40)

        # Tight Shime-daiko racing pulse (bars 4..8)
        if bar >= 4:
            step = 0.5 if bar < 7 else 0.25
            for s in np.arange(0.0, 4.0, step):
                v = (0.48 + 0.08 * (bar - 4)) * (1.0 if s % 1.0 == 0 else 0.72)
                mx.add_mono(synth_shime_daiko(rim=(s % 0.5 != 0), vel=min(0.95, v)), mx.b2s(b0 + float(s)), pan=0.18 if s % 0.5 != 0 else -0.18, reverb=0.30)

        # Rising RE Horror Tremolo Strings & Jagged Biwa sawari stabs!
        if bar >= 3:
            cluster = [62, 63, 68] if bar < 6 else [62, 63, 68, 74, 75]  # Screaming Iwato b2 + tritone!
            mx.play_chord(bank, PRESETS["tremolo_str"], b0, cluster, 4.1, vel=0.42 + 0.08 * (bar - 3), strum_ms=10.0)
            mx.add_mono(synth_biwa_sawari(50 if bar % 2 == 0 else 51, dur_sec=1.3, vel=0.72 + 0.04 * (bar - 3), sawari_amt=0.82), mx.b2s(b0 + 2.0), pan=-0.26, reverb=0.45)

        # Dark analog sub-drone swell
        if bar % 2 == 0:
            pad = synth_analog_pad_note(38 if bar < 6 else 39, mx.d2s(b0, 8.0), attack=1.0, release=1.5, cutoff_hz=380.0 + bar * 55.0, gain=0.24)
            mx.add_stereo(pad, mx.b2s(b0), reverb=0.40)

    stereo = mx.mixdown_oneshot(
        rt60=3.0,
        predelay_ms=22.0,
        reverb_brightness=0.48,
        reverb_return=0.86,
        delay_sec=0.34,
        delay_feedback=0.42,
        delay_lp_hz=2400.0,
        delay_return=0.48,
        warmth=0.28,
        width=1.22,
        low_shelf_db=3.2,
        mid_dip_db=-1.6,
        high_shelf_db=0.4,
        target_rms_db=-13.2,
        fade_out_sec=0.55,
        seed=2026,
    )
    return export_audio(stereo, OUT_DIR / "09_downed_bleedout_20s.mp3", title="Last Breath — Downed / Bleeding Out (20s Japanese x RE)")


def main():
    bank = RolandBank()
    print("Rendering Japanese x RE Dynamic Jo-Ha-Kyu Exact-Duration Cues (60s Extraction + 20s Downed)...")
    results = []
    for name, fn in [
        ("07 Extraction (60s Slow->Fast)", compose_extraction_60s),
        ("09 Downed / Bleeding Out (20s Slow->Panic)", compose_downed_20s),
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
