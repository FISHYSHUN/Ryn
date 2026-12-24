--[[
    Ryn UI Library - Keybind List HUD
    Draggable pixel-art HUD overlay listing active keybinds via Ryn:CreateKeybindList(cfg).
]]

return function(Ryn)
    local Services = Ryn._Services
    local RunService = Services.RunService

    local Internal = Ryn._Internal
    local create = Internal.create
    local track = Internal.track
    local bindTheme = Internal.bindTheme
    local makeDraggable = Internal.makeDraggable
    local createPixelBox = Internal.createPixelBox
    local renderPixelIcon = Internal.renderPixelIcon
    local PIXEL_FONT = Internal.PIXEL_FONT
    local MONO_FONT = Internal.MONO_FONT
    local RootGui = Internal.RootGui

    local function formatKeyName(keyVal)
        if typeof(keyVal) == "EnumItem" then
            if keyVal == Enum.KeyCode.None then
                return nil
            end
            return keyVal.Name
        elseif type(keyVal) == "string" then
            if keyVal == "" or keyVal == "None" then
                return nil
            end
            return keyVal
        end
        return nil
    end

    local function collectOptionsEntries()
        local entries = {}
        local options = Ryn.Options
        if type(options) ~= "table" then
            return entries
        end

        local inlineKeybinds = {}
        for _, opt in pairs(options) do
            if type(opt) == "table" and opt.Type == "Toggle" and type(opt.Keybind) == "table" then
                inlineKeybinds[opt.Keybind] = true
            end
        end

        for flag, opt in pairs(options) do
            if type(opt) == "table" then
                if opt.Type == "Keybind" then
                    if not inlineKeybinds[opt] then
                        local keyName = formatKeyName(opt.Value)
                        if keyName then
                            table.insert(entries, {
                                Key = keyName,
                                Name = tostring(opt.Name or flag),
                                Mode = tostring(opt.Mode or "Toggle"),
                                Active = opt.Active ~= false,
                            })
                        end
                    end
                elseif opt.Type == "Toggle" and opt.Keybind ~= nil then
                    local kb = opt.Keybind
                    local keyVal = type(kb) == "table" and kb.Value or kb
                    local keyName = formatKeyName(keyVal)
                    if keyName then
                        local mode = (type(kb) == "table" and kb.Mode) or opt.KeyMode or opt.Mode or "Toggle"
                        table.insert(entries, {
                            Key = keyName,
                            Name = tostring(opt.Name or flag),
                            Mode = tostring(mode),
                            Active = opt.Value == true,
                        })
                    end
                end
            end
        end

        table.sort(entries, function(a, b)
            local la = #string.format("[%s] %s", a.Key, a.Name)
            local lb = #string.format("[%s] %s", b.Key, b.Name)
            if la ~= lb then
                return la < lb
            end
            return a.Name < b.Name
        end)

        return entries
    end

    function Ryn:CreateKeybindList(cfg)
        cfg = cfg or {}
        local title = tostring(cfg.Title or "KEYBINDS")
        local visible = cfg.Visible ~= false
        local autoSync = cfg.AutoSync ~= false
        local width = tonumber(cfg.Width) or 186
        local pos = cfg.Position or UDim2.new(1, -16, 0, 44)
        local anchor = cfg.AnchorPoint or Vector2.new(1, 0)

        local outer, body = createPixelBox(RootGui, {
            Name = "KeybindList",
            Position = pos,
            AnchorPoint = anchor,
            Size = UDim2.fromOffset(width, 40),
            ZIndex = 80,
            Visible = visible,
        }, "OuterBorder", "InnerBorder", "WindowBg")
        outer.BackgroundTransparency = 0.35
        if body.Parent then body.Parent.BackgroundTransparency = 0.35 end
        body.BackgroundTransparency = 0.35

        local accentLine = create("Frame", {
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 0, 2),
            ZIndex = 82,
        }, body)
        bindTheme(accentLine, { BackgroundColor3 = "Accent" })

        local header = create("Frame", {
            Name = "Header",
            BorderSizePixel = 0,
            Position = UDim2.fromOffset(0, 2),
            Size = UDim2.new(1, 0, 0, 18),
            BackgroundTransparency = 0.35,
            ZIndex = 81,
        }, body)
        bindTheme(header, { BackgroundColor3 = "TopBar" })
        if Internal.createPixelGradient then
            Internal.createPixelGradient(accentLine, 0, "Accent", "AccentAlt", 6)
            Internal.createPixelGradient(header, 0, "TopBar", "WindowBg", 6)
        end

        local iconHolder = create("Frame", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(5, 2),
            Size = UDim2.fromOffset(14, 14),
            ZIndex = 82,
        }, header)
        local iconName = (Ryn.Icons and Ryn.Icons.Bolt) and "Bolt" or "Terminal"
        renderPixelIcon(iconHolder, iconName, 1.5, "Accent")

        local titleLbl = create("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(22, 0),
            Size = UDim2.new(1, -26, 1, 0),
            Font = PIXEL_FONT,
            Text = title,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 82,
        }, header)
        bindTheme(titleLbl, { TextColor3 = "Text" })

        local headerDivider = create("Frame", {
            BorderSizePixel = 0,
            Position = UDim2.fromOffset(0, 20),
            Size = UDim2.new(1, 0, 0, 1),
            BackgroundTransparency = 0.3,
            ZIndex = 82,
        }, body)
        bindTheme(headerDivider, { BackgroundColor3 = "InnerBorder" })

        local listHolder = create("Frame", {
            Name = "List",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(5, 23),
            Size = UDim2.new(1, -10, 0, 0),
            ZIndex = 81,
        }, body)

        create("UIListLayout", {
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 1),
        }, listHolder)

        makeDraggable(header, outer)

        local manualEntries = nil
        local lastSignature = nil

        local function renderEntries(entries)
            for _, child in ipairs(listHolder:GetChildren()) do
                if not child:IsA("UIListLayout") then
                    child:Destroy()
                end
            end

            local count = #entries
            if count == 0 then
                local emptyLbl = create("TextLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 15),
                    Font = MONO_FONT,
                    Text = "No active binds",
                    TextSize = 10,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ZIndex = 82,
                }, listHolder)
                bindTheme(emptyLbl, { TextColor3 = "TextMuted" })
                listHolder.Size = UDim2.new(1, -10, 0, 15)
                outer.Size = UDim2.fromOffset(width, 23 + 15 + 6)
                return
            end

            for i, entry in ipairs(entries) do
                local keyStr = formatKeyName(entry.Key or entry.key) or tostring(entry.Key or entry.key or "?")
                local nameStr = tostring(entry.Name or entry.name or "Bind")
                local modeStr = tostring(entry.Mode or entry.mode or "Toggle")
                local isActive = entry.Active ~= false

                local row = create("Frame", {
                    Name = "BindRow_" .. tostring(i),
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 15),
                    LayoutOrder = i,
                    ZIndex = 82,
                }, listHolder)

                local leftLbl = create("TextLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, -54, 1, 0),
                    Font = MONO_FONT,
                    Text = string.format("[%s] %s", keyStr, nameStr),
                    TextSize = 10,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ZIndex = 83,
                }, row)
                bindTheme(leftLbl, { TextColor3 = isActive and "Text" or "TextMuted" })

                local modeLbl = create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.new(1, -52, 0, 0),
                    Size = UDim2.fromOffset(52, 15),
                    Font = MONO_FONT,
                    Text = string.format("[%s]", modeStr),
                    TextSize = 10,
                    TextXAlignment = Enum.TextXAlignment.Right,
                    ZIndex = 83,
                }, row)
                bindTheme(modeLbl, { TextColor3 = isActive and "Accent" or "TextMuted" })
            end

            local listHeight = count * 15 + math.max(0, count - 1) * 1
            listHolder.Size = UDim2.new(1, -10, 0, listHeight)
            outer.Size = UDim2.fromOffset(width, 23 + listHeight + 6)
        end

        local function buildSignature(entries)
            local parts = {}
            for i, e in ipairs(entries) do
                parts[i] = string.format(
                    "%s|%s|%s|%s",
                    tostring(e.Key or e.key or ""),
                    tostring(e.Name or e.name or ""),
                    tostring(e.Mode or e.mode or ""),
                    tostring(e.Active ~= false)
                )
            end
            return table.concat(parts, ";")
        end

        local function syncFromOptions(force)
            local entries = manualEntries or collectOptionsEntries()
            local sig = buildSignature(entries)
            if force or sig ~= lastSignature then
                lastSignature = sig
                renderEntries(entries)
            end
        end

        syncFromOptions(true)

        local accum = 0
        local conn = track(RunService.RenderStepped:Connect(function(dt)
            if not outer.Parent or not outer.Visible then return end
            if not autoSync or manualEntries ~= nil then return end
            accum += dt
            if accum >= 0.25 then
                accum = 0
                syncFromOptions(false)
            end
        end))

        local Handle = {}

        function Handle:SetVisible(state)
            outer.Visible = state == true
            if outer.Visible then
                syncFromOptions(true)
            end
        end

        function Handle:Update(entries)
            if entries == nil then
                manualEntries = nil
                syncFromOptions(true)
            elseif type(entries) == "table" then
                manualEntries = entries
                syncFromOptions(true)
            end
        end

        function Handle:Refresh()
            syncFromOptions(true)
        end

        function Handle:Destroy()
            if conn then
                conn:Disconnect()
                conn = nil
            end
            if outer and outer.Parent then
                outer:Destroy()
            end
        end

        return Handle
    end

    return Ryn
end
