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
local function pill(parent: Instance, x: number, icon: string, iconColor: Color3, onPlus: (() -> ())?)
	local frame = Ui.new("Frame", {
		Size = UDim2.fromOffset(170, 40),
		Position = UDim2.new(0.5, x, 0, 10),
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
	local function openStore()
		local uiController = require(script.Parent.UiController)
		local open = uiController.Openers and uiController.Openers.Store
		if open then
			open()
		end
	end
	local _, credits = pill(hud, -180, "◆", P.orange, openStore)
	local _, trophies = pill(hud, 10, "★", P.cyan)
	local function refresh()
		credits.Text = Format.number(player:GetAttribute("Credits") or 0)
		trophies.Text = Format.number(player:GetAttribute("Trophies") or 0)
	end
	player:GetAttributeChangedSignal("Credits"):Connect(refresh)
	player:GetAttributeChangedSignal("Trophies"):Connect(refresh)
	refresh()

	------------------------------------------------------------------ free gifts
	local giftButton = Ui.button({
		Name = "Gifts",
		Size = UDim2.fromOffset(150, 56),
		Position = UDim2.fromOffset(20, 140),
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
		Parent = giftButton,
	})
	corner(badge, 14)
	stroke(badge, P.white, 2)
	local badgeText = text(badge, {
		Size = UDim2.fromScale(0.75, 0.75),
		Position = UDim2.fromScale(0.125, 0.125),
		TextColor3 = P.white,
		ZIndex = 4,
	})

	local panel = Ui.new("Frame", {
		Name = "GiftsPanel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(700, 470),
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
		Text = "Stay in the server to unlock them. Leaving resets the timers!",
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
		Size = UDim2.new(1, -48, 1, -110),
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
	for i, gift in Config.Gifts do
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
		local amount = text(card, {
			Size = UDim2.new(1, -16, 0.45, 0),
			Position = UDim2.new(0, 8, 0.12, 0),
			Text = `◆ {Format.number(gift.credits)}`,
			ZIndex = 13,
		})
		local status = text(card, {
			Size = UDim2.new(1, -16, 0.28, 0),
			Position = UDim2.new(0, 8, 0.62, 0),
			Font = Enum.Font.GothamBold,
			ZIndex = 13,
		})
		card.Activated:Connect(function()
			local ok, message = Remotes.Request:InvokeServer("ClaimGift", i)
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
		cards[i] = { card = card, amount = amount, status = status, shade = shade, gift = gift }
	end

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
		local inRun = workspace:FindFirstChild("Run") ~= nil
		-- hidden in races and while the menu is open (it shows the same numbers)
		local main = player.PlayerGui:FindFirstChild("AsteroidRush")
		local gate = main and main:FindFirstChild("MenuGate")
		local menuOpen = gate ~= nil and gate.Visible and gate:FindFirstChild("Menu") ~= nil and gate.Menu.Visible
		hud.Visible = not inRun and not menuOpen
		if inRun and open then
			HubController.ToggleGifts(false)
		end
		local start = player:GetAttribute("SessionStart")
		if not start then
			return
		end
		local elapsed = workspace:GetServerTimeNow() - start
		local done = {}
		for _, id in string.split(player:GetAttribute("GiftsClaimed") or "", ",") do
			done[tonumber(id) or 0] = true
		end
		local ready = 0
		for i, c in cards do
			local left = c.gift.minutes * 60 - elapsed
			if done[i] then
				c.card.BackgroundColor3 = Color3.fromRGB(205, 208, 215)
				c.status.Text = "CLAIMED"
				c.status.TextColor3 = P.charcoal:Lerp(P.white, 0.4)
			elseif left <= 0 then
				ready += 1
				c.card.BackgroundColor3 = P.cyan
				c.status.Text = "CLAIM!"
				c.status.TextColor3 = P.charcoal
			else
				c.card.BackgroundColor3 = P.white
				c.status.Text = string.format("%d:%02d", left // 60, math.floor(left % 60))
				c.status.TextColor3 = P.charcoal
			end
		end
		badge.Visible = ready > 0
		badgeText.Text = tostring(ready)
	end)
end

return HubController
