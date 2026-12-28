import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/app_controller.dart';
import '../core/format.dart';
import '../core/insights.dart';
import '../core/models.dart';
import 'kit.dart';
import 'theme.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  HistoryRange _range = kHistoryRanges[1];
  String _statusFilter = 'all';
  bool _reverse = false;

  static const _filters = [
    ('all', 'All'),
    ('charging', 'Charging'),
    ('battery', 'On battery'),
    ('full', 'Full'),
    ('plugged', 'Plugged'),
  ];

  Future<void> _export() async {
    final c = widget.controller;
    if (c.logs.isEmpty) {
      showNotice(context, 'Nothing to export yet.');
      return;
    }
    await c.exportCsv();
    if (!mounted) return;
    showNotice(context, 'History CSV prepared for sharing.');
  }

  Future<void> _confirmClear() async {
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
      await widget.controller.clearHistory();
      if (mounted) showNotice(context, 'History cleared.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = widget.controller;
    final now = DateTime.now();
    final since = _range.durationMs == null ? null : now.millisecondsSinceEpoch - _range.durationMs!;
    final points = chartLogs(c.logs, _range);
    final filtered = filterLogs(c.logs, sinceMs: since, statusFilter: _statusFilter);
    final ordered = _reverse ? filtered.reversed.toList() : filtered;
    final visible = ordered.take(200).toList();
    final sessions = c.sessions.reversed.toList();
    final summary = c.sessionSummary;

    return RefreshIndicator(
      color: p.accentInk,
      backgroundColor: p.surface,
      onRefresh: c.refreshAll,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 8, bottom: 28),
        children: [
          ScreenHeader(
            title: 'History',
            subtitle: 'Trends, charge sessions and every logged change',
            actions: [
              CircleIconButton(
                key: const Key('history_export'),
                icon: Icons.ios_share_rounded,
                tooltip: 'Export CSV',
                onTap: _export,
              ),
              const SizedBox(width: 8),
              PopupMenuButton<String>(
                key: const Key('history_menu'),
                tooltip: 'More',
                color: p.surfaceAlt,
                position: PopupMenuPosition.under,
                icon: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(color: p.surface, shape: BoxShape.circle, border: Border.all(color: p.border)),
                  child: Icon(Icons.more_horiz_rounded, color: p.text, size: 20),
                ),
                onSelected: (value) async {
                  if (value == 'reverse') {
                    setState(() => _reverse = !_reverse);
                  } else if (value == 'export') {
                    await _export();
                  } else if (value == 'clear') {
                    await _confirmClear();
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'reverse',
                    child: Row(
                      children: [
                        Icon(_reverse ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded, size: 18, color: p.muted),
                        const SizedBox(width: 10),
                        Text(_reverse ? 'Oldest first' : 'Newest first'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'export',
                    child: Row(
                      children: [
                        Icon(Icons.download_rounded, size: 18, color: p.muted),
                        const SizedBox(width: 10),
                        const Text('Export CSV'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'clear',
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline_rounded, size: 18, color: p.coral),
                        const SizedBox(width: 10),
                        Text('Clear history', style: manrope(14, weight: FontWeight.w600, color: p.coral)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (c.logs.isEmpty)
                  BbCard(
                    child: EmptyState(
                      icon: Icons.insights_rounded,
                      title: 'No history yet',
                      message: 'BatteryBot logs every level and status change while the background monitor is on. '
                          'Your first readings will appear here within moments.',
                      action: OutlinedButton(
                        onPressed: c.refreshAll,
                        child: const Text('Refresh'),
                      ),
                    ),
                  )
                else ...[
                  Row(
                    children: [
                      Expanded(
                        child: _SummaryTile(
                          label: 'ENTRIES',
                          value: '${points.length}',
                          sub: 'in ${_range.label == 'ALL' ? 'all time' : 'the last ${_range.label.toLowerCase()}'}',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _SummaryTile(
                          label: 'CHARGE SPEED',
                          value: summary.avgSpeedPctPerHour == null
                              ? '—'
                              : '${summary.avgSpeedPctPerHour!.toStringAsFixed(0)}%/h',
                          sub: '${summary.count} ${summary.count == 1 ? 'session' : 'sessions'}',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _SummaryTile(
                          label: 'TOTAL GAINED',
                          value: '+${summary.totalGained}%',
                          sub: summary.count == 0
                              ? 'no cycles yet'
                              : 'avg ${formatDurationShort(summary.avgDurationMs)}',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  BbCard(
                    key: const Key('history_chart_card'),
                    radius: 26,
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text('Battery level', style: sora(16, weight: FontWeight.w600, color: p.text, letterSpacing: -0.3)),
                            const Spacer(),
                            _LegendDot(color: p.mint, label: 'Charging'),
                            const SizedBox(width: 10),
                            _LegendDot(color: p.good, label: 'On battery'),
                          ],
                        ),
                        const SizedBox(height: 10),
                        SegmentedPills<HistoryRange>(
                          values: [for (final r in kHistoryRanges) (value: r, label: r.label)],
                          selected: _range,
                          keyFor: (r) => Key('range_${r.label}'),
                          onChanged: (r) => setState(() => _range = r),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 176,
                          child: points.length < 2
                              ? Center(
                                  child: Text(
                                    points.isEmpty
                                        ? 'No readings in this range yet.'
                                        : 'One reading so far — the line appears with the next change.',
                                    textAlign: TextAlign.center,
                                    style: manrope(12.5, color: p.muted),
                                  ),
                                )
                              : CustomPaint(
                                  size: const Size(double.infinity, 176),
                                  painter: _LevelChartPainter(
                                    points: points,
                                    lineColor: p.good,
                                    chargeColor: p.mint,
                                    gridColor: p.border,
                                    labelColor: p.muted,
                                    rangeMs: _range.durationMs,
                                    nowMs: now.millisecondsSinceEpoch,
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  const SectionLabel('Charging sessions'),
                  if (sessions.isEmpty)
                    BbCard(
                      radius: 20,
                      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
                      child: Row(
                        children: [
                          Icon(Icons.bolt_rounded, color: p.muted, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Complete a plug-in cycle and it will show up here with its speed and duration.',
                              style: manrope(12.5, color: p.muted, height: 1.35),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    SizedBox(
                      height: 118,
                      child: ListView.separated(
                        key: const Key('session_list'),
                        scrollDirection: Axis.horizontal,
                        itemCount: sessions.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 10),
                        itemBuilder: (context, i) => _SessionCard(session: sessions[i]),
                      ),
                    ),
                  const SectionLabel('Activity'),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final f in _filters) ...[
                          SegmentPill<String>(
                            key: Key('filter_${f.$1}'),
                            value: f.$1,
                            label: f.$2,
                            selected: _statusFilter == f.$1,
                            onTap: () => setState(() => _statusFilter = f.$1),
                          ),
                          const SizedBox(width: 6),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (visible.isEmpty)
                    BbCard(
                      radius: 22,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        child: Center(
                          child: Text('No entries match these filters.', style: manrope(13, color: p.muted)),
                        ),
                      ),
                    )
                  else
                    _ActivityList(entries: visible, tempUnit: c.settings.tempUnit, now: now),
                  if (ordered.length > visible.length)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Center(
                        child: Text(
                          'Showing the latest ${visible.length} of ${ordered.length} entries',
                          style: manrope(11.5, color: p.faint),
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({required this.label, required this.value, required this.sub});

  final String label;
  final String value;
  final String sub;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BbCard(
      radius: 20,
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: manrope(9.5, weight: FontWeight.w800, color: p.muted, letterSpacing: 0.9)),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: sora(19, weight: FontWeight.w700, color: p.text, letterSpacing: -0.5)),
          ),
          const SizedBox(height: 2),
          Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: manrope(11, color: p.muted)),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 4),
        Text(label, style: manrope(10.5, weight: FontWeight.w600, color: p.muted)),
      ],
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({required this.session});

  final ChargingSession session;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final speed = session.speedPctPerHour;
    return BbCard(
      radius: 20,
      padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
      child: SizedBox(
        width: 164,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(color: p.mint.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(9)),
                  child: Icon(Icons.bolt_rounded, size: 17, color: p.mint),
                ),
                const SizedBox(width: 7),
                ShadePill(session.pluggedLabel, dense: true, fg: p.muted, bg: p.surfaceAlt),
                const Spacer(),
                if (session.ongoing)
                  ShadePill('LIVE', dense: true, fg: p.onAccent, bg: p.accent),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${session.startLevel}% → ${session.endLevel}%',
              style: sora(16, weight: FontWeight.w700, color: p.text, letterSpacing: -0.3),
            ),
            const SizedBox(height: 2),
            Text(
              '${formatDurationShort(session.durationMs)}  ·  ${speed == null ? '—' : '${speed.toStringAsFixed(speed >= 10 ? 0 : 1)}%/h'}',
              style: manrope(11.5, color: p.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActivityList extends StatelessWidget {
  const _ActivityList({required this.entries, required this.tempUnit, required this.now});

  final List<LogEntry> entries;
  final String tempUnit;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final children = <Widget>[];
    String? lastDay;
    for (final e in entries) {
      final dt = DateTime.fromMillisecondsSinceEpoch(e.tsMs);
      final dayKey = '${dt.year}-${dt.month}-${dt.day}';
      if (dayKey != lastDay) {
        lastDay = dayKey;
        children.add(Padding(
          padding: EdgeInsets.only(top: children.isEmpty ? 0 : 14, bottom: 6, left: 2),
          child: Text(
            formatDayLabel(dt, now).toUpperCase(),
            style: manrope(10.5, weight: FontWeight.w800, color: p.muted, letterSpacing: 1.2),
          ),
        ));
      }
      children.add(_LogRow(entry: e, tempUnit: tempUnit));
    }

    return BbCard(
      key: const Key('log_list'),
      radius: 24,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0 && children[i].runtimeType == _LogRow) const Divider(height: 1),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _LogRow extends StatelessWidget {
  const _LogRow({required this.entry, required this.tempUnit});

  final LogEntry entry;
  final String tempUnit;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tone = p.forStatusCategory(entry.statusCategory);
    final icon = entry.charging
        ? Icons.bolt_rounded
        : entry.full
            ? Icons.battery_full_rounded
            : entry.pluggedIn
                ? Icons.power_rounded
                : Icons.battery_std_rounded;
    final dt = DateTime.fromMillisecondsSinceEpoch(entry.tsMs);
    return Padding(
      key: Key('log_${entry.id}'),
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: tone.withValues(alpha: context.isDark ? 0.14 : 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 18, color: tone),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${entry.level}% · ${entry.statusLabel}',
                  style: sora(14, weight: FontWeight.w600, color: p.text, letterSpacing: -0.2),
                ),
                const SizedBox(height: 2),
                Text(
                  '${formatTemp(entry.tempC, tempUnit)} · ${formatVoltage(entry.voltageMv)} · ${entry.pluggedLabel}',
                  style: manrope(11.5, color: p.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(formatClock(dt), style: manrope(12.5, weight: FontWeight.w700, color: p.muted)),
        ],
      ),
    );
  }
}

class _LevelChartPainter extends CustomPainter {
  _LevelChartPainter({
    required this.points,
    required this.lineColor,
    required this.chargeColor,
    required this.gridColor,
    required this.labelColor,
    required this.rangeMs,
    required this.nowMs,
  });

  final List<LogEntry> points;
  final Color lineColor;
  final Color chargeColor;
  final Color gridColor;
  final Color labelColor;
  final int? rangeMs;
  final int nowMs;

  @override
  void paint(Canvas canvas, Size size) {
    const left = 30.0;
    const right = 6.0;
    const top = 8.0;
    const bottom = 22.0;
    final chart = Rect.fromLTRB(left, top, size.width - right, size.height - bottom);

    // Grid + y labels.
    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.75)
      ..strokeWidth = 1;
    for (final v in [0, 25, 50, 75, 100]) {
      final y = chart.bottom - (v / 100) * chart.height;
      canvas.drawLine(Offset(chart.left, y), Offset(chart.right, y), gridPaint);
      if (v == 0 || v == 50 || v == 100) {
        _paintLabel(canvas, '$v', Offset(0, y - 6), labelColor, 10, width: left - 6, align: TextAlign.right);
      }
    }

    // Time domain.
    final firstTs = points.first.tsMs;
    final lastTs = points.last.tsMs;
    var minX = firstTs;
    var maxX = lastTs;
    if (rangeMs != null) {
      final rangeStart = nowMs - rangeMs!;
      minX = math.min(rangeStart, firstTs);
      maxX = math.max(nowMs, lastTs);
    }
    if (maxX <= minX) maxX = minX + 1;
    final span = (maxX - minX).toDouble();

    double xFor(int ts) => chart.left + ((ts - minX) / span) * chart.width;
    double yFor(int level) => chart.bottom - (level.clamp(0, 100) / 100) * chart.height;

    final linePath = Path();
    final fillPath = Path();
    for (var i = 0; i < points.length; i++) {
      final x = xFor(points[i].tsMs);
      final y = yFor(points[i].level);
      if (i == 0) {
        linePath.moveTo(x, y);
        fillPath
          ..moveTo(x, chart.bottom)
          ..lineTo(x, y);
      } else {
        linePath.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }
    fillPath
      ..lineTo(xFor(points.last.tsMs), chart.bottom)
      ..close();

    // Area fill under the line.
    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [lineColor.withValues(alpha: 0.26), lineColor.withValues(alpha: 0.0)],
      ).createShader(chart);
    canvas.drawPath(fillPath, fillPaint);

    // Line.
    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = lineColor;
    canvas.drawPath(linePath, linePaint);

    // Dots: charging points stand out; skip dots on dense series.
    if (points.length <= 48) {
      for (final e in points) {
        final center = Offset(xFor(e.tsMs), yFor(e.level));
        final dotColor = e.charging ? chargeColor : lineColor;
        canvas.drawCircle(center, 3.6, Paint()..color = dotColor);
        canvas.drawCircle(center, 1.5, Paint()..color = Colors.white.withValues(alpha: 0.65));
      }
    } else if (points.isNotEmpty) {
      final last = points.last;
      final center = Offset(xFor(last.tsMs), yFor(last.level));
      canvas.drawCircle(center, 4.2, Paint()..color = last.charging ? chargeColor : lineColor);
    }

    // X labels.
    final withinTwoDays = (maxX - minX) <= 48 * 3600 * 1000;
    String fmt(int ts) {
      final d = DateTime.fromMillisecondsSinceEpoch(ts);
      return withinTwoDays ? formatClock(d) : formatDateShort(d);
    }

    _paintLabel(canvas, fmt(minX.toInt()), Offset(chart.left, size.height - 15), labelColor, 10);
    if (rangeMs == null && points.length > 2) {
      final mid = points[points.length ~/ 2];
      final mx = xFor(mid.tsMs);
      _paintLabel(canvas, fmt(mid.tsMs), Offset(mx - 22, size.height - 15), labelColor, 10, width: 44, align: TextAlign.center);
    }
    _paintLabel(
      canvas,
      fmt(maxX.toInt()),
      Offset(chart.right - 80, size.height - 15),
      labelColor,
      10,
      width: 80,
      align: TextAlign.right,
    );
  }

  void _paintLabel(
    Canvas canvas,
    String text,
    Offset offset,
    Color color,
    double size, {
    double? width,
    TextAlign align = TextAlign.left,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'Manrope',
          fontSize: size,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: align,
    )..layout(minWidth: width ?? 0, maxWidth: width ?? double.infinity);
    tp.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _LevelChartPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.chargeColor != chargeColor ||
        oldDelegate.gridColor != gridColor ||
        oldDelegate.labelColor != labelColor ||
        oldDelegate.rangeMs != rangeMs ||
        oldDelegate.nowMs != nowMs;
  }
}
