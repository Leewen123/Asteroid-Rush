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

-- A blocky crew member (jumpsuit, helmet with visor). Moved with PivotTo.
local function crewMember(color: Color3, parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = "Crew"
	local function p(size: Vector3, offset: Vector3, c: Color3, material: Enum.Material?)
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.Size = size
		part.CFrame = CFrame.new(offset)
		part.Color = c
		part.Material = material or Enum.Material.SmoothPlastic
		part.Parent = model
		return part
	end
	local body = p(Vector3.new(2, 2.4, 1.2), Vector3.new(0, 3.4, 0), color)
	p(Vector3.new(0.9, 2, 1), Vector3.new(-0.5, 1.1, 0), Color3.fromRGB(40, 40, 50))
	p(Vector3.new(0.9, 2, 1), Vector3.new(0.5, 1.1, 0), Color3.fromRGB(40, 40, 50))
	p(Vector3.new(1.6, 1.6, 1.6), Vector3.new(0, 5.4, 0), Color3.fromRGB(240, 240, 245))
	p(Vector3.new(1.2, 0.6, 0.2), Vector3.new(0, 5.5, -0.8), Color3.fromRGB(60, 200, 255), Enum.Material.Neon)
	p(Vector3.new(0.6, 2.2, 0.6), Vector3.new(-1.3, 3.4, 0), color)
	p(Vector3.new(0.6, 2.2, 0.6), Vector3.new(1.3, 3.4, 0), color)
	model.PrimaryPart = body
	model.Parent = parent
	return model
end

-- Arrival after buying a ship: it flies in through the bay door, lands on the display platform,
-- then three crew members run from the crew door to it and check it over.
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
	local crews = {}
	local colors = { Color3.fromRGB(255, 150, 40), Color3.fromRGB(255, 150, 40), Color3.fromRGB(240, 200, 40) }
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
		-- crew runs over from the crew door
		for i, color in colors do
			crews[i] = crewMember(color, folder)
		end
		local targets = {
			land + Vector3.new(-14, -4, 8),
			land + Vector3.new(14, -4, 8),
			land + Vector3.new(0, -4, -16),
		}
		play(2.6, function(t)
			for i, crew in crews do
				local k = math.clamp(t * 1.25 - (i - 1) * 0.12, 0, 1)
				local from = H.crewDoor + Vector3.new(-2, 0, (i - 2) * 3)
				local pos = from:Lerp(targets[i], k)
				local bob = if k < 1 then math.abs(math.sin(k * 40)) * 0.6 else 0
				local face = if k < 1 then targets[i] else land
				crew:PivotTo(CFrame.lookAt(pos + Vector3.new(0, bob, 0), Vector3.new(face.X, pos.Y, face.Z)))
			end
			camera.CFrame = CFrame.lookAt(eye + Vector3.new(8 * t, 0, 0), land + Vector3.new(10, -4, 0))
		end)
		task.wait(0.6)
	end)
	for _, crew in crews do
		crew:Destroy()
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
