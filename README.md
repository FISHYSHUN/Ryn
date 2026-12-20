# Ryn UI Library

A pixel-art, browser-tabbed Roblox Luau UI library designed for client-side execution in **Potassium** (and compatible Luau executors), inspired by the API conventions of [Eazvy/UILibs](https://github.com/Eazvy/UILibs).

## Highlights

- **Procedural 8x8 Pixel-Art Icons**: Built-in bitmap renderer draws crisp pixel icons (`Home`, `Combat`, `Visuals`, `Player`, `Settings`, `Config`, `Palette`, `Terminal`, `Shield`, etc.) with zero external `rbxassetid://` dependencies.
- **Browser-Style Tab Bar (No Search Bar)**: Top horizontal tab strip opens menu sections cleanly like browser tabs, paired with a `ryn://<section>` breadcrumb bar.
- **Sharp Pixel Bevels**: Double-bordered `0px`-radius pixel frames with built-in live theme switching (`RynDark`, `GameBoy`, `Cyberpunk`, `Crimson`).
- **Overlay Popups**: Dropdowns and HSV ColorPickers render in a top-level `OverlayLayer` so they never clip inside scrolling sections.
- **Potassium Ready**: Uses `cloneref`, `gethui()`, `protectgui`, `getgenv().__RYN_INSTANCE` auto-cleanup on re-execute, and `writefile`/`readfile` JSON config persistence.

## Quick Start

### Option 1: GitHub Loader (`Loader.lua` — Recommended)

```lua
local Ryn = loadstring(game:HttpGet(
    "https://raw.githubusercontent.com/YOUR_GITHUB_USER/Ryn/main/Loader.lua"
))()

local Window = Ryn:CreateWindow({
    Title = "RYN",
    Subtitle = "v" .. Ryn.Version,
    ToggleKey = Enum.KeyCode.RightShift,
})

local MainTab = Window:AddTab({ Name = "Home", Icon = "Home" })
local Sec = MainTab:AddSection({ Name = "General", Side = "Left" })

Sec:AddToggle({
    Name = "Example Toggle",
    Flag = "ExampleToggle",
    Default = false,
    Callback = function(state)
        print("Toggle:", state)
    end,
})
```

You can also pass runtime overrides to `Loader.lua` without editing the file:

```lua
local Ryn = loadstring(game:HttpGet(
    "https://raw.githubusercontent.com/YOUR_GITHUB_USER/Ryn/main/Loader.lua"
))({
    RepoOwner = "YOUR_GITHUB_USER",
    RepoName = "Ryn",
    Branch = "main",
    PreferLocal = false,
})
```

### Option 2: Local Potassium Workspace

```lua
-- Uses Loader.lua (checks local workspace files first, falls back to GitHub)
local Ryn = loadstring(readfile("Loader.lua"))()

-- Or load directly via init.lua when all src/ files are in your workspace
local Ryn = loadstring(readfile("init.lua"))()
```

See [Example.lua](Example.lua) for a full demonstration of every control, watermark, notification, theme switcher, and config manager.

## Modular Project Layout

```text
Ryn/
├── Loader.lua                  # Primary Potassium GitHub/local loader with caching & pcall
├── init.lua                    # Local modular entrypoint (assembles Ryn in dependency order)
├── Example.lua                 # Full feature showcase script
├── Ryn.lua                     # Legacy single-file monolith (preserved for reference)
└── src/
    ├── Core/
    │   ├── Services.lua        # cloneref service wrappers, gethui/protectgui, instance cleanup
    │   ├── Utils.lua           # Signal tracking, UI helpers, pixel borders, dragging
    │   ├── Theme.lua           # Built-in themes (RynDark, GameBoy, Cyberpunk, Crimson) & live listeners
    │   ├── PixelArt.lua        # Procedural 8x8 bitmap icon renderer
    │   └── Config.lua          # JSON config persistence (SaveConfig / LoadConfig)
    └── UI/
        ├── Notifications.lua   # Bottom-right pixel toast notifications
        ├── Watermark.lua       # Live FPS/Ping pixel HUD bar
        └── Window.lua          # Browser-tabbed window, sections, controls, and overlay popups
```

## Potassium Setup

1. **Remote execution (zero local setup)**:
   - Update `RepoOwner`, `RepoName`, and `Branch` in `Loader.lua` (or pass them in the override table).
   - Run `loadstring(game:HttpGet("https://raw.githubusercontent.com/<Owner>/<Repo>/<Branch>/Loader.lua"))()`.
2. **Local workspace execution**:
   - Copy the `Ryn` folder (or `Loader.lua`, `init.lua`, and `src/`) into your Potassium `workspace` directory.
   - Execute `loadstring(readfile("Loader.lua"))()` or `loadstring(readfile("Ryn/Loader.lua"))()`.
3. **Config persistence**:
   - Saved configs are written to `workspace/RynConfigs/<name>.json` via `writefile`/`readfile`.

## API Summary

| Method | Description |
| :--- | :--- |
| `Ryn:CreateWindow(cfg)` | Creates the main pixel-art browser window (`Title`, `Subtitle`, `Icon`, `Size`, `ToggleKey`, `UrlPrefix`). |
| `Window:AddTab(cfg)` | Adds a browser tab button with a pixel icon (`Name`, `Icon`). |
| `Tab:AddSection(cfg)` | Adds a 2-column pixel-bordered groupbox (`Name`, `Side`: `"Left"` or `"Right"`). |
| `Section:AddLabel(text)` | Adds a mutable text label (`:SetText(text)`). |
| `Section:AddDivider()` | Adds a 1px pixel divider line. |
| `Section:AddButton(cfg)` | Adds a clickable pixel button (`Name`, `Callback`). |
| `Section:AddToggle(cfg)` | Adds a pixel switch (`Name`, `Flag`, `Default`, `Callback`). |
| `Section:AddSlider(cfg)` | Adds a stepped pixel slider (`Name`, `Flag`, `Min`, `Max`, `Increment`, `Suffix`, `Default`, `Callback`). |
| `Section:AddDropdown(cfg)` | Adds a single or multi-select overlay dropdown (`Name`, `Flag`, `Values`, `Multi`, `Default`, `Callback`). |
| `Section:AddKeybind(cfg)` | Adds a keyboard keybind picker (`Name`, `Flag`, `Default`, `Callback`). |
| `Section:AddInput(cfg)` | Adds a pixel text input (`Name`, `Flag`, `Placeholder`, `Default`, `Callback`). |
| `Section:AddColorPicker(cfg)` | Adds an overlay HSV color picker (`Name`, `Flag`, `Default`, `Callback`). |
| `Ryn:Notify(cfg)` | Displays a bottom-right pixel toast notification (`Title`, `Content`, `Type`, `Duration`). |
| `Ryn:CreateWatermark(cfg)` | Creates a live FPS/Ping pixel HUD bar (`Title`, `Visible`). |
| `Ryn:SetTheme(name)` | Switches the active theme (`"RynDark"`, `"GameBoy"`, `"Cyberpunk"`, `"Crimson"`). |
| `Ryn:SaveConfig(folder, name)` | Saves `Ryn.Options` to JSON via executor filesystem APIs. |
| `Ryn:LoadConfig(folder, name)` | Loads `Ryn.Options` from JSON. |
| `Ryn:Unload()` | Disconnects all tracked listeners and destroys the GUI. |
