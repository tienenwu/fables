> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/android/references/architecture-state.md) · English mirror

# Architecture & State Criteria (architecture-state.md)

Applies to: adding a screen/feature, deciding which layer logic belongs in, refactoring a God Activity/ViewModel.

## 1. Which Layer Does This Logic Belong In (Decision Table)

| This logic is… | Put it in | How to tell |
|----------------|-----------|-------------|
| Pure view state (expand/collapse, scroll position, animation) | `remember` inside the Composable | Fine to lose after a screen rotation → UI layer |
| State that must survive the screen's lifetime (form input, load results) | ViewModel `StateFlow` | Must still be there after rotation/return to foreground → ViewModel |
| Business rules (whether it can be submitted, how the amount is calculated) | UseCase or Repository | Logic that doesn't change if you swap out the UI → not UI-layer |
| Data-source selection (cache vs network), data transformation | Repository | The ViewModel should not know where the data comes from |

- ❌ Writing `if (user.plan == "premium" && !user.expired)` in a Composable to decide what to show — a business rule has leaked into the UI, and swapping screens forces you to copy it.
- ✅ The ViewModel exposes `uiState.canAccessPremium: Boolean`, and the Composable only asks "show it or not" — the rule exists in exactly one place.

## 2. UiState Design Criteria

**A single data class + explicit loading/error representation, not a scatter of separate Flows.**

- ❌ The ViewModel exposes three streams — `isLoading: StateFlow<Boolean>`, `items: StateFlow<List<X>>`, `error: StateFlow<String?>` — the three update with a time lag, producing an intermediate "isLoading=false but items still stale" flicker.
- ✅ One `StateFlow<ItemListUiState>` with a sealed interface: `Loading` / `Success(items)` / `Error(message)` — a contradictory state cannot be expressed.

**How to tell**: if two state fields "cannot both be true at once" (loading and error), use a sealed type so illegal states are inexpressible, rather than relying on discipline.

**Errors must be a first-class citizen of state**:
- ❌ `catch (e) { Log.e(TAG, "failed", e) }` — the caller has no idea it failed, and the spinner spins forever.
- ✅ `catch (e) { _uiState.value = UiState.Error(...) }` — failure becomes a fact the screen can render.

## 3. How to Propagate Events

| Direction | Use | Don't use |
|-----------|-----|-----------|
| UI → ViewModel | A plain function call `viewModel.onSubmit()` | No Flow needed at all |
| ViewModel → UI "one-shot event" (navigation, Toast/Snackbar) | Model it into UiState + report back after consumption (`onMessageShown()`), or a `Channel` | `SharedFlow(replay=0)` — the event is silently dropped while the screen is in the background |

- ❌ Putting a Toast message in a `StateFlow<String?>` without clearing it — after a rotation the collect re-runs and the same Toast pops again.
- ✅ UiState carries `userMessage: String?`; after the UI shows it, it calls `onMessageShown()` to clear it — the event's lifecycle is explicitly managed.

## 4. When to Introduce a UseCase Layer (Don't Over-Layer)

**Criterion: build a UseCase only if any one holds, otherwise the ViewModel calls the Repository directly:**
- The same business logic is needed by ≥2 ViewModels.
- The logic needs to combine ≥2 Repositories.
- The logic is complex enough to deserve its own unit test (has branches, has computation, is not a pass-through call).

- ❌ `class GetUserUseCase(repo) { operator fun invoke() = repo.getUser() }` — pure pass-through, an extra hop that buys nothing.
- ✅ `SubmitOrderUseCase`: combines stock check + price calculation + placing the order, shared by three ViewModels — this is the actual reason UseCase exists.

## 5. DI Criteria (Hilt as Default)

- Always constructor-inject dependencies; `@Inject constructor` is the default, and field injection is only allowed in Android framework classes (Activity/Service).
- Dispatchers must be injected (`@IoDispatcher ioDispatcher: CoroutineDispatcher`); don't hardcode `Dispatchers.IO` — hardcoding makes it unswappable in unit tests, and tests can only add a delay and hope.
- ❌ Hardcoded `Dispatchers.IO` inside a Repository → tests are flaky and slow.
- ✅ Inject the dispatcher and hand tests a `StandardTestDispatcher` → tests are deterministic and finish instantly.

## 6. Module Boundaries (When to Split a Module)

**Criterion: layer with packages first; split a Gradle module only if any one holds:**
- Build time already hurts (>2 min incremental), and you need parallel compilation and caching.
- There is a dependency direction you explicitly need to enforce (features must not import each other).
- The code must be shared across multiple apps.

- ❌ A 5-screen project split into 12 modules — `:core:designsystem`, `:core:network`, `:feature:a`… — where adding one field means touching 4 build.gradle files.
- ✅ A single module with `ui/ domain/ data/` package layering, split later when the pain appears — splitting modules is a means to solve build and dependency problems, not an architectural virtue.

## Common Mistakes

| Mistake | Consequence | Fix |
|---------|-------------|-----|
| ViewModel holds an Activity Context | Leaks on rotation | Use `@ApplicationContext` when you need a Context |
| UiState uses a mutable list | Mutating contents doesn't trigger recomposition, the screen doesn't update | Immutable List, `copy()` on update |
| Network request in an init block with no failure handling | First entry that fails leaves the screen blank forever | Loading in init must also go through the same Error state |
| Two ViewModels talking to each other | Lifecycles get tangled | Push shared data down to the Repository layer |
