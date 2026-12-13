# HW5 Modular Shopping Cart — Design

Scope: the base assignment (12 pts) plus the discount-strategy bonus (+4). `TASKS_AND_GRADES.md` is the binding contract: this spec decides *how*, never *what*. Where they disagree, the contract wins.

## Intent

Fill in the stubs of a three-module Swift package (`CartDomain`, `CatalogData`, `ShoppingApp`) and fix its manifest so that the staff grader's hidden XCTest suite passes in every category. Every category is all-or-nothing, so every published rule gets its own student test, and failure paths are checked for "state unchanged" as strictly as success paths.

## Goals

- All five base categories and the bonus pass: module boundaries (3), cart domain (3), data sources (2), presentation state (3), repository evidence (1), discount bonus (4).
- `Package.swift` direct dependencies match the contract table exactly, as reported by `swift package dump-package`.
- `swift test` passes locally and in GitHub Actions on the submission repository at the submitted SHA.
- About 35 student tests, no network, no sleeps, no randomness.

## Non-goals

- UI work in `ShopDemo`: it is not graded and stays as supplied.
- `@Observable` / Combine in `Shop`, async loading, caching, retries, validation beyond `Codable`: all explicitly excluded by the contract or not needed.
- Third-party packages, SwiftLint.

## Anti-goals: fails even if it "works"

- Renaming, removing or changing the signature of any public declaration in the starter.
- Any extra direct dependency on the three graded targets (e.g. `CartDomain` importing `CatalogData`).
- A failed `add` / `remove` that leaves the cart partly changed.
- `RemoteCatalog.load()` calling `fetch` zero or two times, or caching its result between loads.
- `reload()` touching the cart, or calling the source more than once.
- `checkoutTotal` asking the strategy twice, or calling it before the subtotal overflow check.

## Constraints found in the starter

- `swift-tools-version: 5.9`, macOS 13 minimum, so Swift 5 language mode: no strict-concurrency errors for the non-`Sendable` `fetch` closure or the `Shop` class. Local toolchain is Swift 6.4.2; CI is `macos-15` with its default Xcode, which is the confirming run.
- The starter does not build: `CatalogData` and `ShoppingApp` each miss a dependency that their `import` lines need.
- `Cart.lines` is `private(set)`, so tests cannot pre-build a line with a huge quantity. The quantity-increment overflow is implemented but only reachable through ~`Int.max` adds, so it is covered by code reading, not a test. Subtotal overflow is reachable (`priceCents: Int.max`, added twice) and tested.
- The grader replaces the source of `ArchitectureTests` with its own. Student tests placed there could either vanish or clash with staff class names.
- The repository is a GitHub **template**, not a fork: hw-1…4 were forks, this one is "Use this template".

## Approaches

### Where student tests live

| Option | Trade-off |
| --- | --- |
| **A. A new test target `ShoppingTests` depending on the three modules (chosen).** | Untouched by the grader's substitution, no class-name collisions, still run by `swift test` and CI. Adds one `.testTarget` line to the manifest, which the dependency check does not look at. |
| B. Extra files inside `ArchitectureTests` | No manifest change, but the grader's substitution makes their fate unclear, and a staff class with the same name would break the build, which scores zero for every category. |

### Cart storage

| Option | Trade-off |
| --- | --- |
| **A. Just the `lines` array, linear search by ID (chosen).** | `lines` is already the public state and keeps order for free; carts in this app are a handful of lines. Mutating a copy and assigning at the end is not needed because every check runs before the single mutation. |
| B. A `[String: Int]` index next to `lines` | Faster lookup nobody needs, and a second piece of state that can drift from `lines`. |

### `Shop` observation

Keep the starter's plain `final class`. `@Observable` needs macOS 14 while the package targets 13, the UI is not graded, and `ShopDemo` already re-renders through its `revision` counter.

## Design

### `Package.swift`

```swift
.target(name: "CartDomain"),
.target(name: "CatalogData", dependencies: ["CartDomain"]),
.target(name: "ShoppingApp", dependencies: ["CartDomain", "CatalogData"]),
.executableTarget(name: "ShopDemo", dependencies: ["ShoppingApp", "CartDomain", "CatalogData"]),
.testTarget(name: "ArchitectureTests", dependencies: ["CartDomain", "CatalogData", "ShoppingApp"]),
.testTarget(name: "ShoppingTests", dependencies: ["CartDomain", "CatalogData", "ShoppingApp"])
```

### `CartDomain/Cart.swift`

`add(_ product:)`, checks in this order, each throwing before any mutation:

1. `product.id.isEmpty || product.name.isEmpty || product.priceCents < 0` → `.invalidProduct`. Whitespace-only names and zero prices pass.
2. A line with the same `id` exists:
   - its product `!=` the new one (any field differs) → `.invalidProduct`;
   - otherwise `quantity.addingReportingOverflow(1)` overflows → `.overflow`; else replace that line with quantity + 1.
3. No such line → append `CartLine(product:, quantity: 1)`.

`remove(id:)`: no line → `.unknownProduct`; quantity 1 → remove the line; else replace with quantity − 1. A later re-add appends at the end because the line is gone.

`subtotalCents()`: fold over lines with `multipliedReportingOverflow` and `addingReportingOverflow`; any overflow → `.overflow`.

`checkoutTotal(cart:strategy:)` (bonus):

1. `let subtotal = try cart.subtotalCents()`: overflow propagates and the strategy is never asked.
2. `let discount = strategy.discountCents(for: subtotal)`: exactly one call.
3. `discount < 0 || discount > subtotal` → `CheckoutError.invalidDiscount`; else return `subtotal - discount`. A discount equal to the subtotal returns 0.

### `CatalogData/Catalog.swift`

- A file-private `decodeProducts(_ data: Data) throws -> [Product]` using `JSONDecoder().decode([Product].self, from:)`. The synthesized `Codable` keys are exactly `id`, `name`, `priceCents`; decoding errors propagate unchanged.
- `LocalCatalog` stores `data`; `load()` decodes it.
- `RemoteCatalog` stores `fetch`; `load()` is `try decodeProducts(fetch())`: one call per `load()`, transport errors propagate as thrown.

### `ShoppingApp/Shop.swift`

- `private let source: any CatalogSource`, set in `init`.
- `reload()`: `catalogState = .loading`, then one `source.load()`; success → `.loaded(products)` (an empty array included), any error → `.failed`. The cart is never touched.
- `add(id:)`: `guard case .loaded(let products) = catalogState, let product = products.first(where: { $0.id == id }) else { throw CartError.unknownProduct }`, then `try cart.add(product)`.
- `remove(id:)`: `try cart.remove(id:)` in any catalog state.

## Tests

`Tests/ShoppingTests/CartTests.swift`, `CatalogTests.swift`, `ShopTests.swift`, `CheckoutTests.swift`. `PublicTests.swift` stays untouched. Products, IDs, prices and counts are named constants. Failure tests assert both the exact error and `cart.lines` unchanged.

### Cart

1. A new cart is empty, subtotal 0.
2. Two different products → two lines in first-add order, quantity 1 each.
3. The same product twice → one line, quantity 2.
4. Remove decrements; removing the last unit drops the line.
5. Remove of an unknown ID → `.unknownProduct`, cart unchanged.
6. Add A, add B, remove A fully, add A → order B, A.
7. Subtotal = Σ quantity × price across several lines.
8. Empty ID, empty name, negative price → each `.invalidProduct`, cart unchanged.
9. Same ID with a different name, then with a different price → `.invalidProduct`, existing line unchanged.
10. A whitespace-only name and a zero price are accepted.
11. `Int.max` price added twice → `subtotalCents()` throws `.overflow`; two lines whose sum overflows → `.overflow`.

### Catalog

12. `LocalCatalog` decodes a JSON array, keeping order.
13. Malformed JSON, a missing key and a wrong key name each throw `DecodingError`.
14. An empty array decodes to `[]`.
15. `RemoteCatalog`: a counting `fetch`; two `load()` calls → count 2, products decoded.
16. `fetch` throws a test error → the same error comes out of `load()`.
17. `fetch` returns malformed data → `DecodingError`.

### Shop

18. Initial state `.idle`, cart empty.
19. Reload with a stub source → `.loaded(products)`, source called once.
20. A source returning `[]` → `.loaded([])`.
21. Inside `load()`, the stub reads `shop.catalogState` through a weak reference and records `.loading`.
22. A throwing source → `.failed`; `add` then throws `.unknownProduct`.
23. `add` in `.idle` → `.unknownProduct`.
24. Loaded: `add` of a known ID adds to the cart; an unknown ID → `.unknownProduct`, cart unchanged.
25. Duplicate IDs in the catalog → `add` uses the first.
26. Reload after adding (success and failure) → cart unchanged.
27. `remove` works after the catalog failed; unknown remove → `.unknownProduct`.

### Checkout (bonus)

28. A fixed-discount strategy → subtotal − discount.
29. A recording strategy sees the subtotal and is called exactly once.
30. Discount 0 → subtotal; discount equal to subtotal → 0.
31. Negative discount and discount > subtotal → `.invalidDiscount`.
32. Overflowing cart → `.overflow`, strategy call count 0.

## Verification

1. While building: `swift test --filter ShoppingTests` for fast loops.
2. `swift package dump-package` → the three graded targets' `dependencies` match the contract table; the output goes to `artifacts/`.
3. Final: plain `swift test` from a clean `.build`; the summary line goes to `artifacts/swift-test-output.txt`.
4. `swift run ShopDemo` launches once as a smoke check (not graded).
5. The CI run URL and status at the submitted SHA go into `AGENT_WORKLOG.md`. A local pass is not evidence that CI passed.

## Process

- Repository: `Daria-Korotych/apd-hw-5`, public, created from the template with `gh repo create … --template Mat-CauThon/apd-hw-5`, only after the operator approves. The local clone at `Labs/apd-hw-5` keeps `upstream` and gets `origin` pointed at the new repo.
- Work on branch `feat/shopping-cart`, test-first commits per plan task, a PR into the repo's own `main`, review, merge, then submit the repo URL and the 40-character `main` SHA per `SUBMISSION.md`.
- `PLAN.md`, `AGENT_WORKLOG.md` and the PR title/body are drafted, then agreed with the operator before push and PR.
- Conventional Commits, no AI attribution trailers; the tool is disclosed in the worklog.
- Rough time: 1–1.5 hours including tests and CI.

## Left to the builder

- Helper naming and the split of private functions inside each file.
- Test helper types (stub sources, recording strategies) and their file placement within `ShoppingTests`.
- Whether `Cart` mutations replace a `CartLine` in place or rebuild it, as long as order is preserved.
