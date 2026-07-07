> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/android/references/compose-ui.md) · English mirror

# Compose UI Criteria (compose-ui.md)

Applies to: writing/changing a Composable, UI jank, excessive recomposition, not knowing which side-effect API to use.

## 1. When to Extract a Composable (Not Too Early, Not Too Late)

**Extraction criteria (any one):**
- The same JSX-like structure appears for the 3rd time (hold off at 2 — premature abstraction is harder to change than duplication).
- The block needs its own preview or its own test.
- The block has its own `remember` state (a state boundary is a component boundary).
- The parent exceeds ~100 lines and this block is semantically self-contained (it has a name you can give it, e.g. `OrderSummaryCard`).

- ❌ Extracting every Row/Column into a function, a component tree 8 layers deep, where changing one padding means jumping across 4 files.
- ✅ Extract by "semantic unit" (one card, one item row); leave pure layout containers in place.

**Parameter criterion**: a Composable takes "the data it displays + event callbacks", not a ViewModel.
- ❌ `fun OrderCard(viewModel: OrderViewModel)` — can't preview, can't test, hard-coupled.
- ✅ `fun OrderCard(order: OrderUi, onCancelClick: () -> Unit)` — a preview only needs to fabricate one fake order.

## 2. Recomposition Performance Criteria

**Optimize only when a symptom appears, but these few are free — do them from the start:**

- Lambdas passed into a Composable shouldn't be rebuilt each time capturing something unstable; prefer method references `viewModel::onSubmit` or a `remember`ed lambda.
- Always give `items()` in a List a `key` — without a key, inserting one entry recomposes the whole list and misplaces state.
- Read `State` as low as possible: only the Composable that actually uses the value should read it.
  - ❌ The parent reads `scrollState.value` and passes it down → every scroll tick recomposes the whole tree.
  - ✅ The leaf that needs the value reads it itself, or pass `() -> Float` for deferred reads.
- When a high-frequency value (animation, scroll) drives layout, use the lambda form of `Modifier.graphicsLayer{}`/`offset{}` to skip recomposition and go straight to the layout/draw phase.

**Stability criterion**: if a parameter is a `List<T>` or a class from an external module, Compose treats it as unstable → it recomposes unconditionally whenever the parent changes.
- Fix priority order: ① use `ImmutableList`/kotlinx.collections.immutable ② add `@Immutable` to the data class (only add it when you guarantee immutability) ③ if unsure, measure first (the Layout Inspector's recomposition count) — don't slap on the annotation by gut feel.

## 3. Side-Effect API Choice (Decision Table)

| Need | Use | Common misuse |
|------|-----|---------------|
| Do something once on entering the screen (load, tracking) | `LaunchedEffect(Unit)` (or use the real restart condition as the key) | Writing it in the Composable body → refires on every recomposition |
| Redo it when a key changes (reload on new id) | `LaunchedEffect(id)` | Using `remember` to cache the old result and never refresh |
| Clean up when leaving composition (listeners, sensors) | `DisposableEffect` | Register but never dispose → leak |
| Give a frequently-changing value to a long-lived lambda | `rememberUpdatedState` | Capturing directly → getting a stale value |
| Result of an expensive computation derived from state | `derivedStateOf` + `remember` | Overusing it for cheap computation, making it slower |
| Need to call from within a coroutine (animation, scroll) | `rememberCoroutineScope` | Using LaunchedEffect inside onClick (only found out when it won't compile) |

- ❌ `LaunchedEffect(uiState)` — the whole uiState as key, so any field change refires the effect (Toast re-pops, reload loop).
- ✅ Put "the smallest value that should actually trigger a re-run" as the key: `LaunchedEffect(uiState.userMessage)`.

## 4. The Correct Way to Collect a State Flow

- In Compose, always `collectAsStateWithLifecycle()` (lifecycle-runtime-compose), not `collectAsState()` — the latter keeps collecting after the app goes to the background, wasting battery and possibly tripping background-restriction problems.
- When one Flow needs to be collected in multiple places → hoist it upstream with `stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), initial)`, rather than collecting separately in each place and triggering the upstream query multiple times. The 5000ms is so a screen rotation doesn't reload.

## 5. Preview and Testability

- Every Composable containing a logic branch gets at least one `@Preview`, covering all three of Loading/Error/Success — if a preview can't reproduce a state, it usually means the parameters are designed wrong (it took a ViewModel or Context).
- Text hardcoded in a Composable → move it to `strings.xml`. Criterion: any string the user can see is turned into a resource (both localization and QA depend on it).

## Common Mistakes

| Mistake | Symptom | Fix |
|---------|---------|-----|
| `if (loading) Spinner() else Content()` with no shared key between the two | Content's internal state is fully lost on state switch | A stable structure + an overlay layer, or `Crossfade` |
| `Modifier` parameter placed in the middle | The caller can't pass the first optional parameter by convention | modifier is always the first optional parameter, defaulting to `Modifier` |
| `remember { mutableStateOf(initial value from parameter) }` inside a Composable with no key | The parameter changes but the screen doesn't | `remember(param)` or switch to a controlled component |
| A nested LazyColumn of indeterminate height inside a LazyColumn | crash: infinite height | Flatten into a single LazyColumn with multiple item types |
