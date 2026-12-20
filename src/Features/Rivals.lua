--[[
    Ryn UI Library - RIVALS Game Feature Module (Ryn.Rivals)
    Tailored to ReplicatedStorage.Modules.ItemLibrary.Items.
    Backs up original item fields before mutating so disabling any mod
    or calling RestoreAll() / Destroy() restores original stats cleanly.
]]

return function(Ryn)
    local Services = Ryn._Services
    local ReplicatedStorage = Services.getService("ReplicatedStorage")
    local track = Ryn._Internal.track
    local RootGui = Ryn._Internal.RootGui

    local Rivals = {}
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
        RapidFireRate = 0.25, -- multiplier on ShootCooldown
        MultiPellet = false,
        PelletCount = 6,
        PierceAndBounce = false,
        RaycastPierceCount = 3,
        RaycastBounceCount = 2,
        FlatProjectiles = false,
        ProjectileSpeedMult = 2.0,
        InstantADS = false,
        AimSpeedBoost = 99,
        NoSlowdown = false,
    }

    Rivals.Config = Config

    local backups = {} -- [itemTable] = { [field] = origValue }
    local cachedLibrary = nil
    local libraryChecked = false

    local function getItemLibrary()
        if cachedLibrary then
            return cachedLibrary
        end
        if libraryChecked then
            return nil
        end
        libraryChecked = true
        if not ReplicatedStorage then return nil end
        local modules = ReplicatedStorage:FindFirstChild("Modules")
        local libMod = modules and modules:FindFirstChild("ItemLibrary")
        if libMod and libMod:IsA("ModuleScript") then
            local ok, res = pcall(require, libMod)
            if ok and type(res) == "table" then
                cachedLibrary = res
            end
        end
        return cachedLibrary
    end

    local function setField(itemTbl, field, enabled, newValue)
        if type(itemTbl) ~= "table" or itemTbl[field] == nil then
            return
        end
        local b = backups[itemTbl]
        if enabled then
            if not b then
                b = {}
                backups[itemTbl] = b
            end
            if b[field] == nil then
                b[field] = itemTbl[field]
            end
            itemTbl[field] = newValue
        elseif b and b[field] ~= nil then
            itemTbl[field] = b[field]
            b[field] = nil
        end
    end

    function Rivals:Apply()
        local lib = getItemLibrary()
        local items = lib and lib.Items
        if type(items) ~= "table" then
            return self
        end

        for _, item in pairs(items) do
            if type(item) == "table" then
                -- NoSpread
                setField(item, "ShootSpread", Config.NoSpread, 0)
                setField(item, "AimSpreadMultiplier", Config.NoSpread, 0)
                setField(item, "ShootSpreadPerVelocityUnit", Config.NoSpread, 0)

                -- NoRecoil
                setField(item, "ShootRecoil", Config.NoRecoil, 0)
                setField(item, "ShootCameraDisplacementRecoil", Config.NoRecoil, 0)

                -- RapidFire
                if item.ShootCooldown ~= nil then
                    local origCd = (backups[item] and backups[item].ShootCooldown) or item.ShootCooldown
                    setField(item, "ShootCooldown", Config.RapidFire, math.max(0.01, origCd * Config.RapidFireRate))
                end

                -- MultiPellet
                if item.ShootPellets ~= nil then
                    setField(item, "ShootPellets", Config.MultiPellet, Config.PelletCount)
                end

                -- PierceAndBounce
                setField(item, "RaycastPierceCount", Config.PierceAndBounce, Config.RaycastPierceCount)
                setField(item, "RaycastBounceCount", Config.PierceAndBounce, Config.RaycastBounceCount)

                -- FlatProjectiles
                setField(item, "ProjectileGravity", Config.FlatProjectiles, 0)
                if item.ProjectileSpeed ~= nil then
                    local origSpd = (backups[item] and backups[item].ProjectileSpeed) or item.ProjectileSpeed
                    setField(item, "ProjectileSpeed", Config.FlatProjectiles, origSpd * Config.ProjectileSpeedMult)
                end

                -- InstantADS
                setField(item, "AimSpeed", Config.InstantADS, Config.AimSpeedBoost)

                -- NoSlowdown
                setField(item, "WalkSpeedMultiplier", Config.NoSlowdown, 1)
            end
        end

        return self
    end

    function Rivals:Set(keyOrTable, value)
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

    function Rivals:RestoreAll()
        for itemTbl, fields in pairs(backups) do
            if type(itemTbl) == "table" then
                for field, orig in pairs(fields) do
                    itemTbl[field] = orig
                end
            end
        end
        table.clear(backups)
        return self
    end

    if RootGui then
        trackLocal(RootGui.Destroying:Connect(function()
            Rivals:Destroy()
        end))
    end

    function Rivals:Destroy()
        for _, conn in ipairs(connections) do
            pcall(function() conn:Disconnect() end)
        end
        table.clear(connections)
        self:RestoreAll()
    end

    Ryn.Rivals = Rivals
    return Rivals
end
