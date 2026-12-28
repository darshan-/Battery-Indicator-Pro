/// Plain data models shared by the controller, UI and tests.
library;

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.round();
  if (v is String) return int.tryParse(v) ?? fallback;
  return fallback;
}

double _asDouble(dynamic v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? fallback;
  return fallback;
}

bool _asBool(dynamic v, [bool fallback = false]) {
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) return v == 'true' || v == '1';
  return fallback;
}

/// Android BatteryManager status constants used by the native layer.
class BbStatus {
  static const int unknown = 1;
  static const int charging = 2;
  static const int discharging = 3;
  static const int notCharging = 4;
  static const int full = 5;
}

class BbPlugged {
  static const int unplugged = 0;
  static const int ac = 1;
  static const int usb = 2;
  static const int wireless = 4;
  static const int dock = 8;
}

class BbHealth {
  static const int unknown = 1;
  static const int good = 2;
  static const int overheat = 3;
  static const int dead = 4;
  static const int overVoltage = 5;
  static const int failure = 6;
  static const int cold = 7;
}

class BatterySnapshot {
  const BatterySnapshot({
    required this.percent,
    required this.level,
    required this.scale,
    required this.status,
    required this.plugged,
    required this.tempC,
    required this.voltageMv,
    required this.health,
    required this.technology,
    required this.currentMa,
    required this.chargeMah,
    required this.present,
    required this.timestampMs,
  });

  const BatterySnapshot.empty()
      : percent = 0,
        level = 0,
        scale = 100,
        status = BbStatus.unknown,
        plugged = BbPlugged.unplugged,
        tempC = 0,
        voltageMv = 0,
        health = BbHealth.unknown,
        technology = '',
        currentMa = null,
        chargeMah = null,
        present = false,
        timestampMs = 0;

  final int percent;
  final int level;
  final int scale;
  final int status;
  final int plugged;
  final double tempC;
  final int voltageMv;
  final int health;
  final String technology;
  final int? currentMa;
  final int? chargeMah;
  final bool present;
  final int timestampMs;

  bool get charging => status == BbStatus.charging;
  bool get full => status == BbStatus.full;
  bool get discharging => status == BbStatus.discharging;
  bool get notCharging => status == BbStatus.notCharging;
  bool get pluggedIn => plugged != BbPlugged.unplugged;

  String get statusLabel {
    switch (status) {
      case BbStatus.charging:
        return 'Charging';
      case BbStatus.discharging:
        return 'Discharging';
      case BbStatus.notCharging:
        return 'Not charging';
      case BbStatus.full:
        return 'Fully charged';
      default:
        return 'Unknown';
    }
  }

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
        return 'Unplugged';
    }
  }

  String get healthLabel {
    switch (health) {
      case BbHealth.good:
        return 'Good';
      case BbHealth.overheat:
        return 'Overheat';
      case BbHealth.dead:
        return 'Dead';
      case BbHealth.overVoltage:
        return 'Over voltage';
      case BbHealth.failure:
        return 'Failure';
      case BbHealth.cold:
        return 'Cold';
      default:
        return 'Unknown';
    }
  }

  /// 'charging' | 'full' | 'plugged' | 'unplugged' | 'other'
  String get statusCategory {
    if (charging) return 'charging';
    if (full) return 'full';
    if (pluggedIn) return 'plugged';
    if (status == BbStatus.discharging) return 'unplugged';
    return 'other';
  }

  double get tempF => tempC * 9 / 5 + 32;

  /// Instantaneous power in watts (absolute), if a current reading exists.
  double? get powerW {
    final ma = currentMa;
    if (ma == null || voltageMv <= 0) return null;
    return (voltageMv / 1000.0) * (ma.abs() / 1000.0);
  }

  BatterySnapshot copyWith({
    int? percent,
    int? level,
    int? scale,
    int? status,
    int? plugged,
    double? tempC,
    int? voltageMv,
    int? health,
    String? technology,
    int? currentMa,
    int? chargeMah,
    bool? present,
    int? timestampMs,
  }) {
    return BatterySnapshot(
      percent: percent ?? this.percent,
      level: level ?? this.level,
      scale: scale ?? this.scale,
      status: status ?? this.status,
      plugged: plugged ?? this.plugged,
      tempC: tempC ?? this.tempC,
      voltageMv: voltageMv ?? this.voltageMv,
      health: health ?? this.health,
      technology: technology ?? this.technology,
      currentMa: currentMa ?? this.currentMa,
      chargeMah: chargeMah ?? this.chargeMah,
      present: present ?? this.present,
      timestampMs: timestampMs ?? this.timestampMs,
    );
  }

  factory BatterySnapshot.fromJson(Map<String, dynamic> json) {
    return BatterySnapshot(
      percent: _asInt(json['percent']),
      level: _asInt(json['level']),
      scale: _asInt(json['scale'], 100),
      status: _asInt(json['status'], BbStatus.unknown),
      plugged: _asInt(json['plugged']),
      tempC: _asDouble(json['tempC']),
      voltageMv: _asInt(json['voltageMv']),
      health: _asInt(json['health'], BbHealth.unknown),
      technology: (json['technology'] ?? '').toString(),
      currentMa: json['currentMa'] == null ? null : _asInt(json['currentMa']),
      chargeMah: json['chargeMah'] == null ? null : _asInt(json['chargeMah']),
      present: _asBool(json['present'], true),
      timestampMs: _asInt(json['timestamp']),
    );
  }

  Map<String, dynamic> toJson() => {
        'percent': percent,
        'level': level,
        'scale': scale,
        'status': status,
        'plugged': plugged,
        'tempC': tempC,
        'voltageMv': voltageMv,
        'health': health,
        'technology': technology,
        'currentMa': currentMa,
        'chargeMah': chargeMah,
        'present': present,
        'timestamp': timestampMs,
      };
}

class LogEntry {
  const LogEntry({
    required this.id,
    required this.tsMs,
    required this.level,
    required this.status,
    required this.plugged,
    required this.tempC,
    required this.voltageMv,
    required this.currentMa,
    required this.health,
  });

  final int id;
  final int tsMs;
  final int level;
  final int status;
  final int plugged;
  final double tempC;
  final int voltageMv;
  final int? currentMa;
  final int health;

  bool get charging => status == BbStatus.charging;
  bool get full => status == BbStatus.full;
  bool get pluggedIn => plugged != BbPlugged.unplugged;

  String get statusLabel {
    switch (status) {
      case BbStatus.charging:
        return 'Charging';
      case BbStatus.discharging:
        return 'Discharging';
      case BbStatus.notCharging:
        return 'Not charging';
      case BbStatus.full:
        return 'Fully charged';
      default:
        return 'Unknown';
    }
  }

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
        return 'Unplugged';
    }
  }

  /// 'charging' | 'full' | 'plugged' | 'unplugged' | 'other'
  String get statusCategory {
    if (charging) return 'charging';
    if (full) return 'full';
    if (pluggedIn) return 'plugged';
    if (status == BbStatus.discharging) return 'unplugged';
    return 'other';
  }

  double get tempF => tempC * 9 / 5 + 32;

  factory LogEntry.fromJson(Map<String, dynamic> json) {
    return LogEntry(
      id: _asInt(json['id']),
      tsMs: _asInt(json['ts']),
      level: _asInt(json['level']),
      status: _asInt(json['status'], BbStatus.unknown),
      plugged: _asInt(json['plugged']),
      tempC: _asDouble(json['tempC']),
      voltageMv: _asInt(json['voltageMv']),
      currentMa: json['currentMa'] == null ? null : _asInt(json['currentMa']),
      health: _asInt(json['health'], BbHealth.unknown),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'ts': tsMs,
        'level': level,
        'status': status,
        'plugged': plugged,
        'tempC': tempC,
        'voltageMv': voltageMv,
        'currentMa': currentMa,
        'health': health,
      };
}

/// Wire type names for alarms, matching the native evaluator.
class AlarmType {
  static const String fullyCharged = 'fully_charged';
  static const String chargeDrops = 'charge_drops';
  static const String chargeRises = 'charge_rises';
  static const String tempDrops = 'temp_drops';
  static const String tempRises = 'temp_rises';
  static const String healthFailure = 'health_failure';

  static const List<String> all = [
    fullyCharged,
    chargeDrops,
    chargeRises,
    tempDrops,
    tempRises,
    healthFailure,
  ];
}

class BatteryAlarm {
  const BatteryAlarm({
    this.id = 0,
    this.enabled = true,
    required this.type,
    required this.threshold,
    this.sound = 'alarm',
    this.vibrate = true,
    this.style = 'notify',
    this.createdAtMs = 0,
    this.lastTriggeredMs = 0,
  });

  final int id;
  final bool enabled;
  final String type;
  final double threshold;
  final String sound;
  final bool vibrate;
  final String style;
  final int createdAtMs;
  final int lastTriggeredMs;

  bool get needsThreshold => type != AlarmType.fullyCharged && type != AlarmType.healthFailure;
  bool get isTemperature => type == AlarmType.tempDrops || type == AlarmType.tempRises;
  bool get isCharge => type == AlarmType.chargeDrops || type == AlarmType.chargeRises;
  bool get loops => style == 'alarm';

  BatteryAlarm copyWith({
    int? id,
    bool? enabled,
    String? type,
    double? threshold,
    String? sound,
    bool? vibrate,
    String? style,
    int? createdAtMs,
    int? lastTriggeredMs,
  }) {
    return BatteryAlarm(
      id: id ?? this.id,
      enabled: enabled ?? this.enabled,
      type: type ?? this.type,
      threshold: threshold ?? this.threshold,
      sound: sound ?? this.sound,
      vibrate: vibrate ?? this.vibrate,
      style: style ?? this.style,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      lastTriggeredMs: lastTriggeredMs ?? this.lastTriggeredMs,
    );
  }

  factory BatteryAlarm.fromJson(Map<String, dynamic> json) {
    return BatteryAlarm(
      id: _asInt(json['id']),
      enabled: _asBool(json['enabled'], true),
      type: (json['type'] ?? AlarmType.fullyCharged).toString(),
      threshold: _asDouble(json['threshold']),
      sound: (json['sound'] ?? 'alarm').toString(),
      vibrate: _asBool(json['vibrate'], true),
      style: (json['style'] ?? 'notify').toString(),
      createdAtMs: _asInt(json['createdAt']),
      lastTriggeredMs: _asInt(json['lastTriggered']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'enabled': enabled,
        'type': type,
        'threshold': threshold,
        'sound': sound,
        'vibrate': vibrate,
        'style': style,
        'createdAt': createdAtMs,
        'lastTriggered': lastTriggeredMs,
      };
}

class AlarmEvent {
  const AlarmEvent({
    required this.alarmId,
    required this.title,
    required this.text,
    required this.style,
    required this.tsMs,
    this.isTest = false,
  });

  final int alarmId;
  final String title;
  final String text;
  final String style;
  final int tsMs;
  final bool isTest;

  factory AlarmEvent.fromJson(Map<String, dynamic> json) {
    return AlarmEvent(
      alarmId: _asInt(json['alarmId']),
      title: (json['title'] ?? '').toString(),
      text: (json['text'] ?? '').toString(),
      style: (json['style'] ?? 'notify').toString(),
      tsMs: _asInt(json['ts']),
      isTest: _asBool(json['test']),
    );
  }
}

class ActiveAlarm {
  const ActiveAlarm({
    required this.alarmId,
    required this.title,
    required this.text,
    required this.startedAtMs,
  });

  final int alarmId;
  final String title;
  final String text;
  final int startedAtMs;

  /// Ringing alarms use real IDs; the test tone uses -1 / 900 in native.
  bool get isTest => alarmId <= 0;

  factory ActiveAlarm.fromJson(Map<String, dynamic> json) {
    return ActiveAlarm(
      alarmId: _asInt(json['alarmId']),
      title: (json['title'] ?? '').toString(),
      text: (json['text'] ?? '').toString(),
      startedAtMs: _asInt(json['startedAt']),
    );
  }
}

class AppSettings {
  const AppSettings({
    this.themeMode = 'system',
    this.tempUnit = 'c',
    this.monitorEnabled = true,
    this.topLine = 'remaining',
    this.bottomLine = 'vitals',
    this.verbosity = 'normal',
    this.iconStyle = 'plain',
    this.indicateCharging = true,
    this.loggingEnabled = true,
    this.maxLogAgeDays = 28,
    this.predictionType = 'auto',
    this.startAtBoot = 'always',
    this.defaultAlarmStyle = 'notify',
    this.defaultAlarmSound = 'alarm',
    this.defaultAlarmVibrate = true,
    this.notificationAsked = false,
  });

  final String themeMode; // system | light | dark
  final String tempUnit; // c | f
  final bool monitorEnabled;
  final String topLine; // remaining | vitals | statusDuration | none
  final String bottomLine;
  final String verbosity; // condensed | normal | verbose
  final String iconStyle; // plain | compact | battery
  final bool indicateCharging;
  final bool loggingEnabled;
  final int maxLogAgeDays;
  final String predictionType; // auto | sensitive | session | longTerm
  final String startAtBoot; // always | auto | never
  final String defaultAlarmStyle; // notify | alarm
  final String defaultAlarmSound; // alarm | notification
  final bool defaultAlarmVibrate;
  final bool notificationAsked;

  bool get useFahrenheit => tempUnit == 'f';

  static const AppSettings defaults = AppSettings();

  AppSettings copyWith({
    String? themeMode,
    String? tempUnit,
    bool? monitorEnabled,
    String? topLine,
    String? bottomLine,
    String? verbosity,
    String? iconStyle,
    bool? indicateCharging,
    bool? loggingEnabled,
    int? maxLogAgeDays,
    String? predictionType,
    String? startAtBoot,
    String? defaultAlarmStyle,
    String? defaultAlarmSound,
    bool? defaultAlarmVibrate,
    bool? notificationAsked,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      tempUnit: tempUnit ?? this.tempUnit,
      monitorEnabled: monitorEnabled ?? this.monitorEnabled,
      topLine: topLine ?? this.topLine,
      bottomLine: bottomLine ?? this.bottomLine,
      verbosity: verbosity ?? this.verbosity,
      iconStyle: iconStyle ?? this.iconStyle,
      indicateCharging: indicateCharging ?? this.indicateCharging,
      loggingEnabled: loggingEnabled ?? this.loggingEnabled,
      maxLogAgeDays: maxLogAgeDays ?? this.maxLogAgeDays,
      predictionType: predictionType ?? this.predictionType,
      startAtBoot: startAtBoot ?? this.startAtBoot,
      defaultAlarmStyle: defaultAlarmStyle ?? this.defaultAlarmStyle,
      defaultAlarmSound: defaultAlarmSound ?? this.defaultAlarmSound,
      defaultAlarmVibrate: defaultAlarmVibrate ?? this.defaultAlarmVibrate,
      notificationAsked: notificationAsked ?? this.notificationAsked,
    );
  }

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    const d = AppSettings.defaults;
    return AppSettings(
      themeMode: (json['theme'] ?? d.themeMode).toString(),
      tempUnit: (json['tempUnit'] ?? d.tempUnit).toString(),
      monitorEnabled: _asBool(json['monitorEnabled'], d.monitorEnabled),
      topLine: (json['topLine'] ?? d.topLine).toString(),
      bottomLine: (json['bottomLine'] ?? d.bottomLine).toString(),
      verbosity: (json['verbosity'] ?? d.verbosity).toString(),
      iconStyle: (json['iconStyle'] ?? d.iconStyle).toString(),
      indicateCharging: _asBool(json['indicateCharging'], d.indicateCharging),
      loggingEnabled: _asBool(json['loggingEnabled'], d.loggingEnabled),
      maxLogAgeDays: _asInt(json['maxLogAgeDays'], d.maxLogAgeDays),
      predictionType: (json['predictionType'] ?? d.predictionType).toString(),
      startAtBoot: (json['startAtBoot'] ?? d.startAtBoot).toString(),
      defaultAlarmStyle: (json['defaultAlarmStyle'] ?? d.defaultAlarmStyle).toString(),
      defaultAlarmSound: (json['defaultAlarmSound'] ?? d.defaultAlarmSound).toString(),
      defaultAlarmVibrate: _asBool(json['defaultAlarmVibrate'], d.defaultAlarmVibrate),
      notificationAsked: _asBool(json['notificationAsked'], d.notificationAsked),
    );
  }

  Map<String, dynamic> toJson() => {
        'theme': themeMode,
        'tempUnit': tempUnit,
        'monitorEnabled': monitorEnabled,
        'topLine': topLine,
        'bottomLine': bottomLine,
        'verbosity': verbosity,
        'iconStyle': iconStyle,
        'indicateCharging': indicateCharging,
        'loggingEnabled': loggingEnabled,
        'maxLogAgeDays': maxLogAgeDays,
        'predictionType': predictionType,
        'startAtBoot': startAtBoot,
        'defaultAlarmStyle': defaultAlarmStyle,
        'defaultAlarmSound': defaultAlarmSound,
        'defaultAlarmVibrate': defaultAlarmVibrate,
        'notificationAsked': notificationAsked,
      };
}

class AppInfo {
  const AppInfo({
    this.versionName = '',
    this.versionCode = 0,
    this.packageName = '',
    this.sdkInt = 0,
    this.device = '',
  });

  final String versionName;
  final int versionCode;
  final String packageName;
  final int sdkInt;
  final String device;

  factory AppInfo.fromJson(Map<String, dynamic> json) {
    return AppInfo(
      versionName: (json['versionName'] ?? '').toString(),
      versionCode: _asInt(json['versionCode']),
      packageName: (json['packageName'] ?? '').toString(),
      sdkInt: _asInt(json['sdkInt']),
      device: (json['device'] ?? '').toString(),
    );
  }
}

/// Creates an alarm from a quick preset using the user's default alert settings.
BatteryAlarm makePresetAlarm({
  required String type,
  required double threshold,
  required AppSettings settings,
}) {
  return BatteryAlarm(
    enabled: true,
    type: type,
    threshold: threshold,
    sound: settings.defaultAlarmSound,
    vibrate: settings.defaultAlarmVibrate,
    style: settings.defaultAlarmStyle,
    createdAtMs: DateTime.now().millisecondsSinceEpoch,
  );
}
