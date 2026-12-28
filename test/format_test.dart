import 'dart:convert';

import 'package:batterybot_pro/core/format.dart';
import 'package:batterybot_pro/core/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('clock and date formatting', () {
    final dt = DateTime(2026, 12, 28, 7, 5, 9);
    expect(formatClock(dt), '07:05');
    expect(formatClockSeconds(dt), '07:05:09');
    expect(formatDateShort(dt), '28 Dec');
    expect(formatDayLabel(dt, DateTime(2026, 12, 28, 23)), 'Today');
    expect(formatDayLabel(dt, DateTime(2026, 12, 29, 1)), 'Yesterday');
    expect(formatDayLabel(DateTime(2026, 12, 20), DateTime(2026, 12, 28)), '20 Dec');
    expect(formatDayLabel(DateTime(2025, 12, 20), DateTime(2026, 12, 28)), '20 Dec 2025');
  });

  test('relative times', () {
    const now = 1800000000000;
    expect(formatRelative(0, nowMs: now), '');
    expect(formatRelative(now - 5000, nowMs: now), 'just now');
    expect(formatRelative(now - 5 * 60000, nowMs: now), '5m ago');
    expect(formatRelative(now - 3 * 3600000, nowMs: now), '3h ago');
    expect(formatRelative(now - 26 * 3600000, nowMs: now), 'yesterday');
    expect(formatRelative(now - 3 * 86400000, nowMs: now), '3d ago');
  });

  test('durations', () {
    expect(formatDurationShort(0), '0m');
    expect(formatDurationShort(30000), '<1m');
    expect(formatDurationShort(42 * 60000), '42m');
    expect(formatDurationShort(72 * 60000), '1h 12m');
    expect(formatDurationShort(2 * 86400000 + 3 * 3600000), '2d 3h');
    expect(formatDurationLong(30000), 'less than a minute');
    expect(formatDurationLong(60000), '1 minute');
    expect(formatDurationLong(42 * 60000), '42 minutes');
    expect(formatDurationLong(3600000), '1 hour');
    expect(formatDurationLong(72 * 60000), '1 hr, 12 min');
    expect(formatDurationLong(3 * 3600000), '3 hours');
  });

  test('temperatures, voltage, current and power', () {
    expect(formatTemp(32.5, 'c'), '32.5°C');
    expect(formatTemp(32.5, 'f'), '90.5°F');
    expect(formatTempAlarm(45, 'c'), '45°C');
    expect(formatTempAlarm(45, 'f'), '113°F');
    expect(formatVoltage(4180), '4.18 V');
    expect(formatVoltage(0), '—');
    expect(formatCurrentMa(null), '—');
    expect(formatCurrentMa(0), '0 mA');
    expect(formatCurrentMa(1240), '+1,240 mA');
    expect(formatCurrentMa(-412), '-412 mA');
    expect(formatPowerW(5.23), '5.2 W');
    expect(formatPowerW(null), '—');
    expect(formatChargeMah(3420), '3,420 mAh');
    expect(formatChargeMah(null), '—');
    expect(thresholdNumber(80), '80');
    expect(thresholdNumber(42.5), '42.5');
  });

  test('temperature bands', () {
    expect(tempBand(5), 'Cold');
    expect(tempBand(25), 'Normal');
    expect(tempBand(38), 'Warm');
    expect(tempBand(43), 'Hot');
  });

  test('alarm titles and subtitles follow the chosen unit', () {
    const low = BatteryAlarm(type: AlarmType.chargeDrops, threshold: 20);
    const hot = BatteryAlarm(type: AlarmType.tempRises, threshold: 42);
    const full = BatteryAlarm(type: AlarmType.fullyCharged, threshold: 0, style: 'alarm');
    expect(alarmTitle(low, 'c'), 'Charge drops below 20%');
    expect(alarmTitle(hot, 'c'), 'Temperature rises above 42°C');
    expect(alarmTitle(hot, 'f'), 'Temperature rises above 107.6°F');
    expect(alarmTitle(full, 'c'), 'Becomes fully charged');
    expect(alarmFiredTitle(low, 'c'), 'Battery charge is below 20%');
    expect(alarmFiredTitle(full, 'c'), 'Battery is fully charged');
    expect(alarmSubtitle(full), 'Looping alarm · Alarm tone · Vibrate');
    expect(alarmSubtitle(const BatteryAlarm(type: AlarmType.healthFailure, threshold: 0, vibrate: false, sound: 'notification')),
        'Notification · Notification tone');
  });

  test('remaining line mirrors the notification verbosity', () {
    const ms = 72 * 60000;
    expect(formatRemainingLine(ms, charged: true, verbosity: 'condensed'), '1h 12m until charged');
    expect(formatRemainingLine(ms, charged: false, verbosity: 'normal'), '1 hr, 12 mins left');
    expect(formatRemainingLine(ms, charged: true, verbosity: 'verbose'), '1 hour, 12 minutes until charged');
    expect(formatRemainingLine(42 * 60000, charged: false, verbosity: 'normal'), '42 minutes left');
    expect(formatRemainingLine(60000, charged: true, verbosity: 'condensed'), '1m until charged');
    expect(formatRemainingLine(0, charged: true, verbosity: 'normal'), 'Finishing charge');
    // 26 hours rounds up to 1 day 2 hours.
    expect(formatRemainingLine(26 * 3600000, charged: false, verbosity: 'normal'), '1d 2h left');
  });

  test('status duration phrases', () {
    final since = DateTime(2026, 1, 1, 5, 33).millisecondsSinceEpoch;
    expect(formatStatusDurationPhrase('charging', since, since + 10 * 60000), 'Charging since 05:33');
    expect(formatStatusDurationPhrase('unplugged', since, since + 72 * 60000), 'Unplugged for 1 hr, 12 min');
    expect(formatStatusDurationPhrase('full', since, since + 120000), 'Fully charged since 05:33');
  });

  test('notification preview lines respect settings and snapshot', () {
    const snapshot = BatterySnapshot(
      percent: 76,
      level: 76,
      scale: 100,
      status: BbStatus.charging,
      plugged: BbPlugged.ac,
      tempC: 32.5,
      voltageMv: 4180,
      health: BbHealth.good,
      technology: 'Li-ion',
      currentMa: 1240,
      chargeMah: 3420,
      present: true,
      timestampMs: 3600000,
    );
    final lines = notificationPreviewLines(
      settings: AppSettings.defaults,
      snapshot: snapshot,
      predictionMs: 72 * 60000,
      predictionCharged: true,
      statusSinceMs: 0,
      nowMs: 3600000,
    );
    expect(lines.top, '1 hr, 12 mins until charged');
    expect(lines.bottom, 'Good · 32.5°C · 4.18 V');
  });

  test('CSV export has a header and one row per entry, oldest first', () {
    final logs = [
      const LogEntry(id: 2, tsMs: 60000, level: 76, status: BbStatus.charging, plugged: BbPlugged.ac, tempC: 32.5, voltageMv: 4180, currentMa: 1240, health: BbHealth.good),
      const LogEntry(id: 1, tsMs: 0, level: 75, status: BbStatus.discharging, plugged: 0, tempC: 31.0, voltageMv: 4100, currentMa: null, health: BbHealth.good),
    ];
    final csv = csvForLogs(logs);
    final rows = const LineSplitter().convert(csv);
    expect(rows.first, 'timestamp,date,time,level_percent,status,plugged,temperature_c,temperature_f,voltage_v,current_ma,health');
    expect(rows, hasLength(3));
    expect(rows[1], contains(',75,Discharging,Unplugged,31.0,87.8,4.100,,2'));
    expect(rows[2], contains(',76,Charging,AC,32.5,90.5,4.180,1240,2'));
    expect(rows[1].startsWith('1970-01-01T00:00:00.000Z'), isTrue);
  });

  test('backup round-trip restores settings and alarms', () {
    const settings = AppSettings(tempUnit: 'f', topLine: 'vitals', verbosity: 'verbose', maxLogAgeDays: 14);
    const alarms = [
      BatteryAlarm(id: 3, type: AlarmType.chargeRises, threshold: 80, style: 'alarm', lastTriggeredMs: 999),
      BatteryAlarm(id: 4, type: AlarmType.tempRises, threshold: 42, vibrate: false),
    ];
    final json = backupJsonFor(settings, alarms, now: DateTime.utc(2026, 12, 28));
    final decoded = jsonDecode(json) as Map<String, dynamic>;
    expect(decoded['app'], 'BatteryBot Pro');
    expect(decoded['format'], 1);
    expect(decoded['exportedAt'], '2026-12-28T00:00:00.000Z');
    final restored = parseBackup(json);
    expect(restored.settings.tempUnit, 'f');
    expect(restored.settings.topLine, 'vitals');
    expect(restored.settings.verbosity, 'verbose');
    expect(restored.settings.maxLogAgeDays, 14);
    expect(restored.alarms, hasLength(2));
    expect(restored.alarms.first.id, 0);
    expect(restored.alarms.first.type, AlarmType.chargeRises);
    expect(restored.alarms.first.style, 'alarm');
    expect(restored.alarms.first.lastTriggeredMs, 0);
    expect(restored.alarms.last.vibrate, isFalse);
  });

  test('bad backups raise a readable error', () {
    expect(() => parseBackup('not json'), throwsFormatException);
    expect(() => parseBackup('{"alarms":[]}'), throwsFormatException);
    final partial = jsonEncode({
      'settings': {'tempUnit': 'f'},
      'alarms': [
        {'type': 'charge_rises', 'threshold': 75},
        {'type': 'bogus'},
        'nope',
      ],
    });
    final restored = parseBackup(partial);
    expect(restored.alarms, hasLength(1));
    expect(restored.settings.tempUnit, 'f');
  });

  test('preset alarm picks up the current default alert settings', () {
    const settings = AppSettings(defaultAlarmStyle: 'alarm', defaultAlarmSound: 'notification', defaultAlarmVibrate: false);
    final preset = makePresetAlarm(type: AlarmType.chargeRises, threshold: 80, settings: settings);
    expect(preset.type, AlarmType.chargeRises);
    expect(preset.threshold, 80);
    expect(preset.style, 'alarm');
    expect(preset.sound, 'notification');
    expect(preset.vibrate, isFalse);
    expect(preset.enabled, isTrue);
    expect(preset.id, 0);
  });
}
