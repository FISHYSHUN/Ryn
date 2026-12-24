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
    local RootGui = Ryn._Internal.RootGui

    local HAS_DRAWING = (typeof(Drawing) == "table" and typeof(Drawing.new) == "function")
        or typeof(Drawing) == "function"

    local EspFolder = Instance.new("Folder")
    EspFolder.Name = "RynSpinAndHide2DESP"
    if RootGui then
        EspFolder.Parent = RootGui
    end

    local SpinAndHide = {}
    local connections = {}
    local running = false
    local interacting = false
    local lastShooterAlert = 0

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
        AutoDoors = false,
        AutoRevive = false,
        AutoMedkit = false,
        AutoMedkitHP = 70,
        AntiBlind = false,
        ShooterAlertEnabled = false,
        ShooterAlertDist = 35,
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
    local hiddenBlindFrames = {} -- [GuiObject] = origVisible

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

    local function safeRemoveDrawing(obj)
        if not obj then return end
        pcall(function()
            if typeof(obj.Remove) == "function" then
                obj:Remove()
            elseif typeof(obj.Destroy) == "function" then
                obj:Destroy()
            end
        end)
    end

    local function clearEspFor(inst)
        local rec = espObjects[inst]
        if rec then
            if rec.Corners then
                for _, line in ipairs(rec.Corners) do
                    safeRemoveDrawing(line)
                end
            end
            safeRemoveDrawing(rec.Label)
            if rec.GuiCorners then
                for _, bar in ipairs(rec.GuiCorners) do
                    pcall(function() bar:Destroy() end)
                end
            end
            if rec.GuiLabel then pcall(function() rec.GuiLabel:Destroy() end) end
            espObjects[inst] = nil
        end
    end

    local function clearAllEsp()
        for inst in pairs(espObjects) do
            clearEspFor(inst)
        end
    end

    local function getTargetBounds(target)
        if target:IsA("Model") then
            local ok, cf, size = pcall(function() return target:GetBoundingBox() end)
            if ok and cf and size then
                return cf.Position, math.max(1.5, size.Y), math.max(1.5, math.max(size.X, size.Z))
            end
            local p = target.PrimaryPart or target:FindFirstChildWhichIsA("BasePart", true)
            if p then
                return p.Position, math.max(2, p.Size.Y), math.max(2, p.Size.X)
            end
        elseif target:IsA("BasePart") then
            return target.Position, math.max(1.5, target.Size.Y), math.max(1.5, target.Size.X)
        end
        return nil, nil, nil
    end

    local function ensureEsp(target, color, labelText, cam)
        if not target or not target.Parent or not cam then return end
        local pos, height3D, width3D = getTargetBounds(target)
        if not pos then return end

        local rec = espObjects[target]
        if not rec then
            rec = { UsingDrawing = HAS_DRAWING }
            if HAS_DRAWING then
                local corners = {}
                local okAll = true
                for i = 1, 8 do
                    local okL, ln = pcall(Drawing.new, "Line")
                    if okL and ln then
                        ln.Thickness = 1.5
                        ln.Visible = false
                        if Ryn._Internal.trackDrawing then Ryn._Internal.trackDrawing(ln) end
                        corners[i] = ln
                    else
                        okAll = false
                        break
                    end
                end
                local okTxt, txt = pcall(Drawing.new, "Text")
                if okAll and okTxt and txt then
                    txt.Center = true
                    txt.Outline = true
                    txt.Size = 13
                    txt.Visible = false
                    if Ryn._Internal.trackDrawing then Ryn._Internal.trackDrawing(txt) end
                    rec.Corners = corners
                    rec.Label = txt
                else
                    for _, ln in ipairs(corners) do safeRemoveDrawing(ln) end
                    safeRemoveDrawing(txt)
                    rec.UsingDrawing = false
                end
            end
            if not rec.UsingDrawing then
                local guiCorners = {}
                for i = 1, 8 do
                    local bar = Instance.new("Frame")
                    bar.Name = "RynSH_Edge_" .. i
                    bar.BorderSizePixel = 0
                    bar.Visible = false
                    bar.Parent = EspFolder
                    guiCorners[i] = bar
                end
                rec.GuiCorners = guiCorners

                local lbl = Instance.new("TextLabel")
                lbl.Name = "RynSH_Tag"
                lbl.BackgroundTransparency = 1
                lbl.Font = Enum.Font.Code
                lbl.TextSize = 12
                lbl.TextStrokeTransparency = 0.2
                lbl.Size = UDim2.fromOffset(180, 18)
                lbl.AnchorPoint = Vector2.new(0.5, 1)
                lbl.Visible = false
                lbl.Parent = EspFolder
                rec.GuiLabel = lbl
            end
            espObjects[target] = rec
        end

        local centerScreen, onScreen = cam:WorldToViewportPoint(pos)
        if centerScreen.Z <= 0 or not onScreen then
            if rec.Corners then
                for _, ln in ipairs(rec.Corners) do ln.Visible = false end
            end
            if rec.Label then rec.Label.Visible = false end
            if rec.GuiCorners then
                for _, bar in ipairs(rec.GuiCorners) do bar.Visible = false end
            end
            if rec.GuiLabel then rec.GuiLabel.Visible = false end
            return
        end

        local topScreen = cam:WorldToViewportPoint(pos + Vector3.new(0, height3D * 0.5, 0))
        local botScreen = cam:WorldToViewportPoint(pos - Vector3.new(0, height3D * 0.5, 0))
        local boxH = math.clamp(math.abs(botScreen.Y - topScreen.Y), 10, 420)
        local boxW = math.clamp(boxH * (width3D / math.max(1, height3D)), 10, 320)
        local x0 = centerScreen.X - boxW * 0.5
        local y0 = topScreen.Y
        local x1 = x0 + boxW
        local y1 = y0 + boxH
        local edgeLen = math.max(4, math.min(boxW, boxH) * 0.28)

        local dist = math.floor((cam.CFrame.Position - pos).Magnitude + 0.5)
        local fullText = labelText and string.format("%s [%dm]", labelText, dist) or string.format("[%dm]", dist)

        if rec.UsingDrawing then
            local c = rec.Corners
            -- Top-Left
            c[1].From = Vector2.new(x0, y0); c[1].To = Vector2.new(x0 + edgeLen, y0)
            c[2].From = Vector2.new(x0, y0); c[2].To = Vector2.new(x0, y0 + edgeLen)
            -- Top-Right
            c[3].From = Vector2.new(x1, y0); c[3].To = Vector2.new(x1 - edgeLen, y0)
            c[4].From = Vector2.new(x1, y0); c[4].To = Vector2.new(x1, y0 + edgeLen)
            -- Bottom-Left
            c[5].From = Vector2.new(x0, y1); c[5].To = Vector2.new(x0 + edgeLen, y1)
            c[6].From = Vector2.new(x0, y1); c[6].To = Vector2.new(x0, y1 - edgeLen)
            -- Bottom-Right
            c[7].From = Vector2.new(x1, y1); c[7].To = Vector2.new(x1 - edgeLen, y1)
            c[8].From = Vector2.new(x1, y1); c[8].To = Vector2.new(x1, y1 - edgeLen)

            for i = 1, 8 do
                c[i].Color = color
                c[i].Visible = true
            end

            if labelText then
                rec.Label.Text = fullText
                rec.Label.Color = color
                rec.Label.Position = Vector2.new(centerScreen.X, y0 - 15)
                rec.Label.Visible = true
            else
                rec.Label.Visible = false
            end
        else
            local gc = rec.GuiCorners
            local t = 2
            local specs = {
                { x0, y0, edgeLen, t },
                { x0, y0, t, edgeLen },
                { x1 - edgeLen, y0, edgeLen, t },
                { x1 - t, y0, t, edgeLen },
                { x0, y1 - t, edgeLen, t },
                { x0, y1 - edgeLen, t, edgeLen },
                { x1 - edgeLen, y1 - t, edgeLen, t },
                { x1 - t, y1 - edgeLen, t, edgeLen },
            }
            for i = 1, 8 do
                local s = specs[i]
                gc[i].Position = UDim2.fromOffset(s[1], s[2])
                gc[i].Size = UDim2.fromOffset(s[3], s[4])
                gc[i].BackgroundColor3 = color
                gc[i].Visible = true
            end

            if labelText then
                rec.GuiLabel.Text = fullText
                rec.GuiLabel.TextColor3 = color
                rec.GuiLabel.Position = UDim2.fromOffset(centerScreen.X, y0 - 2)
                rec.GuiLabel.Visible = true
            else
                rec.GuiLabel.Visible = false
            end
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
        local roleAttr = player:GetAttribute("Role")

        local isShooter = (shooterSlot ~= nil)
            or (type(gunAttr) == "string" and gunAttr ~= "")
            or (heldGun ~= nil)
            or (roleAttr == "SHOOTER")

        local gunName = (type(gunAttr) == "string" and gunAttr ~= "" and gunAttr)
            or (heldGun and heldGun.Name)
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
        if interacting then return false end
        local char = LocalPlayer and LocalPlayer.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not root or not item then return false end

        local part = item:IsA("BasePart") and item or item:FindFirstChildWhichIsA("BasePart", true)
        if not part then return false end

        interacting = true
        local oldCFrame = root.CFrame
        root.CFrame = part.CFrame + Vector3.new(0, 3, 0)
        root.AssemblyLinearVelocity = Vector3.zero
        local prompt = item:FindFirstChildWhichIsA("ProximityPrompt", true)
        if prompt and typeof(fireproximityprompt) == "function" then
            task.delay(0.05, function()
                pcall(fireproximityprompt, prompt)
            end)
        end
        task.delay(0.18, function()
            if root and root.Parent then
                root.CFrame = oldCFrame
                root.AssemblyLinearVelocity = Vector3.zero
            end
            interacting = false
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

    function SpinAndHide:TeleportToShooter()
        local char = LocalPlayer and LocalPlayer.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not root then return false end
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer and p.Character then
                local isShooter = getPlayerRoleInfo(p)
                if isShooter then
                    local tRoot = p.Character:FindFirstChild("HumanoidRootPart") or p.Character.PrimaryPart
                    if tRoot then
                        root.CFrame = tRoot.CFrame * CFrame.new(0, 0, 4)
                        root.AssemblyLinearVelocity = Vector3.zero
                        return true
                    end
                end
            end
        end
        return false
    end

    function SpinAndHide:TeleportToSurvivor()
        local char = LocalPlayer and LocalPlayer.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not root then return false end
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer and p.Character and not p.Character:GetAttribute("InLobby") then
                local isShooter = getPlayerRoleInfo(p)
                local hum = p.Character:FindFirstChildOfClass("Humanoid")
                local tRoot = p.Character:FindFirstChild("HumanoidRootPart") or p.Character.PrimaryPart
                if not isShooter and hum and hum.Health > 0 and tRoot then
                    root.CFrame = tRoot.CFrame * CFrame.new(0, 0, 4)
                    root.AssemblyLinearVelocity = Vector3.zero
                    return true
                end
            end
        end
        return false
    end

    local function restoreBlindFrames()
        for frame, origVis in pairs(hiddenBlindFrames) do
            if frame and frame.Parent then
                pcall(function() frame.Visible = origVis end)
            end
        end
        table.clear(hiddenBlindFrames)
    end

    local function firePromptsInRange(container, maxRange, rootPos)
        if not container or typeof(fireproximityprompt) ~= "function" then return end
        for _, desc in ipairs(container:GetDescendants()) do
            if desc:IsA("ProximityPrompt") and desc.Enabled then
                local part = desc.Parent and (desc.Parent:IsA("BasePart") and desc.Parent or desc.Parent:FindFirstChildWhichIsA("BasePart", true))
                if part and (rootPos - part.Position).Magnitude <= maxRange then
                    pcall(fireproximityprompt, desc)
                end
            end
        end
    end

    local lastUpdate = 0
    local function onHeartbeat()
        if not running or Ryn._Unloaded then return end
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

        -- AntiBlind
        if Config.AntiBlind then
            local pGui = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
            if pGui then
                for _, gui in ipairs(pGui:GetChildren()) do
                    if gui:IsA("ScreenGui") then
                        local gName = string.lower(gui.Name)
                        if string.find(gName, "blind", 1, true) or string.find(gName, "eyes", 1, true) or string.find(gName, "blackout", 1, true) then
                            for _, child in ipairs(gui:GetDescendants()) do
                                if child:IsA("Frame") and child.Visible and child.AbsoluteSize.X >= 300 and child.AbsoluteSize.Y >= 300 then
                                    if hiddenBlindFrames[child] == nil then
                                        hiddenBlindFrames[child] = child.Visible
                                    end
                                    child.Visible = false
                                end
                            end
                        end
                    end
                end
            end
        elseif next(hiddenBlindFrames) ~= nil then
            restoreBlindFrames()
        end

        -- AutoDoors / AutoRevive / AutoMedkit
        local myChar = LocalPlayer and LocalPlayer.Character
        local myHum = myChar and myChar:FindFirstChildOfClass("Humanoid")
        local myRoot = myChar and (myChar:FindFirstChild("HumanoidRootPart") or myChar.PrimaryPart)
        if myRoot then
            local map = workspace:FindFirstChild("Map")
            if map then
                if Config.AutoDoors then
                    firePromptsInRange(map:FindFirstChild("Doors"), 14, myRoot.Position)
                end
                if Config.AutoRevive then
                    firePromptsInRange(map:FindFirstChild("ReviveSpots"), 16, myRoot.Position)
                end
                if Config.AutoMedkit and myHum and myHum.Health < (Config.AutoMedkitHP or 70) then
                    firePromptsInRange(map:FindFirstChild("Medkits"), 18, myRoot.Position)
                end
            end
        end
    end

    local function onRenderStepped()
        if not running or Ryn._Unloaded then return end
        if not (Config.ShooterESP or Config.SurvivorESP or Config.FloorGunESP or Config.MedkitAndReviveESP or Config.HidingESP) then
            if next(espObjects) ~= nil then
                clearAllEsp()
            end
            return
        end
        local cam = workspace.CurrentCamera
        if not cam then return end

        -- Player Role ESP (Shooters vs Survivors)
        local activeSet = {}
        local shooterPositions = {}
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer and p.Character then
                local isShooter, gunName = getPlayerRoleInfo(p)
                local sRoot = p.Character:FindFirstChild("HumanoidRootPart") or p.Character.PrimaryPart
                if isShooter and sRoot then
                    table.insert(shooterPositions, sRoot.Position)
                end
                if isShooter and Config.ShooterESP then
                    activeSet[p.Character] = true
                    ensureEsp(p.Character, Config.ShooterColor, "[SHOOTER] " .. gunName, cam)
                elseif not isShooter and Config.SurvivorESP and not p.Character:GetAttribute("InLobby") then
                    activeSet[p.Character] = true
                    ensureEsp(p.Character, Config.SurvivorColor, "[SURVIVOR]", cam)
                end
            end
        end

        -- Shooter Proximity Alert
        if Config.ShooterAlertEnabled and #shooterPositions > 0 then
            local myChar = LocalPlayer and LocalPlayer.Character
            local myRoot = myChar and (myChar:FindFirstChild("HumanoidRootPart") or myChar.PrimaryPart)
            if myRoot then
                local minDist = math.huge
                for _, sp in ipairs(shooterPositions) do
                    local d = (myRoot.Position - sp).Magnitude
                    if d < minDist then minDist = d end
                end
                if minDist <= (Config.ShooterAlertDist or 35) and (os.clock() - lastShooterAlert) >= 3 then
                    lastShooterAlert = os.clock()
                    if Ryn.Notify then
                        Ryn:Notify({
                            Title = "Shooter Nearby!",
                            Content = string.format("Shooter %.0f studs away!", minDist),
                            Type = "Danger",
                            Duration = 2,
                        })
                    end
                end
            end
        end

        local function getSafetyInfo(inst, defaultColor, defaultTag)
            if #shooterPositions == 0 then
                return defaultColor, defaultTag
            end
            local pos = inst:IsA("BasePart") and inst.Position or (inst:IsA("Model") and inst:GetPivot().Position)
            if not pos then return defaultColor, defaultTag end
            local minD = math.huge
            for _, sp in ipairs(shooterPositions) do
                local d = (pos - sp).Magnitude
                if d < minD then minD = d end
            end
            if minD < 30 then
                return Color3.fromRGB(255, 78, 96), (defaultTag and (defaultTag .. " [DANGER]") or "[HIDE: DANGER]")
            elseif minD < 55 then
                return Color3.fromRGB(255, 205, 85), (defaultTag and (defaultTag .. " [MED]") or "[HIDE: MED]")
            end
            return Color3.fromRGB(92, 230, 145), (defaultTag and (defaultTag .. " [SAFE]") or "[HIDE: SAFE]")
        end

        -- FloorGuns ESP
        if Config.FloorGunESP then
            local fg = workspace:FindFirstChild("FloorGuns")
            if fg then
                for _, item in ipairs(fg:GetChildren()) do
                    activeSet[item] = true
                    ensureEsp(item, Config.FloorGunColor, "[GUN] " .. item.Name, cam)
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
                        ensureEsp(item, Config.MedkitColor, "[MEDKIT]", cam)
                    end
                end
                local revives = map:FindFirstChild("ReviveSpots")
                if revives then
                    for _, item in ipairs(revives:GetChildren()) do
                        local prompt = item:FindFirstChildWhichIsA("ProximityPrompt", true)
                        if prompt and prompt.Enabled then
                            activeSet[item] = true
                            local rCol, rTag = getSafetyInfo(item, Config.ReviveColor, "[REVIVE]")
                            ensureEsp(item, rCol, rTag, cam)
                        end
                    end
                end
            end

            if Config.HidingESP then
                local hiding = map:FindFirstChild("Hiding")
                if hiding then
                    for _, item in ipairs(hiding:GetChildren()) do
                        activeSet[item] = true
                        local hCol, hTag = getSafetyInfo(item, Config.HidingColor, nil)
                        ensureEsp(item, hCol, hTag, cam)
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
            self:Apply(key)
        end
        return self
    end

    function SpinAndHide:Apply(changedKey)
        if changedKey == nil or changedKey == "InstantInteract" then
            applyAllPrompts()
        end
        if changedKey == nil or changedKey == "NoGunRecoil" or changedKey == "NoGunSpread" then
            applyGunFeel()
        end
        if changedKey == nil or changedKey == "InfiniteStamina" or changedKey == "NoStaminaDebuffs" or changedKey == "SprintSpeedBoost" or changedKey == "SprintSpeed" then
            applySprintAndStamina()
        end
        if changedKey == nil or changedKey == "AntiLightsOut" then
            applyLighting()
        end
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
        Config.AutoDoors = false
        Config.AutoRevive = false
        Config.AutoMedkit = false
        Config.AntiBlind = false

        clearAllEsp()
        restoreBlindFrames()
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
        if running then return self end
        running = true
        trackLocal(RunService.Heartbeat:Connect(onHeartbeat))
        trackLocal(RunService.RenderStepped:Connect(onRenderStepped))
        trackLocal(workspace.DescendantAdded:Connect(function(desc)
            if running and Config.InstantInteract and desc:IsA("ProximityPrompt") then
                applyPrompt(desc)
            end
        end))
        return self
    end

    function SpinAndHide:Stop()
        running = false
        for _, conn in ipairs(connections) do
            pcall(function() conn:Disconnect() end)
        end
        table.clear(connections)
        clearAllEsp()
        return self
    end

    function SpinAndHide:Destroy()
        self:Stop()
        self:RestoreAll()
        if EspFolder and EspFolder.Parent then
            EspFolder:Destroy()
        end
    end

    local prevUnload = Ryn.Unload
    function Ryn:Unload(...)
        SpinAndHide:Destroy()
        if type(prevUnload) == "function" then
            return prevUnload(self, ...)
        end
    end

    Ryn.SpinAndHide = SpinAndHide
    SpinAndHide:Start()
    return SpinAndHide
end
