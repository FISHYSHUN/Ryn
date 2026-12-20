--[[
    Ryn UI Library - Core Services & Potassium Compatibility
    Handles safe service acquisition (cloneref), GUI parenting (gethui/CoreGui),
    GUI protection (protectgui/syn.protect_gui), filesystem detection, and
    previous instance cleanup via getgenv().__RYN_INSTANCE.
]]

return function(Ryn)
    local function getService(name)
        local svc = game:GetService(name)
        if typeof(cloneref) == "function" then
            local ok, cloned = pcall(cloneref, svc)
            if ok and cloned then
                return cloned
            end
        end
        return svc
    end

    local Players = getService("Players")
    local UserInputService = getService("UserInputService")
    local TweenService = getService("TweenService")
    local RunService = getService("RunService")
    local HttpService = getService("HttpService")
    local CoreGui = getService("CoreGui")
    local Stats = getService("Stats")

    local LocalPlayer = Players.LocalPlayer
    local Mouse = LocalPlayer and LocalPlayer:GetMouse()

    local function getGuiParent()
        if typeof(gethui) == "function" then
            local ok, hui = pcall(gethui)
            if ok and hui then
                return hui
            end
        end
        if CoreGui then
            return CoreGui
        end
        if LocalPlayer then
            return LocalPlayer:WaitForChild("PlayerGui")
        end
        return nil
    end

    local function protectGui(gui)
        if typeof(protectgui) == "function" then
            pcall(protectgui, gui)
        elseif syn and typeof(syn.protect_gui) == "function" then
            pcall(syn.protect_gui, gui)
        end
    end

    local function hasFS()
        return typeof(writefile) == "function"
            and typeof(readfile) == "function"
            and typeof(isfile) == "function"
    end

    -- Clean up any previous Ryn instance on re-execution in Potassium
    if typeof(getgenv) == "function" then
        local env = getgenv()
        if env and env.__RYN_INSTANCE and typeof(env.__RYN_INSTANCE.Unload) == "function" then
            pcall(function()
                env.__RYN_INSTANCE:Unload()
            end)
        end
        if env then
            env.__RYN_INSTANCE = Ryn
        end
    end

    Ryn._Services = {
        Players = Players,
        UserInputService = UserInputService,
        TweenService = TweenService,
        RunService = RunService,
        HttpService = HttpService,
        CoreGui = CoreGui,
        Stats = Stats,
        LocalPlayer = LocalPlayer,
        Mouse = Mouse,
        getService = getService,
        getGuiParent = getGuiParent,
        protectGui = protectGui,
        hasFS = hasFS,
    }

    return Ryn._Services
end
