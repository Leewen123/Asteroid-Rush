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
local Ads = require(ReplicatedStorage.Shared.Ads)

local H = Config.Hangar

local HangarLifeController = {}

local liveStandings = {} -- the simulated race's order (shared with the lounge TV)
local liveCircuit = ""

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
	l.Font = Enum.Font.GothamBold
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
	-- 2D "onboard camera" broadcast (3D viewports don't render on world screens): the same view
	-- as real gameplay. Chase cam behind one racer flying down the indigo asteroid tube: rocks
	-- rushing at the camera, cyan tube corner brackets that bend through turns, checkpoint arches,
	-- rivals ahead with name tags, speed streaks, and a broadcast HUD (LIVE, lap, positions).
	local P = Config.Palette
	local W, Hh = 920, 400
	local view = Instance.new("Frame")
	view.Size = UDim2.fromScale(1, 1)
	view.BackgroundColor3 = Color3.new(1, 1, 1)
	view.ClipsDescendants = true
	view.Parent = gui
	local sky = Instance.new("UIGradient")
	sky.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(22, 22, 70)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(52, 50, 140)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(18, 18, 58)),
	})
	sky.Rotation = 90
	sky.Parent = view
	local rng = Random.new()
	local function box2(size: Vector2, color: Color3, z: number, round: boolean?): Frame
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Size = UDim2.fromOffset(size.X, size.Y)
		f.BackgroundColor3 = color
		f.BorderSizePixel = 0
		f.ZIndex = z
		f.Parent = view
		if round then
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0.5, 0)
			c.Parent = f
		end
		return f
	end
	for _ = 1, 50 do
		local st = box2(Vector2.new(2, 2), P.white, 1, true)
		st.Position = UDim2.fromOffset(rng:NextNumber(0, W), rng:NextNumber(0, Hh))
		st.BackgroundTransparency = rng:NextNumber(0.1, 0.6)
	end
	-- projection: tube space (x right, y up, z ahead) -> screen; the vanishing point and the far
	-- end of the tube sway with the track's turns
	local FAR, FOCAL = 600, 330
	local cx, cy = W / 2, Hh * 0.46
	local curve = 0 -- current turn (-1..1)
	local function project(x: number, y: number, z: number): (number, number, number)
		local k = FOCAL / math.max(z, 1)
		local bend = curve * (z / FAR) ^ 2 * W * 0.55
		return cx + x * k + bend, cy - y * k, k
	end
	-- rocks
	local ROCK_COLORS = { Color3.fromRGB(112, 112, 168), Color3.fromRGB(128, 116, 186), Color3.fromRGB(88, 88, 112) }
	local rocks = {}
	for _ = 1, 26 do
		local f = box2(Vector2.new(10, 10), ROCK_COLORS[rng:NextInteger(1, 3)], 3)
		local shade = Instance.new("UIGradient")
		shade.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(205, 205, 222))
		shade.Rotation = 45
		shade.Parent = f
		table.insert(rocks, { f = f, x = 0, y = 0, z = rng:NextNumber(20, FAR), r = 6, spin = rng:NextNumber(-90, 90) })
	end
	local function resetRock(rock)
		rock.x, rock.y = rng:NextNumber(-90, 90), rng:NextNumber(-55, 55)
		rock.r = rng:NextNumber(3, 9)
		rock.z = FAR
	end
	for _, rock in rocks do
		resetRock(rock)
		rock.z = rng:NextNumber(20, FAR)
	end
	-- tube corner brackets every 60 units; every 5th is a full checkpoint arch
	local TX, TY = 80, 50
	local brackets = {}
	for k = 0, 9 do
		local pieces = {}
		for _ = 1, 8 do
			table.insert(pieces, box2(Vector2.new(4, 4), P.cyan, 2))
		end
		table.insert(brackets, { pieces = pieces, z = k * 60 + 20, n = k })
	end
	-- speed streaks
	local streaks = {}
	for _ = 1, 16 do
		local f = box2(Vector2.new(60, 2), P.white, 4)
		table.insert(streaks, { f = f, a = rng:NextNumber(0, math.pi * 2), r = rng:NextNumber(0.2, 1) })
	end
	-- racers (simulated) and their sprites seen from behind
	local names = table.clone(Config.Race.botNames)
	local racers = {}
	local function shipSprite(color: Color3, glow: Color3, z: number): Frame
		local root = Instance.new("Frame")
		root.AnchorPoint = Vector2.new(0.5, 0.5)
		root.Size = UDim2.fromOffset(120, 50)
		root.BackgroundTransparency = 1
		root.ZIndex = z
		root.Parent = view
		local scale = Instance.new("UIScale")
		scale.Parent = root
		local function bit(sz: Vector2, pos: Vector2, c: Color3, round: boolean?)
			local f = Instance.new("Frame")
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.Size = UDim2.fromOffset(sz.X, sz.Y)
			f.Position = UDim2.fromOffset(pos.X, pos.Y)
			f.BackgroundColor3 = c
			f.BorderSizePixel = 0
			f.ZIndex = z
			f.Parent = root
			if round then
				local cr = Instance.new("UICorner")
				cr.CornerRadius = UDim.new(0.5, 0)
				cr.Parent = f
			end
			return f
		end
		bit(Vector2.new(116, 6), Vector2.new(60, 30), color) -- wings
		bit(Vector2.new(30, 20), Vector2.new(60, 26), color) -- hull
		bit(Vector2.new(6, 18), Vector2.new(60, 12), P.charcoal) -- fin
		bit(Vector2.new(14, 6), Vector2.new(60, 20), P.cyan) -- canopy
		bit(Vector2.new(12, 12), Vector2.new(52, 34), glow, true) -- engines
		bit(Vector2.new(12, 12), Vector2.new(68, 34), glow, true)
		return root
	end
	for i = 1, 6 do
		local def = Config.Ships[rng:NextInteger(1, #Config.Ships)]
		local paint = Config.Paints[rng:NextInteger(2, #Config.Paints)]
		local color, glow = paint.color or def.color, P.cyan
		local name = table.remove(names, rng:NextInteger(1, #names)) :: string
		local sprite = shipSprite(color, glow, 5)
		local tag = text(view, {
			Size = UDim2.fromOffset(160, 22),
			TextColor3 = P.white,
			TextStrokeTransparency = 0.2,
			ZIndex = 6,
		})
		tag.AnchorPoint = Vector2.new(0.5, 1)
		tag.Text = name
		racers[i] = {
			name = name,
			color = color,
			sprite = sprite,
			tag = tag,
			z = i * -6,
			speed = rng:NextNumber(48, 58),
			x = rng:NextNumber(-40, 40),
			y = rng:NextNumber(-20, 20),
			phase = rng:NextNumber(0, 6.28),
			downUntil = 0,
		}
	end
	-- the featured racer's own ship, big at the bottom of the screen (chase cam)
	local hero = shipSprite(P.white, P.cyan, 8)
	hero.Position = UDim2.fromOffset(cx, Hh * 0.8)
	hero:FindFirstChildOfClass("UIScale").Scale = 2.2
	-- HUD
	local live = text(gui, {
		Size = UDim2.fromOffset(110, 30),
		Position = UDim2.fromOffset(14, 10),
		Text = "● LIVE",
		Font = Enum.Font.GothamBlack,
		TextColor3 = P.red,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 9,
	})
	local banner = text(gui, {
		Size = UDim2.new(1, -360, 0, 30),
		Position = UDim2.fromOffset(150, 10),
		Font = Enum.Font.GothamBlack,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = P.white,
		ZIndex = 9,
	})
	local lapLabel = text(gui, {
		Size = UDim2.fromOffset(240, 40),
		Position = UDim2.new(0.5, -120, 0, 44),
		Font = Enum.Font.GothamBlack,
		TextColor3 = P.white,
		TextStrokeTransparency = 0.3,
		ZIndex = 9,
	})
	local onboard = text(gui, {
		Size = UDim2.new(1, -28, 0, 28),
		Position = UDim2.new(0, 14, 1, -38),
		Font = Enum.Font.GothamBold,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = P.white,
		TextStrokeTransparency = 0.3,
		ZIndex = 9,
	})
	local top3 = {}
	for i = 1, 3 do
		top3[i] = text(gui, {
			Size = UDim2.fromOffset(200, 26),
			Position = UDim2.new(1, -214, 0, 44 + (i - 1) * 28),
			Font = Enum.Font.GothamBold,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = if i == 1 then P.orange else P.white,
			TextStrokeTransparency = 0.3,
			ZIndex = 9,
		})
	end
	local flash = box2(Vector2.new(W, Hh), P.white, 10)
	flash.Position = UDim2.fromOffset(W / 2, Hh / 2)
	flash.BackgroundTransparency = 1
	local circuit = Config.Circuits[rng:NextInteger(1, #Config.Circuits)]
	local laps = circuit.laps or 1
	local featured = racers[1]
	local nextSwitch = os.clock() + 10
	local last = os.clock()
	local standings = {}
	local crashText, crashUntil = "", 0
	local travelled = 0
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		local dt = math.min(now - last, 0.1)
		if dt < 1 / 30 then
			return -- 30 fps is plenty for a screen
		end
		last = now
		-- simulate the race
		table.clear(standings)
		for _, r in racers do
			if now >= r.downUntil then
				r.z += r.speed * dt
				if rng:NextNumber() < dt * 0.03 then
					r.downUntil = now + 3
					crashText, crashUntil = `{r.name} CRASHED!`, now + 3
					if r == featured then
						flash.BackgroundColor3 = P.red
						flash.BackgroundTransparency = 0.4
					end
				end
			end
			table.insert(standings, r)
		end
		table.sort(standings, function(a, b)
			return a.z > b.z
		end)
		liveStandings, liveCircuit = standings, circuit.name
		if now > nextSwitch or now < featured.downUntil then
			-- cut to another pilot (never one that's down)
			for _ = 1, 6 do
				local pick = standings[rng:NextInteger(1, math.min(4, #standings))]
				if now >= pick.downUntil then
					featured = pick
					break
				end
			end
			nextSwitch = now + rng:NextNumber(8, 12)
		end
		flash.BackgroundTransparency = math.min(1, flash.BackgroundTransparency + dt * 2)
		-- the world rushes past the featured ship
		local speed = 260
		travelled += speed * dt
		curve = math.sin(travelled / 900) * 0.8
		for _, rock in rocks do
			rock.z -= speed * dt
			if rock.z < 8 then
				resetRock(rock)
			end
			local sx, sy, k = project(rock.x, rock.y, rock.z)
			local size = rock.r * 2 * k
			rock.f.Position = UDim2.fromOffset(sx, sy)
			rock.f.Size = UDim2.fromOffset(size, size * 0.85)
			rock.f.Rotation = rock.spin + rock.z * 0.2
			rock.f.ZIndex = if rock.z < 60 then 7 else 3
			rock.f.BackgroundTransparency = math.clamp((rock.z - FAR * 0.7) / (FAR * 0.3), 0, 1)
		end
		for _, br in brackets do
			br.z -= speed * dt
			if br.z < 10 then
				br.z += 600
				br.n += 10
			end
			local arch = br.n % 5 == 0
			local fade = math.clamp((br.z - FAR * 0.75) / (FAR * 0.25), 0, 1)
			local corners = { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }
			for ci, c in corners do
				local sx, sy, k = project(c[1] * TX, c[2] * TY, br.z)
				local long = (if arch then TX else 14) * k
				local tall = (if arch then TY else 14) * k
				local thick = math.max(2, (if arch then 2.2 else 1.2) * k)
				local hBar, vBar = br.pieces[ci * 2 - 1], br.pieces[ci * 2]
				hBar.Size = UDim2.fromOffset(long, thick)
				hBar.Position = UDim2.fromOffset(sx - c[1] * long / 2, sy)
				vBar.Size = UDim2.fromOffset(thick, tall)
				vBar.Position = UDim2.fromOffset(sx, sy + c[2] * tall / 2)
				hBar.BackgroundTransparency, vBar.BackgroundTransparency = fade, fade
			end
		end
		for _, st in streaks do
			st.r += dt * 1.6
			if st.r > 1.2 then
				st.a, st.r = rng:NextNumber(0, math.pi * 2), 0.25
			end
			local d = Vector2.new(math.cos(st.a), math.sin(st.a))
			st.f.Position = UDim2.fromOffset(cx + d.X * st.r * W * 0.55, cy + d.Y * st.r * Hh * 0.7)
			st.f.Size = UDim2.fromOffset(30 + st.r * 90, 2)
			st.f.Rotation = math.deg(st.a)
			st.f.BackgroundTransparency = 0.3 + st.r * 0.5
		end
		-- rivals ahead of the featured pilot, hidden when behind (or too far)
		for _, r in racers do
			local ahead = (r.z - featured.z) * 9
			local visible = r ~= featured and ahead > 70 and ahead < FAR * 0.85
			r.sprite.Visible, r.tag.Visible = visible, visible
			if visible then
				local wx = r.x + math.sin(now * 0.9 + r.phase) * 20
				local sx, sy, k = project(wx, r.y, ahead)
				r.sprite.Position = UDim2.fromOffset(sx, sy)
				r.sprite:FindFirstChildOfClass("UIScale").Scale = math.clamp(k * 0.25, 0.08, 0.9)
				r.sprite.Rotation = math.sin(now * 0.9 + r.phase) * 12
				r.tag.Position = UDim2.fromOffset(sx, sy - 14 * math.clamp(k * 0.25, 0.3, 1.6))
				r.tag.Text = if now < r.downUntil then `{r.name}  CRASH` else r.name
			end
		end
		-- the hero ship banks with the turns and its own weaving
		hero.Rotation = -curve * 14 + math.sin(now * 1.3) * 5
		hero.Position = UDim2.fromOffset(cx + math.sin(now * 0.7) * 40 - curve * 30, Hh * 0.8)
		-- HUD
		local place = table.find(standings, featured) or 1
		local lapLen = circuit.length * 0.2 / laps
		local lap = math.clamp(math.floor(math.max(0, standings[1].z) / lapLen) + 1, 1, laps)
		lapLabel.Text = if lap == laps then "FINAL LAP" else `LAP {lap}/{laps}`
		onboard.Text = `ON BOARD  ·  {featured.name}  ·  P{place}`
		for i = 1, 3 do
			local r = standings[i]
			top3[i].Text = if r then `{i}  {r.name}` else ""
		end
		if now < crashUntil then
			banner.Text = crashText
			banner.TextColor3 = P.red
		else
			banner.Text = string.upper(circuit.name)
			banner.TextColor3 = P.white
		end
		live.TextTransparency = if math.floor(now * 2) % 2 == 0 then 0 else 0.5
		-- a new race once the leader is far enough
		if standings[1].z > circuit.length * 0.2 then
			circuit = Config.Circuits[rng:NextInteger(1, #Config.Circuits)]
			laps = circuit.laps or 1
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
		CFrame.new(H.size.X / 2 - 1, 26, 68) * CFrame.Angles(0, math.pi / 2, 0),
		Enum.NormalId.Front,
		Vector2.new(600, 320)
	)
	text(board, {
		Size = UDim2.new(1, -20, 0, 50),
		Position = UDim2.fromOffset(10, 6),
		Text = "LIVE STANDINGS",
		Font = Enum.Font.GothamBlack,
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
					rows[i].Text = `{i}.  {r.name}{if os.clock() < r.downUntil then " (crashed)" else ""}`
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
		CFrame.new(-H.size.X / 2 + 1, 26, 68) * CFrame.Angles(0, -math.pi / 2, 0),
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
		Font = Enum.Font.GothamBlack,
		TextColor3 = Color3.fromRGB(150, 240, 255),
	})
	local headline = text(bg, {
		Size = UDim2.new(1, -30, 0, 110),
		Position = UDim2.fromOffset(15, 70),
		Font = Enum.Font.GothamBlack,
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
		ticker.Text = table.concat(bits, " ·   ")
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
		for row, z in { d / 2 - 4.6, d / 2 - 1.9 } do -- (behind the railing at d/2 - 8: cheering fans bob)
			if rng:NextNumber() < 0.75 then
				local base = CFrame.new(x + rng:NextNumber(-0.5, 0.5), 22 + (row - 1) * 0.6, z)
					* CFrame.Angles(0, math.pi / 2, 0) -- facing the bay (-Z)
				table.insert(fans, FlightController.buildFan(folder, base, rng))
			end
		end
	end
	-- a balcony of fans in front of the big screen (watching it, backs to the hall): it frames
	-- the screen and hides its lower edge
	local P = Config.Palette
	local bz = H.glassZ + 7
	part(folder, Vector3.new(56, 1, 9), CFrame.new(0, 26.5, bz), P.charcoal, Enum.Material.Metal)
	part(folder, Vector3.new(56, 0.4, 0.4), CFrame.new(0, 28.4, bz + 4.3), P.white, Enum.Material.Metal)
	part(folder, Vector3.new(56, 0.3, 0.3), CFrame.new(0, 26.9, bz + 4.6), P.cyan, Enum.Material.Neon)
	for _, x in { -24, 24 } do
		part(folder, Vector3.new(0.6, 26, 0.6), CFrame.new(x, 13, bz + 3.6), P.charcoal, Enum.Material.Metal)
	end
	for x = -25, 25, 3.4 do
		for row, z in { bz - 2.4, bz + 0.6, bz + 3 } do
			if rng:NextNumber() < 0.85 then
				local base = CFrame.new(x + rng:NextNumber(-0.4, 0.4), 28.5 + (row - 1) * 0.5, z)
					* CFrame.Angles(0, math.pi / 2, 0) -- facing the screen (-Z)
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
	-- camera drones with blinking lamps, and ad drones carrying a holographic ad under them, all
	-- cruising slow loops high over the hub (above the rooms' roofs)
	local P = Config.Palette
	local list = {}
	for i = 1, 7 do
		local carriesAd = i <= 4
		local body = part(folder, Vector3.new(3, 0.9, 3), CFrame.new(), P.charcoal, Enum.Material.Metal)
		local rotors = {}
		for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			local rotor = part(folder, Vector3.new(0.15, 2, 2), CFrame.new(), P.white, Enum.Material.SmoothPlastic)
			rotor.Shape = Enum.PartType.Cylinder
			rotor.Transparency = 0.4
			table.insert(rotors, { p = rotor, off = CFrame.new(c[1] * 1.9, 0.5, c[2] * 1.9) })
		end
		local lamp = part(
			folder,
			Vector3.new(0.6, 0.6, 0.6),
			CFrame.new(),
			if i % 2 == 0 then P.red else P.cyan,
			Enum.Material.Neon
		)
		lamp.Shape = Enum.PartType.Ball
		local ad, cables = nil, {}
		if carriesAd then
			ad = Ads.panel(folder, CFrame.new(), Vector2.new(16, 6.5), Ads.Brands[(i - 1) % #Ads.Brands + 1])
			for _, sx in { -1, 1 } do
				table.insert(cables, { p = part(folder, Vector3.new(0.1, 3, 0.1), CFrame.new(), P.charcoal), sx = sx })
			end
		end
		list[i] = {
			body = body,
			rotors = rotors,
			lamp = lamp,
			ad = ad,
			cables = cables,
			phase = i * 0.9,
			speed = 0.05 + (i % 3) * 0.015,
			rx = 120 - (i % 3) * 22,
			rz = 64 - (i % 2) * 12,
			height = 45 + (i % 3) * 3,
		}
	end
	local centerZ = (H.glassZ + H.size.Z / 2) / 2
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for _, d in list do
			local a = now * d.speed + d.phase
			local pos = Vector3.new(
				math.cos(a) * d.rx,
				d.height + math.sin(now * 1.5 + d.phase) * 0.8,
				centerZ + math.sin(a) * d.rz
			)
			local ahead = Vector3.new(-math.sin(a) * d.rx, 0, math.cos(a) * d.rz)
			local cf = CFrame.lookAt(pos, pos + ahead) * CFrame.Angles(math.rad(-6), 0, 0)
			d.body.CFrame = cf
			for _, r in d.rotors do
				r.p.CFrame = cf * r.off * CFrame.Angles(0, now * 30, 0) * CFrame.Angles(0, 0, math.rad(90))
			end
			d.lamp.CFrame = cf * CFrame.new(0, -0.7, -1.2)
			d.lamp.Transparency = if math.floor(now * 2 + d.phase) % 2 == 0 then 0 else 0.7
			if d.ad then
				-- the ad hangs under the drone, turned sideways so the hall can read it
				d.ad.CFrame = cf * CFrame.new(0, -6.5, 0) * CFrame.Angles(0, math.rad(90), 0)
				for _, c in d.cables do
					c.p.CFrame = cf * CFrame.new(0, -1.8, c.sx * 6)
				end
			end
		end
	end)
end

------------------------------------------------------------------ staff bots
-- Crew members (Crew.luau) walking around the plaza between random spots (they avoid the RACE
-- gate and the two centrepieces), pausing now and then, chatting and greeting the player.
local function staffBots(folder: Folder)
	local rng = Random.new(42)
	local P = Config.Palette
	local z0, z1 = H.glassZ + 8, H.zoneZ - 6 -- the race zone (plus the main lane, below)
	local fzc = (H.glassZ + 2 + H.zoneZ) / 2
	local blockers = {
		{ Vector3.new(0, 0, H.menuSquare.Z), 16 },
		{ Vector3.new(-54, 0, fzc), 24 },
		{ Vector3.new(54, 0, fzc), 24 },
	}
	local function free(pos: Vector3): boolean
		-- the lounge and the shop are rooms: plaza staff stay on the lane between them
		if pos.Z > H.zoneZ - 4 and pos.Z < H.roomFrontZ + 4 and math.abs(pos.X) > H.laneHalf - 4 then
			return false
		end
		for _, blocker in blockers do
			if (Vector3.new(pos.X, 0, pos.Z) - blocker[1]).Magnitude < blocker[2] then
				return false
			end
		end
		return true
	end
	local function randomSpot(): Vector3
		for _ = 1, 30 do
			local roll = rng:NextNumber()
			local pos = if roll < 0.2
				then Vector3.new(rng:NextNumber(-H.laneHalf + 6, H.laneHalf - 6), 0, rng:NextNumber(z1, H.roomFrontZ))
				elseif roll < 0.4 then Vector3.new(
					rng:NextNumber(-H.size.X / 2 + 16, H.size.X / 2 - 16),
					0,
					rng:NextNumber(H.roomFrontZ + 6, H.size.Z / 2 - 12)
				)
				else Vector3.new(rng:NextNumber(-H.size.X / 2 + 16, H.size.X / 2 - 16), 0, rng:NextNumber(z0, z1))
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
	local ax = H.shopAisleX
	local z0, z1 = H.zoneZ, H.roomFrontZ
	local counter = H.shopCounter
	local facing = H.shopCounterFacing
	-- the clerk stands behind the counter and watches whoever comes close
	Crew.spawn(folder, {
		pos = counter - facing * 4,
		heading = math.atan2(-facing.X, -facing.Z),
		vest = P.orange,
		cap = P.orange,
		chatty = false,
		watch = 30,
		lines = {
			"Welcome to the Ship Shop! Take a look around.",
			"Every ship here is race-ready. Check the stands.",
			"Looking for speed? Bay 8 is something special.",
			"Credits short? Win a few races and come back!",
		},
	})
	-- mechanics at the ships (ships face the aisle, along X)
	Crew.spawn(
		folder,
		{ pos = slots[2] + Vector3.new(0, 0, -9), heading = math.pi, pose = "weld", vest = P.orange, cap = P.charcoal }
	)
	Crew.spawn(folder, { pos = slots[6] + Vector3.new(2, 0, 9), heading = 0, pose = "inspect", tablet = true })
	Crew.spawn(folder, { pos = slots[3] + Vector3.new(0, 0, -11), heading = math.pi, tablet = true })
	-- a mechanic walking up and down the aisle
	local walker = Crew.spawn(folder, { pos = Vector3.new(ax + 4, 0, z1 - 10), vest = P.cyan })
	local ends = { Vector3.new(ax + 4, 0, z0 + 14), Vector3.new(ax + 4, 0, z1 - 8) }
	local goal, pause = 1, 0
	-- service droid: barrel body, dome head with a cyan eye, rolls along the aisle
	local droid = Instance.new("Model")
	droid.Name = "Droid"
	local function dpart(size: Vector3, color: Color3, shape: Enum.PartType?, material: Enum.Material?)
		local p = part(droid, size, CFrame.new(), color, material)
		if shape then
			p.Shape = shape
		end
		return p
	end
	local body = dpart(Vector3.new(2.4, 1.9, 1.9), P.white, Enum.PartType.Cylinder)
	local band = dpart(Vector3.new(0.4, 2, 2), P.cyan, Enum.PartType.Cylinder, Enum.Material.Neon)
	local head = dpart(Vector3.new(1.8, 1.8, 1.8), P.white:Lerp(P.indigo, 0.2), Enum.PartType.Ball)
	local eye = dpart(Vector3.new(0.4, 0.4, 0.25), P.cyan, nil, Enum.Material.Neon)
	droid.Parent = folder
	local droidZ, droidDir = z0 + 30, 1
	RunService.Heartbeat:Connect(function(dt)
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
		droidZ += droidDir * 3.5 * dt
		if droidZ > z1 - 10 or droidZ < z0 + 16 then
			droidDir = -droidDir
		end
		local t = os.clock()
		local root = CFrame.new(ax - 5, 0, droidZ) * CFrame.Angles(0, if droidDir > 0 then math.pi else 0, 0)
		body.CFrame = root * CFrame.new(0, 1.2, 0) * CFrame.Angles(0, 0, math.rad(90))
		band.CFrame = root * CFrame.new(0, 1.6, 0) * CFrame.Angles(0, 0, math.rad(90))
		head.CFrame = root * CFrame.new(0, 2.4, 0) * CFrame.Angles(0, math.sin(t * 1.3) * 0.8, 0)
		eye.CFrame = head.CFrame * CFrame.new(0, 0.25, -0.85)
	end)

	-- Pilot Lounge (positions from Config.Hangar.lounge, matching LobbyService's build)
	local L = H.lounge
	local lx0 = -H.size.X / 2 + 2
	local pilotLines = {
		{ "Grab a seat, pilot. Races are better with snacks.", "Ever tried the corkscrew on Nebula? Wild." },
		{ "I crashed on lap two. Again.", "Tip: hold the boost on the straights." },
		{ "The figure-8 crossing still scares me.", "Stay low on Comet, the high pass is crowded." },
	}
	local suits = { P.indigo, P.charcoal, P.indigo:Lerp(P.white, 0.3) }
	local vests = { P.red, P.white, P.cyan, P.orange }
	local n = 0
	local function pilot(pos: Vector3, heading: number, pose: string, extra)
		n += 1
		local opts = extra or {}
		opts.pos, opts.heading, opts.pose = pos, heading, pose
		opts.suit = opts.suit or suits[n % #suits + 1]
		opts.vest = opts.vest or vests[n % #vests + 1]
		opts.cap = opts.cap or vests[(n + 1) % #vests + 1]
		opts.lines = opts.lines or pilotLines[n % #pilotLines + 1]
		return Crew.spawn(folder, opts)
	end
	-- couches: seat top 1.1; hips 0.5 behind each couch's centre line
	for _, center in { L.seatA, L.seatB } do
		pilot(center + Vector3.new(-2.5, 1.1, 7.5), 0, "sit")
		pilot(center + Vector3.new(-9, 1.1, 0.5), -math.pi / 2, "sit")
		pilot(center + Vector3.new(9, 1.1, 2), math.pi / 2, "sit")
	end
	-- bar: two on stools facing the bar (-Z), the bartender behind it watching the room
	for _, k in { 1, 3 } do
		local sx = L.barX0 + 4 + k * ((L.barX1 - L.barX0 - 8) / 5)
		pilot(Vector3.new(sx, 2.8, L.barZ + 4.5), 0, "sit")
	end
	pilot(Vector3.new((L.barX0 + L.barX1) / 2, 0, L.barZ - 3.5), math.pi, "stand", {
		suit = P.white,
		vest = P.cyan,
		cap = P.white,
		watch = 30,
		chatty = false,
		lines = { "What'll it be? Plasma soda's on the house.", "Big race tonight. Good luck out there!" },
	})
	-- pool players, two pilots chatting at the snack table, an arcade player, a TV watcher
	pilot(L.pool + Vector3.new(-8.5, 0, 0), -math.pi / 2, "stand")
	pilot(L.pool + Vector3.new(8.5, 0, 1.5), math.pi / 2, "stand")
	pilot(L.snack + Vector3.new(-3, 0, 0), -math.pi / 2, "stand")
	pilot(L.snack + Vector3.new(3, 0, 0.5), math.pi / 2, "stand")
	pilot(Vector3.new(lx0 + 21, 0, L.arcadeZ - 4.2), math.pi, "play", { chatty = false })
	pilot(Vector3.new(lx0 + 18, 0, L.tvZ + 12), math.pi / 2, "stand")
	-- the TV wall shows the live race standings (from the big screen's simulation)
	local tvPart = Instance.new("Part")
	tvPart.Anchored, tvPart.CanCollide, tvPart.CanQuery = true, false, false
	tvPart.Size = Vector3.new(23, 12.4, 0.2)
	tvPart.CFrame = CFrame.new(lx0 + 1.45, 9.5, L.tvZ) * CFrame.Angles(0, -math.pi / 2, 0) -- front faces +X (the room)
	tvPart.Transparency = 1
	tvPart.Parent = folder
	local tv = Instance.new("SurfaceGui")
	tv.Face = Enum.NormalId.Front
	tv.CanvasSize = Vector2.new(620, 340)
	tv.LightInfluence = 0
	tv.Parent = tvPart
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = P.indigo
	bg.Parent = tv
	local tvHead = text(bg, {
		Size = UDim2.new(1, -24, 0, 50),
		Position = UDim2.fromOffset(12, 8),
		Font = Enum.Font.GothamBlack,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = P.white,
	})
	local tvRows = {}
	for i = 1, 6 do
		tvRows[i] = text(bg, {
			Size = UDim2.new(1, -40, 0, 38),
			Position = UDim2.fromOffset(20, 66 + (i - 1) * 44),
			Font = Enum.Font.GothamBold,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = if i == 1 then P.orange else P.white,
		})
	end
	task.spawn(function()
		while tvPart.Parent do
			tvHead.Text = `GALAXIA SPORTS  ·  {string.upper(liveCircuit)}  ● LIVE`
			for i = 1, 6 do
				local r = liveStandings[i]
				tvRows[i].Text = if r then `{i}.  {r.name}{if os.clock() < r.downUntil then " CRASHED" else ""}` else ""
			end
			task.wait(0.5)
		end
	end)
end

------------------------------------------------------------------ guide arrows
-- Leads new players to the glowing menu square: chevrons along the main lane light up in a wave
-- rolling toward the square, and a ground arrow in front of you points at it (pulsing) while you
-- are in the hub and more than a few steps away.
local function chevron(parent: Instance, size: number, color: Color3): { BasePart }
	local bars = {}
	for _, side in { -1, 1 } do
		local bar = part(parent, Vector3.new(size * 0.28, 0.12, size), CFrame.new(), color, Enum.Material.Neon)
		bar:SetAttribute("Side", side)
		table.insert(bars, bar)
	end
	return bars
end

local function placeChevron(bars: { BasePart }, cf: CFrame, size: number)
	-- a "V" pointing along cf's look direction
	for _, bar in bars do
		local side = bar:GetAttribute("Side") :: number
		bar.CFrame = cf * CFrame.new(side * size * 0.3, 0, size * 0.28) * CFrame.Angles(0, side * math.rad(40), 0) -- tip forward
	end
end

local function guideArrows(folder: Folder)
	local P = Config.Palette
	local square = H.menuSquare
	local laneChevrons = {}
	local fromZ, toZ = H.spawn.Z - 8, square.Z + 9
	local count = math.floor((fromZ - toZ) / 6)
	for k = 0, count do
		local z = fromZ - k * 6
		local bars = chevron(folder, 3, P.red)
		placeChevron(bars, CFrame.lookAt(Vector3.new(square.X, 0.1, z), Vector3.new(square.X, 0.1, z - 1)), 3)
		table.insert(laneChevrons, { bars = bars, k = k })
	end
	-- the arrow that follows you: three chevrons in a row, lit one after the other
	local follow = {}
	for k = 1, 3 do
		follow[k] = chevron(folder, 3.4, P.cyan)
	end
	local player = game:GetService("Players").LocalPlayer
	RunService.Heartbeat:Connect(function()
		local t = os.clock()
		-- lane wave: each chevron brightens as the wave passes, toward the square
		for _, c in laneChevrons do
			local wave = (math.sin(t * 5 - c.k * 0.7) + 1) / 2
			for _, bar in c.bars do
				bar.Transparency = 0.65 - wave * 0.6
			end
		end
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local inHub = root ~= nil
			and not workspace:FindFirstChild("Run")
			and not root.Anchored
			and root.Position.Z > H.glassZ
			and root.Position.Y < 20
		local toSquare = if root then (square - root.Position) * Vector3.new(1, 0, 1) else Vector3.zero
		local inRoom = root ~= nil
			and root.Position.Z > H.zoneZ
			and root.Position.Z < H.roomFrontZ
			and math.abs(root.Position.X) > H.laneHalf
		local show = inHub and not inRoom and toSquare.Magnitude > 14
		for k, bars in follow do
			if not show or not root then
				for _, bar in bars do
					bar.Transparency = 1
				end
				continue
			end
			local dir = toSquare.Unit
			local base = Vector3.new(root.Position.X, root.Position.Y - 2.9, root.Position.Z) + dir * (4 + k * 2.4)
			placeChevron(bars, CFrame.lookAt(base, base + dir), 3.4)
			local lit = (math.floor(t * 6) % 4) == k
			for _, bar in bars do
				bar.Transparency = if lit then 0.05 else 0.55
			end
		end
	end)
end

------------------------------------------------------------------ lobby animations
-- The server places the holograms (the ring over the menu square, the planet's orbits and moons,
-- the floating crystal) and tags them; they turn here, every rendered frame, so they're smooth
-- (moving them on the server replicated at a low, uneven rate).
local function lobbyAnimations()
	local holo, spins = {}, {}
	local function track(d: Instance)
		if d:GetAttribute("HoloRing") then
			table.insert(holo, d)
		elseif d:GetAttribute("Spin") then
			table.insert(spins, d)
		end
	end
	local lobby = workspace:WaitForChild("Lobby")
	for _, d in lobby:GetDescendants() do
		track(d)
	end
	lobby.DescendantAdded:Connect(track)
	RunService.RenderStepped:Connect(function()
		local t = os.clock()
		for _, piece in holo do
			if piece.Parent then
				local i, n = piece:GetAttribute("HoloRing") :: number, piece:GetAttribute("HoloCount") :: number
				local center = piece:GetAttribute("HoloCenter") :: Vector3
				local a = i / n * math.pi * 2 + t * 0.8
				piece.CFrame = CFrame.new(
					center + Vector3.new(math.cos(a) * 6, 7 + math.sin(t * 2) * 0.4, math.sin(a) * 6)
				) * CFrame.Angles(0, -a, 0)
			end
		end
		for _, obj in spins do
			if obj.Parent then
				local kind = obj:GetAttribute("Spin")
				local center = obj:GetAttribute("SpinCenter") :: Vector3
				local tilt, speed = obj:GetAttribute("SpinTilt") :: number, obj:GetAttribute("SpinSpeed") :: number
				if kind == "moon" then
					local a = t * speed
					local r = obj:GetAttribute("SpinRadius") :: number
					(obj :: BasePart).Position = center
						+ CFrame.Angles(tilt, 0, 0):VectorToWorldSpace(Vector3.new(math.cos(a), 0, math.sin(a)) * r)
				elseif kind == "bob" then
					(obj :: BasePart).CFrame = CFrame.new(center + Vector3.new(0, math.sin(t * 1.5) * 1.2, 0))
						* CFrame.Angles(0, t * speed, tilt)
						* CFrame.Angles(tilt, 0, 0)
				elseif obj:IsA("Model") then
					obj:PivotTo(CFrame.new(center) * CFrame.Angles(tilt, t * speed, 0))
				end
			end
		end
	end)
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
	guideArrows(folder)
	task.spawn(lobbyAnimations)
	Crew.start()
	-- crew greet you about your last race
	FlightController.RaceOver.Event:Connect(function(data)
		Crew.lastRace = { place = data and data.place, finished = data and data.finished }
	end)
end

return HangarLifeController
