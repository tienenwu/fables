> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/ios/references/concurrency.md) · 繁體中文（正本 / canonical）

# Swift Concurrency 判準（concurrency.md）

適用：任何 async/await、Task、actor、Sendable 警告、資料競爭、橋接舊 completion handler/delegate。
Compose 對照：`.task {}` ≈ `LaunchedEffect`（綁生命週期、自動取消）；手寫 `Task {}` ≈ `GlobalScope.launch`（不綁、不自動取消，同樣是預設地雷）；`@MainActor` ≈ 「這段只能在 Main」的型別級保證，比手動 `withContext(Main)` 強，因為編譯器會檢查。

## 1. Task 的生命週期（.task vs 手寫 Task 的洩漏差異）

| 需求 | 用 | 為什麼 |
|------|-----|--------|
| 進場載入、綁畫面存活期 | View 的 `.task {}` modifier | View 消失時自動 cancel，且自帶 `@MainActor` 語境 |
| 換 id 重新載入 | `.task(id: someID) {}` | id 變就取消舊的、重跑新的 |
| 按鈕點擊觸發的一次性工作 | button action 內 `Task {}`（短命、明確） | 事件驅動、通常很快結束 |
| 比畫面長壽（上傳完成才算數） | 存進「不綁 View」的 owner（如 actor/`@Observable` service）持有的 Task | 畫面關了工作要續命就不能綁 `.task` |

- ❌ 在 `body` 或 `onAppear` 裡 `Task { await load() }`——View 消失時這個 Task 不會被取消，使用者快速進出畫面會累積一堆殭屍 Task 打重複請求，且捕捉的 `self`/狀態可能過期（生命週期洩漏）。
- ✅ 進場載入一律 `.task { await load() }`——SwiftUI 在 View 離開時自動取消；要條件重載用 `.task(id:)`。
- **判別法**：這個非同步工作「該跟畫面同生共死嗎？」是 → `.task`。否（要續命）→ 交給非 View 的 owner 明確持有並負責取消，不要用孤兒 `Task {}`。

## 2. @MainActor 標在哪一層

**原則：UI 狀態一律 MainActor，且標在「型別」層級，不是零散在呼叫點補 `DispatchQueue.main.async`。**

- 更新 UI 的狀態物件（`@Observable` VM、SwiftUI View）整個標 `@MainActor`——SwiftUI 的 View body、`@State` 已在 MainActor，VM 也標上，狀態變更自然在主執行緒。
- 背景工作用 `nonisolated` 或丟給 actor/`Task.detached`；算完 `await` 回到 MainActor 更新狀態，由編譯器保證跳回。
- ❌ VM 不標 MainActor，改狀態時到處補 `DispatchQueue.main.async { self.items = ... }`——漏一處就在背景執行緒改 UI 狀態（資料競爭 + 未定義行為），且編譯器不幫你抓。
- ✅ `@MainActor @Observable final class FeedVM`——所有屬性存取被編譯器強制在 Main；背景解析用 `nonisolated func parse(...)` 或呼叫 actor，回來自動跳 Main。
- **判別法**：標在能讓「所有 UI 狀態存取」都被涵蓋的最外層型別；補在單一呼叫點代表你在跟編譯器賽跑，遲早漏。

## 3. actor 何時用（保護可變共享狀態，不是萬靈丹）

**判準：有「可變狀態」會被「多個並行 context」同時存取，才用 actor。**

- ✅ 記憶體快取 `actor ImageCache { var store: [URL: Image] }`——多個 Task 並行讀寫，actor 序列化存取免鎖。
- ❌ 把無狀態的純函式工具包成 actor——沒有可變狀態就沒有要保護的東西，只是平白引入 `await` 跳躍成本。
- ❌ 用 actor 包 UI 狀態——UI 狀態要的是「都在 Main」，那是 `@MainActor`（本身是一種 global actor）的職責，不是自訂 actor。
- **actor reentrancy 陷阱**：actor 方法在 `await` 暫停期間，別的呼叫可以進來改狀態。跨 `await` 前後不要假設狀態沒變——`await` 後要重新檢查前提（例如再確認 key 還不存在才寫入）。

## 4. Sendable 與 Swift 6 strict concurrency（遷移態度）

**態度：strict concurrency 的警告是在指出真實的資料競爭，預設相信它、修資料歸屬，而不是壓警告。**

- ❌ 看到 `Type does not conform to Sendable` 就加 `@unchecked Sendable` 了事——`@unchecked` 是你對編譯器發誓「我自己用鎖保證了執行緒安全」，沒真的加鎖就是把資料競爭藏起來，release 高併發才爆。
- ✅ 優先讓型別「真的 Sendable」：改用值型別（struct + 全 Sendable 欄位）、`final class` 且全 `let`、或把可變狀態關進 actor。`@unchecked Sendable` 只保留給「已用鎖/序列佇列保護、且無法改成值型別」的少數底層型別，並在旁註明保護機制。
- 跨 actor/Task 傳遞的 closure 與型別要 Sendable；捕捉 `self`（非 Sendable class）跨 Task 是常見警告來源，多半該把工作移進該型別的 isolation 內。
- **遷移判準**：逐模組開 strict concurrency（`SWIFT_STRICT_CONCURRENCY = complete`），一次一塊清乾淨；不要全開後用 `@unchecked`/`@preconcurrency` 全面消音——那等於沒遷移。

## 5. 取消是協作式的（不是自動）

- Task 被取消不會自動停止程式碼，只是把 `isCancelled` 設 true；長工作要主動檢查。
- ❌ 一個跑幾秒的迴圈/大量計算，取消後仍跑到底——白耗電、可能覆寫新結果。
- ✅ 迴圈內 `try Task.checkCancellation()`（拋 `CancellationError`）或查 `Task.isCancelled` 提早 return；下游 async API（URLSession async 版）本身會回應取消。
- 清理工作若也是 async 且必須完成，注意它同樣可能被取消——必要時在 `defer`/結束路徑用不受取消影響的方式收尾。
- **判別法**：工作長到「使用者可能中途離開」→ 一定要有 checkCancellation 點；瞬間完成的不必。

## 6. 橋接舊 API：continuation 的 resume 恰一次（紅線）

**用 `withCheckedContinuation` / `withCheckedThrowingContinuation` 把 completion handler/delegate 包成 async；`continuation.resume` 必須在每條路徑上恰好呼叫一次。**

- ❌ 零次：某個 error 分支或 early return 忘了 resume——這個 async 函式永久掛起，呼叫端的 Task 永遠不回來（畫面轉圈到天荒地老），且不會 crash 所以難查。
- ❌ 兩次：success 和 failure callback 都可能觸發、或 callback 被呼叫多次卻各 resume 一次——`checked` 版會直接 crash（`SWIFT_CONTINUATION_MISUSE`），`unsafe` 版是未定義行為。
- ✅ 每條分支都導向恰一次 resume；callback 可能多次觸發時，用旗標確保只 resume 第一次：
  ```swift
  await withCheckedThrowingContinuation { cont in
      api.fetch { result in
          switch result {
          case .success(let v): cont.resume(returning: v)
          case .failure(let e): cont.resume(throwing: e)
          }
      }   // 確認 fetch 的 callback 保證只呼叫一次；不確定就加 hasResumed 旗標
  }
  ```
- **開發期一律用 `withCheckedContinuation`**（誤用會明確報錯），確認無誤且效能敏感才換 `Unsafe`。
- **判別法**：把 completion handler 的每一條可能路徑（成功、各種失敗、被呼叫零次、被呼叫多次）列出來，逐條確認 resume 次數是 1。這是 checklist，不是靠讀一遍覺得對。

## 常見錯誤

| 錯誤 | 症狀 | 修法 |
|------|------|------|
| 進場用 `Task {}` 而非 `.task` | 快速進出畫面累積殭屍請求 | 綁生命週期的 `.task {}` |
| VM 不標 `@MainActor`，補 async 切換 | 偶發背景改 UI、資料競爭 | 型別層 `@MainActor` |
| `@unchecked Sendable` 壓警告 | release 高併發資料競爭 | 改值型別/actor，真的做到 Sendable |
| continuation 某分支漏 resume | async 函式永久掛起、UI 卡死 | 逐路徑確認 resume 恰一次 |
| 序列 `await` 兩個獨立請求 | 白等一倍時間 | `async let a = ...; async let b = ...` 再一起 await |
| 取消後長工作續跑 | 耗電、舊結果覆蓋新結果 | 迴圈內 `try Task.checkCancellation()` |
