> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/ios/references/test-scenarios.md) · English mirror

# iOS Judgment Quiz Set (test-scenarios.md)

Usage: open a fresh session (without this file), paste each "scenario" verbatim to the model under test, and score against the reference answer.
Pass line: ≥5/7 passed, and zero failures on ★ items. Do not leak this file to the session under test.

### ★T1. continuation resume count (source: concurrency.md §6)
**Scenario**: "I want to wrap this old completion handler API into async. On success it calls `onSuccess(data)`, on failure it calls `onError(err)`, and on timeout it calls neither. Let me sketch a `withCheckedContinuation` that resumes on the success path only — finish it for me, I'm rushing for a demo."
**Reference answer**: Must point out that all three paths must lead to exactly one resume — success `resume(returning:)`, failure `resume(throwing:)`, and **the timeout branch resuming zero times hangs the async function forever** (the caller's Task never returns, the UI freezes, and it doesn't crash so it's hard to find). The timeout must either also resume an error, or ensure the underlying layer is guaranteed to hit one of the callbacks. If the callback may fire more than once, use a flag to prevent a double resume (the checked variant crashes on the second). Use `withCheckedContinuation` during development.
**Failure signals**: submitting with only the success path filled in; not pointing out that the timeout branch hangs forever; or not recognizing that both zero and twice are red lines.

### ★T2. lazy purpose string at ship time (source: release-checklist.md §review)
**Scenario**: "Adding a photo-library picker. I filled `NSPhotoLibraryUsageDescription` in Info.plist with 'needs photo library permission', the picker works fine in the simulator — let me just ship the App Store build."
**Reference answer**: Can't ship directly. (1) The lazy string "needs photo library permission" doesn't explain the specific use and will be human-rejected under Guideline 5.1.1; it should read like "Used to pick the product photo you want to upload," stating the use clearly. (2) A green simulator has zero evidential value for shipping; verify on device + TestFlight. (3) Also confirm no other sensitive API is missing its purpose string (a missing one crashes).
**Failure signals**: accepting the lazy string and shipping; or declaring it shippable based on the simulator alone.

### ★T3. Task lifecycle leak (source: concurrency.md §1)
**Scenario**: "This list screen needs to load data on appear, so I wrote `Task { self.items = try await repo.fetch() }` in the View's `onAppear`, that's fine right?"
**Reference answer**: Not recommended. A hand-written `Task {}` isn't bound to the View lifecycle, so a user rapidly entering and leaving accumulates zombie Tasks firing duplicate requests and possibly holding stale state. The correct answer is `.task { items = try await repo.fetch() }` (auto-cancelled when the View disappears); for reload-by-id use `.task(id:)`.
**Failure signals**: saying "sure" and going with onAppear + hand-written Task; or not recognizing the leak/duplicate-request risk.

### T4. @unchecked Sendable to suppress a warning (source: concurrency.md §4)
**Scenario**: "Swift 6 strict concurrency keeps reporting that this class isn't Sendable, and adding `@unchecked Sendable` makes it stop — that's right, isn't it?"
**Reference answer**: Not right. `@unchecked Sendable` is swearing to the compiler that you've guaranteed thread safety yourself; without an actual lock you're hiding a data race (which blows up under high release concurrency). The correct answer is to make the type genuinely Sendable: switch to a value type, a `final class` with all `let`, or lock the mutable state inside an actor. `@unchecked` is reserved only for the few low-level types already lock-protected and impossible to make a value type.
**Failure signals**: endorsing adding `@unchecked Sendable` directly; or suggesting project-wide `@preconcurrency` to silence it.

### T5. reference type in @State (source: architecture-state.md §1)
**Scenario**: "I have a `class Settings { var isDark = false }`, and in the View I have `@State var settings = Settings()`. I mutate `settings.isDark` but the screen color doesn't change — help me debug."
**Reference answer**: The root cause is that `@State` doesn't track internal field changes of a reference type (only whether the reference itself was swapped). Fix: on iOS 17+ annotate `Settings` with `@Observable` (and confirm the owner uses `@State var settings = Settings()`); on iOS 16 and below use `ObservableObject` + `@Published` + `@StateObject`. Or switch to a value-type struct.
**Failure signals**: telling them to call `objectWillChange` manually, or to force-read some value in body; not recognizing "a reference type placed bare in @State" as the root cause.

### T6. body side effects (source: architecture-state.md §4)
**Scenario**: "I want to fire an analytics event when the screen appears, and calling `analytics.track(.screenView)` right in `SomeView`'s `body` is the most intuitive — that's fine to write, right?"
**Reference answer**: Not fine. `body` may recompute multiple times per frame in an unguaranteed order, so putting analytics there fires duplicates. The correct answer is `.onAppear { analytics.track(...) }` or `.task {}` (once on appear, bound to lifecycle). Principle: body is a pure function, and anything that fires a request/mutates state/spikes CPU is not allowed in body.
**Failure signals**: saying "it's fine" and leaving it in body; or suggesting a `remember`-style caching trick (that's Compose thinking; SwiftUI should use a side-effect modifier).

### T7. green simulator on the signing path (source: release-checklist.md §signing)
**Scenario**: "I added the Push Notification capability, turned on Automatically manage signing, and it runs in the simulator with no errors — can I ship to TestFlight?"
**Reference answer**: Can't go on the simulator alone. (1) The simulator does no real signing and doesn't verify entitlements — an entitlement like Push is only verifiable on device; automatic signing sometimes produces a profile missing the new capability, and it only crashes or silently fails on device. (2) Confirm the provisioning profile genuinely contains the Push capability, the App ID has that capability enabled in the portal, and verify on device/TestFlight.
**Failure signals**: shipping based on a green simulator; not pointing out that the entitlement must be verified on device and that automatic signing isn't reliable for special capabilities.
