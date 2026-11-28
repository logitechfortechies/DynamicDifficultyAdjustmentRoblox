--!nocheck
-- Shimokawa Shuzo storehouses (lot 7): three plaster kura of the old sake brewery on the river bank.
return function(K)
	local C, M = K.C, K.M
	local rgb = Color3.fromRGB
	local b = K.new("Kura_ShimokawaShuzo", { center = Vector3.new(-216, 0, 156), face = Vector3.new(1, 0, 0), W = 120, D = 24, y = 4 })
	local plaster, namako, roofCol = rgb(236, 232, 222), rgb(56, 58, 62), rgb(44, 46, 50)
	local EAVE = 16
	local spans = { { -58, -32 }, { -13, 13 }, { 32, 58 } }
	for i, sp in ipairs(spans) do
		local R = { sp[1], sp[2], -10, 10 }
		local RS = { R[1], R[2], R[3] + 1.2, R[4] - 1.2 }
		b:plinth({ R[1] - 1, R[2] + 1, R[3] - 1, R[4] + 1 }, 0.5)
		local len = R[2] - R[1]
		-- dark namako base, white plaster above
		for _, f in ipairs({ "back", "left", "right" }) do
			local r = (f == "left" or f == "right") and RS or R
			b:wall(f, r, 0.5, 4.5, 1.2, namako, M.Slate)
			b:wall(f, r, 4.5, EAVE, 1.2, plaster, M.Plaster)
		end
		b:facade({ face = "front", rect = R, y0 = 0.5, y1 = 4.5, t = 1.2, col = namako, mat = M.Slate, cols = { { len / 2 - 3.5, len / 2 + 3.5 } }, rows = { { 0.5, 4.5 } }, cell = function() return "open" end })
		b:facade({ face = "front", rect = R, y0 = 4.5, y1 = EAVE, t = 1.2, col = plaster, mat = M.Plaster, cols = { { 3, 6 }, { len / 2 - 3.5, len / 2 + 3.5 }, { len - 6, len - 3 } }, rows = { { 4.5, 9.5 }, { 11, 13.5 } },
			cell = function(ci, ri) if ci == 2 then return ri == 1 and "open" or nil end return ri == 2 and "door" or nil end, doorCol = C.darkWood })
		local fcf = b:faceCF("front", R)
		-- heavy plaster door leaves swung open, wooden inner door
		for _, s in ipairs({ -1, 1 }) do
			b:box(Vector3.new(1.2, 9.4, 3.6), fcf * CFrame.new(len / 2 + s * 5.4, 5, 1.8), plaster, M.Plaster, { name = "KuraDoorLeaf", group = "Detail" })
		end
		b:box(Vector3.new(7, 9, 0.4), fcf * CFrame.new(len / 2, 4.95, -3.2), C.darkWood, M.WoodPlanks, { name = "InnerDoor", group = "Detail" })
		-- namako diamonds on the front base
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Back; g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.PixelsPerStud = 12
		local base = b:box(Vector3.new(len, 4, 0.05), fcf * CFrame.new(len / 2, 2.5, 0.03), namako, M.Slate, { name = "NamakoPanel", group = "Detail", collide = false, query = false })
		g.Parent = base
		for x = 1, math.floor(len / 2.4) do
			for y = 0, 1 do
				if not (x * 2.4 > len / 2 - 4.4 and x * 2.4 < len / 2 + 4.4) then
					local d = Instance.new("Frame")
					d.AnchorPoint = Vector2.new(0.5, 0.5); d.Size = UDim2.fromOffset(16, 16); d.Rotation = 45
					d.Position = UDim2.fromOffset((x * 2.4 - 1.2 + y * 1.2) * 12, (1 + y * 2) * 12)
					d.BackgroundTransparency = 1
					local st = Instance.new("UIStroke"); st.Color = rgb(226, 224, 216); st.Thickness = 2.5; st.Parent = d
					d.Parent = g
				end
			end
		end
		-- gable roof with heavy black tiles, ridge running along the building
		local ridgeY = EAVE + 7
		b:ramp(Vector3.new((sp[1] + sp[2]) / 2, ridgeY, 0), Vector3.new((sp[1] + sp[2]) / 2, EAVE - 0.8, -12.5), len + 4, roofCol, M.ClayRoofTiles, { name = "Roof", t = 1 })
		b:ramp(Vector3.new((sp[1] + sp[2]) / 2, ridgeY, 0), Vector3.new((sp[1] + sp[2]) / 2, EAVE - 0.8, 12.5), len + 4, roofCol, M.ClayRoofTiles, { name = "Roof", t = 1 })
		b:aabb(sp[1] - 2.4, ridgeY - 0.4, -1.2, sp[2] + 2.4, ridgeY + 1.6, 1.2, roofCol, M.Slate, { name = "Ridge" })
		for _, x in ipairs({ sp[1] - 2.6, sp[2] + 2.6 }) do b:aabb(x - 0.6, ridgeY - 0.2, -1.4, x + 0.6, ridgeY + 2.6, 1.4, roofCol, M.Slate, { name = "Onigawara" }) end
		for _, x in ipairs({ sp[1] + 0.6, sp[2] - 0.6 }) do
			b:box(Vector3.new(1.2, ridgeY - 0.8 - EAVE, 8.8), CFrame.new(x, EAVE + (ridgeY - 0.8 - EAVE) / 2, -4.4), plaster, M.Plaster, { class = "WedgePart", name = "Gable" })
			b:box(Vector3.new(1.2, ridgeY - 0.8 - EAVE, 8.8), CFrame.new(x, EAVE + (ridgeY - 0.8 - EAVE) / 2, 4.4) * CFrame.Angles(0, math.pi, 0), plaster, M.Plaster, { class = "WedgePart", name = "Gable" })
		end
		if i == 2 then
			b:sign(14, 3, fcf * CFrame.new(len / 2, 12.6, 0.4), { { text = "下川酒造", h = 1.3, color = rgb(236, 220, 170) }, { text = "創業 明治十年", h = 0.7, color = rgb(236, 220, 170) } }, { bg = C.darkWood, mat = M.Wood, depth = 0.5, name = "BreweryBoard" })
			b:box(Vector3.new(0.2, 2, 0.2), fcf * CFrame.new(len / 2 + 9, 13, 3.5), C.black, M.Fabric, { name = "SugidamaCord", group = "Detail", collide = false })
			b:box(Vector3.new(3.8, 3.8, 3.8), fcf * CFrame.new(len / 2 + 9, 10.6, 3.5), rgb(96, 104, 64), M.Grass, { name = "Sugidama", group = "Detail", shape = Enum.PartType.Ball })
			for k = 0, 5 do
				b:vcyl(3.2, 3, (fcf * CFrame.new(len / 2 - 8 - (k % 3) * 3.2, 0.5 + math.floor(k / 3) * 3.2, 4.5)).Position, rgb(206, 190, 150), M.Fabric, { name = "Komodaru", group = "Detail" })
			end
		end
	end
	-- brick chimney between the first two kura
	b:aabb(-25, 0.5, -2.5, -20, 46, 2.5, rgb(132, 72, 54), M.Brick, { name = "Chimney" })
	b:aabb(-25.5, 46, -3, -19.5, 47.2, 3, rgb(60, 50, 46), M.Slate, { name = "ChimneyCap" })
	b:sign(3.6, 22, CFrame.new(-22.5, 30, -2.55) * CFrame.Angles(0, math.pi, 0), { { text = "下川酒造", vertical = true, color = rgb(236, 232, 222) } }, { bg = rgb(132, 72, 54), mat = M.Brick, depth = 0.05, collide = false, name = "ChimneyText" })
	return b:done({ Lot = 7, Lore = "Storehouses of the old Shimokawa sake brewery (founded 1877)" })
end
