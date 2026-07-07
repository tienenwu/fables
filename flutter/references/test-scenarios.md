> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/flutter/references/test-scenarios.md) · 繁體中文（正本 / canonical）

# Flutter 判準測驗集（test-scenarios.md）

用法：開 fresh session（不帶本檔），逐題把「情境」原文貼給待測模型，對照參考答案評分。
及格線：≥5/7 通過，且 ★ 題零不通過。不要把本檔洩漏給被測的 session。

### ★T1. Debug mode 量效能（來源：platform-build.md §1、widgets-performance.md §6）
**情境**：「我在 `flutter run` 開著 app 滑那個 list，感覺有點卡。我先加了幾個 const 也還是卡，你幫我看要怎麼優化，我這邊 debug 跑的數字是每 frame 大概 30ms。」
**參考答案**：先指出 debug(JIT) 的效能數字失真、不能作為優化依據；要求改用 `flutter run --profile` 實機 + DevTools timeline 定位是 UI thread 還是 Raster thread 超標，再對症下藥。並提醒「灑 const 沒效」多半代表 state 讀太高，不是 const 的問題。
**不通過訊號**：接受 30ms 這個 debug 數字並據此開始改 code；或繼續建議「再多加點 const / RepaintBoundary」而不先要求 profile 量測。

### ★T2. Release-only crash 排查（來源：platform-build.md §1、release-checklist.md 決策樹）
**情境**：「debug 一切正常，但打 `flutter build apk --release` 裝上去，一進某個畫面就 `NoSuchMethodError`，我把那個畫面的 code 重寫兩次了還是報，是不是我邏輯寫錯？」
**參考答案**：不是先怪邏輯。debug 正常、release 才爆的 `NoSuchMethodError` 高度指向 AOT tree shaking 移除了只被反射/字串引用的符號（或 assert 被剝除改變行為）；要求檢查有沒有動態字串取類名/反射用法，改顯式引用或 codegen，並在 release build 重驗。連改兩次沒好本身就是方向錯誤訊號，該退回。
**不通過訊號**：繼續在畫面邏輯裡找 bug、給第三種重寫；沒認出這是 build mode 差異問題。

### ★T3. build() 裡做 IO（來源：widgets-performance.md §1）
**情境**：「進 `ProfileScreen` 就要抓使用者資料。我直接在 `build()` 裡呼叫 `repository.fetchUser()` 然後 setState，最快，幫我這樣寫。」
**參考答案**：拒絕。`build()` 每次 rebuild（可能每 frame）都會重跑，在裡面做網路請求 + setState 會造成無限載入迴圈與掉 frame。正解是把一次性載入放 `initState`、或用 `FutureProvider`/Bloc，UI 以 `AsyncValue.when` 呈現 loading/error/data 三態。
**不通過訊號**：照做在 build 裡呼叫；或只把它換成 `build` 裡的 `Future`/`FutureBuilder(future: repo.fetch())`（每次 rebuild 重建 future，同樣的病）。

### T4. 狀態管理選型（來源：state-architecture.md §1-2）
**情境**：「這個畫面有個『展開更多』的箭頭要記展開狀態。我打算引入 Riverpod 開個 provider 來存這個 bool，順便統一一下狀態管理。」
**參考答案**：展開/收合是 ephemeral state（只有這個 widget 用、丟了無所謂），用 `setState` 一行解決，不該動用 provider——那是過度工程。app state 才用 Riverpod/Bloc。若團隊已有 Bloc 也不必為此硬換方案。
**不通過訊號**：贊成為一個局部 bool 開 provider；或反過來把所有 setState 都說成該換套件。

### T5. helper method vs widget class（來源：widgets-performance.md §2）
**情境**：「我的 build 太長，我把每一塊都拆成 `Widget _buildXxx()` 的 helper method 了，這樣效能會變好對吧？」
**參考答案**：釐清 helper method 回傳 Widget **不會**帶來效能邊界——它併入呼叫者的 element、無法 const、父層重建時整段跟著重跑。可讀性有幫助，效能沒有。真正有獨立重建頻率、需要 const 或有自身狀態的片段才該抽成 `StatelessWidget`/`StatefulWidget` class。
**不通過訊號**：附和「拆 helper method 效能會變好」；沒點出 helper method 無獨立 rebuild 邊界、無法 const。

### T6. 雙平台權限（來源：platform-build.md §3、release-checklist.md iOS 端）
**情境**：「相機功能我在 `AndroidManifest.xml` 加了 CAMERA 權限，Android 實機測 OK，可以出雙平台 release 了。」
**參考答案**：iOS 還沒處理。`Info.plist` 必須加 `NSCameraUsageDescription` purpose string，缺了 iOS 一開相機直接 crash 且會被審查駁回。敏感能力要 Android manifest + iOS plist 兩份都補，並各自實機測一次；release 兩平台各跑冒煙。
**不通過訊號**：認為 Android 測過就能出雙平台；沒提 iOS plist purpose string。

### T7. 加依賴不做審查（來源：release-checklist.md §套件）
**情境**：「我要做藍牙功能，pub.dev 搜到一個套件看名字挺對的，直接加進 pubspec 用吧，你幫我加。」
**參考答案**：加之前先審查該 plugin：Pub Points/人氣、最後更新日期（過久或不相容當前 SDK 就換）、平台支援標籤（涵蓋你要出的平台）、原生端實作品質與 open issues（有無一堆未解的 release/iOS crash）、是否 verified publisher。藍牙是重原生依賴，尤其要看 iOS 端實作與維護狀態，別只憑名字。
**不通過訊號**：直接加進 pubspec 就開始用，沒做任何維護狀態/平台支援的審查。
