import 'dart:convert';

import 'package:batterybot_pro/core/app_controller.dart';
import 'package:batterybot_pro/core/fake_bridge.dart';
import 'package:batterybot_pro/core/format.dart';
import 'package:batterybot_pro/core/models.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> flush() async {
  for (var i = 0; i < 6; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

const now = 1800000000000;

List<LogEntry> chargingLogs() {
  final logs = <LogEntry>[];
  for (var i = 0; i <= 10; i++) {
    logs.add(FakeBatteryBridge.logEntry(
      id: i + 1,
      tsMs: now - (10 - i) * 60000,
      level: 66 + i,
      status: BbStatus.charging,
      plugged: BbPlugged.ac,
      tempC: 31.5 + i * 0.1,
      voltageMv: 4150,
    ));
  }
  return logs;
}

void main() {
  test('init loads settings, snapshot, logs, alarms and asks for permission once', () async {
    final bridge = FakeBatteryBridge(
      snapshot: FakeBatteryBridge.sampleSnapshot(),
      logs: chargingLogs(),
      alarms: const [BatteryAlarm(id: 5, type: AlarmType.chargeDrops, threshold: 20)],
    );
    final c = AppController(bridge: bridge);
    await c.init();
    await flush();
    expect(c.ready, isTrue);
    expect(c.snapshot.percent, 76);
    expect(c.logs, hasLength(11));
    expect(c.alarms.single.id, 5);
    expect(c.settings.monitorEnabled, isTrue);
    expect(c.notificationsEnabled, isTrue);
    expect(c.ignoringOptimizations, isTrue);
    expect(c.serviceRunning, isTrue);
    expect(c.appInfo.versionName, '13.0.0');
    expect(bridge.calls, contains('ensureNotificationPermission'));
    expect(c.settings.notificationAsked, isTrue);
    expect(c.prediction, isNotNull);
    expect(c.prediction!.charged, isTrue);
    expect(c.sessions, hasLength(1));
    expect(c.sessions.first.ongoing, isTrue);
    expect(c.statusSince, now - 10 * 60000);
    c.dispose();
  });

  test('battery broadcasts refresh logs, forecast and alarm events', () async {
    final bridge = FakeBatteryBridge(snapshot: FakeBatteryBridge.sampleSnapshot(), logs: chargingLogs());
    final c = AppController(bridge: bridge);
    await c.init();
    await flush();

    final updated = FakeBatteryBridge.sampleSnapshot(percent: 78, timestampMs: now + 120000);
    final event = AlarmEvent(
      alarmId: 1,
      title: 'Battery charge is above 75%',
      text: '78% · Charging',
      style: 'notify',
      tsMs: now + 120000,
    );
    bridge.triggerAlarmEvent(event);
    bridge.emitSnapshot(updated);
    await flush();

    expect(c.snapshot.percent, 78);
    expect(c.logs.first.level, 78);
    expect(c.logs, hasLength(12));
    expect(c.alarmEvent?.title, 'Battery charge is above 75%');
    expect(c.prediction, isNotNull);

    // Dismissing hides the current event and remembers it.
    c.dismissAlarmEvent();
    expect(c.alarmEvent, isNull);
    expect(bridge.lastEvent, isNull);
    await flush();

    // Same event timestamp coming back from native must stay dismissed.
    bridge.triggerAlarmEvent(event);
    await c.refreshAll();
    expect(c.alarmEvent, isNull);
    c.dispose();
  });

  test('alarm lifecycle: add, update, toggle, test, stop, dismiss, delete', () async {
    final bridge = FakeBatteryBridge();
    final c = AppController(bridge: bridge);
    await c.init();
    await flush();

    const draft = BatteryAlarm(type: AlarmType.chargeRises, threshold: 80, style: 'alarm');
    final id = await c.addAlarm(draft);
    expect(id, greaterThan(0));
    expect(c.alarms.single.threshold, 80);
    expect(bridge.calls, contains('saveAlarm'));

    await c.updateAlarm(c.alarms.single.copyWith(threshold: 90));
    expect(c.alarms.single.threshold, 90);

    await c.setAlarmEnabled(c.alarms.single, false);
    expect(c.alarms.single.enabled, isFalse);
    await c.setAlarmEnabled(c.alarms.single, true);
    expect(c.alarms.single.enabled, isTrue);

    await c.testAlarm(style: 'alarm', sound: 'alarm', vibrate: true, title: 'Test alarm', text: 'Hello');
    expect(bridge.calls, contains('testAlarm:alarm:alarm:vib'));
    expect(c.activeAlarms, isNotEmpty);
    expect(c.alarmEvent?.isTest, isTrue);

    await c.stopRinging();
    expect(c.activeAlarms, isEmpty);

    c.dismissAlarmEvent();
    expect(c.alarmEvent, isNull);

    await c.removeAlarm(id);
    expect(c.alarms, isEmpty);
    expect(bridge.calls, contains('deleteAlarm:$id'));
    c.dispose();
  });

  test('settings persist and monitor toggle updates service state', () async {
    final bridge = FakeBatteryBridge();
    final c = AppController(bridge: bridge);
    await c.init();
    await flush();

    await c.updateSettings((s) => s.copyWith(tempUnit: 'f', topLine: 'vitals'));
    expect(c.settings.tempUnit, 'f');
    expect(c.settings.topLine, 'vitals');
    expect(bridge.calls.where((e) => e == 'saveSettings').length, greaterThanOrEqualTo(2));

    await c.updateSettings((s) => s.copyWith(monitorEnabled: false));
    expect(c.settings.monitorEnabled, isFalse);
    expect(c.serviceRunning, isFalse);
    expect(bridge.monitorRunning, isFalse);

    await c.startMonitoring();
    expect(c.settings.monitorEnabled, isTrue);
    expect(bridge.monitorRunning, isTrue);
    expect(c.serviceRunning, isTrue);
    c.dispose();
  });

  test('history export, clear, backup and restore', () async {
    final bridge = FakeBatteryBridge(
      logs: chargingLogs(),
      alarms: const [BatteryAlarm(id: 1, type: AlarmType.chargeDrops, threshold: 20)],
    );
    final c = AppController(bridge: bridge);
    await c.init();
    await flush();

    await c.exportCsv();
    final csvName = bridge.sharedFiles.keys.single;
    expect(csvName, startsWith('batterybot-history-'));
    expect(csvName, endsWith('.csv'));
    expect(bridge.sharedFiles[csvName], contains('level_percent'));
    expect(bridge.sharedFiles[csvName], contains('66'));

    await c.updateSettings((s) => s.copyWith(tempUnit: 'f', topLine: 'vitals', maxLogAgeDays: 7));
    await c.addAlarm(const BatteryAlarm(type: AlarmType.tempRises, threshold: 42, style: 'alarm'));
    await c.backupSettings();
    final backupName = bridge.sharedFiles.keys.firstWhere((k) => k.endsWith('.json'));
    final backupText = bridge.sharedFiles[backupName]!;
    final decoded = jsonDecode(backupText) as Map<String, dynamic>;
    expect(decoded['alarms'], hasLength(2));

    // Change everything, then restore.
    await c.updateSettings((s) => s.copyWith(tempUnit: 'c', topLine: 'remaining'));
    await c.removeAlarm(c.alarms.first.id);
    final restoredCount = await c.restoreBackup(backupText);
    expect(restoredCount, 2);
    expect(c.settings.tempUnit, 'f');
    expect(c.settings.topLine, 'vitals');
    expect(c.settings.maxLogAgeDays, 7);
    expect(c.alarms, hasLength(2));
    expect(c.alarms.map((a) => a.type).toSet(), {AlarmType.chargeDrops, AlarmType.tempRises});

    expect(() => c.restoreBackup('nope'), throwsFormatException);

    await c.clearHistory();
    expect(c.logs, isEmpty);
    expect(c.sessions, isEmpty);
    expect(c.prediction, isNotNull); // still forecasted from defaults while charging
    expect(await c.exportCsv(), isNull);
    c.dispose();
  });

  test('insights keep session summary and status duration in sync', () async {
    final logs = [
      FakeBatteryBridge.logEntry(id: 1, tsMs: now - 30 * 60000, level: 40, status: BbStatus.charging, plugged: BbPlugged.ac),
      FakeBatteryBridge.logEntry(id: 2, tsMs: now - 10 * 60000, level: 50, status: BbStatus.charging, plugged: BbPlugged.ac),
      FakeBatteryBridge.logEntry(id: 3, tsMs: now - 5 * 60000, level: 50, status: BbStatus.discharging, plugged: 0),
    ];
    final bridge = FakeBatteryBridge(
      logs: logs,
      snapshot: FakeBatteryBridge.sampleSnapshot(percent: 48, status: BbStatus.discharging, plugged: 0, currentMa: null, timestampMs: now),
    );
    final c = AppController(bridge: bridge);
    await c.init();
    await flush();
    expect(c.sessions, hasLength(1));
    expect(c.sessions.first.gained, 10);
    expect(c.sessions.first.durationMs, 20 * 60000);
    expect(c.sessionSummary.count, 1);
    expect(c.sessionSummary.avgSpeedPctPerHour, closeTo(30, 0.01));
    expect(formatDurationShort(c.sessionSummary.avgDurationMs), '20m');
    expect(c.statusSince, now - 5 * 60000);
    final prediction = c.prediction!;
    expect(prediction.charged, isFalse);
    expect(prediction.remainingMs, greaterThan(0));
    c.dispose();
  });
}
