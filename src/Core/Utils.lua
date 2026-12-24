--[[
    Ryn UI Library - Core Utilities, Root ScreenGui, Overlay & Lifecycle
    Provides connection tracking, instance creation, tweening, theme binding,
    drag helpers, root ScreenGui/OverlayLayer management, and Unload().
]]

return function(Ryn)
    local Services = Ryn._Services
    local TweenService = Services.TweenService
    local UserInputService = Services.UserInputService
    local HttpService = Services.HttpService

    local function track(conn)
        if conn then
            table.insert(Ryn._Connections, conn)
        end
        return conn
    end

    local function create(className, props, parent)
        local inst = Instance.new(className)
        if props then
            for k, v in pairs(props) do
                inst[k] = v
            end
        end
        if parent then
            inst.Parent = parent
        end
        return inst
    end

    local function tween(obj, duration, props, style, dir)
        local info = TweenInfo.new(
            duration or 0.1,
            style or Enum.EasingStyle.Quad,
            dir or Enum.EasingDirection.Out
        )
        local t = TweenService:Create(obj, info, props)
        t:Play()
        return t
    end

    Ryn._ThemeListeners = setmetatable(Ryn._ThemeListeners or {}, { __mode = "k" })
    Ryn._ThemeCallbacks = setmetatable(Ryn._ThemeCallbacks or {}, { __mode = "k" })

    local function bindTheme(obj, propMap)
        local existing = Ryn._ThemeListeners[obj]
        if existing then
            for prop, key in pairs(propMap) do
                existing[prop] = key
            end
        else
            local mapCopy = {}
            for prop, key in pairs(propMap) do
                mapCopy[prop] = key
            end
            Ryn._ThemeListeners[obj] = mapCopy
        end

        local theme = Ryn.Themes[Ryn.ActiveTheme]
        if theme and obj then
            for prop, key in pairs(propMap) do
                if theme[key] ~= nil then
                    pcall(function()
                        obj[prop] = theme[key]
                    end)
                end
            end
        end
    end

    local function makeDraggable(dragHandle, targetFrame)
        local dragging = false
        local dragStart, startPos

        track(dragHandle.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 then
                dragging = true
                dragStart = input.Position
                startPos = targetFrame.Position
            end
        end))

        track(UserInputService.InputChanged:Connect(function(input)
            if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
                local delta = input.Position - dragStart
                targetFrame.Position = UDim2.new(
                    startPos.X.Scale,
                    startPos.X.Offset + delta.X,
                    startPos.Y.Scale,
                    startPos.Y.Offset + delta.Y
                )
            end
        end))

        track(UserInputService.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 then
                dragging = false
            end
        end))
    end

    -- Root ScreenGui & Overlay Layer
    local RootGui = create("ScreenGui", {
        Name = "RynPixelUI_" .. HttpService:GenerateGUID(false):sub(1, 8),
        ResetOnSpawn = false,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        IgnoreGuiInset = true,
    })
    Services.protectGui(RootGui)
    RootGui.Parent = Services.getGuiParent()

    local OverlayLayer = create("Frame", {
        Name = "OverlayLayer",
        BackgroundTransparency = 1,
        Size = UDim2.fromScale(1, 1),
        ZIndex = 100,
    }, RootGui)

    local ActivePopup = nil
    local function closeActivePopup()
        if ActivePopup and ActivePopup.Close then
            ActivePopup.Close()
        end
        ActivePopup = nil
    end

    local function setActivePopup(popup)
        ActivePopup = popup
    end

    local function getActivePopup()
        return ActivePopup
    end

    -- Tooltip overlay helper (lazily constructed so Theme is already loaded)
    local tooltipOuter, tooltipInner, tooltipBody, tooltipLabel
    local function ensureTooltip()
        if tooltipOuter and tooltipOuter.Parent then
            return
        end
        tooltipOuter = create("Frame", {
            Name = "RynTooltip",
            BorderSizePixel = 0,
            Size = UDim2.fromOffset(120, 22),
            Visible = false,
            ZIndex = 150,
        }, OverlayLayer)
        bindTheme(tooltipOuter, { BackgroundColor3 = "OuterBorder" })

        tooltipInner = create("Frame", {
            Name = "InnerBorder",
            BorderSizePixel = 0,
            Position = UDim2.fromOffset(1, 1),
            Size = UDim2.new(1, -2, 1, -2),
            ZIndex = 150,
        }, tooltipOuter)
        bindTheme(tooltipInner, { BackgroundColor3 = "AccentDark" })

        tooltipBody = create("Frame", {
            Name = "Body",
            BorderSizePixel = 0,
            Position = UDim2.fromOffset(1, 1),
            Size = UDim2.new(1, -2, 1, -2),
            ZIndex = 150,
        }, tooltipInner)
        bindTheme(tooltipBody, { BackgroundColor3 = "TopBar" })

        tooltipLabel = create("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(6, 2),
            Size = UDim2.new(1, -12, 1, -4),
            Font = Enum.Font.Code,
            Text = "",
            TextSize = 11,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Center,
            ZIndex = 151,
        }, tooltipBody)
        bindTheme(tooltipLabel, { TextColor3 = "Text" })
    end

    local function showTooltip(text, x, y)
        if not text or text == "" then
            if tooltipOuter then
                tooltipOuter.Visible = false
            end
            return
        end
        ensureTooltip()
        tooltipLabel.Text = tostring(text)
        local maxW = 240
        local textW = math.min(maxW, math.max(40, #tooltipLabel.Text * 7 + 16))
        local lines = math.max(1, math.ceil((#tooltipLabel.Text * 7) / (maxW - 16)))
        local boxH = lines * 14 + 10
        tooltipOuter.Size = UDim2.fromOffset(textW, boxH)

        local posX = (x or 0) + 12
        local posY = (y or 0) + 14
        local screen = OverlayLayer.AbsoluteSize
        if screen.X > 0 and posX + textW > screen.X - 8 then
            posX = math.max(8, (x or 0) - textW - 8)
        end
        if screen.Y > 0 and posY + boxH > screen.Y - 8 then
            posY = math.max(8, (y or 0) - boxH - 8)
        end

        tooltipOuter.Position = UDim2.fromOffset(posX, posY)
        tooltipOuter.Visible = true
    end

    local function hideTooltip()
        if tooltipOuter then
            tooltipOuter.Visible = false
        end
    end

    local function isPointInGui(guiObj, pt)
        if not guiObj or not guiObj.Parent then
            return false
        end
        local p = guiObj.AbsolutePosition
        local s = guiObj.AbsoluteSize
        return pt.X >= p.X and pt.X <= p.X + s.X and pt.Y >= p.Y and pt.Y <= p.Y + s.Y
    end

    track(UserInputService.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2 then
            if ActivePopup and ActivePopup.Frame and ActivePopup.Frame.Parent then
                local mousePt = UserInputService:GetMouseLocation()
                local insidePopup = isPointInGui(ActivePopup.Frame, mousePt)
                local insideTrigger = isPointInGui(ActivePopup.Trigger, mousePt)
                if not insidePopup and not insideTrigger then
                    closeActivePopup()
                end
            end
        end
    end))

    Ryn._CleanupCallbacks = Ryn._CleanupCallbacks or {}

    local function onUnload(fn)
        if type(fn) == "function" then
            table.insert(Ryn._CleanupCallbacks, fn)
        end
    end

    Ryn._Drawings = Ryn._Drawings or {}
    local function trackDrawing(obj)
        if not obj then return obj end
        table.insert(Ryn._Drawings, obj)
        if typeof(getgenv) == "function" then
            local env = getgenv()
            if env then
                env.__RYN_DRAWINGS = env.__RYN_DRAWINGS or {}
                table.insert(env.__RYN_DRAWINGS, obj)
            end
        end
        return obj
    end

    function Ryn:Unload()
        if self._Unloaded then return end
        self._Unloaded = true
        closeActivePopup()
        if self._CleanupCallbacks then
            for i = #self._CleanupCallbacks, 1, -1 do
                pcall(self._CleanupCallbacks[i])
            end
            table.clear(self._CleanupCallbacks)
        end
        for _, conn in ipairs(self._Connections) do
            pcall(function()
                conn:Disconnect()
            end)
        end
        table.clear(self._Connections)
        if self._ThemeListeners then
            table.clear(self._ThemeListeners)
        end
        if self._ThemeCallbacks then
            table.clear(self._ThemeCallbacks)
        end
        self._OpenCommandBar = nil
        if RootGui and RootGui.Parent then
            RootGui:Destroy()
        end
        if Ryn._Drawings then
            for _, d in ipairs(Ryn._Drawings) do
                pcall(function()
                    d.Visible = false
                    d:Remove()
                end)
            end
            table.clear(Ryn._Drawings)
        end
        local cam = workspace.CurrentCamera
        if cam then
            for _, child in ipairs(cam:GetChildren()) do
                if child.Name == "RynWeaponVisuals3D" or string.sub(child.Name, 1, 3) == "Ryn" then
                    pcall(function() child:Destroy() end)
                end
            end
        end
    end

    Ryn._Internal.track = track
    Ryn._Internal.trackDrawing = trackDrawing
    Ryn._Internal.onUnload = onUnload
    Ryn._Internal.create = create
    Ryn._Internal.tween = tween
    Ryn._Internal.bindTheme = bindTheme
    Ryn._Internal.makeDraggable = makeDraggable
    Ryn._Internal.RootGui = RootGui
    Ryn._Internal.OverlayLayer = OverlayLayer
    Ryn._Internal.closeActivePopup = closeActivePopup
    Ryn._Internal.setActivePopup = setActivePopup
    Ryn._Internal.getActivePopup = getActivePopup
    Ryn._Internal.showTooltip = showTooltip
    Ryn._Internal.hideTooltip = hideTooltip

    return Ryn._Internal
end
