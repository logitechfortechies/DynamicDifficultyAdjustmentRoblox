#!/usr/bin/env python3
"""
The Last Noobian — Retro Japanese Survival-Horror OST Generator (Lyria 3.5)
Generates 44.1 kHz stereo MP3 soundtracks via Google's Gemini Interactions API
(google-genai >= 3.5.0) into audio/ost/ plus a browser preview player (audio/ost/preview.html).

Usage:
  1) Set GEMINI_API_KEY in your environment (or put GEMINI_API_KEY=... in .env):
       PowerShell:  $env:GEMINI_API_KEY = "AIza..."
       Permanent:   setx GEMINI_API_KEY "AIza..."
  2) Run with uv (auto-installs google-genai cleanly in an isolated env):
       uv run --with "google-genai>=3.5.0" Tools/generate_ost.py
     Options:
       --preview          Use lyria-3-clip-preview (30s clips) for quick auditioning
       --tracks 01 04     Generate only specific track numbers
       --force            Overwrite existing MP3 files (default skips existing tracks)
       --dry-run          Print prompts & estimated cost without calling the API
"""

from __future__ import annotations

import argparse
import base64
import json
import os
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "audio" / "ost"

# Retro 1996-2002 PS1/PS2 Japanese Survival-Horror OST (Resident Evil x Silent Hill x Fatal Frame x Folklore)
TRACKS = [
    {
        "id": "01",
        "key": "sanctuary",
        "filename": "01_kamiyama_sanctuary.mp3",
        "title": "Kamiyama Sanctuary (Safe Room)",
        "jp": "神山神社 · 避難所",
        "usage": "Lobby / Sanctuary Hub — calm RE-style save room theme",
        "bpm": 68,
        "musical_key": "D Minor (Japanese In-Sen pentatonic)",
        "prompt": (
            "Retro 1998 PlayStation 1 Japanese survival horror save-room soundtrack in D minor using the Japanese "
            "In-Sen pentatonic scale (D, Eb, G, A, C), slow tempo at 68 BPM. "
            "Warm vintage Rhodes electric piano chords layered with delicate plucked Japanese koto arpeggios, "
            "subtle distant temple wind chimes (furin), soft warm analog tape saturation, and lush nostalgic hall reverb. "
            "Melancholic, comforting yet hauntingly lonely atmosphere of a lantern-lit mountain shrine overlooking a quarantined neon city in the rain. "
            "[0:00 - 0:20] Intro: Soft warm analog pad with sparse echoing koto notes and gentle wind-chime shimmer. "
            "[0:20 - 1:05] Main Theme: Tender Rhodes electric piano melody intertwined with delicate koto plucks and deep warm bass notes. "
            "[1:05 - 1:40] Bridge: Ethereal muted strings and distant soft shakuhachi breath swells, introspective and safe. "
            "[1:40 - 2:00] Outro: Returns gently to the opening Rhodes and koto motif for seamless looping. "
            "Retro 90s console soundtrack warmth, lo-fi tape patina, instrumental only, strictly no vocals, no singing, no lyrics."
        ),
    },
    {
        "id": "02",
        "key": "explore",
        "filename": "02_shimokawa_night_patrol.mp3",
        "title": "Shimokawa Night Patrol (Explore)",
        "jp": "下川地区 · 夜間巡回",
        "usage": "Ward Exploration / BuildUp — eerie neon alley dread",
        "bpm": 76,
        "musical_key": "E Minor (Japanese Hirajoshi scale)",
        "prompt": (
            "Retro 1999 PlayStation 1 and PS2 Japanese urban survival horror exploration soundtrack in E minor using the "
            "Japanese Hirajoshi scale, slow brooding tempo at 76 BPM. "
            "Deep ominous analog synth sub-drone, distant echoing bronze Japanese temple bell (bonsho), haunting breathy "
            "shakuhachi bamboo flute phrases emerging from silence, sparse detuned plucked shamisen harmonics, "
            "and subtle 90s VHS tape hiss with damp concrete alleyway reverb. "
            "[0:00 - 0:25] Intro: Low dark analog bass drone with a single distant bronze temple bell resonance. "
            "[0:25 - 1:05] Patrol Motif: Haunting sparse shakuhachi melody and eerie echoing koto/shamisen plucks over minimal heartbeat sub-pulse. "
            "[1:05 - 1:40] Creeping Dread: Dissonant bowed metallic textures and tense muted string tremolos rising subtly beneath the flute. "
            "[1:40 - 2:00] Outro: Strips back to the brooding sub-drone and temple bell for smooth looping. "
            "Atmospheric, creepy, minimalist retro Japanese horror, instrumental only, strictly no vocals, no singing, no lyrics."
        ),
    },
    {
        "id": "03",
        "key": "combat",
        "filename": "03_alley_contact_horde.mp3",
        "title": "Alley Contact & Horde (Combat / Peak)",
        "jp": "接敵 · 群襲",
        "usage": "Ward Combat / Peak / Horde — driving tactical horror urgency",
        "bpm": 118,
        "musical_key": "D Phrygian / In-Sen Minor",
        "prompt": (
            "Retro late-1990s PS1/PS2 Japanese survival horror combat and horde action soundtrack in D Phrygian minor "
            "with Japanese In-Sen inflection, driving urgent tempo at 118 BPM. "
            "Gritty 90s analog pulsing synth bassline, crisp tight Japanese shime-daiko snare drums and sharp hyoshigi wooden clappers, "
            "tense stabbing tremolo strings, dark distorted retro synth stabs, and aggressive rhythmic Tsugaru shamisen ostinato. "
            "[0:00 - 0:15] Intro: Sudden sharp hyoshigi wooden clacks and pulsing gritty bass locking into a tense 118 BPM groove. "
            "[0:15 - 0:55] Skirmish Groove: Driving shime-daiko percussion, dark synth bass, and sharp tremolo horror strings building urgency. "
            "[0:55 - 1:35] Horde Peak: Full layered taiko accents, aggressive shamisen riff, and frantic minor brass stabs. "
            "[1:35 - 2:00] Sustain Loop: Tight driving combat rhythm maintaining steady relentless tension for clean looping. "
            "Retro 90s Capcom/Konami survival horror battle energy, punchy mix with space for gameplay gunshots, instrumental only, strictly no vocals, no singing."
        ),
    },
    {
        "id": "04",
        "key": "boss",
        "filename": "04_kurogane_no_oni_boss.mp3",
        "title": "Kurogane no Oni (Cursed Shogun Boss)",
        "jp": "黒鉄の鬼 · 決戦",
        "usage": "Raid Boss Battle — Kurogane no Oni Phase 1 & Phase 2",
        "bpm": 132,
        "musical_key": "C Minor (Japanese In-Sen Minor)",
        "prompt": (
            "Epic retro 2000 PS2 Japanese dark-folklore survival horror boss battle theme in C minor using Japanese In-Sen scale, "
            "relentless intense tempo at 132 BPM. "
            "Thunderous booming o-daiko Japanese war drums, virtuosic fierce Tsugaru shamisen lead riffs, piercing shinobue bamboo flute war cries, "
            "heavy dissonant low orchestral brass stabs, slashing dark strings, and metallic bronze temple gong impacts. "
            "[0:00 - 0:18] Intro: Massive bronze gong strike and pounding o-daiko war drum call signaling a cursed samurai warlord awakening. "
            "[0:18 - 0:58] Phase 1 Duel: Relentless 132 BPM war drums, blazing shamisen ostinato, and menacing low brass and strings. "
            "[0:58 - 1:42] Phase 2 Kegare Unleashed: Maximum ferocity with faster shime-daiko fills, soaring piercing shinobue flute theme, and dramatic full orchestral horror climax. "
            "[1:42 - 2:00] Loop Bridge: Driving war drums and fierce shamisen riff holding peak intensity for seamless boss looping. "
            "Retro Japanese PlayStation 2 boss OST, dramatic and terrifying, instrumental only, strictly no vocals, no choir lyrics, no singing."
        ),
    },
    {
        "id": "05",
        "key": "extraction",
        "filename": "05_final_evac_raijin.mp3",
        "title": "Final Evac — Raijin Inbound (Extraction)",
        "jp": "最終撤収 · 雷神進入",
        "usage": "Extraction Countdown — high-adrenaline escape to truck/Kestrel 2",
        "bpm": 138,
        "musical_key": "F Minor",
        "prompt": (
            "Retro 1998 PlayStation 1 Japanese survival horror final escape countdown soundtrack in F minor, "
            "urgent breathless tempo at 138 BPM. "
            "Relentless ticking 90s analog synthesizer arpeggio, pounding military snare breakbeats fused with thunderous Japanese taiko drums, "
            "soaring retro 90s FM synth brass fanfare, desperate heroic minor-key lead synth melody, and pulsing emergency tension bass. "
            "[0:00 - 0:15] Intro: Urgent ticking analog synth sequence and military snare roll as the evacuation flare goes up. "
            "[0:15 - 0:55] Sprint to Evac: Full 138 BPM breakbeat and taiko drive with a soaring retro Japanese action-horror melody. "
            "[0:55 - 1:30] Final Stand Climax: Dramatic octave synth brass swells, relentless rhythmic koto/synth arpeggios, and pounding percussion. "
            "[1:30 - 1:50] Loop Tail: High-energy ticking bass and drum drive ready to loop until extraction completes. "
            "Classic late-90s Japanese survival horror self-destruct/escape sequence vibe, crisp retro synth mix, instrumental only, strictly no vocals, no singing."
        ),
    },
    {
        "id": "06",
        "key": "interior",
        "filename": "06_ward_blackout_interior.mp3",
        "title": "Blackout & Ward Interiors (Claustrophobic Drone)",
        "jp": "停電 · 廃墟深部",
        "usage": "Ward Interiors & BLACKOUT event — oppressive dark ambient",
        "bpm": 56,
        "musical_key": "A Minor / Atonal",
        "prompt": (
            "Retro 1999 Japanese psychological survival horror interior dark ambient soundscape in A minor, "
            "ultra-slow oppressive tempo at 56 BPM. "
            "Deep subterranean metallic resonance drone, subtle flickering fluorescent tube hum texture, "
            "sparse eerie detuned Japanese biwa plucks echoing in a dark corridor, faint distant suzu shrine bell shiver, "
            "and cold cavernous concrete reverb with subtle 90s tape flutter. "
            "[0:00 - 0:25] Intro: Cold subterranean low drone and faint metallic pipe creaks in empty darkness. "
            "[0:25 - 1:05] Corridor Tension: Sparse ghostly detuned biwa notes and eerie low bowed dissonances breathing in and out. "
            "[1:05 - 1:30] Outro: Returns to minimal dark hum and faint shrine bell shimmer for seamless looping. "
            "No drums, pure Silent Hill / Fatal Frame claustrophobic retro Japanese horror atmosphere, instrumental only, strictly no vocals."
        ),
    },
]


def load_dotenv_if_needed() -> None:
    if os.environ.get("GEMINI_API_KEY"):
        return
    for candidate in (ROOT / ".env", ROOT / "Tools" / ".env"):
        if candidate.is_file():
            for raw in candidate.read_text(encoding="utf-8").splitlines():
                line = raw.strip()
                if not line or line.startswith("#") or "=" not in line:
                    continue
                k, v = line.split("=", 1)
                k = k.strip()
                v = v.strip().strip('"').strip("'")
                if k == "GEMINI_API_KEY" and v:
                    os.environ["GEMINI_API_KEY"] = v
                    return


def extract_audio_bytes(interaction) -> tuple[bytes | None, str]:
    audio = getattr(interaction, "output_audio", None)
    if audio and getattr(audio, "data", None):
        raw = audio.data
        data = base64.b64decode(raw) if isinstance(raw, str) else bytes(raw)
        mime = getattr(audio, "mime_type", None) or "audio/mpeg"
        return data, mime

    # Fallback: walk steps / outputs in case of interleaved response blocks
    for step in getattr(interaction, "steps", None) or []:
        for part in getattr(step, "content", None) or []:
            if getattr(part, "type", None) == "audio" and getattr(part, "data", None):
                raw = part.data
                data = base64.b64decode(raw) if isinstance(raw, str) else bytes(raw)
                mime = getattr(part, "mime_type", None) or "audio/mpeg"
                return data, mime
    for part in getattr(interaction, "outputs", None) or []:
        if getattr(part, "type", None) == "audio" and getattr(part, "data", None):
            raw = part.data
            data = base64.b64decode(raw) if isinstance(raw, str) else bytes(raw)
            mime = getattr(part, "mime_type", None) or "audio/mpeg"
            return data, mime
    return None, ""


def write_preview_html(out_dir: Path, manifest: list[dict]) -> Path:
    cards = []
    for item in manifest:
        exists = (out_dir / item["filename"]).is_file()
        size_kb = ((out_dir / item["filename"]).stat().st_size / 1024) if exists else 0
        player_html = (
            f'<audio controls loop preload="metadata" src="{item["filename"]}"></audio>'
            f'<div class="meta">READY &middot; {size_kb:.0f} KB &middot; {item["bpm"]} BPM &middot; {item["musical_key"]}</div>'
            if exists
            else f'<div class="meta pending">NOT GENERATED YET &middot; {item["bpm"]} BPM &middot; {item["musical_key"]}</div>'
        )
        cards.append(
            f"""
            <div class="card">
              <div class="top">
                <span class="num">{item["id"]}</span>
                <div>
                  <div class="title">{item["title"]}</div>
                  <div class="jp">{item["jp"]} &mdash; {item["usage"]}</div>
                </div>
              </div>
              {player_html}
            </div>
            """
        )

    html = f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8" />
<title>The Last Noobian — Retro Japanese OST Preview</title>
<style>
  body {{ background:#0b0a0e; color:#ece6dc; font-family:Segoe UI,system-ui,sans-serif; max-width:900px; margin:32px auto; padding:0 20px; }}
  h1 {{ color:#e43832; letter-spacing:1.5px; margin-bottom:4px; }}
  p.sub {{ color:#9a928a; margin-top:0; margin-bottom:24px; }}
  .card {{ background:#15131a; border:1px solid #2d2630; border-left:4px solid #e43832; padding:16px 18px; margin-bottom:14px; border-radius:4px; }}
  .top {{ display:flex; align-items:center; gap:14px; margin-bottom:10px; }}
  .num {{ font-size:22px; font-weight:800; color:#e8a838; font-family:Consolas,monospace; }}
  .title {{ font-size:16px; font-weight:700; }}
  .jp {{ font-size:12px; color:#a89f96; margin-top:2px; }}
  audio {{ width:100%; height:36px; margin-top:6px; }}
  .meta {{ font-size:11px; color:#7ac490; margin-top:6px; font-family:Consolas,monospace; }}
  .meta.pending {{ color:#c97c5d; }}
</style>
</head>
<body>
  <h1>THE LAST NOOBIAN · RETRO JAPANESE OST</h1>
  <p class="sub">Generated with Google Lyria 3.5 (44.1 kHz Stereo) &mdash; Loop enabled on each player to test seamless game loops.</p>
  {''.join(cards)}
</body>
</html>
"""
    preview_path = out_dir / "preview.html"
    preview_path.write_text(html, encoding="utf-8")
    return preview_path


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate Retro Japanese OST for The Last Noobian using Lyria 3.5")
    parser.add_argument("--preview", action="store_true", help="Use lyria-3-clip-preview (30s clips) instead of full lyria-3.5")
    parser.add_argument("--tracks", nargs="+", help="Specific track IDs or keys to generate (e.g. --tracks 01 04 or --tracks sanctuary boss)")
    parser.add_argument("--force", action="store_true", help="Regenerate tracks even if the MP3 file already exists")
    parser.add_argument("--dry-run", action="store_true", help="Show selected tracks, prompts, and estimated cost without calling the API")
    args = parser.parse_args()

    model = "lyria-3-clip-preview" if args.preview else "lyria-3.5"
    unit_cost = 0.04 if args.preview else 0.08

    selected = TRACKS
    if args.tracks:
        wanted = {t.lower().zfill(2) if t.isdigit() else t.lower() for t in args.tracks}
        selected = [t for t in TRACKS if t["id"] in wanted or t["key"] in wanted]
        if not selected:
            print("No matching tracks. Valid IDs/keys:", ", ".join(f"{t['id']}({t['key']})" for t in TRACKS))
            return 2

    OUT_DIR.mkdir(parents=True, exist_ok=True)

    if args.dry_run:
        print(f"DRY RUN — Model: {model} (~${unit_cost:.2f}/track, est. total ${unit_cost * len(selected):.2f})")
        print(f"Output directory: {OUT_DIR}\n")
        for t in selected:
            out_file = OUT_DIR / t["filename"]
            status = "EXISTS (skip unless --force)" if out_file.is_file() else "WILL GENERATE"
            print(f"[{t['id']}] {t['title']} ({t['jp']}) -> {t['filename']} [{status}]")
            print(f"     {t['bpm']} BPM | {t['musical_key']}")
            print(f"     Prompt: {t['prompt'][:160]}...\n")
        write_preview_html(OUT_DIR, TRACKS)
        (OUT_DIR / "manifest.json").write_text(json.dumps(TRACKS, indent=2, ensure_ascii=False), encoding="utf-8")
        print(f"Wrote preview page: {OUT_DIR / 'preview.html'}")
        return 0

    load_dotenv_if_needed()
    if not os.environ.get("GEMINI_API_KEY"):
        print(
            "ERROR: GEMINI_API_KEY is not set.\n"
            "Set it in PowerShell before running:\n"
            '  $env:GEMINI_API_KEY = "YOUR_PAID_GEMINI_API_KEY"\n'
            "Or save GEMINI_API_KEY=... in a gitignored .env file in the project root.",
            file=sys.stderr,
        )
        return 3

    try:
        from google import genai
    except ImportError:
        print(
            "ERROR: google-genai SDK not installed in this Python.\n"
            'Run via uv:  uv run --with "google-genai>=3.5.0" Tools/generate_ost.py',
            file=sys.stderr,
        )
        return 1

    client = genai.Client()
    print(f"Generating {len(selected)} Retro Japanese OST track(s) with {model} -> {OUT_DIR}")

    generated = 0
    for t in selected:
        out_file = OUT_DIR / t["filename"]
        if out_file.is_file() and not args.force:
            print(f"  [{t['id']}] SKIP (already exists): {out_file.name}")
            continue

        print(f"  [{t['id']}] Composing '{t['title']}' ({t['jp']})...", flush=True)
        t0 = time.time()
        interaction = client.interactions.create(
            model=model,
            input=t["prompt"],
        )
        data, mime = extract_audio_bytes(interaction)
        if not data:
            print(f"  [{t['id']}] FAILED: no audio returned (status={getattr(interaction, 'status', '?')})", file=sys.stderr)
            continue

        out_file.write_bytes(data)
        elapsed = time.time() - t0
        generated += 1
        print(f"  [{t['id']}] SAVED {out_file.name} ({len(data)/1024:.0f} KB, {mime}, {elapsed:.1f}s)")

    (OUT_DIR / "manifest.json").write_text(json.dumps(TRACKS, indent=2, ensure_ascii=False), encoding="utf-8")
    preview = write_preview_html(OUT_DIR, TRACKS)
    print(f"\nDone! Generated {generated} track(s). Open {preview} in your browser to audition.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
