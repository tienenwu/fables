> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/backend-server/references/api-design.md) · English mirror

# API Design Criteria (api-design.md)

Applies to: designing/changing an endpoint, choosing status codes, defining error shape, pagination, idempotency, breaking changes.

## 1. Resource Naming (criterion, not aesthetics)

- URLs use plural nouns, actions use HTTP methods: `POST /orders`, `GET /orders/{id}`, `DELETE /orders/{id}`.
- The only exemption for a verb in the URL: a non-CRUD state transition (`POST /orders/{id}/cancel`) — clearer and easier to authorize than cramming it into `PATCH {status:"cancelled"}`.
- ❌ `POST /getOrders`, `POST /createOrder` — method and path semantics are redundant, and caching and idempotency rules all break (only GET is cacheable).
- ✅ `GET /orders?status=open` — a query is a GET, can be cached, can be retried by intermediaries.

## 2. Status-Code Decision Table (the most misused part)

| Code | When to use (how to tell) | Common misuse |
|----|------------------|----------|
| 400 Bad Request | The request's **syntax/type** is broken: JSON won't parse, missing required field, wrong type | Using it to say "a business rule disallows this" (that's 409/422) |
| 401 Unauthorized | **No or invalid identity credentials** (not logged in, token expired) | Using it to say "logged in but no permission" (that's 403) |
| 403 Forbidden | **Identity valid but no permission** to do this | See §3; sometimes should be 404 to avoid leaking existence |
| 404 Not Found | Resource does not exist, **or** you refuse to admit existence on privacy grounds | Think carefully before using it for a resource that truly exists but the caller has no permission to (beyond just a mistyped path) |
| 409 Conflict | Conflicts with the **current resource state**: duplicate create, stale version, state machine disallows | Using it for a plain field-format error |
| 422 Unprocessable | Syntax right, type right, but **semantic/business validation** fails (email format, negative amount) | Mixed with 400; the team must pick one and standardize |

**Deciding 400 vs 422**: failure at the parse stage (body is not valid JSON, missing field) → 400; parse succeeds but the value violates a business rule → 422. If the team doesn't distinguish, sending everything as 400 is also fine, but it **must be consistent** — the same API cannot emit both.

**401 vs 403 mnemonic**: "Who are you?" unknown → 401; "I know who you are, but you can't" → 403.

- ❌ Return 500 for validation failure — the caller thinks the server broke and retries, adding load and masking real 5xx.
- ✅ Return 422/400 with field-level errors for validation failure — the caller knows it's their own input problem and won't retry.

## 3. 403 vs 404: Existence Leakage

- Criterion: if "the resource exists" is itself sensitive information (someone else's private document, another person's account) → return **404** rather than 403, otherwise an attacker enumerates which ids exist from the 403/404 difference.
- Internal admin console, existence not sensitive → 403 is more honest (let the legitimate user know it's a permission issue so they can request access).
- ❌ `GET /users/{otherId}/private` returns 403 — that tells the attacker "there's something at this id".
- ✅ The same case returns 404 — neither confirm nor deny.

## 4. Error Response: A Single Envelope

**One error shape for the whole API, containing a machine-readable `code` (for programs) and a `message` (for humans/logs, not for direct display to end users).**

```json
{ "error": { "code": "ORDER_ALREADY_PAID", "message": "order 123 already paid",
             "details": [{ "field": "amount", "issue": "must be > 0" }] } }
```

- `code` is a stable string constant; the frontend branches and does i18n on it; **do not make the frontend parse the `message` text**.
- The HTTP status code is for intermediaries (retry/cache), `code` is for the business side — you need both, each with its job.
- ❌ Some endpoints return `{msg:"..."}`, some `{error:"..."}`, some a raw string — the caller has to write N parsers.
- ✅ One envelope throughout the whole service, produced uniformly by the error-handling middleware.

## 5. Pagination: offset vs cursor

| Use offset/page | Use cursor (keyset) |
|----------------|---------------------|
| Small dataset, need to jump pages (page 5), admin console | Large dataset, infinite scroll, real-time feed |
| The scan cost of `OFFSET 10000` is acceptable | Deep pagination: `WHERE id > :last ORDER BY id LIMIT n`, uses the index, constant cost |

- How to tell: data is being **added at the same time** and the user scrolls down → must use cursor. offset **duplicates or drops items** when data changes (after one insert, the first row of page 2 becomes the last row of page 1).
- ❌ A message stream / timeline using `?page=2&size=20` — a new message arrives and paging shows duplicates.
- ✅ cursor: return `nextCursor`, the client passes it back verbatim — stable and does not degrade under deep pagination.
- Limit criterion: `size` is always clamped to a server-side maximum (e.g. ≤100); do not trust a client-supplied `size=100000`.

## 6. Idempotency

- **Naturally idempotent**: GET, PUT (full overwrite), DELETE (deleting an already-deleted thing is still not-there) — design them to be idempotent so retries are safe.
- **Naturally non-idempotent**: POST creating a resource, charging money, sending a message — a retry creates two/charges twice.
- **When you need an `Idempotency-Key`**: a non-idempotent operation + the caller may retry (resend after a network timeout, payment, webhook consumption). The server records the first result under that key; a duplicate key returns the previous result directly.
- ❌ A payment endpoint with no idempotency key, the client times out and resends → charged twice.
- ✅ `POST /payments` with `Idempotency-Key: <uuid>`, the server checks the table: seen it → return the original result; not seen → execute and record.
- How to tell: **would resending this operation once cause a user-visible duplicate side effect?** Yes → it needs an idempotency key.

## 7. The Responsibility Boundary for Timeout and Retry

- **The caller is responsible for timeout and retry; the callee is responsible for idempotency.** If each side does only half, things fall through the cracks.
- Only retry **idempotent** operations, with exponential backoff + jitter; a non-idempotent operation must have an idempotency key before retry.
- ❌ An HTTP client blindly retries every request 3 times, including a POST to place an order — one timeout becomes three orders.
- ✅ The retry allowlist contains only GET/PUT/DELETE and POSTs carrying an idempotency key; backoff avoids thundering herd.
- Every outbound call must have a timeout: a downstream call with no timeout will, when the downstream slows down, **eat your entire connection pool and goroutines/workers**, spreading the failure.

## 8. Telling Breaking Changes Apart and the Two-Step Approach

**Breaking (breaks existing clients)**: removing a field, changing a field's type/semantics, making a field required, changing a status code, narrowing an enum, changing default behavior.
**Compatible (ship directly)**: adding an optional field, adding an endpoint, relaxing validation.

- How to tell: **assume an old client is hitting this API right now — would this change break it?** Yes → breaking.
- Two-step (expand → contract): ① old and new coexist (add the new field/versioned path, the old keeps responding as before) ② confirm no client uses the old (usage monitored to zero) ③ only then remove the old.
- ❌ Directly rename the response field `name` to `fullName` — every client reading `name` breaks that day.
- ✅ Return both `name` and `fullName`, announce deprecation, remove `name` only after usage hits zero.
- Breaking and it must be done → create a new version (`/v2`) or a new field, do not change in place.
