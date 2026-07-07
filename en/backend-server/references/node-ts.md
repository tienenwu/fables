> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/backend-server/references/node-ts.md) · English mirror

# Node.js / TypeScript Criteria (node-ts.md)

Applies to: writing a Node/TS backend, async error propagation, event loop, type boundaries, dependency choice.

## 1. Event-Loop Blocking Criterion

**Core fact: Node is a single-threaded event loop. Any synchronous CPU-intensive work freezes the whole process — all concurrent requests stall together.**

- How to tell: is this a **synchronous, O(n)-in-input CPU job** (large JSON parse/stringify, crypto hashing, image processing, compression, regex backtracking)? Yes → it cannot run synchronously on the request path.
- Ways out: ① offload to `worker_threads` (CPU-intensive and must stay in Node) ② hand it to an external service/queue ③ process in chunks via streaming to avoid loading it all at once.
- ❌ Synchronously `JSON.parse` a 50MB string in a request handler, or a `for` loop computing over a million rows — for those few hundred ms every other request is starved.
- ✅ Offload big computation to `worker_threads` or split into batches with `await` to yield the event loop (`setImmediate` slicing).
- Hash passwords with the **async version** (bcrypt.hash's async API); the sync version blocks the event loop.
- Beware catastrophic regex backtracking (ReDoS): feeding user input to a regex with nested quantifiers pins the CPU at 100%.

## 2. Async Error Propagation (unified pattern)

**Every async path's error must have a home: either awaited and caught by try/catch, or attached to a centralized error handler. Missing one is an unhandled rejection.**

- **Unified pattern**: business errors are thrown upward and turned into the §API error envelope by a **single** error-handling middleware (Express `(err,req,res,next)` / Fastify errorHandler). Handlers do not each `res.status(500)`.
- ❌ Each handler does its own `try/catch` then `res.json` in some format — inconsistent formats, and forgetting one `await` misses it.
- ✅ Handlers only do business and throw typed errors; the middleware catches centrally, outputs uniformly, logs uniformly.
- **Forgetting await is the most common bug**: `doAsync()` not awaited, its rejection becomes unhandled, the error message and stack are lost, and the function returns early.
  - ❌ `user.save(); res.json(ok)` — the save failure goes unnoticed, ok is returned but nothing was saved.
  - ✅ `await user.save(); res.json(ok)` — a failure throws and is caught by the middleware.
- **fire-and-forget must be explicit**: a background job you truly don't await must carry its own `.catch(logError)`, no going naked.
- Process-level backstop: `process.on('unhandledRejection')` records and (per policy) lets the process restart — but this is a safety net, not normal error handling; relying on it to catch business errors is a design failure.

## 3. Type Boundaries (runtime validation only at the IO boundary)

**TypeScript types don't exist at runtime. `req.body as UserInput` is a lie — the compiler believes it, but at runtime it could be anything.**

- Criterion: data **from outside the process** (HTTP, a DB's JSON column, an external API, env, files, queues) → parse and validate with a runtime schema (zod, etc.) on entry, producing a trustworthy type. Passing between in-process functions → trust the TS type, no re-validation.
- ❌ `const body = req.body as CreateOrder` — `as` only fools the compiler; a missing field/wrong type blows up bizarrely deep down as `undefined`.
- ✅ `const body = CreateOrder.parse(req.body)` — bad data is stopped at the boundary, return 400/422, and the interior always gets something valid.
- An external API response is equally untrustworthy: the result of `await fetch().then(r=>r.json())` must be parsed, don't `as` it directly.

## 4. When `any` Is a Red Line

- `any` turns off **all** type checking on that value and is contagious (a property of `any` is still `any`) — one `any` can strip protection from a whole call chain.
- Criterion: don't know the type → use **`unknown`** to force yourself to narrow before use (parse/type guard), not `any`.
- ❌ `function handle(data: any)` then `data.user.name` dotting all the way down — it only blows up at runtime with `undefined`, the type system is a mere facade.
- ✅ `function handle(data: unknown)` → first `Schema.parse(data)` then use — the compiler forces you to prove the shape.
- Tolerated exception: interfacing with an untyped legacy third-party library, a genuinely dynamic corner — but **contain it locally** (parse into a known type on the spot), don't let `any` leak out.
- Turn on `strict: true` in `tsconfig`; when `as any` is an escape hatch, add a comment explaining why it's safe.

## 5. Dependency-Choice Criteria (the trade-offs of a left-leaning ecosystem)

- **Every dependency is a permanent liability**: supply-chain risk, maintenance stopping, breaking changes, bundle bloat. Before adding, ask "can the standard library / an existing dependency do it".
- Criteria (whether to introduce a package): ① is what it saves **trivial code or a genuinely hard problem**? Write the trivial ones (left-pad, is-odd) yourself. ② what's its maintenance status (recent releases, responsive issues, download count)? ③ how many transitive dependencies (`npm ls` to see depth)?
- ❌ Pull in a big library dragging 20 transitive dependencies just to format a date — trading attack surface and size for something `Intl`/native could do.
- ✅ For core capabilities (web framework, ORM, validation) pick mature, mainstream, actively-maintained ones, and pin versions (lockfile in git); for corner-case small features prefer native/self-written.
- Security: `npm audit` regularly; use a lockfile for reproducible builds; before introducing, check whether the package was recently hijacked/tampered.
- Versions: `^` allowing automatic minor upgrades carries breaking risk; for critical dependencies consider pinning tighter + proactively upgrading periodically.
