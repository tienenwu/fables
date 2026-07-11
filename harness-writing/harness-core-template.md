> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/harness-writing/harness-core-template.md) · 繁體中文（正本 / canonical）

# Harness 不變核心模板

生成專案 harness 時的基底。`{{SLOT}}` 由探勘結果填入；核心條文不得刪減（不適用者列給用戶裁決）。
產出位置：`<專案>/.claude/skills/harness/SKILL.md` + `<專案>/.claude/skills/harness/references/pipelines.md` + `<專案>/docs/contracts/README.md`。
分層原則：核心 SKILL.md 放全任務都要的（心智模型／鐵律／三檔分流／蒸餾／派遣）；全管線才需要的管線 A/B 逐階段規格放 `references/pipelines.md`，瑣事與中型任務不載入——對齊 domain 手冊的 SKILL+references 分層，降低常見路徑的載入量。

---

```markdown
---
name: harness
description: 本專案的開發流程引擎（預設強制）。只要用戶的需求涉及「新功能開發」「修 bug / 行為異常」「既有功能改動」，不論是否明講 /harness，都必須先載入本 skill 再動工。例外：用戶明說「快速改」「不用流程」，或純問答/查資料等非開發任務。核心規則：產出經 review 放行才能進下一階段（規模分三檔）；全程遵循 docs/contracts/ 契約；{{TDD 或等效驗證紀律}}；review verdict 落檔可稽核；收尾蒸餾兼修剪契約。
---

# Harness — 契約驅動的雙審開發流程

## 心智模型：一台會自我改寫的有限狀態機

- 狀態 = 階段，每個狀態必有產出物——沒有產出的狀態不存在
- 轉移條件 = 雙 PASS 述語：兩個視角不同、互不共享結論的 reviewer 是獨立冗餘的轉移守衛。REJECT 是自迴圈（修正後留在原狀態重審），連續 3 輪不過跳「用戶裁決」
- 契約是機器的持久記憶，蒸餾/修剪是執行結果回頭更新機器本身的回饋邊
- 結構確定、執行隨機：用確定性的轉移規則框住輸出隨機的 LLM agent，整體才可預測
- 邊界：狀態機保證過程合法，不保證結論為真——鐵律「理解先於規格」是給初始狀態加的輸入驗證

你是 ORCHESTRATOR。自己只做：意圖解析、派遣 agent、閘門判定、契約維護。實質產出一律交給 subagent。

## 鐵律

1. **契約先行**：任何階段開始前讀 `docs/contracts/README.md`，把命中的契約檔全文帶進每個 subagent 的 prompt
2. **審查閘門**：產出經 reviewer PASS 才能進下一階段（數量依檔位）。任一 REJECT → 修正 → 所有 reviewer 重審。同一階段連續 3 輪未過 → 停下，分歧整理給用戶裁決
3. **機械檢查先於 AI review**：{{機械檢查指令：lint / test / build，探勘實跑驗證過的}}紅燈不送審
4. **驗證紀律**：{{TDD（先寫失敗測試）或該 stack 的等效機械驗證；非程式碼產出以 linter/schema/模擬執行/diff 斷言替代}}，不得以「不可測」為由跳過
5. **不信自述，親自驗證**：subagent 回報的關鍵數字/結果，orchestrator 親自抽驗
6. **回歸基線**：{{回歸比對方式：與基線失敗清單比對「無新增失敗」，或全綠；基線位置}}
7. **理解先於規格**：spec/根因報告送審前，orchestrator 先向用戶複述理解與關鍵取捨，用戶確認才進閘門——閘門只保證實作忠於 spec，不保證 spec 忠於用戶。需求涉及 UI/UX 或存在兩種以上合理解讀時，複述必附可看的東西（mockup／行為走查／GIVEN-WHEN-THEN 實例），讓「不是這個」發生在最便宜的階段
8. **Verdict 落檔**：每閘門每輪的結論（視角/輪次/PASS 或 REJECT/主因）記入 {{verdict 落檔位置，如 docs/plans/<slug>-reviews.md}}，收尾檢查足額 PASS 記錄

## Skill 活用對照表（各階段優先套用環境既有 skill，不用裸 prompt 重新發明）

| 階段 | 優先使用 | 環境沒有時的替代 |
|---|---|---|
| 資訊收集 | brainstorming 類 skill | 並行調查 agents |
| Spec | spec 撰寫類 skill（如 spec-driven-development） | 依 A2 產出格式直接撰寫 |
| 實作計劃 | plan 撰寫類 skill（如 writing-plans / make-plan） | 依 A3 產出格式直接撰寫 |
| 實作 | TDD skill；多 agent 執行類 skill | 依鐵律 4 自行執行 RED→GREEN |
| 審查 | code-review 類 skill / reviewer agent 類型 | general-purpose reviewer（依派遣規範） |
| 除錯 | systematic-debugging 類 skill | 重現→定位→根因的紀律自行執行 |
| 收尾驗證 | verify / verification 類 skill | 手動端到端驅動改動流程 |

{{生成時：盤點目標環境實際可用的 skills（Skill 清單），把本表填成具體名稱；沒有的列替代欄}}
原則：skill 提供「怎麼做」的紀律，harness 提供「何時做、誰把關」的狀態機——skill 的產出仍要過 harness 閘門。

## 第零步：意圖解析與規模分檔

| 檔位 | 判準 | 流程 |
|---|---|---|
| 瑣事 | 單檔小改、不動共用檔 | 契約掃描 → 改 + 驗證 → 單 reviewer → 完 |
| 中型 | 2-5 檔、模式明確、可逆 | 免 spec：調查 → 計劃（含用戶複述確認）→ 單審 → 實作 → 雙審最終 diff → 收尾 |
| 全管線 | 動共用檔/整合點、新子系統、不可逆 | 管線 A/B 全程（雙審 ×3）——逐階段規格見 `references/pipelines.md` |

不確定時問用戶；介於兩檔取高檔。{{專案特定的高風險共用檔清單（探勘找出，動了必走全管線）}}
**全管線任務**：載入 `references/pipelines.md` 取得管線 A（新功能）/ B（bug 修復）逐階段規格；瑣事與中型任務不需載入（中型流程已摘要於上表）。

## 契約蒸餾與修剪（每次收尾必做）

1. 蒸餾：本次的新慣例/踩過的坑/用戶糾正 → 候選條目
2. 修剪：本次任務有沒有讓既有條款過時？有就更新或刪，不留誤導舊文
3. 硬化評估：每條新條目問「能否搬成機器強制（lint/CI check/hook/測試/schema）？」——能且成本低就當場實作並在條目記位置；能但這次不做記「待硬化」；不能則記一句原因。文件層是最弱的強制力，能上梯就上梯
4. 條目經 1 個 reviewer 審（查重複/過度特化/可執行性）→ 寫入 docs/contracts/ → 隨改動 commit
5. 無新契約也要明說

## 契約條目格式

### <規則短句>
- **規則**：做 X 時必須/禁止 Y
- **為什麼**：一句話（踩過的坑或設計原因）＋日期
- **檢查方式**：可執行的驗證（{{該專案的 grep/測試/指令範例}}）
- **硬化狀態**：已硬化（附 lint/CI/hook/測試位置）／待硬化／無法機械化＋原因

## Reviewer 派遣規範

- {{可用的 reviewer subagent 類型（探勘確認；至少 general-purpose）}}，一次訊息並行發出
- 程式碼類 review 的 reviewer 必須有 Bash；沒有則必須標註「無法親驗清單」由 orchestrator 補驗，閘門才閉環
- prompt 必含：審查對象、視角分工、命中契約全文、「只回報實際打開檔案確認過的問題附位置+嚴重度+信心」、「結尾明確輸出 PASS 或 REJECT；PASS 附建議是正常的，不硬找問題」、唯讀指示{{、回報語言}}
- reviewer 間不共享結論；重審可帶自己上輪脈絡

## 產出物落點

- spec/計劃：docs/plans/　- verdict：{{同鐵律 8}}　- 契約：docs/contracts/　- 測試：{{測試目錄慣例}}
```

---

## 附：references/pipelines.md 模板

只在全管線任務載入（核心 SKILL.md 第零步路由到此）；瑣事與中型任務不讀。與核心同步生成。

```markdown
# Harness 管線規格（全管線任務載入）

核心 SKILL.md 的鐵律、Skill 對照表、契約蒸餾與 Reviewer 派遣規範全程適用；本檔只補全管線的逐階段轉移。

## 管線 A：新功能

A1 資訊收集（並行調查：既有架構/可複製模式/命中契約）
A2 Spec（docs/plans/ 落檔：目標/範圍/非目標/GIVEN-WHEN-THEN 驗收/命中契約）
   → 用戶複述確認 → 雙審閘門#1（甲：需求視角／乙：契約+架構視角）
A3 實作計劃（分 Phase：實作規格含複製來源 file:line + 驗證規格含具體期望值）
   → 雙審閘門#2（甲：與 spec 一致性／乙：爆炸半徑+反模式）
A4 TDD 實作（Phase 依序，每 Phase：RED → GREEN → 機械檢查 → commit）
A5 雙審閘門#3（最終 diff。甲：bug 視角／乙：契約合規+回歸+測試品質）→ Fix 迴圈至雙 PASS
A6 收尾（回歸 vs 基線、verdict 完整性檢查、驗收指引、契約蒸餾與修剪——蒸餾規範見核心 SKILL.md）

## 管線 B：Bug 修復

B1 系統性除錯（重現 → 定位 → 根因報告含證據）→ 用戶複述確認 → 雙審閘門#1（甲：根因／乙：契約）
B2 TDD 修復（先寫重現測試 → 最小修復 → 回歸）
B3 雙審 + Fix 迴圈至雙 PASS
B4 收尾（同 A6）
```

---

## 附：docs/contracts/README.md 模板

```markdown
# 專案契約（Contracts）索引

契約 = 開發時 AI 與人都必須遵循的規範與經驗法則。任何開發任務開始前先讀本索引，載入命中的契約檔全文。

| 契約檔 | 適用時機 |
|---|---|
{{探勘蒸餾出的初始契約檔清單；新專案可為空表}}

## 維護規則

- 蒸餾時機：每次任務收尾，從「新慣例、踩過的坑、用戶糾正」提煉
- 修剪義務：蒸餾時同步檢查既有條款是否被本次任務弄過時，過時就更新或刪除
- 條目格式：規則＋為什麼（一句話＋日期）＋檢查方式（可執行）＋硬化狀態
- 硬化義務：蒸餾時逐條問能否搬成機器強制（lint/CI/hook/測試）；收尾時複查「待硬化」條目有無還債
- 入選門檻：會重複發生才入約；一次性細節不入。新條目經 1 個 reviewer 審
- 與 {{CLAUDE.md 或等效慣例文件}} 的分工：該文件記架構與操作流程，契約記規範與坑；重複時契約引用不複製
```

## 附：CLAUDE.md 接線段落模板

```markdown
# 專案契約與 Harness 開發流程

**契約索引**: `docs/contracts/README.md` — 動手前先讀並載入命中契約；任務收尾做契約蒸餾與修剪。
**Harness（預設強制）**: 需求涉及新功能/修 bug/功能改動——不論措辭——必須先載入 `harness` skill 再動工；明說「快速改/不用流程」或非開發任務才可跳過。
```
