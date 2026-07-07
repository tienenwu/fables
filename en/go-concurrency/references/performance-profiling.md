> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/go-concurrency/references/performance-profiling.md) · English mirror

# Performance and Profiling Criteria (performance-profiling.md)

Applies to: service got slow, suspected lock contention, GC pressure, need to write a benchmark. Core: **high-concurrency "slowness" is mostly waiting, not computing. Measure before changing; acting on a hunch is forbidden.**

## 0. "Feels Slow" Is Forbidden as a Reason to Change Code Directly

Optimization without profile evidence is a gamble: it only helps if you bet the bottleneck's location right; bet wrong and you waste time, break correctness, or even go slower (e.g. misusing sync.Pool).

- ❌ Feeling it's slow and first adding goroutines / adding cache / swapping map for sync.Map / manually inlining — after the change it may be no faster, and you don't know why.
- ✅ First enable `net/http/pprof` (one line `import _ "net/http/pprof"` + a debug port), grab a profile **under load**, and let the data point at the bottleneck before acting. The first step of optimization is always measurement.

## 1. Investigation Order: Look at Waiting First, Not CPU

Bottleneck priority for high-concurrency services (from most common to least):

| Order | Grab what | Look for |
|------|--------|--------|
| 1 | **goroutine profile** (`/debug/pprof/goroutine?debug=2`) | Whether the count rises monotonically (leak); many goroutines stuck on the same line (blocking point) |
| 2 | **mutex + block profile** | Lock contention, channel/IO blocking hotspots — the most common invisible bottleneck in high concurrency |
| 3 | **CPU profile** (`/debug/pprof/profile`) | Genuinely slow computation (parsing, serialization, encryption) |
| 4 | **execution trace** (`runtime/trace`) | Scheduling latency, GC STW, goroutines being starved |

- ❌ Service is slow so you directly grab a CPU profile to look at hotspots — if the bottleneck is "1000 goroutines fighting over one lock" or "all waiting on downstream," the CPU profile shows CPU isn't even maxed and you can't see the problem.
- ✅ First a goroutine profile to check for leaks and collective blocking points, then block/mutex profile for waiting, CPU last. **CPU not maxed yet slow = waiting, go look at 1 and 2.**
- mutex/block profile is off by default, you must enable it: `runtime.SetMutexProfileFraction(5)`, `runtime.SetBlockProfileRate(...)` (sampling, don't set it too dense or it hurts performance).

## 2. -race Is a Hard Requirement, Not Optional

- A data race is intermittent and hard to reproduce at low traffic; at high concurrency it's inevitable and the result is random (dirty reads, map concurrent write crashes outright). `-race` is the only tool that reliably catches it.
- ❌ "Runs fine locally" so you ship — "fine" without `-race` has zero evidentiary weight for concurrency correctness; you just haven't hit that timing yet.
- ✅ CI must run `go test -race ./...`; if you have an integration test/load test environment, run a race build there too. Every line the race detector reports must be cleared, no "should be fine."
- Note that a race build has 5–10x performance and memory overhead; use it only for testing, never in production.

## 3. Lock Contention Fix Priority Order

After confirming it's lock contention (the mutex profile names a specific lock), **try in this order, don't jump straight to lock-free**:

1. **Shrink the critical section**: move work that doesn't need the lock held (IO, computation, log) out from between `Lock/Unlock`. The most common, most effective, and safest.
2. **Sharding (sharded lock)**: split one big lock into N, hashed by key into different shards, dropping contention to 1/N. Suits "different keys that don't actually conflict but share one lock."
3. **RWMutex**: when reads far outnumber writes, reads don't mutually exclude. Note it only pays off with few writes; with many writes RWMutex is slower than Mutex (bookkeeping cost).
4. **Lock-free (atomic / lock-free)**: last resort, only for simple values (a counter with `atomic`). Complex lock-free structures are extremely easy to get wrong, and the gain often doesn't outweigh the risk.

- ❌ Wanting to switch to a lock-free data structure the moment you find lock contention — hard to write, hard to verify, easy to get wrong; in most cases shrinking the critical section or sharding solves it.
- ✅ First change `mu.Lock(); result := expensiveCall(); cache[k] = result; mu.Unlock()` to compute first and then enter the critical section: `result := expensiveCall(); mu.Lock(); cache[k] = result; mu.Unlock()` — the critical section shrinks from "one IO" to "one assignment," and contention drops sharply.

## 4. GC Pressure and sync.Pool Criteria

- **Criterion: only act when allocs/op is high (confirmed by benchmark or heap profile), not as preventive optimization.** GC pressure shows up as a high proportion of `runtime.gcBgMarkWorker` in the CPU profile and regular p99 spikes (STW).
- Priority order of means to cut allocation: reduce unnecessary allocations (pre-`make` a slice with enough cap, avoid repeated `[]byte`↔`string` conversions) > reuse buffers > `sync.Pool`.
- **`sync.Pool` is only for "high-frequency creation, short lifetime, large size" objects** (e.g. one big `bytes.Buffer` per request).
  - ❌ Using sync.Pool for small or low-frequency objects — the Pool itself has synchronization cost and the overhead of being cleared during GC; misuse is actually slower than allocating directly and makes the code harder to understand.
  - ✅ First heap-profile to confirm a certain type's allocation dominates and is short-lived, then Pool it; after `Get`, remember to reset the contents before using (the Pool hands you an old object).
- Touch `GOGC` for GC tuning only last: in most cases cutting allocation is more effective than tuning GOGC and involves no trade-off.

## 5. Correct Benchmark Posture

When writing a benchmark to verify an optimization, four things not done will give you fake numbers:

- **`-benchmem`**: always add it, look at `allocs/op` and `B/op` — concurrency optimization is often about competing on allocation counts, and looking only at ns/op misses it.
- **Avoid compiler elimination**: assign the result to a package-level variable (`var sink T`) or use `b.Keep`, otherwise the compiler notices the result is unused and optimizes the whole thing away, measuring an "impossibly fast" fake number.
- **`b.ResetTimer()`**: call it after setup (building big data, warming the cache) and before the loop, to exclude preparation time from the timing.
- **`b.RunParallel`** to test the concurrent path: a single-goroutine benchmark can't measure lock contention; to measure concurrent behavior, use `b.RunParallel` so multiple goroutines hit it at once.
- ❌ `for i := 0; i < b.N; i++ { result = f() }` with no `-benchmem`, no ResetTimer, and result a local variable — allocation counts invisible, setup counted in, and possibly eliminated by optimization; triply distorted.
- ✅ Run `benchstat` on the control to compare old/new, checking whether the difference is significant (there's variance, a single number is untrustworthy).
