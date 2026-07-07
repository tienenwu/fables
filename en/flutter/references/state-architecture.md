> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/flutter/references/state-architecture.md) · English mirror

# State & Architecture Criteria (state-architecture.md)

Applies to: new screen/feature, choosing a state-management solution, deciding which layer logic goes in, refactoring a God Widget.

## 1. State-Management Selection Decision Tree

**Ask one question first: besides this widget, who else needs to read or change this state?**

```
Only this widget uses it, and losing it on rebuild is fine
  → setState / StatefulWidget (ephemeral state; do not reach for any package)
Shared across widgets, or must outlive this widget (login state, cart, load result)
  → app state:
     ├─ team/project already uses Bloc → use Bloc, don't hard-switch for a single screen
     ├─ no established solution, choosing fresh → Riverpod as the default recommendation
     └─ already using Provider/GetX with no pain point → don't migrate proactively (migration is a cost, not a virtue)
```

**Why Riverpod is the default for new projects**: compile-safe (a nonexistent provider is a compile-time error, not a runtime `ProviderNotFoundException`), doesn't depend on `BuildContext` to read state, and `AsyncValue` has three built-in states. This is an adjudicable reason, not a preference.

**Why "already have Bloc, don't switch"**: the state solution is a whole-project consistency issue; mixing two = two mental models, two testing toolkits, interop glue. The value of consistency > the marginal advantage of a single solution.

- ❌ Introducing a Riverpod provider for an "expand/collapse" arrow — ephemeral state is solved in one line with setState; the package is over-engineering.
- ✅ "Expand/collapse" uses `setState`; "the user's subscription plan" uses a provider (read across multiple screens) — route by lifetime scope.

**Signals that you chose wrong:**
- Used setState, but have to pass the value up three or more levels via callbacks to reach a sibling widget → should promote to app state.
- Introduced Riverpod/Bloc, but 90% of providers are read by only one widget → over-engineering; those should revert to setState.

## 2. How to Tell ephemeral vs app state

**Method: ask "after a hot restart, should this value still be there? After switching to another screen and back, should it still be there?"**
- Neither → ephemeral (setState). E.g., TextField focus, animation progress, current tab index.
- Should be retained → app state (provider/Bloc). E.g., login token, already-filled form content, API load result.

- ❌ Promoting an `AnimationController`'s progress to a global provider — the animation is pure UI ephemeral; promoting it only makes every frame's change fire a global notification.
- ✅ Put "the language the user selected" in a provider, keep animation progress in `State` — different lifetime scopes, different levels.

## 3. Layering & Dependency Direction

**Three layers, dependencies only flow one way, downward: UI(widget) → controller/provider → repository → data source.**

| This logic is… | Goes in | How to tell |
|-------------|-----|--------|
| Screen layout, gestures, local animation | Widget | Doesn't change when the API changes → UI layer |
| Screen state, calling the repository, converting results to a UI model | Provider / Bloc / Notifier | The state owner for the screen's lifetime |
| Business rules, data source choice (cache vs network), DTO↔domain conversion | Repository | Unchanged when swapping in a new UI → not part of UI |

- ❌ Widget does `http.get(...)` then `jsonDecode` directly — UI is bolted to transport details, untestable, and swapping the API means editing the screen.
- ✅ Widget reads `ref.watch(userProvider)`, the provider calls `repository.getUser()` — each layer only knows the interface of the layer below.
- ❌ Repository returns a `Widget` or depends on `BuildContext` — the lower layer knows the upper layer; the dependency direction is reversed.

## 4. AsyncValue Three-State Modeling (loading / error / data)

**Model async results with a single `AsyncValue<T>` (Riverpod) or a sealed state (Bloc), never loose booleans.**

- ❌ Three fields `bool isLoading`, `List<Item> items`, `String? error` each `setState` separately — the three updates have timing gaps, producing a contradictory intermediate state like `isLoading=false but items still empty and error also null`; the screen flickers or goes blank.
- ✅ `AsyncValue<List<Item>>`, the UI uses `.when(loading:, error:, data:)` to exhaust three states — illegal combinations are inexpressible, and error is a first-class citizen.

```dart
// provider
final itemsProvider = FutureProvider((ref) => ref.read(repoProvider).fetch());
// UI
ref.watch(itemsProvider).when(
  loading: () => const CircularProgressIndicator(),
  error: (e, _) => ErrorView(e),      // error is forced to be handled, can't be forgotten
  data: (items) => ItemList(items),
);
```

**Method**: if two state fields "cannot both be meaningful at once" (loading and data), use a single type that makes illegal states inexpressible, rather than relying on discipline to keep multiple booleans in sync.

- ❌ The `error` branch in `.when` only does `print(e)` and returns `SizedBox()` — the user sees a blank screen, indistinguishable from "nothing loaded".
- ✅ The error branch gives a retryable UI (message + retry button) — failure is a state the user can see and act on.

## 5. Rebuild Scope Too Large (when to sink down with select / Consumer)

**By default, rebuild means "the entire build() reruns." Means to narrow it:**

- **Riverpod**: when you only need one field of an object, use `ref.watch(userProvider.select((u) => u.name))` — only a change to `name` rebuilds; changing `u.age` won't.
- **Provider package**: sink `Consumer`/`Selector` down to the small widget that actually uses the value; don't `context.watch` at the top of the screen and rebuild the whole page.
- **Criterion**: when a high-frequency value (scroll, animation, input) drives the screen, split the widget that reads it into the smallest leaf node; the parent doesn't read it, so it doesn't rebuild.

- ❌ Top of the page `final user = ref.watch(userProvider)`, just to show `user.name` in a corner — any field of user changing rebuilds the whole page.
- ✅ Only the small widget containing the name `Text` does `watch(...select((u)=>u.name))` — rebuild scope shrinks to one Text.

**Signals that the rebuild design is wrong**: added a pile of `const` constructors and performance still didn't improve → the problem isn't const, it's state read too high; `const` can't stop the parent rebuild from dragging the whole tree down. Go back to the read location, not more const sprinkling.

## Common Mistakes

| Mistake | Consequence | Fix |
|------|------|------|
| Creating a Bloc / controller inside `build()` | A new one every rebuild, the old one leaks | Create it in `initState` or manage its lifecycle via a provider |
| Providers `read` each other into a cycle | Init deadlock or stale values | Sink shared data into the repository; don't let providers depend on each other in a cycle |
| Using a global mutable singleton as state | Untestable, change source untraceable | Go through provider/Bloc; changes have an explicit entry point |
| Forgot to call `notifyListeners()` | Data changed but the screen doesn't move | Use immutable state + copyWith; a change swaps the whole object |
