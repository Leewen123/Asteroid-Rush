-- Safe reads and writes of one player's saved profile. Every access goes through UpdateAsync with a
-- session lock in the key's metadata, so two servers can never overwrite each other:
--   load  reads the profile and takes the lock; "locked" while another session still holds it
--   save  only writes while we hold the lock; "lost" when another session took over
-- A failed load returns "error": the caller must then never save what it made up instead.

local ProfileStore = {}

ProfileStore.LOCK_SECONDS = 180 -- a lock not refreshed for this long is dead (crashed server)

local function metadata(info): { [string]: any }
	return if info then table.clone(info:GetMetadata()) else {}
end

-- status: "ok" (data) | "locked" | "error" (message)
function ProfileStore.load(store, key: string, userId: number, token: string, default: any): (string, any)
	local status, data = "error", nil
	local ok, err = pcall(function()
		store:UpdateAsync(key, function(value, info)
			local meta = metadata(info)
			if meta.Lock and meta.Lock ~= token and os.time() - (meta.LockAt or 0) < ProfileStore.LOCK_SECONDS then
				status, data = "locked", nil
				return nil
			end
			meta.Lock, meta.LockAt = token, os.time()
			status, data = "ok", if value == nil then default else value
			return data, { userId }, meta
		end)
	end)
	if not ok then
		return "error", err
	end
	return status, data
end

-- status: "ok" | "lost" | "error" (message)
function ProfileStore.save(
	store,
	key: string,
	userId: number,
	token: string,
	profile: any,
	release: boolean?
): (string, any)
	local status = "error"
	local ok, err = pcall(function()
		store:UpdateAsync(key, function(_, info)
			local meta = metadata(info)
			if meta.Lock ~= token then
				status = "lost"
				return nil
			end
			if release then
				meta.Lock, meta.LockAt = nil, nil
			else
				meta.LockAt = os.time()
			end
			status = "ok"
			return profile, { userId }, meta
		end)
	end)
	if not ok then
		return "error", err
	end
	return status, nil
end

return ProfileStore
