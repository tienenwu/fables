> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/android/references/release-checklist.md) · 繁體中文（正本 / canonical）

# Release 必查清單（release-checklist.md）

適用：出 release/AAB、改 build.gradle / proguard-rules.pro、排查「debug 正常 release 爆」。
核心事實：**minify、資源縮減、簽章、環境旗標全部只在 release 生效——debug 綠燈對這些零證據力。**

## R8 / 混淆（release-only crash 的第一嫌疑人）

**鐵則：凡經反射建構的類別，改動時 keep 規則同步改。** 反射的來源：
Gson/Moshi（非 codegen 模式）、Retrofit response model、Firebase/RemoteConfig 映射、JNI、XML 裡引用的類名、WebView JS interface。

- [ ] 新增/改名 API model 時，確認 proguard-rules.pro 覆蓋它：
  ```
  -keep class com.example.data.model.** { *; }   # 整包 keep model 目錄，勝過逐類補洞
  ```
  逐類 keep 會變成打地鼠：這次修 `CampaignInfo`，下次爆 `CampaignDetail`。
- [ ] Gson 場景加 `@SerializedName` 不等於安全——欄位名保住了，**無參建構子與類本身**仍可能被剝，keep 照加。可行則遷移 Moshi codegen / kotlinx.serialization（編譯期生成、免反射、免 keep）。
- [ ] 症狀對照：release 才出現 `ClassNotFoundException` / `NoSuchMethodException` / Gson 全 null 物件 / `AbstractMethodError` → 先查 mapping 檔（`app/build/outputs/mapping/release/`），不要先怪程式邏輯。
- [ ] crash 上報（Crashlytics 等）已上傳 mapping.txt，否則線上 stack trace 全是 `a.b.c`。

## 環境旗標與 Build Variant

- [ ] 全案搜手寫環境旗標（硬編碼的 staging 布林開關、`BASE_URL` 硬編碼、debug 專用開關）——確認 release 值正確。**手寫布林旗標是事故源**，正解是 buildConfigField/flavor 讓環境跟著 variant 走，人為忘記切就不可能發生。
- [ ] `android:debuggable`、日誌輸出（Timber tree / HttpLoggingInterceptor）在 release 已關——攔截器把含 token 的 request 全文印進 logcat 是真實資安事故。
- [ ] `applicationId` 與簽章 keystore 正確（upload key vs app signing key 分清楚；keystore 遺失 = 這個 app 再也不能更新，備份位置要確認）。

## 出版前逐條（機械檢查，全部要打勾）

- [ ] **用 release build 實測主要流程**：`./gradlew assembleRelease`（或 bundleRelease）裝到實機，跑登入、主要功能、與後端互動各一輪。這條沒做，上面 R8 節等於沒驗。
- [ ] `versionCode` 已遞增（忘了會被商店拒收，浪費一輪上傳）。
- [ ] targetSdk 符合 Play 當年度最低要求（每年 8 月底調升，過期無法更新上架）。
- [ ] 新增權限走一遍檢查：AndroidManifest 裡每個 `uses-permission` 都答得出「哪個功能需要它」——多餘的敏感權限（位置、簡訊）會觸發 Play 審查駁回。
- [ ] 依賴後端的新功能：**確認後端已部署到正式環境**——staging 測過 ≠ 正式環境存在，白畫面 lock 的典型成因。這是只有人知道的資訊，不確定就問，不要假設。
- [ ] ProGuard/R8 開著的前提下跑一次既有 UI 冒煙測試（或手動關鍵路徑），不是只跑 debug unit test。

## release-only bug 排查決策樹

```
debug 正常、release 爆
├─ crash（ClassNotFound / NoSuchMethod / 反序列化全 null）
│    → 99% R8。查 mapping、加 keep、release build 重驗
├─ 行為不同（連錯環境、功能被關）
│    → 環境旗標/BuildConfig。全案搜旗標，對照 variant 設定
├─ 畫面白/資源缺
│    → shrinkResources 移了動態引用的資源 → keep.xml 宣告
└─ 只有特定機型/安裝來源爆
     → App Bundle 拆分（語言/ABI split）→ bundletool 產 universal apk 重現
```

## 常見錯誤

| 錯誤 | 後果 | 修法 |
|------|------|------|
| 「debug 測過了」就出 release | R8/旗標問題全數漏網 | release 實機冒煙測試是硬條件 |
| minifyEnabled 一直關著「避免麻煩」 | APK 肥大、程式碼裸奔 | 開著並維護 keep 規則，成本一次付清 |
| 上架前一晚才第一次打 release | 問題全擠在死線 | 每個迭代至少打一次 release 驗證 |
| 忽略 lint release 報告 | `NewApi` 崩在舊機型 | lintVitalRelease 的 error 必須清零 |
