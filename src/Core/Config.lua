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

    return Ryn
end
