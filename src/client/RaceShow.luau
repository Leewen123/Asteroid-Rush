-- End-of-race show (client): the podium for the top 3 with confetti, fireworks and flags, the
-- "Galaxia News" holographic front page summing up the race, and a soft fade between scenes.
-- FlightController runs the podium in the race world; UiController shows the news and fades
-- back to the lobby.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local RaceShow = {}

local GOLD = Color3.fromRGB(255, 205, 60)
local SILVER = Color3.fromRGB(200, 205, 220)
local BRONZE = Color3.fromRGB(205, 130, 70)
local CONFETTI = {
	Color3.fromRGB(255, 80, 80),
	Color3.fromRGB(80, 170, 255),
	Color3.fromRGB(255, 220, 60),
	Color3.fromRGB(90, 220, 130),
	Color3.fromRGB(220, 110, 255),
}

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Size, p.CFrame, p.Color = size, cf, color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function surfaceText(p: BasePart, face: Enum.NormalId, text: string, color: Color3, font: Enum.Font?)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.CanvasSize = Vector2.new(200, 200)
	gui.LightInfluence = 0
	gui.Parent = p
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = font or Enum.Font.LuckiestGuy
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = text
	label.Parent = gui
end

-- buildShip only creates the parts (each with an "Offset" attribute); they must be laid out
-- before scaling or moving the model, or they all pile up on one point
local function assemble(model: Model, cf: CFrame?)
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") and p:GetAttribute("Offset") then
			p.CFrame = (cf or CFrame.new()) * (p:GetAttribute("Offset") :: CFrame)
		end
	end
end

-- point a ViewportFrame camera so the given model fills the frame (from a direction)
local function frame(view: ViewportFrame, target: Model, direction: Vector3, fill: number?)
	local cf, size = target:GetBoundingBox()
	local cam = view.CurrentCamera :: Camera
	local radius = size.Magnitude / 2
	local distance = radius / math.tan(math.rad(cam.FieldOfView / 2)) * (fill or 1.05)
	cam.CFrame = CFrame.lookAt(cf.Position + direction.Unit * distance, cf.Position)
end

local function nameTag(p: BasePart, text: string, color: Color3)
	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.fromScale(26, 5.5)
	tag.StudsOffset = Vector3.new(0, 11, 0)
	tag.Parent = p
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.1
	label.Text = text
	label.Parent = tag
end

-- Podium at `center` (world, floor of the podium) facing +Z. top = up to 3 racers
-- { name, ship, paint, decor }; buildShip(def, parent) builds a ship model (nose toward -Z).
-- Plays a camera orbit for `seconds` (Space skips) and returns the podium model (kept for the news
-- snapshot; the caller destroys it with the race world).
function RaceShow.podium(
	parent: Instance,
	center: Vector3,
	top: { any },
	buildShip: (any, Instance) -> Model,
	shipDef: (any) -> any,
	seconds: number
): Model
	local model = Instance.new("Model")
	model.Name = "Podium"
	model.Parent = parent
	local steps = { -- place, x offset, height, colour
		{ 1, 0, 12, GOLD },
		{ 2, -28, 8, SILVER },
		{ 3, 28, 5, BRONZE },
	}
	local base = CFrame.new(center)
	part(
		model,
		Vector3.new(90, 1, 34),
		base * CFrame.new(0, -0.5, 0),
		Color3.fromRGB(35, 38, 52),
		Enum.Material.DiamondPlate
	)
	local ships = {}
	for _, s in steps do
		local place, dx, h, color = s[1], s[2], s[3], s[4]
		local block = part(
			model,
			Vector3.new(26, h, 26),
			base * CFrame.new(dx, h / 2, 0),
			Color3.fromRGB(28, 30, 42),
			Enum.Material.Metal
		)
		part(model, Vector3.new(26.4, 0.6, 26.4), base * CFrame.new(dx, h + 0.3, 0), color, Enum.Material.Neon)
		surfaceText(block, Enum.NormalId.Back, tostring(place), color)
		local r = top[place]
		if r then
			local ship = buildShip(shipDef(r), model)
			assemble(ship)
			-- as big as the step allows (the podium is about the ships): its widest side fits 24 studs
			local _, raw = ship:GetBoundingBox()
			ship:ScaleTo(math.min(5.5, 24 / math.max(raw.X, raw.Z)))
			for _, d in ship:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
				end
			end
			local cf, size = ship:GetBoundingBox()
			local lift = ship:GetPivot().Position.Y - (cf.Position.Y - size.Y / 2)
			local pos = (base * CFrame.new(dx, h + 0.6 + lift, 0)).Position
			-- three-quarter view: each ship turned toward the middle, the winner slightly to one side
			local yaw = math.pi + ({ -0.6, 0.7, -0.7 })[place]
			ship:PivotTo(CFrame.new(pos) * CFrame.Angles(0, yaw, 0))
			nameTag(ship.PrimaryPart :: BasePart, (string.gsub(r.name, "🤖 ", "")), color)
			table.insert(ships, { model = ship, pos = pos, yaw = yaw, spin = (place - 2) * 0.4 })
		end
	end
	-- checkered flags on both sides
	for _, side in { -1, 1 } do
		local pole =
			part(model, Vector3.new(0.8, 32, 0.8), base * CFrame.new(side * 46, 16, -6), SILVER, Enum.Material.Metal)
		pole.Name = "FlagPole"
		for i = 0, 5 do
			for j = 0, 3 do
				part(
					model,
					Vector3.new(2.4, 2.4, 0.2),
					base * CFrame.new(side * 46 - side * (2.4 + i * 2.4), 30 - j * 2.4, -6),
					if (i + j) % 2 == 0 then Color3.new(1, 1, 1) else Color3.fromRGB(20, 20, 20),
					Enum.Material.Fabric
				)
			end
		end
	end
	-- confetti raining over the podium, and fireworks bursts
	local emitterPart =
		part(model, Vector3.new(90, 1, 30), base * CFrame.new(0, 55, 0), Color3.new(), Enum.Material.SmoothPlastic)
	emitterPart.Transparency = 1
	for _, color in CONFETTI do
		local confetti = Instance.new("ParticleEmitter")
		confetti.Color = ColorSequence.new(color)
		confetti.Size = NumberSequence.new(0.5)
		confetti.Lifetime = NumberRange.new(4, 6)
		confetti.Rate = 30
		confetti.Speed = NumberRange.new(2, 6)
		confetti.Acceleration = Vector3.new(0, -6, 0)
		confetti.RotSpeed = NumberRange.new(-200, 200)
		confetti.Rotation = NumberRange.new(0, 360)
		confetti.SpreadAngle = Vector2.new(30, 30)
		confetti.EmissionDirection = Enum.NormalId.Bottom
		confetti.Parent = emitterPart
	end
	local fireworks = {}
	for i = 1, 4 do
		local spot = part(
			model,
			Vector3.one,
			base * CFrame.new(-60 + i * 24, 45 + (i % 2) * 10, -14),
			Color3.new(),
			Enum.Material.SmoothPlastic
		)
		spot.Transparency = 1
		local burst = Instance.new("ParticleEmitter")
		burst.Color = ColorSequence.new(CONFETTI[i])
		burst.LightEmission = 1
		burst.Size = NumberSequence.new(1, 0)
		burst.Lifetime = NumberRange.new(0.8, 1.4)
		burst.Speed = NumberRange.new(18, 30)
		burst.SpreadAngle = Vector2.new(180, 180)
		burst.Drag = 3
		burst.Acceleration = Vector3.new(0, -8, 0)
		burst.Rate = 0
		burst.Parent = spot
		table.insert(fireworks, burst)
	end
	-- camera orbit (Space skips)
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 50 -- (the race may have left a wide boost FOV: ships looked tiny)
	local skip = false
	local conn = UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Space or input.UserInputType == Enum.UserInputType.Touch then
			skip = true
		end
	end)
	local t0 = os.clock()
	local nextBurst = 0
	while not skip and os.clock() - t0 < seconds do
		local t = os.clock() - t0
		local a = math.rad(-35) + t * 0.18
		local eye = center + Vector3.new(math.sin(a) * 72, 24 + math.sin(t * 0.5) * 4, math.cos(a) * 72)
		camera.CFrame = CFrame.lookAt(eye, center + Vector3.new(0, 14, 0))
		for _, s in ships do
			s.model:PivotTo(CFrame.new(s.pos) * CFrame.Angles(0, s.yaw + math.sin(t * 0.6 + s.spin) * 0.25, 0))
		end
		if t > nextBurst then
			nextBurst = t + 0.5
			fireworks[math.random(1, #fireworks)]:Emit(60)
		end
		RunService.RenderStepped:Wait()
	end
	conn:Disconnect()
	return model
end

-- A ViewportFrame "photo": the given parts/models cloned into it, the camera looking at `focus`
local function snapshot(
	parent: Instance,
	size: UDim2,
	position: UDim2,
	build: (Instance) -> (),
	eye: Vector3,
	focus: Vector3
)
	local view = Instance.new("ViewportFrame")
	view.Size = size
	view.Position = position
	view.BackgroundColor3 = Color3.fromRGB(8, 14, 30)
	view.Ambient = Color3.fromRGB(170, 180, 200)
	view.LightColor = Color3.new(1, 1, 1)
	view.LightDirection = Vector3.new(-1, -1, -0.5)
	view.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = view
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(120, 230, 255)
	stroke.Thickness = 2
	stroke.Parent = view
	local cam = Instance.new("Camera")
	cam.FieldOfView = 40
	cam.CFrame = CFrame.lookAt(eye, focus)
	cam.Parent = view
	view.CurrentCamera = cam
	build(view)
	return view
end

local function label(parent: Instance, props)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextColor3 = Color3.fromRGB(210, 245, 255)
	l.TextWrapped = true
	l.TextXAlignment = Enum.TextXAlignment.Left
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

-- Headlines from the race result. data = the server's "Over" payload; log = { crashes = {[name]=n} }
function RaceShow.headlines(
	data,
	log
): { main: string, sub: string, crash: string, crashName: string?, secondName: string? }
	local s = data.standings
	local first, second = s[1], s[2]
	local clean = function(name: string): string
		return (string.gsub(name or "?", "🤖 ", ""))
	end
	local main
	if data.teams and data.teams[1] then
		main = `TEAM {string.upper(data.teams[1].name)} WINS THE {string.upper(data.circuit)}!`
	elseif first and first.state == "done" then
		main = `{clean(first.name)} WINS THE {string.upper(data.circuit)}!`
	else
		main = `NOBODY FINISHES THE {string.upper(data.circuit)}!`
	end
	local sub
	if first and second and first.time and second.time and second.time - first.time < 0.6 then
		sub = `Photo finish! {clean(second.name)} misses the win by {string.format("%.1f", second.time - first.time)} s`
	elseif second and second.state == "done" then
		sub = `{clean(second.name)} takes 2nd place in the {data.circuit}!`
	else
		sub = `Only one pilot crossed the line in the {data.circuit}`
	end
	local worst, count = nil, 0
	for name, n in log.crashes do
		if n > count then
			worst, count = name, n
		end
	end
	local crash = if worst
		then (if count == 1 then `{clean(worst)} crashed!` else `{clean(worst)} crashed {count} times!`)
		else `Clean race: not a single crash on the {data.circuit}!`
	return { main = main, sub = sub, crash = crash, crashName = worst, secondName = second and second.name }
end

-- The holographic front page. Yields until the player presses CONTINUE.
-- podium: the podium model (cloned into the main photo); racerDef(name) -> ship def or nil
function RaceShow.news(data, log, podium: Model?, buildShip: (any, Instance) -> Model, racerDef: (string?) -> any?)
	local h = RaceShow.headlines(data, log)
	local gui = Instance.new("ScreenGui")
	gui.Name = "GalaxiaNews"
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 20
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local page = Instance.new("Frame")
	page.AnchorPoint = Vector2.new(0.5, 0.5)
	page.Position = UDim2.fromScale(0.5, 0.5)
	page.Size = UDim2.fromOffset(1000, 640)
	page.BackgroundColor3 = Color3.fromRGB(10, 40, 70)
	page.BackgroundTransparency = 0.2
	page.Parent = gui
	local uiScale = Instance.new("UIScale")
	uiScale.Scale = math.clamp(
		math.min(workspace.CurrentCamera.ViewportSize.X / 1100, workspace.CurrentCamera.ViewportSize.Y / 720),
		0.5,
		1.4
	)
	uiScale.Parent = page
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = page
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(100, 230, 255)
	stroke.Thickness = 3
	stroke.Parent = page
	-- hologram scanlines
	for y = 0, 640, 8 do
		local line = Instance.new("Frame")
		line.Size = UDim2.new(1, 0, 0, 1)
		line.Position = UDim2.fromOffset(0, y)
		line.BackgroundColor3 = Color3.fromRGB(150, 240, 255)
		line.BackgroundTransparency = 0.9
		line.BorderSizePixel = 0
		line.ZIndex = 5
		line.Parent = page
	end
	-- masthead
	label(page, {
		Size = UDim2.new(1, -40, 0, 70),
		Position = UDim2.fromOffset(20, 10),
		Text = "GALAXIA NEWS",
		Font = Enum.Font.LuckiestGuy,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Color3.fromRGB(150, 240, 255),
	})
	label(page, {
		Size = UDim2.new(1, -40, 0, 22),
		Position = UDim2.fromOffset(20, 80),
		Text = `RACE EDITION  ·  {string.upper(data.circuit)}  ·  ISSUE #{math.random(1000, 9999)}`,
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Color3.fromRGB(120, 200, 230),
	})
	local rule = Instance.new("Frame")
	rule.Size = UDim2.new(1, -40, 0, 2)
	rule.Position = UDim2.fromOffset(20, 106)
	rule.BackgroundColor3 = Color3.fromRGB(100, 230, 255)
	rule.BorderSizePixel = 0
	rule.Parent = page
	-- main story: the podium photo
	label(page, {
		Size = UDim2.fromOffset(580, 70),
		Position = UDim2.fromOffset(20, 116),
		Text = h.main,
		Font = Enum.Font.LuckiestGuy,
		TextScaled = true,
		TextColor3 = Color3.fromRGB(255, 225, 120),
	})
	snapshot(page, UDim2.fromOffset(580, 300), UDim2.fromOffset(20, 192), function(view)
		if podium then
			local copy = podium:Clone()
			for _, d in copy:GetDescendants() do
				if d:IsA("ParticleEmitter") or d:IsA("BillboardGui") then
					d:Destroy()
				end
			end
			copy:PivotTo(CFrame.new())
			copy.Parent = view
			-- frame the whole podium (flags included) from the front, slightly above
			local cf, size = copy:GetBoundingBox()
			local cam = view.CurrentCamera :: Camera
			local distance = math.max(size.X * 0.95, size.Y * 1.5)
			cam.CFrame = CFrame.lookAt(
				cf.Position + Vector3.new(-0.2, 0.18, 1).Unit * distance,
				cf.Position - Vector3.new(0, size.Y * 0.12, 0)
			)
		end
	end, Vector3.new(-18, 16, 46), Vector3.new(0, 7, 0))
	label(page, {
		Size = UDim2.fromOffset(580, 60),
		Position = UDim2.fromOffset(20, 500),
		Text = h.sub,
		TextSize = 22,
	})
	-- side story 1: the crash photo
	label(page, {
		Size = UDim2.fromOffset(360, 50),
		Position = UDim2.fromOffset(620, 116),
		Text = h.crash,
		Font = Enum.Font.LuckiestGuy,
		TextScaled = true,
		TextColor3 = Color3.fromRGB(255, 140, 110),
	})
	snapshot(page, UDim2.fromOffset(360, 170), UDim2.fromOffset(620, 170), function(view)
		-- the crash: the ship tumbling away from the asteroid it clipped, a fireball, sparks of debris
		local scene = Instance.new("Model")
		scene.Parent = view
		local def = racerDef(h.crashName)
		local ship
		if def then
			ship = buildShip(def, scene)
			assemble(ship, CFrame.new(-2.5, 0.5, 0) * CFrame.Angles(0.35, 0.9, 0.7))
		end
		local rock = part(
			scene,
			Vector3.new(9, 8, 9),
			CFrame.new(5.5, -0.5, -3) * CFrame.Angles(0.4, 0.3, 0.2),
			Color3.fromRGB(120, 108, 98),
			Enum.Material.Rock
		)
		rock.Shape = Enum.PartType.Ball
		local fire = {
			{ 3.2, Color3.fromRGB(255, 240, 180), 0 },
			{ 4.6, Color3.fromRGB(255, 150, 40), 0.3 },
			{ 6, Color3.fromRGB(230, 70, 30), 0.6 },
		}
		for _, f in fire do
			local ball = part(scene, Vector3.one * f[1], CFrame.new(1.2, 0.3, -1), f[2], Enum.Material.Neon)
			ball.Shape = Enum.PartType.Ball
			ball.Transparency = f[3]
		end
		local rng = Random.new(7)
		for _ = 1, 10 do
			local dir = rng:NextUnitVector()
			part(
				scene,
				Vector3.new(0.5, 0.25, 0.4) * rng:NextNumber(0.8, 1.6),
				CFrame.new(Vector3.new(1.2, 0.3, -1) + dir * rng:NextNumber(3, 6))
					* CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0),
				Color3.fromRGB(80, 80, 92),
				Enum.Material.Metal
			)
		end
		frame(view, scene, Vector3.new(0.15, 0.35, 1), 0.85)
	end, Vector3.new(0, 4, 16), Vector3.new(1, 0, -1))
	-- side story 2: the runner-up's ship
	label(page, {
		Size = UDim2.fromOffset(360, 30),
		Position = UDim2.fromOffset(620, 350),
		Text = "PILOT OF THE DAY",
		Font = Enum.Font.LuckiestGuy,
		TextScaled = true,
		TextColor3 = Color3.fromRGB(150, 240, 255),
	})
	local pilot = if data.place and data.standings[data.place] then data.standings[data.place] else nil
	snapshot(page, UDim2.fromOffset(170, 120), UDim2.fromOffset(620, 386), function(view)
		local def = racerDef(pilot and pilot.name)
		if def then
			local ship = buildShip(def, view)
			assemble(ship, CFrame.Angles(0, math.rad(150), 0))
			frame(view, ship, Vector3.new(0.6, 0.45, 1), 0.8)
		end
	end, Vector3.new(0, 4, 11), Vector3.zero)
	local ordinal = { "1st", "2nd", "3rd" }
	label(page, {
		Size = UDim2.fromOffset(180, 120),
		Position = UDim2.fromOffset(800, 386),
		Text = if pilot
			then `{(string.gsub(pilot.name, "🤖 ", ""))} finishes {ordinal[data.place] or (data.place .. "th")}. "{if data.place
					== 1
				then "What a race!"
				elseif data.finished then "I'll be back."
				else "Next time..."}"`
			else "",
		TextSize = 18,
	})
	-- standings ticker
	local ticker = {}
	for i = 1, math.min(5, #data.standings) do
		local r = data.standings[i]
		table.insert(ticker, `{ordinal[i] or (i .. "th")} {(string.gsub(r.name, "🤖 ", ""))}`)
	end
	label(page, {
		Size = UDim2.new(1, -40, 0, 26),
		Position = UDim2.new(0, 20, 1, -96),
		Text = table.concat(ticker, "   ·   "),
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Color3.fromRGB(255, 225, 120),
	})
	local continue = Instance.new("TextButton")
	continue.Size = UDim2.fromOffset(260, 56)
	continue.Position = UDim2.new(0.5, -130, 1, -66)
	continue.BackgroundColor3 = Color3.fromRGB(60, 200, 240)
	continue.Font = Enum.Font.LuckiestGuy
	continue.TextSize = 30
	continue.TextColor3 = Color3.new(1, 1, 1)
	continue.Text = "CONTINUE"
	continue.Name = "Continue"
	continue.Parent = page
	local bc = Instance.new("UICorner")
	bc.CornerRadius = UDim.new(0, 12)
	bc.Parent = continue
	-- hologram flicker in, then a gentle shimmer
	page.BackgroundTransparency = 1
	TweenService:Create(page, TweenInfo.new(0.4), { BackgroundTransparency = 0.2 }):Play()
	local done = false
	continue.Activated:Connect(function()
		done = true
	end)
	while not done do
		stroke.Transparency = 0.2 + math.abs(math.sin(os.clock() * 3)) * 0.4
		RunService.RenderStepped:Wait()
	end
	gui:Destroy()
end

-- Fade to black, run `between` (swap scenes), fade back in
function RaceShow.fade(between: () -> ())
	local gui = Instance.new("ScreenGui")
	gui.Name = "Fade"
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 30
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local black = Instance.new("Frame")
	black.Size = UDim2.fromScale(1, 1)
	black.BackgroundColor3 = Color3.new(0, 0, 0)
	black.BackgroundTransparency = 1
	black.Parent = gui
	local fadeIn = TweenService:Create(black, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { BackgroundTransparency = 0 })
	fadeIn:Play()
	fadeIn.Completed:Wait()
	between()
	task.wait(0.35)
	local fadeOut =
		TweenService:Create(black, TweenInfo.new(0.9, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 })
	fadeOut:Play()
	fadeOut.Completed:Wait()
	gui:Destroy()
end

return RaceShow
