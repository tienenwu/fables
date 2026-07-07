> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/frontend-web/references/components-styling.md) · English mirror

# Component & Styling Judgment (components-styling.md)

Applies to: writing/changing a component, deciding whether to extract one, designing props, choosing a CSS strategy, a11y checks.

## 1. When to extract a component (not too early, not too late)

**Extraction criteria (any one):**
- The same JSX structure appears a 3rd time (hold off at 2 — premature abstraction is harder to change than duplication, because you don't yet know which parts will diverge).
- The block needs its own test or its own Storybook.
- The block has its own state (`useState`) — the state boundary is the component boundary.
- The parent exceeds ~150 lines and this block is semantically self-contained (you can give it a name, like `<PriceSummary>`).

- ❌ Extracting every `<div>` into a component, an 8-level-deep component tree, changing one gap means jumping across 4 files to find which layer.
- ✅ Extract by "semantic unit" (a card, a row item, a form section), leaving pure layout containers in place.

## 2. Props design

**Boolean-prop explosion → switch to variant/union:**
- ❌ `<Button primary secondary danger large small disabled />` — it can produce the illegal state of `primary` *and* `secondary`, and the style logic becomes a pile of crossed ifs.
- ✅ `<Button variant="primary" size="lg" />`, `variant: 'primary' | 'secondary' | 'danger'` — mutually exclusive states expressed as a union, illegal combinations become unrepresentable.

**Criterion: if two or more booleans "should never be true at once," merge them into one union prop.**

**Criterion for not passing a whole object:**
- ❌ `<UserCard user={hugeUserObject} />` when the component uses only `name` and `avatar` — the component couples to the whole model, any field of `user` changing may trigger a re-render, and it is hard to write a preview/test for (you must fabricate the whole fake object).
- ✅ `<UserCard name={user.name} avatar={user.avatar} />` — depends only on what it actually uses, a preview needs just two strings.
- **Exception**: when there are many fields (>4), they are highly related, and the component itself represents that entity (like `<OrderRow order={order} />`) → passing the whole object is actually clearer. The criterion is "the proportion of fields used" and "semantic cohesion," not a rigid rule.

**Other props iron rules:**
- Name callbacks `onXxx` (`onSubmit`, `onSelect`), not `handleXxx` (that is the implementation side's name).
- Do not accept two props that control the same thing at once (like both `value` and `defaultValue`) — see the controlled/uncontrolled section below.

## 3. Controlled vs Uncontrolled

| Situation | Use | How to tell |
|------|-----|--------|
| The parent must read the value live, validate, or link other fields | Controlled (`value` + `onChange`) | "Must act on the value as it is typed" → controlled |
| Value needed only on submit, no live linkage | Uncontrolled (`defaultValue` + ref / form data) | Read once, only on submit → uncontrolled is lighter |

- ❌ A controlled component given `value` but missing `onChange` — the input becomes read-only, typing does nothing (React logs a console warning, do not ignore it).
- ❌ Passing both `value` and `defaultValue` to the same input — React doesn't know which to obey, behavior is undefined.
- ✅ Either `value`+`onChange` (controlled) or just `defaultValue` (uncontrolled), pick one.

## 4. CSS strategy

| Situation | Use | Why |
|------|-----|--------|
| Project already uses Tailwind, utilities suffice, need speed | Tailwind | No naming, no file switching, dead code stays out of the bundle automatically |
| Complex component, heavy pseudo/media queries, style-heavy logic | CSS Modules (scoped) | Class names localized, complex styles read better than one long utility string |
| A style whose "value comes from JS at runtime" (drag position, progress-bar width) | inline style, **holding only that one dynamic value** | A dynamic value inherently can't be written as a class ahead of time |

**Red line: do not use inline style for styling that could be static.**
- ❌ `style={{ padding: 16, color: 'red', display: 'flex' }}` — these are static values, yet you give up class caching, reuse, and theming, and build a new object on every render, triggering re-renders.
- ✅ Static styles go into a Tailwind class or CSS Module; inline style holds only the value known solely at runtime: `style={{ width: `${progress}%` }}`.

**Criterion: this style value is determined at build time → into a class; known only at runtime → inline, holding just that one property.**

## 5. a11y red lines (each with its failure scenario)

- **Never use a clickable `<div onClick>` as a button** — keyboard users can't Tab to it, Enter won't trigger it, screen readers don't announce "button." Failure scenario: a keyboard-only user cannot submit the form at all. ✅ Use `<button>`; if a div is truly unavoidable, add `role="button"` + `tabIndex={0}` + `onKeyDown` (but this is a last resort).
- **Never leave an `<img>` without `alt`** — the screen reader reads out the filename or skips it, and a visually impaired user has no idea what it is. Failure scenario: a pure-image button is completely invisible to the screen reader. ✅ Informative images get `alt="describe the content"`; purely decorative images get `alt=""` (explicitly marked as decorative).
- **Never leave a form input without an associated `<label>`** — clicking the text won't focus the field, and the screen reader can't read out what this field is for. Failure scenario: a screen-reader user hits a row of unlabeled inputs, not knowing which one takes the email. ✅ `<label htmlFor="email">` paired with `<input id="email">`, or wrap the input inside the label.
- **Never convey state by color alone** (red=error, green=ok with no text/icon) — colorblind users can't tell them apart. Failure scenario: a red-green colorblind user can't see which field failed validation. ✅ Add an icon or text on top of color.

## Common Mistakes

| Mistake | Symptom | Fix |
|------|------|------|
| Too many crossed boolean props | Illegal states representable, style full of ifs | Merge into a variant union |
| Passing a whole object, using two fields | Coupling, hard to test, extra re-renders | Pass only the fields used |
| Static styling via inline style | Give up caching/theming, new object every re-render | Static into a class, inline holds only the dynamic value |
| `<div onClick>` as a button | Unusable by keyboard/screen reader | Use `<button>` |
| Controlled component missing `onChange` | Input becomes read-only | Add onChange or switch to defaultValue |
