# Field Operations register

The app register now presents the existing `/trips` response using the shared purple theme and responsive cards. The web reference is `resources/views/trips/index.blade.php` in the backend checkout.

Each card shows trip ID, employee and employee code, reporting manager, start/end dates, purpose, vehicle type/registration, opening/closing odometer and entered distance, lifecycle and approval status, assigned customers/businesses, visited progress, reviewer, notes and evidence counts. Customer lists expand beyond three entries. The map button opens the existing Trip overview with its live map and full trip actions.

Search is performed by the existing backend across employee, purpose, customer/business and vehicle fields. Status, approval and optional date range are sent to the existing API; changing a filter resets pagination. Debounced searches invalidate earlier responses. Pull-to-refresh, retry and explicit empty states are supported. Summary counts distinguish total matching trips from counts on the current page.

The initial date selection remains All dates to preserve the previous app's visibility. Today, Yesterday, This week, This month and Custom range are optional. Server pagination and access scope are unchanged. Start trip retains the `trips-use` permission check; recording, evidence upload, review permissions, submit/approve/reject and order logic remain in their existing implementations. No API controller changes or database migrations are required for this update.

The header checks `/trips/active` for the signed-in employee independently of register filters. While a trip is active, End trip replaces Start trip and opens the existing closing-odometer and confirmation flow. No start control is offered while the active-state check is pending or has failed; a separate retry is available. The state refreshes on register refresh, returning from a trip, app resume and immediately before opening a start/end flow. The backend's existing atomic one-active-trip guard remains authoritative across web/mobile races. The web header now also opens its existing End trip form directly.

## Verification

- All 65 app tests passed, including three new register checks for narrow-screen details/customer expansion, server filters and pagination, and connection-error retry.
- Flutter analysis completed with no issues.
- Flutter web debug build completed successfully and the local preview returned HTTP 200.
- The browser preview was at sign-in; authenticated live data was not visually inspected. Fixture-based widget checks rendered the register details and checked for layout overflow.

Active-trip follow-up: all 18 targeted app checks passed (active entry, register, start options, offline outbox and log retention), with clean analysis and a successful web build. Three web regression scenarios passed using `node tests/regression/trip_active_entry.mjs`; the modified Blade file passed PHP syntax validation. No live trips were started or ended during verification.
