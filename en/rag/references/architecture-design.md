> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/rag/references/architecture-design.md) · English mirror

# RAG Architecture Design Criteria (architecture-design.md)

Applies to: deciding whether to use RAG, designing the whole pipeline, planning index updates and multi-tenant isolation.

## 1. Do You Need RAG (Clear This Gate First, Don't Rush to Build a Pipeline)

| Your situation | Use | Why |
|----------------|-----|-----|
| All knowledge fits in the context window (single/few docs, total < half the model's limit) | Put the full text straight into the prompt | RAG exists for "knowledge too large to fit"; if you can hand it all over, do so, and skip this entire retrieval-error layer |
| What you need to change is **behavior/tone/format**, not facts | fine-tune | RAG gives "what it knows," fine-tune changes "how it does it" — teaching tone via RAG is barking up the wrong tree |
| Large body of facts, needs source citation, continuously updated | RAG | This is RAG's turf: large knowledge volume, needs traceability, must be updatable without retraining |
| Needs real-time/private data + citation + occasional updates | RAG (can layer long context on top) | The two aren't mutually exclusive: RAG fetches candidates first, then stuff the candidates' full text into long context for the model to read closely |

- ❌ Forcing RAG onto a 20-page company handbook — chunking, building a vector store, tuning recall — just put the 20 pages straight into context; chunk boundaries only manufacture new retrieval errors.
- ✅ 100,000 support tickets, need to find similar cases by semantics and cite sources → RAG; the textbook case of context that won't fit and that needs traceability.

**Triage mnemonic**: knowledge fits in context → no RAG; need to change behavior → fine-tune; "large body of facts + traceability + gets updated," all three present → RAG.

## 2. Each Pipeline Stage's Responsibility

```
ingest → chunk → embed → index → retrieve → rerank → generate
```

| Stage | Sole responsibility | Typical way it's done badly |
|-------|---------------------|-----------------------------|
| ingest | Parse raw files (PDF/HTML/tables) into clean text + metadata | PDF parsed out of order, tables flattened into one line, header/footer noise not cleaned |
| chunk | Split into "semantically complete, moderately sized" fragments | Fixed-length hard cuts, splitting a sentence/a table in half |
| embed | Turn chunks into vectors (query side uses the same model) | Query side and index side models mismatched; long chunks truncated |
| index | Build an ANN structure for fast approximate search | Params set carelessly → low recall; no metadata field set → can't pre-filter |
| retrieve | Fetch top-k by similarity + filter | post-filter empties the top-k; k set too small misses the answer |
| rerank | Re-order the top-k precisely with a cross-encoder | Ranking already-bad recall (garbage in, garbage out); latency blows up |
| generate | Generate from context, constrained to cite | prompt doesn't require "answer only from context"; model free-runs into hallucination |

## 3. Which Stage's Error Disguises Itself as Which Stage's Symptom (the Most Time-Saving Troubleshooting Table)

| The symptom you see | Instinct blames | The true root cause is often in |
|---------------------|-----------------|--------------------------------|
| LLM answers wrong / hallucinates | generate (prompt, model) | **retrieve**: the correct doc was never fetched into context. Measure recall first |
| "Can't find relevant content" | retrieve (k too small) | **chunk**: the answer is split across two chunks, neither complete; or ingest never took this doc in at all |
| Proper nouns/model numbers not found | embed model not good enough | **retrieval strategy**: pure vector lacks keyword matching, go hybrid |
| Answer is stale | generate | **index freshness**: the source updated but wasn't re-embedded/upserted |
| Everything got worse after swapping models | new model is bad | **consistency**: old data not re-embedded, new and old vectors mixed |
| Correct doc is in top-k but the LLM didn't use it | retrieval | **rerank/ordering**: the correct doc ranked 40th, truncated out of context or drowned in noise |

- ❌ Seeing a hallucination and swapping in a bigger LLM, adding "do not fabricate" to the prompt — if the correct doc isn't in context, GPT-5 will make it up too.
- ✅ First print the retrieved docs and read them by hand: is the correct answer in there? Yes → fix generate/rerank; No → fix retrieve/chunk/ingest.

## 4. Index Freshness (Data Changes; Design an Update Strategy)

| Strategy | Used for | Criterion |
|----------|----------|-----------|
| Incremental upsert | Steady state (sporadic doc adds/edits) | Each doc has a stable ID; on update, re-embed that doc's chunks and upsert (same ID overwrites) |
| Full rebuild | Chunk strategy changed, embedding model swapped, major schema change | Changes affecting "all" vectors — incremental can't patch them, must redo the whole batch (see §7 zero-downtime) |

- **Deletion propagation**: when the source deletes a doc, the corresponding chunks in the vector store must be deleted too, otherwise you retrieve "content that no longer exists" — the most commonly missed step. Design in a tombstone or a source→chunk reverse lookup from the start.
- ❌ Only upsert, never delete: a doc taken down half a year ago still gets retrieved and served as an answer.
- ✅ ingest records a source_id → chunk_ids mapping; deleting a source cascades to delete its chunks, and add a "deleted content must not appear" check to the eval set.
- **updated_at into metadata**: makes "only query the last N days" a field usable in a pre-filter, and eases troubleshooting "stale answer."

## 5. Metadata Filtering Must Be Pre-Filter (Not Post-Filter)

**Iron rule: filter conditions (tenant, date, category, permission) must be applied during ANN retrieval, not after fetching top-k.**

- ❌ post-filter: vector-fetch top-10 first, then filter by `tenant_id == X` → if most of those 10 belong to other tenants, you're left with 1~2 after filtering, the top-k is emptied, and the tenant that clearly has relevant docs comes up empty.
- ✅ pre-filter: hand `tenant_id == X` to the vector store as a constraint at retrieval time (pgvector's WHERE, Qdrant's filter); ANN only looks for top-k within the matching subset.
- When choosing a vector store, "can the filter combine efficiently with ANN" is a hard requirement — if it can't, you're forced into post-filter, or you have to blow k up wastefully.

## 6. Multi-Tenant Isolation Criteria

| Approach | Used for | Criterion |
|----------|----------|-----------|
| Single index + metadata partition (`tenant_id` field + pre-filter) | Many tenants, small-to-medium data per tenant, tenants added/removed dynamically | Resource-efficient, easy to operate; **premise is the filter must never be dropped** (dropped = cross-tenant leak) |
| namespace / collection partition | Medium tenant count, want logical isolation while sharing a cluster | A harder boundary than field filtering, lower misconfiguration risk than forgetting to add a filter |
| Separate index each | Large customers, compliance-mandated physical isolation, data volume large enough to interfere with each other | Highest cost, reserve for tenants where "isolation is a contract clause" |

- ❌ Thousands of small tenants each opening their own index → resource explosion, operational disaster.
- ✅ Single index + `tenant_id` pre-filter, with "filter must carry tenant" written as an enforced wrapper in the retrieval layer (not relying on each caller's self-discipline); upgrade large customers to a dedicated index.
- **Security red line**: the correctness of the tenant filter must go into the eval set — add an assertion "tenant A's query must not retrieve tenant B's docs" and run it as a regression test.

## 7. Embedding Model Version Consistency (Upgrade = Full Re-Embed)

**Query side and index side always use the same embedding model and version.** A vector is a model-specific coordinate; comparing similarity across models produces meaningless numbers, and it won't throw — a silent failure.

- Upgrading the embedding (swapping models, changing dimensions, the vendor bumped a version) → you must re-embed **all** existing chunks with the new model, not just new data.
- The upgrade needs a plan: estimate re-embed cost and time, do §7 zero-downtime (blue-green index), and swap the query-side model in sync after cutover — all three in one ship.
- ❌ "Just embed new data with the new model, leave the old alone" → new and old vectors in the same store, retrieval degrades randomly with no traceable cause.
- ✅ Build a new index, re-embed everything → eval against the old index to confirm no regression → switch the alias → swap the query-side model, all in one go.
- Write the embedding model name and version into the index metadata, so at upgrade time you can see at a glance which chunks are still the old version.
