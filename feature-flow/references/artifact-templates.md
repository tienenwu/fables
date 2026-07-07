> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/feature-flow/references/artifact-templates.md) · 繁體中文（正本 / canonical）

# feature-flow 產出物模板（五份全文）

產出位置：`specs/changes/<YYYY-MM-DD>-<kebab-change-name>/`。實作時原樣建立、逐段填寫；
段落不適用時保留標題寫「N/A＋一句話原因」，不要默默刪節。

## Stage 1 — proposal.md

```markdown
# <Change Name>

## Why
- Problem: 目前痛點 / 使用者故事
- Motivation: 為何現在做，不做會怎樣

## What
- In scope: 這次會做的功能點
- Out of scope: 刻意排除的（防範圍蔓延）

## Acceptance Criteria
- [ ] 可觀測的驗收點 1（具體、可驗證）
- [ ] 可觀測的驗收點 2
- [ ] ...

## Risks / Assumptions
- 風險與假設條件
```

## Stage 2 — design.md

```markdown
# Design

## Architecture
- 資料流 / 元件關係（mermaid 或 ascii 圖）
- 觸及的檔案清單（新建 / 修改 / 刪除）
- 對齊哪些既有元素（同性質頁面的既有 pattern 優先於通用設計）

## Key Decisions
| 決策點 | 候選方案 | 選擇 | 理由 |
|--------|---------|------|------|
| ... | ... | ... | ... |

## Interfaces
- 新增 / 修改的 public API、class 介面、資料模型 schema

## Migration (if any)
- 舊資料處理、feature flag、rollback 計畫、相容期

## Test Strategy
- Unit / Integration / E2E / Manual 各涵蓋哪些部分
- 關鍵風險點的測試設計
```

## Stage 3 — tasks.md

```markdown
# Tasks

## Dependency Order
1. [ ] T1: <任務> — 依賴: 無 — 驗收: <怎樣算完成>
2. [ ] T2: <任務> — 依賴: T1 — 驗收: ...
3. [ ] T3: <任務> — 依賴: T1 — 驗收: ...（與 T2 平行）

## Parallelizable Groups
- Group A (after T1): T2, T3
- Group B (after T2, T3): T4
```

## Stage 5 — review.md

```markdown
# Review

## 1. Correctness
- 邏輯、邊界條件、錯誤路徑
- 發現 / Action

## 2. Readability
- 命名、結構、註解必要性

## 3. Architecture
- 是否符合 design.md？偏離處是否合理？
- 與既有模式一致？

## 4. Security
- 輸入驗證、敏感資料、OWASP Top 10、權限

## 5. Performance
- 不必要重算 / rebuild、記憶體、I/O、資料庫查詢

## Acceptance Criteria Checklist
- [ ] Spec AC-1 已驗證（附證據：log / screenshot / test）
- [ ] Spec AC-2 已驗證
```

## Stage 6 — shipping.md

```markdown
# Shipping

## Pre-flight
- [ ] 靜態檢查乾淨
- [ ] 新增 test 全過
- [ ] 既有 test suite 全過
- [ ] i18n 多語齊全（若適用）
- [ ] 深色模式 / 多主題實測（若適用）
- [ ] 跨平台實測（若適用）

## Manual verification log
- 日期 / 環境 / 版本 / 結果（附證據連結）

## Rollout
- [ ] Merge 策略（squash / merge / rebase）
- [ ] 是否需升版號 / 發布流程
- [ ] Release notes 草稿
- [ ] Feature flag / 灰度 / rollback 計畫（若適用）

## Post-ship
- [ ] 歸檔至 specs/changes/archive/
- [ ] 更新相關文件（README / ADR / API docs）
- [ ] 監控指標（錯誤率、效能、用戶行為）觀察期
```

## Review-fix loop 圖示

```
Stage 4 Implement ──► Stage 5 Review
     ▲                    │
     │                    ▼
     │              Actions empty?
     │                    │
     │                 No │ Yes
     └── fix commit ◄─────┘────► Stage 6 Ship
```
