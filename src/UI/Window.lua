--[[
    Ryn UI Library - Window, Browser-Tab Architecture & Controls
    Provides Ryn:CreateWindow(cfg) with strictly button-based browser tabs
    (no search bar), 2-column sections, and overlay-rendered popups.
]]

return function(Ryn)
    local Services = Ryn._Services
    local UserInputService = Services.UserInputService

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

    function Ryn:CreateWindow(cfg)
        cfg = cfg or {}
        local title = cfg.Title or "RYN"
        local subtitle = cfg.Subtitle or "v" .. Ryn.Version
        local winSize = cfg.Size or UDim2.fromOffset(660, 460)
        local toggleKey = cfg.ToggleKey or Enum.KeyCode.RightShift
        local baseUrl = cfg.UrlPrefix or "ryn://"

        local Window = {
            Tabs = {},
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
        }, "OuterBorder", "InnerBorder", "WindowBg")
        Window.Frame = winOuter

        -- Top pixel accent strip
        local topAccent = create("Frame", {
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 0, 2),
            ZIndex = 12,
        }, winBody)
        bindTheme(topAccent, { BackgroundColor3 = "Accent" })

        -- Title Bar (32px)
        local titleBar = create("Frame", {
            Name = "TitleBar",
            BorderSizePixel = 0,
            Position = UDim2.fromOffset(0, 2),
            Size = UDim2.new(1, 0, 0, 30),
            ZIndex = 11,
        }, winBody)
        bindTheme(titleBar, { BackgroundColor3 = "TopBar" })
        makeDraggable(titleBar, winOuter)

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
            Padding = UDim.new(0, 2),
        }, tabStrip)

        create("UIPadding", {
            PaddingLeft = UDim.new(0, 6),
            PaddingRight = UDim.new(0, 6),
            PaddingTop = UDim.new(0, 4),
        }, tabStrip)

        -- Breadcrumb / Section Header Strip (24px) — non-interactive URL-style section indicator (NO search!)
        local navStrip = create("Frame", {
            Name = "SectionNavStrip",
            BorderSizePixel = 0,
            Position = UDim2.fromOffset(0, 64),
            Size = UDim2.new(1, 0, 0, 24),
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
            Position = UDim2.fromOffset(10, 0),
            Size = UDim2.new(1, -160, 1, -1),
            Font = MONO_FONT,
            Text = baseUrl .. "home",
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 12,
        }, navStrip)
        bindTheme(navPathLabel, { TextColor3 = "TextMuted" })

        local keyHintLabel = create("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.new(1, -150, 0, 0),
            Size = UDim2.new(0, 140, 1, -1),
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
            Position = UDim2.fromOffset(0, 88),
            Size = UDim2.new(1, 0, 1, -88),
            ClipsDescendants = true,
            ZIndex = 11,
        }, winBody)

        -- Window Toggle / Minimize behavior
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

        btnMin.MouseButton1Click:Connect(function()
            Window.Minimized = not Window.Minimized
            closeActivePopup()
            if Window.Minimized then
                tabStrip.Visible = false
                navStrip.Visible = false
                contentArea.Visible = false
                tween(winOuter, 0.1, { Size = UDim2.fromOffset(Window.FullSize.X.Offset, 36) })
            else
                tween(winOuter, 0.1, { Size = Window.FullSize })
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
            }

            -- Measure tab width
            local tabWidth = math.max(96, #tabName * 8 + 40)

            local tabBtn = create("TextButton", {
                Name = "Tab_" .. tabName,
                AutoButtonColor = false,
                BorderSizePixel = 0,
                Size = UDim2.fromOffset(tabWidth, 28),
                Text = "",
                ZIndex = 12,
            }, tabStrip)
            bindTheme(tabBtn, { BackgroundColor3 = "TabInactive" })

            local tabTopAccent = create("Frame", {
                BorderSizePixel = 0,
                Size = UDim2.new(1, 0, 0, 2),
                Visible = false,
                ZIndex = 13,
            }, tabBtn)
            bindTheme(tabTopAccent, { BackgroundColor3 = "Accent" })

            local tabIconWrap = create("Frame", {
                BackgroundTransparency = 1,
                Position = UDim2.fromOffset(8, 6),
                Size = UDim2.fromOffset(16, 16),
                ZIndex = 13,
            }, tabBtn)
            renderPixelIcon(tabIconWrap, iconName, 2, "TextMuted")

            local tabLbl = create("TextLabel", {
                BackgroundTransparency = 1,
                Position = UDim2.fromOffset(28, 2),
                Size = UDim2.new(1, -34, 1, -2),
                Font = PIXEL_FONT,
                Text = tabName,
                TextSize = 13,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 13,
            }, tabBtn)
            bindTheme(tabLbl, { TextColor3 = "TextMuted" })

            -- Tab Page (2-column scrollable layout)
            local page = create("ScrollingFrame", {
                Name = "Page_" .. tabName,
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                Size = UDim2.fromScale(1, 1),
                CanvasSize = UDim2.new(0, 0, 0, 0),
                AutomaticCanvasSize = Enum.AutomaticSize.Y,
                ScrollBarThickness = 4,
                Visible = false,
                ZIndex = 11,
            }, contentArea)
            bindTheme(page, { ScrollBarImageColor3 = "AccentDark" })

            create("UIPadding", {
                PaddingLeft = UDim.new(0, 10),
                PaddingRight = UDim.new(0, 10),
                PaddingTop = UDim.new(0, 10),
                PaddingBottom = UDim.new(0, 10),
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

            local function setActive(active)
                page.Visible = active
                tabTopAccent.Visible = active
                bindTheme(tabBtn, { BackgroundColor3 = active and "TabActive" or "TabInactive" })
                bindTheme(tabLbl, { TextColor3 = active and "Text" or "TextMuted" })
                if active then
                    navPathLabel.Text = baseUrl .. slug
                end
            end

            function Tab:Select()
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
            -- SECTION / GROUPBOX BUILDER
            -- ================================================================

            function Tab:AddSection(secCfg)
                if type(secCfg) == "string" then
                    secCfg = { Name = secCfg }
                end
                secCfg = secCfg or {}
                local secName = secCfg.Name or "Section"
                local side = secCfg.Side or (#self.Sections % 2 == 0 and "Left" or "Right")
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
                    Padding = UDim.new(0, 6),
                }, itemsHolder)

                create("UIPadding", {
                    PaddingLeft = UDim.new(0, 8),
                    PaddingRight = UDim.new(0, 8),
                    PaddingTop = UDim.new(0, 8),
                    PaddingBottom = UDim.new(0, 8),
                }, itemsHolder)

                local Section = {}
                table.insert(self.Sections, Section)

                -- ------------------------------------------------------------
                -- LABEL / PARAGRAPH / DIVIDER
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
                -- TOGGLE (with optional Flag)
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

                    local lbl = create("TextLabel", {
                        BackgroundTransparency = 1,
                        Position = UDim2.fromOffset(0, 0),
                        Size = UDim2.new(1, -44, 1, 0),
                        Font = MONO_FONT,
                        Text = tName,
                        TextSize = 12,
                        TextXAlignment = Enum.TextXAlignment.Left,
                        ZIndex = 15,
                    }, row)
                    bindTheme(lbl, { TextColor3 = "Text" })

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

                    row.MouseButton1Click:Connect(function()
                        ToggleObj:Set(not ToggleObj.Value)
                    end)

                    ToggleObj:Set(default, true)
                    Ryn.Options[flag] = ToggleObj
                    return ToggleObj
                end

                -- ------------------------------------------------------------
                -- SLIDER (pixel-stepped bar)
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

                    local lbl = create("TextLabel", {
                        BackgroundTransparency = 1,
                        Size = UDim2.new(0.65, 0, 0, 16),
                        Font = MONO_FONT,
                        Text = sName,
                        TextSize = 12,
                        TextXAlignment = Enum.TextXAlignment.Left,
                        ZIndex = 15,
                    }, wrap)
                    bindTheme(lbl, { TextColor3 = "Text" })

                    local valLbl = create("TextLabel", {
                        BackgroundTransparency = 1,
                        Position = UDim2.new(0.65, 0, 0, 0),
                        Size = UDim2.new(0.35, 0, 0, 16),
                        Font = MONO_FONT,
                        Text = tostring(default) .. suffix,
                        TextSize = 12,
                        TextXAlignment = Enum.TextXAlignment.Right,
                        ZIndex = 15,
                    }, wrap)
                    bindTheme(valLbl, { TextColor3 = "Accent" })

                    local barOuter, barBody = createPixelBox(wrap, {
                        Name = "Bar",
                        Position = UDim2.fromOffset(0, 20),
                        Size = UDim2.new(1, 0, 0, 14),
                        ZIndex = 15,
                    }, "OuterBorder", "InnerBorder", "ControlBg")

                    local fill = create("Frame", {
                        BorderSizePixel = 0,
                        Size = UDim2.new(0, 0, 1, 0),
                        ZIndex = 16,
                    }, barBody)
                    bindTheme(fill, { BackgroundColor3 = "Accent" })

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
                        valLbl.Text = tostring(num) .. suffix
                        if not silent then
                            task.spawn(cb, num)
                        end
                    end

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

                        local popOuter, popBody = createPixelBox(OverlayLayer, {
                            Name = "DropdownPopup",
                            Position = UDim2.fromOffset(absPos.X, absPos.Y + absSize.Y + 2),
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
                -- COLOR PICKER (Overlay HSV Pixel Picker)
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

                    local ColorObj = {
                        Value = default,
                        Type = "ColorPicker",
                    }
                    local h, s, v = Color3.toHSV(default)

                    function ColorObj:Set(col, silent)
                        self.Value = col
                        Ryn.Flags[flag] = col
                        swatchBtn.BackgroundColor3 = col
                        h, s, v = Color3.toHSV(col)
                        if not silent then
                            task.spawn(cb, col)
                        end
                    end

                    local isOpen = false
                    swatchBtn.MouseButton1Click:Connect(function()
                        if isOpen then
                            closeActivePopup()
                            return
                        end
                        closeActivePopup()
                        isOpen = true

                        local absPos = swatchOuter.AbsolutePosition
                        local popOuter, popBody = createPixelBox(OverlayLayer, {
                            Name = "ColorPopup",
                            Position = UDim2.fromOffset(math.max(10, absPos.X - 150), absPos.Y + 22),
                            Size = UDim2.fromOffset(186, 166),
                            ZIndex = 110,
                        }, "OuterBorder", "AccentDark", "WindowBg")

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
                            Size = UDim2.new(1, -16, 0, 20),
                            Font = MONO_FONT,
                            Text = "#" .. ColorObj.Value:ToHex():upper(),
                            TextSize = 12,
                            TextXAlignment = Enum.TextXAlignment.Left,
                            ZIndex = 111,
                        }, popBody)
                        bindTheme(hexLbl, { TextColor3 = "Text" })

                        local dragSV, dragHue = false, false
                        local function applyColor()
                            local col = Color3.fromHSV(h, s, v)
                            svCanvas.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
                            hexLbl.Text = "#" .. col:ToHex():upper()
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

                        setActivePopup({
                            Frame = popOuter,
                            Trigger = swatchOuter,
                            Close = function()
                                isOpen = false
                                if moveConn then moveConn:Disconnect() end
                                if endConn then endConn:Disconnect() end
                                if popOuter and popOuter.Parent then
                                    popOuter:Destroy()
                                end
                            end,
                        })
                    end)

                    ColorObj:Set(default, true)
                    Ryn.Options[flag] = ColorObj
                    return ColorObj
                end

                return Section
            end

            return Tab
        end

        table.insert(self.Windows, Window)
        return Window
    end

    return Ryn
end
