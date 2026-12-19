-- The mothership hangar on the client: your current ship parked on the display platform (slowly
-- turning), the launch cutscene (the ship runs down the rail and out of the bay door before a run)
-- and the arrival cutscene after buying a ship (it flies in through the bay door, lands on the
-- platform, and the maintenance crew runs out to it). Layout in Config.Hangar.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Atmosphere = require(script.Parent.Parent.Atmosphere)
local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local FlightController = require(script.Parent.FlightController)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local H = Config.Hangar
local player = Players.LocalPlayer

local HangarController = {}

local displayed: Model? = nil
local displayStand: Model? = nil
local busy = false

-- the garage's try-before-you-buy preview: { ship?, paint?, decor? } shown instead of yours
local previewSpec: { ship: string?, paint: string?, decor: string? }? = nil

local function buildScaled(shipId: string, parent: Instance, buildOverride: any?): Model
	local spec = previewSpec or {}
	local def = table.clone(Config.ship(spec.ship or shipId))
	def.trail = player:GetAttribute("Trail")
	def.paint = spec.paint or player:GetAttribute("Paint")
	def.decor = spec.decor or player:GetAttribute("Decor")
	def.build = buildOverride or player:GetAttribute("Build")
	local model = FlightController.buildShip(def, parent)
	FlightController.placeShip(model, CFrame.new())
	model:ScaleTo(H.shipScale)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide = false
		end
	end
	return model
end

local function hangarFolder(): Folder
	local f = workspace:FindFirstChild("HangarClient")
	if not f then
		f = Instance.new("Folder")
		f.Name = "HangarClient"
		f.Parent = workspace
	end
	return f :: Folder
end

-- A metal launch cradle: base plate, hydraulic column with a glowing collar, a saddle under the
-- ship and two braces. `top` is where the ship's underside rests.
local function cradle(parent: Instance, top: Vector3, width: number, floor: number?): Model
	local model = Instance.new("Model")
	model.Name = "Cradle"
	local floorY = floor or 0
	local height = math.max(1, top.Y - floorY)
	local steel = Color3.fromRGB(150, 156, 170)
	local dark = Color3.fromRGB(55, 58, 70)
	local function add(size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?)
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide = true, false
		p.Size, p.CFrame, p.Color, p.Material = size, cf, color, material
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		if shape then
			p.Shape = shape
		end
		p.Parent = model
		return p
	end
	local x, z = top.X, top.Z
	local vertical = CFrame.Angles(0, 0, math.rad(90)) -- cylinders stand up
	add(
		Vector3.new(0.6, width * 0.8, width * 0.8),
		CFrame.new(x, floorY + 0.3, z) * vertical,
		dark,
		Enum.Material.DiamondPlate,
		Enum.PartType.Cylinder
	)
	add(
		Vector3.new(height, 1.6, 1.6),
		CFrame.new(x, floorY + height / 2, z) * vertical,
		steel,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	add(
		Vector3.new(0.5, 2.1, 2.1),
		CFrame.new(x, floorY + height * 0.55, z) * vertical,
		Color3.fromRGB(60, 200, 255),
		Enum.Material.Neon,
		Enum.PartType.Cylinder
	)
	add(Vector3.new(width * 0.55, 0.5, width * 0.9), CFrame.new(x, top.Y - 0.25, z), dark, Enum.Material.Metal)
	for _, side in { -1, 1 } do
		-- brace from the base plate up to the saddle's edge
		local a = Vector3.new(x + side * width * 0.32, floorY + 0.4, z)
		local b = Vector3.new(x + side * width * 0.25, top.Y - 0.4, z)
		add(Vector3.new(0.5, 0.5, (b - a).Magnitude), CFrame.lookAt(a:Lerp(b, 0.5), b), steel, Enum.Material.Metal)
	end
	model.Parent = parent
	return model
end

-- Height from a (pivot-at-origin) ship model's pivot down to its underside, and its width
local function underside(model: Model): (number, number)
	local cf, size = model:GetBoundingBox()
	local pivot = model:GetPivot()
	return pivot.Position.Y - (cf.Position.Y - size.Y / 2), math.max(size.X, size.Z) * 0.35
end

local function displayCFrame(angle: number): CFrame
	return CFrame.new(H.displayPad + Vector3.new(0, 9, 0)) * CFrame.Angles(0, angle, 0) -- high enough to show the cradle
end

-- (Re)builds the parked ship on the display platform
-- The garage (GarageController) stops the turning and edits the build live
HangarController.holdSpin = false
function HangarController:GetDisplay(): (Model?, CFrame, number)
	return displayed, displayCFrame(0), H.shipScale
end

-- Shows a ship / paint / decoration you don't own on your ship in the garage (nil: back to yours)
function HangarController:SetPreview(spec: { ship: string?, paint: string?, decor: string? }?)
	previewSpec = spec
	HangarController:ShowShip(player:GetAttribute("Ship"))
end

function HangarController:ShowShip(shipId: string?, buildOverride: any?)
	if displayed then
		displayed:Destroy()
		displayed = nil
	end
	if displayStand then
		displayStand:Destroy()
		displayStand = nil
	end
	if not shipId then
		return
	end
	displayed = buildScaled(shipId, hangarFolder(), buildOverride)
	for _, p in displayed:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanQuery = true -- the BUILD tool raycasts onto the ship
		end
	end
	local drop, width = underside(displayed)
	displayed:PivotTo(displayCFrame(0))
	-- it rests (and turns) on a metal cradle instead of floating
	displayStand = cradle(hangarFolder(), displayCFrame(0).Position - Vector3.new(0, drop, 0), width, 1.1)
end

local function easeInOut(t: number): number
	return t * t * (3 - 2 * t)
end

-- Plays `step(t)` from t = 0 to 1 over `seconds`; Space skips to the end
local function play(seconds: number, step: (number) -> ())
	local skip = false
	local conn = UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Space or input.UserInputType == Enum.UserInputType.Touch then
			skip = true
		end
	end)
	local t0 = os.clock()
	while not skip do
		local t = math.min((os.clock() - t0) / seconds, 1)
		step(t)
		if t >= 1 then
			break
		end
		RunService.RenderStepped:Wait()
	end
	step(1)
	conn:Disconnect()
end

local function withCamera(fn: (Camera) -> ())
	local camera = workspace.CurrentCamera
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.Anchored = true
	end
	camera.CameraType = Enum.CameraType.Scriptable
	fn(camera)
	if root and not Config.MenuMode then -- (menu mode: characters stay parked, anchored)
		root.Anchored = false
	end
end

-- Launch: the ship rolls onto the rail, accelerates out of the bay door and vanishes into space.
-- Returns when the run can start (the run's own camera takes over).
function HangarController:Launch(shipId: string)
	if busy then
		return
	end
	busy = true
	local folder = hangarFolder()
	if displayed then
		displayed.Parent = nil
	end
	local ship = buildScaled(shipId, folder)
	local startCf = CFrame.new(H.railStart)
	local exitZ = -H.size.Z / 2 - 260
	ship:PivotTo(startCf)
	withCamera(function(camera)
		local shake = Random.new()
		play(2.6, function(t)
			-- slow roll for the first third, then full thrust
			local k = if t < 0.3 then 0.15 * (t / 0.3) ^ 2 else 0.15 + 0.85 * ((t - 0.3) / 0.7) ^ 2
			local pos = H.railStart:Lerp(Vector3.new(0, H.railStart.Y + 10, exitZ), k)
			ship:PivotTo(CFrame.new(pos) * CFrame.Angles(math.rad(-6 * k), 0, 0))
			local jitter = if t > 0.3 then shake:NextUnitVector() * 0.25 else Vector3.zero
			-- camera on the deck beside the rail, turning to follow the ship out of the bay
			local eye = Vector3.new(26, 10, H.railStart.Z + 30) + jitter
			camera.CFrame = CFrame.lookAt(eye, pos)
			camera.FieldOfView = 70 + 20 * k
		end)
	end)
	ship:Destroy()
	workspace.CurrentCamera.FieldOfView = 70
	if displayed then
		displayed.Parent = folder
	end
	busy = false
end

-- Builds a model from parts laid out around its pivot (the origin = feet / ground level)
local function kit(
	name: string,
	parent: Instance,
	build: (add: (Vector3, Vector3, Color3, Enum.Material?, Enum.PartType?) -> BasePart) -> ()
): Model
	local model = Instance.new("Model")
	model.Name = name
	build(function(size, offset, color, material, shape)
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.Size = size
		part.CFrame = CFrame.new(offset)
		part.Color = color
		part.Material = material or Enum.Material.SmoothPlastic
		part.Shape = shape or Enum.PartType.Block
		part.Parent = model
		return part
	end)
	model.WorldPivot = CFrame.new()
	model.Parent = parent
	return model
end

-- A little repair robot: tracked base, boxy body with a glowing screen face, antenna and a welding
-- arm (sparks while it works: returns the spark emitter)
local function repairBot(color: Color3, parent: Instance): (Model, ParticleEmitter)
	local sparks: ParticleEmitter
	local bot = kit("RepairBot", parent, function(add)
		local dark = Color3.fromRGB(40, 42, 52)
		add(Vector3.new(2.4, 0.8, 2.6), Vector3.new(0, 0.4, 0), dark) -- tracks
		add(Vector3.new(2.2, 2.2, 1.8), Vector3.new(0, 2, 0), color) -- body
		add(Vector3.new(1.8, 1.4, 1.6), Vector3.new(0, 3.8, 0), Color3.fromRGB(225, 228, 235)) -- head
		add(Vector3.new(1.4, 0.8, 0.1), Vector3.new(0, 3.8, -0.82), Color3.fromRGB(60, 220, 255), Enum.Material.Neon) -- face
		add(Vector3.new(0.15, 1, 0.15), Vector3.new(0.5, 5, 0), dark) -- antenna
		add(
			Vector3.new(0.4, 0.4, 0.4),
			Vector3.new(0.5, 5.6, 0),
			Color3.fromRGB(255, 70, 70),
			Enum.Material.Neon,
			Enum.PartType.Ball
		)
		add(Vector3.new(0.4, 0.4, 1.8), Vector3.new(1.3, 2.4, -0.8), dark) -- welding arm
		local torch = add(
			Vector3.new(0.3, 0.3, 0.3),
			Vector3.new(1.3, 2.4, -1.8),
			Color3.fromRGB(255, 220, 120),
			Enum.Material.Neon
		)
		sparks = Instance.new("ParticleEmitter")
		sparks.Rate = 0
		sparks.Lifetime = NumberRange.new(0.2, 0.45)
		sparks.Speed = NumberRange.new(8, 16)
		sparks.SpreadAngle = Vector2.new(60, 60)
		sparks.Acceleration = Vector3.new(0, -40, 0)
		sparks.Size = NumberSequence.new(0.25, 0)
		sparks.LightEmission = 1
		sparks.Color = ColorSequence.new(Color3.fromRGB(255, 240, 150), Color3.fromRGB(255, 120, 30))
		sparks.Parent = torch
	end)
	bot:ScaleTo(1.4)
	return bot, sparks
end

-- The crew's rover: low chassis on 4 big wheels, a tool crate and a beacon. Returns the model and
-- its wheels (turned by the caller while it drives).
local function rover(parent: Instance): (Model, { BasePart })
	local wheels = {}
	local model = kit("Rover", parent, function(add)
		local dark = Color3.fromRGB(35, 37, 45)
		add(Vector3.new(7, 1, 11), Vector3.new(0, 2, 0), Color3.fromRGB(240, 170, 40), Enum.Material.Metal) -- chassis
		add(Vector3.new(7.2, 0.3, 0.6), Vector3.new(0, 2.6, -5.5), Color3.fromRGB(25, 25, 25)) -- bumper
		add(Vector3.new(3, 2, 3), Vector3.new(0, 3.5, 3.5), Color3.fromRGB(70, 75, 90), Enum.Material.DiamondPlate) -- tool crate
		add(
			Vector3.new(0.6, 0.6, 0.6),
			Vector3.new(0, 4.8, 3.5),
			Color3.fromRGB(255, 150, 30),
			Enum.Material.Neon,
			Enum.PartType.Ball
		) -- beacon
		for _, x in { -3.8, 3.8 } do
			for _, z in { -3.6, 3.6 } do
				local wheel = add(
					Vector3.new(1, 2.8, 2.8),
					Vector3.new(x, 1.4, z),
					dark,
					Enum.Material.SmoothPlastic,
					Enum.PartType.Cylinder
				)
				wheel:SetAttribute("Offset", Vector3.new(x, 1.4, z))
				table.insert(wheels, wheel)
			end
		end
	end)
	return model, wheels
end

-- Arrival after buying a ship: it flies in through the bay door and lands on the display platform;
-- then the repair crew's rover drives over from the crew door, the robots hop off and weld it.
function HangarController:Arrive(shipId: string)
	if busy then
		return
	end
	busy = true
	local folder = hangarFolder()
	HangarController:ShowShip(nil)
	local ship = buildScaled(shipId, folder)
	local drop, width = underside(ship)
	local stand = cradle(folder, displayCFrame(0).Position - Vector3.new(0, drop, 0), width, 1.1) -- waiting for it
	local entry = Vector3.new(0, 30, -H.size.Z / 2 - 180)
	local hover = H.displayPad + Vector3.new(0, 18, 0)
	local land = displayCFrame(0).Position
	local crew: { Model } = {}
	local car: Model? = nil
	withCamera(function(camera)
		local eye = H.displayPad + Vector3.new(-46, 16, 18) -- (on the deck, by the glass: the lobby is behind it)
		-- fly in, turning toward the platform
		play(2.4, function(t)
			local e = easeInOut(t)
			local pos = entry:Lerp(hover, e)
			local yaw = math.rad(180) * e -- arrives nose-first, ends parked facing the bay door
			ship:PivotTo(CFrame.new(pos) * CFrame.Angles(0, yaw, math.rad(20) * math.sin(math.pi * t)))
			camera.CFrame = CFrame.lookAt(eye, pos)
		end)
		-- settle down on the platform
		play(1, function(t)
			local pos = hover:Lerp(land, easeInOut(t))
			ship:PivotTo(CFrame.new(pos) * CFrame.Angles(0, math.rad(180), 0))
			camera.CFrame = CFrame.lookAt(eye, pos)
		end)
		-- the rover drives out of the crew door with 3 robots on board
		local roverModel, roverWheels = rover(folder)
		car = roverModel
		local colors = { Color3.fromRGB(255, 150, 40), Color3.fromRGB(80, 170, 255), Color3.fromRGB(120, 220, 120) }
		local seats = { Vector3.new(-1.8, 2.5, -2), Vector3.new(1.8, 2.5, -2), Vector3.new(0, 2.5, 0.2) }
		local sparks = {}
		for i, color in colors do
			crew[i], sparks[i] = repairBot(color, folder)
		end
		local from = H.crewDoor + Vector3.new(-6, 0, 0)
		local stop = H.displayPad + Vector3.new(24, 0, 18)
		local function roverAt(pos: Vector3, look: Vector3, spin: number): CFrame
			local cf = CFrame.lookAt(pos, Vector3.new(look.X, pos.Y, look.Z))
			roverModel:PivotTo(cf)
			for _, wheel in roverWheels do
				wheel.CFrame = cf * CFrame.new(wheel:GetAttribute("Offset")) * CFrame.Angles(-spin, 0, 0)
			end
			return cf
		end
		play(2.2, function(t)
			local e = easeInOut(t)
			local pos = from:Lerp(stop, e)
			local cf = roverAt(pos, stop + (stop - from).Unit, e * 18)
			for i, bot in crew do
				bot:PivotTo(cf * CFrame.new(seats[i]))
			end
			camera.CFrame = CFrame.lookAt(eye + Vector3.new(10 * t, 0, 0), pos:Lerp(land, 0.5))
		end)
		-- the robots hop off to their spots around the ship
		local roverCf = roverModel:GetPivot()
		local targets = {
			land + Vector3.new(-13, -8, 9),
			land + Vector3.new(13, -8, 9),
			land + Vector3.new(0, -8, 15),
		}
		play(0.9, function(t)
			for i, bot in crew do
				local start = (roverCf * CFrame.new(seats[i])).Position
				local k = math.clamp(t * 1.3 - (i - 1) * 0.15, 0, 1)
				local pos = start:Lerp(targets[i], k) + Vector3.new(0, math.sin(math.pi * k) * 4, 0)
				bot:PivotTo(CFrame.lookAt(pos, Vector3.new(land.X, pos.Y, land.Z)))
			end
			camera.CFrame = CFrame.lookAt(eye + Vector3.new(10, 0, 0), land + Vector3.new(6, -3, 6))
		end)
		-- welding sparks all over the new ship
		for _, emitter in sparks do
			emitter.Rate = 70
		end
		play(2.2, function(t)
			camera.CFrame = CFrame.lookAt(eye + Vector3.new(10 + 6 * t, -6 * t, -8 * t), land + Vector3.new(4, -3, 6))
		end)
		for _, emitter in sparks do
			emitter.Rate = 0
		end
		task.wait(0.4)
	end)
	for _, bot in crew do
		bot:Destroy()
	end
	if car then
		car:Destroy()
	end
	ship:Destroy()
	stand:Destroy()
	HangarController:ShowShip(shipId)
	busy = false
end

-- The holographic race presenter: a tall robot made of light on a floating stage, with a mic.
-- Returns the model and the label of its speech bubble.
local function presenter(parent: Instance): (Model, TextLabel)
	local holo = Color3.fromRGB(90, 200, 255)
	local speech: TextLabel
	local model = kit("Presenter", parent, function(add)
		add(
			Vector3.new(1, 14, 14),
			Vector3.new(0, 0.5, 0),
			Color3.fromRGB(40, 44, 60),
			Enum.Material.Metal,
			Enum.PartType.Cylinder
		).CFrame = CFrame.new(
			0,
			0.5,
			0
		) * CFrame.Angles(0, 0, math.rad(90))
		add(
			Vector3.new(1.1, 14.6, 14.6),
			Vector3.new(0, 0.3, 0),
			Color3.fromRGB(255, 200, 60),
			Enum.Material.Neon,
			Enum.PartType.Cylinder
		).CFrame = CFrame.new(
			0,
			0.3,
			0
		) * CFrame.Angles(0, 0, math.rad(90))
		local parts = {
			add(Vector3.new(2.6, 1.2, 3), Vector3.new(0, 1.6, 0), holo, Enum.Material.ForceField), -- base
			add(Vector3.new(3.2, 4.2, 2.2), Vector3.new(0, 4.4, 0), holo, Enum.Material.ForceField), -- body
			add(
				Vector3.new(2.6, 2.2, 2.2),
				Vector3.new(0, 7.8, 0),
				Color3.fromRGB(220, 240, 255),
				Enum.Material.ForceField
			), -- head
			add(Vector3.new(2, 0.8, 0.1), Vector3.new(0, 7.9, -1.12), Color3.fromRGB(255, 230, 90), Enum.Material.Neon), -- eyes
			add(Vector3.new(0.6, 3.4, 0.6), Vector3.new(-2, 4.6, -0.4), holo, Enum.Material.ForceField), -- arm (waving)
			add(Vector3.new(0.6, 2.8, 0.6), Vector3.new(2, 5, -1), holo, Enum.Material.ForceField), -- mic arm
			add(
				Vector3.new(0.6, 0.6, 0.6),
				Vector3.new(2, 6.6, -1.6),
				Color3.fromRGB(40, 40, 40),
				Enum.Material.Metal,
				Enum.PartType.Ball
			), -- mic
		}
		local bubble = Instance.new("BillboardGui")
		bubble.Size = UDim2.fromScale(18, 5) -- studs: scales with distance like the presenter
		bubble.StudsOffset = Vector3.new(0, 5, 0)
		bubble.Parent = parts[3]
		local frame = Instance.new("Frame")
		frame.Size = UDim2.fromScale(1, 1)
		frame.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		frame.Parent = bubble
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 16)
		corner.Parent = frame
		speech = Instance.new("TextLabel")
		speech.Size = UDim2.new(1, -20, 1, -12)
		speech.Position = UDim2.fromOffset(10, 6)
		speech.BackgroundTransparency = 1
		speech.Font = Enum.Font.GothamBold
		speech.TextScaled = true
		speech.TextColor3 = Color3.fromRGB(25, 25, 40)
		speech.Text = ""
		speech.Parent = frame
	end)
	return model, speech
end

-- Pre-race show aboard the mothership, timed to end `seconds` from now: the presenter welcomes
-- the racers, the camera runs along the grid of ships (name tags, paint jobs), then the countdown
-- lights on the bay door. Space skips to "GET READY" (still waits for the real start, so every
-- racer launches together).
function HangarController:RaceIntro(data, seconds: number)
	if busy then
		return
	end
	busy = true
	local folder = hangarFolder()
	local circuit = Config.circuit(data.circuit)
	Atmosphere.circuitSky(circuit) -- the circuit's sky through the bay door from the start of the show
	local endAt = os.clock() + seconds
	local bayZ = -H.size.Z / 2
	-- presenter on a floating stage beside the bay door, facing the deck
	local host, speech = presenter(folder)
	local hostPos = Vector3.new(-48, 12, bayZ + 22)
	host:PivotTo(CFrame.lookAt(hostPos, Vector3.new(0, 12, 20)))
	-- giant screen above the bay with the circuit's name
	local screen = Instance.new("Part")
	screen.Anchored, screen.CanCollide = true, false
	screen.Size = Vector3.new(70, 12, 1)
	screen.CFrame = CFrame.new(0, H.bayHeight + 7, bayZ + 1)
	screen.Color = Color3.fromRGB(10, 12, 25)
	screen.Parent = folder
	-- an energy curtain across the bay door in the circuit's colour (blue / green / purple / red):
	-- the whole show and the launch already tell which circuit this is
	local curtain = Instance.new("Part")
	curtain.Name = "BayCurtain"
	curtain.Anchored, curtain.CanCollide, curtain.CanQuery, curtain.CastShadow = true, false, false, false
	curtain.Size = Vector3.new(H.bayWidth, H.bayHeight, 0.4)
	curtain.CFrame = CFrame.new(0, H.bayHeight / 2, bayZ - 1)
	curtain.Color = (circuit.fog or Config.Palette.cyan):Lerp(Color3.new(1, 1, 1), 0.15)
	curtain.Material = Enum.Material.Neon
	curtain.Transparency = 0.72 -- (the stars still show through it)
	curtain:SetAttribute("StyleKeep", true)
	curtain.Parent = folder
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Back
	sg.CanvasSize = Vector2.new(700, 120)
	sg.LightInfluence = 0
	sg.Parent = screen
	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(1, 1)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.TextScaled = true
	title.TextColor3 = circuit.color
	title.Text = `{circuit.icon} {circuit.name:upper()}  ·  {#data.racers} PILOTS`
	title.Parent = sg
	-- the grid: every racer's ship side by side in front of the bay, with name tags
	local grid = {}
	local n = #data.racers
	-- big grids stand in two staggered rows; the first racers (the real players) get the back row,
	-- so the launch camera behind them has the rest of the field ahead
	local rows = if n > 6 then 2 else 1
	local perRow = math.ceil(n / rows)
	for i, r in data.racers do
		local def = table.clone(Config.ship(r.ship))
		def.paint, def.decor, def.build = r.paint, r.decor, r.build
		local model = FlightController.buildShip(def, folder)
		FlightController.placeShip(model, CFrame.new())
		model:ScaleTo(2.6)
		local drop, width = underside(model)
		local back = rows == 2 and i <= perRow
		local column = (i - 1) % perRow + 1
		local stagger = if rows == 2 then (if back then -6 else 6) else 0
		-- in front of the bay, on cradles
		local pos =
			Vector3.new((column - (perRow + 1) / 2) * 24 + stagger, drop + 2.5, bayZ + 59 + (if back then 30 else 0))
		model:PivotTo(CFrame.new(pos))
		local stand = cradle(folder, pos - Vector3.new(0, drop, 0), width)
		local tag = Instance.new("BillboardGui")
		tag.Size = UDim2.fromScale(16, 3) -- studs
		tag.StudsOffset = Vector3.new(0, 7, 0)
		tag.Parent = model.PrimaryPart
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.TextScaled = true
		local mine = r.name == player.DisplayName
		label.TextColor3 = if mine then Color3.fromRGB(255, 215, 80) else Color3.new(1, 1, 1)
		label.TextStrokeTransparency = 0.2
		label.Text = if mine then `▶ {r.name}` else r.name
		label.TextTransparency = 1
		label.TextStrokeTransparency = 1
		label.Parent = tag
		grid[i] = { model = model, pos = pos, label = label, stand = stand, mine = mine }
	end
	-- countdown lights along the top of the bay door
	local lamps = {}
	for i = 1, 3 do
		local lamp = Instance.new("Part")
		lamp.Anchored, lamp.CanCollide = true, false
		lamp.Shape = Enum.PartType.Ball
		lamp.Size = Vector3.one * 5
		lamp.Material = Enum.Material.Neon
		lamp.Color = Color3.fromRGB(50, 20, 20)
		lamp.Position = Vector3.new((i - 2) * 10, H.bayHeight - 4, bayZ + 2)
		lamp.Parent = folder
		lamps[i] = lamp
	end
	-- big countdown text on screen
	local overlay = Instance.new("ScreenGui")
	overlay.Name = "RaceIntro"
	overlay.IgnoreGuiInset = true
	overlay.Parent = player:WaitForChild("PlayerGui")
	local big = Instance.new("TextLabel")
	big.Size = UDim2.new(1, 0, 0, 160)
	big.Position = UDim2.fromScale(0, 0.3)
	big.BackgroundTransparency = 1
	big.Font = Enum.Font.GothamBlack
	big.TextSize = 140
	big.TextColor3 = Color3.fromRGB(255, 220, 80)
	big.TextStrokeTransparency = 0
	big.Text = ""
	big.Parent = overlay
	local hint = Instance.new("TextLabel")
	hint.Size = UDim2.new(1, 0, 0, 30)
	hint.Position = UDim2.new(0, 0, 1, -60)
	hint.BackgroundTransparency = 1
	hint.Font = Enum.Font.GothamBold
	hint.TextSize = 26
	hint.TextColor3 = Color3.fromRGB(200, 200, 220)
	hint.TextStrokeTransparency = 0.4
	hint.Text = "SPACE: vote to skip the show"
	hint.Parent = overlay

	-- gibberish voice (no real speech): a blip every two letters at a random pitch, like Animal
	-- Crossing; the presenter's pitch range is fixed so they keep "their" voice
	local blip = Instance.new("Sound")
	blip.SoundId = Config.Sounds.voiceBlip
	blip.Volume = 0.35
	blip.Parent = overlay
	local spoken, lastText = 0, ""
	local function say(text: string, t: number)
		-- typewriter effect over the first 40% of the line's time
		local count = math.floor(#text * math.clamp(t / 0.4, 0, 1))
		speech.Text = string.sub(text, 1, count)
		if text ~= lastText then
			lastText, spoken = text, 0
		end
		if count >= spoken + 2 then
			spoken = count
			local letter = string.sub(text, count, count)
			if letter:match("%a") then
				blip.PlaybackSpeed = 1.6 + math.random() * 0.9
				blip.TimePosition = 0
				blip:Play()
			end
		end
	end
	local lines = {
		`Welcome, space fans, to the {circuit.name}!`,
		`{n} pilots on the grid tonight. Only one crosses first!`,
		"Engines on... GET READY!",
	}
	-- time budget: welcome 30%, grid 40%, countdown the rest (at least 3 s)
	local countdown = math.min(3, seconds * 0.4)
	local shots = math.max(0, seconds - countdown)
	-- skip vote: SPACE votes; when more than half of the racers voted, the server moves the start
	-- forward for everyone ("Skip") and the show cuts to the countdown
	local skip = false
	local voted = false
	local conn = UserInputService.InputBegan:Connect(function(input)
		if not voted and (input.KeyCode == Enum.KeyCode.Space or input.UserInputType == Enum.UserInputType.Touch) then
			voted = true
			hint.Text = "You voted to skip..."
			Remotes.Race:FireServer("SkipVote")
		end
	end)
	local voteConn = Remotes.Race.OnClientEvent:Connect(function(kind: string, info)
		if kind == "Votes" then
			hint.Text = `Skip votes: {info.votes}/{info.total}  (more than half skips)`
				.. (if voted then "" else " ·   SPACE to vote")
		elseif kind == "Skip" then
			skip = true
			endAt = math.min(endAt, os.clock() + info.startIn - 2.7)
		end
	end)
	-- the hangar crowd (HangarLifeController) cheers through the whole show
	local cheerBurst = 0
	local cheerConn = RunService.Heartbeat:Connect(function()
		local burst = math.clamp(1 - (os.clock() - cheerBurst) / 1.2, 0, 1)
		workspace:SetAttribute("HangarCheer", 0.35 + burst * 0.5)
	end)
	withCamera(function(camera)
		local t0 = os.clock()
		while not skip do
			local t = os.clock() - t0
			if t >= shots then
				break
			end
			local k = t / math.max(shots, 0.01)
			if k < 0.4 then
				-- shot 1: the presenter waves and welcomes everyone
				local u = k / 0.4
				say(lines[1], u)
				camera.CFrame = CFrame.lookAt(hostPos + Vector3.new(26 - 6 * u, 3, 16), hostPos + Vector3.new(0, 6, 0))
				-- the stage gently bobs
				host:PivotTo(CFrame.lookAt(hostPos + Vector3.new(0, math.sin(t * 2) * 0.6, 0), Vector3.new(0, 12, 20)))
			else
				-- shot 2: dolly along the grid, each name lights up as the camera passes it
				local u = (k - 0.4) / 0.6
				say(lines[2], u)
				local half = (perRow - 1) * 12 + 6
				local first = Vector3.new(-half, grid[n].pos.Y, grid[n].pos.Z)
				local last = Vector3.new(half, first.Y, first.Z)
				local focus = first:Lerp(last, u)
				camera.CFrame = CFrame.lookAt(focus + Vector3.new(-8, if rows == 2 then 18 else 12, -34), focus) -- from the bay side, ships facing us
				for _, g in grid do
					if math.abs(g.pos.X - focus.X) < 14 or u > 0.98 then
						if not g.revealed then
							-- the catwalk crowd cheers each pilot as their name lights up
							g.revealed = true
							cheerBurst = os.clock()
						end
						g.label.TextTransparency = 0
						g.label.TextStrokeTransparency = 0.2
					end
				end
			end
			RunService.RenderStepped:Wait()
		end
		-- countdown shot: wide on the bay door, the lights go red one by one, then green
		hint.Text = ""
		local wide = CFrame.lookAt(
			Vector3.new(0, if rows == 2 then 30 else 18, bayZ + (if rows == 2 then 122 else 80)),
			Vector3.new(0, 14, bayZ)
		)
		-- Mario Kart-style countdown: each number slams in big and settles (with a beep and the
		-- next light flashing on), GO! is green, higher-pitched, with a shockwave and sparks
		local scale = Instance.new("UIScale")
		scale.Parent = big
		local beep = Instance.new("Sound")
		beep.SoundId = Config.Sounds.beep
		beep.Volume = 0.6
		beep.Parent = overlay
		local stepColors = {
			[3] = Color3.fromRGB(255, 70, 60),
			[2] = Color3.fromRGB(255, 160, 50),
			[1] = Color3.fromRGB(255, 225, 60),
		}
		local function pop(color: Color3, pitch: number)
			big.TextColor3 = color
			scale.Scale = 2.4
			TweenService
				:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
				:Play()
			beep.PlaybackSpeed = pitch
			beep.TimePosition = 0
			beep:Play()
		end
		local lastStep = nil
		while os.clock() < endAt do
			local left = endAt - os.clock()
			camera.CFrame = wide
			say(lines[3], 1)
			local step = math.ceil(left)
			if step <= 3 and step ~= lastStep then
				lastStep = step
				big.Text = tostring(step)
				pop(stepColors[step] or Color3.new(1, 1, 1), 1)
				local lamp = lamps[4 - step]
				if lamp then
					local flash = Instance.new("PointLight")
					flash.Color, flash.Range, flash.Brightness = Color3.fromRGB(255, 60, 40), 40, 6
					flash.Parent = lamp
					TweenService:Create(flash, TweenInfo.new(0.6), { Brightness = 1 }):Play()
				end
			elseif step > 3 then
				big.Text = "GET READY"
			end
			for i, lamp in lamps do
				lamp.Color = if 4 - step >= i then Color3.fromRGB(255, 40, 40) else Color3.fromRGB(50, 20, 20)
			end
			RunService.RenderStepped:Wait()
		end
		for _, lamp in lamps do
			lamp.Color = Color3.fromRGB(60, 255, 90)
			for _, flash in lamp:GetChildren() do
				if flash:IsA("PointLight") then
					flash.Color, flash.Brightness = Color3.fromRGB(60, 255, 90), 8
				end
			end
			local sparks = Instance.new("ParticleEmitter")
			sparks.Color = ColorSequence.new(Color3.fromRGB(150, 255, 150), Color3.fromRGB(60, 255, 90))
			sparks.LightEmission = 1
			sparks.Size = NumberSequence.new(0.6, 0)
			sparks.Speed = NumberRange.new(20, 40)
			sparks.SpreadAngle = Vector2.new(180, 180)
			sparks.Lifetime = NumberRange.new(0.4, 0.8)
			sparks.Rate = 0
			sparks.Parent = lamp
			sparks:Emit(40)
		end
		big.Text = "GO!"
		pop(Color3.fromRGB(90, 255, 120), 1.7)
		-- shockwave ring expanding from the middle of the screen
		local ring = Instance.new("Frame")
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = UDim2.fromScale(0.5, 0.38)
		ring.Size = UDim2.fromOffset(120, 120)
		ring.BackgroundTransparency = 1
		ring.Parent = overlay
		local ringCorner = Instance.new("UICorner")
		ringCorner.CornerRadius = UDim.new(0.5, 0)
		ringCorner.Parent = ring
		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(90, 255, 120)
		stroke.Thickness = 10
		stroke.Parent = ring
		TweenService:Create(ring, TweenInfo.new(0.7, Enum.EasingStyle.Quad), { Size = UDim2.fromOffset(1400, 1400) })
			:Play()
		TweenService:Create(stroke, TweenInfo.new(0.7), { Transparency = 1, Thickness = 2 }):Play()
		speech.Text = "GO GO GO!"
		cheerConn:Disconnect()
		workspace:SetAttribute("HangarCheer", 1)
		-- group launch: every racer lifts off its cradle and blasts out of the bay together
		-- (staggered a little), the camera chasing your ship among them
		local rng = Random.new(data.seed or 1)
		local delays = {}
		for i in grid do
			delays[i] = rng:NextNumber(0, 0.35)
		end
		local mine = nil
		for _, g in grid do
			if g.mine then
				mine = g
			end
		end
		local launchStart = os.clock()
		while os.clock() - launchStart < 2.6 do
			local t = os.clock() - launchStart
			for i, g in grid do
				local tt = math.max(0, t - delays[i])
				local lift = math.min(tt / 0.35, 1) * 2.5
				local d = 0.5 * 130 * math.max(0, tt - 0.35) ^ 2 -- accelerate toward the bay door
				local x = g.pos.X * (1 - 0.6 * math.clamp(d / 60, 0, 1)) -- squeeze through the door
				g.current = Vector3.new(x, g.pos.Y + lift + d * 0.05, g.pos.Z - d)
				g.model:PivotTo(CFrame.new(g.current) * CFrame.Angles(math.rad(-4) * math.min(d / 20, 1), 0, 0))
			end
			if mine and mine.current then
				camera.CFrame =
					CFrame.lookAt(mine.current + Vector3.new(0, 8, 34), mine.current + Vector3.new(0, 2, -40))
				camera.FieldOfView = 70 + 20 * math.min(t / 2.6, 1)
			else
				camera.CFrame = wide
			end
			RunService.RenderStepped:Wait()
		end
		camera.FieldOfView = 70
	end)
	conn:Disconnect()
	voteConn:Disconnect()
	cheerConn:Disconnect()
	task.delay(2, function()
		workspace:SetAttribute("HangarCheer", 0)
	end)
	task.delay(1.2, function()
		overlay:Destroy()
	end)
	for _, g in grid do
		g.model:Destroy()
		g.stand:Destroy()
	end
	host:Destroy()
	screen:Destroy()
	curtain:Destroy()
	for _, lamp in lamps do
		lamp:Destroy()
	end
	busy = false
end

-- Ship Shop showroom: every ship parked on a cradle in its slot, with a plate (name and price, or
-- OWNED) and a prompt that opens the ship shop window. A repair robot works behind the counter.
local showroom: Folder? = nil
function HangarController:BuildShowroom()
	if showroom then
		showroom:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Showroom"
	folder.Parent = hangarFolder()
	showroom = folder
	local owned = string.split(player:GetAttribute("OwnedShips") or "Scout", ",")
	for i, def in Config.Ships do
		local slot = H.showroom[i]
		if not slot then
			break
		end
		local shipDef = table.clone(def)
		local model = FlightController.buildShip(shipDef, folder)
		FlightController.placeShip(model, CFrame.new())
		model:ScaleTo(2.4)
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored, p.CanCollide = true, false
			end
		end
		local drop, width = underside(model)
		local facing = if slot.X < H.shopAisleX then -math.pi / 2 else math.pi / 2 -- noses toward the aisle
		local pos = slot + Vector3.new(0, drop + 3, 0)
		model:PivotTo(CFrame.new(pos) * CFrame.Angles(0, facing, 0))
		cradle(folder, pos - Vector3.new(0, drop, 0), width)
		local has = table.find(owned, def.id) ~= nil
		-- info stand at the bay's aisle edge: name, a stat line and the price (or OWNED)
		local P = Config.Palette
		local towardAisle = if slot.X < H.shopAisleX then 1 else -1
		local standPos = slot + Vector3.new(towardAisle * 12, 0, 10)
		local standCf = CFrame.lookAt(standPos, standPos + Vector3.new(towardAisle, 0, 0))
		local post = Instance.new("Part")
		post.Anchored, post.CanCollide = true, false
		post.Size = Vector3.new(0.5, 3, 0.5)
		post.CFrame = standCf * CFrame.new(0, 1.5, 0)
		post.Color = P.charcoal
		post.Material = Enum.Material.Metal
		post.Parent = folder
		local board = Instance.new("Part")
		board.Anchored, board.CanCollide = true, false
		board.Size = Vector3.new(6, 3.4, 0.25)
		board.CFrame = standCf * CFrame.new(0, 4.4, 0) * CFrame.Angles(math.rad(-15), 0, 0)
		board.Color = P.charcoal
		board.Material = Enum.Material.SmoothPlastic
		board.Parent = folder
		local edge = Instance.new("Part")
		edge.Anchored, edge.CanCollide = true, false
		edge.Size = Vector3.new(6, 0.15, 0.3)
		edge.CFrame = board.CFrame * CFrame.new(0, -1.75, 0)
		edge.Color = if has then P.cyan else P.orange
		edge.Material = Enum.Material.Neon
		edge:SetAttribute("StyleReward", not has)
		edge.Parent = folder
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Front
		sg.CanvasSize = Vector2.new(300, 170)
		sg.LightInfluence = 0
		sg.Parent = board
		local function text(t: string, y: number, h: number, color: Color3, font: Enum.Font)
			local l = Instance.new("TextLabel")
			l.Size = UDim2.new(1, -24, 0, h)
			l.Position = UDim2.fromOffset(12, y)
			l.BackgroundTransparency = 1
			l.Font = font
			l.TextScaled = true
			l.TextXAlignment = Enum.TextXAlignment.Left
			l.TextColor3 = color
			l.Text = t
			l.Parent = sg
		end
		text(def.name:upper(), 10, 48, P.white, Enum.Font.GothamBlack)
		text(
			`SPEED {def.maxSpeed}   HANDLING {def.handling}   SHIELDS {def.shields or 0}`,
			66,
			22,
			P.white:Lerp(P.indigo, 0.35),
			Enum.Font.GothamBold
		)
		text(
			if has then "OWNED" else Format.credits(def.price),
			104,
			50,
			if has then P.cyan else P.orange,
			Enum.Font.GothamBlack
		)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = if has then "Select" else "Buy"
		prompt.ObjectText = def.name
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 12
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("Opens", "Hangar")
		prompt.Parent = model.PrimaryPart
	end
	-- (the clerk and the mechanics are crew members: HangarLifeController)
end

function HangarController:IsBusy(): boolean
	return busy
end

function HangarController:Start()
	for _, attribute in { "Ship", "Paint", "Decor", "Build" } do
		player:GetAttributeChangedSignal(attribute):Connect(function()
			if not busy and not HangarController.holdSpin then
				HangarController:ShowShip(player:GetAttribute("Ship"))
			end
		end)
	end
	HangarController:ShowShip(player:GetAttribute("Ship") or "Scout")
	if not Config.MenuMode then -- (the showroom stands in the ship shop room: no rooms in menu mode)
		HangarController:BuildShowroom()
		player:GetAttributeChangedSignal("OwnedShips"):Connect(function()
			HangarController:BuildShowroom()
		end)
	end
	-- the parked ship turns slowly on its platform
	local angle = 0
	RunService.Heartbeat:Connect(function(dt)
		if displayed and displayed.Parent and not busy then
			if HangarController.holdSpin then
				angle = 0
			else
				angle += dt * 0.35
			end
			displayed:PivotTo(displayCFrame(angle))
		end
	end)
end

return HangarController
