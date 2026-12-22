"""
The Last Noobian — TOKYO DEATH HIGHWAY (東京死道) Pure Traditional Japanese Wagakki OST Pack A
Saves to audio/ost_highway/ (ZERO Western instruments — 100% 20-instrument Wagakki orchestra):
  12_tdh_midnight_expressway.mp3 — Day/Dusk/Night Highway Cruise (108 BPM, E Hirajoshi / In-Sen, ~3:07)
  13_tdh_dead_konbini_scavenge.mp3 — Parked POI Roadside Scavenge (70 BPM, A Iwato / Hirajoshi, ~3:05)
  14_tdh_bloodmoon_pursuit.mp3   — Nightfall Hyakki Yagyo Moving Chase (148 BPM, D In-Sen, ~2:55)
"""

from __future__ import annotations

import json
import sys
import time
from pathlib import Path

import numpy as np

THIS_DIR = Path(__file__).resolve().parent
ROOT = THIS_DIR.parent.parent
OUT_DIR = ROOT / "audio" / "ost_highway"
OUT_DIR.mkdir(parents=True, exist_ok=True)
sys.path.insert(0, str(THIS_DIR))

from engine import (
    PRESETS,
    RolandBank,
    TrackMixer,
    VoiceProfile,
    export_audio,
    synth_bonsho_bell,
    synth_rain_bed,
)
from jp_instruments import (
    AITAKE,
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
# TRACK 12: TOKYO DEATH HIGHWAY — MIDNIGHT EXPRESSWAY (108 BPM, E Hirajoshi, ~3:07)
# =============================================================================
def compose_tdh_midnight_expressway(bank: RolandBank) -> dict:
    bpm = 108.0
    total_bars = 84  # 84 * 4 * (60/108) = 186.67s (3m 07s)
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=7.5, seed=9112)

    # Misty Tokyo midnight rain on asphalt & steel viaduct
    mx.add_stereo(synth_rain_bed(mx.loop_sec, gain=0.020, dark=False, seed=912), 0.0, reverb=0.14)

    SHAM = VoiceProfile(
        prog=106, gain=0.66, pan=0.22, attack=0.003, decay=0.38, sustain=0.10, release=0.22,
        lp_hz=7200.0, reverb_send=0.28, delay_send=0.14,
    )
    KOTO = VoiceProfile(
        prog=107, gain=0.58, pan=-0.30, attack=0.004, decay=0.85, sustain=0.14, release=0.55,
        lp_hz=6800.0, reverb_send=0.40, delay_send=0.20,
    )
    SHAKU = VoiceProfile(
        prog=77, gain=0.56, pan=-0.16, attack=0.10, decay=0.48, sustain=0.78, release=0.52,
        lp_hz=5000.0, vibrato_hz=4.5, vibrato_cents=15.0, vibrato_delay=0.28,
        reverb_send=0.54, delay_send=0.24,
    )
    SHINO = VoiceProfile(
        prog=73, gain=0.46, pan=0.20, attack=0.045, decay=0.32, sustain=0.80, release=0.34,
        lp_hz=6000.0, vibrato_hz=5.4, vibrato_cents=14.0, vibrato_delay=0.20,
        reverb_send=0.48, delay_send=0.18,
    )
    TAIKO = PRESETS["taiko"]

    # E Hirajoshi / In-Sen highway progression: (bass17_root, koto_arp_5, sho_key)
    prog_A = [
        (40, [52, 59, 64, 65, 71], "hyojo_e"),  # Em / E Hirajoshi (E-B-E-F-B)
        (40, [52, 57, 64, 67, 71], "hyojo_e"),  # Em(add4)
        (36, [48, 55, 60, 64, 67], "hira_e"),   # Cmaj (open Tokyo skyline!)
        (38, [50, 57, 62, 64, 69], "hyojo_e"),  # Dsus2 (highway lift)
        (40, [52, 59, 64, 65, 71], "hyojo_e"),  # Em
        (35, [47, 54, 59, 64, 66], "hira_e"),   # Bm / B5
        (36, [48, 55, 60, 62, 67], "hira_e"),   # Cadd9
        (35, [47, 52, 57, 59, 64], "hyojo_e"),  # Bsus4 -> E
    ]
    prog_B = [
        (36, [48, 55, 60, 64, 71], "hyojo_e"),  # Cmaj7 (viaduct vista!)
        (38, [50, 57, 62, 64, 69], "hyojo_e"),  # Dsus
        (40, [52, 59, 64, 67, 71], "hyojo_e"),  # Em
        (40, [52, 59, 64, 65, 71], "hira_e"),   # E Hirajoshi tension
        (33, [45, 52, 57, 60, 64], "hira_e"),   # Am
        (35, [47, 54, 59, 62, 66], "hira_e"),   # Bm
        (36, [48, 55, 60, 64, 67], "hyojo_e"),  # C
        (35, [47, 54, 59, 64, 67], "hira_e"),   # B7sus -> resolve
    ]

    for bar in range(total_bars):
        # Sections: Intro (0..7), Cruise A (8..31), Viaduct Bridge B (32..47), Fog Breakdown (48..55), Full Highway Finale (56..83)
        if bar < 8:
            sec = "intro"
            root, k_notes, sho_k = prog_A[bar % 4]
            energy = 0.60 + 0.04 * bar
        elif bar < 32:
            sec = "cruise"
            root, k_notes, sho_k = prog_A[(bar - 8) % 8]
            energy = 0.84 if bar < 16 else 0.94
        elif bar < 48:
            sec = "bridge"
            root, k_notes, sho_k = prog_B[(bar - 32) % 8]
            energy = 0.90
        elif bar < 56:
            sec = "break"
            root, k_notes, sho_k = prog_A[(bar - 48) % 8]
            energy = 0.64
        else:
            sec = "finale"
            root, k_notes, sho_k = prog_A[(bar - 56) % 8]
            energy = 1.00

        t_bar = bar * 4.0 * mx.beat_sec

        # 1. Driving 17-String Bass Koto (Jushichigen) — hypnotic motorik highway pulse!
        if sec in ("intro", "break"):
            mx.add_mono(synth_jushichigen_bass(root, dur_sec=2.2, vel=0.80 * energy, seed=bar * 13), t_bar, pan=-0.04, gain=0.66, reverb=0.22)
            mx.add_mono(synth_jushichigen_bass(root + 7, dur_sec=1.1, vel=0.62 * energy, seed=bar * 17), (bar * 4.0 + 2.5) * mx.beat_sec, pan=-0.04, gain=0.52, reverb=0.22)
        else:
            # Rolling 8th-note highway drive pattern (1, 1&, 2&, 3, 3&, 4&)
            bass_pat = [(0.0, root, 0.92), (0.5, root, 0.64), (1.5, root + 7, 0.78), (2.0, root, 0.86), (2.5, root + 12, 0.70), (3.5, root + 7, 0.76)]
            for boff, bn, bv in bass_pat:
                mx.add_mono(synth_jushichigen_bass(bn, dur_sec=0.85, vel=bv * energy, seed=bar * 31 + int(boff * 10)), (bar * 4.0 + boff) * mx.beat_sec, pan=-0.04, gain=0.58, reverb=0.18)

        # 2. Highway Expansion-Joint Kumi-Daiko Percussion (Steady, crisp, non-fatiguing drive!)
        if sec != "break":
            # Deep O-daiko pulse on 1 and syncopated 2&
            mx.add_mono(synth_odaiko(freq_hz=62.0, vel=0.84 * energy, dur_sec=0.95, seed=bar * 7), t_bar, pan=0.0, gain=0.42, reverb=0.26)
            if sec != "intro":
                mx.add_mono(synth_odaiko(freq_hz=66.0, vel=0.66 * energy, dur_sec=0.75, seed=bar * 9), (bar * 4.0 + 2.5) * mx.beat_sec, pan=0.0, gain=0.30, reverb=0.24)
                # Agile Okedo-daiko highway snare groove on beats 2 & 4 + rim ghost notes
                mx.add_mono(synth_okedo_daiko(freq_hz=152.0, rim=False, vel=0.78 * energy, seed=bar * 11), (bar * 4.0 + 1.0) * mx.beat_sec, pan=-0.16, gain=0.38, reverb=0.20)
                mx.add_mono(synth_okedo_daiko(freq_hz=156.0, rim=False, vel=0.82 * energy, seed=bar * 15), (bar * 4.0 + 3.0) * mx.beat_sec, pan=0.16, gain=0.40, reverb=0.20)
                for boff in (0.5, 1.75, 2.5, 3.5):
                    mx.add_mono(synth_shime_daiko(rim=True, vel=0.64 * energy, pitch_scale=1.02, seed=bar * 19 + int(boff * 10)), (bar * 4.0 + boff) * mx.beat_sec, pan=-0.26 if boff < 2.0 else 0.26, gain=0.24, reverb=0.16)
                # Crisp Chappa 8th shimmer (replaces hi-hat, pure Japanese bronze!)
                for st in range(8):
                    cv = (0.48 if st % 2 == 0 else 0.28) * energy
                    mx.add_mono(synth_chappa(open_cym=(st == 7 and bar % 4 == 3), vel=cv, seed=bar * 41 + st), (bar * 4.0 + st * 0.5) * mx.beat_sec, pan=0.34, gain=0.22, reverb=0.18)
        else:
            # Fog breakdown: sparse Kotsuzumi + Mokugyo road-sign echo
            mx.add_mono(synth_kotsuzumi(205.0, bend_ratio=1.28, vel=0.74, seed=bar * 13), (bar * 4.0 + 1.0) * mx.beat_sec, pan=-0.30, gain=0.34, reverb=0.36)
            mx.add_mono(synth_kotsuzumi(225.0, bend_ratio=1.18, vel=0.68, seed=bar * 17), (bar * 4.0 + 3.0) * mx.beat_sec, pan=0.30, gain=0.30, reverb=0.36)
            mx.add_mono(synth_mokugyo(freq_hz=410.0, vel=0.60, seed=bar * 23), (bar * 4.0 + 2.0) * mx.beat_sec, pan=-0.22, gain=0.22, reverb=0.42)

        # Turnaround Hyoshigi & Kotsuzumi fills every 4 bars
        if bar % 4 == 3 and sec != "break":
            for k, boff in enumerate([3.0, 3.25, 3.5, 3.75]):
                mx.add_mono(synth_hyoshigi(pitch_scale=0.98 + 0.04 * k, vel=0.68 * energy, seed=bar * 53 + k), (bar * 4.0 + boff) * mx.beat_sec, pan=0.32 if k % 2 == 0 else -0.32, gain=0.22, reverb=0.22)
        if bar % 8 == 0:
            # Distant neon-shrine Sho horizon wash + subtle Orin mile-marker chime
            mx.add_stereo(synth_sho_aitake(AITAKE[sho_k], dur_sec=7.8, attack=1.8, release=2.2, gain=0.14 if sec == "bridge" else 0.09, brightness=0.62, seed=bar * 11), t_bar, reverb=0.48)
            mx.add_stereo(synth_orin_bowl(freq_hz=659.25 if bar % 16 == 0 else 493.88, dur_sec=4.5, vel=0.58), t_bar, gain=0.14, reverb=0.50)

        # 3. Shimmering 13-String Koto highway arpeggio & Oshide expressive bends
        k_pat = [0, 2, 1, 3, 4, 2, 3, 1]
        for st, ki in enumerate(k_pat):
            if sec == "intro" and st % 2 == 1:
                continue
            mx.play(bank, KOTO, bar * 4.0 + st * 0.5, k_notes[ki], 0.65, vel=(0.56 if st % 2 == 0 else 0.42) * energy, human_ms=7.0)
        if bar % 2 == 0 and sec in ("cruise", "bridge", "finale"):
            mx.add_mono(synth_koto_oshide(k_notes[2], bend_semitones=1.0, dur_sec=1.6, vel=0.68 * energy), (bar * 4.0 + 1.5) * mx.beat_sec, pan=-0.34, gain=0.30, reverb=0.34)

        # 4. Driving Tsugaru Shamisen expressway riff!
        if sec in ("cruise", "finale"):
            r_hi = root + 24
            s_riff = [
                (0.0, r_hi, 0.35, 0.82), (0.5, r_hi + 7, 0.30, 0.72), (1.0, r_hi + 12, 0.40, 0.84),
                (1.75, r_hi + 7, 0.25, 0.70), (2.0, r_hi + 5 if bar % 2 == 0 else r_hi + 8, 0.38, 0.80),
                (2.75, r_hi + 7, 0.25, 0.72), (3.0, r_hi + 3 if root == 40 else r_hi + 4, 0.35, 0.78),
                (3.5, r_hi, 0.35, 0.74),
            ]
            for boff, sn, sd, sv in s_riff:
                mx.play(bank, SHAM, bar * 4.0 + boff, sn, sd, vel=sv * energy, human_ms=5.0)
            if bar % 2 == 0:
                mx.add_mono(synth_tsugaru_tataki(root + 24, dur_sec=0.40, vel=0.80 * energy, seed=bar * 37), t_bar, pan=0.24, gain=0.26, reverb=0.18)

    # Sweeping Shakuhachi & Ryuteki Express Highway Melodies (E Hirajoshi: E-F-A-B-C-E + G/D modal colors)
    def play_seq(start_bar: int, prof: VoiceProfile, seq, scale: float = 1.0):
        for bo, bt, m, d, v in seq:
            mx.play(bank, prof, (start_bar + bo) * 4.0 + bt, m, d, vel=v * scale, human_ms=10.0)

    def play_ryu(start_bar: int, seq, pan: float = -0.22, gain: float = 0.34):
        for i, (bo, bt, m, d, v) in enumerate(seq):
            t_r = ((start_bar + bo) * 4.0 + bt) * mx.beat_sec
            mx.add_mono(synth_ryuteki(float(m), dur_sec=d * mx.beat_sec, vel=v, glide_from=-1.0, seed=start_bar * 97 + i), t_r, pan=pan, gain=gain, reverb=0.46, delay=0.18)

    def play_kok(start_bar: int, seq, pan: float = 0.26, gain: float = 0.30):
        for i, (bo, bt, m, d, v) in enumerate(seq):
            t_k = ((start_bar + bo) * 4.0 + bt) * mx.beat_sec
            mx.add_mono(synth_kokyu_bowed(float(m), dur_sec=d * mx.beat_sec, vel=v, glide_from=-1.0 if i % 2 == 0 else 0.0, seed=start_bar * 61 + i), t_k, pan=pan, gain=gain, reverb=0.48, delay=0.14)

    mel_A = [
        (0, 0.5, 76, 1.5, 0.80), (0, 2.5, 79, 1.2, 0.82),
        (1, 0.0, 83, 1.8, 0.86), (1, 2.5, 81, 0.7, 0.76), (1, 3.25, 79, 0.7, 0.76),
        (2, 0.0, 76, 1.6, 0.82), (2, 2.0, 72, 1.6, 0.78),
        (3, 0.0, 74, 2.2, 0.84), (3, 2.5, 76, 1.2, 0.80),
        (4, 0.5, 77, 1.4, 0.84), (4, 2.0, 76, 0.9, 0.80), (4, 3.0, 74, 0.9, 0.78),
        (5, 0.0, 71, 2.4, 0.84), (5, 2.5, 74, 1.2, 0.80),
        (6, 0.0, 76, 1.6, 0.86), (6, 2.0, 79, 1.6, 0.88),
        (7, 0.0, 78, 1.8, 0.86), (7, 2.0, 76, 1.5, 0.82),
    ]
    mel_B = [
        (0, 0.0, 84, 1.8, 0.84), (0, 2.0, 83, 0.9, 0.80), (0, 3.0, 79, 1.0, 0.78),
        (1, 0.0, 81, 2.2, 0.86), (1, 2.5, 79, 1.2, 0.80),
        (2, 0.0, 76, 1.8, 0.84), (2, 2.0, 79, 1.6, 0.84),
        (3, 0.0, 83, 2.4, 0.88), (3, 2.5, 84, 1.2, 0.84),
        (4, 0.0, 81, 1.8, 0.86), (4, 2.0, 79, 1.0, 0.82), (4, 3.0, 76, 1.0, 0.80),
        (5, 0.0, 74, 2.2, 0.84), (5, 2.5, 71, 1.2, 0.78),
        (6, 0.0, 72, 1.6, 0.82), (6, 2.0, 76, 1.6, 0.86),
        (7, 0.0, 78, 2.0, 0.88), (7, 2.5, 79, 1.2, 0.84),
    ]

    # Section layout across 84 bars
    play_seq(8,  SHAKU, mel_A, 0.96)
    play_ryu(16, mel_A, pan=-0.20, gain=0.34)
    play_kok(24, [(bo, bt, m - 12, d, v * 0.82) for bo, bt, m, d, v in mel_A], pan=0.28, gain=0.28)
    play_seq(24, SHINO, mel_A, 0.90)
    # Viaduct Bridge (32..47): Expressive Ryuteki + Kokyu skyline duet!
    play_ryu(32, mel_B, pan=-0.22, gain=0.38)
    play_kok(32, [(bo, bt, m - 12, d, v * 0.85) for bo, bt, m, d, v in mel_B], pan=0.28, gain=0.32)
    play_seq(40, SHAKU, mel_B, 0.98)
    # Fog Breakdown (48..55): Lonely misty Shakuhachi + Biwa Sawari
    play_seq(48, SHAKU, mel_A[:10], 0.88)
    for b in (48, 52):
        mx.add_mono(synth_biwa_sawari(40 if b == 48 else 47, dur_sec=2.8, vel=0.84, sawari_amt=0.68, seed=b * 19), b * 4.0 * mx.beat_sec, pan=-0.34, gain=0.40, reverb=0.44)
    # Full Highway Finale (56..83): Ryuteki + Shinobue + Kokyu + Hichiriki climax!
    play_ryu(56, mel_A, pan=-0.22, gain=0.38)
    play_seq(56, SHINO, mel_A, 0.92)
    play_seq(64, SHAKU, mel_B, 1.00)
    play_kok(64, [(bo, bt, m - 12, d, v * 0.86) for bo, bt, m, d, v in mel_B], pan=0.26, gain=0.32)
    play_ryu(72, mel_A, pan=-0.20, gain=0.40)
    play_seq(72, SHINO, mel_A, 0.96)
    for i, (bo, mn) in enumerate([(0, 76), (1, 79), (2, 78), (3, 76)]):
        mx.add_mono(synth_hichiriki_embai(float(mn), dur_sec=1.5, glide_from_semitones=-2.0, vel=0.72, seed=800 + i), (80 + bo) * 4.0 * mx.beat_sec, pan=0.20, gain=0.24, reverb=0.44)

    audio = mx.mixdown(
        rt60=2.05, predelay_ms=16.0, reverb_brightness=0.56, reverb_return=0.68,
        delay_beats=0.75, delay_feedback=0.30, delay_lp_hz=3200.0, delay_return=0.34,
        chorus_rate=0.38, chorus_depth_ms=3.6, chorus_return=0.30,
        warmth=0.25, width=1.22, low_shelf_db=2.2, mid_dip_db=-1.2, high_shelf_db=0.8,
        target_rms_db=-13.6, seed=9112,
    )
    out = OUT_DIR / "12_tdh_midnight_expressway.mp3"
    m = export_audio(audio, out, title="Tokyo Death Highway — Midnight Expressway", artist="The Last Noobian OST")
    return {
        "id": "12", "key": "tdh_cruise", "category": "HIGHWAY CRUISE",
        "filename": out.name, "title": "Tokyo Death Highway — Midnight Expressway", "jp": "東京死道 · 深夜高速",
        "usage": "Day/Dusk/Night expressway driving — hypnotic rolling 17-string Koto, Okedō-daiko & Shamisen road pulse",
        "bpm": "108 BPM", "musical_key": "E Hirajōshi / In-Sen",
        "style": "17-String Bass Koto, 13-String Koto (Oshide), Tsugaru Shamisen (Tataki), Ō-daiko, Okedō-daiko, Shime-daiko, Chappa, Shakuhachi, Ryūteki, Shinobue, Kokyū, Hichiriki, Shō & Rain",
        "loop": True, "duration_sec": m["duration_sec"],
        "duration_fmt": f"{int(m['duration_sec']//60)}:{int(m['duration_sec']%60):02d}",
        "size_mb": round(out.stat().st_size / 1048576, 2), "status": "ready",
    }


# =============================================================================
# TRACK 13: DEAD KONBINI — ROADSIDE SCAVENGE (70 BPM, A Iwato / Hirajoshi, ~3:05)
# =============================================================================
def compose_tdh_dead_konbini(bank: RolandBank) -> dict:
    bpm = 70.0
    total_bars = 54  # 54 * 4 * (60/70) = 185.14s (3m 05s)
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=9.0, seed=9113)

    # Eerie hollow night highway wind whistling through shattered convenience-store doors
    mx.add_stereo(synth_rain_bed(mx.loop_sec, gain=0.026, dark=True, seed=913), 0.0, reverb=0.22)

    KOTO = VoiceProfile(
        prog=107, gain=0.52, pan=-0.28, attack=0.005, decay=1.25, sustain=0.10, release=0.85,
        lp_hz=5600.0, reverb_send=0.56, delay_send=0.30,
    )
    SHAKU = VoiceProfile(
        prog=77, gain=0.48, pan=0.18, attack=0.16, decay=0.60, sustain=0.76, release=0.70,
        lp_hz=4400.0, vibrato_hz=4.2, vibrato_cents=16.0, vibrato_delay=0.35,
        reverb_send=0.66, delay_send=0.28,
    )

    # A Iwato / Hirajoshi eerie minimalist cycle (A - Bb - D - Eb - G)
    roots = [45, 45, 46, 46, 38, 38, 39, 39, 43]  # 9-bar irregular cycle (54 = 6 * 9!) -> deeply unsettling!
    koto_cells = [
        [57, 64, 65, 69],
        [57, 62, 65, 70],
        [58, 63, 69, 70],
        [58, 65, 69, 74],
        [50, 57, 62, 63],
        [50, 58, 63, 69],
        [51, 58, 63, 67],
        [51, 57, 62, 67],
        [55, 62, 63, 69],
    ]

    for bar in range(total_bars):
        idx = bar % 9
        root = roots[idx]
        cell = koto_cells[idx]
        t_bar = bar * 4.0 * mx.beat_sec
        tension = 0.65 if bar < 18 else (0.90 if bar < 36 else 1.00)

        # 1. Sparse 17-String Bass Koto subterranean pluck + occasional heavy Bonsho toll
        if bar % 2 == 0:
            mx.add_mono(synth_jushichigen_bass(root - 12 if root >= 45 else root, dur_sec=3.6, vel=0.72 * tension, bend_semitones=-0.5 if idx in (2, 6) else 0.0, seed=bar * 13), t_bar, pan=-0.06, gain=0.58, reverb=0.40)
        if bar % 18 == 0:
            mx.add_stereo(synth_bonsho_bell(freq_hz=110.0 if bar % 36 == 0 else 116.54, dur_sec=9.0, gain=0.32), t_bar, reverb=0.58)

        # 2. Ghostly Mokugyo wooden-fish knocks (like a dripping roof / flickering aisle clock)
        mx.add_mono(synth_mokugyo(freq_hz=390.0 if bar % 2 == 0 else 435.0, vel=0.54 * tension, seed=bar * 7), (bar * 4.0 + 1.0) * mx.beat_sec, pan=0.34 if bar % 2 == 0 else -0.34, gain=0.22, reverb=0.52, delay=0.26)
        if bar >= 9 and bar % 3 == 2:
            mx.add_mono(synth_mokugyo(freq_hz=465.0, vel=0.48 * tension, seed=bar * 11), (bar * 4.0 + 2.75) * mx.beat_sec, pan=-0.38, gain=0.18, reverb=0.54, delay=0.28)

        # 3. Fragile 13-String Koto droplets & haunting Oshide semitone bends
        for k, boff in enumerate([0.5, 1.75, 3.0]):
            if (bar + k) % 4 == 0 and bar < 18:
                continue
            mx.play(bank, KOTO, bar * 4.0 + boff, cell[k % len(cell)], 1.6, vel=0.48 * tension, human_ms=14.0)
        if bar % 3 == 1:
            mx.add_mono(synth_koto_oshide(cell[2], bend_semitones=1.0, dur_sec=2.6, vel=0.68 * tension), (bar * 4.0 + 2.0) * mx.beat_sec, pan=-0.32, gain=0.34, reverb=0.50, delay=0.22)

        # 4. Icy Gagaku Sho Iwato mist clouds + Buddhist Orin bowl shimmer
        if bar % 6 == 0:
            sho_k = "iwato_a" if idx < 5 else "iwato_d"
            mx.add_stereo(synth_sho_aitake(AITAKE[sho_k], dur_sec=9.5, attack=2.2, release=2.6, gain=0.14 * tension, brightness=0.54, seed=bar * 19), t_bar, reverb=0.60)
        if bar % 9 == 4:
            mx.add_stereo(synth_orin_bowl(freq_hz=440.0 if bar % 18 == 4 else 466.16, dur_sec=6.8, vel=0.64), (bar * 4.0 + 0.5) * mx.beat_sec, gain=0.22, reverb=0.64)
            mx.add_stereo(synth_kagura_suzu(dur_sec=1.3, shakes=3, vel=0.44, seed=bar * 29), (bar * 4.0 + 2.5) * mx.beat_sec, gain=0.16, reverb=0.58)

        # 5. Startling Biwa Sawari fret-buzzes & Noh Kotsuzumi/Otsuzumi shadows
        if bar % 6 == 3:
            mx.add_mono(synth_biwa_sawari(root, dur_sec=3.0, vel=0.82 * tension, sawari_amt=0.78, seed=bar * 31), (bar * 4.0 + 0.0) * mx.beat_sec, pan=0.30, gain=0.44, reverb=0.48, delay=0.24)
        if bar >= 18 and bar % 4 == 2:
            mx.add_mono(synth_kotsuzumi(195.0, bend_ratio=1.32, vel=0.72, seed=bar * 37), (bar * 4.0 + 2.5) * mx.beat_sec, pan=-0.36, gain=0.32, reverb=0.44)
        if bar >= 27 and bar % 9 == 8:
            mx.add_mono(synth_otsuzumi(vel=0.80, seed=bar * 41), (bar * 4.0 + 3.0) * mx.beat_sec, pan=0.36, gain=0.30, reverb=0.42)
            mx.add_mono(synth_hyoshigi(pitch_scale=0.92, vel=0.68, seed=bar * 43), (bar * 4.0 + 3.5) * mx.beat_sec, pan=-0.30, gain=0.22, reverb=0.46)

        # 6. Weeping Kokyu bowed dissonances, Shakuhachi sighs & eerie Nohkan breaths
        if bar % 6 == 1:
            kok_n = 69.0 if idx < 3 else (70.0 if idx < 6 else 75.0)
            mx.add_mono(synth_kokyu_bowed(kok_n, dur_sec=3.6, vel=0.68 * tension, glide_from=-1.0, eerie=True, seed=bar * 47), (bar * 4.0 + 0.5) * mx.beat_sec, pan=-0.26, gain=0.36, reverb=0.60, delay=0.20)
        if bar % 9 == 2:
            mx.play(bank, SHAKU, bar * 4.0 + 1.0, 74 if bar % 18 == 2 else 75, 3.2, vel=0.64 * tension, human_ms=16.0)
            mx.play(bank, SHAKU, bar * 4.0 + 4.5, 69, 2.8, vel=0.58 * tension, human_ms=16.0)
        if bar >= 18 and bar % 9 == 6:
            mx.add_mono(synth_nohkan_hishigi(81.0 if bar < 36 else 82.0, dur_sec=2.1, vel=0.66, shriek=(bar >= 36), seed=bar * 59), (bar * 4.0 + 1.5) * mx.beat_sec, pan=0.32, gain=0.24, reverb=0.62, delay=0.26)
        if bar >= 36 and bar % 9 == 0:
            mx.add_mono(synth_odaiko(freq_hz=52.0, vel=0.76, dur_sec=1.8, seed=bar * 67), t_bar, pan=0.0, gain=0.38, reverb=0.54)

    audio = mx.mixdown(
        rt60=3.10, predelay_ms=26.0, reverb_brightness=0.44, reverb_return=0.82,
        delay_beats=0.75, delay_feedback=0.40, delay_lp_hz=2600.0, delay_return=0.44,
        chorus_rate=0.24, chorus_depth_ms=4.5, chorus_return=0.34,
        warmth=0.24, width=1.24, low_shelf_db=2.2, mid_dip_db=-1.6, high_shelf_db=0.4,
        target_rms_db=-14.6, seed=9113,
    )
    out = OUT_DIR / "13_tdh_dead_konbini_scavenge.mp3"
    m = export_audio(audio, out, title="Dead Konbini — Roadside Scavenge", artist="The Last Noobian OST")
    return {
        "id": "13", "key": "tdh_scavenge", "category": "ROADSIDE SCAVENGE",
        "filename": out.name, "title": "Dead Konbini — Roadside Scavenge", "jp": "廃コンビニ · 路肩探索",
        "usage": "Engine off / on-foot looting inside dead konbini, koban stations & roadside shrines — eerie 9-bar Iwato suspense",
        "bpm": "70 BPM (9-Bar Cycle)", "musical_key": "A Iwato / Hirajōshi",
        "style": "13-String Koto (Oshide), 17-String Bass Koto, Biwa Sawari, Weeping Kokyū, Shō Iwato Clusters, Mokugyo, Shakuhachi, Nohkan, Kotsuzumi, Ōtsuzumi, Bonshō, Orin, Kagura-suzu & Night Wind",
        "loop": True, "duration_sec": m["duration_sec"],
        "duration_fmt": f"{int(m['duration_sec']//60)}:{int(m['duration_sec']%60):02d}",
        "size_mb": round(out.stat().st_size / 1048576, 2), "status": "ready",
    }


# =============================================================================
# TRACK 14: HYAKKI PURSUIT — BLOOD MOON CONVOY (148 BPM, D In-Sen, ~2:55)
# =============================================================================
def compose_tdh_bloodmoon_pursuit(bank: RolandBank) -> dict:
    bpm = 148.0
    total_bars = 108  # 108 * 4 * (60/148) = 175.14s (2m 55s)
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=6.5, seed=9114)

    SHAM = VoiceProfile(
        prog=106, gain=0.72, pan=0.22, attack=0.002, decay=0.30, sustain=0.10, release=0.16,
        lp_hz=7600.0, reverb_send=0.24, delay_send=0.12,
    )
    KOTO = VoiceProfile(
        prog=107, gain=0.58, pan=-0.30, attack=0.003, decay=0.55, sustain=0.12, release=0.35,
        lp_hz=7000.0, reverb_send=0.32, delay_send=0.16,
    )
    SHINO = VoiceProfile(
        prog=73, gain=0.54, pan=-0.20, attack=0.030, decay=0.26, sustain=0.82, release=0.26,
        lp_hz=6400.0, vibrato_hz=5.8, vibrato_cents=15.0, vibrato_delay=0.16,
        reverb_send=0.42, delay_send=0.16,
    )
    TAIKO = PRESETS["taiko"]

    # Relentless D In-Sen galloping pursuit progression (D - Eb - C - Bb - A - G - Eb - A)
    prog_A = [38, 38, 39, 39, 36, 36, 34, 33]
    prog_B = [43, 43, 39, 39, 38, 36, 34, 33]

    for bar in range(total_bars):
        # Sections: Ambush Launch (0..7) -> Chase I (8..39) -> Bridge Assault (40..55) ->
        #           Hyoshigi Ambush Reset (56..63) -> Maximum Blood Moon Frenzy (64..107)
        if bar < 8:
            sec = "launch"
            root = prog_A[bar % 8]
            energy = 0.80 + 0.025 * bar
        elif bar < 40:
            sec = "chase1"
            root = prog_A[(bar - 8) % 8]
            energy = 0.94
        elif bar < 56:
            sec = "bridge"
            root = prog_B[(bar - 40) % 8]
            energy = 0.96
        elif bar < 64:
            sec = "ambush_reset"
            root = 38 if bar < 60 else 33
            energy = 0.72 + 0.04 * (bar - 56)
        else:
            sec = "frenzy"
            root = prog_A[(bar - 64) % 8] if bar < 88 else prog_B[(bar - 88) % 8]
            energy = 1.00

        t_bar = bar * 4.0 * mx.beat_sec

        # 1. Galloping 17-String Bass Koto + O-daiko chest-shaking pursuit beat!
        if sec == "ambush_reset":
            # Dramatic half-time dread reset -> accelerating Hyoshigi ramp!
            if bar % 2 == 0:
                mx.add_mono(synth_odaiko(freq_hz=54.0, vel=0.90, dur_sec=1.3, seed=bar * 7), t_bar, pan=0.0, gain=0.52, reverb=0.40)
                mx.add_mono(synth_jushichigen_bass(root, dur_sec=1.8, vel=0.84, seed=bar * 11), t_bar, pan=-0.04, gain=0.60, reverb=0.26)
            if bar == 56:
                mx.add_stereo(synth_dora_gong(freq_hz=92.5, dur_sec=6.5, vel=0.82, seed=560), t_bar, reverb=0.44)
                mx.add_stereo(synth_sho_aitake(AITAKE["iwato_d"], dur_sec=6.2, attack=1.2, release=1.4, gain=0.16, brightness=0.72, seed=561), t_bar, reverb=0.46)
            # Accelerating Hyoshigi + Shime-daiko build across bars 60..63!
            if bar >= 60:
                sub_n = 4 if bar == 60 else (6 if bar == 61 else (8 if bar == 62 else 12))
                for k in range(sub_n):
                    bt_k = bar * 4.0 + (4.0 * k / sub_n)
                    mx.add_mono(synth_hyoshigi(pitch_scale=0.96 + 0.015 * k, vel=0.64 + 0.03 * k, seed=bar * 97 + k), bt_k * mx.beat_sec, pan=0.30 if k % 2 == 0 else -0.30, gain=0.26, reverb=0.22)
                    mx.add_mono(synth_shime_daiko(rim=False, vel=0.60 + 0.03 * k, seed=bar * 89 + k), bt_k * mx.beat_sec, pan=-0.18 if k % 2 == 0 else 0.18, gain=0.30, reverb=0.20)
        else:
            # GALLOPING PURSUIT RHYTHM (1, 1.75, 2, 3, 3.5 — feels like hooves/tires tearing up asphalt!)
            for boff, gv in [(0.0, 0.94), (0.75, 0.72), (1.0, 0.80), (2.0, 0.90), (2.75, 0.72), (3.0, 0.82), (3.5, 0.76)]:
                mx.add_mono(synth_jushichigen_bass(root if boff != 3.5 else root + 7, dur_sec=0.55, vel=gv * energy, seed=bar * 29 + int(boff * 10)), (bar * 4.0 + boff) * mx.beat_sec, pan=-0.04, gain=0.56, reverb=0.16)

            # Heavy Kumi-Daiko Pursuit Engine
            mx.add_mono(synth_odaiko(freq_hz=58.0, vel=0.92 * energy, dur_sec=0.85, seed=bar * 7), t_bar, pan=0.0, gain=0.48, reverb=0.26)
            mx.add_mono(synth_odaiko(freq_hz=62.0, vel=0.78 * energy, dur_sec=0.65, seed=bar * 13), (bar * 4.0 + 2.0) * mx.beat_sec, pan=0.0, gain=0.38, reverb=0.24)
            # Okedo syncopations + Shime-daiko kizami rims
            for boff, rim in [(0.5, True), (1.0, False), (1.5, True), (2.5, True), (3.0, False), (3.5, True), (3.75, True)]:
                mx.add_mono(synth_shime_daiko(rim=rim, vel=(0.82 if not rim else 0.66) * energy, seed=bar * 31 + int(boff * 10)), (bar * 4.0 + boff) * mx.beat_sec, pan=-0.26 if rim else 0.18, gain=0.34 if not rim else 0.24, reverb=0.18)
            mx.add_mono(synth_okedo_daiko(freq_hz=144.0, rim=False, vel=0.84 * energy, seed=bar * 17), (bar * 4.0 + 1.5) * mx.beat_sec, pan=-0.22, gain=0.38, reverb=0.20)
            mx.add_mono(synth_okedo_daiko(freq_hz=154.0, rim=False, vel=0.84 * energy, seed=bar * 19), (bar * 4.0 + 3.5) * mx.beat_sec, pan=0.22, gain=0.38, reverb=0.20)
            # Urgent Chappa + Kane battle bell!
            for st in range(4):
                mx.add_mono(synth_chappa(open_cym=(st == 0 and bar % 8 == 0), vel=0.58 * energy, seed=bar * 43 + st), (bar * 4.0 + st + 0.5) * mx.beat_sec, pan=0.34, gain=0.26, reverb=0.18)
            if sec in ("bridge", "frenzy"):
                mx.add_mono(synth_kane_bell(accent=(bar % 2 == 0), vel=0.68 * energy, seed=bar * 47), (bar * 4.0 + (0.0 if bar % 2 == 0 else 2.0)) * mx.beat_sec, pan=-0.36, gain=0.24, reverb=0.22)
            if bar % 4 == 3:
                mx.add_mono(synth_otsuzumi(vel=0.88 * energy, seed=bar * 53), (bar * 4.0 + 3.5) * mx.beat_sec, pan=0.28, gain=0.34, reverb=0.22)
                mx.play(bank, TAIKO, bar * 4.0 + 3.75, 48, 0.35, vel=0.86 * energy, human_ms=4.0)

        # 2. Blistering Tsugaru Shamisen & 13-String Koto Chase Ostinato!
        if sec != "ambush_reset":
            r_hi = root + 24
            # Fierce D In-Sen Shamisen riff (D - Eb - G - A - C - D!)
            intervals = [0, 7, 1, 7, 5, 7, 10, 7] if root == 38 else [0, 7, 5, 7, 12, 7, 5, 3]
            for st, iv in enumerate(intervals):
                mx.play(bank, SHAM, bar * 4.0 + st * 0.5, r_hi + iv, 0.34, vel=(0.88 if st in (0, 2, 4, 6) else 0.72) * energy, human_ms=4.0)
            if bar % 2 == 0:
                mx.add_mono(synth_tsugaru_tataki(r_hi, dur_sec=0.38, vel=0.90 * energy, seed=bar * 59), t_bar, pan=0.26, gain=0.34, reverb=0.18)
            # Dual Koto harmonic slashes on offbeats
            if sec in ("chase1", "bridge", "frenzy"):
                for st in (0, 2, 4, 6):
                    mx.play(bank, KOTO, bar * 4.0 + st * 0.5, r_hi + intervals[st] - 12, 0.45, vel=0.66 * energy, human_ms=5.0)

        # Occasional Dora Gong + Sho Blood Moon swells on 16-bar drops
        if bar in (8, 40, 64, 88):
            mx.add_stereo(synth_dora_gong(freq_hz=98.0, dur_sec=5.5, vel=0.80, seed=bar * 71), t_bar, reverb=0.40)
            mx.add_stereo(synth_sho_aitake(AITAKE["insen_d"], dur_sec=5.8, attack=0.9, release=1.2, gain=0.13, brightness=0.72, seed=bar * 73), t_bar, reverb=0.42)

    # Fierce D In-Sen Chase Melodies (Shinobue, Ryuteki, Hichiriki & Nohkan!)
    chase_A = [
        (0, 0.0, 74, 0.7, 0.90), (0, 1.0, 75, 0.7, 0.88), (0, 2.0, 79, 1.4, 0.94),
        (1, 0.0, 81, 0.8, 0.94), (1, 1.0, 79, 0.7, 0.88), (1, 2.0, 75, 0.8, 0.88), (1, 3.0, 74, 0.8, 0.86),
        (2, 0.0, 75, 1.2, 0.92), (2, 1.5, 79, 0.7, 0.88), (2, 2.5, 81, 1.3, 0.94),
        (3, 0.0, 84, 1.4, 0.96), (3, 2.0, 81, 0.8, 0.90), (3, 3.0, 79, 0.8, 0.88),
        (4, 0.0, 79, 1.0, 0.92), (4, 1.5, 77, 0.7, 0.86), (4, 2.5, 75, 1.2, 0.90),
        (5, 0.0, 74, 1.0, 0.88), (5, 1.5, 72, 0.8, 0.86), (5, 2.5, 74, 1.2, 0.90),
        (6, 0.0, 75, 1.0, 0.92), (6, 1.5, 79, 0.8, 0.92), (6, 2.5, 81, 1.2, 0.96),
        (7, 0.0, 82, 1.4, 0.96), (7, 2.0, 81, 1.4, 0.94),
    ]
    chase_B = [
        (0, 0.0, 79, 1.2, 0.92), (0, 1.5, 81, 0.8, 0.92), (0, 2.5, 84, 1.3, 0.96),
        (1, 0.0, 86, 1.5, 0.98), (1, 2.0, 84, 0.8, 0.92), (1, 3.0, 81, 0.8, 0.90),
        (2, 0.0, 82, 1.4, 0.94), (2, 2.0, 79, 1.4, 0.90),
        (3, 0.0, 81, 1.5, 0.94), (3, 2.0, 75, 1.4, 0.90),
        (4, 0.0, 74, 1.2, 0.92), (4, 1.5, 75, 0.8, 0.90), (4, 2.5, 79, 1.3, 0.94),
        (5, 0.0, 81, 1.2, 0.94), (5, 1.5, 84, 1.0, 0.96), (5, 2.5, 86, 1.3, 0.98),
        (6, 0.0, 87, 1.6, 0.98), (6, 2.0, 86, 1.4, 0.94),
        (7, 0.0, 84, 1.2, 0.94), (7, 1.5, 81, 1.8, 0.94),
    ]

    def play_shino(start_bar: int, seq, scale: float = 1.0):
        for bo, bt, m, d, v in seq:
            mx.play(bank, SHINO, (start_bar + bo) * 4.0 + bt, m, d, vel=v * scale, human_ms=5.0)

    def play_ryu(start_bar: int, seq, pan: float = 0.22, gain: float = 0.38):
        for i, (bo, bt, m, d, v) in enumerate(seq):
            t_r = ((start_bar + bo) * 4.0 + bt) * mx.beat_sec
            mx.add_mono(synth_ryuteki(float(m), dur_sec=d * mx.beat_sec, vel=v, glide_from=-1.0, seed=start_bar * 79 + i), t_r, pan=pan, gain=gain, reverb=0.36, delay=0.14)

    def play_hich(start_bar: int, seq, pan: float = -0.24, gain: float = 0.28):
        for i, (bo, bt, m, d, v) in enumerate(seq[::2]):
            t_h = ((start_bar + bo) * 4.0 + bt) * mx.beat_sec
            mx.add_mono(synth_hichiriki_embai(float(m - 12 if m > 80 else m), dur_sec=d * mx.beat_sec, glide_from_semitones=-2.0, vel=v * 0.90, seed=start_bar * 83 + i), t_h, pan=pan, gain=gain, reverb=0.38)

    play_ryu(8,  chase_A, pan=0.20, gain=0.36)
    play_shino(16, chase_A, 0.96)
    play_ryu(24, chase_A, pan=0.22, gain=0.38)
    play_hich(24, chase_A, pan=-0.26, gain=0.26)
    play_shino(32, chase_A, 1.00)
    # Bridge Assault (40..55): Soaring Ryuteki + Hichiriki + Kokyu war cry!
    play_ryu(40, chase_B, pan=0.22, gain=0.40)
    play_hich(40, chase_B, pan=-0.24, gain=0.30)
    play_shino(48, chase_B, 1.02)
    # Ambush Reset (56..63): Piercing Nohkan Hishigi warning cry!
    mx.add_mono(synth_nohkan_hishigi(86.0, dur_sec=1.6, vel=0.82, shriek=True, seed=580), 58 * 4.0 * mx.beat_sec, pan=0.30, gain=0.30, reverb=0.48, delay=0.20)
    mx.add_mono(synth_biwa_sawari(50, dur_sec=2.0, vel=0.90, sawari_amt=0.78, seed=590), 59 * 4.0 * mx.beat_sec, pan=-0.32, gain=0.44, reverb=0.38)
    # Maximum Blood Moon Frenzy (64..107): ALL winds + Shamisen + Taiko at 100%!
    play_shino(64, chase_A, 1.02)
    play_ryu(64,  chase_A, pan=0.24, gain=0.38)
    play_shino(72, chase_A, 1.02)
    play_hich(72, chase_A, pan=-0.24, gain=0.30)
    play_ryu(80,  chase_A, pan=0.22, gain=0.40)
    play_shino(88, chase_B, 1.04)
    play_ryu(88,  chase_B, pan=0.22, gain=0.40)
    play_hich(96, chase_B, pan=-0.24, gain=0.32)
    play_shino(96, chase_B, 1.04)
    mx.add_mono(synth_nohkan_hishigi(86.0, dur_sec=1.1, vel=0.84, shriek=True, seed=1040), 104 * 4.0 * mx.beat_sec, pan=0.32, gain=0.30, reverb=0.42)
    mx.add_mono(synth_nohkan_hishigi(87.0, dur_sec=1.2, vel=0.86, shriek=True, seed=1060), 106 * 4.0 * mx.beat_sec, pan=-0.32, gain=0.30, reverb=0.42)

    audio = mx.mixdown(
        rt60=1.70, predelay_ms=14.0, reverb_brightness=0.62, reverb_return=0.60,
        delay_beats=0.5, delay_feedback=0.26, delay_lp_hz=3600.0, delay_return=0.28,
        chorus_rate=0.45, chorus_depth_ms=3.2, chorus_return=0.24,
        warmth=0.30, width=1.22, low_shelf_db=2.8, mid_dip_db=-1.0, high_shelf_db=1.0,
        target_rms_db=-12.4, seed=9114,
    )
    out = OUT_DIR / "14_tdh_bloodmoon_pursuit.mp3"
    m = export_audio(audio, out, title="Hyakki Pursuit — Blood Moon Convoy", artist="The Last Noobian OST")
    return {
        "id": "14", "key": "tdh_pursuit", "category": "BLOOD MOON CHASE",
        "filename": out.name, "title": "Hyakki Pursuit — Blood Moon Convoy", "jp": "百鬼追走 · 紅月突破",
        "usage": "Nightfall & Blood Moon moving highway chase — relentless galloping Kumi-Daiko & Tsugaru Shamisen turret battle",
        "bpm": "148 BPM (Gallop)", "musical_key": "D In-Sen",
        "style": "Ō-daiko, Okedō-daiko, Shime-daiko, Chappa, Kane Battle Bell, Ōtsuzumi, Accelerating Hyōshigi, Dora Gong, 17-String Bass Koto, Tsugaru Shamisen (Tataki), 13-String Koto, Biwa, Shinobue, Ryūteki, Hichiriki, Shō & Nohkan",
        "loop": True, "duration_sec": m["duration_sec"],
        "duration_fmt": f"{int(m['duration_sec']//60)}:{int(m['duration_sec']%60):02d}",
        "size_mb": round(out.stat().st_size / 1048576, 2), "status": "ready",
    }


def main():
    t0 = time.perf_counter()
    bank = RolandBank()
    metas = []
    for name, fn in [
        ("Track 12: Tokyo Death Highway — Midnight Expressway", compose_tdh_midnight_expressway),
        ("Track 13: Dead Konbini — Roadside Scavenge", compose_tdh_dead_konbini),
        ("Track 14: Hyakki Pursuit — Blood Moon Convoy", compose_tdh_bloodmoon_pursuit),
    ]:
        print(f"[TDHPackA] Rendering {name}...")
        meta = fn(bank)
        metas.append(meta)
        print(f"  -> {meta['filename']} ({meta['duration_fmt']}, {meta['size_mb']} MB)")
    (OUT_DIR / "_tdh_a.json").write_text(json.dumps(metas, indent=2), encoding="utf-8")
    print(f"[TDHPackA] Finished 3 tracks in {time.perf_counter() - t0:.1f}s")


if __name__ == "__main__":
    main()
