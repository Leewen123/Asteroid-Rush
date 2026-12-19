-- Race items, server side (Config.Items): who gets what from the blue rings, the shots in flight and
-- who they hit. RaceService calls update() every tick; clients only draw what these events say.
--
-- Server -> client (Remotes.Race):
--   "Item"    { id }                                        your ring was accepted: this is your item
--   "Shot"    { id, kind, owner, target?, x, y, z, speed }  a missile, bolt or mine appeared
--   "Used"    { name, kind }                                a rival raised a shield / hit hyperdrive
--   "ShotEnd" { id, kind, owner, target?, blocked? }        it's gone (target = who it hit)
--   "Wreck"   { name }                                      a racer crashed into something
-- A hit never eliminates: the ship explodes and flies on as a slow ghost for the respawn cooldown. A real player's own client decides
-- whether a shield or power-up absorbs the hit (it owns the flight, like every other collision).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local I = Config.Items

local RaceItems = {}

local rng = Random.new()
local nextId = 0

local function broadcast(race, kind: string, data: any)
	for _, r in race.racers do
		if r.player and r.player.Parent then
			Remotes.Race:FireClient(r.player, kind, data)
		end
	end
end

-- Weighted draw: the further back you are, the stronger the items (catch-up)
local function draw(race, racer): string
	local ahead, others = 0, 0
	for _, r in race.racers do
		if r ~= racer then
			others += 1
			if r.state == "done" or r.z > racer.z then
				ahead += 1
			end
		end
	end
	local back = if others > 0 then ahead / others else 0 -- 0 = leading, 1 = last
	local total, weights = 0, {}
	for i, item in I.list do
		local w = item.first + (item.last - item.first) * back
		if item.id == "Homing" and ahead == 0 then
			w = 0 -- nobody to chase
		end
		weights[i] = w
		total += w
	end
	local pick = rng:NextNumber(0, total)
	for i, item in I.list do
		pick -= weights[i]
		if pick <= 0 and weights[i] > 0 then
			return item.id
		end
	end
	return "Bolt"
end

-- The racer flying closest in front
local function nearestAhead(race, racer)
	local best = nil
	for _, r in race.racers do
		if r ~= racer and r.state == "flying" and r.z > racer.z and r.z - racer.z < I.homingRange then
			if not (racer.team and r.team == racer.team) and (not best or r.z < best.z) then
				best = r
			end
		end
	end
	return best
end

-- A player says they flew through a blue ring
function RaceItems.collect(race, racer)
	local now = os.clock()
	if racer.item or racer.state ~= "flying" or now < (racer.nextItemAt or 0) then
		return
	end
	local near = false
	for _, rowZ in race.itemRows do
		near = near or math.abs(racer.z - rowZ) < 160 -- (their position reaches us 5 times a second)
	end
	if not near then
		return
	end
	racer.item = draw(race, racer)
	racer.itemReadyAt = now + I.rollSeconds - 0.3 -- (a little slack for the network)
	racer.nextItemAt = now + I.rollSeconds
	Remotes.Race:FireClient(racer.player, "Item", { id = racer.item })
end

function RaceItems.use(race, racer, x: number?, y: number?, z: number?)
	local now = os.clock()
	local kind = racer.item
	if not kind or racer.state ~= "flying" or now < (racer.itemReadyAt or 0) then
		return
	end
	racer.item = nil
	-- fire from where the player sees their ship (kept close to where we know it is)
	local sx = if x then math.clamp(x, racer.x - 60, racer.x + 60) else racer.x
	local sy = if y then math.clamp(y, racer.y - 60, racer.y + 60) else racer.y
	local sz = if z then math.clamp(z, racer.z - 20, racer.z + 120) else racer.z

	if kind == "Shield" or kind == "Hyper" then
		if kind == "Shield" then
			racer.shieldUntil = now + I.shieldSeconds
		else
			racer.hyperUntil = now + I.hyperSeconds
		end
		broadcast(race, "Used", { name = racer.name, kind = kind })
		return
	end

	local target = if kind == "Homing" then nearestAhead(race, racer) else nil
	nextId += 1
	local shot = {
		id = nextId,
		kind = kind,
		owner = racer,
		target = target,
		x = sx,
		y = sy,
		z = if kind == "Mine" then sz - 12 else sz + 8,
		speed = if kind == "Homing" then I.homingSpeed elseif kind == "Bolt" then I.boltSpeed else 0,
		dies = now + (if kind == "Mine" then I.mineSeconds else I.shotSeconds),
	}
	race.shots[shot.id] = shot
	broadcast(race, "Shot", {
		id = shot.id,
		kind = kind,
		owner = racer.name,
		target = target and target.name,
		x = shot.x,
		y = shot.y,
		z = shot.z,
		speed = shot.speed,
	})
	-- a mine dropped with a missile on your tail takes the missile out
	if kind == "Mine" then
		for id, other in race.shots do
			if other.target == racer then
				race.shots[id] = nil
				race.shots[shot.id] = nil
				broadcast(
					race,
					"ShotEnd",
					{ id = id, kind = "Homing", owner = other.owner.name, intercepted = racer.name }
				)
				broadcast(race, "ShotEnd", { id = shot.id, kind = "Mine", owner = racer.name })
				break
			end
		end
	end
end

local function hit(race, shot, racer, now: number)
	race.shots[shot.id] = nil
	local blocked = now < (racer.hitSafeUntil or 0)
	if not racer.player then
		blocked = blocked or now < (racer.shieldUntil or 0)
	end
	if not blocked then
		racer.hitSafeUntil = now + I.hitSafeSeconds
		if not racer.player then
			racer.slowUntil = now + Config.Race.respawnCooldown
		end
	end
	broadcast(race, "ShotEnd", {
		id = shot.id,
		kind = shot.kind,
		owner = shot.owner.name,
		target = racer.name,
		blocked = blocked,
	})
end

-- How fast a bot flies right now (x its cruise speed)
function RaceItems.botPace(racer, now: number): number
	if now < (racer.slowUntil or 0) then
		return Config.Run.ghostSpeed
	end
	return if now < (racer.hyperUntil or 0) then 1.6 else 1
end

local function bots(race, now: number)
	for _, r in race.racers do
		if r.player or r.state ~= "flying" then
			continue
		end
		if r.item then
			if now >= r.useAt then
				-- don't gang up on a real player: one missile at a time, with a pause after a hit
				local target = if r.item == "Homing" then nearestAhead(race, r) else nil
				local busy = r.item == "Homing" and not target
				if target and target.player then
					busy = now < (target.hitSafeUntil or 0)
					for _, shot in race.shots do
						busy = busy or shot.target == target
					end
				end
				if busy then
					r.useAt = now + rng:NextNumber(1.5, 3)
				else
					RaceItems.use(race, r)
				end
			end
		elseif r.lastZ then
			for _, rowZ in race.itemRows do
				if r.lastZ < rowZ and r.z >= rowZ and rng:NextNumber() < I.botPickup then
					r.item = draw(race, r)
					r.itemReadyAt = now
					r.useAt = now + I.rollSeconds + rng:NextNumber(0.5, 5)
				end
			end
		end
	end
end

-- A racer crashed (free-for-all): no stop, a slow ghost for the cooldown
function RaceItems.wreck(race, racer, now: number)
	racer.crashes += 1
	racer.slowUntil = now + Config.Race.respawnCooldown
	racer.hitSafeUntil = math.max(racer.hitSafeUntil or 0, racer.slowUntil + 2)
	broadcast(race, "Wreck", { name = racer.name })
end

function RaceItems.start(race)
	race.shots = {}
	race.itemRows = Config.itemRows(race.circuit)
end

-- Once per server tick, after the racers moved
function RaceItems.update(race, dt: number, now: number)
	bots(race, now)
	for id, shot in race.shots do
		local before = shot.z
		shot.z += shot.speed * dt
		if now > shot.dies then
			race.shots[id] = nil
			broadcast(race, "ShotEnd", { id = id, kind = shot.kind, owner = shot.owner.name })
			continue
		end
		if shot.target then
			if shot.target.state ~= "flying" then
				shot.target = nil -- crashed or finished: the missile flies on straight
			elseif shot.z >= shot.target.z then
				hit(race, shot, shot.target, now)
				continue
			else
				-- steers toward the target, so it keeps a sensible line if it loses it
				local k = math.min(1, dt * 3)
				shot.x += (shot.target.x - shot.x) * k
				shot.y += (shot.target.y - shot.y) * k
				continue
			end
		end
		-- bolts and mines: a racer whose path crossed theirs during this tick, close enough sideways
		for _, r in race.racers do
			if r == shot.owner or r.state ~= "flying" or not r.lastZ then
				continue
			end
			local gap0, gap1 = before - r.lastZ, shot.z - r.z
			local crossed = if shot.speed > 0 then gap0 <= 0 and gap1 >= 0 else gap0 >= 0 and gap1 <= 0
			if crossed and Vector2.new(r.x - shot.x, r.y - shot.y).Magnitude < I.hitRadius then
				hit(race, shot, r, now)
				break
			end
		end
	end
	for _, r in race.racers do
		r.lastZ = r.z
	end
end

return RaceItems
