import 'package:material_ui/material_ui.dart';

import '../core/app_controller.dart';
import '../core/format.dart';
import '../core/models.dart';
import 'alarm_editor_page.dart';
import 'alarm_style.dart';
import 'kit.dart';
import 'theme.dart';

class AlarmsPage extends StatelessWidget {
  const AlarmsPage({super.key, required this.controller});

  final AppController controller;

  Future<void> _openEditor(BuildContext context, [BatteryAlarm? alarm]) async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AlarmEditorPage(controller: controller, existing: alarm),
      ),
    );
    if (saved == true && context.mounted) {
      showNotice(context, alarm == null ? 'Alarm saved and armed.' : 'Alarm updated.');
    }
  }

  Future<void> _addPreset(BuildContext context, BatteryAlarm preset) async {
    final messenger = ScaffoldMessenger.of(context);
    final id = await controller.addAlarm(preset);
    final unit = controller.settings.tempUnit;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text('Alarm added · ${alarmTitle(preset, unit)}'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => controller.removeAlarm(id),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, BatteryAlarm alarm) async {
    final p = context.palette;
    final unit = controller.settings.tempUnit;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete alarm?'),
        content: Text('“${alarmTitle(alarm, unit)}” will stop watching your battery.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: TextButton.styleFrom(foregroundColor: p.muted),
            child: const Text('Keep'),
          ),
          FilledButton(
            key: const Key('confirm_delete_alarm_longpress'),
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: p.coral, foregroundColor: Colors.white, minimumSize: const Size(88, 44)),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await controller.removeAlarm(alarm.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final unit = controller.settings.tempUnit;
    final alarms = controller.alarms;

    final presets = <({String key, String title, String sub, IconData icon, String tone, BatteryAlarm alarm})>[
      (
        key: 'preset_full',
        title: 'Full charge',
        sub: 'When fully charged',
        icon: Icons.battery_charging_full_rounded,
        tone: 'mint',
        alarm: makePresetAlarm(type: AlarmType.fullyCharged, threshold: 0, settings: controller.settings),
      ),
      (
        key: 'preset_low',
        title: 'Low battery',
        sub: 'At 20%',
        icon: Icons.battery_alert_rounded,
        tone: 'coral',
        alarm: makePresetAlarm(type: AlarmType.chargeDrops, threshold: 20, settings: controller.settings),
      ),
      (
        key: 'preset_limit',
        title: 'Charge limit',
        sub: 'At 80%',
        icon: Icons.battery_std_rounded,
        tone: 'accent',
        alarm: makePresetAlarm(type: AlarmType.chargeRises, threshold: 80, settings: controller.settings),
      ),
      (
        key: 'preset_hot',
        title: 'Hot battery',
        sub: 'Above ${formatTempAlarm(42, unit)}',
        icon: Icons.local_fire_department_rounded,
        tone: 'coral',
        alarm: makePresetAlarm(type: AlarmType.tempRises, threshold: 42, settings: controller.settings),
      ),
    ];

    Color toneColor(String name) {
      switch (name) {
        case 'mint':
          return p.mint;
        case 'coral':
          return p.coral;
        case 'accent':
          return p.accentInk;
        default:
          return p.muted;
      }
    }

    return RefreshIndicator(
      color: p.accentInk,
      backgroundColor: p.surface,
      onRefresh: controller.refreshAll,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 8, bottom: 28),
        children: [
          ScreenHeader(
            title: 'Alarms',
            subtitle: 'Know the moment your battery needs you',
            actions: [
              CircleIconButton(
                key: const Key('add_alarm_button'),
                icon: Icons.add_rounded,
                tooltip: 'New alarm',
                background: p.accent,
                foreground: p.onAccent,
                border: p.accent,
                onTap: () => _openEditor(context),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ActiveAlarmBanner(controller: controller),
                if (!controller.settings.monitorEnabled)
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                    decoration: BoxDecoration(
                      color: p.amber.withValues(alpha: context.isDark ? 0.12 : 0.16),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: p.amber.withValues(alpha: 0.45)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.pause_circle_outline_rounded, color: p.amber, size: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'The background monitor is off, so alarms cannot fire.',
                            style: manrope(12.5, weight: FontWeight.w600, color: p.text, height: 1.3),
                          ),
                        ),
                        TextButton(
                          onPressed: controller.startMonitoring,
                          child: const Text('Turn on'),
                        ),
                      ],
                    ),
                  ),
                const SectionLabel('Quick add'),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  child: Row(
                    children: [
                      for (final preset in presets) ...[
                        _PresetCard(
                          key: Key(preset.key),
                          icon: preset.icon,
                          title: preset.title,
                          subtitle: preset.sub,
                          tone: toneColor(preset.tone),
                          onTap: () => _addPreset(context, preset.alarm),
                        ),
                        if (preset != presets.last) const SizedBox(width: 10),
                      ],
                    ],
                  ),
                ),
                SectionLabel(
                  'Your alarms',
                  trailing: alarms.isEmpty
                      ? null
                      : ShadePill('${alarms.where((a) => a.enabled).length} armed', dense: true, fg: p.muted, bg: p.surfaceAlt),
                ),
                if (alarms.isEmpty)
                  BbCard(
                    child: EmptyState(
                      icon: Icons.notifications_none_rounded,
                      title: 'No alarms yet',
                      message: 'Tap a quick preset above, or use + to choose a condition, threshold, tone and alert style.',
                    ),
                  )
                else
                  for (final alarm in alarms)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _AlarmCard(
                        alarm: alarm,
                        controller: controller,
                        onTap: () => _openEditor(context, alarm),
                        onLongPress: () => _confirmDelete(context, alarm),
                      ),
                    ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline_rounded, size: 16, color: p.faint),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Looping alarms keep ringing for up to five minutes or until you tap Stop. '
                        'Notification alerts play once. Both use the system alarm or notification sound.',
                        style: manrope(12, color: p.faint, height: 1.4),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PresetCard extends StatelessWidget {
  const _PresetCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.tone,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: 132,
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: p.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: tone.withValues(alpha: context.isDark ? 0.15 : 0.13),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, size: 18, color: tone),
                  ),
                  const Spacer(),
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(color: p.surfaceAlt, shape: BoxShape.circle),
                    child: Icon(Icons.add_rounded, size: 15, color: p.muted),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(title, style: sora(13.5, weight: FontWeight.w600, color: p.text, letterSpacing: -0.2)),
              const SizedBox(height: 2),
              Text(subtitle, style: manrope(11.5, color: p.muted)),
            ],
          ),
        ),
      ),
    );
  }
}

class _AlarmCard extends StatelessWidget {
  const _AlarmCard({
    required this.alarm,
    required this.controller,
    required this.onTap,
    required this.onLongPress,
  });

  final BatteryAlarm alarm;
  final AppController controller;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tone = alarmTone(p, alarm.type);
    final unit = controller.settings.tempUnit;
    var subtitle = alarmSubtitle(alarm);
    if (alarm.lastTriggeredMs > 0) {
      subtitle += ' · Fired ${formatRelative(alarm.lastTriggeredMs)}';
    }
    return BbCard(
      key: Key('alarm_card_${alarm.id}'),
      radius: 22,
      padding: const EdgeInsets.fromLTRB(12, 11, 8, 11),
      onTap: onTap,
      onLongPress: onLongPress,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: tone.withValues(alpha: context.isDark ? 0.15 : 0.13),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(alarmIconFor(alarm.type), size: 22, color: tone),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Opacity(
              opacity: alarm.enabled ? 1 : 0.55,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    alarmTitle(alarm, unit),
                    style: sora(14.5, weight: FontWeight.w600, color: p.text, letterSpacing: -0.25),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    alarm.enabled ? subtitle : 'Paused · $subtitle',
                    style: manrope(11.5, color: p.muted, height: 1.3),
                  ),
                ],
              ),
            ),
          ),
          Switch(
            key: Key('alarm_switch_${alarm.id}'),
            value: alarm.enabled,
            onChanged: (v) => controller.setAlarmEnabled(alarm, v),
          ),
        ],
      ),
    );
  }
}
