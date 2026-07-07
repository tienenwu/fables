> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/go-concurrency/references/release-checklist.md) · 繁體中文（正本 / canonical）

# 高併發上線必查清單（release-checklist.md）

適用：Go 服務要上正式高流量、改併發/資源相關設定、排查「單機低流量正常、上線爆」。
核心事實：**洩漏、鎖競爭、池飽和、GOMAXPROCS 錯配、fd 上限——這些在單機低流量全都驗不出，只在壓力下現形。** 這份清單專打這類陷阱。

## 壓測是硬條件（不是選配）

- [ ] **有一輪打到目標 RPS 1.5 倍的壓測**，不是只跑幾個手動請求。工具：`k6` / `vegeta` / `wrk`。1.5 倍是為了看尖峰餘裕，不是剛好卡在目標值。
- [ ] 壓測中觀察兩件事，任一不對就是沒過：
  - **p99 延遲**在壓力下是否還在 SLA 內（平均值會騙人，尖峰藏在尾巴）。
  - **goroutine 數是否單調上漲**（`/debug/pprof/goroutine`）——壓測結束後不回落 = 洩漏，上線後慢性 OOM。
- [ ] 壓測時同步看 DB 連線池 `WaitCount`、記憶體曲線、GC 頻率——這些在低流量全是 0，壓力下才顯出飽和。
- ❌ 「本機 `curl` 幾下正常」就上線——低流量對併發問題零證據力，等於沒驗。
- ✅ 壓測跑完 goroutine 數回到基線、p99 達標、記憶體平穩，才算併發驗證通過。

## 容器環境（最常見的上線才爆）

- [ ] **GOMAXPROCS 對齊 CPU limit**：容器裡 Go 預設看到的是「宿主機核心數」，不是 cgroup 的 CPU limit。宿主 64 核、你的 limit 是 2 核，Go 卻開 64 個 P，導致大量排程搶奪、延遲飆高。
  - 修法：`import _ "go.uber.org/automaxprocs"`（依 cgroup limit 自動設）——一行解決，Go 1.25+ 也有原生改善但仍建議顯式。
  - ❌ 不管它，容器裡 GOMAXPROCS=宿主核心數——P 數遠超可用 CPU，context switch 與排程延遲吃掉效能，壓測 p99 莫名很高。
- [ ] **fd / ulimit 上限**：高併發 = 大量開著的 socket/連線，每個吃一個 file descriptor。預設 `ulimit -n` 常是 1024，尖峰時 `too many open files`，新連線全被拒。上線前確認 limit 拉到夠高（container/systemd 的 `LimitNOFILE`）。

## 監控（沒有這些等於盲飛）

- [ ] **四個金指標**（Google SRE）：延遲（p50/p99）、流量（RPS）、錯誤率、飽和度。缺一個就有一類問題看不見。
- [ ] 加兩個 Go 併發專屬指標：**goroutine 數**（洩漏早期預警）、**連線池飽和度**（`db.Stats()` 的 InUse/Idle/WaitCount）。
- [ ] 這些指標要能在壓測時就看到，不是上線後才接——壓測正是用來驗證監控能不能抓到問題。

## Graceful shutdown（高負載下的排空）

- [ ] 收到 SIGTERM 後：停止接受新請求 → 等 in-flight 請求排空 → 關閉。`http.Server.Shutdown(ctx)` 做前兩步。
- [ ] **排空要有逾時上限**：`Shutdown(ctx)` 的 ctx 給明確 timeout（如 30s）。高負載下 in-flight 可能很多，無限等於永不關閉，部署卡死。
  - ❌ `srv.Shutdown(context.Background())` 無逾時——高負載時排不完，Pod 停不掉，rolling update 卡住。
  - ✅ `ctx, cancel := context.WithTimeout(ctx, 30*time.Second)`：排空給 30 秒，超過就強制關，剩餘請求靠 client 重試。
- [ ] 關閉順序：先關 HTTP server（停新請求），再關背景 worker、DB 連線池——反過來會讓還在處理的請求打到已關的 DB。

## 重試風暴防護

- [ ] **重試一律加退避 + jitter**：固定間隔重試會讓所有 client 同步齊步走，下游恢復瞬間又被同時打爆。用指數退避 + 隨機 jitter 把重試時間打散。
  - ❌ `for i := 0; i < 3; i++ { if err := call(); err == nil { break }; time.Sleep(1*time.Second) }`——固定 1s、無 jitter，下游一抖所有 client 同步重試 = 重試風暴，把短故障放大成雪崩。
  - ✅ 退避 `base * 2^i` + `rand` jitter，並設**重試預算**（整體重試佔比上限，如 < 10% 流量）——超過就停止重試，別讓重試自己變成 DDoS。
- [ ] 只對**可安全重試**的操作重試：讀取、冪等寫入可以；非冪等寫入（扣款、下單）重試前要有冪等鍵，否則重複執行。
- [ ] 重試要吃 ctx：外層 timeout 到了就不該再重試（見 backpressure §3 的預算分配）。

## 上線前逐條總結（機械檢查）

- [ ] `go test -race ./...` 全綠（race 是硬條件，見 profiling §2）。
- [ ] 目標 RPS 1.5 倍壓測跑過，p99 達標、goroutine 數壓測後回基線。
- [ ] automaxprocs 已接（或確認 runtime 環境的 GOMAXPROCS 正確）。
- [ ] fd/ulimit、連線池上限、各層 timeout 預算都對齊過一遍。
- [ ] 監控四金指標 + goroutine 數 + 池飽和度都在。
- [ ] graceful shutdown 帶排空逾時；重試帶退避+jitter+預算。
