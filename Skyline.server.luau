-- Put this Script and the Relay ModuleScript together in ServerScriptService.
local Players = game:GetService("Players")
local Relay = require(script.Parent.Relay)
local runs, gates = {}, {}
local route = {0, 4, 0, -5, -2, 4, 6, 1, -4, 0}
local total = #route
local world = Instance.new("Folder")
world.Name = "Skyline"
world.Parent = workspace
local mint = Color3.fromRGB(60, 245, 201)
local gold = Color3.fromRGB(255, 183, 71)
local ink = Color3.fromRGB(24, 32, 59)

local function block(kind, name, size, pos, color)
    local p = Instance.new(kind)
    p.Name, p.Size, p.Position = name, size, pos
    p.Anchored, p.Color, p.Material = true, color, Enum.Material.SmoothPlastic
    p.Parent = world
    return p
end

local spawnPad = block("SpawnLocation", "Lobby", Vector3.new(16, 1, 16), Vector3.new(0, 60, 15), ink)
spawnPad.Neutral = true
spawnPad.Duration = 0

local function racer(hit)
    local avatar = hit.Parent
    if not avatar then return end
    local player = Players:GetPlayerFromCharacter(avatar)
    local human = avatar:FindFirstChildOfClass("Humanoid")
    if player and player.Character == avatar and human and human.Health > 0 then
        return player, runs[player]
    end
end

local function place(player, character)
    local run = runs[player]
    if not run or character ~= player.Character then return end
    local pad = gates[run.gate] or spawnPad
    character:PivotTo(pad.CFrame + Vector3.new(0, 4, 0))
    local root = character:FindFirstChild("HumanoidRootPart")
    if root then root.AssemblyLinearVelocity = Vector3.zero end
end

local function update(player, run, message)
    player:SetAttribute("Gate", run.gate)
    player:SetAttribute("Best", run.best)
    player:SetAttribute("Message", message)
    player:SetAttribute("Started", run.start)
    player:SetAttribute("RelayFinished", run.time ~= nil)
    player:SetAttribute("RelayDelta", run.delta)
end

for i, x in ipairs(route) do
    local pos = Vector3.new(x, 60, -(i - 1) * 12)
    local color = i == total and gold or mint
    local pad = block("Part", "Gate" .. i, Vector3.new(9, 1, 8), pos, ink)
    gates[i] = pad
    local stripe = block("Part", "Edge", Vector3.new(9, 0.14, 0.45), pos + Vector3.new(0, 0.5, -3.7), color)
    stripe.CanCollide, stripe.CanTouch, stripe.Material = false, false, Enum.Material.Neon
    local sign = Instance.new("BillboardGui")
    sign.Size, sign.StudsOffset = UDim2.fromOffset(108, 34), Vector3.new(0, 4, 0)
    sign.MaxDistance, sign.Parent = 43, pad
    local label = Instance.new("TextLabel")
    label.Size, label.BackgroundTransparency = UDim2.fromScale(1, 1), 1
    label.Text = i == 1 and "START" or i == total and "FINISH" or tostring(i)
    label.TextColor3, label.TextStrokeTransparency = color, 0.2
    label.Font, label.TextSize, label.Parent = Enum.Font.GothamBold, 21, sign

    pad.Touched:Connect(function(hit)
        local player, run = racer(hit)
        if not run then return end
        local result = run:touch(i, workspace:GetServerTimeNow())
        if not result then return end
        if result == "finish" then
            update(player, run, string.format("Finish  %.2fs", run.time))
            task.delay(4, function()
                if runs[player] ~= run then return end
                run:reset()
                update(player, run, "Jump to START")
                if player.Character then place(player, player.Character) end
            end)
        else
            update(player, run, string.format("Gate  %02d / %02d", i, total))
        end
    end)
end

local floor = block("Part", "Return", Vector3.new(350, 4, 400), Vector3.new(0, 38, -50), mint)
floor.Transparency = 1
floor.CanCollide = false
floor.Touched:Connect(function(hit)
    local player, run = racer(hit)
    if run and hit.Position.Y < 45 then place(player, player.Character) end
end)

local function join(player)
    if runs[player] then return end
    runs[player] = Relay.new(total)
    player.RespawnLocation = spawnPad
    update(player, runs[player], "Jump to START")
    local function spawnCharacter(character)
        if character:WaitForChild("HumanoidRootPart", 8) then place(player, character) end
    end
    player.CharacterAdded:Connect(spawnCharacter)
    if player.Character then task.spawn(spawnCharacter, player.Character) end
end
Players.PlayerRemoving:Connect(function(player) runs[player] = nil end)
Players.PlayerAdded:Connect(join)
for _, player in ipairs(Players:GetPlayers()) do join(player) end
