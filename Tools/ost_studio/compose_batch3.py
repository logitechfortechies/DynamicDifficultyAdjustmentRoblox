"""
Batch 3 Composer — The Last Noobian (Resident Evil x Japanese Survival-Horror OST)
  07: Final Evac — Raijin Inbound (Extraction Countdown)    — 138 BPM, 108 bars (~3:08)
  08: Ward Blackout & Interiors (Claustrophobic Dark Drone) —  58 BPM,  48 bars (~3:19)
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
    TrackMixer,
    export_audio,
    synth_analog_bass_note,
    synth_analog_pad_note,
    synth_arp_pulse,
    synth_bonsho_bell,
    synth_bowed_metal,
    synth_fluorescent_hum,
    synth_rain_bed,
    synth_sub_boom,
)


# =============================================================================
# TRACK 07: FINAL EVAC — RAIJIN INBOUND (EXTRACTION COUNTDOWN) — 138 BPM, ~3:08
# =============================================================================
def compose_extraction(bank: RolandBank) -> dict:
    bpm = 138.0
    total_bars = 108  # 108 * 4 * (60/138) = 187.83s (3m 08s)
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=7.5, seed=1997)

    # Key: F Minor — classic RE2 "Escape from the Laboratory" desperate heroic countdown!
    prog_evac = [
        (41, [53, 56, 60, 65]),  # Fm
        (37, [49, 53, 56, 61]),  # Db
        (39, [51, 55, 58, 63]),  # Eb
        (36, [48, 51, 55, 60]),  # Cm
        (34, [46, 49, 53, 58]),  # Bbm
        (37, [49, 53, 56, 61]),  # Db
        (36, [48, 53, 55, 60]),  # Csus4
        (36, [48, 52, 55, 58]),  # C7 -> urgent push back to Fm!
    ]

    prog_final_stand = [
        (41, [53, 56, 60, 65]),  # Fm
        (39, [51, 55, 58, 63]),  # Eb
        (37, [49, 53, 56, 61]),  # Db
        (36, [48, 52, 55, 60]),  # C7
        (44, [56, 60, 63, 68]),  # Ab (heroic evac flare!)
        (39, [51, 55, 58, 63]),  # Eb
        (34, [46, 53, 56, 61]),  # Bbm7
        (36, [48, 52, 55, 61]),  # C7(b9)
    ]

    # Desperate heroic RE countdown lead melody (16-bar arc)
    mel_evac = [
        (0.0,  77, 1.5, 0.80), (1.5, 80, 1.0, 0.76), (2.5, 79, 1.5, 0.76),
        (4.0,  77, 2.0, 0.82), (6.0, 75, 1.0, 0.76), (7.0, 73, 1.0, 0.74),
        (8.0,  75, 2.5, 0.82), (10.5, 77, 1.5, 0.78),
        (12.0, 72, 3.5, 0.80),
        (16.0, 73, 2.0, 0.82), (18.0, 75, 1.0, 0.78), (19.0, 77, 1.0, 0.80),
        (20.0, 80, 2.5, 0.86), (22.5, 79, 1.5, 0.80),
        (24.0, 77, 2.0, 0.84), (26.0, 75, 2.0, 0.80),
        (28.0, 76, 3.5, 0.86),  # E5 leading urgency!
        # Second 8 bars: octave soaring desperation!
        (32.0, 84, 1.5, 0.86), (33.5, 85, 1.0, 0.82), (34.5, 84, 1.5, 0.82),
        (36.0, 82, 2.5, 0.84), (38.5, 80, 1.5, 0.80),
        (40.0, 80, 2.0, 0.84), (42.0, 79, 1.0, 0.80), (43.0, 77, 1.0, 0.78),
        (44.0, 79, 3.5, 0.84),
        (48.0, 85, 2.0, 0.88), (50.0, 84, 1.0, 0.84), (51.0, 82, 1.0, 0.82),
        (52.0, 80, 2.5, 0.86), (54.5, 77, 1.5, 0.82),
        (56.0, 79, 2.0, 0.86), (58.0, 77, 2.0, 0.82),
        (60.0, 76, 3.5, 0.88),
    ]

    for boom_bar in (0, 8, 40, 64, 72, 96):
        mx.add_mono(synth_sub_boom(2.4, 96.0, 30.0, gain=0.72), boom_bar * 4.0 * mx.beat_sec, reverb=0.38)
    for sw_bar in (7, 39, 71):
        mx.play(bank, PRESETS["rev_cymbal"], sw_bar * 4.0 + 1.5, 60, 2.5, vel=0.70, human_ms=3.0)

    for bar in range(total_bars):
        b0 = bar * 4.0
        sec_intro = bar < 8
        sec_run1 = 8 <= bar < 40
        sec_climax1 = 40 <= bar < 64
        sec_tense = 64 <= bar < 72   # Final 30s countdown tension drop!
        sec_final = 72 <= bar < 96   # All-out Raijin extraction sprint!
        sec_tail = bar >= 96

        hot = sec_climax1 or sec_final
        root, chord = prog_final_stand[(bar - 40) % 8] if hot else prog_evac[bar % 8]

        # 1. Relentless Ticking 1998 Countdown 16th-Note Synth Arpeggio (NEVER stops — pure RE self-destruct!)
        arp_pat = [chord[0] + 12, chord[2] + 12, chord[1] + 12, chord[3] + 12]
        for step in range(16):
            an = arp_pat[step % 4]
            v = 0.64 if (step % 4 == 0) else (0.48 if (step % 2 == 0) else 0.36)
            cut = 1900.0 if (sec_intro or sec_tense) else (3400.0 if hot else 2600.0)
            asig = synth_arp_pulse(an, 0.18 * mx.beat_sec, vel=v, cutoff_hz=cut)
            pan = -0.34 if (step % 2 == 0) else 0.34
            mx.add_mono(asig, (b0 + step * 0.25) * mx.beat_sec, pan=pan, gain=0.72, reverb=0.22, delay=0.20)

        # 2. Pulsing Emergency Bass (8th-note driving SH-101)
        if not sec_tense:
            for st in range(8):
                off = 0 if (st % 2 == 0) else 12
                v = 0.86 if (st % 2 == 0) else 0.64
                if sec_intro and st % 2 == 1:
                    continue
                sig = synth_analog_bass_note(root - 12 if root > 39 else root, 0.40 * mx.beat_sec, vel=v, cutoff_hz=820.0 if hot else 660.0, grit=0.40)
                mx.add_mono(sig, (b0 + st * 0.5) * mx.beat_sec, pan=0.0, gain=0.90, reverb=0.10)
        else:
            # Tense pulsing heartbeat bass during countdown drop
            sig = synth_analog_bass_note(root - 12 if root > 39 else root, 1.5 * mx.beat_sec, vel=0.78, cutoff_hz=440.0, grit=0.25)
            mx.add_mono(sig, b0 * mx.beat_sec, pan=0.0, gain=0.88, reverb=0.15)
            mx.add_mono(sig, (b0 + 2.0) * mx.beat_sec, pan=0.0, gain=0.78, reverb=0.15)

        # 3. Military Breakbeat Snare + Power Kit + War Taiko
        if sec_intro:
            # Urgent military snare cadence & ticking rimshots
            for st in (0.0, 1.0, 2.0, 3.0):
                mx.play(bank, PRESETS["power_drums"], b0 + st, 37, 0.2, vel=0.50, human_ms=2.0)  # Clock tick rimshot
            if bar >= 4:
                for step in np.arange(0.0, 4.0, 0.5):
                    v = 0.36 + 0.12 * (bar - 4)
                    mx.play(bank, PRESETS["orch_drums"], b0 + float(step), 38, 0.2, vel=v, human_ms=3.0)
                mx.play(bank, PRESETS["taiko"], b0, 36, 0.5, vel=0.72, human_ms=4.0)
        elif sec_tense:
            # Ticking emergency clock + rising military snare roll bars 68..71!
            for st in (0.0, 1.0, 2.0, 3.0):
                mx.play(bank, PRESETS["woodblock"], b0 + st, 78, 0.18, vel=0.52, human_ms=2.0)
            if bar >= 68:
                subdiv = 0.5 if bar < 70 else 0.25
                frac = (bar - 68) / 4.0
                for step in np.arange(0.0, 4.0, subdiv):
                    v = 0.40 + 0.56 * min(1.0, frac + step / 16.0)
                    mx.play(bank, PRESETS["orch_drums"], b0 + float(step), 38, 0.2, vel=v, human_ms=2.0)
        else:
            # Classic 90s Capcom breakbeat + Taiko sprint!
            for kt in (0.0, 0.75, 1.5, 2.5) if hot else (0.0, 1.5, 2.5):
                mx.play(bank, PRESETS["power_drums"], b0 + kt, 36, 0.3, vel=0.86 if kt == 0.0 else 0.72, human_ms=3.0)
            for st in (1.0, 3.0):
                mx.play(bank, PRESETS["power_drums"], b0 + st, 38, 0.3, vel=0.84, human_ms=3.0)
                mx.play(bank, PRESETS["orch_drums"], b0 + st, 38, 0.25, vel=0.68, human_ms=3.0)
            # Breakbeat ghost snares
            mx.play(bank, PRESETS["orch_drums"], b0 + 1.75, 40, 0.2, vel=0.46, human_ms=3.0)
            mx.play(bank, PRESETS["orch_drums"], b0 + 2.25, 40, 0.2, vel=0.44, human_ms=3.0)
            mx.play(bank, PRESETS["orch_drums"], b0 + 3.75, 40, 0.2, vel=0.52, human_ms=3.0)
            # Urgent 16th hi-hats
            for hh in np.arange(0.0, 4.0, 0.25):
                v = 0.44 if (hh % 1.0 == 0.0) else (0.30 if (hh % 0.5 == 0.0) else 0.20)
                mx.play(bank, PRESETS["power_drums"], b0 + float(hh), 42, 0.14, vel=v, human_ms=2.0)
            # Thunderous Taiko push
            mx.play(bank, PRESETS["taiko"], b0 + 0.0, 38, 0.5, vel=0.78 if hot else 0.64, human_ms=4.0)
            mx.play(bank, PRESETS["taiko"], b0 + 2.5, 41, 0.45, vel=0.70 if hot else 0.56, human_ms=4.0)
            if bar % 8 == 0:
                mx.play(bank, PRESETS["power_cymbal"], b0, 49, 1.6, vel=0.68, human_ms=3.0)
            if bar % 8 == 7:
                for fi, ft in enumerate([2.5, 2.75, 3.0, 3.25, 3.5, 3.75]):
                    mx.play(bank, PRESETS["orch_drums"], b0 + ft, 38, 0.22, vel=0.68 + fi * 0.05, human_ms=2.0)

        # 4. Urgent Strings, Koto Drive & Heroic Brass Swells
        if not sec_intro and not sec_tense:
            mx.play_chord(bank, PRESETS["tremolo_str"], b0, [n + 12 for n in chord], 4.1, vel=0.52 if hot else 0.42, strum_ms=8.0)
            for sb in (0.0, 1.5, 2.5, 3.5):
                mx.play_chord(bank, PRESETS["strings"], b0 + sb, chord, 0.35, vel=0.58 if hot else 0.50, strum_ms=4.0)
            if hot or sec_tail:
                mx.play_chord(bank, PRESETS["brass_stab"], b0, chord[:3], 1.6, vel=0.68, strum_ms=5.0)
                for ki in range(8):
                    mx.play(bank, PRESETS["koto"], b0 + ki * 0.5, chord[ki % 4] + 12, 0.4, vel=0.52, human_ms=4.0)
        elif sec_tense:
            mx.play_chord(bank, PRESETS["tremolo_str"], b0, [65, 68, 72], 4.2, vel=0.50, strum_ms=14.0)
            mx.play_chord(bank, PRESETS["choir_aahs"], b0, [53, 60, 65], 4.2, vel=0.46, strum_ms=16.0)

    # Desperate Heroic Melody (Brass + Violin + Shinobue)
    for blk, full in [(16, False), (40, True), (72, True), (88, True)]:
        n_lim = 32.0 if blk == 88 else 64.0
        for bt, n, dur, v in mel_evac:
            if bt >= n_lim:
                continue
            mx.play(bank, PRESETS["french_horn"], blk * 4.0 + bt, n - 12, dur, vel=v * 0.90, human_ms=5.0)
            mx.play(bank, PRESETS["violin_solo"], blk * 4.0 + bt, n, dur, vel=v * (0.94 if full else 0.80), human_ms=6.0)
            if full:
                mx.play(bank, PRESETS["brass_stab"], blk * 4.0 + bt, n - 12, dur * 0.85, vel=v * 0.74, human_ms=5.0)

    stereo = mx.mixdown(
        rt60=2.3,
        predelay_ms=18.0,
        reverb_brightness=0.58,
        reverb_return=0.72,
        delay_beats=0.5,
        delay_feedback=0.35,
        delay_lp_hz=3000.0,
        delay_return=0.40,
        chorus_rate=0.45,
        chorus_depth_ms=3.8,
        chorus_return=0.44,
        warmth=0.30,
        width=1.20,
        low_shelf_db=2.8,
        mid_dip_db=-1.5,
        high_shelf_db=1.0,
        target_rms_db=-12.8,
        seed=1997,
    )
    return export_audio(stereo, OUT_DIR / "07_final_evac_extraction.mp3", title="Final Evac — Raijin Inbound (Extraction)")


# =============================================================================
# TRACK 08: WARD BLACKOUT & INTERIORS (DARK AMBIENT DRONE) — 58 BPM, ~3:19
# =============================================================================
def compose_blackout_ambient(bank: RolandBank) -> dict:
    bpm = 58.0
    total_bars = 48  # 48 * 4 * (60/58) = 198.62s (3m 19s)
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=10.0, seed=19991)

    # Pure claustrophobic RE Mansion Basement x Silent Hill x Fatal Frame interior darkness:
    # 1. Subterranean air + 50Hz Japanese flickering fluorescent blackout hum (100% seamless!)
    air = synth_rain_bed(mx.loop_sec, gain=0.044, dark=True, seed=808)
    hum = synth_fluorescent_hum(mx.loop_sec, mains_hz=50.0, gain=0.028)
    mx.add_stereo(air, 0.0, gain=1.0, reverb=0.35)
    mx.add_stereo(hum, 0.0, gain=1.0, reverb=0.18)

    # Key: A Minor / Atonal (A1=33, Bb1=34 Phrygian dread, Eb2=39 tritone, E2=40)
    drone_seq = [33, 33, 34, 33, 39, 34, 33, 40]  # changes every 2 bars (16-bar slow tectonic shift)

    # Bowed metallic horror scrapes & waterphone swells at irregular haunting intervals
    metal_events = [
        (3.0,  110.0, 9.0, 0.16),
        (11.0, 116.54, 10.0, 0.18),  # Bb2 minor-2nd rub!
        (19.0, 155.56, 9.5, 0.19),   # Eb3 tritone chill!
        (27.0, 103.83, 10.5, 0.17),
        (35.0, 123.47, 9.0, 0.16),
        (42.0, 110.0, 9.5, 0.15),
    ]
    for mbar, mf, mdur, mg in metal_events:
        mx.add_stereo(synth_bowed_metal(mf, mdur, gain=mg), mbar * 4.0 * mx.beat_sec, reverb=0.85)

    # Distant echoing bronze temple bells & subterranean pipes (Bonsho + Sub-boom)
    for bbar, bf in [(0, 55.0), (16, 58.27), (32, 55.0)]:
        mx.add_stereo(synth_bonsho_bell(freq_hz=bf, dur_sec=13.0, gain=0.32), bbar * 4.0 * mx.beat_sec, reverb=0.85)
    for sbar in (8, 22, 36):
        mx.add_mono(synth_sub_boom(4.0, 54.0, 26.0, gain=0.52), sbar * 4.0 * mx.beat_sec, reverb=0.65)

    # Sparse ghostly detuned Biwa/Shamisen + high lonely piano corridor notes
    ghost_plucks = [
        (5,  1.5, 57, "shamisen", 0.42, -0.45),
        (5,  3.2, 58, "shamisen", 0.36, -0.42),  # A -> Bb chill!
        (9,  0.5, 69, "felt_piano", 0.38, 0.35),
        (9,  2.5, 70, "felt_piano", 0.34, 0.38),
        (13, 1.0, 51, "shamisen", 0.44, -0.38),  # Eb tritone!
        (14, 2.0, 64, "koto", 0.34, 0.48),
        (18, 0.5, 75, "music_box", 0.30, 0.30),
        (18, 1.8, 76, "music_box", 0.28, 0.32),
        (18, 3.0, 69, "music_box", 0.26, 0.30),
        (23, 1.0, 45, "tubular_bell", 0.48, -0.35),
        (25, 2.0, 57, "shamisen", 0.42, 0.42),
        (26, 0.5, 58, "shamisen", 0.38, 0.40),
        (29, 1.5, 81, "celesta", 0.28, -0.48),   # Faint shrine suzu shiver!
        (29, 2.2, 82, "celesta", 0.24, -0.46),
        (33, 0.5, 69, "felt_piano", 0.40, -0.20),
        (34, 1.0, 63, "felt_piano", 0.36, -0.18),  # A -> Eb!
        (37, 2.0, 52, "shamisen", 0.42, 0.45),
        (40, 1.0, 45, "tubular_bell", 0.44, 0.32),
        (44, 2.5, 81, "celesta", 0.26, 0.40),
    ]
    for gbar, gbt, gn, gprof, gvel, gpan in ghost_plucks:
        mx.play(bank, PRESETS[gprof], gbar * 4.0 + gbt, gn, 2.4, vel=gvel, human_ms=28.0, pan_override=gpan)

    # Slow tectonic analog sub-drones & bowed glass / contrabass / tremolo swells (NO DRUMS!)
    for bar in range(0, total_bars, 2):
        b0 = bar * 4.0
        droot = drone_seq[(bar // 2) % len(drone_seq)]
        # Deep cold subterranean drone
        pad = synth_analog_pad_note(droot, 8.2 * mx.beat_sec, attack=2.8, release=3.8, cutoff_hz=310.0, detune_cents=16.0, lfo_hz=0.11, gain=0.28)
        mx.add_stereo(pad, b0 * mx.beat_sec, reverb=0.55)

        # Contrabass long dark bowings every 4 bars
        if bar % 4 == 0:
            mx.play(bank, PRESETS["contrabass"], b0, droot, 12.0, vel=0.46, human_ms=20.0)
            # Ghostly Bowed Glass + Voice Oohs dissonant shimmer in middle section (bars 12..38)
            if 12 <= bar <= 38:
                cluster = [57, 58, 63] if (bar % 8 == 4) else [57, 64, 69]
                mx.play_chord(bank, PRESETS["bowed_glass"], b0 + 1.0, cluster, 12.0, vel=0.36, strum_ms=65.0)
                if bar in (16, 24, 32):
                    mx.play_chord(bank, PRESETS["tremolo_str"], b0 + 2.0, [57, 58], 10.0, vel=0.38, strum_ms=50.0)
                    mx.play_chord(bank, PRESETS["voice_oohs"], b0 + 1.5, [57, 63], 11.0, vel=0.34, strum_ms=60.0)

        # One lone haunting Shakuhachi breath in the darkest core (bars 20 & 36)
        if bar in (20, 36):
            mx.play(bank, PRESETS["shakuhachi"], b0 + 1.0, 69, 4.5, vel=0.42, human_ms=25.0)
            mx.play(bank, PRESETS["shakuhachi"], b0 + 6.0, 64, 5.0, vel=0.36, human_ms=25.0)

    stereo = mx.mixdown(
        rt60=5.4,
        predelay_ms=42.0,
        reverb_brightness=0.34,
        reverb_return=1.08,
        delay_beats=1.25,
        delay_feedback=0.52,
        delay_lp_hz=1700.0,
        delay_return=0.62,
        chorus_rate=0.22,
        chorus_depth_ms=6.5,
        chorus_return=0.55,
        warmth=0.26,
        width=1.26,
        low_shelf_db=3.2,
        mid_dip_db=-1.8,
        high_shelf_db=-1.2,
        target_rms_db=-16.5,
        seed=19991,
    )
    return export_audio(stereo, OUT_DIR / "08_ward_blackout_ambient.mp3", title="Ward Blackout & Interiors (Dark Ambient)")


def main():
    bank = RolandBank()
    print(f"Roland Bank ready ({len(bank.instruments)} instruments). Rendering Batch 3...")
    results = []
    for name, fn in [
        ("07 Extraction / Final Evac — Raijin Inbound", compose_extraction),
        ("08 Blackout & Ward Interiors / Dark Ambient", compose_blackout_ambient),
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
