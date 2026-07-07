> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/backend-server/references/data-layer.md) · English mirror

# Data Layer Criteria (data-layer.md)

Applies to: writing a query, adding an index, drawing transaction boundaries, writing a migration, diagnosing N+1 and races.

## 1. How to Draw Transaction Boundaries

**One transaction = one consistency unit, and it must fall within a single request / single call chain, committed or rolled back by the time it leaves the boundary.**

- How to tell: this set of writes "all succeed or all fail" → same transaction; independent of each other, partial success acceptable → separate transactions.
- Keep transactions **short**: wrap only DB reads/writes; do not call an external API, send email, or wait for user input inside a transaction — these stretch the lock and connection hold time to something uncontrollable.
- ❌ Open transaction → call the payment API (wait 3s) → commit. When payment is slow the connection is locked for 3s; at peak the pool exhausts and the whole service hangs.
- ✅ The transaction only writes and commits the local order state; the payment call is outside the transaction, driven by an outbox/state machine.
- **A cross-request transaction is a red line**: do not "request A opens the transaction, request B commits". For cross-step consistency use a saga / a state field / an outbox, not a perpetually open transaction.

## 2. Detecting and Fixing N+1

**Detection**: one list request fires "1 query for the list + N queries for each row's relation". During development turn on the ORM's SQL log; seeing the same query fired N times with different ids is it. In production use an APM span-count spike as the signal.

**Fix decision (not always JOIN)**:

| Situation | Fix | Criterion |
|------|------|------|
| The relation is one-to-one or one-to-few | eager load / JOIN (the ORM's `include`/`Preload`/`JOIN FETCH`) | Fetched in one go, the related data is small |
| One-to-many with a large "many" side | Two queries + in-memory map join (batch, `WHERE parent_id IN (...)`) | JOIN explodes into a Cartesian blow-up and re-transmits duplicate parent columns |
| The relation is rarely used | Tolerate it, keep it lazy | If the list doesn't display the relation at all, don't preload |

- ❌ `for (o of orders) o.user = await getUser(o.userId)` in a loop — 100 orders fire 100 DB queries.
- ✅ `getUsers(orders.map(o=>o.userId))` fetched in one `IN` query, joined in memory — 1 DB query.
- ❌ Blindly JOIN five tables to fix N+1 — a single result gets duplicated into dozens of rows, and the transfer and dedup cost is higher than the N+1.
- ✅ Use batch (DataLoader / two-stage query) for one-to-many, JOIN only for one-to-one — choose by cardinality, not always JOIN.

## 3. Migration Safety (can't be proven locally, only blows up in production)

**Core fact: during the deploy the old code and the new schema coexist for a while** (rolling update / old instances not yet drained). The migration must ensure "old code with new schema" also doesn't crash.

- **Add-then-drop, two steps**:
  - Add a column: first add the new column **nullable or with a default** (old code doesn't write it, no problem) → deploy the new code that writes it → backfill → only later add the NOT NULL constraint.
  - Drop a column: first deploy code that "no longer reads/writes the column" → confirm it's stable in production → only the next migration does `DROP COLUMN`.
- **rename prohibition**: `RENAME COLUMN` makes old code fail to find the column on the spot. To rename = add new column + dual write + backfill + switch reads + drop old, five steps, not one rename.
- ❌ One migration does `DROP COLUMN old` while deploying code that reads `new` — within the deploy window old instances fail to read `old`, a 500 storm.
- ✅ First ship code that "writes both old and new", finish backfilling, confirm the new code is fully rolled out, and only drop old in the next release.

**Lock risk of adding an index on a large table**:

- Postgres: always `CREATE INDEX CONCURRENTLY` (doesn't lock writes), and it **cannot run inside a transaction block** — many migration tools wrap in a transaction by default, turn that off.
- MySQL/InnoDB: modern versions are mostly online DDL, but still confirm the operation is in-place and doesn't lock the table; measure the time on a replica first for large tables.
- ❌ Run `CREATE INDEX` (non-concurrently) directly on a large production table — the whole table's writes are locked for minutes, effectively a service outage.
- ✅ `CREATE INDEX CONCURRENTLY`, the migration tool's transaction wrapping disabled, run during off-peak.

## 4. When to Add an Index (how to tell, not "add it because it's queried often")

**Criterion: does this column appear in the `WHERE` / `JOIN` / `ORDER BY` of a high-frequency query, and is its selectivity high (many distinct values)?** Add it only when all three hold.

- A low-selectivity column (e.g. `is_deleted` with only two values) is almost useless indexed alone — the optimizer still full-scans.
- A composite index has an order: `(a, b)` serves `WHERE a` and `WHERE a AND b`, but cannot serve `WHERE b` alone. Design it by the query's actual condition order.
- An index is not free: each index slows writes and takes space. Be restrained about adding them on write-heavy, read-light tables.
- ❌ Add a pile of indexes because "this column seems like it'll be queried" — writes slow down and the optimizer may pick wrong.
- ✅ First use `EXPLAIN (ANALYZE)` to see the actual slow query's plan, and add an index for the high-selectivity condition on the seq scan — add it only with evidence.

## 5. Race-Condition Archetypes and Decisions

**check-then-act is the root of all evil**: first query "does it exist", then decide "create/change"; between the query and the write there's a time window, and two requests crossing it at once both write.

| Convergence means | When to use |
|----------|--------|
| DB unique constraint | "Must not duplicate" cases (same email registration) — let the DB block it, catch and return 409, most reliable |
| Optimistic lock (version field, `UPDATE ... WHERE version=:v`) | Rare conflicts, a read before the update (edit form) — 0 affected rows means conflict, return 409 |
| Pessimistic lock (`SELECT ... FOR UPDATE`) | Frequent conflicts, short critical section (decrement stock, transfer) — lock the row until the transaction ends |

- **Optimistic vs pessimistic decision**: low conflict probability → optimistic (don't pay the lock cost, retry on conflict); high conflict probability or must be serialized (balance debit) → pessimistic `FOR UPDATE`.
- ❌ Decrement stock: `if (stock > 0) stock--` (read then write) — two requests both read 1, both decrement, it goes to -1, oversold.
- ✅ `UPDATE items SET stock=stock-1 WHERE id=:id AND stock>0` (atomic conditional update), 0 affected rows means sold out — a single SQL statement with no time window.
- ✅ Or `SELECT stock FROM items WHERE id=:id FOR UPDATE` to lock then decide — serialized, suited to complex logic.
- Unique key to prevent duplicate registration: don't "query then insert" at the app layer, just insert and let the unique constraint block it, catch the violation and turn it into 409 — an app-layer check always has a race window.
