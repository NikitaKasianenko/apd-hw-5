# Agent worklog

Tool used: Codex (coding assistant). This log records the starter check, the initial implementation, and the student's follow-up exercises and reviews.

---

## Entry 1: Understanding HW5 and checking the template

### Tool/agent task

The student shared the HW5 template and asked Codex to help work through it. Codex checked the grading contract and starter build, set up the local copy, and drafted `PLAN.md`.

### Output reviewed

The breakdown mapped each part of the app to a module: the logic of the cart to `CartDomain`, JSON loading to `CatalogData`, and the state that drives the SwiftUI demo to `ShoppingApp`. The checkout exercise adds an injected discount strategy.

### Accepted/rejected/revised decision

The student started with the cart operations and then moved on to catalog loading. The plan keeps the public interfaces from the template and uses the demo to show how the modules connect.

### Verification command/result

`swift test` on the untouched template failed during compilation when `CatalogData` could not resolve `CartDomain`, matching the starter's documented missing dependencies.

### Artifact links

[Assignment contract](TASKS_AND_GRADES.md) · [Implementation plan](PLAN.md)

---

## Entry 2: Initial implementation and preparation for guided exercises

### Tool/agent task

Codex prepared an initial implementation and local checks as a working reference. The student then asked to write alternate implementations of the cart methods one at a time, starting with removal.

### Output reviewed

The implementation covers 11 base declarations and one bonus function. The manifest changes and the seven added tests support these declarations.

| # | Declaration | Behavior |
| --- | --- | --- |
| 1 | `Cart.add(_:)` | Validates the ID, name, and price before mutation. Appends a new line or increments an identical product in place. Rejects conflicting IDs and detects quantity overflow. |
| 2 | `Cart.remove(id:)` | Decrements the line's quantity or removes the final unit. An unknown ID throws `CartError.unknownProduct` and leaves the cart intact. |
| 3 | `Cart.subtotalCents()` | Sums price times quantity in integer cents. Checks overflow when multiplying each line and when adding each line to the subtotal. |
| 4 | `LocalCatalog.init(data:)` | Stores the supplied `Data` for decoding when `load()` is called. |
| 5 | `LocalCatalog.load()` | Decodes a top-level JSON array into `[Product]`, preserves array order, and passes decoding errors to the caller. |
| 6 | `RemoteCatalog.init(fetch:)` | Stores the injected closure that returns `Data` or throws. |
| 7 | `RemoteCatalog.load()` | Calls the closure once per load and passes its data to the local decoder. Transport and decoding errors propagate. |
| 8 | `Shop.init(source:)` | Retains the injected catalog source. The shop starts with `.idle` and an empty cart. |
| 9 | `Shop.reload()` | Sets `.loading` before calling the source once. Publishes `.loaded(products)` on success, including an empty array, or `.failed` on error. The cart is untouched. |
| 10 | `Shop.add(id:)` | Finds the first matching product in the loaded catalog and delegates to `Cart.add(_:)`. Throws `.unknownProduct` if no match is available. |
| 11 | `Shop.remove(id:)` | Delegates to `Cart.remove(id:)` in any catalog state. |
| 12 | `checkoutTotal(cart:strategy:)` (bonus) | Computes the subtotal and propagates overflow. Calls the injected strategy once if the subtotal succeeds, rejects discounts outside `0...subtotal`, and returns the discounted total. |

### Accepted/rejected/revised decision

The student used the working version to compare behavior during the exercises. Entries 3–5 document the student's removal and addition drafts, the subtotal implementation the student integrated, and the catalog walkthrough. The public API stayed the same throughout.

### Verification command/result

`swift package dump-package` matched the required direct dependencies for all three modules and the test target. `swift test` passed all nine tests, including the two starter tests. `swift run ShopDemo` built and opened the macOS window. GitHub CI verification is pending publication to an individual repository.

### Artifact links

[Package manifest](Package.swift) · [Cart domain](Sources/CartDomain/Cart.swift) · [Catalog sources](Sources/CatalogData/Catalog.swift) · [Shop state](Sources/ShoppingApp/Shop.swift) · [Contract tests](Tests/ArchitectureTests/ShoppingContractTests.swift)

---

## Entry 3: Student implementation exercise for cart removal

### Tool/agent task

The student asked for guidance on `Cart.remove(id:)` and wanted to write the method. Codex explained how to find the line by product ID, handle a missing ID, and either remove or replace the line based on its quantity.

### Output reviewed

The student submitted a Swift implementation in chat. It uses `firstIndex(where:)` and `guard let` to find the line, throws `CartError.unknownProduct` for missing IDs, and removes the last item or replaces the line in place with a decremented quantity.

### Accepted/rejected/revised decision

Codex checked the submitted implementation against the public contract. Its behavior matches the existing repository method. The existing formatting was retained and no Swift source change was needed for this exercise.

### Verification command/result

`swift test --filter testCartDecrementsAndReaddedLineGoesLast` passed (1 test, 0 failures). The test covers decrementing, removing the last unit, unknown removal, and re-adding at the end.

### Artifact links

[Cart removal](Sources/CartDomain/Cart.swift#L41) · [Focused contract test](Tests/ArchitectureTests/ShoppingContractTests.swift#L11)

---

## Entry 4: Student implementation exercise for subtotal overflow

### Tool/agent task

The student wrote a subtotal loop, then asked for review. Codex pointed out that ordinary multiplication and addition can overflow and explained Swift's reporting-overflow operations.

### Output reviewed

The student added both overflow checks in a working `subTotal1()` method in `Cart.swift`. The revised loop checks the product before adding it and checks the sum before updating the accumulator.

### Accepted/rejected/revised decision

The student's revised algorithm handles both overflow cases. Codex identified that `subtotalCents()` is the public name required for the submitted implementation. The student then replaced the existing method body with their revision and removed the alternate method.

### Verification command/result

`swift test --filter testSubtotalDetectsLineAndSumOverflow` passed (1 test, 0 failures) for the original entry point. A separate Swift smoke check called the student's `subTotal1()` directly and passed for an empty cart, a 590-cent subtotal, and both overflow cases. After the student integrated the revision as `subtotalCents()`, a full `swift test` run passed all 9 tests.

### Artifact links

[Required subtotal entry point](Sources/CartDomain/Cart.swift#L53) · [Overflow contract test](Tests/ArchitectureTests/ShoppingContractTests.swift#L49)

---

## Entry 5: Adding products and tracing catalog loading

### Tool/agent task

After integrating the subtotal implementation, the student continued with product addition. The student used the assignment rules and Codex's guidance to write a version of the add method and shared it for review. The student then asked for a walkthrough of `LocalCatalog.load()` to understand how products reach the cart in the demo.

### Output reviewed

The student's add draft validates the product before changing the cart. It appends a new line for an unseen ID, checks full product equality for an existing ID, and uses `addingReportingOverflow` before replacing a line. The catalog walkthrough traced how `LocalCatalog` stores `Data`, decodes a top-level `[Product]`, preserves the input order, and passes decoding errors to its caller. Product validation occurs when the cart adds a product.

### Accepted/rejected/revised decision

The review confirmed that the student's add draft follows the same rules as the repository implementation. The draft used a different method name and argument label, so the project kept the published `add(_:)` interface. The student's subtotal revision is integrated into `Cart.swift`. Codex implemented the catalog, shop state, and checkout code described in Entry 2. The catalog walkthrough covered the existing implementation.

### Verification command/result

After the student integrated the subtotal revision, Codex ran `swift test`. All 9 tests passed, including repeated addition, conflicting product IDs, and catalog decoding errors. GitHub CI verification is pending.

### Artifact links

[Cart implementation](Sources/CartDomain/Cart.swift#L26) · [Catalog sources](Sources/CatalogData/Catalog.swift) · [Contract tests](Tests/ArchitectureTests/ShoppingContractTests.swift)
