--[[
    Ryn UI Library - Pixel Art Themes
    Defines built-in color palettes and Ryn:SetTheme(themeName).
]]

return function(Ryn)
    Ryn.ActiveTheme = "RynCave"
    Ryn.Themes = {
        RynCave = {
            OuterBorder  = Color3.fromRGB(0, 0, 0),
            InnerBorder  = Color3.fromRGB(40, 43, 52),
            WindowBg     = Color3.fromRGB(0, 0, 0),
            TopBar       = Color3.fromRGB(6, 7, 10),
            TabBar       = Color3.fromRGB(3, 3, 5),
            TabActive    = Color3.fromRGB(20, 22, 29),
            TabInactive  = Color3.fromRGB(8, 9, 12),
            SectionBg    = Color3.fromRGB(7, 8, 11),
            SectionHead  = Color3.fromRGB(16, 18, 24),
            ControlBg    = Color3.fromRGB(18, 20, 27),
            ControlHover = Color3.fromRGB(28, 31, 42),
            Accent       = Color3.fromRGB(242, 245, 255),
            AccentAlt    = Color3.fromRGB(165, 174, 198),
            AccentDark   = Color3.fromRGB(78, 86, 107),
            GradientEnd  = Color3.fromRGB(35, 39, 52),
            Text         = Color3.fromRGB(245, 247, 255),
            TextMuted    = Color3.fromRGB(142, 149, 168),
            Success      = Color3.fromRGB(120, 235, 165),
            Warning      = Color3.fromRGB(245, 204, 96),
            Danger       = Color3.fromRGB(245, 96, 112),
        },
        RynForest = {
            OuterBorder  = Color3.fromRGB(6, 11, 8),
            InnerBorder  = Color3.fromRGB(42, 74, 52),
            WindowBg     = Color3.fromRGB(12, 22, 16),
            TopBar       = Color3.fromRGB(16, 29, 21),
            TabBar       = Color3.fromRGB(10, 18, 13),
            TabActive    = Color3.fromRGB(24, 44, 31),
            TabInactive  = Color3.fromRGB(14, 25, 18),
            SectionBg    = Color3.fromRGB(16, 29, 21),
            SectionHead  = Color3.fromRGB(22, 40, 28),
            ControlBg    = Color3.fromRGB(22, 39, 27),
            ControlHover = Color3.fromRGB(32, 56, 40),
            Accent       = Color3.fromRGB(92, 224, 138),
            AccentAlt    = Color3.fromRGB(144, 238, 112),
            AccentDark   = Color3.fromRGB(44, 128, 72),
            GradientEnd  = Color3.fromRGB(30, 82, 50),
            Text         = Color3.fromRGB(232, 248, 236),
            TextMuted    = Color3.fromRGB(138, 174, 148),
            Success      = Color3.fromRGB(92, 230, 140),
            Warning      = Color3.fromRGB(245, 198, 86),
            Danger       = Color3.fromRGB(238, 92, 102),
        },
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
            AccentAlt    = Color3.fromRGB(132, 118, 255),
            GradientEnd  = Color3.fromRGB(36, 42, 62),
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
            AccentAlt    = Color3.fromRGB(198, 240, 112),
            GradientEnd  = Color3.fromRGB(48, 86, 44),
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
            AccentAlt    = Color3.fromRGB(88, 224, 255),
            GradientEnd  = Color3.fromRGB(52, 24, 78),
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
            AccentAlt    = Color3.fromRGB(255, 146, 84),
            GradientEnd  = Color3.fromRGB(54, 26, 32),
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
        if self._ThemeCallbacks then
            for obj, fn in pairs(self._ThemeCallbacks) do
                if not obj or not obj.Parent then
                    self._ThemeCallbacks[obj] = nil
                else
                    pcall(fn, theme)
                end
            end
        end
        return true
    end

    function Ryn:RegisterTheme(name, palette)
        if type(name) ~= "string" or name == "" or type(palette) ~= "table" then
            return false
        end

        local base = self.Themes.RynDark or {}
        local resolved = {}
        for k, defaultColor in pairs(base) do
            local val = palette[k]
            if typeof(val) == "Color3" then
                resolved[k] = val
            elseif type(val) == "string" then
                local ok, col = pcall(Color3.fromHex, val)
                resolved[k] = (ok and col) or defaultColor
            else
                resolved[k] = defaultColor
            end
        end

        for k, val in pairs(palette) do
            if resolved[k] == nil then
                if typeof(val) == "Color3" then
                    resolved[k] = val
                elseif type(val) == "string" then
                    local ok, col = pcall(Color3.fromHex, val)
                    if ok and col then
                        resolved[k] = col
                    end
                end
            end
        end

        self.Themes[name] = resolved
        return true
    end

    function Ryn:ExportTheme(name)
        name = name or self.ActiveTheme
        local theme = self.Themes[name]
        if not theme then
            return nil
        end

        local hexPalette = {}
        for k, col in pairs(theme) do
            if typeof(col) == "Color3" then
                hexPalette[k] = "#" .. col:ToHex():upper()
            end
        end

        local HttpService = self._Services and self._Services.HttpService
        if HttpService then
            local ok, encoded = pcall(HttpService.JSONEncode, HttpService, hexPalette)
            if ok then
                return encoded
            end
        end
        return hexPalette
    end

    return Ryn.Themes
end
