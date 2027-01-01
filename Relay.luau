-- One independent run per racer. Supply monotonic timestamps in seconds.
local Relay = {}
Relay.__index = Relay

function Relay.new(count)
    assert(type(count) == "number" and count >= 2 and count % 1 == 0, "Need at least two gates")
    return setmetatable({count = count, gate = 0, wins = 0, splits = {}}, Relay)
end

function Relay:touch(index, now)
    if index ~= self.gate + 1 or index > self.count then return false end
    assert(type(now) == "number" and now >= 0 and now < math.huge, "Invalid clock")
    if self.last and now < self.last then return false end
    self.last = now
    self.gate = index
    if index == 1 then
        self.start = now
        self.splits[1] = 0
        return "start"
    end
    local elapsed = now - self.start
    self.splits[index] = elapsed
    -- Compare with the same gate on the fastest completed run.
    self.delta = self.bestSplits and elapsed - self.bestSplits[index]
    if index == self.count then
        self.time = elapsed
        if not self.best or elapsed < self.best then
            self.best = elapsed
            self.bestSplits = table.clone(self.splits)
        end
        self.wins += 1
        return "finish"
    end
    return "split"
end

function Relay:reset()
    self.splits, self.delta = {}, nil
    self.gate, self.start, self.time, self.last = 0, nil, nil, nil
end

return Relay
