import 'package:material_ui/material_ui.dart';

import '../core/app_controller.dart';
import '../core/format.dart';
import '../core/models.dart';
import 'alarm_style.dart';
import 'kit.dart';
import 'theme.dart';

class AlarmEditorPage extends StatefulWidget {
  const AlarmEditorPage({super.key, required this.controller, this.existing});

  final AppController controller;
  final BatteryAlarm? existing;

  @override
  State<AlarmEditorPage> createState() => _AlarmEditorPageState();
}

class _AlarmEditorPageState extends State<AlarmEditorPage> {
  late String _type;
  late double _threshold;
  late String _style;
  late String _sound;
  late bool _vibrate;
  late bool _enabled;
  bool _saving = false;

  AppSettings get _settings => widget.controller.settings;
  String get _unit => _settings.tempUnit;

  static double defaultThresholdFor(String type) {
    switch (type) {
      case AlarmType.chargeDrops:
        return 20;
      case AlarmType.chargeRises:
        return 80;
      case AlarmType.tempDrops:
        return 5;
      case AlarmType.tempRises:
        return 45;
      default:
        return 0;
    }
  }

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final s = widget.controller.settings;
    _type = e?.type ?? AlarmType.fullyCharged;
    _threshold = (e != null && e.needsThreshold) ? e.threshold : defaultThresholdFor(_type);
    _style = e?.style ?? s.defaultAlarmStyle;
    _sound = e?.sound ?? s.defaultAlarmSound;
    _vibrate = e?.vibrate ?? s.defaultAlarmVibrate;
    _enabled = e?.enabled ?? true;
  }

  bool get _needsThreshold =>
      _type != AlarmType.fullyCharged && _type != AlarmType.healthFailure;
  bool get _isTemperature => _type == AlarmType.tempDrops || _type == AlarmType.tempRises;

  BatteryAlarm get _draft => BatteryAlarm(
        id: widget.existing?.id ?? 0,
        enabled: _enabled,
        type: _type,
        threshold: _needsThreshold ? _threshold : 0,
        sound: _sound,
        vibrate: _vibrate,
        style: _style,
        createdAtMs: widget.existing?.createdAtMs ?? 0,
        lastTriggeredMs: widget.existing?.lastTriggeredMs ?? 0,
      );

  void _selectType(String type) {
    setState(() {
      if (type != _type) {
        _type = type;
        if (_needsThreshold) _threshold = defaultThresholdFor(type);
      } else {
        _type = type;
      }
    });
  }

  void _stepThreshold(double delta) {
    setState(() {
      final next = _threshold + delta;
      if (_isTemperature) {
        _threshold = next.clamp(0, 60);
      } else {
        _threshold = next.clamp(5, 100);
      }
    });
  }

  String _previewSubtitle() {
    switch (_type) {
      case AlarmType.fullyCharged:
        return "We'll alert you the moment your battery reports fully charged.";
      case AlarmType.chargeDrops:
        return "We'll alert you when the charge drops to this level or below.";
      case AlarmType.chargeRises:
        return "We'll alert you when the charge reaches this level while plugged in.";
      case AlarmType.tempDrops:
        return "We'll alert you when the battery gets colder than this.";
      case AlarmType.tempRises:
        return "We'll alert you when the battery gets hotter than this.";
      case AlarmType.healthFailure:
        return "We'll alert you if Android reports a battery health problem.";
      default:
        return '';
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final draft = _draft;
    if (widget.existing == null) {
      await widget.controller.addAlarm(draft);
    } else {
      await widget.controller.updateAlarm(draft);
    }
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  Future<void> _delete() async {
    final existing = widget.existing;
    if (existing == null) return;
    final p = context.palette;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this alarm?'),
        content: Text('“${alarmTitle(existing, _unit)}” will stop watching your battery.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: TextButton.styleFrom(foregroundColor: p.muted),
            child: const Text('Keep'),
          ),
          FilledButton(
            key: const Key('confirm_delete_alarm'),
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: p.coral, foregroundColor: Colors.white, minimumSize: const Size(88, 44)),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await widget.controller.removeAlarm(existing.id);
    if (!mounted) return;
    Navigator.of(context).pop(false);
  }

  Future<void> _test() async {
    final draft = _draft;
    final s = widget.controller.snapshot;
    await widget.controller.testAlarm(
      style: draft.style,
      sound: draft.sound,
      vibrate: draft.vibrate,
      title: alarmFiredTitle(draft, _unit),
      text: '${s.percent}% · ${s.statusLabel}',
    );
    if (!mounted) return;
    showNotice(
      context,
      draft.loops ? 'Test alarm playing — tap Stop on the banner to silence it.' : 'Test notification sent.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final draft = _draft;
    final tone = alarmTone(p, _type);
    final existing = widget.existing;

    return Scaffold(
      backgroundColor: p.bg,
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
          decoration: BoxDecoration(
            color: p.bg,
            border: Border(top: BorderSide(color: p.border)),
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('test_alarm_button'),
                  onPressed: _test,
                  icon: const Icon(Icons.play_arrow_rounded, size: 20),
                  label: const Text('Test'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: FilledButton(
                  key: const Key('save_alarm_button'),
                  onPressed: _saving ? null : _save,
                  child: Text(existing == null ? 'Save alarm' : 'Save changes'),
                ),
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 16, 6),
              child: Row(
                children: [
                  CircleIconButton(
                    key: const Key('editor_close'),
                    icon: Icons.close_rounded,
                    tooltip: 'Close',
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      existing == null ? 'New alarm' : 'Edit alarm',
                      style: sora(21, weight: FontWeight.w700, color: p.text, letterSpacing: -0.5),
                    ),
                  ),
                  if (existing != null)
                    CircleIconButton(
                      key: const Key('editor_delete_icon'),
                      icon: Icons.delete_outline_rounded,
                      tooltip: 'Delete alarm',
                      foreground: p.coral,
                      onTap: _delete,
                    ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ---- live preview
                    BbCard(
                      key: const Key('alarm_preview'),
                      radius: 26,
                      padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [p.surfaceAlt, p.surface],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 46,
                                height: 46,
                                decoration: BoxDecoration(
                                  color: tone.withValues(alpha: context.isDark ? 0.16 : 0.13),
                                  borderRadius: BorderRadius.circular(15),
                                ),
                                child: Icon(alarmIconFor(_type), color: tone, size: 24),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'ALARM PREVIEW',
                                      style: manrope(9.5, weight: FontWeight.w800, color: p.muted, letterSpacing: 1.2),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      alarmTitle(draft, _unit),
                                      key: const Key('alarm_preview_title'),
                                      style: sora(17.5, weight: FontWeight.w600, color: p.text, letterSpacing: -0.3),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(_previewSubtitle(), style: manrope(12.5, color: p.muted, height: 1.4)),
                          const SizedBox(height: 11),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              ShadePill(
                                draft.loops ? 'Looping alarm' : 'Notification',
                                icon: draft.loops ? Icons.notifications_active_rounded : Icons.notifications_none_rounded,
                                fg: draft.loops ? p.coral : p.sky,
                                bg: (draft.loops ? p.coral : p.sky).withValues(alpha: 0.12),
                              ),
                              ShadePill(
                                draft.sound == 'notification' ? 'Notification tone' : 'Alarm tone',
                                icon: Icons.music_note_rounded,
                                fg: p.muted,
                                bg: p.surfaceAlt,
                              ),
                              if (draft.vibrate)
                                ShadePill('Vibrate', icon: Icons.vibration_rounded, fg: p.muted, bg: p.surfaceAlt),
                              if (!_enabled)
                                ShadePill('Paused', icon: Icons.pause_rounded, fg: p.warn, bg: p.warn.withValues(alpha: 0.14)),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // ---- when
                    const SectionLabel('When'),
                    const SizedBox(height: 0),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final w = (constraints.maxWidth - 10) / 2;
                        return Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            for (final t in AlarmType.all)
                              SizedBox(
                                width: w,
                                child: _TypeTile(
                                  key: Key('alarm_type_$t'),
                                  type: t,
                                  selected: _type == t,
                                  onTap: () => _selectType(t),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                    if (_needsThreshold) ...[
                      const SizedBox(height: 12),
                      BbCard(
                        radius: 24,
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _isTemperature ? 'Temperature threshold' : 'Charge threshold',
                                    style: manrope(13, weight: FontWeight.w700, color: p.muted),
                                  ),
                                ),
                                Text(
                                  _isTemperature
                                      ? formatTempAlarm(_threshold, _unit)
                                      : '${_threshold.round()}%',
                                  key: const Key('threshold_value'),
                                  style: sora(24, weight: FontWeight.w700, color: p.text, letterSpacing: -0.5),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                _StepButton(
                                  key: const Key('threshold_minus'),
                                  icon: Icons.remove_rounded,
                                  onTap: () => _stepThreshold(_isTemperature ? -1 : -5),
                                ),
                                Expanded(
                                  child: Slider(
                                    key: const Key('threshold_slider'),
                                    value: _threshold,
                                    min: _isTemperature ? 0 : 5,
                                    max: _isTemperature ? 60 : 100,
                                    divisions: _isTemperature ? 60 : 19,
                                    onChanged: (v) => setState(() => _threshold = v),
                                  ),
                                ),
                                _StepButton(
                                  key: const Key('threshold_plus'),
                                  icon: Icons.add_rounded,
                                  onTap: () => _stepThreshold(_isTemperature ? 1 : 5),
                                ),
                              ],
                            ),
                            Padding(
                              padding: const EdgeInsets.only(left: 4, bottom: 2),
                              child: Text(
                                _isTemperature
                                    ? 'Battery temperatures above 40°C are worth watching. Range 0–60°C.'
                                    : 'Slide in 5% steps. The alarm fires when charge crosses this line.',
                                style: manrope(11.5, color: p.faint, height: 1.3),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // ---- alert style
                    const SectionLabel('Alert style'),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: _StyleCard(
                              key: const Key('style_notify'),
                              selected: _style == 'notify',
                              icon: Icons.notifications_none_rounded,
                              title: 'Notify',
                              subtitle: 'One alert with sound and vibration.',
                              onTap: () => setState(() => _style = 'notify'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _StyleCard(
                              key: const Key('style_alarm'),
                              selected: _style == 'alarm',
                              icon: Icons.notifications_active_rounded,
                              title: 'Looping alarm',
                              subtitle: 'Keeps ringing until you tap Stop.',
                              onTap: () => setState(() => _style = 'alarm'),
                            ),
                          ),
                        ],
                      ),
                    ),

                    SectionLabel('Details'),
                    SettingsCard(
                      children: [
                        SettingsRow(
                          leading: Icons.music_note_rounded,
                          title: 'Sound',
                          trailing: SegmentedPills<String>(
                            values: const [(value: 'alarm', label: 'Alarm'), (value: 'notification', label: 'Notification')],
                            selected: _sound,
                            keyFor: (v) => Key('sound_$v'),
                            onChanged: (v) => setState(() => _sound = v),
                          ),
                        ),
                        SwitchRow(
                          leading: Icons.vibration_rounded,
                          title: 'Vibrate',
                          value: _vibrate,
                          switchKey: const Key('alarm_vibrate'),
                          onChanged: (v) => setState(() => _vibrate = v),
                        ),
                        SwitchRow(
                          leading: Icons.toggle_on_rounded,
                          title: 'Enabled',
                          subtitle: 'Paused alarms stay saved but do not fire.',
                          value: _enabled,
                          switchKey: const Key('alarm_enabled'),
                          onChanged: (v) => setState(() => _enabled = v),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),
                    if (existing != null) ...[
                      const SizedBox(height: 6),
                      TextButton.icon(
                        key: const Key('delete_alarm_button'),
                        onPressed: _delete,
                        style: TextButton.styleFrom(foregroundColor: p.coral),
                        icon: const Icon(Icons.delete_outline_rounded, size: 19),
                        label: const Text('Delete alarm'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TypeTile extends StatelessWidget {
  const _TypeTile({super.key, required this.type, required this.selected, required this.onTap});

  final String type;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tone = alarmTone(p, type);
    return Material(
      color: selected ? tone.withValues(alpha: context.isDark ? 0.14 : 0.11) : p.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.fromLTRB(11, 11, 10, 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: selected ? tone : p.border, width: selected ? 1.5 : 1),
          ),
          child: Row(
            children: [
              Icon(alarmIconFor(type), size: 19, color: selected ? tone : p.muted),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  alarmChoiceLabel(type),
                  style: manrope(
                    12.5,
                    weight: FontWeight.w700,
                    color: selected ? p.text : p.muted,
                    height: 1.2,
                  ),
                ),
              ),
              if (selected) Icon(Icons.check_circle_rounded, size: 17, color: tone),
            ],
          ),
        ),
      ),
    );
  }
}

class _StyleCard extends StatelessWidget {
  const _StyleCard({
    super.key,
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: selected ? p.accent.withValues(alpha: context.isDark ? 0.1 : 0.22) : p.surface,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.fromLTRB(13, 13, 12, 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: selected ? p.accentInk : p.border, width: selected ? 1.5 : 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 21, color: selected ? p.accentInk : p.muted),
                  const Spacer(),
                  Icon(
                    selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                    size: 18,
                    color: selected ? p.accentInk : p.faint,
                  ),
                ],
              ),
              const SizedBox(height: 9),
              Text(title, style: sora(14.5, weight: FontWeight.w600, color: p.text, letterSpacing: -0.2)),
              const SizedBox(height: 3),
              Text(subtitle, style: manrope(11.5, color: p.muted, height: 1.3)),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({super.key, required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.surfaceAlt,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(icon, size: 20, color: p.text),
        ),
      ),
    );
  }
}
