# Harness v2 實證與校準稽核

**日期：** 2026-07-13
**範圍：** `/Volumes/HIKSEMI/projects/fables`；唯讀分析既有 commit 與 artifact，不外推到其他 repo。

## 結論

風險路由在本 repo 的 9 筆歷史任務上沒有出現「檔案多就必然 high-risk」的矛盾；回推分布為 quick 5、standard 3、high-risk 1。這支持保留目前門檻，但樣本只有 9/10，且 commit diff 缺少原始需求與當時風險判斷，因此只能算初步校準，不足以宣告門檻已被實證證明。

## 歷史任務回推

證據來源：`git log --reverse`、逐 commit `git show --numstat`／`--name-only`。profile 是依現存 diff 與 commit subject 回推，不代表當時真的走過 Harness。

| Commit | 檔案數 | 回推 profile | 主要訊號與理由 |
|---|---:|---|---|
| `c7906c8` | 121 | high-risk | 初始 release；release 是絕對升級條件，且同時建立 install 與公開 skill 契約。 |
| `4c211eb` | 2 | quick | README 文案，可完整 rollback，沒有外部副作用或公開資料格式。 |
| `8633389` | 4 | quick | 圖像與 README；主要限制是視覺結果需人工 read-back，風險分數 1。 |
| `980139c` | 30 | standard | 新增跨任務 governance／agents，共用行為契約 +2，語意驗證受限 +1。 |
| `0255399` | 3 | quick | 已決定的公開 identity 文字替換，diff 可逆且容易 read-back。 |
| `d906b8a` | 140 | quick | 140 檔但為一致 banner 的機械同步；可 rollback、可全量搜尋驗證。 |
| `fa7c0e2` | 8 | standard | 新增公開 skill 並接 install mapping +2，美感判準依賴人工驗證 +1。 |
| `ac42608` | 5 | quick | 英文鏡像同步；可逆，主要證據為結構／語意 read-back。 |
| `5a096a5` | 4 | standard | 修改 Harness 公開流程契約 +2，缺獨立 fresh-session 行為證據 +1。 |

邊界觀察：`d906b8a` 證明 140 檔仍可能是 quick；相反地，單檔 migration 仍由絕對條件升 high-risk。這兩者正是「檔案數只作輔助訊號」要保護的差異。

## 契約生命週期稽核

- 此 framework repo 沒有 generated target-project `docs/contracts/README.md`；因此無法用真實專案契約驗證 candidate 升 active、deprecated 或修剪流程。
- `_meta/rules-manifest.json` 有 10 條 collection registry：5 active、5 hardened。此計數由 `jq -r '.rules | group_by(.status)[] | "\(.[0].status) \(length)"' _meta/rules-manifest.json` 產生；五條 hardened 都指向實際 validator／`healthcheck.sh`／regression test，active 只由 offline scenario 約束，沒有冒充 hardened。
- manifest 目前沒有 candidate 或 deprecated。這不違反 schema，但代表生命週期的升格／退場路徑尚未被真實案例走過。

## Evidence／review 稽核

- 稽核開始時，`docs/plans/` 沒有實際 `evidence.md`／`review.md`，只有 artifact template；因此過去沒有可抽查的 reviewer PASS 紀錄。
- 本次新增的 `evidence.md` 會記錄可重跑命令與結果，但 reviewer 獨立性仍標為受限；主 agent 的第二次自審不計獨立 review。
- 行為輸出已有 fresh adjudicator；真實任務的 reviewer PASS／false positive 仍沒有歷史資料可抽查。

## Fresh-session 行為結果

- Baseline：7/7。
- 具 instruction path／實算 digest／transcript receipt 的 treatment：7/7，★ 零失敗，evaluation gate exit 0。
- 首輪 treatment 曾被已安裝舊模板污染，T2 重現 file-count router；改以絕對路徑＋SHA-256 後 T1–T7 全數通過。此事故已硬化為 validator 必填欄位與 `HAR-004`。
- 因 baseline 也是 7/7，本輪不能證明 treatment effect；只證明新版在受控來源下通過本輪絕對門檻。
- 執行環境沒有提供精確 model build 或完整 system context；自訂 `inherited-collaboration-agent` label 不能替代這些 provenance，所以 fixed-model 可重現性仍為 INCOMPLETE。

## 尚未取得的實證

| 項目 | 現況 | 完成條件 |
|---|---|---|
| 歷史任務校準 | 9/10 | 新增一筆已完成的真實歷史任務，再依同一 rubric 重算。 |
| 獨立 consumer adapter | fables 自我套用 1 個 target copy 已通過；外部 consumer 0 個 | 在另一個使用者指定 repo 探勘並實跑其安全命令後生成。 |
| 長期成效 | 尚無 observation window | 跨正常交付週期記錄時間、token、人工分鐘、抓錯、false positive、返工與 escaped defect。 |

工具與協定已建立在 `harness-writing/scripts/` 與 `references/evaluation-protocol.md`；它們讓後續資料可驗證，但不把缺少的資料補成 0 或 PASS。
