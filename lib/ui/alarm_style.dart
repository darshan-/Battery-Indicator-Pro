import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import 'theme.dart';

IconData alarmIconFor(String type) {
  switch (type) {
    case AlarmType.fullyCharged:
      return Icons.battery_charging_full_rounded;
    case AlarmType.chargeDrops:
      return Icons.battery_alert_rounded;
    case AlarmType.chargeRises:
      return Icons.battery_std_rounded;
    case AlarmType.tempDrops:
      return Icons.ac_unit_rounded;
    case AlarmType.tempRises:
      return Icons.local_fire_department_rounded;
    case AlarmType.healthFailure:
      return Icons.monitor_heart_rounded;
    default:
      return Icons.notifications_active_rounded;
  }
}

Color alarmTone(BbPalette p, String type) {
  switch (type) {
    case AlarmType.fullyCharged:
      return p.mint;
    case AlarmType.chargeDrops:
      return p.coral;
    case AlarmType.chargeRises:
      return p.accentInk;
    case AlarmType.tempDrops:
      return p.sky;
    case AlarmType.tempRises:
      return p.coral;
    case AlarmType.healthFailure:
      return p.coral;
    default:
      return p.muted;
  }
}

String predictionModeLabel(String mode) {
  switch (mode) {
    case 'sensitive':
      return 'Last 5 min';
    case 'session':
      return 'This session';
    case 'longTerm':
      return 'Long-term';
    default:
      return 'Auto';
  }
}
