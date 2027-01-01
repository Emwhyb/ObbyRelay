-- Geometry is generated on the server. Decorative parts never trigger checkpoints.
local World = {}
local ink = Color3.fromRGB(26, 34, 55)
local slate = Color3.fromRGB(62, 77, 106)
local white = Color3.fromRGB(236, 244, 255)
local gold = Color3.fromRGB(255, 201, 82)

local function part(parent, name, position, size, color, solid, class)
    local p = Instance.new(class or "Part")
    p.Name, p.Anchored, p.Size, p.Position = name, true, size, position
    p.CanCollide, p.CanTouch, p.CanQuery = solid == true, solid == true, solid == true
    p.Material, p.Color = Enum.Material.SmoothPlastic, color
    p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
    p.Parent = parent
    return p
end

local function light(parent, pos, size, tint)
    local p = part(parent, "Inlay", pos, size, tint)
    p.Material = Enum.Material.Neon
    p.CastShadow = false
    return p
end

local function flag(pad, title, tint, height)
    local sign = Instance.new("BillboardGui")
    sign.Size, sign.StudsOffset = UDim2.fromOffset(120, 30), Vector3.new(0, height, 0)
    sign.MaxDistance, sign.Parent = 35, pad
    local label = Instance.new("TextLabel")
    label.Size, label.BackgroundTransparency = UDim2.fromScale(1, 1), 0.1
    label.Text, label.BackgroundColor3, label.TextColor3 = title, ink, tint
    label.Font, label.TextSize, label.Parent = Enum.Font.GothamBold, 16, sign
    Instance.new("UICorner", label).CornerRadius = UDim.new(0, 8)
end

local function arch(parent, pos, width, tint)
    for _, side in ipairs({-1, 1}) do
        local post = pos + Vector3.new(side * (width / 2 + 0.35), 4.2, 0)
        part(parent, "Arch", post, Vector3.new(0.7, 9, 1), ink)
        light(parent, post + Vector3.new(0, 0, 0.52), Vector3.new(0.23, 8, 0.06), tint)
    end
    light(parent, pos + Vector3.new(0, 8.8, 0), Vector3.new(width + 1.4, 0.35, 1), tint)
end

function World.build(config, layout, touched)
    local root = Instance.new("Folder")
    root.Name, root.Parent = "ObbyRelay", workspace
    local lanes = {}
    for i, course in ipairs(config.courses) do
        local lane = Instance.new("Folder")
        lane.Name, lane.Parent = course.id, root
        local color = Color3.fromRGB(table.unpack(course.accent))
        local start = Vector3.new(layout.position(course, i, 1))
        local lobby = part(lane, "Lobby", start + Vector3.new(0, 0, course.depth/2 + 11),
            Vector3.new(18, 1, 16), ink, true, "SpawnLocation")
        lobby.Neutral, lobby.Duration = true, 0
        light(lane, lobby.Position + Vector3.new(0, 0.52, -7.7), Vector3.new(17, 0.05, 0.45), color)
        local gates = {[0] = lobby}
        lanes[i] = gates
        for j = 1, #course.route do
            local pos = Vector3.new(layout.position(course, i, j))
            local width, depth = course.width, course.depth
            local finish = j == #course.route
            local tint = finish and gold or color
            local pad = part(lane, "Gate" .. j, pos, Vector3.new(width, 1, depth), ink, true)
            gates[j] = pad
            pad:SetAttribute("GateIndex", j)
            pad:SetAttribute("CourseId", course.id)
            part(lane, "Base", pos - Vector3.new(0, 1, 0), Vector3.new(width-1, 1, depth-1), slate)
            light(lane, pos + Vector3.new(0, 0.52, -depth/2+0.3), Vector3.new(width-0.5, 0.05, 0.38), tint)
            light(lane, pos + Vector3.new(0, -0.1, depth/2+0.02), Vector3.new(width-1, 0.32, 0.05), tint)
            for _, side in ipairs({-1, 1}) do
                local arrow = light(lane, pos + Vector3.new(0.56*side, 0.52, 0), Vector3.new(0.32, 0.05, 1.7), white)
                arrow.Orientation = Vector3.new(0, 45*side, 0)
            end
            if finish or j == 1 then arch(lane, pos, width, tint) end
            flag(pad, finish and "FINISH" or j == 1 and "START" or string.format("%02d", j), tint,
                (finish or j == 1) and 7 or 3.5)
            pad.Touched:Connect(function(hit) touched(i, j, hit) end)

            -- Decorative skyline stays outside the racing lane.
            local side = j % 2 == 0 and 1 or -1
            local h = 22 + (j*17 + i*3) % 47
            local center = Vector3.new(start.X + side*32, h/2-4, pos.Z)
            part(lane, "Tower", center, Vector3.new(8, h, 9), slate)
            light(lane, center + Vector3.new(0, h/2, 0), Vector3.new(8.1, 0.35, 9.1), color)
        end
    end
    return lanes
end

-- Check the actual generated instances in Studio, not just the input data.
local function matches(v, x, y, z)
    return math.abs(v.X-x) < 0.01 and math.abs(v.Y-y) < 0.01 and math.abs(v.Z-z) < 0.01
end

function World.check(config, layout, lanes)
    local count = 0
    for lane, course in ipairs(config.courses) do
        local gates = lanes[lane]
        local spawn = gates and gates[0]
        assert(spawn and spawn.ClassName == "SpawnLocation" and spawn.Enabled and
            spawn.Neutral and spawn.Anchored and spawn.CanCollide, course.id .. ": unusable lobby spawn")
        local folder = spawn.Parent
        assert(folder and folder.Name == course.id and folder.Parent and
            folder.Parent.Name == "ObbyRelay" and folder.Parent.Parent == workspace,
            course.id .. ": detached course")
        local sx, sy, sz = layout.position(course, lane, 1)
        assert(matches(spawn.Size, 18, 1, 16) and
            matches(spawn.Position, sx, sy, sz + course.depth/2 + 11),
            course.id .. ": incorrect lobby size or position")
        for i = 1, #course.route do
            local pad = gates[i]
            local label = course.id .. " gate " .. i
            assert(pad and pad.Parent == spawn.Parent and pad.Anchored and
                pad.CanTouch and pad.CanCollide, label .. ": missing or inactive pad")
            assert(pad:GetAttribute("GateIndex") == i and pad:GetAttribute("CourseId") == course.id,
                label .. ": incorrect checkpoint identity")
            local x, y, z = layout.position(course, lane, i)
            assert(matches(pad.Size, course.width, 1, course.depth), label .. ": unexpected size")
            assert(matches(pad.Position, x, y, z), label .. ": unexpected position")
            count += 1
        end
    end
    return count
end

return World
