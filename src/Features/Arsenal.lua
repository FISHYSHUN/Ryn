--[[
    Ryn UI Library - Arsenal Game Feature Module (Ryn.Arsenal)
    Tailored to ReplicatedStorage.Weapons Value objects and
    ReplicatedFirst.Client.Utility.State.
    Backs up original ValueBase properties before modifying so
    disabling any mod or calling RestoreAll() / Destroy() restores cleanly.
]]

return function(Ryn)
    local Services = Ryn._Services
    local RunService = Services.RunService
    local UserInputService = Services.UserInputService
    local TweenService = Services.TweenService
    local Players = Services.Players
    local LocalPlayer = Services.LocalPlayer
    local ReplicatedStorage = Services.getService("ReplicatedStorage")
    local ReplicatedFirst = Services.getService("ReplicatedFirst")
    local track = Ryn._Internal.track
    local RootGui = Ryn._Internal.RootGui

    local Arsenal = {}
    local connections = {}

    local function trackLocal(conn)
        if conn then
            table.insert(connections, conn)
            track(conn)
        end
        return conn
    end

    local Config = {
        NoSpread = false,
        NoRecoil = false,
        RapidFire = false,
        FireRateValue = 0.02,
        FullAuto = false,
        InstantReload = false,
        InstantEquip = false,
        MultiBullet = false,
        BulletsCount = 3,
        MaxRange = false,
        NoSlowdown = false,
        InfiniteAmmo = false,
        ThirdPerson = false,
        ForceHeadshot = false,
        FastProjectiles = false,
        BulletType = "Default", -- "Default" | "Rocket" | "Plasma" | "Bomb" | "Bow" | "Snowball"
        VisualBulletType = "None", -- "None" | "Rocket" | "Plasma" | "Laser" | "Fireball" | "Snowball" | "Arrow"
        VisualBulletSpeed = 240,
    }

    Arsenal.Config = Config

    local backups = {} -- [ValueBase] = originalValue
    local addedInstances = {} -- newly synthesized projectile Value objects
    local visualBulletsFolder = nil
    local activeProjectiles = {} -- active visual projectile parts
    local cachedState = nil
    local stateChecked = false
    local origThirdPerson = nil
    local thirdPersonModified = false
    local running = true
    local origNamecall = nil
    local hookInstalled = false

    local function getNearestEnemyHead()
        local cam = workspace.CurrentCamera
        if not cam then return nil end
        local bestHead, bestDist = nil, math.huge
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer and p.Character then
                if LocalPlayer and p.Team ~= nil and p.Team == LocalPlayer.Team then
                    continue
                end
                local hum = p.Character:FindFirstChildOfClass("Humanoid")
                local head = p.Character:FindFirstChild("Head")
                if hum and hum.Health > 0 and head and head:IsA("BasePart") then
                    local vp, onScreen = cam:WorldToViewportPoint(head.Position)
                    if onScreen and vp.Z > 0 then
                        local d = (Vector2.new(vp.X, vp.Y) - cam.ViewportSize * 0.5).Magnitude
                        if d < bestDist then
                            bestDist = d
                            bestHead = head
                        end
                    end
                end
            end
        end
        return bestHead
    end

    local function ensureHeadshotHook()
        if hookInstalled then return end
        if typeof(hookmetamethod) ~= "function" or typeof(getnamecallmethod) ~= "function" or typeof(checkcaller) ~= "function" then
            return
        end
        pcall(function()
            local orig
            orig = hookmetamethod(game, "__namecall", function(self, ...)
                if running and not Ryn._Unloaded and Config.ForceHeadshot and not checkcaller() and getnamecallmethod() == "FireServer" then
                    local rName = typeof(self) == "Instance" and self.Name or ""
                    if string.find(rName, "HitPart", 1, true) or string.find(rName, "Shoot", 1, true) then
                        local args = { ... }
                        local replaced = false
                        for i, arg in ipairs(args) do
                            if typeof(arg) == "Instance" and arg:IsA("BasePart") then
                                local model = arg:FindFirstAncestorOfClass("Model")
                                local plr = model and Players:GetPlayerFromCharacter(model)
                                if plr and plr ~= LocalPlayer then
                                    local head = model:FindFirstChild("Head")
                                    if head then
                                        args[i] = head
                                        replaced = true
                                    end
                                end
                            end
                        end
                        if not replaced and string.find(rName, "HitPart", 1, true) then
                            local targetHead = getNearestEnemyHead()
                            if targetHead and typeof(args[1]) == "Instance" and args[1]:IsA("BasePart") then
                                args[1] = targetHead
                                replaced = true
                            end
                        end
                        if replaced then
                            return orig(self, table.unpack(args))
                        end
                    end
                end
                return orig(self, ...)
            end)
            origNamecall = orig
            hookInstalled = true
        end)
    end

    local function getWeaponsFolder()
        if not ReplicatedStorage then return nil end
        return ReplicatedStorage:FindFirstChild("Weapons")
    end

    local function getClientState()
        if cachedState then
            return cachedState
        end
        if stateChecked then
            return nil
        end
        stateChecked = true
        if not ReplicatedFirst then return nil end
        local client = ReplicatedFirst:FindFirstChild("Client")
        local utility = client and client:FindFirstChild("Utility")
        local stateMod = utility and utility:FindFirstChild("State")
        if stateMod and stateMod:IsA("ModuleScript") then
            local ok, res = pcall(require, stateMod)
            if ok and type(res) == "table" then
                cachedState = res
            end
        end
        return cachedState
    end

    local function setVal(valObj, enabled, newValue)
        if not valObj or not valObj.Parent then return end
        if enabled then
            if backups[valObj] == nil then
                backups[valObj] = valObj.Value
            end
            pcall(function()
                valObj.Value = newValue
            end)
        elseif backups[valObj] ~= nil then
            local orig = backups[valObj]
            pcall(function()
                valObj.Value = orig
            end)
            backups[valObj] = nil
        end
    end

    local BULLET_PRESETS = {
        Rocket = { Template = "Rocket Launcher", Projectile = "Rocket", Speed = 110, BlastRadius = 12 },
        Plasma = { Template = "Plasma Launcher", Projectile = "Plasma", Speed = 180, BlastRadius = 8 },
        Bomb = { Template = "Bomb", Projectile = "Bomb", Speed = 75, BlastRadius = 16 },
        Bow = { Template = "Bow", Projectile = "Arrow", Speed = 220, BlastRadius = 0 },
        Snowball = { Template = "Snowball", Projectile = "Snowball", Speed = 140, BlastRadius = 4 },
    }

    local function clearAddedInstances()
        for _, inst in ipairs(addedInstances) do
            if inst and inst.Parent then
                pcall(function() inst:Destroy() end)
            end
        end
        table.clear(addedInstances)
    end

    local function setOrCreateValue(weapon, name, className, newValue)
        local existing = weapon:FindFirstChild(name)
        if existing and existing:IsA("ValueBase") then
            if typeof(existing.Value) == typeof(newValue) then
                setVal(existing, true, newValue)
            end
            return
        end
        local ok, inst = pcall(Instance.new, className)
        if ok and inst then
            inst.Name = name
            inst.Value = newValue
            inst.Parent = weapon
            table.insert(addedInstances, inst)
        end
    end

    local function restoreProjectileValues(weapons)
        clearAddedInstances()
        if not weapons then return end
        for _, weapon in ipairs(weapons:GetChildren()) do
            for _, name in ipairs({ "Projectile", "Speed", "BlastRadius" }) do
                local v = weapon:FindFirstChild(name)
                if v and backups[v] ~= nil then
                    pcall(function() v.Value = backups[v] end)
                    backups[v] = nil
                end
            end
        end
    end

    function Arsenal:Apply()
        local weapons = getWeaponsFolder()
        if weapons then
            local bulletType = Config.BulletType or "Default"
            if bulletType == "Default" then
                restoreProjectileValues(weapons)
            else
                clearAddedInstances()
                local preset = BULLET_PRESETS[bulletType]
                local templateWeapon = preset and weapons:FindFirstChild(preset.Template)
                local tmplProj = templateWeapon and templateWeapon:FindFirstChild("Projectile")
                local tmplSpeed = templateWeapon and templateWeapon:FindFirstChild("Speed")
                local tmplBlast = templateWeapon and templateWeapon:FindFirstChild("BlastRadius")

                local projVal = (tmplProj and tmplProj:IsA("ValueBase") and tmplProj.Value)
                    or (preset and preset.Projectile) or bulletType
                local speedVal = (tmplSpeed and tmplSpeed:IsA("NumberValue") and tmplSpeed.Value)
                    or (preset and preset.Speed) or 140
                local blastVal = (tmplBlast and tmplBlast:IsA("NumberValue") and tmplBlast.Value)
                    or (preset and preset.BlastRadius) or 0

                for _, weapon in ipairs(weapons:GetChildren()) do
                    if weapon ~= templateWeapon then
                        local projClass = (type(projVal) == "boolean") and "BoolValue" or "StringValue"
                        setOrCreateValue(weapon, "Projectile", projClass, projVal)
                        setOrCreateValue(weapon, "Speed", "NumberValue", speedVal)
                        setOrCreateValue(weapon, "BlastRadius", "NumberValue", blastVal)
                    end
                end
            end

            for _, weapon in ipairs(weapons:GetChildren()) do
                for _, desc in ipairs(weapon:GetDescendants()) do
                    if desc:IsA("ValueBase") then
                        local name = desc.Name
                        if name == "Spread" then
                            setVal(desc, Config.NoSpread, 0)
                        elseif name == "RecoilControl" then
                            setVal(desc, Config.NoRecoil, 0)
                        elseif name == "FireRate" then
                            setVal(desc, Config.RapidFire, Config.FireRateValue)
                        elseif name == "Auto" then
                            setVal(desc, Config.FullAuto, true)
                        elseif name == "ReloadTime" then
                            setVal(desc, Config.InstantReload, 0.01)
                        elseif name == "EquipTime" then
                            setVal(desc, Config.InstantEquip, 0.01)
                        elseif name == "Bullets" then
                            setVal(desc, Config.MultiBullet, Config.BulletsCount)
                        elseif name == "Range" then
                            setVal(desc, Config.MaxRange, 9999)
                        elseif name == "Speed%" then
                            setVal(desc, Config.NoSlowdown, 100)
                        elseif name == "ProjectileSpeed" or name == "BulletSpeed" then
                            setVal(desc, Config.FastProjectiles, 2000)
                        elseif name == "Gravity" or name == "ProjectileGravity" then
                            setVal(desc, Config.FastProjectiles, 0)
                        end
                    end
                end
            end
        end

        local state = getClientState()
        if state then
            if Config.ThirdPerson then
                if not thirdPersonModified then
                    origThirdPerson = state.thirdperson
                    thirdPersonModified = true
                end
                state.thirdperson = true
            elseif thirdPersonModified then
                state.thirdperson = origThirdPerson
                thirdPersonModified = false
            end
        end

        if Config.ForceHeadshot then
            ensureHeadshotHook()
        end

        return self
    end

    function Arsenal:Set(keyOrTable, value)
        if type(keyOrTable) == "table" then
            for k, v in pairs(keyOrTable) do
                if Config[k] ~= nil then
                    Config[k] = v
                end
            end
        elseif type(keyOrTable) == "string" and Config[keyOrTable] ~= nil then
            Config[keyOrTable] = value
        end
        if Config.ForceHeadshot then
            ensureHeadshotHook()
        end

        return self:Apply()
    end

    function Arsenal:RestoreAll()
        Config.NoSpread = false
        Config.NoRecoil = false
        Config.RapidFire = false
        Config.FullAuto = false
        Config.InstantReload = false
        Config.InstantEquip = false
        Config.MultiBullet = false
        Config.MaxRange = false
        Config.NoSlowdown = false
        Config.InfiniteAmmo = false
        Config.ThirdPerson = false
        Config.ForceHeadshot = false
        Config.FastProjectiles = false
        Config.BulletType = "Default"
        Config.VisualBulletType = "None"

        clearAddedInstances()
        for valObj, orig in pairs(backups) do
            if valObj and valObj.Parent then
                pcall(function()
                    valObj.Value = orig
                end)
            end
        end
        table.clear(backups)

        local state = getClientState()
        if state and thirdPersonModified then
            state.thirdperson = origThirdPerson
            thirdPersonModified = false
        end
        if Config.ForceHeadshot then
            ensureHeadshotHook()
        end

        return self
    end

    -- 2. Visual-Only Bullet Replacer
    local VISUAL_BULLET_STYLES = {
        Rocket = { Size = Vector3.new(0.45, 0.45, 1.8), Color = Color3.fromRGB(255, 120, 40), Shape = Enum.PartType.Block, TrailColor = Color3.fromRGB(255, 200, 90) },
        Plasma = { Size = Vector3.new(0.75, 0.75, 0.75), Color = Color3.fromRGB(90, 220, 255), Shape = Enum.PartType.Ball },
        Laser = { Size = Vector3.new(0.16, 0.16, 3.2), Color = Color3.fromRGB(255, 50, 90), Shape = Enum.PartType.Block },
        Fireball = { Size = Vector3.new(0.95, 0.95, 0.95), Color = Color3.fromRGB(255, 95, 25), Shape = Enum.PartType.Ball },
        Snowball = { Size = Vector3.new(0.65, 0.65, 0.65), Color = Color3.fromRGB(235, 245, 255), Shape = Enum.PartType.Ball, Material = Enum.Material.SmoothPlastic },
        Arrow = { Size = Vector3.new(0.14, 0.14, 2.4), Color = Color3.fromRGB(220, 190, 120), Shape = Enum.PartType.Block },
    }

    local function ensureVisualFolder()
        local cam = workspace.CurrentCamera
        if not cam then return nil end
        if visualBulletsFolder and visualBulletsFolder.Parent == cam then
            return visualBulletsFolder
        end
        local f = Instance.new("Folder")
        f.Name = "RynArsenalVisualBullets"
        f.Parent = cam
        visualBulletsFolder = f
        return f
    end

    local function getShotOriginAndEndpoint()
        if Ryn.WeaponVisuals and typeof(Ryn.WeaponVisuals.GetOriginAndEndpoint) == "function" then
            local ok, data = pcall(function()
                return Ryn.WeaponVisuals:GetOriginAndEndpoint()
            end)
            if ok and type(data) == "table" and data.Origin and data.Endpoint then
                return data.Origin, data.Endpoint
            end
        end
        local cam = workspace.CurrentCamera
        if not cam then return nil, nil end
        local origin = cam.CFrame.Position + cam.CFrame.LookVector * 2
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        if LocalPlayer and LocalPlayer.Character then
            params.FilterDescendantsInstances = { LocalPlayer.Character, cam }
        else
            params.FilterDescendantsInstances = { cam }
        end
        local hit = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * 1000, params)
        local endpoint = hit and hit.Position or (cam.CFrame.Position + cam.CFrame.LookVector * 500)
        return origin, endpoint
    end

    local function spawnImpactFlash(pos, color)
        local folder = ensureVisualFolder()
        if not folder then return end
        local flash = Instance.new("Part")
        flash.Name = "ImpactFlash"
        flash.Anchored = true
        flash.CanCollide = false
        flash.CanQuery = false
        flash.CanTouch = false
        flash.CastShadow = false
        flash.Shape = Enum.PartType.Ball
        flash.Material = Enum.Material.Neon
        flash.Color = color
        flash.Size = Vector3.new(0.6, 0.6, 0.6)
        flash.Transparency = 0.15
        flash.CFrame = CFrame.new(pos)
        flash.Parent = folder
        activeProjectiles[flash] = true

        local tw = TweenService:Create(flash, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            Size = Vector3.new(3.2, 3.2, 3.2),
            Transparency = 1,
        })
        tw.Completed:Connect(function()
            activeProjectiles[flash] = nil
            if flash and flash.Parent then
                flash:Destroy()
            end
        end)
        tw:Play()
    end

    function Arsenal:SpawnVisualBullet(bulletType)
        local kind = bulletType or Config.VisualBulletType
        if not kind or kind == "None" then return end
        local style = VISUAL_BULLET_STYLES[kind] or VISUAL_BULLET_STYLES.Plasma
        local origin, endpoint = getShotOriginAndEndpoint()
        if not origin or not endpoint then return end

        local folder = ensureVisualFolder()
        if not folder then return end

        local dist = (endpoint - origin).Magnitude
        if dist < 0.5 then return end

        local proj = Instance.new("Part")
        proj.Name = "VisualBullet_" .. kind
        proj.Anchored = true
        proj.CanCollide = false
        proj.CanQuery = false
        proj.CanTouch = false
        proj.CastShadow = false
        proj.Shape = style.Shape or Enum.PartType.Block
        proj.Material = style.Material or Enum.Material.Neon
        proj.Color = style.Color
        proj.Size = style.Size
        proj.CFrame = CFrame.lookAt(origin, endpoint)
        proj.Parent = folder
        activeProjectiles[proj] = true

        if style.TrailColor then
            local glow = Instance.new("Part")
            glow.Name = "Exhaust"
            glow.Anchored = false
            glow.Massless = true
            glow.CanCollide = false
            glow.CanQuery = false
            glow.CanTouch = false
            glow.CastShadow = false
            glow.Shape = Enum.PartType.Ball
            glow.Material = Enum.Material.Neon
            glow.Color = style.TrailColor
            glow.Size = Vector3.new(0.55, 0.55, 0.55)
            glow.CFrame = proj.CFrame * CFrame.new(0, 0, style.Size.Z * 0.6)
            glow.Parent = proj
            local weld = Instance.new("WeldConstraint")
            weld.Part0 = proj
            weld.Part1 = glow
            weld.Parent = glow
        end

        local speed = math.max(20, tonumber(Config.VisualBulletSpeed) or 240)
        local duration = math.clamp(dist / speed, 0.03, 3)
        local tw = TweenService:Create(proj, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
            CFrame = CFrame.lookAt(endpoint, endpoint + (endpoint - origin).Unit),
        })
        tw.Completed:Connect(function()
            activeProjectiles[proj] = nil
            if proj and proj.Parent then
                proj:Destroy()
            end
            if running and not Ryn._Unloaded then
                spawnImpactFlash(endpoint, style.Color)
            end
        end)
        tw:Play()
    end

    trackLocal(UserInputService.InputBegan:Connect(function(input, gameProcessed)
        if Ryn._Unloaded or gameProcessed then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1 and Config.VisualBulletType ~= "None" then
            Arsenal:SpawnVisualBullet(Config.VisualBulletType)
        end
    end))

    function Arsenal:Start()
        running = true
        self:Apply()
        if Config.ForceHeadshot then
            ensureHeadshotHook()
        end

        return self
    end

    function Arsenal:Stop()
        running = false
        if Config.ForceHeadshot then
            ensureHeadshotHook()
        end

        return self
    end

    trackLocal(RunService.Heartbeat:Connect(function()
        if Ryn._Unloaded then
            Arsenal:Destroy()
            return
        end
        if not running then return end

        local state = getClientState()
        if not state then return end

        if Config.NoSpread and state.currentspread ~= nil then
            state.currentspread = 0
        end

        if Config.InfiniteAmmo then
            if state.ammocount ~= nil then
                state.ammocount = state.maxammo or 999
            end
            if state.ammo2count ~= nil then
                state.ammo2count = state.maxammo2 or 999
            end
            if state.overheat ~= nil then
                state.overheat = 0
            end
        end

        if Config.ThirdPerson then
            if not thirdPersonModified then
                origThirdPerson = state.thirdperson
                thirdPersonModified = true
            end
            state.thirdperson = true
        end
    end))

    if RootGui then
        trackLocal(RootGui.Destroying:Connect(function()
            Arsenal:Destroy()
        end))
    end

    function Arsenal:Destroy()
        running = false
        if hookInstalled and origNamecall and typeof(hookmetamethod) == "function" then
            pcall(function()
                hookmetamethod(game, "__namecall", origNamecall)
            end)
            hookInstalled = false
            origNamecall = nil
        end
        for _, conn in ipairs(connections) do
            pcall(function() conn:Disconnect() end)
        end
        table.clear(connections)
        for p in pairs(activeProjectiles) do
            if p and p.Parent then
                pcall(function() p:Destroy() end)
            end
        end
        table.clear(activeProjectiles)
        if visualBulletsFolder and visualBulletsFolder.Parent then
            pcall(function() visualBulletsFolder:Destroy() end)
            visualBulletsFolder = nil
        end
        self:RestoreAll()
    end

    local prevUnload = Ryn.Unload
    function Ryn:Unload(...)
        Arsenal:Destroy()
        if type(prevUnload) == "function" then
            return prevUnload(self, ...)
        end
    end

    Ryn.Arsenal = Arsenal
    return Arsenal
end
