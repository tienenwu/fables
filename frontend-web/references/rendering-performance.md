> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/frontend-web/references/rendering-performance.md) · 繁體中文（正本 / canonical）

# 渲染與效能判準（rendering-performance.md）

適用：畫面卡頓、re-render 過多、互動遲鈍、bundle 過大、CLS/首屏慢。

## 1. re-render 是症狀，先量測再動手

**鐵則：修效能前，先用 React DevTools Profiler 錄一次互動，看清楚「哪個元件、為什麼、重繪幾次」——沒量測就改是瞎猜。**

排查順序（由便宜到貴）：
1. 打開 Profiler「Highlight updates when components render」，做一次互動，看哪裡在閃。
2. 對閃的元件按「Why did this render?」——是 props 變、state 變、還是 parent 重繪帶下來的。
3. 定位到「不該重繪卻在重繪」的元件，才決定修法（多半是上游傳了新物件/函式，或 state 放太高）。

- ❌ 一覺得卡就全檔案撒 `useMemo`/`useCallback`/`React.memo`——每個都有成本（記憶比較、依賴陣列維護），沒對到真正的源頭只是加噪音，還可能因依賴陣列寫錯埋 bug。
- ✅ Profiler 指出「這個 list 每次父層打字都全部重繪」→ 針對性把 list 項目 memo 化或把 state 下移。

## 2. memo / useMemo / useCallback 使用判準

**預設全部不用。滿足以下才加：**

| 工具 | 何時才加 | 判別法 |
|------|---------|--------|
| `React.memo` | 子元件重繪成本高，且 props 大多數時候沒變 | Profiler 顯示它常無謂重繪 |
| `useMemo` | 計算本身昂貴（大陣列 filter/sort、複雜運算），或結果要當穩定 props/依賴 | 「這個計算每次 render 跑很痛」或「它是別的 memo 的依賴」 |
| `useCallback` | 這個函式要傳給 `React.memo` 的子元件，或當 `useEffect` 依賴 | 「不穩定會害下游白重繪或 effect 亂觸發」 |

- ❌ `const sum = useMemo(() => a + b, [a, b])`——加減法比記憶化的比較還便宜，純虧。
- ✅ `const sorted = useMemo(() => bigList.sort(cmp), [bigList])`——上千筆排序，避免每次 render 重排。
- **關鍵**：`useCallback`/`useMemo` 只有在「下游有 `React.memo` 接住」時才有意義。傳給沒 memo 的子元件時，子元件反正會跟著父層重繪，包了也沒用——別成對迷信地加。

## 3. list key 判準

**鐵則：key 要用資料的穩定唯一 id，不是陣列 index。**

- ❌ `items.map((it, i) => <Row key={i} />)` 且 list 會增刪/排序/篩選——刪掉第一筆後，原本 index=1 的資料變成 index=0，React 以為 key=0 這個元件還在只是內容變了，於是把舊元件的內部狀態（輸入框值、勾選、focus）留給了新資料。失敗情境：勾選第二列後刪第一列，勾選跳到第一列。
- ✅ `items.map(it => <Row key={it.id} />)`——id 跟著資料走，增刪重排時 React 正確配對。
- **唯一可用 index 的情況**：list 完全靜態（永不增刪、不排序、不篩選）且項目無自身狀態——但既然這樣，通常也沒差，養成用 id 的習慣。

## 4. code splitting 與 dynamic import 時機

**判準：不是所有東西都要拆。滿足才拆：**
- 首屏不需要的重元件（modal 內容、圖表 library、富文字編輯器）→ `dynamic(() => import(...))` 延後載入。
- 只有部分使用者會走到的路由/分頁 → 路由層自然 split（Next.js App Router 按路由自動拆）。
- 某個第三方 library 很大（moment、大型圖表庫）且只在特定互動用到 → 動態載入。

- ❌ 把每個小元件都 `dynamic` import——每次拆都多一次網路往返與 loading 態，小元件拆了反而更慢更閃。
- ✅ 只拆「大且非首屏必要」的：`const Chart = dynamic(() => import('./Chart'), { ssr: false })`——圖表庫不進首屏 bundle。
- **量測門檻**：用 `@next/bundle-analyzer` 看哪個 chunk 肥；先拆最大的那幾個，不是憑感覺。

## 5. 圖片與字型載入（CLS 與首屏）

**圖片：**
- ❌ 用 `<img>` 不給寬高——圖片載入前佔 0 高，載入後撐開，內容往下跳（CLS，Layout Shift），使用者正要點的按鈕突然移位。
- ✅ 用 `next/image` 並給 `width`/`height`（或 `fill` + 容器尺寸）——瀏覽器預留空間，不跳版；還自動 lazy load、產 responsive 尺寸、轉 WebP。
- **判準**：Next.js 專案的圖片預設用 `next/image`；用原生 `<img>` 要能說出理由（如純裝飾小 icon）並自己保證有固定尺寸。

**字型：**
- ❌ 用 `<link>` 引外部字型（Google Fonts CDN）——字型載入前後字寬不同，文字重排（CLS）；還多一個第三方請求阻塞。
- ✅ 用 `next/font`（`next/font/google` 或 `local`）——build 時自包字型、自動 `font-display: swap` 與尺寸調整，消除字型造成的 layout shift。

## 常見錯誤

| 錯誤 | 症狀 | 修法 |
|------|------|------|
| 沒量測就撒 memo | 噪音 + 依賴陣列 bug，卡頓沒解 | Profiler 定位再針對性優化 |
| index 當可變 list 的 key | 增刪後狀態/輸入錯位 | 用穩定 id |
| 每個元件都 dynamic import | loading 閃、往返多、更慢 | 只拆大且非首屏的 |
| `<img>` 無尺寸 | CLS 跳版 | `next/image` + 尺寸 |
| context value 每次新建物件 | 全 consumer 重繪 | value 用 useMemo，或改 store selector |
| 在 render 裡新建大物件/陣列傳給子元件 | 子元件（即使 memo）每次都重繪 | 把常量提到元件外，或 useMemo |
