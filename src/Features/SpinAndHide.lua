--[[
    Ryn UI Library - Spin and Hide Game Module (Ryn.SpinAndHide)
    Tailored to Spin and Hide (GameId 10775439496 / PlaceId 122378709558996).
    Detects Shooters via Character attributes (ShooterSlot, Gun) & HeldGun Model,
    modifies SpinShared.Config.Sprint / GunFeel / ProximityPrompts, and cleans up
    all highlights, billboards, and backups on RestoreAll() / Destroy().
]]

return function(Ryn)
    local Services = Ryn._Services
    local Players = Services.Players
    local RunService = Services.RunService
    local ReplicatedStorage = Services.getService("ReplicatedStorage")
    local Lighting = Services.getService("Lighting")
    local LocalPlayer = Services.LocalPlayer
    local track = Ryn._Internal.track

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
        SurvivorESP = false,
        FloorGunESP = false,
        MedkitAndReviveESP = false,
        HidingESP = false,
        InstantInteract = false,
        NoGunRecoil = false,
        NoGunSpread = false,
        AntiLightsOut = false,
        InfiniteStamina = false,
        NoStaminaDebuffs = false,
        SprintSpeedBoost = false,
        SprintSpeed = 28,
        AutoGrabFloorGun = false,
        ShooterColor = Color3.fromRGB(255, 78, 96),
        SurvivorColor = Color3.fromRGB(92, 230, 145),
        FloorGunColor = Color3.fromRGB(255, 205, 85),
        MedkitColor = Color3.fromRGB(92, 230, 145),
        ReviveColor = Color3.fromRGB(110, 195, 255),
        HidingColor = Color3.fromRGB(175, 145, 255),
    }

    SpinAndHide.Config = Config

    local espObjects = {} -- [instance] = { Highlight = Highlight, Billboard = BillboardGui }
    local promptBackups = {} -- [ProximityPrompt] = HoldDuration
    local gunFeelBackups = {} -- [fnName] = origFn
    local sprintBackups = {} -- [key] = origVal
    local lobbyBackups = {} -- [key] = origVal
    local lightingBackup = nil
    local recoilScaleBackup = nil

    local cachedConfigMod = nil
    local cachedGunFeel = nil

    local function getSharedModule(name)
        if not ReplicatedStorage then return nil end
        local shared = ReplicatedStorage:FindFirstChild("SpinShared")
        local mod = shared and shared:FindFirstChild(name)
        if mod and mod:IsA("ModuleScript") then
            local ok, res = pcall(require, mod)
            if ok and type(res) == "table" then
                return res
            end
        end
        return nil
    end

    local function getConfigMod()
        if not cachedConfigMod then
            cachedConfigMod = getSharedModule("Config")
        end
        return cachedConfigMod
    end

    local function getGunFeel()
        if not cachedGunFeel then
            cachedGunFeel = getSharedModule("GunFeel")
        end
        return cachedGunFeel
    end

    local function clearEspFor(inst)
        local rec = espObjects[inst]
        if rec then
            if rec.Highlight then pcall(function() rec.Highlight:Destroy() end) end
            if rec.Billboard then pcall(function() rec.Billboard:Destroy() end) end
            espObjects[inst] = nil
        end
    end

    local function clearAllEsp()
        for inst in pairs(espObjects) do
            clearEspFor(inst)
        end
    end

    local function ensureEsp(target, color, labelText)
        if not target or not target.Parent then return end
        local rec = espObjects[target]
        if not rec then
            rec = {}
            espObjects[target] = rec
        end

        if not rec.Highlight or not rec.Highlight.Parent then
            local hl = Instance.new("Highlight")
            hl.Name = "RynSH_HL"
            hl.FillTransparency = 0.72
            hl.OutlineTransparency = 0.1
            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            hl.Adornee = target
            hl.Parent = target
            rec.Highlight = hl
        end
        rec.Highlight.FillColor = color
        rec.Highlight.OutlineColor = color

        local adornee = target:IsA("Model") and (target.PrimaryPart or target:FindFirstChildWhichIsA("BasePart")) or target
        if labelText and adornee and adornee:IsA("BasePart") then
            if not rec.Billboard or not rec.Billboard.Parent then
                local bb = Instance.new("BillboardGui")
                bb.Name = "RynSH_BB"
                bb.AlwaysOnTop = true
                bb.Size = UDim2.fromOffset(140, 22)
                bb.StudsOffset = Vector3.new(0, 2.5, 0)
                bb.Adornee = adornee
                bb.Parent = adornee

                local lbl = Instance.new("TextLabel")
                lbl.Name = "Tag"
                lbl.BackgroundTransparency = 1
                lbl.Size = UDim2.fromScale(1, 1)
                lbl.Font = Enum.Font.Code
                lbl.TextSize = 12
                lbl.TextStrokeTransparency = 0.15
                lbl.Parent = bb

                rec.Billboard = bb
            end
            local tag = rec.Billboard:FindFirstChild("Tag")
            if tag then
                tag.Text = labelText
                tag.TextColor3 = color
            end
        elseif rec.Billboard then
            pcall(function() rec.Billboard:Destroy() end)
            rec.Billboard = nil
        end
    end

    -- Accurate Spin and Hide Shooter detection:
    -- Observed on live Shooter characters: Character:GetAttribute("ShooterSlot"),
    -- Character:GetAttribute("Gun"), and Character:FindFirstChild("HeldGun") (Model).
    local function getPlayerRoleInfo(player)
        local char = player.Character
        if not char then
            return false, nil
        end

        local gunAttr = char:GetAttribute("Gun")
        local shooterSlot = char:GetAttribute("ShooterSlot")
        local heldGun = char:FindFirstChild("HeldGun")
        local tool = char:FindFirstChildOfClass("Tool")
        local roleAttr = player:GetAttribute("Role")

        local isShooter = (shooterSlot ~= nil)
            or (type(gunAttr) == "string" and gunAttr ~= "")
            or (heldGun ~= nil)
            or (tool ~= nil)
            or (roleAttr == "SHOOTER")

        local gunName = (type(gunAttr) == "string" and gunAttr ~= "" and gunAttr)
            or (tool and tool.Name)
            or "Gun"

        return isShooter, gunName
    end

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

    local function applyAllPrompts()
        for _, desc in ipairs(workspace:GetDescendants()) do
            if desc:IsA("ProximityPrompt") then
                applyPrompt(desc)
            end
        end
    end

    local function applyGunFeel()
        local gf = getGunFeel()
        if not gf then return end

        local recoilFns = { "kick", "gunKickCF", "climbCurve", "newRecoil" }
        for _, fnName in ipairs(recoilFns) do
            if type(gf[fnName]) == "function" or gunFeelBackups[fnName] then
                if Config.NoGunRecoil then
                    if not gunFeelBackups[fnName] then
                        gunFeelBackups[fnName] = gf[fnName]
                    end
                    if fnName == "gunKickCF" then
                        gf[fnName] = function() return CFrame.identity end
                    elseif fnName == "climbCurve" then
                        gf[fnName] = function() return 0, 0 end
                    elseif fnName == "newRecoil" then
                        gf[fnName] = function() return { x = 0, y = 0, z = 0 } end
                    else
                        gf[fnName] = function() return 0 end
                    end
                elseif gunFeelBackups[fnName] then
                    gf[fnName] = gunFeelBackups[fnName]
                    gunFeelBackups[fnName] = nil
                end
            end
        end

        if type(gf.spread) == "function" or gunFeelBackups.spread then
            if Config.NoGunSpread then
                if not gunFeelBackups.spread then
                    gunFeelBackups.spread = gf.spread
                end
                gf.spread = function() return 0 end
            elseif gunFeelBackups.spread then
                gf.spread = gunFeelBackups.spread
                gunFeelBackups.spread = nil
            end
        end

        local cfgMod = getConfigMod()
        if cfgMod and cfgMod.RecoilScale ~= nil then
            if Config.NoGunRecoil then
                if recoilScaleBackup == nil then
                    recoilScaleBackup = cfgMod.RecoilScale
                end
                cfgMod.RecoilScale = 0
            elseif recoilScaleBackup ~= nil then
                cfgMod.RecoilScale = recoilScaleBackup
                recoilScaleBackup = nil
            end
        end
    end

    local function setSprintField(tbl, backupTbl, key, active, val)
        if type(tbl) ~= "table" or tbl[key] == nil then return end
        if active then
            if backupTbl[key] == nil then
                backupTbl[key] = tbl[key]
            end
            tbl[key] = val
        elseif backupTbl[key] ~= nil then
            tbl[key] = backupTbl[key]
            backupTbl[key] = nil
        end
    end

    local function applySprintAndStamina()
        local cfgMod = getConfigMod()
        if not cfgMod then return end

        local sprintTbl = cfgMod.Sprint
        if type(sprintTbl) == "table" then
            -- Infinite Stamina
            setSprintField(sprintTbl, sprintBackups, "Full", Config.InfiniteStamina, 9999)
            setSprintField(sprintTbl, sprintBackups, "Refill", Config.InfiniteStamina, 9999)
            setSprintField(sprintTbl, sprintBackups, "RunMin", Config.InfiniteStamina, 0)

            -- Remove Stamina Debuffs (regen delay, ease slowdown, rested gates, breath audio)
            local noDebuff = Config.NoStaminaDebuffs or Config.InfiniteStamina
            setSprintField(sprintTbl, sprintBackups, "Delay", noDebuff, 0)
            setSprintField(sprintTbl, sprintBackups, "Rested", noDebuff, 0)
            setSprintField(sprintTbl, sprintBackups, "RestedAuto", noDebuff, 0)
            if Config.NoStaminaDebuffs then
                setSprintField(sprintTbl, sprintBackups, "EaseUp", true, 999)
                setSprintField(sprintTbl, sprintBackups, "EaseDown", true, 999)
                setSprintField(sprintTbl, sprintBackups, "EaseTime", true, 0)
            else
                setSprintField(sprintTbl, sprintBackups, "EaseUp", false)
                setSprintField(sprintTbl, sprintBackups, "EaseDown", false)
                setSprintField(sprintTbl, sprintBackups, "EaseTime", false)
            end
        end

        local lobbyTbl = cfgMod.Lobby
        if type(lobbyTbl) == "table" then
            setSprintField(lobbyTbl, lobbyBackups, "SprintSpeed", Config.SprintSpeedBoost, Config.SprintSpeed)
            setSprintField(lobbyTbl, lobbyBackups, "WalkSpeed", Config.SprintSpeedBoost, math.max(12, Config.SprintSpeed * 0.65))
        end
    end

    local function applyLighting()
        if Config.AntiLightsOut then
            if not lightingBackup then
                lightingBackup = {
                    Brightness = Lighting.Brightness,
                    FogEnd = Lighting.FogEnd,
                    Ambient = Lighting.Ambient,
                    OutdoorAmbient = Lighting.OutdoorAmbient,
                    ClockTime = Lighting.ClockTime,
                }
            end
            Lighting.Brightness = 2.5
            Lighting.FogEnd = 100000
            Lighting.Ambient = Color3.fromRGB(145, 145, 155)
            Lighting.OutdoorAmbient = Color3.fromRGB(145, 145, 155)
        elseif lightingBackup then
            for prop, val in pairs(lightingBackup) do
                pcall(function() Lighting[prop] = val end)
            end
            lightingBackup = nil
        end
    end

    local function getNearestInFolder(folder)
        local char = LocalPlayer and LocalPlayer.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not root or not folder then return nil, math.huge end

        local best, bestDist = nil, math.huge
        for _, item in ipairs(folder:GetChildren()) do
            local pos = nil
            if item:IsA("BasePart") then
                pos = item.Position
            elseif item:IsA("Model") then
                local p = item.PrimaryPart or item:FindFirstChildWhichIsA("BasePart", true)
                pos = p and p.Position
            end
            if pos then
                local d = (pos - root.Position).Magnitude
                if d < bestDist then
                    bestDist = d
                    best = item
                end
            end
        end
        return best, bestDist
    end

    local function interactWithItem(item)
        local char = LocalPlayer and LocalPlayer.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not root or not item then return false end

        local part = item:IsA("BasePart") and item or item:FindFirstChildWhichIsA("BasePart", true)
        if not part then return false end

        local oldCFrame = root.CFrame
        root.CFrame = part.CFrame + Vector3.new(0, 3, 0)
        local prompt = item:FindFirstChildWhichIsA("ProximityPrompt", true)
        if prompt and typeof(fireproximityprompt) == "function" then
            task.delay(0.05, function()
                pcall(fireproximityprompt, prompt)
            end)
        end
        task.delay(0.18, function()
            if root and root.Parent then
                root.CFrame = oldCFrame
            end
        end)
        return true
    end

    function SpinAndHide:GrabNearestGun()
        local fg = workspace:FindFirstChild("FloorGuns")
        local best = fg and getNearestInFolder(fg)
        if best then
            return interactWithItem(best)
        end
        return false
    end

    function SpinAndHide:TeleportNearestMedkit()
        local map = workspace:FindFirstChild("Map")
        local mk = map and map:FindFirstChild("Medkits")
        local best = mk and getNearestInFolder(mk)
        if best then
            return interactWithItem(best)
        end
        return false
    end

    local lastUpdate = 0
    local function onHeartbeat()
        local now = os.clock()
        if Config.AntiLightsOut then
            applyLighting()
        end

        -- Enforce Sprint Speed directly on Humanoid if boosted and moving faster than default
        if Config.SprintSpeedBoost then
            local char = LocalPlayer and LocalPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if hum and hum.WalkSpeed > 14 and hum.WalkSpeed < Config.SprintSpeed then
                hum.WalkSpeed = Config.SprintSpeed
            end
        end

        if now - lastUpdate < 0.2 then
            return
        end
        lastUpdate = now

        -- Auto-grab dropped FloorGun if within 18 studs
        if Config.AutoGrabFloorGun then
            local fg = workspace:FindFirstChild("FloorGuns")
            local best, dist = getNearestInFolder(fg)
            if best and dist <= 18 then
                local prompt = best:FindFirstChildWhichIsA("ProximityPrompt", true)
                if prompt and typeof(fireproximityprompt) == "function" then
                    pcall(fireproximityprompt, prompt)
                end
            end
        end

        -- Player Role ESP (Shooters vs Survivors)
        local activeSet = {}
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer and p.Character then
                local isShooter, gunName = getPlayerRoleInfo(p)
                if isShooter and Config.ShooterESP then
                    activeSet[p.Character] = true
                    ensureEsp(p.Character, Config.ShooterColor, "[SHOOTER] " .. gunName)
                elseif not isShooter and Config.SurvivorESP and not p.Character:GetAttribute("InLobby") then
                    activeSet[p.Character] = true
                    ensureEsp(p.Character, Config.SurvivorColor, "[SURVIVOR]")
                end
            end
        end

        -- FloorGuns ESP
        if Config.FloorGunESP then
            local fg = workspace:FindFirstChild("FloorGuns")
            if fg then
                for _, item in ipairs(fg:GetChildren()) do
                    activeSet[item] = true
                    ensureEsp(item, Config.FloorGunColor, "[GUN] " .. item.Name)
                end
            end
        end

        -- Medkits, ReviveSpots, Hiding ESP
        local map = workspace:FindFirstChild("Map")
        if map then
            if Config.MedkitAndReviveESP then
                local medkits = map:FindFirstChild("Medkits")
                if medkits then
                    for _, item in ipairs(medkits:GetChildren()) do
                        activeSet[item] = true
                        ensureEsp(item, Config.MedkitColor, "[MEDKIT]")
                    end
                end
                local revives = map:FindFirstChild("ReviveSpots")
                if revives then
                    for _, item in ipairs(revives:GetChildren()) do
                        local prompt = item:FindFirstChildWhichIsA("ProximityPrompt", true)
                        if prompt and prompt.Enabled then
                            activeSet[item] = true
                            ensureEsp(item, Config.ReviveColor, "[REVIVE]")
                        end
                    end
                end
            end

            if Config.HidingESP then
                local hiding = map:FindFirstChild("Hiding")
                if hiding then
                    for _, item in ipairs(hiding:GetChildren()) do
                        activeSet[item] = true
                        ensureEsp(item, Config.HidingColor, nil)
                    end
                end
            end
        end

        for inst in pairs(espObjects) do
            if not activeSet[inst] or not inst.Parent then
                clearEspFor(inst)
            end
        end
    end

    function SpinAndHide:Set(key, val)
        if Config[key] ~= nil then
            Config[key] = val
            self:Apply()
        end
        return self
    end

    function SpinAndHide:Apply()
        applyAllPrompts()
        applyGunFeel()
        applySprintAndStamina()
        applyLighting()
        if not (Config.ShooterESP or Config.SurvivorESP or Config.FloorGunESP or Config.MedkitAndReviveESP or Config.HidingESP) then
            clearAllEsp()
        end
        return self
    end

    function SpinAndHide:RestoreAll()
        Config.ShooterESP = false
        Config.SurvivorESP = false
        Config.FloorGunESP = false
        Config.MedkitAndReviveESP = false
        Config.HidingESP = false
        Config.InstantInteract = false
        Config.NoGunRecoil = false
        Config.NoGunSpread = false
        Config.AntiLightsOut = false
        Config.InfiniteStamina = false
        Config.NoStaminaDebuffs = false
        Config.SprintSpeedBoost = false
        Config.AutoGrabFloorGun = false

        clearAllEsp()
        for prompt, origDur in pairs(promptBackups) do
            if prompt and prompt.Parent then
                pcall(function() prompt.HoldDuration = origDur end)
            end
            promptBackups[prompt] = nil
        end
        applyGunFeel()
        applySprintAndStamina()
        applyLighting()
        return self
    end

    function SpinAndHide:Start()
        trackLocal(RunService.Heartbeat:Connect(onHeartbeat))
        trackLocal(workspace.DescendantAdded:Connect(function(desc)
            if Config.InstantInteract and desc:IsA("ProximityPrompt") then
                applyPrompt(desc)
            end
        end))
        return self
    end

    function SpinAndHide:Stop()
        clearAllEsp()
    end

    function SpinAndHide:Destroy()
        self:RestoreAll()
        for _, conn in ipairs(connections) do
            pcall(function() conn:Disconnect() end)
        end
        table.clear(connections)
    end

    local prevUnload = Ryn.Unload
    function Ryn:Unload(...)
        SpinAndHide:Destroy()
        return prevUnload(self, ...)
    end

    Ryn.SpinAndHide = SpinAndHide
    SpinAndHide:Start()
    return SpinAndHide
end
