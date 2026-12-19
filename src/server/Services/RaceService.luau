-- Races on the 4 circuits (Config.Circuits). Racers fly the same seeded asteroid field to the
-- finish line. A crash blows the ship up and it flies on as a slow ghost for the respawn cooldown. Bots fill the empty seats (shown with a ).
--
-- Two kinds of race:
--   free-for-all  public queue (RANKED), private rooms with a code (PrivateRaces: no bots, no trophies) and
--                 training (TRAIN, bots only, no rewards)
--   team race     launch-pad squads: each squad is a team, bot teams fill the rest. A crashed
--                 racer only respawns if a teammate is still flying when the cooldown ends,
--                 otherwise they are out. Team score = points by finishing place, summed.
--
-- The race ends when no player is still flying, or `finishGrace` seconds after the first finish
-- (everyone still flying then is classified by distance: DNF).
--
-- Client -> server: Request("JoinRace" / "TrainRace", circuitId), Request("LeaveRace")
--                   Remotes.Race:FireServer("Pos", x, y, z)   (5 Hz while flying)
--                   Remotes.Race:FireServer("Crash", z)       (crashed: start the cooldown)
--                   Remotes.Race:FireServer("SkipVote")       (skip the pre-race show)
--                   Remotes.Race:FireServer("ItemRing") / ("UseItem", x, y, z)   (see RaceItems)
-- Server -> client: Remotes.Race "Start" {seed, circuit, galaxy, racers, teams?, team?, startIn}
--                   "Pos" {racers}, "Respawn" {}, "Out" {}, "TimeUp" {}, "Votes", "Skip",
--                   "Over" {standings, place, finished, trophies, credits, teams?, myTeam?}
-- GameService calls RunEnded(player, distance, finished, profile, raceTime) from EndRun.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local PrivateRaces = require(script.Parent.Parent.PrivateRaces)
local RaceItems = require(script.Parent.Parent.RaceItems)

local RACE = Config.Race

local RaceService = {}

type Racer = {
	name: string,
	player: Player?,
	ship: string,
	paint: string?,
	decor: string?,
	build: string?, -- JSON of the modular parts
	vip: boolean?, -- VIP pass: gold name tag
	team: number?,
	x: number,
	y: number,
	z: number,
	-- "flying" | "down" (crashed, cooldown) | "done" (crossed the line) | "out" | "dnf"
	state: string,
	downUntil: number?,
	crashes: number,
	time: number?, -- finish time (s)
	-- bots
	speed: number?,
	crashPoints: { number }?,
	wobble: number?,
}

type Race = {
	circuit: any,
	seed: number,
	startAt: number,
	racers: { Racer },
	over: boolean,
	training: boolean, -- alone against bots, or with friends: no trophies, no prize
	private: boolean?, -- a private room's race
	teams: { any }?, -- team race: { {name, color} } indexed by Racer.team
	firstFinishAt: number?,
	playersDoneAt: number?, -- when the last player stopped racing (bots get botsGrace more)
	votes: { [Player]: boolean }?, -- skip-the-show votes
	skipped: boolean?,
}

local queues: { [string]: { players: { Player }, startsAt: number } } = {}
local squadQueues: { [string]: { squads: { any }, startsAt: number } } = {}
local races: { Race } = {}
local raceOf: { [Player]: Race } = {}

local function racerOf(race: Race, player: Player): Racer?
	for _, r in race.racers do
		if r.player == player then
			return r
		end
	end
	return nil
end

local function newBot(race: Race, rng: Random, names: { string }, team: number?): Racer
	local ships = {}
	for _, ship in Config.Ships do
		table.insert(ships, ship.id)
	end
	local name = table.remove(names, rng:NextInteger(1, #names)) :: string
	-- crash points along the circuit (average set per circuit), each costs a respawn cooldown
	local points = {}
	local average = RACE.botCrash[race.circuit.id] or 1
	local count = math.floor(average + rng:NextNumber())
	for _ = 1, count do
		table.insert(points, race.circuit.length * rng:NextNumber(0.1, 0.95))
	end
	table.sort(points)
	return {
		name = " " .. name,
		ship = ships[rng:NextInteger(1, #ships)],
		paint = Config.Paints[rng:NextInteger(1, #Config.Paints)].id,
		decor = Config.Decors[rng:NextInteger(1, #Config.Decors)].id,
		team = team,
		x = rng:NextNumber(-30, 30),
		y = rng:NextNumber(-20, 20),
		z = 0,
		state = "flying",
		crashes = 0,
		speed = rng:NextNumber(RACE.botSpeed[1], RACE.botSpeed[2]),
		crashPoints = points,
		wobble = rng:NextNumber(0, 10),
	}
end

local function playerRacer(player: Player, team: number?): Racer
	return {
		name = player.DisplayName,
		player = player,
		ship = player:GetAttribute("Ship") or "Scout",
		paint = player:GetAttribute("Paint"),
		decor = player:GetAttribute("Decor"),
		build = player:GetAttribute("Build"),
		vip = player:GetAttribute("Pass_VIP") == true,
		team = team,
		x = 0,
		y = 0,
		z = 0,
		state = "flying",
		crashes = 0,
	}
end

local function newRace(circuitId: string, training: boolean?): Race
	return {
		circuit = Config.circuit(circuitId),
		seed = math.random(1, 1e6),
		startAt = os.clock() + RACE.launchDelay + (if training then RACE.trainingIntroSeconds else RACE.introSeconds),
		racers = {},
		over = false,
		training = training == true,
	}
end

function RaceService:_launch(race: Race, galaxyFor: (Player) -> string?)
	RaceItems.start(race)
	table.insert(races, race)
	local list = {}
	for _, r in race.racers do
		table.insert(list, {
			name = r.name,
			ship = r.ship,
			paint = r.paint,
			decor = r.decor,
			build = r.build,
			team = r.team,
			vip = r.vip,
		})
	end
	for _, r in race.racers do
		local player = r.player
		if player then
			raceOf[player] = race
			self.services.GameService:BeginRun(player, "Classic")
			Remotes.Race:FireClient(player, "Start", {
				seed = race.seed,
				circuit = race.circuit.id,
				galaxy = galaxyFor(player),
				racers = list,
				teams = race.teams,
				team = r.team,
				training = race.training,
				startIn = race.startAt - os.clock(),
			})
		end
	end
end

-- Free-for-all: these players plus bots up to Config.Race.racers (no bots in a private race)
function RaceService:StartRace(
	circuitId: string,
	players: { Player },
	galaxy: string?,
	training: boolean?,
	private: boolean?
)
	local race = newRace(circuitId, training)
	race.private = private
	for _, player in players do
		table.insert(race.racers, playerRacer(player))
	end
	local rng = Random.new(race.seed)
	local names = table.clone(RACE.botNames)
	while not private and #race.racers < RACE.racers do -- (a private race is only the people in the room)
		table.insert(race.racers, newBot(race, rng, names))
	end
	self:_launch(race, function(player)
		return galaxy or player:GetAttribute("Galaxy")
	end)
end

-- Team race: every squad is a team (at least 2 teams, bot teams fill), all teams the same size
function RaceService:StartTeamRace(circuitId: string, squads: { { players: { Player }, galaxy: string? } })
	local race = newRace(circuitId)
	local size = 1
	for _, squad in squads do
		size = math.max(size, #squad.players)
	end
	local teamCount = math.clamp(#squads, 2, #RACE.teams)
	while teamCount * size > RACE.teamRacers and teamCount > 2 do
		teamCount -= 1
	end
	-- teams fill up with bot teammates: 2 teams of 4, or 3-4 teams of 2
	size = math.max(size, math.floor(RACE.teamRacers / teamCount))
	race.teams = {}
	local rng = Random.new(race.seed)
	local names = table.clone(RACE.botNames)
	for t = 1, teamCount do
		table.insert(race.teams, { name = RACE.teams[t].name, color = RACE.teams[t].color })
		local squad = squads[t]
		local members = 0
		if squad then
			for _, player in squad.players do
				table.insert(race.racers, playerRacer(player, t))
				members += 1
			end
		end
		while members < size do
			table.insert(race.racers, newBot(race, rng, names, t))
			members += 1
		end
	end
	local galaxy = squads[1] and squads[1].galaxy
	self:_launch(race, function(player)
		return galaxy or player:GetAttribute("Galaxy")
	end)
end

-- Launch-pad squads wait a little for other squads on the same circuit (team vs team)
function RaceService:QueueSquad(circuitId: string, players: { Player }, galaxy: string?)
	local queue = squadQueues[circuitId]
	if not queue then
		queue = { squads = {}, startsAt = os.time() + (if RunService:IsStudio() then 3 else RACE.queueSeconds) }
		squadQueues[circuitId] = queue
	end
	table.insert(queue.squads, { players = players, galaxy = galaxy })
	for _, player in players do
		Remotes.Squad:FireClient(player, "Queued", { startsAt = queue.startsAt, squads = #queue.squads })
	end
end

-- Place every racer: finishers by time, then everyone else by distance flown
local function standings(race: Race): { Racer }
	local list = table.clone(race.racers)
	table.sort(list, function(a, b)
		if (a.state == "done") ~= (b.state == "done") then
			return a.state == "done"
		end
		if a.state == "done" then
			return (a.time or 0) < (b.time or 0)
		end
		return a.z > b.z
	end)
	return list
end

function RaceService:_finishRace(race: Race)
	race.over = true
	local now = os.clock()
	-- everyone still racing: bots finish if they would have by now plus a little, the rest DNF
	for _, r in race.racers do
		if r.state == "flying" or r.state == "down" then
			if not r.player and r.speed then
				local ideal = now - race.startAt + (race.circuit.length - r.z) / (r.speed * 1.2)
				if ideal <= now - race.startAt + 5 then
					r.state, r.z, r.time = "done", race.circuit.length, ideal
				else
					r.state = "dnf"
				end
			else
				r.state = "dnf"
			end
		end
	end
	local order = standings(race)
	local rows = {}
	for place, r in order do
		table.insert(rows, {
			place = place,
			name = r.name,
			state = r.state,
			time = r.time,
			team = r.team,
			crashes = r.crashes,
			distance = math.floor(math.min(r.z, race.circuit.length)),
		})
	end
	-- team scores
	local teamRows, teamPlace = nil, {}
	if race.teams then
		local scores = {}
		for t in race.teams do
			scores[t] = 0
		end
		for place, r in order do
			if r.team and r.state == "done" then
				scores[r.team] += RACE.points[place] or 0
			end
		end
		teamRows = {}
		for t, team in race.teams do
			table.insert(teamRows, { team = t, name = team.name, color = team.color, score = scores[t] })
		end
		table.sort(teamRows, function(a, b)
			return a.score > b.score
		end)
		for place, row in teamRows do
			row.place = place
			teamPlace[row.team] = place
		end
	end
	local data = self.services.DataService
	for place, r in order do
		local player = r.player
		if player and player.Parent then
			local profile = data:Get(player)
			local trophies, credits = 0, 0
			local won = false
			if race.teams then
				local tp = teamPlace[r.team :: number] or #race.teams
				trophies = RACE.teamTrophies[tp] or 1
				won = tp == 1
				if won then
					credits = race.circuit.credits
				end
			elseif r.state == "done" then
				trophies = RACE.trophies[place] or 1
				won = place == 1
				if place == 1 then
					credits = race.circuit.credits * RACE.winCredits
				elseif place <= 3 then
					credits = math.floor(race.circuit.credits * RACE.winCredits / 2)
				end
			end
			if race.training then
				trophies, credits, won = 0, 0, false
			end
			if profile then
				profile.trophies += trophies
				profile.credits += credits
				if won then
					profile.life.wins = (profile.life.wins or 0) + 1
				end
				self.services.GameService:_achievements(player, profile)
				data:Sync(player)
			end
			Remotes.Race:FireClient(player, "Over", {
				standings = rows,
				place = place,
				finished = r.state == "done",
				trophies = trophies,
				credits = credits,
				circuit = race.circuit.name,
				training = race.training,
				private = race.private,
				teams = teamRows,
				myTeam = r.team,
			})
			raceOf[player] = nil
		end
	end
	table.remove(races, table.find(races, race) :: number)
end

-- From GameService's EndRun: the player crossed the line, or left the race (out / time up)
function RaceService:RunEnded(player: Player, distance: number, finished: boolean, profile, raceTime: number?)
	local race = raceOf[player]
	if not race then
		return
	end
	local r = racerOf(race, player)
	if not r or r.state == "done" then
		return
	end
	r.z = math.max(r.z, distance)
	if finished then
		r.state = "done"
		-- the client's crossing time, kept between the fastest possible time and the server's clock
		local elapsed = os.clock() - race.startAt
		local fastest = race.circuit.length / (200 * Config.Run.boostMultiplier * 1.15)
		r.time = math.clamp(raceTime or elapsed, fastest, math.max(fastest, elapsed))
		race.firstFinishAt = race.firstFinishAt or os.clock()
		profile.life.finishes = (profile.life.finishes or 0) + 1
		local best = profile.raceBests[race.circuit.id]
		if not best or r.time < best then
			profile.raceBests[race.circuit.id] = math.floor(r.time * 10) / 10
		end
	elseif r.state ~= "dnf" then
		r.state = "out"
	end
end

-- Did this player cross the finish line? (checked by GameService before trusting `finished`)
function RaceService:CircuitLength(player: Player): number?
	local race = raceOf[player]
	return race and race.circuit.length
end

-- Is a teammate of `r` still flying? (team-race respawn rule)
local function teammateFlying(race: Race, r: Racer): boolean
	for _, other in race.racers do
		if other ~= r and other.team == r.team and other.state == "flying" then
			return true
		end
	end
	return false
end

-- A racer crashed: they're down for the cooldown
local function goDown(r: Racer, now: number)
	r.state = "down"
	r.downUntil = now + RACE.respawnCooldown
	r.crashes += 1
end

-- Cooldown over: respawn, or out (team race with no teammate flying)
local function comeBack(race: Race, r: Racer)
	if race.teams and not teammateFlying(race, r) then
		r.state = "out"
		if r.player then
			Remotes.Race:FireClient(r.player, "Out", {})
		end
	else
		r.state = "flying"
		if r.player then
			Remotes.Race:FireClient(r.player, "Respawn", {})
		end
	end
end

-- May this player race on this circuit? (exists, and unlocked with trophies)
function RaceService:Unlocked(player: Player, circuitId: any): (boolean, string)
	local circuit = Config.circuit(circuitId)
	if circuit.id ~= circuitId then
		return false, "Unknown circuit."
	end
	local profile = self.services.DataService:Get(player)
	local devUnlock = RunService:IsStudio() and player:GetAttribute("DevUnlock") -- (Studio test switch)
	if profile.trophies < circuit.trophies and not devUnlock then
		return false, `{circuit.name} needs {circuit.trophies} ★`
	end
	return true, circuit.id
end

local function leaveQueues(player: Player)
	for _, queue in queues do
		local i = table.find(queue.players, player)
		if i then
			table.remove(queue.players, i)
		end
	end
end

function RaceService:Request(player: Player, action: string, arg: any): (boolean, any)
	if string.sub(action, 1, 4) == "Room" then
		return PrivateRaces.request(player, action, arg, {
			unlocked = function(p, circuitId)
				return self:Unlocked(p, circuitId)
			end,
			racing = function(p)
				return raceOf[p] ~= nil
			end,
			start = function(circuitId, players)
				for _, p in players do
					leaveQueues(p)
				end
				self:StartRace(circuitId, players, nil, true, true)
			end,
		})
	elseif action == "JoinRace" or action == "TrainRace" then
		local ok, message = self:Unlocked(player, arg)
		if not ok then
			return false, message
		end
		if raceOf[player] then
			return false, "Already racing."
		end
		local circuit = Config.circuit(arg)
		leaveQueues(player)
		PrivateRaces.leave(player)
		if action == "TrainRace" then
			-- training: straight away, just you and the bots
			self:StartRace(circuit.id, { player }, nil, true)
			return true, 0
		end
		local queue = queues[circuit.id]
		if not queue or #queue.players == 0 then
			local wait = if RunService:IsStudio() then 3 else RACE.queueSeconds
			queue = { players = {}, startsAt = os.time() + wait }
			queues[circuit.id] = queue
		end
		table.insert(queue.players, player)
		return true, queue.startsAt
	elseif action == "LeaveRace" then
		leaveQueues(player)
		return true, "Left the queue."
	end
	return false, "Unknown race action."
end

function RaceService:Init(services)
	self.services = services
end

function RaceService:_onClient(player: Player, kind: string, x: any, y: any, z: any)
	local race = raceOf[player]
	if not race then
		return
	end
	if kind == "SkipVote" and not race.skipped then
		-- skip the pre-race show when more than half of the racers (real players) vote for it
		race.votes = race.votes or {}
		race.votes[player] = true
		local votes, total = 0, 0
		for _, r in race.racers do
			if r.player and r.player.Parent then
				total += 1
				if race.votes[r.player] then
					votes += 1
				end
			end
		end
		local skip = votes * 2 > total and race.startAt - os.clock() > RACE.launchDelay + 3.5
		if skip then
			race.skipped = true
			race.startAt = os.clock() + 3 + RACE.launchDelay -- 3 s countdown, then the launch
		end
		for _, r in race.racers do
			if r.player and r.player.Parent then
				Remotes.Race:FireClient(r.player, "Votes", { votes = votes, total = total })
				if skip then
					Remotes.Race:FireClient(r.player, "Skip", { startIn = race.startAt - os.clock() })
				end
			end
		end
		return
	end
	local r = racerOf(race, player)
	if not r then
		return
	end
	if kind == "ItemRing" then
		RaceItems.collect(race, r)
	elseif kind == "UseItem" then
		local function number(v: any): number?
			return if typeof(v) == "number" and v == v then v else nil
		end
		RaceItems.use(race, r, number(x), number(y), number(z))
	elseif kind == "Crash" and r.state == "flying" then
		if typeof(x) == "number" then
			r.z = math.clamp(x, 0, race.circuit.length)
		end
		if race.teams then
			goDown(r, os.clock())
		elseif os.clock() >= (r.slowUntil or 0) then
			RaceItems.wreck(race, r, os.clock())
		end
	elseif kind == "Pos" and r.state == "flying" then
		if typeof(x) ~= "number" or typeof(y) ~= "number" or typeof(z) ~= "number" then
			return
		end
		-- no faster than the fastest ship boosting
		local cap = math.max(0, os.clock() - race.startAt) * 200 * Config.Run.boostMultiplier * 1.15 + 40
		r.x, r.y, r.z = math.clamp(x, -1e4, 1e4), math.clamp(y, -1e4, 1e4), math.clamp(z, 0, cap)
	end
end

-- Bots keep the race together: each one aims for its own spot around the leading player (fast bots
-- ahead, slow ones behind) and speeds up or eases off to get there
local function packPace(r: Racer, leadZ: number?): number
	if not leadZ then
		return 1
	end
	local low, high = RACE.botSpeed[1], RACE.botSpeed[2]
	local spot = leadZ + (((r.speed :: number) - low) / (high - low) - 0.6) * RACE.packSpread
	return math.clamp(1 + (spot - r.z) / 500, 0.85, RACE.packBoost)
end

function RaceService:Start()
	Remotes.Race.OnServerEvent:Connect(function(player, kind, x, y, z)
		self:_onClient(player, kind, x, y, z)
	end)
	Players.PlayerRemoving:Connect(function(player)
		leaveQueues(player)
		local race = raceOf[player]
		local r = race and racerOf(race, player)
		if r and (r.state == "flying" or r.state == "down") then
			r.state = "out"
		end
		raceOf[player] = nil
	end)

	local last = os.clock()
	while true do
		task.wait(0.2)
		local now = os.clock()
		local dt = now - last
		last = now
		-- matchmaking: real players first, bots only fill the seats left when the wait is over
		for circuitId, queue in queues do
			if #queue.players > 0 and (os.time() >= queue.startsAt or #queue.players >= RACE.racers) then
				local players = queue.players
				queues[circuitId] = nil
				self:StartRace(circuitId, players)
			end
		end
		for circuitId, queue in squadQueues do
			if os.time() >= queue.startsAt or #queue.squads >= #RACE.teams then
				squadQueues[circuitId] = nil
				local squads = {}
				for _, squad in queue.squads do
					local present = {}
					for _, p in squad.players do
						if p.Parent then
							table.insert(present, p)
						end
					end
					if #present > 0 then
						table.insert(squads, { players = present, galaxy = squad.galaxy })
					end
				end
				if #squads > 0 then
					self:StartTeamRace(circuitId, squads)
				end
			end
		end
		for i = #races, 1, -1 do
			local race = races[i]
			local t = now - race.startAt
			local length = race.circuit.length
			local playersRacing = false
			local anyRacing = false
			local leadZ: number? = nil -- the best placed real player still flying
			for _, r in race.racers do
				if r.player and r.state == "flying" and r.z > (leadZ or -1) then
					leadZ = r.z
				end
			end
			for _, r in race.racers do
				if r.state == "flying" or r.state == "down" then
					anyRacing = true
				end
				if r.state == "down" and now >= (r.downUntil or 0) then
					comeBack(race, r)
				end
				if r.player then
					if r.state == "flying" or r.state == "down" then
						playersRacing = true
					end
				elseif r.state == "flying" and t > 0 then
					-- bots fly at cruise speed with a gentle weave, crash at their crash points
					r.z += (r.speed :: number) * RaceItems.botPace(r, now) * packPace(r, leadZ) * dt
					local w = r.wobble :: number
					r.x = math.sin(t * 0.7 + w) * 25
					r.y = math.cos(t * 0.5 + w * 2) * 15
					local points = r.crashPoints :: { number }
					if points[1] and r.z >= points[1] then
						table.remove(points, 1)
						if race.teams then
							goDown(r, now)
						else
							RaceItems.wreck(race, r, now)
						end
					elseif r.z >= length then
						r.state, r.z, r.time = "done", length, t
						race.firstFinishAt = race.firstFinishAt or now
					end
				end
			end
			if t > 0 and not race.over then
				RaceItems.update(race, dt, now)
			end
			local timeUp = race.firstFinishAt ~= nil and now - race.firstFinishAt > RACE.finishGrace
			if timeUp and playersRacing then
				for _, r in race.racers do
					if r.player and (r.state == "flying" or r.state == "down") then
						r.state = "dnf"
						Remotes.Race:FireClient(r.player, "TimeUp", {})
					end
				end
				playersRacing = false
			end
			-- players who are done spectate for a moment, the bots still flying are then classified
			if not playersRacing then
				race.playersDoneAt = race.playersDoneAt or now
			end
			local botsDone = not anyRacing
				or (race.playersDoneAt ~= nil and now - race.playersDoneAt > RACE.botsGrace)
				or timeUp
			if not playersRacing and botsDone and not race.over then
				self:_finishRace(race)
			else
				local positions = {}
				for _, r in race.racers do
					table.insert(positions, {
						name = r.name,
						ship = r.ship,
						paint = r.paint,
						decor = r.decor,
						team = r.team,
						x = r.x,
						y = r.y,
						z = r.z,
						state = r.state,
					})
				end
				for _, r in race.racers do
					if r.player and r.player.Parent then
						Remotes.Race:FireClient(r.player, "Pos", positions)
					end
				end
			end
		end
	end
end

return RaceService
