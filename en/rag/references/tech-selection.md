> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/rag/references/tech-selection.md) · English mirror

# RAG Technology Selection Criteria (tech-selection.md)

Applies to: choosing a vector store, embedding model, similarity metric, ANN index, reranker.
Currency: specific product/model names are per "verified 2026-07," re-verify before selecting — leaderboards, pricing, and features shift every quarter.

Core red line: **never introduce new infrastructure just because it "sounds professional / a big company uses it."** Every independent system introduced is a liability to operate, monitor, back up, and upgrade. Default to growing out of the stack you already have.

## 1. Vector Store Selection Decision Table

| Your situation | Choose | Why |
|----------------|--------|-----|
| Already on Postgres, vectors < a few million, need transactional consistency with business data | **pgvector (default)** | No new infrastructure; vectors and your rows in the same transaction, the filter is a SQL WHERE (natural pre-filter); backups/permissions inherited from what exists |
| Tens of millions of vectors or more, high QPS, need advanced quantization/sharding | Dedicated store (Qdrant / Milvus / Weaviate etc., verified 2026-07) | At tens of millions + high concurrency, pgvector's ANN performance and memory get tight; dedicated stores are more mature at quantization, horizontal scaling, filter+ANN fusion |
| Already have an Elasticsearch/OpenSearch full-text stack, want to add semantics | Use its vector capability for hybrid | The existing infrastructure can do BM25 + vector at once, one system for hybrid, no need to pull in another vector store |
| Pure local/prototype, tens of thousands of vectors | In-memory brute-force search (even numpy) or a SQLite extension | See §4: under 100k vectors you don't need ANN at all, exact search is enough with zero error |

- ❌ A project just starting, 100k vectors, already has Postgres, yet stands up a Milvus cluster first "to scale later" — you pay the operational cost immediately, the scaling need may never come.
- ✅ Start with pgvector, monitor p99 and recall; only when you genuinely hit tens of millions + QPS it can't hold, migrate to a dedicated store with real measured data in hand.
- **Discriminator**: first ask "what stack do I have now," then ask "can pgvector hold this volume." If you can't state a concrete volume/QPS pain point, don't introduce a dedicated store.

## 2. Embedding Model Selection Criteria

**Leaderboards like MTEB are only a first screen, not the conclusion.** A leaderboard is an average score on general English corpora, not necessarily relevant to your domain/language distribution. **You must build a small eval set from your own data and measure** (see retrieval-quality.md §Evaluation).

| Dimension | Criterion |
|-----------|-----------|
| Language coverage | **Japanese/Chinese/multilingual scenarios must use a multilingual model**, and verify with a self-built small eval — many high-scoring models are English-specialized and collapse outright on Japanese/Chinese. Verified 2026-07, run your own queries before selecting |
| Dimensions vs cost | Higher dimensions cost more in storage and retrieval latency (1536-dim vs 384-dim, 4x difference in vector-store size). Verify whether a small dimension is enough first, go higher only if not; don't default to "higher dimension = better" |
| Open-source self-hosted vs API | See the three questions below |
| Domain fit | For specialized corpora like legal/medical/code, a general model may underperform a domain model; decide by your own eval, not leaderboard rank |

**The three questions for open-source self-hosted vs API**:
1. Can the data leave the premises / go to a third party? (compliance/privacy limits → self-host)
2. How high is the QPS peak? An API has rate limits and per-call latency; self-hosting is controllable but needs GPUs.
3. Total cost: APIs bill by usage, self-hosting amortizes cheaper at high volume; at low volume the API's zero-ops wins.

- ❌ Taking the MTEB top model straight into Chinese support without running your own data → discover terrible Chinese recall only in production.
- ✅ Pick 3 candidates off the leaderboard → run recall@10 on 100 real queries each → choose the highest on your own data, not the highest on the leaderboard.

## 3. Similarity Metric (Follow the Model Docs, Don't Mix)

- Most modern embedding models output **already-normalized** vectors, in which case cosine and dot product are equivalent, pick either — but **unify one across the whole system**, index side and query side can't be one cosine and one dot.
- Use whichever the model docs say to use (some models are un-normalized, where dot and cosine give different orderings).
- Euclidean (L2) is monotonically equivalent to cosine for normalized vectors, generally no reason to pick it specifically.
- ❌ Index built with L2, cosine computed at query time, or cosine on un-normalized vectors — ordering scrambles and raises no error.
- ✅ Read the metric the model card specifies, set the same one for both index and query, and write it in a config comment so a later hand doesn't change it wrongly.

## 4. ANN Index Criteria (HNSW as Default)

**< 100k vectors: don't build an ANN, just brute-force exact search.** Exact search has zero recall loss and no params to tune; a brute-force dot product over tens of thousands of vectors is milliseconds on modern hardware. ANN trades "a bit of recall error" for "speed at large scale"; at small scale that trade isn't worth it.

**HNSW as the default ANN** (best recall/latency balance, most general). What each of the three params controls:

| Param | Affects | Direction to tune |
|-------|---------|-------------------|
| `m` (edges per node) | Graph connectivity, memory, recall ceiling | Recall too low → raise it (12~48 common); memory tight → lower it. Fixed once built, changing it means a rebuild |
| `efConstruction` (search width at build) | Index quality, build time | Larger → better index but slower build; a one-off cost, can set somewhat large |
| `efSearch` (search width at query) | A single query's recall vs latency | **Tunable online**: recall too low, raise this first (trading latency), no rebuild needed |

- **Recall vs latency tuning order**: tune `efSearch` first (no rebuild) to see whether recall is enough → still not enough, then consider raising `m` (requires a rebuild).
- ❌ 50k vectors and still wrestling with HNSW params over bad recall → at this volume just do exact search, there's no recall problem at all.
- ✅ Ten million vectors, want to pull recall from 0.85 to 0.92 → first raise efSearch from 64 to 128, measure whether p99 latency is acceptable, then talk about m.
- Quantized indexes like IVF/PQ: save memory but sacrifice recall, reserve for "ultra-large scale where memory is a hard constraint" — not the default, don't go quantized to be trendy.

## 5. Reranker (Cross-Encoder) When to Add

**Criterion: top-k recall is sufficient (the correct doc is in the top 50~100) but ranking is bad (the correct doc ranks beyond 30th, truncated out of context or drowned) → add a reranker.**

- A reranker is a cross-encoder: it sends the query and each candidate doc into the model together to compute a fine-grained relevance score, more accurate than the vector's two-tower similarity, but **slow and expensive** (one forward pass per candidate).
- **Acts only on the top 50~100**: re-rank the small set of recalled candidates, not the whole store. Reranking the whole store is a disaster.
- **The latency budget must count it in**: reranking 100 candidates adds tens to over a hundred ms, goes into the p99 budget (see release-checklist.md). If the budget can't afford it, reduce candidate count or don't use it.
- ❌ Recall was bad to begin with (the correct doc isn't even in the top-100) and you still add rerank → it ranks a pile of wrong ones, garbage in garbage out, latency spent for nothing.
- ✅ Vector recall@100 = 0.95 but recall@5 only 0.6 (present but ranked too far back) → rerank pushes the correct ones up, pulling recall@5 to 0.9.
- **Fix recall before talking rerank**: rerank cures "ordering," not "never fetched." Wrong order of operations is just waste.
