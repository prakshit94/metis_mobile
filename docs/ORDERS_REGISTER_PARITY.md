# Orders register: web/app audit and parity

Reference: `/admin/orders?status=pending,unfulfillable,pending_confirmation,confirmed,processing,ready_to_ship&date=30d&from_date=2026-11-10&to_date=2026-12-10&limit=25&page=1&sort_field=id&sort_direction=desc`.

The new app register uses the same six initial statuses, rolling 30-day date boundaries, 25 rows per page and descending order ID. The supplied calendar dates are not hardcoded into future app sessions; custom dates can reproduce a fixed historic interval. The available browser session was at the backend login screen, so the audit used the actual Laravel view, JavaScript, API/controller contracts and services rather than claiming authenticated visual acceptance.

## Scope and sources

Audited the workflows reachable from the web Orders register: `resources/views/orders/index.blade.php`, its `partials/modals.blade.php`, `resources/js/components/orders.js`, `OrderController`, the relevant order/return/invoice models and controllers, `RecordVisibility`, `EnsureRecordVisibility`, `OrderAttribution`, and the inventory/invoice lifecycle service boundaries. This is not a claim that every ERP module or every external shipping provider has been certified.

The app implementation is separated into register state/navigation (`screens/orders_screen.dart`), read-only filtering/action eligibility (`order_register_policy.dart`), filter and multi-selection pages, action forms, order detail presentation, native analytics, and CSV import preview. Backend transitions and financial effects are never reproduced in Dart.

## Feature map

| Web workflow | Native implementation / authoritative contract |
| --- | --- |
| Register/search | Debounced server search across order number, customer/business, phone and tracking; stale responses ignored |
| Status selection | Multi-select from `allowed_filter_statuses`; explicit `__no_status_selected__` for empty selection |
| Payment filters | Paid, unpaid, partially paid/refunded, refunded, cancelled and no invoice; uses completed payments/refunds through existing invoice scopes |
| Order dates | Today, yesterday, 7/30 days, this/previous month, this year, all dates and custom boundaries |
| Dispatch dates | Independent shipment `shipped_at` range; does not replace the order-date interval |
| Advanced filters | Products, warehouse, carrier, fulfillment and cascading state/district/taluka/village; geographic descendants reset when a parent changes |
| Sorting/paging | ID, number, amount, date or status; ascending/descending; page size; server paginator metadata, including short non-final pages |
| Analytics | Filtered counts/values and clickable status distribution; interactive native seven-day orders/order-value chart and exact day values |
| Warehouse operations | Local warehouse visibility selector, per-status counts/values and delivered/matching-order rate |
| Row details | Customer and business contacts, relative contacts, office, warehouse, attribution, date, amount, payment/lifecycle badges, products and shipment/follow-up information |
| Full order | Fresh `/orders/{id}`, complete shipping/billing geography, product images/SKUs/quantities/prices/discounts/GST, wallet/cashback, invoice/payment details, logistics/events, service providers, status history and returns |
| New order | Existing customer search/profile/order-entry flow; no new duplicate checkout implementation |
| Edit order | Existing order workspace with actual customer/order IDs, server edit options and quote guards |
| Confirm/schedule | Fresh stock classification, product/pricing and delivery review, notes, database reschedule reason and date/time; `/orders/{id}/confirm` |
| Process | Confirmation then `/orders/{id}/processing` |
| Ready to ship | Only active available services mapped to the delivery village, in priority order; providers from the same backend map; optional tracking; `/orders/{id}/ship` |
| Tracking references | Manual reference generation for non-India-Post carriers; India Post retains its existing blank-tracking auto-booking path |
| Edit shipment | Fresh shipment ID and current details; PATCH `/shipping/shipments/{id}`, gated by `shipping-edit` |
| Dispatch | `/orders/{id}/dispatch`; existing carrier/tracking and stock validation retained |
| Deliver/schedule | Delivered-by/notes or follow-up reason/date/time; `/orders/{id}/deliver` |
| Cancellation | Database cancellation reason plus notes; same pre-fulfillment display states and `/orders/{id}/cancel` |
| Item return request | Grouped product quantities and database reason; POST `/returns` with `order_id`, `items[].product_id`, `items[].requested_qty`; never calls direct inventory-restocking `/orders/{id}/return` |
| Revert status | Only the previous lifecycle state, including the newest eligible status log for a pending return; `/orders/{id}/revert-status` |
| Documents | Authenticated invoice/COD bytes, generation then download, receipt details, and supported India Post label URL. JSON/HTML errors are not saved as PDF files |
| Bulk status | Existing `/orders/bulk-status`, target-specific permissions, eligible selections and skipped-row count shown before confirmation; top-priority service assignment stays server-side |
| Bulk return request | `/orders/bulk-return`; whole-order request with reason/notes, separate from direct return CSV import |
| Bulk documents | `/orders/bulk-print` and invoice generation; PHP-compatible array query encoding for IDs |
| CSV export | Full current filter query or explicit selected IDs; bearer-authenticated download and native/browser save workflow |
| Delivery/return CSV | Both order-number and tracking-ID templates; exact file retained for preview/commit; every preview row and error remains inspectable; lazy mobile list; no commit without explicit confirmation |
| Failure/partial result | Server validation messages shown; successful/skipped/error summaries retained; no fabricated all-success message or unconfirmed follow-up request |

Selection is explicitly scoped to the currently visible page and cleared on reload/filter/page changes, so a bulk action cannot silently include hidden stale IDs. Backend authorization and fresh-state validation remain authoritative even after a client-side eligibility check.

## Core lifecycle rules retained

- Confirmation reserves stock through `InventoryService`; processing uses the existing order service. The app does not adjust quantities or reservations locally.
- Ready-to-ship retains carrier/provider association, village service availability and the existing India Post booking behavior. Dispatch validates carrier and India Post tracking, generates the existing invoice when needed and applies the established inventory movement.
- Delivery uses the existing service's in-transit, reward and cashback behavior. Scheduling records the follow-up/attempt without pretending the delivery completed.
- Cancellation/reversion continue through the existing inventory transactions. The app does not patch a raw order status to bypass releases, movement reversal, shipment cleanup or reward reversal.
- Manual returns are requests for eligible item quantities. Remaining sold quantity, repeated product IDs and previously requested quantities are validated by the return controller. The separate web return-CSV workflow directly marks eligible orders returned through its existing inventory return logic; the app uses that same importer rather than treating it as an item RMA.
- Invoices, completed payment totals and refunds remain server-authoritative. Returned goods alone do not imply that money was refunded. Chart amounts are labelled order value because they sum booked net amounts, not cash collected.
- `lifecycle_status` and `status_label` are presentation authorities. Unfulfillable, delivery-attempted and return-requested/returned overlays must not be treated as arbitrary writable raw status values.
- Dedicated return QC/finance, payment/refund administration and other ERP directories are separate pages, not new unaudited modules hidden inside this register. Their service behavior was not rewritten.

## Defects corrected

1. Previous app return/cancel visibility and direct-return calls differed from the web workflow. Eligibility now follows lifecycle and effective permissions; manual returns create requests rather than immediately restocking inventory.
2. Previous app pagination guessed from row count and could stop early. It now follows `current_page`, `last_page` and `total`.
3. Filter option/reason lists were only embedded in web HTML. `/orders?include_options=1` now adds the same products, scoped warehouses and active reasons. Existing JSON requests remain lightweight; the flag does not fragment aggregate caches.
4. Detail reads lacked register stock classification and could display stale invoice status. They now reuse the existing read-only stock and completed-payment classifiers; stored invoice state and stock are not rewritten by viewing.
5. List and CSV status/date/payment filtering had drifted. They now share the existing register status/payment/preset helpers; web export also forwards payment, dispatch and date presets and preserves empty status selection.
6. Seven-day trends lacked the register's full creator/status scope. They now use `RecordVisibility` as well. Cached aggregates include the role/permission/LOB scope fingerprint, preventing broader cached totals from surviving narrower permissions.
7. Bulk PDF array query encoding was incompatible with PHP input arrays. The file transport explicitly uses compatible list encoding and reports server errors instead of saving them as documents.
8. Narrow pagination overflow and indeterminate progress behind confirmation dialogs were corrected. CSV previews render lazily instead of constructing every row at once.

No live customer/order/payment records were created, fulfilled, cancelled or returned for this audit. Query fixtures used a private socket-only disposable MySQL instance. Automated transport/widget fixtures never book a real carrier shipment.

## Verification commands

Completed verification:

- Full app suite: 96 tests passed, including the existing order-entry, SKU, call-navigation, authentication and background-tracking checks.
- Final Orders-specific suite: all 24 tests passed against the delivered source, including three additional warehouse/confirmation/bulk-result checks (99 distinct app tests across these runs).
- Actual database queries: 17 register/export/detail/access-cache checks passed in disposable MySQL; the existing CSV/lifecycle suite passed all 33 checks.
- Web export, quote, loading and UI JavaScript regressions passed. PHP controller syntax validation passed.
- Final Flutter analysis reported no issues. Final Flutter browser build and backend Vite asset build succeeded.
- Fixture phone renders were inspected, and layout checks covered 320, 390 and 1280px. These are fixture/layout checks, not an authenticated production acceptance run.
- Local app preview returned HTTP 200. The disposable schema/server and temporary render harness were removed; the application database was not used for test writes.

App:

```sh
flutter analyze --no-pub
flutter test --no-pub --concurrency=1 --timeout=2m
flutter build web --debug --no-pub --no-wasm-dry-run
```

Backend (disposable MySQL only):

```sh
METIS_TEST_MYSQL_SOCKET=/path/to/disposable/mysql.sock php tests/regression/order_register_parity.php
METIS_TEST_MYSQL_SOCKET=/path/to/disposable/mysql.sock php tests/regression/order_status_imports.php
node tests/regression/order_register_export.mjs
node tests/regression/order_quote.mjs
node tests/regression/order_create_loading.mjs
node tests/regression/order_create_ui.mjs
```

Physical Android/iOS save/share behavior, real role-specific authenticated browsing, India Post booking/labels, printer integration and production stock/payment acceptance still require deployment/device checks. A browser build and fixture tests do not establish that external operations have executed successfully.
