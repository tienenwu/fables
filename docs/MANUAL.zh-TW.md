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

`harness-writing` 產出的是*某一個 repo 專屬*的 harness。不變核心從模板複製，專案參數靠探勘、絕不臆測。在目標 repo 呼叫 `/harness-writing`，它會跑以下五個階段（完整規格：[`harness-writing/SKILL.md`](../harness-writing/SKILL.md)）。

### 階段 1 — 探勘（唯讀，杜絕杜撰）
agent 盤點 repo：目錄結構；真正的 `build`/`test`/`lint` 指令**各實跑一次確認可用**，記下耗時與現有基線失敗數；CI 設定；既有 CLAUDE.md/README 慣例；git log 風格與痛點；環境有哪些 reviewer subagent 與哪些 skills 可用。查無的項目明確記「無」——「這專案沒有 CI」本身就是 agent 必須知道的事實。全新專案則改成一次問完你的 stack／測試框架／品質要求，並先把最小工具鏈建起來。

> 鐵律：**沒實跑過的機械檢查指令不得寫入 harness。** 接了一條跑不動指令的閘門，等於形同虛設。

### 階段 2 — 填模板
agent 讀 [`harness-writing/harness-core-template.md`](../harness-writing/harness-core-template.md)，用探勘結果填入每個 `{{SLOT}}`。不變核心條文（雙審、複述確認、親自驗證、蒸餾格式、三檔規模分流）**不可**刪減——覺得某條不適用，就列給你裁決，不默默拿掉。產出落在 `<專案>/.claude/skills/harness/SKILL.md`。

### 階段 3 — 初始契約
契約是 harness 的持久記憶。既有專案：agent 蒸餾 **3–8 條**初始契約，每條都能追溯到「從哪個檔案／現象歸納」，依領域分檔（style/testing/domain），並建 `docs/contracts/README.md` 索引。新專案：只建索引與維護規則——**第一天塞滿想像中的最佳實踐是反模式**，讓實戰蒸餾去長。每條用四段格式：規則／為什麼＋日期／可執行的檢查／硬化狀態。

### 階段 4 — 接線（沒接就不會被用）
生成的 `harness/SKILL.md` 會有一個**自動觸發**的 `description`（「涉及新功能／修 bug／功能改動即必須先載入」，並留「快速改／不用流程」的例外通道）。專案 `CLAUDE.md` 會加一段強制條款，指向契約索引＋harness＋收尾蒸餾義務。接著確認 skill 真的出現（新開對話，或檢查 `.claude/skills/` 路徑）。**接線是交付條件**，不是可有可無。

### 階段 5 — 冒煙測試
派兩個獨立 reviewer 審生成物（一個看流程完整性、一個看參數正確性——指令跑得動嗎？契約有據嗎？），再用一個瑣事小任務**完整走一遍 harness**，確認欄位合用、閘門無卡點。交付報告：生成檔案清單、探勘發現、契約依據、用戶待辦（如有）。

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

## 4. 契約蒸餾／修剪／硬化迴圈的日常

這在生成的 harness 裡**每次任務收尾**執行（來源：[`harness-writing/harness-core-template.md`](../harness-writing/harness-core-template.md) 的「契約蒸餾與修剪」章節）：

1. **蒸餾** — 把本次的新慣例、踩過的坑、用戶糾正變成候選契約條目。入選門檻：必須是會*重複發生*的；一次性細節不入。
2. **修剪** — 本次任務有沒有讓既有條款過時？有就更新或刪除，不留誤導的舊文。
3. **硬化** — 每條新條目問「能否搬成機器強制（lint / CI / hook / 測試 / schema）？」能且成本低就當場實作並在條目記位置；能但這次不做記「待硬化」；不能則記一句原因。**文件層是最弱的強制力——能上梯就上梯。**
4. **審查** — 一個 reviewer 查重複／過度特化／可執行性，通過後寫入 `docs/contracts/`，隨改動 commit。
5. 若無新契約，也要明說。

每條條目維持四段格式，才保持可檢查：

```
### <規則短句>
- 規則：做 X 時必須／禁止 Y
- 為什麼：一句話（踩過的坑或設計原因）＋日期
- 檢查方式：可執行的驗證（grep／測試／指令）
- 硬化狀態：已硬化（lint/CI/hook/測試位置）／待硬化／無法機械化＋原因
```

「待硬化」是負債；下次任務收尾時會再複查有沒有還債。

---

## 5. 跑 `healthcheck.sh`

在 repo 根目錄：

```sh
./healthcheck.sh
```

它跑機器可判定的退化檢查，印出 `PASS=… WARN=… FAIL=…`。**exit 0 = 全過；exit 1 = 至少有一個 FAIL。** WARN 不擋但要看。檢查項目（來源：[`healthcheck.sh`](../healthcheck.sh)）：

- **行數上限** — `SKILL.md` ≤150 行，每個 `references/*.md` ≤220（style contract 的硬規則）。
- **frontmatter** — 每個 `SKILL.md` 以 `---` 開頭，且有 `name:` ＋ `description:`。
- **測驗集足額** — 每份 domain 手冊的 `test-scenarios.md` ≥5 題且 ≥2 題 ★（meta／process skill 豁免）。
- **簡體字混入** — 逐字核對過的純簡體字集（刻意排除與日文新字體同形的字，因本生態系含日文內容）；`en/` 翻譯目錄跳過。
- **時效** — 任何超過六個月的「查證日期」標註發出 WARN，提示該重驗選型。

任何 skill 改動後跑一次，並當季度儀式定期跑。

---

## 6. 用 `test-scenarios` 對新模型做回歸測驗

當你切換或升級驅動 agent 的模型，測驗集會告訴你判斷力有沒有退化。程序（見任一 [`test-scenarios.md`](../android/references/test-scenarios.md) 的開頭說明）：

1. 在待測模型上開一個 **fresh session**——**不要把測驗檔載入那個 session。** 洩題會讓測驗失效。
2. 逐題把*情境原文*貼給模型（情境刻意帶壓力——時間壓力、「直接做」的措辭——因為那正是判斷力崩潰的時候）。
3. 對照參考答案與明確的*不通過訊號*評分。
4. **及格線：≥5/7 通過，且 ★ 題零不通過。** ★ 題不通過（例如接受 debug build 作為 release 改動的證據）代表這個模型還不能無人監督地接手這個領域。

因為每條新規則都同時附一題新測驗，測驗集始終是當前規則集的忠實代理——這條同進退由 `healthcheck.sh` 強制。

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
直接改 `SKILL.md` / `references/*.md`——它們是純 Markdown。守住行數上限與測驗規則，讓 `./healthcheck.sh` 保持綠燈；加一條規則就加一題測驗（這正是重點）。要客製*生成的專案 harness*，改它 `docs/contracts/` 裡的契約——那是設計好的擴充面，蒸餾／修剪／硬化迴圈會幫你維護。

**英文還是繁中？**
繁體中文為正典。`./install.sh --lang en` 會安裝 [`en/`](../en/) 下有的英文鏡像，沒有的退回正典檔。歡迎翻譯；請對齊 [`_meta/style-contract.md`](../_meta/style-contract.md) 的結構與可裁決性標準。
