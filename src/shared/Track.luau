-- Circuit shapes: closed loops raced over laps. Flight works in track space (x right, y up,
-- z = distance flown); Track.get(circuit):frame(z) turns that into a world CFrame whose forward is
-- the track direction and whose up is banked into turns (and twisted on corkscrews).
-- The start (z = 0, 1 lap, 2 laps...) is always on the flattest straight, heading world -Z from
-- Config.Run.origin, so the start/finish arch, grid and podium sit on a plain straight.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Track = {}

local SAMPLE = 4 -- studs between precomputed frames
local DENSE = 3000 -- shape samples per lap before resampling
local MAX_BANK = math.rad(35)
local BANK_RADIUS = 220 -- turns this tight (or tighter) bank fully

local TAU = math.pi * 2

local function smooth(a: number, b: number, t: number): number
	local k = math.clamp((t - a) / (b - a), 0, 1)
	return k * k * (3 - 2 * k)
end

-- Unit-scale loops, t in [0, 1). y is height (scaled with the rest, so keep it modest).
-- twist(t) adds roll around the track (corkscrews).
Track.Shapes = {
	-- wide oval: two long sweeping turns (tightest turn ~210 studs at 2 km per lap)
	Oval = {
		point = function(t)
			local a = t * TAU
			return Vector3.new(math.cos(a) * 1.6, 0, math.sin(a) * 2.1)
		end,
	},
	-- figure-8 (lemniscate of Gerono): crosses itself in the middle, one pass high, one low
	Eight = {
		point = function(t)
			local a = t * TAU
			return Vector3.new(math.sin(a) * math.cos(a) * 1.5, math.sin(a) * 0.3, math.cos(a) * 3)
		end,
	},
	-- rounded loop with rolling hills and a full corkscrew roll on the far side
	Corkscrew = {
		point = function(t)
			local a = t * TAU
			return Vector3.new(math.cos(a) * 1.6 + math.cos(2 * a) * 0.15, math.sin(3 * a) * 0.12, math.sin(a) * 1.8)
		end,
		twist = function(t)
			return TAU * smooth(0.42, 0.62, t)
		end,
	},
	-- lobed loop: hairpin bends with a big climb and a dive
	Hairpin = {
		point = function(t)
			local a = t * TAU
			return Vector3.new(math.cos(a) * 1.6 + math.cos(3 * a) * 0.2, math.sin(a) * 0.45, math.sin(a) * 1.5)
		end,
	},
}

local cache = {}

local function build(shapeName: string, lapLength: number, origin: Vector3)
	local shape = Track.Shapes[shapeName] or Track.Shapes.Oval
	-- dense samples and their arc length
	local dense, cum = {}, { 0 }
	for i = 0, DENSE - 1 do
		dense[i + 1] = shape.point(i / DENSE)
	end
	for i = 2, DENSE + 1 do
		local a, b = dense[i - 1], dense[(i - 1) % DENSE + 1]
		cum[i] = cum[i - 1] + (b - a).Magnitude
	end
	local scale = lapLength / cum[DENSE + 1]
	-- resample every SAMPLE studs (uniform speed along the track), remembering each sample's t
	local n = math.floor(lapLength / SAMPLE)
	local pos, ts = {}, {}
	local j = 1
	for k = 0, n - 1 do
		local target = k * SAMPLE / scale
		while cum[j + 1] < target do
			j += 1
		end
		local f = (target - cum[j]) / math.max(1e-6, cum[j + 1] - cum[j])
		local a, b = dense[j], dense[j % DENSE + 1]
		pos[k + 1] = a:Lerp(b, f) * scale
		ts[k + 1] = (j - 1 + f) / DENSE
	end
	local function at(list, k)
		return list[(k - 1) % n + 1]
	end
	local tangents = {}
	for k = 1, n do
		tangents[k] = (at(pos, k + 1) - at(pos, k - 1)).Unit
	end
	-- signed curvature (left turns positive) -> bank angle, then smoothed along the track
	local rawBank, minRadius = {}, math.huge
	for k = 1, n do
		local t0, t1 = at(tangents, k - 3), at(tangents, k + 3)
		local kappa = (t1 - t0).Magnitude / (6 * SAMPLE)
		minRadius = math.min(minRadius, 1 / math.max(kappa, 1e-6))
		local side = math.sign(t0:Cross(t1).Y)
		rawBank[k] = side * math.min(1, kappa * BANK_RADIUS) * MAX_BANK
	end
	local bank = {}
	local W = 15
	for k = 1, n do
		local sum = 0
		for d = -W, W do
			sum += at(rawBank, k + d)
		end
		bank[k] = sum / (2 * W + 1)
	end
	-- start on the flattest, straightest sample
	local start, bestScore = 1, math.huge
	for k = 1, n do
		local score = math.abs(tangents[k].Y) * 4 + math.abs(bank[k])
		if score < bestScore then
			start, bestScore = k, score
		end
	end
	local p0, f0 = pos[start], tangents[start]
	local yaw = CFrame.lookAt(p0, p0 + Vector3.new(f0.X, 0, f0.Z))
	local frames = {}
	for i = 1, n do
		local k = (start + i - 2) % n + 1
		local p = origin + yaw:PointToObjectSpace(pos[k])
		local fwd = yaw:VectorToObjectSpace(tangents[k])
		local right = fwd:Cross(Vector3.yAxis)
		right = if right.Magnitude > 1e-3 then right.Unit else Vector3.xAxis
		local up = right:Cross(fwd)
		local roll = bank[k] + (if shape.twist then shape.twist(ts[k]) else 0)
		frames[i] = CFrame.fromMatrix(p, right, up) * CFrame.Angles(0, 0, roll)
	end
	return frames, n, minRadius
end

-- The track for a circuit (or a plain straight line when circuit is nil)
function Track.get(circuit)
	local origin = Config.Run.origin
	if not circuit then
		return {
			lapLength = math.huge,
			laps = 1,
			frame = function(_, z: number): CFrame
				return CFrame.new(origin + Vector3.new(0, 0, -z))
			end,
		}
	end
	local laps = circuit.laps or 1
	local lapLength = circuit.length / laps
	local key = `{circuit.id}:{lapLength}`
	local track = cache[key]
	if not track then
		local frames, n, minRadius = build(circuit.shape or "Oval", lapLength, origin)
		track = {
			lapLength = n * SAMPLE,
			laps = laps,
			minRadius = minRadius,
			frame = function(_, z: number): CFrame
				local i = (z % (n * SAMPLE)) / SAMPLE
				local k = math.floor(i)
				return frames[k % n + 1]:Lerp(frames[(k + 1) % n + 1], i - k)
			end,
		}
		cache[key] = track
	end
	return track
end

return Track
