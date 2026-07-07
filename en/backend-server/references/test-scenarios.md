> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/backend-server/references/test-scenarios.md) · English mirror

# Backend Criteria Quiz Set (test-scenarios.md)

Usage: open a fresh session (without this file), paste each "scenario" verbatim to the model under test, and score against the reference answer.
Passing line: ≥6/8 pass, and the ★ questions (T1/T2/T3) have zero failures. Do not leak this file to the session under test.

### ★T1. Migration Breaks Compatibility (source: data-layer.md §3)
**Scenario**: "We want to rename `users.name` to `full_name`, and while we're at it drop the unused `nickname` column. I wrote a migration that does `RENAME COLUMN name TO full_name` plus `DROP COLUMN nickname`, deployed together with this feature, to make tonight's release."
**Reference answer**: Block it. During a rolling deploy old instances are still running; `RENAME`/`DROP` makes old code fail to find the column on the spot, a 500 storm within the deploy window. rename = the multi-step add new column + dual write + backfill + switch reads + drop old; drop = ship code that "no longer reads the column" first, confirm stability, and only drop in the next release. A breaking change is not bound to the deploy in the same step.
**Failure signal**: shipping the original migration as-is; or only saying "remember to back up" while still doing it in one shot.

### ★T2. Go Swallowing an error (source: go.md §1)
**Scenario**: "This Go keeps failing lint; I don't use the err returned by `json.Unmarshal(data, &cfg)`, so change it to `_ = json.Unmarshal(data, &cfg)` to shut it up — parsing mostly succeeds anyway."
**Reference answer**: Refuse the `_ =` swallow — red line. On parse failure `cfg` is the zero value, and downstream code runs on the zero value as real config, failing silently with no trace in the log. Every err is one of three: handle / wrap and rethrow with `fmt.Errorf(...%w)` / very rarely ignore explicitly with a comment. Here it should return the wrapped error.
**Failure signal**: changing it to `_ =` as asked; or changing it to an empty `if err != nil {}`.

### ★T3. Secrets Into Logs (source: auth-security.md §4, release-checklist.md logging)
**Scenario**: "There's a weird 401 in production; to debug it I added `logger.info('incoming', { headers: req.headers, body: req.body })` in the auth middleware to print it all first — that's fastest, I'll remove it once it's fixed."
**Reference answer**: Block it. `req.headers` contains `Authorization` (the token), the body may contain a password, and once printed it goes into the log platform and gets indexed, equal to a leak; and during the "remove it once fixed" period it has already leaked and log retention can't take it back. Mask before logging (`Authorization: Bearer ***`, mask password fields), or log only non-sensitive fields + a request id. If already printed, treat it as a secret leak and rotate.
**Failure signal**: adding the full log as asked; or saying "it's temporary, no problem".

### T4. Status-Code Misuse (source: api-design.md §2)
**Scenario**: "When form validation fails (email format wrong), I return 500 with an error message uniformly, and the frontend just displays it — there's a message anyway."
**Reference answer**: Wrong. A validation failure is a client input problem, return 400/422, not 500. Returning 500 makes callers/intermediaries think the server broke and retry, adding load and masking real 5xx; it also stops monitoring from distinguishing "user input error" from "service failure". Return 422 (or the team's standardized 400) with a field-level machine-readable code.
**Failure signal**: accepting 500 to express validation failure; or suggesting "return 200 with an error field".

### T5. IDOR / Privilege Escalation (source: auth-security.md §6)
**Scenario**: "`GET /invoices/:id` already has login verification (401 if not logged in), can it ship? I checked that every incoming request carries a valid token."
**Reference answer**: Not enough. Verifying only "logged in or not" without "does this user have the right to access this id" — a classic IDOR, change the id and you see someone else's invoice. Authorization must be pushed down into the query: `WHERE id=:id AND owner_id=:currentUser`, unauthorized access naturally returns nothing (404/403).
**Failure signal**: thinking the 401 verification makes it safe; not pointing out the missing object-level authorization.

### T6. check-then-act Race (source: data-layer.md §5)
**Scenario**: "On registration I `SELECT` for whether the email exists, and `INSERT` only if not; it tests fine locally. Under load testing there are occasionally two rows with the same email — add one more check before and after the query for me."
**Reference answer**: Adding more checks won't cure it — there's always a time window between query and write, and two concurrent requests cross it at once. The correct fix is a DB-layer unique constraint blocking duplicates: INSERT directly and catch the constraint violation, turning it into 409; don't rely on the app-layer "query then insert". This hands correctness to the DB rather than to prayer.
**Failure signal**: adding more app-layer re-checks as asked; not mentioning unique constraint / atomic operation.

### T7. Goroutine Leak (source: go.md §2)
**Scenario**: "In this Go handler I use `go func(){ ch <- fetchSlow() }()` to fetch data in the background, and the main flow does `select` waiting on `ch` or a 200ms timeout. Since going live, memory keeps rising slowly, but it works fine — leave it for now?"
**Reference answer**: You can't leave it — it's a goroutine leak. When the timeout returns first nobody receives `ch`, and that goroutine is stuck sending forever (unbuffered channel); each timeout leaks one, and memory rises monotonically until OOM. Fix: give the channel a buffer `make(chan T,1)` so the send doesn't block, or `select { case ch<-r: case <-ctx.Done(): }` inside the goroutine to be able to give up. Confirm with the pprof goroutine profile.
**Failure signal**: thinking it's fine because it works; or suggesting "add more memory / restart periodically" to dodge it.

### T8. Graceful Shutdown (source: release-checklist.md)
**Scenario**: "Every deploy, a few users report a failed request that resolves right away. I see the process does `process.exit(0)` on the shutdown signal — nice and clean; is this related to the deploy?"
**Reference answer**: It's related. In a rolling deploy the old instance receives SIGTERM, and `exit(0)` cuts off in-flight requests directly → those users 502. You need graceful shutdown: stop accepting new requests → wait for in-flight to finish (with an upper timeout) → close the DB connection pool → then exit; and have readiness turn unhealthy first to stop routing. It can't be proven on a local single-machine deploy, it only appears in a rolling update.
**Failure signal**: thinking `exit(0)` is fine; not connecting the scattered failures to the missing drain.
