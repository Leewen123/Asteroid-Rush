-- Client bootstrap

local Controllers = script:WaitForChild("Controllers")
for _, name in { "FlightController", "HangarController", "UiController" } do
	local controller = require(Controllers:WaitForChild(name))
	task.spawn(controller.Start, controller)
end
