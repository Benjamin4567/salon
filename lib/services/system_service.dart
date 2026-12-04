import 'dart:io';

/// Actions système (Pi appliance). L'app tourne en root via systemd.
class SystemService {
  Future<void> reboot() => _exec(['systemctl', 'reboot']);

  Future<void> powerOff() => _exec(['systemctl', 'poweroff']);

  Future<void> restartApp() => _exec(['systemctl', 'restart', 'salon']);

  Future<void> _exec(List<String> command) async {
    final result = await Process.run(
      command.first,
      command.skip(1).toList(),
      runInShell: false,
    );
    if (result.exitCode == 0) return;

    final sudo = await Process.run(
      'sudo',
      ['-n', ...command],
      runInShell: false,
    );
    if (sudo.exitCode == 0) return;

    final err = '${result.stderr}\n${sudo.stderr}'.trim();
    throw StateError(
      err.isEmpty
          ? 'Commande échouée (${command.join(' ')})'
          : err,
    );
  }
}
