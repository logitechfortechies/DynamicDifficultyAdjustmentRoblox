"""
The Last Noobian — Potion Roulette ("Kegare Cup") Adaptive Minigame OST
Style: Late-Night Izakaya Jazz × Traditional Japanese Wagakki Fusion
  10: Kegare Cup — Velvet Lantern Swing (Calm / Tipsy)        — 108 BPM swing, ~3:06, Seamless Loop
  11: Spiritum Lv.9 — Crimson Roulette Showdown (Overcharged) — 142 BPM swing, ~2:42, Seamless Loop

Combines Roland Sound Canvas Jazz/Brush drums, Acoustic Upright Bass, Fender Rhodes,
Vibraphone, Jazz Guitar, Muted Trumpet & Alto Sax with authentic Japanese Wagakki
(Tsugaru Shamisen, Koto Oshide, Shakuhachi, Ryuteki, Nohkan, Kotsuzumi, Otsuzumi,
Hyoshigi, Shime-daiko, O-daiko, Mokugyo, Kagura-suzu & Orin crystal chimes).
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
OUT_DIR = ROOT / "audio" / "ost_japanese"
sys.path.insert(0, str(THIS_DIR))

from engine import RolandBank, TrackMixer, VoiceProfile, export_audio
from jp_instruments import (
    synth_hyoshigi,
    synth_kagura_suzu,
    synth_koto_oshide,
    synth_kotsuzumi,
    synth_nohkan_hishigi,
    synth_orin_bowl,
    synth_otsuzumi,
    synth_shime_daiko,
)
from jp_orchestra import (
    synth_chappa,
    synth_mokugyo,
    synth_odaiko,
    synth_ryuteki,
    synth_tsugaru_tataki,
)

# =============================================================================
# JAZZ × WAGAKKI VOICE PROFILES
# =============================================================================

UPRIGHT_BASS = VoiceProfile(
    prog=32, gain=0.72, pan=-0.04, attack=0.008, decay=0.45, sustain=0.62, release=0.22,
    lp_hz=1850.0, reverb_send=0.12,
)
UPRIGHT_BASS_HOT = VoiceProfile(
    prog=32, gain=0.78, pan=-0.03, attack=0.005, decay=0.36, sustain=0.58, release=0.16,
    lp_hz=2400.0, reverb_send=0.10,
)
RHODES = VoiceProfile(
    prog=4, gain=0.38, pan=-0.28, attack=0.010, decay=0.95, sustain=0.55, release=0.42,
    lp_hz=3900.0, tremolo_hz=4.2, tremolo_depth=0.14, stereo_detune=4.5,
    reverb_send=0.30, chorus_send=0.36,
)
RHODES_HOT = VoiceProfile(
    prog=4, gain=0.36, pan=-0.30, attack=0.006, decay=0.65, sustain=0.52, release=0.26,
    lp_hz=4600.0, tremolo_hz=5.4, tremolo_depth=0.12, stereo_detune=5.0,
    reverb_send=0.22, chorus_send=0.28,
)
VIBES = VoiceProfile(
    prog=11, gain=0.36, pan=0.34, attack=0.005, decay=1.25, sustain=0.35, release=0.65,
    lp_hz=5800.0, tremolo_hz=5.2, tremolo_depth=0.18,
    reverb_send=0.38, delay_send=0.16,
)
JAZZ_GUITAR = VoiceProfile(
    prog=26, gain=0.34, pan=-0.42, attack=0.006, decay=0.55, sustain=0.40, release=0.28,
    lp_hz=3600.0, reverb_send=0.26, chorus_send=0.18,
)
MUTED_TRUMPET = VoiceProfile(
    prog=59, gain=0.42, pan=0.26, attack=0.032, decay=0.30, sustain=0.80, release=0.22,
    lp_hz=4200.0, vibrato_hz=5.1, vibrato_cents=14.0, vibrato_delay=0.20,
    reverb_send=0.40, delay_send=0.14,
)
ALTO_SAX = VoiceProfile(
    prog=65, gain=0.42, pan=-0.26, attack=0.025, decay=0.28, sustain=0.82, release=0.20,
    lp_hz=4800.0, vibrato_hz=5.4, vibrato_cents=15.0, vibrato_delay=0.18,
    reverb_send=0.34, delay_send=0.12,
)
TRUMPET_STAB = VoiceProfile(
    prog=56, gain=0.30, pan=0.32, attack=0.014, decay=0.22, sustain=0.72, release=0.14,
    lp_hz=5200.0, reverb_send=0.28,
)
SHAKUHACHI = VoiceProfile(
    prog=77, gain=0.46, pan=-0.20, attack=0.065, decay=0.35, sustain=0.78, release=0.34,
    lp_hz=4600.0, vibrato_hz=4.8, vibrato_cents=16.0, vibrato_delay=0.24,
    reverb_send=0.44, delay_send=0.20,
)
SHAMISEN_JAZZ = VoiceProfile(
    prog=106, gain=0.52, pan=0.22, attack=0.003, decay=0.28, sustain=0.18, release=0.14,
    lp_hz=6800.0, reverb_send=0.24, delay_send=0.12,
)
KOTO_JAZZ = VoiceProfile(
    prog=107, gain=0.44, pan=-0.34, attack=0.004, decay=0.65, sustain=0.24, release=0.36,
    lp_hz=6400.0, reverb_send=0.34, delay_send=0.18,
)
BRUSH_KIT = VoiceProfile(
    prog=40, is_drum=True, gain=0.54, pan=0.08, attack=0.002, decay=0.25, sustain=0.45, release=0.18,
    lp_hz=11500.0, reverb_send=0.22,
)
JAZZ_KIT = VoiceProfile(
    prog=32, is_drum=True, gain=0.60, pan=0.06, attack=0.002, decay=0.24, sustain=0.42, release=0.16,
    lp_hz=12000.0, reverb_send=0.18,
)


def sw(bar: int, beat_in_bar: float, swing: float = 0.64) -> float:
    """Convert straight beat_in_bar into swung jazz beat position."""
    whole = math.floor(beat_in_bar)
    frac = beat_in_bar - whole
    if abs(frac - 0.5) < 0.08:
        frac = swing
    elif abs(frac - 0.25) < 0.06:
        frac = 0.28
    elif abs(frac - 0.75) < 0.06:
        frac = 0.78
    return bar * 4.0 + whole + frac


# =============================================================================
# TRACK 10: KEGARE CUP — VELVET LANTERN SWING (CALM / TIPSY) — 108 BPM, ~3:06
# =============================================================================
def compose_potion_parlor_jazz(bank: RolandBank) -> dict:
    bpm = 108.0
    total_bars = 84  # 84 * 4 * (60/108) = 186.67s (3m 07s)
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=7.0, seed=7010)
    rng = np.random.default_rng(7010)
    SW = 0.64

    # Izakaya Jazz Noir × Miyako-bushi harmony (8-bar A, 8-bar B)
    # Each entry: (chord_voicing, walking_bass_4_beats)
    prog_A = [
        ([53, 57, 60, 64], [38, 41, 45, 44]),  # Dm9       (D - F - A - Ab chrom)
        ([53, 59, 62, 64], [43, 47, 50, 48]),  # G13       (G - B - D - C)
        ([53, 57, 62, 64], [46, 45, 43, 41]),  # Bbmaj7#11 (Bb - A - G - F)
        ([55, 58, 61, 64], [45, 43, 41, 40]),  # A7b9      (A - G - F - E)
        ([53, 57, 60, 64], [38, 45, 41, 43]),  # Dm9       (D - A - F - G)
        ([55, 58, 62, 65], [39, 43, 46, 44]),  # Eb9#11    (Eb - G - Bb - Ab — In-Sen!)
        ([53, 57, 60, 62], [43, 41, 40, 39]),  # Gm7/D->   (G - F - E - Eb)
        ([55, 58, 61, 65], [45, 49, 43, 40]),  # A7#5b9    (A - C# - G - E -> D)
    ]
    prog_B = [
        ([53, 58, 62, 65], [43, 46, 50, 49]),  # Gm9       (G - Bb - D - Db)
        ([55, 58, 62, 64], [48, 46, 43, 41]),  # C13       (C - Bb - G - F)
        ([52, 57, 60, 64], [41, 45, 48, 47]),  # Fmaj9     (F - A - C - B)
        ([55, 58, 62, 64], [40, 43, 46, 44]),  # Em7b5     (E - G - Bb - Ab)
        ([53, 58, 62, 65], [43, 50, 46, 45]),  # Gm9       (G - D - Bb - A)
        ([55, 58, 61, 64], [45, 43, 41, 40]),  # A7b9      (A - G - F - E)
        ([53, 57, 62, 64], [46, 43, 45, 46]),  # Bbmaj7#11 (Bb - G - A - Bb)
        ([55, 58, 61, 65], [45, 40, 43, 45]),  # A7b9      (A - E - G - A -> D)
    ]

    # Section layout (84 bars = 4 intro + 16 A1 + 16 A2 + 16 B + 16 A3 + 16 A4)
    def chord_for(bar: int):
        if bar < 4:
            # 4-bar vamp intro on Dm9 - A7b9
            return prog_A[0] if bar % 2 == 0 else prog_A[3]
        b = bar - 4
        sec = b // 16
        idx = b % 8
        if sec == 2:  # Bars 36..51: Bridge B
            return prog_B[idx]
        return prog_A[idx]

    # 1. WALKING ACOUSTIC UPRIGHT BASS + BRUSH JAZZ DRUMS + WAGAKKI PERCUSSION
    for bar in range(total_bars):
        voicing, bass_walk = chord_for(bar)
        energy = (
            0.55 if bar < 4 else
            0.72 if bar < 20 else
            0.88 if bar < 36 else
            0.92 if bar < 52 else
            0.96 if bar < 68 else
            0.84
        )

        # Walking bass (beats 0, 1, 2, 3 + occasional swung ghost pickup)
        for bt in range(4):
            n = bass_walk[bt]
            v = (0.76 if bt in (0, 2) else 0.66) * (0.82 + 0.18 * energy)
            mx.play(bank, UPRIGHT_BASS, bar * 4.0 + bt, n, 0.90, vel=v, human_ms=9.0)
            if bt == 3 and bar >= 4 and (bar % 2 == 1):
                # Swung ghost skip right before bar 1
                next_root = chord_for((bar + 1) % total_bars)[1][0]
                approach = next_root - 1 if (bar % 4 == 1) else next_root + 1
                mx.play(bank, UPRIGHT_BASS, sw(bar, 3.5, SW), approach, 0.34, vel=0.44 * energy, human_ms=8.0)

        # Brush Jazz Kit (Ride cymbal swing, brush swirl/tap on 2 & 4, light feather kick)
        for bt in range(4):
            # Ride cymbal (51) on every beat, plus swung "a" of 2 and 4
            ride_v = (0.48 if bt in (0, 2) else 0.56) * energy
            mx.play(bank, BRUSH_KIT, bar * 4.0 + bt, 51, 0.65, vel=ride_v, human_ms=7.0, pan_override=0.24)
            if bt in (1, 3):
                mx.play(bank, BRUSH_KIT, sw(bar, bt + 0.5, SW), 51, 0.35, vel=0.38 * energy, human_ms=7.0, pan_override=0.24)
                # Brush tap (38) + hi-hat foot chick (44) on 2 & 4
                mx.play(bank, BRUSH_KIT, bar * 4.0 + bt, 44, 0.18, vel=0.40 * energy, human_ms=6.0, pan_override=-0.18)
                mx.play(bank, BRUSH_KIT, bar * 4.0 + bt, 38, 0.35, vel=0.46 * energy, human_ms=8.0, pan_override=-0.06)
            if bt == 0:
                # Feather jazz kick (36) + soft brush swirl (40)
                mx.play(bank, BRUSH_KIT, bar * 4.0, 36, 0.35, vel=0.42 * energy, human_ms=7.0, pan_override=0.0)
                if bar % 2 == 0:
                    mx.play(bank, BRUSH_KIT, bar * 4.0 + 0.02, 40, 1.2, vel=0.30 * energy, human_ms=6.0, pan_override=-0.10)
            if bt == 2 and bar >= 12 and (bar % 2 == 0):
                # Syncopated rimshot cross-stick (37)
                mx.play(bank, BRUSH_KIT, sw(bar, 2.5, SW), 37, 0.18, vel=0.36 * energy, human_ms=7.0, pan_override=-0.12)

        # Japanese Shrine Parlor Percussion: Kotsuzumi ("pon!"), Mokugyo woodblock, Hyoshigi & Kagura-suzu
        if bar >= 4:
            # Playful Kotsuzumi squeeze on beat 3.64 every 2nd bar
            if bar % 2 == 0:
                t_sec = sw(bar, 3.5, SW) * mx.beat_sec
                mx.add_mono(synth_kotsuzumi(195.0, bend_ratio=1.30, vel=0.78, seed=bar * 13), t_sec, pan=-0.34, gain=0.34 * energy, reverb=0.28)
            else:
                t_sec = sw(bar, 1.5, SW) * mx.beat_sec
                mx.add_mono(synth_kotsuzumi(218.0, bend_ratio=1.24, vel=0.72, seed=bar * 17), t_sec, pan=-0.34, gain=0.26 * energy, reverb=0.28)
            # Crisp Mokugyo / Hyoshigi snap on section turnarounds (every 4 bars)
            if bar % 4 == 3:
                for k, boff in enumerate([2.5, 3.0, 3.5]):
                    t_h = sw(bar, boff, SW) * mx.beat_sec
                    mx.add_mono(synth_hyoshigi(pitch_scale=1.04 + 0.02 * k, vel=0.72 + 0.08 * k, seed=bar * 31 + k), t_h, pan=0.42, gain=0.22 * energy, reverb=0.24)
            # Subtle Mokugyo pocket tick during Section D (bars 52..67)
            if 52 <= bar < 68:
                for boff in (0.5, 2.5):
                    t_m = sw(bar, boff, SW) * mx.beat_sec
                    mx.add_mono(synth_mokugyo(freq_hz=440.0 if boff < 1 else 520.0, vel=0.68, seed=bar * 19 + int(boff * 10)), t_m, pan=0.36, gain=0.20, reverb=0.20)
            # Crystal elixir glass-chime (Orin & Kagura-suzu) at the start of every 8-bar phrase!
            if (bar - 4) % 8 == 0:
                t_c = bar * 4.0 * mx.beat_sec
                mx.add_stereo(synth_kagura_suzu(dur_sec=0.95, shakes=3, vel=0.62, seed=bar * 7), t_c, gain=0.22, reverb=0.48, delay=0.18)
                mx.add_stereo(synth_orin_bowl(freq_hz=1174.66 if bar % 16 == 4 else 880.0, dur_sec=3.2, vel=0.64), t_c, gain=0.18, reverb=0.52)

        # 2. SMOKY FENDER RHODES COMPING (Swung syncopated jazz voicings)
        comp_pats = [
            [(0.0, 1.4, 0.56), (2.5, 1.3, 0.50)],
            [(0.5, 1.2, 0.52), (2.0, 0.85, 0.46), (3.5, 0.6, 0.48)],
            [(0.0, 1.8, 0.54), (2.5, 1.2, 0.52)],
            [(1.0, 1.1, 0.50), (3.5, 0.7, 0.54)],
        ]
        pat = comp_pats[bar % len(comp_pats)]
        for boff, dur, v in pat:
            mx.play_chord(bank, RHODES, sw(bar, boff, SW), voicing, dur, vel=v * (0.78 + 0.22 * energy), strum_ms=22.0)

        # 3. SPARKLING VIBRAPHONE & KOTO COMPING COLORS
        if bar >= 4 and (bar % 2 == 0):
            # Vibraphone shimmering 2-note or 3-note bell chime
            v_notes = [voicing[1] + 12, voicing[3] + 12]
            mx.play_chord(bank, VIBES, sw(bar, 1.5, SW), v_notes, 1.4, vel=0.42 * energy, strum_ms=28.0)
        if bar % 4 == 0 and bar >= 4:
            # Koto pentatonic harp sweep (D - Eb/F - G - A - C - D)
            koto_scale = [62, 65, 67, 69, 72, 74] if not (36 <= bar < 52) else [62, 65, 67, 70, 72, 74]
            for ki, kn in enumerate(koto_scale):
                mx.play(bank, KOTO_JAZZ, bar * 4.0 + 3.0 + ki * 0.14, kn, 1.1, vel=0.38 + 0.04 * ki, human_ms=5.0)
        if bar % 4 == 2 and bar >= 8:
            # Koto Oshide bent grace note (authentic left-hand press!)
            t_ko = sw(bar, 2.5, SW) * mx.beat_sec
            mx.add_mono(synth_koto_oshide(74.0, bend_semitones=1.0, dur_sec=1.6, vel=0.72), t_ko, pan=-0.38, gain=0.26, reverb=0.36, delay=0.14)

    # 4. MELODIC SOLOS & CALL-AND-RESPONSE PHRASES
    # Helper to play swung melodic phrases: list of (bar_off, beat_in_bar, midi, dur, vel)
    def play_phrase(start_bar: int, profile: VoiceProfile, notes: list[tuple[int, float, int, float, float]], gain_scale: float = 1.0):
        for bo, bt, midi, dur, vel in notes:
            mx.play(bank, profile, sw(start_bar + bo, bt, SW), midi, dur, vel=vel * gain_scale, human_ms=10.0)

    # Motif A: Sly Shakuhachi nocturnal theme (8 bars)
    shak_theme_A = [
        (0, 0.5, 74, 0.9, 0.72), (0, 1.5, 72, 0.5, 0.66), (0, 2.0, 69, 1.4, 0.74),
        (1, 0.5, 67, 0.6, 0.65), (1, 1.5, 69, 0.9, 0.70), (1, 2.5, 71, 1.2, 0.72),
        (2, 0.0, 74, 1.4, 0.76), (2, 1.5, 76, 0.6, 0.68), (2, 2.5, 74, 1.0, 0.70), (2, 3.5, 72, 0.5, 0.64),
        (3, 0.0, 69, 1.8, 0.74), (3, 2.5, 67, 0.6, 0.62), (3, 3.5, 69, 0.5, 0.66),
        (4, 0.0, 74, 0.9, 0.76), (4, 1.0, 77, 0.9, 0.78), (4, 2.0, 76, 0.9, 0.74), (4, 3.0, 74, 0.8, 0.70),
        (5, 0.5, 75, 1.2, 0.76), (5, 2.0, 74, 0.9, 0.72), (5, 3.0, 70, 0.8, 0.68),  # Eb In-Sen inflection!
        (6, 0.0, 69, 1.2, 0.72), (6, 1.5, 67, 0.9, 0.68), (6, 2.5, 65, 1.1, 0.66),
        (7, 0.5, 64, 1.0, 0.70), (7, 1.5, 67, 0.8, 0.72), (7, 2.5, 69, 1.4, 0.74),
    ]
    # Motif A-reply: Cheeky Shamisen jazz-swing riff (8 bars)
    sham_riff_A = [
        (0, 0.0, 62, 0.45, 0.78), (0, 0.5, 65, 0.40, 0.70), (0, 1.0, 69, 0.45, 0.80), (0, 1.5, 72, 0.40, 0.74), (0, 2.5, 74, 0.80, 0.82), (0, 3.5, 72, 0.40, 0.70),
        (1, 0.0, 71, 0.50, 0.76), (1, 1.0, 67, 0.45, 0.72), (1, 1.5, 69, 0.40, 0.70), (1, 2.5, 74, 0.75, 0.80),
        (2, 0.0, 76, 0.45, 0.82), (2, 0.5, 74, 0.40, 0.74), (2, 1.0, 72, 0.45, 0.72), (2, 2.0, 69, 0.55, 0.78), (2, 3.0, 65, 0.50, 0.70),
        (3, 0.0, 64, 0.45, 0.74), (3, 0.5, 67, 0.40, 0.72), (3, 1.0, 69, 0.45, 0.78), (3, 1.5, 70, 0.45, 0.76), (3, 2.5, 73, 0.80, 0.82),
        (4, 0.0, 74, 0.45, 0.84), (4, 0.5, 72, 0.40, 0.74), (4, 1.0, 69, 0.45, 0.78), (4, 2.0, 67, 0.45, 0.74), (4, 2.5, 69, 0.45, 0.76), (4, 3.5, 72, 0.40, 0.72),
        (5, 0.0, 75, 0.55, 0.84), (5, 1.0, 74, 0.45, 0.76), (5, 1.5, 70, 0.40, 0.72), (5, 2.5, 67, 0.65, 0.76),
        (6, 0.0, 65, 0.45, 0.74), (6, 0.5, 67, 0.40, 0.72), (6, 1.0, 69, 0.45, 0.78), (6, 1.5, 72, 0.40, 0.74), (6, 2.5, 74, 0.65, 0.82),
        (7, 0.0, 73, 0.45, 0.80), (7, 0.5, 70, 0.40, 0.74), (7, 1.0, 69, 0.45, 0.78), (7, 2.0, 64, 0.45, 0.74), (7, 3.0, 69, 0.55, 0.80),
    ]

    # Motif B: Smoky Muted Trumpet bridge solo (8 bars)
    trumpet_B = [
        (0, 0.5, 70, 1.1, 0.74), (0, 2.0, 74, 0.9, 0.76), (0, 3.5, 77, 0.6, 0.72),
        (1, 0.0, 76, 1.4, 0.78), (1, 2.0, 74, 0.7, 0.70), (1, 3.0, 72, 0.8, 0.72),
        (2, 0.0, 69, 1.8, 0.76), (2, 2.5, 72, 0.6, 0.68), (2, 3.5, 74, 0.6, 0.72),
        (3, 0.0, 76, 1.2, 0.78), (3, 1.5, 74, 0.7, 0.72), (3, 2.5, 70, 1.2, 0.74),
        (4, 0.5, 70, 0.8, 0.72), (4, 1.5, 72, 0.7, 0.74), (4, 2.5, 74, 1.1, 0.78),
        (5, 0.0, 73, 1.3, 0.78), (5, 1.5, 70, 0.7, 0.72), (5, 2.5, 69, 1.2, 0.74),
        (6, 0.5, 74, 1.0, 0.76), (6, 2.0, 76, 0.9, 0.78), (6, 3.0, 77, 0.8, 0.76),
        (7, 0.0, 76, 1.2, 0.80), (7, 1.5, 73, 0.8, 0.76), (7, 2.5, 69, 1.3, 0.74),
    ]

    # Motif D: Trickster Jazz Guitar + Vibraphone + Shamisen unison swing (8 bars)
    trickster_D = [
        (0, 0.0, 69, 0.45, 0.74), (0, 0.5, 72, 0.45, 0.72), (0, 1.5, 74, 0.80, 0.80), (0, 3.0, 76, 0.45, 0.74), (0, 3.5, 74, 0.45, 0.70),
        (1, 0.0, 71, 0.95, 0.76), (1, 1.5, 69, 0.45, 0.70), (1, 2.0, 67, 0.95, 0.74), (1, 3.5, 69, 0.45, 0.72),
        (2, 0.0, 74, 0.45, 0.78), (2, 0.5, 76, 0.45, 0.76), (2, 1.0, 77, 0.80, 0.82), (2, 2.5, 76, 0.60, 0.76), (2, 3.5, 74, 0.45, 0.72),
        (3, 0.0, 73, 1.10, 0.80), (3, 1.5, 70, 0.55, 0.74), (3, 2.5, 69, 0.95, 0.76),
        (4, 0.0, 74, 0.45, 0.80), (4, 0.5, 72, 0.45, 0.74), (4, 1.0, 69, 0.45, 0.76), (4, 1.5, 65, 0.45, 0.72), (4, 2.5, 69, 0.90, 0.78),
        (5, 0.0, 75, 0.95, 0.82), (5, 1.5, 74, 0.45, 0.76), (5, 2.0, 70, 0.85, 0.74), (5, 3.5, 67, 0.45, 0.70),
        (6, 0.0, 69, 0.50, 0.74), (6, 0.5, 72, 0.45, 0.74), (6, 1.5, 74, 0.70, 0.80), (6, 2.5, 77, 0.85, 0.84),
        (7, 0.0, 76, 0.50, 0.80), (7, 0.5, 73, 0.45, 0.76), (7, 1.0, 70, 0.45, 0.74), (7, 1.5, 69, 0.45, 0.76), (7, 2.5, 64, 0.90, 0.74),
    ]

    # Arrange sections cleanly across all 84 bars!
    # Bars 4..19 (Section A1 — Calm Velvet Intro): Shakuhachi lead + gentle Shamisen echo
    play_phrase(4, SHAKUHACHI, shak_theme_A, 0.95)
    play_phrase(12, SHAMISEN_JAZZ, sham_riff_A, 0.85)
    # Add crisp Tsugaru bachi accents on bars 12..19
    for b in range(12, 20, 2):
        mx.add_mono(synth_tsugaru_tataki(62.0, dur_sec=0.42, vel=0.80, seed=b * 11), sw(b, 0.0, SW) * mx.beat_sec, pan=0.26, gain=0.26, reverb=0.20)

    # Bars 20..35 (Section A2 — Sly Parlor Mind-Game): Shamisen + Shakuhachi call-and-response + Jazz Guitar
    play_phrase(20, SHAMISEN_JAZZ, sham_riff_A, 1.00)
    play_phrase(20, JAZZ_GUITAR, [(bo, bt, m - 12, d, v * 0.70) for bo, bt, m, d, v in shak_theme_A[::2]], 0.90)
    play_phrase(28, SHAKUHACHI, shak_theme_A, 1.02)
    play_phrase(28, VIBES, [(bo, bt, m, d * 0.9, v * 0.65) for bo, bt, m, d, v in sham_riff_A[::3]], 0.90)

    # Bars 36..51 (Section B — Tipsy Midnight Jazz Bridge): Muted Trumpet + Ryuteki counter-melody!
    play_phrase(36, MUTED_TRUMPET, trumpet_B, 0.98)
    play_phrase(44, MUTED_TRUMPET, trumpet_B, 1.02)
    # Expressive Ryuteki dragon-flute flourishes answering the trumpet at bars 44..51
    for bi, (bo, bt, midi_n, dur) in enumerate([
        (0, 2.5, 77.0, 0.75), (2, 1.5, 79.0, 0.85), (4, 0.5, 81.0, 0.90),
        (5, 2.5, 80.0, 0.75), (6, 2.0, 82.0, 0.95), (7, 2.0, 81.0, 1.05),
    ]):
        t_r = sw(44 + bo, bt, SW) * mx.beat_sec
        mx.add_mono(synth_ryuteki(midi_n, dur_sec=dur, vel=0.72, glide_from=-1.0, seed=440 + bi), t_r, pan=-0.30, gain=0.24, reverb=0.42, delay=0.16)

    # Bars 52..67 (Section C — Trickster Talisman Card Trade): Shamisen + Jazz Guitar + Vibes unison!
    play_phrase(52, SHAMISEN_JAZZ, trickster_D, 1.02)
    play_phrase(52, JAZZ_GUITAR, [(bo, bt, m - 12, d, v) for bo, bt, m, d, v in trickster_D], 0.86)
    play_phrase(60, VIBES, trickster_D, 0.96)
    play_phrase(60, SHAMISEN_JAZZ, sham_riff_A, 0.98)
    for b in range(52, 68, 2):
        mx.add_mono(synth_tsugaru_tataki(62.0 if b % 4 == 0 else 57.0, dur_sec=0.45, vel=0.84, seed=b * 29), sw(b, 0.0, SW) * mx.beat_sec, pan=0.24, gain=0.28, reverb=0.22)

    # Bars 68..83 (Section D — Velvet Grand Finale & Silky Turnaround): Muted Trumpet + Shakuhachi + Shamisen
    play_phrase(68, SHAKUHACHI, shak_theme_A, 0.96)
    play_phrase(68, MUTED_TRUMPET, [(bo, bt, m - 12 if m > 74 else m, d, v * 0.78) for bo, bt, m, d, v in trumpet_B], 0.84)
    play_phrase(76, SHAMISEN_JAZZ, sham_riff_A, 0.90)
    play_phrase(76, VIBES, shak_theme_A, 0.82)

    audio = mx.mixdown(
        rt60=1.85,              # Intimate candlelit wooden Tokyo izakaya/shrine parlor room!
        predelay_ms=16.0,
        reverb_brightness=0.58,
        reverb_return=0.68,
        delay_beats=0.75,
        delay_feedback=0.30,
        delay_lp_hz=3200.0,
        delay_return=0.36,
        chorus_rate=0.45,
        chorus_depth_ms=4.0,
        chorus_return=0.48,
        warmth=0.26,
        width=1.18,
        low_shelf_db=2.0,
        mid_dip_db=-1.2,
        high_shelf_db=0.8,
        target_rms_db=-13.8,
        seed=7010,
    )
    out_path = OUT_DIR / "10_pr_kegare_parlor_jazz.mp3"
    meta = export_audio(
        audio,
        out_path,
        title="Kegare Cup — Velvet Lantern Swing (Potion Roulette Calm/Tipsy)",
        artist="The Last Noobian OST",
    )
    meta.update({
        "id": "10_pr_kegare_parlor_jazz",
        "slot": "potion_parlor",
        "bpm": bpm,
        "key": "D Dorian / Miyako-bushi Jazz Noir",
        "loop": True,
        "mood": "Sly candlelit Japanese shrine-bar jazz swing (Calm / Tipsy)",
        "instruments": "Upright Bass, Brushed Jazz Kit, Fender Rhodes, Vibraphone, Jazz Guitar, Muted Trumpet, Shakuhachi, Tsugaru Shamisen, Koto Oshide, Ryuteki, Kotsuzumi, Hyoshigi, Kagura-suzu & Orin",
    })
    return meta


# =============================================================================
# TRACK 11: SPIRITUM LV.9 — CRIMSON ROULETTE SHOWDOWN (OVERCHARGED) — 142 BPM, ~2:42
# =============================================================================
def compose_potion_overcharged_jazz(bank: RolandBank) -> dict:
    bpm = 142.0
    total_bars = 96  # 96 * 4 * (60/142) = 162.25s (2m 42s)
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=6.0, seed=7011)
    SW = 0.60

    # High-stakes Tokyo Acid-Jazz × Phrygian-Miyako progression
    prog_A = [
        ([53, 57, 60, 64], [38, 45, 41, 43]),  # Dm9
        ([55, 58, 63, 67], [39, 43, 46, 44]),  # Eb7#11 (Miyako flat-2 bite!)
        ([53, 57, 60, 64], [38, 41, 45, 48]),  # Dm9
        ([55, 58, 61, 65], [45, 43, 41, 40]),  # A7alt
        ([53, 57, 60, 64], [38, 45, 50, 48]),  # Dm9
        ([53, 58, 62, 65], [43, 46, 50, 49]),  # Gm9
        ([55, 58, 62, 64], [40, 43, 46, 44]),  # Em7b5
        ([55, 58, 61, 65], [45, 49, 43, 40]),  # A7b9#5
    ]
    prog_B = [
        ([53, 58, 62, 65], [43, 46, 50, 48]),  # Gm9
        ([55, 58, 62, 64], [48, 46, 43, 41]),  # C13
        ([53, 57, 62, 64], [46, 45, 43, 41]),  # Bbmaj7#11
        ([55, 58, 61, 64], [45, 43, 41, 40]),  # A7b9
        ([54, 57, 60, 63], [42, 45, 48, 46]),  # F#dim7 (ascending tension!)
        ([53, 58, 62, 65], [43, 46, 50, 47]),  # Gm9
        ([56, 59, 62, 65], [44, 47, 50, 48]),  # G#dim7
        ([55, 58, 61, 65], [45, 40, 43, 45]),  # A7alt -> DROP!
    ]

    def chord_for(bar: int):
        if 52 <= bar < 68:
            # Breakdown: bars 52..67 alternate Dm9 - Eb7#11 -> chromatic climb prog_B[4..7]
            if bar < 60:
                return prog_A[0] if bar % 2 == 0 else prog_A[1]
            return prog_B[(bar - 60) % 8]
        if 36 <= bar < 52:
            return prog_B[(bar - 36) % 8]
        return prog_A[bar % 8]

    # 1. RACING WALKING BASS + JAZZ DRUMS + SHIME-DAIKO + O-DAIKO + HYOSHIGI
    for bar in range(total_bars):
        voicing, bass_walk = chord_for(bar)
        is_break = 52 <= bar < 68
        is_finale = bar >= 68
        energy = (
            0.78 if bar < 8 else
            0.94 if bar < 36 else
            0.96 if bar < 52 else
            (0.60 + 0.35 * ((bar - 52) / 16.0)) if is_break else
            1.00
        )

        # Walking / driving upright bass
        if is_break and bar < 60:
            # Half-time suspenseful bass throb during Spiritum breakdown!
            mx.play(bank, UPRIGHT_BASS_HOT, bar * 4.0, bass_walk[0], 1.7, vel=0.84, human_ms=5.0)
            mx.play(bank, UPRIGHT_BASS_HOT, sw(bar, 2.5, SW), bass_walk[2], 1.2, vel=0.72, human_ms=5.0)
        else:
            for bt in range(4):
                v = (0.86 if bt in (0, 2) else 0.74) * energy
                mx.play(bank, UPRIGHT_BASS_HOT, bar * 4.0 + bt, bass_walk[bt], 0.88, vel=v, human_ms=6.0)
                if bt == 3 and (is_finale or bar % 2 == 1):
                    nxt = chord_for((bar + 1) % total_bars)[1][0]
                    mx.play(bank, UPRIGHT_BASS_HOT, sw(bar, 3.5, SW), nxt - 1, 0.32, vel=0.56 * energy, human_ms=5.0)

        # Jazz Drum Kit (Kit 32): Driving ride bell/cymbal + crisp snare backbeat & kicks
        if not (is_break and bar < 60):
            for bt in range(4):
                cym = 53 if (is_finale and bt in (0, 2)) else 51
                mx.play(bank, JAZZ_KIT, bar * 4.0 + bt, cym, 0.55, vel=0.56 * energy, human_ms=5.0, pan_override=0.22)
                if bt in (1, 3):
                    mx.play(bank, JAZZ_KIT, sw(bar, bt + 0.5, SW), 51, 0.32, vel=0.44 * energy, human_ms=5.0, pan_override=0.22)
                    mx.play(bank, JAZZ_KIT, bar * 4.0 + bt, 38, 0.25, vel=0.64 * energy, human_ms=5.0, pan_override=-0.06)
                    mx.play(bank, JAZZ_KIT, bar * 4.0 + bt, 44, 0.16, vel=0.46 * energy, human_ms=5.0, pan_override=-0.16)
                if bt == 0:
                    mx.play(bank, JAZZ_KIT, bar * 4.0, 36, 0.30, vel=0.72 * energy, human_ms=4.0, pan_override=0.0)
                if bt == 2:
                    mx.play(bank, JAZZ_KIT, sw(bar, 2.5, SW), 36, 0.28, vel=0.58 * energy, human_ms=5.0, pan_override=0.0)
                # Snare ghost skip
                if bt == 0 and (bar % 2 == 1):
                    mx.play(bank, JAZZ_KIT, sw(bar, 0.5, SW), 38, 0.16, vel=0.34 * energy, human_ms=5.0, pan_override=-0.06)
            if bar % 8 == 0 and bar >= 8:
                mx.play(bank, JAZZ_KIT, bar * 4.0, 49, 1.4, vel=0.54 * energy, human_ms=4.0, pan_override=-0.28)

        # Japanese Taiko & Kabuki Percussion Layer (Shime-daiko, O-daiko, Otsuzumi, Hyoshigi!)
        if is_break:
            # Accelerating Kabuki Hyoshigi Kizami tension leading into the Bar 68 Drop!
            if bar < 60:
                mx.add_mono(synth_odaiko(freq_hz=66.0, vel=0.86, dur_sec=1.2, seed=bar * 5), bar * 4.0 * mx.beat_sec, pan=0.0, gain=0.46, reverb=0.32)
                mx.add_mono(synth_otsuzumi(vel=0.82, seed=bar * 7), sw(bar, 2.0, SW) * mx.beat_sec, pan=-0.36, gain=0.34, reverb=0.26)
                if bar % 2 == 0:
                    mx.add_stereo(synth_orin_bowl(freq_hz=1174.66, dur_sec=2.2, vel=0.68), bar * 4.0 * mx.beat_sec, gain=0.20, reverb=0.48)
            else:
                # Bars 60..67: Accelerating Hyoshigi + Shime-daiko crescendo roll!
                sub_n = 4 if bar < 64 else (8 if bar < 66 else 12)
                for k in range(sub_n):
                    t_k = (bar * 4.0 + k * (4.0 / sub_n)) * mx.beat_sec
                    prog_f = (bar - 60 + k / sub_n) / 8.0
                    mx.add_mono(synth_hyoshigi(pitch_scale=1.0 + 0.08 * prog_f, vel=0.68 + 0.28 * prog_f, seed=bar * 53 + k), t_k, pan=0.38, gain=0.26 + 0.22 * prog_f, reverb=0.20)
                    if k % 2 == 0:
                        mx.add_mono(synth_shime_daiko(rim=(k % 4 == 2), vel=0.75 + 0.20 * prog_f, seed=bar * 41 + k), t_k, pan=-0.30, gain=0.26 + 0.26 * prog_f, reverb=0.18)
        else:
            # Driving Shime-daiko ('don-ka-ka-don') + O-daiko punch on bar downbeats
            if bar % 2 == 0:
                mx.add_mono(synth_odaiko(freq_hz=68.0, vel=0.88, dur_sec=0.75, seed=bar * 11), bar * 4.0 * mx.beat_sec, pan=0.0, gain=0.48 * energy, reverb=0.24)
            if bar >= 8:
                for boff, rim in [(0.5, True), (1.5, False), (2.5, True), (3.0, False), (3.5, True)]:
                    t_sd = sw(bar, boff, SW) * mx.beat_sec
                    mx.add_mono(synth_shime_daiko(rim=rim, vel=0.82, seed=bar * 19 + int(boff * 10)), t_sd, pan=-0.32, gain=(0.28 if rim else 0.32) * energy, reverb=0.18)
            if bar % 4 == 3:
                # Chappa crash + Hyoshigi double-clack on phrase turnarounds
                mx.add_mono(synth_chappa(open_cym=True, vel=0.76, seed=bar * 23), sw(bar, 3.5, SW) * mx.beat_sec, pan=0.36, gain=0.24 * energy, reverb=0.28)
                for k, boff in enumerate([2.5, 3.0, 3.5]):
                    mx.add_mono(synth_hyoshigi(pitch_scale=1.05 + 0.03 * k, vel=0.82, seed=bar * 37 + k), sw(bar, boff, SW) * mx.beat_sec, pan=0.42, gain=0.26 * energy, reverb=0.20)

        # 2. STACCATO ACID-JAZZ RHODES + KOTO ARPEGGIOS
        if not (is_break and bar < 60):
            for boff, dur, v in [(0.0, 0.55, 0.62), (1.5, 0.45, 0.54), (2.5, 0.70, 0.58)]:
                mx.play_chord(bank, RHODES_HOT, sw(bar, boff, SW), voicing, dur, vel=v * energy, strum_ms=10.0)
            # Rapid Koto 8th-note shimmer on bars 16..35 and finale 68..95
            if (16 <= bar < 36) or is_finale:
                k_notes = [voicing[0] + 12, voicing[1] + 12, voicing[2] + 12, voicing[3] + 12]
                for ki, boff in enumerate([0.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5]):
                    mx.play(bank, KOTO_JAZZ, sw(bar, boff, SW), k_notes[ki % 4], 0.42, vel=0.38 * energy, human_ms=4.0)
        else:
            # Eerie sustained Rhodes tremolo + Vibraphone shimmer in breakdown
            mx.play_chord(bank, RHODES, bar * 4.0, voicing, 3.2, vel=0.44, strum_ms=30.0)
            mx.play_chord(bank, VIBES, sw(bar, 2.0, SW), [n + 12 for n in voicing[:3]], 1.8, vel=0.38, strum_ms=25.0)

        # 3. BRASS / HORN PUNCH STABS (Bars 16..35 and Finale 68..95)
        if (16 <= bar < 36) or is_finale:
            if bar % 2 == 0:
                stab = [voicing[1] + 12, voicing[3] + 12]
                mx.play_chord(bank, TRUMPET_STAB, sw(bar, 0.0, SW), stab, 0.42, vel=0.64 * energy, strum_ms=4.0)
                mx.play_chord(bank, TRUMPET_STAB, sw(bar, 2.5, SW), stab, 0.35, vel=0.56 * energy, strum_ms=4.0)
            elif bar % 4 == 3:
                stab = [voicing[0] + 12, voicing[2] + 12, voicing[3] + 12]
                mx.play_chord(bank, TRUMPET_STAB, sw(bar, 3.0, SW), stab, 0.70, vel=0.72 * energy, strum_ms=5.0)

    # 4. VIRTUOSIC SHAMISEN, ALTO SAX, MUTED TRUMPET & RYUTEKI/NOHKAN LEADS
    def play_phrase(start_bar: int, profile: VoiceProfile, notes: list[tuple[int, float, int, float, float]], gain_scale: float = 1.0):
        for bo, bt, midi, dur, vel in notes:
            mx.play(bank, profile, sw(start_bar + bo, bt, SW), midi, dur, vel=vel * gain_scale, human_ms=7.0)

    # Blazing 8-bar Tsugaru Shamisen main roulette hook!
    sham_hook = [
        (0, 0.0, 62, 0.38, 0.88), (0, 0.5, 65, 0.35, 0.78), (0, 1.0, 69, 0.38, 0.86), (0, 1.5, 74, 0.38, 0.90), (0, 2.0, 72, 0.35, 0.80), (0, 2.5, 69, 0.38, 0.84), (0, 3.0, 65, 0.35, 0.78), (0, 3.5, 69, 0.35, 0.82),
        (1, 0.0, 75, 0.50, 0.92), (1, 0.5, 74, 0.35, 0.80), (1, 1.0, 70, 0.40, 0.84), (1, 1.5, 67, 0.35, 0.78), (1, 2.5, 75, 0.45, 0.88), (1, 3.0, 74, 0.35, 0.82), (1, 3.5, 70, 0.35, 0.78),
        (2, 0.0, 69, 0.40, 0.86), (2, 0.5, 72, 0.35, 0.80), (2, 1.0, 74, 0.40, 0.90), (2, 1.5, 77, 0.40, 0.92), (2, 2.0, 76, 0.38, 0.84), (2, 2.5, 74, 0.40, 0.86), (2, 3.5, 72, 0.35, 0.80),
        (3, 0.0, 73, 0.50, 0.92), (3, 1.0, 70, 0.40, 0.84), (3, 1.5, 69, 0.38, 0.82), (3, 2.0, 67, 0.38, 0.80), (3, 2.5, 64, 0.40, 0.84), (3, 3.5, 69, 0.40, 0.86),
        (4, 0.0, 74, 0.40, 0.90), (4, 0.5, 77, 0.38, 0.86), (4, 1.0, 81, 0.45, 0.94), (4, 1.5, 77, 0.38, 0.84), (4, 2.0, 74, 0.40, 0.88), (4, 2.5, 72, 0.38, 0.82), (4, 3.0, 69, 0.40, 0.84), (4, 3.5, 72, 0.35, 0.80),
        (5, 0.0, 74, 0.40, 0.88), (5, 0.5, 70, 0.38, 0.82), (5, 1.0, 67, 0.40, 0.84), (5, 1.5, 70, 0.38, 0.82), (5, 2.0, 74, 0.40, 0.88), (5, 2.5, 77, 0.45, 0.92), (5, 3.5, 74, 0.35, 0.82),
        (6, 0.0, 76, 0.40, 0.90), (6, 0.5, 74, 0.38, 0.84), (6, 1.0, 70, 0.40, 0.86), (6, 1.5, 67, 0.38, 0.80), (6, 2.0, 64, 0.40, 0.82), (6, 2.5, 67, 0.38, 0.80), (6, 3.0, 70, 0.40, 0.86),
        (7, 0.0, 73, 0.45, 0.92), (7, 0.5, 76, 0.40, 0.88), (7, 1.0, 79, 0.45, 0.94), (7, 1.5, 76, 0.38, 0.86), (7, 2.0, 73, 0.40, 0.88), (7, 2.5, 70, 0.38, 0.84), (7, 3.0, 69, 0.45, 0.88),
    ]

    # Fiery Alto Sax jazz solo (8 bars for Bridge B)
    sax_solo_B = [
        (0, 0.0, 70, 0.70, 0.84), (0, 1.0, 74, 0.55, 0.86), (0, 1.5, 77, 0.65, 0.90), (0, 2.5, 79, 0.90, 0.92),
        (1, 0.0, 76, 0.65, 0.86), (1, 1.0, 74, 0.50, 0.82), (1, 1.5, 72, 0.55, 0.84), (1, 2.5, 70, 0.85, 0.86),
        (2, 0.0, 69, 0.95, 0.88), (2, 1.5, 72, 0.50, 0.82), (2, 2.0, 74, 0.65, 0.86), (2, 3.0, 76, 0.70, 0.88),
        (3, 0.0, 73, 0.90, 0.90), (3, 1.5, 70, 0.55, 0.84), (3, 2.5, 69, 0.90, 0.86),
        (4, 0.0, 72, 0.55, 0.86), (4, 0.5, 75, 0.55, 0.88), (4, 1.5, 78, 0.85, 0.92), (4, 2.5, 75, 0.75, 0.88),
        (5, 0.0, 74, 0.65, 0.88), (5, 1.0, 77, 0.55, 0.90), (5, 1.5, 79, 0.85, 0.94), (5, 2.5, 77, 0.75, 0.88),
        (6, 0.0, 77, 0.55, 0.90), (6, 0.5, 80, 0.55, 0.92), (6, 1.5, 83, 0.85, 0.96), (6, 2.5, 80, 0.70, 0.90),
        (7, 0.0, 81, 0.80, 0.96), (7, 1.0, 79, 0.50, 0.90), (7, 1.5, 76, 0.55, 0.88), (7, 2.5, 73, 1.00, 0.92),
    ]

    # Bars 0..7 (Intro): Blazing Shamisen hook + Tsugaru tataki bachi punches!
    play_phrase(0, SHAMISEN_JAZZ, sham_hook, 0.96)
    for b in range(0, 8, 2):
        mx.add_mono(synth_tsugaru_tataki(62.0 if b % 4 == 0 else 63.0, dur_sec=0.38, vel=0.86, seed=b * 13), b * 4.0 * mx.beat_sec, pan=0.24, gain=0.30, reverb=0.18)

    # Bars 8..15: Shamisen + Alto Sax octave doubling!
    play_phrase(8, SHAMISEN_JAZZ, sham_hook, 1.00)
    play_phrase(8, ALTO_SAX, [(bo, bt, m, d * 1.15, v * 0.80) for bo, bt, m, d, v in sham_hook[::2]], 0.90)

    # Bars 16..35 (Full Overcharged Chorus): Shamisen + Sax + Muted Trumpet + Ryuteki!
    play_phrase(16, SHAMISEN_JAZZ, sham_hook, 1.02)
    play_phrase(16, ALTO_SAX, sax_solo_B, 0.94)
    play_phrase(24, SHAMISEN_JAZZ, sham_hook, 1.04)
    play_phrase(24, MUTED_TRUMPET, sax_solo_B, 0.96)
    # 4-bar wild turnaround (32..35)
    play_phrase(32, SHAMISEN_JAZZ, sham_hook[:30], 1.04)
    for bi, (bo, bt, midi_n, dur) in enumerate([
        (0, 0.0, 81.0, 0.55), (1, 0.0, 82.0, 0.60), (2, 0.0, 84.0, 0.60), (3, 0.0, 86.0, 0.75),
    ]):
        mx.add_mono(synth_ryuteki(midi_n, dur_sec=dur, vel=0.78, glide_from=-1.0, seed=320 + bi), sw(32 + bo, bt, SW) * mx.beat_sec, pan=-0.28, gain=0.26, reverb=0.34, delay=0.14)

    # Bars 36..51 (Bridge Duel — Trading 4s: Alto Sax vs Tsugaru Shamisen & Muted Trumpet!)
    play_phrase(36, ALTO_SAX, sax_solo_B, 1.02)
    play_phrase(44, SHAMISEN_JAZZ, sham_hook, 1.05)
    play_phrase(44, MUTED_TRUMPET, sax_solo_B, 0.96)
    for b in range(44, 52):
        mx.add_mono(synth_tsugaru_tataki(62.0 if b % 2 == 0 else 57.0, dur_sec=0.35, vel=0.88, seed=b * 43), b * 4.0 * mx.beat_sec, pan=0.22, gain=0.32, reverb=0.18)

    # Bars 52..67 (Spiritum Lv.9 Roulette Breakdown — Nohkan shrieks + tense Koto Oshide!)
    for bi, (bo, bt, midi_n, dur) in enumerate([
        (0, 1.0, 86.0, 0.95), (2, 1.0, 87.0, 0.95), (4, 0.5, 89.0, 1.05),
        (6, 0.5, 91.0, 1.10), (11, 2.0, 93.0, 1.25), (15, 2.0, 94.0, 0.85),
    ]):
        t_n = sw(52 + bo, bt, SW) * mx.beat_sec
        mx.add_mono(synth_nohkan_hishigi(midi_n, dur_sec=dur, vel=0.76, shriek=(bo >= 10), seed=520 + bi), t_n, pan=0.30 if bi % 2 == 0 else -0.30, gain=0.24 if bo < 10 else 0.30, reverb=0.44, delay=0.20)
    for b in range(52, 60, 2):
        mx.add_mono(synth_koto_oshide(74.0 if b % 4 == 0 else 75.0, bend_semitones=1.0, dur_sec=1.4, vel=0.78), b * 4.0 * mx.beat_sec, pan=-0.34, gain=0.30, reverb=0.36)

    # Bars 68..95 (MAXIMUM OVERCHARGED FINALE — All instruments blazing!)
    play_phrase(68, SHAMISEN_JAZZ, sham_hook, 1.06)
    play_phrase(68, ALTO_SAX, sax_solo_B, 1.02)
    play_phrase(76, SHAMISEN_JAZZ, sham_hook, 1.06)
    play_phrase(76, MUTED_TRUMPET, sax_solo_B, 1.02)
    play_phrase(84, SHAMISEN_JAZZ, sham_hook, 1.08)
    play_phrase(84, ALTO_SAX, sax_solo_B, 1.04)
    play_phrase(84, VIBES, [(bo, bt, m, d, v * 0.72) for bo, bt, m, d, v in sham_hook[::2]], 0.90)
    # Final 4-bar explosive turnaround (92..95) wrapping back to Bar 0
    play_phrase(92, SHAMISEN_JAZZ, sham_hook[:30], 1.08)
    play_phrase(92, ALTO_SAX, sax_solo_B[:14], 1.04)
    for bi, (bo, bt, midi_n, dur) in enumerate([
        (0, 0.0, 81.0, 0.50), (1, 0.0, 82.0, 0.55), (2, 0.0, 84.0, 0.55), (3, 0.0, 86.0, 0.70),
    ]):
        mx.add_mono(synth_ryuteki(midi_n, dur_sec=dur, vel=0.82, glide_from=-1.0, seed=920 + bi), sw(92 + bo, bt, SW) * mx.beat_sec, pan=-0.26, gain=0.28, reverb=0.32, delay=0.14)
    for b in range(68, 96, 2):
        mx.add_mono(synth_tsugaru_tataki(62.0 if b % 4 == 0 else 63.0, dur_sec=0.36, vel=0.88, seed=b * 59), b * 4.0 * mx.beat_sec, pan=0.24, gain=0.32, reverb=0.18)

    audio = mx.mixdown(
        rt60=1.65,
        predelay_ms=14.0,
        reverb_brightness=0.62,
        reverb_return=0.62,
        delay_beats=0.5,
        delay_feedback=0.28,
        delay_lp_hz=3600.0,
        delay_return=0.32,
        chorus_rate=0.50,
        chorus_depth_ms=3.5,
        chorus_return=0.38,
        warmth=0.28,
        width=1.20,
        low_shelf_db=2.4,
        mid_dip_db=-1.0,
        high_shelf_db=1.0,
        target_rms_db=-12.8,
        seed=7011,
    )
    out_path = OUT_DIR / "11_pr_spiritum_overcharged_jazz.mp3"
    meta = export_audio(
        audio,
        out_path,
        title="Spiritum Lv.9 — Crimson Roulette Showdown (Potion Roulette Overcharged)",
        artist="The Last Noobian OST",
    )
    meta.update({
        "id": "11_pr_spiritum_overcharged_jazz",
        "slot": "potion_overcharged",
        "bpm": bpm,
        "key": "D Minor / Phrygian-Miyako Acid Jazz",
        "loop": True,
        "mood": "Electrifying high-stakes Tokyo jazz × wagakki showdown (Unhinged / Spiritum Lv.9)",
        "instruments": "Driving Upright Bass, Jazz Drum Kit, Fender Rhodes, Vibraphone, Alto Sax, Muted Trumpet, Brass Stabs, Tsugaru Shamisen, Koto, Ryuteki, Nohkan, Shime-daiko, O-daiko, Hyoshigi & Chappa",
    })
    return meta


def main():
    t0 = time.perf_counter()
    bank = RolandBank()
    print("[PotionJazz] Composing Track 10: Kegare Cup — Velvet Lantern Swing...")
    m10 = compose_potion_parlor_jazz(bank)
    print(f"  -> {m10.get('mp3', m10.get('file'))} ({m10.get('duration_sec')}s, rms={m10.get('rms_db')} dB, peak={m10.get('peak_dbfs')} dBFS)")

    print("[PotionJazz] Composing Track 11: Spiritum Lv.9 — Crimson Roulette Showdown...")
    m11 = compose_potion_overcharged_jazz(bank)
    print(f"  -> {m11.get('mp3', m11.get('file'))} ({m11.get('duration_sec')}s, rms={m11.get('rms_db')} dB, peak={m11.get('peak_dbfs')} dBFS)")

    # Update audio/ost_japanese/manifest.json cleanly
    man_path = OUT_DIR / "manifest.json"
    if man_path.is_file():
        man = json.loads(man_path.read_text(encoding="utf-8"))
    else:
        man = {"edition": "Pure Traditional Japanese Wagakki", "tracks": []}
    tracks = [t for t in man.get("tracks", []) if t.get("id") not in (m10["id"], m11["id"])]
    tracks.extend([m10, m11])
    man["tracks"] = tracks
    man_path.write_text(json.dumps(man, indent=2), encoding="utf-8")
    print(f"[PotionJazz] Done in {time.perf_counter() - t0:.1f}s -> updated {man_path}")


if __name__ == "__main__":
    main()
