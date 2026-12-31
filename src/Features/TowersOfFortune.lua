--[[
    Ryn UI Library - Towers of Fortune Game Module (Ryn.TowersOfFortune)
    Tailored to [SPEAR] Towers of Fortune (GameId 10773001670 / PlaceId 108114331578868).
    Hooks into ReplicatedStorage.MC.Config, ReplicatedStorage.MCRemotes.Action,
    and PoFClient (Movement, Settings, Hud, Viewmodel, Chars).
    Cleans up all config overrides, connections, and Drawing ESPs on RestoreAll() / Unload().
]]

return function(Ryn)
    local Services = Ryn._Services
    local Players = Services.Players
    local RunService = Services.RunService
    local Workspace = (Services.getService and Services.getService("Workspace")) or workspace
    local UserInputService = Services.UserInputService
    local ReplicatedStorage = Services.getService("ReplicatedStorage")
    local LocalPlayer = Services.LocalPlayer
    local track = Ryn._Internal.track
    local trackDrawing = Ryn._Internal.trackDrawing

    local HAS_DRAWING = (typeof(Drawing) == "table" and typeof(Drawing.new) == "function")
        or typeof(Drawing) == "function"

    local TowersOfFortune = {}
    local connections = {}

    local function trackLocal(conn)
        if conn then
            table.insert(connections, conn)
            if track then track(conn) end
        end
        return conn
    end

    local Config = {
        -- Combat
        KillAura = false,
        AutoCrit = false,
        AuraRange = 9.0, -- studs (3.0 blocks = safe client reach; SERVER_REACH is 11.7)
        AuraDelayMs = 220,
        AuraTeamCheck = true,
        AuraWallCheck = true,
        AuraTargetBots = false,
        AuraSwingVisual = true,
        ExtendedReach = false,
        ReachBlocks = 3.5,
        ExtendedBuildReach = false,
        BuildReachBlocks = 5.2,

        -- Movement & Survival
        Fly = false,
        FlySpeed = 0.26,
        AirWalk = false,
        AirJump = false,
        Scaffold = false,
        SpeedBoost = false,
        SpeedMultiplier = 1.15,
        LowGravity = false,
        GravityScale = 0.65,
        AlwaysSprint = false,
        NoFreeze = false,
        AutoBridge = false,
        AntiVoid = false,

        -- Visuals
        EnemyESP = false,
        ESPTeamCheck = true,
        ESPMaxDistance = 300,
        DropESP = false,
        DropValuableOnly = true,
        DropMaxDistance = 200,
    }
    TowersOfFortune.Config = Config

    -- Lazy-resolved game references
    local cachedMCConfig = nil
    local cachedConfigBackups = nil
    local cachedActionRemote = nil
    local cachedMovement = nil
    local cachedSettings = nil
    local cachedHud = nil
    local cachedViewmodel = nil
    local cachedChars = nil
    local cachedBlocks = nil
    local cachedSync = nil
    local cachedCamera = nil
    local cachedPlayerPhysics = nil
    local cachedCollision = nil
    local origPhysicsStep = nil
    local physicsHookInstalled = false

    local function safeRequire(inst)
        if not inst or not inst:IsA("ModuleScript") then return nil end
        local ok, res = pcall(require, inst)
        if ok and type(res) == "table" then return res end
        return nil
    end

    local function getMCConfig()
        if cachedMCConfig then return cachedMCConfig end
        local mc = ReplicatedStorage and ReplicatedStorage:FindFirstChild("MC")
        local mod = mc and mc:FindFirstChild("Config")
        cachedMCConfig = safeRequire(mod)
        if cachedMCConfig and not cachedConfigBackups then
            cachedConfigBackups = {
                REACH = cachedMCConfig.REACH,
                BUILD_REACH = cachedMCConfig.BUILD_REACH,
                WALK_SPEED = cachedMCConfig.WALK_SPEED,
                SPRINT_SPEED = cachedMCConfig.SPRINT_SPEED,
                GRAVITY = cachedMCConfig.GRAVITY,
            }
        end
        return cachedMCConfig
    end

    local function getActionRemote()
        if cachedActionRemote and cachedActionRemote.Parent then return cachedActionRemote end
        local rem = ReplicatedStorage and ReplicatedStorage:FindFirstChild("MCRemotes")
        local act = rem and rem:FindFirstChild("Action")
        if act and act:IsA("RemoteEvent") then
            cachedActionRemote = act
        end
        return cachedActionRemote
    end

    local function getPoFModule(name)
        local ps = LocalPlayer and LocalPlayer:FindFirstChild("PlayerScripts")
        local pof = ps and ps:FindFirstChild("PoFClient")
        return safeRequire(pof and pof:FindFirstChild(name))
    end

    local function getMovement()
        if not cachedMovement then cachedMovement = getPoFModule("Movement") end
        return cachedMovement
    end

    local function getSettings()
        if not cachedSettings then cachedSettings = getPoFModule("Settings") end
        return cachedSettings
    end

    local function getHud()
        if not cachedHud then cachedHud = getPoFModule("Hud") end
        return cachedHud
    end

    local function getViewmodel()
        if not cachedViewmodel then cachedViewmodel = getPoFModule("Viewmodel") end
        return cachedViewmodel
    end

    local function getChars()
        if not cachedChars then cachedChars = getPoFModule("Chars") end
        return cachedChars
    end

    local function getBlocks()
        if not cachedBlocks then cachedBlocks = getPoFModule("Blocks") end
        return cachedBlocks
    end

    local function getSync()
        if not cachedSync then cachedSync = getPoFModule("Sync") end
        return cachedSync
    end

    local function getCameraMod()
        if not cachedCamera then cachedCamera = getPoFModule("Camera") end
        return cachedCamera
    end

    local function getPlayerPhysics()
        if cachedPlayerPhysics then return cachedPlayerPhysics end
        local sh = ReplicatedStorage and ReplicatedStorage:FindFirstChild("Shared")
        local ph = sh and sh:FindFirstChild("Physics")
        cachedPlayerPhysics = safeRequire(ph and ph:FindFirstChild("PlayerPhysics"))
        return cachedPlayerPhysics
    end

    local function getCollision()
        if cachedCollision then return cachedCollision end
        local mc = ReplicatedStorage and ReplicatedStorage:FindFirstChild("MC")
        cachedCollision = safeRequire(mc and mc:FindFirstChild("Collision"))
        return cachedCollision
    end

    local visParams = RaycastParams.new()
    visParams.FilterType = Enum.RaycastFilterType.Exclude
    visParams.IgnoreWater = true
    local visExcludes = {}

    local function hasLineOfSight(originPos, targetPos, myChar, targetChar)
        table.clear(visExcludes)
        if myChar then table.insert(visExcludes, myChar) end
        if targetChar then table.insert(visExcludes, targetChar) end
        visParams.FilterDescendantsInstances = visExcludes
        local hit = Workspace:Raycast(originPos, targetPos - originPos, visParams)
        return hit == nil
    end

    local function isTeammate(player)
        if not player or player == LocalPlayer then return true end
        if LocalPlayer and LocalPlayer.Team ~= nil and player.Team ~= nil then
            return player.Team == LocalPlayer.Team
        end
        return false
    end

    local function isValidChar(char)
        if not char or not char.Parent then return false, nil, nil end
        local hum = char:FindFirstChildOfClass("Humanoid")
        local root = char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart
        if not root or not root:IsA("BasePart") then return false, nil, nil end
        if hum and hum.Health <= 0 then return false, nil, nil end
        return true, root, hum
    end

    function TowersOfFortune:ApplyConfigPatches()
        local cfg = getMCConfig()
        if not cfg or not cachedConfigBackups then return end

        cfg.REACH = Config.ExtendedReach and (Config.ReachBlocks or cachedConfigBackups.REACH) or cachedConfigBackups.REACH
        cfg.BUILD_REACH = Config.ExtendedBuildReach and (Config.BuildReachBlocks or cachedConfigBackups.BUILD_REACH) or cachedConfigBackups.BUILD_REACH

        local mult = Config.SpeedBoost and (Config.SpeedMultiplier or 1) or 1
        cfg.WALK_SPEED = (cachedConfigBackups.WALK_SPEED or 4.317) * mult
        cfg.SPRINT_SPEED = (cachedConfigBackups.SPRINT_SPEED or 5.612) * mult

        local gScale = Config.LowGravity and (Config.GravityScale or 1) or 1
        cfg.GRAVITY = (cachedConfigBackups.GRAVITY or 0.08) * gScale

        if Config.AutoBridge then
            local s = getSettings()
            if s and type(s.data) == "table" then
                s.data.autoBridge = true
            end
        end
    end

    -- Drawing ESP pools
    local playerEspPool = {} -- [Player] = { corners = {8 Lines}, label = Text }
    local dropEspPool = {}   -- [Instance] = Text

    local function newDrawing(kind, props)
        if not HAS_DRAWING then return nil end
        local ok, obj = pcall(Drawing.new, kind)
        if not ok or not obj then return nil end
        for k, v in pairs(props) do
            pcall(function() obj[k] = v end)
        end
        if trackDrawing then trackDrawing(obj) end
        return obj
    end

    local function removePlayerEsp(player)
        local entry = playerEspPool[player]
        if not entry then return end
        for _, line in ipairs(entry.corners) do
            pcall(function() line.Visible = false; line:Remove() end)
        end
        if entry.label then
            pcall(function() entry.label.Visible = false; entry.label:Remove() end)
        end
        playerEspPool[player] = nil
    end

    local function clearAllPlayerEsp()
        for player in pairs(playerEspPool) do
            removePlayerEsp(player)
        end
    end

    local function removeDropEsp(inst)
        local lbl = dropEspPool[inst]
        if not lbl then return end
        pcall(function() lbl.Visible = false; lbl:Remove() end)
        dropEspPool[inst] = nil
    end

    local function clearAllDropEsp()
        for inst in pairs(dropEspPool) do
            removeDropEsp(inst)
        end
    end

    local VALUABLE_DROPS = {
        tnt = true,
        fireball = true,
        ender_pearl = true,
        golden_apple = true,
        enchanted_golden_apple = true,
        spear = true,
        diamond_sword = true,
        iron_sword = true,
        stone_sword = true,
        wooden_sword = true,
        bow = true,
        wind_charge = true,
        water_bucket = true,
        lava_bucket = true,
    }

    local function setCornerBox(corners, x, y, w, h, color)
        local len = math.max(4, math.min(w, h) * 0.28)
        local x2, y2 = x + w, y + h
        local coords = {
            { x, y, x + len, y },
            { x, y, x, y + len },
            { x2, y, x2 - len, y },
            { x2, y, x2, y + len },
            { x, y2, x + len, y2 },
            { x, y2, x, y2 - len },
            { x2, y2, x2 - len, y2 },
            { x2, y2, x2, y2 - len },
        }
        for i = 1, 8 do
            local line = corners[i]
            local c = coords[i]
            line.From = Vector2.new(c[1], c[2])
            line.To = Vector2.new(c[3], c[4])
            line.Color = color
            line.Visible = true
        end
    end

    local lastAuraTime = 0
    local lastSafePos = nil
    local lastAntiVoidTime = 0
    local lastAirJumpTime = 0
    local lastScaffoldTime = 0
    local flyTickCount = 0

    local function ensurePhysicsHook()
        if physicsHookInstalled then return end
        local pp = getPlayerPhysics()
        if not pp or type(pp.step) ~= "function" then return end
        physicsHookInstalled = true
        origPhysicsStep = pp.step

        local function hookedStep(st, input, ...)
            local mov = getMovement()
            local isMine = mov and type(mov.state) == "function" and (st == mov.state())

            if isMine and Config.Fly then
                local cam = Workspace.CurrentCamera
                if cam then
                    local look = cam.CFrame.LookVector
                    local right = cam.CFrame.RightVector
                    local flatLook = Vector3.new(look.X, 0, look.Z)
                    local flatRight = Vector3.new(right.X, 0, right.Z)
                    if flatLook.Magnitude > 0.001 then flatLook = flatLook.Unit end
                    if flatRight.Magnitude > 0.001 then flatRight = flatRight.Unit end

                    local moveDir = Vector3.zero
                    if UserInputService:IsKeyDown(Enum.KeyCode.W) then moveDir = moveDir + flatLook end
                    if UserInputService:IsKeyDown(Enum.KeyCode.S) then moveDir = moveDir - flatLook end
                    if UserInputService:IsKeyDown(Enum.KeyCode.D) then moveDir = moveDir + flatRight end
                    if UserInputService:IsKeyDown(Enum.KeyCode.A) then moveDir = moveDir - flatRight end
                    if moveDir.Magnitude > 0.001 then moveDir = moveDir.Unit end

                    local vert = 0
                    if UserInputService:IsKeyDown(Enum.KeyCode.Space) then vert = vert + 1 end
                    if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then vert = vert - 1 end

                    local spd = Config.FlySpeed or 0.26
                    flyTickCount = (flyTickCount + 1) % 10
                    local vy = vert * (spd * 0.85)
                    if vert == 0 then
                        vy = (flyTickCount == 0) and -0.06 or 0.02
                    end

                    local flyVec = Vector3.new(moveDir.X * spd, vy, moveDir.Z * spd)
                    if type(pp.setMotion) == "function" then
                        pp.setMotion(st, flyVec)
                    else
                        st.motion = flyVec
                    end
                    st.fallDistance = 0

                    if type(input) == "table" then
                        input.forward = 0
                        input.strafe = 0
                        input.jump = false
                        input.sneak = false
                    end
                    local res = { origPhysicsStep(st, input, ...) }
                    if type(pp.setMotion) == "function" then
                        pp.setMotion(st, flyVec)
                    else
                        st.motion = flyVec
                    end
                    st.fallDistance = 0
                    return table.unpack(res)
                end
            elseif isMine and Config.AirJump then
                if not st.onGround and UserInputService:IsKeyDown(Enum.KeyCode.Space) then
                    local now = os.clock()
                    if (now - lastAirJumpTime) >= 0.24 then
                        lastAirJumpTime = now
                        st.onGround = true
                        st.fallDistance = 0
                        if type(input) == "table" then
                            input.jump = true
                        end
                    end
                end
            end

            return origPhysicsStep(st, input, ...)
        end

        pp.step = hookedStep
    end

    local airWalkPart = nil
    local airWalkY = nil

    local function destroyAirWalk()
        if airWalkPart then
            local col = getCollision()
            if col and type(col.removePart) == "function" then
                pcall(col.removePart, airWalkPart)
            end
            pcall(function() airWalkPart:Destroy() end)
            airWalkPart = nil
        end
        airWalkY = nil
    end

    function TowersOfFortune:RestoreAll()
        if cachedMCConfig and cachedConfigBackups then
            for k, v in pairs(cachedConfigBackups) do
                cachedMCConfig[k] = v
            end
        end
        if physicsHookInstalled and cachedPlayerPhysics and origPhysicsStep then
            cachedPlayerPhysics.step = origPhysicsStep
            physicsHookInstalled = false
        end
        destroyAirWalk()
        clearAllPlayerEsp()
        clearAllDropEsp()
    end

    function TowersOfFortune:Set(key, value)
        Config[key] = value
        self:ApplyConfigPatches()
        if (key == "Fly" or key == "AirJump") and value then
            ensurePhysicsHook()
        elseif key == "AirWalk" and not value then
            destroyAirWalk()
        elseif key == "EnemyESP" and not value then
            clearAllPlayerEsp()
        elseif key == "DropESP" and not value then
            clearAllDropEsp()
        end
    end

    trackLocal(RunService.Heartbeat:Connect(function(dt)
        local myChar = LocalPlayer and LocalPlayer.Character
        local myValid, myRoot = isValidChar(myChar)
        local mov = getMovement()

        -- AirWalk (registers a 24x1x24 invisible platform in MC.Collision under player)
        if Config.AirWalk and myValid and myRoot then
            local col = getCollision()
            local cfg = getMCConfig()
            local blockSize = (cfg and cfg.BLOCK) or 3
            local st = (mov and type(mov.state) == "function") and mov.state() or nil
            local feetY = (st and st.pos) and (st.pos.Y * blockSize) or (myRoot.Position.Y - 3)
            local posX = (st and st.pos) and (st.pos.X * blockSize) or myRoot.Position.X
            local posZ = (st and st.pos) and (st.pos.Z * blockSize) or myRoot.Position.Z

            if not airWalkY then
                airWalkY = feetY - 0.5
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
                airWalkY = math.max(airWalkY, feetY - 0.5)
            elseif UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
                airWalkY = airWalkY - (14 * (dt or 0.016))
            end

            if not airWalkPart or not airWalkPart.Parent then
                airWalkPart = Instance.new("Part")
                airWalkPart.Name = "RynAirWalkPad"
                airWalkPart.Anchored = true
                airWalkPart.CanCollide = true
                airWalkPart.Transparency = 1
                airWalkPart.Size = Vector3.new(24, 1, 24)
                airWalkPart.CFrame = CFrame.new(posX, airWalkY, posZ)
                airWalkPart.Parent = Workspace
                if col and type(col.addPart) == "function" then
                    pcall(col.addPart, airWalkPart)
                end
            else
                local targetPos = Vector3.new(posX, airWalkY, posZ)
                if math.abs(airWalkPart.Position.Y - airWalkY) > 0.05
                    or math.abs(airWalkPart.Position.X - posX) > 6
                    or math.abs(airWalkPart.Position.Z - posZ) > 6 then
                    if col and type(col.removePart) == "function" then
                        pcall(col.removePart, airWalkPart)
                    end
                    airWalkPart.CFrame = CFrame.new(targetPos)
                    if col and type(col.addPart) == "function" then
                        pcall(col.addPart, airWalkPart)
                    end
                end
            end
        elseif airWalkPart then
            destroyAirWalk()
        end

        -- Scaffold (places held block beneath feet during round; bypasses reach limits)
        if Config.Scaffold and mov and type(mov.state) == "function" then
            local now = os.clock()
            if (now - lastScaffoldTime) >= 0.09 then
                local inRound = LocalPlayer and LocalPlayer:GetAttribute("InRound")
                if inRound and Workspace:GetAttribute("RoundState") == "playing" then
                    local st = mov.state()
                    local blk = getBlocks()
                    if st and st.pos and blk and type(blk.placeCell) == "function" then
                        local cell = Vector3.new(
                            math.floor(st.pos.X),
                            math.floor(st.pos.Y - 0.1),
                            math.floor(st.pos.Z)
                        )
                        lastScaffoldTime = now
                        pcall(blk.placeCell, cell)
                    end
                end
            end
        end

        -- Movement & Config assists
        if Config.AlwaysSprint and mov then
            mov.sprinting = true
            mov.freshSprint = true
        end
        if Config.NoFreeze and mov then
            mov.frozen = false
        end
        if Config.AutoBridge then
            local s = getSettings()
            if s and type(s.data) == "table" and s.data.autoBridge == false then
                s.data.autoBridge = true
            end
        end

        -- Anti-Void recovery
        if Config.AntiVoid and myValid and myRoot then
            local cfg = getMCConfig()
            local voidY = (cfg and cfg.ARENA_VOID_Y) or -26
            local inGround = mov and mov.onGround
            if inGround and myRoot.Position.Y > voidY + 8 then
                lastSafePos = myRoot.Position
            elseif myRoot.Position.Y <= voidY + 5 and lastSafePos and (os.clock() - lastAntiVoidTime) > 0.6 then
                lastAntiVoidTime = os.clock()
                if mov and type(mov.teleportLocal) == "function" then
                    pcall(mov.teleportLocal, lastSafePos + Vector3.new(0, 2, 0))
                else
                    myRoot.CFrame = CFrame.new(lastSafePos + Vector3.new(0, 2, 0))
                end
                if mov and mov.velocity ~= nil then
                    mov.velocity = Vector3.zero
                end
            end
        end

        -- KillAura
        if Config.KillAura and myValid and myRoot then
            local now = os.clock()
            local delaySec = math.max(0.05, (Config.AuraDelayMs or 120) / 1000)
            if (now - lastAuraTime) >= delaySec then
                local act = getActionRemote()
                if act then
                    local bestChar = nil
                    local bestRoot = nil
                    local bestDist = Config.AuraRange or 11.7
                    local myPos = myRoot.Position

                    for _, p in ipairs(Players:GetPlayers()) do
                        if p ~= LocalPlayer and (not Config.AuraTeamCheck or not isTeammate(p)) then
                            local ok, root = isValidChar(p.Character)
                            if ok then
                                local d = (root.Position - myPos).Magnitude
                                if d <= bestDist and (not Config.AuraWallCheck or hasLineOfSight(myPos, root.Position, myChar, p.Character)) then
                                    bestDist = d
                                    bestChar = p.Character
                                    bestRoot = root
                                end
                            end
                        end
                    end

                    if Config.AuraTargetBots then
                        local bots = Workspace:FindFirstChild("Bots")
                        if bots then
                            for _, bot in ipairs(bots:GetChildren()) do
                                if bot:IsA("Model") and bot.Name ~= "Shopkeeper" then
                                    local ok, root = isValidChar(bot)
                                    if ok then
                                        local d = (root.Position - myPos).Magnitude
                                        if d <= bestDist and (not Config.AuraWallCheck or hasLineOfSight(myPos, root.Position, myChar, bot)) then
                                            bestDist = d
                                            bestChar = bot
                                            bestRoot = root
                                        end
                                    end
                                end
                            end
                        end
                    end

                    if bestChar and bestRoot then
                        lastAuraTime = now
                        local delta = bestRoot.Position - myPos
                        local lookVec = delta.Magnitude > 0.001 and delta.Unit or myRoot.CFrame.LookVector
                        if Config.AuraSwingVisual then
                            local vm = getViewmodel()
                            if vm and type(vm.swing) == "function" then pcall(vm.swing) end
                            local ch = getChars()
                            if ch and type(ch.swing) == "function" then pcall(ch.swing, myChar) end
                        end
                        local freshSprint = (mov and mov.freshSprint) or false
                        if Config.AutoCrit and mov and type(mov.state) == "function" then
                            local st = mov.state()
                            local syncMod = getSync()
                            local camMod = getCameraMod()
                            if st and st.pos and st.onGround and syncMod and type(syncMod.send) == "function" then
                                local yaw = (camMod and camMod.yaw) or st.yaw or 0
                                local pitch = (camMod and camMod.pitch) or st.pitch or 0
                                local sneak = st.sneaking == true
                                pcall(syncMod.send, st.pos + Vector3.new(0, 0.0625, 0), yaw, pitch, false, sneak)
                                pcall(syncMod.send, st.pos + Vector3.new(0, 0.015, 0), yaw, pitch, false, sneak)
                                freshSprint = false
                                act:FireServer("attack", bestChar, lookVec, false)
                                pcall(syncMod.send, st.pos, yaw, pitch, true, sneak)
                            else
                                act:FireServer("attack", bestChar, lookVec, false)
                            end
                        else
                            act:FireServer("attack", bestChar, lookVec, freshSprint)
                        end
                    end
                end
            end
        end
    end))

    trackLocal(RunService.RenderStepped:Connect(function()
        if not HAS_DRAWING then return end
        local cam = Workspace.CurrentCamera
        if not cam then return end
        local camPos = cam.CFrame.Position

        -- Enemy ESP
        if Config.EnemyESP then
            local activePlayers = {}
            local enemyColor = Color3.fromRGB(255, 85, 85)
            local maxDist = Config.ESPMaxDistance or 300

            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= LocalPlayer and (not Config.ESPTeamCheck or not isTeammate(p)) then
                    local ok, root = isValidChar(p.Character)
                    if ok then
                        local dist = (root.Position - camPos).Magnitude
                        if dist <= maxDist then
                            local headPos = root.Position + Vector3.new(0, 2.7, 0)
                            local feetPos = root.Position - Vector3.new(0, 3.0, 0)
                            local topVP, topOn = cam:WorldToViewportPoint(headPos)
                            local botVP, botOn = cam:WorldToViewportPoint(feetPos)
                            if (topOn or botOn) and topVP.Z > 0 and botVP.Z > 0 then
                                local h = math.max(12, math.abs(botVP.Y - topVP.Y))
                                local w = h * 0.58
                                local x = topVP.X - w * 0.5
                                local y = topVP.Y
                                activePlayers[p] = true
                                local entry = playerEspPool[p]
                                if not entry then
                                    local corners = {}
                                    for i = 1, 8 do
                                        corners[i] = newDrawing("Line", { Thickness = 1.5, Color = enemyColor, Visible = false })
                                    end
                                    entry = {
                                        corners = corners,
                                        label = newDrawing("Text", {
                                            Size = 13,
                                            Center = true,
                                            Outline = true,
                                            Color = Color3.fromRGB(255, 255, 255),
                                            Visible = false,
                                        }),
                                    }
                                    playerEspPool[p] = entry
                                end
                                setCornerBox(entry.corners, x, y, w, h, enemyColor)
                                if entry.label then
                                    entry.label.Text = string.format("%s [%.0fm]", p.Name, dist)
                                    entry.label.Position = Vector2.new(topVP.X, y - 16)
                                    entry.label.Visible = true
                                end
                            end
                        end
                    end
                end
            end

            for p in pairs(playerEspPool) do
                if not activePlayers[p] then
                    removePlayerEsp(p)
                end
            end
        elseif next(playerEspPool) ~= nil then
            clearAllPlayerEsp()
        end

        -- Drop ESP
        if Config.DropESP then
            local activeDrops = {}
            local dropsFolder = Workspace:FindFirstChild("Drops")
            local maxDist = Config.DropMaxDistance or 200
            if dropsFolder then
                for _, item in ipairs(dropsFolder:GetChildren()) do
                    local posPart = item:IsA("BasePart") and item or (item:IsA("Model") and (item.PrimaryPart or item:FindFirstChildWhichIsA("BasePart")))
                    if posPart then
                        local nameLower = string.lower(item.Name)
                        local isValuable = VALUABLE_DROPS[nameLower] == true
                        if not Config.DropValuableOnly or isValuable then
                            local dist = (posPart.Position - camPos).Magnitude
                            if dist <= maxDist then
                                local vp, onScreen = cam:WorldToViewportPoint(posPart.Position)
                                if onScreen and vp.Z > 0 then
                                    activeDrops[item] = true
                                    local lbl = dropEspPool[item]
                                    if not lbl then
                                        lbl = newDrawing("Text", {
                                            Size = 12,
                                            Center = true,
                                            Outline = true,
                                            Visible = false,
                                        })
                                        dropEspPool[item] = lbl
                                    end
                                    if lbl then
                                        lbl.Color = isValuable and Color3.fromRGB(255, 210, 80) or Color3.fromRGB(120, 220, 255)
                                        lbl.Text = string.format("%s [%.0fm]", item.Name, dist)
                                        lbl.Position = Vector2.new(vp.X, vp.Y)
                                        lbl.Visible = true
                                    end
                                end
                            end
                        end
                    end
                end
            end
            for item in pairs(dropEspPool) do
                if not activeDrops[item] then
                    removeDropEsp(item)
                end
            end
        elseif next(dropEspPool) ~= nil then
            clearAllDropEsp()
        end
    end))

    if Ryn.OnUnload then
        Ryn:OnUnload(function()
            TowersOfFortune:RestoreAll()
        end)
    end

    Ryn.TowersOfFortune = TowersOfFortune
end
