> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/android/references/compose-ui.md) · 繁體中文（正本 / canonical）

# Compose UI 判準（compose-ui.md）

適用：寫/改 Composable、UI 卡頓、recomposition 過多、不知道用哪個副作用 API。

## 1. 何時抽 Composable（別太早，也別太晚）

**抽的判準（滿足任一）：**
- 同一段 JSX 式結構第 3 次出現（2 次先忍住——過早抽象比重複更難改）。
- 該區塊需要獨立 preview 或獨立測試。
- 該區塊有自己的 `remember` 狀態（狀態邊界就是元件邊界）。
- 父元件超過 ~100 行且此區塊語意獨立（有名字可取，如 `OrderSummaryCard`）。

- ❌ 每個 Row/Column 都抽成函式，元件樹 8 層深，改一個 padding 要跳 4 個檔案。
- ✅ 以「語意單位」抽（一張卡片、一列項目），純排版容器留在原地。

**參數判準**：Composable 收「它要顯示的資料 + 事件 callback」，不收 ViewModel。
- ❌ `fun OrderCard(viewModel: OrderViewModel)`——無法 preview、無法測試、耦合死。
- ✅ `fun OrderCard(order: OrderUi, onCancelClick: () -> Unit)`——preview 只要造一個假 order。

## 2. Recomposition 效能判準

**症狀出現才優化，但這幾條是免費的、一開始就照做：**

- 傳進 Composable 的 lambda 不要每次重建捕捉不穩定的東西；方法參照 `viewModel::onSubmit` 或 `remember` 的 lambda 優先。
- List 的 `items()` 一定給 `key`——沒 key 的話插入一筆會導致整列 recompose + 狀態錯位。
- 讀 `State` 的位置越低越好：只有真正用到值的 Composable 才讀它。
  - ❌ 父元件讀 `scrollState.value` 再往下傳 → 每滾一格整棵樹 recompose。
  - ✅ 需要值的葉節點自己讀，或傳 `() -> Float` 延遲讀取。
- 高頻變動的值（動畫、捲動）驅動 layout 時，用 `Modifier.graphicsLayer{}`/`offset{}` lambda 版本，跳過 recomposition 直接進 layout/draw 階段。

**穩定性判準**：參數若是 `List<T>`、外部 module 的 class，Compose 視為不穩定 → 父層變動時無條件重組。
- 修法優先序：① 用 `ImmutableList`/kotlinx.collections.immutable ② data class 加 `@Immutable`（你保證不變時才加）③ 不確定就先量測（Layout Inspector 的 recomposition count），別憑感覺加註解。

## 3. 副作用 API 選擇（決策表）

| 需求 | 用 | 常見誤用 |
|------|-----|---------|
| 進入畫面時做一次事（載入、追蹤） | `LaunchedEffect(Unit)`（或以真正的重啟條件當 key） | 寫在 Composable 本體 → 每次 recomposition 重打 |
| key 變了要重做（換 id 重新載入） | `LaunchedEffect(id)` | 用 `remember` 快取舊結果不刷新 |
| 離開 composition 要清理（監聽器、sensor） | `DisposableEffect` | 只註冊不 dispose → 洩漏 |
| 把常變的值給長壽命 lambda 用 | `rememberUpdatedState` | 直接捕捉 → 拿到過期值 |
| 昂貴計算的結果衍生自 state | `derivedStateOf` + `remember` | 對便宜計算濫用，反而更慢 |
| 要在協程裡呼叫（動畫、scroll） | `rememberCoroutineScope` | 在 onClick 裡用 LaunchedEffect（編譯不過才發現） |

- ❌ `LaunchedEffect(uiState)`——整個 uiState 當 key，任何欄位變都重跑副作用（Toast 重彈、重新載入迴圈）。
- ✅ key 放「真正該觸發重跑的最小值」：`LaunchedEffect(uiState.userMessage)`。

## 4. Collect 州流的正確姿勢

- Compose 裡一律 `collectAsStateWithLifecycle()`（lifecycle-runtime-compose），不是 `collectAsState()`——後者在 App 進背景後仍持續 collect，白耗電並可能觸發背景限制問題。
- 同一條 Flow 需要多處 collect → 上游 `stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), initial)`，不要各處各自 collect 觸發多次上游查詢。5000ms 是為了轉螢幕不重載。

## 5. Preview 與可測性

- 每個含邏輯分支的 Composable 至少一個 `@Preview`，覆蓋 Loading/Error/Success 三態——preview 蓋不出來通常代表參數設計錯（收了 ViewModel 或 Context）。
- 文字寫死在 Composable 裡 → 移到 `strings.xml`。判準：使用者看得到的字串一律資源化（多語系與 QA 都靠它）。

## 常見錯誤

| 錯誤 | 症狀 | 修法 |
|------|------|------|
| `if (loading) Spinner() else Content()` 兩者無共同 key | 狀態切換時 Content 內部狀態全失 | 穩定的結構 + 覆蓋層，或 `Crossfade` |
| `Modifier` 參數放中間 | 呼叫端無法照慣例傳第一個可選參數 | modifier 永遠是第一個可選參數、預設 `Modifier` |
| 在 Composable 裡 `remember { mutableStateOf(初始值來自參數) }` 不帶 key | 參數變了畫面不變 | `remember(param)` 或改為受控元件 |
| LazyColumn 裡放不定高的巢狀 LazyColumn | crash：infinite height | 攤平成單一 LazyColumn 多種 item type |
