-- The first flight: a new pilot learns every control before the menu opens. Each step shows one
-- control and only ends once the player has really used it:
--   STEER (all four directions), BOOST (held), ROLL (Q and E, keyboard only), ITEM (fly through a
--   blue ring, fire the missile at an asteroid), DODGE (three asteroids)
-- It flies in its own piece of space (no race, nothing to lose). MenuController runs it on the first
-- launch and from HOW TO PLAY; the server remembers it (profile.tutorial, attribute TutorialDone).
-- SKIP leaves it at any time and counts as done. Black fades hide both cuts (menu <-> tutorial).
--   Tutorial.run() yields until it is finished or skipped -> true, or false when a race started
--   Tutorial.cover() makes the screen black at once; run() fades in from it, or call uncover()

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Atmosphere = require(script.Parent.Atmosphere)
local FlightController = require(script.Parent.Controllers.FlightController)
local Juice = require(script.Parent.Juice)
local RaceItems = require(script.Parent.RaceItems)
local RockFx = require(script.Parent.RockFx)
local RockMesh = require(script.Parent.RockMesh)
local TouchControls = require(script.Parent.TouchControls)
local Ui = require(script.Parent.Ui)

local P = Config.Palette
local R = Config.Run
local player = Players.LocalPlayer

local Tutorial = {}

local ORIGIN = Vector3.new(0, 9000, 0) -- far above everything else
local LIMIT_X, LIMIT_Y = 26, 15 -- how far the ship can move from the middle
local ROCK_AHEAD = 420
local FADE = 0.35 -- s to black, and back
local running = false

-- Black screen over everything (under the loading screen)
local black: Frame? = nil
local function curtain(): Frame
	if not black then
		local gui = Instance.new("ScreenGui")
		gui.Name = "Curtain"
		gui.IgnoreGuiInset = true
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 900
		local frame = Instance.new("Frame")
		frame.Size = UDim2.fromScale(1, 1)
		frame.BackgroundColor3 = Color3.new(0, 0, 0)
		frame.BackgroundTransparency = 1
		frame.BorderSizePixel = 0
		frame.Visible = false
		frame.Active = true -- (no clicks on what is behind)
		frame.Parent = gui
		gui.Parent = player:WaitForChild("PlayerGui")
		black = frame
	end
	return black :: Frame
end

local function fade(toBlack: boolean)
	local frame = curtain()
	frame.Visible = true
	local tween = TweenService:Create(frame, TweenInfo.new(FADE, Enum.EasingStyle.Quad), {
		BackgroundTransparency = if toBlack then 0 else 1,
	})
	tween:Play()
	tween.Completed:Wait()
	frame.Visible = toBlack
end

function Tutorial.cover()
	local frame = curtain()
	frame.BackgroundTransparency, frame.Visible = 0, true
end

function Tutorial.uncover()
	fade(false)
end

function Tutorial.run(): boolean
	if running then
		return false
	end
	running = true
	-- a race can start at any moment (a friend's room): it takes over at once
	local aborted = false
	local raceStarted = Remotes.Race.OnClientEvent:Connect(function(kind: string)
		if kind == "Start" then
			aborted = true
			local frame = curtain()
			frame.Visible, frame.BackgroundTransparency = false, 1
		end
	end)
	fade(true)
	RockMesh.wait(5) -- (right after the launch the asteroids may still be in the making)
	if aborted then
		curtain().Visible = false
		raceStarted:Disconnect()
		running = false
		return false
	end
	player:SetAttribute("InRace", true) -- (client only) hides the menu and the pills
	local folder = Instance.new("Folder")
	folder.Name = "Tutorial"
	folder.Parent = workspace
	local camera = workspace.CurrentCamera
	local rng = Random.new()
	local style = Config.asteroidStyle(player:GetAttribute("RockStyle"))

	local def = table.clone(Config.ship(player:GetAttribute("Ship") or "Scout"))
	def.paint, def.decor = player:GetAttribute("Paint"), player:GetAttribute("Decor")
	def.trail, def.build = player:GetAttribute("Trail"), player:GetAttribute("Build")
	local ship = FlightController.buildShip(def, folder)
	FlightController.addTrails(ship)
	Atmosphere.race(Config.galaxy(player:GetAttribute("Galaxy")).id, R.viewDistance, nil)
	camera.CameraType = Enum.CameraType.Scriptable
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.Anchored = true
	end

	-- track space like the races: x right, y up, z = distance ahead
	local function frame(x: number, y: number, z: number): CFrame
		return CFrame.new(ORIGIN + Vector3.new(x, y, -z))
	end

	local x, y, z, vx, vy, roll = 0, 0, 0, 0, 0, 0
	local boosting = false
	local steps, current, stepDone = {}, 0, false
	local finished = false

	---------------------------------------------------------------- asteroids
	local rocks = {}
	local function addRock(rx: number, ry: number, rz: number, radius: number, aimed: boolean?)
		local part: BasePart? = RockMesh.make(style.shape, rng:NextInteger(0, 100), radius)
		if not part then
			part = Instance.new("Part")
			part.Anchored, part.CanCollide = true, false
			part.Size = Vector3.one * radius * 1.5
		end
		part.Color = style.color or Config.Zones[1].rock:Lerp(Color3.fromRGB(205, 196, 190), 0.55)
		part.Material = style.material or Enum.Material.Rock
		RockFx.surface(part, style)
		part.CFrame = frame(rx, ry, rz) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0)
		part.Parent = folder
		local rock = { part = part, x = rx, y = ry, z = rz, radius = radius, aimed = aimed }
		table.insert(rocks, rock)
		return rock
	end
	local function shatter(rock)
		RockFx.shatter(folder, rock.part, rock.radius, Vector3.new(0, 0, -40), style)
		rock.part:Destroy()
		rock.gone = true
	end
	-- scenery: rocks all around, never in the way
	local function scenery(rz: number)
		local angle, far = rng:NextNumber(0, math.pi * 2), rng:NextNumber(48, 120)
		addRock(math.cos(angle) * far, math.sin(angle) * far * 0.7, rz, rng:NextNumber(4, 11))
	end
	for i = 1, 24 do
		scenery(i / 24 * ROCK_AHEAD)
	end

	---------------------------------------------------------------- card
	local gui = Ui.new("ScreenGui", {
		Name = "Tutorial",
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		DisplayOrder = 8,
		Parent = player:WaitForChild("PlayerGui"),
	})
	Ui.autoScale(gui)
	local card = Ui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 64),
		Size = UDim2.fromOffset(640, 196),
		BackgroundColor3 = P.charcoal,
		Parent = gui,
	}, { Ui.corner(14) })
	Ui.stylePanel(card, P.cyan)
	local pop = Ui.new("UIScale", { Parent = card })
	Ui.button({
		Name = "Skip",
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(150, 50),
		Position = UDim2.new(1, -28, 0, 64),
		Text = "SKIP",
		TextSize = 22,
		BackgroundColor3 = P.charcoal,
		Parent = gui,
	}, function()
		finished = true
	end)
	local function label(props)
		props.Parent = props.Parent or card
		return Ui.label(props)
	end
	local count = label({
		Size = UDim2.new(1, 0, 0, 22),
		Position = UDim2.fromOffset(0, 14),
		TextSize = 18,
		TextColor3 = P.cyan,
	})
	local title = label({
		Size = UDim2.new(1, 0, 0, 40),
		Position = UDim2.fromOffset(0, 36),
		TextSize = 38,
		Font = Ui.Fonts.title,
	})
	local help = label({
		Size = UDim2.new(1, -40, 0, 26),
		Position = UDim2.fromOffset(20, 80),
		TextSize = 20,
		TextScaled = false,
	})
	local row = Ui.new("Frame", {
		Size = UDim2.new(1, 0, 0, 54),
		Position = UDim2.fromOffset(0, 122),
		BackgroundTransparency = 1,
		Parent = card,
	}, {
		Ui.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 12),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	-- one box per thing to do; it fills up in cyan (0 to 1)
	local goals = {}
	local function setGoals(names: { string })
		for _, g in goals do
			g.box:Destroy()
		end
		goals = {}
		for i, name in names do
			local box = Ui.new("Frame", {
				Size = UDim2.fromOffset(math.max(70, #name * 15 + 34), 54),
				BackgroundColor3 = P.indigo,
				LayoutOrder = i,
				ClipsDescendants = true,
				Parent = row,
			}, { Ui.corner(8) })
			local fill = Ui.new("Frame", {
				Size = UDim2.fromScale(0, 1),
				BackgroundColor3 = P.cyan:Lerp(P.charcoal, 0.25),
				BorderSizePixel = 0,
				Parent = box,
			}, { Ui.corner(8) })
			label({
				Size = UDim2.fromScale(1, 1),
				Text = name,
				TextSize = 22,
				Font = Ui.Fonts.title,
				ZIndex = 2,
				Parent = box,
			})
			goals[i] = { box = box, fill = fill, value = 0 }
		end
	end
	local chime = Instance.new("Sound")
	chime.SoundId, chime.Volume, chime.PlaybackSpeed = Config.Sounds.powerup, 0.4, 1.4
	chime.Parent = folder
	local function ding(speed: number)
		chime.PlaybackSpeed, chime.TimePosition = speed, 0
		chime:Play()
	end
	local function progress(i: number, value: number)
		local g = goals[i]
		if not g or value <= g.value then
			return
		end
		if value >= 1 and g.value < 1 then
			ding(1.5 + i * 0.12)
		end
		g.value = math.min(value, 1)
		g.fill.Size = UDim2.fromScale(g.value, 1)
	end

	---------------------------------------------------------------- item (the real slot and missile)
	local target = nil -- the asteroid to shoot
	local ring = nil -- the blue ring flying at us
	local items
	items = RaceItems.new({
		folder = folder,
		frame = frame,
		popup = function() end,
		locate = function(name: string?)
			if name == "ROCK" then
				if target and not target.gone then
					return target.x, target.y, target.z
				end
				return nil
			end
			return x, y, z
		end,
		blast = function(_, _, sz: number): boolean
			if target and not target.gone and sz > target.z - target.radius then
				shatter(target)
				Juice.shake(0.5, 0.4)
				progress(2, 1)
				items.event("ShotEnd", { id = 1, kind = "Homing" })
				return true
			end
			return false
		end,
		onSelf = function() end,
		onHit = function()
			return true
		end,
		onRivalHit = function() end,
		wrecked = function()
			return false
		end,
		onScore = function() end,
		onFire = function(kind: string)
			target = addRock(0, -5, z + 260, 11)
			items.event("Shot", {
				id = 1,
				kind = kind,
				owner = player.DisplayName,
				target = "ROCK",
				x = x,
				y = y,
				z = z,
				speed = 330,
			})
		end,
	})
	local function launchRing()
		local parts = {}
		for k = 0, 13 do
			local a = k / 14 * math.pi * 2
			local seg = Instance.new("Part")
			seg.Anchored, seg.CanCollide, seg.CastShadow = true, false, false
			seg.Size = Vector3.new(3.8, 0.9, 0.9)
			seg.Color, seg.Material = P.cyan, Enum.Material.Neon
			seg.Parent = folder
			table.insert(parts, {
				part = seg,
				offset = CFrame.new(math.cos(a) * 8, math.sin(a) * 8, 0) * CFrame.Angles(0, 0, a + math.pi / 2),
			})
		end
		ring = { x = 0, y = 0, z = z + 300, parts = parts }
	end
	local function dropRing()
		if ring then
			for _, p in ring.parts do
				p.part:Destroy()
			end
			ring = nil
		end
	end

	---------------------------------------------------------------- steps
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local dodged, nextRock = 0, 0
	local function step(name: string, text: string, names: { string }, start: (() -> ())?, update: ((number) -> ())?)
		table.insert(steps, { name = name, text = text, goals = names, start = start, update = update })
	end
	step(
		"STEER",
		if touch then "Drag your finger anywhere on the screen" else "Move the MOUSE, or use  W A S D",
		{ "LEFT", "RIGHT", "UP", "DOWN" },
		nil,
		function()
			progress(1, -x / 14)
			progress(2, x / 14)
			progress(3, y / 9)
			progress(4, -y / 9)
		end
	)
	step(
		"BOOST",
		if touch then "Hold the BOOST button" else "Hold LEFT CLICK or SPACE",
		{ if touch then "HOLD BOOST" else "HOLD TO BOOST" },
		nil,
		function(dt)
			if boosting then
				progress(1, goals[1].value + dt / 1.5)
			end
		end
	)
	if not touch then
		step("ROLL", "Q and E turn your ship to slip through gaps", { "Q", "E" }, nil, function(dt)
			if UserInputService:IsKeyDown(Enum.KeyCode.Q) then
				progress(1, goals[1].value + dt / 0.5)
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.E) then
				progress(2, goals[2].value + dt / 0.5)
			end
		end)
	end
	step(
		"ITEMS",
		if touch
			then "Blue rings give an item. Tap it to fire!"
			else "Blue rings give an item. Press F or RIGHT CLICK to fire!",
		{ "BLUE RING", "FIRE" },
		launchRing,
		function() end
	)
	step("DODGE", "Asteroids blow your ship up. Get out of their way!", { "1", "2", "3" }, function()
		dodged, nextRock = 0, 0.8
	end, function(dt)
		nextRock -= dt
		if nextRock <= 0 and dodged < 3 then
			nextRock = 2.2
			addRock(x, y, z + 300, 7, true)
		end
	end)

	local function begin(i: number)
		current, stepDone = i, false
		local s = steps[i]
		count.Text = `{i} / {#steps}`
		title.Text, title.TextColor3 = s.name, P.white
		help.Text = s.text
		setGoals(s.goals)
		pop.Scale = 0.85
		TweenService:Create(pop, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		if s.start then
			s.start()
		end
	end
	local function complete()
		stepDone = true
		title.Text, title.TextColor3 = "GOT IT!", P.cyan
		ding(2)
		Juice.kick(6)
		task.delay(0.9, function()
			if aborted or finished then
				return
			elseif steps[current + 1] then
				begin(current + 1)
				return
			end
			count.Text, help.Text = "", "Orange rings give you speed. Now win some races!"
			title.Text = "READY TO RACE"
			setGoals({})
			task.wait(2.2)
			finished = true
		end)
	end

	---------------------------------------------------------------- flight
	local useMouse, lastMouse = false, UserInputService:GetMouseLocation()
	local function key(a: Enum.KeyCode, b: Enum.KeyCode): number
		return if UserInputService:IsKeyDown(a) or UserInputService:IsKeyDown(b) then 1 else 0
	end
	local function fly(dt: number)
		dt = math.min(dt, 1 / 20)
		local touchSteer, touchBoost = TouchControls.poll()
		local K = Enum.KeyCode
		local kx = key(K.D, K.Right) - key(K.A, K.Left)
		local ky = key(K.W, K.Up) - key(K.S, K.Down)
		local mouse = UserInputService:GetMouseLocation()
		if (mouse - lastMouse).Magnitude > 2 then
			useMouse = true
		elseif kx ~= 0 or ky ~= 0 then
			useMouse = false
		end
		lastMouse = mouse
		local sx, sy = kx, ky
		if touchSteer then
			sx, sy = touchSteer.X, touchSteer.Y
		elseif useMouse then
			local size = camera.ViewportSize
			local function axis(n: number): number
				return if math.abs(n) < 0.08 then 0 else math.clamp((n - math.sign(n) * 0.08) / 0.6, -1, 1)
			end
			sx, sy = axis((mouse.X / size.X - 0.5) * 2), -axis((mouse.Y / size.Y - 0.5) * 2)
		end
		boosting = touchBoost
			or UserInputService:IsKeyDown(K.Space)
			or (not touchSteer and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1))
		if not touchSteer then
			roll += (key(K.Q, K.Q) - key(K.E, K.E)) * R.rollSpeed * dt
		end
		local cr, sr = math.cos(roll), math.sin(roll)
		sx, sy = sx * cr - sy * sr, sx * sr + sy * cr
		local ease = math.clamp(dt * 8, 0, 1)
		vx += (sx * 34 - vx) * ease
		vy += (sy * 26 - vy) * ease
		x = math.clamp(x + vx * dt, -LIMIT_X, LIMIT_X)
		y = math.clamp(y + vy * dt, -LIMIT_Y, LIMIT_Y)
		z += (if boosting then 230 else 120) * dt
		ship:SetAttribute("Boost", boosting)
		Juice.streaks(boosting)

		-- asteroids: the scenery comes back ahead, the aimed ones hit or miss
		for i = #rocks, 1, -1 do
			local rock = rocks[i]
			if rock.aimed and not rock.gone and rock.z < z + 2 then
				local near = Vector2.new(rock.x - x, rock.y - y).Magnitude < rock.radius + R.shipRadius
				rock.aimed = nil
				if near then
					shatter(rock)
					Juice.pulse(P.red, 0.7, 0.8)
					Juice.shake(1, 0.5)
					help.Text = "Ouch! In a race that slows you down for 3 seconds"
				else
					dodged += 1
					progress(dodged, 1)
				end
			end
			if rock.gone or rock.z < z - 40 then
				rock.part:Destroy()
				table.remove(rocks, i)
				if not rock.gone and rock.radius <= 11 and #rocks < 24 then
					scenery(z + ROCK_AHEAD)
				end
			end
		end
		if ring then
			-- (it drifts toward the ship: nobody gets stuck here)
			local pull = math.min(1, dt * 2)
			ring.x += (x - ring.x) * pull
			ring.y += (y - ring.y) * pull
			for _, p in ring.parts do
				p.part.CFrame = frame(ring.x, ring.y, ring.z) * p.offset
			end
			if ring.z <= z then
				dropRing()
				progress(1, 1)
				Juice.flash(P.cyan, 0.25, 0.3)
				items.event("Item", { id = "Homing" })
			end
		end
		items.step(dt)

		local s = steps[current]
		if s and not stepDone and not finished then
			s.update(dt)
			local all = true
			for _, g in goals do
				all = all and g.value >= 1
			end
			if all then
				complete()
			end
		end

		-- the race camera: behind the ship, rolling with it
		local fovAdd, shake = Juice.camera(dt)
		local at = frame(x, y, z)
		FlightController.placeShip(
			ship,
			at * CFrame.Angles(0, 0, roll) * CFrame.Angles(vy * 0.008, -vx * 0.006, -vx * 0.016)
		)
		camera.FieldOfView += ((if boosting then 84 else 70) + fovAdd - camera.FieldOfView) * math.min(1, dt * 8)
		local eye = frame(x * 0.8, y * 0.8, z) * CFrame.Angles(0, 0, roll) * CFrame.new(0, 4.5, 17)
		camera.CFrame = eye * CFrame.Angles(math.rad(-4), 0, 0) + shake
	end
	RunService:BindToRenderStep("Tutorial", Enum.RenderPriority.Camera.Value + 2, fly)

	begin(1)
	fade(false)
	while not finished and not aborted do
		task.wait()
	end
	if not aborted then
		fade(true)
	end
	raceStarted:Disconnect()
	if aborted then
		curtain().Visible = false
	end

	RunService:UnbindFromRenderStep("Tutorial")
	items.destroy()
	gui:Destroy()
	folder:Destroy()
	Juice.streaks(false)
	running = false
	if not aborted then
		Atmosphere.lobby()
		camera.FieldOfView = 70
		if root then
			root.Anchored = false
		end
		player:SetAttribute("InRace", false)
		task.wait(0.1) -- (the menu takes the camera back behind the black)
		fade(false)
	end
	return not aborted
end

return Tutorial
