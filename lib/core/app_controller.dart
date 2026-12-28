import 'dart:async';

import 'package:flutter/foundation.dart';

import 'format.dart';
import 'insights.dart';
import 'models.dart';
import 'platform.dart';
import 'predictor.dart';

/// Single source of truth for the UI. It pulls the initial state from the
/// native monitor, follows battery broadcasts and re-derives forecasts,
/// charging sessions and status durations whenever the data changes.
class AppController extends ChangeNotifier {
  AppController({required this.bridge});

  final BatteryBridge bridge;

  bool ready = false;
  String? initError;

  BatterySnapshot snapshot = const BatterySnapshot.empty();
  AppSettings settings = AppSettings.defaults;
  List<LogEntry> logs = []; // newest first
  List<BatteryAlarm> alarms = [];
  List<ActiveAlarm> activeAlarms = [];
  AlarmEvent? alarmEvent;
  AppInfo appInfo = const AppInfo();

  bool notificationsEnabled = true;
  bool ignoringOptimizations = true;
  bool serviceRunning = false;

  List<ChargingSession> sessions = [];
  SessionSummary sessionSummary = SessionSummary.empty;
  Prediction? prediction;
  int statusSince = 0;

  StreamSubscription<BatterySnapshot>? _sub;
  bool _refreshing = false;
  bool _refreshQueued = false;
  int _dismissedEventTs = 0;
  bool _disposed = false;

  BatterySnapshot get lastReading => snapshot;

  Future<void> init() async {
    try {
      settings = AppSettings.fromJson(await bridge.getSettings());
      snapshot = await bridge.getSnapshot();
      logs = await bridge.getLogs();
      alarms = await bridge.getAlarms();
      appInfo = await bridge.getAppInfo();
      activeAlarms = await bridge.getActiveAlarms();
      await _loadSystemState();
      final ev = await bridge.getLastAlarmEvent();
      if (ev != null && ev.tsMs > _dismissedEventTs) alarmEvent = ev;
      _recompute();
      _sub = bridge.snapshots.listen(_onSnapshot);
      ready = true;
      notifyListeners();
      if (!settings.notificationAsked) {
        unawaited(requestNotificationPermission());
      }
    } catch (e) {
      initError = e.toString();
      ready = true;
      notifyListeners();
    }
  }

  Future<void> _loadSystemState() async {
    notificationsEnabled = await bridge.notificationsEnabled();
    ignoringOptimizations = await bridge.isIgnoringBatteryOptimizations();
    serviceRunning = await bridge.isServiceRunning();
  }

  void _onSnapshot(BatterySnapshot next) {
    snapshot = next;
    _recompute();
    notifyListeners();
    unawaited(_refreshFromNative());
  }

  Future<void> _refreshFromNative() async {
    if (_refreshing) {
      _refreshQueued = true;
      return;
    }
    _refreshing = true;
    try {
      final newLogs = await bridge.getLogs();
      final newAlarms = await bridge.getAlarms();
      final newActive = await bridge.getActiveAlarms();
      final ev = await bridge.getLastAlarmEvent();
      final running = await bridge.isServiceRunning();
      if (_disposed) return;
      logs = newLogs;
      alarms = newAlarms;
      activeAlarms = newActive;
      serviceRunning = running;
      if (ev != null && ev.tsMs > _dismissedEventTs) {
        alarmEvent = ev;
      }
      _recompute();
      notifyListeners();
    } catch (_) {
      // A transient channel hiccup should never take the dashboard down.
    } finally {
      _refreshing = false;
      if (_refreshQueued && !_disposed) {
        _refreshQueued = false;
        unawaited(_refreshFromNative());
      }
    }
  }

  void _recompute() {
    final ascending = logs.reversed.toList();
    sessions = deriveChargingSessions(ascending, current: snapshot, nowMs: snapshot.timestampMs);
    sessionSummary = summarizeSessions(sessions);
    statusSince = statusSinceMs(logs, snapshot);
    if (statusSince <= 0) statusSince = snapshot.timestampMs;
    prediction = computePrediction(
      logsAscending: ascending,
      current: snapshot,
      mode: settings.predictionType,
      nowMs: snapshot.timestampMs,
    );
  }

  /// Pull-to-refresh / app-resume refresh.
  Future<void> refreshAll() async {
    try {
      snapshot = await bridge.getSnapshot();
      logs = await bridge.getLogs();
      alarms = await bridge.getAlarms();
      activeAlarms = await bridge.getActiveAlarms();
      final ev = await bridge.getLastAlarmEvent();
      if (ev != null && ev.tsMs > _dismissedEventTs) alarmEvent = ev;
      await _loadSystemState();
      _recompute();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> refreshSystemState() async {
    try {
      await _loadSystemState();
      notifyListeners();
    } catch (_) {}
  }

  // -------------------------------------------------------------- settings

  Future<void> updateSettings(AppSettings Function(AppSettings current) change) async {
    final next = change(settings);
    settings = next;
    _recompute();
    notifyListeners();
    try {
      final saved = await bridge.saveSettings(next.toJson());
      settings = AppSettings.fromJson(saved);
      if (!settings.monitorEnabled) {
        serviceRunning = false;
        activeAlarms = [];
      } else {
        serviceRunning = await bridge.isServiceRunning();
      }
      _recompute();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> requestNotificationPermission() async {
    try {
      final granted = await bridge.ensureNotificationPermission();
      notificationsEnabled = granted && await bridge.notificationsEnabled();
      final next = settings.copyWith(notificationAsked: true);
      settings = next;
      await bridge.saveSettings(next.toJson());
      notifyListeners();
    } catch (_) {}
  }

  // ---------------------------------------------------------------- alarms

  Future<int> addAlarm(BatteryAlarm alarm) async {
    final id = await bridge.saveAlarm(alarm);
    alarms = await bridge.getAlarms();
    notifyListeners();
    return id;
  }

  Future<void> updateAlarm(BatteryAlarm alarm) async {
    await bridge.saveAlarm(alarm);
    alarms = await bridge.getAlarms();
    notifyListeners();
  }

  Future<void> setAlarmEnabled(BatteryAlarm alarm, bool enabled) async {
    await bridge.saveAlarm(alarm.copyWith(enabled: enabled));
    alarms = await bridge.getAlarms();
    notifyListeners();
  }

  Future<void> removeAlarm(int id) async {
    await bridge.deleteAlarm(id);
    alarms = await bridge.getAlarms();
    activeAlarms = await bridge.getActiveAlarms();
    notifyListeners();
  }

  Future<void> testAlarm({
    required String style,
    required String sound,
    required bool vibrate,
    String title = 'Test alarm',
    String text = 'This is how a BatteryBot alert looks and sounds.',
  }) async {
    await bridge.testAlarm(style: style, sound: sound, vibrate: vibrate, title: title, text: text);
    activeAlarms = await bridge.getActiveAlarms();
    final ev = await bridge.getLastAlarmEvent();
    if (ev != null) {
      alarmEvent = ev;
      _dismissedEventTs = 0;
    }
    notifyListeners();
  }

  Future<void> stopRinging() async {
    await bridge.stopAllAlarms();
    activeAlarms = await bridge.getActiveAlarms();
    notifyListeners();
  }

  Future<void> stopAlarm(int id) async {
    await bridge.stopAlarm(id);
    activeAlarms = await bridge.getActiveAlarms();
    notifyListeners();
  }

  void dismissAlarmEvent() {
    if (alarmEvent != null) _dismissedEventTs = alarmEvent!.tsMs;
    alarmEvent = null;
    unawaited(bridge.clearLastAlarmEvent());
    notifyListeners();
  }

  // --------------------------------------------------------------- history

  Future<void> clearHistory() async {
    await bridge.clearLogs();
    logs = [];
    activeAlarms = await bridge.getActiveAlarms();
    _recompute();
    notifyListeners();
  }

  String buildCsv() => csvForLogs(logs);

  Future<String?> exportCsv() async {
    if (logs.isEmpty) return null;
    final now = DateTime.now();
    final name = 'batterybot-history-${now.year}${two(now.month)}${two(now.day)}-${two(now.hour)}${two(now.minute)}.csv';
    return bridge.shareFile(
      fileName: name,
      content: buildCsv(),
      mime: 'text/csv',
      subject: 'BatteryBot Pro history',
    );
  }

  // ---------------------------------------------------------------- backup

  String buildBackup() => backupJsonFor(settings, alarms);

  Future<String> backupSettings() async {
    final now = DateTime.now();
    final name = 'batterybot-backup-${now.year}${two(now.month)}${two(now.day)}.json';
    return bridge.shareFile(
      fileName: name,
      content: buildBackup(),
      mime: 'application/json',
      subject: 'BatteryBot Pro backup',
    );
  }

  /// Replaces the current settings and alarms with a backup. Returns how many
  /// alarms were restored. Throws [FormatException] for invalid input.
  Future<int> restoreBackup(String raw) async {
    final restored = parseBackup(raw);
    settings = restored.settings;
    await bridge.saveSettings(settings.toJson());
    for (final a in [...alarms]) {
      await bridge.deleteAlarm(a.id);
    }
    for (final a in restored.alarms) {
      await bridge.saveAlarm(a.copyWith(id: 0));
    }
    snapshot = await bridge.getSnapshot();
    logs = await bridge.getLogs();
    alarms = await bridge.getAlarms();
    activeAlarms = await bridge.getActiveAlarms();
    await _loadSystemState();
    _recompute();
    notifyListeners();
    return restored.alarms.length;
  }

  // ------------------------------------------------------------- platform

  Future<bool> requestPinWidget(String which) async {
    try {
      return await bridge.requestPinWidget(which);
    } catch (_) {
      return false;
    }
  }

  Future<void> stopMonitoring() async {
    await updateSettings((s) => s.copyWith(monitorEnabled: false));
  }

  Future<void> startMonitoring() async {
    await updateSettings((s) => s.copyWith(monitorEnabled: true));
  }

  @override
  void dispose() {
    _disposed = true;
    _sub?.cancel();
    super.dispose();
  }
}
