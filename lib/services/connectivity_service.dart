import 'dart:async';

import 'package:http/http.dart' as http;

/// Vérifie l’accès Internet réel (pas seulement le LAN).
class ConnectivityService {
  ConnectivityService({this.pollInterval = const Duration(seconds: 8)});

  final Duration pollInterval;

  final _controller = StreamController<bool>.broadcast();
  Timer? _timer;
  bool _online = true;
  bool _started = false;

  bool get online => _online;
  Stream<bool> get stream => _controller.stream;

  void start() {
    if (_started) return;
    _started = true;
    unawaited(checkNow());
    _timer = Timer.periodic(pollInterval, (_) => unawaited(checkNow()));
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _started = false;
  }

  Future<bool> checkNow() async {
    final ok = await _probe();
    if (ok != _online) {
      _online = ok;
      if (!_controller.isClosed) _controller.add(ok);
    } else if (!_controller.hasListener) {
      // no-op
    }
    return ok;
  }

  Future<bool> _probe() async {
    try {
      final r = await http
          .get(Uri.parse('https://connectivitycheck.gstatic.com/generate_204'))
          .timeout(const Duration(seconds: 4));
      if (r.statusCode == 204 || r.statusCode == 200) return true;
    } catch (_) {}
    try {
      final r = await http
          .head(Uri.parse('https://api.open-meteo.com/'))
          .timeout(const Duration(seconds: 4));
      if (r.statusCode < 500) return true;
    } catch (_) {}
    try {
      final r = await http
          .head(Uri.parse('https://www.google.com/generate_204'))
          .timeout(const Duration(seconds: 4));
      if (r.statusCode == 204 || r.statusCode == 200) return true;
    } catch (_) {}
    return false;
  }

  void dispose() {
    stop();
    unawaited(_controller.close());
  }
}
