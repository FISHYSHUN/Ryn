--[[
    Ryn UI Library - Pixel Art OLED Cave Palette
    Single unified OLED black & white-light palette (themes removed).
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
    }

    function Ryn:SetTheme()
        return true
    end

    function Ryn:RegisterTheme()
        return false
    end

    function Ryn:ExportTheme()
        local theme = self.Themes.RynCave
        local hexPalette = {}
        for k, col in pairs(theme) do
            if typeof(col) == "Color3" then
                hexPalette[k] = "#" .. col:ToHex():upper()
            end
        end
        return hexPalette
    end

    return Ryn.Themes
end
