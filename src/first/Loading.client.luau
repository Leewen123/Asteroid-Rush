-- Loading screen (ReplicatedFirst: runs before anything else on the client).
-- Covers the screen until the lobby has streamed in, its assets are preloaded, the character has
-- spawned and the client controllers have started, so players never see the world half built.
-- Self-contained on purpose: ReplicatedStorage may not have replicated yet when this runs.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local INDIGO = Color3.fromRGB(38, 38, 110)
local CHARCOAL = Color3.fromRGB(30, 31, 38)
local CYAN = Color3.fromRGB(63, 224, 240)
local ORANGE = Color3.fromRGB(255, 165, 31)
local WHITE = Color3.fromRGB(244, 246, 250)
local MIN_TIME, MAX_TIME = 3, 45

local function new(class: string, props: { [string]: any }): any
	local inst = Instance.new(class)
	for k, v in props do
		if k ~= "Parent" then
			(inst :: any)[k] = v
		end
	end
	inst.Parent = props.Parent
	return inst
end
local function round(parent: Instance, r: number)
	new("UICorner", { CornerRadius = UDim.new(0, r), Parent = parent })
end

local gui = new("ScreenGui", {
	Name = "Loading",
	IgnoreGuiInset = true,
	ResetOnSpawn = false,
	DisplayOrder = 1000,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})
ReplicatedFirst:RemoveDefaultLoadingScreen()

local bg = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0, Parent = gui })
new("UIGradient", {
	Rotation = 90,
	Color = ColorSequence.new(INDIGO, CHARCOAL),
	Parent = bg,
})

-- drifting stars
local stars = {}
local rng = Random.new()
for i = 1, 70 do
	local s = rng:NextNumber(2, 5)
	local star = new("Frame", {
		Size = UDim2.fromOffset(s, s),
		Position = UDim2.fromScale(rng:NextNumber(), rng:NextNumber()),
		BackgroundColor3 = i % 7 == 0 and CYAN or WHITE,
		BackgroundTransparency = rng:NextNumber(0.2, 0.7),
		BorderSizePixel = 0,
		Parent = bg,
	})
	round(star, 4)
	stars[i] = { frame = star, speed = s * 0.012 }
end

new("TextLabel", {
	Size = UDim2.new(1, 0, 0, 90),
	Position = UDim2.fromScale(0, 0.34),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 64,
	TextColor3 = WHITE,
	Text = ("ASTEROID RUSH"):gsub(".", "%0 "),
	Parent = bg,
})
new("Frame", {
	Size = UDim2.fromOffset(260, 3),
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0.34, 88),
	BackgroundColor3 = CYAN,
	BorderSizePixel = 0,
	Parent = bg,
})

local track = new("Frame", {
	Size = UDim2.fromOffset(420, 22),
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.58),
	BackgroundColor3 = Color3.fromRGB(18, 18, 26),
	BorderSizePixel = 0,
	Parent = bg,
})
round(track, 11)
new("UIStroke", { Color = WHITE, Thickness = 3, Transparency = 0.6, Parent = track })
local fill = new("Frame", {
	Size = UDim2.fromScale(0.02, 1),
	BackgroundColor3 = ORANGE,
	BorderSizePixel = 0,
	Parent = track,
})
round(fill, 11)

local status = new("TextLabel", {
	Size = UDim2.new(1, 0, 0, 26),
	Position = UDim2.new(0, 0, 0.58, 34),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 20,
	TextColor3 = WHITE,
	TextTransparency = 0.2,
	Text = "PREPARING THE HANGAR",
	Parent = bg,
})
local TIPS = {
	"Tip: a fork in the track? Lean into the route you want.",
	"Tip: the BOOST route is faster, the SAFE route has fewer rocks.",
	"Tip: grab crystals for credits, shields save you from one hit.",
	"Tip: come back every day for a bigger free gift.",
	"Tip: upgrade your ship in the hangar to climb the trophy road.",
}
local tip = new("TextLabel", {
	Size = UDim2.new(1, -40, 0, 24),
	Position = UDim2.new(0, 20, 1, -60),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	TextSize = 18,
	TextColor3 = WHITE,
	TextTransparency = 0.35,
	Text = TIPS[rng:NextInteger(1, #TIPS)],
	Parent = bg,
})

-- animation: stars drift left, the bar eases toward the real progress, tips rotate
local progress, shown, started = 0, 0.02, os.clock()
local nextTip = started + 4
local anim = RunService.RenderStepped:Connect(function(dt)
	for _, s in stars do
		local p = s.frame.Position
		local x = p.X.Scale - s.speed * dt
		s.frame.Position = UDim2.fromScale(x < 0 and 1 or x, p.Y.Scale)
	end
	shown += (math.max(progress, shown) - shown) * math.min(1, dt * 6)
	fill.Size = UDim2.fromScale(math.clamp(shown, 0.02, 1), 1)
	if os.clock() > nextTip then
		nextTip = os.clock() + 4
		tip.Text = TIPS[rng:NextInteger(1, #TIPS)]
	end
end)

local function step(p: number, text: string)
	progress = math.max(progress, p)
	status.Text = text
end
local function timedOut()
	return os.clock() - started > MAX_TIME
end

-- 1. the place itself
if not game:IsLoaded() then
	game.Loaded:Wait()
end
step(0.1, "LOADING THE MOTHERSHIP")

-- 2. the lobby the server builds
workspace:WaitForChild("Lobby", MAX_TIME)
step(0.2, "LOADING THE MOTHERSHIP")

-- 3. the character (and, with streaming on, the area around the spawn)
if not player.Character and not timedOut() then
	player.CharacterAdded:Wait()
end
local character = player.Character
local root = character and character:WaitForChild("HumanoidRootPart", 10)
if workspace.StreamingEnabled and root then
	pcall(function()
		player:RequestStreamAroundAsync((root :: BasePart).Position, 10)
	end)
end
step(0.3, "SPAWNING YOUR PILOT")

-- 4. the client controllers and the worlds they build (crew, showroom, hub UI)
while not player:GetAttribute("ClientReady") and not timedOut() do
	task.wait(0.1)
end
for _, name in { "HangarLife", "HangarClient" } do
	workspace:WaitForChild(name, 8)
end
step(0.4, "BUILDING THE HANGAR")

-- 5. preload every asset in use (meshes, textures, decals, sounds, sky, UI images)
local function preload()
	local targets = { workspace, game:GetService("Lighting"), game:GetService("SoundService") }
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if playerGui then
		table.insert(targets, playerGui)
	end
	local finished = false
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(targets)
		end)
		finished = true
	end)
	local peak = 1
	while not finished and not timedOut() do
		local queue = ContentProvider.RequestQueueSize
		peak = math.max(peak, queue)
		step(0.4 + 0.45 * (1 - queue / peak), "LOADING ASSETS")
		task.wait(0.1)
	end
end
preload()
-- a second pass picks up anything built while the first one ran
preload()

-- 6. settle: nothing left in the download queue for a full second
step(0.9, "ALMOST THERE")
local quietSince = os.clock()
while not timedOut() do
	if ContentProvider.RequestQueueSize > 0 then
		quietSince = os.clock()
	elseif os.clock() - quietSince > 1 then
		break
	end
	task.wait(0.1)
end
while os.clock() - started < MIN_TIME do
	task.wait(0.05)
end
step(1, "READY")
task.wait(0.35)

-- fade out
local info = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
TweenService:Create(bg, info, { BackgroundTransparency = 1 }):Play()
for _, d in bg:GetDescendants() do
	if d:IsA("TextLabel") then
		TweenService:Create(d, info, { TextTransparency = 1 }):Play()
	elseif d:IsA("Frame") then
		TweenService:Create(d, info, { BackgroundTransparency = 1 }):Play()
	elseif d:IsA("UIStroke") then
		TweenService:Create(d, info, { Transparency = 1 }):Play()
	end
end
task.wait(0.65)
anim:Disconnect()
gui:Destroy()
