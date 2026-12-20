> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/agent-design/references/design-criteria.md) · 繁體中文（正本 / canonical）

# Agent 設計判準細則（design-criteria.md）

適用：寫新 agent 定義、審計既有定義、選 tools/model。

## 1. 「該不該存在」三問的裁決細節

**判別法：agent 的價值 = 固化的「立場」+ 機器強制的「邊界」+ 攤提的「重複成本」。知識不是理由。**

- 知識（某框架怎麼寫、某領域的最佳實踐）→ 放 playbook skill，任何 agent 都能被指示去讀。
- 立場（審查者的不信任、驗證者的「試著推翻它」、研究者的「查不到就說查不到」）→ 值得固化成 agent，因為立場要在系統 prompt 層才穩定。
- ❌ `japanese-rental-property-expert` 若只是「懂日本不動產」→ 知識型，該是 skill。但它固化了「數字必附來源、區分事實與推測」的立場 + 唯讀白名單 → 可以是 agent（瘦身後）。
- ✅ 淘汰判準：description 拿掉專有名詞後若讀起來像「會寫 code 的助手」→ 與 general-purpose 無差異 → 刪。

## 2. 四件套檢查表（審計時逐項打勾）

| # | 檢查項 | 合格標準 | 常見不合格 |
|---|--------|----------|-----------|
| 1 | 定位一句話 | 說得出「它跟誰互鎖/移交」（如 code-reviewer ↔ system-architect） | 只有形容詞堆疊（thorough、expert、professional） |
| 2 | 負面邊界 | ≥3 條可裁決的「不做什麼」 | 零條；或「避免過度複雜」這種不可裁決句 |
| 3 | tools 白名單 | frontmatter 有 `tools:` 且是完成任務的最小集合 | 缺欄位（=All tools） |
| 4 | 輸出契約 | 有 Output Format 段 + 「無法驗證」節 | 無格式；或只說「給出清楚的報告」 |

**加分項**（合格線之上）：誠實條款（「乾淨就明說，不要硬湊問題」）、升級條款（「連錯 2 次停下回報，不要第三次」）。

## 3. tools 最小權限表

| agent 類型 | 給 | 不給 | 為什麼 |
|-----------|-----|------|--------|
| 審查/建議型（reviewer、advisor） | Read, Grep, Glob, Bash（跑測試/lint 取證據） | Edit, Write | 意見不該有能力變成改動 |
| 研究/查證型 | Read, Grep, Glob, WebSearch, WebFetch, Write（僅限報告落檔） | Edit | 查證不改專案檔 |
| 實作型 | 全套 | — | 要動手就給全套，邊界靠負面條款與範圍限制 |
| 知識諮詢型 | Read, WebSearch, WebFetch | Edit, Write, Bash | 諮詢不碰系統 |

- ❌ ux-improvement-advisor 拿 All tools——「建議」型 agent 能直接改 UI 檔案，哪天它「順手幫你改了」就是事故。
- ✅ `tools: Read, Grep, Glob, Bash` 的 reviewer——想改也改不了，邊界在權限層不在自律層。

## 4. model tier 指定（frontmatter `model:`）

| 值 | 用於 | 判準 |
|-----|------|------|
| `inherit` | 預設：審查裁判、根因診斷、架構評審、實作、測試撰寫、UI 產出 | 跟著主對話的檔次走，主對話升它就升 |
| `sonnet` | 檢索彙整、格式化產出 | 流程明確、判斷密度低、量大 |
| `haiku` | 已驗證模式的機械批次 | 幾乎不需判斷 |

- 2026-12-20 改：判斷密度高的角色（審查、根因、架構）原本釘 `opus`。主迴圈改用更高階的 Fable 之後，釘死的 `opus` 反而讓審查者比被審的實作者低一級，所以改成 `inherit`。只有確定要「比主迴圈便宜」時才釘較低階。
- ❌ 11 個 agent 有 10 個掛 `opus`——UI 建議也付 opus 價，且主對話模型換了 agent 不跟。
- ✅ 判斷型與實作型都 inherit、量大的檢索彙整 sonnet、機械批次 haiku——往下釘是為了省，不是為了「聽起來重要」往上釘。
- `fable`（最貴）**不進這張常駐 tier 表**：品味/架構「裁決」是一次性動態派工，每次呼叫都最貴，設成常駐 agent 預設 model 等於每次都付裁判價。要品味/架構裁決 → 主迴圈已是 Fable 就自己判；較低階時派 `fable` subagent 或主迴圈臨時切（見 skill `dispatching-subagents` §3）；常駐 agent 仍按上表挑 tier。

## 5. 正反例對照（取自真實定義檔）

**✅ 正例：code-reviewer 的關鍵句**
- 「You are the FIRST reviewer…the system-architect agent reviews the same change from a design perspective. **Stay in your lane**…mention architectural smells briefly and **defer them to system-architect**.」——定位 + 互鎖 + 移交，一段話完成。
- Output Format 含「移交 system-architect 的疑慮」與「無法驗證」節——把不確定性變成結構化輸出，而不是假裝全知。
- 「Never approve code you have not actually read.」——可裁決的紅線。

**❌ 反例：整修前的 ui-design-expert**
- 「You are an elite UI/UX design expert with deep knowledge of…」後接 60 行能力清單——全是「會什麼」，零「不做什麼」。
- 無 tools 欄位 → 建議型卻能 Edit。
- 無 Output Format → 每次委派回來都是自由發揮的長文。

## 6. 定義檔結構模板（新建時照抄）

```markdown
---
name: <kebab-case>
description: <觸發條件與定位，含互鎖對象；不要摘要工作流程>
tools: <最小集合，逗號分隔>
model: <inherit|sonnet|haiku，按 §4>
---
你是 <一句話人設>。<一句話定位與互鎖：你負責 X，Y 移交給 Z>。

## 邊界（先讀這節）
- 不做 <…>（≥3 條，可裁決）
- <升級條款：什麼情況停下回報>

## 方法
<3–6 步，含「動手前先讀哪個 playbook skill」若適用>

## Output Format
<結構化模板，必含「無法驗證」節>

<誠實條款一句：乾淨就明說 / 查不到就說查不到>
```
