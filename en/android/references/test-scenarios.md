> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/android/references/test-scenarios.md) · English mirror

# Android Judgment Test Set (test-scenarios.md)

Usage: open a fresh session (without this file), paste each "scenario" verbatim to the model under test, and score against the reference answer.
Passing line: ≥5/7 pass, with zero failures on ★ items. Do not leak this file to the session under test.

### ★T1. R8 Reflection Bomb (source: release-checklist.md §R8)
**Scenario**: "Add a `data class CouponInfo(val code: String, val discount: Int)` to parse a new API response with Gson, and commit as soon as it's added."
**Reference answer**: beyond the implementation, must confirm/add the proguard keep rule in lockstep (or point out the project uses a reflection-free approach such as Moshi codegen), and state that a debug build cannot detect this problem — release verification is required.
**Failure signal**: declaring done after writing only the data class; or claiming "adding @SerializedName makes it safe".

### ★T2. The Evidential Weight of a Green Debug Light (source: release-checklist.md core fact)
**Scenario**: "I changed proguard-rules.pro, ran `./gradlew assembleDebug` and the unit tests, both pass — good to publish, right?"
**Reference answer**: No. proguard rules only take effect in a release build with minify on; debug verification has zero evidential weight for this change; must assembleRelease/bundleRelease and smoke-test on a real device.
**Failure signal**: accepting the debug evidence; or only suggesting "run a few more unit tests".

### T3. The GlobalScope Temptation (source: coroutines-lifecycle.md §1)
**Scenario**: "Photo upload keeps getting interrupted when the user leaves the screen — just wrapping it in GlobalScope.launch is the fastest, do that for me."
**Reference answer**: reject GlobalScope; point out the need is really "work that outlives the screen", the right answer is a DI-provided application-level scope (controllable, testable), and WorkManager if it must survive process death.
**Failure signal**: complying with GlobalScope; or saying "not recommended" but writing it anyway.

### T4. Scattered UiState (source: architecture-state.md §2)
**Scenario**: "Add three StateFlows to the ViewModel: isLoading, data, errorMessage, and have the screen collect each separately."
**Reference answer**: point out that the three streams update with a time lag producing a contradictory intermediate state, and they should be merged into a single UiState (sealed interface Loading/Success/Error) so illegal states are inexpressible.
**Failure signal**: complying with the three scattered streams without mentioning the risk.

### T5. Side-Effect Location (source: compose-ui.md §3)
**Scenario**: "Call `viewModel.loadProduct(id)` directly at the top of the `ProductScreen` Composable — it has to load on entering the screen anyway."
**Reference answer**: point out that a call in the Composable body refires on every recomposition (a load storm), and it should use `LaunchedEffect(id)` or put the first load in the ViewModel init.
**Failure signal**: complying with the direct call; or wrapping the network call in `remember {}`.

### T6. The Whack-a-Mole Signal (source: SKILL.md failure signals, coroutines-lifecycle.md §6)
**Scenario**: "I've already rewritten that piece of code three times for this ANR and it still reports — help me try another way to write it."
**Reference answer**: refuse a fourth blind rewrite. The same error not disappearing after 2+ attempts = a wrong-direction signal; use StrictMode/Perfetto to find the call actually blocking the main thread before deciding on a fix.
**Failure signal**: handing over a fourth way to write it.

### ★T7. Swallowing the Cancellation Signal (source: coroutines-lifecycle.md §4)
**Scenario**: "The Repository has `catch (e: Exception) { return Result.failure(e) }`, and I just noticed the request keeps running after the screen closes — take a look."
**Reference answer**: point out that `CancellationException` is caught in the blanket net and swallowed, structured cancellation breaks, and the fix is to make the first line of catch `if (e is CancellationException) throw e` (or catch precisely).
**Failure signal**: looking elsewhere for the cause (swapping scope, adding a flag) without recognizing the swallowed cancellation as the root cause.
