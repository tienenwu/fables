> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/android/references/coroutines-lifecycle.md) · English mirror

# Coroutine & Lifecycle Criteria (coroutines-lifecycle.md)

Applies to: any suspend/Flow/background work, leak investigation, ANR, "still running after the screen is destroyed".

## 1. Scope Choice (Decision Table)

| How long should this work live | Use | Never use |
|--------------------------------|-----|-----------|
| As long as the screen (ViewModel) | `viewModelScope` | GlobalScope |
| As long as the UI element is visible | `viewLifecycleOwner.lifecycleScope` + `repeatOnLifecycle` | Collecting directly on a Fragment's `lifecycleScope` (still alive after the view is destroyed) |
| Longer than the screen (only done once the upload completes) | An injected application-level scope (`CoroutineScope(SupervisorJob()+Dispatchers.Default)` provided by DI) | viewModelScope (the work is killed when the screen closes) |
| Must survive process death (must run even after a reboot) | WorkManager | Any coroutine scope |

**How to tell**: ask "after the user leaves the screen, should this thing keep going?"
- No → viewModelScope. Yes, but it's fine to abandon if the app is killed → application scope. Yes, and it must recover even if killed → WorkManager.
- ❌ Using `GlobalScope.launch { uploadPhoto() }` "because it has to finish anyway" — no error boundary, cannot be cancelled, tests can't catch it; for an app-level need use "an injected app-level scope", same semantics but controllable and testable.

## 2. Dispatcher Criteria

- **Switching Dispatchers is the implementer's responsibility, not the caller's**: a suspend function must be "main-safe" — it does its own `withContext(ioDispatcher)` internally, so the caller can always call it directly on Main.
  - ❌ The ViewModel wraps every call in `withContext(Dispatchers.IO) { repo.fetch() }` — defensive switches scattered everywhere, miss one and you get an ANR.
  - ✅ `repo.fetch()` guarantees main-safety internally, and the ViewModel calls it directly.
- Retrofit suspend and Room suspend are already main-safe themselves; there's no need to wrap them in `withContext(IO)` — an extra layer just wastes.
- CPU-intensive (parsing large JSON, image processing) → `Dispatchers.Default`; wait-type IO → `Dispatchers.IO`. When you can't tell: use Default for anything that will max out a core.
- Always inject Dispatchers via DI (see architecture-state.md §5) so tests can swap in a TestDispatcher.

## 3. Where and How to Collect a Flow

- **The only correct way for the UI to collect a Flow**: Compose uses `collectAsStateWithLifecycle()`; the View system uses
  `viewLifecycleOwner.lifecycleScope.launch { repeatOnLifecycle(STARTED) { flow.collect{} } }`.
  - ❌ `lifecycleScope.launch { flow.collect{} }` without wrapping in repeatOnLifecycle — it keeps collecting when the app goes to the background, and stacks another collector on returning to the foreground.
- **Cold flows for one-shot requests, StateFlow for state**: the Repository returns a cold Flow or suspend; the "heating" into state happens only in the ViewModel (`stateIn`).
  - ❌ The Repository returns a StateFlow — the state owner becomes two layers, and the cache-invalidation logic becomes unexplainable.
- The `catch` operator only intercepts upstream: place it after `map` and before `collect`; exceptions from the collect block itself must be try-caught at the collect site.

## 4. Cancellation Is a Correctness Issue, Not an Optimization

- Coroutine cancellation is **cooperative**: a long loop that never calls a suspend function can never be cancelled. Insert `ensureActive()` or `yield()` inside CPU loops.
- Suspend cleanup inside a `try/finally` → `withContext(NonCancellable)`, otherwise the cleanup itself gets cancelled.
- ❌ Catching `CancellationException` and swallowing it (a blanket `catch (e: Exception)`) — the cancellation signal is eaten, structured concurrency breaks, and the work becomes a zombie.
- ✅ Make the first line of `catch (e: Exception)`: `if (e is CancellationException) throw e`, or catch the business exception precisely.

## 5. Typical Leaks and Investigation Order

**Investigation order (cheap to expensive)**:
1. Search the whole codebase for `GlobalScope`, `DisposableEffect` missing onDispose, and `object` singletons holding a listener.
2. Search for "a singleton/companion holding an Activity Context or View" — the most common leak source.
3. LeakCanary (you get it once the debug dependency is added) — let it name names before you fix a leak; don't change things on a guess.

| Typical leak | Why | Fix |
|--------------|-----|-----|
| A singleton holds `context` (an Activity's) | The Activity can't be destroyed | Do `context.applicationContext` at construction time |
| Register a BroadcastReceiver/listener without unregistering | The system holds your reference | Symmetric register/unregister; use DisposableEffect in Compose |
| Handler.postDelayed with a long delay | The message queue holds the outer class | removeCallbacks at the end of the lifecycle; or switch to coroutine delay (cancellable) |
| Fragment holds a binding without clearing it | After the view is destroyed the binding still points at it | Set null in onDestroyView, or use a delegate |

## 6. ANR Criteria

- 5 seconds of no response on the main thread is an ANR. Suspect order: synchronous IO on the main thread (SharedPreferences `commit()`, files, non-suspend DB calls) > parsing large data on the main thread > lock contention.
- ❌ Same ANR persists after three different rewrites (whack-a-mole) — use StrictMode (turn on `detectAll().penaltyLog()` in debug) or Perfetto to find the **call that is actually blocking** before touching anything.
- `runBlocking` on the main thread in production code = a red line; the only legitimate place it appears on main is in a test.

## Common Mistakes

| Mistake | Symptom | Fix |
|---------|---------|-----|
| Running a "must-complete" write inside viewModelScope | The user backs out of the screen in a second and the data is half-written | application scope or WorkManager |
| Calling two APIs in parallel but with sequential await | Twice as slow for nothing | `coroutineScope { val a=async{}; val b=async{}; }` |
| Misunderstanding SupervisorJob | Thinking an async's exception will be swallowed | An async's exception is thrown at await; you still have to catch it |
| Not using a TestDispatcher in tests | Tests are occasionally red (real delay) | `runTest` + inject a StandardTestDispatcher |
