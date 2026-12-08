-- Server bootstrap: Init every service, then Start them in order.

local Services = script:WaitForChild("Services")

local ORDER = {
	"DataService",
	"LobbyService",
	"MonetizationService",
	"GameService",
	"LeaderboardService",
	"RaceService",
	"PadService",
	"GiftService",
}

local services = {}
for _, name in ORDER do
	services[name] = require(Services:WaitForChild(name))
end
for _, name in ORDER do
	services[name]:Init(services)
end
for _, name in ORDER do
	task.spawn(services[name].Start, services[name])
end
print(`[Asteroid Rush] server started ({#ORDER} services)`)
