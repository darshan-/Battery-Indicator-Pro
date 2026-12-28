import 'package:batterybot_pro/core/models.dart';
import 'package:batterybot_pro/core/predictor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PredictorCore', () {
    test('learns a steady charge rate and predicts when the battery is full', () {
      final core = PredictorCore();
      const minute = 60000;
      // Plug in at 50% and charge one point per minute up to 60%.
      core.update(const PredictorReading(kind: PowerKind.charging, plugged: BbPlugged.ac, percent: 50, tsMs: 0));
      for (var i = 1; i <= 10; i++) {
        core.update(PredictorReading(kind: PowerKind.charging, plugged: BbPlugged.ac, percent: 50 + i, tsMs: i * minute));
      }
      // 41 points remain at 1 min each, starting from 60% at t=10min.
      expect(core.predictedAtMs, 10 * minute + 41 * minute);
      expect(core.curChargingStatus, PredictorCore.rechargeAc);
    });

    test('learns a steady discharge rate and predicts when the battery empties', () {
      final core = PredictorCore();
      const minute = 60000;
      core.update(const PredictorReading(kind: PowerKind.unplugged, plugged: 0, percent: 90, tsMs: 0));
      for (var i = 1; i <= 12; i++) {
        core.update(PredictorReading(kind: PowerKind.unplugged, plugged: 0, percent: 90 - i, tsMs: i * 2 * minute));
      }
      // 78% left at two minutes per point once enough points have accumulated.
      expect(core.predictedAtMs, 12 * 2 * minute + 78 * 2 * minute);
    });

    test('session mode uses only the current plug-in cycle', () {
      final core = PredictorCore(predictionType: PredictorCore.sinceStatusChange);
      const minute = 60000;
      core.update(const PredictorReading(kind: PowerKind.charging, plugged: BbPlugged.usb, percent: 30, tsMs: 0));
      for (var i = 1; i <= 5; i++) {
        core.update(PredictorReading(kind: PowerKind.charging, plugged: BbPlugged.usb, percent: 30 + i, tsMs: i * minute));
      }
      expect(core.predictedAtMs, 5 * minute + (101 - 35) * minute);
      expect(core.curChargingStatus, PredictorCore.rechargeUsb);
    });

    test('starting a new session resets direction and updates the forecast', () {
      final core = PredictorCore();
      core.update(const PredictorReading(kind: PowerKind.charging, plugged: BbPlugged.ac, percent: 50, tsMs: 0));
      core.update(const PredictorReading(kind: PowerKind.charging, plugged: BbPlugged.ac, percent: 51, tsMs: 60000));
      final chargedAt = core.predictedAtMs!;
      expect(chargedAt, lessThan(4 * 3600 * 1000));

      final unplugAt = 600000;
      core.update(PredictorReading(kind: PowerKind.unplugged, plugged: 0, percent: 51, tsMs: unplugAt));
      final drainedAt = core.predictedAtMs!;
      expect(drainedAt - unplugAt, greaterThan(5 * 3600 * 1000));
    });

    test('gives no forecast while full or plugged in but not charging', () {
      final core = PredictorCore();
      core.update(const PredictorReading(kind: PowerKind.full, plugged: BbPlugged.ac, percent: 100, tsMs: 0));
      expect(core.predictedAtMs, isNull);
      core.update(const PredictorReading(kind: PowerKind.unplugged, plugged: 0, percent: 100, tsMs: 1000));
      expect(core.predictedAtMs, isNotNull);
    });

    test('falls back to sane defaults without history', () {
      final core = PredictorCore();
      const now = 1800000000000;
      core.update(const PredictorReading(kind: PowerKind.charging, plugged: BbPlugged.ac, percent: 76, tsMs: now));
      // Default AC charge: 3 h per 100% => 1.8 min per point, 25 points to full.
      expect(core.predictedAtMs, now + (25 * 108000));
    });
  });

  group('computePrediction', () {
    const now = 1800000000000;
    final current = FakePredictionFixtures.charging(76, now);

    test('returns null for full and for plugged-but-not-charging states', () {
      final full = current.copyWith(status: BbStatus.full);
      final notCharging = FakePredictionFixtures.charging(76, now).copyWith(status: BbStatus.notCharging);
      expect(computePrediction(logsAscending: const [], current: full, mode: 'auto', nowMs: now), isNull);
      expect(computePrediction(logsAscending: const [], current: notCharging, mode: 'auto', nowMs: now), isNull);
    });

    test('uses recent history to shrink the estimate', () {
      final logs = <LogEntry>[];
      for (var i = 0; i <= 10; i++) {
        logs.add(LogEntry(
          id: i + 1,
          tsMs: now - (10 - i) * 60000,
          level: 66 + i,
          status: BbStatus.charging,
          plugged: BbPlugged.ac,
          tempC: 31,
          voltageMv: 4150,
          currentMa: 1200,
          health: BbHealth.good,
        ));
      }
      final prediction = computePrediction(logsAscending: logs, current: current, mode: 'auto', nowMs: now);
      expect(prediction, isNotNull);
      expect(prediction!.charged, isTrue);
      expect(prediction.remainingMs, closeTo(25 * 60000, 5 * 60000));
    });

    test('all estimate modes produce a forecast when charging', () {
      for (final mode in ['auto', 'sensitive', 'session', 'longTerm']) {
        final p = computePrediction(logsAscending: const [], current: current, mode: mode, nowMs: now);
        expect(p, isNotNull, reason: 'mode $mode');
        expect(p!.remainingMs, greaterThan(0));
      }
    });

    test('discharging forecast reports the remaining duration', () {
      final snapshot = current.copyWith(status: BbStatus.discharging, plugged: 0);
      final p = computePrediction(logsAscending: const [], current: snapshot, mode: 'auto', nowMs: now);
      expect(p, isNotNull);
      expect(p!.charged, isFalse);
      expect(p.remainingMs, greaterThan(12 * 3600 * 1000));
    });

    test('predictorCodeFor maps every setting value', () {
      expect(predictorCodeFor('auto'), PredictorCore.automagic);
      expect(predictorCodeFor('sensitive'), 300000);
      expect(predictorCodeFor('session'), PredictorCore.sinceStatusChange);
      expect(predictorCodeFor('longTerm'), PredictorCore.longTerm);
      expect(predictorCodeFor('unknown'), PredictorCore.automagic);
    });
  });
}

class FakePredictionFixtures {
  static BatterySnapshot charging(int percent, int now) {
    return BatterySnapshot(
      percent: percent,
      level: percent,
      scale: 100,
      status: BbStatus.charging,
      plugged: BbPlugged.ac,
      tempC: 32.0,
      voltageMv: 4180,
      health: BbHealth.good,
      technology: 'Li-ion',
      currentMa: 1240,
      chargeMah: 3420,
      present: true,
      timestampMs: now,
    );
  }
}
