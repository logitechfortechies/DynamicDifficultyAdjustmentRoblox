-- FootstepSounds
--
-- Footstep one-shots synthesised in Blender (Tools/anim/sfx_footsteps.py,
-- Dec 15 2026), four variants per surface. StarterPlayerScripts.FootstepClient
-- plays one whenever a Blender locomotion clip (AnimIds hash "bl2-...") hits
-- its "Footstep" KeyframeMarker (value "L" or "R").
--
-- Surface lookup is by Enum.Material name so a material missing from an older
-- engine build can't throw. Anything unlisted falls back to Default.

local M = {}

M.Sets = {
	Concrete = {
		"rbxassetid://77333043112620", "rbxassetid://92934629985041",
		"rbxassetid://104522709392461", "rbxassetid://108236249644318",
	},
	Wood = {
		"rbxassetid://95111948810151", "rbxassetid://85954115817565",
		"rbxassetid://103336906767152", "rbxassetid://83019964213583",
	},
	Grass = {
		"rbxassetid://101307925663999", "rbxassetid://96615062939788",
		"rbxassetid://101903677183952", "rbxassetid://85284334503108",
	},
	Metal = {
		"rbxassetid://91597440157395", "rbxassetid://90167092234594",
		"rbxassetid://88536221606884", "rbxassetid://105784326166444",
	},
	Dirt = {
		"rbxassetid://94958956961488", "rbxassetid://77052563867767",
		"rbxassetid://74608101519689", "rbxassetid://98307357793399",
	},
}

-- Base volume per surface at walking speed (16). FootstepClient scales it by
-- the character's ground speed (crouch is quieter, sprint a little louder).
M.Volume = { Concrete = 0.6, Wood = 0.65, Grass = 0.55, Metal = 0.55, Dirt = 0.6 }

M.Default = "Concrete"

local byMaterial = {}
local function map(set, names)
	for _, n in ipairs(names) do byMaterial[n] = set end
end
map("Concrete", { "Concrete", "Asphalt", "Brick", "Cobblestone", "Slate", "Granite", "Marble", "Pavement",
	"Basalt", "Limestone", "Rock", "Sandstone", "CrackedLava", "Plastic", "SmoothPlastic", "Neon", "Glass",
	"Ice", "Glacier", "CeramicTiles", "Plaster", "ClayRoofTiles", "RoofShingles" })
map("Wood", { "Wood", "WoodPlanks", "Cardboard" })
map("Grass", { "Grass", "LeafyGrass", "Snow", "Fabric", "Carpet" })
map("Metal", { "Metal", "DiamondPlate", "CorrodedMetal", "Foil" })
map("Dirt", { "Ground", "Mud", "Sand", "Salt", "Pebble" })
M.ByMaterialName = byMaterial

-- nil means "no step sound" (airborne or in water).
function M.setFor(material: Enum.Material?): string?
	if material == nil then return M.Default end
	if material == Enum.Material.Air or material == Enum.Material.Water then return nil end
	return byMaterial[material.Name] or M.Default
end

return M
