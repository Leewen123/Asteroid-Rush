-- Lighting, sky, atmosphere and post-processing (ART_DIRECTION.md). The client owns the look:
-- Atmosphere.lobby() in the mothership, Atmosphere.race(galaxyId) during a race,
-- Atmosphere.menu(on) softens the background behind menus, Atmosphere.boost(on) punches the colours.
-- (No Atmosphere: it makes Roblox ignore Lighting.Fog*, and it thins out at race altitude anyway.)

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)

local Atmosphere = {}

local P = Config.Palette

local function effect(className: string, name: string): any
	local e = Lighting:FindFirstChild(name)
	if e and e.ClassName ~= className then
		e:Destroy()
		e = nil
	end
	if not e then
		e = Instance.new(className)
		e.Name = name
		e.Parent = Lighting
	end
	return e
end

local function tween(instance: Instance, props, time: number?)
	TweenService:Create(instance, TweenInfo.new(time or 0.6, Enum.EasingStyle.Quad), props):Play()
end

local function setSky(faces)
	local sky = effect("Sky", "Sky")
	for face, id in faces do
		(sky :: any)["Skybox" .. face] = id
	end
	sky.StarCount = 0
	sky.CelestialBodiesShown = false
end

-- shared base: indigo ambient, cool rim light, tuned bloom and grading, no sun rays
local function base()
	Lighting.ClockTime = 14 -- skyboxes go black at night
	Lighting.Brightness = 2.2
	Lighting.Ambient = Color3.fromRGB(46, 46, 92)
	Lighting.OutdoorAmbient = Color3.fromRGB(74, 74, 140)
	Lighting.ColorShift_Top = P.cyan:Lerp(P.white, 0.6) -- a cool rim, not a teal wash
	Lighting.ColorShift_Bottom = P.indigo
	Lighting.EnvironmentDiffuseScale = 0.4
	Lighting.EnvironmentSpecularScale = 0.6
	Lighting.ExposureCompensation = 0.1
	Lighting.GlobalShadows = true
	local bloom = effect("BloomEffect", "Bloom")
	bloom.Intensity, bloom.Size, bloom.Threshold = 0.7, 28, 1.4
	local grade = effect("ColorCorrectionEffect", "Grade")
	grade.Saturation, grade.Contrast, grade.Brightness = 0.18, 0.12, 0.02
	grade.TintColor = Color3.fromRGB(242, 240, 255)
	local rays = effect("SunRaysEffect", "SunRays")
	rays.Intensity = 0
	local dof = effect("DepthOfFieldEffect", "DepthOfField")
	dof.Enabled = false
	dof.FarIntensity, dof.FocusDistance, dof.InFocusRadius, dof.NearIntensity = 0.35, 40, 30, 0
end

-- Circuit colour wash: a box of six big panels around the camera, just past the fog end, so they
-- render in the fog colour; half see-through, they tint the whole sky in the circuit's colour (dark
-- skyboxes can't be tinted by the colour grade alone)
local wash: Model? = nil
local washConn: RBXScriptConnection? = nil
local function setWash(color: Color3?, distance: number)
	if washConn then
		washConn:Disconnect()
		washConn = nil
	end
	if wash then
		wash:Destroy()
		wash = nil
	end
	if not color then
		return
	end
	local model = Instance.new("Model")
	model.Name = "SkyWash"
	local d = math.min(distance, 1000)
	local span = d * 2 + 0.2 -- (edges meet with a sub-pixel overlap: no visible seams)
	local center = Instance.new("Part")
	center.Name = "Center"
	center.Anchored, center.CanCollide, center.CanQuery, center.CanTouch = true, false, false, false
	center.Transparency = 1
	center.Size = Vector3.one
	center.Parent = model
	model.PrimaryPart = center
	for _, axis in { Vector3.xAxis, -Vector3.xAxis, Vector3.yAxis, -Vector3.yAxis, Vector3.zAxis, -Vector3.zAxis } do
		local panel = Instance.new("Part")
		panel.Name = "Panel"
		panel.Anchored, panel.CanCollide, panel.CanQuery, panel.CanTouch, panel.CastShadow =
			true, false, false, false, false
		panel.Size = Vector3.new(
			if axis.X ~= 0 then 0.2 else span,
			if axis.Y ~= 0 then 0.2 else span,
			if axis.Z ~= 0 then 0.2 else span
		)
		panel.CFrame = CFrame.new(axis * d)
		panel.Color = color
		panel.Transparency = 0.75
		panel.Material = Enum.Material.SmoothPlastic
		panel:SetAttribute("StyleKeep", true)
		panel.Parent = model
	end
	model.Parent = workspace
	wash = model
	washConn = RunService.RenderStepped:Connect(function()
		model:PivotTo(CFrame.new(workspace.CurrentCamera.CFrame.Position))
	end)
end

-- The mothership: space seen through the bay door, in the player's own sky (bought in the SHOP)
function Atmosphere.lobby()
	base()
	setWash(nil, 0)
	setSky(Config.galaxy(Players.LocalPlayer:GetAttribute("Galaxy") or "Indigo").sky)
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmo then
		atmo:Destroy() -- (an Atmosphere disables Lighting.Fog*; the races need fog)
	end
	Lighting.FogStart, Lighting.FogEnd = 100000, 100000
	-- the hub is bright and white: strong neutral ambient, a touch of exposure, white rim light
	Lighting.Ambient = Color3.fromRGB(118, 120, 132)
	Lighting.OutdoorAmbient = Color3.fromRGB(140, 142, 158)
	Lighting.ColorShift_Top = P.white
	Lighting.Brightness = 2
	Lighting.ExposureCompensation = -0.15
	-- white walls must not bloom: only neon crosses the threshold here
	local bloom = effect("BloomEffect", "Bloom")
	bloom.Intensity, bloom.Size, bloom.Threshold = 0.5, 24, 2.4
	local grade = effect("ColorCorrectionEffect", "Grade")
	grade.Saturation, grade.Contrast = 0.1, 0.08
	grade.TintColor = Color3.fromRGB(250, 250, 255)
end

-- The sky the player equipped in the SHOP, nil on the default one. It replaces the circuit's sky,
-- fog and grade on their own screen only.
local function equippedSky()
	local id = Players.LocalPlayer:GetAttribute("Galaxy")
	return if id and id ~= Config.Galaxies[1].id then Config.galaxy(id) else nil
end

-- A race: asteroids fade into the sky's horizon colour at the view distance. A circuit brings its
-- own sky, fog colour and grade (Config.Circuits), so every circuit looks clearly different, unless
-- the player equipped a sky.
function Atmosphere.race(galaxyId: string?, viewDistance: number, circuit: any?)
	base()
	local equipped = equippedSky()
	if equipped then
		circuit = nil
	end
	local galaxy = equipped or Config.galaxy(if circuit and circuit.galaxy then circuit.galaxy else galaxyId)
	setSky(galaxy.sky)
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmo then
		atmo:Destroy()
	end
	Lighting.FogColor = if circuit and circuit.fog then circuit.fog else galaxy.fog
	-- in open space: less tint so rocks stay grey-indigo and the hero ship stands out
	Lighting.ColorShift_Top = P.white
	local grade = effect("ColorCorrectionEffect", "Grade")
	grade.Saturation = 0.08
	if circuit and circuit.tint then
		grade.TintColor = circuit.tint
	end
	Lighting.FogStart, Lighting.FogEnd = viewDistance * 0.45, viewDistance
	setWash(circuit and circuit.fog or nil, viewDistance * 1.3)
end

-- The pre-race show aboard the mothership: the circuit's sky through the bay door and its colour
-- grade, so the players see where they're going before they launch (or their equipped sky)
function Atmosphere.circuitSky(circuit)
	local equipped = equippedSky()
	if equipped then
		setSky(equipped.sky)
		return
	end
	setSky(Config.galaxy(circuit.galaxy).sky)
	local grade = effect("ColorCorrectionEffect", "Grade")
	-- (a third of the race grade: the full tint turns the white hangar muddy)
	tween(grade, { TintColor = Color3.new(1, 1, 1):Lerp(circuit.tint or Color3.new(1, 1, 1), 0.35) }, 1)
end

-- Menus and the garage: blur the background a little so the UI and the ship pop
function Atmosphere.menu(on: boolean)
	local dof = effect("DepthOfFieldEffect", "DepthOfField")
	dof.Enabled = on
end

-- Boosting: colours punch up, back down when it ends
function Atmosphere.boost(on: boolean)
	local grade = effect("ColorCorrectionEffect", "Grade")
	tween(grade, { Saturation = if on then 0.25 else 0.08, Contrast = if on then 0.18 else 0.12 }, 0.25)
end

return Atmosphere
