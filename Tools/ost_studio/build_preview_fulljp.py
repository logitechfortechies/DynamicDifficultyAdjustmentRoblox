"""
Build audio/ost_japanese/manifest.json and audio/ost_japanese/preview.html
for the 100% Pure Traditional Japanese (Full Wagakki Orchestra) OST collection,
with a quick switch link to ../ost/preview.html (Resident Evil x Japanese Fusion).
"""

from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

THIS_DIR = Path(__file__).resolve().parent
ROOT = THIS_DIR.parent.parent
OUT_DIR = ROOT / "audio" / "ost_japanese"
sys.path.insert(0, str(THIS_DIR))

from engine import find_ffmpeg

TRACK_META = [
    {
        "id": "01",
        "key": "sanctuary",
        "category": "CALM THEME",
        "filename": "01_jp_kamiyama_shrine_calm.mp3",
        "title": "Kamiyama Mountain Shrine — Sanctuary",
        "jp": "神山神社 · 静寂",
        "usage": "Sanctuary Hub / Lobby — 100% Pure Traditional Japanese shrine safe room in rain (seamless loop)",
        "bpm": "62 BPM",
        "musical_key": "D In-Sen / Yo",
        "style": "Orin Singing Bowl, Gagaku Shō (Ichikotsu/In-Sen), 17-String Bass Koto, 13-String Koto (Oshide & Glissandos), Kokyū Bowed Lute, Ryūteki Dragon Flute, Shakuhachi, Hichiriki, Biwa, Mokugyo, Kotsuzumi, Kagura-suzu & Bonshō",
        "loop": True,
    },
    {
        "id": "02",
        "key": "explore",
        "category": "GAMEPLAY THEME",
        "filename": "02_jp_shimokawa_yokai_explore.mp3",
        "title": "Shimokawa Yōkai Patrol — Midnight Exploration",
        "jp": "下川妖怪巡回 · 探索",
        "usage": "Ward Gameplay / Exploration — Slow 64 BPM haunted exploration tightening to 84 BPM dread, pulling back to 64 BPM (seamless loop)",
        "bpm": "64 → 84 → 64 BPM",
        "musical_key": "E Hirajōshi / Iwato",
        "style": "Bonshō, Orin, Shō (Hyōjō/Hirajōshi), 17-String Bass Koto, 13-String Koto (Oshide), Biwa Sawari, Kokyū Bowed Swells, Hichiriki Embai, Shakuhachi, Nohkan, Mokugyo, Noh Kotsuzumi & Ōtsuzumi, Shime-daiko, Hyōshigi & Kagura-suzu",
        "loop": True,
    },
    {
        "id": "03",
        "key": "combat",
        "category": "HORDE TRIGGERED",
        "filename": "03_jp_horde_hyakki_yagyo.mp3",
        "title": "Hyakki Yagyō — Night Parade of 100 Demons",
        "jp": "百鬼夜行 · 群襲 (序破急)",
        "usage": "Ward Horde Triggered / Combat — Slow 72 BPM Horagai & Noh omen -> accelerating Hyōshigi Kizami -> 136 BPM Kumi-Daiko & Shamisen frenzy + mid-fight slow ambush reset (seamless loop)",
        "bpm": "72 → 136 BPM (Jo-Ha-Kyū)",
        "musical_key": "D In-Sen / Iwato",
        "style": "Horagai Conch, Dora Gong, Shō, Accelerating Hyōshigi Kizami, Ō-daiko, Okedō-daiko, Shime-daiko, Chappa Hand Cymbals, Kane Bell, 17-String Bass Koto, Tsugaru Shamisen (Tataki), 13-String Koto, Biwa Sawari, Ryūteki, Shinobue, Hichiriki, Kokyū & Nohkan",
        "loop": True,
    },
    {
        "id": "04",
        "key": "gacha",
        "category": "GACHA THEME",
        "filename": "04_jp_onmyo_shrine_gacha.mp3",
        "title": "Onmyō Lantern Vault — Sacred Shrine Reliquary",
        "jp": "陰陽霊匣 · 神楽蔵",
        "usage": "Sanctuary Cases / Gacha — Hypnotic late-night matsuri shrine vault with Koto, Shamisen, Kotsuzumi & Imperial Gagaku Mythic Ascension bridge (seamless loop)",
        "bpm": "88 BPM",
        "musical_key": "A Yo / Hirajōshi / Ōshiki",
        "style": "Kagura-suzu, Orin Bowl, Dual 13-String Koto (Oshide & Glissandos), 17-String Bass Koto, Shamisen, Ō-daiko, Okedō-daiko, Kotsuzumi, Chappa, Hyōshigi, Ryūteki, Shakuhachi, Shinobue, Kokyū, Hichiriki & Imperial Shō",
        "loop": True,
    },
    {
        "id": "05",
        "key": "boss_shogun",
        "category": "BOSS FIGHT 1",
        "filename": "05_jp_kurogane_shogun_boss.mp3",
        "title": "Kurogane no Oni — Cursed Shogun of Shimokawa",
        "jp": "黒鉄の鬼 · 武将決戦",
        "usage": "Raid Boss 1 — Slow 70 BPM Horagai conch & Noh Shogun stance -> accelerating Hyōshigi -> 136 BPM Phase I Kumi-Daiko war duel -> stark Orin/Nohkan Phase II drop -> 144 BPM War Climax (seamless loop)",
        "bpm": "70 → 136 → 76 → 144 BPM",
        "musical_key": "C In-Sen",
        "style": "Samurai Horagai Conch, Giant Bonshō & Dora War Gong, Shō, Noh Kotsuzumi/Ōtsuzumi, Biwa Sawari, Accelerating Hyōshigi, Kodo Ō-daiko/Okedō/Shime-daiko, Chappa, Kane Battle Bell, 17-String Bass Koto, Tsugaru Shamisen (Tataki), 13-String Koto, Ryūteki, Shinobue, Hichiriki, Kokyū & Nohkan",
        "loop": True,
    },
    {
        "id": "06",
        "key": "boss_tengu",
        "category": "BOSS FIGHT 2",
        "filename": "06_jp_daitengu_storm_boss.mp3",
        "title": "Yomi no Daitengu — Storm Lord of Shimokawa",
        "jp": "黄泉の大天狗 · 雷神嵐戦",
        "usage": "Raid Boss 2 — Slow 74 BPM Kagura-suzu storm altar -> accelerating thunder drums -> 144 BPM Phase I Dual-Koto hurricane -> Eye of the Storm -> 150 BPM Tempest of Yomi (seamless loop)",
        "bpm": "74 → 144 → 78 → 150 BPM",
        "musical_key": "F# Hirajōshi / Iwato",
        "style": "Kagura-suzu Storm Bells, Horagai Conch, Bonshō & Dora, Shō Tempest, Dual 13-String Koto 16th-Note Hurricane, Tsugaru Shamisen, 17-String Bass Koto, Raijin Multi-Taiko Halo (Ō-daiko/Okedō/Shime-daiko), Chappa, Kane, Ryūteki, Shinobue, Hichiriki, Kokyū & Nohkan Shrieks",
        "loop": True,
    },
    {
        "id": "07",
        "key": "extraction",
        "category": "EXTRACTION (60s)",
        "filename": "07_jp_raijin_extraction_60s.mp3",
        "title": "Raijin Evac — 60s Jo-Ha-Kyū Sprint",
        "jp": "最終撤収 · 雷神疾走 (60秒)",
        "usage": "Exact 60-Second Extraction Countdown — Slow 80 BPM Samurai Horagai & Bonshō alarm -> accelerating Hyōshigi Kizami -> 130→166 BPM Kumi-Daiko & Shamisen sprint -> synchronized Kabuki Dome stop",
        "bpm": "80 → 166 BPM (Exact 60s)",
        "musical_key": "F In-Sen",
        "style": "Horagai War Conch, Bonshō, Dora Gong, Shō, Hichiriki Embai, Accelerating Hyōshigi Kizami, Ō-daiko, Okedō, Shime-daiko, Chappa, Kane Bell, 17-String Bass Koto, Tsugaru Shamisen (Tataki), 13-String Koto, Biwa Sawari, Ryūteki, Shinobue, Kokyū & Nohkan Hishigi",
        "loop": False,
    },
    {
        "id": "08",
        "key": "interior",
        "category": "DARK AMBIENT",
        "filename": "08_jp_kaidan_blackout_ambient.mp3",
        "title": "Kaidan Blackout — Haunted Shrine Interiors",
        "jp": "怪談停電 · 廃墟深部",
        "usage": "Ward Interiors & BLACKOUT Event — 100% Pure Drumless Japanese Kaidan ghost-story horror soundscape (seamless loop)",
        "bpm": "56 BPM (Drumless)",
        "musical_key": "A Iwato",
        "style": "Icy Shō Iwato Clusters, Giant Bonshō & Dora, Buddhist Orin Bowls, Ghostly Echoing Mokugyo Knocks, Startling Biwa Sawari & Hyōshigi Cracks, Weeping Kokyū Dissonances, Phantom Kagura-suzu, Nohkan Breath/Shrieks, Hichiriki & Shakuhachi",
        "loop": True,
    },
    {
        "id": "09",
        "key": "downed",
        "category": "DOWNED (20s)",
        "filename": "09_jp_downed_last_breath_20s.mp3",
        "title": "Last Breath — Downed / Bleeding Out (20s)",
        "jp": "瀕死 · 命の鼓動 (20秒)",
        "usage": "Exact 20-Second Downed Bleed-Out Cue — Heavy Ō-daiko shock & ringing Orin bowl -> frantically accelerating Ō-daiko heartbeat, Kotsuzumi, Shime-daiko, Hyōshigi & Nohkan up to 164 BPM -> stark flatline cutoff",
        "bpm": "62 → 164 BPM (Exact 20s)",
        "musical_key": "D Iwato",
        "style": "Ō-daiko Heartbeat, Piercing Orin Tinnitus Bowl, Bonshō, Shō Iwato, Weeping Kokyū, Koto Oshide, Mokugyo, Kotsuzumi & Ōtsuzumi, Shime-daiko, Accelerating Hyōshigi Kizami, Hichiriki Cry, Kagura-suzu Spirits, Biwa Sawari & Nohkan Shriek",
        "loop": False,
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

    for item in TRACK_META:
        fpath = OUT_DIR / item["filename"]
        rec = dict(item)
        loop_attr = "loop" if item["loop"] else ""
        loop_tag = "Seamless Loop" if item["loop"] else "Exact-Duration One-Shot Cue"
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
                f'<audio controls {loop_attr} preload="metadata" src="{item["filename"]}"></audio>'
                f'<div class="meta">READY &middot; {fmt_time(dur)} ({dur:.1f}s) &middot; {size_mb:.2f} MB (256 kbps MP3, 44.1 kHz Stereo, {loop_tag}) &middot; {item["bpm"]} &middot; {item["musical_key"]}</div>'
            )
        else:
            rec["status"] = "pending"
            player_html = f'<div class="meta pending">RENDERING... &middot; {item["bpm"]} &middot; {item["musical_key"]}</div>'
        enriched.append(rec)

        badge_cls = "badge hot" if not item["loop"] else "badge"
        cards_html.append(f"""
        <div class="card">
          <div class="top">
            <span class="num">{item["id"]}</span>
            <div class="info">
              <div class="title-row">
                <span class="title">{item["title"]}</span>
                <span class="{badge_cls}">{item["category"]}</span>
              </div>
              <div class="jp">{item["jp"]} &mdash; {item["usage"]}</div>
              <div class="inst">{item["style"]}</div>
            </div>
          </div>
          {player_html}
        </div>
        """)

    (OUT_DIR / "manifest.json").write_text(json.dumps(enriched, indent=2, ensure_ascii=False), encoding="utf-8")

    html = f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8" />
<title>The Last Noobian — 100% Pure Traditional Japanese (Full Wagakki) OST</title>
<style>
  :root {{ --bg:#0a090e; --card:#14131c; --border:#312838; --vermilion:#d4382c; --gold:#e5b248; --text:#f0eadf; --muted:#a1988e; --ok:#6fcf97; }}
  body {{ background:radial-gradient(circle at top, #1d1522 0%, var(--bg) 62%); color:var(--text); font-family:"Segoe UI",system-ui,sans-serif; max-width:980px; margin:32px auto; padding:0 22px 48px; }}
  header {{ border-bottom:1px solid var(--border); padding-bottom:16px; margin-bottom:24px; }}
  .nav {{ display:flex; gap:10px; margin-bottom:14px; font-size:12px; font-family:Consolas,monospace; }}
  .nav a {{ color:var(--gold); text-decoration:none; border:1px solid var(--border); padding:5px 10px; border-radius:3px; background:#181522; }}
  .nav a.active {{ background:var(--vermilion); color:#fff; border-color:var(--vermilion); }}
  h1 {{ color:var(--vermilion); letter-spacing:2px; margin:0 0 6px; font-size:25px; text-transform:uppercase; }}
  p.sub {{ color:var(--muted); margin:0; font-size:13.5px; line-height:1.55; }}
  .stats {{ display:flex; gap:18px; flex-wrap:wrap; margin-top:12px; font-family:Consolas,monospace; font-size:12px; color:var(--gold); }}
  .card {{ background:var(--card); border:1px solid var(--border); border-left:4px solid var(--vermilion); padding:16px 18px; margin-bottom:14px; border-radius:4px; box-shadow:0 6px 20px rgba(0,0,0,0.38); }}
  .top {{ display:flex; align-items:flex-start; gap:14px; margin-bottom:10px; }}
  .num {{ font-size:24px; font-weight:800; color:var(--gold); font-family:Consolas,monospace; line-height:1.1; min-width:34px; }}
  .info {{ flex:1; }}
  .title-row {{ display:flex; align-items:center; justify-content:space-between; gap:10px; flex-wrap:wrap; }}
  .title {{ font-size:16.5px; font-weight:700; }}
  .badge {{ font-size:10.5px; font-weight:700; letter-spacing:1px; color:#111; background:var(--gold); padding:2px 8px; border-radius:2px; font-family:Consolas,monospace; }}
  .badge.hot {{ background:#e4483a; color:#fff; }}
  .jp {{ font-size:12.5px; color:#ccc2b4; margin-top:3px; }}
  .inst {{ font-size:11.5px; color:var(--muted); margin-top:4px; line-height:1.45; }}
  audio {{ width:100%; height:36px; margin-top:8px; filter:invert(0.92) hue-rotate(180deg); opacity:0.92; }}
  .meta {{ font-size:11.5px; color:var(--ok); margin-top:7px; font-family:Consolas,monospace; }}
  .meta.pending {{ color:#d4845a; }}
</style>
</head>
<body>
  <header>
    <div class="nav">
      <a href="../ost/preview.html">Edition A: Resident Evil &times; Japanese Fusion (Saved)</a>
      <a class="active" href="preview.html">Edition B: 100% Pure Traditional Japanese (Full Wagakki)</a>
    </div>
    <h1>The Last Noobian &middot; 100% Pure Traditional Japanese OST (和楽器)</h1>
    <p class="sub">Zero Western instruments &mdash; full 20-instrument traditional Japanese <em>Wagakki</em> orchestra: 17-String Bass Koto (<em>J&#363;shichigen</em>), 13-String Koto (<em>Oshide</em>), Tsugaru Shamisen (<em>Tataki</em>), Biwa (<em>Sawari</em>), Koky&#363; bowed lute, Gagaku Sh&#333; (<em>Aitake</em>), Hichiriki (<em>Embai</em>), Ry&#363;teki dragon flute, Shakuhachi, Shinobue, Nohkan (<em>Hishigi</em>), Samurai Horagai war conch, &#332;-daiko, Oked&#333;-daiko, Shime-daiko, Noh Kotsuzumi &amp; &#332;tsuzumi, Accelerating Hy&#333;shigi, Chappa hand cymbals, Kane bell, Dora gong, Bonsh&#333;, Orin bowl, Kagura-suzu &amp; Mokugyo.</p>
    <div class="stats">
      <span>TRACKS READY: {ready_count} / {len(TRACK_META)}</span>
      <span>TOTAL RUNTIME: {fmt_time(total_dur)}</span>
      <span>ZERO WESTERN INSTRUMENTS</span>
      <span>EXTRACTION: EXACT 60s</span>
      <span>DOWNED: EXACT 20s</span>
    </div>
  </header>
  {''.join(cards_html)}
</body>
</html>
"""
    (OUT_DIR / "preview.html").write_text(html, encoding="utf-8")
    print(f"Updated audio/ost_japanese/manifest.json & preview.html ({ready_count}/{len(TRACK_META)} ready, total {fmt_time(total_dur)})")


if __name__ == "__main__":
    build()
