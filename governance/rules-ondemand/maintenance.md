> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/governance/rules-ondemand/maintenance.md) · 繁體中文（正本 / canonical）

# 維護協議（maintenance.md）— 未來 session 如何安全地更新這套制度

## 可以自行改（不必問使用者）
- 在本檔底部的「教訓記錄」**追加**條目（格式見下）。
- 更新 memory 目錄（`~/.claude/projects/.../memory/`）的事實類記憶——這是它的本職。
- 修正 rules/ 檔案裡**被證實錯誤的事實**（例：工具參數改了、路徑不存在了），改之前把舊句子複製到教訓記錄留痕。
- 在委派模板檔（`dispatching-subagents` 的 references）**新增**模板（不改既有模板）。

## 動之前必須先問使用者
- 刪除或反轉任何既有規則（包括「看起來過時」的——先問）。
- 改指令優先序、skill 使用規則（CLAUDE.md 的前兩節）。
- 改 `settings.json` / `settings.local.json`（含 enabledPlugins、permissions）。
- 改專案 CLAUDE.md 的鐵則與 release 必查清單。
- 任何「重寫整個檔案」等級的動作。

## 改檔標準程序
1. 備份：`cp 檔案 ~/.claude/rules/_backup_檔名.YYYYMMDD`（同日多次改不必重複備份）。
2. 用 Edit 做最小改動，不順手重排格式。
3. read-back 驗證（派 fresh agent 或至少重讀改動段落）。

## 定期健檢儀式（每季一次，或換模型/大版本時；防「安靜過時」）
1. 跑 `<repo>/healthcheck.sh`（行數、frontmatter、domain 章節、測驗格式／題數、規則 manifest reference、英文鏡像、簡體字、時效標註）——FAIL 清零才算過；它不驗規則語意。另跑 `./healthcheck.sh --check-deployed` 驗 repo 樣板 → `~/.claude/` 生效副本的章節級同步（只出 WARN；生效副本本來就會多出個人內容，那不算漂移）。
2. 從各 skill 的 test-scenarios 抽 3 題（至少 1 題 ★）測當前主力模型，fresh session、不洩題。
3. `rg '查證日期' <repo>` 列出所有時效標註，過期的派 agent 重驗選型（判準層通常不動，產品名會過時）。
4. 教訓記錄 >15 條 → 歸檔；agent >10 個 → 跑 agent-design 三問淘汰。
5. 契約生命週期盤點：抽近一季的 candidate，只有再次觀察、使用者裁決或事故證據才升 active；active 能搬成 hook/lint/CI/test/schema 就硬化；過時規則標 deprecated 與 replacement。
6. 結果一行記入教訓記錄（日期＋模型＋健檢結果＋抽測分數）。

## 教訓寫回哪裡
- **專案特定事實**（API 行為、build 陷阱）→ memory 目錄，一事一檔，並更新 MEMORY.md 索引。
- **跨專案的做事方法教訓**（派工失敗模式、驗證漏洞）→ 本檔底部「教訓記錄」。
- 同一教訓踩到第 2 次 → 從教訓記錄升為 candidate；提議寫進 judgment.md 或 `dispatching-subagents` 正文並請使用者裁決。跨任務高風險規則同步登記 `_meta/rules-manifest.json` 的來源、測驗與強制層級。

## 規則與契約生命週期

- `candidate`：一次觀察或推論，只提示、不強制；必須有 provenance、scope 與日期。
- `active`：再次觀察、使用者明確裁決或事故證據；必須有可執行檢查／測驗。
- `hardened`：lint／CI／hook／test／schema 已落地並記位置。
- `deprecated`：過時或被取代，保留原因與 replacement ID，不靜默刪除。

`healthcheck.sh` 只能驗 manifest reference 是否完整，不能判斷自然語言規則對不對。升格仍需未參與撰寫者 read-back；無 fresh reviewer 能力時揭露限制並交使用者裁決。

## 教訓記錄格式（一條 3 行，超過就精簡）
```
- [YYYY-MM-DD] 情境：一句話。錯誤：做了什麼、壞在哪。規則：下次改怎麼做（可執行的一句話）。
```

## 膨脹控制（每次追加教訓時順手檢查）
- 全域 CLAUDE.md > 80 行、或任一 rules/ 檔 > 200 行 → 該精簡了：合併重複、把細節下放到引用檔，提案給使用者確認後執行。
- 教訓記錄 > 15 條 → 把已升格或超過 6 個月未再踩的條目歸檔到 `~/.claude/rules/_archive_lessons.md`。
- 精簡的原則：刪「抽象口號」，留「判準 + 範例」。刪任何規則前先確認它不是某次真實踩坑的產物（查教訓記錄與備份）。

---

## 教訓記錄
（本區起始為空——這是要靠你自己的真實任務去填的。每踩到一個可重複的坑，收工前追加一條。
格式範例如下，僅供示意，不是真實條目；填入自己的第一條前先把這行連同範例一起刪掉。）

- [2026-01-15] 情境：派 agent 做「唯讀研究」卻讓它跑了會寫資料的測試指令。錯誤：委派 prompt 沒界定哪些驗證命令有副作用。規則：派研究/審計型任務時，prompt 明列「只讀，跑測試前先確認測試是否寫正式資源；不確定就回報不執行」。
