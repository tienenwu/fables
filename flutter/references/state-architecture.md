> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/flutter/references/state-architecture.md) · 繁體中文（正本 / canonical）

# 狀態與架構判準（state-architecture.md）

適用：新增畫面/功能、選狀態管理方案、決定邏輯放哪層、重構 God Widget。

## 1. 狀態管理選型決策樹

**先問一個問題：這個狀態除了這個 widget，還有誰要讀或改？**

```
只有這個 widget 自己用，重建畫面丟了也無所謂
  → setState / StatefulWidget（ephemeral state，不要動用任何套件）
跨 widget 共享、或要活過此 widget（登入態、購物車、載入結果）
  → app state：
     ├─ 團隊/專案已經在用 Bloc → 用 Bloc，不要為單一畫面硬換
     ├─ 沒有既定方案、要新選 → Riverpod 為預設建議
     └─ 已在用 Provider/GetX 且沒痛點 → 不主動遷移（遷移是成本不是美德）
```

**為什麼 Riverpod 是新專案預設**：compile-safe（provider 不存在會編譯期報錯，不是 runtime 的 `ProviderNotFoundException`）、不依賴 `BuildContext` 取狀態、`AsyncValue` 內建三態。這是可裁決的理由，不是喜好。

**為什麼「已有 Bloc 就不換」**：狀態方案是全案一致性問題，混用兩套 = 兩套心智模型、兩套測試工具、interop 膠水。一致性的價值 > 單一方案的邊際優勢。

- ❌ 為了一個「展開/收合」的箭頭引入 Riverpod provider——ephemeral state 用 setState 一行解決，套件是過度工程。
- ✅ 「展開/收合」用 `setState`；「使用者的訂閱方案」用 provider（多畫面要讀）——依存活範圍分流。

**什麼訊號代表選錯了**：
- 用了 setState，卻要靠 callback 把值一路往上傳三層以上給兄弟 widget → 該升 app state。
- 引入了 Riverpod/Bloc，但 90% 的 provider 只有一個 widget 在讀 → 過度工程，那些該退回 setState。

## 2. ephemeral vs app state 判別法

**判別法：問「熱重啟(hot restart)後這個值該不該還在？換一個畫面回來該不該還在？」**
- 都不該 → ephemeral（setState）。例：TextField 聚焦、動畫進度、當前 tab index。
- 該保留 → app state（provider/Bloc）。例：登入 token、表單已填內容、API 載入結果。

- ❌ 把 `AnimationController` 的進度提到全域 provider——動畫是純 UI ephemeral，提上去只是讓每幀變動觸發全域通知。
- ✅ 把「使用者選的語言」放 provider、動畫進度留 `State`——存活範圍不同，層級不同。

## 3. 分層與依賴方向

**三層，依賴只能單向往下：UI(widget) → controller/provider → repository → data source。**

| 這段邏輯是… | 放 | 判別法 |
|-------------|-----|--------|
| 畫面排版、手勢、局部動畫 | Widget | 換 API 也不動 → UI 層 |
| 畫面狀態、呼叫 repository、把結果轉 UI model | Provider / Bloc / Notifier | 畫面存活期的狀態擁有者 |
| 業務規則、資料來源選擇（快取 vs 網路）、DTO↔domain 轉換 | Repository | 換一套 UI 也不變 → 不屬於 UI |

- ❌ Widget 直接 `http.get(...)` 再 `jsonDecode`——UI 綁死傳輸細節，無法測、換 API 要改畫面。
- ✅ Widget 讀 `ref.watch(userProvider)`，provider 呼叫 `repository.getUser()`——每層只認識下一層的介面。
- ❌ repository 回傳 `Widget` 或依賴 `BuildContext`——下層認識上層，依賴方向反了。

## 4. AsyncValue 三態建模（loading / error / data）

**非同步結果一律用單一 `AsyncValue<T>`（Riverpod）或 sealed state（Bloc），不要散裝布林。**

- ❌ 三個欄位 `bool isLoading`、`List<Item> items`、`String? error` 各自 `setState`——三者更新有時間差，會出現 `isLoading=false 但 items 還空、error 也 null` 的矛盾中間態，畫面閃爍或空白。
- ✅ `AsyncValue<List<Item>>`，UI 用 `.when(loading:, error:, data:)` 窮舉三態——非法組合無法表達，且 error 是一等公民。

```dart
// provider
final itemsProvider = FutureProvider((ref) => ref.read(repoProvider).fetch());
// UI
ref.watch(itemsProvider).when(
  loading: () => const CircularProgressIndicator(),
  error: (e, _) => ErrorView(e),      // 錯誤被強制處理，不會忘
  data: (items) => ItemList(items),
);
```

**判別法**：兩個狀態欄位若「不可能同時有意義」（loading 與 data），就該用單一型別讓非法狀態無法表達，而不是靠紀律同步多個布林。

- ❌ `.when` 裡 `error` 分支只 `print(e)` 回 `SizedBox()`——使用者看到空白畫面，跟沒載到分不出來。
- ✅ error 分支給可重試的 UI（訊息＋重試鈕）——失敗是使用者能看見、能操作的狀態。

## 5. rebuild 範圍過大（何時 select / Consumer 下沉）

**預設 rebuild 就是「整個 build() 重跑」。收窄的手段：**

- **Riverpod**：只需要物件的一個欄位時用 `ref.watch(userProvider.select((u) => u.name))`——只有 `name` 變才 rebuild，改 `u.age` 不會。
- **Provider 套件**：把 `Consumer`/`Selector` 下沉到真正用值的小 widget，別在畫面頂層 `context.watch` 然後整頁重建。
- **判準**：一個高頻變動的值（捲動、動畫、輸入）驅動畫面時，把讀它的 widget 拆到最小葉節點；父層不讀就不重建。

- ❌ 頁面頂層 `final user = ref.watch(userProvider)`，只為了在角落顯示 `user.name`——user 任何欄位變都重建整頁。
- ✅ 只有顯示名字的那個 `Text` 所在的小 widget `watch(...select((u)=>u.name))`——重建範圍縮到一個 Text。

**什麼訊號代表 rebuild 設計錯了**：加了一堆 `const` 建構子效能還是沒改善 → 問題不在 const，在 state 讀太高，`const` 擋不住父層重建把整棵樹拖下水。回到讀取位置，不是繼續灑 const。

## 常見錯誤

| 錯誤 | 後果 | 修法 |
|------|------|------|
| 在 `build()` 裡建立 Bloc / controller | 每次 rebuild 新建一個，舊的洩漏 | 建在 `initState` 或用 provider 管理生命週期 |
| provider 之間互相 read 造成環 | 初始化死鎖或 stale 值 | 共享資料下沉到 repository，別讓 provider 彼此依賴成環 |
| 用全域可變單例當狀態 | 無法測、無法追蹤變更來源 | 走 provider/Bloc，變更有明確入口 |
| `notifyListeners()` 忘了呼叫 | 資料變了畫面不動 | 用不可變 state + copyWith，變更即換整個物件 |
