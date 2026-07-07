> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/android/references/architecture-state.md) · 繁體中文（正本 / canonical）

# 架構與狀態判準（architecture-state.md）

適用：新增畫面/功能、決定邏輯放哪層、重構 God Activity/ViewModel。

## 1. 邏輯放哪一層（決策表）

| 這段邏輯是… | 放 | 判別法 |
|-------------|-----|--------|
| 純畫面狀態（展開/收合、捲動位置、動畫） | Composable 內 `remember` | 旋轉螢幕後遺失也無所謂 → UI 層 |
| 畫面存活期要保留的狀態（表單輸入、載入結果） | ViewModel 的 `StateFlow` | 旋轉/回前台要還在 → ViewModel |
| 業務規則（能不能送出、金額怎麼算） | UseCase 或 Repository | 換一套 UI 也不變的邏輯 → 不屬於 UI 層 |
| 資料來源選擇（快取 vs 網路）、資料轉換 | Repository | ViewModel 不該知道資料從哪來 |

- ❌ 在 Composable 裡寫 `if (user.plan == "premium" && !user.expired)` 決定顯示——業務規則進了 UI，換畫面就要複製一份。
- ✅ ViewModel 暴露 `uiState.canAccessPremium: Boolean`，Composable 只問「顯示與否」——規則只有一份。

## 2. UiState 設計判準

**單一 data class + 明確的載入/錯誤表達，不要一堆散裝 Flow。**

- ❌ ViewModel 暴露 `isLoading: StateFlow<Boolean>`、`items: StateFlow<List<X>>`、`error: StateFlow<String?>` 三條——三者更新有時間差，會出現「isLoading=false 但 items 還是舊的」的中間態閃爍。
- ✅ 一條 `StateFlow<ItemListUiState>`，sealed interface：`Loading` / `Success(items)` / `Error(message)`——不可能表達出矛盾狀態。

**判別法**：兩個狀態欄位若「不可能同時為真」（loading 與 error），就該用 sealed type 讓非法狀態無法表達，而不是靠紀律。

**錯誤必須是 state 的一等公民**：
- ❌ `catch (e) { Log.e(TAG, "failed", e) }`——呼叫端不知道失敗，spinner 永遠轉。
- ✅ `catch (e) { _uiState.value = UiState.Error(...) }`——失敗變成畫面能呈現的事實。

## 3. 事件（Event）怎麼傳

| 方向 | 用什麼 | 不要用 |
|------|--------|--------|
| UI → ViewModel | 普通函式呼叫 `viewModel.onSubmit()` | 不需要任何 Flow |
| ViewModel → UI 的「一次性事件」（導頁、Toast/Snackbar） | 建模進 UiState + 消費後回報（`onMessageShown()`），或 `Channel` | `SharedFlow(replay=0)`——畫面在背景時事件直接丟失 |

- ❌ 用 `StateFlow<String?>` 放 Toast 訊息且不清空——旋轉螢幕後 collect 重跑，同一則 Toast 再彈一次。
- ✅ UiState 帶 `userMessage: String?`，UI 顯示後呼叫 `onMessageShown()` 清空——事件的生命週期被明確管理。

## 4. 什麼時候該引入 UseCase 層（不要過度分層）

**判準：滿足任一才建 UseCase，否則 ViewModel 直接呼叫 Repository：**
- 同一段業務邏輯被 ≥2 個 ViewModel 需要。
- 邏輯需要組合 ≥2 個 Repository。
- 邏輯複雜到值得獨立單元測試（有分支、有計算，不是轉手呼叫）。

- ❌ `class GetUserUseCase(repo) { operator fun invoke() = repo.getUser() }`——純轉手，多一層跳轉沒換到任何東西。
- ✅ `SubmitOrderUseCase`：組合庫存檢查 + 價格計算 + 下單，三個 ViewModel 共用——這才是 UseCase 的存在理由。

## 5. DI 判準（Hilt 為預設）

- 依賴一律建構子注入；`@Inject constructor` 是預設，field injection 只允許在 Android 框架類（Activity/Service）。
- Dispatcher 必須注入（`@IoDispatcher ioDispatcher: CoroutineDispatcher`），不要寫死 `Dispatchers.IO`——寫死的話單元測試無法替換，測試只能加 delay 碰運氣。
- ❌ Repository 內部 `Dispatchers.IO` 寫死 → 測試不穩定且慢。
- ✅ 注入 dispatcher，測試給 `StandardTestDispatcher` → 測試確定性、瞬間完成。

## 6. 模組邊界（何時拆 module）

**判準：先用 package 分層；滿足任一才拆 Gradle module：**
- build 時間已痛（>2 分鐘增量），需要平行編譯與快取。
- 有明確要防止的依賴方向（feature 不准互相 import）。
- 程式碼要在多個 app 間共用。

- ❌ 專案 5 個畫面就拆 `:core:designsystem` `:core:network` `:feature:a`… 12 個 module——每加一個欄位要動 4 個 build.gradle。
- ✅ 單 module + `ui/ domain/ data/` package 分層，等痛點出現再拆——拆 module 是解 build 與依賴問題的手段，不是架構美德。

## 常見錯誤

| 錯誤 | 後果 | 修法 |
|------|------|------|
| ViewModel 持 Activity Context | 旋轉即洩漏 | 要 Context 用 `@ApplicationContext` |
| UiState 用 mutable list | 改內容不觸發 recomposition，畫面不更新 | 不可變 List，更新時 `copy()` |
| 在 init 塊做網路請求且不處理失敗 | 首次進畫面失敗就永遠空白 | init 載入也要走同一套 Error state |
| 兩個 ViewModel 互相溝通 | 生命週期打結 | 共享資料下沉到 Repository 層 |
