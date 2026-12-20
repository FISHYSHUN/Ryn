--[[
    Ryn UI Library - Arsenal Game Feature Module (Ryn.Arsenal)
    Tailored to ReplicatedStorage.Weapons Value objects and
    ReplicatedFirst.Client.Utility.State.
    Backs up original ValueBase properties before modifying so
    disabling any mod or calling RestoreAll() / Destroy() restores cleanly.
]]

return function(Ryn)
    local Services = Ryn._Services
    local RunService = Services.RunService
    local ReplicatedStorage = Services.getService("ReplicatedStorage")
    local ReplicatedFirst = Services.getService("ReplicatedFirst")
    local track = Ryn._Internal.track
    local RootGui = Ryn._Internal.RootGui

    local Arsenal = {}
    local connections = {}

    local function trackLocal(conn)
        if conn then
            table.insert(connections, conn)
            track(conn)
        end
        return conn
    end

    local Config = {
        NoSpread = false,
        NoRecoil = false,
        RapidFire = false,
        FireRateValue = 0.02,
        FullAuto = false,
        InstantReload = false,
        InstantEquip = false,
        MultiBullet = false,
        BulletsCount = 3,
        MaxRange = false,
        NoSlowdown = false,
        InfiniteAmmo = false,
        ThirdPerson = false,
    }

    Arsenal.Config = Config

    local backups = {} -- [ValueBase] = originalValue
    local cachedState = nil
    local stateChecked = false
    local origThirdPerson = nil
    local thirdPersonModified = false
    local running = true

    local function getWeaponsFolder()
        if not ReplicatedStorage then return nil end
        return ReplicatedStorage:FindFirstChild("Weapons")
    end

    local function getClientState()
        if cachedState then
            return cachedState
        end
        if stateChecked then
            return nil
        end
        stateChecked = true
        if not ReplicatedFirst then return nil end
        local client = ReplicatedFirst:FindFirstChild("Client")
        local utility = client and client:FindFirstChild("Utility")
        local stateMod = utility and utility:FindFirstChild("State")
        if stateMod and stateMod:IsA("ModuleScript") then
            local ok, res = pcall(require, stateMod)
            if ok and type(res) == "table" then
                cachedState = res
            end
        end
        return cachedState
    end

    local function setVal(valObj, enabled, newValue)
        if not valObj or not valObj.Parent then return end
        if enabled then
            if backups[valObj] == nil then
                backups[valObj] = valObj.Value
            end
            pcall(function()
                valObj.Value = newValue
            end)
        elseif backups[valObj] ~= nil then
            local orig = backups[valObj]
            pcall(function()
                valObj.Value = orig
            end)
            backups[valObj] = nil
        end
    end

    function Arsenal:Apply()
        local weapons = getWeaponsFolder()
        if weapons then
            for _, weapon in ipairs(weapons:GetChildren()) do
                for _, desc in ipairs(weapon:GetDescendants()) do
                    if desc:IsA("ValueBase") then
                        local name = desc.Name
                        if name == "Spread" then
                            setVal(desc, Config.NoSpread, 0)
                        elseif name == "RecoilControl" then
                            setVal(desc, Config.NoRecoil, 0)
                        elseif name == "FireRate" then
                            setVal(desc, Config.RapidFire, Config.FireRateValue)
                        elseif name == "Auto" then
                            setVal(desc, Config.FullAuto, true)
                        elseif name == "ReloadTime" then
                            setVal(desc, Config.InstantReload, 0.01)
                        elseif name == "EquipTime" then
                            setVal(desc, Config.InstantEquip, 0.01)
                        elseif name == "Bullets" then
                            setVal(desc, Config.MultiBullet, Config.BulletsCount)
                        elseif name == "Range" then
                            setVal(desc, Config.MaxRange, 9999)
                        elseif name == "Speed%" then
                            setVal(desc, Config.NoSlowdown, 100)
                        end
                    end
                end
            end
        end

        local state = getClientState()
        if state then
            if Config.ThirdPerson then
                if not thirdPersonModified then
                    origThirdPerson = state.thirdperson
                    thirdPersonModified = true
                end
                state.thirdperson = true
            elseif thirdPersonModified then
                state.thirdperson = origThirdPerson
                thirdPersonModified = false
            end
        end

        return self
    end

    function Arsenal:Set(keyOrTable, value)
        if type(keyOrTable) == "table" then
            for k, v in pairs(keyOrTable) do
                if Config[k] ~= nil then
                    Config[k] = v
                end
            end
        elseif type(keyOrTable) == "string" and Config[keyOrTable] ~= nil then
            Config[keyOrTable] = value
        end
        return self:Apply()
    end

    function Arsenal:RestoreAll()
        for valObj, orig in pairs(backups) do
            if valObj and valObj.Parent then
                pcall(function()
                    valObj.Value = orig
                end)
            end
        end
        table.clear(backups)

        local state = getClientState()
        if state and thirdPersonModified then
            state.thirdperson = origThirdPerson
            thirdPersonModified = false
        end
        return self
    end

    function Arsenal:Start()
        running = true
        self:Apply()
        return self
    end

    function Arsenal:Stop()
        running = false
        return self
    end

    trackLocal(RunService.Heartbeat:Connect(function()
        if Ryn._Unloaded then
            Arsenal:Destroy()
            return
        end
        if not running then return end

        local state = getClientState()
        if not state then return end

        if Config.NoSpread and state.currentspread ~= nil then
            state.currentspread = 0
        end

        if Config.InfiniteAmmo then
            if state.ammocount ~= nil then
                state.ammocount = state.maxammo or 999
            end
            if state.ammo2count ~= nil then
                state.ammo2count = state.maxammo2 or 999
            end
            if state.overheat ~= nil then
                state.overheat = 0
            end
        end

        if Config.ThirdPerson then
            if not thirdPersonModified then
                origThirdPerson = state.thirdperson
                thirdPersonModified = true
            end
            state.thirdperson = true
        end
    end))

    if RootGui then
        trackLocal(RootGui.Destroying:Connect(function()
            Arsenal:Destroy()
        end))
    end

    function Arsenal:Destroy()
        running = false
        for _, conn in ipairs(connections) do
            pcall(function() conn:Disconnect() end)
        end
        table.clear(connections)
        self:RestoreAll()
    end

    Ryn.Arsenal = Arsenal
    return Arsenal
end
