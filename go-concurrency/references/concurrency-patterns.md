> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/go-concurrency/references/concurrency-patterns.md) · 繁體中文（正本 / canonical）

# 併發模式判準（concurrency-patterns.md）

適用：決定「要不要併發、開幾個、用哪個原語」。前置的 channel vs mutex、洩漏三典型見 go.md，這裡只講「多個工作同時跑」的結構選擇。

## 1. 何時「不要」開 goroutine

**併發是設計，不是加速器。** 開 goroutine 前先回答兩個問題，答不出就不要開：

1. **瓶頸在這嗎？** 只有 IO 等待（打 DB、呼叫上游、讀檔）並行才有意義；純 CPU 計算開 goroutine 不會變快，反而多排程與同步成本。
2. **這些工作彼此獨立嗎？** 有順序依賴（B 要用 A 的結果）就不是併發問題，是串接問題。

- ❌ 迴圈裡對每個 item `go process(item)` 就宣稱「加速了」——若 process 是純計算，goroutine 只增加排程負擔；若下游是同一個 DB，反而打爆連線池。
- ✅ 先量測：序列版本慢在哪（profiling）。確認慢在「等 N 個獨立的下游呼叫」，才用併發把等待重疊起來。
- ❌ 為了「看起來現代」把單純的請求處理拆成三個 goroutine 用 channel 串——沒有並行收益，只換來死鎖與洩漏風險。
- 口訣：**能不併發就不併發**。併發的每一分收益都要用「多出來的 bug 面」去換，先確認值得。

## 2. Worker pool：何時需要、開幾個

**需要 pool 的訊號**：工作項數量不可控（來自外部請求、佇列），若對每項都 `go` 會瞬間爆出上萬 goroutine 打爆下游。pool 的本質是**限制並發上限**，不是加速。

- 工作項數量固定且小（例：並行打 3 個 API）→ **不需要 pool**，直接 errgroup（§3）。
- 工作項源源不絕、需要限並發 → worker pool 或 semaphore（§4）。

**worker 數怎麼定（禁止拍腦袋填 100）：**

| 工作性質 | worker 數起點 | 為什麼 |
|----------|--------------|--------|
| CPU-bound（計算、壓縮、解析） | ≈ `GOMAXPROCS`（核心數） | 再多也搶不到核心，只增加 context switch |
| IO-bound（打 DB / 上游 API） | **看下游容量**，不是看核心 | 瓶頸在下游；worker 數 = 下游能同時接受的並發（如 DB 連線池上限） |
| 混合 | 從下游容量起，壓測往下調 | 以最緊的資源為準 |

- ❌ IO-bound 任務開 `runtime.NumCPU()` 個 worker——下游能吃 200 並發你卻只開 8，白白閒置；或反過來下游只能吃 20 你開 200，全卡在下游逾時。
- ✅ worker 數從「下游容量」反推，再用壓測驗證 p99 不惡化。數字是量出來的，不是填出來的。
- worker pool 用完務必能收乾淨：關閉 input channel → worker `range` 自然結束 → `WaitGroup.Wait()` 等全部退出。少了這步就是洩漏（見 go.md §2）。

## 3. errgroup vs WaitGroup

**判準：要「錯誤傳播」或「一個失敗就取消其餘」→ `errgroup`；只是等一群純粹不會失敗的工作做完 → `WaitGroup`。**

| 需求 | 用 |
|------|-----|
| 並行子任務，任一失敗就整組取消、回傳第一個 error | `errgroup.WithContext` |
| 需要限制並發上限 | `errgroup` + `g.SetLimit(n)` |
| 純粹等 N 個不回傳錯誤的工作（如背景 flush） | `sync.WaitGroup` |

- ❌ 用 `WaitGroup` 並行打 5 個 API，各自把 error 塞進共享 slice——要自己處理 data race（得加鎖）、自己收集 error、失敗了也不會取消其他還在跑的，慢的那個拖死整體。
- ✅ `g, ctx := errgroup.WithContext(ctx); g.Go(func() error {...})`：第一個回 error 會 cancel `ctx`，其餘監聽 `ctx.Done()` 的工作自動放棄，`g.Wait()` 回傳那個 error。錯誤傳播與取消一次到位。
- 陷阱：errgroup 的取消靠**子任務真的監聽 `ctx`**。子任務裡的阻塞呼叫沒吃這個 ctx，`Wait()` 仍要等它跑完——取消是協作式的。

## 4. pipeline / fan-out-fan-in / semaphore 的邊界

- **pipeline（stage → stage 用 channel 串）**：適用「資料流經多個轉換階段、各階段速度不同、想讓它們重疊」。每個 stage 一個 goroutine，用 channel 傳。**適用邊界**：階段夠重、資料量夠大才值得；三兩筆資料串 pipeline 是過度設計，串接函式呼叫就好。
- **fan-out / fan-in**：一個 stage 慢，開多個 goroutine 分擔（fan-out），結果再匯合（fan-in）。**用錯的失敗情境**：fan-in 的匯合 channel 忘了在所有生產者結束後才 close，會 panic（send on closed）或洩漏（沒人 close，consumer 永等）——匯合處用 `WaitGroup` 等全部生產者結束再 close。
- **`x/sync/semaphore` 限並發**：不需要 worker pool 的完整結構、只想「同時最多 N 個在跑」時最輕。`sem.Acquire(ctx, 1)` / `defer sem.Release(1)`。比自己用 buffered channel 當號誌清楚，且 `Acquire` 吃 ctx 可取消。
  - ❌ 用 `make(chan struct{}, N)` 手刻號誌又忘了 release（early return 沒 `defer`）——號誌漏光，之後全部 Acquire 卡死。
  - ✅ semaphore.Weighted 或 buffered channel 都行，但 release 一律 `defer`，保證每條 return 路徑都還回去。

## 5. singleflight 防 cache stampede

**判準：同一個 key 在高併發下同時 miss、且「回源」很貴（打 DB、算大東西），才用 `x/sync/singleflight`。** 它讓同 key 的並發請求只有一個真的回源，其餘等結果共享。

- 典型失敗情境（cache stampede / thundering herd）：熱門 key 的 cache 一過期，同一瞬間 1000 個請求全 miss、全去打 DB，DB 被同一份查詢打 1000 次而癱瘓。
- ❌ cache miss 就各自回源、不去重——平時沒事，熱 key 過期的那一瞬間 DB 被打爆，且越熱的 key 越慘。
- ✅ `group.Do(key, fetch)`：同 key 並發只執行一次 `fetch`，結果分給所有等待者。回源從 1000 次降到 1 次。
- 邊界：只在「同 key 高併發 + 回源貴」成立時用。key 分散（每個請求不同 key）時 singleflight 沒有去重對象，只是白加一層。
- 陷阱：`Do` 會共享 error——一次回源失敗，這批全拿到同一個 error。要區分「快取穿透」場景可用 `DoChan` + ctx 讓個別請求能逾時放棄。
