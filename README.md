# REBS HRMS Workspace

## 1. Project Overview

A Flutter employee workspace app with employee profile, dashboard, attendance and leave management. Attendance actions are saved locally and synchronized through an embedded Shelf HTTP API running inside the APK.

## 2. Technology Stack

- **Flutter / Dart:** Flutter app; Dart SDK constraint `^3.12.2` enables sound null safety.
- **State management:** `flutter_bloc` (BLoC for multi-step feature workflows; Cubit for simpler state such as theme and attendance sync).
- **Local storage:** SQLite through `sqflite`, for cached data and the durable attendance outbox.
- **HTTP client:** Dio, configured with timeouts and an API base URL override.
- **Embedded API:** Shelf and shelf_router, bound to device loopback and backed by SQLite.
- **Navigation:** `go_router` with a stateful navigation shell.

## 3. Architecture

The app separates UI, business rules, and infrastructure:

```text
lib/
  app/                 App root and route configuration
  core/                Dependency wiring, location, networking, theme, utilities
  data/
    datasources/local/ SQLite database and local data source
    datasources/remote/ Dio API data source and API client
    models/            JSON and database serialization
    repositories/      Repository implementations
  domain/
    entities/          Framework-independent app and business types
    repositories/      Repository contracts consumed by domain/presentation
    usecases/          Attendance, leave validation, sync, and dashboard rules
  presentation/        Screens, BLoCs/Cubits, and navigation shell
mock_api/              Express API and API tests
test/                  Flutter unit, persistence, and widget tests
```

Screens dispatch events to BLoCs/Cubits. State managers call domain use cases or repository contracts. Repository implementations coordinate remote and local data sources. The domain layer owns attendance and leave rules; the data layer handles API serialization and SQLite persistence. `AppDependencies` is the composition root that wires these implementations.

## 4. Features Implemented

- Employee dashboard and profile
- Attendance history and GPS-based office geofence
- Online and offline check-in/check-out; check-out requires a check-in
- Durable pending attendance events, ordered synchronization, and same-ID retry idempotency
- Leave balance and request history, available from the local cache offline
- Leave validation for date order, past dates, overlapping pending/approved leave, reason length, and balance
- Online leave request submission
- Loading, error, cached/offline, and pending-sync UI states
- Bundled JSON demo data for first launch when the API is unavailable and no local cache exists

## 5. Embedded Mock API

The APK starts a Shelf HTTP server inside the Flutter process. It listens only on `127.0.0.1:8765`; Dio sends ordinary HTTP requests to it. The existing Node implementation in `mock_api/` remains for contract reference and its tests, but is not used or needed by the APK. No Node.js, Render account, laptop connection, or internet access is needed at runtime.

| Method | Endpoint | Purpose |
|---|---|---|
| GET | `/health` | Readiness and timezone |
| GET | `/employee/me` | Demo employee and office |
| GET | `/attendance?month=YYYY-MM` | Attendance history and today's state |
| POST | `/attendance/events` | Check-in/check-out event; `eventId` is an idempotency key |
| GET | `/leave/balance` | Leave entitlements and available balance |
| GET | `/leave/requests` | Leave request history |
| POST | `/leave/requests` | Validate and submit a leave request |

Server-side attendance and leave changes, plus idempotency results, are stored in the app's SQLite database. They survive app restarts. The profile screen includes an **Embedded demo API** switch to simulate API unavailability; Dio receives HTTP 503 responses while the app's SQLite attendance outbox retains pending events.

Requests may set `x-mock-scenario` or `?scenario=` to `slow`, `timeout`, `server_error`, `duplicate_conflict`, or `leave_validation_rejection`. `MOCK_API_SCENARIO` can set a scenario for all Dio requests when building a scenario-specific demonstration APK. The default local port can be changed with `--dart-define=MOCK_API_PORT=8766`.

## 6. Flutter Application Setup

Prerequisites: Flutter stable with Dart `3.12.2` or compatible, Android Studio/Android SDK and an emulator or Android device. On Windows, enable Developer Mode if Flutter cannot create plugin symlinks. Node.js is not required.

```powershell
flutter pub get
flutter run
```

To run checks, use `flutter analyze` and `flutter test`. The Node API contract tests in `mock_api/` are optional and require Node.js; they do not affect the APK.

## 7. Build APK

```powershell
flutter build apk --release
```

APK location: `build/app/outputs/flutter-apk/app-release.apk`. The API uses loopback on the same phone, so emulator and physical-device builds use the same URL and work without mobile data.

The current Android release build uses the debug signing key, which is suitable for installing and sharing a demo APK. Publishing through Google Play requires configuring a private upload/release key.

### Demonstrate attendance geofence on a release APK

On the Attendance screen, tap **Set Test Office Location** and allow location access. The app saves the phone's current GPS coordinates as a temporary test office in its local database. It displays the device and office coordinates, distance, configured radius, and **Inside office / Away from office** result. Check-in and check-out still require an actual GPS fix within the configured radius; this option does not disable geofence validation. Use **Reset office** to restore the original mock company coordinates. The override remains after the app restarts.

To demonstrate an away-from-office rejection, use Android Developer options with a mock-location provider to move the device's simulated GPS beyond the displayed radius, then tap **Check my location** or attempt attendance. On an emulator, change its simulated location in Android Studio Extended Controls. No laptop-hosted API or mobile data connection is required; the APK's embedded HTTP API and database run on the phone.

The default company location remains `10.02110, 76.94240` with a 200 m radius. Build-time `OFFICE_LATITUDE`, `OFFICE_LONGITUDE`, and `OFFICE_RADIUS_METERS` Dart defines configure those original values. The embedded API independently checks submitted coordinates and attendance ordering. This demo is not secure proof of employee identity or location; a production server must enforce those rules independently.

### Demonstrate offline attendance and sync

Open the app once so employee, attendance, and leave data are cached. On **My Profile**, switch **Embedded demo API** off, record attendance using the configured mock location, and confirm the event shows **Pending Sync**. Switch the API back on and tap **Sync Now**; the same event ID is retried until accepted, then changes to **Synced**. A server rule conflict appears as **Rejected**. This switch simulates API loss because the embedded API remains locally reachable even when the phone has no internet connection.

The submission APK is kept outside Git at `artifacts/rebs-hrms-debug.apk`. Copy the newly built APK there if replacing it. Record the demonstration video separately and submit it alongside the Git repository/source archive because `/artifacts/` is ignored by Git.
## 8. Assumptions

- Employee, office, timezone (`Asia/Kolkata`), geofence radius, and leave balances are sample data supplied by the embedded API. Configure office values with Dart defines when building.
- The demo app uses a fixed sample employee identity; a real service would derive identity from authentication.
- Attendance dates are evaluated in the configured company timezone.
- GPS must be within the configured office radius. On an emulator, set its mock location near the configured office in Android Studio Extended Controls.
- The embedded API is intended for assignment demonstration, not production use.

## 9. Limitations

- Embedded API state and idempotency records are stored in SQLite and survive app restarts.
- Automatic attendance synchronization occurs while the app process is running; there is no OS-managed background job after process termination. Pending records remain in SQLite and can sync when the app is open and connectivity returns.
- Leave requests require the API to be available and are not queued for offline submission. Previously fetched balances and requests can be viewed from cache.
- The embedded API has no authentication. A production backend must enforce employee identity, geofence, attendance ordering, and leave policy independently.
- The API availability switch simulates server outages because loopback remains reachable even when internet access is disconnected.

## 10. AI Tools Disclosure

OpenAI ChatGPT/Codex assisted development of application code, tests, and documentation. The submitter should review the implementation and be prepared to explain and modify all submitted work.

## 11. Time Spent

Approximately **7 hours** were spent on development and testing.

## Submission Demo

The short demonstration video should be approximately 3 to 5 minutes and show the dashboard loading, online check-in, an attendance action while offline, restarting with the pending action preserved, synchronization after reconnecting, and leave validation and submission.

## Dependency Choices

Dependencies are limited to the app's main needs: `flutter_bloc` for feature state, `go_router` for navigation, Dio for HTTP, Shelf and `shelf_router` for the embedded API, `sqflite` and `path` for durable server/cache/outbox storage, geolocation and connectivity plugins for attendance, and small utilities for IDs, dates, timezones, and value equality. `flutter_test`, `bloc_test`, `mocktail`, and `sqflite_common_ffi` support tests. `pubspec.lock` records resolved versions.
