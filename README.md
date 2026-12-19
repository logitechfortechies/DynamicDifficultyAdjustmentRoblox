# The Last Noobian — Dynamic Difficulty Adjustment (Roblox)

A co-op PvE extraction survival-horror game built in Roblox Luau featuring an adaptive **Dynamic Difficulty Adjustment (DDA)**, **AI Pacing Director**, rebuilt **v3 Cycles-PBR Weapons & Skins**, **Emissive-Rebaked Onmyodo Magic**, and a **9-Track Pure Traditional Japanese *Wagakki* Adaptive OST**.

Players deploy from the **Sanctuary** (`The Last Noobian.rbxl`) into **Shimokawa Ward** (`Shimokawa Ward.rbxl`) to scavenge supplies, fight anomalies and dual raid bosses with firearms, melee combat, vehicle turrets, gunships, and Onmyodo magic, harvest Kegare, and extract with their loot—or drop their carried gear on death.

---

## Dynamic Difficulty Adjustment & AI Systems

- **Adaptive Skill Model (`src/ward/ServerScriptService/AdaptiveDifficulty.lua`):** Elo-based per-player rating targeting a 60% survival/extraction rate. Dynamically tunes anomaly pressure, incoming damage scaling, and supply drop cadence across raids.
- **AI Pacing Director (`src/ward/ServerScriptService/AIDirector.lua`):** Three-phase pacing loop (**BuildUp → Peak → Relax**) driven by live squad **Intensity** (damage taken, downed states, nearby threats), **Condition** (health and ammo), and **Stakes** (carried Yen/loot value). Drives `ZombieRoundDirector` roamers and pressure hordes, with built-in **Adaptive vs. Fixed** A/B mode logging to Creator Analytics.
- **Overseer Signal 121.5 (`OverseerService.server.lua` / `OverseerClient.client.lua`):** Live event-driven radio director with live 3D allied NPC & Raijin gunship comms portraits reacting to squad intensity, special anomalies, downed states, hordes, and raid milestones.
- **Allied Squad & Navigation (`AllyService.server.lua`, `NavHelper.lua`, `EnemyBrain.lua`, `BossService.server.lua`):** Autonomous R6 Avatar Catalog allied NPCs (Soldiers, Medics, Police, Officers, Firefighters, Doctors, Workers, Keepers) plus 6 dressed R15 Sanctuary NPCs that patrol, respond to shout commands, rescue/revive downed players, and route around urban obstacles via shared collision-group and budgeted `PathfindingService` navigation.

---

## Pure Traditional Japanese *Wagakki* Adaptive OST

- **9-State Adaptive Music Director (`HorrorAudioDirector.client.lua`, `LobbyHub.client.lua`, `audio/ost_japanese/`, `Tools/ost_studio/`):** Full 20-instrument traditional Japanese *wagakki* orchestra (*Shakuhachi*, *Koto*, 17-string *Jūshichigen*, *Tsugaru Shamisen*, *Biwa*, *Kokyū*, *Shō*, *Hichiriki*, *Ryūteki*, *Nohkan*, *Horagai*, *Ō-daiko*, *Okedō-daiko*, *Shime-daiko*, *Kotsuzumi*, *Ōtsuzumi*, *Hyōshigi*, *Kagura-suzu*, *Orin*, *Dora*):
  1. **Sanctuary Calm (`01_jp_kamiyama_shrine_calm.mp3`):** Lobby safe-room theme.
  2. **Onmyō Reliquary Gacha (`04_jp_onmyo_shrine_gacha.mp3`):** Plays un-ducked in the Hub `CASES` tab.
  3. **Ward Patrol (`02_jp_shimokawa_yokai_explore.mp3`):** Atmospheric exploration across Shimokawa Ward.
  4. **Kaidan Blackout (`08_jp_kaidan_blackout_ambient.mp3`):** Claustrophobic interior and `BLACKOUT` bed.
  5. **Hyakki Yagyō Horde / Combat (`03_jp_horde_hyakki_yagyo.mp3`):** *Jo-Ha-Kyū* slow-to-fast build resetting on horde trigger.
  6. **Dual Raid Bosses (`05_jp_kurogane_shogun_boss.mp3` & `06_jp_daitengu_storm_boss.mp3`):** Distinct themes for *Kurogane no Oni* and *Yomi no Daitengu* with Phase II escalation.
  7. **Raijin Extraction (`07_jp_raijin_extraction_60s.mp3`):** Exact 60-second accelerating evacuation sprint ending on a Kabuki *dome*.
  8. **Last Breath Downed (`09_jp_downed_last_breath_20s.mp3`):** Exact 20-second escalating bleed-out cue.
- **Edition A Review Archive (`audio/ost/`):** Resident Evil × Japanese fusion edition preserved alongside the interactive browser preview players (`preview.html`).

---

## Rebuilt v3 Weapons, Combat Overhaul & Armed Vehicles

- **Rebuilt v3 Firearms & Melee Arsenal (`Assets/Weapons_v3/`, `Tools/weapon_asset_ids_v3.json`, `Tools/melee_asset_ids_v3.json`):** All 8 firearms (`M4`, `HuntingRifle`, `PumpShotgun`, `SMG`, `Magnum`, `Judge`, `USP`, `Marakov`) and 3 melee weapons (`CombatKnife`, `FireAxe`, `Crowbar`) rebuilt from scratch with full 4-map Cycles PBR (`Color`, `Normal`, `Roughness`, `Metalness`), crisp sightlines, and transparent scope/light lenses.
- **GTA × RE Weapon Wheel, True Muzzle Ballistics & Procedural Hit Reactions (`WeaponWheel.client.lua`, `WeaponDisplayService.server.lua`, `RemoteWeaponPose.client.lua`, `AimLine.lua`, `HitReactions.client.lua`):** Radial weapon wheel (`[Q]`), muzzle-to-aim traces, spring-damped `Motor6D` limb impulses across R6/R15 rigs, 4-hit melee combos, timed parry (`[F]`), Heat Actions (`[T]`), and flyable Raijin Gunship / HMV M2 turrets (`GunshipFlightService.server.lua`, `MountedGunService.server.lua`).

![Rebuilt v3 Weapon Arsenal](Assets/Weapons_v3/preview/sheet_weapons_v3.png)

---

## Rebuilt v3 Weapon Skins, Spell Skins & Reliquary Lootbox

- **19 Rebuilt v3 PBR Weapon Skins (`Assets/Skins/`, `Tools/skin_asset_ids_v3.json`, `CosmeticCatalog.lua`):** 16 UV-matched firearm skins (`Marakov Night Ops`, `Uzi Hazard`, `Judge Sakura Brass`, `Rifle Cedar Stalker`, `USP Printstream`, `Shotgun Damascus`, `M4 Kitsune Azure`, `Shotgun Hanafubuki`, `Magnum Raijin`, `Uzi Yomi Crimson`, `Rifle Hisame Frost`, `M4 Tenkū`, `Shotgun Kagutsuchi`, `M4 Oni Shogun`, `★ Magnum Amaterasu`, `★ M4 Futsunushi`) plus 3 melee skins (`Bowie`, `Fire Brigade Axe`, `Wrecker Crowbar`) with matching v3 icons.
- **3 CS2-Style Reliquary Cases, Independent Pity & Trading Post (`LootboxService.server.lua`, `TradeService.server.lua`, `CosmeticService.server.lua`):** Separate 20-open Covert+ and 60-open ★ Mythic hard pity for Weapons vs. Spells, stackable duplicates, tradable Spell Scrolls, and anti-scam Sanctuary Trading Post.

![Rebuilt v3 Weapon Skins](Assets/Weapons_v3/preview/sheet_skins_v3.png)

---

## High-Poly Onmyodo Magic (Emissive Rebake & Forbidden Remakes)

- **20 High-Poly Spells with Baked Emissive Masks (`Assets/Spells_HQ/`, `Tools/spell_glow_asset_ids.json`, `SpellService.server.lua`, `SpellClient.client.lua`, `SpellDemoViewport.lua`):** All 13 glow-role spells upgraded from flat `Neon` to UV-mapped `SurfaceAppearance` color + greyscale `EmissiveMaskContent` + per-part `EmissiveTint`, and the two 0.5% Mythic Forbidden spells (**`SK_Amaterasu`** Yata no Kagami solar mirror and **`SK_Tsukuyomi`** cratered Blood Moon + tilted time-stop clock ring) remade from scratch with full 4-map PBR + emissive ribbons. `SpellService.styleSpellModel` and `SpellDemoViewport` preserve `SurfaceAppearance` and tint `EmissiveTint` directly for all 19 Spell Skins.

![Onmyodo Spells Emissive Rebake and Forbidden Remakes](Assets/Spells_HQ/preview/sheet_spells_glow_v2.png)

---

## Kegare Horror Enemies, 4 Specials & Dual Raid Bosses

- **10 Humanoid Anomalies & 4 Upgraded Specials (`EnemyCatalogBuilder.lua`, `ZombieRoundDirector.server.lua`):** Dressed with curated Roblox Avatar Catalog tattered Japanese outfits, UGC gear, Cycles-baked Kegare corruption modules, and *Yomigaeri* reanimation (`Anom_Brute`, `Anom_Screamer`, `Anom_Crawler`, `Anom_Gaki`).
- **Dual R6 Raid Bosses (`BossService.server.lua`, `BossHud.client.lua`, `ParryServer.server.lua`):** **Kurogane no Oni** (Cursed Shogun of Shimokawa) and **Yomi no Daitengu** (Storm Lord of Shimokawa), each with parryable signatures, Phase II enrages, and dedicated Pure Japanese *Wagakki* boss themes.

---

## Repository Structure

| Path | Description |
|---|---|
| `src/lobby/` | Exported Luau scripts for the Sanctuary lobby place (*The Last Noobian*) |
| `src/ward/` | Exported Luau scripts for the Shimokawa Ward match place (*Shimokawa Ward*) |
| `The Last Noobian.rbxl` | Full Roblox Studio lobby place file (Git LFS) |
| `Shimokawa Ward.rbxl` | Full Roblox Studio match place file (Git LFS) |
| `Assets/` | Blender source models (`.blend`), Cycles-baked PBR exports (`.fbx`), textures, icons, and Dec 19 preview renders |
| `Tools/` | Utility scripts, Blender weapon/spell kits (`Tools/ward_kit/`), animation pipeline (`Tools/anim/`), OST synthesis studio (`Tools/ost_studio/`), and Roblox asset ID manifests |
| `audio/ost_japanese/` | 9-track Pure Traditional Japanese *Wagakki* OST (in-game active edition) + `preview.html` |
| `audio/ost/` | 9-track Resident Evil × Japanese Fusion OST (saved for review) + `preview.html` |

Script naming follows Rojo conventions: `*.server.lua` (`Script`), `*.client.lua` (`LocalScript`), and `*.lua` (`ModuleScript`). Both places share modules under `ReplicatedStorage/HorrorGame/Modules` and toggle match-only services via `PlaceConfig`.

## Opening & Exporting Scripts

1. Make sure [Git LFS](https://git-lfs.com/) is installed (`git lfs pull`) so `.rbxl`, `.blend`, `.fbx`, `.png`, and `.mp3` files download properly.
2. Open `The Last Noobian.rbxl` or `Shimokawa Ward.rbxl` in **Roblox Studio**.
3. After saving script edits from Studio back to the `.rbxl` files, refresh `src/` with Python 3.14+:
   ```bash
   python Tools/export_scripts.py "The Last Noobian.rbxl" src/lobby
   python Tools/export_scripts.py "Shimokawa Ward.rbxl" src/ward
   ```
