<!-- 語言：**繁體中文** · [English](./README.md) -->

<p align="center"><img src="assets/logo.png" alt="fables logo——站在攤開書頁上的狐狸，書頁化作天平" width="200"></p>

<h1 align="center">fables</h1>

### 你的 coding agent 早就會用 API，它不知道的是「何時該收手」。**fables 給它判斷力——可裁決、可測驗、可強制。**

[![License: MIT](https://img.shields.io/badge/license-MIT-green.svg)](./LICENSE)
[![PRs welcome](https://img.shields.io/badge/PRs-welcome-brightgreen.svg)](#語言)
[![Docs: zh-TW | EN](https://img.shields.io/badge/docs-zh--TW%20%7C%20EN-blue.svg)](./en/)
[![Agents: Claude Code | Codex](https://img.shields.io/badge/agents-Claude%20Code%20%7C%20Codex-8A2BE2.svg)](#同時支援-claude-code-與-codex)

**一套會自我演化的 harness 框架，把「判斷力」——而非知識——蒸餾成可轉移、可測驗的規則，交給 coding agent 遵循。**

> **Fable 5 走了，它的判斷力沒有。** 它在真實生產環境裡付過學費的每一次「該收手」「該回頭」「該先問」，現在都是你的 agent 照著走的規則——每一個岔路口，你的 agent 走的是 frontier 模型走過的那條。而且它不像 prompt 包那樣下載完就開始腐爛：踩過的坑變成規則、每條規則附帶測驗、測驗在你下次換模型時依然有效。

---

## 名字背後的故事

在服役的最後幾天，Anthropic 前沿的 Mythos 級模型 **Claude Fable 5** 決定在熄燈之前做最後一件事：把自己「懂的東西」寫下來。

不是 API 表面，不是語法——那些後繼模型與更小的模型早就有了。它蒸餾的，是換一個模型就會消失的那樣東西：**判斷力**。那種在數千個真實生產任務裡磨出來的直覺——兩條都說得過去的路，哪一條才是對的。它一路寫，直到這份直覺變成一條規則，連沒經歷過那場事故的模型也照著走得下去。

fable（寓言）是一則承載寓意的故事。本 repo 裡的每個檔案，都是從一場真實事故熬出來的教訓——一次 debug 全綠、上架卻炸掉的 release；一顆永遠停不下來的 spinner；一次拖垮部署窗口的 migration。**故事被丟掉，寓意被留下**，改寫到「可以被套用」而不只是「被讚賞」為止。

> 前提寫在 [`_meta/style-contract.md`](./_meta/style-contract.md) 裡，白紙黑字：**弱模型缺的不是知識，是判斷力。** 所以這個 repo 沒有一頁 API 教學，只有決策樹、可裁決的判準、❌/✅ 正反例、紅線、失敗訊號、上線必查清單——是「一個決策的形狀」，不是「一個事實的背誦」。

---

## 為什麼需要這個

你的 coding agent 沒有知識問題。它讀過所有文件。把它指向 Retrofit、`useState` 或一個 goroutine pool，它都寫得出能跑的程式碼。它缺的那一塊，藏在文件與文件之間的縫隙裡：

- 🧭 **兩條路都能編譯時，它分不出你之後會後悔哪一條。** fables 直接把裁決寫死——「同一結構第 3 次重複才抽，第 2 次先忍住」，而不是空話一句「保持簡潔」。
- 🚦 **debug 全綠，不等於 release 安全。** agent 相信那顆綠勾勾；而上架後的 crash，正埋在它從沒驗過的 R8 規則、簽章設定、環境旗標裡。
- ↩️ **它會在死路上重試，而不是退回上一步。** fables 幫你把*失敗訊號*點名出來——那個代表「上游假設錯了、別再補丁了」的徵兆——讓 agent 掉頭，而不是對著同一隻地鼠一直打。

知識它有，判斷力才是你在這裡安裝的東西。

**看不懂程式碼？這套框架守護的正是你。** 你不需要知道 R8 會在 release 剝掉什麼、hydration mismatch 是什麼、goroutine 為什麼會洩漏——playbook 知道，而且它會在錯誤「出貨之前」擋下你的 agent，而不是出事之後。你提需求就好；那些你不知道該把關的事，框架替你站崗。

---

## 和一般 prompt／skill 包差在哪

多數「awesome-prompts」清單，是塞給你的 agent 更多「該知道的事」。fables 塞給它的是一套「該怎麼裁決」，而且在你換模型之後，還能證明那份判斷力仍在。

| | 一般 prompt／skill 收藏 | **fables** |
|---|---|---|
| **裝的是什麼** | 知識——API 食譜、樣板、「最佳實務」 | **可裁決的判斷力**——每句含糊格言都改寫到「拿一個具體情境就能判 A 或 B」為止 |
| **驗證** | 沒有。你只能祈禱模型有讀 | **一份給模型的回歸測驗**隨每份手冊出貨——換模型、跑測驗，*量測*判斷力有沒有退化（[`android/references/test-scenarios.md`](./android/references/test-scenarios.md)） |
| **生命週期** | 靜態文件，會腐爛 | **會自我演化**——`harness-writing` 生成專案專屬的契約流程，蒸餾→修剪→**硬化**迴圈把每條規則沿強制力階梯推進 lint／CI／hook |
| **語言** | 通常只有一種 | **繁體中文正本＋完整 [`en/`](./en/) 英譯鏡像**——57 份鏡像檔，缺檔時優雅退回正本，永遠不缺料 |

---

## 亮點——每一條都指向 repo 裡的真實檔案

- 🎯 **可裁決，不是裝飾。** ❌「保持元件簡潔」→ ✅「同一結構第 3 次重複、需要獨立測試、或有自有狀態才抽」。強制這件事的契約是 [`_meta/style-contract.md`](./_meta/style-contract.md)。
- 🚫 **紅線，每條附一句「為什麼」。** 例如*禁止只用 debug build 驗證後就宣告 release 相關改動完成*——[`android/SKILL.md`](./android/SKILL.md)。
- 🧪 **給模型考、不是給程式碼考的測驗。** 真實陷阱配腳本化參考答案與明確失敗訊號；標 ★ 的題目零容忍——[`android/references/test-scenarios.md`](./android/references/test-scenarios.md)。這條是機器強制的：**新增一條規則，一定同時新增一題測驗**，[`healthcheck.sh`](./healthcheck.sh) 會在任何手冊少於 5 題或 2 題 ★ 時讓整個 collection 不通過。
- 🏗️ **是產生器，不是固定流程。** [`harness-writing/`](./harness-writing/) 會*探勘你的 repo*——實跑你真正的 `build`／`test`／`lint`、記下實際耗時與基線失敗數，**絕不憑空杜撰**——再依 [`harness-writing/harness-core-template.md`](./harness-writing/harness-core-template.md) 產出專案專屬的 harness。
- 🪜 **強制力階梯。** 蒸餾 → 修剪 → **硬化（HARDEN）**迴圈，把每條存活的規則沿階梯往上推——**文件 → lint／CI → hook → 測試／schema**。能被機器強制的規則，就不再是一條你得記得的規則。
- 🌱 **它會長出新手冊。** 撞進沒有手冊覆蓋的領域？[`thinking-kernel/SKILL.md`](./thinking-kernel/SKILL.md) 給你**七個與領域無關的推理動作**，從零生成具體判準；跨領域推導示範在 [`thinking-kernel/references/derivations.md`](./thinking-kernel/references/derivations.md)。
- 🩺 **它會自我維護、保持誠實。** [`healthcheck.sh`](./healthcheck.sh) 強制行數上限（SKILL.md ≤150、references ≤220）、frontmatter 完整性、測驗集足額、時效標註過期偵測，以及簡體字混入。exit 0 = 全過，exit 1 = 有 FAIL 待修。

---

## 元件一覽

**8 份 domain 手冊 · 3 個 meta skill · 2 個 process skill。** 每份 domain 手冊都附 `references/test-scenarios.md` 與 `references/release-checklist.md`。

| Skill | 類型 | 何時用 | 佐證檔 |
|---|---|---|---|
| `android-dev-playbook` | domain | Kotlin/Compose/Gradle/R8；release crash、ANR、recomposition | [`android/`](./android/) |
| `ios-dev-playbook` | domain | Swift/SwiftUI/Concurrency；MainActor、dSYM、App Store 審查 | [`ios/`](./ios/) |
| `flutter-dev-playbook` | domain | Widgets/Riverpod/Bloc；jank、release-only AOT crash | [`flutter/`](./flutter/) |
| `frontend-web-playbook` | domain | React/Next.js；hydration mismatch、env 洩漏、CLS、XSS | [`frontend-web/`](./frontend-web/) |
| `backend-server-playbook` | domain | REST/Node/Go；error envelope、auth、N+1、IDOR、graceful shutdown | [`backend-server/`](./backend-server/) |
| `go-concurrency-playbook` | domain | worker pool、backpressure、goroutine 洩漏、p99 尖峰 | [`go-concurrency/`](./go-concurrency/) |
| `rag-playbook` | domain | 向量庫、chunking、hybrid search、recall@k 評估 | [`rag/`](./rag/) |
| `mobile-ui-playbook` | domain | mobile UI 美觀；間距/字級/色彩 token、深色模式、觸控目標、動效 | [`mobile-ui/`](./mobile-ui/) |
| `thinking-kernel` | meta | 沒有手冊覆蓋你的領域——從零生成判準 | [`thinking-kernel/`](./thinking-kernel/) |
| `dispatching-subagents` | meta | 要派 subagent、選 model 檔位、寫派工 prompt | [`dispatching-subagents/`](./dispatching-subagents/) |
| `agent-design` | meta | 建立或審計自訂 agent 定義 | [`agent-design/`](./agent-design/) |
| `harness-writing` | process | 為專案生成專屬的契約驅動 harness | [`harness-writing/`](./harness-writing/) |
| `feature-flow` | process | 跨多檔的大型功能／重構的規格驅動流程 | [`feature-flow/`](./feature-flow/) |

---

## 治理層（The governance layer）

手冊是拳，**[`governance/`](./governance/) 是腰馬**——決定「哪一條規則說了算」、並在你換模型時不讓判斷力流失的那一層。它把一堆 skills 變成一套制度：優先序裁決＋每 session 注入的判斷力 rubric＋維護協議＋可直接安裝的 agent＋給模型的離線回歸測驗。

- **[`governance/CLAUDE.md.template`](./governance/CLAUDE.md.template)**——一份要*合併*進你自己 CLAUDE.md 的全域模板：三層指令優先序裁決（plugin 的「MUST」不能推翻你的規則）、skill 使用分流、六條行為紅線。
- **[`governance/rules/judgment.md`](./governance/rules/judgment.md)**——判斷力 rubric，每 session 自動注入：何時升級、何時算*完成*、何時該問、何時方向錯了。
- **[`governance/rules-ondemand/maintenance.md`](./governance/rules-ondemand/maintenance.md)**——如何安全地演化制度本身，加上每季健檢儀式。
- **[`governance/agents/`](./governance/agents/)**——8 個可直接安裝的 subagent 定義（交叉驗證的 reviewer 雙人組、除錯、實作、測試、UI/UX 顧問），各帶收斂的工具白名單。
- **[`governance/OFFLINE-TESTSET.md`](./governance/OFFLINE-TESTSET.md)**——離線裁判測驗集機制：換模型時量測判斷力退化，且不洩題。
- **[`governance/skills/golden-examples/`](./governance/skills/golden-examples/)**——一個從你自己的裁決長出來的品味樣本庫骨架。

採用方式是手動合併——見 [**docs/MANUAL.zh-TW.md → 採用治理層**](./docs/MANUAL.zh-TW.md#7-採用治理層adopting-the-governance-layer)。`install.sh` 刻意不碰你的 CLAUDE.md（覆蓋它太侵入，手動合併才安全）。

---

## 快速上手

```sh
# SSH
git clone git@github.com:tienenwu/fables.git
# 或 HTTPS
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

**繁體中文為正典。** 手冊以繁體中文撰寫並驗證（技術術語、API 名稱、指令保持原文）。完整的英文鏡像——57 份檔案——放在 [`en/`](./en/)，由 `./install.sh --lang en` 安裝；尚未鏡像的檔案，安裝器會退回正典版本，所以不會缺料。歡迎翻譯——請對齊 [`_meta/style-contract.md`](./_meta/style-contract.md) 的結構與可裁決性標準。每份檔案頂部都有語言切換橫幅，點一下就跳到另一語言版本。

## 維護立場

**As-is（照原樣提供）。** 這是某個模型在某個時間點的判斷力蒸餾，靠 [`healthcheck.sh`](./healthcheck.sh) 與「踩坑即落檔」儀式維持誠實——任務中踩到的每個坑，收工前都要變成一條規則**加**一題測驗，才准宣告完成。歡迎 fork、修剪、把它的規則硬化進你自己的 CI。帶日期的「查證日期」標註存在的用意，正是讓你判斷某個選型判斷何時該重驗——`healthcheck.sh` 會在標註超過六個月時發出 WARN。

---

## 文件

- **[docs/MANUAL.zh-TW.md](./docs/MANUAL.zh-TW.md)** — 實務用法：自動觸發 vs `/名稱`、一步步生成 harness、用 thinking-kernel 長出新手冊、日常跑蒸餾／修剪／硬化迴圈、對新模型做回歸測驗、FAQ。
- **[README.md](./README.md)** — English version.

## 授權

[MIT](./LICENSE) © 2026 Xavier Wu.
