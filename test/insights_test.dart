import 'package:batterybot_pro/core/insights.dart';
import 'package:batterybot_pro/core/models.dart';
import 'package:flutter_test/flutter_test.dart';

LogEntry e({
  int id = 1,
  required int ts,
  required int level,
  int status = BbStatus.charging,
  int plugged = BbPlugged.ac,
}) {
  return LogEntry(
    id: id,
    tsMs: ts,
    level: level,
    status: status,
    plugged: plugged,
    tempC: 31.5,
    voltageMv: 4100,
    currentMa: 1100,
    health: BbHealth.good,
  );
}

void main() {
  group('deriveChargingSessions', () {
    test('groups a contiguous charging run into one session', () {
      final logs = [
        e(id: 1, ts: 0, level: 80, status: BbStatus.discharging, plugged: 0),
        e(id: 2, ts: 60000, level: 40, status: BbStatus.charging),
        e(id: 3, ts: 360000, level: 45),
        e(id: 4, ts: 660000, level: 50),
        e(id: 5, ts: 720000, level: 50, status: BbStatus.discharging, plugged: 0),
      ];
      final sessions = deriveChargingSessions(logs);
      expect(sessions, hasLength(1));
      expect(sessions.first.startLevel, 40);
      expect(sessions.first.endLevel, 50);
      expect(sessions.first.gained, 10);
      expect(sessions.first.durationMs, 600000);
      expect(sessions.first.speedPctPerHour, closeTo(60, 0.001));
      expect(sessions.first.ongoing, isFalse);
      expect(sessions.first.pluggedLabel, 'AC');
    });

    test('ignores tiny runs under a minute or under one percent', () {
      final logs = [
        e(id: 1, ts: 0, level: 40),
        e(id: 2, ts: 30000, level: 41),
        e(id: 3, ts: 40000, level: 40, status: BbStatus.discharging, plugged: 0),
        e(id: 4, ts: 100000, level: 40),
        e(id: 5, ts: 200000, level: 40),
        e(id: 6, ts: 210000, level: 39, status: BbStatus.discharging, plugged: 0),
      ];
      expect(deriveChargingSessions(logs), isEmpty);
    });

    test('extends the final session to now while still charging', () {
      final logs = [
        e(id: 1, ts: 0, level: 30),
        e(id: 2, ts: 300000, level: 40),
      ];
      final current = BatterySnapshot(
        percent: 46,
        level: 46,
        scale: 100,
        status: BbStatus.charging,
        plugged: BbPlugged.ac,
        tempC: 32,
        voltageMv: 4200,
        health: BbHealth.good,
        technology: 'Li-ion',
        currentMa: 1500,
        chargeMah: 3000,
        present: true,
        timestampMs: 360000,
      );
      final sessions = deriveChargingSessions(logs, current: current, nowMs: 360000);
      expect(sessions, hasLength(1));
      expect(sessions.first.ongoing, isTrue);
      expect(sessions.first.endLevel, 46);
      expect(sessions.first.endTsMs, 360000);
    });

    test('summarize aggregates completed sessions only', () {
      final sessions = [
        const ChargingSession(startTsMs: 0, endTsMs: 3600000, startLevel: 20, endLevel: 30, plugged: BbPlugged.ac),
        const ChargingSession(startTsMs: 0, endTsMs: 1800000, startLevel: 50, endLevel: 60, plugged: BbPlugged.usb),
        const ChargingSession(
          startTsMs: 0,
          endTsMs: 60000,
          startLevel: 70,
          endLevel: 71,
          plugged: BbPlugged.ac,
          ongoing: true,
        ),
      ];
      final s = summarizeSessions(sessions);
      expect(s.count, 2);
      expect(s.totalGained, 20);
      expect(s.avgSpeedPctPerHour, closeTo(20 / 1.5, 0.001)); // 6.67 h? 1h + 0.5h => 13.33 %/h
      expect(s.bestSpeedPctPerHour, closeTo(20, 0.001));
      expect(s.avgDurationMs, 2700000);
      expect(summarizeSessions(const []).count, 0);
      expect(summarizeSessions(const []).avgSpeedPctPerHour, isNull);
    });
  });

  group('statusSinceMs', () {
    test('walks back through the contiguous run of the current category', () {
      final logsDesc = [
        e(id: 5, ts: 500, level: 41),
        e(id: 4, ts: 400, level: 40),
        e(id: 3, ts: 300, level: 40, status: BbStatus.discharging, plugged: 0),
      ];
      final snap = e(id: 6, ts: 600, level: 42);
      final current = BatterySnapshot(
        percent: 42,
        level: 42,
        scale: 100,
        status: BbStatus.charging,
        plugged: BbPlugged.ac,
        tempC: 31.5,
        voltageMv: 4100,
        health: BbHealth.good,
        technology: '',
        currentMa: null,
        chargeMah: null,
        present: true,
        timestampMs: snap.tsMs,
      );
      expect(statusSinceMs(logsDesc, current), 400);
      final unplugged = current.copyWith(status: BbStatus.discharging, plugged: 0);
      // A stale newest log of another category means the change happened now.
      expect(statusSinceMs(logsDesc, unplugged), 600);
      final unpluggedLogs = [
        e(id: 15, ts: 500, level: 41, status: BbStatus.discharging, plugged: 0),
        e(id: 14, ts: 400, level: 40, status: BbStatus.discharging, plugged: 0),
        e(id: 13, ts: 300, level: 40),
      ];
      expect(statusSinceMs(unpluggedLogs, unplugged), 400);
      expect(statusSinceMs(const [], unplugged), 600);
    });
  });

  group('filters and ranges', () {
    final logsDesc = [
      e(id: 3, ts: 3000, level: 90, status: BbStatus.full),
      e(id: 2, ts: 2000, level: 80, status: BbStatus.charging, plugged: BbPlugged.usb),
      e(id: 1, ts: 1000, level: 79, status: BbStatus.discharging, plugged: 0),
    ];

    test('filterLogs matches status buckets', () {
      expect(filterLogs(logsDesc, statusFilter: 'all'), hasLength(3));
      expect(filterLogs(logsDesc, statusFilter: 'charging').single.id, 2);
      expect(filterLogs(logsDesc, statusFilter: 'battery').single.id, 1);
      expect(filterLogs(logsDesc, statusFilter: 'full').single.id, 3);
      expect(filterLogs(logsDesc, statusFilter: 'plugged'), isEmpty);
      expect(filterLogs(logsDesc, sinceMs: 2500).single.id, 3);
    });

    test('chartLogs returns ascending entries inside the selected range', () {
      final all = chartLogs(logsDesc, const HistoryRange('ALL', null));
      expect(all.map((l) => l.id).toList(), [1, 2, 3]);
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final recentLogs = [
        e(id: 3, ts: nowMs - 1000, level: 90, status: BbStatus.full),
        e(id: 2, ts: nowMs - 60000, level: 80),
        e(id: 1, ts: nowMs - 1800000, level: 79, status: BbStatus.discharging, plugged: 0),
      ];
      final hour = chartLogs(recentLogs, const HistoryRange('1H', 3600000));
      expect(hour.map((l) => l.id).toList(), [1, 2, 3]);
      final tiny = chartLogs(recentLogs, const HistoryRange('tiny', 1500));
      expect(tiny.map((l) => l.id).toList(), [3]);
    });
  });
}
