> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/go-concurrency/references/release-checklist.md) · English mirror

# High-Concurrency Pre-Release Mandatory Checklist (release-checklist.md)

Applies to: a Go service going to production high traffic, changing concurrency/resource-related settings, investigating "fine on one machine at low traffic, blows up in production."
Core fact: **leaks, lock contention, pool saturation, GOMAXPROCS misconfiguration, fd limits — none of these can be verified at low-traffic single-machine, they only surface under load.** This checklist targets exactly this class of trap.

## Load Testing Is a Hard Requirement (Not Optional)

- [ ] **Have one round of load testing hitting 1.5x the target RPS**, not just a few manual requests. Tools: `k6` / `vegeta` / `wrk`. The 1.5x is to see the headroom margin at the spike, not to land exactly at the target value.
- [ ] During load testing, observe two things; either one being wrong means it didn't pass:
  - **p99 latency** — is it still within SLA under load (the average lies, spikes hide in the tail).
  - **Whether goroutine count rises monotonically** (`/debug/pprof/goroutine`) — not falling back after load testing ends = a leak, and chronic OOM after release.
- [ ] During load testing, simultaneously watch the DB connection pool `WaitCount`, the memory curve, and GC frequency — these are all 0 at low traffic, saturation only shows under load.
- ❌ "A few `curl`s locally are fine" so you ship — low traffic has zero evidentiary weight for concurrency problems, equivalent to no verification.
- ✅ Only after load testing finishes with goroutine count back to baseline, p99 on target, and memory stable does concurrency verification count as passed.

## Container Environment (The Most Common "Only Blows Up in Production")

- [ ] **GOMAXPROCS aligned to the CPU limit**: inside a container, Go by default sees the "host machine's core count," not the cgroup's CPU limit. Host has 64 cores, your limit is 2 cores, yet Go opens 64 Ps, causing heavy scheduling contention and latency spikes.
  - Fix: `import _ "go.uber.org/automaxprocs"` (sets automatically per the cgroup limit) — a one-line fix; Go 1.25+ also has native improvements but explicit is still recommended.
  - ❌ Ignoring it, so inside the container GOMAXPROCS = host core count — P count far exceeds available CPU, context switches and scheduling latency eat the performance, and load-test p99 is inexplicably high.
- [ ] **fd / ulimit ceiling**: high concurrency = many open sockets/connections, each consuming a file descriptor. The default `ulimit -n` is often 1024, so at a spike you get `too many open files` and all new connections are rejected. Before release, confirm the limit is raised high enough (container/systemd `LimitNOFILE`).

## Monitoring (Without These You're Flying Blind)

- [ ] **The four golden signals** (Google SRE): latency (p50/p99), traffic (RPS), error rate, saturation. Missing any one and a whole class of problems is invisible.
- [ ] Add two Go-concurrency-specific metrics: **goroutine count** (early leak warning), **connection pool saturation** (`db.Stats()`'s InUse/Idle/WaitCount).
- [ ] These metrics must be visible during load testing, not wired up only after release — load testing is precisely how you verify the monitoring can catch problems.

## Graceful Shutdown (Draining Under High Load)

- [ ] On receiving SIGTERM: stop accepting new requests → wait for in-flight requests to drain → close. `http.Server.Shutdown(ctx)` does the first two steps.
- [ ] **Draining must have a timeout ceiling**: give `Shutdown(ctx)`'s ctx an explicit timeout (e.g. 30s). Under high load in-flight requests may be many, and waiting infinitely means never closing, hanging the deployment.
  - ❌ `srv.Shutdown(context.Background())` with no timeout — under high load draining doesn't finish, the Pod can't stop, the rolling update hangs.
  - ✅ `ctx, cancel := context.WithTimeout(ctx, 30*time.Second)`: give draining 30 seconds, force close beyond that, remaining requests rely on client retries.
- [ ] Shutdown order: first close the HTTP server (stop new requests), then close background workers and the DB connection pool — reversed, requests still being processed would hit an already-closed DB.

## Retry Storm Protection

- [ ] **Retries always add backoff + jitter**: fixed-interval retries make all clients march in lockstep, and the instant downstream recovers it's pounded simultaneously again. Use exponential backoff + random jitter to spread out the retry times.
  - ❌ `for i := 0; i < 3; i++ { if err := call(); err == nil { break }; time.Sleep(1*time.Second) }` — fixed 1s, no jitter; one downstream hiccup and all clients retry in lockstep = a retry storm, amplifying a short fault into an avalanche.
  - ✅ Backoff `base * 2^i` + `rand` jitter, and set a **retry budget** (a ceiling on the overall retry proportion, e.g. < 10% of traffic) — stop retrying beyond that, don't let retries become a DDoS of your own.
- [ ] Only retry operations that are **safe to retry**: reads and idempotent writes are fine; non-idempotent writes (charging, placing an order) need an idempotency key before retrying, otherwise they execute twice.
- [ ] Retries must take the ctx: once the outer timeout is up, no more retrying (see the budget allocation in backpressure §3).

## Pre-Release Item-by-Item Summary (Mechanical Check)

- [ ] `go test -race ./...` all green (race is a hard requirement, see profiling §2).
- [ ] Load test at 1.5x target RPS has run, p99 on target, goroutine count back to baseline after the load test.
- [ ] automaxprocs is wired (or confirm the runtime environment's GOMAXPROCS is correct).
- [ ] fd/ulimit, connection pool ceiling, and per-layer timeout budgets have all been aligned once.
- [ ] Monitoring for the four golden signals + goroutine count + pool saturation are all present.
- [ ] Graceful shutdown carries a drain timeout; retries carry backoff+jitter+budget.
