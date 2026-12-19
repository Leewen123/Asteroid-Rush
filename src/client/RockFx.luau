-- Living asteroid styles (SHOP > ASTEROIDS): the effect each style adds on top of its colour.
--   lava    : Magma drips glowing lava and gives off an orange glow
--   frost   : Glacier breathes a cold mist with ice sparkles and a pale blue light
--   gold    : Gold Rush is polished (reflects the sky) and throws glints of light
--   candy   : Candy is soft and squishes like jelly
--   crystal : Crystal is see-through glass that reflects the sky, with a cyan inner light
-- Races use the real thing (particles, lights). ViewportFrames (shop cards) can't draw particles
-- or lights, so the shop gets small animated parts that read the same way.

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")

local RockMesh = require(script.Parent.RockMesh)

local RockFx = {}

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local function seq(...): NumberSequence
	local args = { ... }
	local keys = {}
	for i = 1, #args, 2 do
		table.insert(keys, NumberSequenceKeypoint.new(args[i], args[i + 1]))
	end
	return NumberSequence.new(keys)
end

-- Surface look: shine, see-through (used by the race rocks and the shop preview)
function RockFx.surface(p: BasePart, style)
	if style.reflectance then
		p.Reflectance = style.reflectance
	end
	if style.transparency then
		p.Transparency = style.transparency
	end
end

-- Race rocks: particles and a light on the rock's core part. `size` = the rock's diameter.
function RockFx.decorate(core: BasePart, style, size: number)
	local fx = style.fx
	if not fx then
		return
	end
	local function light(color: Color3, brightness: number, range: number)
		local l = Instance.new("PointLight")
		l.Color = color
		l.Brightness = brightness
		l.Range = math.min(range, 60)
		l.Shadows = false
		l.Parent = core
	end
	local function emitter(props): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		e.LightEmission = 1
		e.LockedToPart = false
		for k, v in props do
			(e :: any)[k] = v
		end
		e.Parent = core
		return e
	end
	if fx == "lava" then
		-- drops of lava falling off the rock, plus a few embers rising
		emitter({
			Texture = SPARKLE,
			Color = ColorSequence.new(Color3.fromRGB(255, 200, 60), Color3.fromRGB(255, 60, 10)),
			Size = seq(0, size * 0.09, 0.7, size * 0.07, 1, 0),
			Transparency = seq(0, 0, 0.8, 0.2, 1, 1),
			Lifetime = NumberRange.new(1.2, 1.8),
			Rate = 6,
			Speed = NumberRange.new(0.5, 2),
			SpreadAngle = Vector2.new(30, 30),
			EmissionDirection = Enum.NormalId.Bottom,
			Acceleration = Vector3.new(0, -size * 1.6, 0),
			Shape = Enum.ParticleEmitterShape.Box,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		})
		emitter({
			Texture = SMOKE,
			Color = ColorSequence.new(Color3.fromRGB(255, 110, 30)),
			Size = seq(0, size * 0.25, 1, size * 0.6),
			Transparency = seq(0, 0.55, 1, 1),
			Lifetime = NumberRange.new(1, 1.6),
			Rate = 3,
			Speed = NumberRange.new(1, 3),
			EmissionDirection = Enum.NormalId.Top,
		})
		light(Color3.fromRGB(255, 110, 30), 2, size * 2.2)
	elseif fx == "frost" then
		-- a cold mist hugging the rock, with ice sparkles in it
		emitter({
			Texture = SMOKE,
			Color = ColorSequence.new(Color3.fromRGB(210, 240, 255)),
			LightEmission = 0.3,
			Size = seq(0, size * 0.5, 1, size * 0.95),
			Transparency = seq(0, 1, 0.3, 0.6, 1, 1),
			Lifetime = NumberRange.new(2, 3),
			Rate = 4,
			Speed = NumberRange.new(0.3, 1),
			SpreadAngle = Vector2.new(180, 180),
			RotSpeed = NumberRange.new(-20, 20),
			Shape = Enum.ParticleEmitterShape.Sphere,
		})
		emitter({
			Texture = SPARKLE,
			Color = ColorSequence.new(Color3.fromRGB(190, 240, 255)),
			Size = seq(0, 0, 0.5, size * 0.06, 1, 0),
			Lifetime = NumberRange.new(0.8, 1.4),
			Rate = 8,
			Speed = NumberRange.new(0.2, 0.8),
			SpreadAngle = Vector2.new(180, 180),
			Shape = Enum.ParticleEmitterShape.Box,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		})
		light(Color3.fromRGB(150, 215, 255), 0.6, size * 1.8)
	elseif fx == "gold" then
		-- glints popping on the polished surface
		emitter({
			Texture = SPARKLE,
			Color = ColorSequence.new(Color3.fromRGB(255, 250, 220)),
			Size = seq(0, 0, 0.2, size * 0.14, 1, 0),
			Lifetime = NumberRange.new(0.35, 0.6),
			Rate = 5,
			Speed = NumberRange.new(0, 0),
			Rotation = NumberRange.new(0, 90),
			Shape = Enum.ParticleEmitterShape.Box,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		})
		light(Color3.fromRGB(255, 210, 110), 0.4, size * 1.5)
	elseif fx == "crystal" then
		-- a cyan heart shining through the glass, with glints
		emitter({
			Texture = SPARKLE,
			Color = ColorSequence.new(Color3.fromRGB(200, 250, 255), Color3.fromRGB(200, 150, 255)),
			Size = seq(0, 0, 0.3, size * 0.1, 1, 0),
			Lifetime = NumberRange.new(0.5, 0.9),
			Rate = 6,
			Speed = NumberRange.new(0, 0.3),
			Shape = Enum.ParticleEmitterShape.Box,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		})
		light(Color3.fromRGB(120, 230, 255), 1.6, size * 2)
	end
end

-- An asteroid blows up: chunks of the same rock fly off, tumbling and shrinking, in a cloud of dust
-- and grit. `core` = the rock's main part, `push` = the velocity it was hit with.
local CHUNK_LIFE = 1.4
local MAX_CHUNKS = 70 -- at once, for phones
local chunks = {}
local chunkRng = Random.new()
local stepping: RBXScriptConnection? = nil

local function stepChunks(dt: number)
	for i = #chunks, 1, -1 do
		local c = chunks[i]
		c.t += dt
		if c.t >= CHUNK_LIFE or not c.part.Parent then
			c.part:Destroy()
			chunks[i] = chunks[#chunks]
			chunks[#chunks] = nil
		else
			c.position += c.velocity * dt
			c.velocity *= 1 - dt * 0.8
			c.part.CFrame = CFrame.new(c.position) * CFrame.fromAxisAngle(c.axis, c.t * c.spin) * c.turn
			c.part.Size = c.size * math.min(1, (CHUNK_LIFE - c.t) / 0.5)
		end
	end
	if #chunks == 0 and stepping then
		stepping:Disconnect()
		stepping = nil
	end
end

function RockFx.shatter(parent: Instance, core: BasePart, radius: number, push: Vector3, style)
	local centre, color = core.Position, core.Color
	for _ = 1, math.min(8, MAX_CHUNKS - #chunks) do
		local size = radius * chunkRng:NextNumber(0.2, 0.5)
		local chunk: BasePart? = RockMesh.make(style.shape, chunkRng:NextInteger(0, 100), size)
		if not chunk then
			chunk = Instance.new("Part")
			chunk.Anchored = true
			chunk.CanCollide, chunk.CanQuery, chunk.CanTouch, chunk.CastShadow = false, false, false, false
			chunk.Size = Vector3.new(size, size * 0.8, size) * 1.5
		end
		chunk.Name = "RockChunk"
		chunk.Color, chunk.Material, chunk.Transparency = color, core.Material, core.Transparency
		chunk.Reflectance = core.Reflectance
		chunk:SetAttribute("StyleKeep", true)
		local away = chunkRng:NextUnitVector()
		chunk.Position = centre + away * radius * 0.5
		chunk.Parent = parent
		table.insert(chunks, {
			part = chunk,
			size = chunk.Size,
			position = chunk.Position,
			turn = CFrame.Angles(chunkRng:NextNumber(0, 6), chunkRng:NextNumber(0, 6), 0),
			velocity = push + away * chunkRng:NextNumber(12, 34),
			axis = chunkRng:NextUnitVector(),
			spin = chunkRng:NextNumber(3, 10),
			t = 0,
		})
	end
	if not stepping and #chunks > 0 then
		stepping = RunService.Heartbeat:Connect(stepChunks)
	end
	-- the cloud: dust in the rock's colour, grit, and the style's glow (lava, crystal light)
	local holder = Instance.new("Part")
	holder.Name = "DustBurst"
	holder.Anchored, holder.CanCollide, holder.CanQuery, holder.CanTouch = true, false, false, false
	holder.Transparency, holder.Size, holder.Position = 1, Vector3.one, centre
	holder.Parent = parent
	local pale = color:Lerp(Color3.fromRGB(200, 195, 190), 0.45)
	local hot = style.glow or pale
	local function puff(count: number, props)
		local e = Instance.new("ParticleEmitter")
		e.Rate = 0
		e.SpreadAngle = Vector2.new(180, 180)
		for k, v in props do
			(e :: any)[k] = v
		end
		e.Parent = holder
		e:Emit(count)
	end
	puff(14, {
		Texture = SMOKE,
		Color = ColorSequence.new(pale),
		LightInfluence = 0.5,
		Size = seq(0, radius * 0.5, 1, radius * 2),
		Transparency = seq(0, 0.35, 0.4, 0.6, 1, 1),
		Lifetime = NumberRange.new(0.7, 1.4),
		Speed = NumberRange.new(radius * 0.8, radius * 2.5),
		Rotation = NumberRange.new(0, 360),
		Drag = 2,
	})
	puff(22, {
		Texture = SPARKLE,
		Color = ColorSequence.new(hot),
		LightEmission = if style.glow then 1 else 0.3,
		Size = seq(0, radius * 0.16, 1, 0),
		Lifetime = NumberRange.new(0.5, 1),
		Speed = NumberRange.new(radius * 3, radius * 8),
		Drag = 2,
	})
	Debris:AddItem(holder, 1.6)
end

-- Candy: a soft jelly squish (bigger sideways while shorter, and back). Returns the scale for
-- each axis at time `t` for a rock with this `phase`.
function RockFx.squish(t: number, phase: number): Vector3
	local s = math.sin(t * 5 + phase) * 0.12
	return Vector3.new(1 + s, 1 - s, 1 + s * 0.6)
end

-- Shop preview (ViewportFrame): small animated parts standing in for the race effects.
-- `model` holds the rock (pivot at the origin, about 4 studs across); returns an update(dt).
function RockFx.preview(model: Model, style): ((number) -> ())?
	local fx = style.fx
	if not fx then
		return nil
	end
	local function bit(size: number, color: Color3, transparency: number?): Part
		local p = Instance.new("Part")
		p.Anchored = true
		p.Size = Vector3.one * size
		p.Color = color
		p.Material = Enum.Material.Neon
		p.Transparency = transparency or 0
		p.Parent = model.Parent
		return p
	end
	local rng = Random.new(7)
	local t = 0
	-- a soft glow behind the rock (lava heat, cold mist, crystal light)
	local haloColor = if fx == "lava"
		then Color3.fromRGB(255, 110, 20)
		elseif fx == "frost" then Color3.fromRGB(190, 235, 255)
		elseif fx == "crystal" then Color3.fromRGB(110, 230, 255)
		else nil
	local halo: Part? = nil
	if haloColor then
		halo = bit(1, haloColor, 0.8)
		halo.Shape = Enum.PartType.Ball
		halo.Size = Vector3.one * 7.5
		halo.Position = Vector3.new(0, 0, -2.5)
	end
	local function pulse(dt: number)
		if halo then
			halo.Transparency = 0.78 + 0.1 * math.sin(t * 2.5)
		end
		t += dt
	end
	if fx == "crystal" then
		-- a glowing heart, seen through the glass
		local core = bit(1.6, Color3.fromRGB(120, 240, 255))
		core.CFrame = CFrame.Angles(math.rad(45), math.rad(45), 0)
		core.Parent = model
	end
	if fx == "lava" then
		local drops = {}
		for i = 1, 6 do
			table.insert(drops, {
				part = bit(0.5, Color3.fromRGB(255, 140, 20)),
				x = rng:NextNumber(-1.5, 1.5),
				z = rng:NextNumber(0, 1.5),
				t = i / 6,
			})
		end
		return function(dt)
			pulse(dt)
			for _, d in drops do
				d.t = (d.t + dt * 0.45) % 1
				-- a drop swells on the rock's underside, then falls faster and faster
				local hang = math.min(d.t / 0.35, 1)
				local fall = math.max(d.t - 0.35, 0) / 0.65
				d.part.Size = Vector3.new(0.45, 0.45 + hang * 0.3 + fall * 0.5, 0.45) * (0.5 + hang * 0.5)
				d.part.Transparency = fall * 0.7
				d.part.Position = Vector3.new(d.x, -1.5 - fall * fall * 3.5, d.z)
			end
		end
	elseif fx == "frost" then
		local flakes = {}
		for i = 1, 12 do
			table.insert(flakes, {
				part = bit(0.32, Color3.fromRGB(215, 245, 255), 0.2),
				angle = i / 10 * math.pi * 2,
				radius = rng:NextNumber(2.6, 3.4),
				y = rng:NextNumber(-1.8, 1.8),
			})
		end
		return function(dt)
			pulse(dt)
			for _, f in flakes do
				local a = f.angle + t * 0.6
				f.part.Position =
					Vector3.new(math.cos(a) * f.radius, f.y + math.sin(t + f.angle) * 0.3, math.sin(a) * f.radius)
				f.part.Transparency = 0.2 + 0.6 * (0.5 + 0.5 * math.sin(t * 3 + f.angle * 3))
			end
		end
	elseif fx == "gold" or fx == "crystal" then
		-- glints: a four-point white star that flashes on a random spot of the rock
		local glints = {}
		for i = 1, 3 do
			table.insert(glints, {
				bars = { bit(0.2, Color3.new(1, 1, 1), 1), bit(0.2, Color3.new(1, 1, 1), 1) },
				t = i / 3,
				at = Vector3.zero,
			})
		end
		return function(dt)
			pulse(dt)
			for _, g in glints do
				g.t += dt * (if fx == "gold" then 1.3 else 1)
				if g.t >= 1 then
					g.t -= 1
					local dir = rng:NextUnitVector()
					g.at = Vector3.new(dir.X * 1.9, dir.Y * 1.9, 2.2)
				end
				local flash = math.sin(g.t * math.pi)
				for k, bar in g.bars do
					bar.Size = Vector3.new(0.14, 2.2 * flash + 0.01, 0.14)
					bar.CFrame = CFrame.new(g.at) * CFrame.Angles(0, 0, if k == 1 then 0 else math.pi / 2)
					bar.Transparency = 1 - flash
				end
			end
		end
	elseif fx == "candy" then
		local base = {}
		for _, p in model:GetChildren() do
			if p:IsA("BasePart") then
				base[p] = { size = p.Size, cf = p.CFrame }
			end
		end
		return function(dt)
			t += dt
			local k = RockFx.squish(t, 0)
			for p, b in base do
				p.Size = b.size * k
				p.CFrame = CFrame.new(b.cf.Position * k) * b.cf.Rotation
			end
		end
	end
	return nil
end

return RockFx
