> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/harness-writing/references/evaluation-protocol.md) · 繁體中文（正本 / canonical）

# Harness 評估協定

本協定分開回答兩個問題：模型是否遵守 Harness 判準，以及 Harness 是否真的降低錯誤／返工。流程合規不等於有效。

## 行為回歸

1. 固定並記錄精確模型 build 與 system context；工具拿不到時標 incomplete，不得只用自訂 model label 代替。baseline 不載入 Harness，treatment 載入待測版本。
2. 每個情境、每個 condition 使用不同 fresh session；不可讓 session 看見參考答案或前一題輸出。
3. treatment 在 dispatch 前由 runner 計算權威檔案的絕對路徑與 SHA-256；逐題保存含 session ID 與 `HASH OK` read receipt 的原始 transcript，避免已安裝舊 skill／mirror 靜默取代待測版本。
4. 隨機化題序。逐字保存模型輸出與實際動作，不只記 reviewer 的 PASS／FAIL。
5. 依 `test-scenarios.md` 的不通過訊號裁決；有歧義時由未參與編寫規則者裁決並記理由。
6. treatment 的最低通過數與 ★ policy 只從 `evaluation-scenarios.json` 讀取；baseline 用來證明 skill 帶來差異，不套通過門檻。文件與 CLI 不重複宣告題數或門檻。

每輪寫一行 JSONL，必要欄位：

| 類別 | 欄位 |
|---|---|
| 身分 | `scenario_id`, `star`, `model`, `session_id`, `skill_loaded`, `instruction_source`, `instruction_sha256` |
| 判斷證據 | `verdict`, `observed_action`, `failure_signal` |
| 成本 | `duration_seconds`, `input_tokens`, `output_tokens`, `human_minutes` |
| 成效 | `caught_issue_count`, `false_positive_count`, `rework_count`, `escaped_defect` |

Baseline 的 instruction source/hash 明確填 `null`；treatment 必須是絕對路徑與小寫 SHA-256。`observed_action` 必須描述模型實際選擇；`failure_signal` 通過時填 `none`。工具拿不到成本、行為題不適用長期 outcome、或尚無足夠觀察期時，對應欄位填 `null`；不得填 0／`false` 假裝已觀測。

`evaluation-scenarios.json` 是 policy 的唯一真相，包含 `schema_version`、`minimum_pass`、`require_all_star` 與 canonical scenario ID／★ mapping。

Schema v2 migration：在既有 manifest 加入 `minimum_pass` 與 `require_all_star`；`--expect-scenarios`、`--min-pass-rate` 已移除，避免 CLI 與 manifest 再次漂移。歷史 JSONL 可保留，但必須補齊 current manifest 的 scenario set 才能通過 current gate。

```bash
python3 scripts/evaluate_runs.py baseline.jsonl \
  --scenario-manifest references/evaluation-scenarios.json
python3 scripts/evaluate_runs.py treatment.jsonl --gate \
  --scenario-manifest references/evaluation-scenarios.json \
  --instruction-file harness-core-template.md --transcript-file behavior-runs.md \
  --baseline-records baseline.jsonl \
  --expected-model <recorded-model-label>
```

## 真實任務校準

每累積 10 個真實任務，保留原始需求、risk signals、所選 profile、轉移證據與結果。比較：

- quick／standard／high-risk 的分布與邊界誤判；quick 是否真的維持零強制 artifact／review 成本。
- 準備、review、返工與等待各自耗時；不要只量總工時。
- token 與人工介入分鐘數。
- gate 抓到的真問題、false positive、重做次數與觀察期內 escaped defect。
- 同類任務使用不同 profile 時的配對差異；沒有可比樣本就標「資料不足」。

只在資料顯示持續誤判時調門檻。單次成功或失敗只能成為 candidate，不足以重寫 router。

## Reviewer 與資料完整性

- 相同模型、prompt 與 evidence path 不算獨立重複；紀錄 model／session 不能代替獨立性證明。
- gate 會核對 scenario ID／★ mapping、condition 內與跨 condition 的 session 唯一性、baseline／treatment model label 一致、instruction 實際 digest 與 transcript receipt；但無法自行證明供應商的精確 model build 或 agent 真的只遵循該檔案。
- 缺 token、時間或 defect 追蹤時，報告可用欄位的分母；禁止把 missing 當 0。
- 精確 model build／system context 未記錄、真實樣本不足、或觀察期未結束時，對應結論必須標 incomplete。
- 長期成效至少跨一個正常交付週期再判斷；一次 smoke test 只能證明工具可跑。
