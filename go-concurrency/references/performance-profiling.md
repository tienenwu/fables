> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/go-concurrency/references/performance-profiling.md) · 繁體中文（正本 / canonical）

# 效能與 profiling 判準（performance-profiling.md）

適用：服務變慢、疑似鎖競爭、GC 壓力、要寫 benchmark。核心：**高併發的「慢」多半是在等，不是在算。先量再改，禁止憑感覺。**

## 0. 「感覺慢」禁止直接改

沒有 profile 證據的優化是賭博：你賭對了瓶頸位置才有用，賭錯就是浪費時間、改壞正確性、甚至更慢（如濫用 sync.Pool）。

- ❌ 覺得慢就先加 goroutine / 加 cache / 換 map 為 sync.Map / 手動 inline——改完可能沒變快，且你不知道為什麼。
- ✅ 先開 `net/http/pprof`（一行 `import _ "net/http/pprof"` + 一個 debug port），在**壓力下**抓 profile，讓資料指出瓶頸再動手。優化的第一步永遠是量測。

## 1. 排查順序：先看等待，不是先看 CPU

高併發服務的瓶頸優先級（由最常見到最少）：

| 順序 | 抓什麼 | 找什麼 |
|------|--------|--------|
| 1 | **goroutine profile**（`/debug/pprof/goroutine?debug=2`） | 數量是否單調上漲（洩漏）；大量 goroutine 卡在同一行（阻塞點） |
| 2 | **mutex + block profile** | 鎖競爭、channel/IO 阻塞熱點——高併發最常見的隱形瓶頸 |
| 3 | **CPU profile**（`/debug/pprof/profile`） | 真的算得慢（解析、序列化、加密） |
| 4 | **execution trace**（`runtime/trace`） | 排程延遲、GC STW、goroutine 被餓著 |

- ❌ 服務慢就直接抓 CPU profile 看熱點——若瓶頸是「1000 個 goroutine 搶一把鎖」或「都在等下游」，CPU profile 顯示 CPU 根本沒滿，你看不出問題。
- ✅ 先 goroutine profile 看有沒有洩漏與集體阻塞點，再 block/mutex profile 看等待，CPU 放後面。**CPU 沒滿卻慢＝在等，往 1、2 找。**
- mutex/block profile 預設關閉，要開：`runtime.SetMutexProfileFraction(5)`、`runtime.SetBlockProfileRate(...)`（取樣，別設太密影響效能）。

## 2. -race 是硬條件不是選配

- data race 在低流量偶發、難重現；在高併發下必然發生且結果隨機（髒讀、map concurrent write 直接 crash）。`-race` 是唯一能穩定抓到的工具。
- ❌ 「本機跑起來沒事」就上線——沒開 `-race` 的「沒事」對併發正確性零證據力，只是還沒踩到那個時序。
- ✅ CI 必跑 `go test -race ./...`；有整合測試/壓測環境也用 race build 跑一輪。race detector 報的每一條都要清乾淨，沒有「應該還好」。
- 注意 race build 有 5–10 倍效能開銷與記憶體開銷，只用於測試，不進生產。

## 3. 鎖競爭修法優先序

確認是鎖競爭（mutex profile 指名某把鎖）後，**按這個順序試，不要一上來就無鎖**：

1. **縮小臨界區**：把不需要持鎖的工作（IO、計算、log）移出 `Lock/Unlock` 之間。最常見、最有效、最安全。
2. **分片（sharded lock）**：一把大鎖拆成 N 把，按 key hash 到不同分片，競爭降為 1/N。適合「不同 key 其實不衝突卻共用一把鎖」。
3. **RWMutex**：讀遠多於寫時，讀併發不互斥。注意寫少才划算，寫多時 RWMutex 比 Mutex 還慢（記帳成本）。
4. **無鎖（atomic / lock-free）**：最後手段，只對簡單值（計數器用 `atomic`）。複雜無鎖結構極易寫錯，收益常不抵風險。

- ❌ 一發現鎖競爭就想改無鎖資料結構——難寫、難驗、易錯，多數情況縮小臨界區或分片就解決了。
- ✅ 先把 `mu.Lock(); result := expensiveCall(); cache[k] = result; mu.Unlock()` 改成先算好再進臨界區：`result := expensiveCall(); mu.Lock(); cache[k] = result; mu.Unlock()`——臨界區從「一次 IO」縮到「一次賦值」，競爭大降。

## 4. GC 壓力與 sync.Pool 判準

- **判準：allocs/op 高（benchmark 或 heap profile 證實）才動手，不是預防性優化。** GC 壓力表現為 CPU profile 裡 `runtime.gcBgMarkWorker` 佔比高、p99 有規律尖峰（STW）。
- 降 allocation 的手段優先序：減少不必要的分配（預先 `make` 足夠 cap 的 slice、避免 `[]byte`↔`string` 反覆轉換）> 重用 buffer > `sync.Pool`。
- **`sync.Pool` 只用於「高頻建立、生命週期短、體積大」的物件**（如每請求一個大 `bytes.Buffer`）。
  - ❌ 對小物件或低頻物件用 sync.Pool——Pool 本身有同步成本與 GC 時被清空的開銷，濫用反而比直接分配慢，且讓程式碼更難懂。
  - ✅ 先 heap profile 確認某型別分配佔大頭且短命，才 Pool 它；`Get` 後記得 reset 內容再用（Pool 給的是舊物件）。
- GC 調校最後才碰 `GOGC`：多數情況降 allocation 比調 GOGC 有效且不用權衡。

## 5. benchmark 正確姿勢

寫 benchmark 驗證優化，四件事不做就會得到假數字：

- **`-benchmem`**：一定加，看 `allocs/op` 與 `B/op`——併發優化常常是在拼分配次數，只看 ns/op 會漏掉。
- **避免編譯器消除**：結果賦值給包級變數（`var sink T`）或用 `b.Keep`，否則編譯器發現結果沒用會整段優化掉，測出「快到不可能」的假數字。
- **`b.ResetTimer()`**：setup（建大資料、暖 cache）之後、迴圈之前呼叫，把準備時間排除在計時外。
- **`b.RunParallel`** 測併發路徑：單 goroutine 的 benchmark 測不出鎖競爭；要測併發表現用 `b.RunParallel` 讓多 goroutine 同時打。
- ❌ `for i := 0; i < b.N; i++ { result = f() }` 沒 `-benchmem`、沒 ResetTimer、result 是區域變數——分配數看不到、setup 算進去、還可能被優化消除，三重失真。
- ✅ 對照組跑 `benchstat` 比較 old/new，看差異是否顯著（有 variance，單次數字不可信）。
