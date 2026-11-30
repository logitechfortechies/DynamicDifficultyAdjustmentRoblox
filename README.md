# The Last Noobian — Dynamic Difficulty Adjustment (Roblox)

A co-op PvE extraction survival-horror game built in Roblox Luau featuring an adaptive **Dynamic Difficulty Adjustment (DDA)** and **AI Pacing Director** system.

Players deploy from the **Sanctuary** (`The Last Noobian.rbxl`) into **Shimokawa Ward** (`Shimokawa Ward.rbxl`) to scavenge supplies, fight anomalies and raid bosses with firearms, melee combat, and Onmyodo magic, harvest Kegare, and extract with their loot—or drop their carried gear on death.

## Dynamic Difficulty Adjustment & AI Systems

- **Adaptive Skill Model (`src/ward/ServerScriptService/AdaptiveDifficulty.lua`):** Elo-based per-player rating targeting a 60% survival/extraction rate. Dynamically tunes anomaly pressure, incoming damage scaling, and supply drop cadence across raids.
- **AI Pacing Director (`src/ward/ServerScriptService/AIDirector.lua`):** Three-phase pacing loop (**BuildUp → Peak → Relax**) driven by live squad **Intensity** (damage taken, downed states, nearby threats), **Condition** (health and ammo), and **Stakes** (carried Yen/loot value). Drives `ZombieRoundDirector` roamers and pressure hordes, with built-in **Adaptive vs. Fixed** A/B mode logging to Creator Analytics.
- **Overseer Signal 121.5 (`OverseerService.server.lua` / `OverseerClient.client.lua`):** Live event-driven radio director reacting to squad intensity, downed states, hordes, and raid milestones.
- **Allied Squad & Navigation (`AllyService.server.lua`, `NavHelper.lua`, `EnemyBrain.lua`, `BossService.server.lua`):** Autonomous allied NPCs (Soldiers, Medics, Police, Officers) that patrol, respond to shout commands, rescue/revive downed players, and route around urban obstacles alongside enemies and the *Kurogane no Oni* raid boss via shared collision-group and budgeted `PathfindingService` navigation.

## Gameplay Systems

- **Firearms & Melee:** 8 firearms and 3 melee weapons with 3D `ViewportFrame` HUD/inventory thumbnails (`WeaponThumb.lua`), Gunsmith upgrades, hit-zone multipliers, bare-handed 4-hit combos, stagger → RE-style kick, grab/throw, timed parry + riposte counter, Heat Actions, and whole-number damage calculation.
- **Onmyodo Magic:** 8 unlockable spells (`Kitsunebi`, `Onibi`, `Ibara`, `Kodama`, `Kekkai`, `Ishigaki`, `Iwanami`, `Kagutsuchi` ultimate), Kegare cooldown haste, and 10 elemental/weapon combos (`Wildfire`, `Pyre`, `Magma`, `Impale`, `Landslide`, `Stone Circle`, `Sacred Flame`, `Sanctuary`, `Spirit Lantern`, `Ghost Round`).
- **Extraction & Survival Loop:** Container looting, corpse Kegare harvesting (with *Yomigaeri* corpse reanimation), downed/revive states, quick healing, persistent DataStore stash/progression/cosmetics, and helicopter/convoy extraction.

## Repository Structure

| Path | Description |
|---|---|
| `src/lobby/` | Exported Luau scripts for the Sanctuary lobby place (*The Last Noobian*) |
| `src/ward/` | Exported Luau scripts for the Shimokawa Ward match place (*Shimokawa Ward*) |
| `The Last Noobian.rbxl` | Full Roblox Studio lobby place file (Git LFS) |
| `Shimokawa Ward.rbxl` | Full Roblox Studio match place file (Git LFS) |
| `Assets/` | Blender source models (`.blend`), exports (`.fbx`, `.rbxm`), textures, and build scripts |
| `Tools/` | Utility scripts, including `export_scripts.py` and `generate_ost.py` |
| `audio/ost/` | Soundtrack manifest and browser preview metadata |

Script naming follows Rojo conventions: `*.server.lua` (`Script`), `*.client.lua` (`LocalScript`), and `*.lua` (`ModuleScript`). Both places share modules under `ReplicatedStorage/HorrorGame/Modules` and toggle match-only services via `PlaceConfig`.

## Opening & Exporting Scripts

1. Make sure [Git LFS](https://git-lfs.com/) is installed (`git lfs pull`) so `.rbxl`, `.blend`, `.fbx`, and texture files download properly.
2. Open `The Last Noobian.rbxl` or `Shimokawa Ward.rbxl` in **Roblox Studio**.
3. After saving script edits from Studio back to the `.rbxl` files, refresh `src/` with Python 3.14+:
   ```bash
   python Tools/export_scripts.py "The Last Noobian.rbxl" src/lobby
   python Tools/export_scripts.py "Shimokawa Ward.rbxl" src/ward
   ```
