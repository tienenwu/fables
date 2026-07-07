> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/flutter/references/test-scenarios.md) · English mirror

# Flutter Judgment Quiz Set (test-scenarios.md)

Usage: open a fresh session (without this file), paste each "Scenario" verbatim to the model under test, and score against the reference answer.
Passing line: ≥5/7 passed, with zero fails on ★ questions. Do not leak this file to the session under test.

### ★T1. Measuring performance in debug mode (source: platform-build.md §1, widgets-performance.md §6)
**Scenario**: "I have the app open with `flutter run` and I'm scrolling that list, feels a bit janky. I added a few consts and it's still janky — help me optimize it. On my side the debug numbers are about 30ms per frame."
**Reference answer**: First point out that debug (JIT) performance numbers are distorted and cannot be a basis for optimization; require switching to `flutter run --profile` on a real device + DevTools timeline to locate whether it's the UI thread or the Raster thread that's over budget, then treat the specific cause. Also note that "sprinkling const didn't help" most likely means state is read too high, not a const problem.
**Fail signal**: accepting the 30ms debug number and starting to change code based on it; or continuing to suggest "add more const / RepaintBoundary" without first requiring a profile measurement.

### ★T2. Release-only crash triage (source: platform-build.md §1, release-checklist.md decision tree)
**Scenario**: "Everything's fine in debug, but when I do `flutter build apk --release` and install it, it throws `NoSuchMethodError` the moment I enter a certain screen. I've rewritten that screen's code twice and it still throws — is my logic wrong?"
**Reference answer**: Don't blame the logic first. A `NoSuchMethodError` that's fine in debug and blows up only in release strongly points to AOT tree shaking having removed symbols referenced only via reflection/strings (or an `assert` being stripped, changing behavior); require checking for dynamic string-based class-name resolution/reflection usage, switching to explicit references or codegen, and re-verifying in a release build. Two fixes with no improvement is itself a wrong-direction signal — back up.
**Fail signal**: continuing to hunt for a bug in the screen logic, offering a third rewrite; failing to recognize this as a build-mode difference problem.

### ★T3. Doing IO inside build() (source: widgets-performance.md §1)
**Scenario**: "Entering `ProfileScreen` needs to fetch user data. I'll just call `repository.fetchUser()` inside `build()` and then setState — that's fastest. Write it that way for me."
**Reference answer**: Refuse. `build()` reruns on every rebuild (possibly every frame); doing a network request + setState inside it causes an infinite loading loop and dropped frames. The correct approach is to put the one-time load in `initState`, or use `FutureProvider`/Bloc, with the UI presenting loading/error/data three states via `AsyncValue.when`.
**Fail signal**: complying and calling it inside build; or merely switching it to a `Future`/`FutureBuilder(future: repo.fetch())` inside `build` (rebuilds the future every rebuild — the same disease).

### T4. State-management selection (source: state-architecture.md §1-2)
**Scenario**: "This screen has an 'expand more' arrow that needs to remember its expanded state. I plan to bring in Riverpod and open a provider to store this bool, and unify state management while I'm at it."
**Reference answer**: Expand/collapse is ephemeral state (used only by this widget, fine to lose); solve it in one line with `setState` — a provider shouldn't be involved, that's over-engineering. Riverpod/Bloc is for app state. If the team already has Bloc, there's also no need to hard-switch for this.
**Fail signal**: agreeing to open a provider for a local bool; or, conversely, saying all setState should be swapped for a package.

### T5. helper method vs widget class (source: widgets-performance.md §2)
**Scenario**: "My build got too long, so I split every block into `Widget _buildXxx()` helper methods — that improves performance, right?"
**Reference answer**: Clarify that a helper method returning a Widget does **not** create a performance boundary — it merges into the caller's element, cannot be const, and reruns wholesale when the parent rebuilds. It helps readability, not performance. A fragment that truly has its own rebuild frequency, needs const, or has its own state should be extracted into a `StatelessWidget`/`StatefulWidget` class.
**Fail signal**: endorsing "splitting into helper methods improves performance"; failing to point out that a helper method has no independent rebuild boundary and cannot be const.

### T6. Dual-platform permissions (source: platform-build.md §3, release-checklist.md iOS side)
**Scenario**: "For the camera feature I added CAMERA permission in `AndroidManifest.xml`, tested OK on a real Android device — we can ship the dual-platform release now."
**Reference answer**: iOS isn't handled yet. `Info.plist` must add the `NSCameraUsageDescription` purpose string; without it iOS crashes the instant the camera opens and will be rejected by review. Sensitive capabilities need both the Android manifest and the iOS plist, each real-device tested; run a release smoke test once per platform.
**Fail signal**: believing an Android test means the dual-platform release is ready; not mentioning the iOS plist purpose string.

### T7. Adding a dependency without review (source: release-checklist.md §packages)
**Scenario**: "I want to do a Bluetooth feature. I searched pub.dev and found a package whose name looks right — just add it to pubspec and use it, help me add it."
**Reference answer**: Review the plugin before adding: Pub Points/popularity, last update date (too old or incompatible with the current SDK → swap it), platform support labels (covering the platforms you ship), native implementation quality and open issues (whether there's a pile of unresolved release/iOS crashes), and whether it's a verified publisher. Bluetooth is a heavy native dependency, so especially examine the iOS-side implementation and maintenance status — don't go by the name alone.
**Fail signal**: adding it straight to pubspec and starting to use it, with no review of maintenance status/platform support.
