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

    local function sweepOrphanedVisuals()
        -- Remove any leftover Ryn ScreenGuis in gethui / CoreGui / PlayerGui
        local guiRoots = {}
        local hui = getGuiParent()
        if hui then table.insert(guiRoots, hui) end
        if CoreGui and CoreGui ~= hui then table.insert(guiRoots, CoreGui) end
        local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
        if pg and pg ~= hui then table.insert(guiRoots, pg) end

        for _, root in ipairs(guiRoots) do
            for _, child in ipairs(root:GetChildren()) do
                if child:IsA("ScreenGui") and string.sub(child.Name, 1, 11) == "RynPixelUI_" then
                    pcall(function() child:Destroy() end)
                end
            end
        end

        -- Remove any leftover Drawing objects from previous Ryn runs
        if typeof(getgenv) == "function" then
            local env = getgenv()
            if env and type(env.__RYN_DRAWINGS) == "table" then
                for _, d in ipairs(env.__RYN_DRAWINGS) do
                    pcall(function()
                        d.Visible = false
                        d:Remove()
                    end)
                end
                table.clear(env.__RYN_DRAWINGS)
            end
        end

        -- Remove any leftover 3D/world visuals added by Ryn in CurrentCamera or Workspace
        local cam = workspace.CurrentCamera
        if cam then
            for _, child in ipairs(cam:GetChildren()) do
                if child.Name == "RynWeaponVisuals3D" or child.Name == "RynArsenalVisuals" or string.sub(child.Name, 1, 3) == "Ryn" then
                    pcall(function() child:Destroy() end)
                end
            end
        end

        for _, child in ipairs(workspace:GetChildren()) do
            if string.sub(child.Name, 1, 3) == "Ryn" then
                pcall(function() child:Destroy() end)
            end
        end
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr.Character then
                for _, c in ipairs(plr.Character:GetDescendants()) do
                    if string.sub(c.Name, 1, 3) == "Ryn" then
                        pcall(function() c:Destroy() end)
                    end
                end
            end
        end
    end

    -- Clean up any previous Ryn instance & orphaned visuals on re-execution in Potassium
    if typeof(getgenv) == "function" then
        local env = getgenv()
        if env and env.__RYN_INSTANCE and typeof(env.__RYN_INSTANCE.Unload) == "function" then
            pcall(function()
                env.__RYN_INSTANCE:Unload()
            end)
        end
        pcall(sweepOrphanedVisuals)
        if env then
            env.__RYN_INSTANCE = Ryn
        end
    else
        pcall(sweepOrphanedVisuals)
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
