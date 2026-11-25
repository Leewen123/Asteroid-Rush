-- Builds the lobby: a space-station launch deck with neon trim, a big sign and a night sky full
-- of stars. Players spawn here between runs (the runs themselves are client-side, far above).

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local LobbyService = {}

local function part(props): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		if k ~= "Parent" then
			(p :: any)[k] = v
		end
	end
	p.Parent = props.Parent
	return p
end

function LobbyService:Init(services)
	self.services = services
end

function LobbyService:Start()
	local folder = Instance.new("Folder")
	folder.Name = "Lobby"
	part({
		Name = "Deck",
		Size = Vector3.new(120, 2, 120),
		Position = Vector3.new(0, -1, 0),
		Color = Color3.fromRGB(45, 50, 65),
		Material = Enum.Material.DiamondPlate,
		Parent = folder,
	})
	for _, edge in { { 0, 60, 120, 1 }, { 0, -60, 120, 1 }, { 60, 0, 1, 120 }, { -60, 0, 1, 120 } } do
		part({
			Name = "Trim",
			Size = Vector3.new(edge[3], 0.6, edge[4]),
			Position = Vector3.new(edge[1], 0.2, edge[2]),
			Color = Color3.fromRGB(60, 180, 255),
			Material = Enum.Material.Neon,
			Parent = folder,
		})
	end
	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.Position = Vector3.new(0, 0.5, 20)
	spawn.Color = Color3.fromRGB(60, 180, 255)
	spawn.Material = Enum.Material.Neon
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = folder
	folder.Parent = workspace

	-- Lobby sky: the free Milky Way galaxy (skyboxes need daytime lighting: ClockTime 14 in the
	-- project file; at night Roblox dims them to almost black)
	local sky = Lighting:FindFirstChildOfClass("Sky") or Instance.new("Sky")
	for face, id in Config.galaxy("MilkyWay").sky do
		(sky :: any)["Skybox" .. face] = id
	end
	sky.StarCount = 0
	sky.CelestialBodiesShown = false
	sky.Parent = Lighting
end

return LobbyService
