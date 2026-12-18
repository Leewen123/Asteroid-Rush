-- The 4 launch pads in the hangar: squads launch together. Step on a pad to join (the first player
-- is the leader); step off to leave. The leader picks the galaxy (one they own), the circuit, the
-- max players (1-4) and friends-only, then LAUNCH: 3 s countdown, and the squad races the
-- leader's circuit together (RaceService; bots fill the rest). Squadmates get each other's results.
--
-- State is replicated through attributes on ReplicatedStorage.Pads.Pad<i>:
--   Leader (name), Members ("a,b"), Max, FriendsOnly, Galaxy, Circuit, LaunchAt (os.time, 0 = none)
-- Client -> server: Request("PadSettings", {galaxy, circuit, max, friendsOnly}), Request("PadLaunch")
-- Server -> client: Remotes.Squad ("Launch", {squad}) / ("Result", {...}) / ("Toast", text)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local H = Config.Hangar
local PAD_RADIUS = 9.5
local COUNTDOWN = 3

local PadService = {}

type Pad = {
	index: number,
	folder: Configuration,
	label: TextLabel,
	members: { Player },
	galaxy: string,
	circuit: string,
	max: number,
	friendsOnly: boolean,
	launchAt: number,
}

local pads: { Pad } = {}
local squadOf: { [Player]: { Player } } = {} -- squad of a run in progress
local friendCache: { [string]: boolean } = {}
local deniedAt: { [Player]: number } = {}

local function isFriends(a: Player, b: Player): boolean
	local key = math.min(a.UserId, b.UserId) .. ":" .. math.max(a.UserId, b.UserId)
	if friendCache[key] == nil then
		local ok, result = pcall(a.IsFriendsWith, a, b.UserId)
		friendCache[key] = ok and result == true
	end
	return friendCache[key]
end

function PadService:_ownsGalaxy(player: Player, id: string): boolean
	local def = Config.galaxy(id)
	if def.id ~= id then
		return false
	end
	local profile = self.services.DataService:Get(player)
	return (profile ~= nil and profile.galaxies[id] == true)
		or (def.pass ~= nil and player:GetAttribute("Pass_" .. def.pass) == true)
end

local function names(list: { Player }): string
	local out = {}
	for _, p in list do
		table.insert(out, p.Name)
	end
	return table.concat(out, ",")
end

function PadService:_publish(pad: Pad)
	local f = pad.folder
	local leader = pad.members[1]
	f:SetAttribute("Leader", if leader then leader.Name else "")
	f:SetAttribute("Members", names(pad.members))
	f:SetAttribute("Max", pad.max)
	f:SetAttribute("FriendsOnly", pad.friendsOnly)
	f:SetAttribute("Galaxy", pad.galaxy)
	f:SetAttribute("Circuit", pad.circuit)
	f:SetAttribute("LaunchAt", pad.launchAt)
	local lock = if pad.friendsOnly then " Friends" else ""
	pad.label.Text = if leader
		then `PAD {pad.index}  ·  {#pad.members}/{pad.max}{lock}\n{Config.circuit(pad.circuit).name}  ·  {Config.galaxy(
			pad.galaxy
		).name}`
		else `PAD {pad.index}\nstep in to start a squad`
end

function PadService:_reset(pad: Pad)
	pad.galaxy = "MilkyWay"
	pad.circuit = "Rookie"
	pad.max = 4
	pad.friendsOnly = false
	pad.launchAt = 0
end

local function padOf(player: Player): Pad?
	for _, pad in pads do
		if table.find(pad.members, player) then
			return pad
		end
	end
	return nil
end

function PadService:_leave(player: Player)
	local pad = padOf(player)
	if not pad then
		return
	end
	table.remove(pad.members, table.find(pad.members, player) :: number)
	if #pad.members == 0 then
		self:_reset(pad)
	end
	self:_publish(pad)
end

function PadService:_join(player: Player, pad: Pad)
	local leader = pad.members[1]
	local denied: string? = nil
	if #pad.members >= pad.max then
		denied = `Pad {pad.index} is full.`
	elseif pad.friendsOnly and leader and not isFriends(player, leader) then
		denied = `Pad {pad.index} is friends-only.`
	elseif pad.launchAt > 0 then
		denied = `Pad {pad.index} is launching.`
	end
	if denied then
		if os.clock() - (deniedAt[player] or 0) > 4 then
			deniedAt[player] = os.clock()
			Remotes.Squad:FireClient(player, "Toast", denied)
		end
		return
	end
	table.insert(pad.members, player)
	if #pad.members == 1 then
		-- the new leader flies their own galaxy by default
		local mine = player:GetAttribute("Galaxy")
		if typeof(mine) == "string" and self:_ownsGalaxy(player, mine) then
			pad.galaxy = mine
		end
	end
	self:_publish(pad)
end

function PadService:_launch(pad: Pad)
	local squad = table.clone(pad.members)
	for i, p in squad do
		-- off the pad, so you come back to the spawn (and don't rejoin the pad) after the run
		if p.Character then
			p.Character:PivotTo(CFrame.new(H.spawn + Vector3.new((i - 2.5) * 2.4, 3, 0)))
		end
		squadOf[p] = squad
		Remotes.Squad:FireClient(p, "Launch", { squad = names(squad) })
	end
	-- team vs team: waits a moment for other squads on the same circuit (bot teams fill the rest)
	self.services.RaceService:QueueSquad(pad.circuit, squad, pad.galaxy)
	table.clear(pad.members)
	self:_reset(pad)
	self:_publish(pad)
end

-- Called by GameService when a run ends: tell the rest of the squad
function PadService:RunEnded(player: Player, distance: number)
	local squad = squadOf[player]
	if not squad then
		return
	end
	squadOf[player] = nil
	for _, p in squad do
		if p ~= player and p.Parent then
			Remotes.Squad:FireClient(
				p,
				"Result",
				{ name = player.DisplayName, distance = math.floor(distance), text = Format.number(distance) }
			)
		end
	end
end

function PadService:Request(player: Player, action: string, arg: any): (boolean, any)
	local pad = padOf(player)
	if not pad or pad.members[1] ~= player then
		return false, "Only the squad leader can do that."
	end
	if pad.launchAt > 0 then
		return false, "Launching..."
	end
	if action == "PadSettings" and typeof(arg) == "table" then
		if typeof(arg.galaxy) == "string" then
			if not self:_ownsGalaxy(player, arg.galaxy) then
				return false, "Unlock that galaxy first ( GALAXY)."
			end
			pad.galaxy = arg.galaxy
		end
		if typeof(arg.circuit) == "string" then
			local circuit = Config.circuit(arg.circuit)
			local profile = self.services.DataService:Get(player)
			if profile.trophies < circuit.trophies then
				return false, ` {circuit.name} needs {circuit.trophies} ★`
			end
			pad.circuit = circuit.id
		end
		if typeof(arg.max) == "number" then
			pad.max = math.clamp(math.floor(arg.max), math.max(1, #pad.members), 4)
		end
		if typeof(arg.friendsOnly) == "boolean" then
			pad.friendsOnly = arg.friendsOnly
		end
		self:_publish(pad)
		return true, "ok"
	elseif action == "PadLaunch" then
		pad.launchAt = os.time() + COUNTDOWN
		self:_publish(pad)
		task.delay(COUNTDOWN, function()
			if pad.launchAt > 0 and #pad.members > 0 then
				self:_launch(pad)
			end
		end)
		return true, "Launching!"
	end
	return false, "Unknown pad action."
end

function PadService:Init(services)
	self.services = services
end

function PadService:Start()
	if Config.MenuMode then
		return -- (no pads in menu mode: nobody walks onto them)
	end
	local root = Instance.new("Folder")
	root.Name = "Pads"
	for i, pos in H.pads do
		local folder = Instance.new("Configuration")
		folder.Name = "Pad" .. i
		folder.Parent = root
		-- floating sign above the pad
		local anchor = Instance.new("Part")
		anchor.Name = "PadSign" .. i
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.Transparency = 1
		anchor.Size = Vector3.one
		anchor.Position = pos + Vector3.new(0, 11, 0)
		anchor.Parent = workspace:WaitForChild("Lobby")
		local board = Instance.new("BillboardGui")
		board.Size = UDim2.fromOffset(300, 80)
		board.MaxDistance = 140
		board.Parent = anchor
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.TextScaled = true
		label.TextColor3 = Color3.fromRGB(255, 200, 90)
		label.TextStrokeTransparency = 0.2
		label.Parent = board
		local pad: Pad = {
			index = i,
			folder = folder,
			label = label,
			members = {},
			galaxy = "MilkyWay",
			circuit = "Rookie",
			max = 4,
			friendsOnly = false,
			launchAt = 0,
		}
		pads[i] = pad
		self:_publish(pad)
	end
	root.Parent = ReplicatedStorage

	Players.PlayerRemoving:Connect(function(player)
		self:_leave(player)
		squadOf[player] = nil
		deniedAt[player] = nil
	end)

	-- who stands on which pad (4 Hz)
	while true do
		task.wait(0.25)
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local on: Pad? = nil
			if hrp and not self.services.GameService:IsRunning(player) then
				for _, pad in pads do
					local center = H.pads[pad.index]
					local flat = Vector3.new(hrp.Position.X - center.X, 0, hrp.Position.Z - center.Z)
					if flat.Magnitude < PAD_RADIUS and math.abs(hrp.Position.Y - center.Y) < 8 then
						on = pad
						break
					end
				end
			end
			local current = padOf(player)
			if current ~= on then
				if current then
					self:_leave(player)
				end
				if on then
					self:_join(player, on)
				end
			end
		end
	end
end

return PadService
