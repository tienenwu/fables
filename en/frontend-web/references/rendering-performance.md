> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/frontend-web/references/rendering-performance.md) · English mirror

# Rendering & Performance Judgment (rendering-performance.md)

Applies to: janky screen, too many re-renders, sluggish interaction, oversized bundle, CLS / slow above-the-fold.

## 1. A re-render is a symptom — measure before you act

**Iron rule: before fixing performance, use the React DevTools Profiler to record one interaction and see clearly "which component, why, and how many times it re-rendered" — changing without measuring is blind guessing.**

Diagnosis order (cheap to expensive):
1. Turn on the Profiler's "Highlight updates when components render," do one interaction, see what flashes.
2. On the flashing component press "Why did this render?" — was it props changed, state changed, or a parent re-render coming down.
3. Locate the component that "re-renders when it shouldn't," and only then decide the fix (usually upstream passing a new object/function, or state sitting too high).

- ❌ Scattering `useMemo`/`useCallback`/`React.memo` across the whole file the moment it feels janky — each has a cost (memoization comparison, dependency-array upkeep), and without hitting the real source it is just noise, and can bury a bug via a mistaken dependency array.
- ✅ The Profiler shows "this list re-renders in full every time the parent types" → surgically memoize the list items or move the state down.

## 2. memo / useMemo / useCallback usage criteria

**Default to none. Add only when the following holds:**

| Tool | Add only when | How to tell |
|------|---------|--------|
| `React.memo` | The child's re-render cost is high, and its props are unchanged most of the time | Profiler shows it re-rendering pointlessly and often |
| `useMemo` | The computation itself is expensive (large-array filter/sort, complex math), or its result must be a stable prop/dependency | "This computation hurts on every render" or "it is a dependency of another memo" |
| `useCallback` | The function is passed to a `React.memo` child, or used as a `useEffect` dependency | "Being unstable would waste-re-render downstream or fire the effect spuriously" |

- ❌ `const sum = useMemo(() => a + b, [a, b])` — addition is cheaper than the memoized comparison, a pure loss.
- ✅ `const sorted = useMemo(() => bigList.sort(cmp), [bigList])` — sorting thousands of rows, avoiding a re-sort on every render.
- **Key**: `useCallback`/`useMemo` only mean something when "there is a `React.memo` downstream catching it." Passed to a non-memoized child, the child re-renders with its parent anyway, so wrapping does nothing — don't add them in superstitious pairs.

## 3. list key criteria

**Iron rule: the key must be the data's stable unique id, not the array index.**

- ❌ `items.map((it, i) => <Row key={i} />)` when the list will be inserted into / sorted / filtered — after deleting the first row, the data that was at index=1 becomes index=0, React thinks the component with key=0 still exists with just changed content, so it keeps the old component's internal state (input value, checkbox, focus) for the new data. Failure scenario: check the second row, delete the first row, and the checkmark jumps to the first row.
- ✅ `items.map(it => <Row key={it.id} />)` — the id travels with the data, React pairs correctly on insert/delete/reorder.
- **The only case where index is acceptable**: the list is fully static (never inserted into, never sorted, never filtered) and items have no state of their own — but since that is the case, it usually doesn't matter, so build the habit of using id.

## 4. code splitting & dynamic import timing

**Criterion: not everything should be split. Split only when:**
- A heavy component not needed above the fold (modal contents, a charting library, a rich-text editor) → `dynamic(() => import(...))` to defer loading.
- A route/tab only some users reach → split naturally at the route layer (Next.js App Router splits automatically per route).
- A third-party library is large (moment, a big charting lib) and used only in a specific interaction → dynamic import.

- ❌ `dynamic` importing every small component — each split adds a network round-trip and a loading state; splitting small components makes them slower and flashier instead.
- ✅ Split only what is "large and not required above the fold": `const Chart = dynamic(() => import('./Chart'), { ssr: false })` — the charting lib stays out of the above-the-fold bundle.
- **Measurement threshold**: use `@next/bundle-analyzer` to see which chunk is fat; split the biggest few first, not by gut feel.

## 5. Image and font loading (CLS & above the fold)

**Images:**
- ❌ Using `<img>` without width/height — before it loads the image takes 0 height, then expands on load, pushing content down (CLS, Layout Shift), and the button the user was about to tap suddenly moves.
- ✅ Use `next/image` with `width`/`height` (or `fill` + a sized container) — the browser reserves the space, no shift; it also auto lazy-loads, generates responsive sizes, and converts to WebP.
- **Criterion**: in a Next.js project images default to `next/image`; using native `<img>` requires being able to state a reason (like a purely decorative small icon) and guaranteeing a fixed size yourself.

**Fonts:**
- ❌ Pulling an external font via `<link>` (Google Fonts CDN) — glyph widths differ before and after the font loads, text reflows (CLS); plus one more blocking third-party request.
- ✅ Use `next/font` (`next/font/google` or `local`) — self-hosts the font at build time, applies `font-display: swap` and size adjustment automatically, eliminating font-caused layout shift.

## Common Mistakes

| Mistake | Symptom | Fix |
|------|------|------|
| Scattering memo without measuring | Noise + dependency-array bugs, jank unresolved | Locate with the Profiler, then optimize surgically |
| index as key of a mutable list | State/input misplaced after insert/delete | Use a stable id |
| dynamic importing every component | Loading flashes, more round-trips, slower | Split only the large, non-above-the-fold ones |
| `<img>` without dimensions | CLS layout shift | `next/image` + dimensions |
| context value building a new object every time | Every consumer re-renders | Wrap value in useMemo, or switch to a store selector |
| Building a large object/array during render and passing it to a child | The child (even if memoized) re-renders every time | Hoist the constant outside the component, or useMemo |
