> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/flutter/references/widgets-performance.md) · English mirror

# Widget & Performance Criteria (widgets-performance.md)

Applies to: writing/changing widgets, UI jank, dropped frames, too many rebuilds, unsure whether to extract a widget or a helper method.

## 1. `build()` Purity Red Line

`build()` may be called at any time, and **may rerun on every animation frame (60/120fps)**. It must be a pure function of "input → widget tree".

**Forbidden inside build**: network/file IO, `setState`, creating `AnimationController`/`StreamController`/`TextEditingController`, subscribing to a stream, changing state after `Future.delayed`, log reporting.

- ❌ `Widget build() { final controller = AnimationController(...); ... }` — a new controller every rebuild, the old one not disposed; leak + animation jumps.
- ✅ Build the controller in `initState`, `build` only reads it — lifecycle objects' creation and release follow `State`, not the frame.
- ❌ `ref.read(repo).logView()` inside `build` — every rebuild fires a report; dozens per swipe.
- ✅ Put one-time side effects in `initState` (StatefulWidget) or in a Riverpod provider's initialization.

## 2. helper method returning a Widget vs extracting a StatelessWidget class

**This is Flutter's most misunderstood performance point.** `Widget _buildHeader() {...}` is not a widget — it just relocates code; the returned tree **merges into the caller's element**, has no independent rebuild boundary, **cannot be const**, and reruns wholesale when the parent rebuilds.

**Criteria:**
- Only to "cut a long build shorter, readability", and the fragment changes together with the parent → helper method is fine.
- The fragment has an **independent rebuild frequency** (the parent changes often but it doesn't), needs `const`, needs its own key, or has its own state → **extract a StatelessWidget/StatefulWidget class**.

- ❌ The parent widget rebuilds 60 times per second, and the static title bar is written as a `_buildHeader()` helper — the title clearly doesn't change, yet reruns every frame.
- ✅ Extract the title bar as a `const HeaderBar()` class — it has its own element, and Flutter skips it directly on parent rebuild (const + unchanged).
- ✅ A pure-layout small fragment that changes at the same frequency as the parent uses a helper method — no independent boundary is fine; extracting a class is a redundant ritual.

## 3. The Value and Limits of const Constructors

**Value**: a `const` widget is a compile-time constant; on a parent rebuild Flutter judges it unchanged and **reuses it directly without rebuilding the subtree**. Const it if you can — this is the cheapest optimization.

**Limits (don't misunderstand):**
- `const` only stops "this widget itself" from rebuilding; it can't stop the **state changes it watches internally** (those should rebuild anyway).
- `const` can't stop "the parent passing in a new value as a parameter" — a changed parameter is no longer the same const.
- ❌ Sprinkling `const` everywhere, still janky → the cause is upper-layer state read too high; `const` can't save it, see §5 and state-architecture §5.
- ✅ Const-ify leaves that don't consume state (icons, dividers, fixed text) while also fixing the state read location — two different things.

## 4. ListView.builder vs children

**Criterion: list length "not small and possibly growing" or coming from data → always `ListView.builder`.**
- `ListView(children: [...])` **constructs all children at once**, even if only 5 are visible; 100 items means all 100 widgets built, janky before you even scroll.
- `ListView.builder` builds lazily, only the visible range (+ a cache boundary).

- ❌ `ListView(children: items.map((e) => Tile(e)).toList())` with 500 items — all 500 built on first entering the page, dropped frames.
- ✅ `ListView.builder(itemCount: items.length, itemBuilder: (_, i) => Tile(items[i]))` — only builds what's visible.
- Exception: a fixed, very small (≤ ~10) static list where all must be shown; `children` is more readable and fine.

## 5. key Criteria (when a key is needed, GlobalKey red line)

**Most widgets don't need a key. The situations that need one are narrow:**
- Same-type widgets in **the same list layer that will reorder/insert/delete**, and **each holds State** (e.g., a checkable `StatefulWidget` card) → give `ValueKey(item.id)`, otherwise deleting one item causes state misalignment (the checked state jumps to another item).
- ❌ Stateful list items with no key, the user deletes item 2 → item 3's checked state visually stays at position 2.
- ✅ Give `ListView` items `ValueKey(item.id)` — elements map by id, reordering doesn't misalign.
- Stateless display-only list items usually **don't need** a key (Flutter maps by position, which suffices).

**GlobalKey red line**: use only when truly necessary (e.g., grabbing `FormState` across screens, measuring a widget). It's heavyweight, each must be globally unique, and it bolts the widget to one element.
- ❌ Using a GlobalKey to "grab some widget from outside to call its method" — this smells of wrong state design; the state should be lifted to a common ancestor or a provider.

## 6. Jank Triage Order (measure first, don't change first)

**Iron rule: measure performance only in profile mode.** Debug has JIT warmup, asserts, and service-extension overhead; numbers are several times slower than release and very noisy — measuring performance in debug equals measuring a fake number.

Triage order (cheap to expensive):
1. `flutter run --profile` on a real device (not an emulator, not debug).
2. Open DevTools → **Performance / timeline**, record a janky operation, and see which frames exceed budget (16.6ms@60fps).
3. See whether the frame is over budget on the **UI thread** (Dart build/layout too heavy) or the **Raster thread** (GPU/rendering too heavy, e.g. lots of `Opacity`/`ClipPath`/shadows/`saveLayer`) — the fixes are completely different.
4. Open **rebuild stats** (DevTools' Widget rebuild stats / `debugProfileBuildsEnabled`) to see who's rebuilding wildly — usually back to the state read location.

- ❌ "Feels janky, let me add const to every widget first" — changing without locating; after changing you don't know if it helped, and it usually didn't.
- ✅ profile → timeline points to the Raster thread being over budget because of a full-page `Opacity` → switch to `AnimatedOpacity` or `Color.withOpacity` at the paint layer — a targeted fix.

## 7. Image Caching & Memory

- When showing a large image that actually occupies a small space, give `cacheWidth`/`cacheHeight` (or `ResizeImage`) to **decode to the target size** — otherwise a 4000px image decodes at full size into memory, and a few of them cause OOM.
- ❌ `Image.network(url)` showing a 48×48 avatar with a 3000×3000 source — each avatar eats tens of MB, the list blows up on the first scroll.
- ✅ `Image.network(url, cacheWidth: 96)` — decodes to display size, memory drops two orders of magnitude.
- Use something like `cached_network_image` for remote images to do disk caching and avoid re-downloading on re-entry; images in long lists must pair with `ListView.builder` lazy construction.

## Common Mistakes

| Mistake | Symptom | Fix |
|------|------|------|
| A giant widget tree all stuffed into one `build` | A single build exceeds the frame budget | Extract const child widgets, build lazily |
| `Opacity`/`ClipPath` over a large area, changing often | Raster thread over budget, jank | Switch to `AnimatedOpacity`, `FadeTransition`, use `saveLayer` sparingly |
| Heavy computation after `MediaQuery.of` inside `build` | Recomputes every time metrics change | Cache the result or use `LayoutBuilder` locally |
| Controller not `dispose`d | Memory leak, animation lingers | `State.dispose` releases all controllers symmetrically |
