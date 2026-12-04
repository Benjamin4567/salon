import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../services/admin_server.dart';
import '../services/boot_warmup.dart';
import '../services/config_controller.dart';
import '../services/config_store.dart';
import '../services/connectivity_service.dart';
import '../services/runtime_controller.dart';
import '../services/secret_crypto.dart';
import '../services/security_store.dart';
import '../widgets/no_internet_gate.dart';
import 'dashboard_screen.dart';
import 'splash_screen.dart';

class Bootstrap extends StatefulWidget {
  const Bootstrap({super.key});

  @override
  State<Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<Bootstrap> {
  String _status = 'Démarrage…';
  bool _showSnow = true;
  bool _ready = false;
  bool _online = true;
  Widget? _dashboard;
  ConfigController? _controller;
  RuntimeController? _runtime;
  AdminServer? _admin;
  final ConnectivityService _connectivity = ConnectivityService();
  StreamSubscription<bool>? _netSub;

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
    if (mounted) setState(() => _showSnow = config.restShowSnow);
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

    // Internet : gate dès le boot (le portail local reste joignable).
    _connectivity.start();
    _netSub = _connectivity.stream.listen((ok) {
      if (!mounted) return;
      setState(() => _online = ok);
    });
    final online = await _connectivity.checkNow();
    if (mounted) setState(() => _online = online);

    BootSeed seed = const BootSeed();
    try {
      seed = await BootWarmup(config).run(_setStatus);
    } catch (e, st) {
      debugPrint('BootWarmup: $e\n$st');
      _setStatus('Presque prêt…');
    }

    // Re-check après le warmup (réseau a pu arriver pendant le boot).
    final onlineAfter = await _connectivity.checkNow();
    if (mounted) setState(() => _online = onlineAfter);

    final elapsed = DateTime.now().difference(started);
    final minShow = const Duration(milliseconds: 1400) - elapsed;
    if (minShow > Duration.zero) {
      await Future<void>.delayed(minShow);
    }

    if (!mounted) return;
    // Une seule instance Dashboard — plus de recreate au save portail.
    setState(() {
      _dashboard = DashboardScreen(
        key: const ValueKey('dashboard'),
        controller: controller,
        runtime: runtime,
        seed: seed,
      );
      _ready = true;
    });
  }

  @override
  void dispose() {
    _netSub?.cancel();
    _connectivity.dispose();
    _admin?.stop();
    _runtime?.dispose();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready || _dashboard == null) {
      return SplashScreen(
        key: const ValueKey('splash'),
        status: _status,
        showSnow: _showSnow,
      );
    }

    return NoInternetGate(
      online: _online,
      onRetry: () => unawaited(_connectivity.checkNow()),
      child: _dashboard!,
    );
  }
}
