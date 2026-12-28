# Testing

Three layers prove the app: pure Dart tests, Flutter widget tests, and an
on-device end-to-end flow on an Android 14 emulator through GitHub Actions.

## 1. Static analysis and unit/widget tests

```bash
flutter analyze
flutter test test/
```

| File | Coverage |
| --- | --- |
| `test/predictor_test.dart` | charging / discharging rate learning, session reset, defaults, all estimate modes |
| `test/insights_test.dart` | charging session grouping, summaries, status duration, filters, chart ranges |
| `test/format_test.dart` | durations, temperatures, units, alarm titles, notification lines, CSV, backup round-trip |
| `test/models_test.dart` | snapshot / log / alarm / settings JSON round-trips, label mapping |
| `test/controller_test.dart` | controller init, broadcasts, alarms, settings, history, backup/restore |
| `test/app_widget_test.dart` | dashboard, navigation, history UI, alarm presets/editor/ringing banner, settings, preview, backup/restore, help |

Widget tests load the bundled Sora and Manrope fonts and run at a phone-sized
viewport (411 × 914 dp).

## 2. Emulator end-to-end flow

Workflow: `.github/workflows/android-e2e.yml` (jobs `unit` and `e2e`).

The `e2e` job builds the real debug APK, boots a Pixel 6 AVD (API 34,
`google_apis`, x86_64, KVM) and runs `scripts/ci_e2e.sh`.

### Integration flow

`integration_test/app_flows_test.dart` drives the real app and native monitor:

1. **Dashboard** — sets the emulator battery to 76% charging, checks the live
   gauge and forecast, scrolls through vitals.
2. **Real battery walk** — unplugs at 46% (amber gauge), plugs in and climbs one
   point every ~12 s to 51%, giving the history log and estimator a real
   charging session over a minute long, then unplugs.
3. **History** — verifies the chart, the `46% → 51%` charging session and
   activity rows drawn from the real SQLite log.
4. **Alarms** — adds the Low battery preset (20%), opens the editor, switches
   it to a looping alarm, saves, drops the battery to 18% and waits for the
   native monitor to fire it. The in-app ringing banner is checked and Stop is
   tapped. Notification dumps are taken while the alarm is ringing and after it
   is stopped.
5. **Settings** — captures the live notification preview, switches to dark
   theme, changes the top notification line to Time in status, then captures
   the dark dashboard and history.

### Host watcher

The test runs inside the app and cannot call adb, so it writes markers to
logcat (tag `BBOT`) and `scripts/e2e_watcher.sh` reacts:

| Marker | Action |
| --- | --- |
| `E2E:BATTERY:level=46,status=3,plugged=unplug,temp=360,voltage=3920` | runs `adb shell dumpsys battery ...` |
| `E2E:SHOT:<name>` | pulls the in-app rendered PNG from `cache/e2e_shots/<name>.png` (falls back to `adb screencap`) |
| `E2E:DUMP:notifications:<name>` | saves `dumpsys notification --noredact` to `artifacts/notifications-<name>.txt` |
| `E2E:DONE` | stops the watcher |

The watcher also grants `POST_NOTIFICATIONS` every couple of seconds while the
test build is being installed so the system prompt never covers the UI.

### Native checks after the flow

`scripts/ci_e2e.sh` then installs the saved debug APK the way a user would,
walks the battery from 64% to 61% with the app in the background, and checks:

- `MonitorService` is running as a foreground service
- the ongoing notification exists on channel `bb_monitor` and shows 61%
- `batterybot.db` exists and contains the logged levels down to 61
- both widget providers are registered
- `scripts/ui_widget_e2e.py` opens Settings, taps **Add BatteryBot Full
  widget**, confirms the launcher dialog, and reads the home screen back to
  confirm the widget shows `BATTERYBOT` and a live percentage
- logcat has no fatal exception for the app

### Artifacts

The `e2e-artifacts` upload contains:

- `screenshots/*.png` — one in-app frame per checkpoint (1080 × 2400)
- `integration-test.txt`, `watcher.log`, `battery-log.txt`, `logcat-test.txt`
- `notifications-ringing.txt`, `notifications-stopped.txt`, `notifications-final.txt`
- `batterybot.db`, `batterybot_prefs.xml`, `services-final.txt`, `checks.txt`
- `widget-home.png`, `home_ui.xml`, `appwidget.txt`, `final-screen.png`

## 3. Adding a flow step

1. Add UI keys to new widgets (tests locate controls by `Key`).
2. Drive it in `integration_test/app_flows_test.dart`; use `shot('NN_name')`
   for checkpoints and `mark('E2E:BATTERY:...')` for battery changes.
3. If the step needs a new host action, add a marker branch in
   `scripts/e2e_watcher.sh`.
4. Update the expected screenshot count in `scripts/ci_e2e.sh`.
