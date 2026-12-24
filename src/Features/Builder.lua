--[[
    Ryn UI Library - Minecraft-Style Freebuild & Mass-Build Module (Ryn.Builder)
    Provides grid-snapped block placement, ghost preview, 2-point mass builders
    (Line, Wall, Floor, Box, HollowBox), Sphere brush, Stack extruder, Paint,
    Undo/Redo history, and equippable Backpack hotbar tools.
]]

return function(Ryn)
    local Services = Ryn._Services
    local Players = Services.Players
    local RunService = Services.RunService
    local UserInputService = Services.UserInputService
    local LocalPlayer = Services.LocalPlayer
    local track = Ryn._Internal.track

    local Builder = {}
    local connections = {}

    local function trackLocal(conn)
        if conn then
            table.insert(connections, conn)
            track(conn)
        end
        return conn
    end

    local PRESETS = {
        Stone = { Material = Enum.Material.Slate, Color = Color3.fromRGB(128, 132, 138), Transparency = 0 },
        Wood = { Material = Enum.Material.WoodPlanks, Color = Color3.fromRGB(154, 108, 68), Transparency = 0 },
        Dirt = { Material = Enum.Material.Ground, Color = Color3.fromRGB(110, 78, 52), Transparency = 0 },
        Grass = { Material = Enum.Material.Grass, Color = Color3.fromRGB(82, 148, 66), Transparency = 0 },
        Glass = { Material = Enum.Material.Glass, Color = Color3.fromRGB(180, 225, 255), Transparency = 0.55 },
        Obsidian = { Material = Enum.Material.Basalt, Color = Color3.fromRGB(28, 22, 42), Transparency = 0 },
        Brick = { Material = Enum.Material.Brick, Color = Color3.fromRGB(165, 76, 68), Transparency = 0 },
        Neon = { Material = Enum.Material.Neon, Color = Color3.fromRGB(110, 210, 255), Transparency = 0 },
    }

    local State = {
        Enabled = false,
        BlockSize = 4,
        ToolMode = "Place", -- "Place" | "Break" | "Line" | "Wall" | "Floor" | "Box" | "HollowBox" | "Sphere" | "Stack" | "Paint" | "Copy"
        MaterialPreset = "Stone",
        UseCustomColor = false,
        CustomColor = Color3.fromRGB(116, 179, 255),
        BrushRadius = 3,
        StackCount = 5,
        CanCollide = true,
        MaxRange = 250,
        BlockLifetime = 0, -- 0 = infinite, > 0 = seconds before auto-despawn
    }

    Builder.State = State
    Builder.Presets = { "Stone", "Wood", "Dirt", "Grass", "Glass", "Obsidian", "Brick", "Neon" }
    Builder.ToolModes = { "Place", "Break", "Line", "Wall", "Floor", "Box", "HollowBox", "Sphere", "Stack", "Paint", "Copy" }

    local blockFolder = nil
    local ghostPart = nil
    local ghostBox = nil
    local anchorPart = nil
    local anchorBox = nil
    local regionBox = nil
    local anchorCell = nil -- Vector3 grid coordinate
    local lastPreviewCell = nil
    local savedSchematic = {} -- { { offset = Vector3, material, color, transparency, collide } }
    local blockMap = {}    -- ["x,y,z"] = Part
    local undoStack = {}   -- { { action = "add"|"remove", items = { { key, pos, size, color, material, transparency, collide } } } }
    local redoStack = {}
    local equippedToolMode = nil

    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude
    rayParams.IgnoreWater = true

    local function ensureFolder()
        if blockFolder and blockFolder.Parent then
            return blockFolder
        end
        local existing = workspace:FindFirstChild("RynBuilderBlocks")
        if existing then
            blockFolder = existing
            return blockFolder
        end
        local f = Instance.new("Folder")
        f.Name = "RynBuilderBlocks"
        f.Parent = workspace
        blockFolder = f
        return f
    end

    local function ensurePreview()
        if not ghostPart or not ghostPart.Parent then
            local p = Instance.new("Part")
            p.Name = "RynBuilderGhost"
            p.Anchored = true
            p.CanCollide = false
            p.CanQuery = false
            p.CanTouch = false
            p.CastShadow = false
            p.Transparency = 0.6
            p.Material = Enum.Material.SmoothPlastic
            p.Color = Color3.fromRGB(130, 195, 255)
            p.Parent = workspace.CurrentCamera or workspace

            local sb = Instance.new("SelectionBox")
            sb.Adornee = p
            sb.LineThickness = 0.04
            sb.Color3 = Color3.fromRGB(255, 255, 255)
            sb.SurfaceTransparency = 1
            sb.Parent = p

            ghostPart = p
            ghostBox = sb
        end

        if not anchorPart or not anchorPart.Parent then
            local ap = Instance.new("Part")
            ap.Name = "RynBuilderAnchor"
            ap.Anchored = true
            ap.CanCollide = false
            ap.CanQuery = false
            ap.CanTouch = false
            ap.Transparency = 1
            ap.Parent = workspace.CurrentCamera or workspace

            local asb = Instance.new("SelectionBox")
            asb.Adornee = ap
            asb.LineThickness = 0.06
            asb.Color3 = Color3.fromRGB(90, 255, 160)
            asb.Parent = ap

            local rsb = Instance.new("SelectionBox")
            rsb.Adornee = ap
            rsb.LineThickness = 0.05
            rsb.Color3 = Color3.fromRGB(116, 179, 255)
            rsb.Parent = ap

            anchorPart = ap
            anchorBox = asb
            regionBox = rsb
        end
    end

    local function hidePreviews()
        if ghostPart and ghostPart.Parent then
            ghostPart.Transparency = 1
            if ghostBox then ghostBox.Visible = false end
        end
        if anchorBox then anchorBox.Visible = false end
        if regionBox then regionBox.Visible = false end
    end

    local function gridKey(cell)
        return string.format("%d,%d,%d", cell.X, cell.Y, cell.Z)
    end

    local function cellToWorld(cell)
        local s = State.BlockSize
        return Vector3.new(cell.X * s, cell.Y * s, cell.Z * s)
    end

    local function worldToCell(pos)
        local s = State.BlockSize
        return Vector3.new(
            math.floor(pos.X / s + 0.5),
            math.floor(pos.Y / s + 0.5),
            math.floor(pos.Z / s + 0.5)
        )
    end

    local function getActiveStyle()
        local p = PRESETS[State.MaterialPreset] or PRESETS.Stone
        local col = State.UseCustomColor and State.CustomColor or p.Color
        return p.Material, col, p.Transparency
    end

    local function spawnBlockAtCell(cell, mat, col, trans, collide)
        local key = gridKey(cell)
        if blockMap[key] and blockMap[key].Parent then
            return nil
        end
        local s = State.BlockSize
        local part = Instance.new("Part")
        part.Name = "RynBlock_" .. key
        part.Anchored = true
        part.Size = Vector3.new(s, s, s)
        part.Position = cellToWorld(cell)
        part.Material = mat
        part.Color = col
        part.Transparency = trans
        part.CanCollide = collide
        part.TopSurface = Enum.SurfaceType.Smooth
        part.BottomSurface = Enum.SurfaceType.Smooth
        part:SetAttribute("RynBuilderBlock", true)
        part:SetAttribute("RynGridKey", key)
        part.Parent = ensureFolder()
        blockMap[key] = part
        local life = tonumber(State.BlockLifetime) or 0
        if life > 0 then
            task.delay(life, function()
                if not Ryn._Unloaded and blockMap[key] == part then
                    removeBlockAtKey(key)
                end
            end)
        end
        return {
            key = key,
            cell = cell,
            material = mat,
            color = col,
            transparency = trans,
            collide = collide,
        }
    end

    local function removeBlockAtKey(key)
        local part = blockMap[key]
        if not part then return nil end
        local record = {
            key = key,
            cell = worldToCell(part.Position),
            material = part.Material,
            color = part.Color,
            transparency = part.Transparency,
            collide = part.CanCollide,
        }
        pcall(function() part:Destroy() end)
        blockMap[key] = nil
        return record
    end

    local function pushUndo(actionType, items)
        if #items == 0 then return end
        table.insert(undoStack, { action = actionType, items = items })
        if #undoStack > 50 then
            table.remove(undoStack, 1)
        end
        table.clear(redoStack)
    end

    function Builder:Undo()
        local entry = table.remove(undoStack)
        if not entry then return false end
        local redoItems = {}
        if entry.action == "add" then
            for _, item in ipairs(entry.items) do
                local removed = removeBlockAtKey(item.key)
                if removed then
                    table.insert(redoItems, removed)
                end
            end
            table.insert(redoStack, { action = "add", items = redoItems })
        elseif entry.action == "remove" then
            for _, item in ipairs(entry.items) do
                local added = spawnBlockAtCell(item.cell, item.material, item.color, item.transparency, item.collide)
                if added then
                    table.insert(redoItems, added)
                end
            end
            table.insert(redoStack, { action = "remove", items = redoItems })
        end
        return true
    end

    function Builder:Redo()
        local entry = table.remove(redoStack)
        if not entry then return false end
        local undoItems = {}
        if entry.action == "add" then
            for _, item in ipairs(entry.items) do
                local added = spawnBlockAtCell(item.cell, item.material, item.color, item.transparency, item.collide)
                if added then
                    table.insert(undoItems, added)
                end
            end
            table.insert(undoStack, { action = "add", items = undoItems })
        elseif entry.action == "remove" then
            for _, item in ipairs(entry.items) do
                local removed = removeBlockAtKey(item.key)
                if removed then
                    table.insert(undoItems, removed)
                end
            end
            table.insert(undoStack, { action = "remove", items = undoItems })
        end
        return true
    end

    function Builder:ClearAll()
        local removed = {}
        for key in pairs(blockMap) do
            local rec = removeBlockAtKey(key)
            if rec then table.insert(removed, rec) end
        end
        pushUndo("remove", removed)
        anchorCell = nil
    end

    function Builder:CancelAnchor()
        anchorCell = nil
        if anchorBox then anchorBox.Visible = false end
        if regionBox then regionBox.Visible = false end
    end

    local function getTargetRay()
        local cam = workspace.CurrentCamera
        if not cam then return nil end
        local mousePos = UserInputService:GetMouseLocation()
        local ray = cam:ViewportPointToRay(mousePos.X, mousePos.Y)
        local excludes = {}
        if LocalPlayer and LocalPlayer.Character then
            table.insert(excludes, LocalPlayer.Character)
        end
        if ghostPart then table.insert(excludes, ghostPart) end
        if anchorPart then table.insert(excludes, anchorPart) end
        rayParams.FilterDescendantsInstances = excludes
        return workspace:Raycast(ray.Origin, ray.Direction * State.MaxRange, rayParams)
    end

    local function isTwoPointMode(mode)
        return mode == "Line" or mode == "Wall" or mode == "Floor" or mode == "Box" or mode == "HollowBox" or mode == "Copy"
    end

    local function computeRegionCells(mode, cellA, cellB)
        local cells = {}
        if mode == "Line" then
            local dx = cellB.X - cellA.X
            local dy = cellB.Y - cellA.Y
            local dz = cellB.Z - cellA.Z
            local steps = math.max(math.abs(dx), math.abs(dy), math.abs(dz))
            if steps == 0 then
                table.insert(cells, cellA)
            else
                local seen = {}
                for i = 0, steps do
                    local t = i / steps
                    local c = Vector3.new(
                        math.floor(cellA.X + dx * t + 0.5),
                        math.floor(cellA.Y + dy * t + 0.5),
                        math.floor(cellA.Z + dz * t + 0.5)
                    )
                    local k = gridKey(c)
                    if not seen[k] then
                        seen[k] = true
                        table.insert(cells, c)
                    end
                end
            end
            return cells
        end

        local minX, maxX = math.min(cellA.X, cellB.X), math.max(cellA.X, cellB.X)
        local minY, maxY = math.min(cellA.Y, cellB.Y), math.max(cellA.Y, cellB.Y)
        local minZ, maxZ = math.min(cellA.Z, cellB.Z), math.max(cellA.Z, cellB.Z)

        if mode == "Floor" then
            maxY = minY
        elseif mode == "Wall" then
            if (maxX - minX) >= (maxZ - minZ) then
                maxZ = minZ
            else
                maxX = minX
            end
        end

        local count = 0
        for x = minX, maxX do
            for y = minY, maxY do
                for z = minZ, maxZ do
                    local include = true
                    if mode == "HollowBox" then
                        include = (x == minX or x == maxX or y == minY or y == maxY or z == minZ or z == maxZ)
                    end
                    if include then
                        table.insert(cells, Vector3.new(x, y, z))
                    end
                end
            end
        end
        return cells
    end

    local function executeBuildAction(isBreakClick)
        local hit = getTargetRay()
        if not hit then return end

        local mode = equippedToolMode or State.ToolMode
        local mat, col, trans = getActiveStyle()

        if isBreakClick then
            if isTwoPointMode(mode) and anchorCell then
                Builder:CancelAnchor()
                return
            end
            if hit.Instance and hit.Instance:GetAttribute("RynBuilderBlock") then
                local k = hit.Instance:GetAttribute("RynGridKey")
                local rec = k and removeBlockAtKey(k)
                if rec then
                    pushUndo("remove", { rec })
                end
            end
            return
        end

        if mode == "Break" then
            if hit.Instance and hit.Instance:GetAttribute("RynBuilderBlock") then
                local k = hit.Instance:GetAttribute("RynGridKey")
                local rec = k and removeBlockAtKey(k)
                if rec then
                    pushUndo("remove", { rec })
                end
            end
            return
        end

        if mode == "Paint" then
            if hit.Instance and hit.Instance:GetAttribute("RynBuilderBlock") then
                hit.Instance.Material = mat
                hit.Instance.Color = col
                hit.Instance.Transparency = trans
            end
            return
        end

        local targetPos = hit.Position + hit.Normal * (State.BlockSize * 0.5)
        local targetCell = worldToCell(targetPos)
        if mode == "Copy" and hit.Instance and hit.Instance:GetAttribute("RynBuilderBlock") then
            targetCell = worldToCell(hit.Instance.Position)
        end

        if isTwoPointMode(mode) then
            if not anchorCell then
                anchorCell = targetCell
                if Ryn.Notify then
                    Ryn:Notify({ Title = "Mass Build", Content = mode .. " start set. Click end point (RMB to cancel).", Type = "Info", Duration = 2 })
                end
            elseif mode == "Copy" then
                local minX, maxX = math.min(anchorCell.X, targetCell.X), math.max(anchorCell.X, targetCell.X)
                local minY, maxY = math.min(anchorCell.Y, targetCell.Y), math.max(anchorCell.Y, targetCell.Y)
                local minZ, maxZ = math.min(anchorCell.Z, targetCell.Z), math.max(anchorCell.Z, targetCell.Z)
                table.clear(savedSchematic)
                for _, part in pairs(blockMap) do
                    if part and part.Parent then
                        local cell = worldToCell(part.Position)
                        if cell.X >= minX and cell.X <= maxX
                            and cell.Y >= minY and cell.Y <= maxY
                            and cell.Z >= minZ and cell.Z <= maxZ
                        then
                            table.insert(savedSchematic, {
                                offset = Vector3.new(cell.X - minX, cell.Y - minY, cell.Z - minZ),
                                material = part.Material,
                                color = part.Color,
                                transparency = part.Transparency,
                                collide = part.CanCollide,
                            })
                        end
                    end
                end
                anchorCell = nil
                if Ryn.Notify then
                    Ryn:Notify({ Title = "Schematic", Content = "Copied " .. tostring(#savedSchematic) .. " blocks.", Type = "Success", Duration = 2 })
                end
            else
                local cells = computeRegionCells(mode, anchorCell, targetCell)
                local added = {}
                for _, c in ipairs(cells) do
                    local rec = spawnBlockAtCell(c, mat, col, trans, State.CanCollide)
                    if rec then table.insert(added, rec) end
                end
                pushUndo("add", added)
                anchorCell = nil
                if Ryn.Notify then
                    Ryn:Notify({ Title = "Mass Build", Content = "Placed " .. tostring(#added) .. " blocks (" .. mode .. ").", Type = "Success", Duration = 2 })
                end
            end
            return
        end

        if mode == "Sphere" then
            local r = math.clamp(math.floor(State.BrushRadius or 3), 1, 8)
            local added = {}
            for dx = -r, r do
                for dy = -r, r do
                    for dz = -r, r do
                        if (dx * dx + dy * dy + dz * dz) <= (r * r + 0.5) then
                            local c = Vector3.new(targetCell.X + dx, targetCell.Y + dy, targetCell.Z + dz)
                            local rec = spawnBlockAtCell(c, mat, col, trans, State.CanCollide)
                            if rec then table.insert(added, rec) end
                        end
                    end
                end
            end
            pushUndo("add", added)
            return
        end

        if mode == "Stack" then
            local n = math.clamp(math.floor(State.StackCount or 5), 1, 25)
            local stepNormal = Vector3.new(
                math.floor(hit.Normal.X + 0.5),
                math.floor(hit.Normal.Y + 0.5),
                math.floor(hit.Normal.Z + 0.5)
            )
            local added = {}
            for i = 0, n - 1 do
                local c = targetCell + stepNormal * i
                local rec = spawnBlockAtCell(c, mat, col, trans, State.CanCollide)
                if rec then table.insert(added, rec) end
            end
            pushUndo("add", added)
            return
        end

        -- Default "Place"
        local rec = spawnBlockAtCell(targetCell, mat, col, trans, State.CanCollide)
        if rec then
            pushUndo("add", { rec })
        end
    end

    -- Equippable Minecraft-like Hotbar Toolset
    local TOOL_DEFS = {
        { Name = "[Ryn] Placer", Mode = "Place", Tip = "Single Minecraft block placer (LMB place, RMB break)" },
        { Name = "[Ryn] Mass Wall", Mode = "Wall", Tip = "Click 2 corners to mass-build a vertical wall" },
        { Name = "[Ryn] Mass Floor", Mode = "Floor", Tip = "Click 2 corners to mass-build a flat floor" },
        { Name = "[Ryn] Mass Box", Mode = "HollowBox", Tip = "Click 2 corners to mass-build a hollow room" },
        { Name = "[Ryn] Sphere Brush", Mode = "Sphere", Tip = "Places a voxel sphere of BrushRadius blocks" },
        { Name = "[Ryn] Hammer", Mode = "Break", Tip = "Breaks placed builder blocks" },
    }

    function Builder:RemoveTools()
        equippedToolMode = nil
        local containers = {}
        if LocalPlayer then
            if LocalPlayer:FindFirstChild("Backpack") then table.insert(containers, LocalPlayer.Backpack) end
            if LocalPlayer.Character then table.insert(containers, LocalPlayer.Character) end
        end
        for _, c in ipairs(containers) do
            for _, item in ipairs(c:GetChildren()) do
                if item:IsA("Tool") and item:GetAttribute("RynBuildTool") then
                    pcall(function() item:Destroy() end)
                end
            end
        end
    end

    function Builder:GiveTools()
        self:RemoveTools()
        if not LocalPlayer then return false end
        local bp = LocalPlayer:FindFirstChild("Backpack") or LocalPlayer:WaitForChild("Backpack", 2)
        if not bp then return false end

        for _, def in ipairs(TOOL_DEFS) do
            local tool = Instance.new("Tool")
            tool.Name = def.Name
            tool.RequiresHandle = false
            tool.ToolTip = def.Tip
            tool:SetAttribute("RynBuildTool", true)
            tool:SetAttribute("RynBuildMode", def.Mode)

            tool.Equipped:Connect(function()
                equippedToolMode = def.Mode
                Builder:CancelAnchor()
            end)
            tool.Unequipped:Connect(function()
                if equippedToolMode == def.Mode then
                    equippedToolMode = nil
                    Builder:CancelAnchor()
                end
            end)
            tool.Activated:Connect(function()
                executeBuildAction(false)
            end)
            tool.Parent = bp
        end
        return true
    end

    -- Input & Ghost Preview
    trackLocal(UserInputService.InputBegan:Connect(function(input, gameProcessed)
        if Ryn._Unloaded or gameProcessed or UserInputService:GetFocusedTextBox() then return end
        if not State.Enabled then return end
        if equippedToolMode then
            -- Tool.Activated handles LMB; still allow RMB break/cancel
            if input.UserInputType == Enum.UserInputType.MouseButton2 then
                executeBuildAction(true)
            end
            return
        end
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            executeBuildAction(false)
        elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
            executeBuildAction(true)
        end
    end))

    trackLocal(RunService.RenderStepped:Connect(function()
        if Ryn._Unloaded then return end
        local active = State.Enabled or (equippedToolMode ~= nil)
        if not active then
            hidePreviews()
            return
        end

        ensurePreview()
        local hit = getTargetRay()
        if not hit then
            hidePreviews()
            return
        end

        local mode = equippedToolMode or State.ToolMode
        local s = State.BlockSize
        local isBreak = (mode == "Break" or mode == "Paint")
        local previewCell
        if (isBreak or mode == "Copy") and hit.Instance and hit.Instance:GetAttribute("RynBuilderBlock") then
            previewCell = worldToCell(hit.Instance.Position)
        else
            previewCell = worldToCell(hit.Position + hit.Normal * (s * 0.5))
        end
        lastPreviewCell = previewCell

        local _, col = getActiveStyle()
        ghostPart.Size = Vector3.new(s, s, s)
        ghostPart.Position = cellToWorld(previewCell)
        ghostPart.Color = isBreak and Color3.fromRGB(255, 95, 95) or col
        ghostPart.Transparency = 0.6
        if ghostBox then
            ghostBox.Color3 = isBreak and Color3.fromRGB(255, 95, 95) or Color3.fromRGB(255, 255, 255)
            ghostBox.Visible = true
        end

        if anchorCell and isTwoPointMode(mode) then
            local minC = Vector3.new(math.min(anchorCell.X, previewCell.X), math.min(anchorCell.Y, previewCell.Y), math.min(anchorCell.Z, previewCell.Z))
            local maxC = Vector3.new(math.max(anchorCell.X, previewCell.X), math.max(anchorCell.Y, previewCell.Y), math.max(anchorCell.Z, previewCell.Z))
            if mode == "Floor" then maxC = Vector3.new(maxC.X, minC.Y, maxC.Z) end
            local center = cellToWorld(minC + maxC) * 0.5
            local span = Vector3.new((maxC.X - minC.X + 1) * s, (maxC.Y - minC.Y + 1) * s, (maxC.Z - minC.Z + 1) * s)
            anchorPart.Size = span
            anchorPart.Position = center
            if anchorBox then anchorBox.Visible = false end
            if regionBox then regionBox.Visible = true end
        else
            if anchorBox then anchorBox.Visible = false end
            if regionBox then regionBox.Visible = false end
        end
    end))

    function Builder:GetSchematicCount()
        return #savedSchematic
    end

    function Builder:RotateSchematic()
        if #savedSchematic == 0 then
            return false
        end
        local minX, minZ = math.huge, math.huge
        for _, entry in ipairs(savedSchematic) do
            local o = entry.offset
            local nx = o.Z
            local nz = -o.X
            entry.offset = Vector3.new(nx, o.Y, nz)
            if nx < minX then minX = nx end
            if nz < minZ then minZ = nz end
        end
        for _, entry in ipairs(savedSchematic) do
            local o = entry.offset
            entry.offset = Vector3.new(o.X - minX, o.Y, o.Z - minZ)
        end
        return true
    end

    function Builder:PasteSchematic()
        if #savedSchematic == 0 then
            return false
        end
        local originCell = lastPreviewCell
        if not originCell then
            local hit = getTargetRay()
            if hit then
                originCell = worldToCell(hit.Position + hit.Normal * (State.BlockSize * 0.5))
            end
        end
        if not originCell then
            return false
        end
        local added = {}
        for _, entry in ipairs(savedSchematic) do
            local targetCell = originCell + entry.offset
            local rec = spawnBlockAtCell(targetCell, entry.material, entry.color, entry.transparency, entry.collide)
            if rec then
                table.insert(added, rec)
            end
        end
        pushUndo("add", added)
        if Ryn.Notify then
            Ryn:Notify({ Title = "Schematic", Content = "Pasted " .. tostring(#added) .. " blocks.", Type = "Success", Duration = 2 })
        end
        return true
    end

    function Builder:Set(key, val)
        if key == "ToolMode" or key == "BlockSize" then
            self:CancelAnchor()
        end
        State[key] = val
        return self
    end

    function Builder:Get(key)
        return State[key]
    end

    function Builder:Destroy()
        for _, conn in ipairs(connections) do
            pcall(function() conn:Disconnect() end)
        end
        table.clear(connections)
        self:RemoveTools()
        if ghostPart and ghostPart.Parent then pcall(function() ghostPart:Destroy() end) end
        if anchorPart and anchorPart.Parent then pcall(function() anchorPart:Destroy() end) end
        if blockFolder and blockFolder.Parent then pcall(function() blockFolder:Destroy() end) end
        ghostPart = nil
        ghostBox = nil
        anchorPart = nil
        anchorBox = nil
        regionBox = nil
        blockFolder = nil
        anchorCell = nil
        lastPreviewCell = nil
        equippedToolMode = nil
        table.clear(savedSchematic)
        table.clear(blockMap)
        table.clear(undoStack)
        table.clear(redoStack)
    end

    local prevUnload = Ryn.Unload
    function Ryn:Unload(...)
        Builder:Destroy()
        if type(prevUnload) == "function" then
            return prevUnload(self, ...)
        end
    end

    Ryn.Builder = Builder
    return Builder
end
