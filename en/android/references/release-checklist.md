> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/android/references/release-checklist.md) · English mirror

# Release Mandatory Checklist (release-checklist.md)

Applies to: shipping a release/AAB, changing build.gradle / proguard-rules.pro, investigating "fine in debug, blows up in release".
Core fact: **minify, resource shrinking, signing, and environment flags all take effect only in release — a green debug light is zero evidence for any of these.**

## R8 / Obfuscation (Prime Suspect for Release-Only Crashes)

**Iron rule: for every class constructed via reflection, change the keep rules in lockstep when the class changes.** Sources of reflection:
Gson/Moshi (non-codegen mode), Retrofit response models, Firebase/RemoteConfig mappings, JNI, class names referenced in XML, WebView JS interfaces.

- [ ] When adding/renaming an API model, confirm proguard-rules.pro covers it:
  ```
  -keep class com.example.data.model.** { *; }   # keep the whole model directory, beats patching class by class
  ```
  Per-class keep becomes whack-a-mole: this time you fix `CampaignInfo`, next time `CampaignDetail` blows up.
- [ ] Adding `@SerializedName` in a Gson scenario does not equal safe — the field name is preserved, but the **no-arg constructor and the class itself** can still be stripped, so add the keep anyway. Where feasible, migrate to Moshi codegen / kotlinx.serialization (generated at compile time, no reflection, no keep needed).
- [ ] Symptom cross-reference: `ClassNotFoundException` / `NoSuchMethodException` / all-null Gson objects / `AbstractMethodError` appearing only in release → check the mapping file first (`app/build/outputs/mapping/release/`), don't blame program logic first.
- [ ] Crash reporting (Crashlytics etc.) has uploaded mapping.txt, otherwise the online stack traces are all `a.b.c`.

## Environment Flags and Build Variants

- [ ] Search the whole codebase for hand-written environment flags (hardcoded staging boolean switches, hardcoded `BASE_URL`, debug-only switches) — confirm the release values are correct. **Hand-written boolean flags are an accident source**; the right answer is buildConfigField/flavor so the environment follows the variant, making it impossible to forget to switch.
- [ ] `android:debuggable` and log output (Timber tree / HttpLoggingInterceptor) are off in release — an interceptor printing the full text of a token-bearing request into logcat is a real security incident.
- [ ] `applicationId` and the signing keystore are correct (keep the upload key vs the app signing key straight; a lost keystore = this app can never be updated again, so confirm the backup location).

## Pre-Publish Item-by-Item (Mechanical Check, All Must Be Ticked)

- [ ] **Actually test the main flows on a release build**: `./gradlew assembleRelease` (or bundleRelease), install on a real device, and run login, main features, and backend interaction once each. Without this item, the R8 section above is unverified.
- [ ] `versionCode` has been incremented (forget it and the store rejects it, wasting an upload round).
- [ ] targetSdk meets Play's minimum requirement for the year (raised at the end of every August; once expired you can't update or publish).
- [ ] Run a check over any newly added permissions: every `uses-permission` in AndroidManifest can answer "which feature needs it" — a superfluous sensitive permission (location, SMS) triggers a Play review rejection.
- [ ] For a new feature that depends on the backend: **confirm the backend is deployed to production** — tested in staging ≠ it exists in production, the classic cause of a white-screen lock. This is information only a human knows; if unsure, ask — don't assume.
- [ ] Run the existing UI smoke test once with ProGuard/R8 on (or the manual critical path), not just the debug unit tests.

## Release-Only Bug Investigation Decision Tree

```
fine in debug, blows up in release
├─ crash (ClassNotFound / NoSuchMethod / all-null deserialization)
│    → 99% R8. Check mapping, add keep, re-verify on a release build
├─ different behavior (connects to wrong environment, feature turned off)
│    → environment flag/BuildConfig. Search the whole codebase for flags, cross-check the variant config
├─ white screen / missing resource
│    → shrinkResources removed a dynamically-referenced resource → declare it in keep.xml
└─ blows up only on a specific device/install source
     → App Bundle split (language/ABI split) → produce a universal apk with bundletool to reproduce
```

## Common Mistakes

| Mistake | Consequence | Fix |
|---------|-------------|-----|
| Shipping a release because "it was tested in debug" | R8/flag problems all slip through | A release on-device smoke test is a hard requirement |
| Keeping minifyEnabled off "to avoid trouble" | Bloated APK, code laid bare | Keep it on and maintain the keep rules, pay the cost once |
| Building a release for the first time the night before publishing | Every problem crammed against the deadline | Build a release to verify at least once per iteration |
| Ignoring the lint release report | `NewApi` crashes on old devices | lintVitalRelease errors must be zeroed out |
