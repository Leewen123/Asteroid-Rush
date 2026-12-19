-- Player profiles mirrored to attributes and leaderstats. Saved through ProfileStore (session lock).
-- If a profile can't be loaded the player gets a temporary one that is NEVER saved (attribute
-- SaveError), so an outage can't wipe real progress.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local ProfileStore = require(script.Parent.Parent.ProfileStore)

local STORE = "SpaceData_v1"

local DataService = {}

local profiles: { [Player]: any } = {}
local store: DataStore? = nil

local function default()
	return {
		credits = 0,
		ships = { Scout = true },
		ship = "Scout",
		best = 0, -- best over all modes (leaderstats)
		bests = {}, -- [modeId] = best distance
		runs = 0,
		crystals = 0,
		trails = { Default = true },
		trophies = 0,
		paints = { Factory = true },
		decors = { None = true },
		paint = "Factory",
		decor = "None", -- equipped decorations: comma list ("None" = none)
		builds = {}, -- [shipId] = { { k, x, y, z, r, c } } modular parts (hangar BUILD tab)
		raceBests = {}, -- [circuitId] = best finish time (s)
		galaxies = { MilkyWay = true, Indigo = true },
		galaxy = "Indigo",
		rockStyles = { Classic = true }, -- asteroid styles owned (SHOP)
		rockStyle = "Classic",
		level = 1,
		xp = 0,
		daily = { day = 0, streak = 0 },
		ach = {}, -- [achievementId] = true
		life = { totalDistance = 0, totalCrystals = 0, bestCombo = 0, totalPowerups = 0, bestHardcore = 0 },
		trail = "Default",
		receipts = {}, -- the last Robux purchases already given (PurchaseId list)
		packs = {}, -- [packKey] = true: one-per-player Robux packs already bought
		tutorial = false, -- the first flight is done
		missions = nil, -- { day, list = { { id, progress, done } } }
	}
end

local sessions: { [Player]: string } = {} -- lock token of each profile we may save
local pending = 0 -- saves in progress (the server waits for them when it shuts down)

local function keyOf(player: Player): string
	return "p_" .. player.UserId
end

-- Fill in what older saves don't have
local function migrate(data)
	-- best times only count for the circuit lengths they were set on
	if data.raceVersion ~= Config.Race.version then
		data.raceBests, data.raceVersion = {}, Config.Race.version
	end
	if data.tutorial == nil then
		data.tutorial = (data.runs or 0) > 0 -- (pilots from before the tutorial know how to fly)
	end
	for key, value in default() do
		if data[key] == nil then
			data[key] = value
		end
	end
	-- runs before modes existed were Classic
	if data.best > 0 and not data.bests.Classic then
		data.bests.Classic = data.best
	end
	return data
end

-- The saved profile and its lock token; no token = temporary profile. nil = another server still
-- holds the profile after a long wait.
local function load(player: Player): (any, string?)
	if not store then
		return default(), nil
	end
	local token = HttpService:GenerateGUID(false)
	local errors, waits = 0, 0
	while true do
		local status, data = ProfileStore.load(store, keyOf(player), player.UserId, token, default())
		if status == "ok" then
			return migrate(data), token
		elseif status == "locked" then
			-- the last server is still saving: it lets go within seconds
			waits += 1
			if waits > 12 or not player.Parent then
				return nil, nil
			end
			task.wait(math.min(1 + waits, 5))
		else
			errors += 1
			warn("[DataService] load failed:", data)
			if RunService:IsStudio() or errors >= 5 or not player.Parent then
				return default(), nil
			end
			task.wait(2 ^ (errors - 1))
		end
	end
end

-- Write the profile; true once it is really stored. `release` = last save, gives the lock back
local function save(player: Player, release: boolean?): boolean
	local profile, token = profiles[player], sessions[player]
	if not store or not profile or not token then
		return false
	end
	if release then
		sessions[player] = nil -- (no other save may start after the last one)
	end
	pending += 1
	local status, err
	for attempt = 1, 4 do
		status, err = ProfileStore.save(store, keyOf(player), player.UserId, token, profile, release)
		if status ~= "error" then
			break
		end
		warn("[DataService] save failed:", err)
		if attempt < 4 then
			task.wait(2 ^ (attempt - 1))
		end
	end
	pending -= 1
	if status == "lost" and sessions[player] == token then
		-- another server owns this profile now: what happens here can't be saved any more
		sessions[player] = nil
		player:SetAttribute("SaveError", true)
	end
	return status == "ok"
end

-- Save right now (Robux purchases): true only once the profile is stored
function DataService:Save(player: Player): boolean
	return save(player)
end

-- Can this player's progress be saved at all?
function DataService:CanSave(player: Player): boolean
	return sessions[player] ~= nil
end

function DataService:Get(player: Player)
	return profiles[player]
end

function DataService:Sync(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	local owned = {}
	for id in profile.ships do
		table.insert(owned, id)
	end
	player:SetAttribute("Credits", profile.credits)
	player:SetAttribute("Best", profile.best)
	for modeId, best in profile.bests do
		player:SetAttribute("Best_" .. modeId, best)
	end
	player:SetAttribute("Ship", profile.ship)
	player:SetAttribute("Level", profile.level)
	player:SetAttribute("XP", profile.xp)
	player:SetAttribute("XPNext", Config.xpForLevel(profile.level))
	player:SetAttribute("Trail", profile.trail)
	player:SetAttribute("Trophies", profile.trophies)
	player:SetAttribute("Paint", profile.paint)
	player:SetAttribute("Build", HttpService:JSONEncode(profile.builds[profile.ship] or {}))
	player:SetAttribute("Decor", profile.decor)
	for attribute, set in { OwnedPaints = profile.paints, OwnedDecors = profile.decors } do
		local ids = {}
		for id in set do
			table.insert(ids, id)
		end
		player:SetAttribute(attribute, table.concat(ids, ","))
	end
	for circuitId, time in profile.raceBests do
		player:SetAttribute("RaceBest_" .. circuitId, time)
	end
	player:SetAttribute("Galaxy", profile.galaxy)
	local galaxies = {}
	for id in profile.galaxies do
		table.insert(galaxies, id)
	end
	player:SetAttribute("OwnedGalaxies", table.concat(galaxies, ","))
	player:SetAttribute("RockStyle", profile.rockStyle)
	player:SetAttribute("TutorialDone", profile.tutorial)
	local rockStyles = {}
	for id in profile.rockStyles do
		table.insert(rockStyles, id)
	end
	player:SetAttribute("OwnedRockStyles", table.concat(rockStyles, ","))
	local trails = {}
	for id in profile.trails do
		table.insert(trails, id)
	end
	player:SetAttribute("OwnedTrails", table.concat(trails, ","))
	player:SetAttribute("OwnedShips", table.concat(owned, ","))
	local packs = {}
	for key in profile.packs do
		table.insert(packs, key)
	end
	player:SetAttribute("OwnedPacks", table.concat(packs, ","))
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		stats.Best.Value = math.floor(profile.best)
		stats.Credits.Value = profile.credits
	end
end

function DataService:Init(services)
	self.services = services
	local ok, result = pcall(DataStoreService.GetDataStore, DataStoreService, STORE)
	store = if ok then result else nil
end

function DataService:Start()
	local function added(player: Player)
		local profile, token = load(player)
		if not profile then
			player:Kick("Your progress is still being saved by your last server. Please rejoin in a minute.")
			return
		end
		profiles[player], sessions[player] = profile, token
		if not player.Parent then -- left while loading: give the lock back
			save(player, true)
			profiles[player] = nil
			return
		end
		player:SetAttribute("SaveError", token == nil)
		local stats = Instance.new("Folder")
		stats.Name = "leaderstats"
		Instance.new("IntValue", stats).Name = "Best"
		Instance.new("IntValue", stats).Name = "Credits"
		stats.Parent = player
		self:Sync(player)
		-- the menu shows these right away (they are refreshed every few seconds after that)
		self.services.GameService:_missions(player, profile)
		self.services.GiftService:_publish(player)
	end
	Players.PlayerAdded:Connect(added)
	for _, player in Players:GetPlayers() do
		task.spawn(added, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		save(player, true)
		profiles[player] = nil
	end)
	game:BindToClose(function()
		-- all at once (30 s at most), then wait for the saves PlayerRemoving started too
		for _, player in Players:GetPlayers() do
			task.spawn(save, player, true)
		end
		local deadline = os.clock() + 25
		while pending > 0 and os.clock() < deadline do
			task.wait()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(60)
			for _, player in Players:GetPlayers() do
				task.spawn(save, player)
			end
		end
	end)
end

return DataService
