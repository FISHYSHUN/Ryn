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

    -- Animated 128x128 EditableImage pixel-art forest scene (~15 FPS) with pixel-grid fallback
    local function createAnimatedPixelBg(parent, cols, rows, zIndex)
        zIndex = zIndex or 10

        local AssetService = nil
        if Services.getService then
            pcall(function()
                AssetService = Services.getService("AssetService")
            end)
        end

        local okImg, editableImg = false, nil
        if AssetService and typeof(AssetService.CreateEditableImage) == "function" then
            okImg, editableImg = pcall(function()
                return AssetService:CreateEditableImage({ Size = Vector2.new(128, 128) })
            end)
        end

        local hasBuffer = typeof(buffer) == "table"
            and typeof(buffer.create) == "function"
            and typeof(buffer.writeu32) == "function"
            and typeof(bit32) == "table"

        if okImg and editableImg and hasBuffer then
            local W, H = 128, 128
            local buf = buffer.create(W * H * 4)

            local imgLabel = create("ImageLabel", {
                Name = "AnimatedPixelBg",
                BackgroundTransparency = 1,
                Size = UDim2.fromScale(1, 1),
                ScaleType = Enum.ScaleType.Stretch,
                ResampleMode = Enum.ResamplerMode.Pixelated,
                ImageTransparency = 0.25,
                ZIndex = zIndex,
            }, parent)

            local okContent = pcall(function()
                imgLabel.ImageContent = Content.fromObject(editableImg)
            end)
            if not okContent then
                pcall(function()
                    imgLabel:Destroy()
                end)
                pcall(function()
                    editableImg:Destroy()
                end)
                editableImg = nil
            end

            if editableImg then
                local BAYER_4X4 = {
                    {  0 / 16,  8 / 16,  2 / 16, 10 / 16 },
                    { 12 / 16,  4 / 16, 14 / 16,  6 / 16 },
                    {  3 / 16, 11 / 16,  1 / 16,  9 / 16 },
                    { 15 / 16,  7 / 16, 13 / 16,  5 / 16 },
                }

                local function packRGBA(r, g, b, a)
                    return bit32.bor(r, bit32.lshift(g, 8), bit32.lshift(b, 16), bit32.lshift(a, 24))
                end

                local function colorToRGB(col)
                    return math.clamp(math.floor(col.R * 255 + 0.5), 0, 255),
                        math.clamp(math.floor(col.G * 255 + 0.5), 0, 255),
                        math.clamp(math.floor(col.B * 255 + 0.5), 0, 255)
                end

                -- Deterministic twinkling stars in upper sky
                local stars = {}
                for i = 1, 28 do
                    local sx = (i * 37 + 11) % W
                    local sy = 3 + ((i * 23 + 5) % 52)
                    table.insert(stars, { x = sx, y = sy, phase = i * 0.9, speed = 1.6 + (i % 4) * 0.5 })
                end

                -- ~14 glowing drifting emerald/gold fireflies
                local fireflies = {}
                for i = 1, 14 do
                    table.insert(fireflies, {
                        x = ((i * 29 + 7) % (W - 8)) + 4,
                        y = 58 + ((i * 19 + 3) % 52),
                        vx = ((i % 2 == 0) and 1 or -1) * (2.5 + (i % 3) * 1.1),
                        vy = ((i % 3 == 0) and -1 or 1) * (1.2 + (i % 2) * 0.8),
                        phase = i * 0.75,
                        isGold = (i % 3 == 0),
                    })
                end

                -- Pine tree silhouettes (back & front layers)
                local backTrees = {}
                for x = 0, W - 1, 14 do
                    table.insert(backTrees, { cx = x + 5, h = 42 + ((x * 13) % 24), w = 9 + ((x * 7) % 4) })
                end
                local frontTrees = {}
                for x = 4, W - 1, 19 do
                    table.insert(frontTrees, { cx = x + 4, h = 54 + ((x * 17) % 26), w = 11 + ((x * 5) % 5) })
                end

                local function inPineTree(px, py, cx, baseH, halfW, sway)
                    local topY = 114 - baseH
                    if py < topY or py > 114 then
                        return false
                    end
                    local relY = py - topY
                    -- Tiered pine boughs (3 overlapping cones)
                    local tier = math.floor(relY / math.max(1, baseH / 3))
                    local tierLocal = relY - tier * (baseH / 3)
                    local swayOffset = sway * (1 - relY / baseH)
                    local maxHalf = (tier * 2.2 + tierLocal * 0.42) * (halfW / 12)
                    return math.abs(px - (cx + swayOffset)) <= maxHalf
                end

                local enabled = true
                local accum = 0
                local timeAcc = 0

                local function renderScene(t)
                    local theme = Ryn.Themes[Ryn.ActiveTheme] or {}
                    local skyTop = theme.OuterBorder or Color3.fromRGB(6, 11, 8)
                    local skyMid = theme.WindowBg or Color3.fromRGB(12, 22, 16)
                    local skyHoriz = theme.TabActive or Color3.fromRGB(24, 44, 31)
                    local accentDark = theme.AccentDark or Color3.fromRGB(44, 128, 72)
                    local accent = theme.Accent or Color3.fromRGB(92, 224, 138)
                    local accentAlt = theme.AccentAlt or Color3.fromRGB(144, 238, 112)
                    local goldCol = theme.Warning or Color3.fromRGB(245, 198, 86)
                    local starCol = theme.Text or Color3.fromRGB(232, 248, 236)

                    local backTreeCol = skyMid:Lerp(skyTop, 0.35)
                    local frontTreeCol = skyTop:Lerp(skyMid, 0.18)
                    local mistCol = skyHoriz:Lerp(accentDark, 0.32)
                    local floorDark = skyTop:Lerp(skyMid, 0.45)
                    local floorMoss = skyHoriz:Lerp(accentDark, 0.42)

                    local skyR0, skyG0, skyB0 = colorToRGB(skyTop)
                    local skyR1, skyG1, skyB1 = colorToRGB(skyMid)
                    local skyR2, skyG2, skyB2 = colorToRGB(skyHoriz)
                    local mistR, mistG, mistB = colorToRGB(mistCol)
                    local btR, btG, btB = colorToRGB(backTreeCol)
                    local ftR, ftG, ftB = colorToRGB(frontTreeCol)
                    local flDR, flDG, flDB = colorToRGB(floorDark)
                    local flMR, flMG, flMB = colorToRGB(floorMoss)

                    local backTreePacked = packRGBA(btR, btG, btB, 255)
                    local frontTreePacked = packRGBA(ftR, ftG, ftB, 255)

                    for y = 0, H - 1 do
                        local yNorm = y / (H - 1)
                        local bayerRow = BAYER_4X4[(y % 4) + 1]
                        for x = 0, W - 1 do
                            local bayer = bayerRow[(x % 4) + 1]
                            local idx = (y * W + x) * 4
                            local packed

                            if y >= 114 then
                                -- Mossy forest floor with grass dither
                                local grassWave = ((x * 7 + y * 3) % 5 == 0) or (y == 114 and (x % 3 == 0))
                                local d = (y - 114) / 14
                                local q = math.clamp(d + (bayer - 0.5) * 0.35, 0, 1)
                                if grassWave and q < 0.6 then
                                    packed = packRGBA(flMR, flMG, flMB, 255)
                                else
                                    local r = math.floor(flMR + (flDR - flMR) * q)
                                    local g = math.floor(flMG + (flDG - flMG) * q)
                                    local b = math.floor(flMB + (flDB - flMB) * q)
                                    packed = packRGBA(r, g, b, 255)
                                end
                            else
                                -- 4x4 Bayer dithered twilight sky (6 quantized bands)
                                local skyDither = math.clamp(yNorm * 1.1 + (bayer - 0.5) * 0.18, 0, 1)
                                local band = math.floor(skyDither * 5 + 0.5) / 5
                                local r, g, b
                                if band <= 0.5 then
                                    local u = band * 2
                                    r = math.floor(skyR0 + (skyR1 - skyR0) * u)
                                    g = math.floor(skyG0 + (skyG1 - skyG0) * u)
                                    b = math.floor(skyB0 + (skyB1 - skyB0) * u)
                                else
                                    local u = (band - 0.5) * 2
                                    r = math.floor(skyR1 + (skyR2 - skyR1) * u)
                                    g = math.floor(skyG1 + (skyG2 - skyG1) * u)
                                    b = math.floor(skyB1 + (skyB2 - skyB1) * u)
                                end

                                -- Drifting pixel mist bands (y = 66..102)
                                if y >= 66 and y <= 104 then
                                    local mistWave = 0.5 + 0.5 * math.sin(x * 0.07 - t * 0.9 + y * 0.12)
                                    local mistMask = 1 - math.abs(y - 85) / 20
                                    if mistWave * mistMask + (bayer - 0.5) * 0.3 > 0.55 then
                                        r = math.floor(r * 0.6 + mistR * 0.4)
                                        g = math.floor(g * 0.6 + mistG * 0.4)
                                        b = math.floor(b * 0.6 + mistB * 0.4)
                                    end
                                end

                                packed = packRGBA(r, g, b, 255)

                                -- Back pine tree layer
                                local hitBack = false
                                for i, tree in ipairs(backTrees) do
                                    local sway = math.sin(t * 0.8 + i * 0.7) * 0.9
                                    if inPineTree(x, y, tree.cx, tree.h, tree.w, sway) then
                                        packed = backTreePacked
                                        hitBack = true
                                        break
                                    end
                                end

                                -- Foreground pine tree layer
                                if not hitBack or y > 68 then
                                    for i, tree in ipairs(frontTrees) do
                                        local sway = math.sin(t * 1.3 + i * 1.1) * 1.3
                                        if inPineTree(x, y, tree.cx, tree.h, tree.w, sway) then
                                            packed = frontTreePacked
                                            break
                                        end
                                    end
                                end
                            end

                            buffer.writeu32(buf, idx, packed)
                        end
                    end

                    -- Twinkling pixel stars
                    local stR, stG, stB = colorToRGB(starCol)
                    for _, s in ipairs(stars) do
                        local pulse = 0.5 + 0.5 * math.sin(t * s.speed + s.phase)
                        if pulse > 0.35 then
                            local idx = (s.y * W + s.x) * 4
                            local existing = buffer.readu32(buf, idx)
                            if existing ~= backTreePacked and existing ~= frontTreePacked then
                                local mix = pulse
                                local r = math.floor(skyR1 + (stR - skyR1) * mix)
                                local g = math.floor(skyG1 + (stG - skyG1) * mix)
                                local b = math.floor(skyB1 + (stB - skyB1) * mix)
                                buffer.writeu32(buf, idx, packRGBA(r, g, b, 255))
                            end
                        end
                    end

                    -- Glowing drifting fireflies
                    local acR, acG, acB = colorToRGB(accent)
                    local alR, alG, alB = colorToRGB(accentAlt)
                    local gdR, gdG, gdB = colorToRGB(goldCol)
                    for _, f in ipairs(fireflies) do
                        local fx = math.floor((f.x + f.vx * t) % W)
                        local fy = math.floor(f.y + math.sin(t * 1.4 + f.phase) * 4)
                        local glow = 0.45 + 0.55 * (0.5 + 0.5 * math.sin(t * 3.1 + f.phase))
                        local cr, cg, cb = acR, acG, acB
                        if f.isGold then
                            cr, cg, cb = gdR, gdG, gdB
                        elseif glow > 0.75 then
                            cr, cg, cb = alR, alG, alB
                        end
                        if fx >= 1 and fx < W - 1 and fy >= 1 and fy < H - 1 then
                            local coreR = math.min(255, math.floor(cr * glow + 40))
                            local coreG = math.min(255, math.floor(cg * glow + 40))
                            local coreB = math.min(255, math.floor(cb * glow + 40))
                            buffer.writeu32(buf, (fy * W + fx) * 4, packRGBA(coreR, coreG, coreB, 255))
                            local haloPacked = packRGBA(math.floor(cr * 0.45), math.floor(cg * 0.45), math.floor(cb * 0.45), 255)
                            buffer.writeu32(buf, (fy * W + (fx - 1)) * 4, haloPacked)
                            buffer.writeu32(buf, (fy * W + (fx + 1)) * 4, haloPacked)
                            buffer.writeu32(buf, ((fy - 1) * W + fx) * 4, haloPacked)
                            buffer.writeu32(buf, ((fy + 1) * W + fx) * 4, haloPacked)
                        end
                    end

                    editableImg:WritePixelsBuffer(Vector2.zero, Vector2.new(W, H), buf)
                end

                renderScene(0)

                local conn = track(RunService.RenderStepped:Connect(function(dt)
                    if not enabled or not imgLabel.Parent then
                        return
                    end
                    accum += dt
                    if accum >= 0.065 then
                        timeAcc += accum
                        accum = 0
                        renderScene(timeAcc)
                    end
                end))

                return {
                    Frame = imgLabel,
                    SetEnabled = function(_, state)
                        enabled = state ~= false
                        imgLabel.Visible = enabled
                    end,
                    SetAlpha = function(_, alpha)
                        imgLabel.ImageTransparency = math.clamp(tonumber(alpha) or 0.25, 0, 1)
                    end,
                    Destroy = function()
                        if conn then
                            conn:Disconnect()
                            conn = nil
                        end
                        if editableImg then
                            pcall(function()
                                editableImg:Destroy()
                            end)
                            editableImg = nil
                        end
                        if imgLabel and imgLabel.Parent then
                            imgLabel:Destroy()
                        end
                    end,
                }
            end
        end

        -- Fallback pixel-grid renderer if EditableImage is unavailable
        cols = cols or 22
        rows = rows or 16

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
