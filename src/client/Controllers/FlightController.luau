-- The run: the ship flies toward -Z on its own, speeding up. Steer with the mouse (the ship
-- follows the cursor) or WASD / arrows. Asteroids are spawned in rows ahead and removed behind.
-- Everything is local for instant response; the result is sent to the server at the end.
-- Signals: FlightController.Changed (HUD state), FlightController.Ended (result table).

local Debris = game:GetService("Debris")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local RockFx = require(script.Parent.Parent.RockFx)
local TouchControls = require(script.Parent.Parent.TouchControls)
local RaceItems = require(script.Parent.Parent.RaceItems)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local RaceShow = require(script.Parent.Parent.RaceShow)
local Atmosphere = require(script.Parent.Parent.Atmosphere)
local Juice = require(script.Parent.Parent.Juice)
local Track = require(ReplicatedStorage.Shared.Track)
local Ads = require(ReplicatedStorage.Shared.Ads)

local R = Config.Run
local player = Players.LocalPlayer

local FlightController = {}
FlightController.Changed = Instance.new("BindableEvent")
FlightController.Ended = Instance.new("BindableEvent")
FlightController.Popup = Instance.new("BindableEvent") -- (text, color)
FlightController.Pickup = Instance.new("BindableEvent") -- (screen position, credits) a crystal flies to the wallet
FlightController.Crashing = Instance.new("BindableEvent") -- (true while the slow-motion crash plays)
FlightController.ReviveOffer = Instance.new("BindableEvent") -- (cost) after a crash, once per run
FlightController.Respawning = Instance.new("BindableEvent") -- (seconds left, or nil when done) races
-- (overData, log, podium, racerDef) after the podium: the UI shows the news, then calls CleanupRace
FlightController.RaceOver = Instance.new("BindableEvent")
FlightController.CrowdEvent = Instance.new("BindableEvent") -- ("gasp" | "cheer" | "near", volume?) crowd audio
FlightController.CleanupRace = function() end -- set per race: tears the race world down

local reviveAnswer: boolean? = nil
-- The UI answers the revive offer (true = paid and continue)
function FlightController:AnswerRevive(accepted: boolean)
	reviveAnswer = accepted
end

local running = false

-- One-shot / looping sounds (Config.Sounds), created inside `parent`
local function sound(id: string, parent: Instance, volume: number, looped: boolean?): Sound
	local s = Instance.new("Sound")
	s.SoundId = Config.Sounds[id]
	s.Volume = volume
	s.Looped = looped == true
	s.Parent = parent
	return s
end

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

-- A spectator space station (races): a grandstand full of fans facing the track, with a hull,
-- neon trim, spotlights, flags and a big screen. Built around (0, 0, 0) with the stands facing +X;
-- the caller turns it toward the track. Returns the model and its fans (they cheer).
local HEAD = CFrame.new(0, 2.5, 0) * CFrame.Angles(0, -math.pi / 2, 0) -- head on the body, face toward +X
local CROWD = {
	Color3.fromRGB(255, 80, 80),
	Color3.fromRGB(80, 170, 255),
	Color3.fromRGB(255, 220, 60),
	Color3.fromRGB(90, 220, 130),
	Color3.fromRGB(200, 110, 255),
	Color3.fromRGB(255, 150, 60),
	Color3.fromRGB(240, 240, 250),
}
-- A fan's face, drawn on the front of the head: a smile normally; wide eyes with pupils, raised
-- eyebrows and an open mouth when shocked. Returns the two expressions (toggle .Visible).
local SKIN = {
	Color3.fromRGB(255, 220, 185),
	Color3.fromRGB(240, 195, 150),
	Color3.fromRGB(205, 150, 105),
	Color3.fromRGB(150, 100, 65),
	Color3.fromRGB(105, 70, 45),
}
local function drawFace(head: BasePart): (Frame, Frame)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(100, 100)
	gui.Parent = head
	local ink = Color3.fromRGB(25, 20, 20)
	local function frame(parent: Instance, x: number, y: number, w: number, h: number, color: Color3, round: number?)
		local f = Instance.new("Frame")
		f.Position = UDim2.fromOffset(x, y)
		f.Size = UDim2.fromOffset(w, h)
		f.BackgroundColor3 = color
		f.BorderSizePixel = 0
		if round then
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(round, 0)
			c.Parent = f
		end
		f.Parent = parent
		return f
	end
	local function layer(): Frame
		local f = frame(gui, 0, 0, 100, 100, ink)
		f.BackgroundTransparency = 1
		return f
	end
	local calm = layer()
	frame(calm, 28, 34, 10, 14, ink, 0.5)
	frame(calm, 62, 34, 10, 14, ink, 0.5)
	frame(calm, 30, 64, 40, 7, ink, 0.5) -- smile line
	frame(calm, 26, 58, 7, 9, ink, 0.5) -- smile corners
	frame(calm, 67, 58, 7, 9, ink, 0.5)
	local shocked = layer()
	shocked.Visible = false
	for _, x in { 22, 56 } do
		frame(shocked, x, 28, 22, 22, Color3.new(1, 1, 1), 0.5) -- wide eyes
		frame(shocked, x + 7, 35, 8, 8, ink, 0.5) -- small pupils
		frame(shocked, x - 1, 14, 24, 5, ink, 0.5) -- raised eyebrows
	end
	frame(shocked, 39, 58, 22, 28, ink, 0.5) -- open mouth
	return calm, shocked
end

-- A cloth chain hanging from a hinge: each segment swings (around the vertical axis) a little
-- more than the one before, so the flag ripples. flag = { hinge, segments = { {part, len} } }
local function rippleFlag(flag, base: CFrame, now: number, phase: number)
	local cf = base * flag.hinge
	for k, seg in flag.segments do
		local swing = math.sin(now * 6 + phase - k * 0.9) * 0.18 * k
		cf = cf * CFrame.Angles(0, swing, 0)
		seg.part.CFrame = cf * CFrame.new(0, 0, seg.len / 2)
		cf = cf * CFrame.new(0, 0, seg.len)
	end
end

local function buildStation(
	title: string,
	seed: number,
	names: { string }? -- racers' names: some fans hold up a flag with one
): (Model, {
	{
		body: BasePart,
		head: BasePart,
		base: CFrame,
		phase: number,
		calm: Frame,
		shocked: Frame,
	}
}, TextLabel, BasePart, { any })
	local rng = Random.new(seed)
	local model = Instance.new("Model")
	model.Name = "Station"
	local function box(size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?)
		local p = part({
			Size = size,
			CFrame = cf,
			Color = color,
			Material = material or Enum.Material.Metal,
			Parent = model,
		})
		if shape then
			p.Shape = shape
		end
		return p
	end
	local hull = Color3.fromRGB(70, 76, 96)
	local neon = Color3.fromRGB(60, 200, 255)
	local length = 160
	-- hull under and behind the stands
	box(Vector3.new(50, 14, length), CFrame.new(-10, -10, 0), hull)
	box(Vector3.new(20, 46, length), CFrame.new(-32, 12, 0), hull)
	box(Vector3.new(1, 1, length), CFrame.new(15.5, -3, 0), neon, Enum.Material.Neon)
	box(Vector3.new(1, 1, length), CFrame.new(-21.5, 35.5, 0), neon, Enum.Material.Neon)
	-- engines / end caps
	for _, z in { -length / 2 - 6, length / 2 + 6 } do
		box(Vector3.new(30, 30, 12), CFrame.new(-18, 2, z), Color3.fromRGB(50, 54, 70))
		box(
			Vector3.new(14, 14, 1),
			CFrame.new(-18, 2, z + (if z > 0 then 6.5 else -6.5)),
			Color3.fromRGB(255, 160, 60),
			Enum.Material.Neon
		)
	end
	-- dome and antenna on top
	box(
		Vector3.new(30, 30, 30),
		CFrame.new(-32, 36, 0),
		Color3.fromRGB(120, 200, 255),
		Enum.Material.Glass,
		Enum.PartType.Ball
	).Transparency =
		0.4
	box(Vector3.new(1, 30, 1), CFrame.new(-32, 60, 30), hull)
	box(
		Vector3.new(3, 3, 3),
		CFrame.new(-32, 76, 30),
		Color3.fromRGB(255, 60, 60),
		Enum.Material.Neon,
		Enum.PartType.Ball
	)
	-- big screen with the race title
	local screen =
		box(Vector3.new(1, 18, 60), CFrame.new(-21, 26, 0), Color3.fromRGB(10, 12, 25), Enum.Material.SmoothPlastic)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Right
	gui.CanvasSize = Vector2.new(600, 180)
	gui.LightInfluence = 0
	gui.Parent = screen
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 210, 80)
	label.Text = title
	label.Parent = gui
	-- stepped grandstand (4 tiers) with the crowd
	local fans = {}
	for tier = 0, 3 do
		local x, y = 10 - tier * 6, -2 + tier * 4.5
		box(Vector3.new(6, 1.2, length - 10), CFrame.new(x, y, 0), Color3.fromRGB(40, 44, 60))
		for z = -length / 2 + 8, length / 2 - 8, 4.2 do
			if rng:NextNumber() < 0.85 then
				local color = CROWD[rng:NextInteger(1, #CROWD)]
				local base = CFrame.new(x, y + 2.4, z + rng:NextNumber(-0.6, 0.6))
				local body = box(Vector3.new(2, 3, 2.4), base, color, Enum.Material.SmoothPlastic)
				-- blocky head with its face turned toward the track (+X)
				local head =
					box(Vector3.new(2, 2, 2), base * HEAD, SKIN[rng:NextInteger(1, #SKIN)], Enum.Material.SmoothPlastic)
				local calm, shocked = drawFace(head)
				table.insert(fans, {
					body = body,
					head = head,
					base = base,
					phase = rng:NextNumber(0, 6.28),
					calm = calm,
					shocked = shocked,
				})
			end
		end
	end
	-- name flags: every few fans holds up a pole with a flag showing a racer's name (moves with them)
	if names and #names > 0 then
		for i = 3, #fans, 5 do
			local fan = fans[i]
			local name = names[(i // 5) % #names + 1]
			local poleOffset = CFrame.new(0.4, 3.6, 1.4)
			local flagOffset = CFrame.new(0.4, 5.2, 3.2)
			local pole = box(Vector3.new(0.2, 5, 0.2), fan.base * poleOffset, Color3.fromRGB(200, 200, 210))
			local clothColor = CROWD[rng:NextInteger(1, #CROWD)]
			local cloth = box(Vector3.new(0.15, 2, 3.4), fan.base * flagOffset, clothColor, Enum.Material.Fabric)
			for _, face in { Enum.NormalId.Right, Enum.NormalId.Left } do
				local flagGui = Instance.new("SurfaceGui")
				flagGui.Face = face
				flagGui.CanvasSize = Vector2.new(170, 100)
				flagGui.Parent = cloth
				local nameLabel = Instance.new("TextLabel")
				nameLabel.Size = UDim2.fromScale(1, 1)
				nameLabel.BackgroundTransparency = 1
				nameLabel.Font = Enum.Font.GothamBlack
				nameLabel.TextScaled = true
				nameLabel.TextColor3 = Color3.new(1, 1, 1)
				nameLabel.TextStrokeTransparency = 0.2
				nameLabel.Text = (string.gsub(name, " ", ""))
				nameLabel.Parent = flagGui
			end
			fan.extra = { { part = pole, offset = poleOffset } }
			-- the cloth hangs from the top of the pole and ripples: the name panel then two tail strips,
			-- each swinging a little more than the one before
			local tails = {}
			for k = 1, 2 do
				tails[k] = box(Vector3.new(0.12, 2 - k * 0.3, 1), CFrame.new(), clothColor, Enum.Material.Fabric)
			end
			fan.flag = {
				hinge = CFrame.new(0.4, 5.2, 1.5),
				segments = { { part = cloth, len = 3.4 }, { part = tails[1], len = 1 }, { part = tails[2], len = 1 } },
			}
		end
	end
	-- flags and spotlights along the front rail
	for z = -length / 2 + 10, length / 2 - 10, 20 do
		box(Vector3.new(0.4, 10, 0.4), CFrame.new(15, 2, z), hull)
		box(
			Vector3.new(0.2, 3, 5),
			CFrame.new(15, 5.5, z + 2.6),
			CROWD[rng:NextInteger(1, #CROWD)],
			Enum.Material.Fabric
		)
	end
	for _, z in { -50, 0, 50 } do
		local lamp =
			box(Vector3.new(3, 3, 3), CFrame.new(-20, 38, z), Color3.fromRGB(255, 250, 220), Enum.Material.Neon)
		local spot = Instance.new("SpotLight")
		spot.Face = Enum.NormalId.Right
		spot.Range = 60
		spot.Angle = 50
		spot.Brightness = 4
		spot.Parent = lamp
	end
	-- jumbotron floating over the track in front of the stands (replays crashes)
	local jumbo =
		box(Vector3.new(1, 16, 46), CFrame.new(38, 28, 0), Color3.fromRGB(10, 12, 25), Enum.Material.SmoothPlastic)
	box(Vector3.new(1.2, 17, 47), CFrame.new(38.2, 28, 0), hull)
	box(Vector3.new(0.8, 26, 0.8), CFrame.new(38, 7, 0), hull)
	local jumboGui = Instance.new("SurfaceGui")
	jumboGui.Face = Enum.NormalId.Left -- toward the crowd
	jumboGui.CanvasSize = Vector2.new(460, 160)
	jumboGui.LightInfluence = 0
	jumboGui.Parent = jumbo
	local jumboText = Instance.new("TextLabel")
	jumboText.Size = UDim2.fromScale(1, 1)
	jumboText.BackgroundTransparency = 1
	jumboText.Font = Enum.Font.GothamBlack
	jumboText.TextScaled = true
	jumboText.TextColor3 = Color3.fromRGB(120, 230, 255)
	jumboText.Text = title
	jumboText.Parent = jumboGui
	-- the same picture on the track side, for the racers
	local backGui = jumboGui:Clone()
	backGui.Face = Enum.NormalId.Right
	backGui.Parent = jumbo
	-- holographic ads above the stands (invented brands)
	for i, dz in { -46, 46 } do
		local brand = Ads.Brands[(seed + i) % #Ads.Brands + 1]
		Ads.panel(model, CFrame.new(-4, 34, dz) * CFrame.Angles(0, -math.pi / 2, 0), Vector2.new(30, 12), brand)
	end
	-- big flags floating above the stands in zero gravity (racers' names), bobbing and rippling
	local floaters = {}
	for i, dz in { -54, -18, 18, 54 } do
		local color = CROWD[rng:NextInteger(1, #CROWD)]
		local flagName = if names and #names > 0 then names[(seed + i) % #names + 1] else "GO GO GO"
		local segments = {}
		for k = 1, 4 do
			local seg = box(Vector3.new(0.3, 9 - k * 0.6, 4.5), CFrame.new(), color, Enum.Material.Fabric)
			if k == 1 then
				seg.Size = Vector3.new(0.3, 9, 10.5)
				for _, face in { Enum.NormalId.Right, Enum.NormalId.Left } do
					local g = Instance.new("SurfaceGui")
					g.Face = face
					g.CanvasSize = Vector2.new(280, 240)
					g.Parent = seg
					local l = Instance.new("TextLabel")
					l.Size = UDim2.fromScale(1, 1)
					l.BackgroundTransparency = 1
					l.Font = Enum.Font.GothamBlack
					l.TextScaled = true
					l.TextColor3 = Color3.new(1, 1, 1)
					l.TextStrokeTransparency = 0.2
					l.Text = (string.gsub(flagName, " ", ""))
					l.Parent = g
				end
			end
			segments[k] = { part = seg, len = seg.Size.Z }
		end
		local glow = box(Vector3.new(1.4, 1.4, 1.4), CFrame.new(), Color3.fromRGB(120, 230, 255), Enum.Material.Neon)
		glow.Shape = Enum.PartType.Ball
		table.insert(floaters, {
			base = CFrame.new(4, 44 + (i % 2) * 5, dz) * CFrame.Angles(0, math.pi / 2, 0),
			flag = { hinge = CFrame.new(), segments = segments },
			glow = glow,
			phase = rng:NextNumber(0, 6.28),
		})
	end
	model.WorldPivot = CFrame.new()
	return model, fans, jumboText, jumbo, floaters
end

-- One spectator for other scenes (the hangar's catwalk crowd): body and blocky head with a face,
-- facing the local +X of `base`. Returns the same entry shape as the grandstand fans.
function FlightController.buildFan(parent: Instance, base: CFrame, rng: Random)
	local body = part({
		Size = Vector3.new(2, 3, 2.4),
		CFrame = base,
		Color = CROWD[rng:NextInteger(1, #CROWD)],
		Material = Enum.Material.SmoothPlastic,
		Parent = parent,
	})
	local head = part({
		Size = Vector3.new(2, 2, 2),
		CFrame = base * HEAD,
		Color = SKIN[rng:NextInteger(1, #SKIN)],
		Material = Enum.Material.SmoothPlastic,
		Parent = parent,
	})
	head:SetAttribute("StyleKeep", true) -- skin tones stay natural
	local calm, shocked = drawFace(head)
	return { body = body, head = head, base = base, phase = rng:NextNumber(0, 6.28), calm = calm, shocked = shocked }
end
FlightController.FAN_HEAD = HEAD

-- A small ship built from parts, nose toward -Z. Returns the model; its PrimaryPart is the body.
function FlightController.buildShip(def, parent: Instance): Model
	-- paint job (def.paint) recolours the ship; decoration (def.decor) is added after the model
	local paint = Config.paint(def.paint)
	if paint.color then
		def = table.clone(def)
		def.color, def.glow = paint.color, paint.glow
	end
	local silhouette = def.base or def.id -- new ships reuse an existing model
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
	-- Modern silhouettes (nose toward -Z): pointed two-wedge noses, swept delta wings, raked fins,
	-- glass canopies, engine housings with glowing nozzles, neon accent lines and panel details.
	-- Main colour = def.color (paint jobs recolour it), dark trim, accents = def.glow.
	local function wedge(name, size, offset, color, material)
		local p = Instance.new("WedgePart")
		p.Name = name
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Size, p.Color = size, color
		p.Material = material or Enum.Material.SmoothPlastic
		p:SetAttribute("Offset", offset)
		p.Parent = model
		return p
	end
	-- reference look: cyan canopy glass, charcoal trim and frame lines (ART_DIRECTION.md)
	local glass = Config.Palette.cyan:Lerp(Config.Palette.charcoal, 0.25)
	local dark = Config.Palette.charcoal
	local accent = def.glow
	local body, engine
	-- a pointed nose: top wedge slopes down, bottom wedge slopes up, meeting at mid-height
	local function nose(w: number, h: number, len: number, z: number)
		wedge("Nose", Vector3.new(w, h / 2, len), CFrame.new(0, h / 4, z), def.color)
		wedge("NoseLower", Vector3.new(w, h / 2, len), CFrame.new(0, -h / 4, z) * CFrame.Angles(0, 0, math.pi), dark)
	end
	-- a swept delta wing: root chord along the body, tip at the trailing edge
	local function wing(
		side: number,
		span: number,
		chord: number,
		thick: number,
		x: number,
		y: number,
		z: number,
		name: string?
	)
		local cf = CFrame.new(x, y, z) * CFrame.Angles(0, 0, if side > 0 then -math.pi / 2 else math.pi / 2)
		local w = wedge(name or (if side > 0 then "WingR" else "WingL"), Vector3.new(thick, span, chord), cf, def.color)
		w:SetAttribute("Tip", cf * CFrame.new(0, span / 2, chord / 2 - 0.2))
		-- neon trailing-edge strip and a dark root fairing
		add(
			"WingStrip",
			Vector3.new(span * 0.8, thick + 0.04, 0.12),
			CFrame.new(x + side * span * 0.08, y, z + chord / 2 - 0.08),
			accent,
			Enum.Material.Neon
		)
		return w
	end
	-- a raked tail fin (vertical wedge, tall at the back)
	local function fin(name: string, height: number, len: number, x: number, y: number, z: number, roll: number?)
		wedge(name, Vector3.new(0.14, height, len), CFrame.new(x, y, z) * CFrame.Angles(0, 0, roll or 0), dark)
		add(
			name .. "Tip",
			Vector3.new(0.16, 0.12, len * 0.35),
			CFrame.new(x, y + height / 2 - 0.06, z + len * 0.32) * CFrame.Angles(0, 0, roll or 0),
			accent,
			Enum.Material.Neon
		)
	end
	-- engine housing (cylinder along Z) with a glowing nozzle facing back; returns the nozzle
	local function nacelle(name: string, d: number, len: number, x: number, y: number, z: number)
		add(
			name .. "Housing",
			Vector3.new(len, d, d),
			CFrame.new(x, y, z) * CFrame.Angles(0, math.pi / 2, 0),
			dark,
			Enum.Material.SmoothPlastic,
			Enum.PartType.Cylinder
		)
		add(
			name .. "Ring",
			Vector3.new(0.12, d * 1.06, d * 1.06),
			CFrame.new(x, y, z - len / 2 + 0.25) * CFrame.Angles(0, math.pi / 2, 0),
			accent,
			Enum.Material.Neon,
			Enum.PartType.Cylinder
		)
		-- the nozzle stays an unrotated block so its Back face (flames) points backward
		return add(
			name,
			Vector3.new(d * 0.7, d * 0.7, 0.1),
			CFrame.new(x, y, z + len / 2 + 0.05),
			accent,
			Enum.Material.Neon
		)
	end
	local function canopy(w: number, h: number, len: number, y: number, z: number)
		local c = wedge("Cockpit", Vector3.new(w, h, len), CFrame.new(0, y, z), glass, Enum.Material.Glass)
		c.Transparency = 0.15
		c.Reflectance = 0.35
		add("CanopyFrame", Vector3.new(w + 0.06, 0.08, 0.1), CFrame.new(0, y + h / 2 - 0.02, z + len / 2), dark)
	end
	local function details(bw: number, bh: number, bl: number)
		-- side air intakes, a belly plate, panel lines and an accent stripe along the spine
		for _, sx in { -1, 1 } do
			add("Intake", Vector3.new(0.2, bh * 0.5, bl * 0.25), CFrame.new(sx * (bw / 2 + 0.08), 0, -bl * 0.12), dark)
			add(
				"IntakeGlow",
				Vector3.new(0.06, bh * 0.3, 0.08),
				CFrame.new(sx * (bw / 2 + 0.2), 0, -bl * 0.25),
				accent,
				Enum.Material.Neon
			)
			add("PanelLine", Vector3.new(0.02, bh * 0.95, 0.05), CFrame.new(sx * (bw / 2 + 0.01), 0, bl * 0.2), dark)
		end
		add("Belly", Vector3.new(bw * 0.8, 0.12, bl * 0.85), CFrame.new(0, -bh / 2 - 0.05, 0), dark)
		add(
			"Spine",
			Vector3.new(0.1, 0.05, bl * 0.55),
			CFrame.new(0, bh / 2 + 0.02, bl * 0.18),
			accent,
			Enum.Material.Neon
		)
	end

	if silhouette == "Dart" then
		-- interceptor: long needle hull, small swept wings, canards, single fin
		body = add("Body", Vector3.new(1, 0.7, 5.6), CFrame.new(), def.color)
		nose(1, 0.7, 2.8, -4.2)
		canopy(0.75, 0.45, 1.8, 0.55, -1.2)
		wing(-1, 2.6, 2.6, 0.12, -1.8, -0.05, 1.3)
		wing(1, 2.6, 2.6, 0.12, 1.8, -0.05, 1.3)
		wing(-1, 0.9, 0.8, 0.08, -0.95, 0.05, -2.4, "CanardL")
		wing(1, 0.9, 0.8, 0.08, 0.95, 0.05, -2.4, "CanardR")
		fin("Fin", 1.2, 1.7, 0, 0.9, 2.1)
		engine = nacelle("Engine", 0.75, 1.6, 0, 0, 3.4)
		details(1, 0.7, 5.6)
	elseif silhouette == "Viper" then
		-- striker: wide hull, forward canards, swept main wings, twin canted fins, twin engines
		body = add("Body", Vector3.new(1.5, 0.85, 5), CFrame.new(), def.color)
		nose(1.5, 0.85, 2.4, -3.7)
		canopy(1, 0.55, 1.7, 0.66, -0.9)
		wing(-1, 3.2, 3, 0.16, -2.35, -0.1, 0.9)
		wing(1, 3.2, 3, 0.16, 2.35, -0.1, 0.9)
		wing(-1, 1.1, 1, 0.1, -1.3, 0.1, -2.2, "CanardL")
		wing(1, 1.1, 1, 0.1, 1.3, 0.1, -2.2, "CanardR")
		fin("Fin", 1.3, 1.6, -0.55, 1, 1.8, math.rad(15))
		fin("Fin2", 1.3, 1.6, 0.55, 1, 1.8, math.rad(-15))
		engine = nacelle("Engine", 0.7, 1.6, -0.42, -0.05, 3.2)
		nacelle("Engine2", 0.7, 1.6, 0.42, -0.05, 3.2)
		details(1.5, 0.85, 5)
	elseif silhouette == "Phantom" then
		-- stealth flying wing: flat faceted hull, huge deltas reaching the nose, no fin, flat exhausts
		body = add("Body", Vector3.new(1.9, 0.5, 5), CFrame.new(), def.color)
		nose(1.9, 0.5, 2.6, -3.8)
		local c = wedge(
			"Cockpit",
			Vector3.new(0.9, 0.35, 2),
			CFrame.new(0, 0.42, -1.4),
			Color3.fromRGB(120, 60, 200),
			Enum.Material.Glass
		)
		c.Transparency, c.Reflectance = 0.15, 0.4
		wing(-1, 4, 5.2, 0.14, -2.95, 0, 0.6)
		wing(1, 4, 5.2, 0.14, 2.95, 0, 0.6)
		engine = add("Engine", Vector3.new(1.5, 0.3, 0.1), CFrame.new(0, 0, 2.55), accent, Enum.Material.Neon)
		add("ExhaustHood", Vector3.new(1.7, 0.42, 0.6), CFrame.new(0, 0, 2.25), dark)
		details(1.9, 0.5, 5)
	elseif silhouette == "Nova" then
		-- heavy cruiser: armoured hull, stub wings carrying big engine pods, tall fin, triple exhaust
		body = add("Body", Vector3.new(2, 1.2, 5.6), CFrame.new(), def.color)
		nose(2, 1.2, 2.4, -4)
		canopy(1.2, 0.7, 1.8, 0.95, -1.1)
		wing(-1, 2.2, 2.6, 0.24, -2.1, 0, 0.7)
		wing(1, 2.2, 2.6, 0.24, 2.1, 0, 0.7)
		add(
			"PodL",
			Vector3.new(4.4, 1.05, 1.05),
			CFrame.new(-3.3, 0, 0.8) * CFrame.Angles(0, math.pi / 2, 0),
			def.color,
			Enum.Material.SmoothPlastic,
			Enum.PartType.Cylinder
		)
		add(
			"PodR",
			Vector3.new(4.4, 1.05, 1.05),
			CFrame.new(3.3, 0, 0.8) * CFrame.Angles(0, math.pi / 2, 0),
			def.color,
			Enum.Material.SmoothPlastic,
			Enum.PartType.Cylinder
		)
		nacelle("EngineL", 0.85, 0.8, -3.3, 0, 3.3)
		nacelle("EngineR", 0.85, 0.8, 3.3, 0, 3.3)
		fin("Fin", 1.6, 2, 0, 1.35, 2)
		engine = nacelle("Engine", 0.95, 1.2, 0, 0, 3.4)
		details(2, 1.2, 5.6)
	else
		-- Scout: the all-rounder: clean delta wings, single fin, one big engine
		body = add("Body", Vector3.new(1.5, 0.9, 5), CFrame.new(), def.color)
		nose(1.5, 0.9, 2.2, -3.6)
		canopy(1, 0.6, 1.8, 0.75, -0.8)
		wing(-1, 3, 3, 0.16, -2.25, -0.1, 0.9)
		wing(1, 3, 3, 0.16, 2.25, -0.1, 0.9)
		fin("Fin", 1.3, 1.8, 0, 1.05, 1.7)
		engine = nacelle("Engine", 0.95, 1.4, 0, 0, 3.2)
		details(1.5, 0.9, 5)
	end
	-- a white racing stripe down the top of the hull (charcoal on white or pale hulls)
	if body then
		local offset = body:GetAttribute("Offset") :: CFrame
		local stripeColor = if def.color.R + def.color.G + def.color.B > 2.4
			then Config.Palette.charcoal
			else Config.Palette.white
		add(
			"RacingStripe",
			Vector3.new(body.Size.X * 0.24, 0.05, body.Size.Z * 0.92),
			offset * CFrame.new(0, body.Size.Y / 2 + 0.03, 0),
			stripeColor
		)
	end
	-- a glossy finish on the hull (paint jobs set their own finish below)
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") and p.Color == def.color then
			p.Reflectance = 0.12
		end
	end
	-- paint finish on the body-coloured parts: smooth and reflective (clean, not textured)
	if paint.color then
		local finish = Config.PaintFinishes[paint.finish or "gloss"]
		for _, p in model:GetChildren() do
			if p:IsA("BasePart") and p.Color == def.color then
				p.Material = finish.material
				p.Reflectance = finish.reflectance
			end
		end
	end
	-- decoration, laid out from the ship's own parts
	-- def.decor: one id or a comma list ("Stripes,Flames"); several decorations can be combined
	local decors = {}
	for _, id in string.split(def.decor or "", ",") do
		decors[id] = true
	end
	local bs = body.Size
	local top = bs.Y / 2
	local darkTrim = Color3.fromRGB(30, 30, 38)
	if decors.Stripes then
		for _, sx in { -1, 1 } do
			add(
				"DecoStripe",
				Vector3.new(0.18, 0.06, bs.Z * 0.95),
				CFrame.new(sx * bs.X * 0.22, top + 0.03, 0),
				def.glow,
				Enum.Material.Neon
			)
		end
	end
	if decors.Antennas then
		for _, sx in { -1, 1 } do
			add("DecoAntenna", Vector3.new(0.08, 1.4, 0.08), CFrame.new(sx * 0.35, top + 0.7, bs.Z * 0.2), darkTrim)
			add(
				"DecoAntennaTip",
				Vector3.new(0.22, 0.22, 0.22),
				CFrame.new(sx * 0.35, top + 1.45, bs.Z * 0.2),
				def.glow,
				Enum.Material.Neon
			)
		end
	end
	if decors.Spoiler then
		add(
			"DecoSpoiler",
			Vector3.new(bs.X * 2, 0.15, 0.9),
			CFrame.new(0, top + 0.9, bs.Z / 2 - 0.4),
			def.color,
			Enum.Material.Metal
		)
		for _, sx in { -1, 1 } do
			add(
				"DecoStrut",
				Vector3.new(0.15, 0.85, 0.15),
				CFrame.new(sx * bs.X * 0.5, top + 0.45, bs.Z / 2 - 0.4),
				darkTrim
			)
		end
	end
	if decors.WingLights then
		-- red on the left wingtip, green on the right, like a real aircraft
		for side, color in { WingL = Color3.fromRGB(255, 50, 50), WingR = Color3.fromRGB(60, 255, 90) } do
			local wingPart = model:FindFirstChild(side) :: BasePart?
			if wingPart then
				local sx = if side == "WingL" then -1 else 1
				local tip = wingPart:GetAttribute("Tip")
					or (wingPart:GetAttribute("Offset") :: CFrame) * CFrame.new(sx * wingPart.Size.X / 2, 0, 0)
				local lamp = add("DecoLight", Vector3.new(0.4, 0.4, 0.4), tip, color, Enum.Material.Neon)
				local glow = Instance.new("PointLight")
				glow.Color, glow.Range, glow.Brightness = color, 6, 2
				glow.Parent = lamp
			end
		end
	end
	if decors.Halo then
		local cockpit = model:FindFirstChild("Cockpit") :: BasePart?
		local center = if cockpit then (cockpit:GetAttribute("Offset") :: CFrame).Position else Vector3.zero
		for i = 1, 12 do
			local a = i / 12 * math.pi * 2
			add(
				"DecoHalo",
				Vector3.new(0.3, 0.12, 0.3),
				CFrame.new(center + Vector3.new(math.cos(a) * 1.3, 1.5, math.sin(a) * 1.3)),
				Color3.fromRGB(255, 235, 140),
				Enum.Material.Neon
			)
		end
	end
	-- modular parts (hangar BUILD tab): def.build = JSON string or list of { k, x, y, z, r, c }
	local build = if Config.MenuMode then nil else def.build -- (menu mode: the BUILD tab is gone)
	if typeof(build) == "string" then
		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, build)
		build = if ok then decoded else nil
	end
	local thrusters = {}
	for i, b in (if typeof(build) == "table" then build else {}) do
		local kind = Config.buildPart(b.k)
		if kind then
			local cf = CFrame.new(b.x or 0, b.y or 0, b.z or 0) * CFrame.Angles(0, (b.r or 0) * math.pi / 2, 0)
			local color = kind.fixedColor or Config.BuildColors[b.c or 1] or Color3.new(1, 1, 1)
			local shape = if kind.shape == "Ball" then Enum.PartType.Ball else nil
			local piece = add("Build_" .. kind.id, kind.size, cf, color, (Enum.Material :: any)[kind.material], shape)
			piece:SetAttribute("BuildIndex", i)
			if kind.thruster then
				-- nozzle glow at the back (+Z) of the thruster
				local nozzle = add(
					"Build_Nozzle",
					Vector3.new(kind.size.X * 0.7, kind.size.Y * 0.7, 0.1),
					cf * CFrame.new(0, 0, kind.size.Z / 2 + 0.05),
					def.glow,
					Enum.Material.Neon
				)
				nozzle:SetAttribute("BuildIndex", i)
				table.insert(thrusters, nozzle)
			elseif kind.seat then
				-- seat back
				local back = add(
					"Build_SeatBack",
					Vector3.new(0.8, 0.9, 0.15),
					cf * CFrame.new(0, 0.5, 0.35),
					color,
					Enum.Material.Fabric
				)
				back:SetAttribute("BuildIndex", i)
			end
		end
	end
	local light = Instance.new("PointLight")
	light.Color = def.glow
	light.Range = 12
	light.Brightness = 3
	light.Parent = engine
	local trail = Instance.new("ParticleEmitter")
	-- engine trail: the equipped trail colours (gradient), or the ship's glow
	local trailDef = Config.trail(def.trail)
	if trailDef.colors then
		local keys = {}
		for i, color in trailDef.colors do
			table.insert(keys, ColorSequenceKeypoint.new((i - 1) / math.max(1, #trailDef.colors - 1), color))
		end
		trail.Color = ColorSequence.new(keys)
		trail.Lifetime = NumberRange.new(0.3, 0.45)
		trail.Rate = 200
	else
		trail.Color = ColorSequence.new(def.glow)
	end
	trail.LightEmission = 1
	trail.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 0) })
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.Lifetime = NumberRange.new(0.15, 0.25)
	trail.Rate = 120
	trail.Speed = NumberRange.new(0)
	trail.EmissionDirection = Enum.NormalId.Back
	trail.Parent = engine
	-- thruster flames: a short white-hot core and a longer coloured plume, plus heat sparks; the
	-- run makes them flare while boosting (attribute "Boost" on the model, see FlightController)
	local function thrusterFx(nozzle: BasePart, scale: number)
		local core = Instance.new("ParticleEmitter")
		core.Name = "ThrustCore"
		core.Color = ColorSequence.new(Color3.new(1, 1, 1), def.glow)
		core.LightEmission = 1
		core.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7 * scale), NumberSequenceKeypoint.new(1, 0) })
		core.Transparency = NumberSequence.new(0, 0.6)
		core.Lifetime = NumberRange.new(0.06, 0.1)
		core.Rate = 160
		core.Speed = NumberRange.new(12, 16)
		core.EmissionDirection = Enum.NormalId.Back
		core.LockedToPart = true
		core.Parent = nozzle
		local plume = Instance.new("ParticleEmitter")
		plume.Name = "ThrustPlume"
		plume.Color = ColorSequence.new(def.glow, def.glow:Lerp(Color3.fromRGB(255, 80, 40), 0.5))
		plume.LightEmission = 0.8
		plume.Size =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9 * scale), NumberSequenceKeypoint.new(1, 0.1) })
		plume.Transparency = NumberSequence.new(0.3, 1)
		plume.Lifetime = NumberRange.new(0.12, 0.2)
		plume.Rate = 90
		plume.Speed = NumberRange.new(10, 14)
		plume.SpreadAngle = Vector2.new(6, 6)
		plume.EmissionDirection = Enum.NormalId.Back
		plume.LockedToPart = true
		plume.Parent = nozzle
		local sparks = Instance.new("ParticleEmitter")
		sparks.Name = "ThrustSparks"
		sparks.Color = ColorSequence.new(Color3.fromRGB(255, 220, 140))
		sparks.LightEmission = 1
		sparks.Size = NumberSequence.new(0.12 * scale, 0)
		sparks.Lifetime = NumberRange.new(0.2, 0.4)
		sparks.Rate = 0
		sparks.Speed = NumberRange.new(14, 24)
		sparks.SpreadAngle = Vector2.new(20, 20)
		sparks.EmissionDirection = Enum.NormalId.Back
		sparks.Parent = nozzle
	end
	thrusterFx(engine, math.max(engine.Size.X, engine.Size.Y))
	for _, side in { "EngineL", "EngineR" } do
		local extra = model:FindFirstChild(side) :: BasePart?
		if extra then
			thrusterFx(extra, math.max(extra.Size.X, extra.Size.Y))
		end
	end
	for _, nozzle in thrusters do
		local jet = trail:Clone()
		jet.Parent = nozzle
		thrusterFx(nozzle, math.max(nozzle.Size.X, nozzle.Size.Y))
	end
	-- brand decals (holographic sponsors) on both sides of the hull
	for id in decors do
		local brand = string.sub(id, 1, 6) == "Decal_" and Ads.brand(string.sub(id, 7))
		if brand then
			for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
				local gui = Instance.new("SurfaceGui")
				gui.Face = face
				gui.CanvasSize = Vector2.new(500, 100)
				gui.LightInfluence = 0.3
				gui.Parent = body
				local label = Instance.new("TextLabel")
				label.Size = UDim2.fromScale(1, 1)
				label.BackgroundTransparency = 1
				label.Font = Enum.Font.GothamBlack
				label.TextScaled = true
				label.TextColor3 = brand.color
				label.TextStrokeTransparency = 0.3
				label.Text = brand.name
				label.Parent = gui
			end
		end
	end
	if decors.Flames then
		local flames = Instance.new("ParticleEmitter")
		flames.Color = ColorSequence.new(Color3.fromRGB(255, 230, 90), Color3.fromRGB(255, 60, 20))
		flames.LightEmission = 1
		flames.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 0) })
		flames.Transparency = NumberSequence.new(0.1, 1)
		flames.Lifetime = NumberRange.new(0.25, 0.4)
		flames.Rate = 160
		flames.Speed = NumberRange.new(6, 10)
		flames.SpreadAngle = Vector2.new(12, 12)
		flames.EmissionDirection = Enum.NormalId.Back
		flames.Parent = engine
	end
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

-- Wingtip trails (ART_DIRECTION.md): white streaks off the two outermost parts, cyan and longer
-- while boosting (FlightController.setTrails)
local function addTrails(model: Model)
	local left, right, minX, maxX = nil, nil, math.huge, -math.huge
	for _, p in model:GetChildren() do
		local offset = p:GetAttribute("Offset")
		if p:IsA("BasePart") and offset and p.Transparency < 1 then
			local half = p.Size.Magnitude / 2
			if offset.X - half < minX then
				left, minX = p, offset.X - half
			end
			if offset.X + half > maxX then
				right, maxX = p, offset.X + half
			end
		end
	end
	for _, side in { { left, minX }, { right, maxX } } do
		local p = side[1] :: BasePart?
		if p then
			local offset = p:GetAttribute("Offset") :: CFrame
			local tip = offset:PointToObjectSpace(Vector3.new(side[2] * 0.95, offset.Y, offset.Z))
			local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
			a0.Position, a1.Position = tip + Vector3.new(0, 0.12, 0), tip - Vector3.new(0, 0.12, 0)
			a0.Parent, a1.Parent = p, p
			local trail = Instance.new("Trail")
			trail.Name = "WingTrail"
			trail.Attachment0, trail.Attachment1 = a0, a1
			trail.Color = ColorSequence.new(Config.Palette.white)
			trail.Transparency = NumberSequence.new(0.2, 1)
			-- short: the chase camera sits 14 studs behind, a long trail would sweep past the lens
			trail.Lifetime = 0.06
			trail.WidthScale = NumberSequence.new(1, 0)
			trail.LightEmission = 0.6
			trail.FaceCamera = true
			trail.Parent = p
		end
	end
end

local function setTrails(model: Model, boosting: boolean)
	for _, d in model:GetDescendants() do
		if d:IsA("Trail") and d.Name == "WingTrail" then
			d.Color = ColorSequence.new(if boosting then Config.Palette.cyan else Config.Palette.white)
			d.Lifetime = if boosting then 0.075 else 0.06
		end
	end
end

function FlightController:IsRunning(): boolean
	return running
end

-- Start a run with the given ship id. Ends by firing Ended with the result.
-- opts (races): seed = same asteroid field for everyone, galaxy = the sky, circuit = the race's
-- circuit (finish line at its length; the other racers fly as ghost ships).
function FlightController:Run(
	shipId: string,
	modeId: string?,
	opts: {
		seed: number?,
		galaxy: string?,
		circuit: string?,
		teams: { any }?,
		team: number?,
		racers: { any }?,
	}?
)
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
	def.trail = player:GetAttribute("Trail")
	def.paint = player:GetAttribute("Paint")
	def.decor = player:GetAttribute("Decor")
	def.build = player:GetAttribute("Build")
	local camera = workspace.CurrentCamera
	local folder = Instance.new("Folder")
	folder.Name = "Run"
	folder.Parent = workspace
	local ship = FlightController.buildShip(def, folder)
	addTrails(ship)
	local sfx = {
		engine = sound("engine", folder, 0.35, true),
		whoosh = sound("whoosh", folder, 0.6),
		crystal = sound("crystal", folder, 0.5),
		powerup = sound("powerup", folder, 0.6),
		boom = sound("boom", folder, 0.3), -- was 0.9: drowned the music (0.35)
		cheer = sound("crowdCheer", folder, 0), -- short cheer bursts on close dodges
		crowd = sound("crowdCheer", folder, 0, true), -- swells as you fly past the grandstands
		gasp = sound("crowdGasp", folder, 0.4),
		roar = sound("crowdCheer", folder, 0.5), -- one-shot at the finish line / podium
	}
	sfx.engine:Play()
	sfx.crowd:Play()
	FlightController.CrowdEvent.Event:Connect(function(kind: string)
		if kind == "gasp" and sfx.gasp.Parent then
			sfx.gasp.TimePosition = 0
			sfx.gasp:Play()
		end
	end)

	-- Freeze the character in the lobby while flying
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.Anchored = true
	end

	local savedFog = { Lighting.FogStart, Lighting.FogEnd, Lighting.FogColor }
	-- the chosen galaxy's skybox for this run (Atmosphere.race sets it; the lobby sky comes back after)
	local galaxy = Config.galaxy(opts and opts.galaxy or player:GetAttribute("Galaxy"))
	local rockStyle = Config.asteroidStyle(player:GetAttribute("RockStyle")) -- (SHOP > ASTEROIDS)
	Lighting.FogStart = R.viewDistance * 0.45
	Lighting.FogEnd = R.viewDistance
	-- sky + fog in the galaxy's horizon colour; a race circuit brings its own sky, fog and grade
	Atmosphere.race(galaxy.id, R.viewDistance, opts and opts.circuit and Config.circuit(opts.circuit) or nil)
	camera.CameraType = Enum.CameraType.Scriptable

	local fov = 70 -- eased toward the speed-based target
	local wasAtWall = false -- tube wall touch feedback
	-- route forks: the route you took (0 = main line) and its tube's current centre offset
	local routeKey: string? = nil
	local routeSide = 0
	local routeCx, routeCy = 0, 0
	-- Permanent upgrades
	local function up(id: string): number
		return player:GetAttribute("Up_" .. id) or 0
	end
	local circuit = if opts and opts.circuit then Config.circuit(opts.circuit) else nil
	-- track space -> world (Track.luau): x right, y up, z = distance flown along the circuit.
	-- Races fly closed loops over laps; other runs fly a straight line.
	local track = Track.get(circuit)
	local function F(a: number, b: number, c: number): CFrame
		return track:frame(c) * CFrame.new(a, b, 0)
	end
	local function W(a: number, b: number, c: number): Vector3
		return F(a, b, c).Position
	end
	-- Route forks (races, Config.Run.splits): where the track divides into two separate routes.
	-- splitAt returns nil outside a fork; else its key, start/end (absolute track distance), how
	-- far into it sz is, and each route's offset from the main line (bx sideways, by up/down):
	-- they open up over the first 30%, stay apart, then merge back over the last 30%.
	local function smooth01(a: number, b: number, t: number): number
		local k = math.clamp((t - a) / (b - a), 0, 1)
		return k * k * (3 - 2 * k)
	end
	-- a fork's length on this circuit: at most 30% of a lap, so the two forks never overlap and never
	-- run past the lap line (short laps would otherwise switch route mid-fork: the ship "teleports")
	local function splitLength(sp): number
		return math.min(sp.length, track.lapLength * 0.3)
	end
	local function splitAt(sz: number)
		if not circuit or R.singlePath then
			return nil -- (one path: forks are only decoration, see buildDecor)
		end
		local lap = track.lapLength
		local s = sz % lap
		for i, sp in R.splits do
			local s0 = sp.at * lap
			local length = splitLength(sp)
			if s >= s0 and s <= s0 + length then
				local along = s - s0
				local k = along / length
				local bump = smooth01(0, 0.3, k) * (1 - smooth01(0.7, 1, k))
				return {
					plateau = smooth01(0.22, 0.38, k) * (1 - smooth01(0.62, 0.78, k)), -- (fully apart)
					index = i,
					key = `{math.floor(sz / lap)}:{i}`,
					from = sz - along,
					to = sz - along + length,
					along = along,
					k = k,
					bx = R.splitSpreadX * bump,
					by = R.splitSpreadY * bump,
				}
			end
		end
		return nil
	end
	-- a route's offset inside a fork: apart from the main line, and while fully apart each route
	-- wanders its own way (BOOST climbs and dips like a roller coaster, SAFE swings in long curves),
	-- so it feels like a path of its own
	local function routeOffset(sp, side: number): (number, number)
		local ox, oy = side * sp.bx, side * sp.by
		local w = sp.plateau * R.splitWeave
		if side > 0 then
			oy += math.sin(sp.along / 120) * w
			ox += math.sin(sp.along / 230) * w * 0.4
		else
			ox -= math.sin(sp.along / 150) * w
		end
		return ox, oy
	end
	-- the centre of a route at sz: side -1 = SAFE (left, low), +1 = BOOST (right, high), 0 = main
	local function routeCentre(sz: number, side: number): (number, number)
		local sp = if side ~= 0 then splitAt(sz) else nil
		if not sp then
			return 0, 0
		end
		return routeOffset(sp, side)
	end
	-- the centres of every tube at sz (one, or two inside a fork)
	local function tubeCentres(sz: number): { { number } }
		local sp = splitAt(sz)
		if sp and sp.bx > 0.5 then
			local ax, ay = routeOffset(sp, -1)
			local bx, by = routeOffset(sp, 1)
			return { { ax, ay }, { bx, by } }
		end
		return { { 0, 0 } }
	end
	-- no head start in races (everyone starts on the same line)
	local headStart = if circuit then 0 else up("HeadStart") * Config.HeadStartPerLevel
	-- Studio test switch: DevStartDistance starts the run further (never in live games)
	if RunService:IsStudio() and player:GetAttribute("DevStartDistance") then
		headStart = player:GetAttribute("DevStartDistance")
	end
	-- personal best for this mode: a glowing finish line in the field, "NEW RECORD!" when passed
	local bestDistance = if circuit then 0 else player:GetAttribute("Best_" .. mode.id) or 0
	local recordBeaten = bestDistance <= 0
	local recordLine: BasePart? = nil
	local powerupSeconds = R.powerupSeconds + up("Duration")
	local magnetRange = 30 + up("Magnet") * 8
	-- Studio test switch: the player attribute DevMagnet keeps the magnet on (never in live games)
	local devMagnet = RunService:IsStudio() and player:GetAttribute("DevMagnet") == true
	-- Studio test switch: DevGod = invincible (rocks and lasers are smashed instead of killing you)
	local function devGod(): boolean
		return RunService:IsStudio() and player:GetAttribute("DevGod") == true
	end
	local z = headStart -- distance flown (ship at origin + (x, y, -z))
	local powerupsTaken = 0
	local comets = {} -- rocks that move across the field
	local rings = {}
	local burstUntil = 0 -- speed burst after a ring
	-- race items: the hub (slot + shots), the rows of blue rings still to build, our spin-out
	local race = {
		items = nil :: any,
		rows = if circuit then Config.itemRows(circuit) else {},
		rowsAll = if circuit then Config.itemRows(circuit) else nil,
		ghostUntil = 0, -- after a crash or a hit: a slow ghost until then
	}
	local boostAuraUntil = 0 -- golden aura while the ring burst makes you invulnerable
	local lastBoosting = false
	local holes = {}
	local gates = {}
	local giants = {} -- huge meteorites crossing the field, smashing the rocks in their way
	local roll = 0 -- ship roll (Q / E); the camera rolls with it and steering follows the view
	local x, y = 0, 0
	local vx, vy = 0, 0
	local speed = def.speed
	local shields = def.shields + up("Shield") + (if player:GetAttribute("Pass_VIP") then 1 else 0)
	local invulnerableUntil = 0
	local crystals, nearMissCredits, combo, bestCombo = 0, 0, 0, 0
	local bonusCredits = 0 -- extra from boosting and Double (sent with nearMissCredits)
	local active = {} -- [powerupId] = expires at (os.clock)
	-- Studio test switch: DevPowerup = "Phase" (etc.) starts the run with that power-up active
	local devPowerup = RunService:IsStudio() and player:GetAttribute("DevPowerup")
	if typeof(devPowerup) == "string" and Config.Powerups[devPowerup] then
		active[devPowerup] = os.clock() + 15
	end
	local powerups = {}
	local rocks = {} -- { part, radius, z, x, y, passed }
	local gems = {}
	local dust = {}
	local zoneIndex = 0
	local rng = Random.new()
	local started = os.clock()
	local lastMouse = UserInputService:GetMouseLocation()
	-- The cursor starts where the PLAY button was (below the centre of the screen); steering from
	-- it straight away made the ship sink at launch. Ignore the mouse until the player moves it.
	local useMouse = false

	-- where a distance sits on the difficulty curve: a circuit maps its length onto its biomes
	local function fieldZ(dist: number): number
		return if circuit then Config.circuitFieldZ(circuit, dist) else dist
	end
	local function zoneFor(dist: number)
		return math.floor(fieldZ(dist) / R.zoneLength) % #Config.Zones + 1
	end

	-- Infinite asteroid field: space is cut into cells (cellSize x cellSize x slab). Cells around
	-- the ship and ahead of it are filled (each cell's content comes from its own seed, so flying
	-- back gives the same rocks) and cells left behind or far to the side are cleared.
	local C = R.cellSize
	local runSeed = opts and opts.seed or rng:NextInteger(1, 1e6)
	local cells = {} -- [key] = { cx, cy, cz, entries }
	-- rocks per cell = rocks per (old) row scaled by the cell's share of that row's area
	local areaShare = (C * C) / (R.halfWidth * 2 * R.halfHeight * 2)

	-- Remove an entry's parts (rocks can be made of several lumps)
	local function kill(entry)
		entry.part:Destroy()
		if entry.lumps then
			for _, lump in entry.lumps do
				lump.part:Destroy()
			end
		end
	end

	local spinning = {} -- rocks that rotate in place
	local squishy = {} -- Candy rocks that wobble (asteroid style)

	local function spawnCell(cx: number, cy: number, cz: number)
		local key = `{cx},{cy},{cz}`
		local entries = {}
		cells[key] = { cx = cx, cy = cy, cz = cz, entries = entries }
		local rowZ = cz * R.slab
		if rowZ < R.launchZone + headStart then
			return -- clear launch zone
		end
		local cellRng = Random.new(bit32.bxor(runSeed, cx * 73856093, cy * 19349663, cz * 83492791))
		local zone = Config.Zones[zoneFor(rowZ)]
		-- gentle start: density ramps from 40% to 100% over the first rampLength studs
		local diff = Config.difficulty(fieldZ(rowZ), mode.calm)
		local perRow = math.min(R.maxRocks, diff.rocks * mode.rocks)
		local count = math.floor(perRow * areaShare + cellRng:NextNumber())
		local x0, y0 = cx * C, cy * C
		if splitAt(rowZ) and y0 + C / 2 > 0 then
			count = math.floor(count * (1 + R.splitBoostExtra) + 0.5) -- the BOOST route (high) is busier
		end
		-- one asteroid (random shape) at (rx, ry, rz) in run space
		local function makeRock(rx: number, ry: number, rz: number, radius: number)
			for _, itemZ in race.rowsAll or {} do
				if math.abs(rz - itemZ) < 35 then
					return -- (clear space around the blue rings)
				end
			end
			-- route fork: rocks only in the two route tubes (the gap between them stays clear), sparse
			-- on the SAFE route
			local split = splitAt(rz)
			if split and split.bx > 0.5 then
				local side = 0
				for _, sd in { -1, 1 } do
					local ox, oy = routeOffset(split, sd)
					if math.abs(rx - ox) <= R.tubeX + 20 and math.abs(ry - oy) <= R.tubeY + 20 then
						side = sd
					end
				end
				if side == 0 or (side < 0 and cellRng:NextNumber() > R.splitSafeKeep) then
					return
				end
			end
			-- Shapes: round boulders, tumbling blocks, flat slabs and lumpy clusters
			-- palette rock tint, lit or shadowed a little per rock (flat low-poly, ART_DIRECTION.md)
			local shade = cellRng:NextNumber(-1, 1)
			-- asteroid style (SHOP): Classic = the zone's colour, else the style's colour / material
			local baseColor = rockStyle.color or zone.rock
			local color = if shade > 0
				then baseColor:Lerp(Config.Palette.white, shade * 0.18)
				else baseColor:Lerp(Config.Palette.charcoal, -shade * 0.3)
			local center = W(rx, ry, rz)
			local rot = CFrame.Angles(
				cellRng:NextNumber(0, math.pi * 2),
				cellRng:NextNumber(0, math.pi * 2),
				cellRng:NextNumber(0, math.pi * 2)
			)
			local d = radius * 2
			local kind = cellRng:NextNumber()
			local rock = part({
				Name = "Rock",
				Color = color,
				Material = rockStyle.material or Enum.Material.SmoothPlastic,
				Parent = folder,
			})
			rock:SetAttribute("StyleKeep", true) -- (already a palette tint; keep the per-rock shade)
			RockFx.surface(rock, rockStyle)
			-- Low-poly shapes (ART_DIRECTION.md: flat-shaded, faceted, no round balls): a block with a
			-- second block rotated through it reads as a cut gem; slabs; and faceted clusters
			local lumps = nil
			local function facet(size: Vector3, offset: CFrame, tone: number, glow: boolean?)
				local glowing = glow == true and rockStyle.glow ~= nil
				local lump = part({
					Name = "Rock",
					Size = size,
					Color = if glowing
						then rockStyle.glow
						else color:Lerp(
							if tone > 0 then Config.Palette.white else Config.Palette.charcoal,
							math.abs(tone)
						),
					Material = if glowing
						then Enum.Material.Neon
						else rockStyle.material or Enum.Material.SmoothPlastic,
					Parent = folder,
				})
				lump:SetAttribute("StyleKeep", true)
				if not glowing then
					RockFx.surface(lump, rockStyle)
				end
				lumps = lumps or {}
				table.insert(lumps, { part = lump, offset = offset })
			end
			if kind < 0.45 then
				-- faceted boulder: a cube and a second cube turned 45 degrees on two axes
				rock.Size = Vector3.one * d * 0.74
				facet(
					Vector3.new(d * 0.7, d * 0.62, d * 0.7),
					CFrame.Angles(math.rad(45), math.rad(45), 0),
					cellRng:NextNumber(-0.12, 0.12)
				)
			elseif kind < 0.7 then
				rock.Size = Vector3.new(
					d * cellRng:NextNumber(0.7, 1),
					d * cellRng:NextNumber(0.6, 0.95),
					d * cellRng:NextNumber(0.7, 1)
				)
				if rockStyle.glow then
					-- a glowing seam through the block (Magma cracks, Crystal core...)
					facet(
						Vector3.new(rock.Size.X * 1.04, d * 0.07, rock.Size.Z * 1.04),
						CFrame.Angles(0, 0, math.rad(cellRng:NextNumber(-20, 20))),
						0,
						true
					)
				end
			elseif kind < 0.82 then
				-- flat slab with a bevelled turn
				rock.Size = Vector3.new(d, d * 0.4, d * 0.8)
				facet(Vector3.new(d * 0.8, d * 0.38, d * 0.8), CFrame.Angles(0, math.rad(45), 0), -0.1)
			else
				-- faceted cluster: a turned cube with two smaller turned cubes stuck to it
				rock.Size = Vector3.one * d * 0.6
				for k = 1, 2 do
					facet(
						Vector3.one * d * cellRng:NextNumber(0.38, 0.5),
						CFrame.new(cellRng:NextUnitVector() * d * 0.3)
							* CFrame.Angles(cellRng:NextNumber(0, 6), cellRng:NextNumber(0, 6), 0),
						if k == 1 then 0.1 else -0.12,
						k == 2 -- (styles with a glow: the small cube glows)
					)
				end
			end
			local entry = {
				part = rock,
				lumps = lumps,
				radius = radius * 0.92,
				x = rx,
				y = ry,
				z = rz,
				passed = false,
				center = center,
				rot = rot,
			}
			local function place()
				rock.CFrame = CFrame.new(center) * entry.rot
				if lumps then
					for _, lump in lumps do
						lump.part.CFrame = CFrame.new(center) * entry.rot * lump.offset
					end
				end
			end
			-- Candy: the rock squishes like jelly (sizes and offsets scaled around its centre)
			if rockStyle.fx == "candy" then
				local base = rock.Size
				if lumps then
					for _, lump in lumps do
						lump.size = lump.part.Size
					end
				end
				entry.phase = cellRng:NextNumber(0, math.pi * 2)
				place = function()
					local k = RockFx.squish(os.clock(), entry.phase)
					rock.Size = base * k
					rock.CFrame = CFrame.new(center) * entry.rot
					if lumps then
						for _, lump in lumps do
							lump.part.Size = lump.size * k
							local o = lump.offset
							lump.part.CFrame = CFrame.new(center)
								* entry.rot
								* (CFrame.new(o.Position * k) * o.Rotation)
						end
					end
				end
				table.insert(squishy, entry)
			end
			RockFx.decorate(rock, rockStyle, d)
			place()
			entry.place = place
			if cellRng:NextNumber() < R.spinChance then
				entry.spin = CFrame.fromAxisAngle(cellRng:NextUnitVector(), cellRng:NextNumber(0.4, 1.6))
				table.insert(spinning, entry)
			end
			table.insert(rocks, entry)
			table.insert(entries, entry)
		end
		for _ = 1, count do
			local radius = cellRng:NextNumber(R.rockSize[1], R.rockSize[2]) / 2
			local rx = x0 + cellRng:NextNumber(0, C)
			local ry = y0 + cellRng:NextNumber(0, C)
			local rz = rowZ + cellRng:NextNumber(0, R.slab)
			makeRock(rx, ry, rz, radius)
		end
		-- Patterns (harder biomes): a wall of rocks with one hole to thread, and pillars of rocks
		-- across the cell's whole height that force a sidestep
		if cellRng:NextNumber() < diff.walls then
			local wz = rowZ + cellRng:NextNumber(0, R.slab)
			local gx = x0 + cellRng:NextNumber(R.wallGap + 2, C - R.wallGap - 2)
			local gy = y0 + cellRng:NextNumber(R.wallGap + 2, C - R.wallGap - 2)
			for wx = x0 + R.wallSpacing / 2, x0 + C, R.wallSpacing do
				for wy = y0 + R.wallSpacing / 2, y0 + C, R.wallSpacing do
					if Vector2.new(wx - gx, wy - gy).Magnitude > R.wallGap then
						makeRock(wx, wy, wz + cellRng:NextNumber(-1, 1), R.wallSpacing * cellRng:NextNumber(0.42, 0.5))
					end
				end
			end
		end
		if cellRng:NextNumber() < diff.pillars then
			local px = x0 + cellRng:NextNumber(0, C)
			local pz = rowZ + cellRng:NextNumber(0, R.slab)
			for py = y0 + R.pillarSpacing / 2, y0 + C, R.pillarSpacing do
				makeRock(px + cellRng:NextNumber(-1, 1), py, pz, R.pillarSpacing * cellRng:NextNumber(0.5, 0.6))
			end
		end
		if cellRng:NextNumber() < R.crystalChance * areaShare then
			local gx, gy = x0 + cellRng:NextNumber(0, C), y0 + cellRng:NextNumber(0, C)
			local gem = part({
				Name = "Crystal",
				Size = Vector3.new(1.6, 1.6, 1.6),
				CFrame = F(gx, gy, rowZ) * CFrame.Angles(0.6, 0.6, 0),
				Color = Config.Palette.orange,
				Material = Enum.Material.Neon,
				Parent = folder,
			})
			gem:SetAttribute("StyleReward", true) -- crystals are currency: always orange
			local entry = { part = gem, x = gx, y = gy, z = rowZ }
			table.insert(gems, entry)
			table.insert(entries, entry)
		end
		if rowZ > 300 and cellRng:NextNumber() < R.powerupChance * areaShare then
			local ids = { "Magnet", "Bubble", "Double", "Phase" }
			local id = ids[cellRng:NextInteger(1, #ids)]
			local px, py = x0 + cellRng:NextNumber(0, C), y0 + cellRng:NextNumber(0, C)
			local orb = part({
				Name = "Powerup",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(3, 3, 3),
				Position = W(px, py, rowZ),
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
		-- comet: a fiery rock drifting across the field
		if cellRng:NextNumber() < diff.comets * areaShare then
			local r = cellRng:NextNumber(2.5, 4)
			local cx0, cy0 = x0 + cellRng:NextNumber(0, C), y0 + cellRng:NextNumber(0, C)
			local comet = part({
				Name = "Rock",
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * r * 2,
				Color = Color3.fromRGB(255, 120, 40),
				Material = Enum.Material.Neon,
				Position = W(cx0, cy0, rowZ),
				Parent = folder,
			})
			local tail = Instance.new("ParticleEmitter")
			tail.Color = ColorSequence.new(Color3.fromRGB(255, 220, 120), Color3.fromRGB(255, 60, 20))
			tail.LightEmission = 1
			tail.Size = NumberSequence.new(r * 1.4, 0)
			tail.Transparency = NumberSequence.new(0.1, 1)
			tail.Lifetime = NumberRange.new(0.5, 0.8)
			tail.Rate = 60
			tail.Speed = NumberRange.new(0)
			tail.Parent = comet
			local dir = cellRng:NextUnitVector()
			local speedC = cellRng:NextNumber(R.cometSpeed[1], R.cometSpeed[2])
			local entry = {
				part = comet,
				radius = r * 0.95,
				x = cx0,
				y = cy0,
				z = rowZ,
				passed = false,
				center = comet.Position,
				rot = CFrame.new(),
				place = function() end,
				vx = dir.X * speedC,
				vy = dir.Y * speedC,
			}
			table.insert(rocks, entry)
			table.insert(comets, entry)
			table.insert(entries, entry)
		end
		-- giant meteorite: a huge rock crossing the field fast, smashing smaller rocks on its way
		if cellRng:NextNumber() < diff.giants * areaShare then
			local r = cellRng:NextNumber(R.giantRadius[1], R.giantRadius[2])
			local side = if cellRng:NextNumber() < 0.5 then -1 else 1
			local gx = x0 + C / 2 - side * R.giantStartOffset
			local gy = y0 + cellRng:NextNumber(0, C)
			local giant = part({
				Name = "Rock",
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * r * 2,
				Position = W(gx, gy, rowZ),
				Color = Color3.fromRGB(120, 70, 50),
				Material = Enum.Material.CrackedLava,
				Parent = folder,
			})
			local smashDust = Instance.new("ParticleEmitter")
			smashDust.Color = ColorSequence.new(Color3.fromRGB(150, 130, 110))
			smashDust.Size = NumberSequence.new(3, 10)
			smashDust.Transparency = NumberSequence.new(0.2, 1)
			smashDust.Lifetime = NumberRange.new(0.8, 1.4)
			smashDust.Speed = NumberRange.new(10, 25)
			smashDust.SpreadAngle = Vector2.new(180, 180)
			smashDust.Rate = 0
			smashDust.Parent = giant
			local entry = {
				part = giant,
				radius = r * 0.95,
				x = gx,
				y = gy,
				z = rowZ,
				passed = false,
				center = giant.Position,
				rot = CFrame.new(),
				place = function() end,
				vx = side * cellRng:NextNumber(R.giantSpeed[1], R.giantSpeed[2]),
				vy = cellRng:NextNumber(-6, 6),
				dust = smashDust,
			}
			table.insert(rocks, entry)
			table.insert(giants, entry)
			table.insert(entries, entry)
		end
		-- black hole: a deadly core that pulls the ship sideways when close
		if cellRng:NextNumber() < diff.holes * areaShare then
			local hx, hy = x0 + cellRng:NextNumber(0, C), y0 + cellRng:NextNumber(0, C)
			local center = W(hx, hy, rowZ)
			local core = part({
				Name = "Rock",
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * R.holeCore * 2,
				Position = center,
				Color = Color3.new(0, 0, 0),
				Material = Enum.Material.SmoothPlastic,
				Parent = folder,
			})
			local disc = part({
				Name = "HoleDisc",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.3, R.holeCore * 5, R.holeCore * 5),
				CFrame = F(hx, hy, rowZ) * CFrame.Angles(0, math.rad(90), math.rad(70)),
				Color = Color3.fromRGB(255, 120, 40),
				Material = Enum.Material.Neon,
				Transparency = 0.35,
				Parent = folder,
			})
			local glow = Instance.new("PointLight")
			glow.Color = Color3.fromRGB(170, 80, 255)
			glow.Range = 30
			glow.Brightness = 3
			glow.Parent = disc
			local entry = {
				part = core,
				lumps = { { part = disc } },
				radius = R.holeCore,
				x = hx,
				y = hy,
				z = rowZ,
				passed = true, -- no near-miss popup for the core
				center = center,
				rot = CFrame.new(),
				place = function() end,
			}
			table.insert(rocks, entry)
			table.insert(holes, entry)
			table.insert(entries, entry)
		end
		-- laser gate: a beam across the cell that blinks on and off
		if cellRng:NextNumber() < diff.gates * areaShare then
			local gy = y0 + cellRng:NextNumber(8, C - 8)
			local center = W(x0 + C / 2, gy, rowZ)
			local beam = part({
				Name = "Laser",
				Size = Vector3.new(C, 1.4, 1.4), -- thick enough to read at speed
				CFrame = F(x0 + C / 2, gy, rowZ),
				Color = Color3.fromRGB(255, 40, 60),
				Material = Enum.Material.Neon,
				Parent = folder,
			})
			local posts = {}
			for _, side in { -1, 1 } do
				local post = part({
					Name = "LaserPost",
					Size = Vector3.new(1.4, 3, 1.4),
					CFrame = F(x0 + C / 2 + side * C / 2, gy, rowZ),
					Color = Color3.fromRGB(60, 60, 70),
					Material = Enum.Material.Metal,
					Parent = folder,
				})
				table.insert(posts, { part = post })
			end
			local entry = {
				part = beam,
				lumps = posts,
				x0 = x0,
				x1 = x0 + C,
				x = x0 + C / 2,
				y = gy,
				z = rowZ,
				radius = 1,
				center = center,
				phase = cellRng:NextNumber(0, R.gatePeriod),
			}
			table.insert(gates, entry)
			table.insert(entries, entry)
		end
		-- bonus ring to fly through
		if rowZ > 200 and cellRng:NextNumber() < R.ringChance * areaShare then
			local rx0, ry0 = x0 + cellRng:NextNumber(10, C - 10), y0 + cellRng:NextNumber(10, C - 10)
			local ringParts = {}
			for k = 0, 11 do
				local a = k / 12 * math.pi * 2
				local seg = part({
					Name = "Ring",
					Size = Vector3.new(3.4, 0.5, 0.5),
					CFrame = F(rx0, ry0, rowZ)
						* CFrame.new(math.cos(a) * R.ringRadius, math.sin(a) * R.ringRadius, 0)
						* CFrame.Angles(0, 0, a + math.pi / 2),
					Color = Config.Palette.orange, -- (orange = speed, blue = item)
					Material = Enum.Material.Neon,
					Parent = folder,
				})
				seg:SetAttribute("StyleReward", true)
				table.insert(ringParts, seg)
			end
			local entry = { part = ringParts[1], lumps = {}, x = rx0, y = ry0, z = rowZ }
			for k = 2, #ringParts do
				table.insert(entry.lumps, { part = ringParts[k] })
			end
			table.insert(rings, entry)
			table.insert(entries, entry)
		end
		-- space dust for the feeling of speed
		local d = part({
			Name = "Dust",
			Size = Vector3.new(0.15, 0.15, 3),
			CFrame = F(x0 + cellRng:NextNumber(0, C), y0 + cellRng:NextNumber(0, C), rowZ), -- streak along the track
			Color = Color3.fromRGB(200, 210, 255),
			Material = Enum.Material.Neon,
			Transparency = 0.3,
			Parent = folder,
		})
		d:SetAttribute("Z", rowZ)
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
					-- races: only the tube around the track (and one cell of rocks lining its walls)
					local inTube = not circuit
					if circuit then
						-- only cells around a tube (two tubes inside a fork) and one cell of rocks lining it
						for _, centre in tubeCentres(cz * R.slab) do
							if
								math.abs((cx + 0.5) * C - centre[1]) <= R.tubeX + C
								and math.abs((cy + 0.5) * C - centre[2]) <= R.tubeY + C
							then
								inTube = true
							end
						end
					end
					if inTube and not cells[`{cx},{cy},{cz}`] then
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
						kill(entry)
					end
					cells[key] = nil
				end
			end
		end
	end

	-- Track signs (races): cyan corner brackets outline the tube every markerSpacing, a full arch
	-- marks each checkpoint (split time), and the start/finish line counts the laps.
	local signs = {} -- { z, parts }
	local gateBanner: TextLabel? = nil -- the gate's lap / FINISH banner
	local signedTo = math.floor(z / R.markerSpacing) * R.markerSpacing -- signs exist up to here
	local lapLength = track.lapLength
	local cpSpacing = lapLength / R.checkpoints
	local nextCp = math.floor(z / cpSpacing) + 1 -- index of the next checkpoint (multiples of cpSpacing)
	local lapStart = os.clock()
	local bestLap: number? = nil
	local function fmtTime(seconds: number): string
		return string.format("%d:%04.1f", seconds // 60, seconds % 60)
	end
	local function signBar(size: Vector3, cf: CFrame)
		return part({
			Name = "TrackSign",
			Size = size,
			CFrame = cf,
			Color = Config.Palette.cyan,
			Material = Enum.Material.Neon,
			CanQuery = false,
			Parent = folder,
		})
	end
	local function buildSign(sz: number, checkpoint: boolean)
		local parts = {}
		local tx, ty = R.tubeX + 4, R.tubeY + 4
		for _, c in tubeCentres(sz) do -- (two tubes inside a route fork)
			local ox, oy = c[1], c[2]
			if checkpoint then
				-- a full frame around the tube, thick
				for _, s in { -1, 1 } do
					table.insert(parts, signBar(Vector3.new(tx * 2 + 3, 1.6, 1.6), F(ox, oy + s * ty, sz)))
					table.insert(parts, signBar(Vector3.new(1.6, ty * 2 + 3, 1.6), F(ox + s * tx, oy, sz)))
				end
			else
				-- four corner brackets
				for _, sx in { -1, 1 } do
					for _, sy in { -1, 1 } do
						table.insert(parts, signBar(Vector3.new(12, 0.6, 0.6), F(ox + sx * (tx - 6), oy + sy * ty, sz)))
						table.insert(parts, signBar(Vector3.new(0.6, 12, 0.6), F(ox + sx * tx, oy + sy * (ty - 6), sz)))
					end
				end
			end
		end
		table.insert(signs, { z = sz, parts = parts })
	end
	local function updateSigns()
		if not circuit then
			return
		end
		local ahead = z + R.viewDistance
		while signedTo < ahead do
			signedTo += R.markerSpacing
			-- checkpoints replace the nearest marker (none at the start/finish line: it has its own)
			local k = math.floor(signedTo / cpSpacing + 0.5)
			if math.abs(k * cpSpacing - signedTo) < R.markerSpacing / 2 then
				if k % R.checkpoints ~= 0 then
					buildSign(k * cpSpacing, true)
				end
			else
				buildSign(signedTo, false)
			end
		end
		for i = #signs, 1, -1 do
			if signs[i].z < z - 30 then
				for _, p in signs[i].parts do
					p:Destroy()
				end
				table.remove(signs, i)
			end
		end
	end
	-- passing a checkpoint / the line: split time, flash, chime, FOV kick
	local function checkSplits()
		if not circuit then
			return
		end
		while z >= nextCp * cpSpacing do
			local now = os.clock()
			local atLine = nextCp % R.checkpoints == 0
			local lapTime = now - lapStart
			if atLine then
				local lapsDone = nextCp // R.checkpoints
				if bestLap == nil or lapTime < bestLap then
					bestLap = lapTime
				end
				lapStart = now
				if gateBanner then
					gateBanner.Text = if lapsDone + 1 >= track.laps then "FINISH" else `LAP {lapsDone + 2}/{track.laps}`
				end
				if lapsDone < track.laps then
					local final = lapsDone + 1 == track.laps
					FlightController.Popup:Fire(
						if final
							then `FINAL LAP  {fmtTime(lapTime)}`
							else `LAP {lapsDone + 1}/{track.laps}  {fmtTime(lapTime)}`,
						if final then Config.Palette.red else Config.Palette.white
					)
					Juice.flash(Config.Palette.white, 0.25, 0.4)
				end
			else
				FlightController.Popup:Fire(`CHECKPOINT  {fmtTime(lapTime)}`, Config.Palette.cyan)
				Juice.flash(Config.Palette.cyan, 0.12, 0.3)
			end
			Juice.kick(6)
			sfx.crystal.PlaybackSpeed = 1.5
			sfx.crystal:Play()
			task.delay(0.3, function()
				sfx.crystal.PlaybackSpeed = 1
			end)
			nextCp += 1
		end
	end

	-- the tube's edges: a light grid of thin lines lying on the wall near the ship, fading in as
	-- you get close, so you see why you can't go further without anything in your face
	-- (left, right, top, bottom; built on the first race frame)
	local barriers = nil
	local GRID_COLOR = Config.Palette.cyan:Lerp(Config.Palette.white, 0.5)
	local GRID_LEN, GRID_SIZE, GRID_STEP = 64, 36, 8 -- along the track, across, line spacing
	local function updateBarriers()
		if not circuit then
			return
		end
		if not barriers then
			local list = {}
			for _, spec in { { "x", -1 }, { "x", 1 }, { "y", -1 }, { "y", 1 } } do
				local lines = {}
				local function line(size: Vector3, offset: CFrame)
					local pt = part({
						Name = "EdgeGrid",
						Size = size,
						Color = GRID_COLOR,
						Material = Enum.Material.Neon,
						Transparency = 1,
						CanQuery = false,
						Parent = folder,
					})
					pt:SetAttribute("StyleKeep", true)
					table.insert(lines, { p = pt, offset = offset })
				end
				-- grid in the wall's own plane: local X across, local Z along the track
				for k = -GRID_SIZE / 2, GRID_SIZE / 2, GRID_STEP do
					line(Vector3.new(0.12, 0.12, GRID_LEN), CFrame.new(k, 0, 0))
				end
				for k = -GRID_LEN / 2, GRID_LEN / 2, GRID_STEP do
					line(Vector3.new(GRID_SIZE, 0.12, 0.12), CFrame.new(0, 0, k))
				end
				table.insert(list, { lines = lines, axis = spec[1], sign = spec[2] })
			end
			barriers = list
		end
		local fade = 18 -- studs from the edge where the grid starts to show
		for _, b in barriers do
			local pos = if b.axis == "x" then x - routeCx else y - routeCy
			local limit = if b.axis == "x" then R.tubeX else R.tubeY
			local close = math.clamp((pos * b.sign - (limit - fade)) / fade, 0, 1)
			local cf
			if close > 0 then
				-- on the wall, centred on the ship, reaching a little ahead of it
				local cx = routeCx + (if b.axis == "x" then b.sign * (limit + 1.5) else x - routeCx)
				local cy = routeCy + (if b.axis == "y" then b.sign * (limit + 1.5) else y - routeCy)
				local lie = if b.axis == "x" then CFrame.Angles(0, 0, math.rad(90)) else CFrame.new()
				cf = F(cx, cy, z + 14) * lie
			end
			for _, l in b.lines do
				-- faint at most, and fading toward the grid's ends
				local ends = 1 - math.abs(l.offset.Z) / (GRID_LEN / 2) * 0.6
				l.p.Transparency = 1 - close * 0.55 * ends
				if cf then
					l.p.CFrame = cf * l.offset
				end
			end
		end
	end
	-- Route split visuals (races): entry signs over both lanes, the divider (charcoal pylons with
	-- a cyan face on the SAFE side and an orange one on the BOOST side, a red tip), the chain of
	-- boost rings in the BOOST lane (each one gives the ring burst), popups on approach / entry.
	local splitBuilt = {} -- ["lap:index"] = { to, parts }
	local splitAnnounced, splitEntered = {}, {}
	local function splitSign(text: string, color: Color3, cf: CFrame)
		local board = part({
			Name = "SplitSign",
			Size = Vector3.new(34, 8, 0.4),
			CFrame = cf,
			Color = Config.Palette.charcoal,
			Material = Enum.Material.SmoothPlastic,
			CanQuery = false,
			Parent = folder,
		})
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Back -- (racers arrive from +Z)
		gui.CanvasSize = Vector2.new(420, 100)
		gui.LightInfluence = 0
		gui.Parent = board
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBlack
		label.TextScaled = true
		label.TextColor3 = color
		label.Text = text
		label.Parent = gui
		local edge = part({
			Name = "SplitSignEdge",
			Size = Vector3.new(34, 0.5, 0.5),
			CFrame = cf * CFrame.new(0, -4.2, 0.1),
			Color = color,
			Material = Enum.Material.Neon,
			CanQuery = false,
			Parent = folder,
		})
		edge:SetAttribute("StyleReward", color == Config.Palette.orange)
		return { board, edge }
	end
	local function buildSplit(s0: number, length: number)
		local Pal = Config.Palette
		local parts = {}
		local function add(list)
			for _, p in list do
				table.insert(parts, p)
			end
		end
		-- signs before the fork: which way is which (both look like they could be the cut)
		add(splitSign("SAFE  (low)", Pal.cyan, F(-38, -R.tubeY + 12, s0 - 70)))
		add(splitSign("BOOST  (high)", Pal.orange, F(38, R.tubeY - 10, s0 - 70)))
		-- each route is a path of its own: a tunnel of neon frames in its colour (SAFE cyan, BOOST
		-- orange) around its tube while the two are apart; at the fork, a splitter pylon between them
		local function frame(cx: number, cy: number, sz: number, color: Color3, tilt: CFrame)
			local hx, hy = R.tubeX * 0.92, R.tubeY * 0.92
			local base = F(cx, cy, sz) * tilt
			for _, bar in
				{
					{ Vector3.new(hx * 2, 0.8, 0.8), Vector3.new(0, hy, 0) },
					{ Vector3.new(hx * 2, 0.8, 0.8), Vector3.new(0, -hy, 0) },
					{ Vector3.new(0.8, hy * 2, 0.8), Vector3.new(hx, 0, 0) },
					{ Vector3.new(0.8, hy * 2, 0.8), Vector3.new(-hx, 0, 0) },
				}
			do
				local seg = part({
					Name = "RouteFrame",
					Size = bar[1],
					CFrame = base * CFrame.new(bar[2]),
					Color = color,
					Material = Enum.Material.Neon,
					Transparency = 0.35,
					CanQuery = false,
					Parent = folder,
				})
				seg:SetAttribute("StyleKeep", true)
				table.insert(parts, seg)
			end
		end
		for along = length * 0.12, length * 0.88, 60 do
			local sp = splitAt(s0 + along)
			if sp and sp.bx > R.tubeX * 0.35 then
				for _, side in { -1, 1 } do
					local cx, cy = routeOffset(sp, side)
					-- face along the route's own slope
					local nx, ny = routeOffset(splitAt(s0 + along + 4) or sp, side)
					local tilt = CFrame.Angles(math.atan((ny - cy) / 4), -math.atan((nx - cx) / 4), 0)
					frame(cx, cy, s0 + along, if side > 0 then Pal.orange else Pal.cyan, tilt)
				end
			end
		end
		-- the splitter: a charcoal wedge between the two mouths with a red tip, where they part
		local tipAlong = length * 0.2
		local tipSp = splitAt(s0 + tipAlong)
		if tipSp then
			local wedge = part({
				Name = "Splitter",
				-- (thin across the line joining the two routes, wide along the gap between them)
				Size = Vector3.new(120, 10, 60),
				CFrame = F(0, 0, s0 + tipAlong + 30)
					* CFrame.Angles(0, 0, math.atan2(R.splitSpreadY, R.splitSpreadX) - math.pi / 2),
				Color = Pal.charcoal,
				Material = Enum.Material.SmoothPlastic,
				CanQuery = false,
				Parent = folder,
			})
			wedge:SetAttribute("StyleKeep", true)
			table.insert(parts, wedge)
			local tip = part({
				Name = "SplitterTip",
				Size = Vector3.new(120.4, 10.4, 1.2),
				CFrame = wedge.CFrame * CFrame.new(0, 0, 30),
				Color = Pal.red,
				Material = Enum.Material.Neon,
				CanQuery = false,
				Parent = folder,
			})
			table.insert(parts, tip)
		end
		-- the BOOST route: a weaving chain of orange boost rings (each gives the ring burst)
		for along = length * 0.18, length * 0.86, R.splitRingEvery do
			local sp = splitAt(s0 + along)
			if not sp then
				continue
			end
			local bx, by = routeOffset(sp, 1)
			local rx, ry, rz = bx + math.sin(along / 70) * 10, by + math.sin(along / 55) * 8, s0 + along
			local ringParts = {}
			for k = 0, 11 do
				local a = k / 12 * math.pi * 2
				local seg = part({
					Name = "Ring",
					Size = Vector3.new(3.4, 0.6, 0.6),
					CFrame = F(rx, ry, rz)
						* CFrame.new(math.cos(a) * R.ringRadius, math.sin(a) * R.ringRadius, 0)
						* CFrame.Angles(0, 0, a + math.pi / 2),
					Color = Pal.orange,
					Material = Enum.Material.Neon,
					Parent = folder,
				})
				seg:SetAttribute("StyleReward", true)
				table.insert(ringParts, seg)
			end
			local entry = { part = ringParts[1], lumps = {}, x = rx, y = ry, z = rz }
			for k = 2, #ringParts do
				table.insert(entry.lumps, { part = ringParts[k] })
			end
			table.insert(rings, entry) -- passing it gives the usual ring burst
		end
		return parts
	end
	-- One path (R.singlePath): the fork spots become a stretch of cyan neon frames around the track
	-- with a weaving chain of orange boost rings to thread
	local function buildDecor(s0: number, length: number)
		local Pal = Config.Palette
		local parts = {}
		local hx, hy = R.tubeX * 0.92, R.tubeY * 0.92
		for along = length * 0.1, length * 0.9, 60 do
			local base = F(0, 0, s0 + along)
			for _, bar in
				{
					{ Vector3.new(hx * 2, 0.8, 0.8), Vector3.new(0, hy, 0) },
					{ Vector3.new(hx * 2, 0.8, 0.8), Vector3.new(0, -hy, 0) },
					{ Vector3.new(0.8, hy * 2, 0.8), Vector3.new(hx, 0, 0) },
					{ Vector3.new(0.8, hy * 2, 0.8), Vector3.new(-hx, 0, 0) },
				}
			do
				local seg = part({
					Name = "RouteFrame",
					Size = bar[1],
					CFrame = base * CFrame.new(bar[2]),
					Color = Pal.cyan,
					Material = Enum.Material.Neon,
					Transparency = 0.35,
					CanQuery = false,
					Parent = folder,
				})
				seg:SetAttribute("StyleKeep", true)
				table.insert(parts, seg)
			end
		end
		for along = length * 0.15, length * 0.85, R.splitRingEvery * 2 do
			local rx = math.sin(along / 160) * R.tubeX * 0.45
			local ry = math.sin(along / 110) * R.tubeY * 0.4
			local rz = s0 + along
			local ringParts = {}
			for k = 0, 11 do
				local a = k / 12 * math.pi * 2
				local seg = part({
					Name = "Ring",
					Size = Vector3.new(3.4, 0.6, 0.6),
					CFrame = F(rx, ry, rz)
						* CFrame.new(math.cos(a) * R.ringRadius, math.sin(a) * R.ringRadius, 0)
						* CFrame.Angles(0, 0, a + math.pi / 2),
					Color = Pal.orange,
					Material = Enum.Material.Neon,
					Parent = folder,
				})
				seg:SetAttribute("StyleReward", true)
				table.insert(ringParts, seg)
			end
			local entry = { part = ringParts[1], lumps = {}, x = rx, y = ry, z = rz }
			for k = 2, #ringParts do
				table.insert(entry.lumps, { part = ringParts[k] })
			end
			table.insert(rings, entry) -- passing it gives the usual ring burst
		end
		return parts
	end

	local function updateSplits()
		if not circuit then
			return
		end
		if R.singlePath then
			local lap = track.lapLength
			for lapIndex = math.floor(z / lap), math.floor((z + R.viewDistance + 120) / lap) do
				for i, sp in R.splits do
					local s0 = lapIndex * lap + sp.at * lap
					local key = `{lapIndex}:{i}`
					local length = splitLength(sp)
					if s0 + length > z and s0 - 120 < z + R.viewDistance and not splitBuilt[key] then
						splitBuilt[key] = { to = s0 + length, parts = buildDecor(s0, length) }
					end
				end
			end
			for _, built in splitBuilt do
				if built.parts and built.to < z - 30 then
					for _, p in built.parts do
						p:Destroy()
					end
					built.parts = nil
				end
			end
			return
		end
		local lap = track.lapLength
		for lapIndex = math.floor(z / lap), math.floor((z + R.viewDistance + 120) / lap) do
			for i, sp in R.splits do
				local s0 = lapIndex * lap + sp.at * lap
				local key = `{lapIndex}:{i}`
				local length = splitLength(sp)
				if s0 + length > z and s0 - 120 < z + R.viewDistance and not splitBuilt[key] then
					splitBuilt[key] = { to = s0 + length, parts = buildSplit(s0, length) }
				end
				if not splitAnnounced[key] and z > s0 - 280 and z < s0 then
					splitAnnounced[key] = true
					FlightController.Popup:Fire("ROUTE SPLIT AHEAD", Config.Palette.white)
				end
			end
		end
		local split = splitAt(z)
		if split then
			local key = `{math.floor(split.from / lap)}:{split.index}`
			if not splitEntered[key] and split.k > 0.2 then
				splitEntered[key] = true
				if routeSide > 0 then
					FlightController.Popup:Fire("BOOST ROUTE: thread the rings!", Config.Palette.orange)
				else
					FlightController.Popup:Fire("SAFE ROUTE", Config.Palette.cyan)
				end
			end
		end
		for _, built in splitBuilt do
			if built.parts and built.to < z - 30 then
				for _, p in built.parts do
					p:Destroy()
				end
				built.parts = nil
			end
		end
	end

	local step -- the per-frame function (defined below, rebound after a revive)
	local endRun -- clean up and fire Ended (defined below)
	local raceTime: number? = nil -- seconds from the start to the finish line (races)

	-- Races: the checkered finish line (follows the ship sideways so it always spans the view)
	-- and ghost ships for the other racers, from the server's positions (5 Hz, smoothed here)
	local finishLine: Model? = nil
	local ghosts = {} -- [name] = { model, state, sx, sy, sz, vz, st, x, y, z }
	local raceConn: RBXScriptConnection? = nil
	local raceVerdict: string? = nil -- after a crash in a race: "Respawn", "Out" or "TimeUp"
	local raceLog = { crashes = {} } -- for the Galaxia News headlines
	player:SetAttribute("RaceCrashes", 0) -- crashes in this race (client only; Studio crash tests read it)
	local overData = nil -- the server's "Over" payload (race result)
	local ended = false -- our run is over (finished / out / time up): spectating until overData
	local endShow -- podium + news (defined below)
	local racerDefs = {} -- [name] = ship def with paint and decor (podium, news photos)
	for _, r in (opts and opts.racers) or {} do
		local d = table.clone(Config.ship(r.ship))
		d.paint, d.decor, d.build = r.paint, r.decor, r.build
		racerDefs[r.name] = d
	end
	local stationsReact: (number, string?, Vector3?) -> () -- crowd gasps at a crash (defined below)
	local lastSent = 0
	if circuit then
		-- start/finish gate: two pylons outside the tube, a crossbeam with a lit banner (lap
		-- count, FINAL LAP, FINISH), a thin checkered band under the beam, red light strips, a faint
		-- cyan energy curtain across the tube and floodlights. Built around its pivot (track frame).
		local Pal = Config.Palette
		local line = Instance.new("Model")
		line.Name = "FinishLine"
		local gx, gy = R.tubeX + 14, R.tubeY + 10
		local function gpart(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?)
			return part({
				Name = name,
				Size = size,
				CFrame = cf,
				Color = color,
				Material = material or Enum.Material.Metal,
				CanQuery = false,
				Parent = line,
			})
		end
		for _, sxn in { -1, 1 } do
			gpart("GatePylon", Vector3.new(10, gy * 2 + 20, 10), CFrame.new(sxn * gx, -10, 0), Pal.charcoal)
			gpart(
				"GatePylonFoot",
				Vector3.new(16, 6, 16),
				CFrame.new(sxn * gx, -gy - 20, 0),
				Pal.charcoal:Lerp(Pal.indigo, 0.3)
			)
			for _, face in { -1, 1 } do
				gpart(
					"GateStrip",
					Vector3.new(1, gy * 2 + 16, 0.6),
					CFrame.new(sxn * (gx - 5.2), -10, face * 5.2),
					Pal.red,
					Enum.Material.Neon
				)
			end
			-- floodlight on top, aimed at the track
			local flood = gpart(
				"GateFlood",
				Vector3.new(6, 3, 4),
				CFrame.new(sxn * gx, gy + 2, -3) * CFrame.Angles(math.rad(-25), 0, 0),
				Pal.white,
				Enum.Material.Neon
			)
			local beam = Instance.new("SpotLight")
			beam.Face = Enum.NormalId.Front
			beam.Angle, beam.Range, beam.Brightness = 60, 120, 4
			beam.Parent = flood
		end
		-- crossbeam with the banner
		gpart("GateBeam", Vector3.new(gx * 2 + 10, 20, 8), CFrame.new(0, gy + 6, 0), Pal.charcoal)
		local banner = gpart(
			"GateBanner",
			Vector3.new(gx * 1.1, 15, 0.4),
			CFrame.new(0, gy + 7, 4.3), -- (racers arrive from +Z)
			Pal.charcoal,
			Enum.Material.SmoothPlastic
		)
		local bannerGui = Instance.new("SurfaceGui")
		bannerGui.Face = Enum.NormalId.Back
		bannerGui.CanvasSize = Vector2.new(800, 110)
		bannerGui.LightInfluence = 0
		bannerGui.Parent = banner
		local bannerText = Instance.new("TextLabel")
		bannerText.Size = UDim2.fromScale(1, 1)
		bannerText.BackgroundTransparency = 1
		bannerText.Font = Enum.Font.GothamBlack
		bannerText.TextScaled = true
		bannerText.TextColor3 = Pal.white
		bannerText.Text = if track.laps > 1 then `LAP 1/{track.laps}` else "FINISH"
		bannerText.Parent = bannerGui
		gateBanner = bannerText
		gpart(
			"GateBannerEdge",
			Vector3.new(gx * 1.3, 0.6, 0.6),
			CFrame.new(0, gy - 1.6, 4.4),
			Pal.red,
			Enum.Material.Neon
		)
		-- the only checkers left: a thin band along the underside of the beam
		local squares = 24
		local sqw = (gx * 2) / squares
		for k = 0, squares - 1 do
			for row = 0, 1 do
				gpart(
					"GateChecker",
					Vector3.new(sqw, sqw, 0.4),
					CFrame.new(-gx + (k + 0.5) * sqw, gy - 4 - (row + 0.5) * sqw, 4.4),
					if (k + row) % 2 == 0 then Pal.white else Pal.charcoal,
					Enum.Material.SmoothPlastic -- (neon squares bloom into a white smear)
				)
			end
		end
		-- faint energy curtain across the tube
		local curtain = gpart(
			"GateCurtain",
			Vector3.new(R.tubeX * 2 + 8, R.tubeY * 2 + 8, 0.3),
			CFrame.new(),
			Pal.cyan,
			Enum.Material.ForceField
		)
		curtain.Transparency = 0.6
		line.WorldPivot = CFrame.new()
		line.Parent = folder
		finishLine = line
		raceConn = Remotes.Race.OnClientEvent:Connect(function(kind: string, list)
			if race.items and race.items.event(kind, list) then
				return
			end
			if kind == "Wreck" then
				if list.name ~= player.DisplayName then
					raceLog.crashes[list.name] = (raceLog.crashes[list.name] or 0) + 1
					FlightController.Popup:Fire(`{list.name} crashed`, Color3.fromRGB(255, 140, 90))
					race.wreckRival(list.name)
				end
				return
			end
			if kind == "Over" then
				overData = list
				if ended then
					task.spawn(endShow)
				end
				return
			end
			if kind == "Respawn" or kind == "Out" or kind == "TimeUp" then
				raceVerdict = kind
				if kind == "TimeUp" and running then
					-- still flying when the time ran out: classified by distance
					running = false
					RunService:UnbindFromRenderStep("Flight")
					FlightController.Popup:Fire("TIME UP!", Color3.fromRGB(255, 200, 80))
					task.spawn(endRun, false)
				end
				return
			end
			if kind ~= "Pos" then
				return
			end
			local now = os.clock()
			for _, r in list do
				if r.name ~= player.DisplayName then
					local g = ghosts[r.name]
					if not g then
						g = {
							state = r.state,
							sx = r.x,
							sy = r.y,
							sz = r.z,
							vz = 0,
							st = now,
							x = r.x,
							y = r.y,
							z = r.z,
						}
						if r.state ~= "out" and r.state ~= "done" then
							local ghostDef = table.clone(Config.ship(r.ship))
							ghostDef.paint, ghostDef.decor, ghostDef.build = r.paint, r.decor, r.build
							local model = FlightController.buildShip(ghostDef, folder)
							for _, d in model:GetDescendants() do
								if d:IsA("BasePart") then
									d.Transparency = math.max(d.Transparency, 0.45)
								end
							end
							local tag = Instance.new("BillboardGui")
							local fit = math.clamp(camera.ViewportSize.Y / 700, 0.5, 1) -- (phones: smaller names)
							tag.Size = UDim2.fromOffset(160 * fit, 30 * fit)
							tag.StudsOffset = Vector3.new(0, 4, 0)
							tag.MaxDistance = 400
							local text = Instance.new("TextLabel")
							text.Size = UDim2.fromScale(1, 1)
							text.BackgroundTransparency = 1
							text.Font = Enum.Font.GothamBold
							text.TextScaled = true
							local teams = opts and opts.teams
							text.TextColor3 = if teams
									and r.team
									and teams[r.team]
								then teams[r.team].color
								else Color3.new(1, 1, 1)
							text.TextStrokeTransparency = 0.3
							text.Text = if teams and r.team and r.team == opts.team then `{r.name} (team)` else r.name
							text.Parent = tag
							tag.Parent = model.PrimaryPart
							g.model = model
						end
						ghosts[r.name] = g
					end
					if g.state ~= r.state then
						-- crashed: the ghost vanishes for the cooldown and comes back where it crashed
						if r.state == "down" then
							raceLog.crashes[r.name] = (raceLog.crashes[r.name] or 0) + 1
							stationsReact(r.z, r.name, W(r.x, r.y, r.z))
							FlightController.Popup:Fire(`{r.name} crashed`, Color3.fromRGB(255, 140, 90))
						elseif r.state == "out" then
							FlightController.Popup:Fire(`{r.name} is OUT`, Color3.fromRGB(255, 90, 80))
						elseif r.state == "done" then
							FlightController.Popup:Fire(`{r.name} finished`, Color3.fromRGB(255, 220, 90))
						end
						if g.model then
							if r.state == "flying" then
								g.model.Parent = folder
							elseif r.state == "down" then
								g.model.Parent = nil
							else
								g.model:Destroy()
								g.model = nil
							end
						end
					end
					g.state = r.state
					if now > g.st then
						g.vz = math.max(0, (r.z - g.sz) / (now - g.st))
					end
					g.sx, g.sy, g.sz, g.st = r.x, r.y, r.z, now
				end
			end
		end)
	end
	-- per frame (races): move the ghosts, keep the finish line in front, send our position
	-- spectator stations along the circuit: one near the start, then every ~900 m alternating sides,
	-- and one on each side of the finish line. Built when they come into view, removed once passed.
	local stationPlan = {}
	if circuit then
		table.insert(stationPlan, { z = 260, side = 1 })
		local zz, side = 1100, -1
		while zz < circuit.length - 400 do
			table.insert(stationPlan, { z = zz, side = side })
			zz += 900
			side = -side
		end
		table.insert(stationPlan, { z = circuit.length, side = 1, finish = true })
		table.insert(stationPlan, { z = circuit.length, side = -1, finish = true })
	end
	local stations = {}
	local cheerFade = 0 -- the dodge cheer starts fading after this (os.clock)
	local racerNames = {}
	for _, r in (opts and opts.racers) or {} do
		table.insert(racerNames, r.name)
	end
	local function updateStations(now: number)
		local loudest = 0
		for i = #stationPlan, 1, -1 do
			local plan = stationPlan[i]
			if z > plan.z - 900 then
				table.remove(stationPlan, i)
				local title = if plan.finish then " FINISH " else (circuit :: any).name:upper()
				local model, fans, screen, jumbo, floaters = buildStation(title, runSeed + i, racerNames)
				-- off to the side of the field, stands turned toward the track
				local cf = F(plan.side * (R.tubeX + 60), -10, plan.z)
					* CFrame.Angles(0, if plan.side > 0 then math.pi else 0, 0)
				model:PivotTo(cf)
				model.Parent = folder
				for _, fan in fans do
					fan.base = cf * fan.base
				end
				for _, fl in floaters do
					fl.base = cf * fl.base
				end
				table.insert(stations, {
					model = model,
					floaters = floaters,
					fans = fans,
					z = plan.z,
					shockUntil = 0,
					wasShocked = false,
					screen = screen,
					jumbo = jumbo,
					title = title,
				})
			end
		end
		for i = #stations, 1, -1 do
			local st = stations[i]
			if st.z < z - 200 then
				st.model:Destroy()
				table.remove(stations, i)
			else
				local shocked = now < st.shockUntil
				if shocked ~= st.wasShocked then
					st.wasShocked = shocked
					for _, fan in st.fans do
						fan.calm.Visible = not shocked
						fan.shocked.Visible = shocked
					end
					-- the jumbotron shows the crash, then goes back to the circuit name
					for _, label in st.jumbo:GetDescendants() do
						if label:IsA("TextLabel") then
							label.Text = if shocked then `{st.crashName or "A PILOT"} CRASHED!` else st.title
							label.TextColor3 = if shocked
								then Color3.fromRGB(255, 80, 70)
								else Color3.fromRGB(120, 230, 255)
							label.TextTransparency = 0
						end
					end
				end
				if shocked then
					-- the crash replay flashes
					local flash = if math.floor(now * 6) % 2 == 0 then 0 else 0.35
					for _, label in st.jumbo:GetDescendants() do
						if label:IsA("TextLabel") then
							label.TextTransparency = flash
						end
					end
				end
				-- the crowd jumps, harder as you fly past; after a crash in front of them they freeze,
				-- lean back from the track trembling, heads tilted back, wide-eyed with open mouths
				-- floating flags bob, drift around and ripple
				for _, fl in st.floaters do
					local drift = CFrame.new(0, math.sin(now * 0.8 + fl.phase) * 1.6, 0)
						* CFrame.Angles(0, math.sin(now * 0.4 + fl.phase) * 0.5, math.sin(now * 0.6 + fl.phase) * 0.08)
					local top = fl.base * drift
					fl.glow.CFrame = top * CFrame.new(0, 5, 0)
					rippleFlag(fl.flag, top, now * 0.6, fl.phase)
				end
				local excite = math.clamp(1 - math.abs(st.z - z) / 400, 0.15, 1)
				loudest = math.max(loudest, if shocked then 0 else excite)
				for _, fan in st.fans do
					local cf
					if shocked then
						local tremble = math.sin(now * 40 + fan.phase) * 0.04
						cf = fan.base * CFrame.Angles(0, 0, math.rad(18) + tremble)
					else
						local cheering = now < (st.cheerUntil or 0)
						local hop = math.max(0, math.sin(now * (if cheering then 14 else 9) + fan.phase))
							* (if cheering then 3 else 1.6 * excite)
						cf = fan.base * CFrame.new(0, hop, 0)
					end
					fan.body.CFrame = cf
					if shocked then
						-- half the crowd looks up at the jumbotron, the others at where it happened
						local headPos = (cf * HEAD).Position
						local look = if fan.phase > 3.14 then st.jumbo.Position else st.crashAt or st.jumbo.Position
						fan.head.CFrame = CFrame.lookAt(headPos, look)
					else
						fan.head.CFrame = cf * HEAD
					end
					if fan.extra then
						-- the flag waves side to side
						local wave = CFrame.Angles(math.sin(now * 4 + fan.phase) * 0.15, 0, 0)
						for _, e in fan.extra do
							e.part.CFrame = cf * wave * e.offset
						end
						rippleFlag(fan.flag, cf * wave, now, fan.phase)
					end
				end
			end
		end
		-- the dodge cheer fades out after a moment
		if sfx.cheer.IsPlaying and os.clock() > cheerFade then
			sfx.cheer.Volume -= 0.01
			if sfx.cheer.Volume <= 0.01 then
				sfx.cheer:Stop()
			end
		end
		-- crowd ambience: the cheering swells near the grandstands (quiet while they're shocked)
		if sfx.crowd.Parent then
			local target = if loudest > 0.16 then (loudest - 0.15) * 0.6 else 0
			sfx.crowd.Volume += (target - sfx.crowd.Volume) * 0.1
		end
	end
	-- a close dodge: a short cheer (louder with the combo) and the nearby stands jump harder
	local function crowdCheer(streak: number)
		local volume = math.min(0.12 + streak * 0.025, 0.4)
		if not sfx.cheer.IsPlaying or sfx.cheer.Volume < volume then
			sfx.cheer.TimePosition = math.random() * 20 -- a fresh bit of the crowd loop each time
			sfx.cheer.Volume = volume
			sfx.cheer:Play()
		end
		cheerFade = os.clock() + 0.6
		for _, st in stations do
			if math.abs(st.z - z) < 400 then
				st.cheerUntil = os.clock() + 1.2
			end
		end
	end
	-- a crash at distance crashZ: the stations close to it gasp for 3 seconds
	stationsReact = function(crashZ: number, name: string?, where: Vector3?)
		local nearby = false
		for _, st in stations do
			if math.abs(st.z - crashZ) < 450 then
				st.shockUntil = os.clock() + 3
				st.crashName = name and string.upper((string.gsub(name, " ", ""))) or nil
				st.crashAt = where or (W(x, y, crashZ))
				nearby = true
			end
		end
		if nearby then
			FlightController.CrowdEvent:Fire("gasp")
		end
	end
	local function raceStep(dt: number, spectating: boolean?)
		local now = os.clock()
		-- Studio test switch: DevShock makes the nearby crowd react as if a ship just crashed
		if RunService:IsStudio() and player:GetAttribute("DevShock") then
			player:SetAttribute("DevShock", nil)
			stationsReact(z, "A test pilot")
		end
		updateStations(now)
		race.buildRows()
		for gname, g in ghosts do
			if g.model then
				local k = math.min(1, dt * 6)
				g.x += (g.sx - g.x) * k
				g.y += (g.sy - g.y) * k
				g.z = g.sz + g.vz * math.min(now - g.st, 0.6)
				-- at a fork each rival takes a route (half of them each way, by name)
				local ox, oy = routeCentre(g.z, if string.byte(gname, 1) % 2 == 0 then 1 else -1)
				local cf = F(g.x + ox, g.y + oy, g.z)
				-- blown up: a faint ghost until it's back in the race
				local faint = now < (g.ghostUntil or 0)
				if faint ~= (g.faint == true) then
					g.faint = faint
					for _, d in g.model:GetDescendants() do
						if d:IsA("BasePart") then
							d.LocalTransparencyModifier = if faint then 0.65 else 0
						end
					end
				end
				FlightController.placeShip(g.model, cf)
			end
		end
		if finishLine then
			finishLine:PivotTo(F(0, 0, (circuit :: any).length)) -- (= the start line: laps)
		end
		if not spectating and now - lastSent > 0.2 then
			lastSent = now
			Remotes.Race:FireServer("Pos", x, y, z)
		end
	end
	local function racePlace(): (number, number)
		local place, total = 1, 1
		for _, g in ghosts do
			total += 1
			if g.state == "done" or (g.state == "flying" and g.z > z) then
				place += 1
			end
		end
		return place, total
	end
	local revived = false

	-- Shield hit feedback (b): a blue bubble pops around the ship and fades (the ship also blinks
	-- during the invulnerability that follows, which is option (a))
	local function shieldFlash()
		Juice.pulse(Config.Palette.red, 0.35, 0.45)
		Juice.shake(0.35, 0.3)
		local bubble = part({
			Name = "ShieldFlash",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(6, 6, 6),
			Color = Color3.fromRGB(90, 180, 255),
			Material = Enum.Material.ForceField,
			Parent = folder,
		})
		local t0 = os.clock()
		local conn
		conn = RunService.RenderStepped:Connect(function()
			local t = (os.clock() - t0) / 0.6
			if t >= 1 or not ship.PrimaryPart then
				conn:Disconnect()
				bubble:Destroy()
				return
			end
			bubble.Size = Vector3.one * (6 + 6 * t)
			bubble.Transparency = t
			bubble.CFrame = ship.PrimaryPart.CFrame
		end)
	end

	if circuit then
		-- rows of blue rings across the track, built as they come into view
		race.buildRows = function()
			for i = #race.rows, 1, -1 do
				local rowZ = race.rows[i]
				if rowZ - z > R.viewDistance then
					continue
				end
				table.remove(race.rows, i)
				for n, rx in Config.Items.rowX do
					local ry = math.sin(rowZ + n * 1.7) * 14
					local radius = Config.Items.ringRadius
					local centre = part({
						Name = "ItemRing",
						Size = Vector3.one,
						CFrame = F(rx, ry, rowZ),
						Transparency = 1,
						Parent = folder,
					})
					local mark = Instance.new("BillboardGui")
					mark.Size = UDim2.fromScale(9, 9) -- studs
					mark.LightInfluence = 0
					local text = Instance.new("TextLabel")
					text.Size = UDim2.fromScale(1, 1)
					text.BackgroundTransparency = 1
					text.Font = Enum.Font.GothamBlack
					text.TextScaled = true
					text.TextColor3 = Config.Palette.cyan
					text.Text = "?"
					text.Parent = mark
					mark.Parent = centre
					local entry = { part = centre, lumps = {}, x = rx, y = ry, z = rowZ, item = true }
					for k = 0, 13 do
						local a = k / 14 * math.pi * 2
						local seg = part({
							Name = "ItemRing",
							Size = Vector3.new(3.8, 0.9, 0.9),
							CFrame = F(rx, ry, rowZ)
								* CFrame.new(math.cos(a) * radius, math.sin(a) * radius, 0)
								* CFrame.Angles(0, 0, a + math.pi / 2),
							Color = Config.Palette.cyan,
							Material = Enum.Material.Neon,
							Parent = folder,
						})
						table.insert(entry.lumps, { part = seg })
					end
					table.insert(rings, entry)
				end
			end
		end
		race.items = RaceItems.new({
			folder = folder,
			frame = F,
			popup = function(text: string, color: Color3)
				FlightController.Popup:Fire(text, color)
			end,
			locate = function(name: string?)
				if not name then
					if running then
						return x, y, z
					end
					return nil
				end
				local g = ghosts[name]
				if g and g.model and g.state == "flying" then
					return g.x, g.y, g.z
				end
				return nil
			end,
			blast = function(sx: number, sy: number, sz: number): boolean
				local any = false
				for _, rock in rocks do
					if
						not rock.dead
						and math.abs(rock.z - sz) < rock.radius + 5
						and Vector2.new(rock.x - sx, rock.y - sy).Magnitude < rock.radius + 3
					then
						kill(rock)
						rock.dead = true
						any = true
					end
				end
				return any
			end,
			onSelf = function(kind: string)
				local now = os.clock()
				sfx.powerup:Play()
				if kind == "Shield" then
					active.Bubble = now + Config.Items.shieldSeconds
				else
					burstUntil = now + Config.Items.hyperSeconds
					invulnerableUntil = math.max(invulnerableUntil, burstUntil)
					boostAuraUntil = burstUntil
					Juice.kick(14)
				end
			end,
			onHit = function(): boolean
				local now = os.clock()
				if (active.Bubble or 0) > now then
					active.Bubble = 0 -- the shield is spent
					shieldFlash()
					return true
				elseif now < invulnerableUntil or (active.Phase or 0) > now or devGod() then
					return true
				elseif shields > 0 then
					shields -= 1
					shieldFlash()
					return true
				end
				race.wreck()
				player:SetAttribute("ItemHits", (player:GetAttribute("ItemHits") or 0) + 1) -- (client only)
				return false
			end,
			onRivalHit = function(name: string)
				race.wreckRival(name)
			end,
			wrecked = function(): boolean
				return os.clock() < race.ghostUntil
			end,
			onScore = function()
				bonusCredits += R.ringCredits
			end,
		})
		race.stepConn = RunService.RenderStepped:Connect(race.items.step)
	end

	-- A ship blows up: its parts fly apart around a fireball (and the rock it hit shatters). The
	-- real ship isn't touched, so the race goes on at once.
	local function explode(model: Model, velocity: Vector3, rock)
		local core = model.PrimaryPart
		if not core then
			return
		end
		local centre = core.Position
		local pieces = {}
		local function throw(p: BasePart, from: Vector3, force: number, push: Vector3)
			local away = p.Position - from
			away = if away.Magnitude > 0.1 then away.Unit else rng:NextUnitVector()
			p:SetAttribute("StyleKeep", true)
			p.Parent = folder
			table.insert(pieces, {
				part = p,
				velocity = push + away * force * rng:NextNumber(0.7, 1.3) + rng:NextUnitVector() * force * 0.4,
				spin = CFrame.Angles(rng:NextNumber(-8, 8), rng:NextNumber(-8, 8), rng:NextNumber(-8, 8)),
			})
		end
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < 1 and p.Name ~= "BubbleFx" and p.Name ~= "BoostAura" then
				local piece = p:Clone()
				for _, child in piece:GetChildren() do
					if not child:IsA("DataModelMesh") then
						child:Destroy()
					end
				end
				piece.Name = "WreckPart"
				piece.LocalTransparencyModifier = 0
				throw(piece, centre, 32, velocity)
			end
		end
		if rock and rock.center then
			local r = rock.radius
			for _ = 1, 9 do
				local chunk = part({
					Name = "RockChunk",
					Size = Vector3.new(rng:NextNumber(0.35, 0.7), rng:NextNumber(0.3, 0.6), rng:NextNumber(0.35, 0.7))
						* r,
					Position = rock.center + rng:NextUnitVector() * r * 0.4,
					Color = rock.part.Color,
				})
				throw(chunk, rock.center, 24, velocity * 0.2)
			end
		end
		local ball = part({
			Name = "Fireball",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * 3,
			Position = centre,
			Color = Color3.fromRGB(255, 140, 40),
			Material = Enum.Material.Neon,
			Parent = folder,
		})
		ball:SetAttribute("StyleKeep", true)
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = ball.Color, 50, 12
		light.Parent = ball
		local smoke = Instance.new("ParticleEmitter")
		smoke.Color = ColorSequence.new(Color3.fromRGB(255, 190, 80), Color3.fromRGB(90, 80, 75))
		smoke.Size = NumberSequence.new(2, 8)
		smoke.Transparency = NumberSequence.new(0.2, 1)
		smoke.Lifetime = NumberRange.new(0.6, 1.2)
		smoke.Speed = NumberRange.new(8, 20)
		smoke.SpreadAngle = Vector2.new(180, 180)
		smoke.Rate = 0
		smoke.Parent = ball
		smoke:Emit(30)
		TweenService:Create(ball, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.one * 17,
			Transparency = 1,
		}):Play()
		TweenService:Create(light, TweenInfo.new(0.6), { Brightness = 0 }):Play()
		Debris:AddItem(ball, 1.5)
		local t = 0
		local conn
		conn = RunService.Heartbeat:Connect(function(dt)
			t += dt
			for _, piece in pieces do
				if t >= 1.3 then
					piece.part:Destroy()
				else
					piece.part.CFrame = (piece.part.CFrame + piece.velocity * dt)
						* piece.spin:Lerp(CFrame.new(), 1 - dt)
					piece.part.LocalTransparencyModifier = math.clamp((t - 0.7) / 0.6, 0, 1)
				end
			end
			if t >= 1.3 then
				conn:Disconnect()
			end
		end)
	end

	-- Our ship crashed or was hit (races): it explodes and is back at once as a slow ghost that flies
	-- through everything; when the cooldown ends it boosts back to full speed (see `step`)
	local function wreck(hitRock)
		local now = os.clock()
		local forward = (F(x, y, z + 1).Position - F(x, y, z).Position).Unit
		explode(ship, forward * speed * 0.6, hitRock)
		if hitRock then
			kill(hitRock)
			hitRock.dead = true
		end
		race.ghostUntil = now + Config.Race.respawnCooldown
		invulnerableUntil = race.ghostUntil + 1
		burstUntil, boostAuraUntil = 0, 0
		vx, vy = 0, 0
		combo = 0
		stationsReact(z, player.DisplayName, W(x, y, z))
		sfx.boom.PlaybackSpeed = 1
		sfx.boom.TimePosition = 0
		sfx.boom:Play()
		Juice.pulse(Config.Palette.red, 0.7, 0.9)
		Juice.shake(1, 0.6)
	end

	-- A rival blew up (crash or item hit)
	local function wreckRival(name: string)
		local g = ghosts[name]
		if g and g.model and g.model.Parent then
			explode(g.model, (F(0, 0, g.z + 1).Position - F(0, 0, g.z).Position).Unit * 60)
			g.ghostUntil = os.clock() + Config.Race.respawnCooldown
			stationsReact(g.z, name, W(g.x, g.y, g.z))
		end
	end
	race.wreck, race.wreckRival = wreck, wreckRival

	local function finish(hitRock)
		if circuit and not (opts and opts.teams) then
			raceLog.crashes[player.DisplayName] = (raceLog.crashes[player.DisplayName] or 0) + 1
			player:SetAttribute("RaceCrashes", (player:GetAttribute("RaceCrashes") or 0) + 1) -- (client only)
			Remotes.Race:FireServer("Crash", z)
			wreck(hitRock)
			return
		end
		-- (endless runs and team races, where a crash can end your run: the slow-motion crash)
		running = false
		local crashAt = os.clock()
		if circuit then
			stationsReact(z, player.DisplayName, W(x, y, z))
			raceVerdict = nil
			raceLog.crashes[player.DisplayName] = (raceLog.crashes[player.DisplayName] or 0) + 1
			player:SetAttribute("RaceCrashes", (player:GetAttribute("RaceCrashes") or 0) + 1) -- (client only)
			Remotes.Race:FireServer("Crash", z) -- starts the respawn cooldown
		end
		RunService:UnbindFromRenderStep("Flight")
		FlightController.Crashing:Fire(true)
		Juice.pulse(Config.Palette.red, 0.7, 1)
		Juice.streaks(false)
		Atmosphere.boost(false)
		sfx.engine:Stop()
		sfx.boom.PlaybackSpeed = 0.7 -- deeper in slow motion
		sfx.boom:Play()
		-- Crash in slow motion: the part the rock hit blows off first (a wing, the nose...), then the
		-- whole ship explodes. Space skips straight to the results.
		local center = ship.PrimaryPart.Position
		local hitPos = if hitRock then hitRock.center else center
		local shipParts = {}
		for _, p in ship:GetDescendants() do
			if p:IsA("BasePart") and p.Name ~= "BubbleFx" and p.Name ~= "BoostAura" then
				table.insert(shipParts, p)
				local emitter = p:FindFirstChildOfClass("ParticleEmitter")
				if emitter then
					emitter.Enabled = false
				end
			end
		end
		-- the ship part closest to the rock takes the hit
		local hitPart, hitDist = nil, math.huge
		for _, p in shipParts do
			if p.Name ~= "Engine" and p.Name ~= "Cockpit" then
				local dist = (p.Position - hitPos).Magnitude
				if dist < hitDist then
					hitPart, hitDist = p, dist
				end
			end
		end
		local impact = hitPart and hitPart.Position or center

		local function fireballAt(pos: Vector3, color: Color3)
			local ball = part({
				Name = "Fireball",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(1, 1, 1),
				Position = pos,
				Color = color,
				Material = Enum.Material.Neon,
				Parent = folder,
			})
			local light = Instance.new("PointLight")
			light.Color = color
			light.Range = 50
			light.Brightness = 10
			light.Parent = ball
			local smoke = Instance.new("ParticleEmitter")
			smoke.Color = ColorSequence.new(Color3.fromRGB(90, 80, 75))
			smoke.Size = NumberSequence.new(2, 8)
			smoke.Transparency = NumberSequence.new(0.3, 1)
			smoke.Lifetime = NumberRange.new(1.5, 2.5)
			smoke.Speed = NumberRange.new(3, 8)
			smoke.SpreadAngle = Vector2.new(180, 180)
			smoke.Rate = 0
			smoke.TimeScale = 0.4
			smoke.Parent = ball
			smoke:Emit(30)
			return ball, light
		end

		-- pieces: { part, velocity, spin, free }
		local pieces = {}
		local drift = Vector3.new(vx * 0.3, vy * 0.3, -speed * 0.35) -- the wreck keeps gliding forward
		for _, p in shipParts do
			table.insert(pieces, {
				part = p,
				velocity = drift,
				spin = CFrame.Angles(0.6, 0.3, 1.2),
				free = false,
			})
		end
		local function blowOff(piece, from: Vector3, force: number)
			local away = piece.part.Position - from
			away = if away.Magnitude > 0.1 then away.Unit else rng:NextUnitVector()
			piece.free = true
			piece.velocity = drift + away * force * rng:NextNumber(0.7, 1.2) + rng:NextUnitVector() * force * 0.3
			piece.spin = CFrame.Angles(rng:NextNumber(-8, 8), rng:NextNumber(-8, 8), rng:NextNumber(-8, 8))
		end
		-- 1) the hit part breaks off with a small blast at the impact point
		local small, smallLight = fireballAt(impact, Color3.fromRGB(255, 190, 80))
		for _, piece in pieces do
			if piece.part == hitPart then
				blowOff(piece, hitPos, 30)
			end
		end

		-- the asteroid shatters too: chunks fly outward (animated with the ship pieces), dust burst
		if hitRock then
			local r = hitRock.radius
			local chunkColor = hitRock.part.Color
			for _ = 1, 9 do
				local chunk = part({
					Name = "RockChunk",
					Size = Vector3.new(
						r * rng:NextNumber(0.35, 0.7),
						r * rng:NextNumber(0.3, 0.6),
						r * rng:NextNumber(0.35, 0.7)
					),
					CFrame = CFrame.new(hitRock.center + rng:NextUnitVector() * r * 0.4)
						* CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0),
					Color = chunkColor,
					Material = Enum.Material.SmoothPlastic,
					Parent = folder,
				})
				local piece = { part = chunk, velocity = Vector3.zero, spin = CFrame.new(), free = false }
				blowOff(piece, hitRock.center, 22)
				piece.velocity -= drift * 0.8 -- the rock wasn't moving: only a little of the ship's push
				table.insert(pieces, piece)
			end
			local burst = Instance.new("ParticleEmitter")
			burst.Color = ColorSequence.new(chunkColor:Lerp(Config.Palette.indigo, 0.3))
			burst.Size = NumberSequence.new(r * 0.4, r * 1.2)
			burst.Transparency = NumberSequence.new(0.2, 1)
			burst.Lifetime = NumberRange.new(1.5, 2.5)
			burst.Speed = NumberRange.new(4, 12)
			burst.SpreadAngle = Vector2.new(180, 180)
			burst.Rate = 0
			burst.TimeScale = 0.4
			local holder = part({
				Name = "DustBurst",
				Size = Vector3.one,
				Position = hitRock.center,
				Transparency = 1,
				Parent = folder,
			})
			burst.Parent = holder
			burst:Emit(25)
			kill(hitRock)
			hitRock.dead = true
		end

		local skip = false
		local skipConn = UserInputService.InputBegan:Connect(function(input)
			if input.KeyCode == Enum.KeyCode.Space or input.UserInputType == Enum.UserInputType.Touch then
				skip = true
			end
		end)
		local SLOW = if circuit then 0.6 else 0.3 -- slow-motion speed (shorter in races: cooldown)
		local LENGTH = 2 -- seconds of (slowed) crash time
		local big, bigLight = nil, nil
		local simT = 0
		-- start the orbit on the side the rock came from (so the hit is in view)
		local side = hitPos - center
		-- side view: the camera goes to the side away from the rock (so the rock that hit doesn't fill
		-- the screen), slightly behind the ship; angle 0 = +X, pi/2 = +Z (behind)
		local orbitStart = if side.X > 0 then math.pi - 0.35 else 0.35
		local wreckCenter = center
		while simT < LENGTH and not skip do
			local dt = task.wait() * SLOW
			if circuit then
				updateStations(os.clock())
			end
			simT += dt
			-- 2) the whole ship goes up a moment later
			if not big and simT > 0.45 then
				wreckCenter = ship.PrimaryPart.Position
				big, bigLight = fireballAt(wreckCenter, Color3.fromRGB(255, 140, 40))
				for _, piece in pieces do
					if not piece.free then
						blowOff(piece, wreckCenter, 40)
					end
				end
			end
			for _, piece in pieces do
				if piece.free then
					piece.velocity *= 0.99
				end
				piece.part.CFrame = (piece.part.CFrame + piece.velocity * dt) * piece.spin:Lerp(CFrame.new(), 1 - dt)
			end
			local st = math.min(simT / 0.6, 1)
			small.Size = Vector3.one * (1 + 9 * math.sqrt(st))
			small.Transparency = st
			smallLight.Brightness = 10 * (1 - st)
			if big then
				local bt = math.min((simT - 0.45) / 1.2, 1)
				big.Size = Vector3.one * (2 + 24 * math.sqrt(math.min(bt * 2, 1)))
				big.Transparency = bt
				bigLight.Brightness = 14 * (1 - bt)
			end
			-- cinematic camera: cut to a side view of the impact, then slowly orbit the wreck while
			-- pulling back, with a shake that fades
			local focus = if big then wreckCenter:Lerp(ship.PrimaryPart.Position, 0.3) else impact
			local orbit = orbitStart + simT * 0.5 -- radians
			local dist = 16 + simT * 7
			local height = 5 + simT * 2
			local camPos = focus + Vector3.new(math.cos(orbit) * dist, height, math.sin(orbit) * dist)
			local shake = math.max(0, 0.6 - simT * 0.3)
			camera.CFrame = CFrame.lookAt(camPos, focus)
				* CFrame.new((rng:NextNumber() - 0.5) * shake, (rng:NextNumber() - 0.5) * shake, 0)
			camera.FieldOfView = 60
			-- fade rocks that come between the camera and the wreck
			local lineDir = focus - camPos
			local lineLen = lineDir.Magnitude
			lineDir = lineDir.Unit
			for _, rock in rocks do
				if not rock.dead and math.abs(rock.z - z) < 80 then
					local t = math.clamp((rock.center - camPos):Dot(lineDir), 0, lineLen)
					local blocking = (camPos + lineDir * t - rock.center).Magnitude < rock.radius + 1.5
					local fade = if blocking then 0.85 else 0
					rock.part.LocalTransparencyModifier = fade
					if rock.lumps then
						for _, lump in rock.lumps do
							lump.part.LocalTransparencyModifier = fade
						end
					end
				end
			end
		end
		skipConn:Disconnect()
		FlightController.Crashing:Fire(false)

		-- clear the wreck, rebuild the ship, clear rocks right around it, brief invulnerability
		local function rebuildHere(text: string, invulnerable: number)
			for _, child in folder:GetChildren() do
				if child.Name == "Fireball" or child.Name == "RockChunk" or child.Name == "DustBurst" then
					child:Destroy()
				end
			end
			ship:Destroy()
			ship = FlightController.buildShip(def, folder)
			addTrails(ship)
			for _, rock in rocks do
				if
					not rock.dead
					and rock.z > z - 10
					and rock.z < z + R.reviveClear
					and Vector2.new(rock.x - x, rock.y - y).Magnitude < R.reviveClear * 0.4
				then
					kill(rock)
					rock.dead = true
				end
			end
			vx, vy = 0, 0
			combo = 0
			speed = def.speed -- relaunch from the launch speed
			invulnerableUntil = os.clock() + invulnerable
			camera.FieldOfView = 70
			sfx.engine:Play()
			running = true
			RunService:BindToRenderStep("Flight", Enum.RenderPriority.Camera.Value + 1, step)
			FlightController.Popup:Fire(text, Color3.fromRGB(90, 220, 130))
		end

		-- Races: respawn after the cooldown (the server decides: in team races you're out when
		-- no teammate is still flying)
		if circuit then
			local shownAt = os.clock()
			while raceVerdict == nil and os.clock() - shownAt < Config.Race.respawnCooldown + 8 do
				FlightController.Respawning:Fire(
					math.max(0, math.ceil(Config.Race.respawnCooldown - (os.clock() - crashAt)))
				)
				task.wait(0.1)
			end
			FlightController.Respawning:Fire(nil)
			if raceVerdict == "Respawn" then
				rebuildHere("BACK IN THE RACE!", Config.Race.respawnInvulnerable)
				return
			end
			if raceVerdict == "TimeUp" then
				return -- endRun already called by the TimeUp handler
			end
			endRun(false)
			return
		end

		-- Second chance (once per run): pay to keep flying from here
		if not revived then
			reviveAnswer = nil
			FlightController.ReviveOffer:Fire(math.floor(R.reviveBase + z * R.revivePerStud))
			local waitUntil = os.clock() + R.reviveSeconds + 1
			while reviveAnswer == nil and os.clock() < waitUntil do
				task.wait(0.05)
			end
			if reviveAnswer then
				revived = true
				rebuildHere("REVIVED!", R.reviveInvulnerable)
				return
			end
		end
		endRun(false)
	end

	-- after a crash (finished = false) or crossing a circuit's finish line
	-- tear the race world down and give the lobby back
	local cleanedUp = false
	local function cleanup()
		if cleanedUp then
			return
		end
		cleanedUp = true
		RunService:UnbindFromRenderStep("Spectate")
		if raceConn then
			raceConn:Disconnect()
		end
		if race.items then
			race.stepConn:Disconnect()
			race.items.destroy()
		end
		folder:Destroy()
		Juice.streaks(false)
		Lighting.FogStart, Lighting.FogEnd, Lighting.FogColor = savedFog[1], savedFog[2], savedFog[3]
		Atmosphere.lobby()
		camera.CameraType = Enum.CameraType.Custom
		camera.FieldOfView = 70
		if root then
			root.Anchored = false
		end
	end
	FlightController.CleanupRace = cleanup

	-- Spectating (races, after you finish or drop out): watch the rest of the race with a chase
	-- camera on any racer (< >) or the crowd's view from the stands (CROWD)
	local spectateGui: ScreenGui? = nil
	local function startSpectate()
		local camMode = "follow"
		local targetName: string? = nil
		local gui = Instance.new("ScreenGui")
		gui.Name = "Spectate"
		gui.IgnoreGuiInset = true
		gui.Parent = player:WaitForChild("PlayerGui")
		spectateGui = gui
		local bar = Instance.new("Frame")
		bar.AnchorPoint = Vector2.new(0.5, 1)
		bar.Position = UDim2.new(0.5, 0, 1, -24)
		bar.Size = UDim2.fromOffset(640, 64)
		bar.BackgroundColor3 = Color3.fromRGB(12, 14, 28)
		bar.BackgroundTransparency = 0.2
		bar.Parent = gui
		local bc = Instance.new("UICorner")
		bc.CornerRadius = UDim.new(0, 12)
		bc.Parent = bar
		local function button(text: string, left: number, w: number, onClick: () -> ())
			local b = Instance.new("TextButton")
			b.Size = UDim2.fromOffset(w, 48)
			b.Position = UDim2.fromOffset(left, 8)
			b.BackgroundColor3 = Color3.fromRGB(40, 46, 80)
			b.Font = Enum.Font.GothamBlack
			b.TextSize = 24
			b.TextColor3 = Color3.new(1, 1, 1)
			b.Text = text
			b.Parent = bar
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0, 10)
			c.Parent = b
			b.Activated:Connect(onClick)
			return b
		end
		local nameLabel = Instance.new("TextLabel")
		nameLabel.Size = UDim2.fromOffset(300, 48)
		nameLabel.Position = UDim2.fromOffset(220, 8)
		nameLabel.BackgroundTransparency = 1
		nameLabel.Font = Enum.Font.GothamBold
		nameLabel.TextScaled = true
		nameLabel.TextColor3 = Color3.fromRGB(255, 225, 120)
		nameLabel.Parent = bar
		local function flyingNames(): { string }
			local list = {}
			for name, g in ghosts do
				if g.model and g.state == "flying" then
					table.insert(list, name)
				end
			end
			table.sort(list)
			return list
		end
		local function cycle(dir: number)
			local list = flyingNames()
			if #list == 0 then
				return
			end
			local i = table.find(list, targetName or "") or 0
			targetName = list[(i - 1 + dir) % #list + 1]
			camMode = "follow"
		end
		local crowdButton
		button("<", 160, 56, function()
			cycle(-1)
		end)
		button(">", 524, 56, function()
			cycle(1)
		end)
		crowdButton = button("CROWD", 8, 140, function()
			camMode = if camMode == "crowd" then "follow" else "crowd"
		end)
		local hint = Instance.new("TextLabel")
		hint.Size = UDim2.new(1, 0, 0, 30)
		hint.Position = UDim2.fromOffset(0, -36)
		hint.BackgroundTransparency = 1
		hint.Font = Enum.Font.GothamBold
		hint.TextSize = 24
		hint.TextColor3 = Color3.fromRGB(200, 210, 230)
		hint.TextStrokeTransparency = 0.4
		hint.Text = "SPECTATING  ·  waiting for the other racers"
		hint.Parent = bar
		local crowdEye: Vector3? = nil
		RunService:BindToRenderStep("Spectate", Enum.RenderPriority.Camera.Value + 1, function(dt)
			local g = targetName and ghosts[targetName]
			if not g or not g.model or g.state ~= "flying" then
				targetName = nil
				cycle(1)
				g = targetName and ghosts[targetName]
			end
			if g then
				x, y, z = g.x, g.y, g.z
			end
			raceStep(dt, true)
			updateCells() -- stream the asteroid field around the racer we watch
			local target = W(x, y, z)
			if camMode == "crowd" then
				-- from the stands: the nearest station ahead (or a trackside spot), looking at the racer
				local best, bestD = nil, math.huge
				for _, st in stations do
					local d = st.z - z
					if d > -80 and d < bestD then
						best, bestD = st, d
					end
				end
				if best then
					crowdEye = best.model:GetPivot().Position + Vector3.new(0, 16, 0)
				elseif not crowdEye or (crowdEye - target).Magnitude > 500 then
					crowdEye = target + Vector3.new(90, 25, -260)
				end
				camera.CFrame = CFrame.lookAt(crowdEye :: Vector3, target)
				nameLabel.Text = if targetName then `crowd: {targetName}` else "crowd"
			else
				local frame = F(x, y, z)
				camera.CFrame =
					CFrame.lookAt(frame * Vector3.new(0, 7, 24), frame * Vector3.new(0, 1, -40), frame.UpVector)
				nameLabel.Text = targetName or "no racer left"
			end
			crowdButton.BackgroundColor3 = if camMode == "crowd"
				then Color3.fromRGB(230, 160, 40)
				else Color3.fromRGB(40, 46, 80)
		end)
	end

	-- after the race (podium for the top 3 at the finish line, then the news via the UI)
	endShow = function()
		RunService:UnbindFromRenderStep("Spectate")
		if spectateGui then
			spectateGui:Destroy()
			spectateGui = nil
		end
		local data = overData
		if not data then
			return
		end
		-- menu mode: no podium, straight to the results (the game is about the racing)
		if Config.MenuMode then
			FlightController.RaceOver:Fire(data, raceLog, nil, function()
				return nil
			end)
			return
		end
		local top = {}
		for i = 1, 3 do
			local row = data.standings[i]
			if row and row.state == "done" then
				table.insert(top, { name = row.name })
			end
		end
		-- the podium stands on the finish line, between the two finish grandstands
		local center = W(x, y - 12, (circuit :: any).length + 30)
		-- clear the stage: no finish-line tiles or asteroids in front of the podium
		if finishLine then
			finishLine:Destroy()
			finishLine = nil
		end
		for _, child in folder:GetChildren() do
			if child:IsA("BasePart") and (child.Position - center).Magnitude < 260 then
				child:Destroy()
			end
		end
		for _, rock in rocks do
			if not rock.dead and (rock.center - center).Magnitude < 260 then
				kill(rock)
				rock.dead = true
			end
		end
		local podium = nil
		if #top > 0 then
			if sfx.roar.Parent then
				sfx.roar.Volume = 0.6
				sfx.roar.TimePosition = 0
				sfx.roar:Play()
			end
			podium = RaceShow.podium(folder, center, top, FlightController.buildShip, function(r)
				return racerDefs[r.name] or def
			end, 7)
		end
		FlightController.RaceOver:Fire(data, raceLog, podium, function(name: string?)
			return name and (racerDefs[name] or (name == player.DisplayName and def or nil))
		end)
	end

	-- after a crash (finished = false), crossing a circuit's finish line, or time up
	endRun = function(finished: boolean)
		local result = {
			distance = if finished and circuit then circuit.length else z,
			crystals = crystals,
			nearMissCredits = nearMissCredits + math.floor(bonusCredits),
			bestCombo = bestCombo,
			powerups = powerupsTaken,
			duration = os.clock() - started,
			finished = finished,
			raceTime = raceTime,
			race = circuit ~= nil,
		}
		if not circuit then
			cleanup()
			FlightController.Ended:Fire(result)
			return
		end
		-- races: the world stays; you watch the rest of the race until the result comes in
		ended = true
		sfx.engine:Stop()
		ship:Destroy()
		racerDefs[player.DisplayName] = racerDefs[player.DisplayName] or def
		FlightController.Ended:Fire(result)
		if overData then
			task.spawn(endShow)
		else
			startSpectate()
		end
	end

	-- the finish line: a short fly-through with the camera left at the line, then the results
	local function crossLine()
		running = false
		RunService:UnbindFromRenderStep("Flight")
		FlightController.Popup:Fire("FINISH!", Color3.fromRGB(255, 220, 90))
		sfx.roar.TimePosition = 0
		sfx.roar:Play()
		raceTime = os.clock() - started -- the moment we crossed (the fly-through below doesn't count)
		local eye = camera.CFrame.Position
		local t0 = os.clock()
		while os.clock() - t0 < 1.8 do
			local dt = RunService.RenderStepped:Wait()
			z += speed * dt
			local pos = W(x, y, z)
			FlightController.placeShip(ship, F(x, y, z))
			camera.CFrame = CFrame.lookAt(eye, pos)
		end
		sfx.engine:Stop()
		endRun(true)
	end

	step = function(dt)
		dt = math.min(dt, 1 / 20)
		-- Roblox's camera scripts can switch back to Custom (e.g. on a character reset); the run's
		-- camera must stay scripted or the field doesn't render around the ship
		if camera.CameraType ~= Enum.CameraType.Scriptable then
			camera.CameraType = Enum.CameraType.Scriptable
		end
		speed = math.min(def.maxSpeed, speed + def.accel * dt)
		local touchSteer, touchBoost = TouchControls.poll() -- (nil unless on a phone or tablet)
		local boosting = UserInputService:IsKeyDown(Enum.KeyCode.Space)
			or (not touchSteer and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1))
			or touchBoost
			or os.clock() < burstUntil
		local doubled = (active.Double or 0) > os.clock()
		if race.ghostUntil > 0 then
			if os.clock() < race.ghostUntil then
				boosting = false
				speed = def.maxSpeed * R.ghostSpeed
			else
				-- back to a real ship, with a burst up to full speed
				race.ghostUntil = 0
				speed = def.maxSpeed
				burstUntil = os.clock() + R.ghostBurst
				boosting = true
				Juice.kick(12)
				sfx.powerup:Play()
				FlightController.Popup:Fire("BACK IN THE RACE!", Color3.fromRGB(90, 220, 130))
			end
		end
		local flown = speed
			* (if boosting then R.boostMultiplier else 1)
			* (if os.clock() < burstUntil then R.burstSpeed else 1)
			* dt
		z += flown
		if circuit then
			raceStep(dt)
			if z >= circuit.length then
				task.spawn(crossLine)
				return
			end
		end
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
		if touchSteer then
			useMouse = false
			tvx, tvy = touchSteer.X * def.handling, touchSteer.Y * def.handling
		elseif useMouse then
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
		-- Studio test aid: DevPilot flies like an average player (sees rocks 0.25 to 0.9 s ahead,
		-- dodges the nearest one on its path, drifts back to the middle); used to measure crashes
		if RunService:IsStudio() and player:GetAttribute("DevPilot") == true then
			local threat, soonest = nil, math.huge
			for _, rock in rocks do
				local ahead = rock.z - z
				if
					not rock.dead
					and ahead > speed * 0.25
					and ahead < speed * 0.9
					and ahead < soonest
					and Vector2.new(rock.x - x, rock.y - y).Magnitude < rock.radius + R.shipRadius + 3
				then
					threat, soonest = rock, ahead
				end
			end
			if threat then
				local away = Vector2.new(x - threat.x, y - threat.y)
				away = if away.Magnitude > 0.1 then away.Unit else Vector2.new(1, 0)
				tvx, tvy = away.X * def.handling, away.Y * def.handling
			else
				local goalX, goalY = routeCx, routeCy
				local nearest = math.huge
				for _, ring in rings do -- (aims for the closest blue ring of the next row)
					local off = math.abs(ring.x - x)
					if ring.item and not ring.dead and ring.z > z and ring.z < z + 400 and off < nearest then
						goalX, goalY, nearest = ring.x, ring.y, off
					end
				end
				tvx = math.clamp((goalX - x) / 10, -0.6, 0.6) * def.handling
				tvy = math.clamp((goalY - y) / 10, -0.6, 0.6) * def.handling
			end
		end
		-- roll with Q / E; screen-space steering is turned into the rolled view's directions
		local rollInput = (if UserInputService:IsKeyDown(Enum.KeyCode.Q) then 1 else 0)
			- (if UserInputService:IsKeyDown(Enum.KeyCode.E) then 1 else 0)
		roll += rollInput * R.rollSpeed * dt
		local cr, sr = math.cos(roll), math.sin(roll)
		tvx, tvy = tvx * cr - tvy * sr, tvx * sr + tvy * cr
		vx += (tvx - vx) * math.clamp(dt * 10, 0, 1)
		vy += (tvy - vy) * math.clamp(dt * 10, 0, 1)
		-- no walls: the field is endless in every direction
		-- races: the track is a tube around the circuit's line; its walls stop the ship softly
		-- (a cushion, not a bounce: outward speed fades to zero over the last studs before the wall,
		-- so steering into it just slows you to a stop: no flip of the bank, no jitter)
		if circuit then
			local function cushion(pos: number, vel: number, limit: number): (number, number, boolean)
				local soft = limit - R.tubeCushion
				local sgn = if pos >= 0 then 1 else -1
				if math.abs(pos) > soft and vel * sgn > 0 then
					vel *= 1 - math.clamp((math.abs(pos) - soft) / R.tubeCushion, 0, 1)
				end
				pos += vel * dt
				if math.abs(pos) >= limit then
					return math.sign(pos) * limit, if vel * math.sign(pos) > 0 then 0 else vel, true
				end
				return pos, vel, false
			end
			-- route fork: your lean when it starts picks the route (up/right = BOOST, down/left =
			-- SAFE), then you ride that route's tube as it moves away from the main line
			local sp = splitAt(z)
			if sp then
				if routeKey ~= sp.key then
					routeKey = sp.key
					local lean = x / R.tubeX + y / R.tubeY
					routeSide = if lean > 0.02 then 1 elseif lean < -0.02 then -1 elseif vx + vy >= 0 then 1 else -1
				end
			else
				routeKey, routeSide = nil, 0
			end
			local ccx, ccy = routeCentre(z, routeSide)
			x += ccx - routeCx
			y += ccy - routeCy
			routeCx, routeCy = ccx, ccy
			local hitX, hitY, relX, relY
			relX, vx, hitX = cushion(x - ccx, vx, R.tubeX)
			relY, vy, hitY = cushion(y - ccy, vy, R.tubeY)
			x, y = relX + ccx, relY + ccy
			local atWall = hitX or hitY
			if atWall and not wasAtWall then
				Juice.pulse(Config.Palette.cyan, 0.18, 0.4) -- a light touch when you reach the wall
			end
			wasAtWall = atWall
			updateBarriers()
		else
			x += vx * dt
			y += vy * dt
		end

		-- Spawn ahead / clean up behind
		updateCells()
		updateSigns()
		updateSplits()
		checkSplits()
		-- the record line follows the ship sideways so it's always in view, at the best distance
		if not recordBeaten then
			if not recordLine and bestDistance - z < R.viewDistance then
				recordLine = part({
					Name = "RecordLine",
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new(0.6, 70, 70),
					Color = Config.Palette.orange,
					Material = Enum.Material.ForceField, -- see-through shimmer, doesn't hide the rocks
					Transparency = 0.2,
					Parent = folder,
				})
				local tag = Instance.new("BillboardGui")
				tag.Size = UDim2.fromOffset(260, 50)
				tag.StudsOffset = Vector3.new(0, 40, 0)
				tag.AlwaysOnTop = true
				tag.LightInfluence = 0
				local label = Instance.new("TextLabel")
				label.Size = UDim2.fromScale(1, 1)
				label.BackgroundTransparency = 1
				label.Text = "YOUR BEST"
				label.Font = Enum.Font.GothamBlack
				label.TextScaled = true
				label.TextColor3 = Color3.fromRGB(255, 215, 60)
				label.TextStrokeTransparency = 0
				label.Parent = tag
				tag.Parent = recordLine
			end
			if recordLine then
				recordLine.CFrame = F(x, y, bestDistance) * CFrame.Angles(0, math.rad(90), 0)
			end
			if z >= bestDistance then
				recordBeaten = true
				if recordLine then
					recordLine:Destroy()
				end
				FlightController.Popup:Fire("★ NEW RECORD!", Color3.fromRGB(255, 215, 60))
				sfx.powerup:Play()
			end
		end
		-- giants cross the field and smash every rock they touch
		for i = #giants, 1, -1 do
			local g = giants[i]
			if g.dead or g.z < z - 60 then
				table.remove(giants, i)
			elseif g.z < z + 600 then
				g.x += g.vx * dt
				g.y += g.vy * dt
				g.center = W(g.x, g.y, g.z)
				g.part.CFrame = CFrame.new(g.center) * CFrame.Angles(0, 0, -g.x * 0.03)
				for _, rock in rocks do
					if
						rock ~= g
						and not rock.dead
						and math.abs(rock.z - g.z) < g.radius + rock.radius
						and Vector2.new(rock.x - g.x, rock.y - g.y).Magnitude < g.radius + rock.radius
						and not table.find(giants, rock)
					then
						kill(rock)
						rock.dead = true
						g.dust:Emit(6)
					end
				end
			end
		end
		-- comets drift across the field (only the ones close enough to matter)
		for i = #comets, 1, -1 do
			local comet = comets[i]
			if comet.dead or comet.z < z - 20 then
				table.remove(comets, i)
			elseif comet.z < z + 500 then
				comet.x += comet.vx * dt
				comet.y += comet.vy * dt
				comet.center = W(comet.x, comet.y, comet.z)
				comet.part.Position = comet.center
			end
		end
		-- bonus rings: pass through the middle for credits and a speed burst
		for i = #rings, 1, -1 do
			local ring = rings[i]
			if ring.dead then
				table.remove(rings, i)
			elseif ring.z < z and ring.item then
				if Vector2.new(ring.x - x, ring.y - y).Magnitude < Config.Items.ringRadius and race.items.ring() then
					sfx.crystal:Play()
					Juice.pulse(Config.Palette.cyan, 0.35, 0.4)
				end
				kill(ring)
				table.remove(rings, i)
			elseif ring.z < z then
				if Vector2.new(ring.x - x, ring.y - y).Magnitude < R.ringRadius - 1 then
					bonusCredits += R.ringCredits
					burstUntil = os.clock() + R.ringBurstSeconds
					-- a moment of invulnerability while the burst kicks in (golden aura)
					invulnerableUntil = math.max(invulnerableUntil, os.clock() + R.ringInvulnerable)
					boostAuraUntil = os.clock() + R.ringInvulnerable
					FlightController.Popup:Fire(`SPEED! +{R.ringCredits}`, Config.Palette.orange)
					sfx.powerup:Play()
					-- shockwave: an orange disc that grows and fades around the ring, plus an FOV kick
					Juice.kick(8)
					local wave = part({
						Name = "RingWave",
						Shape = Enum.PartType.Cylinder,
						Size = Vector3.new(0.2, R.ringRadius * 2, R.ringRadius * 2),
						CFrame = F(ring.x, ring.y, ring.z) * CFrame.Angles(0, math.rad(90), 0),
						Color = Config.Palette.orange,
						Material = Enum.Material.ForceField,
						Parent = folder,
					})
					TweenService:Create(wave, TweenInfo.new(0.45, Enum.EasingStyle.Quad), {
						Size = Vector3.new(0.2, R.ringRadius * 7, R.ringRadius * 7),
						Transparency = 1,
					}):Play()
					Debris:AddItem(wave, 0.5)
				end
				kill(ring)
				table.remove(rings, i)
			end
		end
		-- black holes pull the ship sideways when it passes close
		for i = #holes, 1, -1 do
			local hole = holes[i]
			if hole.dead or hole.z < z - 30 then
				table.remove(holes, i)
			elseif math.abs(hole.z - z) < R.holeRadius then
				local toHole = Vector2.new(hole.x - x, hole.y - y)
				local dist = toHole.Magnitude
				if dist < R.holeRadius and dist > 0.5 then
					local strength = R.holePull * (1 - dist / R.holeRadius) * (1 - math.abs(hole.z - z) / R.holeRadius)
					x += toHole.Unit.X * strength * dt
					y += toHole.Unit.Y * strength * dt
				end
				hole.lumps[1].part.CFrame *= CFrame.Angles(dt * 4, 0, 0) -- spin the disc
			end
		end
		-- laser gates blink; crossing a lit beam is a crash
		local clock = os.clock()
		for i = #gates, 1, -1 do
			local gate = gates[i]
			if gate.dead then
				table.remove(gates, i)
			else
				local on = (clock + gate.phase) % R.gatePeriod < R.gatePeriod / 2
				gate.part.Transparency = if on then 0 else 0.85
				if gate.z < z then
					if
						on
						and (active.Phase or 0) <= clock
						and math.abs(gate.y - y) < 1.8
						and x > gate.x0
						and x < gate.x1
						and clock > invulnerableUntil
					then
						if (active.Bubble or 0) > clock or devGod() then
							FlightController.Popup:Fire("SMASH!", Config.Powerups.Bubble.color)
						elseif shields > 0 then
							shields -= 1
							invulnerableUntil = clock + R.invulnerableAfterHit
							FlightController.Popup:Fire("SHIELD HIT!", Color3.fromRGB(120, 200, 255))
							shieldFlash()
						else
							table.remove(gates, i)
							task.spawn(finish, gate)
							return
						end
					elseif not on and math.abs(gate.y - y) < 4 and x > gate.x0 and x < gate.x1 then
						FlightController.Popup:Fire("TIMED IT!", Color3.fromRGB(255, 220, 90))
						bonusCredits += 10
					end
					table.remove(gates, i)
				end
			end
		end
		-- Candy rocks wobble when they're close enough to see (spinning ones already re-place)
		for i = #squishy, 1, -1 do
			local rock = squishy[i]
			if rock.dead or rock.z < z - 20 then
				table.remove(squishy, i)
			elseif rock.z < z + 260 and not rock.spin then
				rock.place()
			end
		end
		-- rotate the spinning rocks that are close enough to matter
		for i = #spinning, 1, -1 do
			local rock = spinning[i]
			if rock.dead or rock.z < z - 20 then
				table.remove(spinning, i)
			elseif rock.z < z + 260 then
				rock.rot = rock.rot * rock.spin:Lerp(CFrame.new(), 1 - dt)
				rock.place()
			end
		end
		local bank
		local rollCf = CFrame.Angles(0, 0, roll)
		-- bank from the steering as seen in the rolled view
		local svx, svy = vx * cr + vy * sr, -vx * sr + vy * cr
		bank = CFrame.Angles(math.rad(svy * -0.25), 0, math.rad(-svx * 0.5))
		-- on a fork route the ship (and the chase camera) point along the route's climb / dive
		local ax, ay = routeCentre(z + 3, routeSide)
		local bx, by = routeCentre(z - 3, routeSide)
		local routeTilt = CFrame.Angles(math.atan((ay - by) / 6), -math.atan((ax - bx) / 6), 0)
		local shipCf = F(x, y, z) * routeTilt * rollCf
		FlightController.placeShip(ship, shipCf * bank)
		local wrecked = race.ghostUntil - os.clock() -- (> 0: exploded, flying as a ghost)
		local blink = wrecked <= 0
			and os.clock() < invulnerableUntil
			and os.clock() >= boostAuraUntil
			and math.floor(os.clock() * 10) % 2 == 0
		-- phasing: see-through ghost ship (flickers in its last 2 seconds)
		local phaseLeft = (active.Phase or 0) - os.clock()
		local ghost = phaseLeft > 0 and (phaseLeft > 2 or math.floor(os.clock() * 8) % 2 == 0)
		for _, p in ship:GetChildren() do
			if p:IsA("BasePart") then
				p.LocalTransparencyModifier = if wrecked > Config.Race.respawnCooldown - 0.35
					then 1 -- (only the explosion)
					elseif wrecked > 0 then 0.72 + math.sin(os.clock() * 9) * 0.1
					elseif blink then 0.7
					elseif ghost then 0.6
					else 0
			end
		end

		-- Zone change
		local zi = zoneFor(z)
		if zi ~= zoneIndex then
			zoneIndex = zi
			if z > 10 then
				FlightController.Popup:Fire(Config.Zones[zi].name:upper(), Config.Zones[zi].accent)
			end
		end

		-- Collisions + near misses
		local now = os.clock()
		for i = #rocks, 1, -1 do
			local rock = rocks[i]
			if rock.dead or rock.z < z - 20 then
				kill(rock)
				table.remove(rocks, i)
			elseif math.abs(rock.z - z) < rock.radius + R.shipRadius then
				local gap = Vector2.new(rock.x - x, rock.y - y).Magnitude - rock.radius
				if gap < R.shipRadius and (active.Phase or 0) > now then
					-- phasing: the ship flies straight through
					rock.passed = true
				elseif gap < R.shipRadius and ((active.Bubble or 0) > now or devGod()) then
					kill(rock)
					table.remove(rocks, i)
					FlightController.Popup:Fire("SMASH!", Config.Powerups.Bubble.color)
				elseif gap < R.shipRadius and now > invulnerableUntil then
					if shields > 0 then
						shields -= 1
						invulnerableUntil = now + R.invulnerableAfterHit
						kill(rock)
						table.remove(rocks, i)
						combo = 0
						FlightController.Popup:Fire("SHIELD HIT!", Color3.fromRGB(120, 200, 255))
						shieldFlash()
					else
						-- finish() waits (explosion), so it can't run inside the render step itself
						task.spawn(finish, rock)
						return
					end
				elseif
					gap < R.shipRadius + R.nearMiss
					and not rock.passed
					and (active.Phase or 0) <= now
					and wrecked <= 0
				then
					rock.passed = true
					combo += 1
					bestCombo = math.max(bestCombo, combo)
					nearMissCredits += R.nearMissCredits * math.min(combo, 10) * (if (active.Double or 0) > now
						then 2
						else 1)
					FlightController.Popup:Fire(`CLOSE! x{combo}`, Color3.fromRGB(255, 220, 90))
					crowdCheer(combo)
					sfx.whoosh.PlaybackSpeed = 0.9 + math.min(combo, 10) * 0.04
					sfx.whoosh:Play()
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
				and Vector2.new(gem.x - x, gem.y - y).Magnitude
					< (if (active.Magnet or 0) > now or devMagnet then magnetRange else 4)
			then
				crystals += 1
				sfx.crystal:Play()
				local screen, visible = camera:WorldToViewportPoint(gem.part.Position)
				FlightController.Pickup:Fire(
					if visible then Vector2.new(screen.X, screen.Y) else camera.ViewportSize / 2,
					R.crystalValue * (if (active.Double or 0) > now then 2 else 1)
				)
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
				active[pu.id] = now + (if pu.id == "Phase" then R.phaseSeconds + up("Duration") else powerupSeconds)
				powerupsTaken += 1
				sfx.powerup:Play()
				local info = Config.Powerups[pu.id]
				FlightController.Popup:Fire(`{info.icon} {info.text}!`, info.color)
				pu.part:Destroy()
				table.remove(powerups, i)
			end
		end
		-- golden aura after a ring (invulnerable)
		local auraOn = now < boostAuraUntil
		local aura = ship:FindFirstChild("BoostAura")
		if auraOn and not aura then
			aura = part({
				Name = "BoostAura",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(10, 10, 10),
				Color = Config.Palette.orange,
				Material = Enum.Material.ForceField,
				Parent = ship,
			})
			aura:SetAttribute("Offset", CFrame.new())
		elseif not auraOn and aura then
			aura:Destroy()
		elseif aura then
			aura.Size = Vector3.one * (9 + math.sin(now * 30) * 1.2)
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
			if (dust[i]:GetAttribute("Z") :: number) < z - 10 then
				dust[i]:Destroy()
				table.remove(dust, i)
			end
		end

		-- Camera: behind and above, wider FOV with speed, small shake when fast
		local t = (speed - def.speed) / math.max(1, def.maxSpeed - def.speed)
		local kick, shakeOffset = Juice.camera(dt)
		fov += (70 + 25 * t + (if boosting then 12 else 0) - fov) * math.min(1, dt * 4)
		camera.FieldOfView = fov + kick
		sfx.engine.PlaybackSpeed = 0.8 + t * 0.5 + (if boosting then 0.2 else 0)
		-- thruster flames flare while boosting
		if boosting ~= lastBoosting then
			lastBoosting = boosting
			Atmosphere.boost(boosting)
			Juice.streaks(boosting)
			setTrails(ship, boosting)
			for _, emitter in ship:GetDescendants() do
				if emitter:IsA("ParticleEmitter") then
					if emitter.Name == "ThrustCore" then
						emitter.Speed = if boosting then NumberRange.new(26, 34) else NumberRange.new(12, 16)
					elseif emitter.Name == "ThrustPlume" then
						emitter.Lifetime = if boosting then NumberRange.new(0.25, 0.4) else NumberRange.new(0.12, 0.2)
						emitter.Rate = if boosting then 180 else 90
					elseif emitter.Name == "ThrustSparks" then
						emitter.Rate = if boosting then 60 else 0
					end
				elseif emitter:IsA("PointLight") then
					emitter.Brightness = if boosting then 6 else 3
					emitter.Range = if boosting then 20 else 12
				end
			end
		end
		local shake = if speed > def.maxSpeed * 0.85 then (rng:NextNumber() - 0.5) * 0.15 else 0
		-- the camera rolls with the ship
		camera.CFrame = CFrame.lookAt(
			shipCf * (Vector3.new(-svx * 0.03, 3.2 + shake, 14) + shakeOffset),
			shipCf * Vector3.new(0, 1, -30),
			shipCf.UpVector
		)

		FlightController.Changed:Fire({
			distance = z,
			toBest = if recordBeaten then nil else bestDistance - z,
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
			race = if circuit
				then (function()
					local place, total = racePlace()
					return {
						place = place,
						total = total,
						toGo = circuit.length - z,
						circuit = circuit.name,
						lap = math.min(track.laps, z // lapLength + 1),
						laps = track.laps,
						lapTime = fmtTime(os.clock() - lapStart),
						bestLap = bestLap and fmtTime(bestLap),
					}
				end)()
				else nil,
			powerups = (function()
				local list = {}
				for id, untilAt in active do
					if untilAt > now then
						table.insert(list, `{Config.Powerups[id].icon} {math.ceil(untilAt - now)}s`)
					end
				end
				return table.concat(list, "")
			end)(),
		})
	end
	RunService:BindToRenderStep("Flight", Enum.RenderPriority.Camera.Value + 1, step)
end

function FlightController:Start() end

return FlightController
