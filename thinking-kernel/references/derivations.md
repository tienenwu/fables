> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/thinking-kernel/references/derivations.md) · 繁體中文（正本 / canonical）

# 推導對照與陌生領域實戰（derivations.md）

本檔證明兩件事：①五份 domain 手冊的判準確實由七個動作生成（對照表）
②同一組動作丟進一個**沒有手冊的領域**也能當場長出判準（實戰示範）。

## 1. 跨領域推導對照表（同一動作在五個領域長出的臉）

| 動作 | Android | iOS | Flutter | Frontend | Backend |
|------|---------|-----|---------|----------|---------|
| 1 證據力分級 | debug↛R8/旗標 | 模擬器↛簽章/entitlement、assert release 失效 | JIT↛AOT/tree shaking、debug 量效能失真 | dev server↛hydration/bundle/env 注入 | 本機單實例↛滾動部署/graceful shutdown |
| 2 失敗情境構造 | catch 只 log → spinner 永轉 | 逾時零 resume → UI 永久掛起 | build() 做 IO → 載入風暴 | index key → 勾選錯位 | IDOR：改 id 看到別人發票 |
| 3 可裁決性 | 第 3 次重複才抽 Composable | MV vs MVVM 的引入條件 | setState vs provider 決策樹 | local→lift→global 升級判準 | 400/401/403/409/422 裁決表 |
| 4 非法狀態不可表達 | sealed UiState | @MainActor 型別層標註 | AsyncValue 三態 | server state 交給 Query 快取 | DB unique constraint 取代先查再插 |
| 5 生命週期/所有權 | scope 決策表（viewModelScope/App 級/WorkManager） | .task vs 手寫 Task；@State 擁有權表 | ephemeral vs app state 判別法 | 狀態放最低層；真相在 Query 快取 | ctx 不進 struct；連線池收尾 |
| 6 打地鼠回退 | keep 逐類補→整包 keep；ANR 三改→量測 | 同 | release crash 重寫兩次→查 build mode | suppressHydrationWarning 越灑越多→找分歧值 | 競態多加 check→交給 DB 約束 |
| 7 成本不對稱 | release 前實機冒煙（A=上架事故） | purpose string 寫清楚（A=審核拒） | 加套件前審查（A=原生端爛尾） | secret 進 bundle＝不可逆外洩 | migration 五步走三個 release |

讀法：直欄看「一個領域的判準從哪來」；橫列看「一個動作的生成力」。
新判準寫進手冊前，先確認它能放進這張表的某一格——放不進任何動作的判準，多半是沒想清楚的偏好。

## 2. 實戰示範：把內核套進「資料管線 / ETL」（沒有手冊的領域）

以下判準不是背出來的，是七個動作當場推導的。跟著看一次，你就會對任何新領域做同樣的事。

**動作 1（列環境差異軸）**：抽樣 vs 全量、本月資料 vs 歷史全量、單 worker vs 平行、重跑 vs 首跑。
→ 生成判準：
- 抽樣跑通 ↛ 全量安全——資料分佈（null、極端值、編碼）與規模（記憶體、逾時）是兩條獨立差異軸；
  上線前必須全量或等比壓測跑一次。
- 增量邏輯測過 ↛ backfill 安全——歷史資料含已廢棄的 schema 版本，backfill 前先對最舊分區試跑。

**動作 2（構造失敗情境）**：「pipeline 要冪等」這句格言的失敗鏈是什麼？
→ 任務跑到一半 crash，排程器重試，前半段的寫入執行第二次 → 重複列 → 下游報表數字翻倍。
→ 生成判準：每個寫入 stage 必須答得出「重跑一次會怎樣」；答案不是「覆蓋同一分區」（冪等）
  就是「有去重鍵」，答不出的 stage 是事故點。

**動作 3（可裁決性）**：「要顧資料品質」判不出任何情境 → 重寫：
→ 每個 stage 出口宣告機器可查的斷言（row count 落在預期區間、關鍵欄位 null 率 < 門檻、
  金額欄位總和對帳），斷言失敗即 pipeline fail——不是寫進 wiki 的「品質原則」。

**動作 4（搬上強制力階梯）**：「B 任務要等 A 跑完」靠排程時間錯開（口頭紀律層）
→ 搬到工具層：用 DAG 依賴宣告，讓「B 先於 A」無法表達。
「欄位格式見文件」→ 搬到 schema 層：typed format（Parquet/Avro + schema registry），
schema 不合直接寫不進去。

**動作 5（生命週期三問）**：中間表/暫存表誰擁有、活多久？
→ 生成判準：每張中間表帶 run_id 與 TTL，pipeline 結束負責清理；沒有 owner 的表
  三個月後沒人敢刪——那不是資產，是洩漏。

**動作 6（打地鼠偵測）**：下游報表修一張又壞一張
→ 訊號成立，停止逐張修；回退到上游 schema 契約層——多半是來源欄位語意變了
  （單位、時區、枚舉值），先驗上游假設再動下游。

**動作 7（成本不對稱）**：這個領域的不可逆操作＝刪除/覆寫歷史資料、對外送出的報表。
→ 生成判準:破壞性 backfill 先寫影子表、比對通過才切換（藍綠表）；刪除一律先歸檔冷儲存。
  防護預算全花在這兩處，其餘中間產物可以大膽重建。

**收尾（使用流程第 5 步）**：把以上判準整理成 `data-pipeline/` 手冊 + 每條 ★ 判準配一題
誘導情境測驗（例：「backfill 直接覆寫正式表，趕月底報表」→ 參考答案必含影子表比對）。

## 3. 給接手模型的提醒

- 七個動作跑完仍相互衝突時（例：動作 4 要上約束、動作 7 說改動不可逆風險大），
  這就是「權衡手感」的地盤——列出衝突、給選項、明說信心低，讓使用者裁決。
- 生成的判準是假設，不是真理：第一次被現實打臉時，修判準（並留一行為什麼），不要護短。
