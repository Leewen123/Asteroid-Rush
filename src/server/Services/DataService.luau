-- Player profiles (DataStore, session-only fallback) mirrored to attributes and leaderstats.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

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
		upgrades = {}, -- [upgradeId] = level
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
		missions = nil, -- { day, list = { { id, progress, done } } }
	}
end

local function load(player: Player)
	if not store then
		return default()
	end
	local ok, data = pcall(store.GetAsync, store, "p_" .. player.UserId)
	if not ok then
		warn("[DataService] load failed:", data)
		return default()
	end
	data = data or default()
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

local function save(player: Player)
	local profile = profiles[player]
	if store and profile then
		local ok, err = pcall(store.SetAsync, store, "p_" .. player.UserId, profile)
		if not ok then
			warn("[DataService] save failed:", err)
		end
	end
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
	for id, level in profile.upgrades do
		player:SetAttribute("Up_" .. id, level)
	end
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
		profiles[player] = load(player)
		local stats = Instance.new("Folder")
		stats.Name = "leaderstats"
		Instance.new("IntValue", stats).Name = "Best"
		Instance.new("IntValue", stats).Name = "Credits"
		stats.Parent = player
		self:Sync(player)
	end
	Players.PlayerAdded:Connect(added)
	for _, player in Players:GetPlayers() do
		task.spawn(added, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		save(player)
		profiles[player] = nil
	end)
	game:BindToClose(function()
		for _, player in Players:GetPlayers() do
			save(player)
		end
		if RunService:IsStudio() then
			task.wait(1)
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
