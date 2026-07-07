> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/android/references/coroutines-lifecycle.md) · 繁體中文（正本 / canonical）

# 協程與生命週期判準（coroutines-lifecycle.md）

適用：任何 suspend/Flow/背景工作、洩漏排查、ANR、「畫面銷毀後還在跑」。

## 1. Scope 選擇（決策表）

| 這個工作應該活多久 | 用 | 絕不用 |
|---------------------|-----|--------|
| 跟著畫面（ViewModel）走 | `viewModelScope` | GlobalScope |
| 跟著 UI 元素可見期走 | `viewLifecycleOwner.lifecycleScope` + `repeatOnLifecycle` | Fragment 的 `lifecycleScope` 直接 collect（view 銷毀後仍活著） |
| 比畫面長（上傳完成才算數） | 注入的 application 級 scope（`CoroutineScope(SupervisorJob()+Dispatchers.Default)` 由 DI 提供） | viewModelScope（畫面關了工作就被砍） |
| 必須跨進程死亡存活（重開機也要跑） | WorkManager | 任何協程 scope |

**判別法**：問「使用者離開畫面後，這件事該繼續嗎？」
- 否 → viewModelScope。是，但 App 殺掉就算了 → application scope。是，且殺掉也要恢復 → WorkManager。
- ❌ 用 `GlobalScope.launch { uploadPhoto() }`「反正要傳完」——沒有錯誤邊界、無法取消、測試抓不到；App 級需求用「注入的 App 級 scope」，語意相同但可控可測。

## 2. Dispatcher 判準

- **切 Dispatcher 是實作者的責任，不是呼叫者的**：suspend 函式必須「main-safe」——內部自己 `withContext(ioDispatcher)`，呼叫端永遠可以在 Main 直接呼叫。
  - ❌ ViewModel 每次呼叫都 `withContext(Dispatchers.IO) { repo.fetch() }`——防禦性切換散落各處，漏一處就 ANR。
  - ✅ `repo.fetch()` 內部保證 main-safe，ViewModel 直接呼叫。
- Retrofit suspend 與 Room suspend 本身已 main-safe，不需要再包 `withContext(IO)`——多包一層只是浪費。
- CPU 密集（解析大 JSON、圖像處理）→ `Dispatchers.Default`；等待型 IO → `Dispatchers.IO`。分不清時：會吃滿一顆核心的用 Default。
- Dispatcher 一律經 DI 注入（見 architecture-state.md §5），測試才能換 TestDispatcher。

## 3. Flow collect 的位置與方式

- **UI collect Flow 的唯一姿勢**：Compose 用 `collectAsStateWithLifecycle()`；View 體系用
  `viewLifecycleOwner.lifecycleScope.launch { repeatOnLifecycle(STARTED) { flow.collect{} } }`。
  - ❌ `lifecycleScope.launch { flow.collect{} }` 沒包 repeatOnLifecycle——App 進背景仍在 collect，回前台時又疊一份。
- **冷流做一次性請求，StateFlow 做狀態**：Repository 回傳冷 Flow 或 suspend；狀態的「熱」化只發生在 ViewModel（`stateIn`）。
  - ❌ Repository 回傳 StateFlow——狀態擁有者變兩層，快取失效邏輯說不清。
- `catch` 操作符只攔上游：放在 `map` 之後、`collect` 之前；collect 區塊自己的例外要在 collect 端 try。

## 4. 取消是正確性問題，不是優化

- 協程取消是**協作式**的：長迴圈裡不呼叫 suspend 函式就永遠取消不掉。CPU 迴圈內插 `ensureActive()` 或 `yield()`。
- `try/finally` 裡要做 suspend 清理 → `withContext(NonCancellable)`，否則清理本身被取消。
- ❌ 捕捉 `CancellationException` 後吞掉（`catch (e: Exception)` 一網打盡）——取消訊號被吃掉，結構化併發失效，工作變殭屍。
- ✅ `catch (e: Exception)` 的第一行：`if (e is CancellationException) throw e`，或精準捕捉業務例外。

## 5. 洩漏典型與排查順序

**排查順序（由便宜到貴）**：
1. 全案搜 `GlobalScope`、`DisposableEffect` 缺 onDispose、`object` 單例持 listener。
2. 搜「單例/companion 持有 Activity Context 或 View」——最常見洩漏源。
3. LeakCanary（debug 依賴加了就有）——修洩漏前先讓它指名道姓，不要憑猜測改。

| 洩漏典型 | 為什麼 | 修法 |
|----------|--------|------|
| 單例持 `context`（Activity 的） | Activity 銷毀不了 | 建構時就 `context.applicationContext` |
| 註冊 BroadcastReceiver/listener 不解除 | 系統持著你的參照 | 對稱註冊/解除；Compose 用 DisposableEffect |
| Handler.postDelayed 長延遲 | message queue 持有外部類 | 生命週期結束時 removeCallbacks；或改協程 delay（可取消） |
| Fragment 持 binding 不清 | view 銷毀後 binding 仍指著 | onDestroyView 置 null，或用委託 |

## 6. ANR 判準

- 主執行緒 5 秒無回應即 ANR。嫌疑排序：主執行緒同步 IO（SharedPreferences `commit()`、檔案、DB 非 suspend 呼叫）> 主執行緒解析大資料 > 鎖競爭。
- ❌ 同一個 ANR 換三種寫法還在（打地鼠）——先用 StrictMode（debug 開 `detectAll().penaltyLog()`）或 Perfetto 找出**真正阻塞的呼叫**再動手。
- `runBlocking` 在生產程式碼的主執行緒 = 紅線；它出現在 main 的唯一合法位置是測試。

## 常見錯誤

| 錯誤 | 症狀 | 修法 |
|------|------|------|
| viewModelScope 裡跑「必須完成」的寫入 | 使用者秒退畫面，資料寫一半 | application scope 或 WorkManager |
| 並行呼叫兩個 API 卻用序列 await | 白白慢一倍 | `coroutineScope { val a=async{}; val b=async{}; }` |
| SupervisorJob 誤解 | 以為 async 的例外會被吞 | async 的例外在 await 時拋出，照樣要接 |
| 測試不用 TestDispatcher | 測試偶爾紅（真延遲） | `runTest` + 注入 StandardTestDispatcher |
