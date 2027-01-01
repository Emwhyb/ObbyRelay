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
local Color3, UDim, UDim2, Vector2 = {fromRGB=tuple}, {new=tuple},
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
    local obj = {Name=class,ClassName=class,AttributeChanged=event(),Touched=event(),Activated=event(),
        CharacterAdded=event(),OnServerEvent=event()}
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
local players = {PlayerAdded=event(),PlayerRemoving=event()}
local function makePlayer(id)
    local p = new("Player")
    p.UserId, p.Name = id, "Player" .. id
    p.Character = new("Character")
    p.Character.owner = p
    Instance.new("Humanoid",p.Character).Health = 100
    Instance.new("HumanoidRootPart",p.Character)
    Instance.new("PlayerGui",p)
    return p
end
local one, two = makePlayer(1), makePlayer(2)
players.LocalPlayer = one
function players:GetPlayers() return {one,two} end
function players:GetPlayerFromCharacter(c) return c.owner end
local game = {Players=players,ReplicatedStorage=new("ReplicatedStorage"),DataStoreService={}}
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
local script = {Parent = {Relay=Relay, Courses=Courses, Layout=Layout, Storage=Storage,
    Session=Session, World=World, Records=Records}}
local require = function(module) return assert(module) end
local server = start(function()
-- SERVER
end)
local remote = find("Action")
function remote:FireServer(...) self.OnServerEvent:Fire(one,...) end
local client = start(function()
-- CLIENT
end)
local function land(p, lane, gate)
    local pad = find("Gate" .. gate, find(Courses.courses[lane].id))
    local root = find("HumanoidRootPart",p.Character)
    root.Position = pad.Position + Vector3.new(0,3,0)
    now += 1
    pad.Touched:Fire(root)
end
local length = #Courses.courses[1].route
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
