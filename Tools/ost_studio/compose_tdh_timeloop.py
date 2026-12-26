"""
The Last Noobian — TOKYO DEATH HIGHWAY: TIME LOOP (東京死道 · 04:44)
Pure Traditional Japanese Wagakki + Tape/Radio Loop OST Suite (Tracks 17–21).

Central Musical Architecture — "SIX NOTES" (04:44 Convoy Distress Motif in D):
  Note 1 (16a): D5  (MIDI 74, 587.33 Hz) — Lone note in Loop 1 (17_tdh_empty_road)
  Note 2 (16b): A4  (MIDI 69, 440.00 Hz)
  Note 3 (16c): B4  (MIDI 71, 493.88 Hz)
  Note 4 (16d): E5  (MIDI 76, 659.25 Hz)
  Note 5 (16e): F#5 (MIDI 78, 739.99 Hz)
  Note 6 (16f): D5  (MIDI 74, 587.33 Hz) — Heard complete & warm for the first time in Track 21!

Tracks rendered into audio/ost_highway/ (256 kbps MP3, 44.1 kHz Stereo):
  17_tdh_empty_road.mp3       — loop_empty  (64 BPM, 150.00s, seamless loop)
  18_tdh_something_wrong.mp3  — loop_wrong  (64 BPM, 150.00s, exact sync to 17, seamless loop)
  19_tdh_the_rerun.mp3        — loop_rerun  (112 BPM, 34.29s, seamless loop)
  20_tdh_toll_keeper.mp3      — loop_toll   (72 BPM, 80.00s, seamless loop, 6 coin hits)
  21_tdh_answer_the_call.mp3  — loop_answer (72 BPM, 68.00s, NO LOOP, static -> daylight)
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
OUT_DIR = ROOT / "audio" / "ost_highway"
OUT_DIR.mkdir(parents=True, exist_ok=True)
sys.path.insert(0, str(THIS_DIR))

from engine import (
    SR,
    RolandBank,
    TrackMixer,
    VoiceProfile,
    export_audio,
    fft_lowpass_1d,
    synth_bonsho_bell,
    synth_fluorescent_hum,
    synth_rain_bed,
)
from jp_instruments import (
    AITAKE,
    DynamicMixer,
    TempoMap,
    synth_hyoshigi,
    synth_kagura_suzu,
    synth_koto_oshide,
    synth_kotsuzumi,
    synth_orin_bowl,
    synth_sho_aitake,
)
from jp_orchestra import (
    synth_chappa,
    synth_jushichigen_bass,
    synth_kokyu_bowed,
    synth_mokugyo,
    synth_odaiko,
    synth_ryuteki,
    synth_tsugaru_tataki,
)

# Shared 6-Note Convoy Distress Motif (D Yo -> D Major Sunrise)
SIX_NOTES_MIDI = [74, 69, 71, 76, 78, 74]  # D5, A4, B4, E5, F#5, D5


# =============================================================================
# HELPERS: TAPE WARP / WORN BROADCAST / METAL COIN / RADIO STATIC
# =============================================================================

def apply_tape_wow_flutter(
    stereo: np.ndarray,
    wow_hz: float = 0.14,
    wow_ms: float = 2.6,
    flutter_hz: float = 5.4,
    flutter_ms: float = 0.25,
    hiss_gain: float = 0.0032,
    lp_hz: float | None = None,
    hp_hz: float | None = None,
    seed: int = 444,
    seamless: bool = True,
) -> np.ndarray:
    """
    Apply realistic worn analog cassette/VHS tape wow & flutter modulation
    while keeping EXACT sample length and phase-locked seamless loop boundaries.
    """
    n = stereo.shape[0]
    dur = n / SR
    t = np.arange(n, dtype=np.float64) / SR
    rng = np.random.default_rng(seed)

    # Quantize modulation frequencies to integer cycles across dur for 100% seamless wrap
    if seamless:
        c_wow = max(1, int(round(wow_hz * dur)))
        c_flt = max(1, int(round(flutter_hz * dur)))
        f_wow = c_wow / dur
        f_flt = c_flt / dur
    else:
        f_wow = wow_hz
        f_flt = flutter_hz

    delay_samp = (
        (wow_ms * 0.001 * SR) * (0.5 + 0.5 * np.sin(2.0 * np.pi * f_wow * t))
        + (flutter_ms * 0.001 * SR) * np.sin(2.0 * np.pi * f_flt * t + 0.7)
    )
    idx = np.arange(n, dtype=np.float64) - delay_samp
    if seamless:
        idx = np.mod(idx, n)
    else:
        idx = np.clip(idx, 0.0, n - 1.001)

    i0 = np.floor(idx).astype(np.int64)
    i1 = (i0 + 1) % n if seamless else np.minimum(i0 + 1, n - 1)
    frac = (idx - i0).astype(np.float32)[:, None]

    out = stereo[i0] * (1.0 - frac) + stereo[i1] * frac

    # Subtle vintage tape noise / oxide hiss (periodic in FFT if seamless)
    if hiss_gain > 0.0:
        freqs = np.fft.rfftfreq(n, 1.0 / SR)
        f_safe = np.maximum(freqs, 1.0)
        shape = (1.0 / (f_safe ** 0.25)) * (1.0 / np.sqrt(1.0 + (f_safe / 6500.0) ** 4.0))
        shape *= 1.0 / np.sqrt(1.0 + (300.0 / f_safe) ** 4.0)
        shape[0] = 0.0
        for ch in range(2):
            spec = shape * np.exp(1j * rng.uniform(0.0, 2.0 * np.pi, len(freqs)))
            hz = np.fft.irfft(spec, n=n).astype(np.float32)
            hz /= float(np.std(hz)) + 1e-9
            out[:, ch] += hz * hiss_gain

    if lp_hz is not None:
        out[:, 0] = fft_lowpass_1d(out[:, 0], lp_hz, slope=2.0)
        out[:, 1] = fft_lowpass_1d(out[:, 1], lp_hz, slope=2.0)
    if hp_hz is not None:
        out[:, 0] -= fft_lowpass_1d(out[:, 0], hp_hz, slope=2.0)
        out[:, 1] -= fft_lowpass_1d(out[:, 1], hp_hz, slope=2.0)

    return out.astype(np.float32)


def synth_metal_coin_hit(pitch_scale: float = 1.0, vel: float = 0.85, seed: int = 200) -> np.ndarray:
    """
    Crisp old bronze/silver coin strike onto cold stone/brass toll counter
    with natural metallic inharmonic ring + micro-settle bounce. Returns mono float32.
    """
    rng = np.random.default_rng(seed)
    dur = 1.15
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR

    # Coin metallic modal partials (authentic bright coin clink!)
    base_partials = [
        (2980.0, 1.00, 6.2),
        (4310.0, 0.76, 8.4),
        (5890.0, 0.58, 11.5),
        (7420.0, 0.40, 15.0),
        (9640.0, 0.26, 20.0),
    ]
    sig = np.zeros(n, dtype=np.float64)
    # Primary hit at t=0 + subtle secondary bounce at t=0.095s
    for hit_t, amp_scale in [(0.0, 1.0), (0.092, 0.36), (0.148, 0.14)]:
        dt = t - hit_t
        m = dt >= 0.0
        dt_p = np.maximum(0.0, dt)
        for f, a, d in base_partials:
            fp = f * pitch_scale * rng.uniform(0.996, 1.004)
            sig += m * (a * amp_scale) * np.exp(-dt_p * d) * np.sin(2.0 * np.pi * fp * dt_p + rng.uniform(0, 6.28))
        # Crisp granite contact transient
        clk = fft_lowpass_1d(rng.standard_normal(n).astype(np.float32), 8800.0, slope=2.0)
        sig += m * amp_scale * 0.42 * np.exp(-dt_p * 180.0) * clk

    fade = min(1024, n // 4)
    sig[-fade:] *= np.linspace(1.0, 0.0, fade)
    return (np.tanh(sig * 0.75) * vel * 0.55).astype(np.float32)


def synth_radio_static_opening(dur_sec: float = 12.0, seed: int = 210) -> np.ndarray:
    """
    Analog VHF 121.5 MHz distress radio static that gradually clears into a squelch lock
    and reveals the warm D5 carrier tone. Returns stereo (N, 2).
    """
    rng = np.random.default_rng(seed)
    n = int(round(dur_sec * SR))
    t = np.arange(n, dtype=np.float64) / SR

    raw_l = rng.standard_normal(n).astype(np.float32)
    raw_r = rng.standard_normal(n).astype(np.float32)
    # Band-limited VHF speaker static (550 Hz .. 4600 Hz)
    st_l = fft_lowpass_1d(raw_l, 4600.0, slope=2.0) - fft_lowpass_1d(raw_l, 550.0, slope=2.0)
    st_r = fft_lowpass_1d(raw_r, 4600.0, slope=2.0) - fft_lowpass_1d(raw_r, 550.0, slope=2.0)

    # Static envelope: present 0..7.5s, crisp squelch drop at 7.5s -> vanishes smoothly by 10.5s
    fade_in = np.clip(t / 0.6, 0.0, 1.0)
    drop = 1.0 - 0.82 * (1.0 / (1.0 + np.exp(-(t - 7.55) * 9.0)))
    tail_out = np.clip((10.8 - t) / 2.6, 0.0, 1.0)
    env = (fade_in * drop * tail_out).astype(np.float32)

    # Crackling tuner pops before lock
    pops = (rng.uniform(0, 1, n) > 0.9965).astype(np.float32) * rng.standard_normal(n).astype(np.float32)
    pops = fft_lowpass_1d(pops, 5500.0, slope=1.5) * (t < 7.6).astype(np.float32)

    # Squelch lock click at 7.55s
    dt_q = t - 7.55
    squelch = ((dt_q >= 0) * np.exp(-np.maximum(0.0, dt_q) * 55.0) * np.sin(2.0 * np.pi * 1180.0 * np.maximum(0.0, dt_q))).astype(np.float32)

    # Subtle fading 587.33 Hz (D5!) distress beacon carrier emerging through static 3.5s..10.5s
    c_env = np.clip((t - 3.2) / 2.8, 0.0, 1.0) * np.clip((11.5 - t) / 2.5, 0.0, 1.0)
    carrier = (np.sin(2.0 * np.pi * 587.33 * t) * 0.045 * c_env).astype(np.float32)

    out_l = st_l * env * 0.14 + pops * 0.12 + squelch * 0.16 + carrier
    out_r = st_r * env * 0.14 + np.roll(pops, 11) * 0.12 + squelch * 0.14 + carrier * 0.96
    return np.stack([out_l, out_r], axis=1).astype(np.float32)


def synth_dawn_breeze(dur_sec: float, gain: float = 0.024, seed: int = 211) -> np.ndarray:
    """Gentle sunrise ocean/valley morning breeze (non-looping swell from 34s to end)."""
    rng = np.random.default_rng(seed)
    n = int(round(dur_sec * SR))
    t = np.arange(n, dtype=np.float64) / SR
    out = np.zeros((n, 2), dtype=np.float32)
    for ch in range(2):
        nz = rng.standard_normal(n).astype(np.float32)
        air = fft_lowpass_1d(nz, 1800.0, slope=2.0) - fft_lowpass_1d(nz, 180.0, slope=2.0)
        air /= float(np.std(air)) + 1e-9
        swell = np.clip((t - 30.0) / 14.0, 0.0, 1.0) * (0.78 + 0.22 * np.sin(2.0 * np.pi * 0.12 * t + ch * 1.3))
        out_fade = np.clip((dur_sec - t) / 3.5, 0.0, 1.0)
        out[:, ch] = air * (swell * out_fade).astype(np.float32) * gain
    return out


# =============================================================================
# SHARED ARCHITECTURE FOR TRACKS 17 & 18 (EXACT 64 BPM, 40 BARS = 150.00 s!)
# =============================================================================
# Phrase schedule: sparse single-note D5 events with huge negative space ("Ma")
EMPTY_KOTO_EVENTS = [
    # (bar, beat_in_bar, midi_note, dur_beats, vel, pan, wrong_midi_in_18)
    (0,  1.0, 74, 3.0, 0.56, -0.22, 74),
    (4,  2.5, 74, 3.2, 0.48,  0.18, 74),
    (6,  1.0, 74, 2.8, 0.52, -0.18, 75),  # <-- WRONG NOTE in 18 (Eb5!)
    (9,  3.0, 62, 3.5, 0.42,  0.12, 62),  # low octave D4 ghost
    (12, 1.5, 74, 3.0, 0.54, -0.24, 74),
    (14, 2.0, 74, 3.2, 0.50,  0.22, 73),  # <-- WRONG NOTE in 18 (C#5!)
    (18, 0.5, 74, 3.4, 0.55, -0.16, 74),
    (20, 2.5, 62, 3.5, 0.44,  0.14, 63),  # <-- WRONG NOTE in 18 (Eb4!)
    (23, 1.0, 74, 3.0, 0.50, -0.22, 74),
    (26, 3.0, 74, 3.0, 0.46,  0.20, 75),  # <-- WRONG NOTE in 18 (Eb5!)
    (30, 1.5, 74, 3.4, 0.54, -0.20, 74),
    (33, 2.0, 62, 3.5, 0.42,  0.16, 62),
    (36, 1.0, 74, 3.2, 0.52, -0.18, 75),  # <-- WRONG NOTE in 18 (Eb5!)
    (38, 2.5, 74, 2.5, 0.44,  0.12, 74),
]

EMPTY_SHAKU_EVENTS = [
    # (bar, beat_in_bar, midi_note, dur_beats, vel, pan, wrong_midi_in_18)
    (2,  0.5, 74, 5.0, 0.44,  0.34, 74),
    (10, 1.0, 74, 5.5, 0.40, -0.32, 74),
    (16, 0.0, 74, 5.0, 0.42,  0.30, 75),  # <-- ghostly Eb5 drift in 18
    (24, 1.5, 86, 4.5, 0.32, -0.36, 86),  # distant airy high D6 breath
    (31, 0.5, 74, 5.5, 0.44,  0.28, 73),  # <-- ghostly C#5 drift in 18
]


# =============================================================================
# TRACK 17: 17_tdh_empty_road (loop_empty — 64 BPM, 40 bars = 150.00s, Loop)
# =============================================================================
def compose_17_empty_road(bank: RolandBank) -> dict:
    bpm = 64.0
    total_bars = 40  # 40 * 4 * (60/64) = 150.00s exact (2:30)!
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=10.0, seed=9117)

    # Whisper-quiet pre-dawn 04:44 empty concrete air + faint 50 Hz Japanese sodium-lamp hum
    mx.add_stereo(synth_rain_bed(mx.loop_sec, gain=0.011, dark=True, seed=917), 0.0, reverb=0.18)
    mx.add_stereo(synth_fluorescent_hum(mx.loop_sec, mains_hz=50.0, gain=0.0042), 0.0, reverb=0.10)

    KOTO = VoiceProfile(
        prog=107, gain=0.52, pan=-0.20, attack=0.006, decay=1.85, sustain=0.08, release=1.45,
        lp_hz=4800.0, reverb_send=0.78, delay_send=0.34,
    )
    SHAKU = VoiceProfile(
        prog=77, gain=0.40, pan=0.32, attack=0.55, decay=0.80, sustain=0.74, release=1.40,
        lp_hz=3600.0, vibrato_hz=3.8, vibrato_cents=12.0, vibrato_delay=0.65,
        reverb_send=0.88, delay_send=0.32,
    )

    # ONLY NOTE 1 (D5 / D4 / D6) — ZERO drums, enormous haunting space!
    for bar, bt, mn, dur_b, vel, pan, _ in EMPTY_KOTO_EVENTS:
        mx.play(bank, KOTO, bar * 4.0 + bt, mn, dur_b, vel=vel, human_ms=16.0, pan_override=pan)
        if mn == 74 and bar in (0, 12, 18, 30):
            # Subtle pure silk-string resonance double
            mx.add_mono(
                synth_koto_oshide(74.0, bend_semitones=0.0, dur_sec=3.4, vel=vel * 0.52),
                (bar * 4.0 + bt) * mx.beat_sec,
                pan=pan * 0.85, gain=0.22, reverb=0.72, delay=0.24,
            )

    for bar, bt, mn, dur_b, vel, pan, _ in EMPTY_SHAKU_EVENTS:
        mx.play(bank, SHAKU, bar * 4.0 + bt, mn, dur_b, vel=vel, human_ms=22.0, pan_override=pan)

    # Extremely distant open-octave D breath on Sho (bars 8 & 28) and lone D5 Orin shimmer (bars 0 & 20)
    for b in (8, 28):
        mx.add_stereo(
            synth_sho_aitake([62, 74, 86], dur_sec=12.0, attack=3.4, release=3.8, gain=0.055, brightness=0.38, seed=917 + b),
            b * 4.0 * mx.beat_sec, reverb=0.76,
        )
    for b in (0, 20):
        mx.add_stereo(
            synth_orin_bowl(freq_hz=587.33, dur_sec=8.5, vel=0.40),
            (b * 4.0 + 1.0) * mx.beat_sec, gain=0.13, reverb=0.80,
        )

    audio = mx.mixdown(
        rt60=4.20, predelay_ms=34.0, reverb_brightness=0.40, reverb_return=0.88,
        delay_beats=1.5, delay_feedback=0.36, delay_lp_hz=2100.0, delay_return=0.38,
        chorus_rate=0.18, chorus_depth_ms=3.2, chorus_return=0.20,
        warmth=0.16, width=1.22, low_shelf_db=1.0, mid_dip_db=-1.4, high_shelf_db=-0.6,
        target_rms_db=-18.2, seed=9117,
    )
    out = OUT_DIR / "17_tdh_empty_road.mp3"
    m = export_audio(audio, out, title="04:44 Empty Road — Loop 1", artist="The Last Noobian OST")
    return {
        "id": "17", "key": "loop_empty", "phase": "loop", "category": "LOOP 1 · EMPTY ROAD",
        "filename": out.name, "title": "04:44 Empty Road — Loop 1", "jp": "零時四四分 · 無人の高速",
        "usage": "Loop 1 empty highway — almost nothing: one lone D5 koto note, far shakuhachi, vast silence, zero drums",
        "trigger": "Loop_Number == 1 (Drive / Build / Wake)",
        "bpm": "64 BPM", "musical_key": "D (Note 1 Only: D5)",
        "style": "Solo 13-String Koto (Single Note D5), Far Shakuhachi, Distant D-Octave Shō, Orin Shimmer, 50 Hz Streetlamp Hum & Pre-Dawn Highway Air (Zero Drums)",
        "loop": True, "duration_sec": m["duration_sec"],
        "duration_fmt": f"{int(m['duration_sec']//60)}:{int(m['duration_sec']%60):02d}",
        "size_mb": round(out.stat().st_size / 1048576, 2), "status": "ready",
    }


# =============================================================================
# TRACK 18: 18_tdh_something_wrong (loop_wrong — EXACT 64 BPM, 150.00s, Loop)
# =============================================================================
def compose_18_something_wrong(bank: RolandBank) -> dict:
    bpm = 64.0
    total_bars = 40  # EXACT same 150.00s & 64 BPM as Track 17 for live phase-locked crossfade!
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=10.0, seed=9118)

    # Slightly darker 04:44 wind + dragging 48.8 Hz (slightly slow!) fluorescent hum
    mx.add_stereo(synth_rain_bed(mx.loop_sec, gain=0.014, dark=True, seed=918), 0.0, reverb=0.22)
    mx.add_stereo(synth_fluorescent_hum(mx.loop_sec, mains_hz=48.8, gain=0.0060), 0.0, reverb=0.14)

    # Tape-slowed pitch sag (-0.30 semitones = -30 cents flat — sounds like a cassette running slow!)
    TAPE_SAG = -0.30

    KOTO_W = VoiceProfile(
        prog=107, gain=0.52, pan=-0.20, attack=0.008, decay=1.95, sustain=0.09, release=1.50,
        lp_hz=4100.0, reverb_send=0.80, delay_send=0.38,
    )
    SHAKU_W = VoiceProfile(
        prog=77, gain=0.41, pan=0.32, attack=0.62, decay=0.85, sustain=0.76, release=1.45,
        lp_hz=3200.0, vibrato_hz=3.1, vibrato_cents=18.0, vibrato_delay=0.55,
        reverb_send=0.90, delay_send=0.36,
    )

    # Same phrase anchors as 17, but ~65ms sluggish behind the beat + tape-sag pitch + WRONG NOTES!
    drag_beats = 0.075  # ~70 ms sluggish tape feel without drifting across bars!
    for bar, bt, orig_mn, dur_b, vel, pan, wrong_mn in EMPTY_KOTO_EVENTS:
        is_wrong = (wrong_mn != orig_mn)
        mx.play(
            bank, KOTO_W, bar * 4.0 + bt + drag_beats,
            wrong_mn + TAPE_SAG, dur_b * 1.06, vel=vel * (1.06 if is_wrong else 0.96),
            human_ms=18.0, pan_override=pan,
        )
        if is_wrong:
            # Uncanny downward Oshide pitch-sag accent on the wrong note!
            mx.add_mono(
                synth_koto_oshide(float(wrong_mn) + TAPE_SAG, bend_semitones=-0.65, dur_sec=3.6, vel=vel * 0.62),
                (bar * 4.0 + bt + drag_beats) * mx.beat_sec,
                pan=pan, gain=0.26, reverb=0.78, delay=0.28,
            )

    for bar, bt, orig_mn, dur_b, vel, pan, wrong_mn in EMPTY_SHAKU_EVENTS:
        mx.play(
            bank, SHAKU_W, bar * 4.0 + bt + drag_beats,
            wrong_mn + TAPE_SAG, dur_b * 1.05, vel=vel,
            human_ms=24.0, pan_override=pan,
        )

    # Uncanny low Sho Iwato dissonance & creeping bowed Kokyu shadow on the wrong-note bars
    for b in (8, 28):
        # Slightly flat Iwato cluster instead of pure D octave
        mx.add_stereo(
            synth_sho_aitake([62.0 + TAPE_SAG, 63.0 + TAPE_SAG, 74.0 + TAPE_SAG, 75.0 + TAPE_SAG], dur_sec=12.2, attack=3.4, release=3.8, gain=0.068, brightness=0.40, seed=918 + b),
            b * 4.0 * mx.beat_sec, reverb=0.78,
        )
    for b in (6, 20, 36):
        mx.add_mono(
            synth_kokyu_bowed(75.0 + TAPE_SAG, dur_sec=4.6, vel=0.44, glide_from=-1.0, eerie=True, seed=9180 + b),
            (b * 4.0 + 1.5) * mx.beat_sec, pan=-0.34 if b == 6 else 0.34, gain=0.22, reverb=0.84, delay=0.22,
        )
    # Deep barely-there subterranean Bass Koto pulse on bars 14 & 30 (no drums!)
    for b, root_n in [(14, 38.0 + TAPE_SAG), (30, 39.0 + TAPE_SAG)]:
        mx.add_mono(
            synth_jushichigen_bass(root_n, dur_sec=5.0, vel=0.52, bend_semitones=-0.45, seed=918 + b),
            b * 4.0 * mx.beat_sec, pan=0.0, gain=0.30, reverb=0.68,
        )
    for b in (0, 20):
        # Slightly flat detuned Orin bowl (577.2 Hz vs 587.33 Hz -> eerie beating when crossfaded with 17!)
        mx.add_stereo(
            synth_orin_bowl(freq_hz=577.2, dur_sec=8.5, vel=0.42),
            (b * 4.0 + 1.0 + drag_beats) * mx.beat_sec, gain=0.14, reverb=0.82,
        )

    audio = mx.mixdown(
        rt60=4.35, predelay_ms=36.0, reverb_brightness=0.36, reverb_return=0.88,
        delay_beats=1.5, delay_feedback=0.40, delay_lp_hz=1850.0, delay_return=0.42,
        chorus_rate=0.16, chorus_depth_ms=4.2, chorus_return=0.26,
        warmth=0.26, width=1.22, low_shelf_db=1.6, mid_dip_db=-1.6, high_shelf_db=-1.2,
        target_rms_db=-18.0, seed=9118,
    )
    # Apply genuine worn analog cassette tape wow & flutter (exact 150.00s sample-locked seamless!)
    audio = apply_tape_wow_flutter(
        audio, wow_hz=0.12, wow_ms=3.4, flutter_hz=4.8, flutter_ms=0.35,
        hiss_gain=0.0038, lp_hz=9200.0, seed=9118, seamless=True,
    )
    out = OUT_DIR / "18_tdh_something_wrong.mp3"
    m = export_audio(audio, out, title="Something Wrong — Loop 2", artist="The Last Noobian OST")
    return {
        "id": "18", "key": "loop_wrong", "phase": "loop", "category": "LOOP 2 · SOMETHING WRONG",
        "filename": out.name, "title": "Something Wrong — Loop 2", "jp": "違和感 · 遅れたテープ",
        "usage": "Loop 2 eerie mirror of Track 17 — exact same 64 BPM & 2:30 length for seamless live crossfading, with one wrong note (Eb5/C#5) and slow-dragging tape wow",
        "trigger": "Loop_Number == 2 (live crossfade against 17_tdh_empty_road)",
        "bpm": "64 BPM (Synced to 17)", "musical_key": "D / Eb Detuned (-30¢ Tape Sag)",
        "style": "Tape-Slowed 13-String Koto (Wrong Note Bends), Far Shakuhachi, Eerie Kokyū Shadow, Flat Iwato Shō, Detuned Orin & Analog Tape Wow/Flutter (Zero Drums)",
        "loop": True, "duration_sec": m["duration_sec"],
        "duration_fmt": f"{int(m['duration_sec']//60)}:{int(m['duration_sec']%60):02d}",
        "size_mb": round(out.stat().st_size / 1048576, 2), "status": "ready",
    }


# =============================================================================
# TRACK 19: 19_tdh_the_rerun (loop_rerun — 112 BPM, 16 bars = 34.29s, Loop)
# =============================================================================
def compose_19_the_rerun(bank: RolandBank) -> dict:
    bpm = 112.0
    total_bars = 16  # 16 * 4 * (60/112) = 34.29s exact! (Brief: 30 to 40 s, loops)
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=4.5, seed=9119)

    SHAM = VoiceProfile(
        prog=106, gain=0.78, pan=0.14, attack=0.002, decay=0.34, sustain=0.08, release=0.16,
        lp_hz=6400.0, reverb_send=0.22, delay_send=0.10,
    )
    SHAM2 = VoiceProfile(
        prog=106, gain=0.52, pan=-0.26, attack=0.003, decay=0.30, sustain=0.08, release=0.15,
        lp_hz=5800.0, reverb_send=0.24, delay_send=0.12,
    )
    SHINO = VoiceProfile(
        prog=73, gain=0.46, pan=-0.16, attack=0.025, decay=0.24, sustain=0.76, release=0.20,
        lp_hz=5600.0, vibrato_hz=5.8, vibrato_cents=16.0, vibrato_delay=0.14,
        reverb_send=0.30, delay_send=0.10,
    )

    # Cheerful worn-out 1980s Japanese TV showtime jingle in bright D Yo (D - E - F# - A - B)!
    # Bass progression: D - A - Bm - G | D - G - A - A7 (classic variety-show bounce!)
    chords = [
        (50, [62, 66, 69]),  # D
        (45, [57, 61, 64]),  # A
        (47, [59, 62, 66]),  # Bm
        (43, [55, 59, 62]),  # G
        (50, [62, 66, 69]),  # D
        (43, [55, 59, 62]),  # G
        (45, [57, 62, 64]),  # Asus4
        (45, [57, 61, 64]),  # A (turnaround!)
    ]

    for bar in range(total_bars):
        root, tri = chords[bar % 8]
        t_bar = bar * 4.0 * mx.beat_sec
        # Subtle worn-tape sag on the final bar (bar 15) like a tired broadcast reel!
        bar_sag = -0.18 if bar == 15 else (-0.08 if bar == 7 else 0.0)

        # 1. Bouncy "Oom-Pah" TV jingle Shamisen & Bass Koto rhythm
        mx.add_mono(synth_jushichigen_bass(root - 12 + bar_sag, dur_sec=0.55, vel=0.74, seed=bar * 11), t_bar, pan=-0.06, gain=0.46, reverb=0.14)
        mx.add_mono(synth_jushichigen_bass(root - 5 + bar_sag, dur_sec=0.50, vel=0.66, seed=bar * 13), (bar * 4.0 + 2.0) * mx.beat_sec, pan=-0.06, gain=0.40, reverb=0.14)

        # Crisp offbeat Shamisen chord chops (beats 1&, 2, 3&, 4)
        for boff, v in [(0.5, 0.54), (1.0, 0.72), (2.5, 0.54), (3.0, 0.74), (3.5, 0.58)]:
            for k, cn in enumerate(tri):
                mx.play(bank, SHAM2, bar * 4.0 + boff + k * 0.02, cn + bar_sag, 0.30, vel=v, human_ms=5.0)
        if bar % 2 == 0:
            mx.add_mono(synth_tsugaru_tataki(root + 12 + bar_sag, dur_sec=0.30, vel=0.78, seed=bar * 17), t_bar, pan=0.24, gain=0.28, reverb=0.14)

        # 2. Jaunty Chappa brass hand-cymbals (star of the rhythm!) + Kabuki Hyoshigi + Kotsuzumi!
        for st in range(8):
            is_open = (st == 6 and bar % 4 == 3) or (st == 0 and bar in (0, 8))
            cv = 0.78 if is_open else (0.58 if st % 2 == 1 else 0.36)
            mx.add_mono(synth_chappa(open_cym=is_open, vel=cv, seed=bar * 41 + st), (bar * 4.0 + st * 0.5) * mx.beat_sec, pan=0.30 if st % 2 == 0 else -0.24, gain=0.34 if is_open else 0.28, reverb=0.16)
        # Bouncy Kotsuzumi shoulder drum on 2 & 4
        mx.add_mono(synth_kotsuzumi(225.0, bend_ratio=1.28, vel=0.72, seed=bar * 19), (bar * 4.0 + 1.0) * mx.beat_sec, pan=-0.26, gain=0.32, reverb=0.22)
        mx.add_mono(synth_kotsuzumi(248.0, bend_ratio=1.22, vel=0.76, seed=bar * 23), (bar * 4.0 + 3.0) * mx.beat_sec, pan=0.26, gain=0.34, reverb=0.22)
        # Showtime Hyoshigi clappers on intro & turnarounds!
        if bar in (0, 7, 8, 15):
            for k, boff in enumerate([2.0, 2.5, 3.0, 3.5]):
                mx.add_mono(synth_hyoshigi(pitch_scale=1.02 + 0.03 * k, vel=0.74, seed=bar * 53 + k), (bar * 4.0 + boff) * mx.beat_sec, pan=0.32 if k % 2 == 0 else -0.32, gain=0.26, reverb=0.20)

    # Cheerful, catchy, slightly manic Shamisen lead jingle (secretly built on D5-A4-B4-E5-F#5-D5!)
    jingle_8 = [
        # Bar 0: bright call! D5 - A4 - B4 - D5
        (0, 0.0, 74, 0.45, 0.90), (0, 0.5, 69, 0.45, 0.80), (0, 1.0, 71, 0.45, 0.84), (0, 1.5, 74, 0.45, 0.88),
        (0, 2.0, 76, 0.65, 0.92), (0, 3.0, 78, 0.70, 0.94),
        # Bar 1: cheerful bounce down E5 - D5 - B4 - A4
        (1, 0.0, 76, 0.45, 0.88), (1, 0.5, 74, 0.45, 0.82), (1, 1.0, 71, 0.45, 0.82), (1, 1.5, 69, 0.45, 0.84),
        (1, 2.0, 73, 0.85, 0.86), (1, 3.0, 69, 0.75, 0.82),
        # Bar 2: playful skip! B4 - D5 - F#5 - E5
        (2, 0.0, 71, 0.45, 0.86), (2, 0.5, 74, 0.45, 0.84), (2, 1.0, 78, 0.65, 0.92), (2, 2.0, 76, 0.45, 0.86),
        (2, 2.5, 74, 0.45, 0.84), (2, 3.0, 71, 0.70, 0.84),
        # Bar 3: TV-jingle cadence! G - A - B - D5!
        (3, 0.0, 67, 0.45, 0.84), (3, 0.5, 69, 0.45, 0.84), (3, 1.0, 71, 0.85, 0.90), (3, 2.0, 74, 1.25, 0.92),
        # Bar 4: full 6-note motif disguised as a bright showtime jingle!
        (4, 0.0, 74, 0.55, 0.92), (4, 0.75, 69, 0.55, 0.84), (4, 1.5, 71, 0.55, 0.86),
        (4, 2.25, 76, 0.65, 0.94), (4, 3.0, 78, 0.75, 0.96),
        # Bar 5: bouncy resolve D5 - B4 - G4 - B4
        (5, 0.0, 74, 0.80, 0.92), (5, 1.0, 71, 0.45, 0.84), (5, 1.5, 67, 0.45, 0.82), (5, 2.0, 71, 0.85, 0.88), (5, 3.0, 74, 0.70, 0.86),
        # Bar 6: cheeky lift E5 - F#5 - E5 - D5
        (6, 0.0, 76, 0.45, 0.90), (6, 0.5, 78, 0.45, 0.92), (6, 1.0, 76, 0.45, 0.86), (6, 1.5, 74, 0.45, 0.84),
        (6, 2.0, 73, 0.75, 0.88), (6, 3.0, 76, 0.75, 0.90),
        # Bar 7: worn-out TV sting turnaround!
        (7, 0.0, 74, 0.45, 0.88), (7, 0.5, 73, 0.45, 0.84), (7, 1.0, 69, 0.85, 0.88), (7, 2.5, 73, 0.45, 0.82), (7, 3.25, 76, 0.50, 0.86),
    ]

    # First 8 bars: solo jaunty Shamisen jingle; second 8 bars: Shinobue joins in unison/octave + slightly weirder worn pitch!
    for bo, bt, m, d, v in jingle_8:
        sag = -0.10 if bo == 7 else 0.0
        mx.play(bank, SHAM, bo * 4.0 + bt, m + sag, d, vel=v, human_ms=5.0)

    for bo, bt, m, d, v in jingle_8:
        # In the repeat (bars 8..15), one sneaky note on bar 14 turns flat (Eb5!) & bar 15 sags slightly like worn VHS
        m2 = 75 if (bo == 6 and bt == 1.5) else m
        sag = -0.22 if bo == 7 else -0.05
        mx.play(bank, SHAM, (8 + bo) * 4.0 + bt, m2 + sag, d, vel=v, human_ms=6.0)
        if bt in (0.0, 1.0, 2.0, 3.0) or bo in (4, 6):
            mx.play(bank, SHINO, (8 + bo) * 4.0 + bt, m2 + sag, d * 1.05, vel=v * 0.78, human_ms=7.0)

    audio = mx.mixdown(
        rt60=1.25, predelay_ms=12.0, reverb_brightness=0.58, reverb_return=0.44,
        delay_beats=0.5, delay_feedback=0.18, delay_lp_hz=3000.0, delay_return=0.16,
        chorus_rate=0.55, chorus_depth_ms=2.8, chorus_return=0.18,
        warmth=0.40, width=1.08, low_shelf_db=-1.2, mid_dip_db=1.4, high_shelf_db=-1.6,
        target_rms_db=-14.0, seed=9119,
    )
    # Give it unmistakable worn-out late-night UHF broadcast tape character!
    audio = apply_tape_wow_flutter(
        audio, wow_hz=0.35, wow_ms=2.8, flutter_hz=6.2, flutter_ms=0.45,
        hiss_gain=0.0065, lp_hz=6400.0, hp_hz=175.0, seed=9119, seamless=True,
    )
    out = OUT_DIR / "19_tdh_the_rerun.mp3"
    m = export_audio(audio, out, title="The Rerun — Signal 121.5 Jingle", artist="The Last Noobian OST")
    return {
        "id": "19", "key": "loop_rerun", "phase": "loop", "category": "LOOP 3 · THE RERUN",
        "filename": out.name, "title": "The Rerun — Signal 121.5 Jingle", "jp": "再放送 · シグナル121.5",
        "usage": "Loop 3 — Signal 121.5's cheerful, worn-out late-night TV show jingle on Shamisen, Chappa & Hyōshigi over faded VHS tape",
        "trigger": "Loop_Number == 3 (Signal announces the rerun before normal road music resumes)",
        "bpm": "112 BPM", "musical_key": "D Yo (Worn Broadcast Tape)",
        "style": "Tsugaru Shamisen (Tataki), Chappa Hand Cymbals, Hyōshigi Clappers, Kotsuzumi, Shinobue, 17-String Bass Koto & Vintage UHF Broadcast Tape Wow/Flutter",
        "loop": True, "duration_sec": m["duration_sec"],
        "duration_fmt": f"{int(m['duration_sec']//60)}:{int(m['duration_sec']%60):02d}",
        "size_mb": round(out.stat().st_size / 1048576, 2), "status": "ready",
    }


# =============================================================================
# TRACK 20: 20_tdh_toll_keeper (loop_toll — 72 BPM, 24 bars = 80.00s, Loop)
# =============================================================================
def compose_20_toll_keeper(bank: RolandBank) -> dict:
    bpm = 72.0
    total_bars = 24  # 24 * 4 * (60/72) = 80.00s exact! (Brief: 60 to 90 s, loops)
    mx = TrackMixer(bpm=bpm, total_bars=total_bars, tail_sec=10.0, seed=9120)

    # Cold stone expressway tunnel draft + faint 50 Hz booth hum
    mx.add_stereo(synth_rain_bed(mx.loop_sec, gain=0.015, dark=True, seed=920), 0.0, reverb=0.28)
    mx.add_stereo(synth_fluorescent_hum(mx.loop_sec, mains_hz=50.0, gain=0.0055), 0.0, reverb=0.14)

    KOTO_COLD = VoiceProfile(
        prog=107, gain=0.46, pan=-0.26, attack=0.005, decay=1.45, sustain=0.08, release=1.10,
        lp_hz=4900.0, reverb_send=0.72, delay_send=0.26,
    )

    # 1. LOW BONSHO — deep slow bronze temple bell tolling in the dark tunnel!
    # Low D2 (73.42 Hz) and A1 (55.00 Hz) at bars 0, 8, 16 (and soft A1 at bar 12)
    for b, f_bell, g in [(0, 73.42, 0.48), (8, 55.00, 0.44), (16, 73.42, 0.48), (20, 69.30, 0.34)]:
        mx.add_stereo(synth_bonsho_bell(freq_hz=f_bell, dur_sec=11.5, gain=g), b * 4.0 * mx.beat_sec, reverb=0.68)

    # 2. EXACTLY SIX METAL COIN HITS PER ROUND (ceremonial, cold, polite spacing: bars 2, 6, 10, 14, 18, 22!)
    coin_bars = [
        (2,  1.0, 1.00,  0.22),
        (6,  1.0, 0.96, -0.18),
        (10, 1.0, 1.04,  0.24),
        (14, 1.0, 0.93, -0.20),
        (18, 1.0, 1.02,  0.18),
        (22, 1.0, 0.98, -0.16),
    ]
    for idx, (cb, cbt, pscale, cpan) in enumerate(coin_bars):
        t_c = (cb * 4.0 + cbt) * mx.beat_sec
        mx.add_mono(synth_metal_coin_hit(pitch_scale=pscale, vel=0.86, seed=9200 + idx), t_c, pan=cpan, gain=0.62, reverb=0.58, delay=0.22)

    # 3. Cold, polite restraint: sparse Bass Koto, icy Sho Iwato breath, slow Mokugyo ledger ticks,
    #    hollow Koto notes echoing fragments of the 6-note motif, & distant bowed Kokyu!
    for bar in range(total_bars):
        t_bar = bar * 4.0 * mx.beat_sec

        # Slow polite Mokugyo tick on beat 3 of alternating bars (like counting coins / clock at 04:44)
        if bar % 2 == 1:
            mx.add_mono(synth_mokugyo(freq_hz=370.0 if bar % 4 == 1 else 348.0, vel=0.46, seed=bar * 13), (bar * 4.0 + 2.5) * mx.beat_sec, pan=-0.34, gain=0.20, reverb=0.60, delay=0.24)

        # Subterranean 17-string Bass Koto anchor every 4 bars
        if bar % 4 == 0:
            bn = 38 if bar in (0, 8, 16) else (33 if bar == 4 else (39 if bar == 12 else 37))
            mx.add_mono(synth_jushichigen_bass(bn, dur_sec=4.8, vel=0.68, seed=bar * 19), t_bar, pan=-0.04, gain=0.46, reverb=0.48)

        # Cold icy Gagaku Sho tunnel haze every 6 bars
        if bar % 6 == 0:
            sho_k = "iwato_d" if bar in (0, 12) else "insen_d"
            mx.add_stereo(synth_sho_aitake(AITAKE[sho_k], dur_sec=11.5, attack=2.8, release=3.2, gain=0.11, brightness=0.44, seed=bar * 23), t_bar, reverb=0.68)

        # Polite, clipped Koto ledger phrases (hollow 4ths/5ths & cold fragments of D5-A4-B4)
        if bar in (1, 5, 9, 13, 17, 21):
            frag = [(0.5, 74), (2.0, 69)] if bar in (1, 9, 17) else [(0.5, 69), (2.0, 70)]  # Bb4 cold minor-sixth chill!
            for boff, kn in frag:
                mx.play(bank, KOTO_COLD, bar * 4.0 + boff, kn, 2.2, vel=0.46, human_ms=10.0)
        if bar in (4, 12, 20):
            mx.add_mono(synth_kokyu_bowed(69.0 if bar != 12 else 75.0, dur_sec=4.8, vel=0.52, glide_from=-1.0, eerie=True, seed=bar * 31), (bar * 4.0 + 1.0) * mx.beat_sec, pan=0.30, gain=0.26, reverb=0.72, delay=0.18)

    audio = mx.mixdown(
        rt60=3.75, predelay_ms=28.0, reverb_brightness=0.42, reverb_return=0.84,
        delay_beats=1.0, delay_feedback=0.34, delay_lp_hz=2400.0, delay_return=0.34,
        chorus_rate=0.20, chorus_depth_ms=3.5, chorus_return=0.22,
        warmth=0.20, width=1.20, low_shelf_db=2.4, mid_dip_db=-1.6, high_shelf_db=0.4,
        target_rms_db=-16.4, seed=9120,
    )
    out = OUT_DIR / "20_tdh_toll_keeper.mp3"
    m = export_audio(audio, out, title="The Toll Keeper — Tunnel Offer", artist="The Last Noobian OST")
    return {
        "id": "20", "key": "loop_toll", "phase": "loop", "category": "TUNNEL · TOLL KEEPER",
        "filename": out.name, "title": "The Toll Keeper — Tunnel Offer", "jp": "料金所守 · 六文の取引",
        "usage": "Tunnel Toll Keeper trade — cold, polite dread with low cavernous Bonshō and exactly six crisp metal coin hits per round",
        "trigger": "Loop_State == 'Toll' (inside Tunnel toll booth)",
        "bpm": "72 BPM", "musical_key": "D Iwato / In-Sen",
        "style": "Deep Tunnel Bonshō (D2/A1), Six Metallic Coin Hits, Sparse 13-String & 17-String Koto, Icy Shō Iwato Breath, Eerie Kokyū, Mokugyo & Stone Tunnel Draft",
        "loop": True, "duration_sec": m["duration_sec"],
        "duration_fmt": f"{int(m['duration_sec']//60)}:{int(m['duration_sec']%60):02d}",
        "size_mb": round(out.stat().st_size / 1048576, 2), "status": "ready",
    }


# =============================================================================
# TRACK 21: 21_tdh_answer_the_call (loop_answer — 72 BPM, 68.00s, NO LOOP!)
# =============================================================================
def compose_21_answer_the_call(bank: RolandBank) -> dict:
    # Exact 68.00s one-shot (Brief: 60 to 75 s, no loop: starts with radio static, ends in daylight. All six notes, warm!)
    exact_sec = 68.0
    total_beats = 81.6  # 72 BPM -> 81.6 * (60/72) = 68.00s exact!
    # Gentle natural ritardando on the final 10 beats as daylight settles into peace
    tmap = TempoMap([(0.0, 72.0), (68.0, 72.0), (81.6, 56.0)])
    mx = DynamicMixer(tempo_map=tmap, total_beats=total_beats, tail_sec=6.0, exact_sec=exact_sec, seed=9121)

    # 1. OPENING: Analog VHF 121.5 MHz distress radio static clearing at ~7.5s into D5 carrier!
    mx.add_stereo(synth_radio_static_opening(dur_sec=12.5, seed=921), 0.0, gain=1.0, reverb=0.14)
    # 2. SECOND HALF: Warm sunrise coastal breeze gently blooming from 30s to end
    mx.add_stereo(synth_dawn_breeze(dur_sec=exact_sec, gain=0.028, seed=922), 0.0, reverb=0.22)

    KOTO = VoiceProfile(
        prog=107, gain=0.64, pan=-0.20, attack=0.005, decay=1.45, sustain=0.14, release=1.10,
        lp_hz=6800.0, reverb_send=0.56, delay_send=0.22,
    )
    KOTO2 = VoiceProfile(
        prog=107, gain=0.48, pan=0.28, attack=0.006, decay=1.35, sustain=0.12, release=0.95,
        lp_hz=6400.0, reverb_send=0.60, delay_send=0.26,
    )
    SHAKU = VoiceProfile(
        prog=77, gain=0.58, pan=0.14, attack=0.14, decay=0.55, sustain=0.82, release=0.90,
        lp_hz=5200.0, vibrato_hz=4.4, vibrato_cents=14.0, vibrato_delay=0.30,
        reverb_send=0.64, delay_send=0.24,
    )

    # Warm sunrise D Major / Yo Sho clusters (NO Iwato darkness — pure golden dawn!)
    sho_d  = [62, 66, 69, 74, 76, 81]  # Radiant Dadd9 sunrise
    sho_bm = [59, 66, 69, 74, 76, 78]  # Tender Bm11 memory
    sho_g  = [55, 62, 66, 69, 74, 76]  # Open Gmaj9 horizon
    sho_a  = [57, 64, 69, 73, 74, 76]  # Warm Asus4 -> A resolve

    # -------------------------------------------------------------------------
    # SECTION A (beats 10..28, ~8.5s..23.5s):
    # Static clears -> THE COMPLETE 6-NOTE MELODY HEARD FOR THE FIRST TIME!
    # Solo tender Koto + single grounded Bass Koto + gentle Shakuhachi echo.
    # -------------------------------------------------------------------------
    # The 6 notes: D5 (74) -> A4 (69) -> B4 (71) -> E5 (76) -> F#5 (78) -> D5 (74)
    six_phrase_A = [
        (10.0, 74, 2.6, 0.72),  # Note 1: D5 (the lonely Loop 1 note...)
        (13.0, 69, 2.2, 0.68),  # Note 2: A4 (...now answered!)
        (15.5, 71, 2.2, 0.72),  # Note 3: B4
        (18.0, 76, 2.6, 0.78),  # Note 4: E5
        (21.0, 78, 2.8, 0.84),  # Note 5: F#5 (DAWN BREAKS!)
        (24.0, 74, 4.0, 0.80),  # Note 6: D5 (home.)
    ]
    for bt, mn, db, vel in six_phrase_A:
        mx.play(bank, KOTO, bt, mn, db, vel=vel, human_ms=10.0, pan_override=-0.12)
    # Warm gentle Bass Koto entering when F#5 blooms into sunrise!
    mx.add_mono(synth_jushichigen_bass(38, dur_sec=4.2, vel=0.64, seed=2101), mx.b2s(10.0), pan=-0.04, gain=0.46, reverb=0.38)
    mx.add_mono(synth_jushichigen_bass(43, dur_sec=3.6, vel=0.66, seed=2102), mx.b2s(18.0), pan=-0.04, gain=0.48, reverb=0.38)
    mx.add_mono(synth_jushichigen_bass(45, dur_sec=3.6, vel=0.68, seed=2103), mx.b2s(21.0), pan=-0.04, gain=0.50, reverb=0.38)
    mx.add_mono(synth_jushichigen_bass(38, dur_sec=4.8, vel=0.72, seed=2104), mx.b2s(24.0), pan=-0.04, gain=0.54, reverb=0.40)

    # Breathy tender Shakuhachi joining on notes 4-5-6 (E5 - F#5 - D5)
    mx.play(bank, SHAKU, 18.0, 76, 2.5, vel=0.62, human_ms=10.0)
    mx.play(bank, SHAKU, 21.0, 78, 2.8, vel=0.70, human_ms=10.0)
    mx.play(bank, SHAKU, 24.0, 74, 3.8, vel=0.74, human_ms=10.0)
    # Gentle Kagura-suzu & golden Sho dawn opening at beat 24
    mx.add_stereo(synth_sho_aitake(sho_d, dur_sec=9.0, attack=2.4, release=2.4, gain=0.12, brightness=0.62, seed=2105), mx.b2s(24.0), reverb=0.58)
    mx.add_stereo(synth_kagura_suzu(dur_sec=1.5, shakes=3, vel=0.52, seed=2106), mx.b2s(24.0), gain=0.18, reverb=0.58)

    # -------------------------------------------------------------------------
    # SECTION B (beats 28..64, ~23.5s..53.5s):
    # FULL WARM DAYLIGHT BLOOM!
    # Dual Koto arpeggios, soaring Ryuteki + loving singing Kokyu + Shakuhachi
    # carrying the complete 6-note theme twice with rich harmonic warmth!
    # -------------------------------------------------------------------------
    # 9 bars of 4 beats (beats 28..64): D -> Bm -> G -> A -> D -> Bm -> G -> A -> D
    dawn_prog = [
        (38, [50, 57, 62, 66, 69], sho_d),   # bar 0 (b28): D
        (47, [59, 62, 66, 69, 74], sho_bm),  # bar 1 (b32): Bm7
        (43, [55, 62, 66, 69, 74], sho_g),   # bar 2 (b36): Gmaj9
        (45, [57, 64, 69, 73, 76], sho_a),   # bar 3 (b40): A
        (38, [50, 57, 62, 66, 74], sho_d),   # bar 4 (b44): D (radiant peak!)
        (47, [59, 62, 66, 69, 74], sho_bm),  # bar 5 (b48): Bm7
        (43, [55, 62, 66, 69, 76], sho_g),   # bar 6 (b52): Gmaj9
        (45, [57, 64, 69, 74, 76], sho_a),   # bar 7 (b56): Asus4 -> A
        (38, [50, 57, 62, 66, 69], sho_d),   # bar 8 (b60): D (warm landing)
    ]

    for i, (root, k_notes, sho_ch) in enumerate(dawn_prog):
        b0 = 28.0 + i * 4.0
        t0 = mx.b2s(b0)
        warm_e = 0.82 if i < 4 else (0.98 if i < 8 else 0.78)

        # Warm 17-String Bass Koto
        mx.add_mono(synth_jushichigen_bass(root, dur_sec=3.0, vel=0.78 * warm_e, seed=2120 + i), t0, pan=-0.04, gain=0.58, reverb=0.32)
        if i < 8:
            mx.add_mono(synth_jushichigen_bass(root + 7, dur_sec=1.6, vel=0.56 * warm_e, seed=2140 + i), mx.b2s(b0 + 2.5), pan=-0.04, gain=0.44, reverb=0.32)

        # Shimmering Dual 13-String Koto sunlight arpeggio
        pat = [0, 1, 2, 4, 3, 2, 4, 1]
        for st, ki in enumerate(pat):
            if i == 8 and st >= 4:
                continue
            mx.play(bank, KOTO, b0 + st * 0.5, k_notes[ki], 1.35, vel=(0.56 if st % 2 == 0 else 0.44) * warm_e, human_ms=10.0)
        if i % 2 == 1:
            # Golden upward Koto2 glissando sweep
            for gi, kn in enumerate(k_notes):
                mx.play(bank, KOTO2, b0 + 2.8 + gi * 0.16, kn + 12, 1.5, vel=(0.38 + 0.04 * gi) * warm_e, human_ms=6.0)

        # Gentle warm heartbeat O-daiko & soft Kotsuzumi (human warmth returning!)
        if i < 8:
            if i % 2 == 0:
                mx.add_mono(synth_odaiko(freq_hz=66.0, vel=0.54 * warm_e, dur_sec=1.4, seed=2160 + i), t0, pan=0.0, gain=0.22, reverb=0.44)
            mx.add_mono(synth_kotsuzumi(212.0, bend_ratio=1.20, vel=0.54 * warm_e, seed=2180 + i), mx.b2s(b0 + 2.0), pan=0.24 if i % 2 == 0 else -0.24, gain=0.20, reverb=0.38)

        # Radiant Sho dawn pads every 2 bars
        if i % 2 == 0:
            mx.add_stereo(synth_sho_aitake(sho_ch, dur_sec=7.8, attack=1.8, release=2.2, gain=0.14 * warm_e, brightness=0.66, seed=2200 + i), t0, reverb=0.56)
        if i in (0, 4, 8):
            mx.add_stereo(synth_orin_bowl(freq_hz=587.33 if i != 4 else 880.00, dur_sec=6.8, vel=0.58), t0, gain=0.18, reverb=0.62)
            mx.add_stereo(synth_kagura_suzu(dur_sec=1.3, shakes=3, vel=0.48, seed=2220 + i), mx.b2s(b0 + 0.5), gain=0.16, reverb=0.56)

    # Full 6-Note Theme Statement #2 (beats 28..44) — Warm Ryuteki + singing Kokyu!
    theme_B1 = [
        (28.5, 74, 2.2, 0.80),  # D5
        (31.0, 69, 1.8, 0.76),  # A4
        (33.0, 71, 2.5, 0.80),  # B4
        (36.0, 76, 2.6, 0.86),  # E5
        (39.0, 78, 2.8, 0.90),  # F#5
        (42.0, 74, 2.2, 0.84),  # D5
    ]
    for idx, (bt, mn, db, vel) in enumerate(theme_B1):
        mx.add_mono(synth_ryuteki(float(mn), dur_sec=mx.d2s(bt, db), vel=vel, glide_from=-1.0, seed=2300 + idx), mx.b2s(bt), pan=0.18, gain=0.38, reverb=0.54, delay=0.18)
        mx.add_mono(synth_kokyu_bowed(float(mn - 12), dur_sec=mx.d2s(bt, db * 1.15), vel=vel * 0.85, glide_from=-1.0 if idx % 2 == 0 else 0.0, eerie=False, seed=2320 + idx), mx.b2s(bt), pan=-0.24, gain=0.32, reverb=0.56, delay=0.14)

    # Full 6-Note Theme Statement #3 — SOARING SUNRISE CLIMAX (beats 44..62) — High Ryuteki + Shakuhachi + Kokyu!
    theme_B2 = [
        (44.5, 86, 2.4, 0.88),  # D6 (octave lift into bright sky!)
        (47.2, 81, 1.8, 0.82),  # A5
        (49.2, 83, 2.6, 0.86),  # B5
        (52.2, 88, 2.6, 0.92),  # E6 (soaring!)
        (55.2, 90, 2.8, 0.94),  # F#6 (full morning sunlight!)
        (58.5, 86, 4.5, 0.88),  # D6 (warm luminous resolution!)
    ]
    for idx, (bt, mn, db, vel) in enumerate(theme_B2):
        mx.add_mono(synth_ryuteki(float(mn), dur_sec=mx.d2s(bt, db), vel=vel * 0.86, glide_from=-1.0, seed=2340 + idx), mx.b2s(bt), pan=0.20, gain=0.36, reverb=0.58, delay=0.20)
        mx.play(bank, SHAKU, bt, mn - 12, db, vel=vel * 0.88, human_ms=10.0)
        mx.add_mono(synth_kokyu_bowed(float(mn - 12), dur_sec=mx.d2s(bt, db * 1.1), vel=vel * 0.82, glide_from=-1.0 if idx == 0 else 0.0, eerie=False, seed=2360 + idx), mx.b2s(bt), pan=-0.26, gain=0.30, reverb=0.58, delay=0.16)

    # -------------------------------------------------------------------------
    # SECTION C (beats 64..81.6, ~53.5s..68.0s):
    # DAYLIGHT CODA — Solo Koto & Orin whisper all 6 notes one last time into sunlit peace!
    # -------------------------------------------------------------------------
    coda_six = [
        (64.5, 74, 2.4, 0.68),  # D5
        (67.0, 69, 2.0, 0.64),  # A4
        (69.0, 71, 2.0, 0.66),  # B4
        (71.0, 76, 2.2, 0.72),  # E5
        (73.2, 78, 2.4, 0.74),  # F#5
        (75.5, 74, 5.0, 0.72),  # D5 (final resting chord!)
    ]
    for bt, mn, db, vel in coda_six:
        mx.play(bank, KOTO, bt, mn, db, vel=vel, human_ms=12.0, pan_override=-0.10)
    # Final warm sunlit D Major open chord bloom on beat 75.5
    mx.play_chord(bank, KOTO2, 75.5, [62, 69, 74, 78, 86], 5.5, vel=0.58, strum_ms=42.0)
    mx.add_mono(synth_jushichigen_bass(38, dur_sec=6.5, vel=0.66, seed=2401), mx.b2s(75.5), pan=0.0, gain=0.48, reverb=0.50)
    mx.add_stereo(synth_orin_bowl(freq_hz=587.33, dur_sec=7.5, vel=0.55), mx.b2s(75.5), gain=0.20, reverb=0.70)
    mx.add_stereo(synth_sho_aitake(sho_d, dur_sec=8.0, attack=1.6, release=3.6, gain=0.10, brightness=0.68, seed=2402), mx.b2s(73.0), reverb=0.66)

    audio = mx.mixdown_oneshot(
        rt60=2.85, predelay_ms=22.0, reverb_brightness=0.62, reverb_return=0.76,
        delay_sec=0.42, delay_feedback=0.30, delay_lp_hz=3600.0, delay_return=0.32,
        chorus_rate=0.32, chorus_depth_ms=3.8, chorus_return=0.28,
        warmth=0.22, width=1.22, low_shelf_db=2.0, mid_dip_db=-1.2, high_shelf_db=1.0,
        target_rms_db=-14.6, fade_out_sec=3.2, seed=9121,
    )
    out = OUT_DIR / "21_tdh_answer_the_call.mp3"
    m = export_audio(audio, out, title="Answer the Call — Daylight", artist="The Last Noobian OST")
    return {
        "id": "21", "key": "loop_answer", "phase": "safe", "category": "FINAL · ANSWER THE CALL",
        "filename": out.name, "title": "Answer the Call — Daylight", "jp": "応答 · 夜明けの六音",
        "usage": "True Ending one-shot — starts in 121.5 MHz radio static, resolves into warm morning daylight as all 6 notes (D5-A4-B4-E5-F#5-D5) play complete for the first time",
        "trigger": "Loop_State == 'Answer' (non-looping ending cue)",
        "bpm": "72 → 56 BPM (Warm Ritardando)", "musical_key": "D Major / Yo Sunrise (All 6 Notes)",
        "style": "VHF 121.5 Radio Static Opening, Dual 13-String Koto, 17-String Bass Koto, Shakuhachi, Ryūteki, Singing Kokyū, Radiant D-Major Shō, Kagura-suzu, Orin & Morning Breeze",
        "loop": False, "duration_sec": m["duration_sec"],
        "duration_fmt": f"{int(m['duration_sec']//60)}:{int(m['duration_sec']%60):02d}",
        "size_mb": round(out.stat().st_size / 1048576, 2), "status": "ready",
    }


def main():
    t0 = time.perf_counter()
    bank = RolandBank()
    metas = []
    # Priority order from brief: 17 and 18 first, then 19, 20, 21!
    for label, fn in [
        ("Track 17: 04:44 Empty Road (Loop 1)", compose_17_empty_road),
        ("Track 18: Something Wrong (Loop 2, synced to 17)", compose_18_something_wrong),
        ("Track 19: The Rerun (Signal 121.5 Jingle)", compose_19_the_rerun),
        ("Track 20: The Toll Keeper (Tunnel Offer)", compose_20_toll_keeper),
        ("Track 21: Answer the Call (Daylight Ending)", compose_21_answer_the_call),
    ]:
        print(f"[TDHTimeLoop] Rendering {label}...")
        meta = fn(bank)
        metas.append(meta)
        print(f"  -> {meta['filename']} ({meta['duration_fmt']} / {meta['duration_sec']}s, {meta['size_mb']} MB)")

    (OUT_DIR / "_tdh_timeloop.json").write_text(json.dumps(metas, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"[TDHTimeLoop] Rendered all 5 Time Loop OST tracks in {time.perf_counter() - t0:.1f}s")


if __name__ == "__main__":
    main()
