# The Last Noobian – Final Year Project Report

> **Template note:** Copy the sections below into the University of Greenwich Final Year Project Word template so that cover-page styling, font, line spacing, and margins conform to module rules.

---

## Cover Page

| Field | Details |
| :--- | :--- |
| **University** | University of Greenwich |
| **Programme** | [TO FILL] |
| **Project Title** | *The Last Noobian*: Design and Evaluation of a Server-Authoritative, Multi-Place Co-operative Extraction Game on Roblox |
| **Student** | Alex [TO FILL: full name and student ID] |
| **Supervisor** | [TO FILL] |
| **Submission Date** | [TO FILL] |
| **Word Count** | ~4,470 words (body prose, Chapters 1–7, excluding tables, code listings, references, and appendices; ~5,640 words including tables and code) |

---

## Acknowledgements

I thank my supervisor, [TO FILL], for guidance on the scope and structure of this project. I also thank the friends who playtested early builds and gave candid feedback on combat feel and interface clarity, and the Roblox developer community whose technical documentation supported the engineering work described here.

---

## Statement on the Use of Generative AI

> *[TO CHECK: Confirm wording against your module's official Generative AI declaration policy before submission.]*

Parts of the development workflow for *The Last Noobian* were assisted by Claude Opus 5.5 (Anthropic), connected to Roblox Studio and Blender through Model Context Protocol (MCP) tooling. I used it as a partial coding and scripting aid for boilerplate Luau logic, Blender Python (`bpy`) mesh-builder scripts, and debugging support. The game concept, Japanese folklore horror setting, system architecture, server security rules, *Resident Evil*-inspired interface direction, and priorities were my own, and I reviewed, playtested, and accepted or rejected every change in Studio. This declaration is included in line with University of Greenwich guidance on transparent reporting of generative AI use.

---

## Table of Contents

*(Generate automatically in Microsoft Word from the headings below.)*

1. Introduction
2. Literature Review
3. Technology and Tools
4. Software Product Requirements
5. Review of Software Development Methodologies
6. Design and Implementation
7. Conclusions
- References
- Project Proposal
- Appendix 1 – Planned Usability Evaluation and Analytics Protocol
- Appendix 2 – Development Log Index

---

## 1. Introduction

### 1.1 Background and Motivation

*The Last Noobian* is a co-operative, player-versus-environment (PvE) extraction survival-horror game built for Roblox in Luau. Players are survivors operating around Shimokawa Ward, a Japanese urban district sealed by the Japan Ground Self-Defense Force (JGSDF) after a black corruption called *Kegare* began raising the dead. Each run follows a clear risk-and-reward cycle: players prepare in a hilltop shrine called the Sanctuary, ride an army convoy into the sealed ward, search buildings, and fight hostile "anomalies" alongside allied soldiers using guns, melee combat, and *Onmyōdō* magic. To keep what they scavenge, they must reach an extraction point before a 20-minute raid timer expires; dying in the field forfeits everything carried. Visually and ergonomically, the game takes inspiration from *Resident Evil*.

The motivation is practical as well as creative. Roblox reports roughly 132 million daily active users (Roblox, 2026b), and since June 2026 its Home page recommendations rank games primarily on retention measured over 28 days (Roblox, 2026a; 2026b). Extraction titles such as *Delta Force*'s Operations mode and *HUSH [Zombie Extraction]* retain players across sessions because every raid carries real stakes and feeds into a persistent stash.

On Roblox, however, a clear gap remains. Most horror and zombie games on the platform rely on wave defence with minimal death penalties, uneven menus, and simple enemy chase logic. Few combine extraction stakes, coordinated in-game AI command and director systems (hostile state machines, adaptive difficulty pacing, and allied squad behaviour), and a consistent interface on a server-authoritative architecture that stays responsive with 12 players and dozens of active NPCs.

### 1.2 Project Aim and Objectives

The aim of this project is to design, implement, and critically evaluate a server-authoritative, multi-place co-operative extraction game on Roblox. Seven objectives were set to deliver that aim:

1. Build a two-place architecture (lobby and match places sharing one codebase), joined by squad teleports into public, drop-in 12-player match servers.
2. Enforce server authority over combat, looting, spells, trading, and inventory, backed by session-locked saves that survive teleports cleanly.
3. Implement in-game AI systems covering finite-state machine (FSM) enemy anomalies, allied JGSDF soldiers with sensory perception and squad radio commands, and an adaptive "Ward Pressure" director scaled to survivor survival time.
4. Create one *Resident Evil*-inspired UI design system and apply it across menus and HUD overlays.
5. Add retention and onboarding features: ranks, daily contracts, a 20-minute raid clock, visible value at risk, a guided first session, and a 10-step onboarding analytics funnel.
6. Meet a performance budget of 60 frames per second (fps) on the development PC with 40 or more NPCs, keeping server frame work under 8 ms.
7. Evaluate the product on performance, reliability, usability, and onboarding telemetry, documenting remaining limitations honestly.

### 1.3 Project Plan and Evolution

The project began in September 2026 as a first-person, wave-based zombie survival tower-defence prototype, which was the scope of my original proposal. A codebase audit that month uncovered duplicated systems and client-trusted inventory calls, prompting a full clean-up. In October, after playtesting the build alongside popular Roblox zombie titles, I re-scoped the game as a third-person, *Resident Evil*-inspired extraction title with stronger medium-term retention hooks. Core production ran in short daily iterations across November 2026 (Chapter 5), with live publishing, multi-player testing, usability evaluation, and report completion scheduled through December. Figure 1.1 shows the timeline and Table 1.1 summarises key milestones.

> **[Insert Figure 1.1 here — Project Gantt chart, Sep to Dec 2026]**
> *Figure 1.1: Project schedule from the development log, showing completed work through November and planned December publishing and testing.*

**Table 1.1: Main milestones (newest first, from the development log)**

| Date (2026) | Milestone |
| :--- | :--- |
| 28 Nov | `HudLayout` system, guided first session, onboarding funnel, performance pass |
| 27 Nov | Three squad classes with rank-gated specialisations |
| 23 Nov | Ranks, daily contracts, post-raid report, destructible ward buildings |
| 21 Nov | Operations Hub full-screen menu in the Sanctuary |
| 16–18 Nov | High-poly weapons (2K PBR), *Onmyōdō* magic (8 spells, 10 combos), JGSDF allies, performance check |
| 11–12 Nov | Public 12-player match servers, melee overhaul, Chapter 1 campaign (*Last Light*) |
| 5–9 Nov | Lobby/match split into two places, Blender-to-Open Cloud pipeline, ward rebuilt at 1.5× scale |
| Oct | Re-scope to *Resident Evil*-style extraction game |
| Sep | Code audit and clean-up; initial project proposal |

### 1.4 Project Outcomes

The primary outcome is a working two-place Roblox experience. The Sanctuary (lobby place) houses traders, a persistent stash, a shrine for purifying *Kegare* and upgrading spells, a JGSDF Armourer, a 30-second shooting range drill, a sparring ring, and the convoy deployment road. Shimokawa Ward (match place) is a dense district of enterable and partially destructible buildings populated by 13 allied JGSDF soldiers, roaming anomalies, a campaign boss (*The Oni of Shimokawa-jō*), two extraction points (EVAC LZ and the army convoy), tactical air support, and the *Last Light* story mission. Supporting deliverables include a shared UI kit (`MenuKit`, `KeyCapUI`, and `HudLayout`), a scripted Blender-to-Open Cloud asset pipeline, a 10-step onboarding funnel in Roblox `AnalyticsService`, and 14 dated development logs (the 13 primary production records are indexed in Appendix 2).

### 1.5 Summary of Evaluation

All core systems run without script errors in solo Studio testing. Following the 28 November optimisation pass, Shimokawa Ward holds 59–60 fps (the Studio frame cap) with 16 to 40 NPCs, and server heartbeat simulation averages roughly 0.3 ms. The main weakness is empirical coverage rather than missing features: live multiplayer teleport tests, formal usability evaluation, and real funnel data require publishing both places, and phones are not yet supported. Sections 6.4 and 7.3 discuss these gaps.

---

## 2. Literature Review

This chapter reviews six areas shaping *The Last Noobian*: Roblox discovery signals, extraction conventions, game design frameworks, in-game AI and tactical command systems, authoritative networking, and interface usability.

### 2.1 Roblox as a Platform for User-Generated Games

Roblox combines an integrated engine (Roblox Studio), the Luau scripting language, managed server hosting, matchmaking, and distribution to roughly 132 million daily active users (Roblox, 2026b). Visibility depends largely on the Home page's "Recommended for You" pipeline, which separates candidate retrieval from ranking (Roblox, 2026a). Roblox publishes its key ranking signals in order of priority. The primary signals are play-through rate, first-play bounce (under 60 seconds and between 61 and 180 seconds), returning play days across Day 1, Days 2–7, and Days 8–28, and daily playtime capped at 60 minutes. Secondary signals include co-play days with friends, qualified sessions, and spending (Roblox, 2026a). Only Home-originated visits feed into ranking, and a custom thumbnail is required to receive Home impressions.

In June 2026, Roblox shifted from a 7-day to a 28-day retention window after concluding that shorter horizons favoured attention-grabbing thumbnails over lasting player value (Roblox, 2026b). For this project, that makes the opening three minutes and the long-term return loop core design requirements rather than late polish.

### 2.2 Extraction Game Loops

Extraction games drop players into a hostile map to gather loot that only becomes permanently theirs if they exit alive. *Delta Force*'s Operations mode illustrates the standard three-phase cycle: pre-raid preparation, the live raid, and post-raid aftermath (BlueStacks, n.d.). Extracted gear enters an out-of-raid stash, whereas death forfeits everything except a small secure container (Epic Games Store, n.d.). On Roblox, *HUSH [Zombie Extraction]* translates this structure into co-op PvE for squads of up to four players looting a quarantined town against a 20-minute timer with conditional exits and the same secure-container rule (All Things How, 2026).

Tension comes from trading greed against safety through visible stakes, a hard clock, contested exits, and a post-raid debrief. *The Last Noobian* adopts those conventions while differentiating itself from military extraction games through Japanese folklore horror, *Onmyōdō* spell combos, and allied NPC soldiers.

### 2.3 Game Design Frameworks: MDA and Flow

The Mechanics–Dynamics–Aesthetics (MDA) framework separates formal game rules (*mechanics*), emergent runtime behaviour (*dynamics*), and emotional response (*aesthetics*) (Hunicke, LeBlanc and Zubek, 2004). Here, carried yen at risk, a 20-minute clock, and gunfire noise pulling nearby hordes (*mechanics*) are designed to produce cautious scavenging and tense extract-or-push choices (*dynamics*), targeting an aesthetic of survival-horror dread and squad fellowship.

Csikszentmihalyi's (1990) concept of *flow* adds that engagement peaks when challenge matches skill. Two systems apply flow theory directly: guided rookie "Field Orders" for a player's opening raids, and dynamic enemy pressure that scales with survivor survival time.

### 2.4 In-Game Artificial Intelligence, Pacing Directors, and Squad Commands

Millington and Funge (2009) organise practical game AI around steering and movement, individual decision-making (commonly finite-state machines), and tactical group behaviour. Hostile anomalies in *The Last Noobian* run on an explicit FSM moving across states including `chase`, `grab`, `staggered`, `ragdoll`, `held`, `pinned`, and `lured`, each with distinct animation and combat rules, while gunfire noise acts as a shared sensory trigger redirecting nearby enemies.

Good horror pacing also needs supervisory control. Booth (2009) showed with Valve's AI Director in *Left 4 Dead* that managing spawn intensity, respite gaps, and threat escalation dynamically creates stronger tension than static waves. Hunicke (2005) similarly argues for dynamic difficulty adjustment (DDA) to keep mixed-skill players within an engaging challenge band.

Adapting an AI Director to drop-in 12-player public servers creates a specific constraint: scaling threat to server uptime would punish fresh squads joining an older server. Instead, the server tracks a **Ward Pressure** level from 1 to 8 computed from the average survival duration of currently deployed players, stepping up every four minutes and resetting individually on death. This director commands horde sizes, enemy health scaling, and spawn tempo dynamically.

Friendly units use a lightweight perception and squad-command model following Millington and Funge (2009). Thirteen allied JGSDF soldiers scan threats across a 150° sight cone and a 22-stud hearing radius, remain leashed to their defensive posts to hold key junctions, and issue contextual squad radio callouts during combat. Combined with player-triggered tactical commands (calling in *Raijin 1-1* air support and requesting EVAC extraction), these AI command systems turn Shimokawa Ward into an active, reactive quarantine zone.

### 2.5 Client–Server Networking and Persistence

Multiplayer games cannot trust client code because players can inspect or alter local memory. Bernier (2001) defines the server-authoritative model: clients send action requests, and the server validates legality and owns authoritative state. On Roblox, client intent travels over `RemoteEvent` and `RemoteFunction` endpoints. *The Last Noobian* checks every incoming call server-side for payload type, cooldowns, rate limits, physical range to interactables, and player eligibility.

Teleports between places add a concurrency risk: a receiving server can read a player's `DataStore` before the departing server finishes saving, risking item duplication or loss. Using atomic `UpdateAsync` callbacks with session locks ensures only one server owns write access to a player's profile at a time.

### 2.6 User Interface Consistency and Onboarding Analytics

Nielsen's (1994) heuristics of *consistency and standards* and *aesthetic and minimalist design* directly motivate building one unified UI kit across every menu and keeping contextual cards hidden until needed. Brooke's (1996) System Usability Scale (SUS) provides a validated 10-item measure well suited to small desktop tests (~10 participants), while Roblox's `AnalyticsService` logs step-by-step onboarding funnels directly, linking UX changes back to the 60-second and 180-second bounce signals in Section 2.1.

### 2.7 Identified Gap

Taken together, the reviewed work highlights three conclusions: Roblox rewards 28-day retention and low early bounce; extraction loops create strong return motivation; and authoritative networking, adaptive in-game AI, and consistent UI design are needed to sustain that loop. No Roblox horror title examined here combines Japanese folklore extraction stakes, coordinated enemy and ally AI command systems, a unified *Resident Evil*-style interface kit, and session-locked multi-place persistence.

---

## 3. Technology and Tools

### 3.1 Roblox Studio and Luau

Roblox Studio was chosen over Unity and Unreal Engine for practical engineering reasons. Building a 12-player online extraction game in Unity or Unreal would require hosting dedicated servers, implementing custom matchmaking, and acquiring players independently. Roblox provides authoritative hosting, matchmaking, persistence, and an existing PvE zombie audience out of the box.

All gameplay code is written in Luau and split cleanly across runtime boundaries: server scripts (`ServerScriptService`) own authoritative state, AI controllers, damage, loot, saves, and validation; client scripts (`StarterPlayerScripts`) render the UI and forward input; and shared ModuleScripts (`ReplicatedStorage`) hold common registries (`ItemRegistry`, `SpellData`, `SellPrices`, `PlaceConfig`, and the UI kit).

### 3.2 Core Roblox Platform Services

The game relies on a compact set of native Roblox services (Table 3.1).

**Table 3.1: Native Roblox services used in the project**

| Service | Role in *The Last Noobian* |
| :--- | :--- |
| `DataStoreService` | Session-locked saves: inventory and stash (`TLN_PlayerData_v1`), yen, ranks, contracts, and spells (`TLN_Progress_v1`), settings (`TLN_Settings_v1`), cosmetics (`TLN_Cosmetics_v1`) |
| `TeleportService` | Squad transfers between the Sanctuary and Shimokawa Ward carrying verified join metadata |
| `AnalyticsService` | 10-step onboarding funnel and post-raid outcome telemetry |
| `RemoteEvent` / `RemoteFunction` | Client requests, each checked server-side for type, state, distance, and rate limits |
| `TweenService` and `UIScale` | Subtle UI animation and proportional scaling from a 1080p design baseline |
| `StreamingEnabled` | Spatial streaming across Shimokawa Ward (~26,000 workspace instances) to control client memory |

### 3.3 Blender and the Open Cloud Asset Pipeline

All newly authored 3D assets (weapons, props, Sanctuary architecture, modular ward buildings, allied soldier gear, and spell meshes) are built in Blender 5.3 rather than constructed inside Studio. Each asset is generated by a Python (`bpy`) script so proportions, bevels, and UVs remain reproducible. One Blender unit equals one Roblox stud, assets face `-Y` in Blender (`-Z` in Roblox), pivots sit at ground centre, and complex meshes chunk automatically below 18,000 triangles. Architectural modules share roughly 13 tiling PBR material sets, small props use baked 1024-pixel atlases with ambient occlusion and edge wear, and the seven rebuilt firearms use 2K PBR textures. Scripts export FBX models with JSON manifests, upload them through the Roblox Open Cloud Assets API (`POST /assets/v1/assets`), and compile the returned asset IDs into Luau registries, replacing most placeholder third-party models.

### 3.4 Engineering and Testing Tooling

Three tools supported solo work across two places. First, because Studio lacks built-in live script sharing between separate places, I built `DevSync`, a small DataStore utility that copies shared scripts between the Sanctuary and Shimokawa Ward. Second, a Studio-only QA kit (`_TestKit` and `_Probe`) spawns enemy hordes, grants gear or spells, and inspects live client and server telemetry during playtests. Third, as noted in the front-matter declaration, Claude Opus 5.5 was used selectively over MCP links to assist with routine Luau and Blender `bpy` scripts, with all outputs tested in Studio. Cloud place version history provided rollback protection during November; moving to Rojo and Git is planned next (Section 7.3).

---

## 4. Software Product Requirements

### 4.1 Comparative Review of Similar Products

Requirements were derived from playtests and a comparison of four reference titles: *HUSH [Zombie Extraction]* and *Delta Force* Operations for extraction conventions, and *Guts & Blackpowder* and *Those Who Remain* for co-op Roblox zombie expectations (Table 4.1).

**Table 4.1: Comparison of similar products against *The Last Noobian***

| Product | Platform | Core Loop | Death Penalty | Features Adapted |
| :--- | :--- | :--- | :--- | :--- |
| *HUSH [Zombie Extraction]* | Roblox | Co-op PvE raid (up to 4), 20-minute timer, conditional exits | All loot lost except secure container | Raid clock, noise drawing enemies |
| *Delta Force* (Operations) | PC, console, mobile | Prepare, raid, extract | Carried gear lost except safe box | Visible value at stake, post-raid report |
| *Guts & Blackpowder* | Roblox | Co-op wave survival | Respawn between waves | Drop-in public servers, team roles |
| *Those Who Remain* | Roblox | Co-op wave survival shooter | Respawn between waves | Weapon progression across matches |
| ***The Last Noobian*** | **Roblox** | **Co-op PvE raid in 12-player public servers, squads of up to 4 via convoy, 20-minute clock** | **Carried loot lost; Sanctuary stash safe** | **Combines extraction stakes, 12-player scale, *Onmyōdō* magic, allied NPC AI, and an RE-style UI** |

Bridging *HUSH*'s small private squads and *Guts & Blackpowder*'s lively public servers, *The Last Noobian* deploys squads of up to four together via convoy into shared 12-player public servers.

### 4.2 User Stories, Requirements, and Use Case Diagram

Six core user stories guided implementation:
- As a new player, I want to enter live gameplay quickly with clear initial goals so I do not quit confused.
- As a survivor, I want to deploy with friends in one convoy so our squad lands together.
- As a survivor, I want to see the nearest extraction point and carried yen value so I can decide whether to push on or leave.
- As a survivor, I want to revive downed teammates so squad co-operation matters.
- As a survivor, I want to stash loot, choose a class, and upgrade weapons and spells between raids so every run advances progression.
- As the place owner, I want QA test commands and an onboarding funnel so I can reproduce bugs and spot drop-off.

These translate into functional requirements covering convoy and Ops Hub deployment; container and safe looting; firearms, melee (combos, parries, shoves, finishers), and *Onmyōdō* spell combat; downed revives; calling and holding extractions with optional air support; trading, stashing, and upgrades; class selection and daily contracts; and a post-raid report.

Non-functional requirements establish verifiable targets: 60 fps on the development PC with 40+ NPCs and server work under 8 ms; server-side validation on every remote call; zero item loss or duplication across teleports; one UI kit across all screens; 12 players per ward server; and responsive scaling between 0.6× and 1.3× of a 1080p layout. Figure 4.1 shows the system boundary and actors.

> **[Insert Figure 4.1 here — Use case diagram]**
> *Figure 4.1: Use case diagram separating Survivor actions across both places from creator QA and analytics tools.*

### 4.3 Use Case Specification

Table 4.2 specifies the primary end-to-end raid flow.

**Table 4.2: Use case specification (Deploy, Raid, and Extract)**

| Item | Description |
| :--- | :--- |
| **Actor** | Survivor (solo or squad of up to 4) |
| **Precondition** | In the Sanctuary, alive, not already queued |
| **Main flow** | 1. Survivor steps into the convoy box or presses `DEPLOY`.<br>2. Countdown completes (8 s for all-rookie squads, 15 s standard, 5 s when full) and the squad boards.<br>3. Server teleports the squad to a ward server with space and signed join data.<br>4. Survivor loots, completes objectives, and fights anomalies.<br>5. Survivor holds `[E]` at an extraction point and holds out until evac arrives.<br>6. Server commits saves under session lock and returns the survivor to the Sanctuary with a raid report. |
| **Alternative flows** | Stepping out cancels the queue. Failed teleports reset cleanly in the Sanctuary. Teammates can revive downed survivors. On death, carried items drop and `[L]` returns the survivor to the Sanctuary with their stash intact. |
| **Postcondition** | DataStores saved; XP, rank, and contracts updated; raid report shown once. |

### 4.4 Logical Data Model (Entity Relationship Diagram)

Because Roblox DataStores are key–value stores rather than SQL tables, Figure 4.2 shows the logical entities. Each Roblox account maps 1:1 to four saved documents (`PLAYER DATA`, `PROGRESS`, `SETTINGS`, and `COSMETICS`), while saved IDs point into read-only reference modules (`ItemRegistry`, `SpellData`, `Progression`, and `RoleData`) so balance changes propagate without database migrations.

> **[Insert Figure 4.2 here — Logical Entity Relationship Diagram]**
> *Figure 4.2: Logical data model mapping per-player DataStore documents to read-only Luau reference modules.*

### 4.5 Sitemap

Figure 4.3 outlines screen navigation across both places. Returning players move through the Sanctuary hub (Ops Hub, stash, Market, Weapons HQ, class select, settings, and raid report) before boarding the convoy. First-time players bypass idle lobby wandering: pressing `PLAY` on their first night places them straight into the convoy box on an 8-second timer.

> **[Insert Figure 4.3 here — Application sitemap]**
> *Figure 4.3: Sitemap illustrating screens in both places, the first-night shortcut, and the cyclical raid loop.*

---

## 5. Review of Software Development Methodologies

Four development methodologies were evaluated before selecting the workflow for *The Last Noobian*.

### 5.1 Waterfall

Waterfall runs requirements, design, implementation, testing, and maintenance strictly in sequence (Royce, 1970). Its strength is predictable upfront documentation, but locking requirements before testing makes late changes expensive (Sommerville, 2016). Because combat feel, AI pacing, and horror atmosphere can only be judged interactively, Waterfall was a poor fit; adhering to the September proposal would have locked in a weaker wave-defence game.

### 5.2 Spiral Model

Boehm's (1988) Spiral model cycles through setting objectives, analysing risk, building an increment, and planning the next pass. Its risk focus suits complex 3D systems, yet formal risk analysis on every cycle adds unnecessary paperwork for a solo student project.

### 5.3 Rapid Application Development (Prototyping)

RAD builds working prototypes quickly using reusable components and short feedback loops (Martin, 1991). Although effective for testing early game ideas, undisciplined prototyping allows throwaway scripts to harden into messy production code. That occurred in this project's initial prototype and had to be corrected during the September 2026 audit.

### 5.4 Agile (Scrum and Kanban)

The Agile Manifesto values working software and responding to change over rigid plans (Beck et al., 2001). Scrum structures iterations with team ceremonies (Schwaber and Sutherland, 2020), while Kanban manages continuous delivery through a prioritised backlog. Agile fits iterative playtesting well, though solo work can suffer from thin documentation or scope creep without discipline.

### 5.5 Selected Methodology and Justification

I adopted a Kanban-style Agile process run in short, mostly single-day iterations, combined with practical risk checks from the Spiral model. Each day followed four steps: pull the highest-priority item from a maintained backlog ("later" lists tracked inside development notes), build it in Studio or Blender, playtest it with `_TestKit`, and record the result in a dated log.

Three factors justified this choice: requirements shifted significantly after October playtests and platform research; game feel (melee timing, weapon recoil, AI pressure) required rapid build-and-play feedback; and as a single developer, Kanban avoided the team-sync overhead of Scrum ceremonies. To counter Agile's weaknesses, I maintained dated sprint logs (Appendix 2), wrote plans ahead of major architectural splits, and applied Spiral-style safeguards such as place backups before the 1.5× ward rescale and performance benchmarks after big content drops.

---

## 6. Design and Implementation

### 6.1 System Analysis and Architecture

Four design principles shaped the build: never trust client input; decouple lobby and match servers so each can grow independently; use one visual kit everywhere; and optimise the opening three minutes of a new player's session for retention.

#### Two-Place Authoritative Architecture

Both places share one codebase (Figure 6.1). At server startup, `PlaceConfig` inspects `game.PlaceId` and runs only the modules applicable to that place (`QueueService` and trading in the Sanctuary; enemy AI, loot, extraction, and air support in Shimokawa Ward). Shared services (session-locked saving, remote validation, and `OnboardingFunnel`) operate in both places. When a squad deploys, `Travel` locates a public ward server with space for up to 12 players and validates arriving join payloads against their origin place.

> **[Insert Figure 6.1 here — System architecture diagram]**
> *Figure 6.1: Multi-place client–server architecture showing the server validation boundary across both places.*

#### Detailed Design of Key Subsystems

- **In-game AI Director and allied squad commands:** The match server computes a `WardPressure` level (1 to 8) from the average continuous survival time of currently deployed players, stepping up every four minutes and resetting individually on death. This director commands horde spawn budgets, anomaly health scaling, and pacing. Alongside enemy FSMs, 13 allied JGSDF soldiers run a perception and radio-command loop using a 150° sight cone, 22-stud hearing radius, defensive post leashing, and contextual squad radio callouts. Players also interact with tactical support commands directly by calling *Raijin 1-1* air strikes and EVAC extractions.
- **Convoy deployment queue:** Boarding runs a 15-second timer, cut to 5 seconds when four players fill the squad, or 8 seconds if every queued member has zero recorded raids.
- **Session-locked saving:** Profiles autosave every 60 seconds and flush before teleporting. Incoming servers wait up to 30 seconds for the departing server to release its `UpdateAsync` lock, and abandoned locks expire automatically after 240 seconds.

#### GUI Design System and `HudLayout`

Every screen uses one *Resident Evil*-inspired visual kit (`MenuKit` and `KeyCapUI`): bone-white text on near-black square panels with thin grey outlines, one amber primary call to action per screen, and crimson reserved for urgent danger. Headings use *Oswald*, body text uses *Gotham*, and control prompts appear as dark key caps. To stop manually positioned frames overlapping, `HudLayout` enforces fixed screen zones (Table 6.1), leaving the top-left free for Roblox's built-in menu and chat.

**Table 6.1: Fixed HUD zones enforced by `HudLayout`**

| Zone | Assigned Interface Cards |
| :--- | :--- |
| Right column | Operations mini-hub (Sanctuary) or extraction status, value at risk, air support, Field Orders, and contracts (Ward) |
| Bottom-left | Collapsible context-sensitive controls list and rank bar |
| Top-centre | Noise meter and 20-minute raid clock |
| Bottom-centre | *Onmyōdō* spell slots and *Kegare* meter |
| Bottom-right | Active weapon ring and ammunition readout |
| Top-left | Reserved clear for Roblox's native menu and chat |

### 6.2 Core Features and Interface Walkthrough

Figures 6.2 to 6.6 walk through the implemented player flow.

> **[Insert Figure 6.2 here — Title screen]**
> *Figure 6.2: Title screen with drifting Sanctuary camera shots, numbered menu, and key-cap hints.*

The **Title Screen** (Figure 6.2) opens on a letterboxed camera drifting across the Sanctuary, labelling `PLAY` as *"Your first night"* for accounts with zero raids.

> **[Insert Figure 6.3 here — First-night convoy screen]**
> *Figure 6.3: First-night flow placing new players straight into the departing convoy box on an 8-second timer.*

On a **first night** (Figure 6.3), `PLAY` moves the player directly into the convoy boarding box so they reach Shimokawa Ward within about a minute unless they choose to step out and explore.

> **[Insert Figure 6.4 here — Sanctuary HUD before and after]**
> *Figure 6.4: Sanctuary HUD before (first image) and after (second image) the 28 November `HudLayout` refactor.*

Figure 6.4 shows the 28 November layout clean-up. Duplicate FPS counters, overlapping frames, an oversized controls panel, and piled-up NPC tags were replaced by clean right and bottom-left columns, with `NameplateDirector` capping visible NPC tags to at most two.

> **[Insert Figure 6.5 here — Sanctuary Operations Hub (`PLAY` tab)]**
> *Figure 6.5: Operations Hub showing squad status, raid brief, value at stake, daily contracts, and `DEPLOY`.*

The **Operations Hub** (Figure 6.5) unifies PLAY, CHARACTER, ARMORY, SHOP, TRADERS, TASKS, SANCTUARY, and SETTINGS tabs in one Sanctuary menu.

> **[Insert Figure 6.6 here — Shimokawa Ward in-raid HUD]**
> *Figure 6.6: Shimokawa Ward HUD showing extraction distance and carried yen at risk, air support, Field Orders, noise/raid clock, controls, and spells.*

Inside **Shimokawa Ward** (Figure 6.6), the right column surfaces exit distance (`EVAC LZ`), exact yen value lost on death, *Raijin 1-1* air support status, rookie Field Orders, and daily contracts, balanced by the noise meter and raid clock above and the spell bar below.

### 6.3 Key Implementation Details

The six listings below highlight core engineering patterns across layout safety, server authority, onboarding, economy integrity, and frame-time optimisation.

**Code 6.1: Layout-driven HUD card builder (`HudLayout`)**
```lua
function H.card(parent, order, h, name)
	local f = Instance.new("Frame")
	f.Name = name or "Card"
	f.LayoutOrder = order or 0
	f.BackgroundColor3 = C.PANEL
	f.BackgroundTransparency = H.PANEL_T
	if h then
		f.Size = UDim2.fromOffset(H.WIDTH, h)
	else
		f.Size = UDim2.fromOffset(H.WIDTH, 0)
		f.AutomaticSize = Enum.AutomaticSize.Y
	end
	-- Thin hairline outline (UIStroke) and padding follow
```
Each column owns a `UIListLayout` so cards reflow instead of colliding, while a 10 Hz check hides the canvas when menus open.

**Code 6.2: Server validation and rate limiting on deploy requests (`QueueService`)**
```lua
hubDeploy.OnServerEvent:Connect(function(player, mode)
	if type(mode) ~= "string" then return end
	if os.clock() - (lastDeploy[player] or 0) < 2 then return end
	lastDeploy[player] = os.clock()
	if player:GetAttribute("Mode") ~= "Lobby"
		or player:GetAttribute("Boarded")
		or player:GetAttribute("QueuePad") then
		return
	end
```
The server validates argument types, enforces a 2-second rate limit, and checks lobby state before queuing the character.

**Code 6.3: Shortened convoy timer for all-rookie squads (`QueueService`)**
```lua
local countdown = pad.def.countdown or 15
local allNew = true
for _, p in ipairs(pad.members) do
	if tonumber(p:GetAttribute("Stat_Raids")) ~= 0 then
		allNew = false
		break
	end
end
if allNew then
	countdown = math.min(countdown, ROOKIE_COUNTDOWN)
end
```
Checking `Stat_Raids` across all queued players gives rookie squads an 8-second launch without rushing mixed veteran squads.

**Code 6.4: Deduplicated, server-validated onboarding funnel (`OnboardingFunnel`)**
```lua
local function log(p, step)
	local t = logged[p]
	if not t then
		t = {}
		logged[p] = t
	end
	if t[step] then return end
	t[step] = true
	pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(p, step, STEPS[step])
	end)
end

remote.OnServerEvent:Connect(function(p, step)
	if IS_MATCH or type(step) ~= "number" or not CLIENT_STEPS[step] then return end
	task.spawn(function()
		if statsReady(p, 30) and stat(p, "Raids") == 0 then
			log(p, step)
		end
	end)
end)
```
Only steps 2 and 3 (title dismissed and `PLAY` clicked) may arrive from the client, gated on lobby context and verified zero-raid profiles; all raid milestones log purely server-side.

**Code 6.5: Single-source-of-truth value at risk (`ExtractionHud`)**
```lua
local function atRisk()
	local v = 0
	for i = 1, (_G.INVENTORY_SLOTS or 30) do
		local it = (_G.INVENTORY or {})[i]
		if type(it) == "table" and it.id then
			local ok, u = pcall(SellPrices.unit, it.id)
			if ok and tonumber(u) then
				v += u * (tonumber(it.quantity) or 1)
			end
		end
	end
	return v
end
```
Reusing `SellPrices` guarantees the carried value displayed during a raid matches Sanctuary vendor payouts exactly.

**Code 6.6: Throttled spell HUD updates with stat caching (`SpellClient`)**
```lua
RunService.RenderStepped:Connect(function(dt)
	hudAcc += dt
	if hudAcc < HUD_STEP then return end -- HUD_STEP = 1/30 s
	hudAcc = 0
	-- ...
	local st = cachedStats(id, math.max(1, lv)) -- previously cloned a table per card every frame
```
Throttling refreshes to 30 Hz and caching derived stats per spell level removed a per-frame allocation spike found during late-November profiling.

### 6.4 Critical Evaluation of the Product

Table 6.2 records benchmark measurements taken in Roblox Studio on the development PC (60 fps Studio cap).

**Table 6.2: Studio performance benchmarks on the development PC (60 fps cap)**

| Scenario | Client | Server | Network |
| :--- | :--- | :--- | :--- |
| Ward: 40 anomalies + 9 allies (18 Nov) | 59 fps (slowest frame: 22 ms) | 4.3 ms / frame | – |
| Ward: 29 anomalies, 4 spells + ultimate (18 Nov) | 59 fps (slowest frame: 29 ms) | 4.3 ms / frame | ~28 KB/s per player |
| Ward: horde of 16, before 28 Nov pass | 47–48 fps (slowest frame: ~31 ms) | – | – |
| Same scene, after 28 Nov pass | 59.5 fps (slowest frame: 25–28 ms) | 0.3 ms heartbeat work | – |

#### Strengths

The build meets its core technical goals. Both places run from one server-authoritative codebase, session locks guard cross-place inventory persistence, and the AI Director plus JGSDF squad systems stay comfortably within budget on development hardware (59–60 fps with up to 40 active anomalies and 0.3–4.3 ms server work). Visually, `HudLayout` and the custom Blender pipeline bring strong cohesion across menus and environments, and the guided first night gets newcomers into live play within a minute.

#### Weaknesses and Limitations

Several honest limitations remain:
- All benchmarks come from solo Studio tests on one fast PC under a 60 fps ceiling, leaving low-end laptop performance untested.
- Cross-place squad teleports, concurrent lock handoffs, revives, and 12-player server loads can only be verified in the live published game and have not been tested at scale yet.
- Mobile and tablet controls are not implemented; exposing the game to phone users before adding touch support would hurt early bounce signals.
- The Operations Hub still looks visually close to *HUSH* and needs restyling to match `MenuKit`.
- Formal usability testing (Appendix 1) and live onboarding funnel data have not yet been collected.

---

## 7. Conclusions

### 7.1 Lessons Learned

Building *The Last Noobian* from an early prototype into a two-place extraction game highlighted practical lessons across engineering, design, and process.

Technically, the September audit demonstrated why server authority must be enforced from the outset; retrofitting validation onto a client-trusted inventory took far longer than writing strict server checks upfront, and even onboarding analytics required server gating. Splitting lobby and match places also showed that cross-place saves require real concurrency control (`UpdateAsync` session locks and stale-lock timeouts). On performance, measuring before optimising mattered: when ward frame rates dropped to 47 fps, hiding the entire HUD saved barely 1 fps, whereas profiling immediately isolated per-frame table cloning inside `SpellClient`. Finally, an overly broad search-and-replace that accidentally rewrote `task.wait()` into `task.task.wait()` across several scripts reinforced scoping bulk refactors tightly and reviewing diffs carefully.

On design, studying Roblox's 2026 retention signals showed that players judge a game in its opening minutes, prompting the direct-to-convoy first-night flow. Likewise, maintaining visual consistency required structural enforcement through `HudLayout` rather than manual placement. On process, keeping short dated logs after each sprint created a traceable record for architecture reviews and this report, and hands-on playtesting in Studio proved essential for catching subtle combat, grip, and AI behaviour bugs.

### 7.2 Achievement of Project Objectives

Table 7.1 summarises attainment against the seven objectives set in Section 1.2.

**Table 7.1: Assessment against project objectives**

| Objectives | Status |
| :--- | :--- |
| 1–5 (Two-place architecture, server authority & locks, in-game AI command & director systems, UI kit, retention & onboarding) | Met in implementation and solo Studio tests (Ops Hub visual restyle remaining under Objective 4) |
| 6 (Performance budget: 60 fps with 40+ NPCs, < 8 ms server work) | Met on the development PC (59–60 fps; 0.3–4.3 ms server work) |
| 7 (Critical evaluation: performance, reliability, usability, funnel data) | Partially met: Studio benchmarks complete; live multiplayer tests, SUS study, and funnel metrics require publishing |

### 7.3 Further Development

Next steps are prioritised as follows:

1. **Publish and run 2–12 player tests:** Validate live squad teleports, session-lock handoffs under network jitter, teammate revives, extraction edge cases, and 12-player server load.
2. **Execute the usability study:** Run the 10-player desktop study in Appendix 1 using task completion times, SUS scores, and open feedback.
3. **Act on live funnel data:** Review conversion across steps 1–10 of `OnboardingFunnel` after a soft launch and fix the largest drop-off point.
4. **Restyle the Operations Hub:** Align the Sanctuary Ops Hub fully with `MenuKit` so it no longer resembles *HUSH*.
5. **Tag desktop-only, then add mobile and gamepad controls:** Restrict launch access to desktop to protect bounce metrics while building dedicated touch and controller layouts.
6. **Produce and test discovery artwork:** Create custom icons and Home thumbnails (required for Home impressions) and test click-through variants.
7. **Release episodic campaign chapters:** Follow *Last Light* with scheduled story updates to sustain 28-day returning play days.
8. **Migrate to Rojo and Git:** Replace `DevSync` with a Git-backed Rojo repository so both places share one version-controlled source folder.

The built-in onboarding funnel could also support further empirical study, such as comparing direct-to-convoy first-night starts against free-roam lobby starts using live Day-1 retention and 180-second bounce rates.

---

## References

All Things How (2026) *HUSH [Zombie Extraction] on Roblox: the quarantined town looter, explained*. Available at: https://allthings.how/hush-zombie-extraction-on-roblox-the-quarantined-town-looter-explained/ (Accessed: 28 November 2026).

Beck, K., Beedle, M., van Bennekum, A., Cockburn, A., Cunningham, W., Fowler, M., Grenning, J., Highsmith, J., Hunt, A., Jeffries, R., Kern, J., Marick, B., Martin, R.C., Mellor, S., Schwaber, K., Sutherland, J. and Thomas, D. (2001) *Manifesto for Agile Software Development*. Available at: https://agilemanifesto.org (Accessed: 28 November 2026).

Bernier, Y.W. (2001) 'Latency compensating methods in client/server in-game protocol design and optimization', *Proceedings of the Game Developers Conference 2001*. San Jose, CA.

BlueStacks (n.d.) *Delta Force: Hawk Ops – Operations mode guide*. Available at: https://www.bluestacks.com/blog/game-guides/delta-force-hawk-ops/dfho-operations-mode-guide-en.html (Accessed: 28 November 2026).

Boehm, B.W. (1988) 'A spiral model of software development and enhancement', *Computer*, 21(5), pp. 61–72.

Booth, M. (2009) 'The AI systems of Left 4 Dead', Keynote address, *Fifth Artificial Intelligence and Interactive Digital Entertainment Conference (AIIDE '09)*. Stanford, CA.

Brooke, J. (1996) 'SUS: a "quick and dirty" usability scale', in Jordan, P.W., Thomas, B., Weerdmeester, B.A. and McClelland, I.L. (eds) *Usability evaluation in industry*. London: Taylor & Francis, pp. 189–194.

Csikszentmihalyi, M. (1990) *Flow: the psychology of optimal experience*. New York: Harper & Row.

Epic Games Store (n.d.) *Delta Force guide: Operations mode – how to survive*. Available at: https://store.epicgames.com/news/delta-force-guide-operations-mode-how-to-survive (Accessed: 28 November 2026).

Hunicke, R. (2005) 'The case for dynamic difficulty adjustment in games', *Proceedings of the 2005 ACM SIGCHI International Conference on Advances in Computer Entertainment Technology (ACE '05)*. New York: ACM, pp. 429–433.

Hunicke, R., LeBlanc, M. and Zubek, R. (2004) 'MDA: a formal approach to game design and game research', *Proceedings of the AAAI Workshop on Challenges in Game AI*. San Jose, CA: AAAI Press.

Martin, J. (1991) *Rapid application development*. New York: Macmillan.

Millington, I. and Funge, J. (2009) *Artificial intelligence for games*. 2nd edn. Burlington, MA: Morgan Kaufmann.

Nielsen, J. (1994) 'Enhancing the explanatory power of usability heuristics', *Proceedings of the SIGCHI Conference on Human Factors in Computing Systems (CHI '94)*. New York: ACM, pp. 152–158.

Roblox (2026a) *Discovery*. Roblox Creator Hub. Available at: https://create.roblox.com/docs/discovery (Accessed: 28 November 2026).

Roblox (2026b) *Optimizing discovery: how great games reach millions of players on Roblox*. Available at: https://about.roblox.com/newsroom/2026/06/optimizing-discovery-great-games-reach-millions-players-roblox (Accessed: 28 November 2026).

Royce, W.W. (1970) 'Managing the development of large software systems', *Proceedings of IEEE WESCON*. Los Angeles, CA, pp. 1–9.

Schwaber, K. and Sutherland, J. (2020) *The Scrum Guide*. Available at: https://scrumguides.org (Accessed: 28 November 2026).

Sommerville, I. (2016) *Software engineering*. 10th edn. Harlow: Pearson.

---

## Project Proposal

> **[TO FILL: Paste the approved September 2026 project proposal here unchanged, including the ~1,000-word and 100-word versions and original timeline table.]**

*Note:* The original proposal describes the earlier "first-person zombie survival tower defence" concept. Sections 1.3 and 5.5 explain how and why that scope changed to the co-operative extraction game delivered here.

---

## Appendix 1 – Planned Usability Evaluation and Analytics Protocol

**Status:** Planned, not yet executed. No participant results are reported prior to live testing.

- **Participants:** Around 10 desktop players new to *The Last Noobian*.
- **Tasks:**
  1. Launch the game and reach Shimokawa Ward.
  2. Search a loot container inside a building.
  3. Locate the nearest extraction point and check carried value at risk.
  4. Call and complete extraction.
  5. Return to the Sanctuary and deposit an item into the stash.
- **Measures:** Task completion and elapsed time; System Usability Scale, 10 items (Brooke, 1996); three open questions (*what was confusing?*, *what was fun?*, *what would bring you back tomorrow?*).
- **Creator Analytics (post-soft-launch):** Conversion across steps 1–10 of `OnboardingFunnel`, first-play bounce (<60 s and 61–180 s), and Day-1 / Day-7 retention.

**Results:** `[TO FILL after live testing.]`

---

## Appendix 2 – Development Log Index

Fourteen dated development documents maintained across the project (the September audit record plus the 13 primary production logs indexed below) record what was built, why architectural choices were made, how changes were tested, and what remained queued for later sprints.

| Document | Covers |
| :--- | :--- |
| `place-architecture` | Two-place split, squad teleports, public servers, 1.5× ward rescale, session-locked saving across teleports (5–11 Nov) |
| `asset-pipeline` | Blender `bpy` → FBX/JSON → Roblox Open Cloud upload pipeline (7–8 Nov) |
| `combat-and-lobby-nov-2026` | Melee overhaul, two-handed long-gun grip, Sanctuary sparring ring (12 Nov) |
| `market-and-campaign-nov-2026` | Market street, ward clean-up, Chapter 1 story campaign *Last Light* (12 Nov) |
| `sanctuary-highpoly-plan` | High-poly Sanctuary art plan and architectural kit (13 Nov) |
| `weapons-hq-nov-2026` | High-poly firearms (2K PBR) and weapon feel (16–17 Nov) |
| `magic-and-allies-nov-2026` | *Onmyōdō* magic system (8 spells, 10 combos), JGSDF ally soldiers, performance benchmark (17–18 Nov) |
| `ward-plan-nov-2026` | Ward districts and custom modular building kit |
| `story-bible` | Story canon and narrative continuity audit (20 Nov) |
| `lobby-hub-nov-2026` | Sanctuary Operations Hub menu (21 Nov) |
| `own-assets-kit-nov-2026` | Custom Blender asset kit replacing third-party models (21 Nov) |
| `squad-roles-nov-2026` | Three classes, rank-gated specialisations, Duty Roster (27 Nov) |
| `hud-onboarding-perf-nov-2026` | `HudLayout` system, guided first night, 10-step onboarding funnel, performance pass (28 Nov) |
