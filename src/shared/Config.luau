-- All tuning for Asteroid Rush. Server and client both read it.

local Config = {}

Config.GameName = "ASTEROID RUSH"
-- Menu mode (branch menu-ui): no walkable lobby. Players stay on a full-screen main menu with their
-- ship in the launch bay behind it; the hangar shell is only kept for the garage and the race show.
Config.MenuMode = true

-- The strict palette (ART_DIRECTION.md): every visible colour is one of these or a tint of one.
Config.Palette = {
	indigo = Color3.fromRGB(38, 38, 110), -- #26266E background, space, fog
	red = Color3.fromRGB(255, 42, 42), -- #FF2A2A primary accent, player ship, danger
	cyan = Color3.fromRGB(63, 224, 240), -- #3FE0F0 secondary accent, neon, boost
	orange = Color3.fromRGB(255, 165, 31), -- #FFA51F rewards, currency, progress
	charcoal = Color3.fromRGB(30, 31, 38), -- #1E1F26 panels, trim, structures
	white = Color3.fromRGB(244, 246, 250), -- #F4F6FA text, decals
}

-- Ships (hangar). The game never speeds up: maxSpeed is the ship's constant cruise speed, reached
-- ~2 s after launch (speed = launch speed, accel = studs/s gained per second during that ramp);
-- difficulty comes from the asteroid patterns (Config.Biomes),
-- handling: sideways studs/s, shields: hits survived per run.
Config.Ships = {
	{
		id = "Scout",
		name = "Scout",
		price = 0,
		speed = 70,
		maxSpeed = 140,
		accel = 40,
		handling = 48,
		shields = 0,
		color = Color3.fromRGB(255, 42, 42), -- the hero ship: racing red (ART_DIRECTION.md)
		glow = Color3.fromRGB(63, 224, 240),
	},
	{
		id = "Dart",
		name = "Dart",
		price = 2500,
		speed = 78,
		maxSpeed = 155,
		accel = 45,
		handling = 56,
		shields = 0,
		color = Color3.fromRGB(244, 246, 250),
		glow = Color3.fromRGB(63, 224, 240),
	},
	{
		id = "Blaze",
		base = "Dart", -- built on the Dart's model
		name = "Blaze",
		price = 6000,
		speed = 82,
		maxSpeed = 162,
		accel = 48,
		handling = 60,
		shields = 0,
		color = Color3.fromRGB(255, 165, 31),
		glow = Color3.fromRGB(255, 120, 20),
	},
	{
		id = "Viper",
		name = "Viper",
		price = 10000,
		speed = 85,
		maxSpeed = 170,
		accel = 50,
		handling = 64,
		shields = 1,
		color = Color3.fromRGB(63, 224, 240),
		glow = Color3.fromRGB(244, 246, 250),
	},
	{
		id = "Specter",
		base = "Phantom", -- built on the Phantom's model
		name = "Specter",
		price = 25000,
		speed = 90,
		maxSpeed = 178,
		accel = 52,
		handling = 70,
		shields = 1,
		color = Color3.fromRGB(225, 235, 245),
		glow = Color3.fromRGB(90, 230, 255),
	},
	{
		id = "Phantom",
		name = "Phantom",
		price = 40000,
		speed = 92,
		maxSpeed = 185,
		accel = 55,
		handling = 74,
		shields = 1,
		color = Color3.fromRGB(30, 31, 38),
		glow = Color3.fromRGB(255, 42, 42),
	},
	{
		id = "Titan",
		base = "Nova", -- built on the Nova's model
		name = "Titan",
		price = 90000,
		speed = 96,
		maxSpeed = 190,
		accel = 56,
		handling = 80,
		shields = 3,
		color = Color3.fromRGB(160, 28, 36),
		glow = Color3.fromRGB(255, 165, 31),
	},
	{
		id = "Nova",
		name = "Nova",
		price = 150000,
		speed = 100,
		maxSpeed = 200,
		accel = 60,
		handling = 88,
		shields = 2,
		color = Color3.fromRGB(80, 78, 170),
		glow = Color3.fromRGB(255, 165, 31),
	},
}

function Config.ship(id: string?)
	for _, ship in Config.Ships do
		if ship.id == id then
			return ship
		end
	end
	return Config.Ships[1]
end

-- Game modes: multiply the ship's speeds, the asteroid density and the credits earned.
-- Each mode keeps its own best distance.
Config.Modes = {
	{
		id = "Zen",
		name = "ZEN",
		icon = "●",
		-- calm: slow, sparse, no comets / lasers / black holes / giants, difficulty never climbs past
		-- biome 1, soft music
		speed = 0.5,
		accel = 0.35,
		rocks = 0.45,
		credits = 0.4,
		calm = true,
		color = Color3.fromRGB(110, 200, 255),
	},
	{
		id = "Classic",
		name = "CLASSIC",
		icon = "▲",
		speed = 1,
		accel = 1,
		rocks = 1,
		credits = 1,
		color = Color3.fromRGB(90, 220, 130),
	},
	{
		id = "Hardcore",
		name = "HARDCORE",
		icon = "X",
		speed = 1.35,
		accel = 1.6,
		rocks = 1.25,
		credits = 2,
		color = Color3.fromRGB(255, 80, 80),
	},
}

function Config.mode(id: string?)
	for _, mode in Config.Modes do
		if mode.id == id then
			return mode
		end
	end
	return Config.Modes[2]
end

-- Engine trail colours (cosmetic, bought in the hangar). Several colours = gradient.
Config.Trails = {
	{ id = "Default", name = "Stock", price = 0 },
	{
		id = "Galaxy",
		name = "Galaxy",
		price = 0,
		pass = "GalaxyTrail", -- only with this game pass
		colors = { Color3.fromRGB(120, 60, 255), Color3.fromRGB(255, 80, 200), Color3.fromRGB(80, 220, 255) },
	},
	{
		id = "Fire",
		name = "Fire",
		price = 3000,
		colors = { Color3.fromRGB(255, 230, 90), Color3.fromRGB(255, 80, 20) },
	},
	{
		id = "Ice",
		name = "Ice",
		price = 3000,
		colors = { Color3.fromRGB(230, 250, 255), Color3.fromRGB(80, 180, 255) },
	},
	{
		id = "Toxic",
		name = "Toxic",
		price = 6000,
		colors = { Color3.fromRGB(190, 255, 80), Color3.fromRGB(40, 200, 60) },
	},
	{
		id = "Gold",
		name = "Gold",
		price = 15000,
		colors = { Color3.fromRGB(255, 245, 170), Color3.fromRGB(240, 180, 40) },
	},
	{
		id = "Rainbow",
		name = "Rainbow",
		price = 40000,
		colors = {
			Color3.fromRGB(255, 60, 60),
			Color3.fromRGB(255, 200, 40),
			Color3.fromRGB(60, 230, 90),
			Color3.fromRGB(60, 160, 255),
			Color3.fromRGB(200, 80, 255),
		},
	},
}

function Config.trail(id: string?)
	for _, trail in Config.Trails do
		if trail.id == id then
			return trail
		end
	end
	return Config.Trails[1]
end

-- Player level: XP per run = distance / xpPerStuds + crystals * xpPerCrystal + best combo * xpPerCombo
Config.Levels = {
	xpPerStuds = 10,
	xpPerCrystal = 2,
	xpPerCombo = 3,
	rewardPerLevel = 150, -- credits for reaching level L = L * rewardPerLevel
}

-- XP needed to go from `level` to `level + 1`
function Config.xpForLevel(level: number): number
	return math.floor(100 * level ^ 1.4)
end

-- Robux store. ids stay 0 until the passes / products are created in Creator Hub; the store
-- shows "Coming soon" for those.
Config.Monetization = {
	-- (`robux`: the planned price, shown until the real one loads once the pass exists)
	passes = {
		{
			key = "DoubleCredits",
			id = 0,
			robux = 299,
			name = "x2 Credits",
			desc = "Double credits from every run, forever",
		},
		{ key = "VIP", id = 0, robux = 199, name = "VIP", desc = "+1 shield every run and a VIP tag" },
		{
			key = "GalaxyTrail",
			id = 0,
			robux = 149,
			name = "Galaxy Trail",
			desc = "Exclusive animated galaxy engine trail",
		},
		{
			key = "PlanetsGalaxy",
			id = 0,
			robux = 99,
			name = "Planets Galaxy",
			desc = "Unlocks the Planets galaxy right away",
		},
	},
	-- developer products (Robux, repeatable). `robux` is the price shown until the real one loads
	-- from MarketplaceService; a pack can also grant an asteroid style and / or a skybox.
	products = {
		{
			key = "StarterPack",
			id = 0,
			name = "Starter Pack",
			robux = 99,
			credits = 15000,
			rockStyle = "Magma",
			galaxy = "Nebula",
			desc = "15,000 credits + Magma asteroids + Nebula sky",
			best = true,
		},
		{ key = "Credits5k", id = 0, name = "5,000 Credits", robux = 49, credits = 5000 },
		{ key = "Credits25k", id = 0, name = "25,000 Credits", robux = 199, credits = 25000 },
		{ key = "Credits100k", id = 0, name = "100,000 Credits", robux = 599, credits = 100000 },
		{ key = "Credits300k", id = 0, name = "300,000 Credits", robux = 1499, credits = 300000 },
	},
}

-- Asteroid styles (SHOP > ASTEROIDS): how the rocks of your races look (client side, cosmetic).
-- Classic keeps each zone's own rock colour; the others recolour every rock (and its facets).
--   glow : the second facet of a cluster glows in this colour (neon)
Config.AsteroidStyles = {
	{ id = "Classic", name = "Classic", price = 0, desc = "The zone colours" },
	{
		id = "Glacier",
		name = "Glacier",
		price = 8000,
		color = Color3.fromRGB(170, 220, 245),
		material = Enum.Material.Glacier,
		shape = "cut", -- (RockMesh: the kind of asteroid shape)
		fx = "frost",
		reflectance = 0.15,
		desc = "Frozen blue ice in a cold mist",
	},
	{
		id = "Magma",
		name = "Magma",
		price = 15000,
		color = Color3.fromRGB(255, 110, 40), -- (the cracks: the rock between them stays black)
		material = Enum.Material.CrackedLava,
		glow = Color3.fromRGB(255, 120, 30),
		fx = "lava",
		desc = "Glowing cracks, dripping lava",
	},
	{
		id = "GoldRush",
		name = "Gold Rush",
		price = 25000,
		color = Color3.fromRGB(232, 182, 62),
		material = Enum.Material.Foil, -- (a hammered nugget)
		fx = "gold",
		reflectance = 0.2,
		desc = "Polished gold that catches the light",
	},
	{
		id = "Crystal",
		name = "Crystal",
		price = 40000,
		color = Color3.fromRGB(225, 175, 255),
		material = Enum.Material.Glass,
		glow = Color3.fromRGB(110, 230, 255),
		fx = "crystal",
		reflectance = 0.3,
		transparency = 0.3,
		shape = "cut",
		desc = "See-through gems with cyan hearts",
	},
	{
		id = "Candy",
		name = "Candy",
		price = 60000,
		color = Color3.fromRGB(255, 150, 200),
		material = Enum.Material.SmoothPlastic,
		glow = Color3.fromRGB(255, 255, 255),
		fx = "candy",
		shape = "blob",
		desc = "Soft jelly sweets that squish",
	},
}

function Config.asteroidStyle(id: string?)
	for _, style in Config.AsteroidStyles do
		if style.id == id then
			return style
		end
	end
	return Config.AsteroidStyles[1]
end

-- Achievements: stat (from the profile's lifetime stats) must reach target; paid once
Config.Achievements = {
	{
		id = "FirstFlight",
		name = "First Flight",
		stat = "runs",
		target = 1,
		reward = 100,
		desc = "Play your first run",
	},
	{
		id = "Kilometer",
		name = "Kilometer",
		stat = "bestDistance",
		target = 1000,
		reward = 300,
		desc = "Fly 1,000 m in one run",
	},
	{
		id = "DeepSpace",
		name = "Deep Space",
		stat = "bestDistance",
		target = 5000,
		reward = 2000,
		desc = "Fly 5,000 m in one run",
	},
	{
		id = "Marathon",
		name = "Marathon",
		stat = "totalDistance",
		target = 25000,
		reward = 1000,
		desc = "Fly 25,000 m in total",
	},
	{
		id = "CrystalHunter",
		name = "Crystal Hunter",
		stat = "totalCrystals",
		target = 100,
		reward = 500,
		desc = "Collect 100 crystals",
	},
	{
		id = "ComboKing",
		name = "Combo King",
		stat = "bestCombo",
		target = 15,
		reward = 800,
		desc = "Reach a x15 combo",
	},
	{ id = "ComboGod", name = "Combo God", stat = "bestCombo", target = 40, reward = 3000, desc = "Reach a x40 combo" },
	{
		id = "PowerPlayer",
		name = "Power Player",
		stat = "totalPowerups",
		target = 25,
		reward = 600,
		desc = "Grab 25 power-ups",
	},
	{
		id = "Champion",
		name = "Champion",
		stat = "wins",
		target = 10,
		reward = 2500,
		desc = "Win 10 races",
	},
	{ id = "Collector", name = "Collector", stat = "shipsOwned", target = 3, reward = 1500, desc = "Own 3 ships" },
	{
		id = "FleetAdmiral",
		name = "Fleet Admiral",
		stat = "shipsOwned",
		target = 5,
		reward = 10000,
		desc = "Own every ship",
	},
	{ id = "Veteran", name = "Veteran", stat = "runs", target = 50, reward = 2000, desc = "Play 50 runs" },
}

-- Galaxies: the skybox of a run (chosen on the menu / launch pad). Unlock with credits (`price`),
-- a Robux game pass (`pass` = key in Config.Monetization.passes), or either when both are set.
-- price = 0 and no pass: free. Sky images come from free Creator Store skyboxes.
local function sky(prefix: string, b: number, d: number, f: number, l: number, r: number, u: number)
	return { Bk = prefix .. b, Dn = prefix .. d, Ft = prefix .. f, Lf = prefix .. l, Rt = prefix .. r, Up = prefix .. u }
end
Config.Galaxies = {
	{
		-- the house style (ART_DIRECTION.md): flat indigo gradient, crisp stars, faint low-poly shards
		id = "Indigo",
		name = "Indigo Void",
		price = 0,
		fog = Color3.fromRGB(52, 50, 140),
		sky = {
			Bk = "rbxassetid://108326793923304",
			Ft = "rbxassetid://101969638450888",
			Lf = "rbxassetid://105170249161925",
			Rt = "rbxassetid://124160831290583",
			Up = "rbxassetid://97818450221524",
			Dn = "rbxassetid://107728467772455",
		},
	},
	{
		id = "MilkyWay",
		name = "Milky Way",
		price = 0,
		fog = Color3.fromRGB(10, 10, 20),
		sky = sky("rbxassetid://", 15146674442, 15146673704, 15146672849, 15146672013, 15146671172, 15146670489),
	},
	{
		id = "DeepSpace",
		name = "Deep Space",
		price = 5000,
		fog = Color3.fromRGB(5, 5, 12),
		sky = sky("rbxassetid://", 2248709239, 2248709239, 2248709239, 2248709239, 2248709239, 2248709239),
	},
	{
		id = "Nebula",
		name = "Nebula",
		price = 15000,
		fog = Color3.fromRGB(25, 10, 35),
		sky = sky("rbxassetid://", 4973732129, 4973732693, 4973736001, 4973737338, 4973739843, 4973740262),
	},
	{
		id = "PurpleGalaxy",
		name = "Purple Galaxy",
		price = 30000,
		fog = Color3.fromRGB(30, 10, 45),
		sky = sky(
			"rbxassetid://",
			99468191699832,
			121098906941255,
			106290292308760,
			102557334804626,
			97361097874537,
			138727520721658
		),
	},
	-- the circuit skies (one strong colour each: blue, green, red), also sold for the mothership
	{
		id = "BlueNebula",
		name = "Blue Nebula",
		price = 10000,
		fog = Color3.fromRGB(14, 30, 90),
		sky = sky(
			"rbxassetid://",
			135908594667929,
			139584143501514,
			92947876187368,
			72493016739936,
			81731245279712,
			88174897344210
		),
	},
	{
		id = "GreenNebula",
		name = "Green Nebula",
		price = 20000,
		fog = Color3.fromRGB(8, 60, 36),
		sky = sky(
			"rbxassetid://",
			76948125119932,
			117865148129754,
			77181996912050,
			130317898320211,
			105669495538162,
			128363212769327
		),
	},
	{
		id = "RedInferno",
		name = "Red Inferno",
		price = 50000,
		fog = Color3.fromRGB(90, 12, 8),
		sky = sky(
			"rbxassetid://",
			136149603528111,
			74002901302689,
			135270030298862,
			77841693246314,
			126049982712804,
			76131365430373
		),
	},
	{
		id = "Planets",
		name = "Planets",
		price = 100000,
		pass = "PlanetsGalaxy", -- also unlocked by this game pass
		fog = Color3.fromRGB(10, 15, 30),
		sky = sky("rbxassetid://", 5717867489, 5717867489, 5717867489, 5717867489, 5717867489, 5717867489),
	},
}

function Config.galaxy(id: string?)
	for _, galaxy in Config.Galaxies do
		if galaxy.id == id then
			return galaxy
		end
	end
	return Config.Galaxies[1]
end

-- Mothership hangar (the lobby). Layout shared by the server (builds it) and the client (cutscenes).
-- The bay door is the open front wall (-Z) looking out into space.
Config.Hangar = {
	size = Vector3.new(360, 60, 410), -- inside the walls, floor at y = 0, centred on x = 0, z = 0
	bayWidth = 120,
	bayHeight = 44,
	spawn = Vector3.new(0, 0.5, 186), -- where you spawn, facing the two rooms' doors and signs
	menuSquare = Vector3.new(0, 0.5, 49), -- stand on it to open the menu (the RACE gate)
	displayPad = Vector3.new(38, 0, 4), -- your current ship is parked here (on the deck)
	railStart = Vector3.new(0, 4, -20), -- launch rail toward the bay door
	crewDoor = Vector3.new(176, 0, -10), -- the maintenance crew comes out of here (deck side)
	padY = 0.3,
	pads = { Vector3.new(-140, 0, 42), Vector3.new(-100, 0, 42), Vector3.new(100, 0, 42), Vector3.new(140, 0, 42) },
	-- Layout, walking from the spawn toward the deck glass (z = glassZ):
	--   spawn plaza  z > roomFrontZ: you spawn facing the two rooms' fronts and their signs
	--   two rooms    zoneZ < z < roomFrontZ: Pilot Lounge (x < -laneHalf), Ship Shop (x > laneHalf),
	--                with the main lane between them
	--   race zone    z < zoneZ: RACE gate on the lane, squad pads, two centrepieces, kiosks
	glassZ = 26,
	zoneZ = 70,
	roomFrontZ = 145, -- (41 studs ahead of the spawn: both front doors and signs are in view)
	roomDoorX = 48, -- the rooms' front doors (and signs) sit right next to the lane
	roomHeight = 24,
	laneHalf = 30,
	-- Pilot Lounge furniture (shared by the server's build and the client's crew placement)
	lounge = {
		barX0 = -152,
		barX1 = -104,
		barZ = 78, -- bar counter (the bartender behind it, stools in front)
		seatA = Vector3.new(-146, 0, 116), -- two seating areas (couches around a table)
		seatB = Vector3.new(-72, 0, 116),
		pool = Vector3.new(-108, 0, 100),
		snack = Vector3.new(-58, 0, 86),
		tvZ = 108, -- TV wall on the outer side wall
		arcadeZ = 139, -- arcade cabinets along the front wall, facing in
	},
	-- Ship Shop: a working hangar bay. An aisle runs straight in from the front door (x = shopAisleX);
	-- the bays are in four columns to its right, ships nosed toward the aisle; the clerk's counter
	-- faces the door at the far end of the aisle.
	shopAisleX = 48,
	showroom = {
		Vector3.new(76, 0, 125),
		Vector3.new(105, 0, 125),
		Vector3.new(134, 0, 125),
		Vector3.new(163, 0, 125),
		Vector3.new(76, 0, 86),
		Vector3.new(105, 0, 86),
		Vector3.new(134, 0, 86),
		Vector3.new(163, 0, 86),
	},
	shopCounter = Vector3.new(48, 0, 78),
	shopCounterFacing = Vector3.new(0, 0, 1), -- the clerk looks at the front door
	shipScale = 4, -- ships look bigger parked in the hangar than in flight
}

-- Circuits: battle-royale races to a finish line, easiest to hardest. A crash eliminates you;
-- first across the line wins. `trophies` = trophies needed to unlock. The asteroid field along a
-- circuit follows the biome difficulty curve from biome `from` to biome `to` (0-based, fractional).
Config.Circuits = {
	{
		id = "Rookie",
		-- each circuit has its own sky, fog and colour grade (races and the pre-race show), one clear
		-- colour each: Rookie blue, Comet green, Nebula purple, Inferno red
		galaxy = "BlueNebula",
		fog = Color3.fromRGB(26, 56, 190),
		tint = Color3.fromRGB(196, 214, 255),
		shape = "Oval", -- Track.Shapes
		laps = 4,
		name = "Rookie Belt",
		icon = "●",
		length = 8000, -- (keep length / laps a multiple of 4: Track samples every 4 studs)
		from = 0,
		to = 0.8,
		trophies = 0,
		credits = 300,
		color = Color3.fromRGB(80, 170, 255),
	},
	{
		id = "Comet",
		galaxy = "GreenNebula",
		fog = Color3.fromRGB(16, 120, 58),
		tint = Color3.fromRGB(190, 255, 200),
		shape = "Eight", -- Track.Shapes
		laps = 3, -- (long laps: a figure-8 needs room for wide turns)
		name = "Comet Alley",
		icon = "●",
		length = 12720,
		from = 0.5,
		to = 1.7,
		trophies = 40,
		credits = 700,
		color = Color3.fromRGB(90, 220, 130),
	},
	{
		id = "Nebula",
		galaxy = "PurpleGalaxy",
		fog = Color3.fromRGB(120, 26, 160),
		tint = Color3.fromRGB(236, 190, 255),
		shape = "Corkscrew", -- Track.Shapes
		laps = 5,
		name = "Nebula Gauntlet",
		icon = "●",
		length = 11700,
		from = 1.2,
		to = 2.6,
		trophies = 120,
		credits = 1400,
		color = Color3.fromRGB(180, 110, 255),
	},
	{
		id = "Inferno",
		galaxy = "RedInferno",
		fog = Color3.fromRGB(160, 28, 16),
		tint = Color3.fromRGB(255, 180, 165),
		shape = "Hairpin", -- Track.Shapes
		laps = 4,
		name = "Inferno Rush",
		icon = "●",
		length = 11040,
		from = 2,
		to = 3.6,
		trophies = 250,
		credits = 2500,
		color = Color3.fromRGB(255, 90, 70),
	},
}

function Config.circuit(id: string?)
	for _, circuit in Config.Circuits do
		if circuit.id == id then
			return circuit
		end
	end
	return Config.Circuits[1]
end

-- Where a point of a circuit sits on the biome difficulty curve (in "field" studs)
function Config.circuitFieldZ(circuit, z: number): number
	local k = math.clamp(z / circuit.length, 0, 1)
	return (circuit.from + (circuit.to - circuit.from) * k) * Config.Run.zoneLength
end

Config.Race = {
	racers = 12, -- bots fill every race up to this many racers
	version = 2, -- bump when circuit lengths change: saved best times are then cleared
	queueSeconds = 12, -- matchmaking wait for real players (3 in Studio); starts early when full
	launchDelay = 2.8, -- the launch cutscene before everyone starts flying
	introSeconds = 9, -- the pre-race show aboard the mothership (presenter, grid, countdown)
	trainingIntroSeconds = 5,
	-- trophies by finishing place (1st, 2nd, ...); eliminated racers get `eliminated`
	trophies = { 15, 12, 10, 8, 6, 5, 4, 3, 2, 1, 1, 1 },
	eliminated = 0,
	winCredits = 1, -- x the circuit's `credits` for 1st, half for 2nd and 3rd
	botSpeed = { 105, 150 }, -- cruise speeds (Scout 140, Nova 200; boosting goes faster)
	packSpread = 700, -- studs: bots spread out this far around the leading player...
	packBoost = 1.6, -- ...and fly up to this much faster to catch up (a boosting player does x1.5)
	botCrash = { Rookie = 1.2, Comet = 1.5, Nebula = 2.5, Inferno = 3.5 }, -- average crashes per bot per race
	-- respawns (Mario Kart style): a crash costs `respawnCooldown` seconds, then you fly on from where
	-- you crashed. In team races you only come back if a teammate is still flying at that moment.
	-- (free-for-all: no stop, the ship explodes and flies on as a slow ghost for that long)
	respawnCooldown = 3,
	respawnInvulnerable = 2,
	finishGrace = 45, -- after the first racer crosses the line, the others have this long (then DNF)
	botsGrace = 4, -- once every real player is done, the result shows after this long (no waiting for bots)
	-- team races (launch-pad squads): squads race as teams; bot teams fill the rest
	teamRacers = 8,
	points = { 15, 12, 10, 8, 7, 6, 5, 4, 3, 2, 1, 1 }, -- by finishing place, summed per team
	teamTrophies = { 12, 6, 3, 2 }, -- by team place
	teams = {
		{ name = "Nova", color = Color3.fromRGB(255, 90, 80) },
		{ name = "Comet", color = Color3.fromRGB(80, 170, 255) },
		{ name = "Pulsar", color = Color3.fromRGB(255, 205, 60) },
		{ name = "Quasar", color = Color3.fromRGB(110, 220, 120) },
	},
	botNames = {
		"StarDash",
		"NovaKid",
		"Comet_Cat",
		"OrbitAce",
		"PixelPilot",
		"MeteorMax",
		"LunaLoop",
		"ZeroG",
		"AstroBean",
		"QuasarQ",
		"VoidRider",
		"SkyRook",
		"TurboTara",
		"IonIvy",
		"DriftDuke",
		"RocketRen",
	},
}

-- Customization (hangar): paint jobs recolour any ship (color = body, glow = engine/lights,
-- finish = "gloss" (default for paints), "chrome", "gold" or "matte": smooth, clean surfaces with
-- reflectance, no texture); decorations add parts on top of the ship's own model (several at once).
Config.Paints = {
	{ id = "Factory", name = "Factory", price = 0 }, -- the ship's own colours
	{
		id = "Crimson",
		name = "Crimson",
		price = 1500,
		color = Color3.fromRGB(200, 30, 45),
		glow = Color3.fromRGB(255, 120, 60),
	},
	{
		id = "Arctic",
		name = "Arctic",
		price = 1500,
		color = Color3.fromRGB(235, 245, 255),
		glow = Color3.fromRGB(120, 220, 255),
	},
	{
		id = "Toxic",
		name = "Toxic",
		price = 3000,
		color = Color3.fromRGB(120, 230, 40),
		glow = Color3.fromRGB(220, 255, 60),
	},
	{
		id = "Midnight",
		name = "Midnight",
		price = 3000,
		color = Color3.fromRGB(28, 28, 70),
		glow = Color3.fromRGB(90, 130, 255),
	},
	{
		id = "Sunset",
		name = "Sunset",
		price = 5000,
		color = Color3.fromRGB(255, 110, 60),
		glow = Color3.fromRGB(255, 60, 170),
	},
	{
		id = "Chrome",
		name = "Chrome",
		price = 12000,
		color = Color3.fromRGB(215, 220, 230),
		glow = Color3.fromRGB(255, 255, 255),
		finish = "chrome",
	},
	{
		id = "Gold",
		name = "Gold",
		price = 25000,
		color = Color3.fromRGB(255, 195, 40),
		glow = Color3.fromRGB(255, 240, 160),
		finish = "gold",
	},
	{
		id = "Pearl",
		name = "Pearl",
		price = 8000,
		color = Color3.fromRGB(245, 240, 235),
		glow = Color3.fromRGB(255, 170, 220),
		finish = "chrome",
	},
	{
		id = "Carbon",
		name = "Carbon",
		price = 8000,
		color = Color3.fromRGB(38, 40, 46),
		glow = Color3.fromRGB(255, 70, 70),
		finish = "matte",
	},
}
-- surface finishes for paint jobs: clean and polished (reflectance), never textured
Config.PaintFinishes = {
	gloss = { material = Enum.Material.SmoothPlastic, reflectance = 0.12 },
	chrome = { material = Enum.Material.SmoothPlastic, reflectance = 0.5 },
	gold = { material = Enum.Material.SmoothPlastic, reflectance = 0.35 },
	matte = { material = Enum.Material.SmoothPlastic, reflectance = 0 },
}
Config.Decors = {
	{ id = "None", name = "None", icon = "", price = 0 },
	{ id = "Stripes", name = "Racing Stripes", icon = "●", price = 1000 },
	{ id = "Antennas", name = "Antennas", icon = "●", price = 1500 },
	{ id = "Spoiler", name = "Spoiler", icon = "●", price = 2000 },
	{ id = "WingLights", name = "Wing Lights", icon = "●", price = 2500 },
	{ id = "Flames", name = "Engine Flames", icon = "▲", price = 6000 },
	{ id = "Halo", name = "Halo", icon = "●", price = 8000 },
	-- sponsor decals (invented brands, see Shared/Ads)
	{ id = "Decal_NovaCola", name = "Nova Cola decal", icon = "", price = 1200 },
	{ id = "Decal_Hyperion", name = "Hyperion decal", icon = "", price = 1200 },
	{ id = "Decal_Quasar", name = "Quasar decal", icon = "", price = 1200 },
	{ id = "Decal_ZeroG", name = "Zero-G decal", icon = "", price = 1200 },
}

-- Modular building (hangar BUILD tab): parts snapped onto the ship, saved per ship. Positions are
-- in the ship's own space (studs, unscaled), on a `BuildGrid` grid, inside +-BuildReach.
Config.BuildParts = {
	{ id = "Block", name = "Hull block", size = Vector3.new(1, 1, 1), material = "Metal" },
	{ id = "Plate", name = "Wing plate", size = Vector3.new(2, 0.2, 1.5), material = "Metal" },
	{ id = "Fin", name = "Fin", size = Vector3.new(0.15, 1.2, 1.2), material = "Metal" },
	{
		id = "Cockpit",
		name = "Cockpit",
		size = Vector3.new(1, 0.6, 1.2),
		material = "Glass",
		fixedColor = Color3.fromRGB(70, 150, 230),
	},
	{ id = "Thruster", name = "Thruster", size = Vector3.new(0.8, 0.8, 1.2), material = "Metal", thruster = true },
	{ id = "Seat", name = "Seat", size = Vector3.new(0.8, 0.9, 0.8), material = "Fabric", seat = true },
	{ id = "Light", name = "Light", size = Vector3.new(0.4, 0.4, 0.4), material = "Neon", shape = "Ball" },
}
Config.BuildColors = {
	Color3.fromRGB(235, 235, 240),
	Color3.fromRGB(40, 42, 50),
	Color3.fromRGB(220, 50, 50),
	Color3.fromRGB(255, 150, 40),
	Color3.fromRGB(255, 215, 60),
	Color3.fromRGB(80, 200, 110),
	Color3.fromRGB(70, 150, 255),
	Color3.fromRGB(170, 90, 240),
}
Config.BuildMax = 30
Config.BuildGrid = 0.25
Config.BuildReach = 6

function Config.buildPart(id: string?)
	for _, p in Config.BuildParts do
		if p.id == id then
			return p
		end
	end
	return nil
end

local function byId(list, id: string?)
	for _, item in list do
		if item.id == id then
			return item
		end
	end
	return list[1]
end
function Config.paint(id: string?)
	return byId(Config.Paints, id)
end
function Config.decor(id: string?)
	return byId(Config.Decors, id)
end

-- Sound effects (Creator Store ids)
Config.Sounds = {
	engine = "rbxassetid://9119806932", -- ProSoundEffects synth drone, looped, pitch rises with speed
	whoosh = "rbxassetid://91984338716669", -- near miss
	crystal = "rbxassetid://17669542615", -- pickup pop
	powerup = "rbxassetid://112485797063762", -- level-up chime
	boom = "rbxassetid://139900006476219", -- large explosion
	coinBag = "rbxassetid://135483737426662", -- crystal reaches the wallet
	musicMenu = "rbxassetid://91422592103743", -- "Beyond the Atmosphere"
	musicRun = "rbxassetid://94656993383756", -- "Starlight Run"
	beep = "rbxassetid://9117060347", -- ProSoundEffects "NASA transmission beep" (countdown; GO = higher pitch)
	crowdCheer = "rbxassetid://9112779173", -- ProSoundEffects huge crowd cheering loop
	crowdGasp = "rbxassetid://88495424108255", -- crowd gasp (crash in front of the stands)
	-- electric-guitar layer over the race music (APM "Leaving Everything Behind": dirty electric
	-- guitars), faded in for the final stretch and while boosting
	musicGuitar = "rbxassetid://9042138718",
	voiceBlip = "rbxassetid://9117060347", -- gibberish voices: one blip per syllable, random pitch
}

-- The run happens far above the lobby, flying toward -Z
Config.Run = {
	origin = Vector3.new(40000, 120, 0), -- far from the lobby, low enough for the Atmosphere (it thins with altitude)
	halfWidth = 55, -- (density reference area around the flight line)
	halfHeight = 32,
	tubeX = 80, -- races: the track is a tube this wide / tall around the circuit's line
	tubeY = 50,
	tubeCushion = 12, -- outward speed fades to zero over the last studs before a tube wall
	markerSpacing = 160, -- tube corner markers along the track
	checkpoints = 4, -- checkpoint arches per lap (split times)
	-- Route forks (races): twice per lap the tube divides into two separate routes that rejoin
	-- later. BOOST climbs high (and a little right): denser rocks + a chain of boost rings.
	-- SAFE dives low (and a little left): sparse rocks. Steering at the fork picks your route.
	-- `at` = fraction of the lap where the fork starts, `length` in studs. Same spots every lap.
	-- (long forks: each route is a path of its own for a while, not a quick dodge)
	splits = { { at = 0.2, length = 1300 }, { at = 0.6, length = 1200 } },
	-- one path only: no fork; the fork spots become a stretch of glowing frames with a weaving chain
	-- of boost rings along the one track (players found the two routes took the racing away)
	singlePath = true,
	splitSpreadX = 75, -- each route's sideways offset at full split (kept moderate: tight turns fold wide offsets)
	splitSpreadY = 150, -- each route's height offset (the two tubes are far apart)
	splitWeave = 34, -- how far each route wanders off its line while apart (BOOST climbs / dips, SAFE swings)
	splitRingEvery = 48, -- boost ring spacing on the BOOST route
	splitSafeKeep = 0.3, -- share of rocks kept on the SAFE route
	splitBoostExtra = 0.5, -- extra rocks on the BOOST route (x count)
	viewDistance = 600, -- asteroids are spawned this far ahead
	cellSize = 60, -- the field is cut into cells this wide/tall (and `slab` deep)
	cellsX = 3, -- cells kept on each side of the ship (endless field, no walls)
	cellsY = 2,
	launchZone = 120, -- no rocks in the first studs of a run
	spinChance = 0.3, -- share of rocks that rotate
	cometSpeed = { 18, 38 },
	ringChance = 0.08, -- per cell (x area share): fly through for credits + a speed burst
	ringRadius = 6,
	ringCredits = 25,
	ringBurstSeconds = 1.5,
	ghostSpeed = 0.35, -- after a crash or a hit: x cruise speed while the ship is a ghost
	ghostBurst = 0.9, -- seconds of burst when it comes back
	burstSpeed = 1.35, -- rings and hyperdrive: extra speed on top of the boost
	holePull = 70, -- sideways pull (studs/s) at the edge of the core, fading out to holeRadius
	holeRadius = 45,
	holeCore = 4,
	gatePeriod = 1.6, -- seconds per on/off cycle (on for half)
	rollSpeed = 2.6, -- radians per second (Q / E)
	giantRadius = { 18, 28 }, -- giant meteorites (spawn chance per biome in Config.Biomes)
	giantSpeed = { 30, 50 },
	giantStartOffset = 140, -- they enter from the side
	reviveBase = 200, -- continue after a crash: cost = reviveBase + distance * revivePerStud (once per run)
	revivePerStud = 0.2,
	reviveSeconds = 5, -- time to decide
	reviveInvulnerable = 2.5,
	reviveClear = 120, -- rocks cleared this far ahead (and 40% of it sideways)
	slab = 30, -- studs of depth per spawn row
	maxRocks = 8,
	rockSize = { 8, 18 }, -- (no tiny rocks: they were hard to see and made early circuits too hard)
	shipRadius = 2.2,
	nearMiss = 6, -- passing this close (beyond touching) counts as a near miss
	crystalChance = 0.35, -- per row
	crystalValue = 5,
	creditsPerStuds = 25, -- 1 credit per this many studs
	nearMissCredits = 3, -- x combo multiplier
	zoneLength = 1500, -- one biome (medium length); see Config.Biomes
	boostMultiplier = 1.5, -- hold Space / left mouse: faster, and credits x boostCredits while boosting
	boostCredits = 1.5,
	powerupChance = 0.04, -- per row
	powerupSeconds = 8,
	ringInvulnerable = 1, -- seconds of invulnerability after flying through a ring
	phaseSeconds = 10, -- the Phase power-up lasts longer (+ the Duration upgrade)
	-- asteroid patterns (chances per cell in Config.Biomes)
	wallSpacing = 9, -- rock lattice of a wall; too tight to fly through except at its gap
	wallGap = 11, -- radius of the hole in a wall
	pillarSpacing = 8, -- rocks stacked into a column across the whole cell height
	invulnerableAfterHit = 1.2,
}

-- Power-ups (picked up in flight, last Config.Run.powerupSeconds)
Config.Powerups = {
	Magnet = { icon = "MAG", color = Config.Palette.red, text = "MAGNET" },
	Bubble = { icon = "SHIELD", color = Config.Palette.cyan, text = "BUBBLE SHIELD" },
	Double = { icon = "x2", color = Config.Palette.orange, text = "DOUBLE CREDITS" },
	Phase = { icon = "PHASE", color = Config.Palette.white, text = "PHASE: fly through rocks" },
}

-- Race items: fly through a blue ring, the slot rolls, fire with F / right click / tap.
-- `first` / `last` = chance weight when leading / when last (the server draws in between).
Config.Items = {
	list = {
		{ id = "Homing", name = "HOMING MISSILE", color = Config.Palette.red, first = 0, last = 4 }, -- chases the racer ahead
		{ id = "Bolt", name = "PLASMA BOLT", color = Config.Palette.cyan, first = 3, last = 2.5 }, -- flies straight
		{ id = "Mine", name = "SPACE MINE", color = Config.Palette.orange, first = 4, last = 1 }, -- dropped behind you
		{ id = "Shield", name = "NOVA SHIELD", color = Config.Palette.cyan, first = 4, last = 1.5 },
		{ id = "Hyper", name = "HYPERDRIVE", color = Config.Palette.orange, first = 1.5, last = 5 },
	},
	rollSeconds = 1.8, -- the casino reel
	rowX = { -48, -16, 16, 48 }, -- a row of blue rings across the track
	ringRadius = 8,
	homingSpeed = 330, -- studs/s (racers cruise at 105-200, x1.5 boosting)
	homingRange = 900, -- how far ahead it can pick its target
	boltSpeed = 380,
	hitRadius = 11, -- bolts and mines hit this close
	shotSeconds = 5,
	mineSeconds = 45,
	shieldSeconds = 8,
	hyperSeconds = 2.5,
	hitSafeSeconds = 6, -- can't be hit again for this long
	botPickup = 0.45, -- chance that a bot takes a ring of each row
}

-- Where the rows of blue rings stand along a circuit (distance flown)
function Config.itemRows(circuit): { number }
	local rows = {}
	local lap = circuit.length / circuit.laps
	for lapIndex = 0, circuit.laps - 1 do
		for _, at in if lap > 2600 then { 0.12, 0.54, 0.93 } else { 0.12, 0.54 } do
			table.insert(rows, (lapIndex + at) * lap)
		end
	end
	return rows
end

-- Permanent upgrades (credits). price = base * (level + 1) for the next level.
Config.Upgrades = {
	{ id = "Duration", name = "Power-up Duration", icon = "●", max = 5, base = 600, desc = "+1s per level" },
	{ id = "Magnet", name = "Magnet Range", icon = "●", max = 5, base = 500, desc = "+8 studs per level" },
	{ id = "Shield", name = "Extra Shield", icon = "●", max = 2, base = 4000, desc = "+1 shield per run" },
	{ id = "HeadStart", name = "Head Start", icon = "▲", max = 3, base = 2500, desc = "start 400 m further" },
}
Config.HeadStartPerLevel = 400

function Config.upgradePrice(def, level: number): number
	return def.base * (level + 1)
end

-- Daily missions: 3 per UTC day from this pool. kind: "run" = best single-run value,
-- "total" = summed over the day's runs. stat comes from the run result.
Config.Missions = {
	{ id = "Fly1500", kind = "run", stat = "distance", target = 1500, reward = 400, text = "Fly 1,500 m in one run" },
	{ id = "Fly3000", kind = "run", stat = "distance", target = 3000, reward = 900, text = "Fly 3,000 m in one run" },
	{ id = "Crystals25", kind = "total", stat = "crystals", target = 25, reward = 350, text = "Collect 25 crystals" },
	{ id = "Combo8", kind = "run", stat = "bestCombo", target = 8, reward = 400, text = "Reach a x8 combo" },
	{ id = "Runs5", kind = "total", stat = "runs", target = 5, reward = 250, text = "Play 5 runs" },
	{ id = "Powerups3", kind = "total", stat = "powerups", target = 3, reward = 350, text = "Grab 3 power-ups" },
	{
		id = "Finish2",
		kind = "total",
		stat = "finishes",
		target = 2,
		reward = 700,
		text = "Cross the finish line twice",
	},
}

-- Difficulty per biome (one biome = Config.Run.zoneLength studs). Within a biome every value
-- ramps from its own row toward the next biome's row, so difficulty climbs steadily.
--   rocks   : asteroids per row (before the mode multiplier)
--   walls   : chance per cell of a rock wall with one hole to thread
--   pillars : chance per cell of a column of rocks across the cell's height (slalom)
--   comets / gates / holes / giants : spawn chances (per cell, scaled by cell area), 0 = none
-- Biome 3 matches the old difficulty of the start. After biome 5 it keeps climbing by `loopRamp`.
-- (halved after playtests: with the track tube and bigger rocks the old density was far too hard;
-- asteroids halved three more times for every circuit after the beta playtests: Inferno Rush must
-- be finishable with fewer than 3 crashes by the Studio DevPilot; then doubled again, more on the
-- last circuits: you could win without steering)
Config.Biomes = {
	{ rocks = 0.25, walls = 0, pillars = 0, comets = 0, gates = 0, holes = 0, giants = 0 },
	{ rocks = 0.5, walls = 0.00075, pillars = 0.0015, comets = 0.0025, gates = 0.01, holes = 0, giants = 0 },
	{
		rocks = 0.8,
		walls = 0.0015,
		pillars = 0.00275,
		comets = 0.004375,
		gates = 0.02,
		holes = 0.006,
		giants = 0.000375,
	},
	{ rocks = 1.05, walls = 0.0025, pillars = 0.004, comets = 0.00625, gates = 0.03, holes = 0.012, giants = 0.00075 },
	{ rocks = 1.3, walls = 0.00375, pillars = 0.00525, comets = 0.0075, gates = 0.035, holes = 0.018, giants = 0.001 },
}
Config.BiomeLoopRamp = 0.12 -- +12% on every value for each full loop past biome 5

-- Difficulty values at distance z (lerped inside the biome toward the next one)
function Config.difficulty(z: number, calm: boolean?)
	local length = Config.Run.zoneLength
	local index = math.floor(z / length) -- 0-based biome
	local t = (z % length) / length
	if calm then
		index, t = 0, 0
	end
	local n = #Config.Biomes
	local function row(i: number)
		local loops = math.max(0, i - (n - 1))
		local base = Config.Biomes[math.min(i + 1, n)]
		local k = 1 + loops * Config.BiomeLoopRamp
		return {
			rocks = base.rocks * k,
			walls = base.walls * k,
			pillars = base.pillars * k,
			comets = base.comets * k,
			gates = base.gates * k,
			holes = base.holes * k,
			giants = base.giants * k,
		}
	end
	local a, b = row(index), row(index + 1)
	local out = {}
	for key, value in a do
		out[key] = value + (b[key] - value) * t
	end
	if calm then
		out.comets, out.gates, out.holes, out.giants, out.walls, out.pillars = 0, 0, 0, 0, 0, 0
	end
	return out
end

-- Zones cycle every Config.Run.zoneLength studs: rock colours, fog and accent
-- Biomes on the palette (ART_DIRECTION.md): rocks are indigo-grey tints, the accent is a palette colour
Config.Zones = {
	{ name = "Asteroid Belt", rock = Color3.fromRGB(112, 112, 168), accent = Config.Palette.orange },
	{ name = "Ice Field", rock = Color3.fromRGB(140, 186, 222), accent = Config.Palette.cyan },
	{ name = "Debris Field", rock = Color3.fromRGB(88, 88, 112), accent = Config.Palette.orange },
	{ name = "Nebula", rock = Color3.fromRGB(128, 116, 186), accent = Config.Palette.cyan },
	{ name = "Inferno", rock = Color3.fromRGB(150, 72, 82), accent = Config.Palette.red },
}

-- Daily gifts (GiftService): Day 1..9, one claim per day, the streak restarts if you miss a
-- day, loops after Day 9 (credits)
Config.Gifts = { 200, 350, 500, 750, 1000, 1500, 2000, 3000, 6000 }

return Config
