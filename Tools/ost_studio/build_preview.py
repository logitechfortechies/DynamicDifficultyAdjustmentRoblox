"""
Update audio/ost/manifest.json and build the Resident Evil x Traditional Japanese (Wagakki)
browser OST audition player (audio/ost/preview.html) for all 9 tracks.
"""

from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

THIS_DIR = Path(__file__).resolve().parent
ROOT = THIS_DIR.parent.parent
OUT_DIR = ROOT / "audio" / "ost"
sys.path.insert(0, str(THIS_DIR))

from engine import find_ffmpeg

TRACK_META = [
    {
        "id": "01",
        "key": "sanctuary",
        "category": "CALM THEME",
        "filename": "01_kamiyama_sanctuary_calm.mp3",
        "title": "Kamiyama Sanctuary — Japanese Shrine × RE Safe Room",
        "jp": "神山神社 · 避難所",
        "usage": "Sanctuary Hub / Lobby — Slow 64 BPM lantern-lit shrine safe room (seamless loop)",
        "bpm": "64 BPM",
        "musical_key": "D Minor (Aeolian + In-Sen)",
        "style": "Orin Singing Bowl, Gagaku Shō (Aitake), Kagura-suzu Bells, Koto (Oshide pitch-bends), Biwa, RE Felt Piano, Rhodes, Shakuhachi, Hichiriki, Cello & Shrine Rain",
        "director_slot": "CUSTOM_OST.sanctuary",
        "loop": True,
    },
    {
        "id": "02",
        "key": "explore",
        "category": "GAMEPLAY THEME",
        "filename": "02_shimokawa_night_patrol_gameplay.mp3",
        "title": "Shimokawa Night Patrol — Slow-to-Creeping Exploration",
        "jp": "下川地区 · 夜間巡回",
        "usage": "Ward Gameplay / Exploration — Starts slow (66 BPM), tightens to 84 BPM BuildUp dread, pulls back to 66 BPM (seamless loop)",
        "bpm": "66 → 84 → 66 BPM",
        "musical_key": "E Minor (Hirajōshi + Phrygian b2)",
        "style": "Bonshō Temple Bell, Shō (Hyōjō/Hirajōshi clusters), Noh Kotsuzumi & Ōtsuzumi, Biwa (Sawari buzz), Hichiriki (Embai glides), Nohkan, RE Lonely Piano, Tremolo Strings & Hyōshigi",
        "director_slot": "CUSTOM_OST.explore",
        "loop": True,
    },
    {
        "id": "03",
        "key": "combat",
        "category": "HORDE TRIGGERED",
        "filename": "03_alley_contact_horde_combat.mp3",
        "title": "Alley Contact & Horde — Jo-Ha-Kyū Combat Escalation",
        "jp": "接敵 · 群襲 (序破急)",
        "usage": "Ward Combat / Horde Triggered — Slow ominous Noh/Shō opening (74 BPM) -> accelerating Hyōshigi Kizami -> fast 136 BPM Horde Frenzy + mid-fight slow-to-fast ambush reset",
        "bpm": "74 → 136 BPM (Jo-Ha-Kyū)",
        "musical_key": "D Phrygian / In-Sen / Iwato",
        "style": "Accelerating Kabuki Hyōshigi Kizami, Shime-daiko, Ō-daiko, Atarigane/Kane Bell, Biwa Sawari, Tsugaru Shamisen, Hichiriki, Shinobue, Nohkan, RE Analog Bass & Horror Strings",
        "director_slot": "CUSTOM_OST.combat",
        "loop": True,
    },
    {
        "id": "04",
        "key": "gacha",
        "category": "GACHA THEME",
        "filename": "04_onmyo_reliquary_gacha.mp3",
        "title": "Onmyo Reliquary — RE4 Serenity × Shinto Shrine Vault",
        "jp": "陰陽聖遺物 · 霊匣",
        "usage": "Sanctuary Cases / Reliquary Unbox — Hypnotic RE4 Merchant groove fused with sacred shrine bells, Koto glissandos & Mythic Gagaku Shō bridge (seamless loop)",
        "bpm": "86 BPM",
        "musical_key": "A Minor (Minor 9th + Ōshiki Gagaku)",
        "style": "Kagura-suzu, Orin Bowl, Nylon Guitar, 13-String Koto (Oshide & Glissando), Harp, FM Rhodes, Vibraphone, Kotsuzumi + Brush Kit, Fretless Bass, Shakuhachi & Mythic Shō Choir Bridge",
        "director_slot": "CUSTOM_OST.gacha (Cases Tab)",
        "loop": True,
    },
    {
        "id": "05",
        "key": "boss_shogun",
        "category": "BOSS FIGHT 1",
        "filename": "05_kurogane_no_oni_boss.mp3",
        "title": "Kurogane no Oni — Cursed Shogun (Jo-Ha-Kyū Boss)",
        "jp": "黒鉄の鬼 · 決戦",
        "usage": "Raid Boss 1 (Castle Courtyard Cursed Well) — Slow 72 BPM Noh Shogun ritual -> accelerating Hyōshigi -> 134 BPM Phase I -> slow Kegare drop -> 142 BPM Phase II War Climax",
        "bpm": "72 → 134 → 78 → 142 BPM",
        "musical_key": "C Minor (Harmonic Minor + In-Sen)",
        "style": "Giant Bonshō Gong, Shō Omen, Noh Kotsuzumi/Ōtsuzumi, Biwa Sawari, Accelerating Hyōshigi, Ō-daiko & Shime-daiko, Kane Battle Bell, Tsugaru Shamisen, Hichiriki, Nohkan, RE Gothic Choir & Brass",
        "director_slot": "CUSTOM_OST.boss",
        "loop": True,
    },
    {
        "id": "06",
        "key": "boss_tengu",
        "category": "BOSS FIGHT 2",
        "filename": "06_yomi_no_daitengu_boss.mp3",
        "title": "Yomi no Daitengu — Storm Lord (Jo-Ha-Kyū Boss)",
        "jp": "黄泉の大天狗 · 嵐戦",
        "usage": "Raid Boss 2 (Sakura Park Storm Altar) — Slow 76 BPM Kagura-suzu storm ritual -> accelerating thunder drums -> 142 BPM Phase I -> Eye of the Storm -> 148 BPM Tempest of Yomi",
        "bpm": "76 → 142 → 80 → 148 BPM",
        "musical_key": "F# Minor (Phrygian / Harmonic Minor)",
        "style": "Kagura-suzu Storm Bells, Shō Tempest Cluster, Nohkan Wind Shrieks, Baroque Harpsichord × 13-String Koto 16ths, Raijin Thunder Drums, Kane Bell, Storm Choir & Lightning Synth Arp",
        "director_slot": "CUSTOM_OST.boss_tengu",
        "loop": True,
    },
    {
        "id": "07",
        "key": "extraction",
        "category": "EXTRACTION (60s)",
        "filename": "07_final_evac_extraction_60s.mp3",
        "title": "Final Evac — Raijin Inbound (60s Jo-Ha-Kyū Sprint)",
        "jp": "最終撤収 · 雷神進入 (60秒)",
        "usage": "Exact 60-Second Extraction Countdown — Slow 82 BPM shrine alarm -> accelerating Hyōshigi Kizami -> 128→162 BPM relentless sprint -> synchronized Kabuki Dome finale",
        "bpm": "82 → 162 BPM (Exact 60s)",
        "musical_key": "F Minor (In-Sen Inflection)",
        "style": "Bonshō, Shō, Hichiriki Embai, Accelerating Hyōshigi Kizami, Shime-daiko & Ō-daiko, Kane Bell, Tsugaru Shamisen, RE 16th Countdown Arp, Gothic Choir, Nohkan Hishigi & Brass",
        "director_slot": "CUSTOM_OST.extraction (60s cue)",
        "loop": False,
    },
    {
        "id": "08",
        "key": "interior",
        "category": "DARK AMBIENT",
        "filename": "08_ward_blackout_ambient.mp3",
        "title": "Ward Blackout & Interiors — Kaidan Ghost-Story Drone",
        "jp": "停電 · 怪談廃墟",
        "usage": "Ward Interiors & BLACKOUT Event — Drumless RE Basement × Japanese Kaidan ghost-story terror (seamless loop)",
        "bpm": "58 BPM (Drumless)",
        "musical_key": "A Iwato / Atonal",
        "style": "Icy Shō Iwato Clusters, Buddhist Orin Bowls, 50 Hz Japanese Fluorescent Hum, Startling Biwa Sawari & Hyōshigi Corridor Cracks, Phantom Kagura-suzu, Nohkan Breath & Bowed Metal",
        "director_slot": "CUSTOM_OST.interior",
        "loop": True,
    },
    {
        "id": "09",
        "key": "downed",
        "category": "DOWNED (20s)",
        "filename": "09_downed_bleedout_20s.mp3",
        "title": "Last Breath — Downed / Bleeding Out (20s Jo-Ha-Kyū)",
        "jp": "瀕死 · 命の鼓動 (20秒)",
        "usage": "Exact 20-Second Downed Bleed-Out Cue — Slow 64 BPM concussion shock & ringing Orin bowl -> frantically accelerating heartbeat, Shime-daiko & Hyōshigi up to 162 BPM -> stark flatline cutoff",
        "bpm": "64 → 162 BPM (Exact 20s)",
        "musical_key": "D Iwato (Tritone + b2 Panic)",
        "style": "Concussion Sub-Boom, Piercing Orin Tinnitus Bell, Shō Iwato Cluster, Koto Oshide, Accelerating Heartbeat & Shime-daiko, Hyōshigi Kizami, Hichiriki Cry, Kagura-suzu & Nohkan Shriek",
        "director_slot": "Downed / Bleed-Out Client Cue (20s)",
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
          <div class="slot">Slot: <code>{item["director_slot"]}</code></div>
        </div>
        """)

    (OUT_DIR / "manifest.json").write_text(json.dumps(enriched, indent=2, ensure_ascii=False), encoding="utf-8")

    html = f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8" />
<title>The Last Noobian — Japanese Wagakki × Resident Evil OST</title>
<style>
  :root {{ --bg:#09080c; --card:#141219; --border:#2b2430; --crimson:#d9322c; --gold:#e5a93c; --text:#ede7dc; --muted:#9a9188; --ok:#6fcf97; }}
  body {{ background:radial-gradient(circle at top, #1b1218 0%, var(--bg) 62%); color:var(--text); font-family:"Segoe UI",system-ui,sans-serif; max-width:980px; margin:32px auto; padding:0 22px 48px; }}
  header {{ border-bottom:1px solid var(--border); padding-bottom:16px; margin-bottom:24px; }}
  h1 {{ color:var(--crimson); letter-spacing:2px; margin:0 0 6px; font-size:25px; text-transform:uppercase; }}
  p.sub {{ color:var(--muted); margin:0; font-size:13.5px; line-height:1.55; }}
  .stats {{ display:flex; gap:18px; flex-wrap:wrap; margin-top:12px; font-family:Consolas,monospace; font-size:12px; color:var(--gold); }}
  .card {{ background:var(--card); border:1px solid var(--border); border-left:4px solid var(--crimson); padding:16px 18px; margin-bottom:14px; border-radius:4px; box-shadow:0 6px 20px rgba(0,0,0,0.35); }}
  .top {{ display:flex; align-items:flex-start; gap:14px; margin-bottom:10px; }}
  .num {{ font-size:24px; font-weight:800; color:var(--gold); font-family:Consolas,monospace; line-height:1.1; min-width:34px; }}
  .info {{ flex:1; }}
  .title-row {{ display:flex; align-items:center; justify-content:space-between; gap:10px; flex-wrap:wrap; }}
  .title {{ font-size:16.5px; font-weight:700; }}
  .badge {{ font-size:10.5px; font-weight:700; letter-spacing:1px; color:#111; background:var(--gold); padding:2px 8px; border-radius:2px; font-family:Consolas,monospace; }}
  .badge.hot {{ background:#e4483a; color:#fff; }}
  .jp {{ font-size:12.5px; color:#c8beb0; margin-top:3px; }}
  .inst {{ font-size:11.5px; color:var(--muted); margin-top:4px; line-height:1.45; }}
  audio {{ width:100%; height:36px; margin-top:8px; filter:invert(0.92) hue-rotate(180deg); opacity:0.92; }}
  .meta {{ font-size:11.5px; color:var(--ok); margin-top:7px; font-family:Consolas,monospace; }}
  .meta.pending {{ color:#d4845a; }}
  .slot {{ font-size:11px; color:var(--muted); margin-top:4px; font-family:Consolas,monospace; }}
  code {{ color:#e8c47a; background:#1e1a24; padding:1px 5px; border-radius:2px; }}
</style>
</head>
<body>
  <header>
    <h1>The Last Noobian &middot; Traditional Japanese &times; Resident Evil OST</h1>
    <p class="sub">Fuses authentic physically-synthesized Japanese <em>wagakki</em> (Sh&#333; Aitake, Biwa Sawari, Hichiriki Embai, Nohkan Hishigi, Noh Kotsuzumi &amp; &#332;tsuzumi, Accelerating Kabuki Hy&#333;shigi Kizami, Kagura-suzu, Orin Singing Bowl, Shime-daiko, Kane Bell, Koto Oshide) with 1996&ndash;2004 PS1/PS2 Resident Evil survival-horror orchestration &amp; <em>Jo-Ha-Ky&#363;</em> (slow-to-fast) tempo escalation.</p>
    <div class="stats">
      <span>TRACKS READY: {ready_count} / {len(TRACK_META)}</span>
      <span>TOTAL RUNTIME: {fmt_time(total_dur)}</span>
      <span>EXTRACTION: EXACT 60s</span>
      <span>DOWNED: EXACT 20s</span>
      <span>BOSSES: ~3 MIN EACH</span>
    </div>
  </header>
  {''.join(cards_html)}
</body>
</html>
"""
    (OUT_DIR / "preview.html").write_text(html, encoding="utf-8")
    print(f"Updated manifest.json & preview.html ({ready_count}/{len(TRACK_META)} ready, total {fmt_time(total_dur)})")


if __name__ == "__main__":
    build()
