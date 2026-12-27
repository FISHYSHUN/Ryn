--[[
    Ryn UI Library - Visuals Feature Module (Ryn.Visuals)
    10 client-side visual features:
      1. 2D Box ESP (Drawing with ScreenGui fallback)
      2. Name + Distance Tags
      3. Health Bar ESP
      4. Tracers (Bottom / Center / Mouse)
      5. Player Look-Direction Raycast Line
      6. Skeleton / Bone ESP (R15 & R6)
      7. Chams (Highlight)
      8. Out-of-FOV Arrows
      9. World Ambience (Brightness / ClockTime / NoFog)
     10. Fullbright + Camera FOV
]]

return function(Ryn)
    local Services = Ryn._Services
    local Players = Services.Players
    local RunService = Services.RunService
    local TweenService = Services.TweenService
    local UserInputService = Services.UserInputService
    local LocalPlayer = Services.LocalPlayer
    local Lighting = Services.getService("Lighting")
    local track = Ryn._Internal.track
    local PIXEL_FONT = Ryn._Internal.PIXEL_FONT
    local RootGui = Ryn._Internal.RootGui

    local HAS_DRAWING = typeof(Drawing) == "table" and typeof(Drawing.new) == "function"
    if not HAS_DRAWING and typeof(Drawing) == "function" then
        HAS_DRAWING = true
    end

    local Visuals = {}
    local connections = {}

    local function trackLocal(conn)
        if conn then
            table.insert(connections, conn)
            track(conn)
        end
        return conn
    end

    local State = {
        Enabled = true,
        TeamCheck = false,
        MaxDistance = 2000,

        -- 1. 2D Box ESP
        BoxEnabled = false,
        BoxStyle = "Corner", -- "Corner" | "Full"
        BoxColor = Color3.fromRGB(116, 179, 255),
        BoxFilled = false,
        BoxFillTransparency = 0.8,
        BoxThickness = 1,

        -- Visible Check Tint
        VisibleCheck = false,
        VisibleColor = Color3.fromRGB(90, 255, 140),
        HiddenColor = Color3.fromRGB(255, 95, 95),

        -- 2. Name + Distance + Weapon Tags
        NameEnabled = false,
        DistanceEnabled = false,
        WeaponEnabled = false,
        ShowDisplayName = false,
        TextColor = Color3.fromRGB(240, 240, 245),
        TextSize = 13,

        -- 3. Health Bar ESP
        HealthBarEnabled = false,
        HealthBarWidth = 3,

        -- 4. Tracers
        TracerEnabled = false,
        TracerOrigin = "Bottom", -- "Bottom" | "Center" | "Mouse"
        TracerColor = Color3.fromRGB(116, 179, 255),
        TracerThickness = 1,

        -- 5. Look-Direction Raycast Line
        LookRayEnabled = false,
        LookRayLength = 14,
        LookRayColor = Color3.fromRGB(255, 200, 90),
        LookRayThickness = 1.5,

        -- 6. Skeleton / Bone ESP
        SkeletonEnabled = false,
        SkeletonColor = Color3.fromRGB(255, 255, 255),
        SkeletonThickness = 1,

        -- 7. Chams (Highlight)
        ChamsEnabled = false,
        ChamsFillColor = Color3.fromRGB(116, 179, 255),
        ChamsOutlineColor = Color3.fromRGB(255, 255, 255),
        ChamsFillTransparency = 0.55,
        ChamsOutlineTransparency = 0,
        ChamsDepthMode = "AlwaysOnTop", -- "AlwaysOnTop" | "Occluded"

        -- 8. Out-of-FOV Arrows
        OOFArrowsEnabled = false,
        OOFArrowColor = Color3.fromRGB(255, 110, 110),
        OOFArrowRadius = 180,
        OOFArrowSize = 12,

        -- 9. World Ambience
        AmbienceEnabled = false,
        Brightness = 2,
        ClockTime = 14,
        AmbientColor = Color3.fromRGB(128, 128, 128),
        OutdoorAmbientColor = Color3.fromRGB(128, 128, 128),
        NoFog = false,

        -- 10. Fullbright + Camera FOV
        FullbrightEnabled = false,
        FOVEnabled = false,
        CameraFOV = 70,

        -- 11. Crosshair Overlay
        CrosshairEnabled = false,
        CrosshairSize = 7,
        CrosshairGap = 4,
        CrosshairColor = Color3.fromRGB(242, 245, 255),

        -- 12. No-Clip Camera & Zoom Unlocker
        CameraNoClipEnabled = false,
        UnlockZoomEnabled = false,

        -- 13. Local PointLight Aura
        LocalLightEnabled = false,
        LocalLightRange = 36,

        -- 14. Fog Override, Speed Tag & Head Dot
        FogOverrideEnabled = false,
        FogEnd = 250,
        FogColor = Color3.fromRGB(160, 175, 200),
        SpeedTagEnabled = false,
        HeadDotEnabled = false,
        HeadDotColor = Color3.fromRGB(255, 95, 115),
        HeadDotRadius = 3,

        -- 15. Minecraft-Style Damage Indicator
        DamageIndicatorEnabled = false,
        DamageIndicatorSelf = true,
        DamageIndicatorOthers = true,

        -- 16. 2D Radar Overlay
        RadarEnabled = false,
        RadarSize = 140,
        RadarRange = 150,

        -- 17. Footstep Tracker
        FootstepEnabled = false,
        FootstepEnemies = false,
        FootstepColor = Color3.fromRGB(116, 179, 255),
        FootstepLifetime = 2.0,

        -- 18. Dropped Tool / Item ESP
        ItemESPEnabled = false,
        ItemESPRange = 300,
        ItemESPColor = Color3.fromRGB(255, 215, 90),

        -- 19. Backtrack Hitbox Ghost
        BacktrackEnabled = false,
        BacktrackMs = 250,
        BacktrackColor = Color3.fromRGB(160, 120, 255),
    }

    Visuals.State = State

    -- Fallback ScreenGui container inside RootGui
    local EspFolder = Instance.new("Folder")
    EspFolder.Name = "RynVisualsESP"
    -- 15. Minecraft-Style Damage Indicator (White-to-Red Blink + Bounce-Out Rotate + Fade)
    local dmgTrackers = {} -- [Player] = { conns = {}, lastHealth = number }
    local activeDmgGuis = {} -- [Instance] = true

    local function spawnDamagePopup(char, dmgAmount)
        if Ryn._Unloaded or not char or not char.Parent then return end
        local anchorPart = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart
        if not anchorPart then return end

        -- White blink -> Red highlight on damaged character
        local hl = Instance.new("Highlight")
        hl.Name = "RynDamageFlash"
        hl.Adornee = char
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.FillColor = Color3.fromRGB(255, 255, 255)
        hl.OutlineColor = Color3.fromRGB(255, 255, 255)
        hl.FillTransparency = 0.2
        hl.OutlineTransparency = 0
        hl.Parent = EspFolder
        activeDmgGuis[hl] = true

        task.delay(0.07, function()
            if hl and hl.Parent then
                TweenService:Create(hl, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                    FillColor = Color3.fromRGB(255, 45, 55),
                    OutlineColor = Color3.fromRGB(255, 45, 55),
                    FillTransparency = 1,
                    OutlineTransparency = 1,
                }):Play()
            end
        end)
        task.delay(0.34, function()
            activeDmgGuis[hl] = nil
            if hl and hl.Parent then
                pcall(function() hl:Destroy() end)
            end
        end)

        -- Floating Minecraft-styled damage text (white outline + red text, white blink -> red, bounce + rotate L/R + fade)
        local bb = Instance.new("BillboardGui")
        bb.Name = "RynDamageText"
        bb.Adornee = anchorPart
        bb.AlwaysOnTop = true
        bb.Size = UDim2.fromOffset(100, 42)
        bb.StudsOffset = Vector3.new(0, 1.4, 0)
        bb.Parent = EspFolder
        activeDmgGuis[bb] = true

        local dir = (math.random() < 0.5) and -1 or 1
        local rotAngle = dir * math.random(12, 24)
        local formatted = (dmgAmount >= 1) and string.format("-%d", math.floor(dmgAmount + 0.5)) or string.format("-%.1f", dmgAmount)

        local lbl = Instance.new("TextLabel")
        lbl.BackgroundTransparency = 1
        lbl.Size = UDim2.fromScale(1, 1)
        lbl.Font = PIXEL_FONT or Enum.Font.Arcade
        lbl.Text = formatted
        lbl.TextSize = 10
        lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
        lbl.TextStrokeColor3 = Color3.fromRGB(255, 255, 255)
        lbl.TextStrokeTransparency = 0
        lbl.Rotation = 0
        lbl.Parent = bb

        -- Bounce out + rotate left/right
        TweenService:Create(bb, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
            StudsOffset = Vector3.new(dir * 1.45, 3.6, 0),
        }):Play()
        TweenService:Create(lbl, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
            TextSize = 22,
            Rotation = rotAngle,
        }):Play()

        -- White blink -> Red text
        task.delay(0.07, function()
            if lbl and lbl.Parent then
                TweenService:Create(lbl, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                    TextColor3 = Color3.fromRGB(255, 48, 58),
                }):Play()
            end
        end)

        -- Drop slightly & fade out with transparency
        task.delay(0.38, function()
            if bb and bb.Parent and lbl and lbl.Parent then
                TweenService:Create(bb, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
                    StudsOffset = Vector3.new(dir * 1.75, 2.5, 0),
                }):Play()
                TweenService:Create(lbl, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
                    TextTransparency = 1,
                    TextStrokeTransparency = 1,
                }):Play()
            end
        end)

        task.delay(0.75, function()
            activeDmgGuis[bb] = nil
            if bb and bb.Parent then
                pcall(function() bb:Destroy() end)
            end
        end)
    end

    local function cleanupDamageTracker(plr)
        local t = dmgTrackers[plr]
        if not t then return end
        for _, c in ipairs(t.conns) do
            pcall(function() c:Disconnect() end)
        end
        dmgTrackers[plr] = nil
    end

    local function hookDamageTracker(plr)
        cleanupDamageTracker(plr)
        local t = { conns = {}, lastHealth = nil }
        dmgTrackers[plr] = t

        local function bindChar(char)
            if not char then return end
            local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 5)
            if not hum or not dmgTrackers[plr] then return end
            t.lastHealth = hum.Health
            table.insert(t.conns, trackLocal(hum.HealthChanged:Connect(function(newHp)
                if Ryn._Unloaded or not State.DamageIndicatorEnabled then
                    t.lastHealth = newHp
                    return
                end
                local isSelf = (plr == LocalPlayer)
                if (isSelf and not State.DamageIndicatorSelf) or (not isSelf and not State.DamageIndicatorOthers) then
                    t.lastHealth = newHp
                    return
                end
                local prev = t.lastHealth or newHp
                t.lastHealth = newHp
                local delta = prev - newHp
                if delta > 0.1 then
                    spawnDamagePopup(char, delta)
                end
            end)))
        end

        if plr.Character then
            task.spawn(bindChar, plr.Character)
        end
        table.insert(t.conns, trackLocal(plr.CharacterAdded:Connect(function(c)
            bindChar(c)
        end)))
    end

    for _, p in ipairs(Players:GetPlayers()) do
        hookDamageTracker(p)
    end
    trackLocal(Players.PlayerAdded:Connect(hookDamageTracker))
    trackLocal(Players.PlayerRemoving:Connect(cleanupDamageTracker))

    if Ryn._Internal.onUnload then
        Ryn._Internal.onUnload(function()
            Visuals:Destroy()
        end)
    end
    if RootGui then
        EspFolder.Parent = RootGui
    end

    -- Saved original Lighting & Camera values
    local origLighting = {
        Brightness = Lighting.Brightness,
        ClockTime = Lighting.ClockTime,
        Ambient = Lighting.Ambient,
        OutdoorAmbient = Lighting.OutdoorAmbient,
        FogEnd = Lighting.FogEnd,
        FogStart = Lighting.FogStart,
        FogColor = Lighting.FogColor,
        GlobalShadows = Lighting.GlobalShadows,
    }
    local lightingModified = false
    local origFOV = workspace.CurrentCamera and workspace.CurrentCamera.FieldOfView or 70
    local fovModified = false

    local R15_BONES = {
        { "Head", "UpperTorso" },
        { "UpperTorso", "LowerTorso" },
        { "UpperTorso", "LeftUpperArm" },
        { "LeftUpperArm", "LeftLowerArm" },
        { "LeftLowerArm", "LeftHand" },
        { "UpperTorso", "RightUpperArm" },
        { "RightUpperArm", "RightLowerArm" },
        { "RightLowerArm", "RightHand" },
        { "LowerTorso", "LeftUpperLeg" },
        { "LeftUpperLeg", "LeftLowerLeg" },
        { "LeftLowerLeg", "LeftFoot" },
        { "LowerTorso", "RightUpperLeg" },
        { "RightUpperLeg", "RightLowerLeg" },
        { "RightLowerLeg", "RightFoot" },
    }

    local R6_BONES = {
        { "Head", "Torso" },
        { "Torso", "Left Arm" },
        { "Torso", "Right Arm" },
        { "Torso", "Left Leg" },
        { "Torso", "Right Leg" },
    }

    -- Drawing / Gui primitive wrappers
    local function newDrawing(kind, props)
        if HAS_DRAWING then
            local ok, obj = pcall(Drawing.new, kind)
            if ok and obj then
                if Ryn._Internal.trackDrawing then Ryn._Internal.trackDrawing(obj) end
                if props then
                    for k, v in pairs(props) do
                        pcall(function() obj[k] = v end)
                    end
                end
                return obj
            end
        end
        return nil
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

    local function setLineGui(frame, p1, p2, color, thickness, visible)
        if not visible then
            frame.Visible = false
            return
        end
        local dx = p2.X - p1.X
        local dy = p2.Y - p1.Y
        local len = math.sqrt(dx * dx + dy * dy)
        if len < 1 then
            frame.Visible = false
            return
        end
        local cx = (p1.X + p2.X) * 0.5
        local cy = (p1.Y + p2.Y) * 0.5
        frame.Position = UDim2.fromOffset(cx, cy)
        frame.Size = UDim2.fromOffset(len, thickness or 1)
        frame.Rotation = math.deg(math.atan2(dy, dx))
        frame.BackgroundColor3 = color
        frame.Visible = true
    end

    local function makeGuiLine(name)
        local f = Instance.new("Frame")
        f.Name = name or "Line"
        f.AnchorPoint = Vector2.new(0.5, 0.5)
        f.BorderSizePixel = 0
        f.Visible = false
        f.Parent = EspFolder
        return f
    end

    -- Per-player ESP entry
    local PlayerEntries = {}

    local function createEntry(player)
        if player == LocalPlayer or PlayerEntries[player] then
            return
        end

        local entry = {
            Player = player,
            UsingDrawing = HAS_DRAWING,
            Bones = {},
            Corners = {},
        }

        if HAS_DRAWING then
            entry.Box = newDrawing("Square", { Visible = false, Filled = false, Thickness = 1 })
            entry.BoxFill = newDrawing("Square", { Visible = false, Filled = true })
            for i = 1, 8 do
                entry.Corners[i] = newDrawing("Line", { Visible = false, Thickness = 1.5 })
            end
            entry.Name = newDrawing("Text", { Visible = false, Center = true, Outline = true, Size = 13 })
            entry.HealthBg = newDrawing("Square", { Visible = false, Filled = true, Color = Color3.new(0, 0, 0) })
            entry.HealthBar = newDrawing("Square", { Visible = false, Filled = true })
            entry.Tracer = newDrawing("Line", { Visible = false, Thickness = 1 })
            entry.LookRay = newDrawing("Line", { Visible = false, Thickness = 1.5 })
            entry.OOFArrow = newDrawing("Triangle", { Visible = false, Filled = true })
            for i = 1, #R15_BONES do
                entry.Bones[i] = newDrawing("Line", { Visible = false, Thickness = 1 })
            end
        else
            -- ScreenGui fallback
            local box = Instance.new("Frame")
            box.Name = player.Name .. "_Box"
            box.BackgroundTransparency = 1
            box.BorderSizePixel = 0
            box.Visible = false
            box.Parent = EspFolder
            local stroke = Instance.new("UIStroke")
            stroke.Thickness = 1
            stroke.Parent = box
            entry.GuiBox = box
            entry.GuiBoxStroke = stroke
            for i = 1, 8 do
                entry.Corners[i] = makeGuiLine(player.Name .. "_Corner" .. i)
            end

            local lbl = Instance.new("TextLabel")
            lbl.Name = player.Name .. "_Tag"
            lbl.BackgroundTransparency = 1
            lbl.Font = Enum.Font.Code
            lbl.TextSize = 13
            lbl.TextStrokeTransparency = 0.25
            lbl.Size = UDim2.fromOffset(200, 18)
            lbl.AnchorPoint = Vector2.new(0.5, 1)
            lbl.Visible = false
            lbl.Parent = EspFolder
            entry.GuiTag = lbl

            local hBg = Instance.new("Frame")
            hBg.Name = player.Name .. "_HBg"
            hBg.BackgroundColor3 = Color3.new(0, 0, 0)
            hBg.BorderSizePixel = 0
            hBg.Visible = false
            hBg.Parent = EspFolder
            entry.GuiHealthBg = hBg

            local hBar = Instance.new("Frame")
            hBar.Name = player.Name .. "_HBar"
            hBar.BorderSizePixel = 0
            hBar.Visible = false
            hBar.Parent = EspFolder
            entry.GuiHealthBar = hBar

            entry.GuiTracer = makeGuiLine(player.Name .. "_Tracer")
            entry.GuiLookRay = makeGuiLine(player.Name .. "_LookRay")

            local arrow = Instance.new("TextLabel")
            arrow.Name = player.Name .. "_OOF"
            arrow.BackgroundTransparency = 1
            arrow.Font = Enum.Font.Code
            arrow.Text = ">"
            arrow.TextSize = 16
            arrow.AnchorPoint = Vector2.new(0.5, 0.5)
            arrow.Size = UDim2.fromOffset(20, 20)
            arrow.Visible = false
            arrow.Parent = EspFolder
            entry.GuiOOF = arrow

            for i = 1, #R15_BONES do
                entry.Bones[i] = makeGuiLine(player.Name .. "_Bone" .. i)
            end
        end

        local hl = Instance.new("Highlight")
        hl.Name = "RynChams_" .. player.Name
        hl.Enabled = false
        hl.Parent = EspFolder
        entry.Highlight = hl

        PlayerEntries[player] = entry
    end

    local function hideEntry(entry)
        if entry.HeadDotGui then entry.HeadDotGui.Visible = false end
        if entry.UsingDrawing then
            if entry.Box then entry.Box.Visible = false end
            if entry.BoxFill then entry.BoxFill.Visible = false end
            if entry.Name then entry.Name.Visible = false end
            if entry.HealthBg then entry.HealthBg.Visible = false end
            if entry.HealthBar then entry.HealthBar.Visible = false end
            if entry.Tracer then entry.Tracer.Visible = false end
            if entry.LookRay then entry.LookRay.Visible = false end
            if entry.OOFArrow then entry.OOFArrow.Visible = false end
            for _, b in ipairs(entry.Bones) do
                if b then b.Visible = false end
            end
            for _, c in ipairs(entry.Corners) do
                if c then c.Visible = false end
            end
        else
            if entry.GuiBox then entry.GuiBox.Visible = false end
            if entry.GuiTag then entry.GuiTag.Visible = false end
            if entry.GuiHealthBg then entry.GuiHealthBg.Visible = false end
            if entry.GuiHealthBar then entry.GuiHealthBar.Visible = false end
            if entry.GuiTracer then entry.GuiTracer.Visible = false end
            if entry.GuiLookRay then entry.GuiLookRay.Visible = false end
            if entry.GuiOOF then entry.GuiOOF.Visible = false end
            for _, b in ipairs(entry.Bones) do
                if b then b.Visible = false end
            end
            for _, c in ipairs(entry.Corners) do
                if c then c.Visible = false end
            end
        end
        if entry.Highlight then
            entry.Highlight.Enabled = false
            entry.Highlight.Adornee = nil
        end
    end

    local function destroyEntry(player)
        local entry = PlayerEntries[player]
        if not entry then return end
        PlayerEntries[player] = nil
        if entry.UsingDrawing then
            safeRemoveDrawing(entry.Box)
            safeRemoveDrawing(entry.BoxFill)
            safeRemoveDrawing(entry.Name)
            safeRemoveDrawing(entry.HealthBg)
            safeRemoveDrawing(entry.HealthBar)
            safeRemoveDrawing(entry.Tracer)
            safeRemoveDrawing(entry.LookRay)
            safeRemoveDrawing(entry.OOFArrow)
            for _, b in ipairs(entry.Bones) do
                safeRemoveDrawing(b)
            end
            for _, c in ipairs(entry.Corners) do
                safeRemoveDrawing(c)
            end
        else
            if entry.GuiBox then entry.GuiBox:Destroy() end
            if entry.GuiTag then entry.GuiTag:Destroy() end
            if entry.GuiHealthBg then entry.GuiHealthBg:Destroy() end
            if entry.GuiHealthBar then entry.GuiHealthBar:Destroy() end
            if entry.GuiTracer then entry.GuiTracer:Destroy() end
            if entry.GuiLookRay then entry.GuiLookRay:Destroy() end
            if entry.GuiOOF then entry.GuiOOF:Destroy() end
            for _, b in ipairs(entry.Bones) do
                if b then b:Destroy() end
            end
            for _, c in ipairs(entry.Corners) do
                if c then c:Destroy() end
            end
        end
        if entry.Highlight then
            entry.Highlight:Destroy()
        end
        if entry.HeadDotGui then
            entry.HeadDotGui:Destroy()
            entry.HeadDotGui = nil
        end
    end

    for _, p in ipairs(Players:GetPlayers()) do
        createEntry(p)
    end
    trackLocal(Players.PlayerAdded:Connect(createEntry))
    trackLocal(Players.PlayerRemoving:Connect(destroyEntry))

    local function isTeammate(player)
        if not State.TeamCheck or not LocalPlayer then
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

    local visRayParams = RaycastParams.new()
    visRayParams.FilterType = Enum.RaycastFilterType.Exclude

    local function isCharacterVisible(cam, char, targetPart)
        local ignore = { cam }
        if LocalPlayer and LocalPlayer.Character then
            table.insert(ignore, LocalPlayer.Character)
        end
        local vm = workspace:FindFirstChild("ViewModels")
        if vm then
            table.insert(ignore, vm)
        end
        visRayParams.FilterDescendantsInstances = ignore
        local origin = cam.CFrame.Position
        local dir = targetPart.Position - origin
        local hit = workspace:Raycast(origin, dir, visRayParams)
        if not hit then
            return true
        end
        return hit.Instance:IsDescendantOf(char)
    end

    local function getEquippedWeaponName(char)
        local tool = char:FindFirstChildOfClass("Tool")
        if tool then
            return tool.Name
        end
        return nil
    end

    local function restoreLighting()
        if not lightingModified then return end
        pcall(function()
            Lighting.Brightness = origLighting.Brightness
            Lighting.ClockTime = origLighting.ClockTime
            Lighting.Ambient = origLighting.Ambient
            Lighting.OutdoorAmbient = origLighting.OutdoorAmbient
            Lighting.FogEnd = origLighting.FogEnd
            Lighting.FogStart = origLighting.FogStart
            if origLighting.FogColor then
                Lighting.FogColor = origLighting.FogColor
            end
            Lighting.GlobalShadows = origLighting.GlobalShadows
        end)
        lightingModified = false
    end

    local function restoreFOV()
        if not fovModified then return end
        local cam = workspace.CurrentCamera
        if cam then
            pcall(function()
                cam.FieldOfView = origFOV
            end)
        end
        fovModified = false
    end

    local function applyWorldAndCamera()
        if State.FullbrightEnabled then
            lightingModified = true
            Lighting.Brightness = 2
            Lighting.ClockTime = 14
            Lighting.Ambient = Color3.new(1, 1, 1)
            Lighting.OutdoorAmbient = Color3.new(1, 1, 1)
            Lighting.GlobalShadows = false
            Lighting.FogEnd = 1e6
        elseif State.AmbienceEnabled then
            lightingModified = true
            Lighting.Brightness = State.Brightness
            Lighting.ClockTime = State.ClockTime
            Lighting.Ambient = State.AmbientColor
            Lighting.OutdoorAmbient = State.OutdoorAmbientColor
            if State.NoFog then
                Lighting.FogEnd = 1e6
                Lighting.FogStart = 1e6
            elseif State.FogOverrideEnabled then
                Lighting.FogStart = 0
                Lighting.FogEnd = State.FogEnd or 250
                Lighting.FogColor = State.FogColor or Color3.fromRGB(160, 175, 200)
            end
        elseif State.FogOverrideEnabled then
            lightingModified = true
            Lighting.FogStart = 0
            Lighting.FogEnd = State.FogEnd or 250
            Lighting.FogColor = State.FogColor or Color3.fromRGB(160, 175, 200)
        elseif lightingModified then
            restoreLighting()
        end

        local cam = workspace.CurrentCamera
        if cam then
            if State.FOVEnabled then
                if not fovModified then
                    origFOV = cam.FieldOfView
                    fovModified = true
                end
                cam.FieldOfView = State.CameraFOV
            elseif fovModified then
                restoreFOV()
            end
        end
    end

    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude

    local function updatePlayerESP(entry, cam, viewport)
        local player = entry.Player
        local char = player.Character
        if not State.Enabled or not char or isTeammate(player) then
            hideEntry(entry)
            return
        end

        local hum = char:FindFirstChildOfClass("Humanoid")
        local root = char:FindFirstChild("HumanoidRootPart")
            or char:FindFirstChild("UpperTorso")
            or char:FindFirstChild("Torso")
            or char.PrimaryPart
            or char:FindFirstChildWhichIsA("BasePart")
        local head = char:FindFirstChild("Head")
        if not root or (hum and hum.Health <= 0) then
            hideEntry(entry)
            return
        end

        local dist = (cam.CFrame.Position - root.Position).Magnitude
        if dist > State.MaxDistance then
            hideEntry(entry)
            return
        end

        local isVis = true
        if State.VisibleCheck then
            isVis = isCharacterVisible(cam, char, head or root)
        end
        local activeBoxColor = State.VisibleCheck and (isVis and State.VisibleColor or State.HiddenColor) or State.BoxColor

        -- 7. Chams (Highlight)
        if entry.Highlight then
            if State.ChamsEnabled then
                entry.Highlight.Adornee = char
                entry.Highlight.FillColor = State.VisibleCheck and activeBoxColor or State.ChamsFillColor
                entry.Highlight.OutlineColor = State.ChamsOutlineColor
                entry.Highlight.FillTransparency = State.ChamsFillTransparency
                entry.Highlight.OutlineTransparency = State.ChamsOutlineTransparency
                entry.Highlight.DepthMode = State.ChamsDepthMode == "Occluded"
                    and Enum.HighlightDepthMode.Occluded
                    or Enum.HighlightDepthMode.AlwaysOnTop
                entry.Highlight.Enabled = true
            else
                entry.Highlight.Enabled = false
                entry.Highlight.Adornee = nil
            end
        end

        local rootScreen, onScreen = cam:WorldToViewportPoint(root.Position)
        local isBehind = rootScreen.Z <= 0
        local inViewport = onScreen and rootScreen.X >= 0 and rootScreen.X <= viewport.X and rootScreen.Y >= 0 and rootScreen.Y <= viewport.Y

        -- 8. Out-of-FOV Arrows
        if State.OOFArrowsEnabled and (isBehind or not inViewport) then
            local camCF = cam.CFrame
            local rel = camCF:PointToObjectSpace(root.Position)
            local angle = math.atan2(rel.Y, rel.X)
            if isBehind then
                angle = math.atan2(-rel.Y, -rel.X)
            end
            local dir = Vector2.new(math.cos(angle), -math.sin(angle))
            local center = Vector2.new(viewport.X * 0.5, viewport.Y * 0.5)
            local tip = center + dir * State.OOFArrowRadius
            local perp = Vector2.new(-dir.Y, dir.X)
            local sz = State.OOFArrowSize

            if entry.UsingDrawing and entry.OOFArrow then
                entry.OOFArrow.PointA = tip
                entry.OOFArrow.PointB = tip - dir * sz + perp * (sz * 0.6)
                entry.OOFArrow.PointC = tip - dir * sz - perp * (sz * 0.6)
                entry.OOFArrow.Color = State.OOFArrowColor
                entry.OOFArrow.Visible = true
            elseif entry.GuiOOF then
                entry.GuiOOF.Position = UDim2.fromOffset(tip.X, tip.Y)
                entry.GuiOOF.Rotation = math.deg(math.atan2(dir.Y, dir.X))
                entry.GuiOOF.TextColor3 = State.OOFArrowColor
                entry.GuiOOF.Visible = true
            end
        else
            if entry.OOFArrow then entry.OOFArrow.Visible = false end
            if entry.GuiOOF then entry.GuiOOF.Visible = false end
        end

        if isBehind then
            -- Hide 2D screen projections when behind camera
            if entry.Box then entry.Box.Visible = false end
            if entry.BoxFill then entry.BoxFill.Visible = false end
            if entry.Name then entry.Name.Visible = false end
            if entry.HealthBg then entry.HealthBg.Visible = false end
            if entry.HealthBar then entry.HealthBar.Visible = false end
            if entry.Tracer then entry.Tracer.Visible = false end
            if entry.LookRay then entry.LookRay.Visible = false end
            if entry.GuiBox then entry.GuiBox.Visible = false end
            if entry.GuiTag then entry.GuiTag.Visible = false end
            if entry.GuiHealthBg then entry.GuiHealthBg.Visible = false end
            if entry.GuiHealthBar then entry.GuiHealthBar.Visible = false end
            if entry.GuiTracer then entry.GuiTracer.Visible = false end
            if entry.GuiLookRay then entry.GuiLookRay.Visible = false end
            for _, b in ipairs(entry.Bones) do
                if b then b.Visible = false end
            end
            for _, c in ipairs(entry.Corners) do
                if c then c.Visible = false end
            end
            return
        end

        -- Compute 2D bounding box from head top & feet bottom
        local topWorld = (head and head.Position or root.Position) + Vector3.new(0, 1.1, 0)
        local botWorld = root.Position - Vector3.new(0, 3.0, 0)
        local topPos = cam:WorldToViewportPoint(topWorld)
        local botPos = cam:WorldToViewportPoint(botWorld)
        local boxH = math.max(12, math.abs(botPos.Y - topPos.Y))
        local boxW = boxH * 0.58
        local boxX = rootScreen.X - boxW * 0.5
        local boxY = topPos.Y

        -- 1. 2D Box ESP (Full or Corner brackets)
        local useCorner = State.BoxEnabled and State.BoxStyle == "Corner"
        local cornerSegs = nil
        if useCorner then
            local cornerLen = math.max(4, math.min(boxW, boxH) * 0.28)
            cornerSegs = {
                { Vector2.new(boxX, boxY), Vector2.new(boxX + cornerLen, boxY) },
                { Vector2.new(boxX, boxY), Vector2.new(boxX, boxY + cornerLen) },
                { Vector2.new(boxX + boxW, boxY), Vector2.new(boxX + boxW - cornerLen, boxY) },
                { Vector2.new(boxX + boxW, boxY), Vector2.new(boxX + boxW, boxY + cornerLen) },
                { Vector2.new(boxX, boxY + boxH), Vector2.new(boxX + cornerLen, boxY + boxH) },
                { Vector2.new(boxX, boxY + boxH), Vector2.new(boxX, boxY + boxH - cornerLen) },
                { Vector2.new(boxX + boxW, boxY + boxH), Vector2.new(boxX + boxW - cornerLen, boxY + boxH) },
                { Vector2.new(boxX + boxW, boxY + boxH), Vector2.new(boxX + boxW, boxY + boxH - cornerLen) },
            }
        end

        if entry.UsingDrawing then
            if State.BoxEnabled then
                if useCorner then
                    entry.Box.Visible = false
                    for i = 1, 8 do
                        local ln = entry.Corners[i]
                        ln.From = cornerSegs[i][1]
                        ln.To = cornerSegs[i][2]
                        ln.Color = activeBoxColor
                        ln.Thickness = State.BoxThickness
                        ln.Visible = true
                    end
                else
                    for i = 1, 8 do
                        entry.Corners[i].Visible = false
                    end
                    entry.Box.Position = Vector2.new(boxX, boxY)
                    entry.Box.Size = Vector2.new(boxW, boxH)
                    entry.Box.Color = activeBoxColor
                    entry.Box.Thickness = State.BoxThickness
                    entry.Box.Visible = true
                end

                if State.BoxFilled then
                    entry.BoxFill.Position = Vector2.new(boxX, boxY)
                    entry.BoxFill.Size = Vector2.new(boxW, boxH)
                    entry.BoxFill.Color = activeBoxColor
                    entry.BoxFill.Transparency = 1 - State.BoxFillTransparency
                    entry.BoxFill.Visible = true
                else
                    entry.BoxFill.Visible = false
                end
            else
                entry.Box.Visible = false
                entry.BoxFill.Visible = false
                for i = 1, 8 do
                    entry.Corners[i].Visible = false
                end
            end
        else
            if State.BoxEnabled then
                if useCorner then
                    entry.GuiBox.Visible = false
                    for i = 1, 8 do
                        setLineGui(entry.Corners[i], cornerSegs[i][1], cornerSegs[i][2], activeBoxColor, State.BoxThickness, true)
                    end
                else
                    for i = 1, 8 do
                        entry.Corners[i].Visible = false
                    end
                    entry.GuiBox.Position = UDim2.fromOffset(boxX, boxY)
                    entry.GuiBox.Size = UDim2.fromOffset(boxW, boxH)
                    entry.GuiBoxStroke.Color = activeBoxColor
                    entry.GuiBoxStroke.Thickness = State.BoxThickness
                    entry.GuiBox.BackgroundColor3 = activeBoxColor
                    entry.GuiBox.BackgroundTransparency = State.BoxFilled and State.BoxFillTransparency or 1
                    entry.GuiBox.Visible = true
                end
            else
                entry.GuiBox.Visible = false
                for i = 1, 8 do
                    entry.Corners[i].Visible = false
                end
            end
        end

        -- 2. Name + Distance + Weapon Tags
        if State.NameEnabled or State.DistanceEnabled or State.WeaponEnabled or State.SpeedTagEnabled then
            local parts = {}
            if State.NameEnabled then
                table.insert(parts, State.ShowDisplayName and player.DisplayName or player.Name)
            end
            if State.DistanceEnabled then
                table.insert(parts, string.format("[%dm]", math.floor(dist + 0.5)))
            end
            if State.WeaponEnabled then
                local wName = getEquippedWeaponName(char)
                if wName then
                    table.insert(parts, "(" .. wName .. ")")
                end
            end
            if State.SpeedTagEnabled then
                local spd = Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z).Magnitude
                table.insert(parts, string.format("[%dst/s]", math.floor(spd + 0.5)))
            end
            local text = table.concat(parts, " ")
            if entry.UsingDrawing then
                entry.Name.Text = text
                entry.Name.Size = State.TextSize
                entry.Name.Color = State.TextColor
                entry.Name.Position = Vector2.new(rootScreen.X, boxY - State.TextSize - 3)
                entry.Name.Visible = true
            else
                entry.GuiTag.Text = text
                entry.GuiTag.TextSize = State.TextSize
                entry.GuiTag.TextColor3 = State.TextColor
                entry.GuiTag.Position = UDim2.fromOffset(rootScreen.X, boxY - 2)
                entry.GuiTag.Visible = true
            end
        else
            if entry.Name then entry.Name.Visible = false end
            if entry.GuiTag then entry.GuiTag.Visible = false end
        end

        -- 3. Health Bar ESP
        if State.HealthBarEnabled and hum then
            local frac = math.clamp(hum.Health / math.max(1, hum.MaxHealth), 0, 1)
            local barW = State.HealthBarWidth
            local barX = boxX - barW - 4
            local fillH = math.max(1, boxH * frac)
            local barColor = Color3.fromRGB(
                math.floor(255 * (1 - frac)),
                math.floor(255 * frac),
                60
            )
            if entry.UsingDrawing then
                entry.HealthBg.Position = Vector2.new(barX - 1, boxY - 1)
                entry.HealthBg.Size = Vector2.new(barW + 2, boxH + 2)
                entry.HealthBg.Visible = true

                entry.HealthBar.Position = Vector2.new(barX, boxY + (boxH - fillH))
                entry.HealthBar.Size = Vector2.new(barW, fillH)
                entry.HealthBar.Color = barColor
                entry.HealthBar.Visible = true
            else
                entry.GuiHealthBg.Position = UDim2.fromOffset(barX - 1, boxY - 1)
                entry.GuiHealthBg.Size = UDim2.fromOffset(barW + 2, boxH + 2)
                entry.GuiHealthBg.Visible = true

                entry.GuiHealthBar.Position = UDim2.fromOffset(barX, boxY + (boxH - fillH))
                entry.GuiHealthBar.Size = UDim2.fromOffset(barW, fillH)
                entry.GuiHealthBar.BackgroundColor3 = barColor
                entry.GuiHealthBar.Visible = true
            end
        else
            if entry.HealthBg then entry.HealthBg.Visible = false end
            if entry.HealthBar then entry.HealthBar.Visible = false end
            if entry.GuiHealthBg then entry.GuiHealthBg.Visible = false end
            if entry.GuiHealthBar then entry.GuiHealthBar.Visible = false end
        end

        -- 4. Tracers
        if State.TracerEnabled then
            local origin
            if State.TracerOrigin == "Center" then
                origin = Vector2.new(viewport.X * 0.5, viewport.Y * 0.5)
            elseif State.TracerOrigin == "Mouse" then
                origin = UserInputService:GetMouseLocation()
            else
                origin = Vector2.new(viewport.X * 0.5, viewport.Y)
            end
            local targetPt = Vector2.new(rootScreen.X, boxY + boxH)
            if entry.UsingDrawing then
                entry.Tracer.From = origin
                entry.Tracer.To = targetPt
                entry.Tracer.Color = State.TracerColor
                entry.Tracer.Thickness = State.TracerThickness
                entry.Tracer.Visible = true
            else
                setLineGui(entry.GuiTracer, origin, targetPt, State.TracerColor, State.TracerThickness, true)
            end
        else
            if entry.Tracer then entry.Tracer.Visible = false end
            if entry.GuiTracer then entry.GuiTracer.Visible = false end
        end

        -- 5. Player Look-Direction Raycast Line
        if State.LookRayEnabled and head then
            rayParams.FilterDescendantsInstances = { char }
            local lookOrigin = head.Position
            local lookDir = head.CFrame.LookVector * State.LookRayLength
            local hit = workspace:Raycast(lookOrigin, lookDir, rayParams)
            local endPos = hit and hit.Position or (lookOrigin + lookDir)
            local p1, vis1 = cam:WorldToViewportPoint(lookOrigin)
            local p2, vis2 = cam:WorldToViewportPoint(endPos)
            if p1.Z > 0 and p2.Z > 0 and (vis1 or vis2) then
                local v1 = Vector2.new(p1.X, p1.Y)
                local v2 = Vector2.new(p2.X, p2.Y)
                if entry.UsingDrawing then
                    entry.LookRay.From = v1
                    entry.LookRay.To = v2
                    entry.LookRay.Color = State.LookRayColor
                    entry.LookRay.Thickness = State.LookRayThickness
                    entry.LookRay.Visible = true
                else
                    setLineGui(entry.GuiLookRay, v1, v2, State.LookRayColor, State.LookRayThickness, true)
                end
            else
                if entry.LookRay then entry.LookRay.Visible = false end
                if entry.GuiLookRay then entry.GuiLookRay.Visible = false end
            end
        else
            if entry.LookRay then entry.LookRay.Visible = false end
            if entry.GuiLookRay then entry.GuiLookRay.Visible = false end
        end

        -- 6. Skeleton / Bone ESP
        if State.SkeletonEnabled then
            local bones = (hum.RigType == Enum.HumanoidRigType.R15) and R15_BONES or R6_BONES
            for i = 1, #entry.Bones do
                local boneObj = entry.Bones[i]
                local pair = bones[i]
                if pair then
                    local partA = char:FindFirstChild(pair[1])
                    local partB = char:FindFirstChild(pair[2])
                    if partA and partB then
                        local a2, visA = cam:WorldToViewportPoint(partA.Position)
                        local b2, visB = cam:WorldToViewportPoint(partB.Position)
                        if a2.Z > 0 and b2.Z > 0 and (visA or visB) then
                            if entry.UsingDrawing then
                                boneObj.From = Vector2.new(a2.X, a2.Y)
                                boneObj.To = Vector2.new(b2.X, b2.Y)
                                boneObj.Color = State.SkeletonColor
                                boneObj.Thickness = State.SkeletonThickness
                                boneObj.Visible = true
                            else
                                setLineGui(boneObj, Vector2.new(a2.X, a2.Y), Vector2.new(b2.X, b2.Y), State.SkeletonColor, State.SkeletonThickness, true)
                            end
                        else
                            boneObj.Visible = false
                        end
                    else
                        boneObj.Visible = false
                    end
                else
                    boneObj.Visible = false
                end
            end
        else
            for _, b in ipairs(entry.Bones) do
                if b then b.Visible = false end
            end
        end

        -- Head Dot
        if State.HeadDotEnabled and head then
            local h2, hVis = cam:WorldToViewportPoint(head.Position)
            if hVis and h2.Z > 0 then
                if not entry.HeadDotGui then
                    local dot = Instance.new("Frame")
                    dot.Name = "RynHeadDot"
                    dot.BorderSizePixel = 0
                    dot.ZIndex = 92
                    dot.Parent = EspFolder
                    entry.HeadDotGui = dot
                end
                local r = math.max(2, State.HeadDotRadius or 3)
                entry.HeadDotGui.Position = UDim2.fromOffset(h2.X - r, h2.Y - r)
                entry.HeadDotGui.Size = UDim2.fromOffset(r * 2, r * 2)
                entry.HeadDotGui.BackgroundColor3 = State.HeadDotColor or Color3.fromRGB(255, 95, 115)
                entry.HeadDotGui.Visible = true
            elseif entry.HeadDotGui then
                entry.HeadDotGui.Visible = false
            end
        elseif entry.HeadDotGui then
            entry.HeadDotGui.Visible = false
        end
    end

    local crosshairLines = nil
    local origCamOcc = LocalPlayer and LocalPlayer.DevCameraOcclusionMode
    local origMaxZoom = LocalPlayer and LocalPlayer.CameraMaxZoomDistance
    local wasCamNoClip = false
    local wasUnlockZoom = false
    local localPointLight = nil

    -- 16. 2D Radar Overlay (OLED pixel-bordered, draggable, in RootGui)
    local radarFrame = nil
    local radarCenterArrow = nil
    local radarDots = {} -- [Player] = Frame
    local radarDragging = false
    local radarDragStart = nil
    local radarStartPos = nil

    local function destroyRadar()
        for plr, dot in pairs(radarDots) do
            if dot and dot.Parent then
                pcall(function() dot:Destroy() end)
            end
            radarDots[plr] = nil
        end
        if radarFrame and radarFrame.Parent then
            pcall(function() radarFrame:Destroy() end)
        end
        radarFrame = nil
        radarCenterArrow = nil
        radarDragging = false
    end

    local function ensureRadar()
        if radarFrame and radarFrame.Parent then
            return radarFrame
        end
        local parentGui = RootGui or EspFolder
        if not parentGui then return nil end

        local sz = math.clamp(State.RadarSize or 140, 80, 360)
        local frame = Instance.new("Frame")
        frame.Name = "RynRadar"
        frame.Size = UDim2.fromOffset(sz, sz)
        frame.Position = UDim2.new(0, 18, 0.5, -math.floor(sz * 0.5))
        frame.BackgroundColor3 = Color3.fromRGB(8, 9, 13)
        frame.BackgroundTransparency = 0.08
        frame.BorderSizePixel = 0
        frame.ClipsDescendants = true
        frame.Active = true
        frame.ZIndex = 90
        frame.Visible = false
        frame.Parent = parentGui

        local stroke = Instance.new("UIStroke")
        stroke.Color = Color3.fromRGB(48, 52, 66)
        stroke.Thickness = 1
        stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        stroke.Parent = frame

        local hLine = Instance.new("Frame")
        hLine.Name = "CrossH"
        hLine.Size = UDim2.new(1, 0, 0, 1)
        hLine.Position = UDim2.new(0, 0, 0.5, 0)
        hLine.BackgroundColor3 = Color3.fromRGB(116, 179, 255)
        hLine.BackgroundTransparency = 0.85
        hLine.BorderSizePixel = 0
        hLine.ZIndex = 91
        hLine.Parent = frame

        local vLine = Instance.new("Frame")
        vLine.Name = "CrossV"
        vLine.Size = UDim2.new(0, 1, 1, 0)
        vLine.Position = UDim2.new(0.5, 0, 0, 0)
        vLine.BackgroundColor3 = Color3.fromRGB(116, 179, 255)
        vLine.BackgroundTransparency = 0.85
        vLine.BorderSizePixel = 0
        vLine.ZIndex = 91
        vLine.Parent = frame

        local title = Instance.new("TextLabel")
        title.Name = "RadarLabel"
        title.BackgroundTransparency = 1
        title.Position = UDim2.fromOffset(4, 2)
        title.Size = UDim2.fromOffset(52, 12)
        title.Font = PIXEL_FONT or Enum.Font.Code
        title.Text = "RADAR"
        title.TextSize = 9
        title.TextXAlignment = Enum.TextXAlignment.Left
        title.TextColor3 = Color3.fromRGB(140, 148, 170)
        title.ZIndex = 92
        title.Parent = frame

        local arrow = Instance.new("TextLabel")
        arrow.Name = "CenterArrow"
        arrow.BackgroundTransparency = 1
        arrow.AnchorPoint = Vector2.new(0.5, 0.5)
        arrow.Position = UDim2.fromScale(0.5, 0.5)
        arrow.Size = UDim2.fromOffset(12, 12)
        arrow.Font = PIXEL_FONT or Enum.Font.Code
        arrow.Text = "^"
        arrow.TextSize = 12
        arrow.TextColor3 = Color3.fromRGB(242, 245, 255)
        arrow.ZIndex = 94
        arrow.Parent = frame

        trackLocal(frame.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                radarDragging = true
                radarDragStart = input.Position
                radarStartPos = frame.Position
            end
        end))

        trackLocal(UserInputService.InputChanged:Connect(function(input)
            if not radarDragging or not radarFrame or not radarFrame.Parent then return end
            if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
                local delta = input.Position - radarDragStart
                radarFrame.Position = UDim2.new(
                    radarStartPos.X.Scale,
                    radarStartPos.X.Offset + delta.X,
                    radarStartPos.Y.Scale,
                    radarStartPos.Y.Offset + delta.Y
                )
            end
        end))

        trackLocal(UserInputService.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                radarDragging = false
            end
        end))

        radarFrame = frame
        radarCenterArrow = arrow
        return frame
    end

    local function updateRadar(cam)
        if not State.Enabled or not State.RadarEnabled or not cam then
            if radarFrame then
                radarFrame.Visible = false
            end
            return
        end

        local frame = ensureRadar()
        if not frame then return end

        local sz = math.clamp(State.RadarSize or 140, 80, 360)
        if frame.Size.X.Offset ~= sz or frame.Size.Y.Offset ~= sz then
            frame.Size = UDim2.fromOffset(sz, sz)
        end
        frame.Visible = true

        local range = math.max(10, State.RadarRange or 150)
        local half = sz * 0.5
        local scale = (half - 6) / range

        local camCF = cam.CFrame
        local camLook = Vector3.new(camCF.LookVector.X, 0, camCF.LookVector.Z)
        if camLook.Magnitude < 0.001 then
            camLook = Vector3.new(0, 0, -1)
        else
            camLook = camLook.Unit
        end
        local camRight = Vector3.new(-camLook.Z, 0, camLook.X)

        local localChar = LocalPlayer and LocalPlayer.Character
        local localRoot = localChar and (localChar:FindFirstChild("HumanoidRootPart") or localChar.PrimaryPart)
        local originPos = localRoot and localRoot.Position or camCF.Position

        local seen = {}
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= LocalPlayer then
                local char = plr.Character
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                local root = char and (char:FindFirstChild("HumanoidRootPart")
                    or char:FindFirstChild("UpperTorso")
                    or char:FindFirstChild("Torso")
                    or char.PrimaryPart)
                if root and (not hum or hum.Health > 0) then
                    local sameTeam = (plr.Team ~= nil and LocalPlayer and LocalPlayer.Team ~= nil and not plr.Neutral and not LocalPlayer.Neutral and plr.Team == LocalPlayer.Team)
                    if not (State.TeamCheck and sameTeam) then
                        local offset = root.Position - originPos
                        local flatDist = Vector2.new(offset.X, offset.Z).Magnitude
                        if flatDist <= range then
                            seen[plr] = true
                            local dot = radarDots[plr]
                            if not dot or not dot.Parent then
                                dot = Instance.new("Frame")
                                dot.Name = "Dot_" .. plr.Name
                                dot.Size = UDim2.fromOffset(4, 4)
                                dot.AnchorPoint = Vector2.new(0.5, 0.5)
                                dot.BorderSizePixel = 0
                                dot.ZIndex = 93
                                dot.Parent = frame
                                radarDots[plr] = dot
                            end

                            local rx = offset:Dot(camRight) * scale
                            local ry = -offset:Dot(camLook) * scale
                            local px = math.clamp(half + rx, 4, sz - 4)
                            local py = math.clamp(half + ry, 4, sz - 4)

                            dot.Position = UDim2.fromOffset(px, py)
                            if sameTeam then
                                dot.BackgroundColor3 = Color3.fromRGB(90, 210, 255)
                            else
                                local t = math.clamp(flatDist / range, 0, 1)
                                dot.BackgroundColor3 = Color3.fromRGB(255, 75, 85):Lerp(Color3.fromRGB(255, 195, 80), t)
                            end
                            dot.Visible = true
                        end
                    end
                end
            end
        end

        for plr, dot in pairs(radarDots) do
            if not seen[plr] then
                if plr.Parent == nil then
                    if dot and dot.Parent then
                        pcall(function() dot:Destroy() end)
                    end
                    radarDots[plr] = nil
                elseif dot then
                    dot.Visible = false
                end
            end
        end
    end

    local function updateCrosshair(viewport)
        if not State.CrosshairEnabled then
            if crosshairLines then
                for _, ln in ipairs(crosshairLines) do
                    if typeof(ln) == "table" or typeof(ln) == "userdata" then
                        pcall(function() ln.Visible = false end)
                    end
                end
            end
            return
        end
        if not crosshairLines then
            crosshairLines = {}
            for i = 1, 4 do
                local f = Instance.new("Frame")
                f.Name = "RynCrosshair_" .. i
                f.BorderSizePixel = 0
                f.ZIndex = 95
                f.Parent = EspFolder
                crosshairLines[i] = f
            end
        end
        local cx, cy = viewport.X * 0.5, viewport.Y * 0.5
        local sz = math.max(2, State.CrosshairSize or 7)
        local gap = math.max(1, State.CrosshairGap or 4)
        local col = State.CrosshairColor or Color3.fromRGB(242, 245, 255)
        local specs = {
            { cx - gap - sz, cy - 1, sz, 2 },
            { cx + gap, cy - 1, sz, 2 },
            { cx - 1, cy - gap - sz, 2, sz },
            { cx - 1, cy + gap, 2, sz },
        }
        for i = 1, 4 do
            local s = specs[i]
            crosshairLines[i].Position = UDim2.fromOffset(s[1], s[2])
            crosshairLines[i].Size = UDim2.fromOffset(s[3], s[4])
            crosshairLines[i].BackgroundColor3 = col
            crosshairLines[i].Visible = true
        end
    end

    local function updateCameraAndLight()
        if LocalPlayer then
            if State.CameraNoClipEnabled then
                if not wasCamNoClip then
                    origCamOcc = LocalPlayer.DevCameraOcclusionMode
                    wasCamNoClip = true
                end
                pcall(function() LocalPlayer.DevCameraOcclusionMode = Enum.DevCameraOcclusionMode.Invisicam end)
            elseif wasCamNoClip then
                wasCamNoClip = false
                if origCamOcc then
                    pcall(function() LocalPlayer.DevCameraOcclusionMode = origCamOcc end)
                end
            end
            if State.UnlockZoomEnabled then
                if not wasUnlockZoom then
                    origMaxZoom = LocalPlayer.CameraMaxZoomDistance
                    wasUnlockZoom = true
                end
                pcall(function() LocalPlayer.CameraMaxZoomDistance = 400 end)
            elseif wasUnlockZoom then
                wasUnlockZoom = false
                if origMaxZoom then
                    pcall(function() LocalPlayer.CameraMaxZoomDistance = origMaxZoom end)
                end
            end

            local char = LocalPlayer.Character
            local root = char and (char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart)
            if State.LocalLightEnabled and root then
                if not localPointLight or not localPointLight.Parent then
                    localPointLight = Instance.new("PointLight")
                    localPointLight.Name = "RynLocalLight"
                    localPointLight.Color = Color3.fromRGB(245, 247, 255)
                    localPointLight.Brightness = 1.6
                    localPointLight.Parent = root
                end
                localPointLight.Range = State.LocalLightRange or 36
                localPointLight.Enabled = true
            elseif localPointLight and localPointLight.Parent then
                localPointLight:Destroy()
                localPointLight = nil
            end
        end
    end

    -- 17. Footstep Tracker, 18. Dropped Tool / Item ESP, 19. Backtrack Hitbox Ghost
    local FootstepFolder = Instance.new("Folder")
    FootstepFolder.Name = "RynFootsteps"
    FootstepFolder.Parent = workspace

    local activeFootsteps = {} -- [BasePart] = true
    local footstepLastPos = {} -- [Player] = Vector3
    local footstepRayParams = RaycastParams.new()
    footstepRayParams.FilterType = Enum.RaycastFilterType.Exclude

    local function clearFootsteps()
        for part in pairs(activeFootsteps) do
            if part and part.Parent then
                pcall(function() part:Destroy() end)
            end
        end
        table.clear(activeFootsteps)
        table.clear(footstepLastPos)
    end

    local function spawnFootstepMarker(pos, color, lifetime)
        if Ryn._Unloaded or not FootstepFolder or not FootstepFolder.Parent then return end
        local marker = Instance.new("Part")
        marker.Name = "RynFootstep"
        marker.Anchored = true
        marker.CanCollide = false
        marker.CanQuery = false
        marker.CanTouch = false
        marker.CastShadow = false
        marker.Material = Enum.Material.Neon
        marker.Color = color
        marker.Size = Vector3.new(0.45, 0.06, 0.45)
        marker.Transparency = 0.15
        marker.CFrame = CFrame.new(pos)
        marker.Parent = FootstepFolder
        activeFootsteps[marker] = true

        local dur = math.max(0.1, lifetime or 2.0)
        TweenService:Create(marker, TweenInfo.new(dur, Enum.EasingStyle.Linear, Enum.EasingDirection.Out), {
            Transparency = 1,
        }):Play()

        task.delay(dur + 0.05, function()
            activeFootsteps[marker] = nil
            if marker and marker.Parent then
                pcall(function() marker:Destroy() end)
            end
        end)
    end

    local function updateFootsteps()
        if not State.FootstepEnabled then
            if next(activeFootsteps) ~= nil or next(footstepLastPos) ~= nil then
                clearFootsteps()
            end
            return
        end

        local color = State.FootstepColor or Color3.fromRGB(116, 179, 255)
        local lifetime = State.FootstepLifetime or 2.0

        local function checkPlayerFootstep(plr)
            local char = plr.Character
            if not char then
                footstepLastPos[plr] = nil
                return
            end
            local hum = char:FindFirstChildOfClass("Humanoid")
            local root = char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart
            if not hum or not root or hum.Health <= 0 then
                footstepLastPos[plr] = nil
                return
            end
            if hum.FloorMaterial == Enum.Material.Air then
                return
            end
            local horizSpeed = Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z).Magnitude
            if hum.MoveDirection.Magnitude < 0.05 and horizSpeed < 1.5 then
                return
            end

            local lastPos = footstepLastPos[plr]
            if lastPos and (root.Position - lastPos).Magnitude < 2.6 then
                return
            end
            footstepLastPos[plr] = root.Position

            footstepRayParams.FilterDescendantsInstances = { char, FootstepFolder }
            local ray = workspace:Raycast(root.Position, Vector3.new(0, -(hum.HipHeight + root.Size.Y + 2), 0), footstepRayParams)
            local groundPos = ray and (ray.Position + Vector3.new(0, 0.04, 0))
                or (root.Position - Vector3.new(0, hum.HipHeight + root.Size.Y * 0.5 - 0.04, 0))
            spawnFootstepMarker(groundPos, color, lifetime)
        end

        if LocalPlayer then
            checkPlayerFootstep(LocalPlayer)
        end
        if State.FootstepEnemies then
            for _, plr in ipairs(Players:GetPlayers()) do
                if plr ~= LocalPlayer and not isTeammate(plr) then
                    checkPlayerFootstep(plr)
                end
            end
        end
    end

    -- 18. Dropped Tool / Item ESP
    local trackedTools = {} -- [Tool] = { bb = BillboardGui, lbl = TextLabel, adornee = BasePart }
    local lastItemCheck = 0

    local function isPlayerCharacter(inst)
        if not inst or not inst:IsA("Model") then return false end
        return Players:GetPlayerFromCharacter(inst) ~= nil
    end

    local function untrackTool(tool)
        local entry = trackedTools[tool]
        if not entry then return end
        if entry.bb and entry.bb.Parent then
            pcall(function() entry.bb:Destroy() end)
        end
        trackedTools[tool] = nil
    end

    local function trackTool(tool)
        if trackedTools[tool] or not tool or not tool:IsA("Tool") then return end
        if not tool.Parent or isPlayerCharacter(tool.Parent) then return end
        local adornee = tool:FindFirstChild("Handle") or tool:FindFirstChildWhichIsA("BasePart")
        if not adornee then return end

        local bb = Instance.new("BillboardGui")
        bb.Name = "RynItemESP"
        bb.Adornee = adornee
        bb.AlwaysOnTop = true
        bb.Size = UDim2.fromOffset(140, 26)
        bb.StudsOffset = Vector3.new(0, 1.5, 0)
        bb.Enabled = false
        bb.Parent = EspFolder

        local lbl = Instance.new("TextLabel")
        lbl.BackgroundTransparency = 1
        lbl.Size = UDim2.fromScale(1, 1)
        lbl.Font = PIXEL_FONT or Enum.Font.Arcade
        lbl.TextSize = 13
        lbl.TextColor3 = State.ItemESPColor or Color3.fromRGB(255, 215, 90)
        lbl.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
        lbl.TextStrokeTransparency = 0.25
        lbl.Text = tool.Name
        lbl.Parent = bb

        trackedTools[tool] = { bb = bb, lbl = lbl, adornee = adornee }
    end

    for _, child in ipairs(workspace:GetChildren()) do
        if child:IsA("Tool") then
            trackTool(child)
        end
    end
    trackLocal(workspace.ChildAdded:Connect(function(child)
        if child:IsA("Tool") then
            trackTool(child)
        end
    end))
    trackLocal(workspace.ChildRemoved:Connect(function(child)
        if trackedTools[child] then
            untrackTool(child)
        end
    end))

    local function updateItemESP(cam)
        if not State.ItemESPEnabled then
            for _, entry in pairs(trackedTools) do
                if entry.bb then
                    entry.bb.Enabled = false
                end
            end
            return
        end

        local now = os.clock()
        if now - lastItemCheck >= 0.4 then
            lastItemCheck = now
            for tool in pairs(trackedTools) do
                if not tool.Parent or tool.Parent ~= workspace or isPlayerCharacter(tool.Parent) then
                    untrackTool(tool)
                end
            end
            for _, child in ipairs(workspace:GetChildren()) do
                if child:IsA("Tool") and not trackedTools[child] then
                    trackTool(child)
                end
            end
        end

        local maxRange = State.ItemESPRange or 300
        local itemColor = State.ItemESPColor or Color3.fromRGB(255, 215, 90)
        local origin = cam.CFrame.Position

        for tool, entry in pairs(trackedTools) do
            local adornee = entry.adornee
            if not tool.Parent or not adornee or not adornee.Parent or isPlayerCharacter(tool.Parent) then
                untrackTool(tool)
            else
                local dist = (adornee.Position - origin).Magnitude
                if dist <= maxRange then
                    entry.bb.Enabled = true
                    entry.lbl.TextColor3 = itemColor
                    entry.lbl.Text = string.format("%s [%dm]", tool.Name, math.floor(dist + 0.5))
                else
                    entry.bb.Enabled = false
                end
            end
        end
    end

    -- 19. Backtrack Hitbox Ghost
    local BacktrackFolder = Instance.new("Folder")
    BacktrackFolder.Name = "RynBacktrack"
    BacktrackFolder.Parent = workspace

    local backtrackData = {} -- [Player] = { snapshots = { { t, hrp, head, size } }, ghost = Part? }

    local function clearBacktrackPlayer(plr)
        local data = backtrackData[plr]
        if not data then return end
        if data.ghost and data.ghost.Parent then
            pcall(function() data.ghost:Destroy() end)
        end
        backtrackData[plr] = nil
    end

    local function clearAllBacktrack()
        for plr in pairs(backtrackData) do
            clearBacktrackPlayer(plr)
        end
    end

    trackLocal(Players.PlayerRemoving:Connect(function(plr)
        footstepLastPos[plr] = nil
        clearBacktrackPlayer(plr)
    end))

    local function updateBacktrack()
        if not State.BacktrackEnabled then
            if next(backtrackData) ~= nil then
                clearAllBacktrack()
            end
            return
        end

        local now = os.clock()
        local windowSec = math.max(0.02, (State.BacktrackMs or 250) / 1000)
        local ghostColor = State.BacktrackColor or Color3.fromRGB(160, 120, 255)

        for _, plr in ipairs(Players:GetPlayers()) do
            if plr == LocalPlayer or isTeammate(plr) then
                clearBacktrackPlayer(plr)
            else
                local char = plr.Character
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                local hrp = char and (char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart)
                local head = char and char:FindFirstChild("Head")
                if not char or not hum or hum.Health <= 0 or (not hrp and not head) then
                    clearBacktrackPlayer(plr)
                else
                    local data = backtrackData[plr]
                    if not data then
                        data = { snapshots = {}, ghost = nil }
                        backtrackData[plr] = data
                    end

                    table.insert(data.snapshots, {
                        t = now,
                        hrp = hrp and hrp.CFrame or nil,
                        head = head and head.CFrame or nil,
                        size = hrp and hrp.Size or Vector3.new(2, 2, 1),
                    })

                    while #data.snapshots > 0 and (now - data.snapshots[1].t) > windowSec do
                        table.remove(data.snapshots, 1)
                    end

                    local oldest = data.snapshots[1]
                    local targetCF = oldest and (oldest.hrp or oldest.head)
                    if targetCF then
                        if not data.ghost or not data.ghost.Parent then
                            local g = Instance.new("Part")
                            g.Name = "RynBacktrackGhost"
                            g.Anchored = true
                            g.CanCollide = false
                            g.CanQuery = false
                            g.CanTouch = false
                            g.CastShadow = false
                            g.Material = Enum.Material.ForceField
                            g.Transparency = 0.6
                            g.Parent = BacktrackFolder
                            data.ghost = g
                        end
                        data.ghost.Color = ghostColor
                        data.ghost.Size = oldest.size
                        data.ghost.CFrame = targetCF
                    elseif data.ghost and data.ghost.Parent then
                        data.ghost:Destroy()
                        data.ghost = nil
                    end
                end
            end
        end
    end

    local wasAnyEsp = false
    local wasAnyWorld = false
    trackLocal(RunService.RenderStepped:Connect(function()
        if Ryn._Unloaded then
            Visuals:Destroy()
            return
        end
        local anyWorld = State.FullbrightEnabled
            or State.AmbienceEnabled
            or State.NoFog
            or State.FOVEnabled
            or State.FogOverrideEnabled
        if anyWorld then
            wasAnyWorld = true
            applyWorldAndCamera()
        elseif wasAnyWorld then
            wasAnyWorld = false
            applyWorldAndCamera()
        end

        local cam = workspace.CurrentCamera
        if cam then
            updateCrosshair(cam.ViewportSize)
            updateRadar(cam)
            updateItemESP(cam)
        end
        updateCameraAndLight()
        updateFootsteps()
        updateBacktrack()

        local anyEsp = State.BoxEnabled
            or State.NameEnabled
            or State.DistanceEnabled
            or State.WeaponEnabled
            or State.SpeedTagEnabled
            or State.HeadDotEnabled
            or State.HealthBarEnabled
            or State.TracerEnabled
            or State.LookRayEnabled
            or State.SkeletonEnabled
            or State.ChamsEnabled
            or State.OOFArrowsEnabled
        if not anyEsp then
            if wasAnyEsp then
                wasAnyEsp = false
                for _, entry in pairs(PlayerEntries) do
                    hideEntry(entry)
                end
            end
            return
        end
        wasAnyEsp = true
        local cam = workspace.CurrentCamera
        if not cam then return end
        local viewport = cam.ViewportSize
        for _, entry in pairs(PlayerEntries) do
            updatePlayerESP(entry, cam, viewport)
        end
    end))

    -- 15. Minecraft-Style Damage Indicator (White-to-Red Blink + Bounce-Out Rotate + Fade)
    local dmgTrackers = {} -- [Player] = { conns = {}, lastHealth = number }
    local activeDmgGuis = {} -- [Instance] = true

    local function spawnDamagePopup(char, dmgAmount)
        if Ryn._Unloaded or not char or not char.Parent then return end
        local anchorPart = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart
        if not anchorPart then return end

        -- White blink -> Red highlight on damaged character
        local hl = Instance.new("Highlight")
        hl.Name = "RynDamageFlash"
        hl.Adornee = char
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.FillColor = Color3.fromRGB(255, 255, 255)
        hl.OutlineColor = Color3.fromRGB(255, 255, 255)
        hl.FillTransparency = 0.2
        hl.OutlineTransparency = 0
        hl.Parent = EspFolder
        activeDmgGuis[hl] = true

        task.delay(0.07, function()
            if hl and hl.Parent then
                TweenService:Create(hl, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                    FillColor = Color3.fromRGB(255, 45, 55),
                    OutlineColor = Color3.fromRGB(255, 45, 55),
                    FillTransparency = 1,
                    OutlineTransparency = 1,
                }):Play()
            end
        end)
        task.delay(0.34, function()
            activeDmgGuis[hl] = nil
            if hl and hl.Parent then
                pcall(function() hl:Destroy() end)
            end
        end)

        -- Floating Minecraft-styled damage text (white outline + red text, white blink -> red, bounce + rotate L/R + fade)
        local bb = Instance.new("BillboardGui")
        bb.Name = "RynDamageText"
        bb.Adornee = anchorPart
        bb.AlwaysOnTop = true
        bb.Size = UDim2.fromOffset(100, 42)
        bb.StudsOffset = Vector3.new(0, 1.4, 0)
        bb.Parent = EspFolder
        activeDmgGuis[bb] = true

        local dir = (math.random() < 0.5) and -1 or 1
        local rotAngle = dir * math.random(12, 24)
        local formatted = (dmgAmount >= 1) and string.format("-%d", math.floor(dmgAmount + 0.5)) or string.format("-%.1f", dmgAmount)

        local lbl = Instance.new("TextLabel")
        lbl.BackgroundTransparency = 1
        lbl.Size = UDim2.fromScale(1, 1)
        lbl.Font = PIXEL_FONT or Enum.Font.Arcade
        lbl.Text = formatted
        lbl.TextSize = 10
        lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
        lbl.TextStrokeColor3 = Color3.fromRGB(255, 255, 255)
        lbl.TextStrokeTransparency = 0
        lbl.Rotation = 0
        lbl.Parent = bb

        -- Bounce out + rotate left/right
        TweenService:Create(bb, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
            StudsOffset = Vector3.new(dir * 1.45, 3.6, 0),
        }):Play()
        TweenService:Create(lbl, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
            TextSize = 22,
            Rotation = rotAngle,
        }):Play()

        -- White blink -> Red text
        task.delay(0.07, function()
            if lbl and lbl.Parent then
                TweenService:Create(lbl, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                    TextColor3 = Color3.fromRGB(255, 48, 58),
                }):Play()
            end
        end)

        -- Drop slightly & fade out with transparency
        task.delay(0.38, function()
            if bb and bb.Parent and lbl and lbl.Parent then
                TweenService:Create(bb, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
                    StudsOffset = Vector3.new(dir * 1.75, 2.5, 0),
                }):Play()
                TweenService:Create(lbl, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
                    TextTransparency = 1,
                    TextStrokeTransparency = 1,
                }):Play()
            end
        end)

        task.delay(0.75, function()
            activeDmgGuis[bb] = nil
            if bb and bb.Parent then
                pcall(function() bb:Destroy() end)
            end
        end)
    end

    local function cleanupDamageTracker(plr)
        local t = dmgTrackers[plr]
        if not t then return end
        for _, c in ipairs(t.conns) do
            pcall(function() c:Disconnect() end)
        end
        dmgTrackers[plr] = nil
    end

    local function hookDamageTracker(plr)
        cleanupDamageTracker(plr)
        local t = { conns = {}, lastHealth = nil }
        dmgTrackers[plr] = t

        local function bindChar(char)
            if not char then return end
            local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 5)
            if not hum or not dmgTrackers[plr] then return end
            t.lastHealth = hum.Health
            table.insert(t.conns, trackLocal(hum.HealthChanged:Connect(function(newHp)
                if Ryn._Unloaded or not State.DamageIndicatorEnabled then
                    t.lastHealth = newHp
                    return
                end
                local isSelf = (plr == LocalPlayer)
                if (isSelf and not State.DamageIndicatorSelf) or (not isSelf and not State.DamageIndicatorOthers) then
                    t.lastHealth = newHp
                    return
                end
                local prev = t.lastHealth or newHp
                t.lastHealth = newHp
                local delta = prev - newHp
                if delta > 0.1 then
                    spawnDamagePopup(char, delta)
                end
            end)))
        end

        if plr.Character then
            task.spawn(bindChar, plr.Character)
        end
        table.insert(t.conns, trackLocal(plr.CharacterAdded:Connect(function(c)
            bindChar(c)
        end)))
    end

    for _, p in ipairs(Players:GetPlayers()) do
        hookDamageTracker(p)
    end
    trackLocal(Players.PlayerAdded:Connect(hookDamageTracker))
    trackLocal(Players.PlayerRemoving:Connect(cleanupDamageTracker))

    if Ryn._Internal.onUnload then
        Ryn._Internal.onUnload(function()
            Visuals:Destroy()
        end)
    end
    if RootGui then
        trackLocal(RootGui.Destroying:Connect(function()
            Visuals:Destroy()
        end))
    end

    function Visuals:Set(keyOrTable, value)
        if type(keyOrTable) == "table" then
            for k, v in pairs(keyOrTable) do
                if State[k] ~= nil then
                    State[k] = v
                end
            end
        elseif type(keyOrTable) == "string" and State[keyOrTable] ~= nil then
            State[keyOrTable] = value
        end
        return self
    end

    function Visuals:Get(key)
        return State[key]
    end

    function Visuals:Destroy()
        for _, conn in ipairs(connections) do
            pcall(function() conn:Disconnect() end)
        end
        table.clear(connections)

        for player in pairs(PlayerEntries) do
            destroyEntry(player)
        end
        for plr in pairs(dmgTrackers) do
            cleanupDamageTracker(plr)
        end
        for inst in pairs(activeDmgGuis) do
            if inst and inst.Parent then pcall(function() inst:Destroy() end) end
        end
        table.clear(activeDmgGuis)
        restoreLighting()
        restoreFOV()
        destroyRadar()
        clearFootsteps()
        if FootstepFolder and FootstepFolder.Parent then
            pcall(function() FootstepFolder:Destroy() end)
        end
        for tool in pairs(trackedTools) do
            untrackTool(tool)
        end
        clearAllBacktrack()
        if BacktrackFolder and BacktrackFolder.Parent then
            pcall(function() BacktrackFolder:Destroy() end)
        end
        if localPointLight and localPointLight.Parent then
            pcall(function() localPointLight:Destroy() end)
            localPointLight = nil
        end
        if LocalPlayer then
            if origCamOcc then pcall(function() LocalPlayer.DevCameraOcclusionMode = origCamOcc end) end
            if origMaxZoom then pcall(function() LocalPlayer.CameraMaxZoomDistance = origMaxZoom end) end
        end

        if EspFolder and EspFolder.Parent then
            EspFolder:Destroy()
        end
    end

    Ryn.Visuals = Visuals
    return Visuals
end
