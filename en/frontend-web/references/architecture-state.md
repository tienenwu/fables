> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/frontend-web/references/architecture-state.md) · English mirror

# Architecture & State Judgment (architecture-state.md)

Applies to: adding a screen/feature, deciding where data comes from, who owns state, which components need "use client", refactoring a God Component.

## 1. Server state vs Client state (the most important boundary)

**How to tell: where does the "truth" of this data live?**

| The data is… | Category | Use | How to tell |
|---------|------|-----|--------|
| From an API/DB, mutated elsewhere, goes stale, needs refetch | server state | React Query / SWR | "Another device changing it makes it change" → server state |
| A pure view toggle (modal open/closed, current tab, hover) | client state | `useState` | Fine if it vanishes on a page refresh |
| A pure frontend preference spanning pages (theme, language choice) | client state (global) | zustand / context | Not from the backend, but read in many places |
| A form's "being edited" scratch value | client state | `useState` (becomes server state only on submit) | Not yet committed to the backend |

- ❌ `useEffect(() => { fetch('/api/user').then(setUser) }, [])` stuffs remote data into `useState` — you have to hand-write loading/error/refetch/caching/dedup, and you end up with a separate out-of-sync copy in each component.
- ✅ `const { data, isLoading, error } = useQuery(['user'], fetchUser)` — caching, refetch, dedup, and invalidation are managed by the library, one source of truth across the whole app.

**Criterion: whenever data comes from the backend and is used in more than one place, use React Query/SWR — do not hand-roll `useEffect + useState`.** The only exception: a one-off, single-component request that needs no caching may be hand-rolled, but it still has to handle the error state.

## 2. Which layer state lives in (the local → lift → global escalation criteria)

**Default to local, escalate one level at a time, and every level needs a reason:**

1. **local (`useState`)**: only this component uses it → leave it alone.
2. **lift (to a common parent)**: the moment "two sibling components need to read/change the same value" appears → lift it to the nearest common ancestor and pass it down.
3. **context**: the same value is needed by many deep levels of one subtree, and it changes infrequently (theme, locale, current user) → context.
4. **global store (zustand/Redux)**: shared across routes, across unrelated subtrees, and it changes frequently → only then reach for a store.

- ❌ Putting "currently selected tab" into a global zustand store — only one component uses it, yet the whole app can now mutate it, and debugging means grepping the entire codebase for who touched it.
- ✅ Keep the tab state in that component's `useState`; only genuinely cross-page shared things like "logged-in user" and "shopping cart" go into the store.

**When *not* to reach for a global store:**
- ❌ Reaching for a store just to "avoid passing props down" — two or three levels of prop drilling is normal, not a problem.
- ❌ Moving server state (API data) into zustand — that is React Query's job; moving it into a store means rewriting a bad cache yourself.
- ✅ When a frequently-changing context re-renders the entire consumer subtree, switch to a store's selector subscription (subscribe only to the slice you use) — that is the actual point where a store beats context.

## 3. Server Component vs Client Component (Next.js App Router)

**Default to Server Component. Add `'use client'` only when interaction or a browser API is needed.**

| Need | Use | How to tell |
|------|-----|--------|
| Fetch data, read DB, use a secret, pure display | Server Component (default) | No onClick/useState/useEffect → no client needed |
| onClick/onChange, useState, useEffect | Client Component (`'use client'`) | Needs an event or a hook → client |
| Use `window`/`localStorage`/browser API | Client Component | The server has none of these APIs |
| Use a third-party UI library that is client-only | Client Component | The library uses hooks/DOM internally |

**Which layer `'use client'` goes on (the key criterion)**: put it on the **smallest interactive leaf node** that needs it, not up on the whole page.

- ❌ Adding `'use client'` at the top of the page just because there is one button inside — the entire page, including pure-display content, becomes client bundle, losing the Server Component's streaming and zero-JS benefits, and data fetching is forced onto the client too.
- ✅ Extract the button into `<LikeButton />` marked `'use client'`, leave the rest of the page as a Server Component; a Server Component can import and render a Client Component, dropping it in like a plug into a hole.

**Boundary iron rule**: `'use client'` is contagious — everything imported below it becomes client. So draw the boundary at the root of the "interactive island," and pass non-interactive content in from the Server Component via a `children` prop, rather than importing it directly inside the client tree.

- ❌ `import ServerHeavyThing` inside a Client Component — drags it into the client bundle too.
- ✅ `<ClientWrapper>{<ServerHeavyThing/>}</ClientWrapper>` — `ServerHeavyThing` is computed on the server and passed in as children, never entering the client bundle.

## 4. Where data fetching happens

| Situation | Fetch where | Why |
|------|--------|--------|
| Needed above the fold, needs SEO, needs a secret | Server Component with direct `await fetch()` | Stays out of the client bundle, can read secrets, SEO-friendly |
| Needed only after user interaction (search, pagination, infinite scroll) | Client Component + React Query/SWR | Needs client-side caching and refetch |
| Form submit, mutation | Server Action or route handler + React Query mutation | Writes must go through the backend; hand optimistic updates to Query |

- ❌ Putting a request that needs an API key into a Client Component — the key must be prefixed `NEXT_PUBLIC_` to be readable, so the key enters the bundle and leaks (see release-checklist.md).
- ✅ Any request with a secret always goes in a Server Component / route handler / Server Action, keeping the key on the server.

## Common Mistakes

| Mistake | Consequence | Fix |
|------|------|------|
| Server state stored in useState, one copy per component | One place changes, others don't, data out of sync | A single React Query cache as the truth |
| Whole page `'use client'` | Lose streaming, bigger bundle, worse SEO | Move the boundary down to interactive leaf nodes |
| Stuffing everything into a global store | State origin unclear, hard to debug, wide re-render scope | Default to local, escalate one level at a time |
| context value builds a new object on every render | Every consumer re-renders every time | Wrap value in `useMemo`, or switch to a store selector |
| Fetching secret-requiring data in a Client Component | Key forced to be prefixed and leaked | Move the fetch to the server |
