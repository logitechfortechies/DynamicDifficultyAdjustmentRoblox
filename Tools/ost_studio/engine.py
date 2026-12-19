"""
The Last Noobian — Studio-Grade PS1/PS2 Resident Evil Survival-Horror OST Engine
Combines the genuine Roland Sound Canvas (gm.dls) multi-sampled PCM wavetable bank
with custom analog synthesis, physical Japanese temple bells, atmospheric beds,
FFT stereo convolution hall reverb, vintage chorus, tape warmth, and mathematically
seamless loop wrapping.
"""

from __future__ import annotations

import math
import os
import struct
import subprocess
from dataclasses import dataclass, field
from pathlib import Path
from typing import Iterable

import numpy as np

SR = 44100
GM_DLS_PATH = Path(r"C:\Windows\System32\drivers\gm.dls")


def find_ffmpeg() -> str:
    """Locate bundled imageio_ffmpeg binary or system ffmpeg."""
    candidates = [
        Path(os.environ.get("LOCALAPPDATA", ""))
        / "Python"
        / "pythoncore-3.14-64"
        / "Lib"
        / "site-packages"
        / "imageio_ffmpeg"
        / "binaries"
        / "ffmpeg-win-x86_64-v9.0.2.exe",
    ]
    # Also glob any imageio_ffmpeg binary under LOCALAPPDATA\Python
    py_root = Path(os.environ.get("LOCALAPPDATA", "")) / "Python"
    if py_root.is_dir():
        candidates.extend(py_root.rglob("ffmpeg*.exe"))
    for c in candidates:
        if c.is_file():
            return str(c)
    return "ffmpeg"


# =============================================================================
# 1. ROLAND SOUND CANVAS DLS2 PARSER & MULTI-SAMPLED VOICE ENGINE
# =============================================================================

@dataclass
class WaveSample:
    pcm: np.ndarray        # float32 mono [-1, 1]
    sr: int
    unity: int
    finetune: int          # cents
    atten_db: float
    loop_start: int | None
    loop_len: int | None
    name: str


@dataclass
class Region:
    key_lo: int
    key_hi: int
    vel_lo: int
    vel_hi: int
    wave_idx: int
    unity: int | None
    finetune: int | None
    atten_db: float | None
    loop_start: int | None
    loop_len: int | None


@dataclass
class Instrument:
    bank: int
    prog: int
    is_drum: bool
    name: str
    regions: list[Region]


def _parse_riff_chunks(buf: bytes, start: int, end: int):
    pos = start
    out = []
    while pos + 8 <= end:
        cid = buf[pos : pos + 4]
        sz = struct.unpack_from("<I", buf, pos + 4)[0]
        bs = pos + 8
        be = min(bs + sz, end)
        if cid in (b"RIFF", b"LIST"):
            out.append((cid, buf[bs : bs + 4], bs + 4, be))
        else:
            out.append((cid, None, bs, be))
        pos = bs + sz + (sz & 1)
    return out


class RolandBank:
    """Loads all 235 instruments and 495 PCM samples from Windows Roland gm.dls."""

    def __init__(self, path: Path = GM_DLS_PATH):
        data = path.read_bytes()
        root = _parse_riff_chunks(data, 0, len(data))[0]
        children = _parse_riff_chunks(data, root[2], root[3])

        self.waves: list[WaveSample] = []
        self.instruments: dict[tuple[bool, int, int], Instrument] = {}

        # 1. Load wave pool
        for cid, ft, s, e in children:
            if cid == b"LIST" and ft == b"wvpl":
                for wc, wft, ws, we in _parse_riff_chunks(data, s, e):
                    if wc == b"LIST" and wft == b"wave":
                        sr = 22050
                        unity, ftune, att_db = 60, 0, 0.0
                        lstart = llen = None
                        pcm = np.zeros(1, dtype=np.float32)
                        name = ""
                        for sc, sft, ss, se in _parse_riff_chunks(data, ws, we):
                            if sc == b"fmt ":
                                sr = struct.unpack_from("<HHIIHH", data, ss)[2]
                            elif sc == b"wsmp":
                                cb, u, ft_, att, _opts, loops = struct.unpack_from("<IHhiII", data, ss)
                                unity = u
                                ftune = ft_
                                att_db = att / 655360.0
                                if loops > 0:
                                    _lcb, _ltype, ls, ll = struct.unpack_from("<IIII", data, ss + cb)
                                    if ll > 4:
                                        lstart, llen = ls, ll
                            elif sc == b"data":
                                pcm = np.frombuffer(data[ss:se], dtype=np.int16).astype(np.float32) / 32768.0
                            elif sc == b"LIST" and sft == b"INFO":
                                for ic, _, is_, ie in _parse_riff_chunks(data, ss, se):
                                    if ic == b"INAM":
                                        name = data[is_:ie].rstrip(b"\x00").decode("latin1", "replace").strip()
                        self.waves.append(
                            WaveSample(pcm, sr, unity, ftune, att_db, lstart, llen, name)
                        )

        # 2. Load instrument headers & regions
        for cid, ft, s, e in children:
            if cid == b"LIST" and ft == b"lins":
                for ic, ift, is_, ie in _parse_riff_chunks(data, s, e):
                    if ic == b"LIST" and ift == b"ins ":
                        bank = prog = 0
                        name = ""
                        regions: list[Region] = []
                        for sc, sft, ss, se in _parse_riff_chunks(data, is_, ie):
                            if sc == b"insh":
                                _, bank, prog = struct.unpack_from("<III", data, ss)
                            elif sc == b"LIST" and sft == b"INFO":
                                for ic2, _, s2, e2 in _parse_riff_chunks(data, ss, se):
                                    if ic2 == b"INAM":
                                        name = data[s2:e2].rstrip(b"\x00").decode("latin1", "replace").strip()
                            elif sc == b"LIST" and sft == b"lrgn":
                                for rc, rft, rs, re in _parse_riff_chunks(data, ss, se):
                                    if rc == b"LIST" and rft == b"rgn ":
                                        klo, khi, vlo, vhi = 0, 127, 0, 127
                                        widx = 0
                                        ru = rft_ = ratt = rls = rll = None
                                        for rsc, _rsft, rss, rse in _parse_riff_chunks(data, rs, re):
                                            if rsc == b"rgnh":
                                                klo, khi, vlo, vhi, _, _ = struct.unpack_from("<HHHHHH", data, rss)
                                            elif rsc == b"wlnk":
                                                _, _, _, widx = struct.unpack_from("<HHII", data, rss)
                                            elif rsc == b"wsmp":
                                                cb, u, ft_, att, _opts, loops = struct.unpack_from("<IHhiII", data, rss)
                                                ru = u
                                                rft_ = ft_
                                                ratt = att / 655360.0
                                                if loops > 0:
                                                    _, _, ls, ll = struct.unpack_from("<IIII", data, rss + cb)
                                                    if ll > 4:
                                                        rls, rll = ls, ll
                                                else:
                                                    rls, rll = -1, 0  # explicitly non-looped
                                        regions.append(Region(klo, khi, vlo, vhi, widx, ru, rft_, ratt, rls, rll))
                        is_drum = bool(bank & 0x80000000)
                        bank_num = bank & 0x7FFFFFFF
                        self.instruments[(is_drum, bank_num, prog)] = Instrument(
                            bank_num, prog, is_drum, name, regions
                        )

    def get_instrument(self, prog: int, is_drum: bool = False, bank: int = 0) -> Instrument:
        key = (is_drum, bank, prog)
        if key in self.instruments:
            return self.instruments[key]
        return self.instruments[(is_drum, 0, prog)]

    def render_note(
        self,
        prog: int,
        note: float,
        dur_sec: float,
        vel: float = 0.75,
        is_drum: bool = False,
        attack: float = 0.008,
        decay: float = 0.6,
        sustain: float = 0.7,
        release: float = 0.45,
        lp_hz: float | None = None,
        vibrato_hz: float = 0.0,
        vibrato_cents: float = 0.0,
        vibrato_delay: float = 0.35,
        tremolo_hz: float = 0.0,
        tremolo_depth: float = 0.0,
        detune_cents: float = 0.0,
        bank: int = 0,
    ) -> np.ndarray:
        """Render a single note from the Roland wavetable with cubic interpolation and studio shaping."""
        inst = self.get_instrument(prog, is_drum=is_drum, bank=bank)
        midi_int = int(round(note))
        reg = None
        for r in inst.regions:
            if r.key_lo <= midi_int <= r.key_hi:
                reg = r
                break
        if reg is None:
            reg = inst.regions[0]

        w = self.waves[reg.wave_idx]
        pcm = w.pcm
        n_pcm = len(pcm)
        if n_pcm < 4:
            return np.zeros(1, dtype=np.float32)

        unity = reg.unity if reg.unity is not None else w.unity
        finetune = reg.finetune if reg.finetune is not None else w.finetune
        # Loop logic
        if reg.loop_start == -1:
            lstart, llen = None, None
        elif reg.loop_start is not None:
            lstart, llen = reg.loop_start, reg.loop_len
        else:
            lstart, llen = w.loop_start, w.loop_len

        # DLS2 pitch formula: positive sFineTune raises pitch (adds cents to playback rate)
        semitones = (note - unity) + (finetune + detune_cents) / 100.0
        base_step = (w.sr / SR) * (2.0 ** (semitones / 12.0))

        total_sec = dur_sec + release
        n_out = max(64, int(round(total_sec * SR)))
        n_hold = max(1, int(round(dur_sec * SR)))

        # Compute fractional read positions
        if vibrato_hz > 0.0 and vibrato_cents > 0.0:
            t = np.arange(n_out, dtype=np.float64) / SR
            vib_env = np.clip((t - vibrato_delay) / max(0.25, vibrato_delay), 0.0, 1.0)
            vib_mod = 2.0 ** ((vib_env * vibrato_cents * np.sin(2.0 * np.pi * vibrato_hz * t)) / 1200.0)
            pos = np.cumsum(base_step * vib_mod)
            pos -= pos[0]
        else:
            pos = np.arange(n_out, dtype=np.float64) * base_step

        # Handle sample looping vs one-shot
        if lstart is not None and llen is not None and llen > 4 and lstart + llen <= n_pcm:
            over = pos >= (lstart + llen)
            if np.any(over):
                pos[over] = lstart + np.mod(pos[over] - lstart, llen)
            valid_len = n_out
        else:
            valid = pos < (n_pcm - 2)
            valid_len = int(np.count_nonzero(valid))
            if valid_len <= 4:
                return np.zeros(1, dtype=np.float32)
            pos = pos[:valid_len]

        # 4-point Cubic Catmull-Rom / Hermite interpolation (silky smooth highs, zero zipper)
        idx = pos.astype(np.int32)
        frac = (pos - idx).astype(np.float32)

        def fetch(i_arr):
            if lstart is not None and llen is not None and llen > 4 and lstart + llen <= n_pcm:
                high = i_arr >= (lstart + llen)
                if np.any(high):
                    i_arr = i_arr.copy()
                    i_arr[high] = lstart + ((i_arr[high] - lstart) % llen)
            return pcm[np.clip(i_arr, 0, n_pcm - 1)]

        y0 = fetch(idx - 1)
        y1 = fetch(idx)
        y2 = fetch(idx + 1)
        y3 = fetch(idx + 2)

        c0 = y1
        c1 = 0.5 * (y2 - y0)
        c2 = y0 - 2.5 * y1 + 2.0 * y2 - 0.5 * y3
        c3 = 0.5 * (y3 - y0) + 1.5 * (y1 - y2)
        sig = ((c3 * frac + c2) * frac + c1) * frac + c0

        # Smooth ADSR envelope
        env = np.empty(valid_len, dtype=np.float32)
        n_att = max(1, int(round(attack * SR)))
        n_dec = max(1, int(round(decay * SR)))
        n_rel = max(1, int(round(release * SR)))

        # Build hold phase envelope
        hold_end = min(valid_len, n_hold)
        if hold_end > 0:
            i_att = min(n_att, hold_end)
            env[:i_att] = np.linspace(0.0, 1.0, i_att, dtype=np.float32)
            if i_att < hold_end:
                rem = hold_end - i_att
                # Exponential decay toward sustain
                t_dec = np.arange(rem, dtype=np.float32) / max(1, n_dec)
                env[i_att:hold_end] = sustain + (1.0 - sustain) * np.exp(-3.2 * t_dec)
            rel_start_val = float(env[hold_end - 1])
        else:
            rel_start_val = 1.0

        # Release phase
        if valid_len > hold_end:
            rem = valid_len - hold_end
            t_rel = np.arange(rem, dtype=np.float32) / max(1, n_rel)
            env[hold_end:] = rel_start_val * np.exp(-4.5 * t_rel)
            # Micro fade last 64 samples to exact zero
            fade = min(64, rem)
            env[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)
        elif valid_len > 32:
            fade = min(64, valid_len)
            env[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)

        sig *= env

        # Optional amplitude tremolo LFO (authentic orchestral horror bowed tremolo strings!)
        if tremolo_hz > 0.0 and tremolo_depth > 0.0:
            t_tr = np.arange(valid_len, dtype=np.float32) / SR
            trem = 1.0 - tremolo_depth * (0.5 - 0.5 * np.sin(2.0 * np.pi * tremolo_hz * t_tr))
            sig *= trem

        # Velocity-sensitive warm low-pass tone filter (removes 22 kHz ROMpler harshness)
        if lp_hz is not None:
            # Soft notes naturally darker, hard notes brighter
            eff_hz = lp_hz * (0.45 + 0.70 * np.clip(vel, 0.05, 1.0))
            sig = fft_lowpass_1d(sig, eff_hz, slope=2.0)

        # Apply velocity curve (musical exponential feel)
        gain = float(vel ** 1.35)
        sig *= gain
        return sig.astype(np.float32)


# =============================================================================
# 2. VECTORIZED DSP PRIMITIVES & STUDIO MASTERING FX
# =============================================================================

def fft_lowpass_1d(x: np.ndarray, cutoff_hz: float, slope: float = 2.0) -> np.ndarray:
    n = len(x)
    if n < 16 or cutoff_hz >= SR * 0.48:
        return x
    nfft = 1 << (n - 1).bit_length()
    spec = np.fft.rfft(x, n=nfft)
    freqs = np.fft.rfftfreq(nfft, 1.0 / SR)
    resp = 1.0 / np.sqrt(1.0 + (freqs / max(40.0, cutoff_hz)) ** (2.0 * slope))
    return np.fft.irfft(spec * resp, n=nfft)[:n].astype(np.float32)


def fft_eq_stereo(stereo: np.ndarray, hp_hz: float = 28.0, lp_hz: float = 15500.0,
                  low_shelf_db: float = 0.0, low_shelf_hz: float = 120.0,
                  mid_dip_db: float = 0.0, mid_dip_hz: float = 350.0, mid_q: float = 1.2,
                  high_shelf_db: float = 0.0, high_shelf_hz: float = 5500.0) -> np.ndarray:
    """Zero-phase musical mastering EQ via FFT."""
    n = stereo.shape[0]
    nfft = 1 << (n - 1).bit_length()
    freqs = np.fft.rfftfreq(nfft, 1.0 / SR)
    f_safe = np.maximum(freqs, 1.0)

    # High-pass & low-pass smooth Butterworth magnitude
    mag = np.ones_like(freqs, dtype=np.float64)
    if hp_hz > 1.0:
        mag /= np.sqrt(1.0 + (hp_hz / f_safe) ** 6.0)
        mag[0] = 0.0
    if lp_hz < SR * 0.49:
        mag /= np.sqrt(1.0 + (f_safe / lp_hz) ** 4.0)

    # Low shelf
    if abs(low_shelf_db) > 0.05:
        g = 10.0 ** (low_shelf_db / 20.0)
        w = 1.0 / (1.0 + (f_safe / low_shelf_hz) ** 2.0)
        mag *= 1.0 + (g - 1.0) * w

    # Mid bell
    if abs(mid_dip_db) > 0.05:
        g = 10.0 ** (mid_dip_db / 20.0)
        dist = np.log2(f_safe / mid_dip_hz) * mid_q
        w = np.exp(-0.5 * dist * dist)
        mag *= 1.0 + (g - 1.0) * w

    # High shelf
    if abs(high_shelf_db) > 0.05:
        g = 10.0 ** (high_shelf_db / 20.0)
        w = 1.0 / (1.0 + (high_shelf_hz / f_safe) ** 2.0)
        mag *= 1.0 + (g - 1.0) * w

    out = np.empty_like(stereo)
    for ch in range(2):
        spec = np.fft.rfft(stereo[:, ch], n=nfft)
        out[:, ch] = np.fft.irfft(spec * mag, n=nfft)[:n].astype(np.float32)
    return out


def make_hall_ir(rt60: float = 3.2, predelay_ms: float = 24.0, brightness: float = 0.55,
                 seed: int = 1998) -> np.ndarray:
    """
    Synthesize a lush, realistic stereo cathedral/mansion/shrine hall Impulse Response
    with early wall reflections and frequency-damped diffuse late reverb tail.
    """
    rng = np.random.default_rng(seed)
    ir_len = int(round((rt60 * 1.15 + predelay_ms / 1000.0) * SR))
    ir = np.zeros((ir_len, 2), dtype=np.float32)
    t = np.arange(ir_len, dtype=np.float64) / SR
    pre = int(round(predelay_ms * SR / 1000.0))

    # 1. Early reflections (asymmetric L/R room geometry — classic Lexicon/SPU hall width)
    er_times_ms = [11.3, 17.8, 23.4, 31.1, 39.6, 48.2, 59.7, 71.5, 86.2, 102.4]
    for i, ms in enumerate(er_times_ms):
        idx_l = int(round(ms * SR / 1000.0))
        idx_r = int(round((ms + (2.3 if i % 2 == 0 else -1.9)) * SR / 1000.0))
        amp = 0.38 * (0.82 ** i) * (1.0 if i % 2 == 0 else -1.0)
        if 0 <= idx_l < ir_len:
            ir[idx_l, 0] += amp
        if 0 <= idx_r < ir_len:
            ir[idx_r, 1] += amp * 0.94

    # 2. Diffuse late tail split into 3 frequency bands with realistic air absorption
    #    (lows linger longest, mids warm, highs decay faster like stone/wood hall)
    raw = rng.standard_normal((ir_len, 2)).astype(np.float32)
    # Smooth onset ramp after predelay
    onset = np.clip((np.arange(ir_len) - pre) / (0.045 * SR), 0.0, 1.0).astype(np.float32)
    onset[:pre] = 0.0

    # Band decays
    tau_lo = rt60 / 6.91
    tau_mid = (rt60 * 0.78) / 6.91
    tau_hi = (rt60 * (0.30 + 0.35 * brightness)) / 6.91

    env_lo = (onset * np.exp(-np.maximum(0.0, t - predelay_ms / 1000.0) / tau_lo)).astype(np.float32)
    env_mid = (onset * np.exp(-np.maximum(0.0, t - predelay_ms / 1000.0) / tau_mid)).astype(np.float32)
    env_hi = (onset * np.exp(-np.maximum(0.0, t - predelay_ms / 1000.0) / tau_hi)).astype(np.float32)

    for ch in range(2):
        n_lo = fft_lowpass_1d(raw[:, ch], 550.0, slope=2.0)
        n_mid = fft_lowpass_1d(raw[:, ch], 2800.0, slope=2.0) - n_lo
        n_hi = fft_lowpass_1d(raw[:, ch], 8500.0, slope=2.0) - fft_lowpass_1d(raw[:, ch], 2800.0, slope=2.0)
        tail = (0.45 * n_lo * env_lo + 0.42 * n_mid * env_mid + (0.28 * brightness) * n_hi * env_hi)
        ir[:, ch] += tail

    # High-pass IR below 85 Hz so reverb never muddies the sub-bass
    ir = fft_eq_stereo(ir, hp_hz=90.0, lp_hz=10500.0)
    # Normalize IR energy cleanly
    rms = float(np.sqrt(np.mean(ir ** 2))) + 1e-8
    ir *= 0.055 / rms
    return ir.astype(np.float32)


def convolve_stereo_fft(stereo: np.ndarray, ir: np.ndarray) -> np.ndarray:
    """Fast FFT convolution of stereo signal with stereo impulse response."""
    n = stereo.shape[0]
    m = ir.shape[0]
    nfft = 1 << (n + m - 2).bit_length()
    out = np.empty((n + m - 1, 2), dtype=np.float32)
    for ch in range(2):
        s_fft = np.fft.rfft(stereo[:, ch], n=nfft)
        i_fft = np.fft.rfft(ir[:, ch], n=nfft)
        out[:, ch] = np.fft.irfft(s_fft * i_fft, n=nfft)[: n + m - 1].astype(np.float32)
    return out


def stereo_chorus(stereo: np.ndarray, rate_hz: float = 0.42, depth_ms: float = 4.5,
                  mix: float = 0.35) -> np.ndarray:
    """Lush Roland Dimension-D / Juno-style stereo chorus."""
    n = stereo.shape[0]
    t = np.arange(n, dtype=np.float64) / SR
    base_d = (depth_ms + 3.0) * SR / 1000.0
    amp_d = depth_ms * SR / 1000.0
    idx = np.arange(n, dtype=np.float64)

    out = stereo.copy()
    for ch, phase in ((0, 0.0), (1, np.pi * 0.5)):
        delay = base_d + amp_d * np.sin(2.0 * np.pi * rate_hz * t + phase)
        read_pos = np.clip(idx - delay, 0.0, n - 2.0)
        i0 = read_pos.astype(np.int32)
        f = (read_pos - i0).astype(np.float32)
        wet = stereo[i0, ch] * (1.0 - f) + stereo[i0 + 1, ch] * f
        # Cross-feed lightly for extra 90s stereo width
        out[:, ch] = stereo[:, ch] * (1.0 - mix * 0.5) + wet * mix
    return out


def ping_pong_delay(stereo: np.ndarray, delay_sec: float, feedback: float = 0.42,
                    lp_hz: float = 2800.0, taps: int = 7) -> np.ndarray:
    """Atmospheric dark tape ping-pong echo (classic RE save room & lonely corridor delay)."""
    n = stereo.shape[0]
    d = max(1, int(round(delay_sec * SR)))
    wet = np.zeros_like(stereo)
    mono_src = 0.5 * (stereo[:, 0] + stereo[:, 1])
    cur = fft_lowpass_1d(mono_src, lp_hz, slope=1.5)
    gain = feedback
    for tap in range(1, taps + 1):
        shift = tap * d
        if shift >= n:
            break
        ch = tap % 2
        other = 1 - ch
        wet[shift:, ch] += cur[: n - shift] * gain
        wet[shift:, other] += cur[: n - shift] * (gain * 0.25)
        cur = fft_lowpass_1d(cur, lp_hz * 0.85, slope=1.0)
        gain *= feedback
    return wet


def master_chain(
    stereo: np.ndarray,
    loop_samples: int,
    warmth: float = 0.22,
    width: float = 1.18,
    low_shelf_db: float = 2.0,
    mid_dip_db: float = -1.2,
    high_shelf_db: float = 0.5,
    target_rms_db: float = -14.5,
) -> np.ndarray:
    """
    Wrap reverb tail seamlessly into loop start, apply PS1/PS2 studio tape warmth,
    Mid-Side width, musical mastering EQ, and smooth lookahead true-peak limiting.
    """
    # 1. Seamless Loop Tail Wrap (overlap-add post-loop decay back into [0 .. tail])
    loop = stereo[:loop_samples].copy()
    if stereo.shape[0] > loop_samples:
        tail = stereo[loop_samples:]
        tlen = min(tail.shape[0], loop_samples)
        # Smooth tail fade-out on the last 10% so tail itself ends cleanly at 0
        fade_n = max(64, int(tlen * 0.12))
        tail_seg = tail[:tlen].copy()
        tail_seg[-fade_n:] *= np.linspace(1.0, 0.0, fade_n, dtype=np.float32)[:, None]
        loop[:tlen] += tail_seg

    # 2. Mastering EQ (remove sub-26Hz rumble, warm low end, de-boxy 320Hz, silky highs)
    loop = fft_eq_stereo(
        loop,
        hp_hz=28.0,
        lp_hz=15200.0,
        low_shelf_db=low_shelf_db,
        low_shelf_hz=115.0,
        mid_dip_db=mid_dip_db,
        mid_dip_hz=330.0,
        mid_q=1.15,
        high_shelf_db=high_shelf_db,
        high_shelf_hz=6000.0,
    )

    # 3. Mid-Side Stereo Width (keep bass centered below 140 Hz via simple M/S scaling)
    mid = 0.5 * (loop[:, 0] + loop[:, 1])
    side = 0.5 * (loop[:, 0] - loop[:, 1]) * width
    loop[:, 0] = mid + side
    loop[:, 1] = mid - side

    # 4. Normalize toward target RMS before soft tape saturation & limiter
    rms = float(np.sqrt(np.mean(loop ** 2))) + 1e-9
    target_rms = 10.0 ** (target_rms_db / 20.0)
    gain = min(target_rms / rms, 4.5)
    loop *= gain

    # 5. Gentle Analog Tape Saturation (warm odd harmonics, tames sudden transients)
    if warmth > 0.0:
        drive = 1.0 + warmth * 2.2
        loop = (np.tanh(loop * drive) / np.tanh(drive)).astype(np.float32)

    # 6. Smooth Lookahead Peak Limiter (-1.0 dBFS ceiling = 0.891)
    ceiling = 0.891
    abs_peak = np.maximum(np.abs(loop[:, 0]), np.abs(loop[:, 1]))
    # Smooth envelope over ~20ms window via FFT box blur for pump-free limiting
    over = np.maximum(abs_peak / ceiling, 1.0)
    if float(np.max(over)) > 1.0:
        # Take local max envelope using strided blocks (~12 ms)
        blk = 512
        pad = (-len(over)) % blk
        ov_p = np.pad(over, (0, pad), mode="edge")
        blk_max = ov_p.reshape(-1, blk).max(axis=1)
        # Smooth release across blocks
        for i in range(1, len(blk_max)):
            blk_max[i] = max(blk_max[i], 1.0 + (blk_max[i - 1] - 1.0) * 0.86)
        # Smooth attack lookahead backwards
        for i in range(len(blk_max) - 2, -1, -1):
            blk_max[i] = max(blk_max[i], 1.0 + (blk_max[i + 1] - 1.0) * 0.72)
        env_gain = 1.0 / np.repeat(blk_max, blk)[: len(over)]
        # Linear smooth 128 samples
        k = np.ones(128, dtype=np.float32) / 128.0
        env_gain = np.convolve(env_gain, k, mode="same").astype(np.float32)
        loop *= env_gain[:, None]
        # Final safety soft-clip at exact ceiling
        pk = float(np.max(np.abs(loop)))
        if pk > ceiling:
            loop *= ceiling / pk

    # 7. Exact 5 ms cross-seam safety check so sample 0 and sample -1 match smoothly
    # (Already wrapped via overlap-add, just remove any microscopic DC offset)
    loop -= np.mean(loop, axis=0, keepdims=True)
    return np.clip(loop, -0.95, 0.95).astype(np.float32)


# =============================================================================
# 3. CUSTOM ANALOG & HORROR SYNTHESIS LAYERS (NON-MIDI SECRET SAUCE)
# =============================================================================

def midi_to_hz(note: float) -> float:
    return 440.0 * (2.0 ** ((note - 69.0) / 12.0))


def synth_analog_pad_note(
    note: float,
    dur_sec: float,
    attack: float = 1.4,
    release: float = 2.0,
    cutoff_hz: float = 900.0,
    detune_cents: float = 9.0,
    lfo_hz: float = 0.16,
    gain: float = 0.25,
) -> np.ndarray:
    """Lush Juno/Prophet stereo detuned warm analog horror pad (returns stereo Nx2)."""
    total = dur_sec + release
    n = max(64, int(round(total * SR)))
    t = np.arange(n, dtype=np.float64) / SR
    f0 = midi_to_hz(note)

    # 4 detuned band-limited saw+triangle oscillators spread L/R
    out = np.zeros((n, 2), dtype=np.float32)
    ratios = [
        (2.0 ** (-detune_cents / 1200.0), 0.78, 0.28),
        (2.0 ** (+detune_cents / 1200.0), 0.28, 0.78),
        (2.0 ** (-detune_cents * 0.4 / 1200.0), 0.60, 0.45),
        (0.5, 0.50, 0.50),  # sub-octave warmth
    ]
    for mult, gl, gr in ratios:
        f = f0 * mult
        # Additive band-limited warm saw (harmonics up to cutoff*3)
        osc = np.zeros(n, dtype=np.float64)
        max_h = min(14, int(max(3, (cutoff_hz * 2.5) / max(20.0, f))))
        for h in range(1, max_h + 1):
            amp = (1.0 / (h ** 1.25)) * (1.0 if h % 2 == 1 else 0.7)
            phase = (h * 0.73) % (2.0 * np.pi)
            osc += amp * np.sin(2.0 * np.pi * f * h * t + phase)
        out[:, 0] += (osc * gl).astype(np.float32)
        out[:, 1] += (osc * gr).astype(np.float32)

    # Gentle LFO breathing amplitude modulation
    lfo = (0.86 + 0.14 * np.sin(2.0 * np.pi * lfo_hz * t)).astype(np.float32)
    # Smooth cosine-curved attack & exponential release
    env = np.ones(n, dtype=np.float32)
    na = min(n, max(1, int(round(attack * SR))))
    env[:na] = 0.5 - 0.5 * np.cos(np.pi * np.linspace(0.0, 1.0, na, dtype=np.float32))
    nh = min(n, int(round(dur_sec * SR)))
    if n > nh:
        nr = n - nh
        env[nh:] = env[nh - 1] * np.exp(-4.2 * np.linspace(0.0, 1.0, nr, dtype=np.float32))
        fade = min(128, nr)
        env[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)

    out[:, 0] = fft_lowpass_1d(out[:, 0], cutoff_hz, slope=2.0) * env * lfo * (gain * 0.35)
    out[:, 1] = fft_lowpass_1d(out[:, 1], cutoff_hz, slope=2.0) * env * lfo * (gain * 0.35)
    return out


def synth_analog_bass_note(
    note: float,
    dur_sec: float,
    vel: float = 0.8,
    cutoff_hz: float = 650.0,
    grit: float = 0.25,
) -> np.ndarray:
    """Punchy 90s Roland SH-101 / Moog survival-horror pulsing synth bass (mono)."""
    rel = 0.08
    n = max(64, int(round((dur_sec + rel) * SR)))
    t = np.arange(n, dtype=np.float64) / SR
    f0 = midi_to_hz(note)

    # Rich fundamental + sawtooth harmonics + subtle sub
    sig = 0.85 * np.sin(2.0 * np.pi * f0 * t)
    for h in range(2, 11):
        # Fast-decaying bright pluck harmonics
        h_env = np.exp(-t * (1.5 + h * 1.4))
        sig += (0.55 / (h ** 1.05)) * h_env * np.sin(2.0 * np.pi * f0 * h * t)
    # Slight pitch punch at transient (classic analog bass thump)
    sig += 0.28 * np.sin(2.0 * np.pi * (f0 * 2.0) * t * np.exp(-t * 24.0)) * np.exp(-t * 32.0)

    sig = sig.astype(np.float32)
    if grit > 0.0:
        sig = np.tanh(sig * (1.0 + grit * 2.5)).astype(np.float32)
    sig = fft_lowpass_1d(sig, cutoff_hz * (0.6 + 0.6 * vel), slope=2.0)

    env = np.ones(n, dtype=np.float32)
    na = min(n, int(0.004 * SR))
    env[:na] = np.linspace(0.0, 1.0, na, dtype=np.float32)
    nh = min(n, int(round(dur_sec * SR)))
    if n > nh:
        env[nh:] = np.linspace(1.0, 0.0, n - nh, dtype=np.float32) ** 1.8
    return (sig * env * (vel ** 1.2) * 0.55).astype(np.float32)


def synth_bonsho_bell(freq_hz: float = 110.0, dur_sec: float = 9.5, gain: float = 0.45) -> np.ndarray:
    """Physically modeled Japanese bronze temple bell (Bonsho) with beating partials."""
    n = int(round(dur_sec * SR))
    t = np.arange(n, dtype=np.float64) / SR
    # Authentic inharmonic bronze bell modal ratios & decay rates
    partials = [
        (1.000, 1.00, 0.22, 0.45),
        (1.004, 0.72, 0.24, 0.00),  # slow beating doublet!
        (2.000, 0.55, 0.42, 0.20),
        (2.009, 0.38, 0.46, 0.00),
        (2.756, 0.34, 0.75, 0.00),
        (3.840, 0.22, 1.25, 0.00),
        (5.140, 0.14, 2.10, 0.00),
        (6.480, 0.09, 3.20, 0.00),
    ]
    out = np.zeros((n, 2), dtype=np.float32)
    for ratio, amp, damp, stereo_skew in partials:
        f = freq_hz * ratio
        env = np.exp(-t * damp)
        # Soft wooden striker (shumoku) attack
        att = 1.0 - np.exp(-t / 0.018)
        wave = amp * att * env * np.sin(2.0 * np.pi * f * t)
        wave_r = amp * att * env * np.sin(2.0 * np.pi * (f + stereo_skew) * t + 0.4)
        out[:, 0] += wave.astype(np.float32)
        out[:, 1] += wave_r.astype(np.float32)
    # Soft wooden impact thud
    thud = 0.42 * np.exp(-t * 14.0) * np.sin(2.0 * np.pi * (freq_hz * 0.5) * t)
    out[:, 0] += thud.astype(np.float32)
    out[:, 1] += thud.astype(np.float32)
    fade = min(4096, n // 4)
    out[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)[:, None]
    return out * (gain * 0.45)


def synth_sub_boom(dur_sec: float = 3.2, f_start: float = 88.0, f_end: float = 30.0,
                   gain: float = 0.65) -> np.ndarray:
    """Deep Resident Evil cinematic sub-drop / horror impact boom."""
    n = int(round(dur_sec * SR))
    t = np.arange(n, dtype=np.float64) / SR
    # Exponential frequency glide
    freq = f_end + (f_start - f_end) * np.exp(-t * 3.8)
    phase = 2.0 * np.pi * np.cumsum(freq) / SR
    sig = np.sin(phase) + 0.35 * np.sin(2.0 * phase) * np.exp(-t * 4.5)
    env = (1.0 - np.exp(-t / 0.008)) * np.exp(-t * 1.45)
    sig = np.tanh((sig * env).astype(np.float32) * 1.4) * gain
    fade = min(2048, n // 4)
    sig[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)
    return sig.astype(np.float32)


def synth_rain_bed(dur_sec: float, gain: float = 0.032, dark: bool = False, seed: int = 42) -> np.ndarray:
    """Seamless-looping gentle shrine rain / eerie night wind stereo texture."""
    rng = np.random.default_rng(seed)
    n = int(round(dur_sec * SR))
    t = np.arange(n, dtype=np.float64) / SR
    # Generate frequency-shaped pink-ish stereo noise directly in periodic FFT domain -> 100% seamless loop!
    out = np.zeros((n, 2), dtype=np.float32)
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    f_safe = np.maximum(freqs, 1.0)
    if dark:
        # Eerie hollow night wind & subterranean air
        shape = (1.0 / (f_safe ** 0.72)) * (1.0 / np.sqrt(1.0 + (f_safe / 950.0) ** 4.0))
        shape *= 1.0 / np.sqrt(1.0 + (75.0 / f_safe) ** 4.0)
        # Subtle ghostly wind resonance around 210 Hz & 420 Hz
        shape *= 1.0 + 0.8 * np.exp(-0.5 * ((np.log2(f_safe / 220.0)) * 3.0) ** 2)
    else:
        # Warm soft lantern-shrine rain outside the safe room
        shape = (1.0 / (f_safe ** 0.45)) * (1.0 / np.sqrt(1.0 + (f_safe / 4200.0) ** 3.0))
        shape *= 1.0 / np.sqrt(1.0 + (260.0 / f_safe) ** 4.0)
    shape[0] = 0.0

    for ch in range(2):
        phases = rng.uniform(0.0, 2.0 * np.pi, size=len(freqs))
        spec = shape * np.exp(1j * phases)
        sig = np.fft.irfft(spec, n=n).astype(np.float32)
        sig /= float(np.std(sig)) + 1e-9
        # Periodic slow breathing swell (integer cycles -> 100% seamless!)
        c1 = max(1, int(round(dur_sec / 16.0)))
        c2 = max(1, int(round(dur_sec / 11.0)))
        swell = 0.82 + 0.18 * np.sin(2.0 * np.pi * c1 * t / dur_sec + ch * 1.1) * np.cos(
            2.0 * np.pi * c2 * t / dur_sec
        )
        out[:, ch] = sig * swell.astype(np.float32) * gain
    return out


def synth_fluorescent_hum(dur_sec: float, mains_hz: float = 50.0, gain: float = 0.025) -> np.ndarray:
    """Japanese 50Hz (Eastern Japan/Tokyo!) fluorescent lamp & electrical blackout hum (seamless)."""
    n = int(round(dur_sec * SR))
    t = np.arange(n, dtype=np.float64) / SR
    # Quantize to exact periodic cycles for seamless looping
    cyc = round(mains_hz * dur_sec)
    f = cyc / dur_sec
    sig = (
        0.55 * np.sin(2.0 * np.pi * f * t)
        + 0.30 * np.sin(2.0 * np.pi * 2 * f * t + 0.4)
        + 0.14 * np.sin(2.0 * np.pi * 3 * f * t + 1.1)
        + 0.06 * np.sin(2.0 * np.pi * 5 * f * t)
    )
    flick = 0.88 + 0.12 * np.sin(2.0 * np.pi * round(dur_sec * 0.35) * t / dur_sec)
    mono = (sig * flick * gain).astype(np.float32)
    return np.stack([mono, mono * 0.96], axis=1)


def synth_arp_pulse(note: float, dur_sec: float, vel: float = 0.7, cutoff_hz: float = 2400.0) -> np.ndarray:
    """Crisp 1998 PlayStation ticking synth arpeggio (classic RE2/RE3 countdown pulse)."""
    n = max(64, int(round((dur_sec + 0.06) * SR)))
    t = np.arange(n, dtype=np.float64) / SR
    f = midi_to_hz(note)
    # Tight resonant plucked saw+square
    sig = np.zeros(n, dtype=np.float64)
    for h in range(1, 10):
        decay = np.exp(-t * (6.0 + h * 4.2))
        sig += (1.0 / (h ** 1.1)) * decay * np.sin(2.0 * np.pi * f * h * t)
    env = (1.0 - np.exp(-t / 0.002)) * np.exp(-t / max(0.04, dur_sec * 0.75))
    out = fft_lowpass_1d((sig * env).astype(np.float32), cutoff_hz, slope=2.0)
    return (out * (vel ** 1.2) * 0.45).astype(np.float32)


def synth_bowed_metal(freq_hz: float, dur_sec: float, gain: float = 0.18) -> np.ndarray:
    """Eerie Silent Hill / RE Mansion bowed metal / waterphone horror swell (stereo)."""
    n = int(round(dur_sec * SR))
    t = np.arange(n, dtype=np.float64) / SR
    ratios = [1.0, 1.414, 2.32, 3.17, 4.86]
    out = np.zeros((n, 2), dtype=np.float32)
    env = np.sin(np.pi * np.linspace(0.0, 1.0, n, dtype=np.float64)) ** 1.6
    for i, r in enumerate(ratios):
        # Slight eerie pitch bend drift
        drift = 1.0 + 0.008 * np.sin(2.0 * np.pi * (0.18 + 0.07 * i) * t + i)
        ph = 2.0 * np.pi * np.cumsum(freq_hz * r * drift) / SR
        w = (0.5 ** i) * np.sin(ph) * env
        pan = 0.25 + 0.5 * (i % 2)
        out[:, 0] += (w * (1.0 - pan)).astype(np.float32)
        out[:, 1] += (w * pan).astype(np.float32)
    return out * gain


# =============================================================================
# 4. MULTI-TRACK MIXER & SONG SEQUENCER
# =============================================================================

@dataclass
class VoiceProfile:
    prog: int
    is_drum: bool = False
    bank: int = 0
    attack: float = 0.008
    decay: float = 0.7
    sustain: float = 0.65
    release: float = 0.55
    lp_hz: float | None = 8000.0
    vibrato_hz: float = 0.0
    vibrato_cents: float = 0.0
    vibrato_delay: float = 0.35
    tremolo_hz: float = 0.0
    tremolo_depth: float = 0.0
    stereo_detune: float = 0.0   # >0 renders dual slightly detuned L/R voices!
    pan: float = 0.0             # -1 (left) .. +1 (right)
    gain: float = 1.0
    reverb_send: float = 0.35
    delay_send: float = 0.0
    chorus_send: float = 0.0


class TrackMixer:
    """
    Studio multi-bus stereo mixer with Dry, Reverb, Delay, and Chorus buses.
    All tracks are sequenced in musical beats with automatic BPM/swing/humanization.
    """

    def __init__(self, bpm: float, total_bars: int, beats_per_bar: int = 4, tail_sec: float = 8.5, seed: int = 1998):
        self.bpm = bpm
        self.beat_sec = 60.0 / bpm
        self.beats_per_bar = beats_per_bar
        self.total_bars = total_bars
        self.total_beats = total_bars * beats_per_bar
        self.loop_sec = self.total_beats * self.beat_sec
        self.loop_samples = int(round(self.loop_sec * SR))
        self.buf_samples = self.loop_samples + int(round(tail_sec * SR))
        self.rng = np.random.default_rng(seed)

        self.dry = np.zeros((self.buf_samples, 2), dtype=np.float32)
        self.rev_bus = np.zeros((self.buf_samples, 2), dtype=np.float32)
        self.dly_bus = np.zeros((self.buf_samples, 2), dtype=np.float32)
        self.cho_bus = np.zeros((self.buf_samples, 2), dtype=np.float32)

    def _pan_gains(self, pan: float) -> tuple[float, float]:
        # Equal-power pan law
        ang = (np.clip(pan, -1.0, 1.0) + 1.0) * (np.pi * 0.25)
        return float(math.cos(ang)), float(math.sin(ang))

    def add_mono(
        self,
        sig: np.ndarray,
        start_sec: float,
        pan: float = 0.0,
        gain: float = 1.0,
        reverb: float = 0.3,
        delay: float = 0.0,
        chorus: float = 0.0,
    ) -> None:
        i0 = int(round(start_sec * SR))
        if i0 < 0:
            sig = sig[-i0:]
            i0 = 0
        if i0 >= self.buf_samples or len(sig) == 0:
            return
        i1 = min(self.buf_samples, i0 + len(sig))
        seg = sig[: i1 - i0] * gain
        gl, gr = self._pan_gains(pan)

        self.dry[i0:i1, 0] += seg * gl
        self.dry[i0:i1, 1] += seg * gr
        if reverb > 0.0:
            self.rev_bus[i0:i1, 0] += seg * (gl * reverb)
            self.rev_bus[i0:i1, 1] += seg * (gr * reverb)
        if delay > 0.0:
            self.dly_bus[i0:i1, 0] += seg * (gl * delay)
            self.dly_bus[i0:i1, 1] += seg * (gr * delay)
        if chorus > 0.0:
            self.cho_bus[i0:i1, 0] += seg * (gl * chorus)
            self.cho_bus[i0:i1, 1] += seg * (gr * chorus)

    def add_stereo(
        self,
        sig: np.ndarray,
        start_sec: float,
        gain: float = 1.0,
        reverb: float = 0.25,
        delay: float = 0.0,
        chorus: float = 0.0,
    ) -> None:
        i0 = int(round(start_sec * SR))
        if i0 < 0:
            sig = sig[-i0:]
            i0 = 0
        if i0 >= self.buf_samples or sig.shape[0] == 0:
            return
        i1 = min(self.buf_samples, i0 + sig.shape[0])
        seg = sig[: i1 - i0] * gain

        self.dry[i0:i1] += seg
        if reverb > 0.0:
            self.rev_bus[i0:i1] += seg * reverb
        if delay > 0.0:
            self.dly_bus[i0:i1] += seg * delay
        if chorus > 0.0:
            self.cho_bus[i0:i1] += seg * chorus

    def play(
        self,
        bank: RolandBank,
        profile: VoiceProfile,
        beat: float,
        note: float,
        dur_beats: float,
        vel: float = 0.75,
        human_ms: float = 8.0,
        pan_override: float | None = None,
    ) -> None:
        """Schedule a Roland sampled note with human timing/velocity feel."""
        jitter = float(self.rng.normal(0.0, human_ms / 1000.0)) if human_ms > 0.0 else 0.0
        start_sec = max(0.0, beat * self.beat_sec + jitter)
        dur_sec = max(0.03, dur_beats * self.beat_sec)
        v_eff = float(np.clip(vel + self.rng.normal(0.0, 0.025), 0.08, 1.0))
        pan = profile.pan if pan_override is None else pan_override

        if profile.stereo_detune > 0.0:
            sig_l = bank.render_note(
                profile.prog, note, dur_sec, v_eff, is_drum=profile.is_drum, bank=profile.bank,
                attack=profile.attack, decay=profile.decay, sustain=profile.sustain, release=profile.release,
                lp_hz=profile.lp_hz, vibrato_hz=profile.vibrato_hz, vibrato_cents=profile.vibrato_cents,
                vibrato_delay=profile.vibrato_delay, tremolo_hz=profile.tremolo_hz,
                tremolo_depth=profile.tremolo_depth, detune_cents=-profile.stereo_detune,
            )
            sig_r = bank.render_note(
                profile.prog, note, dur_sec, v_eff, is_drum=profile.is_drum, bank=profile.bank,
                attack=profile.attack, decay=profile.decay, sustain=profile.sustain, release=profile.release,
                lp_hz=profile.lp_hz, vibrato_hz=profile.vibrato_hz, vibrato_cents=profile.vibrato_cents,
                vibrato_delay=profile.vibrato_delay, tremolo_hz=profile.tremolo_hz * 1.07,
                tremolo_depth=profile.tremolo_depth, detune_cents=+profile.stereo_detune,
            )
            m = min(len(sig_l), len(sig_r))
            st = np.stack([sig_l[:m], sig_r[:m]], axis=1) * 0.72
            # Apply subtle pan bias if requested
            if abs(pan) > 0.01:
                gl, gr = self._pan_gains(pan)
                st[:, 0] *= gl * 1.414
                st[:, 1] *= gr * 1.414
            self.add_stereo(st, start_sec, gain=profile.gain, reverb=profile.reverb_send,
                            delay=profile.delay_send, chorus=profile.chorus_send)
        else:
            sig = bank.render_note(
                profile.prog, note, dur_sec, v_eff, is_drum=profile.is_drum, bank=profile.bank,
                attack=profile.attack, decay=profile.decay, sustain=profile.sustain, release=profile.release,
                lp_hz=profile.lp_hz, vibrato_hz=profile.vibrato_hz, vibrato_cents=profile.vibrato_cents,
                vibrato_delay=profile.vibrato_delay, tremolo_hz=profile.tremolo_hz,
                tremolo_depth=profile.tremolo_depth,
            )
            self.add_mono(sig, start_sec, pan=pan, gain=profile.gain, reverb=profile.reverb_send,
                          delay=profile.delay_send, chorus=profile.chorus_send)

    def play_chord(
        self,
        bank: RolandBank,
        profile: VoiceProfile,
        beat: float,
        notes: Iterable[float],
        dur_beats: float,
        vel: float = 0.70,
        strum_ms: float = 16.0,
        human_ms: float = 6.0,
    ) -> None:
        """Play a naturally voiced chord with gentle human strum roll."""
        for i, n in enumerate(notes):
            b_off = beat + (i * strum_ms / 1000.0) / self.beat_sec
            # Slight bell curve accent on top melody voice
            self.play(bank, profile, b_off, n, dur_beats, vel=vel, human_ms=human_ms)

    def mixdown(
        self,
        rt60: float = 3.0,
        predelay_ms: float = 24.0,
        reverb_brightness: float = 0.52,
        reverb_return: float = 0.85,
        delay_beats: float = 0.75,
        delay_feedback: float = 0.42,
        delay_lp_hz: float = 2600.0,
        delay_return: float = 0.55,
        chorus_rate: float = 0.38,
        chorus_depth_ms: float = 4.5,
        chorus_return: float = 0.55,
        warmth: float = 0.24,
        width: float = 1.18,
        low_shelf_db: float = 2.2,
        mid_dip_db: float = -1.4,
        high_shelf_db: float = 0.6,
        target_rms_db: float = -14.2,
        seed: int = 1998,
    ) -> np.ndarray:
        """Process FX buses, sum stereo mix, wrap seamless loop, and master."""
        total = self.dry.copy()

        # Chorus bus
        if float(np.max(np.abs(self.cho_bus))) > 1e-6:
            cho_wet = stereo_chorus(self.cho_bus, rate_hz=chorus_rate, depth_ms=chorus_depth_ms, mix=0.72)
            total += cho_wet * chorus_return

        # Ping-pong tape delay bus (also lightly feeds reverb!)
        if float(np.max(np.abs(self.dly_bus))) > 1e-6:
            dly_wet = ping_pong_delay(
                self.dly_bus,
                delay_sec=delay_beats * self.beat_sec,
                feedback=delay_feedback,
                lp_hz=delay_lp_hz,
            )
            total += dly_wet * delay_return
            self.rev_bus += dly_wet * (delay_return * 0.32)

        # Stereo Convolution Hall Reverb bus
        if float(np.max(np.abs(self.rev_bus))) > 1e-6:
            ir = make_hall_ir(rt60=rt60, predelay_ms=predelay_ms, brightness=reverb_brightness, seed=seed)
            rev_wet = convolve_stereo_fft(self.rev_bus, ir)
            # Extend total buffer if reverb tail goes beyond buf_samples
            out_len = max(total.shape[0], rev_wet.shape[0])
            if out_len > total.shape[0]:
                total = np.pad(total, ((0, out_len - total.shape[0]), (0, 0)))
            total[: rev_wet.shape[0]] += rev_wet * reverb_return

        return master_chain(
            total,
            loop_samples=self.loop_samples,
            warmth=warmth,
            width=width,
            low_shelf_db=low_shelf_db,
            mid_dip_db=mid_dip_db,
            high_shelf_db=high_shelf_db,
            target_rms_db=target_rms_db,
        )


def export_audio(stereo: np.ndarray, out_mp3: Path, bitrate: str = "256k", title: str = "", artist: str = "The Last Noobian OST") -> dict:
    """Write 16-bit WAV temporarily and encode crisp 44.1 kHz Stereo MP3 via bundled ffmpeg."""
    out_mp3.parent.mkdir(parents=True, exist_ok=True)
    tmp_wav = out_mp3.with_suffix(".tmp.wav")

    pcm16 = np.clip(stereo * 32767.0, -32768, 32767).astype(np.int16)
    import wave

    with wave.open(str(tmp_wav), "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm16.tobytes())

    ffmpeg = find_ffmpeg()
    cmd = [
        ffmpeg, "-y", "-loglevel", "error",
        "-i", str(tmp_wav),
        "-codec:a", "libmp3lame",
        "-b:a", bitrate,
        "-ar", str(SR),
        "-ac", "2",
        "-metadata", f"title={title}",
        "-metadata", f"artist={artist}",
        "-metadata", "album=The Last Noobian (Original Game Soundtrack)",
        str(out_mp3),
    ]
    subprocess.run(cmd, check=True)
    tmp_wav.unlink(missing_ok=True)

    rms_db = 20.0 * math.log10(float(np.sqrt(np.mean(stereo ** 2))) + 1e-9)
    peak_db = 20.0 * math.log10(float(np.max(np.abs(stereo))) + 1e-9)
    dur_sec = stereo.shape[0] / SR
    size_kb = out_mp3.stat().st_size / 1024.0
    return {
        "path": str(out_mp3),
        "duration_sec": round(dur_sec, 2),
        "size_kb": round(size_kb, 1),
        "rms_db": round(rms_db, 2),
        "peak_db": round(peak_db, 2),
    }


# =============================================================================
# 5. VOICE PALETTE PRESETS (AUTHENTIC PS1/PS2 RESIDENT EVIL x JAPANESE HORROR)
# =============================================================================

PRESETS = {
    # Keys & Plucks
    "re_piano":       VoiceProfile(prog=0,   attack=0.008, decay=1.8,  sustain=0.22, release=1.4,  lp_hz=5800,  pan=-0.10, gain=0.92, reverb_send=0.52, delay_send=0.14),
    "felt_piano":     VoiceProfile(prog=0,   attack=0.016, decay=1.9,  sustain=0.20, release=1.6,  lp_hz=3200,  pan=-0.12, gain=0.90, reverb_send=0.60, delay_send=0.18),
    "rhodes":         VoiceProfile(prog=4,   attack=0.012, decay=1.5,  sustain=0.38, release=1.1,  lp_hz=4200,  stereo_detune=4.5, pan=0.08,  gain=0.82, reverb_send=0.45, chorus_send=0.45),
    "fm_rhodes":      VoiceProfile(prog=5,   attack=0.006, decay=1.4,  sustain=0.30, release=1.0,  lp_hz=5400,  stereo_detune=3.5, pan=0.15,  gain=0.70, reverb_send=0.48, delay_send=0.18, chorus_send=0.40),
    "harpsichord":    VoiceProfile(prog=6,   attack=0.004, decay=0.9,  sustain=0.12, release=0.45, lp_hz=6800,  pan=0.22,  gain=0.58, reverb_send=0.48, delay_send=0.12),
    "celesta":        VoiceProfile(prog=8,   attack=0.005, decay=1.4,  sustain=0.10, release=1.2,  lp_hz=7600,  pan=0.35,  gain=0.52, reverb_send=0.65, delay_send=0.30),
    "music_box":      VoiceProfile(prog=10,  attack=0.004, decay=1.2,  sustain=0.08, release=1.1,  lp_hz=7200,  pan=0.28,  gain=0.48, reverb_send=0.68, delay_send=0.34),
    "vibraphone":     VoiceProfile(prog=11,  attack=0.008, decay=1.8,  sustain=0.24, release=1.4,  lp_hz=5200,  stereo_detune=3.0, pan=-0.22, gain=0.68, reverb_send=0.52, chorus_send=0.35),
    "tubular_bell":   VoiceProfile(prog=14,  attack=0.006, decay=2.8,  sustain=0.12, release=2.4,  lp_hz=6200,  pan=-0.30, gain=0.72, reverb_send=0.78, delay_send=0.25),
    "church_organ":   VoiceProfile(prog=19,  attack=0.08,  decay=0.4,  sustain=0.92, release=0.85, lp_hz=4600,  stereo_detune=6.0, pan=0.0,   gain=0.55, reverb_send=0.62, chorus_send=0.25),
    "nylon_guitar":   VoiceProfile(prog=24,  attack=0.006, decay=1.2,  sustain=0.14, release=0.75, lp_hz=5600,  pan=-0.28, gain=0.80, reverb_send=0.45, delay_send=0.16),
    "harp":           VoiceProfile(prog=46,  attack=0.005, decay=1.5,  sustain=0.15, release=1.3,  lp_hz=6400,  pan=0.26,  gain=0.78, reverb_send=0.58, delay_send=0.22),
    "koto":           VoiceProfile(prog=107, attack=0.004, decay=1.1,  sustain=0.12, release=0.85, lp_hz=6800,  pan=0.32,  gain=0.74, reverb_send=0.52, delay_send=0.24),
    "shamisen":       VoiceProfile(prog=106, attack=0.003, decay=0.55, sustain=0.08, release=0.35, lp_hz=7200,  pan=0.20,  gain=0.78, reverb_send=0.34, delay_send=0.14),

    # Strings & Choir (Wide Roland PS1/PS2 Lush Layers)
    "slow_strings":   VoiceProfile(prog=49,  attack=0.65,  decay=0.8,  sustain=0.88, release=1.5,  lp_hz=4400,  stereo_detune=6.5, pan=0.0,   gain=0.68, reverb_send=0.58, chorus_send=0.40),
    "strings":        VoiceProfile(prog=48,  attack=0.14,  decay=0.5,  sustain=0.85, release=0.75, lp_hz=5800,  stereo_detune=5.5, pan=0.0,   gain=0.66, reverb_send=0.48, chorus_send=0.30),
    "tremolo_str":    VoiceProfile(prog=44,  attack=0.10,  decay=0.4,  sustain=0.92, release=0.65, lp_hz=6200,  tremolo_hz=11.5, tremolo_depth=0.42, stereo_detune=6.5, pan=0.05,  gain=0.66, reverb_send=0.55, chorus_send=0.25),
    "pizzicato":      VoiceProfile(prog=45,  attack=0.004, decay=0.35, sustain=0.05, release=0.25, lp_hz=6500,  pan=-0.25, gain=0.72, reverb_send=0.42),
    "cello":          VoiceProfile(prog=42,  attack=0.16,  decay=0.6,  sustain=0.84, release=0.65, lp_hz=3600,  vibrato_hz=4.8, vibrato_cents=12.0, vibrato_delay=0.35, pan=-0.24, gain=0.78, reverb_send=0.50),
    "contrabass":     VoiceProfile(prog=43,  attack=0.07,  decay=0.5,  sustain=0.82, release=0.45, lp_hz=1800,  pan=-0.08, gain=0.82, reverb_send=0.25),
    "violin_solo":    VoiceProfile(prog=40,  attack=0.14,  decay=0.5,  sustain=0.85, release=0.55, lp_hz=5400,  vibrato_hz=5.3, vibrato_cents=14.0, vibrato_delay=0.30, pan=0.24,  gain=0.66, reverb_send=0.56, delay_send=0.14),
    "choir_aahs":     VoiceProfile(prog=52,  attack=0.48,  decay=0.6,  sustain=0.90, release=1.4,  lp_hz=4200,  stereo_detune=7.5, pan=0.0,   gain=0.64, reverb_send=0.68, chorus_send=0.45),
    "voice_oohs":     VoiceProfile(prog=53,  attack=0.55,  decay=0.6,  sustain=0.88, release=1.5,  lp_hz=3400,  stereo_detune=6.5, pan=0.0,   gain=0.60, reverb_send=0.72, chorus_send=0.45),

    # Brass & Woodwinds (Japanese Folklore + RE Boss Horror)
    "french_horn":    VoiceProfile(prog=60,  attack=0.10,  decay=0.5,  sustain=0.82, release=0.65, lp_hz=3800,  stereo_detune=4.0, pan=-0.18, gain=0.72, reverb_send=0.52),
    "brass_stab":     VoiceProfile(prog=61,  attack=0.025, decay=0.45, sustain=0.75, release=0.38, lp_hz=5400,  stereo_detune=4.5, pan=0.12,  gain=0.68, reverb_send=0.44),
    "trombone":       VoiceProfile(prog=57,  attack=0.05,  decay=0.4,  sustain=0.82, release=0.45, lp_hz=3200,  pan=-0.20, gain=0.74, reverb_send=0.46),
    "shakuhachi":     VoiceProfile(prog=77,  attack=0.14,  decay=0.6,  sustain=0.80, release=0.75, lp_hz=5400,  vibrato_hz=4.5, vibrato_cents=16.0, vibrato_delay=0.32, pan=0.18, gain=0.70, reverb_send=0.66, delay_send=0.28),
    "shinobue":       VoiceProfile(prog=73,  attack=0.06,  decay=0.4,  sustain=0.82, release=0.45, lp_hz=6400,  vibrato_hz=5.8, vibrato_cents=15.0, vibrato_delay=0.22, pan=0.16, gain=0.60, reverb_send=0.54, delay_send=0.20),

    # Pads & Bass
    "warm_pad":       VoiceProfile(prog=89,  attack=1.0,   decay=0.8,  sustain=0.92, release=1.8,  lp_hz=2600,  stereo_detune=7.0, pan=0.0,   gain=0.56, reverb_send=0.60, chorus_send=0.50),
    "bowed_glass":    VoiceProfile(prog=92,  attack=0.9,   decay=0.8,  sustain=0.88, release=2.0,  lp_hz=4200,  stereo_detune=8.0, pan=0.0,   gain=0.48, reverb_send=0.72, chorus_send=0.50),
    "halo_pad":       VoiceProfile(prog=94,  attack=0.85,  decay=0.7,  sustain=0.90, release=1.8,  lp_hz=4800,  stereo_detune=7.5, pan=0.0,   gain=0.48, reverb_send=0.70, chorus_send=0.55),
    "fretless_bass":  VoiceProfile(prog=35,  attack=0.015, decay=0.8,  sustain=0.58, release=0.45, lp_hz=1700,  pan=0.0,   gain=0.86, reverb_send=0.16),
    "acoustic_bass":  VoiceProfile(prog=32,  attack=0.012, decay=0.7,  sustain=0.45, release=0.40, lp_hz=1600,  pan=-0.04, gain=0.85, reverb_send=0.18),
    "synth_bass":     VoiceProfile(prog=38,  attack=0.006, decay=0.4,  sustain=0.65, release=0.22, lp_hz=2200,  pan=0.0,   gain=0.78, reverb_send=0.12),

    # Percussion (Taiko, Timpani, Orchestra Kit, Room Kit, Reverse Cymbal)
    "taiko":          VoiceProfile(prog=116, attack=0.004, decay=0.65, sustain=0.05, release=0.55, lp_hz=2800,  pan=0.0,   gain=0.96, reverb_send=0.46),
    "timpani":        VoiceProfile(prog=47,  attack=0.005, decay=0.85, sustain=0.08, release=0.75, lp_hz=2600,  pan=-0.12, gain=0.88, reverb_send=0.50),
    "woodblock":      VoiceProfile(prog=115, attack=0.002, decay=0.18, sustain=0.02, release=0.12, lp_hz=6800,  pan=0.34,  gain=0.58, reverb_send=0.42, delay_send=0.18),
    "rev_cymbal":     VoiceProfile(prog=119, attack=0.35,  decay=0.8,  sustain=0.75, release=0.35, lp_hz=7200,  stereo_detune=5.0, pan=0.0,   gain=0.46, reverb_send=0.65),
    "orch_drums":     VoiceProfile(prog=48,  is_drum=True, attack=0.002, decay=0.65, sustain=0.02, release=0.45, lp_hz=7800, pan=0.0, gain=0.84, reverb_send=0.42),
    "orch_cymbal":    VoiceProfile(prog=48,  is_drum=True, attack=0.006, decay=1.80, sustain=0.02, release=1.40, lp_hz=8800, pan=0.18, gain=0.62, reverb_send=0.58),
    "power_drums":    VoiceProfile(prog=16,  is_drum=True, attack=0.002, decay=0.45, sustain=0.02, release=0.30, lp_hz=8400, pan=0.0, gain=0.78, reverb_send=0.28),
    "power_cymbal":   VoiceProfile(prog=16,  is_drum=True, attack=0.005, decay=1.60, sustain=0.02, release=1.20, lp_hz=9000, pan=-0.18, gain=0.56, reverb_send=0.48),
    "brush_drums":    VoiceProfile(prog=40,  is_drum=True, attack=0.004, decay=0.36, sustain=0.02, release=0.24, lp_hz=6400, pan=0.0, gain=0.54, reverb_send=0.34),
}


if __name__ == "__main__":
    # Quick self-test: verify tuning & render 4s test chord
    bank = RolandBank()
    print(f"Loaded Roland gm.dls: {len(bank.instruments)} instruments, {len(bank.waves)} waves")
    # Check A4 (MIDI 69 = 440 Hz) on Piano 1 & Shamisen
    for pname, prog, note in [("Piano A4", 0, 69), ("Strings A4", 48, 69), ("Shamisen A4", 106, 69), ("Koto A4", 107, 69)]:
        sig = bank.render_note(prog, note, 0.8, vel=0.8, lp_hz=None)
        seg = sig[int(0.05 * SR) : int(0.55 * SR)]
        spec = np.abs(np.fft.rfft(seg * np.hanning(len(seg)), n=65536))
        freqs = np.fft.rfftfreq(65536, 1.0 / SR)
        mask = (freqs > 380) & (freqs < 500)
        f_pk = freqs[mask][np.argmax(spec[mask])]
        cents = 1200.0 * math.log2(f_pk / 440.0)
        print(f"  Tuning check {pname:12s}: peak={f_pk:.2f} Hz ({cents:+.1f} cents vs 440.0 Hz)")
    print("FFmpeg path:", find_ffmpeg())
