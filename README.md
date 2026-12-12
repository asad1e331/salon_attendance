# Salon Attendance

Flutter app for salon staff check-in: today's attendance, staff list and a check-in button.

## Run

```bash
flutter create . --project-name salon_attendance   # first time only: adds platform folders
flutter pub get
dart run tool/mock_server.dart                     # terminal 1
flutter run                                        # terminal 2
```

On a real phone (same Wi-Fi as the computer):
`flutter run --dart-define=API_URL=http://YOUR_PC_IP:8080`

Tests: `flutter test`

## Structure

| Folder | Purpose |
| --- | --- |
| `lib/api` | `ApiClient` (http) and typed errors |
| `lib/models` | `Staff`, `AttendanceRecord` |
| `lib/providers` | `AttendanceProvider`: all fetching and state |
| `lib/screens`, `lib/widgets` | UI that reads from the provider |
| `tool` | Mock API server |

## Bad connections

- A person is shown as checked in only after the server confirms it.
- A failed or timed-out check-in says "Not confirmed" and offers Retry. Repeating it cannot create a second record.
- If a refresh fails, the old list stays with a banner showing when it was loaded.
- The provider does not notify listeners after it is disposed.

## Screenshots

| Loading | Error | Empty |
| --- | --- | --- |
| ![Loading](screenshots/loading.png) | ![Error](screenshots/error.png) | ![Empty](screenshots/empty.png) |

## Not included

Offline queue for check-ins, login, check-out and persistent storage on the server.
