--[[
    Ryn UI Library (v1.0.0) - Modular Entrypoint
    Assembles Ryn from src/ modules in dependency order.

    Usage:
      1. Direct local execution (Potassium workspace):
         local Ryn = loadstring(readfile("src/init.lua"))()
      2. Custom module loader (e.g. from Loader.lua):
         local Ryn = loadstring(source)(function(path) ... return fn end)
]]

local customLoader = ...

local Ryn = {
    Version = "1.0.0",
    Flags = {},
    Options = {},
    Themes = {},
    ActiveTheme = "RynCave",
    Windows = {},
    Icons = {},
    _Connections = {},
    _ThemeListeners = {},
    _Services = {},
    _Internal = {},
    _Unloaded = false,
}

local MODULE_ORDER = {
    "src/Core/Services.lua",
    "src/Core/Utils.lua",
    "src/Core/Theme.lua",
    "src/Core/PixelArt.lua",
    "src/Core/Config.lua",
    "src/UI/Notifications.lua",
    "src/UI/Watermark.lua",
    "src/UI/KeybindList.lua",
    "src/UI/TargetCard.lua",
    "src/UI/Dialog.lua",
    "src/UI/Window.lua",
    "src/Features/Aiming.lua",
    "src/Features/WeaponVisuals.lua",
    "src/Features/Visuals.lua",
    "src/Features/Movement.lua",
    "src/Features/Utility.lua",
    "src/Features/Builder.lua",
}

local GAME_MODULES = {
    {
        Path = "src/Features/Arsenal.lua",
        Name = "Arsenal",
        GameIds = { [111958650] = true },
        PlaceIds = { [286090429] = true },
    },
    {
        Path = "src/Features/Rivals.lua",
        Name = "Rivals",
        GameIds = { [6035872082] = true },
        PlaceIds = { [17625359962] = true },
    },
    {
        Path = "src/Features/SpinAndHide.lua",
        Name = "SpinAndHide",
        GameIds = { [10775439496] = true },
        PlaceIds = { [122378709558996] = true },
    },
    {
        Path = "src/Features/TowersOfFortune.lua",
        Name = "TowersOfFortune",
        GameIds = { [10773001670] = true },
        PlaceIds = { [108114331578868] = true },
    },
}

local function defaultLocalLoader(path)
    if typeof(isfile) ~= "function" or typeof(readfile) ~= "function" then
        error("[Ryn] No module loader provided and filesystem API is unavailable for: " .. path)
    end
    local resolved = path
    if not isfile(resolved) and isfile("Ryn/" .. path) then
        resolved = "Ryn/" .. path
    end
    if not isfile(resolved) then
        error("[Ryn] Missing module file: " .. path)
    end
    local chunk, err = loadstring(readfile(resolved), "@" .. resolved)
    if not chunk then
        error("[Ryn] Failed to compile " .. resolved .. ": " .. tostring(err))
    end
    local ok, result = pcall(chunk)
    if not ok then
        error("[Ryn] Failed to execute " .. resolved .. ": " .. tostring(result))
    end
    return result
end

local loadModule = type(customLoader) == "function" and customLoader or defaultLocalLoader

for _, modulePath in ipairs(MODULE_ORDER) do
    local factory = loadModule(modulePath)
    if type(factory) ~= "function" then
        error("[Ryn] Module '" .. modulePath .. "' must return a factory function(Ryn)")
    end
    factory(Ryn)
end

if game and not game:IsLoaded() then
    pcall(function() game.Loaded:Wait() end)
end

local currentGameId = game and game.GameId or 0
local currentPlaceId = game and game.PlaceId or 0
for _, mod in ipairs(GAME_MODULES) do
    if (mod.GameIds and mod.GameIds[currentGameId]) or (mod.PlaceIds and mod.PlaceIds[currentPlaceId]) then
        Ryn.ActiveGame = mod.Name
        local factory = loadModule(mod.Path)
        if type(factory) ~= "function" then
            error("[Ryn] Game module '" .. mod.Path .. "' must return a factory function(Ryn)")
        end
        factory(Ryn)
        break
    end
end

return Ryn
