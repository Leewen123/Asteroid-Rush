-- Blocky crew members for the mothership (plaza staff, ship shop mechanics, lounge pilots):
--   Crew.spawn(parent, opts) -> bot      build one (opts: vest, tablet, cap, pose, pos, heading)
--   bot.pos / bot.heading / bot.walking  set by whoever moves it; Crew animates the limbs
--   bot.pose = "stand" | "weld" | "sit" | "inspect"
--   Crew.say(bot, text, seconds)         speech bubble with a typewriter effect and gibberish blips
-- Social life (Crew.start): idle crew who meet chat with each other, and crew near the player
-- turn to greet them ("Nice race last time!"). Talking bots stop walking (bot.talkUntil).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)

local Crew = {}

local P = Config.Palette
local player = Players.LocalPlayer
local rng = Random.new()

local SKIN = {
	Color3.fromRGB(255, 220, 180),
	Color3.fromRGB(230, 180, 140),
	Color3.fromRGB(170, 120, 85),
	Color3.fromRGB(110, 75, 55),
}

-- what the last race did (set by HangarLifeController from FlightController.RaceOver)
Crew.lastRace = nil :: { place: number?, finished: boolean? }?

local bots = {}

-- crew are built at a 7-stud scale, then shrunk to a player's height
local S = 0.74

local function piece(model: Model, size: Vector3, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Size, p.Color = size * S, color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = model
	return p
end

function Crew.spawn(parent: Instance, opts)
	opts = opts or {}
	local model = Instance.new("Model")
	model.Name = "Crew"
	local suit = opts.suit or P.charcoal
	local bot = {
		model = model,
		thighL = piece(model, Vector3.new(0.9, 1.35, 0.9), suit),
		thighR = piece(model, Vector3.new(0.9, 1.35, 0.9), suit),
		shinL = piece(model, Vector3.new(0.85, 1.35, 0.85), suit),
		shinR = piece(model, Vector3.new(0.85, 1.35, 0.85), suit),
		bootL = piece(model, Vector3.new(0.9, 0.35, 1.2), P.charcoal),
		bootR = piece(model, Vector3.new(0.9, 0.35, 1.2), P.charcoal),
		armL = piece(model, Vector3.new(0.75, 2.2, 0.75), suit),
		armR = piece(model, Vector3.new(0.75, 2.2, 0.75), suit),
		handL = piece(model, Vector3.new(0.6, 0.6, 0.6), SKIN[1]),
		handR = piece(model, Vector3.new(0.6, 0.6, 0.6), SKIN[1]),
		body = piece(model, Vector3.new(2, 2.4, 1.2), suit),
		vest = piece(model, Vector3.new(2.05, 0.5, 1.25), opts.vest or P.cyan, Enum.Material.Neon),
		head = piece(model, Vector3.new(1.4, 1.4, 1.4), SKIN[rng:NextInteger(1, #SKIN)]),
		cap = piece(model, Vector3.new(1.5, 0.45, 1.5), opts.cap or P.white),
		visor = piece(model, Vector3.new(1.0, 0.2, 0.6), P.charcoal),
		eyeL = piece(model, Vector3.new(0.2, 0.28, 0.1), P.charcoal),
		eyeR = piece(model, Vector3.new(0.2, 0.28, 0.1), P.charcoal),
		mouth = piece(model, Vector3.new(0.5, 0.1, 0.1), P.charcoal),
		tablet = if opts.tablet then piece(model, Vector3.new(1, 1.3, 0.15), P.white) else nil,
		pos = opts.pos or Vector3.zero,
		heading = opts.heading or 0,
		homeHeading = opts.heading or 0, -- where it looks when nobody's around (watchers)
		watch = opts.watch, -- radius: turns to look at the nearest player (or crew) within it
		walking = false,
		speed = opts.speed or 6,
		phase = rng:NextNumber(0, 6),
		pose = opts.pose or "stand",
		talkUntil = 0,
		greetAt = 0,
		face = nil :: Vector3?,
		social = opts.social ~= false,
		name = opts.name,
		lines = opts.lines, -- own greetings (the shop clerk...)
		chatty = opts.chatty ~= false, -- chats with other crew
	}
	bot.handL.Color, bot.handR.Color = bot.head.Color, bot.head.Color
	bot.vest:SetAttribute("StyleReward", bot.vest.Color == P.orange) -- (orange neon is opt-in)
	for _, p in { bot.head, bot.handL, bot.handR } do
		p:SetAttribute("StyleKeep", true) -- skin tones stay natural
	end
	if bot.pose == "weld" then
		-- welding torch: sparks fly off the right hand
		local sparks = Instance.new("ParticleEmitter")
		sparks.Color = ColorSequence.new(P.white, P.orange)
		sparks.LightEmission = 1
		sparks.Size = NumberSequence.new(0.15, 0)
		sparks.Lifetime = NumberRange.new(0.2, 0.5)
		sparks.Speed = NumberRange.new(6, 12)
		sparks.SpreadAngle = Vector2.new(60, 60)
		sparks.Acceleration = Vector3.new(0, -30, 0)
		sparks.Rate = 40
		sparks.Parent = bot.handR
		local glow = Instance.new("PointLight")
		glow.Color, glow.Range, glow.Brightness = Color3.fromRGB(200, 230, 255), 10, 2
		glow.Parent = bot.handR
		bot.sparks, bot.glow = sparks, glow
	end
	model.Parent = parent
	table.insert(bots, bot)
	return bot
end

function Crew.remove(bot)
	local i = table.find(bots, bot)
	if i then
		table.remove(bots, i)
	end
	bot.model:Destroy()
end

-- Lay out the limbs for this frame. Legs have knees (thigh + shin + boot). Pose offsets:
-- standing hip 2.7 above bot.pos; sitting: bot.pos is the seat surface under the hips.
local LEG = 1.35
local function leg(hip: CFrame, thigh: number, knee: number, partsThigh: BasePart, partsShin: BasePart, boot: BasePart)
	local t = hip * CFrame.Angles(thigh, 0, 0)
	partsThigh.CFrame = t * CFrame.new(0, -LEG / 2, 0)
	local k = t * CFrame.new(0, -LEG, 0) * CFrame.Angles(knee, 0, 0)
	partsShin.CFrame = k * CFrame.new(0, -LEG / 2, 0)
	boot.CFrame = k * CFrame.new(0, -LEG - 0.1, -0.15) * CFrame.Angles(-(thigh + knee), 0, 0)
end

local function place(bot, t: number)
	local talking = os.clock() < bot.talkUntil
	local walking = bot.walking and not talking
	local w = t * bot.speed * 1.4 + bot.phase
	local swing = if walking then math.sin(w) * 0.55 else 0
	local bob = if walking then math.abs(math.sin(w)) * 0.12 else 0
	local root = CFrame.new(bot.pos + Vector3.new(0, bob, 0)) * CFrame.Angles(0, bot.heading, 0)
	local hipY = 2.7
	-- thigh / knee angles per leg (knee bends backward: negative)
	local tL, kL = swing, if walking then -math.max(0, math.sin(w + math.pi / 2)) * 0.7 else 0
	local tR, kR = -swing, if walking then -math.max(0, math.sin(w - math.pi / 2)) * 0.7 else 0
	local armL = CFrame.Angles(-swing * 0.8, 0, 0)
	local armR = CFrame.Angles(swing * 0.8, 0, 0)
	if bot.pose == "weld" then
		-- kneeling on the right knee, torch arm reaching forward and moving a little
		hipY = 1.55
		tL, kL = math.rad(90), math.rad(-90)
		tR, kR = 0, math.rad(-90)
		armR = CFrame.Angles(math.rad(-75 + math.sin(t * 3) * 8), 0, 0)
		armL = CFrame.Angles(math.rad(-30), 0, 0)
	elseif bot.pose == "sit" then
		hipY = 0.45
		tL, kL = math.rad(88), math.rad(-88)
		tR, kR = math.rad(88), math.rad(-88)
		armL = CFrame.Angles(math.rad(-25), 0, math.rad(8))
		armR = CFrame.Angles(math.rad(-25), 0, math.rad(-8))
	elseif bot.pose == "play" then
		-- hands on the arcade controls, a little jiggle
		armL = CFrame.Angles(math.rad(-60 + math.sin(t * 9) * 4), 0, 0)
		armR = CFrame.Angles(math.rad(-60 + math.sin(t * 11 + 1) * 5), 0, 0)
	elseif (bot.pose == "inspect" or bot.tablet) and not walking then
		-- tablet held up in front (while walking it's tucked under the left arm, see below)
		armL = CFrame.Angles(math.rad(-55), 0, 0)
		armR = CFrame.Angles(math.rad(-55), 0, math.rad(10))
	end
	if talking then
		-- hand gestures while talking
		armR = CFrame.Angles(math.rad(-50 + math.sin(t * 6 + bot.phase) * 25), 0, math.rad(-10))
	end
	local chest = hipY + 1.3
	leg(root * CFrame.new(-0.5, hipY, 0), tL, kL, bot.thighL, bot.shinL, bot.bootL)
	leg(root * CFrame.new(0.5, hipY, 0), tR, kR, bot.thighR, bot.shinR, bot.bootR)
	bot.body.CFrame = root * CFrame.new(0, chest, 0)
	bot.vest.CFrame = root * CFrame.new(0, chest + 0.3, 0)
	local shoulderL = root * CFrame.new(-1.4, chest + 1, 0) * armL
	local shoulderR = root * CFrame.new(1.4, chest + 1, 0) * armR
	bot.armL.CFrame = shoulderL * CFrame.new(0, -1.05, 0)
	bot.armR.CFrame = shoulderR * CFrame.new(0, -1.05, 0)
	bot.handL.CFrame = shoulderL * CFrame.new(0, -2.3, 0)
	bot.handR.CFrame = shoulderR * CFrame.new(0, -2.3, 0)
	bot.head.CFrame = root * CFrame.new(0, chest + 1.9, 0)
	bot.cap.CFrame = root * CFrame.new(0, chest + 2.7, 0)
	bot.visor.CFrame = root * CFrame.new(0, chest + 2.6, -0.9)
	bot.eyeL.CFrame = root * CFrame.new(-0.32, chest + 2, -0.71)
	bot.eyeR.CFrame = root * CFrame.new(0.32, chest + 2, -0.71)
	-- the mouth opens and closes while talking
	local open = if talking then 0.1 + math.abs(math.sin(t * 14)) * 0.25 else 0.1
	bot.mouth.Size = Vector3.new(0.5, open, 0.1) * S
	bot.mouth.CFrame = root * CFrame.new(0, chest + 1.55, -0.71)
	if bot.tablet then
		bot.tablet.CFrame = if walking
			then root * CFrame.new(-1.15, chest - 0.2, 0.1) * CFrame.Angles(0, math.rad(90), 0)
			else shoulderR * CFrame.new(-0.5, -2.2, -0.4) * CFrame.Angles(math.rad(60), 0, 0)
	end
	-- shrink the whole figure around its feet (bot.pos) to a player's height
	for _, p in bot.model:GetChildren() do
		if p:IsA("BasePart") then
			local rel = root:ToObjectSpace(p.CFrame)
			p.CFrame = root * (CFrame.new(rel.Position * S) * rel.Rotation)
		end
	end
end

-- Watchers (the clerk, the bartender...) turn to look at the nearest player within their radius,
-- else at a crew member close by, else back to their usual heading. Smooth turns.
local function watch(bot, dt: number)
	if not bot.watch or bot.walking then
		return
	end
	local target: Vector3? = nil
	local best = bot.watch
	for _, plr in Players:GetPlayers() do
		local r = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if r then
			local d = ((r.Position - bot.pos) * Vector3.new(1, 0, 1)).Magnitude
			if d < best then
				target, best = r.Position, d
			end
		end
	end
	if not target then
		local closest = 14
		for _, other in bots do
			if other ~= bot then
				local d = (other.pos - bot.pos).Magnitude
				if d < closest then
					target, closest = other.pos, d
				end
			end
		end
	end
	local want = bot.homeHeading
	if target then
		local d = target - bot.pos
		want = math.atan2(-d.X, -d.Z)
	end
	local diff = (want - bot.heading + math.pi) % (math.pi * 2) - math.pi
	bot.heading += diff * math.min(1, dt * 5)
end

-- Speech bubble over the head: white rounded box, charcoal text, typed out with blips
function Crew.say(bot, text: string, seconds: number?)
	seconds = seconds or math.clamp(#text * 0.07 + 1.6, 2.5, 5)
	bot.talkUntil = os.clock() + seconds :: number
	local old = bot.head:FindFirstChild("Bubble")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "Bubble"
	gui.Size = UDim2.fromOffset(math.clamp(#text * 8 + 30, 90, 260), 44)
	gui.StudsOffset = Vector3.new(0, 2.6, 0)
	gui.MaxDistance = 55
	gui.LightInfluence = 0
	gui.Parent = bot.head
	local box = Instance.new("Frame")
	box.Size = UDim2.fromScale(1, 1)
	box.BackgroundColor3 = P.white
	box.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = box
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness = P.charcoal, 2
	stroke.Parent = box
	local scale = Instance.new("UIScale")
	scale.Scale = 0.3
	scale.Parent = box
	TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -16, 1, -8)
	label.Position = UDim2.fromOffset(8, 4)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 15
	label.TextWrapped = true
	label.TextColor3 = P.charcoal
	label.Text = ""
	label.Parent = box
	local blip = Instance.new("Sound")
	blip.SoundId = Config.Sounds.voiceBlip
	blip.Volume = 0.25
	blip.RollOffMaxDistance = 50
	blip.Parent = bot.head
	local pitch = 1.3 + (bot.phase % 1) * 0.8 -- each crew member keeps their own voice
	task.spawn(function()
		for i = 1, #text do
			if not gui.Parent then
				return
			end
			label.Text = string.sub(text, 1, i)
			if i % 2 == 0 and string.sub(text, i, i):match("%a") then
				blip.PlaybackSpeed = pitch + rng:NextNumber(-0.15, 0.15)
				blip:Play()
			end
			task.wait(0.03)
		end
	end)
	task.delay(seconds, function()
		if gui.Parent then
			TweenService:Create(scale, TweenInfo.new(0.15), { Scale = 0 }):Play()
			task.wait(0.16)
			gui:Destroy()
			blip:Destroy()
		end
	end)
end

------------------------------------------------------------------ social life
local CHATS = {
	{ "Did you see that crash on the Comet loop?", "Third one today. The crowd loved it." },
	{ "Bay 4 needs a new thruster.", "On it after my break." },
	{ "The boss wants the deck spotless.", "With these pilots? Good luck." },
	{ "Who's leading the standings?", "Some rookie. Flies like a comet." },
	{ "Coffee machine's broken again.", "That's the third time this week!" },
	{ "Heard the Inferno track got a new climb.", "My stomach hurts just thinking about it." },
	{ "Nice weather out there today.", "We're in space, Kev." },
	{ "Shift ends in an hour.", "Then the night crew gets the fun races." },
}

local function greeting(): string
	local name = player.DisplayName
	local last = Crew.lastRace
	local ship = player:GetAttribute("Ship") or "ship"
	local trophies = player:GetAttribute("Trophies") or 0
	local lines = {
		`Good luck out there, {name}!`,
		`Your {ship} looks sharp today.`,
		"The RACE gate is straight ahead, pilot.",
		"Mind the rocks in the Ice Field!",
		`Hey {name}! Ready to fly?`,
	}
	if last then
		if last.place == 1 then
			table.insert(lines, `What a win, {name}! Everyone's talking about it.`)
			table.insert(lines, "First place! I knew you had it.")
		elseif last.finished then
			table.insert(lines, "Nice race last time!")
			table.insert(lines, `P{last.place or "?"}? Next time it's the podium.`)
		else
			table.insert(lines, "Rough crash out there. Happens to the best.")
		end
	end
	if trophies >= 50 then
		table.insert(lines, `{trophies} trophies? You're a legend here.`)
	end
	return lines[rng:NextInteger(1, #lines)]
end

local function faceTowards(bot, target: Vector3)
	local d = target - bot.pos
	if d.Magnitude > 0.1 then
		bot.heading = math.atan2(-d.X, -d.Z)
	end
end

local lastGreet = 0
local lastChat = 0
local function social()
	local now = os.clock()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	-- greet the player
	if root and now - lastGreet > 5 then
		for _, b in bots do
			if b.social and now >= b.talkUntil and now >= b.greetAt then
				local d = (root.Position - b.pos) * Vector3.new(1, 0, 1)
				if d.Magnitude < 10 then
					lastGreet, b.greetAt = now, now + 40
					b.face = root.Position
					Crew.say(b, if b.lines then b.lines[rng:NextInteger(1, #b.lines)] else greeting())
					break
				end
			end
		end
	end
	-- two idle crew close to each other chat
	if now - lastChat > 6 then
		lastChat = now
		for i, a in bots do
			for j = i + 1, #bots do
				local b = bots[j]
				if
					a.social
					and b.social
					and a.chatty
					and b.chatty
					and now >= a.talkUntil
					and now >= b.talkUntil
					and (a.pos - b.pos).Magnitude < 14
					and rng:NextNumber() < 0.5
				then
					local chat = CHATS[rng:NextInteger(1, #CHATS)]
					a.face, b.face = b.pos, a.pos
					local first = math.clamp(#chat[1] * 0.07 + 1.6, 2.5, 5)
					Crew.say(a, chat[1], first)
					b.talkUntil = now + first + 0.3 -- listens, then answers
					task.delay(first * 0.7, function()
						Crew.say(b, chat[2])
						a.talkUntil = os.clock() + 2
					end)
					return
				end
			end
		end
	end
end

local started = false
function Crew.start()
	if started then
		return
	end
	started = true
	local t, acc = 0, 0
	RunService.Heartbeat:Connect(function(dt)
		t += dt
		acc += dt
		for _, b in bots do
			if not (b.face and os.clock() < b.talkUntil) then
				watch(b, dt)
			end
		end
		if acc > 0.4 then
			acc = 0
			social()
		end
		for _, b in bots do
			if b.face and os.clock() < b.talkUntil then
				faceTowards(b, b.face)
			end
			place(b, t)
		end
	end)
end

return Crew
