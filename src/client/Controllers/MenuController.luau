-- The main menu (menu mode, Config.MenuMode): no walkable lobby. A full-screen menu over your ship,
-- parked on its platform in the launch bay with space behind it, the camera slowly drifting.
--
--   MAIN : logo, PLAY / GARAGE / UPGRADES / SHOP down the left, daily missions on the right
--   PLAY : the 4 circuits as big cards (each in its own sky and colour, locked ones say how many
--          trophies they need), then RACE (online queue) or TRAIN (bots, straight away)
--
-- The race flow, garage, upgrades and shop are the existing ones (UiController, GarageController,
-- ShopController). UiController's old menu still tracks "at the menu": while its `Menu` frame is
-- visible (no window open, no race) this menu shows and drives the camera.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Ui = require(script.Parent.Parent.Ui)
local FlightController = require(script.Parent.FlightController)
local GarageController = require(script.Parent.GarageController)
local HangarController = require(script.Parent.HangarController)
local UiController = require(script.Parent.UiController)

local player = Players.LocalPlayer
local P = Config.Palette

local MenuController = {}

local function text(parent: Instance, props)
	local defaults = {
		BackgroundTransparency = 1,
		Font = Ui.Fonts.title,
		TextColor3 = P.white,
		TextScaled = true,
		Parent = parent,
	}
	for k, v in props do
		defaults[k] = v
	end
	return Ui.new("TextLabel", defaults)
end

function MenuController:Start()
	-- UiController builds its API in Start: wait for it
	while not (UiController.SelectCircuit and UiController.Play and UiController.Train) do
		task.wait(0.1)
	end
	local playerGui = player:WaitForChild("PlayerGui")
	local oldMenu = playerGui:WaitForChild("AsteroidRush"):WaitForChild("MenuGate"):WaitForChild("Menu")
	local camera = workspace.CurrentCamera

	local gui = Ui.new("ScreenGui", {
		Name = "MainMenu",
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		DisplayOrder = -2, -- (under the hub pills and every window)
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = playerGui,
	})
	Ui.autoScale(gui)

	------------------------------------------------------------------ MAIN
	local main =
		Ui.new("Frame", { Name = "Main", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = gui })
	-- a dark wash over the left so the menu reads cleanly over the 3D scene
	local wash = Ui.new("Frame", {
		Size = UDim2.fromScale(0.55, 1),
		BackgroundColor3 = P.charcoal,
		BorderSizePixel = 0,
		Parent = main,
	})
	Ui.new("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.12),
			NumberSequenceKeypoint.new(0.6, 0.45),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Parent = wash,
	})
	-- logo: ASTEROID over RUSH (orange), a cyan underline
	text(main, {
		Size = UDim2.fromOffset(380, 54),
		Position = UDim2.fromOffset(44, 70),
		Text = "ASTEROID",
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	text(main, {
		Size = UDim2.fromOffset(380, 54),
		Position = UDim2.fromOffset(44, 120),
		Text = "RUSH",
		TextColor3 = P.orange,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	Ui.new("Frame", {
		Size = UDim2.fromOffset(120, 5),
		Position = UDim2.fromOffset(48, 182),
		BackgroundColor3 = P.cyan,
		BorderSizePixel = 0,
		Parent = main,
	})

	local screens = {}
	local function show(name: string)
		for id, frame in screens do
			frame.Visible = id == name
		end
	end

	-- navigation down the left
	local NAV_X, NAV_W = 44, 330
	Ui.button({
		Name = "PlayButton",
		Size = UDim2.fromOffset(NAV_W, 70),
		Position = UDim2.fromOffset(NAV_X, 206),
		Text = "▶ PLAY",
		TextSize = 40,
		BackgroundColor3 = P.red,
		Parent = main,
	}, function()
		show("Play")
	end)
	local navItems = {
		{
			"GarageButton",
			"GARAGE",
			function()
				UiController.Openers.Customize()
			end,
		},
		{
			"UpgradesButton",
			"UPGRADES",
			function()
				UiController.OpenUpgrades()
			end,
		},
		{
			"ShopButton",
			"SHOP",
			function()
				require(script.Parent.ShopController).Open()
			end,
		},
	}
	for i, item in navItems do
		Ui.button({
			Name = item[1],
			Size = UDim2.fromOffset(NAV_W, 52),
			Position = UDim2.fromOffset(NAV_X, 290 + (i - 1) * 62),
			Text = item[2],
			TextSize = 26,
			BackgroundColor3 = P.charcoal,
			Parent = main,
		}, item[3])
	end

	-- your ship's name under the 3D ship
	local shipName = text(main, {
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(420, 40),
		Position = UDim2.new(0.66, 0, 1, -64),
		TextStrokeTransparency = 0.5,
	})
	text(main, {
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(420, 22),
		Position = UDim2.new(0.66, 0, 1, -40),
		Text = "YOUR SHIP  ·  GARAGE TO CHANGE IT",
		TextColor3 = P.white:Lerp(P.indigo, 0.35),
		TextStrokeTransparency = 0.6,
	})
	local function refreshShip()
		local def = Config.ship(player:GetAttribute("Ship") or "Scout")
		shipName.Text = string.upper(def.name or def.id)
	end
	player:GetAttributeChangedSignal("Ship"):Connect(refreshShip)
	refreshShip()

	-- daily missions (bottom left, under the navigation)
	local missions = Ui.new("Frame", {
		Name = "Missions",
		Size = UDim2.fromOffset(NAV_W, 160),
		Position = UDim2.new(0, NAV_X, 1, -180),
		BackgroundColor3 = P.charcoal,
		BackgroundTransparency = 0.15,
		Parent = main,
	}, { Ui.corner(14), Ui.new("UIStroke", { Thickness = 2, Color = P.orange, Transparency = 0.3 }) })
	text(missions, {
		Size = UDim2.new(1, -28, 0, 24),
		Position = UDim2.fromOffset(14, 10),
		Text = "DAILY MISSIONS",
		TextColor3 = P.orange,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local missionLines = {}
	for i = 1, 3 do
		missionLines[i] = text(missions, {
			Size = UDim2.new(1, -28, 0, 34),
			Position = UDim2.fromOffset(14, 38 + (i - 1) * 40),
			Font = Ui.Fonts.body or Enum.Font.GothamBold,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextWrapped = true,
		})
	end
	local function refreshMissions()
		local ok, list = pcall(HttpService.JSONDecode, HttpService, player:GetAttribute("Missions") or "[]")
		list = if ok and type(list) == "table" then list else {}
		for i, line in missionLines do
			local m = list[i]
			line.Visible = m ~= nil
			if m then
				line.Text = if m.done
					then `DONE  {m.text}`
					else `{m.text}\n{Format.number(m.progress)} / {Format.number(m.target)}   ·   {Format.credits(
						m.reward
					)}`
				line.TextColor3 = if m.done then P.cyan else P.white
			end
		end
	end
	player:GetAttributeChangedSignal("Missions"):Connect(refreshMissions)
	refreshMissions()

	------------------------------------------------------------------ PLAY (circuit select)
	local play = Ui.new("Frame", {
		Name = "Play",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = P.charcoal,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		Visible = false,
		Parent = gui,
	})
	text(play, {
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(700, 52),
		Position = UDim2.new(0.5, 0, 0, 70),
		Text = "CHOOSE A CIRCUIT",
	})
	local selected = UiController.Circuit()
	local cards = {}
	local CARD_W, CARD_H, GAP = 220, 330, 14
	local row = Ui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(#Config.Circuits * (CARD_W + GAP) - GAP, CARD_H),
		Position = UDim2.new(0.5, -60, 0.5, 0), -- (a bit left: the pill stack covers the right edge)
		BackgroundTransparency = 1,
		Parent = play,
	})
	local raceButton
	local function refreshCards()
		local trophies = player:GetAttribute("Trophies") or 0
		for id, card in cards do
			local c = Config.circuit(id)
			local locked = trophies < c.trophies
			card.lock.Visible = locked
			card.stroke.Color = if id == selected then P.white else c.color
			card.stroke.Thickness = if id == selected then 5 else 2
			TweenService:Create(card.scale, TweenInfo.new(0.18, Enum.EasingStyle.Back), {
				Scale = if id == selected then 1.05 else 1,
			}):Play()
			local best = player:GetAttribute("RaceBest_" .. id)
			card.best.Text = if best then `BEST  {string.format("%.1f s", best)}` else "NO TIME YET"
		end
		local c = Config.circuit(selected)
		raceButton.Text = `RACE  {string.upper(c.name)}`
	end
	for i, c in Config.Circuits do
		local galaxy = Config.galaxy(c.galaxy)
		local card = Ui.new("TextButton", {
			Name = "Card" .. c.id,
			Size = UDim2.fromOffset(CARD_W, CARD_H),
			Position = UDim2.fromOffset((i - 1) * (CARD_W + GAP), 0),
			BackgroundColor3 = P.charcoal,
			AutoButtonColor = false,
			Text = "",
			Parent = row,
		}, { Ui.corner(16) })
		local stroke = Ui.new("UIStroke", {
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Thickness = 2,
			Color = c.color,
			Parent = card,
		})
		local scale = Ui.new("UIScale", { Parent = card })
		-- the circuit's sky, with a colour band and its name
		local sky = Ui.new("ImageLabel", {
			Size = UDim2.new(1, 0, 0, 190),
			BackgroundColor3 = c.fog or P.indigo,
			Image = galaxy.sky.Ft,
			ScaleType = Enum.ScaleType.Crop,
			Parent = card,
		}, { Ui.corner(16) })
		Ui.new("Frame", {
			Size = UDim2.new(1, 0, 0, 6),
			Position = UDim2.fromOffset(0, 186),
			BackgroundColor3 = c.color,
			BorderSizePixel = 0,
			Parent = card,
		})
		text(sky, {
			Size = UDim2.new(1, -24, 0, 22),
			Position = UDim2.fromOffset(12, 12),
			Text = `CIRCUIT {i}`,
			TextColor3 = c.color,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextStrokeTransparency = 0.4,
		})
		text(card, {
			Size = UDim2.new(1, -24, 0, 34),
			Position = UDim2.fromOffset(12, 204),
			Text = string.upper(c.name),
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		-- difficulty: 4 bars, filled up to the circuit's rank
		for d = 1, #Config.Circuits do
			Ui.new("Frame", {
				Size = UDim2.fromOffset(30, 8),
				Position = UDim2.fromOffset(12 + (d - 1) * 36, 248),
				BackgroundColor3 = if d <= i then c.color else P.white,
				BackgroundTransparency = if d <= i then 0 else 0.85,
				BorderSizePixel = 0,
				Parent = card,
			}, { Ui.corner(4) })
		end
		text(card, {
			Size = UDim2.new(1, -24, 0, 20),
			Position = UDim2.fromOffset(12, 266),
			Font = Ui.Fonts.body or Enum.Font.GothamBold,
			Text = `{c.laps} LAPS  ·  {Format.number(c.length)} M`,
			TextColor3 = P.white:Lerp(P.indigo, 0.3),
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		local best = text(card, {
			Size = UDim2.new(1, -24, 0, 20),
			Position = UDim2.fromOffset(12, 292),
			Font = Ui.Fonts.body or Enum.Font.GothamBold,
			TextColor3 = P.orange,
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		-- locked: a dark veil with the trophies it needs
		local lock = Ui.new("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = P.charcoal,
			BackgroundTransparency = 0.25,
			ZIndex = 5,
			Parent = card,
		}, { Ui.corner(16) })
		text(lock, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.new(1, -30, 0, 30),
			Position = UDim2.fromScale(0.5, 0.42),
			Text = "LOCKED",
			ZIndex = 6,
		})
		text(lock, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.new(1, -30, 0, 24),
			Position = UDim2.fromScale(0.5, 0.54),
			Text = `{c.trophies} ★ TO UNLOCK`,
			TextColor3 = P.orange,
			ZIndex = 6,
		})
		cards[c.id] = { stroke = stroke, scale = scale, lock = lock, best = best }
		card.Activated:Connect(function()
			if (player:GetAttribute("Trophies") or 0) < c.trophies and not player:GetAttribute("DevUnlock") then
				UiController:Toast(`{c.name} unlocks at {c.trophies} ★`, P.red)
				return
			end
			Ui.sound("click")
			selected = c.id
			UiController.SelectCircuit(c.id)
			refreshCards()
		end)
	end
	-- RACE (online queue) / TRAIN (bots) / BACK
	raceButton = Ui.button({
		Name = "Race",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(420, 74),
		Position = UDim2.new(0.5, -110, 0.5, CARD_H / 2 + 34),
		Text = "RACE",
		TextSize = 32,
		BackgroundColor3 = P.red,
		Parent = play,
	}, function()
		UiController.SelectCircuit(selected)
		show("Main")
		UiController.Play()
	end)
	Ui.button({
		Name = "Train",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(200, 74),
		Position = UDim2.new(0.5, 220, 0.5, CARD_H / 2 + 34),
		Text = "TRAIN",
		TextSize = 28,
		BackgroundColor3 = P.charcoal,
		Parent = play,
	}, function()
		UiController.SelectCircuit(selected)
		show("Main")
		UiController.Train()
	end)
	text(play, {
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(640, 20),
		Position = UDim2.new(0.5, 0, 0.5, CARD_H / 2 + 118),
		Font = Ui.Fonts.body or Enum.Font.GothamBold,
		Text = "RACE: online, win trophies   ·   TRAIN: right away against bots, no trophies",
		TextColor3 = P.white:Lerp(P.indigo, 0.3),
	})
	Ui.button({
		Name = "Back",
		Size = UDim2.fromOffset(150, 52),
		Position = UDim2.fromOffset(44, 70),
		Text = "◀ BACK",
		TextSize = 22,
		BackgroundColor3 = P.charcoal,
		Parent = play,
	}, function()
		show("Main")
	end)
	player:GetAttributeChangedSignal("Trophies"):Connect(refreshCards)
	for _, c in Config.Circuits do
		player:GetAttributeChangedSignal("RaceBest_" .. c.id):Connect(refreshCards)
	end
	refreshCards()

	screens = { Main = main, Play = play }
	show("Main")

	------------------------------------------------------------------ camera + visibility
	-- the menu shows while UiController's menu would ("at the menu"), never in a race, the race
	-- show or the garage; then it frames your ship in the launch bay, drifting slowly
	local function atMenu(): boolean
		return oldMenu.Visible
			and not FlightController:IsRunning()
			and not HangarController:IsBusy()
			and not GarageController:IsOpen()
			and not player:GetAttribute("InRace")
	end
	local function cameraFree(): boolean
		return not FlightController:IsRunning() and not HangarController:IsBusy() and not GarageController:IsOpen()
	end
	local t = 0
	RunService:BindToRenderStep("MainMenuCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
		gui.Enabled = atMenu()
		if not gui.Enabled then
			show("Main") -- (back on the main screen next time)
		end
		if not cameraFree() then
			return
		end
		local _, cf = HangarController:GetDisplay()
		local ship = cf.Position
		t += dt
		-- behind the ship and to its left, looking across the deck at the open bay door: the ship
		-- sits right of centre, the menu covers the left
		local drift = Vector3.new(math.sin(t * 0.15) * 3, math.sin(t * 0.11) * 1.2, math.cos(t * 0.13) * 2)
		local eye = ship + Vector3.new(-18, 7, 48) + drift
		local look = ship + Vector3.new(-14, 3, -64)
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = 55
		camera.CFrame = CFrame.lookAt(eye, look)
	end)
end

return MenuController
