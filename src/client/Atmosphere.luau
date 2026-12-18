-- Lighting, sky, atmosphere and post-processing (ART_DIRECTION.md). The client owns the look:
-- Atmosphere.lobby() in the mothership, Atmosphere.race(galaxyId) during a race,
-- Atmosphere.menu(on) softens the background behind menus, Atmosphere.boost(on) punches the colours.
-- (No Atmosphere: it makes Roblox ignore Lighting.Fog*, and it thins out at race altitude anyway.)

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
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

-- The mothership: space seen through the bay door, in the player's own sky (bought in the SHOP)
function Atmosphere.lobby()
	base()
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

-- A race: asteroids fade into the sky's horizon colour at the view distance. A circuit brings its
-- own sky, fog colour and grade (Config.Circuits), so every circuit looks clearly different.
function Atmosphere.race(galaxyId: string?, viewDistance: number, circuit: any?)
	base()
	local galaxy = Config.galaxy(if circuit and circuit.galaxy then circuit.galaxy else galaxyId)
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
end

-- The pre-race show aboard the mothership: the circuit's sky through the bay door and its colour
-- grade, so the players see where they're going before they launch
function Atmosphere.circuitSky(circuit)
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
