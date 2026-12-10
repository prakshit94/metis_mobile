# Screen and backend coverage audit

Static audit of the current main application, screen import graph, API methods and matching backend routes/controllers. This is a coverage record, not a claim of complete ERP feature parity or native-device certification.

## Screen inventory

| Screen source | Main application import graph |
| --- | --- |
| `lib/features/auth/two_factor_screen.dart` | Connected |
| `lib/features/enterprise/enterprise_screen.dart` | Connected |
| `lib/features/tracking/start_trip_screen.dart` | Connected |
| `lib/features/tracking/tracking_screen.dart` | Connected |
| `lib/features/tracking/trip_logs_screen.dart` | Connected |
| `lib/route/screen_export.dart` | Legacy template / not imported by main |
| `lib/screens/address/views/addresses_screen.dart` | Legacy template / not imported by main |
| `lib/screens/auth/views/login_screen.dart` | Legacy template / not imported by main |
| `lib/screens/auth/views/password_recovery_screen.dart` | Legacy template / not imported by main |
| `lib/screens/auth/views/signup_screen.dart` | Legacy template / not imported by main |
| `lib/screens/bookmark/views/bookmark_screen.dart` | Legacy template / not imported by main |
| `lib/screens/cart_screen.dart` | Connected |
| `lib/screens/catalog_screen.dart` | Connected |
| `lib/screens/checkout/views/cart_screen.dart` | Legacy template / not imported by main |
| `lib/screens/customers_screen.dart` | Connected |
| `lib/screens/discover/views/discover_screen.dart` | Legacy template / not imported by main |
| `lib/screens/home/views/home_screen.dart` | Legacy template / not imported by main |
| `lib/screens/home_screen.dart` | Connected |
| `lib/screens/kids/views/kids_screen.dart` | Legacy template / not imported by main |
| `lib/screens/login_screen.dart` | Connected |
| `lib/screens/notification/view/enable_notification_screen.dart` | Legacy template / not imported by main |
| `lib/screens/notification/view/no_notification_screen.dart` | Legacy template / not imported by main |
| `lib/screens/notification/view/notification_ontions_screen.dart` | Legacy template / not imported by main |
| `lib/screens/notification/view/notificatios_screen.dart` | Legacy template / not imported by main |
| `lib/screens/on_sale/views/on_sale_screen.dart` | Legacy template / not imported by main |
| `lib/screens/order/views/orders_screen.dart` | Legacy template / not imported by main |
| `lib/screens/order_review_screen.dart` | Connected |
| `lib/screens/orders_screen.dart` | Connected |
| `lib/screens/preferences/views/preferences_screen.dart` | Legacy template / not imported by main |
| `lib/screens/product/views/added_to_cart_message_screen.dart` | Legacy template / not imported by main |
| `lib/screens/product/views/location_permission_store_availability_screen.dart` | Legacy template / not imported by main |
| `lib/screens/product/views/product_buy_now_screen.dart` | Legacy template / not imported by main |
| `lib/screens/product/views/product_details_screen.dart` | Legacy template / not imported by main |
| `lib/screens/product/views/product_returns_screen.dart` | Legacy template / not imported by main |
| `lib/screens/product/views/size_guide_screen.dart` | Legacy template / not imported by main |
| `lib/screens/profile/views/profile_screen.dart` | Legacy template / not imported by main |
| `lib/screens/profile_screen.dart` | Connected |
| `lib/screens/reviews/view/product_reviews_screen.dart` | Legacy template / not imported by main |
| `lib/screens/search/views/search_screen.dart` | Legacy template / not imported by main |
| `lib/screens/user_info/views/user_info_screen.dart` | Legacy template / not imported by main |
| `lib/screens/wallet/views/empty_wallet_screen.dart` | Legacy template / not imported by main |
| `lib/screens/wallet/views/wallet_screen.dart` | Legacy template / not imported by main |

## Implemented work in this pass

- Added shared workspace bounds to catalog, orders, customers, cart, profile, login and order review/success screens; retained their existing form fields and mutations.
- Added adaptive desktop side navigation while preserving phone bottom navigation and tab indices.
- Added catalog/order workspace headings and adaptive product column widths; the previous fixed two-column grid produced oversized browser cards.
- Standardized rail, table, expansion and progress visuals through AppTheme.
- Connected permission-aware Inventory, Analytics and Procurement destinations in Home and the drawer.
- Inventory: paginated stock register, submitted search, stock-level filters, aggregate statistics, expandable product/warehouse quantities.
- Analytics: reporting period selection, backend KPI values, sales/purchase/state comparisons and expandable report tables.
- Procurement: paginated search/status filters, purchase-order and line-item details, authorized approve/reject with confirmation and required rejection reason.
- Two-step login: challenge recognition, authenticator/email enrollment, code/recovery-code verification, email resend and one-time recovery-code display. Challenge secrets remain in memory.
- Corrected invented fallback inventory of 999 units and preserved backend image storage paths using the configured server origin.
- Corrected masked dashboard failures, order-load error/empty-state confusion, stale order responses, and protected-route cleanup after logout/expiration.
- Effective capability serialization supplements named permissions for computed backend gates; it does not assign permissions or change access rules.

## Workflow coverage and explicit gaps

| Workflow | Current mobile coverage | Still requires implementation or acceptance testing |
| --- | --- | --- |
| Dashboard | Backend metrics, recent/scheduled orders, operational shortcuts, refresh and failure state | Role-specific live-backend acceptance |
| Catalog / sales cart | Product search/filter, customer selection, cart, addresses, warehouse and server quote/order review | Full physical-device checkout matrix; test backend responses across roles |
| Customers | Search, details, create/edit, addresses and catalog handoff retained | Long-form accessibility and keyboard/device acceptance |
| Orders | Search/status, pagination, existing lifecycle actions, clear errors | Advanced imports, invoice/label downloads, shipment/return workflows are not fully represented |
| Profile | Authenticated employee/contact/personal data and logout; bounded readable layout | Profile editing and native account-security management |
| Authentication | Password/session restoration and native two-step challenge/enrollment | Real email delivery, authenticator and recovery acceptance testing |
| Field operations | Trip register/start/end/review, map, logs/photos, local sync/retention | Native capture acceptance; customer selection/visit editing, additional evidence uploads, option/map administration |
| Inventory | Stock visibility and statistics | Stock edits, transfers, adjustment approvals, warehouse management |
| Analytics | Backend reporting periods, KPIs, comparisons and report tables | Exports/custom date range, advanced chart interactions |
| Procurement | Register/details and approve/reject | Creation, goods receipts, payments, invoices, delete/restore and PDF export |
| Other backend modules | Backend routes were inventoried | Payments, credit notes, targets, reports, suppliers, shipping, HR/attendance/leaves, files, chat and administration are not complete native modules |

## Limits

Legacy template screens remain outside the main application; they were not silently connected as working features. They still contain sample commerce content and should be retired or replaced before reuse. Backend endpoints remain authoritative for authorization, validation, calculations and state transitions. A working API endpoint alone does not make every corresponding ERP workflow complete in the mobile UI.

Android compilation remains blocked by the missing Android SDK, and iOS needs a macOS/Xcode/device acceptance run. Google Maps origin restrictions and real GPS/background behavior require deployment/device checks.

## Verification record

The browser/phone render matrix covers catalog list and grid, cart empty state, customer search, order register, profile, inventory, analytics and procurement using representative fixture data. It detected and led to correction of a 24-pixel catalog quantity-control overflow. This does not replace live-backend role testing or keyboard/accessibility/device acceptance. Backend regression passed 13 checks for independent login channels and effective capability serialization.
