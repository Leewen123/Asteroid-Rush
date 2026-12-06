-- Lobby leaderboard: a big board with the top 10 best distances. Global (OrderedDataStore)
-- when DataStores work (published game), otherwise the players in this server.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)

local LeaderboardService = {}

local store: OrderedDataStore? = nil
local rows: { TextLabel } = {}
local footer: TextLabel
local names: { [number]: string } = {}

local function nameOf(userId: number): string
	if not names[userId] then
		local player = Players:GetPlayerByUserId(userId)
		if player then
			names[userId] = player.DisplayName
		else
			local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
			names[userId] = if ok then name else "?"
		end
	end
	return names[userId]
end

function LeaderboardService:_build()
	local board = Instance.new("Part")
	board.Name = "Leaderboard"
	board.Anchored = true
	board.Size = Vector3.new(30, 20, 1)
	-- off to the side of the deck, clear of the menu title
	board.CFrame = CFrame.new(0, 32, Config.Hangar.size.Z / 2 - 3) * CFrame.Angles(0, math.rad(180), 0) -- above the catwalk, facing the bay
	board.Color = Color3.fromRGB(15, 15, 30)
	board.Parent = workspace:WaitForChild("Lobby")
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.CanvasSize = Vector2.new(600, 400)
	gui.LightInfluence = 0
	gui.Parent = board
	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0, 60)
	title.BackgroundTransparency = 1
	title.Text = "🏆 TOP PILOTS"
	title.Font = Enum.Font.LuckiestGuy
	title.TextSize = 48
	title.TextColor3 = Color3.fromRGB(255, 205, 90)
	title.Parent = gui
	for i = 1, 10 do
		local row = Instance.new("TextLabel")
		row.Size = UDim2.new(1, -40, 0, 30)
		row.Position = UDim2.fromOffset(20, 60 + (i - 1) * 31)
		row.BackgroundTransparency = 1
		row.Font = Enum.Font.FredokaOne
		row.TextSize = 26
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextColor3 = if i == 1
			then Color3.fromRGB(255, 215, 80)
			elseif i <= 3 then Color3.fromRGB(220, 225, 240)
			else Color3.fromRGB(160, 165, 190)
		row.Text = ""
		row.Parent = gui
		rows[i] = row
	end
	footer = Instance.new("TextLabel")
	footer.Size = UDim2.new(1, 0, 0, 20)
	footer.Position = UDim2.new(0, 0, 1, -22)
	footer.BackgroundTransparency = 1
	footer.Font = Enum.Font.FredokaOne
	footer.TextSize = 16
	footer.TextColor3 = Color3.fromRGB(120, 125, 150)
	footer.Parent = gui
end

function LeaderboardService:Refresh()
	local entries, global = {}, false
	local data = self.services.DataService
	if store then
		for _, player in Players:GetPlayers() do
			local profile = data:Get(player)
			if profile and profile.best > 0 then
				pcall(store.SetAsync, store, tostring(player.UserId), math.floor(profile.best))
			end
		end
		local ok, pages = pcall(store.GetSortedAsync, store, false, 10)
		if ok then
			global = true
			for _, entry in pages:GetCurrentPage() do
				table.insert(entries, { userId = tonumber(entry.key), best = entry.value })
			end
		end
	end
	if not global then
		for _, player in Players:GetPlayers() do
			local profile = data:Get(player)
			if profile then
				table.insert(entries, { userId = player.UserId, best = profile.best })
			end
		end
		table.sort(entries, function(a, b)
			return a.best > b.best
		end)
	end
	for i, row in rows do
		local entry = entries[i]
		row.Text = if entry then `#{i}   {nameOf(entry.userId)}   {Format.number(entry.best)} m` else ""
	end
	footer.Text = if global then "Best distance · all servers" else "Best distance · this server"
end

function LeaderboardService:Init(services)
	self.services = services
end

function LeaderboardService:Start()
	local ok, result = pcall(DataStoreService.GetOrderedDataStore, DataStoreService, "BestDistance_v1")
	store = if ok then result else nil
	self:_build()
	task.spawn(function()
		while true do
			task.wait(5)
			self:Refresh()
			task.wait(25)
		end
	end)
end

return LeaderboardService
