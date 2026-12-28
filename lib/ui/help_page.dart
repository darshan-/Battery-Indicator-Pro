import 'package:material_ui/material_ui.dart';

import 'kit.dart';
import 'theme.dart';

class HelpPage extends StatelessWidget {
  const HelpPage({super.key, this.version = ''});

  final String version;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final v = version.isEmpty ? '' : ' Version $version.';
    final sections = <({IconData icon, String title, String body})>[
      (
        icon: Icons.insights_rounded,
        title: 'How BatteryBot works',
        body: 'A lightweight foreground monitor listens to Android’s battery broadcasts. Every time the level, '
            'charging state or power source changes it updates the ongoing notification and home screen widgets, '
            'writes a row to your history and checks your alarms.\n\n'
            'Turning off “Background monitor” pauses all three. The monitor is designed to be efficient: it only '
            'wakes when the system reports a battery change.',
      ),
      (
        icon: Icons.speed_rounded,
        title: 'Reading the dashboard',
        body: 'The ring fills with the current charge and shifts from lime to amber to coral as the level falls. '
            'While charging it turns lime-to-mint and the leading dot pulses.\n\n'
            'Smart Forecast estimates when the battery will be full or empty. Auto blends the last five minutes '
            'with your long-term average; Last 5 minutes reacts fastest; This session uses only the current '
            'plug-in cycle; Long-term average stays calm and steady.\n\n'
            'Charging sessions appear in History with how many points were gained, how long it took and the '
            'average speed per hour.',
      ),
      (
        icon: Icons.notifications_active_rounded,
        title: 'Alarms that fit the moment',
        body: '• Becomes fully charged — the moment Android reports full.\n'
            '• Charge drops below — the level reaches or falls past your threshold.\n'
            '• Charge rises above — the level reaches your limit while plugged in.\n'
            '• Temperature drops below / rises above — from the battery temperature sensor.\n'
            '• Health fails — Android reports overheat, cold, overvoltage, failure or dead.\n\n'
            'Notify sends one alert with sound and vibration. Looping alarm plays the alarm tone on the alarm '
            'channel and vibrates until you tap Stop, or for up to five minutes. A Test button lets you preview '
            'either style before you need it.',
      ),
      (
        icon: Icons.tune_rounded,
        title: 'Ongoing notification',
        body: 'Each line can show Time remaining, Vital signs (health · temperature · voltage), Time in status or '
            'nothing at all. Time remaining style controls how verbose the estimate reads — Short, Normal or Full.\n\n'
            'The status bar icon comes in three families — Numbers, Compact numbers and a Battery glyph — and can '
            'include a bolt while charging. These icons are drawn for every level from 0 to 100.',
      ),
      (
        icon: Icons.history_rounded,
        title: 'History, backups & privacy',
        body: 'Every level or status change is logged with temperature, voltage, current and power source. '
            'Charging sessions are grouped automatically. You can export the log as a CSV spreadsheet, back up '
            'your settings and alarms as JSON, or restore them on another phone.\n\n'
            'Nothing ever leaves your device unless you share it yourself. There are no accounts, ads or analytics.',
      ),
      (
        icon: Icons.widgets_outlined,
        title: 'Home screen widgets',
        body: 'BatteryBot Circle shows the level inside a colour-coded ring. BatteryBot Full adds the estimate, '
            'temperature, voltage and a progress bar. Add them from Settings → Device & widgets, or long-press '
            'your home screen → Widgets → BatteryBot. Both update with every reading.',
      ),
      (
        icon: Icons.verified_user_outlined,
        title: 'Keeping alerts reliable',
        body: 'Allow notifications so BatteryBot can alert you. Set Battery optimization to Unrestricted in '
            'Settings → Device & widgets so Android does not pause the monitor. Some manufacturers (Xiaomi, Oppo, '
            'Vivo, Samsung) add their own battery savers — allow BatteryBot to run in the background there too.',
      ),
      (
        icon: Icons.code_rounded,
        title: 'Free & open source',
        body: 'BatteryBot Pro is free software under the GNU General Public License v3. It began as BatteryBot by '
            'Darshan Computing. Typefaces Sora and Manrope are used under the SIL Open Font License 1.1.$v',
      ),
    ];

    return Scaffold(
      key: const Key('help_page'),
      backgroundColor: p.bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 16, 6),
              child: Row(
                children: [
                  CircleIconButton(
                    key: const Key('help_back'),
                    icon: Icons.arrow_back_rounded,
                    tooltip: 'Back',
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Help & guides',
                      style: sora(21, weight: FontWeight.w700, color: p.text, letterSpacing: -0.5),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                children: [
                  BbCard(
                    radius: 26,
                    padding: const EdgeInsets.all(16),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [p.surfaceAlt, p.surface],
                    ),
                    child: Row(
                      children: [
                        const BrandMark(size: 48),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('BatteryBot Pro', style: sora(18, weight: FontWeight.w700, color: p.text)),
                              const SizedBox(height: 2),
                              Text(
                                'Everything you need to get the most from your battery.',
                                style: manrope(12.5, color: p.muted, height: 1.35),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  for (final sec in sections) ...[
                    const SizedBox(height: 12),
                    BbCard(
                      radius: 24,
                      padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: p.accent.withValues(alpha: context.isDark ? 0.12 : 0.28),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(sec.icon, size: 19, color: p.accentInk),
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Text(
                                  sec.title,
                                  style: sora(16, weight: FontWeight.w600, color: p.text, letterSpacing: -0.3),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(sec.body, style: manrope(13.5, color: p.muted, height: 1.55)),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  Center(
                    child: Text(
                      'No accounts · No ads · No tracking',
                      style: manrope(11.5, color: p.faint),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
