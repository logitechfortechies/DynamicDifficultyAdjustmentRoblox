"""
100% PURE TRADITIONAL JAPANESE (WAGAKKI) FULL-ORCHESTRA OST — Batch 2 (Jo-Ha-Kyu Slow -> Fast!):
  Saved into audio/ost_japanese/ (audio/ost/ stays untouched for review!)
  03: Hyakki Yagyo — Horde Triggered Combat   (Slow 72 -> Fast 136 BPM, ~3:12, Seamless Loop)
  05: Kurogane no Oni — Cursed Shogun Boss    (Slow 70 -> 136 -> 76 -> 144 BPM, ~3:16, Seamless Loop)
  06: Yomi no Daitengu — Storm Lord Boss      (Slow 74 -> 144 -> 78 -> 150 BPM, ~3:12, Seamless Loop)
  ZERO Western instruments!
"""

from __future__ import annotations

import json
import sys
import time
from pathlib import Path

import numpy as np

THIS_DIR = Path(__file__).resolve().parent
ROOT = THIS_DIR.parent.parent
OUT_DIR = ROOT / "audio" / "ost_japanese"
sys.path.insert(0, str(THIS_DIR))

from engine import PRESETS, RolandBank, export_audio, synth_bonsho_bell, synth_rain_bed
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
# TRACK 03: HYAKKI YAGYO — HORDE TRIGGERED (100% PURE WAGAKKI, 72 -> 136 BPM!)
# =============================================================================
def compose_fulljp_horde(bank: RolandBank) -> dict:
    tmap = TempoMap([
        (0.0,    72.0),
        (16.0,   78.0),
        (32.0,  114.0),
        (32.1,  126.0),
        (176.0, 134.0),
        (240.0, 136.0),
        (240.2,  78.0),
        (256.0,  86.0),
        (272.0, 126.0),
        (272.1, 136.0),
        (384.0, 136.0),
    ])
    mx = DynamicMixer(tmap, total_beats=384.0, tail_sec=7.5, seed=3303)

    # D In-Sen / Iwato demon-parade progressions
    cycle_A = [
        (38, [50, 55, 57, 62], [62, 62, 63, 62, 60, 62, 65, 63]),
        (38, [50, 55, 57, 62], [62, 62, 63, 62, 67, 65, 63, 62]),
        (39, [51, 55, 58, 63], [63, 63, 65, 63, 62, 63, 67, 65]),
        (38, [50, 55, 57, 62], [62, 65, 63, 62, 60, 57, 60, 62]),
        (43, [55, 58, 62, 67], [67, 67, 69, 67, 65, 63, 62, 63]),
        (39, [51, 55, 58, 63], [63, 62, 63, 67, 65, 63, 62, 60]),
        (45, [52, 57, 60, 64], [69, 67, 65, 63, 62, 60, 62, 64]),
        (45, [55, 57, 62, 64], [69, 69, 70, 69, 67, 65, 63, 62]),
    ]
    cycle_H = [
        (38, [50, 57, 62, 63], [74, 74, 75, 74, 72, 74, 77, 75]),
        (41, [53, 57, 60, 65], [77, 75, 74, 72, 74, 75, 74, 72]),
        (46, [58, 62, 65, 70], [70, 70, 72, 70, 69, 70, 74, 72]),
        (45, [57, 60, 64, 69], [69, 70, 69, 67, 65, 63, 62, 69]),
        (43, [55, 58, 62, 67], [67, 69, 70, 74, 72, 70, 69, 67]),
        (39, [51, 55, 58, 63], [75, 74, 72, 70, 69, 67, 65, 63]),
        (44, [56, 60, 63, 68], [68, 72, 74, 75, 74, 72, 68, 67]),
        (45, [55, 57, 62, 67], [69, 67, 65, 63, 69, 70, 69, 67]),
    ]
    mel_warrior = [
        (0.0,  74, 1.5, 0.78), (1.5, 75, 0.5, 0.74), (2.0, 74, 1.0, 0.74), (3.0, 72, 1.0, 0.70),
        (4.0,  77, 2.0, 0.80), (6.0, 75, 1.0, 0.74), (7.0, 74, 1.0, 0.72),
        (8.0,  79, 2.5, 0.82), (10.5, 77, 1.5, 0.76),
        (12.0, 74, 3.0, 0.76),
        (16.0, 82, 2.0, 0.84), (18.0, 81, 1.0, 0.78), (19.0, 79, 1.0, 0.76),
        (20.0, 77, 2.0, 0.80), (22.0, 75, 2.0, 0.76),
        (24.0, 74, 1.5, 0.78), (25.5, 72, 2.5, 0.78), (28.0, 74, 3.0, 0.82),
    ]

    # Opening Horde Omen: Horagai War Conch + Giant Bonsho + Orin + Sho Iwato + Hichiriki + Accelerating Hyoshigi!
    mx.add_stereo(synth_horagai_conch(midi_note=50, dur_sec=5.0, vel=0.88), 0.1, reverb=0.72)  # D3 Horagai!
    mx.add_stereo(synth_bonsho_bell(freq_hz=73.42, dur_sec=10.5, gain=0.46), 0.0, reverb=0.74)
    mx.add_stereo(synth_orin_bowl(freq_hz=587.33, dur_sec=8.5, vel=0.62), 0.3, reverb=0.78)
    mx.add_stereo(synth_sho_aitake(AITAKE["iwato_d"], dur_sec=mx.b2s(30.0), attack=1.6, release=2.4, gain=0.58, brightness=0.72), 0.2, reverb=0.64)
    mx.add_mono(synth_hichiriki_embai(62, mx.d2s(4.0, 4.2), glide_from_semitones=-2.0, vel=0.76), mx.b2s(4.0), pan=-0.20, reverb=0.64)
    mx.add_mono(synth_hichiriki_embai(63, mx.d2s(10.0, 4.5), glide_from_semitones=-1.5, vel=0.80), mx.b2s(10.0), pan=-0.18, reverb=0.64)
    add_hyoshigi_kizami(mx, mx.b2s(16.0), mx.d2s(16.0, 15.8), hits=19, vel_start=0.52, vel_end=0.98, pan=0.22, reverb=0.45)

    # Mid-fight Slow Ambush Reset (bars 60..67 -> beat 272!)
    mx.add_stereo(synth_dora_gong(freq_hz=73.42, dur_sec=8.5, vel=0.76), mx.b2s(240.0), reverb=0.70)
    mx.add_stereo(synth_sho_aitake(AITAKE["iwato_d"], dur_sec=mx.d2s(240.0, 30.0), attack=1.2, release=2.0, gain=0.58, brightness=0.78), mx.b2s(240.0), reverb=0.66)
    mx.add_stereo(synth_kagura_suzu(dur_sec=3.2, shakes=8, vel=0.74, seed=333), mx.b2s(244.0), reverb=0.64)
    mx.add_mono(synth_nohkan_hishigi(75, mx.d2s(250.0, 4.5), vel=0.82, shriek=True), mx.b2s(250.0), pan=0.24, reverb=0.64)
    add_hyoshigi_kizami(mx, mx.b2s(256.0), mx.d2s(256.0, 15.8), hits=19, vel_start=0.54, vel_end=0.98, pan=-0.22, reverb=0.44)

    for d_bar in (8, 24, 44, 68):
        mx.add_stereo(synth_dora_gong(freq_hz=73.42, dur_sec=7.0, vel=0.78), mx.b2s(d_bar * 4.0), reverb=0.62)
        mx.add_mono(synth_chappa(open_cym=True, vel=0.82), mx.b2s(d_bar * 4.0), pan=0.28, reverb=0.48)
    mx.add_stereo(synth_horagai_conch(midi_note=50, dur_sec=4.0, vel=0.82), mx.b2s(68 * 4.0), reverb=0.66)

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
        root, chord, sham_riff = cycle_H[bar % 8] if horde else cycle_A[bar % 8]

        if sec_jo or sec_amb:
            li = bar if sec_jo else (bar - 60)
            mx.add_mono(synth_jushichigen_bass(root, dur_sec=mx.d2s(b0, 3.8), vel=0.80, seed=3300 + bar), mx.b2s(b0), reverb=0.40)
            mx.add_mono(synth_kotsuzumi(base_hz=200.0 + li * 4.0, bend_ratio=1.32, vel=0.78), mx.b2s(b0), pan=-0.28, reverb=0.50)
            mx.add_mono(synth_otsuzumi(vel=0.76), mx.b2s(b0 + 2.5), pan=0.28, reverb=0.46)
            mx.add_mono(synth_mokugyo(freq_hz=390.0, vel=0.50), mx.b2s(b0 + 1.0), pan=0.22, reverb=0.52)
            mx.add_mono(synth_biwa_sawari(50 if bar % 2 == 0 else 51, dur_sec=2.2, vel=0.84, sawari_amt=0.86), mx.b2s(b0 + 1.5), pan=-0.30, reverb=0.50)
            mx.add_mono(synth_kokyu_bowed(63 if bar % 2 == 0 else 68, mx.d2s(b0, 4.1), vel=0.58, glide_from=-1.0, eerie=True), mx.b2s(b0), pan=0.22, reverb=0.62)
            if li >= 4:
                step_sz = 0.5 if li < 6 else 0.25
                for st in np.arange(0.0, 4.0, step_sz):
                    v = 0.42 + 0.54 * min(1.0, ((li - 4) * 4.0 + st) / 16.0)
                    mx.add_mono(synth_shime_daiko(rim=(st % 0.5 != 0), vel=v), mx.b2s(b0 + float(st)), pan=0.18, reverb=0.30)
                    mx.add_mono(synth_okedo_daiko(freq_hz=150.0, rim=False, vel=v * 0.85), mx.b2s(b0 + float(st)), pan=-0.20, reverb=0.30)
                mx.add_mono(synth_odaiko(freq_hz=55.0, vel=0.88, dur_sec=1.0), mx.b2s(b0), reverb=0.40)
            continue

        # 1. Driving 17-String Bass Koto (Jushichigen) — pure silk-string bass powerhouse!
        b_pat = [0, 0, 12, 0, 0, 7, 0, 12] if horde else [0, 0, 12, 0, 0, 0, 7, 0]
        for bi, off in enumerate(b_pat):
            if not horde and bi in (3, 5):
                continue
            mx.add_mono(synth_jushichigen_bass(root + off, dur_sec=mx.d2s(b0 + bi * 0.5, 0.70), vel=0.88 if bi in (0, 4) else 0.70, seed=3400 + bar * 8 + bi),
                        mx.b2s(b0 + bi * 0.5), pan=0.0, reverb=0.22)

        # 2. Full Kumi-Daiko Percussion (O-daiko + Okedo-daiko + Shime-daiko Kizami + Chappa + Kane!)
        for ot in ([0.0, 1.5, 2.5] if not horde else [0.0, 0.75, 1.5, 2.5, 3.25]):
            mx.add_mono(synth_odaiko(freq_hz=55.0 if ot == 0 else 62.0, vel=0.92 if ot == 0 else 0.76, dur_sec=0.95), mx.b2s(b0 + ot), reverb=0.36)
            mx.play(bank, PRESETS["taiko"], b0 + ot, 36 if ot == 0 else 40, 0.45, vel=0.70, human_ms=3.0)
        for okt, is_rim, ov in [(1.0, False, 0.88), (2.25, True, 0.60), (3.0, False, 0.90), (3.75, False, 0.72)]:
            mx.add_mono(synth_okedo_daiko(freq_hz=152.0, rim=is_rim, vel=ov), mx.b2s(b0 + okt), pan=-0.16, reverb=0.30)
        sh_pat = [(0.0, False, 0.84), (0.5, True, 0.58), (0.75, True, 0.52), (1.0, False, 0.78),
                  (1.5, True, 0.60), (2.0, False, 0.82), (2.5, True, 0.62), (3.0, False, 0.84), (3.5, True, 0.66)]
        if horde:
            sh_pat.extend([(1.75, False, 0.70), (2.75, False, 0.74), (3.75, False, 0.82)])
        for kt, is_rim, kv in sh_pat:
            mx.add_mono(synth_shime_daiko(rim=is_rim, vel=kv), mx.b2s(b0 + kt), pan=0.22 if is_rim else -0.20, reverb=0.26)
        for ch_t in np.arange(0.0, 4.0, 0.5):
            mx.add_mono(synth_chappa(open_cym=False, vel=0.56 if ch_t % 1.0 == 0 else 0.36), mx.b2s(b0 + float(ch_t)), pan=0.34, reverb=0.28)
        if horde:
            for kb, acc in [(0.0, True), (0.5, False), (1.0, False), (1.5, True), (2.0, True), (2.5, False), (3.0, False), (3.5, True)]:
                mx.add_mono(synth_kane_bell(accent=acc, vel=0.68 if acc else 0.46), mx.b2s(b0 + kb), pan=-0.36, reverb=0.30)
        if bar % 4 == 3:
            for fi, ft in enumerate([2.5, 3.0, 3.25, 3.5, 3.75]):
                mx.add_mono(synth_okedo_daiko(freq_hz=175.0 - fi * 12.0, rim=False, vel=0.76 + fi * 0.04), mx.b2s(b0 + ft), pan=-0.10 + fi * 0.05, reverb=0.30)

        # 3. Blazing Tsugaru Shamisen (+ Tataki skin snap!) + 13-String Koto Cascades + Biwa Sawari + Sho/Kokyu!
        for si, sn in enumerate(sham_riff):
            if sec_a and si in (3, 7):
                continue
            v = 0.84 if si in (0, 2, 5) else 0.66
            mx.play(bank, PRESETS["shamisen"], b0 + si * 0.5, sn, 0.40, vel=v, human_ms=4.0)
            if si in (0, 2, 5):
                mx.add_mono(synth_tsugaru_tataki(sn, dur_sec=0.40, vel=v * 0.90), mx.b2s(b0 + si * 0.5), pan=0.20, reverb=0.28)
        if sec_b or horde or sec_tail:
            kstep = 0.5 if not horde else 0.25
            for ki in range(int(round(4.0 / kstep))):
                mx.play(bank, PRESETS["koto"], b0 + ki * kstep, chord[ki % 4] + 12, 0.55, vel=0.58 if ki % 4 == 0 else 0.42, human_ms=4.0,
                        pan_override=-0.32 if ki % 2 == 0 else 0.32)
        if bar % 2 == 0:
            mx.add_mono(synth_biwa_sawari(root + 12, dur_sec=1.3, vel=0.76, sawari_amt=0.78), mx.b2s(b0), pan=-0.28, reverb=0.36)
            mx.add_stereo(synth_sho_aitake(AITAKE["insen_d" if not horde else "iwato_d"], dur_sec=mx.d2s(b0, 8.0), attack=0.8, release=1.4, gain=0.42 if horde else 0.30, brightness=0.78),
                          mx.b2s(b0), reverb=0.46)
            mx.add_mono(synth_kokyu_bowed(chord[2], mx.d2s(b0, 7.5), vel=0.52 if horde else 0.42, glide_from=-1.0), mx.b2s(b0), pan=0.20, reverb=0.50)
        if horde and bar % 4 == 2:
            mx.add_mono(synth_nohkan_hishigi(86, mx.d2s(b0 + 2.0, 2.0), vel=0.72, shriek=True), mx.b2s(b0 + 2.0), pan=0.24, reverb=0.58)

    # Pure Japanese Warrior Wind Melodies (Ryuteki + Shinobue + Hichiriki + Kokyu!)
    for blk in (24, 32, 44, 52, 68, 76):
        is_pk = blk in (44, 52, 68, 76)
        for bt, n, dur, v in mel_warrior:
            d_s = mx.d2s(blk * 4.0 + bt, dur)
            mx.add_mono(synth_ryuteki(n, d_s, vel=v * (0.94 if is_pk else 0.80), glide_from=-1.0), mx.b2s(blk * 4.0 + bt), pan=-0.16, reverb=0.52, delay=0.18)
            mx.play(bank, PRESETS["shinobue"], blk * 4.0 + bt, n, dur * 0.92, vel=v * (0.92 if is_pk else 0.72), human_ms=5.0)
            if is_pk:
                mx.add_mono(synth_kokyu_bowed(n - 12, d_s, vel=v * 0.76, glide_from=-1.0), mx.b2s(blk * 4.0 + bt), pan=0.20, reverb=0.48)
                if bt in (0.0, 8.0, 16.0, 24.0):
                    mx.add_mono(synth_hichiriki_embai(n - 12, d_s, glide_from_semitones=-2.0, vel=0.74), mx.b2s(blk * 4.0 + bt), pan=-0.24, reverb=0.48)

    stereo = mx.mixdown(
        rt60=2.5, predelay_ms=18.0, reverb_brightness=0.56, reverb_return=0.74,
        delay_beats=0.5, delay_feedback=0.34, delay_lp_hz=2800.0, delay_return=0.38,
        chorus_rate=0.42, chorus_depth_ms=3.8, chorus_return=0.40,
        warmth=0.24, width=1.20, low_shelf_db=2.8, mid_dip_db=-1.4, high_shelf_db=0.9,
        target_rms_db=-13.0, seed=3303,
    )
    return export_audio(stereo, OUT_DIR / "03_jp_horde_hyakki_yagyo.mp3", title="Hyakki Yagyo — Horde Triggered (Pure Traditional Japanese)")


# =============================================================================
# TRACK 05: KUROGANE NO ONI (BOSS 1 — 100% PURE WAGAKKI SAMURAI WARLORD!)
# =============================================================================
def compose_fulljp_boss_shogun(bank: RolandBank) -> dict:
    tmap = TempoMap([
        (0.0,    70.0),
        (16.0,   76.0),
        (32.0,  114.0),
        (32.1,  136.0),
        (176.0, 136.0),
        (176.2,  76.0),
        (192.0,  84.0),
        (208.0, 130.0),
        (208.1, 142.0),
        (360.0, 144.0),
        (416.0, 144.0),
    ])
    mx = DynamicMixer(tmap, total_beats=416.0, tail_sec=8.5, seed=5505)

    # C In-Sen (C, Db, F, G, Bb) + dark Eb/Ab samurai war drama
    prog_P1 = [
        (36, [48, 55, 60, 61]), (37, [49, 55, 61, 63]), (36, [48, 55, 60, 63]), (34, [46, 53, 58, 60]),
        (44, [56, 60, 63, 67]), (41, [53, 56, 60, 65]), (37, [49, 55, 60, 61]), (43, [55, 60, 62, 67]),
    ]
    prog_P2 = [
        (36, [48, 55, 60, 63]), (44, [56, 60, 63, 68]), (41, [53, 56, 60, 65]), (43, [55, 60, 62, 67]),
        (39, [51, 55, 58, 63]), (41, [53, 56, 60, 65]), (37, [49, 53, 56, 61]), (43, [55, 58, 62, 67]),
    ]
    theme_shogun = [
        (0.0,  72, 2.5, 0.86), (2.5, 75, 1.5, 0.82),
        (4.0,  73, 3.0, 0.88), (7.0, 72, 1.0, 0.80),  # Db In-Sen drop!
        (8.0,  79, 2.5, 0.90), (10.5, 80, 1.5, 0.86),
        (12.0, 79, 2.0, 0.88), (14.0, 77, 1.0, 0.82), (15.0, 75, 1.0, 0.80),
        (16.0, 80, 3.0, 0.90), (19.0, 79, 1.0, 0.84),
        (20.0, 77, 2.5, 0.86), (22.5, 75, 1.5, 0.82),
        (24.0, 73, 3.0, 0.88), (27.0, 72, 1.0, 0.82),
        (28.0, 79, 3.5, 0.92),
        (32.0, 84, 2.5, 0.90), (34.5, 85, 1.5, 0.86),
        (36.0, 84, 2.5, 0.88), (38.5, 82, 1.5, 0.84),
        (40.0, 79, 2.5, 0.90), (42.5, 80, 1.5, 0.86),
        (44.0, 79, 2.0, 0.88), (46.0, 77, 1.0, 0.82), (47.0, 75, 1.0, 0.80),
        (48.0, 77, 2.5, 0.88), (50.5, 75, 1.5, 0.84),
        (52.0, 73, 2.5, 0.88), (54.5, 72, 1.5, 0.84),
        (56.0, 70, 2.0, 0.86), (58.0, 72, 2.0, 0.86),
        (60.0, 79, 3.5, 0.92),
    ]

    # Samurai Warlord Awakening: Horagai War Conch + Giant Bonsho + Dora War Gong + Sho + Noh Ritual!
    for g_bar in (0, 8, 44, 52, 76, 92):
        mx.add_stereo(synth_bonsho_bell(freq_hz=65.41, dur_sec=11.5, gain=0.48), mx.b2s(g_bar * 4.0), reverb=0.72)
        mx.add_stereo(synth_dora_gong(freq_hz=65.41, dur_sec=9.0, vel=0.84), mx.b2s(g_bar * 4.0 + 0.05), reverb=0.66)
        mx.add_mono(synth_chappa(open_cym=True, vel=0.84), mx.b2s(g_bar * 4.0), pan=0.28, reverb=0.50)

    # Epic Samurai Conch Calls on Awakening (0), Phase II Transition (44), and Phase II Eruption (52)!
    mx.add_stereo(synth_horagai_conch(midi_note=48, dur_sec=5.6, vel=0.92), 0.15, reverb=0.72)  # C3 Shogun Conch!
    mx.add_stereo(synth_horagai_conch(midi_note=48, dur_sec=5.0, vel=0.92), mx.b2s(44 * 4.0 + 0.2), reverb=0.72)
    mx.add_stereo(synth_horagai_conch(midi_note=55, dur_sec=4.2, vel=0.88), mx.b2s(52 * 4.0 + 0.1), reverb=0.66)  # G3 High War Conch!

    mx.add_stereo(synth_sho_aitake(AITAKE["shogun_c"], dur_sec=mx.b2s(30.0), attack=1.6, release=2.4, gain=0.60, brightness=0.74), 0.2, reverb=0.66)
    mx.add_mono(synth_hichiriki_embai(60, mx.d2s(4.0, 4.5), glide_from_semitones=-2.5, vel=0.82), mx.b2s(4.0), pan=-0.18, reverb=0.64)
    mx.add_mono(synth_hichiriki_embai(61, mx.d2s(10.0, 4.5), glide_from_semitones=-2.0, vel=0.86), mx.b2s(10.0), pan=-0.16, reverb=0.64)
    add_hyoshigi_kizami(mx, mx.b2s(16.0), mx.d2s(16.0, 15.8), hits=20, vel_start=0.55, vel_end=0.98, pan=0.22, reverb=0.46)

    # Phase II Transition ("KEGARE UNLEASHED!", bars 44..51)
    mx.add_stereo(synth_orin_bowl(freq_hz=523.25, dur_sec=9.5, vel=0.76), mx.b2s(176.0), reverb=0.78)
    mx.add_stereo(synth_sho_aitake(AITAKE["shogun_c"], dur_sec=mx.d2s(176.0, 30.0), attack=1.2, release=2.2, gain=0.64, brightness=0.84), mx.b2s(176.0), reverb=0.66)
    mx.add_mono(synth_nohkan_hishigi(84, mx.d2s(182.0, 4.8), vel=0.90, shriek=True), mx.b2s(182.0), pan=0.22, reverb=0.68)
    add_hyoshigi_kizami(mx, mx.b2s(192.0), mx.d2s(192.0, 15.8), hits=21, vel_start=0.56, vel_end=0.98, pan=-0.22, reverb=0.44)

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

        if sec_jo or sec_trans:
            li = bar if sec_jo else (bar - 44)
            mx.add_mono(synth_jushichigen_bass(root, dur_sec=mx.d2s(b0, 3.8), vel=0.86, seed=5500 + bar), mx.b2s(b0), reverb=0.45)
            mx.add_mono(synth_kotsuzumi(base_hz=195.0, bend_ratio=1.34, vel=0.84), mx.b2s(b0), pan=-0.26, reverb=0.52)
            mx.add_mono(synth_otsuzumi(vel=0.84), mx.b2s(b0 + 2.0), pan=0.28, reverb=0.50)
            mx.add_mono(synth_biwa_sawari(36 if bar % 2 == 0 else 37, dur_sec=2.8, vel=0.92, sawari_amt=0.90), mx.b2s(b0 + 1.0), pan=-0.28, reverb=0.52)
            mx.add_mono(synth_kokyu_bowed(60 if bar % 2 == 0 else 61, mx.d2s(b0, 4.2), vel=0.66, glide_from=-1.0, eerie=True), mx.b2s(b0), pan=0.22, reverb=0.64)
            if li >= 4:
                subdiv = 0.5 if li < 6 else 0.25
                for step in np.arange(0.0, 4.0, subdiv):
                    v = 0.44 + 0.54 * min(1.0, ((li - 4) * 4.0 + step) / 16.0)
                    mx.add_mono(synth_shime_daiko(rim=(step % 0.5 != 0), vel=v), mx.b2s(b0 + float(step)), pan=0.18, reverb=0.30)
                    mx.add_mono(synth_okedo_daiko(freq_hz=145.0, rim=False, vel=v * 0.88), mx.b2s(b0 + float(step)), pan=-0.20, reverb=0.32)
                    if step % 1.0 == 0.0:
                        mx.add_mono(synth_odaiko(freq_hz=52.0, vel=v, dur_sec=0.8), mx.b2s(b0 + float(step)), reverb=0.38)
            continue

        # 1. Chest-Shaking 17-String Bass Koto + O-daiko War Thunder!
        for st in (0.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5):
            if not p2 and st in (1.5, 3.5):
                continue
            mx.add_mono(synth_jushichigen_bass(root, dur_sec=mx.d2s(b0 + st, 0.65), vel=0.90 if st % 1.0 == 0 else 0.72, seed=5600 + bar * 8 + int(st * 2)),
                        mx.b2s(b0 + st), pan=0.0, reverb=0.24)

        # 2. Full Kodo War Taiko Ensemble: Massive O-daiko + Okedo-daiko + Shime-daiko Kizami + Chappa + Kane!
        for tt in ([0.0, 0.75, 1.5, 2.0, 3.0, 3.5] if not p2 else [0.0, 0.5, 0.75, 1.5, 2.0, 2.5, 3.0, 3.5]):
            mx.add_mono(synth_odaiko(freq_hz=52.0 if tt in (0.0, 2.0) else 62.0, vel=0.94 if tt in (0.0, 2.0) else 0.76, dur_sec=1.0), mx.b2s(b0 + tt), reverb=0.38)
            mx.play(bank, PRESETS["taiko"], b0 + tt, 36 if tt in (0.0, 2.0) else 40, 0.45, vel=0.72, human_ms=3.0)
        for okt in ((1.0, 2.5, 3.0, 3.75) if p2 else (1.0, 3.0)):
            mx.add_mono(synth_okedo_daiko(freq_hz=152.0, rim=False, vel=0.90 if okt in (1.0, 3.0) else 0.72), mx.b2s(b0 + okt), pan=-0.16, reverb=0.32)
        for kt, is_rim, kv in [(0.0, False, 0.84), (0.5, True, 0.58), (1.0, False, 0.80), (1.5, True, 0.60),
                               (2.0, False, 0.84), (2.5, True, 0.62), (3.0, False, 0.86), (3.5, True, 0.66)]:
            mx.add_mono(synth_shime_daiko(rim=is_rim, vel=kv), mx.b2s(b0 + kt), pan=0.22 if is_rim else -0.20, reverb=0.28)
        for ch_t in np.arange(0.0, 4.0, 0.5):
            mx.add_mono(synth_chappa(open_cym=False, vel=0.58 if ch_t % 1.0 == 0 else 0.38), mx.b2s(b0 + float(ch_t)), pan=0.34, reverb=0.28)
        if p2:
            for kb, acc in [(0.0, True), (0.5, False), (1.0, False), (1.5, True), (2.0, True), (2.5, False), (3.0, False), (3.5, True)]:
                mx.add_mono(synth_kane_bell(accent=acc, vel=0.68 if acc else 0.46), mx.b2s(b0 + kb), pan=-0.36, reverb=0.30)
            if bar % 8 == 4:
                mx.add_mono(synth_nohkan_hishigi(84, mx.d2s(b0 + 2.0, 2.2), vel=0.78, shriek=True), mx.b2s(b0 + 2.0), pan=0.22, reverb=0.60)
        if bar % 8 == 0 or (p2 and bar % 4 == 0):
            mx.add_mono(synth_chappa(open_cym=True, vel=0.78 if p2 else 0.64), mx.b2s(b0), pan=0.28, reverb=0.48)

        # 3. Blazing Tsugaru Shamisen (+ Tataki!) + Dramatic Biwa Sawari + Rapid 13-String Koto + Imperial Sho & Kokyu!
        in_sen = [60, 61, 63, 65, 67, 68, 70, 72]
        bi_off = (bar * 2) % 4
        riff = [chord[2], chord[2], chord[2] + 1, chord[2], chord[1], chord[2], chord[3], chord[2]] if not p2 else [
            chord[2] + 12, chord[2] + 12, in_sen[(bi_off + 1) % 8] + 12, chord[2] + 12,
            chord[1] + 12, chord[2] + 12, chord[3] + 12, chord[1] + 12,
        ]
        for si, sn in enumerate(riff):
            v = 0.84 if si in (0, 2, 6) else 0.66
            mx.play(bank, PRESETS["shamisen"], b0 + si * 0.5, sn, 0.40, vel=v, human_ms=4.0)
            if si in (0, 2, 4, 6):
                mx.add_mono(synth_tsugaru_tataki(sn, dur_sec=0.40, vel=v * 0.90), mx.b2s(b0 + si * 0.5), pan=0.20, reverb=0.30)
        if sec_p1b or p2:
            for ki in range(8):
                mx.play(bank, PRESETS["koto"], b0 + ki * 0.5, chord[ki % 4] + 12, 0.55, vel=0.58 if ki % 2 == 0 else 0.44, human_ms=4.0,
                        pan_override=-0.30 if ki % 2 == 0 else 0.30)
        if bar % 2 == 0:
            mx.add_mono(synth_biwa_sawari(chord[0], dur_sec=1.4, vel=0.80, sawari_amt=0.82), mx.b2s(b0), pan=-0.28, reverb=0.38)
            mx.add_stereo(synth_sho_aitake(AITAKE["shogun_c"], dur_sec=mx.d2s(b0, 8.0), attack=0.8, release=1.4, gain=0.50 if p2 else 0.38, brightness=0.82),
                          mx.b2s(b0), reverb=0.50)
            mx.add_mono(synth_kokyu_bowed(chord[1], mx.d2s(b0, 7.6), vel=0.60 if p2 else 0.48, glide_from=-1.0), mx.b2s(b0), pan=-0.22, reverb=0.52)
            mx.add_mono(synth_kokyu_bowed(chord[2], mx.d2s(b0, 7.6), vel=0.56 if p2 else 0.44), mx.b2s(b0), pan=0.22, reverb=0.52)

    # Shogun's Main War Theme: Noble Ryuteki + Piercing Shinobue + Weeping Hichiriki + Fierce Kokyu!
    for blk, is_climax in [(12, False), (28, False), (52, True), (76, True)]:
        for bt, n, dur, v in theme_shogun:
            d_s = mx.d2s(blk * 4.0 + bt, dur)
            mx.add_mono(synth_ryuteki(n, d_s, vel=v * (0.98 if is_climax else 0.86), glide_from=-1.0), mx.b2s(blk * 4.0 + bt), pan=-0.14, reverb=0.54, delay=0.18)
            mx.play(bank, PRESETS["shinobue"], blk * 4.0 + bt, n, dur * 0.92, vel=v * (0.92 if is_climax else 0.72), human_ms=5.0)
            mx.add_mono(synth_kokyu_bowed(n - 12, d_s, vel=v * 0.82, glide_from=-1.0), mx.b2s(blk * 4.0 + bt), pan=0.18, reverb=0.50)
            if bt in (0.0, 8.0, 16.0, 24.0, 32.0, 40.0, 48.0, 56.0):
                mx.add_mono(synth_hichiriki_embai(n - 12, d_s, glide_from_semitones=-2.0, vel=0.80 if is_climax else 0.68),
                            mx.b2s(blk * 4.0 + bt), pan=-0.24, reverb=0.50)

    stereo = mx.mixdown(
        rt60=3.1, predelay_ms=22.0, reverb_brightness=0.56, reverb_return=0.80,
        delay_beats=0.5, delay_feedback=0.32, delay_lp_hz=3000.0, delay_return=0.34,
        chorus_rate=0.38, chorus_depth_ms=4.0, chorus_return=0.40,
        warmth=0.26, width=1.22, low_shelf_db=3.0, mid_dip_db=-1.6, high_shelf_db=0.9,
        target_rms_db=-12.8, seed=5505,
    )
    return export_audio(stereo, OUT_DIR / "05_jp_kurogane_shogun_boss.mp3", title="Kurogane no Oni — Cursed Shogun (Pure Traditional Japanese Boss)")


# =============================================================================
# TRACK 06: YOMI NO DAITENGU (BOSS 2 — 100% PURE WAGAKKI RAIJIN STORM LORD!)
# =============================================================================
def compose_fulljp_boss_tengu(bank: RolandBank) -> dict:
    tmap = TempoMap([
        (0.0,    74.0),
        (16.0,   80.0),
        (32.0,  116.0),
        (32.1,  144.0),
        (184.0, 144.0),
        (184.2,  78.0),
        (200.0,  86.0),
        (216.0, 134.0),
        (216.1, 148.0),
        (360.0, 150.0),
        (432.0, 150.0),
    ])
    mx = DynamicMixer(tmap, total_beats=432.0, tail_sec=8.5, seed=6606)

    mx.add_stereo(synth_rain_bed(mx.loop_sec, gain=0.032, dark=True, seed=666), 0.0, reverb=0.25)

    prog_storm = [
        (42, [54, 57, 61, 66]), (43, [55, 59, 62, 67]), (38, [50, 54, 57, 62]), (37, [49, 54, 56, 61]),
        (35, [47, 50, 54, 59]), (43, [55, 59, 62, 66]), (37, [49, 54, 56, 61]), (37, [49, 53, 56, 61]),
    ]
    prog_tempest = [
        (42, [54, 57, 61, 66]), (40, [52, 56, 59, 64]), (38, [50, 54, 57, 62]), (37, [49, 53, 56, 61]),
        (45, [57, 61, 64, 69]), (38, [50, 54, 57, 62]), (43, [55, 59, 62, 67]), (37, [49, 53, 56, 62]),
    ]
    mel_tengu = [
        (0.0,  78, 2.0, 0.84), (2.0, 81, 1.0, 0.80), (3.0, 79, 1.0, 0.78),
        (4.0,  79, 2.5, 0.86), (6.5, 78, 1.5, 0.80),
        (8.0,  74, 2.0, 0.82), (10.0, 76, 1.0, 0.78), (11.0, 78, 1.0, 0.82),
        (12.0, 77, 3.5, 0.86),
        (16.0, 83, 2.0, 0.86), (18.0, 81, 1.0, 0.82), (19.0, 79, 1.0, 0.80),
        (20.0, 78, 2.5, 0.86), (22.5, 74, 1.5, 0.80),
        (24.0, 76, 2.0, 0.84), (26.0, 74, 2.0, 0.82),
        (28.0, 73, 3.5, 0.86),
        (32.0, 85, 2.0, 0.88), (34.0, 86, 1.0, 0.84), (35.0, 85, 1.0, 0.82),
        (36.0, 83, 2.5, 0.86), (38.5, 81, 1.5, 0.82),
        (40.0, 81, 2.0, 0.86), (42.0, 79, 1.0, 0.82), (43.0, 78, 1.0, 0.80),
        (44.0, 77, 3.5, 0.88),
        (48.0, 88, 2.0, 0.90), (50.0, 86, 1.0, 0.86), (51.0, 85, 1.0, 0.84),
        (52.0, 83, 2.0, 0.86), (54.0, 81, 2.0, 0.82),
        (56.0, 79, 2.0, 0.86), (58.0, 78, 2.0, 0.84),
        (60.0, 77, 3.5, 0.90),
    ]

    # Storm Altar Summons: Kagura-suzu + Horagai + Bonsho + Dora + Sho + Nohkan Wind Shrieks!
    for th_bar in (0, 8, 46, 54, 78, 96):
        mx.add_stereo(synth_bonsho_bell(freq_hz=92.50, dur_sec=9.5, gain=0.42), mx.b2s(th_bar * 4.0), reverb=0.72)
        mx.add_stereo(synth_dora_gong(freq_hz=92.50, dur_sec=8.0, vel=0.80), mx.b2s(th_bar * 4.0 + 0.04), reverb=0.66)
        mx.add_mono(synth_chappa(open_cym=True, vel=0.84), mx.b2s(th_bar * 4.0), pan=-0.28, reverb=0.50)

    mx.add_stereo(synth_horagai_conch(midi_note=54, dur_sec=5.0, vel=0.90), 0.15, reverb=0.70)  # F#3 Tengu Mountain Conch!
    mx.add_stereo(synth_horagai_conch(midi_note=54, dur_sec=4.2, vel=0.88), mx.b2s(54 * 4.0 + 0.1), reverb=0.66)
    mx.add_stereo(synth_kagura_suzu(dur_sec=3.2, shakes=9, vel=0.80, seed=621), 0.1, reverb=0.68)
    mx.add_stereo(synth_sho_aitake(AITAKE["tengu_fs"], dur_sec=mx.b2s(30.0), attack=1.4, release=2.2, gain=0.60, brightness=0.82), 0.2, reverb=0.66)
    mx.add_mono(synth_nohkan_hishigi(78, mx.d2s(4.0, 4.5), vel=0.78, shriek=False), mx.b2s(4.0), pan=0.22, reverb=0.68)
    mx.add_mono(synth_nohkan_hishigi(85, mx.d2s(10.0, 4.5), vel=0.88, shriek=True), mx.b2s(10.0), pan=0.20, reverb=0.66)
    add_hyoshigi_kizami(mx, mx.b2s(16.0), mx.d2s(16.0, 15.8), hits=20, vel_start=0.54, vel_end=0.98, pan=0.24, reverb=0.45)

    # Eye of the Storm Transition (bars 46..53 -> beat 216!)
    mx.add_stereo(synth_orin_bowl(freq_hz=739.99, dur_sec=9.5, vel=0.76), mx.b2s(184.0), reverb=0.78)
    mx.add_stereo(synth_kagura_suzu(dur_sec=3.4, shakes=9, vel=0.80, seed=622), mx.b2s(188.0), reverb=0.66)
    mx.add_stereo(synth_sho_aitake(AITAKE["tengu_fs"], dur_sec=mx.d2s(184.0, 30.0), attack=1.2, release=2.2, gain=0.64, brightness=0.86), mx.b2s(184.0), reverb=0.66)
    add_hyoshigi_kizami(mx, mx.b2s(200.0), mx.d2s(200.0, 15.8), hits=21, vel_start=0.56, vel_end=0.98, pan=-0.24, reverb=0.44)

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
            li = bar if sec_jo else (bar - 46)
            mx.add_mono(synth_jushichigen_bass(root, dur_sec=mx.d2s(b0, 3.8), vel=0.82, seed=6600 + bar), mx.b2s(b0), reverb=0.44)
            mx.add_mono(synth_kotsuzumi(base_hz=215.0, bend_ratio=1.34, vel=0.80), mx.b2s(b0), pan=-0.26, reverb=0.52)
            mx.add_mono(synth_otsuzumi(vel=0.78), mx.b2s(b0 + 2.5), pan=0.26, reverb=0.50)
            mx.add_mono(synth_biwa_sawari(42 if bar % 2 == 0 else 43, dur_sec=2.4, vel=0.84, sawari_amt=0.84), mx.b2s(b0 + 1.5), pan=-0.28, reverb=0.50)
            for si in (0, 2, 4, 6):
                mx.play(bank, PRESETS["koto"], b0 + si * 0.5, chord[si // 2] + 12, 1.2, vel=0.56, human_ms=7.0)
            mx.add_mono(synth_kokyu_bowed(66 if bar % 2 == 0 else 67, mx.d2s(b0, 4.2), vel=0.60, glide_from=-1.0, eerie=True), mx.b2s(b0), pan=0.22, reverb=0.64)
            if li >= 4:
                subdiv = 0.5 if li < 6 else 0.25
                for step in np.arange(0.0, 4.0, subdiv):
                    v = 0.44 + 0.54 * min(1.0, ((li - 4) * 4.0 + step) / 16.0)
                    mx.add_mono(synth_shime_daiko(rim=(step % 0.5 != 0), vel=v), mx.b2s(b0 + float(step)), pan=0.20, reverb=0.30)
                    mx.add_mono(synth_okedo_daiko(freq_hz=160.0, rim=False, vel=v * 0.88), mx.b2s(b0 + float(step)), pan=-0.20, reverb=0.30)
                    if step % 1.0 == 0.0:
                        mx.add_mono(synth_odaiko(freq_hz=62.0, vel=v, dur_sec=0.7), mx.b2s(b0 + float(step)), reverb=0.36)
            continue

        # 1. Blistering Dual 13-String Koto Storm Hurricane (replaces Harpsichord & Synth Arp — 100% Koto + Shamisen!)
        arp_seq = [chord[0], chord[1], chord[2], chord[3], chord[2], chord[1], chord[3], chord[2]]
        kstep = 0.5 if not p2 else 0.25
        for ki in range(int(round(4.0 / kstep))):
            an = arp_seq[ki % 8] + (12 if ki % 2 == 0 else 24)
            mx.play(bank, PRESETS["koto"], b0 + ki * kstep, an, 0.55, vel=0.64 if ki % 4 == 0 else 0.48, human_ms=4.0,
                    pan_override=-0.34 if ki % 2 == 0 else 0.34)
        # Razor-sharp Tsugaru Shamisen storm counter-riff!
        for si in range(8):
            sn = arp_seq[si] + 12
            v = 0.78 if si in (0, 3, 6) else 0.60
            mx.play(bank, PRESETS["shamisen"], b0 + si * 0.5, sn, 0.38, vel=v, human_ms=4.0, pan_override=0.22)
            if p2 and si in (0, 4):
                mx.add_mono(synth_tsugaru_tataki(sn, dur_sec=0.38, vel=v * 0.88), mx.b2s(b0 + si * 0.5), pan=-0.22, reverb=0.28)

        # 2. Driving 17-String Bass Koto + Raijin Thunder-Drum Halo!
        for st in (0.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5):
            mx.add_mono(synth_jushichigen_bass(root - 12 if root > 41 else root, dur_sec=mx.d2s(b0 + st, 0.60), vel=0.88 if st % 1.0 == 0 else 0.68, seed=6700 + bar * 8 + int(st * 2)),
                        mx.b2s(b0 + st), pan=0.0, reverb=0.22)

        for ot in ([0.0, 0.5, 1.5, 2.0, 3.0] if p2 else [0.0, 1.5, 2.0, 3.5]):
            mx.add_mono(synth_odaiko(freq_hz=58.0 if ot in (0.0, 2.0) else 68.0, vel=0.90 if ot in (0.0, 2.0) else 0.74, dur_sec=0.85), mx.b2s(b0 + ot), reverb=0.36)
        for okt in (1.0, 3.0):
            mx.add_mono(synth_okedo_daiko(freq_hz=164.0, rim=False, vel=0.88), mx.b2s(b0 + okt), pan=-0.18, reverb=0.30)
        for kt, is_rim, kv in [(0.0, False, 0.84), (0.5, True, 0.60), (1.0, False, 0.80), (1.5, True, 0.62),
                               (2.0, False, 0.84), (2.5, True, 0.64), (3.0, False, 0.86), (3.5, True, 0.68)]:
            mx.add_mono(synth_shime_daiko(rim=is_rim, vel=kv), mx.b2s(b0 + kt), pan=0.22 if is_rim else -0.20, reverb=0.26)
        for tt, tn in [(0.0, 40), (0.75, 44), (1.5, 42), (2.25, 46), (3.0, 40), (3.5, 44)]:
            if not p2 and tt in (0.75, 2.25):
                continue
            mx.play(bank, PRESETS["taiko"], b0 + tt, tn, 0.36, vel=0.72, human_ms=3.0)
        for ch_t in np.arange(0.0, 4.0, 0.5):
            mx.add_mono(synth_chappa(open_cym=False, vel=0.58 if ch_t % 1.0 == 0 else 0.38), mx.b2s(b0 + float(ch_t)), pan=0.34, reverb=0.28)
        if p2:
            for kb, acc in [(0.0, True), (0.5, False), (1.0, False), (1.5, True), (2.0, True), (2.5, False), (3.0, False), (3.5, True)]:
                mx.add_mono(synth_kane_bell(accent=acc, vel=0.68 if acc else 0.46, pitch_scale=1.12), mx.b2s(b0 + kb), pan=-0.36, reverb=0.30)
            if bar % 8 == 4:
                mx.add_mono(synth_nohkan_hishigi(85, mx.d2s(b0 + 2.0, 2.2), vel=0.80, shriek=True), mx.b2s(b0 + 2.0), pan=0.22, reverb=0.60)
            if bar % 8 == 0:
                mx.add_stereo(synth_kagura_suzu(dur_sec=1.8, shakes=6, vel=0.64, seed=680 + bar), mx.b2s(b0), reverb=0.56)

        if bar % 2 == 0:
            mx.add_stereo(synth_sho_aitake(AITAKE["tengu_fs"], dur_sec=mx.d2s(b0, 8.0), attack=0.7, release=1.4, gain=0.50 if p2 else 0.38, brightness=0.84),
                          mx.b2s(b0), reverb=0.50)
            mx.add_mono(synth_kokyu_bowed(chord[2], mx.d2s(b0, 7.6), vel=0.56 if p2 else 0.44, glide_from=-1.0), mx.b2s(b0), pan=-0.22, reverb=0.52)

    # Soaring Tengu Storm Lead: Ryuteki + Shinobue + Kokyu + Hichiriki!
    for blk, full in [(12, False), (28, True), (54, True), (78, True)]:
        for bt, n, dur, v in mel_tengu:
            d_s = mx.d2s(blk * 4.0 + bt, dur)
            mx.add_mono(synth_ryuteki(n, d_s, vel=v * (0.98 if full else 0.86), glide_from=-1.0), mx.b2s(blk * 4.0 + bt), pan=-0.16, reverb=0.54, delay=0.18)
            mx.play(bank, PRESETS["shinobue"], blk * 4.0 + bt, n, dur * 0.92, vel=v * (0.92 if full else 0.76), human_ms=5.0)
            mx.add_mono(synth_kokyu_bowed(n - 12, d_s, vel=v * 0.78, glide_from=-1.0), mx.b2s(blk * 4.0 + bt), pan=0.18, reverb=0.50)
            if blk in (54, 78) and bt in (0.0, 16.0, 32.0, 48.0):
                mx.add_mono(synth_hichiriki_embai(n - 12, d_s, glide_from_semitones=-2.0, vel=0.74), mx.b2s(blk * 4.0 + bt), pan=-0.24, reverb=0.50)

    stereo = mx.mixdown(
        rt60=3.2, predelay_ms=24.0, reverb_brightness=0.60, reverb_return=0.84,
        delay_beats=0.5, delay_feedback=0.34, delay_lp_hz=3200.0, delay_return=0.38,
        chorus_rate=0.40, chorus_depth_ms=4.2, chorus_return=0.42,
        warmth=0.24, width=1.24, low_shelf_db=2.8, mid_dip_db=-1.4, high_shelf_db=1.0,
        target_rms_db=-12.8, seed=6606,
    )
    return export_audio(stereo, OUT_DIR / "06_jp_daitengu_storm_boss.mp3", title="Yomi no Daitengu — Storm Lord (Pure Traditional Japanese Boss)")


def main():
    bank = RolandBank()
    print("Rendering 100% Pure Traditional Japanese Batch 2 (Horde & Dual Bosses) -> audio/ost_japanese/ ...")
    results = []
    for name, fn in [
        ("03 Pure JP Horde (Hyakki Yagyo 72->136 BPM)", compose_fulljp_horde),
        ("05 Pure JP Boss 1: Kurogane no Oni (70->144 BPM)", compose_fulljp_boss_shogun),
        ("06 Pure JP Boss 2: Yomi no Daitengu (74->150 BPM)", compose_fulljp_boss_tengu),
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
