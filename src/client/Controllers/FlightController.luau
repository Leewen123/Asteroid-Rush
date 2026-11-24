-- The run: the ship flies toward -Z on its own, speeding up. Steer with the mouse (the ship
-- follows the cursor) or WASD / arrows. Asteroids are spawned in rows ahead and removed behind.
-- Everything is local for instant response; the result is sent to the server at the end.
-- Signals: FlightController.Changed (HUD state), FlightController.Ended (result table).

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)

local R = Config.Run
local player = Players.LocalPlayer

local FlightController = {}
FlightController.Changed = Instance.new("BindableEvent")
FlightController.Ended = Instance.new("BindableEvent")
FlightController.Popup = Instance.new("BindableEvent") -- (text, color)

local running = false

local function part(props): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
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

-- A small ship built from parts, nose toward -Z. Returns the model; its PrimaryPart is the body.
function FlightController.buildShip(def, parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = "Ship"
	local function add(name, size, offset, color, material, shape)
		local p = part({
			Name = name,
			Size = size,
			Color = color,
			Material = material or Enum.Material.SmoothPlastic,
			Parent = model,
		})
		if shape then
			p.Shape = shape
		end
		p:SetAttribute("Offset", offset)
		return p
	end
	local body = add("Body", Vector3.new(1.6, 1, 5), CFrame.new(), def.color, Enum.Material.Metal)
	add("Nose", Vector3.new(1, 0.8, 2), CFrame.new(0, 0, -3.2), def.color, Enum.Material.Metal)
	add(
		"Cockpit",
		Vector3.new(1, 0.6, 1.6),
		CFrame.new(0, 0.6, -0.8),
		Color3.fromRGB(60, 140, 220),
		Enum.Material.Glass
	)
	add("WingL", Vector3.new(3.2, 0.2, 2.2), CFrame.new(-2.2, -0.1, 0.8) * CFrame.Angles(0, 0, math.rad(-8)), def.color)
	add("WingR", Vector3.new(3.2, 0.2, 2.2), CFrame.new(2.2, -0.1, 0.8) * CFrame.Angles(0, 0, math.rad(8)), def.color)
	add("Fin", Vector3.new(0.2, 1.2, 1.4), CFrame.new(0, 0.9, 1.8), def.color)
	local engine = add("Engine", Vector3.new(1.2, 0.8, 0.4), CFrame.new(0, 0, 2.6), def.glow, Enum.Material.Neon)
	local light = Instance.new("PointLight")
	light.Color = def.glow
	light.Range = 12
	light.Brightness = 3
	light.Parent = engine
	local trail = Instance.new("ParticleEmitter")
	trail.Color = ColorSequence.new(def.glow)
	trail.LightEmission = 1
	trail.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 0) })
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.Lifetime = NumberRange.new(0.15, 0.25)
	trail.Rate = 120
	trail.Speed = NumberRange.new(0)
	trail.EmissionDirection = Enum.NormalId.Back
	trail.Parent = engine
	model.PrimaryPart = body
	model.Parent = parent
	return model
end

function FlightController.placeShip(model: Model, cf: CFrame)
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			p.CFrame = cf * (p:GetAttribute("Offset") :: CFrame)
		end
	end
end

function FlightController:IsRunning(): boolean
	return running
end

-- Start a run with the given ship id. Ends by firing Ended with the result.
function FlightController:Run(shipId: string)
	if running then
		return
	end
	running = true
	local def = Config.ship(shipId)
	local camera = workspace.CurrentCamera
	local folder = Instance.new("Folder")
	folder.Name = "Run"
	folder.Parent = workspace
	local ship = FlightController.buildShip(def, folder)

	-- Freeze the character in the lobby while flying
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.Anchored = true
	end

	local savedFog = { Lighting.FogStart, Lighting.FogEnd, Lighting.FogColor }
	Lighting.FogStart = R.viewDistance * 0.45
	Lighting.FogEnd = R.viewDistance
	camera.CameraType = Enum.CameraType.Scriptable

	local origin = R.origin
	local z = 0 -- distance flown (ship at origin + (x, y, -z))
	local x, y = 0, 0
	local vx, vy = 0, 0
	local speed = def.speed
	local shields = def.shields
	local invulnerableUntil = 0
	local crystals, nearMissCredits, combo, bestCombo = 0, 0, 0, 0
	local bonusCredits = 0 -- extra from boosting and Double (sent with nearMissCredits)
	local active = {} -- [powerupId] = expires at (os.clock)
	local powerups = {}
	local spawnedTo = 120 -- clear launch zone: the first rocks are 120 studs ahead
	local rocks = {} -- { part, radius, z, x, y, passed }
	local gems = {}
	local dust = {}
	local zoneIndex = 0
	local rng = Random.new()
	local started = os.clock()
	local lastMouse = UserInputService:GetMouseLocation()
	local useMouse = true

	local function zoneFor(dist: number)
		return math.floor(dist / R.zoneLength) % #Config.Zones + 1
	end

	local function spawnRow(rowZ: number)
		local zone = Config.Zones[zoneFor(rowZ)]
		local count = math.min(R.maxRocks, math.floor(R.baseRocks + rowZ / 1000 * R.rocksPerKm + rng:NextNumber()))
		for _ = 1, count do
			local radius = rng:NextNumber(R.rockSize[1], R.rockSize[2]) / 2
			local rx = rng:NextNumber(-R.halfWidth - 10, R.halfWidth + 10)
			local ry = rng:NextNumber(-R.halfHeight - 6, R.halfHeight + 6)
			local rz = rowZ + rng:NextNumber(0, R.slab)
			local rock = part({
				Name = "Rock",
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * radius * 2,
				Position = origin + Vector3.new(rx, ry, -rz),
				Color = zone.rock:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.25)),
				Material = Enum.Material.Rock,
				Parent = folder,
			})
			table.insert(rocks, { part = rock, radius = radius, x = rx, y = ry, z = rz, passed = false })
		end
		if rng:NextNumber() < R.crystalChance then
			local gx = rng:NextNumber(-R.halfWidth * 0.8, R.halfWidth * 0.8)
			local gy = rng:NextNumber(-R.halfHeight * 0.8, R.halfHeight * 0.8)
			local gem = part({
				Name = "Crystal",
				Size = Vector3.new(1.6, 1.6, 1.6),
				CFrame = CFrame.new(origin + Vector3.new(gx, gy, -rowZ)) * CFrame.Angles(0.6, 0.6, 0),
				Color = zone.accent,
				Material = Enum.Material.Neon,
				Parent = folder,
			})
			table.insert(gems, { part = gem, x = gx, y = gy, z = rowZ })
		end
		if rowZ > 300 and rng:NextNumber() < R.powerupChance then
			local ids = { "Magnet", "Bubble", "Double" }
			local id = ids[rng:NextInteger(1, #ids)]
			local px = rng:NextNumber(-R.halfWidth * 0.7, R.halfWidth * 0.7)
			local py = rng:NextNumber(-R.halfHeight * 0.7, R.halfHeight * 0.7)
			local orb = part({
				Name = "Powerup",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(3, 3, 3),
				Position = origin + Vector3.new(px, py, -rowZ),
				Color = Config.Powerups[id].color,
				Material = Enum.Material.Neon,
				Transparency = 0.15,
				Parent = folder,
			})
			local light = Instance.new("PointLight")
			light.Color = Config.Powerups[id].color
			light.Range = 14
			light.Brightness = 2
			light.Parent = orb
			table.insert(powerups, { part = orb, id = id, x = px, y = py, z = rowZ })
		end
		-- space dust for the feeling of speed
		for _ = 1, 4 do
			local d = part({
				Name = "Dust",
				Size = Vector3.new(0.15, 0.15, 3),
				Position = origin + Vector3.new(
					rng:NextNumber(-R.halfWidth * 1.6, R.halfWidth * 1.6),
					rng:NextNumber(-R.halfHeight * 1.6, R.halfHeight * 1.6),
					-(rowZ + rng:NextNumber(0, R.slab))
				),
				Color = Color3.fromRGB(200, 210, 255),
				Material = Enum.Material.Neon,
				Transparency = 0.3,
				Parent = folder,
			})
			table.insert(dust, d)
		end
	end

	local function finish()
		running = false
		RunService:UnbindFromRenderStep("Flight")
		-- Crash: the ship breaks into pieces that tumble away, a fireball grows and fades, a flash,
		-- the engine's boom, and the camera shakes while it pulls back a little
		local center = ship.PrimaryPart.Position
		local explosion = Instance.new("Explosion")
		explosion.Position = center
		explosion.BlastRadius = 12
		explosion.BlastPressure = 0
		explosion.DestroyJointRadiusPercent = 0
		explosion.Parent = folder
		local pieces = {}
		for _, p in ship:GetDescendants() do
			if p:IsA("BasePart") then
				local away = (p.Position - center)
				away = if away.Magnitude > 0.1 then away.Unit else rng:NextUnitVector()
				table.insert(pieces, {
					part = p,
					velocity = away * rng:NextNumber(25, 45)
						+ rng:NextUnitVector() * 12
						+ Vector3.new(0, 0, -speed * 0.25),
					spin = CFrame.Angles(rng:NextNumber(-8, 8), rng:NextNumber(-8, 8), rng:NextNumber(-8, 8)),
				})
				local emitter = p:FindFirstChildOfClass("ParticleEmitter")
				if emitter then
					emitter.Enabled = false
				end
			end
		end
		local fireball = part({
			Name = "Fireball",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(2, 2, 2),
			Position = center,
			Color = Color3.fromRGB(255, 150, 40),
			Material = Enum.Material.Neon,
			Parent = folder,
		})
		local flash = Instance.new("PointLight")
		flash.Color = Color3.fromRGB(255, 170, 80)
		flash.Range = 60
		flash.Brightness = 12
		flash.Parent = fireball
		local smoke = Instance.new("ParticleEmitter")
		smoke.Color = ColorSequence.new(Color3.fromRGB(90, 80, 75))
		smoke.Size = NumberSequence.new(3, 9)
		smoke.Transparency = NumberSequence.new(0.3, 1)
		smoke.Lifetime = NumberRange.new(0.8, 1.4)
		smoke.Speed = NumberRange.new(6, 14)
		smoke.SpreadAngle = Vector2.new(180, 180)
		smoke.Rate = 0
		smoke.Parent = fireball
		smoke:Emit(40)
		local camFrom = camera.CFrame
		local t0 = os.clock()
		while os.clock() - t0 < 1.6 do
			local dt = task.wait()
			local t = (os.clock() - t0) / 1.6
			for _, piece in pieces do
				piece.velocity *= 0.985
				piece.part.CFrame = (piece.part.CFrame + piece.velocity * dt) * piece.spin:Lerp(CFrame.new(), 1 - dt)
			end
			fireball.Size = Vector3.one * (2 + 22 * math.sqrt(math.min(t * 2, 1)))
			fireball.Transparency = math.clamp(t * 1.4, 0, 1)
			flash.Brightness = 12 * (1 - t)
			local shake = (1 - t) * 0.6
			camera.CFrame = (camFrom + (camFrom.Position - center).Unit * t * 10)
				* CFrame.new((rng:NextNumber() - 0.5) * shake, (rng:NextNumber() - 0.5) * shake, 0)
		end
		folder:Destroy()
		Lighting.FogStart, Lighting.FogEnd, Lighting.FogColor = savedFog[1], savedFog[2], savedFog[3]
		camera.CameraType = Enum.CameraType.Custom
		camera.FieldOfView = 70
		if root then
			root.Anchored = false
		end
		FlightController.Ended:Fire({
			distance = z,
			crystals = crystals,
			nearMissCredits = nearMissCredits + math.floor(bonusCredits),
			bestCombo = bestCombo,
			duration = os.clock() - started,
		})
	end

	RunService:BindToRenderStep("Flight", Enum.RenderPriority.Camera.Value + 1, function(dt)
		dt = math.min(dt, 1 / 20)
		speed = math.min(def.maxSpeed, speed + def.accel * dt)
		local boosting = UserInputService:IsKeyDown(Enum.KeyCode.Space)
			or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
		local doubled = (active.Double or 0) > os.clock()
		local flown = speed * (if boosting then R.boostMultiplier else 1) * dt
		z += flown
		-- distance credits are paid by the server; the extra from boosting / Double is tracked here
		local mult = (if boosting then R.boostCredits else 1) * (if doubled then 2 else 1)
		bonusCredits += flown / R.creditsPerStuds * (mult - 1)

		-- Steering: mouse target (default) or keys
		local kx = (
			if UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right)
				then 1
				else 0
		)
			- (
				if UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left)
					then 1
					else 0
			)
		local ky = (
			if UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up) then 1 else 0
		)
			- (
				if UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down)
					then 1
					else 0
			)
		local mouse = UserInputService:GetMouseLocation()
		if (mouse - lastMouse).Magnitude > 2 then
			useMouse = true
		elseif kx ~= 0 or ky ~= 0 then
			useMouse = false
		end
		lastMouse = mouse
		local tvx, tvy
		if useMouse then
			local size = camera.ViewportSize
			local nx = math.clamp((mouse.X / size.X - 0.5) * 2, -1, 1)
			local ny = math.clamp((mouse.Y / size.Y - 0.5) * 2, -1, 1)
			local targetX, targetY = nx * R.halfWidth, -ny * R.halfHeight
			tvx = math.clamp((targetX - x) * 4, -def.handling, def.handling)
			tvy = math.clamp((targetY - y) * 4, -def.handling, def.handling)
		else
			tvx, tvy = kx * def.handling, ky * def.handling
		end
		vx += (tvx - vx) * math.clamp(dt * 10, 0, 1)
		vy += (tvy - vy) * math.clamp(dt * 10, 0, 1)
		x = math.clamp(x + vx * dt, -R.halfWidth, R.halfWidth)
		y = math.clamp(y + vy * dt, -R.halfHeight, R.halfHeight)

		-- Spawn ahead / clean up behind
		while spawnedTo < z + R.viewDistance do
			spawnRow(spawnedTo)
			spawnedTo += R.slab
		end
		local shipPos = origin + Vector3.new(x, y, -z)
		local bank = CFrame.Angles(math.rad(vy * -0.25), 0, math.rad(-vx * 0.5))
		FlightController.placeShip(ship, CFrame.new(shipPos) * bank)

		-- Zone change
		local zi = zoneFor(z)
		if zi ~= zoneIndex then
			zoneIndex = zi
			Lighting.FogColor = Config.Zones[zi].fog
			if z > 10 then
				FlightController.Popup:Fire(Config.Zones[zi].name:upper(), Config.Zones[zi].accent)
			end
		end

		-- Collisions + near misses
		local now = os.clock()
		for i = #rocks, 1, -1 do
			local rock = rocks[i]
			if rock.z < z - 20 then
				rock.part:Destroy()
				table.remove(rocks, i)
			elseif math.abs(rock.z - z) < rock.radius + R.shipRadius then
				local gap = Vector2.new(rock.x - x, rock.y - y).Magnitude - rock.radius
				if gap < R.shipRadius and (active.Bubble or 0) > now then
					rock.part:Destroy()
					table.remove(rocks, i)
					FlightController.Popup:Fire("SMASH!", Config.Powerups.Bubble.color)
				elseif gap < R.shipRadius and now > invulnerableUntil then
					if shields > 0 then
						shields -= 1
						invulnerableUntil = now + R.invulnerableAfterHit
						rock.part:Destroy()
						table.remove(rocks, i)
						combo = 0
						FlightController.Popup:Fire("SHIELD HIT!", Color3.fromRGB(120, 200, 255))
					else
						-- finish() waits (explosion), so it can't run inside the render step itself
						task.spawn(finish)
						return
					end
				elseif gap < R.shipRadius + R.nearMiss and not rock.passed then
					rock.passed = true
					combo += 1
					bestCombo = math.max(bestCombo, combo)
					nearMissCredits += R.nearMissCredits * math.min(combo, 10) * (if (active.Double or 0) > now
						then 2
						else 1)
					FlightController.Popup:Fire(`CLOSE! x{combo}`, Color3.fromRGB(255, 220, 90))
				end
			end
		end
		for i = #gems, 1, -1 do
			local gem = gems[i]
			if gem.z < z - 10 then
				gem.part:Destroy()
				table.remove(gems, i)
			elseif
				math.abs(gem.z - z) < 3
				and Vector2.new(gem.x - x, gem.y - y).Magnitude < (if (active.Magnet or 0) > now then 30 else 4)
			then
				crystals += 1
				if (active.Double or 0) > now then
					bonusCredits += R.crystalValue
				end
				gem.part:Destroy()
				table.remove(gems, i)
			else
				gem.part.CFrame *= CFrame.Angles(0, dt * 3, 0)
			end
		end
		for i = #powerups, 1, -1 do
			local pu = powerups[i]
			if pu.z < z - 10 then
				pu.part:Destroy()
				table.remove(powerups, i)
			elseif math.abs(pu.z - z) < 4 and Vector2.new(pu.x - x, pu.y - y).Magnitude < 5 then
				active[pu.id] = now + R.powerupSeconds
				local info = Config.Powerups[pu.id]
				FlightController.Popup:Fire(`{info.icon} {info.text}!`, info.color)
				pu.part:Destroy()
				table.remove(powerups, i)
			end
		end
		-- the bubble shows around the ship while it lasts
		local bubbleOn = (active.Bubble or 0) > now
		local bubble = ship:FindFirstChild("BubbleFx")
		if bubbleOn and not bubble then
			bubble = part({
				Name = "BubbleFx",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(9, 9, 9),
				Color = Config.Powerups.Bubble.color,
				Material = Enum.Material.ForceField,
				Parent = ship,
			})
			bubble:SetAttribute("Offset", CFrame.new())
		elseif not bubbleOn and bubble then
			bubble:Destroy()
		end
		for i = #dust, 1, -1 do
			if -(dust[i].Position.Z - origin.Z) < z - 10 then
				dust[i]:Destroy()
				table.remove(dust, i)
			end
		end

		-- Camera: behind and above, wider FOV with speed, small shake when fast
		local t = (speed - def.speed) / math.max(1, def.maxSpeed - def.speed)
		camera.FieldOfView = 70 + 25 * t + (if boosting then 12 else 0)
		local shake = if speed > def.maxSpeed * 0.85 then (rng:NextNumber() - 0.5) * 0.15 else 0
		camera.CFrame =
			CFrame.lookAt(shipPos + Vector3.new(-x * 0.15, 3.2 + shake, 14), shipPos + Vector3.new(0, 1, -30))

		FlightController.Changed:Fire({
			distance = z,
			speed = speed,
			crystals = crystals,
			combo = combo,
			shields = shields,
			zone = Config.Zones[zi].name,
			credits = math.floor(z / R.creditsPerStuds + bonusCredits) + crystals * R.crystalValue + nearMissCredits,
			boosting = boosting,
			powerups = (function()
				local list = {}
				for id, untilAt in active do
					if untilAt > now then
						table.insert(list, `{Config.Powerups[id].icon} {math.ceil(untilAt - now)}s`)
					end
				end
				return table.concat(list, "  ")
			end)(),
		})
	end)
end

function FlightController:Start() end

return FlightController
