> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/mobile-ui/references/design-tokens.md) · English mirror

# Design Tokens — Adjudicable Criteria for Spacing, Type, Color, Radius

The first cause of beauty is consistency; the mechanism of consistency is tokens. Every number in this file is a ruling threshold, not a suggestion.

## §1 Spacing

**Scale**: multiples of 4 only, with 8-multiples as the workhorse: `4, 8, 12, 16, 24, 32, 48`. 4 is reserved for icon-to-text snugging and compact component insets; screen-level spacing starts at 16.

**Proximity law (the adjudicable version of Gestalt proximity)**: intra-group spacing ≤ 1/2 of inter-group spacing, or the grouping cannot be read.
Criterion: the gap between a heading and the content it describes must be smaller than the gap between that content and the next block, at a ratio of at least 1:2.

- ❌ Heading-to-body gap 16, body-to-next-block gap also 16 — visually nobody can tell what belongs to what.
- ✅ Heading-to-body 8, to the next block 24 — grouping emerges with zero divider lines.

**Screen margins**: portrait phones use one app-wide step — 16 (compact) or 20–24 (relaxed); left and right margins on one screen must be equal.

- ❌ This screen 16, that screen 20, "looks about the same" — that low-grade unease when switching screens accumulates exactly like this.
- ✅ One `screenPadding` token app-wide; change once, changes everywhere.

## §2 Type scale

**Step count**: at most 4 font sizes per screen (e.g. title / body / label / caption). Wanting a 5th → first ask whether the hierarchy design is wrong.

**Perceptual thresholds** (verified 2026-07):
- Body: iOS default 17pt, Material body-large 16sp — body below 16sp/17pt needs a reason (auxiliary captions may go 13–14).
- Adjacent steps must be distinguishable: ≥2sp/pt size difference, or same size with at least one weight step apart (Regular→Semibold); satisfying neither = fake hierarchy.
- Line height: body 1.4–1.6×; headings 1.2–1.3×. System defaults usually qualify; manually overriding to 1.0 is a common self-inflicted wound.
- Line length: 50–75 characters for Latin (WCAG 1.4.8 caps at 80), CJK caps at 40 characters; tablets/landscape need a max width — never let text span the full screen.

- ❌ Title 15sp Bold, body 14sp Regular — a 1sp difference no reader can perceive; hierarchy becomes guesswork.
- ✅ Title 16sp Semibold, body 14sp Regular — size + weight, two signals, layered at a glance.

**Dynamic Type / font scaling**: use system-relative sizes (`sp`, `UIFont.preferredFont`, `.font(.body)`); never lock scaling (`textScaleFactor: 1.0`, `allowFontScaling={false}`) — the moment you lock it, you lock low-vision users out.

## §3 Color

**Per-screen quota**: neutral (gray) ramp unlimited + 1 primary + 1 accent. A 3rd chromatic color appearing on one screen → back to the token layer to adjudicate its semantic role; no adding it in place. 60-30-10 (neutral 60 / primary 30 / accent 10) is a starting point for proportion feel, not a hard law; the quota is what's hard.

**Semantic roles only, never raw hex**: role names like `surface / onSurface / primary / onPrimary / error / outline` are the single source of truth; dark mode is just a different role→value lookup table.

- ❌ `Color(0xFF333333)` written straight into a widget — when dark mode arrives, you hunt down 300 call sites one by one.
- ✅ `colorScheme.onSurface` — theme swap at zero cost; this is precisely what "auditable" means.

**Contrast thresholds (WCAG AA, verified 2026-07)**: body text ≥4.5:1; large text (≥18pt, or ≥14pt bold) ≥3:1; boundaries of non-text interactive components ≥3:1.
Quick call: `#999999` on white ≈ 2.8:1 — fails; `#767676` ≈ 4.5:1 is the passing floor for gray-on-white.

- ❌ "The mockup says #AAAAAA small gray text" — complying means signing off on unreadable.
- ✅ Push back to design with the numbers and interim-use `#767676` — that is a counter grounded in criteria.

**Three laws of dark mode**: ① it is not invert, it is re-mapping the role table; ② dark surfaces use dark gray (Material convention starts at `#121212`), not pure black — elevation is expressed by lightening the surface; ③ desaturate all chromatics — light mode's saturated primaries "glow" painfully on dark backgrounds.

## §4 Radius and elevation

**Radius steps**: ≤3 app-wide (e.g. small 8 / medium 12 / large 16) + full (pill). Same container tier, same step.
**Nested radii**: inner radius = outer radius − gap (approximately); inner equal to outer looks like the inner card is "bulging out".

- ❌ Card 12, button inside also 12, gap 8 — the inner element looks "rounder" than the outer; you can't name what's wrong, but it's wrong.
- ✅ Card 16, inset 8, button 8 — concentricity holds.

**Elevation**: use platform tokens (M3 levels 0–5); ≤2 shadow tiers simultaneously on one screen; shadow expresses "raised", never "important".

## §5 Machine-enforcing tokens (the enforcement ladder)

"No hard-coding" is discipline, and discipline belongs on machines (ladder: types > lint/CI > docs > verbal):

1. **Type layer**: colors come only from `ColorScheme`/design-token classes — export no raw color constants, so the illegal state (an ad-hoc new color) becomes unrepresentable.
2. **Lint layer**: Flutter can custom-lint `Color(0x...)` literals out of lib/ui; SwiftLint/detekt likewise ban magic numbers in padding.
3. **CI layer**: contrast is scriptable (walk the token table computing contrast ratios pairwise); once in CI it stops being "something to remember".

- ❌ Hunting `EdgeInsets.all(13)` by eye in code review — it leaks, and it taxes reviewer attention every single time.
- ✅ One lint rule; an off-scale 13 goes red instantly — the rule has graduated from the documentation layer.
