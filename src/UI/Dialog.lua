--[[
    Ryn UI Library - Modal Dialog Overlay
    Centered pixel-art confirmation / info modal via Ryn:Dialog(cfg).
]]

return function(Ryn)
    local Services = Ryn._Services
    local UserInputService = Services.UserInputService

    local Internal = Ryn._Internal
    local create = Internal.create
    local tween = Internal.tween
    local track = Internal.track
    local bindTheme = Internal.bindTheme
    local createPixelBox = Internal.createPixelBox
    local renderPixelIcon = Internal.renderPixelIcon
    local PIXEL_FONT = Internal.PIXEL_FONT
    local MONO_FONT = Internal.MONO_FONT
    local OverlayLayer = Internal.OverlayLayer
    local RootGui = Internal.RootGui

    local STYLE_COLORS = {
        Primary   = { bg = "AccentDark", text = "Text", border = "Accent" },
        Accent    = { bg = "AccentDark", text = "Text", border = "Accent" },
        Success   = { bg = "ControlBg",  text = "Success", border = "Success" },
        Warning   = { bg = "ControlBg",  text = "Warning", border = "Warning" },
        Danger    = { bg = "ControlBg",  text = "Danger",  border = "Danger" },
        Secondary = { bg = "ControlBg",  text = "Text",    border = "InnerBorder" },
    }

    function Ryn:Dialog(cfg)
        cfg = cfg or {}
        local title = tostring(cfg.Title or "Dialog")
        local content = tostring(cfg.Content or cfg.Text or "")
        local iconName = cfg.Icon or "Info"
        local width = tonumber(cfg.Width) or 360
        local dismissable = cfg.Dismissable ~= false
        local buttons = cfg.Buttons
        if type(buttons) ~= "table" or #buttons == 0 then
            buttons = {
                { Text = "OK", Style = "Primary" },
            }
        end

        local parentLayer = OverlayLayer or RootGui
        local backdrop = create("TextButton", {
            Name = "RynDialogBackdrop",
            AutoButtonColor = false,
            BorderSizePixel = 0,
            BackgroundColor3 = Color3.new(0, 0, 0),
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            Text = "",
            Active = true,
            ZIndex = 150,
        }, parentLayer)
        tween(backdrop, 0.15, { BackgroundTransparency = 0.45 })

        local charsPerLine = math.max(20, math.floor((width - 40) / 7))
        local contentLines = 0
        for line in (content .. "\n"):gmatch("([^\n]*)\n") do
            contentLines += math.max(1, math.ceil(#line / charsPerLine))
        end
        contentLines = math.max(1, contentLines)
        local contentHeight = math.max(36, math.min(220, contentLines * 16 + 8))
        local boxHeight = 36 + contentHeight + 48

        local boxOuter, boxBody = createPixelBox(backdrop, {
            Name = "DialogBox",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(width, boxHeight),
            ZIndex = 151,
        }, "OuterBorder", "Accent", "WindowBg")

        local accentTop = create("Frame", {
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 0, 2),
            ZIndex = 153,
        }, boxBody)
        bindTheme(accentTop, { BackgroundColor3 = "Accent" })

        local header = create("Frame", {
            Name = "Header",
            BorderSizePixel = 0,
            Position = UDim2.fromOffset(0, 2),
            Size = UDim2.new(1, 0, 0, 28),
            ZIndex = 152,
        }, boxBody)
        bindTheme(header, { BackgroundColor3 = "TopBar" })

        local iconHolder = create("Frame", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(10, 6),
            Size = UDim2.fromOffset(16, 16),
            ZIndex = 153,
        }, header)
        renderPixelIcon(iconHolder, iconName, 2, "Accent")

        local titleLbl = create("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(34, 0),
            Size = UDim2.new(1, -68, 1, 0),
            Font = PIXEL_FONT,
            Text = title,
            TextSize = 14,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 153,
        }, header)
        bindTheme(titleLbl, { TextColor3 = "Text" })

        local headerDiv = create("Frame", {
            BorderSizePixel = 0,
            Position = UDim2.fromOffset(0, 30),
            Size = UDim2.new(1, 0, 0, 1),
            ZIndex = 153,
        }, boxBody)
        bindTheme(headerDiv, { BackgroundColor3 = "InnerBorder" })

        local bodyLbl = create("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(14, 38),
            Size = UDim2.new(1, -28, 0, contentHeight),
            Font = MONO_FONT,
            Text = content,
            TextSize = 12,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Top,
            ZIndex = 153,
        }, boxBody)
        bindTheme(bodyLbl, { TextColor3 = "TextMuted" })

        local btnRow = create("Frame", {
            Name = "Buttons",
            BackgroundTransparency = 1,
            Position = UDim2.new(0, 14, 1, -38),
            Size = UDim2.new(1, -28, 0, 26),
            ZIndex = 152,
        }, boxBody)

        create("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal,
            HorizontalAlignment = Enum.HorizontalAlignment.Right,
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 8),
        }, btnRow)

        local closed = false
        local escConn

        local function dismiss()
            if closed then return end
            closed = true
            if escConn then
                escConn:Disconnect()
                escConn = nil
            end
            if backdrop and backdrop.Parent then
                backdrop:Destroy()
            end
            if type(cfg.OnClose) == "function" then
                task.spawn(cfg.OnClose)
            end
        end

        if dismissable then
            local closeBtn = create("TextButton", {
                BackgroundTransparency = 1,
                Position = UDim2.new(1, -26, 0, 2),
                Size = UDim2.fromOffset(22, 22),
                Text = "",
                ZIndex = 153,
            }, header)
            local closeIcon = create("Frame", {
                BackgroundTransparency = 1,
                Position = UDim2.fromOffset(3, 3),
                Size = UDim2.fromOffset(16, 16),
                ZIndex = 154,
            }, closeBtn)
            renderPixelIcon(closeIcon, "Close", 2, "TextMuted")
            closeBtn.MouseButton1Click:Connect(dismiss)

            escConn = track(UserInputService.InputBegan:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == Enum.KeyCode.Escape then
                    dismiss()
                end
            end))

            if cfg.BackdropDismiss then
                backdrop.MouseButton1Click:Connect(function()
                    dismiss()
                end)
            end
        end

        local btnCount = #buttons
        local availWidth = width - 28 - math.max(0, btnCount - 1) * 8
        local btnWidth = math.max(72, math.min(120, math.floor(availWidth / btnCount)))

        for i, btnCfg in ipairs(buttons) do
            local bText = tostring(btnCfg.Text or "OK")
            local styleKey = tostring(btnCfg.Style or "Secondary")
            local palette = STYLE_COLORS[styleKey] or STYLE_COLORS.Secondary

            local bOuter, bBody = createPixelBox(btnRow, {
                Name = "Btn_" .. bText,
                Size = UDim2.fromOffset(btnWidth, 24),
                ZIndex = 153,
            }, "OuterBorder", palette.border, palette.bg)
            bOuter.LayoutOrder = i

            local btn = create("TextButton", {
                BackgroundTransparency = 1,
                Size = UDim2.fromScale(1, 1),
                Font = PIXEL_FONT,
                Text = bText,
                TextSize = 12,
                ZIndex = 154,
            }, bBody)
            bindTheme(btn, { TextColor3 = palette.text })

            btn.MouseEnter:Connect(function()
                if palette.bg == "ControlBg" then
                    bindTheme(bBody, { BackgroundColor3 = "ControlHover" })
                end
            end)
            btn.MouseLeave:Connect(function()
                bindTheme(bBody, { BackgroundColor3 = palette.bg })
            end)
            btn.MouseButton1Click:Connect(function()
                local cb = btnCfg.Callback
                if btnCfg.Close ~= false and cfg.AutoClose ~= false then
                    dismiss()
                end
                if type(cb) == "function" then
                    task.spawn(cb)
                end
            end)
        end

        return {
            Close = dismiss,
            Destroy = dismiss,
        }
    end

    return Ryn
end
