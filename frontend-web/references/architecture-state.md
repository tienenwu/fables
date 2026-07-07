> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/frontend-web/references/architecture-state.md) · 繁體中文（正本 / canonical）

# 架構與狀態判準（architecture-state.md）

適用：新增畫面/功能、決定資料從哪取、狀態誰擁有、哪些元件要 "use client"、重構 God Component。

## 1. Server state vs Client state（最重要的分界）

**判別法：這份資料的「真相」在哪裡？**

| 資料是… | 歸類 | 用 | 判別法 |
|---------|------|-----|--------|
| 來自 API/DB，會被別處改、會過期、要重取 | server state | React Query / SWR | 「別的裝置改了它會變」→ server state |
| 純畫面開關（modal 開關、目前 tab、hover） | client state | `useState` | 重整頁面消失也無所謂 |
| 跨多頁的純前端偏好（主題、語言選擇） | client state（全域） | zustand / context | 不來自後端、但多處要讀 |
| 表單「編輯中」的暫存值 | client state | `useState`（送出時才變 server state） | 尚未 commit 到後端 |

- ❌ `useEffect(() => { fetch('/api/user').then(setUser) }, [])` 把遠端資料塞進 `useState`——你得手寫 loading/error/重取/快取/去重，還會在多個元件各存一份不同步的副本。
- ✅ `const { data, isLoading, error } = useQuery(['user'], fetchUser)`——快取、重取、去重、失效由 library 管，全 App 同一把真相。

**判準：只要資料來自後端且不只一處用到，就用 React Query/SWR，不要用 `useEffect + useState` 手刻。** 唯一例外：一次性、單一元件、不需快取的請求可以手刻，但仍要處理 error 態。

## 2. 狀態放哪一層（local → lift → global 的升級判準）

**預設 local，逐級升級，每級都要有理由：**

1. **local（`useState`）**：只有這個元件用 → 留著別動。
2. **lift（提到共同父層）**：出現「兩個兄弟元件要讀/改同一份」→ 提到最近共同祖先，往下傳。
3. **context**：同一份值被一個子樹的多層深處需要，且變動不頻繁（主題、locale、目前使用者）→ context。
4. **global store（zustand/Redux）**：跨路由、跨無關子樹共享，且會頻繁變動 → 才上 store。

- ❌ 一個「目前選中的 tab」放進全域 zustand store——只有一個元件用，卻讓全 App 都能改它，debug 時要全案搜誰動了它。
- ✅ tab 狀態留在該元件 `useState`；只有「登入使用者」「購物車」這種真正跨頁共享的才進 store。

**何時「不要」上 global store**：
- ❌ 為了「省得往下傳 props」就上 store——prop drilling 兩三層是正常的，不是問題。
- ❌ 把 server state（API 資料）搬進 zustand——那是 React Query 的活，搬進 store 等於自己重寫一套爛快取。
- ✅ context 變動頻繁導致整個 consumer 子樹重繪時，改用 store 的 selector 訂閱（只訂閱用到的切片）——這才是 store 勝過 context 的點。

## 3. Server Component vs Client Component（Next.js App Router）

**預設 Server Component。只有需要互動或瀏覽器 API 時才加 `'use client'`。**

| 需求 | 用 | 判別法 |
|------|-----|--------|
| 取資料、讀 DB、用 secret、純顯示 | Server Component（預設） | 沒有 onClick/useState/useEffect → 不必 client |
| onClick/onChange、useState、useEffect | Client Component（`'use client'`） | 需要事件或 hook → client |
| 用 `window`/`localStorage`/瀏覽器 API | Client Component | server 沒有這些 API |
| 用第三方只支援 client 的 UI library | Client Component | library 內部用了 hook/DOM |

**`'use client'` 加在哪一層（關鍵判準）**：加在**需要互動的最小葉節點**，不是往上加在整頁。

- ❌ 頁面最上層加 `'use client'`，只因為裡面有一顆按鈕——整頁連同純顯示內容全變 client bundle，失去 Server Component 的 streaming 與零 JS 好處，資料獲取也被迫搬到 client。
- ✅ 把按鈕抽成 `<LikeButton />` 標 `'use client'`，頁面其餘保持 Server Component；Server Component 可以 import 並 render Client Component，把它當洞塞進去。

**邊界鐵則**：`'use client'` 有傳染性——它以下 import 的全部變 client。所以邊界要畫在「互動島嶼」的根，把非互動內容用 `children` prop 從 Server Component 傳進來，而不是在 client 樹裡直接 import。

- ❌ Client Component 內 `import ServerHeavyThing`——把它也拖進 client bundle。
- ✅ `<ClientWrapper>{<ServerHeavyThing/>}</ClientWrapper>`——`ServerHeavyThing` 在 server 算好當 children 傳入，不進 client bundle。

## 4. 資料獲取位置判準

| 情境 | 在哪取 | 為什麼 |
|------|--------|--------|
| 首屏需要、要 SEO、要 secret | Server Component 直接 `await fetch()` | 不進 client bundle、可讀 secret、SEO 友善 |
| 使用者互動後才需要（搜尋、分頁、無限捲動） | Client Component + React Query/SWR | 需要客戶端快取與重取 |
| 表單提交、mutation | Server Action 或 route handler + React Query 的 mutation | 寫入要走後端，樂觀更新交給 Query |

- ❌ 把需要 API key 的請求放 Client Component——key 得加 `NEXT_PUBLIC_` 才讀得到，於是 key 進 bundle 洩密（見 release-checklist.md）。
- ✅ 有 secret 的請求一律在 Server Component / route handler / Server Action，key 留在 server 端。

## 常見錯誤

| 錯誤 | 後果 | 修法 |
|------|------|------|
| server state 存進 useState，多元件各一份 | 一處改了別處不變，資料不同步 | 單一 React Query 快取當真相 |
| 整頁 `'use client'` | 失去 streaming、bundle 變大、SEO 差 | 邊界下移到互動葉節點 |
| 什麼都往 global store 塞 | 狀態來源不明、難 debug、重繪範圍大 | 預設 local，逐級升級 |
| context value 每次 render 新建物件 | 所有 consumer 每次都重繪 | value 用 `useMemo` 包，或改 store selector |
| 在 Client Component 取需要 secret 的資料 | key 被迫加前綴洩密 | 移到 server 端取 |
