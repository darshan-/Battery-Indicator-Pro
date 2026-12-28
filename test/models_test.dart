import 'package:batterybot_pro/core/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
    timestampMs: 123456,
  );

  test('snapshot derives labels and power', () {
    expect(snapshot.charging, isTrue);
    expect(snapshot.pluggedIn, isTrue);
    expect(snapshot.statusLabel, 'Charging');
    expect(snapshot.pluggedLabel, 'AC');
    expect(snapshot.healthLabel, 'Good');
    expect(snapshot.statusCategory, 'charging');
    expect(snapshot.tempF, closeTo(90.5, 0.001));
    expect(snapshot.powerW, closeTo(5.183, 0.001));
    expect(BatterySnapshot.fromJson({...snapshot.toJson(), 'currentMa': null}).powerW, isNull);
  });

  test('snapshot JSON round-trip including nulls', () {
    final restored = BatterySnapshot.fromJson(snapshot.toJson());
    expect(restored.percent, 76);
    expect(restored.status, BbStatus.charging);
    expect(restored.tempC, 32.5);
    expect(restored.currentMa, 1240);
    expect(restored.chargeMah, 3420);
    expect(restored.timestampMs, 123456);

    final minimal = BatterySnapshot.fromJson({'percent': 12, 'status': 3, 'plugged': 0, 'currentMa': null});
    expect(minimal.currentMa, isNull);
    expect(minimal.present, isTrue);
    expect(minimal.statusLabel, 'Discharging');
    expect(minimal.pluggedLabel, 'Unplugged');
    expect(BatterySnapshot.fromJson(const {}).healthLabel, 'Unknown');
  });

  test('status labels cover every platform value', () {
    expect(snapshot.copyWith(status: BbStatus.discharging).statusLabel, 'Discharging');
    expect(snapshot.copyWith(status: BbStatus.notCharging).statusLabel, 'Not charging');
    expect(snapshot.copyWith(status: BbStatus.full).statusLabel, 'Fully charged');
    expect(snapshot.copyWith(status: 99).statusLabel, 'Unknown');
    expect(snapshot.copyWith(plugged: BbPlugged.usb).pluggedLabel, 'USB');
    expect(snapshot.copyWith(plugged: BbPlugged.wireless).pluggedLabel, 'Wireless');
    expect(snapshot.copyWith(plugged: BbPlugged.dock).pluggedLabel, 'Dock');
    expect(snapshot.copyWith(plugged: 0).pluggedLabel, 'Unplugged');
    expect(snapshot.copyWith(health: BbHealth.overheat).healthLabel, 'Overheat');
    expect(snapshot.copyWith(health: BbHealth.dead).healthLabel, 'Dead');
    expect(snapshot.copyWith(health: BbHealth.overVoltage).healthLabel, 'Over voltage');
    expect(snapshot.copyWith(health: BbHealth.failure).healthLabel, 'Failure');
    expect(snapshot.copyWith(health: BbHealth.cold).healthLabel, 'Cold');
    expect(snapshot.copyWith(status: BbStatus.full, plugged: 0).statusCategory, 'full');
    expect(snapshot.copyWith(status: BbStatus.notCharging, plugged: BbPlugged.usb).statusCategory, 'plugged');
    expect(snapshot.copyWith(status: BbStatus.discharging, plugged: 0).statusCategory, 'unplugged');
  });

  test('log entry JSON round-trip', () {
    const entry = LogEntry(
      id: 7,
      tsMs: 1000,
      level: 55,
      status: BbStatus.discharging,
      plugged: 0,
      tempC: 30.1,
      voltageMv: 3900,
      currentMa: null,
      health: BbHealth.good,
    );
    final restored = LogEntry.fromJson(entry.toJson());
    expect(restored.id, 7);
    expect(restored.level, 55);
    expect(restored.currentMa, isNull);
    expect(restored.statusLabel, 'Discharging');
    expect(restored.tempF, closeTo(86.18, 0.01));
  });

  test('alarm JSON round-trip and defaults', () {
    const alarm = BatteryAlarm(
      id: 2,
      enabled: false,
      type: AlarmType.tempDrops,
      threshold: 5,
      sound: 'notification',
      vibrate: false,
      style: 'alarm',
      createdAtMs: 111,
      lastTriggeredMs: 222,
    );
    final restored = BatteryAlarm.fromJson(alarm.toJson());
    expect(restored.id, 2);
    expect(restored.enabled, isFalse);
    expect(restored.type, AlarmType.tempDrops);
    expect(restored.threshold, 5);
    expect(restored.sound, 'notification');
    expect(restored.vibrate, isFalse);
    expect(restored.style, 'alarm');
    expect(restored.lastTriggeredMs, 222);
    expect(BatteryAlarm.fromJson(const {}).type, AlarmType.fullyCharged);
    expect(BatteryAlarm.fromJson(const {'threshold': 20}).needsThreshold, isFalse);
    expect(BatteryAlarm.fromJson(const {'type': 'charge_rises', 'threshold': 20}).needsThreshold, isTrue);
    expect(alarm.needsThreshold, isTrue);
    expect(alarm.isTemperature, isTrue);
    expect(alarm.isCharge, isFalse);
    expect(alarm.loops, isTrue);
    expect(alarm.copyWith(enabled: true).enabled, isTrue);
    expect(alarm.copyWith(enabled: true).id, 2);
  });

  test('app settings JSON round-trip and defaults', () {
    const defaults = AppSettings.defaults;
    final decoded = AppSettings.fromJson(defaults.toJson());
    expect(decoded.toJson(), defaults.toJson());
    const custom = AppSettings(
      themeMode: 'dark',
      tempUnit: 'f',
      monitorEnabled: false,
      topLine: 'vitals',
      bottomLine: 'none',
      verbosity: 'verbose',
      iconStyle: 'battery',
      indicateCharging: false,
      loggingEnabled: false,
      maxLogAgeDays: 7,
      predictionType: 'longTerm',
      startAtBoot: 'never',
      defaultAlarmStyle: 'alarm',
      defaultAlarmSound: 'notification',
      defaultAlarmVibrate: false,
      notificationAsked: true,
    );
    final roundTrip = AppSettings.fromJson(custom.toJson());
    expect(roundTrip.toJson(), custom.toJson());
    expect(roundTrip.useFahrenheit, isTrue);
    expect(defaults.themeMode, 'system');
    expect(defaults.topLine, 'remaining');
    expect(defaults.bottomLine, 'vitals');
    expect(defaults.maxLogAgeDays, 28);
    expect(AppSettings.fromJson(const {'tempUnit': 5}).tempUnit, '5');
    expect(custom.copyWith(tempUnit: 'c').tempUnit, 'c');
  });
}
