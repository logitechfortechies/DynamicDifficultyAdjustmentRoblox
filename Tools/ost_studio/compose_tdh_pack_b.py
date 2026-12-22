"""
The Last Noobian — TOKYO DEATH HIGHWAY (東京死道) Pure Traditional Japanese Wagakki OST Pack B
Saves to audio/ost_highway/ (ZERO Western instruments — 100% 20-instrument Wagakki orchestra):
  15_tdh_shrine_waystation.mp3   — 10 km Safe Shrine Waystation Hearth (80 BPM, G Yo / Ritsu, ~3:00)
  16_tdh_barrier_zero_80km.mp3   — 80 km Containment Bridge Final Siege (77 -> 154 BPM, C In-Sen, ~3:07)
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
    synth_horagai_conch,
    synth_jushichigen_bass,
    synth_kokyu_bowed,
    synth_mokugyo,
    synth_odaiko,
    synth_okedo_daiko,
    synth_ryuteki,
    synth_tsugaru_tataki,
)


# =============================================================================
# TRACK 15: TORII WAYSTATION — SAFE HAVEN HEARTH (80 BPM, G Yo / Ritsu, ~3:00)
# =============================================================================
def compose_tdh_shrine_waystation(bank: RolandBank) -> dict:
    bpm = 80.0
    total_bars = 60  # 60 * 4 * (60/80) = 180.00s (3m 00s exact!)
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=8.5, seed=9115)

    # Warm gentle rain falling on the Waystation temple eaves outside the lantern barrier
    mx.add_stereo(synth_rain_bed(mx.loop_sec, gain=0.022, dark=False, seed=915), 0.0, reverb=0.16)

    KOTO = VoiceProfile(
        prog=107, gain=0.62, pan=0.28, attack=0.004, decay=1.15, sustain=0.14, release=0.75,
        lp_hz=6800.0, reverb_send=0.48, delay_send=0.22,
    )
    KOTO2 = VoiceProfile(
        prog=107, gain=0.46, pan=-0.34, attack=0.005, decay=1.05, sustain=0.12, release=0.68,
        lp_hz=6200.0, reverb_send=0.52, delay_send=0.26,
    )
    SHAM = VoiceProfile(
        prog=106, gain=0.44, pan=-0.22, attack=0.004, decay=0.50, sustain=0.10, release=0.28,
        lp_hz=6200.0, reverb_send=0.38, delay_send=0.16,
    )
    SHAKU = VoiceProfile(
        prog=77, gain=0.56, pan=-0.16, attack=0.12, decay=0.55, sustain=0.80, release=0.65,
        lp_hz=5000.0, vibrato_hz=4.4, vibrato_cents=14.0, vibrato_delay=0.30,
        reverb_send=0.58, delay_send=0.24,
    )

    # Warm G Yo / Ritsu noble safe-haven progression (G - A - C - D - E!)
    # (bass17_root, koto_voicing, sho_chord)
    sho_g = [67, 69, 74, 76, 79, 81]  # Warm G-A-D-E imperial sanctuary cluster
    sho_c = [60, 67, 72, 74, 76, 79]  # Open C-G-D-E hearth glow
    sho_e = [64, 67, 71, 74, 76, 79]  # Tender Em9 lantern shelter

    prog_A = [
        (43, [55, 62, 67, 69, 74], sho_g),  # Gsus2 (warm arrival)
        (40, [52, 59, 64, 67, 71], sho_e),  # Em7
        (36, [48, 55, 60, 62, 67], sho_c),  # Cadd9
        (38, [50, 57, 62, 64, 69], sho_g),  # Dsus4
        (43, [55, 62, 67, 71, 74], sho_g),  # G
        (40, [52, 57, 62, 67, 71], sho_e),  # Em11
        (36, [48, 55, 60, 64, 67], sho_c),  # Cmaj
        (38, [50, 55, 60, 62, 69], sho_g),  # D7sus -> G
    ]
    prog_B = [
        (36, [48, 55, 60, 64, 71], sho_c),  # Cmaj7 (hearth warmth!)
        (38, [50, 57, 62, 67, 69], sho_g),  # Dsus
        (40, [52, 59, 64, 67, 74], sho_e),  # Em7
        (43, [55, 62, 67, 69, 74], sho_g),  # Gsus2
        (36, [48, 55, 60, 62, 67], sho_c),  # Cadd9
        (45, [57, 60, 64, 67, 72], sho_e),  # Am7
        (38, [50, 57, 62, 64, 69], sho_g),  # Dsus
        (38, [50, 55, 62, 64, 69], sho_g),  # Dsus4 -> gentle resolve
    ]

    for bar in range(total_bars):
        if bar < 4:
            sec = "arrive"
            root, k_notes, sho_c_notes = prog_A[bar % 4]
            energy = 0.65 + 0.06 * bar
        elif bar < 28:
            sec = "hearth"
            root, k_notes, sho_c_notes = prog_A[(bar - 4) % 8]
            energy = 0.86
        elif bar < 44:
            sec = "bridge"
            root, k_notes, sho_c_notes = prog_B[(bar - 28) % 8]
            energy = 0.94
        else:
            sec = "return"
            root, k_notes, sho_c_notes = prog_A[(bar - 44) % 8]
            energy = 0.90 if bar < 56 else 0.78

        t_bar = bar * 4.0 * mx.beat_sec

        # 1. Warm grounded 17-String Bass Koto
        mx.add_mono(synth_jushichigen_bass(root, dur_sec=2.8, vel=0.76 * energy, seed=bar * 13), t_bar, pan=-0.04, gain=0.60, reverb=0.28)
        if sec != "arrive":
            mx.add_mono(synth_jushichigen_bass(root + 7, dur_sec=1.6, vel=0.56 * energy, seed=bar * 17), (bar * 4.0 + 2.5) * mx.beat_sec, pan=-0.04, gain=0.46, reverb=0.28)

        # 2. Gentle Lantern-Lit Koto Waterfall Arpeggios & Dual-Koto shimmer
        pat = [0, 1, 2, 4, 3, 2, 4, 1]
        for st, ki in enumerate(pat):
            mx.play(bank, KOTO, bar * 4.0 + st * 0.5, k_notes[ki], 1.15, vel=(0.56 if st % 2 == 0 else 0.42) * energy, human_ms=11.0)
        if sec in ("hearth", "bridge", "return") and bar % 2 == 1:
            # High crystalline Koto2 upward glissando sweep!
            for gi, kn in enumerate(k_notes):
                mx.play(bank, KOTO2, bar * 4.0 + 3.0 + gi * 0.14, kn + 12, 1.3, vel=(0.36 + 0.04 * gi) * energy, human_ms=6.0)
        if bar % 4 == 2:
            mx.add_mono(synth_koto_oshide(k_notes[2], bend_semitones=2.0, dur_sec=2.2, vel=0.66 * energy), (bar * 4.0 + 1.5) * mx.beat_sec, pan=0.30, gain=0.30, reverb=0.42)

        # 3. Relaxed Shrine Percussion: Warm Kotsuzumi + Soft Mokugyo + Sacred Kagura-suzu & Orin
        if sec != "arrive":
            mx.add_mono(synth_kotsuzumi(205.0, bend_ratio=1.24, vel=0.68 * energy, seed=bar * 19), (bar * 4.0 + 1.0) * mx.beat_sec, pan=-0.30, gain=0.28, reverb=0.34)
            mx.add_mono(synth_kotsuzumi(228.0, bend_ratio=1.18, vel=0.62 * energy, seed=bar * 23), (bar * 4.0 + 3.0) * mx.beat_sec, pan=0.28, gain=0.24, reverb=0.34)
            if bar % 2 == 0:
                mx.add_mono(synth_odaiko(freq_hz=64.0, vel=0.64 * energy, dur_sec=1.3, seed=bar * 29), t_bar, pan=0.0, gain=0.26, reverb=0.40)
            if sec == "bridge":
                # Subtle gentle Shamisen plucking pulse while trading with Waystation Keeper
                for boff, iv in [(0.5, 0), (1.5, 7), (2.5, 12), (3.5, 7)]:
                    mx.play(bank, SHAM, bar * 4.0 + boff, root + 24 + iv, 0.55, vel=0.48 * energy, human_ms=10.0)
        if bar % 8 == 0:
            mx.add_stereo(synth_sho_aitake(sho_c_notes, dur_sec=8.8, attack=2.0, release=2.4, gain=0.14 if sec == "bridge" else 0.10, brightness=0.58, seed=bar * 31), t_bar, reverb=0.52)
            mx.add_stereo(synth_kagura_suzu(dur_sec=1.2, shakes=3, vel=0.52, seed=bar * 37), t_bar, gain=0.18, reverb=0.52)
            mx.add_stereo(synth_orin_bowl(freq_hz=783.99 if bar % 16 == 0 else 587.33, dur_sec=6.0, vel=0.62), (bar * 4.0 + 0.5) * mx.beat_sec, gain=0.18, reverb=0.56)
        if bar in (0, 28, 44):
            mx.add_stereo(synth_bonsho_bell(freq_hz=98.0, dur_sec=8.5, gain=0.26), t_bar, reverb=0.56)

    # Warm, Noble Safe-Haven Melodies (G Yo: G-A-B-D-E)
    def play_shaku(start_bar: int, seq, scale: float = 1.0):
        for bo, bt, m, d, v in seq:
            mx.play(bank, SHAKU, (start_bar + bo) * 4.0 + bt, m, d, vel=v * scale, human_ms=12.0)

    def play_ryu(start_bar: int, seq, pan: float = 0.20, gain: float = 0.34):
        for i, (bo, bt, m, d, v) in enumerate(seq):
            t_r = ((start_bar + bo) * 4.0 + bt) * mx.beat_sec
            mx.add_mono(synth_ryuteki(float(m), dur_sec=d * mx.beat_sec, vel=v, glide_from=-1.0, seed=start_bar * 67 + i), t_r, pan=pan, gain=gain, reverb=0.50, delay=0.18)

    def play_kok(start_bar: int, seq, pan: float = -0.26, gain: float = 0.30):
        for i, (bo, bt, m, d, v) in enumerate(seq):
            t_k = ((start_bar + bo) * 4.0 + bt) * mx.beat_sec
            mx.add_mono(synth_kokyu_bowed(float(m), dur_sec=d * mx.beat_sec, vel=v, glide_from=-1.0 if i % 2 == 0 else 0.0, eerie=False, seed=start_bar * 71 + i), t_k, pan=pan, gain=gain, reverb=0.52, delay=0.14)

    mel_A = [
        (0, 0.5, 74, 1.6, 0.78), (0, 2.5, 76, 1.3, 0.80),
        (1, 0.0, 79, 2.0, 0.84), (1, 2.5, 76, 1.2, 0.76),
        (2, 0.0, 74, 1.6, 0.80), (2, 2.0, 72, 1.6, 0.78),
        (3, 0.0, 74, 2.6, 0.82),
        (4, 0.5, 79, 1.5, 0.82), (4, 2.5, 81, 1.3, 0.84),
        (5, 0.0, 83, 1.8, 0.86), (5, 2.0, 79, 1.6, 0.80),
        (6, 0.0, 76, 1.6, 0.82), (6, 2.0, 74, 1.6, 0.78),
        (7, 0.0, 71, 1.8, 0.78), (7, 2.0, 74, 1.6, 0.80),
    ]
    mel_B = [
        (0, 0.0, 79, 1.8, 0.82), (0, 2.0, 81, 1.6, 0.84),
        (1, 0.0, 83, 2.2, 0.88), (1, 2.5, 81, 1.2, 0.82),
        (2, 0.0, 79, 1.8, 0.84), (2, 2.0, 76, 1.6, 0.80),
        (3, 0.0, 74, 2.4, 0.82),
        (4, 0.5, 76, 1.5, 0.82), (4, 2.5, 79, 1.4, 0.84),
        (5, 0.0, 81, 2.0, 0.86), (5, 2.5, 79, 1.3, 0.82),
        (6, 0.0, 76, 1.8, 0.82), (6, 2.0, 74, 1.6, 0.80),
        (7, 0.0, 74, 2.6, 0.80),
    ]

    play_shaku(4,  mel_A, 0.94)
    play_ryu(12,   mel_A, pan=0.18, gain=0.34)
    play_kok(20,   [(bo, bt, m - 12, d, v * 0.84) for bo, bt, m, d, v in mel_A], pan=-0.26, gain=0.30)
    play_shaku(20, mel_A, 0.88)
    # Hearth Bridge (28..43): Warm Ryuteki + Kokyu + Shakuhachi prayer duet!
    play_ryu(28,   mel_B, pan=0.20, gain=0.38)
    play_kok(28,   [(bo, bt, m - 12, d, v * 0.86) for bo, bt, m, d, v in mel_B], pan=-0.26, gain=0.32)
    play_shaku(36, mel_B, 0.96)
    # Gentle Return (44..59)
    play_ryu(44,   mel_A, pan=0.18, gain=0.34)
    play_shaku(52, [t for t in mel_A if t[0] < 6], 0.88)

    audio = mx.mixdown(
        rt60=2.55, predelay_ms=20.0, reverb_brightness=0.58, reverb_return=0.72,
        delay_beats=0.75, delay_feedback=0.30, delay_lp_hz=3300.0, delay_return=0.34,
        chorus_rate=0.34, chorus_depth_ms=4.0, chorus_return=0.32,
        warmth=0.22, width=1.20, low_shelf_db=2.0, mid_dip_db=-1.2, high_shelf_db=0.8,
        target_rms_db=-14.2, seed=9115,
    )
    out = OUT_DIR / "15_tdh_shrine_waystation.mp3"
    m = export_audio(audio, out, title="Torii Waystation — Safe Haven Hearth", artist="The Last Noobian OST")
    return {
        "id": "15", "key": "tdh_waystation", "category": "SAFE WAYSTATION",
        "filename": out.name, "title": "Torii Waystation — Safe Haven Hearth", "jp": "鳥居関所 · 安息の灯",
        "usage": "Inside 10 km Safe Shrine Waystations — warm relief while trading, welding armor, refueling or ringing Extraction Bell",
        "bpm": "80 BPM", "musical_key": "G Yo / Ritsu",
        "style": "Dual 13-String Koto (Oshide & Glissandos), 17-String Bass Koto, Shakuhachi, Ryūteki, Kokyū, Shō Hearth Cluster, Kotsuzumi, Shamisen, Kagura-suzu, Orin, Bonshō & Shrine Rain",
        "loop": True, "duration_sec": m["duration_sec"],
        "duration_fmt": f"{int(m['duration_sec']//60)}:{int(m['duration_sec']%60):02d}",
        "size_mb": round(out.stat().st_size / 1048576, 2), "status": "ready",
    }


# =============================================================================
# TRACK 16: BARRIER ZERO — 80 KM CONTAINMENT BRIDGE FINALE (77 -> 154 BPM, C In-Sen, ~3:07)
# =============================================================================
def compose_tdh_barrier_zero_80km(bank: RolandBank) -> dict:
    bpm = 154.0
    total_bars = 120  # 120 * 4 * (60/154) = 187.01s (3m 07s) — seamless grand siege loop!
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=7.0, seed=9116)

    SHAM = VoiceProfile(
        prog=106, gain=0.72, pan=0.22, attack=0.002, decay=0.28, sustain=0.10, release=0.14,
        lp_hz=7600.0, reverb_send=0.24, delay_send=0.12,
    )
    KOTO = VoiceProfile(
        prog=107, gain=0.60, pan=-0.28, attack=0.003, decay=0.50, sustain=0.12, release=0.32,
        lp_hz=7200.0, reverb_send=0.32, delay_send=0.14,
    )
    SHINO = VoiceProfile(
        prog=73, gain=0.56, pan=-0.18, attack=0.028, decay=0.24, sustain=0.82, release=0.24,
        lp_hz=6600.0, vibrato_hz=6.0, vibrato_cents=16.0, vibrato_delay=0.14,
        reverb_send=0.40, delay_send=0.14,
    )
    TAIKO = PRESETS["taiko"]

    # Epic C In-Sen war siege progression (C - Db - G - Ab - Bb - C!)
    prog_A = [36, 36, 37, 37, 43, 43, 44, 43]  # C - Db - G - Ab - G
    prog_B = [41, 41, 39, 39, 37, 37, 34, 43]  # F - Eb - Db - Bb - G (drawbridge climax!)

    for bar in range(total_bars):
        # Jo-Ha-Kyu architecture inside seamless 154 BPM loop:
        #   0..11   : Half-time (77 BPM feel!) Samurai Horagai Conch + Giant Bonsho + accelerating Hyoshigi Kizami
        #   12..43  : Phase I Bridge Siege (Full 154 BPM Kodo War Taiko + Shamisen + Koto + Winds)
        #   44..59  : Phase I War Hymn Bridge (prog_B soaring Ryuteki + Hichiriki + Kokyu)
        #   60..67  : Eye of the Eclipse (60..63 stark Orin + Horagai + Nohkan -> 64..67 Hyoshigi Kizami explosion!)
        #   68..119 : Phase II MAXIMUM BARRIER ZERO CATACLYSM (All 20 Wagakki instruments at 100%!)
        if bar < 12:
            sec = "jo_omen"
            root = 36 if bar < 8 else 43
            energy = 0.72 + 0.025 * bar
        elif bar < 44:
            sec = "siege1"
            root = prog_A[(bar - 12) % 8]
            energy = 0.95
        elif bar < 60:
            sec = "hymn"
            root = prog_B[(bar - 44) % 8]
            energy = 0.98
        elif bar < 68:
            sec = "eclipse_eye"
            root = 36 if bar < 64 else 43
            energy = 0.76 + 0.04 * (bar - 60)
        else:
            sec = "cataclysm"
            root = prog_A[(bar - 68) % 8] if bar < 92 else prog_B[(bar - 92) % 8]
            energy = 1.00

        t_bar = bar * 4.0 * mx.beat_sec

        if sec in ("jo_omen", "eclipse_eye"):
            # Iconic Samurai Horagai Conch War Call + Giant Bonsho + Dora + Sho Sky-Split!
            if bar in (0, 60):
                mx.add_stereo(synth_horagai_conch(midi_note=48.0, dur_sec=4.6, vel=0.90, seed=bar * 11), t_bar, gain=0.66, reverb=0.46)
                mx.add_stereo(synth_bonsho_bell(freq_hz=65.41, dur_sec=8.0, gain=0.44), t_bar, reverb=0.50)
                mx.add_stereo(synth_sho_aitake(AITAKE["shogun_c"], dur_sec=7.4, attack=1.4, release=1.8, gain=0.18, brightness=0.74, seed=bar * 13), t_bar, reverb=0.48)
            if bar in (4, 62):
                mx.add_stereo(synth_dora_gong(freq_hz=87.3, dur_sec=6.5, vel=0.88, seed=bar * 17), t_bar, reverb=0.46)
                mx.add_mono(synth_biwa_sawari(48, dur_sec=2.4, vel=0.92, sawari_amt=0.82, seed=bar * 19), t_bar, pan=-0.30, gain=0.48, reverb=0.42)
            if bar % 2 == 0:
                mx.add_mono(synth_odaiko(freq_hz=50.0, vel=0.92, dur_sec=1.4, seed=bar * 7), t_bar, pan=0.0, gain=0.54, reverb=0.42)
                mx.add_mono(synth_jushichigen_bass(root, dur_sec=2.0, vel=0.88, seed=bar * 23), t_bar, pan=-0.04, gain=0.62, reverb=0.28)
            # Accelerating Kabuki Hyoshigi + Taiko build-up into full tempo drop (bars 8..11 and 64..67)!
            if (8 <= bar <= 11) or (64 <= bar <= 67):
                prog_i = (bar - 8) if bar < 12 else (bar - 64)
                sub_n = [4, 6, 8, 12][prog_i]
                for k in range(sub_n):
                    bt_k = bar * 4.0 + (4.0 * k / sub_n)
                    mx.add_mono(synth_hyoshigi(pitch_scale=0.96 + 0.015 * k, vel=0.66 + 0.03 * k, seed=bar * 97 + k), bt_k * mx.beat_sec, pan=0.32 if k % 2 == 0 else -0.32, gain=0.28, reverb=0.22)
                    mx.add_mono(synth_shime_daiko(rim=False, vel=0.64 + 0.03 * k, seed=bar * 89 + k), bt_k * mx.beat_sec, pan=-0.20 if k % 2 == 0 else 0.20, gain=0.32, reverb=0.20)
        else:
            # FULL 154 BPM KODO WAR DRUM BATTERY!
            mx.add_mono(synth_odaiko(freq_hz=52.0, vel=0.96 * energy, dur_sec=0.85, seed=bar * 7), t_bar, pan=0.0, gain=0.52, reverb=0.28)
            mx.add_mono(synth_odaiko(freq_hz=56.0, vel=0.82 * energy, dur_sec=0.65, seed=bar * 11), (bar * 4.0 + 2.0) * mx.beat_sec, pan=0.0, gain=0.42, reverb=0.26)
            if sec == "cataclysm":
                mx.add_mono(synth_odaiko(freq_hz=54.0, vel=0.76, dur_sec=0.50, seed=bar * 15), (bar * 4.0 + 3.5) * mx.beat_sec, pan=0.0, gain=0.34, reverb=0.24)
            # Thunderous Okedo & Shime-daiko war patterns
            for boff, rim in [(0.5, True), (1.0, False), (1.5, True), (2.0, True), (2.5, False), (3.0, False), (3.5, True)]:
                mx.add_mono(synth_shime_daiko(rim=rim, vel=(0.86 if not rim else 0.70) * energy, seed=bar * 31 + int(boff * 10)), (bar * 4.0 + boff) * mx.beat_sec, pan=-0.28 if rim else 0.20, gain=0.36 if not rim else 0.26, reverb=0.18)
            mx.add_mono(synth_okedo_daiko(freq_hz=140.0, rim=False, vel=0.86 * energy, seed=bar * 17), (bar * 4.0 + 1.5) * mx.beat_sec, pan=-0.24, gain=0.40, reverb=0.20)
            mx.add_mono(synth_okedo_daiko(freq_hz=150.0, rim=False, vel=0.88 * energy, seed=bar * 19), (bar * 4.0 + 3.5) * mx.beat_sec, pan=0.24, gain=0.40, reverb=0.20)
            # Chappa cymbals + Kane war gong pulse
            for st in range(4):
                mx.add_mono(synth_chappa(open_cym=(st == 0 and bar % 8 == 4), vel=0.62 * energy, seed=bar * 43 + st), (bar * 4.0 + st + 0.5) * mx.beat_sec, pan=0.36, gain=0.26, reverb=0.20)
            mx.add_mono(synth_kane_bell(accent=(bar % 2 == 0), vel=0.72 * energy, seed=bar * 47), (bar * 4.0 + (0.0 if bar % 2 == 0 else 2.0)) * mx.beat_sec, pan=-0.38, gain=0.24, reverb=0.22)
            if bar % 4 == 3:
                mx.play(bank, TAIKO, bar * 4.0 + 3.0, 48, 0.35, vel=0.88 * energy, human_ms=4.0)
                mx.play(bank, TAIKO, bar * 4.0 + 3.5, 50, 0.35, vel=0.92 * energy, human_ms=4.0)
                mx.add_mono(synth_otsuzumi(vel=0.90 * energy, seed=bar * 53), (bar * 4.0 + 3.75) * mx.beat_sec, pan=0.30, gain=0.36, reverb=0.22)

            # Driving 17-String Bass Koto + Dual Tsugaru Shamisen & Koto Hurricane!
            for boff, bv in [(0.0, 0.94), (0.75, 0.76), (1.5, 0.84), (2.0, 0.90), (2.75, 0.76), (3.5, 0.86)]:
                mx.add_mono(synth_jushichigen_bass(root if boff != 3.5 else root + 7, dur_sec=0.52, vel=bv * energy, seed=bar * 29 + int(boff * 10)), (bar * 4.0 + boff) * mx.beat_sec, pan=-0.04, gain=0.58, reverb=0.16)

            r_hi = root + 24
            ivs = [0, 7, 1, 7, 5, 7, 10, 12] if root in (36, 43) else [0, 7, 5, 7, 12, 7, 5, 3]
            for st, iv in enumerate(ivs):
                mx.play(bank, SHAM, bar * 4.0 + st * 0.5, r_hi + iv, 0.34, vel=(0.90 if st % 2 == 0 else 0.74) * energy, human_ms=4.0)
                mx.play(bank, KOTO, bar * 4.0 + st * 0.5, r_hi + iv - (12 if st % 2 == 1 else 0), 0.42, vel=0.66 * energy, human_ms=5.0)
            if bar % 2 == 0:
                mx.add_mono(synth_tsugaru_tataki(r_hi, dur_sec=0.36, vel=0.92 * energy, seed=bar * 59), t_bar, pan=0.26, gain=0.36, reverb=0.18)

            # Dramatic Dora Gong + Imperial Sho sky-split on major section entries!
            if bar in (12, 44, 68, 92):
                mx.add_stereo(synth_dora_gong(freq_hz=87.3, dur_sec=6.0, vel=0.88, seed=bar * 71), t_bar, reverb=0.42)
                mx.add_stereo(synth_sho_aitake(AITAKE["shogun_c"], dur_sec=6.2, attack=0.8, release=1.4, gain=0.16, brightness=0.76, seed=bar * 73), t_bar, reverb=0.44)
            if bar in (68, 92):
                mx.add_stereo(synth_horagai_conch(midi_note=48.0, dur_sec=3.6, vel=0.82, seed=bar * 79), t_bar, gain=0.48, reverb=0.40)

    # Legendary C In-Sen Siege Anthem Melodies (C - Db - F - G - Bb - C)
    war_A = [
        (0, 0.0, 72, 1.0, 0.92), (0, 1.5, 73, 0.7, 0.90), (0, 2.5, 79, 1.4, 0.96),
        (1, 0.0, 77, 1.0, 0.92), (1, 1.5, 73, 0.8, 0.90), (1, 2.5, 72, 1.3, 0.92),
        (2, 0.0, 73, 1.2, 0.94), (2, 1.5, 77, 0.8, 0.92), (2, 2.5, 79, 1.3, 0.96),
        (3, 0.0, 82, 1.5, 0.98), (3, 2.0, 79, 1.6, 0.94),
        (4, 0.0, 79, 1.0, 0.94), (4, 1.5, 82, 0.8, 0.96), (4, 2.5, 84, 1.4, 0.98),
        (5, 0.0, 85, 1.2, 0.98), (5, 1.5, 84, 0.8, 0.94), (5, 2.5, 79, 1.3, 0.94),
        (6, 0.0, 80, 1.4, 0.96), (6, 2.0, 79, 0.8, 0.92), (6, 3.0, 77, 0.8, 0.90),
        (7, 0.0, 79, 2.2, 0.96), (7, 2.5, 73, 1.2, 0.92),
    ]
    war_B = [
        (0, 0.0, 77, 1.4, 0.94), (0, 2.0, 79, 0.8, 0.92), (0, 3.0, 84, 1.0, 0.96),
        (1, 0.0, 82, 1.6, 0.96), (1, 2.0, 79, 1.6, 0.92),
        (2, 0.0, 75, 1.4, 0.94), (2, 2.0, 79, 1.6, 0.94),
        (3, 0.0, 82, 1.8, 0.96), (3, 2.5, 79, 1.2, 0.92),
        (4, 0.0, 73, 1.4, 0.94), (4, 2.0, 77, 0.8, 0.92), (4, 3.0, 79, 1.0, 0.96),
        (5, 0.0, 85, 1.6, 0.98), (5, 2.0, 84, 1.6, 0.96),
        (6, 0.0, 82, 1.2, 0.96), (6, 1.5, 84, 1.0, 0.98), (6, 2.5, 85, 1.3, 0.98),
        (7, 0.0, 84, 1.4, 0.98), (7, 2.0, 79, 1.6, 0.96),
    ]

    def play_shino(start_bar: int, seq, scale: float = 1.0):
        for bo, bt, m, d, v in seq:
            mx.play(bank, SHINO, (start_bar + bo) * 4.0 + bt, m, d, vel=v * scale, human_ms=5.0)

    def play_ryu(start_bar: int, seq, pan: float = 0.22, gain: float = 0.40):
        for i, (bo, bt, m, d, v) in enumerate(seq):
            t_r = ((start_bar + bo) * 4.0 + bt) * mx.beat_sec
            mx.add_mono(synth_ryuteki(float(m), dur_sec=d * mx.beat_sec, vel=v, glide_from=-1.0, seed=start_bar * 79 + i), t_r, pan=pan, gain=gain, reverb=0.38, delay=0.14)

    def play_hich(start_bar: int, seq, pan: float = -0.24, gain: float = 0.30):
        for i, (bo, bt, m, d, v) in enumerate(seq[::2]):
            t_h = ((start_bar + bo) * 4.0 + bt) * mx.beat_sec
            mx.add_mono(synth_hichiriki_embai(float(m - 12 if m > 80 else m), dur_sec=d * mx.beat_sec, glide_from_semitones=-2.0, vel=v * 0.90, seed=start_bar * 83 + i), t_h, pan=pan, gain=gain, reverb=0.38)

    def play_kok(start_bar: int, seq, pan: float = 0.28, gain: float = 0.32):
        for i, (bo, bt, m, d, v) in enumerate(seq[::2]):
            t_k = ((start_bar + bo) * 4.0 + bt) * mx.beat_sec
            mx.add_mono(synth_kokyu_bowed(float(m - 12), dur_sec=d * mx.beat_sec * 1.2, vel=v * 0.88, glide_from=-1.0, seed=start_bar * 61 + i), t_k, pan=pan, gain=gain, reverb=0.42)

    # Phase I Siege (12..43)
    play_ryu(12,   war_A, pan=0.20, gain=0.38)
    play_shino(20, war_A, 0.98)
    play_ryu(28,   war_A, pan=0.22, gain=0.40)
    play_hich(28,  war_A, pan=-0.24, gain=0.28)
    play_shino(36, war_A, 1.02)
    # Phase I War Hymn (44..59)
    play_ryu(44,   war_B, pan=0.22, gain=0.42)
    play_kok(44,   war_B, pan=-0.26, gain=0.34)
    play_shino(52, war_B, 1.04)
    play_hich(52,  war_B, pan=-0.24, gain=0.32)
    # Eye of the Eclipse (60..67): Piercing Nohkan Hishigi + Orin warning
    mx.add_stereo(synth_orin_bowl(freq_hz=523.25, dur_sec=5.5, vel=0.72), 61 * 4.0 * mx.beat_sec, gain=0.24, reverb=0.56)
    mx.add_mono(synth_nohkan_hishigi(84.0, dur_sec=1.6, vel=0.86, shriek=True, seed=620), 62 * 4.0 * mx.beat_sec, pan=0.30, gain=0.32, reverb=0.48, delay=0.18)
    # Phase II MAXIMUM BARRIER ZERO CATACLYSM (68..119)
    play_shino(68, war_A, 1.04)
    play_ryu(68,   war_A, pan=0.22, gain=0.42)
    play_hich(76,  war_A, pan=-0.24, gain=0.32)
    play_shino(76, war_A, 1.04)
    play_ryu(84,   war_A, pan=0.22, gain=0.42)
    play_kok(84,   war_A, pan=-0.26, gain=0.34)
    play_shino(92, war_B, 1.06)
    play_ryu(92,   war_B, pan=0.22, gain=0.44)
    play_hich(100, war_B, pan=-0.24, gain=0.34)
    play_shino(100, war_B, 1.06)
    play_ryu(108,  war_A, pan=0.22, gain=0.44)
    play_shino(108, war_A, 1.06)
    mx.add_mono(synth_nohkan_hishigi(85.0, dur_sec=1.2, vel=0.88, shriek=True, seed=1160), 116 * 4.0 * mx.beat_sec, pan=0.32, gain=0.32, reverb=0.42)
    mx.add_mono(synth_nohkan_hishigi(84.0, dur_sec=1.3, vel=0.90, shriek=True, seed=1180), 118 * 4.0 * mx.beat_sec, pan=-0.32, gain=0.32, reverb=0.42)

    audio = mx.mixdown(
        rt60=1.85, predelay_ms=15.0, reverb_brightness=0.62, reverb_return=0.64,
        delay_beats=0.5, delay_feedback=0.26, delay_lp_hz=3600.0, delay_return=0.28,
        chorus_rate=0.42, chorus_depth_ms=3.4, chorus_return=0.26,
        warmth=0.30, width=1.24, low_shelf_db=2.8, mid_dip_db=-1.0, high_shelf_db=1.0,
        target_rms_db=-12.2, seed=9116,
    )
    out = OUT_DIR / "16_tdh_barrier_zero_80km.mp3"
    m = export_audio(audio, out, title="Barrier Zero — 80 km Containment Bridge", artist="The Last Noobian OST")
    return {
        "id": "16", "key": "tdh_barrier_zero", "category": "80 KM BRIDGE CLIMAX",
        "filename": out.name, "title": "Barrier Zero — 80 km Containment Bridge", "jp": "最終関門 · 80km防壁決戦",
        "usage": "Final 80 km Containment Bridge Siege & ∞ Yomi Overdrive — Jo-Ha-Kyū Samurai Horagai omen into 154 BPM full 20-instrument Wagakki war climax",
        "bpm": "77 → 154 BPM (Jo-Ha-Kyū)", "musical_key": "C In-Sen",
        "style": "Samurai Horagai Conch, Giant Bonshō, Dora War Gong, Full Kodo Taiko Battery (Ō-daiko/Okedō/Shime/Chappa/Kane/Ōtsuzumi), Accelerating Hyōshigi, 17-String Bass Koto, Dual Tsugaru Shamisen & Koto, Biwa, Ryūteki, Shinobue, Hichiriki, Kokyū, Shō & Nohkan",
        "loop": True, "duration_sec": m["duration_sec"],
        "duration_fmt": f"{int(m['duration_sec']//60)}:{int(m['duration_sec']%60):02d}",
        "size_mb": round(out.stat().st_size / 1048576, 2), "status": "ready",
    }


def main():
    t0 = time.perf_counter()
    bank = RolandBank()
    metas = []
    for name, fn in [
        ("Track 15: Torii Waystation — Safe Haven Hearth", compose_tdh_shrine_waystation),
        ("Track 16: Barrier Zero — 80 km Containment Bridge", compose_tdh_barrier_zero_80km),
    ]:
        print(f"[TDHPackB] Rendering {name}...")
        meta = fn(bank)
        metas.append(meta)
        print(f"  -> {meta['filename']} ({meta['duration_fmt']}, {meta['size_mb']} MB)")
    (OUT_DIR / "_tdh_b.json").write_text(json.dumps(metas, indent=2), encoding="utf-8")
    print(f"[TDHPackB] Finished 2 tracks in {time.perf_counter() - t0:.1f}s")


if __name__ == "__main__":
    main()
