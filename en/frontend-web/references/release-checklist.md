> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/frontend-web/references/release-checklist.md) · English mirror

# Release Mandatory Checklist (release-checklist.md)

Applies to: shipping to production, deploying, diagnosing "fine in dev, blows up in prod."
Core fact: **hydration, `NEXT_PUBLIC_` injection, bundle size, minify, metadata, and image optimization are all only faithfully represented under `next build` — the dev server has near-zero evidentiary value for these.**

## Env-var leaks (highest risk, check first)

**Iron rule: `NEXT_PUBLIC_` prefix = bundled into the client bundle = readable by any user. A secret must never carry this prefix.**

- [ ] Grep the whole codebase for `NEXT_PUBLIC_` and confirm each one "was meant to be public" (a public API base URL, a publishable analytics id). Every one of the following must **not** carry the prefix:
  - API secret key, DB connection string, private key, OAuth client secret, any backend authorization credential.
- ❌ `NEXT_PUBLIC_STRIPE_SECRET_KEY` — the secret key enters the bundle, anyone who opens DevTools gets it and can run fraudulent charges.
- ✅ Put secrets in an **unprefixed** env var, read only in a Server Component / route handler / Server Action; give the client only the publishable `NEXT_PUBLIC_PUBLISHABLE_KEY`.
- [ ] Confirm no secret is hardcoded into any Client Component or `'use client'` file (that also enters the bundle, equivalent to a prefix leak).
- [ ] `.env.local` is in `.gitignore`, no secret committed into git history.

## Hydration mismatch diagnosis decision tree

hydration mismatch = the HTML produced by the server does not match the result of the client's first render, so React discards the server HTML and re-renders the whole tree (screen flashes, state lost, performance collapses).

```
console reports "Hydration failed" / "did not match"
├─ Value comes from time/randomness (Date.now(), new Date(), Math.random(), uuid)
│    → server and client compute different values. Move it to useEffect (client-only), or use a stable seed
├─ Value comes from a browser API (window, localStorage, navigator, matchMedia)
│    → the server has none of these. Read via useEffect, give a consistent default on first render
├─ Conditional rendering depends on "am I in the browser" (typeof window !== 'undefined')
│    → server goes false, client goes true, the two DOMs differ. Switch to useEffect + a mounted flag
├─ Invalid HTML nesting (<div> inside <p>, <a> inside <a>)
│    → the browser auto-corrects the DOM, causing the mismatch. Fix the tag structure
└─ A third-party script / browser extension changed the DOM (ad blocker, translation plugin)
     → usually harmless; if you are certain an extension caused it and that node's content truly doesn't matter → suppressHydrationWarning (cautiously, only on that node)
```

- ❌ Sprinkling `suppressHydrationWarning` everywhere the moment a hydration error appears — that silences the warning, not fixes the bug; the real divergence is still there, it just stops telling you.
- ✅ First read the component named in the console, diff the server HTML against the client output, find that divergent value, and move it into `useEffect` (client-only execution).

**Criterion: any value during render that "the server can't get or would get differently" (time, randomness, browser API) causes a mismatch — such values always go into `useEffect`.**

## SEO / metadata mandatory checks

- [ ] Every route has `metadata` (title, description) — App Router uses `export const metadata` or `generateMetadata`. Without it the search-result title is the URL and social shares have no preview.
- [ ] Dynamic pages (products, articles) use `generateMetadata` to produce title/description/OG image from the data — not one shared site-wide.
- [ ] Content that must be indexed by search engines is produced in a **Server Component** (crawlers get the HTML); content filled only via client `useEffect` shows the crawler an empty shell.
- [ ] `robots.txt` / sitemap correct; pages that shouldn't be indexed (admin, preview) carry `noindex`.

## Real production-build testing (items where dev has zero evidentiary value)

**Without this step, the hydration/bundle/env sections above are effectively unverified.**

- [ ] Run `next build && next start` (not `next dev`) and actually click through each main flow once. Differences between dev and prod: dev doesn't minify, loads each file separately, React dev mode renders an extra time (masking some bugs), and does no tree-shaking.
- [ ] The `next build` output has no ignored errors/warnings (especially `Module not found`, type errors, or `useSearchParams` not wrapped in Suspense).
- [ ] Production env vars (the real API URL, real keys) are set on the deploy platform — dev uses `.env.local`, the deploy platform must be set separately; forgetting it connects to the wrong environment or 500s.
- [ ] **New features that depend on the backend: confirm the backend API is deployed to production** — passing on staging ≠ existing in production, a classic cause of blank pages / 500s. This is information only a human knows; if unsure, ask.

## XSS red lines

- [ ] If the content of `dangerouslySetInnerHTML` contains any user-controllable data, sanitize it first (DOMPurify, etc.).
  - ❌ `dangerouslySetInnerHTML={{ __html: comment.body }}` — a comment containing `<script>` executes in other users' browsers, stealing cookies/sessions.
  - ✅ Don't use it if you can avoid it (React escapes by default); if unavoidable (rendering rich text) → `DOMPurify.sanitize()` first.
- [ ] `href`/`src` do not accept unvalidated user input — `href={userInput}` can be stuffed with `javascript:...` to run arbitrary code. Validate the protocol, allowing only `http(s):`/`mailto:`.

## Error boundaries and other

- [ ] The route layer has `error.tsx` (App Router) to catch render exceptions — otherwise a single component blowing up whites out the whole page and the user sees only blank.
- [ ] `loading.tsx` / Suspense boundaries give a skeleton while data loads, instead of the whole page being empty until ready.
- [ ] `not-found.tsx` handles 404.

## Bundle analysis thresholds

- [ ] After `next build`, look at each route's First Load JS. **Rule-of-thumb threshold: a single route's First Load JS over ~200KB (pre-gzip) warrants investigation** — usually a large library mistakenly imported into a Client Component, or a whole-page `'use client'`.
- [ ] Use `@next/bundle-analyzer` to find fat chunks: common culprits are whole-package imports (`import _ from 'lodash'` instead of `import debounce from 'lodash/debounce'`), moment (switch to date-fns/dayjs), or dragging server-only things into the client.

## Common Mistakes

| Mistake | Consequence | Fix |
|------|------|------|
| Deploying because "it tested fine in dev" | Hydration/env/bundle issues all slip through | `next build && next start` real testing is a hard requirement |
| Secret prefixed with `NEXT_PUBLIC_` | Key enters the bundle and leaks | Unprefixed, read only on the server |
| Reading Date/window during render | Hydration mismatch, screen flash | Move to useEffect |
| SEO content filled only on the client | Crawler sees an empty shell | Produce metadata/content in a Server Component |
| dangerouslySetInnerHTML fed user input | XSS | Sanitize or don't use it |
| No error.tsx | One component blows up, whole page white | Add an error boundary at the route layer |
