> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/mobile-ui/references/layout-hierarchy.md) · English mirror

# Layout, Hierarchy, Motion — and the Five-Step "Looks Off" Diagnosis

## §1 Alignment

**Single leading edge**: a screen's primary content shares one left edge (right for RTL). Every extra starting line adds one more carriage return to the eye's scan.
Criterion: draw a vertical line — ≥80% of text blocks' leading edges should sit on that line (or its indent levels).

- ❌ Card title at 16, card body at 20, list below at 12 — three starting lines; the eye is "scanning", not "reading".
- ✅ Everything snapped to the 16 edge, nested content indented by a uniform +16 — two lines tell the whole structure.

**Ruling on centering**: centering is for "short, standalone, ceremonial" content only (empty states, onboarding, dialog titles); centered running body text = every line's start jumps.

**Optical alignment exception**: a geometrically centered play triangle looks off-left — icons are allowed 1–2pt of optical correction; this is the only legal "misalignment".

## §2 Visual hierarchy

**One protagonist per screen**: one filled high-emphasis primary action per screen. Two filled buttons side by side = no protagonist.
Criterion: with two coexisting actions, primary is filled, secondary is low-emphasis (outlined/text).

- ❌ "Save" and "Cancel" both filled in primary color — the user must re-read the labels every time before daring to tap.
- ✅ Save filled, Cancel as a text button — you know which one moves forward with your eyes closed.

**Expression priority for hierarchy**: position (higher reads first) → size → weight → lightness difference → decoration last (color blocks, shadows, borders).
Criterion: screenshot the screen in grayscale — if primary/secondary can't be told apart in gray, hierarchy is being propped up by color alone; redo size and weight.

- ❌ The key figure in red, everything else same size same weight — for colorblind users and under the grayscale test, hierarchy vanishes.
- ✅ Key figure two steps larger + Semibold; color is only the second signal.

**Emphasis quota**: everything bold = nothing bold. When >30% of a text block is emphasized, go back and delete emphasis instead of adding more.

## §3 Density and touch targets

**Touch targets** (verified 2026-07): ≥44×44pt (Apple HIG) / ≥48×48dp (Material). Visuals may be smaller, but pad the hit area invisibly (wrap Flutter `InkWell` with `Padding`, iOS `contentInset`).
**List row heights**: single-line ≥48dp, two-line ≥64dp, with avatar/thumbnail ≥72dp — below these, fingertips cover adjacent rows.
**Gap between adjacent tappables**: ≥8, or the mis-tap rate rises visibly.

- ❌ Five 24dp icons crammed into an AppBar with 4 gaps — users who mis-tap will call the app junk, not their fingers fat.
- ✅ Keep three 48dp targets, fold the rest into an overflow menu — density is achieved by deleting, not squeezing.

**Fear of whitespace**: gaps are not waste, they are grouping signals (see design-tokens.md §1 proximity law). The cure for a screen that feels "too empty" is bigger content type or a narrower container — not more elements.

## §4 Motion

**Duration ranges** (verified 2026-07, official M3 duration tokens; iOS has no official milliseconds):
- Small component state changes (checkbox, switch, chip): 100–200ms (M3 Short2–4)
- Standard element transitions (dialog, snackbar, in-screen entry/exit): 250–300ms (M3 Medium1–2)
- Large-area transitions (bottom sheet, full modal expansion, whole page): 350–400ms (M3 Medium3–4); iOS system push measures ≈350ms (community observation — Apple publishes no number)
- Any UI motion >500ms needs a written reason; recurring motion (every tab switch) beyond 300ms is a daily tax on the user.

**Easing**: decelerate on entry (easeOut), accelerate on exit (easeIn), standard curves for movement; linear is for progress bars and spinners only.
**Directional semantics**: entry and exit directions must pair (in from right → out to right); a sheet that enters from the bottom leaves through the bottom — scramble directions and the user's spatial model collapses.

- ❌ Dialog fading in over 800ms with a bounce — by its 3rd appearance the user is mentally pressing fast-forward.
- ✅ Fade + slight upward shift, 250ms easeOut — presence achieved, nobody forced to watch the show.

**Reduce Motion**: detect the system setting (iOS Reduce Motion / Android animation removal) and degrade large translations and parallax to crossfades — this is an accessibility red line, not a bonus point.

## §5 The five-step "looks off" diagnosis

When a screen feels wrong but you can't say why, run in order — every step is an adjudicable check; jumping to step "add decoration" is forbidden:

1. **Alignment**: draw the leading edge — is there a 3rd starting line? (§1)
2. **Spacing**: is every gap on the 4/8 scale? Does proximity hit the 1:2 ratio? (design-tokens.md §1)
3. **Hierarchy**: grayscale screenshot test — can you still tell primary from secondary? More than one protagonist? (§2)
4. **Color**: count the chromatics — ≤ primary 1 + accent 1 per screen? Contrast past 4.5:1? (design-tokens.md §3)
5. **Density**: touch targets and row heights up to standard? Where should elements be deleted rather than shrunk? (§3)

Empirical law: 8 out of 10 "looks off" cases land in the first two steps (alignment and spacing), while a novice's first reflex is always past step 5 — shadows and gradients. The ordering itself is the criterion.

- ❌ Screen feels cramped → add dividers and card shadows to "separate content" — decoration cannot cover a structural problem, it only adds noise.
- ✅ Screen feels cramped → diagnosis finds intra-group and inter-group gaps are equal → widen inter-group to 1:2 — not a single divider needed.
