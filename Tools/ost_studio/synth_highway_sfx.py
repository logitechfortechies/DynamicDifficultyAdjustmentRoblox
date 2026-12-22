"""
Synthesize procedural Diegetic Vehicle & Road SFX for TOKYO DEATH HIGHWAY (東京死道).
Outputs crisp 44.1 kHz stereo MP3s into audio/sfx_highway/:
  01_hmv_engine_cruise_loop.mp3   — Seamless armored diesel HMV cruise rumble loop
  02_hmv_engine_stall_cough.mp3   — Out-of-fuel sputtering stall & ignition click
  03_hmv_spirit_fuel_hum.mp3      — Seamless Kegare Spirit Oil eerie turbo harmonic hum
  04_cargo_weld_snap.mp3          — Metallic bolt-weld snap + welding arc spark hiss
  05_fuel_pour_glug.mp3           — Gasoline jerrycan glug-glug tank refuel sound
  06_waystation_bonsho_toll.mp3   — Deep bronze Bonsho toll inside foggy 10 km Torii tunnel
  07_shrine_extract_bell.mp3      — Resonant Shrine Extraction Bell call (Kestrel 2 inbound)
"""

from __future__ import annotations

import json
import sys
import time
from pathlib import Path

import numpy as np

THIS_DIR = Path(__file__).resolve().parent
ROOT = THIS_DIR.parent.parent
OUT_DIR = ROOT / "audio" / "sfx_highway"
OUT_DIR.mkdir(parents=True, exist_ok=True)
sys.path.insert(0, str(THIS_DIR))

from engine import SR, export_audio, fft_lowpass_1d, synth_bonsho_bell
from jp_instruments import synth_kagura_suzu, synth_orin_bowl


def norm_stereo(arr: np.ndarray, peak: float = 0.88) -> np.ndarray:
    if arr.ndim == 1:
        arr = np.stack([arr, arr], axis=1)
    pk = float(np.max(np.abs(arr))) + 1e-9
    return (arr * (peak / pk)).astype(np.float32)


def sfx_hmv_diesel_loop() -> np.ndarray:
    """4.0s seamless armored V8 diesel HMV rumble + low chassis hum."""
    dur = 4.0
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    rng = np.random.default_rng(701)
    # Periodic integer-cycle combustion firing frequency (~36 Hz idle/cruise chug)
    f0 = round(36.0 * dur) / dur
    sig = np.zeros(n, dtype=np.float64)
    for h, a in [(1, 1.0), (2, 0.72), (3, 0.45), (4, 0.30), (5, 0.22), (6, 0.14), (8, 0.08)]:
        sig += a * np.sin(2.0 * np.pi * (f0 * h) * t + h * 0.4)
    # Slight mechanical rattle noise (periodic in FFT -> seamless!)
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    shape = (1.0 / np.sqrt(1.0 + (freqs / 420.0) ** 4.0)) * (1.0 / np.sqrt(1.0 + (45.0 / np.maximum(freqs, 1.0)) ** 4.0))
    shape[0] = 0.0
    nz = np.fft.irfft(shape * np.exp(1j * rng.uniform(0, 2 * np.pi, len(freqs))), n=n)
    nz /= float(np.std(nz)) + 1e-9
    chug = 0.78 + 0.22 * np.sin(2.0 * np.pi * (round(18.0 * dur) / dur) * t)
    mono = np.tanh((sig * 0.32 + nz * 0.28) * chug * 1.4).astype(np.float32)
    mono = fft_lowpass_1d(mono, 720.0, slope=2.0)
    return norm_stereo(np.stack([mono, np.roll(mono, 14)], axis=1), 0.76)


def sfx_engine_stall() -> np.ndarray:
    """2.4s sputtering out-of-fuel diesel cough -> clunking die-out."""
    dur = 2.4
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    rng = np.random.default_rng(702)
    freq = 38.0 * np.exp(-t * 1.15) + 8.0
    ph = 2.0 * np.pi * np.cumsum(freq) / SR
    cough = (0.5 + 0.5 * np.sin(2.0 * np.pi * 4.5 * t)) ** 2
    env = np.exp(-t * 1.1) * (1.0 - np.exp(-t / 0.02))
    sig = (np.sin(ph) + 0.65 * np.sin(2 * ph) + 0.35 * np.sin(3 * ph)) * cough * env
    # Final metallic relay clunk at 1.95s
    clunk_t = np.maximum(0.0, t - 1.95)
    clunk = (t >= 1.95) * np.exp(-clunk_t * 38.0) * (
        0.7 * np.sin(2 * np.pi * 260 * clunk_t) + 0.4 * fft_lowpass_1d(rng.standard_normal(n).astype(np.float32), 2800.0)
    )
    out = fft_lowpass_1d((sig + clunk).astype(np.float32), 1600.0, slope=2.0)
    fade = int(0.15 * SR)
    out[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)
    return norm_stereo(out, 0.84)


def sfx_spirit_fuel_hum() -> np.ndarray:
    """4.0s seamless ominous Kegare Spirit Oil harmonic turbo hum."""
    dur = 4.0
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    f1 = round(65.4 * dur) / dur
    f2 = round(98.0 * dur) / dur
    f3 = round(138.6 * dur) / dur
    wob = 0.82 + 0.18 * np.sin(2.0 * np.pi * (round(3.0 * dur) / dur) * t)
    l = (0.6 * np.sin(2 * np.pi * f1 * t) + 0.35 * np.sin(2 * np.pi * f2 * t) + 0.22 * np.sin(2 * np.pi * f3 * t)) * wob
    r = (0.6 * np.sin(2 * np.pi * f1 * t + 0.4) + 0.35 * np.sin(2 * np.pi * f2 * t + 1.1) + 0.22 * np.sin(2 * np.pi * f3 * t + 2.0)) * wob
    return norm_stereo(np.stack([l, r], axis=1).astype(np.float32), 0.72)


def sfx_cargo_weld_snap() -> np.ndarray:
    """1.2s heavy steel clank + electric welding spark sizzle."""
    dur = 1.2
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    rng = np.random.default_rng(704)
    # Initial steel clank
    clank = (np.sin(2 * np.pi * 620 * t) * np.exp(-t * 28.0) + 0.6 * np.sin(2 * np.pi * 1490 * t) * np.exp(-t * 42.0))
    # Welding arc crackle (0.12s .. 0.85s)
    spark_env = np.clip((t - 0.12) / 0.03, 0.0, 1.0) * np.exp(-np.maximum(0.0, t - 0.18) * 4.8)
    crackle = (rng.uniform(0, 1, n) > 0.94).astype(np.float32) * rng.standard_normal(n).astype(np.float32)
    hiss = fft_lowpass_1d(rng.standard_normal(n).astype(np.float32), 9200.0) - fft_lowpass_1d(rng.standard_normal(n).astype(np.float32), 2400.0)
    arc = (hiss * 0.42 + crackle * 1.4) * spark_env.astype(np.float32)
    out = np.tanh((clank.astype(np.float32) * 0.8 + arc) * 1.3)
    return norm_stereo(out, 0.86)


def sfx_fuel_pour_glug() -> np.ndarray:
    """2.2s rhythmic liquid gasoline jerrycan glug-glug pour."""
    dur = 2.2
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    rng = np.random.default_rng(705)
    sig = np.zeros(n, dtype=np.float32)
    # 7 resonant liquid bubble glugs
    for k in range(7):
        t0 = 0.12 + k * 0.27
        dt = t - t0
        m = dt >= 0
        f_b = 260.0 + 420.0 * np.exp(-np.maximum(0.0, dt) * 16.0) + k * 24.0
        ph = 2.0 * np.pi * np.cumsum(f_b * m) / SR
        sig += (m * np.exp(-np.maximum(0.0, dt) * 18.0) * np.sin(ph) * 0.65).astype(np.float32)
    pour = fft_lowpass_1d(rng.standard_normal(n).astype(np.float32), 2600.0) - fft_lowpass_1d(rng.standard_normal(n).astype(np.float32), 550.0)
    p_env = (1.0 - np.exp(-t / 0.12)) * np.exp(-np.maximum(0.0, t - 1.6) * 5.0)
    out = sig + pour * p_env.astype(np.float32) * 0.22
    return norm_stereo(out, 0.82)


def sfx_waystation_bonsho() -> np.ndarray:
    """6.5s deep bronze Bonsho toll for 10 km Torii Fog Tunnel crossing."""
    bell = synth_bonsho_bell(freq_hz=82.41, dur_sec=6.5, gain=0.95)
    return norm_stereo(bell, 0.88)


def sfx_extract_bell() -> np.ndarray:
    """4.8s sacred Shrine Extraction Bell + Kagura-suzu shimmer (Kestrel 2 inbound!)."""
    n = int(round(4.8 * SR))
    out = np.zeros((n, 2), dtype=np.float32)
    b1 = synth_orin_bowl(freq_hz=587.33, dur_sec=4.6, vel=0.92)
    b2 = synth_orin_bowl(freq_hz=880.00, dur_sec=3.8, vel=0.72)
    suzu = synth_kagura_suzu(dur_sec=1.6, shakes=4, vel=0.78, seed=707)
    out[: len(b1)] += b1
    off2 = int(0.32 * SR)
    out[off2 : off2 + len(b2)] += b2[: n - off2]
    off3 = int(0.18 * SR)
    out[off3 : off3 + len(suzu)] += suzu[: n - off3] * 1.4
    return norm_stereo(out, 0.88)


def main():
    t0 = time.perf_counter()
    specs = [
        ("01_hmv_engine_cruise_loop.mp3",  "HMV Diesel Cruise Loop",        sfx_hmv_diesel_loop),
        ("02_hmv_engine_stall_cough.mp3",  "HMV Out-of-Fuel Stall Cough",   sfx_engine_stall),
        ("03_hmv_spirit_fuel_hum.mp3",     "Kegare Spirit Oil Turbo Hum",   sfx_spirit_fuel_hum),
        ("04_cargo_weld_snap.mp3",         "Cargo Weld Snap & Spark",       sfx_cargo_weld_snap),
        ("05_fuel_pour_glug.mp3",          "Gasoline Jerrycan Pour",        sfx_fuel_pour_glug),
        ("06_waystation_bonsho_toll.mp3",  "10 km Torii Tunnel Bonsho",     sfx_waystation_bonsho),
        ("07_shrine_extract_bell.mp3",     "Waystation Extraction Bell",    sfx_extract_bell),
    ]
    manifest = []
    for fname, title, fn in specs:
        arr = fn()
        out = OUT_DIR / fname
        m = export_audio(arr, out, bitrate="192k", title=title, artist="The Last Noobian SFX")
        manifest.append({"filename": fname, "title": title, "duration_sec": m["duration_sec"], "size_kb": m["size_kb"]})
        print(f"  -> {fname} ({m['duration_sec']}s, {m['size_kb']} KB)")
    (OUT_DIR / "manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print(f"[HighwaySFX] Rendered {len(specs)} SFX in {time.perf_counter() - t0:.1f}s")


if __name__ == "__main__":
    main()
