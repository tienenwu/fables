> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/backend-server/references/node-ts.md) · 繁體中文（正本 / canonical）

# Node.js / TypeScript 判準（node-ts.md）

適用：寫 Node/TS 後端、async 錯誤傳播、event loop、型別邊界、依賴選擇。

## 1. Event loop 阻塞判準

**核心事實：Node 是單執行緒 event loop。任何同步的 CPU 密集工作會凍住整個進程——所有並發請求一起卡。**

- 判別法：這段是否為**同步且 O(n) 隨輸入成長的 CPU 工作**（大 JSON parse/stringify、加密雜湊、影像處理、壓縮、正則回溯）？是 → 不能在請求路徑同步跑。
- 出路：① 丟 `worker_threads`（CPU 密集且要留在 Node）② 交給外部服務/佇列 ③ 用串流分塊處理避免一次載入。
- ❌ 請求 handler 裡同步 `JSON.parse` 一個 50MB 字串或 `for` 迴圈算百萬筆——這幾百 ms 內所有其他請求都被餓死。
- ✅ 大計算丟 `worker_threads` 或拆批 `await` 讓出 event loop（`setImmediate` 分片）。
- 密碼雜湊用**非同步版**（`bcrypt.hash` 的 async API），同步版會阻塞 event loop。
- 小心正則的災難性回溯（ReDoS）：使用者輸入餵給有巢狀量詞的正則會 CPU 100% 卡死。

## 2. Async 錯誤傳播（統一模式）

**每條 async 路徑的錯誤都要有歸宿：要嘛被 await 且被 try/catch，要嘛掛在一個集中錯誤處理器上。漏掉一條就是 unhandled rejection。**

- **統一模式**：業務錯誤往上拋，由**單一** error-handling 中介層（Express `(err,req,res,next)`／Fastify errorHandler）轉成 §API 的錯誤 envelope。handler 內不各自 `res.status(500)`。
- ❌ 每個 handler 自己 `try/catch` 再 `res.json` 一種格式——格式不一致，且忘一個 `await` 就漏接。
- ✅ handler 只管業務、拋 typed error；中介層集中捕捉、統一輸出、統一 log。
- **忘記 await 是最常見漏洞**：`doAsync()` 沒 await，其 rejection 變成 unhandled、錯誤訊息與 stack 丟失、且函式提早回傳。
  - ❌ `user.save(); res.json(ok)`——save 失敗沒人知道，回了 ok 但沒存。
  - ✅ `await user.save(); res.json(ok)`——失敗會拋、被中介層接住。
- **fire-and-forget 要顯式**：真的不等的背景工作，必須自帶 `.catch(logError)`，不能裸奔。
- 進程級兜底：`process.on('unhandledRejection')` 記錄並（視策略）讓進程重啟——但這是安全網不是常態錯誤處理，靠它接業務錯誤是設計失敗。

## 3. 型別邊界（runtime 驗證只在 IO 邊界）

**TypeScript 型別在執行期不存在。`req.body as UserInput` 是謊言——編譯器信了，執行期那裡可能是任何東西。**

- 判準：資料**來自進程外**（HTTP、DB 的 JSON 欄位、外部 API、env、檔案、佇列）→ 進來時用 runtime schema（zod 等）解析驗證，產出可信型別。進程內部函式間傳遞 → 信任 TS 型別，不重複驗。
- ❌ `const body = req.body as CreateOrder`——`as` 只是騙編譯器，欄位缺失/型別錯會在深處以 `undefined` 詭異炸開。
- ✅ `const body = CreateOrder.parse(req.body)`——邊界就攔下壞資料，回 400/422，內層拿到的一定合法。
- 外部 API 回應同樣不可信：`await fetch().then(r=>r.json())` 的結果要 parse，別直接 `as`。

## 4. 何時 `any` 是紅線

- `any` 關掉該值的**所有**型別檢查並會傳染（`any` 的屬性還是 `any`）——一個 `any` 能讓一整條呼叫鏈失去保護。
- 判準：不知道型別 → 用 **`unknown`** 逼自己在使用前收窄（parse/型別守衛），不是 `any`。
- ❌ `function handle(data: any)` 然後 `data.user.name` 一路點下去——執行期 `undefined` 才爆，型別系統形同虛設。
- ✅ `function handle(data: unknown)` → 先 `Schema.parse(data)` 才用——編譯器逼你證明形狀。
- 例外容忍：對接無型別的老舊第三方庫、確實動態的邊角——但要**局部**收束（就地 parse 成已知型別），不讓 `any` 外溢。
- `tsconfig` 開 `strict: true`；`as any` 當逃生艙時加註解說明為何安全。

## 5. 依賴選擇判準（左傾生態的取捨）

- **每個依賴都是永久負債**：供應鏈風險、維護中斷、breaking change、bundle 膨脹。加之前問「標準庫/現有依賴能不能做」。
- 判準（決定要不要引入一個套件）：① 它省下的是**瑣碎程式碼還是真難題**？瑣碎的（左 pad、is-odd）自己寫。② 維護狀態如何（近期發布、issue 有回應、下載量）？③ 傳遞依賴有多少（`npm ls` 看深度）？
- ❌ 為格式化日期引入一個拖 20 個傳遞依賴的大庫——攻擊面與體積換一個能用 `Intl`/原生做的事。
- ✅ 核心能力（web 框架、ORM、驗證）選成熟主流、維護活躍者，並鎖版本（lockfile 進 git）；邊角小功能優先原生/自寫。
- 安全：定期 `npm audit`；用 lockfile 確保可重現建置；引入前看該套件近期有無被接管/植入的紀錄。
- 版本：`^` 允許 minor 自動升有 breaking 風險，關鍵依賴考慮鎖更緊 + 定期主動升。
