> 🌐 [English version](https://github.com/tienenwu/fables/blob/main/en/frontend-web/references/components-styling.md) · 繁體中文（正本 / canonical）

# Component 與 Styling 判準（components-styling.md）

適用：寫/改 component、決定要不要抽元件、設計 props、選 CSS 策略、a11y 檢查。

## 1. 何時抽 component（別太早，也別太晚）

**抽的判準（滿足任一）：**
- 同一段 JSX 結構第 3 次出現（2 次先忍住——過早抽象比重複更難改，因為你還不知道哪些會分歧）。
- 該區塊需要獨立測試或獨立 Storybook。
- 該區塊有自己的狀態（`useState`）——狀態邊界就是元件邊界。
- 父元件超過 ~150 行且此區塊語意獨立（取得出名字，如 `<PriceSummary>`）。

- ❌ 每個 `<div>` 都抽成元件，元件樹 8 層深，改一個間距要跳 4 個檔案找是哪層。
- ✅ 以「語意單位」抽（一張卡片、一列項目、一個表單區塊），純排版容器留在原地。

## 2. props 設計

**boolean props 爆炸 → 改 variant/union：**
- ❌ `<Button primary secondary danger large small disabled />`——可以組合出 `primary` 又 `secondary` 的非法狀態，樣式邏輯變成一堆 if 交叉。
- ✅ `<Button variant="primary" size="lg" />`，`variant: 'primary' | 'secondary' | 'danger'`——互斥狀態用 union 表達，非法組合打不出來。

**判準：兩個以上 boolean 若「不該同時為真」，就合併成一個 union prop。**

**不傳整包物件的判準：**
- ❌ `<UserCard user={hugeUserObject} />` 而元件只用到 `name` 和 `avatar`——元件耦合整個 model，`user` 任何欄位變都可能觸發重繪，也難寫 preview/測試（要造整包假物件）。
- ✅ `<UserCard name={user.name} avatar={user.avatar} />`——只依賴真正用到的，preview 造兩個字串即可。
- **例外**：欄位多（>4）且高度相關、元件本就代表這個實體（如 `<OrderRow order={order} />`）→ 傳整包反而清楚。判準是「用到的欄位比例」與「語意內聚」，不是死規則。

**其他 props 鐵則：**
- callback 命名 `onXxx`（`onSubmit`、`onSelect`），不是 `handleXxx`（那是實作端的名字）。
- 不接受同時控制同一件事的兩個 props（如 `value` 又 `defaultValue`）——見下節受控/非受控。

## 3. 受控 vs 非受控

| 情境 | 用 | 判別法 |
|------|-----|--------|
| 父層要即時讀值、驗證、聯動其他欄位 | 受控（`value` + `onChange`） | 「輸入時就要對值做事」→ 受控 |
| 只在提交時要值、無即時聯動 | 非受控（`defaultValue` + ref / form data） | 只在送出時讀一次 → 非受控更輕 |

- ❌ 受控元件給了 `value` 卻忘了 `onChange`——輸入框變唯讀，使用者打字沒反應（React 會 console 警告，別忽略它）。
- ❌ 同一個輸入框同時傳 `value` 和 `defaultValue`——React 不知道聽誰的，行為未定義。
- ✅ 要嘛 `value`+`onChange`（受控），要嘛只 `defaultValue`（非受控），二選一。

## 4. CSS 策略判準

| 情境 | 用 | 為什麼 |
|------|-----|--------|
| 專案已用 Tailwind、utility 夠用、要快 | Tailwind | 免命名、免切檔、死碼自動不進 bundle |
| 複雜元件、大量 pseudo/媒體查詢、樣式邏輯重 | CSS Modules（scoped） | class 名局部化，複雜樣式比一長串 utility 好讀 |
| 需要「值來自 JS 執行期」的樣式（拖曳位置、進度條寬度） | inline style **只放那一個動態值** | 動態值本來就無法預先寫成 class |

**紅線：不要用 inline style 做「本可靜態化」的樣式。**
- ❌ `style={{ padding: 16, color: 'red', display: 'flex' }}`——這些是靜態值，卻放棄了 class 的快取、複用、主題化，還每次 render 新建物件觸發重繪。
- ✅ 靜態樣式進 Tailwind class 或 CSS Module；inline style 只留真正 runtime 才知道的值：`style={{ width: `${progress}%` }}`。

**判準：這個樣式值在 build 時就確定 → 進 class；只有執行期才知道 → inline 只放那一個屬性。**

## 5. a11y 紅線（各附失敗情境）

- **禁止用可點擊的 `<div onClick>` 當按鈕**——鍵盤使用者 Tab 不到、Enter 觸發不了、螢幕報讀器不報「按鈕」。失敗情境：只用鍵盤的使用者完全無法送出表單。✅ 用 `<button>`；非做 div 不可時補 `role="button"` + `tabIndex={0}` + `onKeyDown`（但這是下策）。
- **禁止 `<img>` 缺 `alt`**——螢幕報讀器唸出檔名或跳過，視障使用者不知這是什麼。失敗情境：純圖片按鈕對報讀器完全隱形。✅ 資訊圖 `alt="描述內容"`；純裝飾圖 `alt=""`（明確標記為裝飾）。
- **禁止表單輸入框沒有關聯 `<label>`**——點文字不會聚焦到框、報讀器唸不出這欄要填什麼。失敗情境：報讀器使用者遇到一排無標籤輸入框，不知哪個填 email。✅ `<label htmlFor="email">` 配 `<input id="email">`，或把 input 包在 label 裡。
- **禁止只用顏色傳達狀態**（紅=錯、綠=對而無文字/圖示）——色盲使用者分不出。失敗情境：紅綠色盲看不出哪欄驗證失敗。✅ 顏色之外加圖示或文字。

## 常見錯誤

| 錯誤 | 症狀 | 修法 |
|------|------|------|
| props 太多 boolean 交叉 | 非法狀態可組出、樣式一堆 if | 合併成 variant union |
| 傳整包物件只用兩欄 | 耦合、難測、多餘重繪 | 只傳用到的欄位 |
| 靜態樣式用 inline style | 放棄快取/主題、每次重繪新物件 | 靜態進 class，inline 只放動態值 |
| `<div onClick>` 當按鈕 | 鍵盤/報讀器不可用 | 用 `<button>` |
| 受控元件漏 `onChange` | 輸入框變唯讀 | 補 onChange 或改 defaultValue |
