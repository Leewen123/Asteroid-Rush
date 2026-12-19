-- The hub's always-on HUD (simulator-style, reference ui-free-gifts.png) while you're in the
-- mothership: white currency / trophy pills at the top, and a FREE GIFTS button with a badge that
-- counts the gifts ready to claim. The gifts panel: a white popup with a grid of chunky cards
-- (cyan = ready, grey = claimed, white = counting down), validated by the server (GiftService).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(script.Parent.Parent.Ui)

local HubController = {}

local player = Players.LocalPlayer
local P = Config.Palette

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

local function text(parent: Instance, props)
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
	return Ui.new("TextLabel", defaults)
end

-- a white rounded pill: round coloured icon, amount, optional "+" button
local function pill(parent: Instance, row: number, icon: string, iconColor: Color3, onPlus: (() -> ())?)
	local frame = Ui.new("Frame", {
		Size = UDim2.fromOffset(190, 40),
		Position = UDim2.new(1, -206, 0, 10 + row * 52), -- stacked in the top-right corner
		BackgroundColor3 = P.white,
		Parent = parent,
	})
	corner(frame, 20)
	stroke(frame, P.charcoal, 2, 0.2)
	local badge = Ui.new("Frame", {
		Size = UDim2.fromOffset(44, 44),
		Position = UDim2.fromOffset(-10, -2),
		BackgroundColor3 = iconColor,
		Parent = frame,
	})
	corner(badge, 22)
	stroke(badge, P.charcoal, 2, 0.2)
	text(
		badge,
		{ Size = UDim2.fromScale(0.7, 0.7), Position = UDim2.fromScale(0.15, 0.15), Text = icon, TextColor3 = P.white }
	)
	local amount = text(frame, {
		Size = UDim2.new(1, -86, 0.7, 0),
		Position = UDim2.new(0, 42, 0.15, 0),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	if onPlus then
		local plus = Ui.new("TextButton", {
			Size = UDim2.fromOffset(30, 30),
			Position = UDim2.new(1, -36, 0, 5),
			BackgroundColor3 = P.orange,
			Text = "+",
			Font = Enum.Font.GothamBlack,
			TextScaled = true,
			TextColor3 = P.white,
			AutoButtonColor = true,
			Parent = frame,
		})
		corner(plus, 8)
		plus.Activated:Connect(onPlus)
	end
	return frame, amount
end

-- A readable time left ("45s", "1m 42s", "1h 05m", "2d 3h") instead of a clock-like "1:42"
function HubController.duration(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local d, h, m = s // 86400, (s % 86400) // 3600, (s % 3600) // 60
	if d > 0 then
		return string.format("%dd %dh", d, h)
	elseif h > 0 then
		return string.format("%dh %02dm", h, m)
	elseif m > 0 then
		return string.format("%dm %02ds", m, s % 60)
	end
	return string.format("%ds", s)
end

function HubController:Start()
	local gui = Ui.new("ScreenGui", {
		Name = "Hub",
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		DisplayOrder = -1, -- under the main UI: open windows cover the pills
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
	})
	Ui.autoScale(gui)
	local hud = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = gui })

	------------------------------------------------------------------ top pills
	-- the money / XP / trophy pills own the top-right corner, where Roblox's player list would sit
	pcall(function()
		game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
	end)
	local function openStore()
		local uiController = require(script.Parent.UiController)
		local open = uiController.Openers and uiController.Openers.Store
		if open then
			open()
		end
	end
	local creditPill, credits = pill(hud, 0, "◆", P.orange, openStore)
	-- level / XP: the level in the badge, "XP / next" and a thin progress bar along the bottom
	local _, xpLabel = pill(hud, 1, "1", P.red)
	local xpPill = xpLabel.Parent :: Frame
	local levelText = (xpPill:FindFirstChildWhichIsA("Frame") :: Frame):FindFirstChildWhichIsA("TextLabel") :: TextLabel
	xpLabel.Size = UDim2.new(1, -50, 0.5, 0)
	xpLabel.Position = UDim2.new(0, 42, 0.12, 0)
	local xpBar = Ui.new("Frame", {
		Size = UDim2.new(1, -54, 0, 8),
		Position = UDim2.new(0, 42, 1, -14),
		BackgroundColor3 = Color3.fromRGB(215, 218, 226),
		Parent = xpPill,
	})
	corner(xpBar, 4)
	local xpFill = Ui.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = P.red, Parent = xpBar })
	corner(xpFill, 4)
	local function refreshXp()
		local level = player:GetAttribute("Level") or 1
		local xp, nextXp = player:GetAttribute("XP") or 0, player:GetAttribute("XPNext") or 100
		levelText.Text = tostring(level)
		xpLabel.Text = `{Format.number(xp)} / {Format.number(nextXp)} XP`
		TweenService:Create(xpFill, TweenInfo.new(0.4, Enum.EasingStyle.Quad), {
			Size = UDim2.fromScale(math.clamp(xp / math.max(1, nextXp), 0, 1), 1),
		}):Play()
	end
	for _, attribute in { "Level", "XP", "XPNext" } do
		player:GetAttributeChangedSignal(attribute):Connect(refreshXp)
	end
	refreshXp()
	local trophyPill, trophies = pill(hud, 2, "★", P.cyan)
	-- SHOP: packs, skyboxes, asteroid styles, trails (ShopController)
	Ui.button({
		Name = "ShopButton",
		Size = UDim2.fromOffset(190, 50),
		Position = UDim2.new(1, -206, 0, 10 + 3 * 52),
		Text = "SHOP",
		TextSize = 24,
		BackgroundColor3 = P.red,
		Parent = hud,
	}, function()
		require(script.Parent.ShopController).Open()
	end)

	------------------------------------------------------------------ reward animation
	-- Credits / trophies going up: a burst of coins (or stars) pops out of where the reward came
	-- from (HubController.rewardFrom, else the middle of the screen) and flies along a curve into
	-- its pill; each arrival bumps the pill and dings, and the number counts up. The pills show
	-- (above everything) while it plays, even in menus and after a race.
	local fx = Ui.new("ScreenGui", {
		Name = "RewardFx",
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		DisplayOrder = 40,
		Parent = player:WaitForChild("PlayerGui"),
	})
	local ding = Ui.new("Sound", { SoundId = Config.Sounds.coinBag, Volume = 0.35, Parent = fx })
	local rewardUntil = 0
	local shown = {
		credits = { value = player:GetAttribute("Credits") or 0, label = credits, pill = creditPill },
		trophies = { value = player:GetAttribute("Trophies") or 0, label = trophies, pill = trophyPill },
	}
	shown.credits.label.Text = Format.number(shown.credits.value)
	shown.trophies.label.Text = Format.number(shown.trophies.value)
	local function bump(target: GuiObject)
		local s = target:FindFirstChild("Bump") or Ui.new("UIScale", { Name = "Bump", Parent = target })
		s.Scale = 1.15
		TweenService:Create(s, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
			:Play()
	end
	-- count the label from what it shows to the real value over `time`
	local function countTo(entry, value: number, time: number)
		local from, t0 = entry.value, os.clock()
		entry.value = value
		task.spawn(function()
			while os.clock() - t0 < time do
				local k = (os.clock() - t0) / time
				entry.label.Text = Format.number(math.floor(from + (value - from) * k))
				task.wait()
			end
			entry.label.Text = Format.number(value)
		end)
	end
	function HubController.Reward(kind: string, amount: number, value: number)
		local entry = shown[kind]
		if not entry then
			return
		end
		rewardUntil = os.clock() + 2.4
		gui.DisplayOrder = 30 -- above menus and results while it plays
		hud.Visible = true
		local from: Vector2 = HubController.rewardFrom or (workspace.CurrentCamera.ViewportSize / 2)
		HubController.rewardFrom = nil
		local count = math.clamp(math.ceil(amount / (if kind == "credits" then 60 else 1)), 5, 16)
		local landed = 0
		-- "+913" pops up left of the pill and drifts up as the coins land
		local gain = text(fx, {
			AnchorPoint = Vector2.new(1, 0.5),
			Size = UDim2.fromOffset(200, 40),
			Position = UDim2.fromOffset(
				entry.pill.AbsolutePosition.X - 40, -- (left of the pill's round icon)
				entry.pill.AbsolutePosition.Y + entry.pill.AbsoluteSize.Y / 2
			),
			Text = `+{Format.number(amount)}`,
			TextSize = 34,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = if kind == "credits" then P.orange else P.cyan,
			TextTransparency = 1,
		})
		Ui.new("UIStroke", { Color = P.charcoal, Thickness = 3, Transparency = 1, Parent = gain })
		task.delay(0.35, function()
			local outline = gain:FindFirstChildOfClass("UIStroke") :: UIStroke
			TweenService:Create(gain, TweenInfo.new(0.2), { TextTransparency = 0 }):Play()
			TweenService:Create(outline, TweenInfo.new(0.2), { Transparency = 0 }):Play()
			task.wait(1.6)
			TweenService:Create(gain, TweenInfo.new(0.6), {
				TextTransparency = 1,
				Position = gain.Position - UDim2.fromOffset(0, 30),
			}):Play()
			TweenService:Create(outline, TweenInfo.new(0.6), { Transparency = 1 }):Play()
			task.wait(0.6)
			gain:Destroy()
		end)
		for i = 1, count do
			local coin = Ui.new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Size = UDim2.fromOffset(34, 34),
				Position = UDim2.fromOffset(from.X, from.Y),
				BackgroundColor3 = if kind == "credits" then P.orange else P.cyan,
				Parent = fx,
			})
			corner(coin, 17)
			stroke(coin, P.charcoal, 2.5)
			text(coin, {
				Size = UDim2.fromScale(0.62, 0.62),
				Position = UDim2.fromScale(0.19, 0.19),
				Text = if kind == "credits" then "◆" else "★",
				TextColor3 = P.white,
			})
			-- burst out, then curve into the pill
			local burst = from + Vector2.new(math.cos(i * 2.4), math.sin(i * 2.4)) * math.random(50, 120)
			task.delay((i - 1) * 0.045, function()
				local t0 = os.clock()
				local spin = math.random(-200, 200)
				local conn
				conn = RunService.RenderStepped:Connect(function()
					local t = os.clock() - t0
					local pos
					if t < 0.22 then
						local k = 1 - (1 - t / 0.22) ^ 3
						pos = from:Lerp(burst, k)
					else
						local k = math.clamp((t - 0.22) / 0.5, 0, 1)
						k = k * k -- accelerate into the pill
						local target = entry.pill.AbsolutePosition + Vector2.new(6, entry.pill.AbsoluteSize.Y / 2)
						local mid = burst:Lerp(target, 0.5) + Vector2.new(0, -120)
						pos = burst:Lerp(mid, k):Lerp(mid:Lerp(target, k), k)
						coin.Size = UDim2.fromOffset(34 - 12 * k, 34 - 12 * k)
						if k >= 1 then
							conn:Disconnect()
							coin:Destroy()
							landed += 1
							bump(entry.pill)
							ding.PlaybackSpeed = 1 + landed * 0.03
							ding.TimePosition = 0
							ding:Play()
							if landed == count then
								countTo(entry, value, 0.4)
							end
							return
						end
					end
					coin.Position = UDim2.fromOffset(pos.X, pos.Y)
					coin.Rotation = t * spin
				end)
			end)
		end
	end
	-- the animation plays only for a CLAIM (HubController.claimUntil, set by the claim button);
	-- every other change (race pay, purchases...) just updates the number
	local attributes = { credits = "Credits", trophies = "Trophies" }
	-- Menu mode: what a race earns is held back until you're back at the menu, then flies in
	-- (HubController.Collect, called by UiController after the race)
	function HubController.Collect()
		for kind, attribute in attributes do
			local value = player:GetAttribute(attribute) or 0
			local entry = shown[kind]
			if value > entry.value then
				HubController.Reward(kind, value - entry.value, value)
			else
				entry.value = value
				entry.label.Text = Format.number(value)
			end
		end
	end
	for kind, attribute in attributes do
		player:GetAttributeChangedSignal(attribute):Connect(function()
			local value = player:GetAttribute(attribute) or 0
			local entry = shown[kind]
			if Config.MenuMode and player:GetAttribute("InRace") and value > entry.value then
				return -- (shown by Collect once back at the menu)
			end
			if value > entry.value and os.clock() < (HubController.claimUntil or 0) then
				HubController.claimUntil = nil
				HubController.Reward(kind, value - entry.value, value)
			else
				entry.value = value
				entry.label.Text = Format.number(value)
			end
		end)
	end

	------------------------------------------------------------------ free gifts
	local giftButton = Ui.button({
		Name = "Gifts",
		-- (menu mode: under the pill stack on the right, the main menu owns the left side)
		Size = if Config.MenuMode then UDim2.fromOffset(190, 48) else UDim2.fromOffset(150, 56),
		Position = if Config.MenuMode then UDim2.new(1, -206, 0, 218) else UDim2.fromOffset(20, 140),
		Text = "FREE GIFTS",
		TextSize = 20,
		BackgroundColor3 = P.charcoal,
		Parent = hud,
	}, function()
		HubController.ToggleGifts()
	end)
	local badge = Ui.new("Frame", {
		Size = UDim2.fromOffset(28, 28),
		Position = UDim2.new(1, -16, 0, -12),
		BackgroundColor3 = P.red,
		ZIndex = 3,
		Visible = false, -- until the server's first gift update
		Parent = giftButton,
	})
	corner(badge, 14)
	stroke(badge, P.white, 2)
	local badgeText = text(badge, {
		Text = "",
		Size = UDim2.fromScale(0.75, 0.75),
		Position = UDim2.fromScale(0.125, 0.125),
		TextColor3 = P.white,
		ZIndex = 4,
	})

	local panel = Ui.new("Frame", {
		Name = "GiftsPanel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(700, 540),
		Position = UDim2.fromScale(0.5, 0.52),
		BackgroundColor3 = P.white,
		Visible = false,
		ZIndex = 10,
		Parent = gui,
	})
	corner(panel, 16)
	stroke(panel, P.charcoal, 3)
	local panelScale = Ui.new("UIScale", { Parent = panel })
	text(panel, {
		Size = UDim2.new(1, -120, 0, 44),
		Position = UDim2.fromOffset(28, 16),
		Text = "FREE GIFTS",
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 11,
	})
	text(panel, {
		Size = UDim2.new(1, -120, 0, 20),
		Position = UDim2.fromOffset(30, 60),
		Text = "A new gift every day. Miss a day and the streak restarts at Day 1!",
		Font = Enum.Font.GothamBold,
		TextColor3 = P.charcoal:Lerp(P.white, 0.35),
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 11,
	})
	local close = Ui.new("TextButton", {
		Size = UDim2.fromOffset(44, 44),
		Position = UDim2.new(1, -60, 0, 16),
		BackgroundColor3 = P.orange,
		Text = "X",
		Font = Enum.Font.GothamBlack,
		TextScaled = true,
		TextColor3 = P.white,
		ZIndex = 11,
		Parent = panel,
	})
	corner(close, 10)
	stroke(close, P.charcoal, 2)
	local grid = Ui.new("Frame", {
		Size = UDim2.new(1, -48, 1, -180),
		Position = UDim2.fromOffset(24, 94),
		BackgroundTransparency = 1,
		ZIndex = 11,
		Parent = panel,
	})
	Ui.new("UIGridLayout", {
		CellSize = UDim2.new(1 / 3, -12, 1 / 3, -12),
		CellPadding = UDim2.fromOffset(12, 12),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = grid,
	})
	local cards = {}
	local claimable = 0 -- the card that can be claimed right now (0 = none today)
	for i, reward in Config.Gifts do
		local card = Ui.new("TextButton", {
			LayoutOrder = i,
			BackgroundColor3 = P.white,
			AutoButtonColor = false,
			Text = "",
			ZIndex = 12,
			Parent = grid,
		})
		corner(card, 14)
		stroke(card, P.charcoal, 2.5)
		local shade = Ui.new("UIGradient", {
			Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(205, 208, 220)),
			Rotation = 90,
			Parent = card,
		})
		text(card, {
			Size = UDim2.new(1, -16, 0.2, 0),
			Position = UDim2.new(0, 8, 0.07, 0),
			Text = `DAY {i}`,
			Font = Enum.Font.GothamBold,
			TextColor3 = P.charcoal:Lerp(P.white, 0.3),
			ZIndex = 13,
		})
		local amount = text(card, {
			Size = UDim2.new(1, -16, 0.36, 0),
			Position = UDim2.new(0, 8, 0.28, 0),
			Text = `◆ {Format.number(reward)}`,
			ZIndex = 13,
		})
		local status = text(card, {
			Size = UDim2.new(1, -16, 0.24, 0),
			Position = UDim2.new(0, 8, 0.68, 0),
			Font = Enum.Font.GothamBold,
			ZIndex = 13,
		})
		card.Activated:Connect(function()
			if claimable ~= i then
				return -- only today's card claims
			end
			-- a claim: the coins fly from the card into the credits pill
			HubController.rewardFrom = card.AbsolutePosition + card.AbsoluteSize / 2
			HubController.claimUntil = os.clock() + 5
			local ok, message = Remotes.Request:InvokeServer("ClaimGift")
			if not ok then
				HubController.claimUntil, HubController.rewardFrom = nil, nil
			end
			if ok then
				local s = Ui.new("UIScale", { Parent = card })
				s.Scale = 1.12
				TweenService:Create(s, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
				task.delay(0.3, function()
					s:Destroy()
				end)
			elseif message then
				status.Text = tostring(message)
			end
		end)
		cards[i] = { card = card, amount = amount, status = status, shade = shade }
	end

	-- VIP pass: more credits every day (without the pass: what it gives, and the way to the shop)
	local vipBar = Ui.new("Frame", {
		Name = "VipBar",
		Size = UDim2.new(1, -60, 0, 58),
		Position = UDim2.new(0, 24, 1, -78),
		BackgroundColor3 = P.orange,
		ZIndex = 11,
		Parent = panel,
	})
	corner(vipBar, 14)
	stroke(vipBar, P.charcoal, 2.5)
	text(vipBar, {
		Size = UDim2.new(1, -220, 0, 26),
		Position = UDim2.new(0, 18, 0.5, -13),
		Text = `VIP BONUS   ◆ {Format.number(Config.VipDaily)} every day`,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 12,
	})
	local vipButton
	vipButton = Ui.button({
		Name = "VipClaim",
		AnchorPoint = Vector2.new(1, 0.5),
		Size = UDim2.fromOffset(170, 42),
		Position = UDim2.new(1, -10, 0.5, 0),
		Text = "GET VIP",
		TextSize = 20,
		BackgroundColor3 = P.charcoal,
		ZIndex = 12,
		Parent = vipBar,
	}, function()
		if not player:GetAttribute("Pass_VIP") then
			HubController.ToggleGifts(false)
			require(script.Parent.ShopController).Open("PACKS")
		elseif player:GetAttribute("VipReady") then
			HubController.rewardFrom = vipButton.AbsolutePosition + vipButton.AbsoluteSize / 2
			HubController.claimUntil = os.clock() + 5
			if not Remotes.Request:InvokeServer("ClaimVip") then
				HubController.claimUntil, HubController.rewardFrom = nil, nil
			end
		end
	end)

	local open = false
	function HubController.ToggleGifts(force: boolean?)
		open = if force ~= nil then force else not open
		panel.Visible = open
		if open then
			panelScale.Scale = 0.85
			TweenService
				:Create(panelScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
				:Play()
		end
	end
	close.Activated:Connect(function()
		HubController.ToggleGifts(false)
	end)

	-- countdowns, card states, the badge; the HUD hides during races
	RunService.Heartbeat:Connect(function()
		-- in a race from the intro / launch cutscene until back in the lobby (UiController sets InRace)
		local inRun = workspace:FindFirstChild("Run") ~= nil or player:GetAttribute("InRace") == true
		-- hidden in races and while the menu is open (it shows the same numbers)
		local main = player.PlayerGui:FindFirstChild("AsteroidRush")
		local gate = main and main:FindFirstChild("MenuGate")
		local menuOpen = gate ~= nil and gate.Visible and gate:FindFirstChild("Menu") ~= nil and gate.Menu.Visible
		local rewarding = os.clock() < rewardUntil
		hud.Visible = rewarding or (not inRun and not menuOpen)
		-- the gifts window is modal: above every other window while it's open (the pills stay under
		-- the main UI otherwise); it closes if a race or the menu opens over it
		if not rewarding then
			gui.DisplayOrder = if open then 30 else -1
		end
		if (inRun or menuOpen) and open then
			HubController.ToggleGifts(false)
		end
		-- daily calendar: days claimed in this cycle, today's card, a countdown to tomorrow
		local streak = player:GetAttribute("GiftStreak")
		if streak == nil then
			return
		end
		local isReady = player:GetAttribute("GiftReady") == true
		local n = #cards
		local claimed = streak % n
		if claimed == 0 and streak > 0 and not isReady then
			claimed = n -- the whole cycle claimed, the next one starts tomorrow
		end
		local left = (player:GetAttribute("GiftNextAt") or 0) - os.time()
		claimable = if isReady then claimed + 1 else 0
		local vip = player:GetAttribute("Pass_VIP") == true
		local vipReady = vip and player:GetAttribute("VipReady") == true
		vipButton.Text = if not vip then "GET VIP" elseif vipReady then "CLAIM!" else `in {HubController.duration(left)}`
		local ready = (if isReady then 1 else 0) + (if vipReady then 1 else 0)
		for i, c in cards do
			if i <= claimed then
				c.card.BackgroundColor3 = Color3.fromRGB(205, 208, 215)
				c.status.Text = "CLAIMED"
				c.status.TextColor3 = P.charcoal:Lerp(P.white, 0.4)
			elseif i == claimed + 1 and isReady then
				c.card.BackgroundColor3 = P.cyan
				c.status.Text = "CLAIM!"
				c.status.TextColor3 = P.charcoal
			elseif i == claimed + 1 or (claimed == n and i == 1) then
				c.card.BackgroundColor3 = P.white
				c.status.Text = `in {HubController.duration(left)}`
				c.status.TextColor3 = P.charcoal
			else
				c.card.BackgroundColor3 = P.white
				c.status.Text = "LOCKED"
				c.status.TextColor3 = P.charcoal:Lerp(P.white, 0.45)
			end
		end
		badge.Visible = ready > 0
		badgeText.Text = tostring(ready)
	end)
end

return HubController
