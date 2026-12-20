--[[
    Ryn UI Library (v1.0.0)
    Pixel-Art Browser-Tab UI Framework for Roblox Client Execution (Potassium)
    Inspired by Eazvy/UILibs conventions with modernized overlay rendering,
    procedural pixel-art icons, crisp 0px-radius pixel bevels, and zero search bars.
]]

local Ryn = {
    Version = "1.0.0",
    Flags = {},
    Options = {},
    Themes = {},
    ActiveTheme = "RynDark",
    Windows = {},
    _Connections = {},
    _ThemeListeners = {},
    _Unloaded = false,
}

-- ============================================================================
-- 1. SERVICES & POTASSIUM COMPATIBILITY
-- ============================================================================

local function getService(name)
    local svc = game:GetService(name)
    if typeof(cloneref) == "function" then
        local ok, cloned = pcall(cloneref, svc)
        if ok and cloned then
            return cloned
        end
    end
    return svc
end

local Players = getService("Players")
local UserInputService = getService("UserInputService")
local TweenService = getService("TweenService")
local RunService = getService("RunService")
local HttpService = getService("HttpService")
local CoreGui = getService("CoreGui")
local Stats = getService("Stats")

local LocalPlayer = Players.LocalPlayer
local Mouse = LocalPlayer and LocalPlayer:GetMouse()

local function getGuiParent()
    if typeof(gethui) == "function" then
        local ok, hui = pcall(gethui)
        if ok and hui then
            return hui
        end
    end
    if CoreGui then
        return CoreGui
    end
    if LocalPlayer then
        return LocalPlayer:WaitForChild("PlayerGui")
    end
    return nil
end

local function protectGui(gui)
    if typeof(protectgui) == "function" then
        pcall(protectgui, gui)
    elseif syn and typeof(syn.protect_gui) == "function" then
        pcall(syn.protect_gui, gui)
    end
end

local function hasFS()
    return typeof(writefile) == "function"
        and typeof(readfile) == "function"
        and typeof(isfile) == "function"
end

-- Clean up any previous Ryn instance on re-execution in Potassium
if typeof(getgenv) == "function" then
    local env = getgenv()
    if env and env.__RYN_INSTANCE and typeof(env.__RYN_INSTANCE.Unload) == "function" then
        pcall(function()
            env.__RYN_INSTANCE:Unload()
        end)
    end
    if env then
        env.__RYN_INSTANCE = Ryn
    end
end

-- ============================================================================
-- 2. CONNECTION & TWEEN UTILITIES
-- ============================================================================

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

-- ============================================================================
-- 3. PIXEL ART THEMES
-- ============================================================================

Ryn.Themes = {
    RynDark = {
        OuterBorder  = Color3.fromRGB(10, 11, 16),
        InnerBorder  = Color3.fromRGB(48, 54, 74),
        WindowBg     = Color3.fromRGB(18, 20, 28),
        TopBar       = Color3.fromRGB(24, 27, 38),
        TabBar       = Color3.fromRGB(15, 17, 24),
        TabActive    = Color3.fromRGB(28, 32, 46),
        TabInactive  = Color3.fromRGB(20, 22, 31),
        SectionBg    = Color3.fromRGB(23, 26, 36),
        SectionHead  = Color3.fromRGB(30, 34, 48),
        ControlBg    = Color3.fromRGB(31, 35, 49),
        ControlHover = Color3.fromRGB(40, 46, 64),
        Accent       = Color3.fromRGB(88, 214, 255),
        AccentDark   = Color3.fromRGB(42, 128, 168),
        Text         = Color3.fromRGB(238, 242, 255),
        TextMuted    = Color3.fromRGB(142, 152, 180),
        Success      = Color3.fromRGB(92, 230, 140),
        Warning      = Color3.fromRGB(255, 202, 82),
        Danger       = Color3.fromRGB(255, 92, 112),
    },
    GameBoy = {
        OuterBorder  = Color3.fromRGB(15, 28, 15),
        InnerBorder  = Color3.fromRGB(64, 102, 56),
        WindowBg     = Color3.fromRGB(24, 42, 24),
        TopBar       = Color3.fromRGB(32, 56, 32),
        TabBar       = Color3.fromRGB(18, 34, 18),
        TabActive    = Color3.fromRGB(42, 74, 40),
        TabInactive  = Color3.fromRGB(26, 46, 26),
        SectionBg    = Color3.fromRGB(29, 51, 29),
        SectionHead  = Color3.fromRGB(38, 66, 36),
        ControlBg    = Color3.fromRGB(36, 64, 34),
        ControlHover = Color3.fromRGB(48, 84, 45),
        Accent       = Color3.fromRGB(155, 224, 88),
        AccentDark   = Color3.fromRGB(88, 148, 46),
        Text         = Color3.fromRGB(218, 245, 180),
        TextMuted    = Color3.fromRGB(132, 172, 108),
        Success      = Color3.fromRGB(155, 224, 88),
        Warning      = Color3.fromRGB(224, 214, 88),
        Danger       = Color3.fromRGB(224, 108, 88),
    },
    Cyberpunk = {
        OuterBorder  = Color3.fromRGB(12, 8, 20),
        InnerBorder  = Color3.fromRGB(82, 42, 110),
        WindowBg     = Color3.fromRGB(20, 14, 32),
        TopBar       = Color3.fromRGB(28, 18, 44),
        TabBar       = Color3.fromRGB(15, 10, 24),
        TabActive    = Color3.fromRGB(42, 24, 64),
        TabInactive  = Color3.fromRGB(24, 16, 38),
        SectionBg    = Color3.fromRGB(26, 18, 40),
        SectionHead  = Color3.fromRGB(38, 24, 58),
        ControlBg    = Color3.fromRGB(36, 24, 54),
        ControlHover = Color3.fromRGB(52, 34, 78),
        Accent       = Color3.fromRGB(255, 68, 188),
        AccentDark   = Color3.fromRGB(168, 32, 120),
        Text         = Color3.fromRGB(248, 236, 255),
        TextMuted    = Color3.fromRGB(164, 134, 192),
        Success      = Color3.fromRGB(72, 245, 198),
        Warning      = Color3.fromRGB(255, 212, 68),
        Danger       = Color3.fromRGB(255, 64, 96),
    },
    Crimson = {
        OuterBorder  = Color3.fromRGB(12, 10, 12),
        InnerBorder  = Color3.fromRGB(78, 36, 44),
        WindowBg     = Color3.fromRGB(20, 16, 18),
        TopBar       = Color3.fromRGB(28, 20, 24),
        TabBar       = Color3.fromRGB(16, 12, 14),
        TabActive    = Color3.fromRGB(42, 24, 28),
        TabInactive  = Color3.fromRGB(24, 18, 20),
        SectionBg    = Color3.fromRGB(26, 20, 22),
        SectionHead  = Color3.fromRGB(38, 24, 28),
        ControlBg    = Color3.fromRGB(36, 26, 28),
        ControlHover = Color3.fromRGB(50, 34, 38),
        Accent       = Color3.fromRGB(255, 76, 98),
        AccentDark   = Color3.fromRGB(164, 36, 52),
        Text         = Color3.fromRGB(248, 238, 240),
        TextMuted    = Color3.fromRGB(168, 136, 142),
        Success      = Color3.fromRGB(98, 224, 142),
        Warning      = Color3.fromRGB(255, 196, 78),
        Danger       = Color3.fromRGB(255, 64, 82),
    },
}

function Ryn:SetTheme(themeName)
    if not self.Themes[themeName] then
        return false
    end
    self.ActiveTheme = themeName
    local theme = self.Themes[themeName]
    for obj, propMap in pairs(self._ThemeListeners) do
        if not obj or not obj.Parent then
            self._ThemeListeners[obj] = nil
        else
            for prop, key in pairs(propMap) do
                if theme[key] ~= nil then
                    pcall(function()
                        obj[prop] = theme[key]
                    end)
                end
            end
        end
    end
    return true
end

-- ============================================================================
-- 4. PROCEDURAL PIXEL ART BITMAP ENGINE (8x8 SPRITES)
-- ============================================================================

local PIXEL_FONT = Enum.Font.Arcade
local MONO_FONT  = Enum.Font.Code

Ryn.Icons = {
    Home = {
        "...##...",
        "..####..",
        ".######.",
        "########",
        ".######.",
        ".##..##.",
        ".##..##.",
        ".######.",
    },
    Combat = {
        "......##",
        ".....###",
        "....###.",
        ".#.###..",
        "..###...",
        ".###.#..",
        "###.....",
        "##......",
    },
    Visuals = {
        "........",
        "..####..",
        ".#....#.",
        "#..##..#",
        "#..##..#",
        ".#....#.",
        "..####..",
        "........",
    },
    Player = {
        "..####..",
        "..####..",
        "..####..",
        "...##...",
        ".######.",
        "#..##..#",
        "..#..#..",
        ".##..##.",
    },
    Settings = {
        "..#..#..",
        ".######.",
        "##.##.##",
        ".#....#.",
        ".#....#.",
        "##.##.##",
        ".######.",
        "..#..#..",
    },
    Config = {
        "######..",
        "#....#..",
        "########",
        "#......#",
        "#..##..#",
        "#......#",
        "########",
        "........",
    },
    Palette = {
        "..####..",
        ".#.##.#.",
        "#.#..#.#",
        "#......#",
        "#.##...#",
        ".#.##.#.",
        "..####..",
        "........",
    },
    Terminal = {
        "########",
        "#......#",
        "#.#....#",
        "#..#...#",
        "#.#....#",
        "#...###.",
        "#......#",
        "########",
    },
    Close = {
        "#......#",
        ".#....#.",
        "..#..#..",
        "...##...",
        "...##...",
        "..#..#..",
        ".#....#.",
        "#......#",
    },
    Minimize = {
        "........",
        "........",
        "........",
        "........",
        "........",
        ".######.",
        ".######.",
        "........",
    },
    Check = {
        ".......#",
        "......##",
        ".....##.",
        "#...##..",
        "##.##...",
        ".###....",
        "..#.....",
        "........",
    },
    ArrowDown = {
        "........",
        "........",
        ".######.",
        "..####..",
        "...##...",
        "........",
        "........",
        "........",
    },
    Plus = {
        "...##...",
        "...##...",
        "...##...",
        "########",
        "########",
        "...##...",
        "...##...",
        "...##...",
    },
    Info = {
        "...##...",
        "...##...",
        "........",
        "...##...",
        "...##...",
        "...##...",
        "...##...",
        "..####..",
    },
    Shield = {
        ".######.",
        "########",
        "##.##.##",
        "########",
        ".######.",
        "..####..",
        "...##...",
        "........",
    },
}

local function renderPixelIcon(parent, iconName, pixelSize, colorKeyOrColor)
    local grid = type(iconName) == "table" and iconName or Ryn.Icons[iconName] or Ryn.Icons.Terminal
    local rows = #grid
    local cols = #grid[1]
    local px = pixelSize or 2

    local container = create("Frame", {
        Name = "PixelIcon",
        BackgroundTransparency = 1,
        Size = UDim2.fromOffset(cols * px, rows * px),
    }, parent)

    for y = 1, rows do
        local line = grid[y]
        for x = 1, cols do
            if string.sub(line, x, x) == "#" then
                local cell = create("Frame", {
                    BorderSizePixel = 0,
                    Position = UDim2.fromOffset((x - 1) * px, (y - 1) * px),
                    Size = UDim2.fromOffset(px, px),
                }, container)
                if typeof(colorKeyOrColor) == "Color3" then
                    cell.BackgroundColor3 = colorKeyOrColor
                else
                    bindTheme(cell, { BackgroundColor3 = colorKeyOrColor or "Text" })
                end
            end
        end
    end

    return container
end

-- Helper to construct crisp double-bevel pixel frames (0px corner radius)
local function createPixelBox(parent, props, outerKey, innerKey, bgKey)
    local outer = create("Frame", {
        Name = props and props.Name or "PixelBox",
        BorderSizePixel = 0,
        Position = props and props.Position or UDim2.new(),
        Size = props and props.Size or UDim2.fromOffset(100, 100),
        AnchorPoint = props and props.AnchorPoint or Vector2.new(0, 0),
        ZIndex = props and props.ZIndex or 1,
        ClipsDescendants = props and props.ClipsDescendants or false,
        Visible = props and props.Visible ~= nil and props.Visible or true,
    }, parent)
    bindTheme(outer, { BackgroundColor3 = outerKey or "OuterBorder" })

    local inner = create("Frame", {
        Name = "InnerBorder",
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(1, 1),
        Size = UDim2.new(1, -2, 1, -2),
        ZIndex = outer.ZIndex,
    }, outer)
    bindTheme(inner, { BackgroundColor3 = innerKey or "InnerBorder" })

    local body = create("Frame", {
        Name = "Body",
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(1, 1),
        Size = UDim2.new(1, -2, 1, -2),
        ZIndex = outer.ZIndex,
        ClipsDescendants = props and props.BodyClips or false,
    }, inner)
    bindTheme(body, { BackgroundColor3 = bgKey or "WindowBg" })

    return outer, body, inner
end

-- ============================================================================
-- 5. ROOT SCREENGUI & NOTIFICATION SYSTEM
-- ============================================================================

local RootGui = create("ScreenGui", {
    Name = "RynPixelUI_" .. HttpService:GenerateGUID(false):sub(1, 8),
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    IgnoreGuiInset = true,
})
protectGui(RootGui)
RootGui.Parent = getGuiParent()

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

-- Notification container (bottom-right)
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

function Ryn:Notify(cfg)
    cfg = cfg or {}
    local title = tostring(cfg.Title or "Ryn")
    local content = tostring(cfg.Content or cfg.Text or "")
    local duration = tonumber(cfg.Duration) or 3.5
    local kind = cfg.Type or "Info" -- Info | Success | Warning | Danger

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

    local outer, body = createPixelBox(NotifyContainer, {
        Name = "Toast",
        Size = UDim2.fromOffset(300, 62),
        ZIndex = 91,
    }, "OuterBorder", accentKey, "WindowBg")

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
    tween(progFill, duration, { Size = UDim2.new(0, 0, 1, 0) }, Enum.EasingStyle.Linear)

    task.delay(duration, function()
        if outer and outer.Parent then
            outer:Destroy()
        end
    end)
end

-- ============================================================================
-- 6. WATERMARK & KEYBIND LIST HUD
-- ============================================================================

function Ryn:CreateWatermark(cfg)
    cfg = cfg or {}
    local title = cfg.Title or "RYN"
    local visible = cfg.Visible ~= false

    local outer, body = createPixelBox(RootGui, {
        Name = "Watermark",
        Position = UDim2.fromOffset(16, 16),
        Size = UDim2.fromOffset(250, 28),
        ZIndex = 80,
        Visible = visible,
    }, "OuterBorder", "InnerBorder", "TopBar")

    local accentLine = create("Frame", {
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 2),
        ZIndex = 81,
    }, body)
    bindTheme(accentLine, { BackgroundColor3 = "Accent" })

    local iconBox = create("Frame", {
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(8, 6),
        Size = UDim2.fromOffset(16, 16),
        ZIndex = 81,
    }, body)
    renderPixelIcon(iconBox, "Terminal", 2, "Accent")

    local label = create("TextLabel", {
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(28, 2),
        Size = UDim2.new(1, -34, 1, -2),
        Font = MONO_FONT,
        Text = title .. " | 60 FPS | 0 ms",
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 81,
    }, body)
    bindTheme(label, { TextColor3 = "Text" })

    local fpsAccum, frames = 0, 0
    local conn = track(RunService.RenderStepped:Connect(function(dt)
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
            outer.Size = UDim2.fromOffset(math.max(180, label.TextBounds.X + 44), 28)
            fpsAccum = 0
            frames = 0
        end
    end))

    return {
        SetVisible = function(_, state)
            outer.Visible = state
        end,
        Destroy = function()
            if conn then conn:Disconnect() end
            outer:Destroy()
        end,
    }
end

-- ============================================================================
-- 7. DRAG & RESIZE HELPERS
-- ============================================================================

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

-- ============================================================================
-- 8. WINDOW & BROWSER-TAB ARCHITECTURE (NO SEARCH BAR)
-- ============================================================================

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

    -- ========================================================================
    -- BROWSER TAB CREATION
    -- ========================================================================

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

        -- ====================================================================
        -- SECTION / GROUPBOX BUILDER
        -- ====================================================================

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

            -- ----------------------------------------------------------------
            -- LABEL / PARAGRAPH / DIVIDER
            -- ----------------------------------------------------------------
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

            -- ----------------------------------------------------------------
            -- BUTTON
            -- ----------------------------------------------------------------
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

            -- ----------------------------------------------------------------
            -- TOGGLE (with optional Flag)
            -- ----------------------------------------------------------------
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

            -- ----------------------------------------------------------------
            -- SLIDER (pixel-stepped bar)
            -- ----------------------------------------------------------------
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

            -- ----------------------------------------------------------------
            -- DROPDOWN (Overlay-rendered, zero search bar)
            -- ----------------------------------------------------------------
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

                    ActivePopup = {
                        Frame = popOuter,
                        Trigger = boxOuter,
                        Close = function()
                            isOpen = false
                            if popOuter and popOuter.Parent then
                                popOuter:Destroy()
                            end
                        end,
                    }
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

            -- ----------------------------------------------------------------
            -- KEYBIND
            -- ----------------------------------------------------------------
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

            -- ----------------------------------------------------------------
            -- TEXT INPUT
            -- ----------------------------------------------------------------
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

            -- ----------------------------------------------------------------
            -- COLOR PICKER (Overlay HSV Pixel Picker)
            -- ----------------------------------------------------------------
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

                    ActivePopup = {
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
                    }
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

-- ============================================================================
-- 9. CONFIG MANAGER (POTASSIUM FILESYSTEM)
-- ============================================================================

function Ryn:SaveConfig(folder, name)
    if not hasFS() then
        self:Notify({ Title = "Config", Content = "Filesystem API unavailable.", Type = "Warning" })
        return false
    end
    folder = folder or "RynConfigs"
    name = name or "default"
    if typeof(isfolder) == "function" and typeof(makefolder) == "function" and not isfolder(folder) then
        makefolder(folder)
    end

    local payload = {}
    for flag, opt in pairs(self.Options) do
        if opt.Type == "ColorPicker" then
            payload[flag] = { __color = opt.Value:ToHex() }
        elseif opt.Type == "Keybind" then
            payload[flag] = { __keycode = opt.Value.Name }
        else
            payload[flag] = opt.Value
        end
    end

    local ok, encoded = pcall(HttpService.JSONEncode, HttpService, payload)
    if not ok then return false end
    writefile(folder .. "/" .. name .. ".json", encoded)
    self:Notify({ Title = "Config Saved", Content = name .. ".json", Type = "Success" })
    return true
end

function Ryn:LoadConfig(folder, name)
    if not hasFS() then return false end
    folder = folder or "RynConfigs"
    name = name or "default"
    local path = folder .. "/" .. name .. ".json"
    if not isfile(path) then
        self:Notify({ Title = "Config", Content = "File not found: " .. name, Type = "Warning" })
        return false
    end

    local ok, decoded = pcall(HttpService.JSONDecode, HttpService, readfile(path))
    if not ok or type(decoded) ~= "table" then return false end

    for flag, val in pairs(decoded) do
        local opt = self.Options[flag]
        if opt and opt.Set then
            if type(val) == "table" and val.__color then
                opt:Set(Color3.fromHex(val.__color))
            elseif type(val) == "table" and val.__keycode then
                local kc = Enum.KeyCode[val.__keycode]
                if kc then opt:Set(kc) end
            else
                opt:Set(val)
            end
        end
    end

    self:Notify({ Title = "Config Loaded", Content = name .. ".json", Type = "Success" })
    return true
end

-- ============================================================================
-- 10. CLEANUP / UNLOAD
-- ============================================================================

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

return Ryn
