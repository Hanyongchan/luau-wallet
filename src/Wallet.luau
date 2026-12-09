--!strict
--[[
	Wallet — 서버 전용 돈 관리 모듈 (server-authoritative currency).

	- 금액은 항상 "양의 정수"만 허용 (NaN, inf, 음수, 소수 거부)
	- 잔액은 음수가 될 수 없고, 최대치(max)를 넘을 수 없음
	- 모든 변경은 거래 기록(log)에 남음
	- 클라이언트 입력을 그대로 믿지 말고, 반드시 서버에서 이 모듈로 처리하세요.
]]

local MAX_SAFE_INTEGER = 2 ^ 53 -- 이 이상은 Luau(double)에서 정확히 표현 불가

-- Roblox에서는 task.spawn, 그 외 환경(Lune 등)에서는 즉시 호출
local spawn: (any, ...any) -> () = if (task :: any) ~= nil
	then (task :: any).spawn
	else function(fn: any, ...)
		fn(...)
	end

export type Entry = {
	delta: number,
	reason: string,
	balance: number,
	time: number,
}

export type Options = {
	max: number?,
	logLimit: number?,
}

export type SaveData = {
	balance: number,
}

type Listener = (newBalance: number, oldBalance: number, reason: string) -> ()

local Wallet = {}
Wallet.__index = Wallet

export type Wallet = typeof(setmetatable(
	{} :: {
		_balance: number,
		_max: number,
		_log: { Entry },
		_logLimit: number,
		_listeners: { [number]: Listener },
		_nextId: number,
	},
	Wallet
))

--- 유효한 금액(양의 정수, 유한)인지 검사
function Wallet.isValidAmount(amount: any): boolean
	return type(amount) == "number"
		and amount == amount -- NaN 제외
		and amount > 0
		and amount % 1 == 0
		and amount <= MAX_SAFE_INTEGER
end

local function clampInitial(value: any, max: number): number
	if type(value) ~= "number" or value ~= value or value < 0 then
		return 0
	end
	return math.min(math.floor(value), max)
end

function Wallet.new(initial: number?, options: Options?): Wallet
	local max = (options and options.max) or MAX_SAFE_INTEGER
	local logLimit = (options and options.logLimit) or 50
	local self = setmetatable({
		_balance = clampInitial(initial, max),
		_max = max,
		_log = {},
		_logLimit = logLimit,
		_listeners = {},
		_nextId = 0,
	}, Wallet)
	return self
end

--- 저장 데이터에서 복원 (손상된 데이터는 0으로 안전하게 처리)
function Wallet.fromData(data: any, options: Options?): Wallet
	local balance = if type(data) == "table" then data.balance else nil
	return Wallet.new(balance, options)
end

function Wallet.toData(self: Wallet): SaveData
	return { balance = self._balance }
end

function Wallet.getBalance(self: Wallet): number
	return self._balance
end

function Wallet.canAfford(self: Wallet, amount: number): boolean
	return Wallet.isValidAmount(amount) and self._balance >= amount
end

local function record(self: Wallet, delta: number, reason: string, oldBalance: number)
	table.insert(self._log, {
		delta = delta,
		reason = reason,
		balance = self._balance,
		time = os.time(),
	})
	while #self._log > self._logLimit do
		table.remove(self._log, 1)
	end
	for _, listener in self._listeners do
		spawn(listener, self._balance, oldBalance, reason)
	end
end

--- 돈 추가. 성공 시 true, 실패 시 false와 사유를 반환
function Wallet.add(self: Wallet, amount: number, reason: string?): (boolean, string?)
	if not Wallet.isValidAmount(amount) then
		return false, "invalid_amount"
	end
	if self._balance + amount > self._max then
		return false, "exceeds_max"
	end
	local old = self._balance
	self._balance += amount
	record(self, amount, reason or "add", old)
	return true, nil
end

--- 돈 사용. 잔액이 부족하면 아무것도 바꾸지 않고 false 반환
function Wallet.spend(self: Wallet, amount: number, reason: string?): (boolean, string?)
	if not Wallet.isValidAmount(amount) then
		return false, "invalid_amount"
	end
	if self._balance < amount then
		return false, "insufficient_funds"
	end
	local old = self._balance
	self._balance -= amount
	record(self, -amount, reason or "spend", old)
	return true, nil
end

--- 잔액이 바뀔 때마다 호출될 콜백 등록. 반환된 함수를 호출하면 해제
function Wallet.onChanged(self: Wallet, listener: Listener): () -> ()
	self._nextId += 1
	local id = self._nextId
	self._listeners[id] = listener
	return function()
		self._listeners[id] = nil
	end
end

--- 거래 기록 사본 (원본 수정 방지)
function Wallet.getLog(self: Wallet): { Entry }
	local copy = table.create(#self._log)
	for i, entry in self._log do
		copy[i] = table.clone(entry)
	end
	return copy
end

return Wallet
