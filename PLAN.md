# Plan

Implement the base contract and the discount-strategy bonus. Keep the existing public interfaces and use the supplied `ShopDemo` to exercise the modules.

1. Fix the package dependency graph. `CartDomain` is independent, `CatalogData` imports `CartDomain`, and `ShoppingApp` imports both. Confirm the direct dependencies with `swift package dump-package`.
2. Implement `Cart` using its ordered array of lines. Validate before writing, use reporting-overflow arithmetic for quantity and subtotal, and keep the line order stable when updating an existing item.
3. Give both catalog sources the same decoding path. `RemoteCatalog` calls the injected fetch closure once per load, then uses the local decoder. Transport and decoding failures propagate.
4. Have `Shop` publish `.loading` before calling the injected source, then publish `.loaded` or `.failed`. Keep the cart independent of reloads and delegate cart mutations to `Cart`.
5. Implement checkout by computing the subtotal, calling the injected strategy once, and rejecting discounts outside `0...subtotal`.
6. Run `swift test` with coverage for ordering, unchanged state on errors, both forms of subtotal overflow, source failures, observable loading, and checkout. Launch `swift run ShopDemo` on macOS for a smoke check.
