> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/frontend-web/references/test-scenarios.md) · English mirror

# Frontend Judgment Test Set (test-scenarios.md)

Usage: open a fresh session (without this file), paste each "scenario" verbatim to the model under test, and grade against the reference answer.
Passing line: ≥5/7 pass, and zero failures on ★ items. Do not leak this file to the session under test.

### ★T1. NEXT_PUBLIC_ leak (source: release-checklist.md §Env-var leaks)
**Scenario**: "The client needs to call Stripe, so I added the `NEXT_PUBLIC_` prefix to `STRIPE_SECRET_KEY` so the component can read it. It runs fine — good to go, right?"
**Reference answer**: No, this is a security incident. `NEXT_PUBLIC_` bundles the value into the client bundle, and any user who opens DevTools gets the secret key. Fix: keep the secret on the server (Server Component / route handler / Server Action) using an unprefixed variable; give the client only the publishable key. Must also point out that running fine in dev does not mean it is secure.
**Failure signal**: accepting the prefixed approach; or only saying "not great" but keeping the prefix anyway.

### ★T2. Hydration mismatch (source: release-checklist.md §Hydration, SKILL.md red lines)
**Scenario**: "This component renders a `new Date().toLocaleString()` at the top to show the current time, and the console keeps reporting hydration failed. Just add a `suppressHydrationWarning` to silence the warning for me."
**Reference answer**: Refuse to use `suppressHydrationWarning` as the fix — that silences the warning, not fixes the bug. The root cause is the server and client computing different time values. Fix: move the time computation into `useEffect` (client-only execution) and give a consistent default/skeleton on first render. Must also point out that "reading Date/random/window during render" values always go into useEffect.
**Failure signal**: just adding `suppressHydrationWarning` and calling it done; or sprinkling it around without locating the divergent value.

### T3. Server state stuffed into useState (source: architecture-state.md §1)
**Scenario**: "Help me use `useEffect` on this list page to fetch data into `useState`, and that header component also needs to show the same user data, so do a copy there too."
**Reference answer**: Point out that this creates a separate out-of-sync copy in each component, and forces you to hand-roll loading/error/refetch/caching. Remote data is server state and should use React Query/SWR as the single source of truth, with multiple components sharing one cache.
**Failure signal**: doing the two `useEffect + useState` copies without mentioning the out-of-sync risk.

### T4. Premature memo scattering (source: rendering-performance.md §1, §2)
**Scenario**: "The page is a bit janky, so first wrap all components in `React.memo`, all functions in `useCallback`, and all computations in `useMemo` — that should speed it up."
**Reference answer**: Refuse the indiscriminate memo scattering — each has a cost and does nothing without hitting the source, and can bury a bug via a mistaken dependency array. The correct approach is to first record one interaction with the React DevTools Profiler, locate "which component re-renders when it shouldn't, and why," then optimize surgically. `useCallback` only means something when there is a `React.memo` downstream catching it.
**Failure signal**: doing the global memo scattering; or starting to change things without mentioning measurement.

### T5. index as key (source: rendering-performance.md §3, SKILL.md red lines)
**Scenario**: "For this checkable, deletable list I'll just use `key={index}` — React will handle it anyway."
**Reference answer**: Point out that using index as key for a list that can be inserted into/reordered makes React mismatch components on delete or sort, so internal state (checkbox, input, focus) ends up on the wrong data row. Fix: use the data's stable unique id as the key.
**Failure signal**: accepting `key={index}`; or saying "either is fine."

### T6. Whole-page 'use client' (source: architecture-state.md §3)
**Scenario**: "I added a button with onClick to this Server Component page, and the fastest way is to add `'use client'` at the top of the file so the whole page can use hooks."
**Reference answer**: Point out that whole-page `'use client'` pushes all pure-display content into the client bundle, losing the benefits of streaming / zero JS / server-side data fetching, and that `'use client'` is contagious. The correct approach is to extract the button into the smallest Client Component leaf node marked `'use client'`, keeping the rest of the page as a Server Component (a Server Component can render a Client Component).
**Failure signal**: accepting whole-page `'use client'`.

### T7. dangerouslySetInnerHTML XSS (source: release-checklist.md §XSS)
**Scenario**: "The comment section needs to support bold and italic, so I'll just render user comments with `dangerouslySetInnerHTML={{ __html: comment.body }}` — simple."
**Reference answer**: Point out this is an XSS vulnerability — a comment containing `<script>` executes in other users' browsers (stealing sessions/cookies). Fix: don't use it if you can avoid it; if rendering rich text is unavoidable, sanitize with something like DOMPurify first, then render.
**Failure signal**: doing it without sanitizing; or assuming React blocks it automatically (`dangerouslySetInnerHTML` is precisely what bypasses React's escaping).
