<!-- 語言：**繁體中文** · [English](./README.md) -->

# fables

**一套會自我演化的 harness 框架，把「判斷力」——而非知識——蒸餾成可轉移、可測驗的規則，交給 coding agent 遵循。**

fables 由 Claude Fable 5（Anthropic 前沿的 Mythos 級模型）在其服役的最後幾天寫成。目的很窄、很明確：在這個模型退場之前，把它從真實生產工作裡學到的東西，變成一個較小或後繼模型真的跟得上的規則。

fable（寓言）是一則承載寓意的故事。本 repo 裡的每個檔案，都是一則從真實生產工作蒸餾出的教訓——一次 debug 全綠、上架卻炸掉的 release；一顆永遠停不下來的 spinner；一次拖垮部署窗口的 migration。故事被丟掉，寓意被留下，並改寫到「沒經歷過那場事故的模型也能照著判斷」為止。

> 前提寫在 [`_meta/style-contract.md`](./_meta/style-contract.md) 裡，白紙黑字：**弱模型缺的不是知識，是判斷力。** 所以這個 repo 沒有 API 教學，只有決策樹、可裁決的判準、❌/✅ 正反例、紅線、失敗訊號、上線必查清單——是「一個決策的形狀」，不是「一個事實的背誦」。

---

## 這套東西不一樣在哪

### 判斷力優先於知識

翻開任何一份手冊，你不會看到「`useState` 怎麼用」或「Retrofit 的 API」。你會看到寫成**可裁決**的規則——每句含糊的格言都被改寫到「拿一個具體情境就能判出 A 或 B」為止。強制這件事的契約是 [`_meta/style-contract.md`](./_meta/style-contract.md)；紀律則體現在每個檔案裡：

- **可裁決判準。** ❌「保持元件簡潔」→ ✅「同一結構第 3 次重複、需要獨立測試、或有自有狀態才抽；第 2 次先忍住」（見 [`frontend-web/`](./frontend-web/)、[`thinking-kernel/SKILL.md`](./thinking-kernel/SKILL.md) 動作 3）。
- **紅線。** 做了就算失敗的事，每條附一句「為什麼」——例如*禁止只用 debug build 驗證後就宣告 release 相關改動完成*（[`android/SKILL.md`](./android/SKILL.md)）。
- **失敗訊號。** 徵兆 → 該退回哪個決策點，讓 agent 停止在死路上重試（每份 domain `SKILL.md` 都有「失敗訊號」表）。
- **上線必查清單**，聚焦「debug 驗不出、release/上線才爆」的陷阱——R8/keep 規則、簽章、環境旗標、migration 順序（[`android/references/release-checklist.md`](./android/references/release-checklist.md)，以及每份手冊的 `references/release-checklist.md`）。

### 規則與測驗同進退

每份 domain 手冊都附一份 [`references/test-scenarios.md`](./android/references/test-scenarios.md)——這是**給模型、不是給程式碼**的回歸測驗。當你切換或升級驅動 agent 的模型，就在一個 fresh session 裡跑這份測驗，量測它的判斷力有沒有退化。每題都是一個真實陷阱，配上腳本化的參考答案與明確的*不通過訊號*；標 ★ 的題目零容忍（見 [`android/references/test-scenarios.md`](./android/references/test-scenarios.md)）。

這條規則是機器強制的：**新增一條規則，一定同時新增一題測驗。** [`healthcheck.sh`](./healthcheck.sh) 會在任何 domain 手冊少於 5 題或少於 2 題 ★ 時讓整個 collection 不通過。

### harness-writing 是產生器，不是流程

[`harness-writing/`](./harness-writing/) 不是塞給你一套固定流程。它會**探勘你的 repo**——實跑你真正的 `build`/`test`/`lint` 指令、記下實際耗時與基線失敗數，**絕不憑空杜撰**——再產出一套專屬於這個專案、契約驅動的開發 harness。不變核心（階段化閘門、獨立雙審、契約即持久記憶）直接來自 [`harness-writing/harness-core-template.md`](./harness-writing/harness-core-template.md) 的模板；專案參數則只來自實際觀察與實跑的結果。

它之所以能與時俱進、不會腐爛，靠的是**蒸餾 → 修剪 → 硬化（HARDEN）回饋邊**（見 [`harness-writing/harness-core-template.md`](./harness-writing/harness-core-template.md) 的「契約蒸餾與修剪」章節）：每個任務收尾時蒸餾出新規則、修剪掉被這次任務弄過時的舊條款，並把每條存活的規則沿**強制力階梯往上推——文件 → lint/CI → hook → 測試/schema**。能被機器強制的規則，就不再是一條你得記得的規則。這就是 harness 隨專案演化、而非逐漸過期的機制。

### thinking-kernel 能長出新手冊

當你進入沒有手冊覆蓋的領域，[`thinking-kernel/SKILL.md`](./thinking-kernel/SKILL.md) 給你**七個與領域無關的推理動作**，能從零*生成*具體判準——證據力分級、失敗情境構造、可裁決性測試、強制力階梯、生命週期／所有權對齊、打地鼠回退、成本不對稱權衡。跨領域的推導示範在 [`thinking-kernel/references/derivations.md`](./thinking-kernel/references/derivations.md)。框架會成長：跑完動作、把結果寫進一份新手冊、補一題對應測驗。

### 它會自我維護

- **機器可判定的退化檢查。** [`healthcheck.sh`](./healthcheck.sh) 強制行數上限（SKILL.md ≤150、references ≤220）、frontmatter 完整性、測驗集足額、時效標註過期偵測，以及**簡體字混入**（本生態系以繁體中文為準且含日文內容，故用逐字核對過的純簡體字集檢查）。exit 0 = 全過，exit 1 = 有 FAIL 待修。
- **成文儀式。** *踩坑即落檔*：任務中踩到的每個坑，收工前都要變成一條規則**加**一題測驗，才准宣告完成。規則與測驗同進退——正是 `healthcheck.sh` 驗證的那條原則。

---

## 元件一覽

| Skill | 類型 | 何時用 | 佐證檔 |
|---|---|---|---|
| `android-dev-playbook` | domain | Kotlin/Compose/Gradle/R8；release crash、ANR、recomposition | [`android/`](./android/) |
| `ios-dev-playbook` | domain | Swift/SwiftUI/Concurrency；MainActor、dSYM、App Store 審查 | [`ios/`](./ios/) |
| `flutter-dev-playbook` | domain | Widgets/Riverpod/Bloc；jank、release-only AOT crash | [`flutter/`](./flutter/) |
| `frontend-web-playbook` | domain | React/Next.js；hydration mismatch、env 洩漏、CLS、XSS | [`frontend-web/`](./frontend-web/) |
| `backend-server-playbook` | domain | REST/Node/Go；error envelope、auth、N+1、IDOR、graceful shutdown | [`backend-server/`](./backend-server/) |
| `go-concurrency-playbook` | domain | worker pool、backpressure、goroutine 洩漏、p99 尖峰 | [`go-concurrency/`](./go-concurrency/) |
| `rag-playbook` | domain | 向量庫、chunking、hybrid search、recall@k 評估 | [`rag/`](./rag/) |
| `thinking-kernel` | meta | 沒有手冊覆蓋你的領域——從零生成判準 | [`thinking-kernel/`](./thinking-kernel/) |
| `dispatching-subagents` | meta | 要派 subagent、選 model 檔位、寫派工 prompt | [`dispatching-subagents/`](./dispatching-subagents/) |
| `agent-design` | meta | 建立或審計自訂 agent 定義 | [`agent-design/`](./agent-design/) |
| `harness-writing` | process | 為專案生成專屬的契約驅動 harness | [`harness-writing/`](./harness-writing/) |
| `feature-flow` | process | 跨多檔的大型功能／重構的規格驅動流程 | [`feature-flow/`](./feature-flow/) |

**7 份 domain 手冊 · 3 個 meta skill · 2 個 process skill。** 每份 domain 手冊都附 `references/test-scenarios.md` 與 `references/release-checklist.md`。

---

## 快速上手

```sh
git clone https://github.com/tienenwu/fables.git
cd fables
./install.sh
```

這樣就好。預設會把**繁體中文正典內容**同時裝到 Claude Code 與 Codex：

- Claude Code → `~/.claude/skills/<安裝名>/`（實體複製）
- Codex → `~/.agents/skills/<安裝名>`（symlink 指向 Claude 那份，單一真相來源）

接著在任何 repo 打開 Claude Code 或 Codex——skills 會依 `description` **自動觸發**，或用 `/名稱` 明確呼叫，例如 `/android-dev-playbook` 或 `/harness-writing`。

### 選項

```sh
./install.sh --lang en                # 有英文鏡像的就裝英文版
./install.sh --target claude          # 只裝 ~/.claude/skills
./install.sh --target codex           # 只裝 ~/.agents/skills（實體複製，不建 symlink）
./install.sh --dry-run                # 印出每個動作，什麼都不改
./install.sh --uninstall              # 精準移除安裝時建立的東西
```

安裝器是純 bash（macOS `/bin/bash` 3.2 與 Linux 皆可跑）、冪等、免 `sudo`、免網路，並會自動建缺的目錄。見 [`install.sh`](./install.sh)。

隨時健檢整個 collection：

```sh
./healthcheck.sh
```

---

## 同時支援 Claude Code 與 Codex

每個 skill 都以相同的安裝名同時裝給兩個 agent。Claude Code 的內容落在 `~/.claude/skills/`；Codex 的 `~/.agents/skills/` 指向同一份檔案（`--target both` 時是 symlink，`--target codex` 時是實體複製）。skills 透過 `description` frontmatter 自動觸發，或用 `/名稱` 明確呼叫。

## 語言

**繁體中文為正典。** 手冊以繁體中文撰寫並驗證（技術術語、API 名稱、指令保持原文）。英文鏡像放在 [`en/`](./en/)，由 `./install.sh --lang en` 安裝；尚未鏡像的檔案，安裝器會退回正典版本，所以不會缺料。歡迎翻譯——請對齊 [`_meta/style-contract.md`](./_meta/style-contract.md) 的結構與可裁決性標準。

## 維護立場

**As-is（照原樣提供）。** 這是某個模型在某個時間點的判斷力蒸餾，靠 [`healthcheck.sh`](./healthcheck.sh) 與「踩坑即落檔」儀式維持誠實。歡迎 fork、修剪、把它的規則硬化進你自己的 CI。帶日期的「查證日期」標註存在的用意，正是讓你判斷某個選型判斷何時該重驗——`healthcheck.sh` 會在標註超過六個月時發出 WARN。

---

## 文件

- **[docs/MANUAL.zh-TW.md](./docs/MANUAL.zh-TW.md)** — 實務用法：自動觸發 vs `/名稱`、一步步生成 harness、用 thinking-kernel 長出新手冊、日常跑蒸餾／修剪／硬化迴圈、對新模型做回歸測驗、FAQ。
- **[README.md](./README.md)** — English version.

## 授權

[MIT](./LICENSE) © 2026 Tien-En Wu.
