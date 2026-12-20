--[[
    Ryn UI Library - Procedural Pixel Art Bitmap Engine (8x8 Sprites)
    Defines 8x8 pixel icons, typography constants, renderPixelIcon(),
    createPixelBox(), createPixelGradient(), and high-FPS 128x128 OLED cave
    + heartbeat glow background.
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
            local startCol = typeof(startKey) == "Color3" and startKey or theme[startKey or "Accent"] or Color3.fromRGB(242, 245, 255)
            local endCol = typeof(endKey) == "Color3" and endKey or theme[endKey or "GradientEnd"] or Color3.fromRGB(35, 39, 52)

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

    -- Zero-per-frame-WritePixelsBuffer 128x128 OLED Black Cave + Heartbeat White Glow
    local function createAnimatedPixelBg(parent, _cols, _rows, zIndex)
        zIndex = zIndex or 10

        local bgContainer = create("Frame", {
            Name = "AnimatedPixelBg",
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            ClipsDescendants = true,
            ZIndex = zIndex,
        }, parent)

        local AssetService = nil
        if Services.getService then
            pcall(function()
                AssetService = Services.getService("AssetService")
            end)
        end

        local canEditable = AssetService
            and typeof(AssetService.CreateEditableImage) == "function"
            and typeof(buffer) == "table"
            and typeof(buffer.create) == "function"
            and typeof(buffer.writeu32) == "function"
            and typeof(bit32) == "table"

        local caveImg, glowImg = nil, nil
        if canEditable then
            local ok1, img1 = pcall(function()
                return AssetService:CreateEditableImage({ Size = Vector2.new(128, 128) })
            end)
            local ok2, img2 = pcall(function()
                return AssetService:CreateEditableImage({ Size = Vector2.new(128, 128) })
            end)
            if ok1 and img1 and ok2 and img2 then
                caveImg = img1
                glowImg = img2
            else
                if ok1 and img1 then pcall(function() img1:Destroy() end) end
                if ok2 and img2 then pcall(function() img2:Destroy() end) end
            end
        end

        local baseAlpha = 0.25
        local enabled = true

        local function heartbeatPulse(t)
            local phase = (t % 1.25) / 1.25
            if phase < 0.14 then
                return math.sin((phase / 0.14) * math.pi)
            elseif phase >= 0.18 and phase < 0.34 then
                return 0.78 * math.sin(((phase - 0.18) / 0.16) * math.pi)
            elseif phase >= 0.34 then
                local u = (phase - 0.34) / 0.66
                return 0.18 * (1 - u) * (1 - u)
            end
            return 0.08
        end

        if caveImg and glowImg then
            local W, H = 128, 128
            local caveBuf = buffer.create(W * H * 4)
            local glowBuf = buffer.create(W * H * 4)

            local BAYER_4X4 = {
                {  0 / 16,  8 / 16,  2 / 16, 10 / 16 },
                { 12 / 16,  4 / 16, 14 / 16,  6 / 16 },
                {  3 / 16, 11 / 16,  1 / 16,  9 / 16 },
                { 15 / 16,  7 / 16, 13 / 16,  5 / 16 },
            }

            local function packRGBA(r, g, b, a)
                return bit32.bor(r, bit32.lshift(g, 8), bit32.lshift(b, 16), bit32.lshift(a, 24))
            end

            -- Bake ONCE: OLED-black cavern with jagged stalactites, basalt walls, Bayer 4x4 obsidian depth, and floor
            local oledBlack = packRGBA(0, 0, 0, 255)
            for y = 0, H - 1 do
                local bayerRow = BAYER_4X4[(y % 4) + 1]
                for x = 0, W - 1 do
                    local bayer = bayerRow[(x % 4) + 1]
                    local idx = (y * W + x) * 4

                    -- Jagged stalactite ceiling profile
                    local stalactiteH = 10
                        + math.floor(14 * math.abs(math.sin(x * 0.19)))
                        + math.floor(8 * math.abs(math.cos(x * 0.43 + 1.2)))
                        + ((x * 7) % 5)

                    -- Stepped basalt walls on left and right
                    local leftWall = 12 + math.floor(6 * math.sin(y * 0.11)) + ((y * 3) % 4)
                    local rightWall = 115 - math.floor(6 * math.cos(y * 0.12)) - ((y * 5) % 4)

                    -- Dark cavern floor
                    local floorY = 116 + ((x * 3) % 3)

                    local isRock = (y < stalactiteH) or (x < leftWall) or (x > rightWall) or (y >= floorY)
                    local packed = oledBlack

                    if isRock then
                        -- Edge rim vs deep rock using Bayer 4x4 obsidian shading
                        local distEdge = math.min(
                            math.abs(y - stalactiteH),
                            math.abs(x - leftWall),
                            math.abs(x - rightWall),
                            math.abs(y - floorY)
                        )
                        local shade = math.clamp(1 - distEdge / 18, 0, 1)
                        local q = math.clamp(shade + (bayer - 0.5) * 0.35, 0, 1)
                        local band = math.floor(q * 3 + 0.5) / 3
                        local r = math.floor(band * 20)
                        local g = math.floor(band * 22)
                        local b = math.floor(band * 29)
                        packed = packRGBA(r, g, b, 255)
                    else
                        -- Subtle Bayer-dithered obsidian depth near walls
                        local wallDist = math.min(x - leftWall, rightWall - x, y - stalactiteH)
                        if wallDist < 16 then
                            local depth = math.clamp(1 - wallDist / 16, 0, 1)
                            if depth + (bayer - 0.5) * 0.4 > 0.65 then
                                packed = packRGBA(6, 7, 10, 255)
                            end
                        end
                    end

                    buffer.writeu32(caveBuf, idx, packed)
                end
            end
            caveImg:WritePixelsBuffer(Vector2.zero, Vector2.new(W, H), caveBuf)

            -- Bake ONCE: Bayer 4x4 dithered radial white light centered at bottom center (64, 114)
            local cx, cy = 64, 114
            local maxR = 86
            for y = 0, H - 1 do
                local bayerRow = BAYER_4X4[(y % 4) + 1]
                for x = 0, W - 1 do
                    local bayer = bayerRow[(x % 4) + 1]
                    local idx = (y * W + x) * 4

                    local dx = x - cx
                    local dy = (y - cy) * 1.12
                    local dist = math.sqrt(dx * dx + dy * dy)
                    local falloff = math.clamp(1 - dist / maxR, 0, 1)
                    local curved = falloff * falloff

                    local dithered = math.clamp(curved + (bayer - 0.5) * 0.16, 0, 1)
                    local band = math.floor(dithered * 7 + 0.5) / 7
                    local a = math.floor(band * 220)
                    local packed
                    if a <= 4 then
                        packed = packRGBA(0, 0, 0, 0)
                    elseif band > 0.72 then
                        packed = packRGBA(255, 255, 255, a)
                    else
                        packed = packRGBA(242, 245, 255, a)
                    end
                    buffer.writeu32(glowBuf, idx, packed)
                end
            end
            glowImg:WritePixelsBuffer(Vector2.zero, Vector2.new(W, H), glowBuf)

            local caveLabel = create("ImageLabel", {
                Name = "CaveLayer",
                BackgroundTransparency = 1,
                Size = UDim2.fromScale(1, 1),
                ScaleType = Enum.ScaleType.Stretch,
                ResampleMode = Enum.ResamplerMode.Pixelated,
                ImageTransparency = baseAlpha,
                ZIndex = zIndex,
            }, bgContainer)

            local glowLabel = create("ImageLabel", {
                Name = "HeartbeatGlowLayer",
                BackgroundTransparency = 1,
                AnchorPoint = Vector2.new(0.5, 1),
                Position = UDim2.fromScale(0.5, 1),
                Size = UDim2.fromScale(1, 1),
                ScaleType = Enum.ScaleType.Stretch,
                ResampleMode = Enum.ResamplerMode.Pixelated,
                ImageTransparency = baseAlpha,
                ZIndex = zIndex + 1,
            }, bgContainer)

            local okC1 = pcall(function() caveLabel.ImageContent = Content.fromObject(caveImg) end)
            local okC2 = pcall(function() glowLabel.ImageContent = Content.fromObject(glowImg) end)

            if okC1 and okC2 then
                local timeAcc = 0
                local function applyHeartbeat(pulse)
                    caveLabel.ImageTransparency = baseAlpha
                    glowLabel.ImageTransparency = math.clamp(baseAlpha + (1 - baseAlpha) * (0.52 - pulse * 0.50), 0, 1)
                    local scale = 1 + pulse * 0.08
                    glowLabel.Size = UDim2.fromScale(scale, scale)
                end

                applyHeartbeat(0)

                local conn = track(RunService.RenderStepped:Connect(function(dt)
                    if not enabled or not bgContainer.Parent then
                        return
                    end
                    timeAcc += dt
                    applyHeartbeat(heartbeatPulse(timeAcc))
                end))

                return {
                    Frame = bgContainer,
                    SetEnabled = function(_, state)
                        enabled = state ~= false
                        bgContainer.Visible = enabled
                    end,
                    SetAlpha = function(_, alpha)
                        baseAlpha = math.clamp(tonumber(alpha) or 0.25, 0, 1)
                        applyHeartbeat(heartbeatPulse(timeAcc))
                    end,
                    Destroy = function()
                        if conn then
                            conn:Disconnect()
                            conn = nil
                        end
                        pcall(function() caveImg:Destroy() end)
                        pcall(function() glowImg:Destroy() end)
                        caveImg, glowImg = nil, nil
                        if bgContainer and bgContainer.Parent then
                            bgContainer:Destroy()
                        end
                    end,
                }
            end
        end

        -- Clean Frame fallback if EditableImage is unavailable
        local fallbackBg = create("Frame", {
            Name = "CaveFallback",
            BorderSizePixel = 0,
            BackgroundColor3 = Color3.fromRGB(0, 0, 0),
            BackgroundTransparency = baseAlpha,
            Size = UDim2.fromScale(1, 1),
            ZIndex = zIndex,
        }, bgContainer)

        local fallbackGlow = create("Frame", {
            Name = "HeartbeatGlowFallback",
            BorderSizePixel = 0,
            AnchorPoint = Vector2.new(0.5, 1),
            Position = UDim2.fromScale(0.5, 1),
            Size = UDim2.fromScale(0.6, 0.35),
            BackgroundColor3 = Color3.fromRGB(242, 245, 255),
            BackgroundTransparency = 0.75,
            ZIndex = zIndex + 1,
        }, bgContainer)
        create("UIGradient", {
            Rotation = -90,
            Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 0.2),
                NumberSequenceKeypoint.new(1, 1),
            }),
        }, fallbackGlow)

        local timeAcc = 0
        local conn = track(RunService.RenderStepped:Connect(function(dt)
            if not enabled or not bgContainer.Parent then
                return
            end
            timeAcc += dt
            local pulse = heartbeatPulse(timeAcc)
            fallbackGlow.BackgroundTransparency = math.clamp(baseAlpha + (1 - baseAlpha) * (0.78 - pulse * 0.45), 0, 1)
        end))

        return {
            Frame = bgContainer,
            SetEnabled = function(_, state)
                enabled = state ~= false
                bgContainer.Visible = enabled
            end,
            SetAlpha = function(_, alpha)
                baseAlpha = math.clamp(tonumber(alpha) or 0.25, 0, 1)
                fallbackBg.BackgroundTransparency = baseAlpha
            end,
            Destroy = function()
                if conn then
                    conn:Disconnect()
                    conn = nil
                end
                if bgContainer and bgContainer.Parent then
                    bgContainer:Destroy()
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
