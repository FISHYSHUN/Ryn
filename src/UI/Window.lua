--[[
    Ryn UI Library - Window, Browser-Tab Architecture & Controls
    Provides Ryn:CreateWindow(cfg) with strictly button-based browser tabs
    (no search bar), optional sub-tabs, bookmarks, 2-column sections, and overlay-rendered popups.
]]

return function(Ryn)
    local Services = Ryn._Services
    local UserInputService = Services.UserInputService
    local RunService = Services.RunService

    local Internal = Ryn._Internal
    local create = Internal.create
    local tween = Internal.tween
    local track = Internal.track
    local bindTheme = Internal.bindTheme
    local makeDraggable = Internal.makeDraggable
    local createPixelBox = Internal.createPixelBox
    local renderPixelIcon = Internal.renderPixelIcon
    local PIXEL_FONT = Internal.PIXEL_FONT
    local MONO_FONT = Internal.MONO_FONT
    local RootGui = Internal.RootGui
    local OverlayLayer = Internal.OverlayLayer
    local closeActivePopup = Internal.closeActivePopup
    local setActivePopup = Internal.setActivePopup

    local function applyPixelGradient(parent, rotation, startKey, endKey, steps)
        if Internal.createPixelGradient then
            return Internal.createPixelGradient(parent, rotation, startKey, endKey, steps)
        end
        return nil
    end

    local function clampPopupPosition(x, y, w, h)
        local view = OverlayLayer.AbsoluteSize
        local vw = (view and view.X > 0) and view.X or 1920
        local vh = (view and view.Y > 0) and view.Y or 1080
        local cx = math.clamp(x, 6, math.max(6, vw - w - 6))
        local cy = math.clamp(y, 6, math.max(6, vh - h - 6))
        return cx, cy
    end

    local function makeClampedDraggable(dragHandle, targetFrame)
        local dragging = false
        local dragStart, startAbsPos

        track(dragHandle.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 then
                dragging = true
                dragStart = input.Position
                startAbsPos = targetFrame.AbsolutePosition
            end
        end))

        track(UserInputService.InputChanged:Connect(function(input)
            if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
                local delta = input.Position - dragStart
                local view = OverlayLayer.AbsoluteSize
                local vw = (view and view.X > 0) and view.X or 1920
                local vh = (view and view.Y > 0) and view.Y or 1080
                local fw = targetFrame.AbsoluteSize.X
                local fh = targetFrame.AbsoluteSize.Y
                local nx = math.clamp(startAbsPos.X + delta.X, 0, math.max(0, vw - fw))
                local ny = math.clamp(startAbsPos.Y + delta.Y, 0, math.max(0, vh - fh))
                targetFrame.Position = UDim2.fromOffset(nx, ny)
            end
        end))

        track(UserInputService.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 then
                dragging = false
            end
        end))
    end

    -- Safe tooltip attachment (nil-checked against Internal.showTooltip / hideTooltip)
    local function attachTooltip(obj, tooltipText)
        if not obj or not tooltipText or tooltipText == "" then return end
        obj.MouseEnter:Connect(function()
            if Internal.showTooltip then
                local pos = UserInputService:GetMouseLocation()
                Internal.showTooltip(tooltipText, pos.X, pos.Y)
            end
        end)
        obj.MouseMoved:Connect(function(x, y)
            if Internal.showTooltip then
                Internal.showTooltip(tooltipText, x, y)
            end
        end)
        obj.MouseLeave:Connect(function()
            if Internal.hideTooltip then
                Internal.hideTooltip()
            end
        end)
    end

    local function copyToClipboard(text)
        local fn = (typeof(setclipboard) == "function" and setclipboard)
            or (typeof(toclipboard) == "function" and toclipboard)
        if fn then
            pcall(fn, tostring(text))
            return true
        end
        return false
    end

    local function readFromClipboard()
        if typeof(getclipboard) == "function" then
            local ok, res = pcall(getclipboard)
            if ok and type(res) == "string" then
                return res
            end
        end
        return nil
    end

    local function parseHexColor(str)
        if type(str) ~= "string" then return nil end
        local clean = str:gsub("^%s+", ""):gsub("%s+$", ""):gsub("^#", "")
        if #clean ~= 6 or not clean:match("^[%x]+$") then
            return nil
        end
        local ok, col = pcall(function()
            return Color3.fromHex(clean)
        end)
        if ok and typeof(col) == "Color3" then
            return col
        end
        return nil
    end

    -- Shared HSV ColorPicker popup with [Copy], [Paste], and [Rainbow]
    local function openColorPopup(anchorOuter, ColorObj)
        local absPos = anchorOuter.AbsolutePosition
        local popW, popH = 188, 196
        local px, py = clampPopupPosition(absPos.X - 150, absPos.Y + 22, popW, popH)
        local popOuter, popBody = createPixelBox(OverlayLayer, {
            Name = "ColorPopup",
            Position = UDim2.fromOffset(px, py),
            Size = UDim2.fromOffset(popW, popH),
            ZIndex = 110,
        }, "OuterBorder", "AccentDark", "WindowBg")

        local h, s, v = Color3.toHSV(ColorObj.Value)

        -- Saturation / Value Canvas
        local svCanvas = create("Frame", {
            BorderSizePixel = 0,
            Position = UDim2.fromOffset(8, 8),
            Size = UDim2.fromOffset(146, 120),
            BackgroundColor3 = Color3.fromHSV(h, 1, 1),
            ZIndex = 111,
        }, popBody)

        local whiteGrad = create("Frame", {
            BorderSizePixel = 0,
            Size = UDim2.fromScale(1, 1),
            BackgroundColor3 = Color3.new(1, 1, 1),
            ZIndex = 112,
        }, svCanvas)
        create("UIGradient", {
            Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 0),
                NumberSequenceKeypoint.new(1, 1),
            }),
        }, whiteGrad)

        local blackGrad = create("Frame", {
            BorderSizePixel = 0,
            Size = UDim2.fromScale(1, 1),
            BackgroundColor3 = Color3.new(0, 0, 0),
            ZIndex = 113,
        }, svCanvas)
        create("UIGradient", {
            Rotation = 90,
            Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 1),
                NumberSequenceKeypoint.new(1, 0),
            }),
        }, blackGrad)

        -- Hue Bar
        local hueBar = create("Frame", {
            BorderSizePixel = 0,
            Position = UDim2.fromOffset(160, 8),
            Size = UDim2.fromOffset(16, 120),
            ZIndex = 111,
        }, popBody)
        create("UIGradient", {
            Rotation = 90,
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 0, 0)),
                ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 255, 0)),
                ColorSequenceKeypoint.new(0.33, Color3.fromRGB(0, 255, 0)),
                ColorSequenceKeypoint.new(0.50, Color3.fromRGB(0, 255, 255)),
                ColorSequenceKeypoint.new(0.67, Color3.fromRGB(0, 0, 255)),
                ColorSequenceKeypoint.new(0.83, Color3.fromRGB(255, 0, 255)),
                ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 0, 0)),
            }),
        }, hueBar)

        local hexLbl = create("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(8, 134),
            Size = UDim2.new(1, -16, 0, 18),
            Font = MONO_FONT,
            Text = "#" .. ColorObj.Value:ToHex():upper(),
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 111,
        }, popBody)
        bindTheme(hexLbl, { TextColor3 = "Text" })

        -- Action Row: [Copy] [Paste] [Rainbow]
        local function makeMiniBtn(xPos, width, text)
            local _, bBody = createPixelBox(popBody, {
                Position = UDim2.fromOffset(xPos, 158),
                Size = UDim2.fromOffset(width, 24),
                ZIndex = 111,
            }, "OuterBorder", "InnerBorder", "ControlBg")
            local b = create("TextButton", {
                BackgroundTransparency = 1,
                Size = UDim2.fromScale(1, 1),
                Font = MONO_FONT,
                Text = text,
                TextSize = 11,
                ZIndex = 112,
            }, bBody)
            bindTheme(b, { TextColor3 = "Text" })
            return b, bBody
        end

        local copyBtn = makeMiniBtn(8, 52, "Copy")
        local pasteBtn = makeMiniBtn(64, 54, "Paste")
        local rainbowBtn, rainbowBody = makeMiniBtn(122, 58, "Rainbow")

        local function refreshRainbowBtn()
            bindTheme(rainbowBody, { BackgroundColor3 = ColorObj.Rainbow and "AccentDark" or "ControlBg" })
            bindTheme(rainbowBtn, { TextColor3 = ColorObj.Rainbow and "Accent" or "Text" })
        end
        refreshRainbowBtn()

        local function syncDisplay(col)
            if svCanvas and svCanvas.Parent then
                local ch = Color3.toHSV(col)
                svCanvas.BackgroundColor3 = Color3.fromHSV(ch, 1, 1)
                hexLbl.Text = "#" .. col:ToHex():upper()
            end
        end
        ColorObj._onPopupSync = syncDisplay

        copyBtn.MouseButton1Click:Connect(function()
            local hex = "#" .. ColorObj.Value:ToHex():upper()
            copyToClipboard(hex)
            copyBtn.Text = "Copied"
            task.delay(0.8, function()
                if copyBtn and copyBtn.Parent then
                    copyBtn.Text = "Copy"
                end
            end)
        end)

        pasteBtn.MouseButton1Click:Connect(function()
            local clip = readFromClipboard()
            local parsed = parseHexColor(clip)
            if parsed then
                ColorObj:SetRainbow(false)
                refreshRainbowBtn()
                h, s, v = Color3.toHSV(parsed)
                ColorObj:Set(parsed)
                syncDisplay(parsed)
                pasteBtn.Text = "OK!"
            else
                pasteBtn.Text = "Err"
            end
            task.delay(0.8, function()
                if pasteBtn and pasteBtn.Parent then
                    pasteBtn.Text = "Paste"
                end
            end)
        end)

        rainbowBtn.MouseButton1Click:Connect(function()
            ColorObj:SetRainbow(not ColorObj.Rainbow)
            refreshRainbowBtn()
        end)

        local dragSV, dragHue = false, false
        local function applyColor()
            if ColorObj.Rainbow then
                ColorObj:SetRainbow(false)
                refreshRainbowBtn()
            end
            local col = Color3.fromHSV(h, s, v)
            syncDisplay(col)
            ColorObj:Set(col)
        end

        svCanvas.InputBegan:Connect(function(inp)
            if inp.UserInputType == Enum.UserInputType.MouseButton1 then
                dragSV = true
                s = math.clamp((inp.Position.X - svCanvas.AbsolutePosition.X) / svCanvas.AbsoluteSize.X, 0, 1)
                v = 1 - math.clamp((inp.Position.Y - svCanvas.AbsolutePosition.Y) / svCanvas.AbsoluteSize.Y, 0, 1)
                applyColor()
            end
        end)
        hueBar.InputBegan:Connect(function(inp)
            if inp.UserInputType == Enum.UserInputType.MouseButton1 then
                dragHue = true
                h = math.clamp((inp.Position.Y - hueBar.AbsolutePosition.Y) / hueBar.AbsoluteSize.Y, 0, 1)
                applyColor()
            end
        end)

        local moveConn = track(UserInputService.InputChanged:Connect(function(inp)
            if inp.UserInputType == Enum.UserInputType.MouseMovement then
                if dragSV then
                    s = math.clamp((inp.Position.X - svCanvas.AbsolutePosition.X) / svCanvas.AbsoluteSize.X, 0, 1)
                    v = 1 - math.clamp((inp.Position.Y - svCanvas.AbsolutePosition.Y) / svCanvas.AbsoluteSize.Y, 0, 1)
                    applyColor()
                elseif dragHue then
                    h = math.clamp((inp.Position.Y - hueBar.AbsolutePosition.Y) / hueBar.AbsoluteSize.Y, 0, 1)
                    applyColor()
                end
            end
        end))
        local endConn = track(UserInputService.InputEnded:Connect(function(inp)
            if inp.UserInputType == Enum.UserInputType.MouseButton1 then
                dragSV = false
                dragHue = false
            end
        end))

        return popOuter, function()
            ColorObj._onPopupSync = nil
            if moveConn then moveConn:Disconnect() end
            if endConn then endConn:Disconnect() end
            if popOuter and popOuter.Parent then
                popOuter:Destroy()
            end
        end
    end

    -- Helper to create a ColorObj with Rainbow mode support
    local function createColorController(flag, defaultCol, swatchBtn, cb)
        local ColorObj = {
            Value = defaultCol,
            Type = "ColorPicker",
            Rainbow = false,
            _rainbowConn = nil,
            _onPopupSync = nil,
        }

        function ColorObj:Set(col, silent)
            self.Value = col
            Ryn.Flags[flag] = col
            swatchBtn.BackgroundColor3 = col
            if self._onPopupSync then
                self._onPopupSync(col)
            end
            if not silent then
                task.spawn(cb, col)
            end
        end

        function ColorObj:SetRainbow(state)
            self.Rainbow = state == true
            if self._rainbowConn then
                self._rainbowConn:Disconnect()
                self._rainbowConn = nil
            end
            if self.Rainbow then
                local _, s0, v0 = Color3.toHSV(self.Value)
                local rs = s0 > 0.15 and s0 or 1
                local rv = v0 > 0.15 and v0 or 1
                self._rainbowConn = track(RunService.RenderStepped:Connect(function()
                    local rh = (os.clock() * 0.25) % 1
                    self:Set(Color3.fromHSV(rh, rs, rv))
                end))
            end
        end

        return ColorObj
    end

    -- Shared 2-column section builder (used by both Tab:AddSection and SubTab:AddSection)
    local function createSectionInColumns(secCfg, leftCol, rightCol, sectionsList)
        if type(secCfg) == "string" then
            secCfg = { Name = secCfg }
        end
        secCfg = secCfg or {}
        local secName = secCfg.Name or "Section"
        local side = secCfg.Side or (#sectionsList % 2 == 0 and "Left" or "Right")
        local parentCol = (string.lower(side) == "right") and rightCol or leftCol

        local secOuter = create("Frame", {
            Name = "Section_" .. secName,
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            ZIndex = 12,
        }, parentCol)
        bindTheme(secOuter, { BackgroundColor3 = "OuterBorder" })
        create("UIPadding", {
            PaddingTop = UDim.new(0, 1),
            PaddingBottom = UDim.new(0, 1),
            PaddingLeft = UDim.new(0, 1),
            PaddingRight = UDim.new(0, 1),
        }, secOuter)

        local secInner = create("Frame", {
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            ZIndex = 12,
        }, secOuter)
        bindTheme(secInner, { BackgroundColor3 = "InnerBorder" })
        create("UIPadding", {
            PaddingTop = UDim.new(0, 1),
            PaddingBottom = UDim.new(0, 1),
            PaddingLeft = UDim.new(0, 1),
            PaddingRight = UDim.new(0, 1),
        }, secInner)

        local secBody = create("Frame", {
            BorderSizePixel = 0,
            BackgroundTransparency = 0.12,
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            ZIndex = 12,
        }, secInner)
        bindTheme(secBody, { BackgroundColor3 = "SectionBg" })
        create("UIListLayout", {
            SortOrder = Enum.SortOrder.LayoutOrder,
        }, secBody)

        -- Header
        local secHead = create("Frame", {
            BorderSizePixel = 0,
            LayoutOrder = 1,
            Size = UDim2.new(1, 0, 0, 24),
            ZIndex = 13,
        }, secBody)
        bindTheme(secHead, { BackgroundColor3 = "SectionHead" })
        applyPixelGradient(secHead, 0, "SectionHead", "SectionBg", 6)

        local headPip = create("Frame", {
            BorderSizePixel = 0,
            Position = UDim2.fromOffset(8, 8),
            Size = UDim2.fromOffset(4, 8),
            ZIndex = 14,
        }, secHead)
        bindTheme(headPip, { BackgroundColor3 = "Accent" })

        local headLbl = create("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(18, 0),
            Size = UDim2.new(1, -24, 1, 0),
            Font = PIXEL_FONT,
            Text = secName,
            TextSize = 13,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 14,
        }, secHead)
        bindTheme(headLbl, { TextColor3 = "Text" })

        local itemsHolder = create("Frame", {
            Name = "Items",
            BackgroundTransparency = 1,
            LayoutOrder = 2,
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            ZIndex = 13,
        }, secBody)

        create("UIListLayout", {
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 8),
        }, itemsHolder)

        create("UIPadding", {
            PaddingLeft = UDim.new(0, 10),
            PaddingRight = UDim.new(0, 10),
            PaddingTop = UDim.new(0, 8),
            PaddingBottom = UDim.new(0, 10),
        }, itemsHolder)

        local Section = {}
        table.insert(sectionsList, Section)

        -- ------------------------------------------------------------
        -- LABEL / DIVIDER
        -- ------------------------------------------------------------
        function Section:AddLabel(text)
            local lbl = create("TextLabel", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 18),
                Font = MONO_FONT,
                Text = tostring(text or ""),
                TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextWrapped = true,
                AutomaticSize = Enum.AutomaticSize.Y,
                ZIndex = 14,
            }, itemsHolder)
            bindTheme(lbl, { TextColor3 = "TextMuted" })
            return {
                SetText = function(_, newText)
                    lbl.Text = tostring(newText)
                end,
            }
        end

        function Section:AddDivider()
            local div = create("Frame", {
                BorderSizePixel = 0,
                Size = UDim2.new(1, 0, 0, 1),
                ZIndex = 14,
            }, itemsHolder)
            bindTheme(div, { BackgroundColor3 = "InnerBorder" })
            return div
        end

        -- ------------------------------------------------------------
        -- BUTTON
        -- ------------------------------------------------------------
        function Section:AddButton(btnCfg)
            if type(btnCfg) == "string" then btnCfg = { Name = btnCfg } end
            btnCfg = btnCfg or {}
            local bName = btnCfg.Name or "Button"
            local cb = btnCfg.Callback or function() end

            local outer, body = createPixelBox(itemsHolder, {
                Name = "Button_" .. bName,
                Size = UDim2.new(1, 0, 0, 26),
                ZIndex = 14,
            }, "OuterBorder", "InnerBorder", "ControlBg")

            local btn = create("TextButton", {
                BackgroundTransparency = 1,
                Size = UDim2.fromScale(1, 1),
                Font = PIXEL_FONT,
                Text = bName,
                TextSize = 13,
                ZIndex = 15,
            }, body)
            bindTheme(btn, { TextColor3 = "Text" })
            attachTooltip(btn, btnCfg.Tooltip)

            btn.MouseEnter:Connect(function()
                bindTheme(body, { BackgroundColor3 = "ControlHover" })
            end)
            btn.MouseLeave:Connect(function()
                bindTheme(body, { BackgroundColor3 = "ControlBg" })
            end)
            btn.MouseButton1Click:Connect(function()
                bindTheme(body, { BackgroundColor3 = "AccentDark" })
                task.delay(0.08, function()
                    if body and body.Parent then
                        bindTheme(body, { BackgroundColor3 = "ControlBg" })
                    end
                end)
                task.spawn(cb)
            end)

            return {
                SetText = function(_, txt)
                    btn.Text = tostring(txt)
                end,
            }
        end

        -- ------------------------------------------------------------
        -- TOGGLE (with Flag, inline AddKeybind & AddColorPicker)
        -- ------------------------------------------------------------
        function Section:AddToggle(togCfg)
            togCfg = togCfg or {}
            local tName = togCfg.Name or "Toggle"
            local flag = togCfg.Flag or tName
            local default = togCfg.Default == true
            local cb = togCfg.Callback or function() end

            local row = create("TextButton", {
                Name = "Toggle_" .. tName,
                BackgroundTransparency = 1,
                AutoButtonColor = false,
                Size = UDim2.new(1, 0, 0, 22),
                Text = "",
                ZIndex = 14,
            }, itemsHolder)

            local rightOffset = 38 -- 34px switch + 4px margin

            local lbl = create("TextLabel", {
                BackgroundTransparency = 1,
                Position = UDim2.fromOffset(0, 0),
                Size = UDim2.new(1, -44, 1, 0),
                Font = MONO_FONT,
                Text = tName,
                TextSize = 12,
                TextTruncate = Enum.TextTruncate.AtEnd,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 15,
            }, row)
            bindTheme(lbl, { TextColor3 = "Text" })
            attachTooltip(row, togCfg.Tooltip)

            -- Pixel switch (34x16)
            local swOuter, swBody = createPixelBox(row, {
                Name = "Switch",
                Position = UDim2.new(1, -34, 0.5, -8),
                Size = UDim2.fromOffset(34, 16),
                ZIndex = 15,
            }, "OuterBorder", "InnerBorder", "ControlBg")

            local pip = create("Frame", {
                BorderSizePixel = 0,
                Position = UDim2.fromOffset(2, 2),
                Size = UDim2.fromOffset(10, 8),
                ZIndex = 16,
            }, swBody)

            local ToggleObj = {
                Value = default,
                Type = "Toggle",
            }

            function ToggleObj:Set(val, silent)
                self.Value = val == true
                Ryn.Flags[flag] = self.Value
                if self.Value then
                    bindTheme(pip, { BackgroundColor3 = "Accent" })
                    bindTheme(swBody, { BackgroundColor3 = "AccentDark" })
                    tween(pip, 0.08, { Position = UDim2.fromOffset(18, 2) })
                else
                    bindTheme(pip, { BackgroundColor3 = "TextMuted" })
                    bindTheme(swBody, { BackgroundColor3 = "ControlBg" })
                    tween(pip, 0.08, { Position = UDim2.fromOffset(2, 2) })
                end
                if not silent then
                    task.spawn(cb, self.Value)
                end
            end

            -- Small #3: Inline Keybind badge on toggle row
            function ToggleObj:AddKeybind(kbCfg)
                kbCfg = kbCfg or {}
                local kbFlag = kbCfg.Flag or (flag .. "_Keybind")
                local kbDefault = kbCfg.Default or Enum.KeyCode.None
                local kbMode = kbCfg.Mode or "Toggle"
                local kbCb = kbCfg.Callback or function() end

                local modes = { "Toggle", "Hold", "Always" }
                local modeIdx = 1
                for i, m in ipairs(modes) do
                    if string.lower(m) == string.lower(kbMode) then
                        modeIdx = i
                        break
                    end
                end
                kbMode = modes[modeIdx]

                local badgeW = 54
                local posRight = rightOffset
                rightOffset = rightOffset + badgeW + 4
                lbl.Size = UDim2.new(1, -(rightOffset + 4), 1, 0)

                local kbOuter, kbBody = createPixelBox(row, {
                    Name = "InlineKeybind",
                    Position = UDim2.new(1, -(posRight + badgeW), 0.5, -8),
                    Size = UDim2.fromOffset(badgeW, 16),
                    ZIndex = 15,
                }, "OuterBorder", "InnerBorder", "ControlBg")

                local kbBtn = create("TextButton", {
                    BackgroundTransparency = 1,
                    Size = UDim2.fromScale(1, 1),
                    Font = MONO_FONT,
                    Text = "",
                    TextSize = 10,
                    ZIndex = 16,
                }, kbBody)
                bindTheme(kbBtn, { TextColor3 = "Accent" })
                attachTooltip(kbBtn, kbCfg.Tooltip or "LMB: Bind | RMB: Cycle Mode")

                local KeyObj = {
                    Value = kbDefault,
                    Mode = kbMode,
                    Type = "Keybind",
                }
                local listening = false

                local function formatBadge()
                    local kName = (KeyObj.Value and KeyObj.Value ~= Enum.KeyCode.None) and KeyObj.Value.Name or "None"
                    if #kName > 4 then
                        kName = string.sub(kName, 1, 4)
                    end
                    local mChar = string.sub(KeyObj.Mode, 1, 1)
                    kbBtn.Text = kName .. ":" .. mChar
                end

                function KeyObj:Set(keyCode, mode)
                    if keyCode ~= nil then
                        self.Value = keyCode
                        Ryn.Flags[kbFlag] = keyCode
                    end
                    if mode ~= nil then
                        self.Mode = mode
                    end
                    formatBadge()
                    if self.Mode == "Always" then
                        ToggleObj:Set(true)
                    end
                end

                kbBtn.MouseButton1Click:Connect(function()
                    listening = true
                    kbBtn.Text = "..."
                end)

                kbBtn.MouseButton2Click:Connect(function()
                    modeIdx = (modeIdx % #modes) + 1
                    KeyObj:Set(nil, modes[modeIdx])
                end)

                track(UserInputService.InputBegan:Connect(function(input, gp)
                    if listening then
                        if input.UserInputType == Enum.UserInputType.Keyboard then
                            listening = false
                            if input.KeyCode == Enum.KeyCode.Escape then
                                KeyObj:Set(Enum.KeyCode.None)
                            else
                                KeyObj:Set(input.KeyCode)
                            end
                        end
                    elseif not gp and KeyObj.Value ~= Enum.KeyCode.None and input.KeyCode == KeyObj.Value then
                        if KeyObj.Mode == "Toggle" then
                            ToggleObj:Set(not ToggleObj.Value)
                        elseif KeyObj.Mode == "Hold" then
                            ToggleObj:Set(true)
                        end
                        task.spawn(kbCb, KeyObj.Value, KeyObj.Mode)
                    end
                end))

                track(UserInputService.InputEnded:Connect(function(input)
                    if KeyObj.Mode == "Hold" and KeyObj.Value ~= Enum.KeyCode.None and input.KeyCode == KeyObj.Value then
                        ToggleObj:Set(false)
                    end
                end))

                KeyObj:Set(kbDefault, kbMode)
                ToggleObj.Keybind = KeyObj
                Ryn.Options[kbFlag] = KeyObj
                return KeyObj
            end

            -- Small #4: Inline ColorPicker swatch on toggle row
            function ToggleObj:AddColorPicker(cpCfg)
                cpCfg = cpCfg or {}
                local cpFlag = cpCfg.Flag or (flag .. "_Color")
                local cpDefault = cpCfg.Default or Color3.fromRGB(88, 214, 255)
                local cpCb = cpCfg.Callback or function() end

                local swatchW = 22
                local posRight = rightOffset
                rightOffset = rightOffset + swatchW + 4
                lbl.Size = UDim2.new(1, -(rightOffset + 4), 1, 0)

                local swCpOuter, swCpBody = createPixelBox(row, {
                    Name = "InlineSwatch",
                    Position = UDim2.new(1, -(posRight + swatchW), 0.5, -8),
                    Size = UDim2.fromOffset(swatchW, 16),
                    ZIndex = 15,
                }, "OuterBorder", "InnerBorder", "ControlBg")

                local swatchBtn = create("TextButton", {
                    BackgroundColor3 = cpDefault,
                    BorderSizePixel = 0,
                    Size = UDim2.fromScale(1, 1),
                    Text = "",
                    ZIndex = 16,
                }, swCpBody)
                attachTooltip(swatchBtn, cpCfg.Tooltip)

                local ColorObj = createColorController(cpFlag, cpDefault, swatchBtn, cpCb)
                local isOpen = false
                swatchBtn.MouseButton1Click:Connect(function()
                    if isOpen then
                        closeActivePopup()
                        return
                    end
                    closeActivePopup()
                    isOpen = true
                    local popOuter, cleanup = openColorPopup(swCpOuter, ColorObj)
                    setActivePopup({
                        Frame = popOuter,
                        Trigger = swCpOuter,
                        Close = function()
                            isOpen = false
                            cleanup()
                        end,
                    })
                end)

                ColorObj:Set(cpDefault, true)
                Ryn.Options[cpFlag] = ColorObj
                return ColorObj
            end

            row.MouseButton1Click:Connect(function()
                ToggleObj:Set(not ToggleObj.Value)
            end)

            ToggleObj:Set(default, true)
            Ryn.Options[flag] = ToggleObj
            return ToggleObj
        end

        -- ------------------------------------------------------------
        -- SLIDER (with +/- nudge buttons & click-to-type numeric input)
        -- ------------------------------------------------------------
        function Section:AddSlider(sldCfg)
            sldCfg = sldCfg or {}
            local sName = sldCfg.Name or "Slider"
            local flag = sldCfg.Flag or sName
            local minV = tonumber(sldCfg.Min) or 0
            local maxV = tonumber(sldCfg.Max) or 100
            local step = tonumber(sldCfg.Increment or sldCfg.Step) or 1
            local suffix = tostring(sldCfg.Suffix or "")
            local default = tonumber(sldCfg.Default) or minV
            local cb = sldCfg.Callback or function() end

            local wrap = create("Frame", {
                Name = "Slider_" .. sName,
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 36),
                ZIndex = 14,
            }, itemsHolder)
            attachTooltip(wrap, sldCfg.Tooltip)

            local lbl = create("TextLabel", {
                BackgroundTransparency = 1,
                Size = UDim2.new(0.6, 0, 0, 16),
                Font = MONO_FONT,
                Text = sName,
                TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 15,
            }, wrap)
            bindTheme(lbl, { TextColor3 = "Text" })

            -- Click-to-type exact numeric input
            local valBox = create("TextBox", {
                BackgroundTransparency = 1,
                Position = UDim2.new(0.6, 0, 0, 0),
                Size = UDim2.new(0.4, 0, 0, 16),
                Font = MONO_FONT,
                Text = tostring(default) .. suffix,
                TextSize = 12,
                ClearTextOnFocus = false,
                TextXAlignment = Enum.TextXAlignment.Right,
                ZIndex = 15,
            }, wrap)
            bindTheme(valBox, { TextColor3 = "Accent" })

            -- [-] nudge button
            local _, minusBody = createPixelBox(wrap, {
                Name = "MinusBtn",
                Position = UDim2.fromOffset(0, 20),
                Size = UDim2.fromOffset(16, 14),
                ZIndex = 15,
            }, "OuterBorder", "InnerBorder", "ControlBg")
            local minusBtn = create("TextButton", {
                BackgroundTransparency = 1,
                Size = UDim2.fromScale(1, 1),
                Font = MONO_FONT,
                Text = "-",
                TextSize = 12,
                ZIndex = 16,
            }, minusBody)
            bindTheme(minusBtn, { TextColor3 = "Text" })

            local barOuter, barBody = createPixelBox(wrap, {
                Name = "Bar",
                Position = UDim2.fromOffset(20, 20),
                Size = UDim2.new(1, -40, 0, 14),
                ZIndex = 15,
            }, "OuterBorder", "InnerBorder", "ControlBg")

            local fill = create("Frame", {
                BorderSizePixel = 0,
                Size = UDim2.new(0, 0, 1, 0),
                ZIndex = 16,
            }, barBody)
            bindTheme(fill, { BackgroundColor3 = "Accent" })
            applyPixelGradient(fill, 0, "Accent", "AccentAlt", 6)

            -- [+] nudge button
            local _, plusBody = createPixelBox(wrap, {
                Name = "PlusBtn",
                Position = UDim2.new(1, -16, 0, 20),
                Size = UDim2.fromOffset(16, 14),
                ZIndex = 15,
            }, "OuterBorder", "InnerBorder", "ControlBg")
            local plusBtn = create("TextButton", {
                BackgroundTransparency = 1,
                Size = UDim2.fromScale(1, 1),
                Font = MONO_FONT,
                Text = "+",
                TextSize = 12,
                ZIndex = 16,
            }, plusBody)
            bindTheme(plusBtn, { TextColor3 = "Text" })

            local SliderObj = {
                Value = default,
                Type = "Slider",
            }

            local function roundStep(n)
                local inv = 1 / step
                return math.clamp(math.floor(n * inv + 0.5) / inv, minV, maxV)
            end

            function SliderObj:Set(val, silent)
                local num = roundStep(tonumber(val) or minV)
                self.Value = num
                Ryn.Flags[flag] = num
                local pct = (maxV == minV) and 0 or ((num - minV) / (maxV - minV))
                fill.Size = UDim2.new(pct, 0, 1, 0)
                if not valBox:IsFocused() then
                    valBox.Text = tostring(num) .. suffix
                end
                if not silent then
                    task.spawn(cb, num)
                end
            end

            valBox.Focused:Connect(function()
                valBox.Text = tostring(SliderObj.Value)
            end)
            valBox.FocusLost:Connect(function()
                local parsed = tonumber(valBox.Text)
                if parsed then
                    SliderObj:Set(parsed)
                end
                valBox.Text = tostring(SliderObj.Value) .. suffix
            end)

            minusBtn.MouseButton1Click:Connect(function()
                SliderObj:Set(SliderObj.Value - step)
            end)
            plusBtn.MouseButton1Click:Connect(function()
                SliderObj:Set(SliderObj.Value + step)
            end)

            local dragging = false
            local function updateFromMouse(x)
                local rel = math.clamp((x - barBody.AbsolutePosition.X) / math.max(1, barBody.AbsoluteSize.X), 0, 1)
                local raw = minV + (maxV - minV) * rel
                SliderObj:Set(raw)
            end

            barOuter.InputBegan:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1 then
                    dragging = true
                    updateFromMouse(input.Position.X)
                end
            end)
            track(UserInputService.InputChanged:Connect(function(input)
                if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
                    updateFromMouse(input.Position.X)
                end
            end))
            track(UserInputService.InputEnded:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1 then
                    dragging = false
                end
            end))

            SliderObj:Set(default, true)
            Ryn.Options[flag] = SliderObj
            return SliderObj
        end

        -- ------------------------------------------------------------
        -- DROPDOWN (Overlay-rendered, zero search bar)
        -- ------------------------------------------------------------
        function Section:AddDropdown(ddCfg)
            ddCfg = ddCfg or {}
            local dName = ddCfg.Name or "Dropdown"
            local flag = ddCfg.Flag or dName
            local values = ddCfg.Values or ddCfg.Options or {}
            local multi = ddCfg.Multi == true
            local default = ddCfg.Default
            local cb = ddCfg.Callback or function() end

            local wrap = create("Frame", {
                Name = "Dropdown_" .. dName,
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 44),
                ZIndex = 14,
            }, itemsHolder)

            local lbl = create("TextLabel", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 16),
                Font = MONO_FONT,
                Text = dName,
                TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 15,
            }, wrap)
            bindTheme(lbl, { TextColor3 = "Text" })

            local boxOuter, boxBody = createPixelBox(wrap, {
                Name = "Trigger",
                Position = UDim2.fromOffset(0, 18),
                Size = UDim2.new(1, 0, 0, 24),
                ZIndex = 15,
            }, "OuterBorder", "InnerBorder", "ControlBg")

            local triggerBtn = create("TextButton", {
                BackgroundTransparency = 1,
                Size = UDim2.fromScale(1, 1),
                Text = "",
                ZIndex = 16,
            }, boxBody)
            attachTooltip(triggerBtn, ddCfg.Tooltip)

            local selLbl = create("TextLabel", {
                BackgroundTransparency = 1,
                Position = UDim2.fromOffset(8, 0),
                Size = UDim2.new(1, -28, 1, 0),
                Font = MONO_FONT,
                Text = "...",
                TextSize = 12,
                TextTruncate = Enum.TextTruncate.AtEnd,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 16,
            }, boxBody)
            bindTheme(selLbl, { TextColor3 = "Text" })

            local arrowWrap = create("Frame", {
                BackgroundTransparency = 1,
                Position = UDim2.new(1, -20, 0.5, -8),
                Size = UDim2.fromOffset(16, 16),
                ZIndex = 16,
            }, boxBody)
            renderPixelIcon(arrowWrap, "ArrowDown", 2, "TextMuted")

            local DropdownObj = {
                Values = values,
                Multi = multi,
                Value = multi and {} or nil,
                Type = "Dropdown",
            }

            local function formatSelection()
                if multi then
                    local list = {}
                    for _, opt in ipairs(DropdownObj.Values) do
                        if DropdownObj.Value[opt] then
                            table.insert(list, tostring(opt))
                        end
                    end
                    return #list > 0 and table.concat(list, ", ") or "None"
                else
                    return DropdownObj.Value ~= nil and tostring(DropdownObj.Value) or "Select..."
                end
            end

            function DropdownObj:Set(val, silent)
                if multi then
                    if type(val) == "table" then
                        self.Value = {}
                        for k, v in pairs(val) do
                            if type(k) == "number" then
                                self.Value[v] = true
                            elseif v then
                                self.Value[k] = true
                            end
                        end
                    end
                else
                    self.Value = val
                end
                Ryn.Flags[flag] = self.Value
                selLbl.Text = formatSelection()
                if not silent then
                    task.spawn(cb, self.Value)
                end
            end

            function DropdownObj:Refresh(newValues)
                self.Values = newValues or {}
            end

            local isOpen = false
            triggerBtn.MouseButton1Click:Connect(function()
                if isOpen then
                    closeActivePopup()
                    return
                end
                closeActivePopup()
                isOpen = true

                local absPos = boxOuter.AbsolutePosition
                local absSize = boxOuter.AbsoluteSize
                local listHeight = math.min(180, #DropdownObj.Values * 24 + 8)
                local px, py = clampPopupPosition(absPos.X, absPos.Y + absSize.Y + 2, absSize.X, listHeight)

                local popOuter, popBody = createPixelBox(OverlayLayer, {
                    Name = "DropdownPopup",
                    Position = UDim2.fromOffset(px, py),
                    Size = UDim2.fromOffset(absSize.X, listHeight),
                    ZIndex = 110,
                }, "OuterBorder", "AccentDark", "WindowBg")

                local scroll = create("ScrollingFrame", {
                    BackgroundTransparency = 1,
                    BorderSizePixel = 0,
                    Size = UDim2.fromScale(1, 1),
                    CanvasSize = UDim2.new(0, 0, 0, 0),
                    AutomaticCanvasSize = Enum.AutomaticSize.Y,
                    ScrollBarThickness = 3,
                    ZIndex = 111,
                }, popBody)
                bindTheme(scroll, { ScrollBarImageColor3 = "Accent" })

                create("UIListLayout", {
                    SortOrder = Enum.SortOrder.LayoutOrder,
                    Padding = UDim.new(0, 2),
                }, scroll)
                create("UIPadding", {
                    PaddingLeft = UDim.new(0, 4),
                    PaddingRight = UDim.new(0, 4),
                    PaddingTop = UDim.new(0, 4),
                    PaddingBottom = UDim.new(0, 4),
                }, scroll)

                for _, opt in ipairs(DropdownObj.Values) do
                    local optBtn = create("TextButton", {
                        AutoButtonColor = false,
                        BorderSizePixel = 0,
                        Size = UDim2.new(1, 0, 0, 22),
                        Font = MONO_FONT,
                        Text = "  " .. tostring(opt),
                        TextSize = 12,
                        TextXAlignment = Enum.TextXAlignment.Left,
                        ZIndex = 112,
                    }, scroll)

                    local function refreshOptColor()
                        local selected = multi and (DropdownObj.Value[opt] == true) or (DropdownObj.Value == opt)
                        bindTheme(optBtn, {
                            BackgroundColor3 = selected and "AccentDark" or "ControlBg",
                            TextColor3 = selected and "Text" or "TextMuted",
                        })
                    end
                    refreshOptColor()

                    optBtn.MouseButton1Click:Connect(function()
                        if multi then
                            DropdownObj.Value[opt] = not DropdownObj.Value[opt]
                            DropdownObj:Set(DropdownObj.Value)
                            refreshOptColor()
                        else
                            DropdownObj:Set(opt)
                            closeActivePopup()
                        end
                    end)
                end

                setActivePopup({
                    Frame = popOuter,
                    Trigger = boxOuter,
                    Close = function()
                        isOpen = false
                        if popOuter and popOuter.Parent then
                            popOuter:Destroy()
                        end
                    end,
                })
            end)

            if default ~= nil then
                DropdownObj:Set(default, true)
            elseif not multi and #values > 0 then
                DropdownObj:Set(values[1], true)
            else
                selLbl.Text = formatSelection()
            end
            Ryn.Options[flag] = DropdownObj
            return DropdownObj
        end

        -- ------------------------------------------------------------
        -- KEYBIND
        -- ------------------------------------------------------------
        function Section:AddKeybind(kbCfg)
            kbCfg = kbCfg or {}
            local kName = kbCfg.Name or "Keybind"
            local flag = kbCfg.Flag or kName
            local default = kbCfg.Default or Enum.KeyCode.None
            local cb = kbCfg.Callback or function() end

            local row = create("Frame", {
                Name = "Keybind_" .. kName,
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 22),
                ZIndex = 14,
            }, itemsHolder)

            local lbl = create("TextLabel", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, -86, 1, 0),
                Font = MONO_FONT,
                Text = kName,
                TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 15,
            }, row)
            bindTheme(lbl, { TextColor3 = "Text" })

            local keyOuter, keyBody = createPixelBox(row, {
                Name = "KeyBtn",
                Position = UDim2.new(1, -80, 0, 0),
                Size = UDim2.fromOffset(80, 22),
                ZIndex = 15,
            }, "OuterBorder", "InnerBorder", "ControlBg")

            local btn = create("TextButton", {
                BackgroundTransparency = 1,
                Size = UDim2.fromScale(1, 1),
                Font = MONO_FONT,
                Text = default.Name,
                TextSize = 11,
                ZIndex = 16,
            }, keyBody)
            bindTheme(btn, { TextColor3 = "Accent" })
            attachTooltip(btn, kbCfg.Tooltip)

            local KeyObj = {
                Value = default,
                Type = "Keybind",
            }
            local listening = false

            function KeyObj:Set(keyCode)
                self.Value = keyCode
                Ryn.Flags[flag] = keyCode
                btn.Text = (keyCode and keyCode.Name) or "None"
            end

            btn.MouseButton1Click:Connect(function()
                listening = true
                btn.Text = "[ ... ]"
            end)

            track(UserInputService.InputBegan:Connect(function(input, gp)
                if listening then
                    if input.UserInputType == Enum.UserInputType.Keyboard then
                        listening = false
                        if input.KeyCode == Enum.KeyCode.Escape then
                            KeyObj:Set(Enum.KeyCode.None)
                        else
                            KeyObj:Set(input.KeyCode)
                        end
                    end
                elseif not gp and KeyObj.Value ~= Enum.KeyCode.None and input.KeyCode == KeyObj.Value then
                    task.spawn(cb, KeyObj.Value)
                end
            end))

            KeyObj:Set(default)
            Ryn.Options[flag] = KeyObj
            return KeyObj
        end

        -- ------------------------------------------------------------
        -- TEXT INPUT
        -- ------------------------------------------------------------
        function Section:AddInput(inCfg)
            inCfg = inCfg or {}
            local iName = inCfg.Name or "Input"
            local flag = inCfg.Flag or iName
            local placeholder = inCfg.Placeholder or "Type here..."
            local default = inCfg.Default or ""
            local cb = inCfg.Callback or function() end

            local wrap = create("Frame", {
                Name = "Input_" .. iName,
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 44),
                ZIndex = 14,
            }, itemsHolder)

            local lbl = create("TextLabel", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 16),
                Font = MONO_FONT,
                Text = iName,
                TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 15,
            }, wrap)
            bindTheme(lbl, { TextColor3 = "Text" })

            local boxOuter, boxBody = createPixelBox(wrap, {
                Name = "InputBox",
                Position = UDim2.fromOffset(0, 18),
                Size = UDim2.new(1, 0, 0, 24),
                ZIndex = 15,
            }, "OuterBorder", "InnerBorder", "ControlBg")

            local tb = create("TextBox", {
                BackgroundTransparency = 1,
                Position = UDim2.fromOffset(6, 0),
                Size = UDim2.new(1, -12, 1, 0),
                Font = MONO_FONT,
                Text = default,
                PlaceholderText = placeholder,
                TextSize = 12,
                ClearTextOnFocus = false,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 16,
            }, boxBody)
            bindTheme(tb, { TextColor3 = "Text", PlaceholderColor3 = "TextMuted" })
            attachTooltip(tb, inCfg.Tooltip)

            local InputObj = {
                Value = default,
                Type = "Input",
            }

            function InputObj:Set(txt, silent)
                self.Value = tostring(txt or "")
                Ryn.Flags[flag] = self.Value
                tb.Text = self.Value
                if not silent then
                    task.spawn(cb, self.Value)
                end
            end

            tb.FocusLost:Connect(function()
                InputObj:Set(tb.Text)
            end)

            InputObj:Set(default, true)
            Ryn.Options[flag] = InputObj
            return InputObj
        end

        -- ------------------------------------------------------------
        -- COLOR PICKER (Overlay HSV Pixel Picker + Copy/Paste/Rainbow)
        -- ------------------------------------------------------------
        function Section:AddColorPicker(cpCfg)
            cpCfg = cpCfg or {}
            local cName = cpCfg.Name or "Color"
            local flag = cpCfg.Flag or cName
            local default = cpCfg.Default or Color3.fromRGB(88, 214, 255)
            local cb = cpCfg.Callback or function() end

            local row = create("Frame", {
                Name = "ColorPicker_" .. cName,
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 22),
                ZIndex = 14,
            }, itemsHolder)

            local lbl = create("TextLabel", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, -40, 1, 0),
                Font = MONO_FONT,
                Text = cName,
                TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 15,
            }, row)
            bindTheme(lbl, { TextColor3 = "Text" })

            local swatchOuter, swatchBody = createPixelBox(row, {
                Name = "Swatch",
                Position = UDim2.new(1, -34, 0.5, -8),
                Size = UDim2.fromOffset(34, 16),
                ZIndex = 15,
            }, "OuterBorder", "InnerBorder", "ControlBg")

            local swatchBtn = create("TextButton", {
                BackgroundColor3 = default,
                BorderSizePixel = 0,
                Size = UDim2.fromScale(1, 1),
                Text = "",
                ZIndex = 16,
            }, swatchBody)
            attachTooltip(swatchBtn, cpCfg.Tooltip)

            local ColorObj = createColorController(flag, default, swatchBtn, cb)

            local isOpen = false
            swatchBtn.MouseButton1Click:Connect(function()
                if isOpen then
                    closeActivePopup()
                    return
                end
                closeActivePopup()
                isOpen = true

                local popOuter, cleanup = openColorPopup(swatchOuter, ColorObj)
                setActivePopup({
                    Frame = popOuter,
                    Trigger = swatchOuter,
                    Close = function()
                        isOpen = false
                        cleanup()
                    end,
                })
            end)

            ColorObj:Set(default, true)
            Ryn.Options[flag] = ColorObj
            return ColorObj
        end

        -- ------------------------------------------------------------
        -- Small #6: STEPPED PIXEL PROGRESS BAR
        -- ------------------------------------------------------------
        function Section:AddProgressBar(pbCfg)
            pbCfg = pbCfg or {}
            local pName = pbCfg.Name or "Progress"
            local maxVal = tonumber(pbCfg.Max) or 100
            local defaultVal = tonumber(pbCfg.Default) or 0
            local colorKey = pbCfg.ColorKey or "Accent"

            local wrap = create("Frame", {
                Name = "ProgressBar_" .. pName,
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 34),
                ZIndex = 14,
            }, itemsHolder)
            attachTooltip(wrap, pbCfg.Tooltip)

            local lbl = create("TextLabel", {
                BackgroundTransparency = 1,
                Size = UDim2.new(0.55, 0, 0, 16),
                Font = MONO_FONT,
                Text = pName,
                TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 15,
            }, wrap)
            bindTheme(lbl, { TextColor3 = "Text" })

            local valLbl = create("TextLabel", {
                BackgroundTransparency = 1,
                Position = UDim2.new(0.55, 0, 0, 0),
                Size = UDim2.new(0.45, 0, 0, 16),
                Font = MONO_FONT,
                Text = "",
                TextSize = 11,
                TextXAlignment = Enum.TextXAlignment.Right,
                ZIndex = 15,
            }, wrap)
            bindTheme(valLbl, { TextColor3 = "TextMuted" })

            local _, barBody = createPixelBox(wrap, {
                Name = "ProgressBarTrack",
                Position = UDim2.fromOffset(0, 18),
                Size = UDim2.new(1, 0, 0, 14),
                ZIndex = 15,
            }, "OuterBorder", "InnerBorder", "ControlBg")

            local fill = create("Frame", {
                BorderSizePixel = 0,
                Size = UDim2.new(0, 0, 1, 0),
                ZIndex = 16,
            }, barBody)
            bindTheme(fill, { BackgroundColor3 = colorKey })
            applyPixelGradient(fill, 0, colorKey, "AccentAlt", 6)

            local ProgressObj = {
                Value = defaultVal,
                Max = maxVal,
                Type = "ProgressBar",
            }

            function ProgressObj:Set(val, max, customLabel)
                if max ~= nil then
                    self.Max = math.max(1, tonumber(max) or 100)
                end
                self.Value = math.clamp(tonumber(val) or 0, 0, self.Max)
                local pct = self.Value / self.Max
                tween(fill, 0.12, { Size = UDim2.new(pct, 0, 1, 0) })
                if customLabel ~= nil then
                    valLbl.Text = tostring(customLabel)
                else
                    valLbl.Text = string.format("%d/%d (%d%%)", math.floor(self.Value + 0.5), math.floor(self.Max + 0.5), math.floor(pct * 100 + 0.5))
                end
            end

            ProgressObj:Set(defaultVal, maxVal, pbCfg.Label)
            return ProgressObj
        end

        -- ------------------------------------------------------------
        -- Small #7: LIVE STATUS ROW WITH PIXEL LED
        -- ------------------------------------------------------------
        function Section:AddStatus(stCfg)
            stCfg = stCfg or {}
            local sName = stCfg.Name or "Status"
            local defaultText = stCfg.Text or stCfg.Default or "Idle"
            local defaultType = stCfg.Type or "Muted"

            local STATUS_COLORS = {
                success = "Success",
                ok = "Success",
                online = "Success",
                warning = "Warning",
                warn = "Warning",
                danger = "Danger",
                error = "Danger",
                offline = "Danger",
                accent = "Accent",
                info = "Accent",
                active = "Accent",
                muted = "TextMuted",
                idle = "TextMuted",
            }

            local row = create("Frame", {
                Name = "Status_" .. sName,
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 22),
                ZIndex = 14,
            }, itemsHolder)
            attachTooltip(row, stCfg.Tooltip)

            local lbl = create("TextLabel", {
                BackgroundTransparency = 1,
                Size = UDim2.new(0.5, 0, 1, 0),
                Font = MONO_FONT,
                Text = sName,
                TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 15,
            }, row)
            bindTheme(lbl, { TextColor3 = "Text" })

            local statusLbl = create("TextLabel", {
                BackgroundTransparency = 1,
                Position = UDim2.new(0.5, 0, 0, 0),
                Size = UDim2.new(0.5, -14, 1, 0),
                Font = MONO_FONT,
                Text = tostring(defaultText),
                TextSize = 11,
                TextTruncate = Enum.TextTruncate.AtEnd,
                TextXAlignment = Enum.TextXAlignment.Right,
                ZIndex = 15,
            }, row)

            local ledBorder = create("Frame", {
                BorderSizePixel = 0,
                Position = UDim2.new(1, -10, 0.5, -5),
                Size = UDim2.fromOffset(10, 10),
                ZIndex = 15,
            }, row)
            bindTheme(ledBorder, { BackgroundColor3 = "OuterBorder" })

            local ledCore = create("Frame", {
                BorderSizePixel = 0,
                Position = UDim2.fromOffset(2, 2),
                Size = UDim2.fromOffset(6, 6),
                ZIndex = 16,
            }, ledBorder)

            local StatusObj = {
                Text = defaultText,
                StatusType = defaultType,
                Type = "Status",
            }

            function StatusObj:SetStatus(text, statusType)
                if text ~= nil then
                    self.Text = tostring(text)
                    statusLbl.Text = self.Text
                end
                local key = STATUS_COLORS[string.lower(tostring(statusType or self.StatusType or "muted"))] or "TextMuted"
                self.StatusType = statusType or self.StatusType
                bindTheme(ledCore, { BackgroundColor3 = key })
                bindTheme(statusLbl, { TextColor3 = key })
            end

            StatusObj:SetStatus(defaultText, defaultType)
            return StatusObj
        end

        -- ------------------------------------------------------------
        -- Small #8: SCROLLABLE MONOSPACE LOG BOX
        -- ------------------------------------------------------------
        function Section:AddLogBox(logCfg)
            logCfg = logCfg or {}
            local lName = logCfg.Name or "Logs"
            local boxHeight = tonumber(logCfg.Height) or 110
            local maxLines = tonumber(logCfg.MaxLines) or 100

            local LEVEL_COLORS = {
                info = "Text",
                success = "Success",
                ok = "Success",
                warn = "Warning",
                warning = "Warning",
                error = "Danger",
                danger = "Danger",
            }

            local wrap = create("Frame", {
                Name = "LogBox_" .. lName,
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, boxHeight + 18),
                ZIndex = 14,
            }, itemsHolder)
            attachTooltip(wrap, logCfg.Tooltip)

            local lbl = create("TextLabel", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 16),
                Font = MONO_FONT,
                Text = lName,
                TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 15,
            }, wrap)
            bindTheme(lbl, { TextColor3 = "Text" })

            local _, boxBody = createPixelBox(wrap, {
                Name = "LogContainer",
                Position = UDim2.fromOffset(0, 18),
                Size = UDim2.new(1, 0, 0, boxHeight),
                ZIndex = 15,
            }, "OuterBorder", "InnerBorder", "TabBar")

            local scroll = create("ScrollingFrame", {
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                Size = UDim2.fromScale(1, 1),
                CanvasSize = UDim2.new(0, 0, 0, 0),
                AutomaticCanvasSize = Enum.AutomaticSize.Y,
                ScrollBarThickness = 3,
                ZIndex = 16,
            }, boxBody)
            bindTheme(scroll, { ScrollBarImageColor3 = "AccentDark" })

            create("UIListLayout", {
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 2),
            }, scroll)
            create("UIPadding", {
                PaddingLeft = UDim.new(0, 5),
                PaddingRight = UDim.new(0, 5),
                PaddingTop = UDim.new(0, 4),
                PaddingBottom = UDim.new(0, 4),
            }, scroll)

            local lines = {}
            local LogObj = {
                Type = "LogBox",
            }

            function LogObj:Log(msg, level)
                local ts = os.date("%H:%M:%S")
                local colorKey = LEVEL_COLORS[string.lower(tostring(level or "info"))] or "Text"
                local entry = create("TextLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 14),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    Font = MONO_FONT,
                    Text = string.format("[%s] %s", ts, tostring(msg or "")),
                    TextSize = 11,
                    TextWrapped = true,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ZIndex = 17,
                }, scroll)
                bindTheme(entry, { TextColor3 = colorKey })
                table.insert(lines, entry)

                while #lines > maxLines do
                    local oldest = table.remove(lines, 1)
                    if oldest and oldest.Parent then
                        oldest:Destroy()
                    end
                end

                task.defer(function()
                    if scroll and scroll.Parent then
                        scroll.CanvasPosition = Vector2.new(0, 999999)
                    end
                end)
            end

            function LogObj:Clear()
                for _, entry in ipairs(lines) do
                    if entry and entry.Parent then
                        entry:Destroy()
                    end
                end
                table.clear(lines)
            end

            return LogObj
        end

        return Section
    end

    -- Helper to create a 2-column ScrollingFrame page
    local function createColumnPage(parent, name, pos, size, visible)
        local page = create("ScrollingFrame", {
            Name = name,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Position = pos or UDim2.fromOffset(0, 0),
            Size = size or UDim2.fromScale(1, 1),
            CanvasSize = UDim2.new(0, 0, 0, 0),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollBarThickness = 4,
            Visible = visible,
            ZIndex = 11,
        }, parent)
        bindTheme(page, { ScrollBarImageColor3 = "AccentDark" })

        create("UIPadding", {
            PaddingLeft = UDim.new(0, 12),
            PaddingRight = UDim.new(0, 16),
            PaddingTop = UDim.new(0, 10),
            PaddingBottom = UDim.new(0, 12),
        }, page)

        local columnsWrap = create("Frame", {
            Name = "Columns",
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            ZIndex = 11,
        }, page)

        local leftCol = create("Frame", {
            Name = "LeftColumn",
            BackgroundTransparency = 1,
            Position = UDim2.new(0, 0, 0, 0),
            Size = UDim2.new(0.5, -5, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            ZIndex = 11,
        }, columnsWrap)
        create("UIListLayout", {
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 10),
        }, leftCol)

        local rightCol = create("Frame", {
            Name = "RightColumn",
            BackgroundTransparency = 1,
            Position = UDim2.new(0.5, 5, 0, 0),
            Size = UDim2.new(0.5, -5, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            ZIndex = 11,
        }, columnsWrap)
        create("UIListLayout", {
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 10),
        }, rightCol)

        return page, leftCol, rightCol
    end

    -- ========================================================================
    -- WINDOW CREATION
    -- ========================================================================

    function Ryn:CreateWindow(cfg)
        cfg = cfg or {}
        local title = cfg.Title or "RYN"
        local subtitle = cfg.Subtitle or "v" .. Ryn.Version
        local winSize = cfg.Size or UDim2.fromOffset(660, 460)
        local toggleKey = cfg.ToggleKey or Enum.KeyCode.RightShift
        local baseUrl = cfg.UrlPrefix or "ryn://"

        local Window = {
            Tabs = {},
            Bookmarks = {},
            ActiveTab = nil,
            Visible = true,
            Minimized = false,
            FullSize = winSize,
            ToggleKey = toggleKey,
        }

        local winOuter, winBody = createPixelBox(RootGui, {
            Name = "RynWindow",
            Position = UDim2.new(0.5, -winSize.X.Offset / 2, 0.5, -winSize.Y.Offset / 2),
            Size = winSize,
            ZIndex = 10,
            BodyClips = true,
        }, "OuterBorder", "InnerBorder", "WindowBg")
        winBody.ClipsDescendants = true
        Window.Frame = winOuter

        -- Moving pixelated background gradient inside winBody
        local animBg = Internal.createAnimatedPixelBg and Internal.createAnimatedPixelBg(winBody, 22, 16, 10) or nil

        -- Top pixel accent strip
        local topAccent = create("Frame", {
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 0, 2),
            ZIndex = 12,
        }, winBody)
        bindTheme(topAccent, { BackgroundColor3 = "Accent" })
        applyPixelGradient(topAccent, 0, "Accent", "AccentAlt", 8)

        -- Title Bar (32px)
        local titleBar = create("Frame", {
            Name = "TitleBar",
            BorderSizePixel = 0,
            Position = UDim2.fromOffset(0, 2),
            Size = UDim2.new(1, 0, 0, 30),
            ZIndex = 11,
        }, winBody)
        bindTheme(titleBar, { BackgroundColor3 = "TopBar" })
        applyPixelGradient(titleBar, 0, "TopBar", "WindowBg", 6)
        makeClampedDraggable(titleBar, winOuter)

        -- Pixel Logo Icon + Title
        local logoWrap = create("Frame", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(10, 7),
            Size = UDim2.fromOffset(16, 16),
            ZIndex = 12,
        }, titleBar)
        renderPixelIcon(logoWrap, cfg.Icon or "Terminal", 2, "Accent")

        local titleLabel = create("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(32, 0),
            Size = UDim2.new(0, 0, 1, 0),
            AutomaticSize = Enum.AutomaticSize.X,
            Font = PIXEL_FONT,
            Text = title,
            TextSize = 16,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 12,
        }, titleBar)
        bindTheme(titleLabel, { TextColor3 = "Text" })

        local subLabel = create("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(32 + math.max(36, #title * 11) + 8, 2),
            Size = UDim2.new(0, 160, 1, 0),
            Font = MONO_FONT,
            Text = subtitle,
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 12,
        }, titleBar)
        bindTheme(subLabel, { TextColor3 = "TextMuted" })

        -- Window Control Buttons (Minimize & Hide/Close)
        local btnMin = create("TextButton", {
            Name = "MinimizeBtn",
            AutoButtonColor = false,
            BorderSizePixel = 0,
            Position = UDim2.new(1, -50, 0, 5),
            Size = UDim2.fromOffset(20, 20),
            Text = "",
            ZIndex = 12,
        }, titleBar)
        bindTheme(btnMin, { BackgroundColor3 = "ControlBg" })
        local minIcon = create("Frame", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(2, 2),
            Size = UDim2.fromOffset(16, 16),
            ZIndex = 13,
        }, btnMin)
        renderPixelIcon(minIcon, "Minimize", 2, "TextMuted")

        local btnClose = create("TextButton", {
            Name = "CloseBtn",
            AutoButtonColor = false,
            BorderSizePixel = 0,
            Position = UDim2.new(1, -26, 0, 5),
            Size = UDim2.fromOffset(20, 20),
            Text = "",
            ZIndex = 12,
        }, titleBar)
        bindTheme(btnClose, { BackgroundColor3 = "ControlBg" })
        local closeIcon = create("Frame", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(2, 2),
            Size = UDim2.fromOffset(16, 16),
            ZIndex = 13,
        }, btnClose)
        renderPixelIcon(closeIcon, "Close", 2, "Danger")

        -- Browser Tab Strip (32px) — strictly button-based section tabs, NO search bar
        local tabStrip = create("ScrollingFrame", {
            Name = "BrowserTabStrip",
            BorderSizePixel = 0,
            Position = UDim2.fromOffset(0, 32),
            Size = UDim2.new(1, 0, 0, 32),
            CanvasSize = UDim2.new(0, 0, 0, 0),
            AutomaticCanvasSize = Enum.AutomaticSize.X,
            ScrollBarThickness = 2,
            ScrollingDirection = Enum.ScrollingDirection.X,
            ZIndex = 11,
        }, winBody)
        bindTheme(tabStrip, { BackgroundColor3 = "TabBar", ScrollBarImageColor3 = "AccentDark" })

        create("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal,
            SortOrder = Enum.SortOrder.LayoutOrder,
            VerticalAlignment = Enum.VerticalAlignment.Bottom,
            Padding = UDim.new(0, 4),
        }, tabStrip)

        create("UIPadding", {
            PaddingLeft = UDim.new(0, 6),
            PaddingRight = UDim.new(0, 6),
            PaddingTop = UDim.new(0, 4),
        }, tabStrip)

        -- Breadcrumb / Section Header Strip (26px) — non-interactive URL-style indicator + Bookmarks (NO search!)
        local navStrip = create("Frame", {
            Name = "SectionNavStrip",
            BorderSizePixel = 0,
            Position = UDim2.fromOffset(0, 64),
            Size = UDim2.new(1, 0, 0, 26),
            ZIndex = 11,
        }, winBody)
        bindTheme(navStrip, { BackgroundColor3 = "TabActive" })

        local navDivider = create("Frame", {
            BorderSizePixel = 0,
            Position = UDim2.new(0, 0, 1, -1),
            Size = UDim2.new(1, 0, 0, 1),
            ZIndex = 12,
        }, navStrip)
        bindTheme(navDivider, { BackgroundColor3 = "InnerBorder" })

        local navPathLabel = create("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(12, 0),
            Size = UDim2.new(1, -166, 1, -1),
            Font = MONO_FONT,
            Text = baseUrl .. "home",
            TextSize = 12,
            TextTruncate = Enum.TextTruncate.AtEnd,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 12,
        }, navStrip)
        bindTheme(navPathLabel, { TextColor3 = "TextMuted" })

        local bookmarkHolder = create("Frame", {
            Name = "Bookmarks",
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -158, 0.5, 0),
            Size = UDim2.fromOffset(0, 19),
            AutomaticSize = Enum.AutomaticSize.X,
            ZIndex = 12,
        }, navStrip)
        create("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal,
            HorizontalAlignment = Enum.HorizontalAlignment.Right,
            VerticalAlignment = Enum.VerticalAlignment.Center,
            Padding = UDim.new(0, 4),
        }, bookmarkHolder)

        bookmarkHolder:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
            local bw = bookmarkHolder.AbsoluteSize.X
            navPathLabel.Size = UDim2.new(1, -(170 + bw), 1, -1)
        end)

        local keyHintLabel = create("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.new(1, -150, 0, 0),
            Size = UDim2.new(0, 138, 1, -1),
            Font = MONO_FONT,
            Text = "[" .. toggleKey.Name .. "] Toggle",
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Right,
            ZIndex = 12,
        }, navStrip)
        bindTheme(keyHintLabel, { TextColor3 = "TextMuted" })

        -- Content Viewport
        local contentArea = create("Frame", {
            Name = "ContentArea",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(0, 90),
            Size = UDim2.new(1, 0, 1, -90),
            ClipsDescendants = true,
            ZIndex = 11,
        }, winBody)

        -- Window Toggle / Center / AnimatedBg / Minimize behavior
        function Window:SetAnimatedBg(enabled)
            if animBg and animBg.SetEnabled then
                animBg:SetEnabled(enabled ~= false)
            end
        end
        function Window:SetVisible(state)
            self.Visible = state
            winOuter.Visible = state
            if not state then
                closeActivePopup()
            end
        end

        function Window:Toggle()
            self:SetVisible(not self.Visible)
        end

        -- Small #9: Center() method
        function Window:Center()
            local sz = winOuter.Size
            winOuter.Position = UDim2.new(0.5, -sz.X.Offset / 2, 0.5, -sz.Y.Offset / 2)
        end

        local pillWidth = math.max(210, 32 + math.max(36, #title * 11) + 64)
        btnMin.MouseButton1Click:Connect(function()
            Window.Minimized = not Window.Minimized
            closeActivePopup()
            if Window.Minimized then
                tabStrip.Visible = false
                navStrip.Visible = false
                contentArea.Visible = false
                subLabel.Visible = false
                tween(winOuter, 0.1, { Size = UDim2.fromOffset(pillWidth, 36) })
            else
                tween(winOuter, 0.1, { Size = Window.FullSize })
                subLabel.Visible = true
                tabStrip.Visible = true
                navStrip.Visible = true
                contentArea.Visible = true
            end
        end)

        btnClose.MouseButton1Click:Connect(function()
            Window:SetVisible(false)
        end)

        track(UserInputService.InputBegan:Connect(function(input, gp)
            if gp then return end
            if input.KeyCode == Window.ToggleKey then
                Window:Toggle()
            end
        end))

        -- ====================================================================
        -- Major #5: WINDOW BOOKMARKS (compact pinned quick-action buttons)
        -- ====================================================================

        function Window:AddBookmark(bmCfg)
            if type(bmCfg) == "string" then
                bmCfg = { Name = bmCfg }
            end
            bmCfg = bmCfg or {}
            local bName = bmCfg.Name or "Pin"
            local bIcon = bmCfg.Icon
            local cb = bmCfg.Callback or function() end

            local bmBtn = create("TextButton", {
                Name = "Bookmark_" .. bName,
                AutoButtonColor = false,
                BorderSizePixel = 0,
                Size = UDim2.fromOffset(0, 18),
                AutomaticSize = Enum.AutomaticSize.X,
                Text = "",
                ZIndex = 13,
            }, bookmarkHolder)
            bindTheme(bmBtn, { BackgroundColor3 = "ControlBg" })

            create("UIPadding", {
                PaddingLeft = UDim.new(0, 5),
                PaddingRight = UDim.new(0, 5),
            }, bmBtn)
            create("UIListLayout", {
                FillDirection = Enum.FillDirection.Horizontal,
                VerticalAlignment = Enum.VerticalAlignment.Center,
                Padding = UDim.new(0, 4),
            }, bmBtn)

            if bIcon then
                local iWrap = create("Frame", {
                    BackgroundTransparency = 1,
                    Size = UDim2.fromOffset(8, 8),
                    ZIndex = 14,
                }, bmBtn)
                renderPixelIcon(iWrap, bIcon, 1, "Accent")
            end

            local bLbl = create("TextLabel", {
                BackgroundTransparency = 1,
                Size = UDim2.fromOffset(0, 16),
                AutomaticSize = Enum.AutomaticSize.X,
                Font = MONO_FONT,
                Text = bName,
                TextSize = 11,
                ZIndex = 14,
            }, bmBtn)
            bindTheme(bLbl, { TextColor3 = "Text" })
            attachTooltip(bmBtn, bmCfg.Tooltip)

            bmBtn.MouseEnter:Connect(function()
                bindTheme(bmBtn, { BackgroundColor3 = "ControlHover" })
            end)
            bmBtn.MouseLeave:Connect(function()
                bindTheme(bmBtn, { BackgroundColor3 = "ControlBg" })
            end)
            bmBtn.MouseButton1Click:Connect(function()
                task.spawn(cb)
            end)

            local bmObj = {
                Button = bmBtn,
                SetText = function(_, txt)
                    bLbl.Text = tostring(txt)
                end,
            }
            table.insert(self.Bookmarks, bmObj)
            return bmObj
        end

        -- ====================================================================
        -- BROWSER TAB CREATION
        -- ====================================================================

        function Window:AddTab(tabCfg)
            if type(tabCfg) == "string" then
                tabCfg = { Name = tabCfg }
            end
            tabCfg = tabCfg or {}
            local tabName = tabCfg.Name or ("Tab " .. (#self.Tabs + 1))
            local iconName = tabCfg.Icon or "Terminal"
            local slug = string.lower((tabName:gsub("%s+", "-")))

            local Tab = {
                Name = tabName,
                Slug = slug,
                Sections = {},
                SubTabs = {},
                ActiveSubTab = nil,
                Disabled = false,
            }

            local baseTabWidth = math.max(96, #tabName * 8 + 46)

            local tabBtn = create("TextButton", {
                Name = "Tab_" .. tabName,
                AutoButtonColor = false,
                BorderSizePixel = 0,
                Size = UDim2.fromOffset(baseTabWidth, 28),
                Text = "",
                ZIndex = 12,
            }, tabStrip)
            bindTheme(tabBtn, { BackgroundColor3 = "TabInactive" })
            local tabGrad = applyPixelGradient(tabBtn, 90, "TabActive", "WindowBg", 6)
            if tabGrad then
                tabGrad.Enabled = false
            end

            local tabTopAccent = create("Frame", {
                BorderSizePixel = 0,
                Size = UDim2.new(1, 0, 0, 2),
                Visible = false,
                ZIndex = 13,
            }, tabBtn)
            bindTheme(tabTopAccent, { BackgroundColor3 = "Accent" })

            local tabIconWrap = create("Frame", {
                BackgroundTransparency = 1,
                Position = UDim2.fromOffset(10, 6),
                Size = UDim2.fromOffset(16, 16),
                ZIndex = 13,
            }, tabBtn)
            renderPixelIcon(tabIconWrap, iconName, 2, "TextMuted")

            local tabLbl = create("TextLabel", {
                BackgroundTransparency = 1,
                Position = UDim2.fromOffset(30, 2),
                Size = UDim2.new(1, -40, 1, -2),
                Font = PIXEL_FONT,
                Text = tabName,
                TextSize = 13,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 13,
            }, tabBtn)
            bindTheme(tabLbl, { TextColor3 = "TextMuted" })

            -- Major #5: Pixel Badge on Browser Tab
            local badgeFrame = create("Frame", {
                Name = "Badge",
                BorderSizePixel = 0,
                Position = UDim2.new(1, -10, 0.5, -7),
                AnchorPoint = Vector2.new(1, 0),
                Size = UDim2.fromOffset(20, 14),
                Visible = false,
                ZIndex = 14,
            }, tabBtn)
            bindTheme(badgeFrame, { BackgroundColor3 = "Accent" })

            local badgeLbl = create("TextLabel", {
                BackgroundTransparency = 1,
                Size = UDim2.fromScale(1, 1),
                Font = MONO_FONT,
                Text = "",
                TextSize = 10,
                ZIndex = 15,
            }, badgeFrame)
            bindTheme(badgeLbl, { TextColor3 = "WindowBg" })

            function Tab:SetBadge(text, colorKey)
                if text == nil or text == "" then
                    badgeFrame.Visible = false
                    tabBtn.Size = UDim2.fromOffset(baseTabWidth, 28)
                    tabLbl.Size = UDim2.new(1, -40, 1, -2)
                else
                    local str = tostring(text)
                    local bw = math.max(18, #str * 7 + 8)
                    badgeLbl.Text = str
                    badgeFrame.Size = UDim2.fromOffset(bw, 14)
                    badgeFrame.Visible = true
                    bindTheme(badgeFrame, { BackgroundColor3 = colorKey or "Accent" })
                    tabBtn.Size = UDim2.fromOffset(baseTabWidth + bw + 6, 28)
                    tabLbl.Size = UDim2.new(1, -(46 + bw), 1, -2)
                end
            end

            function Tab:SetDisabled(bool)
                self.Disabled = bool == true
                tabBtn.Active = not self.Disabled
                tabLbl.TextTransparency = self.Disabled and 0.55 or 0
                if self.Disabled and Window.ActiveTab == self then
                    for _, other in ipairs(Window.Tabs) do
                        if other ~= self and not other.Disabled then
                            other:Select()
                            break
                        end
                    end
                end
            end

            -- Tab Wrapper inside ContentArea (hosts either direct page OR subTabBar + subPages)
            local tabWrap = create("Frame", {
                Name = "TabWrap_" .. tabName,
                BackgroundTransparency = 1,
                Size = UDim2.fromScale(1, 1),
                Visible = false,
                ZIndex = 11,
            }, contentArea)

            local page, leftCol, rightCol = createColumnPage(
                tabWrap,
                "Page_" .. tabName,
                UDim2.fromOffset(0, 0),
                UDim2.fromScale(1, 1),
                true
            )

            local subTabBar = nil

            local function updateBreadcrumb()
                if Tab.ActiveSubTab then
                    navPathLabel.Text = baseUrl .. slug .. "/" .. Tab.ActiveSubTab.Slug
                else
                    navPathLabel.Text = baseUrl .. slug
                end
            end

            local function setActive(active)
                tabWrap.Visible = active
                tabTopAccent.Visible = active
                if tabGrad then
                    tabGrad.Enabled = active
                end
                bindTheme(tabBtn, { BackgroundColor3 = active and "TabActive" or "TabInactive" })
                bindTheme(tabLbl, { TextColor3 = active and "Text" or "TextMuted" })
                if active then
                    updateBreadcrumb()
                end
            end

            function Tab:Select()
                if self.Disabled then return end
                closeActivePopup()
                for _, other in ipairs(Window.Tabs) do
                    other._SetActive(false)
                end
                setActive(true)
                Window.ActiveTab = Tab
            end

            Tab._SetActive = setActive

            tabBtn.MouseButton1Click:Connect(function()
                Tab:Select()
            end)

            table.insert(self.Tabs, Tab)
            if #self.Tabs == 1 then
                Tab:Select()
            end

            -- ================================================================
            -- Major #1: SUB-TAB CREATION (Tab:AddSubTab)
            -- ================================================================

            function Tab:AddSubTab(subCfg)
                if type(subCfg) == "string" then
                    subCfg = { Name = subCfg }
                end
                subCfg = subCfg or {}
                local subName = subCfg.Name or ("Sub " .. (#self.SubTabs + 1))
                local subSlug = string.lower((subName:gsub("%s+", "-")))

                if not subTabBar then
                    page.Visible = false
                    subTabBar = create("ScrollingFrame", {
                        Name = "SubTabBar",
                        BorderSizePixel = 0,
                        Size = UDim2.new(1, 0, 0, 30),
                        CanvasSize = UDim2.new(0, 0, 0, 0),
                        AutomaticCanvasSize = Enum.AutomaticSize.X,
                        ScrollBarThickness = 0,
                        ScrollingDirection = Enum.ScrollingDirection.X,
                        ZIndex = 12,
                    }, tabWrap)
                    bindTheme(subTabBar, { BackgroundColor3 = "SectionHead" })

                    create("UIListLayout", {
                        FillDirection = Enum.FillDirection.Horizontal,
                        VerticalAlignment = Enum.VerticalAlignment.Center,
                        Padding = UDim.new(0, 6),
                    }, subTabBar)
                    create("UIPadding", {
                        PaddingLeft = UDim.new(0, 12),
                        PaddingRight = UDim.new(0, 12),
                        PaddingTop = UDim.new(0, 6),
                        PaddingBottom = UDim.new(0, 2),
                    }, subTabBar)

                    local subDiv = create("Frame", {
                        BorderSizePixel = 0,
                        Position = UDim2.fromOffset(0, 29),
                        Size = UDim2.new(1, 0, 0, 1),
                        ZIndex = 13,
                    }, tabWrap)
                    bindTheme(subDiv, { BackgroundColor3 = "InnerBorder" })
                end

                local pillBtn = create("TextButton", {
                    Name = "SubTab_" .. subName,
                    AutoButtonColor = false,
                    BorderSizePixel = 0,
                    Size = UDim2.fromOffset(0, 20),
                    AutomaticSize = Enum.AutomaticSize.X,
                    Font = MONO_FONT,
                    Text = subName,
                    TextSize = 11,
                    ZIndex = 13,
                }, subTabBar)
                create("UIPadding", {
                    PaddingLeft = UDim.new(0, 8),
                    PaddingRight = UDim.new(0, 8),
                }, pillBtn)
                bindTheme(pillBtn, { BackgroundColor3 = "ControlBg", TextColor3 = "TextMuted" })

                local subPage, subLeft, subRight = createColumnPage(
                    tabWrap,
                    "SubPage_" .. subName,
                    UDim2.fromOffset(0, 30),
                    UDim2.new(1, 0, 1, -30),
                    false
                )

                local SubTab = {
                    Name = subName,
                    Slug = subSlug,
                    Sections = {},
                }

                function SubTab:_SetActive(active)
                    subPage.Visible = active
                    bindTheme(pillBtn, {
                        BackgroundColor3 = active and "AccentDark" or "ControlBg",
                        TextColor3 = active and "Text" or "TextMuted",
                    })
                end

                function SubTab:Select()
                    closeActivePopup()
                    for _, other in ipairs(Tab.SubTabs) do
                        other:_SetActive(false)
                    end
                    self:_SetActive(true)
                    Tab.ActiveSubTab = self
                    if Window.ActiveTab == Tab then
                        updateBreadcrumb()
                    end
                end

                function SubTab:AddSection(secCfg)
                    return createSectionInColumns(secCfg, subLeft, subRight, self.Sections)
                end

                pillBtn.MouseButton1Click:Connect(function()
                    SubTab:Select()
                end)

                table.insert(self.SubTabs, SubTab)
                if #self.SubTabs == 1 then
                    SubTab:Select()
                end

                return SubTab
            end

            -- ================================================================
            -- SECTION / GROUPBOX BUILDER
            -- ================================================================

            function Tab:AddSection(secCfg)
                return createSectionInColumns(secCfg, leftCol, rightCol, self.Sections)
            end

            return Tab
        end

        table.insert(self.Windows, Window)
        return Window
    end

    return Ryn
end
