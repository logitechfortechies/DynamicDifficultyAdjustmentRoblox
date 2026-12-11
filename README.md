# The Last Noobian — Dynamic Difficulty Adjustment (Roblox)

A co-op PvE extraction survival-horror game built in Roblox Luau featuring an adaptive **Dynamic Difficulty Adjustment (DDA)** and **AI Pacing Director** system.

Players deploy from the **Sanctuary** (`The Last Noobian.rbxl`) into **Shimokawa Ward** (`Shimokawa Ward.rbxl`) to scavenge supplies, fight anomalies and dual raid bosses with firearms, melee combat, vehicle turrets, gunships, and Onmyodo magic, harvest Kegare, and extract with their loot—or drop their carried gear on death.

---

## Dynamic Difficulty Adjustment & AI Systems

- **Adaptive Skill Model (`src/ward/ServerScriptService/AdaptiveDifficulty.lua`):** Elo-based per-player rating targeting a 60% survival/extraction rate. Dynamically tunes anomaly pressure, incoming damage scaling, and supply drop cadence across raids.
- **AI Pacing Director (`src/ward/ServerScriptService/AIDirector.lua`):** Three-phase pacing loop (**BuildUp → Peak → Relax**) driven by live squad **Intensity** (damage taken, downed states, nearby threats), **Condition** (health and ammo), and **Stakes** (carried Yen/loot value). Drives `ZombieRoundDirector` roamers and pressure hordes, with built-in **Adaptive vs. Fixed** A/B mode logging to Creator Analytics.
- **Overseer Signal 121.5 (`OverseerService.server.lua` / `OverseerClient.client.lua`):** Live event-driven radio director with live 3D allied NPC & Raijin gunship comms portraits reacting to squad intensity, special anomalies, downed states, hordes, and raid milestones.
- **Allied Squad & Navigation (`AllyService.server.lua`, `NavHelper.lua`, `EnemyBrain.lua`, `BossService.server.lua`):** Autonomous R6 Avatar Catalog allied NPCs (Soldiers, Medics, Police, Officers, Firefighters, Doctors, Workers, Keepers) plus 6 dressed R15 Sanctuary NPCs that patrol, respond to shout commands, rescue/revive downed players, and route around urban obstacles via shared collision-group and budgeted `PathfindingService` navigation.

---

## Combat Overhaul, Weapon Wheel & Armed Vehicles

- **GTA × RE Weapon Wheel & Held Weapons (`WeaponWheel.client.lua`, `WeaponDisplayService.server.lua`, `RemoteWeaponPose.client.lua`):** Tap `[Q]` to cycle firearms, melee weapons, and bare hands, or hold `[Q]` to open the radial weapon wheel without halting movement. Equipped firearms are built server-side so every player sees live weapon skins and aim poses.
- **True Muzzle Ballistics & Procedural Hit Reactions (`AimLine.lua`, `HitReactions.client.lua`, `WeaponServer.server.lua`):** Shots trace from the weapon muzzle toward the aim point, and every bullet or melee strike drives a spring-damped `Motor6D` impulse on the exact hit limb (head snap, torso jolt, arm/leg knockback) across both R6 and R15 rigs.
- **Expanded Melee, Parry & Unified Interactions (`MeleeServer.server.lua`, `ParryServer.server.lua`, `PromptUI.client.lua`, `Keybinds.lua`):** 4-hit combos, stagger → RE-style kick, grab/throw, timed parry (`[F]`) opening a `Parry Counter` riposte window, Yakuza-style Heat Actions (`[T]`), unified RE keycap proximity prompts, and fully rebindable controls.
- **Flyable Raijin Gunship & Mounted Turrets (`GunshipFlightService.server.lua`, `MountedGunService.server.lua`, `VehicleKit.lua`, `VehicleSafety.lua`):** Player-piloted JGSDF Kestrel gunship (*Raijin*) with ESSS pods and M134 door guns alongside drivable HMV roof-mounted M2 heavy turrets.

| Raijin Gunship Door Gun (`TLN_KestrelG`) | HMV Mounted M2 Turret (Front) | Mounted Turret Gunner View |
| :---: | :---: | :---: |
| ![Raijin Gunship Door Gun](Tools/vehicles/preview/TLN_KestrelG_doorgun.jpg) | ![Mounted M2 Turret Front](Tools/vehicles/preview/TLN_Turret_front.jpg) | ![Mounted M2 Turret Gunner](Tools/vehicles/preview/TLN_Turret_gunner.jpg) |

---

## High-Poly Onmyodo Magic (20 Spells, Cinematics, Full VFX/SFX & Spell Skins)

Expanded to **20 high-poly spells** across Fire, Wood/Spirit, Earth, Water, Metal/Lightning, and Forbidden schools (`Kitsunebi`, `Onibi`, `Ibara`, `Kodama`, `Kekkai`, `Ishigaki`, `Iwanami`, `Kagutsuchi`, `Kiri`, `Hisame`, `Suikyo`, `Mizuchi`, `Yaiba`, `Inazuma`, `Kanashibari`, `Futsunushi`, `YomiBaku`, `Shikigami`, **`Amaterasu`**, **`Tsukuyomi`**) with **20 elemental & weapon combos** (including `Solar Eclipse` and `Divine Judgment`), dedicated per-spell VFX and layered spatial SFX (`SpellService.server.lua`, `SpellClient.client.lua`), Kegare cooldown haste, and a **live 3D animated spell demo & Spell Skin switcher** inside the Purify Shrine (`SpellDemoViewport.lua`, `ShrineMenu.client.lua`).

- **6 Gacha-Locked Strong & Forbidden Spells with Full Cinematic Cast Animations:** Unboxed exclusively in the **Onmyo Grimoire Case** (`Covert 5.5%`: `Mizuchi`, `Futsunushi`; `★ Mythic 0.5%`: `YomiBaku`, `Shikigami`, `Amaterasu`, `Tsukuyomi`). Each features levitation + R6/R15 arm-seal cast animations, rotating world-space magic circles, letterbox bars, Japanese calligraphy cut-ins, FOV pull/snap, atmospheric tint flashes, gravity-singularity pulls, 3-crow flocks, heaven-splitting solar pillars, and Blood-Moon time-stop domains. Duplicate pulls automatically grant **+1 Spell Level** (up to Lv 5) plus bonus Yen.

![Reworked Base Spells Showcase](Assets/Spells_HQ/preview/sheet_01_reworked_base_7.png)
![New Water and Metal Spells Showcase](Assets/Spells_HQ/preview/sheet_02_new_water_metal_8.png)
![New Forbidden Spells Showcase](Assets/Spells_HQ/preview/sheet_03_new_forbidden_2.png)

---

## High-Poly 3D Weapon Skins, Spell Skins & Reliquary Lootbox

- **14 Sculpted 3D Weapon Skins with Mythic/Covert FX (`CosmeticCatalog.lua`, `WeaponDisplayService.server.lua`, `WeaponJuice.client.lua`, `RemoteWeaponPose.client.lua`, `HitEffectClient.client.lua`):** High-poly PBR firearm models featuring server-replicated elemental held-weapon auras, custom colored tracers, harmonic shot SFX layers, elemental impact sparks, and skyward Mythic/Covert kill finisher pillars (`★ Amaterasu Sovereign`, `★ Futsunushi Astral`, `Kagutsuchi Dragon`, `Oni Shogun`, and Classified/Restricted effects).
- **19 Onmyo Spell VFX & SFX Skins (`CosmeticCatalog.lua`, `ArmoryUI.lua`, `ShrineMenu.client.lua`):** Transform both 3D spell colorways/particles/lighting and cast/impact audio (including `Obsidian Eclipse Sun`, `Astral Ivory Moon`, `★ Eclipse Supernova`, `★ Celestial Astral Blade`, `★ Amaterasu Nova`, `★ Astral Karasu`), previewable in live 3D inside the Armory and Purify Shrine.
- **3 CS2-Style Reliquary Cases with Separate Pity Tracks (`LootboxService.server.lua`, `LootboxCatalog.lua`, `LootboxUI.lua`):**
  - **Shimokawa Reliquary (`¥25,000`):** 14 Weapon Skins (`0.5%` ★ Mythic).
  - **Onmyo Grimoire Case (`¥50,000`):** Unified Spell Case — 19 Spell VFX/SFX Skins, 2 Covert Strong Spells (`Mizuchi`, `Futsunushi`), and 4 **`0.5%` ★ Mythic Forbidden Spells** (`YomiBaku`, `Shikigami`, `Amaterasu`, `Tsukuyomi`).
  - **Cursed Onmyo Case (`¥65,000`):** Elite Restricted+ Weapon Skins (`1.5%` ★ Mythic, zero Mil-Spec).
  - **Independent Weapon & Spell Pity:** Separate **20-open Covert+** pity and **60-open ★ Mythic Hard Pity** (with unowned-priority selection) for Weapons vs. Spells.
  - **Stackable Duplicates & Tradable Spell Scrolls (`CosmeticService.server.lua`, `ArmoryUI.lua`):** Duplicate skin pulls stack in your inventory (`×2`, `×3`, …) and duplicate Gacha Spells are stored as **Tradable Spell Scrolls**—choose to sell dupes for Yen, consume scrolls for `+1 Spell Level`, or trade them.
- **Sanctuary Player-to-Player Trading Post (`TradeService.server.lua`, `TradeUI.lua`, `LobbyHub.client.lua`):** Trade up to 6 Weapon Skins, Spell Skins, Gacha Spell Scrolls, and Yen (max cap raised to `¥9,999,999`) inside the Sanctuary Hub's `TRADE` tab with live invite notifications, dual-lock + 4-second anti-scam verification countdown (any edit resets locks), and atomic disconnect-safe DataStore commits.

![High-Poly Weapon Skins Showcase](Assets/WeaponSkins_HQ/preview/sheet_weapon_skins.png)

---

## Kegare Horror Enemies, 4 Specials & Dual Raid Bosses

- **10 Humanoid Anomalies (`EnemyCatalogBuilder.lua`, `ZombieRoundDirector.server.lua`):** Dressed with curated Roblox Avatar Catalog tattered Japanese outfits, UGC gear/hair, glowing horror faces, and 4 high-poly Blender PBR Kegare corruption modules (`KH_HeadIchor`, `KH_CrownGrowth`, `KH_BackSpines`, `KH_ClawArm`) plus *Yomigaeri* corpse reanimation.

![Kegare Horror Corruption Kit](Assets/KegareHorror_HQ/preview/sheet_kegare_kit.png)

- **4 Upgraded Special Anomalies (Ward & Lobby Firing Range):** Hybrid Roblox Avatar Catalog outfits + rigid R6 UGC accessories + Cycles-baked Blender PBR mutations for **`Anom_Brute`** (Oni horns, shoulder tumor, crusher claw, rusty chains), **`Anom_Screamer`** (Ghost White Kimono, porcelain Hannya mask, red crane obi, cursed ofuda), **`Anom_Crawler`** (legless hospital horror, exposed spine, twin bone scythe claws), and **`Anom_Gaki`** (bloated chartreuse bile sacs & acid mandible).
- **Dual R6 Raid Bosses (`BossService.server.lua`, `BossHud.client.lua`, `ParryServer.server.lua`):**
  1. **Kurogane no Oni — Cursed Shogun of Shimokawa (`Boss_KuroganeNoOni`, `1.70×`):** Awakened at the **Castle Courtyard Cursed Well** (or Extraction). High-poly O-Yoroi samurai armor, crimson-edged Odachi, tattered war cape & waist scabbard UGC; parryable Odachi Cleave, Kegare Ground Slam, Phase II retainers, and `Shogun Slayer` title.
  2. **Yomi no Daitengu — Storm Lord of Shimokawa (`Boss_YomiTengu`, `1.65×`):** Awakened at the **Kamikawa Sakura Park Storm Altar** (or Extraction). 21-stud obsidian crow wings with glowing cyan runes, crimson Daitengu mask, Vajra Storm Naginata, **Raijin Thunder Drums Halo** & Shimenawa Back Bow UGC; parryable **Storm Dash-Slash**, ranged **Call Lightning Barrage**, **Cursed Gale Shockwave**, Phase II tempest enrage, electric-cyan Boss HUD theme, and `Storm Breaker` title.

![Special Anomalies and Dual Raid Bosses Showcase](Assets/BossesSpecials_HQ/preview/sheet_bosses_specials.png)

---

## Repository Structure

| Path | Description |
|---|---|
| `src/lobby/` | Exported Luau scripts for the Sanctuary lobby place (*The Last Noobian*) |
| `src/ward/` | Exported Luau scripts for the Shimokawa Ward match place (*Shimokawa Ward*) |
| `The Last Noobian.rbxl` | Full Roblox Studio lobby place file (Git LFS) |
| `Shimokawa Ward.rbxl` | Full Roblox Studio match place file (Git LFS) |
| `Assets/` | Blender source models (`.blend`), Cycles-baked PBR exports (`.fbx`), preview sheets (`.png`), and asset ID manifests |
| `Tools/` | Utility and Blender kit scripts (`export_scripts.py`, `generate_ost.py`, `Tools/ward_kit/`, `Tools/vehicles/`) |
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
