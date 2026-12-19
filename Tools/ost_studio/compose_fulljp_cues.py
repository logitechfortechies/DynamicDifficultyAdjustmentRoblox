"""
100% PURE TRADITIONAL JAPANESE (WAGAKKI) FULL-ORCHESTRA OST — Dynamic Exact-Duration Cues:
  Saved into audio/ost_japanese/ (leaving audio/ost/ untouched for review!)
  07: Raijin Evac — 60s Pure Wagakki Jo-Ha-Kyu Sprint  (EXACTLY 60.0s, 80 -> 166 BPM!)
  09: Last Breath — 20s Pure Wagakki Downed Bleed-Out  (EXACTLY 20.0s, 62 -> 164 BPM!)
  ZERO Western instruments: 100% Horagai, Bonsho, Dora, Sho, Hichiriki, Ryuteki, Shinobue,
  Nohkan, Shakuhachi, Kokyu, 17-String Bass Koto, 13-String Koto, Biwa Sawari, Tsugaru Shamisen,
  O-daiko, Okedo-daiko, Shime-daiko, Kotsuzumi, Otsuzumi, Hyoshigi, Chappa, Kane, Orin, Kagura-suzu!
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

from engine import PRESETS, RolandBank, export_audio, synth_bonsho_bell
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
# TRACK 07: RAIJIN EXTRACTION — 100% PURE JAPANESE WAGAKKI (EXACTLY 60.0s!)
# =============================================================================
def compose_fulljp_extraction_60s(bank: RolandBank) -> dict:
    # 32 bars = 128 beats, accelerating continuously from 80 BPM -> 166 BPM, scaled to EXACTLY 60.0s!
    tmap = TempoMap([
        (0.0,   80.0),
        (16.0,  92.0),
        (24.0, 118.0),
        (24.1, 130.0),
        (56.0, 142.0),
        (88.0, 152.0),
        (120.0, 166.0),
        (128.0, 166.0),
    ])
    mx = DynamicMixer(tmap, total_beats=128.0, tail_sec=5.0, exact_sec=60.0, seed=7707)

    # F In-Sen / Miyako-bushi: F (41/53/65), Gb (42/54/66), Bb (46/58/70), C (48/60/72), Eb (51/63/75)
    # Chord roots & koto/shamisen pentatonic voicings
    prog = [
        (41, [53, 58, 60, 65]),  # F In-Sen root
        (42, [54, 58, 61, 66]),  # Gb (In-Sen bII!)
        (46, [58, 60, 65, 70]),  # Bb sus
        (48, [60, 63, 65, 72]),  # C5 / Cm
        (46, [58, 61, 65, 70]),  # Bbm
        (42, [54, 58, 61, 66]),  # Gb
        (48, [60, 65, 67, 72]),  # Csus4
        (48, [60, 63, 67, 72]),  # C drive back to F!
    ]

    # 1. Opening Samurai War Conch (Horagai!) + Giant Bonsho Bell + Dora War Gong + Sho Aitake + Kagura-suzu!
    mx.add_stereo(synth_horagai_conch(midi_note=53, dur_sec=5.2, vel=0.88), 0.15, reverb=0.72)  # F3 Samurai Conch!
    mx.add_stereo(synth_bonsho_bell(freq_hz=87.31, dur_sec=9.5, gain=0.48), 0.0, reverb=0.74)
    mx.add_stereo(synth_dora_gong(freq_hz=87.31, dur_sec=8.0, vel=0.72), 0.05, reverb=0.68)
    mx.add_stereo(synth_sho_aitake(AITAKE["evac_f"], dur_sec=mx.b2s(24.0), attack=1.4, release=2.2, gain=0.58, brightness=0.74), 0.2, reverb=0.60)
    mx.add_stereo(synth_kagura_suzu(dur_sec=2.4, shakes=6, vel=0.74, seed=710), mx.b2s(4.0), reverb=0.62)

    # 2. Accelerating Kabuki Hyoshigi Kizami launching Jo -> Ha (beat 16..24) and Ha -> Kyu (beat 84..88)!
    add_hyoshigi_kizami(mx, mx.b2s(16.0), mx.d2s(16.0, 7.85), hits=16, vel_start=0.56, vel_end=0.98, pan=0.24, reverb=0.42)
    add_hyoshigi_kizami(mx, mx.b2s(84.0), mx.d2s(84.0, 3.85), hits=12, vel_start=0.68, vel_end=0.98, pan=-0.22, reverb=0.38)

    # 3. Massive Dora War Gong + O-daiko + Chappa Crashes on Ha Drop (beat 24), Kyu Drop (beat 88), and Dome (beat 122)!
    for d_beat in (24.0, 88.0, 122.0):
        mx.add_stereo(synth_dora_gong(freq_hz=87.31, dur_sec=6.5, vel=0.82), mx.b2s(d_beat), reverb=0.62)
        mx.add_mono(synth_odaiko(freq_hz=58.27, vel=0.98, dur_sec=1.6), mx.b2s(d_beat), reverb=0.45)
        mx.add_mono(synth_chappa(open_cym=True, vel=0.84), mx.b2s(d_beat), pan=0.28, reverb=0.50)
    # Second Horagai war blast announcing the final 17-second Kyu sprint!
    mx.add_stereo(synth_horagai_conch(midi_note=53, dur_sec=3.6, vel=0.82), mx.b2s(88.0), reverb=0.64)

    # 4. Weeping Hichiriki Embai & Kokyu call during Jo opening (beats 4..18)
    mx.add_mono(synth_hichiriki_embai(65, mx.d2s(4.0, 3.8), glide_from_semitones=-2.0, vel=0.74), mx.b2s(4.0), pan=-0.20, reverb=0.62, delay=0.22)
    mx.add_mono(synth_hichiriki_embai(66, mx.d2s(8.0, 3.4), glide_from_semitones=-1.5, vel=0.78), mx.b2s(8.0), pan=-0.18, reverb=0.62, delay=0.22)
    mx.add_mono(synth_hichiriki_embai(72, mx.d2s(12.0, 4.0), glide_from_semitones=-2.5, vel=0.82), mx.b2s(12.0), pan=-0.15, reverb=0.62, delay=0.22)
    mx.add_mono(synth_kokyu_bowed(65, mx.d2s(6.0, 6.0), vel=0.68, glide_from=-1.0), mx.b2s(6.0), pan=0.22, reverb=0.62)

    # 5. Blazing F In-Sen Ryuteki / Shinobue / Kokyu Heroic Warrior Sprint Melody!
    mel_jp = [
        (0.0,  77, 1.5, 0.86), (1.5, 78, 0.5, 0.82), (2.0, 77, 1.0, 0.82), (3.0, 75, 1.0, 0.80),
        (4.0,  72, 2.0, 0.84), (6.0, 70, 2.0, 0.80),
        (8.0,  75, 2.5, 0.86), (10.5, 77, 1.5, 0.84),
        (12.0, 72, 3.5, 0.86),
        (16.0, 77, 1.5, 0.88), (17.5, 78, 1.0, 0.86), (18.5, 82, 1.5, 0.88),
        (20.0, 84, 2.0, 0.92), (22.0, 82, 2.0, 0.88),
        (24.0, 78, 2.0, 0.90), (26.0, 77, 2.0, 0.86),
        (28.0, 75, 1.5, 0.84), (29.5, 77, 2.5, 0.90),
    ]

    for bar in range(32):
        b0 = bar * 4.0
        in_jo = bar < 6
        in_ha = 6 <= bar < 22
        in_kyu = 22 <= bar < 30
        in_dome = bar >= 30

        root, chord = prog[(bar - 6) % 8] if not in_jo else prog[bar % 4]

        # Final Synchronized Kabuki/Kodo Taiko 'Dome' (止め) Ending at beat 122!
        if in_dome:
            if bar == 30:
                for hb in (120.0, 120.5, 121.0, 121.5):
                    mx.add_mono(synth_odaiko(freq_hz=60.0, vel=0.92, dur_sec=0.5), mx.b2s(hb), reverb=0.35)
                    mx.add_mono(synth_shime_daiko(rim=False, vel=0.95), mx.b2s(hb), pan=0.18, reverb=0.30)
                    mx.add_mono(synth_kane_bell(accent=True, vel=0.82), mx.b2s(hb), pan=-0.26, reverb=0.38)
                # Final synchronized full-wagakki DOME!
                mx.add_mono(synth_jushichigen_bass(41, dur_sec=3.8, vel=0.96), mx.b2s(122.0), pan=0.0, reverb=0.45)
                mx.add_mono(synth_biwa_sawari(41, dur_sec=3.8, vel=0.96, sawari_amt=0.90), mx.b2s(122.0), pan=-0.24, reverb=0.52)
                mx.add_mono(synth_hyoshigi(pitch_scale=1.06, vel=0.98), mx.b2s(122.0), pan=0.25, reverb=0.50)
                mx.add_mono(synth_nohkan_hishigi(89, dur_sec=2.6, vel=0.88, shriek=True), mx.b2s(122.0), pan=0.18, reverb=0.66)
                mx.add_stereo(synth_sho_aitake(AITAKE["evac_f"], dur_sec=3.6, attack=0.25, release=2.2, gain=0.66, brightness=0.86), mx.b2s(122.0), reverb=0.66)
                mx.add_stereo(synth_bonsho_bell(freq_hz=87.31, dur_sec=6.0, gain=0.54), mx.b2s(122.0), reverb=0.72)
                mx.add_stereo(synth_kagura_suzu(dur_sec=2.2, shakes=6, vel=0.76, seed=799), mx.b2s(122.0), reverb=0.60)
            continue

        # JO PHASE (Slow Ritual Evac Warning -> Accelerating Kizami!)
        if in_jo:
            mx.add_mono(synth_jushichigen_bass(root, dur_sec=mx.d2s(b0, 3.8), vel=0.80), mx.b2s(b0), pan=0.0, reverb=0.38)
            mx.add_mono(synth_kotsuzumi(base_hz=205.0, bend_ratio=1.32, vel=0.82), mx.b2s(b0 + 0.0), pan=-0.26, reverb=0.50)
            mx.add_mono(synth_otsuzumi(vel=0.80), mx.b2s(b0 + 2.5), pan=0.28, reverb=0.46)
            mx.add_mono(synth_biwa_sawari(chord[0], dur_sec=2.0, vel=0.86, sawari_amt=0.82), mx.b2s(b0 + 1.5), pan=-0.30, reverb=0.46)
            mx.add_mono(synth_koto_oshide(65, bend_semitones=1.0, dur_sec=2.0, vel=0.66), mx.b2s(b0 + 3.0), pan=0.34, reverb=0.52)
            # Slow Mokugyo temple pulse tightening
            for mb in (0.0, 2.0):
                mx.add_mono(synth_mokugyo(freq_hz=440.0, vel=0.48), mx.b2s(b0 + mb), pan=0.20, reverb=0.48)
            if bar >= 4:
                # Kakko / Shime-daiko accelerating roll into Ha!
                step_sz = 0.5 if bar == 4 else 0.25
                for st in np.arange(0.0, 4.0, step_sz):
                    frac = ((bar - 4) * 4.0 + st) / 8.0
                    v = 0.44 + 0.54 * frac
                    mx.add_mono(synth_shime_daiko(rim=(st % 0.5 != 0), vel=v), mx.b2s(b0 + float(st)), pan=0.18, reverb=0.30)
                    mx.add_mono(synth_okedo_daiko(freq_hz=155.0, rim=False, vel=v * 0.85), mx.b2s(b0 + float(st)), pan=-0.20, reverb=0.30)
                mx.add_mono(synth_odaiko(freq_hz=58.27, vel=0.88, dur_sec=1.2), mx.b2s(b0), reverb=0.40)
            continue

        # HA & KYU: 100% PURE KUMI-TAIKO ENSEMBLE + 17-STRING BASS KOTO + TSUGARU SHAMISEN + 13-STRING KOTO!
        # 1. Driving 17-String Bass Koto (Jushichigen) bassline (ZERO synth bass — pure silk-string rumble!)
        for bi, off in enumerate([0, 0, 12, 0, 0, 7, 0, 12] if in_kyu else [0, 0, 12, 0, 0, 0, 7, 0]):
            if in_ha and bi in (3, 5):
                continue
            v = 0.88 if bi in (0, 4) else 0.70
            mx.add_mono(synth_jushichigen_bass(root + off, dur_sec=mx.d2s(b0 + bi * 0.5, 0.75), vel=v, seed=700 + bar * 8 + bi),
                        mx.b2s(b0 + bi * 0.5), pan=0.0, reverb=0.24)

        # 2. Full Kumi-Daiko Percussion: O-daiko + Okedo-daiko + Shime-daiko Kizami + Chappa Hand Cymbals + Kane Bell!
        for ot in ((0.0, 1.5, 2.5) if in_ha else (0.0, 0.75, 1.5, 2.5, 3.25)):
            mx.add_mono(synth_odaiko(freq_hz=58.27 if ot == 0 else 65.41, vel=0.92 if ot == 0 else 0.76, dur_sec=1.0),
                        mx.b2s(b0 + ot), pan=0.0, reverb=0.36)
            mx.play(bank, PRESETS["taiko"], b0 + ot, 36 if ot == 0 else 41, 0.45, vel=0.72, human_ms=3.0)

        # Syncopated Okedo-daiko mid-taiko accents (replaces rock snare with genuine Kumi-daiko punch!)
        for okt, is_rim, ov in [(1.0, False, 0.88), (2.25, True, 0.62), (3.0, False, 0.90), (3.75, False, 0.74)]:
            mx.add_mono(synth_okedo_daiko(freq_hz=156.0, rim=is_rim, vel=ov), mx.b2s(b0 + okt), pan=-0.16, reverb=0.32)

        # Relentless Shime-daiko Kizami (don-ka-ka-don-ka!)
        shime_p = [(0.0, False, 0.84), (0.5, True, 0.60), (0.75, True, 0.54), (1.0, False, 0.80),
                   (1.5, True, 0.62), (2.0, False, 0.84), (2.5, True, 0.64), (3.0, False, 0.86), (3.5, True, 0.68)]
        if in_kyu:
            shime_p.extend([(1.75, False, 0.72), (2.75, False, 0.76), (3.25, True, 0.64), (3.75, False, 0.84)])
        for kt, is_rim, kv in shime_p:
            mx.add_mono(synth_shime_daiko(rim=is_rim, vel=kv), mx.b2s(b0 + kt), pan=0.22 if is_rim else -0.20, reverb=0.28)

        # Crisp Chappa Hand Cymbals (8th-note metallic Kumi-Daiko shimmer!)
        for ch_t in np.arange(0.0, 4.0, 0.5):
            mx.add_mono(synth_chappa(open_cym=False, vel=0.58 if ch_t % 1.0 == 0 else 0.38), mx.b2s(b0 + float(ch_t)), pan=0.34, reverb=0.30)

        # Piercing Atarigane / Kane Festival-Battle Gong in Kyu!
        if in_kyu:
            for kb, acc in [(0.0, True), (0.5, False), (1.0, False), (1.5, True), (2.0, True), (2.5, False), (3.0, False), (3.5, True)]:
                mx.add_mono(synth_kane_bell(accent=acc, vel=0.72 if acc else 0.50), mx.b2s(b0 + kb), pan=-0.36, reverb=0.32)

        # 3. Blazing Tsugaru Shamisen (Layered Roland Shamisen + Physical Tataki Skin Snap!) + Rapid 13-String Koto Arpeggios!
        sham_riff = [chord[2] + 12, chord[2] + 12, chord[3] + 12, chord[2] + 12, chord[1] + 12, chord[2] + 12, chord[0] + 12, chord[1] + 12]
        for si, sn in enumerate(sham_riff):
            v = 0.84 if si in (0, 2, 5) else 0.68
            mx.play(bank, PRESETS["shamisen"], b0 + si * 0.5, sn, 0.40, vel=v, human_ms=3.0)
            if si in (0, 2, 4, 6):
                mx.add_mono(synth_tsugaru_tataki(sn, dur_sec=0.42, vel=v * 0.92), mx.b2s(b0 + si * 0.5), pan=0.20, reverb=0.30)

        # Rapid sparkling 13-String Koto 16th-note cascade (replaces Western synth arpeggio!)
        koto_arp = [chord[0] + 12, chord[1] + 12, chord[2] + 12, chord[3] + 12]
        kstep = 0.5 if in_ha else 0.25
        for ki in range(int(round(4.0 / kstep))):
            mx.play(bank, PRESETS["koto"], b0 + ki * kstep, koto_arp[ki % 4], 0.55, vel=0.62 if ki % 4 == 0 else 0.46, human_ms=4.0,
                    pan_override=-0.32 if ki % 2 == 0 else 0.32)

        # Biwa Sawari battle strums & Shō + Kokyū harmonic wash!
        if bar % 2 == 0:
            mx.add_mono(synth_biwa_sawari(chord[0], dur_sec=1.3, vel=0.78, sawari_amt=0.78), mx.b2s(b0), pan=-0.28, reverb=0.38)
            mx.add_stereo(synth_sho_aitake(AITAKE["evac_f"], dur_sec=mx.d2s(b0, 8.0), attack=0.6, release=1.2, gain=0.44 if in_kyu else 0.34, brightness=0.80),
                          mx.b2s(b0), reverb=0.48)
        if in_kyu and bar % 4 == 2:
            mx.add_mono(synth_nohkan_hishigi(89, dur_sec=1.5, vel=0.78, shriek=True), mx.b2s(b0 + 2.0), pan=0.24, reverb=0.58)

    # Layer Pure Japanese Wind & Bowed Lead Duet: Ryuteki (Dragon Flute) + Shinobue + Kokyu + Hichiriki!
    for base_b, is_kyu in [(6 * 4.0, False), (14 * 4.0, False), (22 * 4.0, True)]:
        for bt, n, dur, v in mel_jp:
            d_s = mx.d2s(base_b + bt, dur)
            mx.add_mono(synth_ryuteki(n, d_s, vel=v * 0.92, glide_from=-1.0), mx.b2s(base_b + bt), pan=-0.14, reverb=0.52, delay=0.18)
            mx.play(bank, PRESETS["shinobue"], base_b + bt, n, dur * 0.92, vel=v * (0.90 if is_kyu else 0.76), human_ms=5.0)
            mx.add_mono(synth_kokyu_bowed(n - 12, d_s, vel=v * 0.80, glide_from=-1.0), mx.b2s(base_b + bt), pan=0.18, reverb=0.48)
            if is_kyu and bt in (0.0, 8.0, 16.0, 24.0):
                mx.add_mono(synth_hichiriki_embai(n - 12, d_s, glide_from_semitones=-2.0, vel=0.76), mx.b2s(base_b + bt), pan=-0.24, reverb=0.48)

    stereo = mx.mixdown_oneshot(
        rt60=2.4, predelay_ms=18.0, reverb_brightness=0.58, reverb_return=0.76,
        delay_sec=0.28, delay_feedback=0.32, delay_lp_hz=3200.0, delay_return=0.36,
        warmth=0.24, width=1.22, low_shelf_db=2.8, mid_dip_db=-1.4, high_shelf_db=0.9,
        target_rms_db=-12.8, fade_out_sec=0.9, seed=7707,
    )
    return export_audio(stereo, OUT_DIR / "07_jp_raijin_extraction_60s.mp3", title="Raijin Extraction (60s Pure Traditional Japanese Wagakki)")


# =============================================================================
# TRACK 09: LAST BREATH — DOWNED / BLEEDING OUT (100% PURE WAGAKKI, EXACT 20.0s!)
# =============================================================================
def compose_fulljp_downed_20s(bank: RolandBank) -> dict:
    # 10 bars = 40 beats, accelerating from 62 BPM shock -> 164 BPM final panic, EXACTLY 20.0s!
    tmap = TempoMap([
        (0.0,   62.0),
        (12.0,  80.0),
        (28.0, 132.0),
        (40.0, 164.0),
    ])
    mx = DynamicMixer(tmap, total_beats=40.0, tail_sec=3.5, exact_sec=20.0, seed=9909)

    # 1. Heavy O-daiko Knockdown Thud + Piercing Buddhist Orin Tinnitus Bowl + Distant Bonsho!
    mx.add_mono(synth_odaiko(freq_hz=48.0, vel=1.0, dur_sec=2.2), 0.0, reverb=0.55)
    mx.add_stereo(synth_orin_bowl(freq_hz=1174.66, dur_sec=8.8, vel=0.82), 0.03, reverb=0.78)  # D6 ringing!
    mx.add_stereo(synth_orin_bowl(freq_hz=587.33, dur_sec=9.0, vel=0.66), 0.12, reverb=0.78)   # D5 bowl
    mx.add_stereo(synth_bonsho_bell(freq_hz=73.42, dur_sec=8.5, gain=0.38), 0.0, reverb=0.72)

    # 2. Suffocating Sho Iwato (D-Eb-Ab-C) mouth-organ clusters breathing across all 20s!
    mx.add_stereo(synth_sho_aitake(AITAKE["iwato_d"], dur_sec=11.0, attack=1.1, release=2.0, gain=0.56, brightness=0.66), 0.25, reverb=0.68)
    mx.add_stereo(synth_sho_aitake(AITAKE["iwato_d"], dur_sec=8.2, attack=0.7, release=1.4, gain=0.72, brightness=0.92), 11.0, reverb=0.64)

    # 3. Accelerating Kabuki Hyoshigi Kizami building unbearable dread (7.8s -> 18.8s)!
    add_hyoshigi_kizami(mx, 7.8, 11.0, hits=18, vel_start=0.42, vel_end=0.96, pan=0.24, reverb=0.42)

    # 4. Weeping Japanese Kokyu (bowed lute) + Koto Oshide bends + Shakuhachi gasp in slow shock (0..8s)!
    mx.add_mono(synth_kokyu_bowed(74, 2.8, vel=0.72, glide_from=-1.0, eerie=True), mx.b2s(0.5), pan=-0.22, reverb=0.68)
    mx.add_mono(synth_kokyu_bowed(75, 2.6, vel=0.76, glide_from=-1.0, eerie=True), mx.b2s(3.5), pan=-0.20, reverb=0.68)
    mx.add_mono(synth_kokyu_bowed(68, 3.2, vel=0.80, glide_from=+1.0, eerie=True), mx.b2s(7.0), pan=-0.18, reverb=0.68)  # Ab4 Iwato dread!
    mx.add_mono(synth_koto_oshide(62, bend_semitones=1.0, dur_sec=2.5, vel=0.78), mx.b2s(1.5), pan=0.34, reverb=0.60)
    mx.add_mono(synth_koto_oshide(67, bend_semitones=1.0, dur_sec=2.3, vel=0.78), mx.b2s(5.5), pan=-0.32, reverb=0.60)
    mx.add_mono(synth_jushichigen_bass(38, dur_sec=3.6, vel=0.82), mx.b2s(0.5), pan=0.0, reverb=0.50)

    # 5. Mournful Hichiriki Embai cry (bars 3..6) -> Piercing Nohkan Hishigi spirit shrieks (bars 7..9)!
    mx.add_mono(synth_hichiriki_embai(62, mx.d2s(12.0, 4.5), glide_from_semitones=-2.0, vel=0.78), mx.b2s(12.0), pan=-0.18, reverb=0.64)
    mx.add_mono(synth_hichiriki_embai(63, mx.d2s(17.0, 4.5), glide_from_semitones=-1.5, vel=0.84), mx.b2s(17.0), pan=-0.16, reverb=0.64)
    mx.add_mono(synth_hichiriki_embai(68, mx.d2s(22.0, 5.0), glide_from_semitones=-2.0, vel=0.90), mx.b2s(22.0), pan=-0.14, reverb=0.64)
    mx.add_mono(synth_nohkan_hishigi(75, mx.d2s(28.0, 3.5), vel=0.86, shriek=True), mx.b2s(28.0), pan=0.22, reverb=0.62)
    mx.add_mono(synth_nohkan_hishigi(80, mx.d2s(32.5, 4.5), vel=0.92, shriek=True), mx.b2s(32.5), pan=0.20, reverb=0.62)
    # Screaming high Kokyu dissonance in final 6 seconds!
    mx.add_mono(synth_kokyu_bowed(75, mx.d2s(24.0, 12.0), vel=0.82, glide_from=-1.0, eerie=True), mx.b2s(24.0), pan=0.26, reverb=0.62)

    # 6. Kagura-suzu spirit swarm closing in!
    mx.add_stereo(synth_kagura_suzu(dur_sec=2.6, shakes=7, vel=0.74, seed=911), mx.b2s(26.0), reverb=0.56)
    mx.add_stereo(synth_kagura_suzu(dur_sec=2.8, shakes=10, vel=0.88, seed=912), mx.b2s(32.0), reverb=0.52)

    for bar in range(10):
        b0 = bar * 4.0
        if bar == 9:
            for st in (36.0, 36.5, 37.0, 37.5):
                mx.add_mono(synth_odaiko(freq_hz=55.0, vel=0.90, dur_sec=0.45), mx.b2s(st), reverb=0.30)
                mx.add_mono(synth_shime_daiko(rim=False, vel=0.94), mx.b2s(st), pan=-0.15, reverb=0.30)
            # Stark pure-Japanese death cutoff at beat 38.0 (19.0s -> ringing Orin + Biwa + Hyoshigi to 20.0s!)
            mx.add_mono(synth_biwa_sawari(38, dur_sec=2.2, vel=0.98, sawari_amt=0.92), mx.b2s(38.0), pan=0.0, reverb=0.58)
            mx.add_stereo(synth_orin_bowl(freq_hz=1174.66, dur_sec=2.2, vel=0.86), mx.b2s(38.0), reverb=0.72)
            mx.add_mono(synth_odaiko(freq_hz=46.0, vel=0.98, dur_sec=1.8), mx.b2s(38.0), reverb=0.50)
            mx.add_mono(synth_hyoshigi(pitch_scale=0.94, vel=0.98), mx.b2s(38.0), pan=0.0, reverb=0.55)
            continue

        # Pure O-daiko heartbeat (lub-dub!) accelerating automatically with TempoMap!
        hb = [(0.0, 0.78), (0.65, 0.56)] if bar < 3 else [(0.0, 0.84), (0.6, 0.62), (2.0, 0.82), (2.6, 0.60)]
        if bar >= 6:
            hb = [(0.0, 0.90), (0.5, 0.68), (1.0, 0.86), (1.5, 0.66), (2.0, 0.90), (2.5, 0.68), (3.0, 0.88), (3.5, 0.70)]
        for hbt, hbv in hb:
            mx.add_mono(synth_odaiko(freq_hz=52.0, vel=hbv, dur_sec=0.55), mx.b2s(b0 + hbt), reverb=0.32)

        # Mokugyo temple dread tick + Noh Kotsuzumi/Otsuzumi
        mx.add_mono(synth_mokugyo(freq_hz=390.0, vel=0.45 + bar * 0.04), mx.b2s(b0 + 1.5), pan=0.30, reverb=0.52)
        if bar >= 2:
            mx.add_mono(synth_kotsuzumi(base_hz=210.0 + bar * 6.0, bend_ratio=1.34, vel=0.70 + bar * 0.03), mx.b2s(b0 + 1.0), pan=-0.28, reverb=0.44)
            mx.add_mono(synth_otsuzumi(vel=0.68 + bar * 0.03), mx.b2s(b0 + 3.0), pan=0.28, reverb=0.42)

        # Tight Shime-daiko & Biwa Sawari escalating panic!
        if bar >= 4:
            step = 0.5 if bar < 7 else 0.25
            for s in np.arange(0.0, 4.0, step):
                v = (0.52 + 0.08 * (bar - 4)) * (1.0 if s % 1.0 == 0 else 0.72)
                mx.add_mono(synth_shime_daiko(rim=(s % 0.5 != 0), vel=min(0.96, v)), mx.b2s(b0 + float(s)), pan=0.18 if s % 0.5 != 0 else -0.18, reverb=0.30)
            mx.add_mono(synth_biwa_sawari(50 if bar % 2 == 0 else 51, dur_sec=1.3, vel=0.78 + 0.04 * (bar - 4), sawari_amt=0.86), mx.b2s(b0 + 2.0), pan=-0.26, reverb=0.46)
            mx.add_mono(synth_jushichigen_bass(38 if bar % 2 == 0 else 39, dur_sec=1.5, vel=0.78), mx.b2s(b0), reverb=0.34)

    stereo = mx.mixdown_oneshot(
        rt60=3.1, predelay_ms=22.0, reverb_brightness=0.50, reverb_return=0.88,
        delay_sec=0.34, delay_feedback=0.40, delay_lp_hz=2500.0, delay_return=0.46,
        warmth=0.24, width=1.22, low_shelf_db=3.2, mid_dip_db=-1.4, high_shelf_db=0.5,
        target_rms_db=-13.0, fade_out_sec=0.55, seed=9909,
    )
    return export_audio(stereo, OUT_DIR / "09_jp_downed_last_breath_20s.mp3", title="Last Breath — Downed (20s Pure Traditional Japanese Wagakki)")


def main():
    bank = RolandBank()
    print("Rendering 100% Pure Traditional Japanese Wagakki Cues -> audio/ost_japanese/ ...")
    results = []
    for name, fn in [
        ("07 Pure JP Extraction (60s)", compose_fulljp_extraction_60s),
        ("09 Pure JP Downed (20s)", compose_fulljp_downed_20s),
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
