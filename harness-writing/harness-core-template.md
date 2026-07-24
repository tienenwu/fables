> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/harness-writing/harness-core-template.md) · 繁體中文（正本 / canonical）

# Harness v2 不變核心模板

生成位置：`.claude/skills/harness/SKILL.md`、`.claude/skills/harness/references/pipelines.md`、`docs/contracts/README.md`。Harness 是唯一 orchestration source of truth；其他 process skill 只能作為 profile 或 state strategy。

`{{SLOT}}` 必須由探勘證據填入。無資料就寫「未確認」與安全退化行為，不猜測。

---

## `.claude/skills/harness/SKILL.md`

```markdown
---
name: harness
description: Use when implementing features, fixing bugs, changing behavior, migrations, releases, or any repository modification, including requests for a quick or no-process change.
---

# Harness — 風險與證據驅動的專案流程

## Kernel 與邊界

Harness 只決定：任務風險、必要狀態、轉移證據、停止／升級條件、契約維護。profile 決定走哪些狀態；adapter 描述工具能力；domain playbook 決定狀態內怎麼做。

狀態機只能保證轉移合法，不能保證結論為真。每個 PASS 都必須把主張連到可重跑證據；reviewer 的「我看過了」不是證據。

## 不變量

1. **契約先行**：開始前讀 `docs/contracts/README.md`，只載入命中且為 `active`／`hardened` 的契約；`candidate` 只能提示，不得阻擋任務。
2. **風險路由先行**：先記 risk signals 與 profile，再產出；檔案數不是主要判準。
3. **機械檢查先於 AI review**：{{已實跑且確認副作用安全的 lint/test/build 指令}}；紅燈不送審。
4. **Claim→Evidence**：verdict 對每個 AC／安全主張附 command、輸出、diff 或 read-back；無證據就不能 PASS。
5. **親驗關鍵結果**：委派結果由 orchestrator 重跑或抽驗；不得複述 subagent 自述當證據。
6. **回歸與範圍**：{{基線位置與比對方式}}；必須證明無新增失敗且 diff 無 scope 外改動。
7. **使用者注意力預算**：只在高成本歧義、不可逆選擇、外部副作用、事實矛盾或必要業務資訊缺失時同步確認。
8. **單一流程真相**：spec、plan、evidence、review 統一落在 `docs/plans/<slug>/`；其他流程文件不得另建平行狀態機。
9. **審查收斂**：只有 blocking finding 觸發重審；複審由前輪 reviewer 延續、只裁受影響 claim；已 PASS 且 evidence 未變的 claim 不得重開；review 迴圈上限兩輪，未收斂升級使用者。

## Capability Adapter

| 能力 | 實際工具／指令 | 限制與安全退化 |
|---|---|---|
| 隔離寫入 | {{worktree／sandbox／無}} | {{不可用時如何保護既有改動}} |
| Shell／測試 | {{工具}} | {{副作用限制}} |
| Semantic reviewer | {{fresh agent／人工／無}} | {{無時以 read-back 補足}} |
| Executable verifier | {{fresh agent／CI／主 agent}} | {{必須實跑的命令}} |
| Adversarial reviewer | {{另一模型家族／安全 reviewer／無}} | {{無時揭露殘餘風險}} |
| Artifact persistence | {{落檔能力}} | `docs/plans/<slug>/` |

Adapter 只填環境確實存在的能力。無法啟動獨立 reviewer 時，不得把同一 agent 的第二次自審稱為雙審。

## Risk Router

| 訊號 | 分數 |
|---|---:|
| 難以 rollback／不可逆 | +2 |
| public API、schema、共用整合點或跨層資料流 | +2 |
| 需求有兩種以上合理解讀且選錯返工昂貴 | +1 |
| 有外部副作用（正式資料、外部訊息、發布） | +2 |
| 缺乏可靠自動驗證或只能在 release／實機觀察 | +1 |

絕對升級為 high-risk：auth／權限、付款、正式資料破壞、migration、公開 schema、release／deploy、刪除或不可逆操作，以及 {{專案特定高風險路徑}}。

| Profile | 路由 | 必要狀態 |
|---|---|---|
| quick | 0–1，且無絕對升級 | 契約掃描 → 實作 → 機械驗證 → evidence summary |
| standard | 2–3 | 調查 → 小計畫 → 實作 → executable verify → semantic diff review → 收尾 |
| high-risk | 4+ 或絕對升級 | 載入 `references/pipelines.md`；spec／design／implement／verify／adversarial gate／收尾 |

邊界案例由風險較高的 profile 接手，但若額外成本明顯高於可降低的風險，記錄理由後可降級；不可跨過絕對升級條件。

## 使用者確認條件

需要確認：產品行為或 scope 取捨、昂貴歧義、public contract／資料格式、不可逆行為、外部發送／push／deploy，以及 repo 證據與使用者敘述衝突。

不需要確認：命名、同層實作順序、可逆且低成本的內部選擇。自行選擇並在 plan 記假設，避免確認疲勞。

## Evidence Ledger 與 Verdict

每個轉移寫入 `docs/plans/<slug>/evidence.md`：

~~~yaml
- claim: <AC、安全或回歸主張>
  evidence:
    type: test | command | diff | read-back | manual
    source: <指令、檔案、CI run 或環境>
    result: <exit code 與關鍵輸出／實測結果>
  verifier: <誰或哪個系統親驗>
  residual_risk: <沒有就 none>
  verdict: PASS | REJECT
~~~

規則：任一必要 claim 無 evidence、evidence 不可重跑且未說明、或 residual risk 超過 profile 容許範圍 → REJECT。修正後只重跑受影響 claim 與回歸集合；拿不準影響範圍時預設跑回歸集合，不逐一重驗全部 claim。同一假設兩輪仍失敗就退回上一決策點，不以換句話重試。

Finding 分級：**blocking**＝能指出違反哪條 AC、active／hardened 契約、安全性質或回歸——才能觸發 REJECT 與修正輪；**advisory**＝風格、推測性邊角、更好的做法——記入 `review.md` 隨 PASS 帶出、可蒸餾為 contract candidate，不得觸發重審。判準：說不出違反哪條具體條款的 finding 就是 advisory。

Review 迴圈上限兩輪（初審＋一次複審）；第二輪後仍有 blocking → 不再轉圈，帶完整 verdict ledger 升級使用者裁決（high-risk 可先由 adversarial reviewer 裁該單一爭點）。已 PASS 且 evidence 未變的 claim 不得重開；重開必須指出新證據或相關變更。

## Reviewer 能力分工

- **Semantic**：需求、spec、契約、架構與 scope 一致性；不替代執行證據。
- **Executable**：重現、build、test、baseline 與 AC；不靠作者敘述。
- **Adversarial**：主動推翻 auth／資料／release／不可逆結論；只在 high-risk 必須。

reviewer 使用不同 failure model 與 evidence path 才算獨立。PASS 可附建議；禁止為了證明價值硬找問題。無 fresh reviewer 時由 orchestrator 實跑＋fresh read-back，並在 evidence 記「獨立性受限」。

收斂規則：fresh reviewer 只用於第一輪（獨立性的價值在第一眼）與 high-risk 收尾前的最終 gate；修正後的複審回到同一 reviewer 延續 session，輸入只有 delta（修正 diff＋受影響 claim 的新 evidence）。任何 fresh reviewer 開場必附前輪 verdict ledger。reviewer 輸入是固定 bundle（diff、AC、evidence.md、命中契約），不是自由探索 repo。

## 契約生命週期

`candidate → active → hardened → deprecated`

- candidate：一次觀察／推論；只提示。需 provenance、scope、日期。
- active：再次觀察、使用者明確裁決或事故證據；必須有可執行檢查或測驗。
- hardened：已由 lint／CI／hook／test／schema 強制；附位置。
- deprecated：已過時或被取代；保留原因與 replacement ID。

每次收尾：蒸餾 candidate、修剪失效契約、複查待硬化。不得因「這次看起來如此」直接升 active；無候選也要明說。

## 產出物

`docs/plans/<slug>/`：`spec.md`（需要時）、`plan.md`、`evidence.md`、`review.md`、`contract-candidates.md`。quick profile 可只保留 `evidence.md`，但不得建立另一個 canonical 路徑。
```

---

## `.claude/skills/harness/references/pipelines.md`

```markdown
# High-Risk Profiles

核心 SKILL.md 的不變量、adapter、risk router、evidence ledger 與契約生命週期全程適用。

## high-risk-feature（`feature-flow` 提供階段技巧與 artifact template）

1. Discovery：既有模式、命中契約、risk signals、可驗證性與外部副作用。
2. Spec：目標／非目標／GIVEN-WHEN-THEN AC／假設；只有命中使用者確認條件才暫停確認。
3. Design/Plan：介面、資料流、rollback、phase 與每個 claim 的預定 evidence。
4. Implement：每 phase 先建立能失敗的驗證，再最小實作；機械檢查紅燈不得轉移。
5. Verify：executable verifier 建 evidence；semantic reviewer 對 scope／契約；高風險面由 adversarial reviewer 推翻。
6. Close：AC 全有證據、baseline 無新增失敗、diff scope audit、契約生命週期處理。

## high-risk-bug

1. Reproduce：取得最小重現與 before evidence；不能重現就標不確定度。
2. Root cause：提出可被推翻的因果鏈；同一假設兩輪未解退回調查。
3. Fix plan：最小修復、爆炸半徑、回歸集合、rollback。
4. Implement：先讓重現測試失敗，再最小修復至通過。
5. Verify/Attack：executable verifier 重跑 before/after；semantic/adversarial 審根因、scope 與高風險面。
6. Close：同 high-risk-feature。
```

---

## `docs/contracts/README.md`

```markdown
# 專案契約索引

| ID | 契約檔／標題 | 狀態 | 適用範圍 | 強制位置 |
|---|---|---|---|---|
{{探勘所得；明文既有規則可 active，推論只能 candidate}}

狀態：`candidate → active → hardened → deprecated`。開工只強制 active／hardened；candidate 是待驗證提示。

## 條目格式

- ID／狀態／規則短句
- 規則與適用範圍
- 為什麼（事故、使用者裁決或重複證據）＋日期
- provenance（檔案、任務或裁決位置）
- 檢查方式／測驗
- 強制層級與位置
- 最近複查日期
- deprecated reason／replacement ID（若適用）

## 升格與修剪

- 一次觀察只能 candidate。
- 再次觀察、使用者明確裁決或事故證據才升 active。
- lint／CI／hook／test／schema 已落地才升 hardened。
- 過時條款改 deprecated；不可靜默刪除歷史。
- 收尾複查 candidate、待硬化與失效契約；任何升格由 1 個未參與撰寫者 read-back，無此能力就交使用者裁決。
```

## 專案規範接線段落

```markdown
# Project Harness

開發任務先載入 `harness`；由 risk router 選 quick／standard／high-risk。唯一流程產出位置為 `docs/plans/<slug>/`，契約索引為 `docs/contracts/README.md`。其他 process skill 只能作為 profile／state strategy，不建立平行流程。未經使用者明確授權不得 push、deploy、刪除或執行不可逆操作。
```
