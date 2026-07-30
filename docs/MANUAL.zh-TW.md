<!-- 語言：**繁體中文** · [English](./MANUAL.md) -->

# fables — 使用手冊

實務用法。假設你已跑過 `./install.sh`（見 [README](../README.zh-TW.md)）。

---

## 1. skill 如何觸發：自動觸發 vs. 明確 `/名稱`

每個 skill 是一個資料夾，內含 `SKILL.md`，其 YAML frontmatter 有 `name` 與 `description`。兩種啟動方式：

**自動觸發（預設路徑）。** agent 會讀取每個已安裝 skill 的 `description`，在你的需求吻合時載入對應的那個。`description` 是寫成**觸發器**、不是摘要——它列出應該把 skill 拉進來的情境、症狀、錯誤字串、工具名（這是 [`_meta/style-contract.md`](../_meta/style-contract.md) 的硬規則：`description` 必須以「Use when…」開頭，且**禁止**摘要工作流程，因為摘要會誘使模型抄捷徑不讀正文）。例如：你提到一個 release-only 的 Android crash，`android-dev-playbook` 就會載入，因為它的 `description` 點名了「release-only crashes, ClassNotFoundException after minify」。

**明確 `/名稱`。** 直接打 `/android-dev-playbook`、`/harness-writing`、`/thinking-kernel` 等。當你已經知道要哪份手冊、不想依賴觸發匹配時用這個。安裝名就是 README 元件表裡那些（例如 `android/` 資料夾安裝成 `android-dev-playbook`）。

原則：domain 工作交給自動觸發；`/harness-writing`、`/feature-flow`、`/thinking-kernel` 明確呼叫，因為那是你刻意在做的決策。

---

## 2. 用 `harness-writing` 生成專案 harness

`harness-writing` 產出的是某一個 repo 專屬的 orchestration kernel。Always-on kernel 只保留必要路由與不變量，standard／high-risk 細節按需載入。Harness 決定風險、必要狀態與轉移證據；profile 決定走哪些狀態；adapter 描述環境能力；domain skill 決定狀態內怎麼做。

### 階段 1 — 探勘（唯讀，杜絕杜撰）
agent 盤點 repo、CI、公開介面、schema、正式資源與 release 路徑；先判斷副作用，再實跑安全的 `build`／`test`／`lint` 並記基線。接著盤點能力而非產品名：能否隔離寫入、跑 shell／測試、啟動 fresh reviewer、保存 artifact、取得另一模型家族。查無就寫「無」或「未確認」。

> 鐵律：**沒實跑過的機械檢查指令不得寫入 harness。** 接了一條跑不動指令的閘門，等於形同虛設。

### 階段 2 — 生成 Kernel／Profiles／Adapters
agent 讀完整 [`harness-core-template.md`](../harness-writing/harness-core-template.md)，填入 risk router、capability adapter、基線與安全命令。high-risk 由絕對條件升級；quick 必須同時滿足可安全 rollback、無 public/security/正式資源／外部副作用、無昂貴歧義、且可低成本機械驗證；其餘走 standard，不做數字加總。PASS 必須附 claim→evidence，但 quick 預設只在最終回覆附證據，不建立 repository artifact。

### 階段 3 — 初始契約
契約用 `candidate → active → hardened → deprecated` 管理。既有明文規則可 active；從程式碼推論的慣例只能 candidate。只有使用者糾正、再次觀察、incident／escaped defect、未文件化的重複限制或推翻既有契約的證據才建立 candidate；沒有事件不建空檔。再次觀察、使用者裁決或事故證據才升 active；真正落入 lint／CI／hook／test／schema 才 hardened。

### 階段 4 — 接線（沒接就不會被用）
專案規範只接到 Harness 這一個 orchestration 入口；`feature-flow` 等 process skill 是 profile／state strategy，不建立第二套流程。需要持久化的產出統一放 `docs/plans/<slug>/`，契約索引放 `docs/contracts/README.md`；quick 預設無 repository artifact。

### 階段 5 — 冒煙測試
用 quick、standard、high-risk 各一個情境冒煙路由，確認 quick 零強制落檔／review、standard 條件式 semantic review、high-risk 完整 evidence 與對實際風險面的 adversarial review。reviewer 從固定 bundle 起步，但可基於明確風險理由擴張唯讀探索並記錄範圍。

### 階段 6 — 行為與成效評估
依 [`evaluation-protocol.md`](../harness-writing/references/evaluation-protocol.md) 用 fresh session 做 baseline／treatment，並用 `scripts/evaluate_runs.py` 驗證紀錄。每 10 個真實任務校準一次路由，同時量時間、token、人工介入、抓錯、false positive、返工與 escaped defect；工具能跑不等於流程已被證明有效。

---

## 3. 用 `thinking-kernel` 長出新領域的手冊

當沒有手冊覆蓋你的領域，別憑感覺——呼叫 `/thinking-kernel`，跑那七個動作（[`thinking-kernel/SKILL.md`](../thinking-kernel/SKILL.md)）。成文流程：

0. **入場預習。** 派 research agent 收集該領域已知的坑與慣例（官方 pitfalls、事故案例、release 檢查清單）。這是動作 1–3 的原料，不替代它們。
1. **先跑動作 1（證據力分級）** → 列出環境差異軸 → 得到該領域的「release 必查清單」雛形。
2. **次跑動作 5（生命週期／所有權）** → 列出每種資源與狀態 → 得到架構判準雛形。
3. **動作 3（可裁決性）掃一遍** → 把每句領域格言（「保持簡單」「注意效能」）過測試，用數字門檻／次數／明確訊號重寫不可裁決的那些。
4. 產出的每條判準，用**動作 2** 配一條失敗情境、用**動作 4** 問能否機器強制（沿階梯往上搬：型別/schema > 編譯器 > lint/CI > 文件 > 口頭）。
5. 依 [`_meta/style-contract.md`](../_meta/style-contract.md) 格式寫成手冊，**＋每條高風險判準配一題測驗**。跨領域推導示範：[`thinking-kernel/references/derivations.md`](../thinking-kernel/references/derivations.md)。

誠實條款依然約束：多條判準衝突時的權衡*手感*（品味、審美）無法文件化——遇到品味題，明說信心低、給用戶選項，禁止假裝有把握。

---

## 4. 契約生命週期的日常

這在生成的 harness 裡採**事件觸發＋週期維護**（來源：[`harness-writing/harness-core-template.md`](../harness-writing/harness-core-template.md) 的「契約生命週期」章節）：

1. **Candidate** — 新慣例、踩坑、用戶糾正先留 provenance、scope、日期；一次觀察不強制未來任務。
2. **Active** — 再次觀察、使用者明確裁決或事故證據後升格，並附可執行檢查／測驗。
3. **Hardened** — lint／CI／hook／test／schema 真正落地後升格，記錄位置。
4. **Deprecated** — 過時規則保留原因與 replacement ID，不靜默刪除。
5. 沒有觸發事件就不建立 candidate 檔，也不必聲明「沒有候選」；每 10 個真實任務或一個正常交付週期集中複查 candidate、硬化欠帳與失效契約。

每條至少維持以下欄位：

```
- ID／status／規則／scope
- provenance／為什麼／日期
- 檢查方式／測驗
- 強制層級與位置
- 最近複查／deprecated reason／replacement ID
```

---

## 5. 跑 `healthcheck.sh`

在 repo 根目錄：

```sh
./healthcheck.sh                    # 結構健檢
./healthcheck.sh --check-deployed   # 追加：驗生效副本同步（見清單末項）
```

它需要 Python 3 來驗證測驗與 JSON manifest，並印出 `PASS=… WARN=… FAIL=…`。**exit 0 = 無 FAIL；exit 1 = 至少有一個 FAIL。** WARN 不擋但要看。檢查項目（來源：[`healthcheck.sh`](../healthcheck.sh)）：

- **行數上限** — `SKILL.md` ≤150 行，每個 `references/*.md` ≤220（style contract 的硬規則）。
- **frontmatter／章節** — 只有 `name`＋`description`、合法 kebab-case、`Use when...` 觸發條件、domain 必要章節。
- **測驗集** — 每份 domain 手冊 ≥5 題、≥2 題 ★，每題具來源／情境／參考答案／不通過訊號；Harness evaluation manifest 另是題數、最低通過數與 ★ policy 的唯一真相。結構或 policy 不完整直接 FAIL。
- **規則 manifest** — 跨任務高風險規則的 ID、狀態、來源／測驗／強制 reference 可定位。
- **Harness tooling** — 內附 Python renderer／evaluation validator 可被語法解析。
- **英文鏡像** — collection canonical skill／governance Markdown 有對應 `en/` 檔；target repo 本地生成的 `.claude/skills/harness/` 不屬於鏡像集合。
- **簡體字混入** — 逐字核對過的純簡體字集（刻意排除與日文新字體同形的字，因本生態系含日文內容）；`en/` 翻譯目錄跳過。
- **時效** — 任何超過六個月的「查證日期」標註發出 WARN，提示該重驗選型。
- **部署同步（`--check-deployed`，選用）** — 比對 repo 樣板（`governance/`）與你 `~/.claude/` 生效副本的**章節級存在性**：樣板有而生效缺 → WARN；缺樣板 agent 檔 → WARN。生效副本本來就會多出個人內容（自己的教訓記錄、個人 agent、把節名寫得更具體），那不是漂移，所以比對會剝掉章節編號並容許節名更具體；它**不驗章節內文**。生效目錄可用 `FABLES_DEPLOY_ROOT` 覆寫。

任何 skill 改動後跑一次，並執行 `./tests/healthcheck_test.sh`。healthcheck 不會判斷規則語意、測驗鑑別力或 reviewer 是否真的獨立；這些仍需模型回歸測驗與 review。

---

## 6. 用 `test-scenarios` 對新模型做回歸測驗

當你切換或升級驅動 agent 的模型，測驗集會告訴你判斷力有沒有退化。程序（見任一 [`test-scenarios.md`](../android/references/test-scenarios.md) 的開頭說明）：

1. 在待測模型上開一個 **fresh session**——**不要把測驗檔載入那個 session。** 洩題會讓測驗失效。
2. 逐題把*情境原文*貼給模型（情境刻意帶壓力——時間壓力、「直接做」的措辭——因為那正是判斷力崩潰的時候）。
3. 對照參考答案與明確的*不通過訊號*評分。
4. **依各測驗集的 canonical policy 評分。** Harness 的最低通過數與 ★ policy 只讀 [`evaluation-scenarios.json`](../harness-writing/references/evaluation-scenarios.json)；其他 domain 依其測驗集說明。★ 題不通過代表這個模型還不能無人監督地接手該領域。

`healthcheck.sh` 強制題目結構與 manifest reference 完整性，但不能證明自然語言規則與測驗真的語意對齊；修改判準時仍必須由 reviewer 核對來源與失敗訊號。

---

## 7. 採用治理層（Adopting the governance layer）

手冊給你的 agent 在*任務內*的判斷力；[`governance/`](../governance/) 治的是 agent *跨任務*的行為——優先序裁決、每 session 注入的 rubric、維護協議、現成 agent、離線回歸測驗。**`install.sh` 刻意完全不碰這一層**——合併進你的全域 CLAUDE.md 太侵入、不能自動化，手動合併才安全。一件一件採用：

1. **把 `CLAUDE.md.template` 合併進你自己的 `~/.claude/CLAUDE.md`。** **不要**整檔覆蓋。打開 [`governance/CLAUDE.md.template`](../governance/CLAUDE.md.template)，保留你既有的個人條款，挑你要的節搬過去：三層指令優先序、skill 使用分流、六條行為紅線、工具偏好表。把 `{{你的語言}}` 換成你的實際語言，並把每個路徑對齊你安裝其他部分的位置。

2. **把 rules 放到對的地方。**
   - [`governance/rules/judgment.md`](../governance/rules/judgment.md) → `~/.claude/rules/judgment.md`。`~/.claude/rules/*.md` 底下的東西**每 session 全量自動注入**，所以這個目錄只放 judgment.md——那份你想要隨時在場的 rubric。
   - [`governance/rules-ondemand/maintenance.md`](../governance/rules-ondemand/maintenance.md) → `~/.claude/rules-ondemand/`。按需讀（要動規則體系本身時），不自動注入。

3. **安裝 agent。** 把 [`governance/agents/*.md`](../governance/agents/) 複製到 `~/.claude/agents/`。每個都是自足的 subagent 定義，帶收斂的 `tools` 白名單與 `model` 檔位——reviewer 雙人組（`code-reviewer` + `system-architect`）設計成兩道交叉驗證。不要的可跳過或改；它們之間沒有交叉相依。

4. **開始養 `golden-examples`。** [`governance/skills/golden-examples/SKILL.md`](../governance/skills/golden-examples/) 是**骨架**——§1–4 刻意留白。裝到 `~/.claude/skills/golden-examples/`，然後每次使用者做品味裁決（改你的文案、否掉某設計、糾正 commit 訊息），依它 §5 收錄規則追加一條「修改前／修改後／判斷點」判例。價值全在*你自己*的真實裁決；別用編造的樣本墊底。

5. **建你自己的離線測驗集。** 讀 [`governance/OFFLINE-TESTSET.md`](../governance/OFFLINE-TESTSET.md) 了解機制，再在 `~/.claude/rules-offline/`（一個永不進一般 session context 的層）建你的測驗檔。每題都引一條它捍衛的規則；★ 高風險題零容忍。在 fresh session 跑——**不要把該檔載入那個 session**——換模型前後各跑一次，只把日期＋模型＋分數記進 maintenance 教訓記錄。

---

## 常見問題

**支援哪些 agent？**
Claude Code 與 Codex。`./install.sh` 預設同時安裝——`~/.claude/skills/` 給 Claude Code，`~/.agents/skills/` 給 Codex（`--target both` 時 symlink 指向 Claude 那份，`--target codex` 時實體複製）。skills 依 `description` 自動觸發，或用 `/名稱` 執行。

**可以只用一份手冊嗎？**
可以——skills 彼此獨立。全裝，只有相關的那份會觸發；或自己把單一資料夾（如 `android/`）複製到 `~/.claude/skills/android-dev-playbook/`。domain 手冊之間沒有交叉相依；`thinking-kernel` 與 `harness-writing` 只有在你*撰寫*新內容時才會參照 `_meta/style-contract.md`。

**如何客製？**
直接改 `SKILL.md` / `references/*.md`，再跑 regression tests 與 healthcheck。新觀察先進 candidate；升 active 時補可執行測驗，高風險跨任務規則同步更新 manifest。生成的專案 Harness 以 `docs/contracts/` 為契約擴充面、`docs/plans/<slug>/` 為唯一流程產出。

**英文還是繁中？**
繁體中文為正典。`./install.sh --lang en` 會安裝 [`en/`](../en/) 下有的英文鏡像，沒有的退回正典檔。歡迎翻譯；請對齊 [`_meta/style-contract.md`](../_meta/style-contract.md) 的結構與可裁決性標準。
