import 'package:batterybot_pro/core/app_controller.dart';
import 'package:batterybot_pro/core/fake_bridge.dart';
import 'package:batterybot_pro/core/models.dart';
import 'package:batterybot_pro/main.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _loadFonts() async {
  final sora = FontLoader('Sora');
  for (final f in ['Sora-400', 'Sora-500', 'Sora-600', 'Sora-700', 'Sora-800']) {
    sora.addFont(rootBundle.load('assets/fonts/$f.ttf'));
  }
  await sora.load();
  final manrope = FontLoader('Manrope');
  for (final f in ['Manrope-400', 'Manrope-500', 'Manrope-600', 'Manrope-700', 'Manrope-800']) {
    manrope.addFont(rootBundle.load('assets/fonts/$f.ttf'));
  }
  await manrope.load();
}

Future<void> usePhoneView(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> settle(WidgetTester tester, {int ms = 450}) async {
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
  await tester.pump(const Duration(milliseconds: 180));
}

Future<AppController> pumpApp(WidgetTester tester, FakeBatteryBridge bridge) async {
  final controller = AppController(bridge: bridge);
  await tester.pumpWidget(BatteryBotApp(controller: controller));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 900));
  await tester.pump(const Duration(milliseconds: 300));
  return controller;
}

Future<void> scrollTo(WidgetTester tester, Finder finder, {double delta = 260}) async {
  await tester.scrollUntilVisible(finder, delta, scrollable: find.byType(Scrollable).first);
  await tester.pump(const Duration(milliseconds: 200));
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump(const Duration(milliseconds: 180));
  await tester.tap(finder);
  await settle(tester);
}

List<LogEntry> recentLogs(int now) {
  return [
    FakeBatteryBridge.logEntry(id: 1, tsMs: now - 30 * 60000, level: 40, status: BbStatus.charging, plugged: BbPlugged.ac),
    FakeBatteryBridge.logEntry(id: 2, tsMs: now - 20 * 60000, level: 45, status: BbStatus.charging, plugged: BbPlugged.ac),
    FakeBatteryBridge.logEntry(id: 3, tsMs: now - 10 * 60000, level: 50, status: BbStatus.charging, plugged: BbPlugged.ac),
    FakeBatteryBridge.logEntry(id: 4, tsMs: now - 5 * 60000, level: 50, status: BbStatus.discharging, plugged: 0),
  ];
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFonts();
  });

  testWidgets('dashboard shows live battery data, forecast and vitals', (tester) async {
    await usePhoneView(tester);
    final now = DateTime.now().millisecondsSinceEpoch;
    final bridge = FakeBatteryBridge(
      snapshot: FakeBatteryBridge.sampleSnapshot(timestampMs: now),
    );
    final controller = await pumpApp(tester, bridge);

    expect(controller.ready, isTrue);
    expect(find.text('BatteryBot'), findsOneWidget);
    expect(find.text('PRO'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('hero_percent'))).data, '76');
    expect(find.byKey(const Key('hero_eta')), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('hero_eta'))).data, contains('Full in'));
    expect(tester.widget<Text>(find.byKey(const Key('hero_eta_sub'))).data, contains('Ready around'));
    expect(find.text('SMART FORECAST'), findsOneWidget);
    expect(find.byKey(const Key('forecast_card')), findsOneWidget);
    expect(find.byKey(const Key('active_alarm_banner')), findsNothing);
    expect(tester.widget<Text>(find.byKey(const Key('hero_temp'))).data, '32.5°C');
    expect(tester.widget<Text>(find.byKey(const Key('hero_voltage'))).data, '4.18 V');
    expect(tester.widget<Text>(find.byKey(const Key('hero_power'))).data, '5.2 W');

    // Scroll down to the vitals grid and armed alarm hint.
    await scrollTo(tester, find.byKey(const Key('tile_charge')));
    expect(find.text('Li-ion'), findsOneWidget);
    expect(find.text('+1,240 mA'), findsOneWidget);
    expect(find.text('3,420 mAh'), findsOneWidget);
    expect(find.text('AC'), findsWidgets);

    // Live update: unplug and drop to 18%.
    bridge.emitSnapshot(FakeBatteryBridge.sampleSnapshot(
      percent: 18,
      status: BbStatus.discharging,
      plugged: 0,
      tempC: 24.2,
      voltageMv: 3650,
      currentMa: -820,
      timestampMs: now + 30000,
    ));
    await settle(tester);
    expect(controller.snapshot.percent, 18);
    await scrollTo(tester, find.byKey(const Key('hero_percent')), delta: -300);
    expect(tester.widget<Text>(find.byKey(const Key('hero_percent'))).data, '18');
    expect(tester.widget<Text>(find.byKey(const Key('hero_temp'))).data, '24.2°C');
    expect(find.text('Discharging'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bottom navigation reaches every tab', (tester) async {
    await usePhoneView(tester);
    final bridge = FakeBatteryBridge();
    await pumpApp(tester, bridge);

    await tester.tap(find.byKey(const Key('nav_history')));
    await settle(tester);
    expect(find.text('History'), findsWidgets);
    expect(find.text('No history yet'), findsOneWidget);

    await tester.tap(find.byKey(const Key('nav_alarms')));
    await settle(tester);
    expect(find.text('QUICK ADD'), findsOneWidget);
    expect(find.text('No alarms yet'), findsOneWidget);

    await tester.tap(find.byKey(const Key('nav_settings')));
    await settle(tester);
    expect(find.text('APPEARANCE'), findsOneWidget);
    expect(find.text('ONGOING NOTIFICATION'), findsOneWidget);
    expect(find.byKey(const Key('notification_preview')), findsOneWidget);

    await tester.tap(find.byKey(const Key('nav_now')));
    await settle(tester);
    expect(find.byKey(const Key('hero_percent')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('history renders chart, charging sessions, filters and CSV export', (tester) async {
    await usePhoneView(tester);
    final now = DateTime.now().millisecondsSinceEpoch;
    final bridge = FakeBatteryBridge(
      snapshot: FakeBatteryBridge.sampleSnapshot(
        percent: 48,
        status: BbStatus.discharging,
        plugged: 0,
        currentMa: -600,
        timestampMs: now,
      ),
      logs: recentLogs(now),
    );
    final controller = await pumpApp(tester, bridge);
    await tester.tap(find.byKey(const Key('nav_history')));
    await settle(tester);

    expect(find.byKey(const Key('history_chart_card')), findsOneWidget);
    expect(find.text('Battery level'), findsOneWidget);
    expect(find.text('CHARGING SESSIONS'), findsOneWidget);
    expect(find.text('40% → 50%'), findsOneWidget);
    // 10% gained in 20 minutes = 30%/h.
    expect(find.textContaining('30%/h'), findsWidgets);

    await scrollTo(tester, find.byKey(const Key('filter_charging')));
    await tester.tap(find.byKey(const Key('filter_charging')));
    await settle(tester);
    await scrollTo(tester, find.text('50% · Charging'));
    expect(find.text('50% · Charging'), findsOneWidget);
    expect(find.text('50% · Discharging'), findsNothing);

    // Export CSV via header button.
    await scrollTo(tester, find.byKey(const Key('history_export')), delta: -320);
    await tester.tap(find.byKey(const Key('history_export')));
    await settle(tester);
    final csvName = bridge.sharedFiles.keys.firstWhere((k) => k.endsWith('.csv'));
    expect(bridge.sharedFiles[csvName], contains('level_percent'));
    expect(bridge.sharedFiles[csvName], contains('Charging'));

    // Menu -> clear history -> confirm.
    await tester.tap(find.byKey(const Key('history_menu')));
    await settle(tester);
    await tester.tap(find.text('Clear history').last);
    await settle(tester);
    await tester.tap(find.byKey(const Key('confirm_clear_history')));
    await settle(tester, ms: 600);
    expect(controller.logs, isEmpty);
    expect(find.text('No history yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('alarms: presets, undo, editor, test tone, ringing banner and delete', (tester) async {
    await usePhoneView(tester);
    final now = DateTime.now().millisecondsSinceEpoch;
    final bridge = FakeBatteryBridge(snapshot: FakeBatteryBridge.sampleSnapshot(timestampMs: now));
    final controller = await pumpApp(tester, bridge);
    await tester.tap(find.byKey(const Key('nav_alarms')));
    await settle(tester);

    // Quick add preset, then undo it.
    await tester.tap(find.byKey(const Key('preset_low')));
    await settle(tester);
    expect(controller.alarms, hasLength(1));
    expect(controller.alarms.single.type, AlarmType.chargeDrops);
    expect(find.text('Charge drops below 20%'), findsOneWidget);
    expect(find.textContaining('Alarm added'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(controller.alarms, isEmpty);
    expect(find.text('No alarms yet'), findsOneWidget);

    // Add a charge limit and edit it thoroughly.
    await tester.tap(find.byKey(const Key('preset_limit')));
    await settle(tester);
    final id = controller.alarms.single.id;
    expect(find.text('Charge rises above 80%'), findsOneWidget);

    await tester.tap(find.byKey(Key('alarm_card_$id')));
    await settle(tester, ms: 600);
    expect(find.text('Edit alarm'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('alarm_preview_title'))).data, 'Charge rises above 80%');

    await tapVisible(tester, find.byKey(const Key('alarm_type_charge_drops')));
    expect(tester.widget<Text>(find.byKey(const Key('alarm_preview_title'))).data, 'Charge drops below 20%');

    await tester.ensureVisible(find.byKey(const Key('threshold_plus')));
    await tester.pump(const Duration(milliseconds: 180));
    await tester.tap(find.byKey(const Key('threshold_plus')));
    await settle(tester);
    expect(tester.widget<Text>(find.byKey(const Key('threshold_value'))).data, '25%');
    expect(tester.widget<Text>(find.byKey(const Key('alarm_preview_title'))).data, 'Charge drops below 25%');

    await tapVisible(tester, find.byKey(const Key('style_alarm')));
    await tapVisible(tester, find.byKey(const Key('sound_notification')));
    await tapVisible(tester, find.byKey(const Key('alarm_vibrate')));

    await tapVisible(tester, find.byKey(const Key('test_alarm_button')));
    expect(bridge.calls, contains('testAlarm:alarm:notification:quiet'));

    await tapVisible(tester, find.byKey(const Key('save_alarm_button')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Alarm updated.'), findsOneWidget);
    final saved = controller.alarms.single;
    expect(saved.type, AlarmType.chargeDrops);
    expect(saved.threshold, 25);
    expect(saved.style, 'alarm');
    expect(saved.sound, 'notification');
    expect(saved.vibrate, isFalse);
    expect(find.text('Charge drops below 25%'), findsOneWidget);

    // A ringing alarm shows the banner and can be stopped from the app.
    bridge.triggerAlarmEvent(
      AlarmEvent(alarmId: id, title: 'Battery charge is below 25%', text: '18% · Discharging', style: 'alarm', tsMs: now + 1),
      active: [ActiveAlarm(alarmId: id, title: 'Battery charge is below 25%', text: '18% · Discharging', startedAtMs: now + 1)],
    );
    await controller.refreshAll();
    await settle(tester);
    expect(find.byKey(const Key('active_alarm_banner')), findsOneWidget);
    expect(find.text('Alarm ringing'), findsOneWidget);
    await tester.tap(find.byKey(const Key('stop_alarm_button')));
    await settle(tester);
    expect(bridge.calls, contains('stopAllAlarms'));
    expect(controller.activeAlarms, isEmpty);
    // The just-fired event remains as a dismissible notice.
    expect(find.text('Battery alert'), findsOneWidget);
    await tester.tap(find.byKey(const Key('dismiss_alarm_button')));
    await settle(tester);
    expect(find.byKey(const Key('active_alarm_banner')), findsNothing);

    // Delete through the editor.
    await tester.tap(find.byKey(Key('alarm_card_$id')));
    await settle(tester, ms: 600);
    await scrollTo(tester, find.byKey(const Key('delete_alarm_button')));
    await tester.tap(find.byKey(const Key('delete_alarm_button')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('confirm_delete_alarm')));
    await settle(tester, ms: 700);
    expect(controller.alarms, isEmpty);
    expect(find.text('No alarms yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings update preview, persist choices, export, backup and restore', (tester) async {
    await usePhoneView(tester);
    final now = DateTime.now().millisecondsSinceEpoch;
    final bridge = FakeBatteryBridge(
      snapshot: FakeBatteryBridge.sampleSnapshot(timestampMs: now),
      logs: recentLogs(now),
    );
    final controller = await pumpApp(tester, bridge);
    await tester.tap(find.byKey(const Key('nav_settings')));
    await settle(tester);

    expect(tester.widget<Text>(find.byKey(const Key('preview_title'))).data, '76% · Charging');
    expect(tester.widget<Text>(find.byKey(const Key('preview_bottom_line'))).data, 'Good · 32.5°C · 4.18 V');

    // Fahrenheit changes the preview immediately.
    await tester.tap(find.byKey(const Key('unit_f')));
    await settle(tester);
    expect(controller.settings.tempUnit, 'f');
    expect(tester.widget<Text>(find.byKey(const Key('preview_bottom_line'))).data, 'Good · 90.5°F · 4.18 V');

    // Dark theme.
    await tester.tap(find.byKey(const Key('theme_dark')));
    await settle(tester);
    expect(controller.settings.themeMode, 'dark');
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);

    // Top line -> time in status.
    await scrollTo(tester, find.byKey(const Key('row_top_line')));
    await tester.tap(find.byKey(const Key('row_top_line')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('top_statusDuration')));
    await settle(tester, ms: 500);
    expect(controller.settings.topLine, 'statusDuration');
    expect(tester.widget<Text>(find.byKey(const Key('preview_top_line'))).data, startsWith('Charging'));

    // Verbosity and icon style.
    await scrollTo(tester, find.byKey(const Key('verbosity_verbose')));
    await tester.tap(find.byKey(const Key('verbosity_verbose')));
    await settle(tester);
    await scrollTo(tester, find.byKey(const Key('icon_battery')));
    await tester.tap(find.byKey(const Key('icon_battery')));
    await settle(tester);
    expect(controller.settings.iconStyle, 'battery');

    // Turning the monitor off dims the preview and pauses the monitor.
    await scrollTo(tester, find.byKey(const Key('setting_monitor')), delta: -260);
    await tester.tap(find.byKey(const Key('setting_monitor')));
    await settle(tester);
    expect(controller.settings.monitorEnabled, isFalse);
    expect(find.textContaining('Preview only'), findsOneWidget);
    await tester.tap(find.byKey(const Key('setting_monitor')));
    await settle(tester);
    expect(controller.settings.monitorEnabled, isTrue);

    // Defaults for new alarms.
    await scrollTo(tester, find.byKey(const Key('default_style_alarm')));
    await tester.tap(find.byKey(const Key('default_style_alarm')));
    await settle(tester);
    await scrollTo(tester, find.byKey(const Key('default_sound_notification')));
    await tester.tap(find.byKey(const Key('default_sound_notification')));
    await settle(tester);
    expect(controller.settings.defaultAlarmStyle, 'alarm');
    expect(controller.settings.defaultAlarmSound, 'notification');

    // Estimate type sheet.
    await scrollTo(tester, find.byKey(const Key('row_estimate_type')));
    await tester.tap(find.byKey(const Key('row_estimate_type')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('pred_longTerm')));
    await settle(tester, ms: 500);
    expect(controller.settings.predictionType, 'longTerm');

    // Export CSV.
    await scrollTo(tester, find.byKey(const Key('export_csv')));
    await tester.tap(find.byKey(const Key('export_csv')));
    await settle(tester);
    final csvName = bridge.sharedFiles.keys.firstWhere((k) => k.endsWith('.csv'));
    expect(bridge.sharedFiles[csvName], contains('40'));

    // Backup, then mutate and restore.
    await scrollTo(tester, find.byKey(const Key('backup_settings')));
    await tester.tap(find.byKey(const Key('backup_settings')));
    await settle(tester);
    final backupName = bridge.sharedFiles.keys.firstWhere((k) => k.endsWith('.json'));
    final backupText = bridge.sharedFiles[backupName]!;

    await controller.updateSettings((s) => s.copyWith(tempUnit: 'c', themeMode: 'light'));
    await settle(tester);
    await scrollTo(tester, find.byKey(const Key('restore_settings')));
    await tester.tap(find.byKey(const Key('restore_settings')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('restore_field')), backupText);
    await tester.tap(find.byKey(const Key('restore_confirm')));
    await settle(tester, ms: 700);
    expect(controller.settings.tempUnit, 'f');
    expect(controller.settings.themeMode, 'dark');
    expect(controller.settings.iconStyle, 'battery');
    expect(find.textContaining('Backup restored'), findsOneWidget);

    // Widgets & device rows.
    await scrollTo(tester, find.byKey(const Key('pin_widget_full')));
    await tester.tap(find.byKey(const Key('pin_widget_full')));
    await settle(tester);
    expect(bridge.calls, contains('requestPinWidget:full'));
    await scrollTo(tester, find.byKey(const Key('pin_widget_circle')));
    await tester.tap(find.byKey(const Key('pin_widget_circle')));
    await settle(tester);
    expect(bridge.calls, contains('requestPinWidget:circle'));

    // Help opens and closes.
    await scrollTo(tester, find.byKey(const Key('open_help')));
    await tester.tap(find.byKey(const Key('open_help')));
    await settle(tester, ms: 600);
    expect(find.byKey(const Key('help_page')), findsOneWidget);
    expect(find.text('How BatteryBot works'), findsOneWidget);
    await tester.tap(find.byKey(const Key('help_back')));
    await settle(tester, ms: 600);
    expect(find.byKey(const Key('help_page')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('logs block and battery optimization state surface on dashboard and settings', (tester) async {
    await usePhoneView(tester);
    final bridge = FakeBatteryBridge(
      settings: const {'notificationAsked': true},
    )..notificationsGranted = false;
    bridge.ignoringOptimizations = false;
    final controller = await pumpApp(tester, bridge);
    expect(controller.notificationsEnabled, isFalse);
    expect(controller.ignoringOptimizations, isFalse);
    expect(find.byKey(const Key('notifications_blocked_card')), findsOneWidget);
    await tester.tap(find.byKey(const Key('open_notification_settings_button')));
    await settle(tester);
    expect(bridge.calls, contains('openNotificationSettings'));

    // Monitoring off banner and restart.
    await controller.stopMonitoring();
    await settle(tester);
    expect(find.byKey(const Key('monitor_off_card')), findsOneWidget);
    await tester.tap(find.byKey(const Key('turn_on_monitor_button')));
    await settle(tester);
    expect(controller.settings.monitorEnabled, isTrue);
    expect(find.byKey(const Key('monitor_off_card')), findsNothing);

    await tester.tap(find.byKey(const Key('nav_settings')));
    await settle(tester);
    await scrollTo(tester, find.byKey(const Key('fix_battery_optimization')));
    expect(find.textContaining('Optimized'), findsOneWidget);
    await tester.tap(find.byKey(const Key('fix_battery_optimization')));
    await settle(tester);
    expect(bridge.calls, contains('requestIgnoreBatteryOptimizations'));
    expect(tester.takeException(), isNull);
  });
}
