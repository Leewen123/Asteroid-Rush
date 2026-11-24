-- Tiny helpers for building UI in code

local Ui = {}

Ui.Colors = {
	panel = Color3.fromRGB(12, 14, 26),
	panelLight = Color3.fromRGB(30, 34, 56),
	text = Color3.fromRGB(240, 242, 255),
	muted = Color3.fromRGB(150, 155, 185),
	accent = Color3.fromRGB(80, 190, 255),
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
		Font = Enum.Font.GothamBold,
		TextColor3 = Ui.Colors.text,
		TextSize = 18,
	}
	for k, v in props do
		defaults[k] = v
	end
	return Ui.new("TextLabel", defaults)
end

function Ui.button(props, onClick)
	local defaults = {
		BackgroundColor3 = Ui.Colors.accent,
		Font = Enum.Font.GothamBlack,
		TextColor3 = Color3.new(1, 1, 1),
		TextSize = 20,
		AutoButtonColor = true,
	}
	for k, v in props do
		defaults[k] = v
	end
	local button = Ui.new("TextButton", defaults, { Ui.corner(10) })
	button.Activated:Connect(onClick)
	return button
end

-- Shrink fixed-size panels on small screens
function Ui.autoScale(gui: ScreenGui)
	local scale = Instance.new("UIScale")
	scale.Parent = gui
	local function update()
		local size = workspace.CurrentCamera.ViewportSize
		scale.Scale = math.clamp(math.min(size.X / 1280, size.Y / 760), 0.55, 1)
	end
	update()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
end

return Ui
