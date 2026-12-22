"""
The Last Noobian — Potion Roulette ("Kegare Cup") Extended Minigame OST Pack A
Saves to audio/ost_potion/:
  03_velvet_kitsune_lounge.mp3  — Persona-style Midnight Acid-Jazz Lounge (104 BPM, Fm9, ~3:05)
  04_yakuza_backalley_funk.mp3  — Showa Tokyo Parlor Funk × Slap Bass & Shamisen (116 BPM, Em9, ~3:02)
  05_kegare_candle_and_dice.mp3 — Dark Buckshot Roulette × Kaidan Horror Pulse (118 BPM, C#m, ~2:59)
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

from engine import (
    SR,
    RolandBank,
    TrackMixer,
    VoiceProfile,
    export_audio,
    synth_rain_bed,
)
from jp_instruments import (
    synth_biwa_sawari,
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
    synth_mokugyo,
    synth_odaiko,
    synth_ryuteki,
    synth_tsugaru_tataki,
)


def synth_horror_sub(dur_sec: float, root_hz: float = 34.65, gain: float = 0.14, seed: int = 815) -> np.ndarray:
    """Seamless-looping dark subterranean analog sub-drone bed (returns stereo Nx2)."""
    rng = np.random.default_rng(seed)
    n = max(64, int(round(dur_sec * SR)))
    t = np.arange(n, dtype=np.float64) / SR
    # Quantize to integer cycles over dur_sec so the drone wraps with zero phase click!
    f1 = max(1, round(root_hz * dur_sec)) / dur_sec
    f2 = max(1, round(root_hz * 1.5 * dur_sec)) / dur_sec
    f3 = max(1, round(root_hz * 2.0 * dur_sec)) / dur_sec
    lfo_l = 0.78 + 0.22 * np.sin(2.0 * np.pi * max(1, round(dur_sec / 12.0)) * t / dur_sec)
    lfo_r = 0.78 + 0.22 * np.sin(2.0 * np.pi * max(1, round(dur_sec / 12.0)) * t / dur_sec + 1.35)
    p1, p2, p3 = rng.uniform(0.0, 2.0 * np.pi, size=3)
    base = (
        0.72 * np.sin(2.0 * np.pi * f1 * t + p1)
        + 0.22 * np.sin(2.0 * np.pi * f2 * t + p2)
        + 0.18 * np.sin(2.0 * np.pi * f3 * t + p3)
    )
    out = np.empty((n, 2), dtype=np.float32)
    out[:, 0] = (base * lfo_l * gain).astype(np.float32)
    out[:, 1] = (base * lfo_r * gain).astype(np.float32)
    return out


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
# TRACK 03: VELVET KITSUNE LOUNGE (Persona Acid-Jazz Lounge, 104 BPM, Fm9)
# =============================================================================
def compose_velvet_kitsune_lounge(bank: RolandBank) -> dict:
    bpm = 104.0
    total_bars = 80  # 80 * 4 * (60/104) = 184.62s (3m 05s)
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=7.0, seed=8103)
    SW = 0.62

    # Gentle midnight rain on parlor glass outside
    mx.add_stereo(synth_rain_bed(mx.loop_sec, gain=0.016, dark=False, seed=813), 0.0, reverb=0.14)

    BASS = VoiceProfile(
        prog=35, gain=0.68, pan=-0.04, attack=0.010, decay=0.55, sustain=0.65, release=0.22,
        lp_hz=1750.0, reverb_send=0.14, chorus_send=0.14,
    )
    PIANO = VoiceProfile(
        prog=0, gain=0.44, pan=0.14, attack=0.004, decay=0.85, sustain=0.38, release=0.38,
        lp_hz=5600.0, stereo_detune=3.5, reverb_send=0.32, delay_send=0.10,
    )
    RHODES = VoiceProfile(
        prog=4, gain=0.42, pan=-0.26, attack=0.012, decay=1.10, sustain=0.58, release=0.45,
        lp_hz=3800.0, tremolo_hz=3.8, tremolo_depth=0.16, stereo_detune=5.0,
        reverb_send=0.34, chorus_send=0.42,
    )
    JAZZ_GT = VoiceProfile(
        prog=26, gain=0.44, pan=-0.34, attack=0.006, decay=0.62, sustain=0.42, release=0.26,
        lp_hz=3800.0, reverb_send=0.28, chorus_send=0.22, delay_send=0.12,
    )
    VIBES = VoiceProfile(
        prog=11, gain=0.34, pan=0.38, attack=0.005, decay=1.30, sustain=0.30, release=0.60,
        lp_hz=6000.0, tremolo_hz=4.8, tremolo_depth=0.18, reverb_send=0.40, delay_send=0.16,
    )
    KOTO = VoiceProfile(
        prog=107, gain=0.36, pan=0.44, attack=0.004, decay=0.65, sustain=0.20, release=0.32,
        lp_hz=6200.0, reverb_send=0.36, delay_send=0.16,
    )
    SHAKU = VoiceProfile(
        prog=77, gain=0.36, pan=-0.20, attack=0.075, decay=0.36, sustain=0.72, release=0.34,
        lp_hz=4200.0, vibrato_hz=4.6, vibrato_cents=14.0, vibrato_delay=0.24,
        reverb_send=0.46, delay_send=0.20,
    )
    BRUSH = VoiceProfile(
        prog=40, is_drum=True, gain=0.52, pan=0.06, attack=0.002, decay=0.24, sustain=0.42, release=0.16,
        lp_hz=11000.0, reverb_send=0.20,
    )

    # F minor 9 luxury acid-jazz progression
    prog_A = [
        ([56, 60, 63, 67], [41, 41, 44, 48]),  # Fm9
        ([56, 62, 65, 67], [46, 46, 48, 46]),  # Bb13
        ([55, 58, 62, 65], [39, 43, 46, 43]),  # Ebmaj9
        ([53, 56, 60, 63], [37, 41, 44, 43]),  # Dbmaj7#11
        ([53, 58, 61, 65], [43, 46, 49, 46]),  # Gm7b5
        ([52, 58, 61, 63], [48, 46, 44, 43]),  # C7#9b13
        ([56, 60, 63, 67], [41, 44, 48, 46]),  # Fm9
        ([55, 58, 61, 64], [48, 43, 46, 48]),  # C7alt
    ]
    prog_B = [
        ([53, 56, 60, 63], [37, 41, 44, 46]),  # Dbmaj9
        ([55, 58, 62, 65], [39, 43, 46, 48]),  # Ebmaj9
        ([56, 60, 63, 67], [41, 48, 44, 43]),  # Fm9
        ([55, 58, 62, 67], [43, 46, 48, 46]),  # Gm7 / C13
        ([53, 56, 60, 63], [37, 44, 41, 39]),  # Dbmaj9
        ([53, 58, 61, 65], [43, 46, 43, 41]),  # Gm7b5
        ([52, 58, 61, 63], [48, 46, 43, 40]),  # C7#9
        ([52, 58, 61, 64], [48, 43, 46, 43]),  # C7b9 -> Fm9
    ]

    def ch(bar: int):
        if bar < 4:
            return prog_A[0] if bar % 2 == 0 else prog_A[5]
        b = bar - 4
        if 32 <= b < 48:
            return prog_B[b % 8]
        return prog_A[b % 8]

    for bar in range(total_bars):
        voicing, bass_notes = ch(bar)
        energy = 0.56 if bar < 4 else (0.78 if bar < 20 else (0.90 if bar < 36 else (0.86 if bar < 52 else 0.96)))

        # Silky Acid-Jazz Fretless Bass groove (syncopated pocket!)
        b0, b1, b2, b3 = bass_notes
        mx.play(bank, BASS, bar * 4.0, b0, 1.35, vel=0.80 * energy, human_ms=8.0)
        mx.play(bank, BASS, sw(bar, 1.5, SW), b1, 0.75, vel=0.66 * energy, human_ms=8.0)
        mx.play(bank, BASS, bar * 4.0 + 2.5, b2, 0.70, vel=0.72 * energy, human_ms=8.0)
        mx.play(bank, BASS, sw(bar, 3.5, SW), b3, 0.55, vel=0.64 * energy, human_ms=8.0)

        # Intimate Acid-Jazz Brushed Drums + Cabasa pocket
        for bt in range(4):
            mx.play(bank, BRUSH, bar * 4.0 + bt, 69, 0.16, vel=0.34 * energy, human_ms=6.0, pan_override=0.30)
            mx.play(bank, BRUSH, sw(bar, bt + 0.5, SW), 69, 0.14, vel=0.24 * energy, human_ms=6.0, pan_override=0.30)
            if bt == 0:
                mx.play(bank, BRUSH, bar * 4.0, 36, 0.30, vel=0.58 * energy, human_ms=5.0, pan_override=0.0)
                mx.play(bank, BRUSH, bar * 4.0 + 0.02, 40, 1.2, vel=0.26 * energy, human_ms=6.0, pan_override=-0.08)
            if bt in (1, 3):
                mx.play(bank, BRUSH, bar * 4.0 + bt, 37 if bar < 20 else 38, 0.22, vel=0.52 * energy, human_ms=6.0, pan_override=-0.10)
                mx.play(bank, BRUSH, bar * 4.0 + bt, 44, 0.15, vel=0.38 * energy, human_ms=5.0, pan_override=-0.18)
            if bt == 2:
                mx.play(bank, BRUSH, sw(bar, 2.5, SW), 36, 0.26, vel=0.46 * energy, human_ms=6.0, pan_override=0.0)
                if bar >= 20:
                    mx.play(bank, BRUSH, bar * 4.0 + 2.0, 51, 0.65, vel=0.40 * energy, human_ms=7.0, pan_override=0.22)
                    mx.play(bank, BRUSH, sw(bar, 3.5, SW), 51, 0.35, vel=0.34 * energy, human_ms=7.0, pan_override=0.22)

        # Warm Rhodes pad-chords + crisp Grand Piano comp answers
        mx.play_chord(bank, RHODES, bar * 4.0, voicing, 2.2, vel=0.52 * energy, strum_ms=26.0)
        mx.play_chord(bank, RHODES, sw(bar, 2.5, SW), voicing, 1.35, vel=0.46 * energy, strum_ms=20.0)
        if bar >= 4 and (bar % 2 == 1):
            mx.play_chord(bank, PIANO, sw(bar, 1.5, SW), [n + 12 for n in voicing[:3]], 0.55, vel=0.48 * energy, strum_ms=14.0)
            mx.play_chord(bank, PIANO, sw(bar, 3.5, SW), [n + 12 for n in voicing[1:]], 0.45, vel=0.44 * energy, strum_ms=12.0)

        # Delicate Japanese Shrine Lounge details: Koto cascades, Kotsuzumi pocket, crystal Orin/Kagura-suzu
        if bar >= 4 and (bar % 4 == 0):
            k_notes = [65, 68, 70, 72, 75, 77]
            for ki, kn in enumerate(k_notes):
                mx.play(bank, KOTO, bar * 4.0 + 3.0 + ki * 0.13, kn, 1.0, vel=0.38 + 0.03 * ki, human_ms=5.0)
        if bar >= 8 and (bar % 2 == 0):
            mx.add_mono(synth_kotsuzumi(205.0, bend_ratio=1.28, vel=0.70, seed=bar * 13), sw(bar, 3.5, SW) * mx.beat_sec, pan=-0.38, gain=0.24 * energy, reverb=0.28)
        if bar >= 4 and ((bar - 4) % 8 == 0):
            t_c = bar * 4.0 * mx.beat_sec
            mx.add_stereo(synth_kagura_suzu(dur_sec=0.85, shakes=3, vel=0.55, seed=bar * 7), t_c, gain=0.16, reverb=0.46)
            mx.add_stereo(synth_orin_bowl(freq_hz=1046.5 if bar % 16 == 4 else 698.46, dur_sec=2.8, vel=0.58), t_c, gain=0.12, reverb=0.50)

    def play_p(start_bar: int, prof: VoiceProfile, seq, scale: float = 1.0):
        for bo, bt, m, d, v in seq:
            mx.play(bank, prof, sw(start_bar + bo, bt, SW), m, d, vel=v * scale, human_ms=9.0)

    # Silky F-minor pentatonic/Dorian lounge melody (agile, breathy rests, classy jazz turns!)
    mel_piano_A = [
        (0, 0.5, 72, 0.55, 0.72), (0, 1.0, 75, 0.45, 0.74), (0, 1.5, 77, 1.0, 0.78), (0, 3.0, 75, 0.45, 0.68), (0, 3.5, 72, 0.50, 0.70),
        (1, 0.5, 70, 0.85, 0.72), (1, 1.5, 72, 0.45, 0.68), (1, 2.0, 74, 1.25, 0.76),
        (2, 0.5, 75, 0.50, 0.72), (2, 1.0, 77, 0.45, 0.74), (2, 1.5, 79, 1.15, 0.80), (2, 3.0, 77, 0.45, 0.70), (2, 3.5, 74, 0.50, 0.68),
        (3, 0.0, 72, 1.40, 0.74), (3, 2.0, 70, 0.55, 0.66), (3, 2.5, 68, 0.90, 0.68),
        (4, 0.5, 70, 0.55, 0.72), (4, 1.5, 73, 0.85, 0.76), (4, 2.5, 77, 1.10, 0.80),
        (5, 0.0, 76, 0.95, 0.78), (5, 1.5, 73, 0.55, 0.72), (5, 2.0, 70, 1.10, 0.74), (5, 3.5, 67, 0.45, 0.66),
        (6, 0.0, 68, 0.95, 0.74), (6, 1.5, 72, 0.55, 0.72), (6, 2.0, 75, 1.20, 0.78),
        (7, 0.5, 73, 0.55, 0.72), (7, 1.5, 72, 0.55, 0.70), (7, 2.5, 70, 1.00, 0.72),
    ]
    mel_guitar_A = [
        (0, 0.0, 65, 0.45, 0.74), (0, 0.5, 68, 0.45, 0.72), (0, 1.5, 72, 0.75, 0.78), (0, 2.5, 70, 0.50, 0.70), (0, 3.5, 68, 0.45, 0.68),
        (1, 0.0, 67, 0.85, 0.74), (1, 1.5, 70, 0.50, 0.70), (1, 2.5, 74, 0.90, 0.78),
        (2, 0.0, 75, 0.45, 0.78), (2, 0.5, 74, 0.40, 0.72), (2, 1.0, 70, 0.55, 0.74), (2, 2.0, 67, 0.85, 0.72), (2, 3.5, 70, 0.45, 0.70),
        (3, 0.0, 72, 0.95, 0.78), (3, 1.5, 68, 0.55, 0.70), (3, 2.5, 65, 0.95, 0.72),
        (4, 0.5, 70, 0.45, 0.74), (4, 1.0, 73, 0.50, 0.76), (4, 2.0, 70, 0.45, 0.72), (4, 2.5, 67, 0.85, 0.74),
        (5, 0.5, 64, 0.45, 0.72), (5, 1.0, 67, 0.45, 0.74), (5, 1.5, 70, 0.50, 0.76), (5, 2.5, 73, 0.95, 0.80),
        (6, 0.0, 72, 0.90, 0.78), (6, 1.5, 68, 0.45, 0.72), (6, 2.0, 65, 0.95, 0.74),
        (7, 0.5, 67, 0.45, 0.72), (7, 1.5, 70, 0.55, 0.74), (7, 2.5, 73, 0.95, 0.78),
    ]
    mel_bridge_B = [
        (0, 0.5, 77, 1.15, 0.74), (0, 2.0, 75, 0.70, 0.70), (0, 3.0, 72, 0.75, 0.68),
        (1, 0.0, 74, 1.35, 0.76), (1, 2.0, 75, 0.65, 0.72), (1, 3.0, 79, 0.85, 0.76),
        (2, 0.0, 77, 1.45, 0.78), (2, 2.0, 75, 0.65, 0.72), (2, 3.0, 72, 0.80, 0.70),
        (3, 0.0, 74, 1.20, 0.76), (3, 2.0, 72, 0.70, 0.70), (3, 3.0, 70, 0.85, 0.72),
        (4, 0.5, 72, 1.10, 0.74), (4, 2.0, 75, 0.85, 0.76), (4, 3.0, 77, 0.85, 0.78),
        (5, 0.0, 79, 1.25, 0.80), (5, 2.0, 77, 0.70, 0.74), (5, 3.0, 73, 0.85, 0.72),
        (6, 0.0, 76, 1.35, 0.78), (6, 2.0, 73, 0.70, 0.72), (6, 3.0, 70, 0.85, 0.72),
        (7, 0.0, 72, 1.15, 0.76), (7, 1.5, 70, 0.60, 0.70), (7, 2.5, 67, 1.10, 0.72),
    ]

    # Arrangement across 80 bars
    play_p(4,  PIANO, mel_piano_A, 0.96)
    play_p(12, JAZZ_GT, mel_guitar_A, 1.00)
    play_p(12, VIBES, [(bo, bt, m + 12 if m < 72 else m, d, v * 0.68) for bo, bt, m, d, v in mel_piano_A[::2]], 0.92)
    play_p(20, PIANO, mel_piano_A, 1.02)
    play_p(20, JAZZ_GT, mel_guitar_A, 0.86)
    play_p(28, VIBES, mel_piano_A, 0.98)
    play_p(28, JAZZ_GT, mel_guitar_A, 0.94)
    # Bridge (Bars 36..51): Shakuhachi + Piano duet over lush Dbmaj9 - Ebmaj9!
    play_p(36, SHAKU, mel_bridge_B, 0.94)
    play_p(44, PIANO, mel_bridge_B, 1.00)
    play_p(44, VIBES, [(bo, bt, m, d * 0.9, v * 0.75) for bo, bt, m, d, v in mel_bridge_B], 0.88)
    # Velvet Return & Solo Trade (Bars 52..79)
    play_p(52, JAZZ_GT, mel_guitar_A, 1.04)
    play_p(52, PIANO, mel_piano_A, 0.92)
    play_p(60, PIANO, mel_piano_A, 1.04)
    play_p(60, VIBES, mel_guitar_A, 0.96)
    play_p(68, JAZZ_GT, mel_guitar_A, 0.98)
    play_p(68, SHAKU, mel_piano_A, 0.86)
    play_p(76, PIANO, [t for t in mel_piano_A if t[0] < 4], 0.96)

    audio = mx.mixdown(
        rt60=1.75, predelay_ms=15.0, reverb_brightness=0.58, reverb_return=0.62,
        delay_beats=0.75, delay_feedback=0.28, delay_lp_hz=3300.0, delay_return=0.34,
        chorus_rate=0.40, chorus_depth_ms=4.2, chorus_return=0.50,
        warmth=0.26, width=1.20, low_shelf_db=2.2, mid_dip_db=-1.2, high_shelf_db=0.8,
        target_rms_db=-13.8, seed=8103,
    )
    out = OUT_DIR / "03_velvet_kitsune_lounge.mp3"
    m = export_audio(audio, out, title="Velvet Kitsune Lounge (Acid-Jazz Parlor)", artist="The Last Noobian OST")
    return {
        "id": "03", "key": "pr_lounge", "category": "ACID-JAZZ LOUNGE",
        "filename": out.name, "title": "Velvet Kitsune Lounge", "jp": "狐の隠れ家 · 夜のジャズ",
        "usage": "Persona-style midnight Tokyo acid-jazz lounge — effortlessly cool, classy speakeasy mind-game",
        "bpm": "104 BPM (Swing)", "musical_key": "F Minor 9",
        "style": "Grand Piano, Fender Rhodes, Fretless Bass, Brushed Jazz Kit, Jazz Guitar, Vibraphone, Koto, Shakuhachi & Kotsuzumi",
        "loop": True, "duration_sec": m["duration_sec"],
        "duration_fmt": f"{int(m['duration_sec']//60)}:{int(m['duration_sec']%60):02d}",
        "size_mb": round(out.stat().st_size / 1048576, 2), "status": "ready",
    }


# =============================================================================
# TRACK 04: YAKUZA BACK-ALLEY FUNK (Tokyo Parlor Funk × Slap Bass & Shamisen, 116 BPM)
# =============================================================================
def compose_yakuza_backalley_funk(bank: RolandBank) -> dict:
    bpm = 116.0
    total_bars = 88  # 88 * 4 * (60/116) = 182.07s (3m 02s)
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=6.0, seed=8104)

    SLAP = VoiceProfile(
        prog=36, gain=0.72, pan=-0.04, attack=0.003, decay=0.28, sustain=0.45, release=0.14,
        lp_hz=3200.0, reverb_send=0.10,
    )
    CLAV = VoiceProfile(
        prog=7, gain=0.40, pan=-0.34, attack=0.003, decay=0.24, sustain=0.20, release=0.12,
        lp_hz=4800.0, reverb_send=0.16, chorus_send=0.20,
    )
    RHODES = VoiceProfile(
        prog=4, gain=0.34, pan=0.28, attack=0.006, decay=0.55, sustain=0.48, release=0.24,
        lp_hz=4200.0, stereo_detune=4.0, reverb_send=0.22, chorus_send=0.32,
    )
    SHAM = VoiceProfile(
        prog=106, gain=0.54, pan=0.24, attack=0.003, decay=0.24, sustain=0.16, release=0.12,
        lp_hz=6800.0, reverb_send=0.20, delay_send=0.10,
    )
    TENOR = VoiceProfile(
        prog=66, gain=0.42, pan=-0.24, attack=0.022, decay=0.26, sustain=0.78, release=0.18,
        lp_hz=4600.0, vibrato_hz=5.2, vibrato_cents=14.0, vibrato_delay=0.18,
        reverb_send=0.28, delay_send=0.10,
    )
    BRASS = VoiceProfile(
        prog=61, gain=0.34, pan=0.30, attack=0.014, decay=0.20, sustain=0.68, release=0.14,
        lp_hz=5000.0, reverb_send=0.24,
    )
    KIT = VoiceProfile(
        prog=32, is_drum=True, gain=0.60, pan=0.04, attack=0.002, decay=0.22, sustain=0.38, release=0.14,
        lp_hz=12000.0, reverb_send=0.16,
    )

    # E Minor Dorian Tokyo Funk progression
    # (chord_notes, slap_riff_16th_tuples (beat_off, midi, dur, vel))
    def funk_chord(bar: int):
        if bar < 4:
            return [55, 59, 62, 66], 40  # Em9 vamp
        b = (bar - 4) % 16
        if 36 <= bar < 52:
            # Funky Bridge: Cmaj9 - B7#9 - Am9 - D13 - Gmaj9 - F#m7b5 - B7#9
            seq = [
                ([55, 59, 62, 64], 36), ([54, 57, 62, 63], 47),
                ([52, 55, 59, 64], 45), ([54, 57, 60, 64], 38),
                ([54, 57, 59, 62], 43), ([54, 57, 60, 64], 42),
                ([51, 57, 62, 66], 47), ([51, 57, 62, 66], 47),
            ]
            return seq[(bar - 36) % 8]
        seq_a = [
            ([55, 59, 62, 66], 40), ([55, 59, 62, 66], 40),  # Em9 (2 bars)
            ([55, 61, 64, 66], 45), ([55, 61, 64, 66], 45),  # A13 (2 bars)
            ([55, 59, 62, 64], 36), ([54, 57, 60, 64], 38),  # Cmaj9 - D13
            ([55, 59, 62, 66], 40), ([51, 57, 62, 66], 47),  # Em9 - B7#9
        ]
        return seq_a[b % 8]

    for bar in range(total_bars):
        voicing, root = funk_chord(bar)
        is_break = 52 <= bar < 60
        energy = 0.68 if bar < 4 else (0.86 if bar < 20 else (0.96 if bar < 52 else (0.72 if is_break else 1.00)))

        # Tight 16th-note Funk Slap Bass riff!
        r_hi = root + 12
        r_b7 = root + 10
        r_5  = root + 7
        slap_pat = [
            (0.00, root, 0.35, 0.88), (0.75, root, 0.20, 0.72), (1.00, r_b7, 0.25, 0.80),
            (1.50, r_hi, 0.30, 0.90), (2.25, r_5,  0.22, 0.76), (2.50, root, 0.35, 0.86),
            (3.25, r_b7, 0.22, 0.78), (3.50, r_hi, 0.22, 0.88), (3.75, r_5,  0.22, 0.74),
        ]
        for boff, n, dur, v in slap_pat:
            mx.play(bank, SLAP, bar * 4.0 + boff, n, dur, vel=v * energy, human_ms=4.0)

        # Crisp Funk Drums (16th hi-hats, ghost snares, funky kick, tambourine!)
        for step in range(16):
            bt = bar * 4.0 + step * 0.25
            # 16th hi-hats with accent on 8ths & open hat on 'and of 4'
            if step == 14:
                mx.play(bank, KIT, bt, 46, 0.25, vel=0.52 * energy, human_ms=4.0, pan_override=-0.20)
            else:
                hv = (0.48 if step % 4 == 0 else (0.38 if step % 2 == 0 else 0.24)) * energy
                mx.play(bank, KIT, bt, 42, 0.10, vel=hv, human_ms=4.0, pan_override=-0.20)
            if step in (0, 6, 10) or (bar % 2 == 1 and step == 11):
                mx.play(bank, KIT, bt, 36, 0.26, vel=0.78 * energy, human_ms=3.0, pan_override=0.0)
            if step in (4, 12):
                mx.play(bank, KIT, bt, 38, 0.22, vel=0.72 * energy, human_ms=4.0, pan_override=-0.06)
                if not is_break and bar >= 12:
                    mx.play(bank, KIT, bt, 54, 0.18, vel=0.42 * energy, human_ms=4.0, pan_override=0.28)
            elif step in (7, 9, 15) and bar >= 8:
                mx.play(bank, KIT, bt, 38, 0.12, vel=0.28 * energy, human_ms=5.0, pan_override=-0.06)

        # Japanese Funk Percussion: Shime-daiko rim grooves & Hyoshigi turnaround snaps!
        if bar >= 8 and not is_break:
            for boff, rim in [(0.75, True), (1.75, True), (2.75, False), (3.5, True)]:
                mx.add_mono(synth_shime_daiko(rim=rim, vel=0.78, seed=bar * 23 + int(boff * 10)), (bar * 4.0 + boff) * mx.beat_sec, pan=-0.30, gain=0.22 * energy, reverb=0.16)
        if bar % 4 == 3:
            for k, boff in enumerate([3.0, 3.25, 3.5, 3.75]):
                mx.add_mono(synth_hyoshigi(pitch_scale=1.02 + 0.03 * k, vel=0.78, seed=bar * 41 + k), (bar * 4.0 + boff) * mx.beat_sec, pan=0.40, gain=0.24 * energy, reverb=0.18)

        # Funky Clavinet 16th stabs + Rhodes warm sustain
        if not is_break:
            for boff, dur, v in [(0.5, 0.20, 0.62), (1.25, 0.18, 0.52), (1.75, 0.20, 0.58), (2.5, 0.22, 0.60), (3.25, 0.18, 0.54)]:
                mx.play_chord(bank, CLAV, bar * 4.0 + boff, voicing, dur, vel=v * energy, strum_ms=5.0)
        mx.play_chord(bank, RHODES, bar * 4.0, voicing, 1.4, vel=0.46 * energy, strum_ms=12.0)

        # Punchy Brass Section horn hits on phrases!
        if (12 <= bar < 36) or bar >= 60:
            if bar % 2 == 0:
                mx.play_chord(bank, BRASS, bar * 4.0 + 0.0, [n + 12 for n in voicing[:3]], 0.30, vel=0.68 * energy, strum_ms=4.0)
                mx.play_chord(bank, BRASS, bar * 4.0 + 2.75, [n + 12 for n in voicing[:3]], 0.24, vel=0.62 * energy, strum_ms=4.0)
            elif bar % 4 == 3:
                mx.play_chord(bank, BRASS, bar * 4.0 + 3.0, [n + 12 for n in voicing], 0.65, vel=0.76 * energy, strum_ms=4.0)

    def play_st(start_bar: int, prof: VoiceProfile, seq, scale: float = 1.0):
        for bo, bt, m, d, v in seq:
            mx.play(bank, prof, (start_bar + bo) * 4.0 + bt, m, d, vel=v * scale, human_ms=6.0)

    # Wicked Tsugaru Shamisen funk riff (E Minor Blues / Dorian!)
    sham_funk = [
        (0, 0.0, 64, 0.30, 0.88), (0, 0.5, 67, 0.25, 0.80), (0, 0.75, 71, 0.30, 0.86), (0, 1.5, 74, 0.40, 0.90), (0, 2.25, 76, 0.35, 0.92), (0, 3.0, 74, 0.25, 0.82), (0, 3.5, 71, 0.30, 0.84),
        (1, 0.0, 70, 0.30, 0.86), (1, 0.5, 67, 0.30, 0.80), (1, 1.0, 64, 0.45, 0.88), (1, 2.0, 67, 0.25, 0.80), (1, 2.5, 71, 0.25, 0.84), (1, 3.0, 74, 0.45, 0.88),
        (2, 0.0, 73, 0.35, 0.88), (2, 0.75, 71, 0.30, 0.82), (2, 1.5, 69, 0.45, 0.86), (2, 2.5, 73, 0.30, 0.86), (2, 3.0, 76, 0.45, 0.92),
        (3, 0.0, 79, 0.40, 0.92), (3, 0.75, 76, 0.30, 0.86), (3, 1.5, 73, 0.35, 0.84), (3, 2.25, 71, 0.30, 0.82), (3, 3.0, 69, 0.45, 0.84),
        (4, 0.0, 76, 0.35, 0.90), (4, 0.5, 74, 0.30, 0.84), (4, 1.0, 71, 0.35, 0.86), (4, 2.0, 67, 0.35, 0.82), (4, 2.75, 71, 0.40, 0.88),
        (5, 0.0, 74, 0.35, 0.88), (5, 0.75, 76, 0.35, 0.90), (5, 1.5, 78, 0.45, 0.92), (5, 2.5, 76, 0.35, 0.86), (5, 3.25, 74, 0.35, 0.84),
        (6, 0.0, 76, 0.45, 0.92), (6, 1.0, 74, 0.30, 0.84), (6, 1.5, 71, 0.35, 0.86), (6, 2.5, 67, 0.40, 0.84), (6, 3.25, 64, 0.40, 0.86),
        (7, 0.0, 71, 0.30, 0.88), (7, 0.5, 74, 0.25, 0.84), (7, 1.0, 75, 0.35, 0.90), (7, 1.75, 78, 0.40, 0.92), (7, 2.5, 75, 0.35, 0.88), (7, 3.25, 71, 0.40, 0.86),
    ]
    sax_funk = [
        (0, 0.5, 76, 0.55, 0.84), (0, 1.5, 74, 0.40, 0.80), (0, 2.0, 71, 0.75, 0.86), (0, 3.25, 74, 0.45, 0.82),
        (1, 0.0, 75, 0.80, 0.88), (1, 1.5, 71, 0.45, 0.82), (1, 2.25, 69, 0.60, 0.80), (1, 3.0, 66, 0.65, 0.84),
        (2, 0.0, 67, 0.50, 0.82), (2, 0.75, 71, 0.50, 0.84), (2, 1.5, 76, 0.85, 0.88), (2, 3.0, 74, 0.55, 0.84),
        (3, 0.0, 78, 0.75, 0.90), (3, 1.25, 76, 0.45, 0.84), (3, 2.0, 74, 0.70, 0.86), (3, 3.0, 71, 0.65, 0.82),
        (4, 0.5, 74, 0.55, 0.86), (4, 1.5, 76, 0.55, 0.88), (4, 2.5, 79, 0.85, 0.92),
        (5, 0.0, 78, 0.65, 0.88), (5, 1.0, 76, 0.45, 0.84), (5, 1.75, 74, 0.65, 0.86), (5, 3.0, 72, 0.65, 0.84),
        (6, 0.0, 75, 0.75, 0.90), (6, 1.25, 78, 0.55, 0.90), (6, 2.25, 81, 0.75, 0.94),
        (7, 0.0, 79, 0.50, 0.90), (7, 0.75, 78, 0.45, 0.88), (7, 1.5, 75, 0.55, 0.88), (7, 2.5, 71, 0.90, 0.86),
    ]

    play_st(4,  SHAM, sham_funk, 0.98)
    play_st(12, SHAM, sham_funk, 1.00)
    play_st(20, TENOR, sax_funk, 0.96)
    play_st(28, SHAM, sham_funk, 1.02)
    play_st(28, TENOR, sax_funk, 0.86)
    # Bridge (36..51): Tenor Sax lead + Tsugaru bachi answers
    play_st(36, TENOR, sax_funk, 1.02)
    play_st(44, SHAM, sham_funk, 1.04)
    # Funk Breakdown (52..59): Pure Slap Bass + Drums + Tsugaru Tataki percussive slaps!
    for b in range(52, 60):
        mx.add_mono(synth_tsugaru_tataki(64.0 if b % 2 == 0 else 67.0, dur_sec=0.38, vel=0.88, seed=b * 17), b * 4.0 * mx.beat_sec, pan=0.22, gain=0.32, reverb=0.18)
        mx.add_mono(synth_tsugaru_tataki(71.0, dur_sec=0.32, vel=0.82, seed=b * 29), (b * 4.0 + 2.5) * mx.beat_sec, pan=0.26, gain=0.26, reverb=0.18)
    # Full Funk Finale (60..87): Shamisen + Tenor Sax + Ryuteki fireworks!
    play_st(60, SHAM, sham_funk, 1.04)
    play_st(60, TENOR, sax_funk, 0.94)
    play_st(68, SHAM, sham_funk, 1.04)
    play_st(76, TENOR, sax_funk, 1.02)
    play_st(76, SHAM, sham_funk, 0.98)
    play_st(84, SHAM, [t for t in sham_funk if t[0] < 4], 1.04)
    for bi, (bo, midi_n) in enumerate([(0, 76.0), (1, 79.0), (2, 81.0), (3, 83.0)]):
        mx.add_mono(synth_ryuteki(midi_n, dur_sec=0.55, vel=0.78, glide_from=-1.0, seed=840 + bi), (84 + bo) * 4.0 * mx.beat_sec, pan=-0.28, gain=0.24, reverb=0.30, delay=0.12)

    audio = mx.mixdown(
        rt60=1.45, predelay_ms=12.0, reverb_brightness=0.62, reverb_return=0.54,
        delay_beats=0.5, delay_feedback=0.24, delay_lp_hz=3600.0, delay_return=0.28,
        chorus_rate=0.52, chorus_depth_ms=3.4, chorus_return=0.38,
        warmth=0.28, width=1.18, low_shelf_db=2.6, mid_dip_db=-1.0, high_shelf_db=1.0,
        target_rms_db=-12.8, seed=8104,
    )
    out = OUT_DIR / "04_yakuza_backalley_funk.mp3"
    m = export_audio(audio, out, title="Yakuza Back-Alley Funk (Tokyo Parlor Groove)", artist="The Last Noobian OST")
    return {
        "id": "04", "key": "pr_funk", "category": "TOKYO PARLOR FUNK",
        "filename": out.name, "title": "Yakuza Back-Alley Funk", "jp": "裏路地ファンク · 粋な勝負",
        "usage": "Kamurocho Showa-funk parlor groove — cocky, bouncy, ultra-catchy high-energy banter",
        "bpm": "116 BPM (Funk 16ths)", "musical_key": "E Minor Dorian",
        "style": "Slap Bass, Clavinet, Fender Rhodes, Jazz Kit & Tambourine, Tenor Sax, Brass Stabs, Tsugaru Shamisen, Shime-daiko, Ryūteki & Hyōshigi",
        "loop": True, "duration_sec": m["duration_sec"],
        "duration_fmt": f"{int(m['duration_sec']//60)}:{int(m['duration_sec']%60):02d}",
        "size_mb": round(out.stat().st_size / 1048576, 2), "status": "ready",
    }


# =============================================================================
# TRACK 05: KEGARE CANDLE & DICE (Buckshot Roulette × Japanese Horror Pulse, 118 BPM)
# =============================================================================
def compose_kegare_candle_dice(bank: RolandBank) -> dict:
    bpm = 118.0
    total_bars = 88  # 88 * 4 * (60/118) = 178.98s (2m 59s)
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=7.5, seed=8105)

    # Dark subterranean analog sub-drone bed
    mx.add_stereo(synth_horror_sub(mx.loop_sec, root_hz=34.65, gain=0.14, seed=815), 0.0, reverb=0.22)

    SUB_BASS = VoiceProfile(
        prog=38, gain=0.66, pan=0.0, attack=0.008, decay=0.35, sustain=0.55, release=0.16,
        lp_hz=680.0, reverb_send=0.10,
    )
    HARPSI = VoiceProfile(
        prog=6, gain=0.40, pan=-0.26, attack=0.003, decay=0.42, sustain=0.12, release=0.20,
        lp_hz=5200.0, stereo_detune=6.0, reverb_send=0.38, delay_send=0.26,
    )
    DARK_PN = VoiceProfile(
        prog=0, gain=0.42, pan=0.24, attack=0.006, decay=1.20, sustain=0.25, release=0.55,
        lp_hz=2800.0, stereo_detune=5.5, reverb_send=0.46, delay_send=0.22,
    )
    KIT808 = VoiceProfile(
        prog=25, is_drum=True, gain=0.64, pan=0.0, attack=0.002, decay=0.26, sustain=0.30, release=0.14,
        lp_hz=9500.0, reverb_send=0.22,
    )

    # Sinister C# Phrygian / Diminished Roulette loop (C#m -> D -> A -> G#7)
    roots = [37, 37, 38, 38, 33, 33, 32, 32]
    arps = [
        [49, 52, 56, 61, 56, 52, 50, 52],  # C#m (with flat-2 D tension)
        [49, 52, 56, 61, 62, 61, 56, 52],
        [50, 54, 57, 62, 57, 54, 50, 54],  # D major (Phrygian shadow!)
        [50, 54, 57, 61, 57, 54, 52, 50],
        [45, 49, 52, 57, 56, 52, 49, 45],  # A
        [45, 49, 52, 56, 52, 49, 48, 49],
        [44, 48, 51, 56, 55, 51, 48, 44],  # G#7
        [44, 48, 52, 56, 55, 51, 48, 44],
    ]

    for bar in range(total_bars):
        idx = bar % 8
        root = roots[idx]
        arp = arps[idx]
        # Escalating tension waves: Minimalist intro (0..15) -> Pulse (16..47) -> Ghost break (48..63) -> Dread Climax (64..87)
        phase = 0 if bar < 16 else (1 if bar < 48 else (2 if bar < 64 else 3))

        # Hypnotic Buckshot-style pulsing bass!
        if phase == 0:
            mx.play(bank, SUB_BASS, bar * 4.0, root, 1.5, vel=0.72, human_ms=3.0)
        elif phase == 2:
            mx.play(bank, SUB_BASS, bar * 4.0, root, 3.2, vel=0.68, human_ms=3.0)
        else:
            for step in range(8):
                v = 0.84 if step in (0, 3, 6) else 0.56
                mx.play(bank, SUB_BASS, bar * 4.0 + step * 0.5, root if step != 7 else root + 12, 0.36, vel=v, human_ms=3.0)

        # Clockwork Industrial 808 + Cavernous O-daiko & Otsuzumi
        if phase >= 1:
            # Cold mechanical rim-clock tick on every 8th
            for step in range(8):
                tv = 0.42 if step % 2 == 0 else 0.24
                mx.play(bank, KIT808, bar * 4.0 + step * 0.5, 42, 0.08, vel=tv, human_ms=2.0, pan_override=0.26 if step % 2 == 0 else -0.26)
            if phase != 2:
                mx.play(bank, KIT808, bar * 4.0 + 0.0, 36, 0.38, vel=0.84, human_ms=2.0)
                mx.play(bank, KIT808, bar * 4.0 + 1.5, 36, 0.32, vel=0.68, human_ms=2.0)
                mx.play(bank, KIT808, bar * 4.0 + 2.0, 37, 0.16, vel=0.66, human_ms=2.0, pan_override=-0.12)
                if phase == 3:
                    mx.play(bank, KIT808, bar * 4.0 + 3.0, 38, 0.24, vel=0.74, human_ms=2.0, pan_override=0.10)
                    mx.add_mono(synth_shime_daiko(rim=True, vel=0.80, seed=bar * 19), (bar * 4.0 + 3.5) * mx.beat_sec, pan=-0.34, gain=0.28, reverb=0.26)
            if bar % 2 == 0:
                mx.add_mono(synth_odaiko(freq_hz=55.0, vel=0.88, dur_sec=1.4, seed=bar * 7), bar * 4.0 * mx.beat_sec, pan=0.0, gain=0.44 if phase != 2 else 0.28, reverb=0.42)
            if bar % 2 == 1 and phase != 2:
                mx.add_mono(synth_otsuzumi(vel=0.84, seed=bar * 11), (bar * 4.0 + 2.0) * mx.beat_sec, pan=0.34, gain=0.32, reverb=0.34)
        else:
            # Intro: tense metronomic Hyoshigi & Orin tick!
            mx.add_mono(synth_hyoshigi(pitch_scale=0.94, vel=0.62, seed=bar * 7), (bar * 4.0 + 2.0) * mx.beat_sec, pan=0.32, gain=0.18, reverb=0.38)
            if bar % 2 == 0:
                mx.add_mono(synth_odaiko(freq_hz=55.0, vel=0.72, dur_sec=1.4, seed=bar * 5), bar * 4.0 * mx.beat_sec, pan=0.0, gain=0.30, reverb=0.45)

        # Haunting Harpsichord & Detuned Dark Piano ostinato
        if phase in (0, 1, 3):
            for k, n in enumerate(arp):
                if phase == 0 and k % 2 == 1:
                    continue
                mx.play(bank, HARPSI, bar * 4.0 + k * 0.5, n, 0.44, vel=0.56 if k % 2 == 0 else 0.42, human_ms=5.0)
        if bar % 2 == 0:
            # Deep chilling piano bell-cluster chords
            mx.play_chord(bank, DARK_PN, bar * 4.0, [arp[0] + 12, arp[1] + 12, arp[2] + 12], 3.4, vel=0.58, strum_ms=34.0)

        # Japanese Kaidan Horror Accents: Biwa Sawari fret buzz, Sho clusters, Orin & Nohkan!
        if bar % 4 == 0:
            biwa_n = root + 12
            mx.add_mono(synth_biwa_sawari(biwa_n, dur_sec=2.4, vel=0.86, sawari_amt=0.72, seed=bar * 13), bar * 4.0 * mx.beat_sec, pan=-0.36, gain=0.44, reverb=0.42, delay=0.22)
        if bar % 8 == 0:
            # Eerie Sho cluster floating like candlelight smoke
            sho_chord = [61, 62, 68, 73, 75] if idx < 4 else [60, 61, 68, 71, 75]
            mx.add_stereo(synth_sho_aitake(sho_chord, dur_sec=7.2, attack=1.6, release=1.8, gain=0.15, brightness=0.58, seed=bar * 17), bar * 4.0 * mx.beat_sec, reverb=0.52)
            mx.add_stereo(synth_orin_bowl(freq_hz=554.37, dur_sec=5.5, vel=0.68), bar * 4.0 * mx.beat_sec, gain=0.20, reverb=0.55)
        if (phase in (2, 3)) and bar % 4 == 2:
            noh_n = 85.0 if idx < 4 else 86.0
            mx.add_mono(synth_nohkan_hishigi(noh_n, dur_sec=1.4, vel=0.74, shriek=(phase == 3 and bar % 8 == 6), seed=bar * 29), (bar * 4.0 + 1.0) * mx.beat_sec, pan=0.38, gain=0.24, reverb=0.50, delay=0.24)
        if bar % 8 == 7 and phase >= 1:
            # Tense 4-hit Hyoshigi countdown into next cycle
            for k in range(4):
                mx.add_mono(synth_hyoshigi(pitch_scale=0.96 + 0.04 * k, vel=0.68 + 0.08 * k, seed=bar * 53 + k), (bar * 4.0 + 2.0 + k * 0.5) * mx.beat_sec, pan=0.36, gain=0.24, reverb=0.32)

    audio = mx.mixdown(
        rt60=2.65, predelay_ms=22.0, reverb_brightness=0.46, reverb_return=0.76,
        delay_beats=0.75, delay_feedback=0.38, delay_lp_hz=2500.0, delay_return=0.44,
        chorus_rate=0.32, chorus_depth_ms=5.0, chorus_return=0.42,
        warmth=0.30, width=1.22, low_shelf_db=2.8, mid_dip_db=-1.6, high_shelf_db=0.6,
        target_rms_db=-13.4, seed=8105,
    )
    out = OUT_DIR / "05_kegare_candle_and_dice.mp3"
    m = export_audio(audio, out, title="Kegare Roulette — Candle & Dice (Dark Industrial Kaidan)", artist="The Last Noobian OST")
    return {
        "id": "05", "key": "pr_horror_roulette", "category": "DARK ROULETTE PULSE",
        "filename": out.name, "title": "Kegare Roulette — Candle & Dice", "jp": "穢れ博打 · 蝋燭と賽",
        "usage": "Buckshot Roulette × Japanese horror minimalist pulse — tense, sinister Russian-roulette dread",
        "bpm": "118 BPM", "musical_key": "C# Phrygian",
        "style": "Analog Sub-Bass, TR-808 Clockwork Kit, Harpsichord, Detuned Dark Piano, Biwa Sawari, Shō Aitake, Ō-daiko, Ōtsuzumi, Nohkan, Hyōshigi & Orin",
        "loop": True, "duration_sec": m["duration_sec"],
        "duration_fmt": f"{int(m['duration_sec']//60)}:{int(m['duration_sec']%60):02d}",
        "size_mb": round(out.stat().st_size / 1048576, 2), "status": "ready",
    }


def main():
    t0 = time.perf_counter()
    bank = RolandBank()
    metas = []
    for name, fn in [
        ("Track 03: Velvet Kitsune Lounge", compose_velvet_kitsune_lounge),
        ("Track 04: Yakuza Back-Alley Funk", compose_yakuza_backalley_funk),
        ("Track 05: Kegare Candle & Dice", compose_kegare_candle_dice),
    ]:
        print(f"[PotionPackA] Rendering {name}...")
        meta = fn(bank)
        metas.append(meta)
        print(f"  -> {meta['filename']} ({meta['duration_fmt']}, {meta['size_mb']} MB)")
    (OUT_DIR / "_pack_a.json").write_text(json.dumps(metas, indent=2), encoding="utf-8")
    print(f"[PotionPackA] Finished 3 tracks in {time.perf_counter() - t0:.1f}s")


if __name__ == "__main__":
    main()
