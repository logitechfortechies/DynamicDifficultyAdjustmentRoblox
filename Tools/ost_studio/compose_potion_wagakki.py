"""
100% PURE TRADITIONAL JAPANESE CLASSICAL (WAGAKKI) MINIGAME OST SUITE
For: The Last Noobian — Kegare Cup (Spiritum Elixir Trial) Extension v2.0
Output directory: audio/ost_potion_wagakki/

ZERO Western instruments! Exclusively authentic Japanese classical instruments:
  Strings:    Tsugaru Shamisen (+ Tataki bachi slap), 13-String Koto (+ Oshide bends),
              17-String Jushichigen Bass Koto, Biwa (with Sawari buzz), Kokyu (bowed lute)
  Winds:      Shakuhachi (bamboo flute), Ryuteki (dragon flute), Shinobue (festival flute),
              Nohkan (Noh flute + Hishigi), Hichiriki (double-reed Embai), Sho (17-pipe mouth organ)
  Percussion: Kotsuzumi & Otsuzumi (Noh hourglass drums), Odaiko, Okedo-daiko, Shime-daiko,
              Hyoshigi (Kabuki wooden clappers + Kizami), Kagura-suzu (shrine bells),
              Orin (altar bowl), Kane / Atarigane (festival bell), Chappa, Dora (gong), Mokugyo

6 Seamless-Looping Tracks:
  01_wagakki_lantern_parlor.mp3    — Lantern Shrine Parlor (78 BPM, ~2:03)   [Lobby & Calm Rounds]
  02_wagakki_kitsune_trickster.mp3 — Kitsune's Sleight     (106 BPM, ~1:49)  [Tipsy & Mind-Games]
  03_wagakki_spiritum_gambit.mp3   — Spiritum Gambit       (88->116 BPM)     [Spiritum Lv.9 / Tension]
  04_wagakki_matsuri_hearth.mp3    — Matsuri Hearth Duel   (116 BPM, ~1:48)  [Goro / Genzo / PvP]
  05_wagakki_bloodmoon_all_in.mp3  — Blood Moon All-In     (124->140 BPM)    [Escalation / Co-Op Boss]
  06_wagakki_midnight_kanpai.mp3   — Midnight Kanpai       (70 BPM, ~2:03)   [True / Secret Endings]
"""

from __future__ import annotations

import json
import sys
import time
from pathlib import Path

import numpy as np

THIS_DIR = Path(__file__).resolve().parent
ROOT = THIS_DIR.parent.parent
OUT_DIR = ROOT / "audio" / "ost_potion_wagakki"
sys.path.insert(0, str(THIS_DIR))

from engine import PRESETS, RolandBank, TrackMixer, export_audio, synth_bonsho_bell, synth_rain_bed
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
# TRACK 01: LANTERN SHRINE PARLOR (燈火の間) — 78 BPM, 40 bars (~2:03)
# Cozy, mysterious classical shrine parlor: Koto, Jushichigen, Shakuhachi,
# Ryuteki, gentle Kotsuzumi & Otsuzumi Noh pulse, Sho clouds, Kagura-suzu.
# =============================================================================
def compose_lantern_parlor(bank: RolandBank) -> dict:
    bpm = 78.0
    total_bars = 40
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=7.5, seed=3101)

    # Whisper-soft rain outside the paper shoji screens
    mx.add_stereo(synth_rain_bed(mx.loop_sec, gain=0.018, dark=False, seed=311), 0.0, reverb=0.14)

    # D Miyako-bushi / In-Sen salon progression (D - Eb - G - A - C)
    prog_A = [
        (38, [50, 57, 62, 63, 67], "ichi_d"),   # Dm(b2)
        (43, [55, 62, 67, 69, 74], "insen_d"),  # G sus / Miyako
        (39, [51, 58, 62, 67, 70], "insen_d"),  # Eb maj7 sigh
        (45, [52, 57, 62, 64, 67], "ichi_d"),   # A sus4 -> D
        (38, [50, 57, 62, 65, 69], "ichi_d"),   # Dm
        (36, [48, 55, 60, 62, 67], "ichi_d"),   # C sus2 (warm lantern glow)
        (43, [50, 55, 60, 62, 67], "insen_d"),  # G sus
        (45, [52, 57, 60, 64, 67], "ichi_d"),   # Am7
    ]
    prog_B = [
        (34, [46, 53, 57, 62, 65], "ichi_d"),   # Bb warm shelter
        (36, [48, 55, 60, 62, 67], "ichi_d"),   # C sus2
        (38, [50, 57, 62, 67, 69], "ichi_d"),   # D5
        (45, [52, 57, 64, 67, 69], "ichi_d"),   # A7 sus
        (39, [51, 58, 62, 67, 70], "insen_d"),  # Eb
        (43, [55, 58, 62, 67, 69], "insen_d"),  # Gm
        (45, [52, 57, 62, 64, 67], "ichi_d"),   # Asus4
        (45, [52, 57, 60, 64, 69], "ichi_d"),   # Am
    ]

    arp_even = [0, 2, 1, 3, 4, 2, 3, 1]
    arp_odd  = [0, 1, 3, 2, 4, 3, 2, 1]

    # Graceful Shakuhachi & Ryuteki parlor melody (8 bars = 32 beats)
    mel_shaku = [
        (0.0,  74, 2.0, 0.72), (2.0, 75, 1.0, 0.66), (3.0, 74, 1.0, 0.62),
        (4.0,  79, 2.5, 0.74), (6.5, 77, 1.5, 0.66),
        (8.0,  75, 2.0, 0.70), (10.0, 74, 1.5, 0.64), (11.5, 72, 0.5, 0.58),
        (12.0, 69, 3.2, 0.66),
        (16.0, 74, 1.5, 0.72), (17.5, 77, 1.5, 0.74), (19.0, 79, 1.0, 0.70),
        (20.0, 81, 2.5, 0.76), (22.5, 79, 1.5, 0.68),
        (24.0, 77, 1.5, 0.70), (25.5, 75, 1.5, 0.68), (27.0, 74, 1.0, 0.64),
        (28.0, 72, 2.0, 0.66), (30.0, 69, 1.8, 0.62),
    ]
    mel_bridge = [
        (0.0,  77, 2.5, 0.74), (2.5, 79, 1.5, 0.70),
        (4.0,  81, 2.0, 0.76), (6.0, 84, 2.0, 0.74),
        (8.0,  81, 2.5, 0.74), (10.5, 79, 1.5, 0.68),
        (12.0, 76, 3.2, 0.68),
        (16.0, 75, 2.0, 0.72), (18.0, 74, 2.0, 0.68),
        (20.0, 72, 2.0, 0.70), (22.0, 74, 2.0, 0.72),
        (24.0, 77, 2.5, 0.74), (26.5, 75, 1.5, 0.68),
        (28.0, 74, 3.2, 0.66),
    ]

    # Subtle Orin singing bowls & Kagura-suzu shimmer at section markers
    for obar, freq in [(0, 587.33), (8, 880.0), (24, 587.33), (32, 880.0)]:
        mx.add_stereo(synth_orin_bowl(freq_hz=freq, dur_sec=6.8, vel=0.48), (obar * 4.0) * mx.beat_sec, reverb=0.72)
    for sbar in (7, 15, 23, 31, 39):
        mx.add_stereo(synth_kagura_suzu(dur_sec=1.4, shakes=3, vel=0.38, seed=310 + sbar), (sbar * 4.0 + 3.0) * mx.beat_sec, reverb=0.68)

    # Warm airy Sho (17-pipe mouth organ) halos across phrases
    for sbar in range(0, total_bars, 4):
        skey = "insen_d" if (sbar % 8 == 4) else "ichi_d"
        mx.add_stereo(
            synth_sho_aitake(AITAKE[skey], dur_sec=4.0 * 4.0 * mx.beat_sec + 1.2, attack=2.0, release=2.6, gain=0.34, brightness=0.56),
            sbar * 4.0 * mx.beat_sec, reverb=0.62,
        )

    for bar in range(total_bars):
        b0 = bar * 4.0
        in_intro = bar < 8
        in_a1 = 8 <= bar < 16
        in_a2 = 16 <= bar < 24
        in_b  = 24 <= bar < 32
        in_a3 = bar >= 32
        root, koto_v, _ = prog_B[bar - 24] if in_b else prog_A[bar % 8]

        # 1. Velvet 17-String Bass Koto (Jushichigen) pulse
        mx.add_mono(synth_jushichigen_bass(root, dur_sec=3.6 * mx.beat_sec, vel=0.72 if not in_intro else 0.62, seed=3100 + bar),
                    b0 * mx.beat_sec, pan=-0.10, reverb=0.40)
        if not in_intro:
            mx.add_mono(synth_jushichigen_bass(root + 7, dur_sec=1.6 * mx.beat_sec, vel=0.56, seed=3200 + bar),
                        (b0 + 2.5) * mx.beat_sec, pan=-0.16, reverb=0.42)

        # 2. Delicate 13-String Koto arpeggio + expressive Oshide pitch press
        pat = arp_even if bar % 2 == 0 else arp_odd
        dyn = [0.70, 0.50, 0.60, 0.64, 0.56, 0.62, 0.52, 0.48]
        sc = 0.84 if in_intro else 1.0
        for step, idx in enumerate(pat):
            mx.play(bank, PRESETS["koto"], b0 + step * 0.5, koto_v[idx] + 12, 1.35, vel=dyn[step] * sc,
                    human_ms=11.0, pan_override=-0.28 if step % 2 == 0 else 0.30)
        if bar % 2 == 1:
            mx.add_mono(synth_koto_oshide(koto_v[2] + 12, bend_semitones=1.0, dur_sec=2.1, vel=0.62),
                        (b0 + 2.0) * mx.beat_sec, pan=0.34, reverb=0.54)

        # Graceful Koto sararin glissando into Bridge & Reprise
        if bar in (7, 23, 31):
            for gi, gn in enumerate([50, 57, 62, 63, 67, 69, 74, 75, 79, 81, 86]):
                mx.play(bank, PRESETS["koto"], b0 + 2.4 + gi * 0.13, gn, 1.6, vel=0.46 + gi * 0.02, human_ms=5.0)

        # 3. Playful soft Shamisen parlor counter-plucks (A2, B, A3)
        if in_a2 or in_b or in_a3:
            for st_off, ni, vl in [(0.5, 2, 0.56), (1.5, 4, 0.52), (3.0, 3, 0.60), (3.5, 1, 0.48)]:
                mx.play(bank, PRESETS["shamisen"], b0 + st_off, koto_v[ni] + 12, 0.7, vel=vl, human_ms=8.0, pan_override=-0.36)

        # 4. Authentic Noh Kotsuzumi + Otsuzumi + soft Hyoshigi parlor rhythm!
        # Classic relaxed Japanese 'pon - chon - pon-pon' tabletop heartbeat
        if not in_intro or bar >= 4:
            mx.add_mono(synth_kotsuzumi(base_hz=205.0, bend_ratio=1.26, vel=0.58, seed=3300 + bar),
                        (b0 + 0.0) * mx.beat_sec, pan=-0.22, reverb=0.46)
            mx.add_mono(synth_otsuzumi(vel=0.46, seed=3400 + bar),
                        (b0 + 2.0) * mx.beat_sec, pan=0.24, reverb=0.42)
            mx.add_mono(synth_kotsuzumi(base_hz=222.0, bend_ratio=1.32, vel=0.52, seed=3500 + bar),
                        (b0 + 3.0) * mx.beat_sec, pan=-0.18, reverb=0.46)
            if bar % 2 == 1:
                mx.add_mono(synth_kotsuzumi(base_hz=238.0, bend_ratio=1.20, vel=0.46, seed=3600 + bar),
                            (b0 + 3.5) * mx.beat_sec, pan=-0.14, reverb=0.46)
            if (in_a2 or in_b or in_a3) and bar % 2 == 0:
                mx.add_mono(synth_hyoshigi(pitch_scale=1.06, vel=0.38, seed=3700 + bar),
                            (b0 + 1.5) * mx.beat_sec, pan=0.34, reverb=0.44)

        # 5. Subtle warm Kokyu bowed undertone in Bridge B & A3
        if in_b or in_a3:
            mx.add_mono(synth_kokyu_bowed(koto_v[1], 3.8 * mx.beat_sec, vel=0.42, glide_from=-1.0, seed=3800 + bar),
                        b0 * mx.beat_sec, pan=-0.28, reverb=0.58)

    # Melodic Voices:
    # A1 (bars 8..15): Breathy Shakuhachi lead
    for bt, n, dur, v in mel_shaku:
        mx.play(bank, PRESETS["shakuhachi"], 8 * 4.0 + bt, n, dur, vel=v, human_ms=14.0, pan_override=0.06)
    # A2 (bars 16..23): Noble Ryuteki dragon flute + gentle Kokyu echo
    for bt, n, dur, v in mel_shaku:
        mx.add_mono(synth_ryuteki(n, dur * mx.beat_sec, vel=v * 0.90, glide_from=-1.0), (16 * 4.0 + bt) * mx.beat_sec, pan=0.14, reverb=0.58, delay=0.18)
    # B (bars 24..31): Expressive Kokyu + Shakuhachi duet
    for bt, n, dur, v in mel_bridge:
        mx.add_mono(synth_kokyu_bowed(n, dur * mx.beat_sec, vel=v * 0.84, glide_from=-1.0), (24 * 4.0 + bt) * mx.beat_sec, pan=-0.16, reverb=0.60, delay=0.18)
        mx.play(bank, PRESETS["shakuhachi"], 24 * 4.0 + bt, n, dur, vel=v * 0.64, human_ms=14.0, pan_override=0.16)
    # A3 (bars 32..39): Warm Shakuhachi + Ryuteki closing reprise
    for bt, n, dur, v in mel_shaku:
        mx.play(bank, PRESETS["shakuhachi"], 32 * 4.0 + bt, n, dur, vel=v * 0.92, human_ms=14.0, pan_override=-0.08)
        mx.add_mono(synth_ryuteki(n, dur * mx.beat_sec, vel=v * 0.56, glide_from=-1.0), (32 * 4.0 + bt) * mx.beat_sec, pan=0.20, reverb=0.60)

    stereo = mx.mixdown(
        rt60=2.8, predelay_ms=26.0, reverb_brightness=0.54, reverb_return=0.72,
        delay_beats=0.75, delay_feedback=0.34, delay_lp_hz=2600.0, delay_return=0.34,
        chorus_rate=0.28, chorus_depth_ms=3.5, chorus_return=0.26,
        warmth=0.16, width=1.18, low_shelf_db=2.2, mid_dip_db=-1.2, high_shelf_db=0.8,
        target_rms_db=-14.0, seed=3101,
    )
    return export_audio(stereo, OUT_DIR / "01_wagakki_lantern_parlor.mp3", title="Lantern Shrine Parlor (Pure Wagakki — Koto, Shakuhachi, Tsuzumi)")


# =============================================================================
# TRACK 02: KITSUNE'S SLEIGHT (狐の袖) — 106 BPM, 48 bars (~1:49)
# Mischievous, sly Kabuki/Tsugaru tabletop mind-games!
# Tsugaru Shamisen + bachi Tataki, playful Kotsuzumi/Otsuzumi interlock,
# witty Hyoshigi clappers, nimble Shinobue/Ryuteki & Shakuhachi banter!
# =============================================================================
def compose_kitsune_trickster(bank: RolandBank) -> dict:
    bpm = 106.0
    total_bars = 48
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=5.5, seed=3202)

    # E In-Sen / Yo mischievous progression (E - F - A - B - D)
    prog = [
        (40, [52, 59, 64, 65, 69]),  # Em (In-Sen F natural!)
        (40, [52, 59, 64, 67, 71]),  # Em7
        (45, [57, 62, 64, 69, 71]),  # Asus4
        (47, [59, 64, 66, 71, 74]),  # Bm7
        (41, [53, 60, 64, 69, 72]),  # F maj7 (sly fox twist!)
        (43, [55, 62, 64, 67, 71]),  # G6
        (45, [52, 57, 62, 64, 69]),  # Asus4
        (47, [54, 59, 64, 66, 71]),  # Bsus -> E
    ]

    # Cheeky syncopated Tsugaru Shamisen groove motifs (8th-note steps within 1 bar)
    riff_1 = [(0.0, 64, 0.88), (0.5, 64, 0.64), (1.0, 67, 0.80), (1.5, 69, 0.84),
              (2.0, 71, 0.88), (2.5, 69, 0.68), (3.0, 65, 0.82), (3.5, 64, 0.72)]
    riff_2 = [(0.0, 64, 0.86), (0.75, 71, 0.78), (1.5, 69, 0.84), (2.0, 67, 0.82),
              (2.5, 64, 0.74), (3.0, 62, 0.80), (3.5, 64, 0.76)]
    riff_b = [(0.0, 69, 0.86), (0.5, 71, 0.72), (1.0, 74, 0.86), (1.5, 71, 0.74),
              (2.0, 69, 0.84), (2.5, 67, 0.72), (3.0, 64, 0.82), (3.5, 67, 0.76)]

    # Playful Shinobue / Ryuteki fox melody (8 bars = 32 beats)
    fox_mel = [
        (0.0,  76, 1.0, 0.78), (1.0, 79, 0.5, 0.74), (1.5, 81, 1.0, 0.80), (2.5, 79, 0.5, 0.72), (3.0, 76, 1.0, 0.74),
        (4.0,  77, 1.5, 0.78), (5.5, 76, 0.5, 0.70), (6.0, 74, 1.5, 0.72),
        (8.0,  81, 1.0, 0.80), (9.0, 83, 1.0, 0.82), (10.0, 86, 1.0, 0.84), (11.0, 83, 1.0, 0.78),
        (12.0, 81, 1.5, 0.78), (13.5, 79, 1.0, 0.74), (14.5, 76, 1.2, 0.72),
        (16.0, 77, 1.0, 0.78), (17.0, 81, 1.0, 0.80), (18.0, 83, 1.5, 0.82), (19.5, 81, 0.5, 0.72),
        (20.0, 79, 1.5, 0.78), (21.5, 76, 1.5, 0.74),
        (24.0, 81, 0.75, 0.80), (24.75, 79, 0.75, 0.76), (25.5, 77, 1.0, 0.78), (26.5, 76, 1.0, 0.74),
        (28.0, 74, 1.0, 0.74), (29.0, 76, 2.5, 0.80),
    ]

    # Sly Shakuhachi jazz-like Japanese swing solo in Bridge (bars 24..31)
    shaku_solo = [
        (0.5, 76, 1.5, 0.78), (2.5, 79, 1.0, 0.74),
        (4.0, 81, 2.0, 0.82), (6.5, 77, 1.2, 0.76),
        (8.0, 76, 1.5, 0.76), (10.0, 74, 1.0, 0.72), (11.0, 71, 2.0, 0.74),
        (14.0, 74, 1.5, 0.74),
        (16.0, 77, 2.0, 0.80), (18.5, 81, 1.5, 0.82),
        (20.5, 83, 1.5, 0.84), (22.5, 81, 1.2, 0.76),
        (24.0, 79, 1.5, 0.78), (26.0, 77, 1.5, 0.76), (28.0, 76, 3.0, 0.78),
    ]

    for bar in range(total_bars):
        b0 = bar * 4.0
        root, chord = prog[bar % 8]
        in_intro = bar < 8
        in_a1 = 8 <= bar < 16
        in_a2 = 16 <= bar < 24
        in_b  = 24 <= bar < 32
        in_break = 32 <= bar < 40
        in_final = bar >= 40

        # 1. Bouncy Jushichigen Bass Koto walking-style traditional pulse
        mx.add_mono(synth_jushichigen_bass(root, dur_sec=1.9 * mx.beat_sec, vel=0.80, seed=4100 + bar),
                    b0 * mx.beat_sec, pan=-0.08, reverb=0.30)
        if not in_break:
            mx.add_mono(synth_jushichigen_bass(root + 7, dur_sec=1.2 * mx.beat_sec, vel=0.68, seed=4200 + bar),
                        (b0 + 2.0) * mx.beat_sec, pan=-0.12, reverb=0.30)
            mx.add_mono(synth_jushichigen_bass(root + 5, dur_sec=0.8 * mx.beat_sec, vel=0.58, seed=4300 + bar),
                        (b0 + 3.5) * mx.beat_sec, pan=-0.10, reverb=0.30)

        # 2. Tsugaru Shamisen + Percussive Tataki Bachi Slap!
        if not in_break or bar >= 36:
            riff = riff_b if in_b else (riff_1 if bar % 2 == 0 else riff_2)
            shift = 0 if (bar % 8) < 4 else (2 if bar % 8 == 5 else 0)
            for st, note, vl in riff:
                mx.play(bank, PRESETS["shamisen"], b0 + st, note + shift, 0.48,
                        vel=vl * (0.85 if in_intro else 1.0), human_ms=6.0, pan_override=-0.26)
            # Signature Tsugaru bachi slap accents on beats 1 and 3.5!
            mx.add_mono(synth_tsugaru_tataki(root + 12, dur_sec=0.45, vel=0.72, seed=4400 + bar),
                        b0 * mx.beat_sec, pan=-0.30, reverb=0.28)
            if in_a2 or in_final:
                mx.add_mono(synth_tsugaru_tataki(root + 19, dur_sec=0.38, vel=0.64, seed=4500 + bar),
                            (b0 + 2.5) * mx.beat_sec, pan=-0.22, reverb=0.28)

        # 3. Crisp Koto rhythmic chops on off-beats
        if not in_intro and not in_break:
            for step in (0.5, 1.5, 2.5, 3.5):
                ni = int(step * 2) % len(chord)
                mx.play(bank, PRESETS["koto"], b0 + step, chord[ni] + 12, 0.65, vel=0.58, human_ms=7.0, pan_override=0.32)

        # 4. Kabuki / Noh Percussion Showcase (Kotsuzumi + Otsuzumi + Shime-daiko + Hyoshigi!)
        # Kotsuzumi 'pon-po-pon' + Otsuzumi crisp crack 'chon!'
        mx.add_mono(synth_kotsuzumi(base_hz=215.0, bend_ratio=1.30, vel=0.76, seed=4600 + bar),
                    (b0 + 0.0) * mx.beat_sec, pan=-0.18, reverb=0.36)
        mx.add_mono(synth_otsuzumi(vel=0.70, seed=4700 + bar),
                    (b0 + 1.0) * mx.beat_sec, pan=0.22, reverb=0.34)
        mx.add_mono(synth_kotsuzumi(base_hz=242.0, bend_ratio=1.36, vel=0.72, seed=4800 + bar),
                    (b0 + 2.0) * mx.beat_sec, pan=-0.16, reverb=0.36)
        mx.add_mono(synth_otsuzumi(vel=0.74, seed=4900 + bar),
                    (b0 + 3.0) * mx.beat_sec, pan=0.24, reverb=0.34)
        if bar % 2 == 1:
            mx.add_mono(synth_kotsuzumi(base_hz=260.0, bend_ratio=1.24, vel=0.64, seed=5000 + bar),
                        (b0 + 3.5) * mx.beat_sec, pan=-0.12, reverb=0.36)

        # Tight Shime-daiko rim clicks ('ka') & head ('don') in groove sections!
        if in_a1 or in_a2 or in_b or in_final:
            for st, rim, vl in [(0.0, False, 0.68), (0.5, True, 0.52), (1.5, True, 0.56), (2.0, False, 0.66), (2.5, True, 0.54), (3.5, True, 0.58)]:
                mx.add_mono(synth_shime_daiko(rim=rim, vel=vl, pitch_scale=1.04, seed=5100 + bar * 10 + int(st * 4)),
                            (b0 + st) * mx.beat_sec, pan=0.14 if rim else -0.06, reverb=0.30)

        # Witty Kabuki Hyoshigi wooden clappers (especially in Breakdown bars 32..39!)
        if in_break:
            for st, sc in [(0.0, 1.0), (1.0, 1.06), (2.0, 1.0), (2.5, 1.10), (3.0, 1.04)]:
                mx.add_mono(synth_hyoshigi(pitch_scale=sc, vel=0.68, seed=5200 + bar * 10 + int(st * 4)),
                            (b0 + st) * mx.beat_sec, pan=0.30 if st % 1 == 0 else -0.30, reverb=0.40)
            if bar == 38:
                # Classic Kabuki Kizami accelerating clapper roll into final chorus!
                add_hyoshigi_kizami(mx, b0 * mx.beat_sec, 7.2 * mx.beat_sec, hits=13, vel_start=0.52, vel_end=0.92, pan=0.18, reverb=0.42)
        elif bar % 4 == 3:
            mx.add_mono(synth_hyoshigi(pitch_scale=1.08, vel=0.56, seed=5300 + bar), (b0 + 3.0) * mx.beat_sec, pan=0.32, reverb=0.38)
            mx.add_mono(synth_hyoshigi(pitch_scale=1.0, vel=0.62, seed=5350 + bar), (b0 + 3.5) * mx.beat_sec, pan=0.32, reverb=0.38)

        # Sparkling Kagura-suzu bell flourish every 8 bars
        if bar % 8 == 7:
            mx.add_stereo(synth_kagura_suzu(dur_sec=1.2, shakes=4, vel=0.44, seed=5400 + bar), (b0 + 3.0) * mx.beat_sec, reverb=0.58)

    # Melodic Voices:
    # A1 (bars 8..15): Agile Shinobue flute
    for bt, n, dur, v in fox_mel:
        mx.play(bank, PRESETS["shinobue"], 8 * 4.0 + bt, n, dur, vel=v, human_ms=9.0, pan_override=0.14)
    # A2 (bars 16..23): Ryuteki + Shamisen harmonic shadow!
    for bt, n, dur, v in fox_mel:
        mx.add_mono(synth_ryuteki(n, dur * mx.beat_sec, vel=v * 0.88, glide_from=-1.0), (16 * 4.0 + bt) * mx.beat_sec, pan=0.16, reverb=0.46, delay=0.14)
        mx.play(bank, PRESETS["shamisen"], 16 * 4.0 + bt, n - 12, dur * 0.7, vel=v * 0.62, human_ms=7.0, pan_override=-0.24)
    # Bridge B (bars 24..31): Cheeky Shakuhachi lead over nimble Shamisen + Koto!
    for bt, n, dur, v in shaku_solo:
        mx.play(bank, PRESETS["shakuhachi"], 24 * 4.0 + bt, n, dur, vel=v, human_ms=11.0, pan_override=0.04)
    # Final (bars 40..47): Full Kabuki celebration — Shinobue + Ryuteki octave + Tsugaru fire!
    for bt, n, dur, v in fox_mel:
        mx.play(bank, PRESETS["shinobue"], 40 * 4.0 + bt, n, dur, vel=v * 0.96, human_ms=8.0, pan_override=0.18)
        mx.add_mono(synth_ryuteki(n - 12, dur * mx.beat_sec, vel=v * 0.74, glide_from=-1.0), (40 * 4.0 + bt) * mx.beat_sec, pan=-0.16, reverb=0.48)

    stereo = mx.mixdown(
        rt60=1.9, predelay_ms=18.0, reverb_brightness=0.62, reverb_return=0.54,
        delay_beats=0.5, delay_feedback=0.26, delay_lp_hz=3000.0, delay_return=0.22,
        chorus_rate=0.35, chorus_depth_ms=2.5, chorus_return=0.18,
        warmth=0.14, width=1.16, low_shelf_db=2.4, mid_dip_db=-1.0, high_shelf_db=1.2,
        target_rms_db=-12.8, seed=3202,
    )
    return export_audio(stereo, OUT_DIR / "02_wagakki_kitsune_trickster.mp3", title="Kitsune's Sleight (Pure Wagakki — Tsugaru Shamisen, Kotsuzumi, Shinobue)")


# =============================================================================
# TRACK 03: SPIRITUM GAMBIT (禁霊の一手) — Jo-Ha-Kyu 88 -> 116 -> 92 BPM
# High-stakes Onmyo Shrine psychological tension!
# Biwa Sawari slashes, weeping Kokyu, Sho suspended chords, Shakuhachi &
# Nohkan breaths, ticking Mokugyo woodblock, sharp Otsuzumi & Hyoshigi Kizami!
# =============================================================================
def compose_spiritum_gambit(bank: RolandBank) -> dict:
    total_bars = 48
    total_beats = total_bars * 4.0
    # Jo (slow suspense) -> Ha (accelerating gamble) -> Kyu (razor climax) -> exhale back to loop!
    tmap = TempoMap([
        (0.0,   88.0),
        (48.0,  94.0),
        (96.0,  106.0),
        (144.0, 116.0),
        (176.0, 116.0),
        (192.0, 88.0),
    ])
    mx = DynamicMixer(tmap, total_beats=total_beats, tail_sec=7.0, seed=3303)

    # C# Hirajoshi / In-Sen tense progression (C# - D - F# - G# - A)
    roots = [37, 37, 38, 44, 42, 42, 38, 44]  # C# -> D -> G# -> F# -> D -> G#
    voicings = [
        [49, 56, 61, 62, 66],
        [49, 56, 61, 64, 68],
        [50, 57, 61, 66, 69],
        [56, 61, 63, 68, 70],
        [54, 61, 66, 68, 73],
        [54, 59, 61, 66, 69],
        [50, 57, 62, 66, 69],
        [56, 61, 62, 68, 71],
    ]

    # Intense Kokyu / Shakuhachi gambit theme (8 bars = 32 beats)
    tense_mel = [
        (0.0,  73, 2.5, 0.76), (2.5, 74, 1.5, 0.72),  # C# -> D minor-2nd bite!
        (4.0,  78, 2.0, 0.80), (6.0, 74, 2.0, 0.74),
        (8.0,  73, 1.5, 0.74), (9.5, 71, 1.5, 0.70), (11.0, 68, 1.0, 0.68),
        (12.0, 68, 3.2, 0.72),
        (16.0, 78, 2.0, 0.80), (18.0, 80, 1.5, 0.82), (19.5, 81, 0.5, 0.78),
        (20.0, 80, 2.0, 0.80), (22.0, 78, 2.0, 0.76),
        (24.0, 74, 2.5, 0.78), (26.5, 73, 1.5, 0.72),
        (28.0, 68, 3.5, 0.74),
    ]

    # Haunting suspended Sho chords across the entire piece
    for sbar in range(0, total_bars, 8):
        skey = "iwato_d" if (sbar // 8) % 2 == 1 else "tengu_fs"
        dur_s = mx.d2s(sbar * 4.0, 32.0) + 1.0
        mx.add_stereo(synth_sho_aitake(AITAKE[skey], dur_sec=dur_s, attack=2.2, release=2.8, gain=0.38, brightness=0.52),
                      mx.b2s(sbar * 4.0), reverb=0.70)

    # Low ominous Dora gong swells at phase transitions
    for gbar in (0, 16, 32):
        mx.add_stereo(synth_dora_gong(freq_hz=82.4, dur_sec=8.0, vel=0.56 if gbar == 0 else 0.74, seed=6100 + gbar),
                      mx.b2s(gbar * 4.0), reverb=0.72)

    for bar in range(total_bars):
        b0 = bar * 4.0
        r = roots[bar % 8]
        v = voicings[bar % 8]
        phase = 0 if bar < 12 else (1 if bar < 28 else (2 if bar < 44 else 0))

        # 1. Deep Jushichigen Bass Koto ominous pedal + 5th
        mx.add_mono(synth_jushichigen_bass(r, dur_sec=mx.d2s(b0, 3.8), vel=0.78 + phase * 0.06, seed=6200 + bar),
                    mx.b2s(b0), pan=-0.06, reverb=0.40)
        if phase >= 1:
            mx.add_mono(synth_jushichigen_bass(r + 7, dur_sec=mx.d2s(b0 + 2.0, 1.8), vel=0.68, seed=6300 + bar),
                        mx.b2s(b0 + 2.0), pan=-0.12, reverb=0.40)

        # 2. Dramatic Biwa Sawari fret-buzz strikes (signature thriller texture!)
        if bar % 2 == 0 or phase == 2:
            mx.add_mono(synth_biwa_sawari(r + 12, dur_sec=2.4, vel=0.68 + phase * 0.08, sawari_amt=0.66, seed=6400 + bar),
                        mx.b2s(b0), pan=-0.34, reverb=0.50)
        if phase >= 1 and bar % 2 == 1:
            mx.add_mono(synth_biwa_sawari(v[3], dur_sec=1.9, vel=0.64, sawari_amt=0.58, seed=6500 + bar),
                        mx.b2s(b0 + 2.0), pan=0.34, reverb=0.50)

        # 3. Nervous Shamisen / Koto ostinato rising with phase!
        if phase >= 1:
            steps = [0.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5] if phase == 2 else [0.0, 1.0, 1.5, 2.5, 3.0]
            for idx, st in enumerate(steps):
                n = v[idx % len(v)] + 12
                mx.play(bank, PRESETS["shamisen"], b0 + st, n, 0.42, vel=0.60 + phase * 0.10, human_ms=5.0, pan_override=-0.26)
        else:
            for st, ni in [(0.0, 0), (1.5, 2), (2.5, 3), (3.5, 1)]:
                mx.play(bank, PRESETS["koto"], b0 + st, v[ni] + 12, 1.1, vel=0.54, human_ms=9.0, pan_override=0.28)

        # 4. Ticking Buddhist Mokugyo pulse (like a fuse burning down on a Lv.9 cup!)
        for st in (0.0, 1.0, 2.0, 3.0):
            mx.add_mono(synth_mokugyo(freq_hz=415.0 if st % 2 == 0 else 448.0, vel=0.34 + phase * 0.08, seed=6600 + bar * 4 + int(st)),
                        mx.b2s(b0 + st), pan=0.26, reverb=0.44)

        # 5. Taut Noh Tsuzumi + Shime-daiko + Odaiko heartbeats
        mx.add_mono(synth_kotsuzumi(base_hz=195.0, bend_ratio=1.34, vel=0.62 + phase * 0.10, seed=6700 + bar),
                    mx.b2s(b0), pan=-0.22, reverb=0.46)
        mx.add_mono(synth_otsuzumi(vel=0.64 + phase * 0.12, seed=6800 + bar),
                    mx.b2s(b0 + 2.0), pan=0.24, reverb=0.42)
        if phase >= 1:
            mx.add_mono(synth_odaiko(freq_hz=56.0, vel=0.66 + phase * 0.12, dur_sec=1.2, seed=6900 + bar),
                        mx.b2s(b0), pan=0.0, reverb=0.38)
            for st, rim in [(0.5, True), (1.5, False), (2.5, True), (3.5, False)]:
                mx.add_mono(synth_shime_daiko(rim=rim, vel=0.58 + phase * 0.10, seed=7000 + bar * 8 + int(st * 2)),
                            mx.b2s(b0 + st), pan=-0.12 if rim else 0.12, reverb=0.34)
        if phase == 2:
            mx.add_mono(synth_odaiko(freq_hz=58.0, vel=0.76, dur_sec=1.0, seed=7100 + bar),
                        mx.b2s(b0 + 2.5), pan=0.0, reverb=0.36)

        # Accelerating Hyoshigi Kizami before each climax wave!
        if bar in (14, 30):
            add_hyoshigi_kizami(mx, mx.b2s(b0), mx.d2s(b0, 7.2), hits=12, vel_start=0.48, vel_end=0.88, pan=0.24, reverb=0.46)

    # Haunting Melodic Voices:
    # Bars 4..11: Shakuhachi suspense solo
    for bt, n, dur, v in tense_mel:
        mx.play(bank, PRESETS["shakuhachi"], 4 * 4.0 + bt, n, dur, vel=v, human_ms=13.0, pan_override=0.08)
    # Bars 16..23: Weeping Kokyu (bowed Japanese lute) + eerie Nohkan answers!
    for bt, n, dur, v in tense_mel:
        mx.add_mono(synth_kokyu_bowed(n, mx.d2s(16 * 4.0 + bt, dur), vel=v * 0.90, glide_from=-1.0, eerie=True),
                    mx.b2s(16 * 4.0 + bt), pan=-0.16, reverb=0.62, delay=0.20)
    mx.add_mono(synth_nohkan_hishigi(81, 2.2, vel=0.54, shriek=False), mx.b2s(23 * 4.0 + 1.5), pan=0.28, reverb=0.72)
    # Bars 32..39: Peak Gambit — Kokyu + Shakuhachi + Hichiriki dramatic unison!
    for bt, n, dur, v in tense_mel:
        mx.add_mono(synth_kokyu_bowed(n, mx.d2s(32 * 4.0 + bt, dur), vel=v * 0.94, glide_from=-1.0),
                    mx.b2s(32 * 4.0 + bt), pan=-0.18, reverb=0.58)
        mx.play(bank, PRESETS["shakuhachi"], 32 * 4.0 + bt, n, dur, vel=v * 0.86, human_ms=10.0, pan_override=0.18)
    mx.add_mono(synth_nohkan_hishigi(85, 2.6, vel=0.60, shriek=True), mx.b2s(39 * 4.0 + 1.0), pan=0.26, reverb=0.72)
    mx.add_mono(synth_hichiriki_embai(73, 3.2, glide_from_semitones=-2.0, vel=0.54), mx.b2s(42 * 4.0), pan=-0.22, reverb=0.68)

    stereo = mx.mixdown(
        rt60=3.1, predelay_ms=28.0, reverb_brightness=0.48, reverb_return=0.78,
        delay_beats=0.75, delay_feedback=0.38, delay_lp_hz=2300.0, delay_return=0.36,
        chorus_rate=0.24, chorus_depth_ms=4.2, chorus_return=0.28,
        warmth=0.18, width=1.20, low_shelf_db=2.8, mid_dip_db=-1.2, high_shelf_db=0.6,
        target_rms_db=-12.8, seed=3303,
    )
    return export_audio(stereo, OUT_DIR / "03_wagakki_spiritum_gambit.mp3", title="Spiritum Gambit (Pure Wagakki — Biwa, Kokyu, Sho, Tsuzumi, Shakuhachi)")


# =============================================================================
# TRACK 04: MATSURI HEARTH SHOWDOWN (火祭りの盃) — 116 BPM, 52 bars (~1:48)
# Lively Japanese festival-tavern energy for Guest Rivals (Goro / Genzo) & PvP!
# Driving Tsugaru Shamisen Yo-scale riffs, Okedo & Shime-daiko Matsuri groove,
# sparkling Kane bell, Chappa brass cymbals, soaring Shinobue & Ryuteki!
# =============================================================================
def compose_matsuri_hearth(bank: RolandBank) -> dict:
    bpm = 116.0
    total_bars = 52
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=5.0, seed=3404)

    # Bright, bold A Yo-scale Matsuri progression (A - B - D - E - F#)
    prog = [
        (45, [57, 62, 64, 69, 71]),  # A5 / Asus4
        (45, [57, 64, 69, 71, 74]),  # A Yo
        (38, [50, 57, 62, 64, 69]),  # D5
        (40, [52, 59, 64, 66, 71]),  # E5
        (42, [54, 57, 61, 66, 69]),  # F#m
        (38, [50, 57, 62, 64, 69]),  # D5
        (40, [52, 57, 59, 64, 69]),  # Esus4
        (45, [57, 64, 69, 71, 76]),  # A5
    ]

    # Blazing festive Tsugaru Shamisen ostinato (Yo pentatonic!)
    sham_a = [(0.0, 69, 0.90), (0.5, 69, 0.68), (1.0, 71, 0.84), (1.5, 74, 0.88),
              (2.0, 76, 0.90), (2.5, 74, 0.72), (3.0, 71, 0.84), (3.5, 69, 0.74)]
    sham_b = [(0.0, 74, 0.88), (0.5, 76, 0.74), (1.0, 74, 0.84), (1.5, 71, 0.80),
              (2.0, 69, 0.88), (2.5, 64, 0.72), (3.0, 69, 0.84), (3.5, 71, 0.78)]

    # Joyful, heroic Matsuri Shinobue / Ryuteki melody (8 bars = 32 beats)
    fest_mel = [
        (0.0,  81, 1.0, 0.84), (1.0, 83, 0.5, 0.78), (1.5, 86, 1.5, 0.86), (3.0, 83, 1.0, 0.80),
        (4.0,  81, 1.0, 0.82), (5.0, 76, 1.0, 0.78), (6.0, 81, 1.8, 0.82),
        (8.0,  86, 1.0, 0.86), (9.0, 88, 1.0, 0.88), (10.0, 86, 1.0, 0.84), (11.0, 83, 1.0, 0.80),
        (12.0, 81, 2.0, 0.84), (14.0, 76, 1.6, 0.78),
        (16.0, 78, 1.0, 0.82), (17.0, 81, 1.0, 0.84), (18.0, 83, 1.5, 0.86), (19.5, 81, 0.5, 0.76),
        (20.0, 86, 1.5, 0.86), (21.5, 83, 1.0, 0.80), (22.5, 81, 1.5, 0.80),
        (24.0, 76, 1.0, 0.80), (25.0, 81, 1.0, 0.84), (26.0, 83, 1.0, 0.84), (27.0, 86, 1.0, 0.86),
        (28.0, 81, 3.2, 0.86),
    ]

    for bar in range(total_bars):
        b0 = bar * 4.0
        root, chord = prog[bar % 8]
        in_intro = bar < 4
        in_taiko_solo = 28 <= bar < 36
        in_final = bar >= 36

        # 1. Driving 17-String Bass Koto
        mx.add_mono(synth_jushichigen_bass(root, dur_sec=1.7 * mx.beat_sec, vel=0.84, seed=8100 + bar),
                    b0 * mx.beat_sec, pan=-0.06, reverb=0.28)
        if not in_taiko_solo:
            mx.add_mono(synth_jushichigen_bass(root + 7, dur_sec=1.2 * mx.beat_sec, vel=0.72, seed=8200 + bar),
                        (b0 + 2.0) * mx.beat_sec, pan=-0.10, reverb=0.28)

        # 2. Tsugaru Shamisen + Bachi Tataki driving groove!
        if not in_taiko_solo or bar >= 32:
            pat = sham_a if bar % 2 == 0 else sham_b
            for st, note, vl in pat:
                mx.play(bank, PRESETS["shamisen"], b0 + st, note, 0.42, vel=vl * (0.88 if in_intro else 1.0), human_ms=5.0, pan_override=-0.24)
            mx.add_mono(synth_tsugaru_tataki(root + 12, dur_sec=0.40, vel=0.78, seed=8300 + bar),
                        b0 * mx.beat_sec, pan=-0.28, reverb=0.26)
            mx.add_mono(synth_tsugaru_tataki(root + 19, dur_sec=0.35, vel=0.68, seed=8400 + bar),
                        (b0 + 2.0) * mx.beat_sec, pan=-0.24, reverb=0.26)

        # 3. Festive Koto strums
        if not in_intro and not in_taiko_solo:
            for st in (0.0, 1.5, 3.0):
                for ci in (0, 2, 4):
                    mx.play(bank, PRESETS["koto"], b0 + st + ci * 0.04, chord[ci] + 12, 0.75, vel=0.52, human_ms=5.0, pan_override=0.30)

        # 4. Authentic Matsuri Taiko Ensemble (Odaiko + Okedo-daiko + Shime-daiko + Kane + Chappa!)
        # Odaiko pulse ('DON - - DON')
        mx.add_mono(synth_odaiko(freq_hz=55.0, vel=0.84 if in_final or in_taiko_solo else 0.74, dur_sec=1.1, seed=8500 + bar),
                    b0 * mx.beat_sec, pan=0.0, reverb=0.32)
        if not in_intro:
            mx.add_mono(synth_odaiko(freq_hz=57.0, vel=0.72, dur_sec=0.9, seed=8600 + bar),
                        (b0 + 2.5) * mx.beat_sec, pan=0.0, reverb=0.32)

        # Agile Okedo-daiko syncopated festival pattern ('do-ko-do-ko')
        okedo_pat = [(0.0, False, 0.76), (0.5, True, 0.56), (1.0, False, 0.72), (1.5, False, 0.68),
                     (2.0, False, 0.78), (2.5, True, 0.58), (3.0, False, 0.74), (3.5, False, 0.72)]
        for st, rim, vl in okedo_pat:
            mx.add_mono(synth_okedo_daiko(freq_hz=152.0 if not rim else 166.0, rim=rim, vel=vl * (1.08 if in_taiko_solo else 0.90), seed=8700 + bar * 8 + int(st * 2)),
                        (b0 + st) * mx.beat_sec, pan=-0.16 if not rim else 0.18, reverb=0.28)

        # Classic Japanese Matsuri Atarigane / Kane Bell ('chan-chiki-chan-chiki')
        if not in_intro:
            for st, acc in [(0.0, True), (0.5, False), (1.0, True), (1.5, False), (2.0, True), (2.5, False), (3.0, True), (3.5, False)]:
                mx.add_mono(synth_kane_bell(accent=acc, vel=0.44 if acc else 0.30, pitch_scale=1.02, seed=8800 + bar * 8 + int(st * 2)),
                            (b0 + st) * mx.beat_sec, pan=0.34, reverb=0.36)

        # Crisp Chappa brass hand cymbals on accents (final & taiko solo!)
        if in_taiko_solo or in_final:
            for st, op in [(1.0, False), (2.0, True), (3.0, False), (3.5, False)]:
                mx.add_mono(synth_chappa(open_cym=op, vel=0.52, seed=8900 + bar * 8 + int(st * 2)),
                            (b0 + st) * mx.beat_sec, pan=-0.34, reverb=0.34)

        # Kotsuzumi fill every 4th bar
        if bar % 4 == 3:
            for st, hz in [(2.5, 220.0), (3.0, 240.0), (3.5, 265.0)]:
                mx.add_mono(synth_kotsuzumi(base_hz=hz, bend_ratio=1.28, vel=0.70, seed=9000 + bar * 4 + int(st)),
                            (b0 + st) * mx.beat_sec, pan=0.22, reverb=0.36)

    # Festival Flute Melodies (Shinobue & Ryuteki!)
    for start_bar, use_ryuteki in [(4, False), (12, True), (20, False), (36, True), (44, False)]:
        for bt, n, dur, v in fest_mel:
            if use_ryuteki:
                mx.add_mono(synth_ryuteki(n, dur * mx.beat_sec, vel=v * 0.90, glide_from=-1.0), (start_bar * 4.0 + bt) * mx.beat_sec, pan=0.14, reverb=0.44)
                mx.play(bank, PRESETS["shinobue"], start_bar * 4.0 + bt, n, dur, vel=v * 0.56, human_ms=7.0, pan_override=-0.14)
            else:
                mx.play(bank, PRESETS["shinobue"], start_bar * 4.0 + bt, n, dur, vel=v, human_ms=7.0, pan_override=0.12)
                if start_bar >= 36:
                    mx.play(bank, PRESETS["shakuhachi"], start_bar * 4.0 + bt, n - 12, dur, vel=v * 0.72, human_ms=9.0, pan_override=-0.16)

    stereo = mx.mixdown(
        rt60=1.7, predelay_ms=16.0, reverb_brightness=0.64, reverb_return=0.48,
        delay_beats=0.5, delay_feedback=0.22, delay_lp_hz=3200.0, delay_return=0.18,
        chorus_rate=0.32, chorus_depth_ms=2.2, chorus_return=0.16,
        warmth=0.16, width=1.18, low_shelf_db=2.8, mid_dip_db=-1.0, high_shelf_db=1.2,
        target_rms_db=-11.8, seed=3404,
    )
    return export_audio(stereo, OUT_DIR / "04_wagakki_matsuri_hearth.mp3", title="Matsuri Hearth Showdown (Pure Wagakki — Shamisen, Taiko, Kane, Shinobue)")


# =============================================================================
# TRACK 05: BLOOD MOON ALL-IN (紅月大勝負) — Jo-Ha-Kyu 124 -> 140 BPM
# Stage 2-3 Escalation, Co-Op Boss Raid (Awakened Keeper / Shogun) & PvP Final 2!
# Full Kumi-Daiko thunder, blazing virtuoso Tsugaru Shamisen 16ths, Biwa war
# slashes, fierce Shakuhachi & Nohkan cries, Dora gong swells, Hyoshigi Kizami!
# =============================================================================
def compose_bloodmoon_all_in(bank: RolandBank) -> dict:
    total_bars = 56
    total_beats = total_bars * 4.0
    tmap = TempoMap([
        (0.0,   124.0),
        (64.0,  130.0),
        (128.0, 138.0),
        (192.0, 140.0),
        (216.0, 132.0),
        (224.0, 124.0),
    ])
    mx = DynamicMixer(tmap, total_beats=total_beats, tail_sec=6.0, seed=3505)

    # D In-Sen heroic dark boss progression (D - Eb - G - A - Bb - C)
    roots = [38, 38, 39, 45, 34, 36, 43, 45]
    voicings = [
        [50, 57, 62, 63, 67],
        [50, 57, 62, 65, 69],
        [51, 58, 62, 67, 70],
        [52, 57, 62, 64, 67],
        [46, 53, 57, 62, 65],
        [48, 55, 60, 62, 67],
        [50, 55, 58, 62, 67],
        [52, 57, 61, 64, 69],
    ]

    # Fierce Tsugaru Shamisen 8th/16th shred run!
    shred_1 = [(0.0, 62), (0.25, 63), (0.5, 62), (0.75, 57), (1.0, 62), (1.5, 67),
               (2.0, 69), (2.25, 67), (2.5, 63), (2.75, 62), (3.0, 69), (3.5, 74)]
    shred_2 = [(0.0, 74), (0.5, 75), (1.0, 74), (1.5, 72), (2.0, 69), (2.25, 67),
               (2.5, 63), (2.75, 62), (3.0, 67), (3.5, 69)]

    # Epic All-In Lead Theme (Shakuhachi + Kokyu + Ryuteki)
    climax_mel = [
        (0.0,  74, 1.5, 0.88), (1.5, 75, 0.5, 0.82), (2.0, 79, 2.0, 0.90),
        (4.0,  81, 1.5, 0.92), (5.5, 79, 0.5, 0.84), (6.0, 77, 1.0, 0.86), (7.0, 75, 1.0, 0.84),
        (8.0,  74, 2.0, 0.88), (10.0, 72, 1.0, 0.82), (11.0, 69, 1.0, 0.80),
        (12.0, 74, 1.5, 0.86), (13.5, 77, 1.0, 0.86), (14.5, 81, 1.5, 0.90),
        (16.0, 82, 2.0, 0.92), (18.0, 81, 1.0, 0.88), (19.0, 79, 1.0, 0.86),
        (20.0, 77, 1.5, 0.88), (21.5, 75, 1.0, 0.84), (22.5, 74, 1.5, 0.86),
        (24.0, 79, 1.5, 0.90), (25.5, 81, 1.0, 0.90), (26.5, 86, 1.5, 0.94),
        (28.0, 81, 3.2, 0.92),
    ]

    # Dramatic Dora war gongs & Bonsho strikes at major drops
    for gbar in (0, 16, 32, 48):
        mx.add_stereo(synth_dora_gong(freq_hz=92.5, dur_sec=7.5, vel=0.80, seed=9100 + gbar), mx.b2s(gbar * 4.0), reverb=0.64)
    mx.add_stereo(synth_bonsho_bell(freq_hz=73.42, dur_sec=9.0, gain=0.36), mx.b2s(32 * 4.0), reverb=0.72)

    for bar in range(total_bars):
        b0 = bar * 4.0
        r = roots[bar % 8]
        v = voicings[bar % 8]
        in_buildup = bar < 8
        in_storm = 16 <= bar < 32
        in_peak = 32 <= bar < 48

        # 1. Thunderous Jushichigen Bass Koto driving 8ths
        mx.add_mono(synth_jushichigen_bass(r, dur_sec=mx.d2s(b0, 1.9), vel=0.88, seed=9200 + bar),
                    mx.b2s(b0), pan=-0.06, reverb=0.26)
        mx.add_mono(synth_jushichigen_bass(r, dur_sec=mx.d2s(b0 + 2.0, 1.8), vel=0.82, seed=9300 + bar),
                    mx.b2s(b0 + 2.0), pan=-0.08, reverb=0.26)

        # 2. Blazing Virtuoso Tsugaru Shamisen + Biwa Power Slashes!
        pat = shred_1 if bar % 2 == 0 else shred_2
        for st, note in pat:
            mx.play(bank, PRESETS["shamisen"], b0 + st, note, 0.34, vel=0.86 if not in_buildup else 0.72, human_ms=4.0, pan_override=-0.22)
        mx.add_mono(synth_tsugaru_tataki(r + 12, dur_sec=0.36, vel=0.86, seed=9400 + bar), mx.b2s(b0), pan=-0.28, reverb=0.24)
        mx.add_mono(synth_biwa_sawari(r + 12, dur_sec=1.6, vel=0.78 if in_peak else 0.64, sawari_amt=0.72, seed=9500 + bar),
                    mx.b2s(b0), pan=0.34, reverb=0.38)

        # 3. Full Kumi-Daiko War Percussion (Odaiko + Okedo + Shime-daiko + Otsuzumi + Chappa!)
        for st, vl in [(0.0, 0.92), (1.5, 0.74), (2.0, 0.86), (3.0, 0.80)]:
            if in_buildup and st in (1.5, 3.0):
                continue
            mx.add_mono(synth_odaiko(freq_hz=54.0, vel=vl, dur_sec=0.95, seed=9600 + bar * 4 + int(st)),
                        mx.b2s(b0 + st), pan=0.0, reverb=0.30)

        for st in (0.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5):
            rim = (st in (0.5, 2.5))
            mx.add_mono(synth_shime_daiko(rim=rim, vel=0.78 if not rim else 0.62, pitch_scale=1.06, seed=9700 + bar * 8 + int(st * 2)),
                        mx.b2s(b0 + st), pan=0.16 if rim else -0.14, reverb=0.26)
            if in_storm or in_peak:
                mx.add_mono(synth_okedo_daiko(freq_hz=150.0, rim=(st in (1.5, 3.5)), vel=0.74, seed=9800 + bar * 8 + int(st * 2)),
                            mx.b2s(b0 + st), pan=-0.22 if st % 1 == 0 else 0.22, reverb=0.26)

        # Sharp Otsuzumi + Chappa war shimmer on beats 2 & 4
        mx.add_mono(synth_otsuzumi(vel=0.82, seed=9900 + bar), mx.b2s(b0 + 1.0), pan=0.28, reverb=0.30)
        mx.add_mono(synth_otsuzumi(vel=0.86, seed=9950 + bar), mx.b2s(b0 + 3.0), pan=0.28, reverb=0.30)
        if in_storm or in_peak:
            mx.add_mono(synth_chappa(open_cym=True, vel=0.58, seed=10000 + bar), mx.b2s(b0 + 2.0), pan=-0.34, reverb=0.34)
            mx.add_mono(synth_kane_bell(accent=True, vel=0.46, seed=10050 + bar), mx.b2s(b0 + 0.0), pan=0.36, reverb=0.32)
            mx.add_mono(synth_kane_bell(accent=False, vel=0.36, seed=10080 + bar), mx.b2s(b0 + 2.0), pan=0.36, reverb=0.32)

        # Accelerating Hyoshigi Kizami into Peak drops!
        if bar in (6, 30):
            add_hyoshigi_kizami(mx, mx.b2s(b0), mx.d2s(b0, 7.2), hits=14, vel_start=0.55, vel_end=0.96, pan=0.20, reverb=0.38)

        # Rapid Koto tremolos in peak climax
        if in_peak:
            for st in (0.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5):
                mx.play(bank, PRESETS["koto"], b0 + st, v[int(st * 2) % len(v)] + 12, 0.55, vel=0.62, human_ms=4.0, pan_override=0.32)

    # Heroic Melodic Firepower:
    # Bars 8..15: Fierce Shakuhachi lead
    for bt, n, dur, v in climax_mel:
        mx.play(bank, PRESETS["shakuhachi"], 8 * 4.0 + bt, n, dur, vel=v, human_ms=8.0, pan_override=0.06)
    # Bars 16..23: Ryuteki + Kokyu soaring battle duet
    for bt, n, dur, v in climax_mel:
        mx.add_mono(synth_ryuteki(n, mx.d2s(16 * 4.0 + bt, dur), vel=v * 0.92, glide_from=-1.0), mx.b2s(16 * 4.0 + bt), pan=0.16, reverb=0.46)
        mx.add_mono(synth_kokyu_bowed(n - 12, mx.d2s(16 * 4.0 + bt, dur), vel=v * 0.82), mx.b2s(16 * 4.0 + bt), pan=-0.18, reverb=0.48)
    # Bars 32..39 & 40..47: FULL WAGAKKI ALL-IN CLIMAX (Shakuhachi + Ryuteki + Kokyu + Nohkan Hishigi!)
    for start_bar in (32, 40):
        for bt, n, dur, v in climax_mel:
            mx.play(bank, PRESETS["shakuhachi"], start_bar * 4.0 + bt, n, dur, vel=v * 0.96, human_ms=7.0, pan_override=-0.12)
            mx.add_mono(synth_ryuteki(n, mx.d2s(start_bar * 4.0 + bt, dur), vel=v * 0.88, glide_from=-1.0), mx.b2s(start_bar * 4.0 + bt), pan=0.18, reverb=0.48)
            mx.add_mono(synth_kokyu_bowed(n - 12, mx.d2s(start_bar * 4.0 + bt, dur), vel=v * 0.78), mx.b2s(start_bar * 4.0 + bt), pan=-0.22, reverb=0.46)
    mx.add_mono(synth_nohkan_hishigi(86, 2.2, vel=0.68, shriek=True), mx.b2s(31 * 4.0 + 2.0), pan=0.24, reverb=0.64)
    mx.add_mono(synth_nohkan_hishigi(86, 2.4, vel=0.68, shriek=True), mx.b2s(47 * 4.0 + 2.0), pan=-0.24, reverb=0.64)
    mx.add_mono(synth_hichiriki_embai(74, 3.0, glide_from_semitones=-2.0, vel=0.62), mx.b2s(48 * 4.0), pan=0.14, reverb=0.62)

    stereo = mx.mixdown(
        rt60=2.1, predelay_ms=18.0, reverb_brightness=0.58, reverb_return=0.52,
        delay_beats=0.5, delay_feedback=0.26, delay_lp_hz=2800.0, delay_return=0.22,
        chorus_rate=0.30, chorus_depth_ms=2.8, chorus_return=0.18,
        warmth=0.18, width=1.22, low_shelf_db=3.2, mid_dip_db=-1.0, high_shelf_db=1.2,
        target_rms_db=-11.2, seed=3505,
    )
    return export_audio(stereo, OUT_DIR / "05_wagakki_bloodmoon_all_in.mp3", title="Blood Moon All-In (Pure Wagakki — Kumi-Daiko, Tsugaru Shamisen, Shakuhachi, Nohkan)")


# =============================================================================
# TRACK 06: MIDNIGHT KANPAI (真夜中の乾杯) — 70 BPM, 36 bars (~2:03)
# Luminous, heartfelt celebration for True Ending, Secret Midnight Pact,
# Co-Op Squad Victory, and Reliquary Unboxing!
# Sho sanctuary halo, cascading Koto + Oshide, singing Kokyu & Shakuhachi duet,
# warm Jushichigen bass, Kagura-suzu bells & Orin crystal singing bowls!
# =============================================================================
def compose_midnight_kanpai(bank: RolandBank) -> dict:
    bpm = 70.0
    total_bars = 36
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=8.5, seed=3606)

    # Radiant G Yo / Ritsu noble celebratory progression (G - A - B - D - E)
    prog = [
        (43, [55, 62, 67, 69, 74], "ichi_d"),  # G add9
        (40, [52, 59, 64, 67, 71], "ichi_d"),  # Em7
        (36, [48, 55, 60, 62, 67], "ichi_d"),  # C add9
        (38, [50, 57, 62, 64, 69], "ichi_d"),  # D sus4
        (43, [55, 62, 67, 71, 74], "ichi_d"),  # G maj
        (45, [57, 64, 67, 71, 74], "ichi_d"),  # Am7(11)
        (36, [48, 55, 62, 64, 67], "ichi_d"),  # C maj9
        (38, [50, 57, 62, 66, 69], "ichi_d"),  # D -> G
    ]

    mel_toast = [
        (0.0,  74, 2.0, 0.74), (2.0, 76, 1.0, 0.70), (3.0, 79, 1.0, 0.76),
        (4.0,  83, 2.5, 0.80), (6.5, 81, 1.5, 0.74),
        (8.0,  79, 2.0, 0.78), (10.0, 76, 1.5, 0.72), (11.5, 74, 0.5, 0.68),
        (12.0, 74, 3.2, 0.74),
        (16.0, 79, 2.0, 0.80), (18.0, 81, 1.5, 0.82), (19.5, 83, 0.5, 0.78),
        (20.0, 86, 2.5, 0.84), (22.5, 83, 1.5, 0.78),
        (24.0, 81, 2.0, 0.80), (26.0, 79, 2.0, 0.78),
        (28.0, 76, 1.5, 0.74), (29.5, 74, 2.2, 0.76),
    ]

    # Crystalline Orin altar bowls & celebratory Kagura-suzu bells
    for obar, freq in [(0, 587.33), (8, 783.99), (16, 587.33), (24, 783.99), (32, 587.33)]:
        mx.add_stereo(synth_orin_bowl(freq_hz=freq, dur_sec=8.0, vel=0.54), obar * 4.0 * mx.beat_sec, reverb=0.78)
    for sbar in (0, 7, 15, 23, 31, 35):
        mx.add_stereo(synth_kagura_suzu(dur_sec=1.6, shakes=4, vel=0.46, seed=11100 + sbar), (sbar * 4.0 + 2.5) * mx.beat_sec, reverb=0.74)

    # Golden Sho sanctuary halo throughout
    for sbar in range(0, total_bars, 4):
        mx.add_stereo(synth_sho_aitake(AITAKE["ichi_d"], dur_sec=14.8, attack=2.4, release=3.2, gain=0.44, brightness=0.64),
                      sbar * 4.0 * mx.beat_sec, reverb=0.72)

    arp = [0, 1, 2, 3, 4, 3, 2, 1]
    for bar in range(total_bars):
        b0 = bar * 4.0
        root, v, _ = prog[bar % 8]
        in_outro = bar >= 32

        # 1. Warm Jushichigen Bass Koto
        mx.add_mono(synth_jushichigen_bass(root, dur_sec=4.2 * mx.beat_sec, vel=0.74 if not in_outro else 0.62, seed=11200 + bar),
                    b0 * mx.beat_sec, pan=-0.08, reverb=0.48)

        # 2. Sparkling 13-String Koto harp-like cascade + Oshide glow
        for step, idx in enumerate(arp):
            if in_outro and bar == 35 and step >= 5:
                continue
            mx.play(bank, PRESETS["koto"], b0 + step * 0.5, v[idx] + 12, 1.65,
                    vel=(0.66 if step % 2 == 0 else 0.52) * (0.82 if in_outro else 1.0),
                    human_ms=11.0, pan_override=-0.28 if step % 2 == 0 else 0.28)
        if bar % 2 == 1:
            mx.add_mono(synth_koto_oshide(v[2] + 12, bend_semitones=1.0, dur_sec=2.4, vel=0.62),
                        (b0 + 2.0) * mx.beat_sec, pan=0.32, reverb=0.62)

        # Shimmering Koto glissando into chorus lifts!
        if bar in (7, 15, 23):
            for gi, gn in enumerate([55, 62, 64, 67, 69, 71, 74, 76, 79, 81, 83, 86]):
                mx.play(bank, PRESETS["koto"], b0 + 2.2 + gi * 0.14, gn, 1.9, vel=0.46 + gi * 0.02, human_ms=5.0)

        # 3. Gentle celebratory Kotsuzumi + soft warm Kokyu pad
        if 8 <= bar < 32:
            mx.add_mono(synth_kotsuzumi(base_hz=210.0, bend_ratio=1.24, vel=0.46, seed=11300 + bar),
                        (b0 + 0.0) * mx.beat_sec, pan=-0.20, reverb=0.56)
            mx.add_mono(synth_kotsuzumi(base_hz=228.0, bend_ratio=1.20, vel=0.42, seed=11400 + bar),
                        (b0 + 2.5) * mx.beat_sec, pan=-0.16, reverb=0.56)
            mx.add_mono(synth_kokyu_bowed(v[1], 4.0 * mx.beat_sec, vel=0.44, glide_from=-1.0, seed=11500 + bar),
                        b0 * mx.beat_sec, pan=-0.28, reverb=0.66)

    # Emotional Duets:
    # Bars 4..11: Warm Shakuhachi solo
    for bt, n, dur, v in mel_toast:
        mx.play(bank, PRESETS["shakuhachi"], 4 * 4.0 + bt, n, dur, vel=v, human_ms=13.0, pan_override=0.06)
    # Bars 12..19: Singing Kokyu + Ryuteki harmony
    for bt, n, dur, v in mel_toast:
        mx.add_mono(synth_kokyu_bowed(n, dur * mx.beat_sec, vel=v * 0.88, glide_from=-1.0), (12 * 4.0 + bt) * mx.beat_sec, pan=-0.14, reverb=0.66, delay=0.20)
        mx.add_mono(synth_ryuteki(n, dur * mx.beat_sec, vel=v * 0.68, glide_from=-1.0), (12 * 4.0 + bt) * mx.beat_sec, pan=0.16, reverb=0.66)
    # Bars 24..31: Radiant full celebration (Shakuhachi + Kokyu + Ryuteki)
    for bt, n, dur, v in mel_toast:
        mx.play(bank, PRESETS["shakuhachi"], 24 * 4.0 + bt, n, dur, vel=v * 0.90, human_ms=12.0, pan_override=-0.10)
        mx.add_mono(synth_ryuteki(n, dur * mx.beat_sec, vel=v * 0.82, glide_from=-1.0), (24 * 4.0 + bt) * mx.beat_sec, pan=0.18, reverb=0.68)
        mx.add_mono(synth_kokyu_bowed(n - 12, dur * mx.beat_sec, vel=v * 0.72), (24 * 4.0 + bt) * mx.beat_sec, pan=-0.22, reverb=0.64)

    stereo = mx.mixdown(
        rt60=3.4, predelay_ms=30.0, reverb_brightness=0.58, reverb_return=0.82,
        delay_beats=0.75, delay_feedback=0.36, delay_lp_hz=2600.0, delay_return=0.36,
        chorus_rate=0.26, chorus_depth_ms=4.0, chorus_return=0.30,
        warmth=0.18, width=1.22, low_shelf_db=2.4, mid_dip_db=-1.0, high_shelf_db=1.0,
        target_rms_db=-13.8, seed=3606,
    )
    return export_audio(stereo, OUT_DIR / "06_wagakki_midnight_kanpai.mp3", title="Midnight Kanpai (Pure Wagakki — Sho, Koto, Shakuhachi, Kokyu, Kagura-suzu)")


def main():
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    bank = RolandBank()
    print(f"Rendering 6 Pure Classical Japanese Wagakki Minigame OSTs -> {OUT_DIR} ...")
    tracks = [
        ("01 Lantern Shrine Parlor (Calm / Lobby)",      "01_wagakki_lantern_parlor.mp3",    "78 BPM · D Miyako-bushi",  "Koto, Jushichigen, Shakuhachi, Ryuteki, Kotsuzumi, Otsuzumi, Sho, Kagura-suzu", compose_lantern_parlor),
        ("02 Kitsune's Sleight (Tipsy / Mind-Games)",    "02_wagakki_kitsune_trickster.mp3", "106 BPM · E In-Sen / Yo",  "Tsugaru Shamisen (+ Tataki), Kotsuzumi, Otsuzumi, Shime-daiko, Hyoshigi, Shinobue, Shakuhachi", compose_kitsune_trickster),
        ("03 Spiritum Gambit (High Stakes / Tension)",   "03_wagakki_spiritum_gambit.mp3",   "88→116 BPM · C# Hirajoshi","Biwa Sawari, Kokyu, Sho, Shakuhachi, Nohkan, Hichiriki, Mokugyo, Otsuzumi, Hyoshigi Kizami", compose_spiritum_gambit),
        ("04 Matsuri Hearth Showdown (Rivals / PvP)",    "04_wagakki_matsuri_hearth.mp3",    "116 BPM · A Yo Matsuri",   "Tsugaru Shamisen, Odaiko, Okedo-daiko, Kane Bell, Chappa, Kotsuzumi, Shinobue, Ryuteki", compose_matsuri_hearth),
        ("05 Blood Moon All-In (Escalation / Co-Op Boss)","05_wagakki_bloodmoon_all_in.mp3",  "124→140 BPM · D In-Sen",   "Full Kumi-Daiko (Odaiko/Okedo/Shime), Virtuoso Tsugaru Shamisen, Biwa, Shakuhachi, Nohkan, Dora", compose_bloodmoon_all_in),
        ("06 Midnight Kanpai (True / Secret Endings)",   "06_wagakki_midnight_kanpai.mp3",   "70 BPM · G Yo / Ritsu",    "Sho Halo, Cascading Koto (+ Oshide), Kokyu, Shakuhachi, Ryuteki, Jushichigen, Orin, Kagura-suzu", compose_midnight_kanpai),
    ]
    manifest = []
    force = "--force" in sys.argv
    cached_meta = {
        "01_wagakki_lantern_parlor.mp3":    {"duration_sec": 123.08, "rms_db": -11.11, "peak_db": -1.01},
        "02_wagakki_kitsune_trickster.mp3": {"duration_sec": 108.68, "rms_db": -10.54, "peak_db": -1.0},
    }
    for label, fname, tempo, instruments, fn in tracks:
        mp3_path = OUT_DIR / fname
        if (not force) and mp3_path.exists() and mp3_path.stat().st_size > 100_000 and fname in cached_meta:
            info = dict(cached_meta[fname])
            info["size_kb"] = round(mp3_path.stat().st_size / 1024.0, 1)
            info["label"] = label
            info["file"] = fname
            info["tempo"] = tempo
            info["instruments"] = instruments
            info["render_sec"] = 0.0
            manifest.append(info)
            print(f"  -> Skipping already-rendered {label} ({info['size_kb']} KB)", flush=True)
            continue
        t0 = time.time()
        print(f"  -> Rendering {label}...", flush=True)
        info = fn(bank)
        dt = time.time() - t0
        info["label"] = label
        info["file"] = fname
        info["tempo"] = tempo
        info["instruments"] = instruments
        info["render_sec"] = round(dt, 1)
        manifest.append(info)
        print(f"     DONE in {dt:.1f}s | dur={info['duration_sec']}s | {info['size_kb']} KB | RMS={info['rms_db']} dB | Peak={info['peak_db']} dB", flush=True)

    (OUT_DIR / "manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print(f"\nALL 6 PURE WAGAKKI MINIGAME TRACKS RENDERED -> {OUT_DIR / 'manifest.json'}")


if __name__ == "__main__":
    main()
