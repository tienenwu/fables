> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/feature-flow/references/lessons.md) · 繁體中文（正本 / canonical）

# feature-flow 實戰教訓與 skill 搭配（real-run lessons learned）

## 何時 feature-flow 真的值得，何時用 quick-fix

| 訊號 | 建議流程 |
|------|---------|
| 1-3 檔案 + 純 UI / 文案 / 設定變更 | **quick-fix** |
| 3+ 檔案但**無**架構決策、無 API 變更、**只是**多檔協同 | **quick-fix**（再加一段口頭 design） |
| 動到 public API / 共用元件介面 / 跨層 / 資料遷移 | **feature-flow** |
| 預估 > 半天 + 想留決策紀錄給未來自己看 | **feature-flow** |

**警訊：feature-flow 對中等規模 UI feature 容易 over-engineering**。如果走到 Stage 2 design 寫不出 3 個以上 Key Decisions，考慮降級成 quick-fix。

## Design 被 fix loop 推翻是常態，不是失敗

實作期 / 實機測試期推翻 Stage 2 設計決策**會發生**，且往往是好事（紙上推不出真相）。處理方式：
- **不**回去重寫整份 design.md（沉沒成本陷阱）
- 在 design.md 末加「**實作偏離記錄**」段落，註明哪個 decision 在哪個 stage 被推翻、為何
- review.md 的 fix loop 段落同步引用該偏離
- 下次 design 階段抓不准的部分，用「Risks / Assumptions」明確標出來，等 fix loop 反饋

## Stage 5 獨立 reviewer 是高價值低成本

**不要跳過**。實測常抓到自己看不到的隱蔽 bug（例如：兩套 permission API 並存、async 期間 state race）。
- 用 Agent tool 派 `agent-skills:code-reviewer` 或 `code-review:code-reviewer` subagent
- 給 reviewer 完整 context（spec / design / 變動檔清單 / commits hash），不要只丟 diff
- Reviewer 的 🔴 必修項目立刻處理；🟡 應修評估後決定本輪修或 defer

## Stage 6 是真 fix loop，不是 checkbox

UI / UX feature 在實機（或 hot reload）跑之前**永遠不會真的完成**。預期 Stage 6 會跑出 2~5 個視覺/互動 bug 觸發 fix loop 回 Stage 4。把這視為流程的一部分，不是失敗。

實機測試**比寫 widget test 重要**。widget test 確認元件渲染與 callback；實機才能看出：
- 顏色是否套用 theme（容易漏）
- 卡片高度 / 鄰近元件擠壓
- 動畫節奏 / 觸感回饋
- iOS / Android 平台差異
- 真實裝置權限對話框流程

## Spec 檔案的真價值是「為何」，不是「做了什麼」

歸檔到 `specs/changes/archive/` 的檔案，三個月後再看時：
- proposal.md 的 **Why** 與 **Acceptance Criteria** 仍有用
- design.md 的 **Key Decisions 表**（含理由）仍有用
- review.md 的 **獨立 reviewer 抓到的 bug** 仍有教訓價值
- tasks.md / 實作細節 → 程式碼自己會說，文件容易失準

寫文件時把重心放在前三類；後一類可以簡略。

## 平台慣例優先於通用設計

實作前先掃**同性質頁面有沒有既有 pattern**（例如鄰近畫面上已有的 icon-action 元件模式）。對齊既有 pattern 比創新好。design.md 的 Architecture 章節要明列「對齊哪些既有元素」。

## 不 push、不 merge、不 deploy 的死規則

無論流程多自動，最後 push / merge / deploy 都**必須**等用戶明確授權。授權的 scope 限定當次，不要外推（用戶說「push 這個」不代表以後都可自動 push）。

## 與其他 skill 的關係

| 階段/情境 | 可搭配 skill |
|---------|------------|
| 想法尚未成形 | `openspec-explore` / `superpowers:brainstorming` |
| Stage 1 Spec | `agent-skills:spec-driven-development` |
| Stage 2 Design | `agent-skills:api-and-interface-design` |
| Stage 3 Tasks | `agent-skills:planning-and-task-breakdown` / `superpowers:writing-plans` |
| Stage 4 Implement | `agent-skills:test-driven-development` / `agent-skills:incremental-implementation` / `superpowers:subagent-driven-development` |
| Stage 4 除錯 | `agent-skills:debugging-and-error-recovery` / `superpowers:systematic-debugging` |
| Stage 5 Review | `agent-skills:code-review-and-quality` / `code-review:code-review` / `superpowers:requesting-code-review` |
| Stage 6 Ship | `agent-skills:shipping-and-launch` / `superpowers:finishing-a-development-branch` / `superpowers:verification-before-completion` |
| 範圍縮小 | 降級成 `quick-fix` |

本 skill 相當於把 `openspec-propose` + `openspec-apply-change` + `openspec-archive-change` 三者串成單一紀律化流程，並融入 agent-skills 的工程標準。
