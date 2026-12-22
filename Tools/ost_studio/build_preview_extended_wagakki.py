"""
Builds an interactive review gallery for the Extended Pure Wagakki Core OST Pack:
  audio/ost_wagakki_extended/preview.html
Grouped cleanly by pillar: SANCTUARY LOBBY | GACHA / RELIQUARY | COMBAT / HORDE
so tracks can be auditioned & compared against existing styles before Open Cloud upload.
"""

from __future__ import annotations

import html
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
OUT_DIR = ROOT / "audio" / "ost_wagakki_extended"


def fmt_dur(sec: float) -> str:
    s = int(round(sec))
    return f"{s // 60}:{s % 60:02d}"


def main():
    manifest_path = OUT_DIR / "manifest.json"
    tracks = json.loads(manifest_path.read_text(encoding="utf-8")) if manifest_path.exists() else []

    sections = [
        ("LOBBY",       "Sanctuary Lobby Themes · 聖域ロビー",            "Warm welcoming courtyard & lively lantern night-market alternates for Sanctuary Lobby."),
        ("INTERACTION", "NPC Interaction, Dialogue & Trade · 対話・取引", "Intimate tea-house conversation/shop music & crisp Sanctuary Trade Pact / Workbench groove."),
        ("GACHA",       "Gacha & Reliquary Vault · 秘宝霊匣ガチャ",       "Ceremonial golden-seal unboxing & upbeat Kitsune Multi-Roll fever themes."),
        ("COMBAT",      "Combat, Ambush & Horde · 戦闘・百鬼夜行",        "Tactical Jo-Ha-Kyu ambush escalation & relentless full Kumi-Daiko horde storm."),
    ]

    sec_html = []
    for pkey, stitle, sdesc in sections:
        cards = []
        for t in [x for x in tracks if x.get("pillar") == pkey]:
            fname = t["file"]
            label = html.escape(t.get("label", fname))
            tempo = html.escape(t.get("tempo", ""))
            inst = html.escape(t.get("instruments", ""))
            dur = fmt_dur(float(t.get("duration_sec", 0)))
            rms = t.get("rms_db", "?")
            pk = t.get("peak_db", "?")
            kb = t.get("size_kb", "?")
            cards.append(f"""
            <div class="track-card pillar-{pkey.lower()}">
              <div class="track-top">
                <span class="badge">{pkey}</span>
                <span class="meta">{tempo} &nbsp;·&nbsp; {dur} &nbsp;·&nbsp; {kb} KB</span>
              </div>
              <h3>{label}</h3>
              <p class="inst"><strong>Wagakki Ensemble:</strong> {inst}</p>
              <audio controls loop preload="metadata" src="{html.escape(fname)}"></audio>
              <div class="meters">RMS {rms} dB &nbsp;|&nbsp; Peak {pk} dB &nbsp;|&nbsp; Seamless Loop · Ready to Switch/Extend In-Game</div>
            </div>
            """)
        sec_html.append(f"""
        <h2>{html.escape(stitle)}</h2>
        <p class="sec-sub">{html.escape(sdesc)}</p>
        <div class="tracks">{''.join(cards)}</div>
        """)

    doc = f"""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8" />
<title>The Last Noobian — Extended Pure Wagakki Core OST (Lobby · Interaction · Gacha · Combat)</title>
<style>
  :root {{
    --bg: #0b0b10; --panel: #15151f; --border: #382e24; --gold: #e6ba6a;
    --crimson: #e04d65; --jade: #64d8a6; --ink: #efe9dc; --muted: #a8a092;
  }}
  * {{ box-sizing: border-box; }}
  body {{
    margin: 0; padding: 32px 24px 64px; background: radial-gradient(circle at top, #1d1522 0%, var(--bg) 55%);
    color: var(--ink); font-family: "Segoe UI", system-ui, sans-serif;
  }}
  .wrap {{ max-width: 1180px; margin: 0 auto; }}
  header {{ border-bottom: 1px solid var(--border); padding-bottom: 18px; margin-bottom: 24px; }}
  h1 {{ margin: 0 0 6px; font-size: 28px; letter-spacing: 0.04em; color: var(--gold); }}
  .sub {{ margin: 0; color: var(--muted); font-size: 14px; }}
  h2 {{ margin: 32px 0 6px; font-size: 20px; color: var(--gold); border-left: 3px solid var(--crimson); padding-left: 10px; }}
  .sec-sub {{ margin: 0 0 14px 13px; color: var(--muted); font-size: 13px; }}
  .tracks {{ display: grid; grid-template-columns: repeat(auto-fit, minmax(460px, 1fr)); gap: 16px; }}
  .track-card {{
    background: var(--panel); border: 1px solid var(--border); border-radius: 10px; padding: 18px;
    box-shadow: 0 8px 24px rgba(0,0,0,0.45);
  }}
  .pillar-lobby {{ border-top: 2px solid var(--jade); }}
  .pillar-interaction {{ border-top: 2px solid #72b8ff; }}
  .pillar-gacha {{ border-top: 2px solid var(--gold); }}
  .pillar-combat {{ border-top: 2px solid var(--crimson); }}
  .track-top {{ display: flex; justify-content: space-between; align-items: center; margin-bottom: 8px; }}
  .badge {{ background: rgba(230,186,106,0.16); color: var(--gold); font-size: 11px; font-weight: 700; padding: 3px 9px; border-radius: 4px; letter-spacing: 0.08em; }}
  .pillar-lobby .badge {{ background: rgba(100,216,166,0.16); color: var(--jade); }}
  .pillar-interaction .badge {{ background: rgba(114,184,255,0.18); color: #8ecaff; }}
  .pillar-combat .badge {{ background: rgba(224,77,101,0.18); color: #ff7a90; }}
  .meta {{ color: var(--muted); font-size: 12px; }}
  .track-card h3 {{ margin: 4px 0 8px; font-size: 17px; color: #fff6e6; }}
  .inst {{ margin: 0 0 12px; font-size: 12.5px; color: #cfc7ba; line-height: 1.45; }}
  audio {{ width: 100%; height: 38px; border-radius: 6px; }}
  .meters {{ margin-top: 8px; font-size: 11px; color: var(--muted); }}
</style>
</head>
<body>
  <div class="wrap">
    <header>
      <h1>THE LAST NOOBIAN · EXTENDED PURE WAGAKKI CORE OST</h1>
      <p class="sub">100% Traditional Japanese Classical Instruments (Shamisen, Shakuhachi, Koto, Jushichigen, Biwa, Kokyu, Sho, Ryuteki, Nohkan, Horagai, Taiko, Kotsuzumi &amp; Otsuzumi) — built to switch or extend seamlessly alongside your current in-game OST!</p>
    </header>
    {''.join(sec_html)}
  </div>
</body>
</html>
"""
    out_file = OUT_DIR / "preview.html"
    out_file.write_text(doc, encoding="utf-8")
    print(f"Built extended Wagakki preview -> {out_file} ({len(tracks)} tracks)")


if __name__ == "__main__":
    main()
