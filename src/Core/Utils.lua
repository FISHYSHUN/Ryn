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

    track(UserInputService.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2 then
            if ActivePopup and ActivePopup.Frame and ActivePopup.Frame.Parent then
                local pos = UserInputService:GetMouseLocation()
                local f = ActivePopup.Frame
                local absPos = f.AbsolutePosition
                local absSize = f.AbsoluteSize
                local insidePopup = pos.X >= absPos.X and pos.X <= absPos.X + absSize.X
                    and pos.Y >= absPos.Y and pos.Y <= absPos.Y + absSize.Y
                local insideTrigger = false
                if ActivePopup.Trigger then
                    local tp = ActivePopup.Trigger.AbsolutePosition
                    local ts = ActivePopup.Trigger.AbsoluteSize
                    insideTrigger = pos.X >= tp.X and pos.X <= tp.X + ts.X
                        and pos.Y >= tp.Y and pos.Y <= tp.Y + ts.Y
                end
                if not insidePopup and not insideTrigger then
                    closeActivePopup()
                end
            end
        end
    end))

    function Ryn:Unload()
        if self._Unloaded then return end
        self._Unloaded = true
        closeActivePopup()
        for _, conn in ipairs(self._Connections) do
            pcall(function()
                conn:Disconnect()
            end)
        end
        table.clear(self._Connections)
        table.clear(self._ThemeListeners)
        if RootGui and RootGui.Parent then
            RootGui:Destroy()
        end
    end

    Ryn._Internal.track = track
    Ryn._Internal.create = create
    Ryn._Internal.tween = tween
    Ryn._Internal.bindTheme = bindTheme
    Ryn._Internal.makeDraggable = makeDraggable
    Ryn._Internal.RootGui = RootGui
    Ryn._Internal.OverlayLayer = OverlayLayer
    Ryn._Internal.closeActivePopup = closeActivePopup
    Ryn._Internal.setActivePopup = setActivePopup
    Ryn._Internal.getActivePopup = getActivePopup

    return Ryn._Internal
end
