-- Enforces the art direction's strict palette and materials (ART_DIRECTION.md) on built worlds.
-- Style.enforce(folder) snaps every part to the nearest palette tint, keeps Neon on the pure
-- accents only, and swaps textured "2010 Roblox" materials for SmoothPlastic/Metal. It keeps
-- watching the folder for new parts. Skipped: player ships (Model "Ship"), characters, and any
-- part (or ancestor) with the attribute StyleKeep = true (skin, paint previews...).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Style = {}

local P = Config.Palette

-- every allowed surface colour: each palette colour plus lighter and darker tints
local SURFACE: { Color3 } = {}
for _, c in { P.indigo, P.red, P.cyan, P.orange, P.charcoal, P.white } do
	table.insert(SURFACE, c)
	table.insert(SURFACE, c:Lerp(P.white, 0.35))
	if c ~= P.orange and c ~= P.red then -- (dark orange/red read as brown/wood)
		table.insert(SURFACE, c:Lerp(P.charcoal, 0.4))
	end
end
-- light greys for the white hub
for _, k in { 0.08, 0.16, 0.26 } do
	table.insert(SURFACE, P.white:Lerp(P.charcoal, k))
end
-- indigo-greys for structures and rocks
for _, t in { 0.15, 0.3, 0.5, 0.7 } do
	table.insert(SURFACE, P.indigo:Lerp(Color3.fromRGB(150, 150, 190), t))
	table.insert(SURFACE, P.charcoal:Lerp(P.indigo, t))
end
-- emissive accents only. Neon brightens and blooms toward white/yellow, so each accent has a
-- deeper "render" value that reads as the true palette hue on screen. Orange is for rewards, so
-- world neon is cyan (go/boost), red (call to action) or white; a part can opt into orange
-- with the attribute StyleReward = true.
local NEON = { P.cyan, P.red, P.white }
local NEON_RENDER = {
	[P.cyan] = Color3.fromRGB(25, 185, 210),
	[P.red] = Color3.fromRGB(225, 22, 30),
	[P.white] = Color3.fromRGB(215, 222, 235),
	[P.orange] = Color3.fromRGB(235, 115, 10),
}
Style.Neon = NEON_RENDER -- e.g. Style.Neon[Config.Palette.cyan] for code that sets neon directly

local MATERIAL: { [Enum.Material]: Enum.Material } = {
	[Enum.Material.DiamondPlate] = Enum.Material.Metal,
	[Enum.Material.CorrodedMetal] = Enum.Material.Metal,
	[Enum.Material.Foil] = Enum.Material.Metal,
	[Enum.Material.Rock] = Enum.Material.SmoothPlastic,
	[Enum.Material.Slate] = Enum.Material.SmoothPlastic,
	[Enum.Material.Basalt] = Enum.Material.SmoothPlastic,
	[Enum.Material.Granite] = Enum.Material.SmoothPlastic,
	[Enum.Material.Pebble] = Enum.Material.SmoothPlastic,
	[Enum.Material.Concrete] = Enum.Material.SmoothPlastic,
	[Enum.Material.CrackedLava] = Enum.Material.SmoothPlastic,
	[Enum.Material.Wood] = Enum.Material.SmoothPlastic,
	[Enum.Material.WoodPlanks] = Enum.Material.SmoothPlastic,
	[Enum.Material.Grass] = Enum.Material.SmoothPlastic,
	[Enum.Material.Fabric] = Enum.Material.SmoothPlastic,
	[Enum.Material.Brick] = Enum.Material.SmoothPlastic,
	[Enum.Material.Cobblestone] = Enum.Material.SmoothPlastic,
	[Enum.Material.Plastic] = Enum.Material.SmoothPlastic,
}

local function dist(a: Color3, b: Color3): number
	-- weighted RGB distance (eyes are most sensitive to green)
	local dr, dg, db = a.R - b.R, a.G - b.G, a.B - b.B
	return dr * dr * 2 + dg * dg * 4 + db * db * 3
end

function Style.nearest(color: Color3, set: { Color3 }?): Color3
	local best, bestD = color, math.huge
	for _, c in set or SURFACE do
		local d = dist(color, c)
		if d < bestD then
			best, bestD = c, d
		end
	end
	return best
end

local function skipped(part: Instance, root: Instance): boolean
	local node: Instance? = part
	while node and node ~= root do
		if node:GetAttribute("StyleKeep") then
			return true
		end
		if node:IsA("Model") and (node.Name == "Ship" or node:FindFirstChildOfClass("Humanoid")) then
			return true
		end
		node = node.Parent
	end
	return false
end

function Style.apply(part: BasePart)
	local material = MATERIAL[part.Material]
	if material then
		part.Material = material
	end
	if part.Material == Enum.Material.Neon then
		local accent = if part:GetAttribute("StyleReward") then P.orange else Style.nearest(part.Color, NEON)
		part.Color = NEON_RENDER[accent]
	elseif part.Material ~= Enum.Material.ForceField and part.Material ~= Enum.Material.Glass then
		part.Color = Style.nearest(part.Color)
	end
end

local watched: { [Instance]: boolean } = {}

function Style.enforce(root: Instance)
	if watched[root] then
		return
	end
	watched[root] = true
	local function visit(d: Instance)
		if d:IsA("BasePart") and not skipped(d, root) then
			Style.apply(d)
		end
	end
	for _, d in root:GetDescendants() do
		visit(d)
	end
	root.DescendantAdded:Connect(function(d)
		-- (attributes and parents are set right after creation: wait a frame)
		task.defer(visit, d)
	end)
	root.Destroying:Connect(function()
		watched[root] = nil
	end)
end

return Style
