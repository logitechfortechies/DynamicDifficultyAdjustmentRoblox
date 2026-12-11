-- this script re-runs on every respawn but its DragGui survives (ResetOnSpawn = false): drop the old copy, whose script is gone
do local pg = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui"); local old = pg and pg:FindFirstChild("DragGui"); if old then old:Destroy() end end
do local pg = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui"); local old = pg and pg:FindFirstChild("DiscardPromptGui"); if old then old:Destroy() end end
local Players=game:GetService("Players"); local UIS=game:GetService("UserInputService")
local TS=game:GetService("TweenService"); local RS=game:GetService("RunService")
local Lighting=game:GetService("Lighting")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local SoundService=game:GetService("SoundService")

local player=Players.LocalPlayer

_G.INVENTORY_SLOTS = tonumber(player:GetAttribute("InventorySlots")) or _G.INVENTORY_SLOTS or 15

local COLS = 4
local SLOT_SIZE = 63
local SLOT_GAP  = 4

local function buildInventorySlots()
    local g_ = player.PlayerGui:WaitForChild('InventoryGui', 10)
    local grid_ = g_.InvPanel.PageItems:WaitForChild('Grid', 10)
    local pi_ = g_.InvPanel.PageItems
    local n_ = tonumber(player:GetAttribute("InventorySlots")) or _G.INVENTORY_SLOTS or 15
    _G.INVENTORY_SLOTS = n_
    COLS = n_ > 16 and 5 or 4
    SLOT_SIZE = n_ > 16 and 50 or 63
    SLOT_GAP = 4
    local rows_ = math.ceil(n_ / COLS)
    local tmpl = grid_:FindFirstChild('Slot1')
    if not tmpl then return end
    for i = 1, n_ do
        local col = (i-1) % COLS
        local row = math.floor((i-1) / COLS)
        local px = col*(SLOT_SIZE+SLOT_GAP)
        local py = row*(SLOT_SIZE+SLOT_GAP)
        local s = grid_:FindFirstChild('Slot' .. i)
        if not s then
            s = tmpl:Clone()
            s.Name = 'Slot' .. i
            s.Parent = grid_
        end
        s.Size = UDim2.fromOffset(SLOT_SIZE, SLOT_SIZE)
        s.Position = UDim2.fromOffset(px, py)
    end
    for _, c in ipairs(grid_:GetChildren()) do
        local idx = tonumber(c.Name:match('^Slot(%d+)$'))
        if idx and idx > n_ then c:Destroy() end
    end
    local gW = COLS*SLOT_SIZE + (COLS-1)*SLOT_GAP
    local gH = rows_*SLOT_SIZE + (rows_-1)*SLOT_GAP
    grid_.Size = UDim2.fromOffset(gW, gH)
    grid_.AnchorPoint = Vector2.new(0.5, 0)
    grid_.Position = UDim2.new(0.5, 0, 0, 44)
    local gridBottom = 44 + gH + SLOT_GAP
    for _, child in ipairs(pi_:GetChildren()) do
        if child.Name == 'Detail' then
            child.AnchorPoint = Vector2.new(0.5, 0)
            child.Position = UDim2.new(0.5, 0, 0, gridBottom + 10)
        elseif child.ClassName == 'Frame' and child ~= grid_ and child.Position.Y.Offset > 0 and child.Position.Y.Offset < 500 then
            child.AnchorPoint = Vector2.new(0.5, 0)
            child.Position = UDim2.new(0.5, 0, 0, gridBottom)
        end
    end
end

buildInventorySlots()

local gui=player.PlayerGui:WaitForChild("InventoryGui")
local overlay=gui:WaitForChild("Overlay")
local panel=gui:WaitForChild("InvPanel")
local tabBar=panel:WaitForChild("TabBar")
local tabItems=tabBar:FindFirstChild("TabItems")
local tabCraft=tabBar:FindFirstChild("TabCraft")
local tabSettings=tabBar:FindFirstChild("TabSettings")
-- MAP tab (opens the full-screen FieldMenu map); four tabs across the panel
local tabMap=tabBar:FindFirstChild("TabMap")
if not tabMap and tabItems then
	tabMap=tabItems:Clone()
	tabMap.Name="TabMap"
	tabMap.Text="MAP"
	tabMap.Parent=tabBar
end
for i,t in ipairs({tabItems,tabMap,tabCraft,tabSettings}) do
	if t then t.Size=UDim2.new(0,79,1,0); t.Position=UDim2.new(0,(i-1)*80,0,0) end
end
local pageItems=panel:FindFirstChild("PageItems")
local pageCraft=panel:FindFirstChild("PageCraft")
local pageSettings=panel:FindFirstChild("PageSettings")
local grid=pageItems and pageItems:FindFirstChild("Grid")
local detail=pageItems and pageItems:FindFirstChild("Detail")

local isOpen=false
local selectedSlot=nil
local currentPage="items"
_G.INVENTORY_OPEN = false

_G.CAM_CFG=_G.CAM_CFG or {FOV=70,PullbackZ=5.4,ShoulderX=1.6,HeightY=1.7}
_G.INVENTORY=_G.INVENTORY or {}
_G.SelectedInventorySlot=1

local GRID_SLOTS = (_G.INVENTORY_SLOTS or 8)

-- EXAMINE: the 3D inspect view (ItemInspect). Clicking the preview does the same.
if detail then
	local examine = Instance.new("TextButton")
	examine.Name = "Examine"
	examine.Size = UDim2.new(0, 96, 0, 20)
	examine.Position = UDim2.new(0, 84, 0, 78)
	examine.BackgroundColor3 = Color3.fromRGB(24, 24, 24)
	examine.BorderColor3 = Color3.fromRGB(90, 90, 90)
	examine.Font = Enum.Font.GothamBold
	examine.TextSize = 11
	examine.TextColor3 = Color3.fromRGB(210, 210, 210)
	examine.Text = "EXAMINE"
	examine.Parent = detail
	local function inspectSelected()
		local item = selectedSlot and _G.INVENTORY[selectedSlot]
		if item and item.id and _G.InspectItem then _G.InspectItem(item.id) end
	end
	examine.MouseButton1Click:Connect(inspectSelected)
	local preview = detail:FindFirstChild("Preview")
	if preview then
		preview.InputBegan:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 then inspectSelected() end
		end)
	end
end

local function inventoryOccupiedCount()
	local n=0
	for i=1,GRID_SLOTS do
		if _G.INVENTORY[i] then n+=1 end
	end
	return n
end

local function firstOccupiedInventorySlot()
	for i=1,GRID_SLOTS do
		if _G.INVENTORY[i] then return i end
	end
	return nil
end

local ok, ItemRegistry = pcall(require, ReplicatedStorage.HorrorGame.Modules.ItemRegistry)
if not ok then warn("[InventoryLogic] Falha ao carregar ItemRegistry: "..tostring(ItemRegistry)); ItemRegistry=nil end
local okWT, WeaponThumb = pcall(require, ReplicatedStorage.HorrorGame.Modules:WaitForChild("WeaponThumb", 5))
if not okWT then WeaponThumb = nil end
local _syncHotkeysAfterSwap = nil
local _syncHotkeysAfterDiscard = nil

local UI_HOVER_SOUND_ID = "rbxassetid://119354387183704"
local UI_CLICK_SOUND_ID = "rbxassetid://135724757332905"
local UI_CRAFT_SOUND_ID = "rbxassetid://131598496122789"

local function playUiSound(soundId, volume)
	if not soundId or soundId == "" then return end
	local s=Instance.new("Sound")
	s.SoundId=soundId
	s.Volume=volume or 0.35
	s.RollOffMode=Enum.RollOffMode.Linear
	s.Parent=SoundService
	s:Play()
	s.Ended:Once(function() s:Destroy() end)
	task.delay(2,function() if s.Parent then s:Destroy() end end)
end

local function getIconNumericId(icon)
	if icon == nil then return nil end
	local s=tostring(icon)
	return string.match(s,"(%d+)")
end

local function normalizeIcon(icon)
	if icon == nil then return "" end
	local s=tostring(icon)
	if s=="" then return "" end
	if string.match(s,"^rbxassetid://") or string.match(s,"^rbxthumb://") or string.match(s,"^http") then return s end
	local numeric=getIconNumericId(s)
	return numeric and ("rbxassetid://"..numeric) or ""
end

local iconRequestId = 0

local function setIconImage(imageLabel, rawIcon)
    -- Items without an uploaded icon use "text:NAME" and show a text badge.
    do
        local raw = rawIcon and tostring(rawIcon) or ""
        local badge = imageLabel and imageLabel:FindFirstChild("IconText")
        if imageLabel and raw:sub(1, 5) == "text:" then
            imageLabel.Image = ""
            imageLabel.ImageTransparency = 1
            imageLabel.Visible = true
            if not badge then
                badge = Instance.new("TextLabel")
                badge.Name = "IconText"
                badge.Size = UDim2.fromScale(0.92, 0.42)
                badge.Position = UDim2.fromScale(0.5, 0.5)
                badge.AnchorPoint = Vector2.new(0.5, 0.5)
                badge.BackgroundTransparency = 1
                badge.TextScaled = true
                badge.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
                badge.TextColor3 = Color3.fromRGB(232, 224, 210)
                local stroke = Instance.new("UIStroke")
                stroke.Thickness = 1
                stroke.Parent = badge
                badge.Parent = imageLabel
            end
            badge.Text = raw:sub(6)
            badge.Visible = true
            return
        elseif badge then
            badge.Visible = false
        end
    end

	if not imageLabel then return end

	iconRequestId += 1
	local requestId = iconRequestId
	imageLabel:SetAttribute("IconRequestId", requestId)

	local normalized=normalizeIcon(rawIcon)
	imageLabel.Image=normalized
	imageLabel.Visible=(normalized~="")
	imageLabel.ImageTransparency=0
	if normalized=="" or string.match(normalized,"^rbxthumb://") then return end

	local iconNumericId=getIconNumericId(rawIcon)
	task.delay(0.1,function()
		if not imageLabel.Parent then return end
		if imageLabel:GetAttribute("IconRequestId") ~= requestId then return end
		if imageLabel.IsLoaded then return end
		if not iconNumericId then return end
		imageLabel.Image="rbxthumb://type=Asset&id="..iconNumericId.."&w=150&h=150"
	end)
end

local function setSlotVisual(imageLabel, itemOrId, rawFallbackIcon, opts)
	if not imageLabel then return end
	if WeaponThumb and itemOrId and WeaponThumb.apply(imageLabel, itemOrId, opts) then
		return
	end
	if WeaponThumb then WeaponThumb.clear(imageLabel) end
	setIconImage(imageLabel, rawFallbackIcon or "")
end

local function refreshGrid()
	if not grid then return end
	for i=1,GRID_SLOTS do
		local slot=grid:FindFirstChild("Slot"..i); if not slot then continue end
		local item=_G.INVENTORY[i]
		local icon=slot:FindFirstChild("Icon"); local qty=slot:FindFirstChild("Qty"); local dots=slot:FindFirstChild("Dots")
		if item then
			if icon then setSlotVisual(icon, item, item.icon, { aspect = 1 }) end
			if qty  then qty.Text=item.quantity>1 and tostring(item.quantity) or "" end
			if dots then dots.Visible=false end
		else
			if icon then
				if WeaponThumb then WeaponThumb.clear(icon) end
				icon.Image=""; icon.ImageTransparency=0; icon.Visible=false
			end
			if qty  then qty.Text="" end
			if dots then dots.Visible=true end
		end
	end
	if selectedSlot and detail then
		local item=_G.INVENTORY[selectedSlot]
		setSlotVisual(detail.Preview.Icon, item, item and item.icon or "", { aspect = 1 })
		detail.ItemName.Text=item and item.name or ""
		detail.ItemDesc.Text=item and item.description or ""
	end
	if _G.RefreshCraftUI then _G.RefreshCraftUI() end
end
_G.RefreshInventoryUI=refreshGrid

local C_N=Color3.fromRGB(14,14,14); local C_S=Color3.fromRGB(50,50,50)
local CB_N=Color3.fromRGB(45,45,45); local CB_S=Color3.fromRGB(220,220,220)

local function setHL(idx,on)
	if not grid then return end
	local slot=grid:FindFirstChild("Slot"..idx); if not slot then return end
	local hl=slot:FindFirstChild("Highlight"); local str=slot:FindFirstChild("SelectStroke")
	local tw=on and TweenInfo.new(0.1,Enum.EasingStyle.Quad) or TweenInfo.new(0.12,Enum.EasingStyle.Quad)
	TS:Create(slot,tw,{BackgroundColor3=on and C_S or C_N,BorderColor3=on and CB_S or CB_N}):Play()
	if hl then TS:Create(hl,tw,{BackgroundTransparency=on and 0.9 or 1}):Play() end
	if str then str.Thickness=on and 1.2 or 0 end
	for _,cn in ipairs({"TL","TR","BL","BR"}) do
		local cg=slot:FindFirstChild("Corner_"..cn)
		if cg then TS:Create(cg,tw,{BackgroundTransparency=on and 0 or 1}):Play() end
	end
end

local function selectSlot(idx)
	if selectedSlot then setHL(selectedSlot,false) end
	selectedSlot=idx; _G.SelectedInventorySlot=idx; setHL(idx,true)
	local item=_G.INVENTORY[idx]
	if detail then
		setSlotVisual(detail.Preview.Icon, item, item and item.icon or "", { aspect = 1 })
		detail.ItemName.Text=item and item.name or ""
		detail.ItemDesc.Text=item and item.description or ""
	end
end

if grid then
	for i=1,GRID_SLOTS do
		local slot=grid:FindFirstChild("Slot"..i); if not slot then continue end
		local idx=i
		slot.InputBegan:Connect(function(inp)
			if inp.UserInputType==Enum.UserInputType.MouseButton1 then
				playUiSound(UI_CLICK_SOUND_ID, 0.32)
				selectSlot(idx)
			end
		end)
		slot.MouseEnter:Connect(function()
			if idx==selectedSlot then return end
			playUiSound(UI_HOVER_SOUND_ID, 0.2)
			TS:Create(slot,TweenInfo.new(0.08),{BackgroundColor3=Color3.fromRGB(30,30,30)}):Play()
		end)
		slot.MouseLeave:Connect(function()
			if idx==selectedSlot then return end
			TS:Create(slot,TweenInfo.new(0.08),{BackgroundColor3=C_N}):Play()
		end)
	end
end

local dragGui=Instance.new("ScreenGui"); dragGui.Name="DragGui"; dragGui.ResetOnSpawn=false; dragGui.DisplayOrder=26
dragGui.IgnoreGuiInset=true; dragGui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling; dragGui.Parent=player.PlayerGui

local floatingIcon=Instance.new("ImageLabel"); floatingIcon.Name="FloatingIcon"
floatingIcon.Size=UDim2.new(0,52,0,52); floatingIcon.AnchorPoint=Vector2.new(0.5,0.5)
floatingIcon.BackgroundColor3=Color3.fromRGB(22,22,22); floatingIcon.BackgroundTransparency=0.3
floatingIcon.BorderColor3=Color3.fromRGB(180,180,180); floatingIcon.BorderSizePixel=1
floatingIcon.Visible=false; floatingIcon.ZIndex=200; floatingIcon.Parent=dragGui

local dragState={active=false,fromSlot=nil}

local discardPromptGui=Instance.new("ScreenGui")
discardPromptGui.Name="DiscardPromptGui"
discardPromptGui.DisplayOrder=27
discardPromptGui.ResetOnSpawn=false
discardPromptGui.IgnoreGuiInset=true
discardPromptGui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
discardPromptGui.Enabled=false
discardPromptGui.Parent=player.PlayerGui

local promptFrame=Instance.new("Frame")
promptFrame.Size=UDim2.new(0,320,0,140)
promptFrame.Position=UDim2.new(0.5,-160,0.5,-70)
promptFrame.BackgroundColor3=Color3.fromRGB(14,14,14)
promptFrame.BorderColor3=Color3.fromRGB(80,80,80)
promptFrame.Parent=discardPromptGui

local promptTitle=Instance.new("TextLabel")
promptTitle.Size=UDim2.new(1,-20,0,30)
promptTitle.Position=UDim2.new(0,10,0,8)
promptTitle.BackgroundTransparency=1
promptTitle.Font=Enum.Font.GothamBold
promptTitle.TextSize=14
promptTitle.TextColor3=Color3.fromRGB(235,235,235)
promptTitle.Text="Discard Item"
promptTitle.Parent=promptFrame

local promptText=Instance.new("TextLabel")
promptText.Size=UDim2.new(1,-20,0,44)
promptText.Position=UDim2.new(0,10,0,40)
promptText.BackgroundTransparency=1
promptText.TextWrapped=true
promptText.Font=Enum.Font.Gotham
promptText.TextSize=13
promptText.TextColor3=Color3.fromRGB(180,180,180)
promptText.Text="Do you want to discard this item?"
promptText.Parent=promptFrame

local discardNo=Instance.new("TextButton")
discardNo.Size=UDim2.new(0,140,0,34)
discardNo.Position=UDim2.new(0,16,1,-44)
discardNo.BackgroundColor3=Color3.fromRGB(24,24,24)
discardNo.BorderColor3=Color3.fromRGB(90,90,90)
discardNo.Font=Enum.Font.GothamBold
discardNo.TextSize=13
discardNo.TextColor3=Color3.fromRGB(210,210,210)
discardNo.Text="Cancel"
discardNo.Parent=promptFrame

local discardYes=Instance.new("TextButton")
discardYes.Size=UDim2.new(0,140,0,34)
discardYes.Position=UDim2.new(1,-156,1,-44)
discardYes.BackgroundColor3=Color3.fromRGB(50,50,50)
discardYes.BorderColor3=Color3.fromRGB(160,160,160)
discardYes.Font=Enum.Font.GothamBold
discardYes.TextSize=13
discardYes.TextColor3=Color3.fromRGB(240,240,240)
discardYes.Text="Discard"
discardYes.Parent=promptFrame

local promptCallback=nil
local function finishPrompt(accepted)
	discardPromptGui.Enabled=false
	local cb=promptCallback
	promptCallback=nil
	if cb then cb(accepted) end
end

discardNo.MouseButton1Click:Connect(function()
	playUiSound(UI_CLICK_SOUND_ID, 0.3)
	finishPrompt(false)
end)
discardYes.MouseButton1Click:Connect(function()
	playUiSound(UI_CLICK_SOUND_ID, 0.34)
	finishPrompt(true)
end)

local function showDiscardPrompt(itemName, callback)
	if promptCallback then return end
	promptText.Text='Do you want to discard "'..tostring(itemName or "this item")..'"?'
	promptCallback=callback
	discardPromptGui.Enabled=true
end

local function getSlotUnderMouse(mousePos)
	if not grid then return nil end
	for i=1,GRID_SLOTS do
		local slot=grid:FindFirstChild("Slot"..i); if not slot then continue end
		local ap=slot.AbsolutePosition; local as=slot.AbsoluteSize
		if mousePos.X>=ap.X and mousePos.X<=ap.X+as.X and mousePos.Y>=ap.Y and mousePos.Y<=ap.Y+as.Y then
			return i
		end
	end
	return nil
end

if grid then
	for i=1,GRID_SLOTS do
		local slot=grid:FindFirstChild("Slot"..i); if not slot then continue end
		local idx=i
		slot.InputBegan:Connect(function(inp)
			if inp.UserInputType~=Enum.UserInputType.MouseButton1 then return end
			local item=_G.INVENTORY[idx]; if not item then return end
			dragState.active=true; dragState.fromSlot=idx
			setSlotVisual(floatingIcon, item, item.icon, { aspect = 1 })
			floatingIcon.Position=UDim2.fromOffset(inp.Position.X,inp.Position.Y)
			floatingIcon.Visible=true
			local ic=slot:FindFirstChild("Icon"); if ic then ic.ImageTransparency=0.6 end
		end)
	end
end

UIS.InputChanged:Connect(function(inp)
	if not dragState.active then return end
	if inp.UserInputType==Enum.UserInputType.MouseMovement then
		floatingIcon.Position=UDim2.fromOffset(inp.Position.X,inp.Position.Y)
	end
end)

UIS.InputEnded:Connect(function(inp)
	if not dragState.active then return end
	if inp.UserInputType~=Enum.UserInputType.MouseButton1 then return end

	dragState.active=false
	floatingIcon.Visible=false

	local fromIdx=dragState.fromSlot
	if grid and fromIdx then
		local fs=grid:FindFirstChild("Slot"..fromIdx)
		if fs then local ic=fs:FindFirstChild("Icon"); if ic then ic.ImageTransparency=0 end end
	end

	local toIdx=getSlotUnderMouse(inp.Position)
	if toIdx and toIdx~=fromIdx then
		local inv=_G.INVENTORY
		inv[fromIdx],inv[toIdx]=inv[toIdx],inv[fromIdx]
		if _syncHotkeysAfterSwap then _syncHotkeysAfterSwap(fromIdx, toIdx) end
		if _G.RemapEquippedSlot then pcall(_G.RemapEquippedSlot, fromIdx, toIdx) end
		refreshGrid(); selectSlot(toIdx)
	elseif not toIdx and fromIdx and _G.INVENTORY[fromIdx] then
		local draggedItem=_G.INVENTORY[fromIdx]
		showDiscardPrompt(draggedItem.name, function(accepted)
			if not accepted then return end
			if not _G.INVENTORY[fromIdx] then return end
			if _G.EQUIPPED_WEAPON_SLOT == fromIdx and _G.UnequipWeapon then
				pcall(_G.UnequipWeapon)
			end
			_G.INVENTORY[fromIdx]=nil
			if _syncHotkeysAfterDiscard then _syncHotkeysAfterDiscard(fromIdx) end
			refreshGrid()
			if inventoryOccupiedCount()<=0 then
				selectedSlot=nil
				if detail then
					setSlotVisual(detail.Preview.Icon, nil, "")
					detail.ItemName.Text=""
					detail.ItemDesc.Text=""
				end
			else
				local sel=_G.SelectedInventorySlot or 1
				local nextSlot=_G.INVENTORY[sel] and sel or (firstOccupiedInventorySlot() or 1)
				selectSlot(math.clamp(nextSlot,1,GRID_SLOTS))
			end
		end)
	end

	dragState.fromSlot=nil
end)

local recipeList=pageCraft and pageCraft:FindFirstChild("RecipeList")
local detailPanel=pageCraft and pageCraft:FindFirstChild("RecipeDetail")
local combineBtn=pageCraft and pageCraft:FindFirstChild("CombineBtn")
local selectedRecipe=nil
local recipeButtons={}

local function getIngTotal(id)
	local total=0
	for i=1,GRID_SLOTS do
		local slot=_G.INVENTORY[i]
		if slot and slot.id==id then total+=slot.quantity end
	end
	return total
end

local function canCraftRecipe(recipe)
	for _,ing in ipairs(recipe.ingredients) do
		if getIngTotal(ing.id)<ing.quantity then return false end
	end
	return true
end

local function showRecipeDetail(recipe)
	selectedRecipe=recipe
	if not detailPanel or not ItemRegistry then return end
	for i=1,3 do
		local ingSlot=detailPanel:FindFirstChild("IngSlot"..i)
		local ing=recipe.ingredients[i]
		if ingSlot then
			local icon=ingSlot:FindFirstChild("Icon"); local qty=ingSlot:FindFirstChild("Qty")
			if ing then
				local reg=ItemRegistry.get(ing.id)
				if icon then setIconImage(icon, reg and reg.icon or "") end
				if qty then qty.Text="×"..ing.quantity end
				ingSlot.BorderColor3=getIngTotal(ing.id)>=ing.quantity and Color3.fromRGB(180,180,180) or Color3.fromRGB(80,80,80)
			else
				if icon then icon.Image="" end; if qty then qty.Text="" end
				ingSlot.BorderColor3=Color3.fromRGB(30,30,30)
			end
		end
		local labels={}
		for _,v in ipairs(detailPanel:GetChildren()) do
			if v:IsA("TextLabel") and v.Name=="ItemName" then table.insert(labels,v) end
		end
		table.sort(labels,function(a,b) return a.Position.X.Offset<b.Position.X.Offset end)
		if labels[i] then
			local ing2=recipe.ingredients[i]
			labels[i].Text=ing2 and (ItemRegistry.get(ing2.id) and ItemRegistry.get(ing2.id).name or ing2.id) or ""
		end
	end
	local resultReg=ItemRegistry.get(recipe.result.id)
	local rSlot=detailPanel:FindFirstChild("ResultSlot")
	if rSlot then local ri=rSlot:FindFirstChild("Icon"); if ri then setIconImage(ri, resultReg and resultReg.icon or "") end end
	if detailPanel:FindFirstChild("ResultName") then detailPanel.ResultName.Text=resultReg and resultReg.name or recipe.result.id end
	if detailPanel:FindFirstChild("ResultDesc") then detailPanel.ResultDesc.Text=resultReg and resultReg.description or "" end
	if combineBtn then
		local can=canCraftRecipe(recipe)
		combineBtn.BackgroundColor3=can and Color3.fromRGB(50,50,50) or Color3.fromRGB(14,14,14)
		combineBtn.BorderColor3=can and Color3.fromRGB(200,200,200) or Color3.fromRGB(50,50,50)
		combineBtn.TextColor3=can and Color3.fromRGB(230,230,230) or Color3.fromRGB(80,80,80)
		combineBtn.Text=can and "Craft" or "Missing Resources"
	end
end

local function buildRecipeList()
	if not recipeList or not ItemRegistry then return end
	for _,v in ipairs(recipeList:GetChildren()) do if not v:IsA("UIListLayout") then v:Destroy() end end
	recipeButtons={}
	for idx,recipe in ipairs(ItemRegistry.Recipes or {}) do
		local resultReg=ItemRegistry.get(recipe.result.id)
		local can=canCraftRecipe(recipe)
		local btn=Instance.new("TextButton"); btn.Name="Recipe"..idx
		btn.Size=UDim2.new(1,0,0,44); btn.BackgroundColor3=Color3.fromRGB(12,12,12)
		btn.BorderColor3=Color3.fromRGB(34,34,34); btn.BorderSizePixel=1
		btn.ZIndex=65; btn.Text=""; btn.LayoutOrder=idx; btn.Parent=recipeList
		local rIcon=Instance.new("ImageLabel"); rIcon.Size=UDim2.new(0,34,0,34)
		rIcon.Position=UDim2.new(0,5,0.5,-17); rIcon.BackgroundColor3=Color3.fromRGB(16,16,16)
		rIcon.BorderSizePixel=0; setIconImage(rIcon, resultReg and resultReg.icon or ""); rIcon.ZIndex=66; rIcon.Parent=btn
		local rName=Instance.new("TextLabel"); rName.Size=UDim2.new(1,-48,0,16)
		rName.Position=UDim2.new(0,44,0,5); rName.BackgroundTransparency=1
		rName.Text=resultReg and resultReg.name or recipe.result.id
		rName.TextColor3=can and Color3.fromRGB(210,210,210) or Color3.fromRGB(80,80,80)
		rName.TextSize=10; rName.Font=Enum.Font.GothamBold
		rName.TextXAlignment=Enum.TextXAlignment.Left; rName.ZIndex=66; rName.Parent=btn
		local rStatus=Instance.new("TextLabel"); rStatus.Size=UDim2.new(1,-48,0,12)
		rStatus.Position=UDim2.new(0,44,0,24); rStatus.BackgroundTransparency=1
		rStatus.Text=can and "Can craft" or "Missing resources"
		rStatus.TextColor3=can and Color3.fromRGB(200,200,200) or Color3.fromRGB(100,100,100)
		rStatus.TextSize=8; rStatus.Font=Enum.Font.Gotham
		rStatus.TextXAlignment=Enum.TextXAlignment.Left; rStatus.ZIndex=66; rStatus.Parent=btn
		local selLine=Instance.new("Frame"); selLine.Name="SelLine"
		selLine.Size=UDim2.new(0,2,1,0); selLine.BackgroundColor3=Color3.fromRGB(200,200,200)
		selLine.BorderSizePixel=0; selLine.Visible=false; selLine.ZIndex=67; selLine.Parent=btn
		local ri=idx
		btn.MouseButton1Click:Connect(function()
			playUiSound(UI_CLICK_SOUND_ID, 0.3)
			for _,b in pairs(recipeButtons) do
				local l=b:FindFirstChild("SelLine"); if l then l.Visible=false end
				b.BackgroundColor3=Color3.fromRGB(12,12,12)
			end
			btn.BackgroundColor3=Color3.fromRGB(28,28,28); selLine.Visible=true
			showRecipeDetail(ItemRegistry.Recipes[ri])
		end)
		table.insert(recipeButtons,btn)
	end
	if #(ItemRegistry.Recipes or {})>0 then
		recipeButtons[1].BackgroundColor3=Color3.fromRGB(28,28,28)
		local l=recipeButtons[1]:FindFirstChild("SelLine"); if l then l.Visible=true end
		showRecipeDetail(ItemRegistry.Recipes[1])
	end
end

_G.RefreshCraftUI=function() buildRecipeList() end

if combineBtn then
	combineBtn.MouseButton1Click:Connect(function()
		if not selectedRecipe or not canCraftRecipe(selectedRecipe) then return end
		playUiSound(UI_CRAFT_SOUND_ID, 0.42)
		-- Mirror the craft on the server so its authoritative inventory stays in
		-- sync (otherwise crafted heals would be rejected when used).
		do
			local craftRemote = game:GetService("ReplicatedStorage").HorrorGame.Remotes:FindFirstChild("CraftItem")
			if craftRemote then
				for ri, r in ipairs((ItemRegistry and ItemRegistry.Recipes) or {}) do
					if r == selectedRecipe then craftRemote:FireServer(ri) break end
				end
			end
		end
		for _,ing in ipairs(selectedRecipe.ingredients) do
			local rem=ing.quantity
			for i=GRID_SLOTS,1,-1 do
				local slot=_G.INVENTORY[i]
				if slot and slot.id==ing.id and rem>0 then
					local take=math.min(slot.quantity,rem)
					slot.quantity-=take; rem-=take
					if slot.quantity<=0 then _G.INVENTORY[i]=nil end
				end
			end
		end
		local resultReg=ItemRegistry and ItemRegistry.get(selectedRecipe.result.id)
		local function firstEmptyCraftSlot()
			for ei=1,GRID_SLOTS do if not _G.INVENTORY[ei] then return ei end end
			return nil
		end
		local emptySlot=firstEmptyCraftSlot()
		if resultReg and emptySlot then
			local entry = {}
			for k, v in pairs(resultReg) do entry[k] = v end
			entry.id = selectedRecipe.result.id
			entry.quantity = selectedRecipe.result.quantity
			_G.INVENTORY[emptySlot] = entry
		end
		refreshGrid(); buildRecipeList()
	end)
end

local function switchTab(page)
	currentPage=page
	if pageItems then pageItems.Visible=page=="items" end
	if pageCraft then pageCraft.Visible=page=="craft" end
	if pageSettings then pageSettings.Visible=page=="settings" end
	if page=="craft" then buildRecipeList() end
	if page=="items" then refreshGrid() end
	if page=="settings" and _G.__settingsRefresh then _G.__settingsRefresh() end
	local tabs={items=tabItems,map=tabMap,craft=tabCraft,settings=tabSettings}
	for p,tab in pairs(tabs) do
		if not tab then continue end
		local active=p==page
		tab.BackgroundColor3=active and Color3.fromRGB(50,50,50) or Color3.fromRGB(16,16,16)
		tab.TextColor3=active and Color3.fromRGB(235,235,235) or Color3.fromRGB(85,85,85)
		local line=tab:FindFirstChildOfClass("Frame")
		if line then line.BackgroundColor3=active and Color3.fromRGB(215,215,215) or Color3.fromRGB(28,28,28) end
	end
end

if tabItems then
	tabItems.MouseEnter:Connect(function() playUiSound(UI_HOVER_SOUND_ID, 0.18) end)
	tabItems.MouseButton1Click:Connect(function()
		playUiSound(UI_CLICK_SOUND_ID, 0.3)
		switchTab("items")
	end)
end
if tabCraft then
	tabCraft.MouseEnter:Connect(function() playUiSound(UI_HOVER_SOUND_ID, 0.18) end)
	tabCraft.MouseButton1Click:Connect(function()
		playUiSound(UI_CLICK_SOUND_ID, 0.3)
		-- crafting lives on the full-screen FieldMenu now
		if _G.OpenFieldMenu then _G.OpenFieldMenu("craft") else switchTab("craft") end -- OpenFieldMenu closes this panel
	end)
end
if tabMap then
	tabMap.MouseEnter:Connect(function() playUiSound(UI_HOVER_SOUND_ID, 0.18) end)
	tabMap.MouseButton1Click:Connect(function()
		playUiSound(UI_CLICK_SOUND_ID, 0.3)
		if _G.OpenFieldMenu then _G.OpenFieldMenu("map") end -- OpenFieldMenu closes this panel
	end)
end
if tabSettings then
	tabSettings.MouseEnter:Connect(function() playUiSound(UI_HOVER_SOUND_ID, 0.18) end)
	tabSettings.MouseButton1Click:Connect(function()
		playUiSound(UI_CLICK_SOUND_ID, 0.3)
		switchTab("settings")
	end)
end

-- Unified RE Settings tab: delegates directly to SettingsController (_G.PopulateRESettings)
-- so Tab -> SETTINGS and Hub / F1 SETTINGS share identical RE styling, performance toggles & DataStore saves.
RS.Heartbeat:Connect(function()
	local cam = workspace.CurrentCamera
	if cam and _G.CAM_CFG and _G.CAM_CFG.FOV then
		cam.FieldOfView = _G.CAM_CFG.FOV
	end
end)

if pageSettings then
	-- Preserve FooterS at the bottom, replace static rows with a clean RE ScrollingFrame
	for _, ch in ipairs(pageSettings:GetChildren()) do
		if ch.Name ~= "FooterS" then ch:Destroy() end
	end
	local sScroll = Instance.new("ScrollingFrame")
	sScroll.Name = "RESettingsScroll"
	sScroll.Position = UDim2.new(0, 0, 0, 0)
	sScroll.Size = UDim2.new(1, 0, 1, -26)
	sScroll.BackgroundTransparency = 1
	sScroll.BorderSizePixel = 0
	sScroll.ScrollBarThickness = 3
	sScroll.ScrollBarImageColor3 = Color3.fromRGB(110, 110, 120)
	sScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	sScroll.CanvasSize = UDim2.new()
	sScroll.Parent = pageSettings

	task.spawn(function()
		local t0 = os.clock()
		while not _G.PopulateRESettings and os.clock() - t0 < 10 do
			task.wait(0.05)
		end
		if _G.PopulateRESettings and sScroll.Parent then
			_G.PopulateRESettings(sScroll, true)
		end
	end)
end

local function openInventory()
	if _G.FIELD_MENU_OPEN and _G.CloseFieldMenu then _G.CloseFieldMenu() end
	isOpen=true; _G.INVENTORY_OPEN = true; overlay.Visible=true; panel.Visible=true
	pcall(function() game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.Health, false) end)
	panel.Position=UDim2.new(1,0,0,0)
	TS:Create(panel,TweenInfo.new(0.2,Enum.EasingStyle.Quart,Enum.EasingDirection.Out),{Position=UDim2.new(1,-320,0,0)}):Play()
	UIS.MouseBehavior=Enum.MouseBehavior.Default
	switchTab("items"); selectSlot(1); refreshGrid()
end

local function closeInventory()
	isOpen=false; _G.INVENTORY_OPEN = false
	pcall(function() game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.Health, false) end) -- Roblox's bar stays off: the RE health display only
	TS:Create(panel,TweenInfo.new(0.15,Enum.EasingStyle.Quart,Enum.EasingDirection.In),{Position=UDim2.new(1,0,0,0)}):Play()
	task.delay(0.15,function() overlay.Visible=false; panel.Visible=false end)
	UIS.MouseBehavior=Enum.MouseBehavior.LockCenter
end

local _isDead_inv = false

local _remotes_inv = game:GetService("ReplicatedStorage")
    :WaitForChild("HorrorGame", 10):WaitForChild("Remotes", 10)
_remotes_inv:WaitForChild("PlayerDied", 10).OnClientEvent:Connect(function()
    _isDead_inv = true
    if isOpen then closeInventory() end
end)
_remotes_inv:WaitForChild("PlayerRespawned", 10).OnClientEvent:Connect(function()
    _isDead_inv = false
end)
game:GetService("Players").LocalPlayer.CharacterAdded:Connect(function()
    _isDead_inv = false
end)

local Keybinds = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Keybinds")) -- Settings > CONTROLS
UIS.InputBegan:Connect(function(inp, gp)
    if Keybinds.is(inp, "Inventory") then
        if _isDead_inv         then return end
        if _G.OVERLAY_OPEN     then return end -- file reader / inspect / safe / shop is up
        if _G.IS_RELOADING     then return end
        if isOpen then
            closeInventory()
        else
            openInventory()
        end
    end
end)

_G.WEAPON_HOTKEYS = _G.WEAPON_HOTKEYS or {}

local slotHotkeyMap = {}

local NUMBER_KEYCODES = {
	[Enum.KeyCode.One]   = 1,
	[Enum.KeyCode.Two]   = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four]  = 4,
	[Enum.KeyCode.Five]  = 5,
	[Enum.KeyCode.Six]   = 6,
	[Enum.KeyCode.Seven] = 7,
	[Enum.KeyCode.Eight] = 8,
}

local function getHotkeyBadge(slot)
	return slot:FindFirstChild("HotkeyBadge")
end

local function createHotkeyBadge(slot)
	local existing = getHotkeyBadge(slot)
	if existing then return existing end
	local badge = Instance.new("TextLabel")
	badge.Name = "HotkeyBadge"
	badge.Size = UDim2.new(0, 14, 0, 14)
	badge.Position = UDim2.new(1, -2, 0, 2)
	badge.AnchorPoint = Vector2.new(1, 0)
	badge.BackgroundColor3 = Color3.fromRGB(60,60,60)
	badge.BorderColor3 = Color3.fromRGB(160,160,160)
	badge.BorderSizePixel = 1
	badge.Font = Enum.Font.GothamBold
	badge.TextSize = 9
	badge.TextColor3 = Color3.fromRGB(235,235,235)
	badge.Text = ""
	badge.ZIndex = 90
	badge.Visible = false
	badge.Parent = slot
	return badge
end

local function updateHotkeyBadge(slotIdx)
	if not grid then return end
	local slot = grid:FindFirstChild("Slot" .. slotIdx)
	if not slot then return end
	local badge = createHotkeyBadge(slot)
	local keyNum = slotHotkeyMap[slotIdx]
	if keyNum then
		badge.Text = tostring(keyNum)
		badge.Visible = true
	else
		badge.Text = ""
		badge.Visible = false
	end
end

local function assignHotkey(numKey, slotIdx)

	for si, k in pairs(slotHotkeyMap) do
		if k == numKey then
			slotHotkeyMap[si] = nil
			updateHotkeyBadge(si)

			_G.WEAPON_HOTKEYS[numKey] = nil
		end
	end

	slotHotkeyMap[slotIdx] = numKey
	_G.WEAPON_HOTKEYS[numKey] = slotIdx
	updateHotkeyBadge(slotIdx)
	print("[Hotkey] Slot " .. slotIdx .. " assigned to key " .. numKey)
end
_G.AssignWeaponHotkey = assignHotkey

_syncHotkeysAfterSwap = function(fromIdx, toIdx)
	local kFrom = slotHotkeyMap[fromIdx]
	local kTo = slotHotkeyMap[toIdx]
	slotHotkeyMap[fromIdx] = kTo
	slotHotkeyMap[toIdx] = kFrom
	if kFrom then _G.WEAPON_HOTKEYS[kFrom] = toIdx end
	if kTo then _G.WEAPON_HOTKEYS[kTo] = fromIdx end
	updateHotkeyBadge(fromIdx)
	updateHotkeyBadge(toIdx)
end

_syncHotkeysAfterDiscard = function(slotIdx)
	local k = slotHotkeyMap[slotIdx]
	if k then
		slotHotkeyMap[slotIdx] = nil
		if _G.WEAPON_HOTKEYS[k] == slotIdx then
			_G.WEAPON_HOTKEYS[k] = nil
		end
		updateHotkeyBadge(slotIdx)
	end
end

-- Clears every weapon hotkey (used when the server replaces the inventory).
_G.ResetWeaponHotkeys = function()
	for si in pairs(slotHotkeyMap) do
		slotHotkeyMap[si] = nil
		updateHotkeyBadge(si)
	end
	for k in pairs(_G.WEAPON_HOTKEYS) do _G.WEAPON_HOTKEYS[k] = nil end
end

local hoveredSlot = nil

if grid then
	for i=1,GRID_SLOTS do
		local slot = grid:FindFirstChild("Slot" .. i)
		if not slot then continue end
		createHotkeyBadge(slot)
		local idx = i
		slot.MouseEnter:Connect(function()
			hoveredSlot = idx
		end)
		slot.MouseLeave:Connect(function()
			if hoveredSlot == idx then
				hoveredSlot = nil
			end
		end)
	end
end

UIS.InputBegan:Connect(function(inp, gp)
	if not isOpen then return end
	if gp then return end
	if hoveredSlot == nil then return end
	local numKey = NUMBER_KEYCODES[inp.KeyCode]
	if not numKey then return end
	local item = _G.INVENTORY[hoveredSlot]
	if not item or item.isWeapon ~= true then return end
	assignHotkey(numKey, hoveredSlot)
end)

local origOpen = openInventory
openInventory = function()
	origOpen()
	for i=1,GRID_SLOTS do
		updateHotkeyBadge(i)
	end
end

-- Expose a function for the main menu to open directly to settings
_G.OpenInventoryToSettings = function()
	openInventory()
	switchTab("settings")
end

-- used by the FieldMenu (ITEMS tab, Tab key)
_G.OpenInventory = function(page)
	if not isOpen then openInventory() end
	switchTab(page or "items")
end
_G.CloseInventory = function()
	if isOpen then closeInventory() end
end
_G.IsInventoryOpen = function() return isOpen end

-- Dynamic slot expansion (Expanded Pack Game Pass: 15 -> 23 slots)
local function wireExtraSlot(i)
	if not grid then return end
	local slot = grid:FindFirstChild("Slot" .. i)
	if not slot or slot:GetAttribute("ExtraWired") then return end
	slot:SetAttribute("ExtraWired", true)
	local idx = i
	slot.InputBegan:Connect(function(inp)
		if inp.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
		playUiSound(UI_CLICK_SOUND_ID, 0.32)
		selectSlot(idx)
		local item = _G.INVENTORY[idx]; if not item then return end
		dragState.active = true; dragState.fromSlot = idx
		setSlotVisual(floatingIcon, item, item.icon, { aspect = 1 })
		floatingIcon.Position = UDim2.fromOffset(inp.Position.X, inp.Position.Y)
		floatingIcon.Visible = true
		local ic = slot:FindFirstChild("Icon"); if ic then ic.ImageTransparency = 0.6 end
	end)
	slot.MouseEnter:Connect(function()
		hoveredSlot = idx
		if idx == selectedSlot then return end
		playUiSound(UI_HOVER_SOUND_ID, 0.2)
		TS:Create(slot, TweenInfo.new(0.08), { BackgroundColor3 = Color3.fromRGB(30, 30, 30) }):Play()
	end)
	slot.MouseLeave:Connect(function()
		if hoveredSlot == idx then hoveredSlot = nil end
		if idx == selectedSlot then return end
		TS:Create(slot, TweenInfo.new(0.08), { BackgroundColor3 = C_N }):Play()
	end)
	createHotkeyBadge(slot)
end

local function syncDynamicSlots()
	local want = tonumber(player:GetAttribute("InventorySlots")) or _G.INVENTORY_SLOTS or 15
	if want ~= GRID_SLOTS then
		local prev = GRID_SLOTS
		_G.INVENTORY_SLOTS = want
		GRID_SLOTS = want
		buildInventorySlots()
		for i = prev + 1, GRID_SLOTS do wireExtraSlot(i) end
		refreshGrid()
	end
end
player:GetAttributeChangedSignal("InventorySlots"):Connect(syncDynamicSlots)
task.defer(syncDynamicSlots)

-- Health strip removed from Tab inventory per design (no visible health when pressing Tab)
if pageItems then
	local oldEcg = pageItems:FindFirstChild("ECG_HealthStrip")
	if oldEcg then oldEcg:Destroy() end
end
