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

## Automated tests

```bash
flutter test
```

| File | What it checks |
| --- | --- |
| `test/helpers/fake_api_client.dart` | `FakeApiClient`: a scripted stand-in for `ApiClient` (no network). Like the real server it keeps one record per id and per person. |
| `test/attendance_provider_test.dart` | **Provider:** load success, load failure with a readable message, a failed refresh keeps old data. **Sync queue:** offline check-in stays pending and a second tap is ignored; a successful sync sends once (even with two overlapping syncs); a failed sync where the reply was lost retries with the same id and the server still has one record; a server error keeps it pending and recovers; several check-ins are sent in order; the network coming back triggers a send. |
| `test/state_widgets_test.dart` | **Widgets:** loading spinner, error card with a **Retry** button, Retry asks the server again and shows the list, and with saved data the error is a banner with Retry. |
| `test/perf/rebuild_count_test.dart` | Counts widget rebuilds (see below). |
| `test/widget_test.dart`, `test/leave_test.dart` | Earlier tests, using `http`'s `MockClient`. |

## Performance: rebuilds on the attendance screen

**Problem.** `TodayScreen` called `context.watch<AttendanceProvider>()` at the top of `build`. The provider notifies on every load (once when the loading bar appears, once when data arrives), so every refresh rebuilt the whole screen: `Scaffold`, `AppBar`, the leave button and the Check in button, none of which show attendance data.

**Fix** (`lib/screens/today_screen.dart` only). `TodayScreen.build` no longer listens to anything. The listening moved into three small private widgets (`_LeaveButton`, `_RecordList`, `_CheckInButton`), and the rest is `const`. The list was already a `ListView.builder`, so only rows that fit on screen are built.

**How to measure.** The same steps before and after the fix (to get "before", restore the old `today_screen.dart` with `git stash` or `git checkout <old commit> -- lib/screens/today_screen.dart`):

1. Rebuild counts, repeatable. `flutter test test/perf/rebuild_count_test.dart`. It loads 30 check-ins, does 10 refreshes and prints a table. It uses the same hook as DevTools' "Track widget rebuilds". Before the fix the last three `expect` lines fail (the table is printed first); after the fix they pass.
2. Rebuild counts in DevTools. `dart run tool/mock_server.dart`, then `flutter run --profile` on a device. Open DevTools, Flutter Inspector, turn on **Track widget rebuilds**. Pull to refresh 10 times on the attendance screen and read the rebuild counts for `TodayScreen`, `Scaffold` and `ListTile`.
3. Time to first paint. `flutter run --profile --trace-startup`, then read `timeToFirstFrameRasterizedMicros` in `build/start_up_info.json`. The attendance screen is the home screen, so this is the time until it is first painted. Repeat 5 times and take the median.

**Results.** Test rows come from `flutter test test/perf/rebuild_count_test.dart` (30 check-ins, 10 refreshes, same mock data before and after). DevTools rows: same steps, same device.

| Measurement | Before | After |
| --- | --- | --- |
| `TodayScreen` rebuilds, 10 refreshes (test) | 20 | 0 |
| `Scaffold` rebuilds, 10 refreshes (test) | 20 | 0 |
| `AppBar` rebuilds, 10 refreshes (test) | 20 | 0 |
| `FloatingActionButton` rebuilds, 10 refreshes (test) | 20 | 0 |
| `ListTile` rebuilds, 10 refreshes (test) | 300 | 300 |
| `Scaffold` rebuilds, 10 refreshes (DevTools) | _fill in_ | _fill in_ |
| Time to first frame, median of 5 (`--trace-startup`) | _fill in_ ms | _fill in_ ms |

The frame around the list (`TodayScreen`, `Scaffold`, `AppBar`, `FloatingActionButton`) went from 80 rebuilds in 10 refreshes to 0, because they no longer listen to the provider. The list rows still rebuild on every notification because they are the part that shows the data. The next step would be to rebuild them only when a record actually changes.

## Screenshots

| Loading | Error | Empty |
| --- | --- | --- |
| ![Loading](screenshots/loading.png) | ![Error](screenshots/error.png) | ![Empty](screenshots/empty.png) |

## Not included

Login, check-out, and syncing while the app is closed. There is no login, so the app cannot tell a manager from other staff: anyone using this build can approve or reject leave. Leave does not affect check-ins.
