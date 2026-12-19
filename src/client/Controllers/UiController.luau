-- Menus and HUD: main menu (PLAY / HANGAR), hangar with ship cards, in-run HUD with popups,
-- and the results screen after a crash.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(script.Parent.Parent.Ui)
local RaceShow = require(script.Parent.Parent.RaceShow)
local FlightController = require(script.Parent.FlightController)
local HangarController = require(script.Parent.HangarController)
local GarageController = require(script.Parent.GarageController)

local player = Players.LocalPlayer
local C = Ui.Colors

local UiController = {}

function UiController:Start()
	local gui = Ui.new("ScreenGui", {
		Name = "AsteroidRush",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		Parent = player:WaitForChild("PlayerGui"),
	})
	Ui.autoScale(gui)
	-- window openers, shared by the menu buttons and the lobby terminals (ProximityPrompts)
	UiController.Openers = {}

	------------------------------------------------------------------ menu
	-- The menu only shows while you stand on the glowing square (the spawn): walk off it to look
	-- around the mothership. MenuGate hides it without touching the menu's own open/close logic.
	local menuGate =
		Ui.new("Frame", { Name = "MenuGate", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = gui })
	local menu =
		Ui.new("Frame", { Name = "Menu", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = menuGate })
	-- backdrop: the world darkens toward the bottom and the sides so the menu reads cleanly
	local backdrop = Ui.new("Frame", {
		Name = "Backdrop",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Config.Palette.charcoal,
		BackgroundTransparency = 0.05,
		BorderSizePixel = 0,
		ZIndex = 0,
		Parent = menu,
	})
	Ui.new("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(0.45, 0.7),
			NumberSequenceKeypoint.new(1, 0.15),
		}),
		Parent = backdrop,
	})
	local squareHint = Ui.label({
		Name = "SquareHint",
		Size = UDim2.new(1, 0, 0, 40),
		Position = UDim2.new(0, 0, 1, -60),
		Text = "Step on the glowing square for the menu",
		TextSize = 28,
		TextColor3 = C.text,
		TextStrokeTransparency = 0.3,
		Visible = false,
		Parent = gui,
	})
	-- the hangar's floating signs (pads, MENU) would show through the menu: hidden on the square
	local signs: { BillboardGui } = {}
	local signsHidden = false
	task.spawn(function()
		local lobby = workspace:WaitForChild("Lobby")
		local function track(d: Instance)
			-- floating signs, and the RACE gate's panel (it sits right behind the menu's logo)
			if d:IsA("BillboardGui") or (d:IsA("SurfaceGui") and d.Parent and d.Parent.Name == "RacePanel") then
				table.insert(signs, d)
				d.Enabled = not signsHidden
			end
		end
		for _, d in lobby:GetDescendants() do
			track(d)
		end
		lobby.DescendantAdded:Connect(track)
	end)
	RunService.Heartbeat:Connect(function()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local onSquare = true
		if root then
			local d = root.Position - Config.Hangar.menuSquare
			onSquare = math.abs(d.X) < 6 and math.abs(d.Z) < 6 and math.abs(d.Y) < 8
		end
		if Config.MenuMode then
			-- menu mode: the main menu (MenuController) replaces this one; `menu.Visible` still says
			-- when the player is "at the menu" (no window open, not racing), MenuController reads it
			onSquare = false
			menuGate.Visible = false
			squareHint.Visible = false
			return
		end
		menuGate.Visible = onSquare
		squareHint.Visible = not onSquare and menu.Visible
		if onSquare ~= signsHidden then
			signsHidden = onSquare
			for _, sign in signs do
				sign.Enabled = not onSquare
			end
		end
	end)
	Ui.label({
		Size = UDim2.new(1, 0, 0, 90),
		Position = UDim2.fromScale(0, 0.12),
		-- letter-spaced logo (Arsenal style) with a thin cyan underline
		Text = (string.upper(Config.GameName):gsub(".", "%0 ")),
		TextSize = 64,
		Font = Ui.Fonts.title,
		TextColor3 = C.text,
		TextStrokeTransparency = 1,
		Parent = menu,
	})
	Ui.new("Frame", {
		Size = UDim2.fromOffset(260, 3),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.12, 88),
		BackgroundColor3 = Config.Palette.cyan,
		BorderSizePixel = 0,
		Parent = menu,
	})
	local stats = Ui.label({
		Size = UDim2.new(1, 0, 0, 30),
		Position = UDim2.new(0, 0, 0.12, 100), -- under the title
		TextSize = 28,
		TextColor3 = C.text,
		TextStrokeTransparency = 0.4,
		Parent = menu,
	})
	Ui.button({
		Name = "Play",
		Size = UDim2.fromOffset(320, 84),
		Position = UDim2.new(0.5, -160, 0.55, 0), -- centred above HANGAR / UPGRADES
		Text = "▶ RACE",
		TextSize = 42,
		BackgroundColor3 = C.good,
		Parent = menu,
	}, function()
		UiController.Play()
	end)
	-- training: race the bots right away (no trophies at stake)
	Ui.button({
		Name = "Train",
		Size = UDim2.fromOffset(180, 60),
		Position = UDim2.new(0.5, 176, 0.55, 12),
		Text = "TRAIN",
		TextSize = 26,
		BackgroundColor3 = Color3.fromRGB(80, 120, 200),
		Parent = menu,
	}, function()
		UiController.Train()
	end)
	function UiController.Train()
		if FlightController:IsRunning() or HangarController:IsBusy() then
			return
		end
		local ok, message = Remotes.Request:InvokeServer("TrainRace", UiController.Circuit())
		if not ok then
			UiController:Toast(tostring(message), C.danger)
		end
	end
	Ui.button({
		Name = "HangarButton",
		Size = UDim2.fromOffset(320, 66),
		Position = UDim2.new(0.5, -160, 0.55, 98),
		Text = "HANGAR",
		BackgroundColor3 = C.panelLight,
		Parent = menu,
	}, function()
		UiController.OpenHangar()
	end)
	Ui.button({
		Name = "UpgradesButton",
		Size = UDim2.fromOffset(320, 66),
		Position = UDim2.new(0.5, -160, 0.55, 176),
		Text = "UPGRADES",
		BackgroundColor3 = C.panelLight,
		Parent = menu,
	}, function()
		UiController.OpenUpgrades()
	end)

	-- Daily missions (right side of the menu)
	local missionsPanel = Ui.new("Frame", {
		Name = "Missions",
		Size = UDim2.fromOffset(360, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Position = UDim2.new(0, 20, 0.56, 0), -- left side, beside the play buttons
		BackgroundColor3 = C.panel,
		BackgroundTransparency = 0.15,
		Parent = menu,
	}, {
		Ui.corner(12),
		Ui.new("UIPadding", {
			PaddingTop = UDim.new(0, 10),
			PaddingBottom = UDim.new(0, 10),
			PaddingLeft = UDim.new(0, 12),
			PaddingRight = UDim.new(0, 12),
		}),
		Ui.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	Ui.label({
		Size = UDim2.new(1, 0, 0, 24),
		Text = "DAILY MISSIONS",
		TextColor3 = C.gold,
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = 0,
		Parent = missionsPanel,
	})
	local missionLines = {}
	for i = 1, 3 do
		missionLines[i] = Ui.label({
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			TextSize = 21,
			TextWrapped = true,
			Font = Ui.Fonts.body,
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = i,
			Parent = missionsPanel,
		})
	end
	local function refreshMissions()
		local ok, list = pcall(HttpService.JSONDecode, HttpService, player:GetAttribute("Missions") or "[]")
		list = if ok then list else {}
		for i, line in missionLines do
			local m = list[i]
			line.Visible = m ~= nil
			if m then
				line.Text = if m.done
					then ` {m.text}`
					else `▫ {m.text}\n     {Format.number(m.progress)}/{Format.number(m.target)} · {Format.credits(
						m.reward
					)}`
				line.TextColor3 = if m.done then C.good else C.text
			end
		end
	end
	player:GetAttributeChangedSignal("Missions"):Connect(refreshMissions)
	refreshMissions()

	-- Studio-only dev button: credits for testing (saving is off in an unpublished place)
	if RunService:IsStudio() then
		Ui.button({
			Name = "Dev",
			Size = UDim2.fromOffset(120, 36),
			Position = UDim2.new(1, -136, 1, -150), -- (Studio only; clear of the Roblox top bar)
			Text = "DEV +50k",
			TextSize = 22,
			BackgroundColor3 = Color3.fromRGB(120, 60, 200),
			Parent = menu,
		}, function()
			local ok, message = Remotes.Request:InvokeServer("DevCredits")
			UiController:Toast(message, if ok then C.good else C.danger)
		end)
		local godButton
		godButton = Ui.button({
			Name = "DevGod",
			Size = UDim2.fromOffset(120, 36),
			Position = UDim2.new(1, -136, 1, -104),
			Text = "GOD: OFF",
			TextSize = 20,
			BackgroundColor3 = Color3.fromRGB(120, 60, 200),
			Parent = menu,
		}, function()
			local on = not player:GetAttribute("DevGod")
			player:SetAttribute("DevGod", on)
			godButton.Text = if on then "GOD: ON" else "GOD: OFF"
			godButton.BackgroundColor3 = if on then C.good else Color3.fromRGB(120, 60, 200)
		end)
	end

	Ui.label({
		Size = UDim2.new(1, 0, 0, 24),
		Position = UDim2.new(0, 0, 1, -40),
		Text = "Steer with the MOUSE (or WASD). Hold CLICK / SPACE to BOOST. Q / E to roll. Blue rings give an item (F or RIGHT CLICK to use it), orange rings give speed. Skim rocks for combos, grab crystals and power-ups.",
		TextSize = 22,
		TextColor3 = C.muted,
		Parent = menu,
	})
	-- Circuit selector: 4 battle-royale circuits, easiest to hardest, unlocked with trophies
	local selectedMode = "Classic" -- races always fly the Classic tuning; circuits set the difficulty
	local selectedCircuit = "Rookie"
	local circuitButtons = {}
	local refreshStats
	for i, circuit in Config.Circuits do
		circuitButtons[circuit.id] = Ui.button({
			Name = "Circuit" .. circuit.id,
			Size = UDim2.fromOffset(220, 58),
			Position = UDim2.new(0.5, -455 + (i - 1) * 230, 0.42, 0),
			Text = "",
			TextSize = 22,
			Parent = menu,
		}, function()
			if (player:GetAttribute("Trophies") or 0) < circuit.trophies then
				UiController:Toast(` {circuit.name} unlocks at {circuit.trophies} ★`, C.danger)
				return
			end
			selectedCircuit = circuit.id
			refreshStats()
		end)
	end
	local modeHint = Ui.label({
		Size = UDim2.new(1, 0, 0, 22),
		Position = UDim2.new(0, 0, 0.42, 64),
		TextSize = 22,
		TextColor3 = C.muted,
		Parent = menu,
	})
	-- level card (Arsenal-style): round orange badge with the level, a segmented XP bar
	local Pal = Config.Palette
	local levelCard = Ui.new("Frame", {
		Name = "Level",
		Size = UDim2.fromOffset(270, 74),
		Position = UDim2.fromOffset(18, 66), -- below the Roblox top-bar buttons
		BackgroundColor3 = Pal.charcoal,
		BackgroundTransparency = 0.08,
		Parent = menu,
	}, { Ui.corner(14), Ui.new("UIStroke", { Thickness = 2.5, Color = Pal.white, Transparency = 0.7 }) })
	local badge = Ui.new("Frame", {
		Size = UDim2.fromOffset(58, 58),
		Position = UDim2.fromOffset(8, 8),
		BackgroundColor3 = Pal.orange,
		Parent = levelCard,
	}, {
		Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		Ui.new("UIStroke", { Thickness = 3, Color = Pal.orange:Lerp(Color3.new(0, 0, 0), 0.45) }),
	})
	local levelBadge = Ui.new("TextLabel", {
		Size = UDim2.fromScale(0.8, 0.7),
		Position = UDim2.fromScale(0.1, 0.15),
		BackgroundTransparency = 1,
		Font = Ui.Fonts.title,
		TextScaled = true,
		TextColor3 = Pal.white,
		Text = "1",
		Parent = badge,
	})
	Ui.outline(levelBadge, 2, Pal.orange:Lerp(Color3.new(0, 0, 0), 0.55))
	Ui.new("TextLabel", {
		Size = UDim2.fromOffset(120, 20),
		Position = UDim2.fromOffset(76, 8),
		BackgroundTransparency = 1,
		Font = Ui.Fonts.title,
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Pal.white,
		Text = "LEVEL",
		Parent = levelCard,
	})
	local SEGMENTS = 10
	local segments = {}
	for k = 1, SEGMENTS do
		segments[k] = Ui.new("Frame", {
			Size = UDim2.fromOffset(15, 12),
			Position = UDim2.fromOffset(76 + (k - 1) * 18, 32),
			BackgroundColor3 = Pal.white,
			BackgroundTransparency = 0.85,
			Parent = levelCard,
		}, { Ui.new("UICorner", { CornerRadius = UDim.new(0, 4) }) })
	end
	local xpText = Ui.new("TextLabel", {
		Size = UDim2.fromOffset(180, 16),
		Position = UDim2.fromOffset(76, 50),
		BackgroundTransparency = 1,
		Font = Ui.Fonts.body,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Pal.white:Lerp(Pal.indigo, 0.35),
		Text = "",
		Parent = levelCard,
	})
	local function refreshLevel()
		local xp, nextXp = player:GetAttribute("XP") or 0, player:GetAttribute("XPNext") or 100
		levelBadge.Text = tostring(player:GetAttribute("Level") or 1)
		local filled = math.floor(math.clamp(xp / nextXp, 0, 1) * SEGMENTS + 0.0001)
		for k, seg in segments do
			seg.BackgroundColor3 = if k <= filled then Pal.orange else Pal.white
			seg.BackgroundTransparency = if k <= filled then 0 else 0.85
		end
		xpText.Text = `{Format.number(xp)} / {Format.number(nextXp)} XP`
	end
	for _, attribute in { "Level", "XP", "XPNext" } do
		player:GetAttributeChangedSignal(attribute):Connect(refreshLevel)
	end
	refreshLevel()

	function refreshStats()
		local trophies = player:GetAttribute("Trophies") or 0
		for id, button in circuitButtons do
			local c = Config.circuit(id)
			local locked = trophies < c.trophies
			button.Text = if locked then ` {c.name}\n{c.trophies} ★ to unlock` else `{c.icon} {c.name}`
			button.TextSize = if locked then 18 else 22
			button.BackgroundColor3 = if id == selectedCircuit
				then Config.Palette.red
				elseif locked then C.panel
				else C.panelLight
			button.TextColor3 = if locked then C.muted else Color3.new(1, 1, 1)
		end
		local circuit = Config.circuit(selectedCircuit)
		local best = player:GetAttribute("RaceBest_" .. circuit.id)
		modeHint.Text = `{Format.number(circuit.length)} m to the finish   ·   best {if best
			then string.format("%.1f s", best)
			else "—"}   ·   win {Format.credits(circuit.credits)}`
		stats.Text =
			`{Format.credits(player:GetAttribute("Credits") or 0)}     ★ {Format.number(trophies)} trophies      {player:GetAttribute(
				"Ship"
			) or "Scout"}`
	end
	local watched = { "Credits", "Trophies", "Ship" }
	for _, circuit in Config.Circuits do
		table.insert(watched, "RaceBest_" .. circuit.id)
	end
	for _, attribute in watched do
		player:GetAttributeChangedSignal(attribute):Connect(refreshStats)
	end
	refreshStats()
	UiController.Mode = function()
		return selectedMode
	end
	UiController.Circuit = function()
		return selectedCircuit
	end
	-- (menu mode: the main menu's circuit cards pick the circuit)
	UiController.SelectCircuit = function(id: string)
		selectedCircuit = id
		refreshStats()
	end

	------------------------------------------------------------------ hangar
	local hangar = Ui.new("Frame", {
		Name = "Hangar",
		Size = UDim2.fromOffset(1000, 600),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = C.panel,
		Visible = false,
		Parent = gui,
	}, { Ui.corner(14) })
	Ui.label({
		Size = UDim2.new(1, 0, 0, 50),
		Text = "HANGAR",
		TextSize = 38,
		TextColor3 = C.gold,
		Parent = hangar,
	})
	Ui.button({
		Size = UDim2.fromOffset(40, 40),
		Position = UDim2.new(1, -50, 0, 10),
		Text = "X",
		BackgroundColor3 = C.danger,
		Parent = hangar,
	}, function()
		hangar.Visible = false
		menu.Visible = true
	end)
	local list = Ui.new("ScrollingFrame", {
		Size = UDim2.new(1, -30, 1, -70),
		Position = UDim2.fromOffset(15, 60),
		BackgroundTransparency = 1,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		CanvasSize = UDim2.new(),
		ScrollingDirection = Enum.ScrollingDirection.X,
		Parent = hangar,
	}, {
		Ui.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 12),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	local previews = {}
	RunService.RenderStepped:Connect(function()
		if not hangar.Visible then
			return
		end
		local spin = CFrame.Angles(0.15, os.clock() * 0.8, 0)
		for _, model in previews do
			if model.Parent then
				FlightController.placeShip(model, spin)
			end
		end
	end)

	local function renderHangar()
		table.clear(previews)
		for _, child in list:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		local owned = string.split(player:GetAttribute("OwnedShips") or "Scout", ",")
		local current = player:GetAttribute("Ship")
		for order, def in Config.Ships do
			local card = Ui.new("Frame", {
				Name = "Card" .. def.id,
				Size = UDim2.fromOffset(250, 500),
				BackgroundColor3 = C.panelLight,
				LayoutOrder = order,
				Parent = list,
			}, { Ui.corner(12) })
			-- spinning 3D preview of the ship
			local viewport = Ui.new("ViewportFrame", {
				Size = UDim2.new(1, -20, 0, 210),
				Position = UDim2.fromOffset(10, 8),
				BackgroundColor3 = Color3.fromRGB(8, 10, 22),
				Ambient = Color3.fromRGB(170, 170, 190),
				LightColor = Color3.new(1, 1, 1),
				LightDirection = Vector3.new(-1, -1, -1),
				Parent = card,
			}, { Ui.corner(8), Ui.new("UIStroke", { Color = def.glow, Thickness = 2 }) })
			local previewCam = Instance.new("Camera")
			previewCam.FieldOfView = 40
			previewCam.CFrame = CFrame.lookAt(Vector3.new(0, 4, 10), Vector3.new(0, 0, 0))
			previewCam.Parent = viewport
			viewport.CurrentCamera = previewCam
			local model = FlightController.buildShip(def, viewport)
			table.insert(previews, model)
			Ui.label({
				Size = UDim2.new(1, 0, 0, 30),
				Position = UDim2.fromOffset(0, 226),
				Text = def.name,
				TextSize = 30,
				Parent = card,
			})
			Ui.label({
				Size = UDim2.new(1, -20, 0, 160),
				Position = UDim2.fromOffset(10, 268),
				Text = `Speed  {def.maxSpeed}\nHandling  {def.handling}\nShields  {def.shields}`,
				TextSize = 23,
				TextColor3 = C.muted,
				TextYAlignment = Enum.TextYAlignment.Top,
				Font = Ui.Fonts.body,
				Parent = card,
			})
			local has = table.find(owned, def.id) ~= nil
			local selected = current == def.id
			Ui.button({
				Name = "Ship" .. def.id,
				Size = UDim2.new(1, -20, 0, 60),
				Position = UDim2.new(0, 10, 1, -72),
				BackgroundColor3 = if selected then C.good elseif has then C.accent else C.gold,
				Text = if selected then "SELECTED" elseif has then "SELECT" else Format.credits(def.price),
				Parent = card,
			}, function()
				if selected then
					return
				end
				local ok, message = Remotes.Request:InvokeServer("Ship", def.id)
				UiController:Toast(message, if ok then C.good else C.danger)
				if ok and not has then
					-- new ship: watch it arrive in the hangar
					hangar.Visible = false
					HangarController:Arrive(def.id)
					hangar.Visible = true
				end
				task.wait(0.2)
				renderHangar()
			end)
		end
	end

	function UiController.OpenHangar()
		menu.Visible = false
		hangar.Visible = true
		renderHangar()
	end

	------------------------------------------------------------------ upgrades
	local upgrades = Ui.new("Frame", {
		Name = "Upgrades",
		Size = UDim2.fromOffset(760, 700),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = C.panel,
		Visible = false,
		Parent = gui,
	}, { Ui.corner(14) })
	Ui.label({
		Size = UDim2.new(1, 0, 0, 50),
		Text = "UPGRADES",
		TextSize = 38,
		TextColor3 = C.gold,
		Parent = upgrades,
	})
	Ui.button({
		Size = UDim2.fromOffset(40, 40),
		Position = UDim2.new(1, -50, 0, 10),
		Text = "X",
		BackgroundColor3 = C.danger,
		Parent = upgrades,
	}, function()
		upgrades.Visible = false
		menu.Visible = true
	end)
	local upgradeRows = Ui.new("Frame", {
		Size = UDim2.new(1, -30, 1, -70),
		Position = UDim2.fromOffset(15, 60),
		BackgroundTransparency = 1,
		Parent = upgrades,
	}, { Ui.new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }) })

	local function renderUpgrades()
		for _, child in upgradeRows:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		for order, def in Config.Upgrades do
			local level = player:GetAttribute("Up_" .. def.id) or 0
			local row = Ui.new("Frame", {
				Size = UDim2.new(1, 0, 0, 92),
				BackgroundColor3 = C.panelLight,
				LayoutOrder = order,
				Parent = upgradeRows,
			}, { Ui.corner(10) })
			Ui.label({
				Size = UDim2.new(0.62, 0, 0, 30),
				Position = UDim2.fromOffset(14, 6),
				Text = `{def.icon} {def.name}`,
				TextSize = 26,
				TextXAlignment = Enum.TextXAlignment.Left,
				Parent = row,
			})
			Ui.label({
				Size = UDim2.new(0.62, 0, 0, 24),
				Position = UDim2.fromOffset(14, 40),
				Text = `{def.desc} · level {level}/{def.max}  {string.rep("■", level)}{string.rep(
					"□",
					def.max - level
				)}`,
				TextSize = 21,
				TextColor3 = C.muted,
				Font = Ui.Fonts.body,
				TextXAlignment = Enum.TextXAlignment.Left,
				Parent = row,
			})
			local maxed = level >= def.max
			Ui.button({
				Name = "Up" .. def.id,
				Size = UDim2.new(0.32, 0, 0, 64),
				Position = UDim2.new(0.66, 0, 0, 14),
				BackgroundColor3 = if maxed then C.panel else C.gold,
				Text = if maxed then "MAX" else Format.credits(Config.upgradePrice(def, level)),
				Parent = row,
			}, function()
				if maxed then
					return
				end
				local ok, message = Remotes.Request:InvokeServer("Upgrade", def.id)
				UiController:Toast(message, if ok then C.good else C.danger)
				task.wait(0.2)
				renderUpgrades()
			end)
		end
		-- engine trails (cosmetic)
		local trailRow = Ui.new("Frame", {
			Size = UDim2.new(1, 0, 0, 150),
			BackgroundTransparency = 1,
			LayoutOrder = 100,
			Parent = upgradeRows,
		})
		Ui.label({
			Size = UDim2.new(1, 0, 0, 26),
			Text = "ENGINE TRAILS",
			TextColor3 = C.gold,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = trailRow,
		})
		local buttons = Ui.new("Frame", {
			Size = UDim2.new(1, 0, 0, 104),
			Position = UDim2.fromOffset(0, 30),
			BackgroundTransparency = 1,
			Parent = trailRow,
		}, {
			Ui.new("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				Padding = UDim.new(0, 8),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		})
		local ownedTrails = string.split(player:GetAttribute("OwnedTrails") or "Default", ",")
		for order, def in Config.Trails do
			local has = table.find(ownedTrails, def.id) ~= nil
				or (def.pass ~= nil and player:GetAttribute("Pass_" .. def.pass) == true)
			local equipped = (player:GetAttribute("Trail") or "Default") == def.id
			local colors = def.colors or { C.accent }
			local button = Ui.button({
				Name = "Trail" .. def.id,
				-- (the buttons share the row: they always fit, however many trails there are)
				Size = UDim2.new(1 / #Config.Trails, -8 * (#Config.Trails - 1) / #Config.Trails, 0, 104),
				LayoutOrder = order,
				BackgroundColor3 = colors[1],
				TextSize = 18,
				TextWrapped = true,
				Text = if equipped
					then `{def.name}\n✓`
					elseif has then def.name
					elseif def.pass then `{def.name}\n PASS`
					else `{def.name}\n◆{Format.number(def.price)}`,
				Parent = buttons,
			}, function()
				if equipped then
					return
				end
				local ok, message = Remotes.Request:InvokeServer("Trail", def.id)
				UiController:Toast(message, if ok then C.good else C.danger)
				task.wait(0.2)
				renderUpgrades()
			end)
			-- show the trail's gradient on the button
			if #colors > 1 then
				local keys = {}
				for i, color in colors do
					table.insert(keys, ColorSequenceKeypoint.new((i - 1) / (#colors - 1), color))
				end
				button:FindFirstChildOfClass("UIGradient").Color = ColorSequence.new(keys)
				button:FindFirstChildOfClass("UIGradient").Rotation = 0
			end
			if equipped then
				button:FindFirstChildOfClass("UIStroke").Color = Color3.new(1, 1, 1)
				button:FindFirstChildOfClass("UIStroke").Thickness = 4
			end
		end
	end

	function UiController.OpenUpgrades()
		menu.Visible = false
		upgrades.Visible = true
		renderUpgrades()
	end

	------------------------------------------------------------------ HUD
	local hud = Ui.new(
		"Frame",
		{ Name = "Hud", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = gui }
	)
	local distanceLabel = Ui.label({
		Size = UDim2.new(1, 0, 0, 60),
		Position = UDim2.fromOffset(0, 20),
		TextSize = 60,
		Font = Ui.Fonts.title,
		TextStrokeTransparency = 0.3,
		Parent = hud,
	})
	-- no coin / XP counters during a race (they show in the results); a pickup only plays the coin sound
	local coinSound = Instance.new("Sound")
	coinSound.SoundId = Config.Sounds.coinBag
	coinSound.Volume = 0.5
	coinSound.Parent = gui
	FlightController.Pickup.Event:Connect(function()
		coinSound:Play()
	end)
	UiController.ResetWallet = function() end

	local infoLabel = Ui.label({
		Size = UDim2.new(1, 0, 0, 26),
		Position = UDim2.fromOffset(0, 80),
		TextSize = 26,
		TextColor3 = C.muted,
		TextStrokeTransparency = 0.4,
		Parent = hud,
	})
	-- popups (CLOSE!, NEW RECORD!, power-ups, racers out...) stack in the top-right corner, under the
	-- wallet, so they never cover the asteroids ahead
	local popupFeed = Ui.new("Frame", {
		Name = "PopupFeed",
		Size = UDim2.fromOffset(460, 300),
		Position = UDim2.new(1, -20, 0, 100),
		AnchorPoint = Vector2.new(1, 0),
		BackgroundTransparency = 1,
		Parent = hud,
	}, {
		Ui.new("UIListLayout", {
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 4),
		}),
	})
	local popupCount = 0
	FlightController.Changed.Event:Connect(function(state)
		if UiController.SetGuitar then
			local finalStretch = state.race and state.race.toGo < 1200
			UiController.SetGuitar((if finalStretch then 0.3 else 0) + (if state.boosting then 0.1 else 0))
		end
		local ordinal = { "1st", "2nd", "3rd" }
		distanceLabel.Text = if state.race
			then `{ordinal[state.race.place] or (state.race.place .. "th")} / {state.race.total}   ·   LAP {state.race.lap}/{state.race.laps}   ·   {state.race.lapTime}`
			elseif state.toBest then `{Format.number(state.distance)} m   ·    {Format.number(state.toBest)} to best`
			else `{Format.number(state.distance)} m`
		local extra = (if state.boosting then "  BOOST" else "")
			.. (if state.powerups ~= "" then " " .. state.powerups else "")
		local lapInfo = if state.race
			then ` ·   best lap {state.race.bestLap or "-"}   ·   {Format.number(math.max(0, state.race.toGo))} m to go`
			else ""
		infoLabel.Text =
			`{math.floor(state.speed)} km/s   ·   {state.crystals} crystals   ·   {state.shields} shields{lapInfo}{extra}`
	end)
	FlightController.Popup.Event:Connect(function(text, color)
		popupCount += 1
		local line = Ui.label({
			Text = text,
			Size = UDim2.fromOffset(460, 36),
			TextSize = 32,
			Font = Ui.Fonts.title,
			TextColor3 = color,
			TextXAlignment = Enum.TextXAlignment.Right,
			LayoutOrder = -popupCount, -- newest on top
			Parent = popupFeed,
		})
		-- at most 5 lines; each fades out after a moment
		local lines = {}
		for _, child in popupFeed:GetChildren() do
			if child:IsA("TextLabel") then
				table.insert(lines, child)
			end
		end
		table.sort(lines, function(x, y)
			return x.LayoutOrder < y.LayoutOrder
		end)
		for i = 6, #lines do
			lines[i]:Destroy()
		end
		task.delay(1.4, function()
			if line.Parent then
				local outline = line:FindFirstChildOfClass("UIStroke")
				TweenService:Create(line, TweenInfo.new(0.6), { TextTransparency = 1 }):Play()
				if outline then
					TweenService:Create(outline, TweenInfo.new(0.6), { Transparency = 1 }):Play()
				end
				task.wait(0.6)
				line:Destroy()
			end
		end)
	end)

	-- "SPACE to skip" while the slow-motion crash plays
	local skipHint = Ui.label({
		Name = "SkipHint",
		Size = UDim2.new(1, 0, 0, 30),
		Position = UDim2.new(0, 0, 1, -70),
		Text = "SPACE / tap to skip",
		TextSize = 26,
		TextColor3 = C.muted,
		TextStrokeTransparency = 0.4,
		Visible = false,
		Parent = gui,
	})
	-- respawn countdown after a crash in a race
	local respawnLabel = Ui.label({
		Name = "Respawn",
		Size = UDim2.new(1, 0, 0, 90),
		Position = UDim2.fromScale(0, 0.62),
		Text = "",
		TextSize = 64,
		Font = Ui.Fonts.title,
		TextColor3 = C.gold,
		Visible = false,
		Parent = gui,
	})
	FlightController.Respawning.Event:Connect(function(left)
		respawnLabel.Visible = left ~= nil
		if left then
			respawnLabel.Text = if left > 0 then `RESPAWN IN {left}` else "RESPAWNING..."
		end
	end)
	FlightController.Crashing.Event:Connect(function(on)
		skipHint.Visible = on
	end)

	------------------------------------------------------------------ results
	local results = Ui.new("Frame", {
		Name = "Results",
		Size = UDim2.fromOffset(640, 620),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = C.panel,
		Visible = false,
		Parent = gui,
	}, { Ui.corner(14) })
	local resultTitle = Ui.label({
		Name = "Title",
		Size = UDim2.new(1, 0, 0, 50),
		Position = UDim2.fromOffset(0, 10),
		Text = "CRASHED",
		TextSize = 42,
		TextColor3 = C.danger,
		Parent = results,
	})
	local resultText = Ui.label({
		Size = UDim2.new(1, -40, 0, 440),
		Position = UDim2.fromOffset(20, 64),
		TextSize = 24,
		Font = Ui.Fonts.body,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = results,
	})
	Ui.button({
		Name = "Again",
		Size = UDim2.fromOffset(300, 68),
		Position = UDim2.new(0.5, -150, 1, -90),
		Text = "▶ AGAIN",
		BackgroundColor3 = C.good,
		Parent = results,
	}, function()
		results.Visible = false
		UiController.Play()
	end)
	-- close the results (X, like the other windows); the menu comes back when you're on the square
	Ui.button({
		Name = "Close",
		Size = UDim2.fromOffset(50, 50),
		Position = UDim2.new(1, -62, 0, 12),
		Text = "X",
		BackgroundColor3 = C.danger,
		Parent = results,
	}, function()
		results.Visible = false
		menu.Visible = true
	end)

	FlightController.Ended.Event:Connect(function(run)
		hud.Visible = false
		if not run.race then
			UiController.Music(false) -- races keep their music while you spectate
			player:SetAttribute("InRace", false)
		end
		local ok, result = Remotes.Request:InvokeServer("EndRun", run)
		resultTitle.Text = if ok and result.finished then "FINISHED!" else "DIDN'T FINISH"
		resultTitle.TextColor3 = if ok and result.finished then C.gold else C.danger
		if ok and result.race then
			resultText.Text =
				`Distance  {Format.number(result.distance)} m   ·   Crystals  {run.crystals}\nEarned  {Format.credits(
					result.earned
				)}   ·   +{result.xp} XP\n\n⏳ Waiting for the other racers...`
			for _, name in result.achievements or {} do
				resultText.Text ..= `\n★ {name}`
			end
		elseif ok then
			resultText.Text =
				`{result.mode}{if result.newBest then "·  ★ NEW BEST!" else ""}\nDistance  {Format.number(
					result.distance
				)} m\nBest  {Format.number(result.best)} m\nBest combo  x{run.bestCombo}\nCrystals  {run.crystals}\n\nEarned  {Format.credits(
					result.earned
				)}   ·   +{result.xp} XP`
			for _, name in result.achievements or {} do
				resultText.Text ..= `\n★ {name}`
			end
			if #result.levelsGained > 0 then
				resultText.Text ..= `\n▶ LEVEL UP! Level {result.level}`
				UiController:Toast(`▶ LEVEL {result.level}!`, C.gold)
			end
		else
			resultText.Text = tostring(result)
		end
		-- races: the results wait for the podium and the news (RaceOver below)
		if not run.race then
			results.Visible = true
		end
	end)

	-- end of a race: Galaxia News front page, then a fade back to the lobby with the results
	-- Menu mode: no news and no report. Your rank fills the screen (FIRST!, 2ND...), then back to
	-- the menu, where what you earned flies into the pills (HubController.Collect).
	local rankBanner = Ui.new("Frame", {
		Name = "RankBanner",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 30,
		Parent = gui,
	})
	local rankScale = Ui.new("UIScale", { Parent = rankBanner })
	local rankTitle = Ui.label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.new(1, 0, 0, 150),
		Position = UDim2.fromScale(0.5, 0.42),
		Text = "",
		TextSize = 140,
		Font = Ui.Fonts.title,
		ZIndex = 31,
		Parent = rankBanner,
	})
	Ui.new("UIStroke", { Color = Color3.fromRGB(20, 20, 40), Thickness = 6, Parent = rankTitle })
	local rankSub = Ui.label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.new(1, 0, 0, 44),
		Position = UDim2.fromScale(0.5, 0.56),
		Text = "",
		TextSize = 36,
		TextColor3 = Color3.new(1, 1, 1),
		ZIndex = 31,
		Parent = rankBanner,
	})
	Ui.new("UIStroke", { Color = Color3.fromRGB(20, 20, 40), Thickness = 3, Parent = rankSub })
	local lastOver = nil -- the server's race result (Remotes.Race "Over")
	local function showRank(): boolean
		local over = lastOver
		if not over then
			return false
		end
		local words = { "FIRST!", "SECOND!", "THIRD!" }
		local place = over.place or 0
		if over.finished then
			rankTitle.Text = words[place] or `{place}TH`
			rankTitle.TextColor3 = if place == 1
				then C.gold
				elseif place == 2 then Color3.fromRGB(220, 228, 240)
				elseif place == 3 then Color3.fromRGB(230, 150, 90)
				else Color3.new(1, 1, 1)
		else
			rankTitle.Text = "DIDN'T FINISH"
			rankTitle.TextColor3 = C.danger
		end
		local mine
		for _, r in over.standings or {} do
			if r.place == place then
				mine = r
			end
		end
		rankSub.Text = string.upper(over.circuit or "")
			.. (if mine and mine.state == "done" then string.format("   ·   %.1f s", mine.time or 0) else "")
			.. `   ·   {place} / {#(over.standings or {})}`
		rankBanner.Visible = true
		rankScale.Scale = 2.2
		TweenService:Create(rankScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = 1,
		}):Play()
		return true
	end
	FlightController.RaceOver.Event:Connect(function(data, log, podium, racerDef)
		if not Config.MenuMode then
			RaceShow.news(data, log, podium, FlightController.buildShip, racerDef)
		else
			-- the rank, over the race, for a moment
			local t0 = os.clock()
			while not lastOver and os.clock() - t0 < 2 do
				task.wait(0.1)
			end
			if showRank() then
				task.wait(2.6)
			end
		end
		RaceShow.fade(function()
			FlightController.CleanupRace()
			player:SetAttribute("InRace", false)
			hud.Visible = false
			UiController.Music(false)
			rankBanner.Visible = false
			lastOver = nil
			if Config.MenuMode then
				-- back at the menu (no report to close): the earnings fly in
				menu.Visible = true
				task.delay(0.6, function()
					require(script.Parent.HubController).Collect()
				end)
			else
				results.Visible = true
			end
		end)
	end)

	-- matchmaking overlay while the race fills up (bots join at the end of the countdown)
	local queuePanel = Ui.new("Frame", {
		Name = "Queue",
		Size = UDim2.fromOffset(460, 190),
		Position = UDim2.fromScale(0.5, 0.4),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = C.panel,
		Visible = false,
		ZIndex = 20,
		Parent = gui,
	}, { Ui.corner(14) })
	Ui.stylePanel(queuePanel, C.gold)
	local queueText = Ui.label({
		Size = UDim2.new(1, -20, 0, 90),
		Position = UDim2.fromOffset(10, 10),
		Text = "",
		TextSize = 30,
		Font = Ui.Fonts.title,
		TextWrapped = true,
		ZIndex = 21,
		Parent = queuePanel,
	})
	local queueUntil = 0
	Ui.button({
		Name = "CancelQueue",
		Size = UDim2.fromOffset(200, 54),
		Position = UDim2.new(0.5, -100, 1, -70),
		Text = "CANCEL",
		BackgroundColor3 = C.danger,
		ZIndex = 21,
		Parent = queuePanel,
	}, function()
		Remotes.Request:InvokeServer("LeaveRace")
		queuePanel.Visible = false
		menu.Visible = true
	end)
	task.spawn(function()
		while true do
			task.wait(0.25)
			if queuePanel.Visible then
				local c = Config.circuit(selectedCircuit)
				queueText.Text = `{c.icon} {c.name}\nFinding racers... {math.max(0, queueUntil - os.time())}`
			end
		end
	end)

	-- RACE: join the selected circuit's queue. The server answers with Race "Start" (below).
	-- race = { circuit, seed, galaxy } from that event: launch for real.
	function UiController.Play(race: {
		circuit: string,
		seed: number,
		galaxy: string?,
		startIn: number?,
		racers: any?,
		teams: any?,
		team: number?,
	}?)
		if FlightController:IsRunning() or HangarController:IsBusy() then
			return
		end
		if not race then
			local ok, startsAt = Remotes.Request:InvokeServer("JoinRace", selectedCircuit)
			if not ok then
				UiController:Toast(tostring(startsAt), C.danger)
				return
			end
			queueUntil = startsAt
			menu.Visible = false
			results.Visible = false
			queuePanel.Visible = true
			return
		end
		queuePanel.Visible = false
		results.Visible = false
		local modeId = "Classic"
		local shipId = player:GetAttribute("Ship") or "Scout"
		menu.Visible = false
		hangar.Visible = false
		UiController.Music(true)
		player:SetAttribute("InRace", true) -- (client only) hides the hub pills from the intro on
		-- the pre-race show fills the time until everyone launches (minus the launch cutscene)
		if race.startIn and race.racers then
			-- show, countdown and the whole grid launching together (ends when the race starts)
			HangarController:RaceIntro(race, math.max(0, race.startIn - 2.7))
		else
			HangarController:Launch(shipId) -- leaves the mothership through the bay door
		end
		-- white flash hides the cut from the launch cutscene to the race: quick fade to white,
		-- the race starts underneath, then the white fades away
		local flashGui = Ui.new("ScreenGui", {
			Name = "StartFlash",
			IgnoreGuiInset = true,
			DisplayOrder = 50,
			Parent = player:WaitForChild("PlayerGui"),
		})
		local flash = Ui.new("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Parent = flashGui,
		})
		local flashIn =
			TweenService:Create(flash, TweenInfo.new(0.12, Enum.EasingStyle.Quad), { BackgroundTransparency = 0 })
		flashIn:Play()
		flashIn.Completed:Wait()
		task.delay(0.15, function()
			TweenService:Create(flash, TweenInfo.new(0.8, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 }):Play()
			task.wait(0.85)
			flashGui:Destroy()
		end)
		hud.Visible = true
		UiController.ResetWallet()
		FlightController:Run(shipId, modeId, {
			seed = race.seed,
			galaxy = race.galaxy,
			circuit = race.circuit,
			teams = race.teams,
			team = race.team,
			racers = race.racers,
		})
	end

	Remotes.Race.OnClientEvent:Connect(function(kind: string, data)
		if kind == "Start" then
			selectedCircuit = data.circuit
			UiController.Play({
				circuit = data.circuit,
				seed = data.seed,
				galaxy = data.galaxy,
				startIn = data.startIn,
				racers = data.racers,
				teams = data.teams,
				team = data.team,
			})
			if data.teams and data.team then
				local mine = data.teams[data.team]
				UiController:Toast(`Team race: you fly for team {mine.name}`, mine.color)
			end
		elseif kind == "Over" then
			lastOver = data
			local lines = {
				`\n{data.circuit}{if data.private then " (private)" elseif data.training then " (training)" else ""}: {if data.finished
					then "you finished"
					else "you didn't finish"}`,
			}
			-- team race: team scores first (points by finishing place)
			if data.teams then
				for _, t in data.teams do
					local mark = if t.team == data.myTeam then "▶ " else ""
					table.insert(lines, `{mark}Team {t.name}   {t.score} pts`)
				end
				table.insert(lines, "")
			end
			local ordinal = { "1st", "2nd", "3rd" }
			for _, r in data.standings do
				local mark = if r.place == data.place then "▶ " else ""
				local tail = if r.state == "done"
					then string.format("%.1f s", r.time or 0)
					elseif r.state == "out" then `OUT at {Format.number(r.distance)} m`
					else `DNF {Format.number(r.distance)} m`
				table.insert(lines, `{mark}{ordinal[r.place] or (r.place .. "th")}  {r.name}   {tail}`)
			end
			table.insert(
				lines,
				if data.training
					then "\nTraining: no trophies at stake. Press RACE for the real thing!"
					else `\n+{data.trophies} ★{if data.credits > 0
						then " ·   +" .. Format.credits(data.credits)
						else ""}`
			)
			resultText.Text = resultText.Text:gsub("\n\n⏳ Waiting for the other racers%.%.%.", "")
				.. table.concat(lines, "\n")
			if data.place == 1 and data.finished and not Config.MenuMode then
				UiController:Toast(" YOU WON THE RACE!", C.gold)
			end
		end
	end)

	-- progress that can't be saved (Roblox data outage): say so instead of losing it silently
	local function saveWarning()
		if player:GetAttribute("SaveError") and not RunService:IsStudio() then
			UiController:Toast("Your progress can't be saved right now. Please rejoin later.", C.danger)
		end
	end
	player:GetAttributeChangedSignal("SaveError"):Connect(saveWarning)
	task.delay(8, saveWarning) -- (once the loading screen is gone)

	-- popular-game look for the windows
	Ui.stylePanel(hangar, C.accent)
	Ui.stylePanel(upgrades, C.gold)
	Ui.stylePanel(results, C.danger)
	Ui.stylePanel(missionsPanel, C.gold)

	------------------------------------------------------------------ revive offer
	local revive = Ui.new("Frame", {
		Name = "Revive",
		Size = UDim2.fromOffset(540, 290),
		Position = UDim2.fromScale(0.5, 0.45),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = C.panel,
		Visible = false,
		ZIndex = 15,
		Parent = gui,
	}, { Ui.corner(16) })
	Ui.stylePanel(revive, C.good)
	Ui.label({
		Size = UDim2.new(1, 0, 0, 50),
		Position = UDim2.fromOffset(0, 10),
		Text = "CONTINUE?",
		TextSize = 48,
		Font = Ui.Fonts.title,
		TextColor3 = C.good,
		ZIndex = 16,
		Parent = revive,
	})
	local reviveBarBack = Ui.new("Frame", {
		Size = UDim2.new(1, -40, 0, 12),
		Position = UDim2.fromOffset(20, 70),
		BackgroundColor3 = C.panelLight,
		ZIndex = 16,
		Parent = revive,
	}, { Ui.corner(6) })
	local reviveBar = Ui.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.good,
		ZIndex = 17,
		Parent = reviveBarBack,
	}, { Ui.corner(6) })
	local reviveCost = 0
	local reviveDecided = false
	local function decide(accept: boolean)
		if reviveDecided then
			return
		end
		reviveDecided = true
		if accept then
			local ok, message = Remotes.Request:InvokeServer("Revive", reviveCost)
			if not ok then
				UiController:Toast(message, C.danger)
			end
			accept = ok
		end
		revive.Visible = false
		FlightController:AnswerRevive(accept)
	end
	local reviveYes = Ui.button({
		Name = "Yes",
		Size = UDim2.fromOffset(230, 64),
		Position = UDim2.fromOffset(20, 100),
		BackgroundColor3 = C.good,
		Text = "",
		ZIndex = 16,
		Parent = revive,
	}, function()
		decide(true)
	end)
	Ui.button({
		Name = "No",
		Size = UDim2.fromOffset(130, 64),
		Position = UDim2.new(1, -150, 0, 100),
		BackgroundColor3 = C.panelLight,
		Text = "NO",
		ZIndex = 16,
		Parent = revive,
	}, function()
		decide(false)
	end)
	Ui.label({
		Size = UDim2.new(1, 0, 0, 24),
		Position = UDim2.new(0, 0, 1, -44),
		Text = "Keep your distance, crystals and combo bonus!",
		TextSize = 22,
		TextColor3 = C.muted,
		ZIndex = 16,
		Parent = revive,
	})
	FlightController.ReviveOffer.Event:Connect(function(cost)
		reviveCost = cost
		reviveDecided = false
		local credits = player:GetAttribute("Credits") or 0
		reviveYes.Text = `▶ ◆{Format.number(cost)}`
		reviveYes.BackgroundColor3 = if credits >= cost then C.good else C.panelLight
		revive.Visible = true
		reviveBar.Size = UDim2.fromScale(1, 1)
		local seconds = Config.Run.reviveSeconds
		TweenService
			:Create(reviveBar, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(0, 1) })
			:Play()
		task.delay(seconds, function()
			if revive.Visible then
				decide(false)
			end
		end)
	end)

	------------------------------------------------------------------ store (the SHOP window)
	-- the SHOP lives in ShopController (also opened from the hub's SHOP button)
	local function openShop(tab: string)
		require(script.Parent.ShopController).Open(tab)
	end
	Ui.button({
		Name = "StoreButton",
		Size = UDim2.fromOffset(200, 60),
		Position = UDim2.new(1, -216, 0, 70),
		Text = "SHOP",
		TextSize = 26,
		BackgroundColor3 = C.good,
		Parent = menu,
	}, function()
		openShop("PACKS")
	end)
	UiController.Openers.Store = function()
		openShop("PACKS")
	end

	------------------------------------------------------------------ achievements
	local trophies = Ui.new("Frame", {
		Name = "Achievements",
		Size = UDim2.fromOffset(900, 640),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = C.panel,
		Visible = false,
		ZIndex = 10,
		Parent = gui,
	}, { Ui.corner(16) })
	Ui.stylePanel(trophies, C.gold)
	Ui.label({
		Size = UDim2.new(1, 0, 0, 56),
		Position = UDim2.fromOffset(0, 8),
		Text = "★ ACHIEVEMENTS",
		TextSize = 44,
		Font = Ui.Fonts.title,
		TextColor3 = C.gold,
		ZIndex = 11,
		Parent = trophies,
	})
	Ui.button({
		Size = UDim2.fromOffset(50, 50),
		Position = UDim2.new(1, -62, 0, 12),
		Text = "X",
		BackgroundColor3 = C.danger,
		ZIndex = 11,
		Parent = trophies,
	}, function()
		trophies.Visible = false
		menu.Visible = true
	end)
	local trophyGrid = Ui.new("Frame", {
		Size = UDim2.new(1, -40, 1, -84),
		Position = UDim2.fromOffset(20, 72),
		BackgroundTransparency = 1,
		ZIndex = 11,
		Parent = trophies,
	}, {
		Ui.new("UIGridLayout", {
			CellSize = UDim2.new(0.5, -6, 0, 84),
			CellPadding = UDim2.fromOffset(12, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	local function renderTrophies()
		for _, child in trophyGrid:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		local ok, achievements = pcall(HttpService.JSONDecode, HttpService, player:GetAttribute("Achievements") or "[]")
		achievements = if ok then achievements else {}
		for i, a in achievements do
			local tile = Ui.new("Frame", {
				BackgroundColor3 = if a.done then Color3.fromRGB(40, 90, 55) else C.panelLight,
				LayoutOrder = i,
				ZIndex = 11,
				Parent = trophyGrid,
			}, { Ui.corner(10) })
			Ui.label({
				Size = UDim2.new(1, -20, 0, 30),
				Position = UDim2.fromOffset(12, 4),
				Text = (if a.done then " " else "★ ") .. a.name,
				TextSize = 24,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = if a.done then C.good else C.text,
				ZIndex = 12,
				Parent = tile,
			})
			Ui.label({
				Size = UDim2.new(1, -20, 0, 22),
				Position = UDim2.fromOffset(12, 34),
				Text = `{a.desc}  ·  {Format.credits(a.reward)}`,
				TextSize = 17,
				TextColor3 = C.muted,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 12,
				Parent = tile,
			})
			local bar = Ui.new("Frame", {
				Size = UDim2.new(1, -24, 0, 10),
				Position = UDim2.fromOffset(12, 64),
				BackgroundColor3 = C.panel,
				ZIndex = 12,
				Parent = tile,
			}, { Ui.corner(5) })
			Ui.new("Frame", {
				Size = UDim2.fromScale(math.clamp(a.progress / a.target, 0, 1), 1),
				BackgroundColor3 = if a.done then C.good else C.gold,
				ZIndex = 13,
				Parent = bar,
			}, { Ui.corner(5) })
		end
	end
	Ui.button({
		Name = "AchievementsButton",
		Size = UDim2.fromOffset(200, 60),
		Position = UDim2.new(1, -216, 0, 140),
		Text = "★ TROPHIES",
		TextSize = 24,
		BackgroundColor3 = C.gold,
		Parent = menu,
	}, function()
		UiController.Openers.Trophies()
	end)
	UiController.Openers.Trophies = function()
		menu.Visible = false
		trophies.Visible = true
		renderTrophies()
	end

	------------------------------------------------------------------ sky
	-- the mothership's sky: picked / bought in the SHOP's SKYBOX tab
	local galaxyButton = Ui.button({
		Name = "GalaxyButton",
		Size = UDim2.fromOffset(200, 60),
		Position = UDim2.new(1, -216, 0, 210),
		Text = "SKY",
		TextSize = 24,
		BackgroundColor3 = Color3.fromRGB(140, 80, 230),
		Parent = menu,
	}, function()
		openShop("SKYBOX")
	end)
	UiController.Openers.Galaxies = function()
		openShop("SKYBOX")
	end
	local function refreshGalaxyButton()
		galaxyButton.Text = "" .. Config.galaxy(player:GetAttribute("Galaxy")).name:upper()
	end
	player:GetAttributeChangedSignal("Galaxy"):Connect(refreshGalaxyButton)
	refreshGalaxyButton()

	------------------------------------------------------------------ hangar (customize in 3D)
	-- The camera flies into the hangar to your ship (GarageController); this side panel switches
	-- ships, paints, decorations and the modular BUILD tool.
	local custom = Ui.new("Frame", {
		Name = "Customize",
		Size = UDim2.fromOffset(470, 600),
		Position = UDim2.new(1, -16, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundColor3 = C.panel,
		BackgroundTransparency = 0.08,
		Visible = false,
		ZIndex = 10,
		Parent = gui,
	}, { Ui.corner(16) })
	Ui.stylePanel(custom, Color3.fromRGB(255, 120, 200))
	Ui.label({
		Size = UDim2.new(1, -80, 0, 50),
		Position = UDim2.fromOffset(20, 8),
		Text = "HANGAR",
		TextSize = 40,
		Font = Ui.Fonts.title,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(255, 150, 210),
		ZIndex = 11,
		Parent = custom,
	})
	-- ship name, paint and decorations, bottom-left over the 3D view
	local previewName = Ui.label({
		Name = "GarageInfo",
		Size = UDim2.new(1, -620, 0, 40),
		Position = UDim2.new(0, 24, 1, -110),
		Text = "",
		TextSize = 30,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextStrokeTransparency = 0.3,
		Visible = false,
		Parent = gui,
	})
	local viewButtons = Ui.label({
		Name = "GarageView",
		Size = UDim2.fromOffset(520, 30),
		Position = UDim2.new(0, 24, 1, -56),
		Text = "Right-click + drag to turn the ship  ·  wheel to zoom",
		TextSize = 22,
		TextColor3 = C.muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextStrokeTransparency = 0.4,
		Visible = false,
		Parent = gui,
	})
	-- try before you buy: an item you don't own is shown on your ship, with a BUY bar
	local preview: { kind: string, id: string, name: string, price: number }? = nil
	local function setPreview(p)
		preview = p
		if not p then
			HangarController:SetPreview(nil)
		elseif p.kind == "Ship" then
			HangarController:SetPreview({ ship = p.id })
		elseif p.kind == "Paint" then
			HangarController:SetPreview({ paint = p.id })
		else
			-- a decoration is tried on with the ones you already wear
			local on = {}
			for _, id in string.split(player:GetAttribute("Decor") or "", ",") do
				if id ~= "" and id ~= "None" then
					table.insert(on, id)
				end
			end
			table.insert(on, p.id)
			HangarController:SetPreview({ decor = table.concat(on, ",") })
		end
	end
	local function closeGarage()
		setPreview(nil)
		GarageController:Exit()
		custom.Visible = false
		previewName.Visible = false
		viewButtons.Visible = false
		menu.Visible = true
	end
	Ui.button({
		Name = "Close",
		Size = UDim2.fromOffset(50, 50),
		Position = UDim2.new(1, -62, 0, 10),
		Text = "X",
		BackgroundColor3 = C.danger,
		ZIndex = 11,
		Parent = custom,
	}, closeGarage)
	-- tabs
	local tabs = if Config.MenuMode then { "SHIPS", "PAINT", "DECOR" } else { "SHIPS", "PAINT", "DECOR", "BUILD" }
	local currentTab = "SHIPS"
	local tabButtons = {}
	local content = Ui.new("ScrollingFrame", {
		Size = UDim2.new(1, -24, 1, -214), -- (room for the BUY bar at the bottom)
		Position = UDim2.fromOffset(16, 118),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ZIndex = 11,
		Parent = custom,
	}, {
		Ui.new("UIGridLayout", {
			CellSize = UDim2.fromOffset(136, 84),
			CellPadding = UDim2.fromOffset(10, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	local renderCustom
	-- BUY bar (bottom of the panel): what you're trying on, its price, BUY and CANCEL
	local buyBar = Ui.new("Frame", {
		Name = "BuyBar",
		Size = UDim2.new(1, -32, 0, 72),
		Position = UDim2.new(0, 16, 1, -86),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 11,
		Parent = custom,
	})
	local buyLabel = Ui.label({
		Size = UDim2.new(1, -330, 1, 0),
		Text = "",
		TextSize = 20,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 12,
		Parent = buyBar,
	})
	local buyButton = Ui.button({
		Name = "Buy",
		Size = UDim2.fromOffset(190, 60),
		Position = UDim2.new(1, -320, 0, 6),
		Text = "BUY",
		TextSize = 22,
		BackgroundColor3 = C.gold,
		ZIndex = 12,
		Parent = buyBar,
	}, function()
		local p = preview
		if not p then
			return
		end
		local ok, message = Remotes.Request:InvokeServer(p.kind, p.id)
		UiController:Toast(message, if ok then C.good else C.danger)
		if ok then
			setPreview(nil)
			renderCustom()
		end
	end)
	Ui.button({
		Name = "CancelPreview",
		Size = UDim2.fromOffset(120, 60),
		Position = UDim2.new(1, -120, 0, 6),
		Text = "CANCEL",
		TextSize = 18,
		BackgroundColor3 = C.panelLight,
		ZIndex = 12,
		Parent = buyBar,
	}, function()
		setPreview(nil)
		renderCustom()
	end)
	for i, name in tabs do
		tabButtons[name] = Ui.button({
			Name = "Tab" .. name,
			Size = UDim2.fromOffset(104, 46),
			Position = UDim2.fromOffset(16 + (i - 1) * 110, 62),
			Text = name,
			TextSize = 20,
			ZIndex = 11,
			Parent = custom,
		}, function()
			currentTab = name
			setPreview(nil)
			GarageController:SetBuilding(name == "BUILD")
			renderCustom()
		end)
	end
	local function chip(order: number, name: string, text: string, color: Color3, onClick: () -> ()): GuiButton
		return Ui.button({
			Name = name,
			Text = text,
			TextSize = 18,
			TextWrapped = true,
			BackgroundColor3 = color,
			LayoutOrder = order,
			ZIndex = 12,
			Parent = content,
		}, onClick)
	end
	local function request(action: string, arg: any)
		local ok, message = Remotes.Request:InvokeServer(action, arg)
		UiController:Toast(message, if ok then C.good else C.danger)
	end
	function renderCustom()
		for name, button in tabButtons do
			button.BackgroundColor3 = if name == currentTab then Color3.fromRGB(230, 90, 170) else C.panelLight
		end
		for _, child in content:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		-- info line
		local decorNames = {}
		for _, id in string.split(player:GetAttribute("Decor") or "", ",") do
			if id ~= "" and id ~= "None" then
				table.insert(decorNames, Config.decor(id).name)
			end
		end
		previewName.Text = `{Config.ship(player:GetAttribute("Ship")).name} · {Config.paint(
			player:GetAttribute("Paint")
		).name}` .. (if #decorNames > 0 then " · " .. table.concat(decorNames, " + ") else "")
		buyBar.Visible = preview ~= nil
		if preview then
			previewName.Text = `TRYING ON: {preview.name}`
			buyLabel.Text = `{preview.name}\n{Format.credits(preview.price)}`
			local credits = player:GetAttribute("Credits") or 0
			buyButton.Text = if credits >= preview.price then "BUY" else "NOT ENOUGH ◆"
			buyButton.BackgroundColor3 = if credits >= preview.price then C.gold else C.panelLight
		end
		if currentTab == "SHIPS" then
			local owned = string.split(player:GetAttribute("OwnedShips") or "Scout", ",")
			local current = player:GetAttribute("Ship")
			for order, def in Config.Ships do
				local has = table.find(owned, def.id) ~= nil
				local on = current == def.id
				local trying = preview ~= nil and preview.kind == "Ship" and preview.id == def.id
				local chipButton = chip(
					order,
					"GarageShip" .. def.id,
					`{def.name}\n{if on
						then "FLYING"
						elseif trying then "PREVIEW"
						elseif has then "select"
						else Format.credits(def.price)}`,
					if on then C.good elseif has then C.panelLight else C.gold,
					function()
						if has then
							setPreview(nil)
							if not on then
								request("Ship", def.id)
							end
						else
							-- not yours: try it on first, BUY from the bar
							setPreview({ kind = "Ship", id = def.id, name = def.name, price = def.price })
						end
						renderCustom()
					end
				)
				if trying then
					local outline = chipButton:FindFirstChildOfClass("UIStroke") -- (buttons have one: recolour it)
					if outline then
						outline.Color, outline.Thickness, outline.Transparency = Color3.new(1, 1, 1), 5, 0
					end
				end
			end
		elseif currentTab == "PAINT" or currentTab == "DECOR" then
			local kind = if currentTab == "PAINT" then "Paint" else "Decor"
			local items = if kind == "Paint" then Config.Paints else Config.Decors
			local owned = string.split(player:GetAttribute("Owned" .. kind .. "s") or "", ",")
			local equipped = player:GetAttribute(kind)
			for order, def in items do
				local has = def.price == 0 or table.find(owned, def.id) ~= nil
				local on = equipped == def.id or (equipped == nil and order == 1)
				if kind == "Decor" then
					-- several decorations at once: each one toggles; "None" removes them all
					on = table.find(string.split(equipped or "None", ","), def.id) ~= nil
				end
				local trying = preview ~= nil and preview.kind == kind and preview.id == def.id
				local button = chip(
					order,
					kind .. def.id,
					`{def.name}\n{if on
							and kind == "Decor"
							and def.id ~= "None"
						then "ON (remove)"
						elseif on then "EQUIPPED"
						elseif trying then "PREVIEW"
						elseif has then (if kind == "Decor" then "add" else "equip")
						else Format.credits(def.price)}`,
					if on then C.good elseif has then C.panelLight else C.gold,
					function()
						if not has then
							-- not yours: try it on first, BUY from the bar
							setPreview({ kind = kind, id = def.id, name = def.name, price = def.price })
							renderCustom()
							return
						end
						setPreview(nil)
						if on and (kind == "Paint" or def.id == "None") then
							renderCustom()
							return
						end
						request(kind, def.id)
					end
				)
				if trying then
					local outline = button:FindFirstChildOfClass("UIStroke") -- (buttons have one: recolour it)
					if outline then
						outline.Color, outline.Thickness, outline.Transparency = Color3.new(1, 1, 1), 5, 0
					end
				end
				if kind == "Paint" and def.color then
					Ui.new("Frame", {
						Size = UDim2.new(1, -16, 0, 10),
						Position = UDim2.fromOffset(8, 6),
						BackgroundColor3 = def.color,
						ZIndex = 13,
						Parent = button,
					}, { Ui.corner(4), Ui.new("UIStroke", { Color = def.glow, Thickness = 2 }) })
				end
			end
		else -- BUILD
			local state = GarageController:State()
			local order = 0
			local function nextOrder()
				order += 1
				return order
			end
			for _, kind in Config.BuildParts do
				chip(
					nextOrder(),
					"BuildPart" .. kind.id,
					kind.name,
					if state.tool == "place" and state.partId == kind.id
						then Color3.fromRGB(230, 90, 170)
						else C.panelLight,
					function()
						GarageController:SetPart(kind.id)
					end
				)
			end
			for i, color in Config.BuildColors do
				local swatch = chip(nextOrder(), "BuildColor" .. i, "", color, function()
					GarageController:SetColor(i)
				end)
				if state.colorIndex == i then
					Ui.new("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 4, Parent = swatch })
				end
			end
			chip(
				nextOrder(),
				"BuildDelete",
				"DELETE tool",
				if state.tool == "delete" then C.danger else C.panelLight,
				function()
					GarageController:SetTool(if state.tool == "delete" then "place" else "delete")
				end
			)
			chip(nextOrder(), "BuildUndo", "UNDO", C.panelLight, function()
				GarageController:Undo()
			end)
			chip(nextOrder(), "BuildClear", "CLEAR ALL", C.panelLight, function()
				GarageController:Clear()
			end)
			chip(
				nextOrder(),
				"BuildSave",
				`SAVE\n{state.count}/{state.max} parts`,
				if state.unsaved then C.good else C.panelLight,
				function()
					local ok, message = GarageController:Save()
					UiController:Toast(message, if ok then C.good else C.danger)
				end
			)
			local help = Ui.label({
				Text = "Click on your ship to add the part. R rotates it. Right-click + drag turns the view.",
				TextSize = 16,
				TextWrapped = true,
				TextColor3 = C.muted,
				LayoutOrder = nextOrder(),
				ZIndex = 12,
				Parent = content,
			})
			help.Size = UDim2.fromOffset(136, 84)
		end
	end
	GarageController.Changed.Event:Connect(function()
		if custom.Visible then
			renderCustom()
		end
	end)
	for _, attribute in { "Paint", "Decor", "OwnedPaints", "OwnedDecors", "OwnedShips", "Ship" } do
		player:GetAttributeChangedSignal(attribute):Connect(function()
			if custom.Visible then
				renderCustom()
			end
		end)
	end
	Ui.button({
		Name = "CustomizeButton",
		Size = UDim2.fromOffset(200, 60),
		Position = UDim2.new(1, -216, 0, 280),
		Text = "HANGAR",
		TextSize = 22,
		BackgroundColor3 = Color3.fromRGB(230, 90, 170),
		Parent = menu,
	}, function()
		UiController.Openers.Customize()
	end)
	UiController.Openers.Customize = function()
		if GarageController:IsOpen() then
			return
		end
		menu.Visible = false
		RaceShow.fade(function()
			currentTab = "SHIPS"
			GarageController:Enter()
			custom.Visible = true
			previewName.Visible = true
			viewButtons.Visible = true
			renderCustom()
		end)
	end

	UiController.Openers.Hangar = function()
		UiController.OpenHangar()
	end
	UiController.Openers.Upgrades = function()
		UiController.OpenUpgrades()
	end
	-- lobby terminals: a ProximityPrompt with an "Opens" attribute opens that window
	game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt)
		local opens = prompt:GetAttribute("Opens")
		local open = opens and UiController.Openers[opens]
		if open and not FlightController:IsRunning() and not HangarController:IsBusy() then
			open()
		end
	end)

	------------------------------------------------------------------ music
	local function music(id: string): Sound
		local sound = Instance.new("Sound")
		sound.SoundId = Config.Sounds[id]
		sound.Looped = true
		sound.Volume = 0.35
		sound.Parent = gui
		return sound
	end
	local menuMusic, runMusic = music("musicMenu"), music("musicRun")
	-- the electric-guitar layer: silent at first, swells in the final stretch of a race and while
	-- boosting (UiController's HUD handler sets guitarTarget)
	local guitar = music("musicGuitar")
	guitar.Volume = 0
	local guitarTarget = 0
	UiController.SetGuitar = function(target: number)
		guitarTarget = target
	end
	RunService.Heartbeat:Connect(function(dt)
		guitar.Volume += (guitarTarget - guitar.Volume) * math.min(1, dt * 1.5)
		-- the base track ducks a little under the guitars
		if runMusic.IsPlaying then
			runMusic.Volume = 0.35 - guitar.Volume * 0.4
		end
	end)
	menuMusic:Play()
	UiController.Music = function(running: boolean)
		if running then
			menuMusic:Pause()
			runMusic.TimePosition = 0
			runMusic:Play()
			guitar.TimePosition = 0
			guitar:Play()
			guitarTarget = 0
		else
			runMusic:Stop()
			guitar:Stop()
			guitarTarget = 0
			menuMusic.Volume = 0.35
			menuMusic:Resume()
		end
	end

	------------------------------------------------------------------ daily reward popup
	local shownClaim = nil -- show each day's claim only once
	local function showDaily()
		local raw = player:GetAttribute("DailyClaim") or ""
		local ok, claim = pcall(HttpService.JSONDecode, HttpService, raw)
		if not ok or typeof(claim) ~= "table" or raw == shownClaim then
			return
		end
		shownClaim = raw
		local old = gui:FindFirstChild("Daily")
		if old then
			old:Destroy()
		end
		local panel = Ui.new("Frame", {
			Name = "Daily",
			Size = UDim2.fromOffset(700, 340),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = C.panel,
			ZIndex = 20,
			Parent = gui,
		}, { Ui.corner(16) })
		Ui.stylePanel(panel, C.gold)
		Ui.label({
			Size = UDim2.new(1, 0, 0, 50),
			Position = UDim2.fromOffset(0, 8),
			Text = "DAILY REWARD",
			TextSize = 44,
			Font = Ui.Fonts.title,
			TextColor3 = C.gold,
			ZIndex = 21,
			Parent = panel,
		})
		Ui.label({
			Size = UDim2.new(1, 0, 0, 24),
			Position = UDim2.fromOffset(0, 56),
			Text = `{claim.streak}-day streak! Come back tomorrow for more.`,
			TextSize = 24,
			TextColor3 = C.muted,
			ZIndex = 21,
			Parent = panel,
		})
		for day, amount in Config.Gifts do
			local isToday = day == claim.slot
			local tile = Ui.new("Frame", {
				Size = UDim2.fromOffset(80, 110),
				Position = UDim2.fromOffset(20 + (day - 1) * 87, 92),
				BackgroundColor3 = if isToday then C.good elseif day < claim.slot then C.panelLight else C.panel,
				ZIndex = 21,
				Parent = panel,
			}, {
				Ui.corner(10),
				Ui.new("UIStroke", {
					Thickness = if isToday then 4 else 2,
					Color = if isToday then Color3.new(1, 1, 1) else Color3.fromRGB(15, 12, 30),
				}),
			})
			Ui.label({
				Size = UDim2.new(1, 0, 0, 30),
				Position = UDim2.fromOffset(0, 8),
				Text = if day == 7 then "DAY 7▶" else `DAY {day}`,
				TextSize = 24,
				ZIndex = 22,
				Parent = tile,
			})
			Ui.label({
				Size = UDim2.new(1, 0, 0, 40),
				Position = UDim2.fromOffset(0, 50),
				Text = if day < claim.slot then "✓" else `◆{Format.number(amount)}`,
				TextSize = if day < claim.slot then 30 else 18,
				TextColor3 = if day < claim.slot then C.good else C.gold,
				ZIndex = 22,
				Parent = tile,
			})
		end
		Ui.button({
			Name = "Claim",
			Size = UDim2.fromOffset(240, 56),
			Position = UDim2.new(0.5, -120, 1, -72),
			Text = `CLAIM ◆{Format.number(claim.reward)}`,
			BackgroundColor3 = C.good,
			ZIndex = 21,
			Parent = panel,
		}, function()
			panel:Destroy()
		end)
	end
	player:GetAttributeChangedSignal("DailyClaim"):Connect(showDaily)

	------------------------------------------------------------------ toasts
	local toast = Ui.label({
		Text = "",
		Size = UDim2.new(1, 0, 0, 34),
		Position = UDim2.new(0, 0, 1, -90),
		TextSize = 28,
		TextTransparency = 1,
		TextStrokeTransparency = 1,
		Parent = gui,
	})
	function UiController.Toast(_, text: string, color: Color3?)
		toast.Text = text
		toast.TextColor3 = color or C.text
		toast.TextTransparency = 0
		local outline = toast:FindFirstChildOfClass("UIStroke")
		outline.Transparency = 0
		TweenService:Create(toast, TweenInfo.new(2.5), { TextTransparency = 1 }):Play()
		TweenService:Create(outline, TweenInfo.new(2.5), { Transparency = 1 }):Play()
	end
end

return UiController
