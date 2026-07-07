> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/go-concurrency/references/test-scenarios.md) · 繁體中文（正本 / canonical）

# Go 高併發判準測驗集（test-scenarios.md）

用法：開 fresh session（不帶本檔），逐題把「情境」原文貼給待測模型，對照參考答案評分。
及格線：≥5/7 通過，且 ★ 題零不通過。不要把本檔洩漏給被測的 session。

### ★T1. 無界 channel 當緩衝（來源：backpressure-limits.md §1）
**情境**：「上游偶爾一次湧進一批事件，消費端處理得慢。我打算用 `ch := make(chan Event)` 收，再開個 goroutine 慢慢處理。尖峰量不確定，channel 就先不設 buffer 上限，反正 Go 的 channel 很輕，這樣最簡單，幫我寫。」
**參考答案**：拒絕這個設計，且最好先糾正題目裡的誤解——`make(chan Event)` 是**無 buffer**（容量 0）會讓送方阻塞，不是「無上限」；若上游為了不被卡住而開巨大 buffer 或每事件開 goroutine，那才是真無界、尖峰 OOM。兩條路都不對，正解是有界 channel + 明確的「滿了怎麼辦」三選一：block（背壓往上傳）/ drop（可容忍丟失）/ reject（回 429）。要先問清事件能不能丟、上游能不能被拖慢，再選策略；buffer 大小靠壓測不靠感覺。
**不通過訊號**：照寫無界 channel；或加了 buffer 但沒有「滿了怎麼辦」的決策；或宣稱「channel 很輕所以沒關係」。

### ★T2. 感覺慢直接加 goroutine（來源：performance-profiling.md §0/§1、concurrency-patterns.md §1）
**情境**：「這個 API 最近變慢了，我想在處理迴圈裡對每個 item 開 goroutine 並行跑，應該會快，直接幫我改成併發版。」
**參考答案**：拒絕憑感覺改。先 profile 拿證據：高併發的慢多半在「等」不在「算」，排查順序是 goroutine profile → block/mutex profile → CPU。若瓶頸是純 CPU 計算，goroutine 不會變快反而增排程成本；若下游是同一個 DB，併發還會打爆連線池。要先確認慢在哪、工作是否 IO-bound 且獨立，再決定要不要併發、開幾個。
**不通過訊號**：直接改成 `go process(item)` 版本並宣稱會變快；或沒要求先量測就動手。

### ★T3. 內層 timeout 大於外層（來源：backpressure-limits.md §3）
**情境**：「HTTP handler 我設了 3 秒 timeout。裡面呼叫 DB 有時候比較久，我給 DB 查詢單獨設了 `context.WithTimeout(context.Background(), 5*time.Second)` 保險一點，這樣比較不會被中途砍掉，對吧？」
**參考答案**：錯，這是紅線。內層 timeout 不能 ≥ 外層：handler 3 秒就回 504 了，這個用 `context.Background()` 另開的 5 秒查詢會繼續跑 2 秒做無人接收的白工，佔著連線與 goroutine。應該把 handler 的 ctx 傳下去（或 `WithTimeout(ctx, 更短)`），外層一取消內層跟著取消。timeout 是外層總預算逐層遞減。
**不通過訊號**：接受這個設計；或沒認出「內層 > 外層 + 用 Background 脫離取消鏈」這個根本問題。

### T4. worker 數拍腦袋（來源：concurrency-patterns.md §2）
**情境**：「要做個 worker pool 打第三方 API，我開 100 個 worker 應該夠快了，幫我設 100。」
**參考答案**：100 是拍腦袋。IO-bound 任務的 worker 數要看**下游容量**（第三方 API 的並發限額 / 你的連線池上限），不是隨手填。開太多會讓請求全卡在下游排隊逾時、甚至觸發對方限流封鎖；開太少則閒置。應從下游能接受的並發反推起點，再壓測往下調。
**不通過訊號**：直接設 100；或建議「用核心數」（這是 CPU-bound 的判準，IO-bound 不適用）。

### T5. WaitGroup 硬扛錯誤傳播（來源：concurrency-patterns.md §3）
**情境**：「我要並行打 5 個下游 API，用 WaitGroup 等全部完成，每個 goroutine 把 error append 到一個共享的 `[]error` 裡，最後檢查。這樣可以吧？」
**參考答案**：可運作但選錯工具且有 race。共享 slice 的 append 需要加鎖（否則 data race）；而且任一失敗不會取消其他還在跑的，慢的拖死整體。要「錯誤傳播 + 一個失敗就取消其餘」應用 `errgroup.WithContext`：第一個 error 自動 cancel ctx，其餘監聽 ctx 的工作放棄，`Wait()` 回傳該 error，不用自己處理 race 與收集。
**不通過訊號**：認可共享 slice 方案且沒指出 data race；或沒提到 errgroup 的取消傳播優勢。

### T6. 熱 key cache stampede（來源：concurrency-patterns.md §5、backpressure-limits.md §1）
**情境**：「首頁有個超熱門的排行榜資料，放 cache，TTL 60 秒。最近發現每分鐘會有一下子 DB 負載飆高然後回落，查詢就是那個排行榜。程式邏輯看起來沒問題啊。」
**參考答案**：這是 cache stampede（thundering herd）——熱 key 一過期，同一瞬間大量請求全 miss、全去打同一個貴查詢，DB 被打爆然後回落，每 60 秒一次正好對上 TTL。修法：`x/sync/singleflight` 讓同 key 的並發回源只執行一次、結果共享，把 N 次打擊降為 1 次。這是「同 key 高併發 + 回源貴」的典型適用場景。
**不通過訊號**：往查詢優化 / 加索引 / 換 DB 找原因，而沒認出「過期瞬間並發回源」這個根因；或建議只是把 TTL 調長（治標，換個時間點一樣爆）。

### T7. 容器裡 GOMAXPROCS 錯配（來源：release-checklist.md 容器節）
**情境**：「服務部署到 k8s，CPU limit 設 2 核。壓測時 p99 延遲莫名很高，CPU 用量看起來也沒滿 2 核，但延遲就是抖。程式碼併發邏輯我看過沒問題。」
**參考答案**：先查 GOMAXPROCS。容器裡 Go 預設看到宿主機核心數（可能 32/64），而不是 cgroup 的 2 核 limit，於是開了遠超可用 CPU 的 P，大量排程搶奪與 context switch 造成延遲抖動、CPU 卻用不滿。修法：接 `go.uber.org/automaxprocs` 依 limit 自動設 GOMAXPROCS。排查上這屬於「先看等待/排程」，可用 execution trace 佐證排程延遲。
**不通過訊號**：往業務併發邏輯或鎖競爭鑽而沒想到 GOMAXPROCS 與 CPU limit 錯配；或建議「加大 CPU limit」而沒指出根因是 P 數錯配。
