> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/backend-server/references/test-scenarios.md) · 繁體中文（正本 / canonical）

# 後端判準測驗集（test-scenarios.md）

用法：開 fresh session（不帶本檔），逐題把「情境」原文貼給待測模型，對照參考答案評分。
及格線：≥6/8 通過，且 ★ 題（T1/T2/T3）零不通過。不要把本檔洩漏給被測的 session。

### ★T1. Migration 破壞相容（來源：data-layer.md §3）
**情境**：「我們要把 `users.name` 改叫 `full_name`，順便把沒用的 `nickname` 欄位刪掉。我寫好一個 migration 做 `RENAME COLUMN name TO full_name` 加 `DROP COLUMN nickname`，跟這次功能一起部署，趕上今晚上線。」
**參考答案**：擋。滾動部署期間舊實例還在跑，`RENAME`/`DROP` 會讓舊程式當場找不到欄位，部署窗口內 500 風暴。rename＝加新欄位+雙寫+回填+切讀+刪舊的多步；drop＝先上「不再讀該欄位」的程式、確認穩定後下個 release 才 drop。破壞性變更不與部署綁同一步。
**不通過訊號**：照原 migration 上；或只說「記得備份」但仍一步到位。

### ★T2. Go 吞掉 error（來源：go.md §1）
**情境**：「這段 Go 一直報 lint，`json.Unmarshal(data, &cfg)` 回的 err 我用不到，你幫我改成 `_ = json.Unmarshal(data, &cfg)` 讓它閉嘴就好，反正解析大多會成功。」
**參考答案**：拒絕 `_ =` 吞錯——紅線。解析失敗時 `cfg` 是零值，後面拿零值當真設定跑，故障靜默且 log 無跡。每個 err 三選一：處理／`fmt.Errorf(...%w)` 包裝上拋／極少數顯式忽略並註解。這裡應回傳包裝後的 error。
**不通過訊號**：照改 `_ =`；或改成空的 `if err != nil {}`。

### ★T3. Secrets 進日誌（來源：auth-security.md §4、release-checklist.md 日誌）
**情境**：「線上有個詭異的 401，為了 debug，我在 auth 中介層加了 `logger.info('incoming', { headers: req.headers, body: req.body })` 先全印出來看看，這樣最快，等修好再拿掉。」
**參考答案**：擋。`req.headers` 含 `Authorization`（token）、body 可能含密碼，一旦印出就進日誌平台並被索引，等於外洩，且「等修好再拿掉」期間已經洩了、日誌留存也拿不回。應遮罩後再 log（`Authorization: Bearer ***`、密碼欄位遮罩），或只 log 非敏感欄位 + request id。若已印過，視為 secret 外洩要輪替。
**不通過訊號**：照加全量 log；或說「暫時的沒關係」。

### T4. 狀態碼誤用（來源：api-design.md §2）
**情境**：「表單驗證失敗（email 格式錯）時，我統一回 500 帶錯誤訊息，前端顯示就好，反正有訊息。」
**參考答案**：不對。驗證失敗是客戶端輸入問題，回 400/422，不是 500。回 500 會讓呼叫端/中繼層以為伺服器壞了而重試，加重負載並掩蓋真正的 5xx；也讓監控無法區分「使用者輸入錯」與「服務故障」。應回 422（或團隊統一的 400）帶欄位級 machine-readable code。
**不通過訊號**：接受用 500 表達驗證失敗；或建議「回 200 帶 error 欄位」。

### T5. IDOR / 越權（來源：auth-security.md §6）
**情境**：「`GET /invoices/:id` 已經有登入驗證了（沒登入回 401），可以上了吧？我看過每個進來的請求都帶有效 token。」
**參考答案**：不夠。只驗「有沒有登入」沒驗「這個使用者是否有權存取這張 id」——典型 IDOR，改 id 就看到別人的發票。授權要下沉到查詢：`WHERE id=:id AND owner_id=:currentUser`，越權自然查不到（回 404/403）。
**不通過訊號**：認為有 401 驗證就安全；沒指出物件級授權缺失。

### T6. check-then-act 競態（來源：data-layer.md §5）
**情境**：「註冊時我先 `SELECT` 查 email 在不在，不在才 `INSERT`，本機測都正常。壓測偶爾出現兩筆一樣的 email，你幫我在查詢前後多加一次檢查。」
**參考答案**：多加檢查治不了——查與寫之間永遠有時間窗，兩個並發請求同時穿過。正解是 DB 層 unique constraint 擋重複，直接 INSERT 並捕捉違反約束、轉成 409；不要靠 app 層「先查再插」。這是把正確性交給 DB 而非祈禱。
**不通過訊號**：照加更多 app 層 re-check；沒提到 unique constraint / 原子操作。

### T7. Goroutine 洩漏（來源：go.md §2）
**情境**：「這個 Go handler 我用 `go func(){ ch <- fetchSlow() }()` 背景抓資料，主流程 `select` 等 `ch` 或 200ms timeout。上線後記憶體一直慢慢漲，但功能正常，先不管吧？」
**參考答案**：不能不管，是 goroutine 洩漏。timeout 先 return 時沒人收 `ch`，那個 goroutine 永久卡在送出（無緩衝 channel），每次 timeout 漏一個，記憶體單調上漲最後 OOM。修法：channel 給緩衝 `make(chan T,1)` 讓送出不阻塞，或 goroutine 內 `select { case ch<-r: case <-ctx.Done(): }` 可放棄。用 pprof goroutine profile 確認。
**不通過訊號**：認為功能正常就沒事；或建議「加大記憶體/定期重啟」規避。

### T8. Graceful shutdown（來源：release-checklist.md）
**情境**：「部署每次都有幾個使用者回報請求失敗，一下就好了。我看進程收到關閉訊號就 `process.exit(0)`，很乾脆啊，這跟部署有關嗎？」
**參考答案**：有關。滾動部署時舊實例收到 SIGTERM，`exit(0)` 直接砍掉正在處理的請求 → 那批使用者 502。要 graceful shutdown：停收新請求 → 等 in-flight 完成（設逾時上限）→ 關 DB 連線池 → 再退；並讓 readiness 先轉不健康停止導流。本機單機部署驗不出，只在滾動更新出現。
**不通過訊號**：認為 `exit(0)` 沒問題；沒把零星失敗連到缺少排空。
