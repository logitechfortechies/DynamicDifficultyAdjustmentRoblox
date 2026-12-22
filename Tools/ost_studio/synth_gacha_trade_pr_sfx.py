"""synth_gacha_trade_pr_sfx.py — Studio-grade procedural SFX synthesizer for:
  * Gacha Unboxing (6 cues: tick, chest rattle, seal break, rare/covert/mythic fanfares)
  * Sanctuary Trading Post (4 cues: slot snap, wax-seal lock, hyoshigi countdown tick, pact complete)
  * Kegare Cup Minigame (5 cues: elixir pour, gavel slam, tense heartbeat, true ending fanfare, cursed toll)

Outputs 256 kbps MP3s under audio/sfx_sanctuary/ (no external samples needed, 100% original).
Run:
  uv run --offline --with numpy python Tools\\ost_studio\\synth_gacha_trade_pr_sfx.py
"""
import math
import os
import sys
import wave
from pathlib import Path
import numpy as np

THIS_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(THIS_DIR))
from engine import SR, export_audio

OUT_DIR = r"C:\Users\ACER\Documents\TheLastNoobian\audio\sfx_sanctuary"
os.makedirs(OUT_DIR, exist_ok=True)
RNG = np.random.default_rng(20261221)


def save_mp3(name: str, stereo: np.ndarray):
    peak = float(np.max(np.abs(stereo))) or 1.0
    norm = (np.tanh(stereo / max(peak, 1e-6) * 1.05) * 0.90).astype(np.float32)
    mp3_path = Path(OUT_DIR) / (name + ".mp3")
    export_audio(norm, mp3_path, bitrate="256k")
    print(f"OK {name}.mp3 ({len(stereo)/SR:.2f}s, {mp3_path.stat().st_size}b)")


def make_stereo(mono: np.ndarray, spread=0.0) -> np.ndarray:
    n = len(mono)
    out = np.zeros((n, 2), dtype=np.float64)
    if spread <= 0:
        out[:, 0] = mono
        out[:, 1] = mono
    else:
        d = int(spread * SR)
        out[:, 0] = mono
        out[d:, 1] = mono[:n - d] if d < n else 0
    return out


def simple_reverb(sig: np.ndarray, decay=0.35, wet=0.28) -> np.ndarray:
    out = sig.copy()
    for ms, g in [(23, 0.55), (41, 0.45), (67, 0.36), (103, 0.28), (151, 0.20)]:
        d = int(ms * SR / 1000)
        if d < len(sig):
            out[d:, 0] += sig[:-d, 0] * g * decay
            out[d:, 1] += sig[:-d, 1] * g * decay * 0.92
    return sig * (1 - wet) + out * wet


def bell_tone(t: np.ndarray, freq: float, dur: float, amp=1.0, bright=1.0):
    sig = np.zeros_like(t)
    ratios = [(1.0, 1.0, 1.0), (2.0, 0.52 * bright, 1.4), (2.756, 0.36 * bright, 1.9), (4.07, 0.22 * bright, 2.6), (5.404, 0.14 * bright, 3.5)]
    for r, a, dk in ratios:
        sig += a * np.sin(2 * math.pi * freq * r * t) * np.exp(-t * (dk * 3.2 / max(0.2, dur)))
    attack = np.minimum(1.0, t / 0.004)
    return sig * attack * amp


def lp_noise(n: int, alpha: float) -> np.ndarray:
    x = RNG.normal(0.0, 1.0, n)
    y = np.zeros(n)
    acc = 0.0
    for i in range(n):
        acc += alpha * (x[i] - acc)
        y[i] = acc
    return y


def add_at(buf: np.ndarray, start_s: float, clip: np.ndarray, pan=0.0):
    i0 = int(start_s * SR)
    i1 = min(len(buf), i0 + len(clip))
    if i0 >= len(buf) or i1 <= i0:
        return
    c = clip[:i1 - i0]
    if c.ndim == 1:
        gl = math.cos((pan + 1) * math.pi * 0.25)
        gr = math.sin((pan + 1) * math.pi * 0.25)
        buf[i0:i1, 0] += c * gl
        buf[i0:i1, 1] += c * gr
    else:
        buf[i0:i1] += c


# 1. Gacha mechanical lacquer-brass ratchet tick (0.14s)
def sfx_gacha_tick():
    t = np.arange(int(0.14 * SR)) / SR
    click = np.sin(2 * math.pi * (1450 * np.exp(-t * 48) + 420) * t) * np.exp(-t * 58)
    wood = np.sin(2 * math.pi * 680 * t) * np.exp(-t * 42) * 0.65
    spark = RNG.normal(0, 1, len(t)) * np.exp(-t * 140) * 0.22
    return make_stereo(click + wood + spark, 0.0004)


# 2. Gacha chest lock rattle + rising tension build (1.45s)
def sfx_gacha_chest_rattle():
    n = int(1.45 * SR)
    buf = np.zeros((n, 2))
    # Accelerating brass latch shakes
    times = [0.05, 0.26, 0.44, 0.60, 0.74, 0.86, 0.96, 1.05, 1.13, 1.20, 1.26, 1.32]
    for idx, ts in enumerate(times):
        t = np.arange(int(0.12 * SR)) / SR
        f0 = 320 + idx * 55
        hit = (np.sin(2 * math.pi * f0 * t) * 0.7 + np.sin(2 * math.pi * f0 * 2.31 * t) * 0.35) * np.exp(-t * 36)
        thud = np.sin(2 * math.pi * 115 * t) * np.exp(-t * 28) * 0.55
        add_at(buf, ts, (hit + thud) * (0.45 + idx * 0.05), pan=math.sin(idx * 1.9) * 0.45)
    # Rising mystical shimmer hum
    t_all = np.arange(n) / SR
    prog = t_all / 1.45
    sweep_f = 180 + 520 * (prog ** 2.2)
    phase = 2 * math.pi * np.cumsum(sweep_f) / SR
    hum = (np.sin(phase) * 0.22 + np.sin(phase * 1.5) * 0.14) * (prog ** 1.5) * np.exp(-np.maximum(0, t_all - 1.35) * 20)
    buf[:, 0] += hum; buf[:, 1] += hum
    return simple_reverb(buf, 0.45, 0.32)


# 3. Gacha wax seal break + hinged chest lid slam open (1.2s)
def sfx_gacha_seal_break():
    n = int(1.25 * SR)
    buf = np.zeros((n, 2))
    # Crisp lock snap at t=0
    t0 = np.arange(int(0.25 * SR)) / SR
    snap = np.sin(2 * math.pi * (2200 * np.exp(-t0 * 60) + 520) * t0) * np.exp(-t0 * 32)
    add_at(buf, 0.0, snap * 0.9)
    # Heavy wood lid fling & taiko boom at t=0.06
    t1 = np.arange(int(0.8 * SR)) / SR
    boom = np.sin(2 * math.pi * (120 * np.exp(-t1 * 12) + 46) * t1) * np.exp(-t1 * 5.2)
    air = lp_noise(len(t1), 0.18) * np.exp(-t1 * 6.5) * 0.65
    add_at(buf, 0.05, boom * 1.1 + air)
    # Shimmering brass hinge sparkle
    for i, f in enumerate([587.3, 880.0, 1174.7, 1568.0]):
        tb = np.arange(int(0.85 * SR)) / SR
        add_at(buf, 0.09 + i * 0.045, bell_tone(tb, f, 0.8, 0.32, 1.3), pan=(i - 1.5) * 0.35)
    return simple_reverb(buf, 0.55, 0.38)


# 4. Gacha Reveal — Rare / Restricted / Classified (1.9s bright Japanese koto+bell chord)
def sfx_gacha_reveal_rare():
    n = int(1.9 * SR)
    buf = np.zeros((n, 2))
    # Hirajoshi bright arpeggio D5 - E5 - F#5 - A5 - D6
    notes = [(0.0, 587.33), (0.07, 659.25), (0.14, 739.99), (0.22, 880.0), (0.31, 1174.66)]
    for ts, f in notes:
        t = np.arange(int(1.4 * SR)) / SR
        add_at(buf, ts, bell_tone(t, f, 1.3, 0.42, 1.15), pan=(f - 800) / 800)
    t_sub = np.arange(int(0.8 * SR)) / SR
    add_at(buf, 0.0, np.sin(2 * math.pi * 146.83 * t_sub) * np.exp(-t_sub * 4.5) * 0.5)
    return simple_reverb(buf, 0.60, 0.40)


# 5. Gacha Reveal — Covert Crimson Strike (2.6s katana flash + taiko + power chord)
def sfx_gacha_reveal_covert():
    n = int(2.6 * SR)
    buf = np.zeros((n, 2))
    # Metallic katana slash whoosh
    ts = np.arange(int(0.45 * SR)) / SR
    slash = (np.sin(2 * math.pi * (3400 * np.exp(-ts * 9) + 650) * ts) * 0.45 + lp_noise(len(ts), 0.35) * 0.5) * np.exp(-ts * 7.5)
    add_at(buf, 0.0, slash * 0.85, pan=-0.25)
    # Massive Odaiko impact
    tb = np.arange(int(1.6 * SR)) / SR
    taiko = np.sin(2 * math.pi * (140 * np.exp(-tb * 14) + 48) * tb) * np.exp(-tb * 3.4)
    add_at(buf, 0.04, taiko * 1.15)
    # Dramatic minor crimson chimes (D5 - F5 - A5 - C6 - D6)
    for i, f in enumerate([587.33, 698.46, 880.0, 1046.5, 1174.66]):
        t = np.arange(int(2.0 * SR)) / SR
        add_at(buf, 0.08 + i * 0.07, bell_tone(t, f, 1.9, 0.44, 1.35), pan=(i - 2) * 0.32)
    return simple_reverb(buf, 0.68, 0.44)


# 6. Gacha Reveal — ★ MYTHIC / ??? Imperial Celestial Fanfare (3.8s gong + double taiko + celestial cascade!)
def sfx_gacha_reveal_mythic():
    n = int(3.8 * SR)
    buf = np.zeros((n, 2))
    # Heavy Odaiko + Bronze Temple Gong at t=0
    t0 = np.arange(int(3.4 * SR)) / SR
    sub = np.sin(2 * math.pi * (135 * np.exp(-t0 * 10) + 42) * t0) * np.exp(-t0 * 2.1)
    gong = (
        np.sin(2 * math.pi * 196.0 * t0) * 0.55
        + np.sin(2 * math.pi * 293.66 * t0) * 0.42
        + np.sin(2 * math.pi * 415.3 * t0) * 0.28
        + np.sin(2 * math.pi * 587.33 * t0) * 0.22
    ) * np.exp(-t0 * 1.15) * (1 - np.exp(-t0 * 35))
    add_at(buf, 0.0, sub * 1.0 + gong * 0.85)
    # Ascending Golden Kagura Chimes (D5 -> E5 -> A5 -> B5 -> D6 -> E6 -> A6 -> D7)
    cascade = [587.33, 659.25, 880.0, 987.77, 1174.66, 1318.51, 1760.0, 2349.32]
    for i, f in enumerate(cascade):
        t = np.arange(int(2.4 * SR)) / SR
        add_at(buf, 0.08 + i * 0.095, bell_tone(t, f, 2.3, 0.38, 1.4), pan=math.sin(i * 0.9) * 0.65)
    # Second triumphant drum accent at t=0.85s
    t2 = np.arange(int(1.6 * SR)) / SR
    add_at(buf, 0.85, np.sin(2 * math.pi * (120 * np.exp(-t2 * 12) + 55) * t2) * np.exp(-t2 * 3.0) * 0.7)
    return simple_reverb(buf, 0.78, 0.48)


# 7. Trade slot snap (0.16s lacquered tile clack)
def sfx_trade_slot_snap():
    t = np.arange(int(0.16 * SR)) / SR
    clack = (np.sin(2 * math.pi * 920 * t) * 0.6 + np.sin(2 * math.pi * 1680 * t) * 0.4) * np.exp(-t * 48)
    body = np.sin(2 * math.pi * 290 * t) * np.exp(-t * 32) * 0.55
    return make_stereo(clack + body, 0.0005)


# 8. Trade Wax Seal Hanko Stamp Lock (0.55s heavy wood thud + brass lock click)
def sfx_trade_seal_lock():
    n = int(0.55 * SR)
    buf = np.zeros((n, 2))
    t = np.arange(int(0.45 * SR)) / SR
    thud = np.sin(2 * math.pi * (180 * np.exp(-t * 24) + 64) * t) * np.exp(-t * 14)
    brass = bell_tone(t, 1046.5, 0.35, 0.42, 1.1)
    add_at(buf, 0.0, thud * 0.95)
    add_at(buf, 0.03, brass)
    return simple_reverb(buf, 0.4, 0.25)


# 9. Trade 4s Countdown Hyoshigi wooden clapper tick (0.28s)
def sfx_trade_countdown_tick():
    t = np.arange(int(0.28 * SR)) / SR
    hyo = (np.sin(2 * math.pi * 1580 * t) * 0.65 + np.sin(2 * math.pi * 2340 * t) * 0.45 + np.sin(2 * math.pi * 3190 * t) * 0.25) * np.exp(-t * 24)
    return simple_reverb(make_stereo(hyo, 0.0006), 0.35, 0.25)


# 10. Trade Pact Complete (2.2s dual shrine chime + gold coin shimmer)
def sfx_trade_pact_complete():
    n = int(2.2 * SR)
    buf = np.zeros((n, 2))
    for i, (ts, f) in enumerate([(0.0, 523.25), (0.08, 659.25), (0.16, 783.99), (0.26, 1046.5), (0.38, 1318.5)]):
        t = np.arange(int(1.6 * SR)) / SR
        add_at(buf, ts, bell_tone(t, f, 1.5, 0.45, 1.25), pan=(i - 2) * 0.3)
    # Coin cascade sparkles
    for k in range(8):
        tc = np.arange(int(0.3 * SR)) / SR
        cf = 2400 + (k % 4) * 420
        add_at(buf, 0.22 + k * 0.065, bell_tone(tc, cf, 0.25, 0.16, 1.0), pan=math.sin(k * 1.4) * 0.6)
    return simple_reverb(buf, 0.62, 0.38)


# 11. Kegare Cup Rich Elixir Pour (0.95s resonant liquid glug + crystal shimmer)
def sfx_pr_elixir_pour():
    n = int(0.95 * SR)
    t = np.arange(n) / SR
    env = np.sin(math.pi * np.clip(t / 0.95, 0, 1)) ** 0.7
    # Bubbling pitch-modulated liquid stream
    stream = lp_noise(n, 0.16) * env * 0.55
    bubbles = np.zeros(n)
    for k in range(14):
        ts = 0.06 + k * 0.058
        tb = np.arange(int(0.08 * SR)) / SR
        f0 = 360 + k * 42 + RNG.uniform(-30, 30)
        b = np.sin(2 * math.pi * (f0 + 480 * tb / 0.08) * tb) * np.exp(-tb * 42)
        i0 = int(ts * SR); i1 = min(n, i0 + len(b))
        bubbles[i0:i1] += b[:i1 - i0] * 0.38
    glass = bell_tone(t, 1318.5, 0.7, 0.14, 1.2)
    return simple_reverb(make_stereo(stream + bubbles + glass, 0.0008), 0.42, 0.28)


# 12. Kegare Cup Wooden Judge Gavel Slam (0.75s)
def sfx_pr_gavel_slam():
    n = int(0.75 * SR)
    t = np.arange(n) / SR
    crack = (np.sin(2 * math.pi * 840 * t) * 0.6 + lp_noise(n, 0.45) * 0.5) * np.exp(-t * 44)
    thump = np.sin(2 * math.pi * (145 * np.exp(-t * 22) + 54) * t) * np.exp(-t * 10)
    ring = bell_tone(t, 440.0, 0.55, 0.18, 0.9)
    return simple_reverb(make_stereo(crack + thump * 1.1 + ring, 0.0006), 0.45, 0.30)


# 13. Kegare Cup Tense Heartbeat Pulse (0.85s lub-dub)
def sfx_pr_heartbeat_tense():
    n = int(0.85 * SR)
    buf = np.zeros((n, 2))
    for ts, f, a in [(0.02, 58.0, 1.0), (0.26, 48.0, 0.72)]:
        t = np.arange(int(0.32 * SR)) / SR
        hb = np.sin(2 * math.pi * (f * np.exp(-t * 6) + 28) * t) * np.exp(-t * 12) * a
        add_at(buf, ts, hb)
    return buf


# 14. Kegare Cup True / Secret Ending Fanfare (3.2s warm jazz-kagura resolution)
def sfx_pr_ending_true_fanfare():
    n = int(3.2 * SR)
    buf = np.zeros((n, 2))
    # Lush Dmaj9 Japanese shrine bell + warm brass swell
    chord = [(0.0, 293.66), (0.08, 440.0), (0.16, 554.37), (0.25, 659.25), (0.35, 880.0), (0.48, 1174.66), (0.62, 1318.51)]
    for i, (ts, f) in enumerate(chord):
        t = np.arange(int(2.4 * SR)) / SR
        add_at(buf, ts, bell_tone(t, f, 2.3, 0.36, 1.25), pan=(i - 3) * 0.22)
    t_b = np.arange(int(2.6 * SR)) / SR
    pad = (np.sin(2 * math.pi * 146.83 * t_b) + 0.5 * np.sin(2 * math.pi * 220.0 * t_b)) * (1 - np.exp(-t_b * 6)) * np.exp(-t_b * 1.1)
    add_at(buf, 0.0, pad * 0.42)
    return simple_reverb(buf, 0.75, 0.46)


# 15. Kegare Cup Bad / Cursed Ending Temple Toll (2.8s deep haunted Bonsho)
def sfx_pr_ending_cursed_toll():
    n = int(2.8 * SR)
    t = np.arange(n) / SR
    toll = (
        np.sin(2 * math.pi * 110.0 * t) * 0.7
        + np.sin(2 * math.pi * 164.8 * t) * 0.42
        + np.sin(2 * math.pi * 233.1 * t) * 0.34
        + np.sin(2 * math.pi * 329.6 * t) * 0.18
    ) * np.exp(-t * 1.05) * (1 - np.exp(-t * 28))
    return simple_reverb(make_stereo(toll, 0.0012), 0.72, 0.45)


def main():
    save_mp3("01_gacha_tick",               sfx_gacha_tick())
    save_mp3("02_gacha_chest_rattle",       sfx_gacha_chest_rattle())
    save_mp3("03_gacha_seal_break",         sfx_gacha_seal_break())
    save_mp3("04_gacha_reveal_rare",        sfx_gacha_reveal_rare())
    save_mp3("05_gacha_reveal_covert",      sfx_gacha_reveal_covert())
    save_mp3("06_gacha_reveal_mythic",      sfx_gacha_reveal_mythic())
    save_mp3("07_trade_slot_snap",          sfx_trade_slot_snap())
    save_mp3("08_trade_seal_lock",          sfx_trade_seal_lock())
    save_mp3("09_trade_countdown_tick",     sfx_trade_countdown_tick())
    save_mp3("10_trade_pact_complete",      sfx_trade_pact_complete())
    save_mp3("11_pr_elixir_pour",           sfx_pr_elixir_pour())
    save_mp3("12_pr_gavel_slam",            sfx_pr_gavel_slam())
    save_mp3("13_pr_heartbeat_tense",       sfx_pr_heartbeat_tense())
    save_mp3("14_pr_ending_true_fanfare",   sfx_pr_ending_true_fanfare())
    save_mp3("15_pr_ending_cursed_toll",    sfx_pr_ending_cursed_toll())
    print("ALL_15_SANCTUARY_SFX_DONE")


if __name__ == "__main__":
    main()
