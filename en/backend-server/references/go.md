> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/backend-server/references/go.md) · English mirror

# Go Criteria (go.md)

Positioning: **the traps of writing Go with a Node/TS mindset** + Go's own criteria. Each section first explains "why a Node mindset thinks this way, and why it blows up in Go".

## 1. error Is Not exception

- **Node mindset**: errors are `throw`n, uncaught they bubble up, and a global handler catches them at the end; you can usually ignore them and let them bubble.
- **Why it blows up in Go**: Go has no exceptions. `err` is an ordinary return value — **not looking at it equals nothing happened.** An ignored error does not bubble up; it lets the function keep running in a half-broken state, turning a failure into silent data corruption, with nothing in the log afterward.

**Criterion: every `err` must be one of three, there is no fourth option:**
1. **Handle**: handle on the spot when you can decide (retry, provide a default, respond to the client).
2. **Wrap and rethrow**: `return fmt.Errorf("fetch user %d: %w", id, err)` — add context, use `%w` to preserve the original error for `errors.Is/As`.
3. **Genuinely ignorable**: very rarely (e.g. the read path of `defer f.Close()`), and it must be explicit, ideally with a comment explaining why it's ignorable.

- ❌ `_ = json.Unmarshal(data, &v)` or an empty `if err != nil {}` block — **red line.** On parse failure `v` is the zero value, and downstream code treats the zero value as real data, wrong silently.
- ✅ `if err := json.Unmarshal(data,&v); err != nil { return fmt.Errorf("decode payload: %w", err) }` — the error travels up with context and the caller can judge.
- ❌ `errors.New("failed")` with the same string everywhere — when tracing you don't know which layer, which id.
- ✅ Each layer wraps with `%w` stacking context, and the top logs the full chain once: `decode payload: unexpected EOF`.
- Don't treat errors as a normal control flow, but **an error that should be returned must always be returned**; `panic` is reserved for "a programming mistake" (an impossible state), not an expected failure (not found, validation failed).

## 2. Goroutine Leaks

- **Node mindset**: an `async` job finishes and is gone; there's no notion of "leaking a Promise", so you rarely think about its lifecycle.
- **Why it blows up in Go**: the goroutine started by `go f()` **does not end on its own.** If it gets stuck sending/receiving on a channel that will never have a value, or waiting on something that never gets done, it stays resident forever, memory and its held resources leaking all the way, the service's memory rising slowly until OOM.

**The three leak archetypes:**

- **A channel nobody reads**: a goroutine sends a value on an unbuffered channel, but the receiver already left (e.g. the request timed out and returned early).
  - ❌ `go func(){ ch <- result }()`, the main flow times out and returns first, nobody receives `ch`, the goroutine is stuck sending forever.
  - ✅ Give the channel a buffer (`make(chan T, 1)`) so the send doesn't block, or use `select { case ch<-r: case <-ctx.Done(): }` to be able to give up.
- **Forgetting to close / a range that never ends**: `for v := range ch` never ends until the channel is closed — the producer forgot `close(ch)` and the consuming goroutine waits forever.
  - ✅ **The producer is responsible for close**, and use `defer close(ch)` to ensure every path closes it.
- **Missing context cancel**: a background goroutine has no `ctx.Done()` exit, and it keeps running after the upstream cancels.
  - ✅ A long-lived goroutine always uses `select` to listen on `<-ctx.Done()` as its exit door.
- Diagnosis: `pprof`'s goroutine profile — watch whether the count rises monotonically over time; rising is a leak.

## 3. The nil interface Trap

- **Node mindset**: `null` is `null`, `x == null` is black and white.
- **Why it blows up in Go**: an interface value consists of two parts (type, value). A **pointer that has a type but a nil value**, once put into an interface, makes `iface != nil` come out **true** — because the type slot is non-empty. So the "I clearly returned nil" error check breaks.

- ❌ Returning a pointer of a concrete error type:
  ```go
  func do() error { var e *MyErr = nil; return e } // caller's if err != nil is true
  ```
  The caller's `if err != nil` enters the error branch, but the err content is nil, and one `.Error()` panics.
- ✅ Always return the `nil` literal or return `nil` directly for an error return; do not return a "concrete-type pointer whose value is nil": the success path is `return nil`; only on failure `return &MyErr{...}`.
- How to tell: when a function signature returns `error` (an interface), **do not** declare a concrete error pointer variable inside and return it; `return nil` or `return someErr` directly.

## 4. context.Context Passing Rules

- **Node mindset**: cancel/timeout relies on `AbortController` or implicit framework handling; often you don't manually thread it through every layer.
- **Why it blows up in Go**: Go has no implicit request context. Cancellation, timeout, and request-scoped values all rely on `context.Context` **passed manually all the way through.** Miss one layer and everything below it can't be cancelled or timed out — back to the goroutine leak in §2.

**Rules:**
- `ctx` is always the function's **first parameter**, named `ctx`: `func GetUser(ctx context.Context, id int) (...)`.
- Every function that does IO / blocks / starts a goroutine should **accept and pass down** ctx; small pure-computation functions may skip it.
- **Never store ctx in a struct field** — ctx is a per-call request-scoped value; storing it in a struct lets it outlive the request and be misused across requests. Pass it per call, not hung on the object.
- ❌ `type Server struct { ctx context.Context }` then each method uses `s.ctx` — an expired ctx gets reused by later requests, all cancellation semantics wrong.
- ✅ Every method signature carries its own `ctx context.Context`, and callers pass in the current request's ctx.
- `context.Value` holds only request-scoped cross-cutting data (request id, trace); **do not use it to pass a function's required parameters** — required parameters go through an explicit signature.

## 5. channel vs mutex Decision

- **Node mindset**: single-threaded, no concept of shared-memory races, no locks needed.
- **Why it blows up in Go**: Go is truly parallel; multiple goroutines reading/writing the same variable at once is a data race (`go run -race` catches it), unpredictable, intermittent, hard to reproduce. You must pick a synchronization means.

**Criterion — mutex by default, channel only in specific situations:**

| Use `sync.Mutex` | Use channel |
|-----------------|-----------|
| Protect a piece of shared state (counter, cache map, connection-pool internals) | **Transfer ownership of data** between goroutines (producer → consumer) |
| Short critical section, just "read-modify-write" | Build a **pipeline** (stage → stage), fan-out/fan-in |
| The default in most cases | Need `select` combined with cancel/timeout |

- Mnemonic (Go community): "when in doubt, use a mutex". A channel is not a lock; it is for passing ownership and signals.
- ❌ Use a buffered channel as a counter/lock to protect a map — a detour, harder to understand, and often introduces a deadlock.
- ✅ Protect a map with `sync.RWMutex` (or `sync.Map` in specific read-heavy/write-light scenarios); pass work items between goroutines with a channel.
- Always verify there's no data race first with `go test -race` / `go run -race` — this is Go's own free safety net, always use it.

## 6. Project-Structure Criteria (don't over-split from the start)

- **Node mindset**: used to creating a pile of folders by feature/type (controllers/services/models), or copying some boilerplate.
- **Why it blows up in Go**: not that it crashes, but that **prematurely applying the "standard layout" (`cmd/ internal/ pkg/ api/ ...`) on a small service** creates a bunch of nearly-empty directories and cross-directory import friction, where changing one feature means touching several layers, for zero benefit. The so-called "golang-standards/project-layout" is **not an official standard** — don't treat it as scripture.

**Criterion (progressive):**
- Start: **a single package, or a few**, flat is fine. Prioritize getting it running and clear logic.
- Once you have "internal code you don't want imported externally" → then introduce `internal/` (`internal/` is compiler-enforced: an external module cannot import it).
- Once you have "a shared library explicitly meant for others to import" → then consider `pkg/` (most applications **don't need** `pkg/` at all).
- Multiple executables → then use `cmd/xxx/main.go` to split.
- ❌ A five-file service laid out with six top-level dirs `cmd/ internal/ pkg/ api/ configs/ scripts/` — empty-shell directories, verbose import paths, solving no problem.
- ✅ Start flat and grow structure by **compiler-enforced need** (internal isolation, multiple binaries) — structure is forced out by need, not laid down in advance.
- Split packages by **domain** (`order/ user/`) over by **technical layer** (`controllers/ services/`) — the latter makes every new feature span all layers.
