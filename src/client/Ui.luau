-- Tiny helpers for building UI in code

local TweenService = game:GetService("TweenService")

local Ui = {}

-- Look of popular Roblox games: chunky bubbly fonts, thick dark outlines, glossy gradient
-- buttons that bounce, panels with a gradient and a bright border.
Ui.Fonts = {
	title = Enum.Font.LuckiestGuy, -- titles and big numbers
	body = Enum.Font.FredokaOne, -- everything else
}

-- Thick outline around text (UIStroke on the text)
function Ui.outline(instance: GuiObject, thickness: number?, color: Color3?)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Thickness = thickness or 2
	stroke.Color = color or Color3.fromRGB(15, 12, 30)
	stroke.Parent = instance
	return stroke
end

-- Gradient background + bright border for a panel frame
function Ui.stylePanel(frame: GuiObject, border: Color3?)
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 150, 190))
	gradient.Rotation = 90
	gradient.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = 4
	stroke.Color = border or Color3.fromRGB(90, 170, 255)
	stroke.Parent = frame
end

Ui.Colors = {
	panel = Color3.fromRGB(12, 14, 26),
	panelLight = Color3.fromRGB(30, 34, 56),
	text = Color3.fromRGB(240, 242, 255),
	muted = Color3.fromRGB(150, 155, 185),
	accent = Color3.fromRGB(70, 170, 255),
	gold = Color3.fromRGB(255, 205, 90),
	good = Color3.fromRGB(90, 220, 130),
	danger = Color3.fromRGB(255, 80, 80),
}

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

function Ui.corner(radius: number?)
	return Ui.new("UICorner", { CornerRadius = UDim.new(0, radius or 10) })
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
	-- outlined text, thicker for big text
	Ui.outline(label, if (defaults.TextSize :: number) >= 30 then 3 else 1.5)
	return label
end

function Ui.button(props, onClick)
	local defaults = {
		BackgroundColor3 = Ui.Colors.accent,
		Font = Ui.Fonts.title,
		TextColor3 = Color3.new(1, 1, 1),
		TextSize = 22,
		AutoButtonColor = false,
	}
	for k, v in props do
		defaults[k] = v
	end
	local button = Ui.new("TextButton", defaults, { Ui.corner(14) })
	-- glossy: light top, darker bottom (multiplies the background colour)
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(175, 175, 175))
	gradient.Rotation = 90
	gradient.Parent = button
	-- dark border + outlined text
	local border = Instance.new("UIStroke")
	border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	border.Thickness = 3
	border.Color = Color3.fromRGB(15, 12, 30)
	border.Parent = button
	Ui.outline(button, 2)
	-- grow from the centre when it bounces (UIScale grows from the AnchorPoint): re-anchor at the
	-- centre while keeping the same on-screen spot
	if button.AnchorPoint == Vector2.zero then
		local size = button.Size
		button.AnchorPoint = Vector2.new(0.5, 0.5)
		button.Position += UDim2.new(size.X.Scale / 2, size.X.Offset / 2, size.Y.Scale / 2, size.Y.Offset / 2)
	end
	-- bounce on hover, squish on click
	local scale = Instance.new("UIScale")
	scale.Parent = button
	local function to(value: number, time: number)
		TweenService
			:Create(scale, TweenInfo.new(time, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = value })
			:Play()
	end
	button.MouseEnter:Connect(function()
		to(1.07, 0.18)
	end)
	button.MouseLeave:Connect(function()
		to(1, 0.18)
	end)
	button.MouseButton1Down:Connect(function()
		to(0.93, 0.08)
	end)
	button.MouseButton1Up:Connect(function()
		to(1.07, 0.15)
	end)
	button.Activated:Connect(onClick)
	return button
end

-- Shrink fixed-size panels on small screens
function Ui.autoScale(gui: ScreenGui)
	local scale = Instance.new("UIScale")
	scale.Parent = gui
	local function update()
		local size = workspace.CurrentCamera.ViewportSize
		-- fill bigger screens too (popular games scale their UI with the screen)
		scale.Scale = math.clamp(math.min(size.X / 1280, size.Y / 760) * 1.12, 0.6, 1.8)
	end
	update()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
end

return Ui
