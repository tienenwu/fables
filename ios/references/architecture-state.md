> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/ios/references/architecture-state.md) · 繁體中文（正本 / canonical）

# 架構與狀態判準（architecture-state.md）

適用：新增畫面/功能、決定狀態放哪、選 property wrapper、判斷要不要 ViewModel、建模導航。
Compose 對照：SwiftUI 的 `body` ≈ Composable 函式，`@State` ≈ `remember { mutableStateOf }`，`@Observable` 類 ≈ ViewModel 持有的 StateFlow。差別：SwiftUI 靠 property wrapper 宣告「誰擁有、誰觀察」，選錯 wrapper 的後果是 UI 靜默不更新，不像 Compose 會明顯漏 recompose。

## 1. 狀態擁有權決策表（選錯 → 畫面靜默壞掉）

| 狀態是… | 用（iOS 17+） | 判別法 | 放錯的失敗情境 |
|---------|--------------|--------|----------------|
| View 私有、值型別（開合、選取、輸入草稿） | `@State private var` | 這個 View 是唯一擁有者、離開畫面遺失也無所謂 | 放成 `let`：改了不觸發重繪 |
| 從父層傳入、要雙向綁定（`TextField`、`Toggle`） | 參數 `@Binding var` | 子 View 要改、但擁有者是父層 | 傳值不傳 Binding：子 View 改了父層不知道 |
| 有邏輯的參考型別狀態物件（跨多 View、含業務狀態） | `@Observable` class + 父層 `@State` 持有 | iOS 17+ 首選，欄位級精準觀察 | 把 class 直接放 `@State` 但沒 `@Observable`：改欄位不更新 UI |
| 從環境往下貫穿多層（主題、登入 session、router） | `@Environment(Type.self)` | 中間層不該被迫逐層轉傳 | 逐層當參數傳：加一層要改一整串簽名 |
| iOS 16 以下的觀察物件 | `@StateObject`（擁有）/ `@ObservedObject`（傳入）+ `ObservableObject` | 只在無法要求 iOS 17 時用 | 見 §1.1 |

### 1.1 `@StateObject` vs `@ObservedObject`（iOS 16 以下的經典陷阱）

- **擁有者用 `@StateObject`，接收者用 `@ObservedObject`**。`@StateObject` 只在 View 首次出現時建立一次，跨 body 重算存活。
- ❌ 在 View 裡 `@ObservedObject var vm = MyViewModel()`——父層每次重算就 `new` 一個新 VM，畫面狀態每次刷新歸零（等同 Compose 裡把 ViewModel 建在 Composable 本體）。
- ✅ 擁有者 `@StateObject var vm = MyViewModel()`；子 View 收 `@ObservedObject var vm: MyViewModel`——只有一份、活得夠久。
- iOS 17+ 用 `@Observable` 就沒這組區分：擁有方一律 `@State var vm = MyViewModel()`，傳入方直接收 `let vm: MyViewModel`。

**判別法**：`@State` 存值型別、或存 `@Observable`/`@StateObject` 的「首次建立」；reference type 要被 SwiftUI 追蹤變更，一定要走 `@Observable`（新）或 `ObservableObject`（舊），不能裸放 `@State`。

## 2. MV vs MVVM（SwiftUI 何時根本不需要 ViewModel）

**判準：滿足任一才建 ViewModel（`@Observable` 物件），否則 View 直接持 `@State` + 呼叫 model 層：**
- 這段狀態/邏輯要被 ≥2 個 View 共用，或要在導航間存活。
- 有值得獨立單元測試的分支邏輯（表單驗證、金額計算、狀態機）。
- 需要注入相依（repository、service）以便測試替換。

- ❌ 每個畫面反射性配一個 `SomeView` + `SomeViewModel`，VM 裡只有 `@Published var items` 和一個 `load()` 轉呼 repository——純轉手的 VM 只是多一層樣板，SwiftUI 的 `@State` + `.task` 已經夠。
- ✅ 純展示畫面：`@State private var items` + `.task { items = try await repo.fetch() }`，不建 VM；複雜表單/多來源組合才升級成 `@Observable` VM。

**Compose 對照**：Compose 幾乎總有 ViewModel（因 Composable 無實例狀態、要扛設定變更）；SwiftUI 的 `@State` 本身跨 body 存活且能扛旋轉，所以「無 VM 的 View」是合法且常見的常態，不是偷懶。

## 3. 單向資料流

- 狀態往下（傳值或 `@Binding`），事件往上（closure callback 或呼叫 `@Observable` 物件的方法）。View 不做業務判斷。
- ❌ 在 `body` 裡寫 `if user.plan == .premium && !user.expired { ... }` 決定顯示——業務規則進了 View，換畫面要複製。
- ✅ model 暴露 `var canAccessPremium: Bool`，View 只問「顯示與否」——規則一份。
- 子 View 收「要顯示的資料 + 事件 closure」，不收整個 VM。
  - ❌ `OrderCard(vm: OrderViewModel)`——無法用 `#Preview` 造假、耦合死。
  - ✅ `OrderCard(order: OrderUI, onCancel: () -> Void)`——preview 只要造一個假 order。

## 4. body 必須便宜且無副作用

`body` 是純函式：給定狀態算出畫面，SwiftUI 每幀可能呼叫多次、順序不保證。

- ❌ 在 `body` 或 computed property 裡發網路請求、寫檔、`objectWillChange.send()`、改別的 `@State`——每次重算重跑，載入風暴 + 潛在無限重繪迴圈。
- ✅ 副作用放 `.task {}`（進場觸發、綁 View 生命週期自動取消）、`.onChange(of:)`、按鈕的 `action`。
- ❌ 在 `body` 裡跑 O(n) 排序/過濾大陣列——每次重算重跑。
- ✅ 昂貴衍生值存進 `@Observable` 物件、在資料變更時算一次；或用 `let sorted = ...` 前先確認呼叫頻率低。
- **判別法**：問「這行如果一秒被呼叫 60 次會怎樣？」會發請求/爆 CPU/改狀態 → 不准放 body。

## 5. NavigationStack：導航是狀態，不是指令

**用 `NavigationStack(path:)` 綁定一個 path 陣列，導航＝改陣列，不是散落各處的 `isActive` 布林。**

- ❌ 每個目的地一個 `@State var showDetail = false` + `.navigationDestination(isPresented:)`——五層導航五個布林，深連結（一次跳三層）無從表達，回退對不上。
- ✅ `@State var path: [Route] = []`（`Route: Hashable` enum），`NavigationStack(path: $path)` + `.navigationDestination(for: Route.self)`；push 是 `path.append(.detail(id))`，深連結是 `path = [.a, .b, .c]`，pop to root 是 `path.removeAll()`。
- **判別法**：導航狀態要能被程式一次設定（深連結、還原上次位置、登出清空）→ 必須是可檢視可修改的狀態，`isPresented` 布林做不到。
- sheet/fullScreenCover 同理：用 `.sheet(item: $selectedItem)`（item 為可選狀態）而非孤立布林，才能帶資料且互斥。

## 常見錯誤

| 錯誤 | 後果 | 修法 |
|------|------|------|
| reference type 放裸 `@State`（未 `@Observable`） | 改欄位 UI 不更新 | 類標 `@Observable`，或改用值型別 |
| `@ObservedObject var vm = VM()`（自己 new） | 每次刷新狀態歸零 | 擁有者 `@StateObject`/`@State`，勿在接收處 new |
| 用 `@Binding` 傳只讀資料 | 徒增耦合、可被子層意外改寫 | 只讀就傳值 `let` |
| 大量 `@State` 散在一個巨型 View | 難測、body 肥大 | 抽 `@Observable` model 或拆子 View |
| 在 `body` computed 屬性做副作用 | 重繪迴圈、重複請求 | 移到 `.task`/`.onChange`/action |
