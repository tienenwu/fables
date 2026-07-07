> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/flutter/references/platform-build.md) · English mirror

# Platform & Build Mode Criteria (platform-build.md)

Applies to: touching native APIs, writing platform channels, triaging "fine in debug, crashes in release", deciding whether to support web/desktop.

## 1. The Three Build Modes: Differences and Evidentiary Value (Flutter's biggest weak-model trap)

| | debug | profile | release |
|--|-------|---------|---------|
| Compilation | **JIT** (incl. warmup) | **AOT** | **AOT** |
| `assert` | runs | **stripped** | **stripped** |
| tree shaking | no | yes | yes (more aggressive) |
| hot reload | yes | no | no |
| DevTools performance measurement | distorted (don't use) | **accurate (use this)** | no service extension |
| What it verifies | development, UI logic | **measure performance** | **store submission, release-only bugs** |

**Iron rule of evidentiary value:**
- **Only profile performance numbers count** — debug's JIT warmup and extra checks make numbers several times slower and jittery; tuning performance off debug numbers equals tuning noise.
- **Bugs that appear only in release and that debug can never catch:**
  1. **Tree shaking removes symbols** — code referenced only via reflection or "string-concatenated class names" is treated as dead code and removed; only in release do you get `NoSuchMethodError` / type-not-found. Dart's reflection is inherently limited, and code that dynamically resolves things by string is very fragile under AOT.
  2. **`assert` disappears** — if you write logic into `assert(...)` (a side effect!), release simply doesn't run it, and behavior changes.
  3. **Timing differences** — AOT is faster; races / initialization-order issues hidden in debug shake out in release.
- ❌ "`flutter run` (debug) is smooth and doesn't crash, we can ship" — all three classes of problem above slip through debug.
- ✅ Performance concern → `--profile`; before submission → `--release` real-device smoke test, once per platform.

## 2. platform channel Criteria

**First ask: is there an existing, well-maintained plugin for this?** If so, use it (see release-checklist §packages); don't write native yourself. The situations where you really must write your own channel: no existing plugin, or you must call an app-specific native SDK.

- `MethodChannel` is request/response; a continuous event stream (sensor, location stream) uses `EventChannel`.
- **Error handling**: the native side must return errors via the platform's error mechanism (Android `result.error(...)` / iOS `FlutterError`); the Dart side uses `try/catch` to catch `PlatformException`, and also handles `MissingPluginException` (channel name typo'd or native not registered).
- ❌ Native side hits an error and just calls `result.success(null)` — the Dart side cannot distinguish "success but empty" from "failure"; the error is swallowed.
- ✅ Native `result.error("PERMISSION_DENIED", msg, null)`, Dart side branches on the code — failure is an identifiable fact.
- **Threading**: Android's `MethodChannel` handler runs on the platform main thread; heavy work must be moved to a background thread yourself and switched back to the main thread to return the result. iOS handler is on the main thread, same principle. The channel name strings on both ends must match exactly.
- After changing the native side or adding a plugin, `MissingPluginException` → `flutter clean` first, then full restart (not hot reload; native registration is not hot-updated).

## 3. Two-Platform Difference Trap List

| Trap | Android | iOS |
|------|---------|-----|
| Permission declaration | `<uses-permission>` in `AndroidManifest.xml` | purpose string in `Info.plist` (`NSCameraUsageDescription`…) **required; missing = instant crash** |
| Runtime permission | runtime request (Android 6+) | first-use dialog; description text comes from the plist |
| Cleartext networking | `usesCleartextTraffic` | **ATS** forbids http by default; exceptions require editing the plist |
| Minimum version | `minSdkVersion` (plugins often raise it) | `platform :ios, 'x.y'` (Podfile) |
| Back gesture / safe area | system back button | no physical back; notch/Home indicator SafeArea |

- ❌ Adding camera permission only in `AndroidManifest` and assuming you're done — iOS lacking `NSCameraUsageDescription` crashes the moment the camera opens.
- ✅ For every sensitive capability **add both**: Android manifest + iOS plist purpose string, and real-device test each once.
- ❌ Calling an `http://` API, tested fine on Android — iOS ATS blocks it, and you only discover the connection failure in release.

## 4. Obfuscation & Crash Symbolication

- When building release, add `--obfuscate --split-debug-info=<dir>`: obfuscate Dart symbols and output the symbol table to a directory.
- ❌ Adding only `--obfuscate` without `--split-debug-info` — production crash stacks are all garbage and **cannot be restored**; you are blind.
- ✅ Both together, and **archive the symbol files in `<dir>` by version**; restore production crashes with `flutter symbolize`. Losing the symbol file = crashes from that version are forever unreadable.
- If Android uses Play App Signing + R8, you additionally need to upload native debug symbols (see release-checklist §Android).

## 5. Reality Criteria for web / desktop Support

**Criterion: before promising support for a platform, confirm item by item that every plugin you use supports it, and that you are willing to maintain that platform's differences.**
- Many popular plugins (Bluetooth, native share, some camera features) **have no web/desktop implementation** — they compile but throw `UnimplementedError` or `MissingPluginException` at runtime.
- Additional web reality: no direct filesystem access, `dart:io` unavailable, initial bundle size, SEO/deep links, CanvasKit vs HTML renderer tradeoff.
- ❌ "Flutter is cross-platform, might as well ship a web version too" — promising without checking plugin support, then discovering after launch that core features are all broken on web.
- ✅ List every plugin's platform support first (marked on the pub.dev page); if there's a gap, state up front "web does not support X" rather than silently promising.

## Common Mistakes

| Mistake | Consequence | Fix |
|------|------|------|
| Measuring performance on a debug build and concluding from it | Distorted numbers, wrong optimization direction | Measure only under `--profile` |
| Side effects written into `assert()` logic | Stripped in release, behavior changes | Put side effects in normal statements; assert only checks |
| Resolving class names / reflection dynamically via strings | Release tree shaking removes them, not found | Reference explicitly or use codegen |
| Channel name mismatched between the two ends | MissingPluginException | Extract into a shared constant, reference the same string on both ends |
