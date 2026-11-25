-- Builds the lobby: the inside of a mothership's hangar. Metal walls with neon strips, ceiling
-- lights, catwalks, cargo crates, 4 launch pads, a display platform for your ship (the client puts
-- the ship on it), a launch rail and a huge open bay door onto space behind an energy shield.
-- Layout in Config.Hangar.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local H = Config.Hangar

local LobbyService = {}

local METAL = Color3.fromRGB(58, 62, 78)
local DARK = Color3.fromRGB(32, 35, 46)
local NEON = Color3.fromRGB(60, 180, 255)

local function part(props): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		if k ~= "Parent" then
			(p :: any)[k] = v
		end
	end
	p.Parent = props.Parent
	return p
end

function LobbyService:_build(folder: Folder)
	local w, h, d = H.size.X, H.size.Y, H.size.Z
	local function box(name, size, pos, color, material)
		return part({
			Name = name,
			Size = size,
			Position = pos,
			Color = color or METAL,
			Material = material or Enum.Material.DiamondPlate,
			Parent = folder,
		})
	end
	-- floor, ceiling, side and back walls
	box("Deck", Vector3.new(w, 2, d), Vector3.new(0, -1, 0), Color3.fromRGB(45, 50, 65))
	box("Ceiling", Vector3.new(w, 2, d), Vector3.new(0, h + 1, 0), DARK, Enum.Material.Metal)
	box("WallLeft", Vector3.new(2, h, d), Vector3.new(-w / 2 - 1, h / 2, 0), METAL, Enum.Material.Metal)
	box("WallRight", Vector3.new(2, h, d), Vector3.new(w / 2 + 1, h / 2, 0), METAL, Enum.Material.Metal)
	box("WallBack", Vector3.new(w, h, 2), Vector3.new(0, h / 2, d / 2 + 1), METAL, Enum.Material.Metal)
	-- front wall with the bay door opening
	local side = (w - H.bayWidth) / 2
	box(
		"FrontLeft",
		Vector3.new(side, h, 2),
		Vector3.new(-w / 2 + side / 2, h / 2, -d / 2 - 1),
		METAL,
		Enum.Material.Metal
	)
	box(
		"FrontRight",
		Vector3.new(side, h, 2),
		Vector3.new(w / 2 - side / 2, h / 2, -d / 2 - 1),
		METAL,
		Enum.Material.Metal
	)
	box(
		"FrontTop",
		Vector3.new(H.bayWidth, h - H.bayHeight, 2),
		Vector3.new(0, H.bayHeight + (h - H.bayHeight) / 2, -d / 2 - 1),
		METAL,
		Enum.Material.Metal
	)
	-- energy shield across the bay door (see-through)
	local shield = box(
		"BayShield",
		Vector3.new(H.bayWidth, H.bayHeight, 0.4),
		Vector3.new(0, H.bayHeight / 2, -d / 2 - 1),
		Color3.fromRGB(80, 170, 255),
		Enum.Material.ForceField
	)
	shield.CanCollide = true
	shield.Transparency = 0.3
	-- neon frame around the bay door + hazard stripe on the floor in front of it
	for _, s in { -1, 1 } do
		box(
			"BayFrame",
			Vector3.new(1, H.bayHeight, 2.4),
			Vector3.new(s * H.bayWidth / 2, H.bayHeight / 2, -d / 2 - 1),
			NEON,
			Enum.Material.Neon
		)
	end
	box("BayFrame", Vector3.new(H.bayWidth, 1, 2.4), Vector3.new(0, H.bayHeight, -d / 2 - 1), NEON, Enum.Material.Neon)
	for i = 0, 9 do
		box(
			"Hazard",
			Vector3.new(H.bayWidth / 10, 0.1, 3),
			Vector3.new(-H.bayWidth / 2 + (i + 0.5) * H.bayWidth / 10, 0.05, -d / 2 + 3),
			if i % 2 == 0 then Color3.fromRGB(240, 200, 40) else Color3.fromRGB(25, 25, 25),
			Enum.Material.SmoothPlastic
		)
	end
	-- neon strips along the walls and ceiling light panels
	for _, x in { -w / 2 + 0.2, w / 2 - 0.2 } do
		for _, y in { 6, 30 } do
			box("Strip", Vector3.new(0.4, 0.6, d), Vector3.new(x, y, 0), NEON, Enum.Material.Neon)
		end
	end
	for x = -60, 60, 40 do
		for z = -50, 50, 33 do
			local panel = box(
				"Light",
				Vector3.new(16, 0.4, 6),
				Vector3.new(x, h - 0.2, z),
				Color3.fromRGB(230, 240, 255),
				Enum.Material.Neon
			)
			local light = Instance.new("PointLight")
			light.Range = 45
			light.Brightness = 1.4
			light.Color = Color3.fromRGB(220, 235, 255)
			light.Parent = panel
		end
	end
	-- catwalk along the back wall with railings
	box("Catwalk", Vector3.new(w - 20, 1, 8), Vector3.new(0, 20, d / 2 - 4), DARK, Enum.Material.DiamondPlate)
	box(
		"Railing",
		Vector3.new(w - 20, 1.5, 0.4),
		Vector3.new(0, 21.5, d / 2 - 8),
		Color3.fromRGB(240, 200, 40),
		Enum.Material.Metal
	)
	-- cargo crates
	for _, c in
		{
			{ Vector3.new(66, 3, -55), 6 },
			{ Vector3.new(66, 3, -47), 6 },
			{ Vector3.new(66, 9, -51), 6 },
			{ Vector3.new(-70, 2.5, 58), 5 },
			{ Vector3.new(-62, 2.5, 60), 5 },
			{ Vector3.new(70, 4, 55), 8 },
		}
	do
		box("Crate", Vector3.one * c[2], c[1], Color3.fromRGB(150, 110, 60), Enum.Material.WoodPlanks)
	end
	-- crew door (where the maintenance crew comes from)
	box(
		"CrewDoor",
		Vector3.new(0.6, 12, 10),
		H.crewDoor + Vector3.new(3, 6, 0),
		Color3.fromRGB(90, 95, 110),
		Enum.Material.Metal
	)
	box(
		"CrewDoorLight",
		Vector3.new(0.7, 0.6, 10),
		H.crewDoor + Vector3.new(3, 12.5, 0),
		Color3.fromRGB(90, 255, 140),
		Enum.Material.Neon
	)
	-- display platform for your ship
	local display =
		box("DisplayPad", Vector3.new(36, 1, 36), H.displayPad + Vector3.new(0, 0.5, 0), DARK, Enum.Material.Metal)
	display.Shape = Enum.PartType.Cylinder
	display.Size = Vector3.new(1, 36, 36)
	display.CFrame = CFrame.new(H.displayPad + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90))
	local ring = box("DisplayRing", Vector3.new(1.1, 37, 37), H.displayPad, NEON, Enum.Material.Neon)
	ring.Shape = Enum.PartType.Cylinder
	ring.CFrame = CFrame.new(H.displayPad + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Transparency = 0.4
	-- launch rail toward the bay door
	local railLength = math.abs(H.railStart.Z - (-d / 2))
	for _, x in { -4, 4 } do
		box(
			"Rail",
			Vector3.new(1, 1, railLength),
			Vector3.new(x, 0.5, H.railStart.Z - railLength / 2),
			NEON,
			Enum.Material.Neon
		)
	end
	-- 4 launch pads (squads gather here; see PadService)
	for i, pos in H.pads do
		local pad =
			box("Pad" .. i, Vector3.new(0.6, 18, 18), pos + Vector3.new(0, H.padY, 0), DARK, Enum.Material.Metal)
		pad.Shape = Enum.PartType.Cylinder
		pad.CFrame = CFrame.new(pos + Vector3.new(0, H.padY, 0)) * CFrame.Angles(0, 0, math.rad(90))
		local glow =
			box("PadGlow" .. i, Vector3.new(0.7, 19, 19), pos, Color3.fromRGB(255, 170, 60), Enum.Material.Neon)
		glow.Shape = Enum.PartType.Cylinder
		glow.CFrame = CFrame.new(pos + Vector3.new(0, H.padY, 0)) * CFrame.Angles(0, 0, math.rad(90))
		glow.Transparency = 0.5
	end
	-- spawn
	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.Position = H.spawn
	spawn.Color = DARK
	spawn.Material = Enum.Material.DiamondPlate
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = folder
	-- the menu square, a few steps in front of the spawn (the menu only opens while you stand on it)
	local square = box("MenuSquare", Vector3.new(10, 1, 10), H.menuSquare, NEON, Enum.Material.Neon)
	square.Transparency = 0.5
	local sign = Instance.new("BillboardGui")
	sign.Size = UDim2.fromOffset(200, 60)
	sign.StudsOffset = Vector3.new(0, 7, 0)
	sign.MaxDistance = 200
	sign.Parent = square
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.Text = "▶ MENU"
	text.TextColor3 = Color3.fromRGB(120, 230, 255)
	text.TextStrokeTransparency = 0.2
	text.Parent = sign
end

function LobbyService:Init(services)
	self.services = services
end

function LobbyService:Start()
	-- the place template's Baseplate/SpawnLocation would show through the bay door
	for _, name in { "Baseplate", "SpawnLocation" } do
		local leftover = workspace:FindFirstChild(name)
		if leftover then
			leftover:Destroy()
		end
	end
	local folder = Instance.new("Folder")
	folder.Name = "Lobby"
	self:_build(folder)
	folder.Parent = workspace

	-- Sky seen through the bay door: the free Milky Way galaxy (skyboxes need daytime lighting:
	-- ClockTime 14 in the project file; at night Roblox dims them to almost black)
	local sky = Lighting:FindFirstChildOfClass("Sky") or Instance.new("Sky")
	for face, id in Config.galaxy("MilkyWay").sky do
		(sky :: any)["Skybox" .. face] = id
	end
	sky.StarCount = 0
	sky.CelestialBodiesShown = false
	sky.Parent = Lighting
end

return LobbyService
