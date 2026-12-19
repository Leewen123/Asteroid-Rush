-- UI building helpers. Look (ART_DIRECTION.md "UI"): clean Gotham type, dark charcoal panels and
-- Arsenal-style buttons (accent bar, white uppercase text, light sheen), a strict palette
-- (charcoal / red call to action / orange rewards / cyan highlights / white), short snappy motion.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)

local Ui = {}

local P = Config.Palette

Ui.Fonts = {
	title = Enum.Font.GothamBlack, -- titles, buttons and big numbers
	body = Enum.Font.GothamBold, -- everything else
}

-- Thin outline around text that sits over the 3D world (UIStroke on the text)
function Ui.outline(instance: GuiObject, thickness: number?, color: Color3?)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Thickness = thickness or 1.5
	stroke.Color = color or P.charcoal
	stroke.Transparency = 0.15
	stroke.Parent = instance
	return stroke
end

-- Panel look: charcoal, a faint top-to-bottom shade and a thin light border (the colour passed
-- in tints the border; it's an accent, not a frame)
function Ui.stylePanel(frame: GuiObject, border: Color3?)
	if frame:IsA("Frame") or frame:IsA("ScrollingFrame") then
		frame.BackgroundColor3 = P.charcoal
		frame.BackgroundTransparency = math.min(frame.BackgroundTransparency, 0.06)
	end
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(200, 202, 215))
	gradient.Rotation = 90
	gradient.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = 3
	stroke.Color = if border then border:Lerp(P.white, 0.3) else P.white
	stroke.Transparency = 0.55
	stroke.Parent = frame
	local corner = frame:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, math.max(corner.CornerRadius.Offset, 20))
	corner.Parent = frame
end

Ui.Colors = {
	panel = P.charcoal,
	panelLight = P.charcoal:Lerp(P.indigo, 0.45),
	text = P.white,
	muted = P.white:Lerp(P.indigo, 0.45),
	accent = P.cyan:Lerp(P.indigo, 0.35), -- (secondary buttons: map to charcoal)
	gold = P.orange,
	good = P.cyan,
	danger = P.red,
}

-- Map any colour a screen asks for onto a button role (the old rainbow buttons):
-- green "go" -> red call to action, yellow / gold -> orange (rewards), red stays red, pale ->
-- white, everything else (blue, purple, pink, greys) -> charcoal.
function Ui.role(color: Color3?): Color3
	if not color then
		return P.charcoal
	end
	local h, sat, v = color:ToHSV()
	if v > 0.85 and sat < 0.15 then
		return P.white
	end
	if sat < 0.3 or v < 0.35 then
		return P.charcoal
	end
	if h >= 0.2 and h < 0.45 or color == P.cyan then
		return P.red -- the old green "go" (and Colors.good): the call to action
	end
	if h >= 0.07 and h < 0.2 then
		return P.orange
	end
	if h < 0.05 or h > 0.93 then
		return P.red
	end
	return P.charcoal
end

function Ui.new(className: string, props, children)
	local instance = Instance.new(className)
	for key, value in props or {} do
		if key ~= "Parent" then
			(instance :: any)[key] = value
		end
	end
	for _, child in children or {} do
		child.Parent = instance
	end
	if props and props.Parent then
		instance.Parent = props.Parent
	end
	return instance
end

-- (rounder than asked: a soft, chunky look like popular games)
function Ui.corner(radius: number?)
	return Ui.new("UICorner", { CornerRadius = UDim.new(0, math.max((radius or 10) * 1.6, 12)) })
end

function Ui.label(props)
	local defaults = {
		BackgroundTransparency = 1,
		Font = Ui.Fonts.body,
		TextColor3 = Ui.Colors.text,
		TextSize = 18,
	}
	for k, v in props do
		defaults[k] = v
	end
	local label = Ui.new("TextLabel", defaults)
	Ui.outline(label, if (defaults.TextSize :: number) >= 30 then 2 else 1)
	return label
end

-- Arsenal-style button: a solid role colour, an accent bar on the left, white uppercase text,
-- a light sheen; grows a little on hover (the bar turns red), squishes on press.
function Ui.button(props, onClick)
	local roleColor = Ui.role(props.BackgroundColor3)
	local defaults = {
		Font = Ui.Fonts.title,
		TextColor3 = if roleColor == P.white then P.charcoal else P.white,
		TextSize = 22,
		AutoButtonColor = false,
	}
	for k, v in props do
		defaults[k] = v
	end
	defaults.BackgroundColor3 = roleColor
	defaults.BackgroundTransparency = if roleColor == P.charcoal then 0.08 else 0
	if typeof(defaults.Text) == "string" then
		defaults.Text = string.upper(defaults.Text)
	end
	local button = Ui.new("TextButton", defaults, {
		Ui.new("UICorner", { CornerRadius = UDim.new(0, 18) }),
	})
	-- a soft top-to-bottom shade
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 190, 200))
	gradient.Rotation = 90
	gradient.Parent = button
	-- chunky outline: darker shade of the button (a light one on charcoal buttons)
	local border = Instance.new("UIStroke")
	border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	border.Thickness = 3
	border.Color = if roleColor == P.charcoal then P.white else roleColor:Lerp(Color3.new(0, 0, 0), 0.45)
	border.Transparency = if roleColor == P.charcoal then 0.75 else 0
	border.Parent = button
	-- glossy highlight over the top half
	local shine = Ui.new("Frame", {
		Name = "Shine",
		Size = UDim2.new(1, -10, 0.42, 0),
		Position = UDim2.fromOffset(5, 4),
		BackgroundColor3 = P.white,
		BackgroundTransparency = if roleColor == P.charcoal then 0.92 else 0.78,
		BorderSizePixel = 0,
		Parent = button,
	}, { Ui.new("UICorner", { CornerRadius = UDim.new(0, 14) }) })
	-- outlined text on coloured buttons (reads like popular games)
	if roleColor ~= P.charcoal then
		Ui.outline(button, 2, roleColor:Lerp(Color3.new(0, 0, 0), 0.55))
	end
	-- grow from the centre when it bounces (UIScale grows from the AnchorPoint): re-anchor at the
	-- centre while keeping the same on-screen spot
	if button.AnchorPoint == Vector2.zero then
		local size = button.Size
		button.AnchorPoint = Vector2.new(0.5, 0.5)
		button.Position += UDim2.new(size.X.Scale / 2, size.X.Offset / 2, size.Y.Scale / 2, size.Y.Offset / 2)
	end
	local scale = Instance.new("UIScale")
	scale.Parent = button
	local function to(value: number, time: number)
		TweenService
			:Create(scale, TweenInfo.new(time, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = value })
			:Play()
	end
	local baseShine = shine.BackgroundTransparency
	local function hover(on: boolean)
		TweenService
			:Create(shine, TweenInfo.new(0.15), { BackgroundTransparency = if on then baseShine - 0.08 else baseShine })
			:Play()
		if roleColor == P.charcoal then
			TweenService:Create(border, TweenInfo.new(0.15), { Transparency = if on then 0.35 else 0.75 }):Play()
		end
	end
	button.MouseEnter:Connect(function()
		to(1.06, 0.15)
		hover(true)
		Ui.sound("hover")
	end)
	button.MouseLeave:Connect(function()
		to(1, 0.15)
		hover(false)
	end)
	button.MouseButton1Down:Connect(function()
		to(0.94, 0.08)
	end)
	button.MouseButton1Up:Connect(function()
		to(1.04, 0.12)
	end)
	button.Activated:Connect(function(...)
		Ui.sound("click")
		onClick(...)
	end)
	return button
end

-- UI sounds: a soft tick on hover, a click on press (one shared Sound each, played locally)
local sounds = {}
function Ui.sound(kind: string)
	local s = sounds[kind]
	if not s then
		s = Instance.new("Sound")
		s.SoundId = Config.Sounds.beep
		s.Volume = if kind == "hover" then 0.05 else 0.18
		s.PlaybackSpeed = if kind == "hover" then 2.4 else 1.7
		s.Parent = game:GetService("SoundService")
		sounds[kind] = s
	end
	s.TimePosition = 0
	s:Play()
end

-- Shrink fixed-size panels on small screens
function Ui.autoScale(gui: ScreenGui)
	local scale = Instance.new("UIScale")
	scale.Parent = gui
	local function update()
		local size = workspace.CurrentCamera.ViewportSize
		-- fill bigger screens too (popular games scale their UI with the screen)
		scale.Scale = math.clamp(math.min(size.X / 1280, size.Y / 760) * 1.12, 0.42, 1.8)
	end
	update()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
end

return Ui
