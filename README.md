# REBS HRMS Workspace

## 1. Project Overview

A Flutter employee workspace app with employee profile, dashboard, attendance and leave management. Attendance actions are saved locally and synchronized when connectivity returns. The project includes a local Express mock API.

## 2. Technology Stack

- **Flutter / Dart:** Flutter app; Dart SDK constraint `^3.12.2` enables sound null safety.
- **State management:** `flutter_bloc` (BLoC for multi-step feature workflows; Cubit for simpler state such as theme and attendance sync).
- **Local storage:** SQLite through `sqflite`, for cached data and the durable attendance outbox.
- **HTTP client:** Dio, configured with timeouts and an API base URL override.
- **Mock API:** Node.js 20+ and Express 5, with in-memory demo data.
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

## 5. Mock API Setup

Requires Node.js 20 or newer and npm. From the project root, start the API:

```powershell
npm --prefix mock_api install
npm --prefix mock_api start
```

The server listens on `http://localhost:3000` by default. Its API base URL is configurable with `PORT` on the server and `API_BASE_URL` in the Flutter app.

| Method | Endpoint | Purpose |
|---|---|---|
| GET | `/health` | Readiness and timezone |
| GET | `/employee/me` | Demo employee and office |
| GET | `/attendance?month=YYYY-MM` | Attendance history and today's state |
| POST | `/attendance/events` | Check-in/check-out event; `eventId` is an idempotency key |
| GET | `/leave/balance` | Leave entitlements and available balance |
| GET | `/leave/requests` | Leave request history |
| POST | `/leave/requests` | Validate and submit a leave request |

For the Android emulator, `10.0.2.2` routes to the development computer. For a physical device, use the computer's reachable LAN address. See [mock_api/README.md](mock_api/README.md) for request examples and test scenarios.

### Deploy a shared demo API

The repository includes a Render Blueprint in `render.yaml`. In Render choose **New → Blueprint**, connect this GitHub repository, and deploy `rebs-hrms-demo-api`. If attendance should be accepted near a particular demo location, set `OFFICE_LATITUDE`, `OFFICE_LONGITUDE`, and `OFFICE_RADIUS_METERS` in the Render service's environment settings to match that location before building the APK. After deployment, verify `https://<service-name>.onrender.com/health` and build the APK with that service URL:

```powershell
flutter build apk --debug --dart-define=API_BASE_URL=https://<service-name>.onrender.com
```

This is a public demo API with no authentication, so it contains only fictional data. The free web service may sleep after 15 minutes without traffic and can take about a minute to wake; its in-memory records can reset on restarts. Wait for the health endpoint to respond before opening the app for a demo.

## 6. Flutter Application Setup

Prerequisites: Flutter stable with Dart `3.12.2` or compatible, Android Studio/Android SDK and an emulator or Android device. On Windows, enable Developer Mode if Flutter cannot create plugin symlinks.

Start the mock API in one terminal (see section 5). In another terminal, from the project root:

```powershell
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000
```

The default API URL is configured for the Android emulator. For an iOS simulator, use `http://localhost:3000`; for a physical device, substitute the development computer's LAN IP. To run checks, use `flutter analyze` and `flutter test`. To run mock API tests, use `npm --prefix mock_api test`.

## 7. Build Debug APK

```powershell
flutter build apk --debug --dart-define=API_BASE_URL=http://10.0.2.2:3000
```

APK location: `build/app/outputs/flutter-apk/app-debug.apk`.

The submission APK is kept outside Git at `artifacts/rebs-hrms-debug.apk`. Copy the newly built APK there if replacing it. Record the demonstration video separately and submit it alongside the Git repository/source archive because `/artifacts/` is ignored by Git.

## 8. Assumptions

- Employee, office, timezone (`Asia/Kolkata`), geofence radius, and leave balances are sample data supplied by the mock API. Configure `OFFICE_LATITUDE`, `OFFICE_LONGITUDE`, and optionally `OFFICE_RADIUS_METERS` locally to test attendance near your device; details are in [mock_api/README.md](mock_api/README.md).
- The demo app uses a fixed sample employee identity; a real service would derive identity from authentication.
- Attendance dates are evaluated in the configured company timezone.
- GPS must be within the configured office radius. On an emulator, either set its mock location near the configured office in Android Studio Extended Controls or configure the mock API's office coordinates to match the emulator location.
- The mock API is intended for local assignment demonstration, not production use.

## 9. Limitations

- Mock API state and idempotency records are held in memory and reset when the server restarts.
- Automatic attendance synchronization occurs while the app process is running; there is no OS-managed background job after process termination. Pending records remain in SQLite and can sync when the app is open and connectivity returns.
- Leave requests require connectivity and are not queued for offline submission. Previously fetched balances and requests can be viewed from cache.
- The mock API has no authentication. A production backend must enforce employee identity, geofence, attendance ordering, and leave policy independently.
- Connectivity status can be optimistic; a successful API response is what marks an attendance event synchronized.

## 10. AI Tools Disclosure

OpenAI ChatGPT/Codex assisted development of application code, tests, and documentation. The submitter should review the implementation and be prepared to explain and modify all submitted work.

## 11. Time Spent

Approximately **7 hours** were spent on development and testing.

## Submission Demo

The short demonstration video should be approximately 3 to 5 minutes and show the dashboard loading, online check-in, an attendance action while offline, restarting with the pending action preserved, synchronization after reconnecting, and leave validation and submission.

## Dependency Choices

Dependencies are limited to the app's main needs: `flutter_bloc` for feature state, `go_router` for navigation, Dio for HTTP, `sqflite` and `path` for durable cache/outbox storage, geolocation and connectivity plugins for attendance, and small utilities for IDs, dates, timezones, and value equality. `flutter_test`, `bloc_test`, `mocktail`, and `sqflite_common_ffi` support tests. `pubspec.lock` records resolved versions.
