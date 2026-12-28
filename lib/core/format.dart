import 'dart:convert';

import 'models.dart';

const List<String> kMonthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const List<String> kMonthNamesLong = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];
const List<String> kWeekdayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String two(int n) => n.toString().padLeft(2, '0');

String formatClock(DateTime dt) => '${two(dt.hour)}:${two(dt.minute)}';

String formatClockSeconds(DateTime dt) => '${two(dt.hour)}:${two(dt.minute)}:${two(dt.second)}';

String formatDateShort(DateTime dt) => '${dt.day} ${kMonthNames[dt.month - 1]}';

String formatDateLong(DateTime dt) => '${kWeekdayShort[dt.weekday - 1]}, ${dt.day} ${kMonthNamesLong[dt.month - 1]} ${dt.year}';

/// "Today" / "Yesterday" / "27 Dec" (adds the year when it differs).
String formatDayLabel(DateTime dt, DateTime now) {
  final d = DateTime(dt.year, dt.month, dt.day);
  final today = DateTime(now.year, now.month, now.day);
  final diff = today.difference(d).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  if (dt.year == now.year) return formatDateShort(dt);
  return '${formatDateShort(dt)} ${dt.year}';
}

String formatRelative(int tsMs, {int? nowMs}) {
  if (tsMs <= 0) return '';
  final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
  final diff = now - tsMs;
  if (diff < 0) return 'just now';
  final minutes = diff ~/ 60000;
  if (minutes < 1) return 'just now';
  if (minutes < 60) return '${minutes}m ago';
  final hours = minutes ~/ 60;
  if (hours < 24) return '${hours}h ago';
  final days = hours ~/ 24;
  if (days == 1) return 'yesterday';
  if (days < 7) return '${days}d ago';
  return formatDateShort(DateTime.fromMillisecondsSinceEpoch(tsMs));
}

/// Compact duration: "<1m", "42m", "1h 12m", "2d 4h".
String formatDurationShort(int ms) {
  if (ms <= 0) return '0m';
  if (ms < 60000) return '<1m';
  final totalMinutes = (ms / 60000).round();
  final days = totalMinutes ~/ (60 * 24);
  final hours = (totalMinutes % (60 * 24)) ~/ 60;
  final minutes = totalMinutes % 60;
  if (days > 0) return hours > 0 ? '${days}d ${hours}h' : '${days}d';
  if (hours > 0) return minutes > 0 ? '${hours}h ${minutes}m' : '${hours}h';
  return '${minutes}m';
}

/// Friendly duration: "42 minutes", "1 hr, 12 min", "2 hours".
String formatDurationLong(int ms) {
  if (ms <= 0) return '0 minutes';
  if (ms < 60000) return 'less than a minute';
  final totalMinutes = (ms / 60000).round();
  final hours = totalMinutes ~/ 60;
  final minutes = totalMinutes % 60;
  if (hours <= 0) return '$totalMinutes ${totalMinutes == 1 ? 'minute' : 'minutes'}';
  if (minutes == 0) return '$hours ${hours == 1 ? 'hour' : 'hours'}';
  return '$hours ${hours == 1 ? 'hr' : 'hrs'}, $minutes min';
}

double tempValue(double c, String unit) => unit == 'f' ? c * 9 / 5 + 32 : c;

/// "32.5°C" (or °F).
String formatTemp(double c, String unit) {
  final v = tempValue(c, unit);
  return '${v.toStringAsFixed(1)}°${unit == 'f' ? 'F' : 'C'}';
}

/// Whole-degree form for alarm thresholds: "45°C" or "113°F".
String formatTempAlarm(double c, String unit) {
  final v = tempValue(c, unit);
  final rounded = v.roundToDouble();
  final text = (v - rounded).abs() < 0.05 ? rounded.toInt().toString() : v.toStringAsFixed(1);
  return '$text°${unit == 'f' ? 'F' : 'C'}';
}

String formatVoltage(int mv) {
  if (mv <= 0) return '—';
  return '${(mv / 1000).toStringAsFixed(2)} V';
}

String formatCurrentMa(int? ma) {
  if (ma == null) return '—';
  if (ma == 0) return '0 mA';
  final sign = ma > 0 ? '+' : '-';
  return '$sign${_groupDigits(ma.abs())} mA';
}

String formatPowerW(double? w) {
  if (w == null) return '—';
  return '${w.toStringAsFixed(1)} W';
}

String _groupDigits(int n) {
  final s = n.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return '${n < 0 ? '-' : ''}$b';
}

String formatChargeMah(int? mah) {
  if (mah == null || mah <= 0) return '—';
  return '${_groupDigits(mah)} mAh';
}

String thresholdNumber(double value) {
  final rounded = value.roundToDouble();
  return (value - rounded).abs() < 0.01 ? rounded.toInt().toString() : value.toStringAsFixed(1);
}

String tempBand(double c) {
  if (c < 10) return 'Cold';
  if (c <= 35) return 'Normal';
  if (c <= 40) return 'Warm';
  return 'Hot';
}

/// Short labels used in the alarm type picker.
String alarmChoiceLabel(String type) {
  switch (type) {
    case AlarmType.fullyCharged:
      return 'Fully charged';
    case AlarmType.chargeDrops:
      return 'Charge drops below';
    case AlarmType.chargeRises:
      return 'Charge rises above';
    case AlarmType.tempDrops:
      return 'Temperature drops below';
    case AlarmType.tempRises:
      return 'Temperature rises above';
    case AlarmType.healthFailure:
      return 'Health fails';
    default:
      return type;
  }
}

/// Card title / alert sentence for an alarm, e.g. "Charge rises above 80%".
String alarmTitle(BatteryAlarm alarm, String tempUnit) {
  switch (alarm.type) {
    case AlarmType.fullyCharged:
      return 'Becomes fully charged';
    case AlarmType.chargeDrops:
      return 'Charge drops below ${thresholdNumber(alarm.threshold)}%';
    case AlarmType.chargeRises:
      return 'Charge rises above ${thresholdNumber(alarm.threshold)}%';
    case AlarmType.tempDrops:
      return 'Temperature drops below ${formatTempAlarm(alarm.threshold, tempUnit)}';
    case AlarmType.tempRises:
      return 'Temperature rises above ${formatTempAlarm(alarm.threshold, tempUnit)}';
    case AlarmType.healthFailure:
      return 'Health fails';
    default:
      return 'Alarm';
  }
}

/// Native wording for fired alarm titles (kept in sync with AlarmEngine.kt).
String alarmFiredTitle(BatteryAlarm alarm, String tempUnit) {
  switch (alarm.type) {
    case AlarmType.fullyCharged:
      return 'Battery is fully charged';
    case AlarmType.chargeDrops:
      return 'Battery charge is below ${thresholdNumber(alarm.threshold)}%';
    case AlarmType.chargeRises:
      return 'Battery charge is above ${thresholdNumber(alarm.threshold)}%';
    case AlarmType.tempDrops:
      return 'Battery temperature is below ${formatTempAlarm(alarm.threshold, tempUnit)}';
    case AlarmType.tempRises:
      return 'Battery temperature is above ${formatTempAlarm(alarm.threshold, tempUnit)}';
    case AlarmType.healthFailure:
      return 'Battery health problem';
    default:
      return 'Battery alert';
  }
}

String alarmSubtitle(BatteryAlarm alarm) {
  final parts = <String>[
    alarm.loops ? 'Looping alarm' : 'Notification',
    alarm.sound == 'notification' ? 'Notification tone' : 'Alarm tone',
    if (alarm.vibrate) 'Vibrate',
  ];
  return parts.join(' · ');
}

/// Mirrors Formats.remainingLine() in the native monitor.
String formatRemainingLine(int ms, {required bool charged, required String verbosity}) {
  final suffix = charged ? ' until charged' : ' left';
  if (ms <= 0) return charged ? 'Finishing charge' : 'Battery empty';
  final totalMinutes = (ms / 60000).round().clamp(1, 1 << 40);
  final days = totalMinutes ~/ (60 * 24);
  final hours = (totalMinutes % (60 * 24)) ~/ 60;
  final minutes = totalMinutes % 60;
  if (days > 0) {
    final h = minutes >= 30 ? hours + 1 : hours;
    return h > 0 ? '${days}d ${h}h$suffix' : '${days}d$suffix';
  }
  if (hours > 0) {
    final hUnit = hours == 1 ? 'hour' : 'hours';
    final mUnit = minutes == 1 ? 'minute' : 'minutes';
    if (verbosity == 'condensed') return '${hours}h ${minutes}m$suffix';
    if (verbosity == 'verbose') return '$hours $hUnit, $minutes $mUnit$suffix';
    return '$hours ${hours == 1 ? 'hr' : 'hrs'}, $minutes ${minutes == 1 ? 'min' : 'mins'}$suffix';
  }
  final mUnit = totalMinutes == 1 ? 'minute' : 'minutes';
  if (verbosity == 'condensed') return '${totalMinutes}m$suffix';
  return '$totalMinutes $mUnit$suffix';
}

String formatStatusDurationPhrase(String category, int sinceMs, int nowMs) {
  const labels = {
    'charging': 'Charging',
    'full': 'Fully charged',
    'unplugged': 'Unplugged',
    'plugged': 'Plugged in',
  };
  final label = labels[category] ?? 'Discharging';
  final elapsed = nowMs - sinceMs;
  if (elapsed < 60 * 60 * 1000) {
    return '$label since ${formatClock(DateTime.fromMillisecondsSinceEpoch(sinceMs))}';
  }
  return '$label for ${formatDurationLong(elapsed)}';
}

String vitalsLine(BatterySnapshot s, String tempUnit) {
  final parts = <String>[s.healthLabel, formatTemp(s.tempC, tempUnit)];
  if (s.voltageMv > 0) parts.add(formatVoltage(s.voltageMv));
  return parts.join(' · ');
}

/// Builds the two-line content of the ongoing notification for previews.
({String top, String bottom}) notificationPreviewLines({
  required AppSettings settings,
  required BatterySnapshot snapshot,
  required int? predictionMs,
  required bool predictionCharged,
  required int statusSinceMs,
  int? nowMs,
}) {
  final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
  String line(String which) {
    switch (which) {
      case 'remaining':
        if (snapshot.full) return 'Fully charged';
        if (predictionMs != null) {
          return formatRemainingLine(predictionMs, charged: predictionCharged, verbosity: settings.verbosity);
        }
        return snapshot.statusLabel;
      case 'vitals':
        return vitalsLine(snapshot, settings.tempUnit);
      case 'statusDuration':
        return formatStatusDurationPhrase(snapshot.statusCategory, statusSinceMs, now);
      default:
        return '';
    }
  }

  return (top: line(settings.topLine), bottom: line(settings.bottomLine));
}

String _csvField(String value) {
  if (value.contains(',') || value.contains('"') || value.contains('\n')) {
    return '"${value.replaceAll('"', '""')}"';
  }
  return value;
}

/// CSV export in chronological order (oldest first).
String csvForLogs(List<LogEntry> logsDescending) {
  final rows = [...logsDescending]..sort((a, b) => a.tsMs.compareTo(b.tsMs));
  final b = StringBuffer()
    ..writeln('timestamp,date,time,level_percent,status,plugged,temperature_c,temperature_f,voltage_v,current_ma,health');
  for (final e in rows) {
    final dt = DateTime.fromMillisecondsSinceEpoch(e.tsMs);
    b.writeln([
      DateTime.fromMillisecondsSinceEpoch(e.tsMs, isUtc: true).toIso8601String(),
      '${dt.year}-${two(dt.month)}-${two(dt.day)}',
      formatClockSeconds(dt),
      e.level.toString(),
      _csvField(e.statusLabel),
      _csvField(e.pluggedLabel),
      e.tempC.toStringAsFixed(1),
      e.tempF.toStringAsFixed(1),
      (e.voltageMv / 1000).toStringAsFixed(3),
      e.currentMa?.toString() ?? '',
      e.health.toString(),
    ].join(','));
  }
  return b.toString();
}

String backupJsonFor(AppSettings settings, List<BatteryAlarm> alarms, {DateTime? now}) {
  final ts = now ?? DateTime.now();
  final alarmJson = alarms.map((a) {
    final j = a.toJson();
    j.remove('id');
    j.remove('lastTriggered');
    return j;
  }).toList();
  return const JsonEncoder.withIndent('  ').convert({
    'app': 'BatteryBot Pro',
    'format': 1,
    'exportedAt': ts.toUtc().toIso8601String(),
    'settings': settings.toJson(),
    'alarms': alarmJson,
  });
}

class RestoredBackup {
  const RestoredBackup({required this.settings, required this.alarms});
  final AppSettings settings;
  final List<BatteryAlarm> alarms;
}

RestoredBackup parseBackup(String raw) {
  dynamic decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (_) {
    throw const FormatException('That does not look like a BatteryBot backup file.');
  }
  if (decoded is! Map<String, dynamic> || decoded['settings'] is! Map<String, dynamic>) {
    throw const FormatException('The backup is missing its settings section.');
  }
  final settingsJson = Map<String, dynamic>.from(decoded['settings'] as Map);
  final alarmList = <BatteryAlarm>[];
  final rawAlarms = decoded['alarms'];
  if (rawAlarms is List) {
    for (final item in rawAlarms) {
      if (item is Map) {
        final m = Map<String, dynamic>.from(item);
        if (!AlarmType.all.contains(m['type'])) continue;
        m['id'] = 0;
        m['lastTriggered'] = 0;
        alarmList.add(BatteryAlarm.fromJson(m));
      }
    }
  }
  return RestoredBackup(settings: AppSettings.fromJson(settingsJson), alarms: alarmList);
}
