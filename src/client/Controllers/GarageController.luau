-- The garage: customizing your ship in 3D, in the mothership's hangar. The camera flies to the
-- display platform and orbits your ship (◀ ▶ turn it, the wheel zooms) while the side panel
-- (UiController) switches ships, paints and decorations.
--
-- BUILD mode (modular parts, Build a Boat style): pick a part and a colour, click on the ship to
-- snap it there (on the grid, against the face you clicked), R rotates it, the DELETE tool removes
-- parts, UNDO, CLEAR, SAVE (the server validates and stores it per ship). A see-through preview
-- follows the mouse.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local HangarController = require(script.Parent.HangarController)

local player = Players.LocalPlayer

local GarageController = {}
GarageController.Changed = Instance.new("BindableEvent") -- build state changed (UI refresh)

local open = false
-- the orbit starts on the deck side (in front of the glass wall), the ship seen three-quarter
local yaw, pitch, zoom = math.rad(215), math.rad(18), 40
local dragging = false -- right mouse button held
local hidden: { BasePart } = {} -- parts hidden while in the garage
local building = false
local tool = "place" -- or "delete"
local partId = "Block"
local colorIndex = 1
local rotation = 0
local parts = {} -- the build being edited: { { k, x, y, z, r, c } }
local history = {} -- undo stack of builds
local saved = "[]" -- last saved build (JSON) to tell unsaved changes
local preview: BasePart? = nil
local conns: { RBXScriptConnection } = {}

local function decodeBuild(): { any }
	local ok, list = pcall(HttpService.JSONDecode, HttpService, player:GetAttribute("Build") or "[]")
	return if ok and typeof(list) == "table" then list else {}
end

local function refresh()
	HangarController:ShowShip(player:GetAttribute("Ship"), if building then parts else nil)
	GarageController.Changed:Fire()
end

function GarageController:IsOpen(): boolean
	return open
end

function GarageController:State()
	return {
		building = building,
		tool = tool,
		partId = partId,
		colorIndex = colorIndex,
		count = #parts,
		max = Config.BuildMax,
		unsaved = HttpService:JSONEncode(parts) ~= saved,
	}
end

function GarageController:Rotate(dir: number)
	yaw += dir * math.rad(45)
end

function GarageController:Zoom(dir: number)
	zoom = math.clamp(zoom + dir * 6, 16, 80)
end

-- where a click lands: the ship-space centre for the new part (snapped), or the part under the mouse
local function aim(): (Vector3?, BasePart?)
	local model, base, scale = HangarController:GetDisplay()
	if not model then
		return nil, nil
	end
	local mouse = UserInputService:GetMouseLocation()
	local ray = workspace.CurrentCamera:ViewportPointToRay(mouse.X, mouse.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { model }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 300, params)
	if not hit then
		return nil, nil
	end
	local kind = Config.buildPart(partId)
	local localHit = base:PointToObjectSpace(hit.Position) / scale
	local localNormal = base:VectorToObjectSpace(hit.Normal)
	-- push the new part out along the face normal by half its size on that axis
	local size = (kind and kind.size or Vector3.one)
	if rotation % 2 == 1 then
		size = Vector3.new(size.Z, size.Y, size.X)
	end
	local half = math.abs(localNormal.X) * size.X / 2
		+ math.abs(localNormal.Y) * size.Y / 2
		+ math.abs(localNormal.Z) * size.Z / 2
	local centre = localHit + localNormal * half
	local g = Config.BuildGrid
	local reach = Config.BuildReach
	local function snap(v: number)
		return math.clamp(math.round(v / g) * g, -reach, reach)
	end
	return Vector3.new(snap(centre.X), snap(centre.Y), snap(centre.Z)), hit.Instance :: BasePart
end

local function push()
	table.insert(history, HttpService:JSONEncode(parts))
	if #history > 40 then
		table.remove(history, 1)
	end
end

local function click()
	local centre, hitPart = aim()
	if tool == "delete" then
		local index = hitPart and hitPart:GetAttribute("BuildIndex")
		if index and parts[index] then
			push()
			table.remove(parts, index)
			refresh()
		end
		return
	end
	if not centre then
		return
	end
	if #parts >= Config.BuildMax then
		return
	end
	push()
	table.insert(parts, { k = partId, x = centre.X, y = centre.Y, z = centre.Z, r = rotation, c = colorIndex })
	refresh()
end

local function updatePreview()
	if not building or tool ~= "place" then
		if preview then
			preview.Transparency = 1
		end
		return
	end
	local kind = Config.buildPart(partId)
	local model, base, scale = HangarController:GetDisplay()
	local centre = aim()
	if not kind or not model or not centre then
		if preview then
			preview.Transparency = 1
		end
		return
	end
	if not preview then
		local p = Instance.new("Part")
		p.Name = "BuildPreview"
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		p.Material = Enum.Material.ForceField
		p.Parent = workspace
		preview = p
	end
	local p = preview :: BasePart
	p.Shape = if kind.shape == "Ball" then Enum.PartType.Ball else Enum.PartType.Block
	p.Size = kind.size * scale
	p.Color = kind.fixedColor or Config.BuildColors[colorIndex]
	p.Transparency = 0.2
	p.CFrame = base * CFrame.new(centre * scale) * CFrame.Angles(0, rotation * math.pi / 2, 0)
end

function GarageController:SetBuilding(on: boolean)
	building = on
	if on then
		parts = decodeBuild()
		saved = HttpService:JSONEncode(parts)
		history = {}
	end
	refresh()
end

function GarageController:SetTool(t: string)
	tool = t
	GarageController.Changed:Fire()
end

function GarageController:SetPart(id: string)
	partId = id
	tool = "place"
	GarageController.Changed:Fire()
end

function GarageController:SetColor(i: number)
	colorIndex = i
	GarageController.Changed:Fire()
end

function GarageController:RotatePart()
	rotation = (rotation + 1) % 4
end

function GarageController:Undo()
	local last = table.remove(history)
	if last then
		parts = HttpService:JSONDecode(last)
		refresh()
	end
end

function GarageController:Clear()
	push()
	parts = {}
	refresh()
end

function GarageController:Save(): (boolean, string)
	local ok, message = Remotes.Request:InvokeServer("Build", parts)
	if ok then
		saved = HttpService:JSONEncode(parts)
	end
	GarageController.Changed:Fire()
	return ok, message
end

function GarageController:Enter()
	if open then
		return
	end
	open = true
	HangarController.holdSpin = true
	-- see all around the ship: hide (on this screen only) the glass wall, its frame bars, and the
	-- crates and posts near the display platform
	table.clear(hidden)
	local lobby = workspace:FindFirstChild("Lobby")
	if lobby then
		local _, base = HangarController:GetDisplay()
		for _, p in lobby:GetDescendants() do
			if p:IsA("BasePart") then
				local glass = string.find(p.Name, "Glass") ~= nil
				local nearProp = p.Name == "Crate" and (p.Position - base.Position).Magnitude < 60
				if glass or nearProp then
					p.LocalTransparencyModifier = 1
					table.insert(hidden, p)
				end
			end
		end
	end
	if player.Character then
		for _, p in player.Character:GetDescendants() do
			if p:IsA("BasePart") then
				p.LocalTransparencyModifier = 1
				table.insert(hidden, p)
			end
		end
	end
	if player.Character then
		for _, p in player.Character:GetDescendants() do
			if p:IsA("BasePart") then
				p.LocalTransparencyModifier = 1
				table.insert(hidden, p)
			end
		end
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.Anchored = true
	end
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	-- fly from where the camera is to the orbit around the ship
	local from = camera.CFrame
	local t0 = os.clock()
	RunService:BindToRenderStep("Garage", Enum.RenderPriority.Camera.Value + 1, function()
		local _, base = HangarController:GetDisplay()
		local focus = base.Position
		local offset = CFrame.Angles(0, yaw, 0) * CFrame.Angles(-pitch, 0, 0) * Vector3.new(0, 0, zoom)
		-- the camera slides right so the ship sits in the free left part of the screen (the panel
		-- covers the right side)
		-- keep the camera inside the hangar walls (pull it in along its ray if it would go through)
		local eye = focus + offset
		local half = Config.Hangar.size / 2 - Vector3.new(3, 3, 3)
		local t = 1
		for _, axis in { "X", "Z" } do
			local v = (eye :: any)[axis]
			local f = (focus :: any)[axis]
			local limit = (half :: any)[axis]
			if math.abs(v) > limit and math.abs(v - f) > 0.01 then
				t = math.min(t, ((if v > 0 then limit else -limit) - f) / (v - f))
			end
		end
		eye = focus + offset * math.max(t, 0.3)
		eye = Vector3.new(eye.X, math.min(eye.Y, Config.Hangar.size.Y - 3), eye.Z)
		local target = CFrame.lookAt(eye, focus) * CFrame.new((eye - focus).Magnitude * 0.28, 0, 0)
		local k = math.clamp((os.clock() - t0) / 0.8, 0, 1)
		k = k * k * (3 - 2 * k)
		camera.CFrame = from:Lerp(target, k)
		-- the camera never goes behind the glass wall (it would look through its frame)
		-- (full 360: the glass wall and the props around the ship are hidden while in the garage)
		updatePreview()
	end)
	table.insert(
		conns,
		UserInputService.InputBegan:Connect(function(input, processed)
			if processed then
				return
			end
			if input.UserInputType == Enum.UserInputType.MouseButton1 and building then
				click()
			elseif input.KeyCode == Enum.KeyCode.R and building then
				GarageController:RotatePart()
			elseif input.KeyCode == Enum.KeyCode.Left or input.KeyCode == Enum.KeyCode.A then
				GarageController:Rotate(-1)
			elseif input.KeyCode == Enum.KeyCode.Right or input.KeyCode == Enum.KeyCode.D then
				GarageController:Rotate(1)
			end
		end)
	)
	table.insert(
		conns,
		UserInputService.InputChanged:Connect(function(input, processed)
			if not processed and input.UserInputType == Enum.UserInputType.MouseWheel then
				GarageController:Zoom(-input.Position.Z)
			elseif dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
				-- right-click drag turns the view around the ship
				yaw -= input.Delta.X * 0.008
				pitch = math.clamp(pitch + input.Delta.Y * 0.005, math.rad(-5), math.rad(80))
			end
		end)
	)
	table.insert(
		conns,
		UserInputService.InputBegan:Connect(function(input, processed)
			if not processed and input.UserInputType == Enum.UserInputType.MouseButton2 then
				dragging = true
				UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
			end
		end)
	)
	table.insert(
		conns,
		UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton2 then
				dragging = false
				UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			end
		end)
	)
	-- purchases while in the garage rebuild the ship here
	for _, attribute in { "Ship", "Paint", "Decor", "Build" } do
		table.insert(
			conns,
			player:GetAttributeChangedSignal(attribute):Connect(function()
				if attribute == "Ship" and building then
					parts = decodeBuild()
					saved = HttpService:JSONEncode(parts)
				end
				refresh()
			end)
		)
	end
	refresh()
end

function GarageController:Exit()
	if not open then
		return
	end
	open = false
	building = false
	dragging = false
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	RunService:UnbindFromRenderStep("Garage")
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
	if preview then
		preview:Destroy()
		preview = nil
	end
	HangarController.holdSpin = false
	for _, p in hidden do
		p.LocalTransparencyModifier = 0
	end
	table.clear(hidden)
	HangarController:ShowShip(player:GetAttribute("Ship"))
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Custom
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.Anchored = false
	end
end

function GarageController:Start() end

return GarageController
