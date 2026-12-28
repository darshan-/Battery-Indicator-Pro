#!/usr/bin/env bash
# Emulator end-to-end driver for GitHub Actions (reactivecircus/android-emulator-runner).
#
#   1. prepare the freshly booted emulator and install the real debug APK
#   2. run the integration flow with the host watcher (battery commands,
#      in-app frame pulls and notification dumps)
#   3. reinstall the real APK (what a user gets) and verify the persistent
#      monitor: foreground service, SQLite log, notification, widgets
#   4. pin a home screen widget through the real launcher dialog and read it
#      back from the home screen
set +e

PKG="${APP_PKG:-com.darshancomputing.BatteryIndicatorPro}"
OUT=artifacts
mkdir -p "$OUT/screenshots"
: > "$OUT/integration-test.txt"
: > "$OUT/checks.txt"

adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put secure anr_show_background 0 >/dev/null 2>&1
adb shell svc power stayon true >/dev/null 2>&1
adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
adb shell wm dismiss-keyguard >/dev/null 2>&1
adb shell settings put global window_animation_scale 0 >/dev/null 2>&1
adb shell settings put global transition_animation_scale 0 >/dev/null 2>&1
adb shell settings put global animator_duration_scale 0 >/dev/null 2>&1
sleep 2

# ---------------------------------------------------- prepare real app install
adb install -r "$OUT/app-debug.apk" > "$OUT/install-pre.txt" 2>&1
adb shell pm grant "$PKG" android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
adb shell dumpsys battery reset >/dev/null 2>&1
adb shell dumpsys battery unplug >/dev/null 2>&1
adb shell dumpsys battery set status 3 >/dev/null 2>&1
adb shell dumpsys battery set level 76 >/dev/null 2>&1
adb shell am start -n "$PKG/.MainActivity" >> "$OUT/install-pre.txt" 2>&1
sleep 5
adb shell am force-stop "$PKG" >/dev/null 2>&1
adb shell dumpsys battery reset >/dev/null 2>&1
adb shell dumpsys battery unplug >/dev/null 2>&1
sleep 1

# ----------------------------------------------------------- integration test
rm -rf "$OUT/screenshots"
mkdir -p "$OUT/screenshots"
rm -f "$OUT/.test-done" "$OUT/.markers.count" "$OUT/.markers.tmp"
adb logcat -c >/dev/null 2>&1
bash scripts/e2e_watcher.sh 900 > "$OUT/watcher-stdout.txt" 2>&1 &
watcher=$!

timeout -k 10 780 flutter test integration_test/app_flows_test.dart -d emulator-5554 >> "$OUT/integration-test.txt" 2>&1
code=$?
touch "$OUT/.test-done"
wait "$watcher" 2>/dev/null
adb logcat -d > "$OUT/logcat-test.txt"
n=$(ls "$OUT/screenshots"/*.png 2>/dev/null | wc -l | tr -d ' ')
echo "=== integration exit=$code screenshots=$n at $(date -u +%H:%M:%S) ===" | tee -a "$OUT/integration-test.txt"

if [ "$code" -ne 0 ] || [ "$n" -lt 14 ]; then
  echo "E2E_FAIL exit=$code screenshots=$n" | tee -a "$OUT/checks.txt"
  tail -60 "$OUT/integration-test.txt"
  exit 1
fi
if grep -qE "FATAL EXCEPTION|Fatal signal" "$OUT/logcat-test.txt"; then
  echo "E2E_FAIL crash in logcat" | tee -a "$OUT/checks.txt"
  exit 1
fi
echo "E2E_OK: integration flow passed with $n frames" | tee -a "$OUT/checks.txt"

# ------------------------------------------- real app: persistent monitoring
adb shell am force-stop "$PKG" >/dev/null 2>&1
adb install -r "$OUT/app-debug.apk" > "$OUT/install-real.txt" 2>&1
adb shell pm grant "$PKG" android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
adb logcat -c >/dev/null 2>&1
adb shell am start -n "$PKG/.MainActivity" >> "$OUT/install-real.txt" 2>&1
sleep 7
adb shell input keyevent KEYCODE_HOME >/dev/null 2>&1
# Walk the battery while the app UI is closed: the monitor must log and notify.
adb shell dumpsys battery unplug >/dev/null 2>&1
adb shell dumpsys battery set status 3 >/dev/null 2>&1
for lvl in 64 63 62 61; do
  adb shell dumpsys battery set level "$lvl" >/dev/null 2>&1
  sleep 1
done
adb shell dumpsys battery set temp 345 >/dev/null 2>&1
adb shell dumpsys battery set voltage 3980 >/dev/null 2>&1
sleep 3

adb shell dumpsys activity services "$PKG" > "$OUT/services-final.txt" 2>&1
adb shell dumpsys notification --noredact > "$OUT/notifications-final.txt" 2>&1
adb shell run-as "$PKG" ls -la databases > "$OUT/app-databases.txt" 2>&1
adb exec-out run-as "$PKG" cat databases/batterybot.db > "$OUT/batterybot.db" 2>/dev/null
adb exec-out run-as "$PKG" cat shared_prefs/batterybot_prefs.xml > "$OUT/batterybot_prefs.xml" 2>/dev/null
adb exec-out screencap -p > "$OUT/final-screen.png" 2>/dev/null
adb logcat -d > "$OUT/logcat-final.txt"

echo "--- native checks ---" >> "$OUT/checks.txt"
if grep -q "MonitorService" "$OUT/services-final.txt"; then
  echo "SERVICE_OK: MonitorService is running" >> "$OUT/checks.txt"
else
  echo "SERVICE_FAIL: MonitorService not in dumpsys activity services" >> "$OUT/checks.txt"
  code=1
fi
if grep -q "bb_monitor" "$OUT/notifications-final.txt" && grep -q "61%" "$OUT/notifications-final.txt"; then
  echo "NOTIFICATION_OK: ongoing notification shows 61%" >> "$OUT/checks.txt"
else
  echo "NOTIFICATION_FAIL: bb_monitor notification with 61% not found" >> "$OUT/checks.txt"
  code=1
fi
if grep -q "batterybot.db" "$OUT/app-databases.txt"; then
  echo "DATABASE_OK: batterybot.db exists" >> "$OUT/checks.txt"
else
  echo "DATABASE_FAIL: batterybot.db missing" >> "$OUT/checks.txt"
  code=1
fi

python3 - "$OUT/batterybot.db" >> "$OUT/checks.txt" 2>&1 <<'PY'
import sqlite3, sys
db = sys.argv[1]
try:
    con = sqlite3.connect(db)
    logs = con.execute("select count(*) from logs").fetchone()[0]
    levels = [r[0] for r in con.execute("select level from logs order by ts asc")]
    print(f"LOG_ROWS={logs} LEVELS={levels}")
    if logs >= 3 and 61 in levels:
        print("LOG_OK: background level changes were written while UI was closed")
    else:
        print("LOG_FAIL: expected logged levels down to 61")
        sys.exit(1)
except Exception as e:
    print("LOG_FAIL:", e)
    sys.exit(1)
PY
if [ $? -ne 0 ]; then code=1; fi

if grep -qE "FATAL EXCEPTION|Fatal signal" "$OUT/logcat-final.txt"; then
  echo "CRASH_FAIL: fatal exception in normal launch logcat" >> "$OUT/checks.txt"
  code=1
fi

if grep -q "FullWidgetProvider" <(adb shell dumpsys package "$PKG") && grep -q "CircleWidgetProvider" <(adb shell dumpsys package "$PKG"); then
  echo "WIDGET_PROVIDERS_OK: both widget receivers registered" >> "$OUT/checks.txt"
else
  echo "WIDGET_PROVIDERS_FAIL: widget receivers missing" >> "$OUT/checks.txt"
  code=1
fi

# ---------------------------------------------------- widget via real launcher
adb shell am start -n "$PKG/.MainActivity" >> "$OUT/install-real.txt" 2>&1
sleep 3
APP_PKG="$PKG" ARTIFACTS="$OUT" python3 scripts/ui_widget_e2e.py >> "$OUT/checks.txt" 2>&1
wcode=$?
adb exec-out screencap -p > "$OUT/widget-home.png" 2>/dev/null
adb shell dumpsys appwidget > "$OUT/appwidget.txt" 2>&1
adb shell uiautomator dump /sdcard/home.xml >/dev/null 2>&1
adb shell cat /sdcard/home.xml > "$OUT/home_ui.xml" 2>/dev/null
if [ "$wcode" -ne 0 ] || ! grep -q "FullWidgetProvider" "$OUT/appwidget.txt"; then
  echo "WIDGET_FAIL: pin flow failed (code=$wcode)" >> "$OUT/checks.txt"
  code=1
else
  echo "WIDGET_OK: FullWidgetProvider bound and rendering on the home screen" >> "$OUT/checks.txt"
fi

tail -30 "$OUT/checks.txt"
exit "$code"
