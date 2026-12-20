--[[
    Ryn UI Library — Example Script for Potassium
    Demonstrates browser-style pixel-art tabs, sections, and all modernized controls.
]]

-- Load Ryn via Loader.lua (GitHub HttpGet — primary Potassium usage)
local Ryn = loadstring(game:HttpGet(
    "https://raw.githubusercontent.com/YOUR_GITHUB_USER/Ryn/main/Loader.lua"
))()

-- Alternative: Load from local Potassium workspace
-- local Ryn = loadstring(readfile("Loader.lua"))()

local Watermark = Ryn:CreateWatermark({
    Title = "RYN // POTASSIUM",
    Visible = true,
})

local Window = Ryn:CreateWindow({
    Title = "RYN",
    Subtitle = "pixel-browser ui v" .. Ryn.Version,
    Icon = "Terminal",
    Size = UDim2.fromOffset(660, 460),
    ToggleKey = Enum.KeyCode.RightShift,
    UrlPrefix = "ryn://",
})

-- ============================================================================
-- TAB 1: HOME (Browser Tab)
-- ============================================================================
local HomeTab = Window:AddTab({ Name = "Home", Icon = "Home" })

local InfoSec = HomeTab:AddSection({ Name = "Session Status", Side = "Left" })
InfoSec:AddLabel("Runtime: Potassium Client")
InfoSec:AddLabel("UI Style: 8x8 Procedural Pixel Art")
InfoSec:AddDivider()
InfoSec:AddButton({
    Name = "Send Test Notification",
    Callback = function()
        Ryn:Notify({
            Title = "Ryn Ready",
            Content = "Pixel browser interface active.",
            Type = "Success",
            Duration = 3,
        })
    end,
})

local HudSec = HomeTab:AddSection({ Name = "HUD & Controls", Side = "Right" })
HudSec:AddToggle({
    Name = "Show Watermark",
    Flag = "ShowWatermark",
    Default = true,
    Callback = function(state)
        Watermark:SetVisible(state)
    end,
})
HudSec:AddInput({
    Name = "Profile Tag",
    Flag = "ProfileTag",
    Placeholder = "Enter tag...",
    Default = "default",
    Callback = function(val)
        Ryn:Notify({ Title = "Tag Updated", Content = val, Type = "Info", Duration = 2 })
    end,
})

-- ============================================================================
-- TAB 2: COMBAT
-- ============================================================================
local CombatTab = Window:AddTab({ Name = "Combat", Icon = "Combat" })

local AimSec = CombatTab:AddSection({ Name = "Targeting", Side = "Left" })
AimSec:AddToggle({
    Name = "Enable Assist",
    Flag = "AimEnabled",
    Default = false,
})
AimSec:AddKeybind({
    Name = "Assist Key",
    Flag = "AimKey",
    Default = Enum.KeyCode.E,
    Callback = function()
        -- Triggered when key is pressed
    end,
})
AimSec:AddSlider({
    Name = "FOV Radius",
    Flag = "AimFOV",
    Min = 10,
    Max = 360,
    Increment = 5,
    Suffix = "px",
    Default = 90,
})
AimSec:AddDropdown({
    Name = "Target Part",
    Flag = "AimPart",
    Values = { "Head", "HumanoidRootPart", "Torso" },
    Default = "Head",
})

local FilterSec = CombatTab:AddSection({ Name = "Filters", Side = "Right" })
FilterSec:AddDropdown({
    Name = "Ignore Checks",
    Flag = "AimChecks",
    Multi = true,
    Values = { "Team Check", "Wall Check", "ForceField", "Dead" },
    Default = { "Team Check", "Dead" },
})

-- ============================================================================
-- TAB 3: VISUALS
-- ============================================================================
local VisualsTab = Window:AddTab({ Name = "Visuals", Icon = "Visuals" })

local EspSec = VisualsTab:AddSection({ Name = "ESP Overlay", Side = "Left" })
EspSec:AddToggle({ Name = "Box ESP", Flag = "EspBox", Default = false })
EspSec:AddToggle({ Name = "Name Tags", Flag = "EspName", Default = false })
EspSec:AddColorPicker({
    Name = "Box Color",
    Flag = "EspColor",
    Default = Color3.fromRGB(88, 214, 255),
})

local WorldSec = VisualsTab:AddSection({ Name = "World", Side = "Right" })
WorldSec:AddSlider({
    Name = "Field of View",
    Flag = "CameraFOV",
    Min = 60,
    Max = 120,
    Increment = 1,
    Default = 70,
    Callback = function(val)
        local cam = workspace.CurrentCamera
        if cam then
            cam.FieldOfView = val
        end
    end,
})

-- ============================================================================
-- TAB 4: SETTINGS & CONFIGS
-- ============================================================================
local SettingsTab = Window:AddTab({ Name = "Settings", Icon = "Settings" })

local ThemeSec = SettingsTab:AddSection({ Name = "Pixel Theme", Side = "Left" })
ThemeSec:AddDropdown({
    Name = "Active Theme",
    Flag = "Theme",
    Values = { "RynDark", "GameBoy", "Cyberpunk", "Crimson" },
    Default = "RynDark",
    Callback = function(themeName)
        Ryn:SetTheme(themeName)
    end,
})
ThemeSec:AddButton({
    Name = "Unload Ryn UI",
    Callback = function()
        Watermark:Destroy()
        Ryn:Unload()
    end,
})

local ConfigSec = SettingsTab:AddSection({ Name = "Config Manager", Side = "Right" })
ConfigSec:AddInput({
    Name = "Config Name",
    Flag = "ConfigName",
    Default = "default",
    Placeholder = "config name...",
})
ConfigSec:AddButton({
    Name = "Save Config",
    Callback = function()
        Ryn:SaveConfig("RynConfigs", Ryn.Flags.ConfigName or "default")
    end,
})
ConfigSec:AddButton({
    Name = "Load Config",
    Callback = function()
        Ryn:LoadConfig("RynConfigs", Ryn.Flags.ConfigName or "default")
    end,
})

Ryn:Notify({
    Title = "Ryn Loaded",
    Content = "Press RightShift to toggle the menu.",
    Type = "Info",
    Duration = 4,
})
