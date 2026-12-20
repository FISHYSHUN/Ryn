--[[
    Ryn UI Library — Full Feature Showcase for Potassium
    Demonstrates browser-style pixel-art tabs, sub-tabs, badges, bookmarks,
    KeybindList HUD, Dialog modals, inline Toggle attachments, ProgressBar,
    Status LED, LogBox, custom Theme registration, and Config management.
]]

local PreloadedRyn = ...

-- Load Ryn via Loader.lua (GitHub HttpGet — primary Potassium usage)
local Ryn = PreloadedRyn or loadstring(game:HttpGet(
    "https://raw.githubusercontent.com/FISHYSHUN/Ryn/main/Loader.lua"
))()

-- Alternative: Load from local Potassium workspace
-- local Ryn = loadstring(readfile("Loader.lua"))({ PreferLocal = true })

-- Register a custom pixel theme before building the UI
Ryn:RegisterTheme("Midnight", {
    Background = Color3.fromRGB(12, 14, 22),
    Surface = Color3.fromRGB(18, 21, 33),
    SurfaceElevated = Color3.fromRGB(26, 30, 46),
    Border = Color3.fromRGB(48, 56, 84),
    BorderInner = Color3.fromRGB(32, 37, 56),
    Accent = Color3.fromRGB(114, 156, 255),
    AccentDark = Color3.fromRGB(64, 96, 184),
    Text = Color3.fromRGB(235, 240, 255),
    TextMuted = Color3.fromRGB(142, 152, 184),
    Success = Color3.fromRGB(92, 224, 148),
    Warning = Color3.fromRGB(255, 200, 88),
    Danger = Color3.fromRGB(255, 96, 112),
})

local Watermark = Ryn:CreateWatermark({
    Title = "RYN // POTASSIUM",
    Visible = true,
})

local KeybindList = Ryn:CreateKeybindList({
    Title = "KEYBINDS",
    Visible = true,
})

local Window = Ryn:CreateWindow({
    Title = "RYN",
    Subtitle = "pixel-browser ui v" .. Ryn.Version,
    Icon = "Terminal",
    Size = UDim2.fromOffset(680, 480),
    ToggleKey = Enum.KeyCode.RightShift,
    UrlPrefix = "ryn://",
})
Window:Center()

-- Quick-action bookmarks in the navigation strip
Window:AddBookmark({
    Name = "Center",
    Icon = "Crosshair",
    Tooltip = "Center window on screen",
    Callback = function()
        Window:Center()
        Ryn:Notify({ Title = "Window", Content = "Centered on screen.", Type = "Info", Duration = 2 })
    end,
})

Window:AddBookmark({
    Name = "About",
    Icon = "Star",
    Tooltip = "Open info modal",
    Callback = function()
        Ryn:Dialog({
            Title = "Ryn UI v" .. Ryn.Version,
            Icon = "Terminal",
            Content = "Pixel-art browser UI built for Potassium. Press Escape or click Close to dismiss.",
            Buttons = {
                {
                    Text = "Notify",
                    Style = "Primary",
                    Callback = function()
                        Ryn:Notify({ Title = "Ryn", Content = "Dialog action triggered!", Type = "Success", Duration = 2 })
                    end,
                },
                { Text = "Close", Style = "Default" },
            },
        })
    end,
})

-- ============================================================================
-- TAB 1: HOME (Browser Tab + Badge + Status + ProgressBar)
-- ============================================================================
local HomeTab = Window:AddTab({ Name = "Home", Icon = "Home" })
HomeTab:SetBadge("NEW", "Accent")

local InfoSec = HomeTab:AddSection({ Name = "Session Status", Side = "Left" })
InfoSec:AddLabel("Runtime: Potassium Client")
InfoSec:AddLabel("UI Style: 8x8 Procedural Pixel Art")

local ConnectionStatus = InfoSec:AddStatus({
    Name = "Module Sync",
    Status = "Connected",
    Type = "Success",
})

local LoadBar = InfoSec:AddProgressBar({
    Name = "Cache Warmup",
    Value = 100,
    Max = 100,
    Suffix = "%",
})

InfoSec:AddDivider()
InfoSec:AddButton({
    Name = "Simulate Sync",
    Tooltip = "Animates progress bar and updates status LED",
    Callback = function()
        ConnectionStatus:SetStatus("Syncing...", "Warning")
        LoadBar:Set(45, 100, "45%")
        task.delay(0.4, function()
            LoadBar:Set(100, 100, "100%")
            ConnectionStatus:SetStatus("Connected", "Success")
            Ryn:Notify({
                Title = "Sync Complete",
                Content = "All modules verified.",
                Type = "Success",
                Duration = 3,
            })
        end)
    end,
})

local HudSec = HomeTab:AddSection({ Name = "HUD & Controls", Side = "Right" })
HudSec:AddToggle({
    Name = "Show Watermark",
    Flag = "ShowWatermark",
    Default = true,
    Tooltip = "Toggles the top-left FPS/Ping HUD bar",
    Callback = function(state)
        Watermark:SetVisible(state)
    end,
})
HudSec:AddToggle({
    Name = "Show Keybind List",
    Flag = "ShowKeybindList",
    Default = true,
    Tooltip = "Toggles the draggable active keybind overlay",
    Callback = function(state)
        KeybindList:SetVisible(state)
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
-- TAB 2: COMBAT (SubTabs + Inline Toggle Keybind)
-- ============================================================================
local CombatTab = Window:AddTab({ Name = "Combat", Icon = "Combat" })

local AimSub = CombatTab:AddSubTab({ Name = "Targeting", Icon = "Crosshair" })
local AimSec = AimSub:AddSection({ Name = "Aim Assist", Side = "Left" })

local AimToggle = AimSec:AddToggle({
    Name = "Enable Assist",
    Flag = "AimEnabled",
    Default = false,
    Tooltip = "Right-click the inline keybind badge to cycle Toggle / Hold / Always",
})
AimToggle:AddKeybind({
    Flag = "AimKey",
    Default = Enum.KeyCode.E,
    Mode = "Toggle",
})

AimSec:AddSlider({
    Name = "FOV Radius",
    Flag = "AimFOV",
    Min = 10,
    Max = 360,
    Increment = 5,
    Suffix = "px",
    Default = 90,
    Tooltip = "Use +/- buttons or click the value to type an exact number",
})

local PartSec = AimSub:AddSection({ Name = "Hitbox", Side = "Right" })
PartSec:AddDropdown({
    Name = "Target Part",
    Flag = "AimPart",
    Values = { "Head", "HumanoidRootPart", "Torso" },
    Default = "Head",
})

local FilterSub = CombatTab:AddSubTab({ Name = "Filters", Icon = "Shield" })
local FilterSec = FilterSub:AddSection({ Name = "Checks", Side = "Left" })
FilterSec:AddDropdown({
    Name = "Ignore Checks",
    Flag = "AimChecks",
    Multi = true,
    Values = { "Team Check", "Wall Check", "ForceField", "Dead" },
    Default = { "Team Check", "Dead" },
})

-- ============================================================================
-- TAB 3: VISUALS (Inline Toggle ColorPicker + LogBox)
-- ============================================================================
local VisualsTab = Window:AddTab({ Name = "Visuals", Icon = "Visuals" })

local EspSec = VisualsTab:AddSection({ Name = "ESP Overlay", Side = "Left" })
local BoxEspToggle = EspSec:AddToggle({
    Name = "Box ESP",
    Flag = "EspBox",
    Default = false,
})
BoxEspToggle:AddColorPicker({
    Flag = "EspColor",
    Default = Color3.fromRGB(88, 214, 255),
})
EspSec:AddToggle({ Name = "Name Tags", Flag = "EspName", Default = false })

local WorldSec = VisualsTab:AddSection({ Name = "World & Logs", Side = "Right" })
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

local EventLog = WorldSec:AddLogBox({
    Name = "Activity Log",
    Height = 110,
})
EventLog:Log("Ryn initialized successfully", "Success")
EventLog:Log("Loaded custom theme: Midnight", "Info")

WorldSec:AddButton({
    Name = "Clear Log",
    Callback = function()
        EventLog:Clear()
        EventLog:Log("Log cleared", "Warning")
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
    Values = { "RynDark", "GameBoy", "Cyberpunk", "Crimson", "Midnight" },
    Default = "RynDark",
    Callback = function(themeName)
        Ryn:SetTheme(themeName)
    end,
})
ThemeSec:AddButton({
    Name = "Unload Ryn UI",
    Callback = function()
        Ryn:Dialog({
            Title = "Unload Ryn?",
            Icon = "Trash",
            Content = "This will destroy all Ryn windows, HUDs, and active listeners.",
            Buttons = {
                {
                    Text = "Unload",
                    Style = "Danger",
                    Callback = function()
                        KeybindList:Destroy()
                        Watermark:Destroy()
                        Ryn:Unload()
                    end,
                },
                { Text = "Cancel", Style = "Default" },
            },
        })
    end,
})

local ConfigSec = SettingsTab:AddSection({ Name = "Config Manager", Side = "Right" })
ConfigSec:AddInput({
    Name = "Config Name",
    Flag = "ConfigName",
    Default = "default",
    Placeholder = "config name...",
})

local ConfigListDropdown = ConfigSec:AddDropdown({
    Name = "Saved Configs",
    Flag = "SelectedConfig",
    Values = Ryn:ListConfigs("RynConfigs"),
    Default = "default",
})

ConfigSec:AddButton({
    Name = "Save Config",
    Callback = function()
        local name = Ryn.Flags.ConfigName or "default"
        Ryn:SaveConfig("RynConfigs", name)
        ConfigListDropdown:Refresh(Ryn:ListConfigs("RynConfigs"))
        EventLog:Log("Saved config: " .. name, "Success")
    end,
})
ConfigSec:AddButton({
    Name = "Load Selected",
    Callback = function()
        local name = Ryn.Flags.SelectedConfig or Ryn.Flags.ConfigName or "default"
        Ryn:LoadConfig("RynConfigs", name)
        EventLog:Log("Loaded config: " .. name, "Info")
    end,
})
ConfigSec:AddButton({
    Name = "Delete Selected",
    Callback = function()
        local name = Ryn.Flags.SelectedConfig or Ryn.Flags.ConfigName or "default"
        if Ryn:DeleteConfig("RynConfigs", name) then
            ConfigListDropdown:Refresh(Ryn:ListConfigs("RynConfigs"))
            EventLog:Log("Deleted config: " .. name, "Warning")
        end
    end,
})

Ryn:Notify({
    Title = "Ryn Loaded",
    Content = "Press RightShift to toggle the menu.",
    Type = "Info",
    Duration = 4,
})
