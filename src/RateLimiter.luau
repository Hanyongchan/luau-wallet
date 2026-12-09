--!strict
--[[
	RateLimiter — RemoteEvent 도배(스팸) 방지용 슬라이딩 윈도우 제한기.

	local limiter = RateLimiter.new(5, 1) -- 1초에 최대 5번
	remote.OnServerEvent:Connect(function(player, ...)
		if not limiter:allow(player.UserId) then return end
		...
	end)
]]

export type Clock = () -> number

local RateLimiter = {}
RateLimiter.__index = RateLimiter

export type RateLimiter = typeof(setmetatable(
	{} :: {
		_maxCalls: number,
		_window: number,
		_clock: Clock,
		_hits: { [any]: { number } },
	},
	RateLimiter
))

function RateLimiter.new(maxCalls: number, windowSeconds: number, clock: Clock?): RateLimiter
	assert(maxCalls >= 1 and maxCalls % 1 == 0, "maxCalls must be a positive integer")
	assert(windowSeconds > 0, "windowSeconds must be > 0")
	return setmetatable({
		_maxCalls = maxCalls,
		_window = windowSeconds,
		_clock = clock or os.clock,
		_hits = {},
	}, RateLimiter)
end

--- 허용되면 true(호출 1회 기록), 한도 초과면 false
function RateLimiter.allow(self: RateLimiter, key: any): boolean
	local now = self._clock()
	local hits = self._hits[key]
	if not hits then
		hits = {}
		self._hits[key] = hits
	end
	-- 윈도우 밖의 오래된 기록 제거
	local cutoff = now - self._window
	while #hits > 0 and hits[1] <= cutoff do
		table.remove(hits, 1)
	end
	if #hits >= self._maxCalls then
		return false
	end
	table.insert(hits, now)
	return true
end

--- 플레이어가 나갈 때 호출해 메모리 정리
function RateLimiter.clear(self: RateLimiter, key: any)
	self._hits[key] = nil
end

return RateLimiter
