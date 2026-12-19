-- SHOP: one window, four tabs of cards (popular-game style, white and rounded like the hub).
--   PACKS     : Robux packs (credits, the Starter Pack bundle) and game passes
--   SKYBOX    : the mothership's sky (Config.Galaxies), bought with credits
--   ASTEROIDS : how the rocks of your races look (Config.AsteroidStyles), bought with credits
--   TRAILS    : engine trails (Config.Trails), bought with credits
-- Opened by the SHOP button in the hub's top-right stack (and the menu's STORE / sky buttons).
-- Credit purchases go through Remotes.Request; Robux ones through MarketplaceService (in Studio, a
-- pack whose product id is still 0 is granted by the server's DevBuy test path instead).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local RockFx = require(script.Parent.Parent.RockFx)
local RockMesh = require(script.Parent.Parent.RockMesh)
local Format = require(ReplicatedStorage.Shared.Format)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(script.Parent.Parent.Ui)

local ShopController = {}

local player = Players.LocalPlayer
local P = Config.Palette
local CARD = Color3.fromRGB(238, 240, 246)
local MUTED = Color3.fromRGB(110, 112, 128)

local TABS = { "PACKS", "SKYBOX", "ASTEROIDS", "TRAILS" }

local function corner(parent: Instance, radius: number)
	Ui.new("UICorner", { CornerRadius = UDim.new(0, radius), Parent = parent })
end
local function stroke(parent: Instance, color: Color3, thickness: number, transparency: number?)
	Ui.new("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = color,
		Thickness = thickness,
		Transparency = transparency or 0,
		Parent = parent,
	})
end
local function text(parent: Instance, props, children: { Instance }?)
	local defaults = {
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextColor3 = P.charcoal,
		TextScaled = true,
	}
	for k, v in props do
		defaults[k] = v
	end
	defaults.Parent = parent
	return Ui.new("TextLabel", defaults, children)
end
local function owns(attribute: string, id: string): boolean
	return table.find(string.split(player:GetAttribute(attribute) or "", ","), id) ~= nil
end

-- Robux prices: the real one from MarketplaceService once a product / pass id is set
local robuxCache: { [number]: number } = {}
local function robuxPrice(id: number, fallback: number?, infoType: Enum.InfoType): string
	if id ~= 0 and robuxCache[id] == nil then
		robuxCache[id] = fallback or 0
		task.spawn(function()
			local ok, info = pcall(MarketplaceService.GetProductInfo, MarketplaceService, id, infoType)
			if ok and info and info.PriceInRobux then
				robuxCache[id] = info.PriceInRobux
			end
		end)
	end
	local price = if id ~= 0 then robuxCache[id] else fallback
	return if price and price > 0 then `R$ {Format.number(price)}` else "R$"
end

function ShopController:Start()
	local gui = Ui.new("ScreenGui", {
		Name = "Shop",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 30, -- above the menu and the hub (modal)
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Enabled = false,
		Parent = player:WaitForChild("PlayerGui"),
	})
	Ui.autoScale(gui)
	-- dim the game behind; a click outside the window closes it
	local backdrop = Ui.new("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.45,
		Text = "",
		AutoButtonColor = false,
		Parent = gui,
	})
	local panel = Ui.new("Frame", {
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(900, 580),
		Position = UDim2.fromScale(0.5, 0.52),
		BackgroundColor3 = P.white,
		Parent = gui,
	})
	corner(panel, 22)
	stroke(panel, P.charcoal, 3)
	local panelScale = Ui.new("UIScale", { Parent = panel })
	text(panel, {
		Size = UDim2.fromOffset(200, 48),
		Position = UDim2.fromOffset(28, 16),
		Text = "SHOP",
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	-- your credits, next to the title
	local wallet = Ui.new("Frame", {
		Size = UDim2.fromOffset(200, 40),
		Position = UDim2.fromOffset(160, 20),
		BackgroundColor3 = CARD,
		Parent = panel,
	})
	corner(wallet, 20)
	local walletText = text(wallet, {
		Size = UDim2.new(1, -24, 0.7, 0),
		Position = UDim2.new(0, 12, 0.15, 0),
		TextColor3 = P.charcoal,
	})
	local function refreshWallet()
		walletText.Text = `◆ {Format.number(player:GetAttribute("Credits") or 0)}`
	end
	player:GetAttributeChangedSignal("Credits"):Connect(refreshWallet)
	refreshWallet()
	-- one-line feedback ("Magma asteroids equipped!", "You need ◆ 8,000.")
	local message = text(panel, {
		Size = UDim2.fromOffset(360, 26),
		Position = UDim2.new(1, -440, 0, 28),
		Text = "",
		Font = Enum.Font.GothamBold,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local messageId = 0
	local function say(msg: string, good: boolean)
		messageId += 1
		local id = messageId
		message.Text = msg
		message.TextColor3 = if good then Color3.fromRGB(40, 160, 90) else P.red
		task.delay(3, function()
			if messageId == id then
				message.Text = ""
			end
		end)
	end
	Ui.button({
		Name = "Close",
		Size = UDim2.fromOffset(52, 52),
		Position = UDim2.new(1, -70, 0, 14),
		Text = "X",
		TextSize = 28,
		BackgroundColor3 = P.red,
		Parent = panel,
	}, function()
		ShopController.Close()
	end)

	-- tabs
	local tabButtons = {}
	local current = "PACKS"
	local render: (() -> ())? = nil
	for i, name in TABS do
		tabButtons[name] = Ui.button({
			Name = "Tab" .. name,
			Size = UDim2.fromOffset(196, 50),
			Position = UDim2.fromOffset(28 + (i - 1) * 212, 80),
			Text = name,
			TextSize = 22,
			BackgroundColor3 = P.charcoal,
			Parent = panel,
		}, function()
			current = name
			if render then
				render()
			end
		end)
	end

	local grid = Ui.new("ScrollingFrame", {
		Name = "Grid",
		Size = UDim2.new(1, -44, 1, -160),
		Position = UDim2.fromOffset(24, 146),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = P.charcoal,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Parent = panel,
	}, {
		Ui.new("UIGridLayout", {
			CellSize = UDim2.fromOffset(196, 262),
			CellPadding = UDim2.fromOffset(16, 16),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		Ui.new("UIPadding", {
			PaddingLeft = UDim.new(0, 6),
			PaddingTop = UDim.new(0, 6),
			PaddingBottom = UDim.new(0, 8),
		}),
	})

	-- a card: preview on top, name, one line of detail, the buy / equip button
	local animators: { (number) -> () } = {} -- per-frame preview animations (rocks turn, engines burst)
	local function card(order: number, name: string, detail: string, buttonText: string, buttonColor: Color3, onBuy)
		local frame = Ui.new("Frame", {
			Name = "Card" .. order,
			BackgroundColor3 = CARD,
			LayoutOrder = order,
			Parent = grid,
		})
		corner(frame, 18)
		stroke(frame, P.charcoal, 2, 0.75)
		local preview = Ui.new("Frame", {
			Name = "Preview",
			Size = UDim2.new(1, -16, 0, 122),
			Position = UDim2.fromOffset(8, 8),
			BackgroundColor3 = P.indigo,
			ClipsDescendants = true,
			Parent = frame,
		})
		corner(preview, 14)
		text(frame, {
			Size = UDim2.new(1, -16, 0, 26),
			Position = UDim2.fromOffset(8, 138),
			Text = name,
		})
		text(frame, {
			Size = UDim2.new(1, -16, 0, 34),
			Position = UDim2.fromOffset(8, 166),
			Text = detail,
			Font = Enum.Font.GothamMedium,
			TextColor3 = MUTED,
			TextWrapped = true,
		}, { Ui.new("UITextSizeConstraint", { MaxTextSize = 17 }) })
		local button = Ui.button({
			Name = "Buy",
			Size = UDim2.new(1, -24, 0, 46),
			Position = UDim2.new(0, 12, 1, -56),
			Text = buttonText,
			TextSize = 20,
			BackgroundColor3 = buttonColor,
			Parent = frame,
		}, function()
			onBuy(frame)
		end)
		return frame, preview, button
	end
	local function ribbon(frame: Frame, label: string)
		local tag = Ui.new("Frame", {
			Size = UDim2.fromOffset(112, 28),
			Position = UDim2.new(1, -104, 0, -10),
			BackgroundColor3 = P.red,
			ZIndex = 3,
			Parent = frame,
		})
		corner(tag, 14)
		stroke(tag, P.white, 2)
		text(tag, {
			Size = UDim2.new(1, -12, 0.7, 0),
			Position = UDim2.new(0, 6, 0.15, 0),
			Text = label,
			TextColor3 = P.white,
			ZIndex = 4,
		})
	end
	-- a rock in an asteroid style, turning in a ViewportFrame
	local function rockPreview(preview: Frame, style)
		local view = Ui.new("ViewportFrame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = P.indigo,
			Ambient = Color3.fromRGB(150, 150, 175),
			LightColor = Color3.new(1, 1, 1),
			LightDirection = Vector3.new(-1, -1, -0.6),
			Parent = preview,
		})
		local model = Instance.new("Model")
		local color = style.color or Config.Zones[1].rock:Lerp(Color3.fromRGB(205, 196, 190), 0.55)
		local material = style.material or Enum.Material.Rock
		local core: BasePart? = RockMesh.make(style.shape, 2, 2.5)
		if not core then
			core = Instance.new("Part")
			core.Anchored = true
			core.Size = Vector3.one * 4
		end
		core.Color, core.Material = color, material
		RockFx.surface(core, style)
		core.Parent = model
		model.PrimaryPart = core
		model.Parent = view
		local cam = Instance.new("Camera")
		cam.FieldOfView = 40
		cam.CFrame = CFrame.lookAt(Vector3.new(0, 2, 11), Vector3.zero)
		cam.Parent = view
		view.CurrentCamera = cam
		-- the style's living effect (lava drops, frost, glints, jelly squish)
		local fx = RockFx.preview(model, style)
		local spin = CFrame.new()
		local parts = {}
		for _, p in model:GetChildren() do
			if p:IsA("BasePart") then
				parts[p] = p.CFrame
			end
		end
		table.insert(animators, function(dt)
			if not model.Parent then
				return
			end
			if fx then
				-- (candy re-sizes the parts itself: turn them after it, from their squished place)
				fx(dt)
			end
			spin *= CFrame.Angles(0, dt * 0.8, dt * 0.3)
			if style.fx ~= "candy" then
				for p, cf in parts do
					p.CFrame = spin * cf
				end
			else
				for p in parts do
					p.CFrame = spin * p.CFrame
				end
			end
		end)
	end
	-- a pile of coins (orange discs with a white diamond), bigger for bigger packs
	local function coinPile(preview: Frame, count: number, size: number, centerX: number)
		local rows, left, width = {}, count, math.max(1, math.ceil(math.sqrt(count * 2)) - 1)
		while left > 0 do
			local n = math.min(left, width)
			table.insert(rows, n)
			left -= n
			width = math.max(1, width - 1)
		end
		for r, n in rows do
			for i = 1, n do
				local coin = Ui.new("Frame", {
					AnchorPoint = Vector2.new(0.5, 1),
					Size = UDim2.fromOffset(size, size),
					Position = UDim2.new(centerX, (i - (n + 1) / 2) * size * 0.82, 1, -8 - (r - 1) * size * 0.62),
					BackgroundColor3 = P.orange,
					ZIndex = 2 + r,
					Parent = preview,
				})
				corner(coin, size)
				stroke(coin, P.orange:Lerp(Color3.new(0, 0, 0), 0.4), 2)
				text(coin, {
					Size = UDim2.fromScale(0.6, 0.6),
					Position = UDim2.fromScale(0.2, 0.2),
					Text = "◆",
					TextColor3 = P.white,
					ZIndex = 2 + r,
				})
			end
		end
	end
	local function skyImage(preview: Frame, galaxyId: string)
		Ui.new("ImageLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = Config.galaxy(galaxyId).sky.Ft,
			ScaleType = Enum.ScaleType.Crop,
			Parent = preview,
		})
	end
	-- the hero ship from behind with its engine bursting in the trail's colours (ViewportFrames
	-- don't render particles: the burst is a stream of small neon blocks moved every frame)
	local function trailPreview(preview: Frame, colors: { Color3 })
		local view = Ui.new("ViewportFrame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = P.indigo,
			Ambient = Color3.fromRGB(160, 160, 185),
			LightColor = Color3.new(1, 1, 1),
			LightDirection = Vector3.new(-1, -1, -0.4),
			Parent = preview,
		})
		local world = Instance.new("WorldModel")
		world.Parent = view
		local FlightController = require(script.Parent.FlightController)
		local ok, ship = pcall(function()
			return FlightController.buildShip(Config.Ships[1], world)
		end)
		local nozzle = Vector3.new(0, 0, 3.6)
		if ok and ship then
			FlightController.placeShip(ship, CFrame.new())
			for _, d in ship:GetDescendants() do
				if d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam") then
					d.Enabled = false
				end
			end
		end
		local cam = Instance.new("Camera")
		cam.FieldOfView = 50
		cam.CFrame = CFrame.lookAt(Vector3.new(8.5, 3.2, 9), Vector3.new(0, 0, 4.5))
		cam.Parent = view
		view.CurrentCamera = cam
		local function colorAt(t: number): Color3
			local n = #colors
			if n == 1 then
				return colors[1]
			end
			local f = t * (n - 1)
			local i = math.clamp(math.floor(f) + 1, 1, n - 1)
			return colors[i]:Lerp(colors[i + 1], f - (i - 1))
		end
		local puffs = {}
		local rng = Random.new()
		for i = 1, 18 do
			local p = Instance.new("Part")
			p.Anchored = true
			p.Material = Enum.Material.Neon
			p.Size = Vector3.one
			p.Parent = world
			puffs[i] = { part = p, age = i / 18 * 0.8, off = rng:NextUnitVector() * 0.35 }
		end
		table.insert(animators, function(dt)
			for _, puff in puffs do
				puff.age += dt
				if puff.age > 0.8 then
					puff.age -= 0.8
					puff.off = rng:NextUnitVector() * 0.35
				end
				local k = puff.age / 0.8
				local spread = puff.off * (1 + k * 3)
				puff.part.Size = Vector3.one * (1.1 * (1 - k) + 0.12)
				puff.part.CFrame = CFrame.new(nozzle + Vector3.new(spread.X, spread.Y, k * 9))
					* CFrame.Angles(k * 4, k * 3, 0)
				puff.part.Color = colorAt(k)
				puff.part.Transparency = k * 0.7
			end
		end)
	end

	local function buyCredits(action: string, id: string)
		local ok, msg = Remotes.Request:InvokeServer(action, id)
		say(tostring(msg), ok == true)
		if render then
			render()
		end
	end
	-- Robux: prompt the purchase; when it goes through, coins fly from the card into the pill
	local function buyRobux(product, frame: Frame)
		if player:GetAttribute("SaveError") and not RunService:IsStudio() then
			say("Purchases are paused: your progress can't be saved right now.", false)
			return
		end
		local hub = require(script.Parent.HubController)
		hub.rewardFrom = frame.AbsolutePosition + frame.AbsoluteSize / 2
		if product.id ~= 0 then
			MarketplaceService:PromptProductPurchase(player, product.id)
		elseif RunService:IsStudio() then
			-- (no product id yet: Studio grants it through the server's test path)
			hub.claimUntil = os.clock() + 5
			local ok, msg = Remotes.Request:InvokeServer("DevBuy", product.key)
			say(`[Studio test] {msg}`, ok == true)
			if render then
				render()
			end
		else
			hub.rewardFrom = nil
			say("Coming soon!", false)
		end
	end
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, _, purchased)
		if userId == player.UserId and purchased then
			require(script.Parent.HubController).claimUntil = os.clock() + 8
			say("Thank you! Your pack is on its way.", true)
		end
	end)

	render = function()
		for name, button in tabButtons do
			local on = name == current
			button.BackgroundColor3 = if on then P.red else Ui.role(P.charcoal)
			local border = button:FindFirstChildOfClass("UIStroke")
			if border then
				border.Color = if on then P.red:Lerp(Color3.new(0, 0, 0), 0.45) else P.white
				border.Transparency = if on then 0 else 0.75
			end
		end
		table.clear(animators)
		for _, child in grid:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		if current == "PACKS" then
			for i, product in Config.Monetization.products do
				local owned = product.once == true and owns("OwnedPacks", product.key)
				local frame, preview = card(
					if owned then 10 else i, -- (a bought one-time pack moves behind the others)
					product.name,
					product.desc or "Spend them on ships, skies and styles",
					if owned then "OWNED" else robuxPrice(product.id, product.robux, Enum.InfoType.Product),
					if owned then P.white else P.red,
					function(f)
						if not owned then
							buyRobux(product, f)
						end
					end
				)
				preview.BackgroundColor3 = if product.best then P.red else P.orange
				if product.galaxy then
					skyImage(preview, product.galaxy) -- a bundle: its sky behind
				else
					Ui.new("UIGradient", {
						Rotation = 90,
						Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 185)),
						Parent = preview,
					})
				end
				-- what you get: the coins (a bigger pile for a bigger pack), and the bundle's rock
				local credits = product.credits or 0
				local coins = if credits >= 300000
					then 15
					elseif credits >= 100000 then 10
					elseif credits >= 25000 then 6
					else 3
				if product.rockStyle then
					local rockHolder = Ui.new("Frame", {
						Size = UDim2.fromScale(0.5, 0.86),
						Position = UDim2.fromScale(0.02, 0.04),
						BackgroundTransparency = 1,
						ZIndex = 2,
						Parent = preview,
					})
					rockPreview(rockHolder, Config.asteroidStyle(product.rockStyle))
					local view = rockHolder:FindFirstChildOfClass("ViewportFrame")
					if view then
						view.BackgroundTransparency = 1
					end
					coinPile(preview, 6, 26, 0.74)
				else
					coinPile(preview, coins, 30, 0.5)
				end
				local amount = text(preview, {
					Size = UDim2.new(1, -16, 0, 26),
					Position = UDim2.fromOffset(8, 6),
					Text = Format.number(credits),
					TextColor3 = P.white,
					TextXAlignment = Enum.TextXAlignment.Left,
					ZIndex = 20,
				})
				Ui.new("UIStroke", { Thickness = 2, Color = Color3.new(0, 0, 0), Transparency = 0.4, Parent = amount })
				if product.best and not owned then
					ribbon(frame, "BEST VALUE")
				end
			end
			for i, pass in Config.Monetization.passes do
				local owned = player:GetAttribute("Pass_" .. pass.key) == true
				local _, preview = card(
					20 + i,
					pass.name,
					pass.desc,
					if owned then "OWNED" else robuxPrice(pass.id, pass.robux, Enum.InfoType.GamePass),
					if owned then P.white else P.charcoal,
					function()
						if owned then
							return
						elseif pass.id ~= 0 then
							MarketplaceService:PromptGamePassPurchase(player, pass.id)
						else
							say("Coming soon!", false)
						end
					end
				)
				preview.BackgroundColor3 = P.cyan
				-- what the pass gives, as a picture
				if pass.key == "DoubleCredits" then
					coinPile(preview, 6, 30, 0.38)
					local x2 = text(preview, {
						Size = UDim2.fromScale(0.42, 0.6),
						Position = UDim2.fromScale(0.56, 0.2),
						Text = "x2",
						TextColor3 = P.white,
						ZIndex = 20,
					})
					Ui.new("UIStroke", { Thickness = 3, Color = P.charcoal, Parent = x2 })
				elseif pass.key == "VIP" then
					local badge = Ui.new("Frame", {
						AnchorPoint = Vector2.new(0.5, 0.5),
						Size = UDim2.fromOffset(74, 74),
						Position = UDim2.fromScale(0.5, 0.5),
						Rotation = 45,
						BackgroundColor3 = P.orange,
						Parent = preview,
					})
					corner(badge, 16)
					stroke(badge, P.white, 4)
					text(preview, {
						AnchorPoint = Vector2.new(0.5, 0.5),
						Size = UDim2.fromOffset(70, 34),
						Position = UDim2.fromScale(0.5, 0.5),
						Text = "VIP",
						TextColor3 = P.white,
						ZIndex = 3,
					})
				elseif pass.key == "GalaxyTrail" then
					trailPreview(preview, Config.trail("Galaxy").colors or { P.white })
				elseif pass.key == "PlanetsGalaxy" then
					skyImage(preview, "Planets")
				end
				local tag = text(preview, {
					Size = UDim2.fromOffset(70, 20),
					Position = UDim2.fromOffset(8, 6),
					Text = "PASS",
					TextColor3 = P.white,
					TextXAlignment = Enum.TextXAlignment.Left,
					ZIndex = 20,
				})
				Ui.new("UIStroke", { Thickness = 2, Color = Color3.new(0, 0, 0), Transparency = 0.4, Parent = tag })
			end
		elseif current == "SKYBOX" then
			local selected = player:GetAttribute("Galaxy")
			for i, def in Config.Galaxies do
				local owned = owns("OwnedGalaxies", def.id)
					or (def.pass ~= nil and player:GetAttribute("Pass_" .. def.pass) == true)
				local label = if def.id == selected
					then "EQUIPPED"
					elseif owned then "EQUIP"
					elseif def.price then `◆ {Format.number(def.price)}`
					else "PASS"
				-- say which circuit races under this sky
				local where = "The mothership's sky"
				for _, c in Config.Circuits do
					if c.galaxy == def.id then
						where = `The sky of {c.name}`
					end
				end
				local _, preview = card(
					i,
					def.name,
					where,
					label,
					if def.id == selected then P.white elseif owned then P.charcoal else P.orange,
					function()
						if def.id ~= selected then
							buyCredits("Galaxy", def.id)
						end
					end
				)
				Ui.new("ImageLabel", {
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					Image = def.sky.Ft,
					ScaleType = Enum.ScaleType.Crop,
					Parent = preview,
				})
			end
		elseif current == "ASTEROIDS" then
			local selected = player:GetAttribute("RockStyle") or "Classic"
			for i, style in Config.AsteroidStyles do
				local owned = style.price == 0 or owns("OwnedRockStyles", style.id)
				local label = if style.id == selected
					then "EQUIPPED"
					elseif owned then "EQUIP"
					else `◆ {Format.number(style.price)}`
				local _, preview = card(
					i,
					style.name,
					style.desc or "",
					label,
					if style.id == selected then P.white elseif owned then P.charcoal else P.orange,
					function()
						if style.id ~= selected then
							buyCredits("RockStyle", style.id)
						end
					end
				)
				rockPreview(preview, style)
			end
		else -- TRAILS
			local selected = player:GetAttribute("Trail") or "Default"
			for i, def in Config.Trails do
				local owned = owns("OwnedTrails", def.id) or def.price == 0 and not def.pass
				local viaPass = def.pass ~= nil and player:GetAttribute("Pass_" .. def.pass) == true
				local label = if def.id == selected
					then "EQUIPPED"
					elseif owned or viaPass then "EQUIP"
					elseif def.pass then "PASS"
					else `◆ {Format.number(def.price)}`
				local _, preview = card(
					i,
					def.name,
					"Engine trail",
					label,
					if def.id == selected then P.white elseif owned or viaPass then P.charcoal else P.orange,
					function()
						if def.id ~= selected then
							buyCredits("Trail", def.id)
						end
					end
				)
				-- the ship's engine bursting in the trail's colours
				trailPreview(preview, def.colors or { P.white, P.cyan })
			end
		end
	end

	-- the previews move while the shop is open (rocks turn, engines burst)
	RunService.RenderStepped:Connect(function(dt)
		if gui.Enabled then
			for _, animate in animators do
				animate(dt)
			end
		end
	end)
	-- owned / equipped items can change from the server (purchases, packs)
	local watched = { "OwnedGalaxies", "Galaxy", "OwnedRockStyles", "RockStyle", "OwnedTrails", "Trail", "OwnedPacks" }
	for _, pass in Config.Monetization.passes do
		table.insert(watched, "Pass_" .. pass.key)
	end
	for _, attribute in watched do
		player:GetAttributeChangedSignal(attribute):Connect(function()
			if gui.Enabled and render then
				render()
			end
		end)
	end

	function ShopController.Open(tab: string?)
		if workspace:FindFirstChild("Run") or player:GetAttribute("InRace") then
			return -- not during a race
		end
		current = if tab and table.find(TABS, tab) then tab else current
		gui.Enabled = true
		if render then
			render()
		end
		panelScale.Scale = 0.85
		TweenService:Create(panelScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = 1,
		}):Play()
	end
	function ShopController.Close()
		gui.Enabled = false
		table.clear(animators)
	end
	backdrop.Activated:Connect(ShopController.Close)
	-- a race starting closes it
	RunService.Heartbeat:Connect(function()
		if gui.Enabled and (workspace:FindFirstChild("Run") or player:GetAttribute("InRace")) then
			ShopController.Close()
		end
	end)
end

return ShopController
