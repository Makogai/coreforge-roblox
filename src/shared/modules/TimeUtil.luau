--!strict
-- TimeUtil: server-authoritative time helpers (UTC day math for dailies/streaks).

local TimeUtil = {}

function TimeUtil.Now(): number
	return os.time() -- UTC unix seconds
end

-- UTC day index (days since epoch). Two timestamps on the same UTC calendar
-- day return the same index.
function TimeUtil.DayIndex(unix: number): number
	return math.floor(unix / 86400)
end

function TimeUtil.IsSameUTCDay(a: number, b: number): boolean
	return TimeUtil.DayIndex(a) == TimeUtil.DayIndex(b)
end

function TimeUtil.IsNextUTCDay(previous: number, current: number): boolean
	return TimeUtil.DayIndex(current) == TimeUtil.DayIndex(previous) + 1
end

-- Seconds until the next UTC midnight (for daily reset countdowns).
function TimeUtil.SecondsUntilNextUTCDay(unix: number): number
	return (TimeUtil.DayIndex(unix) + 1) * 86400 - unix
end

-- Date key like "2026-07-03" (used for daily quest rolls).
function TimeUtil.UTCDateKey(unix: number): string
	return os.date("!%Y-%m-%d", unix) :: string
end

return TimeUtil
