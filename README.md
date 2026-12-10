# Metis Mobile

Flutter client for the Metis backend. The active application starts in `lib/main.dart` and uses the shared purple/neutral design system in `lib/theme/app_theme.dart`.

## Run

Install Flutter compatible with the Dart SDK constraint in `pubspec.yaml`, then run:

```sh
flutter pub get
flutter run -d chrome --dart-define=METIS_API_BASE_URL=http://127.0.0.1:8000/api
```

For a physical device, provide a backend URL reachable from that device. Android emulator defaults to `http://10.0.2.2:8000/api`; other platforms default to `http://127.0.0.1:8000/api`. Configure a deployed HTTPS endpoint for release builds. Android builds require an Android SDK; iOS builds require macOS/Xcode and signing.

## Current delivery scope

Home → **Find customer & create order** opens the native customer/order workspace matching the backend Create Order workflow. See [Order workspace](docs/ORDER_WORKSPACE.md) for functionality, contracts and acceptance boundaries.

## Active workspaces

- Home, product catalog, customer search/details/forms, cart, server-priced order review, order register and employee profile.
- Field operations: trip start/end, route map, device timeline, photos, submission and authorized review; native local logging and acknowledged-log retention.
- Inventory stock register, analytics summaries/comparisons and procurement register/approval.
- Password sign-in, session restoration, two-step verification/enrollment and effective backend capabilities.

The desktop navigation rail and phone bottom navigation use the same core tab indices. Enterprise modules appear according to backend grants. Backend authorization, validation, pricing and lifecycle transitions remain authoritative.

## Structure

- `lib/screens/`: active commerce/account workflows plus an older template tree.
- `lib/features/tracking/`: trip presentation, local SQLite outbox, retention and background synchronization.
- `lib/features/enterprise/`: inventory, analytics and procurement workspaces.
- `lib/features/auth/`: two-step authentication.
- `lib/components/workspace/`: shared page bounds and headings.
- `lib/providers/`, `lib/services/`, `lib/models/`: session/cart/catalog state, authenticated transport and records.

The older route/template tree is not wired into the main app. Do not assume its sample wallet, reviews, signup or promotional screens are live backend features.

## Maps and recording

The authenticated backend trip-map endpoint reuses the stored Google Maps browser key. The key must allow the backend and browser-preview website origins. It is not embedded in mobile source. Browser preview supports map viewing; background recording and the SQLite device view run on Android/iOS.

See [tracking implementation and platform limits](docs/TRIP_TRACKING.md) for batching, offline stopping, retention and device acceptance requirements. No application can guarantee continuous GPS after user force-stop, power loss or revoked permissions.

## Checks and coverage

```sh
flutter analyze --no-pub
flutter test --no-pub
flutter build web --debug --no-pub --no-wasm-dry-run
```

Automatic tests use fixtures/disposable local databases. Diagnostic network scripts live under `tool/diagnostics/` and are not acceptance tests.

The [screen/backend coverage audit](docs/SCREEN_BACKEND_AUDIT.md) lists connected screens and outstanding workflows. Full backend ERP parity and physical-device acceptance remain separate work; see the explicit gaps before treating a module as complete.
