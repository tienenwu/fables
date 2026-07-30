> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/feature-flow/references/artifact-templates.md) · 繁體中文（正本 / canonical）

# high-risk-feature 產出模板

唯一 canonical 位置：`docs/plans/<slug>/`。只建立實際適用的 artifact 與段落；不為了湊齊清單建立空白 `N/A` 文件，也不要另建 `specs/changes/` 平行流程。

## `spec.md`

```markdown
# <Change Name> — Spec

## Why
- Problem／使用者故事
- 為何現在做；不做的代價

## Scope
- In
- Out／非目標

## Acceptance Criteria
- AC-1 GIVEN <前置> WHEN <行為> THEN <可觀測結果>
- AC-2 ...

## Assumptions and User Decisions
- 可逆假設：<agent 選擇＋理由>
- 需確認決策：<使用者裁決＋日期>

## Rollback Conditions
- 哪個訊號代表必須停用／回滾
```

## `plan.md`

```markdown
# Plan

## Risk Assessment
| 條件 | 結果 | 證據 |
|---|---|---|
| high-risk 絕對升級條件 | 命中／未命中 | ... |
| 可安全 rollback | 是／否 | ... |
| 無 public contract／security／正式資源／外部副作用 | 是／否 | ... |
| 無昂貴歧義 | 是／否 | ... |
| 有可靠、低成本的機械驗證 | 是／否 | ... |

- 命中的絕對升級條件／不成立的 quick 條件：理由
- Profile：high-risk-feature
- 命中契約：ID 清單

## Architecture and Existing Pattern
- 資料流／元件關係
- 對齊的既有 `file:line`

## Key Decisions
| 決策 | 候選 | 選擇 | 理由／rollback |
|---|---|---|---|

## Interfaces and Migration
- public API／schema／相容期／feature flag／資料處理

## Phases
1. Phase：檔案／行為／驗收／預定 evidence／rollback
2. ...

## Execution Graph
<!-- 只有兩個以上工作包時保留；否則刪除此節。 -->
| Work Package | Deliverable / AC | Depends On | Writable Scope | Validation | Parallel With | Handoff | Integration Owner |
|---|---|---|---|---|---|---|---|
| WP-1 | ... | — | ... | ... | ... | ... | orchestrator／指定 agent |

- Shared contract／ownership freeze：<前置工作包或已固定位置>
- 序列化理由：<writable scope 重疊、無法安全切分；沒有則刪除>

## Planned Evidence
| Claim | Type | Command／environment | Expected result |
|---|---|---|---|
| AC-1 | test | ... | ... |
| regression | baseline | ... | 無新增失敗 |
| scope | diff | ... | 只含 phase 檔案 |

## Deviation Log
- 日期／原 decision／實作證據／新選擇／受影響 claim
```

## `evidence.md`

```markdown
# Evidence Ledger

## Baseline
- 日期／環境／指令／exit code／既有失敗清單

## Claims

~~~yaml
- claim: AC-1 <可驗收主張>
  evidence:
    type: test | command | diff | read-back | manual
    source: <完整指令、檔案、CI run 或裝置>
    result: <exit code＋關鍵輸出／證據連結>
  verifier: <person/system>
  residual_risk: none | <明列>
  verdict: PASS | REJECT
~~~

## Regression Comparison
- baseline → final；新增失敗：0／清單

## Scope Audit
- 變動檔 → 對應 phase／AC；無法對應者必須移除或回 Plan
```

## `review.md`

```markdown
# Review

## Semantic Review
- requirements／contracts／architecture／scope
- evidence gaps（不是一般偏好）
- verdict：PASS／REJECT

## Executable Verification
- 親跑命令與 evidence ledger 對照
- verdict：PASS／REJECT

## Adversarial Review
- 攻擊面：auth／資料／public contract／release／不可逆
- 嘗試推翻的 claim、方法、結果
- verdict：PASS／REJECT／N/A＋理由

## Independence Disclosure
- reviewer／模型家族／evidence path；限制

## Residual Risks and Rollout
- 風險／監控／feature flag／rollback owner
```

## `contract-candidates.md`（只有觸發事件時建立）

```markdown
# Contract Candidates

## <候選規則>
- status: candidate
- rule／scope
- provenance: 任務、檔案或使用者裁決
- evidence: 為何可能重複
- proposed check／hardening
- promotion trigger: 再次觀察／使用者裁決／事故證據
```
