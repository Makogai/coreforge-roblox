--!strict
-- NumberFormatter: big satisfying numbers -> short readable strings.
--   Format(1234)        -> "1,234"
--   FormatShort(1234)   -> "1.23K"
--   FormatShort(2.5e9)  -> "2.5B"

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }

local NumberFormatter = {}

-- Full comma-separated formatting (for exact values / tooltips)
function NumberFormatter.Format(n: number): string
	local isNegative = n < 0
	local s = tostring(math.floor(math.abs(n) + 0.5))
	local formatted = s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return (isNegative and "-" or "") .. formatted
end

-- Short suffix formatting (for HUD / buttons)
function NumberFormatter.FormatShort(n: number): string
	if n ~= n or n == math.huge then
		return "∞"
	end
	local isNegative = n < 0
	n = math.abs(n)
	if n < 1000 then
		return (isNegative and "-" or "") .. tostring(math.floor(n * 100 + 0.5) / 100)
	end
	local tier = math.min(math.floor(math.log10(n) / 3), #SUFFIXES - 1)
	local scaled = n / (10 ^ (tier * 3))
	local digits = scaled >= 100 and "%.0f" or (scaled >= 10 and "%.1f" or "%.2f")
	local body = string.format(digits, scaled):gsub("%.?0+$", "")
	return (isNegative and "-" or "") .. body .. SUFFIXES[tier + 1]
end

-- Duration formatting: 754 -> "12m 34s"
function NumberFormatter.FormatDuration(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local h = seconds // 3600
	local m = (seconds % 3600) // 60
	local s = seconds % 60
	if h > 0 then
		return string.format("%dh %dm", h, m)
	elseif m > 0 then
		return string.format("%dm %ds", m, s)
	end
	return string.format("%ds", s)
end

-- Percent formatting: 0.25 -> "+25%"
function NumberFormatter.FormatPercent(fraction: number): string
	local pct = fraction * 100
	local sign = pct >= 0 and "+" or ""
	return string.format("%s%g%%", sign, math.floor(pct * 10 + 0.5) / 10)
end

return NumberFormatter
