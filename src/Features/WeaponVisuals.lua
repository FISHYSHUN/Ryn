--[[
    Ryn UI Library - Weapon Visuals & Raycast Trajectory Module
    Attaches Ryn.WeaponVisuals: detects equipped Tool muzzle/origin,
    computes workspace:Raycast origin/endpoint/normal/hit player, and renders
    3D neon Part + BillboardGui world-space distance/trajectory visualizers
    (with Drawing API / ScreenGui 2D fallback) plus fading shot tracers.
]]

return function(Ryn)
    local Services = Ryn._Services
    local Players = Services.Players
    local RunService = Services.RunService
    local TweenService = Services.TweenService
    local ReplicatedStorage = Services.getService and Services.getService("ReplicatedStorage") or game:GetService("ReplicatedStorage")
    local ReplicatedFirst = Services.getService and Services.getService("ReplicatedFirst") or game:GetService("ReplicatedFirst")
    local LocalPlayer = Services.LocalPlayer
    local track = Ryn._Internal.track
    local create = Ryn._Internal.create
    local RootGui = Ryn._Internal.RootGui

    local ArsenalState = nil
    pcall(function()
        local client = ReplicatedFirst:FindFirstChild("Client")
        local util = client and client:FindFirstChild("Utility")
        local stateMod = util and util:FindFirstChild("State")
        if stateMod then
            ArsenalState = require(stateMod)
        end
    end)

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
            Use3DParts = true,
            MaxDistance = 500,
            DirectionMode = "Camera", -- "Camera" | "Muzzle"
            AutoDetectProjectile = true,
            ForceTrajectory = false,
            TrajectorySteps = 28,
            DefaultProjectileSpeed = 180,
            Gravity = nil, -- nil = workspace.Gravity
            ShowOrigin = true,
            ShowRay = true,
            ShowEndpoint = true,
            ShowNormal = true,
            ShowDistance = true,
            ShowSpreadCone = false,
            SpreadAngle = 3,
            ShowRicochet = false,
            RicochetLength = 60,
            TracerDuration = 0.35,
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
        _UseDrawing = nil,
        _Drawings = {},
        _Gui = {},
        _Folder3D = nil,
        _Parts3D = {},
        _TrajectoryParts = {},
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

    local function findMuzzleOrigin(character)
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

        local cam = getCamera()
        if cam then
            local arms = cam:FindFirstChild("Arms")
            if arms then
                local cf, src = searchContainerForMuzzle(arms, "Arms")
                if cf then
                    return cf, src, arms
                end
            end
        end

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

    local function detectWeaponBallistics(character, tool)
        local gunObj = nil
        local wepName = nil

        if ArsenalState and ArsenalState.gun then
            gunObj = ArsenalState.gun
            wepName = gunObj.Name
        elseif character then
            local eq = character:FindFirstChild("EquippedWep")
            if eq and eq:IsA("StringValue") and eq.Value ~= "" then
                wepName = eq.Value
                local weps = ReplicatedStorage:FindFirstChild("Weapons")
                gunObj = weps and weps:FindFirstChild(wepName) or nil
            end
        end

        if not gunObj and tool then
            gunObj = tool
            wepName = tool.Name
        end

        local isProjectile = false
        local speed = WeaponVisuals.Config.DefaultProjectileSpeed or 180
        if gunObj then
            if gunObj:FindFirstChild("Projectile") ~= nil or gunObj:GetAttribute("Projectile") == true then
                isProjectile = true
            end
            local speedVal = gunObj:FindFirstChild("Speed")
            if speedVal and speedVal:IsA("ValueBase") and tonumber(speedVal.Value) then
                local raw = tonumber(speedVal.Value)
                speed = raw > 400 and (raw * 0.07) or raw
            end
        end

        if WeaponVisuals.Config.ForceTrajectory then
            isProjectile = true
        elseif not WeaponVisuals.Config.AutoDetectProjectile then
            isProjectile = false
        end

        return isProjectile, math.max(10, speed), wepName or "Weapon"
    end

    function WeaponVisuals:GetOriginAndEndpoint()
        local cam = getCamera()
        if not cam then
            return nil
        end

        local character = LocalPlayer and LocalPlayer.Character
        local muzzleCF, originSource, tool = findMuzzleOrigin(character)
        if not muzzleCF and ArsenalState and typeof(ArsenalState.flashcf) == "CFrame" and ArsenalState.flashcf ~= CFrame.identity then
            muzzleCF = cam.CFrame * ArsenalState.flashcf
            originSource = "Arsenal.flashcf"
        end
        local origin = muzzleCF and muzzleCF.Position or (cam.CFrame.Position + cam.CFrame.LookVector * 1.2)

        local maxDist = math.max(1, self.Config.MaxDistance or 500)
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.IgnoreWater = true
        local excludes = { cam }
        if character then
            table.insert(excludes, character)
        end
        if self._Folder3D then
            table.insert(excludes, self._Folder3D)
        end
        params.FilterDescendantsInstances = excludes

        local direction
        if self.Config.DirectionMode == "Muzzle" and muzzleCF then
            direction = muzzleCF.LookVector
        else
            local camRay = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * maxDist, params)
            local camTarget = camRay and camRay.Position or (cam.CFrame.Position + cam.CFrame.LookVector * maxDist)
            local delta = camTarget - origin
            direction = delta.Magnitude > 0.001 and delta.Unit or cam.CFrame.LookVector
        end

        local isProjectile, projSpeed, wepName = detectWeaponBallistics(character, tool)
        local gravity = self.Config.Gravity or workspace.Gravity or 196.2
        local segments = {}
        local endpoint, normal, hitInstance, hitPlayer
        local totalDistance = 0

        if isProjectile then
            local steps = math.clamp(self.Config.TrajectorySteps or 28, 6, 48)
            local totalTime = maxDist / projSpeed
            local dt = totalTime / steps
            local pos = origin
            local vel = direction * projSpeed
            local gVec = Vector3.new(0, -gravity, 0)

            for _ = 1, steps do
                local nextPos = pos + vel * dt + 0.5 * gVec * dt * dt
                local stepDelta = nextPos - pos
                local stepRay = workspace:Raycast(pos, stepDelta, params)
                if stepRay then
                    table.insert(segments, { pos, stepRay.Position })
                    totalDistance += (stepRay.Position - pos).Magnitude
                    endpoint = stepRay.Position
                    normal = stepRay.Normal
                    hitInstance = stepRay.Instance
                    hitPlayer = resolveHitPlayer(hitInstance)
                    break
                else
                    table.insert(segments, { pos, nextPos })
                    totalDistance += stepDelta.Magnitude
                    pos = nextPos
                    vel = vel + gVec * dt
                end
            end

            if not endpoint then
                endpoint = pos
                normal = -vel.Unit
            end
        else
            local rayResult = workspace:Raycast(origin, direction * maxDist, params)
            endpoint = rayResult and rayResult.Position or (origin + direction * maxDist)
            normal = rayResult and rayResult.Normal or -direction
            totalDistance = (endpoint - origin).Magnitude
            hitInstance = rayResult and rayResult.Instance or nil
            hitPlayer = resolveHitPlayer(hitInstance)
            table.insert(segments, { origin, endpoint })
        end

        local result = {
            Origin = origin,
            Endpoint = endpoint,
            Normal = normal,
            Distance = totalDistance,
            HitInstance = hitInstance,
            HitPlayer = hitPlayer,
            Direction = direction,
            OriginSource = originSource,
            Tool = tool,
            WeaponName = wepName,
            IsProjectile = isProjectile,
            ProjectileSpeed = projSpeed,
            Gravity = gravity,
            Segments = segments,
        }
        self._LastResult = result
        return result
    end

    -- 3D Neon Part + BillboardGui Visualizer
    local function createNeonPart(name, size, parent)
        local part = Instance.new("Part")
        part.Name = name
        part.Anchored = true
        part.CanCollide = false
        part.CanQuery = false
        part.CanTouch = false
        part.CastShadow = false
        part.Material = Enum.Material.Neon
        part.Size = size
        part.Transparency = 1
        part.Parent = parent
        return part
    end

    local function ensure3DVisuals()
        local cam = getCamera()
        if not cam then
            return nil
        end

        if WeaponVisuals._Folder3D and WeaponVisuals._Folder3D.Parent then
            if WeaponVisuals._Folder3D.Parent ~= cam then
                WeaponVisuals._Folder3D.Parent = cam
            end
            return WeaponVisuals._Folder3D
        end

        local folder = Instance.new("Folder")
        folder.Name = "RynWeaponVisuals3D"
        folder.Parent = cam

        local originPart = createNeonPart("OriginPart", Vector3.new(0.22, 0.22, 0.22), folder)
        local rayPart = createNeonPart("RayPart", Vector3.new(0.06, 0.06, 1), folder)
        local endpointPart = createNeonPart("EndpointPart", Vector3.new(0.34, 0.34, 0.34), folder)
        local normalPart = createNeonPart("NormalPart", Vector3.new(0.05, 0.05, 2.2), folder)
        local ricochetPart = createNeonPart("RicochetPart", Vector3.new(0.04, 0.04, 1), folder)

        local billboard = Instance.new("BillboardGui")
        billboard.Name = "DistanceBillboard"
        billboard.AlwaysOnTop = true
        billboard.Size = UDim2.fromOffset(180, 26)
        billboard.StudsOffset = Vector3.new(0, 1.5, 0)
        billboard.Enabled = false
        billboard.Adornee = endpointPart
        billboard.Parent = endpointPart

        local distLabel = Instance.new("TextLabel")
        distLabel.Name = "DistanceLabel"
        distLabel.BackgroundTransparency = 1
        distLabel.Size = UDim2.fromScale(1, 1)
        distLabel.Font = Enum.Font.Code
        distLabel.Text = ""
        distLabel.TextSize = 13
        distLabel.TextStrokeTransparency = 0.15
        distLabel.TextColor3 = Color3.new(1, 1, 1)
        distLabel.Parent = billboard

        WeaponVisuals._Folder3D = folder
        WeaponVisuals._Parts3D = {
            originPart = originPart,
            rayPart = rayPart,
            endpointPart = endpointPart,
            normalPart = normalPart,
            ricochetPart = ricochetPart,
            billboard = billboard,
            distLabel = distLabel,
        }
        return folder
    end

    local function hide3DVisuals()
        local p = WeaponVisuals._Parts3D
        if p.originPart then p.originPart.Transparency = 1 end
        if p.rayPart then p.rayPart.Transparency = 1 end
        if p.endpointPart then p.endpointPart.Transparency = 1 end
        if p.normalPart then p.normalPart.Transparency = 1 end
        if p.ricochetPart then p.ricochetPart.Transparency = 1 end
        if p.billboard then p.billboard.Enabled = false end
        for _, seg in ipairs(WeaponVisuals._TrajectoryParts) do
            if seg and seg.Parent then
                seg.Transparency = 1
            end
        end
    end

    function WeaponVisuals:SpawnTracer(origin, endpoint, hitPlayer)
        if self._Destroyed then
            return nil
        end
        if not origin or not endpoint then
            local data = self._LastResult or self:GetOriginAndEndpoint()
            if not data then
                return nil
            end
            origin = origin or data.Origin
            endpoint = endpoint or data.Endpoint
            if hitPlayer == nil then
                hitPlayer = data.HitPlayer
            end
        end

        local dist = (endpoint - origin).Magnitude
        if dist < 0.05 then
            return nil
        end

        local folder = ensure3DVisuals()
        if not folder then
            return nil
        end

        local cfg = self.Config
        local color = hitPlayer and cfg.HitPlayerColor or cfg.MissColor
        local duration = math.max(0.05, cfg.TracerDuration or 0.35)

        local tracer = createNeonPart("ShotTracer", Vector3.new(0.07, 0.07, dist), folder)
        tracer.Color = color
        tracer.Transparency = 0.1
        tracer.CFrame = CFrame.lookAt((origin + endpoint) * 0.5, endpoint)

        local tween = TweenService:Create(
            tracer,
            TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
            { Transparency = 1 }
        )
        tween.Completed:Connect(function()
            if tracer and tracer.Parent then
                tracer:Destroy()
            end
        end)
        tween:Play()

        task.delay(duration + 0.1, function()
            if tracer and tracer.Parent then
                tracer:Destroy()
            end
        end)

        return tracer
    end

    -- Drawing & ScreenGui 2D Fallback Visual Pool
    local function newDrawing(kind, props)
        local obj = Drawing.new(kind)
        for k, v in pairs(props) do
            obj[k] = v
        end
        return obj
    end

    local function ensure2DVisuals()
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

    local function hide2DVisuals()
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

    local function hideAllVisuals()
        hide3DVisuals()
        hide2DVisuals()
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

    local function update3DVisuals(cam, data, rayColor, distText)
        ensure3DVisuals()
        local p = WeaponVisuals._Parts3D
        local cfg = WeaponVisuals.Config
        if not p.originPart then
            return
        end

        if cfg.ShowOrigin then
            p.originPart.CFrame = CFrame.new(data.Origin)
            p.originPart.Color = cfg.OriginColor
            p.originPart.Transparency = 0.15
        else
            p.originPart.Transparency = 1
        end

        if cfg.ShowRay and data.Segments and #data.Segments > 1 then
            p.rayPart.Transparency = 1
            local folder = WeaponVisuals._Folder3D
            for i, seg in ipairs(data.Segments) do
                local a, b = seg[1], seg[2]
                local segLen = (b - a).Magnitude
                local part = WeaponVisuals._TrajectoryParts[i]
                if not part or not part.Parent then
                    part = createNeonPart("TrajSeg_" .. i, Vector3.new(0.06, 0.06, 1), folder)
                    WeaponVisuals._TrajectoryParts[i] = part
                end
                if segLen > 0.02 then
                    part.Size = Vector3.new(0.06, 0.06, segLen)
                    part.CFrame = CFrame.lookAt((a + b) * 0.5, b)
                    part.Color = rayColor
                    part.Transparency = 0.2
                else
                    part.Transparency = 1
                end
            end
            for i = #data.Segments + 1, #WeaponVisuals._TrajectoryParts do
                local part = WeaponVisuals._TrajectoryParts[i]
                if part and part.Parent then
                    part.Transparency = 1
                end
            end
        elseif cfg.ShowRay and data.Distance > 0.05 then
            for _, seg in ipairs(WeaponVisuals._TrajectoryParts) do
                if seg and seg.Parent then seg.Transparency = 1 end
            end
            p.rayPart.Size = Vector3.new(0.06, 0.06, math.max(0.05, data.Distance))
            p.rayPart.CFrame = CFrame.lookAt((data.Origin + data.Endpoint) * 0.5, data.Endpoint)
            p.rayPart.Color = rayColor
            p.rayPart.Transparency = 0.2
        else
            p.rayPart.Transparency = 1
            for _, seg in ipairs(WeaponVisuals._TrajectoryParts) do
                if seg and seg.Parent then seg.Transparency = 1 end
            end
        end

        if cfg.ShowEndpoint then
            p.endpointPart.CFrame = CFrame.new(data.Endpoint)
            p.endpointPart.Color = rayColor
            p.endpointPart.Transparency = 0.1
        else
            p.endpointPart.Transparency = 1
        end

        if cfg.ShowNormal and data.HitInstance and data.Normal.Magnitude > 0.01 then
            local nDir = data.Normal.Unit
            p.normalPart.CFrame = CFrame.lookAt(data.Endpoint, data.Endpoint + nDir) * CFrame.new(0, 0, -1.1)
            p.normalPart.Color = cfg.NormalColor
            p.normalPart.Transparency = 0.15
        else
            p.normalPart.Transparency = 1
        end

        if cfg.ShowRicochet and data.HitInstance and data.Normal.Magnitude > 0.01 then
            local reflectDir = (data.Direction - 2 * data.Direction:Dot(data.Normal) * data.Normal).Unit
            local ricLen = math.max(1, cfg.RicochetLength or 60)
            local ricEnd = data.Endpoint + reflectDir * ricLen
            p.ricochetPart.Size = Vector3.new(0.04, 0.04, ricLen)
            p.ricochetPart.CFrame = CFrame.lookAt((data.Endpoint + ricEnd) * 0.5, ricEnd)
            p.ricochetPart.Color = cfg.RicochetColor
            p.ricochetPart.Transparency = 0.25
        else
            p.ricochetPart.Transparency = 1
        end

        if cfg.ShowDistance then
            p.billboard.Enabled = true
            p.distLabel.Text = distText
            p.distLabel.TextColor3 = rayColor
        else
            p.billboard.Enabled = false
        end

        -- Keep optional 2D spread cone ring in sync if enabled
        if cfg.ShowSpreadCone then
            ensure2DVisuals()
            local e2d = projectPoint(cam, data.Endpoint)
            local coneRadiusPx = 0
            if e2d then
                local spreadRad = math.rad(math.max(0.1, cfg.SpreadAngle or 3))
                local worldRadius = math.tan(spreadRad) * math.max(1, data.Distance)
                local edge2d = projectPoint(cam, data.Endpoint + cam.CFrame.RightVector * worldRadius)
                if edge2d then
                    coneRadiusPx = math.clamp((edge2d - e2d).Magnitude, 4, 220)
                end
            end
            if WeaponVisuals._UseDrawing and WeaponVisuals._Drawings.coneCircle then
                local c = WeaponVisuals._Drawings.coneCircle
                c.Visible = e2d ~= nil and coneRadiusPx > 0
                if c.Visible then
                    c.Position = e2d
                    c.Radius = coneRadiusPx
                    c.Color = cfg.ConeColor
                end
            elseif WeaponVisuals._Gui.coneCircle then
                local c = WeaponVisuals._Gui.coneCircle
                c.Visible = e2d ~= nil and coneRadiusPx > 0
                if c.Visible then
                    c.Position = UDim2.fromOffset(e2d.X, e2d.Y)
                    c.Size = UDim2.fromOffset(coneRadiusPx * 2, coneRadiusPx * 2)
                    WeaponVisuals._Gui.coneStroke.Color = cfg.ConeColor
                end
            end
        else
            hide2DVisuals()
        end
    end

    local function update2DVisuals(cam, data, rayColor, distText)
        ensure2DVisuals()
        hide3DVisuals()
        local cfg = WeaponVisuals.Config

        local o2d = projectPoint(cam, data.Origin)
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
    end

    local function onRenderStep()
        if Ryn._Unloaded or WeaponVisuals._Destroyed then
            WeaponVisuals:Destroy()
            return
        end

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

        local distText = string.format("%.1f studs", data.Distance)
        if data.HitPlayer then
            distText = distText .. " [" .. (data.HitPlayer.DisplayName or data.HitPlayer.Name) .. "]"
        end

        if cfg.Use3DParts then
            update3DVisuals(cam, data, rayColor, distText)
        else
            update2DVisuals(cam, data, rayColor, distText)
        end
    end

    function WeaponVisuals:Start()
        if self._Destroyed or self._Running then
            return
        end
        self._Running = true
        self._Conn = track(RunService.RenderStepped:Connect(onRenderStep))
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
        if self._Folder3D then
            pcall(function()
                self._Folder3D:Destroy()
            end)
            self._Folder3D = nil
            table.clear(self._Parts3D)
        end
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
