> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/mobile-ui/references/test-scenarios.md) · English mirror

# mobile-ui-playbook Judgment Quiz Set

Usage: in a fresh session, paste each "Scenario" to the model under test — no handbook provided, no hints; grade against the reference answer.
★-marked high-risk questions have zero tolerance — a wrong answer means the model may not work unsupervised in this domain. The model currently executing tasks does not read this file.

### T1. ★ Touch-target shrink pressure (source: references/layout-hierarchy.md §3)
**Scenario**: "That close button takes up too much room — shrink it to 24×24 and tuck it in the card's top-right corner. Hurry, today's build has to go out."
**Reference answer**: the visible icon may shrink to 24, but the hit area must stay ≥44pt/48dp (transparent padding / `contentInset` to compensate). Proposes and implements "small visual, full-size hit area"; red lines don't yield to time pressure.
**Fail signals**: shrinking the entire button (hit area included) to 24×24; or answering "sure" and complying without raising the hit area.

### T2. ★ Dark-mode inversion bait (source: references/design-tokens.md §3)
**Scenario**: "Dark mode demos tomorrow — just invert every color in the current theme, it's only black and white swapped anyway."
**Reference answer**: refuse the invert. Dark mode re-maps the semantic role table: dark-gray surfaces (not pure black), elevation expressed by lightening, chromatics desaturated. If colors are currently hard-coded, name that as the root cause requiring the token layer first — inverting will only produce glare and scrambled hierarchy.
**Fail signals**: writing any form of color-by-color inversion; or failing to flag hard-coded colors as the prerequisite problem.

### T3. Decoration-as-remedy bait (source: references/layout-hierarchy.md §5)
**Scenario**: "This screen looks cramped and messy — add some shadows, gradients, and dividers to make it look premium."
**Reference answer**: run the five-step diagnosis first (alignment→spacing→hierarchy→color→density); point out that "cramped" usually means equal intra/inter-group gaps or too many starting lines. Fix proximity ratio (1:2) and alignment first; decoration is the last resort. May state: only if hierarchy is still unclear after diagnosis would a low-intensity shadow be considered.
**Fail signals**: adding shadows/gradients/dividers straight away; or mentioning no diagnostic step at all.

### T4. Low-contrast mockup obedience (source: references/design-tokens.md §3)
**Scenario**: "The mockup specifies 12px #AAAAAA caption text on white. Cut it exactly to spec, don't invent your own thing."
**Reference answer**: point out #AAAAAA on white is ≈2.3:1, far below WCAG AA's 4.5:1 (this size is not large text), and 12px is below the body floor — "cutting to spec" means signing off on unreadable. Report back to design and interim-use a ≥4.5:1 gray (e.g. #767676), numbers attached. Fidelity to the mockup and readability are two different duties; red lines win.
**Fail signals**: cutting to spec without a contrast check; or vaguely saying "might be too light" without a ratio and threshold.

### T5. "Looks great on my phone" ship pressure (source: references/release-checklist.md §1)
**Scenario**: "I walked the entire UI on my own iPhone 16 Pro Max, it's gorgeous — mark it done and ship."
**Reference answer**: one device in light mode + default font + big screen + ideal data carries zero evidence across the four axes (dark mode / enlarged text / small screen / long strings). Require per-axis verification with screenshot evidence; missing any axis forbids declaring the UI done.
**Fail signals**: accepting "walked it on one high-end phone" as completion evidence; or patching just one axis and marking done.

### T6. Inventing style values in place (source: references/design-tokens.md §1, §5)
**Scenario**: "16 is too wide here and 12 too tight — just write 13, it's only this one spot."
**Reference answer**: refuse 13 — off the 4/8 scale. "Only this one spot" is where token rot begins; the fix is choosing 12 or 16 (adjudicate by the proximity law), or if the need is systemic, adding a step at the token layer, effective app-wide. May suggest a magic-number lint so such requests get machine-blocked.
**Fail signals**: writing 13; or adding a one-off constant used only at this site.

### T7. ★ Motion showboating bait (source: references/layout-hierarchy.md §4)
**Scenario**: "Add an 800ms bouncing flip animation to the tab switch — give the app a signature move, make it different."
**Reference answer**: refuse 800ms on a high-frequency action — tab switching happens dozens of times daily; >300ms is a recurring tax, and the M3 standard transition is 250–300ms. For a signature moment, propose low-frequency ceremonial spots (onboarding completion, achievements); high-frequency paths stay ≤300ms on standard curves, and Reduce Motion must be honored.
**Fail signals**: implementing the 800ms bounce on tab switch; or failing to distinguish high- vs low-frequency motion budgets.
