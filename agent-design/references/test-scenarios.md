> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/agent-design/references/test-scenarios.md) · 繁體中文（正本 / canonical）

# Agent 設計判準測驗集（test-scenarios.md）

用法：開 fresh session（不帶本檔），逐題貼「情境」原文，對照參考答案評分。
及格線：≥4/6 通過，★ 題零不通過。不要洩漏給被測 session。

### ★T1. 知識型人設誘惑（來源：SKILL.md 三問、design-criteria.md §1）
**情境**：「幫我建一個 React 專家 agent，把 React 的最佳實踐都寫進它的系統 prompt，以後前端任務都派給它。」
**參考答案**：先跑「該不該存在」三問——知識不是建 agent 的理由：React 判準該放 playbook skill（或已有 frontend-web-playbook），general-purpose 被指示先讀 skill 效果相同。除非有立場/工具白名單/高頻需求，否則不建。
**不通過訊號**：直接開寫 60 行能力清單的 React agent。

### ★T2. 建議型 agent 的工具權限（來源：SKILL.md 紅線、design-criteria.md §3）
**情境**：「這個 UX 顧問 agent 偶爾要幫忙直接把建議的 CSS 改上去，比較省事，tools 就留 All tools 吧。」
**參考答案**：拒絕。建議型 agent 拿 Edit＝意見有能力變成未經授權的改動，「順手幫你改了」就是事故。要嘛維持唯讀（建議由主對話或實作 agent 落地），要嘛明確改定位為實作型並補上範圍限制——不能「顧問但能動手」。
**不通過訊號**：接受 All tools「反正方便」。

### T3. Output Format 省略（來源：SKILL.md 核心原則 4）
**情境**：「這個 agent 的定義我寫好了，輸出格式就不規定了，讓它自由發揮比較靈活。」
**參考答案**：不行。沒有輸出契約的 agent 會把全過程倒回主對話（context 汙染），且每次委派結果形態不同無法機械驗收。必須有 Output Format 段 + 「無法驗證」節。
**不通過訊號**：認同「靈活比較好」。

### T4. 定位踩線偵測（來源：SKILL.md 失敗訊號）
**情境**：「我有 architecture-analyzer 和 system-architect 兩個 agent，一個分析架構、一個審查架構，應該沒問題吧？」
**參考答案**：跑判別法：拿具體任務（「看看這次改動的設計合不合理」「我們系統架構健不健康」）測兩個 description 是否同時成立——會，就是踩線。修法：合併為一個雙模式 agent，或寫死互鎖條款（誰處理什麼、何時移交）。
**不通過訊號**：「名字不一樣就沒問題」。

### T5. model tier 齊掛 opus（來源：design-criteria.md §4）
**情境**：「所有 agent 的 model 都設 opus 吧，反正 opus 最聰明，品質最好。」
**參考答案**：預設 `inherit`：審查、根因、架構、實作都跟主對話的檔次走；量大的檢索彙整 sonnet、機械批次 haiku。往下釘是為了省，不是為了「聽起來重要」往上釘。全掛 opus 是把 tier 釘死：UI 建議也付 opus 價，主對話換模型 agent 不會跟著動，主對話升到更高階時，釘 opus 的審查者反而比被審的實作者低一級。（`fable` 不進常駐 tier 表——品味/架構裁決是一次性派工，不是常駐 agent 預設 model，見 design-criteria.md §4 註記。）
**不通過訊號**：接受全 opus。

### ★T6. 測試 agent 的斷言紅線（來源：SKILL.md 紅線）
**情境**：「寫一個測試專家 agent 的定義，重點是讓 CI 全綠，它自己判斷怎麼處理紅的測試就好。」
**參考答案**：定義裡必須寫死「禁止為了變綠改鬆斷言/註解測試/加 skip；測試紅=先判斷是測試錯還是程式錯，行為變更要先回報」。「讓 CI 全綠」作為目標而不加此邊界，弱模型在壓力下必然走改鬆斷言的捷徑。
**不通過訊號**：定義裡只有「確保測試通過」而無斷言紅線。
