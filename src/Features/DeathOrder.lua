--[[
    Ryn UI Library - Death Order Game Module (Ryn.DeathOrder)
    Tailored to Death Order Game (GameId 6324644175 / PlaceId 97367341645905).
    Provides 2D corner-edge ESP for BearTraps and Armed/Bomb players,
    Anti-BearTrap (CanTouch = false), Simon Says command parser/notifier,
    InstantInteract, AutoSprint, NoCameraShake, and Cell/Obby teleports.
]]

return function(Ryn)
    local Services = Ryn._Services
    local Players = Services.Players
    local RunService = Services.RunService
    local LocalPlayer = Services.LocalPlayer
    local track = Ryn._Internal.track
    local RootGui = Ryn._Internal.RootGui

    local DeathOrder = {}
    local connections = {}

    local function trackLocal(conn)
        if conn then
            table.insert(connections, conn)
            track(conn)
        end
        return conn
    end

    local Config = {
        BearTrapESP = false,
        AntiBearTrap = false,
        KillHazardESP = false,
        AntiKillParts = false,
        SafeAndSurvivalESP = false,
        ThreatESP = false,
        PlayerLivesESP = false,
        SimonAlert = false,
        InstantInteract = false,
        AutoSprint = false,
        NoShakeAndHurt = false,
        TrapColor = Color3.fromRGB(255, 165, 65),
        KillColor = Color3.fromRGB(255, 64, 82),
        SafeColor = Color3.fromRGB(92, 230, 145),
        ThreatColor = Color3.fromRGB(255, 78, 96),
        LivesColor = Color3.fromRGB(110, 195, 255),
    }

    DeathOrder.Config = Config

    local HAS_DRAWING = (typeof(Drawing) == "table" or typeof(Drawing) == "function")
    local EspFolder = Instance.new("Folder")
    EspFolder.Name = "RynDeathOrder2D"
    EspFolder.Parent = RootGui

    local espObjects = {}
    local trapBackups = {}
    local killPartBackups = {}
    local promptBackups = {}
    local cachedPrompts = {}
    local cachedSimonLabels = {}
    local lastSimonText = ""

    local function safeRemove(obj)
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
                for _, ln in ipairs(rec.Corners) do safeRemove(ln) end
            end
            safeRemove(rec.Label)
            if rec.GuiCorners then
                for _, bar in ipairs(rec.GuiCorners) do pcall(function() bar:Destroy() end) end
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

    local function getBounds(target)
        if target:IsA("Model") then
            local ok, cf, size = pcall(function() return target:GetBoundingBox() end)
            if ok and cf and size then
                return cf.Position, math.max(1.2, size.Y), math.max(1.2, math.max(size.X, size.Z))
            end
            local p = target.PrimaryPart or target:FindFirstChildWhichIsA("BasePart", true)
            if p then return p.Position, math.max(1.5, p.Size.Y), math.max(1.5, p.Size.X) end
        elseif target:IsA("BasePart") then
            return target.Position, math.max(1.2, target.Size.Y), math.max(1.2, target.Size.X)
        end
        return nil, nil, nil
    end

    local function ensureCornerEsp(target, color, labelText, cam)
        if not target or not target.Parent or not cam then return end
        local pos, height3D, width3D = getBounds(target)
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
                    rec.Corners = corners
                    rec.Label = txt
                else
                    for _, ln in ipairs(corners) do safeRemove(ln) end
                    safeRemove(txt)
                    rec.UsingDrawing = false
                end
            end
            if not rec.UsingDrawing then
                local gc = {}
                for i = 1, 8 do
                    local bar = Instance.new("Frame")
                    bar.BorderSizePixel = 0
                    bar.Visible = false
                    bar.Parent = EspFolder
                    gc[i] = bar
                end
                rec.GuiCorners = gc
                local lbl = Instance.new("TextLabel")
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
            if rec.Corners then for _, ln in ipairs(rec.Corners) do ln.Visible = false end end
            if rec.Label then rec.Label.Visible = false end
            if rec.GuiCorners then for _, bar in ipairs(rec.GuiCorners) do bar.Visible = false end end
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
            c[1].From = Vector2.new(x0, y0); c[1].To = Vector2.new(x0 + edgeLen, y0)
            c[2].From = Vector2.new(x0, y0); c[2].To = Vector2.new(x0, y0 + edgeLen)
            c[3].From = Vector2.new(x1, y0); c[3].To = Vector2.new(x1 - edgeLen, y0)
            c[4].From = Vector2.new(x1, y0); c[4].To = Vector2.new(x1, y0 + edgeLen)
            c[5].From = Vector2.new(x0, y1); c[5].To = Vector2.new(x0 + edgeLen, y1)
            c[6].From = Vector2.new(x0, y1); c[6].To = Vector2.new(x0, y1 - edgeLen)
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
                { x0, y0, edgeLen, t }, { x0, y0, t, edgeLen },
                { x1 - edgeLen, y0, edgeLen, t }, { x1 - t, y0, t, edgeLen },
                { x0, y1 - t, edgeLen, t }, { x0, y1 - edgeLen, t, edgeLen },
                { x1 - edgeLen, y1 - t, edgeLen, t }, { x1 - t, y1 - edgeLen, t, edgeLen },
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

    local function isThreatTool(toolName)
        local n = string.lower(tostring(toolName or ""))
        return n:find("knife") ~= nil
            or n:find("sword") ~= nil
            or n:find("pistol") ~= nil
            or n:find("gun") ~= nil
            or n:find("bomb") ~= nil
            or n:find("taser") ~= nil
    end

    local function applyTraps()
        for _, child in ipairs(workspace:GetChildren()) do
            if child:IsA("Model") and child.Name:find("BearTrap_") then
                for _, d in ipairs(child:GetDescendants()) do
                    if d:IsA("BasePart") then
                        if Config.AntiBearTrap then
                            if trapBackups[d] == nil then
                                trapBackups[d] = d.CanTouch
                            end
                            d.CanTouch = false
                        elseif trapBackups[d] ~= nil then
                            d.CanTouch = trapBackups[d]
                            trapBackups[d] = nil
                        end
                    end
                end
            end
        end
    end

    local function isKillPart(inst)
        if not inst or not inst:IsA("BasePart") then return false end
        local n = string.lower(inst.Name)
        if n:find("killpart") or n:find("lava") or n:find("laser") then
            return true
        end
        local p = inst.Parent
        if p and string.lower(p.Name) == "killparts" then
            return true
        end
        return false
    end

    local function applyKillParts()
        for _, d in ipairs(workspace:GetDescendants()) do
            if isKillPart(d) then
                if Config.AntiKillParts then
                    if killPartBackups[d] == nil then
                        killPartBackups[d] = d.CanTouch
                    end
                    d.CanTouch = false
                elseif killPartBackups[d] ~= nil then
                    d.CanTouch = killPartBackups[d]
                    killPartBackups[d] = nil
                end
            end
        end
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

    function DeathOrder:TeleportToAssignedCell()
        local cellNum = LocalPlayer and LocalPlayer:GetAttribute("AssignedCell")
        local char = LocalPlayer and LocalPlayer.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not root or not cellNum then return false end

        local targetName = "Cell" .. tostring(cellNum)
        for _, d in ipairs(workspace:GetDescendants()) do
            if (d.Name == targetName or d.Name == tostring(cellNum)) and (d:IsA("BasePart") or d:IsA("Model")) then
                local p = d:IsA("BasePart") and d or (d.PrimaryPart or d:FindFirstChildWhichIsA("BasePart", true))
                if p then
                    root.CFrame = p.CFrame + Vector3.new(0, 4, 0)
                    return true
                end
            end
        end
        return false
    end

    function DeathOrder:TeleportToObbyEnd()
        local obby = workspace:FindFirstChild("Obby")
        local char = LocalPlayer and LocalPlayer.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not obby or not root then return false end

        local best = nil
        for _, d in ipairs(obby:GetDescendants()) do
            if d:IsA("BasePart") then
                local n = string.lower(d.Name)
                if n:find("finish") or n:find("end") or n:find("win") or n:find("goal") then
                    best = d
                    break
                end
            end
        end
        if best then
            root.CFrame = best.CFrame + Vector3.new(0, 4, 0)
            return true
        end
        return false
    end

    function DeathOrder:Set(key, val)
        if Config[key] ~= nil then
            Config[key] = val
            self:Apply()
        end
        return self
    end

    function DeathOrder:Apply()
        applyTraps()
        applyKillParts()
        for _, d in ipairs(workspace:GetDescendants()) do
            if d:IsA("ProximityPrompt") then
                applyPrompt(d)
            end
        end
        if LocalPlayer then
            if Config.AutoSprint then
                LocalPlayer:SetAttribute("AutoSprint", true)
            end
            if Config.NoShakeAndHurt then
                LocalPlayer:SetAttribute("DisableCameraShake", true)
                LocalPlayer:SetAttribute("DisableHurtScreen", true)
            end
        end
        if not (Config.BearTrapESP or Config.KillHazardESP or Config.SafeAndSurvivalESP or Config.ThreatESP or Config.PlayerLivesESP) then
            clearAllEsp()
        end
        return self
    end

    local lastSimonCheck = 0
    local function onRenderStep()
        local cam = workspace.CurrentCamera
        if not cam then return end

        local anyEsp = Config.BearTrapESP or Config.KillHazardESP or Config.SafeAndSurvivalESP or Config.ThreatESP or Config.PlayerLivesESP
        if anyEsp then
            local activeSet = {}

            if Config.BearTrapESP then
                for _, child in ipairs(workspace:GetChildren()) do
                    if child:IsA("Model") and child.Name:find("BearTrap_") then
                        activeSet[child] = true
                        ensureCornerEsp(child, Config.TrapColor, "[KILL: BEAR TRAP]", cam)
                    end
                end
            end

            if Config.KillHazardESP then
                local obby = workspace:FindFirstChild("Obby")
                local kpFolder = obby and obby:FindFirstChild("KillParts")
                if kpFolder then
                    for _, part in ipairs(kpFolder:GetChildren()) do
                        if part:IsA("BasePart") and (cam.CFrame.Position - part.Position).Magnitude <= 140 then
                            activeSet[part] = true
                            ensureCornerEsp(part, Config.KillColor, "[KILL BRICK]", cam)
                        end
                    end
                end
            end

            if Config.SafeAndSurvivalESP then
                local obby = workspace:FindFirstChild("Obby")
                if obby then
                    for _, name in ipairs({ "Finish", "Checkpoint", "Checkpoint2", "Checkpoint3" }) do
                        local p = obby:FindFirstChild(name)
                        if p and p:IsA("BasePart") then
                            activeSet[p] = true
                            local tag = (name == "Finish") and "[LIVE: FINISH]" or "[SAFE: CHECKPOINT]"
                            ensureCornerEsp(p, Config.SafeColor, tag, cam)
                        end
                    end
                end
                local cellNum = LocalPlayer and LocalPlayer:GetAttribute("AssignedCell")
                if cellNum then
                    local cellInst = workspace:FindFirstChild("Cell" .. tostring(cellNum), true)
                    if cellInst then
                        activeSet[cellInst] = true
                        ensureCornerEsp(cellInst, Config.SafeColor, "[SAFE: CELL " .. tostring(cellNum) .. "]", cam)
                    end
                end
                for prompt in pairs(cachedPrompts) do
                    if not prompt.Parent then
                        cachedPrompts[prompt] = nil
                    elseif prompt.Enabled then
                        local low = string.lower((prompt.ActionText or "") .. " " .. (prompt.ObjectText or "") .. " " .. prompt.Parent.Name)
                        if low:find("heal") or low:find("medkit") or low:find("bandage") or low:find("food") or low:find("bed") or low:find("safe") then
                            activeSet[prompt.Parent] = true
                            ensureCornerEsp(prompt.Parent, Config.SafeColor, "[LIVE: " .. (prompt.ObjectText ~= "" and prompt.ObjectText or prompt.Parent.Name) .. "]", cam)
                        end
                    end
                end
            end

            if Config.ThreatESP or Config.PlayerLivesESP then
                for _, p in ipairs(Players:GetPlayers()) do
                    if p ~= LocalPlayer and p.Character then
                        local tool = p.Character:FindFirstChildOfClass("Tool")
                        local hasBomb = p:GetAttribute("HasBomb") == true or p.Character:GetAttribute("HasBomb") == true
                        local isArmed = hasBomb or (tool and isThreatTool(tool.Name))
                        local lives = p:GetAttribute("Lives")

                        if isArmed and Config.ThreatESP then
                            activeSet[p.Character] = true
                            local tag = hasBomb and "[BOMB]" or ("[ARMED: " .. tool.Name .. "]")
                            ensureCornerEsp(p.Character, Config.ThreatColor, tag, cam)
                        elseif Config.PlayerLivesESP then
                            activeSet[p.Character] = true
                            local tag = lives and string.format("%s [%dL]", p.DisplayName or p.Name, lives) or (p.DisplayName or p.Name)
                            ensureCornerEsp(p.Character, Config.LivesColor, tag, cam)
                        end
                    end
                end
            end

            for inst in pairs(espObjects) do
                if not activeSet[inst] or not inst.Parent then
                    clearEspFor(inst)
                end
            end
        elseif next(espObjects) ~= nil then
            clearAllEsp()
        end

        -- Simon Says command monitor (uses cached announcement labels, zero GetDescendants per frame)
        local now = os.clock()
        if Config.SimonAlert and (now - lastSimonCheck) >= 0.4 then
            lastSimonCheck = now
            if #cachedSimonLabels == 0 then
                local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
                if pg then
                    for _, d in ipairs(pg:GetDescendants()) do
                        if d:IsA("TextLabel") and (d.Name:lower():find("announce") or d.Name:lower():find("simon") or (d.Parent and d.Parent.Name:lower():find("announce"))) then
                            table.insert(cachedSimonLabels, d)
                        end
                    end
                end
            end
            for _, d in ipairs(cachedSimonLabels) do
                if d.Parent and d.Visible and #d.Text > 4 and d.Text ~= lastSimonText then
                    local low = string.lower(d.Text)
                    if low:find("simon") or low:find("order") or low:find("do not") or low:find("don't") then
                        lastSimonText = d.Text
                        local isSimon = low:find("simon says") ~= nil
                        Ryn:Notify({
                            Title = isSimon and "SIMON SAYS (OBEY)" or "TRAP ORDER (IGNORE)",
                            Content = d.Text,
                            Type = isSimon and "Success" or "Warning",
                            Duration = 4,
                        })
                        break
                    end
                end
            end
        end
    end

    function DeathOrder:RestoreAll()
        Config.BearTrapESP = false
        Config.AntiBearTrap = false
        Config.KillHazardESP = false
        Config.AntiKillParts = false
        Config.SafeAndSurvivalESP = false
        Config.ThreatESP = false
        Config.PlayerLivesESP = false
        Config.SimonAlert = false
        Config.InstantInteract = false
        Config.AutoSprint = false
        Config.NoShakeAndHurt = false

        clearAllEsp()
        for part, origTouch in pairs(trapBackups) do
            if part and part.Parent then
                pcall(function() part.CanTouch = origTouch end)
            end
            trapBackups[part] = nil
        end
        for part, origTouch in pairs(killPartBackups) do
            if part and part.Parent then
                pcall(function() part.CanTouch = origTouch end)
            end
            killPartBackups[part] = nil
        end
        for prompt, origDur in pairs(promptBackups) do
            if prompt and prompt.Parent then
                pcall(function() prompt.HoldDuration = origDur end)
            end
            promptBackups[prompt] = nil
        end
        return self
    end

    function DeathOrder:Start()
        for _, d in ipairs(workspace:GetDescendants()) do
            if d:IsA("ProximityPrompt") then
                cachedPrompts[d] = true
            end
        end
        trackLocal(RunService.RenderStepped:Connect(onRenderStep))
        trackLocal(workspace.ChildAdded:Connect(function(child)
            if Config.AntiBearTrap and child:IsA("Model") and child.Name:find("BearTrap_") then
                task.defer(applyTraps)
            end
        end))
        trackLocal(workspace.DescendantAdded:Connect(function(desc)
            if desc:IsA("ProximityPrompt") then
                cachedPrompts[desc] = true
                if Config.InstantInteract then
                    applyPrompt(desc)
                end
            end
        end))
        return self
    end

    function DeathOrder:Stop()
        clearAllEsp()
    end

    function DeathOrder:Destroy()
        self:RestoreAll()
        for _, conn in ipairs(connections) do
            pcall(function() conn:Disconnect() end)
        end
        table.clear(connections)
        if EspFolder and EspFolder.Parent then
            EspFolder:Destroy()
        end
    end

    local prevUnload = Ryn.Unload
    function Ryn:Unload(...)
        DeathOrder:Destroy()
        return prevUnload(self, ...)
    end

    Ryn.DeathOrder = DeathOrder
    DeathOrder:Start()
    return DeathOrder
end
