> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/go-concurrency/references/backpressure-limits.md) · 繁體中文（正本 / canonical）

# 背壓與限流判準（backpressure-limits.md）

適用：任何「生產者可能快過消費者」的邊界、設 timeout、加限流/熔斷、調連線池。核心：**系統的吞吐由最慢的資源決定，你要嘛主動限制流入，要嘛被動 OOM/雪崩。**

## 1. 背壓不是可選項

**無界的 queue / channel 不是解決速度不匹配，只是把 OOM 延後。** 生產速度只要有一段時間超過消費速度，未消費的東西就在記憶體裡無上限堆積，尖峰時直接 OOM；而且 OOM 前 GC 要掃這堆垃圾，全服務先變慢。

**判準：任何生產速度可能超過消費速度的邊界，都要兩件事：**
1. **有界**：channel 給明確 buffer 大小、queue 設容量上限。
2. **滿了怎麼辦的明確決策**：三選一，寫死在程式裡，不能沒有。

| 滿了怎麼辦 | 適用 | 代價 |
|-----------|------|------|
| **block**（送方阻塞等空位） | 上游能被拖慢也沒關係（內部 pipeline） | 背壓往上傳，最上游要能承受變慢 |
| **drop**（丟掉新的或舊的） | 可容忍丟失（metrics、log、即時串流） | 丟資料，要能接受 |
| **reject**（回錯給呼叫端，如 HTTP 429） | 對外 API，寧可拒絕也不能倒 | 呼叫端看到失敗，但服務活著 |

- ❌ `ch := make(chan Job)` 之後 `go func(){ for { ch <- newJob() } }()` 沒有界、沒有滿了怎麼辦——尖峰時 goroutine 全卡在送出或記憶體爆掉，二選一。
- ✅ `ch := make(chan Job, 1000)` + `select { case ch <- job: default: return ErrBusy }`（reject 語意）——滿了立刻回錯，服務不倒。
- ✅ 對外 API 過載時回 `429 Too Many Requests` + `Retry-After`，比讓請求無限排隊到全部逾時好——快速失敗讓呼叫端能退避。
- 背壓要能一路往上傳到「流入源頭」才有用：worker 慢 → channel 滿 → 接收 HTTP 的地方回 429 → client 退避。中間任何一層無界，背壓就斷在那裡，那層先爆。

## 2. rate limit 選型

**判準：單機限流用 `x/time/rate`（token bucket）當預設；只有「多實例要共享同一份配額」時才上 Redis 類分散式限流。**

- 單機保護自己或保護下游 → `rate.NewLimiter(r, b)`：`r` 是每秒補充速率，`b` 是突發容量（burst）。`limiter.Wait(ctx)` 阻塞等額度（ctx 可取消）、`Allow()` 不等直接判可否。
- ❌ 一開始就上 Redis 分散式限流「以防萬一」——多一個網路往返、多一個故障點、Redis 掛了限流跟著掛。單機夠用就別引入。
- ✅ 先 `x/time/rate` 單機限。真的需要「全叢集每秒 N 次」的全域配額（如第三方 API 帳號級限額）才上分散式，並想清楚 Redis 不可用時 fail-open 還 fail-closed。
- burst（`b`）不是越大越好：burst 大 = 允許瞬間打出一大波，可能瞬間壓垮下游。burst 設成下游能承受的瞬時量。

## 3. timeout 層級：預算逐層遞減

**鐵則：外層設總預算，往內每層只能拿到「剩餘預算」，內層 timeout 一定 < 外層。** 違反會出現「外層已放棄回錯、內層還在傻等」的做白工。

- 進入點（HTTP handler）拿到請求就定總預算：`ctx, cancel := context.WithTimeout(r.Context(), 3*time.Second)`。
- 往下每個 IO 呼叫都傳這個 `ctx`，不要各自新開一個更長的 timeout。需要更短可以再 `WithTimeout(ctx, shorter)`，但只能更短。
- ❌ handler 設 3s，內部呼叫 DB 又獨立設 `WithTimeout(context.Background(), 5s)`——請求 3s 就回 504 了，這個 DB 查詢還會再跑 2 秒，佔著連線與 goroutine 做無人接收的白工。
- ✅ DB 查詢用 handler 傳下來的 `ctx`（或 `WithTimeout(ctx, 2s)`）——外層一取消，查詢跟著取消，資源立刻釋放。
- 別忘 `defer cancel()`：`WithTimeout` 回傳的 cancel 不呼叫會洩漏計時器與 context（`go vet` 會警告）。
- 預算要留餘量給重試：總預算 3s，若允許重試一次，單次 attempt 的 timeout 要 < 1.5s，否則重試不完就整體逾時。

## 4. load shedding 與 circuit breaker：何時真的需要

**判準：這兩個是「依賴會雪崩」時的保命措施，不是每個服務的標配儀式。依賴穩定、故障不擴散就不需要，先別加。**

- **circuit breaker（熔斷）**：當某個下游持續失敗，短路它——直接快速失敗不再打，給它喘息，定時試探恢復。**真需要的訊號**：某下游一慢，你的 goroutine 全卡在等它、連帶把你自己拖垮（連鎖故障）。用 `sony/gobreaker` 之類。
  - ❌ 下游一抖就無限重試 + 每個請求都真的去打——把下游的短暫故障放大成持續打擊，它永遠恢復不了。
  - ✅ 熔斷器 open 時直接回 fallback / 錯誤，不佔資源等；half-open 時放少量探針試恢復。
- **load shedding（主動降載）**：過載時**主動丟掉部分請求**保住核心流量，而不是全部一起慢死。判準：當 queue 深度 / p99 延遲 / goroutine 數超過閾值，對低優先請求直接回 503。
  - ❌ 過載了還照單全收，結果每個請求都超慢、全部逾時，等於 100% 失敗——不如主動丟 30% 保住 70% 成功。
  - ✅ 有明確過載指標（inflight 數 > 閾值）就 shed，寧可拒絕一部分也要讓被接受的請求正常完成。
- 兩者都有成本（複雜度、誤判會拒掉正常請求）。**沒有雪崩風險的內部小服務不要加**，加了是負債。

## 5. 連線池 sizing（高併發視角）

複用 go.md/backend-server 的判準，這裡從併發角度講清楚**等待佇列**：連線池不是越大越好，它的上限受下游硬限制，池滿之後請求是**在你這邊排隊等連線**。

- **硬上限：`DB 的 max_connections ÷ 應用實例數`**。10 個實例共用一台 `max_connections=100` 的 DB，每個實例的池上限 ≈ 10（還要留 buffer 給 migration、監控連線）。超過就是實例間互搶，有人拿不到連線報錯。
- ❌ 每個實例 `SetMaxOpenConns(100)`、跑 10 個實例——瞬間要 1000 條連線，DB 只給 100，多數請求卡在等連線或被 DB 拒絕，且 DB 自己也因連線過多而變慢。
- ✅ 從 DB 總容量往下切到每實例，`SetMaxOpenConns` 設成那個值；`SetMaxIdleConns` 別設太低（否則高頻建連的成本吃掉收益）；`SetConnMaxLifetime` 設個上限讓連線輪替（配合 DB 端 timeout 與負載平衡）。
- 池滿時的行為要清楚：`db.Query` 會**阻塞等連線**直到 ctx 逾時。所以連線池 sizing 要配合 §3 的 timeout——沒有 timeout 的等待就是隱形的無界佇列。
- 判別「池太小」還是「下游太慢」：看 pool 的 `WaitCount` / `WaitDuration`（`db.Stats()`）。等待多 = 池飽和，但先確認不是查詢本身慢（那該優化查詢，不是加大池，加大只是把壓力轉給 DB）。
