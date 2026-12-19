-- Robux purchases (Config.Monetization): game passes give lasting perks (attribute Pass_<key>),
-- developer products give credits through ProcessReceipt. Inert while the ids are 0.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local MonetizationService = {}

local RECEIPTS_KEPT = 100 -- purchase ids remembered in a profile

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
			-- (a one-per-player pack is no longer offered once bought; if a second purchase slips
			-- through anyway it was paid for, so its credits are still given)
			profile.credits += product.credits or 0
			if product.once then
				profile.packs[key] = true
			end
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
	-- A purchase only counts once its content AND its id are stored in the same save. Until then
	-- Roblox keeps the purchase open and calls this again (next join at the latest); the id in the
	-- profile stops it from being given twice.
	MarketplaceService.ProcessReceipt = function(receipt)
		local player = Players:GetPlayerByUserId(receipt.PlayerId)
		local data = self.services.DataService
		local deadline = os.clock() + 60
		while player and player.Parent and not data:Get(player) and os.clock() < deadline do
			task.wait(0.5) -- still loading
		end
		local profile = player and data:Get(player)
		local testing = RunService:IsStudio() -- (test purchases; Studio usually can't save)
		if not profile or not (data:CanSave(player) or testing) then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		if not table.find(profile.receipts, receipt.PurchaseId) then
			local given = false
			for _, product in Config.Monetization.products do
				if product.id ~= 0 and product.id == receipt.ProductId then
					given = self:Grant(player, product.key)
					break
				end
			end
			if not given then
				return Enum.ProductPurchaseDecision.NotProcessedYet
			end
			table.insert(profile.receipts, receipt.PurchaseId)
			while #profile.receipts > RECEIPTS_KEPT do
				table.remove(profile.receipts, 1)
			end
		end
		if data:Save(player) or testing then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
end

return MonetizationService
