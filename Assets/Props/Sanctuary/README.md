# The Last Noobian: Sanctuary asset pack (high-poly lobby, Nov 2026)

A misty temple sanctuary built from Alex's 14 reference shots: warm sepia fog, pagoda, torii, stone lanterns, komainu, moss and overgrown foliage. Everything is generated from Python builders in Blender 5.3 (`bpy`), so any asset can be tweaked and rebuilt.

## Layout
| Path | What |
|---|---|
| `kit.py` | modelling kit: shapes, bevels, tiling UVs, one mesh per material, chunking under 18k tris, FBX + JSON manifest, Makarov-style baked atlas (`bake_atlas`) |
| `assets/` | builders: `lanterns`, `gates` (torii, Korean gate), `roofs` (hip / irimoya / gable / skirt), `shrines`, `halls` (main hall, pagoda), `statues` (komainu, dragon pillar, rocks), `props` (urn, fountain, bridge, steps, terrace wall), `foliage` (grass, reeds, fern, ivy, cedar, fir) |
| `texgen.py`, `foliage_tex.py`, `conifer_tex.py` | procedural seamless PBR materials and alpha atlases |
| `build.py <Name\|all>` | build an asset to `out/fbx/<Name>.fbx` + `.json`, render `out/preview/<Name>.png` |
| `mood_scene.py` | the whole set in volumetric mist (look check) |
| `out/tex/` | shared tiling materials (color, normal, rough, metal) |
| `out/tex_assets/` | baked unique atlases for props |
| `roblox/` | `SanctuaryLighting`, `SanctuaryKit`, `SanctuaryBuilder`, generated `SanctuaryManifest` |
| `tools/upload_sanctuary.py` | Open Cloud uploads (FBX as Model, PNG as Decal) into `out/asset_ids.json` |
| `tools/make_manifest.py` | writes `roblox/SanctuaryManifest.lua` from the manifests and IDs |

## In Studio (lobby, Edit mode)
1. On the PC, run `python tools/upload_sanctuary.py . --key-file <key>`, then `python tools/make_manifest.py`.
2. Put the modules in place:
   - `SanctuaryLighting` → `ReplicatedStorage.HorrorGame.Modules`
   - `SanctuaryKit`, `SanctuaryBuilder`, `SanctuaryManifest` → `ServerStorage`
3. Run these in Studio's command bar:
   ```lua
   require(game.ReplicatedStorage.HorrorGame.Modules.SanctuaryLighting).apply("Sanctuary")
   print(require(game.ServerStorage.SanctuaryKit:Clone()).buildAll())
   print(require(game.ServerStorage.SanctuaryBuilder:Clone()).build())
   print(require(game.ServerStorage.SanctuaryBuilder:Clone()).check())
   ```
4. Ward: `SanctuaryLighting.apply("WardDusk")` gives the same mist at dusk.

## Conventions
- **Units and axes:** 1 Blender unit = 1 stud. Assets face −Y in Blender, which becomes −Z in Roblox.
- **Pivot:** the ground centre.
- **Tiling materials:** used by the architecture, so the sanctuary needs about 13 texture sets in total.
- **Baked props:** small props and sculpts get one baked 1024 atlas each, with AO and edge wear.
- **Paper:** becomes warm Neon in Roblox (lit shoji); PointLights come from the manifest.
- **Foliage:** alpha cut-out, modelled on both sides, no collision or query.
