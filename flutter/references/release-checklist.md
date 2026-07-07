> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/flutter/references/release-checklist.md) · 繁體中文（正本 / canonical）

# Release 必查清單（release-checklist.md）

適用：出 release、上架、加依賴套件、排查「debug 正常 release 爆」。
核心事實：**tree shaking、obfuscation、`assert` 剝除、簽章、purpose string 缺失全部只在 release/上架才爆——debug 綠燈對這些零證據力，且兩平台要各驗一次。**

## 出版前逐條（機械檢查，全部打勾）

- [ ] **release mode 實機冒煙**（硬條件）：`flutter build apk --release`（或 appbundle）與 `flutter build ipa`，各裝真機跑登入、主流程、與後端互動一輪。**兩平台各一次**。這條沒做，下面 R8/tree shaking 節等於沒驗。
- [ ] 效能驗收在 **profile** 量：`flutter run --profile` + DevTools timeline，關鍵頁無持續掉 frame（見 widgets-performance §jank）。debug 數字不採信。
- [ ] `flutter analyze` 零 error；既有 widget/unit test 全綠。
- [ ] 加了 `--obfuscate --split-debug-info=<dir>` 且符號檔按版本存檔（見 platform-build §4）。

## versioning（兩平台對應）

- [ ] `pubspec.yaml` 的 `version: x.y.z+n`——`x.y.z` 是 versionName、`+n` 是 build number。
- [ ] 確認它正確映射兩平台：Android `versionCode = n`（必須遞增，否則商店拒收）、iOS `CFBundleVersion = n`。用 flutter 預設流程時會自動帶入，但若原生端曾手動改過 `build.gradle` / Xcode，要核對沒有各走各的。
- ❌ 只改了 `pubspec` 的 `x.y.z` 忘了進 `+n`——兩邊 build number 沒動，上傳被拒或覆蓋不了舊版。
- ✅ 每次出版 `+n` 遞增，一個 build number 對應一次上傳。

## Android 端

- [ ] **簽章**：`key.properties` + keystore 設好，`buildTypes.release` 用的是 release 簽章不是 debug。keystore/上傳金鑰**遺失 = 這個 app 再也無法更新**，備份位置要確認。
- [ ] **R8/minify 與原生 plugin**：Flutter 專案的 Dart 由 AOT 處理，但 **Android 原生層（plugin、你寫的 Kotlin/Java、Gson 等反射庫）仍走 R8**。凡經反射建構的原生類別，`android/app/proguard-rules.pro` 要 keep，否則 release-only crash。plugin 通常自帶 consumer rules，但你自己寫的原生 model 要自己 keep。
- [ ] native debug symbols 上傳（Play Console 要求，供原生 crash 符號化）。
- ❌ 用 debug 簽章出的 apk 上傳 Play——被拒；或本地測完忘了它是 debug 簽章。
- ✅ `flutter build appbundle --release` 後確認產物走 release 簽章再上傳。

## iOS 端

- [ ] **簽章**：Bundle ID、Signing Team、憑證與 provisioning profile 正確（Xcode Signing & Capabilities）；App Store distribution profile 不是 development。
- [ ] **purpose strings**：每個用到的敏感能力，`Info.plist` 有對應描述（`NSCameraUsageDescription`、`NSLocationWhenInUseUsageDescription`…）。**缺 = 使用時直接 crash**，且審查會因描述空泛駁回。
- [ ] 用到的 capability（推播、背景模式、Sign in with Apple）在 Xcode 與 Apple Developer 後台都開了。
- ❌ Android 側加了定位權限就以為完成——iOS 沒補 plist purpose string，一觸發定位就閃退且無法上架。
- ✅ 敏感能力 Android manifest 與 iOS plist **兩份都補**，各自實機驗。

## 加依賴套件的審查判準（加之前查，不是出事後）

**判準：一個 plugin 要進 `pubspec`，逐項查 pub.dev 頁面：**
1. **Pub Points / Popularity / Likes**——分數低或極冷門要提高警覺（不是絕對，但要多看）。
2. **最後更新日期**——超過 ~1 年沒動、或不相容當前 Flutter/Dart SDK → 高風險，找替代。
3. **平台支援標籤**——確認涵蓋你要出的每個平台（見 platform-build §5），別假設「Flutter 套件都跨平台」。
4. **原生端實作品質**——需要原生能力的 plugin，快掃它的 Android/iOS 原生碼與 open issues：有沒有一堆「release crash」「iOS 不 work」未解 issue。
5. **官方 / verified publisher 優先**（flutter.dev、dart.dev、Google、知名組織）勝過個人一次性套件。

- ❌ 為一個小功能引入最後更新在兩年前、只支援 Android 的個人 plugin——iOS build 掛或 runtime 缺實作，且無人維護。
- ✅ 優先選 verified publisher、近期更新、平台齊全者；找不到就評估自寫 platform channel 的成本，而非硬用死套件。

## release-only bug 排查決策樹

```
debug 正常、release 爆
├─ NoSuchMethodError / 型別找不到 / 反射失敗
│    → tree shaking 移了只被字串/反射引用的符號 → 顯式引用或 codegen，release 重驗
├─ 某段邏輯沒執行、行為變了
│    → 邏輯誤寫進被剝除的 assert() → 移到正常語句
├─ 一開某功能就 crash（相機/定位…）
│    → iOS 缺 Info.plist purpose string / Android 缺權限宣告
├─ 原生層 ClassNotFound / Gson 全 null
│    → Android R8 剝了反射類 → proguard-rules.pro 加 keep
└─ crash stack 全亂碼
     → obfuscate 沒配 split-debug-info / 符號檔沒存 → 補存，flutter symbolize
```

## 常見錯誤

| 錯誤 | 後果 | 修法 |
|------|------|------|
| 「debug 跑順」就上架 | tree shaking/簽章/plist 問題全漏 | release 兩平台實機冒煙是硬條件 |
| 只出/只測一個平台 | 另一平台 release 才發現掛 | 每次 release 兩平台都打都測 |
| 上架前一晚才第一次打 release | 問題全擠死線 | 每個迭代至少打一次 release |
| obfuscate 不存符號檔 | 線上 crash 永遠讀不懂 | split-debug-info 按版本存檔 |
