--[[
    Ryn UI Library - Notification Toast System
    Bottom-right pixel-art toast container and Ryn:Notify(cfg).
]]

return function(Ryn)
    local Internal = Ryn._Internal
    local create = Internal.create
    local tween = Internal.tween
    local bindTheme = Internal.bindTheme
    local createPixelBox = Internal.createPixelBox
    local renderPixelIcon = Internal.renderPixelIcon
    local PIXEL_FONT = Internal.PIXEL_FONT
    local MONO_FONT = Internal.MONO_FONT
    local RootGui = Internal.RootGui

    local NotifyContainer = create("Frame", {
        Name = "Notifications",
        BackgroundTransparency = 1,
        Position = UDim2.new(1, -16, 1, -16),
        Size = UDim2.fromOffset(300, 500),
        AnchorPoint = Vector2.new(1, 1),
        ZIndex = 90,
    }, RootGui)

    create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        VerticalAlignment = Enum.VerticalAlignment.Bottom,
        Padding = UDim.new(0, 8),
    }, NotifyContainer)

    local MAX_VISIBLE_TOASTS = 5
    local activeToasts = {}
    local toastCounter = 0

    if Ryn.NotificationsEnabled == nil then
        Ryn.NotificationsEnabled = true
    end

    local function pruneDestroyedToasts()
        for i = #activeToasts, 1, -1 do
            if not activeToasts[i] or not activeToasts[i].Parent then
                table.remove(activeToasts, i)
            end
        end
    end

    local function dismissToast(toastFrame)
        if not toastFrame then return end
        for i = #activeToasts, 1, -1 do
            if activeToasts[i] == toastFrame then
                table.remove(activeToasts, i)
                break
            end
        end
        if toastFrame.Parent then
            tween(toastFrame, 0.12, { Size = UDim2.fromOffset(300, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
            task.delay(0.12, function()
                if toastFrame and toastFrame.Parent then
                    toastFrame:Destroy()
                end
            end)
        end
    end

    function Ryn:ClearNotifications()
        for i = #activeToasts, 1, -1 do
            local toast = activeToasts[i]
            activeToasts[i] = nil
            if toast and toast.Parent then
                toast:Destroy()
            end
        end
        for _, child in ipairs(NotifyContainer:GetChildren()) do
            if not child:IsA("UIListLayout") then
                child:Destroy()
            end
        end
    end

    function Ryn:Notify(cfg)
        if self.NotificationsEnabled == false then
            return
        end
        cfg = cfg or {}
        local title = tostring(cfg.Title or "Ryn")
        local content = tostring(cfg.Content or cfg.Text or "")
        local duration = tonumber(cfg.Duration) or 3.5
        local kind = cfg.Type or "Info" -- Info | Success | Warning | Danger

        pruneDestroyedToasts()
        while #activeToasts >= MAX_VISIBLE_TOASTS do
            dismissToast(activeToasts[1])
        end

        toastCounter += 1

        local accentKey = "Accent"
        local iconName = cfg.Icon or "Info"
        if kind == "Success" then
            accentKey = "Success"
            iconName = cfg.Icon or "Check"
        elseif kind == "Warning" then
            accentKey = "Warning"
        elseif kind == "Danger" then
            accentKey = "Danger"
            iconName = cfg.Icon or "Close"
        end

        local outer, body, inner = createPixelBox(NotifyContainer, {
            Name = "Toast",
            Size = UDim2.fromOffset(300, 0),
            ClipsDescendants = true,
            ZIndex = 91,
        }, "OuterBorder", accentKey, "WindowBg")
        outer.LayoutOrder = toastCounter
        table.insert(activeToasts, outer)

        tween(outer, 0.14, { Size = UDim2.fromOffset(300, 62) }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

        local bar = create("Frame", {
            BorderSizePixel = 0,
            Size = UDim2.new(0, 4, 1, 0),
            ZIndex = 92,
        }, body)
        bindTheme(bar, { BackgroundColor3 = accentKey })

        local iconHolder = create("Frame", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(12, 12),
            Size = UDim2.fromOffset(16, 16),
            ZIndex = 92,
        }, body)
        renderPixelIcon(iconHolder, iconName, 2, accentKey)

        local titleLbl = create("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(36, 8),
            Size = UDim2.new(1, -44, 0, 18),
            Font = PIXEL_FONT,
            Text = title,
            TextSize = 14,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 92,
        }, body)
        bindTheme(titleLbl, { TextColor3 = "Text" })

        local bodyLbl = create("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(36, 26),
            Size = UDim2.new(1, -44, 0, 24),
            Font = MONO_FONT,
            Text = content,
            TextSize = 12,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Top,
            ZIndex = 92,
        }, body)
        bindTheme(bodyLbl, { TextColor3 = "TextMuted" })

        local progBg = create("Frame", {
            BorderSizePixel = 0,
            Position = UDim2.new(0, 4, 1, -3),
            Size = UDim2.new(1, -4, 0, 3),
            ZIndex = 92,
        }, body)
        bindTheme(progBg, { BackgroundColor3 = "ControlBg" })

        local progFill = create("Frame", {
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 1, 0),
            ZIndex = 93,
        }, progBg)
        bindTheme(progFill, { BackgroundColor3 = accentKey })

        outer.Position = UDim2.fromOffset(320, 0)

        -- Brief pixel border flash on toast spawn
        local activeTheme = Ryn.Themes and Ryn.Themes[Ryn.ActiveTheme]
        local targetBorderColor = (activeTheme and activeTheme[accentKey]) or inner.BackgroundColor3
        inner.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        tween(inner, 0.25, { BackgroundColor3 = targetBorderColor }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

        tween(progFill, duration, { Size = UDim2.new(0, 0, 1, 0) }, Enum.EasingStyle.Linear)

        task.delay(duration, function()
            dismissToast(outer)
        end)
    end

    return Ryn
end
