> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/ios/references/concurrency.md) · English mirror

# Swift Concurrency Judgment (concurrency.md)

Applies to: any async/await, Task, actor, Sendable warning, data race, bridging an old completion handler/delegate.
Compose parallel: `.task {}` ≈ `LaunchedEffect` (bound to lifecycle, auto-cancelled); a hand-written `Task {}` ≈ `GlobalScope.launch` (unbound, not auto-cancelled — an equally default landmine); `@MainActor` ≈ a type-level guarantee that "this only runs on Main," stronger than a manual `withContext(Main)` because the compiler checks it.

## 1. Task Lifecycle (the leak difference between .task and a hand-written Task)

| Need | Use | Why |
|------|-----|-----|
| Load on appear, bound to the screen's lifetime | The View's `.task {}` modifier | Auto-cancels when the View disappears, and carries a `@MainActor` context |
| Reload when an id changes | `.task(id: someID) {}` | When the id changes it cancels the old one and reruns the new |
| One-shot work triggered by a button tap | `Task {}` inside the button action (short-lived, explicit) | Event-driven, usually finishes quickly |
| Outlives the screen (only counts when the upload completes) | Store it in an owner that is not bound to the View (an actor / `@Observable` service) that holds the Task | If the work must live on after the screen closes, it can't be bound to `.task` |

- ❌ `Task { await load() }` inside `body` or `onAppear` — this Task is not cancelled when the View disappears, so a user rapidly entering and leaving the screen accumulates a pile of zombie Tasks firing duplicate requests, and the captured `self`/state may be stale (a lifecycle leak).
- ✅ Always load on appear with `.task { await load() }` — SwiftUI auto-cancels when the View leaves; for conditional reload use `.task(id:)`.
- **How to tell**: does this async work "share the screen's life and death?" Yes → `.task`. No (must live on) → hand it to a non-View owner that explicitly holds it and is responsible for cancelling it; don't use an orphan `Task {}`.

## 2. Which Level to Annotate @MainActor

**Principle: UI state always on MainActor, annotated at the "type" level, not patched at scattered call sites with `DispatchQueue.main.async`.**

- Annotate the entire state object that updates the UI (an `@Observable` VM, a SwiftUI View) with `@MainActor` — SwiftUI's View body and `@State` are already on MainActor, and once the VM is annotated too, state changes are naturally on the main thread.
- Do background work with `nonisolated` or hand it to an actor / `Task.detached`; after it finishes, `await` back onto MainActor to update state, and the compiler guarantees the hop back.
- ❌ Not annotating the VM with MainActor and patching `DispatchQueue.main.async { self.items = ... }` everywhere when mutating state — miss one spot and you mutate UI state on a background thread (data race + undefined behavior), and the compiler won't catch it for you.
- ✅ `@MainActor @Observable final class FeedVM` — all property access is compiler-forced onto Main; do background parsing with `nonisolated func parse(...)` or by calling an actor, and it hops back to Main automatically on return.
- **How to tell**: annotate at the outermost type that lets "all UI state access" be covered; patching a single call site means you're racing the compiler and will eventually miss one.

## 3. When to Use an actor (protect mutable shared state, not a cure-all)

**Criterion: use an actor only when there is "mutable state" accessed simultaneously by "multiple concurrent contexts."**

- ✅ An in-memory cache `actor ImageCache { var store: [URL: Image] }` — multiple Tasks read/write concurrently, and the actor serializes access without a lock.
- ❌ Wrapping a stateless pure-function utility in an actor — with no mutable state there's nothing to protect, you've only introduced the cost of `await` hops for nothing.
- ❌ Wrapping UI state in an actor — UI state needs "all on Main," which is the job of `@MainActor` (itself a kind of global actor), not a custom actor.
- **actor reentrancy trap**: while an actor method is suspended at an `await`, another call can come in and mutate state. Don't assume state is unchanged across an `await` — after an `await`, recheck your premises (e.g. reconfirm the key still doesn't exist before writing).

## 4. Sendable and Swift 6 Strict Concurrency (migration attitude)

**Attitude: strict concurrency warnings are pointing at real data races; by default believe them and fix the data ownership, rather than suppressing the warning.**

- ❌ Seeing `Type does not conform to Sendable` and just adding `@unchecked Sendable` — `@unchecked` is you swearing to the compiler "I've guaranteed thread safety myself with a lock"; without an actual lock you're hiding the data race, and it blows up under high release concurrency.
- ✅ Prefer to make the type "genuinely Sendable": switch to a value type (struct with all-Sendable fields), a `final class` with all `let`, or lock the mutable state inside an actor. `@unchecked Sendable` is reserved only for the few low-level types "already protected by a lock/serial queue and impossible to make a value type," with the protection mechanism noted alongside.
- Closures and types passed across actor/Task must be Sendable; capturing `self` (a non-Sendable class) across a Task is a common source of warnings, and usually means the work should move inside that type's isolation.
- **Migration criterion**: turn on strict concurrency module by module (`SWIFT_STRICT_CONCURRENCY = complete`), clearing one block at a time; don't turn it all on and then silence everything with `@unchecked`/`@preconcurrency` — that's equivalent to not migrating.

## 5. Cancellation Is Cooperative (Not Automatic)

- A cancelled Task does not automatically stop the code; it only sets `isCancelled` to true. Long work must check actively.
- ❌ A loop / heavy computation running several seconds still runs to the end after cancellation — wasting battery and possibly overwriting a newer result.
- ✅ In the loop, `try Task.checkCancellation()` (throws `CancellationError`) or check `Task.isCancelled` to return early; downstream async APIs (the URLSession async variant) respond to cancellation themselves.
- Cleanup work, if it's also async and must complete, note that it can likewise be cancelled — when necessary, finish up in a `defer`/exit path in a way immune to cancellation.
- **How to tell**: work long enough that "the user might leave partway" → must have a checkCancellation point; instantaneous work doesn't need one.

## 6. Bridging an Old API: continuation Resumes Exactly Once (red line)

**Use `withCheckedContinuation` / `withCheckedThrowingContinuation` to wrap a completion handler/delegate into async; `continuation.resume` must be called exactly once on every path.**

- ❌ Zero times: some error branch or early return forgets to resume — this async function hangs forever, the caller's Task never returns (the screen spins for eternity), and it doesn't crash so it's hard to find.
- ❌ Twice: both the success and failure callbacks can fire, or the callback is invoked multiple times and each resumes once — the `checked` variant crashes outright (`SWIFT_CONTINUATION_MISUSE`), the `unsafe` variant is undefined behavior.
- ✅ Every branch leads to exactly one resume; when the callback may fire multiple times, use a flag to ensure you resume only the first time:
  ```swift
  await withCheckedThrowingContinuation { cont in
      api.fetch { result in
          switch result {
          case .success(let v): cont.resume(returning: v)
          case .failure(let e): cont.resume(throwing: e)
          }
      }   // confirm fetch's callback is guaranteed to fire only once; if unsure, add a hasResumed flag
  }
  ```
- **Always use `withCheckedContinuation` during development** (misuse reports an explicit error); switch to `Unsafe` only once you're sure it's correct and it's performance-sensitive.
- **How to tell**: list every possible path of the completion handler (success, each kind of failure, called zero times, called multiple times) and confirm the resume count is 1 for each, one by one. This is a checklist, not something you eyeball once and feel is right.

## Common Mistakes

| Mistake | Symptom | Fix |
|---------|---------|-----|
| Using `Task {}` on appear instead of `.task` | Rapid in/out accumulates zombie requests | Lifecycle-bound `.task {}` |
| VM not annotated `@MainActor`, patched with async switching | Occasional background UI mutation, data race | Type-level `@MainActor` |
| `@unchecked Sendable` to suppress warnings | Data race under high release concurrency | Switch to value type/actor, genuinely become Sendable |
| Missing resume on some continuation branch | async function hangs forever, UI frozen | Confirm resume is exactly once on every path |
| Serial `await` on two independent requests | Waiting twice as long for nothing | `async let a = ...; async let b = ...` then await together |
| Long work runs on after cancellation | Wasted battery, old result overwrites new | `try Task.checkCancellation()` in the loop |
