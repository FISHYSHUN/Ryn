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

    Ryn.AnimatedIcons = {
        Terminal = {
            Ryn.Icons.Terminal,
            {
                "########",
                "#......#",
                "#.#....#",
                "#..#...#",
                "#.#....#",
                "#......#",
                "#......#",
                "########",
            },
        },
        Home = {
            Ryn.Icons.Home,
            {
                "...##...",
                "..####..",
                ".######.",
                "########",
                ".######.",
                ".######.",
                ".##..##.",
                ".######.",
            },
        },
        Combat = {
            Ryn.Icons.Combat,
            {
                ".....###",
                "....###.",
                "...###..",
                ".#.###..",
                "..###...",
                ".###.#..",
                "###.....",
                "##......",
            },
        },
        Visuals = {
            Ryn.Icons.Visuals,
            {
                "........",
                "..####..",
                ".#....#.",
                "#......#",
                "#..##..#",
                ".#....#.",
                "..####..",
                "........",
            },
        },
        Player = {
            Ryn.Icons.Player,
            {
                "..####..",
                "..####..",
                "..####..",
                "...##...",
                ".######.",
                "#..##..#",
                ".#....#.",
                ".##..##.",
            },
        },
        Settings = {
            Ryn.Icons.Settings,
            {
                ".#....#.",
                ".######.",
                "##.##.##",
                ".#....#.",
                ".#....#.",
                "##.##.##",
                ".######.",
                ".#....#.",
            },
        },
        Shield = {
            Ryn.Icons.Shield,
            {
                ".######.",
                "########",
                "########",
                "##.##.##",
                ".######.",
                "..####..",
                "...##...",
                "........",
            },
        },
        Crosshair = {
            Ryn.Icons.Crosshair,
            {
                "...##...",
                ".#....#.",
                ".#.##.#.",
                "##....##",
                "##....##",
                ".#.##.#.",
                ".#....#.",
                "...##...",
            },
        },
    }

    local animSpriteListeners = {}
    local animSpriteAccum = 0
    local animSpriteConn = nil

    local function ensureAnimSpriteLoop()
        if animSpriteConn then return end
        animSpriteConn = track(RunService.Heartbeat:Connect(function(dt)
            animSpriteAccum += dt
            if animSpriteAccum < 0.25 then
                return
            end
            animSpriteAccum = 0
            local now = os.clock()
            for i = #animSpriteListeners, 1, -1 do
                local item = animSpriteListeners[i]
                if not item.Container or not item.Container.Parent then
                    table.remove(animSpriteListeners, i)
                elseif not item.Paused and (now - item.LastTick) >= item.Interval then
                    item.LastTick = now
                    item.FrameIdx = (item.FrameIdx % #item.Frames) + 1
                    item.ApplyFrame(item.FrameIdx)
                end
            end
        end))
    end

    local function renderAnimatedPixelIcon(parent, iconName, pixelSize, colorKeyOrColor, fps)
        local frames = type(iconName) == "table" and iconName or Ryn.AnimatedIcons[iconName]
        if not frames or #frames <= 1 then
            local static = renderPixelIcon(parent, iconName, pixelSize, colorKeyOrColor)
            return {
                Container = static,
                SetPaused = function() end,
                SetColor = function(_, colKey)
                    for _, cell in ipairs(static:GetChildren()) do
                        if cell:IsA("Frame") then
                            if typeof(colKey) == "Color3" then
                                cell.BackgroundColor3 = colKey
                            else
                                bindTheme(cell, { BackgroundColor3 = colKey or "Text" })
                            end
                        end
                    end
                end,
                Destroy = function() static:Destroy() end,
            }
        end

        local rows = #frames[1]
        local cols = #frames[1][1]
        local px = pixelSize or 2
        local container = create("Frame", {
            Name = "AnimPixelIcon",
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(cols * px, rows * px),
        }, parent)

        local cells = {}
        for y = 1, rows do
            cells[y] = {}
            for x = 1, cols do
                local used = false
                for _, grid in ipairs(frames) do
                    if string.sub(grid[y], x, x) == "#" then
                        used = true
                        break
                    end
                end
                if used then
                    local cell = create("Frame", {
                        BorderSizePixel = 0,
                        Position = UDim2.fromOffset((x - 1) * px, (y - 1) * px),
                        Size = UDim2.fromOffset(px, px),
                        Visible = false,
                    }, container)
                    if typeof(colorKeyOrColor) == "Color3" then
                        cell.BackgroundColor3 = colorKeyOrColor
                    else
                        bindTheme(cell, { BackgroundColor3 = colorKeyOrColor or "Text" })
                    end
                    cells[y][x] = cell
                end
            end
        end

        local function applyFrame(idx)
            local grid = frames[idx]
            for y = 1, rows do
                local line = grid[y]
                local rowCells = cells[y]
                for x = 1, cols do
                    local cell = rowCells[x]
                    if cell then
                        cell.Visible = (string.sub(line, x, x) == "#")
                    end
                end
            end
        end

        applyFrame(1)
        local entry = {
            Container = container,
            Frames = frames,
            FrameIdx = 1,
            Interval = 1 / math.max(1, fps or 3),
            LastTick = os.clock(),
            Paused = false,
            ApplyFrame = applyFrame,
        }
        table.insert(animSpriteListeners, entry)
        ensureAnimSpriteLoop()

        return {
            Container = container,
            SetPaused = function(_, paused)
                entry.Paused = paused == true
                if entry.Paused then
                    entry.FrameIdx = 1
                    applyFrame(1)
                end
            end,
            SetColor = function(_, colKey)
                for y = 1, rows do
                    for x = 1, cols do
                        local cell = cells[y][x]
                        if cell then
                            if typeof(colKey) == "Color3" then
                                cell.BackgroundColor3 = colKey
                            else
                                bindTheme(cell, { BackgroundColor3 = colKey or "Text" })
                            end
                        end
                    end
                end
            end,
            Destroy = function()
                container:Destroy()
            end,
        }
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

        if canEditable then
            local W, H = 128, 128
            local FRAME_COUNT = 14
            local BAYER_4X4 = {
                {  0 / 16,  8 / 16,  2 / 16, 10 / 16 },
                { 12 / 16,  4 / 16, 14 / 16,  6 / 16 },
                {  3 / 16, 11 / 16,  1 / 16,  9 / 16 },
                { 15 / 16,  7 / 16, 13 / 16,  5 / 16 },
            }

            local function packRGBA(r, g, b, a)
                return bit32.bor(r, bit32.lshift(g, 8), bit32.lshift(b, 16), bit32.lshift(a, 24))
            end

            -- Hand-crafted stalactite columns (centerX, width, length) & floor rocks
            local stalactites = {
                { x = 24, w = 6, len = 28 },
                { x = 38, w = 4, len = 19 },
                { x = 51, w = 5, len = 24 },
                { x = 64, w = 3, len = 14 },
                { x = 77, w = 5, len = 22 },
                { x = 91, w = 4, len = 18 },
                { x = 104, w = 6, len = 29 },
            }

            -- Precompute cave cavern geometry + inward facing rim-light factor once
            local isRock = table.create(W * H, false)
            local rockEdge = table.create(W * H, 0)
            local glowDist = table.create(W * H, 0)
            local cx, cy = 64, 118

            local function sampleRock(x, y)
                -- Quantize coordinates slightly to 2px rock blocks for crisp pixel-art ledges
                local qx = math.floor(x / 2) * 2
                local qy = math.floor(y / 2) * 2

                -- Elliptical cavern arch opening upward from bottom center
                local nx = (qx - 64) / 56
                local ny = (qy - 114) / 92
                local archDist = nx * nx + ny * ny

                -- Stepped rocky cavern contour
                local jitter = 0.04 * math.sin(qx * 0.25) + 0.03 * math.cos(qy * 0.3)
                if archDist > (0.94 + jitter) then
                    return true
                end

                -- Hanging stalactites from upper cavern vault
                for _, s in ipairs(stalactites) do
                    local dx = math.abs(x - s.x)
                    local topY = 12 + math.floor((x - 64) * (x - 64) * 0.008)
                    if y >= topY and y <= topY + s.len then
                        local t = (y - topY) / s.len
                        local halfW = s.w * (1 - t * 0.85)
                        if dx <= halfW then
                            return true
                        end
                    end
                end

                -- Stepped floor rocks flanking the bottom-center glow pool
                local floorH = 120
                if x < 42 then
                    floorH = 112 + math.floor((x / 42) * 8)
                elseif x > 86 then
                    floorH = 112 + math.floor(((127 - x) / 42) * 8)
                end
                if y >= floorH then
                    return true
                end

                return false
            end

            for y = 0, H - 1 do
                for x = 0, W - 1 do
                    local idx1 = y * W + x + 1
                    isRock[idx1] = sampleRock(x, y)
                    local dx = x - cx
                    local dy = (y - cy) * 0.96
                    glowDist[idx1] = math.sqrt(dx * dx + dy * dy)
                end
            end

            -- Compute crisp inward rim lighting (only pixels near air facing the center glow catch light)
            for y = 1, H - 2 do
                for x = 1, W - 2 do
                    local idx1 = y * W + x + 1
                    if isRock[idx1] then
                        local openNeighbors = 0
                        if not isRock[(y - 1) * W + x + 1] then openNeighbors += 1 end
                        if not isRock[(y + 1) * W + x + 1] then openNeighbors += 1 end
                        if not isRock[y * W + (x - 1) + 1] then openNeighbors += 1 end
                        if not isRock[y * W + (x + 1) + 1] then openNeighbors += 1 end
                        if openNeighbors > 0 then
                            rockEdge[idx1] = 1.0
                        else
                            -- Check 2px deep ledge highlight
                            local nearAir = (y >= 2 and not isRock[(y - 2) * W + x + 1])
                                or (y <= H - 3 and not isRock[(y + 2) * W + x + 1])
                                or (x >= 2 and not isRock[y * W + (x - 2) + 1])
                                or (x <= W - 3 and not isRock[y * W + (x + 2) + 1])
                            rockEdge[idx1] = nearAir and 0.45 or 0.08
                        end
                    end
                end
            end

            -- Bake 14 keyframe EditableImages once: slow expanding & receding radial white light
            local frames = {}
            local frameContents = {}
            local allOk = true

            for f = 1, FRAME_COUNT do
                local okF, imgF = pcall(function()
                    return AssetService:CreateEditableImage({ Size = Vector2.new(W, H) })
                end)
                if not okF or not imgF then
                    allOk = false
                    if okF and imgF then pcall(function() imgF:Destroy() end) end
                    break
                end

                local t = (f - 1) / (FRAME_COUNT - 1) -- 0 = tight low glow, 1 = wide high glow
                local maxR = 24 + t * 98 -- expands outward from 24px to 122px
                local peak = 0.48 + t * 0.52
                local buf = buffer.create(W * H * 4)

                for y = 0, H - 1 do
                    local bayerRow = BAYER_4X4[(y % 4) + 1]
                    for x = 0, W - 1 do
                        local idx1 = y * W + x + 1
                        local bayer = bayerRow[(x % 4) + 1]
                        local d = glowDist[idx1]

                        local falloff = math.clamp(1 - d / maxR, 0, 1)
                        local light = (falloff * falloff) * peak

                        local packed
                        if isRock[idx1] then
                            local rim = rockEdge[idx1]
                            local lit = math.clamp(rim * light * 0.92, 0, 0.92)
                            if lit <= 0.02 then
                                packed = packRGBA(0, 0, 0, 255)
                            else
                                local q = math.clamp(lit + (bayer - 0.5) * 0.14, 0, 1)
                                local band = math.floor(q * 6 + 0.5) / 6
                                local v = math.floor(band * 230)
                                packed = packRGBA(v, v, math.min(255, math.floor(v * 1.02)), 255)
                            end
                        else
                            if light <= 0.015 then
                                packed = packRGBA(0, 0, 0, 255)
                            else
                                local q = math.clamp(light + (bayer - 0.5) * 0.12, 0, 1)
                                local band = math.floor(q * 10 + 0.5) / 10
                                local v = math.floor(band * 255)
                                packed = packRGBA(v, v, math.min(255, math.floor(v * 1.02)), 255)
                            end
                        end

                        buffer.writeu32(buf, (idx1 - 1) * 4, packed)
                    end
                end

                imgF:WritePixelsBuffer(Vector2.zero, Vector2.new(W, H), buf)
                local okC, content = pcall(Content.fromObject, imgF)
                if not okC then
                    allOk = false
                    pcall(function() imgF:Destroy() end)
                    break
                end
                frames[f] = imgF
                frameContents[f] = content
            end

            if allOk and #frames == FRAME_COUNT then
                local caveLabel = create("ImageLabel", {
                    Name = "CaveLayer",
                    BackgroundTransparency = 1,
                    Size = UDim2.fromScale(1, 1),
                    ScaleType = Enum.ScaleType.Stretch,
                    ResampleMode = Enum.ResamplerMode.Pixelated,
                    ImageTransparency = baseAlpha,
                    ImageContent = frameContents[1],
                    ZIndex = zIndex,
                }, bgContainer)

                local moteLayer = create("Frame", {
                    Name = "CaveMotes",
                    BackgroundTransparency = 1,
                    Size = UDim2.fromScale(1, 1),
                    ZIndex = zIndex + 1,
                }, bgContainer)

                local motes = {}
                for i = 1, 8 do
                    local m = create("Frame", {
                        BorderSizePixel = 0,
                        BackgroundColor3 = Color3.fromRGB(242, 245, 255),
                        Size = UDim2.fromOffset(2, 2),
                        ZIndex = zIndex + 1,
                    }, moteLayer)
                    motes[i] = {
                        Frame = m,
                        X = 0.25 + (i / 9) * 0.5,
                        Y = 0.55 + ((i * 3) % 7) * 0.06,
                        Speed = 0.045 + (i % 3) * 0.018,
                        Phase = i * 1.1,
                    }
                end

                local timeAcc = 0
                local moteAccum = 0
                local lastIdx = 1
                local cycleSec = 5.0 -- slow up and down glow wave

                local conn = track(RunService.RenderStepped:Connect(function(dt)
                    if not enabled or not bgContainer.Parent then
                        return
                    end
                    timeAcc += dt
                    moteAccum += dt
                    local wave = 0.5 - 0.5 * math.cos(timeAcc * (2 * math.pi / cycleSec))
                    local idx = math.clamp(math.floor(wave * (FRAME_COUNT - 1) + 0.5) + 1, 1, FRAME_COUNT)
                    if idx ~= lastIdx then
                        lastIdx = idx
                        caveLabel.ImageContent = frameContents[idx]
                    end
                    if moteAccum >= 0.1 then
                        local stepDt = moteAccum
                        moteAccum = 0
                        for _, mt in ipairs(motes) do
                            mt.Y -= mt.Speed * stepDt
                            if mt.Y < 0.2 then
                                mt.Y = 0.96
                                mt.X = 0.3 + ((mt.X * 1.7 + 0.13) % 0.4)
                            end
                            local swayX = mt.X + math.sin(timeAcc * 1.4 + mt.Phase) * 0.025
                            mt.Frame.Position = UDim2.fromScale(swayX, mt.Y)
                            mt.Frame.BackgroundTransparency = math.clamp(baseAlpha + 0.25 + (1 - mt.Y) * 0.45, 0, 1)
                        end
                    end
                end))

                return {
                    Frame = bgContainer,
                    SetEnabled = function(_, state)
                        enabled = state ~= false
                        bgContainer.Visible = enabled
                    end,
                    SetAlpha = function(_, alpha)
                        baseAlpha = math.clamp(tonumber(alpha) or 0.25, 0, 1)
                        caveLabel.ImageTransparency = baseAlpha
                    end,
                    Destroy = function()
                        if conn then
                            conn:Disconnect()
                            conn = nil
                        end
                        for _, imgF in ipairs(frames) do
                            pcall(function() imgF:Destroy() end)
                        end
                        table.clear(frames)
                        table.clear(frameContents)
                        if bgContainer and bgContainer.Parent then
                            bgContainer:Destroy()
                        end
                    end,
                }
            else
                for _, imgF in ipairs(frames) do
                    pcall(function() imgF:Destroy() end)
                end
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
            Name = "GlowFallback",
            BorderSizePixel = 0,
            AnchorPoint = Vector2.new(0.5, 1),
            Position = UDim2.fromScale(0.5, 1),
            Size = UDim2.fromScale(0.5, 0.3),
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
            local wave = 0.5 - 0.5 * math.cos(timeAcc * (2 * math.pi / 5.0))
            fallbackGlow.Size = UDim2.fromScale(0.35 + wave * 0.65, 0.22 + wave * 0.58)
            fallbackGlow.BackgroundTransparency = math.clamp(baseAlpha + (1 - baseAlpha) * (0.85 - wave * 0.45), 0, 1)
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
    Internal.renderAnimatedPixelIcon = renderAnimatedPixelIcon
    Internal.createPixelBox = createPixelBox
    Internal.createPixelGradient = createPixelGradient
    Internal.createAnimatedPixelBg = createAnimatedPixelBg

    return Ryn.Icons
end
