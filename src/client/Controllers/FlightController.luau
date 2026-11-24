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
function FlightController:Run(shipId: string, modeId: string?)
	if running then
		return
	end
	running = true
	-- The mode scales the ship's speeds and the asteroid density
	local mode = Config.mode(modeId)
	local def = table.clone(Config.ship(shipId))
	def.speed *= mode.speed
	def.maxSpeed *= mode.speed
	def.accel *= mode.accel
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

	-- Infinite asteroid field: space is cut into cells (cellSize x cellSize x slab). Cells around
	-- the ship and ahead of it are filled (each cell's content comes from its own seed, so flying
	-- back gives the same rocks) and cells left behind or far to the side are cleared.
	local C = R.cellSize
	local runSeed = rng:NextInteger(1, 1e6)
	local cells = {} -- [key] = { cx, cy, cz, entries }
	-- rocks per cell = rocks per (old) row scaled by the cell's share of that row's area
	local areaShare = (C * C) / (R.halfWidth * 2 * R.halfHeight * 2)

	local function spawnCell(cx: number, cy: number, cz: number)
		local key = `{cx},{cy},{cz}`
		local entries = {}
		cells[key] = { cx = cx, cy = cy, cz = cz, entries = entries }
		local rowZ = cz * R.slab
		if rowZ < R.launchZone then
			return -- clear launch zone
		end
		local cellRng = Random.new(bit32.bxor(runSeed, cx * 73856093, cy * 19349663, cz * 83492791))
		local zone = Config.Zones[zoneFor(rowZ)]
		local perRow = math.min(R.maxRocks, (R.baseRocks + rowZ / 1000 * R.rocksPerKm) * mode.rocks)
		local count = math.floor(perRow * areaShare + cellRng:NextNumber())
		local x0, y0 = cx * C, cy * C
		for _ = 1, count do
			local radius = cellRng:NextNumber(R.rockSize[1], R.rockSize[2]) / 2
			local rx = x0 + cellRng:NextNumber(0, C)
			local ry = y0 + cellRng:NextNumber(0, C)
			local rz = rowZ + cellRng:NextNumber(0, R.slab)
			local rock = part({
				Name = "Rock",
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * radius * 2,
				Position = origin + Vector3.new(rx, ry, -rz),
				Color = zone.rock:Lerp(Color3.new(0, 0, 0), cellRng:NextNumber(0, 0.25)),
				Material = Enum.Material.Rock,
				Parent = folder,
			})
			local entry = { part = rock, radius = radius, x = rx, y = ry, z = rz, passed = false }
			table.insert(rocks, entry)
			table.insert(entries, entry)
		end
		if cellRng:NextNumber() < R.crystalChance * areaShare then
			local gx, gy = x0 + cellRng:NextNumber(0, C), y0 + cellRng:NextNumber(0, C)
			local gem = part({
				Name = "Crystal",
				Size = Vector3.new(1.6, 1.6, 1.6),
				CFrame = CFrame.new(origin + Vector3.new(gx, gy, -rowZ)) * CFrame.Angles(0.6, 0.6, 0),
				Color = zone.accent,
				Material = Enum.Material.Neon,
				Parent = folder,
			})
			local entry = { part = gem, x = gx, y = gy, z = rowZ }
			table.insert(gems, entry)
			table.insert(entries, entry)
		end
		if rowZ > 300 and cellRng:NextNumber() < R.powerupChance * areaShare then
			local ids = { "Magnet", "Bubble", "Double" }
			local id = ids[cellRng:NextInteger(1, #ids)]
			local px, py = x0 + cellRng:NextNumber(0, C), y0 + cellRng:NextNumber(0, C)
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
			local entry = { part = orb, id = id, x = px, y = py, z = rowZ }
			table.insert(powerups, entry)
			table.insert(entries, entry)
		end
		-- space dust for the feeling of speed
		local d = part({
			Name = "Dust",
			Size = Vector3.new(0.15, 0.15, 3),
			Position = origin + Vector3.new(x0 + cellRng:NextNumber(0, C), y0 + cellRng:NextNumber(0, C), -rowZ),
			Color = Color3.fromRGB(200, 210, 255),
			Material = Enum.Material.Neon,
			Transparency = 0.3,
			Parent = folder,
		})
		table.insert(dust, d)
		table.insert(entries, { part = d })
	end

	local lastPrune = 0
	local function updateCells()
		local ccx, ccy = math.floor(x / C), math.floor(y / C)
		local czFrom, czTo = math.floor(z / R.slab), math.floor((z + R.viewDistance) / R.slab)
		for cz = czFrom, czTo do
			for cx = ccx - R.cellsX, ccx + R.cellsX do
				for cy = ccy - R.cellsY, ccy + R.cellsY do
					if not cells[`{cx},{cy},{cz}`] then
						spawnCell(cx, cy, cz)
					end
				end
			end
		end
		if os.clock() - lastPrune > 0.25 then
			lastPrune = os.clock()
			for key, cell in cells do
				if
					cell.cz < czFrom - 1
					or math.abs(cell.cx - ccx) > R.cellsX + 1
					or math.abs(cell.cy - ccy) > R.cellsY + 1
				then
					for _, entry in cell.entries do
						entry.dead = true
						entry.part:Destroy()
					end
					cells[key] = nil
				end
			end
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
			-- the cursor's offset from the centre sets the drift (small dead zone in the middle)
			local function axis(n: number): number
				return if math.abs(n) < 0.08 then 0 else math.clamp((n - math.sign(n) * 0.08) / 0.6, -1, 1)
			end
			tvx, tvy = axis(nx) * def.handling, -axis(ny) * def.handling
		else
			tvx, tvy = kx * def.handling, ky * def.handling
		end
		vx += (tvx - vx) * math.clamp(dt * 10, 0, 1)
		vy += (tvy - vy) * math.clamp(dt * 10, 0, 1)
		-- no walls: the field is endless in every direction
		x += vx * dt
		y += vy * dt

		-- Spawn ahead / clean up behind
		updateCells()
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
			if rock.dead or rock.z < z - 20 then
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
			if gem.dead or gem.z < z - 10 then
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
			if pu.dead or pu.z < z - 10 then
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
			CFrame.lookAt(shipPos + Vector3.new(-vx * 0.03, 3.2 + shake, 14), shipPos + Vector3.new(0, 1, -30))

		FlightController.Changed:Fire({
			distance = z,
			speed = speed,
			crystals = crystals,
			combo = combo,
			shields = shields,
			zone = Config.Zones[zi].name,
			credits = math.floor(
				(z / R.creditsPerStuds + bonusCredits + crystals * R.crystalValue + nearMissCredits) * mode.credits
			),
			mode = mode.name,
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
