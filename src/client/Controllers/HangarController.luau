-- The mothership hangar on the client: your current ship parked on the display platform (slowly
-- turning), the launch cutscene (the ship runs down the rail and out of the bay door before a run)
-- and the arrival cutscene after buying a ship (it flies in through the bay door, lands on the
-- platform, and the maintenance crew runs out to it). Layout in Config.Hangar.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local FlightController = require(script.Parent.FlightController)

local H = Config.Hangar
local player = Players.LocalPlayer

local HangarController = {}

local displayed: Model? = nil
local busy = false

local function buildScaled(shipId: string, parent: Instance): Model
	local def = table.clone(Config.ship(shipId))
	def.trail = player:GetAttribute("Trail")
	def.paint = player:GetAttribute("Paint")
	def.decor = player:GetAttribute("Decor")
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

local function displayCFrame(angle: number): CFrame
	return CFrame.new(H.displayPad + Vector3.new(0, 5, 0)) * CFrame.Angles(0, angle, 0)
end

-- (Re)builds the parked ship on the display platform
function HangarController:ShowShip(shipId: string?)
	if displayed then
		displayed:Destroy()
		displayed = nil
	end
	if not shipId then
		return
	end
	displayed = buildScaled(shipId, hangarFolder())
	displayed:PivotTo(displayCFrame(0))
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
	if root then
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
	local entry = Vector3.new(0, 30, -H.size.Z / 2 - 180)
	local hover = H.displayPad + Vector3.new(0, 18, 0)
	local land = displayCFrame(0).Position
	local crew: { Model } = {}
	local car: Model? = nil
	withCamera(function(camera)
		local eye = H.displayPad + Vector3.new(-40, 22, 50)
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
			land + Vector3.new(-13, -4, 9),
			land + Vector3.new(13, -4, 9),
			land + Vector3.new(0, -4, 15),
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
	HangarController:ShowShip(shipId)
	busy = false
end

function HangarController:IsBusy(): boolean
	return busy
end

function HangarController:Start()
	player:GetAttributeChangedSignal("Ship"):Connect(function()
		if not busy then
			HangarController:ShowShip(player:GetAttribute("Ship"))
		end
	end)
	HangarController:ShowShip(player:GetAttribute("Ship") or "Scout")
	-- the parked ship turns slowly on its platform
	local angle = 0
	RunService.Heartbeat:Connect(function(dt)
		if displayed and displayed.Parent and not busy then
			angle += dt * 0.35
			displayed:PivotTo(displayCFrame(angle))
		end
	end)
end

return HangarController
