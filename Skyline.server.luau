local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage")
local Data = game:GetService("DataStoreService")
local config = require(script.Parent.Courses)
local Layout = require(script.Parent.Layout)
local Relay = require(script.Parent.Relay)
local Session = require(script.Parent.Session)
local World = require(script.Parent.World)
local Records = require(script.Parent.Records)
local Storage = require(script.Parent.Storage)
Layout.validate(config)

local sessions, lanes, stores = {}, {}, {}
local network = Instance.new("Folder")
network.Name = "ObbyRelay"
network:SetAttribute("Count", #config.courses)
local action = Instance.new("RemoteEvent")
action.Name, action.Parent = "Action", network
local saving, closing = 0, false

for index, course in ipairs(config.courses) do
    network:SetAttribute("Title" .. index, course.title)
    network:SetAttribute("Tint" .. index, Color3.fromRGB(table.unpack(course.accent)))
    if config.saveRecords then
        local ok, adapter = pcall(function()
            return Storage.new(Records, Data:GetDataStore("RelayTimes_v1", course.id),
                Data:GetOrderedDataStore("RelayBoard_v1", course.id), task.wait)
        end)
        if ok then stores[index] = adapter else warn("Records unavailable for " .. course.id) end
    end
end

local function formatBoard(rows)
    local lines = {}
    for rank, row in ipairs(rows) do
        lines[rank] = string.format("%d.  %s    %.3fs", rank, row.name, row.time)
    end
    return #lines == 0 and "No finishes yet" or table.concat(lines, "\n")
end

local function localBoard(lane)
    local rows = {}
    for player, session in pairs(sessions) do
        local run = session.runs[lane]
        if run.best then
            table.insert(rows, {id = player.UserId, name = player.Name, time = run.best})
        end
    end
    network:SetAttribute("Local" .. lane, formatBoard(Records.rank(rows, 5)))
end

local function globalBoard(lane, store)
    while not closing do
        local ok, rows = store:top(5)
        if ok then
            for _, row in ipairs(rows) do
                local found, name = pcall(function() return Players:GetNameFromUserIdAsync(row.id) end)
                row.name = found and name or "Racer"
            end
        end
        network:SetAttribute("Global" .. lane, ok and formatBoard(rows) or "Temporarily unavailable")
        task.wait(90)
    end
end

local function sync(player, session)
    if sessions[player] ~= session then return end
    local run = session:current()
    player:SetAttribute("RelayLane", session.lane)
    player:SetAttribute("RelayCount", run.count)
    player:SetAttribute("Gate", run.gate)
    player:SetAttribute("Best", run.best)
    player:SetAttribute("Started", run.start)
    player:SetAttribute("RelayTime", run.time)
    player:SetAttribute("RelayFinished", run.time ~= nil)
    player:SetAttribute("RelayDelta", run.delta)
    player:SetAttribute("RelayWins", run.wins)
    player:SetAttribute("RelayFalls", session.falls)
    player:SetAttribute("RelayStatus", run.status)
    player:SetAttribute("Message", run.time and "Finish" or run.start and "Racing" or "Jump to START")
end

local function load(player, session)
    local lane, run = session.lane, session:current()
    local store = stores[lane]
    if run.loaded or not store or player.UserId <= 0 then return end
    run.loaded = true
    run.status = "Loading"
    task.spawn(function()
        local ok, saved = store:read(player.UserId, run.count)
        if sessions[player] ~= session then return end
        if ok and saved then Records.apply(run, saved) end
        if run.status == "Loading" then run.status = ok and "Online" or "Load failed" end
        localBoard(lane)
        sync(player, session)
        -- Repair an interrupted leaderboard write when the record is loaded again.
        if ok and saved then store:index(player.UserId, saved) end
    end)
end

local function save(player, session)
    local lane, run = session.lane, session:current()
    local store = stores[lane]
    if not store or player.UserId <= 0 then return end
    local record = Records.snapshot(run)
    local id = player.UserId
    run.ticket = (run.ticket or 0) + 1
    local ticket = run.ticket
    run.status = "Saving"
    saving += 1
    task.spawn(function()
        local ok, saved, indexed = pcall(function() return store:save(id, run.count, record) end)
        saving -= 1
        if sessions[player] ~= session then return end
        if ok and saved then Records.apply(run, saved) end
        if run.ticket == ticket then
            if not ok or not saved then
                run.status = "Save failed"
            else
                run.status = indexed and "Saved" or "Board delayed"
            end
        end
        localBoard(lane)
        sync(player, session)
    end)
end

local function place(player, session, character)
    if not character or sessions[player] ~= session or character ~= player.Character then return end
    local root = character:FindFirstChild("HumanoidRootPart")
    if not root then return end
    local pad = lanes[session.lane][session:current().gate]
    character:PivotTo(pad.CFrame + Vector3.new(0, 4, 0))
    root.AssemblyLinearVelocity = Vector3.zero
    root.AssemblyAngularVelocity = Vector3.zero
end

local function contact(lane, gate, hit)
    if closing then return end
    local character = hit.Parent
    if not character then return end
    local player = Players:GetPlayerFromCharacter(character)
    local session = player and sessions[player]
    if not session or player.Character ~= character then return end
    local human = character:FindFirstChildOfClass("Humanoid")
    local root = character:FindFirstChild("HumanoidRootPart")
    if not root or not human or human.Health <= 0 then return end
    local pad = lanes[lane][gate]
    local offset = root.Position - pad.Position
    if math.abs(offset.X) > pad.Size.X/2 + 2 or math.abs(offset.Z) > pad.Size.Z/2 + 2
        or offset.Y < 0 or offset.Y > 8 then return end
    local result, improved = session:touch(lane, gate, workspace:GetServerTimeNow())
    if not result then return end
    if result == "finish" then
        local revision = session.revision
        if improved then save(player, session) end
        localBoard(lane)
        task.delay(config.finishSeconds, function()
            if sessions[player] == session and session:expire(revision) then
                sync(player, session)
                place(player, session, player.Character)
            end
        end)
    end
    sync(player, session)
end

lanes = World.build(config, Layout, contact)
for lane = 1, #config.courses do
    localBoard(lane)
    if stores[lane] then
        network:SetAttribute("Global" .. lane, "Loading leaderboard")
        task.spawn(globalBoard, lane, stores[lane])
    end
end

local function join(player)
    if sessions[player] then return end
    local session = Session.new(Relay, config)
    sessions[player] = session
    for i, run in ipairs(session.runs) do
        run.status = "Session only"
        if config.saveRecords and not stores[i] then run.status = "Offline" end
    end
    player.RespawnLocation = lanes[1][0]
    load(player, session)
    sync(player, session)
    local function spawn(character)
        if character:WaitForChild("HumanoidRootPart", 8) then place(player, session, character) end
    end
    player.CharacterAdded:Connect(spawn)
    if player.Character then task.spawn(spawn, player.Character) end
end

action.OnServerEvent:Connect(function(player, kind, index)
    local session = sessions[player]
    if closing or not session or not session:action(kind, index, workspace:GetServerTimeNow()) then return end
    player.RespawnLocation = lanes[session.lane][0]
    load(player, session)
    sync(player, session)
    place(player, session, player.Character)
end)
Players.PlayerRemoving:Connect(function(player)
    sessions[player] = nil
    for lane = 1, #config.courses do localBoard(lane) end
end)
Players.PlayerAdded:Connect(join)
for _, player in ipairs(Players:GetPlayers()) do join(player) end
network.Parent = Shared

game:BindToClose(function()
    closing = true
    local deadline = os.clock() + 20
    while saving > 0 and os.clock() < deadline do task.wait(0.1) end
end)

-- One server loop catches falls even if no collision event fires.
while not closing do
    task.wait(0.15)
    for player, session in pairs(sessions) do
        local character = player.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if root and root.Position.Y < 38 then
            if session:current().start and not session:current().time then session.falls += 1 end
            place(player, session, character)
            sync(player, session)
        end
    end
end
