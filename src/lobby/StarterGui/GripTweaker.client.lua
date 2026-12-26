-- dev tool (F7): Studio only, never in the live game (G is the melee grab)
if not game:GetService("RunService"):IsStudio() then return end
-- this script re-runs on every respawn but its GripTweakerGui survives (ResetOnSpawn = false): drop the old copy, whose script is gone
do local pg = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui"); local old = pg and pg:FindFirstChild("GripTweakerGui"); if old then old:Destroy() end end
local UIS = game:GetService("UserInputService")
local Players = game:GetService("Players")
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "GripTweakerGui"; gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true; gui.DisplayOrder = 99
gui.Parent = player.PlayerGui

local panel = Instance.new("Frame")
panel.Size = UDim2.new(0, 230, 0, 370)
panel.Position = UDim2.new(0, 16, 0.5, -185)
panel.BackgroundColor3 = Color3.fromRGB(10,10,14)
panel.BorderColor3 = Color3.fromRGB(60,60,80); panel.BorderSizePixel = 1
panel.Visible = false; panel.Parent = gui

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1,0,0,22); title.BackgroundColor3 = Color3.fromRGB(30,30,50)
title.BorderSizePixel = 0; title.Text = "GRIP TWEAKER  [G]"
title.TextColor3 = Color3.fromRGB(180,185,220); title.TextSize = 10
title.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold); title.Parent = panel

local vals  = {posX=0,posY=0,posZ=0,rotX=0,rotY=0,rotZ=0}
local MINS  = {posX=-1,posY=-1,posZ=-1,rotX=-180,rotY=-180,rotZ=-180}
local MAXS  = {posX=1,posY=1,posZ=1,rotX=180,rotY=180,rotZ=180}
local STEP  = {posX=0.01,posY=0.01,posZ=0.01,rotX=1,rotY=1,rotZ=1}
local STEPF = {posX=0.001,posY=0.001,posZ=0.001,rotX=0.1,rotY=0.1,rotZ=0.1}

local sliderInfo = {}
local dragging = nil
local dragStartX, dragStartVal

local function isShift()
    return UIS:IsKeyDown(Enum.KeyCode.LeftShift) or UIS:IsKeyDown(Enum.KeyCode.RightShift)
end

local function notify()
    _G.WEAPON_GRIP_TWEAK = {
        posX=vals.posX,posY=vals.posY,posZ=vals.posZ,
        rotX=vals.rotX,rotY=vals.rotY,rotZ=vals.rotZ,
    }
    if _G.RefreshWeaponGrip then _G.RefreshWeaponGrip() end
end

local function clampVal(key, v)
    return math.clamp(v, MINS[key], MAXS[key])
end

local function fmtVal(key, v)
    if key:sub(1,3) == "pos" then
        return string.format("%.3f", v)
    else
        return string.format("%.1f°", v)
    end
end

local function updateSlider(key, v)
    vals[key] = clampVal(key, v)
    local info = sliderInfo[key]
    if not info then return end
    local t = (vals[key] - MINS[key]) / (MAXS[key] - MINS[key])
    info.fill.Size = UDim2.new(t, 0, 1, 0)
    info.knob.Position = UDim2.new(t, -5, 0.5, -5)
    info.valLbl.Text = fmtVal(key, vals[key])
    notify()
end

local ROW_H = 52

local function makeRow(key, labelText, yPos)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1,-8,0,ROW_H); row.Position = UDim2.new(0,4,0,yPos)
    row.BackgroundColor3 = Color3.fromRGB(14,14,20)
    row.BorderColor3 = Color3.fromRGB(40,40,55); row.BorderSizePixel = 1; row.Parent = panel

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(0,70,0,14); lbl.Position = UDim2.new(0,6,0,4)
    lbl.BackgroundTransparency=1; lbl.Text=labelText
    lbl.TextColor3=Color3.fromRGB(140,145,170); lbl.TextSize=9
    lbl.Font=Enum.Font.Code; lbl.TextXAlignment=Enum.TextXAlignment.Left; lbl.Parent=row

    local valLbl = Instance.new("TextLabel")
    valLbl.Size=UDim2.new(0,60,0,14); valLbl.Position=UDim2.new(1,-64,0,4)
    valLbl.BackgroundTransparency=1; valLbl.Text="0.000"
    valLbl.TextColor3=Color3.fromRGB(230,220,140); valLbl.TextSize=9
    valLbl.Font=Enum.Font.Code; valLbl.TextXAlignment=Enum.TextXAlignment.Right; valLbl.Parent=row

    local track = Instance.new("Frame")
    track.Size = UDim2.new(1,-12,0,10)
    track.Position = UDim2.new(0,6,0,22)
    track.BackgroundColor3 = Color3.fromRGB(25,25,35)
    track.BorderColor3 = Color3.fromRGB(50,50,65); track.BorderSizePixel = 1
    track.Parent = row

    local fill = Instance.new("Frame")
    fill.Size = UDim2.new(0.5,0,1,0)
    fill.BackgroundColor3 = Color3.fromRGB(80,90,160)
    fill.BorderSizePixel = 0; fill.Parent = track

    local knob = Instance.new("Frame")
    knob.Size = UDim2.new(0,10,0,10)
    knob.Position = UDim2.new(0.5,-5,0.5,-5)
    knob.BackgroundColor3 = Color3.fromRGB(180,185,220)
    knob.BorderColor3 = Color3.fromRGB(100,105,150); knob.BorderSizePixel = 1
    knob.ZIndex = 3; knob.Parent = track

    sliderInfo[key] = {fill=fill, knob=knob, valLbl=valLbl, track=track}

    local hint = Instance.new("TextLabel")
    hint.Size=UDim2.new(1,0,0,9); hint.Position=UDim2.new(0,6,0,34)
    hint.BackgroundTransparency=1; hint.Text="SHIFT = Add 0.1"
    hint.TextColor3=Color3.fromRGB(70,72,90); hint.TextSize=7
    hint.Font=Enum.Font.Code; hint.TextXAlignment=Enum.TextXAlignment.Left; hint.Parent=row

    local minus = Instance.new("TextButton")
    minus.Size=UDim2.new(0,28,0,14); minus.Position=UDim2.new(1,-94,0,35)
    minus.BackgroundColor3=Color3.fromRGB(20,20,30); minus.BorderColor3=Color3.fromRGB(60,60,80)
    minus.BorderSizePixel=1; minus.Text="−"; minus.TextColor3=Color3.fromRGB(200,200,220)
    minus.TextSize=12; minus.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold); minus.Parent=row

    local plus = Instance.new("TextButton")
    plus.Size=UDim2.new(0,28,0,14); plus.Position=UDim2.new(1,-62,0,35)
    plus.BackgroundColor3=Color3.fromRGB(20,20,30); plus.BorderColor3=Color3.fromRGB(60,60,80)
    plus.BorderSizePixel=1; plus.Text="+"; plus.TextColor3=Color3.fromRGB(200,200,220)
    plus.TextSize=12; plus.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold); plus.Parent=row

    local reset = Instance.new("TextButton")
    reset.Size=UDim2.new(0,28,0,14); reset.Position=UDim2.new(1,-30,0,35)
    reset.BackgroundColor3=Color3.fromRGB(20,20,30); reset.BorderColor3=Color3.fromRGB(60,60,80)
    reset.BorderSizePixel=1; reset.Text="0"; reset.TextColor3=Color3.fromRGB(160,160,180)
    reset.TextSize=9; reset.FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold); reset.Parent=row

    minus.MouseButton1Click:Connect(function()
        local s = isShift() and STEPF[key] or STEP[key]
        updateSlider(key, vals[key] - s)
    end)
    plus.MouseButton1Click:Connect(function()
        local s = isShift() and STEPF[key] or STEP[key]
        updateSlider(key, vals[key] + s)
    end)
    reset.MouseButton1Click:Connect(function() updateSlider(key, 0) end)

    local function startDrag(x)
        dragging = key; dragStartX = x; dragStartVal = vals[key]
    end
    track.InputBegan:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 then
            local rel = math.clamp((inp.Position.X - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
            updateSlider(key, MINS[key] + rel * (MAXS[key] - MINS[key]))
            startDrag(inp.Position.X)
        end
    end)
    knob.InputBegan:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 then startDrag(inp.Position.X) end
    end)

    updateSlider(key, 0)
end

makeRow("posX","Pos X",26)
makeRow("posY","Pos Y",82)
makeRow("posZ","Pos Z",138)
makeRow("rotX","Rot X",194)
makeRow("rotY","Rot Y",250)
makeRow("rotZ","Rot Z",306)

local printBtn = Instance.new("TextButton")
printBtn.Size=UDim2.new(1,-8,0,22); printBtn.Position=UDim2.new(0,4,0,362)
printBtn.BackgroundColor3=Color3.fromRGB(20,40,20)
printBtn.BorderColor3=Color3.fromRGB(60,120,60); printBtn.BorderSizePixel=1
printBtn.Text="COPY VALUES TO OUTPUT"; printBtn.TextColor3=Color3.fromRGB(140,220,140)
printBtn.TextSize=9; printBtn.Font=Enum.Font.Code; printBtn.Parent=panel
printBtn.MouseButton1Click:Connect(function()
    print(string.format(
        "gripPosX=%.3f, gripPosY=%.3f, gripPosZ=%.3f, gripRotX=%.1f, gripRotY=%.1f, gripRotZ=%.1f",
        vals.posX,vals.posY,vals.posZ,vals.rotX,vals.rotY,vals.rotZ))
end)

UIS.InputChanged:Connect(function(inp)
    if not dragging then return end
    if inp.UserInputType ~= Enum.UserInputType.MouseMovement then return end
    local key = dragging
    local info = sliderInfo[key]
    local trackAbs = info.track.AbsoluteSize.X
    if trackAbs == 0 then return end
    local dx = inp.Position.X - dragStartX
    updateSlider(key, dragStartVal + (dx / trackAbs) * (MAXS[key] - MINS[key]))
end)
UIS.InputEnded:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseButton1 then dragging = nil end
end)

UIS.InputBegan:Connect(function(inp,gp)
    if gp then return end
    if inp.KeyCode==Enum.KeyCode.F7 then
        panel.Visible=not panel.Visible
        if panel.Visible then
            UIS.MouseBehavior=Enum.MouseBehavior.Default
        else
            UIS.MouseBehavior=Enum.MouseBehavior.LockCenter
        end
    end
end)
