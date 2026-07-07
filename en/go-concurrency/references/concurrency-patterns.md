> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/go-concurrency/references/concurrency-patterns.md) · English mirror

# Concurrency Pattern Criteria (concurrency-patterns.md)

Applies to: deciding "whether to go concurrent, how many, which primitive." The prerequisite channel vs mutex and the three classic leaks live in go.md; here we only cover the structural choice of "multiple pieces of work running at once."

## 1. When to "Not" Spawn a goroutine

**Concurrency is design, not an accelerator.** Before spawning a goroutine, answer two questions; if you can't, don't spawn:

1. **Is the bottleneck here?** Parallelism only makes sense with IO waiting (hitting the DB, calling upstream, reading a file); for pure CPU computation, spawning goroutines won't speed things up and instead adds scheduling and synchronization cost.
2. **Are these pieces of work independent of each other?** If there's an ordering dependency (B needs A's result), it's not a concurrency problem, it's a sequencing problem.

- ❌ Doing `go process(item)` for each item in a loop and claiming "it's faster" — if process is pure computation, goroutines only add scheduling overhead; if the downstream is the same DB, it instead blows up the connection pool.
- ✅ Measure first: where is the sequential version slow (profiling). Only once you've confirmed the slowness is "waiting on N independent downstream calls" should you use concurrency to overlap the waits.
- ❌ Splitting a simple request handler into three goroutines wired with channels to "look modern" — no parallelism gain, just traded for deadlock and leak risk.
- Mantra: **if you can avoid concurrency, avoid it**. Every bit of gain from concurrency is paid for with the extra bug surface; confirm it's worth it first.

## 2. Worker Pool: When You Need It, How Many

**Signal you need a pool**: the number of work items is uncontrolled (from external requests, a queue), so doing `go` per item would instantly spawn tens of thousands of goroutines and blow up downstream. A pool's essence is **capping concurrency**, not speeding up.

- Work items fixed and small (e.g. calling 3 APIs in parallel) → **no pool needed**, just errgroup (§3).
- Work items keep coming, need bounded concurrency → worker pool or semaphore (§4).

**How to set worker count (pulling 100 out of thin air is forbidden):**

| Nature of work | Starting worker count | Why |
|----------|--------------|--------|
| CPU-bound (compute, compression, parsing) | ≈ `GOMAXPROCS` (core count) | More can't grab a core anyway, only adds context switches |
| IO-bound (hitting DB / upstream API) | **Look at downstream capacity**, not cores | The bottleneck is downstream; worker count = the concurrency downstream can accept at once (e.g. the DB connection pool ceiling) |
| Mixed | Start from downstream capacity, tune down with load testing | Anchor on the tightest resource |

- ❌ Spawning `runtime.NumCPU()` workers for an IO-bound task — downstream can take 200 concurrent but you only open 8, idling capacity; or conversely downstream can only take 20 and you open 200, all stuck timing out downstream.
- ✅ Derive worker count backward from "downstream capacity," then verify with load testing that p99 doesn't degrade. The number is measured, not filled in.
- A worker pool must always be able to shut down cleanly: close the input channel → workers `range` end naturally → `WaitGroup.Wait()` waits for all to exit. Missing this step is a leak (see go.md §2).

## 3. errgroup vs WaitGroup

**Criterion: need "error propagation" or "one failure cancels the rest" → `errgroup`; just waiting for a batch of purely non-failing work to finish → `WaitGroup`.**

| Need | Use |
|------|-----|
| Parallel subtasks, any failure cancels the whole group, return the first error | `errgroup.WithContext` |
| Need to cap concurrency | `errgroup` + `g.SetLimit(n)` |
| Purely waiting for N pieces of work that return no error (e.g. background flush) | `sync.WaitGroup` |

- ❌ Using `WaitGroup` to hit 5 APIs in parallel, each stuffing its error into a shared slice — you have to handle the data race yourself (need a lock), collect the errors yourself, and a failure won't cancel the others still running, so the slow one drags down the whole.
- ✅ `g, ctx := errgroup.WithContext(ctx); g.Go(func() error {...})`: the first returned error cancels `ctx`, the rest of the work listening on `ctx.Done()` abandons automatically, and `g.Wait()` returns that error. Error propagation and cancellation in one stroke.
- Trap: errgroup's cancellation relies on **subtasks actually listening on `ctx`**. If a blocking call inside a subtask doesn't take this ctx, `Wait()` still has to wait for it to finish — cancellation is cooperative.

## 4. The Boundaries of pipeline / fan-out-fan-in / semaphore

- **pipeline (stage → stage wired with channels)**: applies when "data flows through multiple transformation stages, the stages run at different speeds, and you want them to overlap." One goroutine per stage, passing via channels. **Boundary of applicability**: only worth it when the stages are heavy enough and the data volume large enough; piping a pipeline for two or three records is over-engineering — just chain function calls.
- **fan-out / fan-in**: one stage is slow, so spawn multiple goroutines to share it (fan-out), then merge the results (fan-in). **The failure scenario when done wrong**: the fan-in merge channel is forgotten to be closed only after all producers finish, causing a panic (send on closed) or a leak (no one closes it, the consumer waits forever) — at the merge point, use a `WaitGroup` to wait for all producers to finish before closing.
- **`x/sync/semaphore` for bounded concurrency**: lightest when you don't need the full structure of a worker pool and just want "at most N running at once." `sem.Acquire(ctx, 1)` / `defer sem.Release(1)`. Clearer than hand-rolling a semaphore from a buffered channel, and `Acquire` takes a ctx so it's cancelable.
  - ❌ Hand-rolling a semaphore with `make(chan struct{}, N)` and forgetting to release (an early return with no `defer`) — the semaphore leaks away, and afterward every Acquire deadlocks.
  - ✅ semaphore.Weighted or a buffered channel both work, but always `defer` the release so every return path gives it back.

## 5. singleflight to Prevent cache stampede

**Criterion: only use `x/sync/singleflight` when the same key misses concurrently under high concurrency AND the "origin fetch" is expensive (hitting the DB, computing something big).** It makes concurrent requests for the same key have only one actually fetch the origin, with the rest waiting and sharing the result.

- Classic failure scenario (cache stampede / thundering herd): the moment a hot key's cache expires, 1000 requests all miss at the same instant and all go hit the DB, and the DB is pounded 1000 times with the same query and collapses.
- ❌ On cache miss, each fetches the origin on its own with no deduplication — fine most of the time, but the instant a hot key expires the DB is blown up, and the hotter the key the worse it is.
- ✅ `group.Do(key, fetch)`: concurrent calls for the same key execute `fetch` only once, and the result is handed to all waiters. Origin fetches drop from 1000 to 1.
- Boundary: only use when "same key + high concurrency + expensive origin fetch" holds. When keys are dispersed (each request a different key), singleflight has nothing to deduplicate and is just a needless extra layer.
- Trap: `Do` shares the error — one origin-fetch failure and the whole batch gets the same error. To distinguish a "cache penetration" scenario, use `DoChan` + ctx so individual requests can time out and give up.
