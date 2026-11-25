-- Client bootstrap

local Controllers = script:WaitForChild("Controllers")
for _, name in
	{
		"FlightController",
		"HangarController",
		"GarageController",
		"HangarLifeController",
		"UiController",
		"SquadController",
	}
do
	local controller = require(Controllers:WaitForChild(name))
	task.spawn(controller.Start, controller)
end
