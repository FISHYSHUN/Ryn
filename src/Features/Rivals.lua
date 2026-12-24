--[[
    Ryn UI Library - RIVALS Game Feature Module (Ryn.Rivals)
    Contains only client-side features that genuinely affect server-side
    gameplay in RIVALS:
      1. RIVALS Hitbox Expander (HitboxHead / HitboxBody)
      2. No Camera Recoil & Spread Stabilizer (ItemLibrary.Items)
      3. RIVALS Hitbox TriggerBot
      4. Replicating Movement Mods (AlwaysSprint & SlideBoost)
]]

return function(Ryn)
    local Services = Ryn._Services
    local Players = Services.Players
    local RunService = Services.RunService
    local UserInputService = Services.UserInputService
    local LocalPlayer = Services.LocalPlayer
    local ReplicatedStorage = Services.getService("ReplicatedStorage")
    local VirtualInputManager = Services.getService("VirtualInputManager")
    local track = Ryn._Internal.track
    local RootGui = Ryn._Internal.RootGui

    local Rivals = {}
    local connections = {}

    local function trackLocal(conn)
        if conn then
            table.insert(connections, conn)
            track(conn)
        end
        return conn
    end

    local Config = {
        -- 1. RIVALS Hitbox Expander
        ExpandHead = false,
        HeadScale = 2.5,
        ExpandBody = false,
        BodyScale = 2.0,
        HitboxTransparency = 0.7,
        TeamCheck = true,

        -- 2. No Camera Recoil & Spread Stabilizer
        NoCameraRecoil = false,

        -- 3. RIVALS Hitbox TriggerBot
        TriggerBot = false,
        TriggerDelayMs = 50,

        -- 4. Replicating Movement Mods
        AlwaysSprint = false,
        SlideBoost = false,
        SlideBoostPower = 75,
        SlideJumpBoost = false,
        SlideJumpPower = 58,
    }

    Rivals.Config = Config

    local HEAD_PARTS = {
        HitboxHead = true,
        PhysicalHitboxHead = true,
        HitboxHeadSmall = true,
    }
    local BODY_PARTS = {
        HitboxBody = true,
        HitboxBodySmall = true,
    }
    local TRIGGER_PARTS = {
        HitboxHead = true,
        PhysicalHitboxHead = true,
        HitboxHeadSmall = true,
        HitboxBody = true,
        HitboxBodySmall = true,
        Head = true,
    }

    local itemBackups = {} -- [itemTable] = { [field] = origValue }
    local hitboxBackups = {} -- [BasePart] = { Size, Transparency, CanCollide, Massless }
    local cachedLibrary = nil
    local cachedMechanics = nil
    local lastTriggerTime = 0
    local running = true

    local function getItemLibrary()
        if cachedLibrary then return cachedLibrary end
        if not ReplicatedStorage then return nil end
        local modules = ReplicatedStorage:FindFirstChild("Modules")
        local libMod = modules and modules:FindFirstChild("ItemLibrary")
        if libMod and libMod:IsA("ModuleScript") then
            local ok, res = pcall(require, libMod)
            if ok and type(res) == "table" then
                cachedLibrary = res
            end
        end
        return cachedLibrary
    end

    local function getMechanicsController()
        if cachedMechanics then return cachedMechanics end
        if not LocalPlayer then return nil end
        local ps = LocalPlayer:FindFirstChild("PlayerScripts")
        local controllers = ps and ps:FindFirstChild("Controllers")
        local mechMod = controllers and controllers:FindFirstChild("MechanicsController")
        if mechMod and mechMod:IsA("ModuleScript") then
            local ok, res = pcall(require, mechMod)
            if ok and type(res) == "table" then
                cachedMechanics = res
            end
        end
        return cachedMechanics
    end

    local function isTeammate(player)
        if not Config.TeamCheck or not LocalPlayer or not player then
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

    local function setItemField(itemTbl, field, enabled, newValue)
        if type(itemTbl) ~= "table" or itemTbl[field] == nil then
            return
        end
        local b = itemBackups[itemTbl]
        if enabled then
            if not b then
                b = {}
                itemBackups[itemTbl] = b
            end
            if b[field] == nil then
                b[field] = itemTbl[field]
            end
            itemTbl[field] = newValue
        elseif b and b[field] ~= nil then
            itemTbl[field] = b[field]
            b[field] = nil
        end
    end

    local function restoreHitboxPart(part)
        local orig = hitboxBackups[part]
        if not orig then return end
        hitboxBackups[part] = nil
        if part and part.Parent then
            pcall(function()
                part.Size = orig.Size
                part.Transparency = orig.Transparency
                part.CanCollide = orig.CanCollide
                part.Massless = orig.Massless
            end)
        end
    end

    local function restoreAllHitboxes()
        for part in pairs(hitboxBackups) do
            restoreHitboxPart(part)
        end
        table.clear(hitboxBackups)
    end

    local function fireClick()
        if typeof(mouse1click) == "function" then
            pcall(mouse1click)
            return
        end
        if VirtualInputManager then
            pcall(function()
                VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 1)
                task.defer(function()
                    pcall(function()
                        VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 1)
                    end)
                end)
            end)
        end
    end

    function Rivals:Apply()
        local lib = getItemLibrary()
        local items = lib and lib.Items
        if type(items) == "table" then
            for _, item in pairs(items) do
                if type(item) == "table" then
                    setItemField(item, "ShootRecoil", Config.NoCameraRecoil, 0)
                    setItemField(item, "ShootCameraDisplacementRecoil", Config.NoCameraRecoil, 0)
                    setItemField(item, "ShootSpread", Config.NoCameraRecoil, 0)
                    setItemField(item, "AimSpreadMultiplier", Config.NoCameraRecoil, 0)
                end
            end
        end

        if not Config.ExpandHead and not Config.ExpandBody then
            restoreAllHitboxes()
        end
        return self
    end

    function Rivals:Set(keyOrTable, value)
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

    function Rivals:RestoreAll()
        Config.ExpandHead = false
        Config.ExpandBody = false
        Config.NoCameraRecoil = false
        Config.TriggerBot = false
        Config.AlwaysSprint = false
        Config.SlideBoost = false
        Config.SlideJumpBoost = false

        for itemTbl, fields in pairs(itemBackups) do
            if type(itemTbl) == "table" then
                for field, orig in pairs(fields) do
                    itemTbl[field] = orig
                end
            end
        end
        table.clear(itemBackups)
        restoreAllHitboxes()
        return self
    end

    function Rivals:Start()
        running = true
        self:Apply()
        return self
    end

    function Rivals:Stop()
        running = false
        return self
    end

    local trigParams = RaycastParams.new()
    trigParams.FilterType = Enum.RaycastFilterType.Exclude

    local function findEnemyFromHit(inst)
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

    trackLocal(RunService.Heartbeat:Connect(function()
        if Ryn._Unloaded then
            Rivals:Destroy()
            return
        end
        if not running then return end

        -- 1. RIVALS Hitbox Expander
        if Config.ExpandHead or Config.ExpandBody then
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= LocalPlayer and p.Character then
                    local hum = p.Character:FindFirstChildOfClass("Humanoid")
                    local alive = hum and hum.Health > 0 and not isTeammate(p)
                    for _, desc in ipairs(p.Character:GetDescendants()) do
                        if desc:IsA("BasePart") then
                            local isHead = HEAD_PARTS[desc.Name]
                            local isBody = BODY_PARTS[desc.Name]
                            if (isHead and Config.ExpandHead and alive) or (isBody and Config.ExpandBody and alive) then
                                if not hitboxBackups[desc] then
                                    hitboxBackups[desc] = {
                                        Size = desc.Size,
                                        Transparency = desc.Transparency,
                                        CanCollide = desc.CanCollide,
                                        Massless = desc.Massless,
                                    }
                                end
                                local scale = isHead and Config.HeadScale or Config.BodyScale
                                local orig = hitboxBackups[desc]
                                local ok = pcall(function()
                                    desc.Size = orig.Size * scale
                                    desc.Transparency = Config.HitboxTransparency
                                    desc.CanCollide = false
                                    desc.Massless = true
                                end)
                                if not ok then
                                    hitboxBackups[desc] = nil
                                end
                            elseif hitboxBackups[desc] then
                                restoreHitboxPart(desc)
                            end
                        end
                    end
                end
            end
            for part in pairs(hitboxBackups) do
                if not part or not part.Parent then
                    hitboxBackups[part] = nil
                end
            end
        elseif next(hitboxBackups) ~= nil then
            restoreAllHitboxes()
        end

        -- 3. RIVALS Hitbox TriggerBot
        if Config.TriggerBot then
            local now = os.clock()
            local delaySec = math.max(0, (Config.TriggerDelayMs or 50) / 1000)
            if now - lastTriggerTime >= delaySec then
                local cam = workspace.CurrentCamera
                local myChar = LocalPlayer and LocalPlayer.Character
                if cam and myChar then
                    local ignore = { myChar, cam }
                    local vm = workspace:FindFirstChild("ViewModels")
                    if vm then table.insert(ignore, vm) end
                    trigParams.FilterDescendantsInstances = ignore
                    local hit = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * 1000, trigParams)
                    if hit and hit.Instance and TRIGGER_PARTS[hit.Instance.Name] then
                        local targetPlayer, model = findEnemyFromHit(hit.Instance)
                        if targetPlayer and targetPlayer ~= LocalPlayer and not isTeammate(targetPlayer) then
                            local hum = model and model:FindFirstChildOfClass("Humanoid")
                            if hum and hum.Health > 0 then
                                lastTriggerTime = now
                                fireClick()
                            end
                        end
                    end
                end
            end
        end

        -- 4. Replicating Movement Mods (AlwaysSprint & SlideBoost)
        if Config.AlwaysSprint or Config.SlideBoost then
            local mech = getMechanicsController()
            if Config.AlwaysSprint and mech and mech.IsSprinting ~= nil then
                mech.IsSprinting = true
            end
            local myChar = LocalPlayer and LocalPlayer.Character
            local hum = myChar and myChar:FindFirstChildOfClass("Humanoid")
            local root = myChar and (myChar:FindFirstChild("HumanoidRootPart") or myChar.PrimaryPart)
            if Config.SlideBoost and hum and root and hum.Health > 0 then
                local isSliding = (mech and mech.IsSliding) or (hum:GetState() == Enum.HumanoidStateType.Physics)
                if isSliding and hum.MoveDirection.Magnitude > 0 then
                    local dir = hum.MoveDirection.Unit
                    local vel = root.AssemblyLinearVelocity
                    if Vector3.new(vel.X, 0, vel.Z).Magnitude < Config.SlideBoostPower then
                        root.AssemblyLinearVelocity = Vector3.new(
                            dir.X * Config.SlideBoostPower,
                            vel.Y,
                            dir.Z * Config.SlideBoostPower
                        )
                    end
                end
            end
        end
    end))

    trackLocal(UserInputService.JumpRequest:Connect(function()
        if not running or Ryn._Unloaded or not Config.SlideJumpBoost then return end
        local myChar = LocalPlayer and LocalPlayer.Character
        local hum = myChar and myChar:FindFirstChildOfClass("Humanoid")
        local root = myChar and (myChar:FindFirstChild("HumanoidRootPart") or myChar.PrimaryPart)
        if not hum or not root or hum.Health <= 0 then return end
        local mech = getMechanicsController()
        local isSliding = (mech and mech.IsSliding) or (hum:GetState() == Enum.HumanoidStateType.Physics)
        if isSliding and hum.MoveDirection.Magnitude > 0 then
            local dir = hum.MoveDirection.Unit
            local pwr = Config.SlideJumpPower or 58
            root.AssemblyLinearVelocity = Vector3.new(dir.X * pwr, math.max(root.AssemblyLinearVelocity.Y, 52), dir.Z * pwr)
        end
    end))

    if RootGui then
        trackLocal(RootGui.Destroying:Connect(function()
            Rivals:Destroy()
        end))
    end

    function Rivals:Destroy()
        running = false
        for _, conn in ipairs(connections) do
            pcall(function() conn:Disconnect() end)
        end
        table.clear(connections)
        self:RestoreAll()
    end

    local prevUnload = Ryn.Unload
    function Ryn:Unload(...)
        Rivals:Destroy()
        if type(prevUnload) == "function" then
            return prevUnload(self, ...)
        end
    end

    Ryn.Rivals = Rivals
    return Rivals
end
