> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/flutter/references/release-checklist.md) · English mirror

# Release Checklist (release-checklist.md)

Applies to: shipping release, store submission, adding a dependency, triaging "fine in debug, crashes in release".
Core fact: **tree shaking, obfuscation, `assert` stripping, signing, and missing purpose strings all blow up only in release/submission — a debug green light has zero evidentiary value for these, and each platform must be verified separately.**

## Pre-Submission, Item by Item (mechanical check, tick every box)

- [ ] **Release-mode real-device smoke test** (hard requirement): `flutter build apk --release` (or appbundle) and `flutter build ipa`, install each on a real device and run login, main flow, and a round of backend interaction. **Once per platform.** Without this, the R8/tree-shaking sections below count as unverified.
- [ ] Performance acceptance measured in **profile**: `flutter run --profile` + DevTools timeline; key pages have no sustained dropped frames (see widgets-performance §jank). Debug numbers are not trusted.
- [ ] `flutter analyze` zero errors; all existing widget/unit tests green.
- [ ] Added `--obfuscate --split-debug-info=<dir>` and archived symbol files by version (see platform-build §4).

## versioning (corresponding across both platforms)

- [ ] `pubspec.yaml`'s `version: x.y.z+n` — `x.y.z` is versionName, `+n` is the build number.
- [ ] Confirm it maps correctly to both platforms: Android `versionCode = n` (must increment, or the store rejects it), iOS `CFBundleVersion = n`. The flutter default flow carries these in automatically, but if the native side ever manually edited `build.gradle` / Xcode, verify they haven't drifted apart.
- ❌ Only bumped `pubspec`'s `x.y.z` and forgot to advance `+n` — the build number didn't move on either side; upload is rejected or can't override the old build.
- ✅ Increment `+n` every release; one build number per upload.

## Android Side

- [ ] **Signing**: `key.properties` + keystore set up, and `buildTypes.release` uses the release signing, not debug. Losing the keystore/upload key **= this app can never be updated again**; confirm the backup location.
- [ ] **R8/minify and native plugins**: a Flutter project's Dart is handled by AOT, but the **Android native layer (plugins, your Kotlin/Java, reflection libraries like Gson) still goes through R8**. Any native class constructed via reflection must be kept in `android/app/proguard-rules.pro`, or you get a release-only crash. Plugins usually ship their own consumer rules, but your own native models you must keep yourself.
- [ ] Native debug symbols uploaded (Play Console requires it, for native crash symbolication).
- ❌ Uploading an apk built with the debug signing to Play — rejected; or you finish local testing and forget it's debug-signed.
- ✅ After `flutter build appbundle --release`, confirm the artifact uses the release signing before uploading.

## iOS Side

- [ ] **Signing**: Bundle ID, Signing Team, certificate, and provisioning profile correct (Xcode Signing & Capabilities); App Store distribution profile, not development.
- [ ] **purpose strings**: for every sensitive capability used, `Info.plist` has the corresponding description (`NSCameraUsageDescription`, `NSLocationWhenInUseUsageDescription`…). **Missing = instant crash on use**, and review will reject vague descriptions.
- [ ] Every capability used (push, background modes, Sign in with Apple) is enabled both in Xcode and in the Apple Developer portal.
- ❌ Adding location permission on the Android side and assuming you're done — iOS didn't get its plist purpose string, so location triggers an instant crash and can't be shipped.
- ✅ For sensitive capabilities, **add both** the Android manifest and the iOS plist, and verify each on a real device.

## Review Criteria for Adding a Dependency (check before adding, not after it breaks)

**Criterion: before a plugin goes into `pubspec`, check its pub.dev page item by item:**
1. **Pub Points / Popularity / Likes** — low scores or extreme obscurity warrant heightened caution (not absolute, but look harder).
2. **Last update date** — untouched for over ~1 year, or incompatible with the current Flutter/Dart SDK → high risk, find an alternative.
3. **Platform support labels** — confirm it covers every platform you ship (see platform-build §5); don't assume "all Flutter packages are cross-platform".
4. **Native implementation quality** — for a plugin that needs native capabilities, quickly scan its Android/iOS native code and open issues: are there a pile of unresolved "release crash" / "doesn't work on iOS" issues.
5. **Prefer official / verified publisher** (flutter.dev, dart.dev, Google, well-known organizations) over a one-off personal package.

- ❌ Pulling in a personal, Android-only plugin last updated two years ago for a small feature — the iOS build breaks or lacks a runtime implementation, and no one maintains it.
- ✅ Prefer verified publisher, recently updated, full platform coverage; if none exists, weigh the cost of writing your own platform channel rather than forcing a dead package.

## Release-Only Bug Triage Decision Tree

```
fine in debug, crashes in release
├─ NoSuchMethodError / type-not-found / reflection fails
│    → tree shaking removed symbols referenced only by string/reflection → reference explicitly or codegen, re-verify in release
├─ some logic doesn't run, behavior changed
│    → logic mistakenly written into a stripped assert() → move it to a normal statement
├─ crashes the moment a feature opens (camera/location…)
│    → iOS missing Info.plist purpose string / Android missing permission declaration
├─ native layer ClassNotFound / Gson all null
│    → Android R8 stripped the reflection class → add keep to proguard-rules.pro
└─ crash stack all garbage
     → obfuscate not paired with split-debug-info / symbol file not saved → save it, flutter symbolize
```

## Common Mistakes

| Mistake | Consequence | Fix |
|------|------|------|
| Shipping because "debug runs smoothly" | tree shaking/signing/plist problems all slip through | Release real-device smoke test on both platforms is a hard requirement |
| Building/testing only one platform | The other platform breaks only in release | Build and test both platforms every release |
| First release build the night before submission | All problems pile up against the deadline | Build release at least once every iteration |
| obfuscate without saving the symbol file | Production crashes forever unreadable | Archive split-debug-info by version |
