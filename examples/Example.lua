--[[
    Ryn UI Library — Organized Full Showcase for Potassium
    Demonstrates the modular Ryn UI + 5 Feature Modules:
      - Home: Session status, HUD toggles (Watermark + KeybindList), Event LogBox, Quick Bookmarks
      - Combat -> SubTabs: Aiming (Camera/Mouse/Silent/Flick/Bezier) & Weapon Raycast (Origin/Endpoint/Cone/Ricochet)
      - Visuals -> SubTabs: Player ESP (Box/Name/Health/Tracers/LookRay/Skeleton/Chams/OOF) & World (Fullbright/Ambience/FOV)
      - Movement: WalkSpeed, JumpPower, InfJump, Fly, Noclip, BHop, ClickTP, SpinBot, AntiVoid, Desync Ghost
      - Utility: TriggerBot, Hitbox Expander, RapidFire, Spectate, Teleport, Anti-AFK, ServerHop/Rejoin, FPS Boost
      - Settings: Themes + Custom Theme Register, Config Save/Load/List/Delete/AutoLoad, Dialog confirm Unload
]]

local PreloadedRyn = ...

local Ryn = PreloadedRyn
if not Ryn then
    local cfg = (type(getgenv) == "function" and getgenv().RynConfig) or nil
    local branch = (type(cfg) == "table" and cfg.Branch) or "main"
    if string.lower(tostring(branch)) == "latest" then
        local okApi, apiBody = pcall(function()
            return game:HttpGet("https://api.github.com/repos/FISHYSHUN/Ryn/commits/main?t=" .. tostring(os.time()))
        end)
        local sha = okApi and type(apiBody) == "string" and apiBody:match('"sha"%s*:%s*"([0-9a-f]+)"')
        branch = sha or "main"
        cfg = { Branch = branch, UseCache = false }
    end
    local ok, res = pcall(function()
        return loadstring(game:HttpGet(
            "https://raw.githubusercontent.com/FISHYSHUN/Ryn/" .. branch .. "/Loader.lua"
        ))(cfg)
    end)
    if not ok or not res then
        warn("[Ryn] Failed to load Ryn: " .. tostring(res))
        return
    end
    Ryn = res
end

local Watermark = Ryn:CreateWatermark({
    Title = "RYN // POTASSIUM",
    Visible = true,
})

local KeybindList = Ryn:CreateKeybindList({
    Title = "KEYBINDS",
    Visible = true,
})

local TargetCard = Ryn:CreateTargetCard({
    Visible = false,
})

local Window = Ryn:CreateWindow({
    Title = "RYN",
    Subtitle = "pixel-browser ui v" .. Ryn.Version,
    Icon = "Terminal",
    Size = UDim2.fromOffset(860, 580),
    ToggleKey = Enum.KeyCode.Delete,
    UrlPrefix = "ryn://",
})
Window:Center()

-- ============================================================================
-- TAB 1: HOME
-- ============================================================================
local HomeTab = Window:AddTab({ Name = "Home", Icon = "Home", Closable = false })
HomeTab:SetBadge("NEW", "Accent")

local HomeLeft = HomeTab:AddSection({ Name = "Session Status", Side = "Left" })
HomeLeft:AddLabel("Runtime: Potassium Client")
local CoreStatus = HomeLeft:AddStatus({
    Name = "Core Modules",
    Status = "Ready",
    Type = "Success",
})
local WarmupBar = HomeLeft:AddProgressBar({
    Name = "Feature Readiness",
    Value = 100,
    Max = 100,
    Suffix = "%",
})
HomeLeft:AddDivider()
HomeLeft:AddToggle({
    Name = "Show Watermark",
    Flag = "ShowWatermark",
    Default = true,
    Callback = function(v)
        Watermark:SetVisible(v)
    end,
})
HomeLeft:AddToggle({
    Name = "Show Keybind List",
    Flag = "ShowKeybindList",
    Default = true,
    Callback = function(v)
        KeybindList:SetVisible(v)
    end,
})
HomeLeft:AddToggle({
    Name = "Aim Target Card",
    Flag = "ShowTargetCard",
    Default = false,
    Callback = function(v)
        TargetCard:SetVisible(v)
    end,
})

local HomeRight = HomeTab:AddSection({ Name = "Bookmarked & Most Used", Side = "Right" })
HomeRight:AddBookmarkList({
    Height = 230,
    MaxRecent = 6,
})

-- ============================================================================
-- TAB 2: COMBAT (SubTabs: Aiming & Weapon Raycast)
-- ============================================================================
local CombatTab = Window:AddTab({ Name = "Combat", Icon = "Combat" })

local AimSub = CombatTab:AddSubTab({ Name = "Aiming", Icon = "Crosshair" })
local AimMain = AimSub:AddSection({ Name = "Aimbot", Side = "Left" })

local AimToggle = AimMain:AddToggle({
    Name = "Enable Aiming",
    Flag = "AimEnabled",
    Default = false,
    Tooltip = "Right-click keybind badge to cycle Toggle / Hold / Always",
    Callback = function(v)
        Ryn.Aiming.Config.Enabled = v
        if v then
            Ryn.Aiming:Start()
        else
            Ryn.Aiming:Stop()
        end
    end,
})
AimToggle:AddKeybind({
    Flag = "AimKey",
    Default = Enum.KeyCode.None,
    Mode = "Hold",
})

AimMain:AddDropdown({
    Name = "Aiming Style",
    Flag = "AimStyle",
    Values = { "Camera", "Mouse" },
    Default = "Camera",
    Callback = function(v)
        Ryn.Aiming.Config.Style = v
    end,
})
AimMain:AddDropdown({
    Name = "Target Part",
    Flag = "AimPart",
    Values = { "Head", "UpperTorso", "HumanoidRootPart", "Nearest" },
    Default = "Head",
    Callback = function(v)
        Ryn.Aiming.Config.TargetPart = v
    end,
})
AimMain:AddDropdown({
    Name = "Priority",
    Flag = "AimPriority",
    Values = { "Crosshair", "Distance", "Health" },
    Default = "Crosshair",
    Callback = function(v)
        Ryn.Aiming.Config.Priority = v
    end,
})

local AimTuning = AimSub:AddSection({ Name = "FOV, Prediction & Filters", Side = "Right" })
AimTuning:AddToggle({
    Name = "Show FOV Circle",
    Flag = "AimShowFOV",
    Default = true,
    Callback = function(v)
        Ryn.Aiming.Config.ShowFOV = v
    end,
}):AddColorPicker({
    Flag = "AimFOVColor",
    Default = Color3.fromRGB(130, 175, 255),
    Callback = function(c)
        Ryn.Aiming.Config.FOVColor = c
    end,
})
AimTuning:AddSlider({
    Name = "FOV Radius",
    Flag = "AimFOV",
    Min = 20,
    Max = 450,
    Increment = 5,
    Suffix = "px",
    Default = 140,
    Callback = function(v)
        Ryn.Aiming.Config.FOV = v
    end,
})
AimTuning:AddSlider({
    Name = "Smoothness",
    Flag = "AimSmooth",
    Min = 0.05,
    Max = 1,
    Increment = 0.05,
    Default = 0.25,
    Callback = function(v)
        Ryn.Aiming.Config.Smoothness = v
    end,
})
AimTuning:AddSlider({
    Name = "Prediction",
    Flag = "AimPrediction",
    Min = 0,
    Max = 0.5,
    Increment = 0.01,
    Suffix = "s",
    Default = 0.13,
    Callback = function(v)
        Ryn.Aiming.Config.Prediction = v
    end,
})
AimTuning:AddToggle({
    Name = "Show Snapline",
    Flag = "AimShowSnapline",
    Default = false,
    Callback = function(v)
        Ryn.Aiming.Config.ShowSnapline = v
    end,
})
AimTuning:AddToggle({
    Name = "Auto Ballistics",
    Flag = "AimAutoBallistics",
    Default = true,
    Callback = function(v)
        Ryn.Aiming.Config.AutoBallistics = v
    end,
})
AimTuning:AddToggle({
    Name = "Anti-AntiAim (Resolver)",
    Flag = "AimResolver",
    Default = false,
    Callback = function(v)
        Ryn.Aiming.Config.ResolverEnabled = v
    end,
})
AimTuning:AddDropdown({
    Name = "Resolver Mode",
    Flag = "AimResolverMode",
    Values = { "Delta", "Velocity", "ZeroYaw" },
    Default = "Delta",
    Callback = function(v)
        Ryn.Aiming.Config.ResolverMode = v
    end,
})
AimTuning:AddToggle({
    Name = "Triggerbot",
    Flag = "AimTriggerbot",
    Default = false,
    Callback = function(v)
        Ryn.Aiming.Config.TriggerbotEnabled = v
    end,
})
AimTuning:AddToggle({
    Name = "Team Check",
    Flag = "AimTeamCheck",
    Default = true,
    Callback = function(v)
        Ryn.Aiming.Config.TeamCheck = v
    end,
})
AimTuning:AddToggle({
    Name = "Wall Check",
    Flag = "AimWallCheck",
    Default = true,
    Callback = function(v)
        Ryn.Aiming.Config.WallCheck = v
    end,
})
AimTuning:AddToggle({
    Name = "Sticky Target",
    Flag = "AimSticky",
    Default = false,
    Callback = function(v)
        Ryn.Aiming.Config.StickyTarget = v
    end,
})

local RaySub = CombatTab:AddSubTab({ Name = "Weapon Raycast", Icon = "Bolt" })
local RayMain = RaySub:AddSection({ Name = "Trajectory Raycast", Side = "Left" })
local RayStatus = RayMain:AddStatus({
    Name = "Raycast Visualizer",
    Status = "Idle",
    Type = "Info",
})
RayMain:AddToggle({
    Name = "Enable Weapon Visuals",
    Flag = "WepVisEnabled",
    Default = false,
    Callback = function(v)
        Ryn.WeaponVisuals.Config.Enabled = v
        if v then
            Ryn.WeaponVisuals:Start()
            RayStatus:SetStatus("Active", "Success")
        else
            Ryn.WeaponVisuals:Stop()
            RayStatus:SetStatus("Idle", "Info")
        end
    end,
})
RayMain:AddDropdown({
    Name = "Direction Mode",
    Flag = "WepDirMode",
    Values = { "Camera", "Muzzle" },
    Default = "Camera",
    Callback = function(v)
        Ryn.WeaponVisuals.Config.DirectionMode = v
    end,
})
RayMain:AddToggle({
    Name = "Clean Hairline Mode",
    Flag = "WepCleanMode",
    Default = true,
    Callback = function(v)
        Ryn.WeaponVisuals.Config.CleanMode = v
    end,
})
RayMain:AddSlider({
    Name = "Max Ray Distance",
    Flag = "WepMaxDist",
    Min = 50,
    Max = 1500,
    Increment = 25,
    Suffix = "st",
    Default = 500,
    Callback = function(v)
        Ryn.WeaponVisuals.Config.MaxDistance = v
    end,
})

local RayOverlays = RaySub:AddSection({ Name = "Markers, Cone & Ricochet", Side = "Right" })
RayOverlays:AddToggle({
    Name = "Highlight Raycast Target",
    Flag = "WepHighlightTarget",
    Default = true,
    Callback = function(v)
        Ryn.WeaponVisuals.Config.HighlightTarget = v
    end,
})
RayOverlays:AddToggle({
    Name = "Origin & Endpoint Markers",
    Flag = "WepMarkers",
    Default = true,
    Callback = function(v)
        Ryn.WeaponVisuals.Config.ShowOrigin = v
        Ryn.WeaponVisuals.Config.ShowEndpoint = v
        Ryn.WeaponVisuals.Config.ShowNormal = v
        Ryn.WeaponVisuals.Config.ShowDistance = v
    end,
})
RayOverlays:AddToggle({
    Name = "Spread Cone Ring",
    Flag = "WepSpreadCone",
    Default = false,
    Callback = function(v)
        Ryn.WeaponVisuals.Config.ShowSpreadCone = v
    end,
})
RayOverlays:AddSlider({
    Name = "Spread Angle",
    Flag = "WepSpreadAngle",
    Min = 1,
    Max = 20,
    Increment = 0.5,
    Suffix = "deg",
    Default = 3,
    Callback = function(v)
        Ryn.WeaponVisuals.Config.SpreadAngle = v
    end,
})
RayOverlays:AddToggle({
    Name = "Ricochet Reflection",
    Flag = "WepRicochet",
    Default = false,
    Callback = function(v)
        Ryn.WeaponVisuals.Config.ShowRicochet = v
    end,
})

-- ============================================================================
-- TAB 3: VISUALS (SubTabs: Player ESP & World)
-- ============================================================================
local VisualsTab = Window:AddTab({ Name = "Visuals", Icon = "Visuals" })

local EspSub = VisualsTab:AddSubTab({ Name = "Player ESP", Icon = "Visuals" })
local EspLeft = EspSub:AddSection({ Name = "2D / 3D Overlays", Side = "Left" })
EspLeft:AddToggle({
    Name = "2D Box ESP",
    Flag = "EspBox",
    Default = false,
    Callback = function(v) Ryn.Visuals:Set("BoxEnabled", v) end,
}):AddColorPicker({
    Flag = "EspBoxColor",
    Default = Color3.fromRGB(116, 179, 255),
    Callback = function(c) Ryn.Visuals:Set("BoxColor", c) end,
})
EspLeft:AddDropdown({
    Name = "Box Style",
    Flag = "EspBoxStyle",
    Values = { "Corner", "Full" },
    Default = "Corner",
    Callback = function(v) Ryn.Visuals:Set("BoxStyle", v) end,
})
EspLeft:AddToggle({
    Name = "Name Tags",
    Flag = "EspName",
    Default = false,
    Callback = function(v) Ryn.Visuals:Set("NameEnabled", v) end,
})
EspLeft:AddToggle({
    Name = "Distance Tags",
    Flag = "EspDistance",
    Default = false,
    Callback = function(v) Ryn.Visuals:Set("DistanceEnabled", v) end,
})
EspLeft:AddToggle({
    Name = "Weapon Tags",
    Flag = "EspWeapon",
    Default = false,
    Callback = function(v) Ryn.Visuals:Set("WeaponEnabled", v) end,
})
EspLeft:AddToggle({
    Name = "Damage Indicator (MC)",
    Flag = "EspDamageIndicator",
    Default = false,
    Callback = function(v) Ryn.Visuals:Set("DamageIndicatorEnabled", v) end,
})
EspLeft:AddToggle({
    Name = "Visible Check Tint",
    Flag = "EspVisibleCheck",
    Default = false,
    Callback = function(v) Ryn.Visuals:Set("VisibleCheck", v) end,
})
EspLeft:AddToggle({
    Name = "Health Bars",
    Flag = "EspHealth",
    Default = false,
    Callback = function(v) Ryn.Visuals:Set("HealthBarEnabled", v) end,
})
EspLeft:AddToggle({
    Name = "Team Check",
    Flag = "EspTeamCheck",
    Default = false,
    Callback = function(v) Ryn.Visuals:Set("TeamCheck", v) end,
})
EspLeft:AddToggle({
    Name = "Speed Tag",
    Flag = "EspSpeedTag",
    Default = false,
    Callback = function(v) Ryn.Visuals:Set("SpeedTagEnabled", v) end,
})
EspLeft:AddToggle({
    Name = "Head Dot",
    Flag = "EspHeadDot",
    Default = false,
    Callback = function(v) Ryn.Visuals:Set("HeadDotEnabled", v) end,
})

local EspRight = EspSub:AddSection({ Name = "Lines, Chams & Arrows", Side = "Right" })
EspRight:AddToggle({
    Name = "Tracers",
    Flag = "EspTracers",
    Default = false,
    Callback = function(v) Ryn.Visuals:Set("TracerEnabled", v) end,
})
EspRight:AddDropdown({
    Name = "Tracer Origin",
    Flag = "EspTracerOrigin",
    Values = { "Bottom", "Center", "Mouse" },
    Default = "Bottom",
    Callback = function(v) Ryn.Visuals:Set("TracerOrigin", v) end,
})
EspRight:AddToggle({
    Name = "Look-Direction Ray",
    Flag = "EspLookRay",
    Default = false,
    Callback = function(v) Ryn.Visuals:Set("LookRayEnabled", v) end,
})
EspRight:AddToggle({
    Name = "Skeleton / Bone ESP",
    Flag = "EspSkeleton",
    Default = false,
    Callback = function(v) Ryn.Visuals:Set("SkeletonEnabled", v) end,
})
EspRight:AddToggle({
    Name = "Chams (Highlight)",
    Flag = "EspChams",
    Default = false,
    Callback = function(v) Ryn.Visuals:Set("ChamsEnabled", v) end,
}):AddColorPicker({
    Flag = "EspChamsColor",
    Default = Color3.fromRGB(116, 179, 255),
    Callback = function(c) Ryn.Visuals:Set("ChamsFillColor", c) end,
})
EspRight:AddDropdown({
    Name = "Chams Depth Mode",
    Flag = "EspChamsDepth",
    Values = { "AlwaysOnTop", "Occluded" },
    Default = "AlwaysOnTop",
    Callback = function(v) Ryn.Visuals:Set("ChamsDepthMode", v) end,
})
EspRight:AddToggle({
    Name = "Out-of-FOV Arrows",
    Flag = "EspOOF",
    Default = false,
    Callback = function(v) Ryn.Visuals:Set("OOFArrowsEnabled", v) end,
})
EspRight:AddToggle({
    Name = "Radar Minimap",
    Flag = "EspRadar",
    Default = false,
    Callback = function(v) Ryn.Visuals:Set("RadarEnabled", v) end,
})
EspRight:AddSlider({
    Name = "Radar Range",
    Flag = "EspRadarRange",
    Min = 50,
    Max = 500,
    Increment = 10,
    Suffix = "st",
    Default = 150,
    Callback = function(v) Ryn.Visuals:Set("RadarRange", v) end,
})
EspRight:AddToggle({
    Name = "Footstep Tracker",
    Flag = "EspFootstep",
    Default = false,
    Callback = function(v) Ryn.Visuals:Set("FootstepEnabled", v) end,
})
EspRight:AddToggle({
    Name = "Footstep Enemies",
    Flag = "EspFootstepEnemies",
    Default = false,
    Callback = function(v) Ryn.Visuals:Set("FootstepEnemies", v) end,
})
EspRight:AddToggle({
    Name = "Dropped Item / Tool ESP",
    Flag = "EspItemDrop",
    Default = false,
    Callback = function(v) Ryn.Visuals:Set("ItemESPEnabled", v) end,
})
EspRight:AddToggle({
    Name = "Backtrack Ghost",
    Flag = "EspBacktrack",
    Default = false,
    Callback = function(v) Ryn.Visuals:Set("BacktrackEnabled", v) end,
})
EspRight:AddSlider({
    Name = "Backtrack Window",
    Flag = "EspBacktrackMs",
    Min = 50,
    Max = 450,
    Increment = 25,
    Suffix = "ms",
    Default = 250,
    Callback = function(v) Ryn.Visuals:Set("BacktrackMs", v) end,
})

local WorldSub = VisualsTab:AddSubTab({ Name = "World", Icon = "Palette" })
local WorldLeft = WorldSub:AddSection({ Name = "Lighting & Ambience", Side = "Left" })
WorldLeft:AddToggle({
    Name = "Fullbright",
    Flag = "WorldFullbright",
    Default = false,
    Callback = function(v) Ryn.Visuals:Set("FullbrightEnabled", v) end,
})
WorldLeft:AddToggle({
    Name = "World Ambience",
    Flag = "WorldAmbience",
    Default = false,
    Callback = function(v) Ryn.Visuals:Set("AmbienceEnabled", v) end,
})
WorldLeft:AddToggle({
    Name = "No Fog",
    Flag = "WorldNoFog",
    Default = false,
    Callback = function(v) Ryn.Visuals:Set("NoFog", v) end,
})
WorldLeft:AddSlider({
    Name = "Clock Time",
    Flag = "WorldClock",
    Min = 0,
    Max = 24,
    Increment = 0.5,
    Suffix = "h",
    Default = 14,
    Callback = function(v) Ryn.Visuals:Set("ClockTime", v) end,
})

local WorldRight = WorldSub:AddSection({ Name = "Camera", Side = "Right" })
WorldRight:AddToggle({
    Name = "Override Camera FOV",
    Flag = "WorldFOVEnabled",
    Default = false,
    Callback = function(v) Ryn.Visuals:Set("FOVEnabled", v) end,
})
WorldRight:AddSlider({
    Name = "Camera FOV",
    Flag = "CameraFOV",
    Min = 50,
    Max = 120,
    Increment = 1,
    Default = 70,
    Callback = function(v) Ryn.Visuals:Set("CameraFOV", v) end,
})
WorldRight:AddToggle({
    Name = "Crosshair Overlay",
    Flag = "WorldCrosshair",
    Default = false,
    Callback = function(v) Ryn.Visuals:Set("CrosshairEnabled", v) end,
})
WorldRight:AddToggle({
    Name = "No-Clip Camera",
    Flag = "WorldCamNoClip",
    Default = false,
    Callback = function(v) Ryn.Visuals:Set("CameraNoClipEnabled", v) end,
})
WorldRight:AddToggle({
    Name = "Unlock Max Zoom",
    Flag = "WorldUnlockZoom",
    Default = false,
    Callback = function(v) Ryn.Visuals:Set("UnlockZoomEnabled", v) end,
})
WorldRight:AddToggle({
    Name = "Local Light Aura",
    Flag = "WorldLocalLight",
    Default = false,
    Callback = function(v) Ryn.Visuals:Set("LocalLightEnabled", v) end,
})
WorldRight:AddToggle({
    Name = "Fog Override",
    Flag = "WorldFogOverride",
    Default = false,
    Callback = function(v) Ryn.Visuals:Set("FogOverrideEnabled", v) end,
})
WorldRight:AddSlider({
    Name = "Fog End Distance",
    Flag = "WorldFogEnd",
    Min = 20,
    Max = 1000,
    Increment = 10,
    Default = 250,
    Callback = function(v) Ryn.Visuals:Set("FogEnd", v) end,
})

-- ============================================================================
-- TAB 4: MOVEMENT
-- ============================================================================
local MovementTab = Window:AddTab({ Name = "Movement", Icon = "Player" })

local MoveLeft = MovementTab:AddSection({ Name = "Locomotion", Side = "Left" })
MoveLeft:AddToggle({
    Name = "WalkSpeed Override",
    Flag = "MoveWalkEnabled",
    Default = false,
    Callback = function(v) Ryn.Movement:Set("WalkSpeedEnabled", v) end,
})
MoveLeft:AddSlider({
    Name = "WalkSpeed",
    Flag = "MoveWalkSpeed",
    Min = 16,
    Max = 150,
    Increment = 1,
    Default = 32,
    Callback = function(v) Ryn.Movement:Set("WalkSpeed", v) end,
})
MoveLeft:AddToggle({
    Name = "JumpPower Override",
    Flag = "MoveJumpEnabled",
    Default = false,
    Callback = function(v) Ryn.Movement:Set("JumpPowerEnabled", v) end,
})
MoveLeft:AddSlider({
    Name = "JumpPower",
    Flag = "MoveJumpPower",
    Min = 50,
    Max = 250,
    Increment = 5,
    Default = 75,
    Callback = function(v) Ryn.Movement:Set("JumpPower", v) end,
})
MoveLeft:AddToggle({
    Name = "CFrame Speed Strafe",
    Flag = "MoveCFrameSpeedEnabled",
    Default = false,
    Callback = function(v) Ryn.Movement:Set("CFrameSpeedEnabled", v) end,
})
MoveLeft:AddSlider({
    Name = "CFrame Speed",
    Flag = "MoveCFrameSpeed",
    Min = 16,
    Max = 120,
    Increment = 1,
    Default = 35,
    Callback = function(v) Ryn.Movement:Set("CFrameSpeed", v) end,
})
MoveLeft:AddToggle({
    Name = "Dash / Slide Boost (Q)",
    Flag = "MoveDashEnabled",
    Default = false,
    Callback = function(v) Ryn.Movement:Set("DashEnabled", v) end,
})
MoveLeft:AddSlider({
    Name = "Dash Power",
    Flag = "MoveDashPower",
    Min = 30,
    Max = 160,
    Increment = 5,
    Default = 85,
    Callback = function(v) Ryn.Movement:Set("DashPower", v) end,
})
MoveLeft:AddToggle({
    Name = "Infinite Jump",
    Flag = "MoveInfJump",
    Default = false,
    Callback = function(v) Ryn.Movement:Set("InfiniteJumpEnabled", v) end,
})
MoveLeft:AddToggle({
    Name = "BunnyHop",
    Flag = "MoveBHop",
    Default = false,
    Callback = function(v) Ryn.Movement:Set("BunnyHopEnabled", v) end,
})

local MoveRight = MovementTab:AddSection({ Name = "Physics & Exploits", Side = "Right" })
MoveRight:AddToggle({
    Name = "Camera Fly",
    Flag = "MoveFly",
    Default = false,
    Callback = function(v) Ryn.Movement:Set("FlyEnabled", v) end,
}):AddKeybind({
    Flag = "MoveFlyKey",
    Default = Enum.KeyCode.None,
    Mode = "Toggle",
})
MoveRight:AddSlider({
    Name = "Fly Speed",
    Flag = "MoveFlySpeed",
    Min = 10,
    Max = 250,
    Increment = 5,
    Default = 60,
    Callback = function(v) Ryn.Movement:Set("FlySpeed", v) end,
})
MoveRight:AddToggle({
    Name = "Noclip",
    Flag = "MoveNoclip",
    Default = false,
    Callback = function(v) Ryn.Movement:Set("NoclipEnabled", v) end,
})
MoveRight:AddToggle({
    Name = "Click-to-Teleport (Ctrl+Click)",
    Flag = "MoveClickTP",
    Default = false,
    Callback = function(v) Ryn.Movement:Set("ClickTPEnabled", v) end,
})
MoveRight:AddToggle({
    Name = "SpinBot / Anti-Aim",
    Flag = "MoveSpinBot",
    Default = false,
    Callback = function(v) Ryn.Movement:Set("SpinBotEnabled", v) end,
})
MoveRight:AddToggle({
    Name = "Anti-Void Recovery",
    Flag = "MoveAntiVoid",
    Default = false,
    Callback = function(v) Ryn.Movement:Set("AntiVoidEnabled", v) end,
})
MoveRight:AddToggle({
    Name = "Desync Ghost Marker",
    Flag = "MoveGhost",
    Default = false,
    Callback = function(v) Ryn.Movement:Set("GhostMarkerEnabled", v) end,
})
MoveRight:AddToggle({
    Name = "Low-Gravity",
    Flag = "MoveGravityEnabled",
    Default = false,
    Callback = function(v) Ryn.Movement:Set("GravityEnabled", v) end,
})
MoveRight:AddSlider({
    Name = "Gravity Value",
    Flag = "MoveCustomGravity",
    Min = 10,
    Max = 196,
    Increment = 2,
    Default = 50,
    Callback = function(v) Ryn.Movement:Set("CustomGravity", v) end,
})
MoveRight:AddToggle({
    Name = "Spider / Wall-Climb",
    Flag = "MoveSpider",
    Default = false,
    Callback = function(v) Ryn.Movement:Set("SpiderEnabled", v) end,
})
MoveRight:AddToggle({
    Name = "Air Swim",
    Flag = "MoveAirSwim",
    Default = false,
    Callback = function(v) Ryn.Movement:Set("AirSwimEnabled", v) end,
})
MoveRight:AddButton({
    Name = "Save Waypoint",
    Callback = function()
        Ryn.Movement:SaveWaypoint("Default")
        Ryn:Notify({ Title = "Waypoint", Content = "Saved Default waypoint.", Type = "Success", Duration = 2 })
    end,
})
MoveRight:AddButton({
    Name = "Teleport Waypoint",
    Callback = function()
        Ryn.Movement:TeleportWaypoint("Default")
    end,
})
MoveRight:AddButton({
    Name = "Spawn Sky Platform",
    Callback = function()
        Ryn.Movement:SpawnPlatform()
    end,
})
MoveRight:AddButton({
    Name = "Remove Sky Platform",
    Callback = function()
        Ryn.Movement:RemovePlatform()
    end,
})
MoveRight:AddSlider({
    Name = "Bhop Max Speed",
    Flag = "MoveBhopMaxSpeed",
    Min = 30,
    Max = 160,
    Increment = 2,
    Default = 95,
    Callback = function(v) Ryn.Movement:Set("BunnyHopMaxSpeed", v) end,
})
MoveRight:AddSlider({
    Name = "Bhop Strafe Gain",
    Flag = "MoveBhopStrafeGain",
    Min = 0.5,
    Max = 5,
    Increment = 0.1,
    Default = 1.8,
    Callback = function(v) Ryn.Movement:Set("BunnyHopStrafeGain", v) end,
})
MoveRight:AddToggle({
    Name = "Anti-Knockback",
    Flag = "MoveAntiKnockback",
    Default = false,
    Callback = function(v) Ryn.Movement:Set("AntiKnockbackEnabled", v) end,
})
MoveRight:AddToggle({
    Name = "No Fall Damage",
    Flag = "MoveNoFall",
    Default = false,
    Callback = function(v) Ryn.Movement:Set("NoFallDamageEnabled", v) end,
})
MoveRight:AddToggle({
    Name = "Edge Jump",
    Flag = "MoveEdgeJump",
    Default = false,
    Callback = function(v) Ryn.Movement:Set("EdgeJumpEnabled", v) end,
})
MoveRight:AddToggle({
    Name = "Blink / Fake Lag",
    Flag = "MoveBlink",
    Default = false,
    Callback = function(v) Ryn.Movement:Set("BlinkEnabled", v) end,
})
MoveRight:AddToggle({
    Name = "FreeCam",
    Flag = "MoveFreeCam",
    Default = false,
    Callback = function(v) Ryn.Movement:Set("FreeCamEnabled", v) end,
})
MoveRight:AddSlider({
    Name = "FreeCam Speed",
    Flag = "MoveFreeCamSpeed",
    Min = 15,
    Max = 200,
    Increment = 5,
    Default = 60,
    Callback = function(v) Ryn.Movement:Set("FreeCamSpeed", v) end,
})
MoveRight:AddDivider()
MoveRight:AddToggle({
    Name = "Vehicle Speed",
    Flag = "MoveVehicleSpeed",
    Default = false,
    Callback = function(v) Ryn.Movement:Set("VehicleSpeedEnabled", v) end,
})
MoveRight:AddSlider({
    Name = "Vehicle Speed Value",
    Flag = "MoveVehicleSpeedVal",
    Min = 30,
    Max = 250,
    Increment = 5,
    Default = 80,
    Callback = function(v) Ryn.Movement:Set("VehicleSpeed", v) end,
})
MoveRight:AddToggle({
    Name = "Vehicle Fly",
    Flag = "MoveVehicleFly",
    Default = false,
    Callback = function(v) Ryn.Movement:Set("VehicleFlyEnabled", v) end,
})
MoveRight:AddDivider()
MoveRight:AddButton({
    Name = "Record Macro",
    Callback = function()
        Ryn.Movement:StartMacroRecord()
        Ryn:Notify({ Title = "Macro", Content = "Recording movement...", Type = "Info", Duration = 2 })
    end,
})
MoveRight:AddButton({
    Name = "Stop Recording",
    Callback = function()
        Ryn.Movement:StopMacroRecord()
        Ryn:Notify({ Title = "Macro", Content = "Recorded " .. tostring(Ryn.Movement:GetMacroCount()) .. " frames.", Type = "Success", Duration = 2 })
    end,
})
MoveRight:AddButton({
    Name = "Play Macro (Loop)",
    Callback = function()
        if not Ryn.Movement:PlayMacro(true) then
            Ryn:Notify({ Title = "Macro", Content = "Record a macro first.", Type = "Warning", Duration = 2 })
        end
    end,
})
MoveRight:AddButton({
    Name = "Stop / Clear Macro",
    Callback = function()
        Ryn.Movement:StopMacro()
        Ryn.Movement:ClearMacro()
    end,
})
MoveRight:AddDivider()
MoveRight:AddToggle({
    Name = "Click-to-Walk (LMB)",
    Flag = "MoveClickWalk",
    Default = false,
    Callback = function(v) Ryn.Movement:Set("ClickWalkEnabled", v) end,
})
MoveRight:AddToggle({
    Name = "Click-to-Add Waypoints",
    Flag = "MovePathClickAdd",
    Default = false,
    Callback = function(v) Ryn.Movement:Set("PathClickAddEnabled", v) end,
})
MoveRight:AddDropdown({
    Name = "Path Mode",
    Flag = "MovePathMode",
    Values = { "Walk", "Pathfind", "Glide" },
    Default = "Walk",
    Callback = function(v) Ryn.Movement:Set("PathMode", v) end,
})
MoveRight:AddDropdown({
    Name = "Waypoint Action",
    Flag = "MovePathAction",
    Values = { "None", "Jump", "Wait 1s", "UseTool", "InteractPrompt" },
    Default = "None",
    Callback = function(v) Ryn.Movement:Set("PathPointAction", v) end,
})
MoveRight:AddDropdown({
    Name = "Auto-Trigger When",
    Flag = "MovePathTrigger",
    Values = { "Manual", "OnRespawn", "OnHealthBelow", "OnInterval" },
    Default = "Manual",
    Callback = function(v) Ryn.Movement:Set("PathTriggerMode", v) end,
})
MoveRight:AddToggle({
    Name = "Loop Waypoint Path",
    Flag = "MovePathLoop",
    Default = true,
    Callback = function(v) Ryn.Movement:Set("PathLoop", v) end,
})
MoveRight:AddButton({
    Name = "Play Waypoint Path",
    Callback = function()
        if not Ryn.Movement:PlayPath() then
            Ryn:Notify({ Title = "Path Macro", Content = "Click-to-Add waypoints first.", Type = "Warning", Duration = 2 })
        end
    end,
})
MoveRight:AddButton({
    Name = "Stop / Clear Path",
    Callback = function()
        Ryn.Movement:StopPath()
        Ryn.Movement:ClearPath()
    end,
})

-- ============================================================================
-- TAB 5: UTILITY
-- ============================================================================
local UtilityTab = Window:AddTab({ Name = "Utility", Icon = "Bolt" })

local UtilLeft = UtilityTab:AddSection({ Name = "Combat & Target Helpers", Side = "Left" })
UtilLeft:AddToggle({
    Name = "TriggerBot",
    Flag = "UtilTriggerBot",
    Default = false,
    Callback = function(v) Ryn.Utility:Set("TriggerBotEnabled", v) end,
})
UtilLeft:AddSlider({
    Name = "Trigger Delay",
    Flag = "UtilTriggerDelayMs",
    Min = 0,
    Max = 250,
    Increment = 5,
    Suffix = "ms",
    Default = 50,
    Callback = function(v) Ryn.Utility:Set("ReactionDelayMs", v) end,
})
UtilLeft:AddToggle({
    Name = "Trigger Hold Mode",
    Flag = "UtilTriggerHold",
    Default = false,
    Callback = function(v) Ryn.Utility:Set("HoldMode", v) end,
})
UtilLeft:AddToggle({
    Name = "Hitbox Expander",
    Flag = "UtilHitbox",
    Default = false,
    Callback = function(v) Ryn.Utility:Set("HitboxEnabled", v) end,
})
UtilLeft:AddDropdown({
    Name = "Hitbox Part",
    Flag = "UtilHitboxPart",
    Values = { "HumanoidRootPart", "Head", "HeadHB", "HitboxHead", "HitboxBody" },
    Default = "HumanoidRootPart",
    Callback = function(v) Ryn.Utility:Set("HitboxPart", v) end,
})
UtilLeft:AddSlider({
    Name = "Hitbox Size",
    Flag = "UtilHitboxSize",
    Min = 2,
    Max = 25,
    Increment = 1,
    Default = 8,
    Callback = function(v) Ryn.Utility:Set("HitboxSize", v) end,
})
UtilLeft:AddToggle({
    Name = "Rapid-Fire Helper",
    Flag = "UtilRapidFire",
    Default = false,
    Callback = function(v) Ryn.Utility:Set("RapidFireEnabled", v) end,
})
UtilLeft:AddInput({
    Name = "Target Player Name",
    Flag = "UtilTargetName",
    Placeholder = "username...",
    Default = "",
})
UtilLeft:AddButton({
    Name = "Spectate Target",
    Callback = function()
        local name = Ryn.Flags.UtilTargetName
        if not name or name == "" then
            Ryn:Notify({ Title = "Utility", Content = "Enter a target player name first.", Type = "Warning", Duration = 2 })
            return
        end
        Ryn.Utility:Spectate(name)
    end,
})
UtilLeft:AddButton({
    Name = "Stop Spectate",
    Callback = function()
        Ryn.Utility:StopSpectate()
    end,
})

local UtilRight = UtilityTab:AddSection({ Name = "Client & Performance", Side = "Right" })
UtilRight:AddToggle({
    Name = "Anti-AFK",
    Flag = "UtilAntiAFK",
    Default = false,
    Callback = function(v) Ryn.Utility:Set("AntiAFKEnabled", v) end,
})
UtilRight:AddToggle({
    Name = "FPS Booster",
    Flag = "UtilFPSBoost",
    Default = false,
    Callback = function(v) Ryn.Utility:SetFPSBoost(v) end,
})

local UtilMisc = UtilityTab:AddSection({ Name = "Tool & Player Misc", Side = "Right" })
UtilMisc:AddToggle({
    Name = "Tool Reach",
    Flag = "UtilToolReach",
    Default = false,
    Callback = function(v) Ryn.Utility:Set("ToolReach", v) end,
})
UtilMisc:AddSlider({
    Name = "Reach Size",
    Flag = "UtilToolReachSize",
    Min = 2,
    Max = 20,
    Increment = 1,
    Default = 8,
    Callback = function(v) Ryn.Utility:Set("ToolReachSize", v) end,
})
UtilMisc:AddToggle({
    Name = "Auto-Use Tool",
    Flag = "UtilAutoUseTool",
    Default = false,
    Callback = function(v) Ryn.Utility:Set("AutoUseTool", v) end,
})
UtilMisc:AddSlider({
    Name = "Auto-Use Delay",
    Flag = "UtilAutoUseDelay",
    Min = 20,
    Max = 500,
    Increment = 10,
    Suffix = "ms",
    Default = 100,
    Callback = function(v) Ryn.Utility:Set("AutoUseDelayMs", v) end,
})
UtilMisc:AddToggle({
    Name = "Auto-Equip Tool",
    Flag = "UtilAutoEquipTool",
    Default = false,
    Callback = function(v) Ryn.Utility:Set("AutoEquipTool", v) end,
})
UtilMisc:AddToggle({
    Name = "Anti-Sit",
    Flag = "UtilAntiSit",
    Default = false,
    Callback = function(v) Ryn.Utility:Set("AntiSit", v) end,
})
UtilMisc:AddToggle({
    Name = "Walk Fling",
    Flag = "UtilWalkFling",
    Default = false,
    Callback = function(v) Ryn.Utility:Set("WalkFling", v) end,
})
UtilMisc:AddToggle({
    Name = "Follow Selected Player",
    Flag = "UtilFollowPlayer",
    Default = false,
    Callback = function(v)
        Ryn.Utility:Set("FollowTargetName", Ryn.Flags.UtilTargetName or "")
        Ryn.Utility:Set("FollowPlayer", v)
    end,
})
UtilMisc:AddSlider({
    Name = "Follow Distance",
    Flag = "UtilFollowDist",
    Min = 2,
    Max = 20,
    Increment = 1,
    Suffix = "st",
    Default = 5,
    Callback = function(v) Ryn.Utility:Set("FollowDistance", v) end,
})
UtilMisc:AddToggle({
    Name = "Auto Clicker",
    Flag = "UtilAutoClicker",
    Default = false,
    Callback = function(v) Ryn.Utility:Set("AutoClickerEnabled", v) end,
})
UtilMisc:AddSlider({
    Name = "Auto Clicker CPS",
    Flag = "UtilAutoClickerCPS",
    Min = 1,
    Max = 30,
    Increment = 1,
    Default = 10,
    Callback = function(v) Ryn.Utility:Set("AutoClickerCPS", v) end,
})
UtilMisc:AddToggle({
    Name = "Auto Respawn",
    Flag = "UtilAutoRespawn",
    Default = false,
    Callback = function(v) Ryn.Utility:Set("AutoRespawnEnabled", v) end,
})
UtilMisc:AddToggle({
    Name = "Chat Keyword Alert",
    Flag = "UtilChatAlert",
    Default = false,
    Callback = function(v) Ryn.Utility:Set("ChatAlertEnabled", v) end,
})
UtilMisc:AddToggle({
    Name = "Instant Proximity Prompt",
    Flag = "UtilInstantPrompt",
    Default = false,
    Callback = function(v) Ryn.Utility:Set("InstantPromptEnabled", v) end,
})
UtilMisc:AddToggle({
    Name = "Anti-Fling Guard",
    Flag = "UtilAntiFling",
    Default = false,
    Callback = function(v) Ryn.Utility:Set("AntiFlingEnabled", v) end,
})
UtilMisc:AddToggle({
    Name = "Remote Spy",
    Flag = "UtilRemoteSpy",
    Default = false,
    Callback = function(v) Ryn.Utility:Set("RemoteSpyEnabled", v) end,
})
UtilMisc:AddButton({
    Name = "Show Latest Remote Call",
    Callback = function()
        local logs = Ryn.Utility:GetRemoteLogs()
        local last = logs[#logs]
        Ryn:Notify({
            Title = "Remote Spy (" .. tostring(#logs) .. ")",
            Content = last or "No remotes captured yet.",
            Type = last and "Info" or "Warning",
            Duration = 3,
        })
    end,
})
UtilMisc:AddButton({
    Name = "Teleport to Selected Player",
    Callback = function()
        local target = Ryn.Flags.UtilTargetName or ""
        if target == "" then
            Ryn:Notify({ Title = "Utility", Content = "Enter a target player name first.", Type = "Warning", Duration = 2 })
            return
        end
        if not Ryn.Utility:TeleportToPlayer(target) then
            Ryn:Notify({ Title = "Utility", Content = "Target player not found.", Type = "Warning", Duration = 2 })
        end
    end,
})

if Ryn.Arsenal then
    -- ============================================================================
    -- TAB 6: ARSENAL (Game-Specific Mods — loaded only in Arsenal)
    -- ============================================================================
    local ArsenalTab = Window:AddTab({ Name = "Arsenal", Icon = "Crosshair" })
    ArsenalTab:SetBadge("GAME", "Accent")

    local ArsenalBullet = ArsenalTab:AddSection({ Name = "Bullet Mods", Side = "Left" })
    ArsenalBullet:AddToggle({
        Name = "No Spread",
        Flag = "ArsenalNoSpread",
        Default = false,
        Callback = function(v)
            Ryn.Arsenal.Config.NoSpread = v
            Ryn.Arsenal:Apply()
        end,
    })
    ArsenalBullet:AddToggle({
        Name = "No Recoil",
        Flag = "ArsenalNoRecoil",
        Default = false,
        Callback = function(v)
            Ryn.Arsenal.Config.NoRecoil = v
            Ryn.Arsenal:Apply()
        end,
    })
    ArsenalBullet:AddToggle({
        Name = "Multi-Bullet",
        Flag = "ArsenalMultiBullet",
        Default = false,
        Callback = function(v)
            Ryn.Arsenal.Config.MultiBullet = v
            Ryn.Arsenal:Apply()
        end,
    })
    ArsenalBullet:AddSlider({
        Name = "Bullets Count",
        Flag = "ArsenalBulletsCount",
        Min = 1,
        Max = 12,
        Increment = 1,
        Default = 3,
        Callback = function(v)
            Ryn.Arsenal.Config.BulletsCount = v
            Ryn.Arsenal:Apply()
        end,
    })
    ArsenalBullet:AddToggle({
        Name = "Max Range",
        Flag = "ArsenalMaxRange",
        Default = false,
        Callback = function(v)
            Ryn.Arsenal.Config.MaxRange = v
            Ryn.Arsenal:Apply()
        end,
    })
    ArsenalBullet:AddToggle({
        Name = "Infinite Ammo",
        Flag = "ArsenalInfAmmo",
        Default = false,
        Callback = function(v)
            Ryn.Arsenal.Config.InfiniteAmmo = v
            Ryn.Arsenal:Apply()
        end,
    })
    ArsenalBullet:AddToggle({
        Name = "Force Headshot (HitPart)",
        Flag = "ArsenalForceHeadshot",
        Default = false,
        Callback = function(v)
            Ryn.Arsenal:Set("ForceHeadshot", v)
        end,
    })
    ArsenalBullet:AddToggle({
        Name = "Fast Projectiles (No Drop)",
        Flag = "ArsenalFastProjectiles",
        Default = false,
        Callback = function(v)
            Ryn.Arsenal:Set("FastProjectiles", v)
        end,
    })

    local ArsenalWeapon = ArsenalTab:AddSection({ Name = "Weapon & View", Side = "Right" })
    ArsenalWeapon:AddToggle({
        Name = "Rapid Fire",
        Flag = "ArsenalRapidFire",
        Default = false,
        Callback = function(v)
            Ryn.Arsenal.Config.RapidFire = v
            Ryn.Arsenal:Apply()
        end,
    })
    ArsenalWeapon:AddSlider({
        Name = "FireRate",
        Flag = "ArsenalFireRate",
        Min = 0.01,
        Max = 0.25,
        Increment = 0.01,
        Suffix = "s",
        Default = 0.02,
        Callback = function(v)
            Ryn.Arsenal.Config.FireRateValue = v
            Ryn.Arsenal:Apply()
        end,
    })
    ArsenalWeapon:AddToggle({
        Name = "Full Auto",
        Flag = "ArsenalFullAuto",
        Default = false,
        Callback = function(v)
            Ryn.Arsenal.Config.FullAuto = v
            Ryn.Arsenal:Apply()
        end,
    })
    ArsenalWeapon:AddToggle({
        Name = "Instant Reload",
        Flag = "ArsenalInstantReload",
        Default = false,
        Callback = function(v)
            Ryn.Arsenal.Config.InstantReload = v
            Ryn.Arsenal:Apply()
        end,
    })
    ArsenalWeapon:AddToggle({
        Name = "Instant Equip",
        Flag = "ArsenalInstantEquip",
        Default = false,
        Callback = function(v)
            Ryn.Arsenal.Config.InstantEquip = v
            Ryn.Arsenal:Apply()
        end,
    })
    ArsenalWeapon:AddToggle({
        Name = "No Slowdown",
        Flag = "ArsenalNoSlowdown",
        Default = false,
        Callback = function(v)
            Ryn.Arsenal.Config.NoSlowdown = v
            Ryn.Arsenal:Apply()
        end,
    })
    ArsenalWeapon:AddToggle({
        Name = "Third Person",
        Flag = "ArsenalThirdPerson",
        Default = false,
        Callback = function(v)
            Ryn.Arsenal.Config.ThirdPerson = v
            Ryn.Arsenal:Apply()
        end,
    })
    ArsenalWeapon:AddButton({
        Name = "Restore Original Weapon Stats",
        Callback = function()
            Ryn.Arsenal:RestoreAll()
            Ryn:Notify({ Title = "Arsenal", Content = "Restored original weapon values.", Type = "Info", Duration = 2 })
        end,
    })

    local ArsenalBullets = ArsenalTab:AddSection({ Name = "Bullet Modifiers", Side = "Left" })
    ArsenalBullets:AddDropdown({
        Name = "Bullet Type",
        Flag = "ArsenalBulletType",
        Values = { "Default", "Rocket", "Plasma", "Bomb", "Bow", "Snowball" },
        Default = "Default",
        Callback = function(v)
            Ryn.Arsenal.Config.BulletType = v
            Ryn.Arsenal:Apply()
        end,
    })
    ArsenalBullets:AddDropdown({
        Name = "Visual Bullet",
        Flag = "ArsenalVisualBullet",
        Values = { "None", "Rocket", "Plasma", "Laser", "Fireball", "Snowball", "Arrow" },
        Default = "None",
        Callback = function(v)
            Ryn.Arsenal.Config.VisualBulletType = v
        end,
    })
    ArsenalBullets:AddSlider({
        Name = "Visual Speed",
        Flag = "ArsenalVisualSpeed",
        Min = 60,
        Max = 600,
        Increment = 10,
        Suffix = "st/s",
        Default = 240,
        Callback = function(v)
            Ryn.Arsenal.Config.VisualBulletSpeed = v
        end,
    })
end

if Ryn.Rivals then
    -- ============================================================================
    -- TAB 6B: RIVALS (Decompiled Place 17625359962 / GameId 6035872082)
    -- ============================================================================
    local RivalsTab = Window:AddTab({ Name = "Rivals", Icon = "Crosshair" })
    RivalsTab:SetBadge("GAME", "Accent")

    local RivalsLeft = RivalsTab:AddSection({ Name = "Aimbot, Silent Aim & ESP", Side = "Left" })
    RivalsLeft:AddToggle({
        Name = "RIVALS Aimbot",
        Flag = "RivalsAimbot",
        Default = false,
        Callback = function(v) Ryn.Rivals.Config.AimbotEnabled = v end,
    }):AddKeybind({
        Flag = "RivalsAimbotKey",
        Default = Enum.KeyCode.None,
        Mode = "Toggle",
    })
    RivalsLeft:AddDropdown({
        Name = "Aimbot Style",
        Flag = "RivalsAimStyle",
        Values = { "Camera", "Mouse" },
        Default = "Camera",
        Callback = function(v) Ryn.Rivals.Config.AimbotStyle = v end,
    })
    RivalsLeft:AddDropdown({
        Name = "Target Hitbox",
        Flag = "RivalsAimPart",
        Values = { "Head", "HitboxHead", "HitboxBody", "HumanoidRootPart" },
        Default = "Head",
        Callback = function(v)
            Ryn.Rivals.Config.AimbotTargetPart = v
            Ryn.Rivals.Config.SilentAimTargetPart = v
        end,
    })
    RivalsLeft:AddSlider({
        Name = "Aimbot FOV",
        Flag = "RivalsAimFOV",
        Min = 30,
        Max = 450,
        Increment = 5,
        Suffix = "px",
        Default = 160,
        Callback = function(v) Ryn.Rivals.Config.AimbotFOV = v end,
    })
    RivalsLeft:AddSlider({
        Name = "Aimbot Smoothness",
        Flag = "RivalsAimSmooth",
        Min = 0.05,
        Max = 1,
        Increment = 0.05,
        Default = 0.2,
        Callback = function(v) Ryn.Rivals.Config.AimbotSmoothness = v end,
    })
    RivalsLeft:AddToggle({
        Name = "Wall Check",
        Flag = "RivalsWallCheck",
        Default = true,
        Callback = function(v) Ryn.Rivals.Config.AimbotWallCheck = v end,
    })
    RivalsLeft:AddToggle({
        Name = "Team Check",
        Flag = "RivalsTeamCheck",
        Default = true,
        Callback = function(v) Ryn.Rivals.Config.AimbotTeamCheck = v end,
    })
    RivalsLeft:AddDivider()
    RivalsLeft:AddToggle({
        Name = "Silent Aim (Utility Hook)",
        Flag = "RivalsSilentAim",
        Default = false,
        Callback = function(v)
            Ryn.Rivals.Config.SilentAimEnabled = v
            Ryn.Rivals:Apply()
        end,
    })
    RivalsLeft:AddSlider({
        Name = "Silent Aim FOV",
        Flag = "RivalsSilentFOV",
        Min = 30,
        Max = 500,
        Increment = 10,
        Suffix = "px",
        Default = 180,
        Callback = function(v) Ryn.Rivals.Config.SilentAimFOV = v end,
    })
    RivalsLeft:AddSlider({
        Name = "Silent Hit Chance",
        Flag = "RivalsSilentChance",
        Min = 1,
        Max = 100,
        Increment = 1,
        Suffix = "%",
        Default = 100,
        Callback = function(v) Ryn.Rivals.Config.SilentAimHitChance = v end,
    })
    RivalsLeft:AddDivider()
    RivalsLeft:AddToggle({
        Name = "RIVALS ESP",
        Flag = "RivalsESP",
        Default = false,
        Callback = function(v) Ryn.Rivals.Config.EspEnabled = v end,
    }):AddColorPicker({
        Flag = "RivalsEspColor",
        Default = Color3.fromRGB(116, 179, 255),
        Callback = function(c) Ryn.Rivals.Config.EspColor = c end,
    })
    RivalsLeft:AddToggle({
        Name = "ESP Health Bar",
        Flag = "RivalsEspHealth",
        Default = true,
        Callback = function(v) Ryn.Rivals.Config.EspShowHealth = v end,
    })
    RivalsLeft:AddToggle({
        Name = "ESP Distance",
        Flag = "RivalsEspDist",
        Default = true,
        Callback = function(v) Ryn.Rivals.Config.EspShowDistance = v end,
    })

    local RivalsRight = RivalsTab:AddSection({ Name = "Fast Shoot, HitBox Chams & Mods", Side = "Right" })
    RivalsRight:AddToggle({
        Name = "Fast Shoot",
        Flag = "RivalsFastShoot",
        Default = false,
        Callback = function(v)
            Ryn.Rivals.Config.FastShootEnabled = v
            Ryn.Rivals:Apply()
        end,
    })
    RivalsRight:AddSlider({
        Name = "FireRate Cooldown Scale",
        Flag = "RivalsFireRateScale",
        Min = 0.05,
        Max = 1,
        Increment = 0.05,
        Suffix = "x",
        Default = 0.25,
        Callback = function(v)
            Ryn.Rivals.Config.FireRateScale = v
            Ryn.Rivals:Apply()
        end,
    })
    RivalsRight:AddToggle({
        Name = "No Spread",
        Flag = "RivalsNoSpread",
        Default = false,
        Callback = function(v)
            Ryn.Rivals.Config.NoSpread = v
            Ryn.Rivals:Apply()
        end,
    })
    RivalsRight:AddToggle({
        Name = "No Recoil",
        Flag = "RivalsNoRecoil",
        Default = false,
        Callback = function(v)
            Ryn.Rivals.Config.NoRecoil = v
            Ryn.Rivals:Apply()
        end,
    })
    RivalsRight:AddToggle({
        Name = "Instant Equip",
        Flag = "RivalsInstantEquip",
        Default = false,
        Callback = function(v)
            Ryn.Rivals.Config.InstantEquip = v
            Ryn.Rivals:Apply()
        end,
    })
    RivalsRight:AddToggle({
        Name = "Grab Small Hitboxes",
        Flag = "RivalsSmallHitbox",
        Default = false,
        Callback = function(v)
            Ryn.Rivals.Config.GrabSmallHitboxes = v
            Ryn.Rivals:Apply()
        end,
    })
    RivalsRight:AddDivider()
    RivalsRight:AddToggle({
        Name = "HitBox Chams (Through Walls)",
        Flag = "RivalsHitboxChams",
        Default = false,
        Callback = function(v) Ryn.Rivals.Config.HitboxChamsEnabled = v end,
    }):AddColorPicker({
        Flag = "RivalsHitboxChamsColor",
        Default = Color3.fromRGB(255, 85, 110),
        Callback = function(c) Ryn.Rivals.Config.HitboxChamsColor = c end,
    })
    RivalsRight:AddSlider({
        Name = "HitBox Chams Transparency",
        Flag = "RivalsChamsTrans",
        Min = 0,
        Max = 0.95,
        Increment = 0.05,
        Default = 0.65,
        Callback = function(v) Ryn.Rivals.Config.HitboxChamsTransparency = v end,
    })
    RivalsRight:AddToggle({
        Name = "Expand HitboxHead",
        Flag = "RivalsExpandHead",
        Default = false,
        Callback = function(v) Ryn.Rivals.Config.ExpandHead = v end,
    })
    RivalsRight:AddSlider({
        Name = "Head Hitbox Scale",
        Flag = "RivalsHeadScale",
        Min = 1,
        Max = 5,
        Increment = 0.25,
        Suffix = "x",
        Default = 2.0,
        Callback = function(v) Ryn.Rivals.Config.HeadScale = v end,
    })
    RivalsRight:AddToggle({
        Name = "Expand HitboxBody",
        Flag = "RivalsExpandBody",
        Default = false,
        Callback = function(v) Ryn.Rivals.Config.ExpandBody = v end,
    })
    RivalsRight:AddSlider({
        Name = "Body Hitbox Scale",
        Flag = "RivalsBodyScale",
        Min = 1,
        Max = 4,
        Increment = 0.25,
        Suffix = "x",
        Default = 1.6,
        Callback = function(v) Ryn.Rivals.Config.BodyScale = v end,
    })
    RivalsRight:AddDivider()
    RivalsRight:AddToggle({
        Name = "RIVALS TriggerBot",
        Flag = "RivalsTriggerBot",
        Default = false,
        Callback = function(v) Ryn.Rivals.Config.TriggerBot = v end,
    })
    RivalsRight:AddToggle({
        Name = "Always Sprint",
        Flag = "RivalsAlwaysSprint",
        Default = false,
        Callback = function(v) Ryn.Rivals.Config.AlwaysSprint = v end,
    })
    RivalsRight:AddToggle({
        Name = "Slide Boost",
        Flag = "RivalsSlideBoost",
        Default = false,
        Callback = function(v) Ryn.Rivals.Config.SlideBoost = v end,
    })
    RivalsRight:AddToggle({
        Name = "Slide-Jump Momentum",
        Flag = "RivalsSlideJumpBoost",
        Default = false,
        Callback = function(v) Ryn.Rivals.Config.SlideJumpBoost = v end,
    })
    RivalsRight:AddButton({
        Name = "Restore All RIVALS Stats",
        Callback = function()
            Ryn.Rivals:RestoreAll()
            Ryn:Notify({ Title = "Rivals", Content = "Restored all ItemLibrary stats, hitboxes & chams.", Type = "Info", Duration = 2 })
        end,
    })
end

if Ryn.SpinAndHide then
    -- ============================================================================
    -- TAB 6C: SPIN & HIDE (Game-Specific Mods — loaded only in Spin and Hide)
    -- ============================================================================
    local SpinTab = Window:AddTab({ Name = "Spin & Hide", Icon = "Crosshair" })
    SpinTab:SetBadge("GAME", "Accent")

    local SpinWorld = SpinTab:AddSection({ Name = "ESP & World", Side = "Left" })
    SpinWorld:AddToggle({
        Name = "Shooter ESP",
        Flag = "SpinShooterESP",
        Default = false,
        Callback = function(v)
            Ryn.SpinAndHide:Set("ShooterESP", v)
        end,
    })
    SpinWorld:AddToggle({
        Name = "Survivor ESP",
        Flag = "SpinSurvivorESP",
        Default = false,
        Callback = function(v)
            Ryn.SpinAndHide:Set("SurvivorESP", v)
        end,
    })
    SpinWorld:AddToggle({
        Name = "Floor Gun ESP",
        Flag = "SpinFloorGunESP",
        Default = false,
        Callback = function(v)
            Ryn.SpinAndHide:Set("FloorGunESP", v)
        end,
    })
    SpinWorld:AddToggle({
        Name = "Medkit & Revive ESP",
        Flag = "SpinMedkitESP",
        Default = false,
        Callback = function(v)
            Ryn.SpinAndHide:Set("MedkitAndReviveESP", v)
        end,
    })
    SpinWorld:AddToggle({
        Name = "Hiding Spot ESP",
        Flag = "SpinHidingESP",
        Default = false,
        Callback = function(v)
            Ryn.SpinAndHide:Set("HidingESP", v)
        end,
    })
    SpinWorld:AddToggle({
        Name = "Shooter Proximity Alert",
        Flag = "SpinShooterAlert",
        Default = false,
        Callback = function(v)
            Ryn.SpinAndHide:Set("ShooterAlertEnabled", v)
        end,
    })
    SpinWorld:AddSlider({
        Name = "Shooter Alert Distance",
        Flag = "SpinShooterAlertDist",
        Min = 15,
        Max = 80,
        Increment = 5,
        Suffix = "st",
        Default = 35,
        Callback = function(v)
            Ryn.SpinAndHide:Set("ShooterAlertDist", v)
        end,
    })
    SpinWorld:AddToggle({
        Name = "Anti-LightsOut",
        Flag = "SpinAntiLightsOut",
        Default = false,
        Callback = function(v)
            Ryn.SpinAndHide:Set("AntiLightsOut", v)
        end,
    })
    SpinWorld:AddToggle({
        Name = "Anti-Blind",
        Flag = "SpinAntiBlind",
        Default = false,
        Callback = function(v)
            Ryn.SpinAndHide:Set("AntiBlind", v)
        end,
    })
    SpinWorld:AddToggle({
        Name = "Auto-Grab Floor Gun",
        Flag = "SpinAutoGrabGun",
        Default = false,
        Callback = function(v)
            Ryn.SpinAndHide:Set("AutoGrabFloorGun", v)
        end,
    })
    SpinWorld:AddToggle({
        Name = "Auto Doors",
        Flag = "SpinAutoDoors",
        Default = false,
        Callback = function(v)
            Ryn.SpinAndHide:Set("AutoDoors", v)
        end,
    })
    SpinWorld:AddToggle({
        Name = "Auto Revive",
        Flag = "SpinAutoRevive",
        Default = false,
        Callback = function(v)
            Ryn.SpinAndHide:Set("AutoRevive", v)
        end,
    })
    SpinWorld:AddToggle({
        Name = "Auto Medkit",
        Flag = "SpinAutoMedkit",
        Default = false,
        Callback = function(v)
            Ryn.SpinAndHide:Set("AutoMedkit", v)
        end,
    })
    SpinWorld:AddSlider({
        Name = "Auto Medkit HP",
        Flag = "SpinAutoMedkitHP",
        Min = 10,
        Max = 95,
        Increment = 5,
        Suffix = "HP",
        Default = 70,
        Callback = function(v)
            Ryn.SpinAndHide:Set("AutoMedkitHP", v)
        end,
    })
    SpinWorld:AddButton({
        Name = "Grab Nearest Floor Gun",
        Callback = function()
            Ryn.SpinAndHide:GrabNearestGun()
        end,
    })
    SpinWorld:AddButton({
        Name = "TP Nearest Medkit",
        Callback = function()
            Ryn.SpinAndHide:TeleportNearestMedkit()
        end,
    })
    SpinWorld:AddButton({
        Name = "TP to Shooter",
        Callback = function()
            Ryn.SpinAndHide:TeleportToShooter()
        end,
    })
    SpinWorld:AddButton({
        Name = "TP to Survivor",
        Callback = function()
            Ryn.SpinAndHide:TeleportToSurvivor()
        end,
    })

    local SpinStamina = SpinTab:AddSection({ Name = "Stamina & Sprint", Side = "Right" })
    SpinStamina:AddToggle({
        Name = "Infinite Stamina",
        Flag = "SpinInfStamina",
        Default = false,
        Callback = function(v)
            Ryn.SpinAndHide:Set("InfiniteStamina", v)
        end,
    })
    SpinStamina:AddToggle({
        Name = "Remove Stamina Debuffs",
        Flag = "SpinNoDebuffs",
        Default = false,
        Callback = function(v)
            Ryn.SpinAndHide:Set("NoStaminaDebuffs", v)
        end,
    })
    SpinStamina:AddToggle({
        Name = "Sprint Speed Boost",
        Flag = "SpinSprintBoost",
        Default = false,
        Callback = function(v)
            Ryn.SpinAndHide:Set("SprintSpeedBoost", v)
        end,
    })
    SpinStamina:AddSlider({
        Name = "Sprint Speed",
        Flag = "SpinSprintSpeed",
        Min = 18,
        Max = 55,
        Increment = 1,
        Default = 28,
        Callback = function(v)
            Ryn.SpinAndHide:Set("SprintSpeed", v)
        end,
    })

    local SpinGun = SpinTab:AddSection({ Name = "Gun & Prompts", Side = "Right" })
    SpinGun:AddToggle({
        Name = "Instant Interact (0s Hold)",
        Flag = "SpinInstantInteract",
        Default = false,
        Callback = function(v)
            Ryn.SpinAndHide:Set("InstantInteract", v)
        end,
    })
    SpinGun:AddToggle({
        Name = "No Gun Recoil",
        Flag = "SpinNoRecoil",
        Default = false,
        Callback = function(v)
            Ryn.SpinAndHide:Set("NoGunRecoil", v)
        end,
    })
    SpinGun:AddToggle({
        Name = "No Gun Spread",
        Flag = "SpinNoSpread",
        Default = false,
        Callback = function(v)
            Ryn.SpinAndHide:Set("NoGunSpread", v)
        end,
    })
    SpinGun:AddButton({
        Name = "Restore All",
        Callback = function()
            Ryn.SpinAndHide:RestoreAll()
            Ryn:Notify({ Title = "Spin & Hide", Content = "Restored prompts, GunFeel, and Lighting.", Type = "Info", Duration = 2 })
        end,
    })
end

if Ryn.TowersOfFortune then
    -- ============================================================================
    -- TAB 6D: TOWERS OF FORTUNE (Game-Specific Mods — loaded only in Towers of Fortune)
    -- ============================================================================
    local TowersTab = Window:AddTab({ Name = "Towers", Icon = "Crosshair" })
    TowersTab:SetBadge("GAME", "Accent")

    local TowersCombat = TowersTab:AddSection({ Name = "Combat & Reach", Side = "Left" })
    TowersCombat:AddToggle({
        Name = "KillAura",
        Flag = "ToFKillAura",
        Default = false,
        Callback = function(v) Ryn.TowersOfFortune:Set("KillAura", v) end,
    })
    TowersCombat:AddToggle({
        Name = "Auto-Crit (Packet Crit)",
        Flag = "ToFAutoCrit",
        Default = false,
        Callback = function(v) Ryn.TowersOfFortune:Set("AutoCrit", v) end,
    })
    TowersCombat:AddSlider({
        Name = "Aura Range (studs)",
        Flag = "ToFAuraRange",
        Min = 6,
        Max = 11.4,
        Default = 9.0,
        Increment = 0.3,
        Callback = function(v) Ryn.TowersOfFortune:Set("AuraRange", v) end,
    })
    TowersCombat:AddSlider({
        Name = "Aura Delay (ms)",
        Flag = "ToFAuraDelay",
        Min = 120,
        Max = 500,
        Default = 220,
        Increment = 10,
        Callback = function(v) Ryn.TowersOfFortune:Set("AuraDelayMs", v) end,
    })
    TowersCombat:AddToggle({
        Name = "Aura Team Check",
        Flag = "ToFAuraTeamCheck",
        Default = true,
        Callback = function(v) Ryn.TowersOfFortune:Set("AuraTeamCheck", v) end,
    })
    TowersCombat:AddToggle({
        Name = "Aura Wall Check",
        Flag = "ToFAuraWallCheck",
        Default = true,
        Callback = function(v) Ryn.TowersOfFortune:Set("AuraWallCheck", v) end,
    })
    TowersCombat:AddToggle({
        Name = "Target Bots",
        Flag = "ToFAuraBots",
        Default = false,
        Callback = function(v) Ryn.TowersOfFortune:Set("AuraTargetBots", v) end,
    })
    TowersCombat:AddDivider()
    TowersCombat:AddToggle({
        Name = "Extended Attack Reach",
        Flag = "ToFExtendedReach",
        Default = false,
        Callback = function(v) Ryn.TowersOfFortune:Set("ExtendedReach", v) end,
    })
    TowersCombat:AddSlider({
        Name = "Reach (blocks)",
        Flag = "ToFReachBlocks",
        Min = 3.0,
        Max = 3.8,
        Default = 3.5,
        Increment = 0.1,
        Callback = function(v) Ryn.TowersOfFortune:Set("ReachBlocks", v) end,
    })
    TowersCombat:AddToggle({
        Name = "Extended Build Reach",
        Flag = "ToFExtendedBuildReach",
        Default = false,
        Callback = function(v) Ryn.TowersOfFortune:Set("ExtendedBuildReach", v) end,
    })
    TowersCombat:AddSlider({
        Name = "Build Reach (blocks)",
        Flag = "ToFBuildReachBlocks",
        Min = 4.5,
        Max = 5.5,
        Default = 5.2,
        Increment = 0.1,
        Callback = function(v) Ryn.TowersOfFortune:Set("BuildReachBlocks", v) end,
    })

    local TowersMove = TowersTab:AddSection({ Name = "Movement & Visuals", Side = "Right" })
    TowersMove:AddToggle({
        Name = "Fly (WASD / Space / Ctrl)",
        Flag = "ToFFly",
        Default = false,
        Callback = function(v) Ryn.TowersOfFortune:Set("Fly", v) end,
    })
    TowersMove:AddSlider({
        Name = "Fly Speed",
        Flag = "ToFFlySpeed",
        Min = 0.15,
        Max = 0.45,
        Default = 0.26,
        Increment = 0.01,
        Callback = function(v) Ryn.TowersOfFortune:Set("FlySpeed", v) end,
    })
    TowersMove:AddToggle({
        Name = "AirWalk (Ghost Platform)",
        Flag = "ToFAirWalk",
        Default = false,
        Callback = function(v) Ryn.TowersOfFortune:Set("AirWalk", v) end,
    })
    TowersMove:AddToggle({
        Name = "AirJump (Safe Mid-Air Jump)",
        Flag = "ToFAirJump",
        Default = false,
        Callback = function(v) Ryn.TowersOfFortune:Set("AirJump", v) end,
    })
    TowersMove:AddToggle({
        Name = "Scaffold (Auto-Place Under)",
        Flag = "ToFScaffold",
        Default = false,
        Callback = function(v) Ryn.TowersOfFortune:Set("Scaffold", v) end,
    })
    TowersMove:AddToggle({
        Name = "Speed Boost",
        Flag = "ToFSpeedBoost",
        Default = false,
        Callback = function(v) Ryn.TowersOfFortune:Set("SpeedBoost", v) end,
    })
    TowersMove:AddSlider({
        Name = "Speed Multiplier",
        Flag = "ToFSpeedMult",
        Min = 1.0,
        Max = 2.0,
        Default = 1.35,
        Increment = 0.05,
        Callback = function(v) Ryn.TowersOfFortune:Set("SpeedMultiplier", v) end,
    })
    TowersMove:AddToggle({
        Name = "Low Gravity",
        Flag = "ToFLowGravity",
        Default = false,
        Callback = function(v) Ryn.TowersOfFortune:Set("LowGravity", v) end,
    })
    TowersMove:AddSlider({
        Name = "Gravity Scale",
        Flag = "ToFGravityScale",
        Min = 0.25,
        Max = 1.0,
        Default = 0.65,
        Increment = 0.05,
        Callback = function(v) Ryn.TowersOfFortune:Set("GravityScale", v) end,
    })
    TowersMove:AddToggle({
        Name = "Always Sprint",
        Flag = "ToFAlwaysSprint",
        Default = false,
        Callback = function(v) Ryn.TowersOfFortune:Set("AlwaysSprint", v) end,
    })
    TowersMove:AddToggle({
        Name = "No Freeze",
        Flag = "ToFNoFreeze",
        Default = false,
        Callback = function(v) Ryn.TowersOfFortune:Set("NoFreeze", v) end,
    })
    TowersMove:AddToggle({
        Name = "Auto-Bridge Assist",
        Flag = "ToFAutoBridge",
        Default = false,
        Callback = function(v) Ryn.TowersOfFortune:Set("AutoBridge", v) end,
    })
    TowersMove:AddToggle({
        Name = "Anti-Void Recovery",
        Flag = "ToFAntiVoid",
        Default = false,
        Callback = function(v) Ryn.TowersOfFortune:Set("AntiVoid", v) end,
    })
    TowersMove:AddDivider()
    TowersMove:AddToggle({
        Name = "Enemy ESP (2D Corners)",
        Flag = "ToFEnemyESP",
        Default = false,
        Callback = function(v) Ryn.TowersOfFortune:Set("EnemyESP", v) end,
    })
    TowersMove:AddToggle({
        Name = "Drop ESP",
        Flag = "ToFDropESP",
        Default = false,
        Callback = function(v) Ryn.TowersOfFortune:Set("DropESP", v) end,
    })
    TowersMove:AddToggle({
        Name = "Valuable Drops Only",
        Flag = "ToFDropValuableOnly",
        Default = true,
        Callback = function(v) Ryn.TowersOfFortune:Set("DropValuableOnly", v) end,
    })
    TowersMove:AddButton({
        Name = "Restore All",
        Callback = function()
            Ryn.TowersOfFortune:RestoreAll()
            Ryn:Notify({ Title = "Towers of Fortune", Content = "Restored MC.Config & cleared ESP.", Type = "Info", Duration = 2 })
        end,
    })
end

-- ============================================================================
-- TAB 6: SERVERS (Browser & Quick Join)
-- ============================================================================
local ServersTab = Window:AddTab({ Name = "Servers", Icon = "Folder" })
local ServerQuick = ServersTab:AddSection({ Name = "Quick Actions", Side = "Left" })
ServerQuick:AddButton({
    Name = "Rejoin Current Server",
    Callback = function()
        Ryn.Utility:Rejoin()
    end,
})
ServerQuick:AddButton({
    Name = "Join Lowest Ping Server",
    Callback = function()
        Ryn.Utility:JoinLowestPingServer()
    end,
})
ServerQuick:AddButton({
    Name = "Server Hop (Low Pop)",
    Callback = function()
        Ryn.Utility:ServerHop(true)
    end,
})
ServerQuick:AddButton({
    Name = "Copy Join Script",
    Callback = function()
        if Ryn.Utility:CopyJoinScript() then
            Ryn:Notify({ Title = "Servers", Content = "Join script copied to clipboard.", Type = "Success", Duration = 2 })
        else
            Ryn:Notify({ Title = "Servers", Content = "Clipboard unavailable.", Type = "Warning", Duration = 2 })
        end
    end,
})

local ServerListSec = ServersTab:AddSection({ Name = "Server Browser (8 Regions)", Side = "Right" })
ServerListSec:AddServerBrowser({
    Height = 230,
    PageSize = 8,
})

-- ============================================================================
-- TAB 7: BUILDER (Minecraft-Style Freebuild & Mass Build)
-- ============================================================================
local BuilderTab = Window:AddTab({ Name = "Builder", Icon = "Folder" })
local BuildLeft = BuilderTab:AddSection({ Name = "Freebuild & Mass Tools", Side = "Left" })
BuildLeft:AddToggle({
    Name = "Enable Freebuild",
    Flag = "BuilderEnabled",
    Default = false,
    Callback = function(v)
        Ryn.Builder:Set("Enabled", v)
    end,
})
BuildLeft:AddDropdown({
    Name = "Build Tool Mode",
    Flag = "BuilderToolMode",
    Values = Ryn.Builder.ToolModes,
    Default = "Place",
    Callback = function(v)
        Ryn.Builder:Set("ToolMode", v)
    end,
})
BuildLeft:AddDropdown({
    Name = "Block Material",
    Flag = "BuilderPreset",
    Values = Ryn.Builder.Presets,
    Default = "Stone",
    Callback = function(v)
        Ryn.Builder:Set("MaterialPreset", v)
    end,
})
BuildLeft:AddSlider({
    Name = "Block Grid Size",
    Flag = "BuilderBlockSize",
    Min = 2,
    Max = 12,
    Increment = 1,
    Suffix = "st",
    Default = 4,
    Callback = function(v)
        Ryn.Builder:Set("BlockSize", v)
    end,
})
BuildLeft:AddSlider({
    Name = "Sphere Brush Radius",
    Flag = "BuilderBrushRadius",
    Min = 1,
    Max = 8,
    Increment = 1,
    Default = 3,
    Callback = function(v)
        Ryn.Builder:Set("BrushRadius", v)
    end,
})
BuildLeft:AddSlider({
    Name = "Stack Count",
    Flag = "BuilderStackCount",
    Min = 1,
    Max = 25,
    Increment = 1,
    Default = 5,
    Callback = function(v)
        Ryn.Builder:Set("StackCount", v)
    end,
})
BuildLeft:AddSlider({
    Name = "Block Timer (0 = Inf)",
    Flag = "BuilderBlockLifetime",
    Min = 0,
    Max = 300,
    Increment = 1,
    Suffix = "s",
    Default = 0,
    Callback = function(v)
        Ryn.Builder:Set("BlockLifetime", v)
    end,
})
BuildLeft:AddToggle({
    Name = "Block Collision",
    Flag = "BuilderCollide",
    Default = true,
    Callback = function(v)
        Ryn.Builder:Set("CanCollide", v)
    end,
})

local BuildRight = BuilderTab:AddSection({ Name = "Hotbar Tools & History", Side = "Right" })
BuildRight:AddButton({
    Name = "Give Build Tools (Hotbar)",
    Callback = function()
        if Ryn.Builder:GiveTools() then
            Ryn:Notify({ Title = "Builder", Content = "Added 6 Minecraft build tools to Backpack.", Type = "Success", Duration = 2.5 })
        end
    end,
})
BuildRight:AddButton({
    Name = "Remove Build Tools",
    Callback = function()
        Ryn.Builder:RemoveTools()
        Ryn:Notify({ Title = "Builder", Content = "Removed build tools.", Type = "Info", Duration = 2 })
    end,
})
BuildRight:AddButton({
    Name = "Undo Last Build",
    Callback = function()
        if not Ryn.Builder:Undo() then
            Ryn:Notify({ Title = "Builder", Content = "Nothing to undo.", Type = "Warning", Duration = 1.5 })
        end
    end,
})
BuildRight:AddButton({
    Name = "Redo Build",
    Callback = function()
        if not Ryn.Builder:Redo() then
            Ryn:Notify({ Title = "Builder", Content = "Nothing to redo.", Type = "Warning", Duration = 1.5 })
        end
    end,
})
BuildRight:AddButton({
    Name = "Cancel 2-Point Anchor",
    Callback = function()
        Ryn.Builder:CancelAnchor()
    end,
})
BuildRight:AddButton({
    Name = "Clear All Blocks",
    Callback = function()
        Ryn.Builder:ClearAll()
        Ryn:Notify({ Title = "Builder", Content = "Cleared all placed blocks (Undo available).", Type = "Info", Duration = 2 })
    end,
})
BuildRight:AddButton({
    Name = "Paste Schematic",
    Callback = function()
        if not Ryn.Builder:PasteSchematic() then
            Ryn:Notify({ Title = "Builder", Content = "Use Copy mode to select 2 corners first.", Type = "Warning", Duration = 2 })
        end
    end,
})
BuildRight:AddButton({
    Name = "Rotate Schematic (90°)",
    Callback = function()
        Ryn.Builder:RotateSchematic()
        Ryn:Notify({ Title = "Builder", Content = "Rotated schematic 90° (" .. tostring(Ryn.Builder:GetSchematicCount()) .. " blocks).", Type = "Info", Duration = 1.5 })
    end,
})

-- ============================================================================
-- TAB 8: SETTINGS & CONFIGS
-- ============================================================================
local SettingsTab = Window:AddTab({ Name = "Settings", Icon = "Settings" })

local LayoutSec = SettingsTab:AddSection({ Name = "UI Layout & Transparency", Side = "Left" })
LayoutSec:AddButton({
    Name = "Unload Ryn UI",
    Callback = function()
        Ryn:Dialog({
            Title = "Unload Ryn?",
            Icon = "Trash",
            Content = "This will stop all active modules and destroy the Ryn interface.",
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
LayoutSec:AddSlider({
    Name = "Game Audio (Ignores VC)",
    Flag = "GameVolume",
    Min = 0,
    Max = 100,
    Increment = 5,
    Suffix = "%",
    Default = 0,
    Tooltip = "Scales game Sound volume without muting Roblox Voice Chat.",
    Callback = function(v)
        Ryn.Utility:Set("GameVolume", v)
    end,
})
LayoutSec:AddButton({
    Name = "Unbind All Keybinds",
    Callback = function()
        Ryn:UnbindAll()
        Ryn:Notify({ Title = "Keybinds", Content = "Cleared all feature keybinds.", Type = "Info", Duration = 2 })
    end,
})
LayoutSec:AddSlider({
    Name = "Window Transparency",
    Flag = "WindowTransparency",
    Min = 0,
    Max = 0.8,
    Increment = 0.05,
    Default = 0.25,
    Callback = function(v)
        Window:SetTransparency(v)
    end,
})
LayoutSec:AddKeybind({
    Name = "Menu Toggle Key",
    Flag = "MenuToggleKey",
    Default = Enum.KeyCode.Delete,
    Callback = function(keyCode)
        Window:SetToggleKey(keyCode)
    end,
})
LayoutSec:AddKeybind({
    Name = "Command Palette Key",
    Flag = "CommandPaletteKey",
    Default = Enum.KeyCode.Semicolon,
    Callback = function(keyCode)
        Window:SetCommandKey(keyCode)
    end,
})
LayoutSec:AddButton({
    Name = "Reset Window Layout",
    Callback = function()
        Window:ResetLayout()
        Ryn:Notify({ Title = "Layout", Content = "Window size and position reset.", Type = "Info", Duration = 2 })
    end,
})

local NotificationsSec = SettingsTab:AddSection({ Name = "Notifications", Side = "Left" })
NotificationsSec:AddToggle({
    Name = "Enable Notifications",
    Flag = "NotificationsEnabled",
    Default = true,
    Callback = function(v)
        Ryn.NotificationsEnabled = v
    end,
})
NotificationsSec:AddButton({
    Name = "Test Notification",
    Callback = function()
        Ryn:Notify({
            Title = "Test Toast",
            Content = "Notifications are active.",
            Type = "Success",
            Duration = 3,
        })
    end,
})
NotificationsSec:AddButton({
    Name = "Clear Notifications",
    Callback = function()
        Ryn:ClearNotifications()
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
        local name = (Ryn.Flags.ConfigName and Ryn.Flags.ConfigName ~= "" and Ryn.Flags.ConfigName) or "default"
        if Ryn:SaveConfig("RynConfigs", name) then
            ConfigListDropdown:Refresh(Ryn:ListConfigs("RynConfigs"))
            ConfigListDropdown:Set(name, true)
        end
    end,
})
ConfigSec:AddButton({
    Name = "Load Selected",
    Callback = function()
        local sel = Ryn.Flags.SelectedConfig
        local typed = Ryn.Flags.ConfigName
        local name = (sel and sel ~= "" and sel) or (typed and typed ~= "" and typed) or "default"
        Ryn:LoadConfig("RynConfigs", name)
    end,
})
ConfigSec:AddButton({
    Name = "Delete Selected",
    Callback = function()
        local sel = Ryn.Flags.SelectedConfig
        local typed = Ryn.Flags.ConfigName
        local name = (sel and sel ~= "" and sel) or (typed and typed ~= "" and typed) or "default"
        if Ryn:DeleteConfig("RynConfigs", name) then
            ConfigListDropdown:Refresh(Ryn:ListConfigs("RynConfigs"))
        end
    end,
})
ConfigSec:AddButton({
    Name = "Set AutoLoad",
    Callback = function()
        local sel = Ryn.Flags.SelectedConfig
        local typed = Ryn.Flags.ConfigName
        local name = (sel and sel ~= "" and sel) or (typed and typed ~= "" and typed) or "default"
        Ryn:SetAutoLoad("RynConfigs", name)
    end,
})
ConfigSec:AddButton({
    Name = "Open Command Palette (;)",
    Callback = function()
        Window:OpenCommandBar()
    end,
})

CoreStatus:SetStatus("Ready", "Success")
WarmupBar:Set(100, 100, "100%")

Ryn:LoadAutoLoad("RynConfigs")

Ryn:Notify({
    Title = "Ryn Loaded",
    Content = "Press Delete to toggle the menu.",
    Type = "Info",
    Duration = 4,
})
