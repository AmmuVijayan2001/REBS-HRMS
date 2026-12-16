# REBS HRMS Workspace

Flutter employee self-service app for the REBS HRMS assignment. It includes an employee dashboard, GPS-validated attendance with an offline SQLite outbox and ordered sync, cached leave management with online-only requests, an employee profile, and a local Express mock API.

## Implementation status

The four navigation destinations are implemented and smoke-checked on an Android emulator. Attendance events are saved before sync and remain on the device while pending or rejected. Leave requests are validated locally and by the API. API data is cached for offline viewing.

## Prerequisites

- Flutter 3.44.4 or a compatible stable release (Dart 3.12.2)
- Android Studio with an Android SDK and emulator, or Xcode on macOS for iOS
- On Windows, enable **Developer Mode** so Flutter can create plugin symlinks

## Commands (PowerShell)

Start the mock API from one terminal:

```powershell
npm --prefix mock_api install
npm --prefix mock_api test
npm --prefix mock_api start
```

In a second terminal, from the project root:

```powershell
flutter --version
flutter pub get
flutter analyze
flutter test
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000
```

Choose a running emulator/device when Flutter asks. To launch an Android emulator, start one from Android Studio's Device Manager first. The debug APK and walkthrough video are saved in `artifacts/`.

If `flutter pub get` reports that it cannot create symlinks, turn on Windows Developer Mode in Settings > System > For developers, then rerun `flutter pub get`.

## Folder structure

```text
lib/
  app/                    App root and route configuration
  core/
    di/                    Central dependency construction
    location/             Location services and geofence utilities
    network/               HTTP client and connectivity utilities
    theme/                 Theme data and ThemeCubit
    utils/                 Small shared helpers
  data/
    datasources/
      local/              SQLite and local cache implementations
      remote/             Dio API clients
    models/                JSON/database serialization models
    repositories/          Implementations of domain contracts
  domain/
    entities/              Framework-independent business objects
    repositories/          Abstract data contracts
    usecases/               Single business actions
  presentation/
    attendance/            Attendance screen, BLoC and sync controls
    dashboard/             Dashboard screen and BLoC
    leave/                 Leave screen and BLoC
    profile/               Employee profile screen and Cubit
    shell/                  Shared four-tab navigation shell
  main.dart                 Flutter entry point
test/                       Flutter unit and widget tests
mock_api/                   Node.js mock API (Phase 2)
```

Dependencies point inward: presentation calls domain use cases; domain declares repository interfaces without importing Flutter plugins; data implements those interfaces. Core contains shared infrastructure. Feature business rules stay in domain/use cases, not widgets.

## Dependencies

| Package | Purpose |
| --- | --- |
| `flutter_bloc` | BLoC/Cubit state management for app features and theme. |
| `go_router` | Four destinations with a stateful bottom navigation shell. |
| `dio` | HTTP client for the mock API. |
| `sqflite`, `path` | SQLite storage and platform-safe database paths. |
| `geolocator`, `permission_handler` | Device position and location permission handling. |
| `connectivity_plus` | Detect network connectivity changes for synchronization. |
| `uuid` | Unique IDs for attendance events. |
| `intl` | Date and time formatting. |
| `timezone` | IANA company timezone date calculations. |
| `equatable` | Value equality for entities and BLoC states. |
| `flutter_test` | Flutter's unit and widget test framework. |
| `bloc_test` | Test BLoC/Cubit state transitions. |
| `mocktail` | Mock dependencies in unit and BLoC tests. |
| `sqflite_common_ffi` | Run SQLite persistence tests on the host test runner. |
| `flutter_lints` | Recommended Dart and Flutter static analysis rules. |
| `cupertino_icons` | Cupertino icon glyphs when a platform-style icon is needed. |

`pubspec.lock` records the resolved package versions. Keep it with the project so each developer and build uses the same dependency versions.

## App flow

- `main.dart` creates the app-wide `ThemeCubit` and provides it above `RebsApp`.
- `app/app.dart` listens to theme state and builds `MaterialApp.router`.
- `app/router.dart` defines Dashboard, Attendance, Leave, and Profile branches.
- `presentation/shell/app_shell.dart` displays the navigation bar and keeps each branch's navigation state.
- `core/theme/app_theme.dart` defines the light and dark Material 3 navy/teal themes; `theme_cubit.dart` selects light, dark, or system mode.
- Each destination is backed by its feature state manager and repository contracts.

## Main app entry points

```text
pubspec.yaml
pubspec.lock
lib/main.dart
lib/app/app.dart
lib/app/router.dart
lib/core/theme/app_theme.dart
lib/core/theme/theme_cubit.dart
lib/presentation/shell/app_shell.dart
test/widget_test.dart
```

Feature screens, repositories, use cases and tests live in the directories shown above.

## Phase 2: mock API

The Node.js and Express API lives in `mock_api/`. Its setup, route contract, mock scenarios, and PowerShell/cURL examples are in [mock_api/README.md](mock_api/README.md). Run `npm install`, `npm test`, and `npm start` from that directory. The backend tests cover seeded data, attendance ordering/idempotency/geofence, leave validation, and failure scenarios.

## Phase 3: Flutter data layer

The SQLite schema is created by `HrmsDatabase` and currently contains:

- `employees`: cached employee and office configuration.
- `attendance`: cached company-date attendance summaries.
- `attendance_events`: durable outbox with a unique event UUID, autoincrement sequence, coordinates, and Pending/Synced/Rejected state.
- `leave_balances` and `leave_requests`: offline display caches.
- `cache_metadata`: distinguishes a successfully cached empty response from data that has never loaded.

`HrmsRemoteDataSource` owns API serialization through Dio. `HrmsLocalDataSource` owns SQLite reads and writes. Repository implementations try the API first for read-only views, save successful responses locally, and return cached values after network failures. Leave submission calls the API directly and is never queued. `GetDashboardData` is the domain use case consumed by `DashboardBloc`. `AppDependencies` constructs the data sources and repositories once and provides them to the application.

Attendance events are inserted locally with `sync_status = pending` and an SQLite sequence before any network call. A unique constraint on `event_id` makes repeated local inserts harmless. The sync engine sends queued events sequentially and keeps retryable failures pending.

### Run the Flutter app with the mock API

Start the API as described in `mock_api/README.md`, then run the app from the project root:

```powershell
flutter pub get
flutter analyze
flutter test
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000
```

`10.0.2.2` is the Android emulator's route to the development computer. For an iOS simulator, use `--dart-define=API_BASE_URL=http://localhost:3000`. A physical device needs the computer's LAN IP. The API address is configurable; no production credentials are included.

SQLite tests use temporary database files, close and reopen them, and verify pending events retain their order. The current suite includes 22 Flutter tests; the mock API suite includes 5 Node tests.

## Phase 4: employee dashboard

`DashboardBloc` invokes `GetDashboardData`; the repository obtains the employee, company-timezone attendance snapshot, and leave balance through the repository contracts. The data repositories cache successful API responses and return cached data after network failures. The screen shows the employee ID and department, today's check-in state and elapsed time, casual and sick balances, and the five most recent attendance rows. It has a loading skeleton, retryable error, empty history state, pull-to-refresh, and an offline cache banner.

The app starts the BLoC when the Dashboard route opens. The widget test uses a deliberately delayed repository to verify that the loading state is visible. On-device verification against the local Express API is documented with the Phase 3 run commands above.

## Phase 5: attendance and office geofence

`RecordAttendanceAction` applies the company-date check-in/check-out rules, obtains the device position, measures the distance to the employee's configured office, and only then writes a UUID attendance event with Pending status to SQLite. Pending events are included when checking the current day's local state, so an offline check-in can be followed by a valid offline check-out without waiting for the server. A second check-in, checkout without a check-in, a repeated checkout, or a location outside the configured radius is rejected before an event is written.

`LocationService` checks/request location permission, reports denied and permanently denied permission separately, checks whether device location is enabled, and applies a timeout to GPS acquisition. The screen offers app/location settings links when those are the cause. Android and iOS permission descriptions are configured in their platform manifests.

For an Android emulator, set a mock GPS location at the sample office in Android Studio's **Extended Controls > Location** before trying attendance. The demo office is `12.9716, 77.5946` (Bengaluru).

The coordinates and radius come from `GET /employee/me`, so reviewers can change them in `mock_api/server.js`. A production API must repeat geofence, employee/day uniqueness, event ordering, and checkout dependency validation on the server; client GPS and clocks can be modified.

Tests cover checkout without check-in, duplicate check-in, checkout after a locally pending check-in, outside-geofence rejection, UUID creation, and location failure without event creation.

## Phase 6: offline attendance synchronization

`SyncPendingAttendanceEvents` reads pending events in SQLite insertion order and sends one request at a time. It updates an event to Synced only after a successful server response. A timeout, connection loss, HTTP 408/429, or server error stops the queue and leaves that event and all later events pending. The next retry uses the original UUID; the mock API returns the saved response for a previously accepted UUID, covering the ambiguous-timeout case.

Permanent 4xx responses, including 409 conflicts and 422 validation errors, mark the event Rejected with the server message. If a check-in is rejected, any queued check-out that depends on it is also marked Rejected. Events remain in SQLite for review; sync never deletes an outbox row. The single app-wide `AttendanceSyncCubit` prevents overlapping sync runs, attempts sync when a network interface becomes available, and exposes the manual **Sync now** action in the Attendance screen. Connectivity signals can be optimistic; the HTTP result determines whether an event actually syncs.

Tests exercise sequential ordering, timeout retry with the same UUID, dependent checkout rejection, server-error queue stopping, and concurrent sync prevention.

## Phase 7: leave management

The Leave tab loads leave balances and requests through `LeaveBloc`. Successful GET responses are cached in SQLite, so the list and balance stay available offline. The application form accepts casual or sick leave, a start/end date and a reason. The pure `ValidateLeaveRequest` use case checks past or reversed dates, at least 10 non-whitespace reason characters, inclusive calendar-day totals, available balance, and overlap with Pending or Approved requests.

Leave requests are sent directly to `POST /leave/requests`; they are not placed in an offline outbox. The API remains the authority and can reject a request if its data changed since the cached view. On success the app refreshes the balance and request list. Server errors are shown to the user, while previously cached requests remain readable offline.

Run the leave rules tests with `flutter test test/domain/validate_leave_request_test.dart`. They cover inclusive days, over-balance requests, overlap with Pending and Approved requests, invalid dates, past dates, and trimmed reason length. Run the app with the Phase 3 command and select **Leave** in the bottom navigation.

## Employee profile

The Profile tab loads the same employee record used by the dashboard and attendance feature, including contact details, department, manager, and office. It uses the employee repository, so a previously fetched profile remains visible from SQLite when the API is unavailable. Use pull-to-refresh or the refresh icon to request updated details.

## Build and demo artifacts

The debug APK and emulator walkthrough are in [artifacts/rebs-hrms-debug.apk](artifacts/rebs-hrms-debug.apk) and [artifacts/rebs-hrms-demo.mp4](artifacts/rebs-hrms-demo.mp4). Rebuild the emulator-configured APK with:

```powershell
flutter build apk --debug --dart-define=API_BASE_URL=http://10.0.2.2:3000
```

## Assumptions and limitations

- Employee, office, timezone, and leave entitlement values are demo values in `mock_api/server.js`; replace them with assignment-provided values if they differ.
- The mock API stores state and idempotency results in memory. Restarting Node resets submitted demo records.
- Automatic attendance sync runs while the app process is open and the network returns; no background job runs after the operating system terminates the app.
- The demo API has no authentication and is for local development only. A production service must authenticate employees and validate attendance and leave policy independently.
- Set emulator GPS with Android Studio Extended Controls for this emulator image.

## Work log and AI disclosure

Implementation was completed in stages and verified with automated Flutter and Node tests. Exact hands-on time was not tracked. AI assistance was used to draft and revise application code, tests, and documentation; implementation and test results were reviewed in this project workspace.
