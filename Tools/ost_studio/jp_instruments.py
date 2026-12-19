"""
Authentic Traditional Japanese Instrument (Wagakki) Physical Synthesis Library
& Jo-Ha-Kyu (序破急) Continuous Tempo-Acceleration Engine for The Last Noobian.

Physically synthesized wagakki instruments researched for Japanese horror & Gagaku/Noh:
  1. Sho (笙) — 17-pipe mouth organ playing traditional Aitake (合竹) vertical clusters
  2. Biwa (琵琶) — Waveguide plucked lute with nonlinear Sawari (障り) fret buzz + bachi slap
  3. Hichiriki (篳篥) — Cylindrical double-reed oboe with Embai (塩梅) pitch glides & formants
  4. Nohkan (能管) — Transverse bamboo Noh flute with nodo non-harmonic overtones & hishigi shrieks
  5. Kotsuzumi (小鼓) — Noh hourglass shoulder drum with cord-squeeze pitch bend
  6. Otsuzumi (大鼓) — Fire-dried high-tension hip drum sharp cracking transient
  7. Hyoshigi (拍子木) — Oak/sakura hardwood clappers + Kabuki Kizami accelerating patterns
  8. Kagura-suzu (神楽鈴) — Three-tier Shinto shrine maiden bronze bell wand
  9. Orin (おりん) — Buddhist altar singing bowl with beating bronze partials
 10. Shime-daiko (締め太鼓) — Tight-laced high-tension drum (skin 'don' + wooden rim 'ka')
 11. Kane / Atarigane (鉦) — Piercing flat bronze festival/battle gong bell
 12. Koto Oshide (箏 押し手) — Plucked string with left-hand post-pluck pitch press bend
"""

from __future__ import annotations

import math
from dataclasses import dataclass
from typing import Iterable

import numpy as np

from engine import SR, RolandBank, TrackMixer, VoiceProfile, fft_lowpass_1d, midi_to_hz


# =============================================================================
# 1. JO-HA-KYU (序破急) CONTINUOUS TEMPO-ACCELERATION MAP
# =============================================================================

class TempoMap:
    """
    Maps musical beat positions to exact wall-clock seconds across piecewise-linear
    BPM segments (supports smooth continuous accelerando / ritardando!).

    segments: list of (beat_pos, bpm) control points sorted by beat_pos.
              BPM interpolates linearly between adjacent control points.
    """

    def __init__(self, segments: list[tuple[float, float]]):
        assert len(segments) >= 1
        self.pts = sorted(segments, key=lambda x: x[0])
        # Precompute exact cumulative wall-clock times at each control beat
        # For linear BPM(b) = b0 + k*(b - x0), integral(60 / BPM(b) db) =
        #   (60 / k) * ln(b1 / b0)  if b1 != b0 else  60 * (x1 - x0) / b0
        self.times = [0.0]
        for i in range(len(self.pts) - 1):
            x0, r0 = self.pts[i]
            x1, r1 = self.pts[i + 1]
            dt = self._seg_dt(x0, r0, x1, r1, x1 - x0)
            self.times.append(self.times[-1] + dt)

    @staticmethod
    def _seg_dt(x0: float, r0: float, x1: float, r1: float, db: float) -> float:
        if db <= 0.0:
            return 0.0
        span = max(1e-9, x1 - x0)
        r_end = r0 + (r1 - r0) * (db / span)
        if abs(r_end - r0) < 1e-5:
            return 60.0 * db / r0
        k = (r1 - r0) / span
        return (60.0 / k) * math.log(r_end / r0)

    def beat_to_sec(self, beat: float) -> float:
        if beat <= self.pts[0][0]:
            return 0.0
        for i in range(len(self.pts) - 1):
            x0, r0 = self.pts[i]
            x1, r1 = self.pts[i + 1]
            if beat <= x1:
                return self.times[i] + self._seg_dt(x0, r0, x1, r1, beat - x0)
        x_last, r_last = self.pts[-1]
        return self.times[-1] + 60.0 * (beat - x_last) / r_last

    def bpm_at(self, beat: float) -> float:
        if beat <= self.pts[0][0]:
            return self.pts[0][1]
        for i in range(len(self.pts) - 1):
            x0, r0 = self.pts[i]
            x1, r1 = self.pts[i + 1]
            if beat <= x1:
                frac = (beat - x0) / max(1e-9, x1 - x0)
                return r0 + (r1 - r0) * frac
        return self.pts[-1][1]

    def dur_sec(self, beat: float, dur_beats: float) -> float:
        return max(0.025, self.beat_to_sec(beat + dur_beats) - self.beat_to_sec(beat))


class DynamicMixer(TrackMixer):
    """
    TrackMixer upgraded with a continuous Jo-Ha-Kyu TempoMap and exact duration control
    (supports exact 60.0s Extraction, exact 20.0s Downed, and seamless-looping tracks).
    """

    def __init__(
        self,
        tempo_map: TempoMap,
        total_beats: float,
        tail_sec: float = 8.5,
        exact_sec: float | None = None,
        seed: int = 1998,
    ):
        self.tmap = tempo_map
        raw_sec = tempo_map.beat_to_sec(total_beats)
        # If an exact target duration (e.g. 60.0s or 20.0s) is specified, scale time cleanly!
        self.time_scale = (exact_sec / raw_sec) if (exact_sec is not None and raw_sec > 0.0) else 1.0
        loop_sec = exact_sec if exact_sec is not None else raw_sec
        avg_bpm = 60.0 * total_beats / max(1e-6, loop_sec)

        # Initialize parent with matching sample length
        super().__init__(bpm=avg_bpm, total_bars=1, beats_per_bar=4, tail_sec=tail_sec, seed=seed)
        self.total_beats = total_beats
        self.loop_sec = loop_sec
        self.loop_samples = int(round(loop_sec * SR))
        self.buf_samples = self.loop_samples + int(round(tail_sec * SR))
        self.dry = np.zeros((self.buf_samples, 2), dtype=np.float32)
        self.rev_bus = np.zeros((self.buf_samples, 2), dtype=np.float32)
        self.dly_bus = np.zeros((self.buf_samples, 2), dtype=np.float32)
        self.cho_bus = np.zeros((self.buf_samples, 2), dtype=np.float32)

    def b2s(self, beat: float) -> float:
        return self.tmap.beat_to_sec(beat) * self.time_scale

    def d2s(self, beat: float, dur_beats: float) -> float:
        return self.tmap.dur_sec(beat, dur_beats) * self.time_scale

    def play(
        self,
        bank: RolandBank,
        profile: VoiceProfile,
        beat: float,
        note: float,
        dur_beats: float,
        vel: float = 0.75,
        human_ms: float = 7.0,
        pan_override: float | None = None,
    ) -> None:
        jitter = float(self.rng.normal(0.0, human_ms / 1000.0)) if human_ms > 0.0 else 0.0
        start_sec = max(0.0, self.b2s(beat) + jitter)
        dur_sec = max(0.03, self.d2s(beat, dur_beats))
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
        strum_ms: float = 14.0,
        human_ms: float = 5.0,
    ) -> None:
        bpm_now = self.tmap.bpm_at(beat)
        b_sec = (60.0 / bpm_now) * self.time_scale
        for i, n in enumerate(notes):
            b_off = beat + (i * strum_ms / 1000.0) / max(1e-4, b_sec)
            self.play(bank, profile, b_off, n, dur_beats, vel=vel, human_ms=human_ms)

    def mixdown_oneshot(
        self,
        rt60: float = 2.6,
        predelay_ms: float = 20.0,
        reverb_brightness: float = 0.54,
        reverb_return: float = 0.78,
        delay_sec: float = 0.32,
        delay_feedback: float = 0.34,
        delay_lp_hz: float = 2800.0,
        delay_return: float = 0.38,
        chorus_rate: float = 0.42,
        chorus_depth_ms: float = 4.2,
        chorus_return: float = 0.46,
        warmth: float = 0.28,
        width: float = 1.20,
        low_shelf_db: float = 2.6,
        mid_dip_db: float = -1.5,
        high_shelf_db: float = 0.8,
        target_rms_db: float = -13.0,
        fade_out_sec: float = 0.8,
        seed: int = 1998,
    ) -> np.ndarray:
        """
        Master a non-looping exact-duration cue (like 60s Extraction or 20s Downed):
        does NOT wrap tail into start (preserves crisp dramatic opening & ending!).
        """
        from engine import convolve_stereo_fft, fft_eq_stereo, make_hall_ir, ping_pong_delay, stereo_chorus

        total = self.dry.copy()
        if float(np.max(np.abs(self.cho_bus))) > 1e-6:
            total += stereo_chorus(self.cho_bus, rate_hz=chorus_rate, depth_ms=chorus_depth_ms, mix=0.70) * chorus_return
        if float(np.max(np.abs(self.dly_bus))) > 1e-6:
            dly = ping_pong_delay(self.dly_bus, delay_sec=delay_sec, feedback=delay_feedback, lp_hz=delay_lp_hz)
            total += dly * delay_return
            self.rev_bus += dly * (delay_return * 0.30)
        if float(np.max(np.abs(self.rev_bus))) > 1e-6:
            ir = make_hall_ir(rt60=rt60, predelay_ms=predelay_ms, brightness=reverb_brightness, seed=seed)
            rev = convolve_stereo_fft(self.rev_bus, ir)
            m = min(total.shape[0], rev.shape[0])
            total[:m] += rev[:m] * reverb_return

        # Crop to exact target duration (no wrap-around into 0:00!)
        out = total[: self.loop_samples].copy()
        out = fft_eq_stereo(
            out,
            hp_hz=28.0, lp_hz=15500.0,
            low_shelf_db=low_shelf_db, low_shelf_hz=115.0,
            mid_dip_db=mid_dip_db, mid_dip_hz=330.0, mid_q=1.15,
            high_shelf_db=high_shelf_db, high_shelf_hz=6000.0,
        )
        mid = 0.5 * (out[:, 0] + out[:, 1])
        side = 0.5 * (out[:, 0] - out[:, 1]) * width
        out[:, 0] = mid + side
        out[:, 1] = mid - side

        rms = float(np.sqrt(np.mean(out ** 2))) + 1e-9
        gain = min((10.0 ** (target_rms_db / 20.0)) / rms, 4.5)
        out *= gain

        if warmth > 0.0:
            drive = 1.0 + warmth * 2.1
            out = (np.tanh(out * drive) / np.tanh(drive)).astype(np.float32)

        # Lookahead limiter (-1.0 dBFS)
        ceiling = 0.891
        abs_pk = np.maximum(np.abs(out[:, 0]), np.abs(out[:, 1]))
        over = np.maximum(abs_pk / ceiling, 1.0)
        if float(np.max(over)) > 1.0:
            blk = 512
            pad = (-len(over)) % blk
            ov_p = np.pad(over, (0, pad), mode="edge")
            bmax = ov_p.reshape(-1, blk).max(axis=1)
            for i in range(1, len(bmax)):
                bmax[i] = max(bmax[i], 1.0 + (bmax[i - 1] - 1.0) * 0.86)
            for i in range(len(bmax) - 2, -1, -1):
                bmax[i] = max(bmax[i], 1.0 + (bmax[i + 1] - 1.0) * 0.72)
            eg = 1.0 / np.repeat(bmax, blk)[: len(over)]
            eg = np.convolve(eg, np.ones(128, dtype=np.float32) / 128.0, mode="same").astype(np.float32)
            out *= eg[:, None]
            pk = float(np.max(np.abs(out)))
            if pk > ceiling:
                out *= ceiling / pk

        # Clean micro fade-in (15 ms) and smooth natural ending fade-out
        fi = min(int(0.015 * SR), out.shape[0] // 4)
        out[:fi] *= np.linspace(0.0, 1.0, fi, dtype=np.float32)[:, None]
        fo = min(int(fade_out_sec * SR), out.shape[0] // 3)
        if fo > 32:
            out[-fo:] *= (np.linspace(1.0, 0.0, fo, dtype=np.float32) ** 1.4)[:, None]
        out -= np.mean(out, axis=0, keepdims=True)
        return np.clip(out, -0.95, 0.95).astype(np.float32)


# =============================================================================
# 2. AUTHENTIC JAPANESE TRADITIONAL INSTRUMENTS (WAGAKKI) SYNTHESIZERS
# =============================================================================

# Authentic Gagaku Sho Aitake (合竹) vertical cluster voicings (MIDI notes)
AITAKE = {
    "ichi_d":   [62, 69, 74, 76, 79, 81],      # Ichikotsu-style D open shrine cluster
    "insen_d":  [62, 63, 69, 74, 75, 79],      # Dark In-Sen D-Eb-A cluster (chilling!)
    "iwato_d":  [62, 63, 68, 72, 74, 75],      # Cursed Iwato D-Eb-Ab-C cluster (pure horror!)
    "hyojo_e":  [64, 66, 71, 74, 76, 78],      # Hyojo E Gagaku cluster
    "hira_e":   [64, 65, 71, 72, 76, 79],      # Dark Hirajoshi/Phrygian E-F-B-C horror cluster
    "oshiki_a": [69, 71, 74, 76, 79, 81],      # Oshiki A shrine cluster (heavenly / Gacha!)
    "iwato_a":  [69, 70, 75, 76, 81, 82],      # A-Bb-Eb-E nightmare blackout cluster!
    "shogun_c": [60, 61, 67, 72, 73, 75],      # C-Db-G-Eb Shogun omen cluster
    "tengu_fs": [66, 67, 73, 76, 78, 79],      # F#-G-C#-E Storm Lord tempest cluster
    "evac_f":   [65, 67, 72, 73, 77, 80],      # F-G-C-Db urgent shrine alarm cluster
}


def synth_sho_aitake(
    chord_midi: Iterable[float],
    dur_sec: float,
    attack: float = 1.6,
    release: float = 2.0,
    gain: float = 0.24,
    brightness: float = 0.65,
    breath_cycles: float = 1.0,
    seed: int = 17,
) -> np.ndarray:
    """
    Sho (笙) 17-pipe Japanese free-reed mouth organ playing an Aitake cluster.
    Features bi-directional inhale/exhale breath swell, metallic copper-reed harmonics,
    gentle reed flutter, and stereo bamboo pipe spread. Returns stereo (N, 2).
    """
    rng = np.random.default_rng(seed)
    notes = list(chord_midi)
    total = dur_sec + release
    n = max(64, int(round(total * SR)))
    t = np.arange(n, dtype=np.float64) / SR
    out = np.zeros((n, 2), dtype=np.float32)

    # Free-reed harmonic profile (strong fundamental, bright 2nd/3rd/5th/7th nasal sheen)
    harm_amps = [1.00, 0.62, 0.48, 0.26, 0.30 * brightness, 0.14 * brightness, 0.16 * brightness, 0.08 * brightness]

    for idx, m in enumerate(notes):
        f0 = midi_to_hz(m) * (2.0 ** (rng.uniform(-3.5, 3.5) / 1200.0))
        # Subtle acoustic reed flutter
        flutter_hz = rng.uniform(3.2, 4.8)
        flutter = 1.0 + 0.0018 * np.sin(2.0 * np.pi * flutter_hz * t + rng.uniform(0, 6.28))
        ph = 2.0 * np.pi * np.cumsum(f0 * flutter) / SR
        pipe = np.zeros(n, dtype=np.float64)
        for h, ha in enumerate(harm_amps, start=1):
            if f0 * h < SR * 0.42:
                pipe += ha * np.sin(h * ph + rng.uniform(0, 6.28))
        # Spread bamboo pipes across stereo image
        pan = -0.58 + 1.16 * (idx / max(1, len(notes) - 1))
        ang = (pan + 1.0) * (np.pi * 0.25)
        out[:, 0] += (pipe * math.cos(ang)).astype(np.float32)
        out[:, 1] += (pipe * math.sin(ang)).astype(np.float32)

    # Soft airy breath hiss filtered around 2.5 kHz
    air = fft_lowpass_1d(rng.standard_normal(n).astype(np.float32), 3400.0, slope=2.0)
    air = air - fft_lowpass_1d(air, 1100.0, slope=2.0)
    out[:, 0] += air * 0.055
    out[:, 1] += np.roll(air, 97) * 0.055

    # Inhale/exhale breath swell envelope (characteristic continuous sho crescendo-diminuendo!)
    env = np.ones(n, dtype=np.float32)
    na = min(n, max(1, int(round(attack * SR))))
    env[:na] = 0.5 - 0.5 * np.cos(np.pi * np.linspace(0.0, 1.0, na, dtype=np.float32))
    nh = min(n, int(round(dur_sec * SR)))
    if n > nh:
        nr = n - nh
        env[nh:] = env[nh - 1] * np.exp(-3.8 * np.linspace(0.0, 1.0, nr, dtype=np.float32))
        fade = min(128, nr)
        env[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)

    breath = (0.76 + 0.24 * np.sin(2.0 * np.pi * (breath_cycles / max(0.5, dur_sec)) * t - 0.8)).astype(np.float32)
    scale = (gain * 0.24) / max(1.0, math.sqrt(len(notes)))
    out[:, 0] = fft_lowpass_1d(out[:, 0], 5400.0 + 2600.0 * brightness, slope=2.0) * env * breath * scale
    out[:, 1] = fft_lowpass_1d(out[:, 1], 5400.0 + 2600.0 * brightness, slope=2.0) * env * breath * scale
    return out


def synth_biwa_sawari(
    midi_note: float,
    dur_sec: float = 2.4,
    vel: float = 0.85,
    sawari_amt: float = 0.65,
    pitch_bend_cents: float = 0.0,
    seed: int = 33,
) -> np.ndarray:
    """
    Biwa (琵琶) Japanese lute with authentic nonlinear Sawari (障り) string-buzz
    and hardwood bachi plectrum slap. Returns mono float32.
    """
    rng = np.random.default_rng(seed)
    n = max(256, int(round(dur_sec * SR)))
    t = np.arange(n, dtype=np.float64) / SR
    f0 = midi_to_hz(midi_note)

    # Optional traditional string tension pull (pitch settles down slightly after heavy bachi strike!)
    if abs(pitch_bend_cents) > 0.1:
        f_t = f0 * (2.0 ** ((pitch_bend_cents * np.exp(-t * 4.5)) / 1200.0))
    else:
        # Subtle realistic silk-string initial sharp pluck pull (+14 cents -> 0)
        f_t = f0 * (2.0 ** ((14.0 * vel * np.exp(-t * 14.0)) / 1200.0))
    ph = 2.0 * np.pi * np.cumsum(f_t) / SR

    # Silk string body + nonlinear sawari grazing overtones (6th..20th partials bloom slightly after pluck!)
    sig = np.zeros(n, dtype=np.float64)
    for h in range(1, 22):
        fh = f0 * h
        if fh > SR * 0.44:
            break
        if h <= 5:
            amp = 1.0 / (h ** 1.15)
            damp = 0.95 + 0.35 * h
            sig += amp * np.exp(-t * damp) * np.sin(h * ph + h * 0.4)
        else:
            # Sawari buzz: blooms between 15ms..350ms where string grazes the shirabeguchi!
            buzz_env = (1.0 - np.exp(-t / 0.018)) * np.exp(-t * (1.4 + 0.14 * h))
            # Slightly inharmonic bright buzzing cluster
            amp = (sawari_amt * 0.62) / ((h - 4) ** 0.72)
            det = 1.0 + 0.0012 * ((h % 3) - 1)
            sig += amp * buzz_env * np.sin(h * det * ph + rng.uniform(0, 6.28))

    # Hard wooden bachi plectrum slap against mulberry soundboard (first 18 ms)
    noise = rng.standard_normal(n).astype(np.float32)
    slap = fft_lowpass_1d(noise, 4600.0, slope=2.0) - fft_lowpass_1d(noise, 750.0, slope=2.0)
    slap_env = np.exp(-t * 95.0).astype(np.float32)
    wood_thump = (0.45 * np.exp(-t * 42.0) * np.sin(2.0 * np.pi * 240.0 * t)).astype(np.float32)

    out = sig.astype(np.float32) * (1.0 - np.exp(-t / 0.0025)).astype(np.float32)
    # Soft asymmetric wavefold/clip to emulate physical barrier grazing
    out = np.tanh(out * (1.0 + sawari_amt * 1.1)).astype(np.float32)
    out += slap * slap_env * (0.42 * vel) + wood_thump * vel

    fade = min(2048, n // 4)
    out[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)
    return (out * (vel ** 1.25) * 0.42).astype(np.float32)


def synth_hichiriki_embai(
    midi_note: float,
    dur_sec: float,
    glide_from_semitones: float = -2.0,
    glide_sec: float = 0.45,
    vel: float = 0.75,
    vibrato_hz: float = 5.0,
    seed: int = 44,
) -> np.ndarray:
    """
    Hichiriki (篳篥) double-reed bamboo oboe with authentic Embai (塩梅) pitch glide
    and piercing vocal-tract double-reed formant spectrum. Returns mono float32.
    """
    rng = np.random.default_rng(seed)
    rel = 0.35
    n = max(256, int(round((dur_sec + rel) * SR)))
    t = np.arange(n, dtype=np.float64) / SR
    f_target = midi_to_hz(midi_note)

    # Authentic Embai slide: starts flat (or sharp), glides expressively into target pitch!
    g_curve = np.exp(-t / max(0.06, glide_sec * 0.55))
    vib_env = np.clip((t - glide_sec * 0.8) / 0.35, 0.0, 1.0)
    vib = vib_env * 24.0 * np.sin(2.0 * np.pi * vibrato_hz * t)
    semi_off = glide_from_semitones * g_curve + vib / 100.0
    freq = f_target * (2.0 ** (semi_off / 12.0))
    ph = 2.0 * np.pi * np.cumsum(freq) / SR

    # Double-reed bright harmonic source weighted by nasal oral-cavity formant peaks (~1050 Hz, ~2450 Hz)
    sig = np.zeros(n, dtype=np.float64)
    for h in range(1, 16):
        fh = f_target * h
        if fh > SR * 0.42:
            break
        # Vocal-tract double-reed formant boost
        f1 = math.exp(-0.5 * ((math.log2(max(80.0, fh) / 1050.0)) * 2.2) ** 2)
        f2 = math.exp(-0.5 * ((math.log2(max(80.0, fh) / 2450.0)) * 2.5) ** 2)
        amp = (0.35 + 1.15 * f1 + 0.75 * f2) / (h ** 0.78)
        sig += amp * np.sin(h * ph)

    # Subtle reed breath buzz
    breath = fft_lowpass_1d(rng.standard_normal(n).astype(np.float32), 3800.0, slope=2.0)
    breath = breath - fft_lowpass_1d(breath, 900.0, slope=2.0)

    # Expressive dynamic swell (classic Gagaku/horror breath curve)
    env = np.ones(n, dtype=np.float32)
    na = min(n, max(1, int(0.14 * SR)))
    env[:na] = np.linspace(0.0, 1.0, na, dtype=np.float32) ** 1.3
    nh = min(n, int(round(dur_sec * SR)))
    if n > nh:
        env[nh:] = np.exp(-5.0 * np.linspace(0.0, 1.0, n - nh, dtype=np.float32))
        fade = min(128, n - nh)
        env[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)

    out = np.tanh(sig.astype(np.float32) * 0.65) + breath * 0.06
    out = fft_lowpass_1d(out, 4600.0, slope=2.0)
    return (out * env * (vel ** 1.2) * 0.42).astype(np.float32)


def synth_nohkan_hishigi(
    midi_note: float,
    dur_sec: float,
    vel: float = 0.75,
    shriek: bool = False,
    seed: int = 55,
) -> np.ndarray:
    """
    Nohkan (能管) bamboo Noh flute with authentic 'nodo' internal-tube non-harmonic
    overtone split (~2.08-2.16x fundamental) and breathy wind turbulence.
    Set shriek=True for piercing Noh 'hishigi' supernatural horror climax cries!
    """
    rng = np.random.default_rng(seed)
    rel = 0.45
    n = max(256, int(round((dur_sec + rel) * SR)))
    t = np.arange(n, dtype=np.float64) / SR
    f0 = midi_to_hz(midi_note)

    # Slight rising breath push (or sharp downward hishigi snap on shriek)
    if shriek:
        pitch_mod = 2.0 ** ((+0.8 * np.exp(-t * 9.0) + 0.18 * np.sin(2.0 * np.pi * 6.5 * t)) / 12.0)
    else:
        pitch_mod = 2.0 ** ((-0.45 * np.exp(-t * 5.0) + 0.14 * np.sin(2.0 * np.pi * 4.8 * t)) / 12.0)
    ph = 2.0 * np.pi * np.cumsum(f0 * pitch_mod) / SR

    # Authentic nodo non-harmonic split!
    nodo_ratio = 2.13 if shriek else 2.06
    sig = (
        1.00 * np.sin(ph)
        + (0.58 if shriek else 0.28) * np.sin(nodo_ratio * ph + 0.5)
        + (0.32 if shriek else 0.14) * np.sin(3.04 * ph + 1.2)
    )
    # Breathy bamboo embouchure air burst (muraiki)
    noise = rng.standard_normal(n).astype(np.float32)
    air = fft_lowpass_1d(noise, min(SR * 0.42, f0 * 2.8), slope=2.0) - fft_lowpass_1d(noise, max(200.0, f0 * 0.65), slope=2.0)
    air_env = (0.35 + 0.65 * np.exp(-t * 7.0)).astype(np.float32)

    env = np.ones(n, dtype=np.float32)
    na = min(n, max(1, int((0.045 if shriek else 0.16) * SR)))
    env[:na] = np.linspace(0.0, 1.0, na, dtype=np.float32)
    nh = min(n, int(round(dur_sec * SR)))
    if n > nh:
        env[nh:] = np.exp(-4.6 * np.linspace(0.0, 1.0, n - nh, dtype=np.float32))
        fade = min(128, n - nh)
        env[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)

    out = sig.astype(np.float32) * 0.55 + air * air_env * (0.28 if not shriek else 0.20)
    return (out * env * (vel ** 1.2) * 0.46).astype(np.float32)


def synth_kotsuzumi(
    base_hz: float = 215.0,
    bend_ratio: float = 1.28,
    vel: float = 0.80,
    seed: int = 61,
) -> np.ndarray:
    """
    Kotsuzumi (小鼓) Noh hourglass shoulder drum: horsehide resonant 'pon!' with
    characteristic upward/downward cord-squeeze pitch bend! Returns mono float32.
    """
    rng = np.random.default_rng(seed)
    n = int(round(0.48 * SR))
    t = np.arange(n, dtype=np.float64) / SR
    # Pitch rises (or bends) as player squeezes the hemp cords mid-resonance!
    f_t = base_hz * (1.0 + (bend_ratio - 1.0) * (1.0 - np.exp(-t * 14.0)))
    ph = 2.0 * np.pi * np.cumsum(f_t) / SR
    body = (
        1.00 * np.sin(ph) * np.exp(-t * 9.5)
        + 0.42 * np.sin(1.59 * ph) * np.exp(-t * 17.0)  # Circular drum membrane (0,1)->(1,1) mode!
        + 0.24 * np.sin(2.14 * ph) * np.exp(-t * 25.0)
    )
    # Crisp finger-pad skin snap
    snap = fft_lowpass_1d(rng.standard_normal(n).astype(np.float32), 3800.0, slope=2.0) * np.exp(-t * 110.0).astype(np.float32)
    out = (body.astype(np.float32) * (1.0 - np.exp(-t / 0.002)).astype(np.float32) + snap * 0.28)
    fade = min(512, n // 4)
    out[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)
    return (out * (vel ** 1.15) * 0.62).astype(np.float32)


def synth_otsuzumi(vel: float = 0.85, seed: int = 62) -> np.ndarray:
    """
    Otsuzumi (大鼓) Noh hip drum: fire-dried tight horsehide cracking 'CHON!' impact.
    """
    rng = np.random.default_rng(seed)
    n = int(round(0.24 * SR))
    t = np.arange(n, dtype=np.float64) / SR
    f_t = 460.0 + 380.0 * np.exp(-t * 55.0)
    ph = 2.0 * np.pi * np.cumsum(f_t) / SR
    body = np.sin(ph) * np.exp(-t * 24.0) + 0.55 * np.sin(1.62 * ph) * np.exp(-t * 36.0)
    crack = fft_lowpass_1d(rng.standard_normal(n).astype(np.float32), 6800.0, slope=2.0)
    crack = (crack - fft_lowpass_1d(crack, 900.0, slope=2.0)) * np.exp(-t * 85.0).astype(np.float32)
    out = np.tanh((body.astype(np.float32) * 0.8 + crack * 0.85) * 1.4)
    return (out * (vel ** 1.15) * 0.56).astype(np.float32)


def synth_hyoshigi(pitch_scale: float = 1.0, vel: float = 0.82, seed: int = 71) -> np.ndarray:
    """
    Hyoshigi (拍子木) Japanese oak/sakura hardwood clappers — razor-sharp theatrical crack.
    """
    rng = np.random.default_rng(seed)
    n = int(round(0.22 * SR))
    t = np.arange(n, dtype=np.float64) / SR
    modes = [
        (1180.0 * pitch_scale, 1.00, 34.0),
        (2390.0 * pitch_scale, 0.72, 46.0),
        (3680.0 * pitch_scale, 0.45, 62.0),
        (5120.0 * pitch_scale, 0.25, 85.0),
    ]
    sig = np.zeros(n, dtype=np.float64)
    for f, a, d in modes:
        sig += a * np.exp(-t * d) * np.sin(2.0 * np.pi * f * t + rng.uniform(0, 6.28))
    click = fft_lowpass_1d(rng.standard_normal(n).astype(np.float32), 7200.0, slope=2.0) * np.exp(-t * 220.0).astype(np.float32)
    out = np.tanh((sig.astype(np.float32) * 0.65 + click * 0.65) * 1.35)
    return (out * (vel ** 1.1) * 0.62).astype(np.float32)


def add_hyoshigi_kizami(
    mx: DynamicMixer,
    start_sec: float,
    dur_sec: float,
    hits: int = 13,
    vel_start: float = 0.55,
    vel_end: float = 0.94,
    pan: float = 0.22,
    reverb: float = 0.45,
) -> None:
    """
    Play the iconic Kabuki / Japanese horror accelerating Hyoshigi sequence:
    slow dramatic cracks accelerating exponentially into a frantic clatter!
    """
    # Exponential time compression: t(i) = dur * (1 - (1 - i/hits)^1.9) ... wait we want SLOW first then FAST!
    # So spacing starts large and shrinks: progress u in [0,1] -> t = dur * (u ** 0.58) gives big gaps early, tight late!
    # Wait: u^0.58 has large slope at u=0 (BIG gaps early!) and smaller slope at u=1 (TIGHT gaps late!). Let's check:
    # u=0.0->0.00, u=0.1->0.26 (gap 0.26), u=0.2->0.39 (gap 0.13), ..., u=0.9->0.94, u=1.0->1.00 (gap 0.06)! EXACT!!
    for i in range(hits):
        u = i / max(1, hits - 1)
        t_off = dur_sec * (u ** 0.54)
        vel = vel_start + (vel_end - vel_start) * u
        ps = 0.98 + 0.06 * (i % 2) + 0.05 * u
        sig = synth_hyoshigi(pitch_scale=ps, vel=vel, seed=700 + i)
        mx.add_mono(sig, start_sec + t_off, pan=pan if i % 2 == 0 else -pan * 0.6, reverb=reverb, delay=0.18)


def synth_kagura_suzu(dur_sec: float = 1.6, shakes: int = 4, vel: float = 0.65, seed: int = 81) -> np.ndarray:
    """
    Kagura-suzu (神楽鈴) Shinto shrine maiden three-tier hollow brass wand bells.
    Produces shimmering, slightly untuned sacred/eerie metallic jingle bursts (stereo).
    """
    rng = np.random.default_rng(seed)
    n = int(round((dur_sec + 0.8) * SR))
    out = np.zeros((n, 2), dtype=np.float32)

    # 12 tiny hollow brass bells with slightly untuned sparkling high-frequency modes
    bell_freqs = [3120, 3410, 3780, 4190, 4560, 4980, 5420, 5890, 6340, 6810, 7280, 7740]
    for s in range(shakes):
        t_shake = (s / max(1, shakes)) * dur_sec
        for b_idx in range(7):
            jitter = rng.uniform(0.0, 0.055)
            i0 = int(round((t_shake + jitter) * SR))
            blen = int(0.45 * SR)
            if i0 + blen >= n:
                blen = max(0, n - i0)
            if blen < 32:
                continue
            tb = np.arange(blen, dtype=np.float64) / SR
            f = bell_freqs[(s * 3 + b_idx) % len(bell_freqs)] * rng.uniform(0.98, 1.02)
            # Inharmonic bell shimmer
            wave = (
                np.sin(2.0 * np.pi * f * tb) * np.exp(-tb * 9.5)
                + 0.55 * np.sin(2.0 * np.pi * (f * 1.47) * tb + 0.7) * np.exp(-tb * 14.0)
                + 0.30 * np.sin(2.0 * np.pi * (f * 2.13) * tb + 1.3) * np.exp(-tb * 20.0)
            ).astype(np.float32)
            amp = rng.uniform(0.5, 1.0) * (1.0 - 0.12 * s / max(1, shakes))
            pan = rng.uniform(0.15, 0.85)
            out[i0 : i0 + blen, 0] += wave * amp * (1.0 - pan)
            out[i0 : i0 + blen, 1] += wave * amp * pan

    return (out * (vel ** 1.2) * 0.12).astype(np.float32)


def synth_orin_bowl(freq_hz: float = 587.33, dur_sec: float = 7.5, vel: float = 0.70) -> np.ndarray:
    """
    Orin (おりん) Buddhist altar standing bronze singing bowl.
    Pure crystalline fundamental + slow acoustic beating doublet + ethereal upper partials (stereo).
    """
    n = int(round(dur_sec * SR))
    t = np.arange(n, dtype=np.float64) / SR
    # Authentic bronze bowl modal ratios (1, ~2.76, ~5.40) with beating pairs!
    partials = [
        (1.000, 1.00, 0.36, 0.00),
        (1.0032, 0.78, 0.38, 1.1),   # Signature slow haunting beating!
        (2.756, 0.42, 0.72, 0.35),
        (2.764, 0.30, 0.78, 0.90),
        (5.404, 0.16, 1.65, 0.00),
        (8.930, 0.07, 3.20, 0.00),
    ]
    out = np.zeros((n, 2), dtype=np.float32)
    att = 1.0 - np.exp(-t / 0.006)
    for ratio, amp, damp, ph_r in partials:
        f = freq_hz * ratio
        if f > SR * 0.45:
            continue
        env = att * np.exp(-t * damp)
        out[:, 0] += (amp * env * np.sin(2.0 * np.pi * f * t)).astype(np.float32)
        out[:, 1] += (amp * env * np.sin(2.0 * np.pi * f * t + ph_r)).astype(np.float32)

    fade = min(4096, n // 4)
    out[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)[:, None]
    return (out * (vel ** 1.2) * 0.24).astype(np.float32)


def synth_shime_daiko(rim: bool = False, vel: float = 0.80, pitch_scale: float = 1.0, seed: int = 91) -> np.ndarray:
    """
    Shime-daiko (締め太鼓) tight-laced high-tension drum:
      rim=False -> taut cracking skin 'DON/TEN!'
      rim=True  -> sharp dry wooden rim 'KA!' (for classic kizami patterns: don-ka-ka-don-ka!)
    """
    rng = np.random.default_rng(seed)
    n = int(round((0.18 if rim else 0.26) * SR))
    t = np.arange(n, dtype=np.float64) / SR
    if rim:
        # Sharp hardwood rim click ('ka!')
        sig = (
            0.90 * np.sin(2.0 * np.pi * (1480.0 * pitch_scale) * t) * np.exp(-t * 48.0)
            + 0.60 * np.sin(2.0 * np.pi * (2840.0 * pitch_scale) * t) * np.exp(-t * 68.0)
        )
        click = fft_lowpass_1d(rng.standard_normal(n).astype(np.float32), 7500.0, slope=2.0) * np.exp(-t * 160.0).astype(np.float32)
        out = np.tanh((sig.astype(np.float32) * 0.6 + click * 0.6) * 1.3)
        return (out * (vel ** 1.15) * 0.52).astype(np.float32)
    else:
        # High-tension cowhide punch ('ten!')
        f0 = 265.0 * pitch_scale
        f_t = f0 + 190.0 * np.exp(-t * 42.0)
        ph = 2.0 * np.pi * np.cumsum(f_t) / SR
        body = np.sin(ph) * np.exp(-t * 17.0) + 0.45 * np.sin(1.61 * ph) * np.exp(-t * 26.0)
        stick = fft_lowpass_1d(rng.standard_normal(n).astype(np.float32), 5400.0, slope=2.0) * np.exp(-t * 120.0).astype(np.float32)
        out = np.tanh((body.astype(np.float32) * 0.85 + stick * 0.48) * 1.35)
        return (out * (vel ** 1.15) * 0.64).astype(np.float32)


def synth_kane_bell(accent: bool = False, vel: float = 0.72, pitch_scale: float = 1.0, seed: int = 95) -> np.ndarray:
    """
    Atarigane / Kane (鉦) small flat bronze Japanese festival/war gong ('chiki-chan!').
    """
    rng = np.random.default_rng(seed)
    dur = 0.55 if accent else 0.22
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    f0 = (1380.0 if accent else 1720.0) * pitch_scale
    ratios = [(1.0, 1.0, 7.5), (1.42, 0.72, 10.0), (2.19, 0.55, 14.0), (3.11, 0.35, 22.0)]
    sig = np.zeros(n, dtype=np.float64)
    damp_mul = 1.0 if accent else 2.8
    for r, a, d in ratios:
        sig += a * np.exp(-t * (d * damp_mul)) * np.sin(2.0 * np.pi * (f0 * r) * t + rng.uniform(0, 6.28))
    strike = fft_lowpass_1d(rng.standard_normal(n).astype(np.float32), 8200.0, slope=2.0) * np.exp(-t * 180.0).astype(np.float32)
    out = np.tanh((sig.astype(np.float32) * 0.55 + strike * 0.35) * 1.25)
    return (out * (vel ** 1.2) * 0.34).astype(np.float32)


def synth_koto_oshide(
    midi_note: float,
    bend_semitones: float = 1.0,
    dur_sec: float = 2.0,
    vel: float = 0.72,
    bend_delay: float = 0.14,
) -> np.ndarray:
    """
    13-string Koto (箏) pluck with authentic left-hand Oshide (押し手) string-press
    pitch bend (e.g., plucking D and pressing smoothly +1 semitone to Eb in In-Sen!).
    """
    n = max(256, int(round(dur_sec * SR)))
    t = np.arange(n, dtype=np.float64) / SR
    f0 = midi_to_hz(midi_note)
    # Smooth S-curve oshide pitch press after pluck transient
    s = np.clip((t - bend_delay) / 0.22, 0.0, 1.0)
    press = 0.5 - 0.5 * np.cos(np.pi * s)
    f_t = f0 * (2.0 ** ((bend_semitones * press) / 12.0))
    ph = 2.0 * np.pi * np.cumsum(f_t) / SR

    sig = np.zeros(n, dtype=np.float64)
    for h in range(1, 14):
        if f0 * h > SR * 0.44:
            break
        amp = (1.0 / (h ** 1.25)) * (1.2 if h in (2, 3) else 1.0)
        damp = 1.1 + 0.55 * h
        sig += amp * np.exp(-t * damp) * np.sin(h * ph)

    att = 1.0 - np.exp(-t / 0.002)
    out = (sig * att).astype(np.float32)
    fade = min(1024, n // 4)
    out[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)
    return (out * (vel ** 1.2) * 0.48).astype(np.float32)


if __name__ == "__main__":
    # Quick smoke test of TempoMap and all 10 Japanese instruments!
    tm = TempoMap([(0, 72.0), (16, 72.0), (24, 132.0), (64, 152.0)])
    print("TempoMap check:")
    for b in (0, 16, 20, 24, 48, 64):
        print(f"  beat={b:2d} -> t={tm.beat_to_sec(b):6.2f}s (BPM={tm.bpm_at(b):.1f})")
    tests = [
        ("sho", synth_sho_aitake(AITAKE["insen_d"], 2.0)),
        ("biwa", synth_biwa_sawari(50, 1.5)),
        ("hichiriki", synth_hichiriki_embai(69, 1.5)),
        ("nohkan", synth_nohkan_hishigi(79, 1.2, shriek=True)),
        ("kotsuzumi", synth_kotsuzumi()),
        ("otsuzumi", synth_otsuzumi()),
        ("hyoshigi", synth_hyoshigi()),
        ("kagura_suzu", synth_kagura_suzu()),
        ("orin", synth_orin_bowl()),
        ("shime", synth_shime_daiko()),
        ("kane", synth_kane_bell(accent=True)),
        ("koto_oshide", synth_koto_oshide(62, 1.0)),
    ]
    for name, arr in tests:
        print(f"  {name:12s} shape={arr.shape} peak={float(np.max(np.abs(arr))):.3f}")
