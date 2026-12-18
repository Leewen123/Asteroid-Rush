-- Robux purchases (Config.Monetization): game passes give lasting perks (attribute Pass_<key>),
-- developer products give credits through ProcessReceipt. Inert while the ids are 0.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local MonetizationService = {}

local granted: { [string]: boolean } = {} -- receipt ids already handled this server

function MonetizationService:HasPass(player: Player, key: string): boolean
	return player:GetAttribute("Pass_" .. key) == true
end

function MonetizationService:_checkPasses(player: Player)
	for _, pass in Config.Monetization.passes do
		if pass.id ~= 0 then
			local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass.id)
			if ok and owns then
				player:SetAttribute("Pass_" .. pass.key, true)
			end
		end
	end
end

-- Give a pack's contents (credits, and the asteroid style / skybox of bundles); equips the new items
function MonetizationService:Grant(player: Player, key: string): (boolean, string)
	local data = self.services.DataService
	local profile = data:Get(player)
	if not profile then
		return false, "Profile not loaded."
	end
	for _, product in Config.Monetization.products do
		if product.key == key then
			profile.credits += product.credits or 0
			if product.rockStyle then
				profile.rockStyles[product.rockStyle] = true
				profile.rockStyle = product.rockStyle
			end
			if product.galaxy then
				profile.galaxies[product.galaxy] = true
				profile.galaxy = product.galaxy
			end
			data:Sync(player)
			player:SetAttribute("LastPack", key) -- (the client plays the reward animation)
			return true, `{product.name} received!`
		end
	end
	return false, "Unknown pack."
end

function MonetizationService:Init(services)
	self.services = services
end

function MonetizationService:Start()
	Players.PlayerAdded:Connect(function(player)
		self:_checkPasses(player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(self._checkPasses, self, player)
	end
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if not purchased then
			return
		end
		for _, pass in Config.Monetization.passes do
			if pass.id == passId then
				player:SetAttribute("Pass_" .. pass.key, true)
			end
		end
	end)
	MarketplaceService.ProcessReceipt = function(receipt)
		if granted[receipt.PurchaseId] then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		local player = Players:GetPlayerByUserId(receipt.PlayerId)
		local data = self.services.DataService
		local profile = player and data:Get(player)
		if not profile then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		for _, product in Config.Monetization.products do
			if product.id == receipt.ProductId then
				self:Grant(player :: Player, product.key)
				granted[receipt.PurchaseId] = true
				return Enum.ProductPurchaseDecision.PurchaseGranted
			end
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
end

return MonetizationService
