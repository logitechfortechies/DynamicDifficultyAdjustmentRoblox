"""
Build audio/ost_highway/manifest.json + preview.html
and audio/sfx_highway/manifest.json + preview.html
for TOKYO DEATH HIGHWAY (東京死道) — Classic Convoy OST (12–16) + 04:44 Time Loop OST (17–21)
and Complete Highway & Time Loop SFX (01–26, including 16a–16f) with Roblox Open Cloud Asset IDs.
"""

from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

THIS_DIR = Path(__file__).resolve().parent
ROOT = THIS_DIR.parent.parent
OST_DIR = ROOT / "audio" / "ost_highway"
SFX_DIR = ROOT / "audio" / "sfx_highway"
IDS_FILE = ROOT / "Tools" / "highway_audio_ids.json"
sys.path.insert(0, str(THIS_DIR))

from engine import find_ffmpeg


OST_TRACKS = [
    {
        "id": "12",
        "key": "tdh_cruise",
        "id_key": "cruise",
        "phase": "drive",
        "category": "HIGHWAY CRUISE",
        "filename": "12_tdh_midnight_expressway.mp3",
        "title": "Tokyo Death Highway — Midnight Expressway",
        "jp": "東京死道 · 深夜高速",
        "usage": "Day/Dusk/Night expressway driving aboard the Armored HMV — hypnotic rolling 17-string Koto, Okedō-daiko & Shamisen road pulse",
        "trigger": "HMV engine running & cruising along Tokyo Death Highway (Loops 3–5 & Classic)",
        "bpm": "108 BPM",
        "musical_key": "E Hirajōshi / In-Sen",
        "style": "17-String Bass Koto, 13-String Koto (Oshide), Tsugaru Shamisen (Tataki), Ō-daiko, Okedō-daiko, Shime-daiko, Chappa, Shakuhachi, Ryūteki, Shinobue, Kokyū, Hichiriki, Shō & Rain",
        "loop": True,
    },
    {
        "id": "13",
        "key": "tdh_scavenge",
        "id_key": "scavenge",
        "phase": "scavenge",
        "category": "ROADSIDE SCAVENGE",
        "filename": "13_tdh_dead_konbini_scavenge.mp3",
        "title": "Dead Konbini — Roadside Scavenge",
        "jp": "廃コンビニ · 路肩探索",
        "usage": "Engine off / on-foot looting inside dead konbini, koban stations & roadside shrines — eerie 9-bar Iwato suspense",
        "trigger": "Squad exits parked HMV to scavenge roadside POIs (Loops 3–5 & Classic)",
        "bpm": "70 BPM (9-Bar Cycle)",
        "musical_key": "A Iwato / Hirajōshi",
        "style": "13-String Koto (Oshide), 17-String Bass Koto, Biwa Sawari, Weeping Kokyū, Shō Iwato Clusters, Mokugyo, Shakuhachi, Nohkan, Kotsuzumi, Ōtsuzumi, Bonshō, Orin, Kagura-suzu & Night Wind",
        "loop": True,
    },
    {
        "id": "14",
        "key": "tdh_pursuit",
        "id_key": "pursuit",
        "phase": "combat",
        "category": "BLOOD MOON CHASE",
        "filename": "14_tdh_bloodmoon_pursuit.mp3",
        "title": "Hyakki Pursuit — Blood Moon Convoy",
        "jp": "百鬼追走 · 紅月突破",
        "usage": "Nightfall & Blood Moon moving highway chase (Loops 6+ hunted road) — relentless galloping Kumi-Daiko & Tsugaru Shamisen",
        "trigger": "Blood Moon / Loop 6+ hunted highway pursuit",
        "bpm": "148 BPM (Gallop)",
        "musical_key": "D In-Sen",
        "style": "Ō-daiko, Okedō-daiko, Shime-daiko, Chappa, Kane Battle Bell, Ōtsuzumi, Accelerating Hyōshigi, Dora Gong, 17-String Bass Koto, Tsugaru Shamisen (Tataki), 13-String Koto, Biwa, Shinobue, Ryūteki, Hichiriki, Shō & Nohkan",
        "loop": True,
    },
    {
        "id": "15",
        "key": "tdh_waystation",
        "id_key": "waystation",
        "phase": "safe",
        "category": "SAFE WAYSTATION",
        "filename": "15_tdh_shrine_waystation.mp3",
        "title": "Torii Waystation — Safe Haven Hearth",
        "jp": "鳥居関所 · 安息の灯",
        "usage": "Inside Safe Shrine Waystations / Rest Stops — warm relief while trading, welding armor, refueling or saving survivors",
        "trigger": "Rest Stop / Safe Shrine Waystation",
        "bpm": "80 BPM",
        "musical_key": "G Yo / Ritsu",
        "style": "Dual 13-String Koto (Oshide & Glissandos), 17-String Bass Koto, Shakuhachi, Ryūteki, Kokyū, Shō Hearth Cluster, Kotsuzumi, Shamisen, Kagura-suzu, Orin, Bonshō & Shrine Rain",
        "loop": True,
    },
    {
        "id": "16",
        "key": "tdh_barrier_zero",
        "id_key": "barrier_zero",
        "phase": "combat",
        "category": "FINAL FIGHT · BRIDGE SIEGE",
        "filename": "16_tdh_barrier_zero_80km.mp3",
        "title": "Barrier Zero — Final Siege",
        "jp": "最終関門 · 防壁決戦",
        "usage": "Final Fight & Barrier Zero Containment Bridge Siege — Jo-Ha-Kyū Samurai Horagai omen into 154 BPM full 20-instrument Wagakki war climax",
        "trigger": "Final Fight / Barrier Zero Siege",
        "bpm": "77 → 154 BPM (Jo-Ha-Kyū)",
        "musical_key": "C In-Sen",
        "style": "Samurai Horagai Conch, Giant Bonshō, Dora War Gong, Full Kodo Taiko Battery (Ō-daiko/Okedō/Shime/Chappa/Kane/Ōtsuzumi), Accelerating Hyōshigi, 17-String Bass Koto, Dual Tsugaru Shamisen & Koto, Biwa, Ryūteki, Shinobue, Hichiriki, Kokyū, Shō & Nohkan",
        "loop": True,
    },
    {
        "id": "17",
        "key": "loop_empty",
        "id_key": "loop_empty",
        "phase": "loop",
        "category": "LOOP 1 · EMPTY ROAD",
        "filename": "17_tdh_empty_road.mp3",
        "title": "04:44 Empty Road — Loop 1",
        "jp": "零時四四分 · 無人の高速",
        "usage": "Loop 1 empty highway — almost nothing: one lone D5 koto note, far shakuhachi, vast negative space, zero drums",
        "trigger": "Loop_Number == 1 (Wake / Build / Drive)",
        "bpm": "64 BPM",
        "musical_key": "D (Note 1 Only: D5)",
        "style": "Solo 13-String Koto (Single Note D5), Far Shakuhachi, Distant D-Octave Shō, Orin Shimmer, 50 Hz Streetlamp Hum & Pre-Dawn Highway Air (Zero Drums)",
        "loop": True,
    },
    {
        "id": "18",
        "key": "loop_wrong",
        "id_key": "loop_wrong",
        "phase": "loop",
        "category": "LOOP 2 · SOMETHING WRONG",
        "filename": "18_tdh_something_wrong.mp3",
        "title": "Something Wrong — Loop 2",
        "jp": "違和感 · 遅れたテープ",
        "usage": "Loop 2 eerie mirror of Track 17 — exact same 64 BPM & 2:30 length for live phase-locked crossfading, with one wrong note (Eb5/C#5) and slow-dragging tape wow",
        "trigger": "Loop_Number == 2 (live crossfade against 17_tdh_empty_road)",
        "bpm": "64 BPM (Synced to 17)",
        "musical_key": "D / Eb Detuned (-30¢ Tape Sag)",
        "style": "Tape-Slowed 13-String Koto (Wrong Note Bends), Far Shakuhachi, Eerie Kokyū Shadow, Flat Iwato Shō, Detuned Orin & Analog Tape Wow/Flutter (Zero Drums)",
        "loop": True,
    },
    {
        "id": "19",
        "key": "loop_rerun",
        "id_key": "loop_rerun",
        "phase": "loop",
        "category": "LOOP 3 · THE RERUN",
        "filename": "19_tdh_the_rerun.mp3",
        "title": "The Rerun — Signal 121.5 Jingle",
        "jp": "再放送 · シグナル121.5",
        "usage": "Loop 3 — Signal 121.5's cheerful, worn-out late-night TV show jingle on Shamisen, Chappa & Hyōshigi over faded UHF broadcast tape",
        "trigger": "Loop_Number == 3 (Signal announces the rerun, then transitions into 12/13)",
        "bpm": "112 BPM",
        "musical_key": "D Yo (Worn Broadcast Tape)",
        "style": "Tsugaru Shamisen (Tataki), Chappa Hand Cymbals, Hyōshigi Clappers, Kotsuzumi, Shinobue, 17-String Bass Koto & Vintage UHF Broadcast Tape Wow/Flutter",
        "loop": True,
    },
    {
        "id": "20",
        "key": "loop_toll",
        "id_key": "loop_toll",
        "phase": "loop",
        "category": "TUNNEL · TOLL KEEPER",
        "filename": "20_tdh_toll_keeper.mp3",
        "title": "The Toll Keeper — Tunnel Offer",
        "jp": "料金所守 · 六文の取引",
        "usage": "Tunnel Toll Keeper trade — cold, polite dread with low cavernous Bonshō and exactly six crisp metal coin hits per round",
        "trigger": "Loop_State == 'Toll'",
        "bpm": "72 BPM",
        "musical_key": "D Iwato / In-Sen",
        "style": "Deep Tunnel Bonshō (D2/A1), Six Metallic Coin Hits, Sparse 13-String & 17-String Koto, Icy Shō Iwato Breath, Eerie Kokyū, Mokugyo & Stone Tunnel Draft",
        "loop": True,
    },
    {
        "id": "21",
        "key": "loop_answer",
        "id_key": "loop_answer",
        "phase": "safe",
        "category": "FINAL · ANSWER THE CALL",
        "filename": "21_tdh_answer_the_call.mp3",
        "title": "Answer the Call — Daylight",
        "jp": "応答 · 夜明けの六音",
        "usage": "True Ending one-shot (no loop) — starts in 121.5 MHz radio static, resolves into warm morning daylight as all 6 notes (D5–A4–B4–E5–F#5–D5) play complete for the first time",
        "trigger": "Loop_State == 'Answer'",
        "bpm": "72 → 56 BPM (Warm Ritardando)",
        "musical_key": "D Major / Yo Sunrise (All 6 Notes Complete)",
        "style": "VHF 121.5 Radio Static Opening, Dual 13-String Koto, 17-String Bass Koto, Shakuhachi, Ryūteki, Singing Kokyū, Radiant D-Major Shō, Kagura-suzu, Orin & Morning Breeze",
        "loop": False,
    },
]


SFX_ITEMS = [
    ("01_hmv_engine_cruise_loop.mp3",   "engine_loop",              "hmv_engine_cruise_loop",   "HMV Diesel Cruise Loop",                                           True,  "Vehicle"),
    ("02_hmv_engine_stall_cough.mp3",   "stall_cough",              "hmv_engine_stall_cough",   "HMV Out-of-Fuel Stall Cough",                                      False, "Vehicle"),
    ("03_hmv_spirit_fuel_hum.mp3",      "spirit_hum",               "hmv_spirit_fuel_hum",      "Kegare Spirit Oil Turbo Hum",                                      True,  "Vehicle"),
    ("04_cargo_weld_snap.mp3",          "cargo_weld",               "cargo_weld_snap",          "Cargo Weld Snap & Spark",                                          False, "Vehicle"),
    ("05_fuel_pour_glug.mp3",           "fuel_pour",                "fuel_pour_glug",           "Gasoline Jerrycan Pour",                                           False, "Vehicle"),
    ("06_waystation_bonsho_toll.mp3",   "bonsho_toll",              "waystation_bonsho_toll",   "10 km Torii Tunnel Bonshō",                                        False, "Waystation"),
    ("07_shrine_extract_bell.mp3",      "extract_bell",             "shrine_extract_bell",      "Waystation Extraction Bell",                                       False, "Waystation"),
    ("08_convoy_crash.mp3",             "convoy_crash",             "convoy_crash",             "Convoy Crash (Radio Cutoff, Brakes, Impact, Silence)",             False, "Time Loop · Priority"),
    ("09_ears_ringing.mp3",             "ears_ringing",             "ears_ringing",             "Waking Up — Ears Ringing into Highway Wind",                       False, "Time Loop · Wake"),
    ("10_wreck_ambience_loop.mp3",      "wreck_ambience_loop",      "wreck_ambience_loop",      "Wreck Site Ambience (Wind, Creaking Metal, Loose Door)",           True,  "Time Loop · Ambience"),
    ("11_empty_road_ambience_loop.mp3", "empty_road_ambience_loop", "empty_road_ambience_loop", "04:44 Empty Road Ambience (Far Idle, Konbini Chime, Wall Radio)",  True,  "Time Loop · Priority"),
    ("12_part_pickup.mp3",              "part_pickup",              "part_pickup",              "Heavy Truck Part Pickup",                                          False, "Time Loop · Build"),
    ("13_part_bolt_on.mp3",             "part_bolt_on",             "part_bolt_on",             "Truck Part Bolt-On (Fit + Two Wrench Turns)",                      False, "Time Loop · Priority"),
    ("14_engine_fails_then_starts.mp3", "engine_fails_then_starts", "engine_fails_then_starts", "Truck Finished (Engine Fails Once, Then Roars On)",                False, "Time Loop · Priority"),
    ("15_wreck_radio_loop.mp3",         "wreck_radio_loop",         "wreck_radio_loop",         "Broken Wreck Radio Loop (Static + Unintelligible Far Voice)",      True,  "Time Loop · Radio"),
    ("16a_radio_note.mp3",              "16a_radio_note",           "16a_radio_note",           "Radio Part Note 1 / 6 — D5 (587.33 Hz)",                           False, "Six Notes Motif"),
    ("16b_radio_note.mp3",              "16b_radio_note",           "16b_radio_note",           "Radio Part Note 2 / 6 — A4 (440.00 Hz)",                           False, "Six Notes Motif"),
    ("16c_radio_note.mp3",              "16c_radio_note",           "16c_radio_note",           "Radio Part Note 3 / 6 — B4 (493.88 Hz)",                           False, "Six Notes Motif"),
    ("16d_radio_note.mp3",              "16d_radio_note",           "16d_radio_note",           "Radio Part Note 4 / 6 — E5 (659.25 Hz)",                           False, "Six Notes Motif"),
    ("16e_radio_note.mp3",              "16e_radio_note",           "16e_radio_note",           "Radio Part Note 5 / 6 — F#5 (739.99 Hz)",                          False, "Six Notes Motif"),
    ("16f_radio_note.mp3",              "16f_radio_note",           "16f_radio_note",           "Radio Part Note 6 / 6 — D5+D6 Complete Resolution",                False, "Six Notes Motif"),
    ("17_tunnel_enter.mp3",             "tunnel_enter",             "tunnel_enter",             "Tunnel Entry (Lights Buzz Out, Echo, Ear Pressure)",               False, "Time Loop · Tunnel"),
    ("18_tape_rewind.mp3",              "tape_rewind",              "tape_rewind",              "Loop Reset — VHS Tape Rewind",                                     False, "Time Loop · Tunnel"),
    ("19_signal_on.mp3",                "signal_on",                "signal_on",                "Signal 121.5 — Old CRT TV Switches On",                            False, "Time Loop · Broadcast"),
    ("20_kagura_bell.mp3",              "kagura_bell",              "kagura_bell",              "Kagura Shrine Bell Cue",                                           False, "Time Loop · Story"),
    ("21_navi_chime.mp3",               "navi_chime",               "navi_chime",               "Navigation Voice Chime (Normal)",                                  False, "Time Loop · Navi"),
    ("22_navi_glitch.mp3",              "navi_glitch",              "navi_glitch",              "Navigation Voice Chime (Broken Glitch)",                           False, "Time Loop · Navi"),
    ("23_toll_coin.mp3",                "toll_coin",                "toll_coin",                "Toll Keeper — Taking the Offer (Coin Drop)",                       False, "Time Loop · Toll"),
    ("24_toll_barrier.mp3",             "toll_barrier",             "toll_barrier",             "Toll Keeper — Expressway Barrier Opens",                           False, "Time Loop · Toll"),
    ("25_old_truck_passes.mp3",         "old_truck_passes",         "old_truck_passes",         "Loop 6+ — Your Old Truck Drives Past (Stereo Doppler)",            False, "Time Loop · Loop 6+"),
    ("26_dawn_loop.mp3",                "dawn_loop",                "dawn_loop",                "True Ending Dawn Ambience (Morning Sea & Uguisu Birds)",           True,  "Time Loop · Ending"),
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
    ids = json.loads(IDS_FILE.read_text(encoding="utf-8")) if IDS_FILE.is_file() else {"ost": {}, "sfx": {}}
    ost_ids = ids.get("ost", {})
    sfx_ids = ids.get("sfx", {})

    # -------------------------------------------------------------------------
    # 1. BUILD audio/ost_highway/manifest.json & preview.html
    # -------------------------------------------------------------------------
    OST_DIR.mkdir(parents=True, exist_ok=True)
    ost_manifest = []
    cards_html = []
    total_dur = 0.0
    ready_count = 0

    for item in OST_TRACKS:
        fpath = OST_DIR / item["filename"]
        rec = {k: v for k, v in item.items() if k != "id_key"}
        aid = ost_ids.get(item["id_key"], "")
        if aid:
            rec["asset_id"] = str(aid)
            rec["assetId"] = f"rbxassetid://{aid}"
        if fpath.is_file():
            dur = probe_duration(fpath)
            size_mb = fpath.stat().st_size / (1024 * 1024)
            rec["duration_sec"] = dur
            rec["duration_fmt"] = fmt_time(dur)
            rec["size_mb"] = round(size_mb, 2)
            rec["status"] = "ready"
            total_dur += dur
            ready_count += 1
            loop_attr = " loop" if item["loop"] else ""
            loop_lbl = "Seamless Loop" if item["loop"] else "One-Shot (No Loop)"
            aid_lbl = f" &middot; <code>rbxassetid://{aid}</code>" if aid else ""
            player_html = (
                f'<audio controls{loop_attr} preload="metadata" src="{item["filename"]}"></audio>'
                f'<div class="meta">READY &middot; {fmt_time(dur)} ({dur:.2f}s) &middot; {size_mb:.2f} MB (256 kbps MP3, {loop_lbl}) &middot; {item["bpm"]} &middot; {item["musical_key"]}{aid_lbl}</div>'
            )
        else:
            rec["status"] = "pending"
            player_html = f'<div class="meta pending">PENDING... &middot; {item["bpm"]} &middot; {item["musical_key"]}</div>'
        ost_manifest.append(rec)

        badge_cls = "badge hot" if item["phase"] == "combat" else ("badge safe" if item["phase"] == "safe" else ("badge loop" if item["phase"] == "loop" else "badge"))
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
              <div class="trig">KEY: <strong>{item["key"]}</strong> &middot; TRIGGER: <strong>{item["trigger"]}</strong></div>
              <div class="inst">{item["style"]}</div>
            </div>
          </div>
          {player_html}
        </div>
        """)

    (OST_DIR / "manifest.json").write_text(json.dumps(ost_manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    for tmp in ("_tdh_a.json", "_tdh_b.json", "_tdh_timeloop.json"):
        p = OST_DIR / tmp
        if p.is_file():
            p.unlink()

    ost_html = f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8" />
<title>The Last Noobian — TOKYO DEATH HIGHWAY (04:44 Time Loop &amp; Convoy OST)</title>
<style>
  :root {{ --bg:#08090d; --card:#12141c; --border:#2b3142; --crimson:#e03c31; --amber:#f0b44c; --jade:#4ec9a3; --violet:#9b87f5; --text:#f2ece4; --muted:#9aa1b2; --ok:#72db9e; }}
  body {{ background:radial-gradient(circle at top, #1d141c 0%, var(--bg) 65%); color:var(--text); font-family:"Segoe UI",system-ui,sans-serif; max-width:980px; margin:32px auto; padding:0 22px 54px; }}
  header {{ border-bottom:1px solid var(--border); padding-bottom:16px; margin-bottom:22px; }}
  .nav {{ display:flex; gap:8px; flex-wrap:wrap; margin-bottom:14px; font-size:12px; font-family:Consolas,monospace; }}
  .nav a {{ color:var(--amber); text-decoration:none; border:1px solid var(--border); padding:5px 10px; border-radius:3px; background:#141722; }}
  .nav a.active {{ background:var(--crimson); color:#fff; border-color:var(--crimson); }}
  h1 {{ color:var(--crimson); letter-spacing:2px; margin:0 0 6px; font-size:25px; text-transform:uppercase; }}
  p.sub {{ color:var(--muted); margin:0; font-size:13.5px; line-height:1.55; }}
  .stats {{ display:flex; gap:18px; flex-wrap:wrap; margin-top:12px; font-family:Consolas,monospace; font-size:12px; color:var(--amber); }}
  .xfade {{ background:#141724; border:1px solid #353c56; border-left:4px solid var(--violet); padding:14px 16px; border-radius:4px; margin-bottom:18px; }}
  .xfade h3 {{ margin:0 0 6px; font-size:14px; color:var(--violet); letter-spacing:1px; text-transform:uppercase; }}
  .xfade-row {{ display:flex; align-items:center; gap:12px; flex-wrap:wrap; margin-top:8px; font-family:Consolas,monospace; font-size:12px; }}
  .xfade button {{ background:var(--violet); color:#0b0a14; border:none; padding:6px 14px; font-weight:700; border-radius:3px; cursor:pointer; }}
  .xfade input[type=range] {{ flex:1; min-width:180px; accent-color:var(--violet); }}
  .card {{ background:var(--card); border:1px solid var(--border); border-left:4px solid var(--amber); padding:16px 18px; margin-bottom:14px; border-radius:4px; box-shadow:0 6px 22px rgba(0,0,0,0.44); }}
  .card[data-phase="combat"] {{ border-left-color:var(--crimson); }}
  .card[data-phase="safe"] {{ border-left-color:var(--jade); }}
  .card[data-phase="loop"] {{ border-left-color:var(--violet); }}
  .top {{ display:flex; align-items:flex-start; gap:14px; margin-bottom:10px; }}
  .num {{ font-size:24px; font-weight:800; color:var(--amber); font-family:Consolas,monospace; line-height:1.1; min-width:34px; }}
  .info {{ flex:1; }}
  .title-row {{ display:flex; align-items:center; justify-content:space-between; gap:10px; flex-wrap:wrap; }}
  .title {{ font-size:16.5px; font-weight:700; }}
  .badge {{ font-size:10.5px; font-weight:700; letter-spacing:0.9px; padding:2px 8px; border-radius:2px; font-family:Consolas,monospace; background:var(--amber); color:#14110b; }}
  .badge.hot {{ background:var(--crimson); color:#fff; }}
  .badge.safe {{ background:var(--jade); color:#091713; }}
  .badge.loop {{ background:var(--violet); color:#0c0918; }}
  .jp {{ font-size:12.5px; color:#d8d1c7; margin-top:3px; }}
  .trig {{ font-size:11.5px; color:var(--jade); margin-top:4px; font-family:Consolas,monospace; }}
  .inst {{ font-size:11.5px; color:var(--muted); margin-top:4px; line-height:1.45; }}
  audio {{ width:100%; height:36px; margin-top:8px; filter:invert(0.92) hue-rotate(180deg); opacity:0.94; }}
  .meta {{ font-size:11.5px; color:var(--ok); margin-top:7px; font-family:Consolas,monospace; }}
  .meta code {{ color:#d4c8ff; }}
  .meta.pending {{ color:#e49b66; }}
</style>
</head>
<body>
  <header>
    <div class="nav">
      <a href="../ost_japanese/preview.html">Pure Wagakki Core (9)</a>
      <a href="../ost_wagakki_extended/preview.html">Extended Wagakki (8)</a>
      <a href="../ost_potion_wagakki/preview.html">Kegare Cup Wagakki (6)</a>
      <a class="active" href="preview.html">Tokyo Death Highway OST (10)</a>
      <a href="../sfx_highway/preview.html">Highway Time Loop SFX (31)</a>
    </div>
    <h1>Tokyo Death Highway &middot; 東京死道 (04:44 Time Loop OST)</h1>
    <p class="sub"><strong>10 Pure Traditional Japanese <em>Wagakki</em> OST tracks</strong> (Tracks 12&ndash;16 Convoy Suite + Tracks 17&ndash;21 <strong>04:44 Time Loop Suite</strong>). Built around the <strong>Six-Note Distress Motif</strong> (<code>D5 &rarr; A4 &rarr; B4 &rarr; E5 &rarr; F#5 &rarr; D5</code>): Loop 1 holds only Note 1, Loop 2 drifts slightly slow with one wrong note, each radio part restores one note, and Track 21 reveals the complete warm melody in daylight.</p>
    <div class="stats">
      <span>TRACKS READY: {ready_count} / {len(OST_TRACKS)}</span>
      <span>TOTAL RUNTIME: {fmt_time(total_dur)}</span>
      <span>ALL UPLOADED TO ROBLOX OPEN CLOUD</span>
    </div>
  </header>

  <div class="xfade">
    <h3>Live Synced Crossfade Tester: Track 17 (Empty Road) &harr; Track 18 (Something Wrong)</h3>
    <div style="font-size:12px;color:#b8bed0;">Both tracks share exact 64 BPM / 150.00s bar framing. Play synced and drag the slider to hear Loop 1 slip into Loop 2 live.</div>
    <div class="xfade-row">
      <button id="xfBtn" type="button">Play Synced 17 &harr; 18</button>
      <span>17 Empty</span>
      <input id="xfSlider" type="range" min="0" max="100" value="0" />
      <span>18 Wrong</span>
      <span id="xfReadout" style="color:#72db9e;">0% Wrong</span>
    </div>
  </div>

  {''.join(cards_html)}
<script>
  const audios = Array.from(document.querySelectorAll('audio'));
  audios.forEach(a => a.addEventListener('play', () => {{
    audios.forEach(other => {{ if (other !== a && !other.paused) other.pause(); }});
    if (xfActive) stopXf();
  }}));

  const a17 = new Audio('17_tdh_empty_road.mp3'); a17.loop = true;
  const a18 = new Audio('18_tdh_something_wrong.mp3'); a18.loop = true;
  let xfActive = false;
  const xfBtn = document.getElementById('xfBtn');
  const xfSlider = document.getElementById('xfSlider');
  const xfReadout = document.getElementById('xfReadout');

  function applyXf() {{
    const w = xfSlider.value / 100;
    a17.volume = 1 - w;
    a18.volume = w;
    xfReadout.textContent = Math.round(w * 100) + '% Wrong';
  }}
  function stopXf() {{
    xfActive = false;
    a17.pause(); a18.pause();
    xfBtn.textContent = 'Play Synced 17 ↔ 18';
  }}
  xfBtn.addEventListener('click', () => {{
    if (xfActive) {{ stopXf(); return; }}
    audios.forEach(a => a.pause());
    a17.currentTime = 0; a18.currentTime = 0;
    applyXf();
    a17.play(); a18.play();
    xfActive = true;
    xfBtn.textContent = 'Stop Synced Crossfade';
  }});
  xfSlider.addEventListener('input', applyXf);
</script>
</body>
</html>
"""
    (OST_DIR / "preview.html").write_text(ost_html, encoding="utf-8")

    # -------------------------------------------------------------------------
    # 2. BUILD audio/sfx_highway/manifest.json & preview.html
    # -------------------------------------------------------------------------
    SFX_DIR.mkdir(parents=True, exist_ok=True)
    sfx_manifest = []
    sfx_cards = []
    sfx_ready = 0

    for fname, id_key, remote_key, title, is_loop, group in SFX_ITEMS:
        fpath = SFX_DIR / fname
        aid = sfx_ids.get(id_key, "")
        rec = {
            "filename": fname,
            "key": remote_key,
            "title": title,
            "group": group,
            "loop": is_loop,
        }
        if aid:
            rec["asset_id"] = str(aid)
            rec["assetId"] = f"rbxassetid://{aid}"
        if fpath.is_file():
            dur = probe_duration(fpath)
            size_kb = round(fpath.stat().st_size / 1024.0, 1)
            rec["duration_sec"] = dur
            rec["size_kb"] = size_kb
            sfx_ready += 1
            loop_attr = " loop" if is_loop else ""
            loop_tag = "LOOP" if is_loop else "ONE-SHOT"
            aid_txt = f"rbxassetid://{aid}" if aid else "pending"
            sfx_cards.append(f"""
            <div class="sfx-card">
              <div class="sfx-top">
                <span class="sfx-name">{fname}</span>
                <span class="pill {'loop' if is_loop else ''}">{loop_tag} &middot; {group}</span>
              </div>
              <div class="sfx-title">{title}</div>
              <div class="sfx-meta">Remote: <code>{remote_key}</code> &middot; {dur:.2f}s &middot; {size_kb:.1f} KB &middot; <code>{aid_txt}</code></div>
              <audio controls{loop_attr} preload="metadata" src="{fname}"></audio>
            </div>
            """)
        sfx_manifest.append(rec)

    (SFX_DIR / "manifest.json").write_text(json.dumps(sfx_manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    tmp_sfx = SFX_DIR / "_timeloop_sfx.json"
    if tmp_sfx.is_file():
        tmp_sfx.unlink()

    sfx_html = f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8" />
<title>The Last Noobian — Tokyo Death Highway &amp; Time Loop SFX (31)</title>
<style>
  :root {{ --bg:#08090d; --card:#12141c; --border:#2b3142; --crimson:#e03c31; --amber:#f0b44c; --jade:#4ec9a3; --violet:#9b87f5; --text:#f2ece4; --muted:#9aa1b2; }}
  body {{ background:radial-gradient(circle at top, #181725 0%, var(--bg) 65%); color:var(--text); font-family:"Segoe UI",system-ui,sans-serif; max-width:1080px; margin:28px auto; padding:0 22px 54px; }}
  header {{ border-bottom:1px solid var(--border); padding-bottom:14px; margin-bottom:20px; }}
  .nav {{ display:flex; gap:8px; flex-wrap:wrap; margin-bottom:14px; font-size:12px; font-family:Consolas,monospace; }}
  .nav a {{ color:var(--amber); text-decoration:none; border:1px solid var(--border); padding:5px 10px; border-radius:3px; background:#141722; }}
  .nav a.active {{ background:var(--crimson); color:#fff; border-color:var(--crimson); }}
  h1 {{ color:var(--amber); letter-spacing:1.6px; margin:0 0 6px; font-size:24px; text-transform:uppercase; }}
  p.sub {{ color:var(--muted); margin:0; font-size:13px; }}
  .bar {{ display:flex; align-items:center; gap:12px; flex-wrap:wrap; margin:14px 0 18px; padding:12px 16px; background:#141724; border:1px solid #353c56; border-left:4px solid var(--jade); border-radius:4px; }}
  .bar button {{ background:var(--jade); color:#071712; border:none; padding:7px 14px; font-weight:700; border-radius:3px; cursor:pointer; font-family:Consolas,monospace; }}
  .grid {{ display:grid; grid-template-columns:repeat(auto-fill, minmax(460px, 1fr)); gap:12px; }}
  .sfx-card {{ background:var(--card); border:1px solid var(--border); border-left:3px solid var(--amber); padding:12px 14px; border-radius:4px; }}
  .sfx-top {{ display:flex; justify-content:space-between; align-items:center; gap:8px; flex-wrap:wrap; }}
  .sfx-name {{ font-family:Consolas,monospace; font-size:12.5px; color:var(--amber); font-weight:700; }}
  .pill {{ font-family:Consolas,monospace; font-size:10px; padding:2px 7px; border-radius:2px; background:#23293d; color:#cfd6ea; }}
  .pill.loop {{ background:#223836; color:var(--jade); }}
  .sfx-title {{ font-size:14px; font-weight:600; margin-top:4px; }}
  .sfx-meta {{ font-family:Consolas,monospace; font-size:11px; color:var(--muted); margin-top:3px; }}
  .sfx-meta code {{ color:#d4c8ff; }}
  audio {{ width:100%; height:32px; margin-top:8px; filter:invert(0.92) hue-rotate(180deg); opacity:0.94; }}
</style>
</head>
<body>
  <header>
    <div class="nav">
      <a href="../ost_highway/preview.html">Tokyo Death Highway OST (10)</a>
      <a class="active" href="preview.html">Highway Time Loop SFX ({sfx_ready})</a>
    </div>
    <h1>Tokyo Death Highway &middot; Time Loop Sound Effects ({sfx_ready} / {len(SFX_ITEMS)})</h1>
    <p class="sub">Complete soundboard for Convoy Vehicles (01&ndash;07) and 04:44 Highway Time Loop (08&ndash;26, including the Six-Note Radio Parts 16a&ndash;16f). Every asset uploaded to Roblox Open Cloud.</p>
  </header>

  <div class="bar">
    <button id="playSix" type="button">Play All 6 Radio Notes (16a &rarr; 16f)</button>
    <span style="font-size:12.5px;color:#b8bed0;font-family:Consolas,monospace;">D5 &rarr; A4 &rarr; B4 &rarr; E5 &rarr; F#5 &rarr; D5+D6 (The 04:44 Convoy Distress Melody)</span>
  </div>

  <div class="grid">{''.join(sfx_cards)}</div>
<script>
  const sixFiles = ['16a_radio_note.mp3','16b_radio_note.mp3','16c_radio_note.mp3','16d_radio_note.mp3','16e_radio_note.mp3','16f_radio_note.mp3'];
  document.getElementById('playSix').addEventListener('click', () => {{
    sixFiles.forEach((f, idx) => {{
      setTimeout(() => {{
        const a = new Audio(f);
        a.volume = 0.85;
        a.play();
      }}, idx * 720);
    }});
  }});
</script>
</body>
</html>
"""
    (SFX_DIR / "preview.html").write_text(sfx_html, encoding="utf-8")

    print(f"Updated audio/ost_highway/manifest.json & preview.html ({ready_count}/{len(OST_TRACKS)} OSTs, total {fmt_time(total_dur)})")
    print(f"Updated audio/sfx_highway/manifest.json & preview.html ({sfx_ready}/{len(SFX_ITEMS)} SFX)")


if __name__ == "__main__":
    build()
