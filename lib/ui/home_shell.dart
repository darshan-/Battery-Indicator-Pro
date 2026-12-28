import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_controller.dart';
import 'alarms_page.dart';
import 'dashboard_page.dart';
import 'history_page.dart';
import 'settings_page.dart';
import 'theme.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.controller});

  final AppController controller;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.controller.refreshSystemState();
    }
  }

  void _select(int index) {
    if (_tab == index) return;
    setState(() => _tab = index);
    if (index == 1 || index == 2) {
      widget.controller.refreshAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final p = context.palette;
        final dark = context.isDark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
            statusBarBrightness: dark ? Brightness.dark : Brightness.light,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarDividerColor: Colors.transparent,
            systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
          ),
          child: Scaffold(
            backgroundColor: p.bg,
            body: Stack(
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: const Alignment(-0.85, -1.05),
                          radius: 1.15,
                          colors: [
                            p.accent.withValues(alpha: dark ? 0.07 : 0.22),
                            p.bg.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                SafeArea(
                  bottom: false,
                  child: IndexedStack(
                    index: _tab,
                    children: [
                      DashboardPage(controller: controller, onOpenAlarms: () => _select(2)),
                      HistoryPage(controller: controller),
                      AlarmsPage(controller: controller),
                      SettingsPage(controller: controller),
                    ],
                  ),
                ),
              ],
            ),
            bottomNavigationBar: _NavBar(index: _tab, onChanged: _select),
          ),
        );
      },
    );
  }
}

class _NavBar extends StatelessWidget {
  const _NavBar({required this.index, required this.onChanged});

  final int index;
  final ValueChanged<int> onChanged;

  static const _items = [
    (key: 'nav_now', label: 'Now', icon: Icons.bolt_rounded, activeIcon: Icons.bolt_rounded),
    (key: 'nav_history', label: 'History', icon: Icons.insights_outlined, activeIcon: Icons.insights_rounded),
    (key: 'nav_alarms', label: 'Alarms', icon: Icons.notifications_none_rounded, activeIcon: Icons.notifications_active_rounded),
    (key: 'nav_settings', label: 'Settings', icon: Icons.tune_rounded, activeIcon: Icons.tune_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: p.navBg,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: p.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: context.isDark ? 0.35 : 0.08),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            children: [
              for (var i = 0; i < _items.length; i++)
                Expanded(
                  child: _NavItem(
                    key: Key(_items[i].key),
                    label: _items[i].label,
                    icon: index == i ? _items[i].activeIcon : _items[i].icon,
                    selected: index == i,
                    onTap: () => onChanged(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: selected ? p.accent.withValues(alpha: context.isDark ? 0.14 : 0.28) : Colors.transparent,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 22, color: selected ? p.accentInk : p.muted),
                const SizedBox(height: 3),
                Text(
                  label,
                  style: manrope(
                    10.5,
                    weight: FontWeight.w800,
                    color: selected ? p.accentInk : p.muted,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
