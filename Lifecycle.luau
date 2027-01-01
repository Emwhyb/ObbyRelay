-- Inserted into Smoke.luau by test.mjs. Storage is entirely in memory.
Courses.saveRecords = true
local reads, writes, waits, indexes = {}, {}, {}, {}
local pauseIndex = false
local refreshes, lookups, pauseNames = {}, {}, false
local page = {{key="42",value=1234}}
local saved, ranks, failures = {}, {}, {}
local function hold(queue)
    table.insert(queue, coroutine.running())
    coroutine.yield()
end
function players:GetNameFromUserIdAsync(id)
    if pauseNames then hold(lookups) end
    if id == 43 then error("name lookup unavailable") end
    return "Runner" .. id
end
local function release(queue, index)
    local thread = table.remove(queue, index or 1)
    assert(thread, "No pending operation")
    step(thread)
end
task.spawn = function(fn, ...)
    local thread = coroutine.create(fn)
    local ok, message = coroutine.resume(thread, ...)
    assert(ok, tostring(message))
    return thread
end
task.wait = function(seconds)
    if seconds == 90 then hold(refreshes)
    elseif seconds == 1 or seconds == 2 then hold(waits)
    else coroutine.yield() end
end
local function fail(key)
    if (failures[key] or 0) > 0 then
        failures[key] -= 1
        error("simulated outage")
    end
end
function game.DataStoreService:GetDataStore(_, scope)
    return {
        GetAsync = function(_, id)
            local key = scope .. "/" .. id
            local snapshot = saved[key]
            hold(reads)
            fail("read")
            return snapshot
        end,
        UpdateAsync = function(_, id, transform)
            local key = scope .. "/" .. id
            hold(writes)
            fail("write")
            saved[key] = transform(saved[key])
            return saved[key]
        end,
    }
end
function game.DataStoreService:GetOrderedDataStore(_, scope)
    return {
        GetSortedAsync = function(_, ascending, limit)
            assert(ascending and limit == 5)
            if scope ~= Courses.courses[1].id then return {GetCurrentPage=function() return {} end} end
            fail("board")
            return {GetCurrentPage=function() return page end}
        end,
        UpdateAsync = function(_, id, transform)
            local key = scope .. "/" .. id
            if pauseIndex then hold(indexes) end
            fail("index")
            ranks[key] = transform(ranks[key])
            return ranks[key]
        end,
    }
end
local function key(id)
    return Courses.courses[1].id .. "/" .. id
end
local function record(spacing)
    local splits = {}
    for i = 1, #Courses.courses[1].route do splits[i] = (i-1)*spacing end
    return {version=1, time=splits[#splits], splits=splits}
end
failures.board = 3
saved[key(1)] = record(4)
saved[key(2)] = record(2)
-- RUN_SCENARIO
local function race(p, spacing)
    for i = 1, length do
        now += spacing-1
        land(p,1,i)
    end
    return table.remove(delays)
end
local function exhaust(queue)
    for i = 1, 3 do
        release(queue)
        if i < 3 then release(waits) end
    end
end
local function status(p) return p:GetAttribute("RelayStatus") end
local baseTime = length-1
assert(#reads == 2 and status(one) == "Loading")
-- Simulate a real refresh cycle without changing attributes on the player.
local mode, rows = find("BoardMode"), find("Rows")
mode.Activated:Fire()
local initial = "1.  Runner42    1.234s"
assert(rows.Text == "Loading leaderboard")
release(waits)
release(waits)
assert(rows.Text == "Temporarily unavailable")
release(refreshes,#refreshes)
assert(rows.Text == initial and #refreshes == #Courses.courses)
for _ = 1,2 do
    failures.board = 3
    release(refreshes,#refreshes)
    release(waits)
    release(waits)
    assert(rows.Text == "Last known results\n" .. initial, "failed refresh discarded useful results")
end
page = {{key="42",value=1100},{key="43",value=1540}}
release(refreshes,#refreshes)
assert(rows.Text == "1.  Runner42    1.100s\n2.  Racer    1.540s", "global refresh did not recover")
mode.Activated:Fire()
assert(rows.Text == "No finishes yet")
-- Finish twice, then complete writes newest first. The stale load and save
-- must not reset the better time, the current timer or the final save status.
local expireOld = race(one,3)
remote:FireServer("restart")
local expireFast = race(one,1)
assert(#writes == 2 and status(one) == "Saving")
release(writes,2)
release(reads)
expireOld()
assert(one:GetAttribute("RelayTime") == baseTime and status(one) == "Saved")
assert(one:GetAttribute("Best") == baseTime and ranks[key(1)] == baseTime*1000)
failures.write = 3
exhaust(writes)
assert(status(one) == "Saved")
expireFast()
race(one,2)()
assert(#writes == 0, "obsolete failure scheduled a redundant save")

-- A faster remote lap loaded mid-race must update both the best and delta.
land(two,1,1)
if length > 2 then land(two,1,2) end
release(reads)
assert(two:GetAttribute("Best") == 2*baseTime)
if length > 2 then assert(two:GetAttribute("RelayDelta") == -1) end
for i = two:GetAttribute("Gate")+1,length do land(two,1,i) end
table.remove(delays)()
failures.write = 3
exhaust(writes)
assert(status(two) == "Save failed" and saved[key(2)].time == 2*baseTime)
race(two,3)()
assert(#writes == 1 and status(two) == "Saving")
release(writes)
assert(status(two) == "Saved" and saved[key(2)].time == baseTime)
assert(saved[key(2)].splits[2] == 1 and ranks[key(2)] == baseTime*1000)

-- Rejoin with the same user ID while callbacks for a prior player still exist.
local gone = makePlayer(3)
players.PlayerAdded:Fire(gone)
local expired = race(gone,2)
players.PlayerRemoving:Fire(gone)
local replacement = makePlayer(3)
players.PlayerAdded:Fire(replacement)
land(replacement,1,1)
release(reads)
release(writes)
expired()
assert(status(replacement) == "Loading" and replacement:GetAttribute("Gate") == 1)
assert(not replacement:GetAttribute("Best") and saved[key(3)].time == baseTime*2)
assert(not string.find(find("Rows").Text, "Player3"))
release(reads)
assert(status(replacement) == "Online")
assert(replacement:GetAttribute("Best") == baseTime*2, "stale snapshot lost a confirmed best")
assert(replacement:GetAttribute("Gate") == 1 and replacement:GetAttribute("RelayWins") == 0)

-- Reverse the completion order. The returning racer already has an active
-- stopwatch when the prior player's successful write finally returns.
local previous = makePlayer(5)
players.PlayerAdded:Fire(previous)
release(reads)
local finishPrevious = race(previous,3)
players.PlayerRemoving:Fire(previous)
local nextPlayer = makePlayer(5)
players.PlayerAdded:Fire(nextPlayer)
release(reads)
land(nextPlayer,1,1)
local started = nextPlayer:GetAttribute("Started")
assert(not nextPlayer:GetAttribute("Best"))
release(writes)
finishPrevious()
assert(nextPlayer:GetAttribute("Best") == baseTime*3)
assert(nextPlayer:GetAttribute("RelayWins") == 0 and nextPlayer:GetAttribute("Started") == started)
assert(status(nextPlayer) == "Online" and nextPlayer:GetAttribute("Gate") == 1)

-- A replacement can be indexing an older snapshot when the previous
-- player finishes saving a faster result. Ignore the obsolete failure.
local old = makePlayer(8)
players.PlayerAdded:Fire(old)
release(reads)
race(old,2)()
players.PlayerRemoving:Fire(old)
saved[key(8)] = record(4)
local returned = makePlayer(8)
players.PlayerAdded:Fire(returned)
pauseIndex = true
release(reads)
assert(#indexes == 1)
pauseIndex = false
release(writes)
failures.index = 3
release(indexes)
release(waits)
release(waits)
assert(returned:GetAttribute("Best") == 2*baseTime and ranks[key(8)] == 2*baseTime*1000)
assert(status(returned) == "Online", "obsolete repair marked a confirmed ranking delayed")

-- A failed ranking operation must not lose a durable time. Retry only
-- the ordered index on a slower lap, never write the main record again.
local ranked = makePlayer(6)
players.PlayerAdded:Fire(ranked)
release(reads)
race(ranked,2)()
failures.index = 3
release(writes)
release(waits)
release(waits)
assert(status(ranked) == "Board delayed" and not ranks[key(6)])
assert(saved[key(6)].time == 2*baseTime)
pauseIndex = true
race(ranked,3)()
assert(#indexes == 1 and #writes == 0)
race(ranked,4)()
assert(#indexes == 1, "duplicate repair during pending index")
pauseIndex = false
release(indexes)
assert(status(ranked) == "Saved" and ranks[key(6)] == 2*baseTime*1000)

-- An interrupted repair that resumes after a newer best cannot change
-- the ranking, timer, or save status for the new record.
local repaired = makePlayer(7)
saved[key(7)] = record(4)
players.PlayerAdded:Fire(repaired)
failures.index = 3
release(reads)
release(waits)
release(waits)
assert(status(repaired) == "Board delayed")
pauseIndex = true
race(repaired,5)()
assert(#indexes == 1)
pauseIndex = false
race(repaired,2)()
release(writes)
assert(status(repaired) == "Saved")
failures.index = 3
release(indexes)
release(waits)
release(waits)
assert(status(repaired) == "Saved" and ranks[key(7)] == 2*baseTime*1000)
race(repaired,3)()
assert(#waits + #writes + #indexes == 0)

if #Courses.courses > 1 then
    -- A completed write on one course must not replace another course's
    -- board, timer or pending load. Exercise the real HUD on player one.
    page = {{key="44",value=1050}}
    pauseNames = true
    release(refreshes,#refreshes)
    assert(#lookups == 1)
    mode.Activated:Fire()
    local finish = race(one,0.5)
    assert(#writes == 1)
    remote:FireServer("course",2)
    land(one,2,1)
    local startOther = one:GetAttribute("Started")
    pauseNames = false
    release(lookups)
    assert(rows.Text == "No finishes yet", "late global refresh crossed courses")
    release(writes)
    finish()
    assert(status(one) == "Loading" and one:GetAttribute("Gate") == 1)
    assert(one:GetAttribute("RelayLane") == 2 and one:GetAttribute("Started") == startOther)
    assert(not one:GetAttribute("Best") and not string.find(find("Rows").Text,"Player1"))
    release(reads)
    remote:FireServer("course",1)
    assert(one:GetAttribute("Best") == baseTime/2 and status(one) == "Saved")
    assert(rows.Text == "1.  Runner44    1.050s")
    mode.Activated:Fire()
    assert(one:GetAttribute("Gate") == 0 and string.find(find("Rows").Text,"Player1"))
end

-- A successful read of an older record cannot clear a failed write.
-- A restart during either request must preserve the actionable HUD state.
local unlucky = makePlayer(12)
players.PlayerAdded:Fire(unlucky)
failures.read = 3
exhaust(reads)
assert(status(unlucky) == "Load failed")
race(unlucky,2)()
failures.write = 3
exhaust(writes)
assert(status(unlucky) == "Save failed")
saved[key(12)] = record(4)
remote.OnServerEvent:Fire(unlucky,"restart")
assert(#reads == 1)
release(reads)
assert(status(unlucky) == "Save failed", "read concealed an unsaved personal best")
assert(unlucky:GetAttribute("Best") == 2*baseTime and not ranks[key(12)])
race(unlucky,3)()
release(writes)
assert(status(unlucky) == "Saved" and saved[key(12)].time == 2*baseTime)

-- Failure of a read during a concurrent failed save must allow another
-- read. A faster remote record makes retrying the slower local lap moot.
local parallel = makePlayer(13)
players.PlayerAdded:Fire(parallel)
race(parallel,3)()
failures.write = 3
exhaust(writes)
failures.read = 3
exhaust(reads)
saved[key(13)] = record(1)
remote.OnServerEvent:Fire(parallel,"restart")
assert(#reads == 1, "failed overlapping read was never retried")
release(reads)
assert(parallel:GetAttribute("Best") == baseTime and status(parallel) == "Online")
assert(ranks[key(13)] == baseTime*1000)
race(parallel,2)()
assert(#writes == 0, "already durable faster result retried")

local offline = makePlayer(4)
players.PlayerAdded:Fire(offline)
failures.read = 3
exhaust(reads)
assert(status(offline) == "Load failed")
if #Courses.courses > 1 then
    remote.OnServerEvent:Fire(offline,"course",2)
    now += 1
    remote.OnServerEvent:Fire(offline,"course",1)
    assert(#reads == 2 and status(offline) == "Loading")
    release(reads)
    assert(status(offline) == "Loading")
    release(reads)
    assert(status(offline) == "Online")
end

-- The replacement read exhausts all attempts before the old write
-- completes. A confirmed result is still usable without another restart.
local pending = makePlayer(11)
players.PlayerAdded:Fire(pending)
release(reads)
race(pending,2)()
players.PlayerRemoving:Fire(pending)
local back = makePlayer(11)
players.PlayerAdded:Fire(back)
failures.read = 3
exhaust(reads)
assert(status(back) == "Load failed")
land(back,1,1)
local before = back:GetAttribute("Started")
release(writes)
assert(back:GetAttribute("Best") == baseTime*2, "confirmed best hidden after failed read")
assert(back:GetAttribute("Gate") == 1 and back:GetAttribute("Started") == before)
assert(status(back) == "Load failed")
remote.OnServerEvent:Fire(back,"restart")
assert(#reads == 1)
release(reads)
assert(status(back) == "Online" and back:GetAttribute("Best") == baseTime*2)

-- A failed lap remains dirty even after switching to another course.
local function dirtyPlayer(id)
    local p = makePlayer(id)
    players.PlayerAdded:Fire(p)
    release(reads)
    race(p,3)()
    failures.write = 3
    exhaust(writes)
    assert(status(p) == "Save failed" and not saved[key(id)])
    if #Courses.courses > 1 then
        remote.OnServerEvent:Fire(p,"course",2)
        release(reads)
        assert(p:GetAttribute("RelayLane") == 2)
    end
    return p
end
local departing = dirtyPlayer(9)
players.PlayerRemoving:Fire(departing)
assert(#writes == 1, "failed best abandoned on leave")
players.PlayerRemoving:Fire(departing)
assert(#writes == 1)
release(writes)
assert(saved[key(9)].time == baseTime*3 and ranks[key(9)] == baseTime*3000)
assert(not string.find(find("Rows").Text,"Player9"))
local last = dirtyPlayer(10)

-- Closing waits for the in-flight record even if ranking updates fail.
local finishAtShutdown = race(offline,2)
local beforeClose = shared:GetAttribute("Global1")
page = {{key="45",value=990}}
pauseNames = true
release(refreshes,#refreshes)
assert(#lookups == 1)
local closingThread = start(game.close)
release(lookups)
assert(shared:GetAttribute("Global1") == beforeClose, "leaderboard published after shutdown")
assert(coroutine.status(closingThread) == "suspended")
finishAtShutdown()
assert(offline:GetAttribute("RelayTime") == 2*baseTime, "stale finish reset during shutdown")
assert(#writes == 2, "shutdown must retry failed times but not duplicate pending writes")
players.PlayerRemoving:Fire(last)
assert(#writes == 2)
release(writes,2)
assert(saved[key(10)].time == baseTime*3)
step(closingThread)
assert(coroutine.status(closingThread) == "suspended")
failures.index = 3
release(writes)
release(waits)
release(waits)
step(closingThread)
assert(coroutine.status(closingThread) == "dead")
assert(status(offline) == "Board delayed" and saved[key(4)].time == baseTime*2)
assert(#reads + #writes + #waits + #indexes == 0)
print("Delayed reads, reordered saves, retry, rejoin, global refresh and shutdown passed")
