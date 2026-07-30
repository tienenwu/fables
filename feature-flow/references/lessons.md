> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/feature-flow/references/lessons.md) · 繁體中文（正本 / canonical）

# high-risk-feature 實戰教訓

## 多檔不等於高風險

| 訊號 | 路由 |
|---|---|
| 多檔機械同步、可完整自動驗證 | quick／standard |
| 單檔但改 migration、auth、release 或正式資料 | high-risk |
| public API／schema／共用整合點／跨層資料流 | high-risk |
| 無實質設計取捨且可安全 rollback | 回 risk router 降級 |

檔案數只反映部分 blast radius。用它當唯一門檻會同時造成漏判與 over-engineering。

## 使用者確認是一種有限資源

確認只用在昂貴歧義、產品行為、scope、public contract、不可逆與外部副作用。低成本可逆選擇由 agent 決定並留假設。

每階段都請使用者點頭會製造確認疲勞；最後使用者可能連真正危險的選擇也習慣性同意。

## Design 被證據推翻是正常回饋

- 在 `plan.md` 追加偏離記錄，不重寫歷史。
- 寫清楚哪個 evidence 推翻哪個 decision、影響哪些 claim。
- 同一假設兩輪失敗就回上一決策點；新增第三個例外不是進展。
- 若 AC 本身不可達成，回 Spec 讓使用者裁決 scope。

## Reviewer 獨立性來自 failure model

兩個 reviewer 讀相同 prompt、用相同模型與相同 evidence path，錯誤高度相關。有效分工是：

- semantic：忠於需求、契約、架構與 scope。
- executable：親跑重現、測試、build、baseline 與 AC。
- adversarial：只在 auth／資料／release／不可逆面主動推翻。

找不到獨立 reviewer 時明說限制；再跑一次自審不叫雙審。review 意見若說不出 failure scenario 或 evidence gap，降為 suggestion。reviewer 從固定 evidence bundle 起步，但若能提出明確風險理由，可擴張唯讀探索並記錄額外範圍；限制裁決範圍，不限制找證據的方法。

## Claim→Evidence 比 checklist 更可靠

Checklist 只能證明有人打勾。Evidence ledger 必須記完整 command／環境、exit code、關鍵輸出、verifier 與 residual risk，才能讓下一個人重跑。

CI 綠燈只支持「CI 中那些命令通過」，不能自行擴張成「功能正確」或「release 安全」。

## 契約先候選，避免污染

一次事故可能是偶發，也可能是誤診。只有使用者糾正、再次觀察、incident／escaped defect、未文件化的重複限制或推翻既有契約的證據才建立 candidate；沒有事件就不建立空檔。再次觀察、使用者明確裁決或事故證據才 active。可低成本搬進 lint／CI／test／schema 後才 hardened。

每 10 個真實任務或一個正常交付週期集中複查 candidate、硬化欠帳與過時契約。過時契約標 deprecated 並留 replacement，而不是靜默刪除或繼續誤導。

## 單一 source of truth

Harness 存在時，`feature-flow` 是 high-risk-feature profile。所有產出都在 `docs/plans/<slug>/`；不要同時維護 `specs/changes/`、OpenSpec archive 與 Harness verdict 三套狀態。

既有專案若必須保留 legacy 路徑，放指向 canonical artifact 的索引，不複製內容。

## Ship 邊界

實機／release 驗證可能回 Implement 修 2–5 個問題，這是正常 fix loop。未經使用者明確授權，不 push、merge、deploy、刪除或執行不可逆操作；一次授權不能外推成永久授權。
