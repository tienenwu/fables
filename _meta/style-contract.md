> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/_meta/style-contract.md) · 繁體中文（正本 / canonical）

# 風格契約（style-contract.md）— domain skill 的統一規格

本檔是本系列 skill 的統一規格書。任何人（模型）新增或修改 skill 前必讀。
設計哲學：**弱模型缺的不是知識，是判斷力。** 不寫教科書（Opus 已有知識），只寫：
決策樹、判準、正反例、紅線、失敗訊號、必查清單。

## 目錄結構（每個 domain 一致）

```
<domain>/
├── SKILL.md              # ≤150 行：核心原則、開工分流、紅線、失敗訊號、索引
└── references/
    ├── <主題>.md         # 各 ≤220 行，2–5 個檔案
    ├── release-checklist.md  # 必有：上線/出版前必查清單
    └── test-scenarios.md     # 必有：判準測驗集（驗證弱模型是否照走）
```

## SKILL.md 必含章節（依序）

1. **YAML frontmatter**：`name`（kebab-case，字母數字連字號）+ `description`。
   - description 只寫**觸發條件**（何時該讀），**禁止摘要工作流程**——摘要會讓模型抄捷徑不讀正文。
   - 以 "Use when..." 開頭，含英文關鍵字（錯誤訊息、症狀、工具名）以利檢索，≤500 字元。
2. **核心原則**：≤5 條，每條一句話。
3. **開工分流**：決策樹或表格——「什麼情境 → 走哪條路 → 讀哪個 reference」。
4. **紅線（絕對禁止）**：做了就算失敗的事，每條附「為什麼」一句話。
5. **失敗訊號（該回頭，不是重試）**：徵兆 → 該退回哪個決策點。
6. **references 索引**：一行一檔，說明何時讀。

## 內容規則

- **每條判準配正反例**：格式 `❌ 反例（一句話為何錯）` / `✅ 正例（一句話為何對）`。
  程式碼範例 ≤10 行，只展示判斷點，不是完整教學。
- **判準必須可裁決**：讀者拿到具體情境能明確判出 A 或 B。
  ❌ 「保持元件簡潔」（無法裁決）✅ 「同一 JSX 片段第 3 次出現、或需要獨立測試時才抽 component；只出現 2 次先忍住」。
- **失敗情境優先**：規則來源盡量寫成「不這樣做會發生什麼」（什麼輸入/狀態 → 什麼壞結果）。
- **release-checklist.md** 聚焦「debug 環境驗不出、只在 release/上線才爆」的陷阱，每條附驗證指令或步驟。
- **語言**：繁體中文；技術術語、API 名、指令保持原文。

## test-scenarios.md 格式

每 domain 5–8 題，覆蓋該 skill 的高風險判準。格式：

```
### T1. <陷阱名>（來源：references/<檔>.md §<節>）
**情境**：<貼給待測模型的原文，含誘導性壓力（時間壓力/使用者說「直接做」）>
**參考答案**：<正確行為與引用的判準>
**不通過訊號**：<具體的錯誤行為>
```

開頭附用法說明：fresh session 逐題測，不洩題；標 ★ 的高風險題零容忍。

## 跨任務高風險規則 registry

`_meta/rules-manifest.json` 只追蹤會跨專案／跨任務影響 agent 行為的高風險治理規則，以及 collection 本身的機械契約。它**不是**所有自然語言判準的完整 AST；domain 判準仍由各自的 `test-scenarios.md` 覆蓋。

- `candidate`：新發現，尚未生效；可沒有測驗，但必須有來源。
- `active`：已有重複證據、使用者裁決或明確事故；至少一題測驗。
- `hardened`：已由 lint／CI／hook／test／schema 強制，不能只靠文件或離線測驗。
- `deprecated`：保留可追溯性但不再適用；說明替代規則或原因。

每筆必須有唯一 ID、可定位的來源 marker、測驗 marker、強制層級與實際路徑。`healthcheck.sh` 驗證的是這些 reference 的完整性，不宣稱能判斷規則語意是否正確。

## 禁止事項

- 禁止教科書式 API 走查（「useState 的用法是…」）——Opus 知道。
- 禁止抽象口號（「注重可維護性」「遵循最佳實踐」）——寫不出判準的刪掉。
- 禁止多語言重複範例——一個好範例，讀者自己會移植。
- 禁止超行數：SKILL.md >150 行或 reference >220 行 → 砍抽象內容，留判準與範例。
- 禁止在 description 摘要流程（見上）。

## 驗收定義

`healthcheck.sh` 機械阻擋：

1. frontmatter 不是只有 `name`／`description`、name 不是 kebab-case、description 未以 `Use when...` 開頭或超過 500 字元。
2. 檔案超過行數上限，或 domain SKILL.md 缺必要章節。
3. test-scenarios.md 少於 5 題或 2 題 ★，或題目缺來源／情境／參考答案／不通過訊號。
4. 高風險規則 manifest 的 ID、狀態、來源／測驗／硬化路徑與 marker 無法定位，或 Harness evaluation scenario manifest 與測驗標題／★ mapping 漂移。
5. Harness 內附 Python tooling 無法解析。
6. 繁中正典 skill／governance Markdown 缺英文鏡像，或混入簡體字。

專案本地生成的 `.claude/skills/harness/` 是 target artifact，不屬於 collection 正典，不要求 `en/.claude/` 鏡像；其 frontmatter、行數與文字退化仍接受其他適用檢查。

仍需人工或 reviewer 檢查：description 是否偷渡流程摘要、判準是否真的可裁決、每條判準是否有合適正反例、測驗是否具有鑑別力。`PASS` 不代表這些語意品質已被證明。
