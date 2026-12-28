import 'package:material_ui/material_ui.dart';

import '../core/app_controller.dart';
import '../core/format.dart';
import '../core/models.dart';
import 'help_page.dart';
import 'kit.dart';
import 'theme.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.controller});

  final AppController controller;

  AppSettings get s => controller.settings;

  Future<void> _choose<T>({
    required BuildContext context,
    required String title,
    String? message,
    required List<SheetOption<T>> options,
    required T selected,
    required ValueChanged<T> onSelected,
    Key Function(T)? keyFor,
  }) async {
    final result = await showOptionSheet<T>(
      context: context,
      title: title,
      message: message,
      options: options,
      selected: selected,
      keyFor: keyFor,
    );
    if (result != null) onSelected(result);
  }

  Future<void> _chooseLine(BuildContext context, {required bool top}) async {
    final current = top ? s.topLine : s.bottomLine;
    await _choose<String>(
      context: context,
      title: top ? 'Top line content' : 'Bottom line content',
      message: 'Choose what the ongoing notification shows on this line.',
      selected: current,
      keyFor: (v) => Key('${top ? 'top' : 'bottom'}_$v'),
      options: const [
        SheetOption(value: 'remaining', label: 'Time remaining', subtitle: 'Estimate until full or empty'),
        SheetOption(value: 'vitals', label: 'Vital signs', subtitle: 'Health, temperature and voltage'),
        SheetOption(value: 'statusDuration', label: 'Time in status', subtitle: 'How long you have been charging or unplugged'),
        SheetOption(value: 'none', label: 'Nothing', subtitle: 'Leave this line empty'),
      ],
      onSelected: (v) => controller.updateSettings((st) => top ? st.copyWith(topLine: v) : st.copyWith(bottomLine: v)),
    );
  }

  Future<void> _exportCsv(BuildContext context) async {
    if (controller.logs.isEmpty) {
      showNotice(context, 'Nothing to export yet.');
      return;
    }
    await controller.exportCsv();
    if (!context.mounted) return;
    showNotice(context, 'History CSV prepared for sharing.');
  }

  Future<void> _backup(BuildContext context) async {
    await controller.backupSettings();
    if (!context.mounted) return;
    showNotice(context, 'Backup ready to save or share.');
  }

  Future<void> _restore(BuildContext context) async {
    final raw = await showDialog<String>(
      context: context,
      builder: (ctx) => const _RestoreDialog(),
    );
    if (raw == null || !context.mounted) return;
    try {
      final count = await controller.restoreBackup(raw);
      if (!context.mounted) return;
      showNotice(context, 'Backup restored · $count ${count == 1 ? 'alarm' : 'alarms'} imported.');
    } on FormatException catch (e) {
      if (!context.mounted) return;
      showNotice(context, e.message);
    } catch (_) {
      if (!context.mounted) return;
      showNotice(context, 'Could not restore that backup.');
    }
  }

  Future<void> _clearHistory(BuildContext context) async {
    final p = context.palette;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear all history?'),
        content: const Text(
          'This permanently removes every logged battery entry. Your alarms, settings and current reading are kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: TextButton.styleFrom(foregroundColor: p.muted),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('confirm_clear_history'),
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: p.coral,
              foregroundColor: Colors.white,
              minimumSize: const Size(88, 44),
            ),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await controller.clearHistory();
      if (context.mounted) showNotice(context, 'History cleared.');
    }
  }

  Future<void> _pinWidget(BuildContext context, String which) async {
    final ok = await controller.requestPinWidget(which);
    if (!context.mounted) return;
    showNotice(
      context,
      ok
          ? 'Confirm the widget in the launcher dialog.'
          : 'This launcher does not support pinning. Add BatteryBot from the home screen widget picker.',
    );
  }

  Future<void> _openHelp(BuildContext context) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HelpPage()));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final settings = s;
    final info = controller.appInfo;
    final daysLabel = '${settings.maxLogAgeDays} ${settings.maxLogAgeDays == 1 ? 'day' : 'days'}';
    final bootLabel = switch (settings.startAtBoot) {
      'never' => 'Never',
      'auto' => 'If it was running',
      _ => 'Always',
    };

    return ListView(
      padding: const EdgeInsets.only(top: 8, bottom: 32),
      children: [
        const ScreenHeader(title: 'Settings', subtitle: 'Make BatteryBot watch and speak your way'),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ------------------------------------------------ appearance
              const SectionLabel('Appearance'),
              SettingsCard(
                children: [
                  _ControlBlock(
                    title: 'Theme',
                    subtitle: 'Follow the system or pick a side',
                    child: SegmentedPills<String>(
                      expand: true,
                      values: const [
                        (value: 'system', label: 'System'),
                        (value: 'light', label: 'Light'),
                        (value: 'dark', label: 'Dark'),
                      ],
                      selected: settings.themeMode,
                      keyFor: (v) => Key('theme_$v'),
                      onChanged: (v) => controller.updateSettings((st) => st.copyWith(themeMode: v)),
                    ),
                  ),
                  _ControlBlock(
                    title: 'Temperature',
                    subtitle: 'Used across the app, widgets and alerts',
                    child: SegmentedPills<String>(
                      expand: true,
                      values: const [
                        (value: 'c', label: 'Celsius  °C'),
                        (value: 'f', label: 'Fahrenheit  °F'),
                      ],
                      selected: settings.tempUnit,
                      keyFor: (v) => Key('unit_$v'),
                      onChanged: (v) => controller.updateSettings((st) => st.copyWith(tempUnit: v)),
                    ),
                  ),
                ],
              ),

              // ------------------------------------------- ongoing notification
              const SectionLabel('Ongoing notification'),
              _NotificationPreview(controller: controller),
              const SizedBox(height: 10),
              SettingsCard(
                children: [
                  SwitchRow(
                    switchKey: const Key('setting_monitor'),
                    leading: Icons.notifications_active_outlined,
                    title: 'Background monitor',
                    subtitle: 'Ongoing notification, history logging and alarms',
                    value: settings.monitorEnabled,
                    onChanged: (v) => controller.updateSettings((st) => st.copyWith(monitorEnabled: v)),
                  ),
                  if (!controller.notificationsEnabled)
                    SettingsRow(
                      key: const Key('row_unblock_notifications'),
                      leading: Icons.notifications_off_outlined,
                      title: 'Notifications are blocked',
                      subtitle: 'Tap to allow alerts in system settings',
                      titleColor: p.warn,
                      onTap: controller.bridge.openNotificationSettings,
                    ),
                  SettingsRow(
                    key: const Key('row_top_line'),
                    leading: Icons.vertical_align_top_rounded,
                    title: 'Top line',
                    subtitle: _lineSummary(settings.topLine),
                    trailing: _ValueChevron(label: _lineName(settings.topLine)),
                    onTap: () => _chooseLine(context, top: true),
                  ),
                  SettingsRow(
                    key: const Key('row_bottom_line'),
                    leading: Icons.vertical_align_bottom_rounded,
                    title: 'Bottom line',
                    subtitle: _lineSummary(settings.bottomLine),
                    trailing: _ValueChevron(label: _lineName(settings.bottomLine)),
                    onTap: () => _chooseLine(context, top: false),
                  ),
                  _ControlBlock(
                    title: 'Time remaining style',
                    subtitle: 'How much detail the time estimate shows',
                    child: SegmentedPills<String>(
                      expand: true,
                      values: const [
                        (value: 'condensed', label: 'Short'),
                        (value: 'normal', label: 'Normal'),
                        (value: 'verbose', label: 'Full'),
                      ],
                      selected: settings.verbosity,
                      keyFor: (v) => Key('verbosity_$v'),
                      onChanged: (v) => controller.updateSettings((st) => st.copyWith(verbosity: v)),
                    ),
                  ),
                  _ControlBlock(
                    title: 'Status bar icon',
                    subtitle: 'How the percentage sits in your status bar',
                    child: SegmentedPills<String>(
                      expand: true,
                      values: const [
                        (value: 'plain', label: 'Numbers'),
                        (value: 'compact', label: 'Compact'),
                        (value: 'battery', label: 'Battery'),
                      ],
                      selected: settings.iconStyle,
                      keyFor: (v) => Key('icon_$v'),
                      onChanged: (v) => controller.updateSettings((st) => st.copyWith(iconStyle: v)),
                    ),
                  ),
                  SwitchRow(
                    switchKey: const Key('setting_indicate_charging'),
                    leading: Icons.bolt_rounded,
                    title: 'Charging indicator',
                    subtitle: 'Add a bolt to the icon while charging',
                    value: settings.indicateCharging,
                    onChanged: (v) => controller.updateSettings((st) => st.copyWith(indicateCharging: v)),
                  ),
                ],
              ),

              // ---------------------------------------- alarms & estimates
              const SectionLabel('Alarms & estimates'),
              SettingsCard(
                children: [
                  _ControlBlock(
                    title: 'Default alert style',
                    subtitle: 'Applied to quick presets and new alarms',
                    child: SegmentedPills<String>(
                      expand: true,
                      values: const [
                        (value: 'notify', label: 'Notify once'),
                        (value: 'alarm', label: 'Looping alarm'),
                      ],
                      selected: settings.defaultAlarmStyle,
                      keyFor: (v) => Key('default_style_$v'),
                      onChanged: (v) => controller.updateSettings((st) => st.copyWith(defaultAlarmStyle: v)),
                    ),
                  ),
                  _ControlBlock(
                    title: 'Default sound',
                    subtitle: 'Played when a new alarm fires',
                    child: SegmentedPills<String>(
                      expand: true,
                      values: const [
                        (value: 'alarm', label: 'Alarm tone'),
                        (value: 'notification', label: 'Notification tone'),
                      ],
                      selected: settings.defaultAlarmSound,
                      keyFor: (v) => Key('default_sound_$v'),
                      onChanged: (v) => controller.updateSettings((st) => st.copyWith(defaultAlarmSound: v)),
                    ),
                  ),
                  SwitchRow(
                    switchKey: const Key('setting_default_vibrate'),
                    leading: Icons.vibration_rounded,
                    title: 'Vibrate by default',
                    subtitle: 'New alarms start with vibration on',
                    value: settings.defaultAlarmVibrate,
                    onChanged: (v) => controller.updateSettings((st) => st.copyWith(defaultAlarmVibrate: v)),
                  ),
                  SettingsRow(
                    key: const Key('row_estimate_type'),
                    leading: Icons.auto_graph_rounded,
                    title: 'Estimate type',
                    subtitle: _estimateSummary(settings.predictionType),
                    trailing: _ValueChevron(label: predictionLabelFor(settings.predictionType)),
                    onTap: () => _choose<String>(
                      context: context,
                      title: 'Time-remaining estimate',
                      message: 'Choose how forecasts are calculated. Auto works well for most people.',
                      selected: settings.predictionType,
                      keyFor: (v) => Key('pred_$v'),
                      options: const [
                        SheetOption(value: 'auto', label: 'Auto', subtitle: 'Balances the last five minutes with your long-term average'),
                        SheetOption(value: 'sensitive', label: 'Last 5 minutes', subtitle: 'Follows what you are doing right now'),
                        SheetOption(value: 'session', label: 'This session', subtitle: 'Uses only since the status last changed'),
                        SheetOption(value: 'longTerm', label: 'Long-term average', subtitle: 'Stable, slow to react to bursts'),
                      ],
                      onSelected: (v) => controller.updateSettings((st) => st.copyWith(predictionType: v)),
                    ),
                  ),
                  SettingsRow(
                    key: const Key('row_start_at_boot'),
                    leading: Icons.restart_alt_rounded,
                    title: 'Start on boot',
                    subtitle: 'Restart monitoring after the phone reboots',
                    trailing: _ValueChevron(label: bootLabel),
                    onTap: () => _choose<String>(
                      context: context,
                      title: 'Start monitoring on boot',
                      selected: settings.startAtBoot,
                      keyFor: (v) => Key('boot_$v'),
                      options: const [
                        SheetOption(value: 'always', label: 'Always', subtitle: 'Start monitoring after every reboot'),
                        SheetOption(value: 'auto', label: 'If it was running', subtitle: 'Only if monitoring was on before shutdown'),
                        SheetOption(value: 'never', label: 'Never', subtitle: 'Wait until you open BatteryBot'),
                      ],
                      onSelected: (v) => controller.updateSettings((st) => st.copyWith(startAtBoot: v)),
                    ),
                  ),
                  SwitchRow(
                    switchKey: const Key('setting_logging'),
                    leading: Icons.history_rounded,
                    title: 'Log battery history',
                    subtitle: 'One row per level or status change',
                    value: settings.loggingEnabled,
                    onChanged: (v) => controller.updateSettings((st) => st.copyWith(loggingEnabled: v)),
                  ),
                  SettingsRow(
                    key: const Key('row_log_age'),
                    leading: Icons.hourglass_bottom_rounded,
                    title: 'Keep history for',
                    subtitle: 'Older entries are pruned when you plug in',
                    trailing: _ValueChevron(label: daysLabel),
                    onTap: () => _choose<int>(
                      context: context,
                      title: 'Keep history for',
                      selected: settings.maxLogAgeDays,
                      keyFor: (v) => Key('keep_$v'),
                      options: const [
                        SheetOption(value: 1, label: '1 day'),
                        SheetOption(value: 2, label: '2 days'),
                        SheetOption(value: 4, label: '4 days'),
                        SheetOption(value: 7, label: '1 week'),
                        SheetOption(value: 14, label: '2 weeks'),
                        SheetOption(value: 21, label: '3 weeks'),
                        SheetOption(value: 28, label: '4 weeks'),
                      ],
                      onSelected: (v) => controller.updateSettings((st) => st.copyWith(maxLogAgeDays: v)),
                    ),
                  ),
                ],
              ),

              // ------------------------------------------------ data & backup
              const SectionLabel('History & backup'),
              SettingsCard(
                children: [
                  SettingsRow(
                    key: const Key('export_csv'),
                    leading: Icons.ios_share_rounded,
                    title: 'Export history (CSV)',
                    subtitle: 'Share or save every logged reading as a spreadsheet',
                    onTap: () => _exportCsv(context),
                  ),
                  SettingsRow(
                    key: const Key('backup_settings'),
                    leading: Icons.cloud_upload_outlined,
                    title: 'Back up settings & alarms',
                    subtitle: 'Create a JSON backup you can save or send',
                    onTap: () => _backup(context),
                  ),
                  SettingsRow(
                    key: const Key('restore_settings'),
                    leading: Icons.settings_backup_restore_rounded,
                    title: 'Restore from backup',
                    subtitle: 'Paste a backup to replace settings and alarms',
                    onTap: () => _restore(context),
                  ),
                  SettingsRow(
                    key: const Key('clear_history'),
                    leading: Icons.delete_outline_rounded,
                    title: 'Clear history',
                    subtitle: 'Removes every logged entry; settings and alarms stay',
                    titleColor: p.coral,
                    onTap: () => _clearHistory(context),
                  ),
                ],
              ),

              // -------------------------------------------------- device
              const SectionLabel('Device & widgets'),
              SettingsCard(
                children: [
                  SettingsRow(
                    key: const Key('row_battery_optimization'),
                    leading: Icons.battery_saver_rounded,
                    title: 'Battery optimization',
                    subtitle: controller.ignoringOptimizations
                        ? 'Unrestricted — monitoring can run freely'
                        : 'Optimized — Android may pause monitoring in the background',
                    titleColor: controller.ignoringOptimizations ? null : p.warn,
                    trailing: controller.ignoringOptimizations
                        ? ShadePill('Unrestricted', dense: true, fg: p.mint, bg: p.mint.withValues(alpha: 0.13))
                        : TextButton(
                            key: const Key('fix_battery_optimization'),
                            onPressed: controller.bridge.requestIgnoreBatteryOptimizations,
                            child: const Text('Review'),
                          ),
                    onTap: controller.ignoringOptimizations ? null : controller.bridge.requestIgnoreBatteryOptimizations,
                  ),
                  SettingsRow(
                    key: const Key('row_battery_use'),
                    leading: Icons.monitor_heart_outlined,
                    title: 'System battery usage',
                    subtitle: 'See which apps and hardware use the most power',
                    onTap: controller.bridge.openBatteryUse,
                  ),
                  SettingsRow(
                    key: const Key('row_app_notifications'),
                    leading: Icons.notifications_outlined,
                    title: 'App notification settings',
                    subtitle: 'Manage channels, importance and sound',
                    onTap: controller.bridge.openNotificationSettings,
                  ),
                  SettingsRow(
                    key: const Key('pin_widget_full'),
                    leading: Icons.widgets_outlined,
                    title: 'Add BatteryBot Full widget',
                    subtitle: 'Level, estimate, temperature, voltage and bar',
                    onTap: () => _pinWidget(context, 'full'),
                  ),
                  SettingsRow(
                    key: const Key('pin_widget_circle'),
                    leading: Icons.donut_large_rounded,
                    title: 'Add BatteryBot Circle widget',
                    subtitle: 'A colour-coded ring in a compact square',
                    onTap: () => _pinWidget(context, 'circle'),
                  ),
                ],
              ),

              // -------------------------------------------------- about & help
              const SectionLabel('About & help'),
              SettingsCard(
                children: [
                  SettingsRow(
                    key: const Key('open_help'),
                    leading: Icons.help_outline_rounded,
                    title: 'Help & guides',
                    subtitle: 'How monitoring, forecasts, alarms and widgets work',
                    onTap: () => _openHelp(context),
                  ),
                  SettingsRow(
                    key: const Key('row_privacy'),
                    leading: Icons.privacy_tip_outlined,
                    title: 'Privacy',
                    subtitle: 'No accounts, no ads, no tracking',
                    onTap: () => showDialog<void>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Your data stays on this device'),
                        content: const Text(
                          'BatteryBot Pro does not collect, store or transmit any personal information. '
                          'Battery readings, history, alarms and settings live only in the app on this phone. '
                          'There are no accounts, ads or analytics, and nothing is uploaded.',
                        ),
                        actions: [
                          FilledButton(
                            onPressed: () => Navigator.pop(ctx),
                            style: FilledButton.styleFrom(minimumSize: const Size(88, 44)),
                            child: const Text('Got it'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SettingsRow(
                    key: const Key('row_licenses'),
                    leading: Icons.code_rounded,
                    title: 'Open source & licences',
                    subtitle: 'Free software under the GNU GPL v3',
                    onTap: () => showDialog<void>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Open source & licences'),
                        content: const SingleChildScrollView(
                          child: Text(
                            'BatteryBot Pro is free software: you can redistribute it and/or modify it under the terms of the '
                            'GNU General Public License as published by the Free Software Foundation, either version 3 of '
                            'the License, or (at your option) any later version.\n\n'
                            'This program is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY.\n\n'
                            'Typefaces: Sora and Manrope, used under the SIL Open Font License 1.1.\n\n'
                            'Built with Flutter. The original BatteryBot was created by Darshan Computing, LLC.',
                          ),
                        ),
                        actions: [
                          FilledButton(
                            onPressed: () => Navigator.pop(ctx),
                            style: FilledButton.styleFrom(minimumSize: const Size(88, 44)),
                            child: const Text('Close'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SettingsRow(
                    leading: Icons.info_outline_rounded,
                    title: 'BatteryBot Pro',
                    subtitle: 'Version ${info.versionName} (${info.versionCode}) · ${info.device}',
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Center(
                child: Text(
                  'No accounts · No ads · No tracking · Readings never leave your phone',
                  textAlign: TextAlign.center,
                  style: manrope(11.5, color: p.faint, height: 1.4),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static String _lineName(String value) {
    switch (value) {
      case 'remaining':
        return 'Remaining';
      case 'vitals':
        return 'Vitals';
      case 'statusDuration':
        return 'Status time';
      default:
        return 'None';
    }
  }

  static String _lineSummary(String value) {
    switch (value) {
      case 'remaining':
        return 'Shows the time estimate until full or empty';
      case 'vitals':
        return 'Health, temperature and voltage';
      case 'statusDuration':
        return 'How long you have been in this state';
      default:
        return 'Line left empty';
    }
  }

  static String _estimateSummary(String value) {
    switch (value) {
      case 'sensitive':
        return 'Follows the last five minutes of use';
      case 'session':
        return 'Based only on this plug-in cycle';
      case 'longTerm':
        return 'Uses your long-term average rate';
      default:
        return 'Blends recent and long-term use';
    }
  }
}

class _RestoreDialog extends StatefulWidget {
  const _RestoreDialog();

  @override
  State<_RestoreDialog> createState() => _RestoreDialogState();
}

class _RestoreDialogState extends State<_RestoreDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AlertDialog(
      title: const Text('Restore from backup'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Paste the contents of a BatteryBot backup file. This replaces your current settings and alarms. History is kept.',
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('restore_field'),
              controller: _controller,
              minLines: 4,
              maxLines: 6,
              style: manrope(12.5, color: p.text),
              decoration: const InputDecoration(hintText: 'Paste backup JSON here…'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          style: TextButton.styleFrom(foregroundColor: p.muted),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('restore_confirm'),
          onPressed: () {
            final value = _controller.text.trim();
            if (value.isNotEmpty) Navigator.pop(context, value);
          },
          style: FilledButton.styleFrom(minimumSize: const Size(88, 44)),
          child: const Text('Restore'),
        ),
      ],
    );
  }
}

String predictionLabelFor(String mode) {
  switch (mode) {
    case 'sensitive':
      return '5 min';
    case 'session':
      return 'Session';
    case 'longTerm':
      return 'Long-term';
    default:
      return 'Auto';
  }
}

class _ControlBlock extends StatelessWidget {
  const _ControlBlock({required this.title, this.subtitle, required this.child});

  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: manrope(14.5, weight: FontWeight.w700, color: p.text, height: 1.25)),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(subtitle!, style: manrope(12, color: p.muted, height: 1.3)),
          ],
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _ValueChevron extends StatelessWidget {
  const _ValueChevron({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: manrope(12.5, weight: FontWeight.w700, color: p.muted)),
        const SizedBox(width: 2),
        Icon(Icons.chevron_right_rounded, size: 20, color: p.faint),
      ],
    );
  }
}

/// Live mock of the ongoing notification using the real battery reading and
/// the selected top/bottom line settings.
class _NotificationPreview extends StatelessWidget {
  const _NotificationPreview({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final settings = controller.settings;
    final p = context.palette;
    final real = controller.snapshot;
    final snapshot = real.present
        ? real
        : const BatterySnapshot(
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
            timestampMs: 0,
          );
    final prediction = real.present ? controller.prediction : null;
    final since = real.present ? controller.statusSince : (snapshot.timestampMs - 72 * 60 * 1000);
    final lines = notificationPreviewLines(
      settings: settings,
      snapshot: snapshot,
      predictionMs: prediction?.remainingMs,
      predictionCharged: prediction?.charged ?? snapshot.charging,
      statusSinceMs: since,
      nowMs: snapshot.timestampMs,
    );
    final topText = lines.top;
    final bottomText = lines.bottom;
    // Always dark like the system shade, regardless of the app theme.
    const shadeSurface = Color(0xFF101613);
    const shadeBorder = Color(0xFF233028);
    const shadeText = Color(0xFFF2F6F0);
    const shadeMuted = Color(0xFF9CAAA0);
    final levelColor = snapshot.level >= 50
        ? const Color(0xFFC9F34A)
        : snapshot.level >= 20
            ? const Color(0xFFF5C24B)
            : const Color(0xFFFF6B5E);

    return Opacity(
      opacity: settings.monitorEnabled ? 1 : 0.62,
      child: Container(
        key: const Key('notification_preview'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
        decoration: BoxDecoration(
          color: shadeSurface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: shadeBorder),
          boxShadow: settings.monitorEnabled
              ? [BoxShadow(color: Colors.black.withValues(alpha: context.isDark ? 0.3 : 0.14), blurRadius: 20, offset: const Offset(0, 8))]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(7),
                  child: Image.asset('assets/images/icon.png', width: 20, height: 20, fit: BoxFit.cover),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    settings.monitorEnabled ? 'BatteryBot Pro  ·  ongoing' : 'BatteryBot Pro  ·  paused',
                    style: manrope(11.5, weight: FontWeight.w700, color: const Color(0xFFB9C5BC)),
                  ),
                ),
                Container(width: 5, height: 5, decoration: BoxDecoration(color: levelColor, shape: BoxShape.circle)),
                const SizedBox(width: 4),
                Text(
                  'now',
                  style: manrope(11, weight: FontWeight.w600, color: shadeMuted),
                ),
                const SizedBox(width: 6),
                const Icon(Icons.expand_less_rounded, size: 16, color: Color(0xFF7F8D83)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${snapshot.percent}% · ${snapshot.statusLabel}',
                        key: const Key('preview_title'),
                        style: sora(15.5, weight: FontWeight.w600, color: shadeText, letterSpacing: -0.2),
                      ),
                      if (topText.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(topText, key: const Key('preview_top_line'), style: manrope(12.5, color: const Color(0xFFCBD5CC), height: 1.3)),
                      ],
                      if (bottomText.isNotEmpty) ...[
                        const SizedBox(height: 1),
                        Text(bottomText, key: const Key('preview_bottom_line'), style: manrope(12.5, color: shadeMuted, height: 1.3)),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 46,
                  height: 46,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 44,
                        height: 44,
                        child: CircularProgressIndicator(
                          value: snapshot.percent / 100,
                          strokeWidth: 4,
                          strokeCap: StrokeCap.round,
                          color: levelColor,
                          backgroundColor: Colors.white.withValues(alpha: 0.1),
                        ),
                      ),
                      Text(
                        '${snapshot.percent}',
                        style: sora(12.5, weight: FontWeight.w700, color: shadeText, letterSpacing: -0.3),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: snapshot.percent / 100,
                minHeight: 4,
                color: levelColor,
                backgroundColor: Colors.white.withValues(alpha: 0.1),
              ),
            ),
            if (!settings.monitorEnabled) ...[
              const SizedBox(height: 9),
              Text(
                'Preview only — turn on the background monitor to show this notification.',
                style: manrope(11.5, weight: FontWeight.w600, color: p.accent),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
