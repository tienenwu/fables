> 🌐 [繁體中文（canonical）](https://github.com/tienenwu/fables/blob/main/ios/references/architecture-state.md) · English mirror

# Architecture & State Judgment (architecture-state.md)

Applies to: adding a screen/feature, deciding where state lives, picking a property wrapper, judging whether a ViewModel is needed, modeling navigation.
Compose parallel: SwiftUI's `body` ≈ a Composable function, `@State` ≈ `remember { mutableStateOf }`, an `@Observable` class ≈ a StateFlow held by a ViewModel. The difference: SwiftUI uses property wrappers to declare "who owns, who observes," and the consequence of the wrong wrapper is the UI silently failing to update — unlike Compose, which visibly drops a recompose.

## 1. State Ownership Decision Table (wrong choice → screen silently breaks)

| The state is… | Use (iOS 17+) | How to tell | Failure if placed wrong |
|---------------|---------------|-------------|-------------------------|
| Private to the View, value type (open/closed, selection, input draft) | `@State private var` | This View is the sole owner; losing it when the screen goes away is fine | Made it a `let`: changing it triggers no redraw |
| Passed in from a parent, needs two-way binding (`TextField`, `Toggle`) | Parameter `@Binding var` | The child View mutates it, but the owner is the parent | Passed the value not the Binding: the child mutates and the parent never knows |
| A reference-type state object with logic (spans multiple Views, holds business state) | `@Observable` class + parent holds it with `@State` | First choice on iOS 17+, field-level precise observation | Put the class directly in `@State` without `@Observable`: mutating a field doesn't update the UI |
| Threaded down through many layers from the environment (theme, login session, router) | `@Environment(Type.self)` | Intermediate layers shouldn't be forced to relay it level by level | Passing it as a parameter through each level: adding a layer means changing a whole chain of signatures |
| An observed object on iOS 16 and below | `@StateObject` (owns) / `@ObservedObject` (passed in) + `ObservableObject` | Only when you can't require iOS 17 | See §1.1 |

### 1.1 `@StateObject` vs `@ObservedObject` (the classic iOS 16-and-below trap)

- **The owner uses `@StateObject`, the receiver uses `@ObservedObject`.** `@StateObject` is created exactly once, when the View first appears, and survives across body recomputations.
- ❌ `@ObservedObject var vm = MyViewModel()` inside a View — the parent `new`s a fresh VM on every recomputation, and screen state resets to zero on every refresh (equivalent to constructing a ViewModel in the Composable body in Compose).
- ✅ Owner: `@StateObject var vm = MyViewModel()`; child View receives `@ObservedObject var vm: MyViewModel` — one instance only, living long enough.
- On iOS 17+ with `@Observable` this distinction disappears: the owner always uses `@State var vm = MyViewModel()`, and the receiver just takes `let vm: MyViewModel`.

**How to tell**: `@State` holds a value type, or the "first construction" of an `@Observable`/`@StateObject`; for a reference type to be tracked for changes by SwiftUI it must go through `@Observable` (new) or `ObservableObject` (old) — you cannot put it bare in `@State`.

## 2. MV vs MVVM (when SwiftUI simply doesn't need a ViewModel)

**Criterion: build a ViewModel (an `@Observable` object) only if any one holds; otherwise the View holds `@State` directly + calls the model layer:**
- This state/logic must be shared by ≥2 Views, or must survive across navigation.
- There's branching logic worth unit-testing in isolation (form validation, amount calculation, a state machine).
- You need to inject dependencies (repository, service) so you can swap them for tests.

- ❌ Reflexively assigning a `SomeView` + `SomeViewModel` to every screen, where the VM only holds `@Published var items` and a `load()` that just forwards to a repository — a pure pass-through VM is only an extra layer of boilerplate; SwiftUI's `@State` + `.task` is already enough.
- ✅ Pure presentation screen: `@State private var items` + `.task { items = try await repo.fetch() }`, no VM; upgrade to an `@Observable` VM only for complex forms / multi-source composition.

**Compose parallel**: Compose almost always has a ViewModel (because a Composable has no instance state and must survive configuration changes); SwiftUI's `@State` itself survives across body and survives rotation, so a "VM-less View" is a legitimate and common norm, not laziness.

## 3. Unidirectional Data Flow

- State flows down (by value or `@Binding`), events flow up (a closure callback or calling a method on an `@Observable` object). The View makes no business decisions.
- ❌ Writing `if user.plan == .premium && !user.expired { ... }` in `body` to decide what to show — the business rule has leaked into the View, and switching screens means copying it.
- ✅ The model exposes `var canAccessPremium: Bool`, and the View only asks "show it or not" — one copy of the rule.
- A child View receives "the data to display + event closures," not the whole VM.
  - ❌ `OrderCard(vm: OrderViewModel)` — you can't fake it in `#Preview`, tightly coupled.
  - ✅ `OrderCard(order: OrderUI, onCancel: () -> Void)` — a preview only needs to fake one order.

## 4. body Must Be Cheap and Side-Effect-Free

`body` is a pure function: given state, compute the screen. SwiftUI may call it many times per frame, in an unguaranteed order.

- ❌ Making a network request, writing a file, calling `objectWillChange.send()`, or mutating another `@State` inside `body` or a computed property — it reruns on every recomputation, an loading storm + a potential infinite redraw loop.
- ✅ Put side effects in `.task {}` (fires on appear, bound to View lifecycle, auto-cancelled), `.onChange(of:)`, or a button's `action`.
- ❌ Running an O(n) sort/filter over a large array inside `body` — reruns on every recomputation.
- ✅ Store expensive derived values in an `@Observable` object, computed once when the data changes; or, before a `let sorted = ...`, confirm the call frequency is low.
- **How to tell**: ask "what happens if this line is called 60 times a second?" If it fires a request / spikes CPU / mutates state → not allowed in body.

## 5. NavigationStack: Navigation Is State, Not a Command

**Bind `NavigationStack(path:)` to a path array; navigation = mutating the array, not `isActive` booleans scattered everywhere.**

- ❌ One `@State var showDetail = false` + `.navigationDestination(isPresented:)` per destination — five levels of navigation means five booleans, a deep link (jumping three levels at once) is inexpressible, and back navigation doesn't line up.
- ✅ `@State var path: [Route] = []` (`Route: Hashable` enum), `NavigationStack(path: $path)` + `.navigationDestination(for: Route.self)`; a push is `path.append(.detail(id))`, a deep link is `path = [.a, .b, .c]`, pop-to-root is `path.removeAll()`.
- **How to tell**: navigation state that must be settable in one shot by code (deep link, restoring the last position, clearing on logout) → it must be inspectable, mutable state; an `isPresented` boolean can't do it.
- sheet/fullScreenCover likewise: use `.sheet(item: $selectedItem)` (item is optional state) rather than isolated booleans, so it carries data and is mutually exclusive.

## Common Mistakes

| Mistake | Consequence | Fix |
|---------|-------------|-----|
| Reference type bare in `@State` (no `@Observable`) | Mutating a field doesn't update the UI | Annotate the class `@Observable`, or switch to a value type |
| `@ObservedObject var vm = VM()` (new'd by itself) | State resets to zero on every refresh | Owner uses `@StateObject`/`@State`; don't `new` at the receiver |
| Using `@Binding` to pass read-only data | Needless coupling, can be mutated unexpectedly by the child | If read-only, pass by value `let` |
| Lots of `@State` scattered across one giant View | Hard to test, bloated body | Extract an `@Observable` model or split into child Views |
| Side effects in a `body` computed property | Redraw loop, duplicate requests | Move to `.task`/`.onChange`/action |
