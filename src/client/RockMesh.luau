-- Asteroid shapes, carved when the game starts: blocks cut along random planes, craters scooped out,
-- then a rocky material on top. A handful of shapes per family is made once; every asteroid is a
-- resized, turned copy of one, so an asteroid is a single part.
--   rock : broken boulders with craters (Classic, Magma, Gold Rush)
--   cut  : clean flat facets and sharp edges (Glacier, Crystal)
--   blob : soft lumps (Candy)
--
-- (EditableMesh would give smoother rocks, but running games can only use it with a security setting
-- of the experience switched on. GeometryService always works.)

local GeometryService = game:GetService("GeometryService")

local RockMesh = {}

local COUNTS = { rock = 7, cut = 4, blob = 3 }
local SIZE = 12 -- studs, the size the shapes are carved at
local AVERAGE_RADIUS = 0.47 -- of SIZE: centre to surface

local OPTIONS = {
	CollisionFidelity = Enum.CollisionFidelity.Box,
	RenderFidelity = Enum.RenderFidelity.Automatic,
	SplitApart = false,
}

local templates: { [string]: { PartOperation } } = {}
local started, ready = false, false

local function solid(shape: Enum.PartType, size: Vector3, cf: CFrame): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Shape = shape
	p.Size = size
	p.CFrame = cf
	return p
end

local function build(kind: string, seed: number): PartOperation
	local rng = Random.new(seed)
	local block, ball = Enum.PartType.Block, Enum.PartType.Ball
	local result
	if kind == "blob" then
		local lumps = {}
		for _ = 1, 6 do
			local at = rng:NextUnitVector() * SIZE * rng:NextNumber(0.12, 0.2)
			table.insert(lumps, solid(ball, Vector3.one * SIZE * rng:NextNumber(0.6, 0.72), CFrame.new(at)))
		end
		result = GeometryService:UnionAsync(solid(ball, Vector3.one * SIZE * 0.8, CFrame.identity), lumps, OPTIONS)[1]
	else
		-- what is left where turned blocks overlap: flat broken faces all around
		result = solid(block, Vector3.new(1, 0.86, 0.94) * SIZE, CFrame.identity)
		for _ = 1, if kind == "cut" then 5 else 7 do
			local size = Vector3.new(rng:NextNumber(0.8, 1.02), rng:NextNumber(0.8, 1.02), rng:NextNumber(0.8, 1.02))
			local turn = CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), rng:NextNumber(0, 6))
			local cutter = solid(block, size * SIZE, CFrame.new(rng:NextUnitVector() * SIZE * 0.05) * turn)
			result = GeometryService:IntersectAsync(result, { cutter }, OPTIONS)[1]
		end
		if kind == "rock" then
			local craters = {}
			for _ = 1, 9 do
				local size = rng:NextNumber(0.2, 0.55) * SIZE
				local at = rng:NextUnitVector() * (SIZE * 0.46 + size * 0.27)
				table.insert(craters, solid(ball, Vector3.one * size, CFrame.new(at)))
			end
			result = GeometryService:SubtractAsync(result, craters, OPTIONS)[1]
		end
	end
	result.Name = "Rock"
	result.UsePartColor = true
	result.Anchored = true
	result.CanCollide, result.CanQuery, result.CanTouch, result.CastShadow = false, false, false, false
	return result
end

-- Carve every shape (once); returns when they are all done. Until then make() uses the ready ones.
function RockMesh.prepare()
	if started then
		return
	end
	started = true
	local left = 0
	for kind, count in COUNTS do
		for i = 1, count do
			left += 1
			task.spawn(function()
				local ok, result = pcall(build, kind, i * 7 + #kind)
				if ok and result then
					templates[kind] = templates[kind] or {}
					table.insert(templates[kind], result)
				else
					warn("[RockMesh] shape not made:", result)
				end
				left -= 1
			end)
		end
	end
	while left > 0 do
		task.wait()
	end
	ready = true
end

-- Wait for the shapes, `seconds` at most
function RockMesh.wait(seconds: number)
	local deadline = os.clock() + seconds
	while not ready and os.clock() < deadline do
		task.wait()
	end
end

-- A copy of a shape with an average radius of `radius` studs (`pick` chooses which one). nil when
-- there is none (the callers then build a simple block rock).
function RockMesh.make(kind: string?, pick: number, radius: number): PartOperation?
	local list = templates[kind or "rock"]
	if not list then
		return nil
	end
	local copy = list[pick % #list + 1]:Clone()
	copy.Size *= radius / (SIZE * AVERAGE_RADIUS)
	return copy
end

return RockMesh
