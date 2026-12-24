--[[
    Ryn UI Library - Movement Feature Module (Ryn.Movement)
    10 client-side movement features:
      1. WalkSpeed Override
      2. JumpPower Override
      3. Infinite Jump
      4. Camera-Relative Fly (with Speed)
      5. Noclip
      6. BunnyHop
      7. Click-to-Teleport (raycast to mouse)
      8. SpinBot / Anti-Aim Yaw
      9. Anti-Void Recovery
     10. Desync / Last-Position Ghost Marker
]]

return function(Ryn)
    local Services = Ryn._Services
    local Players = Services.Players
    local RunService = Services.RunService
    local UserInputService = Services.UserInputService
    local LocalPlayer = Services.LocalPlayer
    local track = Ryn._Internal.track
    local RootGui = Ryn._Internal.RootGui

    local Movement = {}
    local connections = {}

    local function trackLocal(conn)
        if conn then
            table.insert(connections, conn)
            track(conn)
        end
        return conn
    end

    local State = {
        -- 1. WalkSpeed Override
        WalkSpeedEnabled = false,
        WalkSpeed = 32,

        -- CFrame Speed Strafe (bypasses WalkSpeed resets)
        CFrameSpeedEnabled = false,
        CFrameSpeed = 35,

        -- Dash / Slide Boost
        DashEnabled = false,
        DashKey = Enum.KeyCode.None,
        DashPower = 85,
        DashCooldown = 0.8,

        -- 2. JumpPower Override
        JumpPowerEnabled = false,
        JumpPower = 75,

        -- 3. Infinite Jump
        InfiniteJumpEnabled = false,

        -- 4. Camera-Relative Fly
        FlyEnabled = false,
        FlySpeed = 60,

        -- 5. Noclip
        NoclipEnabled = false,

        -- 6. CS:GO Air-Strafe BunnyHop
        BunnyHopEnabled = false,
        BunnyHopSpeed = 34,
        BunnyHopBaseSpeed = 24,
        BunnyHopMaxSpeed = 95,
        BunnyHopAirAccel = 14,
        BunnyHopStrafeGain = 1.8,
        BunnyHopJumpPower = 50,

        -- Anti-Knockback & No Fall Damage
        AntiKnockbackEnabled = false,
        MaxKnockbackSpeed = 45,
        NoFallDamageEnabled = false,

        -- 7. Click-to-Teleport
        ClickTPEnabled = false,
        ClickTPRequireCtrl = true,

        -- 8. SpinBot / Anti-Aim Yaw
        SpinBotEnabled = false,
        SpinSpeed = 25,
        SpinMode = "Spin", -- "Spin" | "Jitter"

        -- 9. Anti-Void Recovery
        AntiVoidEnabled = false,
        AntiVoidY = -100,

        -- 10. Desync / Last-Position Ghost Marker
        GhostMarkerEnabled = false,
        GhostColor = Color3.fromRGB(116, 179, 255),
        GhostTransparency = 0.5,
        GhostUpdateInterval = 0.35,

        -- 11. Low-Gravity / Moon Jump
        GravityEnabled = false,
        CustomGravity = 60,

        -- 12. Spider / Wall Climb
        SpiderEnabled = false,
        SpiderSpeed = 28,

        -- 13. Air Swim
        AirSwimEnabled = false,

        -- 14. EdgeJump
        EdgeJumpEnabled = false,

        -- 15. Blink (Anchor + Ghost Marker)
        BlinkEnabled = false,
        BlinkKey = Enum.KeyCode.None,

        -- 16. FreeCam
        FreeCamEnabled = false,
        FreeCamSpeed = 48,

        -- 17. Vehicle Speed & Fly
        VehicleSpeedEnabled = false,
        VehicleSpeed = 80,
        VehicleFlyEnabled = false,
        VehicleFlySpeed = 70,

        -- 19. Click-to-Walk & Waypoint Path Macro
        ClickWalkEnabled = false,
        PathClickAddEnabled = false,
        PathMode = "Walk", -- "Walk" | "Pathfind" | "Glide"
        PathLoop = true,
        PathPointAction = "None", -- "None" | "Jump" | "Wait 1s" | "UseTool" | "InteractPrompt"
        PathTriggerMode = "Manual", -- "Manual" | "OnRespawn" | "OnHealthBelow" | "OnInterval"
        PathTriggerHP = 40,
        PathTriggerInterval = 15,
    }

    Movement.State = State

    local origWalkSpeed = 16
    local origJumpPower = 50
    local origUseJumpPower = true
    local capturedWalk = false
    local capturedJump = false
    local wasFlying = false
    local wasSpinning = false
    local savedCollide = {} -- [BasePart] = boolean
    local lastSafeCFrame = nil
    local spinAngle = 0
    local jitterFlip = false
    local lastGhostUpdate = 0
    local lastDashTime = 0
    local ghostPart = nil
    local bhopVel = Vector3.zero
    local bhopPrevLook = nil
    local wasBhop = false
    local bhopSavedWalkSpeed = nil
    local origGravity = nil
    local spiderRayParams = RaycastParams.new()
    spiderRayParams.FilterType = Enum.RaycastFilterType.Exclude
    local lastSpiderChar = nil
    local noclipChar = nil
    local noclipParts = {}
    local noclipDescConn = nil
    local noclipRemConn = nil

    local edgeJumpRayParams = RaycastParams.new()
    edgeJumpRayParams.FilterType = Enum.RaycastFilterType.Exclude
    local edgeJumpLastChar = nil
    local edgeJumpWasGrounded = false

    local wasBlinking = false
    local blinkSavedAnchored = false
    local blinkGhostPart = nil

    local wasFreeCam = false
    local freeCamCFrame = nil
    local freeCamPitch = 0
    local freeCamYaw = 0
    local origCameraType = nil
    local origCameraSubject = nil
    local freeCamSavedAnchored = false
    local freeCamRotating = false

    local wasVehicleFlying = false
    local vehicleFlySeat = nil

    local MACRO_HZ = 30
    local MACRO_DT = 1 / MACRO_HZ
    local MACRO_MAX_FRAMES = 18000
    local macroFrames = {}
    local macroRecording = false
    local macroPlaying = false
    local macroLoop = false
    local macroRecordAccum = 0
    local macroPlayTime = 0
    local macroPrevJumpIdx = 0

    local function getCharParts()
        local char = LocalPlayer and LocalPlayer.Character
        if not char then return nil, nil, nil end
        local hum = char:FindFirstChildOfClass("Humanoid")
        local root = char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart
        return char, hum, root
    end

    local function restoreWalkSpeed(hum)
        if capturedWalk and hum then
            pcall(function() hum.WalkSpeed = origWalkSpeed end)
            capturedWalk = false
        end
    end

    local function restoreJumpPower(hum)
        if capturedJump and hum then
            pcall(function()
                hum.UseJumpPower = origUseJumpPower
                hum.JumpPower = origJumpPower
            end)
            capturedJump = false
        end
    end

    local function restoreNoclip()
        for part, canCol in pairs(savedCollide) do
            if part and part.Parent then
                pcall(function() part.CanCollide = canCol end)
            end
        end
        table.clear(savedCollide)
    end

    local function destroyGhost()
        if ghostPart then
            pcall(function() ghostPart:Destroy() end)
            ghostPart = nil
        end
    end

    local function ensureGhost()
        if ghostPart and ghostPart.Parent then
            return ghostPart
        end
        local p = Instance.new("Part")
        p.Name = "RynGhostMarker"
        p.Anchored = true
        p.CanCollide = false
        p.CanQuery = false
        p.CanTouch = false
        p.Material = Enum.Material.ForceField
        p.Size = Vector3.new(2.2, 5.2, 1.4)
        p.Color = State.GhostColor
        p.Transparency = State.GhostTransparency
        p.Parent = workspace.CurrentCamera or workspace
        ghostPart = p
        return p
    end

    function Movement:TeleportToMouse()
        local char, _, root = getCharParts()
        local cam = workspace.CurrentCamera
        if not char or not root or not cam then return false end

        local mousePos = UserInputService:GetMouseLocation()
        local ray = cam:ViewportPointToRay(mousePos.X, mousePos.Y)
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = { char }

        local hit = workspace:Raycast(ray.Origin, ray.Direction * 2500, params)
        if hit then
            root.CFrame = CFrame.new(hit.Position + Vector3.new(0, 3.2, 0)) * (root.CFrame - root.CFrame.Position)
            root.AssemblyLinearVelocity = Vector3.zero
            return true
        end
        return false
    end

    function Movement:DropGhostHere()
        local _, _, root = getCharParts()
        if not root then return end
        local g = ensureGhost()
        g.CFrame = root.CFrame
        g.Color = State.GhostColor
        g.Transparency = State.GhostTransparency
    end

    function Movement:Dash()
        local now = os.clock()
        if now - lastDashTime < State.DashCooldown then return false end
        local _, _, root = getCharParts()
        local cam = workspace.CurrentCamera
        if not root or not cam then return false end
        lastDashTime = now
        local look = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
        if look.Magnitude < 0.01 then
            look = root.CFrame.LookVector
        end
        look = look.Unit
        root.AssemblyLinearVelocity = Vector3.new(
            look.X * State.DashPower,
            math.max(root.AssemblyLinearVelocity.Y, 12),
            look.Z * State.DashPower
        )
        return true
    end

    -- Dash keybind listener
    trackLocal(UserInputService.InputBegan:Connect(function(input, gameProcessed)
        if Ryn._Unloaded or gameProcessed or not State.DashEnabled then return end
        if input.KeyCode == State.DashKey then
            Movement:Dash()
        end
    end))

    -- Blink keybind listener
    trackLocal(UserInputService.InputBegan:Connect(function(input, gameProcessed)
        if Ryn._Unloaded or gameProcessed then return end
        if State.BlinkKey ~= Enum.KeyCode.None and input.KeyCode == State.BlinkKey then
            State.BlinkEnabled = not State.BlinkEnabled
        end
    end))

    local function destroyBlinkGhost()
        if blinkGhostPart then
            pcall(function() blinkGhostPart:Destroy() end)
            blinkGhostPart = nil
        end
    end

    local function restoreBlink()
        if wasBlinking then
            wasBlinking = false
            local _, _, root = getCharParts()
            if root then
                pcall(function() root.Anchored = blinkSavedAnchored end)
            end
        end
        destroyBlinkGhost()
    end

    local function restoreFreeCam()
        if wasFreeCam then
            wasFreeCam = false
            freeCamRotating = false
            pcall(function() UserInputService.MouseBehavior = Enum.MouseBehavior.Default end)
            local cam = workspace.CurrentCamera
            local _, hum, root = getCharParts()
            if cam then
                pcall(function()
                    cam.CameraType = origCameraType or Enum.CameraType.Custom
                    if origCameraSubject and origCameraSubject.Parent then
                        cam.CameraSubject = origCameraSubject
                    elseif hum then
                        cam.CameraSubject = hum
                    end
                end)
            end
            if root then
                pcall(function() root.Anchored = freeCamSavedAnchored end)
            end
            origCameraType = nil
            origCameraSubject = nil
            freeCamCFrame = nil
        end
    end

    -- FreeCam RMB look listeners
    trackLocal(UserInputService.InputBegan:Connect(function(input, gameProcessed)
        if Ryn._Unloaded or not State.FreeCamEnabled or gameProcessed then return end
        if input.UserInputType == Enum.UserInputType.MouseButton2 then
            freeCamRotating = true
            pcall(function() UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition end)
        end
    end))

    trackLocal(UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton2 and freeCamRotating then
            freeCamRotating = false
            pcall(function() UserInputService.MouseBehavior = Enum.MouseBehavior.Default end)
        end
    end))

    trackLocal(UserInputService.InputChanged:Connect(function(input)
        if Ryn._Unloaded or not State.FreeCamEnabled or not freeCamRotating then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement then
            local sens = 0.004
            freeCamYaw -= input.Delta.X * sens
            freeCamPitch = math.clamp(freeCamPitch - input.Delta.Y * sens, -math.rad(85), math.rad(85))
        end
    end))

    trackLocal(RunService.RenderStepped:Connect(function(dt)
        if Ryn._Unloaded then return end
        local cam = workspace.CurrentCamera
        if not cam then return end

        if State.FreeCamEnabled then
            local _, _, root = getCharParts()
            if not wasFreeCam then
                wasFreeCam = true
                origCameraType = cam.CameraType
                origCameraSubject = cam.CameraSubject
                freeCamCFrame = cam.CFrame
                local rx, ry, _ = freeCamCFrame:ToOrientation()
                freeCamPitch = rx
                freeCamYaw = ry
                if root then
                    freeCamSavedAnchored = root.Anchored
                    root.Anchored = true
                else
                    freeCamSavedAnchored = false
                end
            elseif root and not root.Anchored then
                root.Anchored = true
            end

            cam.CameraType = Enum.CameraType.Scriptable
            local rot = CFrame.Angles(0, freeCamYaw, 0) * CFrame.Angles(freeCamPitch, 0, 0)
            local move = Vector3.zero
            if UserInputService:IsKeyDown(Enum.KeyCode.W) then move += rot.LookVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.S) then move -= rot.LookVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.D) then move += rot.RightVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.A) then move -= rot.RightVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.E) then move += Vector3.yAxis end
            if UserInputService:IsKeyDown(Enum.KeyCode.Q) then move -= Vector3.yAxis end
            if move.Magnitude > 0 then
                local spd = State.FreeCamSpeed or 48
                if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
                    spd *= 2
                end
                freeCamCFrame = CFrame.new(freeCamCFrame.Position + move.Unit * spd * dt) * rot
            else
                freeCamCFrame = CFrame.new(freeCamCFrame.Position) * rot
            end
            cam.CFrame = freeCamCFrame
        elseif wasFreeCam then
            restoreFreeCam()
        end
    end))

    -- 3. Infinite Jump
    trackLocal(UserInputService.JumpRequest:Connect(function()
        if Ryn._Unloaded or not State.InfiniteJumpEnabled then return end
        local _, hum = getCharParts()
        if hum and hum.Health > 0 then
            hum:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end))

    -- 7. Click-to-Teleport
    trackLocal(UserInputService.InputBegan:Connect(function(input, gameProcessed)
        if Ryn._Unloaded or gameProcessed or not State.ClickTPEnabled then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            if State.ClickTPRequireCtrl then
                local ctrlDown = UserInputService:IsKeyDown(Enum.KeyCode.LeftControl)
                    or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)
                if not ctrlDown then return end
            end
            Movement:TeleportToMouse()
        end
    end))

    local function clearNoclipCache()
        if noclipDescConn then
            pcall(function() noclipDescConn:Disconnect() end)
            noclipDescConn = nil
        end
        if noclipRemConn then
            pcall(function() noclipRemConn:Disconnect() end)
            noclipRemConn = nil
        end
        noclipChar = nil
        table.clear(noclipParts)
    end

    local function rebuildNoclipParts(char)
        clearNoclipCache()
        noclipChar = char
        if not char then return end
        for _, inst in ipairs(char:GetDescendants()) do
            if inst:IsA("BasePart") then
                table.insert(noclipParts, inst)
            end
        end
        noclipDescConn = trackLocal(char.DescendantAdded:Connect(function(inst)
            if inst:IsA("BasePart") then
                table.insert(noclipParts, inst)
            end
        end))
        noclipRemConn = trackLocal(char.DescendantRemoving:Connect(function(inst)
            if inst:IsA("BasePart") then
                local idx = table.find(noclipParts, inst)
                if idx then
                    table.remove(noclipParts, idx)
                end
                savedCollide[inst] = nil
            end
        end))
    end

    -- 5. Noclip (Stepped runs before physics)
    trackLocal(RunService.Stepped:Connect(function()
        if Ryn._Unloaded then return end
        local char = LocalPlayer and LocalPlayer.Character
        if State.NoclipEnabled and char then
            if char ~= noclipChar then
                rebuildNoclipParts(char)
            end
            for _, inst in ipairs(noclipParts) do
                if inst.Parent then
                    if savedCollide[inst] == nil then
                        savedCollide[inst] = inst.CanCollide
                    end
                    inst.CanCollide = false
                end
            end
        elseif next(savedCollide) ~= nil then
            restoreNoclip()
        end
    end))

    -- Main movement loop (Heartbeat)
    trackLocal(RunService.Heartbeat:Connect(function(dt)
        if Ryn._Unloaded then
            Movement:Destroy()
            return
        end

        local char, hum, root = getCharParts()
        if not hum or not root or hum.Health <= 0 then
            return
        end

        -- 1. WalkSpeed Override
        if State.WalkSpeedEnabled then
            if not capturedWalk then
                origWalkSpeed = hum.WalkSpeed
                capturedWalk = true
            end
            hum.WalkSpeed = State.WalkSpeed
        elseif capturedWalk then
            restoreWalkSpeed(hum)
        end

        -- 2. JumpPower Override
        if State.JumpPowerEnabled then
            if not capturedJump then
                origUseJumpPower = hum.UseJumpPower
                origJumpPower = hum.JumpPower
                capturedJump = true
            end
            hum.UseJumpPower = true
            hum.JumpPower = State.JumpPower
        elseif capturedJump then
            restoreJumpPower(hum)
        end

        -- 4. Camera-Relative Fly
        if State.FlyEnabled then
            wasFlying = true
            hum.PlatformStand = true
            local cam = workspace.CurrentCamera
            local move = Vector3.zero
            if cam then
                local cf = cam.CFrame
                if UserInputService:IsKeyDown(Enum.KeyCode.W) then move += cf.LookVector end
                if UserInputService:IsKeyDown(Enum.KeyCode.S) then move -= cf.LookVector end
                if UserInputService:IsKeyDown(Enum.KeyCode.D) then move += cf.RightVector end
                if UserInputService:IsKeyDown(Enum.KeyCode.A) then move -= cf.RightVector end
                if UserInputService:IsKeyDown(Enum.KeyCode.Space) or UserInputService:IsKeyDown(Enum.KeyCode.E) then
                    move += Vector3.yAxis
                end
                if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.Q) then
                    move -= Vector3.yAxis
                end
            end
            if move.Magnitude > 0 then
                move = move.Unit * State.FlySpeed
            end
            root.AssemblyLinearVelocity = move
        elseif wasFlying then
            wasFlying = false
            hum.PlatformStand = false
            root.AssemblyLinearVelocity = Vector3.zero
        end

        -- 6. CS:GO Air-Strafe BunnyHop (completely overrides Roblox movement)
        if State.BunnyHopEnabled and not State.FlyEnabled then
            if not wasBhop then
                wasBhop = true
                if not State.WalkSpeedEnabled then
                    bhopSavedWalkSpeed = hum.WalkSpeed
                end
                local curH = Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z)
                bhopVel = curH.Magnitude > 1 and curH or Vector3.zero
                bhopPrevLook = nil
            end
            if not State.WalkSpeedEnabled then
                if bhopSavedWalkSpeed == nil then
                    bhopSavedWalkSpeed = hum.WalkSpeed
                end
                hum.WalkSpeed = 0
            else
                bhopSavedWalkSpeed = nil
            end

            local cam = workspace.CurrentCamera
            local flatLook = cam and Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z) or Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
            if flatLook.Magnitude < 0.001 then
                flatLook = Vector3.new(0, 0, -1)
            else
                flatLook = flatLook.Unit
            end
            local flatRight = Vector3.new(-flatLook.Z, 0, flatLook.X)

            local wish = Vector3.zero
            if UserInputService:IsKeyDown(Enum.KeyCode.W) then wish += flatLook end
            if UserInputService:IsKeyDown(Enum.KeyCode.S) then wish -= flatLook end
            local strafeDir = 0
            if UserInputService:IsKeyDown(Enum.KeyCode.D) then
                wish += flatRight
                strafeDir += 1
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.A) then
                wish -= flatRight
                strafeDir -= 1
            end
            local wishDir = wish.Magnitude > 0.001 and wish.Unit or Vector3.zero

            local grounded = hum.FloorMaterial ~= Enum.Material.Air
            local spaceHeld = UserInputService:IsKeyDown(Enum.KeyCode.Space)
            local velY = root.AssemblyLinearVelocity.Y

            if grounded then
                if spaceHeld then
                    hum:ChangeState(Enum.HumanoidStateType.Jumping)
                    velY = State.BunnyHopJumpPower or 50
                    if wishDir.Magnitude > 0 and bhopVel.Magnitude < State.BunnyHopBaseSpeed then
                        bhopVel = wishDir * State.BunnyHopBaseSpeed
                    end
                else
                    local target = wishDir * (State.BunnyHopBaseSpeed or 24)
                    bhopVel = bhopVel:Lerp(target, math.clamp(dt * 12, 0, 1))
                end
            else
                -- Source-style AirAccelerate + camera-turn strafe momentum gain
                if wishDir.Magnitude > 0 then
                    local wishSpeed = math.min(State.BunnyHopBaseSpeed or 24, 30)
                    local currentSpeed = bhopVel:Dot(wishDir)
                    local addSpeed = wishSpeed - currentSpeed
                    if addSpeed > 0 then
                        local accelSpeed = math.min((State.BunnyHopAirAccel or 14) * wishSpeed * dt, addSpeed)
                        bhopVel = bhopVel + wishDir * accelSpeed
                    end

                    if bhopPrevLook and strafeDir ~= 0 then
                        local crossY = bhopPrevLook:Cross(flatLook).Y
                        local turnRate = math.asin(math.clamp(crossY, -1, 1))
                        if (turnRate * strafeDir) < -0.001 then
                            local gain = math.abs(turnRate) * (State.BunnyHopStrafeGain or 1.8) * 14
                            local newMag = math.min(bhopVel.Magnitude + gain, State.BunnyHopMaxSpeed or 95)
                            if bhopVel.Magnitude > 0.01 then
                                bhopVel = bhopVel.Unit * newMag
                            else
                                bhopVel = wishDir * newMag
                            end
                        end
                    end
                end
            end

            if bhopVel.Magnitude > (State.BunnyHopMaxSpeed or 95) then
                bhopVel = bhopVel.Unit * (State.BunnyHopMaxSpeed or 95)
            end
            bhopPrevLook = flatLook
            root.AssemblyLinearVelocity = Vector3.new(bhopVel.X, velY, bhopVel.Z)
        elseif wasBhop then
            wasBhop = false
            bhopVel = Vector3.zero
            bhopPrevLook = nil
            if not State.WalkSpeedEnabled and bhopSavedWalkSpeed then
                hum.WalkSpeed = bhopSavedWalkSpeed
            end
            bhopSavedWalkSpeed = nil
        end

        -- Anti-Knockback / Velocity Clamp
        if State.AntiKnockbackEnabled and not State.FlyEnabled and not State.BunnyHopEnabled then
            local v = root.AssemblyLinearVelocity
            local hv = Vector3.new(v.X, 0, v.Z)
            local maxK = State.MaxKnockbackSpeed or 45
            if hv.Magnitude > maxK and (os.clock() - lastDashTime > 0.45) then
                local clamped = hv.Unit * maxK
                root.AssemblyLinearVelocity = Vector3.new(clamped.X, v.Y, clamped.Z)
            end
        end

        -- No Fall Damage (clamp downward velocity)
        if State.NoFallDamageEnabled and not State.FlyEnabled then
            local v = root.AssemblyLinearVelocity
            if v.Y < -45 then
                root.AssemblyLinearVelocity = Vector3.new(v.X, -45, v.Z)
            end
        end

        -- CFrame Speed Strafe
        if State.CFrameSpeedEnabled and not State.FlyEnabled then
            local moveDir = hum.MoveDirection
            if moveDir.Magnitude > 0 then
                root.CFrame = root.CFrame + (moveDir.Unit * State.CFrameSpeed * dt)
            end
        end

        -- 8. SpinBot / Anti-Aim Yaw
        if State.SpinBotEnabled then
            wasSpinning = true
            hum.AutoRotate = false
            if State.SpinMode == "Jitter" then
                jitterFlip = not jitterFlip
                local yaw = jitterFlip and math.rad(90) or math.rad(-90)
                root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0)
            else
                spinAngle = (spinAngle + dt * State.SpinSpeed) % (math.pi * 2)
                root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, spinAngle, 0)
            end
        elseif wasSpinning then
            wasSpinning = false
            hum.AutoRotate = true
        end

        -- 9. Anti-Void Recovery
        if hum.FloorMaterial ~= Enum.Material.Air and root.Position.Y > State.AntiVoidY + 10 then
            lastSafeCFrame = root.CFrame
        end
        if State.AntiVoidEnabled and root.Position.Y < State.AntiVoidY then
            if lastSafeCFrame then
                root.CFrame = lastSafeCFrame + Vector3.new(0, 3, 0)
                root.AssemblyLinearVelocity = Vector3.zero
            end
        end

        -- 10. Desync / Last-Position Ghost Marker
        if State.GhostMarkerEnabled then
            local now = os.clock()
            if now - lastGhostUpdate >= State.GhostUpdateInterval then
                lastGhostUpdate = now
                Movement:DropGhostHere()
            end
        elseif ghostPart then
            destroyGhost()
        restoreBlink()
        restoreFreeCam()
        end

        -- 11. Low-Gravity / Moon Jump
        if State.GravityEnabled then
            if origGravity == nil then origGravity = workspace.Gravity end
            workspace.Gravity = State.CustomGravity
        elseif origGravity ~= nil then
            workspace.Gravity = origGravity
            origGravity = nil
        end

        -- 12. Spider / Wall Climb
        if State.SpiderEnabled and root and hum then
            if lastSpiderChar ~= char then
                lastSpiderChar = char
                spiderRayParams.FilterDescendantsInstances = char and { char } or {}
            end
            local hit = workspace:Raycast(root.Position, root.CFrame.LookVector * 2.6, spiderRayParams)
            if hit and hum.MoveDirection.Magnitude > 0 then
                local v = root.AssemblyLinearVelocity
                root.AssemblyLinearVelocity = Vector3.new(v.X, State.SpiderSpeed or 28, v.Z)
            end
        end

        -- 13. Air Swim
        if State.AirSwimEnabled and hum then
            hum:ChangeState(Enum.HumanoidStateType.Swimming)
        end

        -- 14. EdgeJump (raycast slightly below feet while moving)
        if State.EdgeJumpEnabled and not State.FlyEnabled and not State.FreeCamEnabled then
            if edgeJumpLastChar ~= char then
                edgeJumpLastChar = char
                edgeJumpRayParams.FilterDescendantsInstances = char and { char } or {}
                edgeJumpWasGrounded = false
            end
            local hit = workspace:Raycast(root.Position, Vector3.new(0, -3.6, 0), edgeJumpRayParams)
            local groundedNow = (hit ~= nil) or (hum.FloorMaterial ~= Enum.Material.Air)
            if edgeJumpWasGrounded and not hit and hum.FloorMaterial == Enum.Material.Air and hum.MoveDirection.Magnitude > 0.05 then
                local st = hum:GetState()
                if st ~= Enum.HumanoidStateType.Jumping and root.AssemblyLinearVelocity.Y <= 5 then
                    hum:ChangeState(Enum.HumanoidStateType.Jumping)
                end
            end
            edgeJumpWasGrounded = groundedNow
        else
            edgeJumpWasGrounded = false
        end

        -- 15. Blink (anchor root + spawn ghost marker at blink origin, release on toggle off)
        if State.BlinkEnabled then
            if not wasBlinking then
                wasBlinking = true
                blinkSavedAnchored = root.Anchored
                root.Anchored = true
                destroyBlinkGhost()
                local g = Instance.new("Part")
                g.Name = "RynBlinkMarker"
                g.Anchored = true
                g.CanCollide = false
                g.CanQuery = false
                g.CanTouch = false
                g.Material = Enum.Material.ForceField
                g.Size = Vector3.new(2.2, 5.2, 1.4)
                g.Color = State.GhostColor
                g.Transparency = State.GhostTransparency
                g.CFrame = root.CFrame
                g.Parent = workspace.CurrentCamera or workspace
                blinkGhostPart = g
            elseif not root.Anchored then
                root.Anchored = true
            end
        elseif wasBlinking then
            restoreBlink()
        end

        -- 17. Vehicle Speed & Fly
        local seat = hum.SeatPart
        local seated = seat ~= nil and seat:IsA("BasePart")
        if seated and State.VehicleFlyEnabled then
            wasVehicleFlying = true
            vehicleFlySeat = seat
            local cam = workspace.CurrentCamera
            local move = Vector3.zero
            if cam then
                local cf = cam.CFrame
                if UserInputService:IsKeyDown(Enum.KeyCode.W) then move += cf.LookVector end
                if UserInputService:IsKeyDown(Enum.KeyCode.S) then move -= cf.LookVector end
                if UserInputService:IsKeyDown(Enum.KeyCode.D) then move += cf.RightVector end
                if UserInputService:IsKeyDown(Enum.KeyCode.A) then move -= cf.RightVector end
                if UserInputService:IsKeyDown(Enum.KeyCode.Space) then move += Vector3.yAxis end
                if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl) then
                    move -= Vector3.yAxis
                end
            end
            if move.Magnitude > 0 then
                move = move.Unit * (State.VehicleFlySpeed or 70)
            end
            local gravComp = Vector3.new(0, (workspace.Gravity or 196.2) * dt, 0)
            seat.AssemblyLinearVelocity = move + gravComp
            seat.AssemblyAngularVelocity = Vector3.zero
        else
            if wasVehicleFlying then
                wasVehicleFlying = false
                if vehicleFlySeat and vehicleFlySeat.Parent then
                    pcall(function()
                        vehicleFlySeat.AssemblyLinearVelocity = Vector3.zero
                        vehicleFlySeat.AssemblyAngularVelocity = Vector3.zero
                    end)
                end
                vehicleFlySeat = nil
            end

            if seated and State.VehicleSpeedEnabled then
                local cam = workspace.CurrentCamera
                local curVel = seat.AssemblyLinearVelocity
                local horizDir = Vector3.zero
                local seatLook = Vector3.new(seat.CFrame.LookVector.X, 0, seat.CFrame.LookVector.Z)
                if seatLook.Magnitude > 0.001 then
                    seatLook = seatLook.Unit
                elseif cam then
                    local camLook = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
                    seatLook = camLook.Magnitude > 0.001 and camLook.Unit or Vector3.new(0, 0, -1)
                else
                    seatLook = Vector3.new(0, 0, -1)
                end

                if seat:IsA("VehicleSeat") then
                    local throttle = seat.ThrottleFloat
                    if math.abs(throttle) > 0.05 then
                        horizDir += seatLook * throttle
                    end
                    local steer = seat.SteerFloat
                    if math.abs(steer) > 0.05 then
                        local seatRight = Vector3.new(seat.CFrame.RightVector.X, 0, seat.CFrame.RightVector.Z)
                        if seatRight.Magnitude > 0.001 then
                            horizDir += seatRight.Unit * (steer * 0.35)
                        end
                    end
                end

                if horizDir.Magnitude < 0.05 and cam then
                    local camLook = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
                    local camRight = Vector3.new(cam.CFrame.RightVector.X, 0, cam.CFrame.RightVector.Z)
                    if camLook.Magnitude > 0.001 then camLook = camLook.Unit end
                    if camRight.Magnitude > 0.001 then camRight = camRight.Unit end
                    if UserInputService:IsKeyDown(Enum.KeyCode.W) then horizDir += camLook end
                    if UserInputService:IsKeyDown(Enum.KeyCode.S) then horizDir -= camLook end
                    if UserInputService:IsKeyDown(Enum.KeyCode.D) then horizDir += camRight end
                    if UserInputService:IsKeyDown(Enum.KeyCode.A) then horizDir -= camRight end
                end

                if horizDir.Magnitude > 0.05 then
                    local targetHoriz = horizDir.Unit * (State.VehicleSpeed or 80)
                    seat.AssemblyLinearVelocity = Vector3.new(targetHoriz.X, curVel.Y, targetHoriz.Z)
                end
            end
        end

        -- 18. Movement Macro Recorder & Player
        if macroRecording then
            macroRecordAccum += dt
            if macroRecordAccum >= MACRO_DT then
                macroRecordAccum %= MACRO_DT
                if #macroFrames < MACRO_MAX_FRAMES then
                    local st = hum:GetState()
                    local isJumping = (st == Enum.HumanoidStateType.Jumping) or UserInputService:IsKeyDown(Enum.KeyCode.Space)
                    table.insert(macroFrames, {
                        cf = root.CFrame,
                        vel = root.AssemblyLinearVelocity,
                        jump = isJumping,
                    })
                else
                    macroRecording = false
                end
            end
        elseif macroPlaying then
            local count = #macroFrames
            if count == 0 then
                Movement:StopMacro()
            elseif count == 1 then
                local f = macroFrames[1]
                root.CFrame = f.cf
                root.AssemblyLinearVelocity = f.vel
                if f.jump and macroPrevJumpIdx < 1 then
                    macroPrevJumpIdx = 1
                    hum.Jump = true
                end
                if not macroLoop then
                    Movement:StopMacro()
                end
            else
                local totalDuration = (count - 1) * MACRO_DT
                macroPlayTime += dt
                if macroPlayTime >= totalDuration then
                    if macroLoop then
                        macroPlayTime %= totalDuration
                        macroPrevJumpIdx = 0
                    else
                        local lastFrame = macroFrames[count]
                        root.CFrame = lastFrame.cf
                        root.AssemblyLinearVelocity = lastFrame.vel
                        if lastFrame.jump and macroPrevJumpIdx < count then
                            macroPrevJumpIdx = count
                            hum.Jump = true
                        end
                        Movement:StopMacro()
                    end
                end

                if macroPlaying then
                    local fIdx = (macroPlayTime / MACRO_DT) + 1
                    local idx0 = math.clamp(math.floor(fIdx), 1, count - 1)
                    local idx1 = idx0 + 1
                    local alpha = math.clamp(fIdx - idx0, 0, 1)
                    local f0 = macroFrames[idx0]
                    local f1 = macroFrames[idx1]
                    root.CFrame = f0.cf:Lerp(f1.cf, alpha)
                    root.AssemblyLinearVelocity = f0.vel:Lerp(f1.vel, alpha)
                    if f0.jump and idx0 > macroPrevJumpIdx then
                        macroPrevJumpIdx = idx0
                        hum.Jump = true
                    end
                end
            end
        end
    end))

    local waypoints = {}
    local skyPlatform = nil

    function Movement:SaveWaypoint(name)
        name = tostring(name or "wp1")
        local _, _, root = getCharParts()
        if not root then return false end
        waypoints[name] = root.CFrame
        return true
    end

    function Movement:TeleportWaypoint(name)
        name = tostring(name or "wp1")
        local cf = waypoints[name]
        local _, _, root = getCharParts()
        if cf and root then
            root.CFrame = cf + Vector3.new(0, 2, 0)
            return true
        end
        return false
    end

    function Movement:SpawnPlatform()
        local _, _, root = getCharParts()
        if not root then return false end
        if not skyPlatform or not skyPlatform.Parent then
            skyPlatform = Instance.new("Part")
            skyPlatform.Name = "RynSkyPlatform"
            skyPlatform.Anchored = true
            skyPlatform.Size = Vector3.new(10, 1, 10)
            skyPlatform.Material = Enum.Material.Neon
            skyPlatform.Color = Color3.fromRGB(242, 245, 255)
            skyPlatform.Transparency = 0.45
            skyPlatform.Parent = workspace
        end
        skyPlatform.CFrame = CFrame.new(root.Position - Vector3.new(0, 3.6, 0))
        return true
    end

    function Movement:RemovePlatform()
        if skyPlatform and skyPlatform.Parent then
            skyPlatform:Destroy()
        end
        skyPlatform = nil
    end

    function Movement:StartMacroRecord()
        Movement:StopMacro()
        table.clear(macroFrames)
        macroRecordAccum = MACRO_DT
        macroRecording = true
        return true
    end

    function Movement:StopMacroRecord()
        macroRecording = false
        macroRecordAccum = 0
        return #macroFrames
    end

    function Movement:PlayMacro(loop)
        if type(self) == "boolean" then
            loop = self
        end
        if macroRecording then
            Movement:StopMacroRecord()
        end
        if #macroFrames == 0 then
            return false
        end
        macroLoop = (loop == true)
        macroPlayTime = 0
        macroPrevJumpIdx = 0
        macroPlaying = true
        return true
    end

    function Movement:StopMacro()
        local wasPlaying = macroPlaying
        macroPlaying = false
        macroLoop = false
        macroPlayTime = 0
        macroPrevJumpIdx = 0
        if wasPlaying then
            local _, _, root = getCharParts()
            if root then
                pcall(function() root.AssemblyLinearVelocity = Vector3.zero end)
            end
        end
        return true
    end

    function Movement:ClearMacro()
        Movement:StopMacroRecord()
        Movement:StopMacro()
        table.clear(macroFrames)
        Movement:ClearPath()
        return true
    end

    function Movement:GetMacroCount()
        return #macroFrames
    end

    function Movement:IsMacroRecording()
        return macroRecording
    end

    function Movement:IsMacroPlaying()
        return macroPlaying
    end

    -- 19. Click-to-Walk & Waypoint Path Macro (with Actions & Activation Triggers)
    local PathfindingService = Services.getService("PathfindingService")
    local pathPoints = {} -- { { pos = Vector3, action = string, marker = Part } }
    local pathFolder = nil
    local pathPlaying = false
    local pathIndex = 1
    local pathWaitUntil = 0
    local pathStuckTimer = 0
    local pathLastDist = math.huge
    local pathLastInterval = 0
    local clickWalkTarget = nil

    local function ensurePathFolder()
        if pathFolder and pathFolder.Parent then return pathFolder end
        local f = Instance.new("Folder")
        f.Name = "RynMacroPathFolder"
        f.Parent = workspace.CurrentCamera or workspace
        pathFolder = f
        return f
    end

    local function createPathMarker(idx, pos, action)
        local p = Instance.new("Part")
        p.Name = "RynPathNode_" .. idx
        p.Shape = Enum.PartType.Ball
        p.Anchored = true
        p.CanCollide = false
        p.CanQuery = false
        p.CanTouch = false
        p.Material = Enum.Material.Neon
        p.Color = Color3.fromRGB(116, 179, 255)
        p.Size = Vector3.new(1.1, 1.1, 1.1)
        p.Position = pos + Vector3.new(0, 0.8, 0)
        p.Parent = ensurePathFolder()

        local bb = Instance.new("BillboardGui")
        bb.Size = UDim2.fromOffset(70, 22)
        bb.StudsOffset = Vector3.new(0, 1.4, 0)
        bb.AlwaysOnTop = true
        bb.Parent = p
        local lbl = Instance.new("TextLabel")
        lbl.BackgroundTransparency = 1
        lbl.Size = UDim2.fromScale(1, 1)
        lbl.Font = Enum.Font.Code
        lbl.TextSize = 11
        lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
        lbl.TextStrokeTransparency = 0
        lbl.Text = action ~= "None" and string.format("#%d [%s]", idx, action) or ("#" .. idx)
        lbl.Parent = bb
        return p
    end

    function Movement:AddPathPoint(pos, action)
        local act = action or State.PathPointAction or "None"
        local idx = #pathPoints + 1
        local marker = createPathMarker(idx, pos, act)
        table.insert(pathPoints, { pos = pos, action = act, marker = marker })
        return idx
    end

    function Movement:RemoveLastPathPoint()
        local last = table.remove(pathPoints)
        if last and last.marker and last.marker.Parent then
            pcall(function() last.marker:Destroy() end)
        end
    end

    function Movement:ClearPath()
        pathPlaying = false
        pathIndex = 1
        clickWalkTarget = nil
        for _, wp in ipairs(pathPoints) do
            if wp.marker and wp.marker.Parent then
                pcall(function() wp.marker:Destroy() end)
            end
        end
        table.clear(pathPoints)
        if pathFolder and pathFolder.Parent then
            pcall(function() pathFolder:Destroy() end)
            pathFolder = nil
        end
    end

    function Movement:GetPathCount()
        return #pathPoints
    end

    function Movement:PlayPath()
        if #pathPoints == 0 then return false end
        pathIndex = 1
        pathWaitUntil = 0
        pathStuckTimer = 0
        pathLastDist = math.huge
        pathPlaying = true
        return true
    end

    function Movement:StopPath()
        pathPlaying = false
        clickWalkTarget = nil
    end

    local function runWaypointAction(action, hum, root)
        if action == "Jump" and hum then
            hum.Jump = true
        elseif action == "Wait 1s" then
            pathWaitUntil = os.clock() + 1.0
        elseif action == "UseTool" and LocalPlayer and LocalPlayer.Character then
            local tool = LocalPlayer.Character:FindFirstChildOfClass("Tool")
            if tool then pcall(function() tool:Activate() end) end
        elseif action == "InteractPrompt" and root and typeof(fireproximityprompt) == "function" then
            local bestPrompt, bestD = nil, 18
            for _, desc in ipairs(workspace:GetDescendants()) do
                if desc:IsA("ProximityPrompt") and desc.Enabled then
                    local pp = desc.Parent
                    local pPos = pp and ((pp:IsA("BasePart") and pp.Position) or (pp:IsA("Model") and pp:GetPivot().Position))
                    if pPos then
                        local d = (pPos - root.Position).Magnitude
                        if d < bestD then
                            bestD = d
                            bestPrompt = desc
                        end
                    end
                end
            end
            if bestPrompt then
                pcall(fireproximityprompt, bestPrompt)
            end
        end
    end

    trackLocal(UserInputService.InputBegan:Connect(function(input, gameProcessed)
        if Ryn._Unloaded or gameProcessed or UserInputService:GetFocusedTextBox() then return end
        if not State.ClickWalkEnabled and not State.PathClickAddEnabled then return end

        if State.PathClickAddEnabled and input.UserInputType == Enum.UserInputType.MouseButton2 then
            Movement:RemoveLastPathPoint()
            return
        end
        if input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end

        local cam = workspace.CurrentCamera
        local char = LocalPlayer and LocalPlayer.Character
        if not cam or not char then return end
        local mousePos = UserInputService:GetMouseLocation()
        local ray = cam:ViewportPointToRay(mousePos.X, mousePos.Y)
        local p = RaycastParams.new()
        p.FilterType = Enum.RaycastFilterType.Exclude
        p.FilterDescendantsInstances = pathFolder and { char, pathFolder } or { char }
        local hit = workspace:Raycast(ray.Origin, ray.Direction * 1500, p)
        if not hit then return end

        if State.PathClickAddEnabled then
            local idx = Movement:AddPathPoint(hit.Position, State.PathPointAction)
            if Ryn.Notify then
                Ryn:Notify({ Title = "Path Macro", Content = "Added waypoint #" .. idx, Type = "Info", Duration = 1.2 })
            end
        elseif State.ClickWalkEnabled then
            clickWalkTarget = hit.Position
        end
    end))

    if LocalPlayer then
        trackLocal(LocalPlayer.CharacterAdded:Connect(function()
            if not Ryn._Unloaded and State.PathTriggerMode == "OnRespawn" and #pathPoints > 0 then
                task.delay(0.8, function()
                    if not Ryn._Unloaded and State.PathTriggerMode == "OnRespawn" then
                        Movement:PlayPath()
                    end
                end)
            end
        end))
    end

    trackLocal(RunService.Heartbeat:Connect(function(dt)
        if Ryn._Unloaded then return end
        local _, hum, root = getCharParts()
        if not hum or not root or hum.Health <= 0 then return end

        -- Activation triggers
        if not pathPlaying and #pathPoints > 0 then
            if State.PathTriggerMode == "OnHealthBelow" and hum.Health <= (State.PathTriggerHP or 40) then
                Movement:PlayPath()
            elseif State.PathTriggerMode == "OnInterval" then
                local now = os.clock()
                if now - pathLastInterval >= math.max(2, State.PathTriggerInterval or 15) then
                    pathLastInterval = now
                    Movement:PlayPath()
                end
            end
        end

        -- Click-to-Walk single target
        if clickWalkTarget and State.ClickWalkEnabled and not pathPlaying then
            local d = (Vector3.new(clickWalkTarget.X, root.Position.Y, clickWalkTarget.Z) - root.Position).Magnitude
            if d <= 3.5 then
                clickWalkTarget = nil
            else
                hum:MoveTo(clickWalkTarget)
            end
        end

        -- Waypoint Path Macro Runner
        if pathPlaying and #pathPoints > 0 then
            if os.clock() < pathWaitUntil then return end
            local wp = pathPoints[pathIndex]
            if not wp then
                if State.PathLoop then
                    pathIndex = 1
                else
                    pathPlaying = false
                end
                return
            end

            local flatTarget = Vector3.new(wp.pos.X, root.Position.Y, wp.pos.Z)
            local dist = (flatTarget - root.Position).Magnitude
            if dist <= 3.8 then
                runWaypointAction(wp.action, hum, root)
                pathStuckTimer = 0
                pathLastDist = math.huge
                pathIndex = pathIndex + 1
                if pathIndex > #pathPoints then
                    if State.PathLoop then
                        pathIndex = 1
                    else
                        pathPlaying = false
                    end
                end
            else
                if State.PathMode == "Glide" then
                    local step = (wp.pos + Vector3.new(0, 3, 0) - root.Position)
                    if step.Magnitude > 0.1 then
                        local spd = State.WalkSpeedEnabled and State.WalkSpeed or 32
                        root.CFrame = root.CFrame + step.Unit * math.min(step.Magnitude, spd * dt)
                        root.AssemblyLinearVelocity = Vector3.zero
                    end
                elseif State.PathMode == "Pathfind" and PathfindingService then
                    local path = PathfindingService:CreatePath({ AgentCanJump = true })
                    local ok = pcall(function() path:ComputeAsync(root.Position, wp.pos) end)
                    local wps = ok and path:GetWaypoints()
                    if wps and #wps >= 2 then
                        if wps[2].Action == Enum.PathWaypointAction.Jump then
                            hum.Jump = true
                        end
                        hum:MoveTo(wps[2].Position)
                    else
                        hum:MoveTo(wp.pos)
                    end
                else
                    hum:MoveTo(wp.pos)
                    if dist >= pathLastDist - 0.05 then
                        pathStuckTimer += dt
                        if pathStuckTimer >= 0.7 then
                            hum.Jump = true
                            pathStuckTimer = 0
                        end
                    else
                        pathStuckTimer = 0
                    end
                    pathLastDist = dist
                end
            end
        end
    end))

    if RootGui then
        trackLocal(RootGui.Destroying:Connect(function()
            Movement:Destroy()
        end))
    end

    function Movement:Set(keyOrTable, value)
        if type(keyOrTable) == "table" then
            for k, v in pairs(keyOrTable) do
                if State[k] ~= nil then
                    if type(State[k]) == "boolean" then
                        State[k] = (v == true)
                    else
                        State[k] = v
                    end
                end
            end
        elseif type(keyOrTable) == "string" and State[keyOrTable] ~= nil then
            if type(State[keyOrTable]) == "boolean" then
                State[keyOrTable] = (value == true)
            else
                State[keyOrTable] = value
            end
        end
        return self
    end

    function Movement:Get(key)
        return State[key]
    end

    function Movement:Destroy()
        clearNoclipCache()
        for _, conn in ipairs(connections) do
            pcall(function() conn:Disconnect() end)
        end
        table.clear(connections)

        local _, hum = getCharParts()
        restoreWalkSpeed(hum)
        if wasBhop and bhopSavedWalkSpeed and hum and not State.WalkSpeedEnabled then
            pcall(function() hum.WalkSpeed = bhopSavedWalkSpeed end)
        end
        wasBhop = false
        bhopSavedWalkSpeed = nil
        restoreJumpPower(hum)
        restoreNoclip()
        if hum then
            pcall(function()
                hum.PlatformStand = false
                hum.AutoRotate = true
            end)
        end
        destroyGhost()
        restoreBlink()
        restoreFreeCam()
        if wasVehicleFlying and vehicleFlySeat and vehicleFlySeat.Parent then
            pcall(function()
                vehicleFlySeat.AssemblyLinearVelocity = Vector3.zero
                vehicleFlySeat.AssemblyAngularVelocity = Vector3.zero
            end)
        end
        wasVehicleFlying = false
        vehicleFlySeat = nil
        Movement:StopMacroRecord()
        Movement:StopMacro()
        table.clear(macroFrames)
        Movement:ClearPath()
        if origGravity ~= nil then
            pcall(function() workspace.Gravity = origGravity end)
            origGravity = nil
        end
        Movement:RemovePlatform()
    end

    Ryn.Movement = Movement
    return Movement
end
