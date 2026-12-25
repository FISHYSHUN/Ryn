--[[
    Ryn UI Library - Target Card HUD
    Compact draggable OLED playing-card HUD overlay synced to Ryn.Aiming:GetState()
    via Ryn:CreateTargetCard(cfg).
]]

return function(Ryn)
    local Services = Ryn._Services
    local Players = Services.Players
    local RunService = Services.RunService

    local Internal = Ryn._Internal
    local create = Internal.create
    local track = Internal.track
    local onUnload = Internal.onUnload
    local bindTheme = Internal.bindTheme
    local makeDraggable = Internal.makeDraggable
    local MONO_FONT = Internal.MONO_FONT or Enum.Font.Code
    local RootGui = Internal.RootGui

    local thumbnailCache = {}
    local pendingThumbnails = {}

    local function fetchThumbnail(userId, onReady)
        if type(userId) ~= "number" or userId <= 0 then
            return
        end

        local cached = thumbnailCache[userId]
        if cached then
            onReady(userId, cached)
            return
        end

        if pendingThumbnails[userId] then
            return
        end
        pendingThumbnails[userId] = true

        task.spawn(function()
            local ok, content = pcall(
                Players.GetUserThumbnailAsync,
                Players,
                userId,
                Enum.ThumbnailType.HeadShot,
                Enum.ThumbnailSize.Size150x150
            )
            pendingThumbnails[userId] = nil

            if ok and type(content) == "string" and content ~= "" then
                thumbnailCache[userId] = content
                onReady(userId, content)
            end
        end)
    end

    local function getEquippedToolName(character)
        if not character then
            return "None"
        end
        local tool = character:FindFirstChildOfClass("Tool")
        if tool then
            return tool.Name
        end
        return "None"
    end

    local function getHealthColor(ratio)
        local theme = Ryn.Themes and Ryn.Themes[Ryn.ActiveTheme]
        local successCol = (theme and theme.Success) or Color3.fromRGB(120, 235, 165)
        local warningCol = (theme and theme.Warning) or Color3.fromRGB(245, 204, 96)
        local dangerCol = (theme and theme.Danger) or Color3.fromRGB(245, 96, 112)

        if ratio > 0.55 then
            return successCol
        elseif ratio > 0.25 then
            return warningCol
        end
        return dangerCol
    end

    function Ryn:CreateTargetCard(cfg)
        cfg = cfg or {}
        local enabled = cfg.Visible ~= false
        local alwaysShow = cfg.AlwaysShow == true

        local cardPart = Instance.new("Part")
        cardPart.Name = "RynTargetCard3D"
        cardPart.Anchored = true
        cardPart.CanCollide = false
        cardPart.CanQuery = false
        cardPart.CanTouch = false
        cardPart.CastShadow = false
        cardPart.Transparency = 1
        cardPart.Size = Vector3.new(3.4, 4.5, 0.08)
        cardPart.Parent = workspace.CurrentCamera or workspace

        local surfaceGui = create("SurfaceGui", {
            Name = "RynTargetCardSurface",
            Adornee = cardPart,
            Face = Enum.NormalId.Front,
            AlwaysOnTop = true,
            LightInfluence = 0,
            SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
            CanvasSize = Vector2.new(155, 205),
            Enabled = false,
            ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        }, RootGui)

        local card = create("Frame", {
            Name = "TargetCard",
            BackgroundColor3 = Color3.fromRGB(0, 0, 0),
            BackgroundTransparency = 0,
            BorderSizePixel = 0,
            Position = UDim2.fromOffset(0, 0),
            Size = UDim2.fromScale(1, 1),
            ZIndex = 80,
            Visible = true,
        }, surfaceGui)

        create("UICorner", {
            CornerRadius = UDim.new(0, 6),
        }, card)

        create("UIStroke", {
            Color = Color3.fromRGB(255, 255, 255),
            Thickness = 1,
            Transparency = 0.15,
            ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        }, card)

        -- Subtle inner card frame
        local innerBorder = create("Frame", {
            Name = "InnerFrame",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(4, 4),
            Size = UDim2.new(1, -8, 1, -8),
            ZIndex = 81,
        }, card)

        create("UICorner", {
            CornerRadius = UDim.new(0, 4),
        }, innerBorder)

        create("UIStroke", {
            Color = Color3.fromRGB(255, 255, 255),
            Thickness = 1,
            Transparency = 0.85,
            ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        }, innerBorder)

        -- Corner suit pips ('♠' top-left and bottom-right)
        local topPip = create("TextLabel", {
            Name = "TopPip",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(6, 4),
            Size = UDim2.fromOffset(14, 16),
            Font = MONO_FONT,
            Text = "♠",
            TextColor3 = Color3.fromRGB(255, 255, 255),
            TextTransparency = 0.25,
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Center,
            TextYAlignment = Enum.TextYAlignment.Center,
            ZIndex = 83,
        }, card)
        bindTheme(topPip, { TextColor3 = "Text" })

        local bottomPip = create("TextLabel", {
            Name = "BottomPip",
            BackgroundTransparency = 1,
            Position = UDim2.new(1, -6, 1, -4),
            AnchorPoint = Vector2.new(1, 1),
            Size = UDim2.fromOffset(14, 16),
            Rotation = 180,
            Font = MONO_FONT,
            Text = "♠",
            TextColor3 = Color3.fromRGB(255, 255, 255),
            TextTransparency = 0.25,
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Center,
            TextYAlignment = Enum.TextYAlignment.Center,
            ZIndex = 83,
        }, card)
        bindTheme(bottomPip, { TextColor3 = "Text" })

        -- Avatar headshot box
        local avatarFrame = create("Frame", {
            Name = "AvatarFrame",
            BackgroundColor3 = Color3.fromRGB(6, 7, 10),
            BorderSizePixel = 0,
            Position = UDim2.new(0.5, 0, 0, 14),
            AnchorPoint = Vector2.new(0.5, 0),
            Size = UDim2.fromOffset(54, 54),
            ZIndex = 82,
        }, card)

        create("UICorner", {
            CornerRadius = UDim.new(0, 4),
        }, avatarFrame)

        create("UIStroke", {
            Color = Color3.fromRGB(255, 255, 255),
            Thickness = 1,
            Transparency = 0.35,
            ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        }, avatarFrame)

        local avatarImage = create("ImageLabel", {
            Name = "Avatar",
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            Image = "",
            ScaleType = Enum.ScaleType.Crop,
            ZIndex = 83,
        }, avatarFrame)

        create("UICorner", {
            CornerRadius = UDim.new(0, 4),
        }, avatarImage)

        -- DisplayName & Username
        local displayNameLbl = create("TextLabel", {
            Name = "DisplayName",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(10, 73),
            Size = UDim2.new(1, -20, 0, 15),
            Font = MONO_FONT,
            Text = "NO TARGET",
            TextSize = 12,
            TextTruncate = Enum.TextTruncate.AtEnd,
            TextXAlignment = Enum.TextXAlignment.Center,
            ZIndex = 82,
        }, card)
        bindTheme(displayNameLbl, { TextColor3 = "Text" })

        local userNameLbl = create("TextLabel", {
            Name = "UserName",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(10, 88),
            Size = UDim2.new(1, -20, 0, 13),
            Font = MONO_FONT,
            Text = "@---",
            TextSize = 10,
            TextTruncate = Enum.TextTruncate.AtEnd,
            TextXAlignment = Enum.TextXAlignment.Center,
            ZIndex = 82,
        }, card)
        bindTheme(userNameLbl, { TextColor3 = "TextMuted" })

        -- Divider
        local divider = create("Frame", {
            Name = "Divider",
            BorderSizePixel = 0,
            Position = UDim2.fromOffset(12, 105),
            Size = UDim2.new(1, -24, 0, 1),
            BackgroundTransparency = 0.2,
            ZIndex = 82,
        }, card)
        bindTheme(divider, { BackgroundColor3 = "InnerBorder" })

        -- HP Readout row
        local hpTitleLbl = create("TextLabel", {
            Name = "HpTitle",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(12, 111),
            Size = UDim2.fromOffset(26, 13),
            Font = MONO_FONT,
            Text = "HP",
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 82,
        }, card)
        bindTheme(hpTitleLbl, { TextColor3 = "TextMuted" })

        local hpValueLbl = create("TextLabel", {
            Name = "HpValue",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(38, 111),
            Size = UDim2.new(1, -50, 0, 13),
            Font = MONO_FONT,
            Text = "0 / 0",
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Right,
            ZIndex = 82,
        }, card)
        bindTheme(hpValueLbl, { TextColor3 = "Text" })

        -- Pixel Health Bar
        local hpTrack = create("Frame", {
            Name = "HealthTrack",
            BackgroundColor3 = Color3.fromRGB(16, 18, 24),
            BorderSizePixel = 0,
            Position = UDim2.fromOffset(12, 127),
            Size = UDim2.new(1, -24, 0, 8),
            ZIndex = 82,
        }, card)

        create("UIStroke", {
            Color = Color3.fromRGB(60, 64, 78),
            Thickness = 1,
            ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        }, hpTrack)

        local hpFill = create("Frame", {
            Name = "HealthFill",
            BackgroundColor3 = getHealthColor(1),
            BorderSizePixel = 0,
            Size = UDim2.new(0, 0, 1, 0),
            ZIndex = 83,
        }, hpTrack)

        -- Distance row
        local distTitleLbl = create("TextLabel", {
            Name = "DistTitle",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(12, 143),
            Size = UDim2.fromOffset(34, 14),
            Font = MONO_FONT,
            Text = "DIST",
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 82,
        }, card)
        bindTheme(distTitleLbl, { TextColor3 = "TextMuted" })

        local distValueLbl = create("TextLabel", {
            Name = "DistValue",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(46, 143),
            Size = UDim2.new(1, -58, 0, 14),
            Font = MONO_FONT,
            Text = "--- studs",
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Right,
            ZIndex = 82,
        }, card)
        bindTheme(distValueLbl, { TextColor3 = "Text" })

        -- Equipped Tool row
        local toolTitleLbl = create("TextLabel", {
            Name = "ToolTitle",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(12, 160),
            Size = UDim2.fromOffset(34, 14),
            Font = MONO_FONT,
            Text = "TOOL",
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 82,
        }, card)
        bindTheme(toolTitleLbl, { TextColor3 = "TextMuted" })

        local toolValueLbl = create("TextLabel", {
            Name = "ToolValue",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(46, 160),
            Size = UDim2.new(1, -58, 0, 14),
            Font = MONO_FONT,
            Text = "None",
            TextSize = 10,
            TextTruncate = Enum.TextTruncate.AtEnd,
            TextXAlignment = Enum.TextXAlignment.Right,
            ZIndex = 82,
        }, card)
        bindTheme(toolValueLbl, { TextColor3 = "Accent" })

        -- Status footer
        local statusLbl = create("TextLabel", {
            Name = "Status",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(22, 181),
            Size = UDim2.new(1, -44, 0, 13),
            Font = MONO_FONT,
            Text = "IDLE",
            TextSize = 9,
            TextTruncate = Enum.TextTruncate.AtEnd,
            TextXAlignment = Enum.TextXAlignment.Center,
            ZIndex = 82,
        }, card)
        bindTheme(statusLbl, { TextColor3 = "TextMuted" })

        local destroyed = false
        local currentUserId = nil

        local function applyIdleState()
            currentUserId = nil
            avatarImage.Image = ""
            displayNameLbl.Text = "NO TARGET"
            userNameLbl.Text = "@---"
            hpValueLbl.Text = "0 / 0"
            hpFill.Size = UDim2.new(0, 0, 1, 0)
            hpFill.BackgroundColor3 = getHealthColor(0)
            distValueLbl.Text = "--- studs"
            toolValueLbl.Text = "None"
            statusLbl.Text = "IDLE"
            if enabled and alwaysShow then
                local cam = workspace.CurrentCamera
                if cam and cardPart then
                    local camPos = cam.CFrame.Position
                    local pos = camPos + cam.CFrame.LookVector * 8 + cam.CFrame.RightVector * 3.2
                    cardPart.CFrame = CFrame.lookAt(pos, camPos)
                    surfaceGui.Enabled = true
                else
                    surfaceGui.Enabled = false
                end
            else
                surfaceGui.Enabled = false
            end
        end

        local function applyTargetState(state)
            local target = state.Target
            if typeof(target) ~= "Instance" or not target:IsA("Player") then
                applyIdleState()
                return
            end

            local character = target.Character
            local cam = workspace.CurrentCamera
            local anchorPart = state.Part
                or (character and (character:FindFirstChild("HumanoidRootPart") or character:FindFirstChild("Head") or character.PrimaryPart))
            if not enabled or not cam or not anchorPart then
                surfaceGui.Enabled = false
                return
            end

            local cardPos = anchorPart.Position + cam.CFrame.RightVector * 3.3 + Vector3.new(0, 0.45, 0)
            cardPart.CFrame = CFrame.lookAt(cardPos, cam.CFrame.Position)
            surfaceGui.Enabled = true

            local userId = target.UserId
            if userId ~= currentUserId then
                currentUserId = userId
                local cached = thumbnailCache[userId]
                avatarImage.Image = cached or ""
                if not cached then
                    fetchThumbnail(userId, function(resolvedId, content)
                        if not destroyed and currentUserId == resolvedId and avatarImage and avatarImage.Parent then
                            avatarImage.Image = content
                        end
                    end)
                end
            end

            local displayName = target.DisplayName
            if type(displayName) ~= "string" or displayName == "" then
                displayName = state.TargetName or target.Name
            end
            displayNameLbl.Text = displayName
            userNameLbl.Text = "@" .. tostring(target.Name)

            local humanoid = character and character:FindFirstChildOfClass("Humanoid")
            if humanoid then
                local maxHp = math.max(1, humanoid.MaxHealth)
                local hp = math.clamp(humanoid.Health, 0, maxHp)
                local ratio = math.clamp(hp / maxHp, 0, 1)
                hpValueLbl.Text = string.format("%d / %d", math.floor(hp + 0.5), math.floor(maxHp + 0.5))
                hpFill.Size = UDim2.new(ratio, 0, 1, 0)
                hpFill.BackgroundColor3 = getHealthColor(ratio)
            else
                hpValueLbl.Text = "0 / 0"
                hpFill.Size = UDim2.new(0, 0, 1, 0)
                hpFill.BackgroundColor3 = getHealthColor(0)
            end

            local dist = tonumber(state.Distance) or 0
            distValueLbl.Text = string.format("%.1f studs", dist)
            toolValueLbl.Text = getEquippedToolName(character)

            local styleText = state.Style and string.upper(tostring(state.Style)) or "LOCKED"
            statusLbl.Text = styleText
        end

        local function syncFromAiming()
            if destroyed or not surfaceGui or not surfaceGui.Parent then
                return
            end

            if not enabled then
                surfaceGui.Enabled = false
                return
            end

            local aiming = Ryn.Aiming
            local state = aiming and type(aiming.GetState) == "function" and aiming:GetState() or nil
            if state and state.Active and state.Target then
                applyTargetState(state)
            else
                applyIdleState()
            end
        end

        local conn = track(RunService.RenderStepped:Connect(syncFromAiming))
        syncFromAiming()

        local Handle = {}

        function Handle:SetVisible(state)
            enabled = state == true
            syncFromAiming()
        end

        function Handle:SetAlwaysShow(state)
            alwaysShow = state == true
            syncFromAiming()
        end

        function Handle:Update(state)
            if destroyed then
                return
            end
            if type(state) == "table" and state.Active and state.Target then
                applyTargetState(state)
            else
                applyIdleState()
            end
        end

        function Handle:Destroy()
            if destroyed then
                return
            end
            destroyed = true
            if conn then
                pcall(function()
                    conn:Disconnect()
                end)
                conn = nil
            end
            if surfaceGui and surfaceGui.Parent then
                surfaceGui:Destroy()
            end
            if cardPart and cardPart.Parent then
                cardPart:Destroy()
            end
        end

        if type(onUnload) == "function" then
            onUnload(function()
                Handle:Destroy()
            end)
        end

        return Handle
    end

    return Ryn
end
