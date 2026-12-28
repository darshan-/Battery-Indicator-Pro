#!/usr/bin/env bash
# Host-side companion for integration_test/app_flows_test.dart.
#
# The integration test runs inside the app on the emulator and cannot run adb
# itself. It writes markers to logcat (tag BBOT) and this watcher reacts:
#
#   E2E:BATTERY:level=46,status=3,plugged=unplug,temp=360,voltage=3920
#       drives `adb shell dumpsys battery` so the real monitor sees the change
#   E2E:SHOT:<name>
#       pulls the in-app rendered frame from cache/e2e_shots/<name>.png
#   E2E:DUMP:notifications:<name>
#       saves `dumpsys notification --noredact` for inspection
#   E2E:DONE
#       stops the watcher
#
# It also grants POST_NOTIFICATIONS periodically while the test build is being
# installed, so the permission prompt never covers the flow.
#
#   bash scripts/e2e_watcher.sh [timeout-seconds]
set -u
PKG="${APP_PKG:-com.darshancomputing.BatteryIndicatorPro}"
OUT="${ARTIFACTS:-artifacts}"
SHOTS="$OUT/screenshots"
LOG="$OUT/watcher.log"
DONE_FILE="$OUT/.test-done"
timeout_s="${1:-900}"

mkdir -p "$SHOTS"
: > "$LOG"
: > "$OUT/battery-log.txt"
: > "$OUT/.markers.count"
rm -f "$OUT/.markers.tmp"

log() { echo "$(date -u +%H:%M:%S) $*" >> "$LOG"; }

handle_battery() {
  local spec="$1"
  local level status plug temp volt
  level=$(echo "$spec" | sed -n 's/.*level=\([0-9]*\).*/\1/p')
  status=$(echo "$spec" | sed -n 's/.*status=\([0-9]*\).*/\1/p')
  plug=$(echo "$spec" | sed -n 's/.*plugged=\([a-z]*\).*/\1/p')
  temp=$(echo "$spec" | sed -n 's/.*temp=\([0-9]*\).*/\1/p')
  volt=$(echo "$spec" | sed -n 's/.*voltage=\([0-9]*\).*/\1/p')

  case "$plug" in
    unplug)
      adb shell dumpsys battery unplug >/dev/null 2>&1
      adb shell dumpsys battery set ac 0 >/dev/null 2>&1
      adb shell dumpsys battery set usb 0 >/dev/null 2>&1
      adb shell dumpsys battery set wireless 0 >/dev/null 2>&1
      ;;
    ac)
      adb shell dumpsys battery set usb 0 >/dev/null 2>&1
      adb shell dumpsys battery set wireless 0 >/dev/null 2>&1
      adb shell dumpsys battery set ac 1 >/dev/null 2>&1
      ;;
    usb)
      adb shell dumpsys battery set ac 0 >/dev/null 2>&1
      adb shell dumpsys battery set wireless 0 >/dev/null 2>&1
      adb shell dumpsys battery set usb 1 >/dev/null 2>&1
      ;;
    wireless)
      adb shell dumpsys battery set ac 0 >/dev/null 2>&1
      adb shell dumpsys battery set usb 0 >/dev/null 2>&1
      adb shell dumpsys battery set wireless 1 >/dev/null 2>&1
      ;;
  esac
  [ -n "$status" ] && adb shell dumpsys battery set status "$status" >/dev/null 2>&1
  [ -n "$level" ] && adb shell dumpsys battery set level "$level" >/dev/null 2>&1
  [ -n "$temp" ] && adb shell dumpsys battery set temp "$temp" >/dev/null 2>&1
  [ -n "$volt" ] && adb shell dumpsys battery set voltage "$volt" >/dev/null 2>&1
  echo "$(date -u +%H:%M:%S) battery -> $spec" >> "$OUT/battery-log.txt"
  log "battery -> $spec"
}

pull_shot() {
  local name="$1"
  local png="$SHOTS/$name.png"
  local tmp="$SHOTS/.$name.tmp"
  local ok=0
  for _ in 1 2 3 4 5 6 7 8; do
    adb exec-out run-as "$PKG" cat "cache/e2e_shots/$name.png" > "$tmp" 2>/dev/null
    if [ -s "$tmp" ] && [ "$(head -c 8 "$tmp" | od -An -tx1 | tr -d ' \n')" = "89504e470d0a1a0a" ]; then
      mv "$tmp" "$png"
      ok=1
      break
    fi
    sleep 0.25
  done
  rm -f "$tmp"
  if [ "$ok" = "1" ]; then
    log "captured in-app frame $name"
  else
    adb exec-out screencap -p > "$png" 2>/dev/null || true
    log "fallback screencap $name"
  fi
}

deadline=$(( $(date +%s) + timeout_s ))
last_grant=0
done_polls=0
saw_done=0

log "watcher started (pkg=$PKG, timeout=${timeout_s}s)"
while [ "$(date +%s)" -lt "$deadline" ]; do
  now=$(date +%s)
  # Keep granting while flutter installs / reinstalls the test build.
  if [ $((now - last_grant)) -ge 2 ]; then
    adb shell pm grant "$PKG" android.permission.POST_NOTIFICATIONS >/dev/null 2>&1 || true
    last_grant=$now
  fi

  adb logcat -d -s BBOT:I 2>/dev/null | grep -o 'E2E:[A-Za-z0-9:.,=_-]*' > "$OUT/.markers.tmp" || true
  total=$(wc -l < "$OUT/.markers.tmp" | tr -d ' ')
  processed=$(cat "$OUT/.markers.count" 2>/dev/null || echo 0)
  if [ "${total:-0}" -gt "${processed:-0}" ]; then
    idx=0
    while IFS= read -r marker; do
      idx=$((idx + 1))
      [ "$idx" -le "$processed" ] && continue
      case "$marker" in
        E2E:BATTERY:*)
          handle_battery "${marker#E2E:BATTERY:}"
          ;;
        E2E:SHOT:*)
          pull_shot "${marker#E2E:SHOT:}"
          ;;
        E2E:DUMP:notifications:*)
          name="${marker#E2E:DUMP:notifications:}"
          adb shell dumpsys notification --noredact > "$OUT/notifications-$name.txt" 2>&1
          log "dumped notifications-$name"
          ;;
        E2E:DONE)
          saw_done=1
          log "test reported DONE"
          ;;
      esac
    done < "$OUT/.markers.tmp"
    echo "$total" > "$OUT/.markers.count"
  fi

  if [ -f "$DONE_FILE" ]; then
    done_polls=$((done_polls + 1))
    if [ "$saw_done" = "1" ] || [ "$done_polls" -ge 8 ]; then
      # One final sweep so the last markers are not lost.
      adb logcat -d -s BBOT:I 2>/dev/null | grep -o 'E2E:[A-Za-z0-9:.,=_-]*' > "$OUT/.markers.tmp" || true
      total=$(wc -l < "$OUT/.markers.tmp" | tr -d ' ')
      processed=$(cat "$OUT/.markers.count" 2>/dev/null || echo 0)
      if [ "${total:-0}" -gt "${processed:-0}" ]; then
        idx=0
        while IFS= read -r marker; do
          idx=$((idx + 1))
          [ "$idx" -le "$processed" ] && continue
          case "$marker" in
            E2E:BATTERY:*) handle_battery "${marker#E2E:BATTERY:}" ;;
            E2E:SHOT:*) pull_shot "${marker#E2E:SHOT:}" ;;
            E2E:DUMP:notifications:*)
              name="${marker#E2E:DUMP:notifications:}"
              adb shell dumpsys notification --noredact > "$OUT/notifications-$name.txt" 2>&1
              ;;
          esac
        done < "$OUT/.markers.tmp"
        echo "$total" > "$OUT/.markers.count"
      fi
      break
    fi
  fi
  sleep 0.25
done
log "watcher stopped"
