--[[
    Ryn UI Library - RIVALS Game Module (Ryn.Rivals)
    Built from live decompilation of RIVALS (GameId 6035872082 / PlaceId 17625359962):
      - ReplicatedStorage.Modules.ItemLibrary (ShootCooldown, ShootSpread, ShootRecoil, EquipCooldown, RaycastGrabSmallHitboxes)
      - ReplicatedStorage.Modules.Utility.Raycast (hookfunction Silent Aim without touching game.__namecall)
      - PlayerScripts.Controllers.FighterController (LocalFighter, GetEntities, TeamID, IsAlive)
      - Enemy hitbox parts: HitboxHead, PhysicalHitboxHead, HitboxHeadSmall, HitboxBody, HitboxBodySmall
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
    local trackDrawing = Ryn._Internal.trackDrawing
    local onUnload = Ryn._Internal.onUnload
    local RootGui = Ryn._Internal.RootGui

    local HAS_DRAWING = (typeof(Drawing) == "table" and typeof(Drawing.new) == "function")
        or typeof(Drawing) == "function"

    local Rivals = {}
    local connections = {}
    local running = true

    local function trackLocal(conn)
        if conn then
            table.insert(connections, conn)
            track(conn)
        end
        return conn
    end

    local Config = {
        -- 1. RIVALS Aimbot
        AimbotEnabled = false,
        AimbotStyle = "Camera", -- "Camera" | "Mouse"
        AimbotTargetPart = "Head", -- "Head" | "HitboxHead" | "HitboxBody" | "HumanoidRootPart"
        AimbotFOV = 160,
        AimbotSmoothness = 0.2,
        AimbotWallCheck = true,
        AimbotTeamCheck = true,
        AimbotKey = Enum.UserInputType.MouseButton2, -- Enum.KeyCode.None = Always while enabled

        -- 2. RIVALS ESP
        EspEnabled = false,
        EspShowHealth = true,
        EspShowDistance = true,
        EspColor = Color3.fromRGB(116, 179, 255),

        -- 3. RIVALS Silent Aim (via Utility.Raycast hook, safe against LocalScript3)
        SilentAimEnabled = false,
        SilentAimFOV = 180,
        SilentAimTargetPart = "Head",
        SilentAimWallCheck = false,
        SilentAimHitChance = 100,

        -- 4. Fast Shoot & Weapon Mods
        FastShootEnabled = false,
        FireRateScale = 0.25, -- multiplier on ShootCooldown (0.05..1.0)
        NoSpread = false,
        NoRecoil = false,
        InstantEquip = false,
        GrabSmallHitboxes = false,

        -- 5. HitBox Chams & Expander
        HitboxChamsEnabled = false,
        HitboxChamsColor = Color3.fromRGB(255, 85, 110),
        HitboxChamsTransparency = 0.65,
        ExpandHead = false,
        HeadScale = 2.0,
        ExpandBody = false,
        BodyScale = 1.6,
        HitboxTransparency = 0.75,

        -- 6. Etc (TriggerBot & Movement)
        TriggerBot = false,
        TriggerDelayMs = 40,
        AlwaysSprint = false,
        SlideBoost = false,
        SlideBoostPower = 75,
        SlideJumpBoost = false,
        SlideJumpPower = 58,
    }

    Rivals.Config = Config

    local HEAD_PARTS = { Head = true, HitboxHead = true, PhysicalHitboxHead = true, HitboxHeadSmall = true }
    local BODY_PARTS = { HitboxBody = true, HitboxBodySmall = true }
    local ALL_HITBOXES = { HitboxHead = true, PhysicalHitboxHead = true, HitboxHeadSmall = true, HitboxBody = true, HitboxBodySmall = true }

    local cachedItemLibrary = nil
    local cachedFighterCtrl = nil
    local cachedMechCtrl = nil
    local cachedUtilityMod = nil

    local itemBackups = {} -- [itemTable] = { [field] = origVal }
    local hitboxBackups = {} -- [BasePart] = { Size, Transparency, CanCollide, Massless }
    local chamsPool = {} -- [BasePart] = BoxHandleAdornment
    local espPool = {} -- [Player] = { Corners={}, Text=Drawing, HpBg=Drawing, HpBar=Drawing }
    local chamsFolder = Instance.new("Folder")
    chamsFolder.Name = "RynRivalsHitboxChams"
    chamsFolder.Parent = workspace.CurrentCamera or (LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")) or workspace

    local visRayParams = RaycastParams.new()
    visRayParams.FilterType = Enum.RaycastFilterType.Exclude
    visRayParams.IgnoreWater = true
    local visExcludes = {}

    local trigParams = RaycastParams.new()
    trigParams.FilterType = Enum.RaycastFilterType.Exclude
    trigParams.IgnoreWater = true
    local trigExcludes = {}

    local cachedViewModels = nil
    local function getViewModels()
        if cachedViewModels and cachedViewModels.Parent == workspace then
            return cachedViewModels
        end
        cachedViewModels = workspace:FindFirstChild("ViewModels")
        return cachedViewModels
    end

    local aimCandidates = {}
    local function sortAimCandidates(a, b)
        return a.dist < b.dist
    end

    local function applyHitboxProps(desc, targetSize, targetTransp)
        desc.Size = targetSize
        desc.Transparency = targetTransp
        desc.CanCollide = false
        desc.Massless = true
    end

    local lastTriggerTime = 0
    local silentHookInstalled = false

    local function getItemLibrary()
        if cachedItemLibrary then return cachedItemLibrary end
        local mods = ReplicatedStorage and ReplicatedStorage:FindFirstChild("Modules")
        local mod = mods and mods:FindFirstChild("ItemLibrary")
        if mod then
            local ok, res = pcall(require, mod)
            if ok and type(res) == "table" then
                cachedItemLibrary = res
            end
        end
        return cachedItemLibrary
    end

    local function getFighterController()
        if cachedFighterCtrl then return cachedFighterCtrl end
        local ps = LocalPlayer and LocalPlayer:FindFirstChild("PlayerScripts")
        local ctrls = ps and ps:FindFirstChild("Controllers")
        local mod = ctrls and ctrls:FindFirstChild("FighterController")
        if mod then
            local ok, res = pcall(require, mod)
            if ok and type(res) == "table" then
                cachedFighterCtrl = res
            end
        end
        return cachedFighterCtrl
    end

    local function getMechanicsController()
        if cachedMechCtrl then return cachedMechCtrl end
        local ps = LocalPlayer and LocalPlayer:FindFirstChild("PlayerScripts")
        local ctrls = ps and ps:FindFirstChild("Controllers")
        local mod = ctrls and ctrls:FindFirstChild("MechanicsController")
        if mod then
            local ok, res = pcall(require, mod)
            if ok and type(res) == "table" then
                cachedMechCtrl = res
            end
        end
        return cachedMechCtrl
    end

    local function getUtilityModule()
        if cachedUtilityMod then return cachedUtilityMod end
        local mods = ReplicatedStorage and ReplicatedStorage:FindFirstChild("Modules")
        local mod = mods and mods:FindFirstChild("Utility")
        if mod then
            local ok, res = pcall(require, mod)
            if ok and type(res) == "table" then
                cachedUtilityMod = res
            end
        end
        return cachedUtilityMod
    end

    local function getEntityInfo(player)
        local fc = getFighterController()
        if not fc or not player then return nil, nil end
        local myTeamId = fc.LocalFighter and fc.LocalFighter.Entity and fc.LocalFighter.Entity.TeamID
        local fighter = type(fc.GetFighter) == "function" and fc:GetFighter(player) or nil
        local ent = fighter and fighter.Entity or nil
        return ent, myTeamId
    end

    local function isTeammate(player)
        if not Config.TeamCheck and not Config.AimbotTeamCheck then
            return false
        end
        if not player or player == LocalPlayer then return true end
        local ent, myTeamId = getEntityInfo(player)
        if ent and myTeamId ~= nil and ent.TeamID ~= nil then
            return ent.TeamID == myTeamId
        end
        if LocalPlayer and LocalPlayer.Team ~= nil and player.Team ~= nil then
            return player.Team == LocalPlayer.Team
        end
        return false
    end

    local function isEnemyAlive(player)
        if not player or player == LocalPlayer then return false, nil, nil end
        local char = player.Character
        if not char or char:GetAttribute("InLobby") then return false, nil, nil end
        local ent = getEntityInfo(player)
        if ent and type(ent.IsAlive) == "function" and not ent:IsAlive() then
            return false, nil, nil
        end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health <= 0 then
            return false, nil, nil
        end
        return true, char, hum
    end

    local function resolvePart(char, preferred)
        if not char then return nil end
        local exact = char:FindFirstChild(preferred)
        if exact and exact:IsA("BasePart") then return exact end
        return char:FindFirstChild("HitboxHead")
            or char:FindFirstChild("Head")
            or char:FindFirstChild("HitboxBody")
            or char:FindFirstChild("HumanoidRootPart")
            or char.PrimaryPart
    end

    local function isVisible(cam, char, part)
        if not cam or not part then return false end
        table.clear(visExcludes)
        if LocalPlayer and LocalPlayer.Character then table.insert(visExcludes, LocalPlayer.Character) end
        local vm = getViewModels()
        if vm then table.insert(visExcludes, vm) end
        visRayParams.FilterDescendantsInstances = visExcludes
        local origin = cam.CFrame.Position
        local hit = workspace:Raycast(origin, part.Position - origin, visRayParams)
        return (not hit) or hit.Instance:IsDescendantOf(char)
    end

    local function getBestTarget(fovRadius, partPref, wallCheck, teamCheck)
        local cam = workspace.CurrentCamera
        if not cam then return nil, nil end
        local vpSize = cam.ViewportSize
        local center = (UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter)
            and Vector2.new(vpSize.X * 0.5, vpSize.Y * 0.5)
            or UserInputService:GetMouseLocation()

        local maxDist = fovRadius or 180
        table.clear(aimCandidates)

        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer then
                local char = p.Character
                if char and not char:GetAttribute("InLobby") then
                    local ent, myTeamId = getEntityInfo(p)
                    local skipTeam = false
                    if teamCheck then
                        if ent and myTeamId ~= nil and ent.TeamID ~= nil then
                            skipTeam = (ent.TeamID == myTeamId)
                        elseif LocalPlayer and LocalPlayer.Team ~= nil and p.Team ~= nil then
                            skipTeam = (p.Team == LocalPlayer.Team)
                        end
                    end
                    if not skipTeam then
                        local alive = true
                        if ent and type(ent.IsAlive) == "function" and not ent:IsAlive() then
                            alive = false
                        else
                            local hum = char:FindFirstChildOfClass("Humanoid")
                            if hum and hum.Health <= 0 then
                                alive = false
                            end
                        end
                        if alive then
                            local part = resolvePart(char, partPref or "Head")
                            if part then
                                local vp, onScreen = cam:WorldToViewportPoint(part.Position)
                                if onScreen and vp.Z > 0 then
                                    local d = (Vector2.new(vp.X, vp.Y) - center).Magnitude
                                    if d <= maxDist then
                                        table.insert(aimCandidates, {
                                            player = p,
                                            char = char,
                                            part = part,
                                            dist = d,
                                        })
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end

        if #aimCandidates == 0 then
            return nil, nil
        end
        if #aimCandidates > 1 then
            table.sort(aimCandidates, sortAimCandidates)
        end
        if not wallCheck then
            return aimCandidates[1].player, aimCandidates[1].part
        end
        for _, cand in ipairs(aimCandidates) do
            if isVisible(cam, cand.char, cand.part) then
                return cand.player, cand.part
            end
        end
        return nil, nil
    end

    -- 3. Silent Aim via Utility.Raycast hook (never touches game.__namecall)
    local function ensureSilentHook()
        if silentHookInstalled then return end
        local util = getUtilityModule()
        if not util or type(util.Raycast) ~= "function" then return end
        if typeof(hookfunction) ~= "function" then return end

        local wrap = typeof(newcclosure) == "function" and newcclosure or function(f) return f end
        pcall(function()
            local origRaycast
            origRaycast = hookfunction(util.Raycast, wrap(function(self, origin, targetPos, distance, filterList, filterType, ignoreWater)
                if running and not Ryn._Unloaded and Config.SilentAimEnabled
                    and typeof(origin) == "Vector3" and typeof(targetPos) == "Vector3"
                then
                    local chance = tonumber(Config.SilentAimHitChance) or 100
                    if chance >= 100 or math.random(1, 100) <= chance then
                        local _, targetPart = getBestTarget(
                            Config.SilentAimFOV,
                            Config.SilentAimTargetPart,
                            Config.SilentAimWallCheck,
                            Config.AimbotTeamCheck
                        )
                        if targetPart then
                            return origRaycast(self, origin, targetPart.Position, distance, filterList, filterType, ignoreWater)
                        end
                    end
                end
                return origRaycast(self, origin, targetPos, distance, filterList, filterType, ignoreWater)
            end))
            silentHookInstalled = true
        end)
    end

    -- 4. Weapon Stats (Fast Shoot / No Spread / No Recoil / Instant Equip / GrabSmallHitboxes)
    local WEAPON_FIELDS = {
        "ShootCooldown",
        "BurstCooldown",
        "AutoShootReactionTime",
        "ShootSpread",
        "AimSpreadMultiplier",
        "QuickShotSpread",
        "ShootSpreadPerVelocityUnit",
        "ShootRecoil",
        "ShootCameraDisplacementRecoil",
        "ShootCameraDisplacementRecoilWhileAiming",
        "EquipCooldown",
        "RaycastGrabSmallHitboxes",
    }

    local function applyWeaponTable(tbl)
        if type(tbl) ~= "table" then return end
        if tbl.ShootCooldown == nil and tbl.ShootSpread == nil and tbl.ShootRecoil == nil then return end

        local bak = itemBackups[tbl]
        if not bak then
            bak = {}
            for _, f in ipairs(WEAPON_FIELDS) do
                if tbl[f] ~= nil then
                    bak[f] = tbl[f]
                end
            end
            itemBackups[tbl] = bak
        end

        if Config.FastShootEnabled then
            local scale = math.clamp(tonumber(Config.FireRateScale) or 0.25, 0.05, 1.0)
            if type(bak.ShootCooldown) == "number" then
                tbl.ShootCooldown = math.max(0.015, bak.ShootCooldown * scale)
            end
            if type(bak.BurstCooldown) == "number" then
                tbl.BurstCooldown = 0
            end
            if type(bak.AutoShootReactionTime) == "number" then
                tbl.AutoShootReactionTime = 0
            end
        else
            if bak.ShootCooldown ~= nil then tbl.ShootCooldown = bak.ShootCooldown end
            if bak.BurstCooldown ~= nil then tbl.BurstCooldown = bak.BurstCooldown end
            if bak.AutoShootReactionTime ~= nil then tbl.AutoShootReactionTime = bak.AutoShootReactionTime end
        end

        if Config.NoSpread then
            if bak.ShootSpread ~= nil then tbl.ShootSpread = 0 end
            if bak.AimSpreadMultiplier ~= nil then tbl.AimSpreadMultiplier = 0 end
            if bak.QuickShotSpread ~= nil then tbl.QuickShotSpread = 0 end
            if bak.ShootSpreadPerVelocityUnit ~= nil then tbl.ShootSpreadPerVelocityUnit = 0 end
        else
            if bak.ShootSpread ~= nil then tbl.ShootSpread = bak.ShootSpread end
            if bak.AimSpreadMultiplier ~= nil then tbl.AimSpreadMultiplier = bak.AimSpreadMultiplier end
            if bak.QuickShotSpread ~= nil then tbl.QuickShotSpread = bak.QuickShotSpread end
            if bak.ShootSpreadPerVelocityUnit ~= nil then tbl.ShootSpreadPerVelocityUnit = bak.ShootSpreadPerVelocityUnit end
        end

        if Config.NoRecoil then
            if bak.ShootRecoil ~= nil then tbl.ShootRecoil = 0 end
            if typeof(bak.ShootCameraDisplacementRecoil) == "Vector2" then
                tbl.ShootCameraDisplacementRecoil = Vector2.zero
            end
            if typeof(bak.ShootCameraDisplacementRecoilWhileAiming) == "Vector2" then
                tbl.ShootCameraDisplacementRecoilWhileAiming = Vector2.zero
            end
        else
            if bak.ShootRecoil ~= nil then tbl.ShootRecoil = bak.ShootRecoil end
            if bak.ShootCameraDisplacementRecoil ~= nil then tbl.ShootCameraDisplacementRecoil = bak.ShootCameraDisplacementRecoil end
            if bak.ShootCameraDisplacementRecoilWhileAiming ~= nil then tbl.ShootCameraDisplacementRecoilWhileAiming = bak.ShootCameraDisplacementRecoilWhileAiming end
        end

        if Config.InstantEquip then
            if type(bak.EquipCooldown) == "number" then tbl.EquipCooldown = 0 end
        else
            if bak.EquipCooldown ~= nil then tbl.EquipCooldown = bak.EquipCooldown end
        end

        if Config.GrabSmallHitboxes then
            if bak.RaycastGrabSmallHitboxes ~= nil then tbl.RaycastGrabSmallHitboxes = true end
        else
            if bak.RaycastGrabSmallHitboxes ~= nil then tbl.RaycastGrabSmallHitboxes = bak.RaycastGrabSmallHitboxes end
        end
    end

    local function restoreWeaponTables()
        for tbl, bak in pairs(itemBackups) do
            for f, orig in pairs(bak) do
                pcall(function() tbl[f] = orig end)
            end
        end
        table.clear(itemBackups)
    end

    local function restoreHitboxPart(part)
        local orig = hitboxBackups[part]
        if orig and part and part.Parent then
            pcall(function()
                part.Size = orig.Size
                part.Transparency = orig.Transparency
                part.CanCollide = orig.CanCollide
                part.Massless = orig.Massless
            end)
        end
        hitboxBackups[part] = nil
    end

    local function restoreAllHitboxes()
        for part in pairs(hitboxBackups) do
            restoreHitboxPart(part)
        end
        table.clear(hitboxBackups)
    end

    local function clearChamForPart(part)
        local box = chamsPool[part]
        if box then
            pcall(function() box:Destroy() end)
            chamsPool[part] = nil
        end
    end

    local function clearAllChams()
        for part in pairs(chamsPool) do
            clearChamForPart(part)
        end
        table.clear(chamsPool)
    end

    local function destroyEspEntry(plr)
        local e = espPool[plr]
        if not e then return end
        for _, ln in ipairs(e.Corners) do
            pcall(function() ln:Remove() end)
        end
        if e.Text then pcall(function() e.Text:Remove() end) end
        if e.HpBg then pcall(function() e.HpBg:Remove() end) end
        if e.HpBar then pcall(function() e.HpBar:Remove() end) end
        espPool[plr] = nil
    end

    local function hideEspEntry(e)
        if not e then return end
        for _, ln in ipairs(e.Corners) do ln.Visible = false end
        if e.Text then e.Text.Visible = false end
        if e.HpBg then e.HpBg.Visible = false end
        if e.HpBar then e.HpBar.Visible = false end
    end

    local function getOrCreateEsp(plr)
        if espPool[plr] then return espPool[plr] end
        if not HAS_DRAWING then return nil end
        local e = { Corners = {} }
        for i = 1, 8 do
            local ok, ln = pcall(Drawing.new, "Line")
            if ok and ln then
                ln.Thickness = 1.5
                ln.Visible = false
                if trackDrawing then trackDrawing(ln) end
                e.Corners[i] = ln
            end
        end
        local okT, txt = pcall(Drawing.new, "Text")
        if okT and txt then
            txt.Center = true
            txt.Outline = true
            txt.Size = 13
            txt.Visible = false
            if trackDrawing then trackDrawing(txt) end
            e.Text = txt
        end
        local okBg, bg = pcall(Drawing.new, "Square")
        if okBg and bg then
            bg.Filled = true
            bg.Color = Color3.new(0, 0, 0)
            bg.Visible = false
            if trackDrawing then trackDrawing(bg) end
            e.HpBg = bg
        end
        local okBar, bar = pcall(Drawing.new, "Square")
        if okBar and bar then
            bar.Filled = true
            bar.Visible = false
            if trackDrawing then trackDrawing(bar) end
            e.HpBar = bar
        end
        espPool[plr] = e
        return e
    end

    local function isAimKeyDown()
        local k = Config.AimbotKey
        if k == nil or k == false or k == "None" or k == Enum.KeyCode.None then
            return true
        end
        if typeof(k) == "EnumItem" then
            if k.EnumType == Enum.UserInputType then
                return UserInputService:IsMouseButtonPressed(k)
            elseif k.EnumType == Enum.KeyCode then
                return UserInputService:IsKeyDown(k)
            end
        end
        return true
    end

    local function fireClick()
        if typeof(mouse1click) == "function" then
            pcall(mouse1click)
        elseif VirtualInputManager then
            pcall(function()
                local cam = workspace.CurrentCamera
                local vp = cam and cam.ViewportSize or Vector2.new(960, 540)
                VirtualInputManager:SendMouseButtonEvent(vp.X * 0.5, vp.Y * 0.5, 0, true, game, 1)
                task.delay(0.02, function()
                    VirtualInputManager:SendMouseButtonEvent(vp.X * 0.5, vp.Y * 0.5, 0, false, game, 1)
                end)
            end)
        end
    end

    function Rivals:Apply()
        if not running or Ryn._Unloaded then return self end
        local anyWeaponMod = Config.FastShootEnabled or Config.NoSpread or Config.NoRecoil or Config.InstantEquip or Config.GrabSmallHitboxes
        if anyWeaponMod or next(itemBackups) ~= nil then
            local lib = getItemLibrary()
            if lib then
                local items = lib.Items or lib
                if type(items) == "table" then
                    for _, tbl in pairs(items) do
                        applyWeaponTable(tbl)
                    end
                end
            end
            local fc = getFighterController()
            local eq = fc and fc.LocalFighter and fc.LocalFighter.EquippedItem
            if eq and type(eq.Info) == "table" then
                applyWeaponTable(eq.Info)
            end
        end
        if Config.SilentAimEnabled then
            ensureSilentHook()
        end
        return self
    end

    function Rivals:RestoreAll()
        Config.AimbotEnabled = false
        Config.EspEnabled = false
        Config.SilentAimEnabled = false
        Config.FastShootEnabled = false
        Config.NoSpread = false
        Config.NoRecoil = false
        Config.InstantEquip = false
        Config.GrabSmallHitboxes = false
        Config.HitboxChamsEnabled = false
        Config.ExpandHead = false
        Config.ExpandBody = false
        Config.TriggerBot = false
        Config.AlwaysSprint = false
        Config.SlideBoost = false
        Config.SlideJumpBoost = false

        restoreWeaponTables()
        restoreAllHitboxes()
        clearAllChams()
        for _, e in pairs(espPool) do
            hideEspEntry(e)
        end
        return self
    end

    trackLocal(Players.PlayerRemoving:Connect(destroyEspEntry))

    -- RenderStepped: Aimbot + ESP + HitBox Chams
    trackLocal(RunService.RenderStepped:Connect(function(dt)
        if not running or Ryn._Unloaded then return end
        if not (Config.AimbotEnabled or Config.EspEnabled or Config.HitboxChamsEnabled) then
            if next(espPool) ~= nil then
                for _, e in pairs(espPool) do hideEspEntry(e) end
            end
            if next(chamsPool) ~= nil then
                clearAllChams()
            end
            return
        end

        -- 1. RIVALS Aimbot
        if Config.AimbotEnabled and isAimKeyDown() then
            local _, part = getBestTarget(
                Config.AimbotFOV,
                Config.AimbotTargetPart,
                Config.AimbotWallCheck,
                Config.AimbotTeamCheck
            )
            local cam = workspace.CurrentCamera
            if cam and part then
                local alpha = math.clamp(1 - math.exp(-(60 * math.clamp(Config.AimbotSmoothness or 0.2, 0.01, 1)) * math.max(dt, 1 / 240)), 0.05, 1)
                if Config.AimbotStyle == "Mouse" and typeof(mousemoverel) == "function" then
                    local vp = cam:WorldToViewportPoint(part.Position)
                    local center = (UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter)
                        and (cam.ViewportSize * 0.5)
                        or UserInputService:GetMouseLocation()
                    local dx = (vp.X - center.X) * alpha
                    local dy = (vp.Y - center.Y) * alpha
                    pcall(mousemoverel, dx, dy)
                else
                    local targetCF = CFrame.lookAt(cam.CFrame.Position, part.Position)
                    cam.CFrame = cam.CFrame:Lerp(targetCF, alpha)
                end
            end
        end

        -- 2. RIVALS ESP
        if Config.EspEnabled then
            local cam = workspace.CurrentCamera
            if cam then
                for _, p in ipairs(Players:GetPlayers()) do
                    if p ~= LocalPlayer then
                        local e = getOrCreateEsp(p)
                        if e then
                            local alive, char, hum = isEnemyAlive(p)
                            local teamSkip = false
                            if Config.AimbotTeamCheck then
                                local ent, myTeamId = getEntityInfo(p)
                                if ent and myTeamId ~= nil and ent.TeamID ~= nil then
                                    teamSkip = (ent.TeamID == myTeamId)
                                end
                            end
                            local root = char and (char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart)
                            if alive and not teamSkip and root then
                                local rp, onScreen = cam:WorldToViewportPoint(root.Position)
                                if onScreen and rp.Z > 0 then
                                    local head = char:FindFirstChild("Head")
                                    local top = cam:WorldToViewportPoint((head and head.Position or root.Position) + Vector3.new(0, 1.1, 0))
                                    local bot = cam:WorldToViewportPoint(root.Position - Vector3.new(0, 3, 0))
                                    local h = math.max(12, math.abs(bot.Y - top.Y))
                                    local w = h * 0.58
                                    local x, y = rp.X - w * 0.5, top.Y
                                    local cl = math.max(4, math.min(w, h) * 0.28)
                                    local segs = {
                                        { Vector2.new(x, y), Vector2.new(x + cl, y) },
                                        { Vector2.new(x, y), Vector2.new(x, y + cl) },
                                        { Vector2.new(x + w, y), Vector2.new(x + w - cl, y) },
                                        { Vector2.new(x + w, y), Vector2.new(x + w, y + cl) },
                                        { Vector2.new(x, y + h), Vector2.new(x + cl, y + h) },
                                        { Vector2.new(x, y + h), Vector2.new(x, y + h - cl) },
                                        { Vector2.new(x + w, y + h), Vector2.new(x + w - cl, y + h) },
                                        { Vector2.new(x + w, y + h), Vector2.new(x + w, y + h - cl) },
                                    }
                                    for i = 1, 8 do
                                        local ln = e.Corners[i]
                                        if ln then
                                            ln.From = segs[i][1]
                                            ln.To = segs[i][2]
                                            ln.Color = Config.EspColor
                                            ln.Visible = true
                                        end
                                    end
                                    if e.Text then
                                        local label = p.DisplayName or p.Name
                                        if Config.EspShowDistance then
                                            local d = (cam.CFrame.Position - root.Position).Magnitude
                                            label = string.format("%s [%dm]", label, math.floor(d + 0.5))
                                        end
                                        e.Text.Text = label
                                        e.Text.Color = Config.EspColor
                                        e.Text.Position = Vector2.new(rp.X, y - 16)
                                        e.Text.Visible = true
                                    end
                                    if Config.EspShowHealth and hum and e.HpBg and e.HpBar then
                                        local frac = math.clamp(hum.Health / math.max(1, hum.MaxHealth), 0, 1)
                                        local fillH = math.max(1, h * frac)
                                        e.HpBg.Position = Vector2.new(x - 6, y - 1)
                                        e.HpBg.Size = Vector2.new(4, h + 2)
                                        e.HpBg.Visible = true
                                        e.HpBar.Position = Vector2.new(x - 5, y + (h - fillH))
                                        e.HpBar.Size = Vector2.new(2, fillH)
                                        e.HpBar.Color = Color3.fromRGB(math.floor(255 * (1 - frac)), math.floor(255 * frac), 60)
                                        e.HpBar.Visible = true
                                    else
                                        if e.HpBg then e.HpBg.Visible = false end
                                        if e.HpBar then e.HpBar.Visible = false end
                                    end
                                else
                                    hideEspEntry(e)
                                end
                            else
                                hideEspEntry(e)
                            end
                        end
                    end
                end
            end
        elseif next(espPool) ~= nil then
            for _, e in pairs(espPool) do
                hideEspEntry(e)
            end
        end

        -- 5. HitBox Chams (BoxHandleAdornment on HitboxHead / HitboxBody)
        if Config.HitboxChamsEnabled then
            local activeParts = {}
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= LocalPlayer then
                    local alive, char = isEnemyAlive(p)
                    if alive and char then
                        for _, child in ipairs(char:GetChildren()) do
                            if child:IsA("BasePart") and (child.Name == "HitboxHead" or child.Name == "HitboxBody") then
                                activeParts[child] = true
                                local box = chamsPool[child]
                                if not box or not box.Parent then
                                    box = Instance.new("BoxHandleAdornment")
                                    box.Name = "RynHitboxCham"
                                    box.Adornee = child
                                    box.AlwaysOnTop = true
                                    box.ZIndex = 5
                                    box.Parent = chamsFolder
                                    chamsPool[child] = box
                                end
                                box.Size = child.Size
                                box.Color3 = Config.HitboxChamsColor
                                box.Transparency = Config.HitboxChamsTransparency
                            end
                        end
                    end
                end
            end
            for part in pairs(chamsPool) do
                if not activeParts[part] or not part.Parent then
                    clearChamForPart(part)
                end
            end
        elseif next(chamsPool) ~= nil then
            clearAllChams()
        end
    end))

    -- Heartbeat: Hitbox Expander + TriggerBot + Sprint / Slide
    trackLocal(RunService.Heartbeat:Connect(function()
        if not running or Ryn._Unloaded then return end
        local anyHb = Config.FastShootEnabled or Config.NoSpread or Config.NoRecoil
            or Config.InstantEquip or Config.GrabSmallHitboxes
            or Config.ExpandHead or Config.ExpandBody
            or Config.TriggerBot or Config.AlwaysSprint or Config.SlideBoost
        if not anyHb then
            if next(hitboxBackups) ~= nil then
                restoreAllHitboxes()
            end
            return
        end

        -- Keep EquippedItem synced if FastShoot / NoSpread / NoRecoil is active
        if Config.FastShootEnabled or Config.NoSpread or Config.NoRecoil or Config.InstantEquip or Config.GrabSmallHitboxes then
            local fc = getFighterController()
            local eq = fc and fc.LocalFighter and fc.LocalFighter.EquippedItem
            if eq and type(eq.Info) == "table" and not itemBackups[eq.Info] then
                applyWeaponTable(eq.Info)
            end
        end

        -- Hitbox Expander
        if Config.ExpandHead or Config.ExpandBody then
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= LocalPlayer then
                    local alive, char = isEnemyAlive(p)
                    if char then
                        for _, desc in ipairs(char:GetChildren()) do
                            if desc:IsA("BasePart") then
                                local isHead = HEAD_PARTS[desc.Name] and desc.Name ~= "Head"
                                local isBody = BODY_PARTS[desc.Name]
                                if alive and ((isHead and Config.ExpandHead) or (isBody and Config.ExpandBody)) then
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
                                    local targetSize = orig.Size * scale
                                    local targetTransp = Config.HitboxTransparency
                                    if desc.Size ~= targetSize or math.abs(desc.Transparency - targetTransp) > 0.001 or desc.CanCollide or not desc.Massless then
                                        local ok = pcall(applyHitboxProps, desc, targetSize, targetTransp)
                                        if not ok then hitboxBackups[desc] = nil end
                                    end
                                elseif hitboxBackups[desc] then
                                    restoreHitboxPart(desc)
                                end
                            end
                        end
                    end
                end
            end
            for part in pairs(hitboxBackups) do
                if not part or not part.Parent then hitboxBackups[part] = nil end
            end
        elseif next(hitboxBackups) ~= nil then
            restoreAllHitboxes()
        end

        -- TriggerBot
        if Config.TriggerBot then
            local now = os.clock()
            if now - lastTriggerTime >= math.max(0.01, (Config.TriggerDelayMs or 40) / 1000) then
                local cam = workspace.CurrentCamera
                local myChar = LocalPlayer and LocalPlayer.Character
                if cam and myChar then
                    table.clear(trigExcludes)
                    table.insert(trigExcludes, myChar)
                    local vm = getViewModels()
                    if vm then table.insert(trigExcludes, vm) end
                    trigParams.FilterDescendantsInstances = trigExcludes
                    local hit = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * 800, trigParams)
                    if hit and hit.Instance and (ALL_HITBOXES[hit.Instance.Name] or hit.Instance.Name == "Head") then
                        local model = hit.Instance:FindFirstAncestorOfClass("Model")
                        local plr = model and Players:GetPlayerFromCharacter(model)
                        if plr and plr ~= LocalPlayer then
                            local alive = isEnemyAlive(plr)
                            if alive and not isTeammate(plr) then
                                lastTriggerTime = now
                                fireClick()
                            end
                        end
                    end
                end
            end
        end

        -- AlwaysSprint & SlideBoost
        if Config.AlwaysSprint or Config.SlideBoost then
            local fc = getFighterController()
            local lf = fc and fc.LocalFighter
            local mech = getMechanicsController()
            if Config.AlwaysSprint then
                if lf and lf.IsSprintingLocally ~= nil then lf.IsSprintingLocally = true end
                if mech and mech.IsSprinting ~= nil then mech.IsSprinting = true end
            end
            local myChar = LocalPlayer and LocalPlayer.Character
            local hum = myChar and myChar:FindFirstChildOfClass("Humanoid")
            local root = myChar and (myChar:FindFirstChild("HumanoidRootPart") or myChar.PrimaryPart)
            if Config.SlideBoost and hum and root and hum.Health > 0 then
                local sliding = (lf and lf.IsSlidingLocally) or (mech and mech.IsSliding) or (hum:GetState() == Enum.HumanoidStateType.Physics)
                if sliding and hum.MoveDirection.Magnitude > 0 then
                    local dir = hum.MoveDirection.Unit
                    local vel = root.AssemblyLinearVelocity
                    if Vector3.new(vel.X, 0, vel.Z).Magnitude < Config.SlideBoostPower then
                        root.AssemblyLinearVelocity = Vector3.new(dir.X * Config.SlideBoostPower, vel.Y, dir.Z * Config.SlideBoostPower)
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
        local fc = getFighterController()
        local lf = fc and fc.LocalFighter
        local mech = getMechanicsController()
        local sliding = (lf and lf.IsSlidingLocally) or (mech and mech.IsSliding) or (hum:GetState() == Enum.HumanoidStateType.Physics)
        if sliding and hum.MoveDirection.Magnitude > 0 then
            local dir = hum.MoveDirection.Unit
            local pwr = Config.SlideJumpPower or 58
            root.AssemblyLinearVelocity = Vector3.new(dir.X * pwr, math.max(root.AssemblyLinearVelocity.Y, 52), dir.Z * pwr)
        end
    end))

    function Rivals:Destroy()
        running = false
        self:RestoreAll()
        for _, conn in ipairs(connections) do
            pcall(function() conn:Disconnect() end)
        end
        table.clear(connections)
        for plr in pairs(espPool) do
            destroyEspEntry(plr)
        end
        if chamsFolder and chamsFolder.Parent then
            pcall(function() chamsFolder:Destroy() end)
        end
    end

    if onUnload then
        onUnload(function()
            Rivals:Destroy()
        end)
    end
    if RootGui then
        trackLocal(RootGui.Destroying:Connect(function()
            Rivals:Destroy()
        end))
    end

    Ryn.Rivals = Rivals
    return Rivals
end
