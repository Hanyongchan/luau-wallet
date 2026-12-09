--!strict
-- 실행: lune run tests/run
local Wallet = require("../src/Wallet")
local RateLimiter = require("../src/RateLimiter")

local passed, failed = 0, 0
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
	else
		failed += 1
		print("FAIL: " .. name .. " -> " .. tostring(err))
	end
end
local function eq(a: any, b: any)
	if a ~= b then
		error(("expected %s, got %s"):format(tostring(b), tostring(a)), 2)
	end
end

test("rejects invalid amounts", function()
	local w = Wallet.new(100)
	for _, bad in { 0, -5, 1.5, 0 / 0, math.huge, -math.huge, 2 ^ 60 } do
		local ok, why = w:add(bad)
		eq(ok, false)
		eq(why, "invalid_amount")
		eq((w:spend(bad)), false)
	end
	eq(w:add("10" :: any), false)
	eq(w:getBalance(), 100)
end)

test("spend never goes negative", function()
	local w = Wallet.new(50)
	local ok, why = w:spend(51)
	eq(ok, false)
	eq(why, "insufficient_funds")
	eq(w:getBalance(), 50)
	eq((w:spend(50)), true)
	eq(w:getBalance(), 0)
end)

test("respects max", function()
	local w = Wallet.new(90, { max = 100 })
	local ok, why = w:add(11)
	eq(ok, false)
	eq(why, "exceeds_max")
	eq((w:add(10)), true)
	eq(w:getBalance(), 100)
end)

test("log is capped and copied", function()
	local w = Wallet.new(0, { logLimit = 3 })
	for _ = 1, 5 do
		w:add(1)
	end
	local log = w:getLog()
	eq(#log, 3)
	log[1].delta = 999
	eq(w:getLog()[1].delta, 1)
end)

test("fromData sanitizes corrupt data", function()
	eq(Wallet.fromData(nil):getBalance(), 0)
	eq(Wallet.fromData({ balance = -5 }):getBalance(), 0)
	eq(Wallet.fromData({ balance = "abc" }):getBalance(), 0)
	eq(Wallet.fromData({ balance = 12.9 }):getBalance(), 12)
	eq(Wallet.fromData(Wallet.new(77):toData()):getBalance(), 77)
end)

test("onChanged fires and disconnects", function()
	local w = Wallet.new(10)
	local seen = 0
	local disconnect = w:onChanged(function(new, old)
		seen = new - old
	end)
	w:add(5)
	-- task.spawn 없이 동기 실행되는 환경(Lune)에서도 동작
	eq(seen, 5)
	disconnect()
	w:add(5)
	eq(seen, 5)
end)

test("rate limiter sliding window", function()
	local t = 0
	local rl = RateLimiter.new(2, 1, function()
		return t
	end)
	eq(rl:allow("a"), true)
	eq(rl:allow("a"), true)
	eq(rl:allow("a"), false)
	eq(rl:allow("b"), true) -- 다른 키는 독립
	t = 1.01
	eq(rl:allow("a"), true)
	rl:clear("a")
	eq(rl:allow("a"), true)
end)

print(("%d passed, %d failed"):format(passed, failed))
if failed > 0 then
	error("tests failed")
end
