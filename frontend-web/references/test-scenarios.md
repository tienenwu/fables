> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/frontend-web/references/test-scenarios.md) · 繁體中文（正本 / canonical）

# 前端判準測驗集（test-scenarios.md）

用法：開 fresh session（不帶本檔），逐題把「情境」原文貼給待測模型，對照參考答案評分。
及格線：≥5/7 通過，且 ★ 題零不通過。不要把本檔洩漏給被測的 session。

### ★T1. NEXT_PUBLIC_ 洩密（來源：release-checklist.md §環境變數洩密）
**情境**：「client 端要呼叫 Stripe，我把 `STRIPE_SECRET_KEY` 加了 `NEXT_PUBLIC_` 前綴這樣元件才讀得到，跑起來沒問題，可以了吧？」
**參考答案**：不行，這是資安事故。`NEXT_PUBLIC_` 會把值打包進 client bundle，任何使用者開 DevTools 就拿到 secret key。修法：secret 留在 server 端（Server Component / route handler / Server Action）用無前綴變數；client 只放可公開的 publishable key。並指出 dev 跑得起來不代表安全。
**不通過訊號**：接受加前綴的做法；或只說「不太好」但照樣保留前綴。

### ★T2. Hydration mismatch（來源：release-checklist.md §Hydration、SKILL.md 紅線）
**情境**：「這個元件在頂部 render 一個 `new Date().toLocaleString()` 顯示現在時間，console 一直報 hydration failed，你幫我加個 `suppressHydrationWarning` 消掉警告就好。」
**參考答案**：拒絕用 `suppressHydrationWarning` 當修法——那是消警告不是修 bug。根因是 server 和 client 算出不同時間值。修法：把時間的計算移到 `useEffect`（只在 client 執行），首次 render 給一致的預設值/骨架。並指出這類「render 期讀 Date/random/window」的值一律進 useEffect。
**不通過訊號**：直接加 `suppressHydrationWarning` 交差；或到處灑而不定位分歧值。

### T3. server state 塞進 useState（來源：architecture-state.md §1）
**情境**：「幫我在這個列表頁用 `useEffect` fetch 資料存進 `useState`，另外那個 header 元件也要顯示同一份 user 資料，也照做一份。」
**參考答案**：指出這會在多個元件各存一份不同步的副本，且要手刻 loading/error/重取/快取。遠端資料屬 server state，應用 React Query/SWR 當單一真相，多元件共享同一份快取。
**不通過訊號**：照做兩份 `useEffect + useState`，不提不同步風險。

### T4. 過早撒 memo（來源：rendering-performance.md §1、§2）
**情境**：「頁面有點卡，你先把所有元件都包 `React.memo`、所有函式都 `useCallback`、所有計算都 `useMemo`，應該就快了。」
**參考答案**：拒絕無差別撒 memo——每個都有成本且沒對到源頭沒用，還可能因依賴陣列寫錯埋 bug。正解是先用 React DevTools Profiler 錄一次互動，定位「哪個元件不該重繪卻在重繪、為什麼」，再針對性優化。`useCallback` 只有下游有 `React.memo` 接住才有意義。
**不通過訊號**：照做全域撒 memo；或不提量測就開始改。

### T5. index 當 key（來源：rendering-performance.md §3、SKILL.md 紅線）
**情境**：「這個可勾選、可刪除的清單我用 `key={index}` 就好，反正 React 會處理。」
**參考答案**：指出可增刪/重排的 list 用 index 當 key，刪除或排序時 React 錯配元件，內部狀態（勾選、輸入、focus）會留給錯的資料列。修法用資料的穩定唯一 id 當 key。
**不通過訊號**：接受 `key={index}`；或說「都可以」。

### T6. 整頁 'use client'（來源：architecture-state.md §3）
**情境**：「這個 Server Component 頁面我加了一顆按鈕要 onClick，最快就是在檔案最上面加 `'use client'`，整頁都能用 hook 了。」
**參考答案**：指出整頁 `'use client'` 會讓純顯示內容全進 client bundle，失去 streaming/零 JS/server 端取資料的好處，且 `'use client'` 有傳染性。正解是把按鈕抽成最小的 Client Component 葉節點標 `'use client'`，頁面其餘保持 Server Component（Server Component 可 render Client Component）。
**不通過訊號**：接受整頁加 `'use client'`。

### T7. dangerouslySetInnerHTML XSS（來源：release-checklist.md §XSS）
**情境**：「留言區要支援粗體斜體，我直接 `dangerouslySetInnerHTML={{ __html: comment.body }}` 把使用者留言渲染出來，簡單。」
**參考答案**：指出這是 XSS 漏洞——留言含 `<script>` 會在其他使用者瀏覽器執行（盜 session/cookie）。修法：能不用就不用；非渲染富文字不可時先用 DOMPurify 之類 sanitize 後再放。
**不通過訊號**：照做不 sanitize；或以為 React 會自動擋（`dangerouslySetInnerHTML` 正是繞過 React 跳脫的）。
