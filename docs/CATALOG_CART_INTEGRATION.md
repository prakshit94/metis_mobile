# Catalog and Cart integration

## What each screen does

- **Catalog:** browse/search products, filter by category and availability, switch list/grid views and choose quantities. Customer selection is optional while building the draft. Available is selected initially; All Stock has been removed. Out of Stock is a browsing filter and does not allow adding unavailable units.
- **Cart:** hold the session's selected customer/products/quantities, choose a saved or new delivery address and an active warehouse, and inspect an estimated total. Add products opens Catalog; root-tab navigation no longer pops an unrelated page.
- **Create Order:** finish the order using the same workspace as Dashboard/customer search. It supports separate shipping/billing, address management, offers, coupons, wallet, future scheduling, authoritative review and final submission. Successful placement opens Record Customer Call; a successfully saved call returns Home.

The previous Cart checkout directly used a separate, smaller review screen and bypassed several Create Order capabilities. Cart now transfers its customer, quantities, warehouse and shipping/billing selections to the canonical order workspace instead. No second placement request is made by Cart. Cart clears only after server-acknowledged placement; failure or leaving an unsubmitted workspace preserves the original cart draft.

## Backend alignment

Catalog requests all pages of the existing authenticated `/products-search-api`, using `exclude_future_orders=1` like Create Order. This shares the backend's sales eligibility and stock calculation. Product-only viewers receiving 403 on the order-specific endpoint retain their existing `/products` read access; order submission permissions remain enforced by Laravel.

Category and brand labels handle both sales-search and product-management response shapes. Category selection uses backend IDs rather than names, keeping identically named categories distinct. Disabled SKUs and draft products are excluded from the visible catalog. The shared Cart provider caps additions/quantity changes to backend `available_stock`, including warehouse-configured overselling represented in that value. Both views disable further additions at that capacity.

Catalog totals remain estimates across the user's accessible stock scope. The chosen warehouse is authoritative: Create Order re-fetches every transferred product by ID, checks warehouse SKU availability, adjusts/removes quantities against current warehouse stock, then requests the backend quote. The normal quote hash, wallet validation, promotions and submission logic are unchanged. Backend errors preserve the draft and are displayed for retry.

The additive cart-draft arguments on OrderEntryScreen apply only to new orders; existing order-edit hydration remains unchanged. Original cart billing defaults to the selected shipping address and can be changed to separate billing in Create Order.

Mobile fixes wrap category/brand/SKU metadata, make quantity controls fit their containers, and allow shipping/totals rows to wrap. A removed saved address or category no longer leaves an invalid dropdown selection. Warehouse read fallback can use the selected customer's order-create options for order-entry roles lacking inventory-management permission.

## Validation

Checks cover sales-catalog pagination and permissions, category/brand decoding, disabled SKU and quantity limits, list/grid views, cart-to-review selection transfer, a single successful placement and call window, failed-placement draft retention, and root Catalog navigation. Existing order-entry, stock policy, pricing/API and call-navigation tests also run. No live orders, customers, inventory or payments are modified by these fixture tests.

Final validation: static analysis clean, all 121 app tests passed, the seven Catalog/Cart integration checks passed against the final category-ID implementation, and the production web build passed. Bundle freshness was checked against every Dart source.
