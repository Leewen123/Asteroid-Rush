-- Requests from clients: buying / selecting ships and reporting finished runs. Runs are simulated
-- on the client (instant response at high speed); the server checks the numbers are plausible
-- for the ship and time flown before paying out.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local R = Config.Run

local GameService = {}

local runStarted: { [Player]: number } = {}

function GameService:_endRun(player: Player, result)
	local data = self.services.DataService
	local profile = data:Get(player)
	local run = runStarted[player]
	runStarted[player] = nil
	local started = run and run.at
	if not profile or not started or typeof(result) ~= "table" then
		return false, "No run in progress."
	end
	local duration = os.clock() - started
	local ship = Config.ship(profile.ship)
	local mode = Config.mode(run.mode)
	local topSpeed = ship.maxSpeed * mode.speed * R.boostMultiplier
	local headStart = (profile.upgrades.HeadStart or 0) * Config.HeadStartPerLevel
	local distance = math.clamp(tonumber(result.distance) or 0, 0, duration * topSpeed * 1.1 + 50 + headStart)
	local crystals = math.clamp(math.floor(tonumber(result.crystals) or 0), 0, math.floor(distance / R.slab) + 1)
	local nearMisses = math.clamp(math.floor(tonumber(result.nearMissCredits) or 0), 0, math.floor(distance / 4))

	local earned =
		math.floor((math.floor(distance / R.creditsPerStuds) + crystals * R.crystalValue + nearMisses) * mode.credits)
	if player:GetAttribute("Pass_DoubleCredits") then
		earned *= 2 -- x2 Credits game pass
	end
	profile.credits += earned
	profile.crystals += crystals
	profile.runs += 1
	-- lifetime stats (achievements)
	local life = profile.life
	life.totalDistance += distance
	life.totalCrystals += crystals
	life.bestCombo =
		math.max(life.bestCombo, math.clamp(math.floor(tonumber(result.bestCombo) or 0), 0, math.floor(distance / 4)))
	life.totalPowerups += math.clamp(math.floor(tonumber(result.powerups) or 0), 0, math.floor(distance / 300) + 1)
	-- races: crossing the finish line (only believed when the distance reaches the line)
	local length = self.services.RaceService:CircuitLength(player)
	local finished = result.finished == true and length ~= nil and distance >= length - 5
	self.services.RaceService:RunEnded(player, distance, finished, profile, tonumber(result.raceTime))
	-- daily missions
	local missionCredits = self:_progressMissions(player, profile, {
		distance = distance,
		crystals = crystals,
		bestCombo = math.clamp(math.floor(tonumber(result.bestCombo) or 0), 0, math.floor(distance / 4)),
		runs = 1,
		powerups = math.clamp(math.floor(tonumber(result.powerups) or 0), 0, math.floor(distance / 300) + 1),
		finishes = if finished then 1 else 0,
	})
	if missionCredits > 0 then
		profile.credits += missionCredits
		earned += missionCredits
	end
	-- XP and levels
	local bestCombo = math.clamp(math.floor(tonumber(result.bestCombo) or 0), 0, math.floor(distance / 4))
	local L = Config.Levels
	local xp = math.floor(distance / L.xpPerStuds + crystals * L.xpPerCrystal + bestCombo * L.xpPerCombo)
	profile.xp += xp
	local levelsGained = {}
	while profile.xp >= Config.xpForLevel(profile.level) do
		profile.xp -= Config.xpForLevel(profile.level)
		profile.level += 1
		local reward = profile.level * L.rewardPerLevel
		profile.credits += reward
		earned += reward
		table.insert(levelsGained, profile.level)
	end
	local best = profile.bests[mode.id] or 0
	local newBest = distance > best
	if newBest then
		best = math.floor(distance)
		profile.bests[mode.id] = best
		profile.best = math.max(profile.best, best)
	end
	local achievementsReached = self:_achievements(player, profile)
	data:Sync(player)
	if self.services.PadService then
		self.services.PadService:RunEnded(player, distance)
	end
	return true,
		{
			achievements = achievementsReached,
			earned = earned,
			distance = math.floor(distance),
			best = best,
			newBest = newBest,
			finished = finished,
			race = length ~= nil,
			mode = mode.name,
			xp = xp,
			levelsGained = levelsGained,
			level = profile.level,
		}
end

local function today(): number
	return math.floor(os.time() / 86400)
end

-- Today's 3 missions (re-rolled each UTC day, same pick for the whole day)
function GameService:_missions(player: Player, profile)
	if not profile.missions or profile.missions.day ~= today() then
		local pool = table.clone(Config.Missions)
		local rng = Random.new(player.UserId + today() * 7)
		local list = {}
		for _ = 1, 3 do
			local def = table.remove(pool, rng:NextInteger(1, #pool))
			table.insert(list, { id = def.id, progress = 0, done = false })
		end
		profile.missions = { day = today(), list = list }
	end
	local view = {}
	for _, m in profile.missions.list do
		for _, def in Config.Missions do
			if def.id == m.id then
				table.insert(
					view,
					{ text = def.text, progress = m.progress, target = def.target, reward = def.reward, done = m.done }
				)
			end
		end
	end
	player:SetAttribute("Missions", HttpService:JSONEncode(view))
	return profile.missions
end

-- Advance missions with a finished run; returns credits paid for completed ones
function GameService:_progressMissions(player: Player, profile, stats): number
	local paid = 0
	for _, m in self:_missions(player, profile).list do
		local def
		for _, d in Config.Missions do
			if d.id == m.id then
				def = d
			end
		end
		if def and not m.done then
			local value = stats[def.stat] or 0
			m.progress = if def.kind == "run" then math.max(m.progress, value) else m.progress + value
			m.progress = math.min(m.progress, def.target)
			if m.progress >= def.target then
				m.done = true
				paid += def.reward
			end
		end
	end
	self:_missions(player, profile)
	return paid
end

-- Lifetime stat value for an achievement
local function achStat(profile, stat: string): number
	if stat == "runs" then
		return profile.runs
	elseif stat == "bestDistance" then
		return profile.best
	elseif stat == "shipsOwned" then
		local n = 0
		for _ in profile.ships do
			n += 1
		end
		return n
	end
	return profile.life[stat] or 0
end

-- Pay newly reached achievements; publish the list (JSON) for the trophy window. Returns names.
function GameService:_achievements(player: Player, profile): { string }
	local reached = {}
	local view = {}
	for _, def in Config.Achievements do
		local value = achStat(profile, def.stat)
		if not profile.ach[def.id] and value >= def.target then
			profile.ach[def.id] = true
			profile.credits += def.reward
			table.insert(reached, `{def.name} (+{Format.credits(def.reward)})`)
		end
		table.insert(view, {
			name = def.name,
			desc = def.desc,
			reward = def.reward,
			done = profile.ach[def.id] == true,
			progress = math.min(value, def.target),
			target = def.target,
		})
	end
	player:SetAttribute("Achievements", HttpService:JSONEncode(view))
	if #reached > 0 then
		self.services.DataService:Sync(player)
	end
	return reached
end

function GameService:_upgrade(player: Player, id: string)
	local data = self.services.DataService
	local profile = data:Get(player)
	local def
	for _, d in Config.Upgrades do
		if d.id == id then
			def = d
		end
	end
	if not def then
		return false, "Unknown upgrade."
	end
	local level = profile.upgrades[id] or 0
	if level >= def.max then
		return false, "Already maxed."
	end
	local price = Config.upgradePrice(def, level)
	if profile.credits < price then
		return false, `You need {Format.credits(price)}.`
	end
	profile.credits -= price
	profile.upgrades[id] = level + 1
	data:Sync(player)
	return true, `{def.name} upgraded to level {level + 1}!`
end

function GameService:_buy(player: Player, id: string)
	local data = self.services.DataService
	local profile = data:Get(player)
	local ship = Config.ship(id)
	if ship.id ~= id then
		return false, "Unknown ship."
	end
	if profile.ships[id] then
		profile.ship = id
		data:Sync(player)
		return true, `{ship.name} selected.`
	end
	if profile.credits < ship.price then
		return false, `You need {Format.credits(ship.price)}.`
	end
	profile.credits -= ship.price
	profile.ships[id] = true
	self:_achievements(player, profile)
	profile.ship = id
	data:Sync(player)
	return true, `Bought the {ship.name}!`
end

-- Marks the start of a run (the client asks with StartRun; squads are started by PadService)
function GameService:BeginRun(player: Player, modeId: string?)
	runStarted[player] = { at = os.clock(), mode = Config.mode(modeId).id }
end

function GameService:IsRunning(player: Player): boolean
	return runStarted[player] ~= nil
end

function GameService:Init(services)
	self.services = services
end

function GameService:Start()
	Remotes.Request.OnServerInvoke = function(player, action, arg)
		if not self.services.DataService:Get(player) then
			return false, "Loading..."
		end
		if action == "TutorialDone" then
			local data = self.services.DataService
			data:Get(player).tutorial = true
			data:Sync(player)
			return true, ""
		elseif action == "StartRun" then
			self:BeginRun(player, arg)
			return true, Config.ship(self.services.DataService:Get(player).ship).id
		elseif
			action == "JoinRace"
			or action == "LeaveRace"
			or action == "TrainRace"
			or (typeof(action) == "string" and string.sub(action, 1, 4) == "Room")
		then
			return self.services.RaceService:Request(player, action, arg)
		elseif action == "PadSettings" or action == "PadLaunch" then
			return self.services.PadService:Request(player, action, arg)
		elseif action == "EndRun" then
			return self:_endRun(player, arg)
		elseif action == "Revive" and typeof(arg) == "number" then
			-- once per run, during a run, paid with credits
			local run = runStarted[player]
			local data = self.services.DataService
			local profile = data:Get(player)
			if not run or run.revived then
				return false, "No revive available."
			end
			local cost = math.floor(R.reviveBase + math.max(0, arg) * R.revivePerStud)
			if profile.credits < cost then
				return false, `You need {Format.credits(cost)}.`
			end
			profile.credits -= cost
			run.revived = true
			data:Sync(player)
			return true, "Revived!"
		elseif action == "Galaxy" and typeof(arg) == "string" then
			-- select an owned galaxy, or unlock it (credits, or free with its game pass)
			local data = self.services.DataService
			local profile = data:Get(player)
			local def = Config.galaxy(arg)
			if def.id ~= arg then
				return false, "Unknown galaxy."
			end
			local viaPass = def.pass ~= nil and player:GetAttribute("Pass_" .. def.pass) == true
			if not profile.galaxies[arg] and not viaPass then
				if def.price == nil then
					return false, "This galaxy comes with a game pass (STORE)."
				end
				if profile.credits < def.price then
					return false, `You need {Format.credits(def.price)}.`
				end
				profile.credits -= def.price
			end
			profile.galaxies[arg] = true
			profile.galaxy = arg
			data:Sync(player)
			return true, `{def.name} selected!`
		elseif (action == "Paint" or action == "Decor") and typeof(arg) == "string" then
			-- buy (credits) or equip a paint job / decoration
			local data = self.services.DataService
			local profile = data:Get(player)
			local def = if action == "Paint" then Config.paint(arg) else Config.decor(arg)
			if def.id ~= arg then
				return false, "Unknown item."
			end
			local owned = if action == "Paint" then profile.paints else profile.decors
			if not owned[arg] then
				if profile.credits < def.price then
					return false, `You need {Format.credits(def.price)}.`
				end
				profile.credits -= def.price
				owned[arg] = true
			end
			if action == "Paint" then
				profile.paint = arg
			elseif arg == "None" then
				profile.decor = "None"
			else
				-- decorations combine: toggle this one in the equipped list
				local on = {}
				for _, id in string.split(profile.decor or "", ",") do
					if id ~= "" and id ~= "None" and id ~= arg and profile.decors[id] then
						table.insert(on, id)
					end
				end
				local wasOn = table.find(string.split(profile.decor or "", ","), arg) ~= nil
				if not wasOn then
					table.insert(on, arg)
				end
				profile.decor = if #on > 0 then table.concat(on, ",") else "None"
				data:Sync(player)
				return true, if wasOn then `{def.name} removed.` else `{def.name} added!`
			end
			data:Sync(player)
			return true, `{def.name} equipped!`
		elseif action == "Build" and typeof(arg) == "table" then
			-- save the modular parts of the current ship (validated: known parts, on the grid, in reach)
			local data = self.services.DataService
			local profile = data:Get(player)
			if #arg > Config.BuildMax then
				return false, `At most {Config.BuildMax} parts.`
			end
			local clean = {}
			for _, p in arg do
				if typeof(p) ~= "table" or not Config.buildPart(p.k) then
					return false, "Unknown part."
				end
				local function coord(v)
					v = tonumber(v) or 0
					return math.clamp(
						math.round(v / Config.BuildGrid) * Config.BuildGrid,
						-Config.BuildReach,
						Config.BuildReach
					)
				end
				table.insert(clean, {
					k = p.k,
					x = coord(p.x),
					y = coord(p.y),
					z = coord(p.z),
					r = math.clamp(math.floor(tonumber(p.r) or 0), 0, 3),
					c = math.clamp(math.floor(tonumber(p.c) or 1), 1, #Config.BuildColors),
				})
			end
			profile.builds[profile.ship] = clean
			data:Sync(player)
			return true,
				`Saved {#clean} part{if #clean == 1 then "" else "s"} on your {Config.ship(profile.ship).name}!`
		elseif action == "Trail" and typeof(arg) == "string" then
			local data = self.services.DataService
			local profile = data:Get(player)
			local def = Config.trail(arg)
			if def.id ~= arg then
				return false, "Unknown trail."
			end
			if def.pass and not player:GetAttribute("Pass_" .. def.pass) then
				return false, "This trail comes with a game pass (STORE)."
			end
			if not profile.trails[arg] then
				if profile.credits < def.price then
					return false, `You need {Format.credits(def.price)}.`
				end
				profile.credits -= def.price
				profile.trails[arg] = true
			end
			profile.trail = arg
			data:Sync(player)
			return true, `{def.name} trail equipped!`
		elseif action == "RockStyle" and typeof(arg) == "string" then
			-- buy (credits) or equip an asteroid style (SHOP > ASTEROIDS)
			local data = self.services.DataService
			local profile = data:Get(player)
			local def = Config.asteroidStyle(arg)
			if def.id ~= arg then
				return false, "Unknown style."
			end
			if not profile.rockStyles[arg] then
				if profile.credits < def.price then
					return false, `You need {Format.credits(def.price)}.`
				end
				profile.credits -= def.price
				profile.rockStyles[arg] = true
			end
			profile.rockStyle = arg
			data:Sync(player)
			return true, `{def.name} asteroids equipped!`
		elseif action == "DevBuy" and RunService:IsStudio() and typeof(arg) == "string" then
			-- Studio only: grant a Robux pack as if it was bought (tests the receipt grant)
			return self.services.MonetizationService:Grant(player, arg)
		elseif action == "Upgrade" and typeof(arg) == "string" then
			return self:_upgrade(player, arg)
		elseif action == "DevCredits" and RunService:IsStudio() then
			local profile = self.services.DataService:Get(player)
			profile.credits += 50000
			self.services.DataService:Sync(player)
			return true, "+50,000 (Studio dev)"
		elseif action == "Ship" and typeof(arg) == "string" then
			return self:_buy(player, arg)
		elseif action == "ClaimGift" then
			return self.services.GiftService:Claim(player)
		end
		return false, "Unknown request."
	end
	task.spawn(function()
		while true do
			for _, player in game:GetService("Players"):GetPlayers() do
				local profile = self.services.DataService:Get(player)
				if profile then
					self:_missions(player, profile)
					-- (the daily reward is now the Free Gifts calendar, claimed by hand: GiftService)
					if not player:GetAttribute("Achievements") then
						self:_achievements(player, profile)
					end
				end
			end
			task.wait(5)
		end
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		runStarted[player] = nil
	end)
end

return GameService
