local gui       = script.Parent
local uiScale   = gui:FindFirstChildOfClass("UIScale")
if not uiScale then
    uiScale = Instance.new("UIScale")
    uiScale.Name = "ResponsiveScale"
    uiScale.Parent = gui
end

local BASE_HEIGHT = 768 
local MIN_SCALE   = 0.65
local MAX_SCALE   = 1.6

local function updateScale()
    local vp = workspace.CurrentCamera.ViewportSize
    if vp.Y <= 0 then return end
    local scale = vp.Y / BASE_HEIGHT
    uiScale.Scale = math.clamp(scale, MIN_SCALE, MAX_SCALE)
end

updateScale()

-- Connect to viewport size changes (only once — no memory leak)
local function connectCamera(camera)
    camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
end

if workspace.CurrentCamera then
    connectCamera(workspace.CurrentCamera)
end

-- Handle camera changes (e.g., respawn) by reconnecting
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
    if workspace.CurrentCamera then
        connectCamera(workspace.CurrentCamera)
        updateScale()
    end
end)
