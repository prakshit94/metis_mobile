# Sales product and warehouse stock parity

This audit covers product eligibility in web Create Order, the shared order-search API, Flutter Create Order and the app catalogue's global SKU exclusion.

## Corrections

| Finding | Correction |
| --- | --- |
| App displayed raw API rows, including warehouse-disabled SKUs | Shared app policy checks product SKU and selected-warehouse override, then applies stock filtering to the backend's available capacity |
| Warehouse-disabled SKUs occupied search pages and totals | Shared search excludes explicit warehouse disables before pagination; timestamp ties use product ID for stable paging |
| Overselling flags could classify zero/exhausted capacity as Available | Selected-warehouse search uses the existing effective allowance calculation, respecting explicit false and zero overrides |
| Warehouse switching retained cached eligibility and quantities | Web removes missing fresh records; app refreshes selected IDs independently of page/search/category, removes unavailable lines and clamps quantity limits |
| App additions and typed quantities lacked web stock limits | Plus buttons and manual quantities share the web-equivalent stock/overselling limits; new orders refresh selected stock before quoting |
| Legacy app catalogue could show globally disabled SKUs | Catalogue excludes products whose SKU is disabled |

Physical stock, reservations and pending quantities stay separate from overselling allowance. Same-warehouse existing-order quantity credit follows the web behavior; changing warehouse does not carry that credit across. Historical order lines remain under the backend's existing update rules.

The web's overselling fallback applies only when overselling is enabled; explicit warehouse zero allowances remain zero. Stock labels show physical remaining stock and overselling separately. Search/category/warehouse permissions, pricing, promotions, wallet calculations, and expected-quote guards retain their existing backend authority.

## Verification

Completed verification: all 62 Flutter tests passed; Flutter analysis reported no issues. All 11 database eligibility checks and the web product, quote, loading and UI regression checks passed. Database checks used an isolated disposable MySQL server.

The Flutter web debug build completed successfully. The local browser preview responds at http://127.0.0.1:8081/.

- App policy tests cover SKU inheritance, product/warehouse disables, availability classification, reservations, pending quantities, overselling overrides, negative stock and existing-order quantity credit.
- Widget checks cover hidden disabled rows, exhausted capacity, disabled add controls, and cart cleanup after warehouse changes.
- Backend regression uses a disposable MySQL schema with rolled-back fixtures and checks SKU filtering before pagination, cross-warehouse isolation, ID refresh, overselling and low-stock classification.
- Extracted web JavaScript regressions check the same filtering/cart rules; existing order quote, loading and UI checks also run.

Backend commands (from the backend checkout, using a disposable server):

```sh
METIS_TEST_MYSQL_SOCKET=/path/to/disposable/mysql.sock php tests/regression/order_product_eligibility.php
node tests/regression/order_product_eligibility.mjs
node tests/regression/order_quote.mjs
node tests/regression/order_create_loading.mjs
node tests/regression/order_create_ui.mjs
```
