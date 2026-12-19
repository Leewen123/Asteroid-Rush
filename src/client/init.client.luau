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

-- phones: the game is played in landscape, and Roblox's own thumbstick and jump button would sit on
-- top of the race controls (TouchControls) and the menu
do
	local shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
	local playerGui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	playerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
	if require(shared:WaitForChild("Config")).MenuMode then
		game:GetService("GuiService").TouchControlsEnabled = false
	end
end

-- asteroid shapes, before anything shows or spawns one (a second or two, behind the loading screen)
do
	local built = false
	task.spawn(function()
		require(script:WaitForChild("RockMesh")).prepare()
		built = true
	end)
	local deadline = os.clock() + 8
	while not built and os.clock() < deadline do
		task.wait()
	end
end

local Controllers = script:WaitForChild("Controllers")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))
for _, name in
	{
		"FlightController",
		"HangarController",
		"GarageController",
		"UiController",
		"SquadController",
		"HubController",
		"ShopController",
		"HangarLifeController", -- (skipped in menu mode: no crew without a lobby)
		"MenuController", -- (menu mode only: the main menu)
	}
do
	-- menu mode: the main menu replaces the walkable lobby and its crew
	-- (and the squad pads: nobody walks onto them)
	local skip = if Config.MenuMode
		then name == "HangarLifeController" or name == "SquadController"
		else name == "MenuController"
	if skip then
		continue
	end
	local controller = require(Controllers:WaitForChild(name))
	task.spawn(controller.Start, controller)
end

-- lets the loading screen (ReplicatedFirst) lift once the controllers have built their UI
task.delay(1.5, function()
	game:GetService("Players").LocalPlayer:SetAttribute("ClientReady", true)
end)

-- the mothership's sky is the player's own (bought in the SHOP): refresh it when it changes
do
	local Players = game:GetService("Players")
	local player = Players.LocalPlayer
	player:GetAttributeChangedSignal("Galaxy"):Connect(function()
		if not workspace:FindFirstChild("Run") and not player:GetAttribute("InRace") then
			require(script:WaitForChild("Atmosphere")).lobby()
		end
	end)
end
