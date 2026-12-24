--[[
    Ryn UI Library - Config Manager (Potassium Filesystem)
    Provides Ryn:SaveConfig(folder, name), Ryn:LoadConfig(folder, name),
    Ryn:ListConfigs(folder), Ryn:DeleteConfig(folder, name),
    Ryn:SetAutoLoad(folder, name), and Ryn:LoadAutoLoad(folder)
    with Color3, Enum.KeyCode / UserInputType, Keybind Mode, and Multi-Dropdown support.
]]

return function(Ryn)
    local Services = Ryn._Services
    local HttpService = Services.HttpService
    local hasFS = Services.hasFS

    local IGNORED_FLAGS = {
        ConfigName = true,
        SelectedConfig = true,
    }

    local function sanitizeName(name)
        local s = tostring(name or ""):gsub("[\\/:*?\"<>|]", ""):match("^%s*(.-)%s*$")
        if not s or s == "" then
            return "default"
        end
        if s:sub(-5):lower() == ".json" then
            s = s:sub(1, -6)
        end
        return s ~= "" and s or "default"
    end

    local function ensureFolder(folder)
        if typeof(isfolder) == "function" and typeof(makefolder) == "function" then
            local okExists, exists = pcall(isfolder, folder)
            if okExists and not exists then
                pcall(makefolder, folder)
            end
        end
    end

    function Ryn:SaveConfig(folder, name)
        if not hasFS() then
            self:Notify({ Title = "Config", Content = "Filesystem API unavailable.", Type = "Warning" })
            return false
        end
        folder = folder or "RynConfigs"
        name = sanitizeName(name)
        ensureFolder(folder)

        local payload = {}
        for flag, opt in pairs(self.Options) do
            if not IGNORED_FLAGS[flag] and type(opt) == "table" then
                if opt.Type == "ColorPicker" and typeof(opt.Value) == "Color3" then
                    payload[flag] = {
                        __color = opt.Value:ToHex(),
                        __rainbow = opt.Rainbow == true,
                    }
                elseif opt.Type == "Keybind" then
                    local keyName = "None"
                    local enumKind = "KeyCode"
                    if typeof(opt.Value) == "EnumItem" then
                        keyName = opt.Value.Name
                        if opt.Value.EnumType == Enum.UserInputType then
                            enumKind = "UserInputType"
                        end
                    end
                    payload[flag] = {
                        __keycode = keyName,
                        __enum = enumKind,
                        __mode = opt.Mode,
                    }
                elseif type(opt.Value) == "boolean" or type(opt.Value) == "number" or type(opt.Value) == "string" then
                    payload[flag] = opt.Value
                elseif type(opt.Value) == "table" then
                    local copy = {}
                    for k, v in pairs(opt.Value) do
                        if (type(k) == "string" or type(k) == "number") and (type(v) == "boolean" or type(v) == "number" or type(v) == "string") then
                            copy[tostring(k)] = v
                        end
                    end
                    payload[flag] = copy
                end
            end
        end

        local okEnc, encoded = pcall(HttpService.JSONEncode, HttpService, payload)
        if not okEnc or type(encoded) ~= "string" then
            self:Notify({ Title = "Config Error", Content = "Failed to encode config.", Type = "Danger" })
            return false
        end

        local path = folder .. "/" .. name .. ".json"
        local okWrite, writeErr = pcall(writefile, path, encoded)
        if not okWrite then
            self:Notify({ Title = "Config Error", Content = tostring(writeErr), Type = "Danger" })
            return false
        end

        self:Notify({ Title = "Config Saved", Content = name .. ".json", Type = "Success" })
        return true
    end

    function Ryn:LoadConfig(folder, name)
        if not hasFS() then
            self:Notify({ Title = "Config", Content = "Filesystem API unavailable.", Type = "Warning" })
            return false
        end
        folder = folder or "RynConfigs"
        name = sanitizeName(name)
        local path = folder .. "/" .. name .. ".json"
        local okExists, exists = pcall(isfile, path)
        if not okExists or not exists then
            self:Notify({ Title = "Config", Content = "File not found: " .. name, Type = "Warning" })
            return false
        end

        local okRead, raw = pcall(readfile, path)
        if not okRead or type(raw) ~= "string" then
            self:Notify({ Title = "Config Error", Content = "Failed to read: " .. name, Type = "Danger" })
            return false
        end

        local okDec, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
        if not okDec or type(decoded) ~= "table" then
            self:Notify({ Title = "Config Error", Content = "Invalid JSON in: " .. name, Type = "Danger" })
            return false
        end

        local prevSuppress = self._SuppressRecordUse
        self._SuppressRecordUse = true

        local keybindEntries = {}
        local function applyOption(flag, val)
            local opt = self.Options[flag]
            if opt and opt.Set then
                pcall(function()
                    if type(val) == "table" and val.__color then
                        if opt.SetRainbow then
                            opt:SetRainbow(false)
                        end
                        opt:Set(Color3.fromHex(val.__color))
                        if val.__rainbow and opt.SetRainbow then
                            opt:SetRainbow(true)
                        end
                    elseif type(val) == "table" and val.__keycode then
                        local enumTbl = (val.__enum == "UserInputType") and Enum.UserInputType or Enum.KeyCode
                        local okEnum, kc = pcall(function() return enumTbl[val.__keycode] end)
                        if okEnum and kc then
                            opt:Set(kc, val.__mode)
                        elseif val.__mode then
                            opt:Set(nil, val.__mode)
                        end
                    else
                        opt:Set(val)
                    end
                end)
            end
        end

        for flag, val in pairs(decoded) do
            if not IGNORED_FLAGS[flag] then
                if type(val) == "table" and val.__keycode then
                    table.insert(keybindEntries, { flag = flag, val = val })
                else
                    applyOption(flag, val)
                end
            end
        end

        for _, entry in ipairs(keybindEntries) do
            applyOption(entry.flag, entry.val)
        end

        self._SuppressRecordUse = prevSuppress

        self:Notify({ Title = "Config Loaded", Content = name .. ".json", Type = "Success" })
        return true
    end

    function Ryn:ListConfigs(folder)
        folder = folder or "RynConfigs"
        if typeof(listfiles) ~= "function" or typeof(isfolder) ~= "function" then
            return {}
        end
        local okFolder, folderExists = pcall(isfolder, folder)
        if not okFolder or not folderExists then
            return {}
        end

        local ok, files = pcall(listfiles, folder)
        if not ok or type(files) ~= "table" then
            return {}
        end

        local configs = {}
        for _, filePath in ipairs(files) do
            local normalized = tostring(filePath):gsub("\\", "/")
            local fileName = normalized:match("([^/]+)$")
            if fileName and fileName:sub(-5):lower() == ".json" then
                table.insert(configs, fileName:sub(1, -6))
            end
        end
        table.sort(configs)
        return configs
    end

    function Ryn:DeleteConfig(folder, name)
        if not hasFS() or typeof(delfile) ~= "function" then
            return false
        end
        folder = folder or "RynConfigs"
        name = sanitizeName(name)
        local path = folder .. "/" .. name .. ".json"
        local okExists, exists = pcall(isfile, path)
        if not okExists or not exists then
            self:Notify({ Title = "Config", Content = "File not found: " .. name, Type = "Warning" })
            return false
        end
        local ok = pcall(delfile, path)
        if ok then
            self:Notify({ Title = "Config Deleted", Content = name .. ".json", Type = "Info" })
        end
        return ok
    end

    function Ryn:SetAutoLoad(folder, name)
        if not hasFS() then
            return false
        end
        folder = folder or "RynConfigs"
        ensureFolder(folder)
        local autoPath = folder .. "/_autoload.txt"
        if not name or name == "" then
            if typeof(delfile) == "function" then
                local okExists, exists = pcall(isfile, autoPath)
                if okExists and exists then
                    pcall(delfile, autoPath)
                end
            end
            self:Notify({ Title = "AutoLoad", Content = "Cleared.", Type = "Info" })
            return true
        end
        local clean = sanitizeName(name)
        local okWrite = pcall(writefile, autoPath, clean)
        if okWrite then
            self:Notify({ Title = "AutoLoad Set", Content = clean, Type = "Success" })
        end
        return okWrite
    end

    function Ryn:LoadAutoLoad(folder)
        if not hasFS() then
            return false
        end
        folder = folder or "RynConfigs"
        local autoPath = folder .. "/_autoload.txt"
        local okExists, exists = pcall(isfile, autoPath)
        if not okExists or not exists then
            return false
        end
        local ok, raw = pcall(readfile, autoPath)
        if not ok or type(raw) ~= "string" then
            return false
        end
        local name = raw:match("^%s*(.-)%s*$")
        if name == "" then
            return false
        end
        return self:LoadConfig(folder, name)
    end

    return Ryn
end
