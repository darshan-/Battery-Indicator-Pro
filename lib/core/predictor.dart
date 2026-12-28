import 'dart:math' as math;

import 'models.dart';

enum PowerKind { unknown, charging, unplugged, notCharging, full }

PowerKind powerKindFor(int status, int plugged) {
  if (status == BbStatus.charging) return PowerKind.charging;
  if (status == BbStatus.full) return PowerKind.full;
  if (plugged == BbPlugged.unplugged) return PowerKind.unplugged;
  return PowerKind.notCharging;
}

class PredictorReading {
  const PredictorReading({
    required this.kind,
    required this.plugged,
    required this.percent,
    required this.tsMs,
  });

  final PowerKind kind;
  final int plugged;
  final int percent;
  final int tsMs;

  factory PredictorReading.fromSnapshot(BatterySnapshot s, {int? tsMs}) {
    return PredictorReading(
      kind: powerKindFor(s.status, s.plugged),
      plugged: s.plugged,
      percent: s.percent.clamp(0, 100),
      tsMs: tsMs ?? DateTime.now().millisecondsSinceEpoch,
    );
  }

  factory PredictorReading.fromLog(LogEntry e) {
    return PredictorReading(
      kind: powerKindFor(e.status, e.plugged),
      plugged: e.plugged,
      percent: e.level.clamp(0, 100),
      tsMs: e.tsMs,
    );
  }
}

/// Dart port of BatteryBot's time-remaining estimator (PredictorCore.java).
/// It learns milliseconds-per-percentage-point for each charging mode and
/// blends recent samples with a long-term average.
class PredictorCore {
  PredictorCore({
    double aveDischarge = -1,
    double aveRechargeAc = -1,
    double aveRechargeWl = -1,
    double aveRechargeUsb = -1,
    this.predictionType = automagic,
  }) : _average = [
          aveDischarge == -1 ? _defaults[discharge] : aveDischarge,
          aveRechargeAc == -1 ? _defaults[rechargeAc] : aveRechargeAc,
          aveRechargeWl == -1 ? _defaults[rechargeWl] : aveRechargeWl,
          aveRechargeUsb == -1 ? _defaults[rechargeUsb] : aveRechargeUsb,
        ];

  static const int discharge = 0;
  static const int rechargeAc = 1;
  static const int rechargeWl = 2;
  static const int rechargeUsb = 3;

  static const int oneMinute = 60 * 1000;
  static const int fiveMinutes = oneMinute * 5;

  static const int sinceStatusChange = -1;
  static const int longTerm = -2;
  static const int automagic = -3;

  static const int _minPrediction = oneMinute;
  static const double _weightOldAverage = 0.998;
  static const double _weightNewData = 1 - _weightOldAverage;

  /// Default ms per percent: 24 h discharge, 3 h AC, 4 h wireless, 6 h USB.
  static const List<double> _defaults = [864000.0, 108000.0, 144000.0, 216000.0];

  int predictionType;

  final List<int> _timestamps = List<int>.filled(101, 0);
  final List<double> _average;

  int _tsHead = 0;
  int _lastLevel = 0;
  PowerKind? _lastKind;
  int _lastPlugged = 0;
  int _lastPrediction = 0;
  double _lastRecentAverage = 0;
  int _dirInc = 1;
  int _now = 0;
  bool _usePartial = false;
  bool _initial = false;
  int _curChargingStatus = discharge;
  PredictorReading? _cur;

  int get curChargingStatus => _curChargingStatus;

  void setPredictionType(int type) {
    if (type == predictionType) return;
    predictionType = type;
    if (_cur == null) return;
    _usePartial = false;
    _lastPrediction = _prediction();
    if (_timestamps[_lastLevel] != _now && _shouldUsePartial()) {
      _usePartial = true;
      _lastPrediction = _prediction();
    }
    _saveLastPredictionToInfo();
  }

  void update(PredictorReading info) {
    if (info.kind == PowerKind.unknown) return;
    _cur = info;
    _curChargingStatus = _chargingStatusFor(info);
    _now = info.tsMs;

    if (_lastPrediction < _now + _minPrediction) {
      _lastPrediction = _now + _minPrediction;
    }

    if (_lastKind != info.kind ||
        _lastPlugged != info.plugged ||
        info.kind == PowerKind.full ||
        (info.kind == PowerKind.charging && info.percent < _tsHead) ||
        (info.kind == PowerKind.unplugged && info.percent > _tsHead)) {
      _initial = true;
      _usePartial = false;
      _tsHead = info.percent;
      _dirInc = info.kind == PowerKind.charging ? -1 : 1;
      _timestamps[info.percent] = _now;
      _updateInfoPrediction();
      return;
    }

    if ((info.kind == PowerKind.charging && info.percent < _lastLevel) ||
        (info.kind != PowerKind.charging && info.percent > _lastLevel)) {
      _usePartial = false;
      _timestamps[info.percent] = _now;
      _updateInfoPrediction();
      return;
    }

    final levelDiff = (info.percent - _lastLevel).abs();
    if (levelDiff == 0) {
      if (_shouldUsePartial()) {
        _usePartial = true;
      } else {
        return;
      }
    } else {
      _usePartial = false;
      final msDiff = (_now - _timestamps[_lastLevel]).toDouble();
      final msPerPoint = msDiff / levelDiff;
      for (var i = 0; i < levelDiff; i++) {
        final idx = info.percent + i * _dirInc;
        if (idx >= 0 && idx <= 100) {
          _timestamps[idx] = _now - (i * msPerPoint).round();
        }
      }
      // The initial level change may happen promptly and should not shorten the prediction.
      if (_initial && msPerPoint < _lastRecentAverage) {
        _initial = false;
        _tsHead = info.percent;
        _setLasts();
        return;
      }
      _initial = false;
      _average[_curChargingStatus] =
          _average[_curChargingStatus] * _weightOldAverage + msPerPoint * _weightNewData;
    }
    _updateInfoPrediction();
  }

  double get longTermAverage => _average[_curChargingStatus];

  /// Predicted completion timestamp (ms since epoch), or null when unknown.
  int? get predictedAtMs {
    final cur = _cur;
    if (cur == null) return null;
    final p = _prediction();
    if (p <= 0) return null;
    return p < _now + _minPrediction ? _now + _minPrediction : p;
  }

  void _updateInfoPrediction() {
    _lastPrediction = _prediction();
    _saveLastPredictionToInfo();
    _setLasts();
  }

  void _saveLastPredictionToInfo() {
    if (_lastPrediction < _now + _minPrediction) {
      _lastPrediction = _now + _minPrediction;
    }
  }

  int _prediction() {
    final cur = _cur;
    if (cur == null) return 0;
    if (cur.kind == PowerKind.charging) return _whenCharged();
    if (cur.kind == PowerKind.unplugged) return _whenDrained();
    return 0;
  }

  int _whenDrained() {
    final cur = _cur!;
    var level = cur.percent;
    var from = _timestamps[cur.percent];
    if (_usePartial) {
      level -= _dirInc;
      from = _now;
    }
    level = level.clamp(0, 100);
    return from + (_recentAverage() * level).round();
  }

  int _whenCharged() {
    final cur = _cur!;
    var level = cur.percent;
    var from = _timestamps[cur.percent];
    if (_usePartial) {
      level -= _dirInc;
      from = _now;
    }
    level = level.clamp(0, 100);
    return from + ((101 - level) * _recentAverage()).round();
  }

  void _setLasts() {
    final cur = _cur!;
    _lastLevel = cur.percent;
    _lastKind = cur.kind;
    _lastPlugged = cur.plugged;
    _lastRecentAverage = _recentAverage();
  }

  double _recentAverage() {
    if (predictionType > 100) return _recentAverageByTime(predictionType);
    if (predictionType > 0) return _recentAverageByPoints(predictionType);
    if (predictionType == sinceStatusChange) return _recentAverageBySession();
    if (predictionType == automagic) {
      return _middleOf(
        _recentAverageByTime(fiveMinutes),
        _recentAverageByPoints(5),
        _average[_curChargingStatus],
      );
    }
    return _average[_curChargingStatus];
  }

  double _middleOf(double first, double second, double third) {
    if ((first >= second && second >= third) || (third >= second && second >= first)) {
      return second;
    } else if ((second >= first && first >= third) || (third >= first && first >= second)) {
      return first;
    }
    return third;
  }

  bool _shouldUsePartial() {
    if (_usePartial) return true;
    final msDiff = (_now - _timestamps[_lastLevel]).toDouble();
    if (msDiff <= _lastRecentAverage) return false;
    if (_predictionIfPartial() <= _lastPrediction) return false;
    return true;
  }

  int _predictionIfPartial() {
    final old = _usePartial;
    _usePartial = true;
    final ret = _prediction();
    _usePartial = old;
    return ret;
  }

  double _recentAverageByTime(int durationMs) {
    var totalPoints = 0.0;
    var neededMs = durationMs.toDouble();
    final cur = _cur!;
    var start = cur.percent;
    if (_usePartial) start -= _dirInc;

    var i = start;
    var guard = 0;
    while (i != _tsHead && guard < 300) {
      guard++;
      if (i < 0) i = 0;
      if (i > 100) i = 100;
      double potentialMs;
      if ((i == start && _usePartial) || (i + _dirInc > 100) || (i + _dirInc < 0)) {
        potentialMs = (_now - _timestamps[cur.percent]).toDouble();
      } else {
        potentialMs = (_timestamps[i] - _timestamps[i + _dirInc]).toDouble();
      }
      if (potentialMs > neededMs) {
        totalPoints += neededMs / potentialMs;
        neededMs = 0;
        break;
      }
      totalPoints += 1;
      neededMs -= potentialMs;
      if (i == _tsHead) break;
      i += _dirInc;
    }
    if (neededMs > 0) totalPoints += neededMs / _average[_curChargingStatus];
    if (totalPoints <= 0) return _average[_curChargingStatus];
    return durationMs / totalPoints;
  }

  double _recentAverageByPoints(int durationInPoints) {
    var totalMs = 0.0;
    var neededPoints = durationInPoints.toDouble();
    final cur = _cur!;
    var start = cur.percent;
    if (_usePartial) start -= _dirInc;

    if (start == _tsHead || neededPoints < 1) return _average[_curChargingStatus];

    var i = start;
    var guard = 0;
    while (i != _tsHead && neededPoints > 0 && guard < 300) {
      guard++;
      double newMs;
      if ((i == start && _usePartial) || (i + _dirInc > 100) || (i + _dirInc < 0)) {
        newMs = (_now - _timestamps[cur.percent]).toDouble();
      } else {
        newMs = (_timestamps[i] - _timestamps[i + _dirInc]).toDouble();
      }
      totalMs += newMs;
      neededPoints -= 1;
      i += _dirInc;
    }
    if (neededPoints > 0) totalMs += neededPoints * _average[_curChargingStatus];
    return totalMs / durationInPoints;
  }

  double _recentAverageBySession() {
    final cur = _cur!;
    var totalMs = 0.0;
    var totalPoints = 0.0;
    if (_usePartial) {
      totalMs += (_now - _timestamps[cur.percent]).toDouble();
      totalPoints += 1;
    }
    totalMs += (_timestamps[cur.percent] - _timestamps[_tsHead]).toDouble();
    totalPoints += (_tsHead - cur.percent).abs();
    if (totalPoints < 1) return _average[_curChargingStatus];
    return totalMs / totalPoints;
  }

  int _chargingStatusFor(PredictorReading info) {
    if (info.kind != PowerKind.charging) return discharge;
    if (info.plugged == BbPlugged.usb) return rechargeUsb;
    if (info.plugged == BbPlugged.wireless) return rechargeWl;
    return rechargeAc;
  }
}

class Prediction {
  const Prediction({
    required this.predictedAtMs,
    required this.remainingMs,
    required this.charged,
    required this.nowMs,
  });

  final int predictedAtMs;
  final int remainingMs;
  final bool charged;
  final int nowMs;
}

int predictorCodeFor(String mode) {
  switch (mode) {
    case 'sensitive':
      return 300000; // last five minutes
    case 'session':
      return PredictorCore.sinceStatusChange;
    case 'longTerm':
      return PredictorCore.longTerm;
    default:
      return PredictorCore.automagic;
  }
}

/// Replays recent history through the estimator and returns the current forecast.
Prediction? computePrediction({
  required List<LogEntry> logsAscending,
  required BatterySnapshot current,
  required String mode,
  int? nowMs,
}) {
  if (current.status == BbStatus.unknown || current.status == BbStatus.full) return null;
  if (!current.charging &&
      powerKindFor(current.status, current.plugged) != PowerKind.unplugged) {
    return null;
  }
  final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
  final core = PredictorCore(predictionType: predictorCodeFor(mode));
  final cutoff = now - 24 * 3600 * 1000;
  for (final e in logsAscending) {
    if (e.tsMs < cutoff) continue;
    if (e.tsMs > now) continue;
    core.update(PredictorReading.fromLog(e));
  }
  core.update(PredictorReading.fromSnapshot(current, tsMs: now));
  final at = core.predictedAtMs;
  if (at == null) return null;
  return Prediction(
    predictedAtMs: at,
    remainingMs: math.max(0, at - now),
    charged: current.charging,
    nowMs: now,
  );
}
