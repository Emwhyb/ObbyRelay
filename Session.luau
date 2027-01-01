-- Stateful decisions live here. The Roblox server supplies all times and touches.
local Session = {}
Session.__index = Session

function Session.new(relay, config)
    local self = setmetatable({lane = 1, revision = 0, nextAction = 0,
        runs = {}, falls = 0, config = config}, Session)
    for index, course in ipairs(config.courses) do
        self.runs[index] = relay.new(#course.route)
    end
    return self
end

function Session:current()
    return self.runs[self.lane]
end

function Session:restart(lane)
    self:current():reset()
    self.lane = lane
    self.falls = 0
    self.revision += 1
end

-- Only intentional actions reset progress. The client cannot set a gate or time.
function Session:action(action, value, now)
    if now < self.nextAction then return false end
    local lane = self.lane
    if action == "course" then
        if type(value) ~= "number" or value % 1 ~= 0 or not self.runs[value] or lane == value then
            return false
        end
        lane = value
    elseif action ~= "restart" then
        return false
    end
    self.nextAction = now + 0.75
    self:restart(lane)
    return true
end

function Session:touch(lane, gate, now)
    if lane ~= self.lane then return false end
    local run = self:current()
    local old = run.best
    local result = run:touch(gate, now)
    return result, result == "finish" and old ~= run.best
end

function Session:expire(revision)
    if revision ~= self.revision or not self:current().time then return false end
    self:restart(self.lane)
    return true
end

return Session
