-- Daily gifts (Config.Gifts): one gift per day, claimed with the CLAIM button in the Free Gifts
-- panel. Day 1, Day 2... while you come back every day (UTC days); miss a day and the streak
-- restarts at Day 1; after the last day it loops. Saved in the profile (profile.daily).
-- Player attributes for the panel: GiftStreak (gifts claimed in the current streak),
-- GiftReady (today's gift can be claimed), GiftNextAt (unix time of the next day).
-- VIP pass: Config.VipDaily more credits a day, with its own button (VipReady, profile.daily.vipDay).
-- (Replaces the old automatic daily login reward.)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local GiftService = {}

local function today(): number
	return math.floor(os.time() / 86400)
end

-- the streak as it stands today: gone if the last claim was before yesterday
local function liveStreak(profile): number
	local day = profile.daily.day or 0
	if day < today() - 1 then
		return 0
	end
	return profile.daily.streak or 0
end

function GiftService:Init(services)
	self.services = services
end

function GiftService:_publish(player: Player)
	local profile = self.services.DataService:Get(player)
	if not profile then
		return
	end
	-- (Studio test switch: DevGifts makes today's gift claimable again)
	local devGifts = RunService:IsStudio() and player:GetAttribute("DevGifts")
	player:SetAttribute("GiftStreak", liveStreak(profile))
	player:SetAttribute("GiftReady", devGifts or (profile.daily.day or 0) < today())
	player:SetAttribute("VipReady", (profile.daily.vipDay or 0) < today())
	player:SetAttribute("GiftNextAt", (today() + 1) * 86400)
end

function GiftService:Start()
	task.spawn(function()
		while true do
			for _, player in Players:GetPlayers() do
				self:_publish(player)
			end
			task.wait(5)
		end
	end)
end

function GiftService:Claim(player: Player): (boolean, string)
	local profile = self.services.DataService:Get(player)
	if not profile then
		return false, "Loading..."
	end
	local devGifts = RunService:IsStudio() and player:GetAttribute("DevGifts")
	local day = today()
	if (profile.daily.day or 0) >= day and not devGifts then
		return false, "Come back tomorrow!"
	end
	local streak = liveStreak(profile) + 1
	local slot = (streak - 1) % #Config.Gifts + 1
	local reward = Config.Gifts[slot]
	profile.daily.streak = streak
	profile.daily.day = day
	profile.credits += reward
	self.services.DataService:Sync(player)
	if devGifts then
		player:SetAttribute("DevGifts", nil)
	end
	self:_publish(player)
	return true, `Day {slot}: +{reward} credits`
end

function GiftService:ClaimVip(player: Player): (boolean, string)
	local profile = self.services.DataService:Get(player)
	if not profile then
		return false, "Loading..."
	elseif not self.services.MonetizationService:HasPass(player, "VIP") then
		return false, "This bonus comes with the VIP pass."
	elseif (profile.daily.vipDay or 0) >= today() then
		return false, "Come back tomorrow!"
	end
	profile.daily.vipDay = today()
	profile.credits += Config.VipDaily
	self.services.DataService:Sync(player)
	self:_publish(player)
	return true, `VIP bonus: +{Config.VipDaily} credits`
end

return GiftService
