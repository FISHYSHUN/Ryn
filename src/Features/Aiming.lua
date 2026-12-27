--[[
    Ryn UI Library - Aiming Feature Module
    Attaches Ryn.Aiming with Camera, Mouse, Silent, Flick, and Bezier styles,
    RIVALS/Arsenal/R15/R6 hitbox resolution, auto-ballistics (ItemLibrary / Weapons),
    exponential frame-independent smoothing, snapline, optional SilentHook,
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
    local okVim, VirtualInputManager = pcall(function()
        return Services.VirtualInputManager or game:GetService("VirtualInputManager")
    end)
    if not okVim then
        VirtualInputManager = nil
    end

    local Aiming = {
        Config = {
            Enabled = false,
            Style = "Camera", -- "Camera" | "Mouse"
            TargetPart = "Head", -- "Head" | "UpperTorso" | "HumanoidRootPart" | "Nearest"
            Priority = "Crosshair", -- "Crosshair" | "Distance" | "Health"
            FOV = 140,
            ShowFOV = true,
            FOVColor = Color3.fromRGB(130, 175, 255),
            ShowSnapline = false,
            SnaplineColor = Color3.fromRGB(255, 95, 115),
            Smoothness = 0.25,
            AimOffsetX = 0,
            AimOffsetY = 0,
            Prediction = 0.13,
            ProjectileSpeed = 0,
            GravityDrop = 0,
            AutoBallistics = true,
            TeamCheck = true,
            WallCheck = true,
            ForceFieldCheck = true,
            StickyTarget = false,
            StickyBreakDist = 60,
            BoneFallbackEnabled = false,
            SilentHook = false,
            SilentHitChance = 100,
            TriggerbotEnabled = false,
            TriggerbotDelayMs = 40,
            TriggerbotRange = 500,
            AutoReloadEnabled = false,
            RecoilControlEnabled = false,
            RecoilPullY = 0,
            RecoilPullX = 0,
            ResolverEnabled = false,
            ResolverMode = "Delta", -- "Velocity" | "Delta" | "ZeroYaw"
            Key = Enum.KeyCode.None,
        },
        _ResolverHistory = {},
        _LastTriggerTime = 0,
        _LastReloadTime = 0,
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
            phase = "idle",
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
        _SnapDrawing = nil,
        _SnapGuiLine = nil,
        _HookInstalled = false,
        _OrigNamecall = nil,
        _CachedItemLibrary = nil,
        _ItemLibChecked = false,
    }

    local HEAD_PARTS = { "Head", "HitboxHead", "PhysicalHitboxHead", "HeadHB" }
    local TORSO_PARTS = { "UpperTorso", "Torso", "HitboxBody", "Hitbox", "HumanoidRootPart" }
    local ROOT_PARTS = { "HumanoidRootPart", "HitboxBody", "Hitbox", "Torso", "UpperTorso" }
    local ALL_PARTS = {
        "Head",
        "HitboxHead",
        "PhysicalHitboxHead",
        "HeadHB",
        "UpperTorso",
        "Torso",
        "HitboxBody",
        "Hitbox",
        "HumanoidRootPart",
    }

    local function getCamera()
        return workspace.CurrentCamera
    end

    local function getMouseLocation()
        return UserInputService:GetMouseLocation()
    end

    local function isKeyActive(key)
        if key == nil or key == false or key == "None" or key == Enum.KeyCode.None then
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
        -- Safe FFA/Duel team check: if either Team is nil, never filter as teammate
        if Aiming.Config.TeamCheck and LocalPlayer and LocalPlayer.Team ~= nil and player.Team ~= nil then
            if player.Team == LocalPlayer.Team then
                return nil, nil
            end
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

    local function findFirstBasePart(character, names)
        for _, partName in ipairs(names) do
            local p = character:FindFirstChild(partName)
            if p and p:IsA("BasePart") then
                return p
            end
        end
        return nil
    end

    local function resolveTargetPart(character, cam)
        local setting = Aiming.Config.TargetPart
        if setting == "Nearest" then
            local mousePos = getMouseLocation()
            local bestPart, bestDist = nil, math.huge
            for _, partName in ipairs(ALL_PARTS) do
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
            return bestPart or findFirstBasePart(character, ROOT_PARTS)
        end

        if setting == "Head" then
            return findFirstBasePart(character, HEAD_PARTS)
                or findFirstBasePart(character, TORSO_PARTS)
        elseif setting == "UpperTorso" then
            return findFirstBasePart(character, TORSO_PARTS)
                or findFirstBasePart(character, HEAD_PARTS)
        elseif setting == "HumanoidRootPart" then
            return findFirstBasePart(character, ROOT_PARTS)
                or findFirstBasePart(character, HEAD_PARTS)
        end

        local direct = character:FindFirstChild(setting)
        if direct and direct:IsA("BasePart") then
            return direct
        end
        return findFirstBasePart(character, ROOT_PARTS) or findFirstBasePart(character, HEAD_PARTS)
    end

    local function getEquippedWeaponName()
        local character = LocalPlayer and LocalPlayer.Character
        if character then
            local tool = character:FindFirstChildOfClass("Tool")
            if tool then
                return tool.Name
            end
        end
        local viewModels = workspace:FindFirstChild("ViewModels")
        if viewModels then
            local fp = viewModels:FindFirstChild("FirstPerson")
            if fp then
                for _, child in ipairs(fp:GetChildren()) do
                    if child:IsA("Model") or child:IsA("Tool") then
                        return child.Name
                    end
                end
            end
        end
        return nil
    end

    local visRayParams = RaycastParams.new()
    visRayParams.FilterType = Enum.RaycastFilterType.Exclude
    visRayParams.IgnoreWater = true
    local visExcludes = {}

    local trigRayParams = RaycastParams.new()
    trigRayParams.FilterType = Enum.RaycastFilterType.Exclude
    trigRayParams.IgnoreWater = true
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
        return a.score < b.score
    end

    local frameCounter = 0
    local cachedBallisticsFrame = -1
    local cachedBallisticsSpeed = 0
    local cachedBallisticsGravity = 0

    local function detectBallistics()
        local speed = Aiming.Config.ProjectileSpeed or 0
        local gravity = Aiming.Config.GravityDrop or 0
        if not Aiming.Config.AutoBallistics then
            return speed, gravity
        end
        if speed > 0 and gravity > 0 then
            return speed, gravity
        end
        if frameCounter > 0 and cachedBallisticsFrame == frameCounter then
            return cachedBallisticsSpeed, cachedBallisticsGravity
        end

        local weaponName = getEquippedWeaponName()
        if not weaponName then
            return speed, gravity
        end

        -- Try RIVALS ItemLibrary
        if not Aiming._ItemLibChecked then
            Aiming._ItemLibChecked = true
            local rs = game:FindFirstChildOfClass("ReplicatedStorage")
            local mods = rs and rs:FindFirstChild("Modules")
            local libMod = mods and mods:FindFirstChild("ItemLibrary")
            if libMod then
                local ok, lib = pcall(require, libMod)
                if ok and type(lib) == "table" then
                    Aiming._CachedItemLibrary = lib
                end
            end
        end

        local itemLib = Aiming._CachedItemLibrary
        if itemLib and type(itemLib.Items) == "table" then
            local item = itemLib.Items[weaponName]
            if not item then
                for k, v in pairs(itemLib.Items) do
                    if type(k) == "string" and weaponName:lower():find(k:lower(), 1, true) then
                        item = v
                        break
                    end
                end
            end
            if type(item) == "table" then
                if speed <= 0 and type(item.ProjectileSpeed) == "number" and item.ProjectileSpeed > 0 then
                    speed = item.ProjectileSpeed
                end
                if gravity <= 0 and type(item.ProjectileGravity) == "number" and item.ProjectileGravity > 0 then
                    gravity = item.ProjectileGravity
                end
            end
        end

        -- Try Arsenal ReplicatedStorage.Weapons
        if speed <= 0 then
            local rs = game:FindFirstChildOfClass("ReplicatedStorage")
            local weapons = rs and rs:FindFirstChild("Weapons")
            local wepFolder = weapons and weapons:FindFirstChild(weaponName)
            if wepFolder then
                local spdVal = wepFolder:FindFirstChild("ProjectileSpeed") or wepFolder:FindFirstChild("BulletSpeed")
                if spdVal and spdVal:IsA("ValueBase") and type(spdVal.Value) == "number" and spdVal.Value > 0 then
                    speed = spdVal.Value
                end
                local gravVal = wepFolder:FindFirstChild("Gravity") or wepFolder:FindFirstChild("ProjectileGravity")
                if gravity <= 0 and gravVal and gravVal:IsA("ValueBase") and type(gravVal.Value) == "number" and gravVal.Value > 0 then
                    gravity = gravVal.Value
                end
            end
        end

        cachedBallisticsFrame = frameCounter
        cachedBallisticsSpeed = speed
        cachedBallisticsGravity = gravity
        return speed, gravity
    end

    function Aiming:IsVisible(origin, targetPart)
        if not targetPart then
            return false
        end
        local direction = targetPart.Position - origin
        if direction.Magnitude <= 0.001 then
            return true
        end
        table.clear(visExcludes)
        if LocalPlayer and LocalPlayer.Character then
            table.insert(visExcludes, LocalPlayer.Character)
        end
        local vm = getViewModels()
        if vm then
            table.insert(visExcludes, vm)
        end
        visRayParams.FilterDescendantsInstances = visExcludes

        local result = workspace:Raycast(origin, direction, visRayParams)
        if not result then
            return true
        end
        return targetPart.Parent ~= nil and result.Instance:IsDescendantOf(targetPart.Parent)
    end

    local function resolveAntiAim(part)
        local model = part and part.Parent
        local plr = model and Players:GetPlayerFromCharacter(model)
        if not plr then
            return part.Position, (part.AssemblyLinearVelocity or part.Velocity or Vector3.zero)
        end

        local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart or part
        local now = os.clock()
        local currRootPos = root.Position
        local rec = Aiming._ResolverHistory[plr]
        local trueVel = part.AssemblyLinearVelocity or part.Velocity or Vector3.zero

        if rec then
            local dt = now - rec.lastTime
            if dt > 0.001 and dt < 0.5 then
                local rawVel = (currRootPos - rec.lastPos) / dt
                if rawVel.Magnitude <= 250 then
                    rec.avgVel = rec.avgVel:Lerp(rawVel, 0.45)
                end
            elseif dt >= 0.5 then
                rec.avgVel = Vector3.zero
            end
            rec.lastPos = currRootPos
            rec.lastTime = now
            trueVel = rec.avgVel
        else
            Aiming._ResolverHistory[plr] = {
                lastPos = currRootPos,
                lastTime = now,
                avgVel = Vector3.zero,
            }
            trueVel = Vector3.zero
        end

        local mode = Aiming.Config.ResolverMode or "Delta"
        local aimPos = part.Position
        if mode == "ZeroYaw" and root ~= part then
            aimPos = Vector3.new(currRootPos.X, part.Position.Y, currRootPos.Z)
        elseif mode == "Delta" and root ~= part then
            local horizOffset = Vector3.new(part.Position.X - currRootPos.X, 0, part.Position.Z - currRootPos.Z)
            if horizOffset.Magnitude > 1.35 then
                aimPos = Vector3.new(currRootPos.X, part.Position.Y, currRootPos.Z)
            end
        end
        return aimPos, trueVel
    end

    track(Players.PlayerRemoving:Connect(function(plr)
        Aiming._ResolverHistory[plr] = nil
    end))

    function Aiming:GetPredictedPosition(part)
        if not part then
            return nil
        end
        local pos, vel
        if self.Config.ResolverEnabled then
            pos, vel = resolveAntiAim(part)
        else
            pos = part.Position
            vel = part.AssemblyLinearVelocity or part.Velocity or Vector3.zero
        end
        local cam = getCamera()
        local dist = cam and (pos - cam.CFrame.Position).Magnitude or 0

        local projSpeed, gravity = detectBallistics()
        local leadTime = self.Config.Prediction or 0
        if projSpeed > 0 and dist > 0 then
            leadTime = (dist / projSpeed) + leadTime
        end

        local predicted = pos + vel * leadTime
        if gravity > 0 and leadTime > 0 then
            predicted = predicted + Vector3.new(0, 0.5 * gravity * (leadTime * leadTime), 0)
        end

        local ox = self.Config.AimOffsetX or 0
        local oy = self.Config.AimOffsetY or 0
        if cam and (ox ~= 0 or oy ~= 0) then
            predicted = predicted + (cam.CFrame.RightVector * ox) + (cam.CFrame.UpVector * oy)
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

        local function checkVisibility(character, part)
            if not self.Config.WallCheck then
                return part
            end
            if self:IsVisible(origin, part) then
                return part
            end
            if self.Config.BoneFallbackEnabled and self.Config.TargetPart == "Head" then
                for _, fbName in ipairs(TORSO_PARTS) do
                    local fbPart = character:FindFirstChild(fbName)
                    if fbPart and fbPart:IsA("BasePart") and self:IsVisible(origin, fbPart) then
                        return fbPart
                    end
                end
            end
            return nil
        end

        local function evaluatePlayer(player, allowStickyMargin, withWallCheck)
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
            local effectiveFOV = allowStickyMargin and (maxFOV + (self.Config.StickyBreakDist or 0)) or maxFOV
            if fovDist > effectiveFOV then
                return nil
            end
            if withWallCheck then
                part = checkVisibility(character, part)
                if not part then
                    return nil
                end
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
                character = character,
                part = part,
                screenPos = screenPos,
                distance = worldDist,
                score = score,
            }
        end

        if self.Config.StickyTarget and self._StickyPlayer then
            local sticky = evaluatePlayer(self._StickyPlayer, true, true)
            if sticky then
                return sticky.player, sticky.part, sticky.screenPos, sticky.distance
            end
            self._StickyPlayer = nil
            table.clear(self._ResolverHistory)
        end

        table.clear(aimCandidates)
        for _, player in ipairs(Players:GetPlayers()) do
            local candidate = evaluatePlayer(player, false, false)
            if candidate then
                table.insert(aimCandidates, candidate)
            end
        end

        if #aimCandidates > 1 then
            table.sort(aimCandidates, sortAimCandidates)
        end

        local best = nil
        for _, candidate in ipairs(aimCandidates) do
            local visPart = checkVisibility(candidate.character, candidate.part)
            if visPart then
                candidate.part = visPart
                best = candidate
                break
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

    -- FOV Circle & Snapline Management (Drawing API with ScreenGui fallback)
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
                if Ryn._Internal.trackDrawing then Ryn._Internal.trackDrawing(circle) end
                Aiming._FOVDrawing = circle

                local okLine, line = pcall(Drawing.new, "Line")
                if okLine and line then
                    line.Thickness = 1.5
                    line.Transparency = 0.85
                    line.Visible = false
                    if Ryn._Internal.trackDrawing then Ryn._Internal.trackDrawing(line) end
                    Aiming._SnapDrawing = line
                end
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

            local snapLine = create("Frame", {
                Name = "RynAimSnapline",
                AnchorPoint = Vector2.new(0.5, 0.5),
                BorderSizePixel = 0,
                Size = UDim2.fromOffset(2, 1.5),
                Visible = false,
                ZIndex = 89,
            }, RootGui)
            Aiming._SnapGuiLine = snapLine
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

    local function updateSnapline(visible, targetPos, cam)
        ensureFOVVisual()
        if not visible or not targetPos or not cam then
            if Aiming._SnapDrawing then
                Aiming._SnapDrawing.Visible = false
            end
            if Aiming._SnapGuiLine then
                Aiming._SnapGuiLine.Visible = false
            end
            return
        end

        local vp, onScreen = cam:WorldToViewportPoint(targetPos)
        if not onScreen or vp.Z <= 0 then
            if Aiming._SnapDrawing then Aiming._SnapDrawing.Visible = false end
            if Aiming._SnapGuiLine then Aiming._SnapGuiLine.Visible = false end
            return
        end

        local mousePos = getMouseLocation()
        local endPos = Vector2.new(vp.X, vp.Y)
        local color = Aiming.Config.SnaplineColor or Color3.fromRGB(255, 95, 115)

        if Aiming._SnapDrawing then
            Aiming._SnapDrawing.From = mousePos
            Aiming._SnapDrawing.To = endPos
            Aiming._SnapDrawing.Color = color
            Aiming._SnapDrawing.Visible = true
        elseif Aiming._SnapGuiLine then
            local delta = endPos - mousePos
            local len = delta.Magnitude
            if len < 1 then
                Aiming._SnapGuiLine.Visible = false
                return
            end
            local mid = (mousePos + endPos) * 0.5
            Aiming._SnapGuiLine.Position = UDim2.fromOffset(mid.X, mid.Y)
            Aiming._SnapGuiLine.Size = UDim2.fromOffset(len, 1.5)
            Aiming._SnapGuiLine.Rotation = math.deg(math.atan2(delta.Y, delta.X))
            Aiming._SnapGuiLine.BackgroundColor3 = color
            Aiming._SnapGuiLine.Visible = true
        end
    end

    local function ensureSilentHook()
        if Aiming._HookInstalled then
            return
        end
        -- RIVALS (GameId 6035872082) uses Luraph integrity checks on game.__namecall that break shooting if hooked
        if game and game.GameId == 6035872082 then
            return
        end
        if typeof(hookmetamethod) ~= "function"
            or typeof(getnamecallmethod) ~= "function"
            or typeof(checkcaller) ~= "function"
        then
            return
        end

        local ok = pcall(function()
            local orig
            local wrap = typeof(newcclosure) == "function" and newcclosure or function(f) return f end
            orig = hookmetamethod(game, "__namecall", wrap(function(self, ...)
                if not Aiming._Destroyed
                    and Aiming.Config.Enabled
                    and Aiming.Config.SilentHook
                    and Aiming.Config.Style == "Silent"
                    and Aiming._State.Active
                    and Aiming._State.AimPosition
                    and not checkcaller()
                    and self == workspace
                then
                    local method = getnamecallmethod()
                    if method == "Raycast" then
                        local origin, direction, params = ...
                        if typeof(origin) == "Vector3" and typeof(direction) == "Vector3" then
                            local chance = tonumber(Aiming.Config.SilentHitChance) or 100
                            if chance >= 100 or math.random(1, 100) <= chance then
                                local delta = Aiming._State.AimPosition - origin
                                if delta.Magnitude > 0.001 then
                                    local newDir = delta.Unit * direction.Magnitude
                                    return orig(self, origin, newDir, params)
                                end
                            end
                        end
                    end
                end
                return orig(self, ...)
            end))
            Aiming._OrigNamecall = orig
            Aiming._HookInstalled = true
        end)
        if not ok then
            Aiming._HookInstalled = false
        end
    end

    -- Exponential frame-independent smoothing: 1 - math.exp(-smoothSpeed * dt)
    local function computeAlpha(dt)
        local s = Aiming.Config.Smoothness or 0.25
        if s <= 0 then
            return 1
        end
        local base = s <= 1 and math.clamp(s, 0.01, 0.999) or math.clamp(1 / s, 0.01, 0.999)
        local smoothSpeed = -60 * math.log(1 - base)
        return math.clamp(1 - math.exp(-smoothSpeed * math.max(dt, 1 / 240)), 0.01, 1)
    end

    local function resetFlick(cam)
        local fs = Aiming._FlickState
        if fs.phase == "snapped" and fs.savedCFrame then
            local c = cam or getCamera()
            if c then
                c.CFrame = fs.savedCFrame
            end
        end
        fs.phase = "idle"
        fs.savedCFrame = nil
        fs.timer = 0
    end

    local function resetBezier()
        Aiming._BezierState.t = 0
        Aiming._BezierState.target = nil
        Aiming._BezierState.startLook = nil
        Aiming._BezierState.controlOffset = Vector3.zero
    end

    local function applyAim(cam, targetPlayer, aimPos, dt)
        local style = Aiming.Config.Style
        local camPos = cam.CFrame.Position
        local targetCF = CFrame.lookAt(camPos, aimPos)

        if style == "Silent" then
            if Aiming.Config.SilentHook then
                ensureSilentHook()
            end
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

    local function runTriggerbot(cam)
        if not Aiming.Config.TriggerbotEnabled or not cam then
            return
        end
        local now = os.clock()
        local delaySec = math.max(0.01, (tonumber(Aiming.Config.TriggerbotDelayMs) or 40) / 1000)
        if now - (Aiming._LastTriggerTime or 0) < delaySec then
            return
        end
        table.clear(trigExcludes)
        if LocalPlayer and LocalPlayer.Character then
            table.insert(trigExcludes, LocalPlayer.Character)
        end
        local vm = getViewModels()
        if vm then
            table.insert(trigExcludes, vm)
        end
        trigRayParams.FilterDescendantsInstances = trigExcludes

        local range = tonumber(Aiming.Config.TriggerbotRange) or 500
        local result = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * range, trigRayParams)
        if not result or not result.Instance then
            return
        end

        local model = result.Instance:FindFirstAncestorOfClass("Model")
        local hitPlayer = model and Players:GetPlayerFromCharacter(model)
        if not hitPlayer or hitPlayer == LocalPlayer then
            return
        end
        if Aiming.Config.TeamCheck and LocalPlayer and hitPlayer.Team ~= nil and hitPlayer.Team == LocalPlayer.Team then
            return
        end
        if Aiming.Config.ForceFieldCheck and model:FindFirstChildOfClass("ForceField") then
            return
        end
        local hum = model:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health <= 0 then
            return
        end

        Aiming._LastTriggerTime = now
        if typeof(mouse1click) == "function" then
            pcall(mouse1click)
        elseif typeof(mouse1press) == "function" and typeof(mouse1release) == "function" then
            pcall(mouse1press)
            task.delay(0.02, function()
                pcall(mouse1release)
            end)
        end
    end

    local AMMO_NAMES = { "Ammo", "Mag", "Clip" }

    local function getToolAmmo(tool)
        for _, name in ipairs(AMMO_NAMES) do
            local attr = tool:GetAttribute(name)
            if type(attr) == "number" then
                return attr
            end
        end
        for _, name in ipairs(AMMO_NAMES) do
            local child = tool:FindFirstChild(name, true)
            if child and child:IsA("ValueBase") and type(child.Value) == "number" then
                return child.Value
            end
        end
        return nil
    end

    local function runAutoReload()
        if not Aiming.Config.AutoReloadEnabled or not VirtualInputManager then
            return
        end
        if UserInputService:GetFocusedTextBox() then
            return
        end
        local now = os.clock()
        if now - (Aiming._LastReloadTime or 0) < 1 then
            return
        end
        local character = LocalPlayer and LocalPlayer.Character
        local tool = character and character:FindFirstChildOfClass("Tool")
        if not tool then
            return
        end
        local ammo = getToolAmmo(tool)
        if ammo ~= nil and ammo <= 0 then
            Aiming._LastReloadTime = now
            pcall(function()
                VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.R, false, game)
                task.delay(0.05, function()
                    if not Aiming._Destroyed and VirtualInputManager then
                        pcall(function()
                            VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.R, false, game)
                        end)
                    end
                end)
            end)
        end
    end

    local function runRecoilControl(cam, dt)
        if not Aiming.Config.RecoilControlEnabled or not cam then
            return
        end
        if UserInputService:GetFocusedTextBox() then
            return
        end
        if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
            return
        end
        local pullY = tonumber(Aiming.Config.RecoilPullY) or 0
        local pullX = tonumber(Aiming.Config.RecoilPullX) or 0
        if pullY == 0 and pullX == 0 then
            return
        end
        local cf = cam.CFrame
        local pos = cf.Position
        local pitch = -math.rad(pullY) * dt
        local yaw = -math.rad(pullX) * dt
        cam.CFrame = CFrame.Angles(0, yaw, 0) * (cf - pos) * CFrame.Angles(pitch, 0, 0) + pos
    end

    local function onRenderStep(dt)
        if Ryn._Unloaded or Aiming._Destroyed then
            Aiming:Destroy()
            return
        end

        frameCounter += 1
        local cam = getCamera()
        runTriggerbot(cam)
        runAutoReload()
        runRecoilControl(cam, dt)

        local enabled = Aiming.Config.Enabled
        updateFOVVisual(enabled and Aiming.Config.ShowFOV)

        if not enabled then
            updateSnapline(false)
            clearState()
            resetFlick()
            resetBezier()
            return
        end

        local cam = getCamera()
        if not cam then
            updateSnapline(false)
            clearState()
            return
        end

        local keyHeld = isKeyActive(Aiming.Config.Key)
        if not keyHeld then
            Aiming._StickyPlayer = nil
            updateSnapline(false)
            clearState()
            resetFlick(cam)
            resetBezier()
            return
        end

        local targetPlayer, targetPart, _, distance = Aiming:GetBestTarget()
        if not targetPlayer or not targetPart then
            updateSnapline(false)
            clearState()
            resetFlick(cam)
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

        updateSnapline(Aiming.Config.ShowSnapline, aimPos, cam)
        applyAim(cam, targetPlayer, aimPos, dt)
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
        updateSnapline(false)
        clearState()
        resetFlick()
        resetBezier()
        self._StickyPlayer = nil
        table.clear(self._ResolverHistory)
        self._LastTriggerTime = 0
        self._LastReloadTime = 0
    end

    function Aiming:Destroy()
        if self._Destroyed then
            return
        end
        self:Stop()
        self._Destroyed = true
        if self._FOVDrawing then
            pcall(function() self._FOVDrawing:Remove() end)
            self._FOVDrawing = nil
        end
        if self._SnapDrawing then
            pcall(function() self._SnapDrawing:Remove() end)
            self._SnapDrawing = nil
        end
        if self._FOVGuiFrame then
            pcall(function() self._FOVGuiFrame:Destroy() end)
            self._FOVGuiFrame = nil
            self._FOVGuiStroke = nil
        end
        if self._SnapGuiLine then
            pcall(function() self._SnapGuiLine:Destroy() end)
            self._SnapGuiLine = nil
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
