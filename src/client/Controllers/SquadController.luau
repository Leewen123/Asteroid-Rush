-- Launch-pad squads on the client (server side: PadService). While you stand on a pad a SQUAD panel
-- shows the members and the pad settings; the leader can change them (galaxy, circuit, players,
-- friends-only) and LAUNCH. The squad then races the circuit together (RaceService), and
-- squadmates' results pop up as toasts.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(script.Parent.Parent.Ui)
local UiController = require(script.Parent.UiController)

local player = Players.LocalPlayer
local C = Ui.Colors

local SquadController = {}

local function ownedGalaxies(): { string }
	local owned = string.split(player:GetAttribute("OwnedGalaxies") or "MilkyWay", ",")
	local out = {}
	for _, def in Config.Galaxies do
		if table.find(owned, def.id) or (def.pass and player:GetAttribute("Pass_" .. def.pass) == true) then
			table.insert(out, def.id)
		end
	end
	return out
end

local function nextOf(list: { string }, current: string): string
	local i = table.find(list, current) or 0
	return list[i % #list + 1]
end

function SquadController:Start()
	local gui = player:WaitForChild("PlayerGui"):WaitForChild("AsteroidRush") :: ScreenGui
	local pads = ReplicatedStorage:WaitForChild("Pads")

	local panel = Ui.new("Frame", {
		Name = "Squad",
		Size = UDim2.fromOffset(380, 400),
		Position = UDim2.new(0.5, 0, 0.5, 20),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = C.panel,
		Visible = false,
		ZIndex = 5,
		Parent = gui,
	}, { Ui.corner(14) })
	Ui.stylePanel(panel, Color3.fromRGB(255, 170, 60))
	local title = Ui.label({
		Size = UDim2.new(1, 0, 0, 44),
		Position = UDim2.fromOffset(0, 6),
		Text = "🚀 SQUAD",
		TextSize = 32,
		Font = Ui.Fonts.title,
		TextColor3 = Color3.fromRGB(255, 190, 90),
		ZIndex = 6,
		Parent = panel,
	})
	local membersLabel = Ui.label({
		Size = UDim2.new(1, -20, 0, 52),
		Position = UDim2.fromOffset(10, 50),
		Text = "",
		TextSize = 18,
		TextWrapped = true,
		TextColor3 = C.muted,
		ZIndex = 6,
		Parent = panel,
	})

	-- launched: we left the pad by launching (the run/results own the screen, not the menu)
	local state = { pad = nil :: Configuration?, leader = false, launched = false }
	local function send(settings)
		local ok, message = Remotes.Request:InvokeServer("PadSettings", settings)
		if not ok then
			UiController:Toast(message, C.danger)
		end
	end
	local function setting(name: string, y: number, onClick: () -> ())
		return Ui.button({
			Name = name,
			Size = UDim2.new(1, -24, 0, 46),
			Position = UDim2.fromOffset(12, y),
			Text = "",
			TextSize = 20,
			BackgroundColor3 = C.panelLight,
			ZIndex = 6,
			Parent = panel,
		}, function()
			if state.pad and state.leader then
				onClick()
			end
		end)
	end
	local galaxyButton = setting("PadGalaxy", 108, function()
		send({ galaxy = nextOf(ownedGalaxies(), state.pad:GetAttribute("Galaxy")) })
	end)
	local modeButton = setting("PadCircuit", 160, function()
		-- next circuit the leader has unlocked
		local trophies = player:GetAttribute("Trophies") or 0
		local ids = {}
		for _, c in Config.Circuits do
			if trophies >= c.trophies then
				table.insert(ids, c.id)
			end
		end
		send({ circuit = nextOf(ids, state.pad:GetAttribute("Circuit")) })
	end)
	local maxButton = setting("PadMax", 212, function()
		send({ max = state.pad:GetAttribute("Max") % 4 + 1 })
	end)
	local friendsButton = setting("PadFriends", 264, function()
		send({ friendsOnly = not state.pad:GetAttribute("FriendsOnly") })
	end)
	local launchButton = Ui.button({
		Name = "PadLaunch",
		Size = UDim2.new(1, -24, 0, 60),
		Position = UDim2.fromOffset(12, 326),
		Text = "LAUNCH",
		TextSize = 30,
		BackgroundColor3 = C.good,
		ZIndex = 6,
		Parent = panel,
	}, function()
		if state.leader then
			local ok, message = Remotes.Request:InvokeServer("PadLaunch")
			if not ok then
				UiController:Toast(message, C.danger)
			end
		end
	end)

	local function render()
		local mine: Configuration? = nil
		for _, pad in pads:GetChildren() do
			local members = string.split(pad:GetAttribute("Members") or "", ",")
			if table.find(members, player.Name) then
				mine = pad :: Configuration
			end
		end
		-- the solo menu hides while you stand on a pad, and comes back when you step off
		local menu = gui:FindFirstChild("Menu", true) :: GuiObject?
		local hud = gui:FindFirstChild("Hud") :: GuiObject?
		if menu and (mine ~= nil) ~= (state.pad ~= nil) then
			if mine then
				menu.Visible = false
				state.launched = false
			elseif not state.launched and not (hud and hud.Visible) then
				menu.Visible = true
			end
		end
		state.pad = mine
		panel.Visible = mine ~= nil
		if not mine then
			return
		end
		state.leader = mine:GetAttribute("Leader") == player.Name
		local members = string.split(mine:GetAttribute("Members"), ",")
		local max = mine:GetAttribute("Max")
		title.Text = `🚀 SQUAD · {mine.Name:upper()}`
		membersLabel.Text = `{#members}/{max}: {table.concat(members, ", ")}`
			.. if state.leader then "\nYou lead: tap a setting to change it" else "\nThe leader picks the settings"
		local arrow = ""
		galaxyButton.Text = `🌌 {Config.galaxy(mine:GetAttribute("Galaxy")).name}{arrow}`
		local circuit = Config.circuit(mine:GetAttribute("Circuit"))
		modeButton.Text = `{circuit.icon} {circuit.name}{arrow}`
		maxButton.Text = `👥 {max} {if max == 1 then "player" else "players"} max{arrow}`
		friendsButton.Text = if mine:GetAttribute("FriendsOnly")
			then `🔒 Friends only{arrow}`
			else `🌍 Open to everyone{arrow}`
		local launchAt = mine:GetAttribute("LaunchAt") or 0
		if launchAt > 0 then
			launchButton.Text = `LAUNCHING IN {math.max(0, launchAt - os.time())}...`
			launchButton.BackgroundColor3 = C.gold
		elseif state.leader then
			launchButton.Text = "▶ LAUNCH"
			launchButton.BackgroundColor3 = C.good
		else
			launchButton.Text = "Waiting for the leader..."
			launchButton.BackgroundColor3 = C.panelLight
		end
	end

	for _, pad in pads:GetChildren() do
		pad.AttributeChanged:Connect(render)
	end
	task.spawn(function()
		while true do -- countdown text
			task.wait(0.5)
			if state.pad and (state.pad:GetAttribute("LaunchAt") or 0) > 0 then
				render()
			end
		end
	end)
	render()

	Remotes.Squad.OnClientEvent:Connect(function(kind: string, data)
		if kind == "Toast" then
			UiController:Toast(data, C.danger)
		elseif kind == "Launch" then
			state.launched = true
			panel.Visible = false
			UiController:Toast(`Squad launch: {data.squad:gsub(",", ", ")}`, C.good)
		elseif kind == "Queued" then
			UiController:Toast(
				`Team race: {data.squads} squad{if data.squads == 1 then "" else "s"} ready, looking for rival teams...`,
				C.gold
			)
		elseif kind == "Result" then
			UiController:Toast(`💥 {data.name} crashed at {data.text} m`, C.gold)
		end
	end)
end

return SquadController
