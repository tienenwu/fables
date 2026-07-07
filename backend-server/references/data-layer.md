> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/backend-server/references/data-layer.md) · 繁體中文（正本 / canonical）

# 資料層判準（data-layer.md）

適用：寫 query、加 index、劃交易邊界、寫 migration、排查 N+1 與競態。

## 1. 交易邊界怎麼劃

**一個交易＝一個一致性單位，且必須落在單一請求／單一函式呼叫鏈內，出邊界即 commit 或 rollback。**

- 判別法：這組寫入「要嘛全成、要嘛全敗」→ 同一交易；彼此獨立、部分成功可接受 → 分開交易。
- 交易要**短**：只包住 DB 讀寫，不要在交易裡呼叫外部 API、寄信、等使用者輸入——這些會把鎖與連線占用時間拉到不可控。
- ❌ 開交易 → 呼叫金流 API（等 3 秒）→ commit。金流慢時連線被鎖 3 秒，高峰連線池耗盡，整服務 hang。
- ✅ 交易只寫本地訂單狀態並提交；金流呼叫在交易外，用 outbox/狀態機推進。
- **跨請求交易是紅線**：不要「請求 A 開交易、請求 B 提交」。要跨步驟一致性用 saga／狀態欄位／outbox，不是一直開著的交易。

## 2. N+1 的偵測與修法決策

**偵測**：一次列表請求打出「1 次查列表 + N 次查每筆的關聯」。開發時開 ORM 的 SQL log，看到同一條 query 帶不同 id 連打 N 次就是它。生產用 APM 的 span 數暴增當訊號。

**修法決策（不是一律 JOIN）**：

| 情境 | 修法 | 判準 |
|------|------|------|
| 關聯是一對一或一對少 | eager load / JOIN（ORM 的 `include`/`Preload`/`JOIN FETCH`） | 一次帶回，關聯資料不大 |
| 一對多且多的一端很大 | 分兩次查 + 記憶體 map 拼（batch，`WHERE parent_id IN (...)`） | JOIN 會笛卡兒爆量、傳輸重複父欄位 |
| 關聯很少被用到 | 容忍，維持 lazy | 列表根本不顯示該關聯就別預載 |

- ❌ 迴圈裡 `for (o of orders) o.user = await getUser(o.userId)`——100 筆訂單打 100 次 DB。
- ✅ `getUsers(orders.map(o=>o.userId))` 一次 `IN` 查回，記憶體拼裝——1 次 DB。
- ❌ 為修 N+1 無腦 JOIN 五張表——單筆結果被複製成幾十列，傳輸與去重成本比 N+1 還高。
- ✅ 一對多用 batch（DataLoader / 兩段查詢），一對一才 JOIN——按基數選，不是一律 JOIN。

## 3. Migration 安全（本機驗不出，生產才爆）

**核心事實：部署過程中舊版程式與新 schema 會同時存在一段時間**（滾動更新／舊實例還沒收）。migration 必須讓「舊程式碼配新 schema」也不炸。

- **加後刪兩步走**：
  - 加欄位：先加**可空或帶預設**的新欄位（舊程式不寫它，沒事）→ 部署會寫它的新程式 → 回填 → 之後才加 NOT NULL 約束。
  - 刪欄位：先部署「不再讀寫該欄位」的程式 → 確認上線穩定 → 下一次 migration 才 `DROP COLUMN`。
- **rename 禁令**：`RENAME COLUMN` 會讓舊程式當場找不到欄位。要改名＝加新欄位 + 雙寫 + 回填 + 切讀 + 刪舊，五步，不是一條 rename。
- ❌ 一個 migration 同時 `DROP COLUMN old` 且部署讀 `new` 的程式——部署窗口內舊實例讀 `old` 失敗，500 風暴。
- ✅ 先上「同時寫 old 與 new」的程式，回填完、確認新程式全上線，下個 release 才 drop old。

**大表加 index 的鎖風險**：

- Postgres：一律 `CREATE INDEX CONCURRENTLY`（不鎖寫），且它**不能在交易區塊內**跑——很多 migration 工具預設包交易，要關掉。
- MyS/InnoDB：現代版本多為 online DDL，但仍要確認該操作是 in-place 不鎖表；大表先在副本量測時間。
- ❌ 生產大表直接 `CREATE INDEX`（非 concurrently）——整表寫入鎖住數分鐘，服務等於掛掉。
- ✅ `CREATE INDEX CONCURRENTLY`，migration 工具的交易包裝關閉，並在低峰執行。

## 4. 何時加 index（判別法，不是「常查就加」）

**判準：這個欄位是否出現在高頻 query 的 `WHERE` / `JOIN` / `ORDER BY`，且選擇性高（distinct 值多）？** 三者皆是才加。

- 選擇性低的欄位（如 `is_deleted` 只有兩值）單獨加 index 幾乎無用——優化器仍全掃。
- 複合 index 有順序：`(a, b)` 能服務 `WHERE a` 與 `WHERE a AND b`，但服務不了單獨 `WHERE b`。按 query 的實際條件順序設計。
- index 不是免費：每個 index 讓寫入變慢、佔空間。寫多讀少的表克制加。
- ❌ 「這欄好像會查」就加一堆 index——寫入變慢，優化器還可能選錯。
- ✅ 先用 `EXPLAIN (ANALYZE)` 看實際慢 query 的執行計畫，針對 seq scan 的高選擇性條件加——有證據才加。

## 5. 競態條件典型與決策

**check-then-act 是萬惡之源**：先查「有沒有」再決定「建/改」，查與寫之間有時間窗，兩個請求同時穿過就雙寫。

| 收斂手段 | 何時用 |
|----------|--------|
| DB 唯一約束（unique constraint） | 「不能重複」類（同 email 註冊）——讓 DB 擋，捕 409 回應，最可靠 |
| 樂觀鎖（version 欄位，`UPDATE ... WHERE version=:v`） | 衝突少、更新前有讀取（編輯表單）——更新影響列數為 0 即衝突，回 409 |
| 悲觀鎖（`SELECT ... FOR UPDATE`） | 衝突頻繁、臨界區短（扣庫存、轉帳）——鎖住該列到交易結束 |

- **樂觀 vs 悲觀決策**：衝突機率低 → 樂觀（不付鎖成本，衝突了重試）；衝突機率高或必須序列化（餘額扣款）→ 悲觀 `FOR UPDATE`。
- ❌ 扣庫存：`if (stock > 0) stock--`（先讀再寫）——兩個請求同時讀到 1，都扣，變 -1 超賣。
- ✅ `UPDATE items SET stock=stock-1 WHERE id=:id AND stock>0`（原子條件更新），影響列數 0 即售罄——單條 SQL 無時間窗。
- ✅ 或 `SELECT stock FROM items WHERE id=:id FOR UPDATE` 鎖住再判斷——序列化，適合複雜邏輯。
- 唯一鍵防重複註冊：不要 app 層「先查再插」，直接插並讓 unique constraint 擋、捕捉違反轉 409——app 層檢查永遠有競態窗。
