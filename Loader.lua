--[[
    Ryn UI Library — Potassium Primary Loader
    Fetches modular Ryn Luau files from GitHub (with multi-method HTTP fallback
    and optional local readfile fallback), caches compiled modules, executes
    them in dependency order, and returns Ryn.

    Usage (GitHub):
        local Ryn = loadstring(game:HttpGet(
            "https://raw.githubusercontent.com/FISHYSHUN/Ryn/main/Loader.lua"
        ))()

    Usage (GitHub with Demo showcase):
        loadstring(game:HttpGet(
            "https://raw.githubusercontent.com/FISHYSHUN/Ryn/main/Loader.lua"
        ))({ Demo = true })

    Usage (GitHub with runtime overrides):
        local Ryn = loadstring(game:HttpGet(
            "https://raw.githubusercontent.com/FISHYSHUN/Ryn/main/Loader.lua"
        ))({
            RepoOwner = "FISHYSHUN",
            RepoName = "Ryn",
            Branch = "main",
            PreferLocal = false,
            Demo = false,
        })

    Usage (Local Potassium workspace):
        local Ryn = loadstring(readfile("Loader.lua"))({ PreferLocal = true })
]]

local Overrides = ...
if type(Overrides) ~= "table" and type(getgenv) == "function" then
    local g = getgenv()
    if type(g) == "table" and type(g.RynConfig) == "table" then
        Overrides = g.RynConfig
    end
end

local Config = {
    RepoOwner = "FISHYSHUN",
    RepoName = "Ryn",
    Branch = "main", -- Use "Latest" to auto-resolve latest main commit SHA (uncached)
    PreferLocal = false, -- Set true to check local workspace via isfile/readfile before GitHub
    UseCache = true,     -- Caches compiled module factories in memory
    Demo = false,        -- Set true to automatically fetch and run examples/Example.lua
    QueueOnTeleport = true, -- Automatically re-run Ryn when teleported (matchmaking, server hop, etc.)
}

if game and not game:IsLoaded() then
    pcall(function() game.Loaded:Wait() end)
end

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

local ModuleCache = {}

local function failWithWarn(message)
    local formatted = "[Ryn Loader] " .. tostring(message)
    if typeof(warn) == "function" then
        warn(formatted)
    end
    error(formatted, 2)
end

local CacheBuster = tostring(os.time())

local function buildRawUrl(path)
    return string.format(
        "https://raw.githubusercontent.com/%s/%s/%s/%s?t=%s",
        Config.RepoOwner,
        Config.RepoName,
        Config.Branch,
        path,
        CacheBuster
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

local function isValidBody(body)
    return type(body) == "string" and #body > 0 and body:sub(1, 14) ~= "404: Not Found"
end

local function tryHttpGetUrl(url)
    local errors = {}

    -- 1. game:HttpGet / game:HttpGetAsync
    if game ~= nil then
        local methods = { "HttpGet", "HttpGetAsync" }
        for _, methodName in ipairs(methods) do
            local fn = game[methodName]
            if type(fn) == "function" then
                local ok, response = pcall(fn, game, url)
                if ok and isValidBody(response) then
                    return true, response
                end
                table.insert(errors, methodName .. ": " .. tostring(ok and "empty/404 response" or response))
            end
        end
    end

    -- 2. Executor HTTP request functions (request, http_request, syn.request, http.request)
    local requestProviders = {
        { name = "request", fn = typeof(request) == "function" and request or nil },
        { name = "http_request", fn = typeof(http_request) == "function" and http_request or nil },
        { name = "syn.request", fn = (type(syn) == "table" and type(syn.request) == "function") and syn.request or nil },
        { name = "http.request", fn = (type(http) == "table" and type(http.request) == "function") and http.request or nil },
    }

    for _, provider in ipairs(requestProviders) do
        if provider.fn then
            local ok, res = pcall(provider.fn, {
                Url = url,
                Method = "GET",
            })
            if ok and type(res) == "table" then
                local statusOk = (res.StatusCode == nil) or (res.StatusCode >= 200 and res.StatusCode < 300)
                if statusOk and isValidBody(res.Body) then
                    return true, res.Body
                end
                table.insert(errors, provider.name .. ": HTTP " .. tostring(res.StatusCode or "invalid body"))
            else
                table.insert(errors, provider.name .. ": " .. tostring(res))
            end
        end
    end

    if #errors == 0 then
        return false, "No supported HTTP client found for " .. url
    end
    return false, "All HTTP methods failed for " .. url .. " (" .. table.concat(errors, "; ") .. ")"
end

local function tryHttpGet(path)
    return tryHttpGetUrl(buildRawUrl(path))
end

local RequestedBranch = Config.Branch

if string.lower(tostring(Config.Branch or "")) == "latest" then
    Config.UseCache = false
    local apiUrl = string.format(
        "https://api.github.com/repos/%s/%s/commits/main?t=%s",
        Config.RepoOwner,
        Config.RepoName,
        CacheBuster
    )
    local okApi, apiBody = tryHttpGetUrl(apiUrl)
    local sha = okApi and type(apiBody) == "string" and apiBody:match('"sha"%s*:%s*"([0-9a-f]+)"')
    Config.Branch = sha or "main"
end

local PrefetchedSources = {}

local function fetchSource(path)
    if PrefetchedSources[path] ~= nil then
        return PrefetchedSources[path]
    end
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

    failWithWarn("Failed to fetch '" .. path .. "': " .. tostring(httpResult))
end

-- Parallel prefetch all required modules in 1 network wave for fast boot
do
    local toFetch = { "src/init.lua" }
    for _, p in ipairs(MODULE_ORDER) do
        table.insert(toFetch, p)
    end
    local gid = game and game.GameId or 0
    local pid = game and game.PlaceId or 0
    for _, gm in ipairs(GAME_MODULES) do
        if (gm.GameIds and gm.GameIds[gid]) or (gm.PlaceIds and gm.PlaceIds[pid]) then
            table.insert(toFetch, gm.Path)
            break
        end
    end
    if Config.Demo then
        table.insert(toFetch, "examples/Example.lua")
    end

    if not Config.PreferLocal and typeof(task) == "table" and typeof(task.spawn) == "function" then
        local remaining = #toFetch
        for _, p in ipairs(toFetch) do
            task.spawn(function()
                local ok, src = pcall(fetchSource, p)
                if ok and type(src) == "string" then
                    PrefetchedSources[p] = src
                end
                remaining = remaining - 1
            end)
        end
        local waitStart = os.clock()
        while remaining > 0 and (os.clock() - waitStart) < 12 do
            task.wait()
        end
    end
end

local function loadModule(path)
    if Config.UseCache and ModuleCache[path] ~= nil then
        return ModuleCache[path]
    end

    local source = fetchSource(path)
    local chunk, compileErr = loadstring(source, "@" .. path)
    if not chunk then
        failWithWarn("Compile error in '" .. path .. "': " .. tostring(compileErr))
    end

    local ok, factory = pcall(chunk)
    if not ok then
        failWithWarn("Runtime error in '" .. path .. "': " .. tostring(factory))
    end
    if type(factory) ~= "function" then
        failWithWarn("Module '" .. path .. "' must return a factory function(Ryn)")
    end

    if Config.UseCache then
        ModuleCache[path] = factory
    end

    return factory
end

local initSource = fetchSource("src/init.lua")
local initChunk, initErr = loadstring(initSource, "@src/init.lua")
if not initChunk then
    failWithWarn("Compile error in 'src/init.lua': " .. tostring(initErr))
end

local okInit, Ryn = pcall(initChunk, loadModule)
if not okInit then
    failWithWarn("Runtime error in 'src/init.lua': " .. tostring(Ryn))
end

if Config.Demo then
    local demoSource = fetchSource("examples/Example.lua")
    local demoChunk, demoCompileErr = loadstring(demoSource, "@examples/Example.lua")
    if not demoChunk then
        failWithWarn("Compile error in 'examples/Example.lua': " .. tostring(demoCompileErr))
    end

    local okDemo, demoRunErr = pcall(demoChunk, Ryn)
    if not okDemo then
        failWithWarn("Runtime error in 'examples/Example.lua': " .. tostring(demoRunErr))
    end
end

if Config.QueueOnTeleport then
    local queueFn = (typeof(queue_on_teleport) == "function" and queue_on_teleport)
        or (typeof(queueonteleport) == "function" and queueonteleport)
        or (type(syn) == "table" and typeof(syn.queue_on_teleport) == "function" and syn.queue_on_teleport)
        or (type(fluxus) == "table" and typeof(fluxus.queue_on_teleport) == "function" and fluxus.queue_on_teleport)

    if queueFn and game then
        local okPlr, Players = pcall(function() return game:GetService("Players") end)
        local lp = okPlr and Players and Players.LocalPlayer
        if lp then
            if typeof(getgenv) == "function" then
                local g = getgenv()
                if g and g.__RYN_TELEPORT_CONN then
                    pcall(function() g.__RYN_TELEPORT_CONN:Disconnect() end)
                end
            end
            local queued = false
            local tpConn = lp.OnTeleport:Connect(function(state)
                if queued or state ~= Enum.TeleportState.Started then return end
                queued = true
                local branchArg = tostring(RequestedBranch or Config.Branch or "main")
                local loaderUrl = string.format(
                    "https://raw.githubusercontent.com/%s/%s/%s/Loader.lua",
                    Config.RepoOwner,
                    Config.RepoName,
                    (string.lower(branchArg) == "latest") and "main" or branchArg
                )
                local payload = string.format(
                    'task.spawn(function() if game and not game:IsLoaded() then pcall(function() game.Loaded:Wait() end) end; task.wait(2.5); loadstring(game:HttpGet(%q))({ RepoOwner = %q, RepoName = %q, Branch = %q, PreferLocal = %s, Demo = %s, QueueOnTeleport = true }) end)',
                    loaderUrl,
                    Config.RepoOwner,
                    Config.RepoName,
                    branchArg,
                    tostring(Config.PreferLocal),
                    tostring(Config.Demo)
                )
                pcall(queueFn, payload)
            end)
            if typeof(getgenv) == "function" then
                local g = getgenv()
                if g then g.__RYN_TELEPORT_CONN = tpConn end
            end
        end
    end
end

return Ryn
