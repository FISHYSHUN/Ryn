--[[
    Ryn UI Library — Potassium Primary Loader
    Fetches modular Ryn Luau files from GitHub (with optional local readfile fallback),
    caches compiled modules, executes them in dependency order, and returns Ryn.

    Usage (GitHub):
        local Ryn = loadstring(game:HttpGet(
            "https://raw.githubusercontent.com/YOUR_GITHUB_USER/Ryn/main/Loader.lua"
        ))()

    Usage (GitHub with runtime overrides):
        local Ryn = loadstring(game:HttpGet(
            "https://raw.githubusercontent.com/YOUR_GITHUB_USER/Ryn/main/Loader.lua"
        ))({
            RepoOwner = "YOUR_GITHUB_USER",
            RepoName = "Ryn",
            Branch = "main",
            PreferLocal = false,
        })

    Usage (Local Potassium workspace):
        local Ryn = loadstring(readfile("Loader.lua"))()
]]

local Overrides = ...

local Config = {
    RepoOwner = "YOUR_GITHUB_USER",
    RepoName = "Ryn",
    Branch = "main",
    PreferLocal = true, -- Checks local workspace via isfile/readfile before fetching from GitHub
    UseCache = true,    -- Caches compiled module factories in memory
}

if type(Overrides) == "table" then
    for key, value in pairs(Overrides) do
        if Config[key] ~= nil and type(value) == type(Config[key]) then
            Config[key] = value
        end
    end
end

local MODULE_ORDER = {
    "src/Core/Services.lua",
    "src/Core/Utils.lua",
    "src/Core/Theme.lua",
    "src/Core/PixelArt.lua",
    "src/Core/Config.lua",
    "src/UI/Notifications.lua",
    "src/UI/Watermark.lua",
    "src/UI/Window.lua",
}

local ModuleCache = {}

local function buildRawUrl(path)
    return string.format(
        "https://raw.githubusercontent.com/%s/%s/%s/%s",
        Config.RepoOwner,
        Config.RepoName,
        Config.Branch,
        path
    )
end

local function tryReadLocal(path)
    if typeof(isfile) ~= "function" or typeof(readfile) ~= "function" then
        return false, nil
    end

    local candidates = {
        path,
        Config.RepoName .. "/" .. path,
    }

    for _, candidate in ipairs(candidates) do
        local okExists, exists = pcall(isfile, candidate)
        if okExists and exists then
            local okRead, content = pcall(readfile, candidate)
            if okRead and type(content) == "string" and #content > 0 then
                return true, content
            end
        end
    end

    return false, nil
end

local function tryHttpGet(path)
    local url = buildRawUrl(path)
    local ok, response = pcall(function()
        return game:HttpGet(url)
    end)

    if not ok then
        return false, "HttpGet failed for " .. url .. ": " .. tostring(response)
    end
    if type(response) ~= "string" or #response == 0 then
        return false, "Empty response from " .. url
    end
    if response:sub(1, 14) == "404: Not Found" then
        return false, "404 Not Found at " .. url
    end

    return true, response
end

local function fetchSource(path)
    if Config.PreferLocal then
        local localOk, localSource = tryReadLocal(path)
        if localOk then
            return localSource
        end
    end

    local httpOk, httpResult = tryHttpGet(path)
    if httpOk then
        return httpResult
    end

    if not Config.PreferLocal then
        local localOk, localSource = tryReadLocal(path)
        if localOk then
            return localSource
        end
    end

    error("[Ryn Loader] Failed to fetch '" .. path .. "' (" .. tostring(httpResult) .. ")")
end

local function loadModule(path)
    if Config.UseCache and ModuleCache[path] ~= nil then
        return ModuleCache[path]
    end

    local source = fetchSource(path)
    local chunk, compileErr = loadstring(source, "@" .. path)
    if not chunk then
        error("[Ryn Loader] Compile error in '" .. path .. "': " .. tostring(compileErr))
    end

    local ok, factory = pcall(chunk)
    if not ok then
        error("[Ryn Loader] Runtime error in '" .. path .. "': " .. tostring(factory))
    end
    if type(factory) ~= "function" then
        error("[Ryn Loader] Module '" .. path .. "' must return a factory function(Ryn)")
    end

    if Config.UseCache then
        ModuleCache[path] = factory
    end

    return factory
end

local Ryn = {
    Version = "1.0.0",
    Flags = {},
    Options = {},
    Themes = {},
    ActiveTheme = "RynDark",
    Windows = {},
    Icons = {},
    _Connections = {},
    _ThemeListeners = {},
    _Services = {},
    _Internal = {},
    _Unloaded = false,
}

for _, modulePath in ipairs(MODULE_ORDER) do
    local factory = loadModule(modulePath)
    factory(Ryn)
end

return Ryn
