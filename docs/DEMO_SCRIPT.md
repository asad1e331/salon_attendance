# Demo script (2 to 3 minutes)

Use the web demo (link in the README) or `flutter run --dart-define=DEMO=true`. Both run on an in-app fake server, so nothing else needs to be started. The demo starts fresh each time it opens.

| Time | Do | Say |
| --- | --- | --- |
| 0:00 | Open the app. The home screen shows "No check-ins yet today." | "No login. It opens on today's attendance." |
| 0:15 | Tap **Check in**, then **Check in** next to Ayesha. Go back. | "Staff list. Her check-in shows with the time." |
| 0:45 | Tap the Wi-Fi icon in the top bar (it turns into the crossed Wi-Fi icon). | "This simulates the back room with no signal." |
| 0:55 | Check in Bilal. | "It is saved on the phone first and shows a **Pending** badge. Nothing is lost." |
| 1:20 | Tap the Wi-Fi icon again. | "When the connection returns it is sent once, and the badge clears. A retry uses the same id, so it can never be duplicated." |
| 1:45 | Tap the calendar icon (badge shows 3). Approve one request, Reject another. | "The manager sees leave requests. The list changes only after the server confirms, with a message." |
| 2:30 | Say the limits. | "No login yet, so anyone can approve. The README lists the other limits." |

Real server version: run `dart run tool/mock_server.dart`, stop it with Ctrl+C instead of using the Wi-Fi icon, and start it again to show the badge clearing.

## Recording

- Windows: `Win + G` (Xbox Game Bar), or OBS Studio. Record the browser or emulator window.
- Keep it under 3 minutes. Upload as unlisted on YouTube, or share a Google Drive link set to "anyone with the link can view".
- Paste the link in the README under "Demo".
- Take screenshots at the same time for the README: the loading spinner, the error card, the empty message, and the Pending badge.
