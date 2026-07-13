# Harness v2 Evidence-Driven Implementation Plan

**Status:** 機械基礎完成；repository 內可執行的評估 tooling 已完成，外部／長期實證仍在累積。

**Goal:** 將現有 Harness 收斂為單一、風險驅動、以 claim→evidence 為閘門核心的流程，並讓 repository 健檢能誠實驗證文件宣稱。

**Architecture:** Harness 保留唯一狀態機；`feature-flow` 改為 high-risk-feature profile，而非第二套流程。核心新增 risk router、使用者注意力預算、證據帳本、契約生命週期與 capability-based reviewer；`healthcheck.sh` 以 regression tests 驗證 skill 結構、測驗完整性、規則 manifest 與中英文鏡像。

**Tech Stack:** Markdown skills、Bash、JSON manifest、Python 3（僅用於 JSON／文字結構驗證）。

---

## 驗收條件

- [x] Harness 以風險訊號而非檔案數作主要分流，並保留絕對升級條件。
- [x] 每個閘門 verdict 都必須以 claim→evidence 格式落檔；PASS 不能只靠 reviewer 自述。
- [x] 契約具有 `candidate → active → hardened → deprecated` 生命週期與升格條件。
- [x] reviewer 依 semantic／executable／adversarial 能力分工，高風險才啟用第三視角。
- [x] `feature-flow` 明確成為 Harness profile，產出統一落在 `docs/plans/<slug>/`。
- [x] 規則 manifest 可被機械驗證：ID 唯一、來源／測驗／硬化位置存在、marker 可定位、狀態合法。
- [x] `healthcheck.sh` 對 description、domain 章節、測驗三段格式、題數、manifest、鏡像漂移執行阻擋式檢查。
- [x] 文件不再宣稱 healthcheck 能驗證它實際沒有驗證的「所有規則一對一同進退」。
- [x] 中文正典與英文鏡像同步；`./tests/healthcheck_test.sh` 與 `./healthcheck.sh` 均 exit 0。

## Task 1：先固定 healthcheck 的失敗行為

**Files:**

- Create: `tests/healthcheck_test.sh`

1. 建立隔離 fixture，從當前 workspace 複製內容但排除 `.git` 與暫存。
2. 加入「description 不以 Use when 開頭」案例，預期 healthcheck exit 1。
3. 加入「test scenario 缺參考答案」案例，預期 exit 1。
4. 加入「題數不足」案例，預期 exit 1 而非 WARN。
5. 加入「manifest marker 不存在」案例，預期 exit 1。
6. 加入「英文鏡像缺檔」案例，預期 exit 1。
7. 先執行並確認測試因既有 healthcheck 沒有上述能力而失敗。

## Task 2：實作規則 manifest 與 healthcheck

**Files:**

- Create: `_meta/rules-manifest.json`
- Modify: `healthcheck.sh`
- Modify: `_meta/style-contract.md`
- Modify: `en/_meta/style-contract.md`

1. 建立跨任務高風險規則 registry；不假裝涵蓋每條 domain 判準。
2. 用 Python 驗證 JSON schema、ID、狀態、path、marker 與 enforcement location。
3. 將測驗不足由 WARN 改為 FAIL，並驗證每題三段格式與來源標記。
4. 驗證 root skill frontmatter 只有 `name`／`description`、name 合法、description 是觸發條件。
5. 驗證 domain SKILL 的必要章節與中英文鏡像路徑。
6. 重跑 regression tests，確認轉綠。

## Task 3：重構 Harness kernel 與生成流程

**Files:**

- Modify: `harness-writing/SKILL.md`
- Modify: `harness-writing/harness-core-template.md`
- Modify: `en/harness-writing/SKILL.md`
- Modify: `en/harness-writing/harness-core-template.md`

1. 將 Kernel／Profiles／Adapters／Contracts／Playbooks 的分層寫入模板。
2. 以五個風險訊號與絕對升級條件取代檔案數主路由。
3. 新增 quick／standard／high-risk profile。
4. 新增 claim→evidence verdict schema與最小證據類型。
5. 新增契約生命週期、candidate 升格條件與 deprecated 規則。
6. 新增使用者注意力預算與同步確認條件。
7. 把 reviewer 改成 capability-based 分工，並保留無 subagent 環境的安全退化路徑。
8. 更新 generator 探勘、接線與冒煙驗收要求。

## Task 4：收斂 feature-flow

**Files:**

- Modify: `feature-flow/SKILL.md`
- Modify: `feature-flow/references/artifact-templates.md`
- Modify: `feature-flow/references/lessons.md`
- Modify: `en/feature-flow/SKILL.md`
- Modify: `en/feature-flow/references/artifact-templates.md`
- Modify: `en/feature-flow/references/lessons.md`

1. 修正 frontmatter 為純觸發條件並移除額外 metadata。
2. 明定有 Harness 時由 Harness 路由；本 skill 只提供 high-risk-feature profile。
3. 統一產出至 `docs/plans/<slug>/`，避免 `specs/changes` 與 `docs/plans` 雙真相。
4. 在模板加入 risk assessment、claim→evidence、偏離記錄與 contract candidates。

## Task 5：同步治理與使用文件

**Files:**

- Modify: `governance/rules/judgment.md`
- Modify: `governance/rules-ondemand/maintenance.md`
- Modify: `governance/CLAUDE.md.template`
- Modify: 對應 `en/governance/` 鏡像
- Modify: `README.zh-TW.md`, `README.md`
- Modify: `docs/MANUAL.zh-TW.md`, `docs/MANUAL.md`

1. 加入使用者注意力預算與風險式分流。
2. 將規則維護改成 candidate／active／hardened／deprecated。
3. 修正文案中的 healthcheck 過度宣稱、鏡像數字與 domain 數漂移。
4. 文件說清楚 registry 只追蹤跨任務高風險規則；domain 測驗仍由各 skill test scenarios 負責。

## Task 6：全量驗證

1. 執行 `bash -n healthcheck.sh tests/healthcheck_test.sh`。
2. 執行 `./tests/healthcheck_test.sh`，預期全部案例 PASS。
3. 執行 `./healthcheck.sh`，預期 `FAIL=0`。
4. 比對正典／英文鏡像路徑與主要章節。
5. 檢查 `git diff --check`、`git status --short` 與 diff 範圍；不 commit、不 push。

## Task 7：評估與真實校準

- [x] 建立安全 renderer，從已驗證 config 產生三個 canonical Harness artifact，拒絕缺欄位、殘留 slot 與覆寫。
- [x] 建立 JSONL evaluation validator／summary／gate，涵蓋時間、token、人工介入、抓錯、false positive、返工與 escaped defect，並驗證 baseline／treatment 的 model label 一致與 session 互斥。
- [x] 建立 baseline／treatment fresh-session 協定，明定 5/7 且 ★ 零失敗。
- [x] 稽核本 repo 全部 9 筆歷史 commit，校準 quick／standard／high-risk 邊界。
- [ ] 累積第 10 筆歷史任務後重跑校準；目前只有 9 筆，不以 current uncommitted work 冒充 historical sample。
- [x] 以各題獨立 fresh session 跑完 7 題 baseline／treatment；具來源 fingerprint 與 transcript receipt 的 treatment 7/7、★ 零失敗，baseline 亦為 7/7，故只證明本輪絕對 gate、未證明相對提升。
- [ ] 取得並固定精確 model build 與 system context 後重跑；目前工具只提供繼承的 agent label，不能宣稱 fixed-model 可重現實驗。
- [x] 以目前 fables 作為實際 target，在隔離 repository copy 生成並 smoke-test adapter；生成後 target healthcheck `PASS=341 WARN=0 FAIL=0`。
- [ ] 在第二個獨立 consumer repo 驗證跨專案通用性；目前只有 framework repo 自我套用證據。
- [ ] 跨正常交付週期累積長期成效資料；tooling 完成不等於已有成效結論。
