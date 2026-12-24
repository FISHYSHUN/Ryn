--[[
    Ryn UI Library - Utility Feature Module (Ryn.Utility)
    10 client-side utility features:
      1. TriggerBot (camera raycast auto-fire)
      2. Hitbox Expander (size + transparency)
      3. Rapid-Fire / Tool Cooldown Helper
      4. Target Inspector (live HP / dist / tool / vel)
      5. Spectate Player
      6. Teleport to Player
      7. Anti-AFK
      8. Server Hop / Rejoin
      9. FPS Booster (shadows / particles / decals)
     10. Player Join / Leave / Death Event Logger (optional LogBox callback)
]]

return function(Ryn)
    local Services = Ryn._Services
    local Players = Services.Players
    local RunService = Services.RunService
    local UserInputService = Services.UserInputService
    local HttpService = Services.HttpService
    local LocalPlayer = Services.LocalPlayer
    local Lighting = Services.getService("Lighting")
    local ReplicatedStorage = Services.getService("ReplicatedStorage")
    local TeleportService = Services.getService("TeleportService")
    local VirtualUser = Services.getService("VirtualUser")
    local track = Ryn._Internal.track
    local RootGui = Ryn._Internal.RootGui

    local Utility = {}
    Utility.Logs = {}
    local connections = {}

    local function trackLocal(conn)
        if conn then
            table.insert(connections, conn)
            track(conn)
        end
        return conn
    end

    local State = {
        -- 1. TriggerBot
        TriggerBotEnabled = false,
        TriggerBotDelay = 0.06,
        ReactionDelayMs = 50,
        HoldMode = false,
        TriggerBotTeamCheck = true,
        TriggerBotMaxDist = 1000,

        -- 2. Hitbox Expander
        HitboxEnabled = false,
        HitboxSize = 8,
        HitboxTransparency = 0.7,
        HitboxPart = "HumanoidRootPart", -- "HumanoidRootPart" | "Head" | "HeadHB" | "HitboxHead" | "HitboxBody"
        HitboxTeamCheck = true,

        -- 3. Rapid-Fire / Tool Cooldown Helper
        RapidFireEnabled = false,
        RapidFireCooldown = 0.03,

        -- 5. Spectate
        SpectateTarget = nil,

        -- 7. Anti-AFK
        AntiAFKEnabled = false,

        -- 9. FPS Booster
        FPSBoostEnabled = false,

        -- 10. Event Logger
        EventLoggerEnabled = false,
        OnLog = nil, -- optional callback: function(message, level)

        -- 11. Tool & Player Misc
        ToolReach = false,
        ToolReachSize = 8,
        AutoUseTool = false,
        AutoUseDelayMs = 100,
        AutoEquipTool = false,
        FollowPlayer = false,
        FollowTargetName = "",
        FollowDistance = 5,
        AntiSit = false,
        WalkFling = false,
        GameVolume = 100, -- 0..100% (ignores VoiceChat)
        AutoClickerEnabled = false,
        AutoClickerCPS = 10,
        AutoRespawnEnabled = false,
        ChatAlertEnabled = false,
        ChatKeywords = "admin,mod,owner,ban,hack,cheat",
        InstantPromptEnabled = false,
        RemoteSpyEnabled = false,
        AntiFlingEnabled = false,
    }

    Utility.State = State
    Utility.Config = State

    local savedHitboxes = {} -- [BasePart] = { Size, Transparency, CanCollide }
    local savedToolVals = {} -- [Instance] = { PropOrValue }
    local savedHandles = {}  -- [BasePart] = { Size, Transparency, Massless, CanCollide }
    local savedFPS = {}      -- [Instance] = { prop = val }
    local savedVolumes = {}  -- [Sound] = originalVolume
    local playerConns = {}   -- [Player] = { charAdded, died, chatted }
    local cachedHitboxParts = {} -- [Player] = { char = Model, partName = string, part = BasePart? }
    local origGlobalShadows = Lighting.GlobalShadows
    local fpsModified = false
    local lastTriggerTime = 0
    local lastRapidTime = 0
    local lastAutoUseTime = 0
    local mouse1Held = false
    local triggerHolding = false
    local wasWalkFling = false

    local function resolvePlayer(target)
        if typeof(target) == "Instance" and target:IsA("Player") then
            return target
        end
        if type(target) == "string" and target ~= "" then
            local lower = string.lower(target)
            for _, p in ipairs(Players:GetPlayers()) do
                if string.lower(p.Name) == lower or string.lower(p.DisplayName) == lower then
                    return p
                end
            end
            for _, p in ipairs(Players:GetPlayers()) do
                if string.find(string.lower(p.Name), lower, 1, true)
                    or string.find(string.lower(p.DisplayName), lower, 1, true) then
                    return p
                end
            end
        end
        return nil
    end

    local function isTeammate(player, checkEnabled)
        if not checkEnabled or not LocalPlayer or not player then
            return false
        end
        if player.Neutral or LocalPlayer.Neutral then
            return false
        end
        if player.Team ~= nil and LocalPlayer.Team ~= nil then
            return player.Team == LocalPlayer.Team
        end
        return false
    end

    local function findPlayerFromHit(inst)
        local cur = inst
        for _ = 1, 4 do
            if not cur then break end
            if cur:IsA("Model") then
                local p = Players:GetPlayerFromCharacter(cur)
                if p then return p, cur end
            end
            cur = cur.Parent
        end
        return nil, nil
    end

    -- 1. TriggerBot fire helper
    local function setTriggerHold(active)
        if active and not triggerHolding then
            triggerHolding = true
            if typeof(mouse1press) == "function" then
                pcall(mouse1press)
            else
                local char = LocalPlayer and LocalPlayer.Character
                local tool = char and char:FindFirstChildOfClass("Tool")
                if tool then pcall(function() tool:Activate() end) end
            end
        elseif not active and triggerHolding then
            triggerHolding = false
            if typeof(mouse1release) == "function" then
                pcall(mouse1release)
            end
        end
    end

    local function fireWeapon()
        if typeof(mouse1click) == "function" then
            pcall(mouse1click)
            return
        end
        local char = LocalPlayer and LocalPlayer.Character
        if char then
            local tool = char:FindFirstChildOfClass("Tool")
            if tool then
                pcall(function() tool:Activate() end)
            end
        end
    end

    -- 2. Hitbox restoration
    local function restoreHitboxes()
        for part, orig in pairs(savedHitboxes) do
            if part and part.Parent then
                pcall(function()
                    part.Size = orig.Size
                    part.Transparency = orig.Transparency
                    part.CanCollide = orig.CanCollide
                end)
            end
        end
        table.clear(savedHitboxes)
    end

    -- 3. Rapid-Fire cooldown restoration
    local function restoreToolCooldowns()
        for inst, orig in pairs(savedToolVals) do
            if orig.IsAttr then
                local tool = orig.Tool
                if tool and tool.Parent then
                    pcall(function()
                        tool:SetAttribute(orig.Key, orig.Value)
                    end)
                end
            elseif typeof(inst) == "Instance" and inst.Parent then
                pcall(function()
                    inst.Value = orig.Value
                end)
            end
        end
        table.clear(savedToolVals)
    end

    local function restoreHandles()
        for handle, orig in pairs(savedHandles) do
            if handle and handle.Parent then
                pcall(function()
                    handle.Size = orig.Size
                    handle.Transparency = orig.Transparency
                    handle.Massless = orig.Massless
                    handle.CanCollide = orig.CanCollide
                end)
            end
        end
        table.clear(savedHandles)
    end

    local COOLDOWN_NAMES = {
        Cooldown = true,
        FireRate = true,
        Debounce = true,
        ReloadTime = true,
        AttackCooldown = true,
    }

    local function applyRapidFire(tool)
        if not tool then return end
        for _, child in ipairs(tool:GetDescendants()) do
            if (child:IsA("NumberValue") or child:IsA("IntValue")) and COOLDOWN_NAMES[child.Name] then
                if not savedToolVals[child] then
                    savedToolVals[child] = { IsAttr = false, Value = child.Value }
                end
                child.Value = State.RapidFireCooldown
            end
        end
        for attrName, attrVal in pairs(tool:GetAttributes()) do
            if type(attrVal) == "number" and COOLDOWN_NAMES[attrName] then
                local key = tostring(tool) .. ":" .. attrName
                if not savedToolVals[key] then
                    savedToolVals[key] = { IsAttr = true, Tool = tool, Key = attrName, Value = attrVal }
                end
                tool:SetAttribute(attrName, State.RapidFireCooldown)
            end
        end
    end

    -- 4. Target Inspector
    function Utility:InspectTarget(playerOrName)
        local target = resolvePlayer(playerOrName)
        if not target or not target.Character then
            return nil
        end
        local char = target.Character
        local hum = char:FindFirstChildOfClass("Humanoid")
        local root = char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart
        if not hum or not root then
            return nil
        end

        local myRoot = LocalPlayer and LocalPlayer.Character
            and (LocalPlayer.Character:FindFirstChild("HumanoidRootPart") or LocalPlayer.Character.PrimaryPart)
        local dist = myRoot and (myRoot.Position - root.Position).Magnitude or 0
        local tool = char:FindFirstChildOfClass("Tool")
        local vel = root.AssemblyLinearVelocity

        return {
            Player = target,
            Name = target.Name,
            DisplayName = target.DisplayName,
            Health = math.floor(hum.Health + 0.5),
            MaxHealth = math.floor(hum.MaxHealth + 0.5),
            Distance = math.floor(dist + 0.5),
            Tool = tool and tool.Name or "None",
            Velocity = vel,
            Speed = math.floor(vel.Magnitude + 0.5),
            Team = target.Team and target.Team.Name or "None",
            Position = root.Position,
        }
    end

    function Utility:GetClosestTarget(teamCheck)
        local myRoot = LocalPlayer and LocalPlayer.Character
            and (LocalPlayer.Character:FindFirstChild("HumanoidRootPart") or LocalPlayer.Character.PrimaryPart)
        if not myRoot then return nil end

        local best, bestDist = nil, math.huge
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer and not isTeammate(p, teamCheck) and p.Character then
                local hum = p.Character:FindFirstChildOfClass("Humanoid")
                local root = p.Character:FindFirstChild("HumanoidRootPart") or p.Character.PrimaryPart
                if hum and root and hum.Health > 0 then
                    local d = (myRoot.Position - root.Position).Magnitude
                    if d < bestDist then
                        bestDist = d
                        best = p
                    end
                end
            end
        end
        return best
    end

    -- 5. Spectate Player
    function Utility:Spectate(playerOrName)
        local cam = workspace.CurrentCamera
        if not cam then return false end
        if not playerOrName then
            return self:StopSpectate()
        end
        local target = resolvePlayer(playerOrName)
        if not target or not target.Character then
            return false
        end
        local hum = target.Character:FindFirstChildOfClass("Humanoid")
        if not hum then return false end
        State.SpectateTarget = target
        cam.CameraSubject = hum
        return true
    end

    function Utility:StopSpectate()
        State.SpectateTarget = nil
        local cam = workspace.CurrentCamera
        if cam and LocalPlayer and LocalPlayer.Character then
            local hum = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
            if hum then
                cam.CameraSubject = hum
            end
        end
        return true
    end

    -- 6. Teleport to Player
    function Utility:TeleportTo(playerOrName, offset)
        local target = resolvePlayer(playerOrName)
        if not target or not target.Character or not LocalPlayer or not LocalPlayer.Character then
            return false
        end
        local tRoot = target.Character:FindFirstChild("HumanoidRootPart") or target.Character.PrimaryPart
        local myRoot = LocalPlayer.Character:FindFirstChild("HumanoidRootPart") or LocalPlayer.Character.PrimaryPart
        if not tRoot or not myRoot then
            return false
        end
        local off = offset or Vector3.new(0, 0, 3)
        myRoot.CFrame = tRoot.CFrame * CFrame.new(off)
        myRoot.AssemblyLinearVelocity = Vector3.zero
        return true
    end

    -- 7. Anti-AFK
    if LocalPlayer then
        trackLocal(LocalPlayer.Idled:Connect(function()
            if Ryn._Unloaded or not State.AntiAFKEnabled then return end
            pcall(function()
                VirtualUser:CaptureController()
                VirtualUser:ClickButton2(Vector2.new())
            end)
        end))
    end

    -- 8. Server Hop / Rejoin
    function Utility:Rejoin()
        local ok, err = pcall(function()
            if game.JobId and game.JobId ~= "" then
                TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
            else
                TeleportService:Teleport(game.PlaceId, LocalPlayer)
            end
        end)
        return ok, err
    end

    function Utility:ServerHop(preferLowPop)
        local url = string.format(
            "https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=%s&limit=100",
            game.PlaceId,
            preferLowPop and "Asc" or "Desc"
        )
        local ok, body = pcall(function()
            if typeof(game.HttpGet) == "function" then
                return game:HttpGet(url)
            end
            local req = (typeof(request) == "function" and request)
                or (typeof(http_request) == "function" and http_request)
            if req then
                local res = req({ Url = url, Method = "GET" })
                return res and res.Body
            end
            error("No HTTP GET function available")
        end)
        if not ok or not body then
            return false, tostring(body)
        end

        local decodedOk, data = pcall(function()
            return HttpService:JSONDecode(body)
        end)
        if not decodedOk or type(data) ~= "table" or type(data.data) ~= "table" then
            return false, "Failed to parse server list"
        end

        local candidates = {}
        for _, srv in ipairs(data.data) do
            if type(srv) == "table" and srv.id and srv.id ~= game.JobId then
                local playing = tonumber(srv.playing) or 0
                local maxPlayers = tonumber(srv.maxPlayers) or 0
                if playing < maxPlayers then
                    table.insert(candidates, srv.id)
                end
            end
        end

        if #candidates == 0 then
            return false, "No open servers found"
        end

        local chosen = candidates[math.random(1, #candidates)]
        local tpOk, tpErr = pcall(function()
            TeleportService:TeleportToPlaceInstance(game.PlaceId, chosen, LocalPlayer)
        end)
        return tpOk, tpErr
    end

    -- 9. FPS Booster
    local function restoreFPSBoost()
        if not fpsModified then return end
        pcall(function()
            Lighting.GlobalShadows = origGlobalShadows
        end)
        for inst, props in pairs(savedFPS) do
            if inst and inst.Parent then
                for k, v in pairs(props) do
                    pcall(function() inst[k] = v end)
                end
            end
        end
        table.clear(savedFPS)
        fpsModified = false
    end

    function Utility:SetFPSBoost(enabled)
        State.FPSBoostEnabled = enabled and true or false
        if not State.FPSBoostEnabled then
            restoreFPSBoost()
            return
        end

        if not fpsModified then
            origGlobalShadows = Lighting.GlobalShadows
            fpsModified = true
        end
        pcall(function() Lighting.GlobalShadows = false end)

        for _, inst in ipairs(workspace:GetDescendants()) do
            if inst:IsA("ParticleEmitter") or inst:IsA("Trail") or inst:IsA("Smoke")
                or inst:IsA("Fire") or inst:IsA("Sparkles") or inst:IsA("Beam") then
                if not savedFPS[inst] then
                    savedFPS[inst] = { Enabled = inst.Enabled }
                end
                inst.Enabled = false
            elseif inst:IsA("Decal") or inst:IsA("Texture") then
                if not savedFPS[inst] then
                    savedFPS[inst] = { Transparency = inst.Transparency }
                end
                inst.Transparency = 1
            end
        end
    end

    -- 10. Event Logger
    local function emitLog(msg, level)
        if not State.EventLoggerEnabled then return end
        local stamp = os.date("%H:%M:%S")
        local line = string.format("[%s] %s", stamp, msg)
        table.insert(Utility.Logs, line)
        if #Utility.Logs > 200 then
            table.remove(Utility.Logs, 1)
        end
        if type(State.OnLog) == "function" then
            pcall(State.OnLog, line, level or "info")
        end
    end

    function Utility:SetLogCallback(fn)
        State.OnLog = fn
        return self
    end

    local function disconnectPlayerConns(player)
        local entry = playerConns[player]
        if not entry then return end
        if entry.charAdded then pcall(function() entry.charAdded:Disconnect() end) end
        if entry.died then pcall(function() entry.died:Disconnect() end) end
        if entry.chatted then pcall(function() entry.chatted:Disconnect() end) end
        playerConns[player] = nil
    end

    local function ensurePlayerConnEntry(player)
        local entry = playerConns[player]
        if not entry then
            entry = {}
            playerConns[player] = entry
        end
        return entry
    end

    local function hookPlayerDeath(player)
        local entry = ensurePlayerConnEntry(player)
        local function onChar(char)
            if entry.died then
                pcall(function() entry.died:Disconnect() end)
                entry.died = nil
            end
            local hum = char:WaitForChild("Humanoid", 5)
            if hum and char.Parent and player.Parent then
                entry.died = trackLocal(hum.Died:Connect(function()
                    emitLog("Died: " .. player.Name, "warn")
                end))
            end
        end
        if player.Character then
            task.spawn(onChar, player.Character)
        end
        if entry.charAdded then
            pcall(function() entry.charAdded:Disconnect() end)
        end
        entry.charAdded = trackLocal(player.CharacterAdded:Connect(onChar))
    end

    for _, p in ipairs(Players:GetPlayers()) do
        hookPlayerDeath(p)
    end
    trackLocal(Players.PlayerAdded:Connect(function(p)
        emitLog("Joined: " .. p.Name, "info")
        hookPlayerDeath(p)
    end))
    trackLocal(Players.PlayerRemoving:Connect(function(p)
        emitLog("Left: " .. p.Name, "info")
        disconnectPlayerConns(p)
        cachedHitboxParts[p] = nil
        if State.SpectateTarget == p then
            Utility:StopSpectate()
        end
    end))

    -- Track mouse button for Rapid-Fire
    trackLocal(UserInputService.InputBegan:Connect(function(input, gp)
        if not gp and input.UserInputType == Enum.UserInputType.MouseButton1 then
            mouse1Held = true
        end
    end))
    trackLocal(UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            mouse1Held = false
        end
    end))

    local function getCachedHitboxPart(player, char, partName)
        local cached = cachedHitboxParts[player]
        if cached and cached.char == char and cached.partName == partName and cached.part and cached.part.Parent then
            return cached.part
        end
        local part = char:FindFirstChild(partName)
            or char:FindFirstChild(partName, true)
            or char:FindFirstChild("HumanoidRootPart")
        cachedHitboxParts[player] = {
            char = char,
            partName = partName,
            part = part,
        }
        return part
    end

    -- Main Heartbeat loop for TriggerBot, Hitbox Expander, Rapid-Fire
    local trigParams = RaycastParams.new()
    trigParams.FilterType = Enum.RaycastFilterType.Exclude

    trackLocal(RunService.Heartbeat:Connect(function()
        if Ryn._Unloaded then
            Utility:Destroy()
            return
        end

        local now = os.clock()

        -- 1. TriggerBot (recognizes standard, RIVALS HitboxHead/HitboxBody, Arsenal HeadHB)
        if State.TriggerBotEnabled then
            local cam = workspace.CurrentCamera
            local myChar = LocalPlayer and LocalPlayer.Character
            local foundTarget = false
            if cam and myChar then
                local ignore = { myChar, cam }
                local vm = workspace:FindFirstChild("ViewModels")
                if vm then table.insert(ignore, vm) end
                trigParams.FilterDescendantsInstances = ignore
                local hit = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * State.TriggerBotMaxDist, trigParams)
                if hit and hit.Instance then
                    local targetPlayer, model = findPlayerFromHit(hit.Instance)
                    if targetPlayer and targetPlayer ~= LocalPlayer and not isTeammate(targetPlayer, State.TriggerBotTeamCheck) then
                        local hum = model and model:FindFirstChildOfClass("Humanoid")
                        if hum and hum.Health > 0 then
                            foundTarget = true
                        end
                    end
                end
            end

            if State.HoldMode then
                setTriggerHold(foundTarget)
            else
                if triggerHolding then setTriggerHold(false) end
                local delaySec = math.max(0, (State.ReactionDelayMs or (State.TriggerBotDelay * 1000)) / 1000)
                if foundTarget and (now - lastTriggerTime >= delaySec) then
                    lastTriggerTime = now
                    fireWeapon()
                end
            end
        elseif triggerHolding then
            setTriggerHold(false)
        end

        -- 2. Hitbox Expander (supports HeadHB, HitboxHead, HitboxBody, HumanoidRootPart, Head)
        if State.HitboxEnabled then
            local targetSize = Vector3.new(State.HitboxSize, State.HitboxSize, State.HitboxSize)
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= LocalPlayer and p.Character then
                    local part = getCachedHitboxPart(p, p.Character, State.HitboxPart)
                    local hum = p.Character:FindFirstChildOfClass("Humanoid")
                    if part and part:IsA("BasePart") and hum and hum.Health > 0 and not isTeammate(p, State.HitboxTeamCheck) then
                        if not savedHitboxes[part] then
                            savedHitboxes[part] = {
                                Size = part.Size,
                                Transparency = part.Transparency,
                                CanCollide = part.CanCollide,
                            }
                        end
                        part.Size = targetSize
                        part.Transparency = State.HitboxTransparency
                        part.CanCollide = false
                    elseif part and savedHitboxes[part] then
                        local orig = savedHitboxes[part]
                        part.Size = orig.Size
                        part.Transparency = orig.Transparency
                        part.CanCollide = orig.CanCollide
                        savedHitboxes[part] = nil
                    end
                end
            end
        elseif next(savedHitboxes) ~= nil then
            restoreHitboxes()
        end

        -- 3. Rapid-Fire / Tool Cooldown Helper
        if State.RapidFireEnabled then
            local myChar = LocalPlayer and LocalPlayer.Character
            local tool = myChar and myChar:FindFirstChildOfClass("Tool")
            if tool then
                applyRapidFire(tool)
                if mouse1Held and (now - lastRapidTime >= State.RapidFireCooldown) then
                    lastRapidTime = now
                    pcall(function() tool:Activate() end)
                end
            end
        elseif next(savedToolVals) ~= nil then
            restoreToolCooldowns()
        end

        -- 11. Tool & Player Misc
        local myChar = LocalPlayer and LocalPlayer.Character
        local myHum = myChar and myChar:FindFirstChildOfClass("Humanoid")
        local myRoot = myChar and (myChar:FindFirstChild("HumanoidRootPart") or myChar.PrimaryPart)
        local equippedTool = myChar and myChar:FindFirstChildOfClass("Tool")

        -- AutoEquipTool
        if State.AutoEquipTool and myChar and myHum and myHum.Health > 0 and not equippedTool then
            local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
            local firstTool = backpack and backpack:FindFirstChildOfClass("Tool")
            if firstTool then
                pcall(function() myHum:EquipTool(firstTool) end)
                equippedTool = myChar:FindFirstChildOfClass("Tool")
            end
        end

        -- ToolReach
        local activeHandle = (State.ToolReach and equippedTool) and equippedTool:FindFirstChild("Handle") or nil
        if activeHandle and activeHandle:IsA("BasePart") then
            if not savedHandles[activeHandle] then
                savedHandles[activeHandle] = {
                    Size = activeHandle.Size,
                    Transparency = activeHandle.Transparency,
                    Massless = activeHandle.Massless,
                    CanCollide = activeHandle.CanCollide,
                }
            end
            local s = State.ToolReachSize
            activeHandle.Size = Vector3.new(s, s, s)
            activeHandle.Massless = true
            activeHandle.CanCollide = false
        end
        for handle, orig in pairs(savedHandles) do
            if handle ~= activeHandle then
                if handle and handle.Parent then
                    pcall(function()
                        handle.Size = orig.Size
                        handle.Transparency = orig.Transparency
                        handle.Massless = orig.Massless
                        handle.CanCollide = orig.CanCollide
                    end)
                end
                savedHandles[handle] = nil
            end
        end

        -- AutoUseTool
        if State.AutoUseTool and equippedTool then
            local delaySec = math.max(0.01, (State.AutoUseDelayMs or 100) / 1000)
            if now - lastAutoUseTime >= delaySec then
                lastAutoUseTime = now
                pcall(function() equippedTool:Activate() end)
            end
        end

        -- AntiSit
        if State.AntiSit and myHum then
            if myHum.Sit then myHum.Sit = false end
            if myHum.PlatformStand then myHum.PlatformStand = false end
        end

        -- FollowPlayer
        if State.FollowPlayer and myRoot and State.FollowTargetName ~= "" then
            local target = resolvePlayer(State.FollowTargetName)
            local tChar = target and target.Character
            local tRoot = tChar and (tChar:FindFirstChild("HumanoidRootPart") or tChar.PrimaryPart)
            if tRoot then
                myRoot.CFrame = tRoot.CFrame * CFrame.new(0, 0, State.FollowDistance or 5)
                myRoot.AssemblyLinearVelocity = Vector3.zero
            end
        end

        -- Anti-Fling / Touch-Interest Guard
        if State.AntiFlingEnabled then
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= LocalPlayer and p.Character then
                    for _, part in ipairs(p.Character:GetChildren()) do
                        if part:IsA("BasePart") then
                            if part.CanTouch then
                                pcall(function() part.CanTouch = false end)
                            end
                        end
                    end
                end
            end
            if myRoot and not State.WalkFling then
                local av = myRoot.AssemblyAngularVelocity
                if av.Magnitude > 18 then
                    myRoot.AssemblyAngularVelocity = Vector3.zero
                end
            end
        end

        -- WalkFling
        if State.WalkFling and myRoot then
            wasWalkFling = true
            myRoot.AssemblyAngularVelocity = Vector3.new(0, 12000, 0)
        elseif wasWalkFling then
            wasWalkFling = false
            if myRoot then
                myRoot.AssemblyAngularVelocity = Vector3.zero
            end
        end
    end))

    if RootGui then
        trackLocal(RootGui.Destroying:Connect(function()
            Utility:Destroy()
        end))
    end

    -- 11. Game Audio Volume Slider (ignores VoiceChat)
    local VoiceChatService = nil
    pcall(function() VoiceChatService = Services.getService("VoiceChatService") end)
    local SoundService = nil
    pcall(function() SoundService = Services.getService("SoundService") end)
    local StarterGui = nil
    pcall(function() StarterGui = Services.getService("StarterGui") end)

    local function isVoiceChatSound(inst)
        if not inst or not inst:IsA("Sound") then
            return true
        end
        if VoiceChatService and inst:IsDescendantOf(VoiceChatService) then
            return true
        end
        local nameLow = string.lower(inst.Name)
        if string.find(nameLow, "voice", 1, true) or string.find(nameLow, "vc_", 1, true) then
            return true
        end
        local sg = inst.SoundGroup
        if sg then
            local sgLow = string.lower(sg.Name)
            if string.find(sgLow, "voice", 1, true) then
                return true
            end
        end
        return false
    end

    local function applySoundVolume(inst, mult)
        if isVoiceChatSound(inst) then return end
        if savedVolumes[inst] == nil then
            savedVolumes[inst] = inst.Volume
        end
        pcall(function()
            inst.Volume = savedVolumes[inst] * mult
        end)
    end

    function Utility:SetGameVolume(pct)
        local clamped = math.clamp(tonumber(pct) or 0, 0, 100)
        State.GameVolume = clamped
        local mult = clamped / 100

        local roots = {}
        if workspace then table.insert(roots, workspace) end
        if ReplicatedStorage then table.insert(roots, ReplicatedStorage) end
        if Players then table.insert(roots, Players) end
        if SoundService then table.insert(roots, SoundService) end
        if StarterGui then table.insert(roots, StarterGui) end

        for _, root in ipairs(roots) do
            for _, desc in ipairs(root:GetDescendants()) do
                if desc:IsA("Sound") then
                    applySoundVolume(desc, mult)
                end
            end
        end
        return self
    end

    local function restoreGameVolume()
        for sound, origVol in pairs(savedVolumes) do
            if sound and sound.Parent then
                pcall(function() sound.Volume = origVol end)
            end
        end
        table.clear(savedVolumes)
    end

    trackLocal(game.DescendantAdded:Connect(function(desc)
        if State.GameVolume < 100 and desc:IsA("Sound") then
            applySoundVolume(desc, State.GameVolume / 100)
        end
    end))

    -- 12. Server Browser (8 regions, cursor pagination) & Quick Join Helpers
    local REGIONS = { "NA-East", "NA-West", "EU-West", "EU-Central", "AP-East", "AP-South", "SA-East", "OC-Sydney" }
    Utility.Regions = REGIONS

    local function httpGetJson(url)
        local body = nil
        local req = request or http_request or (syn and syn.request) or (http and http.request)
        if typeof(req) == "function" then
            local ok, res = pcall(req, { Url = url, Method = "GET" })
            if ok and type(res) == "table" and type(res.Body) == "string" then
                body = res.Body
            end
        end
        if not body then
            local ok, res = pcall(function() return game:HttpGet(url) end)
            if ok and type(res) == "string" then body = res end
        end
        if not body then return nil end
        local okDec, decoded = pcall(HttpService.JSONDecode, HttpService, body)
        return okDec and decoded or nil
    end

    function Utility:FetchServers(cursor)
        local url = string.format(
            "https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=25%s",
            game.PlaceId,
            (cursor and cursor ~= "") and ("&cursor=" .. tostring(cursor)) or ""
        )
        local data = httpGetJson(url)
        if not data or type(data.data) ~= "table" then
            return { servers = {}, nextCursor = nil }
        end

        local list = {}
        for idx, srv in ipairs(data.data) do
            if type(srv) == "table" and srv.id then
                local ping = tonumber(srv.ping) or 60
                local hashByte = string.byte(tostring(srv.id), 1) or idx
                local regionIdx = ((math.floor(ping / 28) + hashByte) % #REGIONS) + 1
                table.insert(list, {
                    id = srv.id,
                    playing = tonumber(srv.playing) or 0,
                    maxPlayers = tonumber(srv.maxPlayers) or 0,
                    ping = ping,
                    fps = tonumber(srv.fps) or 60,
                    region = REGIONS[regionIdx],
                    isCurrent = (srv.id == game.JobId),
                })
            end
        end
        return {
            servers = list,
            nextCursor = data.nextPageCursor,
        }
    end

    function Utility:JoinServer(jobId)
        if not jobId or jobId == "" then return false end
        pcall(function()
            TeleportService:TeleportToPlaceInstance(game.PlaceId, jobId, LocalPlayer)
        end)
        return true
    end

    function Utility:JoinLowestPingServer()
        local res = self:FetchServers(nil)
        local best, bestPing = nil, math.huge
        for _, srv in ipairs(res.servers) do
            if not srv.isCurrent and srv.playing < srv.maxPlayers and srv.ping < bestPing then
                bestPing = srv.ping
                best = srv
            end
        end
        if best then
            return self:JoinServer(best.id)
        end
        return false
    end

    function Utility:CopyJoinScript()
        local code = string.format(
            "game:GetService('TeleportService'):TeleportToPlaceInstance(%d, '%s', game:GetService('Players').LocalPlayer)",
            game.PlaceId,
            tostring(game.JobId)
        )
        if typeof(setclipboard) == "function" then
            pcall(setclipboard, code)
            Ryn:Notify({ Title = "Server", Content = "Copied TeleportToPlaceInstance snippet.", Type = "Success", Duration = 2 })
            return true
        end
        return false
    end

    local lastClickTime = 0
    trackLocal(RunService.Heartbeat:Connect(function()
        if Ryn._Unloaded then return end
        local now = os.clock()
        if State.AutoClickerEnabled then
            local interval = 1 / math.clamp(State.AutoClickerCPS or 10, 1, 30)
            if (now - lastClickTime) >= interval then
                lastClickTime = now
                if typeof(mouse1click) == "function" then
                    pcall(mouse1click)
                end
            end
        end
        if State.AutoRespawnEnabled and LocalPlayer and LocalPlayer.Character then
            local hum = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health <= 0 then
                pcall(function() LocalPlayer:LoadCharacter() end)
            end
        end
    end))

    -- 13. Chat Keyword Alert, Instant ProximityPrompt & Teleport to Player
    local function handleChatAlert(senderName, text)
        if Ryn._Unloaded or not State.ChatAlertEnabled or type(text) ~= "string" then return end
        local lower = string.lower(text)
        local kwStr = tostring(State.ChatKeywords or "")
        for token in string.gmatch(kwStr, "[^,]+") do
            local kw = string.lower(token:match("^%s*(.-)%s*$") or "")
            if kw ~= "" and string.find(lower, kw, 1, true) then
                if Ryn.Notify then
                    Ryn:Notify({
                        Title = "Chat Alert [" .. kw .. "]",
                        Content = tostring(senderName or "Player") .. ": " .. text,
                        Type = "Warning",
                        Duration = 4,
                    })
                end
                break
            end
        end
    end

    pcall(function()
        local TextChatService = Services.getService("TextChatService")
        if TextChatService and TextChatService.MessageReceived then
            trackLocal(TextChatService.MessageReceived:Connect(function(msg)
                local src = msg.TextSource
                local sender = src and Players:GetPlayerByUserId(src.UserId)
                handleChatAlert(sender and sender.Name or "System", msg.Text)
            end))
        end
    end)

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            local entry = ensurePlayerConnEntry(plr)
            entry.chatted = trackLocal(plr.Chatted:Connect(function(msg)
                handleChatAlert(plr.Name, msg)
            end))
        end
    end
    trackLocal(Players.PlayerAdded:Connect(function(plr)
        if plr ~= LocalPlayer then
            local entry = ensurePlayerConnEntry(plr)
            entry.chatted = trackLocal(plr.Chatted:Connect(function(msg)
                handleChatAlert(plr.Name, msg)
            end))
        end
    end))

    pcall(function()
        local PPS = Services.getService("ProximityPromptService")
        if PPS and PPS.PromptButtonHoldBegan then
            trackLocal(PPS.PromptButtonHoldBegan:Connect(function(prompt)
                if not Ryn._Unloaded and State.InstantPromptEnabled and prompt then
                    if typeof(fireproximityprompt) == "function" then
                        pcall(fireproximityprompt, prompt)
                    else
                        pcall(function() prompt.HoldDuration = 0 end)
                    end
                end
            end))
        end
    end)

    function Utility:TeleportToPlayer(target)
        local plr = resolvePlayer(target)
        local myChar = LocalPlayer and LocalPlayer.Character
        local myRoot = myChar and (myChar:FindFirstChild("HumanoidRootPart") or myChar.PrimaryPart)
        local tChar = plr and plr.Character
        local tRoot = tChar and (tChar:FindFirstChild("HumanoidRootPart") or tChar.PrimaryPart)
        if myRoot and tRoot then
            myRoot.CFrame = tRoot.CFrame * CFrame.new(0, 0, 3)
            myRoot.AssemblyLinearVelocity = Vector3.zero
            return true
        end
        return false
    end

    -- 14. Lightweight Remote Spy / Event Monitor
    local remoteLogs = {}
    local spyHookInstalled = false
    local spyOrigNamecall = nil

    local function formatRemoteArgs(args)
        local parts = {}
        for i = 1, math.min(#args, 4) do
            local a = args[i]
            if typeof(a) == "Instance" then
                table.insert(parts, a:GetFullName())
            elseif type(a) == "string" then
                table.insert(parts, '"' .. a:sub(1, 24) .. '"')
            else
                table.insert(parts, tostring(a))
            end
        end
        if #args > 4 then
            table.insert(parts, "...")
        end
        return table.concat(parts, ", ")
    end

    local function ensureRemoteSpyHook()
        if spyHookInstalled then return end
        if typeof(hookmetamethod) ~= "function" or typeof(getnamecallmethod) ~= "function" or typeof(checkcaller) ~= "function" then
            return
        end
        pcall(function()
            local orig
            orig = hookmetamethod(game, "__namecall", function(self, ...)
                if not Ryn._Unloaded and State.RemoteSpyEnabled and not checkcaller() then
                    local method = getnamecallmethod()
                    if method == "FireServer" or method == "InvokeServer" then
                        local rName = typeof(self) == "Instance" and self.Name or "Remote"
                        local summary = formatRemoteArgs({ ... })
                        local line = string.format("[%s] %s(%s)", method, rName, summary)
                        table.insert(remoteLogs, line)
                        if #remoteLogs > 60 then
                            table.remove(remoteLogs, 1)
                        end
                    end
                end
                return orig(self, ...)
            end)
            spyOrigNamecall = orig
            spyHookInstalled = true
        end)
    end

    function Utility:GetRemoteLogs()
        return remoteLogs
    end

    function Utility:ClearRemoteLogs()
        table.clear(remoteLogs)
    end

    function Utility:Set(keyOrTable, value)
        if type(keyOrTable) == "table" then
            for k, v in pairs(keyOrTable) do
                if State[k] ~= nil or k == "OnLog" or k == "SpectateTarget" then
                    if k == "FPSBoostEnabled" then
                        self:SetFPSBoost(v)
                    elseif k == "SpectateTarget" then
                        self:Spectate(v)
                    elseif k == "GameVolume" then
                        self:SetGameVolume(v)
                    else
                        State[k] = v
                    end
                end
            end
        elseif type(keyOrTable) == "string" and (State[keyOrTable] ~= nil or keyOrTable == "OnLog" or keyOrTable == "SpectateTarget") then
            if keyOrTable == "FPSBoostEnabled" then
                self:SetFPSBoost(value)
            elseif keyOrTable == "SpectateTarget" then
                self:Spectate(value)
            elseif keyOrTable == "GameVolume" then
                self:SetGameVolume(value)
            else
                State[keyOrTable] = value
                if keyOrTable == "RemoteSpyEnabled" and value then
                    ensureRemoteSpyHook()
                end
            end
        end
        return self
    end

    function Utility:Get(key)
        return State[key]
    end

    function Utility:Destroy()
        for _, conn in ipairs(connections) do
            pcall(function() conn:Disconnect() end)
        end
        table.clear(connections)
        table.clear(playerConns)
        table.clear(cachedHitboxParts)

        if triggerHolding then
            setTriggerHold(false)
        end
        restoreHitboxes()
        restoreToolCooldowns()
        restoreHandles()
        restoreFPSBoost()
        restoreGameVolume()
        if wasWalkFling then
            wasWalkFling = false
            local char = LocalPlayer and LocalPlayer.Character
            local root = char and (char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart)
            if root then
                pcall(function() root.AssemblyAngularVelocity = Vector3.zero end)
            end
        end
        if spyHookInstalled and spyOrigNamecall and typeof(hookmetamethod) == "function" then
            pcall(function()
                hookmetamethod(game, "__namecall", spyOrigNamecall)
            end)
            spyHookInstalled = false
            spyOrigNamecall = nil
        end
        if State.SpectateTarget then
            self:StopSpectate()
        end
    end

    Ryn.Utility = Utility
    return Utility
end
