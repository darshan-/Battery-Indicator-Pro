# Changelog

## 13.0.0 — rebuild

A ground-up rebuild of BatteryBot Pro in Flutter with a native Android
monitor.

### New

- **Dashboard** with an animated charge gauge, colour-coded by level, live
  status pill and quick metrics (temperature, voltage, power, health).
- **Smart Forecast** with selectable estimate types: Auto, Last 5 minutes,
  This session and Long-term average.
- **History** with a level chart (24 h / 7 d / 30 d / all), automatic
  **charging sessions** (gained %, duration, average speed), filters, newest /
  oldest order, CSV export and clear.
- **Alarms**: six conditions (fully charged, charge drops below, charge rises
  above, temperature drops below, temperature rises above, health fails),
  quick presets, live preview, **Notify** and **Looping alarm** styles,
  per-alarm sound and vibration, Test button, in-app Stop / Dismiss banner.
- **Configurable ongoing notification** with live preview, top/bottom line
  selection (time remaining, vital signs, time in status, none), time-remaining
  verbosity, and status-bar icon sets (Numbers, Compact, Battery) drawn for
  every level 0–100 with an optional charging indicator.
- **Backup and restore** of settings and alarms as JSON.
- **Light / dark / system theme**, Celsius / Fahrenheit, dynamic large
  notification icon, and a built-in Help & guides screen.
- **Home screen widgets**: BatteryBot Circle and BatteryBot Full, redrawn on
  every battery update.

### Kept and improved

- Foreground monitor with the ongoing notification, history logging and
  threshold alarms that keep working while the app is closed.
- Start on boot (Always / If it was running / Never), battery-optimization
  shortcut, battery-use shortcut and privacy statement.
- Alarm evaluation uses tested edge-triggered conditions with an in-app alert
  banner and notification actions.

### Under the hood

- Flutter 3.50 UI (`lib/`) on the Material 3 `material_ui` package, backed by a
  Kotlin layer (`android/app/src/main/kotlin/...`) that owns the database,
  notification channels, alarms, widgets and monitor service.
- Reimplemented time-remaining estimator ported from BatteryBot's predictor.
- 49 unit, controller and widget tests plus an Android 14 emulator end-to-end
  flow with real battery broadcasts, alarm firing and widget pinning.
