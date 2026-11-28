# The Last Noobian

A co-op PvE extraction horror game on Roblox, inspired by Resident Evil and built as a Final Year Project at the University of Greenwich.

You deploy from the **Sanctuary** (the lobby place) into **Shimokawa Ward** (the match place). There you search for loot, fight anomalies with guns, melee and spells, and either extract with what you carry or lose it when you die.

## What's in this repo

| Path | What it is |
|---|---|
| `src/lobby/` | Every script in the lobby place, *The Last Noobian*, exported as text |
| `src/ward/` | Every script in the match place, *Shimokawa Ward*, exported as text |
| `The Last Noobian.rbxl`, `Shimokawa Ward.rbxl` | The full place files (maps, models, UI). Stored with Git LFS |
| `Assets/` | Models made in Blender (`.blend`), their exports (`.fbx`, `.rbxm`), textures, and the scripts that build them |
| `Tools/` | Asset, render and export tools, including `export_scripts.py` |
| `The_Last_Noobian_FYP_Report.md` | The Final Year Project report |

The script tree follows Rojo's naming. A `Script` is `Name.server.lua`, a `LocalScript` is `Name.client.lua` and a `ModuleScript` is `Name.lua`. A script that has scripts inside it becomes a folder with `init.*.lua`. Each place also has a `_manifest.json` listing every script.

## Architecture in one paragraph

Both places run the same shared modules from `ReplicatedStorage.HorrorGame.Modules`. `PlaceConfig` decides whether a place is the lobby or the match, and each script switches itself on or off accordingly. The server is the authority: clients send requests through RemoteEvents, and the server validates every one. Player data lives in four DataStores (`TLN_PlayerData_v1`, `TLN_Progress_v1`, `TLN_Settings_v1`, `TLN_Cosmetics_v1`) and is protected by session locks. Squads travel between the places with TeleportService.

## The AI Director

`src/ward/ServerScriptService/AIDirector.lua` is an adaptive pacing director, modelled on Left 4 Dead's AI Director.

**What it measures**, for every survivor:
- **Intensity:** goes up with damage taken, being downed, and anomalies close by; falls once things go quiet.
- **Condition:** a mix of health and ammo.
- **Stakes:** the yen value of the loot you'd lose if you died.

**What it does with that.** It runs a three-phase cycle:
1. **Build-up:** spawning scales with the squad's condition.
2. **Peak:** the fight plays out.
3. **Relax:** fewer roamers and no pressure hordes.

It then feeds `ZombieRoundDirector`, which spawns the roamers and timed hordes.

**A/B testing.** Each server runs either `Adaptive` or `Fixed` (the game as it was before the Director). Every raid's outcome, length, average intensity and number of peaks is logged to Creator Analytics, tagged with the mode, so the two can be compared.

## Updating the exported scripts

Studio keeps the code inside the place files. To refresh `src/` after changing scripts:

1. In Studio, **File → Save to File**, over the `.rbxl` in this folder (do this for both places).
2. Run:
   ```
   python Tools/export_scripts.py "The Last Noobian.rbxl" src/lobby
   python Tools/export_scripts.py "Shimokawa Ward.rbxl" src/ward
   ```
3. Commit and push.

The exporter needs Python 3.14 or newer.

> **Snapshot note (28 Nov 2026):** the two `.rbxl` files in the first commit were saved at 11:11 that day, before the AI Director was added. `src/ward/` already contains the Director: the new `AIDirector.lua` and the edited `ZombieRoundDirector.server.lua`, both checked byte for byte against the live place. Saving the places to file again brings the `.rbxl` files up to date.

## Not in the repo

The `RE/` folder isn't included. It holds third-party reference images and video that are inspiration only, not project content.
