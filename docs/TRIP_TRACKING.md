# Trip route maps and durable mobile recording

## Behavior
Android/iOS use an authenticated WebView. Browser preview fetches the same map HTML through the authenticated API and displays it in an iframe without placing bearer tokens in URLs. Browser route updates use origin-scoped messages. The saved Google Maps browser key must permit the preview website origin as well as the backend origin.

The overview embeds an authenticated `/api/trips/{trip}/mobile-map` page. It uses the backend's existing encrypted/saved Google Maps browser configuration, so no API key is copied into mobile source or build settings. The endpoint applies existing trip visibility permissions, emits `private, no-store`, and renders the same validated GPS segments as the web workspace. Start/latest markers and full-route fitting preserve gaps rather than drawing straight lines through missing data. The overview refreshes server details every 30 seconds and updates the map without resetting its camera. The map requires a network connection and Google must permit the backend origin for the configured browser key.

Photos are fetched through the authenticated download endpoint, not public storage links. Full device logs are paginated. Route totals, gaps, excluded points, employee/trip metadata and review history are expandable.

## Local capture and synchronization
After successful trip creation, SQLite records the trip owner and ID. Android uses a visible foreground location service. iOS uses a Core Location stream with location background mode and automatic location pauses disabled. Stream locations commit to app-private SQLite before uploading. Heartbeats include battery and available network metadata; GPS changes are recorded separately. Network availability is not reported as proof of internet reachability.

Uploads contain at most 50 records. A 30-second tick also sends smaller tail batches, so quiet trips can still update the manager's map. Each record has a stable client UUID. An upload must acknowledge every record as either accepted or already present before it leaves the pending outbox. Today’s acknowledged copies move atomically into a separate local confirmed cache; acknowledged samples recorded before today are removed immediately. The day boundary uses the device’s local calendar. Startup, sync passes and local-log reads remove older confirmed cache entries; unacknowledged records are never removed by age. A lost response or crash before acknowledgement leaves the original UUIDs in the outbox for idempotent retry. Each pass is bounded to 20 batches; remaining records continue next pass. The outbox is account-scoped, and request interception rejects sync requests after account changes.

Ending a trip commits `capturing = false` and an immutable end request in one SQLite transaction. Further sample inserts are rejected. The end time is taken at local stop and follows all saved samples. The uploader sends pending samples before the backend end request. Offline end therefore shows a local stopped/pending state while the backend remains active until synchronization succeeds. It does not silently fabricate successful server completion. An expired token stops service work; records stay local for the same user to sign in again.

## Platform configuration
Android declares foreground location, background location, foreground-service location, wake-lock and notification permissions. Start asks foreground permission before the optional background permission upgrade. Automatic boot restart is configured only when the user has granted Always location access. Foreground recording starts while the app is visible. A persistent service notification identifies the active trip and pending upload count. Google Play background-location review and device-specific battery settings remain deployment requirements.

iOS declares background `location` and location usage descriptions. Real-device signing/capabilities and permission testing in Xcode remain required. Location background mode can maintain updates during ordinary app switching; an iOS background-service callback by itself is not a general permanent service.

## Limits and recovery
No mobile OS permits an unconditional never-killed guarantee. Force-stop, user termination, reboot, permission revocation, disabled GPS, power loss, storage exhaustion and manufacturer battery controls may interrupt capture. Android foreground-service recovery and boot behavior are subject to OS restrictions. iOS cannot promise continuous capture after user termination. On app relaunch, the authenticated account resumes its persisted journeys; the overview offers manual resume and device settings. Existing captured records survive process exit and connectivity loss, but uninstall/clear-data removes app-private storage. Uncaptured locations during a termination cannot be reconstructed.

The backend rejects submitted/approved-trip evidence changes. If a trip is finalized remotely before an offline device syncs, local records are retained with a visible sync error; they are not discarded or rewritten to fit a different trip. Account logout suspends recording and retains that account's queue.

## Verification

Baseline checks: whole-project analysis, 12 Flutter tests and 33 backend map regression checks passed before the retention extension. Retention adds separate tests for acknowledged cache cleanup, midnight boundaries, account isolation and database migration. The configured saved key was verified as enabled/present without printing or copying its value. Map JavaScript syntax was also checked.
Automated outbox tests cover reopen durability, offline retention, 50/50/tail batching, interrupted uploads, immutable offline stop, ordered end synchronization, account isolation and concurrent-flush exclusion. These are storage/transport tests, not proof of native background reliability. The backend map regression checks stored configuration, validated segments, no-store responses and scope denial.

Android SDK is absent in this environment, so the APK build cannot run. iOS cannot be compiled on this Linux host. Before release, test screen lock, app switching, swipe-away, OS termination, permission changes, GPS disabled, airplane mode/reconnect, reboot and battery saver on physical Android/iOS devices. Verify actual points, UUID deduplication, pending counts and backend route gaps against the devices' timelines.

## Sync status in the log screen
Backend log rows show a green Synced badge because they were read from the server database. On Android/iOS, This device shows Pending upload for outbox rows and Synced with the acknowledgement timestamp for today’s confirmed copies. Pending rows are listed first. The overview displays today’s confirmed count independently of the pending count. The log screen refreshes every 15 seconds; browser previews show backend confirmation badges without a native SQLite view.
