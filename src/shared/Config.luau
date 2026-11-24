-- All tuning for Asteroid Rush. Server and client both read it.

local Config = {}

Config.GameName = "ASTEROID RUSH"

-- Ships (hangar). speed: start speed, maxSpeed after ramping, accel: studs/s gained per second,
-- handling: sideways studs/s, shields: hits survived per run.
Config.Ships = {
	{
		id = "Scout",
		name = "Scout",
		price = 0,
		speed = 90,
		maxSpeed = 230,
		accel = 4,
		handling = 48,
		shields = 0,
		color = Color3.fromRGB(200, 205, 215),
		glow = Color3.fromRGB(80, 170, 255),
	},
	{
		id = "Dart",
		name = "Dart",
		price = 2500,
		speed = 100,
		maxSpeed = 260,
		accel = 4.5,
		handling = 56,
		shields = 0,
		color = Color3.fromRGB(230, 70, 60),
		glow = Color3.fromRGB(255, 150, 60),
	},
	{
		id = "Viper",
		name = "Viper",
		price = 10000,
		speed = 110,
		maxSpeed = 300,
		accel = 5,
		handling = 64,
		shields = 1,
		color = Color3.fromRGB(60, 200, 110),
		glow = Color3.fromRGB(120, 255, 150),
	},
	{
		id = "Phantom",
		name = "Phantom",
		price = 40000,
		speed = 120,
		maxSpeed = 340,
		accel = 5.5,
		handling = 74,
		shields = 1,
		color = Color3.fromRGB(40, 40, 55),
		glow = Color3.fromRGB(190, 80, 255),
	},
	{
		id = "Nova",
		name = "Nova",
		price = 150000,
		speed = 130,
		maxSpeed = 390,
		accel = 6,
		handling = 88,
		shields = 2,
		color = Color3.fromRGB(245, 200, 60),
		glow = Color3.fromRGB(255, 240, 150),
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
		icon = "🌙",
		speed = 0.65,
		accel = 0.5,
		rocks = 0.7,
		credits = 0.5,
		color = Color3.fromRGB(110, 200, 255),
	},
	{
		id = "Classic",
		name = "CLASSIC",
		icon = "🚀",
		speed = 1,
		accel = 1,
		rocks = 1,
		credits = 1,
		color = Color3.fromRGB(90, 220, 130),
	},
	{
		id = "Hardcore",
		name = "HARDCORE",
		icon = "💀",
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

-- Daily login streak rewards (day 1..7, then loops)
Config.DailyRewards = { 200, 400, 600, 900, 1300, 1800, 3000 }

-- Robux store. ids stay 0 until the passes / products are created in Creator Hub; the store
-- shows "Coming soon" for those.
Config.Monetization = {
	passes = {
		{ key = "DoubleCredits", id = 0, name = "x2 Credits", desc = "Double credits from every run, forever" },
		{ key = "VIP", id = 0, name = "VIP", desc = "+1 shield every run and a VIP tag" },
		{ key = "GalaxyTrail", id = 0, name = "Galaxy Trail", desc = "Exclusive animated galaxy engine trail" },
	},
	products = {
		{ key = "Credits5k", id = 0, name = "5,000 Credits", credits = 5000 },
		{ key = "Credits25k", id = 0, name = "25,000 Credits", credits = 25000 },
		{ key = "Credits100k", id = 0, name = "100,000 Credits", credits = 100000 },
	},
}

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
		id = "HardcoreHero",
		name = "Hardcore Hero",
		stat = "bestHardcore",
		target = 2000,
		reward = 2500,
		desc = "Fly 2,000 m in HARDCORE",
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

-- Sound effects (Creator Store ids)
Config.Sounds = {
	engine = "rbxassetid://9119806932", -- ProSoundEffects synth drone, looped, pitch rises with speed
	whoosh = "rbxassetid://91984338716669", -- near miss
	crystal = "rbxassetid://17669542615", -- pickup pop
	powerup = "rbxassetid://112485797063762", -- level-up chime
	boom = "rbxassetid://139900006476219", -- large explosion
	musicMenu = "rbxassetid://91422592103743", -- "Beyond the Atmosphere"
	musicRun = "rbxassetid://94656993383756", -- "Starlight Run"
}

-- The run happens far above the lobby, flying toward -Z
Config.Run = {
	origin = Vector3.new(0, 5000, 0),
	halfWidth = 55, -- playable area around the flight line
	halfHeight = 32,
	viewDistance = 600, -- asteroids are spawned this far ahead
	cellSize = 60, -- the field is cut into cells this wide/tall (and `slab` deep)
	cellsX = 3, -- cells kept on each side of the ship (endless field, no walls)
	cellsY = 2,
	launchZone = 120, -- no rocks in the first studs of a run
	rampLength = 600, -- asteroid density ramps up from 40% over this distance
	spinChance = 0.3, -- share of rocks that rotate
	cometChance = 0.06, -- per cell (x area share), after cometFrom studs: rocks crossing your path
	cometFrom = 600,
	cometSpeed = { 18, 38 },
	ringChance = 0.08, -- per cell (x area share): fly through for credits + a speed burst
	ringRadius = 6,
	ringCredits = 25,
	ringBurstSeconds = 1.5,
	holeChance = 0.02, -- black holes per cell (x area share) after holeFrom
	holeFrom = 1500,
	holePull = 70, -- sideways pull (studs/s) at the edge of the core, fading out to holeRadius
	holeRadius = 45,
	holeCore = 4,
	gateChance = 0.035, -- laser gates per cell (x area share) after gateFrom
	gateFrom = 1000,
	gatePeriod = 1.6, -- seconds per on/off cycle (on for half)
	reviveBase = 200, -- continue after a crash: cost = reviveBase + distance * revivePerStud (once per run)
	revivePerStud = 0.2,
	reviveSeconds = 5, -- time to decide
	reviveInvulnerable = 2.5,
	reviveClear = 120, -- rocks cleared this far ahead (and 40% of it sideways)
	slab = 30, -- studs of depth per spawn row
	baseRocks = 3, -- rocks per row at the start
	rocksPerKm = 2.5, -- extra rocks per row per 1000 studs flown
	maxRocks = 14,
	rockSize = { 4, 16 },
	shipRadius = 2.2,
	nearMiss = 6, -- passing this close (beyond touching) counts as a near miss
	crystalChance = 0.35, -- per row
	crystalValue = 5,
	creditsPerStuds = 25, -- 1 credit per this many studs
	nearMissCredits = 3, -- x combo multiplier
	zoneLength = 2500,
	boostMultiplier = 1.5, -- hold Space / left mouse: faster, and credits x boostCredits while boosting
	boostCredits = 1.5,
	powerupChance = 0.04, -- per row
	powerupSeconds = 8,
	invulnerableAfterHit = 1.2,
}

-- Power-ups (picked up in flight, last Config.Run.powerupSeconds)
Config.Powerups = {
	Magnet = { icon = "🧲", color = Color3.fromRGB(255, 80, 80), text = "MAGNET" },
	Bubble = { icon = "🫧", color = Color3.fromRGB(110, 210, 255), text = "BUBBLE SHIELD" },
	Double = { icon = "✖2", color = Color3.fromRGB(255, 220, 60), text = "DOUBLE CREDITS" },
}

-- Permanent upgrades (credits). price = base * (level + 1) for the next level.
Config.Upgrades = {
	{ id = "Duration", name = "Power-up Duration", icon = "⏱", max = 5, base = 600, desc = "+1s per level" },
	{ id = "Magnet", name = "Magnet Range", icon = "🧲", max = 5, base = 500, desc = "+8 studs per level" },
	{ id = "Shield", name = "Extra Shield", icon = "🛡", max = 2, base = 4000, desc = "+1 shield per run" },
	{ id = "HeadStart", name = "Head Start", icon = "🚀", max = 3, base = 2500, desc = "start 400 m further" },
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
		id = "Hardcore800",
		kind = "run",
		stat = "hardcoreDistance",
		target = 800,
		reward = 700,
		text = "Fly 800 m in HARDCORE",
	},
}

-- Zones cycle every Config.Run.zoneLength studs: rock colours, fog and accent
Config.Zones = {
	{
		name = "Asteroid Belt",
		rock = Color3.fromRGB(170, 150, 130),
		fog = Color3.fromRGB(10, 10, 20),
		accent = Color3.fromRGB(255, 200, 90),
	},
	{
		name = "Ice Field",
		rock = Color3.fromRGB(170, 210, 240),
		fog = Color3.fromRGB(10, 25, 45),
		accent = Color3.fromRGB(120, 220, 255),
	},
	{
		name = "Debris Field",
		rock = Color3.fromRGB(140, 145, 150),
		fog = Color3.fromRGB(20, 18, 15),
		accent = Color3.fromRGB(255, 140, 60),
	},
	{
		name = "Nebula",
		rock = Color3.fromRGB(190, 120, 210),
		fog = Color3.fromRGB(40, 10, 50),
		accent = Color3.fromRGB(255, 100, 220),
	},
	{
		name = "Inferno",
		rock = Color3.fromRGB(210, 90, 60),
		fog = Color3.fromRGB(50, 10, 5),
		accent = Color3.fromRGB(255, 90, 40),
	},
}

return Config
