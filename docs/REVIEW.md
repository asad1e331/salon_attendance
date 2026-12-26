# Quality and security review

Reviewed on 2026-12-26 against commit `11bd4ae`. Scope: this repository (app, mock server, build files). Status words: **Fixed** (changed in the review commit), **OK** (checked, nothing to do), **Limit** (known and not fixed, also listed in the README).

The fixes were made by reading the code and the build files. Re-run `flutter analyze` and `flutter test` after pulling them.

## Secrets

| # | Check | Finding | Status |
| --- | --- | --- | --- |
| S1 | Keys, passwords or tokens in tracked files | None. The only hits for "secret" or "keystore" are comments in `android/.gitignore`. | OK |
| S2 | Signing files tracked (`*.jks`, `*.keystore`, `key.properties`, `.env`) | None tracked. They are now ignored in the root `.gitignore` too, not only in `android/`. | Fixed |
| S3 | Credentials inside the server URL | `API_URL` with a user:password part is now rejected. | Fixed |
| S4 | Release signing | The release APK is signed with the **debug key** (the Flutter default). It installs, but cannot go to the Play Store and is not a trusted identity. See "Signing" in the README. | Limit |
| S5 | App id | Still the placeholder `com.example.salon_attendance`. Change before a store release. | Limit |
| S6 | Data on the phone | Hive boxes are not encrypted. They hold staff names and check-in times only, no passwords. | Limit |
| S7 | CI secrets | The workflows use no secrets. The one user-supplied value (`api_url`) is passed through an environment variable, not pasted into the shell script. | OK |

## Input checks

| # | Check | Finding | Status |
| --- | --- | --- | --- |
| I1 | Server replies that are malformed or the wrong shape | Typed parsing turns them into `BadResponseException` ("The server sent data the app could not read"). Now covered by `test/api_client_test.dart`. | OK |
| I2 | Leave id placed in the URL | It came from the server and was inserted as is. Now percent-encoded, so `a/b?x=1` cannot change the path or add a query. Tested. | Fixed |
| I3 | `API_URL` setting | Was not checked. Now must be `http(s)://host[:port]` with no user info, query or fragment, and fails at start with a clear message. Tested in `test/config_test.dart`. | Fixed |
| I4 | Check-in for an unknown person | The provider only accepts ids from the loaded staff list. | OK |
| I5 | Mock server: check-in body | Accepted any id text and any date. Now the id must be 1-64 letters, digits or dashes, the time must not be more than 5 minutes in the future, and the body is limited to 10 KB. Bad input gets 400. | Fixed |
| I6 | Mock server: who can connect | It listened on **all network interfaces with no login**. Now it listens on this computer only. `--lan` turns on network access on purpose. | Fixed |
| I7 | Mock server: `Access-Control-Allow-Origin: *` | Open CORS. Fine for a local development tool, wrong for a real API. | Limit |
| I8 | Who may approve leave | There is no login, so anyone using the app can approve or reject. This is the biggest gap before real use. | Limit |

## Errors and logging

| # | Check | Finding | Status |
| --- | --- | --- | --- |
| L1 | Are errors logged at all | **No.** The code had no logging. Failures only showed as messages on screen. | Fixed |
| L2 | What is logged now | `lib/logging.dart` writes to `dart:developer`: every failed API call (method, path, status or error type), parse failures, local save failures and uncaught Flutter or async errors. | Fixed |
| L3 | A silent `catch (_)` | Saving a check-in on the phone swallowed its error. It is now logged and still shows "Could not save on this phone". | Fixed |
| L4 | Sensitive data in logs | Request and response bodies, names and ids are not logged. Leave ids are logged as `:id`. | OK |
| L5 | Where the logs go | They show in `flutter run`, `flutter logs` and DevTools. A release build has no log sink and there is no crash reporting service. Add Sentry or Crashlytics for production. | Limit |

## Android release build

| # | Check | Finding | Status |
| --- | --- | --- | --- |
| A1 | Internet permission | `INTERNET` was declared only in the debug and profile manifests. A **release APK could not reach any server**. Added to the main manifest. | Fixed |
| A2 | Plain `http://` | Android 9+ blocks it by default. Debug and profile builds now allow it, so the mock server works. Release builds do not, so a real server needs `https://`. | Fixed |

## Re-run these checks

```bash
# secrets: expect only the comment lines in android/.gitignore and docs
git ls-files | xargs grep -nEi "(api[_-]?key|secret|passw(or)?d|bearer|BEGIN (RSA|PRIVATE)|AKIA[0-9A-Z]{16})"
# signing or env files: expect no output
git ls-files | grep -E "\.(jks|keystore)$|key\.properties|(^|/)\.env"
# permission in the release manifest: expect one line
grep -n INTERNET android/app/src/main/AndroidManifest.xml
flutter analyze
flutter test
```
