> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/flutter/references/platform-build.md) · 繁體中文（正本 / canonical）

# 平台與 Build Mode 判準（platform-build.md）

適用：碰原生 API、寫 platform channel、排查「debug 正常 release 爆」、決定要不要支援 web/desktop。

## 1. 三種 build mode 的差異與證據力（Flutter 最大的弱模型陷阱）

| | debug | profile | release |
|--|-------|---------|---------|
| 編譯 | **JIT**（含 warmup） | **AOT** | **AOT** |
| `assert` | 執行 | **剝除** | **剝除** |
| tree shaking | 否 | 是 | 是（更積極） |
| hot reload | 有 | 無 | 無 |
| DevTools 效能量測 | 失真（別用） | **準（用這個）** | 無 service extension |
| 對應驗證用途 | 開發、UI 邏輯 | **量效能** | **上架、release-only bug** |

**證據力鐵則：**
- **效能數字只有 profile 算數**——debug 的 JIT warmup 與額外檢查讓數字慢數倍且抖動，拿 debug 數字調效能等於調噪音。
- **release 才會出現、debug 一定驗不出的 bug**：
  1. **tree shaking 掉符號**——只被反射或「字串拼類名」引用的 code 被當死碼移除，release 才 `NoSuchMethodError` / 找不到型別。Dart 反射能力本就受限，靠字串動態取用的寫法在 AOT 下很脆。
  2. **`assert` 消失**——把邏輯寫進 `assert(...)`（副作用！）的話，release 直接不執行，行為改變。
  3. **timing 差異**——AOT 更快，debug 藏著的 race / 初始化順序問題在 release 抖出來。
- ❌ 「`flutter run`（debug）跑順、也沒 crash，可以出版」——上面三類問題 debug 全數漏網。
- ✅ 效能疑慮 → `--profile`；上架前 → `--release` 實機冒煙，兩平台各一次。

## 2. platform channel 判準

**先問：這件事有現成、維護良好的 plugin 嗎？** 有就用（見 release-checklist §套件），別自己寫原生。真正要自己寫 channel 的情境：無現成 plugin、或要呼叫 app 專屬的原生 SDK。

- `MethodChannel` 一問一答；連續事件流（sensor、定位串流）用 `EventChannel`。
- **錯誤處理**：原生端要用平台的錯誤機制回傳（Android `result.error(...)` / iOS `FlutterError`），Dart 端 `try/catch` 抓 `PlatformException`，並處理 `MissingPluginException`（channel 名打錯或原生未註冊）。
- ❌ 原生端出錯直接 `result.success(null)`——Dart 端無法區分「成功但空」與「失敗」，錯誤被吞。
- ✅ 原生 `result.error("PERMISSION_DENIED", msg, null)`，Dart 端對 code 分支處理——失敗是可辨識的事實。
- **執行緒**：Android 的 `MethodChannel` handler 在 platform main thread，重工作要自己切背景再切回主緒回 result；iOS handler 在 main thread 同理。channel 名兩端字串必須完全一致。
- 改了原生端或加了 plugin 後 `MissingPluginException` → 先 `flutter clean` 再 full restart（不是 hot reload，原生註冊不會熱更）。

## 3. 兩平台差異陷阱清單

| 陷阱 | Android | iOS |
|------|---------|-----|
| 權限宣告 | `AndroidManifest.xml` 的 `<uses-permission>` | `Info.plist` 的 purpose string（`NSCameraUsageDescription`…）**必填，缺了直接 crash** |
| 執行期權限 | runtime request（Android 6+） | 首次使用彈窗，描述文案來自 plist |
| 網路明文 | `usesCleartextTraffic` | **ATS** 預設禁 http，要例外得改 plist |
| 最低版本 | `minSdkVersion`（plugin 常拉高它） | `platform :ios, 'x.y'`（Podfile） |
| 返回手勢/安全區 | 系統返回鍵 | 無實體返回、瀏海/Home indicator SafeArea |

- ❌ 只在 `AndroidManifest` 加相機權限就以為好了——iOS 少了 `NSCameraUsageDescription`，一開相機就閃退。
- ✅ 每個敏感能力**兩份都補**：Android manifest + iOS plist purpose string，且各自實機測一次。
- ❌ 呼叫 `http://` API，Android 測沒事——iOS ATS 擋掉，release 才發現連不上。

## 4. obfuscation 與 crash 符號化

- 出 release 時加 `--obfuscate --split-debug-info=<dir>`：混淆 Dart 符號並把符號表輸出到目錄。
- ❌ 只加 `--obfuscate` 不加 `--split-debug-info`——線上 crash stack 全是亂碼且**無法還原**，等於瞎了。
- ✅ 兩個一起，把 `<dir>` 的符號檔**按 version 存檔**；線上 crash 用 `flutter symbolize` 還原。symbol 檔遺失 = 那版的 crash 永遠讀不懂。
- Android 若走 Play App Signing + R8，另需上傳 native debug symbols（見 release-checklist §Android）。

## 5. web / desktop 支援的現實判準

**判準：承諾支援某平台前，逐項確認你用到的每個 plugin 都支援它，且該平台的差異你願意維護。**
- 很多熱門 plugin（藍牙、原生分享、部分相機功能）**沒有 web/desktop 實作**——編譯過但 runtime `UnimplementedError` 或 `MissingPluginException`。
- web 額外現實：無檔案系統直接存取、`dart:io` 不可用、首包體積、SEO/深連結、CanvasKit vs HTML renderer 取捨。
- ❌ 「Flutter 是跨平台，順手也出個 web 版」——沒查 plugin 支援就承諾，上線才發現核心功能在 web 全掛。
- ✅ 先列出所有 plugin 的 platform support（pub.dev 頁面有標），有缺口就先講清楚「web 不支援 X」，別默默承諾。

## 常見錯誤

| 錯誤 | 後果 | 修法 |
|------|------|------|
| 用 debug build 量效能並下結論 | 數字失真，優化方向錯 | 只在 `--profile` 量 |
| 邏輯寫進 `assert()` 的副作用 | release 剝除，行為變 | 副作用寫在正常語句，assert 只做檢查 |
| 靠字串動態取類名/反射 | release tree shaking 移除，找不到 | 顯式引用或用 codegen |
| channel 名兩端不一致 | MissingPluginException | 抽成共用常數，兩端引用同一字串 |
