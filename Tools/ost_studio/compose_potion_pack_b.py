"""
The Last Noobian — Potion Roulette ("Kegare Cup") Extended Minigame OST Pack B
Saves to audio/ost_potion/:
  06_sakura_midnight_bossa.mp3      — Silky Japanese Teahouse Bossa Nova (124 BPM, Am9/Cmaj9, ~3:06)
  07_onmyo_fox_trickster_swing.mp3  — Mischievous Kitsune Ragtime / Gypsy-Swing (132 BPM, Gm, ~2:55)
  08_blood_moon_all_in_bigband.mp3  — Kakegurui Big-Band Swing × Taiko & Shamisen (152 BPM, Bm, ~2:44)
"""

from __future__ import annotations

import json
import math
import sys
import time
from pathlib import Path

import numpy as np

THIS_DIR = Path(__file__).resolve().parent
ROOT = THIS_DIR.parent.parent
OUT_DIR = ROOT / "audio" / "ost_potion"
OUT_DIR.mkdir(parents=True, exist_ok=True)
sys.path.insert(0, str(THIS_DIR))

from engine import RolandBank, TrackMixer, VoiceProfile, export_audio
from jp_instruments import (
    synth_hyoshigi,
    synth_kagura_suzu,
    synth_koto_oshide,
    synth_kotsuzumi,
    synth_nohkan_hishigi,
    synth_orin_bowl,
    synth_shime_daiko,
)
from jp_orchestra import (
    synth_chappa,
    synth_mokugyo,
    synth_odaiko,
    synth_ryuteki,
    synth_tsugaru_tataki,
)


def sw(bar: int, beat_in_bar: float, swing: float = 0.62) -> float:
    whole = math.floor(beat_in_bar)
    frac = beat_in_bar - whole
    if abs(frac - 0.5) < 0.08:
        frac = swing
    elif abs(frac - 0.25) < 0.06:
        frac = 0.27
    elif abs(frac - 0.75) < 0.06:
        frac = 0.78
    return bar * 4.0 + whole + frac


# =============================================================================
# TRACK 06: SAKURA MIDNIGHT BOSSA (Teahouse Bossa Nova × Koto & Flute, 124 BPM)
# =============================================================================
def compose_sakura_midnight_bossa(bank: RolandBank) -> dict:
    bpm = 124.0
    total_bars = 96  # 96 * 4 * (60/124) = 185.81s (3m 06s)
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=7.0, seed=8206)

    BASS = VoiceProfile(
        prog=32, gain=0.70, pan=-0.04, attack=0.008, decay=0.45, sustain=0.62, release=0.22,
        lp_hz=1700.0, reverb_send=0.14,
    )
    NYLON = VoiceProfile(
        prog=24, gain=0.46, pan=-0.30, attack=0.005, decay=0.55, sustain=0.32, release=0.28,
        lp_hz=5200.0, stereo_detune=3.5, reverb_send=0.30,
    )
    KOTO = VoiceProfile(
        prog=107, gain=0.42, pan=0.36, attack=0.004, decay=0.68, sustain=0.22, release=0.34,
        lp_hz=6400.0, reverb_send=0.34, delay_send=0.16,
    )
    VIBES = VoiceProfile(
        prog=11, gain=0.34, pan=0.26, attack=0.005, decay=1.25, sustain=0.32, release=0.58,
        lp_hz=5800.0, tremolo_hz=4.8, tremolo_depth=0.16, reverb_send=0.38, delay_send=0.14,
    )
    FLUTE = VoiceProfile(
        prog=73, gain=0.40, pan=-0.16, attack=0.045, decay=0.32, sustain=0.78, release=0.26,
        lp_hz=5400.0, vibrato_hz=5.0, vibrato_cents=12.0, vibrato_delay=0.22,
        reverb_send=0.42, delay_send=0.16,
    )
    SHAKU = VoiceProfile(
        prog=77, gain=0.38, pan=0.18, attack=0.068, decay=0.36, sustain=0.72, release=0.32,
        lp_hz=4400.0, vibrato_hz=4.6, vibrato_cents=14.0, vibrato_delay=0.24,
        reverb_send=0.44, delay_send=0.18,
    )
    RHODES = VoiceProfile(
        prog=4, gain=0.30, pan=-0.22, attack=0.012, decay=0.95, sustain=0.52, release=0.40,
        lp_hz=3600.0, tremolo_hz=4.0, tremolo_depth=0.14, stereo_detune=4.5,
        reverb_send=0.32, chorus_send=0.36,
    )
    BRUSH = VoiceProfile(
        prog=40, is_drum=True, gain=0.50, pan=0.06, attack=0.002, decay=0.22, sustain=0.40, release=0.15,
        lp_hz=10500.0, reverb_send=0.20,
    )

    # Classic lush Shibuya-kei Bossa Nova harmony (A minor 9 / C major 9)
    # (voicing, bass_root, bass_fifth)
    prog_A = [
        ([55, 59, 60, 64], 45, 40),  # Am9
        ([54, 57, 60, 64], 38, 45),  # D13
        ([53, 57, 60, 64], 38, 45),  # Dm9
        ([53, 59, 62, 64], 43, 38),  # G13
        ([52, 55, 59, 62], 36, 43),  # Cmaj9
        ([53, 57, 60, 64], 41, 36),  # Fmaj7
        ([53, 57, 59, 62], 47, 41),  # Bm7b5
        ([52, 56, 59, 62], 40, 47),  # E7b9
    ]
    prog_B = [
        ([53, 57, 60, 64], 41, 36),  # Fmaj9
        ([52, 56, 59, 62], 40, 47),  # E7#5
        ([55, 59, 60, 64], 45, 40),  # Am9
        ([54, 57, 60, 64], 38, 45),  # D9
        ([53, 57, 60, 64], 38, 45),  # Dm9
        ([53, 59, 62, 64], 43, 38),  # G13
        ([52, 55, 59, 62], 36, 43),  # Cmaj9
        ([52, 56, 60, 62], 40, 47),  # E7alt
    ]

    def ch(bar: int):
        if bar < 4:
            return prog_A[0] if bar % 2 == 0 else prog_A[1]
        b = bar - 4
        if 32 <= b < 48:
            return prog_B[b % 8]
        return prog_A[b % 8]

    for bar in range(total_bars):
        voicing, b_root, b_fifth = ch(bar)
        energy = 0.62 if bar < 4 else (0.80 if bar < 20 else (0.92 if bar < 52 else 0.96))

        # Authentic Bossa Nova Bass (dotted quarter + eighth, root - fifth!)
        mx.play(bank, BASS, bar * 4.0 + 0.0, b_root, 1.35, vel=0.78 * energy, human_ms=7.0)
        mx.play(bank, BASS, bar * 4.0 + 1.5, b_fifth, 0.45, vel=0.62 * energy, human_ms=7.0)
        mx.play(bank, BASS, bar * 4.0 + 2.0, b_fifth, 1.35, vel=0.72 * energy, human_ms=7.0)
        mx.play(bank, BASS, bar * 4.0 + 3.5, b_root, 0.45, vel=0.64 * energy, human_ms=7.0)

        # Authentic Bossa Nova 2-bar Clave Cross-Stick + Soft Cabasa/Maracas + Feather Kick
        for step in range(8):
            bt = bar * 4.0 + step * 0.5
            mx.play(bank, BRUSH, bt, 69 if step % 2 == 0 else 70, 0.14, vel=(0.34 if step % 2 == 0 else 0.22) * energy, human_ms=5.0, pan_override=0.28)
        mx.play(bank, BRUSH, bar * 4.0 + 0.0, 36, 0.28, vel=0.50 * energy, human_ms=5.0)
        mx.play(bank, BRUSH, bar * 4.0 + 1.5, 36, 0.24, vel=0.40 * energy, human_ms=5.0)
        mx.play(bank, BRUSH, bar * 4.0 + 2.0, 36, 0.28, vel=0.46 * energy, human_ms=5.0)
        mx.play(bank, BRUSH, bar * 4.0 + 3.5, 36, 0.24, vel=0.38 * energy, human_ms=5.0)
        # 2-bar Bossa cross-stick rimshot clave (Bar A: 0, 1.5, 3.0 | Bar B: 1.0, 2.5)
        clave_hits = (0.0, 1.5, 3.0) if bar % 2 == 0 else (1.0, 2.5)
        for ch_off in clave_hits:
            mx.play(bank, BRUSH, bar * 4.0 + ch_off, 37, 0.16, vel=0.52 * energy, human_ms=5.0, pan_override=-0.14)

        # Fingerstyle Nylon Acoustic Guitar Bossa Comping (authentic João Gilberto rhythm!)
        nylon_pat = [(0.0, 0.70, 0.62), (1.0, 0.45, 0.50), (1.5, 0.80, 0.56), (3.0, 0.55, 0.58)] if bar % 2 == 0 else [(0.5, 0.55, 0.56), (1.5, 0.75, 0.52), (2.5, 0.65, 0.58), (3.5, 0.45, 0.52)]
        for boff, dur, v in nylon_pat:
            mx.play_chord(bank, NYLON, bar * 4.0 + boff, voicing, dur, vel=v * energy, strum_ms=14.0)
        if bar >= 12:
            mx.play_chord(bank, RHODES, bar * 4.0, voicing, 2.4, vel=0.40 * energy, strum_ms=26.0)

        # Japanese Teahouse Koto waterfalls + Koto Oshide + Kagura-suzu wind-chime glints
        if bar >= 4 and (bar % 4 == 0):
            k_scale = [64, 67, 69, 71, 74, 76]
            for ki, kn in enumerate(k_scale):
                mx.play(bank, KOTO, bar * 4.0 + 2.5 + ki * 0.18, kn, 1.0, vel=0.40 + 0.03 * ki, human_ms=5.0)
        if bar >= 8 and (bar % 4 == 2):
            mx.add_mono(synth_koto_oshide(76.0, bend_semitones=1.0, dur_sec=1.5, vel=0.70), (bar * 4.0 + 3.0) * mx.beat_sec, pan=0.38, gain=0.22, reverb=0.36)
        if bar >= 4 and ((bar - 4) % 8 == 0):
            mx.add_stereo(synth_kagura_suzu(dur_sec=0.80, shakes=3, vel=0.52, seed=bar * 11), bar * 4.0 * mx.beat_sec, gain=0.14, reverb=0.46)

    def play_st(start_bar: int, prof: VoiceProfile, seq, scale: float = 1.0):
        for bo, bt, m, d, v in seq:
            mx.play(bank, prof, (start_bar + bo) * 4.0 + bt, m, d, vel=v * scale, human_ms=8.0)

    # Breezy, romantic Shibuya-kei Flute melody (8 bars)
    flute_A = [
        (0, 0.5, 76, 1.0, 0.72), (0, 2.0, 74, 0.65, 0.68), (0, 3.0, 72, 0.90, 0.70),
        (1, 0.5, 71, 0.95, 0.72), (1, 2.0, 69, 1.35, 0.74),
        (2, 0.5, 72, 0.85, 0.72), (2, 1.5, 74, 0.75, 0.74), (2, 2.5, 76, 1.15, 0.78),
        (3, 0.5, 79, 1.10, 0.80), (3, 2.0, 76, 0.65, 0.72), (3, 3.0, 74, 0.85, 0.70),
        (4, 0.0, 76, 1.45, 0.78), (4, 2.0, 74, 0.60, 0.70), (4, 3.0, 71, 0.85, 0.72),
        (5, 0.0, 72, 1.35, 0.76), (5, 2.0, 69, 0.75, 0.70), (5, 3.0, 67, 0.80, 0.68),
        (6, 0.0, 69, 1.25, 0.74), (6, 1.5, 71, 0.75, 0.74), (6, 2.5, 74, 1.15, 0.76),
        (7, 0.0, 72, 1.00, 0.74), (7, 1.5, 71, 0.75, 0.72), (7, 2.5, 68, 1.10, 0.74),
    ]
    vibes_A = [
        (0, 0.0, 72, 0.55, 0.72), (0, 1.0, 76, 0.55, 0.74), (0, 1.5, 79, 0.95, 0.78), (0, 3.0, 76, 0.65, 0.70),
        (1, 0.5, 74, 0.85, 0.74), (1, 1.5, 72, 0.60, 0.70), (1, 2.5, 69, 1.05, 0.74),
        (2, 0.0, 69, 0.65, 0.72), (2, 1.0, 72, 0.55, 0.74), (2, 1.5, 77, 1.10, 0.78), (2, 3.0, 76, 0.65, 0.72),
        (3, 0.5, 74, 0.85, 0.76), (3, 2.0, 71, 0.70, 0.72), (3, 3.0, 67, 0.85, 0.70),
        (4, 0.0, 71, 0.70, 0.74), (4, 1.0, 74, 0.55, 0.76), (4, 1.5, 76, 1.15, 0.80), (4, 3.0, 74, 0.65, 0.72),
        (5, 0.5, 72, 0.85, 0.76), (5, 1.5, 76, 0.70, 0.74), (5, 2.5, 77, 1.00, 0.78),
        (6, 0.0, 74, 0.80, 0.76), (6, 1.5, 71, 0.70, 0.72), (6, 2.5, 69, 1.00, 0.74),
        (7, 0.5, 68, 0.75, 0.72), (7, 1.5, 71, 0.75, 0.74), (7, 2.5, 76, 1.10, 0.78),
    ]
    bridge_B = [
        (0, 0.5, 77, 1.10, 0.76), (0, 2.0, 76, 0.75, 0.72), (0, 3.0, 72, 0.85, 0.70),
        (1, 0.0, 74, 1.25, 0.76), (1, 2.0, 71, 0.85, 0.72), (1, 3.0, 68, 0.85, 0.70),
        (2, 0.0, 72, 1.35, 0.78), (2, 2.0, 74, 0.70, 0.72), (2, 3.0, 76, 0.85, 0.76),
        (3, 0.0, 78, 1.25, 0.80), (3, 2.0, 76, 0.70, 0.74), (3, 3.0, 74, 0.85, 0.72),
        (4, 0.5, 77, 1.10, 0.78), (4, 2.0, 76, 0.70, 0.74), (4, 3.0, 74, 0.85, 0.72),
        (5, 0.0, 76, 1.15, 0.78), (5, 1.5, 79, 0.85, 0.80), (5, 3.0, 76, 0.85, 0.74),
        (6, 0.0, 74, 1.35, 0.76), (6, 2.0, 72, 0.80, 0.72), (6, 3.0, 71, 0.85, 0.72),
        (7, 0.0, 72, 1.10, 0.76), (7, 1.5, 71, 0.75, 0.72), (7, 2.5, 68, 1.15, 0.74),
    ]

    play_st(4,  FLUTE, flute_A, 0.96)
    play_st(12, VIBES, vibes_A, 0.98)
    play_st(20, FLUTE, flute_A, 1.00)
    play_st(20, KOTO,  [(bo, bt, m, d * 0.85, v * 0.72) for bo, bt, m, d, v in vibes_A[::2]], 0.90)
    play_st(28, SHAKU, flute_A, 0.94)
    play_st(28, VIBES, vibes_A, 0.84)
    # Bridge (36..51): Shakuhachi & Flute warm teahouse duet!
    play_st(36, SHAKU, bridge_B, 0.96)
    play_st(44, FLUTE, bridge_B, 1.02)
    play_st(44, VIBES, bridge_B, 0.76)
    # Sparkling Return (52..95)
    play_st(52, KOTO,  vibes_A, 1.00)
    play_st(52, NYLON, [(bo, bt, m - 12, d, v * 0.80) for bo, bt, m, d, v in flute_A[::2]], 0.92)
    play_st(60, VIBES, vibes_A, 1.02)
    play_st(68, FLUTE, flute_A, 1.02)
    play_st(68, SHAKU, [(bo, bt, m - 12 if m > 74 else m, d, v * 0.74) for bo, bt, m, d, v in vibes_A[::2]], 0.86)
    play_st(76, VIBES, vibes_A, 0.96)
    play_st(76, KOTO,  flute_A, 0.88)
    play_st(84, FLUTE, flute_A, 0.94)
    play_st(92, VIBES, vibes_A[:12], 0.86)

    audio = mx.mixdown(
        rt60=1.70, predelay_ms=14.0, reverb_brightness=0.62, reverb_return=0.60,
        delay_beats=0.75, delay_feedback=0.26, delay_lp_hz=3500.0, delay_return=0.30,
        chorus_rate=0.42, chorus_depth_ms=3.8, chorus_return=0.44,
        warmth=0.22, width=1.18, low_shelf_db=1.8, mid_dip_db=-1.0, high_shelf_db=0.9,
        target_rms_db=-14.0, seed=8206,
    )
    out = OUT_DIR / "06_sakura_midnight_bossa.mp3"
    m = export_audio(audio, out, title="Sakura Bossa — Midnight Teahouse", artist="The Last Noobian OST")
    return {
        "id": "06", "key": "pr_bossa", "category": "TEAHOUSE BOSSA NOVA",
        "filename": out.name, "title": "Sakura Bossa — Midnight Teahouse", "jp": "夜桜ボッサ · 甘美な茶房",
        "usage": "Silky Shibuya-kei Japanese Bossa Nova — charming, tipsy, cozy Kyoto teahouse lounge",
        "bpm": "124 BPM (Bossa Clave)", "musical_key": "A Minor 9 / C Major 9",
        "style": "Nylon Acoustic Guitar, Acoustic Upright Bass, Bossa Cross-Stick & Cabasa, Flute, Shakuhachi, Koto Oshide, Vibraphone, Rhodes & Kagura-suzu",
        "loop": True, "duration_sec": m["duration_sec"],
        "duration_fmt": f"{int(m['duration_sec']//60)}:{int(m['duration_sec']%60):02d}",
        "size_mb": round(out.stat().st_size / 1048576, 2), "status": "ready",
    }


# =============================================================================
# TRACK 07: ONMYO FOX TRICKSTER SWING (Mischievous Ragtime / Gypsy-Swing, 132 BPM)
# =============================================================================
def compose_onmyo_fox_trickster_swing(bank: RolandBank) -> dict:
    bpm = 132.0
    total_bars = 96  # 96 * 4 * (60/132) = 174.55s (2m 55s)
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=6.0, seed=8207)
    SW = 0.64

    BASS = VoiceProfile(
        prog=32, gain=0.72, pan=-0.04, attack=0.006, decay=0.38, sustain=0.55, release=0.18,
        lp_hz=2000.0, reverb_send=0.12,
    )
    PIZZ = VoiceProfile(
        prog=45, gain=0.46, pan=-0.28, attack=0.004, decay=0.28, sustain=0.12, release=0.14,
        lp_hz=4600.0, reverb_send=0.22,
    )
    PIANO = VoiceProfile(
        prog=0, gain=0.44, pan=0.16, attack=0.004, decay=0.55, sustain=0.30, release=0.24,
        lp_hz=5800.0, stereo_detune=3.0, reverb_send=0.24,
    )
    CLARINET = VoiceProfile(
        prog=71, gain=0.42, pan=-0.22, attack=0.022, decay=0.24, sustain=0.78, release=0.18,
        lp_hz=4800.0, vibrato_hz=5.4, vibrato_cents=12.0, vibrato_delay=0.18,
        reverb_send=0.30, delay_send=0.10,
    )
    BANDON = VoiceProfile(
        prog=23, gain=0.38, pan=0.30, attack=0.024, decay=0.30, sustain=0.76, release=0.20,
        lp_hz=4600.0, reverb_send=0.28, chorus_send=0.18,
    )
    XYLO = VoiceProfile(
        prog=13, gain=0.34, pan=0.40, attack=0.002, decay=0.22, sustain=0.08, release=0.14,
        lp_hz=7600.0, reverb_send=0.26, delay_send=0.14,
    )
    SHAM = VoiceProfile(
        prog=106, gain=0.50, pan=0.22, attack=0.003, decay=0.24, sustain=0.16, release=0.12,
        lp_hz=6800.0, reverb_send=0.22, delay_send=0.10,
    )
    BRUSH = VoiceProfile(
        prog=40, is_drum=True, gain=0.54, pan=0.06, attack=0.002, decay=0.20, sustain=0.36, release=0.14,
        lp_hz=11500.0, reverb_send=0.18,
    )

    # Mischievous G Minor Gypsy-Ragtime / Kitsune Carnival progression!
    prog_A = [
        ([55, 58, 62], 43, 38),  # Gm
        ([54, 57, 60, 62], 42, 38),  # D7/F#
        ([53, 58, 62], 41, 38),  # Gm/F
        ([52, 56, 59, 62], 40, 47),  # E7
        ([51, 55, 58, 61], 39, 46),  # Eb7
        ([50, 54, 57, 60], 38, 45),  # D7
        ([55, 58, 62], 43, 38),  # Gm
        ([54, 57, 60, 63], 38, 45),  # D7b9
    ]
    prog_B = [
        ([55, 58, 60, 63], 48, 43),  # Cm7
        ([53, 57, 60, 63], 41, 48),  # F7
        ([53, 58, 62, 65], 46, 41),  # Bbmaj7
        ([55, 58, 62, 67], 39, 46),  # Ebmaj7
        ([55, 57, 60, 63], 45, 39),  # Am7b5
        ([54, 57, 60, 63], 38, 45),  # D7b9
        ([55, 58, 62], 43, 38),  # Gm
        ([54, 57, 60, 62], 38, 45),  # D7
    ]

    def ch(bar: int):
        if bar < 4:
            return prog_A[0] if bar % 2 == 0 else prog_A[7]
        b = bar - 4
        if 32 <= b < 48:
            return prog_B[b % 8]
        return prog_A[b % 8]

    for bar in range(total_bars):
        voicing, b_root, b_fifth = ch(bar)
        energy = 0.68 if bar < 4 else (0.86 if bar < 20 else (0.94 if bar < 52 else 1.00))

        # Cheeky Stride / Gypsy "Oom-Pah" Upright Bass + Pizzicato + Stride Piano!
        mx.play(bank, BASS, bar * 4.0 + 0.0, b_root, 0.72, vel=0.82 * energy, human_ms=5.0)
        mx.play(bank, BASS, bar * 4.0 + 2.0, b_fifth, 0.72, vel=0.76 * energy, human_ms=5.0)
        if bar % 2 == 1:
            mx.play(bank, BASS, sw(bar, 3.5, SW), b_fifth + 1, 0.34, vel=0.58 * energy, human_ms=5.0)
        # Off-beat Pizzicato & Stride Piano "CHOP!" on beats 1 and 3 (2 and 4 in musician count)
        for bt in (1.0, 3.0):
            mx.play_chord(bank, PIZZ, bar * 4.0 + bt, voicing, 0.32, vel=0.66 * energy, strum_ms=4.0)
            mx.play_chord(bank, PIANO, bar * 4.0 + bt, voicing, 0.28, vel=0.58 * energy, strum_ms=6.0)
        if bar % 2 == 0:
            mx.play_chord(bank, PIANO, sw(bar, 3.5, SW), voicing, 0.25, vel=0.50 * energy, strum_ms=5.0)

        # Brisk Gypsy-Swing Brush Kit + Playful Mokugyo/Kotsuzumi/Hyoshigi Banter!
        for bt in range(4):
            mx.play(bank, BRUSH, bar * 4.0 + bt, 51, 0.45, vel=(0.46 if bt in (0, 2) else 0.54) * energy, human_ms=5.0, pan_override=0.22)
            if bt in (1, 3):
                mx.play(bank, BRUSH, sw(bar, bt + 0.5, SW), 51, 0.28, vel=0.38 * energy, human_ms=5.0, pan_override=0.22)
                mx.play(bank, BRUSH, bar * 4.0 + bt, 39, 0.20, vel=0.54 * energy, human_ms=5.0, pan_override=-0.08)  # Brush slap!
                mx.play(bank, BRUSH, bar * 4.0 + bt, 44, 0.14, vel=0.42 * energy, human_ms=5.0, pan_override=-0.16)
            if bt in (0, 2):
                mx.play(bank, BRUSH, bar * 4.0 + bt, 36, 0.24, vel=0.54 * energy, human_ms=4.0)
        # Cheeky Japanese trickster percussion: Mokugyo woodblock & Kotsuzumi "pon!"
        if bar >= 4:
            if bar % 2 == 0:
                mx.add_mono(synth_kotsuzumi(225.0, bend_ratio=1.34, vel=0.78, seed=bar * 13), sw(bar, 1.5, SW) * mx.beat_sec, pan=-0.34, gain=0.26 * energy, reverb=0.22)
                mx.add_mono(synth_mokugyo(freq_hz=560.0, vel=0.72, seed=bar * 19), sw(bar, 3.5, SW) * mx.beat_sec, pan=0.38, gain=0.20 * energy, reverb=0.18)
            if bar % 4 == 3:
                for k, boff in enumerate([2.5, 3.0, 3.5]):
                    mx.add_mono(synth_hyoshigi(pitch_scale=1.08 + 0.04 * k, vel=0.78, seed=bar * 37 + k), sw(bar, boff, SW) * mx.beat_sec, pan=0.42, gain=0.24 * energy, reverb=0.20)

    def play_p(start_bar: int, prof: VoiceProfile, seq, scale: float = 1.0):
        for bo, bt, m, d, v in seq:
            mx.play(bank, prof, sw(start_bar + bo, bt, SW), m, d, vel=v * scale, human_ms=7.0)

    # Mischievous Fox-Trickster Clarinet / Bandoneon theme (G Harmonic Minor!)
    fox_A = [
        (0, 0.0, 74, 0.40, 0.80), (0, 0.5, 75, 0.35, 0.76), (0, 1.0, 74, 0.40, 0.80), (0, 1.5, 70, 0.40, 0.76), (0, 2.0, 67, 0.70, 0.82), (0, 3.5, 70, 0.35, 0.74),
        (1, 0.0, 72, 0.40, 0.80), (1, 0.5, 74, 0.35, 0.78), (1, 1.0, 72, 0.40, 0.76), (1, 1.5, 69, 0.40, 0.74), (1, 2.0, 66, 0.80, 0.80),
        (2, 0.0, 67, 0.40, 0.78), (2, 0.5, 70, 0.35, 0.76), (2, 1.0, 74, 0.40, 0.82), (2, 1.5, 77, 0.40, 0.84), (2, 2.0, 79, 0.75, 0.86), (2, 3.5, 77, 0.35, 0.76),
        (3, 0.0, 76, 0.45, 0.84), (3, 0.5, 74, 0.35, 0.78), (3, 1.0, 71, 0.45, 0.80), (3, 2.0, 68, 0.80, 0.82),
        (4, 0.0, 70, 0.40, 0.82), (4, 0.5, 73, 0.35, 0.78), (4, 1.0, 75, 0.45, 0.84), (4, 2.0, 79, 0.70, 0.86), (4, 3.5, 75, 0.35, 0.76),
        (5, 0.0, 74, 0.45, 0.84), (5, 0.5, 72, 0.35, 0.78), (5, 1.0, 69, 0.45, 0.80), (5, 2.0, 66, 0.75, 0.82),
        (6, 0.0, 67, 0.40, 0.82), (6, 0.5, 70, 0.35, 0.78), (6, 1.0, 74, 0.40, 0.84), (6, 1.5, 79, 0.40, 0.86), (6, 2.5, 78, 0.65, 0.86),
        (7, 0.0, 79, 0.35, 0.86), (7, 0.5, 78, 0.35, 0.82), (7, 1.0, 75, 0.35, 0.80), (7, 1.5, 74, 0.35, 0.82), (7, 2.0, 72, 0.45, 0.80), (7, 3.0, 69, 0.60, 0.78),
    ]
    xylo_sparkle = [
        (0, 0.0, 79, 0.28, 0.76), (0, 0.5, 78, 0.25, 0.72), (0, 1.0, 79, 0.28, 0.78), (0, 2.0, 82, 0.35, 0.82), (0, 3.0, 79, 0.28, 0.76),
        (1, 0.0, 78, 0.28, 0.78), (1, 0.5, 75, 0.25, 0.74), (1, 1.0, 74, 0.30, 0.76), (1, 2.0, 72, 0.35, 0.74), (1, 3.0, 69, 0.35, 0.72),
        (2, 0.0, 70, 0.28, 0.76), (2, 0.5, 74, 0.25, 0.76), (2, 1.0, 77, 0.28, 0.80), (2, 1.5, 79, 0.28, 0.82), (2, 2.5, 82, 0.40, 0.84),
        (3, 0.0, 80, 0.30, 0.82), (3, 1.0, 76, 0.30, 0.78), (3, 2.0, 74, 0.35, 0.78), (3, 3.0, 71, 0.35, 0.76),
        (4, 0.0, 75, 0.28, 0.80), (4, 0.5, 79, 0.28, 0.82), (4, 1.0, 82, 0.35, 0.84), (4, 2.0, 85, 0.40, 0.86), (4, 3.0, 82, 0.30, 0.80),
        (5, 0.0, 81, 0.30, 0.82), (5, 0.5, 78, 0.28, 0.78), (5, 1.0, 74, 0.35, 0.78), (5, 2.0, 72, 0.35, 0.76),
        (6, 0.0, 74, 0.28, 0.80), (6, 0.5, 75, 0.25, 0.78), (6, 1.0, 78, 0.28, 0.82), (6, 1.5, 79, 0.35, 0.84), (6, 2.5, 82, 0.45, 0.86),
        (7, 0.0, 81, 0.30, 0.84), (7, 1.0, 78, 0.30, 0.82), (7, 2.0, 74, 0.35, 0.80), (7, 3.0, 72, 0.35, 0.78),
    ]
    fox_B = [
        (0, 0.0, 79, 0.75, 0.82), (0, 1.0, 77, 0.50, 0.78), (0, 2.0, 75, 0.75, 0.80), (0, 3.0, 72, 0.65, 0.76),
        (1, 0.0, 74, 0.75, 0.82), (1, 1.0, 75, 0.50, 0.78), (1, 2.0, 77, 0.85, 0.84), (1, 3.5, 74, 0.40, 0.76),
        (2, 0.0, 74, 0.90, 0.82), (2, 1.5, 72, 0.55, 0.78), (2, 2.5, 70, 0.95, 0.80),
        (3, 0.0, 74, 0.70, 0.82), (3, 1.0, 75, 0.55, 0.80), (3, 2.0, 79, 1.05, 0.86),
        (4, 0.0, 81, 0.75, 0.86), (4, 1.0, 79, 0.50, 0.82), (4, 2.0, 75, 0.75, 0.80), (4, 3.0, 72, 0.65, 0.78),
        (5, 0.0, 74, 0.80, 0.84), (5, 1.0, 78, 0.65, 0.84), (5, 2.0, 81, 1.00, 0.88),
        (6, 0.0, 79, 0.85, 0.86), (6, 1.5, 75, 0.55, 0.80), (6, 2.5, 74, 0.85, 0.82),
        (7, 0.0, 72, 0.55, 0.80), (7, 1.0, 74, 0.55, 0.82), (7, 2.0, 78, 1.00, 0.86),
    ]

    play_p(4,  CLARINET, fox_A, 0.96)
    play_p(12, SHAM,     fox_A, 0.98)
    play_p(12, XYLO,     xylo_sparkle, 0.86)
    play_p(20, BANDON,   fox_A, 0.96)
    play_p(20, CLARINET, [(bo, bt, m, d, v * 0.78) for bo, bt, m, d, v in fox_A], 0.88)
    play_p(28, SHAM,     fox_A, 1.02)
    play_p(28, PIANO,    xylo_sparkle, 0.92)
    # Bridge (36..51): Theatrical Bandoneon + Clarinet waltz-swing dialogue!
    play_p(36, BANDON,   fox_B, 1.00)
    play_p(44, CLARINET, fox_B, 1.02)
    play_p(44, XYLO,     [(bo, bt, m + 12 if m < 76 else m, d * 0.5, v * 0.72) for bo, bt, m, d, v in fox_B], 0.90)
    # Carnival Trickster Showdown (52..95)
    play_p(52, SHAM,     fox_A, 1.04)
    play_p(52, CLARINET, fox_A, 0.90)
    play_p(60, XYLO,     xylo_sparkle, 1.00)
    play_p(60, PIANO,    fox_A, 0.94)
    play_p(68, BANDON,   fox_A, 1.02)
    play_p(68, SHAM,     xylo_sparkle, 0.92)
    play_p(76, CLARINET, fox_B, 1.02)
    play_p(84, SHAM,     fox_A, 1.04)
    play_p(84, CLARINET, fox_A, 0.96)
    play_p(84, XYLO,     xylo_sparkle, 0.94)
    play_p(92, CLARINET, fox_A[:18], 1.00)
    play_p(92, SHAM,     fox_A[:18], 1.00)

    audio = mx.mixdown(
        rt60=1.50, predelay_ms=12.0, reverb_brightness=0.64, reverb_return=0.56,
        delay_beats=0.5, delay_feedback=0.22, delay_lp_hz=3800.0, delay_return=0.26,
        chorus_rate=0.48, chorus_depth_ms=3.2, chorus_return=0.36,
        warmth=0.24, width=1.18, low_shelf_db=2.0, mid_dip_db=-1.0, high_shelf_db=0.9,
        target_rms_db=-13.2, seed=8207,
    )
    out = OUT_DIR / "07_onmyo_fox_trickster_swing.mp3"
    m = export_audio(audio, out, title="Onmyo Ragtime — Fox Trickster's Swing", artist="The Last Noobian OST")
    return {
        "id": "07", "key": "pr_trickster", "category": "TRICKSTER GYPSY-SWING",
        "filename": out.name, "title": "Onmyo Ragtime — Fox Trickster's Swing", "jp": "妖狐の戯れ · 陰陽ラグタイム",
        "usage": "Cuphead/Touhou mischievous kitsune parlor swing — playful, cheeky, theatrical sleight-of-hand",
        "bpm": "132 BPM (Stride Swing)", "musical_key": "G Harmonic Minor",
        "style": "Upright Bass, Pizzicato Strings, Stride Piano, Clarinet, Bandoneon, Xylophone, Brush Slap Kit, Tsugaru Shamisen, Kotsuzumi, Mokugyo & Hyōshigi",
        "loop": True, "duration_sec": m["duration_sec"],
        "duration_fmt": f"{int(m['duration_sec']//60)}:{int(m['duration_sec']%60):02d}",
        "size_mb": round(out.stat().st_size / 1048576, 2), "status": "ready",
    }


# =============================================================================
# TRACK 08: BLOOD MOON ALL-IN (Kakegurui Big-Band Swing × Taiko & Shamisen, 152 BPM)
# =============================================================================
def compose_blood_moon_bigband(bank: RolandBank) -> dict:
    bpm = 152.0
    total_bars = 104  # 104 * 4 * (60/152) = 164.21s (2m 44s)
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=6.0, seed=8208)
    SW = 0.60

    BASS = VoiceProfile(
        prog=32, gain=0.78, pan=-0.03, attack=0.005, decay=0.34, sustain=0.56, release=0.14,
        lp_hz=2300.0, reverb_send=0.10,
    )
    PIANO = VoiceProfile(
        prog=0, gain=0.40, pan=-0.26, attack=0.004, decay=0.48, sustain=0.30, release=0.20,
        lp_hz=5800.0, stereo_detune=3.5, reverb_send=0.20,
    )
    BRASS = VoiceProfile(
        prog=61, gain=0.42, pan=0.28, attack=0.012, decay=0.22, sustain=0.74, release=0.14,
        lp_hz=5400.0, reverb_send=0.26,
    )
    TRUMPET = VoiceProfile(
        prog=56, gain=0.40, pan=0.34, attack=0.014, decay=0.22, sustain=0.76, release=0.16,
        lp_hz=5600.0, vibrato_hz=5.4, vibrato_cents=12.0, vibrato_delay=0.18, reverb_send=0.28,
    )
    ALTO = VoiceProfile(
        prog=65, gain=0.44, pan=-0.26, attack=0.018, decay=0.24, sustain=0.80, release=0.16,
        lp_hz=5000.0, vibrato_hz=5.6, vibrato_cents=14.0, vibrato_delay=0.16, reverb_send=0.28,
    )
    TENOR = VoiceProfile(
        prog=66, gain=0.40, pan=-0.34, attack=0.020, decay=0.26, sustain=0.78, release=0.18,
        lp_hz=4600.0, reverb_send=0.26,
    )
    SHAM = VoiceProfile(
        prog=106, gain=0.56, pan=0.18, attack=0.003, decay=0.24, sustain=0.16, release=0.12,
        lp_hz=7000.0, reverb_send=0.20, delay_send=0.10,
    )
    KIT = VoiceProfile(
        prog=32, is_drum=True, gain=0.62, pan=0.04, attack=0.002, decay=0.22, sustain=0.40, release=0.14,
        lp_hz=12200.0, reverb_send=0.18,
    )

    # B Minor Big-Band Casino / Hirajoshi Blues progression!
    prog_A = [
        ([54, 57, 61, 62], [35, 38, 42, 45]),  # Bm9
        ([54, 59, 62, 64], [43, 47, 50, 46]),  # G13
        ([52, 56, 58, 61], [42, 40, 38, 37]),  # F#7#9
        ([54, 57, 61, 62], [35, 42, 38, 40]),  # Bm9
        ([55, 59, 62, 66], [40, 43, 47, 45]),  # Em9
        ([52, 57, 61, 64], [45, 43, 42, 40]),  # A13
        ([55, 59, 61, 64], [37, 40, 43, 42]),  # C#m7b5
        ([52, 56, 58, 62], [42, 37, 40, 42]),  # F#7alt
    ]
    prog_B = [
        ([55, 59, 62, 66], [40, 43, 47, 46]),  # Em9
        ([52, 57, 61, 64], [45, 48, 45, 43]),  # A13
        ([54, 57, 61, 64], [38, 42, 45, 43]),  # Dmaj9
        ([54, 59, 62, 66], [43, 42, 40, 38]),  # Gmaj9
        ([55, 59, 61, 64], [37, 40, 43, 42]),  # C#m7b5
        ([52, 56, 58, 61], [42, 46, 42, 40]),  # F#7b9
        ([54, 57, 61, 62], [35, 38, 42, 44]),  # Bm9
        ([52, 56, 58, 62], [42, 40, 38, 37]),  # F#7#5#9 -> DROP!
    ]

    def ch(bar: int):
        if 40 <= bar < 56:
            return prog_B[(bar - 40) % 8]
        if 56 <= bar < 72:
            # High-tension Drum + Taiko + Brass break!
            return prog_A[0] if bar < 64 else prog_B[(bar - 64) % 8]
        return prog_A[bar % 8]

    for bar in range(total_bars):
        voicing, bass_walk = ch(bar)
        is_break = 56 <= bar < 72
        is_shout = bar >= 72
        energy = 0.84 if bar < 8 else (0.96 if bar < 56 else (0.76 + 0.24 * ((bar - 56) / 16.0) if is_break else 1.00))

        # Blazing Double-Time Walking Upright Bass
        if not (is_break and bar < 64):
            for bt in range(4):
                mx.play(bank, BASS, bar * 4.0 + bt, bass_walk[bt], 0.84, vel=(0.88 if bt in (0, 2) else 0.76) * energy, human_ms=5.0)
                if bt == 3 and (is_shout or bar % 2 == 1):
                    nxt = ch((bar + 1) % total_bars)[1][0]
                    mx.play(bank, BASS, sw(bar, 3.5, SW), nxt - 1, 0.30, vel=0.60 * energy, human_ms=4.0)
        else:
            mx.play(bank, BASS, bar * 4.0, bass_walk[0], 1.5, vel=0.88, human_ms=4.0)
            mx.play(bank, BASS, sw(bar, 2.5, SW), bass_walk[2], 1.1, vel=0.78, human_ms=4.0)

        # Big-Band Jazz Kit (Ride Bell Swing + Crashes + Snare Bombs)
        for bt in range(4):
            cym = 53 if (is_shout or (16 <= bar < 40)) else 51
            mx.play(bank, KIT, bar * 4.0 + bt, cym, 0.45, vel=0.58 * energy, human_ms=4.0, pan_override=0.22)
            if bt in (1, 3):
                mx.play(bank, KIT, sw(bar, bt + 0.5, SW), 51, 0.26, vel=0.46 * energy, human_ms=4.0, pan_override=0.22)
                mx.play(bank, KIT, bar * 4.0 + bt, 38, 0.22, vel=0.68 * energy, human_ms=4.0, pan_override=-0.06)
                mx.play(bank, KIT, bar * 4.0 + bt, 44, 0.14, vel=0.48 * energy, human_ms=4.0, pan_override=-0.16)
            if bt == 0:
                mx.play(bank, KIT, bar * 4.0, 36, 0.28, vel=0.78 * energy, human_ms=3.0)
            if bt == 2:
                mx.play(bank, KIT, sw(bar, 2.5, SW), 36, 0.26, vel=0.62 * energy, human_ms=4.0)
        if bar % 8 == 0 and bar >= 8:
            mx.play(bank, KIT, bar * 4.0, 49, 1.3, vel=0.60 * energy, human_ms=3.0, pan_override=-0.28)

        # Taiko & Kabuki Festival Percussion (O-daiko + Shime-daiko + Accelerating Hyoshigi Kizami!)
        if is_break and bar >= 64:
            sub_n = 4 if bar < 68 else (8 if bar < 70 else 12)
            for k in range(sub_n):
                prog_f = (bar - 64 + k / sub_n) / 8.0
                t_k = (bar * 4.0 + k * (4.0 / sub_n)) * mx.beat_sec
                mx.add_mono(synth_hyoshigi(pitch_scale=1.02 + 0.09 * prog_f, vel=0.72 + 0.24 * prog_f, seed=bar * 47 + k), t_k, pan=0.40, gain=0.28 + 0.22 * prog_f, reverb=0.18)
                if k % 2 == 0:
                    mx.add_mono(synth_shime_daiko(rim=(k % 4 == 2), vel=0.80 + 0.16 * prog_f, seed=bar * 31 + k), t_k, pan=-0.32, gain=0.28 + 0.24 * prog_f, reverb=0.16)
        else:
            if bar % 2 == 0:
                mx.add_mono(synth_odaiko(freq_hz=62.0, vel=0.90, dur_sec=0.70, seed=bar * 7), bar * 4.0 * mx.beat_sec, pan=0.0, gain=0.48 * energy, reverb=0.22)
            for boff, rim in [(0.5, True), (1.5, False), (2.5, True), (3.5, True)]:
                mx.add_mono(synth_shime_daiko(rim=rim, vel=0.82, seed=bar * 19 + int(boff * 10)), sw(bar, boff, SW) * mx.beat_sec, pan=-0.30, gain=0.26 * energy, reverb=0.16)
            if bar % 4 == 3:
                mx.add_mono(synth_chappa(open_cym=True, vel=0.78, seed=bar * 29), sw(bar, 3.5, SW) * mx.beat_sec, pan=0.38, gain=0.24 * energy, reverb=0.24)

        # Big-Band Piano Comping + Brass Shout Stabs!
        for boff, dur, v in [(0.0, 0.45, 0.64), (1.5, 0.35, 0.56), (2.5, 0.55, 0.60)]:
            mx.play_chord(bank, PIANO, sw(bar, boff, SW), voicing, dur, vel=v * energy, strum_ms=8.0)
        if not is_break or bar >= 64:
            if bar % 2 == 0:
                hi_v = [n + 12 for n in voicing]
                mx.play_chord(bank, BRASS, sw(bar, 0.0, SW), hi_v[:3], 0.36, vel=0.74 * energy, strum_ms=4.0)
                mx.play_chord(bank, BRASS, sw(bar, 2.5, SW), hi_v[1:], 0.32, vel=0.66 * energy, strum_ms=4.0)
            elif bar % 4 == 3:
                mx.play_chord(bank, BRASS, sw(bar, 2.0, SW), [n + 12 for n in voicing], 0.34, vel=0.72 * energy, strum_ms=4.0)
                mx.play_chord(bank, BRASS, sw(bar, 3.0, SW), [n + 12 for n in voicing], 0.68, vel=0.82 * energy, strum_ms=4.0)

    def play_p(start_bar: int, prof: VoiceProfile, seq, scale: float = 1.0):
        for bo, bt, m, d, v in seq:
            mx.play(bank, prof, sw(start_bar + bo, bt, SW), m, d, vel=v * scale, human_ms=6.0)

    # Kakegurui-style Big-Band Horn & Shamisen Main Theme (B Minor Swing!)
    shout_A = [
        (0, 0.0, 71, 0.38, 0.88), (0, 0.5, 74, 0.35, 0.82), (0, 1.0, 76, 0.38, 0.86), (0, 1.5, 78, 0.55, 0.92), (0, 2.5, 81, 0.65, 0.94), (0, 3.5, 78, 0.35, 0.84),
        (1, 0.0, 79, 0.50, 0.90), (1, 1.0, 76, 0.38, 0.84), (1, 1.5, 74, 0.38, 0.84), (1, 2.5, 71, 0.70, 0.88),
        (2, 0.0, 73, 0.40, 0.88), (2, 0.5, 76, 0.35, 0.84), (2, 1.0, 78, 0.40, 0.90), (2, 1.5, 82, 0.55, 0.94), (2, 2.5, 78, 0.45, 0.86), (2, 3.5, 76, 0.35, 0.82),
        (3, 0.0, 74, 0.60, 0.90), (3, 1.0, 71, 0.40, 0.84), (3, 2.0, 69, 0.40, 0.82), (3, 2.5, 71, 0.75, 0.88),
        (4, 0.0, 76, 0.40, 0.90), (4, 0.5, 79, 0.38, 0.86), (4, 1.0, 83, 0.55, 0.94), (4, 2.0, 81, 0.40, 0.88), (4, 2.5, 79, 0.55, 0.90), (4, 3.5, 76, 0.35, 0.84),
        (5, 0.0, 78, 0.45, 0.90), (5, 0.5, 76, 0.35, 0.84), (5, 1.0, 73, 0.40, 0.86), (5, 2.0, 69, 0.70, 0.86), (5, 3.5, 73, 0.35, 0.84),
        (6, 0.0, 74, 0.40, 0.88), (6, 0.5, 76, 0.35, 0.84), (6, 1.0, 79, 0.45, 0.92), (6, 2.0, 81, 0.55, 0.94), (6, 3.0, 79, 0.45, 0.88),
        (7, 0.0, 82, 0.55, 0.94), (7, 1.0, 78, 0.40, 0.88), (7, 1.5, 76, 0.38, 0.86), (7, 2.5, 73, 0.75, 0.90),
    ]
    solo_B = [
        (0, 0.0, 79, 0.65, 0.88), (0, 1.0, 83, 0.50, 0.90), (0, 1.5, 81, 0.55, 0.88), (0, 2.5, 79, 0.75, 0.90),
        (1, 0.0, 76, 0.65, 0.86), (1, 1.0, 78, 0.50, 0.86), (1, 2.0, 81, 0.85, 0.92),
        (2, 0.0, 78, 0.75, 0.88), (2, 1.5, 74, 0.50, 0.84), (2, 2.5, 73, 0.80, 0.86),
        (3, 0.0, 71, 0.65, 0.86), (3, 1.0, 74, 0.50, 0.86), (3, 2.0, 78, 0.85, 0.90),
        (4, 0.0, 79, 0.55, 0.90), (4, 0.5, 81, 0.50, 0.90), (4, 1.5, 83, 0.80, 0.94), (4, 2.5, 79, 0.70, 0.88),
        (5, 0.0, 82, 0.75, 0.94), (5, 1.5, 78, 0.55, 0.88), (5, 2.5, 76, 0.80, 0.88),
        (6, 0.0, 74, 0.65, 0.88), (6, 1.0, 78, 0.55, 0.90), (6, 2.0, 83, 0.85, 0.94),
        (7, 0.0, 82, 0.60, 0.94), (7, 1.0, 85, 0.60, 0.96), (7, 2.0, 82, 0.95, 0.94),
    ]

    # Bars 0..7: Blazing Tsugaru Shamisen + Alto Sax hook!
    play_p(0,  SHAM, shout_A, 1.00)
    play_p(8,  SHAM, shout_A, 1.02)
    play_p(8,  ALTO, shout_A, 0.92)
    # Bars 16..39: Full Big-Band Shout Chorus (Trumpet + Alto + Tenor + Shamisen!)
    play_p(16, TRUMPET, shout_A, 0.96)
    play_p(16, TENOR,   [(bo, bt, m - 12, d, v * 0.88) for bo, bt, m, d, v in shout_A], 0.90)
    play_p(16, SHAM,    shout_A, 0.98)
    play_p(24, ALTO,    solo_B, 1.00)
    play_p(24, SHAM,    shout_A, 0.94)
    play_p(32, TRUMPET, shout_A, 1.00)
    play_p(32, ALTO,    shout_A, 0.92)
    play_p(32, SHAM,    shout_A, 1.02)
    # Bars 40..55 (Bridge Duel): Virtuosic Alto Sax vs Tsugaru Shamisen!
    play_p(40, ALTO,    solo_B, 1.04)
    play_p(48, SHAM,    shout_A, 1.06)
    play_p(48, TRUMPET, solo_B, 0.96)
    for b in range(48, 56):
        mx.add_mono(synth_tsugaru_tataki(59.0 if b % 2 == 0 else 66.0, dur_sec=0.35, vel=0.88, seed=b * 37), b * 4.0 * mx.beat_sec, pan=0.22, gain=0.32, reverb=0.18)
    # Bars 56..71 (All-In Gambling Tension Break): Nohkan + Ryuteki + Hyoshigi Kizami!
    for bi, (bo, midi_n) in enumerate([(0, 83.0), (2, 86.0), (4, 88.0), (6, 90.0), (10, 91.0), (14, 94.0)]):
        mx.add_mono(synth_nohkan_hishigi(midi_n, dur_sec=1.0, vel=0.76, shriek=(bo >= 10), seed=560 + bi), sw(56 + bo, 1.0, SW) * mx.beat_sec, pan=0.34 if bi % 2 == 0 else -0.34, gain=0.26, reverb=0.40, delay=0.16)
    # Bars 72..103 (MAXIMUM BIG-BAND SHOUT FINALE — All Horns + Shamisen + Ryuteki!)
    play_p(72, TRUMPET, shout_A, 1.02)
    play_p(72, ALTO,    solo_B,  1.00)
    play_p(72, SHAM,    shout_A, 1.06)
    play_p(80, TRUMPET, solo_B,  1.02)
    play_p(80, TENOR,   [(bo, bt, m - 12, d, v * 0.90) for bo, bt, m, d, v in shout_A], 0.94)
    play_p(80, SHAM,    shout_A, 1.06)
    play_p(88, ALTO,    shout_A, 1.04)
    play_p(88, TRUMPET, shout_A, 1.02)
    play_p(88, SHAM,    shout_A, 1.08)
    play_p(96, TRUMPET, shout_A, 1.04)
    play_p(96, ALTO,    solo_B,  1.02)
    play_p(96, SHAM,    shout_A, 1.08)
    for bi, (bo, midi_n) in enumerate([(0, 83.0), (2, 86.0), (4, 88.0), (6, 90.0)]):
        mx.add_mono(synth_ryuteki(midi_n, dur_sec=0.60, vel=0.82, glide_from=-1.0, seed=960 + bi), sw(96 + bo, 0.0, SW) * mx.beat_sec, pan=-0.26, gain=0.28, reverb=0.30, delay=0.12)
    for b in range(72, 104, 2):
        mx.add_mono(synth_tsugaru_tataki(59.0 if b % 4 == 0 else 66.0, dur_sec=0.34, vel=0.90, seed=b * 53), b * 4.0 * mx.beat_sec, pan=0.20, gain=0.32, reverb=0.16)

    audio = mx.mixdown(
        rt60=1.60, predelay_ms=14.0, reverb_brightness=0.64, reverb_return=0.58,
        delay_beats=0.5, delay_feedback=0.26, delay_lp_hz=3600.0, delay_return=0.28,
        chorus_rate=0.50, chorus_depth_ms=3.4, chorus_return=0.34,
        warmth=0.28, width=1.22, low_shelf_db=2.4, mid_dip_db=-1.0, high_shelf_db=1.0,
        target_rms_db=-12.6, seed=8208,
    )
    out = OUT_DIR / "08_blood_moon_all_in_bigband.mp3"
    m = export_audio(audio, out, title="Blood Moon All-In — Final Pour (Big-Band Swing × Taiko)", artist="The Last Noobian OST")
    return {
        "id": "08", "key": "pr_bigband", "category": "ALL-IN BIG-BAND CLIMAX",
        "filename": out.name, "title": "Blood Moon All-In — Final Pour", "jp": "紅月の大勝負 · 絶頂スウィング",
        "usage": "Kakegurui-style high-stakes big-band jazz × Taiko & Shamisen showdown for final rounds & Spiritum",
        "bpm": "152 BPM (Big-Band Swing)", "musical_key": "B Minor / Hirajoshi Blues",
        "style": "Double-Time Upright Bass, Jazz Kit Ride Bell, Brass Section, Trumpet, Alto & Tenor Sax, Grand Piano, Tsugaru Shamisen, Ryūteki, Nohkan, Ō-daiko, Shime-daiko & Hyōshigi",
        "loop": True, "duration_sec": m["duration_sec"],
        "duration_fmt": f"{int(m['duration_sec']//60)}:{int(m['duration_sec']%60):02d}",
        "size_mb": round(out.stat().st_size / 1048576, 2), "status": "ready",
    }


def main():
    t0 = time.perf_counter()
    bank = RolandBank()
    metas = []
    for name, fn in [
        ("Track 06: Sakura Midnight Bossa", compose_sakura_midnight_bossa),
        ("Track 07: Onmyo Fox Trickster Swing", compose_onmyo_fox_trickster_swing),
        ("Track 08: Blood Moon All-In Big-Band", compose_blood_moon_bigband),
    ]:
        print(f"[PotionPackB] Rendering {name}...")
        meta = fn(bank)
        metas.append(meta)
        print(f"  -> {meta['filename']} ({meta['duration_fmt']}, {meta['size_mb']} MB)")
    (OUT_DIR / "_pack_b.json").write_text(json.dumps(metas, indent=2), encoding="utf-8")
    print(f"[PotionPackB] Finished 3 tracks in {time.perf_counter() - t0:.1f}s")


if __name__ == "__main__":
    main()
