# Salon Attendance

Flutter app for salon staff check-in: today's attendance, staff list, a check-in button, and leave requests that a manager can approve or reject.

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
| `lib/models` | `Staff`, `AttendanceRecord`, `LeaveRequest` |
| `lib/providers` | `AttendanceProvider` (fetching, syncing) and `LeaveProvider` (leave list and decisions) |
| `lib/storage` | Local store (Hive) for pending check-ins and cache |
| `lib/screens`, `lib/widgets` | UI that reads from the provider |
| `tool` | Mock API server |
| `docs/adr` | Architecture decisions |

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

## Leave requests

The calendar icon on the home screen opens the leave list. A badge shows how many requests are waiting.

**Architecture decision:** [ADR 1: Provider vs Riverpod](docs/adr/0001-provider-vs-riverpod.md) explains why this uses Provider, and what that costs.

1. The app loads `GET /leave`. Waiting requests are shown first, then decided ones.
2. The manager taps **Approve** or **Reject** on a waiting request. A spinner replaces the buttons while it is sent (`PATCH /leave/<id>`).
3. The list changes only after the server confirms. Then a message such as "Ayesha Khan: leave approved." appears and the badge count drops.
4. If sending fails, the request stays waiting and the message says "Not saved", so the manager can tap again.
5. If someone else already decided it the other way, the server answers 409. The app reloads the list and says so.

Unlike check-ins, leave decisions are **not** queued offline: a manager decision that only exists on one phone could disagree with what others see, so it needs a connection.

## Leave test

1. Run `dart run tool/mock_server.dart --reset` (this restores 3 waiting and 1 approved sample request, and clears check-ins), then open the app.
2. Tap the calendar icon. Expected: 3 waiting requests first, badge shows 3.
3. Approve one. Expected: message, status changes to Approved, badge shows 2, and the server prints `leave approved`.
4. Reject another. Expected: the same, with Rejected.
5. Open http://localhost:8080/leave. Expected: statuses match the app.
6. Stop the server and tap Approve on the last one. Expected: "Not saved. Cannot reach the server...", and it stays waiting.

**Result:** _not run yet (write what happened and the date)._

## Screenshots

| Loading | Error | Empty |
| --- | --- | --- |
| ![Loading](screenshots/loading.png) | ![Error](screenshots/error.png) | ![Empty](screenshots/empty.png) |

## Not included

Login, check-out, and syncing while the app is closed. There is no login, so the app cannot tell a manager from other staff: anyone using this build can approve or reject leave. Leave does not affect check-ins.
