--[[
    Ryn UI Library - Procedural Pixel Art Bitmap Engine (8x8 Sprites)
    Defines 8x8 pixel icons, typography constants, renderPixelIcon(), and
    createPixelBox() for 0px-radius double-bevel pixel frames.
]]

return function(Ryn)
    local Internal = Ryn._Internal
    local create = Internal.create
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

    Internal.PIXEL_FONT = PIXEL_FONT
    Internal.MONO_FONT = MONO_FONT
    Internal.renderPixelIcon = renderPixelIcon
    Internal.createPixelBox = createPixelBox

    return Ryn.Icons
end
