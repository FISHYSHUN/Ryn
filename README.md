# Ryn UI Library

A pixel-art, browser-tabbed Roblox Luau UI library designed for client-side execution in **Potassium** (and compatible Luau executors), inspired by the API conventions of [Eazvy/UILibs](https://github.com/Eazvy/UILibs).

## Highlights

- **Procedural 8x8 Pixel-Art Icons**: Built-in bitmap renderer draws crisp pixel icons (`Home`, `Combat`, `Visuals`, `Player`, `Settings`, `Config`, `Palette`, `Terminal`, `Shield`, etc.) with zero external `rbxassetid://` dependencies.
- **Icon-Only Left Pixel Tab Rail & Studio Palette Bar**: Compact `44px` icon-only left rail with centered 8x8 pixel icons, hover tooltips, closable tabs, a `+` tab launcher, plus a `22px` Pixilart-inspired Studio Header Bar with quick theme palette swatches (`RynCave`, `RynForest`, `RynDark`, `GameBoy`, `Cyberpunk`, `Crimson`) and live opacity readout.
- **High-FPS 128x128 OLED Cave + Heartbeat White Glow**: Default `RynCave` OLED-black theme paired with a `128x128` `EditableImage` pixelated cavern + bottom-center Bayer-dithered white heartbeat glow—baked once at initialization (zero per-frame pixel buffer writes for maximum FPS) and scaled by `Window:SetTransparency(alpha)` + `Delete` toggle keybind (`Window:SetToggleKey`).
- **Sharp Pixel Bevels**: Double-bordered `0px`-radius pixel frames with built-in live theme switching (`RynCave`, `RynForest`, `RynDark`, `GameBoy`, `Cyberpunk`, `Crimson`).
- **Game-Gated Feature Modules**: Core universal modules (`Aiming`, `WeaponVisuals`, `Visuals`, `Movement`, `Utility`) load everywhere, while game-specific modules (`Arsenal.lua`, `Rivals.lua`, `SpinAndHide.lua`) are gated by `GameId`/`PlaceId` in `GAME_MODULES`.
- **Overlay Popups**: Dropdowns and HSV ColorPickers render in a top-level `OverlayLayer` so they never clip inside scrolling sections.
- **Potassium Ready**: Uses `cloneref`, `gethui()`, `protectgui`, `getgenv().__RYN_INSTANCE` auto-cleanup on re-execute, and `writefile`/`readfile` JSON config persistence.

## How to Execute

### 1. Run Full Showcase (`Demo = true`)

```lua
-- Standard main branch
loadstring(game:HttpGet("https://raw.githubusercontent.com/FISHYSHUN/Ryn/main/Loader.lua"))({
    Demo = true,
})

-- Always pull the newest uncached commit automatically
loadstring(game:HttpGet("https://raw.githubusercontent.com/FISHYSHUN/Ryn/main/Loader.lua"))({
    Branch = "Latest",
    Demo = true,
})
```

### 2. Library Only (Build Your Own UI)

```lua
local Ryn = loadstring(game:HttpGet("https://raw.githubusercontent.com/FISHYSHUN/Ryn/main/Loader.lua"))({
    Branch = "Latest",
})

local Window = Ryn:CreateWindow({
    Title = "RYN",
    Subtitle = "v" .. Ryn.Version,
    ToggleKey = Enum.KeyCode.Delete,
})

local HomeTab = Window:AddTab({ Name = "Home", Icon = "Home" })
local Sec = HomeTab:AddSection({ Name = "General", Side = "Left" })

Sec:AddToggle({
    Name = "Example Toggle",
    Flag = "ExampleToggle",
    Default = false,
    Callback = function(state)
        print("Toggle:", state)
    end,
})
```

### 3. Local Potassium Workspace

```lua
-- Checks local workspace files first, falls back to GitHub
local Ryn = loadstring(readfile("Loader.lua"))({ PreferLocal = true, Demo = true })

-- Or load directly via src/init.lua when all src/ files are in workspace
local Ryn = loadstring(readfile("src/init.lua"))()
```

---

## Feature Tree

```text
Ryn (Delete = Toggle Menu | ; = Command Palette)
├── Home
│   ├── Session Status
│   │   ├── Watermark Toggle (Live FPS & Ping)
│   │   ├── Keybind List Toggle
│   │   └── Core Status & Warmup Progress
│   └── Bookmarked & Most Used
│       ├── Right-click any control anywhere to Pin / Unpin
│       ├── Tracks most-used controls automatically
│       ├── Left-click row to Toggle / Run / Open in Command Palette
│       └── Right-click row to Remove, or [Clear] all
│
├── Combat
│   ├── Aiming
│   │   ├── Styles: Camera, Mouse, Silent, Flick, Bezier
│   │   ├── Target Part (Head, UpperTorso, HumanoidRootPart, Nearest)
│   │   ├── Bone Priority Fallback (Head -> Torso when occluded)
│   │   ├── Priority (Crosshair, Distance, Health)
│   │   ├── FOV Circle (Size, Color, Show/Hide) & Snapline
│   │   ├── Smoothness, Prediction & Auto-Ballistics
│   │   ├── Team Check, Wall Check & ForceField Check
│   │   ├── Sticky Target + Sticky Break Margin
│   │   ├── Silent Raycast Hook + Silent Hit Chance (1-100%)
│   │   └── Triggerbot (Delay ms, Range)
│   └── Weapon Raycast
│       ├── Clean 3D Hairline Raycast & Distance Billboard
│       ├── Trajectory / Gravity Drop Calculation
│       ├── Direction Modes (Muzzle / Camera)
│       ├── Origin & Endpoint Markers, Target Highlight
│       ├── Spread Cone Ring & Ricochet Reflection
│       └── Shot Tracer Beams
│
├── Visuals
│   ├── Player ESP
│   │   ├── 2D Box ESP (Corner / Full, Filled, Thickness)
│   │   ├── Visibility Check Tint (Visible / Hidden colors)
│   │   ├── Name, Distance, Weapon & Speed [st/s] Tags
│   │   ├── Head Dot & Health Bar ESP
│   │   ├── Tracers (Bottom / Center / Mouse)
│   │   ├── Look-Direction Raycast Line
│   │   ├── Skeleton ESP (R15 & R6)
│   │   ├── Chams (Highlight, AlwaysOnTop / Occluded)
│   │   └── Out-of-FOV Threat Arrows
│   └── World & Camera
│       ├── Fullbright & World Ambience (Brightness, ClockTime)
│       ├── No Fog & Fog Override (Custom Fog End & Color)
│       ├── Camera FOV Override
│       ├── Crosshair Overlay
│       ├── No-Clip Camera (Invisicam) & Unlock Max Zoom (400)
│       └── Local PointLight Aura
│
├── Movement
│   ├── Locomotion
│   │   ├── WalkSpeed Override & CFrame Speed Strafe
│   │   ├── Dash / Slide Boost (Keybind & Power)
│   │   ├── JumpPower Override & Infinite Jump
│   │   └── Camera-Relative Fly (with Speed)
│   └── Physics & Exploits
│       ├── Noclip
│       ├── CS:GO Air-Strafe BunnyHop (overrides Roblox movement, builds strafe momentum)
│       ├── Low-Gravity, Spider / Wall-Climb & Air Swim
│       ├── Anti-Knockback Clamp & No Fall Damage
│       ├── Click-to-Teleport, SpinBot (Spin / Jitter) & Anti-Void Recovery
│       ├── Desync Ghost Marker
│       ├── Waypoints (Save / Teleport)
│       └── Sky Platform (Spawn / Remove)
│
├── Utility
│   ├── Combat & Target Helpers
│   │   ├── Hitbox Expander (Part, Size, Team Check)
│   │   ├── Rapid Fire / Tool Cooldown Modifier
│   │   └── Target Player Selector (Spectate, Teleport)
│   └── Client, Tool & Player Misc
│       ├── Anti-AFK & FPS Booster
│       ├── Tool Reach, Auto-Use Tool & Auto-Equip Tool
│       ├── Follow Selected Player (with Distance)
│       ├── Anti-Sit & Walk Fling
│       ├── Auto Clicker (1-30 CPS) & Auto Respawn
│       ├── Chat Keyword Alert (TextChatService + Chatted fallback)
│       └── Instant Proximity Prompt
│
├── Servers
│   ├── Quick Actions
│   │   ├── Rejoin Current Server
│   │   ├── Join Lowest Ping Server
│   │   ├── Server Hop (Low Pop)
│   │   └── Copy Join Script
│   └── Server Browser
│       ├── 8-Region Filter (NA-East, NA-West, EU-West, EU-Central, AP-East, AP-South, SA-East, OC-Sydney)
│       └── Lazy-Load Pagination (8 servers initially, +8 on scroll)
│
├── Builder (Minecraft-Style Freebuild & Mass Build)
│   ├── Tools: Place, Break, Line, Wall, Floor, Box, HollowBox, Sphere, Stack, Paint
│   ├── Grid Snapping (2-12 studs) & Live Ghost / Region Preview
│   ├── Material Presets (Stone, Wood, Dirt, Grass, Glass, Obsidian, Brick, Neon)
│   ├── Equippable Backpack Hotbar Tools (Give / Remove)
│   └── Undo / Redo History & Clear All
│
├── Settings
│   ├── UI Layout & Controls
│   │   ├── Unload Ryn UI (full cleanup & state restore)
│   │   ├── Game Audio Slider (0-100%, ignores VoiceChat)
│   │   ├── Unbind All Keybinds
│   │   ├── Window Transparency & Reset Layout
│   │   ├── Menu Toggle Key (default Delete)
│   │   └── Command Palette Key (default ; | OLED cave-water bar, ease-back animation)
│   ├── Notifications
│   │   └── Enable / Test / Clear Toasts
│   └── Config Manager
│       └── Save / Load / Delete / List JSON Configs + Set AutoLoad (_autoload.txt)
│
└── Game-Specific Modules (Auto-loaded by GameId / PlaceId)
    ├── Arsenal
    │   ├── Bullet Mods (No Spread, No Recoil, Multi-Bullet, Max Range, Infinite Ammo)
    │   ├── Force Headshot (HitPart Remote Hook) & Fast Projectiles (No Drop)
    │   ├── Weapon & View (Rapid Fire, Full Auto, Instant Reload/Equip, No Slowdown, Third Person)
    │   └── Custom Bullet Types & Visual Projectile Tracers
    ├── RIVALS
    │   ├── Hitbox Expander (Head/Body Scale, Hitbox Transparency, Team Check)
    │   ├── No Camera Recoil (ItemLibrary) & RIVALS TriggerBot
    │   └── Always Sprint, Slide Boost & Slide-Jump Momentum
    └── Spin & Hide
        ├── Role & Item ESP (Shooter, Survivor, Floor Guns, Medkits, Revive & Hiding Spots)
        ├── Shooter-Distance Safety Ranking ([SAFE] / [MED] / [DANGER]) & Proximity Alert
        ├── Stamina & Sprint (Infinite Stamina, Remove Debuffs, Sprint Boost)
        └── Gun & Prompts (No Recoil/Spread, Instant Interact, Auto Doors/Revive/Medkit, Anti-Blind, Anti-LightsOut)
```

## Modular Project Layout

```text
Ryn/
├── Loader.lua                  # Primary Potassium GitHub/local loader with caching & pcall
├── README.md                   # Documentation and Potassium setup guide
├── examples/
│   └── Example.lua             # Full feature showcase script
└── src/
    ├── init.lua                # Modular entrypoint (assembles Ryn in dependency order)
    ├── Core/
    │   ├── Services.lua        # cloneref service wrappers, gethui/protectgui, instance cleanup
    │   ├── Utils.lua           # Signal tracking, UI helpers, pixel borders, tooltips, dragging
    │   ├── Theme.lua           # Built-in themes, custom registration, & two-tone gradient palettes
    │   ├── PixelArt.lua        # Procedural 8x8 bitmap icon renderer & quantized pixel gradients
    │   └── Config.lua          # JSON config persistence (Save/Load/List/Delete/AutoLoad)
    ├── UI/
    │   ├── Notifications.lua   # Bottom-right pixel toast notifications (max 5 stacked + flash)
    │   ├── Watermark.lua       # Live FPS/Ping pixel HUD bar
    │   ├── KeybindList.lua     # Draggable active keybind HUD overlay
    │   ├── Dialog.lua          # Modal dialog overlay with backdrop dim & Escape dismiss
    │   └── Window.lua          # Browser-tabbed window, sub-tabs, controls, and overlay popups
    └── Features/
        ├── Aiming.lua          # Ryn.Aiming (Camera, Mouse, Silent, Flick, Bezier + FOV/prediction)
        ├── WeaponVisuals.lua   # Ryn.WeaponVisuals (CleanMode hairline 3D raycast, BillboardGui distance, shot tracers)
        ├── Visuals.lua         # Ryn.Visuals (Box/Name/Health/Tracers/Skeleton/Chams/OOF/World)
        ├── Movement.lua        # Ryn.Movement (WalkSpeed/Fly/Noclip/CS:GO Bhop/Spider/AirSwim/Waypoints)
        ├── Utility.lua         # Ryn.Utility (Hitbox/ServerBrowser/AutoClicker/ChatAlert/GameVolume)
        ├── Builder.lua         # Ryn.Builder (Minecraft-style freebuild, mass build, hotbar tools, undo/redo)
        ├── Arsenal.lua         # Ryn.Arsenal (Game-gated: Weapon mods, HitPart ForceHeadshot, FastProjectiles)
        ├── Rivals.lua          # Ryn.Rivals (Game-gated: HitboxExpander, NoCameraRecoil, TriggerBot, Slide/SlideJump)
        └── SpinAndHide.lua     # Ryn.SpinAndHide (Game-gated: Role/Safety ESP, ShooterAlert, Stamina, AutoInteract)
```

## Potassium Setup

1. **Remote execution (zero local setup)**:
   - Update `RepoOwner`, `RepoName`, and `Branch` in `Loader.lua` (or pass them in the override table).
   - Run `loadstring(game:HttpGet("https://raw.githubusercontent.com/<Owner>/<Repo>/<Branch>/Loader.lua"))()`.
2. **Local workspace execution**:
   - Copy the `Ryn` folder (or `Loader.lua` and `src/`) into your Potassium `workspace` directory.
   - Execute `loadstring(readfile("Loader.lua"))()` or `loadstring(readfile("Ryn/Loader.lua"))()`.
3. **Config persistence**:
   - Saved configs are written to `workspace/RynConfigs/<name>.json` via `writefile`/`readfile`.

## API Summary

| Method | Description |
| :--- | :--- |
| `Ryn:CreateWindow(cfg)` | Creates the main pixel-art browser window (`Title`, `Subtitle`, `Icon`, `Size`, `ToggleKey`, `UrlPrefix`). |
| `Window:AddTab(cfg)` | Adds a closable browser tab button (`Name`, `Icon`, `Closable`); `+` button re-opens closed tabs. |
| `Tab:Close()` / `Tab:Open()` | Closes or re-opens a browser tab dynamically. |
| `Window:AddBookmark(cfg)` | Adds a compact pinned quick-action button in the nav strip (`Name`, `Icon`, `Tooltip`, `Callback`). |
| `Window:Center()` | Centers the window inside the current viewport. |
| `Window:SetTransparency(alpha)` | Proportionally scales transparency across the entire window, borders, controls, text, and 128x128 pixel background (`0..0.88`). |
| `Window:SetToggleKey(keyCode)` | Changes the menu toggle keybind at runtime (default `Enum.KeyCode.Delete`). |
| `Window:SetSize(w, h)` / `Window:ResetLayout()` | Resizes the window (`460x340`–`1100x800`) or resets default size, position, and transparency. |
| `Tab:AddSubTab(cfg)` | Adds a sub-page pill below the breadcrumb bar (`ryn://tab/subtab`) with its own `AddSection`. |
| `Tab:SetBadge(text, colorKey)` | Displays or clears a pixel badge on the browser tab. |
| `Tab:SetDisabled(bool)` | Enables or disables interaction with the browser tab. |
| `Tab:AddSection(cfg)` | Adds a 2-column pixel-bordered groupbox (`Name`, `Side`: `"Left"` or `"Right"`). |
| `Section:AddLabel(text)` | Adds a mutable text label (`:SetText(text)`). |
| `Section:AddDivider()` | Adds a 1px pixel divider line. |
| `Section:AddButton(cfg)` | Adds a clickable pixel button (`Name`, `Tooltip`, `Callback`). |
| `Section:AddToggle(cfg)` | Adds a pixel switch (`Name`, `Flag`, `Default`, `Tooltip`, `Callback`); supports `:AddKeybind(cfg)` and `:AddColorPicker(cfg)`. |
| `Section:AddSlider(cfg)` | Adds a stepped pixel slider with `+/-` nudge buttons and click-to-type input (`Name`, `Flag`, `Min`, `Max`, `Increment`, `Suffix`, `Default`, `Tooltip`, `Callback`). |
| `Section:AddDropdown(cfg)` | Adds a single or multi-select overlay dropdown (`Name`, `Flag`, `Values`, `Multi`, `Default`, `Tooltip`, `Callback`). |
| `Section:AddKeybind(cfg)` | Adds a keyboard keybind picker (`Name`, `Flag`, `Default`, `Tooltip`, `Callback`). |
| `Section:AddInput(cfg)` | Adds a pixel text input (`Name`, `Flag`, `Placeholder`, `Default`, `Tooltip`, `Callback`). |
| `Section:AddColorPicker(cfg)` | Adds an overlay HSV color picker with `[Copy]`, `[Paste]`, and `[Rainbow]` (`Name`, `Flag`, `Default`, `Tooltip`, `Callback`). |
| `Section:AddProgressBar(cfg)` | Adds a stepped pixel progress bar (`:Set(val, max, customLabel)`). |
| `Section:AddStatus(cfg)` | Adds a live status row with colored pixel LED (`:SetStatus(text, type)`). |
| `Section:AddLogBox(cfg)` | Adds a scrollable monospace log box (`:Log(msg, level)`, `:Clear()`). |
| `Ryn:Notify(cfg)` | Displays a bottom-right pixel toast notification (`Title`, `Content`, `Type`, `Duration`); gated by `Ryn.NotificationsEnabled`. |
| `Ryn:ClearNotifications()` | Dismisses all active toast notifications immediately. |
| `Ryn:CreateWatermark(cfg)` | Creates a live FPS/Ping pixel HUD bar (`Title`, `Visible`). |
| `Ryn:CreateKeybindList(cfg)` | Creates a draggable active keybinds HUD overlay (`Title`, `Visible`, `:Update`, `:Refresh`, `:Destroy`). |
| `Ryn:Dialog(cfg)` | Opens a modal overlay with backdrop dim, icon, `Title`, `Content`, `Buttons`, and `Escape` dismiss. |
| `Ryn:SetTheme(name)` | Switches the active theme (`"RynCave"`, `"RynForest"`, `"RynDark"`, `"GameBoy"`, `"Cyberpunk"`, `"Crimson"`, or custom). |
| `Ryn:RegisterTheme(name, palette)` | Registers a custom color palette theme. |
| `Ryn:ExportTheme(name)` | Exports a theme palette table. |
| `Ryn:SaveConfig(folder, name)` | Saves `Ryn.Options` to JSON via executor filesystem APIs. |
| `Ryn:LoadConfig(folder, name)` | Loads `Ryn.Options` from JSON. |
| `Ryn:ListConfigs(folder)` | Lists saved config names in `folder`. |
| `Ryn:DeleteConfig(folder, name)` | Deletes a saved config file from `folder`. |
| `Ryn:SetAutoLoad(folder, name)` | Sets the auto-load config name for `folder`. |
| `Ryn:LoadAutoLoad(folder)` | Loads the configured auto-load config if present. |
| `Ryn.Aiming` | Aimbot module (`Camera`, `Mouse`, `Silent`, `Flick`, `Bezier`, FOV circle, prediction, `Start`/`Stop`/`GetState`). |
| `Ryn.WeaponVisuals` | Clean hairline (`CleanMode`) 3D `Part` + `BillboardGui` weapon raycast distance visualizer, shot tracers, and target highlight. |
| `Ryn.Visuals` | 10 ESP & world features (`BoxEnabled`, `NameEnabled`, `HealthBarEnabled`, `TracerEnabled`, `SkeletonEnabled`, `ChamsEnabled`, `OOFArrowsEnabled`, `FullbrightEnabled`, etc.). |
| `Ryn.Movement` | 10 movement features (`WalkSpeedEnabled`, `JumpPowerEnabled`, `InfiniteJumpEnabled`, `FlyEnabled`, `NoclipEnabled`, `BunnyHopEnabled`, `ClickTPEnabled`, `SpinBotEnabled`, `AntiVoidEnabled`, `GhostMarkerEnabled`). |
| `Ryn.Utility` | Utility & tool/player misc features (`TriggerBotEnabled`, `HitboxEnabled`, `RapidFireEnabled`, `ToolReach`, `AutoUseTool`, `AutoEquipTool`, `FollowPlayer`, `AntiSit`, `WalkFling`, `Spectate`, `TeleportTo`, `AntiAFKEnabled`, `ServerHop`, `Rejoin`, `SetFPSBoost`, `SetLogCallback`). |
| `Ryn.Arsenal` | Game-gated Arsenal weapon & state mods (`NoSpread`, `NoRecoil`, `RapidFire`, `FullAuto`, `InstantReload`, `InstantEquip`, `MultiBullet`, `MaxRange`, `NoSlowdown`, `InfiniteAmmo`, `ThirdPerson`, `BulletType`, `VisualBulletType`, `VisualBulletSpeed`, `RestoreAll`). |
| `Ryn.Rivals` | Game-gated RIVALS server-affecting mods (`ExpandHead`, `HeadScale`, `ExpandBody`, `BodyScale`, `HitboxTransparency`, `NoCameraRecoil`, `TriggerBot`, `TriggerDelayMs`, `AlwaysSprint`, `SlideBoost`, `RestoreAll`). |
| `Ryn.SpinAndHide` | Game-gated Spin and Hide 2D ESP & automation (`ShooterESP`, `SurvivorESP`, `FloorGunESP`, `MedkitAndReviveESP`, `HidingESP`, `InstantInteract`, `AutoDoors`, `AutoRevive`, `AutoMedkit`, `AntiBlind`, `NoGunRecoil`, `NoGunSpread`, `AntiLightsOut`, `GrabNearestGun`, `TeleportNearestMedkit`, `TeleportToShooter`, `TeleportToSurvivor`, `RestoreAll`). |
| `Ryn:Unload()` | Disconnects all tracked listeners and destroys the GUI. |
