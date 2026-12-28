import 'models.dart';

class ChargingSession {
  const ChargingSession({
    required this.startTsMs,
    required this.endTsMs,
    required this.startLevel,
    required this.endLevel,
    required this.plugged,
    this.ongoing = false,
  });

  final int startTsMs;
  final int endTsMs;
  final int startLevel;
  final int endLevel;
  final int plugged;
  final bool ongoing;

  int get gained => endLevel - startLevel;
  int get durationMs => endTsMs - startTsMs;
  double get durationHours => durationMs / 3600000.0;
  double? get speedPctPerHour => durationHours > 0 ? gained / durationHours : null;

  String get pluggedLabel {
    switch (plugged) {
      case BbPlugged.ac:
        return 'AC';
      case BbPlugged.usb:
        return 'USB';
      case BbPlugged.wireless:
        return 'Wireless';
      case BbPlugged.dock:
        return 'Dock';
      default:
        return 'Cable';
    }
  }
}

/// Derives charging sessions from the history log (ascending by time).
/// A session is a contiguous run of charging entries. It is kept when it
/// lasts at least a minute and adds at least one percentage point.
List<ChargingSession> deriveChargingSessions(
  List<LogEntry> logsAscending, {
  BatterySnapshot? current,
  int? nowMs,
}) {
  final sessions = <ChargingSession>[];
  LogEntry? first;
  LogEntry? last;

  void close({bool atEnd = false}) {
    if (first != null && last != null) {
      var endTs = last!.tsMs;
      var endLevel = last!.level;
      var ongoing = false;
      if (atEnd && current != null && current.charging) {
        endTs = nowMs ?? current.timestampMs;
        endLevel = current.percent;
        ongoing = true;
      }
      if (endTs - first!.tsMs >= 60000 && endLevel - first!.level >= 1) {
        sessions.add(ChargingSession(
          startTsMs: first!.tsMs,
          endTsMs: endTs,
          startLevel: first!.level,
          endLevel: endLevel,
          plugged: first!.plugged,
          ongoing: ongoing,
        ));
      }
    }
    first = null;
    last = null;
  }

  for (final e in logsAscending) {
    if (e.charging) {
      first ??= e;
      last = e;
    } else {
      close();
    }
  }
  close(atEnd: true);
  return sessions;
}

class SessionSummary {
  const SessionSummary({
    required this.count,
    required this.totalGained,
    required this.avgSpeedPctPerHour,
    required this.bestSpeedPctPerHour,
    required this.avgDurationMs,
  });

  final int count;
  final int totalGained;
  final double? avgSpeedPctPerHour;
  final double? bestSpeedPctPerHour;
  final int avgDurationMs;

  static const empty = SessionSummary(
    count: 0,
    totalGained: 0,
    avgSpeedPctPerHour: null,
    bestSpeedPctPerHour: null,
    avgDurationMs: 0,
  );
}

/// Aggregates completed sessions (the in-progress one is left out so its speed
/// is not understated by a short elapsed time).
SessionSummary summarizeSessions(List<ChargingSession> sessions) {
  final done = sessions.where((s) => !s.ongoing).toList();
  if (done.isEmpty) return SessionSummary.empty;
  var totalGained = 0;
  var totalHours = 0.0;
  var totalMs = 0;
  double? best;
  for (final s in done) {
    totalGained += s.gained;
    totalHours += s.durationHours;
    totalMs += s.durationMs;
    final speed = s.speedPctPerHour;
    if (speed != null && (best == null || speed > best)) best = speed;
  }
  return SessionSummary(
    count: done.length,
    totalGained: totalGained,
    avgSpeedPctPerHour: totalHours > 0 ? totalGained / totalHours : null,
    bestSpeedPctPerHour: best,
    avgDurationMs: totalMs ~/ done.length,
  );
}

/// How long the current status (charging / unplugged / full / plugged) has held.
int statusSinceMs(List<LogEntry> logsDescending, BatterySnapshot current) {
  final cat = current.statusCategory;
  var since = current.timestampMs;
  for (final e in logsDescending) {
    if (e.statusCategory == cat) {
      since = e.tsMs;
    } else {
      break;
    }
  }
  return since;
}

class HistoryRange {
  const HistoryRange(this.label, this.durationMs);
  final String label;
  final int? durationMs;
}

const List<HistoryRange> kHistoryRanges = [
  HistoryRange('24H', 24 * 3600 * 1000),
  HistoryRange('7D', 7 * 24 * 3600 * 1000),
  HistoryRange('30D', 30 * 24 * 3600 * 1000),
  HistoryRange('ALL', null),
];

List<LogEntry> filterLogs(
  List<LogEntry> logsDescending, {
  int? sinceMs,
  String statusFilter = 'all',
}) {
  return logsDescending.where((e) {
    if (sinceMs != null && e.tsMs < sinceMs) return false;
    switch (statusFilter) {
      case 'charging':
        return e.charging;
      case 'battery':
        return !e.charging && !e.full && !e.pluggedIn;
      case 'full':
        return e.full;
      case 'plugged':
        return e.pluggedIn && !e.charging && !e.full;
      default:
        return true;
    }
  }).toList();
}

/// Chronological entries inside the selected time range, with a minimum of
/// consecutive points for drawing a chart line.
List<LogEntry> chartLogs(List<LogEntry> logsDescending, HistoryRange range) {
  final since = range.durationMs == null
      ? null
      : DateTime.now().millisecondsSinceEpoch - range.durationMs!;
  final out = logsDescending.where((e) => since == null || e.tsMs >= since).toList();
  out.sort((a, b) => a.tsMs.compareTo(b.tsMs));
  return out;
}
