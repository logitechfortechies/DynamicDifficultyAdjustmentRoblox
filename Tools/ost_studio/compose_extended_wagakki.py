"""
100% PURE TRADITIONAL JAPANESE CLASSICAL (WAGAKKI) EXTENDED CORE OST PACK
For: The Last Noobian — Sanctuary Lobby, Gacha / Reliquary & Ward/Highway Combat
Designed to seamlessly switch with or extend the existing OSTs in-game!
Output directory: audio/ost_wagakki_extended/

ZERO Western instruments! Exclusively authentic Japanese classical instruments:
  Tsugaru Shamisen (+ Tataki bachi slap), 13-String Koto (+ Oshide bends & glissandos),
  17-String Jushichigen Bass Koto, Biwa (Sawari buzz), Kokyu (bowed spike lute),
  Shakuhachi, Ryuteki, Shinobue, Nohkan (+ Hishigi), Hichiriki (Embai), Sho (Aitake),
  Horagai (Samurai Conch Horn), Kotsuzumi & Otsuzumi (Noh drums), Odaiko, Okedo-daiko,
  Shime-daiko, Hyoshigi (+ Kizami), Kagura-suzu, Orin, Kane, Chappa, Dora, Mokugyo.

6 Seamless-Looping Tracks (2 per Pillar: Lobby, Gacha, Combat):
  01_ext_wagakki_lobby_courtyard.mp3   — Sanctuary Lantern Courtyard (Lobby Main, 80 BPM, ~2:24)
  02_ext_wagakki_lobby_market.mp3      — Shimokawa Night Market      (Lobby Alt / Trade, 96 BPM, ~2:10)
  03_ext_wagakki_gacha_reliquary.mp3   — Reliquary of Golden Seals   (Gacha Main, 94 BPM, ~2:12)
  04_ext_wagakki_gacha_fever.mp3       — Kitsune's Fortune Fever     (Gacha Multi / Fever, 114 BPM, ~2:06)
  05_ext_wagakki_combat_ambush.mp3     — Steel & Bamboo Ambush       (Combat Jo-Ha-Kyu 112->136 BPM, ~2:18)
  06_ext_wagakki_combat_hyakki.mp3     — Hyakki Yagyo Storm          (Horde / All-Out Combat, 138 BPM, ~2:14)
"""

from __future__ import annotations

import json
import sys
import time
from pathlib import Path

THIS_DIR = Path(__file__).resolve().parent
ROOT = THIS_DIR.parent.parent
OUT_DIR = ROOT / "audio" / "ost_wagakki_extended"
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
# 01 [LOBBY MAIN]: SANCTUARY LANTERN COURTYARD (聖域の灯火) — 80 BPM, 48 bars (~2:24)
# Warm, noble, welcoming Hokkaido sanctuary courtyard theme!
# Cascading 13-string Koto (+ Oshide), velvety Jushichigen bass, lyrical
# Shakuhachi & Ryuteki flute duet, weeping warm Kokyu, gentle Kotsuzumi pulse,
# radiant Sho sanctuary halos, Orin bowls & Kagura-suzu wind-chime shimmers.
# =============================================================================
def compose_lobby_courtyard(bank: RolandBank) -> dict:
    bpm = 80.0
    total_bars = 48
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=8.0, seed=4101)

    # Gentle northern snow-mist breeze & soft eaves drizzle
    mx.add_stereo(synth_rain_bed(mx.loop_sec, gain=0.016, dark=False, seed=411), 0.0, reverb=0.14)

    # Warm E Ritsu / Yo sanctuary progression (Em9 - Cmaj9 - G6 - Dsus4 - Bm7)
    prog_A = [
        (40, [52, 59, 64, 67, 71], "hyojo_e"),  # Em9
        (36, [48, 55, 60, 62, 67], "ichi_d"),   # Cmaj9 (warm hearth!)
        (43, [55, 62, 64, 67, 71], "ichi_d"),   # G6
        (38, [50, 57, 62, 64, 69], "ichi_d"),   # Dsus4
        (40, [52, 59, 64, 66, 71], "hyojo_e"),  # Em(add9)
        (45, [57, 64, 67, 71, 74], "oshiki_a"), # Am11
        (36, [48, 55, 62, 64, 67], "ichi_d"),   # Cmaj9
        (47, [54, 59, 64, 66, 71], "hyojo_e"),  # Bsus4 -> Em
    ]
    prog_B = [
        (36, [48, 55, 60, 64, 67], "ichi_d"),   # C
        (38, [50, 57, 62, 66, 69], "ichi_d"),   # D
        (43, [55, 62, 67, 71, 74], "ichi_d"),   # G
        (40, [52, 59, 64, 67, 71], "hyojo_e"),  # Em
        (45, [57, 64, 69, 71, 76], "oshiki_a"), # Am9
        (36, [48, 55, 60, 62, 67], "ichi_d"),   # Csus2
        (38, [50, 57, 62, 64, 69], "ichi_d"),   # Dsus4
        (38, [50, 57, 62, 66, 69], "ichi_d"),   # D
    ]

    mel_A = [
        (0.0,  76, 2.0, 0.74), (2.0, 79, 1.0, 0.70), (3.0, 81, 1.0, 0.74),
        (4.0,  83, 2.5, 0.78), (6.5, 79, 1.5, 0.70),
        (8.0,  79, 2.0, 0.74), (10.0, 76, 1.5, 0.68), (11.5, 74, 0.5, 0.64),
        (12.0, 74, 3.2, 0.70),
        (16.0, 76, 1.5, 0.74), (17.5, 79, 1.5, 0.76), (19.0, 83, 1.0, 0.78),
        (20.0, 86, 2.5, 0.80), (22.5, 83, 1.5, 0.74),
        (24.0, 81, 2.0, 0.76), (26.0, 79, 1.5, 0.72), (27.5, 76, 0.5, 0.68),
        (28.0, 74, 2.0, 0.70), (30.0, 71, 1.8, 0.66),
    ]
    mel_B = [
        (0.0,  79, 2.5, 0.76), (2.5, 81, 1.5, 0.74),
        (4.0,  83, 2.0, 0.80), (6.0, 86, 2.0, 0.82),
        (8.0,  88, 2.5, 0.82), (10.5, 86, 1.5, 0.76),
        (12.0, 83, 3.2, 0.76),
        (16.0, 81, 2.0, 0.78), (18.0, 79, 2.0, 0.74),
        (20.0, 76, 2.0, 0.74), (22.0, 79, 2.0, 0.76),
        (24.0, 81, 2.5, 0.78), (26.5, 79, 1.5, 0.72),
        (28.0, 74, 3.2, 0.72),
    ]

    # Distant sacred temple bell & warm Orin bowls
    for bbar in (0, 24, 40):
        mx.add_stereo(synth_bonsho_bell(freq_hz=82.41, dur_sec=10.5, gain=0.22), bbar * 4.0 * mx.beat_sec, reverb=0.76)
    for obar, freq in [(0, 659.25), (16, 587.33), (32, 659.25), (44, 783.99)]:
        mx.add_stereo(synth_orin_bowl(freq_hz=freq, dur_sec=7.5, vel=0.46), obar * 4.0 * mx.beat_sec, reverb=0.76)
    for sbar in (7, 15, 23, 31, 39, 47):
        mx.add_stereo(synth_kagura_suzu(dur_sec=1.5, shakes=3, vel=0.38, seed=410 + sbar), (sbar * 4.0 + 3.0) * mx.beat_sec, reverb=0.72)

    # Breathing Gagaku Sho sanctuary halos
    for sbar in range(0, total_bars, 4):
        skey = "hyojo_e" if (sbar % 8 == 0) else "ichi_d"
        mx.add_stereo(synth_sho_aitake(AITAKE[skey], dur_sec=13.5, attack=2.2, release=3.0, gain=0.38, brightness=0.60),
                      sbar * 4.0 * mx.beat_sec, reverb=0.68)

    arp1 = [0, 1, 2, 4, 3, 2, 1, 3]
    arp2 = [0, 2, 3, 4, 2, 3, 1, 2]
    for bar in range(total_bars):
        b0 = bar * 4.0
        in_intro = bar < 8
        in_b = 24 <= bar < 32
        in_zen = 32 <= bar < 40
        in_outro = bar >= 40
        root, v, _ = prog_B[bar - 24] if in_b else prog_A[bar % 8]

        # 1. Warm Jushichigen Bass Koto
        mx.add_mono(synth_jushichigen_bass(root, dur_sec=3.8 * mx.beat_sec, vel=0.72 if not in_intro else 0.62, seed=4100 + bar),
                    b0 * mx.beat_sec, pan=-0.08, reverb=0.44)
        if not in_intro and not in_zen:
            mx.add_mono(synth_jushichigen_bass(root + 7, dur_sec=1.6 * mx.beat_sec, vel=0.56, seed=4200 + bar),
                        (b0 + 2.5) * mx.beat_sec, pan=-0.14, reverb=0.44)

        # 2. 13-String Koto sparkling courtyard arpeggios + Oshide
        if not in_zen:
            pat = arp1 if bar % 2 == 0 else arp2
            sc = 0.82 if (in_intro or in_outro) else 1.0
            for step, idx in enumerate(pat):
                mx.play(bank, PRESETS["koto"], b0 + step * 0.5, v[idx] + 12, 1.5,
                        vel=(0.66 if step % 2 == 0 else 0.52) * sc, human_ms=11.0,
                        pan_override=-0.28 if step % 2 == 0 else 0.30)
            if bar % 2 == 1:
                mx.add_mono(synth_koto_oshide(v[2] + 12, bend_semitones=1.0, dur_sec=2.3, vel=0.60),
                            (b0 + 2.0) * mx.beat_sec, pan=0.34, reverb=0.58)
            if bar in (7, 23, 39):
                for gi, gn in enumerate([52, 59, 62, 64, 67, 69, 71, 74, 76, 79, 83, 86]):
                    mx.play(bank, PRESETS["koto"], b0 + 2.3 + gi * 0.12, gn, 1.7, vel=0.46 + gi * 0.02, human_ms=5.0)
        else:
            # Zen Garden Interlude (bars 32..39): Koto Oshide + soft Biwa + Mokugyo + Shakuhachi
            mx.add_mono(synth_koto_oshide(v[2] + 12, bend_semitones=1.0, dur_sec=2.8, vel=0.58), (b0 + 0.5) * mx.beat_sec, pan=0.30, reverb=0.64)
            mx.add_mono(synth_biwa_sawari(v[0], dur_sec=2.4, vel=0.46, sawari_amt=0.34), (b0 + 2.0) * mx.beat_sec, pan=-0.34, reverb=0.60)
            for mt in (0.0, 2.0):
                mx.add_mono(synth_mokugyo(freq_hz=390.0 if mt == 0 else 420.0, vel=0.26), (b0 + mt) * mx.beat_sec, pan=0.24, reverb=0.60)

        # 3. Gentle Shamisen accents in A2 & B
        if (16 <= bar < 32):
            for st, ni, vl in [(0.5, 2, 0.50), (2.0, 4, 0.48), (3.0, 3, 0.54)]:
                mx.play(bank, PRESETS["shamisen"], b0 + st, v[ni] + 12, 0.65, vel=vl, human_ms=8.0, pan_override=-0.34)

        # 4. Warm Kotsuzumi + soft Otsuzumi courtyard heartbeat
        if bar >= 4 and not in_zen:
            mx.add_mono(synth_kotsuzumi(base_hz=200.0, bend_ratio=1.24, vel=0.52, seed=4300 + bar), b0 * mx.beat_sec, pan=-0.20, reverb=0.52)
            mx.add_mono(synth_kotsuzumi(base_hz=224.0, bend_ratio=1.28, vel=0.46, seed=4400 + bar), (b0 + 2.5) * mx.beat_sec, pan=-0.16, reverb=0.52)
            if bar >= 16:
                mx.add_mono(synth_otsuzumi(vel=0.40, seed=4500 + bar), (b0 + 2.0) * mx.beat_sec, pan=0.22, reverb=0.46)

        # 5. Warm bowed Kokyu harmony pad
        if 16 <= bar < 32 or bar >= 40:
            mx.add_mono(synth_kokyu_bowed(v[1], 3.9 * mx.beat_sec, vel=0.42, glide_from=-1.0, seed=4600 + bar),
                        b0 * mx.beat_sec, pan=-0.26, reverb=0.64)

    # Melodies:
    for bt, n, dur, v in mel_A:
        mx.play(bank, PRESETS["shakuhachi"], 8 * 4.0 + bt, n, dur, vel=v, human_ms=13.0, pan_override=0.06)
    for bt, n, dur, v in mel_A:
        mx.add_mono(synth_ryuteki(n, dur * mx.beat_sec, vel=v * 0.90, glide_from=-1.0), (16 * 4.0 + bt) * mx.beat_sec, pan=0.14, reverb=0.62, delay=0.18)
    for bt, n, dur, v in mel_B:
        mx.add_mono(synth_kokyu_bowed(n, dur * mx.beat_sec, vel=v * 0.86, glide_from=-1.0), (24 * 4.0 + bt) * mx.beat_sec, pan=-0.16, reverb=0.64, delay=0.20)
        mx.play(bank, PRESETS["shakuhachi"], 24 * 4.0 + bt, n, dur, vel=v * 0.64, human_ms=13.0, pan_override=0.16)
    # Zen Shakuhachi reflections (bars 32..39)
    for bt, n, dur, v in [(1.0, 76, 3.0, 0.68), (5.0, 79, 2.8, 0.66), (9.0, 81, 3.0, 0.70), (14.0, 76, 2.5, 0.64),
                          (18.0, 74, 3.0, 0.66), (22.0, 71, 2.8, 0.62), (26.0, 74, 2.5, 0.64), (29.0, 76, 2.8, 0.66)]:
        mx.play(bank, PRESETS["shakuhachi"], 32 * 4.0 + bt, n, dur, vel=v, human_ms=16.0, pan_override=0.0)
    # Reprise (bars 40..47)
    for bt, n, dur, v in mel_A:
        mx.play(bank, PRESETS["shakuhachi"], 40 * 4.0 + bt, n, dur, vel=v * 0.90, human_ms=13.0, pan_override=-0.08)
        mx.add_mono(synth_ryuteki(n, dur * mx.beat_sec, vel=v * 0.64, glide_from=-1.0), (40 * 4.0 + bt) * mx.beat_sec, pan=0.18, reverb=0.64)

    stereo = mx.mixdown(
        rt60=3.1, predelay_ms=26.0, reverb_brightness=0.56, reverb_return=0.76,
        delay_beats=0.75, delay_feedback=0.34, delay_lp_hz=2600.0, delay_return=0.34,
        chorus_rate=0.26, chorus_depth_ms=3.6, chorus_return=0.28,
        warmth=0.16, width=1.20, low_shelf_db=2.2, mid_dip_db=-1.2, high_shelf_db=0.8,
        target_rms_db=-13.8, seed=4101,
    )
    return export_audio(stereo, OUT_DIR / "01_ext_wagakki_lobby_courtyard.mp3", title="Sanctuary Lantern Courtyard (Lobby Main — Pure Wagakki)")


# =============================================================================
# 02 [LOBBY ALT / MARKET]: SHIMOKAWA NIGHT MARKET (下川夜市) — 96 BPM, 52 bars (~2:10)
# Bustling, cozy lantern market & trading plaza energy!
# Jaunty Tsugaru Shamisen groove, playful Koto chords, bright Shinobue &
# Shakuhachi banter, lively Kotsuzumi + Otsuzumi + Hyoshigi Kabuki swing!
# =============================================================================
def compose_lobby_market(bank: RolandBank) -> dict:
    bpm = 96.0
    total_bars = 52
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=5.5, seed=4202)

    # Warm upbeat D Yo pentatonic market progression (D - E - G - A - B)
    prog = [
        (38, [50, 57, 62, 64, 69]),  # D5 / Dadd9
        (43, [55, 62, 64, 67, 71]),  # G6
        (45, [57, 62, 64, 69, 71]),  # Asus4
        (38, [50, 57, 62, 66, 69]),  # D
        (47, [59, 62, 66, 71, 74]),  # Bm7
        (43, [55, 62, 67, 69, 74]),  # G add9
        (40, [52, 59, 64, 67, 71]),  # Em7
        (45, [57, 62, 64, 69, 73]),  # A7sus -> D
    ]

    sham_groove_1 = [(0.0, 62, 0.82), (0.5, 64, 0.62), (1.0, 67, 0.78), (1.5, 69, 0.80),
                     (2.0, 71, 0.82), (2.5, 69, 0.66), (3.0, 67, 0.76), (3.5, 64, 0.68)]
    sham_groove_2 = [(0.0, 69, 0.80), (0.5, 67, 0.64), (1.0, 64, 0.76), (1.5, 62, 0.78),
                     (2.0, 64, 0.80), (2.5, 67, 0.68), (3.0, 69, 0.78), (3.5, 67, 0.70)]

    market_mel = [
        (0.0,  74, 1.0, 0.78), (1.0, 76, 0.5, 0.72), (1.5, 79, 1.5, 0.82), (3.0, 81, 1.0, 0.78),
        (4.0,  83, 1.5, 0.82), (5.5, 81, 0.5, 0.74), (6.0, 79, 1.8, 0.76),
        (8.0,  76, 1.0, 0.76), (9.0, 79, 1.0, 0.80), (10.0, 81, 1.0, 0.82), (11.0, 76, 1.0, 0.74),
        (12.0, 74, 3.0, 0.78),
        (16.0, 83, 1.0, 0.82), (17.0, 86, 1.0, 0.84), (18.0, 83, 1.0, 0.80), (19.0, 81, 1.0, 0.78),
        (20.0, 79, 1.5, 0.80), (21.5, 76, 1.0, 0.74), (22.5, 79, 1.5, 0.76),
        (24.0, 81, 1.0, 0.80), (25.0, 79, 1.0, 0.76), (26.0, 76, 1.0, 0.74), (27.0, 74, 1.0, 0.74),
        (28.0, 76, 1.5, 0.76), (29.5, 74, 2.2, 0.78),
    ]

    for bar in range(total_bars):
        b0 = bar * 4.0
        root, v = prog[bar % 8]
        in_intro = bar < 4
        in_break = 28 <= bar < 36

        # 1. Warm bouncy Jushichigen Bass Koto
        mx.add_mono(synth_jushichigen_bass(root, dur_sec=1.9 * mx.beat_sec, vel=0.78, seed=5100 + bar),
                    b0 * mx.beat_sec, pan=-0.08, reverb=0.34)
        if not in_break:
            mx.add_mono(synth_jushichigen_bass(root + 7, dur_sec=1.3 * mx.beat_sec, vel=0.64, seed=5200 + bar),
                        (b0 + 2.0) * mx.beat_sec, pan=-0.12, reverb=0.34)

        # 2. Jaunty Tsugaru Shamisen + gentle Tataki accent
        if not in_break or bar >= 32:
            pat = sham_groove_1 if bar % 2 == 0 else sham_groove_2
            for st, note, vl in pat:
                mx.play(bank, PRESETS["shamisen"], b0 + st, note, 0.50, vel=vl * (0.85 if in_intro else 1.0), human_ms=7.0, pan_override=-0.26)
            mx.add_mono(synth_tsugaru_tataki(root + 12, dur_sec=0.42, vel=0.64, seed=5300 + bar), b0 * mx.beat_sec, pan=-0.28, reverb=0.30)

        # 3. Cheerful Koto rhythmic strums + sparkling fills
        if not in_intro:
            for st in (0.5, 1.5, 2.5, 3.5):
                idx = int(st * 2) % len(v)
                mx.play(bank, PRESETS["koto"], b0 + st, v[idx] + 12, 0.75, vel=0.58 if not in_break else 0.48, human_ms=8.0, pan_override=0.30)
            if bar % 8 == 7:
                for gi, gn in enumerate([62, 64, 67, 69, 71, 74, 76, 79, 81, 86]):
                    mx.play(bank, PRESETS["koto"], b0 + 2.4 + gi * 0.13, gn, 1.3, vel=0.48 + gi * 0.02, human_ms=5.0)

        # 4. Lively Noh/Kabuki Tsuzumi + Shime-daiko + Hyoshigi + Kagura-suzu!
        mx.add_mono(synth_kotsuzumi(base_hz=212.0, bend_ratio=1.28, vel=0.70, seed=5400 + bar), b0 * mx.beat_sec, pan=-0.18, reverb=0.40)
        mx.add_mono(synth_otsuzumi(vel=0.58, seed=5500 + bar), (b0 + 1.0) * mx.beat_sec, pan=0.22, reverb=0.36)
        mx.add_mono(synth_kotsuzumi(base_hz=238.0, bend_ratio=1.32, vel=0.66, seed=5600 + bar), (b0 + 2.0) * mx.beat_sec, pan=-0.16, reverb=0.40)
        mx.add_mono(synth_otsuzumi(vel=0.62, seed=5700 + bar), (b0 + 3.0) * mx.beat_sec, pan=0.24, reverb=0.36)
        if not in_intro and not in_break:
            for st, rim, vl in [(0.0, False, 0.56), (0.5, True, 0.44), (2.0, False, 0.54), (2.5, True, 0.46), (3.5, True, 0.48)]:
                mx.add_mono(synth_shime_daiko(rim=rim, vel=vl, pitch_scale=1.02, seed=5800 + bar * 8 + int(st * 2)),
                            (b0 + st) * mx.beat_sec, pan=0.14 if rim else -0.10, reverb=0.32)
        if bar % 4 == 3:
            mx.add_mono(synth_hyoshigi(pitch_scale=1.06, vel=0.50, seed=5900 + bar), (b0 + 3.0) * mx.beat_sec, pan=0.32, reverb=0.40)
            mx.add_mono(synth_hyoshigi(pitch_scale=1.0, vel=0.54, seed=5950 + bar), (b0 + 3.5) * mx.beat_sec, pan=0.32, reverb=0.40)
        if bar % 8 == 3:
            mx.add_stereo(synth_kagura_suzu(dur_sec=1.2, shakes=3, vel=0.40, seed=6000 + bar), (b0 + 2.0) * mx.beat_sec, reverb=0.60)

    # Melodic Voices (Shinobue, Ryuteki & Shakuhachi trading verses!)
    for start_bar, mode in [(4, "shinobue"), (12, "ryuteki"), (20, "shakuhachi"), (36, "duet"), (44, "shinobue")]:
        for bt, n, dur, v in market_mel:
            if mode == "shinobue":
                mx.play(bank, PRESETS["shinobue"], start_bar * 4.0 + bt, n, dur, vel=v, human_ms=8.0, pan_override=0.14)
            elif mode == "ryuteki":
                mx.add_mono(synth_ryuteki(n, dur * mx.beat_sec, vel=v * 0.90, glide_from=-1.0), (start_bar * 4.0 + bt) * mx.beat_sec, pan=0.16, reverb=0.48)
            elif mode == "shakuhachi":
                mx.play(bank, PRESETS["shakuhachi"], start_bar * 4.0 + bt, n, dur, vel=v * 0.92, human_ms=11.0, pan_override=-0.06)
            else:
                mx.play(bank, PRESETS["shinobue"], start_bar * 4.0 + bt, n, dur, vel=v * 0.90, human_ms=8.0, pan_override=0.18)
                mx.play(bank, PRESETS["shakuhachi"], start_bar * 4.0 + bt, n - 12, dur, vel=v * 0.72, human_ms=10.0, pan_override=-0.16)

    stereo = mx.mixdown(
        rt60=2.1, predelay_ms=20.0, reverb_brightness=0.60, reverb_return=0.58,
        delay_beats=0.5, delay_feedback=0.28, delay_lp_hz=2900.0, delay_return=0.24,
        chorus_rate=0.32, chorus_depth_ms=2.8, chorus_return=0.20,
        warmth=0.15, width=1.18, low_shelf_db=2.2, mid_dip_db=-1.0, high_shelf_db=1.0,
        target_rms_db=-12.8, seed=4202,
    )
    return export_audio(stereo, OUT_DIR / "02_ext_wagakki_lobby_market.mp3", title="Shimokawa Night Market (Lobby Alt / Trade — Pure Wagakki)")


# =============================================================================
# 03 [GACHA MAIN]: RELIQUARY OF GOLDEN SEALS (秘宝霊匣) — 94 BPM, 52 bars (~2:12)
# Ceremonial, hypnotic, sparkling Japanese Shrine Reliquary unboxing theme!
# Shimmering cascading Koto + golden glissandos, mystical Sho halos,
# enchanting Ryuteki & Shakuhachi motif, hypnotic Kotsuzumi + Shime-daiko
# suspense groove, Kagura-suzu shrine maiden bells & Orin crystal bowls!
# =============================================================================
def compose_gacha_reliquary(bank: RolandBank) -> dict:
    bpm = 94.0
    total_bars = 52
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=6.5, seed=4303)

    # Mystical luminous D Hirajoshi / Yo hybrid (D - E - F - A - Bb - C)
    prog = [
        (38, [50, 57, 62, 64, 69], "ichi_d"),   # Dsus2 (mysterious vault)
        (34, [46, 53, 57, 62, 65], "ichi_d"),   # Bbmaj7 (golden wonder!)
        (36, [48, 55, 60, 62, 67], "ichi_d"),   # Csus2
        (45, [52, 57, 62, 64, 69], "oshiki_a"), # Asus4
        (38, [50, 57, 62, 65, 69], "ichi_d"),   # Dm
        (39, [51, 58, 62, 67, 70], "insen_d"),  # Ebmaj7 (mythic tease!)
        (43, [55, 62, 67, 69, 74], "ichi_d"),   # G add9
        (45, [52, 57, 61, 64, 69], "oshiki_a"), # A -> D
    ]

    # Addictive hypnotic Reliquary theme (8 bars = 32 beats)
    vault_mel = [
        (0.0,  74, 1.5, 0.78), (1.5, 77, 1.0, 0.76), (2.5, 81, 1.5, 0.82),
        (4.0,  82, 2.0, 0.84), (6.0, 81, 1.0, 0.78), (7.0, 79, 1.0, 0.76),
        (8.0,  76, 1.5, 0.78), (9.5, 79, 1.5, 0.80), (11.0, 81, 1.0, 0.80),
        (12.0, 81, 2.5, 0.82), (14.5, 79, 1.2, 0.74),
        (16.0, 77, 1.5, 0.80), (17.5, 81, 1.0, 0.82), (18.5, 86, 1.5, 0.86),
        (20.0, 87, 2.0, 0.86), (22.0, 86, 1.0, 0.82), (23.0, 81, 1.0, 0.78),
        (24.0, 79, 1.5, 0.80), (25.5, 81, 1.5, 0.82), (27.0, 77, 1.0, 0.78),
        (28.0, 76, 2.0, 0.78), (30.0, 74, 1.8, 0.76),
    ]

    # Radiant Orin crystal shimmer & Kagura-suzu bells on vault reveals!
    for obar, freq in [(0, 587.33), (8, 880.0), (16, 1174.66), (24, 587.33), (32, 880.0), (40, 1174.66), (48, 587.33)]:
        mx.add_stereo(synth_orin_bowl(freq_hz=freq, dur_sec=6.8, vel=0.52), obar * 4.0 * mx.beat_sec, reverb=0.78)
    for sbar in (3, 7, 11, 15, 19, 23, 27, 31, 35, 39, 43, 47, 51):
        mx.add_stereo(synth_kagura_suzu(dur_sec=1.3, shakes=4, vel=0.46, seed=7100 + sbar), (sbar * 4.0 + 3.0) * mx.beat_sec, reverb=0.72)

    # Shimmering celestial Sho chords
    for sbar in range(0, total_bars, 4):
        skey = "insen_d" if (sbar % 8 == 4) else "ichi_d"
        mx.add_stereo(synth_sho_aitake(AITAKE[skey], dur_sec=11.5, attack=1.8, release=2.4, gain=0.40, brightness=0.66),
                      sbar * 4.0 * mx.beat_sec, reverb=0.68)

    arp = [0, 2, 1, 4, 3, 4, 2, 1]
    for bar in range(total_bars):
        b0 = bar * 4.0
        root, v, _ = prog[bar % 8]
        in_intro = bar < 4
        in_suspense = 28 <= bar < 36
        in_fever = bar >= 36

        # 1. Resonant Jushichigen Bass Koto
        mx.add_mono(synth_jushichigen_bass(root, dur_sec=2.1 * mx.beat_sec, vel=0.80, seed=7200 + bar),
                    b0 * mx.beat_sec, pan=-0.08, reverb=0.38)
        if not in_intro and not in_suspense:
            mx.add_mono(synth_jushichigen_bass(root + 7, dur_sec=1.4 * mx.beat_sec, vel=0.66, seed=7300 + bar),
                        (b0 + 2.0) * mx.beat_sec, pan=-0.12, reverb=0.38)

        # 2. Dazzling Cascading 13-String Koto (the shimmering sound of golden Reliquary seals!)
        for step, idx in enumerate(arp):
            mx.play(bank, PRESETS["koto"], b0 + step * 0.5, v[idx] + 12, 1.35,
                    vel=(0.74 if step % 2 == 0 else 0.58) * (1.06 if in_fever else 0.96),
                    human_ms=8.0, pan_override=-0.30 if step % 2 == 0 else 0.30)
        if bar % 2 == 1:
            mx.add_mono(synth_koto_oshide(v[3] + 12, bend_semitones=1.0, dur_sec=2.0, vel=0.66),
                        (b0 + 2.0) * mx.beat_sec, pan=0.34, reverb=0.58)
        # Signature golden Koto sararin glissandos!
        if bar in (3, 11, 19, 27, 35, 43):
            for gi, gn in enumerate([50, 57, 62, 64, 65, 69, 70, 74, 76, 77, 81, 86]):
                mx.play(bank, PRESETS["koto"], b0 + 2.1 + gi * 0.14, gn, 1.7, vel=0.50 + gi * 0.02, human_ms=5.0)

        # 3. Crisp Shamisen treasure-reel pulse in groove & fever sections
        if (12 <= bar < 28) or in_fever:
            for st, ni, vl in [(0.0, 2, 0.72), (0.5, 4, 0.56), (1.5, 3, 0.68), (2.0, 2, 0.70), (2.5, 4, 0.58), (3.0, 1, 0.66)]:
                mx.play(bank, PRESETS["shamisen"], b0 + st, v[ni] + 12, 0.48, vel=vl, human_ms=6.0, pan_override=-0.24)

        # 4. Hypnotic Shrine Percussion (Kotsuzumi + Otsuzumi + Shime-daiko + Hyoshigi reel ticks!)
        mx.add_mono(synth_kotsuzumi(base_hz=218.0, bend_ratio=1.30, vel=0.72, seed=7400 + bar), b0 * mx.beat_sec, pan=-0.20, reverb=0.44)
        mx.add_mono(synth_otsuzumi(vel=0.64, seed=7500 + bar), (b0 + 2.0) * mx.beat_sec, pan=0.22, reverb=0.40)
        if not in_intro:
            if in_suspense:
                # Suspenseful Mokugyo & Hyoshigi tick-tock before the golden burst!
                for st in (0.0, 1.0, 2.0, 3.0):
                    mx.add_mono(synth_mokugyo(freq_hz=435.0 if st % 2 == 0 else 470.0, vel=0.38, seed=7600 + bar * 4 + int(st)),
                                (b0 + st) * mx.beat_sec, pan=0.26, reverb=0.48)
                if bar == 34:
                    add_hyoshigi_kizami(mx, b0 * mx.beat_sec, 7.2 * mx.beat_sec, hits=13, vel_start=0.50, vel_end=0.92, pan=0.18, reverb=0.46)
            else:
                for st, rim, vl in [(0.0, False, 0.62), (0.5, True, 0.48), (1.5, True, 0.52), (2.0, False, 0.60), (2.5, True, 0.50), (3.5, True, 0.54)]:
                    mx.add_mono(synth_shime_daiko(rim=rim, vel=vl, pitch_scale=1.06, seed=7700 + bar * 8 + int(st * 2)),
                                (b0 + st) * mx.beat_sec, pan=0.16 if rim else -0.10, reverb=0.36)
                if in_fever:
                    mx.add_mono(synth_odaiko(freq_hz=58.0, vel=0.70, dur_sec=1.0, seed=7800 + bar), b0 * mx.beat_sec, pan=0.0, reverb=0.38)
                    mx.add_mono(synth_kane_bell(accent=True, vel=0.38, seed=7900 + bar), (b0 + 1.0) * mx.beat_sec, pan=0.36, reverb=0.42)
                    mx.add_mono(synth_kane_bell(accent=False, vel=0.30, seed=7950 + bar), (b0 + 3.0) * mx.beat_sec, pan=0.36, reverb=0.42)

        # Warm glowing Kokyu chord pad in Fever!
        if in_fever:
            mx.add_mono(synth_kokyu_bowed(v[1], 3.8 * mx.beat_sec, vel=0.48, glide_from=-1.0, seed=8000 + bar),
                        b0 * mx.beat_sec, pan=-0.28, reverb=0.60)

    # Enchanting Melodies (Ryuteki, Shakuhachi & Kokyu!)
    for bt, n, dur, v in vault_mel:
        mx.add_mono(synth_ryuteki(n, dur * mx.beat_sec, vel=v * 0.90, glide_from=-1.0), (4 * 4.0 + bt) * mx.beat_sec, pan=0.14, reverb=0.58, delay=0.18)
    for bt, n, dur, v in vault_mel:
        mx.play(bank, PRESETS["shakuhachi"], 12 * 4.0 + bt, n, dur, vel=v * 0.92, human_ms=11.0, pan_override=-0.10)
        mx.add_mono(synth_kokyu_bowed(n - 12, dur * mx.beat_sec, vel=v * 0.66), (12 * 4.0 + bt) * mx.beat_sec, pan=0.18, reverb=0.58)
    for bt, n, dur, v in vault_mel:
        mx.add_mono(synth_kokyu_bowed(n, dur * mx.beat_sec, vel=v * 0.90, glide_from=-1.0), (20 * 4.0 + bt) * mx.beat_sec, pan=-0.14, reverb=0.60)
    # Fever Climax (bars 36..43 & 44..51): Sparkling full shrine melody!
    for sbar in (36, 44):
        for bt, n, dur, v in vault_mel:
            mx.add_mono(synth_ryuteki(n, dur * mx.beat_sec, vel=v * 0.94, glide_from=-1.0), (sbar * 4.0 + bt) * mx.beat_sec, pan=0.16, reverb=0.56, delay=0.16)
            mx.play(bank, PRESETS["shakuhachi"], sbar * 4.0 + bt, n, dur, vel=v * 0.78, human_ms=10.0, pan_override=-0.14)

    stereo = mx.mixdown(
        rt60=2.8, predelay_ms=24.0, reverb_brightness=0.62, reverb_return=0.72,
        delay_beats=0.5, delay_feedback=0.34, delay_lp_hz=3000.0, delay_return=0.30,
        chorus_rate=0.30, chorus_depth_ms=3.4, chorus_return=0.26,
        warmth=0.16, width=1.22, low_shelf_db=2.4, mid_dip_db=-1.0, high_shelf_db=1.2,
        target_rms_db=-12.4, seed=4303,
    )
    return export_audio(stereo, OUT_DIR / "03_ext_wagakki_gacha_reliquary.mp3", title="Reliquary of Golden Seals (Gacha Main — Pure Wagakki)")


# =============================================================================
# 04 [GACHA FEVER / MULTI]: KITSUNE'S FORTUNE FEVER (狐の福引き) — 114 BPM, 60 bars (~2:06)
# Thrilling festive lucky-draw Gacha music (perfect for x3 MULTI & Mythic fever!)
# Sparkling Tsugaru Shamisen celebration riffs, joyful Shinobue & Ryuteki,
# bright Kane lucky bells, playful Okedo-daiko + Kotsuzumi + Chappa sparkles!
# =============================================================================
def compose_gacha_fever(bank: RolandBank) -> dict:
    bpm = 114.0
    total_bars = 60
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=5.5, seed=4404)

    # Radiant G Yo / Major-Pentatonic lucky-festival progression (G - A - B - D - E)
    prog = [
        (43, [55, 62, 67, 69, 74]),  # G add9
        (38, [50, 57, 62, 66, 69]),  # D
        (40, [52, 59, 64, 67, 71]),  # Em7
        (36, [48, 55, 60, 62, 67]),  # C add9
        (43, [55, 62, 67, 71, 74]),  # G
        (45, [57, 64, 67, 71, 74]),  # Am7
        (36, [48, 55, 62, 64, 67]),  # Cmaj9
        (38, [50, 57, 62, 64, 69]),  # Dsus4 -> G
    ]

    sham_lucky_1 = [(0.0, 67, 0.88), (0.5, 69, 0.72), (1.0, 71, 0.86), (1.5, 74, 0.88),
                    (2.0, 76, 0.90), (2.5, 74, 0.74), (3.0, 71, 0.84), (3.5, 69, 0.76)]
    sham_lucky_2 = [(0.0, 74, 0.88), (0.5, 76, 0.76), (1.0, 79, 0.90), (1.5, 76, 0.78),
                    (2.0, 74, 0.86), (2.5, 71, 0.74), (3.0, 69, 0.82), (3.5, 71, 0.76)]

    lucky_mel = [
        (0.0,  79, 1.0, 0.84), (1.0, 81, 0.5, 0.78), (1.5, 83, 1.5, 0.88), (3.0, 86, 1.0, 0.86),
        (4.0,  88, 1.5, 0.90), (5.5, 86, 0.5, 0.80), (6.0, 83, 1.8, 0.84),
        (8.0,  81, 1.0, 0.84), (9.0, 83, 1.0, 0.86), (10.0, 86, 1.0, 0.88), (11.0, 81, 1.0, 0.82),
        (12.0, 79, 2.8, 0.84),
        (16.0, 83, 1.0, 0.86), (17.0, 86, 1.0, 0.88), (18.0, 88, 1.5, 0.90), (19.5, 86, 0.5, 0.82),
        (20.0, 91, 1.5, 0.92), (21.5, 88, 1.0, 0.86), (22.5, 86, 1.5, 0.86),
        (24.0, 83, 1.0, 0.86), (25.0, 81, 1.0, 0.84), (26.0, 79, 1.0, 0.82), (27.0, 81, 1.0, 0.84),
        (28.0, 86, 1.5, 0.88), (29.5, 79, 2.2, 0.86),
    ]

    for bar in range(total_bars):
        b0 = bar * 4.0
        root, v = prog[bar % 8]
        in_intro = bar < 4
        in_spin_break = 36 <= bar < 44
        in_jackpot = bar >= 44

        # 1. Punchy Jushichigen Bass Koto
        mx.add_mono(synth_jushichigen_bass(root, dur_sec=1.7 * mx.beat_sec, vel=0.82, seed=8100 + bar), b0 * mx.beat_sec, pan=-0.06, reverb=0.30)
        if not in_spin_break:
            mx.add_mono(synth_jushichigen_bass(root + 7, dur_sec=1.2 * mx.beat_sec, vel=0.70, seed=8200 + bar), (b0 + 2.0) * mx.beat_sec, pan=-0.10, reverb=0.30)

        # 2. Sparkling Tsugaru Shamisen + Koto celebratory shimmer!
        if not in_spin_break or bar >= 40:
            pat = sham_lucky_1 if bar % 2 == 0 else sham_lucky_2
            for st, note, vl in pat:
                mx.play(bank, PRESETS["shamisen"], b0 + st, note, 0.44, vel=vl * (0.88 if in_intro else 1.0), human_ms=5.0, pan_override=-0.24)
            mx.add_mono(synth_tsugaru_tataki(root + 12, dur_sec=0.38, vel=0.74, seed=8300 + bar), b0 * mx.beat_sec, pan=-0.28, reverb=0.28)

        for step in range(8):
            mx.play(bank, PRESETS["koto"], b0 + step * 0.5, v[step % len(v)] + 12, 0.85,
                    vel=0.60 if (step % 2 == 0) else 0.46, human_ms=6.0, pan_override=0.32)
        if bar in (3, 19, 35, 43, 59):
            for gi, gn in enumerate([55, 62, 64, 67, 69, 71, 74, 76, 79, 81, 83, 86]):
                mx.play(bank, PRESETS["koto"], b0 + 2.2 + gi * 0.12, gn, 1.4, vel=0.50 + gi * 0.02, human_ms=4.0)

        # 3. Lucky Festival Percussion (Okedo + Shime-daiko + Kane Lucky Bells + Kagura-suzu + Chappa!)
        mx.add_mono(synth_odaiko(freq_hz=58.0, vel=0.78 if in_jackpot else 0.68, dur_sec=0.95, seed=8400 + bar), b0 * mx.beat_sec, pan=0.0, reverb=0.32)
        mx.add_mono(synth_kotsuzumi(base_hz=224.0, bend_ratio=1.30, vel=0.72, seed=8500 + bar), (b0 + 1.0) * mx.beat_sec, pan=-0.18, reverb=0.36)
        mx.add_mono(synth_otsuzumi(vel=0.68, seed=8600 + bar), (b0 + 3.0) * mx.beat_sec, pan=0.22, reverb=0.34)
        if not in_intro and not in_spin_break:
            for st, rim in [(0.0, False), (0.5, True), (1.0, False), (1.5, True), (2.0, False), (2.5, True), (3.0, False), (3.5, True)]:
                mx.add_mono(synth_okedo_daiko(freq_hz=158.0, rim=rim, vel=0.68 if not rim else 0.50, seed=8700 + bar * 8 + int(st * 2)),
                            (b0 + st) * mx.beat_sec, pan=-0.14 if not rim else 0.16, reverb=0.28)
            for st, acc in [(0.0, True), (1.0, False), (2.0, True), (3.0, False)]:
                mx.add_mono(synth_kane_bell(accent=acc, vel=0.44 if acc else 0.32, pitch_scale=1.08, seed=8800 + bar * 4 + int(st)),
                            (b0 + st) * mx.beat_sec, pan=0.36, reverb=0.38)
        if in_spin_break and bar == 42:
            add_hyoshigi_kizami(mx, b0 * mx.beat_sec, 7.2 * mx.beat_sec, hits=14, vel_start=0.52, vel_end=0.95, pan=0.18, reverb=0.40)
        if in_jackpot:
            mx.add_mono(synth_chappa(open_cym=True, vel=0.48, seed=8900 + bar), (b0 + 2.0) * mx.beat_sec, pan=-0.34, reverb=0.36)
        if bar % 4 == 3:
            mx.add_stereo(synth_kagura_suzu(dur_sec=1.2, shakes=4, vel=0.48, seed=9000 + bar), (b0 + 3.0) * mx.beat_sec, reverb=0.62)
        if bar % 8 == 0:
            mx.add_stereo(synth_orin_bowl(freq_hz=783.99, dur_sec=6.0, vel=0.44), b0 * mx.beat_sec, reverb=0.72)

    # Joyful Melodies (Shinobue, Ryuteki, Shakuhachi!)
    for sbar, kind in [(4, "shinobue"), (12, "ryuteki"), (20, "duet"), (28, "shinobue"), (44, "jackpot"), (52, "jackpot")]:
        for bt, n, dur, v in lucky_mel:
            if kind == "shinobue":
                mx.play(bank, PRESETS["shinobue"], sbar * 4.0 + bt, n, dur, vel=v, human_ms=7.0, pan_override=0.14)
            elif kind == "ryuteki":
                mx.add_mono(synth_ryuteki(n, dur * mx.beat_sec, vel=v * 0.90, glide_from=-1.0), (sbar * 4.0 + bt) * mx.beat_sec, pan=0.16, reverb=0.46)
            elif kind == "duet":
                mx.play(bank, PRESETS["shinobue"], sbar * 4.0 + bt, n, dur, vel=v * 0.92, human_ms=7.0, pan_override=0.18)
                mx.play(bank, PRESETS["shakuhachi"], sbar * 4.0 + bt, n - 12, dur, vel=v * 0.72, human_ms=9.0, pan_override=-0.16)
            else:
                mx.play(bank, PRESETS["shinobue"], sbar * 4.0 + bt, n, dur, vel=v * 0.96, human_ms=7.0, pan_override=0.18)
                mx.add_mono(synth_ryuteki(n, dur * mx.beat_sec, vel=v * 0.80, glide_from=-1.0), (sbar * 4.0 + bt) * mx.beat_sec, pan=-0.16, reverb=0.48)

    stereo = mx.mixdown(
        rt60=1.9, predelay_ms=18.0, reverb_brightness=0.64, reverb_return=0.52,
        delay_beats=0.5, delay_feedback=0.24, delay_lp_hz=3200.0, delay_return=0.20,
        chorus_rate=0.34, chorus_depth_ms=2.4, chorus_return=0.18,
        warmth=0.15, width=1.18, low_shelf_db=2.6, mid_dip_db=-1.0, high_shelf_db=1.3,
        target_rms_db=-11.8, seed=4404,
    )
    return export_audio(stereo, OUT_DIR / "04_ext_wagakki_gacha_fever.mp3", title="Kitsune's Fortune Fever (Gacha Multi / Fever — Pure Wagakki)")


# =============================================================================
# 05 [COMBAT MAIN]: STEEL & BAMBOO AMBUSH (刃と竹の奇襲) — Jo-Ha-Kyu 112 -> 136 BPM
# Dynamic tactical Japanese combat theme for Ward skirmishes & Highway ambushes!
# Starts tense (Biwa Sawari, Mokugyo, stalking Shakuhachi) then erupts into
# fiery Tsugaru Shamisen + Kumi-Daiko + Kokyu + Ryuteki + Hyoshigi Kizami!
# =============================================================================
def compose_combat_ambush(bank: RolandBank) -> dict:
    total_bars = 72
    total_beats = total_bars * 4.0
    tmap = TempoMap([
        (0.0,   112.0),
        (48.0,  120.0),
        (112.0, 130.0),
        (176.0, 136.0),
        (264.0, 136.0),
        (288.0, 112.0),
    ])
    mx = DynamicMixer(tmap, total_beats=total_beats, tail_sec=5.5, seed=4505)

    # E In-Sen / Iwato razor combat progression (E - F - A - Bb - B - D)
    roots = [40, 40, 41, 47, 45, 41, 38, 47]
    voicings = [
        [52, 59, 64, 65, 69],
        [52, 59, 64, 67, 71],
        [53, 60, 64, 69, 72],
        [54, 59, 64, 66, 71],
        [57, 62, 64, 69, 71],
        [53, 57, 60, 65, 69],
        [50, 57, 62, 64, 69],
        [54, 59, 65, 66, 71],
    ]

    sham_combat_1 = [(0.0, 64), (0.25, 65), (0.5, 64), (0.75, 59), (1.0, 64), (1.5, 69),
                     (2.0, 71), (2.25, 69), (2.5, 65), (2.75, 64), (3.0, 69), (3.5, 76)]
    sham_combat_2 = [(0.0, 76), (0.5, 77), (1.0, 76), (1.5, 74), (2.0, 71), (2.5, 69),
                     (3.0, 65), (3.25, 64), (3.5, 69)]

    combat_mel = [
        (0.0,  76, 1.5, 0.88), (1.5, 77, 0.5, 0.84), (2.0, 81, 2.0, 0.90),
        (4.0,  83, 1.5, 0.92), (5.5, 81, 0.5, 0.84), (6.0, 79, 1.0, 0.86), (7.0, 77, 1.0, 0.84),
        (8.0,  76, 2.0, 0.88), (10.0, 74, 1.0, 0.82), (11.0, 71, 1.0, 0.80),
        (12.0, 76, 1.5, 0.86), (13.5, 79, 1.0, 0.86), (14.5, 83, 1.5, 0.90),
        (16.0, 84, 2.0, 0.92), (18.0, 83, 1.0, 0.88), (19.0, 81, 1.0, 0.86),
        (20.0, 79, 1.5, 0.88), (21.5, 77, 1.0, 0.84), (22.5, 76, 1.5, 0.86),
        (24.0, 81, 1.5, 0.90), (25.5, 83, 1.0, 0.90), (26.5, 88, 1.5, 0.94),
        (28.0, 83, 3.2, 0.92),
    ]

    # Dora bronze war gong impacts
    for gbar in (0, 12, 28, 44, 60):
        mx.add_stereo(synth_dora_gong(freq_hz=82.4, dur_sec=7.0, vel=0.76 if gbar > 0 else 0.58, seed=10100 + gbar),
                      mx.b2s(gbar * 4.0), reverb=0.62)

    for bar in range(total_bars):
        b0 = bar * 4.0
        r = roots[bar % 8]
        v = voicings[bar % 8]
        tier = 0 if bar < 12 else (1 if bar < 28 else (2 if bar < 64 else 1))

        # 1. Aggressive Jushichigen Bass Koto
        mx.add_mono(synth_jushichigen_bass(r, dur_sec=mx.d2s(b0, 1.9), vel=0.84 + tier * 0.04, seed=10200 + bar),
                    mx.b2s(b0), pan=-0.06, reverb=0.26)
        if tier >= 1:
            mx.add_mono(synth_jushichigen_bass(r, dur_sec=mx.d2s(b0 + 2.0, 1.7), vel=0.78, seed=10300 + bar),
                        mx.b2s(b0 + 2.0), pan=-0.08, reverb=0.26)

        # 2. Biwa Sawari dramatic slashes + Tsugaru Shamisen assault!
        mx.add_mono(synth_biwa_sawari(r + 12, dur_sec=1.8, vel=0.72 + tier * 0.06, sawari_amt=0.70, seed=10400 + bar),
                    mx.b2s(b0), pan=0.34, reverb=0.40)
        if tier >= 1:
            pat = sham_combat_1 if bar % 2 == 0 else sham_combat_2
            for st, note in pat:
                mx.play(bank, PRESETS["shamisen"], b0 + st, note, 0.34, vel=0.84 if tier == 2 else 0.76, human_ms=4.0, pan_override=-0.24)
            mx.add_mono(synth_tsugaru_tataki(r + 12, dur_sec=0.36, vel=0.84, seed=10500 + bar), mx.b2s(b0), pan=-0.28, reverb=0.24)
        else:
            # Stalking intro ostinato (Mokugyo + sparse Shamisen)
            for st in (0.0, 1.0, 2.0, 3.0):
                mx.add_mono(synth_mokugyo(freq_hz=420.0 if st % 2 == 0 else 455.0, vel=0.38, seed=10600 + bar * 4 + int(st)),
                            mx.b2s(b0 + st), pan=0.26, reverb=0.42)
            for st, note in [(0.0, 64), (1.5, 65), (2.5, 64), (3.5, 59)]:
                mx.play(bank, PRESETS["shamisen"], b0 + st, note, 0.55, vel=0.68, human_ms=6.0, pan_override=-0.26)

        # 3. Kumi-Daiko Combat Drums (Odaiko + Okedo + Shime-daiko + Kotsuzumi/Otsuzumi!)
        mx.add_mono(synth_odaiko(freq_hz=55.0, vel=0.72 + tier * 0.10, dur_sec=1.0, seed=10700 + bar), mx.b2s(b0), pan=0.0, reverb=0.32)
        mx.add_mono(synth_otsuzumi(vel=0.70 + tier * 0.08, seed=10800 + bar), mx.b2s(b0 + 2.0), pan=0.26, reverb=0.32)
        if tier >= 1:
            mx.add_mono(synth_odaiko(freq_hz=56.0, vel=0.82, dur_sec=0.9, seed=10900 + bar), mx.b2s(b0 + 2.5), pan=0.0, reverb=0.30)
            mx.add_mono(synth_kotsuzumi(base_hz=210.0, bend_ratio=1.34, vel=0.74, seed=11000 + bar), mx.b2s(b0 + 1.0), pan=-0.22, reverb=0.34)
            mx.add_mono(synth_otsuzumi(vel=0.82, seed=11100 + bar), mx.b2s(b0 + 3.0), pan=0.28, reverb=0.30)
            for st in (0.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5):
                rim = (st in (0.5, 2.5))
                mx.add_mono(synth_shime_daiko(rim=rim, vel=0.76 if not rim else 0.58, pitch_scale=1.06, seed=11200 + bar * 8 + int(st * 2)),
                            mx.b2s(b0 + st), pan=0.14 if rim else -0.14, reverb=0.26)
        if tier == 2:
            mx.add_mono(synth_odaiko(freq_hz=54.0, vel=0.84, dur_sec=0.85, seed=11300 + bar), mx.b2s(b0 + 1.5), pan=0.0, reverb=0.30)
            for st in (0.0, 1.0, 2.0, 3.0):
                mx.add_mono(synth_okedo_daiko(freq_hz=148.0, rim=(st in (1.0, 3.0)), vel=0.74, seed=11400 + bar * 4 + int(st)),
                            mx.b2s(b0 + st), pan=-0.20 if st % 2 == 0 else 0.20, reverb=0.26)
            mx.add_mono(synth_chappa(open_cym=True, vel=0.52, seed=11500 + bar), mx.b2s(b0 + 2.0), pan=-0.34, reverb=0.34)

        # Kabuki Hyoshigi Kizami before each battle escalation!
        if bar in (10, 26, 42):
            add_hyoshigi_kizami(mx, mx.b2s(b0), mx.d2s(b0, 7.2), hits=14, vel_start=0.54, vel_end=0.95, pan=0.22, reverb=0.38)

    # Fierce Melodic Voices:
    # Bars 4..11: Stalking Shakuhachi warnings
    for bt, n, dur, v in [(0.0, 76, 2.5, 0.72), (3.0, 77, 1.5, 0.70), (6.0, 76, 2.0, 0.72), (10.0, 71, 2.5, 0.68),
                          (16.0, 81, 2.5, 0.76), (20.0, 77, 2.0, 0.74), (24.0, 76, 3.5, 0.76)]:
        mx.play(bank, PRESETS["shakuhachi"], 4 * 4.0 + bt, n, dur, vel=v, human_ms=11.0, pan_override=0.06)
    # Bars 12..19: Fierce Shakuhachi assault
    for bt, n, dur, v in combat_mel:
        mx.play(bank, PRESETS["shakuhachi"], 12 * 4.0 + bt, n, dur, vel=v, human_ms=8.0, pan_override=0.08)
    # Bars 20..27: Slicing Kokyu + Ryuteki battle counter-theme
    for bt, n, dur, v in combat_mel:
        mx.add_mono(synth_kokyu_bowed(n, mx.d2s(20 * 4.0 + bt, dur), vel=v * 0.90, glide_from=-1.0), mx.b2s(20 * 4.0 + bt), pan=-0.16, reverb=0.46)
        mx.add_mono(synth_ryuteki(n, mx.d2s(20 * 4.0 + bt, dur), vel=v * 0.76, glide_from=-1.0), mx.b2s(20 * 4.0 + bt), pan=0.18, reverb=0.46)
    # Bars 28..35, 44..51, 52..59: Full Wagakki Combat Climax!
    for sbar in (28, 44, 52):
        for bt, n, dur, v in combat_mel:
            mx.play(bank, PRESETS["shakuhachi"], sbar * 4.0 + bt, n, dur, vel=v * 0.94, human_ms=7.0, pan_override=-0.12)
            mx.add_mono(synth_ryuteki(n, mx.d2s(sbar * 4.0 + bt, dur), vel=v * 0.88, glide_from=-1.0), mx.b2s(sbar * 4.0 + bt), pan=0.18, reverb=0.46)
            mx.add_mono(synth_kokyu_bowed(n - 12, mx.d2s(sbar * 4.0 + bt, dur), vel=v * 0.76), mx.b2s(sbar * 4.0 + bt), pan=-0.22, reverb=0.44)
    mx.add_mono(synth_nohkan_hishigi(88, 2.2, vel=0.66, shriek=True), mx.b2s(27 * 4.0 + 2.0), pan=0.24, reverb=0.62)
    mx.add_mono(synth_nohkan_hishigi(88, 2.2, vel=0.68, shriek=True), mx.b2s(43 * 4.0 + 2.0), pan=-0.24, reverb=0.62)

    stereo = mx.mixdown(
        rt60=2.0, predelay_ms=18.0, reverb_brightness=0.58, reverb_return=0.50,
        delay_beats=0.5, delay_feedback=0.26, delay_lp_hz=2800.0, delay_return=0.20,
        chorus_rate=0.30, chorus_depth_ms=2.6, chorus_return=0.16,
        warmth=0.18, width=1.22, low_shelf_db=3.2, mid_dip_db=-1.0, high_shelf_db=1.2,
        target_rms_db=-11.2, seed=4505,
    )
    return export_audio(stereo, OUT_DIR / "05_ext_wagakki_combat_ambush.mp3", title="Steel & Bamboo Ambush (Combat Main — Pure Wagakki Jo-Ha-Kyu)")


# =============================================================================
# 06 [COMBAT HORDE / STORM]: HYAKKI YAGYO STORM (百鬼夜行嵐) — 138 BPM, 76 bars (~2:12)
# Relentless full-intensity Horde / Blood Moon Pursuit / Extraction Combat anthem!
# Roaring Horagai Samurai War Conch, massive Kumi-Daiko barrage, blazing
# 16th-note Tsugaru Shamisen, screaming Nohkan Hishigi, fierce Hichiriki & Biwa!
# =============================================================================
def compose_combat_hyakki(bank: RolandBank) -> dict:
    bpm = 138.0
    total_bars = 76
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=5.5, seed=4606)

    # C In-Sen / Iwato apocalyptic storm progression (C - Db - F - G - Ab - Bb)
    roots = [36, 36, 37, 43, 44, 46, 41, 43]
    voicings = [
        [48, 55, 60, 61, 65],
        [48, 55, 60, 63, 67],
        [49, 56, 60, 65, 68],
        [50, 55, 60, 62, 67],
        [51, 56, 60, 63, 68],
        [53, 58, 62, 65, 70],
        [53, 60, 65, 67, 72],
        [55, 60, 62, 67, 70],
    ]

    shred_a = [(0.0, 60), (0.25, 61), (0.5, 60), (0.75, 55), (1.0, 60), (1.25, 65), (1.5, 67), (1.75, 65),
               (2.0, 68), (2.25, 67), (2.5, 61), (2.75, 60), (3.0, 67), (3.5, 72)]
    shred_b = [(0.0, 72), (0.25, 73), (0.5, 72), (0.75, 70), (1.0, 67), (1.5, 65),
               (2.0, 68), (2.25, 67), (2.5, 65), (2.75, 61), (3.0, 60), (3.5, 67)]

    storm_mel = [
        (0.0,  72, 1.5, 0.90), (1.5, 73, 0.5, 0.86), (2.0, 77, 2.0, 0.92),
        (4.0,  79, 1.5, 0.94), (5.5, 77, 0.5, 0.86), (6.0, 75, 1.0, 0.88), (7.0, 73, 1.0, 0.86),
        (8.0,  72, 2.0, 0.90), (10.0, 70, 1.0, 0.84), (11.0, 67, 1.0, 0.82),
        (12.0, 72, 1.5, 0.88), (13.5, 75, 1.0, 0.88), (14.5, 79, 1.5, 0.92),
        (16.0, 80, 2.0, 0.94), (18.0, 79, 1.0, 0.90), (19.0, 77, 1.0, 0.88),
        (20.0, 82, 1.5, 0.94), (21.5, 80, 1.0, 0.90), (22.5, 79, 1.5, 0.90),
        (24.0, 77, 1.5, 0.92), (25.5, 79, 1.0, 0.92), (26.5, 84, 1.5, 0.96),
        (28.0, 79, 3.2, 0.94),
    ]

    # Samurai War Conch (Horagai) & Massive Dora War Gongs!
    mx.add_stereo(synth_horagai_conch(midi_note=48.0, dur_sec=4.2, vel=0.80, seed=12001), 0.0, reverb=0.66)
    mx.add_stereo(synth_horagai_conch(midi_note=48.0, dur_sec=4.4, vel=0.84, seed=12002), 40 * 4.0 * mx.beat_sec, reverb=0.66)
    for gbar in (0, 16, 32, 44, 60):
        mx.add_stereo(synth_dora_gong(freq_hz=87.3, dur_sec=7.2, vel=0.84, seed=12100 + gbar), gbar * 4.0 * mx.beat_sec, reverb=0.62)

    for bar in range(total_bars):
        b0 = bar * 4.0
        r = roots[bar % 8]
        v = voicings[bar % 8]
        in_conch_intro = bar < 4
        in_taiko_break = 36 <= bar < 44

        # 1. Roaring Jushichigen Bass Koto
        mx.add_mono(synth_jushichigen_bass(r, dur_sec=1.6 * mx.beat_sec, vel=0.90, seed=12200 + bar), b0 * mx.beat_sec, pan=-0.06, reverb=0.24)
        mx.add_mono(synth_jushichigen_bass(r, dur_sec=1.5 * mx.beat_sec, vel=0.84, seed=12300 + bar), (b0 + 2.0) * mx.beat_sec, pan=-0.08, reverb=0.24)

        # 2. Blazing Tsugaru Shamisen & Biwa Sawari Fury!
        if not in_conch_intro and not in_taiko_break:
            pat = shred_a if bar % 2 == 0 else shred_b
            for st, note in pat:
                mx.play(bank, PRESETS["shamisen"], b0 + st, note, 0.30, vel=0.88, human_ms=3.5, pan_override=-0.22)
            mx.add_mono(synth_tsugaru_tataki(r + 12, dur_sec=0.34, vel=0.88, seed=12400 + bar), b0 * mx.beat_sec, pan=-0.28, reverb=0.22)
        mx.add_mono(synth_biwa_sawari(r + 12, dur_sec=1.5, vel=0.82, sawari_amt=0.76, seed=12500 + bar), b0 * mx.beat_sec, pan=0.34, reverb=0.36)

        # 3. Relentless Full Kumi-Daiko Barrage (Odaiko + Okedo + Shime + Otsuzumi + Kane + Chappa!)
        for st, vl in [(0.0, 0.94), (1.0, 0.74), (1.5, 0.80), (2.0, 0.88), (3.0, 0.84)]:
            if in_conch_intro and st not in (0.0, 2.0):
                continue
            mx.add_mono(synth_odaiko(freq_hz=52.0, vel=vl, dur_sec=0.9, seed=12600 + bar * 6 + int(st * 2)),
                        (b0 + st) * mx.beat_sec, pan=0.0, reverb=0.28)
        for st in (0.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5):
            rim = (st in (0.5, 2.5))
            mx.add_mono(synth_shime_daiko(rim=rim, vel=0.82 if not rim else 0.64, pitch_scale=1.08, seed=12700 + bar * 8 + int(st * 2)),
                        (b0 + st) * mx.beat_sec, pan=0.16 if rim else -0.16, reverb=0.24)
            mx.add_mono(synth_okedo_daiko(freq_hz=154.0, rim=(st in (1.5, 3.5)), vel=0.78 if in_taiko_break else 0.72, seed=12800 + bar * 8 + int(st * 2)),
                        (b0 + st) * mx.beat_sec, pan=-0.22 if st % 1 == 0 else 0.22, reverb=0.24)

        mx.add_mono(synth_otsuzumi(vel=0.86, seed=12900 + bar), (b0 + 1.0) * mx.beat_sec, pan=0.28, reverb=0.28)
        mx.add_mono(synth_otsuzumi(vel=0.88, seed=12950 + bar), (b0 + 3.0) * mx.beat_sec, pan=0.28, reverb=0.28)
        if not in_conch_intro:
            mx.add_mono(synth_chappa(open_cym=True, vel=0.60, seed=13000 + bar), (b0 + 2.0) * mx.beat_sec, pan=-0.34, reverb=0.32)
            mx.add_mono(synth_kane_bell(accent=True, vel=0.46, seed=13050 + bar), (b0 + 0.0) * mx.beat_sec, pan=0.36, reverb=0.30)
            mx.add_mono(synth_kane_bell(accent=False, vel=0.38, seed=13080 + bar), (b0 + 2.0) * mx.beat_sec, pan=0.36, reverb=0.30)

        if bar in (2, 42):
            add_hyoshigi_kizami(mx, b0 * mx.beat_sec, 7.2 * mx.beat_sec, hits=15, vel_start=0.58, vel_end=0.98, pan=0.20, reverb=0.36)

        if bar >= 44 and bar < 68:
            for st in (0.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5):
                mx.play(bank, PRESETS["koto"], b0 + st, v[int(st * 2) % len(v)] + 12, 0.45, vel=0.62, human_ms=3.5, pan_override=0.32)

    # Storm Battle Leads (Shakuhachi + Shinobue + Ryuteki + Kokyu + Nohkan Hishigi + Hichiriki!)
    for sbar, layer in [(4, "shaku"), (12, "shinobue"), (20, "full"), (28, "full"), (44, "full"), (52, "full"), (60, "full"), (68, "shaku")]:
        for bt, n, dur, v in storm_mel:
            if layer == "shaku":
                mx.play(bank, PRESETS["shakuhachi"], sbar * 4.0 + bt, n, dur, vel=v, human_ms=7.0, pan_override=0.04)
            elif layer == "shinobue":
                mx.play(bank, PRESETS["shinobue"], sbar * 4.0 + bt, n, dur, vel=v, human_ms=6.5, pan_override=0.14)
                mx.add_mono(synth_kokyu_bowed(n - 12, dur * mx.beat_sec, vel=v * 0.80), (sbar * 4.0 + bt) * mx.beat_sec, pan=-0.18, reverb=0.44)
            else:
                mx.play(bank, PRESETS["shakuhachi"], sbar * 4.0 + bt, n, dur, vel=v * 0.96, human_ms=6.5, pan_override=-0.12)
                mx.add_mono(synth_ryuteki(n, dur * mx.beat_sec, vel=v * 0.90, glide_from=-1.0), (sbar * 4.0 + bt) * mx.beat_sec, pan=0.18, reverb=0.44)
                mx.add_mono(synth_kokyu_bowed(n - 12, dur * mx.beat_sec, vel=v * 0.78), (sbar * 4.0 + bt) * mx.beat_sec, pan=-0.22, reverb=0.42)
    for nbar in (19, 43, 59):
        mx.add_mono(synth_nohkan_hishigi(84, 2.0, vel=0.70, shriek=True), (nbar * 4.0 + 2.0) * mx.beat_sec, pan=0.24, reverb=0.60)
    mx.add_mono(synth_hichiriki_embai(72, 2.8, glide_from_semitones=-2.0, vel=0.64), 36 * 4.0 * mx.beat_sec, pan=-0.18, reverb=0.58)

    stereo = mx.mixdown(
        rt60=1.9, predelay_ms=16.0, reverb_brightness=0.60, reverb_return=0.48,
        delay_beats=0.5, delay_feedback=0.24, delay_lp_hz=2900.0, delay_return=0.18,
        chorus_rate=0.30, chorus_depth_ms=2.4, chorus_return=0.16,
        warmth=0.20, width=1.24, low_shelf_db=3.4, mid_dip_db=-1.0, high_shelf_db=1.4,
        target_rms_db=-10.8, seed=4606,
    )
    return export_audio(stereo, OUT_DIR / "06_ext_wagakki_combat_hyakki.mp3", title="Hyakki Yagyo Storm (Horde / All-Out Combat — Pure Wagakki)")


# =============================================================================
# 07 [INTERACTION — NPC DIALOGUE / SHOP]: TEA & TALISMAN TALK (茶と御札の語らい)
# 86 BPM, 46 bars (~2:08) — Intimate, warm, unobtrusive classical Wagakki
# conversation theme so NPC dialogue, Shrine/Gunsmith menus & file reading shine!
# Gentle 13-String Koto (+ Oshide), velvety Jushichigen, airy Shakuhachi &
# Ryuteki whispers, soft Kotsuzumi taps, delicate Orin & Sho warmth.
# =============================================================================
def compose_interaction_tea(bank: RolandBank) -> dict:
    bpm = 86.0
    total_bars = 46
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=7.0, seed=4707)

    # Gentle F Yo / Ritsu tea-house harmony (F - G - A - C - D)
    prog = [
        (41, [53, 60, 65, 67, 72], "ichi_d"),   # F add9
        (38, [50, 57, 62, 65, 69], "ichi_d"),   # Dm7
        (34, [46, 53, 57, 62, 65], "ichi_d"),   # Bbmaj7
        (36, [48, 55, 60, 62, 67], "ichi_d"),   # Csus2
        (41, [53, 60, 65, 69, 72], "ichi_d"),   # F
        (45, [57, 64, 67, 72, 74], "oshiki_a"), # Am7(11)
        (34, [46, 53, 58, 62, 65], "ichi_d"),   # Bb add9
        (36, [48, 55, 60, 64, 67], "ichi_d"),   # C -> F
    ]

    # Friendly, unhurried conversational melody with generous 'Ma' (space for dialogue!)
    tea_mel = [
        (0.5,  77, 1.5, 0.68), (2.5, 79, 1.5, 0.66),
        (4.0,  81, 2.5, 0.72), (7.0, 77, 1.0, 0.62),
        (8.5,  74, 2.0, 0.66), (11.0, 72, 1.5, 0.62),
        (13.0, 74, 2.5, 0.64),
        (16.5, 77, 1.5, 0.70), (18.5, 81, 1.5, 0.72),
        (20.0, 84, 2.5, 0.74), (23.0, 81, 1.0, 0.66),
        (24.5, 79, 2.0, 0.68), (27.0, 77, 1.5, 0.66),
        (29.0, 72, 2.5, 0.64),
    ]

    for obar, freq in [(0, 587.33), (16, 698.46), (32, 587.33)]:
        mx.add_stereo(synth_orin_bowl(freq_hz=freq, dur_sec=7.0, vel=0.40), obar * 4.0 * mx.beat_sec, reverb=0.74)
    for sbar in (7, 23, 39):
        mx.add_stereo(synth_kagura_suzu(dur_sec=1.3, shakes=3, vel=0.32, seed=13100 + sbar), (sbar * 4.0 + 3.0) * mx.beat_sec, reverb=0.70)
    for sbar in range(0, total_bars, 8):
        mx.add_stereo(synth_sho_aitake(AITAKE["ichi_d"], dur_sec=18.0, attack=2.8, release=3.6, gain=0.28, brightness=0.52),
                      sbar * 4.0 * mx.beat_sec, reverb=0.68)

    arp = [0, 2, 1, 3, 4, 2, 1, 3]
    for bar in range(total_bars):
        b0 = bar * 4.0
        root, v, _ = prog[bar % 8]
        in_calm = (bar < 6) or (bar >= 40)

        # Warm soft Jushichigen tea-house bass
        mx.add_mono(synth_jushichigen_bass(root, dur_sec=3.6 * mx.beat_sec, vel=0.64 if in_calm else 0.72, seed=13200 + bar),
                    b0 * mx.beat_sec, pan=-0.08, reverb=0.46)

        # Delicate 13-String Koto fingerpicking + Oshide
        for step, idx in enumerate(arp):
            if step in (3, 7) and in_calm:
                continue
            mx.play(bank, PRESETS["koto"], b0 + step * 0.5, v[idx] + 12, 1.45,
                    vel=(0.58 if step % 2 == 0 else 0.44), human_ms=12.0,
                    pan_override=-0.26 if step % 2 == 0 else 0.28)
        if bar % 2 == 1:
            mx.add_mono(synth_koto_oshide(v[2] + 12, bend_semitones=1.0, dur_sec=2.2, vel=0.54),
                        (b0 + 2.0) * mx.beat_sec, pan=0.32, reverb=0.58)

        # Soft playful Kotsuzumi + woodblock conversation pulse
        if not in_calm:
            mx.add_mono(synth_kotsuzumi(base_hz=206.0, bend_ratio=1.22, vel=0.46, seed=13300 + bar), b0 * mx.beat_sec, pan=-0.18, reverb=0.50)
            mx.add_mono(synth_kotsuzumi(base_hz=228.0, bend_ratio=1.26, vel=0.40, seed=13400 + bar), (b0 + 2.5) * mx.beat_sec, pan=-0.14, reverb=0.50)
            if bar % 2 == 0:
                mx.add_mono(synth_mokugyo(freq_hz=410.0, vel=0.22, seed=13500 + bar), (b0 + 1.5) * mx.beat_sec, pan=0.24, reverb=0.54)
        # Light Shamisen friendly punctuation in middle verses
        if 14 <= bar < 38 and bar % 2 == 0:
            for st, ni in [(1.0, 2), (2.5, 4), (3.5, 3)]:
                mx.play(bank, PRESETS["shamisen"], b0 + st, v[ni] + 12, 0.55, vel=0.44, human_ms=9.0, pan_override=-0.32)

    # Gentle Conversational Voices (Shakuhachi -> Ryuteki -> Warm Kokyu!)
    for bt, n, dur, v in tea_mel:
        mx.play(bank, PRESETS["shakuhachi"], 6 * 4.0 + bt, n, dur, vel=v, human_ms=14.0, pan_override=0.06)
    for bt, n, dur, v in tea_mel:
        mx.add_mono(synth_ryuteki(n, dur * mx.beat_sec, vel=v * 0.86, glide_from=-1.0), (16 * 4.0 + bt) * mx.beat_sec, pan=0.14, reverb=0.60)
    for bt, n, dur, v in tea_mel:
        mx.add_mono(synth_kokyu_bowed(n, dur * mx.beat_sec, vel=v * 0.78, glide_from=-1.0), (26 * 4.0 + bt) * mx.beat_sec, pan=-0.14, reverb=0.62)
    for bt, n, dur, v in tea_mel[:7]:
        mx.play(bank, PRESETS["shakuhachi"], 36 * 4.0 + bt, n, dur, vel=v * 0.86, human_ms=14.0, pan_override=0.04)

    stereo = mx.mixdown(
        rt60=2.8, predelay_ms=24.0, reverb_brightness=0.56, reverb_return=0.70,
        delay_beats=0.75, delay_feedback=0.30, delay_lp_hz=2500.0, delay_return=0.28,
        chorus_rate=0.26, chorus_depth_ms=3.2, chorus_return=0.24,
        warmth=0.16, width=1.16, low_shelf_db=2.0, mid_dip_db=-1.2, high_shelf_db=0.8,
        target_rms_db=-14.6, seed=4707,
    )
    return export_audio(stereo, OUT_DIR / "07_ext_wagakki_interaction_tea.mp3", title="Tea & Talisman Talk (NPC Dialogue / Shop Interaction — Pure Wagakki)")


# =============================================================================
# 08 [INTERACTION — TRADE / BARTER / BENCH]: SANCTUARY PACT & SCALES (聖域の取引)
# 102 BPM, 52 bars (~2:02) — Clever, crisp Japanese merchant / Trade Pact /
# Gunsmith & Crafting Workbench interaction groove!
# Agile Shamisen barter plucks, crystalline Koto chords, witty Hyoshigi clappers,
# crisp Kotsuzumi + Otsuzumi dialogue rhythm, charming Shinobue & Shakuhachi!
# =============================================================================
def compose_interaction_trade(bank: RolandBank) -> dict:
    bpm = 102.0
    total_bars = 52
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=5.5, seed=4808)

    # Smart, nimble A In-Sen / Yo merchant progression (Am7 - Fmaj7 - G6 - Em7 - Dm7 - E7sus)
    prog = [
        (45, [57, 64, 67, 71, 74]),  # Am11
        (41, [53, 60, 64, 67, 72]),  # Fmaj9
        (43, [55, 62, 64, 67, 71]),  # G6
        (40, [52, 59, 64, 67, 71]),  # Em7
        (38, [50, 57, 62, 64, 69]),  # Dm9
        (45, [57, 62, 64, 69, 72]),  # Am7
        (43, [55, 60, 62, 67, 71]),  # Gsus
        (40, [52, 57, 59, 64, 67]),  # Esus4 -> Am
    ]

    barter_1 = [(0.0, 69, 0.78), (0.5, 72, 0.64), (1.0, 74, 0.76), (1.5, 72, 0.66),
                (2.0, 69, 0.78), (2.5, 67, 0.64), (3.0, 64, 0.74), (3.5, 67, 0.68)]
    barter_2 = [(0.0, 64, 0.76), (0.75, 69, 0.74), (1.5, 72, 0.76), (2.0, 74, 0.78),
                (2.5, 72, 0.66), (3.0, 69, 0.74), (3.5, 67, 0.68)]

    trade_mel = [
        (0.0,  81, 1.0, 0.76), (1.0, 79, 0.5, 0.70), (1.5, 76, 1.5, 0.76), (3.0, 79, 1.0, 0.74),
        (4.0,  81, 1.5, 0.80), (5.5, 84, 1.0, 0.80), (6.5, 83, 1.3, 0.76),
        (8.0,  79, 1.5, 0.76), (9.5, 76, 1.0, 0.72), (10.5, 74, 1.5, 0.74),
        (12.0, 76, 2.8, 0.74),
        (16.0, 74, 1.0, 0.74), (17.0, 76, 1.0, 0.76), (18.0, 79, 1.5, 0.80), (19.5, 81, 0.5, 0.74),
        (20.0, 84, 1.5, 0.82), (21.5, 83, 1.0, 0.78), (22.5, 81, 1.5, 0.78),
        (24.0, 79, 1.0, 0.76), (25.0, 76, 1.0, 0.74), (26.0, 74, 1.0, 0.72), (27.0, 76, 1.0, 0.74),
        (28.0, 79, 1.5, 0.78), (29.5, 81, 2.2, 0.78),
    ]

    for bar in range(total_bars):
        b0 = bar * 4.0
        root, v = prog[bar % 8]
        in_intro = bar < 4
        in_weigh = 28 <= bar < 36  # Quiet "weighing the offer" bridge!

        # 1. Crisp Jushichigen Bass Koto
        mx.add_mono(synth_jushichigen_bass(root, dur_sec=1.8 * mx.beat_sec, vel=0.76, seed=14100 + bar), b0 * mx.beat_sec, pan=-0.08, reverb=0.34)
        if not in_weigh:
            mx.add_mono(synth_jushichigen_bass(root + 7, dur_sec=1.2 * mx.beat_sec, vel=0.62, seed=14200 + bar), (b0 + 2.0) * mx.beat_sec, pan=-0.12, reverb=0.34)

        # 2. Nimble Shamisen barter groove + Koto crystalline chords!
        if not in_weigh or bar >= 32:
            pat = barter_1 if bar % 2 == 0 else barter_2
            for st, note, vl in pat:
                mx.play(bank, PRESETS["shamisen"], b0 + st, note, 0.46, vel=vl * (0.86 if in_intro else 1.0), human_ms=6.5, pan_override=-0.26)
            mx.add_mono(synth_tsugaru_tataki(root + 12, dur_sec=0.38, vel=0.60, seed=14300 + bar), b0 * mx.beat_sec, pan=-0.30, reverb=0.28)

        for st in (0.5, 1.5, 2.5, 3.5):
            idx = int(st * 2) % len(v)
            mx.play(bank, PRESETS["koto"], b0 + st, v[idx] + 12, 0.80, vel=0.58 if not in_weigh else 0.50, human_ms=7.0, pan_override=0.30)
        if bar in (11, 27, 35, 51):
            for gi, gn in enumerate([57, 60, 64, 67, 69, 72, 74, 76, 79, 81, 84]):
                mx.play(bank, PRESETS["koto"], b0 + 2.3 + gi * 0.12, gn, 1.3, vel=0.46 + gi * 0.02, human_ms=5.0)

        # 3. Clever Noh Kotsuzumi + Otsuzumi + Hyoshigi wooden scale clicks!
        mx.add_mono(synth_kotsuzumi(base_hz=216.0, bend_ratio=1.28, vel=0.68, seed=14400 + bar), b0 * mx.beat_sec, pan=-0.18, reverb=0.38)
        mx.add_mono(synth_otsuzumi(vel=0.58, seed=14500 + bar), (b0 + 1.0) * mx.beat_sec, pan=0.22, reverb=0.34)
        mx.add_mono(synth_kotsuzumi(base_hz=240.0, bend_ratio=1.32, vel=0.64, seed=14600 + bar), (b0 + 2.0) * mx.beat_sec, pan=-0.16, reverb=0.38)
        mx.add_mono(synth_otsuzumi(vel=0.62, seed=14700 + bar), (b0 + 3.0) * mx.beat_sec, pan=0.24, reverb=0.34)
        if not in_intro and not in_weigh:
            for st, rim, vl in [(0.5, True, 0.44), (1.5, True, 0.46), (2.5, True, 0.44), (3.5, True, 0.48)]:
                mx.add_mono(synth_shime_daiko(rim=rim, vel=vl, pitch_scale=1.06, seed=14800 + bar * 8 + int(st * 2)),
                            (b0 + st) * mx.beat_sec, pan=0.14, reverb=0.32)
        if in_weigh:
            for st in (0.0, 2.0):
                mx.add_mono(synth_hyoshigi(pitch_scale=1.06 if st == 0 else 1.0, vel=0.54, seed=14900 + bar * 2 + int(st)),
                            (b0 + st) * mx.beat_sec, pan=0.30, reverb=0.42)
            if bar == 34:
                add_hyoshigi_kizami(mx, b0 * mx.beat_sec, 7.2 * mx.beat_sec, hits=12, vel_start=0.46, vel_end=0.84, pan=0.20, reverb=0.42)
        elif bar % 4 == 3:
            mx.add_mono(synth_hyoshigi(pitch_scale=1.08, vel=0.48, seed=15000 + bar), (b0 + 3.0) * mx.beat_sec, pan=0.32, reverb=0.38)
            mx.add_mono(synth_hyoshigi(pitch_scale=1.0, vel=0.52, seed=15050 + bar), (b0 + 3.5) * mx.beat_sec, pan=0.32, reverb=0.38)
        if bar % 8 == 7:
            mx.add_stereo(synth_kagura_suzu(dur_sec=1.1, shakes=3, vel=0.38, seed=15100 + bar), (b0 + 3.0) * mx.beat_sec, reverb=0.58)

    # Charming Trade Call-and-Response (Shakuhachi <-> Shinobue <-> Ryuteki!)
    for sbar, kind in [(4, "shakuhachi"), (12, "shinobue"), (20, "ryuteki"), (36, "duet"), (44, "shakuhachi")]:
        for bt, n, dur, v in trade_mel:
            if kind == "shakuhachi":
                mx.play(bank, PRESETS["shakuhachi"], sbar * 4.0 + bt, n, dur, vel=v, human_ms=10.0, pan_override=-0.06)
            elif kind == "shinobue":
                mx.play(bank, PRESETS["shinobue"], sbar * 4.0 + bt, n, dur, vel=v * 0.92, human_ms=8.0, pan_override=0.14)
            elif kind == "ryuteki":
                mx.add_mono(synth_ryuteki(n, dur * mx.beat_sec, vel=v * 0.88, glide_from=-1.0), (sbar * 4.0 + bt) * mx.beat_sec, pan=0.16, reverb=0.48)
            else:
                mx.play(bank, PRESETS["shinobue"], sbar * 4.0 + bt, n, dur, vel=v * 0.90, human_ms=8.0, pan_override=0.16)
                mx.play(bank, PRESETS["shakuhachi"], sbar * 4.0 + bt, n - 12, dur, vel=v * 0.72, human_ms=10.0, pan_override=-0.16)

    stereo = mx.mixdown(
        rt60=2.0, predelay_ms=18.0, reverb_brightness=0.60, reverb_return=0.54,
        delay_beats=0.5, delay_feedback=0.26, delay_lp_hz=2900.0, delay_return=0.22,
        chorus_rate=0.32, chorus_depth_ms=2.6, chorus_return=0.18,
        warmth=0.15, width=1.18, low_shelf_db=2.2, mid_dip_db=-1.0, high_shelf_db=1.0,
        target_rms_db=-13.2, seed=4808,
    )
    return export_audio(stereo, OUT_DIR / "08_ext_wagakki_interaction_trade.mp3", title="Sanctuary Pact & Scales (Trade / Crafting Interaction — Pure Wagakki)")


def main():
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    bank = RolandBank()
    print(f"Rendering 8 Extended Pure Wagakki Core OSTs (Lobby / Interaction / Gacha / Combat) -> {OUT_DIR} ...")
    tracks = [
        ("LOBBY",       "01 Sanctuary Lantern Courtyard (Lobby Main)",    "01_ext_wagakki_lobby_courtyard.mp3",   "80 BPM · E Ritsu / Yo",       "13-String Koto (+ Oshide), Jushichigen, Shakuhachi, Ryuteki, Kokyu, Sho, Kotsuzumi, Orin, Kagura-suzu", compose_lobby_courtyard),
        ("LOBBY",       "02 Shimokawa Night Market (Lobby Alt / Market)", "02_ext_wagakki_lobby_market.mp3",      "96 BPM · D Yo Swing",         "Tsugaru Shamisen (+ Tataki), Koto, Jushichigen, Shinobue, Ryuteki, Shakuhachi, Kotsuzumi, Otsuzumi, Hyoshigi", compose_lobby_market),
        ("INTERACTION", "07 Tea & Talisman Talk (NPC Dialogue / Shop)",   "07_ext_wagakki_interaction_tea.mp3",   "86 BPM · F Yo / Ritsu",       "Delicate Koto (+ Oshide), Jushichigen, Airy Shakuhachi, Ryuteki, Warm Kokyu, Soft Kotsuzumi, Mokugyo, Sho, Orin", compose_interaction_tea),
        ("INTERACTION", "08 Sanctuary Pact & Scales (Trade / Workbench)", "08_ext_wagakki_interaction_trade.mp3", "102 BPM · A In-Sen / Yo",     "Agile Shamisen (+ Tataki), Crystalline Koto, Shinobue, Shakuhachi, Ryuteki, Kotsuzumi, Otsuzumi, Hyoshigi Kizami", compose_interaction_trade),
        ("GACHA",       "03 Reliquary of Golden Seals (Gacha Main)",      "03_ext_wagakki_gacha_reliquary.mp3",   "94 BPM · D Hirajoshi / Yo",   "Cascading Koto (+ Sararin Gliss), Sho, Ryuteki, Shakuhachi, Kokyu, Shamisen, Kotsuzumi, Shime-daiko, Orin, Kagura-suzu", compose_gacha_reliquary),
        ("GACHA",       "04 Kitsune's Fortune Fever (Gacha Multi/Fever)", "04_ext_wagakki_gacha_fever.mp3",       "114 BPM · G Yo Festival",     "Tsugaru Shamisen, Koto, Shinobue, Ryuteki, Shakuhachi, Odaiko, Okedo-daiko, Kane Lucky Bell, Chappa, Kagura-suzu", compose_gacha_fever),
        ("COMBAT",      "05 Steel & Bamboo Ambush (Combat Jo-Ha-Kyu)",    "05_ext_wagakki_combat_ambush.mp3",     "112→136 BPM · E In-Sen",      "Biwa Sawari, Tsugaru Shamisen, Full Kumi-Daiko, Kotsuzumi/Otsuzumi, Mokugyo, Hyoshigi Kizami, Shakuhachi, Kokyu, Nohkan", compose_combat_ambush),
        ("COMBAT",      "06 Hyakki Yagyo Storm (Horde / All-Out Combat)", "06_ext_wagakki_combat_hyakki.mp3",     "138 BPM · C In-Sen / Iwato",  "Horagai War Conch, Odaiko/Okedo/Shime Barrage, 16th Tsugaru Shamisen, Biwa, Shakuhachi, Ryuteki, Nohkan Hishigi, Hichiriki, Dora", compose_combat_hyakki),
    ]
    manifest = []
    force = "--force" in sys.argv
    cached_meta = {
        "01_ext_wagakki_lobby_courtyard.mp3":   {"duration_sec": 144.0,  "rms_db": -10.99, "peak_db": -1.0},
        "02_ext_wagakki_lobby_market.mp3":      {"duration_sec": 130.0,  "rms_db": -10.43, "peak_db": -1.0},
        "07_ext_wagakki_interaction_tea.mp3":   {"duration_sec": 128.37, "rms_db": -11.7,  "peak_db": -1.0},
        "08_ext_wagakki_interaction_trade.mp3": {"duration_sec": 122.35, "rms_db": -10.56, "peak_db": -1.0},
        "03_ext_wagakki_gacha_reliquary.mp3":   {"duration_sec": 132.77, "rms_db": -10.09, "peak_db": -1.0},
        "04_ext_wagakki_gacha_fever.mp3":       {"duration_sec": 126.32, "rms_db": -9.77,  "peak_db": -1.0},
        "05_ext_wagakki_combat_ambush.mp3":     {"duration_sec": 134.92, "rms_db": -9.39,  "peak_db": -0.99},
    }
    for pillar, label, fname, tempo, instruments, fn in tracks:
        mp3_path = OUT_DIR / fname
        if (not force) and mp3_path.exists() and mp3_path.stat().st_size > 100_000 and fname in cached_meta:
            info = dict(cached_meta[fname])
            info["size_kb"] = round(mp3_path.stat().st_size / 1024.0, 1)
            info["pillar"] = pillar
            info["label"] = label
            info["file"] = fname
            info["tempo"] = tempo
            info["instruments"] = instruments
            info["render_sec"] = 0.0
            manifest.append(info)
            print(f"  -> [{pillar}] Skipping already-rendered {label} ({info['size_kb']} KB)", flush=True)
            continue
        t0 = time.time()
        print(f"  -> [{pillar}] Rendering {label}...", flush=True)
        info = fn(bank)
        dt = time.time() - t0
        info["pillar"] = pillar
        info["label"] = label
        info["file"] = fname
        info["tempo"] = tempo
        info["instruments"] = instruments
        info["render_sec"] = round(dt, 1)
        manifest.append(info)
        print(f"     DONE in {dt:.1f}s | dur={info['duration_sec']}s | {info['size_kb']} KB | RMS={info['rms_db']} dB | Peak={info['peak_db']} dB", flush=True)

    (OUT_DIR / "manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print(f"\nALL 8 EXTENDED WAGAKKI CORE OSTs RENDERED -> {OUT_DIR / 'manifest.json'}")


if __name__ == "__main__":
    main()
