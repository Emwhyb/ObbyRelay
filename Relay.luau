-- One independent run per racer. Supply monotonic timestamps in seconds.
local Relay = {}
Relay.__index = Relay

function Relay.new(count)
    assert(type(count) == "number" and count >= 2 and count % 1 == 0, "Need at least two gates")
    return setmetatable({count = count, gate = 0, wins = 0}, Relay)
end

function Relay:touch(index, now)
    if index ~= self.gate + 1 or index > self.count then return false end
    assert(type(now) == "number" and now >= 0 and now < math.huge, "Invalid clock")
    if self.last and now < self.last then return false end
    self.last = now
    self.gate = index
    if index == 1 then
        self.start = now
        return "start"
    end
    if index == self.count then
        self.time = now - self.start
        self.best = math.min(self.best or math.huge, self.time)
        self.wins += 1
        return "finish"
    end
    return "split"
end

function Relay:reset()
    self.gate, self.start, self.time, self.last = 0, nil, nil, nil
end

return Relay
