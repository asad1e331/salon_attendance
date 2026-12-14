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
| `lib/providers` | `AttendanceProvider`: fetching, syncing and state |
| `lib/storage` | Local store (Hive) for pending check-ins and cache |
| `lib/screens`, `lib/widgets` | UI that reads from the provider |
| `tool` | Mock API server |

## How offline check-in works

1. Tap **Check in**. The check-in is first written to the phone (Hive), with its own unique id.
2. It shows with a **Pending** badge. Then the app tries to send it.
3. If there is no connection, it stays on the phone, even if the app is closed.
4. The app tries again when the network comes back, when you pull to refresh, when it starts, and every 5 seconds while something is waiting. The timer is needed because `connectivity_plus` only knows about the phone's network, not whether the server is running.
5. When the server confirms, the badge disappears.

Every retry sends the same id, and the server also keeps only one record per person per day, so a retry cannot create a duplicate. Staff and attendance are cached, so the lists open without a connection (after one successful load).

## Offline test

1. Run `dart run tool/mock_server.dart --reset`, then open the app.
2. Stop the server (Ctrl+C) and check someone in. Expected: the record shows **Pending**.
3. Close and reopen the app. Expected: it is still there.
4. Start `dart run tool/mock_server.dart`. Expected: within about 5 seconds the badge clears, and the server prints `Saved check-in` once.
5. Open http://localhost:8080/attendance/today. Expected: one record.
6. Duplicate test: restart with `--drop-reply` and check in another person. Expected: `Saved check-in`, then `Already have check-in`, and still one record.

**Result:** _not run yet (write what happened and the date)._

## Screenshots

| Loading | Error | Empty |
| --- | --- | --- |
| ![Loading](screenshots/loading.png) | ![Error](screenshots/error.png) | ![Empty](screenshots/empty.png) |

## Not included

Login, check-out, and syncing while the app is closed.
