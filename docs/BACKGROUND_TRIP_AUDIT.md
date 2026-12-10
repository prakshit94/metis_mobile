# Background trip recording audit

Scope: Android foreground service, iOS location/background fetch, local SQLite journey/outbox, service/app recovery, account boundaries and explicit trip ending. No backend order, stock, pricing, session-policy or trip approval changes were made.

## Findings and fixes

| Finding | Correction |
| --- | --- |
| Refresh cancelled GPS before waiting for a tick that could already be uploading | Capture is owned by `TrackingRuntime`; unchanged subscriptions survive refreshes and network work never blocks capture reconciliation |
| A GPS stream that closed normally could remain marked as subscribed | Both stream errors and completion clear the subscription; a subsequent tick or GPS-enabled event retries without ending the trip |
| UI isolation/service restart could hide whether recording really ran | Saved journey intent survives service destruction; app resume retries service recovery and overview reports actual service, GPS and permission status separately |
| While-in-use permission was accepted for a workflow claiming background/reboot recovery | Starting/resuming capture requires Always / Allow all the time, with an app-settings action and readable permission error |
| A server-created trip could fail permission setup before being saved locally | Persist its local journey before service/permission operations; retries recover the same trip |
| Android restart/notification behavior was implicit in the dependency | Explicit location foreground service, `stopWithTask=false`, boot and wake-lock declarations; worker enables boot recovery while permitted work exists and disables it on shutdown |
| iOS had no background-fetch callback to retry stored uploads | Added bounded, OS-scheduled fetch that can save a fresh permitted location and upload one batch per journey; declared fetch mode and task identifier |
| Native configuration/start failure or concurrent configuration could be treated as success | Serialize configuration, check native success results and retain the durable trip for retry |

The runtime keeps capture and uploads separate. It saves real GPS samples locally first, uploads batches up to 50, retries stable UUIDs and acknowledges only accepted batches. Old acknowledged records expire while today's acknowledged copies and every unsynced record remain under the existing retention rules. The server's existing duplicate handling remains unchanged.

## Trip state versus process state

Only an explicit End action creates a durable `ending` request. SQLite freezes capture in that transaction; late callbacks cannot write after it. All queued samples must be acknowledged before the end request is sent. An offline end survives app/service restart with the original idempotent request. An empty upload queue does **not** complete an active trip.

Backend source checks found the completion/status-slot update only in `TripController::end`; no trip idle-time completion job or app-close completion hook was found in the inspected controllers, jobs, console routes, observers or listeners. Existing owner authorization, timestamp/odometer validation and idempotent completion remain unchanged.

Closing a screen, disposing the runtime, losing GPS, connectivity failure, service interruption or authentication loss sends no automatic End request. Authentication loss stops that recording service for the existing account boundary, while the trip and unacknowledged evidence remain stored for the same account to recover. A service restart writes a resume event; it does not invent GPS points for the interruption.

## Platform limits

Android recents dismissal is different from force-stop / the system Active apps Stop action. The configured foreground service and dependency watchdog support continuing/recovering after ordinary task dismissal or eligible process loss. Boot recovery requires the OS to permit a location foreground service, background permission, usable saved credentials and unlocked storage. Vendor battery controls can still delay or prevent execution.

On iOS, background Core Location is enabled with automatic location pausing disabled and its system indicator visible. Opportunistic fetch is scheduled by iOS and is not a continuous timer. App termination/force-quit can stop delivery; reopening is a recovery path. Neither platform can collect positions while powered off, without location permission, without usable GPS or when the OS prevents execution. Trip state remains active; uninterrupted data collection cannot be promised for these cases.

References:

- [Android user-initiated foreground-service stopping](https://developer.android.com/develop/background-work/services/fgs/handle-user-stopping)
- [Android background location permissions](https://developer.android.com/develop/sensors-and-location/location/permissions/background)
- [Apple standard location updates](https://developer.apple.com/documentation/corelocation/cllocationmanager/startupdatinglocation())
- Reviewed installed native plugin implementations: flutter_background_service_android 6.3.1, flutter_background_service_ios 5.0.3, geolocator_android 5.2.1 and geolocator_apple 2.4.3.

## Required real-device acceptance

Completed automated verification: all 75 app tests passed, including seven new runtime checks; all 22 targeted tracking checks passed. Final Flutter analysis reported no issues, the final web debug build succeeded, and the local preview returned HTTP 200. Android manifest and iOS plist capabilities were parsed and checked. These results do not constitute an Android/iOS native build or physical-device lifecycle test. No live trip records were created or ended during verification.

This environment has no Android SDK, Xcode or attached phone. Automated SQLite/runtime tests and a browser build cannot certify native screen-off, reboot, manufacturer battery management or iOS suspension behavior. Use a release/profile build with a reachable deployed backend on physical Android and iOS devices.

1. Grant precise Always / Allow all the time location and verify the recording notification/indicator. Start one trip; confirm another start is unavailable.
2. Move with the app backgrounded and screen locked for at least 10 minutes. Confirm actual GPS timestamps advance on the backend and no End request occurs.
3. Dismiss Android from recents. Confirm the foreground service/notification and location writes continue. Test eligible worker-process loss separately from force-stop; confirm recovery preserves the same trip ID and stored UUIDs.
4. Disable internet, collect more than 100 samples, reopen the app and restore connectivity. Confirm local records survive, batches are no larger than 50 and backend UUIDs are unique.
5. Disable GPS, then restore it. Confirm interruption is shown, location recording recovers and the trip stays active. Repeat with revoked/restored background permission.
6. End while offline or uploading. Confirm capture stops immediately, closing evidence is retained, queued logs upload first, and only then the backend marks the trip completed. Retry/restart; confirm no duplicate completion or changed closing reading.
7. Reboot Android with an active trip and Always access. After unlock, verify whether this device permits automatic recovery; otherwise reopening must recover the saved trip. Do not count reboot downtime as captured data.
8. Force-stop Android, use Android Active apps Stop, and force-quit iOS. Verify the backend trip remains active and saved logs survive. Reopen and confirm recovery. Recording during an OS-enforced stop is not an acceptance expectation.
9. Sign out/expire credentials while active, then sign back into the same account. Confirm no automatic End, no cross-account upload and recovery of that account's queue.
