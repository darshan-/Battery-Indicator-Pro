import 'package:material_ui/material_ui.dart';

import '../core/app_controller.dart';
import '../core/format.dart';
import '../core/models.dart';
import 'alarm_style.dart';
import 'battery_gauge.dart';
import 'kit.dart';
import 'theme.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({
    super.key,
    required this.controller,
    required this.onOpenAlarms,
  });

  final AppController controller;
  final VoidCallback onOpenAlarms;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = controller.snapshot;
    final enabledAlarms = controller.alarms.where((a) => a.enabled).toList();

    return RefreshIndicator(
      color: p.accentInk,
      backgroundColor: p.surface,
      onRefresh: controller.refreshAll,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 8, bottom: 28),
        children: [
          _DashboardHeader(controller: controller),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ActiveAlarmBanner(controller: controller),
                if (!controller.settings.monitorEnabled) _MonitorOffCard(controller: controller),
                if (!controller.notificationsEnabled) _NotificationsBlockedCard(controller: controller),
                _HeroCard(controller: controller),
                const SizedBox(height: 14),
                _ForecastCard(controller: controller),
                SectionLabel('Vitals', trailing: _UpdatedLabel(snapshot: s)),
                _VitalsGrid(controller: controller),
                if (enabledAlarms.isNotEmpty) ...[
                  SectionLabel(
                    'Armed alarms',
                    trailing: TextButton(
                      key: const Key('manage_alarms_button'),
                      onPressed: onOpenAlarms,
                      child: const Text('Manage'),
                    ),
                  ),
                  for (final a in enabledAlarms.take(3))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _ArmedAlarmRow(alarm: a, controller: controller, onTap: onOpenAlarms),
                    ),
                  if (enabledAlarms.length > 3)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        '+ ${enabledAlarms.length - 3} more armed',
                        style: manrope(12.5, color: p.muted),
                      ),
                    ),
                ],
                const SizedBox(height: 22),
                Center(
                  child: Text(
                    'Updated ${formatClockSeconds(DateTime.fromMillisecondsSinceEpoch(s.timestampMs))}  ·  '
                    '${controller.serviceRunning ? 'Monitor running' : 'Monitor stopped'}',
                    style: manrope(11.5, color: p.faint),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DashboardHeader extends StatelessWidget {
  const _DashboardHeader({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 2),
      child: Row(
        children: [
          const BrandMark(size: 42),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('BatteryBot', style: sora(23, weight: FontWeight.w700, color: p.text, letterSpacing: -0.5)),
                    const SizedBox(width: 7),
                    ShadePill('PRO', dense: true, fg: p.onAccent, bg: p.accent),
                  ],
                ),
                const SizedBox(height: 1),
                Text('Live battery monitor', style: manrope(12.5, color: p.muted)),
              ],
            ),
          ),
          CircleIconButton(
            key: const Key('battery_use_button'),
            icon: Icons.monitor_heart_outlined,
            tooltip: 'Battery use',
            onTap: () => controller.bridge.openBatteryUse(),
          ),
        ],
      ),
    );
  }
}

class _MonitorOffCard extends StatelessWidget {
  const _MonitorOffCard({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      key: const Key('monitor_off_card'),
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      decoration: BoxDecoration(
        color: p.amber.withValues(alpha: context.isDark ? 0.12 : 0.16),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.amber.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          Icon(Icons.pause_circle_outline_rounded, color: p.amber, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Background monitor is off', style: manrope(13.5, weight: FontWeight.w700, color: p.text)),
                const SizedBox(height: 1),
                Text('History logging and alarms are paused.', style: manrope(12, color: p.muted)),
              ],
            ),
          ),
          TextButton(
            key: const Key('turn_on_monitor_button'),
            onPressed: controller.startMonitoring,
            child: const Text('Turn on'),
          ),
        ],
      ),
    );
  }
}

class _NotificationsBlockedCard extends StatelessWidget {
  const _NotificationsBlockedCard({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      key: const Key('notifications_blocked_card'),
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      decoration: BoxDecoration(
        color: p.amber.withValues(alpha: context.isDark ? 0.12 : 0.16),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.amber.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          Icon(Icons.notifications_off_outlined, color: p.amber, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Notifications are blocked, so alerts and the ongoing status cannot appear.',
              style: manrope(12.5, weight: FontWeight.w600, color: p.text, height: 1.3),
            ),
          ),
          TextButton(
            key: const Key('open_notification_settings_button'),
            onPressed: controller.bridge.openNotificationSettings,
            child: const Text('Open'),
          ),
        ],
      ),
    );
  }
}

class _UpdatedLabel extends StatelessWidget {
  const _UpdatedLabel({required this.snapshot});

  final BatterySnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: p.mint, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          formatClock(DateTime.fromMillisecondsSinceEpoch(snapshot.timestampMs)),
          style: manrope(11.5, weight: FontWeight.w700, color: p.muted),
        ),
      ],
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = controller.snapshot;
    final prediction = controller.prediction;
    final charging = s.charging;
    final levelColor = p.levelColor(s.percent);
    final tone = charging ? p.mint : (s.full ? p.good : (s.notCharging ? p.amber : levelColor));
    final startColor = charging ? p.accent : levelColor;
    final endColor = charging ? p.mint : Color.lerp(levelColor, p.mint, 0.4)!;

    final now = s.timestampMs;
    String etaLine;
    String etaSub;
    if (charging) {
      if (prediction != null) {
        etaLine = 'Full in ${formatDurationShort(prediction.remainingMs)}';
        etaSub = 'Ready around ${formatClock(DateTime.fromMillisecondsSinceEpoch(prediction.predictedAtMs))}';
      } else {
        etaLine = 'Charging';
        etaSub = 'Plugged in · ${s.pluggedLabel}';
      }
    } else if (s.full) {
      etaLine = 'Fully charged';
      etaSub = '${s.pluggedIn ? 'Plugged in' : 'Unplugged'} · ${formatDurationShort(now - controller.statusSince)}';
    } else if (s.notCharging) {
      etaLine = 'Not charging';
      etaSub = 'Plugged in · ${s.pluggedLabel}';
    } else if (prediction != null) {
      etaLine = '${formatDurationShort(prediction.remainingMs)} left';
      etaSub = 'On battery for ${formatDurationShort(now - controller.statusSince)}';
    } else {
      etaLine = s.statusLabel;
      etaSub = s.pluggedIn ? 'Plugged in · ${s.pluggedLabel}' : 'Running on battery';
    }

    final unit = controller.settings.tempUnit;

    return BbCard(
      radius: 32,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [p.surfaceAlt, p.surface],
      ),
      child: Column(
        children: [
          Row(
            children: [
              ShadePill(
                s.statusLabel,
                icon: charging
                    ? Icons.bolt_rounded
                    : s.full
                        ? Icons.check_circle_rounded
                        : s.notCharging
                            ? Icons.pause_circle_outline_rounded
                            : Icons.battery_std_rounded,
                fg: tone,
                bg: tone.withValues(alpha: 0.14),
                border: tone.withValues(alpha: 0.32),
              ),
              const Spacer(),
              _LiveDot(color: charging ? p.mint : p.muted, active: charging),
              const SizedBox(width: 6),
              Text(
                charging ? 'LIVE' : 'SNAPSHOT',
                style: manrope(10.5, weight: FontWeight.w800, color: p.muted, letterSpacing: 1.1),
              ),
            ],
          ),
          const SizedBox(height: 4),
          BatteryGauge(
            progress: s.percent / 100,
            startColor: startColor,
            endColor: endColor,
            trackColor: p.surfaceHigh,
            tickColor: p.faint,
            charging: charging,
            size: 244,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${s.percent}',
                      key: const Key('hero_percent'),
                      style: sora(64, weight: FontWeight.w700, color: p.text, height: 0.95, letterSpacing: -3),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8, left: 2),
                      child: Text(
                        '%',
                        style: sora(21, weight: FontWeight.w600, color: p.muted, height: 1),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (charging) ...[
                      Icon(Icons.bolt_rounded, size: 15, color: endColor),
                      const SizedBox(width: 2),
                    ],
                    Text(
                      s.statusLabel,
                      style: manrope(12.5, weight: FontWeight.w700, color: p.muted, letterSpacing: 0.2),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            etaLine,
            key: const Key('hero_eta'),
            textAlign: TextAlign.center,
            style: sora(18, weight: FontWeight.w600, color: p.text, letterSpacing: -0.3),
          ),
          const SizedBox(height: 3),
          Text(
            etaSub,
            key: const Key('hero_eta_sub'),
            textAlign: TextAlign.center,
            style: manrope(12.5, color: p.muted),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(
              color: p.bg.withValues(alpha: context.isDark ? 0.45 : 0.5),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                _HeroMetric(
                  label: 'TEMP',
                  value: formatTemp(s.tempC, unit),
                  valueKey: const Key('hero_temp'),
                ),
                _MetricDivider(),
                _HeroMetric(
                  label: 'VOLTAGE',
                  value: formatVoltage(s.voltageMv),
                  valueKey: const Key('hero_voltage'),
                ),
                _MetricDivider(),
                _HeroMetric(
                  label: 'POWER',
                  value: formatPowerW(s.powerW),
                  valueKey: const Key('hero_power'),
                ),
                _MetricDivider(),
                _HeroMetric(
                  label: 'HEALTH',
                  value: s.healthLabel,
                  valueKey: const Key('hero_health'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveDot extends StatefulWidget {
  const _LiveDot({required this.color, required this.active});

  final Color color;
  final bool active;

  @override
  State<_LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<_LiveDot> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
    if (widget.active) _controller.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _LiveDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.active && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final glow = widget.active ? 0.35 + 0.65 * _controller.value : 0.7;
        return Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: widget.color.withValues(alpha: glow),
            shape: BoxShape.circle,
            boxShadow: widget.active
                ? [BoxShadow(color: widget.color.withValues(alpha: 0.4 * _controller.value), blurRadius: 6, spreadRadius: 1)]
                : null,
          ),
        );
      },
    );
  }
}

class _HeroMetric extends StatelessWidget {
  const _HeroMetric({required this.label, required this.value, this.valueKey});

  final String label;
  final String value;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Expanded(
      child: Column(
        children: [
          Text(
            label,
            style: manrope(9.5, weight: FontWeight.w800, color: p.muted, letterSpacing: 1.0, height: 1.1),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              key: valueKey,
              style: sora(14.5, weight: FontWeight.w600, color: p.text, letterSpacing: -0.3, height: 1.15),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 26, color: context.palette.border.withValues(alpha: 0.8));
  }
}

class _ForecastCard extends StatelessWidget {
  const _ForecastCard({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = controller.snapshot;
    final prediction = controller.prediction;
    final mode = controller.settings.predictionType;

    String title;
    String subtitle;
    IconData icon;
    Color tone;

    if (prediction != null) {
      final at = DateTime.fromMillisecondsSinceEpoch(prediction.predictedAtMs);
      final withinDay = prediction.remainingMs < 24 * 3600 * 1000;
      if (prediction.charged) {
        title = withinDay ? 'Ready around ${formatClock(at)}' : 'Full in ${formatDurationLong(prediction.remainingMs)}';
        subtitle = 'About ${formatDurationLong(prediction.remainingMs)} to full at this rate';
        icon = Icons.bolt_rounded;
        tone = p.mint;
      } else {
        title = withinDay ? 'Lasts until about ${formatClock(at)}' : 'About ${formatDurationLong(prediction.remainingMs)} left';
        subtitle = '${formatDurationLong(prediction.remainingMs)} of battery at this rate';
        icon = Icons.schedule_rounded;
        tone = p.sky;
      }
    } else if (s.full) {
      title = 'Fully charged';
      subtitle = 'Unplug whenever you are ready.';
      icon = Icons.check_circle_rounded;
      tone = p.good;
    } else if (s.charging) {
      title = 'Building a forecast';
      subtitle = 'A time estimate appears after a few percent of charging.';
      icon = Icons.hourglass_bottom_rounded;
      tone = p.amber;
    } else {
      title = 'Waiting for a reading';
      subtitle = 'BatteryBot forecasts once the battery reports its status.';
      icon = Icons.sensors_rounded;
      tone = p.muted;
    }

    return BbCard(
      key: const Key('forecast_card'),
      radius: 24,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: tone.withValues(alpha: context.isDark ? 0.16 : 0.14),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: tone, size: 24),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'SMART FORECAST',
                      style: manrope(9.5, weight: FontWeight.w800, color: p.muted, letterSpacing: 1.2),
                    ),
                    const Spacer(),
                    ShadePill(predictionModeLabel(mode), dense: true, fg: p.muted, bg: p.surfaceAlt),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  title,
                  key: const Key('forecast_title'),
                  style: sora(16.5, weight: FontWeight.w600, color: p.text, letterSpacing: -0.3),
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: manrope(12, color: p.muted, height: 1.3)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VitalsGrid extends StatelessWidget {
  const _VitalsGrid({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final s = controller.snapshot;
    final unit = controller.settings.tempUnit;
    final tiles = <Widget>[
      StatTile(
        key: const Key('tile_status'),
        icon: Icons.bolt_rounded,
        label: 'Status',
        value: s.statusLabel,
        sub: s.pluggedIn ? 'Plugged in · ${s.pluggedLabel}' : 'On battery',
        accent: s.charging ? context.palette.mint : context.palette.muted,
      ),
      StatTile(
        key: const Key('tile_plug'),
        icon: Icons.power_rounded,
        label: 'Power source',
        value: s.pluggedLabel,
        sub: s.pluggedIn ? 'Connected' : 'No cable',
      ),
      StatTile(
        key: const Key('tile_health'),
        icon: Icons.favorite_border_rounded,
        label: 'Health',
        value: s.healthLabel,
        sub: 'Reported by system',
        accent: s.health == BbHealth.good ? context.palette.good : context.palette.warn,
      ),
      StatTile(
        key: const Key('tile_tech'),
        icon: Icons.memory_rounded,
        label: 'Technology',
        value: s.technology.isEmpty ? '—' : s.technology,
        sub: 'Cell chemistry',
      ),
      StatTile(
        key: const Key('tile_temp'),
        icon: Icons.thermostat_rounded,
        label: 'Temperature',
        value: formatTemp(s.tempC, unit),
        sub: tempBand(s.tempC),
        accent: s.tempC > 40 ? context.palette.coral : context.palette.muted,
      ),
      StatTile(
        key: const Key('tile_voltage'),
        icon: Icons.electric_bolt_rounded,
        label: 'Voltage',
        value: formatVoltage(s.voltageMv),
        sub: 'Cell voltage',
      ),
      StatTile(
        key: const Key('tile_current'),
        icon: Icons.show_chart_rounded,
        label: 'Current',
        value: formatCurrentMa(s.currentMa),
        sub: s.currentMa == null ? 'Not reported' : (s.currentMa! >= 0 ? 'Flowing in' : 'Flowing out'),
      ),
      StatTile(
        key: const Key('tile_power'),
        icon: Icons.speed_rounded,
        label: 'Power',
        value: formatPowerW(s.powerW),
        sub: 'Voltage × current',
      ),
      if (s.chargeMah != null)
        StatTile(
          key: const Key('tile_charge'),
          icon: Icons.battery_charging_full_rounded,
          label: 'Charge stored',
          value: formatChargeMah(s.chargeMah),
          sub: 'Charge counter',
        ),
    ];

    final rows = <Widget>[];
    for (var i = 0; i < tiles.length; i += 2) {
      rows.add(Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: tiles[i]),
            const SizedBox(width: 10),
            Expanded(child: i + 1 < tiles.length ? tiles[i + 1] : const SizedBox.shrink()),
          ],
        ),
      ));
    }
    return Column(children: rows);
  }
}

class _ArmedAlarmRow extends StatelessWidget {
  const _ArmedAlarmRow({required this.alarm, required this.controller, required this.onTap});

  final BatteryAlarm alarm;
  final AppController controller;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tone = alarmTone(p, alarm.type);
    return BbCard(
      key: Key('armed_alarm_${alarm.id}'),
      radius: 20,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: tone.withValues(alpha: context.isDark ? 0.15 : 0.13),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(alarmIconFor(alarm.type), size: 19, color: tone),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  alarmTitle(alarm, controller.settings.tempUnit),
                  style: sora(14, weight: FontWeight.w600, color: p.text, letterSpacing: -0.2),
                ),
                const SizedBox(height: 2),
                Text(alarmSubtitle(alarm), style: manrope(11.5, color: p.muted)),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: p.faint, size: 20),
        ],
      ),
    );
  }
}
