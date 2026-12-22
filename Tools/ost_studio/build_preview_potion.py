"""
Build audio/ost_potion/manifest.json and audio/ost_potion/preview.html
Unifies all 8 Potion Roulette ("Kegare Cup") minigame OST candidates:
  - Tracks 01-02 (First Izakaya Jazz duo from ../ost_japanese/)
  - Tracks 03-08 (6 brand-new audition tracks across 6 distinct genres in audio/ost_potion/)
"""

from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

THIS_DIR = Path(__file__).resolve().parent
ROOT = THIS_DIR.parent.parent
OUT_DIR = ROOT / "audio" / "ost_potion"
JP_DIR = ROOT / "audio" / "ost_japanese"
sys.path.insert(0, str(THIS_DIR))

from engine import find_ffmpeg


BASE_TRACKS = [
    {
        "id": "01",
        "key": "pr_parlor_jazz",
        "pack": "orig",
        "vibe": "parlor",
        "category": "IZAKAYA JAZZ (ORIG)",
        "src": "../ost_japanese/10_pr_kegare_parlor_jazz.mp3",
        "path": JP_DIR / "10_pr_kegare_parlor_jazz.mp3",
        "filename": "10_pr_kegare_parlor_jazz.mp3",
        "title": "Kegare Cup — Velvet Lantern Swing",
        "jp": "穢れ盃 · 提灯ジャズ",
        "usage": "Original Parlor Jazz × Wagakki — warm candlelit Tokyo izakaya swing for Calm & Tipsy rounds",
        "recommended_for": "Round 1–2 / Calm & Tipsy Table",
        "bpm": "108 BPM (Swing)",
        "musical_key": "D Dorian / Miyako-bushi",
        "style": "Walking Upright Bass, Brushed Jazz Kit, Fender Rhodes, Vibraphone, Jazz Guitar, Muted Trumpet, Shakuhachi, Ryūteki, Tsugaru Shamisen, Koto, Kotsuzumi & Orin",
        "loop": True,
    },
    {
        "id": "02",
        "key": "pr_spiritum_jazz",
        "pack": "orig",
        "vibe": "intense",
        "category": "OVERCHARGED JAZZ (ORIG)",
        "src": "../ost_japanese/11_pr_spiritum_overcharged_jazz.mp3",
        "path": JP_DIR / "11_pr_spiritum_overcharged_jazz.mp3",
        "filename": "11_pr_spiritum_overcharged_jazz.mp3",
        "title": "Spiritum Lv.9 — Crimson Roulette Showdown",
        "jp": "精霊酒 · 紅蓮スウィング決戦",
        "usage": "Original Overcharged Jazz × Wagakki — blazing high-stakes swing for Unhinged & Spiritum Lv.9",
        "recommended_for": "Unhinged / Spiritum Overcharged",
        "bpm": "142 BPM (Fast Swing)",
        "musical_key": "D Minor / Phrygian-Miyako",
        "style": "Driving Upright Bass, Jazz Drum Kit, Fender Rhodes, Vibraphone, Alto Sax, Muted Trumpet, Brass Stabs, Tsugaru Shamisen, Koto, Ryūteki, Nohkan, Shime-daiko, Ō-daiko & Hyōshigi",
        "loop": True,
    },
    {
        "id": "03",
        "key": "pr_lounge",
        "pack": "new",
        "vibe": "parlor",
        "category": "NEW · ACID-JAZZ LOUNGE",
        "src": "03_velvet_kitsune_lounge.mp3",
        "path": OUT_DIR / "03_velvet_kitsune_lounge.mp3",
        "filename": "03_velvet_kitsune_lounge.mp3",
        "title": "Velvet Kitsune Lounge",
        "jp": "狐の隠れ家 · 夜のジャズ",
        "usage": "Persona-style midnight Tokyo acid-jazz lounge — effortlessly cool, classy speakeasy mind-game",
        "recommended_for": "Lobby / Calm Table / Main Parlor",
        "bpm": "104 BPM (Swing)",
        "musical_key": "F Minor 9",
        "style": "Grand Piano, Fender Rhodes, Fretless Bass, Brushed Jazz Kit & Cabasa, Jazz Guitar, Vibraphone, Koto, Shakuhachi, Kotsuzumi, Kagura-suzu & Rain",
        "loop": True,
    },
    {
        "id": "04",
        "key": "pr_funk",
        "pack": "new",
        "vibe": "intense",
        "category": "NEW · TOKYO PARLOR FUNK",
        "src": "04_yakuza_backalley_funk.mp3",
        "path": OUT_DIR / "04_yakuza_backalley_funk.mp3",
        "filename": "04_yakuza_backalley_funk.mp3",
        "title": "Yakuza Back-Alley Funk",
        "jp": "裏路地ファンク · 粋な勝負",
        "usage": "Kamurocho Shōwa-funk parlor groove — cocky, bouncy, ultra-catchy high-energy banter",
        "recommended_for": "Mid-Game / Tipsy / Card Trades",
        "bpm": "116 BPM (Funk 16ths)",
        "musical_key": "E Minor Dorian",
        "style": "Slap Bass, Clavinet, Fender Rhodes, Jazz Kit & Tambourine, Tenor Sax, Brass Stabs, Tsugaru Shamisen, Shime-daiko, Ryūteki & Hyōshigi",
        "loop": True,
    },
    {
        "id": "05",
        "key": "pr_horror_roulette",
        "pack": "new",
        "vibe": "intense",
        "category": "NEW · DARK ROULETTE PULSE",
        "src": "05_kegare_candle_and_dice.mp3",
        "path": OUT_DIR / "05_kegare_candle_and_dice.mp3",
        "filename": "05_kegare_candle_and_dice.mp3",
        "title": "Kegare Roulette — Candle & Dice",
        "jp": "穢れ博打 · 蝋燭と賽",
        "usage": "Buckshot Roulette × Japanese horror minimalist pulse — tense, sinister Russian-roulette dread",
        "recommended_for": "Low HP / Final Cup / Horror Mode",
        "bpm": "118 BPM (Clockwork)",
        "musical_key": "C# Phrygian",
        "style": "Analog Sub-Bass, TR-808 Clockwork Kit, Harpsichord, Detuned Dark Piano, Biwa Sawari, Shō Aitake, Ō-daiko, Ōtsuzumi, Nohkan, Hyōshigi & Orin",
        "loop": True,
    },
    {
        "id": "06",
        "key": "pr_bossa",
        "pack": "new",
        "vibe": "parlor",
        "category": "NEW · TEAHOUSE BOSSA NOVA",
        "src": "06_sakura_midnight_bossa.mp3",
        "path": OUT_DIR / "06_sakura_midnight_bossa.mp3",
        "filename": "06_sakura_midnight_bossa.mp3",
        "title": "Sakura Bossa — Midnight Teahouse",
        "jp": "夜桜ボッサ · 甘美な茶房",
        "usage": "Silky Shibuya-kei Japanese Bossa Nova — charming, tipsy, cozy Kyoto teahouse lounge",
        "recommended_for": "Chill / Tipsy / Between-Matches Lounge",
        "bpm": "124 BPM (Bossa Clave)",
        "musical_key": "A Minor 9 / C Major 9",
        "style": "Nylon Acoustic Guitar, Acoustic Upright Bass, Bossa Cross-Stick & Cabasa, Flute, Shakuhachi, Koto Oshide, Vibraphone, Rhodes & Kagura-suzu",
        "loop": True,
    },
    {
        "id": "07",
        "key": "pr_trickster",
        "pack": "new",
        "vibe": "parlor",
        "category": "NEW · TRICKSTER GYPSY-SWING",
        "src": "07_onmyo_fox_trickster_swing.mp3",
        "path": OUT_DIR / "07_onmyo_fox_trickster_swing.mp3",
        "filename": "07_onmyo_fox_trickster_swing.mp3",
        "title": "Onmyo Ragtime — Fox Trickster's Swing",
        "jp": "妖狐の戯れ · 陰陽ラグタイム",
        "usage": "Cuphead/Touhou mischievous kitsune parlor swing — playful, cheeky, theatrical sleight-of-hand",
        "recommended_for": "Keeper Bluffing / Tricks / Playful Duel",
        "bpm": "132 BPM (Stride Swing)",
        "musical_key": "G Harmonic Minor",
        "style": "Upright Bass, Pizzicato Strings, Stride Piano, Clarinet, Bandoneon, Xylophone, Brush Slap Kit, Tsugaru Shamisen, Kotsuzumi, Mokugyo & Hyōshigi",
        "loop": True,
    },
    {
        "id": "08",
        "key": "pr_bigband",
        "pack": "new",
        "vibe": "intense",
        "category": "NEW · ALL-IN BIG-BAND CLIMAX",
        "src": "08_blood_moon_all_in_bigband.mp3",
        "path": OUT_DIR / "08_blood_moon_all_in_bigband.mp3",
        "filename": "08_blood_moon_all_in_bigband.mp3",
        "title": "Blood Moon All-In — Final Pour",
        "jp": "紅月の大勝負 · 絶頂スウィング",
        "usage": "Kakegurui-style high-stakes big-band jazz × Taiko & Shamisen showdown for final rounds & Spiritum",
        "recommended_for": "Sudden Death / Overcharged / Spiritum Climax",
        "bpm": "152 BPM (Big-Band Swing)",
        "musical_key": "B Minor / Hirajoshi Blues",
        "style": "Double-Time Upright Bass, Jazz Kit Ride Bell, Brass Section, Trumpet, Alto & Tenor Sax, Grand Piano, Tsugaru Shamisen, Ryūteki, Nohkan, Ō-daiko, Shime-daiko & Hyōshigi",
        "loop": True,
    },
]


def probe_duration(path: Path) -> float:
    ff = find_ffmpeg()
    try:
        proc = subprocess.run([ff, "-i", str(path)], capture_output=True, text=True)
        for line in proc.stderr.splitlines():
            if "Duration:" in line:
                part = line.split("Duration:")[1].split(",")[0].strip()
                h, m, s = part.split(":")
                return round(int(h) * 3600 + int(m) * 60 + float(s), 2)
    except Exception:
        pass
    return 0.0


def fmt_time(sec: float) -> str:
    m = int(sec // 60)
    s = int(round(sec % 60))
    if s == 60:
        m += 1
        s = 0
    return f"{m}:{s:02d}"


def build():
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    enriched = []
    cards_html = []
    total_dur = 0.0
    ready_count = 0

    for item in BASE_TRACKS:
        fpath: Path = item["path"]
        rec = {k: v for k, v in item.items() if k != "path"}
        if fpath.is_file():
            dur = probe_duration(fpath)
            size_mb = fpath.stat().st_size / (1024 * 1024)
            rec["duration_sec"] = dur
            rec["duration_fmt"] = fmt_time(dur)
            rec["size_mb"] = round(size_mb, 2)
            rec["status"] = "ready"
            total_dur += dur
            ready_count += 1
            player_html = (
                f'<audio controls loop preload="metadata" src="{item["src"]}"></audio>'
                f'<div class="meta">READY &middot; {fmt_time(dur)} ({dur:.1f}s) &middot; {size_mb:.2f} MB (256 kbps MP3, 44.1 kHz Stereo, Seamless Loop) &middot; {item["bpm"]} &middot; {item["musical_key"]}</div>'
            )
        else:
            rec["status"] = "pending"
            player_html = f'<div class="meta pending">RENDERING... &middot; {item["bpm"]} &middot; {item["musical_key"]}</div>'
        enriched.append(rec)

        badge_cls = "badge new" if item["pack"] == "new" else "badge orig"
        if item["vibe"] == "intense" and item["pack"] == "new":
            badge_cls = "badge hot"
        cards_html.append(f"""
        <div class="card" data-pack="{item['pack']}" data-vibe="{item['vibe']}">
          <div class="top">
            <span class="num">{item["id"]}</span>
            <div class="info">
              <div class="title-row">
                <span class="title">{item["title"]}</span>
                <span class="{badge_cls}">{item["category"]}</span>
              </div>
              <div class="jp">{item["jp"]} &mdash; {item["usage"]}</div>
              <div class="fit">BEST FIT: <strong>{item["recommended_for"]}</strong></div>
              <div class="inst">{item["style"]}</div>
            </div>
          </div>
          {player_html}
        </div>
        """)

    (OUT_DIR / "manifest.json").write_text(json.dumps(enriched, indent=2, ensure_ascii=False), encoding="utf-8")

    # Clean up temporary per-pack json files if present
    for tmp in ("_pack_a.json", "_pack_b.json"):
        p = OUT_DIR / tmp
        if p.is_file():
            p.unlink()

    html = f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8" />
<title>The Last Noobian — Kegare Cup Potion Roulette Minigame OST Audition (8 Tracks)</title>
<style>
  :root {{ --bg:#0b0811; --card:#161121; --border:#362848; --accent:#e85d3f; --gold:#f0be59; --teal:#5ad2c4; --text:#f4ede3; --muted:#a89db3; --ok:#75d99e; }}
  body {{ background:radial-gradient(circle at top, #241634 0%, var(--bg) 65%); color:var(--text); font-family:"Segoe UI",system-ui,sans-serif; max-width:980px; margin:32px auto; padding:0 22px 54px; }}
  header {{ border-bottom:1px solid var(--border); padding-bottom:16px; margin-bottom:20px; }}
  .nav {{ display:flex; gap:10px; flex-wrap:wrap; margin-bottom:14px; font-size:12px; font-family:Consolas,monospace; }}
  .nav a {{ color:var(--gold); text-decoration:none; border:1px solid var(--border); padding:5px 10px; border-radius:3px; background:#191426; }}
  .nav a.active {{ background:var(--accent); color:#fff; border-color:var(--accent); }}
  h1 {{ color:var(--gold); letter-spacing:1.6px; margin:0 0 6px; font-size:25px; text-transform:uppercase; }}
  p.sub {{ color:var(--muted); margin:0; font-size:13.5px; line-height:1.55; }}
  .stats {{ display:flex; gap:18px; flex-wrap:wrap; margin-top:12px; font-family:Consolas,monospace; font-size:12px; color:var(--teal); }}
  .filters {{ display:flex; gap:8px; flex-wrap:wrap; margin:0 0 18px; }}
  .filters button {{ background:#1b152a; color:var(--text); border:1px solid var(--border); padding:6px 12px; border-radius:3px; font-family:Consolas,monospace; font-size:12px; cursor:pointer; }}
  .filters button.active {{ background:var(--gold); color:#140e1c; border-color:var(--gold); font-weight:700; }}
  .card {{ background:var(--card); border:1px solid var(--border); border-left:4px solid var(--gold); padding:16px 18px; margin-bottom:14px; border-radius:4px; box-shadow:0 6px 22px rgba(0,0,0,0.42); }}
  .card[data-pack="new"] {{ border-left-color:var(--teal); }}
  .card[data-vibe="intense"][data-pack="new"] {{ border-left-color:var(--accent); }}
  .card.hidden {{ display:none; }}
  .top {{ display:flex; align-items:flex-start; gap:14px; margin-bottom:10px; }}
  .num {{ font-size:24px; font-weight:800; color:var(--gold); font-family:Consolas,monospace; line-height:1.1; min-width:34px; }}
  .info {{ flex:1; }}
  .title-row {{ display:flex; align-items:center; justify-content:space-between; gap:10px; flex-wrap:wrap; }}
  .title {{ font-size:16.5px; font-weight:700; }}
  .badge {{ font-size:10.5px; font-weight:700; letter-spacing:0.9px; padding:2px 8px; border-radius:2px; font-family:Consolas,monospace; }}
  .badge.orig {{ background:#342a46; color:#d8cde8; }}
  .badge.new {{ background:var(--teal); color:#0b1316; }}
  .badge.hot {{ background:var(--accent); color:#fff; }}
  .jp {{ font-size:12.5px; color:#d7cde0; margin-top:3px; }}
  .fit {{ font-size:11.5px; color:var(--gold); margin-top:4px; font-family:Consolas,monospace; }}
  .inst {{ font-size:11.5px; color:var(--muted); margin-top:4px; line-height:1.45; }}
  audio {{ width:100%; height:36px; margin-top:8px; filter:invert(0.92) hue-rotate(180deg); opacity:0.94; }}
  .meta {{ font-size:11.5px; color:var(--ok); margin-top:7px; font-family:Consolas,monospace; }}
  .meta.pending {{ color:#e49b66; }}
</style>
</head>
<body>
  <header>
    <div class="nav">
      <a href="../ost/preview.html">Edition A: RE &times; JP Fusion</a>
      <a href="../ost_japanese/preview.html">Edition B: Pure Wagakki OST</a>
      <a class="active" href="preview.html">Potion Roulette Minigame OSTs (8 Tracks)</a>
    </div>
    <h1>Kegare Cup &middot; Potion Roulette Minigame OST Audition</h1>
    <p class="sub">All <strong>8 seamless-looping</strong> Potion Roulette ("Kegare Cup") candidates &mdash; the original 2 Izakaya Jazz &times; Wagakki tracks (<strong>01&ndash;02</strong>) plus <strong>6 brand-new genres (03&ndash;08)</strong>: Midnight Acid-Jazz Lounge, Sh&#333;wa Tokyo Parlor Funk, Dark Buckshot-Style Roulette Pulse, Kyoto Teahouse Bossa Nova, Kitsune Gypsy-Ragtime Swing, and Kakegurui All-In Big-Band Showdown. Starting any track automatically pauses the others for instant A/B auditioning.</p>
    <div class="stats">
      <span>TRACKS READY: {ready_count} / {len(BASE_TRACKS)}</span>
      <span>TOTAL RUNTIME: {fmt_time(total_dur)}</span>
      <span>NEW ADDITIONS: 6 TRACKS</span>
      <span>ALL SEAMLESS LOOPS</span>
    </div>
  </header>

  <div class="filters">
    <button class="active" data-filter="all">ALL TRACKS (8)</button>
    <button data-filter="new">NEW PACK ONLY (6)</button>
    <button data-filter="parlor">CALM / LOUNGE / PLAYFUL (4)</button>
    <button data-filter="intense">HIGH-ENERGY / DARK / CLIMAX (4)</button>
  </div>

  {''.join(cards_html)}

<script>
  const audios = Array.from(document.querySelectorAll('audio'));
  audios.forEach(a => a.addEventListener('play', () => {{
    audios.forEach(other => {{ if (other !== a && !other.paused) other.pause(); }});
  }}));
  const buttons = Array.from(document.querySelectorAll('.filters button'));
  const cards = Array.from(document.querySelectorAll('.card'));
  buttons.forEach(btn => btn.addEventListener('click', () => {{
    buttons.forEach(b => b.classList.remove('active'));
    btn.classList.add('active');
    const f = btn.dataset.filter;
    cards.forEach(c => {{
      const show = f === 'all' || (f === 'new' && c.dataset.pack === 'new') || c.dataset.vibe === f;
      c.classList.toggle('hidden', !show);
    }});
  }}));
</script>
</body>
</html>
"""
    (OUT_DIR / "preview.html").write_text(html, encoding="utf-8")
    print(f"Updated audio/ost_potion/manifest.json & preview.html ({ready_count}/{len(BASE_TRACKS)} ready, total {fmt_time(total_dur)})")


if __name__ == "__main__":
    build()
