> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/rag/references/architecture-design.md) · 繁體中文（正本 / canonical）

# RAG 架構設計判準（architecture-design.md）

適用：決定要不要用 RAG、設計整條管線、規劃 index 更新與多租戶隔離。

## 1. 需不需要 RAG（先過這關，別急著建管線）

| 你的情況 | 該用 | 為什麼 |
|----------|------|--------|
| 全部知識塞得進 context window（單/少數文件、總量 < 模型上限的一半） | 直接把全文放進 prompt | RAG 是為「撈不完的知識」存在的；能全給就全給，省掉檢索誤差這整層 |
| 要改的是**行為/語氣/格式**，不是事實 | fine-tune | RAG 給的是「知道什麼」，fine-tune 改的是「怎麼做」——用 RAG 教語氣是緣木求魚 |
| 大量事實、需引用來源、會持續更新 | RAG | 這才是 RAG 的地盤：知識量大、要溯源、要能改而不重訓 |
| 需要即時/私有資料 + 要引用 + 偶爾更新 | RAG（可疊 long context） | 兩者不互斥：先 RAG 撈候選，再把候選全文塞 long context 讓模型細讀 |

- ❌ 20 頁的公司手冊硬套 RAG，切 chunk、建向量庫、調 recall——20 頁直接進 context 就好，chunk 邊界反而製造新的檢索失誤。
- ✅ 十萬份工單、要按語意找相似案例並標出處 → RAG；這是 context 塞不下、又需溯源的典型。

**判別口訣**：知識塞得進 context → 別 RAG；要改行為 → fine-tune；「大量事實 + 溯源 + 會更新」三者齊 → RAG。

## 2. 管線各階段責任

```
ingest → chunk → embed → index → retrieve → rerank → generate
```

| 階段 | 唯一責任 | 做壞的典型 |
|------|----------|-----------|
| ingest | 把原始檔（PDF/HTML/表格）解析成乾淨文字 + metadata | PDF 解析亂序、表格被拉平成一行、頁首頁尾雜訊沒清 |
| chunk | 切成「語意完整、大小適中」的片段 | 固定長度硬切，把一句話/一個表格切兩半 |
| embed | 把 chunk 轉成向量（查詢端用同一模型） | 查詢端與索引端模型不一致；長 chunk 被截斷 |
| index | 建 ANN 結構供快速近似搜尋 | 參數亂設導致召回低；沒設 metadata 欄位無法 pre-filter |
| retrieve | 依相似度 + filter 取 top-k | post-filter 掏空 top-k；k 設太小漏掉答案 |
| rerank | 用 cross-encoder 對 top-k 重新精排 | 對召回差的結果排序（垃圾進垃圾出）；延遲爆 |
| generate | 用 context 生成，並約束引用 | prompt 沒要求「只依 context 作答」，模型自由發揮幻覺 |

## 3. 哪一階段的錯會偽裝成哪一階段的症狀（最省時的排查表）

| 你看到的症狀 | 直覺會怪 | 真正的根因常在 |
|--------------|----------|----------------|
| LLM 答錯 / 幻覺 | generate（prompt、模型） | **retrieve**：正確文件根本沒被撈進 context。先量 recall |
| 「查不到相關內容」 | retrieve（k 太小） | **chunk**：答案被切在兩個 chunk 交界，任一都不完整；或 ingest 根本沒收進這份文件 |
| 專有名詞/型號查不到 | embed 模型不夠好 | **檢索策略**：純向量缺關鍵字比對，該上 hybrid |
| 答案是舊的 | generate | **index freshness**：來源更新了但沒 re-embed/upsert |
| 換模型後整體變差 | 新模型爛 | **一致性**：舊資料沒重嵌，新舊向量混用 |
| top-k 有正確文件但 LLM 沒用 | 檢索 | **rerank/排序**：正確文件排第 40，被 context 截斷或淹沒在噪音 |

- ❌ 看到幻覺就換更大的 LLM、加「請勿捏造」到 prompt——若正確文件沒進 context，換 GPT-5 也編。
- ✅ 先把 retrieved docs 印出來人工看：正確答案在不在裡面？在 → 修 generate/rerank；不在 → 修 retrieve/chunk/ingest。

## 4. Index freshness（資料會變，設計更新策略）

| 策略 | 用在 | 判準 |
|------|------|------|
| 增量 upsert | 常態（文件零星新增/修改） | 每份文件有穩定 ID，更新時 re-embed 該文件的 chunk 並 upsert（同 ID 覆蓋） |
| 全量重建 | chunk 策略變了、換 embedding 模型、schema 大改 | 影響「所有」向量的改動——增量補不齊，必須整包重來（見 §7 零停機） |

- **刪除傳播**：來源刪一份文件，向量庫對應 chunk 必須一起刪，否則檢索到「已不存在的內容」——這是最常漏的一步。設計時就要有 tombstone 或 source→chunk 的反查表。
- ❌ 只做 upsert 不做 delete：舊文件下架半年了還被檢索出來當答案。
- ✅ ingest 記錄 source_id → chunk_ids 映射；source 刪除時連帶刪 chunk，並在 eval 集加一條「已刪內容不該出現」的檢查。
- **updated_at 進 metadata**：讓「只查最近 N 天」成為 pre-filter 可用的欄位，也方便排查「答案過時」。

## 5. Metadata filtering 必須 pre-filter（不是 post-filter）

**鐵則：filter 條件（租戶、日期、分類、權限）要在 ANN 檢索時就套用，而不是取回 top-k 後再濾。**

- ❌ post-filter：先向量取 top-10，再用 `tenant_id == X` 過濾 → 若這 10 筆多屬別的租戶，濾完剩 1~2 筆，top-k 被掏空，該租戶明明有相關文件卻撈不到。
- ✅ pre-filter：檢索時就把 `tenant_id == X` 作為約束交給 vector store（pgvector 的 WHERE、Qdrant 的 filter），ANN 只在符合條件的子集裡找 top-k。
- 選 vector store 時，「filter 能不能高效地與 ANN 結合」是硬指標——不能的話你被迫 post-filter，或要把 k 放大到很浪費。

## 6. 多租戶隔離判準

| 方案 | 用在 | 判準 |
|------|------|------|
| 單 index + metadata partition（`tenant_id` 欄位 + pre-filter） | 租戶多、每租戶資料量中小、租戶動態增減 | 省資源、易維運；**前提是 filter 絕不能漏**（漏 = 跨租戶外洩） |
| namespace / collection 分區 | 中量租戶、要邏輯隔離又想共用叢集 | 比欄位過濾更硬的邊界，誤配風險低於忘記加 filter |
| 各自獨立 index | 大客戶、合規要求物理隔離、資料量大到會互相干擾 | 成本最高，只給「隔離是合約條款」的租戶 |

- ❌ 幾千個小租戶各開一個 index → 資源爆炸、維運災難。
- ✅ 單 index + `tenant_id` pre-filter，把「filter 必帶 tenant」寫成檢索層的強制封裝（不是靠每個呼叫端自律），大客戶才升級獨立 index。
- **安全紅線**：租戶 filter 的正確性要進 eval 集——加一條「A 租戶的 query 不得檢索到 B 租戶文件」的斷言，當回歸測試跑。

## 7. Embedding 模型版本一致性（升級 = 全量重嵌）

**查詢端與索引端永遠用同一個 embedding 模型與版本。** 向量是模型專屬的座標，跨模型比相似度是無意義的數字，而且不會拋錯——靜默失效。

- 升級 embedding（換模型、換維度、供應商調了版本）→ 必須把**所有**既有 chunk 用新模型重嵌，不能只嵌新資料。
- 升級要有計畫：估重嵌成本與時間、走 §7 零停機（藍綠 index）、切換後查詢端同步換模型，三者同一次上。
- ❌ 「新資料用新模型嵌就好，舊的先放著」→ 新舊向量同庫，檢索結果隨機劣化，且查不出原因。
- ✅ 建新 index 全量重嵌 → eval 對照舊 index 確認沒退步 → alias 切換 → 查詢端換模型，一次到位。
- 把 embedding 模型名與版本寫進 index 的 metadata，升級時能一眼看出哪些 chunk 還是舊版。
