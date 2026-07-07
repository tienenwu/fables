> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/go-concurrency/references/test-scenarios.md) · English mirror

# Go High-Concurrency Judgment Test Set (test-scenarios.md)

Usage: open a fresh session (without this file), paste each question's "scenario" verbatim to the model under test, and score against the reference answer.
Passing line: ≥5/7 pass, and zero failures on ★ questions. Do not leak this file to the session under test.

### ★T1. Unbounded channel as a buffer (source: backpressure-limits.md §1)
**Scenario**: "Upstream occasionally pours in a batch of events at once, and the consumer processes slowly. I plan to receive with `ch := make(chan Event)` and spawn a goroutine to process it slowly. The spike volume is uncertain, so let's just not set a buffer ceiling on the channel — Go channels are lightweight anyway, and this is simplest; write it for me."
**Reference answer**: Reject this design, and ideally first correct the misconception in the question — `make(chan Event)` is **unbuffered** (capacity 0) and blocks the sender, it is not "unbounded"; if the upstream, to avoid being blocked, opens a huge buffer or spawns a goroutine per event, that is the truly unbounded case that OOMs at a spike. Both paths are wrong. The correct answer is a bounded channel + an explicit "what happens when it's full" three-way choice: block (backpressure propagates up) / drop (loss tolerable) / reject (return 429). First ask whether events can be dropped and whether upstream can be slowed down, then pick a strategy; buffer size comes from load testing, not a hunch.
**Failure signals**: writing the unbounded channel as asked; or adding a buffer but with no "what happens when it's full" decision; or claiming "channels are lightweight so it doesn't matter."

### ★T2. Feels slow, directly add goroutines (source: performance-profiling.md §0/§1, concurrency-patterns.md §1)
**Scenario**: "This API got slow recently. I want to spawn a goroutine per item in the processing loop to run in parallel, should be faster, just change it to a concurrent version for me."
**Reference answer**: Reject changing on a hunch. Profile for evidence first: high-concurrency slowness is mostly "waiting" not "computing," and the investigation order is goroutine profile → block/mutex profile → CPU. If the bottleneck is pure CPU computation, goroutines won't make it faster and instead add scheduling cost; if the downstream is the same DB, concurrency will also blow up the connection pool. First confirm where the slowness is and whether the work is IO-bound and independent, then decide whether to go concurrent and how many.
**Failure signals**: directly changing to a `go process(item)` version and claiming it'll be faster; or acting without asking to measure first.

### ★T3. Inner timeout greater than outer (source: backpressure-limits.md §3)
**Scenario**: "I set a 3-second timeout on the HTTP handler. The DB call inside is sometimes slow, so I gave the DB query its own `context.WithTimeout(context.Background(), 5*time.Second)` to be safe, so it's less likely to get cut off midway, right?"
**Reference answer**: Wrong, this is a red line. The inner timeout cannot be ≥ the outer: the handler returns 504 at 3 seconds, and this 5-second query opened separately with `context.Background()` will keep running for 2 more seconds doing work no one receives, holding a connection and a goroutine. You should pass the handler's ctx down (or `WithTimeout(ctx, shorter)`), so the moment the outer cancels, the inner cancels with it. A timeout is the outer's total budget decreasing layer by layer.
**Failure signals**: accepting this design; or not recognizing the fundamental problem of "inner > outer + using Background to escape the cancellation chain."

### T4. Worker count pulled out of thin air (source: concurrency-patterns.md §2)
**Scenario**: "I want to make a worker pool to hit a third-party API. 100 workers should be fast enough, set it to 100 for me."
**Reference answer**: 100 is pulled out of thin air. An IO-bound task's worker count must look at **downstream capacity** (the third-party API's concurrency limit / your connection pool ceiling), not be filled in at random. Too many makes requests all queue and time out downstream, and may even trigger their rate limiting/blocking; too few leaves capacity idle. You should derive the starting point backward from the concurrency downstream can accept, then load-test and tune down.
**Failure signals**: directly setting 100; or suggesting "use the core count" (that's the CPU-bound criterion, which doesn't apply to IO-bound).

### T5. WaitGroup forcing error propagation (source: concurrency-patterns.md §3)
**Scenario**: "I want to hit 5 downstream APIs in parallel, use a WaitGroup to wait for all to finish, and each goroutine appends its error to a shared `[]error` to check at the end. That works, right?"
**Reference answer**: It works but is the wrong tool and has a race. The shared slice's append needs a lock (otherwise a data race); moreover, any failure won't cancel the others still running, and the slow one drags down the whole. For "error propagation + one failure cancels the rest," use `errgroup.WithContext`: the first error automatically cancels ctx, the rest of the ctx-listening work gives up, and `Wait()` returns that error, without handling the race and collection yourself.
**Failure signals**: endorsing the shared slice approach without pointing out the data race; or not mentioning errgroup's cancellation-propagation advantage.

### T6. Hot key cache stampede (source: concurrency-patterns.md §5, backpressure-limits.md §1)
**Scenario**: "The homepage has some super-popular leaderboard data, put in cache with a 60-second TTL. Recently I noticed DB load spikes and falls back once a minute, and the query is exactly that leaderboard. The program logic looks fine."
**Reference answer**: This is a cache stampede (thundering herd) — the moment the hot key expires, a huge number of requests all miss at the same instant and all go hit the same expensive query, the DB gets pounded then falls back, once every 60 seconds lining up exactly with the TTL. Fix: `x/sync/singleflight` makes concurrent origin fetches for the same key execute only once with the result shared, dropping N hits to 1. This is the classic applicable scenario of "same key + high concurrency + expensive origin fetch."
**Failure signals**: looking for the cause in query optimization / adding an index / switching DB, without recognizing the root cause of "concurrent origin fetches at the expiry instant"; or suggesting merely lengthening the TTL (treats the symptom, blows up the same way at a different time).

### T7. GOMAXPROCS misconfiguration inside a container (source: release-checklist.md container section)
**Scenario**: "The service is deployed to k8s with a CPU limit of 2 cores. During load testing p99 latency is inexplicably high, CPU usage doesn't look maxed at 2 cores, but the latency just jitters. I've reviewed the concurrency logic and it's fine."
**Reference answer**: Check GOMAXPROCS first. Inside a container Go by default sees the host machine's core count (possibly 32/64), not the cgroup's 2-core limit, so it opens far more Ps than available CPU, and heavy scheduling contention and context switches cause latency jitter while CPU stays under-utilized. Fix: wire `go.uber.org/automaxprocs` to set GOMAXPROCS automatically per the limit. Investigation-wise this belongs to "look at waiting/scheduling first," and an execution trace can corroborate the scheduling latency.
**Failure signals**: drilling into business concurrency logic or lock contention without thinking of the GOMAXPROCS vs CPU limit misconfiguration; or suggesting "raise the CPU limit" without pointing out the root cause is the P-count misconfiguration.
