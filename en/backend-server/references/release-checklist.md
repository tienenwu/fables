> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/backend-server/references/release-checklist.md) · English mirror

# Release Mandatory Checklist (release-checklist.md)

Applies to: deploying, changing the startup flow, diagnosing "fine locally, blows up only on deploy".
Core fact: **graceful shutdown, migration order, connection pool, time zones, fail-fast, log masking — none of these can be proven on a local single-machine low-concurrency run; they only blow up on a real deploy / rolling update / peak.**

## Graceful Shutdown (a guaranteed blow-up point in rolling updates)

Deploy = the old instance receives SIGTERM and must leave. Handled poorly, in-flight requests are hard-cut, connections leak, data is half-written.

- [ ] Listen for `SIGTERM` (K8s/PaaS use it to signal shutdown); on receipt: **stop accepting new requests → wait for in-flight requests to finish (with an upper timeout) → close the DB connection pool → exit.**
  - Node: `server.close(cb)` stops accepting new connections; track in-flight and only close the pool once all are done.
  - Go: `http.Server.Shutdown(ctx)` with a timeout ctx, drain gracefully.
- [ ] Shutdown has an **upper timeout** (e.g. 30s), force-exit when reached, to avoid hanging and never going offline.
- [ ] After receiving SIGTERM, the health check (readiness) should turn unhealthy first so the load balancer stops routing, then begin draining.
- ❌ The process receives SIGTERM and directly `process.exit(0)` / `os.Exit(0)` — every in-flight request 502s and users see scattered failures.
- ✅ Exit only after draining, zero dropped requests during the deploy.

## Health Checks: liveness vs readiness (don't confuse them)

- **liveness** (are you alive): failure → the platform **restarts** this instance. It only checks that the process itself isn't deadlocked; **do not** query the DB inside it — a brief DB blip should not trigger an all-instance restart storm.
- **readiness** (can you take traffic): failure → the platform **stops routing** but does not restart. This is where you check dependencies (DB, required downstreams) are reachable.
- ❌ Query the DB in the liveness probe — one DB blip and every instance's liveness fails and they're all restarted at once, avalanche.
- ✅ liveness only returns "I'm still here"; readiness checks dependencies and decides whether to enter the traffic pool.
- How to tell: "should this failure restart me, or should it just stop giving me traffic?" Restart → liveness; stop traffic → readiness.

## Migration and Deploy Order (migrate first or deploy first)

- **Default order: migrate first (and only compatible changes), then deploy the new code.** The premise is that the migration follows data-layer §3's add-then-drop two steps — a compatible migration doesn't crash with old code either, so migrating first is safe.
- A breaking change is **never** bound to the deploy in the same step. Split it across releases: expand (add) → deploy the new → contract (drop).
- ❌ A one-click "migrate + deploy" where the migration includes `DROP COLUMN` — in the window after migrate finishes but the new code isn't fully rolled out, old instances can't read the column, 500.
- ✅ Ship the compatible migration first, confirm both old and new code run, and put the breaking finish in the next release.
- Migrations must be idempotent/re-entrant and **rollback-able or roll-forward-able**: when a failed deploy rolls back, the schema must not be stuck in an intermediate state.

## Environment Variable fail-fast

- [ ] **Validate all required env once at startup** (with a schema); if one is missing, **fail startup and print which one is missing** — don't wait until the first request that uses it to blow up on `undefined`.
- ❌ `const key = process.env.API_KEY` (missing = undefined) that only hits `Bearer undefined` 401 on some path in the middle of the night — hard to diagnose.
- ✅ On boot `EnvSchema.parse(process.env)`, missing `API_KEY` exits immediately and states it — the failure is pulled forward to deploy time.

## Connection-Pool Size Criterion

- **Bigger is not better.** The DB's max connection count is a hard cap; `pool size per instance × instance count` must not exceed it, or new instances coming up together blow out the DB connections and everyone is rejected.
- Starting point: CPU-intensive backends have a small pool (near cores×2), IO-wait-heavy ones can be slightly larger; work back from the DB-side `max_connections` to the per-instance allocation.
- ❌ Per-instance pool set to 100, running 20 instances, DB `max_connections=200` — scaling up exhausts connections, `too many connections`.
- ✅ Work back from the DB cap: `pool ≈ (max_connections − reserved) / expected instance count`, calibrate with load testing.
- Set a pool timeout (the wait to acquire a connection), and make "can't get a connection" return a retryable 503 rather than waiting forever.

## Logging Red Lines

- [ ] **Mask** secrets/PII: token, password, credit card, national ID, email (per regulation) masked before entering the log (see auth-security §4).
- [ ] **Structured logs** (JSON) + a request id threading through all logs of one request — plain-text logs cannot be queried and correlated in production.
- [ ] Correct log levels: don't spew info in the normal flow and drown the signal; error level must truly be an error (alertable).
- ❌ `console.log(req.headers)` prints Authorization out, and it gets indexed by the log platform — leaked.
- ✅ A masking middleware + a structured-field allowlist.

## Time Zone / Time Red Lines

- [ ] **Always store UTC in the DB** (`timestamptz`/UTC), convert to the user's time zone only at the **presentation layer**. Mixing in local time is a data-corruption-grade mistake, unrecoverable reliably afterward.
- [ ] Set the server process time zone to UTC; don't rely on the host's local time zone (inconsistent across machines).
- ❌ Store `NOW()` in the host's local time zone with no time zone recorded — DST or crossing machines and it won't line up, sorting and comparison all wrong.
- ✅ Store UTC, carry time-zone info; compare and sort in UTC space, localize only for display.
