--[[
    Ryn UI Library - Watermark HUD
    Live FPS & Ping pixel-art HUD bar via Ryn:CreateWatermark(cfg).
]]

return function(Ryn)
    local Services = Ryn._Services
    local RunService = Services.RunService
    local Stats = Services.Stats

    local Internal = Ryn._Internal
    local create = Internal.create
    local track = Internal.track
    local bindTheme = Internal.bindTheme
    local createPixelBox = Internal.createPixelBox
    local renderPixelIcon = Internal.renderPixelIcon
    local MONO_FONT = Internal.MONO_FONT
    local RootGui = Internal.RootGui

    function Ryn:CreateWatermark(cfg)
        cfg = cfg or {}
        local title = cfg.Title or "RYN"
        local visible = cfg.Visible ~= false

        local outer, body = createPixelBox(RootGui, {
            Name = "Watermark",
            Position = cfg.Position or UDim2.new(1, -16, 0, 16),
            AnchorPoint = cfg.AnchorPoint or Vector2.new(1, 0),
            Size = UDim2.fromOffset(220, 22),
            ZIndex = 80,
            Visible = visible,
        }, "OuterBorder", "InnerBorder", "TopBar")
        outer.BackgroundTransparency = 0.35
        if body.Parent then body.Parent.BackgroundTransparency = 0.35 end
        body.BackgroundTransparency = 0.35

        local accentLine = create("Frame", {
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 0, 2),
            ZIndex = 81,
        }, body)
        bindTheme(accentLine, { BackgroundColor3 = "Accent" })
        if Internal.createPixelGradient then
            Internal.createPixelGradient(body, 0, "TopBar", "WindowBg", 6)
            Internal.createPixelGradient(accentLine, 0, "Accent", "AccentAlt", 6)
        end

        local iconBox = create("Frame", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(6, 4),
            Size = UDim2.fromOffset(14, 14),
            ZIndex = 81,
        }, body)
        if Internal.renderAnimatedPixelIcon then
            Internal.renderAnimatedPixelIcon(iconBox, "Terminal", 1.5, "Accent", 2)
        else
            renderPixelIcon(iconBox, "Terminal", 1.5, "Accent")
        end

        local label = create("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(24, 2),
            Size = UDim2.new(1, -28, 1, -2),
            Font = MONO_FONT,
            Text = title .. " | 60 FPS | 0 ms",
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 81,
        }, body)
        bindTheme(label, { TextColor3 = "Text" })

        local fpsAccum, frames = 0, 0
        local conn
        conn = track(RunService.RenderStepped:Connect(function(dt)
            if not outer or not outer.Parent then
                if conn then
                    conn:Disconnect()
                    conn = nil
                end
                return
            end
            if not outer.Visible then return end
            fpsAccum += dt
            frames += 1
            if fpsAccum >= 0.5 then
                local fps = math.floor(frames / fpsAccum + 0.5)
                local ping = 0
                pcall(function()
                    ping = math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue())
                end)
                label.Text = string.format("%s | %d FPS | %d ms", title, fps, ping)
                outer.Size = UDim2.fromOffset(math.max(160, label.TextBounds.X + 36), 22)
                fpsAccum = 0
                frames = 0
            end
        end))

        return {
            SetVisible = function(_, state)
                if outer and outer.Parent then
                    outer.Visible = state
                end
            end,
            Destroy = function()
                if conn then
                    conn:Disconnect()
                    conn = nil
                end
                if outer and outer.Parent then
                    outer:Destroy()
                end
            end,
        }
    end

    return Ryn
end
