-- Requests from clients: buying / selecting ships and reporting finished runs. Runs are simulated
-- on the client (instant response at high speed); the server checks the numbers are plausible
-- for the ship and time flown before paying out.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local R = Config.Run

local GameService = {}

local runStarted: { [Player]: number } = {}

function GameService:_endRun(player: Player, result)
	local data = self.services.DataService
	local profile = data:Get(player)
	local started = runStarted[player]
	runStarted[player] = nil
	if not profile or not started or typeof(result) ~= "table" then
		return false, "No run in progress."
	end
	local duration = os.clock() - started
	local ship = Config.ship(profile.ship)
	local distance = math.clamp(tonumber(result.distance) or 0, 0, duration * ship.maxSpeed * 1.1 + 50)
	local crystals = math.clamp(math.floor(tonumber(result.crystals) or 0), 0, math.floor(distance / R.slab) + 1)
	local nearMisses = math.clamp(math.floor(tonumber(result.nearMissCredits) or 0), 0, math.floor(distance / 4))

	local earned = math.floor(distance / R.creditsPerStuds) + crystals * R.crystalValue + nearMisses
	profile.credits += earned
	profile.crystals += crystals
	profile.runs += 1
	local newBest = distance > profile.best
	if newBest then
		profile.best = math.floor(distance)
	end
	data:Sync(player)
	return true, { earned = earned, distance = math.floor(distance), best = profile.best, newBest = newBest }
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
	profile.ship = id
	data:Sync(player)
	return true, `Bought the {ship.name}!`
end

function GameService:Init(services)
	self.services = services
end

function GameService:Start()
	Remotes.Request.OnServerInvoke = function(player, action, arg)
		if not self.services.DataService:Get(player) then
			return false, "Loading..."
		end
		if action == "StartRun" then
			runStarted[player] = os.clock()
			return true, Config.ship(self.services.DataService:Get(player).ship).id
		elseif action == "EndRun" then
			return self:_endRun(player, arg)
		elseif action == "Ship" and typeof(arg) == "string" then
			return self:_buy(player, arg)
		end
		return false, "Unknown request."
	end
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		runStarted[player] = nil
	end)
end

return GameService
