> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/backend-server/references/go.md) · 繁體中文（正本 / canonical）

# Go 判準（go.md）

定位：**帶著 Node/TS 思維寫 Go 會踩的坑** + Go 自身判準。每節先講「Node 思維為什麼會這樣想、Go 裡為什麼爆」。

## 1. error 不是 exception

- **Node 思維**：錯誤用 `throw`，沒接到就往上冒，最後有個全域 handler 兜底；平常可以不管，讓它自己冒上去。
- **Go 為什麼爆**：Go 沒有 exception。`err` 是普通回傳值，你**不看它就等於沒發生**。忽略的 error 不會冒上去，它會讓函式帶著半殘狀態繼續跑，把故障變成靜默的資料損毀，事後 log 裡什麼都沒有。

**判準：每個 `err` 都要三選一，沒有第四個選項：**
1. **處理**：當場能決定就地處理（重試、給預設值、回應客戶端）。
2. **包裝上拋**：`return fmt.Errorf("fetch user %d: %w", id, err)`——加上下文、用 `%w` 保留原錯供 `errors.Is/As`。
3. **真的可忽略**：極少數（如 `defer f.Close()` 的讀取路徑），且要顯式，最好加註解說明為何可忽略。

- ❌ `_ = json.Unmarshal(data, &v)` 或 `if err != nil {}` 空區塊——**紅線**。解析失敗 `v` 是零值，後面拿零值當真資料算，錯得無聲無息。
- ✅ `if err := json.Unmarshal(data,&v); err != nil { return fmt.Errorf("decode payload: %w", err) }`——錯誤帶著上下文往上，呼叫端能判斷。
- ❌ `errors.New("failed")` 到處同字串——追查時不知道哪一層、哪個 id。
- ✅ 每層 `%w` 包裝疊上下文，頂層一次 log 出完整鏈：`decode payload: unexpected EOF`。
- 別把 error 當控制流常態，但**該回傳的 error 一定回傳**；`panic` 只留給「程式寫錯了」（不可能發生的狀態），不是給預期內的失敗（找不到、驗證不過）。

## 2. goroutine 洩漏

- **Node 思維**：`async` 工作做完自己就沒了，沒有「洩漏一個 Promise」的概念，你不太需要想它的生命週期。
- **Go 為什麼爆**：`go f()` 起的 goroutine **不會自動結束**。它若卡在一個永遠不會有值的 channel 收發、或等一個永遠不 done 的東西，就永久駐留，記憶體與其持有的資源一路漏，服務記憶體緩慢上漲最後 OOM。

**三大洩漏典型：**

- **沒人讀的 channel**：goroutine 往無緩衝 channel 送值，但接收方已經走了（例如請求 timeout 提早 return）。
  - ❌ `go func(){ ch <- result }()`，主流程 timeout 先 return，沒人收 `ch`，該 goroutine 永遠卡在送出。
  - ✅ 給 channel 緩衝（`make(chan T, 1)`）讓送出不阻塞，或用 `select { case ch<-r: case <-ctx.Done(): }` 可放棄。
- **忘記 close / range 不結束**：`for v := range ch` 在 channel 沒 close 前永不結束——生產者忘了 `close(ch)`，消費 goroutine 永久等待。
  - ✅ **由生產者負責 close**，且用 `defer close(ch)` 確保路徑都關到。
- **缺 context 取消**：背景 goroutine 沒有收 `ctx.Done()` 的出口，上游取消了它還在跑。
  - ✅ 長命 goroutine 一律 `select` 監聽 `<-ctx.Done()` 作為離場門。
- 排查：`pprof` 的 goroutine profile 看數量是否隨時間單調上升；上升就是洩漏。

## 3. nil interface 陷阱

- **Node 思維**：`null` 就是 `null`，`x == null` 一翻兩瞪眼。
- **Go 為什麼爆**：interface 值由（型別, 值）兩部分組成。一個**帶型別但值為 nil 的 pointer** 裝進 interface 後，`iface != nil` 竟然為 **true**——因為型別那格非空。於是「我明明回了 nil」的 error 檢查失靈。

- ❌ 回傳具體 error 型別的指標：
  ```go
  func do() error { var e *MyErr = nil; return e } // 呼叫端 if err != nil 竟為 true
  ```
  呼叫端 `if err != nil` 進了錯誤分支，但 err 內容是 nil，一 `.Error()` 就 panic。
- ✅ error 回傳一律用 `nil` 字面值或直接回 `nil`，不要回一個「值為 nil 的具體型別指標」：成功路徑 `return nil`；失敗才 `return &MyErr{...}`。
- 判別法：函式簽名回 `error`（interface）時，內部**不要**宣告具體 error 指標變數再回傳它；直接 `return nil` 或 `return someErr`。

## 4. context.Context 傳遞規則

- **Node 思維**：取消/逾時靠 `AbortController` 或框架隱式處理，很多時候不用手動穿透每一層。
- **Go 為什麼爆**：Go 沒有隱式的請求上下文。取消、逾時、request-scoped 值全靠 `context.Context` **手動一路傳**。少傳一層，那層以下就取消不掉、逾時不了——又回到 §2 的 goroutine 洩漏。

**規則：**
- `ctx` 一律是函式**第一個參數**，命名 `ctx`：`func GetUser(ctx context.Context, id int) (...)`。
- 所有會 IO / 阻塞 / 起 goroutine 的函式都該**接受並向下傳** ctx；純計算的小函式可以不接。
- **禁止把 ctx 存進 struct 欄位**——ctx 是 per-call 的請求範圍值，存進 struct 會讓它活過該請求、被跨請求誤用。逐呼叫傳，不是掛在物件上。
- ❌ `type Server struct { ctx context.Context }` 然後各方法用 `s.ctx`——一個過期的 ctx 被後續請求重用，取消語意全錯。
- ✅ 每個方法簽名自帶 `ctx context.Context`，呼叫時傳入當次請求的 ctx。
- `context.Value` 只放 request-scoped 的橫切資料（request id、trace），**不要拿來傳函式的必要參數**——必要參數走明確簽名。

## 5. channel vs mutex 決策

- **Node 思維**：單執行緒，沒有共享記憶體競態的概念，不需要鎖。
- **Go 為什麼爆**：Go 是真並行，多個 goroutine 同時讀寫同一變數就是 data race（`go run -race` 會抓），結果不可預測、偶發、難重現。必須選一種同步手段。

**判準——預設用 mutex，channel 只在特定情境用：**

| 用 `sync.Mutex` | 用 channel |
|-----------------|-----------|
| 保護一塊共享狀態（計數器、快取 map、連線池內部狀態） | 在 goroutine 間**轉移資料的所有權**（生產者→消費者） |
| 臨界區短、就是「讀-改-寫」 | 建**管線**（stage → stage）、fan-out/fan-in |
| 多數情況的預設 | 需要 `select` 搭配取消/逾時 |

- 口訣（Go 社群）：「不確定就用 mutex」。channel 不是拿來當鎖用的，它是拿來傳遞所有權與訊號的。
- ❌ 用一個 buffered channel 當計數器/鎖來保護一個 map——繞遠路、更難懂，還常引入死鎖。
- ✅ 保護 map 用 `sync.RWMutex`（或 `sync.Map` 於特定讀多寫少場景）；goroutine 間送工作項用 channel。
- 任何時候先 `go test -race` / `go run -race` 驗證沒有 data race——這是 Go 專屬的免費安全網，一定要用。

## 6. 專案結構判準（別一開始就大拆）

- **Node 思維**：習慣按功能/類型建一堆資料夾（controllers/services/models），或照搬某 boilerplate。
- **Go 為什麼爆**：不是會 crash，而是**過早套「standard layout」（`cmd/ internal/ pkg/ api/ ...`）在一個小服務上**，製造一堆幾乎空的目錄與跨目錄 import 摩擦，改一個功能要動好幾層，收益為零。所謂「golang-standards/project-layout」**不是官方標準**，別當聖經。

**判準（漸進式）：**
- 起步：**單一 package 或少數幾個**，扁平就好。程式跑起來、邏輯清楚優先。
- 有了「不想被外部 import 的內部程式碼」→ 才引入 `internal/`（`internal/` 是編譯器強制的：外部 module 無法 import）。
- 有了「明確要給別人 import 的公用庫」→ 才考慮 `pkg/`（多數應用**根本不需要** `pkg/`）。
- 有多個可執行檔 → 才用 `cmd/xxx/main.go` 分。
- ❌ 五個檔案的服務就鋪 `cmd/ internal/ pkg/ api/ configs/ scripts/` 六個頂層目錄——空殼目錄，import 路徑冗長，沒解決任何問題。
- ✅ 從扁平開始，按**編譯期強制的需求**（internal 的隔離、多 binary）長出結構——結構是被需求逼出來的，不是先擺好的。
- 按**領域**切 package（`order/ user/`）勝過按**技術層**切（`controllers/ services/`）——後者每加一個功能都要橫跨所有層。
