# BatteryBot Pro

![CI](../../actions/workflows/android-e2e.yml/badge.svg)

BatteryBot Pro is a battery monitor for Android: a live dashboard, history
insights, threshold alarms, a configurable ongoing notification and two home
screen widgets — all backed by a small foreground monitor that keeps working
when the app is closed.

This repository contains a ground-up rebuild of the app in Flutter with a
native Kotlin monitor, keeping the features people rely on and adding more.

## Download

Prebuilt release APK (51.0 MB, debug-signed, minSdk 26):

- [`dist/batterybot-pro-13.0.0.apk`](dist/batterybot-pro-13.0.0.apk)
- SHA-256: `b28b913be241fd0b9e198d4cc3a7596f1333e16c5ae48832b4162ca67d9771fc`
- Same application ID as BatteryBot Pro (`com.darshancomputing.BatteryIndicatorPro`),
  so it installs as an update over the Play Store version only if signatures
  match; otherwise uninstall the old app first (history is stored on the device
  in the app's private database and is removed with it).

## What it does

**Now** — a live dashboard

- Animated charge gauge that shifts from lime to amber to coral as the level falls
- Smart Forecast: time until full / empty using BatteryBot's estimator
  (Auto blends the last five minutes with a long-term average; Last 5 minutes,
  This session and Long-term average are selectable)
- Vitals grid: status, power source, health, technology, temperature, voltage,
  current and power (voltage × current), plus charge counter when the device
  reports it

**History** — what happened over time

- SQLite log written on every level or status change, pruned after a configurable age
- Level chart with 24 h / 7 d / 30 d / all ranges
- Charging sessions grouped automatically: gained %, duration and average speed
- Activity list grouped by day with status, temperature, voltage and power source
- Filters, newest/oldest order, CSV export and clear

**Alarms** — know when the battery needs you

- Conditions: becomes fully charged, charge drops below, charge rises above,
  temperature drops below, temperature rises above, health fails
- One-tap presets: Full charge, Low battery (20%), Charge limit (80%), Hot battery
- Two alert styles: **Notify** (one high-priority notification) and
  **Looping alarm** (alarm tone on the alarm stream plus vibration until you
  tap Stop, for up to five minutes)
- Per-alarm sound (alarm or notification tone), vibration and enabled state
- In-app ringing banner with Stop, and a dismissible notice after an alert fires
- Test button in the editor; alarms are evaluated by the native monitor even
  when the app is closed

**Ongoing notification** — your status at a glance

- Live preview in Settings while you adjust it
- Top and bottom lines: time remaining, vital signs, time in status or nothing
- Time-remaining style: Short, Normal or Full
- Status-bar icon families drawn for every level 0–100: Numbers, Compact, Battery
- Optional charging indicator, dynamic large icon and a progress bar
- Quiet low-importance channel; refreshes every battery change

**Settings**

- System / light / dark theme, Celsius / Fahrenheit
- Background monitor toggle, log age, start on boot behaviour
- Default alert style, sound and vibration for new alarms
- Back up settings and alarms as JSON, restore from a backup
- Battery-optimization shortcut, system battery usage, app notification settings
- Add BatteryBot Full and Circle widgets to the home screen

**Widgets**

- **BatteryBot Circle** — level in a colour-coded ring with state label
- **BatteryBot Full** — level, state, time estimate, temperature, voltage and bar
- Both update on every battery change through the foreground monitor

**Help & privacy**

- Built-in guide covering the dashboard, alarms, notification, history,
  widgets and keeping alerts reliable
- No accounts, no ads, no analytics; readings stay on the device

## Screenshots

| | |
| --- | --- |
| ![Dashboard](docs/screenshots/01_dashboard_charging.png) | ![History](docs/screenshots/05_history.png) |
| ![Alarms](docs/screenshots/07_alarms_preset_added.png) | ![Alarm editor](docs/screenshots/08_alarm_editor.png) |
| ![Ringing alarm](docs/screenshots/10_alarm_ringing.png) | ![Settings](docs/screenshots/12_settings_dark.png) |

All screenshots in `docs/screenshots/` are captured from the real debug APK on
an Android 14 emulator by the end-to-end flow (see [docs/TESTING.md](docs/TESTING.md)).

## Build and run

Requirements:

- Flutter 3.50.2 (Dart 3.14.2) with the Android toolchain
- Android SDK platform 36, build-tools 36.1.0
- JDK 17

```bash
# dependencies
flutter pub get

# run on a connected device / emulator
flutter run

# debug APK -> build/app/outputs/flutter-apk/app-debug.apk
flutter build apk --debug

# release APK -> build/app/outputs/flutter-apk/app-release.apk
flutter build apk --release
```

Release builds are signed with the debug key so `flutter run --release` works
out of the box. Supply your own signing configuration in `android/app/build.gradle.kts`
before distributing a release.

### Tests

```bash
flutter analyze
flutter test test/                 # unit, controller and widget tests
flutter test integration_test/ -d <device>   # on-device end-to-end flow
```

The emulator end-to-end flow and its host-side watcher are documented in
[docs/TESTING.md](docs/TESTING.md). In CI, `.github/workflows/android-e2e.yml`
runs the unit/widget tests and, on an Android 14 emulator, the full flow plus
native checks (service, notification, SQLite log, widget on the home screen).

### Regenerating artwork

All icons, status-bar icons, widget rings/bars and previews are generated and
checked in. To change them, edit `tools/gen_assets.py` and run:

```bash
python3 tools/gen_assets.py    # needs Pillow
```

## How it fits together

```
lib/
  main.dart                 app entry, theme wiring
  core/
    models.dart             snapshot, log entry, alarm, settings
    platform.dart           BatteryBridge + native MethodChannel/EventChannel
    fake_bridge.dart        in-memory bridge for tests
    app_controller.dart     state, snapshot stream, derived insights
    predictor.dart          Dart port of BatteryBot's time estimator
    insights.dart           charging sessions, summaries, status duration
    format.dart             formatting, CSV, backup/restore
  ui/
    theme.dart              palettes and Material 3 theme for light/dark
    kit.dart                cards, pills, settings rows, alarm banner
    battery_gauge.dart      animated gauge painter
    dashboard_page.dart     Now tab
    history_page.dart       chart, sessions, activity, CSV
    alarms_page.dart        presets and alarm list
    alarm_editor_page.dart  alarm editor with live preview
    settings_page.dart      grouped settings and notification preview
    help_page.dart          built-in guide
    home_shell.dart         bottom navigation

android/app/src/main/kotlin/com/darshancomputing/BatteryIndicatorPro/
  MainActivity.kt           Flutter host, channel methods, battery stream
  BatterySnapshot.kt        parses Android battery extras + BatteryManager props
  SettingsStore.kt          SharedPreferences config and runtime keys
  AppDatabase.kt            SQLite: logs + alarms
  MonitorService.kt         foreground monitor: logging, notification, ETA
  AlarmEngine.kt            threshold evaluation, notify / looping alarms
  AppNotifications.kt       channels, pending intents, sound URIs
  NotificationArt.kt        dynamic large icon for the ongoing notification
  Format.kt                 native text formatting for notifications/widgets
  Widgets.kt                widget rendering + providers
  Receivers.kt              boot receiver, alarm action receiver
```

**Data flow.** `MainActivity` parses the sticky `ACTION_BATTERY_CHANGED`
broadcast and streams snapshots to Dart over an `EventChannel`; Dart reads and
writes state through the `MethodChannel` (`batterybot/native`). The foreground
`MonitorService` runs in the same process and reacts to the same system
broadcast independently of the UI: it appends to SQLite, evaluates alarms,
updates the ongoing notification and repaints the widgets.

**Storage.** Battery history and alarms live in `batterybot.db` (tables `logs`
and `alarms`). Settings and runtime state live in the `batterybot_prefs`
SharedPreferences file. Nothing leaves the device unless the user shares an
export or backup.

**Notifications.**

- `bb_monitor` — ongoing status, low importance, silent
- `bb_looping` — looping alarms (sound and vibration played by the app so they
  can repeat until Stop)
- `bb_alert_alarm_vib` / `bb_alert_alarm_quiet` /
  `bb_alert_notify_vib` / `bb_alert_notify_quiet` — one-shot alerts

**Permissions.** `POST_NOTIFICATIONS` (requested on first launch, Android 13+),
`FOREGROUND_SERVICE` + `FOREGROUND_SERVICE_SPECIAL_USE` (monitor),
`RECEIVE_BOOT_COMPLETED` (start on boot), `VIBRATE`, `WAKE_LOCK` (looping alarm)
and `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` (optional reliability shortcut).

## Credits and licence

BatteryBot Pro is free software: you can redistribute it and/or modify it under
the terms of the GNU General Public License as published by the Free Software
Foundation, either version 3 of the License, or (at your option) any later
version. See [LICENSE](LICENSE).

The original BatteryBot was created by Darshan Computing, LLC. Typefaces Sora
and Manrope are used under the SIL Open Font License 1.1 (licence texts in
`assets/fonts/`).
