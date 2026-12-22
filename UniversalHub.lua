--[[
    UNIVERSAL HUB | RAYFIELD-STYLE PORT
    Arceus X v5 UI Library
    Version: 1.1.0

    IMPORTANT:
    1) Upload UniversalHub.png to the same public GitHub repository as this file.
    2) Replace YOUR_USERNAME/YOUR_REPOSITORY in LOGO_URL below.
    3) Add this file's raw GitHub URL in the Arceus X Extensions page.

    The documented Arceus X library uses a sequential control list. This script
    uses section-title buttons instead of unsupported native tab methods.
]]

local LIBRARY_URL = "https://raw.githubusercontent.com/SPDM-Team/ArceusX-V3-Scripts/main/ArceusUI.lua"
local LOGO_URL = "https://raw.githubusercontent.com/waveexecutors/UniversalArceus/refs/heads/main/UniversalHub.png"
local HUB_TITLE = "Universal Hub <font color='rgb(255,70,190)'>|</font> Rayfield Port"

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local TeleportService = game:GetService("TeleportService")

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

-- Load the official Arceus X UI library.
local libraryLoader = loadstring(game:HttpGet(LIBRARY_URL))
assert(type(libraryLoader) == "function", "Could not load the Arceus X UI library")
local ArceusUI = libraryLoader()
assert(ArceusUI, "Arceus X UI library returned nil")

-- Name and icon: both are documented Arceus X UI library methods.
ArceusUI:SetTitle(HUB_TITLE)
pcall(function()
    ArceusUI:SetLogo("UniversalHub.png", LOGO_URL)
end)

local Character, Humanoid, Root
local ToggleState = {}
local ToggleCleanup = {}
local Saved = {}
local RuntimeConnections = {}
local PlayerHighlights = {}
local PlayerNameTags = {}
local VisualObjects = {}
local OverlayGui
local OverlayLabels = {}

local function refreshCharacter()
    Character = LocalPlayer.Character
    Humanoid = Character and Character:FindFirstChildOfClass("Humanoid") or nil
    Root = Character and Character:FindFirstChild("HumanoidRootPart") or nil
    return Character, Humanoid, Root
end

refreshCharacter()

local function safeSet(object, property, value)
    if object then
        pcall(function()
            object[property] = value
        end)
    end
end

local function addSection(title)
    ArceusUI:AddButton("━━ " .. title .. " ━━", function() end)
end

local function addButton(title, callback)
    ArceusUI:AddButton(title, function(...)
        local ok, err = pcall(callback, ...)
        if not ok then warn("[Universal Hub] " .. title .. ": " .. tostring(err)) end
    end)
end

local function addToggle(title, callback)
    ToggleState[title] = false
    ArceusUI:AddToggle(title, function(enabled)
        ToggleState[title] = enabled
        if not enabled and ToggleCleanup[title] then
            pcall(ToggleCleanup[title])
            ToggleCleanup[title] = nil
        end
        local ok, result = pcall(callback, enabled)
        if not ok then
            warn("[Universal Hub] " .. title .. ": " .. tostring(result))
        elseif type(result) == "function" then
            ToggleCleanup[title] = result
        end
    end, false)
end

local function addNumber(title, startValue, step, minValue, maxValue, callback)
    ArceusUI:AddUpDown(title, function(value)
        local ok, err = pcall(callback, value)
        if not ok then warn("[Universal Hub] " .. title .. ": " .. tostring(err)) end
    end, startValue, step, minValue, maxValue)
end

local function propertyToggle(title, property, enabledValue)
    local oldValue
    local oldHumanoid
    addToggle(title, function(enabled)
        refreshCharacter()
        if not Humanoid then return end
        if enabled then
            oldHumanoid = Humanoid
            local ok, value = pcall(function() return Humanoid[property] end)
            if ok then
                oldValue = value
                safeSet(Humanoid, property, enabledValue)
            end
        elseif oldHumanoid and oldValue ~= nil then
            safeSet(oldHumanoid, property, oldValue)
            oldHumanoid, oldValue = nil, nil
        end
    end)
end

local function stateToggle(title, stateType, enabled)
    local oldEnabled = true
    addToggle(title, function(on)
        refreshCharacter()
        if not Humanoid then return end
        if on then
            local ok, value = pcall(function()
                return Humanoid:GetStateEnabled(stateType)
            end)
            oldEnabled = ok and value or true
            Humanoid:SetStateEnabled(stateType, enabled)
        else
            Humanoid:SetStateEnabled(stateType, oldEnabled)
        end
    end)
end

local function saveAndSetLighting(title, property, value)
    local oldValue
    addToggle(title, function(on)
        if on then
            local ok, current = pcall(function() return Lighting[property] end)
            if ok then
                oldValue = current
                safeSet(Lighting, property, value)
            end
        elseif oldValue ~= nil then
            safeSet(Lighting, property, oldValue)
            oldValue = nil
        end
    end)
end

local function setLocalTransparency(root, transparency, storeKey)
    local saved = Saved[storeKey] or {}
    Saved[storeKey] = saved
    if not root then return end
    for _, item in ipairs(root:GetDescendants()) do
        if item:IsA("BasePart") then
            if saved[item] == nil then saved[item] = item.LocalTransparencyModifier end
            item.LocalTransparencyModifier = transparency
        end
    end
end

local function restoreLocalTransparency(storeKey)
    local saved = Saved[storeKey]
    if not saved then return end
    for item, value in pairs(saved) do
        if item and item.Parent then
            safeSet(item, "LocalTransparencyModifier", value)
        end
    end
    Saved[storeKey] = nil
end

local function setDescendantEnabled(root, className, enabled, storeKey)
    local saved = Saved[storeKey] or {}
    Saved[storeKey] = saved
    if not root then return end
    for _, item in ipairs(root:GetDescendants()) do
        if item:IsA(className) then
            if saved[item] == nil then saved[item] = item.Enabled end
            item.Enabled = enabled
        end
    end
end

local function restoreDescendantEnabled(storeKey)
    local saved = Saved[storeKey]
    if not saved then return end
    for item, value in pairs(saved) do
        if item and item.Parent then safeSet(item, "Enabled", value) end
    end
    Saved[storeKey] = nil
end

local function createOverlay()
    if OverlayGui and OverlayGui.Parent then return end
    local parent
    pcall(function() parent = ArceusUI:Parent() end)
    if not parent or not parent:IsA("ScreenGui") then
        local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
        if not playerGui then return end
        local screen = Instance.new("ScreenGui")
        screen.Name = "UniversalHubOverlayScreen"
        screen.ResetOnSpawn = false
        screen.IgnoreGuiInset = true
        screen.Parent = playerGui
        parent = screen
    end

    -- Parent a transparent Frame inside the existing UI ScreenGui.
    -- ArceusUI:Parent() returns the library's ScreenGui, not a PlayerGui.
    OverlayGui = Instance.new("Frame")
    OverlayGui.Name = "UniversalHubOverlay"
    OverlayGui.BackgroundTransparency = 1
    OverlayGui.BorderSizePixel = 0
    OverlayGui.Size = UDim2.fromScale(1, 1)
    OverlayGui.Parent = parent

    local function makeLabel(name, y)
        local label = Instance.new("TextLabel")
        label.Name = name
        label.BackgroundColor3 = Color3.fromRGB(18, 18, 24)
        label.BackgroundTransparency = 0.2
        label.BorderSizePixel = 0
        label.Position = UDim2.new(0, 12, 0, y)
        label.Size = UDim2.new(0, 220, 0, 26)
        label.Font = Enum.Font.GothamSemibold
        label.TextColor3 = Color3.fromRGB(245, 245, 250)
        label.TextSize = 13
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.Visible = false
        label.Parent = OverlayGui
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 6)
        corner.Parent = label
        return label
    end

    OverlayLabels.FPS = makeLabel("FPS", 12)
    OverlayLabels.Coordinates = makeLabel("Coordinates", 42)
end

local function getPlayerHead(player)
    local char = player.Character
    return char and (char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart"))
end

local function addPlayerHighlight(player)
    if player == LocalPlayer or PlayerHighlights[player] then return end
    local char = player.Character
    if not char then return end
    local highlight = Instance.new("Highlight")
    highlight.Name = "UniversalHubHighlight"
    highlight.Adornee = char
    highlight.FillColor = Color3.fromRGB(255, 65, 180)
    highlight.OutlineColor = Color3.fromRGB(190, 110, 255)
    highlight.FillTransparency = 0.72
    highlight.OutlineTransparency = 0
    highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    highlight.Parent = char
    PlayerHighlights[player] = highlight
end

local function clearHighlights()
    for player, object in pairs(PlayerHighlights) do
        if object then object:Destroy() end
        PlayerHighlights[player] = nil
    end
end

local function addNameTag(player)
    if player == LocalPlayer or PlayerNameTags[player] then return end
    local head = getPlayerHead(player)
    if not head then return end
    local gui = Instance.new("BillboardGui")
    gui.Name = "UniversalHubNameTag"
    gui.Adornee = head
    gui.Size = UDim2.fromOffset(150, 24)
    gui.StudsOffset = Vector3.new(0, 2.6, 0)
    gui.AlwaysOnTop = true
    gui.Parent = head

    local label = Instance.new("TextLabel")
    label.BackgroundTransparency = 1
    label.Size = UDim2.fromScale(1, 1)
    label.Font = Enum.Font.GothamBold
    label.TextSize = 12
    label.TextColor3 = Color3.fromRGB(255, 255, 255)
    label.TextStrokeTransparency = 0.35
    label.Text = player.DisplayName
    label.Parent = gui
    PlayerNameTags[player] = gui
end

local function clearNameTags()
    for player, object in pairs(PlayerNameTags) do
        if object then object:Destroy() end
        PlayerNameTags[player] = nil
    end
end

local function refreshPlayerVisuals()
    if ToggleState["Player Highlight ESP"] then
        clearHighlights()
        for _, player in ipairs(Players:GetPlayers()) do addPlayerHighlight(player) end
    end
    if ToggleState["Player Name ESP"] then
        clearNameTags()
        for _, player in ipairs(Players:GetPlayers()) do addNameTag(player) end
    end
end

-- PLAYER / HUMANOID FEATURES (18)
addSection("PLAYER")
propertyToggle("WalkSpeed Override", "WalkSpeed", 28)                         -- 1
propertyToggle("Sprint Speed", "WalkSpeed", 36)                              -- 2
propertyToggle("Slow Walk", "WalkSpeed", 8)                                  -- 3
propertyToggle("JumpPower Boost", "JumpPower", 75)                           -- 4
propertyToggle("Super Jump Power", "JumpPower", 120)                         -- 5
propertyToggle("Jump Height Boost", "JumpHeight", 14)                        -- 6
propertyToggle("R15 Hip Height Boost", "HipHeight", 3)                       -- 7
propertyToggle("Auto Rotate", "AutoRotate", true)                            -- 8
stateToggle("Disable Jumping", Enum.HumanoidStateType.Jumping, false)          -- 9
stateToggle("Disable Seated", Enum.HumanoidStateType.Seated, false)            -- 10
stateToggle("Disable Ragdoll", Enum.HumanoidStateType.Ragdoll, false)          -- 11
stateToggle("Disable Falling Down", Enum.HumanoidStateType.FallingDown, false) -- 12
stateToggle("Disable Swimming", Enum.HumanoidStateType.Swimming, false)        -- 13
stateToggle("Disable Climbing", Enum.HumanoidStateType.Climbing, false)       -- 14
propertyToggle("Disable Platform Stand", "PlatformStand", false)              -- 15

local gravityOriginal
addToggle("Low Gravity", function(on)                                         -- 16
    if on then gravityOriginal = workspace.Gravity; workspace.Gravity = 85
    elseif gravityOriginal then workspace.Gravity = gravityOriginal; gravityOriginal = nil end
end)
local highGravityOriginal
addToggle("High Gravity", function(on)                                        -- 17
    if on then highGravityOriginal = workspace.Gravity; workspace.Gravity = 260
    elseif highGravityOriginal then workspace.Gravity = highGravityOriginal; highGravityOriginal = nil end
end)

local autoJumpConnection
addToggle("Auto Jump", function(on)                                            -- 18
    if autoJumpConnection then autoJumpConnection:Disconnect(); autoJumpConnection = nil end
    if on then
        local lastJump = 0
        autoJumpConnection = RunService.Heartbeat:Connect(function()
            refreshCharacter()
            if Humanoid and os.clock() - lastJump >= 0.85 then
                Humanoid.Jump = true
                lastJump = os.clock()
            end
        end)
        return function() if autoJumpConnection then autoJumpConnection:Disconnect(); autoJumpConnection = nil end end
    end
end)

-- MOVEMENT FEATURES (8)
addSection("MOVEMENT")
local infiniteJumpConnection
addToggle("Infinite Jump", function(on)                                      -- 19
    if infiniteJumpConnection then infiniteJumpConnection:Disconnect(); infiniteJumpConnection = nil end
    if on then
        infiniteJumpConnection = UserInputService.JumpRequest:Connect(function()
            refreshCharacter()
            if Humanoid then Humanoid:ChangeState(Enum.HumanoidStateType.Jumping) end
        end)
        return function() if infiniteJumpConnection then infiniteJumpConnection:Disconnect(); infiniteJumpConnection = nil end end
    end
end)

local noclipConnection
local noclipSaved = {}
local function restoreNoclip()
    for part, value in pairs(noclipSaved) do
        if part and part.Parent then safeSet(part, "CanCollide", value) end
    end
    table.clear(noclipSaved)
end
addToggle("Noclip", function(on)                                             -- 20
    if noclipConnection then noclipConnection:Disconnect(); noclipConnection = nil end
    if on then
        noclipConnection = RunService.Stepped:Connect(function()
            refreshCharacter()
            if not Character then return end
            for _, part in ipairs(Character:GetDescendants()) do
                if part:IsA("BasePart") then
                    if noclipSaved[part] == nil then noclipSaved[part] = part.CanCollide end
                    part.CanCollide = false
                end
            end
        end)
        return function()
            if noclipConnection then noclipConnection:Disconnect(); noclipConnection = nil end
            restoreNoclip()
        end
    else
        restoreNoclip()
    end
end)

local flyConnection
local flySpeed = 45
addNumber("Fly Speed", 45, 5, 10, 150, function(value) flySpeed = value end)
addToggle("Fly", function(on)                                                -- 21
    if flyConnection then flyConnection:Disconnect(); flyConnection = nil end
    if on then
        flyConnection = RunService.Heartbeat:Connect(function()
            refreshCharacter()
            if not Root or not Humanoid then return end
            local vertical = 0
            if UserInputService:IsKeyDown(Enum.KeyCode.Space) or Humanoid.Jump then vertical += 1 end
            if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then vertical -= 1 end
            local direction = Humanoid.MoveDirection
            Root.AssemblyLinearVelocity = Vector3.new(
                direction.X * flySpeed,
                vertical * flySpeed,
                direction.Z * flySpeed
            )
        end)
        return function() if flyConnection then flyConnection:Disconnect(); flyConnection = nil end end
    end
end)

local sprintOldSpeed
addToggle("Hold Sprint Mode", function(on)                                    -- 22
    refreshCharacter()
    if not Humanoid then return end
    if on then sprintOldSpeed = Humanoid.WalkSpeed; Humanoid.WalkSpeed = 30
    elseif sprintOldSpeed then Humanoid.WalkSpeed = sprintOldSpeed; sprintOldSpeed = nil end
end)

propertyToggle("High WalkSpeed 2", "WalkSpeed", 45)                           -- 23
propertyToggle("Precision WalkSpeed", "WalkSpeed", 20)                        -- 24
addToggle("Freeze Character", function(on)                                   -- 25
    refreshCharacter()
    if not Humanoid then return end
    if on then
        Saved.FreezeWalk = Humanoid.WalkSpeed
        Saved.FreezeJump = Humanoid.JumpPower
        Humanoid.WalkSpeed = 0
        Humanoid.JumpPower = 0
    else
        if Saved.FreezeWalk then Humanoid.WalkSpeed = Saved.FreezeWalk end
        if Saved.FreezeJump then Humanoid.JumpPower = Saved.FreezeJump end
        Saved.FreezeWalk, Saved.FreezeJump = nil, nil
    end
end)

addToggle("Air Control Assist", function(on)                                 -- 26
    refreshCharacter()
    if Humanoid then Humanoid.UseJumpPower = on end
end)

-- CHARACTER VISUAL FEATURES (8)
addSection("CHARACTER")
addToggle("Local Invisibility", function(on)                                 -- 27
    if on then setLocalTransparency(Character, 1, "Invisible")
    else restoreLocalTransparency("Invisible") end
end)
addToggle("Ghost Character", function(on)                                    -- 28
    if on then setLocalTransparency(Character, 0.55, "Ghost")
    else restoreLocalTransparency("Ghost") end
end)
addToggle("Hide Accessories", function(on)                                   -- 29
    refreshCharacter()
    if on then
        local saved = Saved.Accessories or {}; Saved.Accessories = saved
        if Character then
            for _, item in ipairs(Character:GetChildren()) do
                if item:IsA("Accessory") then
                    for _, part in ipairs(item:GetDescendants()) do
                        if part:IsA("BasePart") then
                            if saved[part] == nil then saved[part] = part.LocalTransparencyModifier end
                            part.LocalTransparencyModifier = 1
                        end
                    end
                end
            end
        end
    else restoreLocalTransparency("Accessories") end
end)
addToggle("Hide Face Decals", function(on)                                   -- 30
    refreshCharacter()
    if not Character then return end
    if on then
        local saved = Saved.FaceDecals or {}; Saved.FaceDecals = saved
        for _, item in ipairs(Character:GetDescendants()) do
            if item:IsA("Decal") and item.Name:lower() == "face" then
                saved[item] = item.Transparency
                item.Transparency = 1
            end
        end
    else
        local saved = Saved.FaceDecals or {}
        for item, value in pairs(saved) do if item and item.Parent then item.Transparency = value end end
        Saved.FaceDecals = nil
    end
end)
addToggle("Hide Equipped Tool", function(on)                                 -- 31
    refreshCharacter()
    if not Character then return end
    if on then
        local saved = Saved.Tools or {}; Saved.Tools = saved
        for _, item in ipairs(Character:GetChildren()) do
            if item:IsA("Tool") then
                for _, part in ipairs(item:GetDescendants()) do
                    if part:IsA("BasePart") then
                        if saved[part] == nil then saved[part] = part.LocalTransparencyModifier end
                        part.LocalTransparencyModifier = 1
                    end
                end
            end
        end
    else restoreLocalTransparency("Tools") end
end)
addToggle("Remove Character Particles", function(on)                          -- 32
    refreshCharacter()
    if on then setDescendantEnabled(Character, "ParticleEmitter", false, "CharParticles")
    else restoreDescendantEnabled("CharParticles") end
end)
addToggle("Remove Character Trails", function(on)                             -- 33
    refreshCharacter()
    if on then setDescendantEnabled(Character, "Trail", false, "CharTrails")
    else restoreDescendantEnabled("CharTrails") end
end)
addToggle("Remove Character Beams", function(on)                              -- 34
    refreshCharacter()
    if on then setDescendantEnabled(Character, "Beam", false, "CharBeams")
    else restoreDescendantEnabled("CharBeams") end
end)
addToggle("Hide Character Decals", function(on)                               -- 35
    refreshCharacter()
    if not Character then return end
    if on then
        local saved = Saved.CharDecals or {}; Saved.CharDecals = saved
        for _, item in ipairs(Character:GetDescendants()) do
            if item:IsA("Decal") or item:IsA("Texture") then
                if saved[item] == nil then saved[item] = item.Transparency end
                item.Transparency = 1
            end
        end
    else
        local saved = Saved.CharDecals or {}
        for item, value in pairs(saved) do if item and item.Parent then item.Transparency = value end end
        Saved.CharDecals = nil
    end
end)

-- CAMERA FEATURES (8)
addSection("CAMERA")
local fovOriginal = Camera and Camera.FieldOfView or 70
addNumber("Camera FOV", 70, 5, 40, 120, function(value)
    Camera = workspace.CurrentCamera
    if Camera then Camera.FieldOfView = value end
end)
addToggle("Wide FOV", function(on)                                          -- 36
    Camera = workspace.CurrentCamera
    if not Camera then return end
    if on then fovOriginal = Camera.FieldOfView; Camera.FieldOfView = 110
    else Camera.FieldOfView = fovOriginal end
end)
addToggle("Narrow FOV", function(on)                                        -- 37
    Camera = workspace.CurrentCamera
    if not Camera then return end
    if on then fovOriginal = Camera.FieldOfView; Camera.FieldOfView = 55
    else Camera.FieldOfView = fovOriginal end
end)
local oldCameraMode
addToggle("First Person", function(on)                                      -- 38
    if on then oldCameraMode = LocalPlayer.CameraMode; LocalPlayer.CameraMode = Enum.CameraMode.LockFirstPerson
    elseif oldCameraMode then LocalPlayer.CameraMode = oldCameraMode; oldCameraMode = nil end
end)
local oldMaxZoom
addToggle("Extended Third Person", function(on)                             -- 39
    if on then oldMaxZoom = LocalPlayer.CameraMaxZoomDistance; LocalPlayer.CameraMaxZoomDistance = 500
    elseif oldMaxZoom then LocalPlayer.CameraMaxZoomDistance = oldMaxZoom; oldMaxZoom = nil end
end)
local zoomMinOriginal
addToggle("Close Camera Zoom", function(on)                                 -- 40
    if on then zoomMinOriginal = LocalPlayer.CameraMinZoomDistance; LocalPlayer.CameraMinZoomDistance = 0.5
    elseif zoomMinOriginal then LocalPlayer.CameraMinZoomDistance = zoomMinOriginal; zoomMinOriginal = nil end
end)
local cameraOffsetOriginal
addToggle("Camera Shoulder Offset", function(on)                            -- 41
    refreshCharacter()
    if not Humanoid then return end
    if on then cameraOffsetOriginal = Humanoid.CameraOffset; Humanoid.CameraOffset = Vector3.new(2, 0, 0)
    elseif cameraOffsetOriginal then Humanoid.CameraOffset = cameraOffsetOriginal; cameraOffsetOriginal = nil end
end)
addToggle("Camera Head Offset", function(on)                                -- 42
    refreshCharacter()
    if not Humanoid then return end
    if on then cameraOffsetOriginal = Humanoid.CameraOffset; Humanoid.CameraOffset = Vector3.new(0, 1.5, 0)
    elseif cameraOffsetOriginal then Humanoid.CameraOffset = cameraOffsetOriginal; cameraOffsetOriginal = nil end
end)

-- WORLD / VISUAL FEATURES (15)
addSection("VISUALS")
local lightingSaved = {}
addToggle("Full Bright", function(on)                                       -- 43
    if on then
        lightingSaved.Brightness = Lighting.Brightness
        lightingSaved.Ambient = Lighting.Ambient
        lightingSaved.OutdoorAmbient = Lighting.OutdoorAmbient
        lightingSaved.GlobalShadows = Lighting.GlobalShadows
        Lighting.Brightness = 3
        Lighting.Ambient = Color3.new(1, 1, 1)
        Lighting.OutdoorAmbient = Color3.new(1, 1, 1)
        Lighting.GlobalShadows = false
    else
        for property, value in pairs(lightingSaved) do safeSet(Lighting, property, value) end
        table.clear(lightingSaved)
    end
end)
local fogSaved = {}
addToggle("Remove Fog", function(on)                                        -- 44
    if on then
        fogSaved.Start, fogSaved.End = Lighting.FogStart, Lighting.FogEnd
        Lighting.FogStart, Lighting.FogEnd = 0, 1000000
    else
        if fogSaved.Start ~= nil then Lighting.FogStart = fogSaved.Start end
        if fogSaved.End ~= nil then Lighting.FogEnd = fogSaved.End end
        table.clear(fogSaved)
    end
end)
saveAndSetLighting("Day Time", "ClockTime", 14)                              -- 45
saveAndSetLighting("Night Time", "ClockTime", 0)                             -- 46

local function effectToggle(title, className)
    local saved = {}
    addToggle(title, function(on)
        if on then
            table.clear(saved)
            for _, effect in ipairs(Lighting:GetDescendants()) do
                if effect:IsA(className) then
                    saved[effect] = effect.Enabled
                    effect.Enabled = false
                end
            end
        else
            for effect, value in pairs(saved) do
                if effect and effect.Parent then safeSet(effect, "Enabled", value) end
            end
            table.clear(saved)
        end
    end)
end
effectToggle("Disable Blur", "BlurEffect")                                  -- 47
effectToggle("Disable Bloom", "BloomEffect")                                -- 48
effectToggle("Disable Color Correction", "ColorCorrectionEffect")           -- 49
effectToggle("Disable Sun Rays", "SunRaysEffect")                            -- 50
effectToggle("Disable Depth Of Field", "DepthOfFieldEffect")                -- 51

local atmosphereSaved = {}
addToggle("Disable Atmosphere", function(on)                                 -- 52
    if on then
        table.clear(atmosphereSaved)
        for _, item in ipairs(Lighting:GetDescendants()) do
            if item:IsA("Atmosphere") then
                atmosphereSaved[item] = item.Parent
                item.Parent = nil
            end
        end
    else
        for item, parent in pairs(atmosphereSaved) do
            if item then item.Parent = parent end
        end
        table.clear(atmosphereSaved)
    end
end)
addToggle("Hide World Particles", function(on)                               -- 53
    if on then setDescendantEnabled(workspace, "ParticleEmitter", false, "WorldParticles")
    else restoreDescendantEnabled("WorldParticles") end
end)
addToggle("Hide World Trails", function(on)                                  -- 54
    if on then setDescendantEnabled(workspace, "Trail", false, "WorldTrails")
    else restoreDescendantEnabled("WorldTrails") end
end)
addToggle("Hide World Beams", function(on)                                   -- 55
    if on then setDescendantEnabled(workspace, "Beam", false, "WorldBeams")
    else restoreDescendantEnabled("WorldBeams") end
end)
addToggle("Hide World Decals", function(on)                                  -- 56
    if on then
        local saved = Saved.WorldDecals or {}; Saved.WorldDecals = saved
        for _, item in ipairs(workspace:GetDescendants()) do
            if item:IsA("Decal") or item:IsA("Texture") then
                if saved[item] == nil then saved[item] = item.Transparency end
                item.Transparency = 1
            end
        end
    else
        local saved = Saved.WorldDecals or {}
        for item, value in pairs(saved) do if item and item.Parent then item.Transparency = value end end
        Saved.WorldDecals = nil
    end
end)
addToggle("Hide World Shadows", function(on)                                 -- 57
    if on then
        Saved.Shadows = {}
        for _, item in ipairs(workspace:GetDescendants()) do
            if item:IsA("BasePart") then
                Saved.Shadows[item] = item.CastShadow
                item.CastShadow = false
            end
        end
    else
        for item, value in pairs(Saved.Shadows or {}) do
            if item and item.Parent then item.CastShadow = value end
        end
        Saved.Shadows = nil
    end
end)

-- PLAYER VISUALS (2)
addSection("PLAYER ESP")
addToggle("Player Highlight ESP", function(on)                              -- 58
    if on then
        for _, player in ipairs(Players:GetPlayers()) do addPlayerHighlight(player) end
    else clearHighlights() end
end)
addToggle("Player Name ESP", function(on)                                   -- 59
    if on then
        for _, player in ipairs(Players:GetPlayers()) do addNameTag(player) end
    else clearNameTags() end
end)

-- UTILITY FEATURES (9)
addSection("UTILITY")
addToggle("FPS Counter", function(on)                                       -- 60
    createOverlay()
    if not OverlayLabels.FPS then return end
    OverlayLabels.FPS.Visible = on
    if on then
        if RuntimeConnections.FPS then RuntimeConnections.FPS:Disconnect() end
        local frames, last = 0, os.clock()
        RuntimeConnections.FPS = RunService.RenderStepped:Connect(function()
            frames += 1
            local now = os.clock()
            if now - last >= 1 then
                OverlayLabels.FPS.Text = "  FPS: " .. tostring(frames)
                frames, last = 0, now
            end
        end)
        return function()
            if RuntimeConnections.FPS then RuntimeConnections.FPS:Disconnect(); RuntimeConnections.FPS = nil end
        end
    else
        if RuntimeConnections.FPS then RuntimeConnections.FPS:Disconnect(); RuntimeConnections.FPS = nil end
    end
end)
addToggle("Coordinates Display", function(on)                               -- 61
    createOverlay()
    if not OverlayLabels.Coordinates then return end
    OverlayLabels.Coordinates.Visible = on
    if on then
        if RuntimeConnections.Coordinates then RuntimeConnections.Coordinates:Disconnect() end
        RuntimeConnections.Coordinates = RunService.RenderStepped:Connect(function()
            refreshCharacter()
            if Root then
                local p = Root.Position
                OverlayLabels.Coordinates.Text = string.format("  XYZ: %.1f, %.1f, %.1f", p.X, p.Y, p.Z)
            end
        end)
        return function()
            if RuntimeConnections.Coordinates then RuntimeConnections.Coordinates:Disconnect(); RuntimeConnections.Coordinates = nil end
        end
    else
        if RuntimeConnections.Coordinates then RuntimeConnections.Coordinates:Disconnect(); RuntimeConnections.Coordinates = nil end
    end
end)

local soundSaved = {}
addToggle("Mute Game Sounds", function(on)                                   -- 62
    if on then
        table.clear(soundSaved)
        for _, item in ipairs(game:GetDescendants()) do
            if item:IsA("Sound") then
                soundSaved[item] = item.Volume
                item.Volume = 0
            end
        end
    else
        for item, value in pairs(soundSaved) do
            if item and item.Parent then item.Volume = value end
        end
        table.clear(soundSaved)
    end
end)
addButton("Detect R6 / R15 Rig", function()                                   -- 63
    refreshCharacter()
    if Humanoid then
        print("[Universal Hub] Rig: " .. Humanoid.RigType.Name)
        print("[Universal Hub] Character: " .. tostring(Character and Character.Name))
    else
        warn("[Universal Hub] Character not ready")
    end
end)
addButton("Print Current Position", function()                               -- 64
    refreshCharacter()
    if Root then print("[Universal Hub] Position: " .. tostring(Root.Position)) end
end)
addButton("Copy Current Position", function()                               -- 65
    refreshCharacter()
    if not Root then return end
    local value = string.format("%.3f, %.3f, %.3f", Root.Position.X, Root.Position.Y, Root.Position.Z)
    if type(setclipboard) == "function" then
        setclipboard(value)
    else
        print("[Universal Hub] Position: " .. value)
    end
end)
addButton("Print Server Player List", function()                             -- 66
    for _, player in ipairs(Players:GetPlayers()) do
        print(player.Name .. " (" .. player.DisplayName .. ")")
    end
end)
addButton("Rejoin Server", function()                                        -- 67
    TeleportService:Teleport(game.PlaceId, LocalPlayer)
end)
addButton("Reset Character", function()                                      -- 68
    refreshCharacter()
    if Humanoid then Humanoid.Health = 0 end
end)
addButton("Respawn Character", function()                                    -- 69
    LocalPlayer:LoadCharacter()
end)

-- RUNTIME PLAYER-ESP UPDATES
Players.PlayerAdded:Connect(function(player)
    player.CharacterAdded:Connect(function()
        task.wait(0.75)
        if ToggleState["Player Highlight ESP"] then addPlayerHighlight(player) end
        if ToggleState["Player Name ESP"] then addNameTag(player) end
    end)
end)
Players.PlayerRemoving:Connect(function(player)
    if PlayerHighlights[player] then PlayerHighlights[player]:Destroy(); PlayerHighlights[player] = nil end
    if PlayerNameTags[player] then PlayerNameTags[player]:Destroy(); PlayerNameTags[player] = nil end
end)

-- Keep player visuals compatible with respawns and either rig type.
LocalPlayer.CharacterAdded:Connect(function()
    task.wait(1)
    refreshCharacter()
    refreshPlayerVisuals()
end)

-- Close/unload button. The UI library documents :Remove().
addButton("Unload Universal Hub", function()
    for _, cleanup in pairs(ToggleCleanup) do pcall(cleanup) end
    table.clear(ToggleCleanup)
    for _, connection in pairs(RuntimeConnections) do
        if connection then connection:Disconnect() end
    end
    clearHighlights()
    clearNameTags()
    if OverlayGui then OverlayGui:Destroy(); OverlayGui = nil end
    ArceusUI:Remove()
end)

-- Required by the Arceus X UI library.
ArceusUI:Start()
print("[Universal Hub] Rayfield-style Arceus X extension loaded. 69 features registered.")
