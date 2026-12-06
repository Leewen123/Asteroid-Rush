-- Builds the lobby: the inside of a mothership's hangar. Metal walls with neon strips, ceiling
-- lights, catwalks, cargo crates, 4 launch pads, a display platform for your ship (the client puts
-- the ship on it), a launch rail and a huge open bay door onto space behind an energy shield.
-- Layout in Config.Hangar.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Ads = require(ReplicatedStorage.Shared.Ads)

local H = Config.Hangar

local LobbyService = {}

-- the hub is light (white aesthetic, easy to read): white walls, light grey trim; charcoal only for
-- accents (kiosks, pedestals, signs)
local METAL = Color3.fromRGB(240, 242, 247)
local DARK = Color3.fromRGB(214, 217, 224)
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
	box("Deck", Vector3.new(w, 2, d), Vector3.new(0, -1, 0), Color3.fromRGB(226, 229, 236))
	box("Ceiling", Vector3.new(w, 2, d), Vector3.new(0, h + 1, 0), DARK, Enum.Material.Metal)
	box("WallLeft", Vector3.new(2, h, d), Vector3.new(-w / 2 - 1, h / 2, 0), METAL, Enum.Material.Metal)
	box("WallRight", Vector3.new(2, h, d), Vector3.new(w / 2 + 1, h / 2, 0), METAL, Enum.Material.Metal)
	-- back wall (solid: the lounge and the shop are open zones inside the hall)
	box("WallBack", Vector3.new(w, h, 2), Vector3.new(0, h / 2, d / 2 + 1), METAL, Enum.Material.Metal)
	-- glass wall sealing off the launch deck: you can watch the ships but not walk onto the deck
	local glass = box(
		"DeckGlass",
		Vector3.new(w, h, 0.6),
		Vector3.new(0, h / 2, H.glassZ),
		Color3.fromRGB(150, 210, 255),
		Enum.Material.Glass
	)
	glass.Transparency = 0.8
	box("GlassRail", Vector3.new(w, 1, 1.2), Vector3.new(0, 4, H.glassZ + 0.6), METAL, Enum.Material.Metal)
	box("GlassSill", Vector3.new(w, 0.6, 1.4), Vector3.new(0, 0.3, H.glassZ), NEON, Enum.Material.Neon)
	for x = -w / 2 + 20, w / 2 - 20, 20 do
		box("GlassMullion", Vector3.new(0.8, h, 0.8), Vector3.new(x, h / 2, H.glassZ), METAL, Enum.Material.Metal)
	end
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
	for x = -w / 2 + 30, w / 2 - 30, 52 do
		for z = -d / 2 + 20, d / 2 - 15, 38 do
			local panel = box(
				"Light",
				Vector3.new(16, 0.4, 6),
				Vector3.new(x, h - 0.2, z),
				Color3.fromRGB(230, 240, 255),
				Enum.Material.Neon
			)
			local light = Instance.new("PointLight")
			light.Range = 50
			light.Brightness = 1.2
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
			{ Vector3.new(-70, 2.5, -58), 5 },
			{ Vector3.new(-62, 2.5, -60), 5 },
			{ Vector3.new(70, 4, 12), 8 },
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
	-- holographic ads inside the mothership (invented brands): high on the side walls, and one
	-- hanging over the deck facing the concourse
	local adSpots = {
		{ CFrame.new(-w / 2 + 1.5, 26, -20) * CFrame.Angles(0, math.pi / 2, 0), 1 },
		{ CFrame.new(w / 2 - 1.5, 26, -20) * CFrame.Angles(0, -math.pi / 2, 0), 2 },
		{ CFrame.new(-w / 2 + 1.5, 36, 40) * CFrame.Angles(0, math.pi / 2, 0), 3 },
		{ CFrame.new(w / 2 - 1.5, 36, 40) * CFrame.Angles(0, -math.pi / 2, 0), 4 },
		{ CFrame.new(-40, 30, 10), 5 },
		{ CFrame.new(40, 30, 10), 6 },
	}
	for _, spot in adSpots do
		Ads.panel(folder, spot[1], Vector2.new(28, 11), Ads.Brands[spot[2]])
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
	-- RACE gate over the square: pillars with checkered flags, a lit panel, neon trim, a turning
	-- hologram ring above the pad, guide arrows from the spawn, light posts and rope barriers
	local sq = H.menuSquare
	local gold = Color3.fromRGB(255, 200, 60)
	for _, gateSide in { -1, 1 } do
		local px = sq.X + gateSide * 9
		box("GatePillar", Vector3.new(2.4, 18, 2.4), Vector3.new(px, 9, sq.Z), METAL, Enum.Material.Metal)
		box("GatePillarTrim", Vector3.new(2.6, 18, 0.4), Vector3.new(px, 9, sq.Z - 1.3), NEON, Enum.Material.Neon)
		box("GateFoot", Vector3.new(4, 1, 4), Vector3.new(px, 0.5, sq.Z), DARK, Enum.Material.DiamondPlate)
		-- checkered flag on top of each pillar
		box("FlagPole", Vector3.new(0.3, 6, 0.3), Vector3.new(px, 21, sq.Z), METAL, Enum.Material.Metal)
		for i = 0, 3 do
			for j = 0, 2 do
				box(
					"Flag",
					Vector3.new(0.1, 1, 1),
					Vector3.new(px, 22.5 - j, sq.Z + 0.5 + i),
					if (i + j) % 2 == 0 then Color3.new(1, 1, 1) else Color3.fromRGB(20, 20, 20),
					Enum.Material.Fabric
				)
			end
		end
	end
	box("GateBeam", Vector3.new(22, 3, 2.4), Vector3.new(sq.X, 17.5, sq.Z), DARK, Enum.Material.Metal)
	box("GateBeamTrim", Vector3.new(22.2, 0.4, 2.6), Vector3.new(sq.X, 15.9, sq.Z), gold, Enum.Material.Neon)
	local panel = box(
		"RacePanel",
		Vector3.new(16, 6, 0.6),
		Vector3.new(sq.X, 12.5, sq.Z),
		Color3.fromRGB(10, 12, 25),
		Enum.Material.SmoothPlastic
	)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.CanvasSize = Vector2.new(400, 150)
		gui.LightInfluence = 0
		gui.Parent = panel
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 0.72)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.LuckiestGuy
		label.TextScaled = true
		label.TextColor3 = gold
		label.Text = "🏁 RACE"
		label.Parent = gui
		local sub = Instance.new("TextLabel")
		sub.Size = UDim2.fromScale(1, 0.28)
		sub.Position = UDim2.fromScale(0, 0.72)
		sub.BackgroundTransparency = 1
		sub.Font = Enum.Font.FredokaOne
		sub.TextScaled = true
		sub.TextColor3 = Color3.fromRGB(150, 230, 255)
		sub.Text = "step on the pad"
		sub.Parent = gui
	end
	-- hologram ring turning above the pad
	local holo = {}
	for i = 1, 16 do
		holo[i] = box("HoloRing", Vector3.new(0.6, 0.3, 1.6), sq, NEON, Enum.Material.Neon)
		holo[i].Transparency = 0.3
	end
	task.spawn(function()
		local t = 0
		while holo[1].Parent do
			t += task.wait(1 / 20)
			for i, piece in holo do
				local a = i / #holo * math.pi * 2 + t * 0.8
				piece.CFrame = CFrame.new(sq + Vector3.new(math.cos(a) * 6, 7 + math.sin(t * 2) * 0.4, math.sin(a) * 6))
					* CFrame.Angles(0, -a, 0)
			end
		end
	end)
	-- light posts and rope barriers around the pad
	local posts = {}
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local pos = Vector3.new(sq.X + c[1] * 8, 0, sq.Z + c[2] * 8)
		box("Post", Vector3.new(0.8, 4, 0.8), pos + Vector3.new(0, 2, 0), METAL, Enum.Material.Metal)
		local bulb =
			box("PostLight", Vector3.new(1.4, 1.4, 1.4), pos + Vector3.new(0, 4.6, 0), gold, Enum.Material.Neon)
		bulb.Shape = Enum.PartType.Ball
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = gold, 14, 1.5
		light.Parent = bulb
		table.insert(posts, pos)
	end
	for _, pair in { { 1, 3 }, { 2, 4 } } do -- side ropes (front/back stay open)
		local a, b = posts[pair[1]] + Vector3.new(0, 3, 0), posts[pair[2]] + Vector3.new(0, 3, 0)
		box(
			"Rope",
			Vector3.new(0.25, 0.25, (b - a).Magnitude),
			a:Lerp(b, 0.5),
			Color3.fromRGB(200, 30, 50),
			Enum.Material.Fabric
		).CFrame =
			CFrame.lookAt(a:Lerp(b, 0.5), b)
	end
end

-- The two rooms behind the back wall. Lounge (x < 0): terminals for customize, upgrades,
-- galaxies, store and trophies, couches and plants. Ship Shop (x > 0): the showroom floor (the
-- client parks every ship there) and the shop counter. Terminals are ProximityPrompts whose
-- "Opens" attribute names the menu window the client opens.
function LobbyService:_buildRooms(folder: Folder)
	local w, d = H.size.X, H.size.Z
	local zoneZ, lane = H.zoneZ, H.laneHalf
	local z0, z1 = zoneZ, d / 2 -- the back zone (lounge + shop), open to the main lane
	local zc = (z0 + z1) / 2
	local rd, rh = z1 - z0, H.size.Y -- shop depth; the shop's lamps and gantry hang from the ceiling
	local function box(name, size, pos, color, material)
		return part({
			Name = name,
			Size = size,
			Position = pos,
			Color = color or METAL,
			Material = material or Enum.Material.Metal,
			Parent = folder,
		})
	end
	-- decorative floor overlays never collide (walking over thin strips made characters stutter)
	local function decal(name, size, pos, color, material)
		local p = box(name, size, pos, color, material or Enum.Material.SmoothPlastic)
		p.CanCollide = false
		return p
	end
	local function sign(p: BasePart, face: Enum.NormalId, text: string, color: Color3)
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.CanvasSize = Vector2.new(600, 120)
		gui.LightInfluence = 0
		gui.Parent = p
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBlack
		label.TextScaled = true
		label.TextColor3 = color
		label.Text = text
		label.Parent = gui
	end
	local gold = Color3.fromRGB(255, 200, 60)
	local P = Config.Palette
	local h0 = H.size.Y -- hall height
	-- a terminal: pedestal + tilted screen with its name, and the prompt
	local function terminal(name: string, opens: string, pos: Vector3, facing: Vector3, color: Color3)
		local base = CFrame.lookAt(pos, Vector3.new(facing.X, pos.Y, facing.Z))
		local pedestal = box("Terminal", Vector3.new(2.4, 3.6, 1.6), Vector3.zero, DARK)
		pedestal.CFrame = base * CFrame.new(0, 1.8, 0)
		local screen = box(
			"TerminalScreen",
			Vector3.new(4.6, 2.8, 0.4),
			Vector3.zero,
			Color3.fromRGB(10, 12, 25),
			Enum.Material.SmoothPlastic
		)
		screen.CFrame = base * CFrame.new(0, 4.4, -0.3) * CFrame.Angles(math.rad(-20), 0, 0)
		local trim = box("TerminalTrim", Vector3.new(4.8, 0.2, 0.5), Vector3.zero, color, Enum.Material.Neon)
		trim.CFrame = screen.CFrame * CFrame.new(0, -1.5, 0)
		sign(screen, Enum.NormalId.Front, name, color)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Open"
		prompt.ObjectText = name
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt:SetAttribute("Opens", opens)
		prompt.Parent = screen
		return base
	end

	-- a hanging zone sign: charcoal board with big white letters and a coloured underline
	local function zoneSign(text: string, cf: CFrame, width: number, color: Color3)
		local board = box("ZoneSign", Vector3.new(width, 7, 0.6), Vector3.zero, P.charcoal)
		board.CFrame = cf
		sign(board, Enum.NormalId.Front, text, P.white)
		local line = box("ZoneSignLine", Vector3.new(width * 0.6, 0.5, 0.7), Vector3.zero, color, Enum.Material.Neon)
		line.CFrame = cf * CFrame.new(0, -3, -0.1)
		for _, sx in { -1, 1 } do
			box("ZoneSignCable", Vector3.new(0.15, h0 - cf.Position.Y - 3.5, 0.15), Vector3.zero, P.charcoal).CFrame = cf
				* CFrame.new(sx * width * 0.4, (h0 - cf.Position.Y + 3.5) / 2, 0)
		end
	end
	-- low planter wall separating a zone from the plaza, with openings
	local function planterRow(from: Vector3, to: Vector3, gaps: { number })
		-- separate white pots with a round bush every 12 studs (a light border, not a wall)
		local dir = (to - from)
		local len = dir.Magnitude
		local step = 12
		for k = 0, math.floor(len / step) - 1 do
			local mid = (k + 0.5) * step
			local open = false
			for _, g in gaps do
				if math.abs(mid - g) < 8 then
					open = true
				end
			end
			if not open then
				local pos = from + dir.Unit * mid
				box("ZonePlanter", Vector3.new(3.6, 1.8, 3.6), pos + Vector3.new(0, 0.9, 0), P.white)
				local bush = box(
					"ZoneBush",
					Vector3.new(3.4, 3, 3.4),
					pos + Vector3.new(0, 2.8, 0),
					P.cyan:Lerp(P.white, 0.25),
					Enum.Material.SmoothPlastic
				)
				bush.Shape = Enum.PartType.Ball
				bush.CanCollide = false
			end
		end
	end
	------------------------------------------------------------- Pilot Lounge (left back zone)
	-- A busy pilots' hangout: bar with a bartender and stools, two seating areas with rugs, a big
	-- TV wall, arcade cabinets, trophy case, vending and coffee machines, plants, pendant lamps.
	-- (The crew sitting / standing here are built by the client: HangarLifeController.)
	local lx0, lx1 = -w / 2, -lane
	local lcx = (lx0 + lx1) / 2
	decal(
		"LoungeFloor",
		Vector3.new(lx1 - lx0 - 2, 0.1, z1 - z0),
		Vector3.new(lcx, 0.05, zc),
		P.white:Lerp(P.cyan, 0.08)
	)
	planterRow(Vector3.new(lx1, 0, z0 + 3), Vector3.new(lx1, 0, z1 - 3), { 24, 70 })
	planterRow(Vector3.new(lx1 - 3, 0, z0), Vector3.new(lx0 + 3, 0, z0), { 30, 90 })
	zoneSign("PILOT LOUNGE", CFrame.lookAt(Vector3.new(lx1 - 1, 20, zc), Vector3.new(0, 20, zc)), 34, P.cyan)
	zoneSign("PILOT LOUNGE", CFrame.lookAt(Vector3.new(lcx, 20, z0 + 1), Vector3.new(lcx, 20, 0)), 34, P.cyan)
	-- bar along the back wall
	local barZ = z1 - 12
	local barX0, barX1 = lx0 + 30, lx0 + 78
	box("Bar", Vector3.new(barX1 - barX0, 3.6, 3.4), Vector3.new((barX0 + barX1) / 2, 1.8, barZ), P.charcoal)
	box("BarTop", Vector3.new(barX1 - barX0 + 0.6, 0.4, 4), Vector3.new((barX0 + barX1) / 2, 3.8, barZ), P.white)
	decal(
		"BarGlow",
		Vector3.new(barX1 - barX0, 0.3, 0.3),
		Vector3.new((barX0 + barX1) / 2, 3.2, barZ - 1.75),
		P.cyan,
		Enum.Material.Neon
	)
	box("BarShelf", Vector3.new(barX1 - barX0, 0.4, 2), Vector3.new((barX0 + barX1) / 2, 7, z1 - 1.2), P.charcoal)
	box("BarShelf", Vector3.new(barX1 - barX0, 0.4, 2), Vector3.new((barX0 + barX1) / 2, 10, z1 - 1.2), P.charcoal)
	local bottleColors = { P.cyan, P.orange, P.red, P.white }
	for k = 0, 20 do
		for _, y in { 7.9, 10.9 } do
			local bottle = box(
				"Bottle",
				Vector3.new(1.4, 0.6, 0.6),
				Vector3.zero,
				bottleColors[(k + math.floor(y)) % 4 + 1],
				Enum.Material.Glass
			)
			bottle.Shape = Enum.PartType.Cylinder
			bottle.CFrame = CFrame.new(barX0 + 1.5 + k * ((barX1 - barX0 - 3) / 20), y, z1 - 1.2)
				* CFrame.Angles(0, 0, math.rad(90))
		end
	end
	local barSign = box("BarSign", Vector3.new(14, 4, 0.4), Vector3.new((barX0 + barX1) / 2, 15, z1 - 0.4), P.charcoal)
	barSign.CFrame = CFrame.lookAt(barSign.Position, barSign.Position + Vector3.new(0, 0, -1))
	sign(barSign, Enum.NormalId.Front, "ORBIT BAR", P.cyan)
	for k = 0, 5 do
		local sx = barX0 + 4 + k * ((barX1 - barX0 - 8) / 5)
		local stoolPos = Vector3.new(sx, 0, barZ - 4.5)
		box("StoolPole", Vector3.new(0.4, 2.6, 0.4), stoolPos + Vector3.new(0, 1.3, 0), P.charcoal)
		local seat = box("Stool", Vector3.new(0.5, 2, 2), stoolPos + Vector3.new(0, 2.7, 0), P.red)
		seat.Shape = Enum.PartType.Cylinder
		seat.CFrame = CFrame.new(stoolPos + Vector3.new(0, 2.7, 0)) * CFrame.Angles(0, 0, math.rad(90))
	end
	-- seating areas: three couches around a coffee table on a rug
	-- couch around its cf (seat faces -Z): a shallow seat so seated crew's knees reach its front edge
	local function couch(cf: CFrame, color: Color3)
		local seat = box("Couch", Vector3.new(12, 1.8, 2.6), Vector3.zero, color, Enum.Material.SmoothPlastic)
		seat.CFrame = cf * CFrame.new(0, 0.9, 0.8)
		local back = box(
			"CouchBack",
			Vector3.new(12, 3.6, 1),
			Vector3.zero,
			color:Lerp(P.charcoal, 0.15),
			Enum.Material.SmoothPlastic
		)
		back.CFrame = cf * CFrame.new(0, 2.4, 2.1)
		for _, sx in { -1, 1 } do
			local arm = box(
				"CouchArm",
				Vector3.new(1.2, 2.6, 3.4),
				Vector3.zero,
				color:Lerp(P.charcoal, 0.15),
				Enum.Material.SmoothPlastic
			)
			arm.CFrame = cf * CFrame.new(sx * 6.6, 1.3, 0.9)
		end
	end
	local function seating(center: Vector3, color: Color3)
		local rug = decal("Rug", Vector3.new(0.1, 30, 30), center, color:Lerp(P.white, 0.6))
		rug.Shape = Enum.PartType.Cylinder
		rug.CFrame = CFrame.new(center + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90))
		box("CoffeeTable", Vector3.new(8, 1.6, 5), center + Vector3.new(0, 0.8, 0), P.charcoal)
		box("CoffeeTableTop", Vector3.new(8.4, 0.2, 5.4), center + Vector3.new(0, 1.7, 0), P.white, Enum.Material.Glass)
		box("Mug", Vector3.new(0.6, 0.7, 0.6), center + Vector3.new(1.5, 2.15, 0.8), P.orange)
		box("Mug", Vector3.new(0.6, 0.7, 0.6), center + Vector3.new(-2, 2.15, -1), P.white)
		-- couches face the table from three sides (the open side faces the plaza)
		couch(CFrame.new(center + Vector3.new(0, 0, 9)), color) -- back couch (seat faces -Z)
		couch(CFrame.new(center + Vector3.new(-10, 0, 1)) * CFrame.Angles(0, math.rad(-90), 0), color)
		couch(CFrame.new(center + Vector3.new(10, 0, 1)) * CFrame.Angles(0, math.rad(90), 0), color)
	end
	seating(Vector3.new(lcx - 30, 0, zc - 4), P.indigo:Lerp(P.white, 0.35))
	seating(Vector3.new(lcx + 26, 0, zc + 10), P.red:Lerp(P.white, 0.25))
	-- big TV wall on the side wall
	local tv = box("LoungeTV", Vector3.new(0.6, 18, 32), Vector3.new(lx0 + 0.5, 11, zc - 4), P.charcoal)
	tv:SetAttribute("Screen", "LoungeTV") -- the client draws the live race on it
	box("LoungeTVFrame", Vector3.new(0.4, 18.8, 32.8), Vector3.new(lx0 + 0.3, 11, zc - 4), P.cyan, Enum.Material.Neon)
	-- arcade cabinets near the front of the lounge
	for k = 0, 2 do
		local pos = Vector3.new(lx0 + 22 + k * 8, 0, z0 + 10)
		local cf = CFrame.lookAt(pos, pos + Vector3.new(0, 0, 1))
		local cab = box("Arcade", Vector3.new(4, 7, 3.4), Vector3.zero, P.charcoal)
		cab.CFrame = cf * CFrame.new(0, 3.5, 0)
		local screen = box(
			"ArcadeScreen",
			Vector3.new(3.2, 2.6, 0.2),
			Vector3.zero,
			({ P.cyan, P.red, P.orange })[k + 1],
			Enum.Material.Neon
		)
		screen.CFrame = cf * CFrame.new(0, 5, -1.75) * CFrame.Angles(math.rad(-12), 0, 0)
		if k == 2 then
			screen:SetAttribute("StyleReward", true)
		end
		local top = box("ArcadeTop", Vector3.new(4.2, 1.2, 3.6), Vector3.zero, P.white)
		top.CFrame = cf * CFrame.new(0, 7.6, 0)
		local panel = box("ArcadePanel", Vector3.new(3.6, 0.4, 1.4), Vector3.zero, P.white)
		panel.CFrame = cf * CFrame.new(0, 3.4, -2.2) * CFrame.Angles(math.rad(15), 0, 0)
	end
	-- trophy case and machines along the back wall
	local case = Vector3.new(lx1 - 18, 0, z1 - 4)
	box("TrophyCase", Vector3.new(14, 10, 4), case + Vector3.new(0, 5, 0), P.white, Enum.Material.Glass).Transparency =
		0.6
	for _, y in { 3, 6, 9 } do
		box("CaseShelf", Vector3.new(13.6, 0.3, 3.6), case + Vector3.new(0, y - 0.6, 0), P.charcoal)
		for _, dx in { -4.5, 0, 4.5 } do
			local cup =
				box("Cup", Vector3.new(1.2, 1.6, 1.2), case + Vector3.new(dx, y + 0.3, 0), gold, Enum.Material.Metal)
			cup:SetAttribute("StyleReward", true)
		end
	end
	local vend = Vector3.new(lx1 - 34, 0, z1 - 3.5)
	box("Vending", Vector3.new(6, 9, 4), vend + Vector3.new(0, 4.5, 0), P.red)
	box("VendingGlass", Vector3.new(4, 5.5, 0.3), vend + Vector3.new(-0.5, 5.5, -2.1), P.white, Enum.Material.Glass)
	local coffee = Vector3.new(lx1 - 44, 0, z1 - 3)
	box("CoffeeMachine", Vector3.new(3, 5, 3), coffee + Vector3.new(0, 4.6, 0), P.charcoal)
	box("CoffeeCounter", Vector3.new(6, 2.2, 3.6), coffee + Vector3.new(0, 1.1, 0), P.white)
	-- pool table in the front half
	local pool = Vector3.new(lcx - 6, 0, z0 + 26)
	box("PoolTable", Vector3.new(14, 2.6, 8), pool + Vector3.new(0, 1.3, 0), P.charcoal)
	box(
		"PoolFelt",
		Vector3.new(12.4, 0.2, 6.4),
		pool + Vector3.new(0, 2.7, 0),
		P.cyan:Lerp(P.indigo, 0.35),
		Enum.Material.SmoothPlastic
	)
	for _, c in { { -3, 0, P.white }, { 2, 1, P.red }, { 2.6, -1.2, P.orange }, { 3.4, 0.3, P.cyan } } do
		local ball =
			box("PoolBall", Vector3.one * 0.6, pool + Vector3.new(c[1], 3.1, c[2]), c[3], Enum.Material.SmoothPlastic)
		ball.Shape = Enum.PartType.Ball
	end
	-- snack table with two pilots standing and chatting (client)
	local snack = Vector3.new(lcx + 30, 0, z0 + 22)
	local snackTop = box("SnackTable", Vector3.new(0.4, 5, 5), snack + Vector3.new(0, 3.6, 0), P.white)
	snackTop.Shape = Enum.PartType.Cylinder
	snackTop.CFrame = CFrame.new(snack + Vector3.new(0, 3.6, 0)) * CFrame.Angles(0, 0, math.rad(90))
	box("SnackPole", Vector3.new(0.6, 3.6, 0.6), snack + Vector3.new(0, 1.8, 0), P.charcoal)
	box("SnackPlate", Vector3.new(1.6, 0.2, 1.6), snack + Vector3.new(0.6, 3.9, 0.4), P.orange)
	-- bean bags in front of the TV wall
	for k = 0, 2 do
		local bag = box(
			"BeanBag",
			Vector3.new(4, 2.4, 4),
			Vector3.new(lx0 + 16, 1.2, zc - 14 + k * 9),
			({ P.red, P.cyan, P.orange })[k + 1],
			Enum.Material.SmoothPlastic
		)
		bag.Shape = Enum.PartType.Ball
	end
	-- plants and pendant lamps
	for _, pos in { Vector3.new(lx0 + 4, 0, z0 + 4), Vector3.new(lx0 + 4, 0, z1 - 4), Vector3.new(lx1 - 6, 0, z1 - 12) } do
		box("Pot", Vector3.new(3, 3, 3), pos + Vector3.new(0, 1.5, 0), P.charcoal)
		local leaves = box(
			"Leaves",
			Vector3.new(5, 6, 5),
			pos + Vector3.new(0, 6, 0),
			P.cyan:Lerp(P.indigo, 0.5),
			Enum.Material.SmoothPlastic
		)
		leaves.Shape = Enum.PartType.Ball
	end
	for _, pos in
		{
			Vector3.new(lcx - 30, 0, zc - 4),
			Vector3.new(lcx + 26, 0, zc + 10),
			Vector3.new((barX0 + barX1) / 2, 0, barZ),
		}
	do
		box("PendantCable", Vector3.new(0.15, h0 - 16, 0.15), pos + Vector3.new(0, (h0 + 16) / 2, 0), P.charcoal)
		local shade = box("Pendant", Vector3.new(4, 1.6, 4), pos + Vector3.new(0, 16, 0), P.white)
		shade.Shape = Enum.PartType.Ball
		local bulb =
			box("PendantBulb", Vector3.new(2.4, 0.4, 2.4), pos + Vector3.new(0, 15.2, 0), P.white, Enum.Material.Neon)
		local light = Instance.new("PointLight")
		light.Range, light.Brightness, light.Color = 24, 1.2, Color3.fromRGB(255, 240, 220)
		light.Parent = bulb
	end

	------------------------------------------------------------- Ship Shop (x > 0)
	-- A working hangar bay (references: sci-fi hangar concept art): dark metal deck with painted
	-- orange bay outlines and codes, landing pads under hanging work lamps, fuel domes with steam
	-- vents behind a catwalk, a gantry crane and cables. The client parks the ships, puts info
	-- stands at each bay and adds the mechanics, a droid and the clerk (HangarLifeController).
	local sx0, sx1 = lane, w / 2 -- shop floor (x)
	local scx = (sx0 + sx1) / 2
	local aisle = H.shopAisleZ
	decal("ShopDeck", Vector3.new(sx1 - sx0, 0.1, rd), Vector3.new(scx, 0.05, zc), P.white:Lerp(P.charcoal, 0.2))
	-- aisle: orange dashed centre line and cyan guide lights
	for x = sx0 + 4, sx1 - 4, 8 do
		decal("AisleDash", Vector3.new(4, 0.12, 0.5), Vector3.new(x, 0.1, aisle), P.orange, Enum.Material.SmoothPlastic)
	end
	for x = sx0 + 8, sx1 - 8, 16 do
		for _, dz in { -7, 7 } do
			local guide = decal(
				"AisleLight",
				Vector3.new(0.8, 0.14, 0.8),
				Vector3.new(x, 0.1, aisle + dz),
				P.cyan,
				Enum.Material.Neon
			)
			guide.Shape = Enum.PartType.Cylinder
			guide.CFrame = CFrame.new(x, 0.1, aisle + dz) * CFrame.Angles(0, 0, math.rad(90))
		end
	end
	-- bays: painted outline, bay code, landing pad with a thin cyan rim, hanging work lamp
	for i, slot in H.showroom do
		local bw, bd = 28, 30
		for _, side in { -1, 1 } do
			decal(
				"BayLine",
				Vector3.new(0.5, 0.12, bd),
				slot + Vector3.new(side * bw / 2, 0.1, 0),
				P.orange,
				Enum.Material.SmoothPlastic
			)
			decal(
				"BayLine",
				Vector3.new(bw, 0.12, 0.5),
				slot + Vector3.new(0, 0.1, side * bd / 2),
				P.orange,
				Enum.Material.SmoothPlastic
			)
		end
		local codeZ = if slot.Z < aisle then slot.Z + bd / 2 - 3 else slot.Z - bd / 2 + 3
		local code = decal("BayCode", Vector3.new(6, 0.12, 3), Vector3.new(slot.X - bw / 2 + 5, 0.1, codeZ), P.charcoal)
		local codeGui = Instance.new("SurfaceGui")
		codeGui.Face = Enum.NormalId.Top
		codeGui.CanvasSize = Vector2.new(120, 60)
		codeGui.LightInfluence = 0.5
		codeGui.Parent = code
		local codeText = Instance.new("TextLabel")
		codeText.Size = UDim2.fromScale(1, 1)
		codeText.BackgroundTransparency = 1
		codeText.Font = Enum.Font.GothamBlack
		codeText.TextScaled = true
		codeText.TextColor3 = P.orange
		codeText.Text = `B{i}`
		codeText.Rotation = if slot.Z < aisle then 180 else 0
		codeText.Parent = codeGui
		local pad = box("LandingPad", Vector3.new(0.6, 18, 18), slot, P.charcoal)
		pad.Shape = Enum.PartType.Cylinder
		pad.CFrame = CFrame.new(slot + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90))
		local rim = box("LandingPadRim", Vector3.new(0.4, 18.6, 18.6), slot, P.cyan, Enum.Material.Neon)
		rim.Shape = Enum.PartType.Cylinder
		rim.CFrame = CFrame.new(slot + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, 0, math.rad(90))
		-- hanging lamp: cable, shade, glowing disc and a spotlight down on the ship
		local lampY = 24
		box("LampCable", Vector3.new(0.15, rh - lampY, 0.15), slot + Vector3.new(0, (rh + lampY) / 2, 0), P.charcoal)
		local shade = box(
			"LampShade",
			Vector3.new(5, 1.2, 5),
			slot + Vector3.new(0, lampY, 0),
			P.charcoal:Lerp(P.indigo, 0.4),
			Enum.Material.Metal
		)
		local disc =
			box("LampDisc", Vector3.new(4, 0.2, 4), slot + Vector3.new(0, lampY - 0.65, 0), P.white, Enum.Material.Neon)
		local spot = Instance.new("SpotLight")
		spot.Face = Enum.NormalId.Bottom
		spot.Angle, spot.Range, spot.Brightness = 70, 40, 3
		spot.Color = Color3.fromRGB(235, 240, 255)
		spot.Parent = disc
		shade.CanCollide = false
	end
	-- dim ambient panels between the work lamps
	for x = sx0 + 20, sx1 - 10, 40 do
		for _, z in { z0 + 10, H.shopAisleZ, z1 - 26 } do
			local panel =
				box("ShopPanel", Vector3.new(12, 0.4, 4), Vector3.new(x, rh - 0.2, z), P.white, Enum.Material.Neon)
			local light = Instance.new("PointLight")
			light.Range, light.Brightness, light.Color = 36, 0.9, Color3.fromRGB(200, 215, 255)
			light.Parent = panel
		end
	end
	-- back wall: fuel domes on plinths with an orange band and a steam vent, catwalk in front
	for k = 0, 4 do
		local x = sx0 + 18 + k * ((sx1 - sx0 - 36) / 4)
		local base = Vector3.new(x, 0, z1 - 9)
		box("DomePlinth", Vector3.new(15, 4, 15), base + Vector3.new(0, 2, 0), P.charcoal)
		local dome = box(
			"FuelDome",
			Vector3.one * 14,
			base + Vector3.new(0, 6, 0),
			P.indigo:Lerp(P.white, 0.25),
			Enum.Material.Metal
		)
		dome.Shape = Enum.PartType.Ball
		local band = box("DomeBand", Vector3.new(0.6, 14.4, 14.4), base, P.orange, Enum.Material.SmoothPlastic)
		band.Shape = Enum.PartType.Cylinder
		band.CFrame = CFrame.new(base + Vector3.new(0, 6, 0)) * CFrame.Angles(0, 0, math.rad(90))
		local vent =
			box("DomeVent", Vector3.new(1.4, 2, 1.4), base + Vector3.new(0, 13.6, 0), P.charcoal, Enum.Material.Metal)
		local steam = Instance.new("ParticleEmitter")
		steam.Color = ColorSequence.new(P.white)
		steam.Transparency =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) })
		steam.Size = NumberSequence.new(1, 4)
		steam.Lifetime = NumberRange.new(2, 3)
		steam.Speed = NumberRange.new(3, 5)
		steam.SpreadAngle = Vector2.new(12, 12)
		steam.Rate = 4
		steam.Parent = vent
		local lamp =
			box("VentLight", Vector3.new(0.6, 0.6, 0.6), base + Vector3.new(0, 14.8, 0), P.orange, Enum.Material.Neon)
		lamp:SetAttribute("StyleReward", true)
	end
	box("ShopCatwalk", Vector3.new(sx1 - sx0, 0.8, 5), Vector3.new(scx, 14, z1 - 19), P.charcoal, Enum.Material.Metal)
	box(
		"ShopRail",
		Vector3.new(sx1 - sx0, 0.3, 0.3),
		Vector3.new(scx, 17, z1 - 21.3),
		P.charcoal:Lerp(P.white, 0.3),
		Enum.Material.Metal
	)
	for x = sx0 + 4, sx1 - 2, 6 do
		box(
			"ShopRailPost",
			Vector3.new(0.3, 3, 0.3),
			Vector3.new(x, 15.5, z1 - 21.3),
			P.charcoal:Lerp(P.white, 0.3),
			Enum.Material.Metal
		)
	end
	-- gantry crane: two ceiling rails along the bay and a bridge with a hook
	for _, z in { aisle - 22, aisle + 22 } do
		box(
			"GantryRail",
			Vector3.new(sx1 - sx0, 1.4, 1.4),
			Vector3.new(scx, rh - 1.5, z),
			P.charcoal,
			Enum.Material.Metal
		)
	end
	local bridgeX = scx + 20
	box(
		"GantryBridge",
		Vector3.new(3, 2, 46),
		Vector3.new(bridgeX, rh - 3, aisle),
		P.orange:Lerp(P.charcoal, 0.15),
		Enum.Material.Metal
	)
	box("GantryCable", Vector3.new(0.2, 10, 0.2), Vector3.new(bridgeX, rh - 9, aisle), P.charcoal)
	box(
		"GantryHook",
		Vector3.new(1.6, 1.6, 0.6),
		Vector3.new(bridgeX, rh - 14.5, aisle),
		P.charcoal:Lerp(P.white, 0.3),
		Enum.Material.Metal
	)
	-- cables hanging from the ceiling here and there
	for _, c in { { 40, 120, 18 }, { 78, 156, 14 }, { 142, 160, 20 }, { 110, 200, 16 } } do
		box("Cable", Vector3.new(0.15, c[3], 0.15), Vector3.new(c[1], rh - c[3] / 2, c[2]), P.charcoal)
	end
	-- the shop counter with its terminals (the clerk stands behind it)
	local counter = H.shopCounter
	local ccf = CFrame.lookAt(counter, counter + H.shopCounterFacing) -- front faces the lane
	box("Counter", Vector3.new(16, 3.6, 4), Vector3.zero, P.charcoal).CFrame = ccf * CFrame.new(0, 1.8, 0)
	box("CounterTop", Vector3.new(16.4, 0.4, 4.4), Vector3.zero, P.orange, Enum.Material.SmoothPlastic).CFrame = ccf
		* CFrame.new(0, 3.8, 0)
	local edge = box("CounterEdge", Vector3.new(16.5, 0.2, 0.3), Vector3.zero, gold, Enum.Material.Neon)
	edge.CFrame = ccf * CFrame.new(0, 3.5, -2.2)
	edge:SetAttribute("StyleReward", true) -- a thin orange glow (a whole neon top is a glare)
	for _, sx in { -5, 5 } do
		local at = ccf * CFrame.new(sx, 0, -5)
		terminal("SHIP SHOP", "Hangar", at.Position, (at * CFrame.new(0, 0, -30)).Position, gold)
	end

	planterRow(Vector3.new(sx0, 0, z0 + 3), Vector3.new(sx0, 0, z1 - 3), { 24, 46, 70 })
	zoneSign("SHIP SHOP", CFrame.lookAt(Vector3.new(sx0 + 1, 20, zc + 10), Vector3.new(0, 20, zc + 10)), 30, P.orange)
	zoneSign(
		"SHIP SHOP",
		CFrame.lookAt(Vector3.new((sx0 + sx1) / 2, 22, z0 + 1), Vector3.new((sx0 + sx1) / 2, 22, 0)),
		30,
		P.orange
	)

	-- THE PLAZA (concourse between the deck glass and the back wall): wide lanes, two hologram
	-- centrepieces, kiosks along the side walls, lamp posts, planters and benches, staff walking
	-- around (client: HangarLifeController).
	local hw = w / 2
	local pz0, pz1 = H.glassZ + 2, d / 2 - 2 -- plaza depth
	local pzc = (pz0 + pz1) / 2
	local fzc = (pz0 + H.zoneZ) / 2 -- middle of the race zone (gate, pads, centrepieces, kiosks)
	local CYAN, RED, ORANGE = Config.Palette.cyan, Config.Palette.red, Config.Palette.orange
	-- floor: indigo panels with cyan lane lines (main lane spawn -> gate, cross lane pad to pad)
	decal(
		"PlazaFloor",
		Vector3.new(w - 4, 0.1, pz1 - pz0),
		Vector3.new(0, 0.05, pzc),
		Config.Palette.white,
		Enum.Material.SmoothPlastic
	)
	for _, x in { -12, 12 } do
		decal("LaneLine", Vector3.new(0.6, 0.12, pz1 - pz0 - 6), Vector3.new(x, 0.08, pzc), CYAN, Enum.Material.Neon)
	end
	for _, z in { H.pads[1].Z - 14, H.pads[1].Z + 14 } do
		for _, sx in { -1, 1 } do
			decal(
				"LaneLine",
				Vector3.new(hw - 24, 0.12, 0.6),
				Vector3.new(sx * (12 + (hw - 24) / 2), 0.08, z),
				CYAN,
				Enum.Material.Neon
			)
		end
	end
	-- hologram centrepieces: a planet with orbit rings (left) and the big reward crystal (right)
	local spinning = {}
	local function pedestal(pos: Vector3, trim: Color3)
		local base = box("Pedestal", Vector3.new(3, 22, 22), pos + Vector3.new(0, 1.5, 0), Config.Palette.charcoal)
		base.Shape = Enum.PartType.Cylinder
		base.CFrame = CFrame.new(pos + Vector3.new(0, 1.5, 0)) * CFrame.Angles(0, 0, math.rad(90))
		local ring = box("PedestalTrim", Vector3.new(0.5, 22.8, 22.8), pos, trim, Enum.Material.Neon)
		ring.Shape = Enum.PartType.Cylinder
		ring.CFrame = CFrame.new(pos + Vector3.new(0, 2.6, 0)) * CFrame.Angles(0, 0, math.rad(90))
		return ring
	end
	local planetPos = Vector3.new(-54, 0, fzc + 6)
	pedestal(planetPos, CYAN)
	local planet =
		box("HoloPlanet", Vector3.one * 13, planetPos + Vector3.new(0, 16, 0), CYAN, Enum.Material.ForceField)
	planet.Shape = Enum.PartType.Ball
	planet.Transparency = 0.5
	local core = box(
		"HoloPlanetCore",
		Vector3.one * 9,
		planetPos + Vector3.new(0, 16, 0),
		Config.Palette.indigo,
		Enum.Material.SmoothPlastic
	)
	core.Shape = Enum.PartType.Ball
	for k, tilt in { 20, -35 } do
		-- a ring of short neon segments (a cylinder would be a solid disc), turned as one model
		local orbit = Instance.new("Model")
		orbit.Name = "HoloOrbit"
		local radius = (26 + k * 6) / 2
		for seg = 0, 31 do
			local a = seg / 32 * math.pi * 2
			local piece =
				box("HoloOrbitSeg", Vector3.new(0.35, 0.35, radius * 0.19), Vector3.zero, CYAN, Enum.Material.Neon)
			piece.CFrame = CFrame.new(math.cos(a) * radius, 0, math.sin(a) * radius) * CFrame.Angles(0, -a, 0)
			piece.Parent = orbit
		end
		orbit.WorldPivot = CFrame.new()
		orbit.Parent = folder
		table.insert(
			spinning,
			{ model = orbit, center = planetPos + Vector3.new(0, 16, 0), tilt = math.rad(tilt), speed = 0.3 * k }
		)
		local moon = box("HoloMoon", Vector3.one * 1.6, planetPos, Config.Palette.white, Enum.Material.Neon)
		moon.Shape = Enum.PartType.Ball
		table.insert(spinning, {
			part = moon,
			center = planetPos + Vector3.new(0, 16, 0),
			tilt = math.rad(tilt),
			speed = 0.6 * k,
			radius = (26 + k * 6) / 2,
		})
	end
	local crystalPos = Vector3.new(54, 0, fzc + 6)
	pedestal(crystalPos, ORANGE):SetAttribute("StyleReward", true)
	local crystal = box(
		"HoloCrystal",
		Vector3.new(6, 6, 6),
		crystalPos + Vector3.new(0, 15, 0),
		ORANGE,
		Enum.Material.SmoothPlastic
	)
	local crystalLight = Instance.new("PointLight") -- (big orange neon blooms to yellow: plain orange + a light)
	crystalLight.Color, crystalLight.Range, crystalLight.Brightness = ORANGE, 24, 2
	crystalLight.Parent = crystal
	table.insert(
		spinning,
		{ part = crystal, center = crystalPos + Vector3.new(0, 15, 0), tilt = math.rad(45), speed = 0.8, bob = true }
	)
	terminal("STORE", "Store", crystalPos + Vector3.new(0, 0, -15), crystalPos, ORANGE)
	terminal("GALAXIES", "Galaxies", planetPos + Vector3.new(0, 0, -15), planetPos, CYAN)
	task.spawn(function()
		local t = 0
		while planet.Parent do
			t += task.wait(1 / 20)
			for _, s in spinning do
				if s.radius then
					local a = t * s.speed
					s.part.Position = s.center
						+ CFrame.Angles(s.tilt, 0, 0)
							:VectorToWorldSpace(Vector3.new(math.cos(a), 0, math.sin(a)) * s.radius)
				elseif s.bob then
					s.part.CFrame = CFrame.new(s.center + Vector3.new(0, math.sin(t * 1.5) * 1.2, 0))
						* CFrame.Angles(0, t * s.speed, s.tilt)
						* CFrame.Angles(s.tilt, 0, 0)
				else
					s.model:PivotTo(CFrame.new(s.center) * CFrame.Angles(s.tilt, t * s.speed, 0))
				end
			end
		end
	end)
	-- kiosks along the side walls, each under a big lit sign
	local function kiosk(title: string, opens: string, pos: Vector3, facing: Vector3, color: Color3)
		local back = CFrame.lookAt(pos, Vector3.new(facing.X, pos.Y, facing.Z))
		local kioskBody = box("Kiosk", Vector3.new(14, 10, 4), Vector3.zero, Config.Palette.charcoal)
		kioskBody.CFrame = back * CFrame.new(0, 5, 4)
		local trimTop = box("KioskTrim", Vector3.new(14.2, 0.5, 4.2), Vector3.zero, color, Enum.Material.Neon)
		trimTop.CFrame = back * CFrame.new(0, 10.2, 4)
		local board = box("KioskSign", Vector3.new(16, 4, 0.6), Vector3.zero, Config.Palette.charcoal)
		board.CFrame = back * CFrame.new(0, 13, 4)
		sign(board, Enum.NormalId.Front, title, color)
		terminal(title, opens, (back * CFrame.new(0, 0, -1)).Position, facing, color)
	end
	local leftX, rightX = -hw + 8, hw - 8
	kiosk("TROPHIES", "Trophies", Vector3.new(leftX, 0, fzc - 22), Vector3.new(0, 0, fzc - 22), ORANGE)
	kiosk("UPGRADES", "Upgrades", Vector3.new(leftX, 0, fzc + 22), Vector3.new(0, 0, fzc + 22), CYAN)
	kiosk("HANGAR", "Hangar", Vector3.new(rightX, 0, fzc - 22), Vector3.new(0, 0, fzc - 22), RED)
	kiosk("CUSTOMIZE", "Customize", Vector3.new(rightX, 0, fzc + 22), Vector3.new(0, 0, fzc + 22), CYAN)
	-- lamp posts along the main lane, planters and benches around the centrepieces
	for z = pz0 + 10, pz1 - 6, 22 do
		for _, sx in { -1, 1 } do
			local pos = Vector3.new(sx * 18, 0, z)
			box("LampPost", Vector3.new(0.8, 10, 0.8), pos + Vector3.new(0, 5, 0), Config.Palette.charcoal)
			local lamp =
				box("Lamp", Vector3.new(2.4, 0.6, 2.4), pos + Vector3.new(0, 10.2, 0), CYAN, Enum.Material.Neon)
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Brightness = CYAN, 16, 1
			light.Parent = lamp
		end
	end
	for _, pos in { planetPos, crystalPos } do
		for k = 0, 3 do
			local a = k / 4 * math.pi * 2 + math.pi / 4
			local at = pos + Vector3.new(math.cos(a) * 19, 0, math.sin(a) * 19)
			box("Planter", Vector3.new(5, 2.4, 5), at + Vector3.new(0, 1.2, 0), Config.Palette.charcoal)
			local bush = box(
				"PlanterBush",
				Vector3.new(4, 3, 4),
				at + Vector3.new(0, 3.6, 0),
				CYAN:Lerp(Config.Palette.indigo, 0.5),
				Enum.Material.SmoothPlastic
			)
			bush.Shape = Enum.PartType.Ball
			local benchCf = CFrame.lookAt(pos + Vector3.new(math.cos(a + 0.8) * 17, 0, math.sin(a + 0.8) * 17), pos)
			local seat = box("Bench", Vector3.new(7, 1, 2.4), Vector3.zero, Config.Palette.white)
			seat.CFrame = benchCf * CFrame.new(0, 1.6, 0)
			local benchBack = box("BenchBack", Vector3.new(7, 2, 0.5), Vector3.zero, Config.Palette.white)
			benchBack.CFrame = benchCf * CFrame.new(0, 2.8, 1.2)
		end
	end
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
	self:_buildRooms(folder)
	folder.Parent = workspace

	-- Sky seen through the bay door: the free Milky Way galaxy (skyboxes need daytime lighting:
	-- ClockTime 14 in the project file; at night Roblox dims them to almost black)
	-- (the sky, lighting and post-processing are set by the client: src/client/Atmosphere.luau)
end

return LobbyService
