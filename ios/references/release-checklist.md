> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/ios/references/release-checklist.md) · 繁體中文（正本 / canonical）

# Release 必查清單（release-checklist.md）

適用：出 TestFlight/App Store、改簽章或 entitlement、排查「模擬器正常、實機/Archive/上架才爆」。
核心事實：**簽章、provisioning、entitlement、release optimization、`assert` 失效、背景模式全部只在實機 release/Archive 生效——模擬器 debug 綠燈對這些零證據力。**
Compose 對照：這裡的簽章/provisioning ≈ Android 的 keystore/簽章，審核被拒 ≈ Play 政策駁回，但 iOS 的人工審核更嚴且理由更瑣碎，purpose string 一句話就能讓整版被退。

## 簽章與 Provisioning（Archive 才爆的第一嫌疑人）

**Automatically manage signing 何時可信、何時不可：**
- ✅ 個人/小團隊、只用標準能力（無特殊 entitlement）、Xcode 已登入對的 team → 開 automatic 最省事。
- ❌ 需要精確控制 provisioning（企業帳號、多 target 共享 App Group、特定 push 環境、CI 上簽章）→ 用 manual + 明確指定 profile，automatic 會在 CI 或切帳號時抓錯 profile。
- **判別法**：只要牽涉 entitlement（Push、App Groups、iCloud、Sign in with Apple、背景模式）就要確認 profile 真的含該能力——automatic 有時默默產不含新 entitlement 的 profile，實機才 crash。

**常見 provisioning 錯誤對照：**

| 錯誤訊息/症狀 | 真正原因 | 提前自查 |
|--------------|----------|----------|
| `No profiles for 'bundle.id' were found` | Bundle ID 沒在 portal 註冊或 team 不對 | Archive 前先在對的 team 下確認 Bundle ID 存在 |
| 加了 Push/App Group 後實機 crash 或功能靜默失效 | profile 未含新 entitlement | 改 entitlement 後重新產 profile，實機驗 |
| `Provisioning profile doesn't include signing certificate` | 憑證過期或不在此機 | 確認憑證有效期與私鑰在 Keychain |
| TestFlight 上傳被拒：entitlement 不符 | entitlements 檔與 profile 能力不一致 | 對照 .entitlements 與 portal 上的 App ID capabilities |

## App Store 審核被拒高頻原因（每條寫明：Apple 為何拒 + 怎麼提前自查）

- **Purpose string 缺漏或敷衍（Guideline 5.1.1，最高頻）**：用了相機/相簿/定位/麥克風/通訊錄/追蹤等，`Info.plist` 對應的 `NS...UsageDescription` 缺失會直接 crash（系統要顯示時找不到字串）；寫「需要相機」這種敷衍字串會被人工以「未說明具體用途」拒。
  - 自查：列出所有用到的敏感 API，逐一確認 plist 有對應 key，且字串講清楚「為什麼、拿來做什麼」。空字串等於沒寫。
  - ❌ `NSCameraUsageDescription = "需要相機權限"`——重述權限名、未說用途，Guideline 5.1.1 人工拒。
  - ✅ `NSCameraUsageDescription = "用於掃描收據上的 QR code 以自動填入金額"`——講清具體用途，審核員一看就懂。
- **隱私清單 Privacy Manifest（`PrivacyInfo.xcprivacy`）**：App 及第三方 SDK 使用「Required Reason API」（如 `UserDefaults`、file timestamp、系統開機時間）需在隱私清單宣告理由；缺漏會被自動化檢查退件。
  - 自查：確認自家與各第三方 SDK 都附 `PrivacyInfo.xcprivacy`；用了 SDK 就看它有沒有提供，沒有的舊版 SDK 要升級。
- **ATT 追蹤（Guideline 5.1.2）**：若跨 App/網站追蹤使用者（含用 IDFA、多數廣告/分析 SDK），必須用 `ATTrackingManager` 顯示 App Tracking Transparency 彈窗，且要有 `NSUserTrackingUsageDescription`；在取得授權前就抓 IDFA/追蹤 → 拒。
  - 自查：接了廣告/歸因 SDK 就假設會觸發 ATT；確認彈窗在追蹤前出現、purpose string 存在。不追蹤就不要引入會追蹤的 SDK。
- **Sign in with Apple（Guideline 4.8）**：App 若提供「第三方或社群登入」（Google/Facebook/LINE 等），通常必須同時提供 Sign in with Apple 作為對等選項（少數例外：僅用自家帳號體系、企業內部、或該第三方登入是其核心功能）。漏了 → 拒。
  - 自查：畫面上有任何社群登入按鈕？有 → 加 Sign in with Apple；只有自家 email/密碼登入則不強制。
- **外部付費連結（Guideline 3.1.1）**：販售數位內容/訂閱要走 In-App Purchase；在 App 內放「到我們網站付費更便宜」的連結或引導繞過 IAP → 拒（規則因地區訴訟有變動，牽涉營收前以當下最新政策為準，不要憑記憶斷定）。
  - 自查：任何解鎖數位功能的付費點都用 StoreKit；實體商品/服務才可外部付款。
- **App 完成度/崩潰（Guideline 2.1）**：審核員實機點到 crash、佔位內容、壞連結 → 拒。自查：TestFlight 實機把主要流程走完一輪。
- **Demo 帳號缺失**：需登入才能用的 App，審核備註沒附可用測試帳號 → 卡審或拒。自查：登入類 App 一律在 App Review Information 填 demo 帳密。

## dSYM 與 crash 符號化

- release/Archive 預設把符號拆進 dSYM；未上傳 dSYM 的話線上 crash stack 全是十六進位位址，無法定位。
- [ ] 確認 `DEBUG_INFORMATION_FORMAT = dwarf-with-dsym`（release）。
- [ ] Crash 服務（Crashlytics/Sentry 等）或 App Store Connect 已收到對應版本的 dSYM；bitcode 已停用，dSYM 直接來自本地 Archive，CI 打包要記得把 dSYM 一併上傳。
- [ ] 症狀對照：線上 crash 全無符號 → 先查 dSYM 是否上傳（版本 build 號要對得上），不要先猜程式邏輯。

## release-only 差異（模擬器/debug 驗不出）

- **Optimization level**：release 是 `-O`，debug 是 `-Onone`。優化後未定義行為（讀未初始化記憶體、race）可能表現不同——只在 release 重現的怪 bug 先懷疑 race/未定義行為。
- **`assert` / `precondition` 失效**：`assert` 在 release 不執行；把「必要的檢查」寫在 `assert` 裡 → release 直接略過，該擋的沒擋。要 release 也生效用 `precondition`；`assert` 只放「開發期抓自己 bug」的檢查。
  - ❌ `assert(token != nil)` 當作正式的空值防護 → release 略過，後面直接崩。
  - ✅ 必要防護用 `guard let token else { return }` 或 `precondition`。
- **背景模式/背景任務**：`BGTaskScheduler`、背景定位、背景音訊等只有實機（且系統依電量/使用習慣調度）才驗得出；模擬器不觸發。實機驗 + 注意系統可能延遲或不執行。
- **記憶體/效能**：模擬器用 Mac 的記憶體與 CPU，實機資源緊得多——大圖/大清單的記憶體壓力、120Hz ProMotion 掉幀只有實機看得到。

## TestFlight 流程判準

- [ ] 內部測試（Internal）不需 Apple 審核、即時可裝，用來快速驗 release 級 build——**每個迭代至少跑一次 TestFlight 實機**，不要等上架前一晚才第一次打 release。
- [ ] 外部測試（External）首次需 App Review（比正式上架寬鬆但仍會退敷衍 purpose string）。
- [ ] 上傳後 build 要「處理」完成才可測；export compliance（加密宣告）沒填會卡在處理中。

## Versioning

- [ ] `CFBundleShortVersionString`（行銷版號，如 1.2.0）給使用者看；`CFBundleVersion`（build 號）每次上傳 App Store Connect **必須嚴格遞增**，同一版號重複的 build 會被拒收。
- [ ] 判別法：重傳一版（即使只改一行）就把 build 號 +1；忘了遞增是最常見的「白白浪費一輪上傳」。
- ❌ 修個小 bug 重新 Archive 上傳，`CFBundleVersion` 沿用上一版的 `42`——App Store Connect 直接拒收，這一輪上傳作廢。
- ✅ 每次上傳前把 build 號遞增（`42` → `43`），行銷版號視情況調整。

## release 排查決策樹

```
模擬器正常、實機/Archive/上架爆
├─ Archive/簽章階段失敗
│    → provisioning/憑證/entitlement 不符。對照 profile 能力與 .entitlements
├─ 實機一啟動就 crash（用敏感 API 時）
│    → 缺 purpose string。查 Info.plist NS...UsageDescription
├─ 只在 release build 重現的邏輯怪異
│    → optimization 暴露的 race/未定義行為，或 assert 被略過
├─ 背景功能實機不動
│    → 背景模式 entitlement/系統調度，實機長時間驗
├─ 線上 crash 無符號
│    → dSYM 未上傳
└─ 上架被拒
     → 對審核清單逐條：purpose string / 隱私清單 / ATT / SIWA / IAP / demo 帳號
```

## 常見錯誤

| 錯誤 | 後果 | 修法 |
|------|------|------|
| 「模擬器測過了」就上傳 | 簽章/entitlement/背景/optimization 問題全漏 | 實機 + TestFlight release 冒煙是硬條件 |
| purpose string 寫敷衍或留空 | crash 或 Guideline 5.1.1 被拒 | 每個敏感 API 寫清楚用途 |
| 用 `assert` 當正式防護 | release 略過，該擋沒擋 | 改 `guard`/`precondition` |
| 忘了遞增 CFBundleVersion | 上傳被拒，浪費一輪 | 每次上傳 build 號 +1 |
| dSYM 沒上傳 | 線上 crash 無法定位 | 確認 crash 服務收到對應版本 dSYM |
| 接社群登入沒加 Sign in with Apple | Guideline 4.8 被拒 | 有社群登入就補 SIWA |
