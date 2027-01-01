-- Runs in the standalone Luau CLI or via node test.mjs.
local Relay = require("./Relay")
local Session = require("./Session")
local Layout = require("./Layout")
local Courses = require("./Courses")
local Records = require("./Records")
local Storage = require("./Storage")

Layout.validate(Courses)
local function reject(change)
    local config = table.clone(Courses)
    config.courses = table.clone(Courses.courses)
    config.courses[1] = table.clone(config.courses[1])
    change(config.courses[1])
    assert(not pcall(Layout.validate, config))
end
reject(function(c) c.route = {{0,0}} end)
reject(function(c) c.route = {{0,0}, {0,8}} end)
reject(function(c) c.stride = c.depth end)
reject(function(c) c.accent = {265,0,0} end)
reject(function(c) c.id = "bad key" end)
if #Courses.courses > 1 then
    reject(function(c) c.id = Courses.courses[2].id end)
end

for i, course in ipairs(Courses.courses) do
    local session = Session.new(Relay, Courses)
    if i ~= 1 then assert(session:action("course", i, 1)) end
    local run = session:current()
    local revision = session.revision
    for j, pos in ipairs(course.route) do
        local x,y,z = Layout.position(course,i,j)
        assert(x == (i-1)*80 + pos[1] and y == 60+pos[2] and z == -(j-1)*course.stride)
        local event, improved = session:touch(i, j, 10+j)
        assert(event == (j == 1 and "start" or j == #course.route and "finish" or "split"))
        assert(improved == (j == #course.route))
        assert(not session:touch(i,j,10+j))
    end
    assert(run.wins == 1)
    local best = run.best
    assert(session:expire(revision))
    assert(not session:expire(revision))
    assert(run.best == best and run.gate == 0)
end

local testConfig = {courses = {{route = {1,2}}, {route = {1,2,3}}}}
local s = Session.new(Relay, testConfig)
assert(not s:action("finish", 0, 1))
for _, bad in ipairs({0,3,1.5,"2",{},0/0,math.huge}) do assert(not s:action("course",bad,1)) end
assert(not s:touch(2,1,2))
s:touch(1,1,2)
s:touch(1,2,5)
local oldRevision = s.revision
assert(s:action("course",2,6))
assert(not s:action("restart",nil,6.1))
for gate = 1,3 do s:touch(2,gate,6+gate) end
assert(not s:expire(oldRevision) and s:current().time == 2)
assert(s:action("course",1,11))
assert(s:current().best == 3 and s:current().gate == 0)
assert(s:action("restart", nil, 12))

local run = Relay.new(3)
for gate = 1,3 do run:touch(gate, gate*2) end
local saved = Records.snapshot(run)
run:reset()
assert(saved.splits[2] == 2)
assert(Records.valid(saved,3) and not Records.valid(saved,4))
for _, bad in ipairs({false,{}, {version=1,time=3,splits={0,4,3}},
    {version=1,time=4,splits={0,0/0,4}}, {version=1,time=5,splits={1,2,5}},
    {version=2,time=3,splits={0,2,3}}, {version=1,time=2,splits={0,1,3}}}) do
    assert(not Records.valid(bad,3))
    assert(not pcall(Records.merge, bad, saved, 3))
end
local fast = {version=1,time=3,splits={0,1,3}}
assert(Records.merge(saved,fast,3) == fast)
assert(Records.merge(fast,saved,3) == fast)
run:touch(1,10)
run:touch(2,12)
assert(Records.apply(run,fast) and run.delta == 1)
assert(not Records.apply(run,saved) and run.best == 3)
assert(Records.milliseconds(0.0001) == 1 and Records.milliseconds(1.2346) == 1235)
local input = {{time=2,id=10},{time=1,id=9},{time=1,id=2}}
local ranked = Records.rank(input,2)
assert(#ranked == 2 and ranked[1].id == 2 and ranked[2].id == 9 and #input == 3)

local function fake()
    local store = {data = {}, failures = 0}
    function store:GetAsync(key)
        if self.failures > 0 then
            self.failures -= 1
            error("Service unavailable")
        end
        return self.data[key]
    end
    function store:UpdateAsync(key, transform)
        self.data[key] = transform(self:GetAsync(key))
        return self.data[key]
    end
    function store:GetSortedAsync(ascending, limit)
        assert(ascending and limit == 5)
        return {GetCurrentPage=function() return {{key="42",value=self.data["42"]}} end}
    end
    return store
end

local main, ordered, slept = fake(), fake(), 0
local adapter = Storage.new(Records, main, ordered, function(seconds) slept += seconds end)
local ok, empty = adapter:read(42,3)
assert(ok and empty == nil)
main.failures = 2
local result, indexed = adapter:save(42,3,saved)
assert(indexed and result.time == 4 and slept == 3)
ordered.failures = 3
result, indexed = adapter:save(42,3,fast)
assert(not indexed and result.time == 3 and main.data["42"].time == 3)
result, indexed = adapter:save(42,3,saved)
assert(indexed and result.time == 3 and ordered.data["42"] == 3000)
ordered.data["42"] = 2500
adapter:save(42,3,saved)
local success, top = adapter:top(5)
assert(success and top[1].id == 42 and top[1].time == 2.5)
-- Invalid rows must not hide the valid records on the same page.
function ordered:GetSortedAsync()
    return {GetCurrentPage=function() return {
        {key="0",value=1}, {key="2",value="bad"}, {key="3",value=-1},
        {key="4.5",value=2}, {key="5",value=2500},
    } end}
end
local readable, validRows = adapter:top(5)
assert(readable and #validRows == 1 and validRows[1].id == 5 and validRows[1].time == 2.5)
main.failures = 3
assert(not adapter:read(42,3))
main.data["42"] = {version=999}
assert(not adapter:read(42,3))
assert(not adapter:save(42,3,saved) and main.data["42"].version == 999)
print("Course, session, ranking and storage tests passed")
