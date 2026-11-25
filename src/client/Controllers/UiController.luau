-- Menus and HUD: main menu (PLAY / HANGAR), hangar with ship cards, in-run HUD with popups,
-- and the results screen after a crash.

local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(script.Parent.Parent.Ui)
local FlightController = require(script.Parent.FlightController)
local HangarController = require(script.Parent.HangarController)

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

	------------------------------------------------------------------ menu
	-- The menu only shows while you stand on the glowing square (the spawn): walk off it to look
	-- around the mothership. MenuGate hides it without touching the menu's own open/close logic.
	local menuGate =
		Ui.new("Frame", { Name = "MenuGate", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = gui })
	local menu =
		Ui.new("Frame", { Name = "Menu", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = menuGate })
	local squareHint = Ui.label({
		Name = "SquareHint",
		Size = UDim2.new(1, 0, 0, 40),
		Position = UDim2.new(0, 0, 1, -60),
		Text = "🟦 Step on the glowing square for the menu",
		TextSize = 28,
		TextColor3 = C.text,
		TextStrokeTransparency = 0.3,
		Visible = false,
		Parent = gui,
	})
	RunService.Heartbeat:Connect(function()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local onSquare = true
		if root then
			local d = root.Position - Config.Hangar.spawn
			onSquare = math.abs(d.X) < 6 and math.abs(d.Z) < 6 and math.abs(d.Y) < 8
		end
		menuGate.Visible = onSquare
		squareHint.Visible = not onSquare and menu.Visible
	end)
	Ui.label({
		Size = UDim2.new(1, 0, 0, 90),
		Position = UDim2.fromScale(0, 0.12),
		Text = Config.GameName,
		TextSize = 80,
		Font = Ui.Fonts.title,
		TextColor3 = C.gold,
		TextStrokeTransparency = 0.3,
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
		Text = "▶ PLAY",
		TextSize = 42,
		BackgroundColor3 = C.good,
		Parent = menu,
	}, function()
		UiController.Play()
	end)
	Ui.button({
		Name = "HangarButton",
		Size = UDim2.fromOffset(320, 66),
		Position = UDim2.new(0.5, -160, 0.55, 98),
		Text = "🚀 HANGAR",
		BackgroundColor3 = C.panelLight,
		Parent = menu,
	}, function()
		UiController.OpenHangar()
	end)
	Ui.button({
		Name = "UpgradesButton",
		Size = UDim2.fromOffset(320, 66),
		Position = UDim2.new(0.5, -160, 0.55, 176),
		Text = "⬆ UPGRADES",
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
		Text = "📋 DAILY MISSIONS",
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
					then `✅ {m.text}`
					else `▫️ {m.text}\n     {Format.number(m.progress)}/{Format.number(m.target)} · {Format.credits(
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
			Position = UDim2.new(1, -136, 0, 16),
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
			Position = UDim2.new(1, -136, 0, 290),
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
		Text = "Steer with the MOUSE (or WASD). Hold CLICK / SPACE to BOOST. Q / E to roll. Skim rocks for combos, grab crystals and power-ups.",
		TextSize = 22,
		TextColor3 = C.muted,
		Parent = menu,
	})
	-- Mode selector (Zen / Classic / Hardcore): changes speed, density and credits
	local selectedMode = "Classic"
	local modeButtons = {}
	local refreshStats
	for i, mode in Config.Modes do
		modeButtons[mode.id] = Ui.button({
			Name = "Mode" .. mode.id,
			Size = UDim2.fromOffset(200, 58),
			Position = UDim2.new(0.5, -310 + (i - 1) * 210, 0.42, 0),
			Text = `{mode.icon} {mode.name}`,
			TextSize = 26,
			Parent = menu,
		}, function()
			selectedMode = mode.id
			refreshStats()
		end)
	end
	local modeHint = Ui.label({
		Size = UDim2.new(1, 0, 0, 22),
		Position = UDim2.new(0, 0, 0.42, 52),
		TextSize = 22,
		TextColor3 = C.muted,
		Parent = menu,
	})
	local levelBadge = Ui.label({
		Name = "Level",
		Size = UDim2.fromOffset(220, 34),
		Position = UDim2.fromOffset(20, 16),
		Text = "",
		TextSize = 36,
		Font = Ui.Fonts.title,
		TextColor3 = C.gold,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = menu,
	})
	local xpBar = Ui.new("Frame", {
		Size = UDim2.fromOffset(220, 14),
		Position = UDim2.fromOffset(20, 54),
		BackgroundColor3 = C.panel,
		Parent = menu,
	}, { Ui.corner(7), Ui.new("UIStroke", { Thickness = 2, Color = Color3.fromRGB(15, 12, 30) }) })
	local xpFill = Ui.new("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = C.gold,
		Parent = xpBar,
	}, { Ui.corner(7) })
	local xpText = Ui.label({
		Size = UDim2.fromOffset(220, 18),
		Position = UDim2.fromOffset(20, 72),
		Text = "",
		TextSize = 20,
		TextColor3 = C.muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = menu,
	})
	local function refreshLevel()
		local xp, nextXp = player:GetAttribute("XP") or 0, player:GetAttribute("XPNext") or 100
		levelBadge.Text = `⭐ LEVEL {player:GetAttribute("Level") or 1}`
		xpFill.Size = UDim2.fromScale(math.clamp(xp / nextXp, 0, 1), 1)
		xpText.Text = `{Format.number(xp)} / {Format.number(nextXp)} XP`
	end
	for _, attribute in { "Level", "XP", "XPNext" } do
		player:GetAttributeChangedSignal(attribute):Connect(refreshLevel)
	end
	refreshLevel()

	function refreshStats()
		local mode = Config.mode(selectedMode)
		for id, button in modeButtons do
			local m = Config.mode(id)
			button.BackgroundColor3 = if id == selectedMode then m.color else C.panelLight
			button.TextColor3 = Color3.new(1, 1, 1)
		end
		modeHint.Text = `Speed x{mode.speed} · Asteroids x{mode.rocks} · Credits x{mode.credits}`
		stats.Text = `{Format.credits(player:GetAttribute("Credits") or 0)}     🏆 {mode.name} best {Format.number(
			player:GetAttribute("Best_" .. mode.id) or 0
		)} m     🚀 {player:GetAttribute("Ship") or "Scout"}`
	end
	for _, attribute in { "Credits", "Best_Zen", "Best_Classic", "Best_Hardcore", "Ship" } do
		player:GetAttributeChangedSignal(attribute):Connect(refreshStats)
	end
	refreshStats()
	UiController.Mode = function()
		return selectedMode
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
		Text = "🚀 HANGAR",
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
		Text = "⬆ UPGRADES",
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
			Text = "🎨 ENGINE TRAILS",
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
				Size = UDim2.fromOffset(110, 104),
				LayoutOrder = order,
				BackgroundColor3 = colors[1],
				TextSize = 21,
				TextWrapped = true,
				Text = if equipped
					then `{def.name}\n✓`
					elseif has then def.name
					elseif def.pass then `{def.name}\n🛒 PASS`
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
	-- Wallet (top-right during a run): crystals fly into it
	local wallet = Ui.label({
		Name = "Wallet",
		Size = UDim2.fromOffset(220, 50),
		Position = UDim2.new(1, -240, 0, 20),
		Text = "◆ 0",
		TextSize = 40,
		Font = Ui.Fonts.title,
		TextColor3 = C.gold,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = hud,
	})
	local walletScale = Instance.new("UIScale")
	walletScale.Parent = wallet
	local coinSound = Instance.new("Sound")
	coinSound.SoundId = Config.Sounds.coinBag
	coinSound.Volume = 0.5
	coinSound.Parent = gui
	local walletCredits = 0
	FlightController.Pickup.Event:Connect(function(from: Vector2, credits: number)
		local inset = game:GetService("GuiService"):GetGuiInset()
		local scale = gui:FindFirstChildOfClass("UIScale")
		local k = if scale then scale.Scale else 1
		local gem = Ui.label({
			Size = UDim2.fromOffset(40, 40),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(from.X / k, (from.Y + inset.Y) / k),
			Text = "💎",
			TextSize = 34,
			Parent = hud,
		})
		local target = wallet.AbsolutePosition + wallet.AbsoluteSize / 2
		local tween = TweenService:Create(
			gem,
			TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Position = UDim2.fromOffset((target.X + 60) / k, (target.Y + inset.Y) / k), TextSize = 20 }
		)
		tween.Completed:Connect(function()
			gem:Destroy()
			walletCredits += credits
			wallet.Text = `◆ {Format.number(walletCredits)}`
			coinSound:Play()
			walletScale.Scale = 1.3
			TweenService:Create(walletScale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end)
		tween:Play()
	end)
	UiController.ResetWallet = function()
		walletCredits = 0
		wallet.Text = "◆ 0"
	end

	local infoLabel = Ui.label({
		Size = UDim2.new(1, 0, 0, 26),
		Position = UDim2.fromOffset(0, 80),
		TextSize = 26,
		TextColor3 = C.muted,
		TextStrokeTransparency = 0.4,
		Parent = hud,
	})
	local popup = Ui.label({
		Text = "",
		Size = UDim2.new(1, 0, 0, 50),
		Position = UDim2.fromScale(0, 0.3),
		TextSize = 48,
		Font = Ui.Fonts.title,
		TextTransparency = 1,
		TextStrokeTransparency = 1,
		Parent = hud,
	})
	FlightController.Changed.Event:Connect(function(state)
		distanceLabel.Text = if state.toBest
			then `{Format.number(state.distance)} m   ·   🏁 {Format.number(state.toBest)} to best`
			else `{Format.number(state.distance)} m`
		local extra = (if state.boosting then "   🔥 BOOST" else "")
			.. (if state.powerups ~= "" then "   " .. state.powerups else "")
		infoLabel.Text =
			`{math.floor(state.speed)} km/s   ·   ◆ {state.credits}   ·   💎 {state.crystals}   ·   🛡 {state.shields}   ·   {state.zone}{extra}`
	end)
	local popupTween
	FlightController.Popup.Event:Connect(function(text, color)
		popup.Text = text
		popup.TextColor3 = color
		popup.TextTransparency = 0
		local outline = popup:FindFirstChildOfClass("UIStroke")
		outline.Transparency = 0
		if popupTween then
			popupTween:Cancel()
		end
		-- fade the text and its outline together
		popupTween = TweenService:Create(popup, TweenInfo.new(0.9), { TextTransparency = 1 })
		popupTween:Play()
		TweenService:Create(outline, TweenInfo.new(0.9), { Transparency = 1 }):Play()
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
	FlightController.Crashing.Event:Connect(function(on)
		skipHint.Visible = on
	end)

	------------------------------------------------------------------ results
	local results = Ui.new("Frame", {
		Name = "Results",
		Size = UDim2.fromOffset(600, 440),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = C.panel,
		Visible = false,
		Parent = gui,
	}, { Ui.corner(14) })
	Ui.label({
		Size = UDim2.new(1, 0, 0, 50),
		Position = UDim2.fromOffset(0, 10),
		Text = "💥 CRASHED",
		TextSize = 42,
		TextColor3 = C.danger,
		Parent = results,
	})
	local resultText = Ui.label({
		Size = UDim2.new(1, -40, 0, 270),
		Position = UDim2.fromOffset(20, 64),
		TextSize = 26,
		Font = Ui.Fonts.body,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = results,
	})
	Ui.button({
		Name = "Again",
		Size = UDim2.fromOffset(260, 68),
		Position = UDim2.new(0, 24, 1, -90),
		Text = "▶ AGAIN",
		BackgroundColor3 = C.good,
		Parent = results,
	}, function()
		results.Visible = false
		UiController.Play()
	end)
	Ui.button({
		Size = UDim2.fromOffset(260, 68),
		Position = UDim2.new(1, -284, 1, -90),
		Text = "MENU",
		BackgroundColor3 = C.panelLight,
		Parent = results,
	}, function()
		results.Visible = false
		menu.Visible = true
	end)

	FlightController.Ended.Event:Connect(function(run)
		hud.Visible = false
		UiController.Music(false)
		local ok, result = Remotes.Request:InvokeServer("EndRun", run)
		if ok then
			resultText.Text =
				`{result.mode}{if result.newBest then "  ·  🏆 NEW BEST!" else ""}\nDistance  {Format.number(
					result.distance
				)} m\nBest  {Format.number(result.best)} m\nBest combo  x{run.bestCombo}\nCrystals  {run.crystals}\n\nEarned  {Format.credits(
					result.earned
				)}   ·   +{result.xp} XP`
			for _, name in result.achievements or {} do
				resultText.Text ..= `\n🏆 {name}`
			end
			if #result.levelsGained > 0 then
				resultText.Text ..= `\n⭐ LEVEL UP! Level {result.level}`
				UiController:Toast(`⭐ LEVEL {result.level}!`, C.gold)
			end
		else
			resultText.Text = tostring(result)
		end
		results.Visible = true
	end)

	-- squad (launch pad): { mode, seed, galaxy } given by the server, which already started the run
	function UiController.Play(squad: { mode: string, seed: number, galaxy: string }?)
		if FlightController:IsRunning() or HangarController:IsBusy() then
			return
		end
		local modeId = if squad then squad.mode else UiController.Mode()
		local ok, shipId
		if squad then
			ok, shipId = true, player:GetAttribute("Ship") or "Scout"
		else
			ok, shipId = Remotes.Request:InvokeServer("StartRun", modeId)
		end
		if not ok then
			UiController:Toast(tostring(shipId), C.danger)
			return
		end
		menu.Visible = false
		hangar.Visible = false
		UiController.Music(true)
		HangarController:Launch(shipId) -- leaves the mothership through the bay door
		hud.Visible = true
		UiController.ResetWallet()
		FlightController:Run(shipId, modeId, squad and { seed = squad.seed, galaxy = squad.galaxy })
	end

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

	------------------------------------------------------------------ Robux store
	local store = Ui.new("Frame", {
		Name = "Store",
		Size = UDim2.fromOffset(820, 620),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = C.panel,
		Visible = false,
		ZIndex = 10,
		Parent = gui,
	}, { Ui.corner(16) })
	Ui.stylePanel(store, C.good)
	Ui.label({
		Size = UDim2.new(1, 0, 0, 56),
		Position = UDim2.fromOffset(0, 8),
		Text = "🛒 STORE",
		TextSize = 44,
		Font = Ui.Fonts.title,
		TextColor3 = C.good,
		ZIndex = 11,
		Parent = store,
	})
	Ui.button({
		Size = UDim2.fromOffset(50, 50),
		Position = UDim2.new(1, -62, 0, 12),
		Text = "X",
		BackgroundColor3 = C.danger,
		ZIndex = 11,
		Parent = store,
	}, function()
		store.Visible = false
		menu.Visible = true
	end)
	local storeList = Ui.new("Frame", {
		Size = UDim2.new(1, -40, 1, -80),
		Position = UDim2.fromOffset(20, 70),
		BackgroundTransparency = 1,
		ZIndex = 11,
		Parent = store,
	}, { Ui.new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }) })
	local function storeRow(order: number, title: string, desc: string, buttonText: string, color: Color3, onClick)
		local row = Ui.new("Frame", {
			Size = UDim2.new(1, 0, 0, 76),
			BackgroundColor3 = C.panelLight,
			LayoutOrder = order,
			ZIndex = 11,
			Parent = storeList,
		}, { Ui.corner(12) })
		Ui.label({
			Size = UDim2.new(0.62, 0, 0, 34),
			Position = UDim2.fromOffset(16, 6),
			Text = title,
			TextSize = 26,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 12,
			Parent = row,
		})
		Ui.label({
			Size = UDim2.new(0.62, 0, 0, 26),
			Position = UDim2.fromOffset(16, 42),
			Text = desc,
			TextSize = 18,
			TextColor3 = C.muted,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 12,
			Parent = row,
		})
		Ui.button({
			Size = UDim2.new(0.32, 0, 0, 58),
			Position = UDim2.new(0.66, 0, 0, 9),
			Text = buttonText,
			TextSize = 24,
			BackgroundColor3 = color,
			ZIndex = 12,
			Parent = row,
		}, onClick)
	end
	local function renderStore()
		for _, child in storeList:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		for i, pass in Config.Monetization.passes do
			local owned = player:GetAttribute("Pass_" .. pass.key) == true
			local live = pass.id ~= 0
			storeRow(
				i,
				`⭐ {pass.name}`,
				pass.desc,
				if owned then "OWNED" elseif live then "R$ BUY" else "Coming soon",
				if owned then C.panel elseif live then C.good else C.panel,
				function()
					if live and not owned then
						MarketplaceService:PromptGamePassPurchase(player, pass.id)
					end
				end
			)
		end
		for i, product in Config.Monetization.products do
			local live = product.id ~= 0
			storeRow(
				10 + i,
				`◆ {product.name}`,
				"Spend them on ships, upgrades and trails",
				if live then "R$ BUY" else "Coming soon",
				if live then C.gold else C.panel,
				function()
					if live then
						MarketplaceService:PromptProductPurchase(player, product.id)
					end
				end
			)
		end
	end
	Ui.button({
		Name = "StoreButton",
		Size = UDim2.fromOffset(200, 60),
		Position = UDim2.new(1, -216, 0, 70),
		Text = "🛒 STORE",
		TextSize = 26,
		BackgroundColor3 = C.good,
		Parent = menu,
	}, function()
		menu.Visible = false
		store.Visible = true
		renderStore()
	end)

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
		Text = "🏆 ACHIEVEMENTS",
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
				Text = (if a.done then "✅ " else "🏆 ") .. a.name,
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
		Text = "🏆 TROPHIES",
		TextSize = 24,
		BackgroundColor3 = C.gold,
		Parent = menu,
	}, function()
		menu.Visible = false
		trophies.Visible = true
		renderTrophies()
	end)

	------------------------------------------------------------------ galaxies
	local galaxies = Ui.new("Frame", {
		Name = "Galaxies",
		Size = UDim2.fromOffset(1000, 560),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = C.panel,
		Visible = false,
		ZIndex = 10,
		Parent = gui,
	}, { Ui.corner(16) })
	Ui.stylePanel(galaxies, Color3.fromRGB(170, 110, 255))
	Ui.label({
		Size = UDim2.new(1, 0, 0, 56),
		Position = UDim2.fromOffset(0, 8),
		Text = "🌌 GALAXIES",
		TextSize = 44,
		Font = Ui.Fonts.title,
		TextColor3 = Color3.fromRGB(200, 160, 255),
		ZIndex = 11,
		Parent = galaxies,
	})
	Ui.button({
		Size = UDim2.fromOffset(50, 50),
		Position = UDim2.new(1, -62, 0, 12),
		Text = "X",
		BackgroundColor3 = C.danger,
		ZIndex = 11,
		Parent = galaxies,
	}, function()
		galaxies.Visible = false
		menu.Visible = true
	end)
	local galaxyRow = Ui.new("Frame", {
		Size = UDim2.new(1, -40, 1, -90),
		Position = UDim2.fromOffset(20, 76),
		BackgroundTransparency = 1,
		ZIndex = 11,
		Parent = galaxies,
	}, {
		Ui.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 12),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	local function renderGalaxies()
		for _, child in galaxyRow:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		local owned = string.split(player:GetAttribute("OwnedGalaxies") or "MilkyWay", ",")
		local current = player:GetAttribute("Galaxy") or "MilkyWay"
		for order, def in Config.Galaxies do
			local has = table.find(owned, def.id) ~= nil
				or (def.pass ~= nil and player:GetAttribute("Pass_" .. def.pass) == true)
			local selected = current == def.id
			local card = Ui.new("Frame", {
				Name = "Card" .. def.id,
				Size = UDim2.fromOffset(180, 450),
				BackgroundColor3 = C.panelLight,
				LayoutOrder = order,
				ZIndex = 11,
				Parent = galaxyRow,
			}, { Ui.corner(12) })
			Ui.new("ImageLabel", {
				Size = UDim2.new(1, -16, 0, 230),
				Position = UDim2.fromOffset(8, 8),
				Image = def.sky.Ft,
				ScaleType = Enum.ScaleType.Crop,
				BackgroundColor3 = Color3.new(0, 0, 0),
				ZIndex = 12,
				Parent = card,
			}, { Ui.corner(10) })
			Ui.label({
				Size = UDim2.new(1, -10, 0, 60),
				Position = UDim2.fromOffset(5, 246),
				Text = def.name,
				TextSize = 26,
				TextWrapped = true,
				ZIndex = 12,
				Parent = card,
			})
			Ui.label({
				Size = UDim2.new(1, -10, 0, 50),
				Position = UDim2.fromOffset(5, 306),
				Text = if def.pass then "◆ or 🛒 game pass" else "",
				TextSize = 18,
				TextColor3 = C.muted,
				ZIndex = 12,
				Parent = card,
			})
			Ui.button({
				Name = "Galaxy" .. def.id,
				Size = UDim2.new(1, -16, 0, 64),
				Position = UDim2.new(0, 8, 1, -72),
				BackgroundColor3 = if selected then C.good elseif has then C.accent else C.gold,
				Text = if selected then "SELECTED" elseif has then "SELECT" else Format.credits(def.price),
				TextSize = 24,
				ZIndex = 12,
				Parent = card,
			}, function()
				if selected then
					return
				end
				local ok, message = Remotes.Request:InvokeServer("Galaxy", def.id)
				UiController:Toast(message, if ok then C.good else C.danger)
				task.wait(0.2)
				renderGalaxies()
			end)
		end
	end
	local galaxyButton = Ui.button({
		Name = "GalaxyButton",
		Size = UDim2.fromOffset(200, 60),
		Position = UDim2.new(1, -216, 0, 210),
		Text = "🌌 GALAXY",
		TextSize = 24,
		BackgroundColor3 = Color3.fromRGB(140, 80, 230),
		Parent = menu,
	}, function()
		menu.Visible = false
		galaxies.Visible = true
		renderGalaxies()
	end)
	local function refreshGalaxyButton()
		galaxyButton.Text = "🌌 " .. Config.galaxy(player:GetAttribute("Galaxy")).name:upper()
	end
	player:GetAttributeChangedSignal("Galaxy"):Connect(refreshGalaxyButton)
	refreshGalaxyButton()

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
	menuMusic:Play()
	UiController.Music = function(running: boolean)
		if running and UiController.Mode() == "Zen" then
			-- Zen keeps the calm menu track, a bit softer
			menuMusic.Volume = 0.25
		elseif running then
			menuMusic:Pause()
			runMusic.TimePosition = 0
			runMusic:Play()
		else
			runMusic:Stop()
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
			Text = "🎁 DAILY REWARD",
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
		for day, amount in Config.DailyRewards do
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
				Text = if day == 7 then "DAY 7⭐" else `DAY {day}`,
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
