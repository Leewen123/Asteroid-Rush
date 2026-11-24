local Format = {}

-- 12345 -> "12,345"
function Format.number(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

function Format.credits(n: number): string
	return "◆ " .. Format.number(n)
end

return Format
