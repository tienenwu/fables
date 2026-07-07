> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/go-concurrency/references/backpressure-limits.md) · English mirror

# Backpressure and Throttling Criteria (backpressure-limits.md)

Applies to: any boundary where "the producer may outpace the consumer," setting timeouts, adding throttling/circuit breakers, tuning connection pools. Core: **a system's throughput is determined by its slowest resource; you either actively limit inflow, or you passively OOM/avalanche.**

## 1. Backpressure Is Not Optional

**An unbounded queue / channel does not solve a speed mismatch, it only defers the OOM.** As soon as production exceeds consumption for any stretch of time, the unconsumed items pile up in memory without ceiling, and a spike OOMs directly; moreover, before the OOM, GC has to sweep that garbage, slowing the whole service first.

**Criterion: any boundary where production might exceed consumption needs two things:**
1. **Bounded**: give the channel an explicit buffer size, cap the queue's capacity.
2. **An explicit "what happens when it's full" decision**: pick one of three, hard-coded into the program; it cannot be absent.

| What happens when full | Applies to | Cost |
|-----------|------|------|
| **block** (sender blocks waiting for a slot) | Fine to slow the upstream down (internal pipeline) | Backpressure propagates upward; the topmost upstream must tolerate slowing down |
| **drop** (discard the new or the old) | Loss is tolerable (metrics, log, real-time streaming) | Data is dropped, must be acceptable |
| **reject** (return an error to the caller, e.g. HTTP 429) | Public-facing API, better to reject than to fall over | The caller sees a failure, but the service stays alive |

- ❌ `ch := make(chan Job)` followed by `go func(){ for { ch <- newJob() } }()` — no bound, no what-happens-when-full: at a spike either the goroutines are all stuck on send or memory blows up, pick one.
- ✅ `ch := make(chan Job, 1000)` + `select { case ch <- job: default: return ErrBusy }` (reject semantics) — when full, return an error immediately, the service stays up.
- ✅ When a public API is overloaded, return `429 Too Many Requests` + `Retry-After`, which beats letting requests queue indefinitely until they all time out — fast failure lets callers back off.
- Backpressure is only useful if it propagates all the way up to the "inflow source": worker slow → channel full → the HTTP-receiving layer returns 429 → client backs off. If any layer in between is unbounded, backpressure breaks there, and that layer blows up first.

## 2. Rate Limit Selection

**Criterion: for single-machine throttling use `x/time/rate` (token bucket) as the default; only reach for a Redis-class distributed limiter when "multiple instances must share the same quota."**

- Single machine protecting itself or protecting downstream → `rate.NewLimiter(r, b)`: `r` is the per-second refill rate, `b` is the burst capacity. `limiter.Wait(ctx)` blocks waiting for allowance (ctx-cancelable); `Allow()` doesn't wait and just decides yes/no.
- ❌ Reaching for Redis distributed throttling from the start "just in case" — one more network round-trip, one more failure point; Redis goes down and throttling goes down with it. If single-machine suffices, don't introduce it.
- ✅ Start with `x/time/rate` on a single machine. Only go distributed when you genuinely need a "cluster-wide N per second" global quota (e.g. account-level limits on a third-party API), and think through whether to fail-open or fail-closed when Redis is unavailable.
- burst (`b`) is not better bigger: a large burst = allowing a big instantaneous wave that can crush downstream in a moment. Set burst to the instantaneous volume downstream can withstand.

## 3. Timeout Layering: Budget Decreasing Layer by Layer

**Iron rule: the outer layer sets the total budget; each inner layer can only take the "remaining budget," and an inner timeout must always be < the outer.** Violating this produces the wasted work of "the outer layer has given up and returned an error while the inner layer keeps foolishly waiting."

- The entry point (HTTP handler) sets the total budget the moment it receives the request: `ctx, cancel := context.WithTimeout(r.Context(), 3*time.Second)`.
- Every IO call below passes this `ctx`; do not each open a longer timeout of their own. If you need shorter, you can `WithTimeout(ctx, shorter)` again — but only shorter.
- ❌ handler sets 3s, and an internal DB call independently sets `WithTimeout(context.Background(), 5s)` — the request already returns 504 at 3s, yet this DB query runs another 2 seconds, holding a connection and a goroutine doing work no one will receive.
- ✅ The DB query uses the `ctx` passed down from the handler (or `WithTimeout(ctx, 2s)`) — the moment the outer layer cancels, the query cancels with it and resources are released immediately.
- Don't forget `defer cancel()`: not calling the cancel returned by `WithTimeout` leaks the timer and the context (`go vet` will warn).
- Leave slack in the budget for retries: with a 3s total budget, if one retry is allowed, a single attempt's timeout must be < 1.5s, otherwise the retry won't finish before the whole thing times out.

## 4. Load Shedding and Circuit Breaker: When You Really Need Them

**Criterion: these two are survival measures for when "a dependency may avalanche," not a standard ritual for every service. If the dependency is stable and failures don't spread, you don't need them — don't add them yet.**

- **circuit breaker**: when a downstream keeps failing, short-circuit it — fail fast and stop hitting it, give it room to breathe, periodically probe for recovery. **The signal you really need it**: one downstream slows down and your goroutines are all stuck waiting on it, dragging you down too (cascading failure). Use something like `sony/gobreaker`.
  - ❌ One downstream hiccup and you retry infinitely + every request actually goes and hits it — amplifying the downstream's transient fault into a sustained beating so it never recovers.
  - ✅ When the breaker is open, return a fallback / error directly, don't hold resources waiting; when half-open, let a small number of probes through to test recovery.
- **load shedding**: when overloaded, **actively drop a portion of requests** to preserve core traffic, rather than everyone slowing to death together. Criterion: when queue depth / p99 latency / goroutine count exceeds a threshold, return 503 directly to low-priority requests.
  - ❌ Still accepting everything when overloaded, so every request is super slow and they all time out, i.e. 100% failure — worse than actively dropping 30% to preserve 70% success.
  - ✅ With a clear overload metric (inflight count > threshold), shed; better to reject a portion so that accepted requests complete normally.
- Both have costs (complexity, misjudgment rejects legitimate requests). **Don't add them to internal small services with no avalanche risk** — adding them is a liability.

## 5. Connection Pool Sizing (High-Concurrency View)

Reuse the criteria from go.md/backend-server; here we make the **waiting queue** explicit from a concurrency angle: a connection pool is not better bigger, its ceiling is bound by a downstream hard limit, and once the pool is full, requests **queue on your side waiting for a connection**.

- **Hard ceiling: `the DB's max_connections ÷ number of application instances`**. 10 instances sharing one DB with `max_connections=100` means each instance's pool ceiling ≈ 10 (and you must reserve buffer for migration and monitoring connections). Exceed that and instances fight each other, and someone fails to get a connection and errors.
- ❌ Each instance `SetMaxOpenConns(100)` running 10 instances — instantly wanting 1000 connections while the DB only gives 100, so most requests are stuck waiting for a connection or rejected by the DB, and the DB itself slows down from too many connections.
- ✅ Slice down from the DB's total capacity to per-instance, set `SetMaxOpenConns` to that value; don't set `SetMaxIdleConns` too low (otherwise the cost of frequently building new connections eats the gains); set a `SetConnMaxLifetime` ceiling so connections rotate (in concert with the DB-side timeout and load balancing).
- The behavior when the pool is full must be clear: `db.Query` will **block waiting for a connection** until the ctx times out. So connection pool sizing must pair with §3's timeout — a wait with no timeout is an invisible unbounded queue.
- Distinguish "pool too small" from "downstream too slow": look at the pool's `WaitCount` / `WaitDuration` (`db.Stats()`). High waiting = pool saturation, but first confirm it isn't the query itself being slow (then you should optimize the query, not enlarge the pool; enlarging only shifts the pressure onto the DB).
