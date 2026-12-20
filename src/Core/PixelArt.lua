--[[
    Ryn UI Library - Procedural Pixel Art Bitmap Engine (8x8 Sprites)
    Defines 8x8 pixel icons, typography constants, renderPixelIcon(), and
    createPixelBox() for 0px-radius double-bevel pixel frames.
]]

return function(Ryn)
    local Internal = Ryn._Internal
    local Services = Ryn._Services
    local RunService = Services.RunService
    local create = Internal.create
    local track = Internal.track
    local bindTheme = Internal.bindTheme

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
        Star = {
            "...##...",
            "...##...",
            "########",
            ".######.",
            "..####..",
            ".##..##.",
            "##....##",
            "........",
        },
        Lock = {
            "..####..",
            ".#....#.",
            ".#....#.",
            "########",
            "###..###",
            "###..###",
            "########",
            "........",
        },
        Unlock = {
            "..####..",
            ".#....#.",
            ".#......",
            "########",
            "###..###",
            "###..###",
            "########",
            "........",
        },
        Bell = {
            "...##...",
            "..####..",
            ".######.",
            ".######.",
            ".######.",
            "########",
            "...##...",
            "........",
        },
        Trash = {
            "..####..",
            "########",
            ".######.",
            ".#.##.#.",
            ".#.##.#.",
            ".#.##.#.",
            ".######.",
            "........",
        },
        Copy = {
            "#####...",
            "#...#...",
            "#.#####.",
            "#.#...#.",
            "###...#.",
            "..#...#.",
            "..#####.",
            "........",
        },
        Save = {
            "#######.",
            "#.#..###",
            "#.#..###",
            "#......#",
            "#.####.#",
            "#.#..#.#",
            "########",
            "........",
        },
        Folder = {
            "###.....",
            "####....",
            "########",
            "#......#",
            "#......#",
            "#......#",
            "########",
            "........",
        },
        Bolt = {
            "....###.",
            "...###..",
            "..###...",
            ".######.",
            "...###..",
            "..###...",
            ".##.....",
            "........",
        },
        Crosshair = {
            "...##...",
            ".#.##.#.",
            ".#....#.",
            "##.##.##",
            "##.##.##",
            ".#....#.",
            ".#.##.#.",
            "...##...",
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
        local visible = true
        if props and props.Visible ~= nil then
            visible = props.Visible
        end

        local outer = create("Frame", {
            Name = props and props.Name or "PixelBox",
            BorderSizePixel = 0,
            Position = props and props.Position or UDim2.new(),
            Size = props and props.Size or UDim2.fromOffset(100, 100),
            AnchorPoint = props and props.AnchorPoint or Vector2.new(0, 0),
            ZIndex = props and props.ZIndex or 1,
            ClipsDescendants = props and props.ClipsDescendants or false,
            Visible = visible,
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

    -- Stepped, quantized UIGradient (discrete pixel bands) that updates on SetTheme
    local function createPixelGradient(parent, rotation, startKey, endKey, steps)
        local bandCount = math.clamp(tonumber(steps) or 6, 2, 10)
        local grad = create("UIGradient", {
            Name = "PixelGradient",
            Rotation = rotation or 0,
        }, parent)

        local function applyPalette(theme)
            theme = theme or Ryn.Themes[Ryn.ActiveTheme] or {}
            local startCol = typeof(startKey) == "Color3" and startKey or theme[startKey or "Accent"] or Color3.fromRGB(88, 214, 255)
            local endCol = typeof(endKey) == "Color3" and endKey or theme[endKey or "GradientEnd"] or Color3.fromRGB(36, 42, 62)

            local keypoints = {}
            for i = 0, bandCount - 1 do
                local t0 = i / bandCount
                local t1 = (i == bandCount - 1) and 1 or ((i + 1) / bandCount - 0.001)
                local alpha = i / math.max(1, bandCount - 1)
                local col = startCol:Lerp(endCol, alpha)
                table.insert(keypoints, ColorSequenceKeypoint.new(t0, col))
                table.insert(keypoints, ColorSequenceKeypoint.new(t1, col))
            end
            grad.Color = ColorSequence.new(keypoints)
        end

        applyPalette(Ryn.Themes[Ryn.ActiveTheme])
        Ryn._ThemeCallbacks = Ryn._ThemeCallbacks or {}
        Ryn._ThemeCallbacks[grad] = applyPalette

        return grad
    end

    -- Animated 2x2 Bayer-dithered diagonal pixel background (~15 FPS stepped motion)
    local function createAnimatedPixelBg(parent, cols, rows, zIndex)
        cols = cols or 22
        rows = rows or 16
        zIndex = zIndex or 10

        local bgFrame = create("Frame", {
            Name = "AnimatedPixelBg",
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            ClipsDescendants = true,
            ZIndex = zIndex,
        }, parent)

        local BAYER_2X2 = {
            { 0 / 4, 2 / 4 },
            { 3 / 4, 1 / 4 },
        }

        local cells = {}
        for y = 1, rows do
            for x = 1, cols do
                local cell = create("Frame", {
                    BorderSizePixel = 0,
                    Position = UDim2.fromScale((x - 1) / cols, (y - 1) / rows),
                    Size = UDim2.fromScale(1 / cols, 1 / rows),
                    ZIndex = zIndex,
                }, bgFrame)
                table.insert(cells, {
                    Frame = cell,
                    X = x,
                    Y = y,
                    Bayer = BAYER_2X2[((y - 1) % 2) + 1][((x - 1) % 2) + 1],
                })
            end
        end

        local enabled = true
        local baseAlpha = 0.48
        local accum = 0
        local phase = 0

        local function stepFrame(currentPhase)
            local theme = Ryn.Themes[Ryn.ActiveTheme] or {}
            local c0 = theme.WindowBg or Color3.fromRGB(18, 20, 28)
            local c1 = theme.TabActive or Color3.fromRGB(28, 32, 46)
            local accentTint = c1:Lerp(theme.AccentDark or Color3.fromRGB(42, 128, 168), 0.28)

            for _, item in ipairs(cells) do
                local wave = 0.5 + 0.5 * math.sin((item.X / cols + item.Y / rows) * math.pi * 1.4 - currentPhase)
                local dithered = math.clamp(wave + (item.Bayer - 0.375) * 0.22, 0, 1)
                local band = math.floor(dithered * 5 + 0.5) / 5
                if band <= 0.5 then
                    item.Frame.BackgroundColor3 = c0:Lerp(c1, band * 2)
                else
                    item.Frame.BackgroundColor3 = c1:Lerp(accentTint, (band - 0.5) * 2)
                end
                if baseAlpha <= 0 then
                    item.Frame.BackgroundTransparency = 0
                elseif baseAlpha >= 1 then
                    item.Frame.BackgroundTransparency = 1
                else
                    item.Frame.BackgroundTransparency = math.clamp(baseAlpha - 0.10 + (1 - band) * 0.24, 0, 1)
                end
            end
        end

        stepFrame(0)

        local conn = track(RunService.RenderStepped:Connect(function(dt)
            if not enabled or not bgFrame.Parent then
                return
            end
            accum += dt
            if accum >= 0.065 then
                phase += accum * 0.55
                accum = 0
                stepFrame(phase)
            end
        end))

        return {
            Frame = bgFrame,
            SetEnabled = function(_, state)
                enabled = state ~= false
                bgFrame.Visible = enabled
            end,
            SetAlpha = function(_, alpha)
                baseAlpha = math.clamp(tonumber(alpha) or 0.48, 0, 1)
                stepFrame(phase)
            end,
            Destroy = function()
                if conn then
                    conn:Disconnect()
                    conn = nil
                end
                if bgFrame and bgFrame.Parent then
                    bgFrame:Destroy()
                end
            end,
        }
    end

    Internal.PIXEL_FONT = PIXEL_FONT
    Internal.MONO_FONT = MONO_FONT
    Internal.renderPixelIcon = renderPixelIcon
    Internal.createPixelBox = createPixelBox
    Internal.createPixelGradient = createPixelGradient
    Internal.createAnimatedPixelBg = createAnimatedPixelBg

    return Ryn.Icons
end
