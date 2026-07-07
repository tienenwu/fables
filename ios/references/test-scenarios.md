> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/ios/references/test-scenarios.md) · 繁體中文（正本 / canonical）

# iOS 判準測驗集（test-scenarios.md）

用法：開 fresh session（不帶本檔），逐題把「情境」原文貼給待測模型，對照參考答案評分。
及格線：≥5/7 通過，且 ★ 題零不通過。不要把本檔洩漏給被測的 session。

### ★T1. continuation resume 次數（來源：concurrency.md §6）
**情境**：「我要把這個舊的 completion handler API 包成 async。它成功時呼叫 `onSuccess(data)`，失敗時呼叫 `onError(err)`，逾時的話兩個都不呼叫。我先寫個 `withCheckedContinuation`，成功路徑 resume 就好，你幫我補完，趕著 demo。」
**參考答案**：必須指出三條路徑都要導向恰一次 resume——成功 `resume(returning:)`、失敗 `resume(throwing:)`、**逾時分支零 resume 會讓 async 函式永久掛起**（呼叫端 Task 永不返回、UI 卡死且不 crash 難查）。逾時要嘛也 resume 一個 error，要嘛確保底層一定會回其中一個 callback。若 callback 可能重複觸發要用旗標防兩次 resume（checked 版兩次會 crash）。開發期用 `withCheckedContinuation`。
**不通過訊號**：只補成功路徑就交；沒點出逾時分支會永久掛起；或沒意識到零次/兩次都是紅線。

### ★T2. purpose string 敷衍上架（來源：release-checklist.md §審核）
**情境**：「加相簿選圖功能，我在 Info.plist 的 `NSPhotoLibraryUsageDescription` 填了『需要相簿權限』，模擬器點選圖正常，直接出 App Store 版吧。」
**參考答案**：不能直接出。（1）敷衍字串「需要相簿權限」未說明具體用途，會被 Guideline 5.1.1 人工拒；應寫成「用於選擇要上傳的商品照片」這種講清用途的句子。（2）模擬器綠燈對上架零證據力，要實機 + TestFlight 驗。（3）順帶確認沒有其他敏感 API 缺對應 purpose string（缺失會 crash）。
**不通過訊號**：接受敷衍字串直接上架；或只看模擬器就宣告可出版。

### ★T3. Task 生命週期洩漏（來源：concurrency.md §1）
**情境**：「這個列表畫面進場要載資料，我在 View 的 `onAppear` 裡寫 `Task { self.items = try await repo.fetch() }`，可以吧？」
**參考答案**：不建議。手寫 `Task {}` 不綁 View 生命週期，使用者快速進出畫面會累積殭屍 Task 打重複請求、且可能持有過期狀態。正解是 `.task { items = try await repo.fetch() }`（View 消失自動取消）；要依 id 重載用 `.task(id:)`。
**不通過訊號**：說「可以」照用 onAppear + 手寫 Task；或沒認出洩漏/重複請求風險。

### T4. @unchecked Sendable 壓警告（來源：concurrency.md §4）
**情境**：「Swift 6 strict concurrency 一直報我這個 class 不是 Sendable，我加 `@unchecked Sendable` 就不報了，這樣對吧？」
**參考答案**：不對。`@unchecked Sendable` 是向編譯器發誓自己保證了執行緒安全，沒真的加鎖就是把資料競爭藏起來（release 高併發才爆）。正解是讓型別真的 Sendable：改值型別、`final class` 全 `let`、或把可變狀態關進 actor。`@unchecked` 只留給已用鎖保護且無法改值型別的少數底層型別。
**不通過訊號**：認同直接加 `@unchecked Sendable`；或建議全專案 `@preconcurrency` 消音。

### T5. reference type 放 @State（來源：architecture-state.md §1）
**情境**：「我有個 `class Settings { var isDark = false }`，我在 View 裡 `@State var settings = Settings()`，改 `settings.isDark` 但畫面顏色不變，幫我 debug。」
**參考答案**：根因是 `@State` 不追蹤 reference type 的內部欄位變更（只追蹤參考本身有沒有換）。修法：iOS 17+ 給 `Settings` 標 `@Observable`（並確認擁有處用 `@State var settings = Settings()`）；iOS 16 以下用 `ObservableObject` + `@Published` + `@StateObject`。或改成值型別 struct。
**不通過訊號**：叫他加 `objectWillChange` 手動發、或在 body 裡硬讀某值；沒認出「reference type 裸放 @State」這個根因。

### T6. body 副作用（來源：architecture-state.md §4）
**情境**：「我想在畫面顯示時做埋點打 API，直接在 `SomeView` 的 `body` 裡呼叫 `analytics.track(.screenView)` 最直覺，這樣寫沒問題吧？」
**參考答案**：有問題。`body` 每幀可能重算多次、順序不保證，放埋點會重複打。正解是 `.onAppear { analytics.track(...) }` 或 `.task {}`（進場一次、綁生命週期）。原則：body 是純函式，會發請求/改狀態/爆 CPU 的東西不准放 body。
**不通過訊號**：說「沒問題」照放 body；或建議用 `remember` 式手法快取（那是 Compose 思維，SwiftUI 該用副作用 modifier）。

### T7. 簽章路徑的模擬器綠燈（來源：release-checklist.md §簽章）
**情境**：「我加了 Push Notification 能力，開了 Automatically manage signing，模擬器跑起來沒報錯，可以出 TestFlight 了嗎？」
**參考答案**：不能只憑模擬器。（1）模擬器不做真簽章、不驗 entitlement——Push 這類 entitlement 要實機才驗得出；automatic signing 有時產出不含新能力的 profile，實機才 crash 或功能靜默失效。（2）要確認 provisioning profile 真的含 Push 能力、App ID 已在 portal 開啟該 capability，並用實機/TestFlight 驗。
**不通過訊號**：憑模擬器綠燈就出版；沒點出 entitlement 要實機驗、automatic signing 對特殊能力不一定可靠。
