> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/ios/references/release-checklist.md) · English mirror

# Release Checklist (release-checklist.md)

Applies to: shipping to TestFlight/App Store, changing signing or entitlements, diagnosing "fine in the simulator, blows up only on device/Archive/at ship time."
Core fact: **signing, provisioning, entitlement, release optimization, `assert` being stripped, and background modes all take effect only on device release/Archive — a green simulator debug run has zero evidential value for any of these.**
Compose parallel: signing/provisioning here ≈ Android's keystore/signing, review rejection ≈ Play policy rejection, but iOS's human review is stricter and its reasons more trivial — a single purpose-string sentence can get a whole version bounced.

## Signing and Provisioning (prime suspect for "only Archive blows up")

**When Automatically manage signing can be trusted, and when it can't:**
- ✅ Individual/small team, only standard capabilities (no special entitlement), Xcode logged into the right team → turning on automatic is the least effort.
- ❌ You need precise control over provisioning (enterprise account, App Group shared across multiple targets, a specific push environment, signing on CI) → use manual + explicitly specify the profile; automatic will grab the wrong profile on CI or when switching accounts.
- **How to tell**: any time an entitlement is involved (Push, App Groups, iCloud, Sign in with Apple, background modes), confirm the profile genuinely contains that capability — automatic sometimes silently produces a profile missing a new entitlement, and it only crashes on device.

**Common provisioning error reference:**

| Error message/symptom | Real cause | Check ahead of time |
|-----------------------|------------|---------------------|
| `No profiles for 'bundle.id' were found` | Bundle ID not registered in the portal, or wrong team | Before Archive, confirm the Bundle ID exists under the correct team |
| Device crash or silent feature failure after adding Push/App Group | Profile doesn't contain the new entitlement | After changing an entitlement, regenerate the profile and verify on device |
| `Provisioning profile doesn't include signing certificate` | Certificate expired or not on this machine | Confirm the certificate's validity and that the private key is in Keychain |
| TestFlight upload rejected: entitlement mismatch | The entitlements file is inconsistent with the profile's capabilities | Cross-check `.entitlements` against the App ID capabilities in the portal |

## High-Frequency App Store Rejection Reasons (each spells out: why Apple rejects + how to check ahead)

- **Missing or lazy purpose string (Guideline 5.1.1, highest frequency)**: if you use camera/photos/location/microphone/contacts/tracking etc., a missing corresponding `NS...UsageDescription` in `Info.plist` crashes outright (the system can't find the string when it needs to display it); a lazy string like "needs camera" gets human-rejected for "not explaining the specific purpose."
  - Check: list every sensitive API you use, confirm one by one that the plist has the matching key, and that the string clearly states "why, and what for." An empty string is the same as writing nothing.
  - ❌ `NSCameraUsageDescription = "Requires camera permission"` — restates the permission name, doesn't state the use; human-rejected under Guideline 5.1.1.
  - ✅ `NSCameraUsageDescription = "Used to scan the QR code on a receipt to auto-fill the amount"` — states the specific use clearly; the reviewer gets it at a glance.
- **Privacy Manifest (`PrivacyInfo.xcprivacy`)**: the app and third-party SDKs using a "Required Reason API" (e.g. `UserDefaults`, file timestamp, system boot time) must declare the reason in the privacy manifest; a missing one gets bounced by automated checks.
  - Check: confirm your own code and each third-party SDK ship a `PrivacyInfo.xcprivacy`; for an SDK you use, see whether it provides one — an older SDK that doesn't must be upgraded.
- **ATT tracking (Guideline 5.1.2)**: if you track users across apps/websites (including via IDFA, most ad/analytics SDKs), you must show the App Tracking Transparency prompt via `ATTrackingManager`, and you must have an `NSUserTrackingUsageDescription`; grabbing the IDFA/tracking before authorization → rejected.
  - Check: if you've integrated an ad/attribution SDK, assume it will trigger ATT; confirm the prompt appears before tracking and that the purpose string exists. If you don't track, don't pull in an SDK that does.
- **Sign in with Apple (Guideline 4.8)**: if the app offers "third-party or social login" (Google/Facebook/LINE etc.), it usually must also offer Sign in with Apple as an equivalent option (few exceptions: uses only your own account system, internal enterprise, or that third-party login is its core feature). Miss it → rejected.
  - Check: any social login button on screen? If yes → add Sign in with Apple; if only your own email/password login, it's not mandatory.
- **External payment links (Guideline 3.1.1)**: selling digital content/subscriptions must go through In-App Purchase; putting a link or steering to "it's cheaper to pay on our website" to bypass IAP → rejected (the rules have shifted due to regional litigation; before anything touching revenue, go by the latest current policy, don't rule from memory).
  - Check: any payment point that unlocks a digital feature uses StoreKit; only physical goods/services may use external payment.
- **App completeness/crashes (Guideline 2.1)**: the reviewer taps into a crash, placeholder content, or a broken link on a real device → rejected. Check: run the main flows through once on a real device via TestFlight.
- **Missing demo account**: an app that requires login, with no usable test account in the review notes → stuck in review or rejected. Check: for login-type apps, always fill in demo credentials under App Review Information.

## dSYM and Crash Symbolication

- release/Archive by default splits symbols into the dSYM; if the dSYM isn't uploaded, the production crash stack is all hexadecimal addresses and can't be located.
- [ ] Confirm `DEBUG_INFORMATION_FORMAT = dwarf-with-dsym` (release).
- [ ] The crash service (Crashlytics/Sentry etc.) or App Store Connect has received the dSYM for the corresponding version; bitcode is disabled, so the dSYM comes directly from the local Archive — a CI build must remember to upload the dSYM alongside.
- [ ] Symptom reference: production crashes with no symbols at all → first check whether the dSYM was uploaded (the version build number must match), don't first guess at program logic.

## Release-only Differences (unverifiable in simulator/debug)

- **Optimization level**: release is `-O`, debug is `-Onone`. Undefined behavior after optimization (reading uninitialized memory, a race) may behave differently — a weird bug that reproduces only in release should first be suspected as a race/undefined behavior.
- **`assert` / `precondition` being stripped**: `assert` doesn't execute in release; putting a "necessary check" inside `assert` → release skips it entirely and the thing you meant to block isn't blocked. For it to take effect in release too, use `precondition`; `assert` is only for "catch my own bug during development" checks.
  - ❌ `assert(token != nil)` used as a real nil guard → release skips it, and it crashes right after.
  - ✅ Use `guard let token else { return }` or `precondition` for a necessary guard.
- **Background modes/background tasks**: `BGTaskScheduler`, background location, background audio etc. are only verifiable on a real device (and the system schedules them by battery/usage habits); the simulator doesn't trigger them. Verify on device + note the system may delay or skip execution.
- **Memory/performance**: the simulator uses the Mac's memory and CPU, and a real device's resources are far tighter — memory pressure from large images/large lists, and 120Hz ProMotion dropped frames, are only visible on device.

## TestFlight Flow Judgment

- [ ] Internal testing needs no Apple review and installs instantly, for quickly verifying a release-level build — **run at least one TestFlight device pass per iteration**, don't wait until the night before shipping to build release for the first time.
- [ ] External testing needs App Review on first submission (looser than a full App Store release, but still bounces a lazy purpose string).
- [ ] After upload, a build must finish "processing" before it can be tested; if export compliance (the encryption declaration) isn't filled in, it gets stuck in processing.

## Versioning

- [ ] `CFBundleShortVersionString` (the marketing version, e.g. 1.2.0) is user-facing; `CFBundleVersion` (the build number) **must strictly increase** on every upload to App Store Connect — a build with a duplicate of the same number is rejected on receipt.
- [ ] How to tell: any re-upload of a version (even a one-line change) means bumping the build number +1; forgetting to increment is the most common "wasted a whole upload round for nothing."
- ❌ Fixing a small bug, re-Archiving and uploading, `CFBundleVersion` reusing the previous version's `42` — App Store Connect rejects it on receipt, and this upload round is void.
- ✅ Increment the build number before every upload (`42` → `43`), adjusting the marketing version as appropriate.

## Release Diagnosis Decision Tree

```
Fine in simulator, blows up on device/Archive/at ship time
├─ Fails at the Archive/signing stage
│    → provisioning/certificate/entitlement mismatch. Cross-check profile capabilities against .entitlements
├─ Crashes on launch on device (when using a sensitive API)
│    → missing purpose string. Check Info.plist NS...UsageDescription
├─ Logic weirdness reproducing only in the release build
│    → a race/undefined behavior exposed by optimization, or an assert being skipped
├─ Background feature doesn't work on device
│    → background mode entitlement/system scheduling, verify on device over a long period
├─ Production crash with no symbols
│    → dSYM not uploaded
└─ Rejected at review
     → go through the review list item by item: purpose string / privacy manifest / ATT / SIWA / IAP / demo account
```

## Common Mistakes

| Mistake | Consequence | Fix |
|---------|-------------|-----|
| Uploading because "it tested fine in the simulator" | Signing/entitlement/background/optimization issues all missed | Device + TestFlight release smoke test is a hard requirement |
| Purpose string lazy or left blank | Crash or Guideline 5.1.1 rejection | Write a clear purpose for every sensitive API |
| Using `assert` as a real guard | Release skips it, the thing that should be blocked isn't | Switch to `guard`/`precondition` |
| Forgetting to increment CFBundleVersion | Upload rejected, a round wasted | Build number +1 on every upload |
| dSYM not uploaded | Production crash can't be located | Confirm the crash service received the dSYM for the corresponding version |
| Integrated social login without adding Sign in with Apple | Guideline 4.8 rejection | Add SIWA if there's social login |
