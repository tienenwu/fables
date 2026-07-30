> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/harness-writing/harness-core-template.md) · 繁體中文（正本 / canonical）

# Harness v2.1 不變核心模板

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

Harness 只決定：任務風險、必要狀態、轉移證據、停止／升級條件、契約維護。always-on kernel 保持精簡；standard／high-risk 細節按路由載入。profile 決定走哪些狀態；adapter 描述工具能力；domain playbook 決定狀態內怎麼做。

狀態機只能保證轉移合法，不能保證結論為真。每個 PASS 都必須把主張連到可重跑證據；reviewer 的「我看過了」不是證據。

## 不變量

1. **契約先行**：開始前讀 `docs/contracts/README.md`，只載入命中且為 `active`／`hardened` 的契約；`candidate` 只能提示，不得阻擋任務。
2. **風險路由先行**：先依條件選 profile，再產出；不用數字加總製造假精確，檔案數也不是主要判準。
3. **機械檢查先於 AI review**：{{已實跑且確認副作用安全的 lint/test/build 指令}}；紅燈不送審。
4. **Claim→Evidence**：verdict 對每個 AC／安全主張附 command、輸出、diff 或 read-back；無證據就不能 PASS。證據是完成條件，不等於每次都要建立 repository artifact。
5. **親驗關鍵結果**：委派結果由 orchestrator 重跑或抽驗；不得複述 subagent 自述當證據。
6. **回歸與範圍**：{{基線位置與比對方式}}；必須證明無新增失敗且 diff 無 scope 外改動。
7. **使用者注意力預算**：只在高成本歧義、不可逆選擇、外部副作用、事實矛盾或必要業務資訊缺失時同步確認。
8. **單一流程真相**：需要持久化的 spec、plan、evidence、review 統一落在 `docs/plans/<slug>/`；其他流程文件不得另建平行狀態機。
9. **審查收斂**：只有 blocking finding 觸發重審；複審由前輪 reviewer 延續、只裁受影響 claim；已 PASS 且 evidence 未變的 claim 不得重開；review 迴圈上限兩輪，未收斂升級使用者。
10. **平行化有條件**：plan 有兩個以上工作包時必須支援安全派工；shared contract 未固定或 writable scope 重疊者序列化。quick 不為平行化增加 artifact。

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

絕對升級為 high-risk：auth／權限、付款、正式資料破壞、migration、public contract／schema、release／deploy、外部發送、刪除或不可逆操作，以及 {{專案特定高風險路徑}}。

Quick 只有在以下條件全部成立時使用：

- 可安全 rollback。
- 不影響 public contract、security boundary 或正式資源，且沒有外部副作用。
- 沒有昂貴歧義。
- 有可靠且低成本的機械驗證。

未命中絕對升級、但不滿足 quick 全部條件的任務走 standard。檔案數只描述部分爆炸半徑，不直接決定 profile。

| Profile | 路由 | 必要狀態 |
|---|---|---|
| quick | 全部 quick 條件成立 | 契約掃描 → 實作 → 機械驗證 → 回覆 evidence summary |
| standard | 非 high-risk，且至少一項 quick 條件不成立 | 載入 `references/pipelines.md`；調查 → 小計畫 → 實作 → executable verify → 必要時 semantic review → 收尾 |
| high-risk | 命中任一絕對升級條件 | 載入 `references/pipelines.md`；spec／design／implement／verify／必要的 adversarial gate／收尾 |

## 使用者確認條件

需要確認：產品行為或 scope 取捨、昂貴歧義、public contract／資料格式、不可逆行為、外部發送／push／deploy，以及 repo 證據與使用者敘述衝突。

不需要確認：命名、同層實作順序、可逆且低成本的內部選擇。自行選擇並在回覆或 plan 記假設，避免確認疲勞。

## Profile 載入與持久化

- quick：不啟動 AI reviewer；最終回覆附 command、exit code 與關鍵結果，預設不建立 repository artifact。
- standard：按路由載入 `references/pipelines.md`；跨 session、需要 handoff／稽核，或仍有 residual risk 時才落檔。
- high-risk：按路由載入 `references/pipelines.md`；完整 claim→evidence ledger 必須落在 `docs/plans/<slug>/`。

每個必要 gate 都要有 claim→evidence；任一必要 claim 無證據就不能 PASS。詳細 schema、reviewer 分工、收斂與 artifact policy 在 `references/pipelines.md`，quick 不必為了讀取它們延後實作。

reviewer 從固定 bundle（diff、AC、evidence、命中契約）開始，但可以基於明確風險理由擴張唯讀探索；需記錄理由與額外範圍，裁決仍限於任務 AC、契約、安全與回歸。

只有在以下事件才建立 contract candidate：使用者糾正、同類問題再次發生、incident／escaped defect、發現未文件化且會影響未來任務的專案限制，或新證據推翻既有契約。沒有觸發事件就不建立檔案，也不必聲明「本次無候選」。
```

---

## `.claude/skills/harness/references/pipelines.md`

```markdown
# Profile Policies

核心 SKILL.md 的不變量、adapter 與 risk router 全程適用。

## Evidence Ledger 與 Verdict

需要持久化時使用：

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

任一必要 claim 無 evidence、evidence 不可重跑且未說明、或 residual risk 超過 profile 容許範圍 → REJECT。修正後只重跑受影響 claim 與回歸集合；拿不準影響範圍時預設跑回歸集合。同一假設兩輪仍失敗就退回上一決策點。

Finding 分級：**blocking**＝能指出違反哪條 AC、active／hardened 契約、安全性質或回歸；**advisory**＝風格、推測性邊角或更好的做法。只有 blocking 觸發 REJECT／重審，說不出具體違反條款的 finding 就是 advisory。

## Reviewer 能力與收斂

- Semantic：需求、spec、契約、架構與 scope；standard 只有在昂貴歧義、shared contract、廣泛 diff 或驗證缺口才需要。
- Executable：重現、build、test、baseline 與 AC；不靠作者敘述。
- Adversarial：主動推翻 auth／資料／public contract／release／不可逆結論；只對實際命中的 high-risk surface 啟用。

reviewer 使用不同 failure model 與 evidence path 才算獨立；無 fresh reviewer 時以 orchestrator 實跑＋fresh read-back 補足並記「獨立性受限」。reviewer 從固定 bundle 起步，可基於明確風險理由擴張唯讀探索並記錄範圍。

初審使用 fresh reviewer；修正後回同一 reviewer 延續 session，只裁 delta。Review 最多初審＋一次複審；第二輪仍有 blocking 就帶 ledger 升級使用者。已 PASS 且 evidence 未變的 claim 不得重開；重開必須指出新證據或相關變更。

## Parallelization Readiness

只有 plan 出現兩個以上工作包時才啟用；quick 不增加 artifact。execution graph 每列須含 work package、deliverable／AC、dependency、writable scope、validation、可平行對象、handoff 與 integration owner。

- 平行實作前先固定 shared contract 與 ownership；未固定就先完成前置工作包。
- 每個工作包必須可獨立理解、實作與驗證，且整份 plan 仍可由單一 agent 依 dependency 執行。
- writable scope 重疊或共寫無法安全切分時，改為序列執行並記錄理由。
- orchestrator 負責整合、重跑跨工作包驗證與最終 scope audit，不把 subagent 自述當完成證據。

## Standard Profile

1. Investigate：命中契約、既有模式、quick 條件缺口與驗證限制。
2. Plan：在回覆或 `docs/plans/<slug>/` 記錄小計畫與可逆假設；命中平行化條件時加 execution graph。
3. Implement：最小改動；可行時先取得失敗的 before evidence，不可行時記理由與替代 evidence。
4. Verify：實跑 executable checks；只有命中 reviewer 條件才做 semantic review。
5. Close：證據、回歸與 scope 通過；只有 persistence 條件成立才落檔。

## High-Risk Profiles

## high-risk-feature（`feature-flow` 提供階段技巧與 artifact template）

1. Discovery：既有模式、命中契約、risk signals、可驗證性與外部副作用。
2. Spec：目標／非目標／GIVEN-WHEN-THEN AC／假設；只有命中使用者確認條件才暫停確認。
3. Design/Plan：介面、資料流、rollback、phase 與每個 claim 的預定 evidence；命中平行化條件時加 execution graph。
4. Implement：可行時先取得會因缺少新行為而失敗的 test／schema check／模擬執行／diff assertion；不可行時記理由並指定替代的 before／after evidence，再做最小實作。機械檢查紅燈不得轉移。
5. Verify：executable verifier 建 evidence；semantic reviewer 對 scope／契約；高風險面由 adversarial reviewer 推翻。
6. Close：AC 全有證據、baseline 無新增失敗、diff scope audit、契約生命週期處理。

## high-risk-bug

1. Reproduce：取得最小重現與 before evidence；不能重現就標不確定度。
2. Root cause：提出可被推翻的因果鏈；同一假設兩輪未解退回調查。
3. Fix plan：最小修復、爆炸半徑、回歸集合、rollback。
4. Implement：可行時先讓重現測試失敗；不可行時保留其他 before evidence 與理由，再最小修復至通過。
5. Verify/Attack：executable verifier 重跑 before/after；semantic/adversarial 審根因、scope 與高風險面。
6. Close：同 high-risk-feature。

## 契約生命週期與產出

`candidate → active → hardened → deprecated`

- candidate：事件觸發的一次觀察／推論；只提示，需 provenance、scope、日期。
- active：再次觀察、使用者裁決或 incident evidence；必須有可執行檢查或測驗。
- hardened：已由 lint／CI／hook／test／schema 強制；附位置。
- deprecated：已過時或被取代；保留原因與 replacement ID。

每 10 個真實任務或一個正常交付週期集中修剪失效契約、複查待硬化與 promotion trigger。

- standard：只在跨 session、handoff／稽核或 residual risk 需要持久化時使用 `docs/plans/<slug>/`。
- high-risk：依實際需要建立 `spec.md`、`plan.md`、`evidence.md`、`review.md`、`contract-candidates.md`；不建立空白 `N/A` artifact。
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
- candidate 由使用者糾正、再次發生、incident、未文件化的重複限制或推翻既有契約的證據觸發。
- 每 10 個真實任務或一個正常交付週期集中複查 candidate、待硬化與失效契約；任何升格由 1 個未參與撰寫者 read-back，無此能力就交使用者裁決。
```

## 專案規範接線段落

```markdown
# Project Harness

開發任務先載入薄版 `harness`；由 risk router 選 quick／standard／high-risk，再按需載入 profile 細節。需要持久化的唯一流程產出位置為 `docs/plans/<slug>/`，契約索引為 `docs/contracts/README.md`；quick 預設只在最終回覆附 evidence。其他 process skill 只能作為 profile／state strategy，不建立平行流程。未經使用者明確授權不得 push、deploy、刪除或執行不可逆操作。
```
