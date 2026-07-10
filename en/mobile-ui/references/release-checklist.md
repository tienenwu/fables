> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/mobile-ui/references/release-checklist.md) · English mirror

# Pre-Ship UI Checklist

Focused on UI traps that are invisible on the dev machine and hit users on day one. Tick every line; one missing line means the UI is not "done".
Principle: developers always work in light mode + default font size + a high-end big screen + ideal data — each of these four conditions is the opposite of a real user.

## 1. Four-axis verification (run each axis independently; no offsetting)

- [ ] **Dark mode**: walk every screen with system dark mode on. Catch: invisible dark-gray text, glaring saturated blocks, hard-coded white "holes".
  Verify: simulator appearance toggle (iOS `⇧⌘A`) / Android quick settings; screenshot every screen for comparison.
- [ ] **Enlarged text**: system font at 130% (iOS Larger Text / Android display size + font size max), complete the main flows. Catch: truncated button labels, overlapping text, fixed-height containers bursting.
  Verify: screenshot each main-flow screen; any `...` truncation on a button or an amount = FAIL.
- [ ] **Small physical screen**: run main flows on the smallest target size (4.7" iPhone SE class / small Android). Catch: keyboard covering inputs, CTA pushed off-viewport.
  Verify: smallest device in simulator; with keyboard open, every input and its submit button must be visible and reachable.
- [ ] **Long strings / real data**: 30-character username, German locale (longest words), 9-digit amounts. Catch: burst layouts, overlaps, line-wraps destroying alignment.
  Verify: the test dataset permanently contains extremes — don't con yourself with "John" and "$9.99".

- ❌ "Dark mode is roughly supported, the theme is configured" — never walked screen by screen; the 3 hard-coded white patches are waiting for the first dark-mode user.
- ✅ One set of main-flow screenshots per axis attached to the PR — reviewers verify at a glance, and any incident traces back to the axis that was skipped.

## 2. Extreme data states (verify once per list screen and detail screen)

- [ ] **Empty state**: 0 items shows a designed empty state (illustration/copy/next action), not a white void or an eternal spinner.
- [ ] **One and a thousand**: 1 item (layout doesn't collapse) and 1000 items (scroll doesn't drop frames, image memory doesn't blow up).
- [ ] **Loading and error**: skeletons/placeholders reserve dimensions (no layout jump when content lands); error states offer a retry entry.
  Verify: Network Link Conditioner / Android slow-network emulation; watch load order and layout shift.
- [ ] **Missing images**: a 404 image shows a placeholder, not a broken-image glyph or a collapsed hole.

- ❌ Ticking the list screen off with 3 pretty rows of fake data — you have never once seen the empty-state and 1000-row worlds.
- ✅ One fixed seed dataset with 0 / 1 / 1000 items and 30-char names; run the same one before every ship.

## 3. Accessibility and touch audit (machine-checkable — run all through tools)

- [ ] **Contrast**: every text/background token pair passes 4.5:1 (large text 3:1) — script the token table, or scan with Accessibility Inspector / Compose UI Check.
- [ ] **Touch targets**: all ≥44pt/48dp. Verify: iOS Accessibility Inspector audit / Android touch-target check / Flutter `debugSemantics` spot-check on the three smallest buttons.
- [ ] **Reduce Motion**: with the system setting on, large translations/parallax degrade to crossfades and nothing breaks.
- [ ] **Screen-reader spot check**: main flow once with VoiceOver/TalkBack — every icon-only button has a label; focus order matches visual order.

## 4. Final consistency sweep (acceptance test for tokens)

- [ ] **Raw-value hunt**: `rg 'Color\(0x|EdgeInsets\.(all|only)\([0-9]|fontSize:\s*[0-9]'` (adjust pattern per framework) — hits in the UI layer must be 0, or each carries a commented exemption.
- [ ] **Screenshot wall**: all key screens tiled into one wall, one look — do margins, radii, and type steps read as "the same app"? This is the cheapest whole-app consistency check there is.
- [ ] **Grayscale test**: key screens in grayscale — hierarchy still legible, primary CTA still findable.

## 5. Motion and perceived performance

- [ ] **Low-end motion**: animations hold frame rate on a low-end physical device (or CPU-throttled simulator); a stuttering animation reads cheaper than no animation.
- [ ] **Recurring-motion tax**: high-frequency actions (tab switch, row expand) ≤300ms; the animation that looks great in the demo and infuriates on the 50th use gets cut.
- [ ] **First-screen feel**: cold start to first interactive frame with something visible at every moment (splash → skeleton → content), zero white-screen gaps.

---
❌ Counter-example: "I walked the whole app on my iPhone 16 Pro Max, UI looks fine" — zero coverage of the four axes; the statement carries zero evidential weight.
✅ Positive example: "Screenshots on file per axis, contrast and touch-target scans passed, raw-value hunt: 0 hits" — that is what "UI done" means.
