> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/backend-server/references/auth-security.md) · English mirror

# Authentication and Security Criteria (auth-security.md)

Applies to: login, authorization, passwords, tokens, secrets, rate limit, defense against injection/privilege-escalation/SSRF.

## 1. Session vs JWT Decision Table

| Choose session (server state) | Choose JWT (self-contained token) |
|--------------------------|------------------------|
| Traditional web, single app, need instant logout/revocation | Stateless verification across services, mobile app, third-party authorization |
| Revoke = delete the session record, effective immediately | Revocation is hard (see below), suited to short-lived access |

**Default answer: when unsure, use session (server-side session + httpOnly cookie).** Most applications don't need JWT's statelessness yet have to bear its revocation problem.

**The JWT revocation problem**: once a JWT is issued, it is **inherently unrevocable before expiry** (the server keeps no state). After a user logs out, is blocked, or changes their password, the old token is still valid. Pragmatic solutions:
- Set the access token **short-lived** (5–15 minutes) + a long-lived refresh token; revoke by invalidating the refresh token (the refresh token lives on the server and can be deleted).
- Need to revoke access immediately → maintain a blocklist (but that introduces server state, i.e. half a session — think carefully about why you're still using JWT).
- ❌ Use a long-lived (7-day) JWT as the access token with no blocklist — the old token still works for 7 days after the user changes their password.
- ✅ Short-lived access + revocable refresh, or just use session.

## 2. Password Hashing Red Lines

- **Use only bcrypt or argon2id.** MD5, SHA-1, SHA-256 (even salted) are forbidden — they are designed to be fast, which is exactly what helps an attacker brute-force at high speed.
- bcrypt cost: default **≥12** (raise it yearly with hardware; target ~200–300ms per hash); bcrypt has a 72-byte limit, watch for overly long passwords.
- argon2id: start from the library's default parameters (memory ≥19MiB, iterations ≥2); don't lower them yourself.
- ❌ Store `sha256(password + salt)` in the DB — after a leak, a GPU does billions per second and weak passwords fall in seconds.
- ✅ `argon2id.hash(password)` / `bcrypt.hash(password, 12)` — deliberately slow, brute force is not worth it.
- Verify with the library's `compare` (constant-time comparison); do not compare hashes with your own `===` (timing attack).

## 3. Where to Validate Input

**Validate once at the boundary (the HTTP handler entry point); once validated, trust the type, no re-validation in the interior.**

- The boundary = every point where untrusted input enters the system: HTTP body/query/params/header, external API responses, queue messages, uploaded files.
- Use a schema (zod / struct tag) at the boundary to parse into an internal type; parse failure returns 400/422. Interior functions receive an already-validated type and trust it directly.
- ❌ Every layer does `if (!email) throw`, `if (age < 0) throw` in repeated defense — logic scattered, one missed layer is a breach, and you can't tell which layer is authoritative.
- ✅ The boundary does `UserInput.parse(req.body)` once, the Service layer receives a `ValidatedUser` and uses it directly — single authority, clean interior.
- Exception: **re-validate whenever a trust boundary is crossed.** If an internal service-to-service call is not in the same trust domain, the receiver still validates (zero trust).

## 4. Secrets Management Red Lines

- **Forbidden in git** (including an accidentally committed `.env`) — git history keeps it forever, the history remains after `git rm`, and once pushed to a remote treat it as leaked and rotate it.
- Read from environment variables or a secrets manager (Vault, AWS Secrets Manager, cloud KMS); `.env` is local-only and listed in `.gitignore`.
- **Forbidden in logs**: mask token/password/credit-card/PII before logging; structured logs need a field allowlist or a masking middleware.
- Forbidden in error responses: stack traces, connection strings, internal paths must not be returned to the client.
- ❌ `logger.info("req", { headers })` — the `Authorization` header and its token all go into the log and may be indexed by APM.
- ✅ Mask before logging: `Authorization` → `Bearer ***`; replace PII fields with a hash or a mask.
- Detect that a secret once entered git/log → rotate that secret immediately, not just delete the file.

## 5. Which Layer for Rate Limit

- **The further out, the better**: the API gateway / reverse proxy (nginx, cloud WAF) blocks the bulk of malicious traffic before it reaches your app.
- The app layer then does a finer-grained limit (per user, per endpoint, login attempts) — the gateway doesn't know the business semantics.
- Endpoints like login/OTP/password-reset must have strict rate limits + account-lockout backoff, or they are the door for brute force and credential stuffing.
- ❌ Rely only on the app layer counting in Redis per request — under DDoS the requests still hit the app, and the counting itself becomes load.
- ✅ Edge layer blocks volume + app layer manages business rules, the two divide the work.

## 6. The OWASP Big Three

**Injection (SQL/command/NoSQL)**:
- Always use parameterized queries / prepared statements; **never string-concatenate user input into SQL.** The ORM's raw query must also use bound parameters.
- ❌ `db.query("SELECT * FROM users WHERE name='" + name + "'")` — `name` carrying `' OR 1=1--` leaks the whole table.
- ✅ `db.query("SELECT * FROM users WHERE name=$1", [name])` — input is always data, never code.

**Broken Access Control / IDOR (the most common and most severe)**:
- Criterion: **every request that accesses an object must verify "does the current user have the right to access this specific id", not just "are they logged in".**
- ❌ `GET /orders/{id}` only checks logged-in status then returns the order — change the id and you see someone else's order (IDOR).
- ✅ `WHERE id=:id AND owner_id=:currentUser` — push authorization down into the query; unauthorized access naturally returns nothing.
- Put the authorization check on the **server**; never trust a hidden frontend button/field as access control.

**SSRF (Server-Side Request Forgery)**:
- Scenario: any feature that "makes the server fetch a user-supplied URL" (webhook, image import, link preview).
- Risk: the user supplies an internal address (`169.254.169.254` cloud metadata, `localhost`, internal service) to trick the server into fetching on their behalf and steal cloud credentials.
- ❌ `fetch(userProvidedUrl)` with no restriction — the attacker supplies the metadata endpoint and gets the cloud IAM credentials.
- ✅ URL allowlist + check after resolving that the IP is not in a private range + forbid following a redirect into the internal network + egress through a restricted egress proxy.
