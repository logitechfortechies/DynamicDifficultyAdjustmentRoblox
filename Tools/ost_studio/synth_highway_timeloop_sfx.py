"""
The Last Noobian — TOKYO DEATH HIGHWAY: TIME LOOP (東京死道 · 04:44)
Complete Gameplay & Story SFX Synthesizer (Files 08 through 26, including 16a–16f = 24 SFX).

Outputs crisp 44.1 kHz Stereo MP3s (192 kbps) into audio/sfx_highway/, matching 01–07.
Builds priority playable-version SFX first (08, 11, 13, 14), then all remaining loop SFX!

Shared 6-Note Convoy Distress Motif (matches Tracks 17, 18, 19, 20, 21):
  16a_radio_note.mp3 : D5  (MIDI 74, 587.33 Hz)
  16b_radio_note.mp3 : A4  (MIDI 69, 440.00 Hz)
  16c_radio_note.mp3 : B4  (MIDI 71, 493.88 Hz)
  16d_radio_note.mp3 : E5  (MIDI 76, 659.25 Hz)
  16e_radio_note.mp3 : F#5 (MIDI 78, 739.99 Hz)
  16f_radio_note.mp3 : D5+D6 (587.33 + 1174.66 Hz warm octave bloom)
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
OUT_DIR = ROOT / "audio" / "sfx_highway"
OUT_DIR.mkdir(parents=True, exist_ok=True)
sys.path.insert(0, str(THIS_DIR))

from engine import (
    SR,
    convolve_stereo_fft,
    export_audio,
    fft_lowpass_1d,
    make_hall_ir,
    midi_to_hz,
    synth_sub_boom,
)
from jp_instruments import synth_kagura_suzu, synth_koto_oshide, synth_orin_bowl


def norm_stereo(arr: np.ndarray, peak: float = 0.88) -> np.ndarray:
    if arr.ndim == 1:
        arr = np.stack([arr, arr], axis=1)
    arr = arr.astype(np.float32)
    arr -= np.mean(arr, axis=0, keepdims=True)
    pk = float(np.max(np.abs(arr))) + 1e-9
    return (arr * (peak / pk)).astype(np.float32)


def bandpass(x: np.ndarray, lo_hz: float, hi_hz: float, slope: float = 2.0) -> np.ndarray:
    return (fft_lowpass_1d(x, hi_hz, slope=slope) - fft_lowpass_1d(x, lo_hz, slope=slope)).astype(np.float32)


def periodic_colored_noise(n: int, lo_hz: float, hi_hz: float, tilt: float = 0.5, seed: int = 1) -> np.ndarray:
    """100% seamless periodic colored noise via FFT."""
    rng = np.random.default_rng(seed)
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    f_safe = np.maximum(freqs, 1.0)
    shape = (1.0 / (f_safe ** tilt)) * (1.0 / np.sqrt(1.0 + (f_safe / hi_hz) ** 4.0))
    shape *= 1.0 / np.sqrt(1.0 + (lo_hz / f_safe) ** 4.0)
    shape[0] = 0.0
    spec = shape * np.exp(1j * rng.uniform(0.0, 2.0 * np.pi, len(freqs)))
    sig = np.fft.irfft(spec, n=n).astype(np.float32)
    return sig / (float(np.std(sig)) + 1e-9)


def add_stereo_reverb(st: np.ndarray, rt60: float = 1.4, wet: float = 0.28, seed: int = 10) -> np.ndarray:
    ir = make_hall_ir(rt60=rt60, predelay_ms=14.0, brightness=0.48, seed=seed)
    rev = convolve_stereo_fft(st, ir)[: st.shape[0]]
    return (st + rev * wet).astype(np.float32)


def formant_radio_chatter(n: int, t: np.ndarray, seed: int = 88) -> np.ndarray:
    """Synthetic unintelligible distant VHF military radio speech cadence (no real words)."""
    rng = np.random.default_rng(seed)
    # Syllabic cadence envelope (~4.5 syllables/sec with natural pauses)
    syll = np.zeros(n, dtype=np.float64)
    pos = 0.08
    dur = n / SR
    while pos < dur - 0.12:
        if rng.random() < 0.78:
            slen = rng.uniform(0.07, 0.19)
            i0 = int(pos * SR)
            i1 = min(n, int((pos + slen) * SR))
            if i1 > i0:
                w = np.hanning(i1 - i0)
                syll[i0:i1] = np.maximum(syll[i0:i1], w * rng.uniform(0.55, 1.0))
            pos += slen + rng.uniform(0.02, 0.07)
        else:
            pos += rng.uniform(0.22, 0.55)

    # Glottal pitch contour around male Japanese radio operator baritone (~128–165 Hz)
    f0 = 142.0 + 18.0 * np.sin(2.0 * np.pi * 1.7 * t) + 9.0 * np.sin(2.0 * np.pi * 4.3 * t)
    ph = 2.0 * np.pi * np.cumsum(f0) / SR
    # Harmonic buzz filtered through shifting vocal formants (~650 Hz & ~1450 Hz)
    buzz = sum((1.0 / (h ** 0.75)) * np.sin(h * ph) for h in range(1, 14))
    buzz = buzz.astype(np.float32) * syll.astype(np.float32)
    vox = bandpass(buzz, 480.0, 2200.0, slope=2.5)
    # Add light crisp sibilant breath consonants
    sib = bandpass(rng.standard_normal(n).astype(np.float32), 1800.0, 3800.0) * (syll ** 2).astype(np.float32) * 0.16
    return np.tanh((vox * 1.4 + sib) * 1.6).astype(np.float32)


# =============================================================================
# PRIORITY PLAYABLE-VERSION SFX: 08, 11, 13, 14
# =============================================================================

def sfx_08_convoy_crash() -> np.ndarray:
    """
    08_convoy_crash (6.0 s) — MOST IMPORTANT SOUND OF THE MODE!
    0.00–1.55s: Armored convoy cab rumble + urgent muffled radio talk -> abruptly CUT OFF!
    1.55–2.55s: Screaming heavy tire skid & air-brake lockup!
    2.55–4.20s: Massive armored steel crash, tearing metal, shattering glass, spinning debris!
    4.20–6.00s: Sudden chilling dead 04:44 silence (tiny cooling tick into pure stillness).
    """
    dur = 6.0
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    rng = np.random.default_rng(808)
    out = np.zeros((n, 2), dtype=np.float32)

    # 1. Convoy cab diesel hum + urgent muffled radio chatter (0.00..1.55s), hard-cut at 1.55s!
    pre_m = (t < 1.55).astype(np.float32)
    pre_fade = np.clip(t / 0.08, 0.0, 1.0).astype(np.float32) * pre_m
    eng = (np.sin(2 * np.pi * 42.0 * t) + 0.6 * np.sin(2 * np.pi * 84.0 * t) + 0.3 * np.sin(2 * np.pi * 126.0 * t)).astype(np.float32)
    eng = fft_lowpass_1d(eng, 260.0) * 0.24 * np.clip((2.58 - t) / 0.05, 0.0, 1.0).astype(np.float32)
    vox = formant_radio_chatter(n, t, seed=8081) * pre_fade * 0.42
    rad_st = bandpass(rng.standard_normal(n).astype(np.float32), 650.0, 3600.0) * pre_fade * 0.14
    # Sharp radio cutoff squelch pop right at 1.55s!
    dt_cut = t - 1.55
    cut_pop = ((dt_cut >= 0) * np.exp(-np.maximum(0.0, dt_cut) * 85.0) * np.sin(2 * np.pi * 1650 * np.maximum(0.0, dt_cut))).astype(np.float32) * 0.45

    out[:, 0] += eng + vox * 0.88 + rad_st + cut_pop
    out[:, 1] += eng * 0.96 + vox * 0.52 + np.roll(rad_st, 17) + cut_pop * 0.85

    # 2. Screaming heavy tire skid & air-brake hiss (1.52..2.56s)
    sk_m = ((t >= 1.52) & (t < 2.58)).astype(np.float64)
    dt_sk = np.maximum(0.0, t - 1.52)
    sk_env = sk_m * np.clip(dt_sk / 0.10, 0.0, 1.0) * (0.85 + 0.15 * np.sin(2 * np.pi * 14.0 * dt_sk))
    # Dual high rubber-screech frequencies dipping slightly under weight transfer
    f_sk1 = 1140.0 + 180.0 * np.sin(2 * np.pi * 1.4 * dt_sk) - 160.0 * dt_sk
    f_sk2 = 1690.0 - 210.0 * dt_sk + 95.0 * np.cos(2 * np.pi * 3.1 * dt_sk)
    ph1 = 2 * np.pi * np.cumsum(f_sk1) / SR
    ph2 = 2 * np.pi * np.cumsum(f_sk2) / SR
    skid = (0.55 * np.sin(ph1) + 0.45 * np.sin(ph2) + 0.25 * np.sin(2 * ph1))
    skid_nz = bandpass(rng.standard_normal(n).astype(np.float32), 950.0, 4200.0) * 0.55
    skid_sig = np.tanh((skid.astype(np.float32) * 0.58 + skid_nz) * 1.6) * sk_env.astype(np.float32) * 0.52
    # Air brake hiss burst
    air_hiss = bandpass(rng.standard_normal(n).astype(np.float32), 2200.0, 8800.0) * sk_env.astype(np.float32) * 0.18
    out[:, 0] += skid_sig * 0.85 + air_hiss * 0.70
    out[:, 1] += np.roll(skid_sig, 24) * 1.05 + np.roll(air_hiss, 13) * 0.90

    # 3. CATACLYSMIC ARMORED STEEL CRASH (2.55..4.25s)!
    i_cr = int(2.55 * SR)
    sub_b = synth_sub_boom(dur_sec=1.65, f_start=115.0, f_end=26.0, gain=1.25)
    m_len = min(len(sub_b), n - i_cr)
    out[i_cr : i_cr + m_len, 0] += sub_b[:m_len]
    out[i_cr : i_cr + m_len, 1] += sub_b[:m_len]

    dt_cr = np.maximum(0.0, t - 2.55)
    cr_on = (t >= 2.55).astype(np.float32)
    # Heavy crunching steel impact + tearing guardrail scrape (two impact peaks: 2.55s primary, 2.92s rollover!)
    cr_env1 = cr_on * np.exp(-dt_cr * 3.8).astype(np.float32)
    dt_cr2 = np.maximum(0.0, t - 2.92)
    cr_env2 = (t >= 2.92).astype(np.float32) * np.exp(-dt_cr2 * 4.4).astype(np.float32) * 0.82
    cr_env = cr_env1 + cr_env2

    nz_l = rng.standard_normal(n).astype(np.float32)
    nz_r = rng.standard_normal(n).astype(np.float32)
    crunch_l = np.tanh((fft_lowpass_1d(nz_l, 2800.0) * 1.45 + bandpass(nz_l, 220.0, 950.0) * 1.2) * cr_env * 2.2) * 0.88
    crunch_r = np.tanh((fft_lowpass_1d(nz_r, 2800.0) * 1.45 + bandpass(nz_r, 240.0, 980.0) * 1.2) * cr_env * 2.2) * 0.88

    # Metallic twisted-steel resonance clang
    clang = np.zeros(n, dtype=np.float64)
    for f, d in [(195.0, 4.5), (342.0, 5.8), (588.0, 7.2), (912.0, 9.0), (1440.0, 11.5)]:
        clang += np.exp(-dt_cr * d) * np.sin(2 * np.pi * f * dt_cr) + 0.7 * np.exp(-dt_cr2 * d) * np.sin(2 * np.pi * (f * 1.07) * dt_cr2)
    clang = (clang * cr_on).astype(np.float32) * 0.28

    # Shattering safety glass cascade (2.58..3.85s)
    glass_l = np.zeros(n, dtype=np.float32)
    glass_r = np.zeros(n, dtype=np.float32)
    for g_idx in range(42):
        tg = 2.58 + (g_idx / 42.0) ** 1.45 * 1.15 + rng.uniform(-0.02, 0.03)
        ig = int(np.clip(tg * SR, 0, n - 400))
        glen = min(int(rng.uniform(0.035, 0.11) * SR), n - ig)
        gt = np.arange(glen, dtype=np.float64) / SR
        gf = rng.uniform(3200.0, 10800.0)
        sh = (np.sin(2 * np.pi * gf * gt) * 0.6 + np.sin(2 * np.pi * gf * 1.37 * gt) * 0.4) * np.exp(-gt * rng.uniform(32.0, 68.0))
        pan = rng.uniform(0.15, 0.85)
        amp = rng.uniform(0.08, 0.22) * (1.0 - 0.55 * (g_idx / 42.0))
        glass_l[ig : ig + glen] += (sh * amp * (1.0 - pan)).astype(np.float32)
        glass_r[ig : ig + glen] += (sh * amp * pan).astype(np.float32)

    # Loose heavy metal debris clatter bouncing across asphalt (3.35..4.15s)
    for bt, bf, bpan in [(3.38, 410.0, 0.25), (3.62, 520.0, 0.72), (3.88, 660.0, 0.35), (4.08, 790.0, 0.65)]:
        ib = int(bt * SR)
        blen = min(int(0.18 * SR), n - ib)
        bt_arr = np.arange(blen, dtype=np.float64) / SR
        hit = (np.sin(2 * np.pi * bf * bt_arr) + 0.5 * np.sin(2 * np.pi * bf * 2.13 * bt_arr)) * np.exp(-bt_arr * 26.0) * 0.16
        out[ib : ib + blen, 0] += (hit * (1.0 - bpan)).astype(np.float32)
        out[ib : ib + blen, 1] += (hit * bpan).astype(np.float32)

    out[:, 0] += crunch_l + clang + glass_l
    out[:, 1] += crunch_r + clang * 0.94 + glass_r

    # 4. SUDDEN CHILLING SILENCE (4.20..6.00s)!
    # Hard dramatic hush gate down to dead 04:44 stillness by 4.55s!
    sil_gate = np.ones(n, dtype=np.float32)
    i_s0 = int(4.12 * SR)
    i_s1 = int(4.58 * SR)
    sil_gate[i_s0:i_s1] = np.linspace(1.0, 0.0, i_s1 - i_s0, dtype=np.float32) ** 1.8
    sil_gate[i_s1:] = 0.0
    out *= sil_gate[:, None]

    # Single tiny hot-metal cooling tick at 5.05s inside the dead silence (spine-chilling detail!)
    itk = int(5.05 * SR)
    tk_len = int(0.06 * SR)
    tkt = np.arange(tk_len, dtype=np.float64) / SR
    tick = (np.sin(2 * np.pi * 2450 * tkt) * np.exp(-tkt * 110.0) * 0.045).astype(np.float32)
    out[itk : itk + tk_len, 0] += tick
    out[itk : itk + tk_len, 1] += tick * 0.7

    return norm_stereo(out, 0.92)


def sfx_11_empty_road_ambience_loop() -> np.ndarray:
    """
    11_empty_road_ambience_loop (60.0 s seamless loop) —
    Far engine idling, distant Japanese konbini shop door chime, a muffled radio behind a wall,
    and cold pre-dawn 04:44 highway breeze.
    """
    dur = 60.0
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    rng = np.random.default_rng(811)
    out = np.zeros((n, 2), dtype=np.float32)

    # 1. Cold empty 04:44 highway air (100% seamless periodic FFT noise)
    w_l = periodic_colored_noise(n, 70.0, 880.0, tilt=0.72, seed=8111)
    w_r = periodic_colored_noise(n, 70.0, 880.0, tilt=0.72, seed=8112)
    swell = (0.78 + 0.22 * np.sin(2 * np.pi * (3.0 / dur) * t)).astype(np.float32)
    out[:, 0] += w_l * swell * 0.14
    out[:, 1] += w_r * swell * 0.14

    # 2. Far diesel engine idling continuously on the left (periodic integer cycles!)
    f_eng = round(33.0 * dur) / dur
    eng = sum(a * np.sin(2 * np.pi * (f_eng * h) * t + h * 0.3) for h, a in [(1, 1.0), (2, 0.65), (3, 0.32), (4, 0.16)])
    eng_mod = 0.86 + 0.14 * np.sin(2 * np.pi * (round(16.5 * dur) / dur) * t)
    eng_sig = fft_lowpass_1d((eng * eng_mod).astype(np.float32), 230.0) * 0.14
    out[:, 0] += eng_sig * 0.85
    out[:, 1] += np.roll(eng_sig, 26) * 0.38

    # 3. Classic Japanese Konbini automatic sliding-door chime heard from across the empty road!
    # Plays gently at 14.0s and 44.0s (eerie because NOBODY is there — D5 - B4 - G4 - A4 - D5 soft bell)
    chime_notes = [(0.0, 74, 0.34), (0.34, 71, 0.34), (0.68, 67, 0.34), (1.02, 69, 0.36), (1.42, 74, 0.65)]
    for trig_s in (14.5, 44.5):
        for off, mn, cdur in chime_notes:
            ic = int((trig_s + off) * SR)
            clen = min(int((cdur + 0.45) * SR), n - ic)
            ct = np.arange(clen, dtype=np.float64) / SR
            cf = midi_to_hz(mn)
            tone = (np.sin(2 * np.pi * cf * ct) + 0.32 * np.sin(2 * np.pi * cf * 2.0 * ct) * np.exp(-ct * 6.0))
            cenv = (1.0 - np.exp(-ct / 0.008)) * np.exp(-ct * 4.2)
            # Muffled through glass door across the highway
            ch_sig = fft_lowpass_1d((tone * cenv).astype(np.float32), 2200.0) * 0.13
            out[ic : ic + clen, 0] += ch_sig * 0.34
            out[ic : ic + clen, 1] += ch_sig * 0.88

    # 4. Radio playing faintly behind a concrete wall (right-center, heavily muffled bandpass 340..1050 Hz)
    wall_rad = formant_radio_chatter(n, t, seed=8114)
    wall_st = periodic_colored_noise(n, 380.0, 1200.0, tilt=0.4, seed=8115) * 0.25
    # Slow wall-muffled swell (periodic over 60s)
    r_env = (0.45 + 0.55 * (0.5 + 0.5 * np.sin(2 * np.pi * (2.0 / dur) * t + 0.9))).astype(np.float32)
    wall_sig = bandpass((wall_rad * 0.72 + wall_st), 340.0, 1050.0, slope=2.5) * r_env * 0.16
    out[:, 0] += wall_sig * 0.42
    out[:, 1] += wall_sig * 0.84

    # Light open-road stereo reverb, keeping exact 60.0s seamless wrap!
    ir = make_hall_ir(rt60=1.6, predelay_ms=18.0, brightness=0.42, seed=811)
    rev = convolve_stereo_fft(out, ir)
    mix = out.copy()
    mix += rev[:n] * 0.24
    if rev.shape[0] > n:
        tail = rev[n : min(rev.shape[0], 2 * n)]
        mix[: tail.shape[0]] += tail * 0.24

    return norm_stereo(mix, 0.70)


def sfx_13_part_bolt_on() -> np.ndarray:
    """
    13_part_bolt_on (1.5 s) — Part seats cleanly into chassis + TWO crisp turns of a ratchet wrench!
    """
    dur = 1.5
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    rng = np.random.default_rng(813)
    mono = np.zeros(n, dtype=np.float32)

    # 1. Heavy steel part seating into mount (0.00..0.32s)
    clunk = (
        0.9 * np.sin(2 * np.pi * 165 * t) * np.exp(-t * 24.0)
        + 0.65 * np.sin(2 * np.pi * 430 * t) * np.exp(-t * 36.0)
        + 0.45 * np.sin(2 * np.pi * 1120 * t) * np.exp(-t * 52.0)
    )
    thud = fft_lowpass_1d(rng.standard_normal(n).astype(np.float32), 1800.0) * np.exp(-t * 48.0).astype(np.float32)
    mono += (clunk.astype(np.float32) * 0.78 + thud * 0.45)

    # 2. TWO decisive socket ratchet wrench turns!
    # Turn 1 (0.36..0.78s): 6 crisp ratchet teeth clicks + steel tension torque
    # Turn 2 (0.86..1.34s): 5 tighter ratchet clicks + final solid locked torque clack!
    turns = [
        (0.38, [0.00, 0.055, 0.115, 0.18, 0.25, 0.33], 1.00),
        (0.88, [0.00, 0.065, 0.135, 0.215, 0.30],      1.14),
    ]
    for base_t, offsets, pscale in turns:
        for k, off in enumerate(offsets):
            it = int((base_t + off) * SR)
            clen = min(int(0.055 * SR), n - it)
            ct = np.arange(clen, dtype=np.float64) / SR
            is_last = (k == len(offsets) - 1)
            f1 = (2450.0 if not is_last else 1680.0) * pscale
            f2 = (4900.0 if not is_last else 3350.0) * pscale
            clk = (
                np.sin(2 * np.pi * f1 * ct) * np.exp(-ct * 115.0)
                + 0.7 * np.sin(2 * np.pi * f2 * ct) * np.exp(-ct * 160.0)
                + 0.55 * bandpass(rng.standard_normal(clen).astype(np.float32), 1800.0, 8200.0) * np.exp(-ct * 140.0)
            )
            amp = 0.88 if is_last else 0.54
            mono[it : it + clen] += (clk * amp).astype(np.float32)

        # Subtle metallic bolt-thread friction creak during the tightening pull
        it_q = int((base_t + 0.04) * SR)
        qlen = min(int(0.28 * SR), n - it_q)
        qt = np.arange(qlen, dtype=np.float64) / SR
        creak = np.sin(2 * np.pi * (860.0 * pscale + 220.0 * qt) * qt) * np.sin(np.pi * qt / 0.28) * 0.12
        mono[it_q : it_q + qlen] += creak.astype(np.float32)

    st = np.stack([mono, np.roll(mono, 11) * 0.96], axis=1)
    return norm_stereo(np.tanh(st * 1.2), 0.88)


def sfx_14_engine_fails_then_starts() -> np.ndarray:
    """
    14_engine_fails_then_starts (5.0 s) — Truck finished!
    0.00–0.22s: Key turn & heavy ignition relay clack.
    0.22–1.85s: First cranking attempt (struggling starter motor chug-chug-chug...) -> FAILS with cough!
    2.05–3.10s: Second cranking attempt -> compression catches!
    3.10–5.00s: Armored V8 diesel ROARS to life & settles into steady rumble!
    """
    dur = 5.0
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    rng = np.random.default_rng(814)
    mono = np.zeros(n, dtype=np.float32)

    # Key turn click at 0.05s & 2.02s
    for tk in (0.05, 2.02):
        ik = int(tk * SR)
        klen = int(0.06 * SR)
        kt = np.arange(klen, dtype=np.float64) / SR
        clk = (np.sin(2 * np.pi * 1950 * kt) * np.exp(-kt * 130.0) + 0.6 * np.sin(2 * np.pi * 480 * kt) * np.exp(-kt * 90.0)) * 0.55
        mono[ik : ik + klen] += clk.astype(np.float32)

    # Attempt 1: struggling starter crank (0.22..1.52s) + dying cough (1.52..1.85s)
    m1 = ((t >= 0.22) & (t < 1.55)).astype(np.float64)
    dt1 = np.maximum(0.0, t - 0.22)
    # Slowing starter cadence (~4.4 Hz -> 3.0 Hz)
    cad1 = 4.4 - 1.1 * dt1
    ph_c1 = 2 * np.pi * np.cumsum(cad1 * m1) / SR
    chug1 = (0.35 + 0.65 * (0.5 + 0.5 * np.sin(ph_c1)) ** 2) * m1
    # Electric starter gear whine (~310 Hz modulated by compression load)
    f_wh1 = 295.0 - 45.0 * dt1 + 38.0 * np.sin(ph_c1)
    ph_w1 = 2 * np.pi * np.cumsum(f_wh1) / SR
    starter1 = (0.45 * np.sin(ph_w1) + 0.28 * np.sin(2 * ph_w1) + 0.16 * np.sin(3 * ph_w1)) * chug1
    comp1 = (np.sin(2 * np.pi * 44.0 * dt1) + 0.6 * np.sin(2 * np.pi * 88.0 * dt1)) * chug1 * 0.72
    # Dying sputter cough at 1.52..1.85s
    m_cf = ((t >= 1.50) & (t < 1.88)).astype(np.float64)
    dt_cf = np.maximum(0.0, t - 1.50)
    cough = m_cf * np.exp(-dt_cf * 7.5) * np.sin(2 * np.pi * (52.0 - 30.0 * dt_cf) * dt_cf) * 0.55
    mono += fft_lowpass_1d((starter1 * 0.52 + comp1 + cough).astype(np.float32), 1800.0)

    # Attempt 2: stronger starter crank (2.10..3.12s) catching fire!
    m2 = ((t >= 2.10) & (t < 3.16)).astype(np.float64)
    dt2 = np.maximum(0.0, t - 2.10)
    cad2 = 4.6 + 2.8 * dt2  # speeds up as cylinders ignite!
    ph_c2 = 2 * np.pi * np.cumsum(cad2 * m2) / SR
    chug2 = (0.35 + 0.65 * (0.5 + 0.5 * np.sin(ph_c2)) ** 2) * m2
    f_wh2 = 310.0 + 75.0 * dt2 + 34.0 * np.sin(ph_c2)
    ph_w2 = 2 * np.pi * np.cumsum(f_wh2) / SR
    starter2 = (0.45 * np.sin(ph_w2) + 0.25 * np.sin(2 * ph_w2)) * chug2 * np.clip((3.16 - t) / 0.18, 0.0, 1.0)
    comp2 = (np.sin(2 * np.pi * (48.0 + 22.0 * dt2) * dt2) + 0.65 * np.sin(2 * np.pi * (96.0 + 44.0 * dt2) * dt2)) * chug2 * 0.85
    mono += fft_lowpass_1d((starter2 * 0.48 + comp2).astype(np.float32), 2100.0)

    # ROAR TO LIFE (3.08..5.00s): V8 Diesel flare-up settling into deep idle!
    m3 = (t >= 3.06).astype(np.float64)
    dt3 = np.maximum(0.0, t - 3.06)
    # RPM flare: spikes up to 62 Hz firing (~1800 RPM rev) then settles smoothly to 36 Hz idle!
    f_v8 = 36.0 + 32.0 * np.exp(-dt3 * 2.4) * (1.0 - np.exp(-dt3 / 0.08))
    ph_v8 = 2 * np.pi * np.cumsum(f_v8 * m3) / SR
    v8 = sum(a * np.sin(h * ph_v8 + h * 0.35) for h, a in [(1, 1.0), (2, 0.78), (3, 0.52), (4, 0.36), (5, 0.24), (6, 0.14)])
    nz_ex = bandpass(rng.standard_normal(n).astype(np.float32), 60.0, 950.0)
    roar_env = m3 * np.clip(dt3 / 0.12, 0.0, 1.0) * (0.68 + 0.52 * np.exp(-dt3 * 1.9)) * np.clip((dur - t) / 0.38, 0.0, 1.0)
    v8_sig = np.tanh((v8.astype(np.float32) * 0.48 + nz_ex * 0.36) * 1.7) * roar_env.astype(np.float32)
    v8_sig = fft_lowpass_1d(v8_sig, 1150.0)
    # Subtle turbocharger spool whistle on flare-up
    turbo = np.sin(2 * np.pi * (1450.0 + 620.0 * np.exp(-dt3 * 2.2)) * dt3) * m3 * np.exp(-dt3 * 2.8) * np.clip(dt3 / 0.15, 0.0, 1.0) * 0.055
    mono += v8_sig + turbo.astype(np.float32)

    st = np.stack([mono, np.roll(mono, 18) * 0.96], axis=1)
    return norm_stereo(st, 0.90)


# =============================================================================
# REMAINING TIME LOOP SFX: 09, 10, 12, 15, 16a–16f, 17–26
# =============================================================================

def sfx_09_ears_ringing() -> np.ndarray:
    """09_ears_ringing (5.0 s) — Waking up after crash: sharp tinnitus fading into cold highway wind."""
    dur = 5.0
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    rng = np.random.default_rng(809)

    # Post-impact tinnitus tone (3420 Hz + faint 6840 Hz) with subtle muffled heartbeat throb
    hb = 0.88 + 0.12 * np.exp(-((t % 0.92) / 0.12) ** 2)
    ring_env = np.clip(t / 0.12, 0.0, 1.0) * np.exp(-np.maximum(0.0, t - 0.6) * 0.72) * hb
    ring_l = (np.sin(2 * np.pi * 3420.0 * t) + 0.16 * np.sin(2 * np.pi * 6840.0 * t + 0.4)) * ring_env * 0.34
    ring_r = (np.sin(2 * np.pi * 3422.5 * t + 0.9) + 0.16 * np.sin(2 * np.pi * 6844.0 * t)) * ring_env * 0.34

    # Cold waking wind swelling in smoothly from 1.2s..5.0s
    w_env = np.clip((t - 0.9) / 2.2, 0.0, 1.0) * np.clip((dur - t) / 0.65, 0.0, 1.0)
    wl = bandpass(rng.standard_normal(n).astype(np.float32), 110.0, 1150.0) * w_env.astype(np.float32) * 0.42
    wr = bandpass(rng.standard_normal(n).astype(np.float32), 110.0, 1150.0) * w_env.astype(np.float32) * 0.42
    # Deep muffled heartbeat sub thumps at 0.3s, 1.25s, 2.2s
    sub = np.zeros(n, dtype=np.float32)
    for ht in (0.28, 1.22, 2.18):
        ih = int(ht * SR)
        hlen = min(int(0.28 * SR), n - ih)
        ht_a = np.arange(hlen, dtype=np.float64) / SR
        sub[ih : ih + hlen] += (np.sin(2 * np.pi * 52.0 * ht_a) * np.exp(-ht_a * 14.0) * 0.28).astype(np.float32)

    out = np.stack([ring_l.astype(np.float32) + wl + sub, ring_r.astype(np.float32) + wr + sub], axis=1)
    return norm_stereo(out, 0.80)


def sfx_10_wreck_ambience_loop() -> np.ndarray:
    """10_wreck_ambience_loop (30.0 s seamless loop) — Cold wind, metal creaking, loose door banging softly."""
    dur = 30.0
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    rng = np.random.default_rng(810)
    out = np.zeros((n, 2), dtype=np.float32)

    # Whistling wind through wrecked cab (seamless periodic)
    wl = periodic_colored_noise(n, 85.0, 1300.0, tilt=0.68, seed=8101)
    wr = periodic_colored_noise(n, 85.0, 1300.0, tilt=0.68, seed=8102)
    gust = (0.65 + 0.35 * np.sin(2 * np.pi * (2.0 / dur) * t) * np.cos(2 * np.pi * (3.0 / dur) * t)).astype(np.float32)
    out[:, 0] += wl * gust * 0.22
    out[:, 1] += wr * gust * 0.22

    # Groaning twisted steel chassis creaks (4 slow eerie metallic stress groans)
    for ct0, f_base, pan in [(3.4, 240.0, 0.25), (11.8, 310.0, 0.78), (19.5, 195.0, 0.30), (26.2, 275.0, 0.72)]:
        ic = int(ct0 * SR)
        clen = min(int(1.65 * SR), n - ic)
        ct = np.arange(clen, dtype=np.float64) / SR
        # Stick-slip metallic friction modulation
        fm = f_base + 55.0 * np.sin(2 * np.pi * 1.1 * ct) + 18.0 * np.sin(2 * np.pi * 24.0 * ct)
        ph = 2 * np.pi * np.cumsum(fm) / SR
        creak = (np.sin(ph) + 0.55 * np.sin(2.14 * ph) + 0.30 * np.sin(3.62 * ph)) * np.sin(np.pi * ct / 1.65) ** 1.4
        creak = bandpass(creak.astype(np.float32), 180.0, 1900.0) * 0.22
        out[ic : ic + clen, 0] += creak * (1.0 - pan)
        out[ic : ic + clen, 1] += creak * pan

    # Loose bent cab door swinging & bumping gently in gusts (at 7.5s, 8.9s, 22.0s, 23.3s)
    for dt0, amp in [(7.5, 0.42), (8.85, 0.28), (22.0, 0.46), (23.25, 0.30)]:
        id0 = int(dt0 * SR)
        dlen = min(int(0.35 * SR), n - id0)
        dt_a = np.arange(dlen, dtype=np.float64) / SR
        # Hinge squeak -> dull steel latch knock
        sq = np.sin(2 * np.pi * (680.0 + 180.0 * dt_a) * dt_a) * np.exp(-dt_a * 12.0) * 0.14
        kn_t = np.maximum(0.0, dt_a - 0.12)
        kn = (dt_a >= 0.12) * (np.sin(2 * np.pi * 135.0 * kn_t) + 0.5 * np.sin(2 * np.pi * 360.0 * kn_t)) * np.exp(-kn_t * 28.0) * 0.55
        hit = (sq + kn).astype(np.float32) * amp
        out[id0 : id0 + dlen, 0] += hit * 0.32
        out[id0 : id0 + dlen, 1] += hit * 0.86

    # Periodic subtle cooling metal ticks
    for tt in (1.8, 5.9, 10.2, 14.7, 17.9, 24.8, 28.5):
        it = int(tt * SR)
        tl = min(int(0.05 * SR), n - it)
        tta = np.arange(tl, dtype=np.float64) / SR
        tk = (np.sin(2 * np.pi * rng.uniform(2100.0, 3200.0) * tta) * np.exp(-tta * 115.0) * 0.08).astype(np.float32)
        out[it : it + tl, 0] += tk * 0.6
        out[it : it + tl, 1] += tk * 0.6

    return norm_stereo(out, 0.72)


def sfx_12_part_pickup() -> np.ndarray:
    """12_part_pickup (1.0 s) — Hoisting a heavy armored Humvee component off concrete."""
    dur = 1.0
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    rng = np.random.default_rng(812)

    # Gritty glove grip + asphalt scrape (0.00..0.28s)
    scrape = bandpass(rng.standard_normal(n).astype(np.float32), 450.0, 3600.0) * (np.clip(t / 0.04, 0.0, 1.0) * np.exp(-t * 9.0)).astype(np.float32) * 0.42
    # Heavy low lift heft & steel component clink (0.14s & 0.42s)
    thump = np.sin(2 * np.pi * (115.0 - 40.0 * np.clip(t, 0, 0.3)) * t) * np.exp(-t * 14.0) * 0.62
    dt2 = np.maximum(0.0, t - 0.20)
    clink1 = (t >= 0.20) * (np.sin(2 * np.pi * 540 * dt2) * np.exp(-dt2 * 24.0) + 0.55 * np.sin(2 * np.pi * 1290 * dt2) * np.exp(-dt2 * 38.0)) * 0.52
    dt3 = np.maximum(0.0, t - 0.46)
    clink2 = (t >= 0.46) * (np.sin(2 * np.pi * 780 * dt3) * np.exp(-dt3 * 30.0) + 0.4 * np.sin(2 * np.pi * 1640 * dt3) * np.exp(-dt3 * 45.0)) * 0.26

    mono = scrape + (thump + clink1 + clink2).astype(np.float32)
    fade = int(0.10 * SR)
    mono[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)
    return norm_stereo(np.stack([mono, np.roll(mono, 9)], axis=1), 0.86)


def sfx_15_wreck_radio_loop() -> np.ndarray:
    """15_wreck_radio_loop (10.0 s seamless loop) — Static with a voice too far away to understand."""
    dur = 10.0
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    rng = np.random.default_rng(815)

    # Seamless periodic VHF radio static + subtle 121.5 carrier hum
    st_l = periodic_colored_noise(n, 520.0, 4200.0, tilt=0.25, seed=8151) * 0.24
    st_r = periodic_colored_noise(n, 520.0, 4200.0, tilt=0.25, seed=8152) * 0.24
    # Distant ghostly speech-cadence voice fading in and out under static (seamlessly enveloped!)
    vox = formant_radio_chatter(n, t, seed=8153)
    v_env = (np.sin(np.pi * t / dur) ** 0.7 * (0.45 + 0.55 * np.sin(2 * np.pi * (2.0 / dur) * t + 0.4) ** 2)).astype(np.float32)
    # Heavily distant radio bandpass (600..1700 Hz)
    vox_far = bandpass(vox, 600.0, 1700.0, slope=3.0) * v_env * 0.56
    # Faint carrier tone on D5 (587.33 Hz quantized to integer cycles over 10s!)
    f_car = round(587.33 * dur) / dur
    car = (np.sin(2 * np.pi * f_car * t) * 0.032 * (0.6 + 0.4 * np.sin(2 * np.pi * (1.0 / dur) * t))).astype(np.float32)
    # Periodic static bursts
    crackle = ((rng.uniform(0, 1, n) > 0.996).astype(np.float32) * rng.standard_normal(n).astype(np.float32))
    crackle = bandpass(crackle, 900.0, 5200.0) * 0.22

    out = np.stack([st_l + vox_far + car + crackle, st_r + np.roll(vox_far, 14) * 0.92 + car + np.roll(crackle, 9)], axis=1)
    return norm_stereo(out, 0.74)


def make_radio_note_sfx(midi_note: float, is_final: bool = False, seed: int = 816) -> np.ndarray:
    """
    16a–16f_radio_note (2.0 s each) — One of the six notes of the Convoy Distress Melody!
    Opens with a delicate analog radio relay click -> pure resonant Koto + Orin harmonic bloom!
    """
    dur = 2.0
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    rng = np.random.default_rng(seed)
    out = np.zeros((n, 2), dtype=np.float32)

    # Tiny crisp radio squelch relay click at t=0.02s
    dt_c = np.maximum(0.0, t - 0.015)
    click = ((t >= 0.015) * np.exp(-dt_c * 95.0) * np.sin(2 * np.pi * 1600 * dt_c) * 0.16).astype(np.float32)
    # Faint clearing static puff (0.00..0.22s)
    puff = bandpass(rng.standard_normal(n).astype(np.float32), 900.0, 4400.0) * (np.exp(-t * 14.0) * 0.10).astype(np.float32)
    out[:, 0] += click + puff
    out[:, 1] += click * 0.9 + np.roll(puff, 10)

    # Pure Koto pluck + singing Orin harmonic resonance at t=0.06s!
    i0 = int(0.06 * SR)
    f0 = midi_to_hz(midi_note)
    koto = synth_koto_oshide(midi_note, bend_semitones=0.0, dur_sec=1.90, vel=0.92)
    orin = synth_orin_bowl(freq_hz=f0, dur_sec=1.92, vel=0.72)

    lk = min(len(koto), n - i0)
    out[i0 : i0 + lk, 0] += koto[:lk] * 0.78
    out[i0 : i0 + lk, 1] += koto[:lk] * 0.74
    lo = min(orin.shape[0], n - i0)
    out[i0 : i0 + lo] += orin[:lo] * 0.56

    if is_final:
        # 16f (6th & final part): warm octave D6 + sunlit major-3rd F#6 halo shimmer!
        orin_hi = synth_orin_bowl(freq_hz=f0 * 2.0, dur_sec=1.88, vel=0.58)
        koto_hi = synth_koto_oshide(midi_note + 12.0, bend_semitones=0.0, dur_sec=1.82, vel=0.66)
        i1 = int(0.11 * SR)
        l1 = min(len(koto_hi), n - i1)
        out[i1 : i1 + l1, 0] += koto_hi[:l1] * 0.42
        out[i1 : i1 + l1, 1] += koto_hi[:l1] * 0.48
        l2 = min(orin_hi.shape[0], n - i1)
        out[i1 : i1 + l2] += orin_hi[:l2] * 0.42

    out = add_stereo_reverb(out, rt60=1.6, wet=0.36, seed=seed)
    fade = int(0.18 * SR)
    out[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)[:, None]
    return norm_stereo(out, 0.86)


def sfx_17_tunnel_enter() -> np.ndarray:
    """17_tunnel_enter (4.0 s) — Lights buzz out, engine echo encloses, barometric pressure on ears."""
    dur = 4.0
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    rng = np.random.default_rng(817)
    out = np.zeros((n, 2), dtype=np.float32)

    # 1. Overhead sodium tunnel lamps buzzing (50Hz + 100Hz + 150Hz) & snapping off at 0.75s, 1.45s, 2.25s!
    buzz = (0.5 * np.sin(2 * np.pi * 50 * t) + 0.35 * np.sin(2 * np.pi * 100 * t) + 0.25 * np.sin(2 * np.pi * 150 * t) + 0.15 * np.sin(2 * np.pi * 300 * t)).astype(np.float32)
    b_env = np.where(t < 0.75, 1.0, np.where(t < 1.45, 0.65, np.where(t < 2.25, 0.32, 0.0))).astype(np.float32)
    out[:, 0] += buzz * b_env * 0.20
    out[:, 1] += buzz * b_env * 0.18
    for pt, ppan in [(0.75, 0.25), (1.45, 0.75), (2.25, 0.50)]:
        ip = int(pt * SR)
        pl = min(int(0.09 * SR), n - ip)
        pt_a = np.arange(pl, dtype=np.float64) / SR
        pop = (np.sin(2 * np.pi * 920 * pt_a) * np.exp(-pt_a * 75.0) + bandpass(rng.standard_normal(pl).astype(np.float32), 1400.0, 5600.0) * np.exp(-pt_a * 95.0)) * 0.52
        out[ip : ip + pl, 0] += (pop * (1.0 - ppan)).astype(np.float32)
        out[ip : ip + pl, 1] += (pop * ppan).astype(np.float32)

    # 2. Sudden concrete tunnel acoustic enclosure & hollow resonant engine-echo swell
    nz = rng.standard_normal(n).astype(np.float32)
    echo_rumble = bandpass(nz, 65.0, 340.0, slope=2.5) * (np.clip(t / 0.85, 0.0, 1.0) * np.clip((dur - t) / 0.8, 0.0, 1.0)).astype(np.float32) * 0.52
    # Resonant tunnel tube mode (~118 Hz & ~236 Hz)
    tube = (np.sin(2 * np.pi * 118.0 * t) * 0.22 + np.sin(2 * np.pi * 236.0 * t) * 0.10) * np.sin(np.pi * t / dur) ** 1.3
    # 3. Ear-pressure sub drop (52 Hz -> 31 Hz whoosh)
    f_pr = 52.0 - 21.0 * np.clip((t - 0.8) / 2.6, 0.0, 1.0)
    ph_pr = 2 * np.pi * np.cumsum(f_pr) / SR
    press = np.sin(ph_pr) * np.clip((t - 0.6) / 1.0, 0.0, 1.0) * np.clip((dur - t) / 0.9, 0.0, 1.0) * 0.45

    out[:, 0] += echo_rumble + tube.astype(np.float32) + press.astype(np.float32)
    out[:, 1] += np.roll(echo_rumble, 44) + tube.astype(np.float32) * 0.95 + press.astype(np.float32)
    out = add_stereo_reverb(out, rt60=2.2, wet=0.42, seed=817)
    fade = int(0.35 * SR)
    out[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)[:, None]
    return norm_stereo(out, 0.86)


def sfx_18_tape_rewind() -> np.ndarray:
    """18_tape_rewind (3.0 s) — VHS/cassette mechanical snap -> accelerating backwards tape chatter -> stop clunk."""
    dur = 3.0
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    rng = np.random.default_rng(818)
    mono = np.zeros(n, dtype=np.float32)

    # 1. Cassette deck rewind clutch engage click (0.04s)
    ic0 = int(0.04 * SR)
    cl0 = int(0.08 * SR)
    ct0 = np.arange(cl0, dtype=np.float64) / SR
    mono[ic0 : ic0 + cl0] += ((np.sin(2 * np.pi * 1320 * ct0) * np.exp(-ct0 * 95.0) + np.sin(2 * np.pi * 340 * ct0) * np.exp(-ct0 * 65.0)) * 0.65).astype(np.float32)

    # 2. Accelerating high-speed backwards tape chatter & motor whine (0.14..2.65s)!
    rm = ((t >= 0.14) & (t < 2.68)).astype(np.float64)
    dt = np.maximum(0.0, t - 0.14)
    # Speed ramps rapidly up (1x -> 9x) then brakes hard at 2.45..2.68s!
    spd = np.where(dt < 2.25, 1.0 + 7.5 * (dt / 2.25) ** 1.4, np.maximum(0.4, 8.5 * (1.0 - (dt - 2.25) / 0.30)))
    # Fast warbling backwards chipmunk/magnetic tape chirp!
    chirp_f = (420.0 + 260.0 * np.sin(2 * np.pi * (8.0 * spd) * dt) + 190.0 * np.cos(2 * np.pi * (19.0 * spd) * dt)) * (0.45 + 0.55 * spd / 4.0)
    ph = 2 * np.pi * np.cumsum(np.clip(chirp_f, 180.0, 6200.0) * rm) / SR
    # Mechanical tape reel motor hum
    m_f = 180.0 + 420.0 * (spd / 8.5)
    ph_m = 2 * np.pi * np.cumsum(m_f * rm) / SR
    motor = (0.38 * np.sin(ph_m) + 0.22 * np.sin(2 * ph_m)) * rm
    # Scrubbing oxide hiss
    scrub = bandpass(rng.standard_normal(n).astype(np.float32), 1400.0, 7600.0) * (rm * (0.25 + 0.45 * spd / 8.5)).astype(np.float32)
    chirp = bandpass((np.sin(ph) + 0.5 * np.sin(1.8 * ph)).astype(np.float32), 800.0, 5400.0) * (rm * (0.35 + 0.45 * np.sin(2 * np.pi * 12.0 * dt) ** 2)).astype(np.float32)
    mono += (chirp * 0.52 + motor.astype(np.float32) * 0.34 + scrub * 0.42)

    # 3. Hard mechanical deck STOP clunk at 2.68s (ready to smash into 08_convoy_crash!)
    ic1 = int(2.68 * SR)
    cl1 = min(int(0.24 * SR), n - ic1)
    ct1 = np.arange(cl1, dtype=np.float64) / SR
    stop_clunk = (
        0.95 * np.sin(2 * np.pi * 210 * ct1) * np.exp(-ct1 * 42.0)
        + 0.72 * np.sin(2 * np.pi * 980 * ct1) * np.exp(-ct1 * 88.0)
        + 0.55 * bandpass(rng.standard_normal(cl1).astype(np.float32), 800.0, 4800.0) * np.exp(-ct1 * 90.0)
    )
    mono[ic1 : ic1 + cl1] += stop_clunk.astype(np.float32) * 0.85

    return norm_stereo(np.stack([mono, np.roll(mono, 8) * 0.96], axis=1), 0.88)


def sfx_19_signal_on() -> np.ndarray:
    """19_signal_on (1.5 s) — Old CRT TV switches on: mechanical switch clack, degauss thump, tube whine & snow."""
    dur = 1.5
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    rng = np.random.default_rng(819)

    # Chunky plastic/spring power switch click (0.02s)
    dt0 = np.maximum(0.0, t - 0.02)
    sw = ((t >= 0.02) * (np.sin(2 * np.pi * 1750 * dt0) * np.exp(-dt0 * 140.0) + 0.7 * np.sin(2 * np.pi * 520 * dt0) * np.exp(-dt0 * 95.0))).astype(np.float32) * 0.72
    # Classic CRT degaussing coil thump (0.08..0.65s, 60 Hz damped buzz bloom!)
    dt1 = np.maximum(0.0, t - 0.08)
    deg = ((t >= 0.08) * (np.sin(2 * np.pi * 55 * dt1) + 0.55 * np.sin(2 * np.pi * 110 * dt1) + 0.3 * np.sin(2 * np.pi * 165 * dt1)) * np.exp(-dt1 * 5.8)).astype(np.float32) * 0.65
    # Rising CRT flyback glass-tube static bloom & high ring (~7.8 kHz audible patina)
    dt2 = np.maximum(0.0, t - 0.14)
    whine = ((t >= 0.14) * np.sin(2 * np.pi * (6200.0 + 1800.0 * (1.0 - np.exp(-dt2 * 5.0))) * dt2) * np.clip(dt2 / 0.25, 0.0, 1.0) * np.clip((dur - t) / 0.45, 0.0, 1.0)).astype(np.float32) * 0.14
    snow = bandpass(rng.standard_normal(n).astype(np.float32), 1100.0, 7200.0) * ((t >= 0.18) * np.clip((t - 0.18) / 0.12, 0.0, 1.0) * np.exp(-np.maximum(0.0, t - 0.40) * 2.8)).astype(np.float32) * 0.42

    mono = sw + deg + whine + snow
    return norm_stereo(np.stack([mono, np.roll(mono, 11) * 0.96], axis=1), 0.88)


def sfx_20_kagura_bell() -> np.ndarray:
    """20_kagura_bell (2.0 s) — Sacred Shinto Kagura-suzu flourish before Kagura speaks."""
    n = int(round(2.0 * SR))
    out = np.zeros((n, 2), dtype=np.float32)
    suzu = synth_kagura_suzu(dur_sec=1.55, shakes=4, vel=0.90, seed=820)
    orin = synth_orin_bowl(freq_hz=880.0, dur_sec=1.90, vel=0.58)
    out[: min(len(suzu), n)] += suzu[:n] * 1.45
    i1 = int(0.06 * SR)
    out[i1 : i1 + min(len(orin), n - i1)] += orin[: n - i1] * 0.45
    out = add_stereo_reverb(out, rt60=1.5, wet=0.35, seed=820)
    fade = int(0.18 * SR)
    out[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)[:, None]
    return norm_stereo(out, 0.86)


def sfx_21_navi_chime() -> np.ndarray:
    """21_navi_chime (1.0 s) — Polite Japanese car-navigation 2-tone ascending chime (E5 -> A5)."""
    dur = 1.0
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    mono = np.zeros(n, dtype=np.float32)
    for t0, f0, d in [(0.04, 659.25, 0.24), (0.26, 880.00, 0.65)]:
        dt = t - t0
        m = dt >= 0
        dtp = np.maximum(0.0, dt)
        # Clean polite Japanese ETC/Car-Navi bell tone
        sig = (np.sin(2 * np.pi * f0 * dtp) + 0.26 * np.sin(2 * np.pi * f0 * 2.0 * dtp) * np.exp(-dtp * 12.0) + 0.09 * np.sin(2 * np.pi * f0 * 3.0 * dtp) * np.exp(-dtp * 20.0))
        env = m * (1.0 - np.exp(-dtp / 0.004)) * np.exp(-dtp * (5.2 if d > 0.4 else 7.5))
        mono += (sig * env).astype(np.float32)
    mono = fft_lowpass_1d(mono, 4800.0)
    fade = int(0.08 * SR)
    mono[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)
    return norm_stereo(np.stack([mono, mono * 0.96], axis=1), 0.82)


def sfx_22_navi_glitch() -> np.ndarray:
    """22_navi_glitch (1.5 s) — Broken Japanese car-navigation chime: stutters, pitch-sags & corrupts."""
    dur = 1.5
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    rng = np.random.default_rng(822)
    mono = np.zeros(n, dtype=np.float32)

    # First clean note (E5) starts normal...
    dt1 = np.maximum(0.0, t - 0.04)
    m1 = (t >= 0.04) & (t < 0.26)
    mono += (m1 * np.sin(2 * np.pi * 659.25 * dt1) * np.exp(-dt1 * 6.5)).astype(np.float32)

    # Second note glitches: rapid stuttering buffer repeat + pitch-sag down A5 -> F#5 -> C5 + bitcrush!
    m2 = (t >= 0.26) & (t < 1.38)
    dt2 = np.maximum(0.0, t - 0.26)
    f_gl = 880.0 * np.exp(-dt2 * 0.95) + 45.0 * np.sign(np.sin(2 * np.pi * 16.0 * dt2))
    ph = 2 * np.pi * np.cumsum(f_gl * m2) / SR
    stut_gate = (np.sin(2 * np.pi * 18.0 * dt2) > -0.25).astype(np.float64)
    gl_sig = (np.sin(ph) + 0.45 * np.sin(2.0 * ph)) * stut_gate * m2 * np.exp(-dt2 * 1.9)
    # 5-bit digital quantization grit!
    gl_sig = np.round(gl_sig * 10.0) / 10.0
    # Digital static tear on tail
    tear = bandpass(rng.standard_normal(n).astype(np.float32), 1200.0, 6200.0) * ((t >= 0.72) * np.exp(-np.maximum(0.0, t - 0.72) * 4.5)).astype(np.float32) * 0.42
    mono += gl_sig.astype(np.float32) * 0.85 + tear

    fade = int(0.10 * SR)
    mono[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)
    return norm_stereo(np.stack([mono, np.roll(mono, 15) * 0.94], axis=1), 0.84)


def sfx_23_toll_coin() -> np.ndarray:
    """23_toll_coin (1.0 s) — Crisp old bronze/silver coin dropped into the Toll Keeper's dish."""
    dur = 1.0
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    rng = np.random.default_rng(823)
    partials = [(3020.0, 1.0, 7.0), (4410.0, 0.78, 9.5), (6050.0, 0.56, 13.0), (7840.0, 0.36, 17.5), (9820.0, 0.22, 22.0)]
    sig = np.zeros(n, dtype=np.float64)
    # Primary drop + two crisp realistic coin bounces settling on brass/stone!
    for ht, sc in [(0.02, 1.0), (0.145, 0.48), (0.225, 0.24), (0.275, 0.11)]:
        dt = t - ht
        m = dt >= 0.0
        dtp = np.maximum(0.0, dt)
        for f, a, d in partials:
            sig += m * (a * sc) * np.exp(-dtp * d) * np.sin(2 * np.pi * f * rng.uniform(0.997, 1.003) * dtp + rng.uniform(0, 6.28))
        clk = fft_lowpass_1d(rng.standard_normal(n).astype(np.float32), 9500.0)
        sig += m * sc * 0.35 * np.exp(-dtp * 185.0) * clk
    out = add_stereo_reverb(np.stack([sig.astype(np.float32), np.roll(sig.astype(np.float32), 7)], axis=1), rt60=1.2, wet=0.28, seed=823)
    fade = int(0.08 * SR)
    out[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)[:, None]
    return norm_stereo(out, 0.88)


def sfx_24_toll_barrier() -> np.ndarray:
    """24_toll_barrier (3.0 s) — Solenoid unlock clack -> motorized expressway gate arm rising -> upper stop thud."""
    dur = 3.0
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    rng = np.random.default_rng(824)
    mono = np.zeros(n, dtype=np.float32)

    # 1. Heavy electronic lock solenoid clack (0.06s)
    dt0 = np.maximum(0.0, t - 0.06)
    sol = ((t >= 0.06) * (np.sin(2 * np.pi * 240 * dt0) * np.exp(-dt0 * 48.0) + 0.7 * np.sin(2 * np.pi * 1240 * dt0) * np.exp(-dt0 * 95.0))).astype(np.float32) * 0.72
    mono += sol

    # 2. Motorized electric-gear barrier arm lifting smoothly (0.20..2.38s)
    m_arm = ((t >= 0.20) & (t < 2.40)).astype(np.float64)
    dt_a = np.maximum(0.0, t - 0.20)
    arm_env = m_arm * np.clip(dt_a / 0.18, 0.0, 1.0) * np.clip((2.40 - t) / 0.16, 0.0, 1.0)
    # Rising motor pitch (145 Hz -> 235 Hz + gear teeth 480 Hz)
    f_mot = 145.0 + 72.0 * (dt_a / 2.2) + 6.0 * np.sin(2 * np.pi * 7.5 * dt_a)
    ph_m = 2 * np.pi * np.cumsum(f_mot * m_arm) / SR
    mot = (0.55 * np.sin(ph_m) + 0.35 * np.sin(2 * ph_m) + 0.24 * np.sin(3.2 * ph_m)) * arm_env
    gears = bandpass(rng.standard_normal(n).astype(np.float32), 450.0, 2600.0) * arm_env.astype(np.float32) * 0.24
    mono += mot.astype(np.float32) * 0.56 + gears

    # 3. Cushioned heavy upper-stop latch thud at 2.38s!
    dt1 = np.maximum(0.0, t - 2.38)
    stop = ((t >= 2.38) * (0.9 * np.sin(2 * np.pi * 115 * dt1) * np.exp(-dt1 * 22.0) + 0.45 * np.sin(2 * np.pi * 390 * dt1) * np.exp(-dt1 * 38.0))).astype(np.float32) * 0.76
    mono += stop

    out = add_stereo_reverb(np.stack([mono, np.roll(mono, 16) * 0.96], axis=1), rt60=1.6, wet=0.34, seed=824)
    fade = int(0.18 * SR)
    out[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)[:, None]
    return norm_stereo(out, 0.88)


def sfx_25_old_truck_passes() -> np.ndarray:
    """25_old_truck_passes (4.0 s) — Your own old Humvee from the last loop roars past (stereo Doppler!)."""
    dur = 4.0
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    rng = np.random.default_rng(825)

    # Kinematic pass-by geometry: truck at x = v*(t - 2.0), distance d = sqrt(x^2 + y^2)
    v = 28.0  # m/s (~100 km/h)
    y = 7.5   # lateral offset in meters
    x = v * (t - 2.0)
    dist = np.sqrt(x * x + y * y)
    vr = (x * v) / dist  # radial recession velocity
    doppler = 343.0 / (343.0 + vr)  # >1 approaching, <1 receding!
    amp_env = (y / dist) ** 1.35 * np.clip(t / 0.35, 0.0, 1.0) * np.clip((dur - t) / 0.55, 0.0, 1.0)

    # Armored V8 diesel rumble + heavy tire roar on wet asphalt
    f_eng = 44.0 * doppler
    ph = 2 * np.pi * np.cumsum(f_eng) / SR
    eng = sum(a * np.sin(h * ph + h * 0.3) for h, a in [(1, 1.0), (2, 0.75), (3, 0.48), (4, 0.30), (5, 0.18)])
    tire = bandpass(rng.standard_normal(n).astype(np.float32), 140.0, 2600.0) * 0.65
    # Ghostly bleed of your own radio (587.33 Hz D5 carrier + static) Doppler-shifting past!
    ph_r = 2 * np.pi * np.cumsum(587.33 * doppler) / SR
    rad_ghost = (np.sin(ph_r) * 0.14 + bandpass(rng.standard_normal(n).astype(np.float32), 900.0, 3200.0) * 0.12) * np.exp(-((t - 2.0) / 0.65) ** 2)

    sig = (np.tanh((eng.astype(np.float32) * 0.44 + tire) * 1.35) + rad_ghost.astype(np.float32)) * amp_env.astype(np.float32)

    # Smooth Left -> Right stereo pan sweep!
    pan = np.clip((t - 2.0) / 1.35, -0.95, 0.95)
    ang = (pan + 1.0) * (np.pi * 0.25)
    out = np.stack([sig * np.cos(ang).astype(np.float32), sig * np.sin(ang).astype(np.float32)], axis=1)
    return norm_stereo(out, 0.90)


def sfx_26_dawn_loop() -> np.ndarray:
    """26_dawn_loop (20.0 s seamless loop) — After the ending: peaceful morning sea waves & Japanese birdsong!"""
    dur = 20.0
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    rng = np.random.default_rng(826)
    out = np.zeros((n, 2), dtype=np.float32)

    # 1. Gentle rhythmic Pacific / Hokkaido morning sea surf (3 gentle waves across 20s -> 100% seamless!)
    sea_l = periodic_colored_noise(n, 75.0, 2400.0, tilt=0.62, seed=8261)
    sea_r = periodic_colored_noise(n, 75.0, 2400.0, tilt=0.62, seed=8262)
    wave_env_l = (0.42 + 0.58 * (0.5 + 0.5 * np.sin(2 * np.pi * (3.0 / dur) * t)) ** 1.7).astype(np.float32)
    wave_env_r = (0.42 + 0.58 * (0.5 + 0.5 * np.sin(2 * np.pi * (3.0 / dur) * t - 0.35)) ** 1.7).astype(np.float32)
    out[:, 0] += sea_l * wave_env_l * 0.28
    out[:, 1] += sea_r * wave_env_r * 0.28

    # 2. Iconic Japanese Bush Warbler (Uguisu — "Ho... ho-ke-kyo!") singing softly in the morning trees!
    def add_uguisu(t_start: float, pan: float, amp: float):
        # Pure breathy whistle: long "hooo" (E6 -> F#6), pause, crisp "ho-ke-kyo!" trill
        notes = [
            (0.00, 0.62, 1318.5, 1480.0),  # Hoooo...
            (0.76, 0.10, 1480.0, 1975.5),  # ho-
            (0.90, 0.11, 1760.0, 2349.3),  # ke-
            (1.04, 0.32, 2349.3, 1975.5),  # kyooo!
        ]
        for off, nd, f1, f2 in notes:
            i0 = int((t_start + off) * SR)
            nl = min(int(nd * SR), n - i0)
            if nl <= 16:
                continue
            nt = np.arange(nl, dtype=np.float64) / SR
            ft = f1 + (f2 - f1) * (nt / nd) ** 0.75 + 22.0 * np.sin(2 * np.pi * 24.0 * nt) * (nd > 0.2)
            ph = 2 * np.pi * np.cumsum(ft) / SR
            env = np.sin(np.pi * nt / nd) ** 0.85
            call = (np.sin(ph) + 0.16 * np.sin(2 * ph)) * env * amp
            out[i0 : i0 + nl, 0] += (call * (1.0 - pan)).astype(np.float32)
            out[i0 : i0 + nl, 1] += (call * pan).astype(np.float32)

    add_uguisu(2.6, 0.28, 0.22)
    add_uguisu(12.2, 0.74, 0.19)

    # 3. Gentle distant morning sparrows / coastal chirps
    for bt, f0, f1, pan, amp in [
        (5.4,  3400.0, 4200.0, 0.72, 0.10),
        (5.65, 3600.0, 4500.0, 0.70, 0.09),
        (8.8,  2950.0, 3550.0, 0.24, 0.11),
        (9.1,  3100.0, 2700.0, 0.26, 0.09),
        (15.8, 3300.0, 4150.0, 0.32, 0.10),
        (16.1, 3750.0, 4450.0, 0.30, 0.08),
    ]:
        i0 = int(bt * SR)
        nl = min(int(0.14 * SR), n - i0)
        nt = np.arange(nl, dtype=np.float64) / SR
        ft = f0 + (f1 - f0) * np.sin(np.pi * nt / 0.14)
        ph = 2 * np.pi * np.cumsum(ft) / SR
        chp = (np.sin(ph) * np.sin(np.pi * nt / 0.14) ** 1.2 * amp).astype(np.float32)
        out[i0 : i0 + nl, 0] += chp * (1.0 - pan)
        out[i0 : i0 + nl, 1] += chp * pan

    # Seamless open-sky reverb wrap
    ir = make_hall_ir(rt60=1.2, predelay_ms=12.0, brightness=0.58, seed=826)
    rev = convolve_stereo_fft(out, ir)
    mix = out.copy() + rev[:n] * 0.20
    if rev.shape[0] > n:
        tail = rev[n : min(rev.shape[0], 2 * n)]
        mix[: tail.shape[0]] += tail * 0.20

    return norm_stereo(mix, 0.72)


def main():
    t0 = time.perf_counter()

    # Priority playable-version SFX first (08, 11, 13, 14), then all remaining loop SFX!
    specs = [
        # --- Priority batch ---
        ("08_convoy_crash.mp3",            "convoy_crash",            "Convoy Crash (Radio Cutoff, Brakes, Impact, Silence)", False, sfx_08_convoy_crash),
        ("11_empty_road_ambience_loop.mp3","empty_road_ambience_loop","04:44 Empty Road Ambience (Far Idle, Konbini Chime, Wall Radio)", True, sfx_11_empty_road_ambience_loop),
        ("13_part_bolt_on.mp3",            "part_bolt_on",            "Truck Part Bolt-On (Fit + Two Wrench Turns)",          False, sfx_13_part_bolt_on),
        ("14_engine_fails_then_starts.mp3","engine_fails_then_starts","Truck Finished (Engine Fails Once, Then Roars On)",     False, sfx_14_engine_fails_then_starts),
        # --- Remaining story & gameplay SFX ---
        ("09_ears_ringing.mp3",            "ears_ringing",            "Waking Up — Post-Crash Ears Ringing into Wind",        False, sfx_09_ears_ringing),
        ("10_wreck_ambience_loop.mp3",     "wreck_ambience_loop",     "Wreck Site Ambience (Wind, Creaking Metal, Loose Door)", True,  sfx_10_wreck_ambience_loop),
        ("12_part_pickup.mp3",             "part_pickup",             "Heavy Truck Part Pickup",                              False, sfx_12_part_pickup),
        ("15_wreck_radio_loop.mp3",        "wreck_radio_loop",        "Broken Wreck Radio Loop (Static + Distant Voice)",     True,  sfx_15_wreck_radio_loop),
        ("16a_radio_note.mp3",             "radio_note_a",            "Radio Part Note 1 / 6 (D5)",                           False, lambda: make_radio_note_sfx(74.0, False, 8161)),
        ("16b_radio_note.mp3",             "radio_note_b",            "Radio Part Note 2 / 6 (A4)",                           False, lambda: make_radio_note_sfx(69.0, False, 8162)),
        ("16c_radio_note.mp3",             "radio_note_c",            "Radio Part Note 3 / 6 (B4)",                           False, lambda: make_radio_note_sfx(71.0, False, 8163)),
        ("16d_radio_note.mp3",             "radio_note_d",            "Radio Part Note 4 / 6 (E5)",                           False, lambda: make_radio_note_sfx(76.0, False, 8164)),
        ("16e_radio_note.mp3",             "radio_note_e",            "Radio Part Note 5 / 6 (F#5)",                          False, lambda: make_radio_note_sfx(78.0, False, 8165)),
        ("16f_radio_note.mp3",             "radio_note_f",            "Radio Part Note 6 / 6 (D5+D6 Complete)",               False, lambda: make_radio_note_sfx(74.0, True,  8166)),
        ("17_tunnel_enter.mp3",            "tunnel_enter",            "Tunnel Entry (Lights Buzz Out, Echo, Ear Pressure)",   False, sfx_17_tunnel_enter),
        ("18_tape_rewind.mp3",             "tape_rewind",             "Loop Reset — VHS Tape Rewind",                         False, sfx_18_tape_rewind),
        ("19_signal_on.mp3",               "signal_on",               "Signal 121.5 — Old CRT TV Switches On",                False, sfx_19_signal_on),
        ("20_kagura_bell.mp3",             "kagura_bell",             "Kagura Shrine Bell Cue",                               False, sfx_20_kagura_bell),
        ("21_navi_chime.mp3",              "navi_chime",              "Navigation Voice Chime (Normal)",                      False, sfx_21_navi_chime),
        ("22_navi_glitch.mp3",             "navi_glitch",             "Navigation Voice Chime (Broken Glitch)",               False, sfx_22_navi_glitch),
        ("23_toll_coin.mp3",               "toll_coin",               "Toll Keeper — Taking the Offer (Coin Drop)",           False, sfx_23_toll_coin),
        ("24_toll_barrier.mp3",            "toll_barrier",            "Toll Keeper — Expressway Barrier Opens",               False, sfx_24_toll_barrier),
        ("25_old_truck_passes.mp3",        "old_truck_passes",        "Loop 6+ — Your Old Truck Drives Past (Doppler)",       False, sfx_25_old_truck_passes),
        ("26_dawn_loop.mp3",               "dawn_loop",               "True Ending Dawn Ambience (Morning Sea & Birds)",      True,  sfx_26_dawn_loop),
    ]

    entries = []
    for fname, key, title, is_loop, fn in specs:
        arr = fn()
        out = OUT_DIR / fname
        m = export_audio(arr, out, bitrate="192k", title=title, artist="The Last Noobian SFX")
        entries.append({
            "filename": fname,
            "key": key,
            "title": title,
            "loop": is_loop,
            "duration_sec": m["duration_sec"],
            "size_kb": m["size_kb"],
            "rms_db": m["rms_db"],
            "peak_db": m["peak_db"],
        })
        print(f"  -> {fname:34s} ({m['duration_sec']:5.2f}s, {m['size_kb']:6.1f} KB, peak {m['peak_db']:+.1f} dB)")

    # Sort cleanly by filename order (08..26) for _timeloop_sfx.json
    entries.sort(key=lambda x: x["filename"])
    (OUT_DIR / "_timeloop_sfx.json").write_text(json.dumps(entries, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"[TDHTimeLoopSFX] Rendered all {len(entries)} Time Loop SFX in {time.perf_counter() - t0:.1f}s")


if __name__ == "__main__":
    main()
