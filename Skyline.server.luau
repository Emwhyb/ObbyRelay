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
    -- Keep only this lane's last completed snapshot. Never overwrite
    -- it with an outage message, even after repeated failed refreshes.
    local last
    while not closing do
        local ok, rows = store:top(5)
        if closing then return end
        if ok then
            for _, row in ipairs(rows) do
                local found, name = pcall(function() return Players:GetNameFromUserIdAsync(row.id) end)
                if closing then return end
                row.name = found and name or "Racer"
            end
            last = formatBoard(rows)
        end
        local display = ok and last or (last and "Last known results\n" .. last) or "Temporarily unavailable"
        network:SetAttribute("Global" .. lane, display)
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

-- Index retries are separate from record saves. A slow retry must never
-- report on, or replace, a newer record. The ordered store also keeps min.
local function repair(player, session, lane)
    local run = session.runs[lane]
    local pending = run.pendingIndex
    if not pending or pending.busy or closing then return end
    pending.busy = true
    saving += 1
    task.spawn(function()
        local ok, indexed = pcall(function()
            return stores[lane]:index(player.UserId, pending.record)
        end)
        saving -= 1
        if sessions[player] ~= session or run.pendingIndex ~= pending then return end
        pending.busy = false
        if ok and indexed then
            run.pendingIndex = nil
            run.status = pending.success
        else
            run.status = "Board delayed"
        end
        if session.lane == lane then sync(player, session) end
    end)
end

-- An account may reconnect to this server while a prior write is in flight.
-- Only the confirmed record crosses sessions. Wins, revisions, save tickets
-- and current race state always belong to the new Player.
local function confirmedAfterLeave(id, lane, saved, indexed)
    for player, session in pairs(sessions) do
        if player.UserId == id then
            local run = session.runs[lane]
            if not Records.valid(saved, run.count) then return end
            -- nil means unvisited. A failed read (false) is complete,
            -- so display the confirmed result while keeping read retry enabled.
            if run.loaded == nil or run.reading then
                if not run.confirmed or saved.time < run.confirmed.time then
                    run.confirmed = saved
                end
            elseif Records.apply(run, saved) then
                if indexed and run.pendingIndex then
                    -- A repair for the slower snapshot can still be in flight.
                    run.pendingIndex = nil
                    run.status = "Online"
                elseif not indexed and run.loaded and not run.retryBest and run.status ~= "Saving" then
                    run.pendingIndex = {record = saved, success = "Online"}
                    repair(player, session, lane)
                end
                localBoard(lane)
                if session.lane == lane then sync(player, session) end
            end
            return
        end
    end
end

local function load(player, session)
    local lane, run = session.lane, session:current()
    local store = stores[lane]
    if run.loaded or run.reading or run.status == "Saving" or not store or player.UserId <= 0 then return end
    -- The HUD status belongs to the outstanding write if there is one.
    -- Track read progress independently so a failed read stays retryable.
    run.reading = true
    if not run.retryBest then run.status = "Loading" end
    task.spawn(function()
        local ok, saved = store:read(player.UserId, run.count)
        if sessions[player] ~= session then return end
        run.reading = false
        run.loaded = run.loaded or ok
        if run.confirmed then
            saved = Records.merge(saved, run.confirmed, run.count)
            run.confirmed = nil
        end
        if saved then Records.apply(run, saved) end
        -- A faster or equal durable result supersedes the failed write.
        if run.retryBest and ok and saved and saved.time <= run.best then
            run.retryBest = false
            run.status = "Loading"
        end
        if run.status == "Loading" then
            run.status = ok and "Online" or "Load failed"
            if ok and saved then
                run.pendingIndex = {record = saved, success = "Online"}
                repair(player, session, lane)
            end
        end
        localBoard(lane)
        if session.lane == lane then sync(player, session) end
    end)
end

local function save(player, session, lane)
    local run = session.runs[lane]
    local store = stores[lane]
    if not store or player.UserId <= 0 then return end
    local record = Records.snapshot(run)
    local id = player.UserId
    run.ticket = (run.ticket or 0) + 1
    local ticket = run.ticket
    run.pendingIndex = nil
    run.status = "Saving"
    run.retryBest = false
    saving += 1
    task.spawn(function()
        local ok, saved, indexed = pcall(function() return store:save(id, run.count, record) end)
        saving -= 1
        if sessions[player] ~= session then
            if ok and saved then confirmedAfterLeave(id, lane, saved, indexed) end
            return
        end
        if ok and saved then Records.apply(run, saved) end
        if run.ticket == ticket then
            if not ok or not saved then
                run.status = "Save failed"
                run.retryBest = true
            else
                -- UpdateAsync returned the merged record, so no initial
                -- read is needed even if an earlier request timed out.
                run.loaded = true
                run.status = indexed and "Saved" or "Board delayed"
                if not indexed then run.pendingIndex = {record = saved, success = "Saved"} end
            end
        end
        localBoard(lane)
        if session.lane == lane then sync(player, session) end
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
        -- Retry a failed best on the next finish, even when that lap was slower.
        -- save() snapshots the best splits, never the most recent lap.
        if improved or session:current().retryBest then
            save(player, session, lane)
        else
            repair(player, session, lane)
        end
        localBoard(lane)
        task.delay(config.finishSeconds, function()
            if not closing and sessions[player] == session and session:expire(revision) then
                sync(player, session)
                place(player, session, player.Character)
            end
        end)
    end
    sync(player, session)
end

lanes = World.build(config, Layout, contact)
if game:GetService("RunService"):IsStudio() then
    local total = World.check(config, Layout, lanes)
    print(string.format("[ObbyRelay] Geometry OK: %d courses, %d gates. Record saving: %s",
        #config.courses, total, config.saveRecords and "requested" or "off"))
end
for lane = 1, #config.courses do
    localBoard(lane)
    if stores[lane] then
        network:SetAttribute("Global" .. lane, "Loading leaderboard")
        task.spawn(globalBoard, lane, stores[lane])
    end
end

-- Reserve one group in this demo only. Never reconfigure an existing
-- group or override body parts assigned by another controller.
local racerGroup = "ObbyRelayRacers"
local passThrough = false
if config.racersPassThrough then
    passThrough = pcall(function()
        assert(not workspace:IsCollisionGroupRegistered(racerGroup))
        workspace:RegisterCollisionGroup(racerGroup)
        workspace:CollisionGroupSetCollidable(racerGroup, racerGroup, false)
    end)
    if not passThrough then
        warn("[ObbyRelay] Racer group unavailable. Keeping normal collisions.")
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
        if sessions[player] ~= session or character ~= player.Character then return end
        if passThrough then
            local function assign(part)
                if sessions[player] == session and player.Character == character and part.Parent == character
                    and part:IsA("BasePart") and part.CollisionGroup == "Default" then
                    part.CollisionGroup = racerGroup
                end
            end
            character.ChildAdded:Connect(assign)
            for _, part in ipairs(character:GetChildren()) do assign(part) end
        end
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
-- One final bounded save per previously failed course. A pending save
-- already owns its snapshot and is counted by BindToClose.
local function flushFailed(player, session)
    for lane, run in ipairs(session.runs) do
        if run.retryBest then save(player, session, lane) end
    end
end
Players.PlayerRemoving:Connect(function(player)
    local session = sessions[player]
    if not session then return end
    sessions[player] = nil
    if not closing then flushFailed(player, session) end
    for lane = 1, #config.courses do localBoard(lane) end
end)
Players.PlayerAdded:Connect(join)
for _, player in ipairs(Players:GetPlayers()) do join(player) end
network.Parent = Shared

game:BindToClose(function()
    closing = true
    local deadline = os.clock() + 20
    for player, session in pairs(sessions) do flushFailed(player, session) end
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
