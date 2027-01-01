-- ScreenGui stays inside the default Roblox safe area. No device-specific inputs.
local player = game:GetService("Players").LocalPlayer
local network = game:GetService("ReplicatedStorage"):WaitForChild("ObbyRelay")
local action = network:WaitForChild("Action")
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn = "RelayClock", false
gui.Parent = player:WaitForChild("PlayerGui")
local ink, slate = Color3.fromRGB(17, 24, 42), Color3.fromRGB(41, 53, 77)
local white, soft = Color3.fromRGB(246, 250, 255), Color3.fromRGB(194, 207, 226)
local mint, gold = Color3.fromRGB(58, 235, 201), Color3.fromRGB(255, 194, 101)

local function box(parent, class, name, pos, size, color)
    local obj = Instance.new(class)
    obj.Name, obj.Position, obj.Size = name, pos, size
    obj.BorderSizePixel, obj.BackgroundColor3 = 0, color
    obj.Parent = parent
    return obj
end

local function round(obj, radius)
    Instance.new("UICorner", obj).CornerRadius = UDim.new(0, radius)
    return obj
end

local function text(parent, name, title, pos, size, fontSize, color)
    local label = box(parent, "TextLabel", name, pos, size, ink)
    label.BackgroundTransparency = 1
    label.Text, label.TextColor3, label.TextXAlignment = title, color, Enum.TextXAlignment.Left
    label.Font, label.TextScaled = Enum.Font.GothamBold, true
    local limit = Instance.new("UITextSizeConstraint")
    limit.MaxTextSize, limit.MinTextSize, limit.Parent = fontSize, 9, label
    return label
end

local function button(parent, name, title, pos, size)
    local btn = round(box(parent, "TextButton", name, pos, size, slate), 10)
    btn.Text, btn.TextColor3, btn.TextSize, btn.Font = title, white, 14, Enum.Font.GothamBold
    return btn
end

local panel = round(box(gui, "Frame", "HUD", UDim2.new(0.5,0,0,6), UDim2.new(0.94,0,0,92), ink), 16)
panel.AnchorPoint = Vector2.new(0.5,0)
Instance.new("UISizeConstraint", panel).MaxSize = Vector2.new(400,92)
local title = text(panel, "Title", "SKYLINE", UDim2.fromOffset(14,6), UDim2.new(1,-104,0,18), 13, mint)
local clock = text(panel, "Time", "Jump to START", UDim2.fromOffset(14,24), UDim2.new(0.5,-8,0,31), 23, white)
local pace = text(panel, "Pace", "", UDim2.new(0.5,4,0,27), UDim2.new(0.5,-92,0,25), 14, mint)
local best = text(panel, "Best", "", UDim2.fromOffset(14,55), UDim2.new(1,-26,0,20), 13, soft)
local rail = round(box(panel, "Frame", "Track", UDim2.fromOffset(14,79), UDim2.new(1,-28,0,5), slate), 5)
local bar = round(box(rail, "Frame", "Progress", UDim2.fromScale(0,0), UDim2.fromScale(0,1), mint), 5)
local menu = button(panel, "Menu", "Menu", UDim2.new(1,-82,0,10), UDim2.fromOffset(70,44))

local drawer = round(box(gui, "ScrollingFrame", "Options", UDim2.new(0.5,0,0,104),
    UDim2.new(0.94,0,1,-112), ink), 16)
drawer.AnchorPoint, drawer.Visible = Vector2.new(0.5,0), false
drawer.ScrollBarThickness, drawer.ScrollingDirection = 4, Enum.ScrollingDirection.Y
-- The folder and its metadata may replicate on different frames.
local n = network:GetAttribute("Count")
while n == nil and gui.Parent do
    clock.Text = "Loading courses"
    task.wait(0.1)
    n = network:GetAttribute("Count")
end
if not gui.Parent then return end
local function courseTitle(index)
    return network:GetAttribute("Title" .. index) or ("Course " .. index)
end
local height = 294 + n*50
drawer.CanvasSize = UDim2.fromOffset(0,height)
Instance.new("UISizeConstraint", drawer).MaxSize = Vector2.new(400,height)
local function toggle()
    drawer.Visible = not drawer.Visible
    menu.Text = drawer.Visible and "Close" or "Menu"
end
menu.Activated:Connect(toggle)
text(drawer, "Prompt", "Changing courses resets this run.", UDim2.fromOffset(14,7), UDim2.new(1,-28,0,24), 14, soft)
local options = {}
for i = 1, n do
    local row = button(drawer, "Course" .. i, courseTitle(i),
        UDim2.fromOffset(12,34+(i-1)*50), UDim2.new(1,-24,0,44))
    options[i] = row
    row.Activated:Connect(function()
        if player:GetAttribute("RelayLane") ~= i then action:FireServer("course", i) end
        toggle()
    end)
end
local y = 34 + n*50
local restart = button(drawer, "Restart", "Restart run", UDim2.fromOffset(12,y), UDim2.new(1,-24,0,44))
restart.Activated:Connect(function() action:FireServer("restart") toggle() end)
local boardMode = button(drawer, "BoardMode", "Server top 5", UDim2.fromOffset(12,y+54), UDim2.new(1,-24,0,44))
local global = false
local board = text(drawer, "Rows", "", UDim2.fromOffset(17,y+106), UDim2.new(1,-34,0,108), 15, white)
board.TextYAlignment = Enum.TextYAlignment.Top
local status = text(drawer, "Status", "", UDim2.fromOffset(16,y+218), UDim2.new(1,-32,0,28), 13, soft)

-- Custom courses can pick any accent, including the HUD background.
-- Use the demo mint when the accent cannot contrast with the dark panel.
local function channel(v)
    return v <= 0.04045 and v/12.92 or ((v+0.055)/1.055)^2.4
end
local function luminance(color)
    return 0.2126*channel(color.R) + 0.7152*channel(color.G) + 0.0722*channel(color.B)
end
local minLuminance = 4.5*(luminance(ink)+0.05)-0.05
local function render()
    local lane = player:GetAttribute("RelayLane") or 1
    local tint = network:GetAttribute("Tint" .. lane) or mint
    if luminance(tint) < minLuminance then tint = mint end
    local gate = player:GetAttribute("Gate") or 0
    local total = player:GetAttribute("RelayCount") or 1
    local time = player:GetAttribute("RelayTime")
    local start = player:GetAttribute("Started")
    local delta = player:GetAttribute("RelayDelta")
    local pb = player:GetAttribute("Best")
    local state = player:GetAttribute("RelayStatus") or "Session only"
    title.TextColor3, bar.BackgroundColor3 = tint, tint
    title.Text = string.upper(courseTitle(lane)) .. "   /   " ..
        (time and "FINISH" or string.format("GATE  %02d / %02d", gate, total))
    bar.Size = UDim2.fromScale(math.clamp(gate/total,0,1),1)
    clock.Text = time and string.format("%.3f s",time) or
        start and string.format("%.2f s", math.max(0, workspace:GetServerTimeNow()-start)) or "Jump to START"
    pace.TextColor3 = delta and delta > 0 and gold or mint
    pace.Text = ""
    if delta then
        pace.Text = math.abs(delta) < 0.005 and "Even" or
            string.format("%.2fs %s", math.abs(delta), delta < 0 and "ahead" or "behind")
    end
    best.Text = (pb and string.format("Best %.3fs", pb) or "No best yet") ..
        "  /  Falls " .. (player:GetAttribute("RelayFalls") or 0) .. "  /  " .. state
    for i, row in ipairs(options) do
        row.BackgroundColor3 = i == lane and tint or slate
        row.TextColor3 = i == lane and ink or white
        row.Text = courseTitle(i) .. (i == lane and "   (current)" or "")
    end
    local worldwide = network:GetAttribute("Global" .. lane)
    local showGlobal = global and worldwide ~= nil
    boardMode.Text = worldwide and (showGlobal and "Global top 5   /   Show server" or "Server top 5   /   Show global")
        or "Server top 5"
    boardMode.Interactable = worldwide ~= nil
    board.Text = (showGlobal and worldwide or network:GetAttribute("Local" .. lane)) or "No finishes yet"
    status.Text = "Session finishes  " .. (player:GetAttribute("RelayWins") or 0) .. "    /    " .. state
end
boardMode.Activated:Connect(function()
    if not boardMode.Interactable then return end
    global = not global
    render()
end)
player.AttributeChanged:Connect(render)
network.AttributeChanged:Connect(render)
render()
while gui.Parent do
    local start = player:GetAttribute("Started")
    if start and not player:GetAttribute("RelayTime") then
        clock.Text = string.format("%.2f s", math.max(0, workspace:GetServerTimeNow()-start))
    end
    task.wait(0.05)
end
