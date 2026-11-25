-- Battle-royale races on the 4 circuits (Config.Circuits). Racers fly the same seeded asteroid
-- field to the finish line; a crash eliminates you; first across the line wins. Bots fill every
-- race up to Config.Race.racers (shown with a 🤖), so there is always a race even when alone.
--
-- Client -> server: Request("JoinRace", circuitId) / Request("LeaveRace")
--                   Remotes.Race:FireServer("Pos", x, y, z)          (5 Hz while flying)
-- Server -> client: Remotes.Race ("Queue", {circuit, count, startsAt}) / ("Start", {...})
--                   ("Pos", { {name, ship, x, y, z, out, done} ... }) / ("Over", {standings, place, trophies, credits})
-- GameService calls RunEnded(player, distance, finished) from EndRun.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local RACE = Config.Race

local RaceService = {}

type Racer = {
	name: string,
	player: Player?,
	ship: string,
	paint: string?,
	decor: string?,
	x: number,
	y: number,
	z: number,
	state: string, -- "flying" | "done" (crossed the line) | "out" (crashed)
	time: number?, -- finish time (s)
	-- bots
	speed: number?,
	crashAt: number?,
	wobble: number?,
}

type Race = {
	circuit: any,
	seed: number,
	startAt: number,
	racers: { Racer },
	over: boolean,
	training: boolean, -- alone against bots: no trophies, no prize
	votes: { [Player]: boolean }?, -- skip-the-show votes
	skipped: boolean?,
}

local queues: { [string]: { players: { Player }, startsAt: number } } = {}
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

-- Bots: a cruise speed, a lateral wobble, and (maybe) the distance where they crash
local function addBots(race: Race)
	local rng = Random.new(race.seed)
	local names = table.clone(RACE.botNames)
	local ships = {}
	for _, ship in Config.Ships do
		table.insert(ships, ship.id)
	end
	while #race.racers < RACE.racers do
		local name = table.remove(names, rng:NextInteger(1, #names)) :: string
		local crash = rng:NextNumber() < (RACE.botCrash[race.circuit.id] or 0.4)
		table.insert(race.racers, {
			name = "🤖 " .. name,
			ship = ships[rng:NextInteger(1, #ships)],
			paint = Config.Paints[rng:NextInteger(1, #Config.Paints)].id,
			decor = Config.Decors[rng:NextInteger(1, #Config.Decors)].id,
			x = rng:NextNumber(-30, 30),
			y = rng:NextNumber(-20, 20),
			z = 0,
			state = "flying",
			speed = rng:NextNumber(RACE.botSpeed[1], RACE.botSpeed[2]),
			crashAt = if crash then race.circuit.length * rng:NextNumber(0.15, 0.95) else nil,
			wobble = rng:NextNumber(0, 10),
		})
	end
end

function RaceService:StartRace(circuitId: string, players: { Player }, galaxy: string?, training: boolean?)
	local circuit = Config.circuit(circuitId)
	local race: Race = {
		circuit = circuit,
		seed = math.random(1, 1e6),
		startAt = os.clock() + RACE.launchDelay + (if training then RACE.trainingIntroSeconds else RACE.introSeconds),
		racers = {},
		over = false,
		training = training == true,
	}
	for _, player in players do
		table.insert(race.racers, {
			name = player.DisplayName,
			player = player,
			ship = player:GetAttribute("Ship") or "Scout",
			paint = player:GetAttribute("Paint"),
			decor = player:GetAttribute("Decor"),
			x = 0,
			y = 0,
			z = 0,
			state = "flying",
		})
		raceOf[player] = race
	end
	addBots(race)
	table.insert(races, race)
	local list = {}
	for _, r in race.racers do
		table.insert(list, { name = r.name, ship = r.ship, paint = r.paint, decor = r.decor })
	end
	for _, player in players do
		self.services.GameService:BeginRun(player, "Classic")
		Remotes.Race:FireClient(player, "Start", {
			seed = race.seed,
			circuit = circuit.id,
			galaxy = galaxy or player:GetAttribute("Galaxy"),
			racers = list,
			training = race.training,
			startIn = race.startAt - os.clock(),
		})
	end
end

-- Place every racer: finishers by time, then the eliminated by distance flown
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
	-- bots still flying when the last player is done: they finish or crash as planned
	for _, r in race.racers do
		if not r.player and r.state == "flying" then
			if r.crashAt then
				r.state, r.z = "out", r.crashAt
			else
				r.state = "done"
				r.time = race.circuit.length / (r.speed :: number)
			end
		end
	end
	local order = standings(race)
	local table_ = {}
	for place, r in order do
		table.insert(table_, {
			place = place,
			name = r.name,
			state = r.state,
			time = r.time,
			distance = math.floor(math.min(r.z, race.circuit.length)),
		})
	end
	local data = self.services.DataService
	for place, r in order do
		local player = r.player
		if player and player.Parent then
			local profile = data:Get(player)
			local trophies = if r.state == "done" then (RACE.trophies[place] or 1) else RACE.eliminated
			local credits = 0
			if race.training then
				trophies = 0
			end
			if r.state == "done" and place == 1 then
				credits = race.circuit.credits * RACE.winCredits
			elseif r.state == "done" and place <= 3 then
				credits = math.floor(race.circuit.credits * RACE.winCredits / 2)
			end
			if race.training then
				credits = 0
			end
			if profile then
				profile.trophies += trophies
				profile.credits += credits
				if r.state == "done" and place == 1 and not race.training then
					profile.life.wins = (profile.life.wins or 0) + 1
				end
				self.services.GameService:_achievements(player, profile)
				data:Sync(player)
			end
			Remotes.Race:FireClient(player, "Over", {
				standings = table_,
				place = place,
				finished = r.state == "done",
				trophies = trophies,
				credits = credits,
				circuit = race.circuit.name,
				training = race.training,
			})
			raceOf[player] = nil
		end
	end
	table.remove(races, table.find(races, race) :: number)
end

-- From GameService's EndRun: the player crossed the line or crashed
function RaceService:RunEnded(player: Player, distance: number, finished: boolean, profile, raceTime: number?)
	local race = raceOf[player]
	if not race then
		return
	end
	local r = racerOf(race, player)
	if not r or r.state ~= "flying" then
		return
	end
	r.z = distance
	if finished then
		r.state = "done"
		-- the client's crossing time, kept between the fastest possible time and the server's clock
		local elapsed = os.clock() - race.startAt
		local fastest = race.circuit.length / (200 * Config.Run.boostMultiplier * 1.15)
		r.time = math.clamp(raceTime or elapsed, fastest, math.max(fastest, elapsed))
		profile.life.finishes = (profile.life.finishes or 0) + 1
		local best = profile.raceBests[race.circuit.id]
		if not best or r.time < best then
			profile.raceBests[race.circuit.id] = math.floor(r.time * 10) / 10
		end
	else
		r.state = "out"
	end
end

-- Did this player cross the finish line? (checked by GameService before trusting `finished`)
function RaceService:CircuitLength(player: Player): number?
	local race = raceOf[player]
	return race and race.circuit.length
end

function RaceService:Request(player: Player, action: string, arg: any): (boolean, any)
	if action == "JoinRace" or action == "TrainRace" then
		local circuit = Config.circuit(arg)
		if circuit.id ~= arg then
			return false, "Unknown circuit."
		end
		local profile = self.services.DataService:Get(player)
		if profile.trophies < circuit.trophies then
			return false, `🔒 {circuit.name} needs {circuit.trophies} 🏆`
		end
		if raceOf[player] then
			return false, "Already racing."
		end
		for _, queue in queues do
			local i = table.find(queue.players, player)
			if i then
				table.remove(queue.players, i)
			end
		end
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
		for _, queue in queues do
			local i = table.find(queue.players, player)
			if i then
				table.remove(queue.players, i)
			end
		end
		return true, "Left the queue."
	end
	return false, "Unknown race action."
end

function RaceService:Init(services)
	self.services = services
end

function RaceService:Start()
	Remotes.Race.OnServerEvent:Connect(function(player, kind, x, y, z)
		local race = raceOf[player]
		if kind == "SkipVote" and race and not race.skipped then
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
		if kind ~= "Pos" or not race or typeof(x) ~= "number" or typeof(y) ~= "number" or typeof(z) ~= "number" then
			return
		end
		local r = racerOf(race, player)
		if r and r.state == "flying" then
			-- no faster than the fastest ship boosting
			local cap = math.max(0, os.clock() - race.startAt) * 200 * Config.Run.boostMultiplier * 1.15 + 40
			r.x, r.y, r.z = math.clamp(x, -1e4, 1e4), math.clamp(y, -1e4, 1e4), math.clamp(z, 0, cap)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		for _, queue in queues do
			local i = table.find(queue.players, player)
			if i then
				table.remove(queue.players, i)
			end
		end
		local race = raceOf[player]
		local r = race and racerOf(race, player)
		if r and r.state == "flying" then
			r.state = "out"
		end
		raceOf[player] = nil
	end)

	while true do
		task.wait(0.2)
		local now = os.clock()
		-- matchmaking: start queued races
		for circuitId, queue in queues do
			-- real players first: bots only fill the seats left when the wait is over
			if #queue.players > 0 and (os.time() >= queue.startsAt or #queue.players >= RACE.racers) then
				local players = queue.players
				queues[circuitId] = nil
				self:StartRace(circuitId, players)
			end
		end
		for i = #races, 1, -1 do
			local race = races[i]
			local t = now - race.startAt
			local length = race.circuit.length
			local playersFlying = false
			for _, r in race.racers do
				if r.player then
					if r.state == "flying" then
						playersFlying = true
					end
				elseif r.state == "flying" and t > 0 then
					-- bots fly at cruise speed with a gentle weave, then crash or cross the line
					r.z = (r.speed :: number) * t
					local w = r.wobble :: number
					r.x = math.sin(t * 0.7 + w) * 25
					r.y = math.cos(t * 0.5 + w * 2) * 15
					if r.crashAt and r.z >= r.crashAt then
						r.state, r.z = "out", r.crashAt
					elseif r.z >= length then
						r.state, r.z, r.time = "done", length, length / (r.speed :: number)
					end
				end
			end
			if not playersFlying and not race.over then
				self:_finishRace(race)
			else
				local positions = {}
				for _, r in race.racers do
					table.insert(positions, {
						name = r.name,
						ship = r.ship,
						paint = r.paint,
						decor = r.decor,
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
