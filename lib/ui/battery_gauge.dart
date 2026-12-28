import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Circular battery gauge: tick ring, gradient progress arc and a soft pulse
/// travelling along the arc while charging.
class BatteryGauge extends StatefulWidget {
  const BatteryGauge({
    super.key,
    required this.progress,
    required this.startColor,
    required this.endColor,
    required this.trackColor,
    required this.tickColor,
    this.charging = false,
    this.size = 250,
    this.stroke = 20,
    this.child,
  });

  final double progress; // 0..1
  final Color startColor;
  final Color endColor;
  final Color trackColor;
  final Color tickColor;
  final bool charging;
  final double size;
  final double stroke;
  final Widget? child;

  @override
  State<BatteryGauge> createState() => _BatteryGaugeState();
}

class _BatteryGaugeState extends State<BatteryGauge> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 2100));
    if (widget.charging) _pulse.repeat();
  }

  @override
  void didUpdateWidget(covariant BatteryGauge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.charging && !_pulse.isAnimating) {
      _pulse.repeat();
    } else if (!widget.charging && _pulse.isAnimating) {
      _pulse.stop();
      _pulse.value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final target = widget.progress.clamp(0.0, 1.0);
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: target),
        duration: const Duration(milliseconds: 750),
        curve: Curves.easeOutCubic,
        builder: (context, value, _) {
          return AnimatedBuilder(
            animation: _pulse,
            builder: (context, _) {
              return CustomPaint(
                painter: _GaugePainter(
                  progress: value,
                  startColor: widget.startColor,
                  endColor: widget.endColor,
                  trackColor: widget.trackColor,
                  tickColor: widget.tickColor,
                  stroke: widget.stroke,
                  pulse: _pulse.value,
                  charging: widget.charging,
                ),
                child: Center(child: widget.child),
              );
            },
          );
        },
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  _GaugePainter({
    required this.progress,
    required this.startColor,
    required this.endColor,
    required this.trackColor,
    required this.tickColor,
    required this.stroke,
    required this.pulse,
    required this.charging,
  });

  final double progress;
  final Color startColor;
  final Color endColor;
  final Color trackColor;
  final Color tickColor;
  final double stroke;
  final double pulse;
  final bool charging;

  static const double _startAngle = -math.pi / 2;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 30;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Soft halo inside the ring.
    final haloPaint = Paint()
      ..shader = RadialGradient(
        colors: [endColor.withValues(alpha: charging ? 0.10 : 0.05), endColor.withValues(alpha: 0)],
      ).createShader(Rect.fromCircle(center: center, radius: radius * 0.95));
    canvas.drawCircle(center, radius * 0.95, haloPaint);

    // Tick marks around the outside.
    final tickPaint = Paint()..strokeCap = StrokeCap.round;
    const tickCount = 60;
    for (var i = 0; i < tickCount; i++) {
      final angle = _startAngle + (i / tickCount) * 2 * math.pi;
      final major = i % 5 == 0;
      final inner = radius + stroke / 2 + 9;
      final outer = inner + (major ? 7 : 4);
      tickPaint
        ..strokeWidth = major ? 1.8 : 1.1
        ..color = tickColor.withValues(alpha: major ? 0.9 : 0.42);
      final dir = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(center + dir * inner, center + dir * outer, tickPaint);
    }

    // Track.
    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = trackColor;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0.001) return;

    // Progress arc with gradient.
    final sweep = 2 * math.pi * progress.clamp(0.0, 1.0);
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: 2 * math.pi,
        colors: [startColor, endColor],
        stops: const [0.0, 1.0],
        transform: const GradientRotation(_startAngle),
      ).createShader(rect);
    canvas.drawArc(rect, _startAngle, sweep, false, arcPaint);

    // Leading dot: a bright cap with a pulsing glow while charging.
    final endAngle = _startAngle + sweep;
    final endPoint = center + Offset(math.cos(endAngle), math.sin(endAngle)) * radius;
    final glowStrength = charging ? (0.35 + 0.35 * math.sin(pulse * 2 * math.pi)) : 0.0;
    if (glowStrength > 0) {
      final glowPaint = Paint()
        ..shader = RadialGradient(
          colors: [endColor.withValues(alpha: glowStrength), endColor.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: endPoint, radius: stroke * 2.2));
      canvas.drawCircle(endPoint, stroke * 2.2, glowPaint);
    }
    final dotPaint = Paint()..color = Color.lerp(startColor, endColor, progress) ?? endColor;
    canvas.drawCircle(endPoint, stroke * 0.24, dotPaint);
    if (charging) {
      final corePaint = Paint()..color = Colors.white.withValues(alpha: 0.85);
      canvas.drawCircle(endPoint, stroke * 0.11, corePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _GaugePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.pulse != pulse ||
        oldDelegate.charging != charging ||
        oldDelegate.startColor != startColor ||
        oldDelegate.endColor != endColor ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.tickColor != tickColor;
  }
}
