# The Last Noobian

Co-op survival horror on Roblox, set in a Japan at war. First the armies came. Then the dead got up. The game measures how well each squad plays and changes its difficulty live.

**[Play on Roblox](https://www.roblox.com/games/1321710640)**

![The vehicle hall in the lobby](docs/media/vehicle_hall.jpg)

## Modes

\- **The Sanctuary** (lobby, 12 players): shops, armory, shrine, gacha, shooting range, combat simulation and a hall with every vehicle  
\- **Shimokawa Ward**: story raids. Loot, fight, finish the job, get out  
\- **Battle for Yomikawa**: two armies, players and AI soldiers, with tanks and helicopters  
\- **Tokyo Death Highway** (up to 4 players): build a Humvee, keep it running, find the way out

| | |
|---|---|
| ![Tanks in the Ward](docs/media/ward_tanks.jpg) | ![Helicopter over the town](docs/media/ward_helicopter.jpg) |
| ![The Highway](docs/media/highway.jpg) | ![The convoy leaves the lobby](docs/media/convoy.jpg) |

## Dynamic difficulty

\- `AdaptiveDifficulty`: Elo-style rating per player, aims for a 60% survival rate  
\- `AIDirector`: build up, peak, relax. Driven by squad intensity, condition and stakes  
\- Adaptive and Fixed modes are both logged to analytics for comparison

## Vehicles

\- Tanks: Abrams, T-80BVM, T-14 Armata  
\- Fighting vehicle: Bradley, with room for six  
\- Trucks: Humvee, Tigr  
\- Helicopters: Apache, Hind, Black Hawk, Hip  
\- Every seat has a job: driver, gunner, commander, pilot, door guns  
\- One model per vehicle, painted for six nations from a single data file

![The flight line](docs/media/flight_line.jpg)

## Combat

\- 30 spells in 6 elements with 35 combos  
\- Rifles, machine guns, pistols and shotguns with real sights, reloads and recoil  
\- Crouch, lie down, lean, vault, and quick melee  
\- Damage per body part, ragdolls and buildings that come down  
\- Soldiers that take cover, heal, drive and follow orders

![The 30 spell cards](Assets/Shop/Spell_Cards/sheet_spell_cards.jpg)

## Made for this game

\- Models are built in Blender with scripts in `Tools` and baked to PBR textures  
\- Vehicles, spells, weapons and most buildings are our own models  
\- Original Japanese soundtrack

## Folders

\- `*.rbxl`: the three places  
\- `src/lobby`, `src/ward`, `src/tokyo_death_highway`: scripts exported from each place  
\- `Assets`: Blender models, textures, cards and icons  
\- `Tools`: Blender builders, animation and audio tools, export script  
\- `audio`: music and sound effects  
\- `docs/media`: screenshots

## Setup

\- Install [Git LFS](https://git-lfs.com/), clone, then run `git lfs pull`  
\- Open a `.rbxl` file in Roblox Studio  
\- After saving a place to file, refresh its scripts (Python 3.14+):

```bash
python Tools/export_scripts.py "The Last Noobian.rbxl" src/lobby
python Tools/export_scripts.py "Shimokawa Ward.rbxl" src/ward
python Tools/export_scripts.py "Tokyo Death Highway.rbxl" src/tokyo_death_highway
```
