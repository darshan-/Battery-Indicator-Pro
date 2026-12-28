import 'dart:convert';

import 'package:flutter/services.dart';

import 'models.dart';

/// Everything the app needs from the Android monitor, expressed as plain
/// async methods so widgets and tests never talk to platform channels directly.
abstract class BatteryBridge {
  Stream<BatterySnapshot> get snapshots;

  Future<BatterySnapshot> getSnapshot();

  Future<Map<String, dynamic>> getSettings();
  Future<Map<String, dynamic>> saveSettings(Map<String, dynamic> settings);

  Future<List<LogEntry>> getLogs({int limit = 3000});
  Future<void> clearLogs();

  Future<List<BatteryAlarm>> getAlarms();
  Future<int> saveAlarm(BatteryAlarm alarm);
  Future<void> deleteAlarm(int id);

  Future<List<ActiveAlarm>> getActiveAlarms();
  Future<AlarmEvent?> getLastAlarmEvent();
  Future<void> clearLastAlarmEvent();
  Future<void> testAlarm({
    required String style,
    required String sound,
    required bool vibrate,
    String title,
    String text,
  });
  Future<void> stopAlarm(int id);
  Future<void> stopAllAlarms();

  Future<bool> ensureNotificationPermission();
  Future<bool> notificationsEnabled();
  Future<void> openNotificationSettings();
  Future<void> openBatteryUse();
  Future<bool> isIgnoringBatteryOptimizations();
  Future<void> requestIgnoreBatteryOptimizations();
  Future<bool> isServiceRunning();
  Future<AppInfo> getAppInfo();

  Future<String> writeFile({required String fileName, required String content, String mime = 'text/plain'});
  Future<String> shareFile({
    required String fileName,
    required String content,
    String mime = 'text/plain',
    String subject = 'BatteryBot Pro',
  });
  Future<bool> requestPinWidget(String which);
  Future<void> log(String message);

  Future<void> dispose();
}

/// Production bridge over the `batterybot/native` method channel and the
/// `batterybot/battery` event channel.
class NativeBatteryBridge implements BatteryBridge {
  static const MethodChannel _method = MethodChannel('batterybot/native');
  static const EventChannel _events = EventChannel('batterybot/battery');

  Stream<BatterySnapshot>? _stream;

  @override
  Stream<BatterySnapshot> get snapshots {
    return _stream ??= _events
        .receiveBroadcastStream()
        .map((event) => BatterySnapshot.fromJson(_decodeMap(event)))
        .handleError((Object _) {});
  }

  static Map<String, dynamic> _decodeMap(dynamic raw) {
    if (raw is String) {
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    }
    return Map<String, dynamic>.from(raw as Map);
  }

  Future<String> _string(String method, [dynamic args]) async {
    final res = await _method.invokeMethod<String>(method, args);
    return res ?? '';
  }

  @override
  Future<BatterySnapshot> getSnapshot() async {
    return BatterySnapshot.fromJson(_decodeMap(await _string('getSnapshot')));
  }

  @override
  Future<Map<String, dynamic>> getSettings() async {
    return _decodeMap(await _string('getSettings'));
  }

  @override
  Future<Map<String, dynamic>> saveSettings(Map<String, dynamic> settings) async {
    return _decodeMap(await _string('saveSettings', jsonEncode(settings)));
  }

  @override
  Future<List<LogEntry>> getLogs({int limit = 3000}) async {
    final raw = await _string('getLogs', limit);
    final list = jsonDecode(raw) as List;
    return list.map((e) => LogEntry.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  @override
  Future<void> clearLogs() async {
    await _method.invokeMethod('clearLogs');
  }

  @override
  Future<List<BatteryAlarm>> getAlarms() async {
    final raw = await _string('getAlarms');
    final list = jsonDecode(raw) as List;
    return list.map((e) => BatteryAlarm.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  @override
  Future<int> saveAlarm(BatteryAlarm alarm) async {
    final res = await _method.invokeMethod('saveAlarm', jsonEncode(alarm.toJson()));
    return (res as num?)?.toInt() ?? 0;
  }

  @override
  Future<void> deleteAlarm(int id) async {
    await _method.invokeMethod('deleteAlarm', id);
  }

  @override
  Future<List<ActiveAlarm>> getActiveAlarms() async {
    final raw = await _string('getActiveAlarms');
    final list = jsonDecode(raw) as List;
    return list.map((e) => ActiveAlarm.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  @override
  Future<AlarmEvent?> getLastAlarmEvent() async {
    final raw = await _string('getLastAlarmEvent');
    if (raw.isEmpty) return null;
    return AlarmEvent.fromJson(_decodeMap(raw));
  }

  @override
  Future<void> clearLastAlarmEvent() async {
    await _method.invokeMethod('clearLastAlarmEvent');
  }

  @override
  Future<void> testAlarm({
    required String style,
    required String sound,
    required bool vibrate,
    String title = 'Test alarm',
    String text = 'This is how a BatteryBot alert looks and sounds.',
  }) async {
    await _method.invokeMethod('testAlarm', jsonEncode({
      'style': style,
      'sound': sound,
      'vibrate': vibrate,
      'title': title,
      'text': text,
    }));
  }

  @override
  Future<void> stopAlarm(int id) async {
    await _method.invokeMethod('stopAlarm', id);
  }

  @override
  Future<void> stopAllAlarms() async {
    await _method.invokeMethod('stopAllAlarms');
  }

  @override
  Future<bool> ensureNotificationPermission() async {
    final res = await _method.invokeMethod('ensureNotificationPermission');
    return res == true;
  }

  @override
  Future<bool> notificationsEnabled() async {
    final res = await _method.invokeMethod('notificationsEnabled');
    return res == true;
  }

  @override
  Future<void> openNotificationSettings() async {
    await _method.invokeMethod('openNotificationSettings');
  }

  @override
  Future<void> openBatteryUse() async {
    await _method.invokeMethod('openBatteryUse');
  }

  @override
  Future<bool> isIgnoringBatteryOptimizations() async {
    final res = await _method.invokeMethod('isIgnoringBatteryOptimizations');
    return res == true;
  }

  @override
  Future<void> requestIgnoreBatteryOptimizations() async {
    await _method.invokeMethod('requestIgnoreBatteryOptimizations');
  }

  @override
  Future<bool> isServiceRunning() async {
    final res = await _method.invokeMethod('isServiceRunning');
    return res == true;
  }

  @override
  Future<AppInfo> getAppInfo() async {
    return AppInfo.fromJson(_decodeMap(await _string('getAppInfo')));
  }

  @override
  Future<String> writeFile({
    required String fileName,
    required String content,
    String mime = 'text/plain',
  }) async {
    return _string('writeFile', jsonEncode({'fileName': fileName, 'content': content, 'mime': mime}));
  }

  @override
  Future<String> shareFile({
    required String fileName,
    required String content,
    String mime = 'text/plain',
    String subject = 'BatteryBot Pro',
  }) async {
    return _string('shareFile', jsonEncode({
      'fileName': fileName,
      'content': content,
      'mime': mime,
      'subject': subject,
    }));
  }

  @override
  Future<bool> requestPinWidget(String which) async {
    final res = await _method.invokeMethod('requestPinWidget', which);
    return res == true;
  }

  @override
  Future<void> log(String message) async {
    await _method.invokeMethod('log', jsonEncode({'message': message}));
  }

  @override
  Future<void> dispose() async {}
}
