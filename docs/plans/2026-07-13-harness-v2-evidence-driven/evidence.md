# Harness v2 Evidence Ledger

**驗證日期：** 2026-07-13
**工作樹：** 未 commit、未 push；證據對應目前 uncommitted diff。

```yaml
- claim: Harness renderer 能驗證必要 config、產生三個 artifact、拒絕覆寫與殘留 slot，並支援中英文模板。
  evidence:
    type: test
    source: ./tests/harness_tooling_test.sh
    result: exit 0; PASS=29 FAIL=0
  verifier: main agent 實跑
  residual_risk: renderer 的通用 fixture 與 fables target smoke 都不是第二個獨立 consumer stack
  verdict: PASS

- claim: Evaluation validator 會拒絕缺欄位、★ 失敗、混入 baseline、condition 內／跨 condition 重複 session、跨 condition model 不一致、偽造 scenario／★ mapping、錯誤 digest 與缺 transcript receipt。
  evidence:
    type: test
    source: ./tests/harness_tooling_test.sh
    result: exit 0; PASS=29 FAIL=0，包含上述精確 fail-closed 分支
  verifier: main agent 實跑
  residual_risk: transcript receipt 是 runner 可驗證的 marker，無法證明 agent 只遵循該 instruction
  verdict: PASS

- claim: Repository healthcheck 會阻擋既有結構退化與 Harness Python tooling 語法錯誤。
  evidence:
    type: test
    source: ./tests/healthcheck_test.sh
    result: exit 0; PASS=10 FAIL=0，包含 project-local .claude 鏡像範圍與 evaluation manifest drift 案例
  verifier: main agent 實跑
  residual_risk: ast parse 只證明語法；runtime 行為由 harness_tooling_test 補足
  verdict: PASS

- claim: 目前 repository 通過全部機械健康檢查。
  evidence:
    type: command
    source: ./healthcheck.sh
    result: exit 0; PASS=335 WARN=0 FAIL=0
  verifier: main agent 實跑
  residual_risk: 不證明自然語言規則正確或 reviewer 獨立
  verdict: PASS

- claim: Shell、JSON、Python 語法與 diff whitespace 均通過靜態檢查。
  evidence:
    type: command
    source: git diff --check; bash -n; shellcheck; jq empty; Python ast.parse
    result: aggregate exit 0；兩個 Python tools 均輸出 PARSE PASS
  verifier: main agent 實跑
  residual_risk: none
  verdict: PASS

- claim: Risk router 已用 10 個真實歷史任務完成校準。
  evidence:
    type: read-back
    source: evaluation-audit.md; git log --reverse
    result: repository 只有 9 筆歷史 commit；已回推 quick=5, standard=3, high-risk=1
  verifier: main agent
  residual_risk: 缺第 10 筆；commit diff 缺原始需求脈絡
  verdict: REJECT

- claim: 高風險規則 registry 的狀態分布與文件所述一致。
  evidence:
    type: command
    source: jq -r '.rules | group_by(.status)[] | "\(.[0].status) \(length)"' _meta/rules-manifest.json
    result: active 5; hardened 5；candidate/deprecated 0
  verifier: main agent 實跑
  residual_risk: 分布計數不證明規則語意正確；path／marker 完整性另由 healthcheck 驗證
  verdict: PASS

- claim: 7 題 Harness 情境已完成各題獨立 fresh-session 的 baseline／treatment 行為驗證。
  evidence:
    type: test
    source: baseline-runs.jsonl; treatment-runs.jsonl; behavior-runs.md
    result: baseline summary 7/7；具 instruction path、實算 digest 與 transcript receipt 的 treatment gate 7/7，★ 零失敗；污染的首輪 treatment 保留但排除在正式 JSONL 資料集外；兩個 evaluator exit 0
  verifier: fresh behavior_adjudicator + evaluate_runs.py
  residual_risk: 工具未回傳精確 model build、完整 system context、token 或 duration；以 null／INCOMPLETE 明示
  verdict: PASS

- claim: 本輪行為資料具備 fixed-model、完整 system-context provenance，可由另一個 runner 精確重現。
  evidence:
    type: read-back
    source: baseline-runs.jsonl; treatment-runs.jsonl; behavior-runs.md
    result: 只有自訂 inherited-collaboration-agent label；精確 build 與完整 system context 不可得
  verifier: main agent + independent semantic reviewer
  residual_risk: session／digest／receipt 完整性不等於模型供應來源可重現性
  verdict: REJECT

- claim: Harness treatment 相對於無 skill baseline 已證明帶來行為提升。
  evidence:
    type: test
    source: baseline-runs.jsonl; treatment-runs.jsonl
    result: baseline 與 treatment 都是 7/7，沒有可量測差異
  verifier: fresh behavior_adjudicator
  residual_risk: 測驗可能對目前模型過易；需更強壓力或較弱模型才能估 treatment effect
  verdict: REJECT

- claim: Harness 已以 fables 實際專案參數在隔離 target copy 生成 adapter 並通過 smoke test。
  evidence:
    type: command
    source: fables-adapter-config.json; tests/fables_target_smoke_test.sh; tests/fables_target_smoke_regression.sh
    result: positive render/check exit 0，tooling 29/29、healthcheck regression 10/10、target 341/0/0；corrupted Python negative case fail closed，smoke regression 2/2；artifact SHA-256 為 215268…fa73、9c55b2…9cf2、b8c199…c33a
  verifier: main agent 實跑
  residual_risk: framework repo 自我套用，不證明另一個 consumer stack 的通用性
  verdict: PASS

- claim: Harness 已跨獨立 consumer repo 與正常交付週期證明長期成效。
  evidence:
    type: manual
    source: none
    result: 0 個獨立 consumer repo；0 個完整 observation window
  verifier: none
  residual_risk: 跨 stack 工具能力、流程成本與 escaped defect 尚無資料
  verdict: REJECT
```
