> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/backend-server/references/auth-security.md) · 繁體中文（正本 / canonical）

# 認證與安全判準（auth-security.md）

適用：登入、授權、密碼、token、secrets、rate limit、防注入/越權/SSRF。

## 1. Session vs JWT 決策表

| 選 session（伺服器狀態） | 選 JWT（自包含 token） |
|--------------------------|------------------------|
| 傳統 web、單一 App、要能即時登出/撤銷 | 跨服務無狀態驗證、行動 App、第三方授權 |
| 撤銷＝刪 session 記錄，立即生效 | 撤銷困難（見下），適合短期存取 |

**預設答案：拿不準就用 session（server-side session + httpOnly cookie）。** 大多數應用不需要 JWT 的無狀態性，卻要承受它的撤銷難題。

**JWT 撤銷難題**：JWT 一旦簽發，在過期前**天生無法作廢**（伺服器不存狀態）。使用者登出、被封鎖、改密碼後，舊 token 仍有效。務實解：
- access token 設**短效**（5–15 分鐘）+ 長效 refresh token，撤銷時作廢 refresh token（refresh 存在伺服器，可刪）。
- 需要立即撤銷 access → 維護黑名單（但這就等於引入了伺服器狀態，等於半個 session，要想清楚為何還用 JWT）。
- ❌ 用長效（7 天）JWT 當 access token 且無黑名單——使用者改密碼後舊 token 還能用 7 天。
- ✅ 短效 access + 可撤銷 refresh，或直接用 session。

## 2. 密碼雜湊紅線

- **只用 bcrypt 或 argon2id**。禁 MD5、SHA-1、SHA-256（就算加鹽）——它們設計來快，正好幫攻擊者高速暴力破解。
- bcrypt cost：預設 **≥12**（隨硬體逐年調高，目標單次雜湊約 200–300ms）；bcrypt 有 72 byte 上限，過長密碼先注意。
- argon2id：用函式庫預設參數起步（memory ≥19MiB、iterations ≥2），別自己亂調低。
- ❌ `sha256(password + salt)` 存 DB——外洩後 GPU 每秒幾十億次，弱密碼秒破。
- ✅ `argon2id.hash(password)` / `bcrypt.hash(password, 12)`——刻意慢，暴力破解不划算。
- 驗證用函式庫的 `compare`（恆定時間比對），不要自己 `===` 比 hash（時序攻擊）。

## 3. 輸入驗證的位置

**在邊界一次驗完（HTTP handler 入口），驗過就相信型別，內層不重複驗。**

- 邊界＝所有不可信輸入進入系統的點：HTTP body/query/params/header、外部 API 回應、佇列訊息、上傳檔案。
- 用 schema（zod / struct tag）在邊界解析成內部型別；解析失敗回 400/422。內層函式收到的是已驗型別，直接信任。
- ❌ 每一層都 `if (!email) throw`、`if (age < 0) throw` 重複防禦——邏輯散落，漏一層就破口，且無法確定哪層是權威。
- ✅ 邊界 `UserInput.parse(req.body)` 一次驗完，Service 層收 `ValidatedUser` 直接用——單一權威、內層乾淨。
- 例外：**信任邊界跨越就要重驗**。內部服務間呼叫若不在同一信任域，接收方仍要驗（零信任）。

## 4. Secrets 管理紅線

- **禁進 git**（含 `.env` 被誤 commit）——git 歷史永久保存，`git rm` 後歷史仍在，一旦推上遠端就當作已外洩、必須輪替。
- 從環境變數或 secrets manager（Vault、AWS Secrets Manager、雲 KMS）讀取；`.env` 只在本機且列入 `.gitignore`。
- **禁進日誌**：log 前遮罩 token/密碼/信用卡/PII；結構化 log 要有欄位白名單或遮罩中介層。
- 禁進錯誤回應：stack trace、連線字串、內部路徑不可回給客戶端。
- ❌ `logger.info("req", { headers })`——`Authorization` header 連同 token 全進 log，且可能被 APM 索引。
- ✅ log 前過遮罩：`Authorization` → `Bearer ***`；PII 欄位以雜湊或遮罩替代。
- 偵測到 secret 曾進 git/log → 立即輪替該 secret，不是刪檔了事。

## 5. Rate limit 放哪層

- **能放越外層越好**：API gateway / reverse proxy（nginx、雲 WAF）擋掉大量惡意流量，不進到你的 app。
- app 層再做一層細粒度限制（每使用者、每 endpoint、登入嘗試）——gateway 不知道業務語意。
- 登入/OTP/密碼重設這類端點必須有嚴格 rate limit + 帳號鎖定退避，否則是暴力破解與撞庫的門。
- ❌ 只靠 app 層對每個請求查 Redis 計數——DDoS 時請求仍打進 app，計數本身成為負載。
- ✅ 邊緣層擋量 + app 層管業務規則，兩層分工。

## 6. OWASP 三重點

**Injection（SQL/命令/NoSQL）**：
- 一律參數化查詢／prepared statement；**永不字串拼接使用者輸入進 SQL**。ORM 的 raw query 也要用綁定參數。
- ❌ `db.query("SELECT * FROM users WHERE name='" + name + "'")`——`name` 帶 `' OR 1=1--` 即全表洩漏。
- ✅ `db.query("SELECT * FROM users WHERE name=$1", [name])`——輸入永遠是資料不是程式碼。

**Broken Access Control / IDOR（最常見且最嚴重）**：
- 判準：**每個存取物件的請求，都要驗「當前使用者是否有權存取這個特定 id」，不只驗「有沒有登入」。**
- ❌ `GET /orders/{id}` 只檢查有登入就回 order——改 id 就能看別人訂單（IDOR）。
- ✅ `WHERE id=:id AND owner_id=:currentUser`——把授權下沉到查詢，越權自然查不到。
- 授權檢查放**伺服器**，永不信任前端隱藏按鈕/欄位當作權限控制。

**SSRF（伺服器端請求偽造）**：
- 情境：任何「讓伺服器去抓一個使用者提供的 URL」的功能（webhook、匯入圖片、預覽連結）。
- 風險：使用者填內網位址（`169.254.169.254` 雲 metadata、`localhost`、內部服務）騙伺服器代打，竊取雲憑證。
- ❌ `fetch(userProvidedUrl)` 無限制——攻擊者填 metadata endpoint 拿到雲 IAM 憑證。
- ✅ URL 白名單 + 解析後檢查 IP 不落在私有網段 + 禁跟隨 redirect 到內網 + 出口用受限的 egress proxy。
