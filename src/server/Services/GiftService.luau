-- Free gifts (simulator-style session rewards, Config.Gifts): each gift unlocks after you have
-- been in the server for its number of minutes; claim it for credits. Leaving resets the timer.
-- Player attributes: SessionStart (server time, workspace:GetServerTimeNow()) and GiftsClaimed
-- (comma list of claimed gift numbers). Claims are validated here.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local GiftService = {}

local claimed: { [Player]: { [number]: boolean } } = {}

local function start(player: Player)
	claimed[player] = {}
	player:SetAttribute("SessionStart", workspace:GetServerTimeNow())
	player:SetAttribute("GiftsClaimed", "")
end

function GiftService:Init(services)
	self.services = services
end

function GiftService:Start()
	Players.PlayerAdded:Connect(start)
	for _, player in Players:GetPlayers() do
		start(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		claimed[player] = nil
	end)
end

function GiftService:Claim(player: Player, index: any): (boolean, string)
	local gift = typeof(index) == "number" and Config.Gifts[index]
	local done = claimed[player]
	if not gift or not done then
		return false, "Unknown gift."
	end
	if done[index] then
		return false, "Already claimed."
	end
	local elapsed = workspace:GetServerTimeNow() - (player:GetAttribute("SessionStart") or math.huge)
	-- (Studio test switch: DevGifts unlocks every gift)
	local devGifts = RunService:IsStudio() and player:GetAttribute("DevGifts")
	if elapsed < gift.minutes * 60 - 1 and not devGifts then
		return false, "Not ready yet."
	end
	local profile = self.services.DataService:Get(player)
	if not profile then
		return false, "Loading..."
	end
	done[index] = true
	profile.credits += gift.credits
	self.services.DataService:Sync(player)
	local list = {}
	for i in done do
		table.insert(list, tostring(i))
	end
	player:SetAttribute("GiftsClaimed", table.concat(list, ","))
	return true, `+{gift.credits} credits`
end

return GiftService
