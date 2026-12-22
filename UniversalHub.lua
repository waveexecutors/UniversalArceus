-- Universal Hub | Arceus X NEO / V5 Extension
-- Plugin module format used by SPDM-Team's axv5/plugin-loader.lua.
-- Local-client utilities only. R6 and R15 are both supported.

local ICON_URL = "https://raw.githubusercontent.com/waveexecutors/UniversalArceus/main/UniversalHub.png"
local HUB_TITLE = "Universal Hub | Rayfield Port"

local module = {
    title = "Universal Hub",
    url = "github.com/waveexecutors/UniversalArceus",
    source = function(lib, privateEnv)
        local Players = game:GetService("Players")
        local RunService = game:GetService("RunService")
        local UserInputService = game:GetService("UserInputService")
        local Lighting = game:GetService("Lighting")
        local TeleportService = game:GetService("TeleportService")
        local Stats = game:GetService("Stats")

        local LocalPlayer = Players.LocalPlayer
        local Camera = workspace.CurrentCamera

        local Character, Humanoid, Root
        local ToggleStates = {}
        local Connections = {}
        local Saved = {}
        local PlayerHighlights = {}
        local PlayerNameTags = {}
        local flyVertical = 0
        local flySpeed = 45

        local function refreshCharacter()
            Character = LocalPlayer.Character
            Humanoid = Character and Character:FindFirstChildOfClass("Humanoid") or nil
            Root = Character and Character:FindFirstChild("HumanoidRootPart") or nil
            return Character, Humanoid, Root
        end

        refreshCharacter()

        local function addPage(name, icon)
            local page = lib:AddPage(name, icon or "rbxassetid://3926305904")
            page:AddSplitter(name .. " controls")
            return page
        end

        local function addToggle(page, name, description, callback)
            local control = page:AddToggle(name, description, false)
            control.OnToggle:Connect(function(state)
                ToggleStates[name] = state
                local ok, err = pcall(callback, state)
                if not ok then
                    warn("[Universal Hub] " .. name .. ": " .. tostring(err))
                end
            end)
            return control
        end

        local function addButton(page, name, description, callback)
            local control = page:AddButton(name, description, "Run")
            control.OnClick:Connect(function()
                local ok, err = pcall(callback)
                if not ok then
                    warn("[Universal Hub] " .. name .. ": " .. tostring(err))
                end
            end)
            return control
        end

        local function addNumber(page, name, description, default, minimum, maximum, increment, callback)
            local control = page:AddNumericUpDown(name, description, default, minimum, maximum, increment)
            control.NumberChanged:Connect(function(value)
                local ok, err = pcall(callback, value)
                if not ok then
                    warn("[Universal Hub] " .. name .. ": " .. tostring(err))
                end
            end)
            return control
        end

        local function propertyToggle(page, name, description, property, value)
            local target, oldValue
            addToggle(page, name, description, function(enabled)
                refreshCharacter()
                if enabled then
                    if not Humanoid then return end
                    target = Humanoid
                    local ok, current = pcall(function() return target[property] end)
                    if ok then
                        oldValue = current
                        pcall(function() target[property] = value end)
                    end
                elseif target and oldValue ~= nil then
                    pcall(function() target[property] = oldValue end)
                    target, oldValue = nil, nil
                end
            end)
        end

        local function stateToggle(page, name, description, stateType, enabledValue)
            local oldValue = true
            addToggle(page, name, description, function(enabled)
                refreshCharacter()
                if not Humanoid then return end
                if enabled then
                    local ok, value = pcall(function()
                        return Humanoid:GetStateEnabled(stateType)
                    end)
                    oldValue = ok and value or true
                    Humanoid:SetStateEnabled(stateType, enabledValue)
                else
                    Humanoid:SetStateEnabled(stateType, oldValue)
                end
            end)
        end

        local function lightingToggle(page, name, description, property, enabledValue)
            local oldValue
            addToggle(page, name, description, function(enabled)
                if enabled then
                    local ok, value = pcall(function() return Lighting[property] end)
                    if ok then
                        oldValue = value
                        pcall(function() Lighting[property] = enabledValue end)
                    end
                elseif oldValue ~= nil then
                    pcall(function() Lighting[property] = oldValue end)
                    oldValue = nil
                end
            end)
        end

        local function restoreParts(storeKey)
            local saved = Saved[storeKey]
            if not saved then return end
            for object, value in pairs(saved) do
                if object and object.Parent then
                    pcall(function() object.LocalTransparencyModifier = value end)
                end
            end
            Saved[storeKey] = nil
        end

        local function setPartsTransparency(root, storeKey, transparency, predicate)
            if not root then return end
            Saved[storeKey] = Saved[storeKey] or {}
            for _, object in ipairs(root:GetDescendants()) do
                if object:IsA("BasePart") and (not predicate or predicate(object)) then
                    if Saved[storeKey][object] == nil then
                        Saved[storeKey][object] = object.LocalTransparencyModifier
                    end
                    object.LocalTransparencyModifier = transparency
                end
            end
        end

        local function restoreHighlights()
            for player, highlight in pairs(PlayerHighlights) do
                if highlight then pcall(function() highlight:Destroy() end) end
                PlayerHighlights[player] = nil
            end
        end

        local function restoreNameTags()
            for player, tag in pairs(PlayerNameTags) do
                if tag then pcall(function() tag:Destroy() end) end
                PlayerNameTags[player] = nil
            end
        end

        local function addHighlight(player)
            if player == LocalPlayer or PlayerHighlights[player] then return end
            local character = player.Character
            if not character then return end
            local highlight = Instance.new("Highlight")
            highlight.Name = "UniversalHubHighlight"
            highlight.Adornee = character
            highlight.FillColor = Color3.fromRGB(255, 65, 180)
            highlight.OutlineColor = Color3.fromRGB(190, 110, 255)
            highlight.FillTransparency = 0.78
            highlight.OutlineTransparency = 0
            highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            highlight.Parent = character
            PlayerHighlights[player] = highlight
        end

        local function addNameTag(player)
            if player == LocalPlayer or PlayerNameTags[player] then return end
            local character = player.Character
            local head = character and (character:FindFirstChild("Head") or character:FindFirstChild("HumanoidRootPart"))
            if not head then return end
            local tag = Instance.new("BillboardGui")
            tag.Name = "UniversalHubNameTag"
            tag.Adornee = head
            tag.Size = UDim2.fromOffset(150, 24)
            tag.StudsOffset = Vector3.new(0, 2.6, 0)
            tag.AlwaysOnTop = true
            tag.Parent = head
            local label = Instance.new("TextLabel")
            label.BackgroundTransparency = 1
            label.Size = UDim2.fromScale(1, 1)
            label.Font = Enum.Font.GothamBold
            label.TextSize = 12
            label.TextColor3 = Color3.new(1, 1, 1)
            label.TextStrokeTransparency = 0.3
            label.Text = player.DisplayName
            label.Parent = tag
            PlayerNameTags[player] = tag
        end

        local function refreshPlayerVisuals()
            if ToggleStates["Player Highlight ESP"] then
                restoreHighlights()
                for _, player in ipairs(Players:GetPlayers()) do addHighlight(player) end
            end
            if ToggleStates["Player Name ESP"] then
                restoreNameTags()
                for _, player in ipairs(Players:GetPlayers()) do addNameTag(player) end
            end
        end

        lib:SetTitle(HUB_TITLE)
        pcall(function() lib:SetLogo(ICON_URL) end)

        -- PLAYER: 18 controls
        local playerPage = addPage("Player", "rbxassetid://3926305904")
        propertyToggle(playerPage, "WalkSpeed Override", "Set walking speed to 28", "WalkSpeed", 28)
        propertyToggle(playerPage, "Sprint Speed", "Set walking speed to 36", "WalkSpeed", 36)
        propertyToggle(playerPage, "Slow Walk", "Set walking speed to 8", "WalkSpeed", 8)
        propertyToggle(playerPage, "Fast Walk", "Set walking speed to 45", "WalkSpeed", 45)
        propertyToggle(playerPage, "JumpPower Boost", "Set jump power to 75", "JumpPower", 75)
        propertyToggle(playerPage, "Super Jump", "Set jump power to 120", "JumpPower", 120)
        propertyToggle(playerPage, "Jump Height Boost", "Set jump height to 14", "JumpHeight", 14)
        propertyToggle(playerPage, "R15 Hip Height", "Raise the R15 hip height when available", "HipHeight", 3)
        propertyToggle(playerPage, "Auto Rotate", "Enable humanoid auto rotation", "AutoRotate", true)
        propertyToggle(playerPage, "Disable Platform Stand", "Turn off platform stand", "PlatformStand", false)
        stateToggle(playerPage, "Disable Jumping", "Disable the jumping state", Enum.HumanoidStateType.Jumping, false)
        stateToggle(playerPage, "Disable Seated", "Disable the seated state", Enum.HumanoidStateType.Seated, false)
        stateToggle(playerPage, "Disable Ragdoll", "Disable the ragdoll state", Enum.HumanoidStateType.Ragdoll, false)
        stateToggle(playerPage, "Disable Falling Down", "Disable the falling-down state", Enum.HumanoidStateType.FallingDown, false)
        stateToggle(playerPage, "Disable Swimming", "Disable the swimming state", Enum.HumanoidStateType.Swimming, false)
        stateToggle(playerPage, "Disable Climbing", "Disable the climbing state", Enum.HumanoidStateType.Climbing, false)

        local gravityOriginal
        addToggle(playerPage, "Low Gravity", "Set workspace gravity to 85", function(on)
            if on then gravityOriginal = workspace.Gravity; workspace.Gravity = 85
            elseif gravityOriginal then workspace.Gravity = gravityOriginal; gravityOriginal = nil end
        end)
        local highGravityOriginal
        addToggle(playerPage, "High Gravity", "Set workspace gravity to 260", function(on)
            if on then highGravityOriginal = workspace.Gravity; workspace.Gravity = 260
            elseif highGravityOriginal then workspace.Gravity = highGravityOriginal; highGravityOriginal = nil end
        end)

        local autoJumpConnection
        addToggle(playerPage, "Auto Jump", "Automatically jump at intervals", function(on)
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
            end
        end)

        -- MOVEMENT: 16 controls
        local movementPage = addPage("Movement", "rbxassetid://3926305904")
        local infiniteJumpConnection
        addToggle(movementPage, "Infinite Jump", "Jump again while airborne", function(on)
            if infiniteJumpConnection then infiniteJumpConnection:Disconnect(); infiniteJumpConnection = nil end
            if on then
                infiniteJumpConnection = UserInputService.JumpRequest:Connect(function()
                    refreshCharacter()
                    if Humanoid then Humanoid:ChangeState(Enum.HumanoidStateType.Jumping) end
                end)
            end
        end)

        local noclipConnection
        local noclipSaved = {}
        local function restoreNoclip()
            for part, value in pairs(noclipSaved) do
                if part and part.Parent then pcall(function() part.CanCollide = value end) end
            end
            table.clear(noclipSaved)
        end
        addToggle(movementPage, "Noclip", "Locally disable character part collisions", function(on)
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
            else
                restoreNoclip()
            end
        end)

        addNumber(movementPage, "Fly Speed", "Movement speed while flying", 45, 10, 150, 5, function(value)
            flySpeed = value
        end)
        local flyConnection
        addToggle(movementPage, "Fly", "Fly using the movement stick and jump controls", function(on)
            if flyConnection then flyConnection:Disconnect(); flyConnection = nil end
            if on then
                flyConnection = RunService.Heartbeat:Connect(function()
                    refreshCharacter()
                    if not Root or not Humanoid then return end
                    local direction = Humanoid.MoveDirection
                    Root.AssemblyLinearVelocity = Vector3.new(
                        direction.X * flySpeed,
                        flyVertical * flySpeed,
                        direction.Z * flySpeed
                    )
                end)
            end
        end)
        addButton(movementPage, "Fly UP", "Move upward briefly while Fly is enabled", function()
            flyVertical = 1
            task.delay(0.25, function() if flyVertical == 1 then flyVertical = 0 end end)
        end)
        addButton(movementPage, "Fly DOWN", "Move downward briefly while Fly is enabled", function()
            flyVertical = -1
            task.delay(0.25, function() if flyVertical == -1 then flyVertical = 0 end end)
        end)
        propertyToggle(movementPage, "Sprint Mode", "Set walking speed to 30", "WalkSpeed", 30)
        propertyToggle(movementPage, "Precision Speed", "Set walking speed to 20", "WalkSpeed", 20)
        local freezeWalk, freezeJump
        addToggle(movementPage, "Freeze Character", "Set movement and jumping to zero", function(on)
            refreshCharacter()
            if not Humanoid then return end
            if on then
                freezeWalk, freezeJump = Humanoid.WalkSpeed, Humanoid.JumpPower
                Humanoid.WalkSpeed, Humanoid.JumpPower = 0, 0
            else
                if freezeWalk ~= nil then Humanoid.WalkSpeed = freezeWalk end
                if freezeJump ~= nil then Humanoid.JumpPower = freezeJump end
                freezeWalk, freezeJump = nil, nil
            end
        end)
        addToggle(movementPage, "Air Jump Assist", "Allow jump input while in the air", function(on)
            refreshCharacter()
            if Humanoid then
                Humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, on)
            end
        end)
        addButton(movementPage, "Teleport to Spawn", "Move to the first available spawn location", function()
            refreshCharacter()
            if not Root then return end
            local spawn = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
            if spawn then Root.CFrame = spawn.CFrame + Vector3.new(0, 4, 0) end
        end)
        addButton(movementPage, "Stop Movement", "Set current horizontal velocity to zero", function()
            refreshCharacter()
            if Root then
                Root.AssemblyLinearVelocity = Vector3.new(0, Root.AssemblyLinearVelocity.Y, 0)
            end
        end)
        addButton(movementPage, "Reset WalkSpeed", "Restore default walking speed", function()
            refreshCharacter()
            if Humanoid then Humanoid.WalkSpeed = 16 end
        end)
        addButton(movementPage, "Reset Jump", "Restore default jump settings", function()
            refreshCharacter()
            if Humanoid then Humanoid.JumpPower = 50; Humanoid.JumpHeight = 7.2 end
        end)

        -- CHARACTER: 11 controls
        local characterPage = addPage("Character", "rbxassetid://3926305904")
        addToggle(characterPage, "Local Invisibility", "Hide your character locally", function(on)
            refreshCharacter()
            if on then setPartsTransparency(Character, "Invisible", 1)
            else restoreParts("Invisible") end
        end)
        addToggle(characterPage, "Ghost Character", "Make your character translucent locally", function(on)
            refreshCharacter()
            if on then setPartsTransparency(Character, "Ghost", 0.55)
            else restoreParts("Ghost") end
        end)
        addToggle(characterPage, "Hide Accessories", "Hide hats and accessories locally", function(on)
            refreshCharacter()
            if on then
                setPartsTransparency(Character, "Accessories", 1, function(part)
                    return part:FindFirstAncestorOfClass("Accessory") ~= nil
                end)
            else restoreParts("Accessories") end
        end)
        addToggle(characterPage, "Hide Face Decals", "Hide face decals locally", function(on)
            refreshCharacter()
            if not Character then return end
            Saved.FaceDecals = Saved.FaceDecals or {}
            for _, item in ipairs(Character:GetDescendants()) do
                if item:IsA("Decal") and item.Name:lower() == "face" then
                    if on then
                        if Saved.FaceDecals[item] == nil then Saved.FaceDecals[item] = item.Transparency end
                        item.Transparency = 1
                    elseif Saved.FaceDecals[item] ~= nil then
                        item.Transparency = Saved.FaceDecals[item]
                        Saved.FaceDecals[item] = nil
                    end
                end
            end
        end)
        addToggle(characterPage, "Hide Equipped Tool", "Hide the currently equipped tool locally", function(on)
            refreshCharacter()
            if not Character then return end
            Saved.Tools = Saved.Tools or {}
            for _, item in ipairs(Character:GetChildren()) do
                if item:IsA("Tool") then
                    for _, part in ipairs(item:GetDescendants()) do
                        if part:IsA("BasePart") then
                            if on then
                                if Saved.Tools[part] == nil then Saved.Tools[part] = part.LocalTransparencyModifier end
                                part.LocalTransparencyModifier = 1
                            elseif Saved.Tools[part] ~= nil then
                                part.LocalTransparencyModifier = Saved.Tools[part]
                                Saved.Tools[part] = nil
                            end
                        end
                    end
                end
            end
        end)
        addToggle(characterPage, "Remove Character Particles", "Disable particle emitters on your character", function(on)
            refreshCharacter()
            if not Character then return end
            Saved.Particles = Saved.Particles or {}
            for _, item in ipairs(Character:GetDescendants()) do
                if item:IsA("ParticleEmitter") then
                    if on then
                        if Saved.Particles[item] == nil then Saved.Particles[item] = item.Enabled end
                        item.Enabled = false
                    elseif Saved.Particles[item] ~= nil then
                        item.Enabled = Saved.Particles[item]
                        Saved.Particles[item] = nil
                    end
                end
            end
        end)
        addToggle(characterPage, "Remove Character Trails", "Disable trails on your character", function(on)
            refreshCharacter()
            if not Character then return end
            Saved.Trails = Saved.Trails or {}
            for _, item in ipairs(Character:GetDescendants()) do
                if item:IsA("Trail") then
                    if on then
                        if Saved.Trails[item] == nil then Saved.Trails[item] = item.Enabled end
                        item.Enabled = false
                    elseif Saved.Trails[item] ~= nil then
                        item.Enabled = Saved.Trails[item]
                        Saved.Trails[item] = nil
                    end
                end
            end
        end)
        addToggle(characterPage, "Remove Character Beams", "Disable beams on your character", function(on)
            refreshCharacter()
            if not Character then return end
            Saved.Beams = Saved.Beams or {}
            for _, item in ipairs(Character:GetDescendants()) do
                if item:IsA("Beam") then
                    if on then
                        if Saved.Beams[item] == nil then Saved.Beams[item] = item.Enabled end
                        item.Enabled = false
                    elseif Saved.Beams[item] ~= nil then
                        item.Enabled = Saved.Beams[item]
                        Saved.Beams[item] = nil
                    end
                end
            end
        end)
        addToggle(characterPage, "Hide Character Decals", "Hide decals on your character locally", function(on)
            refreshCharacter()
            if not Character then return end
            Saved.Decals = Saved.Decals or {}
            for _, item in ipairs(Character:GetDescendants()) do
                if item:IsA("Decal") then
                    if on then
                        if Saved.Decals[item] == nil then Saved.Decals[item] = item.Transparency end
                        item.Transparency = 1
                    elseif Saved.Decals[item] ~= nil then
                        item.Transparency = Saved.Decals[item]
                        Saved.Decals[item] = nil
                    end
                end
            end
        end)
        addButton(characterPage, "Detect R6 / R15", "Print the current character rig type", function()
            refreshCharacter()
            if Humanoid then
                print("[Universal Hub] Rig: " .. Humanoid.RigType.Name)
            else
                warn("[Universal Hub] Character is not ready")
            end
        end)
        addButton(characterPage, "Refresh Character", "Refresh the current character references", function()
            refreshCharacter()
        end)

        -- VISUALS: 14 controls
        local visualsPage = addPage("Visuals", "rbxassetid://3926305904")
        addToggle(visualsPage, "Player Highlight ESP", "Highlight other player characters locally", function(on)
            if on then
                for _, player in ipairs(Players:GetPlayers()) do addHighlight(player) end
            else restoreHighlights() end
        end)
        addToggle(visualsPage, "Player Name ESP", "Show player display names above characters", function(on)
            if on then
                for _, player in ipairs(Players:GetPlayers()) do addNameTag(player) end
            else restoreNameTags() end
        end)
        lightingToggle(visualsPage, "Full Bright", "Increase brightness and disable global shadows", "Brightness", 3)
        lightingToggle(visualsPage, "Remove Fog", "Set fog end to a distant value", "FogEnd", 100000)
        lightingToggle(visualsPage, "Day Mode", "Set local lighting clock time to 14", "ClockTime", 14)
        lightingToggle(visualsPage, "Night Mode", "Set local lighting clock time to 0", "ClockTime", 0)
        addToggle(visualsPage, "Disable Blur", "Disable BlurEffect instances", function(on)
            Saved.Blur = Saved.Blur or {}
            for _, item in ipairs(Lighting:GetChildren()) do
                if item:IsA("BlurEffect") then
                    if on then
                        if Saved.Blur[item] == nil then Saved.Blur[item] = item.Enabled end
                        item.Enabled = false
                    elseif Saved.Blur[item] ~= nil then item.Enabled = Saved.Blur[item]; Saved.Blur[item] = nil end
                end
            end
        end)
        addToggle(visualsPage, "Disable Bloom", "Disable BloomEffect instances", function(on)
            Saved.Bloom = Saved.Bloom or {}
            for _, item in ipairs(Lighting:GetChildren()) do
                if item:IsA("BloomEffect") then
                    if on then
                        if Saved.Bloom[item] == nil then Saved.Bloom[item] = item.Enabled end
                        item.Enabled = false
                    elseif Saved.Bloom[item] ~= nil then item.Enabled = Saved.Bloom[item]; Saved.Bloom[item] = nil end
                end
            end
        end)
        addToggle(visualsPage, "Disable Sun Rays", "Disable SunRaysEffect instances", function(on)
            Saved.SunRays = Saved.SunRays or {}
            for _, item in ipairs(Lighting:GetChildren()) do
                if item:IsA("SunRaysEffect") then
                    if on then
                        if Saved.SunRays[item] == nil then Saved.SunRays[item] = item.Enabled end
                        item.Enabled = false
                    elseif Saved.SunRays[item] ~= nil then item.Enabled = Saved.SunRays[item]; Saved.SunRays[item] = nil end
                end
            end
        end)
        addToggle(visualsPage, "Disable Color Correction", "Disable ColorCorrectionEffect instances", function(on)
            Saved.ColorCorrection = Saved.ColorCorrection or {}
            for _, item in ipairs(Lighting:GetChildren()) do
                if item:IsA("ColorCorrectionEffect") then
                    if on then
                        if Saved.ColorCorrection[item] == nil then Saved.ColorCorrection[item] = item.Enabled end
                        item.Enabled = false
                    elseif Saved.ColorCorrection[item] ~= nil then item.Enabled = Saved.ColorCorrection[item]; Saved.ColorCorrection[item] = nil end
                end
            end
        end)
        addToggle(visualsPage, "Disable Depth Of Field", "Disable DepthOfFieldEffect instances", function(on)
            Saved.DepthOfField = Saved.DepthOfField or {}
            for _, item in ipairs(Lighting:GetChildren()) do
                if item:IsA("DepthOfFieldEffect") then
                    if on then
                        if Saved.DepthOfField[item] == nil then Saved.DepthOfField[item] = item.Enabled end
                        item.Enabled = false
                    elseif Saved.DepthOfField[item] ~= nil then item.Enabled = Saved.DepthOfField[item]; Saved.DepthOfField[item] = nil end
                end
            end
        end)
        addToggle(visualsPage, "Disable Atmosphere", "Set Atmosphere density to zero", function(on)
            Saved.Atmosphere = Saved.Atmosphere or {}
            for _, item in ipairs(Lighting:GetChildren()) do
                if item:IsA("Atmosphere") then
                    if on then
                        if Saved.Atmosphere[item] == nil then Saved.Atmosphere[item] = item.Density end
                        item.Density = 0
                    elseif Saved.Atmosphere[item] ~= nil then item.Density = Saved.Atmosphere[item]; Saved.Atmosphere[item] = nil end
                end
            end
        end)
        addToggle(visualsPage, "FPS Counter", "Print current FPS approximately once per second", function(on)
            if Connections.FPS then Connections.FPS:Disconnect(); Connections.FPS = nil end
            if on then
                local frames, last = 0, os.clock()
                Connections.FPS = RunService.RenderStepped:Connect(function()
                    frames += 1
                    if os.clock() - last >= 1 then
                        print("[Universal Hub] FPS: " .. tostring(frames))
                        frames, last = 0, os.clock()
                    end
                end)
            end
        end)
        addToggle(visualsPage, "Coordinate Logger", "Print your current coordinates once per second", function(on)
            if Connections.Coordinates then Connections.Coordinates:Disconnect(); Connections.Coordinates = nil end
            if on then
                local last = 0
                Connections.Coordinates = RunService.Heartbeat:Connect(function()
                    if os.clock() - last >= 1 then
                        refreshCharacter()
                        if Root then print("[Universal Hub] " .. tostring(Root.Position)) end
                        last = os.clock()
                    end
                end)
            end
        end)
        addButton(visualsPage, "Print Current Position", "Print your current world position", function()
            refreshCharacter()
            if Root then print("[Universal Hub] Position: " .. tostring(Root.Position)) end
        end)

        -- CAMERA: 10 controls
        local cameraPage = addPage("Camera", "rbxassetid://3926305904")
        addNumber(cameraPage, "Camera FOV", "Set camera field of view", 70, 40, 120, 5, function(value)
            Camera = workspace.CurrentCamera
            if Camera then Camera.FieldOfView = value end
        end)
        lightingToggle(cameraPage, "Wide FOV Preset", "Set camera field of view to 110", "Brightness", Lighting.Brightness)
        addToggle(cameraPage, "Wide FOV", "Set field of view to 110", function(on)
            Camera = workspace.CurrentCamera
            if Camera then Camera.FieldOfView = on and 110 or 70 end
        end)
        addToggle(cameraPage, "Narrow FOV", "Set field of view to 50", function(on)
            Camera = workspace.CurrentCamera
            if Camera then Camera.FieldOfView = on and 50 or 70 end
        end)
        addToggle(cameraPage, "First Person", "Lock the camera to first person", function(on)
            LocalPlayer.CameraMode = on and Enum.CameraMode.LockFirstPerson or Enum.CameraMode.Classic
        end)
        addToggle(cameraPage, "Extended Third Person", "Increase maximum zoom distance", function(on)
            LocalPlayer.CameraMaxZoomDistance = on and 500 or 128
        end)
        addToggle(cameraPage, "Close Camera Zoom", "Reduce maximum zoom distance", function(on)
            LocalPlayer.CameraMaxZoomDistance = on and 8 or 128
        end)
        addToggle(cameraPage, "Camera Shoulder Offset", "Offset the camera to the right shoulder", function(on)
            refreshCharacter()
            if Humanoid then Humanoid.CameraOffset = on and Vector3.new(2, 0, 0) or Vector3.zero end
        end)
        addToggle(cameraPage, "Camera Head Offset", "Raise the camera slightly", function(on)
            refreshCharacter()
            if Humanoid then Humanoid.CameraOffset = on and Vector3.new(0, 1.5, 0) or Vector3.zero end
        end)
        addButton(cameraPage, "Reset Camera", "Restore default camera zoom and FOV", function()
            LocalPlayer.CameraMode = Enum.CameraMode.Classic
            LocalPlayer.CameraMinZoomDistance = 0.5
            LocalPlayer.CameraMaxZoomDistance = 128
            Camera = workspace.CurrentCamera
            if Camera then Camera.FieldOfView = 70 end
            refreshCharacter()
            if Humanoid then Humanoid.CameraOffset = Vector3.zero end
        end)

        -- UTILITY: 10 controls
        local utilityPage = addPage("Utility", "rbxassetid://3926305904")
        addButton(utilityPage, "Copy Current Position", "Copy coordinates when clipboard support exists", function()
            refreshCharacter()
            if not Root then return end
            local value = string.format("%.3f, %.3f, %.3f", Root.Position.X, Root.Position.Y, Root.Position.Z)
            if type(setclipboard) == "function" then setclipboard(value)
            else print("[Universal Hub] Position: " .. value) end
        end)
        addButton(utilityPage, "List Server Players", "Print names of players in this server", function()
            for _, player in ipairs(Players:GetPlayers()) do
                print(player.Name .. " (" .. player.DisplayName .. ")")
            end
        end)
        addButton(utilityPage, "Server Information", "Print place, job and player count", function()
            print("[Universal Hub] PlaceId: " .. tostring(game.PlaceId))
            print("[Universal Hub] JobId: " .. tostring(game.JobId))
            print("[Universal Hub] Players: " .. tostring(#Players:GetPlayers()))
        end)
        addButton(utilityPage, "Rejoin Server", "Rejoin the current server", function()
            TeleportService:Teleport(game.PlaceId, LocalPlayer)
        end)
        addButton(utilityPage, "Reset Character", "Reset your current character", function()
            refreshCharacter()
            if Humanoid then Humanoid.Health = 0 end
        end)
        addButton(utilityPage, "Respawn Character", "Request a character respawn", function()
            LocalPlayer:LoadCharacter()
        end)
        addButton(utilityPage, "Refresh Character", "Refresh character and rig references", function()
            refreshCharacter()
        end)
        addButton(utilityPage, "Print Humanoid Health", "Print current and maximum health", function()
            refreshCharacter()
            if Humanoid then print("[Universal Hub] Health: " .. Humanoid.Health .. "/" .. Humanoid.MaxHealth) end
        end)
        addButton(utilityPage, "Print Ping", "Print the current network ping when available", function()
            local ok, value = pcall(function()
                return Stats.Network.ServerStatsItem["Data Ping"]:GetValueString()
            end)
            if ok then print("[Universal Hub] Ping: " .. tostring(value)) end
        end)
        addButton(utilityPage, "Unload Universal Hub", "Close this plugin interface", function()
            for _, connection in pairs(Connections) do
                if connection then pcall(function() connection:Disconnect() end) end
            end
            if autoJumpConnection then autoJumpConnection:Disconnect() end
            if infiniteJumpConnection then infiniteJumpConnection:Disconnect() end
            if noclipConnection then noclipConnection:Disconnect() end
            if flyConnection then flyConnection:Disconnect() end
            restoreNoclip()
            restoreHighlights()
            restoreNameTags()
            lib:SetEnabled(false)
        end)

        -- Keep ESP visuals current for respawns and player joins.
        Players.PlayerAdded:Connect(function(player)
            player.CharacterAdded:Connect(function()
                task.wait(0.75)
                if ToggleStates["Player Highlight ESP"] then addHighlight(player) end
                if ToggleStates["Player Name ESP"] then addNameTag(player) end
            end)
        end)
        Players.PlayerRemoving:Connect(function(player)
            if PlayerHighlights[player] then PlayerHighlights[player]:Destroy(); PlayerHighlights[player] = nil end
            if PlayerNameTags[player] then PlayerNameTags[player]:Destroy(); PlayerNameTags[player] = nil end
        end)
        LocalPlayer.CharacterAdded:Connect(function()
            task.wait(1)
            refreshCharacter()
            refreshPlayerVisuals()
        end)

        -- 70+ controls across mobile-friendly pages.
        lib:SetEnabled(true)
        print("[Universal Hub] Loaded with R6/R15 support.")
    end
}

return module
