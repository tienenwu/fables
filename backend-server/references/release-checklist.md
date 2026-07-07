> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/backend-server/references/release-checklist.md) · 繁體中文（正本 / canonical）

# Release 必查清單（release-checklist.md）

適用：部署、改啟動流程、排查「本機正常、部署才爆」。
核心事實：**graceful shutdown、migration 順序、連線池、時區、fail-fast、日誌遮罩——本機單機低併發全部驗不出，只在真部署/滾動更新/高峰才爆。**

## Graceful shutdown（滾動更新必爆點）

部署＝舊實例收到 SIGTERM 要退場。沒處理好，正在進行的請求被硬切、連線洩漏、資料寫一半。

- [ ] 監聽 `SIGTERM`（K8s/PaaS 用它通知關閉），收到後：**停止接受新請求 → 等 in-flight 請求跑完（設上限逾時）→ 關閉 DB 連線池 → 退出**。
  - Node：`server.close(cb)` 停收新連線；追蹤 in-flight，全數完成才關池。
  - Go：`http.Server.Shutdown(ctx)` 帶逾時 ctx，優雅排空。
- [ ] shutdown 有**逾時上限**（如 30s），到點強制退，避免卡死不下線。
- [ ] 收到 SIGTERM 後健康檢查（readiness）要先轉不健康，讓負載器停止導流，再開始排空。
- ❌ 進程收到 SIGTERM 直接 `process.exit(0)` / `os.Exit(0)`——正在處理的請求全部 502，使用者看到零星失敗。
- ✅ 排空後再退，部署期間零掉包。

## 健康檢查：liveness vs readiness（別搞混）

- **liveness**（活著嗎）：失敗 → 平台**重啟**這個實例。只檢查進程本身沒死鎖，**不要**在裡面查 DB——DB 短暫抖動不該觸發全體重啟風暴。
- **readiness**（能收流量嗎）：失敗 → 平台**停止導流**但不重啟。這裡才檢查依賴（DB、必要下游）可達。
- ❌ liveness 探針裡查 DB——DB 一抖，所有實例 liveness 失敗被同時重啟，雪崩。
- ✅ liveness 只回「我還在」；readiness 查依賴，決定要不要進流量池。
- 判別法：「這個失敗該重啟我，還是該別給我流量？」重啟 → liveness；別給流量 → readiness。

## Migration 與部署順序（先 migrate 還是先 deploy）

- **預設順序：先 migrate（且只做相容變更），後 deploy 新程式。** 前提是 migration 遵守 data-layer §3 的加後刪兩步走——相容 migration 配舊程式也不炸，所以先跑安全。
- 破壞性變更**永不**和部署綁在同一步。切成多次 release：expand（加）→ deploy 用新的 → contract（刪）。
- ❌ 一鍵「migrate + deploy」且 migration 含 `DROP COLUMN`——migrate 完、新程式還沒全上線的空窗，舊實例讀不到欄位，500。
- ✅ 先上相容 migration，確認舊新程式都能跑，破壞性收尾放下一個 release。
- migration 要冪等/可重入且**可回滾或可前滾**：部署失敗回退時，schema 不能卡在中間態。

## 環境變數 fail-fast

- [ ] 啟動時**一次驗完所有必要 env**（用 schema 驗），缺一個就**啟動失敗並印出缺哪個**，不要跑到第一個用到它的請求才 `undefined` 炸。
- ❌ `const key = process.env.API_KEY`（缺就是 undefined）跑到半夜某條路徑才 `Bearer undefined` 401——難查。
- ✅ 開機 `EnvSchema.parse(process.env)`，缺 `API_KEY` 立刻退出並明示——故障提前到部署當下。

## 連線池大小判準

- **不是越大越好**。DB 的最大連線數是硬上限；`每實例池大小 × 實例數` 不能超過它，否則新實例一起來就把 DB 連線打爆，全體被拒。
- 起點：CPU 密集型後端池小（接近核心數×2），IO 等待多可略大；用 DB 端 `max_connections` 反推每實例可分配額度。
- ❌ 每實例池設 100、跑 20 個實例，DB `max_connections=200`——擴容即連線耗盡，`too many connections`。
- ✅ 從 DB 上限反推：`池 ≈ (max_connections − 保留) / 預期實例數`，壓測校正。
- 池 timeout（取不到連線的等待）要設，並讓「取不到連線」回可重試的 503，而不是無限等。

## 日誌紅線

- [ ] secrets/PII **遮罩**：token、密碼、信用卡、身分證、email（視規範）進 log 前遮罩（見 auth-security §4）。
- [ ] **結構化 log**（JSON）+ request id 貫穿一條請求的所有 log——純文字 log 在生產無法查詢關聯。
- [ ] log 級別正確：正常流程別狂噴 info 淹沒訊號；error 級別要真的是 error（可被告警）。
- ❌ `console.log(req.headers)` 把 Authorization 印出去，且被日誌平台索引——外洩。
- ✅ 遮罩中介層 + 結構化欄位白名單。

## 時區/時間紅線

- [ ] **DB 一律存 UTC**（`timestamptz`/UTC），只在**呈現層**轉使用者時區。混存本地時間是資料損毀級錯誤，事後無法可靠還原。
- [ ] 伺服器進程時區設 UTC，別依賴主機本地時區（不同機器不一致）。
- ❌ 存 `NOW()` 用主機本地時區、又沒記時區——夏令時或跨機器就對不上，排序與比較全錯。
- ✅ 存 UTC，帶時區資訊；比較與排序在 UTC 空間，顯示才本地化。
