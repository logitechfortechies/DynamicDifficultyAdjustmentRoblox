# The Last Noobian

Survival horror in the middle of a war, on Roblox. Two armies attack Sakura. Two nights later, the dead soldiers get up.

An **AI Director** watches every squad and changes the danger while they play.

**[Play on Roblox](https://www.roblox.com/games/1321710640)** | **[Watch the trailer](https://youtu.be/N7tmK4RSDHU)**

[![Watch the trailer](docs/media/trailer.jpg)](https://youtu.be/N7tmK4RSDHU)

The trailer was filmed in the game. It is also in this repository: [trailer.mp4](docs/media/trailer.mp4)

**On this page:** [AI Director](#ai-director) | [Story](#story) | [Modes](#modes) | [Spells](#spells) | [Vehicles](#vehicles) | [Combat](#combat) | [The Sanctuary](#the-sanctuary) | [Setup](#setup)

---

## AI Director

Most horror games send the same enemies to everybody. This one looks at how you are doing first.

![A horde reaches the player](docs/media/horde.jpg)

### What it reads and what it changes

| It reads, for every player | It changes |
|---|---|
| Damage taken, being knocked down, enemies close by | How many of the dead walk around, and how many come for you |
| Health and ammo | When a horde comes, and how big it is |
| How much you carry and could lose | How hard you get hit |
| How good you were in your last raids | Extra herbs or ammo when you are in trouble |
| Time left | Whether a medic or a soldier comes to help you |

### Fear in waves

\- **Build up:** the streets fill. If it stays quiet for too long, the Director sends a horde  
\- **Peak:** stress reaches 70 of 100. The fight plays out, nothing new is added  
\- **Relax:** half as many of the dead, and no hordes, for 30 to 60 seconds. Then it starts again

![A recorded raid: stress, phases and enemies](docs/media/director_raid.png)

Recorded in the game: 2 minutes 36 seconds of a test raid. A script played the character and healed it once, and the horde at 0:45 was started by hand. The phases are the Director's own.

![The part of the Director that decides](docs/media/director_code.png)

### It learns how good you are

Every player has a hidden skill rating, like in chess. Each raid is a match between you and the town. The Director aims for a level where you get out alive about 6 times out of 10.

```lua
local S = 0.5 * outcome + 0.2 * survival + 0.15 * (1 - hurt) + 0.15 * killRate
local E = 1 / (1 + 10 ^ ((D - pr.rating) / 400))
pr.rating = math.clamp(before + K * (S - E), R_MIN, R_MAX)
```

\- Half of all servers run without the Director. Both kinds send the same numbers to analytics, so they can be compared  
\- Code: `AIDirector`, `AdaptiveDifficulty` and `OverseerService` in `src/ward`

### It has a face

![Signal 121.5 on the main street](docs/media/signal_street.jpg)

\- **Signal 121.5** talks to you on the emergency channel, and he uses your name. He changes the weather, and he sends the dead after you when you stay in one place for too long  
\- **Oracle Kagura** answers on 88.8. Ask her, and she tells you how much time is left and where the nearest way home is  
\- Both are our own models, made in Blender

![Signal 121.5 and Oracle Kagura](docs/media/overseers.jpg)

---

## Story

\- **31 October:** the Union and the Dragon Nation land in the north of Sakura. The line breaks  
\- **1 November:** the first bite, in the town of Yomikawa  
\- **2 November, 23:41:** the dead reach the radio station. It is the first night  
\- **3 November, 05:00:** the last convoy leaves  
\- Since then, something speaks on 121.5. It knows names. Do not answer

![World map in the game](docs/media/world_map.jpg)

| Iron Pact | Pacific Coalition |
|---|---|
| The Union | Sakura Country |
| Dragon Nation | The Federation |
| Great Nation | Jade Island |

![Soldiers of the six nations](docs/media/six_armies.jpg)

| | |
|---|---|
| ![Lore book in the game](docs/media/lore_page.jpg) | ![Posters in the underground](docs/media/underground.jpg) |
| ![The dead walk through the town](docs/media/dead_night.jpg) | ![One of them on the crossing](docs/media/onryo.jpg) |

The rest is in the game, on paper, for those who look.

---

## Modes

![Where to?](docs/media/deploy.jpg)

### Battle for Yomikawa

Two armies and the dead between them. Players on both sides, AI soldiers fill the empty places.

| | |
|---|---|
| ![Attack on the main street](docs/media/war_street.jpg) | ![Holding the line](docs/media/war_line.jpg) |
| ![Choose your side](docs/media/choose_side.jpg) | ![Choose your class](docs/media/choose_class.jpg) |

Seven classes, with a limit for each side. The Heavy has a launcher with two shells, and a tank needs three hits. The Crewman calls trucks and tanks, and Command has rocket trucks and a gunship.

| | |
|---|---|
| ![Rocket trucks, ready to fire](docs/media/rocket_trucks.jpg) | ![The shells come down](docs/media/war_barrage.jpg) |
| ![The gunship arrives](docs/media/war_gunship.jpg) | ![An enemy marked with binoculars](docs/media/war_marked.jpg) |

\- Hold the binoculars on enemies for 3 seconds, and your side sees their outline through walls  
\- The more you mark at once, the shorter it lasts  
\- The nation classes you pick in the lobby carry the same gear on the Highway and in the Ward

### Yomikawa Ward

Story raids for 1 to 4 players. Loot, fight, finish the job, and get out before the time is up. What you carry is lost if you die.

### The Last Boat

The swarm is in the town. For one night the Pact and the Coalition stand on the same side. Up to 12 players and their soldiers hold four places, one after the other, until a boat comes.

| | |
|---|---|
| ![Both armies leave together](docs/media/boat_start.jpg) | ![Holding the hospital yard](docs/media/boat_hospital.jpg) |

![The last stand on the pier](docs/media/boat_pier.jpg)

\- Stay at the place and its bar fills. When too many of the dead get in, it slows down. When nobody is there, it stops  
\- Up to 50 of them at once. They climb walls and drop from roofs  
\- No aircraft: 121.5 took them all. The wrecks are still in the streets  
\- Command calls no fire tonight, but every soldier follows his orders  
\- The boat waits 45 seconds, and not one more

### Tokoyo Death Highway

For 1 to 4 players. Find the parts, build a Humvee, keep it running and look for the way out. 12 notes, 6 endings.

| | |
|---|---|
| ![Building the truck](docs/media/highway_build.jpg) | ![On the road](docs/media/highway.jpg) |

---

## Spells

30 spells in 6 elements, with 35 combos. Each one has its own model, card, sound and mark on the ground.

| | |
|---|---|
| ![Kagutsuchi](docs/media/spell_kagutsuchi.jpg) | ![Gashadokuro](docs/media/spell_gashadokuro.jpg) |
| ![Amaterasu](docs/media/spell_amaterasu.jpg) | ![Suzaku](docs/media/spell_suzaku.jpg) |

![The 30 spell cards](Assets/Shop/Spell_Cards/sheet_spell_cards.jpg)

---

## Vehicles

\- Tanks: Abrams, Leopard 2, T-80BVM, T-90, T-14 Armata  
\- Fighting vehicles: Bradley, LAV-25, AAV7, BMPT, BTR-80  
\- Rocket trucks: HIMARS, Grad  
\- Trucks: Humvee, Tigr  
\- Helicopters: Apache, Hind, Black Hawk, Hip  
\- Every seat has a job: driver, gunner, commander, pilot, door guns  
\- One model per vehicle, painted for six nations from a single data file

| | |
|---|---|
| ![T-14 in the main street](docs/media/ward_tanks.jpg) | ![Abrams and Apache at dawn](docs/media/tank_abrams.jpg) |
| ![Helicopter over the town](docs/media/ward_helicopter.jpg) | ![A tank brings down a building](docs/media/building.jpg) |

---

## Combat

\- 20 guns with real sights, reloads, recoil and attachments, plus blades and heavy tools  
\- Crouch, lie down, lean, vault, and quick melee  
\- Damage per body part, ragdolls, and buildings that come down  
\- AI soldiers take cover, heal, drive and follow orders

| | |
|---|---|
| ![Aiming down the sight](docs/media/sight.jpg) | ![Weapon wheel](docs/media/weapon_wheel.jpg) |

---

## The Sanctuary

The lobby: shops, armory, shrine, shooting range, combat simulation, and a hall where you can walk around every vehicle.

| | |
|---|---|
| ![Vehicle hall](docs/media/vehicle_hall.jpg) | ![Flight line](docs/media/flight_line.jpg) |
| ![Shooting range](docs/media/sanctuary_range.jpg) | ![The convoy leaves](docs/media/convoy.jpg) |

---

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
\- `docs/media`: screenshots and trailer

## Setup

\- Install [Git LFS](https://git-lfs.com/), clone, then run `git lfs pull`  
\- Open a `.rbxl` file in Roblox Studio  
\- After saving a place to file, refresh its scripts (Python 3.14+):

```bash
python Tools/export_scripts.py "The Last Noobian.rbxl" src/lobby
python Tools/export_scripts.py "Shimokawa Ward.rbxl" src/ward
python Tools/export_scripts.py "Tokyo Death Highway.rbxl" src/tokyo_death_highway
```
