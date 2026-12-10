# Client server configuration

The login page has a Server address field. Save server stores the address and collapses it into a compact Server configured row. Edit reopens the field; Cancel discards an unsaved edit. The saved field stays collapsed on subsequent visits. Sign In also saves and collapses a valid address before the authentication request. One Android package can connect to different deployments of the same compatible Metis backend without a build per client.

| Enter | API base used |
| --- | --- |
| `example.com` | `https://example.com/api` |
| `test.com` | `https://test.com/api` |
| `127.0.0.1:8000` | `http://127.0.0.1:8000/api` |
| `192.168.1.10:8000` | `http://192.168.1.10:8000/api` |
| `https://example.com/metis/api/` | `https://example.com/metis/api` |

Explicit HTTP and HTTPS schemes and deployment subpaths are retained. Domains default to HTTPS; IP addresses, localhost and `.local` default to HTTP. Credentials, queries, fragments, unsupported schemes and invalid ports in server addresses are rejected.

`127.0.0.1` refers to the device running the app. In a desktop browser it can reach that computer's local backend. A physical phone must use the backend's reachable domain or LAN IP; the Android emulator normally uses `10.0.2.2:8000` for its host. The backend must listen on the reachable interface and its firewall must allow access. Browser preview additionally follows browser CORS and mixed-content rules; adding a server in the app cannot override these policies. Each client still configures its own database, storage URLs and Google Maps key/restrictions on its backend.

## Isolation and compatibility

- A server change removes the old bearer token, identity key and remembered email, and clears the provider session through the existing expiry path. Existing permissions, two-factor login, session limits, order and tracking business endpoints are unchanged.
- Default Dio clients resolve the selected base before every request, including existing instances and background isolates. Images and map endpoints use the same effective base. Uploads, imports and downloads continue through the existing authenticated API service.
- Late responses from a different server are rejected. An old server's unauthorized response cannot expire a new server's session, even when token strings happen to match. Tracking transport is bound to the store's server.
- SQLite tracking databases are separated by a deterministic UUID derived from the complete normalized API base, so identical numeric user/trip IDs cannot mix. The existing `trip_tracking.db` is bound to the original server on first configuration initialization; its outbox and acknowledged retention are preserved.
- Changing servers on native mobile is blocked while the selected server has unfinished local journeys. Sign in to that server, end the trip and finish uploading its logs before changing. This avoids interrupting a live trip or stranding its outbox. No logs are deleted on a server change.
- Installations with no saved server retain the existing `METIS_API_BASE_URL` build default or local development fallback. The saved selection takes precedence thereafter.
- Custom injected Dio clients keep their explicit base by default for existing tests/integrations. `useConfiguredBackend: true` opts them into configuration resolution.

## Native networking

Android release networking explicitly permits HTTP, needed for the requested local and explicitly entered HTTP servers. HTTPS remains the default for domain entries; certificate verification is unchanged. See [Android's application networking documentation](https://developer.android.com/guide/topics/manifest/application-element#usesCleartextTraffic).

iOS declares local networking intent and a local-network permission explanation without a global arbitrary-load exception. Public iOS deployments should use HTTPS. See [Apple's local networking ATS documentation](https://developer.apple.com/documentation/bundleresources/information-property-list/nsapptransportsecurity/nsallowslocalnetworking).

## Validation

Static analysis passed with no issues. All 108 app tests passed, including nine new checks for address normalization/rejection, persistence and credential clearing, reuse of existing API instances, stale login/401 responses, tracking transport binding, SQLite outbox isolation and mobile login validation/layout. The production web build also passed and its bundle is newer than every Dart source file. Native APK installation and connections to separate live client infrastructures require a device and Android SDK; neither is available in this environment.
