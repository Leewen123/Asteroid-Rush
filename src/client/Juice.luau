-- Screen-space game feel (ART_DIRECTION.md "Effects" / "Camera"):
--   Juice.pulse(color, strength, seconds)  edge vignette that fades (crash = red, shield hit...)
--   Juice.flash(color, alpha, seconds)     full-screen flash (checkpoints)
--   Juice.streaks(on)                      radial speed streaks at the screen edges (boost)
--   Juice.kick(fov)                        FOV punch that eases back (rings, checkpoints)
--   Juice.shake(amount, seconds)           camera shake that decays
--   Juice.camera(dt) -> (fovAdd, offset)   read by the flight camera every frame

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Juice = {}

local gui = Instance.new("ScreenGui")
gui.Name = "Juice"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 50
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

-- vignette: four edge bands, opaque at the screen edge and clear toward the middle
local edges = {}
for _, spec in
	{
		{ UDim2.fromScale(1, 0.35), UDim2.fromScale(0, 0), 90 },
		{ UDim2.fromScale(1, 0.35), UDim2.fromScale(0, 0.65), -90 },
		{ UDim2.fromScale(0.25, 1), UDim2.fromScale(0, 0), 0 },
		{ UDim2.fromScale(0.25, 1), UDim2.fromScale(0.75, 0), 180 },
	}
do
	local band = Instance.new("Frame")
	band.Size, band.Position = spec[1], spec[2]
	band.BorderSizePixel = 0
	band.BackgroundTransparency = 1
	band.Parent = gui
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = spec[3]
	gradient.Transparency = NumberSequence.new(0, 1)
	gradient.Parent = band
	table.insert(edges, band)
end

function Juice.pulse(color: Color3, strength: number?, seconds: number?)
	for _, band in edges do
		band.BackgroundColor3 = color
		band.BackgroundTransparency = 1 - (strength or 0.55)
		TweenService:Create(band, TweenInfo.new(seconds or 0.6, Enum.EasingStyle.Quad), {
			BackgroundTransparency = 1,
		}):Play()
	end
end

local flashFrame = Instance.new("Frame")
flashFrame.Size = UDim2.fromScale(1, 1)
flashFrame.BorderSizePixel = 0
flashFrame.BackgroundTransparency = 1
flashFrame.Parent = gui

function Juice.flash(color: Color3?, alpha: number?, seconds: number?)
	flashFrame.BackgroundColor3 = color or Color3.new(1, 1, 1)
	flashFrame.BackgroundTransparency = 1 - (alpha or 0.15)
	TweenService:Create(flashFrame, TweenInfo.new(seconds or 0.35), { BackgroundTransparency = 1 }):Play()
end

-- speed streaks: thin white lines rushing outward from the middle of the screen
local streaks = {}
local streaksOn = false
local rng = Random.new()
for _ = 1, 26 do
	local line = Instance.new("Frame")
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.BorderSizePixel = 0
	line.BackgroundColor3 = Color3.fromRGB(244, 246, 250)
	line.BackgroundTransparency = 1
	line.Parent = gui
	table.insert(streaks, { frame = line, angle = 0, r = 2, speed = 1 })
end

function Juice.streaks(on: boolean)
	streaksOn = on
end

local fovKick = 0
local shakeAmount, shakeUntil, shakeLength = 0, 0, 1

function Juice.kick(fov: number)
	fovKick = math.max(fovKick, fov)
end

function Juice.shake(amount: number, seconds: number)
	shakeAmount, shakeUntil, shakeLength = amount, os.clock() + seconds, seconds
end

-- (fov to add, camera-space offset) for this frame; decays the kick
function Juice.camera(dt: number): (number, Vector3)
	fovKick *= math.exp(-dt * 5)
	local left = shakeUntil - os.clock()
	local offset = Vector3.zero
	if left > 0 then
		local a = shakeAmount * (left / shakeLength)
		offset = Vector3.new(rng:NextNumber(-a, a), rng:NextNumber(-a, a), 0)
	end
	return fovKick, offset
end

RunService.RenderStepped:Connect(function(dt)
	for _, s in streaks do
		if s.r > 1.1 then
			if not streaksOn then
				s.frame.BackgroundTransparency = 1
				continue
			end
			-- respawn near the edge of a clear middle zone
			s.angle = rng:NextNumber(0, math.pi * 2)
			s.r = rng:NextNumber(0.45, 0.7)
			s.speed = rng:NextNumber(1.6, 2.6)
		end
		s.r += s.speed * dt
		local dir = Vector2.new(math.cos(s.angle), math.sin(s.angle))
		local f = s.frame
		f.Position = UDim2.fromScale(0.5 + dir.X * s.r * 0.6, 0.5 + dir.Y * s.r * 0.6)
		f.Size = UDim2.fromOffset(60 + s.r * 120, 2)
		f.Rotation = math.deg(s.angle)
		f.BackgroundTransparency = if streaksOn then 0.35 + s.r * 0.5 else 1
	end
end)

return Juice
