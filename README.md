# Salon Attendance

Flutter app for salon staff. It opens on today's attendance, has a staff list with a check-in button that **works without a connection**, and a leave list where a manager can approve or reject requests.

## Demo

- **Live web demo:** https://asad1e331.github.io/salon_attendance/ (runs on an in-app fake server, no backend needed; the Wi-Fi icon in the top bar simulates losing the connection).
- **Screen recording (2-3 min):** _add the link here after recording, see [docs/DEMO_SCRIPT.md](docs/DEMO_SCRIPT.md)_.
- **Android APK:** from the **Actions** tab, run **Release APK** and download `salon-attendance-apk`. Or build it yourself (see Build).

## Quick start

You need Flutter **3.47.9** (stable, Dart 3.13) or newer, and for Android a JDK 17 or newer. Install Flutter in a folder **without spaces** in its path.

```bash
git clone https://github.com/asad1e331/salon_attendance.git
cd salon_attendance
flutter pub get
flutter test
```

Pick one way to run the app:

| Mode | Commands | When to use |
| --- | --- | --- |
| **Demo** (no server) | `flutter run --dart-define=DEMO=true` (add `-d chrome` for web) | Quick look, screen recording |
| **Mock API** | Terminal 1: `dart run tool/mock_server.dart`<br>Terminal 2: `flutter run` | Developing, testing offline sync with a real server that can be stopped |
| **Real API** | `flutter run --dart-define=API_URL=https://your.server` | Production. The server must implement the endpoints below |

Mock API and a device:

- **Android emulator or Chrome or desktop:** nothing to set. The app uses `10.0.2.2:8080` on Android and `localhost:8080` elsewhere.
- **Phone with a USB cable (best):** `adb reverse tcp:8080 tcp:8080`, then `flutter run --dart-define=API_URL=http://localhost:8080`.
- **Phone on the same Wi-Fi:** start the server with `--lan`, then `flutter run --dart-define=API_URL=http://YOUR_PC_IP:8080`. `--lan` opens the server to your whole network with no login, so use it only on a network you trust.

### Settings

| Setting | How | Meaning |
| --- | --- | --- |
| `API_URL` | `--dart-define=API_URL=...` | Server address. Must be `http://` or `https://`, no user:password. Release builds need `https://` |
| `DEMO` | `--dart-define=DEMO=true` | Use the in-app fake server instead of a network |

## Mock API

`dart run tool/mock_server.dart [flags]`. Data is kept in temp files, so it survives a restart.

| Flag | Effect |
| --- | --- |
| `--reset` | Clear check-ins and restore the 4 sample leave requests |
| `--slow` | Wait 5 seconds before every reply (to see the loading state) |
| `--drop-reply` | Save each check-in but answer the first try with an error (tests duplicates) |
| `--lan` | Accept connections from other devices, not just this computer |

### Endpoints

All bodies are JSON. Times are UTC ISO 8601. Dates are `YYYY-MM-DD`.

| Method and path | Body | Success | Errors |
| --- | --- | --- | --- |
| `GET /staff` | | `200` `[{"id","name","role"}]` | |
| `GET /attendance/today` | | `200` `[{"id","staffId","staffName","checkedInAt"}]` | |
| `POST /attendance` | `{"id","staffId","checkedInAt"}` (`id`: 1-64 letters, digits or `-`) | `200` the record. Sending the same `id` again, or the same person on the same day, returns the existing record and creates nothing | `400` invalid, `404` unknown staff |
| `GET /leave` | | `200` `[{"id","staffId","staffName","startDate","endDate","reason","status"}]`, `status` is `pending`, `approved` or `rejected` | |
| `PATCH /leave/{id}` | `{"status":"approved"}` or `{"status":"rejected"}` | `200` the request. Repeating the same decision is fine | `400` invalid, `404` unknown, `409` already decided the other way |

## Build

```bash
# Android APK (build/app/outputs/flutter-apk/app-release.apk)
flutter build apk --release --dart-define=DEMO=true                      # standalone demo
flutter build apk --release --dart-define=API_URL=https://your.server    # real server

# Web (build/web)
flutter build web --release --base-href "/salon_attendance/" --dart-define=DEMO=true
```

**Signing.** The release APK is signed with the debug key (the Flutter default). It installs for testing but cannot go to the Play Store. For a store release, create a keystore, keep it and `android/key.properties` **out of git** (both are already ignored), change `applicationId` in `android/app/build.gradle.kts`, and add a release `signingConfig` there. See https://docs.flutter.dev/deployment/android.

**Automatic builds** (`.github/workflows`):

| Workflow | When | Does |
| --- | --- | --- |
| `ci.yml` | every push and pull request | `flutter analyze` and `flutter test` |
| `deploy-web.yml` | push to `main` | builds the web demo and publishes it to GitHub Pages. One-time setup: repo **Settings > Pages > Source: GitHub Actions** |
| `release-apk.yml` | **Run workflow** button, or a `v*` tag | builds the APK and uploads it (tags also attach it to a GitHub Release) |

## Structure

| Folder | Purpose |
| --- | --- |
| `lib/api` | `ApiClient` (http) and typed errors |
| `lib/models` | `Staff`, `AttendanceRecord`, `LeaveRequest` |
| `lib/providers` | `AttendanceProvider` (fetching, syncing) and `LeaveProvider` (leave list and decisions). All state and fetching live here; widgets only read |
| `lib/storage` | Local store (Hive) for pending check-ins and cache |
| `lib/demo` | In-app fake server used by demo mode |
| `lib/screens`, `lib/widgets` | UI |
| `lib/config.dart`, `lib/logging.dart` | `API_URL` check, logging |
| `tool` | Mock API server |
| `docs` | [ADR 1: Provider vs Riverpod](docs/adr/0001-provider-vs-riverpod.md), [quality and security review](docs/REVIEW.md), [demo script](docs/DEMO_SCRIPT.md) |

## How offline check-in works

1. Tap **Check in**. The check-in is first written to the phone (Hive), with its own unique id.
2. It shows with a **Pending** badge. Then the app tries to send it.
3. If there is no connection, it stays on the phone, even if the app is closed.
4. The app tries again when the network comes back, when you pull to refresh, when it starts, and every 5 seconds while something is waiting. The timer is needed because `connectivity_plus` only knows about the phone's network, not whether the server is running.
5. When the server confirms, the badge disappears.

Every retry sends the same id, and the server also keeps only one record per person per day, so a retry cannot create a duplicate. Staff and attendance are cached, so the lists open without a connection (after one successful load).

## Leave requests

The calendar icon on the home screen opens the leave list. A badge shows how many requests are waiting.

**Architecture decision:** [ADR 1: Provider vs Riverpod](docs/adr/0001-provider-vs-riverpod.md) explains why this uses Provider, and what that costs.

1. The app loads `GET /leave`. Waiting requests are shown first, then decided ones.
2. The manager taps **Approve** or **Reject** on a waiting request. A spinner replaces the buttons while it is sent (`PATCH /leave/<id>`).
3. The list changes only after the server confirms. Then a message such as "Ayesha Khan: leave approved." appears and the badge count drops.
4. If sending fails, the request stays waiting and the message says "Not saved", so the manager can tap again.
5. If someone else already decided it the other way, the server answers 409. The app reloads the list and says so.

Unlike check-ins, leave decisions are **not** queued offline: a manager decision that only exists on one phone could disagree with what others see, so it needs a connection.

## Tests

```bash
flutter test        # all tests
flutter analyze     # static checks
```

| File | What it checks |
| --- | --- |
| `test/helpers/fake_api_client.dart` | `FakeApiClient`: a scripted stand-in for `ApiClient` (no network). Like the real server it keeps one record per id and per person. |
| `test/attendance_provider_test.dart` | **Provider:** load success, load failure with a readable message, a failed refresh keeps old data. **Sync queue:** offline check-in stays pending and a second tap is ignored; a successful sync sends once (even with two overlapping syncs); a failed sync where the reply was lost retries with the same id and the server still has one record; a server error keeps it pending and recovers; several check-ins are sent in order; the network coming back triggers a send. |
| `test/state_widgets_test.dart` | **Widgets:** loading spinner, error card with a **Retry** button, Retry asks the server again and shows the list, and with saved data the error is a banner with Retry. |
| `test/api_client_test.dart` | **ApiClient:** server errors, 409, unreadable replies, no connection, timeout, and the leave id being encoded in the URL. |
| `test/config_test.dart` | `API_URL` accepts plain http(s) addresses and rejects the rest. |
| `test/demo_backend_test.dart` | The demo server behaves like the real one: no duplicate check-ins, nothing stored while offline, bad input refused, leave conflicts. |
| `test/perf/rebuild_count_test.dart` | Counts widget rebuilds (see Performance below). |
| `test/widget_test.dart`, `test/leave_test.dart` | Earlier tests, using `http`'s `MockClient`. |

### Manual test script

Run these against the mock API (`dart run tool/mock_server.dart --reset`). The demo recording covers the same steps.

1. **Offline check-in.** Stop the server (Ctrl+C) and check someone in. Expected: the record shows **Pending**.
2. Close and reopen the app. Expected: it is still there.
3. Start the server again. Expected: within about 5 seconds the badge clears and the server prints `Saved check-in` once. http://localhost:8080/attendance/today shows one record.
4. **Duplicates.** Restart the server with `--drop-reply` and check in another person. Expected: `Saved check-in`, then `Already have check-in`, and still one record.
5. **Leave.** Open the calendar icon. Expected: 3 waiting requests, badge 3. Approve one and reject another. Expected: a message each time, badge 1, and http://localhost:8080/leave shows the same statuses.
6. Stop the server and tap Approve on the last one. Expected: "Not saved. Cannot reach the server...", and it stays waiting.

**Last run:** _write the date, device and what happened (also anything that failed)._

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
| `Scaffold` rebuilds, 10 refreshes (DevTools) | not measured | not measured |
| Time to first frame, median of 5 (`--trace-startup`) | not measured | not measured |

The frame around the list (`TodayScreen`, `Scaffold`, `AppBar`, `FloatingActionButton`) went from 80 rebuilds in 10 refreshes to 0, because they no longer listen to the provider. The list rows still rebuild on every notification because they are the part that shows the data. The next step would be to rebuild them only when a record actually changes.

## Screenshots

| Loading | Error | Empty | Pending badge |
| --- | --- | --- | --- |
| ![Loading](screenshots/loading.png) | ![Error](screenshots/error.png) | ![Empty](screenshots/empty.png) | ![Pending](screenshots/pending.png) |

## Known limits

- **No login.** The app cannot tell a manager from other staff, so anyone using it can approve or reject leave. This is the first thing to add before real use.
- **Leave decisions need a connection.** Only check-ins are queued offline.
- **No sync while the app is closed.** Waiting check-ins are sent the next time the app opens.
- **No check-out**, and leave does not affect check-ins.
- **One mock server.** It keeps data in temp files, has open CORS and no login. It is a development tool, not a backend.
- **Release APK is signed with the debug key** and still uses the placeholder `com.example.salon_attendance` id (see Build).
- **Local data is not encrypted** (staff names and check-in times only).
- **Logs** go to `dart:developer` (visible while developing). There is no crash reporting in release builds.
- The demo's data is in memory and resets when the page is reloaded. Check-ins made offline stay on the device, as in the real app.

See [docs/REVIEW.md](docs/REVIEW.md) for the full review with findings.

## Troubleshooting

- **`'D:\Flutter' is not recognized`** or a native assets build failing: the Flutter folder has a space in its path. Move it to a path without spaces, for example `C:\src\flutter`.
- **`JAVA_HOME is set to an invalid directory`**: Flutter's own Java setting points to a JDK that no longer exists. Run `flutter doctor -v`, then `flutter config --jdk-dir=""` or set it to a valid JDK folder.
- **App on Android shows "Cannot reach the server"**: on an emulator the server must run on the same computer; on a phone follow "Mock API and a device" above.
