> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/frontend-web/references/release-checklist.md) · 繁體中文（正本 / canonical）

# Release 必查清單（release-checklist.md）

適用：出 production、部署、排查「dev 正常上線爆」。
核心事實：**hydration、`NEXT_PUBLIC_` 注入、bundle 大小、minify、metadata、圖片最佳化全部只在 `next build` 才如實——dev server 對這些近乎零證據力。**

## 環境變數洩密（最高危，先查）

**鐵則：`NEXT_PUBLIC_` 前綴 = 打包進 client bundle = 任何使用者可讀。secret 絕不可加這個前綴。**

- [ ] 全案搜 `NEXT_PUBLIC_`，逐個確認它「本來就該公開」（公開 API base URL、可公開的 analytics id）。凡是以下一律**不可**加前綴：
  - API secret key、DB 連線字串、私鑰、OAuth client secret、任何後端授權憑證。
- ❌ `NEXT_PUBLIC_STRIPE_SECRET_KEY`——secret key 進 bundle，任何人開 DevTools 就拿到，可盜刷。
- ✅ secret 用**無前綴**的環境變數，只在 Server Component / route handler / Server Action 讀取；client 需要的只放可公開的 `NEXT_PUBLIC_PUBLISHABLE_KEY`。
- [ ] 確認 secret 沒被寫死在任何 Client Component 或 `'use client'` 檔案裡（那也會進 bundle，等同前綴洩密）。
- [ ] `.env.local` 在 `.gitignore` 內，沒有 secret 被 commit 進 git 歷史。

## Hydration mismatch 排查決策樹

hydration mismatch = server 產生的 HTML 與 client 首次 render 的結果不一致，React 丟棄 server HTML 整棵重繪（畫面閃、狀態失、效能崩）。

```
console 報 "Hydration failed" / "did not match"
├─ 值來自時間/隨機（Date.now()、new Date()、Math.random()、uuid）
│    → server 和 client 算出不同值。移到 useEffect（client 才算），或用穩定 seed
├─ 值來自瀏覽器 API（window、localStorage、navigator、matchMedia）
│    → server 沒有這些。用 useEffect 讀，首次 render 給一致的預設值
├─ 條件渲染依賴「是否在瀏覽器」（typeof window !== 'undefined'）
│    → server 走 false、client 走 true，兩邊 DOM 不同。改用 useEffect + mounted 旗標
├─ HTML 巢狀不合法（<p> 裡放 <div>、<a> 裡放 <a>）
│    → 瀏覽器自動修正 DOM 導致對不上。修正標籤結構
└─ 第三方腳本/瀏覽器擴充改了 DOM（廣告攔截、翻譯外掛）
     → 通常無害；確定是擴充造成的、且該節點內容確實無所謂 → suppressHydrationWarning（謹慎，只加在該節點）
```

- ❌ 一報 hydration error 就到處灑 `suppressHydrationWarning`——那是消警告不是修 bug，真正的分歧還在，只是不告訴你了。
- ✅ 先讀 console 指名的元件，比對 server HTML 與 client 輸出，找出那個分歧值，把它移到 `useEffect`（只在 client 執行）。

**判準：render 期間任何「server 拿不到或會不同」的值（時間、隨機、瀏覽器 API）都會造成 mismatch——這類值一律進 `useEffect`。**

## SEO / metadata 必查

- [ ] 每個路由有 `metadata`（title、description）——App Router 用 `export const metadata` 或 `generateMetadata`。缺了搜尋結果標題是 URL、社群分享無預覽。
- [ ] 動態頁面（商品、文章）用 `generateMetadata` 依資料產 title/description/OG image——不是全站共用一個。
- [ ] 需要被搜尋引擎索引的內容在 **Server Component** 產出（爬蟲拿得到 HTML）；靠 client `useEffect` 才填的內容，爬蟲看到的是空殼。
- [ ] `robots.txt` / sitemap 正確；不該索引的頁（後台、預覽）有 `noindex`。

## Production build 實測（dev 證據力為零的項目）

**這條沒做，上面的 hydration/bundle/env 節等於沒驗。**

- [ ] 跑 `next build && next start`（不是 `next dev`），實際點主要流程各一輪。dev 與 prod 的差異：dev 不 minify、每檔案分開載、React 開發模式多 render 一次（掩蓋某些 bug）、不做 tree-shaking。
- [ ] `next build` 的 output 沒有 error/warning 被忽略（尤其 `Module not found`、型別錯誤、`useSearchParams` 未包 Suspense 之類）。
- [ ] 上線環境變數（正式 API URL、正式金鑰）在部署平台設好——dev 用的是 `.env.local`，部署平台要另外設，忘了會連錯環境或 500。
- [ ] **依賴後端的新功能：確認後端 API 已部署到正式環境**——staging 通 ≠ 正式存在，是白畫面/500 的典型成因。這是只有人知道的資訊，不確定就問。

## XSS 紅線

- [ ] `dangerouslySetInnerHTML` 的內容若含任何使用者可控資料，先經 sanitize（DOMPurify 等）。
  - ❌ `dangerouslySetInnerHTML={{ __html: comment.body }}`——留言含 `<script>` 就在別人瀏覽器執行，盜 cookie/session。
  - ✅ 能不用就不用（React 預設會跳脫）；非用不可（渲染富文字）→ 先 `DOMPurify.sanitize()`。
- [ ] `href`/`src` 不接未驗證的使用者輸入——`href={userInput}` 可被塞 `javascript:...` 執行任意碼。驗證協議只允許 `http(s):`/`mailto:`。

## Error boundary 與其他

- [ ] 路由層有 `error.tsx`（App Router）接住 render 例外——否則單一元件炸掉整頁白屏，使用者只看到空白。
- [ ] `loading.tsx` / Suspense 邊界讓資料載入時有骨架，不是整頁空到好。
- [ ] `not-found.tsx` 處理 404。

## Bundle 分析門檻

- [ ] `next build` 後看每個路由的 First Load JS。**經驗門檻：單一路由 First Load JS 超過 ~200KB（gzip 前）就該查**——多半是誤把大 library import 進 Client Component，或整頁 `'use client'`。
- [ ] 用 `@next/bundle-analyzer` 找肥的 chunk：常見元凶是整包 import（`import _ from 'lodash'` 而非 `import debounce from 'lodash/debounce'`）、moment（換 date-fns/dayjs）、把 server-only 的東西拖進 client。

## 常見錯誤

| 錯誤 | 後果 | 修法 |
|------|------|------|
| 「dev 測過了」就部署 | hydration/env/bundle 問題全漏網 | `next build && next start` 實測是硬條件 |
| secret 加 `NEXT_PUBLIC_` | 金鑰進 bundle 洩密 | 無前綴、只在 server 讀 |
| render 期讀 Date/window | hydration mismatch 閃屏 | 移到 useEffect |
| client 端才填的 SEO 內容 | 爬蟲看到空殼 | Server Component 產出 metadata/內容 |
| dangerouslySetInnerHTML 接使用者輸入 | XSS | sanitize 或不用 |
| 沒有 error.tsx | 一個元件炸掉整頁白屏 | 路由層加 error boundary |
