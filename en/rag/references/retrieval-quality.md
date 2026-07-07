> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/rag/references/retrieval-quality.md) · English mirror

# Retrieval Quality Criteria (retrieval-quality.md)

Applies to: chunking, going hybrid, using query-side techniques, building an eval set, troubleshooting "can't find / finds wrong / answers wrong."

## 1. Chunking (Chop It Badly and Everything Downstream Is Wasted Tuning)

**Default to starting at 400~800 tokens + 10~20% overlap, and structure-aware beats fixed length.**

- **Structure-aware splitting**: cut along heading, paragraph, list, and table boundaries so each chunk is a semantically complete unit. Fixed-length hard cuts split a sentence, a definition, or a table in half, and both sides' vectors express that fragment's meaning poorly.
- **Chunk too small** (<200 tokens) → context fractured: a chunk like "its limit is 5000," cut off from what came before, doesn't know who "it" is; the vector has no retrievable semantics.
- **Chunk too large** (>1000 tokens) → semantics diluted + context blown out: one chunk mixes five topics, the vector is the average of the five, not similar enough to any query; and once fetched it fills up context, crowding out others.
- **overlap's role**: makes a sentence cut at the boundary appear once in each adjacent chunk, avoiding an answer landing exactly in the crack. 10~20% is enough; more wastes storage and causes duplicate hits.
- **Tables and code need special handling**: don't flatten a table into a line of text (row-column relationships lost) — keep the structure or convert to a "one sentence per row" narrative; split code by function/class, not by line count.
- ❌ Whole store hard-cut uniformly at 512 tokens, no overlap, tables as plain text → definitions split in half, tables turned to gibberish, boundary answers missed.
- ✅ Segment by Markdown headings, split further only when a section is overlong and carry 15% overlap, keep tables whole and add a one-sentence summary → chunks are semantically complete.
- **Chunk size must go into eval**: the effect of different sizes on recall can only be measured, not guessed — run the golden set once before and once after changing chunk strategy (see §4).

## 2. Hybrid Search (BM25 + Vector) and RRF Fusion

**Where pure vector loses**: proper nouns, model numbers, SKUs, error codes, personal names, rare abbreviations — these want **exact literal matching**, while a vector treats "ERR-4021" and "ERR-4012" as near-synonyms. BM25 (keyword) wins outright on this class of query.

**So hybrid is the default**: vector catches semantic proximity, BM25 catches literal precision, take the union of their recalls then fuse.

**RRF (Reciprocal Rank Fusion)**: no need to tune a weight ratio between the two score scales (vector scores and BM25 scores have different units, hard to add directly). RRF only looks at each rank: a doc ranked 2nd by vector and 5th by BM25 is summed on both sides by `1/(k+rank)`. Simple, stable, no weight tuning — the default fusion method.

- ❌ A support system using pure vector only; a user searching product model "X-200" gets back a pile of semantically similar docs with the wrong model number.
- ✅ hybrid: BM25 exactly hits the "X-200" doc, vector adds the semantically related troubleshooting guide, RRF fuses → both classes in the top-k.
- **Exception**: if you've already used a golden set to verify pure vector has sufficient recall in your scenario (e.g. all natural-language Q&A, no model IDs), you may drop BM25 — but this is a post-verification decision, not the default.

## 3. Query-Side Techniques (Useful Only for the Right Scenario, Not All-On)

| Technique | Used for | Criterion / cost |
|-----------|----------|------------------|
| Query rewriting | Colloquial, referential, multi-turn queries ("so how much is it") | Use an LLM to rewrite the query into a complete, de-referenced retrieval sentence; cost = one LLM call + latency |
| HyDE (hypothetical document) | The query and the doc **differ greatly in register** (user asks a short colloquial question, doc is long and formal) | First have the LLM generate a "hypothetical answer" then use it to retrieve, pulling the query's and doc's vector distributions closer; if the query already resembles the doc, don't use it (pure added latency) |
| Multi-query expansion | One query has multiple phrasings/sub-questions | Generate 3~5 variants, retrieve each, then merge, boosting recall; cost is several-fold LLM calls + retrieval, latency and expense must be counted |

- ❌ Forcing HyDE and multi-query expansion onto an already-complete retrieval query → latency and cost double, recall doesn't move.
- ✅ In a multi-turn support chat, rewrite to de-reference first ("that one" → "the X-200's warranty") then retrieve → directly solves the referential lookup failure.
- **Order**: these are reinforcements for when recall is insufficient, not the opening move. Get chunk + hybrid right first, then look at what's still missing before picking the matching technique.

## 4. Evaluation Methods (Golden Set Before All Optimization)

**Without an eval set, every "optimization" you make trades one batch of queries' improvement for another batch's regression, and you can't see the regression.**

**How to build a golden set**:
1. Collect **50~200 real queries** (pull from live logs; don't make them up out of thin air — invented queries have a different distribution from real users).
2. For each query, **manually annotate** which docs/chunks are relevant (the answer is among them). This step is labor-intensive but irreplaceable.
3. Cover the long tail: include proper-noun queries, colloquial queries, multi-intent queries — don't only put in the easy ones.

**What each metric measures, at which layer**:

| Metric | Measures | Diagnose with it |
|--------|----------|------------------|
| recall@k | Whether the top-k caught the relevant doc | **Retrieval layer**: low → a chunk/embedding/hybrid problem, the correct doc never even came in |
| MRR / nDCG | Whether relevant docs rank high enough | **Ranking layer**: recall high but these two low → add rerank |
| faithfulness / groundedness | Whether the generated answer is faithful to context (no hallucination) | **Generation layer**: retrieval was right but the answer strayed from context → fix prompt constraints |

- **Process iron rule**: **for every change (chunk, embedding, hybrid weight, rerank) run eval on the golden set first, compare against baseline, then decide whether to ship.** If recall regresses, roll back, regardless of it "theoretically should be better."
- ❌ "I made the chunks smaller, feels more precise now" — no numbers, feel is untrustworthy, and you didn't see the long-tail queries collapse.
- ✅ Before the change recall@10 = 0.82, after = 0.79 → regression, roll back; = 0.88 → ship. Decide by the numbers.

## 5. Failure-Mode Troubleshooting Table

| Symptom | Check first (in order) |
|---------|------------------------|
| **Can't find** (relevant doc not in top-k) | ① did a chunk boundary cut the answer → ② query and doc language/register mismatch (multilingual model? HyDE?) → ③ should it be hybrid (proper nouns/IDs) → ④ did ingest even take this doc in |
| **Found but LLM answers wrong** | ① is context stuffed with too much noise (k too large, chunks too large) → ② bad ranking, correct doc at the tail gets truncated → ③ prompt doesn't constrain "answer only from context and cite" |
| **Stale answer** | index freshness: source updated but not re-embedded/upserted; source deleted but chunk not deleted (see architecture-design.md §4) |
| **Occasionally no results** | metadata post-filter empties the top-k → switch to pre-filter (see architecture-design.md §5) |
| **After swapping models, worse across the board** | old data not re-embedded, new and old vectors mixed (see architecture-design.md §7) |

- Troubleshooting iron rule: **print the retrieved docs and read them by hand first**. Whether the correct answer is among the candidates decides at a glance whether to fix the retrieval layer or the generation layer — this one step saves 90% of the blind tuning.
