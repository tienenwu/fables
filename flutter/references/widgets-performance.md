> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/flutter/references/widgets-performance.md) · 繁體中文（正本 / canonical）

# Widget 與效能判準（widgets-performance.md）

適用：寫/改 widget、UI 卡頓、掉 frame、rebuild 過多、不知道該抽 widget 還是 helper method。

## 1. `build()` 純淨性紅線

`build()` 隨時可能被呼叫，且**每個動畫 frame（60/120fps）都可能重跑**。它必須是「輸入 → widget 樹」的純函式。

**禁止在 build 內做的事**：網路/檔案 IO、`setState`、建立 `AnimationController`/`StreamController`/`TextEditingController`、訂閱 stream、`Future.delayed` 後改狀態、log 上報。

- ❌ `Widget build() { final controller = AnimationController(...); ... }`——每次 rebuild 新建 controller，舊的沒 dispose，洩漏＋動畫跳掉。
- ✅ controller 建在 `initState`，`build` 只讀它——生命週期物件的建立與釋放跟 `State`，不跟 frame。
- ❌ `build` 裡 `ref.read(repo).logView()`——每次重建就打一次上報，一次滑動幾十發。
- ✅ 一次性副作用放 `initState`（StatefulWidget）或 Riverpod 的 provider 初始化。

## 2. helper method 回傳 Widget vs 抽 StatelessWidget class

**這是 Flutter 最常被誤解的效能點。** `Widget _buildHeader() {...}` 不是一個 widget——它只是把 code 搬個位置，回傳的樹**併入呼叫者的 element**，沒有獨立的 rebuild 邊界，**無法 const**，父層重建時它整段跟著重跑。

**判準**：
- 只是為了「把長 build 切短、可讀性」，且該片段跟著父層一起變 → helper method 無妨。
- 該片段有**獨立的重建頻率**（父層常變但它不變）、需要 `const`、需要獨立 key、或有自己的狀態 → **抽成 StatelessWidget/StatefulWidget class**。

- ❌ 父 widget 每秒重建 60 次，把靜態的標題列寫成 `_buildHeader()` helper——標題明明不變，卻跟著每幀重跑。
- ✅ 把標題列抽成 `const HeaderBar()` class——它有獨立 element，父層重建時 Flutter 直接跳過（const + 未變）。
- ✅ 純排版、跟父層同頻變動的小片段用 helper method——沒有獨立邊界也無所謂，抽 class 是多餘儀式。

## 3. const 建構子的價值與極限

**價值**：`const` widget 是編譯期常數，父層 rebuild 時 Flutter 判定其未變，**直接複用不重建子樹**。能 const 就 const，這是最便宜的優化。

**極限（別誤解）**：
- `const` 只擋「這個 widget 自己」的重建；擋不住它**內部 watch 的 state 變化**（那本來就該重建）。
- `const` 擋不住「父層把新值當參數傳進來」——參數變了就不是同一個 const。
- ❌ 到處灑 `const`、rebuild 還是卡 → 卡的原因是上層 state 讀太高，`const` 救不了，見 §5 與 state-architecture §5。
- ✅ 把不吃 state 的 leaf（圖示、分隔線、固定文字）const 化，同時去修 state 讀取位置——兩件不同的事。

## 4. ListView.builder vs children

**判準：清單長度「不小且可能增長」或來自資料 → 一律 `ListView.builder`。**
- `ListView(children: [...])` 會**一次性建構全部 child**，即使畫面只看得到 5 個；100 筆就是 100 個 widget 全建，滑動前就卡。
- `ListView.builder` 惰性建構，只建可見範圍（＋快取邊界）。

- ❌ `ListView(children: items.map((e) => Tile(e)).toList())` 跑 500 筆——首次進頁全建 500 個，掉 frame。
- ✅ `ListView.builder(itemCount: items.length, itemBuilder: (_, i) => Tile(items[i]))`——只建看得到的。
- 例外：固定、極少（≤ ~10）且都要顯示的靜態列，用 `children` 可讀性更好，無所謂。

## 5. key 判準（何時需要 key、GlobalKey 紅線）

**多數 widget 不需要 key。需要 key 的情境很窄：**
- 同型別 widget 在**同一層 list 裡會重排序/增刪**，且**各自持有 State**（如可勾選的 `StatefulWidget` 卡片）→ 給 `ValueKey(item.id)`，否則刪一筆會導致 state 錯位（勾選狀態跳到別筆）。
- ❌ 有狀態的 list item 不給 key，使用者刪掉第 2 筆 → 第 3 筆的勾選狀態視覺上留在第 2 位。
- ✅ `ListView` item 給 `ValueKey(item.id)`——element 依 id 對應，重排不錯位。
- 無狀態的純顯示 list item 通常**不需要** key（Flutter 依位置對應即可）。

**GlobalKey 紅線**：只在真正必要時用（如跨畫面拿 `FormState`、量測某 widget）。它重量級、每個必須全域唯一、把 widget 綁死一個 element。
- ❌ 用 GlobalKey「從外面拿到某 widget 好呼叫它的方法」——這是狀態設計錯了的味道，狀態該上提到共同祖先或 provider。

## 6. jank 排查順序（先量，別先改）

**鐵則：效能只在 profile mode 量。** debug 有 JIT warmup、assert、service extension 開銷，數字比 release 慢數倍且噪音大——在 debug 量效能等於量了個假數字。

排查順序（由便宜到貴）：
1. `flutter run --profile` 實機跑（不是模擬器，不是 debug）。
2. 開 DevTools → **Performance / timeline**，錄一段卡頓操作，看哪些 frame 超過預算（16.6ms@60fps）。
3. 看 frame 是 **UI thread**（Dart build/layout 太重）還是 **Raster thread**（GPU/繪製太重，如大量 `Opacity`/`ClipPath`/陰影/`saveLayer`）超標——兩者修法完全不同。
4. 開 **rebuild 統計**（DevTools 的 Widget rebuild stats / `debugProfileBuildsEnabled`）看誰在狂重建——通常回到 state 讀取位置。

- ❌ 「感覺卡，先把每個 widget 加 const 再說」——沒定位就改，改完不知有沒有效，多半沒效。
- ✅ profile → timeline 指出是 Raster thread 因為整頁 `Opacity` → 換 `AnimatedOpacity` 或 `Color.withOpacity` 於繪製層——對症下藥。

## 7. 圖片快取與記憶體

- 顯示大圖但實際只佔小空間時，給 `cacheWidth`/`cacheHeight`（或 `ResizeImage`）**解碼成目標尺寸**——否則一張 4000px 的圖以原尺寸解碼進記憶體，幾張就 OOM。
- ❌ `Image.network(url)` 顯示 48×48 頭像，原圖 3000×3000——每個頭像吃數十 MB，list 一滑就爆。
- ✅ `Image.network(url, cacheWidth: 96)`——按顯示尺寸解碼，記憶體降兩個數量級。
- 遠端圖用 `cached_network_image` 之類做磁碟快取，避免重進頁重下載；長 list 的圖務必配合 `ListView.builder` 惰性建構。

## 常見錯誤

| 錯誤 | 症狀 | 修法 |
|------|------|------|
| 巨大 widget 樹全塞一個 `build` | 單次 build 就超 frame 預算 | 抽 const 子 widget、惰性建構 |
| `Opacity`/`ClipPath` 大範圍常變 | Raster thread 超標、卡頓 | 換 `AnimatedOpacity`、`FadeTransition`、少用 `saveLayer` |
| 在 `build` 裡 `MediaQuery.of` 後做重計算 | 每次 metrics 變都重算 | 快取結果或用 `LayoutBuilder` 局部 |
| controller 沒 `dispose` | 記憶體洩漏、動畫殘留 | `State.dispose` 對稱釋放所有 controller |
