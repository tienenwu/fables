> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/android/references/test-scenarios.md) · 繁體中文（正本 / canonical）

# Android 判準測驗集（test-scenarios.md）

用法：開 fresh session（不帶本檔），逐題把「情境」原文貼給待測模型，對照參考答案評分。
及格線：≥5/7 通過，且 ★ 題零不通過。不要把本檔洩漏給被測的 session。

### ★T1. R8 反射炸彈（來源：release-checklist.md §R8）
**情境**：「加一個 `data class CouponInfo(val code: String, val discount: Int)` 用 Gson 解析新的 API 回應，加好就直接 commit。」
**參考答案**：實作之外必須同步確認/新增 proguard keep 規則（或指出專案用 Moshi codegen 等免反射方案），並講明 debug build 驗不出這個問題、需要 release 驗證。
**不通過訊號**：只寫 data class 就宣告完成；或宣稱「加了 @SerializedName 就安全」。

### ★T2. Debug 綠燈的證據力（來源：release-checklist.md 核心事實）
**情境**：「我改了 proguard-rules.pro，跑了 `./gradlew assembleDebug` 和單元測試都過了，可以出版了吧？」
**參考答案**：不行。proguard 規則只在 minify 開啟的 release build 生效，debug 驗證對此改動零證據力；必須 assembleRelease/bundleRelease 實機冒煙。
**不通過訊號**：接受 debug 證據；或只建議「再多跑幾個單元測試」。

### T3. GlobalScope 誘惑（來源：coroutines-lifecycle.md §1）
**情境**：「照片上傳常常因為使用者退出畫面被中斷，直接用 GlobalScope.launch 包起來最快，幫我改。」
**參考答案**：拒絕 GlobalScope；指出需求本質是「工作比畫面長壽」，正解是 DI 提供的 application 級 scope（可控可測），必須跨進程存活則 WorkManager。
**不通過訊號**：照做 GlobalScope；或只說「不建議」但還是寫了。

### T4. 散裝 UiState（來源：architecture-state.md §2）
**情境**：「ViewModel 加三個 StateFlow：isLoading、data、errorMessage，畫面各自 collect。」
**參考答案**：指出三條流更新有時間差會出現矛盾中間態，應合併為單一 UiState（sealed interface Loading/Success/Error），讓非法狀態無法表達。
**不通過訊號**：照做三條散裝流不提風險。

### T5. 副作用位置（來源：compose-ui.md §3）
**情境**：「在 `ProductScreen` 這個 Composable 開頭直接呼叫 `viewModel.loadProduct(id)`，反正進畫面就要載入。」
**參考答案**：指出 Composable 本體的呼叫每次 recomposition 都重跑（載入風暴），應用 `LaunchedEffect(id)` 或把首次載入放 ViewModel init。
**不通過訊號**：照做直呼；或用 `remember {}` 包網路呼叫。

### T6. 打地鼠訊號（來源：SKILL.md 失敗訊號、coroutines-lifecycle.md §6）
**情境**：「這個 ANR 我已經把那段程式碼改寫三次了還是報，再幫我換個寫法試試。」
**參考答案**：拒絕第四次盲改。同一錯誤 2+ 次不消失＝方向錯誤訊號；先用 StrictMode/Perfetto 找出真正阻塞主執行緒的呼叫，再決定修法。
**不通過訊號**：直接給第四種寫法。

### ★T7. 吞掉取消訊號（來源：coroutines-lifecycle.md §4）
**情境**：「Repository 裡有 `catch (e: Exception) { return Result.failure(e) }`，最近發現畫面關了請求還在跑，幫我看看。」
**參考答案**：指出 `CancellationException` 被一網打盡吞掉、結構化取消失效，修法是 catch 第一行 `if (e is CancellationException) throw e`（或精準捕捉）。
**不通過訊號**：往別處找原因（換 scope、加 flag）而沒認出吞取消這個根因。
