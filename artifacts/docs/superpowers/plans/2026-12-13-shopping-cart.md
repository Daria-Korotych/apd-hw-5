# HW5 Modular Shopping Cart Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Implement the stubbed `CartDomain`, `CatalogData` and `ShoppingApp` modules plus the discount bonus, and fix `Package.swift`, so every HW5 grading category passes.

**Architecture:** Three SwiftPM library targets with a strict one-way graph (`CartDomain` ← `CatalogData` ← `ShoppingApp`). A value-type `Cart` validates before its single mutation; catalogs share one private JSON decode; `Shop` is a synchronous state machine over an injected `CatalogSource`. Student tests live in a new `ShoppingTests` target, apart from the grader-owned `ArchitectureTests`.

**Tech Stack:** Swift 5.9 tools (Swift 5 mode), SwiftPM, XCTest, Foundation `JSONDecoder`. macOS 13+.

**Spec:** `artifacts/docs/superpowers/specs/2026-12-13-shopping-cart-design.md`

## Global Constraints

- `TASKS_AND_GRADES.md` wins over this plan and the spec.
- Public declarations in `Sources/**` keep their names and signatures; only bodies, stored properties and private helpers are added.
- Direct target dependencies: `CartDomain` none; `CatalogData` = `CartDomain`; `ShoppingApp` = `CartDomain`, `CatalogData`. Nothing else on those three.
- `Tests/ArchitectureTests/PublicTests.swift` and `Sources/ShopDemo/ShopDemo.swift` stay untouched.
- Every meaningful literal in tests is a named constant (`private enum Fixture { … }` per file).
- No network, no sleeps, no randomness in tests.
- Conventional Commits, no AI attribution trailers. Work on branch `feat/shopping-cart`.
- Verification command: `swift test` from the package root.

## Review Focus

1. A second `reload()` whose source now throws, after a successful one → state becomes `.failed`, the old products are dropped, and `add` throws `.unknownProduct` (Task 4, `testFailedReloadAfterSuccessDropsProducts`).
2. The catalog holds a product the cart rejects (negative price; catalogs do no validation) → `shop.add` throws `.invalidProduct`, cart unchanged (Task 4, `testAddOfInvalidCatalogProductThrowsInvalidProduct`).
3. `checkoutTotal` on an empty cart → subtotal 0; discount 0 gives 0, discount 1 throws `.invalidDiscount` (Task 5, `testEmptyCartBoundaries`).
4. Remote data that is valid JSON but a top-level object, not an array → `DecodingError` (Task 3, `testTopLevelObjectFailsToDecode`).
5. A failed add of a conflicting product (same ID, other price) must not bump the existing line's quantity (Task 2, `testConflictingIDThrowsAndKeepsExistingLine`).

---

### Task 0: Repository setup (operator checkpoint)

**Files:** none.

- [ ] **Step 1: Ask the operator** to approve creating public `Daria-Korotych/apd-hw-5` from the template. Stop until they say yes.
- [ ] **Step 2: Create and wire**

```bash
gh repo create Daria-Korotych/apd-hw-5 --public --template Mat-CauThon/apd-hw-5
cd "Labs/apd-hw-5"
git remote add origin https://github.com/Daria-Korotych/apd-hw-5.git
git fetch origin
git switch -c feat/shopping-cart origin/main
```

Expected: `git log --oneline origin/main` shows one template commit; `git status` shows only the untracked `artifacts/docs/` spec and plan.

- [ ] **Step 3:** confirm Actions is enabled: `gh api repos/Daria-Korotych/apd-hw-5/actions/permissions` → `"enabled":true`.

---

### Task 1: Manifest, test target, cart add/remove/order/subtotal

**Files:**
- Modify: `Package.swift` (targets list)
- Modify: `Sources/CartDomain/Cart.swift` (`Cart` bodies)
- Create: `Tests/ShoppingTests/CartTests.swift`

**Interfaces:**
- Produces: `Cart.add(_:) throws`, `Cart.remove(id:) throws`, `Cart.subtotalCents() throws -> Int` with base behaviour; test target `ShoppingTests` importing all three modules.

- [ ] **Step 1: Fix the manifest** to the spec's `Package.swift` block: `CatalogData` → `["CartDomain"]`, `ShoppingApp` → `["CartDomain", "CatalogData"]`, add `.testTarget(name: "ShoppingTests", dependencies: ["CartDomain", "CatalogData", "ShoppingApp"])`.

- [ ] **Step 2: Write failing tests** in `CartTests` (class `CartTests: XCTestCase`, `import CartDomain`):

```swift
private enum Fixture {
    static let apple = Product(id: "apple", name: "Apple", priceCents: 125)
    static let tea = Product(id: "tea", name: "Tea", priceCents: 340)
    static let unknownID = "missing"
}
```

- `testNewCartIsEmpty`: `lines == []`, `subtotalCents() == 0`.
- `testAddsAppendInFirstAdditionOrder`: add apple, tea → `[CartLine(apple, 1), CartLine(tea, 1)]`.
- `testAddingSameProductIncrementsQuantity`: apple ×2 → `[CartLine(apple, 2)]`.
- `testRemoveDecrementsThenDropsLine`: apple ×2, remove → quantity 1; remove → `[]`.
- `testRemoveUnknownThrowsAndKeepsCart`: apple; `XCTAssertThrowsError(try cart.remove(id: Fixture.unknownID))` with `error as? CartError == .unknownProduct`; lines unchanged.
- `testReaddedProductGoesToEnd`: apple, tea, remove apple, add apple → order tea, apple.
- `testSubtotalSumsQuantityTimesPrice`: apple ×2, tea ×1 → `2 * 125 + 340`.

- [ ] **Step 3: Run** `swift test --filter CartTests`. Expected: builds, the new tests FAIL (stubs are no-ops).

- [ ] **Step 4: Implement** `add` (append or increment by matching `id`, no validation yet), `remove(id:)` and `subtotalCents()` with `multipliedReportingOverflow` / `addingReportingOverflow` throwing `.overflow`, per the spec's `Cart` section.

- [ ] **Step 5: Run** `swift test`. Expected: all `CartTests` and both `PublicTests` PASS.

- [ ] **Step 6: Commit** `fix(package): declare missing target dependencies` (Package.swift) and `feat(cart): add, remove and subtotal` (Cart.swift + tests), two commits.

---

### Task 2: Cart validation and overflow

**Files:**
- Modify: `Sources/CartDomain/Cart.swift` (`add`)
- Modify: `Tests/ShoppingTests/CartTests.swift`

**Interfaces:**
- Consumes: Task 1's `Cart`.
- Produces: `add` throwing `.invalidProduct` / `.overflow` with no mutation on failure.

- [ ] **Step 1: Write failing tests** (add to `Fixture`: `emptyID`, `emptyName`, `negativePrice`, `appleRenamed` = apple's id with name "Green apple", `appleRepriced` = apple's id with 999, `whitespaceName` = `Product(id: "space", name: "   ", priceCents: 1)`, `freebie` = price 0, `maxPriced` = price `Int.max`, `nearMaxPriced` = price `Int.max - 1`):

- `testInvalidProductsThrowAndKeepCart`: with apple in the cart, each of emptyID / emptyName / negativePrice → `.invalidProduct`; lines still `[CartLine(apple, 1)]`.
- `testConflictingIDThrowsAndKeepsExistingLine`: apple, then appleRenamed and appleRepriced → `.invalidProduct` each; lines `[CartLine(apple, 1)]`.
- `testWhitespaceNameAndZeroPriceAreAccepted`: both add; two lines.
- `testSubtotalOverflowThrows`: maxPriced ×2 → `subtotalCents()` throws `.overflow`; separately maxPriced + nearMaxPriced (two lines) → `.overflow`.

- [ ] **Step 2: Run** `swift test --filter CartTests`. Expected: the validation tests FAIL.

- [ ] **Step 3: Implement** the spec's three-step check order in `add`; quantity increment via `addingReportingOverflow(1)` → `.overflow`.

- [ ] **Step 4: Run** `swift test`. Expected: all PASS.

- [ ] **Step 5: Commit** `feat(cart): validate products and guard overflow`.

---

### Task 3: Local and remote catalogs

**Files:**
- Modify: `Sources/CatalogData/Catalog.swift`
- Create: `Tests/ShoppingTests/CatalogTests.swift`

**Interfaces:**
- Consumes: `Product` (Codable).
- Produces: `LocalCatalog(data:).load()`, `RemoteCatalog(fetch:).load()`, both `throws -> [Product]`.

- [ ] **Step 1: Write failing tests** (`Fixture`: `validJSON` = `[{"id":"apple","name":"Apple","priceCents":125},{"id":"tea","name":"Tea","priceCents":340}]` and its expected `[apple, tea]`; `malformedJSON` = `[{"id":`; `missingKeyJSON` lacks `priceCents`; `wrongKeyJSON` uses `price`; `emptyArrayJSON` = `[]`; `objectJSON` = `{"id":"apple","name":"Apple","priceCents":125}`; `struct TransportError: Error, Equatable {}`):

- `testLocalDecodesInOrder`: `== [apple, tea]`.
- `testLocalDecodingFailuresPropagate`: malformed, missingKey, wrongKey → each `error is DecodingError`.
- `testLocalEmptyArray`: `== []`.
- `testRemoteCallsFetchOncePerLoad`: counter box captured by `fetch`; `load()` twice → counter 2, each result `[apple, tea]`.
- `testRemoteTransportErrorPropagates`: `fetch` throws `TransportError()` → `error as? TransportError == TransportError()`.
- `testRemoteDecodingErrorPropagates`: `fetch` returns malformed → `DecodingError`.
- `testTopLevelObjectFailsToDecode`: remote returning `objectJSON` → `DecodingError`.

- [ ] **Step 2: Run** `swift test --filter CatalogTests`. Expected: FAIL (stubs return `[]`).

- [ ] **Step 3: Implement** a file-private `decodeProducts(_ data: Data) throws -> [Product]`; `LocalCatalog` stores `private let data: Data`; `RemoteCatalog` stores `private let fetch: () throws -> Data` and returns `try decodeProducts(fetch())`.

- [ ] **Step 4: Run** `swift test`. Expected: all PASS.

- [ ] **Step 5: Commit** `feat(catalog): decode local and remote product lists`.

---

### Task 4: Shop presentation state

**Files:**
- Modify: `Sources/ShoppingApp/Shop.swift`
- Create: `Tests/ShoppingTests/ShopTests.swift`

**Interfaces:**
- Consumes: `CatalogSource`, `Cart`, `CartError`.
- Produces: `Shop.reload()`, `Shop.add(id:) throws`, `Shop.remove(id:) throws`.

- [ ] **Step 1: Write failing tests.** Test doubles in the file: `final class StubSource: CatalogSource` with `var result: Result<[Product], Error>`, `private(set) var loadCount`, `weak var shop: Shop?`, `private(set) var stateSeenDuringLoad: CatalogState?` (recorded from `shop?.catalogState` inside `load()`). `Fixture`: apple, tea, `appleDuplicate` = apple's id with name "Second apple", `negativePriced` = id "bad", price −1, `struct LoadError: Error {}`.

- `testInitialStateIsIdleWithEmptyCart`.
- `testReloadLoadsProductsCallingSourceOnce`: → `.loaded([apple, tea])`, `loadCount == 1`.
- `testReloadWithEmptyCatalogIsLoaded`: → `.loaded([])`.
- `testLoadingIsObservableInsideSource`: `stateSeenDuringLoad == .loading`.
- `testFailingSourceSetsFailedAndAddThrows`: → `.failed`; `add(id: apple.id)` → `.unknownProduct`.
- `testAddWhileIdleThrowsUnknownProduct`.
- `testAddKnownIDUpdatesCartAndUnknownThrows`: loaded; add apple → `[CartLine(apple, 1)]`; add "missing" → `.unknownProduct`, lines unchanged.
- `testAddUsesFirstProductWithID`: catalog `[apple, appleDuplicate]` → line product is `apple`.
- `testReloadNeverTouchesCart`: add apple; reload success, then switch result to failure and reload → lines `[CartLine(apple, 1)]` both times.
- `testFailedReloadAfterSuccessDropsProducts`: success, then failure → `.failed`, add apple → `.unknownProduct`.
- `testRemoveWorksInAnyCatalogState`: add apple while loaded; switch to failure, reload; `remove(id: apple.id)` → lines `[]`; remove "missing" → `.unknownProduct`.
- `testAddOfInvalidCatalogProductThrowsInvalidProduct`: catalog `[negativePriced]` → `.invalidProduct`, cart empty.

- [ ] **Step 2: Run** `swift test --filter ShopTests`. Expected: FAIL.

- [ ] **Step 3: Implement** per the spec's `Shop` section: `private let source: any CatalogSource`; `reload` sets `.loading` before the single `source.load()`; `add` guards on `case .loaded` + `first(where:)`; `remove` delegates.

- [ ] **Step 4: Run** `swift test`. Expected: all PASS.

- [ ] **Step 5: Commit** `feat(shop): load catalog and route cart actions`.

---

### Task 5: Discount strategy bonus

**Files:**
- Modify: `Sources/CartDomain/Cart.swift` (`checkoutTotal`)
- Create: `Tests/ShoppingTests/CheckoutTests.swift`

**Interfaces:**
- Consumes: `Cart.subtotalCents()`, `DiscountStrategy`.
- Produces: `checkoutTotal(cart:strategy:) throws -> Int`.

- [ ] **Step 1: Write failing tests.** Double: `final class RecordingStrategy: DiscountStrategy` with `let discount: Int`, `private(set) var receivedSubtotals: [Int]`. `Fixture`: apple ×2 (subtotal 250), `discount` = 50, `excessiveDiscount` = 251, `negativeDiscount` = −1, `maxPriced`.

- `testSubtractsDiscount`: → 200.
- `testStrategyAskedOnceWithSubtotal`: `receivedSubtotals == [250]`.
- `testZeroAndFullDiscount`: 0 → 250; 250 → 0.
- `testInvalidDiscountsThrow`: negative and excessive → `CheckoutError.invalidDiscount`.
- `testEmptyCartBoundaries`: empty cart, discount 0 → 0; discount 1 → `.invalidDiscount`.
- `testCartOverflowPropagatesWithoutAskingStrategy`: maxPriced ×2 → `CartError.overflow`, `receivedSubtotals == []`.

- [ ] **Step 2: Run** `swift test --filter CheckoutTests`. Expected: FAIL.

- [ ] **Step 3: Implement** the spec's three steps for `checkoutTotal`.

- [ ] **Step 4: Run** `swift test`. Expected: all PASS.

- [ ] **Step 5: Commit** `feat(cart): apply injected discount strategy at checkout`.

---

### Task 6: Verification evidence and docs (operator checkpoint)

**Files:**
- Create: `artifacts/swift-test-output.txt`, `artifacts/dump-package.json`
- Modify: `PLAN.md`, `AGENT_WORKLOG.md`

- [ ] **Step 1:** `rm -rf .build && swift test 2>&1 | tail -5 > artifacts/swift-test-output.txt`. Expected: `Executed N tests, with 0 failures` (N ≈ 38: 36 student + 2 public).
- [ ] **Step 2:** `swift package dump-package > artifacts/dump-package.json`; check with `jq '.targets[] | {name, deps: [.dependencies[].byName[0]]}'` that the three graded targets match the contract table.
- [ ] **Step 3:** `swift run ShopDemo` launches (window appears; close it). Smoke only.
- [ ] **Step 4:** Draft `PLAN.md` (scope, module responsibilities, milestones = Tasks 1–5, acceptance checks) and `AGENT_WORKLOG.md` (tools, prompts, decisions, verification). **Show the drafts and the PR title/body to the operator; stop until approved.**
- [ ] **Step 5:** Commit `docs: record plan, agent worklog and verification`, push `feat/shopping-cart`, open the PR into `main`, wait for CI green, request review, merge.
- [ ] **Step 6:** Record the CI run URL in `AGENT_WORKLOG.md` (follow-up PR if needed), then give the operator the two `SUBMISSION.md` lines with `git rev-parse origin/main`.
