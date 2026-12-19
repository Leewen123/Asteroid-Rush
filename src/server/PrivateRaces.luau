-- Private races: a player opens a room and gets a code to give to friends; whoever enters the code
-- joins the room and the host starts the race (only the people in the room: no bots, no trophies).
--
-- Friends are often on another server of the game: every code is also written in a MemoryStore with
-- the server it lives on, and entering it there teleports the friend to that server, straight into
-- the room. The room stays open after a race, so the group can go again.
--
-- Requests (through RaceService:Request), all return (ok, message):
--   RoomCreate(circuitId)  RoomJoin(code)  RoomStart  RoomLeave  RoomCircuit(circuitId)
--   RoomArrive  (a client that just loaded: join the room its teleport was for)
-- Server -> client: Remotes.Race "Room" { code, circuit, host, players = { names }, isHost } or nil

local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local PrivateRaces = {}

local LETTERS = "BCDFGHJKLMNPQRSTVWXZ" -- (no vowels: a code never spells a word)
local LENGTH = 5
local KEEP = 3600 -- s a code lives in the MemoryStore without being refreshed
local JOIN_EVERY = 1.5 -- s between two tries of the same player (no guessing codes)

type Room = { code: string, circuit: string, players: { Player } } -- players[1] = the host

local rooms: { [string]: Room } = {}
local roomOf: { [Player]: Room } = {}
local lastTry: { [Player]: number } = {}
local arrived: { [Player]: boolean } = {}

local directory: MemoryStoreHashMap? = nil
do
	local ok, map = pcall(MemoryStoreService.GetHashMap, MemoryStoreService, "PrivateRaces_v1")
	directory = if ok then map else nil
end

local function publish(code: string)
	if directory and game.JobId ~= "" then
		local ok, err = pcall(directory.SetAsync, directory, code, game.JobId, KEEP)
		if not ok then
			warn("[PrivateRaces] code only works on this server:", err)
		end
	end
end

local function unpublish(code: string)
	if directory and game.JobId ~= "" then
		pcall(directory.RemoveAsync, directory, code)
	end
end

local function tell(room: Room)
	local names = {}
	for _, p in room.players do
		table.insert(names, p.DisplayName)
	end
	for i, p in room.players do
		Remotes.Race:FireClient(p, "Room", {
			code = room.code,
			circuit = room.circuit,
			host = names[1],
			players = names,
			isHost = i == 1,
		})
	end
end

function PrivateRaces.leave(player: Player)
	local room = roomOf[player]
	if not room then
		return
	end
	roomOf[player] = nil
	table.remove(room.players, table.find(room.players, player) :: number)
	if player.Parent then
		Remotes.Race:FireClient(player, "Room", nil)
	end
	if #room.players == 0 then
		rooms[room.code] = nil
		task.spawn(unpublish, room.code)
	else
		tell(room) -- (the next player is the host now)
	end
end

local function enter(player: Player, room: Room): (boolean, string)
	if #room.players >= Config.Race.racers then
		return false, "That room is full."
	end
	if roomOf[player] ~= room then
		PrivateRaces.leave(player)
		roomOf[player] = room
		table.insert(room.players, player)
	end
	tell(room)
	return true, room.code
end

-- The code is on another server: send the player there
local function travel(player: Player, code: string): (boolean, string)
	if not directory then
		return false, "No room with that code."
	end
	local ok, server = pcall(directory.GetAsync, directory, code)
	if not ok then
		return false, "Codes don't answer right now. Try again."
	elseif typeof(server) ~= "string" or server == game.JobId then
		return false, "No room with that code."
	end
	local options = Instance.new("TeleportOptions")
	options.ServerInstanceId = server
	options:SetTeleportData({ room = code })
	local sent = pcall(TeleportService.TeleportAsync, TeleportService, game.PlaceId, { player }, options)
	if not sent then
		return false, "Couldn't reach your friend's server. Try again."
	end
	return true, "Joining your friend's server..."
end

-- `api` = { unlocked(player, circuitId) -> boolean, message, racing(player) -> boolean,
--           start(circuitId, players) }
function PrivateRaces.request(player: Player, action: string, arg: any, api): (boolean, any)
	local room = roomOf[player]
	if action == "RoomLeave" then
		PrivateRaces.leave(player)
		return true, "Left the room."
	elseif action == "RoomArrive" then
		if arrived[player] then
			return false, ""
		end
		arrived[player] = true
		local data = player:GetJoinData().TeleportData
		local code = if typeof(data) == "table" then data.room else nil
		if typeof(code) ~= "string" then
			return false, ""
		elseif not rooms[code] then
			return false, "That room has just closed."
		end
		return enter(player, rooms[code])
	end
	if api.racing(player) then
		return false, "Already racing."
	end
	if action == "RoomCreate" then
		local ok, message = api.unlocked(player, arg)
		if not ok then
			return false, message
		end
		PrivateRaces.leave(player)
		local code
		repeat
			code = ""
			for _ = 1, LENGTH do
				local i = math.random(1, #LETTERS)
				code ..= LETTERS:sub(i, i)
			end
		until not rooms[code]
		rooms[code] = { code = code, circuit = arg, players = {} }
		task.spawn(publish, code)
		return enter(player, rooms[code])
	elseif action == "RoomJoin" then
		local now = os.clock()
		if now - (lastTry[player] or -100) < JOIN_EVERY then
			return false, "One moment..."
		end
		lastTry[player] = now
		local code = if typeof(arg) == "string" then arg:sub(1, 20):upper():gsub("[^A-Z]", "") else ""
		if #code ~= LENGTH then
			return false, `A code has {LENGTH} letters.`
		end
		if rooms[code] then
			return enter(player, rooms[code])
		end
		return travel(player, code)
	end
	if not room or room.players[1] ~= player then
		return false, "Only the host can do that."
	end
	if action == "RoomCircuit" then
		local ok, message = api.unlocked(player, arg)
		if not ok then
			return false, message
		end
		room.circuit = arg
		tell(room)
		return true, arg
	elseif action == "RoomStart" then
		local ready = {}
		for _, p in room.players do
			if not api.racing(p) then
				table.insert(ready, p)
			end
		end
		if #ready < #room.players then
			return false, "Some friends are still finishing the last race."
		end
		api.start(room.circuit, ready)
		return true, ""
	end
	return false, "Unknown room action."
end

Players.PlayerRemoving:Connect(function(player)
	PrivateRaces.leave(player)
	lastTry[player], arrived[player] = nil, nil
end)

-- keep the codes of open rooms alive
task.spawn(function()
	while true do
		task.wait(KEEP / 2)
		for code in rooms do
			publish(code)
		end
	end
end)

game:BindToClose(function()
	for code in rooms do
		task.spawn(unpublish, code)
	end
end)

return PrivateRaces
