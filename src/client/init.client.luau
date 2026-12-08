-- Client bootstrap

require(script:WaitForChild("Atmosphere")).lobby() -- lighting and post-processing (ART_DIRECTION.md)

-- strict palette + materials on every built world (lobby, pads, hangar props, race track)
do
	local Style = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Style"))
	local STYLED = { Lobby = true, HangarLife = true, HangarClient = true, Showroom = true, Run = true }
	local function check(child: Instance)
		if STYLED[child.Name] or child.Name:match("^Pad%d+$") then
			Style.enforce(child)
		end
	end
	for _, child in workspace:GetChildren() do
		check(child)
	end
	workspace.ChildAdded:Connect(check)
end

local Controllers = script:WaitForChild("Controllers")
for _, name in
	{
		"FlightController",
		"HangarController",
		"GarageController",
		"HangarLifeController",
		"UiController",
		"SquadController",
		"HubController",
	}
do
	local controller = require(Controllers:WaitForChild(name))
	task.spawn(controller.Start, controller)
end

-- lets the loading screen (ReplicatedFirst) lift once the controllers have built their UI
task.delay(0.5, function()
	game:GetService("Players").LocalPlayer:SetAttribute("ClientReady", true)
end)
