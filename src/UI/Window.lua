--[[
    Ryn UI Library - Window, Browser-Tab Architecture & Controls
    Provides Ryn:CreateWindow(cfg) with strictly button-based browser tabs
    (no search bar), optional sub-tabs, bookmarks, 2-column sections, and overlay-rendered popups.
]]

return function(Ryn)
    local Services = Ryn._Services
    local UserInputService = Services.UserInputService
    local RunService = Services.RunService
    local TweenService = Services.TweenService or Services.getService("TweenService")
    local TextService = nil
    pcall(function()
        TextService = Services.TextService or Services.getService("TextService")
    end)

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

    -- Control Bookmark & Most-Used Registry
    Ryn._ControlMeta = Ryn._ControlMeta or {}
    Ryn._Bookmarks = Ryn._Bookmarks or {}
    Ryn._BookmarkListeners = Ryn._BookmarkListeners or {}

    local function notifyBookmarkListeners()
        for i = #Ryn._BookmarkListeners, 1, -1 do
            local fn = Ryn._BookmarkListeners[i]
            if type(fn) == "function" then
                local ok = pcall(fn)
                if not ok then
                    table.remove(Ryn._BookmarkListeners, i)
                end
            else
                table.remove(Ryn._BookmarkListeners, i)
            end
        end
    end

    function Ryn:RegisterControlMeta(key, meta)
        if not key then return end
        local existing = self._ControlMeta[key]
        if existing then
            existing.Name = meta.Name or existing.Name
            existing.Kind = meta.Kind or existing.Kind
            existing.Option = meta.Option or existing.Option
            existing.Invoke = meta.Invoke or existing.Invoke
        else
            self._ControlMeta[key] = {
                Key = key,
                Name = meta.Name or tostring(key),
                Kind = meta.Kind or "Control",
                Option = meta.Option,
                Invoke = meta.Invoke,
                Uses = 0,
                HiddenFromHome = false,
            }
        end
    end

    function Ryn:ToggleBookmark(key)
        if not key or not self._ControlMeta[key] then return end
        local meta = self._ControlMeta[key]
        if self._Bookmarks[key] then
            self._Bookmarks[key] = nil
            if self.Notify then
                self:Notify({ Title = "Bookmarks", Content = "Removed " .. meta.Name, Type = "Info", Duration = 1.5 })
            end
        else
            self._Bookmarks[key] = true
            meta.HiddenFromHome = false
            if self.Notify then
                self:Notify({ Title = "Bookmarks", Content = "Pinned " .. meta.Name .. " to Home", Type = "Success", Duration = 1.5 })
            end
        end
        notifyBookmarkListeners()
    end

    function Ryn:RemoveBookmark(key)
        if not key then return end
        self._Bookmarks[key] = nil
        local meta = self._ControlMeta[key]
        if meta then
            meta.HiddenFromHome = true
            if self.Notify then
                self:Notify({ Title = "Home", Content = "Removed " .. meta.Name .. " from Home", Type = "Info", Duration = 1.5 })
            end
        end
        notifyBookmarkListeners()
    end

    function Ryn:RecordControlUse(key)
        if self._SuppressRecordUse then return end
        local meta = key and self._ControlMeta[key]
        if not meta then return end
        meta.Uses = (meta.Uses or 0) + 1
        meta.LastUsed = os.clock()
        notifyBookmarkListeners()
    end

    local function attachBookmarkRightClick(guiObj, key)
        if not guiObj or not key then return end
        guiObj.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton2 then
                Ryn:ToggleBookmark(key)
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

        local function updateSVFromMouse()
            local pos = UserInputService:GetMouseLocation()
            s = math.clamp((pos.X - svCanvas.AbsolutePosition.X) / math.max(1, svCanvas.AbsoluteSize.X), 0, 1)
            v = 1 - math.clamp((pos.Y - svCanvas.AbsolutePosition.Y) / math.max(1, svCanvas.AbsoluteSize.Y), 0, 1)
            applyColor()
        end

        local function updateHueFromMouse()
            local pos = UserInputService:GetMouseLocation()
            h = math.clamp((pos.Y - hueBar.AbsolutePosition.Y) / math.max(1, hueBar.AbsoluteSize.Y), 0, 1)
            applyColor()
        end

        svCanvas.InputBegan:Connect(function(inp)
            if inp.UserInputType == Enum.UserInputType.MouseButton1 then
                dragSV = true
                updateSVFromMouse()
            end
        end)
        hueBar.InputBegan:Connect(function(inp)
            if inp.UserInputType == Enum.UserInputType.MouseButton1 then
                dragHue = true
                updateHueFromMouse()
            end
        end)

        local moveConn = track(UserInputService.InputChanged:Connect(function(inp)
            if inp.UserInputType == Enum.UserInputType.MouseMovement then
                if dragSV then
                    updateSVFromMouse()
                elseif dragHue then
                    updateHueFromMouse()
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
    local function createSectionInColumns(secCfg, leftCol, rightCol, sectionsList, windowState)
        if type(secCfg) == "string" then
            secCfg = { Name = secCfg }
        end
        secCfg = secCfg or {}
        local secName = secCfg.Name or "Section"
        local side = secCfg.Side or (#sectionsList % 2 == 0 and "Left" or "Right")
        local parentCol = (string.lower(side) == "right") and rightCol or leftCol
        local baseTrans = (windowState and windowState.transparency) or 0.35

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
            BackgroundTransparency = math.clamp(baseTrans * 0.72, 0, 0.85),
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            ZIndex = 12,
        }, secInner)
        bindTheme(secBody, { BackgroundColor3 = "SectionBg" })
        create("UIListLayout", {
            SortOrder = Enum.SortOrder.LayoutOrder,
        }, secBody)

        -- Header (collapsible)
        local secHead = create("Frame", {
            BorderSizePixel = 0,
            BackgroundTransparency = math.clamp(baseTrans * 0.43, 0, 0.85),
            LayoutOrder = 1,
            Size = UDim2.new(1, 0, 0, 20),
            ZIndex = 13,
        }, secBody)
        bindTheme(secHead, { BackgroundColor3 = "SectionHead" })
        applyPixelGradient(secHead, 0, "SectionHead", "SectionBg", 6)

        if windowState then
            table.insert(windowState.sectionBodies, secBody)
            table.insert(windowState.sectionHeads, secHead)
        end

        local headPip = create("Frame", {
            BorderSizePixel = 0,
            Position = UDim2.fromOffset(7, 6),
            Size = UDim2.fromOffset(4, 8),
            ZIndex = 14,
        }, secHead)
        bindTheme(headPip, { BackgroundColor3 = "Accent" })

        local headLbl = create("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(16, 0),
            Size = UDim2.new(1, -42, 1, 0),
            Font = PIXEL_FONT,
            Text = secName,
            TextSize = 11,
            TextTruncate = Enum.TextTruncate.AtEnd,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 14,
        }, secHead)
        bindTheme(headLbl, { TextColor3 = "Text" })

        local collapseLbl = create("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.new(1, -24, 0, 0),
            Size = UDim2.fromOffset(20, 20),
            Font = MONO_FONT,
            Text = "[-]",
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Right,
            ZIndex = 14,
        }, secHead)
        bindTheme(collapseLbl, { TextColor3 = "TextMuted" })

        local collapseBtn = create("TextButton", {
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            Text = "",
            ZIndex = 15,
        }, secHead)

        local itemsHolder = create("Frame", {
            Name = "Items",
            BackgroundTransparency = 1,
            LayoutOrder = 2,
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            ZIndex = 13,
        }, secBody)

        local isCollapsed = secCfg.Collapsed == true
        if isCollapsed then
            itemsHolder.Visible = false
            collapseLbl.Text = "[+]"
        end
        collapseBtn.MouseButton1Click:Connect(function()
            isCollapsed = not isCollapsed
            itemsHolder.Visible = not isCollapsed
            collapseLbl.Text = isCollapsed and "[+]" or "[-]"
        end)

        create("UIListLayout", {
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 5),
        }, itemsHolder)

        create("UIPadding", {
            PaddingLeft = UDim.new(0, 8),
            PaddingRight = UDim.new(0, 8),
            PaddingTop = UDim.new(0, 6),
            PaddingBottom = UDim.new(0, 6),
        }, itemsHolder)

        local Section = {}
        table.insert(sectionsList, Section)

        -- ------------------------------------------------------------
        -- LABEL / DIVIDER
        -- ------------------------------------------------------------
        function Section:AddLabel(text)
            local lbl = create("TextLabel", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 15),
                Font = MONO_FONT,
                Text = tostring(text or ""),
                TextSize = 11,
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
                Size = UDim2.new(1, 0, 0, 22),
                ZIndex = 14,
            }, "OuterBorder", "InnerBorder", "ControlBg")

            local btn = create("TextButton", {
                BackgroundTransparency = 1,
                Size = UDim2.fromScale(1, 1),
                Font = PIXEL_FONT,
                Text = bName,
                TextSize = 11,
                ZIndex = 15,
            }, body)
            bindTheme(btn, { TextColor3 = "Text" })
            attachTooltip(btn, btnCfg.Tooltip)

            local controlKey = btnCfg.Flag or ("btn:" .. tostring(secName or "") .. ":" .. bName .. ":" .. tostring(#itemsHolder:GetChildren()))
            Ryn:RegisterControlMeta(controlKey, {
                Name = bName,
                Kind = "Button",
                Invoke = function()
                    Ryn:RecordControlUse(controlKey)
                    task.spawn(cb)
                end,
            })
            attachBookmarkRightClick(btn, controlKey)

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
                Ryn:RecordControlUse(controlKey)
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
                Size = UDim2.new(1, 0, 0, 18),
                Text = "",
                ZIndex = 14,
            }, itemsHolder)

            local rightOffset = 34 -- 28px switch + 6px margin

            local lbl = create("TextLabel", {
                BackgroundTransparency = 1,
                Position = UDim2.fromOffset(0, 0),
                Size = UDim2.new(1, -38, 1, 0),
                Font = MONO_FONT,
                Text = tName,
                TextSize = 11,
                TextTruncate = Enum.TextTruncate.AtEnd,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 15,
            }, row)
            bindTheme(lbl, { TextColor3 = "Text" })
            attachTooltip(row, togCfg.Tooltip)

            -- Pixel switch (28x14)
            local swOuter, swBody = createPixelBox(row, {
                Name = "Switch",
                Position = UDim2.new(1, -28, 0.5, -7),
                Size = UDim2.fromOffset(28, 14),
                ZIndex = 15,
            }, "OuterBorder", "InnerBorder", "ControlBg")

            local pip = create("Frame", {
                BorderSizePixel = 0,
                Position = UDim2.fromOffset(2, 2),
                Size = UDim2.fromOffset(8, 6),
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
                    tween(pip, 0.08, { Position = UDim2.fromOffset(14, 2) })
                else
                    bindTheme(pip, { BackgroundColor3 = "TextMuted" })
                    bindTheme(swBody, { BackgroundColor3 = "ControlBg" })
                    tween(pip, 0.08, { Position = UDim2.fromOffset(2, 2) })
                end
                if not silent then
                    Ryn:RecordControlUse(flag)
                    task.spawn(cb, self.Value)
                    notifyBookmarkListeners()
                end
            end

            -- Small #3: Inline Keybind badge on toggle row (Toggle / Hold only)
            function ToggleObj:AddKeybind(kbCfg)
                kbCfg = kbCfg or {}
                local kbFlag = kbCfg.Flag or (flag .. "_Keybind")
                local kbDefault = kbCfg.Default or Enum.KeyCode.None
                local kbMode = kbCfg.Mode or "Toggle"
                local kbCb = kbCfg.Callback or function() end

                local modes = { "Toggle", "Hold" }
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

                local _, kbBody = createPixelBox(row, {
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
                attachTooltip(kbBtn, kbCfg.Tooltip or "LMB: Bind | RMB: Toggle/Hold")

                local KeyObj = {
                    Value = kbDefault,
                    Mode = kbMode,
                    Type = "Keybind",
                }
                local listening = false

                local function matchesBound(input, bound)
                    if not bound or bound == Enum.KeyCode.None then
                        return false
                    end
                    if bound.EnumType == Enum.KeyCode then
                        return input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == bound
                    elseif bound.EnumType == Enum.UserInputType then
                        return input.UserInputType == bound
                    end
                    return false
                end

                local function formatBadge()
                    local kName = "None"
                    if KeyObj.Value and KeyObj.Value ~= Enum.KeyCode.None then
                        if KeyObj.Value == Enum.UserInputType.MouseButton2 then
                            kName = "RMB"
                        elseif KeyObj.Value == Enum.UserInputType.MouseButton3 then
                            kName = "MMB"
                        else
                            kName = KeyObj.Value.Name
                        end
                    end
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
                        self.Mode = (string.lower(tostring(mode)) == "hold") and "Hold" or "Toggle"
                        modeIdx = (self.Mode == "Hold") and 2 or 1
                        if self.Mode == "Hold" and ToggleObj.Value then
                            ToggleObj:Set(false)
                        end
                    end
                    formatBadge()
                end

                kbBtn.MouseButton1Down:Connect(function()
                    listening = true
                    kbBtn.Text = "..."
                end)

                kbBtn.MouseButton2Down:Connect(function()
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
                        elseif input.UserInputType == Enum.UserInputType.MouseButton2
                            or input.UserInputType == Enum.UserInputType.MouseButton3 then
                            listening = false
                            KeyObj:Set(input.UserInputType)
                        end
                        return
                    end

                    if matchesBound(input, KeyObj.Value) then
                        if gp and UserInputService:GetFocusedTextBox() ~= nil then
                            return
                        end
                        if KeyObj.Mode == "Toggle" then
                            ToggleObj:Set(not ToggleObj.Value)
                        elseif KeyObj.Mode == "Hold" then
                            ToggleObj:Set(true)
                        end
                        task.spawn(kbCb, KeyObj.Value, KeyObj.Mode)
                    end
                end))

                track(UserInputService.InputEnded:Connect(function(input)
                    if KeyObj.Mode == "Hold" and matchesBound(input, KeyObj.Value) then
                        ToggleObj:Set(false)
                    end
                end))

                track(UserInputService.WindowFocusReleased:Connect(function()
                    if KeyObj.Mode == "Hold" and ToggleObj.Value then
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
            Ryn:RegisterControlMeta(flag, {
                Name = tName,
                Kind = "Toggle",
                Option = ToggleObj,
                Invoke = function()
                    ToggleObj:Set(not ToggleObj.Value)
                end,
            })
            attachBookmarkRightClick(row, flag)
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
                Size = UDim2.new(1, 0, 0, 30),
                ZIndex = 14,
            }, itemsHolder)
            attachTooltip(wrap, sldCfg.Tooltip)

            local lbl = create("TextLabel", {
                BackgroundTransparency = 1,
                Size = UDim2.new(0.6, 0, 0, 14),
                Font = MONO_FONT,
                Text = sName,
                TextSize = 11,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 15,
            }, wrap)
            bindTheme(lbl, { TextColor3 = "Text" })

            -- Click-to-type exact numeric input
            local valBox = create("TextBox", {
                BackgroundTransparency = 1,
                Position = UDim2.new(0.6, 0, 0, 0),
                Size = UDim2.new(0.4, 0, 0, 14),
                Font = MONO_FONT,
                Text = tostring(default) .. suffix,
                TextSize = 11,
                ClearTextOnFocus = false,
                TextXAlignment = Enum.TextXAlignment.Right,
                ZIndex = 15,
            }, wrap)
            bindTheme(valBox, { TextColor3 = "Accent" })

            -- [-] nudge button
            local _, minusBody = createPixelBox(wrap, {
                Name = "MinusBtn",
                Position = UDim2.fromOffset(0, 16),
                Size = UDim2.fromOffset(14, 12),
                ZIndex = 15,
            }, "OuterBorder", "InnerBorder", "ControlBg")
            local minusBtn = create("TextButton", {
                BackgroundTransparency = 1,
                Size = UDim2.fromScale(1, 1),
                Font = MONO_FONT,
                Text = "-",
                TextSize = 11,
                ZIndex = 16,
            }, minusBody)
            bindTheme(minusBtn, { TextColor3 = "Text" })

            local barOuter, barBody = createPixelBox(wrap, {
                Name = "Bar",
                Position = UDim2.fromOffset(18, 16),
                Size = UDim2.new(1, -36, 0, 12),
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
                Position = UDim2.new(1, -14, 0, 16),
                Size = UDim2.fromOffset(14, 12),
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

            local dragging = false

            local function roundStep(n)
                if not step or step <= 0 then
                    return math.clamp(n, minV, maxV)
                end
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
                    if not dragging then
                        Ryn:RecordControlUse(flag)
                    end
                    task.spawn(cb, num)
                    if not dragging then
                        notifyBookmarkListeners()
                    end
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
                if input.UserInputType == Enum.UserInputType.MouseButton1 and dragging then
                    dragging = false
                    Ryn:RecordControlUse(flag)
                end
            end))

            SliderObj:Set(default, true)
            Ryn.Options[flag] = SliderObj
            Ryn:RegisterControlMeta(flag, {
                Name = sName,
                Kind = "Slider",
                Option = SliderObj,
            })
            attachBookmarkRightClick(wrap, flag)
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
                Size = UDim2.new(1, 0, 0, 36),
                ZIndex = 14,
            }, itemsHolder)

            local lbl = create("TextLabel", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 14),
                Font = MONO_FONT,
                Text = dName,
                TextSize = 11,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 15,
            }, wrap)
            bindTheme(lbl, { TextColor3 = "Text" })

            local boxOuter, boxBody = createPixelBox(wrap, {
                Name = "Trigger",
                Position = UDim2.fromOffset(0, 15),
                Size = UDim2.new(1, 0, 0, 20),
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
                    Ryn:RecordControlUse(flag)
                    task.spawn(cb, self.Value)
                    notifyBookmarkListeners()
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

                    optBtn.MouseButton1Down:Connect(function()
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
            Ryn:RegisterControlMeta(flag, {
                Name = dName,
                Kind = "Dropdown",
                Option = DropdownObj,
            })
            attachBookmarkRightClick(triggerBtn, flag)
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
                    Ryn:RecordControlUse(flag)
                    task.spawn(cb, self.Value)
                    notifyBookmarkListeners()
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

        -- ------------------------------------------------------------
        -- BOOKMARK & MOST-USED LIST (Home Tab)
        -- ------------------------------------------------------------
        function Section:AddBookmarkList(bmCfg)
            bmCfg = bmCfg or {}
            local listHeight = tonumber(bmCfg.Height) or 220
            local maxRecent = tonumber(bmCfg.MaxRecent) or 6

            local wrap = create("Frame", {
                Name = "BookmarkList",
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, listHeight + 20),
                ZIndex = 14,
            }, itemsHolder)

            local headerBar = create("Frame", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 16),
                ZIndex = 15,
            }, wrap)

            local hint = create("TextLabel", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, -46, 1, 0),
                Font = MONO_FONT,
                Text = "RMB control to pin • RMB row to remove",
                TextSize = 10,
                TextTruncate = Enum.TextTruncate.AtEnd,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 15,
            }, headerBar)
            bindTheme(hint, { TextColor3 = "TextMuted" })

            local clearBtn = create("TextButton", {
                BackgroundTransparency = 1,
                Position = UDim2.new(1, -44, 0, 0),
                Size = UDim2.fromOffset(44, 16),
                Font = MONO_FONT,
                Text = "[Clear]",
                TextSize = 10,
                TextXAlignment = Enum.TextXAlignment.Right,
                ZIndex = 16,
            }, headerBar)
            bindTheme(clearBtn, { TextColor3 = "TextMuted" })
            clearBtn.MouseButton1Click:Connect(function()
                for key, meta in pairs(Ryn._ControlMeta) do
                    Ryn._Bookmarks[key] = nil
                    meta.Uses = 0
                    meta.HiddenFromHome = false
                end
                notifyBookmarkListeners()
            end)

            local _, boxBody = createPixelBox(wrap, {
                Name = "BookmarkContainer",
                Position = UDim2.fromOffset(0, 18),
                Size = UDim2.new(1, 0, 0, listHeight),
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
                PaddingLeft = UDim.new(0, 4),
                PaddingRight = UDim.new(0, 4),
                PaddingTop = UDim.new(0, 4),
                PaddingBottom = UDim.new(0, 4),
            }, scroll)

            local BookmarkObj = { Type = "BookmarkList" }
            local rows = {}

            local function formatState(meta)
                if meta.Kind == "Toggle" and meta.Option then
                    return meta.Option.Value and "ON" or "OFF", meta.Option.Value and "Success" or "TextMuted"
                elseif meta.Kind == "Slider" and meta.Option then
                    return tostring(meta.Option.Value), "Accent"
                elseif meta.Kind == "Dropdown" and meta.Option then
                    local v = meta.Option.Value
                    if type(v) == "table" then
                        return "Multi", "Accent"
                    end
                    return tostring(v or "..."), "Accent"
                end
                return "RUN", "Accent"
            end

            function BookmarkObj:Refresh()
                if not scroll or not scroll.Parent then return end
                for _, r in ipairs(rows) do
                    if r and r.Parent then r:Destroy() end
                end
                table.clear(rows)

                local pinned = {}
                local recent = {}
                for key, meta in pairs(Ryn._ControlMeta) do
                    if Ryn._Bookmarks[key] then
                        table.insert(pinned, meta)
                    elseif not meta.HiddenFromHome and (meta.Uses or 0) > 0 then
                        table.insert(recent, meta)
                    end
                end

                table.sort(pinned, function(a, b) return a.Name < b.Name end)
                table.sort(recent, function(a, b)
                    if a.Uses ~= b.Uses then return a.Uses > b.Uses end
                    return (a.LastUsed or 0) > (b.LastUsed or 0)
                end)

                local combined = {}
                for _, m in ipairs(pinned) do
                    table.insert(combined, { meta = m, isPinned = true })
                end
                for i = 1, math.min(#recent, maxRecent) do
                    table.insert(combined, { meta = recent[i], isPinned = false })
                end

                if #combined == 0 then
                    local empty = create("TextLabel", {
                        BackgroundTransparency = 1,
                        Size = UDim2.new(1, 0, 0, 32),
                        Font = MONO_FONT,
                        Text = "No pinned or used controls yet.",
                        TextSize = 11,
                        TextXAlignment = Enum.TextXAlignment.Center,
                        ZIndex = 17,
                    }, scroll)
                    bindTheme(empty, { TextColor3 = "TextMuted" })
                    table.insert(rows, empty)
                    return
                end

                for idx, item in ipairs(combined) do
                    local meta = item.meta
                    local rowBtn = create("TextButton", {
                        Name = "BmRow_" .. idx,
                        LayoutOrder = idx,
                        BackgroundTransparency = 1,
                        BorderSizePixel = 0,
                        Size = UDim2.new(1, 0, 0, 20),
                        Text = "",
                        AutoButtonColor = false,
                        ZIndex = 17,
                    }, scroll)

                    local glyph = item.isPinned and "★" or "•"
                    local nameLbl = create("TextLabel", {
                        BackgroundTransparency = 1,
                        Position = UDim2.fromOffset(4, 0),
                        Size = UDim2.new(1, -64, 1, 0),
                        Font = MONO_FONT,
                        Text = glyph .. " " .. meta.Name,
                        TextSize = 11,
                        TextTruncate = Enum.TextTruncate.AtEnd,
                        TextXAlignment = Enum.TextXAlignment.Left,
                        ZIndex = 18,
                    }, rowBtn)
                    bindTheme(nameLbl, { TextColor3 = item.isPinned and "Accent" or "Text" })

                    local stateTxt, stateColor = formatState(meta)
                    local stateLbl = create("TextLabel", {
                        BackgroundTransparency = 1,
                        Position = UDim2.new(1, -56, 0, 0),
                        Size = UDim2.fromOffset(52, 20),
                        Font = MONO_FONT,
                        Text = stateTxt,
                        TextSize = 10,
                        TextTruncate = Enum.TextTruncate.AtEnd,
                        TextXAlignment = Enum.TextXAlignment.Right,
                        ZIndex = 18,
                    }, rowBtn)
                    bindTheme(stateLbl, { TextColor3 = stateColor })

                    local sep = create("Frame", {
                        BorderSizePixel = 0,
                        Position = UDim2.new(0, 2, 1, -1),
                        Size = UDim2.new(1, -4, 0, 1),
                        BackgroundTransparency = 0.65,
                        ZIndex = 17,
                    }, rowBtn)
                    bindTheme(sep, { BackgroundColor3 = "InnerBorder" })

                    rowBtn.MouseEnter:Connect(function()
                        rowBtn.BackgroundTransparency = 0.35
                        bindTheme(rowBtn, { BackgroundColor3 = "ControlHover" })
                    end)
                    rowBtn.MouseLeave:Connect(function()
                        rowBtn.BackgroundTransparency = 1
                    end)
                    rowBtn.MouseButton1Click:Connect(function()
                        if meta.Invoke then
                            meta.Invoke()
                        elseif Ryn._OpenCommandBar then
                            Ryn._OpenCommandBar(meta.Name .. " ")
                        end
                    end)
                    rowBtn.InputBegan:Connect(function(input)
                        if input.UserInputType == Enum.UserInputType.MouseButton2 then
                            Ryn:RemoveBookmark(meta.Key)
                        end
                    end)

                    table.insert(rows, rowBtn)
                end
            end

            local refreshPending = false
            table.insert(Ryn._BookmarkListeners, function()
                if not wrap or not wrap.Parent then
                    error("detached")
                end
                if refreshPending then return end
                refreshPending = true
                task.defer(function()
                    refreshPending = false
                    if wrap and wrap.Parent then
                        BookmarkObj:Refresh()
                    end
                end)
            end)

            task.defer(function()
                BookmarkObj:Refresh()
            end)

            return BookmarkObj
        end

        -- ------------------------------------------------------------
        -- LAZY SERVER BROWSER (8 per page + 8 regions)
        -- ------------------------------------------------------------
        function Section:AddServerBrowser(sbCfg)
            sbCfg = sbCfg or {}
            local listHeight = tonumber(sbCfg.Height) or 225
            local pageSize = tonumber(sbCfg.PageSize) or 8
            local regions = (Ryn.Utility and Ryn.Utility.Regions) or {
                "NA-East", "NA-West", "EU-West", "EU-Central",
                "AP-East", "AP-South", "SA-East", "OC-Sydney",
            }
            local regionChoices = { "All" }
            for _, r in ipairs(regions) do
                table.insert(regionChoices, r)
            end
            local regionIdx = 1

            local wrap = create("Frame", {
                Name = "ServerBrowser",
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, listHeight + 44),
                ZIndex = 14,
            }, itemsHolder)

            -- Top filter + refresh row
            local topBar = create("Frame", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 22),
                ZIndex = 15,
            }, wrap)

            local _, regBody = createPixelBox(topBar, {
                Name = "RegionFilter",
                Position = UDim2.fromOffset(0, 0),
                Size = UDim2.new(0.65, -4, 1, 0),
                ZIndex = 15,
            }, "OuterBorder", "InnerBorder", "ControlBg")
            local regBtn = create("TextButton", {
                BackgroundTransparency = 1,
                Size = UDim2.fromScale(1, 1),
                Font = MONO_FONT,
                Text = "Region: All (8)",
                TextSize = 11,
                ZIndex = 16,
            }, regBody)
            bindTheme(regBtn, { TextColor3 = "Text" })

            local _, refBody = createPixelBox(topBar, {
                Name = "RefreshBtn",
                Position = UDim2.new(0.65, 2, 0, 0),
                Size = UDim2.new(0.35, -2, 1, 0),
                ZIndex = 15,
            }, "OuterBorder", "InnerBorder", "ControlBg")
            local refBtn = create("TextButton", {
                BackgroundTransparency = 1,
                Size = UDim2.fromScale(1, 1),
                Font = PIXEL_FONT,
                Text = "Refresh",
                TextSize = 10,
                ZIndex = 16,
            }, refBody)
            bindTheme(refBtn, { TextColor3 = "Accent" })

            local statusLbl = create("TextLabel", {
                BackgroundTransparency = 1,
                Position = UDim2.fromOffset(0, 24),
                Size = UDim2.new(1, 0, 0, 14),
                Font = MONO_FONT,
                Text = "Loading servers...",
                TextSize = 10,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 15,
            }, wrap)
            bindTheme(statusLbl, { TextColor3 = "TextMuted" })

            local _, boxBody = createPixelBox(wrap, {
                Name = "ServerContainer",
                Position = UDim2.fromOffset(0, 40),
                Size = UDim2.new(1, 0, 0, listHeight),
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
                Padding = UDim.new(0, 3),
            }, scroll)
            create("UIPadding", {
                PaddingLeft = UDim.new(0, 5),
                PaddingRight = UDim.new(0, 5),
                PaddingTop = UDim.new(0, 5),
                PaddingBottom = UDim.new(0, 5),
            }, scroll)

            local allFetched = {}
            local nextCursor = nil
            local displayedCount = 0
            local targetLimit = pageSize
            local isFetching = false
            local rowFrames = {}

            local function clearRows()
                for _, rf in ipairs(rowFrames) do
                    if rf and rf.Parent then rf:Destroy() end
                end
                table.clear(rowFrames)
                displayedCount = 0
            end

            local function getFilteredServers()
                local activeRegion = regionChoices[regionIdx]
                if activeRegion == "All" then
                    return allFetched
                end
                local filtered = {}
                for _, srv in ipairs(allFetched) do
                    if srv.region == activeRegion then
                        table.insert(filtered, srv)
                    end
                end
                return filtered
            end

            local function renderRows()
                clearRows()
                local list = getFilteredServers()
                local count = math.min(#list, targetLimit)
                for i = 1, count do
                    local srv = list[i]
                    local outer, rBody = createPixelBox(scroll, {
                        Name = "SrvRow_" .. i,
                        LayoutOrder = i,
                        Size = UDim2.new(1, 0, 0, 26),
                        ZIndex = 17,
                    }, "OuterBorder", "InnerBorder", "ControlBg")

                    local infoLbl = create("TextLabel", {
                        BackgroundTransparency = 1,
                        Position = UDim2.fromOffset(6, 0),
                        Size = UDim2.new(1, -56, 1, 0),
                        Font = MONO_FONT,
                        Text = string.format("[%s] %d/%d • %dms", tostring(srv.region), tonumber(srv.playing) or 0, tonumber(srv.maxPlayers) or 0, tonumber(srv.ping) or 0),
                        TextSize = 10,
                        TextTruncate = Enum.TextTruncate.AtEnd,
                        TextXAlignment = Enum.TextXAlignment.Left,
                        ZIndex = 18,
                    }, rBody)
                    bindTheme(infoLbl, { TextColor3 = srv.isCurrent and "Success" or "Text" })

                    local _, jBody = createPixelBox(rBody, {
                        Name = "JoinBtn",
                        Position = UDim2.new(1, -48, 0.5, -9),
                        Size = UDim2.fromOffset(44, 18),
                        ZIndex = 18,
                    }, "OuterBorder", "InnerBorder", srv.isCurrent and "AccentDark" or "ControlHover")

                    local jBtn = create("TextButton", {
                        BackgroundTransparency = 1,
                        Size = UDim2.fromScale(1, 1),
                        Font = PIXEL_FONT,
                        Text = srv.isCurrent and "Here" or "Join",
                        TextSize = 9,
                        ZIndex = 19,
                    }, jBody)
                    bindTheme(jBtn, { TextColor3 = srv.isCurrent and "Success" or "Accent" })

                    jBtn.MouseButton1Click:Connect(function()
                        if Ryn.Utility and Ryn.Utility.JoinServer then
                            Ryn.Utility:JoinServer(srv.id)
                        end
                    end)

                    table.insert(rowFrames, outer)
                end
                displayedCount = count
                local activeRegion = regionChoices[regionIdx]
                statusLbl.Text = string.format("Showing %d/%d • %s%s", displayedCount, #list, activeRegion, nextCursor and " (scroll for more)" or "")
            end

            local function fetchMore(reset)
                if isFetching or not (Ryn.Utility and Ryn.Utility.FetchServers) then return end
                isFetching = true
                if reset then
                    allFetched = {}
                    nextCursor = nil
                    targetLimit = pageSize
                    statusLbl.Text = "Fetching servers..."
                else
                    statusLbl.Text = "Loading 8 more servers..."
                end

                task.spawn(function()
                    local res = Ryn.Utility:FetchServers(nextCursor)
                    if res and res.servers then
                        for _, srv in ipairs(res.servers) do
                            table.insert(allFetched, srv)
                        end
                        nextCursor = res.nextCursor
                    end
                    isFetching = false
                    renderRows()
                end)
            end

            regBtn.MouseButton1Click:Connect(function()
                regionIdx = (regionIdx % #regionChoices) + 1
                local activeRegion = regionChoices[regionIdx]
                regBtn.Text = activeRegion == "All" and "Region: All (8)" or ("Region: " .. activeRegion)
                targetLimit = pageSize
                renderRows()
            end)

            refBtn.MouseButton1Click:Connect(function()
                fetchMore(true)
            end)

            scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
                if isFetching then return end
                local maxY = scroll.AbsoluteCanvasSize.Y - scroll.AbsoluteWindowSize.Y
                if maxY > 0 and scroll.CanvasPosition.Y >= maxY - 12 then
                    local filtered = getFilteredServers()
                    if targetLimit < #filtered then
                        targetLimit = targetLimit + pageSize
                        renderRows()
                    elseif nextCursor then
                        targetLimit = targetLimit + pageSize
                        fetchMore(false)
                    end
                end
            end)

            task.defer(function()
                fetchMore(true)
            end)

            return {
                Type = "ServerBrowser",
                Refresh = function()
                    fetchMore(true)
                end,
            }
        end

        return Section
    end

    -- Helper to create a responsive 1/2-column ScrollingFrame page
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

        local columnsWrap = create("Frame", {
            Name = "Columns",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(12, 10),
            Size = UDim2.new(1, -28, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            ZIndex = 11,
        }, page)
        create("UIPadding", {
            PaddingBottom = UDim.new(0, 12),
        }, columnsWrap)

        local leftCol = create("Frame", {
            Name = "LeftColumn",
            BackgroundTransparency = 1,
            Position = UDim2.new(0, 0, 0, 0),
            Size = UDim2.new(0.5, -6, 0, 0),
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
            Position = UDim2.new(0.5, 6, 0, 0),
            Size = UDim2.new(0.5, -6, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            ZIndex = 11,
        }, columnsWrap)
        create("UIListLayout", {
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 10),
        }, rightCol)

        local isSingleCol = false
        local function updateColumnLayout()
            local w = page.AbsoluteSize.X
            if w > 0 and w < 460 then
                isSingleCol = true
                leftCol.Position = UDim2.fromOffset(0, 0)
                leftCol.Size = UDim2.new(1, 0, 0, 0)
                rightCol.Size = UDim2.new(1, 0, 0, 0)
                rightCol.Position = UDim2.fromOffset(0, leftCol.AbsoluteSize.Y + 10)
            else
                isSingleCol = false
                leftCol.Position = UDim2.new(0, 0, 0, 0)
                leftCol.Size = UDim2.new(0.5, -6, 0, 0)
                rightCol.Position = UDim2.new(0.5, 6, 0, 0)
                rightCol.Size = UDim2.new(0.5, -6, 0, 0)
            end
        end

        page:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateColumnLayout)
        leftCol:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
            if isSingleCol then
                rightCol.Position = UDim2.fromOffset(0, leftCol.AbsoluteSize.Y + 10)
            end
        end)
        task.defer(updateColumnLayout)

        return page, leftCol, rightCol
    end

    -- ========================================================================
    -- WINDOW CREATION
    -- ========================================================================

    function Ryn:UnbindAll()
        for flag, opt in pairs(self.Options) do
            if opt and opt.Type == "Keybind" and flag ~= "MenuToggleKey" and opt.Set then
                opt:Set(Enum.KeyCode.None)
            end
        end
    end

    function Ryn:CreateWindow(cfg)
        cfg = cfg or {}
        local title = cfg.Title or "RYN"
        local winSize = cfg.Size or UDim2.fromOffset(660, 460)
        local toggleKey = cfg.ToggleKey or Enum.KeyCode.Delete
        local baseTrans = math.clamp(tonumber(cfg.Transparency) or 0.25, 0, 0.88)

        local windowState = {
            transparency = baseTrans,
            sectionBodies = {},
            sectionHeads = {},
        }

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
        winOuter.ClipsDescendants = true
        winBody.ClipsDescendants = true
        Window.Frame = winOuter

        -- Moving 128x128 pixelated forest background inside winBody
        local animBg = Internal.createAnimatedPixelBg and Internal.createAnimatedPixelBg(winBody, 22, 16, 10) or nil

        -- Whole-window proportional transparency registry
        local baseTransMap = setmetatable({}, { __mode = "k" })
        local currentAlpha = baseTrans

        local function registerBaseTrans(inst)
            local entry = baseTransMap[inst]
            if entry then return entry end
            entry = {}
            if inst:IsA("GuiObject") then
                entry.bg = inst.BackgroundTransparency
            end
            if inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
                entry.img = inst.ImageTransparency
            end
            if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
                entry.text = inst.TextTransparency
            end
            if inst:IsA("UIStroke") then
                entry.stroke = inst.Transparency
            end
            baseTransMap[inst] = entry
            return entry
        end

        local function applyAlphaToInst(inst, a)
            if animBg and animBg.Frame and (inst == animBg.Frame or inst:IsDescendantOf(animBg.Frame)) then
                return
            end
            local b = registerBaseTrans(inst)
            if b.bg ~= nil and b.bg < 1 then
                inst.BackgroundTransparency = b.bg + (1 - b.bg) * a
            end
            if b.img ~= nil then
                inst.ImageTransparency = b.img + (1 - b.img) * a
            end
            if b.stroke ~= nil then
                inst.Transparency = b.stroke + (1 - b.stroke) * a
            end
            if b.text ~= nil then
                inst.TextTransparency = b.text + (1 - b.text) * (a * 0.45)
            end
        end

        -- Top 2px pixel accent strip
        local topAccent = create("Frame", {
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 0, 2),
            ZIndex = 14,
        }, winBody)
        bindTheme(topAccent, { BackgroundColor3 = "Accent" })
        applyPixelGradient(topAccent, 0, "Accent", "AccentAlt", 8)

        -- ====================================================================
        -- ICON-ONLY LEFT PIXEL TAB RAIL (44px wide)
        -- ====================================================================
        local sidebarW = 44

        local sidebar = create("Frame", {
            Name = "Sidebar",
            BorderSizePixel = 0,
            Position = UDim2.fromOffset(0, 2),
            Size = UDim2.new(0, sidebarW, 1, -2),
            ZIndex = 12,
        }, winBody)
        bindTheme(sidebar, { BackgroundColor3 = "TabBar" })
        makeClampedDraggable(sidebar, winOuter)

        local sidebarDiv = create("Frame", {
            BorderSizePixel = 0,
            Position = UDim2.new(1, -1, 0, 0),
            Size = UDim2.new(0, 1, 1, 0),
            ZIndex = 13,
        }, sidebar)
        bindTheme(sidebarDiv, { BackgroundColor3 = "InnerBorder" })

        local tabScroll = create("ScrollingFrame", {
            Name = "SidebarTabs",
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Position = UDim2.fromOffset(0, 6),
            Size = UDim2.new(1, -1, 1, -44),
            CanvasSize = UDim2.new(0, 0, 0, 0),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollBarThickness = 2,
            ScrollingDirection = Enum.ScrollingDirection.Y,
            ZIndex = 12,
        }, sidebar)
        bindTheme(tabScroll, { ScrollBarImageColor3 = "AccentDark" })

        create("UIListLayout", {
            FillDirection = Enum.FillDirection.Vertical,
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 4),
        }, tabScroll)

        create("UIPadding", {
            PaddingLeft = UDim.new(0, 5),
            PaddingRight = UDim.new(0, 4),
            PaddingTop = UDim.new(0, 4),
            PaddingBottom = UDim.new(0, 4),
        }, tabScroll)

        -- Centered Plus (+) Button at bottom of Rail to reopen closed tabs
        local plusBtn = create("TextButton", {
            Name = "PlusTabBtn",
            AutoButtonColor = false,
            BorderSizePixel = 0,
            Position = UDim2.new(0.5, -15, 1, -34),
            Size = UDim2.fromOffset(30, 28),
            Text = "",
            ZIndex = 13,
        }, sidebar)
        bindTheme(plusBtn, { BackgroundColor3 = "ControlBg" })
        attachTooltip(plusBtn, "Open Closed Tabs")
        local plusIconWrap = create("Frame", {
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(8, 8),
            ZIndex = 14,
        }, plusBtn)
        renderPixelIcon(plusIconWrap, "Plus", 1, "Accent")

        plusBtn.MouseEnter:Connect(function()
            bindTheme(plusBtn, { BackgroundColor3 = "ControlHover" })
        end)
        plusBtn.MouseLeave:Connect(function()
            bindTheme(plusBtn, { BackgroundColor3 = "ControlBg" })
        end)

        local plusOpen = false
        plusBtn.MouseButton1Click:Connect(function()
            if plusOpen then
                closeActivePopup()
                return
            end
            closeActivePopup()
            plusOpen = true

            local closedTabs = {}
            for _, t in ipairs(Window.Tabs) do
                if not t.OpenState then
                    table.insert(closedTabs, t)
                end
            end

            local popW = 160
            local popH = (#closedTabs == 0) and 34 or math.min(200, #closedTabs * 26 + 8)
            local absPos = plusBtn.AbsolutePosition
            local absSize = plusBtn.AbsoluteSize
            local px, py = clampPopupPosition(absPos.X + absSize.X + 4, absPos.Y - popH + absSize.Y, popW, popH)

            local popOuter, popBody = createPixelBox(OverlayLayer, {
                Name = "PlusTabPopup",
                Position = UDim2.fromOffset(px, py),
                Size = UDim2.fromOffset(popW, popH),
                ZIndex = 110,
            }, "OuterBorder", "AccentDark", "WindowBg")

            if #closedTabs == 0 then
                local emptyLbl = create("TextLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.fromScale(1, 1),
                    Font = MONO_FONT,
                    Text = "All tabs open",
                    TextSize = 11,
                    ZIndex = 111,
                }, popBody)
                bindTheme(emptyLbl, { TextColor3 = "TextMuted" })
            else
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

                for _, ct in ipairs(closedTabs) do
                    local itemBtn = create("TextButton", {
                        AutoButtonColor = false,
                        BorderSizePixel = 0,
                        Size = UDim2.new(1, 0, 0, 24),
                        Font = MONO_FONT,
                        Text = "  + " .. ct.Name,
                        TextSize = 12,
                        TextTruncate = Enum.TextTruncate.AtEnd,
                        TextXAlignment = Enum.TextXAlignment.Left,
                        ZIndex = 112,
                    }, scroll)
                    bindTheme(itemBtn, { BackgroundColor3 = "ControlBg", TextColor3 = "Text" })
                    itemBtn.MouseEnter:Connect(function()
                        bindTheme(itemBtn, { BackgroundColor3 = "ControlHover" })
                    end)
                    itemBtn.MouseLeave:Connect(function()
                        bindTheme(itemBtn, { BackgroundColor3 = "ControlBg" })
                    end)
                    itemBtn.MouseButton1Down:Connect(function()
                        ct:Open()
                        closeActivePopup()
                    end)
                end
            end

            setActivePopup({
                Frame = popOuter,
                Trigger = plusBtn,
                Close = function()
                    plusOpen = false
                    if popOuter and popOuter.Parent then
                        popOuter:Destroy()
                    end
                end,
            })
        end)

        -- Sleek 22px Studio Header Bar at top of right content pane
        local studioHeader = create("Frame", {
            Name = "StudioHeader",
            BorderSizePixel = 0,
            BackgroundTransparency = 0.2,
            Position = UDim2.fromOffset(sidebarW, 2),
            Size = UDim2.new(1, -sidebarW, 0, 22),
            ZIndex = 12,
        }, winBody)
        bindTheme(studioHeader, { BackgroundColor3 = "TopBar" })
        makeClampedDraggable(studioHeader, winOuter)

        local studioDiv = create("Frame", {
            BorderSizePixel = 0,
            Position = UDim2.new(0, 0, 1, -1),
            Size = UDim2.new(1, 0, 0, 1),
            ZIndex = 13,
        }, studioHeader)
        bindTheme(studioDiv, { BackgroundColor3 = "InnerBorder" })

        local studioTitleLbl = create("TextLabel", {
            Name = "StudioPath",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(10, 0),
            Size = UDim2.new(1, -60, 1, -1),
            Font = MONO_FONT,
            Text = "STUDIO // HOME",
            TextSize = 11,
            TextTruncate = Enum.TextTruncate.AtEnd,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 13,
        }, studioHeader)
        bindTheme(studioTitleLbl, { TextColor3 = "Text" })

        local opacityLbl = create("TextLabel", {
            Name = "OpacityReadout",
            BackgroundTransparency = 1,
            Position = UDim2.new(1, -44, 0, 0),
            Size = UDim2.fromOffset(36, 21),
            Font = MONO_FONT,
            Text = tostring(math.floor((1 - baseTrans) * 100 + 0.5)) .. "%",
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Right,
            ZIndex = 13,
        }, studioHeader)
        bindTheme(opacityLbl, { TextColor3 = "TextMuted" })

        -- Content Viewport (below 22px Studio Header Bar, to the right of 44px icon rail)
        local contentArea = create("Frame", {
            Name = "ContentArea",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(sidebarW, 24),
            Size = UDim2.new(1, -sidebarW, 1, -24),
            ClipsDescendants = true,
            ZIndex = 11,
        }, winBody)

        -- Bottom-Right 14x14 Pixel Resize Grip (ZIndex = 30)
        local resizeHandle = create("Frame", {
            Name = "ResizeHandle",
            BackgroundTransparency = 1,
            Position = UDim2.new(1, -14, 1, -14),
            Size = UDim2.fromOffset(14, 14),
            ZIndex = 30,
        }, winOuter)

        for _, pt in ipairs({ { 10, 10 }, { 10, 6 }, { 6, 10 }, { 10, 2 }, { 6, 6 }, { 2, 10 } }) do
            local dot = create("Frame", {
                BorderSizePixel = 0,
                Position = UDim2.fromOffset(pt[1], pt[2]),
                Size = UDim2.fromOffset(2, 2),
                ZIndex = 31,
            }, resizeHandle)
            bindTheme(dot, { BackgroundColor3 = (pt[1] == 10 and pt[2] == 10) and "Accent" or "TextMuted" })
        end

        -- Window Toggle / Center / Size / Transparency / ToggleKey / ResetLayout
        function Window:SetToggleKey(keyCode)
            if typeof(keyCode) == "EnumItem" then
                self.ToggleKey = keyCode
            end
        end

        function Window:SetTransparency(alpha)
            currentAlpha = math.clamp(tonumber(alpha) or 0.25, 0, 0.88)
            windowState.transparency = currentAlpha
            if opacityLbl then
                opacityLbl.Text = tostring(math.floor((1 - currentAlpha) * 100 + 0.5)) .. "%"
            end
            if animBg and animBg.SetAlpha then
                animBg:SetAlpha(currentAlpha)
            end
            applyAlphaToInst(winOuter, currentAlpha)
            for _, desc in ipairs(winOuter:GetDescendants()) do
                applyAlphaToInst(desc, currentAlpha)
            end
        end

        function Window:SetSize(w, h)
            local cw = math.clamp(tonumber(w) or winSize.X.Offset, 460, 1100)
            local ch = math.clamp(tonumber(h) or winSize.Y.Offset, 340, 800)
            local view = OverlayLayer.AbsoluteSize
            if view and view.X > 0 and view.Y > 0 then
                cw = math.min(cw, math.max(460, view.X - 16))
                ch = math.min(ch, math.max(340, view.Y - 16))
            end
            winOuter.Size = UDim2.fromOffset(cw, ch)
            self.FullSize = winOuter.Size
        end

        function Window:SetAnimatedBg(enabled)
            if animBg and animBg.SetEnabled then
                animBg:SetEnabled(enabled ~= false)
            end
        end

        local animVisId = 0
        function Window:SetVisible(state)
            self.Visible = state == true
            animVisId += 1
            local myId = animVisId
            if self.Visible then
                winOuter.Size = UDim2.fromOffset(self.FullSize.X.Offset, 8)
                winOuter.Visible = true
                tween(winOuter, 0.12, { Size = self.FullSize }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
            else
                closeActivePopup()
                tween(winOuter, 0.1, { Size = UDim2.fromOffset(self.FullSize.X.Offset, 8) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
                task.delay(0.1, function()
                    if animVisId == myId and not self.Visible and winOuter and winOuter.Parent then
                        winOuter.Visible = false
                        winOuter.Size = self.FullSize
                    end
                end)
            end
        end

        function Window:Toggle()
            self:SetVisible(not self.Visible)
        end

        function Window:Center()
            local sz = winOuter.Size
            winOuter.Position = UDim2.new(0.5, -sz.X.Offset / 2, 0.5, -sz.Y.Offset / 2)
        end

        function Window:ResetLayout()
            self:SetSize(winSize.X.Offset, winSize.Y.Offset)
            self:Center()
            self:SetTransparency(0.25)
        end

        -- Hook DescendantAdded so dynamically created sections/controls inherit whole-window transparency
        registerBaseTrans(winOuter)
        for _, desc in ipairs(winOuter:GetDescendants()) do
            registerBaseTrans(desc)
        end
        track(winOuter.DescendantAdded:Connect(function(desc)
            registerBaseTrans(desc)
            applyAlphaToInst(desc, currentAlpha)
        end))
        Window:SetTransparency(baseTrans)

        do
            local resizing = false
            local rStart, rSize
            track(resizeHandle.InputBegan:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1 then
                    resizing = true
                    rStart = input.Position
                    rSize = winOuter.AbsoluteSize
                end
            end))
            track(UserInputService.InputChanged:Connect(function(input)
                if resizing and input.UserInputType == Enum.UserInputType.MouseMovement then
                    local delta = input.Position - rStart
                    Window:SetSize(rSize.X + delta.X, rSize.Y + delta.Y)
                end
            end))
            track(UserInputService.InputEnded:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1 then
                    resizing = false
                end
            end))
        end

        track(UserInputService.InputBegan:Connect(function(input, gp)
            if gp then return end
            if input.KeyCode == Window.ToggleKey then
                Window:Toggle()
            end
        end))

        -- Safe no-op AddBookmark for backwards compatibility
        function Window:AddBookmark()
            local bmObj = {
                Button = nil,
                SetText = function() end,
            }
            table.insert(self.Bookmarks, bmObj)
            return bmObj
        end

        -- ====================================================================
        -- ICON-ONLY RAIL TAB CREATION
        -- ====================================================================

        function Window:AddTab(tabCfg)
            if type(tabCfg) == "string" then
                tabCfg = { Name = tabCfg }
            end
            tabCfg = tabCfg or {}
            local tabName = tabCfg.Name or ("Tab " .. (#self.Tabs + 1))
            local iconName = tabCfg.Icon or "Terminal"
            local closable = tabCfg.Closable ~= false
            local slug = string.lower((tabName:gsub("%s+", "-")))

            local Tab = {
                Name = tabName,
                Slug = slug,
                Sections = {},
                SubTabs = {},
                ActiveSubTab = nil,
                Disabled = false,
                Closable = closable,
                OpenState = true,
            }

            local tabBtn = create("TextButton", {
                Name = "Tab_" .. tabName,
                AutoButtonColor = false,
                BorderSizePixel = 0,
                LayoutOrder = #self.Tabs + 1,
                Size = UDim2.fromOffset(34, 30),
                Text = "",
                ZIndex = 13,
            }, tabScroll)
            bindTheme(tabBtn, { BackgroundColor3 = "TabInactive" })
            attachTooltip(tabBtn, closable and (tabName .. " (RMB: Close)") or tabName)
            local tabGrad = applyPixelGradient(tabBtn, 0, "TabActive", "WindowBg", 6)
            if tabGrad then
                tabGrad.Enabled = false
            end

            local tabLeftAccent = create("Frame", {
                BorderSizePixel = 0,
                Size = UDim2.new(0, 2, 1, 0),
                Visible = false,
                ZIndex = 14,
            }, tabBtn)
            bindTheme(tabLeftAccent, { BackgroundColor3 = "Accent" })

            local tabIconWrap = create("Frame", {
                BackgroundTransparency = 1,
                Position = UDim2.fromOffset(9, 7),
                Size = UDim2.fromOffset(16, 16),
                ZIndex = 14,
            }, tabBtn)
            local tabAnimIcon = nil
            if Internal.renderAnimatedPixelIcon then
                tabAnimIcon = Internal.renderAnimatedPixelIcon(tabIconWrap, iconName, 2, "TextMuted", 3)
                tabAnimIcon:SetPaused(true)
            else
                renderPixelIcon(tabIconWrap, iconName, 2, "TextMuted")
            end

            -- Subtle badge pip dot on icon-only rail
            local badgePip = create("Frame", {
                Name = "BadgePip",
                BorderSizePixel = 0,
                Position = UDim2.new(1, -3, 0, 3),
                AnchorPoint = Vector2.new(1, 0),
                Size = UDim2.fromOffset(6, 6),
                Visible = false,
                ZIndex = 15,
            }, tabBtn)
            bindTheme(badgePip, { BackgroundColor3 = "Accent" })

            if closable then
                tabBtn.MouseButton2Click:Connect(function()
                    Tab:Close()
                end)
            end

            function Tab:SetBadge(text, colorKey)
                if text == nil or text == "" then
                    badgePip.Visible = false
                else
                    badgePip.Visible = true
                    bindTheme(badgePip, { BackgroundColor3 = colorKey or "Accent" })
                end
            end

            function Tab:SetDisabled(bool)
                self.Disabled = bool == true
                tabBtn.Active = not self.Disabled
                if self.Disabled and Window.ActiveTab == self then
                    for _, other in ipairs(Window.Tabs) do
                        if other ~= self and other.OpenState and not other.Disabled then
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

            local function updateStudioTitle()
                if Tab.ActiveSubTab then
                    studioTitleLbl.Text = "STUDIO // " .. string.upper(Tab.Name) .. " / " .. string.upper(Tab.ActiveSubTab.Name)
                else
                    studioTitleLbl.Text = "STUDIO // " .. string.upper(Tab.Name)
                end
            end

            local function setActive(active)
                tabWrap.Visible = active
                tabLeftAccent.Visible = active
                if active then
                    tabLeftAccent.Size = UDim2.new(0, 2, 0, 0)
                    tween(tabLeftAccent, 0.12, { Size = UDim2.new(0, 2, 1, 0) })
                    tabWrap.Position = UDim2.fromOffset(-8, 0)
                    tween(tabWrap, 0.12, { Position = UDim2.fromOffset(0, 0) })
                end
                if tabGrad then
                    tabGrad.Enabled = active
                end
                if tabAnimIcon then
                    tabAnimIcon:SetPaused(not active)
                    tabAnimIcon:SetColor(active and "Accent" or "TextMuted")
                end
                bindTheme(tabBtn, { BackgroundColor3 = active and "TabActive" or "TabInactive" })
                if active then
                    updateStudioTitle()
                end
            end

            function Tab:Select()
                if self.Disabled or not self.OpenState then return end
                closeActivePopup()
                for _, other in ipairs(Window.Tabs) do
                    other._SetActive(false)
                end
                setActive(true)
                Window.ActiveTab = Tab
            end

            function Tab:Close()
                if not self.OpenState then return end
                self.OpenState = false
                tabBtn.Visible = false
                tabWrap.Visible = false
                if Window.ActiveTab == self then
                    Window.ActiveTab = nil
                    local myIdx = table.find(Window.Tabs, self) or 1
                    for offset = 1, #Window.Tabs do
                        local nextTab = Window.Tabs[myIdx + offset]
                        if nextTab and nextTab.OpenState and not nextTab.Disabled then
                            nextTab:Select()
                            return
                        end
                        local prevTab = Window.Tabs[myIdx - offset]
                        if prevTab and prevTab.OpenState and not prevTab.Disabled then
                            prevTab:Select()
                            return
                        end
                    end
                end
            end

            function Tab:Open()
                self.OpenState = true
                tabBtn.Size = UDim2.fromOffset(34, 0)
                tabBtn.Visible = true
                tween(tabBtn, 0.1, { Size = UDim2.fromOffset(34, 30) })
                self:Select()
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
                        updateStudioTitle()
                    end
                end

                function SubTab:AddSection(secCfg)
                    return createSectionInColumns(secCfg, subLeft, subRight, self.Sections, windowState)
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
                return createSectionInColumns(secCfg, leftCol, rightCol, self.Sections, windowState)
            end

            return Tab
        end

        -- Quick Command Palette (Bindable Key, OLED Box, White Outline + Animated Gradient, Ease-Back Appear)
        local cmdKey = Enum.KeyCode.Semicolon
        local cmdPaletteOpen = false

        function Window:SetCommandKey(keyCode)
            if typeof(keyCode) == "EnumItem" and keyCode.EnumType == Enum.KeyCode then
                cmdKey = keyCode
            end
        end

        function Window:OpenCommandBar(initialText)
            if cmdPaletteOpen then
                closeActivePopup()
                return
            end
            closeActivePopup()
            cmdPaletteOpen = true

            local targetW, targetH = 460, 82
            local oledBox = create("Frame", {
                Name = "RynCommandBar",
                AnchorPoint = Vector2.new(0.5, 1),
                Position = UDim2.new(0.5, 0, 1, -18),
                Size = UDim2.fromOffset(0, 0),
                BackgroundColor3 = Color3.fromRGB(0, 0, 0),
                BackgroundTransparency = 0,
                BorderSizePixel = 0,
                ClipsDescendants = true,
                ZIndex = 130,
            }, OverlayLayer)

            local outline = create("UIStroke", {
                Color = Color3.fromRGB(255, 255, 255),
                Thickness = 1.5,
                ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
            }, oledBox)

            local strokeGrad = create("UIGradient", {
                Color = ColorSequence.new({
                    ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
                    ColorSequenceKeypoint.new(0.35, Color3.fromRGB(115, 185, 245)),
                    ColorSequenceKeypoint.new(0.65, Color3.fromRGB(255, 255, 255)),
                    ColorSequenceKeypoint.new(1, Color3.fromRGB(95, 165, 225)),
                }),
                Rotation = 0,
            }, outline)

            -- Dark Water-Flowing Cave Pixel-Art Background (28x6 pixel grid)
            local cols, gridRows = 28, 6
            local bgGrid = create("Frame", {
                Name = "WaterCaveBg",
                BackgroundTransparency = 1,
                Size = UDim2.fromScale(1, 1),
                ZIndex = 130,
            }, oledBox)
            local pixelCells = {}
            for y = 1, gridRows do
                pixelCells[y] = {}
                for x = 1, cols do
                    local cell = create("Frame", {
                        BorderSizePixel = 0,
                        Position = UDim2.fromScale((x - 1) / cols, (y - 1) / gridRows),
                        Size = UDim2.fromScale(1 / cols + 0.002, 1 / gridRows + 0.004),
                        BackgroundColor3 = Color3.fromRGB(0, 0, 0),
                        BackgroundTransparency = 0.25,
                        ZIndex = 130,
                    }, bgGrid)
                    pixelCells[y][x] = cell
                end
            end

            local animAccum = 0
            local animT = 0
            local gradConn = RunService.RenderStepped:Connect(function(dt)
                if strokeGrad and strokeGrad.Parent then
                    strokeGrad.Rotation = (strokeGrad.Rotation + dt * 95) % 360
                end
                animAccum = animAccum + dt
                if animAccum < 0.05 then return end
                animT = animT + animAccum
                animAccum = 0

                for y = 1, gridRows do
                    for x = 1, cols do
                        local cell = pixelCells[y][x]
                        if y <= 2 then
                            -- Dark cave ceiling with subtle stalactite silhouette
                            local rock = ((x * 7 + y * 13) % 5 == 0) and 10 or 3
                            local pulse = math.floor((math.sin(animT * 1.1 + x * 0.4) * 0.5 + 0.5) * 4)
                            cell.BackgroundColor3 = Color3.fromRGB(rock, rock + pulse, rock + pulse * 2)
                            cell.BackgroundTransparency = 0.18
                        else
                            -- Flowing dark cave water waves
                            local wave = math.sin(x * 0.42 - animT * 2.6 + y * 0.85)
                                + 0.55 * math.cos(x * 0.24 - animT * 1.4 - y * 0.6)
                            local norm = math.clamp((wave + 1.55) / 3.1, 0, 1)
                            local r = math.floor(2 + norm * norm * 24)
                            local g = math.floor(6 + norm * 48)
                            local b = math.floor(12 + norm * 88)
                            cell.BackgroundColor3 = Color3.fromRGB(r, g, b)
                            cell.BackgroundTransparency = 0.22 + (1 - norm) * 0.3
                        end
                    end
                end
            end)

            local searchBox = create("TextBox", {
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                Position = UDim2.fromOffset(10, 4),
                Size = UDim2.new(1, -20, 0, 22),
                Font = MONO_FONT,
                PlaceholderText = "cmd <number|boolean>  (e.g. walkspeed 50, fly true)",
                PlaceholderColor3 = Color3.fromRGB(130, 145, 165),
                Text = tostring(initialText or ""),
                TextColor3 = Color3.fromRGB(255, 255, 255),
                TextSize = 11,
                ClearTextOnFocus = false,
                TextXAlignment = Enum.TextXAlignment.Center,
                ZIndex = 132,
            }, oledBox)

            local divider = create("Frame", {
                BorderSizePixel = 0,
                Position = UDim2.fromOffset(16, 28),
                Size = UDim2.new(1, -32, 0, 1),
                BackgroundColor3 = Color3.fromRGB(255, 255, 255),
                BackgroundTransparency = 0.72,
                ZIndex = 132,
            }, oledBox)

            local listScroll = create("ScrollingFrame", {
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                Position = UDim2.fromOffset(10, 32),
                Size = UDim2.new(1, -20, 0, 46),
                CanvasSize = UDim2.new(0, 0, 0, 0),
                AutomaticCanvasSize = Enum.AutomaticSize.Y,
                ScrollBarThickness = 2,
                ScrollBarImageColor3 = Color3.fromRGB(255, 255, 255),
                ZIndex = 132,
            }, oledBox)
            create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }, listScroll)

            local rowItems = {}
            local topMeta = nil
            local parsedArg = nil

            local function formatCmdSignature(meta)
                if meta.Kind == "Slider" and meta.Option then
                    return string.format("%s  <number>  [%s]", meta.Name, tostring(meta.Option.Value))
                elseif meta.Kind == "Toggle" and meta.Option then
                    return string.format("%s  <boolean>  [%s]", meta.Name, meta.Option.Value and "true" or "false")
                elseif meta.Kind == "Dropdown" and meta.Option then
                    local v = type(meta.Option.Value) == "table" and "multi" or tostring(meta.Option.Value or "...")
                    return string.format("%s  <option>  [%s]", meta.Name, v)
                end
                return string.format("%s  <action>", meta.Name)
            end

            local function parseQuery(raw)
                local trimmed = (raw or ""):match("^%s*(.-)%s*$") or ""
                local cmdPart, argPart = trimmed:match("^(.-)%s+(%S+)$")
                if cmdPart and argPart then
                    local lowArg = string.lower(argPart)
                    local num = tonumber(argPart)
                    if num ~= nil or lowArg == "true" or lowArg == "false" or lowArg == "on" or lowArg == "off" or lowArg == "1" or lowArg == "0" then
                        return string.lower(cmdPart), argPart
                    end
                end
                return string.lower(trimmed), nil
            end

            local function executeMeta(meta, argStr)
                if not meta then return end
                if meta.Kind == "Slider" and meta.Option then
                    local num = tonumber(argStr)
                    if num then
                        meta.Option:Set(num)
                        if Ryn.Notify then
                            Ryn:Notify({ Title = "Command", Content = meta.Name .. " = " .. tostring(meta.Option.Value), Type = "Success", Duration = 1.5 })
                        end
                        return true
                    end
                    return false
                elseif meta.Kind == "Toggle" and meta.Option then
                    if argStr then
                        local low = string.lower(argStr)
                        local val = (low == "true" or low == "on" or low == "1")
                        meta.Option:Set(val)
                    else
                        meta.Option:Set(not meta.Option.Value)
                    end
                    if Ryn.Notify then
                        Ryn:Notify({ Title = "Command", Content = meta.Name .. " = " .. tostring(meta.Option.Value), Type = "Success", Duration = 1.5 })
                    end
                    return true
                elseif meta.Kind == "Dropdown" and meta.Option and argStr then
                    local lowArg = string.lower(argStr)
                    for _, opt in ipairs(meta.Option.Values or {}) do
                        if string.lower(tostring(opt)) == lowArg then
                            meta.Option:Set(opt)
                            return true
                        end
                    end
                    return false
                elseif meta.Invoke then
                    meta.Invoke()
                    return true
                end
                return false
            end

            local function rebuild(rawQuery)
                for _, r in ipairs(rowItems) do
                    if r and r.Parent then r:Destroy() end
                end
                table.clear(rowItems)
                topMeta = nil

                local q, arg = parseQuery(rawQuery)
                parsedArg = arg

                local matches = {}
                for _, meta in pairs(Ryn._ControlMeta or {}) do
                    if q == "" or string.find(string.lower(meta.Name), q, 1, true) or string.find(string.lower(meta.Key), q, 1, true) then
                        table.insert(matches, meta)
                    end
                end
                table.sort(matches, function(a, b) return a.Name < b.Name end)

                for i = 1, math.min(#matches, 30) do
                    local meta = matches[i]
                    if i == 1 then topMeta = meta end
                    local rBtn = create("TextButton", {
                        Name = "CmdRow_" .. i,
                        LayoutOrder = i,
                        BackgroundTransparency = 1,
                        BorderSizePixel = 0,
                        Size = UDim2.new(1, 0, 0, 22),
                        Font = MONO_FONT,
                        Text = formatCmdSignature(meta),
                        TextColor3 = i == 1 and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(175, 182, 198),
                        TextSize = 11,
                        TextTruncate = Enum.TextTruncate.AtEnd,
                        TextXAlignment = Enum.TextXAlignment.Center,
                        AutoButtonColor = false,
                        ZIndex = 132,
                    }, listScroll)

                    rBtn.MouseEnter:Connect(function()
                        rBtn.TextColor3 = Color3.fromRGB(130, 190, 255)
                    end)
                    rBtn.MouseLeave:Connect(function()
                        rBtn.TextColor3 = i == 1 and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(175, 182, 198)
                    end)
                    rBtn.MouseButton1Click:Connect(function()
                        if meta.Kind == "Slider" or meta.Kind == "Dropdown" then
                            searchBox.Text = meta.Name .. " "
                            searchBox:CaptureFocus()
                        else
                            closeActivePopup()
                            executeMeta(meta, parsedArg)
                        end
                    end)
                    table.insert(rowItems, rBtn)
                end
            end

            searchBox:GetPropertyChangedSignal("Text"):Connect(function()
                rebuild(searchBox.Text)
            end)
            searchBox.FocusLost:Connect(function(enterPressed)
                if enterPressed and topMeta then
                    local targetMeta = topMeta
                    local argVal = parsedArg
                    if (targetMeta.Kind == "Slider" or targetMeta.Kind == "Dropdown") and not argVal then
                        searchBox.Text = targetMeta.Name .. " "
                        task.defer(function()
                            if searchBox and searchBox.Parent then
                                searchBox:CaptureFocus()
                            end
                        end)
                        return
                    end
                    closeActivePopup()
                    executeMeta(targetMeta, argVal)
                end
            end)

            setActivePopup({
                Frame = oledBox,
                Trigger = oledBox,
                Close = function()
                    cmdPaletteOpen = false
                    if gradConn then
                        pcall(function() gradConn:Disconnect() end)
                        gradConn = nil
                    end
                    if oledBox and oledBox.Parent then
                        local tw = TweenService:Create(oledBox, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
                            Size = UDim2.fromOffset(0, 0),
                        })
                        tw:Play()
                        task.delay(0.13, function()
                            if oledBox and oledBox.Parent then
                                oledBox:Destroy()
                            end
                        end)
                    end
                end,
            })

            rebuild(searchBox.Text)
            TweenService:Create(oledBox, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
                Size = UDim2.fromOffset(targetW, targetH),
            }):Play()

            task.defer(function()
                if searchBox and searchBox.Parent then
                    searchBox:CaptureFocus()
                end
            end)
        end

        Ryn._OpenCommandBar = function(initialText)
            Window:OpenCommandBar(initialText)
        end

        track(UserInputService.InputBegan:Connect(function(input, gameProcessed)
            if Ryn._Unloaded then return end
            if input.KeyCode == Enum.KeyCode.Escape and cmdPaletteOpen then
                closeActivePopup()
                return
            end
            if gameProcessed or UserInputService:GetFocusedTextBox() then return end
            if input.KeyCode == cmdKey then
                Window:OpenCommandBar()
            end
        end))

        table.insert(self.Windows, Window)
        return Window
    end

    return Ryn
end
