# Harness v2 Review

## Scope

稽核目前所有 Harness v2 uncommitted changes：Harness／feature-flow／governance 文件、manifest、healthcheck、renderer、evaluation validator、regression tests 與使用文件。沒有 commit、push、deploy 或修改其他 repo。

## Reviewer capability

- executable：main agent 親跑本地命令與隔離 fixture。
- semantic：獨立 collaboration reviewer 檢查 claim／evidence 對應、缺值語意與文件宣稱。
- adversarial：另一個獨立 collaboration reviewer 針對灌分、偽造 scenario、來源污染與 validator fail-open 建立反例。
- independence：reviewer 為同一 agent family，不能視為跨模型獨立；行為測驗每題使用 fresh session，並由未參與作答的 `behavior_adjudicator` 裁決。

## Audit findings

| Severity | Finding | Fix | Evidence |
|---|---|---|---|
| HIGH | treatment gate 可混入 baseline、重複同一題，或讓 baseline／treatment 重用 session／使用不同 model label。 | gate 強制 `skill_loaded=true`、每題恰好一筆、兩個 condition model label 相同且 session 集合互斥。 | 精確錯誤分支的 RED→GREEN regressions。 |
| MEDIUM | ★ 與 mixed-condition 的 negative fixtures 因欄位自相矛盾而在 schema validation 提前失敗，未命中宣稱的 gate。 | fixture 先改成有效 FAIL／baseline record，再以錯誤訊息斷言精確 gate branch。 | 首輪 24/25 暴露錯誤分支；修正後納入最終 tooling suite。 |
| MEDIUM | scenario／★、重複題與 transcript negative cases 只命中較早的相鄰分支。 | 分拆 canonical star drift、三筆 duplicate record、缺 heading 與 heading 存在但缺 `HASH OK` fixtures，逐一斷言錯誤訊息。 | 最終 tooling suite 覆蓋各精確分支。 |
| CRITICAL | 任意 `X1`–`X7`、錯誤 ★ mapping、假 hash／不存在 path 仍可讓 gate exit 0。 | 新增 canonical scenario manifest；gate 實算 instruction digest、核對 resolved path 與逐 session transcript receipt。 | fabricated scenario、star drift、digest 與 receipt 的 negative regressions。 |
| HIGH | `escaped_defect_count` 在完全無觀察值時回報 0，讓 missing 看似已觀測。 | 聚合器在分母為 0 時輸出 `null`，PASS／FAIL failure signal 也強制一致。 | null aggregation 與 failure-signal regressions。 |
| MEDIUM | 新增 Python tooling 後，collection healthcheck 不會阻擋語法錯誤。 | healthcheck 用 `ast.parse` fail closed，加入破壞 fixture。 | healthcheck regression 覆蓋 Python syntax failure。 |
| MEDIUM | renderer 使用 `zip(strict=True)`，把無必要的最低 runtime 提高到 Python 3.10。 | 改為普通 `zip`；輸出長度由固定三個 artifact 保證。 | Python parse 與中英文 render smoke 均通過。 |
| HIGH | fables target 生成 `.claude/skills/harness/` 後，healthcheck 誤要求 `en/.claude/` 鏡像，造成實際 adapter smoke 失敗。 | mirror parity 排除 project-local `.claude/`，保留其他適用檢查並加 regression。 | durable positive／corrupted-negative target smoke scripts。 |

未發現 secret、shell injection、任意目標路徑展開或默默覆寫；renderer 只寫三個固定相對路徑，任何目標檔已存在都在寫入前拒絕。

## Scope and artifact audit

- 所有新共用 Markdown 均有英文鏡像；scripts 為語言中立並隨 English overlay 保留。
- 新 hardened rules `STYLE-004`／`HAR-004` 同時具有來源、regression markers 與實際 enforcement path；manifest 路徑與 markers 由 healthcheck 驗證。
- 文件明確區分 tooling smoke、fresh-session 絕對 gate、精確 model provenance、相對 treatment effect、target-repo 與長期成效。
- `evaluation-audit.md` 的 9 筆歷史分類是回推，不冒充當時真的執行 Harness。

## Verdict

Repository 內可機械閉環的改動：PASS。最終重跑為 tooling 29/29、healthcheck regression 10/10、repository 335/0/0、target positive／corrupted smoke 2/2；diff、Bash、ShellCheck、JSON 與 Python AST 均 exit 0。獨立 semantic／adversarial focused re-review 皆無 OPEN。
受控來源的 fresh-session 絕對 gate 已通過；精確 model build／system context provenance 為 INCOMPLETE，相對 baseline improvement 未證明。第二個 consumer repo、第 10 筆歷史任務與長期成效仍為 INCOMPLETE／REJECT。
