--[[
    Ryn UI Library - Aiming Feature Module
    Attaches Ryn.Aiming with Camera, Mouse, Silent, Flick, and Bezier styles,
    projectile/gravity prediction, visibility/team/forcefield filtering,
    and Drawing API + ScreenGui fallback FOV circle rendering.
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

    local Aiming = {
        Config = {
            Enabled = false,
            Style = "Camera", -- "Camera" | "Mouse" | "Silent" | "Flick" | "Bezier"
            TargetPart = "Head", -- "Head" | "UpperTorso" | "HumanoidRootPart" | "Nearest"
            Priority = "Crosshair", -- "Crosshair" | "Distance" | "Health"
            FOV = 140,
            ShowFOV = true,
            FOVColor = Color3.fromRGB(130, 175, 255),
            Smoothness = 0.25,
            Prediction = 0.13,
            ProjectileSpeed = 0,
            GravityDrop = 0,
            TeamCheck = true,
            WallCheck = true,
            ForceFieldCheck = true,
            StickyTarget = false,
            Key = Enum.UserInputType.MouseButton2,
        },
        _State = {
            Target = nil,
            TargetName = "None",
            Distance = 0,
            Part = nil,
            PartName = "None",
            AimPosition = nil,
            Active = false,
        },
        _Running = false,
        _Destroyed = false,
        _Conn = nil,
        _StickyPlayer = nil,
        _FlickState = {
            phase = "idle", -- "idle" | "snapped" | "cooldown"
            savedCFrame = nil,
            timer = 0,
        },
        _BezierState = {
            t = 0,
            target = nil,
            startLook = nil,
            controlOffset = Vector3.zero,
        },
        _FOVDrawing = nil,
        _FOVGuiFrame = nil,
        _FOVGuiStroke = nil,
    }

    local BODY_PARTS = { "Head", "UpperTorso", "Torso", "HumanoidRootPart" }

    local function getCamera()
        return workspace.CurrentCamera
    end

    local function getMouseLocation()
        return UserInputService:GetMouseLocation()
    end

    local function isKeyActive(key)
        if key == nil or key == false or key == "None" then
            return true
        end
        if typeof(key) == "string" then
            if Enum.UserInputType[key] then
                key = Enum.UserInputType[key]
            elseif Enum.KeyCode[key] then
                key = Enum.KeyCode[key]
            else
                return true
            end
        end
        if typeof(key) == "EnumItem" then
            if key.EnumType == Enum.UserInputType then
                return UserInputService:IsMouseButtonPressed(key)
            elseif key.EnumType == Enum.KeyCode then
                return UserInputService:IsKeyDown(key)
            end
        end
        return true
    end

    local function isValidCharacter(player)
        if not player or player == LocalPlayer then
            return nil, nil
        end
        if Aiming.Config.TeamCheck and LocalPlayer and player.Team ~= nil and player.Team == LocalPlayer.Team then
            return nil, nil
        end
        local character = player.Character
        if not character then
            return nil, nil
        end
        local humanoid = character:FindFirstChildOfClass("Humanoid")
        if not humanoid or humanoid.Health <= 0 then
            return nil, nil
        end
        if Aiming.Config.ForceFieldCheck and character:FindFirstChildOfClass("ForceField") then
            return nil, nil
        end
        return character, humanoid
    end

    local function resolveTargetPart(character, cam)
        local setting = Aiming.Config.TargetPart
        if setting == "Nearest" then
            local mousePos = getMouseLocation()
            local bestPart, bestDist = nil, math.huge
            for _, partName in ipairs(BODY_PARTS) do
                local p = character:FindFirstChild(partName)
                if p and p:IsA("BasePart") then
                    local screenPos, onScreen = cam:WorldToViewportPoint(p.Position)
                    if onScreen and screenPos.Z > 0 then
                        local d = (Vector2.new(screenPos.X, screenPos.Y) - mousePos).Magnitude
                        if d < bestDist then
                            bestDist = d
                            bestPart = p
                        end
                    end
                end
            end
            return bestPart or character:FindFirstChild("HumanoidRootPart")
        end

        local direct = character:FindFirstChild(setting)
        if direct and direct:IsA("BasePart") then
            return direct
        end
        if setting == "UpperTorso" then
            return character:FindFirstChild("Torso") or character:FindFirstChild("HumanoidRootPart")
        end
        return character:FindFirstChild("HumanoidRootPart") or character:FindFirstChild("Head")
    end

    function Aiming:IsVisible(origin, targetPart)
        if not targetPart then
            return false
        end
        local direction = targetPart.Position - origin
        if direction.Magnitude <= 0.001 then
            return true
        end
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.IgnoreWater = true
        if LocalPlayer and LocalPlayer.Character then
            params.FilterDescendantsInstances = { LocalPlayer.Character }
        end

        local result = workspace:Raycast(origin, direction, params)
        if not result then
            return true
        end
        return targetPart.Parent ~= nil and result.Instance:IsDescendantOf(targetPart.Parent)
    end

    function Aiming:GetPredictedPosition(part)
        if not part then
            return nil
        end
        local pos = part.Position
        local vel = part.AssemblyLinearVelocity or part.Velocity or Vector3.zero
        local cam = getCamera()
        local dist = cam and (pos - cam.CFrame.Position).Magnitude or 0

        local leadTime = self.Config.Prediction or 0
        if (self.Config.ProjectileSpeed or 0) > 0 and dist > 0 then
            leadTime = (dist / self.Config.ProjectileSpeed) + (self.Config.Prediction or 0)
        end

        local predicted = pos + vel * leadTime
        local gravity = self.Config.GravityDrop or 0
        if gravity > 0 and leadTime > 0 then
            predicted = predicted + Vector3.new(0, 0.5 * gravity * (leadTime * leadTime), 0)
        end
        return predicted
    end

    function Aiming:GetBestTarget()
        local cam = getCamera()
        if not cam then
            return nil, nil, nil, 0
        end

        local origin = cam.CFrame.Position
        local mousePos = getMouseLocation()
        local maxFOV = self.Config.FOV or 140

        local function evaluatePlayer(player)
            local character, humanoid = isValidCharacter(player)
            if not character then
                return nil
            end
            local part = resolveTargetPart(character, cam)
            if not part then
                return nil
            end
            local predicted = self:GetPredictedPosition(part) or part.Position
            local vp, onScreen = cam:WorldToViewportPoint(predicted)
            if not onScreen or vp.Z <= 0 then
                return nil
            end
            local screenPos = Vector2.new(vp.X, vp.Y)
            local fovDist = (screenPos - mousePos).Magnitude
            if fovDist > maxFOV then
                return nil
            end
            if self.Config.WallCheck and not self:IsVisible(origin, part) then
                return nil
            end
            local worldDist = (part.Position - origin).Magnitude
            local score
            if self.Config.Priority == "Distance" then
                score = worldDist
            elseif self.Config.Priority == "Health" then
                score = humanoid.Health
            else
                score = fovDist
            end
            return {
                player = player,
                part = part,
                screenPos = screenPos,
                distance = worldDist,
                score = score,
            }
        end

        if self.Config.StickyTarget and self._StickyPlayer then
            local sticky = evaluatePlayer(self._StickyPlayer)
            if sticky then
                return sticky.player, sticky.part, sticky.screenPos, sticky.distance
            end
            self._StickyPlayer = nil
        end

        local best = nil
        for _, player in ipairs(Players:GetPlayers()) do
            local candidate = evaluatePlayer(player)
            if candidate and (not best or candidate.score < best.score) then
                best = candidate
            end
        end

        if best then
            if self.Config.StickyTarget then
                self._StickyPlayer = best.player
            end
            return best.player, best.part, best.screenPos, best.distance
        end

        return nil, nil, nil, 0
    end

    function Aiming:GetState()
        return {
            Target = self._State.Target,
            TargetName = self._State.TargetName,
            Distance = self._State.Distance,
            Part = self._State.Part,
            PartName = self._State.PartName,
            AimPosition = self._State.AimPosition,
            Style = self.Config.Style,
            Active = self._State.Active,
        }
    end

    -- FOV Circle Management (Drawing API with ScreenGui pixel ring fallback)
    local function ensureFOVVisual()
        if Aiming._FOVDrawing or Aiming._FOVGuiFrame then
            return
        end
        if typeof(Drawing) == "table" or typeof(Drawing) == "function" then
            local ok, circle = pcall(Drawing.new, "Circle")
            if ok and circle then
                circle.Thickness = 1.5
                circle.NumSides = 48
                circle.Filled = false
                circle.Transparency = 1
                circle.Visible = false
                Aiming._FOVDrawing = circle
                return
            end
        end

        if RootGui and RootGui.Parent then
            local frame = create("Frame", {
                Name = "RynAimFOVRing",
                BackgroundTransparency = 1,
                AnchorPoint = Vector2.new(0.5, 0.5),
                Size = UDim2.fromOffset(280, 280),
                Visible = false,
                ZIndex = 90,
            }, RootGui)
            create("UICorner", {
                CornerRadius = UDim.new(1, 0),
            }, frame)
            local stroke = create("UIStroke", {
                Thickness = 1.5,
                Color = Aiming.Config.FOVColor,
                Transparency = 0.15,
            }, frame)
            Aiming._FOVGuiFrame = frame
            Aiming._FOVGuiStroke = stroke
        end
    end

    local function updateFOVVisual(visible)
        ensureFOVVisual()
        local mousePos = getMouseLocation()
        local radius = math.max(10, Aiming.Config.FOV or 140)
        local color = Aiming.Config.FOVColor or Color3.fromRGB(130, 175, 255)

        if Aiming._FOVDrawing then
            Aiming._FOVDrawing.Visible = visible
            Aiming._FOVDrawing.Position = mousePos
            Aiming._FOVDrawing.Radius = radius
            Aiming._FOVDrawing.Color = color
        elseif Aiming._FOVGuiFrame then
            Aiming._FOVGuiFrame.Visible = visible
            Aiming._FOVGuiFrame.Position = UDim2.fromOffset(mousePos.X, mousePos.Y)
            Aiming._FOVGuiFrame.Size = UDim2.fromOffset(radius * 2, radius * 2)
            if Aiming._FOVGuiStroke then
                Aiming._FOVGuiStroke.Color = color
            end
        end
    end

    local function computeAlpha(dt)
        local s = Aiming.Config.Smoothness or 0.25
        if s <= 0 then
            return 1
        end
        local base = s <= 1 and s or (1 / s)
        return math.clamp(1 - (1 - base) ^ (math.max(dt, 1 / 240) * 60), 0.01, 1)
    end

    local function resetFlick()
        Aiming._FlickState.phase = "idle"
        Aiming._FlickState.savedCFrame = nil
        Aiming._FlickState.timer = 0
    end

    local function resetBezier()
        Aiming._BezierState.t = 0
        Aiming._BezierState.target = nil
        Aiming._BezierState.startLook = nil
        Aiming._BezierState.controlOffset = Vector3.zero
    end

    local function applyAim(cam, targetPlayer, targetPart, aimPos, dt)
        local style = Aiming.Config.Style
        local camPos = cam.CFrame.Position
        local targetCF = CFrame.lookAt(camPos, aimPos)

        if style == "Silent" then
            return
        elseif style == "Camera" then
            local alpha = computeAlpha(dt)
            cam.CFrame = cam.CFrame:Lerp(targetCF, alpha)
        elseif style == "Mouse" then
            local vp, onScreen = cam:WorldToViewportPoint(aimPos)
            if onScreen and vp.Z > 0 then
                local mousePos = getMouseLocation()
                local alpha = computeAlpha(dt)
                local dx = (vp.X - mousePos.X) * alpha
                local dy = (vp.Y - mousePos.Y) * alpha
                if typeof(mousemoverel) == "function" then
                    mousemoverel(dx, dy)
                else
                    cam.CFrame = cam.CFrame:Lerp(targetCF, alpha)
                end
            end
        elseif style == "Flick" then
            local fs = Aiming._FlickState
            if fs.phase == "idle" then
                fs.savedCFrame = cam.CFrame
                cam.CFrame = targetCF
                fs.phase = "snapped"
                fs.timer = 0.05
            elseif fs.phase == "snapped" then
                fs.timer = fs.timer - dt
                if fs.timer <= 0 then
                    if fs.savedCFrame then
                        cam.CFrame = fs.savedCFrame
                    end
                    fs.phase = "cooldown"
                    fs.timer = 0.12
                end
            elseif fs.phase == "cooldown" then
                fs.timer = fs.timer - dt
                if fs.timer <= 0 then
                    fs.phase = "idle"
                end
            end
        elseif style == "Bezier" then
            local bz = Aiming._BezierState
            if bz.target ~= targetPlayer or not bz.startLook then
                bz.target = targetPlayer
                bz.t = 0
                bz.startLook = cam.CFrame.LookVector
                local right = cam.CFrame.RightVector
                local up = cam.CFrame.UpVector
                local side = (math.random(0, 1) == 0 and -1 or 1)
                bz.controlOffset = (right * side * 0.18) + (up * 0.1)
            end
            local speed = math.max(1.5, computeAlpha(dt) * 14)
            bz.t = math.min(1, bz.t + dt * speed)
            local u = 1 - bz.t
            local endLook = (aimPos - camPos).Unit
            local midLook = ((bz.startLook + endLook) * 0.5 + bz.controlOffset).Unit
            local curvedLook = (u * u * bz.startLook + 2 * u * bz.t * midLook + bz.t * bz.t * endLook).Unit
            cam.CFrame = CFrame.lookAt(camPos, camPos + curvedLook)
        end
    end

    local function clearState()
        Aiming._State.Target = nil
        Aiming._State.TargetName = "None"
        Aiming._State.Distance = 0
        Aiming._State.Part = nil
        Aiming._State.PartName = "None"
        Aiming._State.AimPosition = nil
        Aiming._State.Active = false
    end

    local function onRenderStep(dt)
        if Ryn._Unloaded or Aiming._Destroyed then
            Aiming:Destroy()
            return
        end

        local enabled = Aiming.Config.Enabled
        updateFOVVisual(enabled and Aiming.Config.ShowFOV)

        if not enabled then
            clearState()
            resetFlick()
            resetBezier()
            return
        end

        local cam = getCamera()
        if not cam then
            clearState()
            return
        end

        local keyHeld = isKeyActive(Aiming.Config.Key)
        if not keyHeld then
            Aiming._StickyPlayer = nil
            clearState()
            resetFlick()
            resetBezier()
            return
        end

        local targetPlayer, targetPart, _, distance = Aiming:GetBestTarget()
        if not targetPlayer or not targetPart then
            clearState()
            resetFlick()
            resetBezier()
            return
        end

        local aimPos = Aiming:GetPredictedPosition(targetPart) or targetPart.Position
        Aiming._State.Target = targetPlayer
        Aiming._State.TargetName = targetPlayer.DisplayName or targetPlayer.Name
        Aiming._State.Distance = math.floor(distance * 10 + 0.5) / 10
        Aiming._State.Part = targetPart
        Aiming._State.PartName = targetPart.Name
        Aiming._State.AimPosition = aimPos
        Aiming._State.Active = true

        applyAim(cam, targetPlayer, targetPart, aimPos, dt)
    end

    function Aiming:Start()
        if self._Destroyed or self._Running then
            return
        end
        self._Running = true
        self._Conn = track(RunService.RenderStepped:Connect(onRenderStep))
    end

    function Aiming:Stop()
        self._Running = false
        if self._Conn then
            pcall(function()
                self._Conn:Disconnect()
            end)
            self._Conn = nil
        end
        updateFOVVisual(false)
        clearState()
        resetFlick()
        resetBezier()
        self._StickyPlayer = nil
    end

    function Aiming:Destroy()
        if self._Destroyed then
            return
        end
        self:Stop()
        self._Destroyed = true
        if self._FOVDrawing then
            pcall(function()
                self._FOVDrawing:Remove()
            end)
            self._FOVDrawing = nil
        end
        if self._FOVGuiFrame then
            pcall(function()
                self._FOVGuiFrame:Destroy()
            end)
            self._FOVGuiFrame = nil
            self._FOVGuiStroke = nil
        end
    end

    local prevUnload = Ryn.Unload
    function Ryn:Unload(...)
        Aiming:Destroy()
        return prevUnload(self, ...)
    end

    Ryn.Aiming = Aiming
    Aiming:Start()
    return Aiming
end
