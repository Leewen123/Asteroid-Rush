-- Race items on screen (Config.Items): the slot that rolls like a casino reel, the missiles, bolts
-- and mines in flight, and the "missile on your tail" warning. The server decides everything
-- (server/RaceItems); this draws it and tells the flight what happened to our own ship.
--
-- FlightController creates one per race:
--   items = RaceItems.new({ folder, frame, locate, blast, onHit, onSelf, onScore, popup })
--     frame(x, y, z) -> CFrame        track space -> world
--     locate(name?) -> x, y, z | nil  a racer's position (nil name = our ship)
--     blast(x, y, z, reach) -> boolean  a shot passes or explodes here: blow up the rocks it touches
--     onHit(kind, owner) -> boolean   our ship was hit; returns true when something absorbed it
--     onSelf(kind)                    our own shield / hyperdrive starts
--     onRivalHit(name)                a rival was hit (their ship blows up)
--     wrecked() -> boolean            our ship is a ghost right now: items wait until it is back
--     onFire(kind)                    (optional) we fired an item: the tutorial flies the shot itself
--     onScore()                       one of our shots hit someone
--   items.ring() (flew through a blue ring), items.step(dt), items.event(kind, data), items.destroy()

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Juice = require(script.Parent.Juice)

local I = Config.Items
local P = Config.Palette
local player = Players.LocalPlayer

local RaceItems = {}

local CELL = 104 -- px, one picture of the reel

local function itemDef(id: string)
	for _, item in I.list do
		if item.id == id then
			return item
		end
	end
	return I.list[1]
end

-- (bot names start with a space)
local function clean(name: string): string
	return (string.gsub(name, "^%s+", ""))
end

local function add(model: Model, props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.SmoothPlastic
	for key, value in props do
		(p :: any)[key] = value
	end
	p.Parent = model
	return p
end

-- The item as a little 3D object pointing to -Z (the reel and the shots in flight use the same)
function RaceItems.model(id: string): Model
	local model = Instance.new("Model")
	model.Name = "RaceItem"
	model:SetAttribute("StyleKeep", true)
	local along = CFrame.Angles(0, math.rad(90), 0) -- cylinders lie along X
	local neon = Enum.Material.Neon
	local cyl, ball = Enum.PartType.Cylinder, Enum.PartType.Ball
	local core
	if id == "Homing" then
		core = add(model, { Shape = cyl, Size = Vector3.new(3.4, 1.1, 1.1), CFrame = along, Color = P.white })
		add(model, { Shape = ball, Size = Vector3.one * 1.15, Position = Vector3.new(0, 0, -1.8), Color = P.red })
		add(model, {
			Shape = cyl,
			Size = Vector3.new(0.4, 1.2, 1.2),
			CFrame = CFrame.new(0, 0, -0.6) * along,
			Color = P.red,
		})
		add(model, {
			Shape = cyl,
			Size = Vector3.new(0.5, 0.8, 0.8),
			CFrame = CFrame.new(0, 0, 1.9) * along,
			Color = P.orange,
			Material = neon,
		})
		for k = 0, 3 do
			add(model, {
				Size = Vector3.new(0.12, 0.9, 1),
				CFrame = CFrame.Angles(0, 0, k * math.pi / 2 + math.pi / 4) * CFrame.new(0, 0.85, 1.2),
				Color = P.red,
			})
		end
	elseif id == "Bolt" then
		core = add(model, {
			Shape = cyl,
			Size = Vector3.new(3.6, 0.7, 0.7),
			CFrame = along,
			Color = P.white,
			Material = neon,
		})
		add(model, {
			Shape = ball,
			Size = Vector3.one * 1.5,
			Position = Vector3.new(0, 0, -1.4),
			Color = P.cyan,
			Material = neon,
		})
		for k = 0, 1 do
			add(model, {
				Shape = cyl,
				Size = Vector3.new(0.25, 1.9 - k * 0.5, 1.9 - k * 0.5),
				CFrame = CFrame.new(0, 0, 0.2 + k * 1.1) * along,
				Color = P.cyan,
				Material = neon,
				Transparency = 0.35,
			})
		end
	elseif id == "Mine" then
		core = add(model, { Shape = ball, Size = Vector3.one * 2.3, Color = P.charcoal })
		add(model, {
			Shape = cyl,
			Size = Vector3.new(0.35, 2.5, 2.5),
			CFrame = CFrame.Angles(0, 0, math.rad(90)),
			Color = P.red,
			Material = neon,
		})
		for _, dir in { Vector3.xAxis, -Vector3.xAxis, Vector3.yAxis, -Vector3.yAxis, Vector3.zAxis, -Vector3.zAxis } do
			add(model, {
				Size = Vector3.new(0.4, 0.4, 0.9),
				CFrame = CFrame.lookAt(dir * 1.45, dir * 3, Vector3.new(0.3, 1, 0.2).Unit),
				Color = P.orange,
			})
		end
	elseif id == "Shield" then
		core = add(model, {
			Shape = ball,
			Size = Vector3.one * 3.2,
			Color = P.cyan,
			Material = neon,
			Transparency = 0.6,
		})
		add(model, { Shape = ball, Size = Vector3.one * 1.3, Color = P.white, Material = neon })
	else -- Hyper: three chevrons
		for k = 0, 2 do
			for _, side in { -1, 1 } do
				local bar = add(model, {
					Size = Vector3.new(1.9, 0.5, 0.55),
					CFrame = CFrame.new(side * 0.62, 0, -1.2 + k * 1.15) * CFrame.Angles(0, side * math.rad(-38), 0),
					Color = if k == 0 then P.white else P.orange,
					Material = neon,
				})
				core = core or bar
			end
		end
	end
	model.PrimaryPart = core
	model.WorldPivot = CFrame.new()
	return model
end

local function picture(id: string, parent: Instance): ViewportFrame
	local view = Instance.new("ViewportFrame")
	view.Name = id
	view.Size = UDim2.fromOffset(CELL, CELL)
	view.BackgroundTransparency = 1
	view.Ambient = Color3.fromRGB(190, 195, 215)
	view.LightColor = Color3.new(1, 1, 1)
	view.LightDirection = Vector3.new(-0.4, -1, -0.6)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 32
	camera.CFrame = CFrame.lookAt(Vector3.new(5.6, 4.6, -5.4), Vector3.zero)
	if id == "Hyper" then -- (flat chevrons: seen from above)
		camera.CFrame = CFrame.lookAt(Vector3.new(0, 8.4, 2), Vector3.zero, -Vector3.zAxis)
	end
	camera.Parent = view
	view.CurrentCamera = camera
	RaceItems.model(id).Parent = view
	view.Parent = parent
	return view
end

function RaceItems.new(opts)
	local self = {}
	local folder = opts.folder
	local held: string? = nil -- the item we can fire
	local rolling: { id: string, started: number, from: number, to: number, cell: number }? = nil
	local waiting = 0 -- asked the server for an item until then
	local shots = {} -- [id] = { kind, owner, target, x, y, z, speed, model, trail }
	local connections = {}
	local lastBeep = 0

	---------------------------------------------------------------- slot
	local gui = Instance.new("ScreenGui")
	gui.Name = "RaceItems"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 6
	local slot = Instance.new("TextButton")
	slot.Name = "Slot"
	slot.Text = ""
	slot.AutoButtonColor = false
	slot.AnchorPoint = Vector2.new(1, 1)
	slot.Size = UDim2.fromOffset(CELL + 16, CELL + 16)
	slot.BackgroundColor3 = P.charcoal
	slot.BackgroundTransparency = 0.25
	slot.Visible = false
	slot.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 18)
	corner.Parent = slot
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = P.cyan
	stroke.Thickness = 4
	stroke.Parent = slot
	local pop = Instance.new("UIScale")
	pop.Parent = slot
	-- smaller on phones (wrapped so the landing bounce keeps its own scale)
	local small = Instance.new("UIScale")
	small.Parent = gui
	local window = Instance.new("Frame")
	window.Size = UDim2.fromOffset(CELL, CELL)
	window.Position = UDim2.fromOffset(8, 8)
	window.BackgroundTransparency = 1
	window.ClipsDescendants = true
	window.Parent = slot
	-- the drum: dark at the top and bottom edge
	local shade = Instance.new("Frame")
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundColor3 = P.charcoal
	shade.BorderSizePixel = 0
	shade.ZIndex = 3
	shade.Parent = window
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(0.28, 1),
		NumberSequenceKeypoint.new(0.72, 1),
		NumberSequenceKeypoint.new(1, 0.1),
	})
	gradient.Parent = shade
	local function caption(y: number, size: number, color: Color3): TextLabel
		local label = Instance.new("TextLabel")
		label.AnchorPoint = Vector2.new(1, 1)
		label.Position = UDim2.new(1, 0, 0, y)
		label.Size = UDim2.fromOffset(320, size + 4)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBlack
		label.TextSize = size
		label.TextColor3 = color
		label.TextStrokeTransparency = 0.4
		label.TextXAlignment = Enum.TextXAlignment.Right
		label.Text = ""
		label.Parent = slot
		return label
	end
	local nameLabel = caption(-26, 22, P.white)
	local keyLabel = caption(-6, 17, P.cyan)
	local warning = Instance.new("TextLabel")
	warning.Name = "Warning"
	warning.AnchorPoint = Vector2.new(0.5, 1)
	warning.Position = UDim2.fromScale(0.5, 0.32)
	warning.Size = UDim2.fromOffset(600, 40)
	warning.BackgroundTransparency = 1
	warning.Font = Enum.Font.GothamBlack
	warning.TextSize = 32
	warning.TextColor3 = P.red
	warning.TextStrokeTransparency = 0.2
	warning.Visible = false
	warning.Parent = gui
	local reel = {}
	for i, item in I.list do
		reel[i] = picture(item.id, window)
	end
	gui.Parent = player:WaitForChild("PlayerGui")

	local function sound(id: string, volume: number, speed: number?): Sound
		local s = Instance.new("Sound")
		s.SoundId = Config.Sounds[id]
		s.Volume = volume
		s.PlaybackSpeed = speed or 1
		s.Parent = gui
		return s
	end
	local tick, land = sound("beep", 0.22, 2.2), sound("powerup", 0.6, 1.2)
	local beep, launch, boom = sound("beep", 0.5, 1.5), sound("whoosh", 0.7, 0.8), sound("boom", 0.5, 1.2)
	local function play(s: Sound)
		s.TimePosition = 0
		s:Play()
	end

	local count = #I.list
	-- `offset` in cells: which picture sits in the window (fractions = between two)
	local function showReel(offset: number)
		for i, view in reel do
			local d = (i - 1 - offset) % count
			if d > count / 2 then
				d -= count
			end
			view.Position = UDim2.fromOffset(0, -d * CELL) -- (the drum turns downward)
			view.Visible = math.abs(d) < 1
		end
	end

	local function isTouch(): boolean
		return UserInputService.PreferredInput == Enum.PreferredInput.Touch
	end

	local function startRoll(id: string)
		local index = 1
		for i, item in I.list do
			if item.id == id then
				index = i
			end
		end
		rolling = { id = id, started = os.clock(), from = 0, to = count * 5 + index - 1, cell = 0 }
		slot.Visible = true
		nameLabel.Text, keyLabel.Text = "", ""
		stroke.Color = P.cyan
	end

	local function fire()
		if not held or not opts.locate() or opts.wrecked() then
			return
		end
		local kind = held
		held = nil
		slot.Visible = false
		local x, y, z = opts.locate()
		if opts.onFire then
			opts.onFire(kind)
		else
			Remotes.Race:FireServer("UseItem", x, y, z)
		end
		if kind == "Shield" or kind == "Hyper" then
			opts.onSelf(kind)
		else
			play(launch)
			Juice.kick(4)
		end
	end
	self.fire = fire
	table.insert(connections, slot.Activated:Connect(fire))
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input, processed)
			if processed then
				return
			end
			if input.KeyCode == Enum.KeyCode.F or input.UserInputType == Enum.UserInputType.MouseButton2 then
				fire()
			end
		end)
	)

	-- flew through a blue ring: ask the server for an item (one at a time)
	function self.ring(): boolean
		if held or rolling or os.clock() < waiting then
			return false
		end
		waiting = os.clock() + 1.5
		Remotes.Race:FireServer("ItemRing")
		return true
	end

	---------------------------------------------------------------- shots
	local function burst(cf: CFrame, color: Color3, size: number)
		for k, c in { color, P.white } do
			local ball = add(folder, {
				Name = "ItemBurst",
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * 2,
				CFrame = cf,
				Color = c,
				Material = Enum.Material.Neon,
				Transparency = 0.2,
			})
			ball:SetAttribute("StyleKeep", true)
			TweenService:Create(ball, TweenInfo.new(0.3 + k * 0.12, Enum.EasingStyle.Quad), {
				Size = Vector3.one * size / k,
				Transparency = 1,
			}):Play()
			Debris:AddItem(ball, 0.7)
		end
		local spark = add(folder, { Name = "ItemSparks", Size = Vector3.one, CFrame = cf, Transparency = 1 })
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		emitter.Color = ColorSequence.new(P.white, color)
		emitter.LightEmission = 1
		emitter.Size = NumberSequence.new(1.6, 0)
		emitter.Speed = NumberRange.new(20, 50)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Lifetime = NumberRange.new(0.3, 0.7)
		emitter.Rate = 0
		emitter.Parent = spark
		emitter:Emit(30)
		Debris:AddItem(spark, 1)
	end

	local function newShot(data)
		local def = itemDef(data.kind)
		local model = RaceItems.model(data.kind)
		model:ScaleTo(if data.kind == "Mine" then 2.2 else 1.5)
		local core = model.PrimaryPart :: BasePart
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = def.color, 26, 4
		light.Parent = core
		if data.speed > 0 then
			local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
			a0.Position, a1.Position = Vector3.new(0, 0.6, 0), Vector3.new(0, -0.6, 0)
			a0.Parent, a1.Parent = core, core
			local trail = Instance.new("Trail")
			trail.Attachment0, trail.Attachment1 = a0, a1
			trail.Color = ColorSequence.new(def.color)
			trail.Transparency = NumberSequence.new(0.2, 1)
			trail.Lifetime = 0.45
			trail.LightEmission = 1
			trail.FaceCamera = true
			trail.Parent = core
		end
		model:PivotTo(opts.frame(data.x, data.y, data.z))
		model.Parent = folder
		shots[data.id] = {
			kind = data.kind,
			owner = data.owner,
			target = data.target,
			x = data.x,
			y = data.y,
			z = data.z,
			speed = data.speed,
			model = model,
			mine = data.owner == player.DisplayName,
			seen = os.clock(),
		}
		if data.target == player.DisplayName then
			opts.popup(`MISSILE FROM {clean(data.owner)}`, P.red)
			Juice.pulse(P.red, 0.4, 0.6)
		end
	end

	local function endShot(data)
		local shot = shots[data.id]
		shots[data.id] = nil
		local x, y, z
		if data.target then
			x, y, z = opts.locate(if data.target == player.DisplayName then nil else data.target)
		end
		if shot then
			x, y, z = x or shot.x, y or shot.y, z or shot.z
			shot.model:Destroy()
		end
		if x and (data.target or data.intercepted) then
			burst(opts.frame(x, y, z), itemDef(data.kind).color, 26)
			opts.blast(x, y, z, 12) -- the asteroids around go up with it
			local _, _, myZ = opts.locate()
			if myZ and math.abs(z - myZ) < 500 then
				play(boom)
			end
		end
		local me = player.DisplayName
		if data.target == me then
			if data.blocked then
				return
			end
			if opts.onHit(data.kind, data.owner) then
				opts.popup("BLOCKED!", P.cyan)
			else
				opts.popup(`{clean(data.owner)} HIT YOU`, P.red)
			end
		elseif data.target then
			if data.owner == me then
				opts.popup(
					if data.blocked then `{clean(data.target)} BLOCKED IT` else `YOU HIT {clean(data.target)}!`,
					P.orange
				)
				if not data.blocked then
					opts.onScore()
				end
			end
			if not data.blocked then
				opts.onRivalHit(data.target)
			end
		elseif data.intercepted == me then
			opts.popup("MISSILE DESTROYED!", P.cyan)
		end
	end

	-- server events (forwarded by FlightController); true = it was an item event
	function self.event(kind: string, data: any): boolean
		if kind == "Item" then
			waiting = 0
			startRoll(data.id)
		elseif kind == "Shot" then
			newShot(data)
		elseif kind == "ShotEnd" then
			endShot(data)
		elseif kind ~= "Used" then
			return false
		end
		return true
	end

	function self.step(dt: number)
		local now = os.clock()
		-- reel: fast at first, then it slows down cell by cell onto the item
		if rolling then
			local k = math.min(1, (now - rolling.started) / I.rollSeconds)
			local offset = rolling.to * (1 - (1 - k) ^ 2.6)
			showReel(offset)
			local cell = math.floor(offset + 0.5)
			if cell ~= rolling.cell then
				rolling.cell = cell
				tick.PlaybackSpeed = 1.8 + (cell % 2) * 0.4
				play(tick)
			end
			if k >= 1 then
				local def = itemDef(rolling.id)
				held = rolling.id
				rolling = nil
				showReel(table.find(I.list, def) :: number - 1)
				stroke.Color = def.color
				nameLabel.Text = def.name
				keyLabel.Text = if isTouch() then "TAP TO USE" else "F  /  RIGHT CLICK"
				pop.Scale = 1.35
				TweenService
					:Create(pop, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
					:Play()
				play(land)
			end
		elseif held then
			stroke.Transparency = 0.25 + math.sin(now * 8) * 0.25
		end
		-- bottom right corner; on phones, left of the BOOST button
		local touch = isTouch()
		local boostSize = math.clamp(workspace.CurrentCamera.ViewportSize.Y * 0.17, 45, 130) * 1.5
		local fit = math.clamp(workspace.CurrentCamera.ViewportSize.Y / 640, 0.62, 1)
		small.Scale = fit
		slot.Position = if touch then UDim2.new(1, -(44 + boostSize) / fit, 1, -28 / fit) else UDim2.new(1, -28, 1, -28)

		local threat = nil
		local flying = opts.locate() ~= nil -- (crashed or spectating: the slot and the warning wait)
		gui.Enabled = flying
		for _, shot in shots do
			shot.z += shot.speed * dt
			if shot.target then
				local tx, ty, tz = opts.locate(if shot.target == player.DisplayName then nil else shot.target)
				if tx then
					local s = math.min(1, dt * 3)
					shot.x += (tx - shot.x) * s
					shot.y += (ty - shot.y) * s
					shot.z = math.min(shot.z, tz) -- (the server says when it hits)
					if shot.target == player.DisplayName then
						threat = math.min(threat or math.huge, tz - shot.z)
					end
				end
			end
			if shot.speed > 0 then
				shot.model:PivotTo(opts.frame(shot.x, shot.y, shot.z) * CFrame.Angles(0, 0, (now - shot.seen) * 6))
				if opts.blast(shot.x, shot.y, shot.z, 3) then
					burst(opts.frame(shot.x, shot.y, shot.z), P.orange, 22)
				end
			else
				shot.model:PivotTo(opts.frame(shot.x, shot.y, shot.z) * CFrame.Angles(now * 0.8, now * 1.3, 0))
			end
		end
		-- missile on our tail: distance and a beep that speeds up
		warning.Visible = threat ~= nil and flying
		if threat then
			warning.Text = `MISSILE  {math.floor(threat)} M`
			warning.TextTransparency = if now % 0.3 < 0.2 then 0 else 0.5
			if now - lastBeep > math.clamp(threat / 600, 0.1, 0.5) then
				lastBeep = now
				play(beep)
			end
		end
		-- Studio test aid: the autopilot fires its items
		if held and RunService:IsStudio() and player:GetAttribute("DevPilot") == true then
			if now > (self.autoAt or 0) then
				if self.autoAt then
					self.autoAt = nil
					fire()
				else
					self.autoAt = now + 1.5
				end
			end
		end
	end

	function self.destroy()
		for _, connection in connections do
			connection:Disconnect()
		end
		gui:Destroy()
	end

	return self
end

return RaceItems
