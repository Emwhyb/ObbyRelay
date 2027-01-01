-- Lightweight fixture for testing event wiring. No physics or rendering.
local function event()
    local callbacks = {}
    return {
        Connect = function(_, fn) table.insert(callbacks, fn) end,
        Fire = function(_, ...) for _, fn in ipairs(callbacks) do fn(...) end end,
    }
end
local now = 100
local Vec = {}
local Vector3Mock
function Vec.__add(a,b) return Vector3Mock(a.X+b.X, a.Y+b.Y, a.Z+b.Z) end
function Vec.__sub(a,b) return Vector3Mock(a.X-b.X, a.Y-b.Y, a.Z-b.Z) end
Vector3Mock = function(x,y,z) return setmetatable({X=x,Y=y,Z=z}, Vec) end
local Vector3 = {new=Vector3Mock,zero=Vector3Mock(0,0,0)}
local function tuple(...) return {...} end
local Color3, UDim, UDim2, Vector2 = {fromRGB=function(r,g,b) return {R=r/255,G=g/255,B=b/255} end}, {new=tuple},
    {fromOffset=tuple,fromScale=tuple,new=tuple}, {new=tuple}
local Enum = setmetatable({}, {__index=function() return setmetatable({}, {__index=function(_,k) return k end}) end})
local objects = {}
local function find(name, parent)
    for _, obj in ipairs(objects) do
        if obj.Name == name and (not parent or obj.Parent == parent) then return obj end
    end
    error("Missing object " .. name)
end
local Instance = {}
local function new(class)
    local attrs = {}
    local obj = {Enabled=true,Name=class,ClassName=class,AttributeChanged=event(),Touched=event(),Activated=event(),
        CharacterAdded=event(),ChildAdded=event(),OnServerEvent=event(),CollisionGroup="Default"}
    function obj:IsA(kind)
        return kind == self.ClassName or (kind == "BasePart" and
            (class == "Part" or class == "HumanoidRootPart"))
    end
    function obj:GetChildren()
        local list = {}
        for _, child in ipairs(objects) do
            if child.Parent == self then table.insert(list,child) end
        end
        return list
    end
    function obj:SetAttribute(key,value)
        attrs[key] = value
        self.AttributeChanged:Fire(key)
    end
    function obj:GetAttribute(key) return attrs[key] end
    function obj:WaitForChild(key) return find(key,self) end
    function obj:FindFirstChild(key) return find(key,self) end
    function obj:FindFirstChildOfClass(key) return find(key,self) end
    function obj:PivotTo(pos) find("HumanoidRootPart", self).Position = pos end
    table.insert(objects,obj)
    return setmetatable(obj, {__index=function(self,k)
        if k == "CFrame" then return self.Position end
    end})
end
Instance.new = function(class,parent)
    local obj = new(class)
    obj.Parent = parent
    return obj
end
local workspace = new("Workspace")
function workspace:GetServerTimeNow() return now end
local groups, collidable = {}, {}
local function warn(message) print(message) end
function workspace:IsCollisionGroupRegistered(name) return groups[name] == true end
function workspace:RegisterCollisionGroup(name)
    assert(not groups[name])
    groups[name] = true
end
function workspace:CollisionGroupSetCollidable(a,b,value)
    assert(a == b and groups[a])
    collidable[a] = value
end
local players = {PlayerAdded=event(),PlayerRemoving=event()}
local function makePlayer(id)
    local p = new("Player")
    p.UserId, p.Name = id, "Player" .. id
    p.Character = new("Character")
    p.Character.owner = p
    Instance.new("Humanoid",p.Character).Health = 100
    Instance.new("HumanoidRootPart",p.Character)
    Instance.new("Part",p.Character).CollisionGroup = "Custom"
    Instance.new("PlayerGui",p)
    return p
end
local one, two = makePlayer(1), makePlayer(2)
players.LocalPlayer = one
function players:GetPlayers() return {one,two} end
function players:GetPlayerFromCharacter(c) return c.owner end
local game = {Players=players,ReplicatedStorage=new("ReplicatedStorage"),DataStoreService={}}
game.RunService = {IsStudio = function() return true end}
function game:GetService(name) return assert(self[name]) end
function game:BindToClose(callback) self.close = callback end
local delays = {}
local task = {
    spawn = function(fn, ...) fn(...) end,
    delay = function(_,fn) table.insert(delays,fn) end,
    wait = function() coroutine.yield() end,
}
local function start(fn)
    local thread = coroutine.create(fn)
    local ok, message = coroutine.resume(thread)
    assert(ok, tostring(message))
    return thread
end
local function step(thread)
    local ok, message = coroutine.resume(thread)
    assert(ok, tostring(message))
end
-- MODULES
Courses.saveRecords = false
-- STORAGE_SETUP
local script = {Parent = {Relay=Relay, Courses=Courses, Layout=Layout, Storage=Storage,
    Session=Session, World=World, Records=Records}}
local require = function(module) return assert(module) end
local server = start(function()
-- SERVER
end)
local remote = find("Action")
function remote:FireServer(...) self.OnServerEvent:Fire(one,...) end
local shared = find("ObbyRelay",game.ReplicatedStorage)
local count, name = shared:GetAttribute("Count"), shared:GetAttribute("Title1")
shared:SetAttribute("Count", nil)
shared:SetAttribute("Title1", nil)
local client = start(function()
-- CLIENT
end)
assert(find("Time").Text == "Loading courses")
shared:SetAttribute("Count", count)
step(client)
assert(find("Course1").Text == "Course 1   (current)")
shared:SetAttribute("Title1", name)
assert(find("Course1").Text == name .. "   (current)")
local function land(p, lane, gate)
    local pad = find("Gate" .. gate, find(Courses.courses[lane].id))
    local root = find("HumanoidRootPart",p.Character)
    root.Position = pad.Position + Vector3.new(0,3,0)
    now += 1
    pad.Touched:Fire(root)
end
local length = #Courses.courses[1].route
-- RACE_SCENARIO
local generated = {}
for lane, course in ipairs(Courses.courses) do
    local folder = find(course.id)
    generated[lane] = {[0]=find("Lobby",folder)}
    for i = 1,#course.route do generated[lane][i] = find("Gate" .. i,folder) end
end
-- With no attributes changing, both directions must redraw immediately.
local mode, rows = find("BoardMode"), find("Rows")
local serverRows = rows.Text
assert(not mode.Interactable)
shared:SetAttribute("Global1", "World result")
mode.Activated:Fire()
assert(rows.Text == "World result", "stale board after switching to global")
mode.Activated:Fire()
assert(rows.Text == serverRows, "stale board after switching to local")
shared:SetAttribute("Global1", nil)
assert(not mode.Interactable and rows.Text == serverRows)
local originalTint = shared:GetAttribute("Tint1")
shared:SetAttribute("Tint1",Color3.fromRGB(17,24,42))
local selectedRow = find("Course1")
assert(selectedRow.BackgroundColor3.G > 0.8 and selectedRow.TextColor3.G < 0.1)
assert(find("Title",find("HUD")).TextColor3 == selectedRow.BackgroundColor3)
local bright = Color3.fromRGB(255,255,255)
shared:SetAttribute("Tint1",bright)
assert(selectedRow.BackgroundColor3 == bright)
shared:SetAttribute("Tint1",originalTint)
local group = "ObbyRelayRacers"
local enabled = Courses.racersPassThrough and collidable[group] == false
local expected = enabled and group or "Default"
assert(find("HumanoidRootPart",one.Character).CollisionGroup == expected)
assert(find("HumanoidRootPart",two.Character).CollisionGroup == expected)
assert(find("Part",one.Character).CollisionGroup == "Custom")
assert(generated[1][1].CollisionGroup == "Default")
local extra = Instance.new("Part",one.Character)
one.Character.ChildAdded:Fire(extra)
assert(extra.CollisionGroup == expected)
local bad = generated[1][2]
local function diagnose(obj, property, value, issue)
    local old = obj[property]
    obj[property] = value
    local valid, reason = pcall(World.check,Courses,Layout,generated)
    obj[property] = old
    assert(not valid and string.find(reason,Courses.courses[1].id .. issue,1,true), tostring(reason))
end
diagnose(bad, "CanTouch", false, " gate 2: missing or inactive pad")
diagnose(bad, "Size", Vector3.zero, " gate 2: unexpected size")
diagnose(bad, "Position", Vector3.zero, " gate 2: unexpected position")
local lobby = generated[1][0]
diagnose(lobby, "Neutral", false, ": unusable lobby spawn")
diagnose(lobby, "Position", Vector3.zero, ": incorrect lobby size or position")
diagnose(lobby.Parent, "Parent", nil, ": detached course")
assert(World.check(Courses,Layout,generated) >= length)
assert(one:GetAttribute("Gate") == 0 and find("Time").Text == "Jump to START")
land(one,1,2)
assert(one:GetAttribute("Gate") == 0)
land(one,1,1)
land(one,1,1)
step(client)
assert(find("Time").Text == "1.00 s")
local root = find("HumanoidRootPart",one.Character)
root.Position = Vector3.zero
step(server)
assert(one:GetAttribute("RelayFalls") == 1 and root.Position.Y > 38)
-- Respawn mid-lap. Late touches or parts from the old avatar must be ignored.
local oldAvatar = one.Character
local oldStart = one:GetAttribute("Started")
one.Character = makePlayer(99).Character
one.Character.owner = one
one.CharacterAdded:Fire(one.Character)
local newRoot = find("HumanoidRootPart", one.Character)
assert(newRoot.CollisionGroup == expected and newRoot.Position.Y == generated[1][1].Position.Y + 4)
local stalePart = Instance.new("Part",oldAvatar)
oldAvatar.ChildAdded:Fire(stalePart)
assert(stalePart.CollisionGroup == "Default")
root.Position = generated[1][2].Position + Vector3.new(0,3,0)
generated[1][2].Touched:Fire(root)
assert(one:GetAttribute("Gate") == 1 and one:GetAttribute("Started") == oldStart)
for i = 2,length do land(one,1,i) end
assert(one:GetAttribute("RelayTime") == length)
assert(two:GetAttribute("Gate") == 0)
assert(string.find(find("Rows").Text, "Player1"))
assert(find("Time").Text == string.format("%.3f s",length))
find("Menu").Activated:Fire()
assert(find("Options").Visible)
if #Courses.courses >= 2 then
    find("Course2").Activated:Fire()
    assert(one:GetAttribute("RelayLane") == 2 and not one:GetAttribute("Best"))
    land(one,2,1)
    delays[1]()
    assert(one:GetAttribute("Gate") == 1)
    find("Course1").Activated:Fire()
else
    delays[1]()
end
assert(one:GetAttribute("Best") == length)
for i = 1,length do land(one,1,i) end
assert(one:GetAttribute("Best") == length-1)
assert(one:GetAttribute("RelayDelta") == -1)
delays[2]()
assert(one:GetAttribute("Gate") == 0)
land(one,1,1)
find("Restart").Activated:Fire()
assert(one:GetAttribute("Gate") == 0)
players.PlayerRemoving:Fire(one)
assert(not string.find(find("Rows").Text,"Player1"))
game.close()
print("Simulated server, HUD, respawn and multiplayer events passed")
