# REBS HRMS Mock API

In-memory Express API used by the REBS HRMS Flutter assignment. It provides employee, attendance, and leave endpoints with predictable demo data and request-level failure scenarios. Restarting the Node process resets mutations to the seeded demo state.

## Requirements and setup

- Node.js 20 or newer and npm

From this folder in PowerShell:

```powershell
npm install
npm test
npm start
```

`npm test` runs the API checks with Node's built-in test runner. The tests start the Express app on a temporary local port; no database or extra test package is needed.

The service listens on `http://localhost:3000`. Set a different port with `$env:PORT = '3001'` before `npm start`. In the Android emulator, use `http://10.0.2.2:3000`; on a physical phone, use the computer's LAN IP address and ensure both devices can reach each other.

The default demo office uses the submitted GPS location (`10.0211, 76.9424`) with a 200 metre geofence. For local testing, configure another office location with environment variables before starting the server. In PowerShell:

```powershell
$env:OFFICE_LATITUDE = '12.3456'
$env:OFFICE_LONGITUDE = '78.9012'
$env:OFFICE_RADIUS_METERS = '200'
$env:OFFICE_NAME = 'Demo Office'
$env:OFFICE_ADDRESS = 'Local test location'
npm start
```

Replace the example coordinates with your approximate device location; you can get coordinates from a map app. These settings affect the mock API's employee response and geofence validation. Restart the server after changing them, then refresh the employee data in the app. The server uses the `Asia/Kolkata` company timezone. Avoid committing personal coordinates or real location details.

## Endpoints

All successful responses use `{ "success": true, "data": ... }`. Errors use `{ "success": false, "error": { "code": ..., "message": ..., "details": ... } }`.

| Method and path | Purpose | Success status |
| --- | --- | --- |
| `GET /health` | Readiness and configured timezone | 200 |
| `GET /employee/me` | Employee profile and office configuration | 200 |
| `GET /attendance?month=YYYY-MM` | Up to 30 attendance records for an optional month plus today's state | 200 |
| `POST /attendance/events` | Record one check-in or check-out | 201, or 200 when an event UUID is replayed |
| `GET /leave/balance` | Casual and sick leave totals, usage, and available days | 200 |
| `GET /leave/requests` | Seeded and submitted leave requests | 200 |
| `POST /leave/requests` | Submit a validated leave request | 201 |

### Attendance event body

```json
{
  "eventId": "96f2d8b1-5fe4-4c94-b543-27d93cab20c2",
  "type": "check_in",
  "timestamp": "2026-12-16T03:30:00.000Z",
  "localDate": "2026-12-16",
  "latitude": 10.0211,
  "longitude": 76.9424
}
```

`eventId` must be a UUID and is the idempotency key. Repeating an accepted request with that UUID returns the original result with `replayed: true`, without applying it twice. A new UUID for a second check-in that day returns 409. Check-out before check-in also returns 409. Coordinates outside the configured office radius return 422.

### Leave request body

```json
{
  "type": "casual",
  "startDate": "2026-12-28",
  "endDate": "2026-12-29",
  "reason": "Family commitment out of town"
}
```

`type` is `casual` or `sick`. Dates are inclusive calendar days. The server rejects invalid or past dates, reversed ranges, reasons under 10 trimmed characters, insufficient available balance, and overlap with a pending or approved request.

## Test with PowerShell

Run the server in one terminal. In a second terminal, from any folder:

```powershell
$base = 'http://localhost:3000'
Invoke-RestMethod "$base/health"
Invoke-RestMethod "$base/employee/me" | ConvertTo-Json -Depth 6
Invoke-RestMethod "$base/attendance" | ConvertTo-Json -Depth 6
Invoke-RestMethod "$base/leave/balance" | ConvertTo-Json -Depth 6
Invoke-RestMethod "$base/leave/requests" | ConvertTo-Json -Depth 6
```

Submit a valid leave request:

```powershell
$start = (Get-Date).Date.AddDays(30).ToString('yyyy-MM-dd')
$end = (Get-Date).Date.AddDays(31).ToString('yyyy-MM-dd')
$leave = @{ type = 'casual'; startDate = $start; endDate = $end; reason = 'Family commitment out of town' } | ConvertTo-Json
Invoke-RestMethod -Method Post -Uri "$base/leave/requests" -ContentType 'application/json' -Body $leave
```

Submit a check-in at the demo office, then repeat the same request body to see the idempotent replay response:

```powershell
$event = @{
  eventId = [guid]::NewGuid().ToString()
  type = 'check_in'
  timestamp = [DateTimeOffset]::UtcNow.ToString('o')
  localDate = [DateTimeOffset]::Now.ToOffset([TimeSpan]::FromHours(5.5)).ToString('yyyy-MM-dd')
  latitude = 10.0211
  longitude = 76.9424
} | ConvertTo-Json
Invoke-RestMethod -Method Post -Uri "$base/attendance/events" -ContentType 'application/json' -Body $event
Invoke-RestMethod -Method Post -Uri "$base/attendance/events" -ContentType 'application/json' -Body $event
```

## Repeatable mock scenarios

Send `x-mock-scenario` on an individual request, or use `?scenario=...`. Omitting it uses normal success and validation behavior. The defaults are 2 seconds for `slow` and 15 seconds for `timeout`; override them with `MOCK_SLOW_DELAY_MS` and `MOCK_TIMEOUT_DELAY_MS`.

| Scenario | Behavior |
| --- | --- |
| `success` | Normal endpoint behavior. |
| `slow` | Delays the response for 2 seconds, then runs the endpoint. |
| `timeout` | Delays the response for 15 seconds so a client with a shorter timeout can exercise timeout handling. |
| `server_error` | Returns HTTP 500 with `MOCK_SERVER_ERROR`. Alias: `http_500`. |
| `duplicate_conflict` | `POST /attendance/events` returns HTTP 409. Alias: `duplicate_attendance_conflict`. |
| `leave_validation_rejection` | `POST /leave/requests` returns HTTP 422. |

Example scenario requests:

```powershell
Invoke-RestMethod "$base/employee/me?scenario=slow"
Invoke-RestMethod -Uri "$base/employee/me" -Headers @{ 'x-mock-scenario' = 'server_error' }
Invoke-RestMethod -Uri "$base/leave/balance" -Headers @{ 'x-mock-scenario' = 'timeout' }
```

`Invoke-RestMethod` raises an exception for simulated 4xx/5xx responses. In Postman, create a request for the endpoint, select **Headers**, add `x-mock-scenario` with one of the values above, and inspect the status and JSON body.

## cURL examples

These commands work in PowerShell when using `curl.exe` explicitly:

```powershell
curl.exe http://localhost:3000/employee/me
curl.exe http://localhost:3000/attendance
curl.exe http://localhost:3000/leave/balance
curl.exe http://localhost:3000/leave/requests

curl.exe -X POST http://localhost:3000/attendance/events `
  -H "Content-Type: application/json" `
  -d '{"eventId":"96f2d8b1-5fe4-4c94-b543-27d93cab20c2","type":"check_in","timestamp":"2026-12-16T03:30:00.000Z","localDate":"2026-12-16","latitude":10.0211,"longitude":76.9424}'

curl.exe -X POST http://localhost:3000/leave/requests `
  -H "Content-Type: application/json" `
  -d '{"type":"casual","startDate":"2026-12-28","endDate":"2026-12-29","reason":"Family commitment out of town"}'

curl.exe -H "x-mock-scenario: slow" http://localhost:3000/employee/me
curl.exe -H "x-mock-scenario: timeout" --max-time 3 http://localhost:3000/employee/me
curl.exe -H "x-mock-scenario: server_error" http://localhost:3000/employee/me
```

The sample check-in date above must be today's date in the configured company timezone. Generate a fresh UUID for each new attendance action. Reuse that UUID only when retrying the same logical event.

## Flutter base URL

- Android emulator: `http://10.0.2.2:3000`
- iOS simulator: `http://localhost:3000`
- Physical device: `http://<computer-lan-ip>:3000`

For Android HTTP development, the Flutter app is configured to permit cleartext traffic to this local mock service. Do not use these demo coordinates or the unauthenticated in-memory API as a production attendance service.
