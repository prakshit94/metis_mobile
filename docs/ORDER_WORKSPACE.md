# Dashboard, customer search and order creation

These notes cover dashboard, customer search and order creation. The expanded Orders register audit, native feature map and verification are documented in [ORDERS_REGISTER_PARITY.md](ORDERS_REGISTER_PARITY.md). Other ERP modules remain separate.

## Entry point

Home → **Find customer & create order** → enter a 10-digit phone number → select customer → Create order.
The example customer ID 90626 is not hardcoded in the app.

Phone lookup uses `/customers/search-by-phone` and resolves the returned customer ID through `/orders/create-options`, matching the web workflow rather than the scoped customer directory search.

## Native functionality

- Dashboard periods, custom range, server metrics, recent/future orders, revenue periods, customer growth, sales by location, order statuses and order value breakdowns.
- Customer profile, financial balances, agriculture/business/contact details, referral/complaint counts, existing customer editor.
- Address creation/edit/delete; village lookup; separate shipping and billing selections; same-address toggle.
- Product name/SKU search, warehouse, category and stock filters, server pagination; quantity controls and selected-product list.
- Active offer selection, coupon entry/selection, wallet payment and future-order date.
- Server-authoritative review includes every quoted line, including generated gifts, discounts, GST, total, wallet, payable and cashback.
- Submission sends the unchanged reviewed request with `expected_quote` and `expected_wallet_amount` guards.
- Order history and future orders, details, editing, confirmation/scheduled confirmation, cancellation with backend reasons and notes. Order action visibility follows existing app permissions; backend authorization remains authoritative.
- Full order details refresh, invoice/payment history, complaint creation for an entire order or selected items, category/priority and optional assignment.
- Wallet/referral/call activity details, hierarchical call tagging, backend-defined metadata fields, product/agent lookup.
- Nearby sales with 30/90/180/365-day and auto/village/pincode/district filters.
- Phone layouts use bounded cards and persistent review action. Unsaved order products require confirmation before leaving; in-flight submission blocks leaving.

## Validation and boundaries

The reference web URL redirects to login in the available browser session. Its Laravel controller, view, request validation and service code supplied the contracts; no real orders were created for customer 90626.

Automated tests use representative transport/widget fixtures, including 320px, 390px and 1280px widths, backend gift lines, quote guards, separate billing, offers, coupons, wallet and future orders. These checks do not establish live authenticated role acceptance, real stock availability, email delivery or native device behavior.

Dashboard profit/active-user simulation fields from the backend are not displayed as real measurements. Other dashboard figures are shown as returned by the existing backend.

## Verification record

- Full regression suite: 37 tests passed before final quote/dropdown guards.
- Final targeted acceptance: 13 tests passed (7 order entry, dashboard period/reporting, and API contracts).
- `flutter analyze --no-pub`: no issues.
- Separate phone render harness passed for dashboard, order profile and product/payment sections; inspected at 390px using fixture data. Checkout layout tests also cover 320px and 1280px.
- Final browser debug build passed; served at `http://127.0.0.1:8081` and verified the compiled sign-in screen after reload. The signed-in workflow still requires live account/role acceptance; no credentials or real order submissions were used.

## Address and image display corrections

Saved addresses, shipping/billing selection sheets and selected-address summaries show both address lines plus village, post office, taluka, district, state and pincode, with nested village data and flat-address fallbacks. Village search and its selected summary retain all geographic details. Product results, selected items, quote review and nearby products use backend-origin image URLs with loading/missing-image placeholders.

Address/image correction verification: 10 focused tests passed, including checkout at 320/390/1280px, full geographic detail preservation and backend image URL resolution. Browser debug build passed. The existing browser order draft was preserved rather than reloaded.

## Premium workspace layout

Home prioritizes customer/order entry, four summary metrics and recent/scheduled orders. Quick Access has been removed; existing navigation destinations remain available. Performance metrics and sales reports are expandable, and additional order rows can be expanded without losing records.

Manage Orders has responsive search/status filters and clearer order cards. Customer profile fields and action buttons adapt to narrow phones, with full-width contact/agriculture inputs where needed. Create Order uses consistent section headers and financial balance badges.

Review opens a required warehouse/address selection popup when delivery details are missing. The existing backend quote and submission guards remain authoritative. The review shows the final payable amount in purple, discounts in green, and wallet/cashback information in blue, with aligned price rows and full delivery/billing details.

Premium UI verification: clean Flutter analysis; 45 regression tests passed, including the required-delivery popup, quote guards, dashboard reports and 320px customer profile. A separate render check passed for Home, Manage Orders, customer profile, order review and delivery selection at 320px and 390px.
The final browser debug build passed and is served locally at `http://127.0.0.1:8081`. No reload of the existing browser order draft was forced.

Create Order now defaults its stock filter to Available; All stock has been removed while Low stock and Out of stock remain selectable. A successfully recorded customer call selects Home and closes the customer/order route stack with a success message. Failed saves and missing call tags leave the form open. Targeted tests cover successful return with an unsaved order, failure preservation and required-tag validation.

After a new order is successfully recorded by the backend, Record customer call opens automatically for the same customer. Saving that call returns Home. Closing the call form refreshes the customer workspace without placing another order; failed order placement keeps the draft and does not open call recording. Fourteen targeted order/call workflow tests passed, and analysis is clean.
