"""
Build audio/ost_highway/manifest.json and audio/ost_highway/preview.html
for TOKYO DEATH HIGHWAY (東京死道) — 5 brand-new Pure Traditional Japanese Wagakki OSTs
plus cross-links to all other OST preview hubs.
"""

from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

THIS_DIR = Path(__file__).resolve().parent
ROOT = THIS_DIR.parent.parent
OUT_DIR = ROOT / "audio" / "ost_highway"
sys.path.insert(0, str(THIS_DIR))

from engine import find_ffmpeg


TRACKS = [
    {
        "id": "12",
        "key": "tdh_cruise",
        "phase": "drive",
        "category": "HIGHWAY CRUISE",
        "filename": "12_tdh_midnight_expressway.mp3",
        "title": "Tokyo Death Highway — Midnight Expressway",
        "jp": "東京死道 · 深夜高速",
        "usage": "Day/Dusk/Night expressway driving aboard the Armored HMV — hypnotic rolling 17-string Koto, Okedō-daiko & Shamisen road pulse",
        "trigger": "HMV engine running & cruising along Tokyo Death Highway (0–79 km)",
        "bpm": "108 BPM",
        "musical_key": "E Hirajōshi / In-Sen",
        "style": "17-String Bass Koto, 13-String Koto (Oshide), Tsugaru Shamisen (Tataki), Ō-daiko, Okedō-daiko, Shime-daiko, Chappa, Shakuhachi, Ryūteki, Shinobue, Kokyū, Hichiriki, Shō & Rain",
        "loop": True,
    },
    {
        "id": "13",
        "key": "tdh_scavenge",
        "phase": "scavenge",
        "category": "ROADSIDE SCAVENGE",
        "filename": "13_tdh_dead_konbini_scavenge.mp3",
        "title": "Dead Konbini — Roadside Scavenge",
        "jp": "廃コンビニ · 路肩探索",
        "usage": "Engine off / on-foot looting inside dead konbini, koban stations & roadside shrines — eerie 9-bar Iwato suspense",
        "trigger": "Squad exits parked HMV to scavenge roadside POIs",
        "bpm": "70 BPM (9-Bar Cycle)",
        "musical_key": "A Iwato / Hirajōshi",
        "style": "13-String Koto (Oshide), 17-String Bass Koto, Biwa Sawari, Weeping Kokyū, Shō Iwato Clusters, Mokugyo, Shakuhachi, Nohkan, Kotsuzumi, Ōtsuzumi, Bonshō, Orin, Kagura-suzu & Night Wind",
        "loop": True,
    },
    {
        "id": "14",
        "key": "tdh_pursuit",
        "phase": "combat",
        "category": "BLOOD MOON CHASE",
        "filename": "14_tdh_bloodmoon_pursuit.mp3",
        "title": "Hyakki Pursuit — Blood Moon Convoy",
        "jp": "百鬼追走 · 紅月突破",
        "usage": "Nightfall & Blood Moon moving highway chase — relentless galloping Kumi-Daiko & Tsugaru Shamisen turret battle",
        "trigger": "Nightfall / Blood Moon horde chasing the moving HMV convoy",
        "bpm": "148 BPM (Gallop)",
        "musical_key": "D In-Sen",
        "style": "Ō-daiko, Okedō-daiko, Shime-daiko, Chappa, Kane Battle Bell, Ōtsuzumi, Accelerating Hyōshigi, Dora Gong, 17-String Bass Koto, Tsugaru Shamisen (Tataki), 13-String Koto, Biwa, Shinobue, Ryūteki, Hichiriki, Shō & Nohkan",
        "loop": True,
    },
    {
        "id": "15",
        "key": "tdh_waystation",
        "phase": "safe",
        "category": "SAFE WAYSTATION",
        "filename": "15_tdh_shrine_waystation.mp3",
        "title": "Torii Waystation — Safe Haven Hearth",
        "jp": "鳥居関所 · 安息の灯",
        "usage": "Inside 10 km Safe Shrine Waystations — warm relief while trading, welding armor, refueling or ringing the Extraction Bell",
        "trigger": "Convoy pulls inside a fortified 10 km Safe Shrine Waystation",
        "bpm": "80 BPM",
        "musical_key": "G Yo / Ritsu",
        "style": "Dual 13-String Koto (Oshide & Glissandos), 17-String Bass Koto, Shakuhachi, Ryūteki, Kokyū, Shō Hearth Cluster, Kotsuzumi, Shamisen, Kagura-suzu, Orin, Bonshō & Shrine Rain",
        "loop": True,
    },
    {
        "id": "16",
        "key": "tdh_barrier_zero",
        "phase": "combat",
        "category": "80 KM BRIDGE CLIMAX",
        "filename": "16_tdh_barrier_zero_80km.mp3",
        "title": "Barrier Zero — 80 km Containment Bridge",
        "jp": "最終関門 · 80km防壁決戦",
        "usage": "Final 80 km Containment Bridge Siege & ∞ Yomi Overdrive — Jo-Ha-Kyū Samurai Horagai omen into 154 BPM full 20-instrument Wagakki war climax",
        "trigger": "Lowering Barrier Zero drawbridge at 80 km (or ∞ Overdrive milestones)",
        "bpm": "77 → 154 BPM (Jo-Ha-Kyū)",
        "musical_key": "C In-Sen",
        "style": "Samurai Horagai Conch, Giant Bonshō, Dora War Gong, Full Kodo Taiko Battery (Ō-daiko/Okedō/Shime/Chappa/Kane/Ōtsuzumi), Accelerating Hyōshigi, 17-String Bass Koto, Dual Tsugaru Shamisen & Koto, Biwa, Ryūteki, Shinobue, Hichiriki, Kokyū, Shō & Nohkan",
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

    for item in TRACKS:
        fpath = OUT_DIR / item["filename"]
        rec = dict(item)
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
                f'<audio controls loop preload="metadata" src="{item["filename"]}"></audio>'
                f'<div class="meta">READY &middot; {fmt_time(dur)} ({dur:.1f}s) &middot; {size_mb:.2f} MB (256 kbps MP3, 44.1 kHz Stereo, Seamless Loop) &middot; {item["bpm"]} &middot; {item["musical_key"]}</div>'
            )
        else:
            rec["status"] = "pending"
            player_html = f'<div class="meta pending">RENDERING... &middot; {item["bpm"]} &middot; {item["musical_key"]}</div>'
        enriched.append(rec)

        badge_cls = "badge hot" if item["phase"] == "combat" else ("badge safe" if item["phase"] == "safe" else "badge")
        cards_html.append(f"""
        <div class="card" data-phase="{item['phase']}">
          <div class="top">
            <span class="num">{item["id"]}</span>
            <div class="info">
              <div class="title-row">
                <span class="title">{item["title"]}</span>
                <span class="{badge_cls}">{item["category"]}</span>
              </div>
              <div class="jp">{item["jp"]} &mdash; {item["usage"]}</div>
              <div class="trig">IN-GAME TRIGGER: <strong>{item["trigger"]}</strong></div>
              <div class="inst">{item["style"]}</div>
            </div>
          </div>
          {player_html}
        </div>
        """)

    (OUT_DIR / "manifest.json").write_text(json.dumps(enriched, indent=2, ensure_ascii=False), encoding="utf-8")
    for tmp in ("_tdh_a.json", "_tdh_b.json"):
        p = OUT_DIR / tmp
        if p.is_file():
            p.unlink()

    html = f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8" />
<title>The Last Noobian — TOKYO DEATH HIGHWAY (東京死道) Wagakki OST</title>
<style>
  :root {{ --bg:#08090d; --card:#12141c; --border:#2b3142; --crimson:#e03c31; --amber:#f0b44c; --jade:#4ec9a3; --text:#f2ece4; --muted:#9aa1b2; --ok:#72db9e; }}
  body {{ background:radial-gradient(circle at top, #1d141c 0%, var(--bg) 65%); color:var(--text); font-family:"Segoe UI",system-ui,sans-serif; max-width:980px; margin:32px auto; padding:0 22px 54px; }}
  header {{ border-bottom:1px solid var(--border); padding-bottom:16px; margin-bottom:22px; }}
  .nav {{ display:flex; gap:10px; flex-wrap:wrap; margin-bottom:14px; font-size:12px; font-family:Consolas,monospace; }}
  .nav a {{ color:var(--amber); text-decoration:none; border:1px solid var(--border); padding:5px 10px; border-radius:3px; background:#141722; }}
  .nav a.active {{ background:var(--crimson); color:#fff; border-color:var(--crimson); }}
  h1 {{ color:var(--crimson); letter-spacing:2px; margin:0 0 6px; font-size:26px; text-transform:uppercase; }}
  p.sub {{ color:var(--muted); margin:0; font-size:13.5px; line-height:1.55; }}
  .stats {{ display:flex; gap:18px; flex-wrap:wrap; margin-top:12px; font-family:Consolas,monospace; font-size:12px; color:var(--amber); }}
  .card {{ background:var(--card); border:1px solid var(--border); border-left:4px solid var(--amber); padding:16px 18px; margin-bottom:14px; border-radius:4px; box-shadow:0 6px 22px rgba(0,0,0,0.44); }}
  .card[data-phase="combat"] {{ border-left-color:var(--crimson); }}
  .card[data-phase="safe"] {{ border-left-color:var(--jade); }}
  .top {{ display:flex; align-items:flex-start; gap:14px; margin-bottom:10px; }}
  .num {{ font-size:24px; font-weight:800; color:var(--amber); font-family:Consolas,monospace; line-height:1.1; min-width:34px; }}
  .info {{ flex:1; }}
  .title-row {{ display:flex; align-items:center; justify-content:space-between; gap:10px; flex-wrap:wrap; }}
  .title {{ font-size:16.5px; font-weight:700; }}
  .badge {{ font-size:10.5px; font-weight:700; letter-spacing:0.9px; padding:2px 8px; border-radius:2px; font-family:Consolas,monospace; background:var(--amber); color:#14110b; }}
  .badge.hot {{ background:var(--crimson); color:#fff; }}
  .badge.safe {{ background:var(--jade); color:#091713; }}
  .jp {{ font-size:12.5px; color:#d8d1c7; margin-top:3px; }}
  .trig {{ font-size:11.5px; color:var(--jade); margin-top:4px; font-family:Consolas,monospace; }}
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
      <a href="../ost_japanese/preview.html">Edition B: Pure Wagakki OST (9)</a>
      <a href="../ost_potion/preview.html">Potion Roulette OSTs (8)</a>
      <a class="active" href="preview.html">Tokyo Death Highway OST (5)</a>
    </div>
    <h1>Tokyo Death Highway &middot; 東京死道 (Pure Wagakki OST)</h1>
    <p class="sub"><strong>5 seamless-looping Pure Traditional Japanese <em>Wagakki</em> tracks</strong> built exclusively for the 3rd-place Endless Convoy mode &mdash; designed to crossfade seamlessly with your existing 9 Pure Wagakki boss, extraction &amp; downed cues (zero Western instruments). Starting any track auto-pauses the others.</p>
    <div class="stats">
      <span>TRACKS READY: {ready_count} / {len(TRACKS)}</span>
      <span>TOTAL RUNTIME: {fmt_time(total_dur)}</span>
      <span>ZERO WESTERN INSTRUMENTS</span>
      <span>ALL SEAMLESS LOOPS</span>
    </div>
  </header>
  {''.join(cards_html)}
<script>
  const audios = Array.from(document.querySelectorAll('audio'));
  audios.forEach(a => a.addEventListener('play', () => {{
    audios.forEach(other => {{ if (other !== a && !other.paused) other.pause(); }});
  }}));
</script>
</body>
</html>
"""
    (OUT_DIR / "preview.html").write_text(html, encoding="utf-8")
    print(f"Updated audio/ost_highway/manifest.json & preview.html ({ready_count}/{len(TRACKS)} ready, total {fmt_time(total_dur)})")


if __name__ == "__main__":
    build()
