--[[
    Ryn UI Library - Weapon Visuals & Raycast Trajectory Module
    Attaches Ryn.WeaponVisuals: detects equipped Tool muzzle/origin,
    computes workspace:Raycast origin/endpoint/normal/hit player, and renders
    live Drawing API (or ScreenGui fallback) origin, ray, impact, spread cone,
    and ricochet reflection previews.
]]

return function(Ryn)
    local Services = Ryn._Services
    local Players = Services.Players
    local RunService = Services.RunService
    local UserInputService = Services.UserInputService
    local LocalPlayer = Services.LocalPlayer
    local track = Ryn._Internal.track
    local create = Ryn._Internal.create
    local RootGui = Ryn._Internal.RootGui

    local MUZZLE_NAMES = {
        "Flash",
        "Muzzle",
        "MuzzleAttachment",
        "FirePoint",
        "Barrel",
        "Tip",
        "2Flash",
        "MuzzleFlash",
        "ShootPart",
        "Handle",
    }

    local WeaponVisuals = {
        Config = {
            Enabled = false,
            MaxDistance = 500,
            DirectionMode = "Camera", -- "Camera" | "Muzzle"
            ShowOrigin = true,
            ShowRay = true,
            ShowEndpoint = true,
            ShowNormal = true,
            ShowDistance = true,
            ShowSpreadCone = false,
            SpreadAngle = 3,
            ShowRicochet = false,
            RicochetLength = 60,
            ShowShotTracers = true,
            TracerDuration = 0.75,
            TracerColor = Color3.fromRGB(255, 220, 95),
            HitPlayerColor = Color3.fromRGB(255, 85, 110),
            HitWallColor = Color3.fromRGB(110, 225, 160),
            MissColor = Color3.fromRGB(140, 175, 255),
            OriginColor = Color3.fromRGB(255, 210, 90),
            NormalColor = Color3.fromRGB(255, 165, 65),
            RicochetColor = Color3.fromRGB(185, 125, 255),
            ConeColor = Color3.fromRGB(255, 255, 255),
        },
        _Running = false,
        _Destroyed = false,
        _Conn = nil,
        _InputConn = nil,
        _UseDrawing = nil,
        _Drawings = {},
        _Gui = {},
        _Tracers = {},
        _LastResult = nil,
    }

    local function getCamera()
        return workspace.CurrentCamera
    end

    local function searchContainerForMuzzle(container, prefix)
        if not container then
            return nil, nil
        end
        for _, name in ipairs(MUZZLE_NAMES) do
            local inst = container:FindFirstChild(name, true)
            if inst then
                if inst:IsA("Attachment") then
                    return inst.WorldCFrame, prefix .. "." .. inst.Name
                elseif inst:IsA("BasePart") then
                    return inst.CFrame, prefix .. "." .. inst.Name
                end
            end
        end
        return nil, nil
    end

    local function findMuzzleOrigin(character, cam)
        if character then
            local tool = character:FindFirstChildOfClass("Tool")
            if tool then
                local cf, src = searchContainerForMuzzle(tool, "Tool")
                if cf then
                    return cf, src, tool
                end
                local anyPart = tool:FindFirstChildWhichIsA("BasePart")
                if anyPart then
                    return anyPart.CFrame, "Tool." .. anyPart.Name, tool
                end
                return nil, "Camera", tool
            end
        end

        -- Viewmodel support (Arsenal Camera.Arms, etc.)
        if cam then
            local arms = cam:FindFirstChild("Arms")
            if arms then
                local cf, src = searchContainerForMuzzle(arms, "Arms")
                if cf then
                    return cf, src, arms
                end
            end
        end

        -- Third-person weapon model fallback (e.g. character.Gun)
        if character then
            local gun = character:FindFirstChild("Gun") or character:FindFirstChild("Weapon")
            if gun then
                local cf, src = searchContainerForMuzzle(gun, gun.Name)
                if cf then
                    return cf, src, gun
                end
            end
        end

        return nil, "Camera", nil
    end

    local function resolveHitPlayer(instance)
        if not instance then
            return nil
        end
        local current = instance
        while current and current ~= workspace do
            if current:IsA("Model") then
                local plr = Players:GetPlayerFromCharacter(current)
                if plr then
                    return plr
                end
            end
            current = current.Parent
        end
        return nil
    end

    function WeaponVisuals:GetOriginAndEndpoint()
        local cam = getCamera()
        if not cam then
            return nil
        end

        local character = LocalPlayer and LocalPlayer.Character
        local muzzleCF, originSource, tool = findMuzzleOrigin(character, cam)
        local origin = muzzleCF and muzzleCF.Position or (cam.CFrame.Position + cam.CFrame.LookVector * 1.2)

        local maxDist = math.max(1, self.Config.MaxDistance or 500)
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.IgnoreWater = true
        local filter = { cam }
        if character then
            table.insert(filter, character)
        end
        params.FilterDescendantsInstances = filter

        local direction
        if self.Config.DirectionMode == "Muzzle" and muzzleCF then
            direction = muzzleCF.LookVector
        else
            -- Aim from muzzle toward the camera's forward raycast point for accurate barrel-to-crosshair alignment
            local camRay = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * maxDist, params)
            local camTarget = camRay and camRay.Position or (cam.CFrame.Position + cam.CFrame.LookVector * maxDist)
            local delta = camTarget - origin
            direction = delta.Magnitude > 0.001 and delta.Unit or cam.CFrame.LookVector
        end

        local rayResult = workspace:Raycast(origin, direction * maxDist, params)
        local endpoint = rayResult and rayResult.Position or (origin + direction * maxDist)
        local normal = rayResult and rayResult.Normal or -direction
        local distance = (endpoint - origin).Magnitude
        local hitInstance = rayResult and rayResult.Instance or nil
        local hitPlayer = resolveHitPlayer(hitInstance)

        local result = {
            Origin = origin,
            Endpoint = endpoint,
            Normal = normal,
            Distance = distance,
            HitInstance = hitInstance,
            HitPlayer = hitPlayer,
            Direction = direction,
            OriginSource = originSource,
            Tool = tool,
        }
        self._LastResult = result
        return result
    end

    -- Drawing & ScreenGui Fallback Visual Pool
    local function newDrawing(kind, props)
        local obj = Drawing.new(kind)
        for k, v in pairs(props) do
            obj[k] = v
        end
        return obj
    end

    local function ensureVisuals()
        if WeaponVisuals._UseDrawing ~= nil then
            return
        end

        if typeof(Drawing) == "table" or typeof(Drawing) == "function" then
            local ok, testLine = pcall(Drawing.new, "Line")
            if ok and testLine then
                pcall(function()
                    testLine:Remove()
                end)
                WeaponVisuals._UseDrawing = true
                WeaponVisuals._Drawings = {
                    rayLine = newDrawing("Line", { Thickness = 2, Visible = false }),
                    ricochetLine = newDrawing("Line", { Thickness = 1.5, Visible = false }),
                    normalLine = newDrawing("Line", { Thickness = 2, Visible = false }),
                    originBox = newDrawing("Square", { Size = Vector2.new(8, 8), Filled = false, Thickness = 1.5, Visible = false }),
                    originTag = newDrawing("Text", { Text = "ORIGIN", Size = 12, Center = true, Outline = true, Visible = false }),
                    endCircle = newDrawing("Circle", { Radius = 5, NumSides = 20, Filled = false, Thickness = 1.5, Visible = false }),
                    distTag = newDrawing("Text", { Text = "", Size = 12, Center = true, Outline = true, Visible = false }),
                    coneCircle = newDrawing("Circle", { Radius = 12, NumSides = 32, Filled = false, Thickness = 1, Transparency = 0.75, Visible = false }),
                }
                return
            end
        end

        WeaponVisuals._UseDrawing = false
        if not RootGui or not RootGui.Parent then
            return
        end

        local container = create("Frame", {
            Name = "RynWeaponVisualsLayer",
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            ZIndex = 85,
        }, RootGui)

        local function makeLine(name, thickness)
            return create("Frame", {
                Name = name,
                AnchorPoint = Vector2.new(0.5, 0.5),
                BorderSizePixel = 0,
                Size = UDim2.fromOffset(2, thickness),
                Visible = false,
                ZIndex = 86,
            }, container)
        end

        local originBox = create("Frame", {
            Name = "OriginBox",
            AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(8, 8),
            Visible = false,
            ZIndex = 87,
        }, container)
        local originStroke = create("UIStroke", { Thickness = 1.5 }, originBox)

        local originTag = create("TextLabel", {
            Name = "OriginTag",
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(0.5, 1),
            Size = UDim2.fromOffset(60, 14),
            Font = Enum.Font.Code,
            Text = "ORIGIN",
            TextSize = 10,
            TextStrokeTransparency = 0.2,
            Visible = false,
            ZIndex = 88,
        }, container)

        local endCircle = create("Frame", {
            Name = "EndCircle",
            AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(10, 10),
            Visible = false,
            ZIndex = 87,
        }, container)
        create("UICorner", { CornerRadius = UDim.new(1, 0) }, endCircle)
        local endStroke = create("UIStroke", { Thickness = 1.5 }, endCircle)

        local distTag = create("TextLabel", {
            Name = "DistTag",
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(0.5, 0),
            Size = UDim2.fromOffset(140, 14),
            Font = Enum.Font.Code,
            Text = "",
            TextSize = 11,
            TextStrokeTransparency = 0.2,
            Visible = false,
            ZIndex = 88,
        }, container)

        local coneCircle = create("Frame", {
            Name = "SpreadCone",
            AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(24, 24),
            Visible = false,
            ZIndex = 85,
        }, container)
        create("UICorner", { CornerRadius = UDim.new(1, 0) }, coneCircle)
        local coneStroke = create("UIStroke", { Thickness = 1, Transparency = 0.3 }, coneCircle)

        WeaponVisuals._Gui = {
            container = container,
            rayLine = makeLine("RayLine", 2),
            ricochetLine = makeLine("RicochetLine", 1),
            normalLine = makeLine("NormalLine", 2),
            originBox = originBox,
            originStroke = originStroke,
            originTag = originTag,
            endCircle = endCircle,
            endStroke = endStroke,
            distTag = distTag,
            coneCircle = coneCircle,
            coneStroke = coneStroke,
        }
    end

    local function hideAllVisuals()
        if WeaponVisuals._UseDrawing then
            for _, d in pairs(WeaponVisuals._Drawings) do
                d.Visible = false
            end
        else
            for key, g in pairs(WeaponVisuals._Gui) do
                if key ~= "container" and g:IsA("GuiObject") then
                    g.Visible = false
                end
            end
        end
    end

    local function setGuiLine(lineFrame, a, b, color)
        local delta = b - a
        local len = delta.Magnitude
        if len < 1 then
            lineFrame.Visible = false
            return
        end
        local mid = (a + b) * 0.5
        lineFrame.Position = UDim2.fromOffset(mid.X, mid.Y)
        lineFrame.Size = UDim2.fromOffset(len, lineFrame.Size.Y.Offset)
        lineFrame.Rotation = math.deg(math.atan2(delta.Y, delta.X))
        lineFrame.BackgroundColor3 = color
        lineFrame.Visible = true
    end

    local function projectPoint(cam, worldPos)
        local vp, onScreen = cam:WorldToViewportPoint(worldPos)
        if vp.Z <= 0 then
            return nil, false
        end
        return Vector2.new(vp.X, vp.Y), onScreen
    end

    local function onRenderStep()
        if Ryn._Unloaded or WeaponVisuals._Destroyed then
            WeaponVisuals:Destroy()
            return
        end

        ensureVisuals()
        if not WeaponVisuals.Config.Enabled then
            hideAllVisuals()
            return
        end

        local cam = getCamera()
        local data = WeaponVisuals:GetOriginAndEndpoint()
        if not cam or not data then
            hideAllVisuals()
            return
        end

        local cfg = WeaponVisuals.Config
        local rayColor = data.HitPlayer and cfg.HitPlayerColor
            or (data.HitInstance and cfg.HitWallColor or cfg.MissColor)

        local o2d = projectPoint(cam, data.Origin) or projectPoint(cam, data.Origin + data.Direction * 0.75)
        local e2d = projectPoint(cam, data.Endpoint)
        local n2d = data.HitInstance and projectPoint(cam, data.Endpoint + data.Normal * 4) or nil

        local r2d = nil
        if cfg.ShowRicochet and data.HitInstance then
            local reflectDir = (data.Direction - 2 * data.Direction:Dot(data.Normal) * data.Normal).Unit
            r2d = projectPoint(cam, data.Endpoint + reflectDir * (cfg.RicochetLength or 60))
        end

        local coneRadiusPx = 0
        if cfg.ShowSpreadCone and e2d then
            local spreadRad = math.rad(math.max(0.1, cfg.SpreadAngle or 3))
            local worldRadius = math.tan(spreadRad) * math.max(1, data.Distance)
            local edgePos = data.Endpoint + cam.CFrame.RightVector * worldRadius
            local edge2d = projectPoint(cam, edgePos)
            if edge2d then
                coneRadiusPx = math.clamp((edge2d - e2d).Magnitude, 4, 220)
            end
        end

        local distText = string.format("%.1f studs", data.Distance)
        if data.HitPlayer then
            distText = distText .. " [" .. (data.HitPlayer.DisplayName or data.HitPlayer.Name) .. "]"
        end

        if WeaponVisuals._UseDrawing then
            local d = WeaponVisuals._Drawings

            local showOrigin = cfg.ShowOrigin and o2d ~= nil
            d.originBox.Visible = showOrigin
            d.originTag.Visible = showOrigin
            if showOrigin then
                d.originBox.Position = o2d - Vector2.new(4, 4)
                d.originBox.Color = cfg.OriginColor
                d.originTag.Position = o2d - Vector2.new(0, 18)
                d.originTag.Color = cfg.OriginColor
            end

            local showRay = cfg.ShowRay and o2d ~= nil and e2d ~= nil
            d.rayLine.Visible = showRay
            if showRay then
                d.rayLine.From = o2d
                d.rayLine.To = e2d
                d.rayLine.Color = rayColor
            end

            local showEnd = cfg.ShowEndpoint and e2d ~= nil
            d.endCircle.Visible = showEnd
            if showEnd then
                d.endCircle.Position = e2d
                d.endCircle.Color = rayColor
            end

            local showNormal = cfg.ShowNormal and data.HitInstance ~= nil and e2d ~= nil and n2d ~= nil
            d.normalLine.Visible = showNormal
            if showNormal then
                d.normalLine.From = e2d
                d.normalLine.To = n2d
                d.normalLine.Color = cfg.NormalColor
            end

            local showDist = cfg.ShowDistance and e2d ~= nil
            d.distTag.Visible = showDist
            if showDist then
                d.distTag.Position = e2d + Vector2.new(0, 10)
                d.distTag.Text = distText
                d.distTag.Color = rayColor
            end

            local showCone = cfg.ShowSpreadCone and e2d ~= nil and coneRadiusPx > 0
            d.coneCircle.Visible = showCone
            if showCone then
                d.coneCircle.Position = e2d
                d.coneCircle.Radius = coneRadiusPx
                d.coneCircle.Color = cfg.ConeColor
            end

            local showRic = cfg.ShowRicochet and e2d ~= nil and r2d ~= nil
            d.ricochetLine.Visible = showRic
            if showRic then
                d.ricochetLine.From = e2d
                d.ricochetLine.To = r2d
                d.ricochetLine.Color = cfg.RicochetColor
            end
        else
            local g = WeaponVisuals._Gui
            if not g.container then
                return
            end

            local showOrigin = cfg.ShowOrigin and o2d ~= nil
            g.originBox.Visible = showOrigin
            g.originTag.Visible = showOrigin
            if showOrigin then
                g.originBox.Position = UDim2.fromOffset(o2d.X, o2d.Y)
                g.originStroke.Color = cfg.OriginColor
                g.originTag.Position = UDim2.fromOffset(o2d.X, o2d.Y - 8)
                g.originTag.TextColor3 = cfg.OriginColor
            end

            if cfg.ShowRay and o2d and e2d then
                setGuiLine(g.rayLine, o2d, e2d, rayColor)
            else
                g.rayLine.Visible = false
            end

            local showEnd = cfg.ShowEndpoint and e2d ~= nil
            g.endCircle.Visible = showEnd
            if showEnd then
                g.endCircle.Position = UDim2.fromOffset(e2d.X, e2d.Y)
                g.endStroke.Color = rayColor
            end

            if cfg.ShowNormal and data.HitInstance and e2d and n2d then
                setGuiLine(g.normalLine, e2d, n2d, cfg.NormalColor)
            else
                g.normalLine.Visible = false
            end

            local showDist = cfg.ShowDistance and e2d ~= nil
            g.distTag.Visible = showDist
            if showDist then
                g.distTag.Position = UDim2.fromOffset(e2d.X, e2d.Y + 8)
                g.distTag.Text = distText
                g.distTag.TextColor3 = rayColor
            end

            local showCone = cfg.ShowSpreadCone and e2d ~= nil and coneRadiusPx > 0
            g.coneCircle.Visible = showCone
            if showCone then
                g.coneCircle.Position = UDim2.fromOffset(e2d.X, e2d.Y)
                g.coneCircle.Size = UDim2.fromOffset(coneRadiusPx * 2, coneRadiusPx * 2)
                g.coneStroke.Color = cfg.ConeColor
            end

            if cfg.ShowRicochet and e2d and r2d then
                setGuiLine(g.ricochetLine, e2d, r2d, cfg.RicochetColor)
            else
                g.ricochetLine.Visible = false
            end
        end

        -- Update active shot tracers
        local now = os.clock()
        for i = #WeaponVisuals._Tracers, 1, -1 do
            local tr = WeaponVisuals._Tracers[i]
            local age = now - tr.StartTime
            local dur = tr.Duration
            if age >= dur then
                if tr.Line then
                    pcall(function() tr.Line:Remove() end)
                end
                if tr.HitBox then
                    pcall(function() tr.HitBox:Remove() end)
                end
                if tr.GuiLine then
                    pcall(function() tr.GuiLine:Destroy() end)
                end
                table.remove(WeaponVisuals._Tracers, i)
            else
                local alpha = 1 - (age / dur)
                local a2d = projectPoint(cam, tr.Origin) or projectPoint(cam, tr.Origin + tr.Direction * 0.75)
                local b2d = projectPoint(cam, tr.Endpoint)
                if WeaponVisuals._UseDrawing and tr.Line then
                    if a2d and b2d then
                        tr.Line.From = a2d
                        tr.Line.To = b2d
                        tr.Line.Color = tr.Color
                        tr.Line.Transparency = alpha
                        tr.Line.Visible = true
                        if tr.HitBox then
                            tr.HitBox.Position = b2d - Vector2.new(3, 3)
                            tr.HitBox.Color = tr.Color
                            tr.HitBox.Transparency = alpha
                            tr.HitBox.Visible = true
                        end
                    else
                        tr.Line.Visible = false
                        if tr.HitBox then tr.HitBox.Visible = false end
                    end
                elseif tr.GuiLine then
                    if a2d and b2d then
                        setGuiLine(tr.GuiLine, a2d, b2d, tr.Color)
                        tr.GuiLine.BackgroundTransparency = 1 - alpha
                    else
                        tr.GuiLine.Visible = false
                    end
                end
            end
        end
    end

    function WeaponVisuals:SpawnTracer(origin, endpoint, hitPlayer)
        if self._Destroyed or not self.Config.ShowShotTracers then
            return
        end
        ensureVisuals()
        local delta = endpoint - origin
        local dir = delta.Magnitude > 0.001 and delta.Unit or Vector3.new(0, 0, -1)
        local col = hitPlayer and self.Config.HitPlayerColor or (self.Config.TracerColor or self.Config.OriginColor)
        local entry = {
            Origin = origin,
            Endpoint = endpoint,
            Direction = dir,
            Color = col,
            StartTime = os.clock(),
            Duration = math.max(0.1, self.Config.TracerDuration or 0.75),
        }
        if self._UseDrawing then
            entry.Line = newDrawing("Line", { Thickness = 2, Visible = false, Color = col })
            entry.HitBox = newDrawing("Square", { Size = Vector2.new(6, 6), Filled = true, Visible = false, Color = col })
        elseif self._Gui.container then
            entry.GuiLine = create("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                BorderSizePixel = 0,
                Size = UDim2.fromOffset(2, 2),
                Visible = false,
                ZIndex = 89,
            }, self._Gui.container)
        end
        table.insert(self._Tracers, entry)
        if #self._Tracers > 24 then
            local oldest = table.remove(self._Tracers, 1)
            if oldest.Line then pcall(function() oldest.Line:Remove() end) end
            if oldest.HitBox then pcall(function() oldest.HitBox:Remove() end) end
            if oldest.GuiLine then pcall(function() oldest.GuiLine:Destroy() end) end
        end
    end

    function WeaponVisuals:Start()
        if self._Destroyed or self._Running then
            return
        end
        self._Running = true
        self._Conn = track(RunService.RenderStepped:Connect(onRenderStep))
        if not self._InputConn then
            self._InputConn = track(UserInputService.InputBegan:Connect(function(input, gp)
                if gp then return end
                if input.UserInputType == Enum.UserInputType.MouseButton1
                    and WeaponVisuals.Config.Enabled
                    and WeaponVisuals.Config.ShowShotTracers
                then
                    local data = WeaponVisuals:GetOriginAndEndpoint()
                    if data then
                        WeaponVisuals:SpawnTracer(data.Origin, data.Endpoint, data.HitPlayer ~= nil)
                    end
                end
            end))
        end
    end

    function WeaponVisuals:Stop()
        self._Running = false
        if self._Conn then
            pcall(function()
                self._Conn:Disconnect()
            end)
            self._Conn = nil
        end
        hideAllVisuals()
    end

    function WeaponVisuals:Destroy()
        if self._Destroyed then
            return
        end
        self:Stop()
        self._Destroyed = true
        if self._InputConn then
            pcall(function() self._InputConn:Disconnect() end)
            self._InputConn = nil
        end
        for _, tr in ipairs(self._Tracers) do
            if tr.Line then pcall(function() tr.Line:Remove() end) end
            if tr.HitBox then pcall(function() tr.HitBox:Remove() end) end
            if tr.GuiLine then pcall(function() tr.GuiLine:Destroy() end) end
        end
        table.clear(self._Tracers)
        if self._UseDrawing then
            for _, d in pairs(self._Drawings) do
                pcall(function()
                    d:Remove()
                end)
            end
            table.clear(self._Drawings)
        elseif self._Gui.container then
            pcall(function()
                self._Gui.container:Destroy()
            end)
            table.clear(self._Gui)
        end
    end

    local prevUnload = Ryn.Unload
    function Ryn:Unload(...)
        WeaponVisuals:Destroy()
        return prevUnload(self, ...)
    end

    Ryn.WeaponVisuals = WeaponVisuals
    WeaponVisuals:Start()
    return WeaponVisuals
end
