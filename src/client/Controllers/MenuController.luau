-- The main menu (menu mode, Config.MenuMode): no walkable lobby. A full-screen menu over your ship,
-- parked on its platform in the launch bay with space behind it, the camera slowly drifting.
--
--   MAIN : logo, PLAY / GARAGE / UPGRADES / SHOP down the left, daily missions on the right
--   PLAY : the 4 circuits as big cards (each in its own sky and colour, locked ones say how many
--          trophies they need), then RANKED (online, trophies), PRIVATE RACE or TRAIN (bots)
--   PRIVATE : open a room and give its code to friends, or enter a friend's code
--
-- New players fly the tutorial first (Tutorial.luau); HOW TO PLAY starts it again.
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
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Tutorial = require(script.Parent.Parent.Tutorial)
local RaceBroadcast = require(script.Parent.Parent.RaceBroadcast)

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
	local room = nil -- the private room we are in (server's "Room" event)
	local function show(name: string)
		for id, frame in screens do
			frame.Visible = id == name
		end
	end

	-- Hover art: on mouse-over a picture fades in behind the button's text (PLAY: the Planets sky,
	-- GARAGE: your ship, UPGRADES: an engine at full burst, SHOP: a pile of credits)
	local function hoverArt(button: TextButton, build: (CanvasGroup) -> ((number) -> ())?)
		local group = Ui.new("CanvasGroup", {
			Name = "HoverArt",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			GroupTransparency = 1,
			ZIndex = button.ZIndex + 1,
			Parent = button,
		}, { Ui.corner(18) })
		local animate = build(group)
		-- dark wash from the left so the label stays readable over the picture
		Ui.new("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.25,
			BorderSizePixel = 0,
			ZIndex = 5,
			Parent = group,
		}, {
			Ui.new("UIGradient", {
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0),
					NumberSequenceKeypoint.new(0.6, 0.7),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}),
		})
		-- the label moves above the picture
		local label = Ui.new("TextLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = button.Text,
			Font = button.Font,
			TextSize = button.TextSize,
			TextColor3 = button.TextColor3,
			ZIndex = button.ZIndex + 2,
			Parent = button,
		}, { Ui.new("UIStroke", { Thickness = 2, Transparency = 0.6 }) })
		button.TextTransparency = 1
		local conn: RBXScriptConnection? = nil
		local info = TweenInfo.new(0.25, Enum.EasingStyle.Quad)
		button.MouseEnter:Connect(function()
			TweenService:Create(group, info, { GroupTransparency = 0 }):Play()
			if animate and not conn then
				conn = RunService.RenderStepped:Connect(animate)
			end
		end)
		button.MouseLeave:Connect(function()
			TweenService:Create(group, info, { GroupTransparency = 1 }):Play()
			if conn then
				conn:Disconnect()
				conn = nil
			end
		end)
		return label
	end

	-- a ViewportFrame with your ship in it (paint and decorations included)
	local function shipView(parent: Instance, camCf: CFrame): (ViewportFrame, Model?)
		local view = Ui.new("ViewportFrame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = P.indigo,
			Ambient = Color3.fromRGB(160, 160, 185),
			LightColor = Color3.new(1, 1, 1),
			LightDirection = Vector3.new(-1, -1, -0.4),
			Parent = parent,
		})
		local world = Instance.new("WorldModel")
		world.Parent = view
		local ok, ship = pcall(function()
			local def = table.clone(Config.ship(player:GetAttribute("Ship") or "Scout"))
			def.paint = player:GetAttribute("Paint")
			def.decor = player:GetAttribute("Decor")
			return FlightController.buildShip(def, world)
		end)
		if ok and ship then
			ship:PivotTo(CFrame.new())
			for _, d in ship:GetDescendants() do
				if d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam") then
					d.Enabled = false
				end
			end
		end
		local cam = Instance.new("Camera")
		cam.FieldOfView = 40
		cam.CFrame = camCf
		cam.Parent = view
		view.CurrentCamera = cam
		return view, if ok then ship else nil
	end

	local hoverBuilders = {
		PlayButton = function(group)
			-- a race on board: the old lobby screen's broadcast, the action right of the label
			return RaceBroadcast.new(group, group.Parent.Size.X.Offset, group.Parent.Size.Y.Offset, 0.72)
		end,
		GarageButton = function(group)
			-- the paint shop: chips of every paint job sliding past (each with its glow outline)
			Ui.new("Frame", {
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = P.indigo:Lerp(P.charcoal, 0.4),
				BorderSizePixel = 0,
				Parent = group,
			})
			local chips = {}
			local paints = {}
			for _, paint in Config.Paints do
				if paint.color then
					table.insert(paints, paint)
				end
			end
			local STEP = 30
			for i = 1, #paints * 2 do
				local paint = paints[(i - 1) % #paints + 1]
				local chip = Ui.new("Frame", {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Size = UDim2.fromOffset(20, 26),
					BackgroundColor3 = paint.color,
					Rotation = -8,
					Parent = group,
				}, {
					Ui.corner(6),
					Ui.new("UIStroke", { Color = paint.glow or P.white, Thickness = 2 }),
				})
				chips[i] = { frame = chip, x = (i - 1) * STEP }
			end
			local span = #chips * STEP
			local width = group.Parent.Size.X.Offset
			local function step(dt)
				for i, c in chips do
					c.x = (c.x - dt * 30) % span
					local x = width * 0.66 + c.x
					c.frame.Position = UDim2.fromOffset(x, group.Parent.Size.Y.Offset / 2 + math.sin(c.x / 30 + i) * 3)
					c.frame.Visible = x < width + 20
				end
			end
			step(0)
			return step
		end,
		UpgradesButton = function(group)
			-- the engine at full burst, seen from behind
			-- (side view: the ship on the right, its exhaust streaming left behind the label)
			local view = shipView(group, CFrame.lookAt(Vector3.new(4, 0.6, 4.6), Vector3.new(0, 0.15, 4.6)))
			local world = view:FindFirstChildOfClass("WorldModel")
			local rng = Random.new()
			local puffs = {}
			for i = 1, 16 do
				local part = Instance.new("Part")
				part.Anchored = true
				part.Material = Enum.Material.Neon
				part.Parent = world
				puffs[i] = { part = part, age = i / 16 * 0.6, off = rng:NextUnitVector() * 0.3 }
			end
			local function step(dt)
				for _, puff in puffs do
					puff.age += dt
					if puff.age > 0.6 then
						puff.age -= 0.6
						puff.off = rng:NextUnitVector() * 0.3
					end
					local k = puff.age / 0.6
					local spread = puff.off * (1 + k * 3)
					puff.part.Size = Vector3.one * (1.2 * (1 - k) + 0.1)
					puff.part.CFrame = CFrame.new(spread.X, spread.Y, 3.6 + k * 10) * CFrame.Angles(k * 4, k * 3, 0)
					puff.part.Color = Color3.fromRGB(120, 230, 255):Lerp(P.orange, k)
					puff.part.Transparency = k * 0.7
				end
			end
			step(0)
			return step
		end,
		ShopButton = function(group)
			-- a pile of credits: orange coins with a white diamond, gently bobbing
			local coins = {}
			Ui.new("Frame", {
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = P.orange:Lerp(P.charcoal, 0.55),
				BorderSizePixel = 0,
				Parent = group,
			})
			local spots =
				{ { 0.74, 0.66 }, { 0.83, 0.66 }, { 0.92, 0.66 }, { 0.785, 0.3 }, { 0.875, 0.3 }, { 0.83, -0.05 } }
			for i, spot in spots do
				local coin = Ui.new("Frame", {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Size = UDim2.fromOffset(30, 30),
					Position = UDim2.fromScale(spot[1], spot[2]),
					BackgroundColor3 = P.orange,
					Parent = group,
				}, {
					Ui.corner(15),
					Ui.new("UIStroke", { Color = P.orange:Lerp(Color3.new(0, 0, 0), 0.4), Thickness = 2 }),
					Ui.new("TextLabel", {
						Size = UDim2.fromScale(1, 1),
						BackgroundTransparency = 1,
						Text = "◆",
						TextSize = 18,
						Font = Ui.Fonts.title,
						TextColor3 = P.white,
					}),
				})
				coins[i] = { frame = coin, y = spot[2], phase = i * 0.9 }
			end
			local t = 0
			return function(dt)
				t += dt
				for _, c in coins do
					c.frame.Position = UDim2.fromScale(c.frame.Position.X.Scale, c.y + math.sin(t * 4 + c.phase) * 0.06)
				end
			end
		end,
	}

	-- navigation down the left
	local NAV_X, NAV_W = 44, 330
	local playButton = Ui.button({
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
	hoverArt(playButton, hoverBuilders.PlayButton)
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
		local button = Ui.button({
			Name = item[1],
			Size = UDim2.fromOffset(NAV_W, 52),
			Position = UDim2.fromOffset(NAV_X, 290 + (i - 1) * 62),
			Text = item[2],
			TextSize = 26,
			BackgroundColor3 = P.charcoal,
			Parent = main,
		}, item[3])
		hoverArt(button, hoverBuilders[item[1]])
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
	-- narrow screens (phones): shrink the cards so they end before the pill stack on the right
	local rowScale = Ui.new("UIScale", { Parent = row })
	local function fitRow()
		local guiScale = (gui:FindFirstChildOfClass("UIScale") :: UIScale).Scale
		local width = workspace.CurrentCamera.ViewportSize.X / guiScale
		local space = width - 24 - 236
		rowScale.Scale = math.min(1, space / row.Size.X.Offset)
		local centre = math.min(width / 2 - 60, 24 + space / 2)
		row.Position = UDim2.new(0, centre, 0.5, 0)
	end
	fitRow()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		task.defer(fitRow) -- (after Ui.autoScale)
	end)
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
		raceButton.Text = `RANKED  {string.upper(c.name)}`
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
	-- RANKED (online queue) / PRIVATE RACE (room with a code) / TRAIN (bots) / BACK
	local modesY = CARD_H / 2 + 34
	local function mode(
		name: string,
		label: string,
		x: number,
		width: number,
		color: Color3,
		size: number,
		run: () -> ()
	)
		return Ui.button({
			Name = name,
			Size = UDim2.fromOffset(width, 74),
			Position = UDim2.new(0.5, x - 60, 0.5, modesY),
			Text = label,
			TextSize = size,
			BackgroundColor3 = color,
			Parent = play,
		}, run)
	end
	raceButton = mode("Race", "RANKED", -440, 400, P.red, 30, function()
		UiController.SelectCircuit(selected)
		show("Main")
		UiController.Play()
	end)
	mode("Private", "PRIVATE RACE", -24, 270, P.charcoal, 26, function()
		show("Private")
	end)
	mode("Train", "TRAIN", 262, 178, P.charcoal, 26, function()
		UiController.SelectCircuit(selected)
		show("Main")
		UiController.Train()
	end)
	local function caption(x: number, width: number, line: string)
		text(play, {
			Size = UDim2.fromOffset(width, 18),
			Position = UDim2.new(0.5, x - 60, 0.5, modesY + 82),
			Font = Ui.Fonts.body,
			Text = line,
			TextColor3 = P.white:Lerp(P.indigo, 0.3),
		})
	end
	caption(-440, 400, "Online, win trophies")
	caption(-24, 270, "Invite friends with a code")
	caption(262, 178, "Alone against bots")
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

	------------------------------------------------------------------ PRIVATE (room with a code)
	local private = Ui.new("Frame", {
		Name = "Private",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = P.charcoal,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		Visible = false,
		Parent = gui,
	})
	text(private, {
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(700, 52),
		Position = UDim2.new(0.5, 0, 0, 70),
		Text = "PRIVATE RACE",
	})
	Ui.button({
		Name = "Back",
		Size = UDim2.fromOffset(150, 52),
		Position = UDim2.fromOffset(44, 70),
		Text = "◀ BACK",
		TextSize = 22,
		BackgroundColor3 = P.charcoal,
		Parent = private,
	}, function()
		if room then
			Remotes.Request:InvokeServer("RoomLeave")
		end
		show("Play")
	end)
	local function panel(name: string, size: UDim2, position: UDim2)
		local frame = Ui.new("Frame", {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = size,
			Position = position,
			BackgroundColor3 = P.charcoal,
			Parent = private,
		}, { Ui.corner(14) })
		Ui.stylePanel(frame, P.cyan)
		return frame
	end
	local function line(parent: Instance, y: number, height: number, content: string, color: Color3?)
		return text(parent, {
			Size = UDim2.new(1, -48, 0, height),
			Position = UDim2.fromOffset(24, y),
			Text = content,
			TextColor3 = color or P.white,
		})
	end
	-- the server's answer: a message only when it went wrong (a "Room" event follows when it worked)
	local asking = false
	local function ask(action: string, arg: any?)
		if asking then
			return
		end
		asking = true
		local called, ok, message = pcall(Remotes.Request.InvokeServer, Remotes.Request, action, arg)
		asking = false
		if not called then
			UiController:Toast("No answer from the server. Try again.", P.red)
		elseif not ok then
			UiController:Toast(tostring(message), P.red)
		elseif action == "RoomJoin" and not room and message ~= "" then
			UiController:Toast(message, P.cyan)
		end
	end

	-- not in a room: open one, or enter a code
	local create = panel("Create", UDim2.fromOffset(400, 300), UDim2.new(0.5, -216, 0.5, 10))
	line(create, 26, 34, "START A ROOM")
	line(create, 72, 20, "You get a code to give to your friends", P.white:Lerp(P.indigo, 0.3))
	local createCircuit = line(create, 122, 30, "", P.cyan)
	Ui.button({
		Name = "CreateRoom",
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.new(1, -48, 0, 74),
		Position = UDim2.new(0.5, 0, 1, -26),
		Text = "CREATE ROOM",
		TextSize = 28,
		BackgroundColor3 = P.red,
		Parent = create,
	}, function()
		ask("RoomCreate", selected)
	end)
	local join = panel("Join", UDim2.fromOffset(400, 300), UDim2.new(0.5, 216, 0.5, 10))
	line(join, 26, 34, "JOIN A FRIEND")
	line(join, 72, 20, "Enter the code they gave you", P.white:Lerp(P.indigo, 0.3))
	local codeBox = Ui.new("TextBox", {
		Name = "Code",
		Size = UDim2.new(1, -48, 0, 70),
		Position = UDim2.fromOffset(24, 108),
		BackgroundColor3 = P.indigo,
		Font = Ui.Fonts.title,
		PlaceholderText = "CODE",
		PlaceholderColor3 = P.white:Lerp(P.indigo, 0.6),
		Text = "",
		TextColor3 = P.white,
		TextSize = 44,
		ClearTextOnFocus = false,
		Parent = join,
	}, { Ui.corner(8) })
	codeBox:GetPropertyChangedSignal("Text"):Connect(function()
		local clean = codeBox.Text:upper():gsub("[^A-Z]", ""):sub(1, 5)
		if codeBox.Text ~= clean then
			codeBox.Text = clean
		end
	end)
	local function joinCode()
		ask("RoomJoin", codeBox.Text)
	end
	codeBox.FocusLost:Connect(function(enter)
		if enter then
			joinCode()
		end
	end)
	Ui.button({
		Name = "JoinRoom",
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.new(1, -48, 0, 74),
		Position = UDim2.new(0.5, 0, 1, -26),
		Text = "JOIN",
		TextSize = 28,
		BackgroundColor3 = P.red,
		Parent = join,
	}, joinCode)

	-- in a room: the code, who is there, the circuit, START for the host
	local lobby = panel("Room", UDim2.fromOffset(760, 470), UDim2.new(0.5, 0, 0.5, 40))
	line(lobby, 20, 20, "GIVE THIS CODE TO YOUR FRIENDS", P.white:Lerp(P.indigo, 0.3))
	local codeLabel = line(lobby, 44, 76, "", P.orange)
	codeLabel.Name = "CodeLabel"
	local countLabel = line(lobby, 130, 22, "", P.cyan)
	local names = Ui.new("Frame", {
		Size = UDim2.new(1, -60, 0, 180),
		Position = UDim2.fromOffset(30, 162),
		BackgroundTransparency = 1,
		Parent = lobby,
	}, {
		Ui.new("UIGridLayout", {
			CellSize = UDim2.fromOffset(222, 38),
			CellPadding = UDim2.fromOffset(16, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	local function nextCircuit()
		local index = 1
		for i, c in Config.Circuits do
			if room and c.id == room.circuit then
				index = i
			end
		end
		for k = 1, #Config.Circuits do
			local c = Config.Circuits[(index + k - 1) % #Config.Circuits + 1]
			if (player:GetAttribute("Trophies") or 0) >= c.trophies or player:GetAttribute("DevUnlock") then
				ask("RoomCircuit", c.id)
				return
			end
		end
	end
	local circuitButton = Ui.button({
		Name = "Circuit",
		AnchorPoint = Vector2.new(0, 1),
		Size = UDim2.fromOffset(330, 74),
		Position = UDim2.new(0, 30, 1, -26),
		Text = "",
		TextSize = 22,
		BackgroundColor3 = P.charcoal,
		Parent = lobby,
	}, function()
		if room and room.isHost then
			nextCircuit()
		end
	end)
	local startButton = Ui.button({
		Name = "StartRoom",
		AnchorPoint = Vector2.new(1, 1),
		Size = UDim2.fromOffset(350, 74),
		Position = UDim2.new(1, -30, 1, -26),
		Text = "START RACE",
		TextSize = 30,
		BackgroundColor3 = P.red,
		Parent = lobby,
	}, function()
		ask("RoomStart")
	end)
	local waitLabel = text(lobby, {
		AnchorPoint = Vector2.new(1, 1),
		Size = UDim2.fromOffset(350, 26),
		Position = UDim2.new(1, -30, 1, -50),
		Text = "WAITING FOR THE HOST...",
		TextColor3 = P.cyan,
	})
	local function refreshRoom()
		create.Visible, join.Visible, lobby.Visible = room == nil, room == nil, room ~= nil
		createCircuit.Text = `CIRCUIT: {string.upper(Config.circuit(selected).name)}`
		if not room then
			return
		end
		codeLabel.Text = room.code:gsub(".", "%0 "):sub(1, -2)
		countLabel.Text = `{#room.players} / {Config.Race.racers} PILOTS  ·  NO BOTS  ·  NO TROPHIES`
		for _, child in names:GetChildren() do
			if child:IsA("TextLabel") then
				child:Destroy()
			end
		end
		for i, name in room.players do
			local tag = text(names, {
				BackgroundTransparency = 0,
				BackgroundColor3 = if i == 1 then P.orange:Lerp(P.charcoal, 0.45) else P.indigo,
				LayoutOrder = i,
				Text = name,
			})
			Ui.corner(6).Parent = tag
			Ui.new("UIPadding", {
				PaddingTop = UDim.new(0, 9),
				PaddingBottom = UDim.new(0, 9),
				PaddingLeft = UDim.new(0, 8),
				PaddingRight = UDim.new(0, 8),
				Parent = tag,
			})
		end
		local name = string.upper(Config.circuit(room.circuit).name)
		circuitButton.Text = if room.isHost then `CIRCUIT: {name}  ▶` else `CIRCUIT: {name}`
		startButton.Visible, waitLabel.Visible = room.isHost, not room.isHost
	end
	private:GetPropertyChangedSignal("Visible"):Connect(refreshRoom)
	Remotes.Race.OnClientEvent:Connect(function(kind: string, data)
		if kind == "Room" then
			room = data
			refreshRoom()
			if room then
				show("Private")
			end
		end
	end)

	screens = { Main = main, Play = play, Private = private }
	show("Main")

	-- first launch: the tutorial comes before the menu. Then, if a friend's code brought us to this
	-- server, straight into their room
	Ui.button({
		Name = "HowToPlay",
		AnchorPoint = Vector2.new(1, 1),
		Size = UDim2.fromOffset(200, 50),
		Position = UDim2.new(1, -28, 1, -28),
		Text = "HOW TO PLAY",
		TextSize = 20,
		BackgroundColor3 = P.charcoal,
		Parent = main,
	}, function()
		Tutorial.run()
	end)
	task.spawn(function()
		while player:GetAttribute("TutorialDone") == nil do
			task.wait(0.1)
		end
		-- once per account. A profile that couldn't be loaded (SaveError, always in Studio without
		-- API access) doesn't tell whether it was done: then it isn't forced again
		local first = not player:GetAttribute("TutorialDone") and not player:GetAttribute("SaveError")
		if first then
			Tutorial.cover() -- (the loading screen lifts onto black, not onto the menu)
		end
		while playerGui:FindFirstChild("Loading") do
			task.wait(0.1)
		end
		if first then
			if player:GetAttribute("InRace") then
				Tutorial.uncover()
			elseif Tutorial.run() then
				Remotes.Request:InvokeServer("TutorialDone")
			end
		end
		local ok, message = Remotes.Request:InvokeServer("RoomArrive")
		if not ok and message ~= "" then
			UiController:Toast(message, P.red)
		end
	end)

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
	-- (in a race the camera is the race's, also while a crash plays in slow motion and the run is
	-- briefly not "running")
	local function cameraFree(): boolean
		return not FlightController:IsRunning()
			and not HangarController:IsBusy()
			and not GarageController:IsOpen()
			and not player:GetAttribute("InRace")
	end
	local t = 0
	RunService:BindToRenderStep("MainMenuCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
		gui.Enabled = atMenu()
		if not gui.Enabled then
			show(if room then "Private" else "Main") -- (where we are next time)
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
