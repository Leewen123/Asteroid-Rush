-- A small "onboard camera" loop of a race, drawn in 2D (the same look as the old lobby's big
-- screen, HangarLifeController's simulatedRace): chase cam behind a ship flying down the indigo
-- asteroid tube, rocks rushing at the camera, cyan tube brackets bending through the turns,
-- speed streaks and two rivals ahead. Used behind the main menu's PLAY button on hover.
--
-- RaceBroadcast.new(parent, width, height, focusX) builds it inside `parent` (sized in offsets,
-- width x height) and returns step(dt). `focusX` (0..1) is where the vanishing point sits.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local P = Config.Palette

local RaceBroadcast = {}

function RaceBroadcast.new(parent: GuiObject, W: number, H: number, focusX: number?): (number) -> ()
	local rng = Random.new()
	local view = Instance.new("Frame")
	view.Size = UDim2.fromScale(1, 1)
	view.BackgroundColor3 = Color3.new(1, 1, 1)
	view.BorderSizePixel = 0
	view.ClipsDescendants = true
	view.Parent = parent
	local sky = Instance.new("UIGradient")
	sky.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(22, 22, 70)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(52, 50, 140)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(18, 18, 58)),
	})
	sky.Rotation = 90
	sky.Parent = view

	local function box(size: Vector2, color: Color3, z: number, round: boolean?): Frame
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Size = UDim2.fromOffset(size.X, size.Y)
		f.BackgroundColor3 = color
		f.BorderSizePixel = 0
		f.ZIndex = z
		f.Parent = view
		if round then
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0.5, 0)
			c.Parent = f
		end
		return f
	end
	for _ = 1, 30 do
		local star = box(Vector2.new(2, 2), P.white, 1, true)
		star.Position = UDim2.fromOffset(rng:NextNumber(0, W), rng:NextNumber(0, H))
		star.BackgroundTransparency = rng:NextNumber(0.1, 0.6)
	end

	-- projection: tube space (x right, y up, z ahead) -> screen; the far end sways with the turns
	local FAR, FOCAL = 600, H * 1.6
	local cx, cy = W * (focusX or 0.5), H * 0.48
	local curve = 0
	local function project(x: number, y: number, z: number): (number, number, number)
		local k = FOCAL / math.max(z, 1)
		local bend = curve * (z / FAR) ^ 2 * W * 0.3
		return cx + x * k + bend, cy - y * k, k
	end

	-- rocks
	local ROCK_COLORS = { Color3.fromRGB(112, 112, 168), Color3.fromRGB(128, 116, 186), Color3.fromRGB(88, 88, 112) }
	local rocks = {}
	local function resetRock(rock)
		rock.x, rock.y = rng:NextNumber(-90, 90), rng:NextNumber(-55, 55)
		rock.r = rng:NextNumber(3, 9)
		rock.z = FAR
	end
	for _ = 1, 18 do
		local f = box(Vector2.new(10, 10), ROCK_COLORS[rng:NextInteger(1, 3)], 3)
		local shade = Instance.new("UIGradient")
		shade.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(205, 205, 222))
		shade.Rotation = 45
		shade.Parent = f
		local rock = { f = f, x = 0, y = 0, z = 0, r = 6, spin = rng:NextNumber(-90, 90) }
		resetRock(rock)
		rock.z = rng:NextNumber(20, FAR)
		table.insert(rocks, rock)
	end

	-- tube corner brackets every 60 units; every 5th is a full checkpoint arch
	local TX, TY = 80, 50
	local brackets = {}
	for k = 0, 9 do
		local pieces = {}
		for _ = 1, 8 do
			table.insert(pieces, box(Vector2.new(4, 4), P.cyan, 2))
		end
		table.insert(brackets, { pieces = pieces, z = k * 60 + 20, n = k })
	end

	-- speed streaks
	local streaks = {}
	for _ = 1, 10 do
		table.insert(
			streaks,
			{ f = box(Vector2.new(40, 2), P.white, 4), a = rng:NextNumber(0, math.pi * 2), r = rng:NextNumber(0.2, 1) }
		)
	end

	-- ships seen from behind (wings, hull, fin, canopy, two engines)
	local function shipSprite(color: Color3, z: number): Frame
		local root = Instance.new("Frame")
		root.AnchorPoint = Vector2.new(0.5, 0.5)
		root.Size = UDim2.fromOffset(120, 50)
		root.BackgroundTransparency = 1
		root.ZIndex = z
		root.Parent = view
		Instance.new("UIScale").Parent = root
		local function bit(sz: Vector2, pos: Vector2, c: Color3, round: boolean?)
			local f = Instance.new("Frame")
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.Size = UDim2.fromOffset(sz.X, sz.Y)
			f.Position = UDim2.fromOffset(pos.X, pos.Y)
			f.BackgroundColor3 = c
			f.BorderSizePixel = 0
			f.ZIndex = z
			f.Parent = root
			if round then
				local cr = Instance.new("UICorner")
				cr.CornerRadius = UDim.new(0.5, 0)
				cr.Parent = f
			end
		end
		bit(Vector2.new(116, 6), Vector2.new(60, 30), color)
		bit(Vector2.new(30, 20), Vector2.new(60, 26), color)
		bit(Vector2.new(6, 18), Vector2.new(60, 12), P.charcoal)
		bit(Vector2.new(14, 6), Vector2.new(60, 20), P.cyan)
		bit(Vector2.new(12, 12), Vector2.new(52, 34), P.cyan, true)
		bit(Vector2.new(12, 12), Vector2.new(68, 34), P.cyan, true)
		return root
	end
	local rivals = {}
	for i = 1, 2 do
		local paint = Config.Paints[rng:NextInteger(2, #Config.Paints)]
		table.insert(rivals, {
			sprite = shipSprite(paint.color or P.red, 5),
			x = rng:NextNumber(-40, 40),
			y = rng:NextNumber(-20, 20),
			ahead = 140 + i * 90,
			phase = rng:NextNumber(0, 6.28),
		})
	end
	local hero = shipSprite(P.red, 8)
	local heroScale = H / 70 * 0.55
	hero:FindFirstChildOfClass("UIScale").Scale = heroScale

	local t, travelled = 0, 0
	return function(dt: number)
		t += dt
		local speed = 260
		travelled += speed * dt
		curve = math.sin(travelled / 900) * 0.8
		for _, rock in rocks do
			rock.z -= speed * dt
			if rock.z < 8 then
				resetRock(rock)
			end
			local sx, sy, k = project(rock.x, rock.y, rock.z)
			local size = rock.r * 2 * k
			rock.f.Position = UDim2.fromOffset(sx, sy)
			rock.f.Size = UDim2.fromOffset(size, size * 0.85)
			rock.f.Rotation = rock.spin + rock.z * 0.2
			rock.f.ZIndex = if rock.z < 60 then 7 else 3
			rock.f.BackgroundTransparency = math.clamp((rock.z - FAR * 0.7) / (FAR * 0.3), 0, 1)
		end
		for _, br in brackets do
			br.z -= speed * dt
			if br.z < 10 then
				br.z += 600
				br.n += 10
			end
			local arch = br.n % 5 == 0
			local fade = math.clamp((br.z - FAR * 0.75) / (FAR * 0.25), 0, 1)
			for ci, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
				local sx, sy, k = project(c[1] * TX, c[2] * TY, br.z)
				local long = (if arch then TX else 14) * k
				local tall = (if arch then TY else 14) * k
				local thick = math.max(1.5, (if arch then 2.2 else 1.2) * k)
				local hBar, vBar = br.pieces[ci * 2 - 1], br.pieces[ci * 2]
				hBar.Size = UDim2.fromOffset(long, thick)
				hBar.Position = UDim2.fromOffset(sx - c[1] * long / 2, sy)
				vBar.Size = UDim2.fromOffset(thick, tall)
				vBar.Position = UDim2.fromOffset(sx, sy + c[2] * tall / 2)
				hBar.BackgroundTransparency, vBar.BackgroundTransparency = fade, fade
			end
		end
		for _, st in streaks do
			st.r += dt * 1.6
			if st.r > 1.2 then
				st.a, st.r = rng:NextNumber(0, math.pi * 2), 0.25
			end
			local d = Vector2.new(math.cos(st.a), math.sin(st.a))
			st.f.Position = UDim2.fromOffset(cx + d.X * st.r * W * 0.4, cy + d.Y * st.r * H * 0.7)
			st.f.Size = UDim2.fromOffset(20 + st.r * 60, 2)
			st.f.Rotation = math.deg(st.a)
			st.f.BackgroundTransparency = 0.3 + st.r * 0.5
		end
		for _, r in rivals do
			r.ahead += math.sin(t * 0.5 + r.phase) * dt * 30
			local wx = r.x + math.sin(t * 0.9 + r.phase) * 20
			local sx, sy, k = project(wx, r.y, r.ahead)
			r.sprite.Position = UDim2.fromOffset(sx, sy)
			r.sprite:FindFirstChildOfClass("UIScale").Scale = math.clamp(k * 0.25, 0.05, 0.6)
			r.sprite.Rotation = math.sin(t * 0.9 + r.phase) * 12
		end
		-- your ship banks with the turns and weaves a little
		hero.Rotation = -curve * 14 + math.sin(t * 1.3) * 5
		hero.Position = UDim2.fromOffset(cx + math.sin(t * 0.7) * W * 0.05 - curve * 20, H * 0.72)
	end
end

return RaceBroadcast
