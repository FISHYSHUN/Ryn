--[[
    Ryn UI Library - Spin and Hide Game Feature Module (Ryn.SpinAndHide)
    Tailored to Spin and Hide (GameId = 10775439496, PlaceId = 122378709558996):
      1. ShooterESP (Highlight + [SHOOTER] BillboardGui)
      2. FloorGunESP + GrabNearestGun()
      3. MedkitAndReviveESP + TeleportNearestMedkit()
      4. InstantInteract (ProximityPrompt.HoldDuration = 0)
      5. NoGunRecoil & NoGunSpread (ReplicatedStorage.SpinShared.GunFeel)
      6. AntiLightsOut (Lighting Brightness / FogEnd / Ambient override)
]]

return function(Ryn)
    local Services = Ryn._Services
    local Players = Services.Players
    local RunService = Services.RunService
    local LocalPlayer = Services.LocalPlayer
    local Lighting = Services.getService("Lighting")
    local ReplicatedStorage = Services.getService("ReplicatedStorage")
    local track = Ryn._Internal.track
    local RootGui = Ryn._Internal.RootGui

    local SpinAndHide = {}
    local connections = {}

    local function trackLocal(conn)
        if conn then
            table.insert(connections, conn)
            track(conn)
        end
        return conn
    end

    local Config = {
        ShooterESP = false,
        FloorGunESP = false,
        MedkitAndReviveESP = false,
        InstantInteract = false,
        NoGunRecoil = false,
        NoGunSpread = false,
        AntiLightsOut = false,
    }

    SpinAndHide.Config = Config

    -- Container for ESP Highlights & Billboards inside RootGui (auto-cleaned on Unload)
    local EspFolder = Instance.new("Folder")
    EspFolder.Name = "RynSpinAndHideESP"
    if RootGui then
        EspFolder.Parent = RootGui
    end

    local shooterVisuals = {} -- [Player] = { Highlight, Billboard }
    local worldVisuals = {}   -- [Instance] = Highlight
    local promptBackups = {}  -- [ProximityPrompt] = origHoldDuration
    local gunFeelBackups = {} -- [table] = { [key] = origVal }
    local cachedGunFeel = nil
    local gunFeelChecked = false

    local origLighting = {
        Brightness = Lighting.Brightness,
        FogEnd = Lighting.FogEnd,
        Ambient = Lighting.Ambient,
    }
    local lightingModified = false
    local running = true

    local function getGunFeel()
        if cachedGunFeel then return cachedGunFeel end
        if gunFeelChecked then return nil end
        gunFeelChecked = true
        if not ReplicatedStorage then return nil end
        local shared = ReplicatedStorage:FindFirstChild("SpinShared")
        local mod = shared and shared:FindFirstChild("GunFeel")
        if mod and mod:IsA("ModuleScript") then
            local ok, res = pcall(require, mod)
            if ok and type(res) == "table" then
                cachedGunFeel = res
            end
        end
        return cachedGunFeel
    end

    local function isShooter(player)
        if not player or player == LocalPlayer then return false end
        local role = player:GetAttribute("Role")
        if type(role) == "string" and string.upper(role) == "SHOOTER" then
            return true
        end
        if player:GetAttribute("Shooter") == true then
            return true
        end
        local char = player.Character
        if char then
            if char:GetAttribute("Shooter") == true then
                return true
            end
            local cRole = char:GetAttribute("Role")
            if type(cRole) == "string" and string.upper(cRole) == "SHOOTER" then
                return true
            end
            if char:FindFirstChildOfClass("Tool") then
                return true
            end
        end
        return false
    end

    local function clearShooterVisual(player)
        local entry = shooterVisuals[player]
        if not entry then return end
        shooterVisuals[player] = nil
        if entry.Highlight then pcall(function() entry.Highlight:Destroy() end) end
        if entry.Billboard then pcall(function() entry.Billboard:Destroy() end) end
    end

    local function clearAllShooterVisuals()
        for p in pairs(shooterVisuals) do
            clearShooterVisual(p)
        end
    end

    local function clearWorldVisual(inst)
        local hl = worldVisuals[inst]
        if hl then
            worldVisuals[inst] = nil
            pcall(function() hl:Destroy() end)
        end
    end

    local function clearAllWorldVisuals()
        for inst in pairs(worldVisuals) do
            clearWorldVisual(inst)
        end
    end

    local function ensureWorldHighlight(inst, fillColor, outlineColor)
        local hl = worldVisuals[inst]
        if not hl or not hl.Parent then
            hl = Instance.new("Highlight")
            hl.Name = "RynWorldHL"
            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            hl.FillTransparency = 0.55
            hl.OutlineTransparency = 0
            hl.Parent = EspFolder
            worldVisuals[inst] = hl
        end
        hl.Adornee = inst
        hl.FillColor = fillColor
        hl.OutlineColor = outlineColor
        hl.Enabled = true
    end

    -- 4. InstantInteract (ProximityPrompt)
    local function applyPrompt(prompt)
        if not prompt or not prompt:IsA("ProximityPrompt") then return end
        if Config.InstantInteract then
            if promptBackups[prompt] == nil then
                promptBackups[prompt] = prompt.HoldDuration
            end
            prompt.HoldDuration = 0
        elseif promptBackups[prompt] ~= nil then
            prompt.HoldDuration = promptBackups[prompt]
            promptBackups[prompt] = nil
        end
    end

    local function restorePrompts()
        for prompt, orig in pairs(promptBackups) do
            if prompt and prompt.Parent then
                pcall(function() prompt.HoldDuration = orig end)
            end
        end
        table.clear(promptBackups)
    end

    trackLocal(workspace.DescendantAdded:Connect(function(inst)
        if Ryn._Unloaded then return end
        if Config.InstantInteract and inst:IsA("ProximityPrompt") then
            applyPrompt(inst)
        end
    end))

    -- 5. NoGunRecoil & NoGunSpread
    local RECOIL_KEYS = { kick = true, gunKickCF = true, climbCurve = true }
    local SPREAD_KEYS = { spread = true }

    local function zeroValue(orig)
        local t = typeof(orig)
        if t == "number" then
            return 0
        elseif t == "CFrame" then
            return CFrame.identity
        elseif t == "Vector3" then
            return Vector3.zero
        elseif t == "Vector2" then
            return Vector2.zero
        elseif t == "table" then
            local copy = {}
            for k, v in pairs(orig) do
                copy[k] = zeroValue(v)
            end
            return copy
        end
        return orig
    end

    local function applyGunFeelTable(tbl)
        if type(tbl) ~= "table" then return end
        for k, v in pairs(tbl) do
            if RECOIL_KEYS[k] then
                local b = gunFeelBackups[tbl]
                if Config.NoGunRecoil then
                    if not b then b = {}; gunFeelBackups[tbl] = b end
                    if b[k] == nil then b[k] = v end
                    tbl[k] = zeroValue(b[k])
                elseif b and b[k] ~= nil then
                    tbl[k] = b[k]
                    b[k] = nil
                end
            elseif SPREAD_KEYS[k] then
                local b = gunFeelBackups[tbl]
                if Config.NoGunSpread then
                    if not b then b = {}; gunFeelBackups[tbl] = b end
                    if b[k] == nil then b[k] = v end
                    tbl[k] = zeroValue(b[k])
                elseif b and b[k] ~= nil then
                    tbl[k] = b[k]
                    b[k] = nil
                end
            elseif type(v) == "table" and not RECOIL_KEYS[k] and not SPREAD_KEYS[k] then
                -- Recurse into per-weapon sub-tables
                applyGunFeelTable(v)
            end
        end
    end

    local function restoreGunFeel()
        for tbl, fields in pairs(gunFeelBackups) do
            if type(tbl) == "table" then
                for k, orig in pairs(fields) do
                    tbl[k] = orig
                end
            end
        end
        table.clear(gunFeelBackups)
    end

    -- 6. AntiLightsOut
    local function restoreLighting()
        if not lightingModified then return end
        pcall(function()
            Lighting.Brightness = origLighting.Brightness
            Lighting.FogEnd = origLighting.FogEnd
            Lighting.Ambient = origLighting.Ambient
        end)
        lightingModified = false
    end

    local function applyLighting()
        if Config.AntiLightsOut then
            if not lightingModified then
                origLighting.Brightness = Lighting.Brightness
                origLighting.FogEnd = Lighting.FogEnd
                origLighting.Ambient = Lighting.Ambient
                lightingModified = true
            end
            Lighting.Brightness = 2
            Lighting.FogEnd = 1e6
            Lighting.Ambient = Color3.fromRGB(165, 165, 175)
        elseif lightingModified then
            restoreLighting()
        end
    end

    -- Helper: get position of Model or BasePart
    local function getTargetPosition(inst)
        if not inst then return nil end
        if inst:IsA("BasePart") then return inst.Position end
        if inst:IsA("Model") then
            local p = inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)
            return p and p.Position
        end
        local p = inst:FindFirstChildWhichIsA("BasePart", true)
        return p and p.Position
    end

    -- 2b. GrabNearestGun()
    function SpinAndHide:GrabNearestGun()
        local floorGuns = workspace:FindFirstChild("FloorGuns")
        local char = LocalPlayer and LocalPlayer.Character
        local root = char and (char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart)
        if not floorGuns or not root then return false end

        local nearest, bestDist = nil, math.huge
        for _, item in ipairs(floorGuns:GetChildren()) do
            local pos = getTargetPosition(item)
            if pos then
                local d = (root.Position - pos).Magnitude
                if d < bestDist then
                    bestDist = d
                    nearest = item
                end
            end
        end

        if not nearest then return false end
        local pos = getTargetPosition(nearest)
        if pos then
            root.CFrame = CFrame.new(pos + Vector3.new(0, 2.5, 0))
        end
        local prompt = nearest:FindFirstChildWhichIsA("ProximityPrompt", true)
        if prompt and typeof(fireproximityprompt) == "function" then
            pcall(fireproximityprompt, prompt)
        end
        return true
    end

    -- 3b. TeleportNearestMedkit()
    function SpinAndHide:TeleportNearestMedkit()
        local map = workspace:FindFirstChild("Map")
        local medkits = map and map:FindFirstChild("Medkits")
        local char = LocalPlayer and LocalPlayer.Character
        local root = char and (char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart)
        if not medkits or not root then return false end

        local nearest, bestDist = nil, math.huge
        for _, item in ipairs(medkits:GetChildren()) do
            local pos = getTargetPosition(item)
            if pos then
                local d = (root.Position - pos).Magnitude
                if d < bestDist then
                    bestDist = d
                    nearest = item
                end
            end
        end

        if not nearest then return false end
        local pos = getTargetPosition(nearest)
        if pos then
            root.CFrame = CFrame.new(pos + Vector3.new(0, 2.5, 0))
            local prompt = nearest:FindFirstChildWhichIsA("ProximityPrompt", true)
            if prompt and typeof(fireproximityprompt) == "function" then
                pcall(fireproximityprompt, prompt)
            end
            return true
        end
        return false
    end

    function SpinAndHide:Apply()
        if Config.InstantInteract then
            for _, inst in ipairs(workspace:GetDescendants()) do
                if inst:IsA("ProximityPrompt") then
                    applyPrompt(inst)
                end
            end
        elseif next(promptBackups) ~= nil then
            restorePrompts()
        end

        local gf = getGunFeel()
        if gf then
            applyGunFeelTable(gf)
        end

        applyLighting()
        return self
    end

    function SpinAndHide:Set(keyOrTable, value)
        if type(keyOrTable) == "table" then
            for k, v in pairs(keyOrTable) do
                if Config[k] ~= nil then
                    Config[k] = v
                end
            end
        elseif type(keyOrTable) == "string" and Config[keyOrTable] ~= nil then
            Config[keyOrTable] = value
        end
        return self:Apply()
    end

    function SpinAndHide:Start()
        running = true
        self:Apply()
        return self
    end

    function SpinAndHide:Stop()
        running = false
        clearAllShooterVisuals()
        clearAllWorldVisuals()
        return self
    end

    function SpinAndHide:RestoreAll()
        clearAllShooterVisuals()
        clearAllWorldVisuals()
        restorePrompts()
        restoreGunFeel()
        restoreLighting()
        return self
    end

    -- Periodic ESP & Lighting update
    local lastEspTick = 0
    trackLocal(RunService.Heartbeat:Connect(function()
        if Ryn._Unloaded then
            SpinAndHide:Destroy()
            return
        end
        if not running then return end

        if Config.AntiLightsOut then
            applyLighting()
        end

        local now = os.clock()
        if now - lastEspTick < 0.2 then return end
        lastEspTick = now

        -- 1. ShooterESP
        if Config.ShooterESP then
            for _, p in ipairs(Players:GetPlayers()) do
                local char = p.Character
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                local head = char and char:FindFirstChild("Head")
                if p ~= LocalPlayer and char and hum and hum.Health > 0 and isShooter(p) then
                    local entry = shooterVisuals[p]
                    if not entry then
                        local hl = Instance.new("Highlight")
                        hl.Name = "RynShooterHL_" .. p.Name
                        hl.FillColor = Color3.fromRGB(255, 70, 70)
                        hl.OutlineColor = Color3.fromRGB(255, 220, 90)
                        hl.FillTransparency = 0.45
                        hl.OutlineTransparency = 0
                        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                        hl.Parent = EspFolder

                        local bb = Instance.new("BillboardGui")
                        bb.Name = "RynShooterTag_" .. p.Name
                        bb.AlwaysOnTop = true
                        bb.Size = UDim2.fromOffset(110, 22)
                        bb.StudsOffset = Vector3.new(0, 2.5, 0)
                        bb.Parent = EspFolder

                        local lbl = Instance.new("TextLabel")
                        lbl.BackgroundTransparency = 1
                        lbl.Size = UDim2.fromScale(1, 1)
                        lbl.Font = Enum.Font.Code
                        lbl.Text = "[SHOOTER]"
                        lbl.TextSize = 13
                        lbl.TextColor3 = Color3.fromRGB(255, 85, 85)
                        lbl.TextStrokeTransparency = 0.2
                        lbl.Parent = bb

                        entry = { Highlight = hl, Billboard = bb }
                        shooterVisuals[p] = entry
                    end
                    entry.Highlight.Adornee = char
                    entry.Highlight.Enabled = true
                    entry.Billboard.Adornee = head or char.PrimaryPart
                    entry.Billboard.Enabled = true
                elseif shooterVisuals[p] then
                    clearShooterVisual(p)
                end
            end
        elseif next(shooterVisuals) ~= nil then
            clearAllShooterVisuals()
        end

        -- 2. FloorGunESP & 3. MedkitAndReviveESP
        local activeTargets = {}
        if Config.FloorGunESP then
            local floorGuns = workspace:FindFirstChild("FloorGuns")
            if floorGuns then
                for _, item in ipairs(floorGuns:GetChildren()) do
                    activeTargets[item] = true
                    ensureWorldHighlight(item, Color3.fromRGB(90, 200, 255), Color3.fromRGB(255, 255, 255))
                end
            end
        end

        if Config.MedkitAndReviveESP then
            local map = workspace:FindFirstChild("Map")
            if map then
                local medkits = map:FindFirstChild("Medkits")
                if medkits then
                    for _, item in ipairs(medkits:GetChildren()) do
                        activeTargets[item] = true
                        ensureWorldHighlight(item, Color3.fromRGB(80, 255, 130), Color3.fromRGB(255, 255, 255))
                    end
                end
                local revives = map:FindFirstChild("ReviveSpots")
                if revives then
                    for _, item in ipairs(revives:GetChildren()) do
                        activeTargets[item] = true
                        ensureWorldHighlight(item, Color3.fromRGB(255, 210, 80), Color3.fromRGB(255, 255, 255))
                    end
                end
            end
        end

        for inst in pairs(worldVisuals) do
            if not activeTargets[inst] or not inst.Parent then
                clearWorldVisual(inst)
            end
        end
    end))

    trackLocal(Players.PlayerRemoving:Connect(function(p)
        clearShooterVisual(p)
    end))

    if RootGui then
        trackLocal(RootGui.Destroying:Connect(function()
            SpinAndHide:Destroy()
        end))
    end

    function SpinAndHide:Destroy()
        running = false
        for _, conn in ipairs(connections) do
            pcall(function() conn:Disconnect() end)
        end
        table.clear(connections)
        self:RestoreAll()
        if EspFolder and EspFolder.Parent then
            EspFolder:Destroy()
        end
    end

    Ryn.SpinAndHide = SpinAndHide
    return SpinAndHide
end
