# HW5 Modular Shopping Cart Plan

## Scope

Base assignment (12 points) and the discount bonus (4 points). `ShopDemo` UI is not changed, because it is not graded.

## Modules

- `CartDomain`, no dependencies: `Product`, `Cart`, `checkoutTotal`. The cart checks a product before it changes anything, so a failed add or remove leaves the cart the same. Overflow is checked when quantity grows and when the subtotal is counted.
- `CatalogData`, depends on `CartDomain`: `LocalCatalog` and `RemoteCatalog` use one private JSON decode. Remote calls `fetch` once for every `load()`. No validation, cache or retries.
- `ShoppingApp`, depends on `CartDomain` and `CatalogData`: `Shop` sets `.loading`, calls the source once, then `.loaded` or `.failed`. `add` works only with a product from the loaded list; `remove` always goes to the cart.
- My tests are in a separate `ShoppingTests` target, because the grader replaces the `ArchitectureTests` source with its own.

## Milestones

- [x] `Package.swift` dependencies and the test target
- [x] Cart: add, remove, order, subtotal
- [x] Cart: product validation and overflow
- [x] Local and remote catalogs
- [x] Shop state
- [x] Bonus: discount strategy
- [x] Final review and fixes
- [ ] CI on the pull request

## Acceptance checks

- `swift package dump-package`: `CartDomain` none, `CatalogData` → `CartDomain`, `ShoppingApp` → `CartDomain`, `CatalogData`.
- Every rule in `TASKS_AND_GRADES.md` has a test: 36 in `ShoppingTests`, plus the 2 starter tests.
- `swift test` passes in debug and in release, and in CI on the submitted commit.
