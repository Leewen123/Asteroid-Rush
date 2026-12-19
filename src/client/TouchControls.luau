-- Steering on phones and tablets: drag anywhere to steer (a stick appears under the finger), hold
-- BOOST with the other thumb. The flight loop calls TouchControls.poll() every frame; the controls
-- hide themselves as soon as it stops asking (crash, spectating, menu).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local P = Config.Palette

local TouchControls = {}

local DEAD = 0.08 -- share of the stick's travel that does nothing

local gui: ScreenGui? = nil
local base: Frame, knob: Frame, boost: TextButton, hint: TextLabel
local stick: InputObject? = nil -- the finger that steers
local stickStart = Vector2.zero
local boostTouch: InputObject? = nil
local lastPoll = 0
local steered = false -- the hint goes away after the first drag

local function circle(parent: Instance, size: number, color: Color3, transparency: number): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = UDim2.fromOffset(size, size)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency
	f.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = f
	local stroke = Instance.new("UIStroke")
	stroke.Color = P.white
	stroke.Transparency = 0.35
	stroke.Thickness = 2
	stroke.Parent = f
	return f
end

-- how far the finger travels for full steering: about a thumb's reach on any screen
local function travel(): number
	return math.clamp(workspace.CurrentCamera.ViewportSize.Y * 0.17, 45, 130)
end

local function release()
	stick, boostTouch = nil, nil
	if gui then
		gui.Enabled = false
		base.Visible = false
	end
end

local function build()
	local g = Instance.new("ScreenGui")
	g.Name = "TouchControls"
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.DisplayOrder = 5
	g.Enabled = false
	base = circle(g, 100, P.charcoal, 0.6)
	base.Visible = false
	knob = circle(base, 50, P.cyan, 0.25)

	boost = Instance.new("TextButton")
	boost.Name = "Boost"
	boost.AnchorPoint = Vector2.new(1, 1)
	boost.Position = UDim2.new(1, -28, 1, -28)
	boost.AutoButtonColor = false
	boost.BackgroundColor3 = P.orange
	boost.BackgroundTransparency = 0.2
	boost.Font = Enum.Font.GothamBlack
	boost.Text = "BOOST"
	boost.TextColor3 = P.white
	boost.Parent = g
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = boost
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = P.white
	stroke.Thickness = 3
	stroke.Parent = boost

	hint = Instance.new("TextLabel")
	hint.AnchorPoint = Vector2.new(0, 1)
	hint.Position = UDim2.new(0.06, 0, 1, -40)
	hint.Size = UDim2.fromOffset(260, 30)
	hint.BackgroundTransparency = 1
	hint.Font = Enum.Font.GothamBlack
	hint.Text = "DRAG TO STEER"
	hint.TextSize = 22
	hint.TextColor3 = P.white
	hint.TextStrokeTransparency = 0.4
	hint.TextXAlignment = Enum.TextXAlignment.Left
	hint.Parent = g

	boost.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			boostTouch = input
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not g.Enabled or stick or input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		stick = input
		stickStart = Vector2.new(input.Position.X, input.Position.Y)
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input == stick then
			stick = nil
		elseif input == boostTouch then
			boostTouch = nil
		end
	end)
	RunService.Heartbeat:Connect(function()
		if g.Enabled and os.clock() - lastPoll > 0.2 then
			release()
		end
	end)
	g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = g
end

-- nil when the player isn't on touch; otherwise the steering (-1..1, y up) and whether BOOST is held
function TouchControls.poll(): (Vector2?, boolean)
	if UserInputService.PreferredInput ~= Enum.PreferredInput.Touch then
		if gui and gui.Enabled then
			release()
		end
		return nil, false
	end
	if not gui then
		build()
	end
	lastPoll = os.clock()
	local g = gui :: ScreenGui
	g.Enabled = true
	local reach = travel()
	local size = reach * 1.5
	boost.Size = UDim2.fromOffset(size, size)
	boost.TextSize = size * 0.21
	boost.BackgroundTransparency = if boostTouch then 0 else 0.2
	hint.Visible = not steered

	local steer = Vector2.zero
	base.Visible = stick ~= nil
	if stick then
		local offset = Vector2.new(stick.Position.X, stick.Position.Y) - stickStart
		if offset.Magnitude > reach then
			-- the stick follows a finger that goes past its edge, so turning back answers at once
			stickStart += offset.Unit * (offset.Magnitude - reach)
			offset = offset.Unit * reach
		end
		local topBar = GuiService:GetGuiInset() -- (InputObject positions start under the top bar)
		base.Position = UDim2.fromOffset(stickStart.X + topBar.X, stickStart.Y + topBar.Y)
		base.Size = UDim2.fromOffset(reach * 2, reach * 2)
		knob.Size = UDim2.fromOffset(reach * 0.8, reach * 0.8)
		knob.Position = UDim2.new(0.5, offset.X, 0.5, offset.Y)
		local amount = offset.Magnitude / reach
		if amount > DEAD then
			steered = true
			steer = Vector2.new(offset.X, -offset.Y).Unit * ((amount - DEAD) / (1 - DEAD))
		end
	end
	return steer, boostTouch ~= nil
end

return TouchControls
