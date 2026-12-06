-- Life in the mothership hangar (client only, decoration):
--   * a giant screen over the deck streaming a simulated race (ships weaving through asteroids,
--     crashes, a chase camera that switches between racers)
--   * a live standings board for that race on the right wall
--   * a Galaxia News screen on the left wall: headlines (your last race + galaxy news) and a ticker
--   * spectators on the catwalk who cheer during the pre-race show (workspace attribute
--     "HangarCheer" 0..1, set by HangarController), with crowd audio
--   * small hover drones circling under the ceiling

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local FlightController = require(script.Parent.FlightController)
local RaceShow = require(script.Parent.Parent.RaceShow)
local Crew = require(script.Parent.Parent.Crew)

local H = Config.Hangar

local HangarLifeController = {}

local NEWS = {
	{ "NEBULA GAUNTLET REOPENS", "The asteroid storm is over: pilots are back on the 7 km run" },
	{ "VIPER IS THIS WEEK'S BEST SELLER", "Ship Shop can't keep it on the showroom floor" },
	{ "NOVA COLA SPONSORS INFERNO RUSH", "Every finisher gets a free can (in zero gravity)" },
	{ "PILOTS ASK FOR WIDER RINGS", "Race control: 'Fly better.'" },
	{ "BOTS GETTING FASTER?", "Engineers deny any secret upgrades to the race bots" },
	{ "NEW PAINT: PEARL & CARBON", "Chrome is so last season" },
}

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Size, p.CFrame, p.Color = size, cf, color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

local function screenPart(parent: Instance, size: Vector3, cf: CFrame, face: Enum.NormalId, canvas: Vector2): SurfaceGui
	local frame = part(
		parent,
		size + Vector3.new(1, 1, 0),
		cf * CFrame.new(0, 0, 0.3),
		Color3.fromRGB(45, 48, 62),
		Enum.Material.Metal
	)
	frame.Name = "ScreenFrame"
	local p = part(parent, size, cf, Color3.fromRGB(5, 6, 14))
	p.Name = "Screen"
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.CanvasSize = canvas
	gui.LightInfluence = 0
	gui.Parent = p
	return gui
end

local function text(parent: Instance, props): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextScaled = true
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

------------------------------------------------------------------ simulated race
local function simulatedRace(folder: Folder)
	-- on the concourse side of the glass wall (Glass material hides SurfaceGuis behind it)
	-- big screen hanging over the deck, facing the concourse
	local gui = screenPart(
		folder,
		Vector3.new(46, 20, 0.4),
		CFrame.new(0, 38, H.glassZ + 1.5) * CFrame.Angles(0, math.pi, 0),
		Enum.NormalId.Front,
		Vector2.new(920, 400)
	)
	-- 2D broadcast (3D viewports don't render on world screens): a side-scrolling view of the
	-- race, stars and asteroids streaming past, each racer's ship icon with its name
	local W, Hh = 920, 400
	local view = Instance.new("Frame")
	view.Size = UDim2.fromScale(1, 1)
	view.BackgroundColor3 = Color3.fromRGB(4, 4, 14)
	view.ClipsDescendants = true
	view.Parent = gui
	local rng = Random.new()
	local function dot(size: number, color: Color3, transparency: number?): Frame
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Size = UDim2.fromOffset(size, size)
		f.BackgroundColor3 = color
		f.BackgroundTransparency = transparency or 0
		f.BorderSizePixel = 0
		f.Parent = view
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = f
		return f
	end
	local stars = {}
	for _ = 1, 60 do
		table.insert(stars, {
			f = dot(rng:NextNumber(2, 4), Color3.new(1, 1, 1), 0.3),
			x = rng:NextNumber(0, W),
			y = rng:NextNumber(60, Hh),
			v = rng:NextNumber(40, 120),
		})
	end
	local rocks = {}
	for _ = 1, 14 do
		local size = rng:NextNumber(24, 64)
		table.insert(rocks, {
			f = dot(size, Color3.fromRGB(110, 100, 92)),
			x = rng:NextNumber(0, W),
			y = rng:NextNumber(80, Hh - 20),
			v = rng:NextNumber(220, 320),
		})
	end
	local banner = text(gui, {
		Size = UDim2.new(1, -20, 0, 50),
		Position = UDim2.fromOffset(10, 8),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(255, 220, 100),
		TextStrokeTransparency = 0.3,
		ZIndex = 3,
	})
	local live = text(gui, {
		Size = UDim2.fromOffset(120, 36),
		Position = UDim2.new(1, -130, 0, 12),
		Text = "● LIVE",
		Font = Enum.Font.LuckiestGuy,
		TextColor3 = Color3.fromRGB(255, 70, 70),
		ZIndex = 3,
	})
	-- racers: a ship icon (body + wings + engine glow) and a name tag
	local names = table.clone(Config.Race.botNames)
	local racers = {}
	for i = 1, 6 do
		local def = Config.Ships[rng:NextInteger(1, #Config.Ships)]
		local paint = Config.Paints[rng:NextInteger(2, #Config.Paints)]
		local icon = Instance.new("Frame")
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Size = UDim2.fromOffset(64, 30)
		icon.BackgroundTransparency = 1
		icon.ZIndex = 2
		icon.Parent = view
		local hull = Instance.new("Frame")
		hull.Size = UDim2.fromOffset(48, 12)
		hull.Position = UDim2.fromOffset(10, 9)
		hull.BackgroundColor3 = paint.color or def.color
		hull.BorderSizePixel = 0
		hull.ZIndex = 2
		hull.Parent = icon
		local wing = hull:Clone()
		wing.Size = UDim2.fromOffset(16, 30)
		wing.Position = UDim2.fromOffset(22, 0)
		wing.Parent = icon
		local glow = hull:Clone()
		glow.Size = UDim2.fromOffset(10, 8)
		glow.Position = UDim2.fromOffset(2, 11)
		glow.BackgroundColor3 = paint.glow or def.glow
		glow.Parent = icon
		local tag = text(icon, {
			Size = UDim2.fromOffset(160, 22),
			Position = UDim2.fromOffset(-48, -24),
			TextColor3 = Color3.new(1, 1, 1),
			TextStrokeTransparency = 0.2,
			ZIndex = 2,
		})
		local name = table.remove(names, rng:NextInteger(1, #names)) :: string
		tag.Text = name
		racers[i] = {
			name = name,
			icon = icon,
			tag = tag,
			glow = glow,
			z = i * -6,
			speed = rng:NextNumber(48, 58),
			phase = rng:NextNumber(0, 6.28),
			lane = 90 + (i - 1) * 50,
			downUntil = 0,
		}
	end
	local circuit = Config.Circuits[rng:NextInteger(1, #Config.Circuits)]
	local last = os.clock()
	local standings = {}
	local crashText, crashUntil = "", 0
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		local dt = math.min(now - last, 0.1)
		if dt < 1 / 30 then
			return -- 30 fps is plenty for a screen
		end
		last = now
		for _, st in stars do
			st.x -= st.v * dt
			if st.x < 0 then
				st.x, st.y = W, rng:NextNumber(60, Hh)
			end
			st.f.Position = UDim2.fromOffset(st.x, st.y)
		end
		for _, rock in rocks do
			rock.x -= rock.v * dt
			if rock.x < -40 then
				rock.x, rock.y = W + 40, rng:NextNumber(80, Hh - 20)
			end
			rock.f.Position = UDim2.fromOffset(rock.x, rock.y)
		end
		table.clear(standings)
		for _, r in racers do
			if now >= r.downUntil then
				r.z += r.speed * dt
				if rng:NextNumber() < dt * 0.04 then
					r.downUntil = now + 3
					crashText, crashUntil = `{r.name} CRASHED!`, now + 3
				end
			end
			table.insert(standings, r)
		end
		table.sort(standings, function(a, b)
			return a.z > b.z
		end)
		local lead = standings[1].z
		for i, r in standings do
			local down = now < r.downUntil
			-- the leader flies near the right of the screen, the others trail behind
			local x = W * 0.78 - (lead - r.z) * 6
			local y = r.lane + math.sin(now * 1.4 + r.phase) * 14
			r.icon.Position = UDim2.fromOffset(math.max(x, 40), y)
			r.icon.Rotation = if down then (now * 400) % 360 else math.sin(now * 1.4 + r.phase) * 8
			r.tag.Text = `{i}. {r.name}{if down then "  CRASH" else ""}`
			r.tag.TextColor3 = if down
				then Color3.fromRGB(255, 90, 80)
				elseif i == 1 then Color3.fromRGB(255, 215, 80)
				else Color3.new(1, 1, 1)
			r.glow.BackgroundTransparency = if down then 1 elseif math.floor(now * 10) % 2 == 0 then 0 else 0.4
		end
		if now < crashUntil then
			banner.Text = crashText
			banner.TextColor3 = Color3.fromRGB(255, 90, 80)
		else
			banner.Text = `{string.upper(circuit.name)}  ·  {standings[1].name} LEADS`
			banner.TextColor3 = Color3.fromRGB(255, 220, 100)
		end
		live.TextTransparency = if math.floor(now * 2) % 2 == 0 then 0 else 0.5
		-- a new race once the leader is far enough
		if lead > circuit.length * 0.2 then
			circuit = Config.Circuits[rng:NextInteger(1, #Config.Circuits)]
			for i, r in racers do
				r.z = i * -6
				r.speed = rng:NextNumber(48, 58)
			end
		end
	end)
	-- standings board on the right wall of the concourse
	local board = screenPart(
		folder,
		Vector3.new(30, 16, 0.4),
		CFrame.new(H.size.X / 2 - 1, 16, 80) * CFrame.Angles(0, math.pi / 2, 0),
		Enum.NormalId.Front,
		Vector2.new(600, 320)
	)
	text(board, {
		Size = UDim2.new(1, -20, 0, 50),
		Position = UDim2.fromOffset(10, 6),
		Text = "LIVE STANDINGS",
		Font = Enum.Font.LuckiestGuy,
		TextColor3 = Color3.fromRGB(120, 230, 255),
	})
	local rows = {}
	for i = 1, 6 do
		rows[i] = text(board, {
			Size = UDim2.new(1, -40, 0, 38),
			Position = UDim2.fromOffset(20, 60 + (i - 1) * 42),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = if i == 1 then Color3.fromRGB(255, 215, 80) else Color3.new(1, 1, 1),
		})
	end
	task.spawn(function()
		while board.Parent do
			for i, r in standings do
				if rows[i] then
					rows[i].Text = `{i}.  {r.name}{if os.clock() < r.downUntil then "   (crashed)" else ""}`
				end
			end
			task.wait(0.5)
		end
	end)
end

------------------------------------------------------------------ news screen
local function newsScreen(folder: Folder)
	local gui = screenPart(
		folder,
		Vector3.new(30, 16, 0.4),
		CFrame.new(-H.size.X / 2 + 1, 16, 80) * CFrame.Angles(0, -math.pi / 2, 0),
		Enum.NormalId.Front,
		Vector2.new(600, 320)
	)
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(10, 40, 70)
	bg.Parent = gui
	text(bg, {
		Size = UDim2.new(1, -20, 0, 54),
		Position = UDim2.fromOffset(10, 6),
		Text = "GALAXIA NEWS",
		Font = Enum.Font.LuckiestGuy,
		TextColor3 = Color3.fromRGB(150, 240, 255),
	})
	local headline = text(bg, {
		Size = UDim2.new(1, -30, 0, 110),
		Position = UDim2.fromOffset(15, 70),
		Font = Enum.Font.LuckiestGuy,
		TextColor3 = Color3.fromRGB(255, 225, 120),
		TextWrapped = true,
	})
	local sub = text(bg, {
		Size = UDim2.new(1, -30, 0, 60),
		Position = UDim2.fromOffset(15, 186),
		TextColor3 = Color3.fromRGB(210, 240, 255),
		TextWrapped = true,
	})
	local tickerBar = Instance.new("Frame")
	tickerBar.Size = UDim2.new(1, 0, 0, 44)
	tickerBar.Position = UDim2.new(0, 0, 1, -44)
	tickerBar.BackgroundColor3 = Color3.fromRGB(200, 40, 50)
	tickerBar.ClipsDescendants = true
	tickerBar.Parent = bg
	local ticker = text(tickerBar, {
		Size = UDim2.fromOffset(2400, 44),
		TextScaled = false,
		TextSize = 28,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local stories = table.clone(NEWS)
	local function rebuildTicker()
		local bits = {}
		for _, story in stories do
			table.insert(bits, story[1])
		end
		ticker.Text = table.concat(bits, "   ·   ")
	end
	rebuildTicker()
	-- your last race becomes the top story
	FlightController.RaceOver.Event:Connect(function(data, log)
		local h = RaceShow.headlines(data, log)
		table.insert(stories, 1, { h.main, h.sub })
		table.insert(stories, 2, { h.crash, "Galaxia News race desk" })
		while #stories > 10 do
			table.remove(stories)
		end
		rebuildTicker()
	end)
	local index = 0
	task.spawn(function()
		while gui.Parent do
			index = index % #stories + 1
			headline.Text = stories[index][1]
			sub.Text = stories[index][2]
			task.wait(6)
		end
	end)
	RunService.Heartbeat:Connect(function(dt)
		local x = ticker.Position.X.Offset - dt * 90
		if x < -ticker.TextBounds.X then
			x = 600
		end
		ticker.Position = UDim2.fromOffset(x, 0)
	end)
end

------------------------------------------------------------------ catwalk crowd
local function catwalkCrowd(folder: Folder)
	local rng = Random.new(7)
	local fans = {}
	local d = H.size.Z
	for x = -66, 66, 3.6 do
		for row, z in { d / 2 - 6, d / 2 - 2.5 } do
			if rng:NextNumber() < 0.75 then
				local base = CFrame.new(x + rng:NextNumber(-0.5, 0.5), 22 + (row - 1) * 0.6, z)
					* CFrame.Angles(0, math.pi / 2, 0) -- facing the bay (-Z)
				table.insert(fans, FlightController.buildFan(folder, base, rng))
			end
		end
	end
	local cheer = Instance.new("Sound")
	cheer.SoundId = Config.Sounds.crowdCheer
	cheer.Looped = true
	cheer.Volume = 0
	cheer.Parent = folder
	cheer:Play()
	local level = 0
	RunService.Heartbeat:Connect(function(dt)
		local target = workspace:GetAttribute("HangarCheer") or 0
		level += (target - level) * math.min(1, dt * 4)
		cheer.Volume = 0.03 + level * 0.45
		local now = os.clock()
		for _, fan in fans do
			local hop = math.max(0, math.sin(now * (6 + level * 8) + fan.phase)) * (0.15 + level * 2.4)
			local sway = math.sin(now * 1.3 + fan.phase) * 0.05
			local cf = fan.base * CFrame.new(0, hop, 0) * CFrame.Angles(sway, 0, 0)
			fan.body.CFrame = cf
			fan.head.CFrame = cf * FlightController.FAN_HEAD
		end
	end)
end

------------------------------------------------------------------ drones
local function drones(folder: Folder)
	local list = {}
	for i = 1, 4 do
		local body =
			part(folder, Vector3.new(2.4, 0.8, 2.4), CFrame.new(), Color3.fromRGB(60, 64, 80), Enum.Material.Metal)
		local lamp = part(
			folder,
			Vector3.new(0.6, 0.6, 0.6),
			CFrame.new(),
			if i % 2 == 0 then Color3.fromRGB(255, 70, 70) else Color3.fromRGB(70, 200, 255),
			Enum.Material.Neon
		)
		lamp.Shape = Enum.PartType.Ball
		list[i] = { body = body, lamp = lamp, phase = i * 1.6, radius = 30 + i * 8, height = 40 + (i % 2) * 4 }
	end
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for _, d in list do
			local a = now * 0.25 + d.phase
			local pos = Vector3.new(
				math.cos(a) * d.radius,
				d.height + math.sin(now * 2 + d.phase) * 0.6,
				math.sin(a) * d.radius * 0.6
			)
			d.body.CFrame = CFrame.lookAt(pos, pos + Vector3.new(-math.sin(a), 0, math.cos(a)))
			d.lamp.CFrame = d.body.CFrame * CFrame.new(0, -0.6, 0)
			d.lamp.Transparency = if math.floor(now * 2 + d.phase) % 2 == 0 then 0 else 0.7
		end
	end)
end

------------------------------------------------------------------ staff bots
-- Crew members (Crew.luau) walking around the plaza between random spots (they avoid the RACE
-- gate and the two centrepieces), pausing now and then, chatting and greeting the player.
local function staffBots(folder: Folder)
	local rng = Random.new(42)
	local P = Config.Palette
	local z0, z1 = H.glassZ + 8, H.size.Z / 2 - 10
	local zc = (H.glassZ + 2 + H.size.Z / 2 - 2) / 2
	local blockers = {
		{ Vector3.new(0, 0, H.menuSquare.Z), 16 },
		{ Vector3.new(-52, 0, zc + 14), 24 },
		{ Vector3.new(52, 0, zc + 14), 24 },
	}
	local function free(pos: Vector3): boolean
		for _, blocker in blockers do
			if (Vector3.new(pos.X, 0, pos.Z) - blocker[1]).Magnitude < blocker[2] then
				return false
			end
		end
		return true
	end
	local function randomSpot(): Vector3
		for _ = 1, 30 do
			local pos = Vector3.new(rng:NextNumber(-H.size.X / 2 + 16, H.size.X / 2 - 16), 0, rng:NextNumber(z0, z1))
			if free(pos) then
				return pos
			end
		end
		return Vector3.new(0, 0, z1)
	end
	local function pathClear(a: Vector3, b: Vector3): boolean
		for k = 1, 10 do
			if not free(a:Lerp(b, k / 10)) then
				return false
			end
		end
		return true
	end
	local walkers = {}
	for i = 1, 12 do
		local start = randomSpot()
		local bot = Crew.spawn(folder, {
			vest = if i % 3 == 0 then P.orange else P.cyan,
			tablet = rng:NextNumber() < 0.4,
			pos = start,
			heading = rng:NextNumber(0, math.pi * 2),
			speed = rng:NextNumber(5, 7.5),
		})
		table.insert(walkers, { bot = bot, target = start, wait = rng:NextNumber(0, 3) })
	end
	RunService.Heartbeat:Connect(function(dt)
		for _, w in walkers do
			local b = w.bot
			b.walking = false
			if os.clock() < b.talkUntil then
				continue -- stops to talk
			end
			if w.wait > 0 then
				w.wait -= dt
				continue
			end
			local to = w.target - b.pos
			if to.Magnitude < 0.5 then
				-- arrived: pause, then pick a new spot reachable in a straight line
				w.wait = rng:NextNumber(1, 5)
				for _ = 1, 10 do
					local spot = randomSpot()
					if pathClear(b.pos, spot) then
						w.target = spot
						break
					end
				end
			else
				b.walking = true
				b.pos += to.Unit * math.min(to.Magnitude, b.speed * dt)
				local want = math.atan2(-to.X, -to.Z)
				local diff = (want - b.heading + math.pi) % (math.pi * 2) - math.pi
				b.heading += diff * math.min(1, dt * 8)
			end
		end
	end)
end

------------------------------------------------------------------ ship shop & lounge crew
-- Ship Shop: the clerk behind the counter, a welder kneeling at a bay, an inspector with a
-- tablet, a mechanic walking the aisle and a service droid. Pilot Lounge: two pilots chatting on
-- the couches.
local function shopCrew(folder: Folder)
	local P = Config.Palette
	local slots = H.showroom
	local aisle = H.shopAisleZ
	local counter = H.shopCounter
	Crew.spawn(folder, {
		pos = counter + Vector3.new(0, 0, 4),
		heading = 0, -- faces the door (-Z)
		vest = P.orange,
		cap = P.orange,
		chatty = false,
		lines = {
			"Welcome to the Ship Shop! Take a look around.",
			"Every ship here is race-ready. Check the stands.",
			"Looking for speed? Bay 8 is something special.",
			"Credits short? Win a few races and come back!",
		},
	})
	local function side(slot: Vector3, dx: number, dz: number, heading: number, opts)
		opts.pos = slot + Vector3.new(dx, 0, dz)
		opts.heading = heading
		return Crew.spawn(folder, opts)
	end
	side(slots[2], -9, 0, -math.pi / 2, { pose = "weld", vest = P.orange, cap = P.charcoal }) -- facing +X, at the ship
	side(slots[6], 8, -4, math.pi / 2, { pose = "inspect", tablet = true })
	side(slots[4], 0, -12, math.pi, { tablet = true })
	-- a mechanic walking up and down the aisle
	local walker = Crew.spawn(folder, { pos = Vector3.new(20, 0, aisle), vest = P.cyan })
	local ends = { Vector3.new(14, 0, aisle - 3), Vector3.new(150, 0, aisle - 3) }
	local goal, pause = 2, 0
	-- service droid: barrel body, dome head with a cyan eye, rolls along the aisle and beeps
	local droid = Instance.new("Model")
	droid.Name = "Droid"
	local function dpart(size: Vector3, color: Color3, shape: Enum.PartType?, material: Enum.Material?)
		local p = part(droid, size, CFrame.new(), color, material)
		if shape then
			p.Shape = shape
		end
		return p
	end
	local body = dpart(Vector3.new(3, 2.4, 2.4), P.white, Enum.PartType.Cylinder)
	local band = dpart(Vector3.new(0.5, 2.5, 2.5), P.cyan, Enum.PartType.Cylinder, Enum.Material.Neon)
	local head = dpart(Vector3.new(2.3, 2.3, 2.3), P.white:Lerp(P.indigo, 0.2), Enum.PartType.Ball)
	local eye = dpart(Vector3.new(0.5, 0.5, 0.3), P.cyan, nil, Enum.Material.Neon)
	droid.Parent = folder
	local droidX, droidDir = 60, 1
	RunService.Heartbeat:Connect(function(dt)
		-- walker
		if os.clock() >= walker.talkUntil then
			if pause > 0 then
				pause -= dt
				walker.walking = false
			else
				local to = ends[goal] - walker.pos
				if to.Magnitude < 0.5 then
					goal, pause = 3 - goal, 3
				else
					walker.walking = true
					walker.pos += to.Unit * math.min(to.Magnitude, walker.speed * dt)
					walker.heading = math.atan2(-to.X, -to.Z)
				end
			end
		else
			walker.walking = false
		end
		-- droid
		droidX += droidDir * 4 * dt
		if droidX > 140 or droidX < 30 then
			droidDir = -droidDir
		end
		local t = os.clock()
		local root = CFrame.new(droidX, 0, aisle + 4)
			* CFrame.Angles(0, if droidDir > 0 then -math.pi / 2 else math.pi / 2, 0)
		body.CFrame = root * CFrame.new(0, 1.5, 0) * CFrame.Angles(0, 0, math.rad(90))
		band.CFrame = root * CFrame.new(0, 2, 0) * CFrame.Angles(0, 0, math.rad(90))
		head.CFrame = root * CFrame.new(0, 3, 0) * CFrame.Angles(0, math.sin(t * 1.3) * 0.8, 0)
		eye.CFrame = head.CFrame * CFrame.new(0, 0.3, -1.05)
	end)
	-- Pilot Lounge: two pilots on the couches, facing each other across the table
	local zc = H.size.Z / 2 + 2 + H.roomDepth / 2
	local a = Crew.spawn(folder, {
		pos = Vector3.new(-42, 0.4, zc - 8),
		heading = math.pi,
		pose = "sit",
		suit = P.indigo,
		vest = P.red,
		cap = P.red,
	})
	local b = Crew.spawn(folder, {
		pos = Vector3.new(-38, 0.4, zc + 8),
		heading = 0,
		pose = "sit",
		suit = P.indigo,
		vest = P.white,
		cap = P.charcoal,
	})
	a.lines = { "Grab a seat, pilot. Races are better with snacks.", "Ever tried the corkscrew on Nebula? Wild." }
	b.lines = { "I crashed on lap two. Again.", "Tip: hold the boost on the straights." }
end

function HangarLifeController:Start()
	workspace:WaitForChild("Lobby")
	local folder = Instance.new("Folder")
	folder.Name = "HangarLife"
	folder.Parent = workspace
	simulatedRace(folder)
	newsScreen(folder)
	catwalkCrowd(folder)
	drones(folder)
	staffBots(folder)
	shopCrew(folder)
	Crew.start()
	-- crew greet you about your last race
	FlightController.RaceOver.Event:Connect(function(data)
		Crew.lastRace = { place = data and data.place, finished = data and data.finished }
	end)
end

return HangarLifeController
