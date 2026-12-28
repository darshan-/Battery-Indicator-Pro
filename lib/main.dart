import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'core/app_controller.dart';
import 'core/platform.dart';
import 'ui/home_shell.dart';
import 'ui/kit.dart';
import 'ui/theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final controller = AppController(bridge: NativeBatteryBridge());
  runApp(BatteryBotApp(controller: controller));
}

class BatteryBotApp extends StatefulWidget {
  const BatteryBotApp({super.key, required this.controller});

  final AppController controller;

  @override
  State<BatteryBotApp> createState() => _BatteryBotAppState();
}

class _BatteryBotAppState extends State<BatteryBotApp> {
  @override
  void initState() {
    super.initState();
    if (!widget.controller.ready) {
      widget.controller.init();
    }
  }

  @override
  void dispose() {
    widget.controller.dispose();
    super.dispose();
  }

  ThemeMode get _mode {
    switch (widget.controller.settings.themeMode) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        return MaterialApp(
          title: 'BatteryBot Pro',
          debugShowCheckedModeBanner: false,
          theme: buildBbTheme(Brightness.light),
          darkTheme: buildBbTheme(Brightness.dark),
          themeMode: _mode,
          home: !c.ready
              ? const _SplashScreen()
              : c.initError != null
                  ? _InitErrorScreen(controller: c)
                  : HomeShell(controller: c),
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            return MediaQuery(
              data: mq.copyWith(textScaler: mq.textScaler.clamp(minScaleFactor: 0.9, maxScaleFactor: 1.2)),
              child: child ?? const SizedBox.shrink(),
            );
          },
        );
      },
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Color(0xFF070B09),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            BrandMark(size: 84),
            SizedBox(height: 20),
            Text(
              'BatteryBot Pro',
              style: TextStyle(
                fontFamily: 'Sora',
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: Color(0xFFF3F7F0),
                letterSpacing: -0.4,
              ),
            ),
            SizedBox(height: 26),
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.2, color: Color(0xFFC9F34A)),
            ),
          ],
        ),
      ),
    );
  }
}

class _InitErrorScreen extends StatelessWidget {
  const _InitErrorScreen({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                BrandMark(size: 64),
                const SizedBox(height: 18),
                Text('Could not start the monitor', style: sora(20, weight: FontWeight.w700, color: p.text)),
                const SizedBox(height: 8),
                Text(
                  'BatteryBot could not read the battery service. ${controller.initError ?? ''}',
                  textAlign: TextAlign.center,
                  style: manrope(13.5, color: p.muted, height: 1.45),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () {
                    controller.initError = null;
                    controller.ready = false;
                    controller.init();
                  },
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
