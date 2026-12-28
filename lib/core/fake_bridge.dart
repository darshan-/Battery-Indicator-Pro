import 'dart:async';
import 'dart:convert';

import 'models.dart';
import 'platform.dart';

/// In-memory bridge used by unit, widget and controller tests. It mimics the
/// native monitor closely enough to exercise every app flow without Android.
class FakeBatteryBridge implements BatteryBridge {
  FakeBatteryBridge({
    BatterySnapshot? snapshot,
    Map<String, dynamic>? settings,
    List<LogEntry>? logs,
    List<BatteryAlarm>? alarms,
  })  : _snapshot = snapshot ?? sampleSnapshot(),
        _settings = {...AppSettings.defaults.toJson(), ...?settings} {
    if (logs != null) _logs.addAll(logs);
    if (alarms != null) _alarms.addAll(alarms);
  }

  BatterySnapshot _snapshot;
  Map<String, dynamic> _settings;
  final List<LogEntry> _logs = [];
  final List<BatteryAlarm> _alarms = [];
  final List<ActiveAlarm> activeAlarms = [];
  AlarmEvent? lastEvent;
  final List<String> calls = [];
  final List<String> writtenFiles = [];
  final Map<String, String> sharedFiles = {};
  final List<String> logLines = [];
  bool notificationsGranted = true;
  bool ignoringOptimizations = true;
  bool monitorRunning = true;
  bool pinWidgetSupported = true;
  int _nextId = 1;
  int _nextLogId = 1;
  int clockMs = 1800000000000;
  final StreamController<BatterySnapshot> _controller =
      StreamController<BatterySnapshot>.broadcast();

  static BatterySnapshot sampleSnapshot({
    int percent = 76,
    int status = BbStatus.charging,
    int plugged = BbPlugged.ac,
    double tempC = 32.5,
    int voltageMv = 4180,
    int health = BbHealth.good,
    String technology = 'Li-ion',
    int? currentMa = 1240,
    int? chargeMah = 3420,
    int? timestampMs,
  }) {
    return BatterySnapshot(
      percent: percent,
      level: percent,
      scale: 100,
      status: status,
      plugged: plugged,
      tempC: tempC,
      voltageMv: voltageMv,
      health: health,
      technology: technology,
      currentMa: currentMa,
      chargeMah: chargeMah,
      present: true,
      timestampMs: timestampMs ?? 1800000000000,
    );
  }

  static LogEntry logEntry({
    required int id,
    required int tsMs,
    required int level,
    int status = BbStatus.discharging,
    int plugged = BbPlugged.unplugged,
    double tempC = 31.0,
    int voltageMv = 4050,
    int? currentMa,
    int health = BbHealth.good,
  }) {
    return LogEntry(
      id: id,
      tsMs: tsMs,
      level: level,
      status: status,
      plugged: plugged,
      tempC: tempC,
      voltageMv: voltageMv,
      currentMa: currentMa,
      health: health,
    );
  }

  @override
  Stream<BatterySnapshot> get snapshots => _controller.stream;

  /// Simulates a system battery broadcast. By default it also writes a log row
  /// when the level, status or plug changed, mirroring the native monitor.
  void emitSnapshot(BatterySnapshot snapshot, {bool log = true}) {
    final previous = _logs.isEmpty ? null : _logs.first;
    _snapshot = snapshot;
    if (log &&
        (previous == null ||
            previous.level != snapshot.percent ||
            previous.status != snapshot.status ||
            previous.plugged != snapshot.plugged)) {
      _logs.insert(
        0,
        LogEntry(
          id: _nextLogId++,
          tsMs: snapshot.timestampMs,
          level: snapshot.percent,
          status: snapshot.status,
          plugged: snapshot.plugged,
          tempC: snapshot.tempC,
          voltageMv: snapshot.voltageMv,
          currentMa: snapshot.currentMa,
          health: snapshot.health,
        ),
      );
    }
    _controller.add(snapshot);
  }

  void seedLogs(List<LogEntry> logs) {
    _logs
      ..clear()
      ..addAll(logs);
    for (final l in logs) {
      if (l.id >= _nextLogId) _nextLogId = l.id + 1;
    }
  }

  void seedAlarms(List<BatteryAlarm> alarms) {
    _alarms
      ..clear()
      ..addAll(alarms);
    for (final a in alarms) {
      if (a.id >= _nextId) _nextId = a.id + 1;
    }
  }

  void triggerAlarmEvent(AlarmEvent event, {List<ActiveAlarm>? active}) {
    lastEvent = event;
    if (active != null) {
      activeAlarms
        ..clear()
        ..addAll(active);
    }
  }

  @override
  Future<BatterySnapshot> getSnapshot() async {
    calls.add('getSnapshot');
    return _snapshot;
  }

  @override
  Future<Map<String, dynamic>> getSettings() async {
    calls.add('getSettings');
    return Map<String, dynamic>.from(_settings);
  }

  @override
  Future<Map<String, dynamic>> saveSettings(Map<String, dynamic> settings) async {
    calls.add('saveSettings');
    _settings = {...AppSettings.defaults.toJson(), ...settings};
    monitorRunning = _settings['monitorEnabled'] == true;
    return Map<String, dynamic>.from(_settings);
  }

  @override
  Future<List<LogEntry>> getLogs({int limit = 3000}) async {
    calls.add('getLogs');
    final sorted = [..._logs]..sort((a, b) => b.tsMs.compareTo(a.tsMs));
    return sorted.take(limit).toList();
  }

  @override
  Future<void> clearLogs() async {
    calls.add('clearLogs');
    _logs.clear();
  }

  @override
  Future<List<BatteryAlarm>> getAlarms() async {
    calls.add('getAlarms');
    return List<BatteryAlarm>.from(_alarms);
  }

  @override
  Future<int> saveAlarm(BatteryAlarm alarm) async {
    calls.add('saveAlarm');
    var saved = alarm;
    if (alarm.createdAtMs == 0) {
      saved = saved.copyWith(createdAtMs: DateTime.now().millisecondsSinceEpoch);
    }
    if (saved.id == 0) {
      saved = saved.copyWith(id: _nextId++);
      _alarms.add(saved);
    } else {
      final idx = _alarms.indexWhere((a) => a.id == saved.id);
      if (idx >= 0) {
        _alarms[idx] = saved;
      } else {
        _alarms.add(saved);
      }
    }
    return saved.id;
  }

  @override
  Future<void> deleteAlarm(int id) async {
    calls.add('deleteAlarm:$id');
    _alarms.removeWhere((a) => a.id == id);
    activeAlarms.removeWhere((a) => a.alarmId == id);
  }

  @override
  Future<List<ActiveAlarm>> getActiveAlarms() async {
    return List<ActiveAlarm>.from(activeAlarms);
  }

  @override
  Future<AlarmEvent?> getLastAlarmEvent() async {
    return lastEvent;
  }

  @override
  Future<void> clearLastAlarmEvent() async {
    lastEvent = null;
  }

  @override
  Future<void> testAlarm({
    required String style,
    required String sound,
    required bool vibrate,
    String title = 'Test alarm',
    String text = 'This is how a BatteryBot alert looks and sounds.',
  }) async {
    calls.add('testAlarm:$style:$sound:${vibrate ? 'vib' : 'quiet'}');
    if (style == 'alarm') {
      activeAlarms.add(ActiveAlarm(
        alarmId: 0,
        title: title,
        text: text,
        startedAtMs: DateTime.now().millisecondsSinceEpoch,
      ));
      lastEvent = AlarmEvent(
        alarmId: 0,
        title: title,
        text: text,
        style: style,
        tsMs: DateTime.now().millisecondsSinceEpoch,
        isTest: true,
      );
    }
  }

  @override
  Future<void> stopAlarm(int id) async {
    calls.add('stopAlarm:$id');
    activeAlarms.removeWhere((a) => a.alarmId == id);
  }

  @override
  Future<void> stopAllAlarms() async {
    calls.add('stopAllAlarms');
    activeAlarms.clear();
  }

  @override
  Future<bool> ensureNotificationPermission() async {
    calls.add('ensureNotificationPermission');
    notificationsGranted = true;
    return true;
  }

  @override
  Future<bool> notificationsEnabled() async => notificationsGranted;

  @override
  Future<void> openNotificationSettings() async {
    calls.add('openNotificationSettings');
  }

  @override
  Future<void> openBatteryUse() async {
    calls.add('openBatteryUse');
  }

  @override
  Future<bool> isIgnoringBatteryOptimizations() async => ignoringOptimizations;

  @override
  Future<void> requestIgnoreBatteryOptimizations() async {
    calls.add('requestIgnoreBatteryOptimizations');
    ignoringOptimizations = true;
  }

  @override
  Future<bool> isServiceRunning() async => monitorRunning;

  @override
  Future<AppInfo> getAppInfo() async {
    return const AppInfo(
      versionName: '13.0.0',
      versionCode: 27000,
      packageName: 'com.darshancomputing.BatteryIndicatorPro',
      sdkInt: 34,
      device: 'Test device',
    );
  }

  @override
  Future<String> writeFile({
    required String fileName,
    required String content,
    String mime = 'text/plain',
  }) async {
    calls.add('writeFile:$fileName');
    writtenFiles.add(content);
    return '/fake/exports/$fileName';
  }

  @override
  Future<String> shareFile({
    required String fileName,
    required String content,
    String mime = 'text/plain',
    String subject = 'BatteryBot Pro',
  }) async {
    calls.add('shareFile:$fileName');
    sharedFiles[fileName] = content;
    writtenFiles.add(content);
    return '/fake/exports/$fileName';
  }

  @override
  Future<bool> requestPinWidget(String which) async {
    calls.add('requestPinWidget:$which');
    return pinWidgetSupported;
  }

  @override
  Future<void> log(String message) async {
    logLines.add(message);
  }

  @override
  Future<void> dispose() async {
    await _controller.close();
  }

  /// Helper for tests that want the JSON round-trip of a backup.
  String backupJson() => jsonEncode({
        'app': 'BatteryBot Pro',
        'format': 1,
        'settings': _settings,
        'alarms': _alarms.map((a) => a.toJson()).toList(),
      });
}
