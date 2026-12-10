# Employee profile details

The active Profile screen is `lib/screens/profile_screen.dart` (the legacy template screen remains unused by the main app). It displays the authenticated employee's backend data in responsive sections:

- Photo or initials, complete name including middle name, designation, employee ID, account status and roles.
- Contact: name, email and phone.
- Employment: employee ID, current master-data designation, department, employment type, joining date, reporting manager and manager employee ID, office name/code/full address.
- Personal: date of birth, gender and blood group.
- Residential address: both address lines, village, post office, taluka, district, city, state and pincode, without truncation.
- Emergency contact name and phone.
- Account: user ID, active state, roles, email verification, two-factor requirement, password change timestamp, suspension timestamp when available, creation and update timestamps.

Missing fields explicitly show Not provided. Optional secondary fields appear when populated. Names from designation/employment masters take precedence over legacy strings; legacy backends still render their available fields. No passwords, bearer tokens, secrets or arbitrary serialized attributes are displayed. A two-factor requirement is labelled as a requirement, not an assertion of completed enrolment.

The existing authenticated `GET /api/auth/me` response now loads selected department, manager, designation, employment-type and office fields. Its authentication, roles, effective grants and capabilities are unchanged. Deploy this additive backend update with the app to supply relation labels. The app uses the currently selected server for relative and localhost photo URLs.

The screen refreshes when opened, supports pull-to-refresh and a refresh action, and retains previously loaded details if a request fails. Refresh cannot restore data after logout or replace another account's profile. Logout and navigation retain the existing session behavior.

Validation passed: clean static analysis, 10 focused mobile profile/session tests, eight backend in-memory API checks, read-only schema metadata checks and the production web build. The web bundle is newer than all Dart sources. The mobile checks cover complete geography, numeric/null fields, legacy fallback, photo URL resolution, stale responses after logout, narrow screens with enlarged text, offline retention and retry. Backend checks do not modify application records. Device and real signed-in employee photo/network acceptance remain deployment checks.
