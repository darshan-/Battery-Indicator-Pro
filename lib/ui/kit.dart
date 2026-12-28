import 'package:material_ui/material_ui.dart';

import '../core/app_controller.dart';
import 'theme.dart';

/// Rounded surface used for every card in the app.
class BbCard extends StatelessWidget {
  const BbCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.onLongPress,
    this.color,
    this.gradient,
    this.border,
    this.radius = 26,
    this.clip = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Color? color;
  final Gradient? gradient;
  final BoxBorder? border;
  final double radius;
  final bool clip;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final radiusValue = BorderRadius.circular(radius);
    final content = Padding(padding: padding, child: child);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? p.surface) : null,
        gradient: gradient,
        borderRadius: radiusValue,
        border: border ?? Border.all(color: p.border),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radiusValue,
        clipBehavior: clip ? Clip.antiAlias : Clip.none,
        child: onTap != null || onLongPress != null
            ? InkWell(
                onTap: onTap,
                onLongPress: onLongPress,
                borderRadius: radiusValue,
                child: content,
              )
            : content,
      ),
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text.toUpperCase(),
              style: manrope(11, weight: FontWeight.w800, color: p.muted, letterSpacing: 1.5),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class ShadePill extends StatelessWidget {
  const ShadePill(
    this.label, {
    super.key,
    this.icon,
    this.fg,
    this.bg,
    this.border,
    this.dense = false,
  });

  final String label;
  final IconData? icon;
  final Color? fg;
  final Color? bg;
  final Color? border;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final foreground = fg ?? p.text;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: dense ? 8 : 11, vertical: dense ? 4 : 6),
      decoration: BoxDecoration(
        color: bg ?? p.surfaceAlt,
        borderRadius: BorderRadius.circular(999),
        border: border == null ? null : Border.all(color: border!),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: dense ? 12 : 14, color: foreground),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: manrope(dense ? 10.5 : 12, weight: FontWeight.w700, color: foreground, height: 1.1),
          ),
        ],
      ),
    );
  }
}

class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.size = 42,
    this.iconSize = 20,
    this.background,
    this.foreground,
    this.border,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  final double size;
  final double iconSize;
  final Color? background;
  final Color? foreground;
  final Color? border;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final button = Material(
      color: background ?? p.surface,
      shape: CircleBorder(side: BorderSide(color: border ?? p.border)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: iconSize, color: foreground ?? p.text),
        ),
      ),
    );
    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}

class ScreenHeader extends StatelessWidget {
  const ScreenHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.leading,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 12)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: sora(28, weight: FontWeight.w700, color: p.text, letterSpacing: -0.7)),
                if (subtitle != null) ...[
                  const SizedBox(height: 3),
                  Text(subtitle!, style: manrope(13, color: p.muted, height: 1.3)),
                ],
              ],
            ),
          ),
          if (actions.isNotEmpty) ...[
            const SizedBox(width: 8),
            Row(mainAxisSize: MainAxisSize.min, children: actions),
          ],
        ],
      ),
    );
  }
}

class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.sub,
    this.accent,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? sub;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tone = accent ?? p.muted;
    return BbCard(
      radius: 20,
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: tone),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: manrope(10, weight: FontWeight.w800, color: p.muted, letterSpacing: 1.0),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: sora(16.5, weight: FontWeight.w600, color: p.text, letterSpacing: -0.3),
          ),
          if (sub != null) ...[
            const SizedBox(height: 2),
            Text(sub!, maxLines: 1, overflow: TextOverflow.ellipsis, style: manrope(11.5, color: p.muted)),
          ],
        ],
      ),
    );
  }
}

/// Small selectable pill used in segmented controls.
class SegmentPill<T> extends StatelessWidget {
  const SegmentPill({
    super.key,
    required this.value,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.expand = false,
  });

  final T value;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final child = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
      decoration: BoxDecoration(
        color: selected ? p.accent : p.surfaceAlt,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: selected ? p.accent : p.border),
      ),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: selected ? p.onAccent : p.muted),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: manrope(
              12.5,
              weight: FontWeight.w700,
              color: selected ? p.onAccent : p.muted,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: expand ? child : child,
      ),
    );
  }
}

class SegmentedPills<T> extends StatelessWidget {
  const SegmentedPills({
    super.key,
    required this.values,
    required this.selected,
    required this.onChanged,
    this.keyFor,
    this.expand = false,
    this.spacing = 6,
  });

  final List<({T value, String label})> values;
  final T selected;
  final ValueChanged<T> onChanged;
  final Key Function(T value)? keyFor;
  final bool expand;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final pills = [
      for (final v in values)
        SegmentPill<T>(
          key: keyFor?.call(v.value),
          value: v.value,
          label: v.label,
          selected: v.value == selected,
          onTap: () => onChanged(v.value),
          expand: expand,
        ),
    ];
    if (expand) {
      return Row(
        children: [
          for (var i = 0; i < pills.length; i++) ...[
            if (i > 0) SizedBox(width: spacing),
            Expanded(child: pills[i]),
          ],
        ],
      );
    }
    return Wrap(spacing: spacing, runSpacing: spacing, children: pills);
  }
}

/// Card grouping settings rows with hairline dividers.
class SettingsCard extends StatelessWidget {
  const SettingsCard({super.key, required this.children, this.padding = EdgeInsets.zero});

  final List<Widget> children;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BbCard(
      padding: EdgeInsets.zero,
      radius: 24,
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Divider(height: 1, color: p.border.withValues(alpha: 0.7)),
              ),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.titleColor,
    this.padding = const EdgeInsets.fromLTRB(16, 13, 12, 13),
  });

  final String title;
  final String? subtitle;
  final IconData? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? titleColor;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final row = Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (leading != null) ...[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: p.surfaceAlt, borderRadius: BorderRadius.circular(11)),
              child: Icon(leading, size: 18, color: p.muted),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: manrope(14.5, weight: FontWeight.w700, color: titleColor ?? p.text, height: 1.25),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: manrope(12, color: p.muted, height: 1.3)),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 10),
            trailing!,
          ] else if (onTap != null)
            Icon(Icons.chevron_right_rounded, size: 20, color: p.faint),
        ],
      ),
    );
    if (onTap == null) return row;
    return Material(
      color: Colors.transparent,
      child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(16), child: row),
    );
  }
}

class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    required this.value,
    required this.onChanged,
    this.switchKey,
  });

  final String title;
  final String? subtitle;
  final IconData? leading;
  final bool value;
  final ValueChanged<bool> onChanged;
  final Key? switchKey;

  @override
  Widget build(BuildContext context) {
    return SettingsRow(
      title: title,
      subtitle: subtitle,
      leading: leading,
      trailing: Switch(key: switchKey, value: value, onChanged: onChanged),
    );
  }
}

class SheetOption<T> {
  const SheetOption({required this.value, required this.label, this.subtitle});
  final T value;
  final String label;
  final String? subtitle;
}

Future<T?> showOptionSheet<T>({
  required BuildContext context,
  required String title,
  String? message,
  required List<SheetOption<T>> options,
  required T selected,
  Key Function(T value)? keyFor,
}) {
  final p = context.palette;
  return showModalBottomSheet<T>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) {
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
                child: Text(title, style: sora(20, weight: FontWeight.w700, color: p.text)),
              ),
              if (message != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 2, 8, 8),
                  child: Text(message, style: manrope(13, color: p.muted, height: 1.4)),
                ),
              const SizedBox(height: 4),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      for (final opt in options)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Material(
                            color: opt.value == selected ? p.accent.withValues(alpha: 0.12) : p.surfaceAlt,
                            borderRadius: BorderRadius.circular(16),
                            child: InkWell(
                              key: keyFor?.call(opt.value),
                              borderRadius: BorderRadius.circular(16),
                              onTap: () => Navigator.of(ctx).pop(opt.value),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            opt.label,
                                            style: manrope(
                                              14.5,
                                              weight: FontWeight.w700,
                                              color: opt.value == selected ? p.accentInk : p.text,
                                            ),
                                          ),
                                          if (opt.subtitle != null) ...[
                                            const SizedBox(height: 2),
                                            Text(opt.subtitle!, style: manrope(12, color: p.muted)),
                                          ],
                                        ],
                                      ),
                                    ),
                                    if (opt.value == selected)
                                      Icon(Icons.check_circle_rounded, size: 20, color: p.accentInk),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

void showNotice(BuildContext context, String message, {String? actionText, VoidCallback? onAction}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(message),
      action: actionText != null && onAction != null
          ? SnackBarAction(label: actionText, onPressed: onAction)
          : null,
    ),
  );
}

/// Banner shown while an alarm is ringing or right after one fired.
class ActiveAlarmBanner extends StatelessWidget {
  const ActiveAlarmBanner({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final active = controller.activeAlarms.isNotEmpty ? controller.activeAlarms.first : null;
    final event = controller.alarmEvent;
    if (active == null && event == null) return const SizedBox.shrink();

    final title = active?.title ?? event!.title;
    final subtitle = active?.text ?? event!.text;
    final looping = active != null;
    final tone = looping ? p.coral : p.amber;

    return Container(
      key: const Key('active_alarm_banner'),
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: context.isDark ? 0.16 : 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: tone.withValues(alpha: 0.55)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: tone.withValues(alpha: 0.2), shape: BoxShape.circle),
            child: Icon(looping ? Icons.notifications_active_rounded : Icons.notifications_rounded, color: tone, size: 20),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  looping ? 'Alarm ringing' : 'Battery alert',
                  style: manrope(10.5, weight: FontWeight.w800, color: tone, letterSpacing: 1.0),
                ),
                const SizedBox(height: 2),
                Text(title, style: sora(14.5, weight: FontWeight.w600, color: p.text, height: 1.2)),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(subtitle, style: manrope(12, color: p.muted)),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (looping)
            FilledButton(
              key: const Key('stop_alarm_button'),
              onPressed: () => controller.stopRinging(),
              style: FilledButton.styleFrom(
                backgroundColor: tone,
                foregroundColor: Colors.white,
                minimumSize: const Size(64, 40),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                textStyle: sora(13.5, weight: FontWeight.w700),
              ),
              child: const Text('Stop'),
            )
          else
            IconButton(
              key: const Key('dismiss_alarm_button'),
              tooltip: 'Dismiss',
              onPressed: () => controller.dismissAlarmEvent(),
              icon: Icon(Icons.close_rounded, color: p.muted),
            ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      child: Column(
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: p.accent.withValues(alpha: context.isDark ? 0.12 : 0.3),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 30, color: p.accentInk),
          ),
          const SizedBox(height: 16),
          Text(title, textAlign: TextAlign.center, style: sora(18, weight: FontWeight.w600, color: p.text)),
          const SizedBox(height: 6),
          Text(message, textAlign: TextAlign.center, style: manrope(13.5, color: p.muted, height: 1.45)),
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    );
  }
}

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.3),
      child: Image.asset('assets/images/icon.png', width: size, height: size, fit: BoxFit.cover),
    );
  }
}
