# The Last Noobian

Co-op survival horror for Roblox, set in a haunted Japan. The game measures how well each squad plays and adjusts its difficulty live.

![The 30 spell cards](Assets/Shop/Spell_Cards/sheet_spell_cards.jpg)

## Places

\- **The Last Noobian** (lobby): shops, armory, shrine, gacha, trading and a combat simulation  
\- **Shimokawa Ward**: story raids. Loot, fight, finish objectives, extract  
\- **Tokyo Death Highway**: endless drive in a Humvee, stopping to loot buildings and refuel

## Dynamic difficulty

\- `AdaptiveDifficulty`: Elo-style rating per player, aims for a 60% survival rate  
\- `AIDirector`: build up, peak, relax. Driven by squad intensity, condition and stakes  
\- Adaptive and Fixed modes are both logged to analytics for comparison

## Content

\- 30 spells in 6 elements with 35 combos. Models are sculpted and baked in Blender  
\- 8 firearms, 3 melee weapons and 19 weapon skins with full PBR textures  
\- R6 anomalies and 2 raid bosses, R15 allies that fight, heal and take orders  
\- Humvee with a mounted gun, player-flown gunship, destructible buildings  
\- Original Japanese soundtrack

## Folders

\- `*.rbxl`: the three places  
\- `src/lobby`, `src/ward`, `src/tokyo_death_highway`: scripts exported from each place  
\- `Assets`: Blender models, textures, cards and icons  
\- `Tools`: Blender builders, animation and audio tools, export script  
\- `audio`: music and sound effects

## Setup

\- Install [Git LFS](https://git-lfs.com/), clone, then run `git lfs pull`  
\- Open a `.rbxl` file in Roblox Studio  
\- After saving a place to file, refresh its scripts (Python 3.14+):

```bash
python Tools/export_scripts.py "The Last Noobian.rbxl" src/lobby
python Tools/export_scripts.py "Shimokawa Ward.rbxl" src/ward
python Tools/export_scripts.py "Tokyo Death Highway.rbxl" src/tokyo_death_highway
```
