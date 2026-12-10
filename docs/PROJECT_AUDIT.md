# Metis mobile: project audit and tracking delivery

## Scope and confidence
Static review of application entry, navigation, theme, authentication, API surface, package manifest, platform permissions and test inventory. This is not a complete line-by-line or backend security audit. No running backend or device verification was available. Findings below distinguish observed code from proposed production work.

## Application structure
The active application starts in `lib/main.dart`, registers auth, product and cart providers, and uses five commerce destinations. `lib/widgets/app_drawer.dart` provides enterprise navigation. The repository also contains an alternate entry point, route exports, duplicate profile/orders/cart screens and a large commerce template component tree. Establish which routes are reachable before removing template files. Move active features incrementally into feature directories with separate domain, data and presentation layers; keep shared theme and API infrastructure central.

## Observed findings

| Priority | Finding and evidence | Required follow-up |
| --- | --- | --- |
| Critical for tracking launch | No employee, trip, location API methods or tracking dependencies were found in the current mobile source. | Obtain the implemented backend contract and connect authenticated data; do not infer endpoint paths. |
| High | AuthProvider exposes authenticated/user/loading only, with no manager capability model. | Introduce server-issued capabilities, enforce assignment scope in the backend, and gate manager routes. Current preview navigation is available to all signed-in users. |
| High | Android main manifest has no location permissions; iOS plist has no location usage descriptions. | Add platform permissions with an actual location implementation, foreground consent and background lifecycle handling. Validate on physical devices. |
| High | API authentication token is stored in SharedPreferences. | Assess secure storage for production credentials; implement expiration, revocation and unauthorized-response handling. |
| High | AuthProvider starts unauthenticated and does not restore the persisted session. | Introduce startup hydration and server validation before protected navigation. |
| Medium | API defaults use local HTTP emulator addresses. | Require an explicit production HTTPS base URL and validate release networking configuration. |
| Medium | Product requests begin at provider creation before login. | Defer protected requests until session initialization and clear scoped data on logout. |
| Medium | Inventory and analytics drawer items display coming-soon messages. | Remove from production navigation or implement complete permission-aware destinations. |
| Medium | Duplicate screen families and theme definitions coexist. | Document active routes and consolidate tokens without breaking commerce flows. |
| Medium | README is Flutter starter content. | Document build configuration, environments, deployment, API contracts and feature ownership. |
| Medium | Existing tests focus on smoke/dashboard/image behavior; tracking has no device coverage. | Add trip transition, refresh, malformed response, auth expiry, permission denial, offline and session-isolation tests when service integration exists. |

## Delivered preview
Field Operations is reachable from the enterprise drawer. Its responsive workspace follows AppTheme purple, neutral cards and existing typography. It includes team counts, employee search, status filters, employee trip overview, start/end confirmation and a timestamp timeline. State is isolated to this screen session. Sample employees, unavailable GPS and preview actions are explicitly labelled. No fabricated coordinates or map are shown. This is a UI foundation, not production live tracking or manager authorization.

## Production integration design
Use typed Employee, Trip, LocationSample and TrackingPermission models. Put authenticated transport behind a TrackingRepository and own load/error/refresh state in a provider. Obtain exact endpoint paths, response envelopes, pagination, assigned employee scope, timestamp timezone, idempotency and active-trip conflict behavior before implementing transport.

Separate employee device actions from manager observation. Starting and ending trips must use server-confirmed state and timestamps, reject duplicate starts and survive application restarts. Managers should only mutate another employee's trip when the backend explicitly grants that capability. Provide trip history, date and employee filters, detail timeline, verified start/end positions and distance provenance.

For live positions, specify polling or stream transport, update cadence and expiry. Display last received timestamp, GPS accuracy, stale/offline status and permission state. Bound reconnect retries; dispose subscriptions on route/session changes. Background tracking requires a supported plugin, explicit consent, native service configuration and real-device battery/lifecycle tests. Define offline queue ordering, duplicate prevention and retention before enabling capture.

## Verification
Dart formatter applied to changed source. Flutter analyze could not start because the SDK launcher attempts to update a cache on a read-only filesystem. Direct bundled Dart analysis was attempted separately. No visual/device validation, backend validation or claim of production readiness is made.

## Follow-up implementation (8 December 2026)
Located the matching backend at `/home/user/metis`; the Trips module is registered in `app/Providers/TripServiceProvider.php`, rather than the central API routes file. This supersedes the earlier conclusion that a contract was unavailable. Backend files were inspected only, not changed.

Replaced sample employees with paginated `/trips` records, status filtering, trip detail refresh, actual last-location samples, customer visit display, owner-only end/submission controls and server-authorized manager reviews with approval version checks. Added trip creation with UUID, required image upload, starting odometer, purpose and vehicle. Added explicit foreground location capture using device permission and service checks, UUID samples and the authenticated logs endpoint. Added Android foreground location/network permission and iOS usage description. No background tracking is claimed.

Fixed `/auth/me` identity loading (previously getProfile incorrectly returned the first customer), session restoration, effective grants, permission-aware tracking navigation, duplicate login guard, account-specific cart clearing and protected product loading. Moved live-network diagnostic scripts out of automatic tests and removed an embedded bearer token. If that token was ever valid, revoke it in the backend's token administration; the removed value is deliberately not reproduced here.

Regression suite: four tests passed, covering sign-in rendering, restored grants, failed session restoration and account customer clearing. Native GPS, photo selection and real trip mutations require device/backend acceptance testing.

### Remaining feature checklist
- Continuous foreground/background location recording, durable offline queue, retries and battery lifecycle behavior.
- Map rendering and route playback; current detail shows server coordinates and accuracy.
- Additional evidence uploads/downloads, customer selection at start and visit editing. Closing odometer input is implemented.
- Purpose/vehicle option administration and map configuration UI.
- Two-factor authentication challenge/enrollment UI supported by the backend.
- Global unauthorized-response session handling and secure credential storage.
- Inventory and analytics remain placeholders in existing commerce navigation.
- Full commerce and platform acceptance testing; this iteration does not certify every feature complete.
