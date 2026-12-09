# luau-wallet

로블록스 서버용 **돈(재화) 관리**와 **RemoteEvent 도배 방지** 모듈입니다. 의존성 없이 순수 Luau(`--!strict`)로 작성되었습니다.
Server-side currency and remote-spam protection modules for Roblox. Pure Luau, no dependencies.

## 왜 필요한가요? / Why
클라이언트가 보낸 금액을 그대로 믿으면 음수·소수·NaN 값으로 돈을 복사하거나 잔액을 깨뜨릴 수 있습니다.
`Wallet`은 모든 입력을 서버에서 검증하고, 잔액이 음수가 되거나 최대치를 넘는 일을 막습니다.

## 설치 / Install
- **Rojo:** `src` 폴더를 프로젝트에 포함합니다 (`default.project.json` 참고).
- **직접 복사:** `src/Wallet.luau`, `src/RateLimiter.luau`를 ModuleScript로 붙여 넣습니다.
- **Wally:** 패키지로 배포하면 `wally.toml`의 `hanyongchan` 스코프로 배포할 수 있습니다.

## Wallet
```lua
local Wallet = require(ReplicatedStorage.LuauWallet.Wallet)

local wallet = Wallet.new(100, { max = 1_000_000 })

local ok, reason = wallet:spend(30, "buy_milk")
if not ok then
	warn(reason) -- "invalid_amount" | "insufficient_funds"
end

wallet:add(50, "sold_item") -- ok, or false + "invalid_amount" | "exceeds_max"

wallet:onChanged(function(new, old, reason)
	print(("%d -> %d (%s)"):format(old, new, reason))
end)

-- DataStore 저장 / 불러오기 (손상된 데이터는 0으로 안전 처리)
local data = wallet:toData()
local restored = Wallet.fromData(data)
```

| 메서드 | 설명 |
|---|---|
| `Wallet.new(initial?, options?)` | 지갑 생성. `options.max`(최대 잔액), `options.logLimit`(기록 개수, 기본 50) |
| `Wallet.fromData(data, options?)` | 저장 데이터에서 복원 |
| `wallet:add(amount, reason?)` | 추가. `(성공 여부, 실패 사유?)` 반환 |
| `wallet:spend(amount, reason?)` | 사용. 잔액 부족 시 아무것도 바꾸지 않음 |
| `wallet:canAfford(amount)` | 지불 가능 여부 |
| `wallet:getBalance()` | 현재 잔액 |
| `wallet:onChanged(cb)` | 변경 감지. 해제 함수를 반환 |
| `wallet:getLog()` | 최근 거래 기록 사본 |
| `Wallet.isValidAmount(x)` | 양의 정수(유한)인지 검사 |

## RateLimiter
```lua
local RateLimiter = require(ReplicatedStorage.LuauWallet.RateLimiter)
local limiter = RateLimiter.new(5, 1) -- 1초에 최대 5회

remote.OnServerEvent:Connect(function(player)
	if not limiter:allow(player.UserId) then
		return
	end
	-- 처리
end)

Players.PlayerRemoving:Connect(function(player)
	limiter:clear(player.UserId)
end)
```

## 테스트 / Tests
[Lune](https://github.com/lune-org/lune)이 설치되어 있다면:
```
lune run tests/run
```
> 참고: `onChanged` 콜백은 `task.spawn`으로 호출됩니다.

## 주의 / Notes
- 이 모듈은 **서버에서만** 사용하세요. 클라이언트의 값은 표시용일 뿐입니다.
- 금액이 2^53을 넘는 경우는 지원하지 않습니다.
- 구매 영수증(ProcessReceipt) 중복 처리나 DataStore 세션 잠금은 포함하지 않습니다. 필요하면 [ProfileStore](https://github.com/MadStudioRoblox/ProfileStore) 같은 모듈과 함께 사용하세요.

## 라이선스
MIT
