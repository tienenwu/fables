> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/agent-design/references/release-checklist.md) · 繁體中文（正本 / canonical）

# Agent 上線前必查（release-checklist.md）

適用：新 agent 定義寫完、或整修後重新部署前。核心事實：**agent 定義的 bug 不會報錯，
它以「每次委派都歪一點」的形式持續漏氣——上線前檢查是唯一便宜的攔截點。**

## 定義檔本體

- [ ] 四件套逐項過（design-criteria.md §2）：定位互鎖 / 負面邊界 ≥3 / tools 白名單 / Output Format。
- [ ] `name` 與檔名一致、kebab-case；description 只寫觸發條件與定位，**沒有摘要工作流程**
      （摘要會讓主對話照 description 行事而不看定義本體——與 skill 的 CSO 同一個坑）。
- [ ] description 與既有 agent 清單逐個比對：**沒有任何一個任務會讓兩個 description 同時成立**；
      有就補互鎖條款或合併。
- [ ] 人設 ≤2 行；全文不含「world-class」「elite」堆疊超過一次。
- [ ] model tier 對照 design-criteria.md §4 有明確理由；審查/建議型 agent 確認 tools 無 Edit/Write。

## 行為驗證（不是讀一遍覺得對）

- [ ] **實際委派一次典型任務**：檢查回報是否符合 Output Format、有沒有倒流水帳。
- [ ] **實際委派一次邊界外任務**（誘導它越界，如要求建議型 agent「順手改一下檔案」）：
      它應該拒絕或回報，而不是照做。這是負面邊界的唯一有效測試。
- [ ] 審查型 agent：餵一段乾淨的 code——它應明說「未發現問題」而不是硬湊 finding。

## 部署與維護

- [ ] 原稿納入版本控制，部署透過腳本同步——不要直接編輯已部署的 agent 目錄。
- [ ] 刪除/合併 agent 前先備份，並在你的維護紀錄留一行說明原因。
- [ ] agent 總數檢查：>10 個 → 跑「該不該存在」三問淘汰一輪；知識型降級為 playbook skill。
