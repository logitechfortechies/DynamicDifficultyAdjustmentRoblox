"""
Builds an interactive dark-lacquer Japanese Shrine review gallery:
  audio/ost_potion_wagakki/preview.html
Showcases:
  1. All 6 Pure Classical Japanese Wagakki Minigame OSTs (HTML5 players, seamless loop toggle,
     instrument credits, BPM/mode tags, RMS/Peak meters)
  2. All 11 Kegare Cup Tarot Cards side-by-side (Original 6 + 5 NEW Phase-1 Cards) so the
     visual cohesion across the entire deck can be verified at a glance!
"""

from __future__ import annotations

import html
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
OUT_DIR = ROOT / "audio" / "ost_potion_wagakki"
CARDS_DIR = ROOT / "Assets" / "Shop" / "PR_Cards"

NEW_CARDS = [
    ("MirrorSeal",   "Mirror Seal · 鏡",   "SELF COUNTER", "PR_Card_MirrorSeal.png",   "Reflects the opponent's next Keeper's Offering or Double Pour right back at them."),
    ("AlchemyMix",   "Alchemy Blend · 調", "GLASS BLEND",  "PR_Card_AlchemyMix.png",   "Blends chosen cup with an adjacent cup, averaging both potencies."),
    ("KitsuneSnare", "Kitsune Snare · 罠", "GLASS TRAP",   "PR_Card_KitsuneSnare.png", "Secretly wards a cup — whoever drinks it surrenders 1 random Talisman card."),
    ("BloodPact",    "Crimson Pact · 契",  "SELF GAMBLE",  "PR_Card_BloodPact.png",    "Take +2 Spirit Overload right now to immediately draw 2 Talismans."),
    ("GoldenLadle",  "Golden Ladle · 杓",  "GLASS PURIFY", "PR_Card_GoldenLadle.png",  "Skims -3 potency off a cup; at <=0 it turns into healing Spring Dew (-2)."),
]

ORIG_CARDS = [
    ("IcePick",      "Frost Prism · 氷",      "ORIGINAL", "PR_Card_FrostPrism.png"),
    ("SpiritSight",  "Spirit Sight · 視",     "ORIGINAL", "PR_Card_SpiritSight.png"),
    ("SleightSwap",  "Sleight of Hand · 換",  "ORIGINAL", "PR_Card_SleightSwap.png"),
    ("DoublePour",   "Double Pour · 倍",      "ORIGINAL", "PR_Card_DoublePour.png"),
    ("KeepersToast", "Keeper's Offering · 献","ORIGINAL", "PR_Card_KeepersOffering.png"),
    ("SacredSalt",   "Sacred Ward · 清",      "ORIGINAL", "PR_Card_SacredWard.png"),
]


def fmt_dur(sec: float) -> str:
    s = int(round(sec))
    return f"{s // 60}:{s % 60:02d}"


def main():
    manifest_path = OUT_DIR / "manifest.json"
    tracks = json.loads(manifest_path.read_text(encoding="utf-8")) if manifest_path.exists() else []

    track_cards_html = []
    for i, t in enumerate(tracks, 1):
        fname = t["file"]
        label = html.escape(t.get("label", fname))
        tempo = html.escape(t.get("tempo", ""))
        inst = html.escape(t.get("instruments", ""))
        dur = fmt_dur(float(t.get("duration_sec", 0)))
        rms = t.get("rms_db", "?")
        pk = t.get("peak_db", "?")
        kb = t.get("size_kb", "?")
        track_cards_html.append(f"""
        <div class="track-card">
          <div class="track-top">
            <span class="badge">TRACK 0{i}</span>
            <span class="meta">{tempo} &nbsp;·&nbsp; {dur} &nbsp;·&nbsp; {kb} KB</span>
          </div>
          <h3>{label}</h3>
          <p class="inst"><strong>Wagakki Ensemble:</strong> {inst}</p>
          <audio controls loop preload="metadata" src="{html.escape(fname)}"></audio>
          <div class="meters">RMS {rms} dB &nbsp;|&nbsp; Peak {pk} dB &nbsp;|&nbsp; Seamless Loop Ready</div>
        </div>
        """)

    new_cards_html = []
    for cid, title, tag, fname, desc in NEW_CARDS:
        rel = f"../../Assets/Shop/PR_Cards/{fname}"
        new_cards_html.append(f"""
        <div class="tarot-card is-new">
          <span class="new-pill">NEW · {html.escape(tag)}</span>
          <img src="{rel}" alt="{html.escape(title)}" />
          <div class="tarot-info">
            <h4>{html.escape(title)}</h4>
            <p>{html.escape(desc)}</p>
          </div>
        </div>
        """)

    orig_cards_html = []
    for cid, title, tag, fname in ORIG_CARDS:
        rel = f"../../Assets/Shop/PR_Cards/{fname}"
        orig_cards_html.append(f"""
        <div class="tarot-card">
          <span class="orig-pill">{html.escape(tag)}</span>
          <img src="{rel}" alt="{html.escape(title)}" />
          <div class="tarot-info">
            <h4>{html.escape(title)}</h4>
          </div>
        </div>
        """)

    doc = f"""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8" />
<title>Kegare Cup v2.0 — Pure Wagakki OST &amp; Tarot Deck Review</title>
<style>
  :root {{
    --bg: #0b0b10; --panel: #15151e; --border: #3a2e22; --gold: #e6ba6a;
    --crimson: #e04d65; --ink: #efe9dc; --muted: #a69f92;
  }}
  * {{ box-sizing: border-box; }}
  body {{
    margin: 0; padding: 32px 24px 64px; background: radial-gradient(circle at top, #1d1420 0%, var(--bg) 55%);
    color: var(--ink); font-family: "Segoe UI", system-ui, sans-serif;
  }}
  .wrap {{ max-width: 1240px; margin: 0 auto; }}
  header {{ border-bottom: 1px solid var(--border); padding-bottom: 18px; margin-bottom: 28px; }}
  h1 {{ margin: 0 0 6px; font-size: 30px; letter-spacing: 0.04em; color: var(--gold); }}
  .sub {{ margin: 0; color: var(--muted); font-size: 14px; }}
  h2 {{ margin: 34px 0 14px; font-size: 20px; color: var(--gold); border-left: 3px solid var(--crimson); padding-left: 10px; }}
  .tracks {{ display: grid; grid-template-columns: repeat(auto-fit, minmax(360px, 1fr)); gap: 16px; }}
  .track-card {{
    background: var(--panel); border: 1px solid var(--border); border-radius: 10px; padding: 16px;
    box-shadow: 0 8px 24px rgba(0,0,0,0.45);
  }}
  .track-top {{ display: flex; justify-content: space-between; align-items: center; margin-bottom: 8px; }}
  .badge {{ background: rgba(230,186,106,0.16); color: var(--gold); font-size: 11px; font-weight: 700; padding: 3px 8px; border-radius: 4px; letter-spacing: 0.08em; }}
  .meta {{ color: var(--muted); font-size: 12px; }}
  .track-card h3 {{ margin: 4px 0 8px; font-size: 17px; color: #fff6e6; }}
  .inst {{ margin: 0 0 12px; font-size: 12.5px; color: #cfc7ba; line-height: 1.45; }}
  audio {{ width: 100%; height: 36px; border-radius: 6px; }}
  .meters {{ margin-top: 8px; font-size: 11px; color: var(--muted); }}
  .tarot-grid {{ display: grid; grid-template-columns: repeat(auto-fill, minmax(210px, 1fr)); gap: 16px; }}
  .tarot-card {{
    position: relative; background: #0e0e14; border: 1px solid #2d2620; border-radius: 10px; overflow: hidden;
    display: flex; flex-direction: column;
  }}
  .tarot-card.is-new {{ border-color: var(--gold); box-shadow: 0 0 22px rgba(230,186,106,0.18); }}
  .tarot-card img {{ width: 100%; aspect-ratio: 2 / 3; object-fit: cover; display: block; background: #08080c; }}
  .new-pill, .orig-pill {{
    position: absolute; top: 8px; left: 8px; font-size: 10px; font-weight: 700; padding: 3px 7px; border-radius: 4px; letter-spacing: 0.06em;
  }}
  .new-pill {{ background: var(--crimson); color: #fff; }}
  .orig-pill {{ background: rgba(20,20,28,0.85); color: var(--muted); border: 1px solid #3a3442; }}
  .tarot-info {{ padding: 10px 12px 12px; }}
  .tarot-info h4 {{ margin: 0 0 4px; font-size: 14px; color: var(--gold); }}
  .tarot-info p {{ margin: 0; font-size: 12px; color: #c7bfb2; line-height: 1.4; }}
</style>
</head>
<body>
  <div class="wrap">
    <header>
      <h1>KEGARE CUP v2.0 · PURE WAGAKKI OST &amp; TAROT DECK</h1>
      <p class="sub">100% Traditional Japanese Classical Instruments (Shamisen, Shakuhachi, Koto, Jushichigen, Biwa, Kokyu, Sho, Ryuteki, Nohkan, Taiko, Kotsuzumi &amp; Otsuzumi) + 5 New Matching Tarot Cards (512×768 PNG)</p>
    </header>

    <h2>Pure Classical Japanese Wagakki Minigame OSTs ({len(tracks)} Tracks)</h2>
    <div class="tracks">
      {''.join(track_cards_html)}
    </div>

    <h2>5 New Phase-1 Tarot Card Illustrations (512×768 · Obsidian &amp; Gold Shrine Style)</h2>
    <div class="tarot-grid">
      {''.join(new_cards_html)}
    </div>

    <h2>Original 6 Tarot Cards (Side-by-Side Cohesion Reference)</h2>
    <div class="tarot-grid">
      {''.join(orig_cards_html)}
    </div>
  </div>
</body>
</html>
"""
    out_file = OUT_DIR / "preview.html"
    out_file.write_text(doc, encoding="utf-8")
    print(f"Built preview gallery -> {out_file} ({len(tracks)} tracks, 11 Tarot cards)")


if __name__ == "__main__":
    main()
