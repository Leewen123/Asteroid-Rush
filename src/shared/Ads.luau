-- Holographic billboards for invented brands (cyberpunk style): above the grandstands, inside the
-- mothership, and as optional ship decals (Config.Decors "Decal_<id>").

local Ads = {}

Ads.Brands = {
	{ id = "NovaCola", name = "NOVA COLA", tagline = "TASTE THE SUPERNOVA", color = Color3.fromRGB(255, 70, 110) },
	{ id = "ZeroG", name = "ZERO-G NOODLES", tagline = "SLURP IN ORBIT", color = Color3.fromRGB(255, 190, 40) },
	{
		id = "Hyperion",
		name = "HYPERION DRIVES",
		tagline = "FASTER THAN YESTERDAY",
		color = Color3.fromRGB(70, 220, 255),
	},
	{ id = "Quasar", name = "QUASAR ENERGY", tagline = "+300% BOOST*", color = Color3.fromRGB(140, 255, 90) },
	{ id = "Orbitz", name = "ORBITZ BANK", tagline = "YOUR CREDITS, IN SPACE", color = Color3.fromRGB(190, 120, 255) },
	{ id = "Pulse", name = "PULSE VISORS", tagline = "SEE THE ROCKS FIRST", color = Color3.fromRGB(255, 120, 40) },
}

-- A holographic billboard on `part`'s face: glowing brand name and tagline with a flicker
-- (the caller animates with Ads.flicker each frame or leaves it static)
function Ads.billboard(part: BasePart, face: Enum.NormalId, brand): Frame
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.CanvasSize = Vector2.new(600, 240)
	gui.LightInfluence = 0
	gui.Brightness = 2
	gui.Parent = part
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = brand.color
	frame.BackgroundTransparency = 0.82
	frame.BorderSizePixel = 0
	frame.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = brand.color
	stroke.Thickness = 8
	stroke.Parent = frame
	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -30, 0.62, 0)
	title.Position = UDim2.fromOffset(15, 8)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.LuckiestGuy
	title.TextScaled = true
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextStrokeColor3 = brand.color
	title.TextStrokeTransparency = 0
	title.Text = brand.name
	title.Parent = frame
	local tag = Instance.new("TextLabel")
	tag.Size = UDim2.new(1, -30, 0.28, 0)
	tag.Position = UDim2.fromScale(0, 0.66)
	tag.BackgroundTransparency = 1
	tag.Font = Enum.Font.FredokaOne
	tag.TextScaled = true
	tag.TextColor3 = brand.color
	tag.Text = brand.tagline
	tag.Parent = frame
	-- scanlines
	for y = 0, 240, 12 do
		local line = Instance.new("Frame")
		line.Size = UDim2.new(1, 0, 0, 2)
		line.Position = UDim2.fromOffset(0, y)
		line.BackgroundColor3 = Color3.new(1, 1, 1)
		line.BackgroundTransparency = 0.88
		line.BorderSizePixel = 0
		line.Parent = frame
	end
	return frame
end

-- A free-standing hologram panel (see-through glowing plate, readable from both sides)
function Ads.panel(parent: Instance, cf: CFrame, size: Vector2, brand): BasePart
	local p = Instance.new("Part")
	p.Name = "HoloAd"
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Size = Vector3.new(size.X, size.Y, 0.2)
	p.CFrame = cf
	p.Material = Enum.Material.ForceField
	p.Color = brand.color
	p.Transparency = 0.6
	p.Parent = parent
	Ads.billboard(p, Enum.NormalId.Front, brand)
	Ads.billboard(p, Enum.NormalId.Back, brand)
	return p
end

function Ads.brand(id: string?)
	for _, b in Ads.Brands do
		if b.id == id then
			return b
		end
	end
	return nil
end

return Ads
