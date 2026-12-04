import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../services/admin_server.dart';
import '../services/boot_warmup.dart';
import '../services/config_controller.dart';
import '../services/config_store.dart';
import '../services/runtime_controller.dart';
import '../services/secret_crypto.dart';
import '../services/security_store.dart';
import 'dashboard_screen.dart';
import 'splash_screen.dart';

class Bootstrap extends StatefulWidget {
  const Bootstrap({super.key});

  @override
  State<Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<Bootstrap> {
  String _status = 'Démarrage…';
  Widget? _dashboard;
  ConfigController? _controller;
  RuntimeController? _runtime;
  AdminServer? _admin;

  @override
  void initState() {
    super.initState();
    _go();
  }

  void _setStatus(String message) {
    if (!mounted) return;
    setState(() => _status = message);
  }

  Future<void> _go() async {
    final started = DateTime.now();
    await initializeDateFormatting('fr_FR');
    final crypto = await SecretCrypto.open();
    final security = SecurityStore(crypto);
    await security.load();
    final config = await ConfigStore.load();
    final controller = ConfigController(config);
    final runtime = RuntimeController();
    final admin = AdminServer(
      controller,
      runtime: runtime,
      security: security,
    );
    try {
      await admin.start();
    } catch (error) {
      debugPrint('Admin server: $error');
    }
    _controller = controller;
    _runtime = runtime;
    _admin = admin;
    controller.addListener(_onConfigChanged);

    BootSeed seed = const BootSeed();
    try {
      seed = await BootWarmup(config).run(_setStatus);
    } catch (e, st) {
      debugPrint('BootWarmup: $e\n$st');
      _setStatus('Presque prêt…');
    }

    // Laisse le mark de marque visible un minimum.
    final elapsed = DateTime.now().difference(started);
    final minShow = const Duration(milliseconds: 1600) - elapsed;
    if (minShow > Duration.zero) {
      await Future<void>.delayed(minShow);
    }

    if (!mounted) return;
    setState(() {
      _dashboard = DashboardScreen(
        key: ValueKey(controller.config.calendars.length ^
            controller.config.devices.length),
        controller: controller,
        runtime: runtime,
        seed: seed,
      );
    });
  }

  void _onConfigChanged() {
    final controller = _controller;
    final runtime = _runtime;
    if (!mounted || controller == null || runtime == null || _dashboard == null) {
      return;
    }
    setState(() {
      _dashboard = DashboardScreen(
        key: ValueKey(Object.hash(
          controller.config.calendars.map((c) => '${c.id}:${c.url}').join('|'),
          controller.config.devices.map((d) => d.id).join(','),
          controller.config.tuya.accessId,
          controller.config.latitude,
          controller.config.idleSeconds,
        )),
        controller: controller,
        runtime: runtime,
      );
    });
  }

  @override
  void dispose() {
    _controller?.removeListener(_onConfigChanged);
    _admin?.stop();
    _runtime?.dispose();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 550),
      child: _dashboard ??
          SplashScreen(
            key: const ValueKey('splash'),
            status: _status,
          ),
    );
  }
}
