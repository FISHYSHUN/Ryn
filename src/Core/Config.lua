--[[
    Ryn UI Library - Config Manager (Potassium Filesystem)
    Provides Ryn:SaveConfig(folder, name) and Ryn:LoadConfig(folder, name)
    with Color3 and Enum.KeyCode serialization.
]]

return function(Ryn)
    local Services = Ryn._Services
    local HttpService = Services.HttpService
    local hasFS = Services.hasFS

    function Ryn:SaveConfig(folder, name)
        if not hasFS() then
            self:Notify({ Title = "Config", Content = "Filesystem API unavailable.", Type = "Warning" })
            return false
        end
        folder = folder or "RynConfigs"
        name = name or "default"
        if typeof(isfolder) == "function" and typeof(makefolder) == "function" and not isfolder(folder) then
            makefolder(folder)
        end

        local payload = {}
        for flag, opt in pairs(self.Options) do
            if opt.Type == "ColorPicker" then
                payload[flag] = { __color = opt.Value:ToHex() }
            elseif opt.Type == "Keybind" then
                payload[flag] = { __keycode = opt.Value.Name }
            else
                payload[flag] = opt.Value
            end
        end

        local ok, encoded = pcall(HttpService.JSONEncode, HttpService, payload)
        if not ok then return false end
        writefile(folder .. "/" .. name .. ".json", encoded)
        self:Notify({ Title = "Config Saved", Content = name .. ".json", Type = "Success" })
        return true
    end

    function Ryn:LoadConfig(folder, name)
        if not hasFS() then return false end
        folder = folder or "RynConfigs"
        name = name or "default"
        local path = folder .. "/" .. name .. ".json"
        if not isfile(path) then
            self:Notify({ Title = "Config", Content = "File not found: " .. name, Type = "Warning" })
            return false
        end

        local ok, decoded = pcall(HttpService.JSONDecode, HttpService, readfile(path))
        if not ok or type(decoded) ~= "table" then return false end

        for flag, val in pairs(decoded) do
            local opt = self.Options[flag]
            if opt and opt.Set then
                if type(val) == "table" and val.__color then
                    opt:Set(Color3.fromHex(val.__color))
                elseif type(val) == "table" and val.__keycode then
                    local kc = Enum.KeyCode[val.__keycode]
                    if kc then opt:Set(kc) end
                else
                    opt:Set(val)
                end
            end
        end

        self:Notify({ Title = "Config Loaded", Content = name .. ".json", Type = "Success" })
        return true
    end

    function Ryn:ListConfigs(folder)
        folder = folder or "RynConfigs"
        if typeof(listfiles) ~= "function" or typeof(isfolder) ~= "function" then
            return {}
        end
        if not isfolder(folder) then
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
            if fileName and fileName:sub(-5) == ".json" then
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
        name = name or "default"
        local path = folder .. "/" .. name .. ".json"
        if not isfile(path) then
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
        if typeof(isfolder) == "function" and typeof(makefolder) == "function" and not isfolder(folder) then
            makefolder(folder)
        end
        local autoPath = folder .. "/_autoload.txt"
        if not name or name == "" then
            if typeof(delfile) == "function" and isfile(autoPath) then
                pcall(delfile, autoPath)
            end
            self:Notify({ Title = "AutoLoad", Content = "Cleared.", Type = "Info" })
            return true
        end
        writefile(autoPath, tostring(name))
        self:Notify({ Title = "AutoLoad Set", Content = tostring(name), Type = "Success" })
        return true
    end

    function Ryn:LoadAutoLoad(folder)
        if not hasFS() then
            return false
        end
        folder = folder or "RynConfigs"
        local autoPath = folder .. "/_autoload.txt"
        if not isfile(autoPath) then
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
