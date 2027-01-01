local player = game:GetService("Players").LocalPlayer
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn = "RelayClock", false
gui.Parent = player:WaitForChild("PlayerGui")
local panel = Instance.new("TextLabel")
panel.Size, panel.Position = UDim2.fromOffset(286, 68), UDim2.new(0.5, -143, 0, 10)
panel.BackgroundColor3 = Color3.fromRGB(24, 32, 59)
panel.TextColor3 = Color3.fromRGB(60, 245, 201)
panel.Font, panel.TextSize, panel.Parent = Enum.Font.GothamBold, 17, gui
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 14)
while gui.Parent do
    local message = player:GetAttribute("Message") or "Loading course"
    local start, best = player:GetAttribute("Started"), player:GetAttribute("Best")
    local clock = ""
    if start and not string.find(message, "Finish") then
        clock = string.format("   %.2fs", math.max(0, workspace:GetServerTimeNow() - start))
    end
    panel.Text = message .. clock .. "\n" .. (best and string.format("Best   %.2fs", best) or "SKYLINE   /   OBBY RELAY")
    task.wait(0.05)
end
